-- One2RuleThemAll - Plan
-- The "what now?" brain:
--   * Next steps: a prioritized to-do list from your quest log, level,
--     talents, trainer, bags and professions
--   * Level-up card: what this level unlocks (spells and costs, talent
--     point, zones, dungeons, profession ranks)
--   * Profession coach: current step, materials in your bags, trainers
-- Shown in the window's "Plan" tab; the level-up card pops up on ding.

local _, ns = ...
local Plan = ns:NewModule("Plan")
local Get = ns.Get

local C, GREY, WHITE, GREEN, RED, YELLOW = "|cffe6b422", "|cff9d9d9d", "|cffffffff", "|cff40ff40", "|cffff6060", "|cffffff40"

local function Level() return Get(UnitLevel, "player") or 1 end
local function Faction() return Get(UnitFactionGroup, "player") end
local function ClassFile() local _, c = Get(UnitClass, "player"); return c end

---------------------------------------------------------------------------
-- Professions (GetProfessions, with a skill-line fallback for Cooking etc.)
---------------------------------------------------------------------------
function Plan.Professions()
  local out = {}
  local ok, a, b, c, d, e, f = pcall(_G.GetProfessions)
  if ok then
    for _, idx in ipairs({ a or 0, b or 0, c or 0, d or 0, e or 0, f or 0 }) do
      if idx ~= 0 then
        local ok2, name, _, rank, max = pcall(GetProfessionInfo, idx)
        if ok2 and name and not ns.IsSecret(name) then out[name] = { rank = rank or 0, max = max or 0 } end
      end
    end
  end
  local TS = _G.C_TradeSkillUI
  for name, p in pairs(ns.Data.professions) do
    if not out[name] and TS and TS.GetProfessionInfoBySkillLineID then
      local info = Get(TS.GetProfessionInfoBySkillLineID, p.skillLine)
      if type(info) == "table" and (info.maxSkillLevel or 0) > 0 then
        out[name] = { rank = info.skillLevel or 0, max = info.maxSkillLevel or 0 }
      end
    end
  end
  return out
end

local function Count(itemID)
  local fn = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
  return Get(fn, itemID) or 0
end

local function ItemName(id)
  local fn = (C_Item and C_Item.GetItemNameByID) or nil
  return (fn and Get(fn, id)) or ("item " .. id)
end

