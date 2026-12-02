-- One2RuleThemAll - Consume
-- After a fight, one click or one key eats AND drinks your best food/water.
--
-- Using items is a protected action: no addon may do it without a real key
-- press or click. So this is a secure button (SecureActionButtonTemplate)
-- with a macro the addon rewrites out of combat. It pops up when combat
-- ends and you have something to eat or drink.

local _, ns = ...
local C = ns:NewModule("Consume")
local Get = ns.Get

local SHOW_FOR = 25
local KIND = { Food = "food", Drink = "drink", Refreshment = "both", ["Food & Drink"] = "both" }

-- name, minLevel, icon for an item (C_Item first, classic global fallback)
local function ItemBasics(itemID)
  local fn = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
  if not fn then return end
  local ok, name, _, _, _, minLevel, _, _, _, _, icon = pcall(fn, itemID)
  if ok and name and not ns.IsSecret(name) then return name, minLevel or 0, icon end
end

local function ItemKind(itemID)
  local fn = (C_Item and C_Item.GetItemSpell) or _G.GetItemSpell
  local spell = Get(fn, itemID)
  return spell and KIND[spell]
end

local function Count(itemID)
  local fn = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
  return Get(fn, itemID) or 0
end

-- Best food and drink in your bags: conjured first, then highest level.
function C.Scan()
  local best = {}
  local lvl = Get(UnitLevel, "player") or 1
  local CC = _G.C_Container
  if not (CC and CC.GetContainerNumSlots and CC.GetContainerItemInfo) then return best end
  local seen = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (Get(CC.GetContainerNumSlots, bag) or 0) do
      local info = Get(CC.GetContainerItemInfo, bag, slot)
      local id = type(info) == "table" and info.itemID
      if id and not seen[id] then
        seen[id] = true
        local kind = ItemKind(id)
        local name, minLevel, icon = ItemBasics(id)
        if kind and name and minLevel <= lvl then
          local score = (name:find("^Conjured") and 1000 or 0) + minLevel
          local cand = { id = id, name = name, icon = icon or info.iconFileID, score = score }
          for _, slotKind in ipairs(kind == "both" and { "food", "drink" } or { kind }) do
            if not best[slotKind] or score > best[slotKind].score then best[slotKind] = cand end
          end
        end
      end
    end
  end
  return best
end

---------------------------------------------------------------------------
-- The secure button
---------------------------------------------------------------------------
local btn = CreateFrame("Button", "One2RuleThemAllEatButton", UIParent, "SecureActionButtonTemplate")
btn:SetSize(84, 46)
btn:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 230)
btn:SetAttribute("type", "macro")
btn:RegisterForClicks("AnyDown")
btn:SetMovable(true)
btn:SetClampedToScreen(true)
btn:RegisterForDrag("RightButton")
btn:Hide()

local function Icon(x)
  local t = btn:CreateTexture(nil, "ARTWORK")
  t:SetSize(38, 38)
  t:SetPoint("TOPLEFT", x, 0)
  local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  count:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -1, 1)
  return t, count
end
btn.foodIcon, btn.foodCount = Icon(0)
btn.drinkIcon, btn.drinkCount = Icon(44)
btn.glow = btn:CreateTexture(nil, "BACKGROUND")
btn.glow:SetPoint("CENTER", 0, 4)
btn.glow:SetSize(130, 80)
btn.glow:SetTexture("Interface\\Cooldown\\star4")
btn.glow:SetBlendMode("ADD")
btn.glow:SetVertexColor(1, 0.8, 0.3, 0.6)
btn.label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
btn.label:SetPoint("TOP", btn, "BOTTOM", 0, 6)
btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

btn:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
btn:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  ns.settings.consume.point = { p, rp, x, y }
end)
btn:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Eat & drink", 0.9, 0.7, 0.15)
  if self.food then GameTooltip:AddLine(self.food.name, 1, 1, 1) end
  if self.drink and self.drink ~= self.food then GameTooltip:AddLine(self.drink.name, 1, 1, 1) end
  GameTooltip:AddLine("Right-drag: move", 0.6, 0.6, 0.6)
  GameTooltip:Show()
