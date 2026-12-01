-- One2RuleThemAll - Quests
-- Distance and direction to every quest in your log, plus a floating arrow.
--
-- Where a quest is, best source first:
--   1. "map"    the game's own quest marker on your current map
--   2. "route"  the game's next waypoint toward the quest (other zones)
--   3. learned  positions the addon records itself:
--        "last progress" - where an objective last advanced
--        "quest giver"   - where you accepted the quest (usually the turn-in)
-- If none is known but the game reports a distance, only the distance shows.
--
-- Geometry: positions are normalized map coordinates (x east, y south).
-- Points on different zone maps are lifted to their shared continent map
-- with C_Map.GetMapRectOnMap, then scaled to yards with GetMapWorldSize.
-- Player facing (GetPlayerFacing) is radians counter-clockwise from north.

local _, ns = ...
local Q = ns:NewModule("Quests")
local Get = ns.Get

local PI, TAU = math.pi, math.pi * 2
local atan2 = math.atan2 or _G.atan2
local CONTINENT = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2

local SCAN_EVERY = 2      -- seconds between quest-log rescans
local TICK = 0.1          -- arrow/geometry refresh

Q.list = {}               -- sorted entries, see Q.Scan
Q.dirty = true

---------------------------------------------------------------------------
-- Positions
---------------------------------------------------------------------------
function Q.PlayerPos()
  if not _G.C_Map then return end
  local map = Get(C_Map.GetBestMapForUnit, "player")
  if not map then return end
  local v = Get(C_Map.GetPlayerMapPosition, map, "player")
  if type(v) ~= "table" or not v.GetXY then return end
  local x, y = Get(v.GetXY, v)
  if not (x and y) or (x == 0 and y == 0) then return end
  return map, x, y
end

local rectCache, sizeCache = {}, {}

local function Rect(child, parent)
  local key = child .. ":" .. parent
  local r = rectCache[key]
  if r == nil then
    local minX, maxX, minY, maxY = Get(C_Map.GetMapRectOnMap, child, parent)
    r = (minX and maxX and minY and maxY and maxX > minX and maxY > minY) and { minX, maxX, minY, maxY } or false
    rectCache[key] = r
  end
  return r or nil
end

local function Size(map)
  local s = sizeCache[map]
  if s == nil then
    local w, h = Get(C_Map.GetMapWorldSize, map)
    s = (w and h and w > 0 and h > 0) and { w, h } or false
    sizeCache[map] = s
  end
  if s then return s[1], s[2] end
end

-- Lift a map position up to its continent map.
local function ToContinent(map, x, y)
  for _ = 1, 8 do
    local info = Get(C_Map.GetMapInfo, map)
    if type(info) ~= "table" then return end
    if info.mapType == CONTINENT then return map, x, y end
    local parent = info.parentMapID
    if not parent or parent == 0 or (info.mapType or 99) < CONTINENT then return end
    local r = Rect(map, parent)
    if not r then return end
    x = r[1] + x * (r[2] - r[1])
    y = r[3] + y * (r[4] - r[3])
    map = parent
  end
end

-- Convert a position on `map` to normalized coordinates on `target`
-- (an ancestor such as the continent, or a direct child such as a city).
-- Returns nil when the maps aren't related.
function Q.Project(map, x, y, target)
  if map == target then return x, y end
  -- target is a child of map: invert the child's rectangle
  local r = Rect(target, map)
  if r then
    return (x - r[1]) / (r[2] - r[1]), (y - r[3]) / (r[4] - r[3])
  end
  -- target is an ancestor: lift step by step
  for _ = 1, 8 do
    local info = Get(C_Map.GetMapInfo, map)
    if type(info) ~= "table" then return end
    local parent = info.parentMapID
    if not parent or parent == 0 then return end
    r = Rect(map, parent)
    if not r then return end
    x = r[1] + x * (r[2] - r[1])
    y = r[3] + y * (r[4] - r[3])
    map = parent
    if map == target then return x, y end
  end
end