function Plan.ProfessionAdvice(name, p)
  local data = ns.Data.professions[name]
  if not data then return nil end
  local lines = {}
  local step
  for _, s in ipairs(data.steps) do
    if p.rank >= s[1] and p.rank < s[2] then step = s break end
  end
  -- rank gates
  local lvl = Level()
  if p.rank >= p.max - 5 and p.max > 0 then
    local nextRank = (p.max == 75 and "Journeyman (needs skill 50, level 10)")
      or (p.max == 150 and "Expert (skill 125+, level 20)")
      or (p.max == 225 and "Artisan (skill 200+, level 35)") or nil
    if nextRank then lines[#lines + 1] = RED .. "Capped soon: train " .. nextRank .. "|r" end
  end
  if step then
    lines[#lines + 1] = step[3]
    if step[4] then
      local have = {}
      for _, id in ipairs(step[4]) do have[#have + 1] = Count(id) .. "x " .. ItemName(id) end
      lines[#lines + 1] = GREY .. "In your bags: " .. table.concat(have, ", ") .. "|r"
    end
  end
  if p.rank < 20 then lines[#lines + 1] = YELLOW .. "Camping 101: reach skill 20 for a camp object and XP.|r" end
  if data.trainers then
    local t = data.trainers[1]
    lines[#lines + 1] = GREY .. "Trainer: " .. t[1] .. " (" .. t[2] .. " " .. t[3] .. ", " .. t[4] .. ")  /o2r trainer " ..
      name:lower():gsub(" ", "") .. "|r"
  end
  lines[#lines + 1] = GREY .. (data.note or data.why or "") .. "|r"
  return lines
end

---------------------------------------------------------------------------
-- Next steps
---------------------------------------------------------------------------
function Plan.NextSteps()
  local steps = {}
  local function add(prio, text) steps[#steps + 1] = { prio = prio, text = text } end
  local lvl = Level()
  local Q = ns.Quests

  -- talents
  local CT = _G.C_ClassTalents
  local unspent = CT and Get(CT.HasUnspentTalentPoints)
  if unspent then add(1, YELLOW .. "Spend your talent point(s)|r  (press N)") end

  -- trainer
  local T = ns.Trainer and ns.Trainer.Overdue()
  local spells = ns.Data.classSpells[ClassFile() or ""]
  if T then
    add(2, YELLOW .. "Visit your class trainer|r  (" .. T .. " levels since your last visit)")
  elseif spells and spells[lvl] and (ns.char.lastTrainLevel or 0) < lvl then
    add(2, YELLOW .. "New spells at your trainer|r: " .. table.concat(spells[lvl].spells, ", "))
  end

  -- quests
  local turnIn, now, low, high, dungeon = {}, {}, {}, {}, {}
  for _, e in ipairs(Q and Q.list or {}) do
    if not e.isWaypoint and not e.isAvailable then
      local ql = e.level or lvl
      local isDungeon = (e.title or ""):find("%(Dungeon%)") or (e.title or ""):find("Dungeon")
      if e.complete then turnIn[#turnIn + 1] = e
      elseif isDungeon then dungeon[#dungeon + 1] = e
      elseif ql <= lvl - 6 then low[#low + 1] = e
      elseif ql >= lvl + 3 then high[#high + 1] = e
      else now[#now + 1] = e end
    end
  end
  local function names(list, max)
    local t = {}
    for i, e in ipairs(list) do
      if i > (max or 4) then t[#t + 1] = "+" .. (#list - (max or 4)) .. " more" break end
      t[#t + 1] = e.title .. (e.dist and (GREY .. " " .. Q.Yards(e.dist) .. "|r") or "")
    end
    return table.concat(t, ", ")
  end
  if #turnIn > 0 then
    -- group by the zone where you hand them in; zones ordered by their
    -- nearest turn-in, quests inside a zone nearest first
    local areas, byName = {}, {}
    for _, e in ipairs(turnIn) do
      local z = e.mapName or e.zone or "Unknown location"
      local home = byName[z]
      if not home then home = { name = z, list = {} }; byName[z] = home; areas[#areas + 1] = home end
      home.list[#home.list + 1] = e
      if e.dist and (not home.dist or e.dist < home.dist) then home.dist, home.near = e.dist, e end
    end
    local far = math.huge
    local function d(x) return x.dist or far end
    table.sort(areas, function(x, y) if d(x) ~= d(y) then return d(x) < d(y) end return x.name < y.name end)
    local lines = { GREEN .. "Turn in " .. #turnIn .. " finished quest(s):|r" }
    for _, a in ipairs(areas) do
      table.sort(a.list, function(x, y) if d(x) ~= d(y) then return d(x) < d(y) end return x.title < y.title end)
      lines[#lines + 1] = string.format("     %s%s|r%s", C, a.name,
        a.near and (GREY .. "  " .. Q.Describe(a.near) .. "|r") or "")
      for _, e in ipairs(a.list) do
        lines[#lines + 1] = "         " .. e.title .. (e.dist and (GREY .. "  " .. Q.Yards(e.dist) .. "|r") or "")
      end
    end
    add(3, table.concat(lines, "\n"))
  end
  if #now > 0 then add(4, "Do now (your level): " .. names(now, 5)) end
  if #dungeon > 0 then
    local d = ns.Data.DungeonsFor(lvl, Faction())
    add(5, "Dungeon quests: " .. names(dungeon) .. (d[1] and (GREY .. "  (fits now: " .. d[1].name .. ")|r") or ""))
  end
  if #low > 0 then add(6, GREY .. "Low level, quick XP or abandon:|r " .. names(low)) end
  if #high > 0 then add(7, GREY .. "Too hard for now, wait a few levels:|r " .. names(high)) end

  -- quests to pick up (Questie)
  local QB = ns.QuestieBridge
  if QB and QB.ready then
    local near = 0
    for _, e in ipairs(Q and Q.list or {}) do if e.isAvailable and e.dist and e.dist < 600 then near = near + 1 end end
    if near > 0 then add(4.5, YELLOW .. near .. " quest(s) to pick up nearby|r  (Quests tab > To pick up)") end
  elseif #now + #turnIn < 4 then
    add(8, GREY .. "Running low on quests? Install Questie to see the ones you haven't started.|r")
  end

  -- where to level
  local zonesNow, zonesSoon = ns.Data.ZonesFor(lvl, Faction())
  if #now + #turnIn < 3 and #zonesNow > 0 then
    local z = {}
    for _, zz in ipairs(zonesNow) do z[#z + 1] = zz.name .. " (" .. zz.min .. "-" .. zz.max .. ")" end
    add(8, "Few quests left here. Zones for your level: " .. table.concat(z, ", "))
  end
  if #zonesSoon > 0 then
    local z = {}
    for _, zz in ipairs(zonesSoon) do z[#z + 1] = zz.name .. " at " .. zz.min end
    add(9, GREY .. "Coming up: " .. table.concat(z, ", ") .. "|r")
  end

  -- bags
  if ns.Advisor and not InCombatLockdown() then
    local r = ns.Advisor.ScanBags()
    if #r.upgrades > 0 then add(2.5, GREEN .. "Equip upgrade(s) from your bags:|r " .. r.upgrades[1].link .. " " .. r.upgrades[1].text) end
    local free = ns.Coach and ns.Coach.FreeBagSlots()
    if free and free <= 4 and #r.sell > 0 then
      add(3.5, "Bags nearly full: " .. #r.sell .. " item(s) to sell for " .. ns.Money(r.sellValue) .. "  (/o2r bags)")
    end
  end

  -- professions: Camping 101 is quick XP
  for name, p in pairs(Plan.Professions()) do
    if ns.Data.professions[name] and (name == "Alchemy" or name == "Fishing" or name == "First Aid" or name == "Herbalism") and p.rank < 20 then
      add(6.5, "Camping 101: " .. name .. " " .. p.rank .. "/20 for a camp buff and XP")
    end
  end

  table.sort(steps, function(x, y) return x.prio < y.prio end)
  return steps
end

---------------------------------------------------------------------------
-- Level-up card
---------------------------------------------------------------------------
function Plan.LevelCard(level)
  local out = {}
  local add = function(s) out[#out + 1] = s end
  add(C .. "Level " .. level .. "!|r")
  local spells = ns.Data.classSpells[ClassFile() or ""]
  local s = spells and spells[level]
  if s then
    add(WHITE .. "New at your trainer|r (~" .. ns.Money(s.cost) .. " each):")
    add("  " .. table.concat(s.spells, ", "))
    if s.skip and #s.skip > 0 then add(GREY .. "  Short on gold? These can wait: " .. table.concat(s.skip, ", ") .. "|r") end
    if s.note then add(YELLOW .. "  " .. s.note .. "|r") end
  elseif level % 2 == 0 then
    add("New spell ranks are usually waiting at your class trainer.")
  end
  if level >= 10 then add("Talent point available: press " .. WHITE .. "N|r.") end
  for _, z in ipairs(ns.Data.zones) do
    if z.min == level and (not z.f or z.f == (Faction() == "Horde" and "H" or "A")) then add(GREEN .. "Zone opens: " .. z.name .. " (" .. z.min .. "-" .. z.max .. ")|r") end
  end
  for _, d in ipairs(ns.Data.dungeons) do
    if d.min == level + 1 or d.min == level then add(GREEN .. "Dungeon in range: " .. d.name .. (d.where and (" (" .. d.where .. ")") or "") .. "|r") end
  end
  if level == 10 then add("Professions: Journeyman rank (cap 150) is now trainable at skill 50.") end
  if level == 20 then add("Professions: Expert rank (cap 225) is now trainable at skill 125.") end
  if level == 35 then add("Professions: Artisan rank (cap 300) is now trainable at skill 200.") end
  add(GREY .. "Details and your next steps: /o2r plan|r")
  return table.concat(out, "\n")
end

local card
local function ShowCard(text)
  if not card then
    card = CreateFrame("Button", "One2RuleThemAllLevelCard", UIParent, _G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    card:SetSize(420, 160)
    card:SetPoint("TOP", UIParent, "TOP", 0, -160)
    card:SetFrameStrata("DIALOG")
    if card.SetBackdrop then
      card:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
      card:SetBackdropColor(0.03, 0.03, 0.06, 0.95)
      card:SetBackdropBorderColor(0.9, 0.7, 0.15, 1)
    end
    card.text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    card.text:SetPoint("TOPLEFT", 14, -12)
    card.text:SetWidth(392)
    card.text:SetJustifyH("LEFT")
    if card.text.SetSpacing then card.text:SetSpacing(3) end
    card.hint = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    card.hint:SetPoint("BOTTOMRIGHT", -10, 6)
    card.hint:SetText("click to close")
    card:SetScript("OnClick", function(self) self:Hide() end)
  end
  card.text:SetText(text)
  card:SetHeight(card.text:GetStringHeight() + 34)
  card.shownAt = GetTime()
  card:Show()
end

ns:On("PLAYER_LEVEL_UP", function(_, level)
  level = tonumber(level)
  if not (ns.ready and level and ns.settings.plan.levelCard) then return end
  ns:After(3, function() ShowCard(Plan.LevelCard(level)) end)
end)

---------------------------------------------------------------------------
-- Plan tab
---------------------------------------------------------------------------
local function H(t) return "\n" .. C .. t .. "|r\n" end

function Plan.Render()
  local out = {}
  local add = function(s) out[#out + 1] = s end
  local lvl = Level()

  local cap = ns.Session.ToCapText and ns.Session:ToCapText(nil, true)
  if cap then add(C .. "Road to|r " .. cap) add("") end
  add(C .. "Next steps|r")
  local steps = Plan.NextSteps()
  if #steps == 0 then add(GREEN .. "Nothing urgent. Keep questing!|r") end
  for i, s in ipairs(steps) do add(i .. ". " .. s.text) end

  local spells = ns.Data.classSpells[ClassFile() or ""]
  if spells then
    add(H("Your next trainer visits"))
    for L = lvl, lvl + 6 do
      local s = spells[L]
      if s then
        local skip = (s.skip and #s.skip > 0) and (GREY .. "  (can wait: " .. table.concat(s.skip, ", ") .. ")|r") or ""
        add(WHITE .. "Level " .. L .. "|r  ~" .. ns.Money(s.cost) .. " each: " .. table.concat(s.spells, ", ") .. skip)
      end
    end
  end

  add(H("Where to level"))
  local zonesNow, zonesSoon = ns.Data.ZonesFor(lvl, Faction())
  local z = {}
  for _, zz in ipairs(zonesNow) do z[#z + 1] = zz.name .. " " .. zz.min .. "-" .. zz.max end
  add("Zones now: " .. (#z > 0 and table.concat(z, ", ") or "-"))
  z = {}
  for _, zz in ipairs(zonesSoon) do z[#z + 1] = zz.name .. " at " .. zz.min end
  if #z > 0 then add(GREY .. "Soon: " .. table.concat(z, ", ") .. "|r") end
  local d = {}
  for _, dd in ipairs(ns.Data.DungeonsFor(lvl, Faction())) do d[#d + 1] = dd.name .. " " .. dd.min .. "-" .. dd.max end
  if #d > 0 then add("Dungeons: " .. table.concat(d, ", ")) end

  add(H("Professions"))
  local profs = Plan.Professions()
  local any = false
  for name, p in pairs(profs) do
    any = true
    add(WHITE .. name .. "|r  " .. p.rank .. " / " .. p.max)
    for _, l in ipairs(Plan.ProfessionAdvice(name, p) or {}) do add("   " .. l) end
  end
  if not any then add(GREY .. "No professions found.|r") end

  if ns.Advisor and not InCombatLockdown() then
    local r = ns.Advisor.ScanBags()
    add(H("Bags"))
    add(string.format("%s%d upgrade(s)|r, %d item(s) to sell (%s), %d for the Auction House.", GREEN, #r.upgrades,
      #r.sell, ns.Money(r.sellValue), #r.ah))
    for _, u in ipairs(r.upgrades) do add("   " .. GREEN .. "UPGRADE|r " .. u.link .. "  " .. u.text) end
    for _, u in ipairs(r.ah) do add("   |cffffd200AH|r " .. u.link .. "  " .. u.text) end
    local keep = {}
    for why, n in pairs(r.keep) do keep[#keep + 1] = n .. "x " .. why end
    if #keep > 0 then add("   |cff80ccffKEEP|r " .. table.concat(keep, ", ")) end
  end
  return table.concat(out, "\n")
end

function Plan:OnLogin()
  if ns.UI then
    ns.UI.extraTabs = ns.UI.extraTabs or {}
    ns.UI.extraTabs.plan = Plan.Render
  end
  ns:Command("plan", "- open the Plan tab (next steps, trainer, zones, professions, bags)", function()
    ns.settings.tab = "plan"
    if ns.UI then
      if not ns.UI.win:IsShown() then ns.UI:Toggle() else ns.UI:SelectTab("plan") end
    end
  end)
  ns:Command("levelcard", "- show the level-up card for your current level", function()
    ShowCard(Plan.LevelCard(Level()))
  end)
  ns:Command("trainer", "<fishing> - waypoint to a profession trainer", function(arg)
    arg = ns.Trim(arg):lower()
    for name, p in pairs(ns.Data.professions) do
      if name:lower():gsub(" ", "") == arg and p.trainers then
        local t = p.trainers[1]
        local map = ns.Data.trainerMaps[t[2]]
        if map and ns.Quests then ns.Quests.AddWaypoint(map, t[3] / 100, t[4] / 100, t[1] .. " (" .. name .. " trainer)") end
        return
      end
    end
    ns.Print("known trainers: fishing")
  end)
  ns:Every(function()
    if card and card:IsShown() and card.shownAt and GetTime() - card.shownAt > 45 then card:Hide() end
  end)
end
