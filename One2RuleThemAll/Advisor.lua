-- One2RuleThemAll - Advisor
-- Tells you what to do with an item, everywhere you see it:
--   UPGRADE +x%  better than what you wear (Forever stat weights)
--   KEEP         profession material, quest item, useful consumable,
--                or an upgrade once you reach its level
--   SELL         grey, too weak, or soulbound and unusable
--   AH           bind-on-equip you can't use or don't need: worth more on
--                the Auction House than at a vendor
-- Plus: chat note when an upgrade lands in your bags, and the best quest
-- reward highlighted at turn-in.
--
-- Item stats are only readable out of combat on WoW Forever; the advisor
-- simply stays quiet in combat.

local _, ns = ...
local A = ns:NewModule("Advisor")
local Get = ns.Get

---------------------------------------------------------------------------
-- Stat weights (from WoW Forever leveling guides; Stamina raised after the
-- Dec 1 hotfix that made it worth 15 health per point)
---------------------------------------------------------------------------
local CASTER = {
  ITEM_MOD_SPELL_POWER_SHORT = 1.0, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 1.0,
  ITEM_MOD_HIT_RATING_SHORT = 0.8, ITEM_MOD_HIT_SPELL_RATING_SHORT = 0.8,
  ITEM_MOD_CRIT_RATING_SHORT = 0.7, ITEM_MOD_CRIT_SPELL_RATING_SHORT = 0.7,
  ITEM_MOD_POWER_REGEN0_SHORT = 0.6, ITEM_MOD_MANA_REGENERATION_SHORT = 0.6,
  ITEM_MOD_INTELLECT_SHORT = 0.55, ITEM_MOD_STAMINA_SHORT = 0.45, ITEM_MOD_SPIRIT_SHORT = 0.35,
  ITEM_MOD_SPELL_HEALING_DONE_SHORT = 0.3, RESISTANCE0_NAME = 0.01,
}
local PHYSICAL = {
  ITEM_MOD_STRENGTH_SHORT = 1.0, ITEM_MOD_AGILITY_SHORT = 1.0, ITEM_MOD_ATTACK_POWER_SHORT = 0.5,
  ITEM_MOD_HIT_RATING_SHORT = 0.9, ITEM_MOD_CRIT_RATING_SHORT = 0.9, ITEM_MOD_EXPERTISE_RATING_SHORT = 0.5,
  ITEM_MOD_STAMINA_SHORT = 0.55, ITEM_MOD_INTELLECT_SHORT = 0.05, ITEM_MOD_SPIRIT_SHORT = 0.05,
  RESISTANCE0_NAME = 0.02,
}
local HYBRID = {}
for k, v in pairs(CASTER) do HYBRID[k] = v * 0.6 end
for k, v in pairs(PHYSICAL) do HYBRID[k] = (HYBRID[k] or 0) + v * 0.6 end

local ROLE = { MAGE = CASTER, WARLOCK = CASTER, PRIEST = CASTER,
  WARRIOR = PHYSICAL, ROGUE = PHYSICAL, HUNTER = PHYSICAL,
  PALADIN = HYBRID, SHAMAN = HYBRID, DRUID = HYBRID }

-- what each class can use (armor subclass IDs; weapon subclass IDs)
local ARMOR = {
  MAGE = { [1] = 1 }, WARLOCK = { [1] = 1 }, PRIEST = { [1] = 1 },
  ROGUE = { [1] = 1, [2] = 1 }, DRUID = { [1] = 1, [2] = 1 },
  HUNTER = { [1] = 1, [2] = 1, [3] = 40 }, SHAMAN = { [1] = 1, [2] = 1, [3] = 40, [6] = 1 },
  PALADIN = { [1] = 1, [2] = 1, [3] = 1, [4] = 40, [6] = 1 }, WARRIOR = { [1] = 1, [2] = 1, [3] = 1, [4] = 40, [6] = 1 },
}
local WEAPON = {
  MAGE = { [7] = 1, [10] = 1, [15] = 1, [19] = 1 }, WARLOCK = { [7] = 1, [10] = 1, [15] = 1, [19] = 1 },
  PRIEST = { [4] = 1, [10] = 1, [15] = 1, [19] = 1 },
  ROGUE = { [2] = 1, [3] = 1, [4] = 1, [7] = 1, [13] = 1, [15] = 1, [16] = 1, [18] = 1 },
  DRUID = { [4] = 1, [5] = 1, [6] = 1, [10] = 1, [13] = 1, [15] = 1 },
  HUNTER = { [0] = 1, [1] = 1, [2] = 1, [3] = 1, [6] = 1, [7] = 1, [8] = 1, [10] = 1, [13] = 1, [15] = 1, [16] = 1, [18] = 1 },
  SHAMAN = { [0] = 1, [1] = 1, [4] = 1, [5] = 1, [10] = 1, [13] = 1, [15] = 1 },
  PALADIN = { [0] = 1, [1] = 1, [4] = 1, [5] = 1, [6] = 1, [7] = 1, [8] = 1 },
  WARRIOR = { [0] = 1, [1] = 1, [2] = 1, [3] = 1, [4] = 1, [5] = 1, [6] = 1, [7] = 1, [8] = 1, [10] = 1, [13] = 1, [15] = 1, [16] = 1, [18] = 1 },
}