-- Yards east and yards south from point P to point T, or nil.
function Q.Delta(pm, px, py, tm, tx, ty)
  if pm == tm then
    local w, h = Size(pm)
    if w then return (tx - px) * w, (ty - py) * h end
  end
  local pc, pX, pY = ToContinent(pm, px, py)
  local tc, tX, tY = ToContinent(tm, tx, ty)
  if pc and pc == tc then
    local w, h = Size(pc)
    if w then return (tX - pX) * w, (tY - pY) * h end
  end
end

---------------------------------------------------------------------------
-- Words and formatting
---------------------------------------------------------------------------
local REL = { "ahead", "ahead-left", "left", "behind-left", "behind", "behind-right", "right", "ahead-right" }
local COMPASS = { "N", "NW", "W", "SW", "S", "SE", "E", "NE" }

local function Octant(angle) return math.floor((angle % TAU) / (PI / 4) + 0.5) % 8 + 1 end
function Q.RelWord(rel) return REL[Octant(rel)] end
function Q.Compass(theta) return COMPASS[Octant(theta)] end

function Q.Yards(d)
  if not d then return "?" end
  if d >= 1000 then return string.format("%.1fk yd", d / 1000) end
  return string.format("%d yd", math.floor(d + 0.5))
end

-- "312 yd ahead-left (NW)" style description of an entry.
function Q.Describe(e)
  if e.dist then
    local dir = e.rel and (Q.RelWord(e.rel) .. " (" .. Q.Compass(e.theta) .. ")") or Q.Compass(e.theta)
    return Q.Yards(e.dist) .. " " .. dir
  end
  if e.fixedDist then return "~" .. Q.Yards(e.fixedDist) end
  if e.map and e.mapName then return "in " .. e.mapName end
  return "location unknown"
end

function Q.SourceLabel(e)
  if e.source == "map" then return "map marker" end
  if e.source == "route" then return "route" end
  return e.source or ""
end

---------------------------------------------------------------------------
-- Learned positions
---------------------------------------------------------------------------
local function Here()
  local m, x, y = Q.PlayerPos()
  if m then return { m, x, y } end
end

local function Learn(questID, field)
  if not (ns.ready and type(questID) == "number") then return end
  local spot = Here()
  if not spot then return end
  local store = ns.char.questPos
  store[questID] = store[questID] or {}
  store[questID][field] = spot
  Q.dirty = true
end

