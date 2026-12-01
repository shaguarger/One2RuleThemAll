-- One2RuleThemAll - Roster
-- Account-wide character book: level, gold, item level, /played, and an
-- exact per-level timeline so every level-up is compared with your records.

local _, ns = ...
local R = ns:NewModule("Roster")
local Get = ns.Get

---------------------------------------------------------------------------
-- /played: synced silently, estimated between syncs
---------------------------------------------------------------------------
function ns.GetPlayed()
  if ns.playedBase and ns.playedSyncAt then
    return ns.playedBase + (GetTime() - ns.playedSyncAt)
  end
  return ns.char and ns.char.played
end

local muted = {}
function R:RequestPlayed()
  if not _G.RequestTimePlayed then return end
  -- keep "Total time played" out of chat for our own requests
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf and cf.IsEventRegistered and cf:IsEventRegistered("TIME_PLAYED_MSG") then
      cf:UnregisterEvent("TIME_PLAYED_MSG")
      muted[#muted + 1] = cf
    end
  end
  self.waiting = true
  pcall(RequestTimePlayed)
  ns:After(5, function() R:Unmute() end) -- safety net
end

function R:Unmute()
  for i = #muted, 1, -1 do
    pcall(muted[i].RegisterEvent, muted[i], "TIME_PLAYED_MSG")
    muted[i] = nil
  end
  self.waiting = false
end

ns:On("TIME_PLAYED_MSG", function(_, total, thisLevel)
  if R.waiting then ns:After(0, function() R:Unmute() end) end
  if not ns.ready or type(total) ~= "number" or ns.IsSecret(total) then return end
  local c = ns.char
  ns.playedBase, ns.playedSyncAt = total, GetTime()
  c.played = total

  -- exact start of the current level
  local lvl = Get(UnitLevel, "player")
  if lvl and type(thisLevel) == "number" and not ns.IsSecret(thisLevel) then
    local rec = c.levels[lvl] or {}
    rec.played = total - thisLevel
    rec.partial = nil
    if not rec.at then rec.at = time() - thisLevel end
    c.levels[lvl] = rec
    local prev = c.levels[lvl - 1]
    if prev and prev.played and not prev.partial then
      prev.took = rec.played - prev.played
    end
  end
end)

---------------------------------------------------------------------------
-- Snapshot
---------------------------------------------------------------------------
function R:Snapshot()
  local c = ns.char
  if not c then return end
  c.level = Get(UnitLevel, "player") or c.level
  c.money = Get(GetMoney) or c.money
  c.zone = Get(GetRealZoneText) or c.zone
  c.lastSeen = time()
  c.played = ns.GetPlayed() or c.played
  if not InCombatLockdown() then
    local _, equipped = Get(_G.GetAverageItemLevel)
    if type(equipped) == "number" and equipped > 0 then c.ilvl = math.floor(equipped + 0.5) end
  end
end

function R:OnLogin()
  local c = ns.char
  if c.played then ns.playedBase, ns.playedSyncAt = c.played, GetTime() end
  local lvl = Get(UnitLevel, "player") or 1
  if not c.levels[lvl] then
    -- addon installed mid-level: start known only after the /played sync
    c.levels[lvl] = { at = time(), partial = true }
  end
  self:Snapshot()
  ns:After(4, function() R:RequestPlayed() end)
  ns:Every(function()
    R.tick = (R.tick or 0) + 1
    if R.tick % 30 == 0 then R:Snapshot() end
  end)
end

ns:On("PLAYER_MONEY", function() if ns.ready then R:Snapshot() end end)
ns:On("PLAYER_EQUIPMENT_CHANGED", function() if ns.ready then R:Snapshot() end end)
ns:On("ZONE_CHANGED_NEW_AREA", function() if ns.ready then R:Snapshot() end end)
ns:On("PLAYER_LOGOUT", function() if ns.ready then R:Snapshot() end end)

---------------------------------------------------------------------------
-- Level-ups and records
---------------------------------------------------------------------------
-- Fastest time any of your characters spent on `level`.
function ns.BestLevelTime(level)
  local best, who
  for name, ch in pairs(ns.db.chars) do
    local rec = ch.levels and ch.levels[level]
    if rec and rec.took and rec.took > 0 and (not best or rec.took < best) then
      best, who = rec.took, name
    end
  end
  return best, who
end

ns:On("PLAYER_LEVEL_UP", function(_, newLevel)
  if not ns.ready then return end
  local c = ns.char
  newLevel = tonumber(newLevel) or ((Get(UnitLevel, "player") or 1) + 1)
  local played = ns.GetPlayed()
  c.levels[newLevel] = { at = time(), played = played }
  c.level = newLevel

  local prev = c.levels[newLevel - 1]
  local msg = string.format("%sLEVEL %d!|r", ns.C, newLevel)
  if prev and prev.played and played and not prev.partial then
    local took = played - prev.played
    local best, who = ns.BestLevelTime(newLevel - 1)
    prev.took = took
    msg = msg .. " Level " .. (newLevel - 1) .. " took " .. ns.Time(took) .. " played."
    if not best or took < best then
      msg = msg .. " |cff40ff40New account record!|r"
    else
      msg = msg .. string.format(" Record: %s (%s).", ns.Time(best), who)
    end
  end
  ns.Print(msg)
  ns.Alert(string.format("Level %d!", newLevel), 0.9, 0.7, 0.15, false)
  -- resync so the new level's start is exact
  ns:After(3, function() R:RequestPlayed() end)
end)
