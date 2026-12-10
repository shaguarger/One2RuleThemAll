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

-- Nearest of several {map, x, y, label} spots to the player (first one when
-- no distance can be worked out).
function Q.Nearest(spots, pm, px, py)
  if type(spots) ~= "table" or #spots == 0 then return nil end
  if not pm then return spots[1] end
  local best, bestD
  for _, s in ipairs(spots) do
    local dx, dy = Q.Delta(pm, px, py, s[1], s[2], s[3])
    if dx then
      local d = dx * dx + dy * dy
      if not bestD or d < bestD then best, bestD = s, d end
    end
  end
  return best or spots[1]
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
  -- the game's own marker / route is the normal case: not worth a label
  if not e.source or e.source == "map" or e.source == "route" or e.source == "" then return nil end
  return e.source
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
  local QB = ns.QuestieBridge
  local pm, px, py = Q.PlayerPos()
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
        end
        -- Questie: nearest objective spot, or the turn-in NPC when complete
        if not e.map and QB and QB.ready then
          local spots = e.complete and QB.TurnInSpots(id) or QB.ObjectiveSpots(id)
          local s = Q.Nearest(spots, pm, px, py)
          if s then
            e.map, e.x, e.y = s[1], s[2], s[3]
            e.source = (e.complete and "Questie turn-in: " or "Questie: ") .. (s[4] or "objective")
          end
        end
        if not e.map and L.GetNextWaypoint then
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

  -- quests you could pick up now (from Questie), at a sensible level
  if QB and QB.ready and ns.settings.questie.available then
    local lvl = Get(UnitLevel, "player") or 1
    for _, a in ipairs(QB.Available()) do
      if (a.reqLevel or 0) <= lvl and (not a.level or a.level >= lvl - 5) then
        local s = Q.Nearest(a.spots, pm, px, py)
        if s then
          list[#list + 1] = {
            questID = a.questID, title = a.title, level = a.level, isAvailable = true, giver = s[4] or a.giver,
            source = "pick up: " .. (s[4] or a.giver or "?"), map = s[1], x = s[2], y = s[3], mapName = MapName(s[1]),
          }
        end
      end
    end
  end
  Q.list = list
  -- recompute the route only when quests come or go (keeps step numbers steady)
  local ids = {}
  for _, e in ipairs(list) do ids[#ids + 1] = tostring(e.questID) .. (e.complete and "c" or "") end
  table.sort(ids)
  local sig = table.concat(ids, ",")
  if sig ~= Q.listSig then Q.listSig, Q.routeStale = sig, true end
  Q.ApplyRoute()
end

---------------------------------------------------------------------------
-- Display order with hysteresis: two entries only swap when one is clearly
-- closer, so rows don't shuffle while distances wobble by a few yards.
---------------------------------------------------------------------------
local displayOrder = {}

function Q.DisplayList()
  local byID, out, seen = {}, {}, {}
  for _, e in ipairs(Q.list) do byID[e.questID] = e end
  for _, id in ipairs(displayOrder) do
    local e = byID[id]
    if e then out[#out + 1] = e; seen[id] = true end
  end
  for _, e in ipairs(Q.list) do
    if not seen[e.questID] then out[#out + 1] = e end
  end
  local function key(e) return e.dist or e.fixedDist or math.huge end
  for _ = 1, #out do
    local swapped = false
    for i = 1, #out - 1 do
      local a, b = key(out[i]), key(out[i + 1])
      if a > b * 1.08 + 15 then
        out[i], out[i + 1] = out[i + 1], out[i]
        swapped = true
      end
    end
    if not swapped then break end
  end
  wipe(displayOrder)
  for i, e in ipairs(out) do displayOrder[i] = e.questID end
  return out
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
  local withAvail = ns.settings.questie.availableInRoute
  for _, e in ipairs(Q.list) do
    if e.dist and (not e.isAvailable or withAvail) then pending[#pending + 1] = e end
  end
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
  Q.routeIDs = {}
  for i, e in ipairs(Q.route) do Q.routeIDs[i] = e.questID end
end

-- After a quest-log rescan the entries are new tables: put the steps back.
function Q.ApplyRoute()
  Q.route = {}
  if not (ns.settings.route.enabled and Q.routeIDs) then return end
  local byID = {}
  for _, e in ipairs(Q.list) do byID[e.questID] = e end
  for _, id in ipairs(Q.routeIDs) do
    local e = byID[id]
    if e then
      Q.route[#Q.route + 1] = e
      e.step = #Q.route
    end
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

-- Size of the big arrow.
local ARROW_SIZE = 48

function Q:CreateArrow()
  local cfg = ns.settings.arrow
  local f = CreateFrame("Button", "One2RuleThemAllArrow", UIParent)
  f:SetSize(230, ARROW_SIZE + 48)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  f:ClearAllPoints()
  if cfg.point then f:SetPoint(cfg.point[1], UIParent, cfg.point[2], cfg.point[3], cfg.point[4])
  else f:SetPoint("TOP", UIParent, "TOP", 0, -230) end
  -- always hang the card from its top-left corner: height changes then only
  -- move the bottom edge, never the arrow or the list
  f:SetHeight(cfg.height or 520)
  local left, top = f:GetLeft(), f:GetTop()
  if left and top then
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    cfg.point = { "TOPLEFT", "BOTTOMLEFT", left, top }
  end

  -- footer + mouse wheel for the quest list
  f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  f.more:SetPoint("BOTTOM", 0, 7)
  f.listOffset = 0
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, delta)
    self.listOffset = math.max(0, (self.listOffset or 0) - delta * 3)
    Q:UpdateArrow()
  end)

  -- dark card so the arrow stays readable over name plates and busy scenes
  local card = CreateFrame("Frame", nil, f, _G.BackdropTemplateMixin and "BackdropTemplate" or nil)
  card:SetAllPoints()
  card:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  if card.SetBackdrop then
    card:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    card:SetBackdropColor(0.02, 0.02, 0.04, 0.94)
    card:SetBackdropBorderColor(0.9, 0.7, 0.15, 0.9)
  end
  card:EnableMouse(false)
  f.card = card

  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetSize(ARROW_SIZE, ARROW_SIZE)
  f.tex:SetPoint("TOP", 0, 0)
  Q.SetArrowTexture(f.tex)

  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOP", f.tex, "BOTTOM", 0, -2)
  f.title:SetWidth(230)
  f.title:SetWordWrap(false)
  f.info = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.info:SetPoint("TOP", f.title, "BOTTOM", 0, -2)
  f.info:SetWidth(230)

  f:SetScript("OnDragStart", function(self) if not cfg.locked then self:StartMoving() end end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local left, top = self:GetLeft(), self:GetTop()
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    cfg.point = { "TOPLEFT", "BOTTOMLEFT", left, top }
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
    if not e.isWaypoint and not e.isAvailable then
      if zone and e.zone == zone then here[#here + 1] = e end
      if not e.complete then open[#open + 1] = e end
    end
  end
  return (#here > 0 and here or open), zone
end


---------------------------------------------------------------------------
-- Quest list under the arrow: every quest with mini arrow and distance
---------------------------------------------------------------------------
local LIST_MAX = 60       -- effectively "all": quest log plus waypoints
local LIST_H = 14

local function ListRow(f, i)
  f.list = f.list or {}
  local r = f.list[i]
  if r then return r end
  r = CreateFrame("Button", nil, f)
  r:SetSize(214, LIST_H)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  local hl = r:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  if hl.SetColorTexture then hl:SetColorTexture(1, 1, 1, 0.1) else hl:SetTexture(1, 1, 1, 0.1) end
  r.arrow = r:CreateTexture(nil, "ARTWORK")
  r.arrow:SetSize(16, 16)
  r.arrow:SetPoint("TOPLEFT", 0, 1)
  Q.SetArrowTexture(r.arrow)
  r.dist = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.dist:SetPoint("TOPRIGHT", -2, -1)
  r.dist:SetJustifyH("RIGHT")
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.name:SetPoint("TOPLEFT", 16, -1)
  r.name:SetPoint("RIGHT", r.dist, "LEFT", -4, 0)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  -- second line: objectives with progress
  r.obj = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.obj:SetPoint("TOPLEFT", 18, -LIST_H + 1)
  r.obj:SetPoint("RIGHT", -2, 0)
  r.obj:SetJustifyH("LEFT")
  r.obj:SetWordWrap(false)
  local font, size = r.obj:GetFont()
  if font then r.obj:SetFont(font, (size or 10) - 1) end
  r:SetScript("OnClick", function(self, button)
    if not self.questID then return end
    if button == "RightButton" then Q.SetTarget(nil) else Q.SetTarget(self.questID) end
  end)
  f.list[i] = r
  return r
end

-- Lays the list out below `rowsAbove` objective rows; returns its height.
-- "3/8 Kobold Vermin slain  ·  0/1 Huge Gnoll Claw", finished parts green
local function ObjectiveLine(e)
  if not e.objData or #e.objData == 0 then return "" end
  local parts = {}
  for _, o in ipairs(e.objData) do
    parts[#parts + 1] = (o.finished and "|cff40ff40" or (o.have > 0 and "|cffffd060" or "|cff9d9d9d")) .. o.text .. "|r"
  end
  return table.concat(parts, "|cff666666  ·  |r")
end

-- Fills the list into `space` pixels (fixed card height); the rest scrolls.
local function FillList(f, rowsAbove, space)
  local n = 0
  local y = -8 - rowsAbove * ROW_H
  local limit = y - (space or 1e6)
  local withObj = ns.settings.arrow.objectives
  local hiddenBefore, hiddenAfter = 0, 0
  if ns.settings.arrow.list then
    local target = Q.Target()
    local all = Q.DisplayList()
    local maxOff = math.max(0, #all - 1)
    f.listOffset = math.min(f.listOffset or 0, maxOff)
    hiddenBefore = f.listOffset
    for idx, e in ipairs(all) do
      if idx > f.listOffset then
      local line = withObj and not e.complete and ObjectiveLine(e) or ""
      local h = (line ~= "") and (LIST_H + 12) or LIST_H
      if n >= LIST_MAX or y - h < limit then
        hiddenAfter = #all - idx + 1
        break
      end
      n = n + 1
      local r = ListRow(f, n)
      r:SetHeight(h)
      r:ClearAllPoints()
      r:SetPoint("TOP", f.info, "BOTTOM", 0, y)
      y = y - h
      r.obj:SetText(line)
      if line ~= "" then r.obj:Show() else r.obj:Hide() end
      r.questID = e.questID
      if e.dist then
        r.arrow:Show()
        r.arrow:SetRotation(e.rel or e.theta)
        if e.isWaypoint then r.arrow:SetVertexColor(0.5, 0.8, 1)
        elseif e.complete then r.arrow:SetVertexColor(0.3, 1, 0.3)
        else r.arrow:SetVertexColor(1, 0.82, 0.1) end
      else
        r.arrow:Hide()
      end
      local color = (target and target.questID == e.questID) and ns.C
        or (e.complete and "|cff40ff40") or (e.isWaypoint and "|cff80ccff") or (e.isAvailable and "|cffffff40") or "|cffdddddd"
      r.name:SetText((e.step and (e.step .. ". ") or "") .. (e.isAvailable and "|cffffff40!|r " or "") .. color .. e.title .. "|r")
      r.dist:SetText(e.dist and Q.Yards(e.dist) or (e.fixedDist and ("~" .. Q.Yards(e.fixedDist))) or "|cff777777?|r")
      r:Show()
      end
    end
  end
  for i = n + 1, #(f.list or {}) do f.list[i]:Hide() end
  if f.more then
    local parts = {}
    if hiddenBefore > 0 then parts[#parts + 1] = hiddenBefore .. " above" end
    if hiddenAfter > 0 then parts[#parts + 1] = "+" .. hiddenAfter .. " more" end
    f.more:SetText(#parts > 0 and (table.concat(parts, "  ·  ") .. "  (mouse wheel)") or "")
  end
  return n > 0 and (-y - rowsAbove * ROW_H) or 0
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
  f.tex:SetSize(ARROW_SIZE, ARROW_SIZE)
  local radar = ns.settings.arrow.radar and e and e.dist and Q.hasPosition
  -- reserve the ring's room whenever the ring is enabled, so the layout
  -- doesn't jump when a direction becomes (un)known
  local space = 0
  f.tex:ClearAllPoints()
  f.tex:SetPoint("TOP", 0, -6 - space)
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
      -- pulse by brightness only: changing the size would shift everything
      -- anchored below the arrow (title, bars, list) up and down
      f.tex:SetRotation(0)
      f.tex:SetVertexColor(0.3, 1, 0.3, 0.55 + 0.45 * math.sin(now * 6))
    else
      f.tex:SetRotation(e.rel or e.theta)
      if e.complete then f.tex:SetVertexColor(0.3, 1, 0.3) else f.tex:SetVertexColor(1, 0.82, 0.1) end
    end
    local text = arrived and "|cff40ff40you're there|r" or Q.Describe(e)
    if e.complete and not arrived then text = text .. "  |cff40ff40turn in|r" end
    if not e.rel and not arrived then text = text .. "  |cff9d9d9d(north-up)|r" end
    local src = extended and Q.SourceLabel(e)
    if src then text = text .. "\n|cff9d9d9d" .. src .. "|r" end
    f.info:SetText(text)
    if arrived or extended then rows = FillRows(f, { e }, false) else FillRows(f, {}, false) end
  else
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
  if ns.settings.arrow.list then
    -- fixed card: header (arrow, ring, title, info) + objective bars + list
    local cardH = ns.settings.arrow.height or 520
    local header = 6 + 2 * space + ARROW_SIZE + 4 + 14 + (f.info:GetStringHeight() or 12)
    FillList(f, rows, cardH - header - rows * ROW_H - 8 - 20)
    f:SetHeight(cardH)
  else
    FillList(f, rows)
    f.more:SetText("")
    f:SetHeight(ARROW_SIZE + 58 + 2 * space + rows * ROW_H)
  end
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
-- Callouts: "Nearest quest: X, 140 yd ahead-left" / "You're near: Y"
---------------------------------------------------------------------------
local NEAR = 60            -- yards: "you're near"
local NEAR_RESET = 120     -- must leave this far before it can fire again
local NEAREST_MAX = 500    -- only call out a new nearest quest within this range
local GAP = 6              -- seconds between any two callouts

local lastCallout, lastNearestID = 0, nil
local announcedNear = {}

local function Where(e)
  local dir = e.rel and Q.RelWord(e.rel) or Q.Compass(e.theta)
  return Q.Yards(e.dist) .. " " .. dir
end

function Q.Callouts(now)
  if not ns.settings.callouts.enabled or InCombatLockdown() or not Q.hasPosition then return end

  -- reset "near" once you've walked away
  for id, _ in pairs(announcedNear) do
    local e = Q.Find(id)
    if not e or not e.dist or e.dist > NEAR_RESET then announcedNear[id] = nil end
  end
  if now - lastCallout < GAP then return end

  -- 1. close to a quest you haven't been told about
  for _, e in ipairs(Q.list) do
    if e.dist and e.dist < NEAR and e.dist >= 15 and not announcedNear[e.questID] then
      announcedNear[e.questID] = true
      lastCallout = now
      if e.isAvailable then
        ns.Alert("Quest to pick up: " .. e.title .. "  (" .. (e.giver or "?") .. ", " .. Where(e) .. ")", 1, 1, 0.3, false)
      else
        ns.Alert("You're near: " .. e.title .. "  (" .. Where(e) .. ")", 0.4, 1, 0.4, false)
      end
      if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175, "SFX") end
      return
    end
  end

  -- 2. a different quest became the nearest one
  local nearest
  for _, e in ipairs(Q.list) do if e.dist then nearest = e break end end
  if nearest and nearest.questID ~= lastNearestID then
    local first = lastNearestID == nil
    lastNearestID = nearest.questID
    if not first and nearest.dist <= NEAREST_MAX and nearest.dist >= NEAR then
      lastCallout = now
      ns.Alert("Nearest quest: " .. nearest.title .. "  (" .. Where(nearest) .. ")", 1, 0.82, 0.1, false)
    end
  end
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
    if not Q.lastRoute or GetTime() - Q.lastRoute > 10 or Q.routeStale then
      Q.lastRoute, Q.routeStale = GetTime(), false
      Q.ComputeRoute()
    end
    Q:UpdateArrow()
    Q.Sonar(GetTime())
    Q.Callouts(GetTime())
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
  ns:Command("callouts", "- 'nearest quest' / 'you're near' messages on/off", function()
    ns.settings.callouts.enabled = not ns.settings.callouts.enabled
    ns.Print("quest callouts " .. (ns.settings.callouts.enabled and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
  ns:Command("arrowheight", "<200-1000> - fixed height of the arrow card", function(arg)
    local h = tonumber(arg)
    if not h or h < 200 or h > 1000 then ns.Print("usage: /o2r arrowheight 520") return end
    ns.settings.arrow.height = math.floor(h)
    Q:UpdateArrow()
    ns.Print("arrow card height: " .. ns.settings.arrow.height .. ".")
  end)
  ns:Command("list", "- all quests with distance under the arrow on/off", function()
    ns.settings.arrow.list = not ns.settings.arrow.list
    ns.Print("quest list under the arrow " .. (ns.settings.arrow.list and "shown." or "hidden."))
    Q:UpdateArrow()
  end)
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