end)
btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
btn:HookScript("PostClick", function()
  if not InCombatLockdown() then ns:After(0, function() C:Hide() end) end
end)

local function KeyText()
  local key = ns.settings.consume.key
  return key and (" |cffffffff[" .. key .. "]|r") or ""
end

-- Rewrite the macro (only allowed out of combat).
function C:Prepare()
  if InCombatLockdown() then return false end
  local best = C.Scan()
  local food, drink = best.food, best.drink
  btn.food, btn.drink = food, drink
  if not (food or drink) then
    btn:SetAttribute("macrotext", nil)
    return false
  end
  local lines = {}
  if food then lines[#lines + 1] = "/use item:" .. food.id end
  if drink and drink ~= food then lines[#lines + 1] = "/use item:" .. drink.id end
  btn:SetAttribute("macrotext", table.concat(lines, "\n"))

  btn.foodIcon:SetTexture(food and food.icon or nil)
  btn.foodCount:SetText(food and Count(food.id) or "")
  btn.drinkIcon:SetTexture(drink and drink.icon or nil)
  btn.drinkCount:SetText(drink and Count(drink.id) or "")
  local what = (food and drink and "Eat & drink") or (food and "Eat") or "Drink"
  btn.label:SetText(what .. KeyText())
  return true
end

function C:Show()
  if not ns.settings.consume.enabled or InCombatLockdown() then return end
  if Get(UnitIsDeadOrGhost, "player") or Get(_G.UnitOnTaxi, "player") or Get(_G.IsMounted) then return end
  if not self:Prepare() then return end
  local pt = ns.settings.consume.point
  btn:ClearAllPoints()
  if pt then btn:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else btn:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 230) end
  btn:Show()
  self:BindKey(true)
  self.shownAt = GetTime()
end

function C:Hide()
  if InCombatLockdown() then return end
  btn:Hide()
  self:BindKey(false)
end

-- Hiding at REGEN_DISABLED is still allowed: lockdown starts right after.
ns:On("PLAYER_REGEN_DISABLED", function() C:Hide() end)
ns:On("PLAYER_REGEN_ENABLED", function()
  if not ns.ready then return end
  ns:After(0, function() C:Show() end)
end)
ns:On("BAG_UPDATE_DELAYED", function()
  if ns.ready and btn:IsShown() and not InCombatLockdown() then
    if not C:Prepare() then C:Hide() end
  end
end)
ns:On("PLAYER_MOUNT_DISPLAY_CHANGED", function() C:Hide() end)

---------------------------------------------------------------------------
-- Key binding: /o2r eatkey <KEY>
---------------------------------------------------------------------------
-- The chosen key only means "eat & drink" while the button is up;
-- the rest of the time it does whatever it normally does.
function C:BindKey(on)
  if InCombatLockdown() then return end
  ClearOverrideBindings(btn)
  local key = ns.settings.consume.key
  if on and key then SetOverrideBindingClick(btn, true, key, "One2RuleThemAllEatButton", "LeftButton") end
end

function C:OnLogin()
  ns:Every(function()
    if btn:IsShown() and C.shownAt and GetTime() - C.shownAt > SHOW_FOR then C:Hide() end
  end)
  ns:Command("eat", "- show the eat & drink button now", function() C:Show() end)
  ns:Command("eatkey", "<KEY>|clear - one key to eat & drink after combat", function(arg)
    if InCombatLockdown() then ns.Print("can't change bindings in combat.") return end
    arg = ns.Trim(arg):upper()
    if arg == "" or arg == "CLEAR" then
      ns.settings.consume.key = nil
      ns.Print("eat & drink key cleared.")
    else
      ns.settings.consume.key = arg
      ns.Print("eat & drink key: |cffffffff" .. arg .. "|r (only while the button is up; otherwise the key works as before).")
    end
    C:BindKey(btn:IsShown())
    if btn:IsShown() then C:Prepare() end
  end)
end
