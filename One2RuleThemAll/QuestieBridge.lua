-- One2RuleThemAll - QuestieBridge
-- Reads quest data from Questie/QuestieDB while the game runs (nothing is
-- copied into this addon). Uses QuestieDB's public API (LibQuestieDB:
-- QuestDB/NpcDB/ObjectDB/ItemDB), Questie's stable Questie.API for readiness,
-- and two Questie modules (ZoneDB, AvailableQuests/QuestieDB.IsDoable) that are
-- internal: every call is protected so a Questie update can't break us.
--
-- Gives the quest module:
--   QB.Available()        -> quests you can pick up now, with giver position
--   QB.ObjectiveSpots(id) -> candidate positions for an active quest's
--                            unfinished objectives (or its turn-in if done)

local _, ns = ...
local QB = ns:NewModule("QuestieBridge")
local Get = ns.Get

QB.ready = false

local function P(fn, ...)  -- protected call, first result or nil
  if type(fn) ~= "function" then return nil end
  local ok, a, b = pcall(fn, ...)
  if ok then return a, b end
end

local function Lib() return _G.LibQuestieDB end
local function QuestDB() return _G.QuestDB or (Lib() and Lib().Quest) end
local function NpcDB() return _G.NpcDB or (Lib() and Lib().Npc) end
local function ObjectDB() return _G.ObjectDB or (Lib() and Lib().Object) end
local function ItemDB() return _G.ItemDB or (Lib() and Lib().Item) end

local function Module(name)
  local L = _G.QuestieLoader
  if not (L and L.ImportModule) then return nil end
  local m = P(L.ImportModule, L, name)
  return type(m) == "table" and m or nil
end

function QB.Present() return QuestDB() ~= nil and NpcDB() ~= nil end

---------------------------------------------------------------------------
-- Zones: Questie spawns use AreaTable IDs; the maps use uiMapIDs
---------------------------------------------------------------------------
local areaToMap = {}
function QB.MapForArea(areaID)
  local cached = areaToMap[areaID]
  if cached ~= nil then return cached or nil end
  local zdb = Module("ZoneDB")
  local m = zdb and zdb.GetUiMapIdByAreaId and P(zdb.GetUiMapIdByAreaId, zdb, areaID)
  areaToMap[areaID] = m or false
  return m
end