-- equip location -> inventory slots to compare with
local SLOTS = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_SHIELD = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

local function Class() local _, c = Get(UnitClass, "player"); return c or "MAGE" end

-- name, link, quality, ilvl, minLevel, type, subType, stack, equipLoc, icon,
-- sellPrice, classID, subclassID, bindType
local function Info(item)
  local fn = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
  local ok, name, link, quality, ilvl, minLevel, _, _, _, equipLoc, _, sell, classID, subID, bind = pcall(fn, item)
  if not ok or not name or ns.IsSecret(name) then return nil end
  return { name = name, link = link, quality = quality or 1, minLevel = minLevel or 0, equipLoc = equipLoc or "",
    sell = sell or 0, classID = classID, subID = subID, bind = bind or 0 }
end

local function Usable(info, class, level)
  if info.classID == 4 then         -- armor
    if info.equipLoc == "INVTYPE_CLOAK" or info.subID == 0 then return true end
    local need = (ARMOR[class] or {})[info.subID]
    return need ~= nil and level >= need
  elseif info.classID == 2 then     -- weapon
    return (WEAPON[class] or {})[info.subID] ~= nil
  end
  return false
end

---------------------------------------------------------------------------
-- Spell damage, including single-school bonuses ("+7 Frost damage")
---------------------------------------------------------------------------
-- main school first; the others the class casts count a quarter
local SCHOOLS = {
  MAGE = { "frost", "fire", "arcane" }, WARLOCK = { "shadow", "fire" }, PRIEST = { "shadow", "holy" },
  PALADIN = { "holy" }, SHAMAN = { "nature", "fire", "frost" }, DRUID = { "nature", "arcane" },
}
local SCHOOL_NAMES = { "arcane", "fire", "frost", "holy", "nature", "shadow" }
-- several keys can describe the same bonus, so these are never summed
local SPELL_KEYS = { ITEM_MOD_SPELL_POWER_SHORT = true, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = true }
local HEAL_KEY = "ITEM_MOD_SPELL_HEALING_DONE_SHORT"

-- a mage with most talent points in another tree uses that tree's school
local function MainSchool(class)
  local list = SCHOOLS[class]
  if not list then return nil end
  if class == "MAGE" and _G.GetTalentTabInfo then
    local top, school = 0, nil
    for i, name in ipairs({ "arcane", "fire", "frost" }) do
      local ok, a, _, c, _, e = pcall(_G.GetTalentTabInfo, i)
      local pts = ok and (type(a) == "number" and e or c)
      if type(pts) == "number" and not ns.IsSecret(pts) and pts > top then top, school = pts, name end
    end
    if school then return school end
  end
  return list[1]
end

local function SchoolWeight(school, class)
  if school == MainSchool(class) then return 1 end
  for _, s in ipairs(SCHOOLS[class] or {}) do if s == school then return 0.25 end end
  return 0
end

-- What the tooltip says: all-school damage, and { frost = 7, ... }
local function TooltipSpellDamage(link)
  local all, schools = 0, {}
  local TI = _G.C_TooltipInfo
  local data = TI and TI.GetHyperlink and Get(TI.GetHyperlink, link)
  if type(data) ~= "table" or type(data.lines) ~= "table" then return all, schools end
  for _, line in ipairs(data.lines) do
    local t = line.leftText
    if type(t) == "string" and not ns.IsSecret(t) then
      t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " "):lower()
      local n = t:match("^equip: increases damage and healing done by magical spells and effects by up to (%d+)")
        or t:match("^%+(%d+) spell damage") or t:match("^%+(%d+) spell power")
      if n then all = all + tonumber(n) end
      local school, v = t:match("^equip: increases damage done by (%a+) spells and effects by up to (%d+)")
      if not school then v, school = t:match("^%+(%d+) (%a+) spell damage") end
      if school then schools[school] = (schools[school] or 0) + tonumber(v) end
    end
  end
  return all, schools
