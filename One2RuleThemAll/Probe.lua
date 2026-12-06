-- One2RuleThemAll - Probe
-- Research helper: /o2r probe prints what WoW Forever's APIs return where
-- you stand (available quests, zone levels, talents, professions, minimap
-- tracking). Read-only; changes nothing. Output also goes to
-- One2RuleThemAllDB.probe so it can be read from the SavedVariables file.

local _, ns = ...
local P = ns:NewModule("Probe")
local Get = ns.Get

local out
local function Line(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  local s = table.concat(parts, " ")
  out[#out + 1] = s
  DEFAULT_CHAT_FRAME:AddMessage("|cff9d9d9d[probe]|r " .. s)
end

local function MapName(id)
  local info = Get(C_Map.GetMapInfo, id)
  return type(info) == "table" and info.name or "?"
end

local function ProbeAvailable(mapID)
  local QL = _G.C_QuestLine
  if not (QL and QL.GetAvailableQuestLines) then Line("C_QuestLine missing") return end
  if QL.RequestQuestLinesForMap then pcall(QL.RequestQuestLinesForMap, mapID) end
  local lines = Get(QL.GetAvailableQuestLines, mapID)
  if type(lines) ~= "table" then Line("available quests on", MapName(mapID), "=> nil") return end
  Line("available quests on", MapName(mapID), "(" .. mapID .. "):", #lines)
  for i, q in ipairs(lines) do
    if i > 15 then Line("  ...") break end
    Line(string.format("  [%s] %s  @%.1f,%.1f  line=%s hidden=%s", tostring(q.questID), tostring(q.questName),
      (q.x or 0) * 100, (q.y or 0) * 100, tostring(q.questLineName), tostring(q.isHidden)))
  end
end

function P:Run()
  out = {}
  Line("client", (GetBuildInfo()))
  local mapID = Get(C_Map.GetBestMapForUnit, "player")
  Line("map", mapID, MapName(mapID or 0))
  if mapID then
    local lo, hi = Get(C_Map.GetMapLevels, mapID)
    Line("zone levels", lo, hi)
    ProbeAvailable(mapID)
    -- parent (continent) and a few neighbours' levels
    local info = Get(C_Map.GetMapInfo, mapID)
    local parent = type(info) == "table" and info.parentMapID
    if parent then
      local kids = Get(C_Map.GetMapChildrenInfo, parent, Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3)
      if type(kids) == "table" then
        Line("zones on", MapName(parent) .. ":", #kids)
        for _, k in ipairs(kids) do
          local a, b = Get(C_Map.GetMapLevels, k.mapID)
          if a then Line(string.format("  %s (%d): levels %s-%s", k.name or "?", k.mapID, tostring(a), tostring(b))) end
        end
      end
    end
  end
  -- quest giver availability checks for a couple of known quests
  local done = Get(C_QuestLog.GetAllCompletedQuestIDs)
  Line("completed quests:", type(done) == "table" and #done or "nil")

  -- talents
  local CT = _G.C_ClassTalents
  if CT and CT.HasUnspentTalentPoints then Line("unspent talents", Get(CT.HasUnspentTalentPoints)) end

  -- professions
  local p1, p2, arch, fish, cook, aid = Get(_G.GetProfessions)
  for _, idx in ipairs({ p1, p2, arch, fish, cook, aid }) do
    if idx then
      local ok, name, _, rank, max = pcall(GetProfessionInfo, idx)
      Line("profession", ok and name or "?", ok and rank or "?", "/", ok and max or "?")
    end
  end
  local Pr = { Get(_G.GetProfessions) }
  Line("GetProfessions raw:", unpack(Pr))

  -- minimap tracking types (is there an "available quests" tracker?)
  local MM = _G.C_Minimap
  if MM and MM.GetNumTrackingTypes then
    for i = 1, (Get(MM.GetNumTrackingTypes) or 0) do
      local t = Get(MM.GetTrackingInfo, i)
      if type(t) == "table" then Line("tracking", i, t.name, "active=" .. tostring(t.active)) end
    end
  end

  -- one bag item through the stats API
  local CC = _G.C_Container
  for bag = 0, 4 do
    for slot = 1, (Get(CC.GetContainerNumSlots, bag) or 0) do
      local link = Get(CC.GetContainerItemLink, bag, slot)
      if link and Get(C_Item.IsEquippableItem, link) then
        local stats = Get(C_Item.GetItemStats, link)
        local s = {}
        if type(stats) == "table" then for k, v in pairs(stats) do s[#s + 1] = k .. "=" .. tostring(v) end end
        Line("item stats", link, table.concat(s, ", "))
        ns.db.probe = out
        ns.Print("probe done: " .. #out .. " lines (saved for analysis on logout).")
        return
      end
    end
  end
  ns.db.probe = out
  ns.Print("probe done: " .. #out .. " lines (saved for analysis on logout).")
end

function P:OnLogin()
  ns:Command("probe", "- research: print what the game's APIs return here", function() P:Run() end)
end