-- spawns table {[areaID] = {{x,y},...}} -> list of {map, x, y} (0..1)
local function Spots(spawns, out, label)
  if type(spawns) ~= "table" then return end
  for area, list in pairs(spawns) do
    local map = QB.MapForArea(area)
    if map and type(list) == "table" then
      for _, s in ipairs(list) do
        if type(s) == "table" and s[1] and s[2] and s[1] >= 0 then
          out[#out + 1] = { map, s[1] / 100, s[2] / 100, label }
        end
      end
    end
  end
end

local function NpcName(id)
  local db = NpcDB()
  return db and P(db.Get, id, "name")
end

local function NpcSpots(id, out, label)
  local db = NpcDB()
  if db then Spots(P(db.Get, id, "spawns"), out, label or NpcName(id)) end
end

local function ObjectSpots(id, out, label)
  local db = ObjectDB()
  if db then Spots(P(db.Get, id, "spawns"), out, label or P(db.Get, id, "name")) end
end

---------------------------------------------------------------------------
-- Active quests: where the unfinished objectives (or the turn-in) are
---------------------------------------------------------------------------
local spotCache = {}

local turnInCache = {}
function QB.TurnInSpots(questID)
  if turnInCache[questID] then return turnInCache[questID] end
  local out = {}
  turnInCache[questID] = out
  local qdb = QuestDB()
  local fin = qdb and P(qdb.Get, questID, "finishedBy")
  if type(fin) == "table" then
    for _, id in ipairs(fin[1] or {}) do NpcSpots(id, out) end
    for _, id in ipairs(fin[2] or {}) do ObjectSpots(id, out) end
  end
  return out
end

-- objectives = { [1]=creatures {{npcID, text},...}, [2]=objects, [3]=items, ... }
function QB.ObjectiveSpots(questID, unfinished)
  local key = questID .. ":" .. (unfinished and table.concat(unfinished, ",") or "")
  if spotCache[key] then return spotCache[key] end
  local out = {}
  local qdb = QuestDB()
  local obj = qdb and P(qdb.Get, questID, "objectives")
  if type(obj) == "table" then
    local index = 0
    local function wanted() index = index + 1; return not unfinished or unfinished[index] ~= false end
    for _, o in ipairs(obj[1] or {}) do
      if wanted() and type(o) == "table" then NpcSpots(o[1], out) end
    end
    for _, o in ipairs(obj[2] or {}) do
      if wanted() and type(o) == "table" then ObjectSpots(o[1], out) end
    end
    local idb = ItemDB()
    for _, o in ipairs(obj[3] or {}) do
      if wanted() and type(o) == "table" and idb then
        local drops = P(idb.Get, o[1], "npcDrops")
        for _, npc in ipairs(type(drops) == "table" and drops or {}) do NpcSpots(npc, out) end
        local objs = P(idb.Get, o[1], "objectDrops")
        for _, ob in ipairs(type(objs) == "table" and objs or {}) do ObjectSpots(ob, out) end
      end
    end
  end
  spotCache[key] = out
  return out
end

---------------------------------------------------------------------------
-- Available quests (can be picked up now)
---------------------------------------------------------------------------
local available = {}   -- list of entries
local lastCalc = 0

function QB.Recalculate()
  if not QB.ready then return end
  lastCalc = GetTime()
  local ids
  -- Questie's own computed set (internal, "exposed for testing")
  local aq = Module("AvailableQuests")
  if aq and type(aq.__availableQuests) == "table" and next(aq.__availableQuests) then
    ids = {}
    for id in pairs(aq.__availableQuests) do ids[#ids + 1] = id end
  end
  if not ids then return end   -- fall back to nothing rather than scanning thousands of quests
  local qdb = QuestDB()
  local myLevel = Get(UnitLevel, "player") or 1
  local list = {}
  for _, id in ipairs(ids) do
    local onLog = _G.C_QuestLog and Get(C_QuestLog.GetLogIndexForQuestID, id)
    if not onLog then
      local name = P(qdb.Get, id, "name")
      local qLevel = P(qdb.Get, id, "questLevel") or 0
      local req = P(qdb.Get, id, "requiredLevel") or 0
      local started = P(qdb.Get, id, "startedBy")
      local spots = {}
      if type(started) == "table" then
        for _, npc in ipairs(started[1] or {}) do NpcSpots(npc, spots) end
        for _, ob in ipairs(started[2] or {}) do ObjectSpots(ob, spots) end
      end
      if name and #spots > 0 then
        list[#list + 1] = { questID = id, title = name, level = qLevel ~= 0 and qLevel or nil,
          reqLevel = req ~= 0 and req or nil, spots = spots, giver = spots[1][4] }
      end
    end
  end
  available = list
  QB.count = #list
  if ns.Quests then ns.Quests.dirty = true end
end

function QB.Available()
  if QB.ready and GetTime() - lastCalc > 20 then QB.Recalculate() end
  return available
end

---------------------------------------------------------------------------
-- Startup: wait for Questie to finish loading
---------------------------------------------------------------------------
local function OnReady()
  if QB.ready or not QB.Present() then return end
  QB.ready = true
  ns:After(3, function() QB.Recalculate() end)
  local api = _G.Questie and Questie.API
  if api and api.RegisterForQuestUpdates then
    pcall(api.RegisterForQuestUpdates, function()
      if ns.Quests then ns.Quests.dirty = true end
    end)
  end
  ns.Print("Questie connected: quest givers and objective spots feed the arrow, list and route.")
end

function QB:OnLogin()
  if not ns.settings.questie.use then return end
  local api = _G.Questie and Questie.API
  if api and api.isReady then OnReady()
  elseif api and api.RegisterOnReady then pcall(api.RegisterOnReady, OnReady)
  elseif QB.Present() then ns:After(15, OnReady) end
  -- re-evaluate after leveling and quest changes
  for _, ev in ipairs({ "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
    ns:On(ev, function() if QB.ready then ns:After(4, function() QB.Recalculate() end) end end)
  end
end
