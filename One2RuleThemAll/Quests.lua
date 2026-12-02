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
          local parts, data = {}, {}
          for _, o in ipairs(objs) do
            if type(o) == "table" and type(o.text) == "string" and o.text ~= "" then
              parts[#parts + 1] = (o.finished and "|cff40ff40" or "|cffffffff") .. o.text .. "|r"
              data[#data + 1] = {
                text = o.text, finished = o.finished and true or false,
                have = tonumber(o.numFulfilled) or (o.finished and 1 or 0),
                need = math.max(tonumber(o.numRequired) or 1, 1),
              }
            end
          end
          e.objectives, e.objData = parts, data
        end
        list[#list + 1] = e
      end
    end
  end

  -- your own waypoints ride along as entries with negative ids
  for _, w in ipairs(ns.char.waypoints) do
    list[#list + 1] = {
      questID = -w.id, title = w.title, isWaypoint = true, source = "waypoint",
      map = w[1], x = w[2], y = w[3], mapName = MapName(w[1]),
    }
  end
  Q.list = list
  Q.routeStale = true
end

---------------------------------------------------------------------------
-- Waypoints (TomTom-style)
---------------------------------------------------------------------------
function Q.AddWaypoint(map, x, y, title)
  local c = ns.char
  c.wpSeq = (c.wpSeq or 0) + 1
  local w = { map, x, y, id = c.wpSeq }
  w.title = (title and title ~= "") and title
    or string.format("%s %.1f, %.1f", MapName(map) or "Waypoint", x * 100, y * 100)
  table.insert(c.waypoints, w)
  ns.settings.arrow.questID = -w.id
  Q.dirty = true
  ns.Print("waypoint set: " .. w.title .. ". The arrow points there.")
  return w
end

function Q.RemoveWaypoint(id, arrived)
  for i, w in ipairs(ns.char.waypoints) do
    if w.id == id then
      table.remove(ns.char.waypoints, i)
      if ns.settings.arrow.questID == -id then ns.settings.arrow.questID = nil end
      Q.dirty = true
      if arrived then ns.Print("|cff40ff40arrived|r at " .. w.title .. ".") end
      return
    end
  end
end

function Q.ClearWaypoints()
  wipe(ns.char.waypoints)
  if (ns.settings.arrow.questID or 0) < 0 then ns.settings.arrow.questID = nil end
  Q.dirty = true
end

-- "/way 45.2 60.1 Name", "/way 45.2, 60.1", "/way #1429 45 60 Name"
function Q.ParseWay(msg)
  msg = ns.Trim((msg or ""):gsub(",", " "))
  local map
  local id, rest = msg:match("^#(%d+)%s+(.*)$")
  if id then map, msg = tonumber(id), rest end
  local x, y, title = msg:match("^(%d+%.?%d*)%s+(%d+%.?%d*)%s*(.*)$")
  x, y = tonumber(x), tonumber(y)
  if not (x and y) or x > 100 or y > 100 then return end
  map = map or (_G.C_Map and Get(C_Map.GetBestMapForUnit, "player"))
  if not map then return end
  return map, x / 100, y / 100, ns.Trim(title)
end

function Q.WayCommand(msg)
  local arg = ns.Trim(msg):lower()
  if arg == "clear" or arg == "reset" then
    Q.ClearWaypoints(); ns.Print("all waypoints removed.")
    return
  end
  if arg == "" or arg == "list" then
    if #ns.char.waypoints == 0 then
      ns.Print("no waypoints. /way 45.2 60.1 Name, or Ctrl+click the world map.")
    else
      ns.Print("waypoints:")
      for _, w in ipairs(ns.char.waypoints) do DEFAULT_CHAT_FRAME:AddMessage("  " .. w.title) end
    end
    return
  end
  local map, x, y, title = Q.ParseWay(msg)
  if not map then
    ns.Print("usage: /way 45.2 60.1 [name]  |  /way clear  |  /way list")
    return
  end
  Q.AddWaypoint(map, x, y, title)
end

---------------------------------------------------------------------------
-- Route: shortest walk through everything with a known location
---------------------------------------------------------------------------
local ROUTE_MAX = 12

function Q.ComputeRoute()
  Q.route = {}
  for _, e in ipairs(Q.list) do e.step = nil end
  if not ns.settings.route.enabled then return end
  local pm, px, py = Q.PlayerPos()
  if not pm then return end
  local pending = {}
  for _, e in ipairs(Q.list) do if e.dist then pending[#pending + 1] = e end end
  local cm, cx, cy = pm, px, py
  while #pending > 0 and #Q.route < ROUTE_MAX do
    local bestI, bestD
    for i, e in ipairs(pending) do
      local dx, dy = Q.Delta(cm, cx, cy, e.map, e.x, e.y)
      local d = dx and (dx * dx + dy * dy)
      if d and (not bestD or d < bestD) then bestI, bestD = i, d end
    end
    if not bestI then break end
    local e = table.remove(pending, bestI)
    Q.route[#Q.route + 1] = e
    e.step = #Q.route
    cm, cx, cy = e.map, e.x, e.y
  end
end

---------------------------------------------------------------------------
-- Coordinates
---------------------------------------------------------------------------
function Q.CoordText(x, y)
  if not (x and y) then return nil end
  return string.format("%.1f, %.1f", x * 100, y * 100)
end

function Q.PlayerCoords()
  local m, x, y = Q.PlayerPos()
  if m then return Q.CoordText(x, y), MapName(m) end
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
  -- reaching a waypoint clears it
  for _, e in ipairs(Q.list) do
    if e.isWaypoint and e.dist and e.dist < 8 then Q.RemoveWaypoint(-e.questID, true) end
  end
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

---------------------------------------------------------------------------
-- Arrow rows: quest titles and live objective progress bars
---------------------------------------------------------------------------
local MAX_ROWS = 9
local ROW_H = 14

local function Row(f, i)
  f.rows = f.rows or {}
  local r = f.rows[i]
  if r then return r end
  r = CreateFrame("StatusBar", nil, f)
  r:SetSize(200, ROW_H - 2)
  r:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  r:SetMinMaxValues(0, 1)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  if r.bg.SetColorTexture then r.bg:SetColorTexture(0, 0, 0, 0.55) else r.bg:SetTexture(0, 0, 0, 0.55) end
  r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.text:SetPoint("LEFT", 4, 0)
  r.text:SetPoint("RIGHT", -4, 0)
  r.text:SetJustifyH("LEFT")
  r.text:SetWordWrap(false)
  f.rows[i] = r
  return r
end

-- Fill rows for the given quests; returns how many rows were used.
local function FillRows(f, quests, withTitles)
  local n = 0
  for _, e in ipairs(quests) do
    if n >= MAX_ROWS then break end
    if withTitles then
      n = n + 1
      local r = Row(f, n)
      r:SetValue(0)
      r.bg:Hide()
      r.text:SetText((e.complete and "|cff40ff40" or ns.C) .. e.title .. (e.complete and "  (turn in)" or "") .. "|r")
    end
    for _, o in ipairs(e.objData or {}) do
      if n >= MAX_ROWS then break end
      n = n + 1
      local r = Row(f, n)
      r.bg:Show()
      r:SetValue(math.min(o.have / o.need, 1))
      if o.finished then r:SetStatusBarColor(0.2, 0.8, 0.2)
      elseif o.have > 0 then r:SetStatusBarColor(0.9, 0.65, 0.1)
      else r:SetStatusBarColor(0.4, 0.4, 0.4) end
      r.text:SetText(o.text)
    end
  end
  for i = 1, MAX_ROWS do
    local r = f.rows and f.rows[i]
    if r then
      if i <= n then
        r:ClearAllPoints()
        r:SetPoint("TOP", f.info, "BOTTOM", 0, -4 - (i - 1) * ROW_H)
        r:Show()
      else
        r:Hide()
      end
    end
  end
  return n
end

-- Quests in the zone you're in (by quest log header), else any open ones.
local function LocalQuests()
  local zone = Get(_G.GetRealZoneText)
  local here, open = {}, {}
  for _, e in ipairs(Q.list) do
    if not e.isWaypoint then
      if zone and e.zone == zone then here[#here + 1] = e end
      if not e.complete then open[#open + 1] = e end
    end
  end
  return (#here > 0 and here or open), zone
end

---------------------------------------------------------------------------
-- Radar ring: small arrows around the big one for other nearby quests
---------------------------------------------------------------------------
local RADAR_R = 50       -- ring radius
local RADAR_MAX = 6
local RADAR_SPACE = 56   -- extra room above/below the big arrow

local function Blip(f, i)
  f.blips = f.blips or {}
  local b = f.blips[i]
  if b then return b end
  b = CreateFrame("Button", nil, f)
  b:SetSize(20, 20)
  b.tex = b:CreateTexture(nil, "ARTWORK")
  b.tex:SetAllPoints()
  Q.SetArrowTexture(b.tex)
  b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.label:SetPoint("TOP", b, "BOTTOM", 0, 1)
  local font, size = b.label:GetFont()
  if font then b.label:SetFont(font, (size or 10) - 1, "OUTLINE") end
  b:SetScript("OnClick", function(self) if self.questID then Q.SetTarget(self.questID) end end)
  b:SetScript("OnEnter", function(self)
    local e = self.questID and Q.Find(self.questID)
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(e.title, 1, 0.82, 0)
    GameTooltip:AddLine(Q.Describe(e), 1, 1, 1)
    GameTooltip:AddLine("Click: make this the main arrow", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.blips[i] = b
  return b
end

local function DrawRadar(f, main)
  local shown = 0
  if main and ns.settings.arrow.radar then
    local source = (ns.settings.route.enabled and Q.route and #Q.route > 1) and Q.route or Q.list
    for idx, e in ipairs(source) do
      if shown >= RADAR_MAX then break end
      if e ~= main and e.dist then
        shown = shown + 1
        local b = Blip(f, shown)
        local angle = e.rel or e.theta             -- counter-clockwise from "up"
        b:ClearAllPoints()
        b:SetPoint("CENTER", f.tex, "CENTER", -math.sin(angle) * RADAR_R, math.cos(angle) * RADAR_R)
        b.tex:SetRotation(angle)
        if e.isWaypoint then b.tex:SetVertexColor(0.5, 0.8, 1)
        elseif e.complete then b.tex:SetVertexColor(0.3, 1, 0.3)
        else b.tex:SetVertexColor(1, 0.82, 0.1, 0.85) end
        local num = e.step or idx
        b.label:SetText(num .. " |cffbbbbbb" .. (e.dist >= 1000 and string.format("%.1fk", e.dist / 1000)
          or math.floor(e.dist + 0.5)) .. "|r")
        b.questID = e.questID
        b:Show()
      end
    end
  end
  for i = shown + 1, #(f.blips or {}) do f.blips[i]:Hide() end
  return shown > 0
end

function Q:UpdateArrow()
  local f = self.arrow
  if not f then return end
  if not ns.settings.arrow.shown then f:Hide() return end
  local now = GetTime()
  local extended = ns.settings.questView == "extended"
  local e, chosen = Q.Target()
  local rows = 0
  f.tex:Show()
  f.tex:SetSize(48, 48)
  local radar = ns.settings.arrow.radar and e and e.dist and Q.hasPosition
  local space = radar and RADAR_SPACE or 0
  f.tex:ClearAllPoints()
  f.tex:SetPoint("TOP", 0, -space)
  f.title:ClearAllPoints()
  f.title:SetPoint("TOP", f.tex, "BOTTOM", 0, -2 - space)

  if e and e.dist and Q.hasPosition then
    -- 1. pointing / arrived
    local prefix = ""
    if e.step and Q.route and #Q.route > 1 then
      prefix = string.format("|cff9d9d9dstep %d/%d:|r ", e.step, #Q.route)
    elseif not chosen then
      prefix = "|cff9d9d9dnearest:|r "
    end
    f.title:SetText(prefix .. e.title)
    local arrived = e.dist < 15
    if arrived then
      local pulse = 48 + 8 * math.sin(now * 6)
      f.tex:SetSize(pulse, pulse)
      f.tex:SetRotation(0)
      f.tex:SetVertexColor(0.3, 1, 0.3)
    else
      f.tex:SetRotation(e.rel or e.theta)
      if e.complete then f.tex:SetVertexColor(0.3, 1, 0.3) else f.tex:SetVertexColor(1, 0.82, 0.1) end
    end
    local text = arrived and "|cff40ff40you're there|r" or Q.Describe(e)
    if e.complete and not arrived then text = text .. "  |cff40ff40turn in|r" end
    if not e.rel and not arrived then text = text .. "  |cff9d9d9d(north-up)|r" end
    if extended then text = text .. "\n|cff9d9d9d" .. Q.SourceLabel(e) .. "|r" end
    f.info:SetText(text)
    if arrived or extended then rows = FillRows(f, { e }, false) else FillRows(f, {}, false) end
    DrawRadar(f, radar and e or nil)
  else
    DrawRadar(f, nil)
    -- 2. no direction possible: scanning sweep + quest card with progress bars
    f.tex:SetRotation((now * 1.6) % (math.pi * 2))
    local a = 0.55 + 0.35 * math.sin(now * 3)
    f.tex:SetVertexColor(1, 0.82, 0.1, a)
    local quests, zone = LocalQuests()
    if #quests > 0 then
      f.title:SetText((zone or "Quests") .. "  |cff9d9d9d(" .. #quests .. ")|r")
      f.info:SetText(Q.hasPosition and "|cff9d9d9dscanning... no direction known yet|r"
        or "|cff9d9d9dposition hidden here - your objectives:|r")
      rows = FillRows(f, quests, true)
    else
      -- 3. nothing to track: next level at a glance
      local st = ns.Session and ns.Session:GetStats()
      f.title:SetText("No quests to track")
      if st and not st.maxLevel then
        f.info:SetText(string.format("Lv %d %.0f%%  |  level in %s%s", st.level, st.pct,
          st.ttl and ns.Time(st.ttl) or "...", st.killsToLevel and ("  |  ~" .. st.killsToLevel .. " kills") or ""))
      else
        f.info:SetText("|cff9d9d9dpick up quests and I'll guide you|r")
      end
      FillRows(f, {}, false)
    end
  end
  f:SetHeight(96 + 2 * space + rows * ROW_H)
  f:Show()
end

---------------------------------------------------------------------------
-- Proximity sonar: a motion-tracker style ping that speeds up as you close in
---------------------------------------------------------------------------
local PING = (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175
local ARRIVE = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960
local nextPing, arrivedID = 0, nil

local function Play(kit) if PlaySound then pcall(PlaySound, kit, "SFX") end end

function Q.Sonar(now)
  if not ns.settings.sonar.enabled or InCombatLockdown() then return end
  local e = Q.Target()
  if not (e and e.dist and Q.hasPosition) then return end
  if e.dist < 15 then
    if arrivedID ~= e.questID then arrivedID = e.questID; Play(ARRIVE) end
    return
  end
  if arrivedID == e.questID and e.dist > 40 then arrivedID = nil end
  local moving = _G.IsPlayerMoving and Get(IsPlayerMoving)
  if not moving or now < nextPing then return end
  Play(PING)
  -- ~2.8s at 300 yd, ~1.1s at 100 yd, ~0.5s up close
  nextPing = now + math.max(0.35, math.min(3, 0.3 + e.dist / 120))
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
    if not Q.lastRoute or GetTime() - Q.lastRoute > 1 or Q.routeStale then
      Q.lastRoute, Q.routeStale = GetTime(), false
      Q.ComputeRoute()
    end
    Q:UpdateArrow()
    Q.Sonar(GetTime())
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
    if ns.UI then ns.UI:ApplyView() end
    Q:UpdateArrow()
  end)
  ns:Command("way", "x y [name] | clear | list - set a waypoint", Q.WayCommand)
  ns:Command("sonar", "- proximity ping on/off", function()
    ns.settings.sonar.enabled = not ns.settings.sonar.enabled
    ns.Print("proximity sonar " .. (ns.settings.sonar.enabled and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
  ns:Command("route", "- route mode on/off (numbered shortest path)", function()
    local r = ns.settings.route
    r.enabled = not r.enabled
    ns.Print("route mode " .. (r.enabled and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
    Q.routeStale = true
  end)
  -- TomTom-style /way, unless TomTom itself is installed
  local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
  if not Get(isLoaded, "TomTom") and not SlashCmdList.TOMTOM_WAY then
    SLASH_ONE2RULEWAY1 = "/way"
    SlashCmdList.ONE2RULEWAY = Q.WayCommand
  end
  ns:Command("quests", "- open the quest distance list", function()
    ns.settings.tab = "quests"
    if ns.UI then
      if not ns.UI.win:IsShown() then ns.UI:Toggle() else ns.UI:SelectTab("quests") end
    end
  end)
end