end

local function SpellScore(link, stats, w, class)
  local weight = w.ITEM_MOD_SPELL_POWER_SHORT
  if not weight then return 0 end
  local all, schools = TooltipSpellDamage(link)
  local heal, fromStats = 0, {}
  for key, v in pairs(stats) do
    if type(v) == "number" and not ns.IsSecret(v) then
      if SPELL_KEYS[key] then all = math.max(all, v)
      elseif key == HEAL_KEY then heal = v
      else
        local label = (key .. " " .. tostring(_G[key] or "")):lower()
        if label:find("damage") and not label:find("resist") then
          for _, s in ipairs(SCHOOL_NAMES) do if label:find(s) then fromStats[s] = v end end
        end
      end
    end
  end
  local score = all * weight + math.max(0, heal - all) * (w[HEAL_KEY] or 0)
  for _, s in ipairs(SCHOOL_NAMES) do
    score = score + math.max(schools[s] or 0, fromStats[s] or 0) * weight * SchoolWeight(s, class)
  end
  return score
end

function A.Score(link, class)
  local stats = Get(C_Item.GetItemStats, link)
  if type(stats) ~= "table" then return 0 end
  class = class or Class()
  local w = ROLE[class] or CASTER
  local score = SpellScore(link, stats, w, class)
  for key, v in pairs(stats) do
    if type(v) == "number" and not ns.IsSecret(v) then
      local weight = w[key]
      if weight and not SPELL_KEYS[key] and key ~= HEAL_KEY then
        -- classic-style items give hit/crit as whole percent: worth ~10 points each
        if key:find("HIT") or key:find("CRIT") then if v <= 5 then v = v * 10 end end
        score = score + v * weight
      end
    end
  end
  local info = Info(link)
  local dps = stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT
  if type(dps) == "number" and info then
    if w == CASTER then
      if info.subID == 19 then score = score + dps * 1.5 end      -- wands matter, other weapon DPS doesn't
    else
      score = score + dps * (w == PHYSICAL and 3 or 1.5)
    end
  end
  return score
end

local function Equipped(slot)
  local link = Get(_G.GetInventoryItemLink, "player", slot)
  return link
end

-- best comparison against what's worn; returns delta score, old link
local function Compare(info, link, class)
  local slots = SLOTS[info.equipLoc]
  if not slots then return nil end
  local new = A.Score(link, class)
  local worst, worstLink
  for _, s in ipairs(slots) do
    local old = Equipped(s)
    local sc = old and A.Score(old, class) or 0
    if not worst or sc < worst then worst, worstLink = sc, old end
  end
  -- two-hander vs main hand + off hand
  if info.equipLoc == "INVTYPE_2HWEAPON" then
    local oh = Equipped(17)
    if oh then worst = worst + A.Score(oh, class) end
  end
  if (info.equipLoc == "INVTYPE_WEAPONOFFHAND" or info.equipLoc == "INVTYPE_HOLDABLE" or info.equipLoc == "INVTYPE_SHIELD") then
    local mh = Equipped(16)
    local mhInfo = mh and Info(mh)
    if mhInfo and mhInfo.equipLoc == "INVTYPE_2HWEAPON" then
      return new - A.Score(mh, class) * 0.5, mh, new   -- needs a one-hander too: rough
    end
  end
  return new - (worst or 0), worstLink, new, worst or 0
end

local function KeepReason(info, itemID)
  local Dk = ns.Data and ns.Data.keep and ns.Data.keep[itemID]
  if Dk then return Dk end
  if info.classID == 12 then return "quest item" end
  if info.classID == 7 then
    if info.subID == 9 then return "herb (Alchemy)" end
    if info.subID == 5 then return "cloth (First Aid / Tailoring)" end
    if info.subID == 8 then return "meat (Cooking)" end
    return "trade material"
  end
  return nil
end