ns:On("QUEST_ACCEPTED", function(_, questID) Learn(questID, "giver") end)
ns:On("QUEST_WATCH_UPDATE", function(_, questID) Learn(questID, "obj") end)
ns:On("QUEST_REMOVED", function(_, questID)
  if ns.ready and type(questID) == "number" then ns.char.questPos[questID] = nil end
  if ns.settings and ns.settings.arrow.questID == questID then ns.settings.arrow.questID = nil end
  Q.dirty = true
end)
for _, ev in ipairs({ "QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "ZONE_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED_INDOORS" }) do
  ns:On(ev, function() Q.dirty = true end)
end

---------------------------------------------------------------------------
-- Quest log scan
---------------------------------------------------------------------------
local function MapName(map)
  local info = Get(C_Map.GetMapInfo, map)
  return type(info) == "table" and info.name or nil
end

function Q.Scan()
  Q.dirty = false
  Q.lastScan = GetTime()
  local L = _G.C_QuestLog
  local list = {}
  if not (L and L.GetNumQuestLogEntries and L.GetInfo) then Q.list = list return end

  -- game markers on the map you are on
  local poi = {}
  local pmap = _G.C_Map and Get(C_Map.GetBestMapForUnit, "player")
  if pmap and L.GetQuestsOnMap then
    local onMap = Get(L.GetQuestsOnMap, pmap)
    if type(onMap) == "table" then
      for _, q in ipairs(onMap) do
        if type(q) == "table" and q.questID and q.x and q.y then poi[q.questID] = { pmap, q.x, q.y } end
      end
    end
  end

  local learned = ns.char.questPos
  local zone
  local n = Get(L.GetNumQuestLogEntries) or 0
  for i = 1, n do
    local info = Get(L.GetInfo, i)
    if type(info) == "table" then
      if info.isHeader then
        zone = info.title
      elseif not info.isHidden and info.questID then
        local id = info.questID
        local e = {
          questID = id, title = info.title or ("Quest " .. id), level = info.level, zone = zone,
          complete = Get(L.IsComplete, id) == true or Get(L.ReadyForTurnIn, id) == true,
        }
        local p = poi[id]
        if p then
          e.map, e.x, e.y, e.source = p[1], p[2], p[3], "map"
        elseif L.GetNextWaypoint then
          local m, x, y = Get(L.GetNextWaypoint, id)
          if m and x and y then e.map, e.x, e.y, e.source = m, x, y, "route" end
        end
        if not e.map then
          local lp = learned[id]
          if lp then
            local spot, label
            if not e.complete and lp.obj then spot, label = lp.obj, "last progress"
            elseif lp.giver then spot, label = lp.giver, "quest giver" end
            if spot then e.map, e.x, e.y, e.source = spot[1], spot[2], spot[3], label end
          end
        end
        if not e.map and L.GetDistanceSqToQuest then
          local dsq = Get(L.GetDistanceSqToQuest, id)
          if type(dsq) == "number" and dsq > 0 then e.fixedDist = math.sqrt(dsq) end
        end
        if e.map then e.mapName = MapName(e.map) end
        local objs = L.GetQuestObjectives and Get(L.GetQuestObjectives, id)
        if type(objs) == "table" then
          local parts = {}
          for _, o in ipairs(objs) do
            if type(o) == "table" and type(o.text) == "string" and o.text ~= "" then
              parts[#parts + 1] = (o.finished and "|cff40ff40" or "|cffffffff") .. o.text .. "|r"
            end
          end
          e.objectives = parts
        end
        list[#list + 1] = e
      end
    end
  end
  Q.list = list
end

---------------------------------------------------------------------------
-- Geometry update + sorting
---------------------------------------------------------------------------
local function SortKey(e) return e.dist or e.fixedDist or math.huge end

function Q.Update()
  local pm, px, py = Q.PlayerPos()
  local facing = Get(_G.GetPlayerFacing)
  Q.hasPosition = pm ~= nil
  for _, e in ipairs(Q.list) do
    e.dist, e.theta, e.rel = nil, nil, nil
    if pm and e.map then
      local dx, dy = Q.Delta(pm, px, py, e.map, e.x, e.y)
      if dx then
        e.dist = math.sqrt(dx * dx + dy * dy)
        e.theta = atan2(-dx, -dy)                        -- counter-clockwise from north
        if facing then e.rel = (e.theta - facing + PI) % TAU - PI end
      end
    end
  end
  table.sort(Q.list, function(a, b)
    local ka, kb = SortKey(a), SortKey(b)
    if ka ~= kb then return ka < kb end
    return a.title < b.title
  end)
end

function Q.Find(questID)
  for _, e in ipairs(Q.list) do if e.questID == questID then return e end end
end

-- The quest the arrow points at: the chosen one, else the nearest located one.
function Q.Target()
  local chosen = ns.settings.arrow.questID and Q.Find(ns.settings.arrow.questID)
  if chosen then return chosen, true end
  for _, e in ipairs(Q.list) do if e.dist then return e, false end end
end

function Q.SetTarget(questID)
  ns.settings.arrow.questID = questID
  if questID then
    local e = Q.Find(questID)
    ns.Print("arrow now points at: " .. (e and e.title or questID) .. ".")
    if not ns.settings.arrow.shown then ns.settings.arrow.shown = true end
  else
    ns.Print("arrow back to nearest quest.")
  end
  Q:UpdateArrow()
  if ns.UI then ns.UI:Refresh() end
end

---------------------------------------------------------------------------
-- Floating arrow
---------------------------------------------------------------------------
function Q.SetArrowTexture(tex)
  for _, path in ipairs({ "Interface\\Minimap\\MinimapArrow", "Interface\\Minimap\\MiniMap-QuestArrow" }) do
    local ok, res = pcall(tex.SetTexture, tex, path)
    if ok and res ~= false then return end
  end
end

function Q:CreateArrow()
  local cfg = ns.settings.arrow
  local f = CreateFrame("Button", "One2RuleThemAllArrow", UIParent)
  f:SetSize(220, 96)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:ClearAllPoints()
  if cfg.point then f:SetPoint(cfg.point[1], UIParent, cfg.point[2], cfg.point[3], cfg.point[4])
  else f:SetPoint("TOP", UIParent, "TOP", 0, -230) end

  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetSize(48, 48)
  f.tex:SetPoint("TOP", 0, 0)
  Q.SetArrowTexture(f.tex)

  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOP", f.tex, "BOTTOM", 0, -2)
  f.title:SetWidth(220)
  f.title:SetWordWrap(false)
  f.info = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.info:SetPoint("TOP", f.title, "BOTTOM", 0, -2)
  f.info:SetWidth(220)

  f:SetScript("OnDragStart", function(self) if not cfg.locked then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    cfg.point = { p, rp, x, y }
  end)
  f:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      cfg.locked = not cfg.locked
      ns.Print("quest arrow " .. (cfg.locked and "locked." or "unlocked: drag to move."))
    elseif ns.UI then
      ns.settings.tab = "quests"
      if not ns.UI.win:IsShown() then ns.UI:Toggle() else ns.UI:SelectTab("quests") end
    end
  end)
  f:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("Quest arrow", 0.9, 0.7, 0.15)
    GameTooltip:AddLine("Left-click: quest list (pick a target)", 1, 1, 1)
    GameTooltip:AddLine("Right-click: " .. (cfg.locked and "unlock" or "lock") .. " position", 1, 1, 1)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f:Hide()
  self.arrow = f
end

function Q:UpdateArrow()
  local f = self.arrow
  if not f then return end
  local e, chosen = Q.Target()
  if not (ns.settings.arrow.shown and Q.hasPosition and e) then f:Hide() return end

  local extended = ns.settings.questView == "extended"
  f.title:SetText((chosen and "" or "|cff9d9d9dnearest:|r ") .. e.title)
  if e.dist then
    f.tex:Show()
    f.tex:SetRotation(e.rel or e.theta)
    if e.complete then f.tex:SetVertexColor(0.3, 1, 0.3) else f.tex:SetVertexColor(1, 0.82, 0.1) end
    local arrived = e.dist < 15
    local text = arrived and "|cff40ff40you're there|r" or Q.Describe(e)
    if e.complete and not arrived then text = text .. "  |cff40ff40turn in|r" end
    if not e.rel then text = text .. "  |cff9d9d9d(north-up)|r" end
    if extended then text = text .. "\n|cff9d9d9d" .. Q.SourceLabel(e) .. "|r" end
    f.info:SetText(text)
  else
    f.tex:Hide()
    f.info:SetText(Q.Describe(e))
  end
  f:Show()
end

---------------------------------------------------------------------------
-- Driver
---------------------------------------------------------------------------
local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < TICK or not ns.ready then return end
  acc = 0
  ns.safecall(function()
    if Q.dirty or not Q.lastScan or GetTime() - Q.lastScan > SCAN_EVERY then Q.Scan() end
    Q.Update()
    Q:UpdateArrow()
    if ns.UI and ns.UI.RenderQuestsIfShown then ns.UI:RenderQuestsIfShown() end
  end)
end)

function Q:OnLogin()
  self:CreateArrow()
  ns:Command("arrow", "- show/hide the quest arrow", function()
    local cfg = ns.settings.arrow
    cfg.shown = not cfg.shown
    ns.Print("quest arrow " .. (cfg.shown and "shown." or "hidden."))
    Q:UpdateArrow()
  end)
  ns:Command("view", "[compact|extended] - quest list/arrow detail level", function(arg)
    arg = arg:lower()
    if arg ~= "compact" and arg ~= "extended" then
      arg = ns.settings.questView == "extended" and "compact" or "extended"
    end
    ns.settings.questView = arg
    ns.Print("quest view: " .. arg .. ".")
    if ns.UI then ns.UI:Refresh() end
    Q:UpdateArrow()
  end)
  ns:Command("quests", "- open the quest distance list", function()
    ns.settings.tab = "quests"
    if ns.UI then
      if not ns.UI.win:IsShown() then ns.UI:Toggle() else ns.UI:SelectTab("quests") end
    end
  end)
end
