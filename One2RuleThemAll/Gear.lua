-- One2RuleThemAll - Gear sheet
-- A small "Gear list" button on the character sheet opens the Gear tab: one page
-- with everything about your character: every slot with item, item level,
-- required level, stats and Equip: effects, plus your stats, talents,
-- professions and the upgrades waiting in your bags. Made to be
-- screenshotted (or copied as text) and handed to an AI or a friend:
-- "what should I upgrade first?"

local _, ns = ...
local G = ns:NewModule("Gear")
local Get = ns.Get

local C, GREY, WHITE, GREEN, RED = "|cffe6b422", "|cff9d9d9d", "|cffffffff", "|cff40ff40", "|cffff5050"

local SLOT_ORDER = {
  { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrist" },
  { 10, "Hands" }, { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Ring 1" }, { 12, "Ring 2" },
  { 13, "Trinket 1" }, { 14, "Trinket 2" }, { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged/Wand" },
}

local QUALITY = { [0] = "grey", "white", "green", "blue", "purple", "orange" }

-- short stat names: ITEM_MOD_INTELLECT_SHORT -> "Intellect"
local function StatName(key)
  local g = _G[key]
  if type(g) == "string" and g ~= "" and not g:find("%%") then return g end
  return (key:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " "):lower())
end

local SKIP_STAT = { ITEM_MOD_DAMAGE_PER_SECOND_SHORT = true }

local function StatsText(link)
  local stats = Get(C_Item.GetItemStats, link)
  if type(stats) ~= "table" then return "" end
  local parts = {}
  for key, v in pairs(stats) do
    if type(v) == "number" and not ns.IsSecret(v) and not SKIP_STAT[key] and v ~= 0 then
      parts[#parts + 1] = string.format("%+d %s", v, StatName(key))
    end
  end
  table.sort(parts)
  local dps = stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
  if type(dps) == "number" and not ns.IsSecret(dps) and dps > 0 then
    table.insert(parts, 1, string.format("%.1f dps", dps))
  end
  return table.concat(parts, ", ")
end

-- green "Equip:" / "Use:" / "Chance on hit:" lines from the item tooltip
local function EffectLines(slot)
  local TI = _G.C_TooltipInfo
  if not (TI and TI.GetInventoryItem) then return {} end
  local data = Get(TI.GetInventoryItem, "player", slot)
  local out = {}
  if type(data) ~= "table" or type(data.lines) ~= "table" then return out end
  for _, line in ipairs(data.lines) do
    local t = line.leftText
    if type(t) == "string" and not ns.IsSecret(t)
      and (t:find("^Equip:") or t:find("^Use:") or t:find("^Chance on hit:")) then
      out[#out + 1] = t
    end
  end
  return out
end

local function ItemInfo(link)
  local fn = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
  local ok, name, _, quality, ilvl, minLevel, _, subType = pcall(fn, link)
  if not ok or not name or ns.IsSecret(name) then return nil end
  local okL, eff = pcall(C_Item and C_Item.GetDetailedItemLevelInfo or _G.GetDetailedItemLevelInfo, link)
  return { name = name, quality = quality or 1, ilvl = (okL and type(eff) == "number" and eff) or ilvl or 0,
    minLevel = minLevel or 0, subType = subType }
end

local function Talents()
  local parts = {}
  local n = Get(_G.GetNumTalentTabs) or 0
  for i = 1, n do
    local ok, a, b, c, d, e = pcall(_G.GetTalentTabInfo, i)
    if ok then
      local name, pts
      if type(a) == "number" then name, pts = b, e else name, pts = a, c end
      if type(name) == "string" and type(pts) == "number" and not ns.IsSecret(pts) then
        parts[#parts + 1] = name .. " " .. pts
      end
    end
  end
  local free = Get(_G.UnitCharacterPoints, "player")
  local s = table.concat(parts, " / ")
  if type(free) == "number" and free > 0 then s = s .. "  (" .. free .. " unspent)" end
  return s
end

local function Stats()
  local parts = {}
  local names = { "Str", "Agi", "Sta", "Int", "Spi" }
  for i = 1, 5 do
    local _, eff = Get(UnitStat, "player", i)
    if type(eff) == "number" then parts[#parts + 1] = names[i] .. " " .. eff end
  end
  local _, armor = Get(UnitArmor, "player")
  if type(armor) == "number" then parts[#parts + 1] = "Armor " .. armor end
  local hp, mana = Get(UnitHealthMax, "player"), Get(UnitPowerMax, "player", 0)
  if type(hp) == "number" then parts[#parts + 1] = "HP " .. hp end
  if type(mana) == "number" and mana > 0 then parts[#parts + 1] = "Mana " .. mana end
  local sp = 0
  for school = 2, 7 do
    local v = Get(_G.GetSpellBonusDamage, school)
    if type(v) == "number" and v > sp then sp = v end
  end
  if sp > 0 then parts[#parts + 1] = "Spell dmg +" .. sp end
  local crit = Get(_G.GetSpellCritChance, 5)
  if type(crit) == "number" and crit > 0 then parts[#parts + 1] = string.format("Spell crit %.1f%%", crit) end
  return table.concat(parts, ", ")
end

---------------------------------------------------------------------------
-- Build the sheet: returns colored text and plain text
---------------------------------------------------------------------------
function G.Build()
  local col, plain = {}, {}
  local function Strip(t)
    t = t:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return t
  end
  local function add(colored, text) col[#col + 1] = colored; plain[#plain + 1] = text or Strip(colored) end

  local name = Get(UnitName, "player") or "?"
  local level = Get(UnitLevel, "player") or 0
  local race = Get(UnitRace, "player") or ""
  local className, classFile = Get(UnitClass, "player")
  add(string.format("%s%s|r  level %d %s %s  (WoW Forever)", ns.ClassColor(classFile), name, level, race, className or ""))
  local tal = Talents()
  if tal ~= "" then add(GREY .. "Talents:|r " .. tal) end
  local st = Stats()
  if st ~= "" then add(GREY .. "Stats:|r " .. st) end
  local _, eq = Get(_G.GetAverageItemLevel)
  if type(eq) == "number" then add(string.format("%sItem level:|r %.1f", GREY, eq)) end
  add("")

  for _, s in ipairs(SLOT_ORDER) do
    local slot, label = s[1], s[2]
    local link = Get(GetInventoryItemLink, "player", slot)
    local info = link and ItemInfo(link)
    if not info then
      add(string.format("%s%-11s|r %sEMPTY|r", GREY, label .. ":", RED), string.format("%s: EMPTY", label))
    else
      local stats = StatsText(link)
      local q = QUALITY[info.quality] or ""
      local head = string.format("%s%-11s|r %s  %silvl %d, req %d, %s%s|r", GREY, label .. ":", link, GREY,
        info.ilvl, info.minLevel, q, info.subType and (", " .. info.subType) or "")
      local plainHead = string.format("%s: %s (ilvl %d, req %d, %s%s)", label, info.name, info.ilvl, info.minLevel, q,
        info.subType and (", " .. info.subType) or "")
      if stats ~= "" then head = head .. "  " .. WHITE .. stats .. "|r"; plainHead = plainHead .. "  " .. stats end
      add(head, plainHead)
      for _, e in ipairs(EffectLines(slot)) do add("              " .. GREEN .. e .. "|r", "    " .. e) end
    end
  end

  -- bag upgrades the advisor found
  if ns.Advisor and ns.Advisor.ScanBags and not InCombatLockdown() then
    local r = ns.Advisor.ScanBags()
    if #r.upgrades > 0 then
      add("")
      add(C .. "Upgrades in bags (addon's guess):|r")
      for _, u in ipairs(r.upgrades) do add("   " .. u.link .. "  " .. u.text) end
    end
  end
  -- professions
  if ns.Plan and ns.Plan.Professions then
    local p = {}
    for pname, v in pairs(ns.Plan.Professions()) do p[#p + 1] = pname .. " " .. v.rank .. "/" .. v.max end
    table.sort(p)
    if #p > 0 then add(""); add(GREY .. "Professions:|r " .. table.concat(p, ", ")) end
  end
  add("")
  add(GREY .. "Ask: \"I'm leveling this character. Which slots are weakest, what should I replace first, and where do I get it at my level?\"|r")
  return table.concat(col, "\n"), table.concat(plain, "\n")
end

---------------------------------------------------------------------------
-- Gear tab in the main window, plus a small copy box
---------------------------------------------------------------------------
function G.Render()
  if InCombatLockdown() then return GREY .. "Item details are hidden in combat; this fills in after the fight.|r" end
  local colored, plain = G.Build()
  G.plain = plain
  return colored
end

local function CopyBox()
  if G.copy then return G.copy end
  local f = CreateFrame("Frame", "One2RuleThemAllGearCopy", UIParent, _G.BackdropTemplateMixin and "BackdropTemplate" or nil)
  f:SetSize(560, 360)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.03, 0.03, 0.05, 0.97)
    f:SetBackdropBorderColor(0.9, 0.7, 0.15, 1)
  end
  tinsert(UISpecialFrames, "One2RuleThemAllGearCopy")
  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 12, -10)
  title:SetText("Gear list - press Ctrl+C to copy")
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 12, -32)
  scroll:SetPoint("BOTTOMRIGHT", -30, 12)
  f.edit = CreateFrame("EditBox", nil, scroll)
  f.edit:SetMultiLine(true)
  f.edit:SetAutoFocus(false)
  f.edit:SetFontObject(ChatFontNormal)
  f.edit:SetWidth(510)
  f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
  scroll:SetScrollChild(f.edit)
  f:Hide()
  G.copy = f
  return f
end

function G.ShowCopy()
  if InCombatLockdown() then ns.Print("item details are hidden in combat; try after the fight.") return end
  local _, plain = G.Build()
  local f = CopyBox()
  f.edit:SetText(plain)
  f:Show()
  f.edit:SetFocus()
  f.edit:HighlightText()
end

local AddCopyButton

-- open the main window on the Gear tab (or close it if it's already there)
function G.Toggle()
  local UI = ns.UI
  if not (UI and UI.win) then return end
  AddCopyButton()
  if UI.win:IsShown() and ns.settings.tab == "gear" then UI.win:Hide() return end
  UI.win:Show()
  UI:SelectTab("gear")
end

function AddCopyButton()
  local UI = ns.UI
  if not (UI and UI.win and UI.win.viewBtn) or G.copyBtn then return end
  local b = CreateFrame("Button", nil, UI.win, "UIPanelButtonTemplate")
  b:SetSize(86, 20)
  b:SetPoint("RIGHT", UI.win.viewBtn, "LEFT", -6, 0)
  b:SetText("Copy text")
  b:SetScript("OnClick", G.ShowCopy)
  b:SetShown(UI.win:IsShown() and ns.settings.tab == "gear")
  G.copyBtn = b
  hooksecurefunc(UI, "Refresh", function()
    b:SetShown(UI.win:IsShown() and ns.settings.tab == "gear")
  end)
end

---------------------------------------------------------------------------
-- Button on the character sheet
---------------------------------------------------------------------------
local function AddButton()
  if G.button or not _G.PaperDollFrame then return end
  local host = _G.CharacterModelScene or _G.CharacterModelFrame or _G.PaperDollFrame
  local b = CreateFrame("Button", "One2RuleThemAllGearButton", _G.PaperDollFrame, "UIPanelButtonTemplate")
  b:SetSize(70, 18)
  b:SetPoint("TOPLEFT", host, "TOPLEFT", 4, -4)
  b:SetText("Gear list")
  b:SetFrameLevel((host:GetFrameLevel() or 1) + 10)
  b:SetScript("OnClick", G.Toggle)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Gear list", 1, 0.82, 0)
    GameTooltip:AddLine("Opens the Gear tab: all slots, stats and bag upgrades on one page.\nScreenshot it or use Copy text and ask an AI what to upgrade.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  G.button = b
end

function G:OnLogin()
  AddButton()
  if not G.button and _G.CharacterFrame then
    _G.CharacterFrame:HookScript("OnShow", AddButton)
  end
  if ns.UI then
    ns.UI.extraTabs = ns.UI.extraTabs or {}
    ns.UI.extraTabs.gear = G.Render
  end
  -- the main window is created by UI.lua, which logs in after this module
  AddCopyButton()
  ns:After(0, AddCopyButton)
  ns:Command("gear", "- Gear tab: every slot with stats, to screenshot or copy", G.Toggle)
  ns:On("PLAYER_EQUIPMENT_CHANGED", function()
    local UI = ns.UI
    if UI and UI.win and UI.win:IsShown() and ns.settings.tab == "gear" and not InCombatLockdown() then UI:Refresh() end
  end)
end