local function Judge(link, bound)
  if not link or InCombatLockdown() then return nil end
  local info = Info(link)
  if not info then return nil end
  local itemID = tonumber(link:match("item:(%d+)"))
  local class = Class()
  local level = Get(UnitLevel, "player") or 1

  local keep = KeepReason(info, itemID)
  if keep then return "KEEP", keep end
  if info.quality == 0 then return "SELL", "grey item" .. (info.sell > 0 and (" (" .. ns.Money(info.sell) .. ")") or "") end

  if SLOTS[info.equipLoc] then
    -- the item you're wearing (character sheet, or the "Equipped" compare
    -- tooltip): nothing to recommend, it would only compare with itself
    for _, sl in ipairs(SLOTS[info.equipLoc]) do
      local worn = Equipped(sl)
      if worn and tonumber(worn:match("item:(%d+)")) == itemID then return nil end
    end
    if not Usable(info, class, level) then
      if bound or info.bind == 1 then return "SELL", "your class can't use it" end
      if info.quality >= 2 then return "AH", "can't use it, but it's bind-on-equip" end
      return "SELL", "your class can't use it"
    end
    local delta, oldLink, new, old = Compare(info, link, class)
    if not delta then return nil end
    local pct = (old and old > 0) and (delta / old * 100) or nil
    local oldName = oldLink and (Info(oldLink) or {}).name or "empty slot"
    if delta > 0.5 then
      -- a tiny old score makes the percentage meaningless ("+1189%")
      if pct and pct > 200 then pct = nil end
      local txt = pct and string.format("+%d%% vs %s", math.floor(pct + 0.5), oldName) or ("better than " .. oldName)
      if info.minLevel > level then return "KEEP", "upgrade at level " .. info.minLevel .. " (" .. txt .. ")" end
      return "UPGRADE", txt
    end
    if bound or info.bind == 1 then return "SELL", "weaker than your " .. oldName end
    if info.quality >= 2 then return "AH", "weaker than your " .. oldName .. "; bind-on-equip sells well" end
    return "SELL", "weaker than your " .. oldName
  end

  if info.classID == 0 and info.minLevel > 0 and info.minLevel < level - 15 then
    return "SELL", "consumable far below your level"
  end
  return nil
end

-- Returns verdict, text (or nil when there's nothing useful to say).
function A.Evaluate(link, bound)
  local verdict, text = Judge(link, bound)
  if verdict == "SELL" then
    local info = Info(link)
    -- no vendor price: "SELL" is impossible advice, and such items often
    -- start or belong to something (readable, unique, quest-related)
    if info and info.sell <= 0 then
      if info.quality == 0 then return "KEEP", "can't be sold; check what it does before deleting it" end
      return nil
    end
  end
  return verdict, text
end

local COLORS = { UPGRADE = "|cff40ff40", KEEP = "|cff80ccff", SELL = "|cffff8040", AH = "|cffffd200" }

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------
local function AddLine(tt, link)
  if not ns.settings.advisor.tooltips or not link then return end
  local verdict, text = A.Evaluate(link)
  if not verdict then return end
  tt:AddLine(ns.C .. "One2Rule:|r " .. COLORS[verdict] .. verdict .. "|r  " .. text, 1, 1, 1, true)
end

local function HookTooltips()
  local TDP = _G.TooltipDataProcessor
  if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
      if tt ~= GameTooltip and tt ~= _G.ItemRefTooltip then return end
      local ok, _, link = pcall(tt.GetItem, tt)
      if ok and link and not ns.IsSecret(link) then ns.safecall(AddLine, tt, link) end
    end)
  elseif GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt)
      local ok, _, link = pcall(tt.GetItem, tt)
      if ok and link then ns.safecall(AddLine, tt, link) end
    end)
  end
end

---------------------------------------------------------------------------
-- Bags: scan for upgrades and a sell/keep summary
---------------------------------------------------------------------------
local notified = {}

function A.ScanBags()
  local res = { upgrades = {}, sell = {}, sellValue = 0, keep = {}, ah = {} }
  local CC = _G.C_Container
  if not CC or InCombatLockdown() then return res end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, (Get(CC.GetContainerNumSlots, bag) or 0) do
      local link = Get(CC.GetContainerItemLink, bag, slot)
      if link then
        local ci = Get(CC.GetContainerItemInfo, bag, slot)
        local count = type(ci) == "table" and ci.stackCount or 1
        local verdict, text = A.Evaluate(link, type(ci) == "table" and ci.isBound)
        if verdict == "UPGRADE" then
          res.upgrades[#res.upgrades + 1] = { link = link, text = text }
        elseif verdict == "SELL" then
          local info = Info(link)
          res.sell[#res.sell + 1] = { link = link, text = text }
          res.sellValue = res.sellValue + (info and info.sell or 0) * count
        elseif verdict == "AH" then
          res.ah[#res.ah + 1] = { link = link, text = text }
        elseif verdict == "KEEP" then
          res.keep[text] = (res.keep[text] or 0) + count
        end
      end
    end
  end
  return res
end

ns:On("BAG_UPDATE_DELAYED", function()
  if not (ns.ready and ns.settings.advisor.upgrades) or InCombatLockdown() then return end
  ns:After(1, function()
    for _, u in ipairs(A.ScanBags().upgrades) do
      if not notified[u.link] then
        notified[u.link] = true
        ns.Print("|cff40ff40Upgrade in your bags:|r " .. u.link .. "  " .. u.text .. ". Right-click it to equip.")
      end
    end
  end)
end)

---------------------------------------------------------------------------
-- Quest rewards: highlight the best choice
---------------------------------------------------------------------------
local glow

local function RewardButton(i)
  if _G.QuestInfo_GetRewardButton and _G.QuestInfoFrame and QuestInfoFrame.rewardsFrame then
    local ok, b = pcall(QuestInfo_GetRewardButton, QuestInfoFrame.rewardsFrame, i)
    if ok and b then return b end
  end
  return _G["QuestInfoRewardsFrameQuestInfoItem" .. i]
end

local function JudgeRewards(retry)
  local n = Get(_G.GetNumQuestChoices) or 0
  if n < 2 then return end
  local best, bestDelta, priciest, priciestValue
  for i = 1, n do
    local link = Get(_G.GetQuestItemLink, "choice", i)
    if not link then
      if not retry then ns:After(1, function() JudgeRewards(true) end) end
      return
    end
    local info = Info(link)
    if info then
      if info.sell > (priciestValue or -1) then priciest, priciestValue = i, info.sell end
      if SLOTS[info.equipLoc] and Usable(info, Class(), Get(UnitLevel, "player") or 1) then
        local delta = Compare(info, link, Class())
        if delta and delta > 0.5 and (not bestDelta or delta > bestDelta) then best, bestDelta = i, delta end
      end
    end
  end
  local pick = best or priciest
  if not pick then return end
  local link = Get(_G.GetQuestItemLink, "choice", pick)
  if best then
    ns.Print("|cff40ff40Best reward:|r " .. tostring(link) .. " (upgrade for you).")
  else
    ns.Print("|cffffd200No upgrade among the rewards.|r Highest vendor value: " .. tostring(link) ..
      " (" .. ns.Money(priciestValue or 0) .. ").")
  end
  local btn = RewardButton(pick)
  if btn then
    glow = glow or btn:CreateTexture(nil, "OVERLAY")
    if glow:GetParent() ~= btn then
      glow = btn:CreateTexture(nil, "OVERLAY")
    end
    glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    glow:SetBlendMode("ADD")
    glow:SetAllPoints(btn)
    glow:SetVertexColor(best and 0.3 or 1, best and 1 or 0.85, best and 0.3 or 0.2)
    glow:Show()
  end
end

ns:On("QUEST_COMPLETE", function()
  if ns.ready and ns.settings.advisor.rewards then ns:After(0, function() JudgeRewards(false) end) end
end)
ns:On("QUEST_FINISHED", function() if glow then glow:Hide() end end)

function A:OnLogin()
  HookTooltips()
  ns:Command("bags", "- bag check: upgrades, what to sell, what to keep", function()
    local r = A.ScanBags()
    ns.Print(string.format("bag check: %d upgrade(s), %d to sell (%s), %d for the AH.", #r.upgrades, #r.sell,
      ns.Money(r.sellValue), #r.ah))
    for _, u in ipairs(r.upgrades) do DEFAULT_CHAT_FRAME:AddMessage("  |cff40ff40UPGRADE|r " .. u.link .. " " .. u.text) end
    for _, u in ipairs(r.ah) do DEFAULT_CHAT_FRAME:AddMessage("  |cffffd200AH|r " .. u.link .. " " .. u.text) end
  end)
end
