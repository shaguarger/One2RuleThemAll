-- One2RuleThemAll - Session
-- XP/hour, time-to-level, kills-to-level, gold/hour, quests, fights.
--
-- The combat log is forbidden on WoW Forever, so kills are inferred:
-- an XP gain while in combat (or within a few seconds after) that is not a
-- quest turn-in counts as a mob kill. DPS is read after each fight from
-- Blizzard's own damage meter (C_DamageMeter) when it exposes plain numbers.

local _, ns = ...
local S = ns:NewModule("Session")
local Get = ns.Get

local KILL_WINDOW = 4       -- seconds after combat that XP still counts as a kill
local QUEST_WINDOW = 1.5    -- seconds after a turn-in that XP counts as quest XP
local KILL_SAMPLES = 15

function ns.MaxLevel()
  return Get(_G.GetMaxLevelForPlayerExpansion) or Get(_G.GetMaxPlayerLevel) or _G.MAX_PLAYER_LEVEL or 60
end

function ns.IsMaxLevel()
  local lvl = Get(UnitLevel, "player") or 1
  if lvl >= ns.MaxLevel() then return true end
  return Get(_G.IsXPUserDisabled) == true
end

function S:Reset()
  self.start = GetTime()
  self.xp, self.mobXP, self.questXP = 0, 0, 0
  self.kills, self.quests, self.deaths, self.levels = 0, 0, 0, 0
  self.startMoney = Get(GetMoney) or 0
  self.lastLevel = Get(UnitLevel, "player") or 1
  self.lastXP = Get(UnitXP, "player") or 0
  self.lastMax = Get(UnitXPMax, "player") or 1
  self.killXP = {}
  self.fight, self.lastFight = nil, nil
end

function S:OnLogin()
  self:Reset()
  ns:Command("reset", "- restart session stats", function()
    S:Reset(); ns.Print("session reset.")
  end)
end

---------------------------------------------------------------------------
-- XP tracking
---------------------------------------------------------------------------
function S:OnXP()
  local lvl = Get(UnitLevel, "player")
  local cur = Get(UnitXP, "player")
  local max = Get(UnitXPMax, "player")
  if not (lvl and cur and max) then return end

  local delta = 0
  if self.lastXP then
    if cur < self.lastXP or lvl > self.lastLevel then
      -- level-up wrap (UnitLevel may lag behind the XP update)
      delta = (self.lastMax - self.lastXP) + cur
      self.lastLevel = math.max(lvl, self.lastLevel + 1)
    else
      delta = cur - self.lastXP
    end
  end
  if lvl > self.lastLevel then self.lastLevel = lvl end
  self.lastXP, self.lastMax = cur, max
  if delta <= 0 then return end

  self.xp = self.xp + delta
  ns.char.xpEarned = (ns.char.xpEarned or 0) + delta

  local now = GetTime()
  if self.lastQuest and now - self.lastQuest < QUEST_WINDOW then
    self.questXP = self.questXP + delta
  elseif self.inCombat or (self.combatEnded and now - self.combatEnded < KILL_WINDOW) then
    self.kills = self.kills + 1
    self.mobXP = self.mobXP + delta
    ns.char.kills = (ns.char.kills or 0) + 1
    table.insert(self.killXP, delta)
    if #self.killXP > KILL_SAMPLES then table.remove(self.killXP, 1) end
  end
end

ns:On("PLAYER_XP_UPDATE", function(_, unit)
  if ns.ready and (unit == nil or unit == "player") then S:OnXP() end
end)

ns:On("PLAYER_LEVEL_UP", function()
  if ns.ready then S.levels = S.levels + 1 end
end)

ns:On("QUEST_TURNED_IN", function()
  if not ns.ready then return end
  S.lastQuest = GetTime()
  S.quests = S.quests + 1
  ns.char.quests = (ns.char.quests or 0) + 1
end)

---------------------------------------------------------------------------
-- Fights + DPS (best effort via Blizzard's damage meter)
---------------------------------------------------------------------------
local function ReadMeterDPS()
  local DM = _G.C_DamageMeter
  if not (DM and DM.GetCombatSessionFromType and Enum) then return nil end
  local sessionEnum = Enum.DamageMeterSessionType
  local typeEnum = Enum.DamageMeterType
  if not (sessionEnum and typeEnum) then return nil end
  local sessionType = sessionEnum.Current or sessionEnum.LastFight or 1
  local meterType = typeEnum.DamageDone or 0
  local session = Get(DM.GetCombatSessionFromType, sessionType, meterType)
  if type(session) ~= "table" or type(session.combatSources) ~= "table" then return nil end
  for _, src in ipairs(session.combatSources) do
    if type(src) == "table" and src.isLocalPlayer == true then
      local dps = src.amountPerSecond
      if type(dps) == "number" and not ns.IsSecret(dps) then return dps end
      local total = src.totalAmount
      if type(total) == "number" and not ns.IsSecret(total) then return nil, total end
    end
  end
  return nil
end

ns:On("PLAYER_REGEN_DISABLED", function()
  S.inCombat = true
  S.fight = { start = GetTime() }
end)

ns:On("PLAYER_REGEN_ENABLED", function()
  S.inCombat = false
  S.combatEnded = GetTime()
  local fight = S.fight
  S.fight = nil
  if not (fight and ns.ready) then return end
  fight.duration = math.max(GetTime() - fight.start, 1)
  -- give the meter a moment to finalize the segment
  ns:After(1, function()
    local dps, total = ReadMeterDPS()
    if not dps and total then dps = total / fight.duration end
    fight.dps = dps
    S.lastFight = fight
    if dps and fight.duration >= 6 and dps > (ns.char.bestDPS or 0) then
      local old = ns.char.bestDPS or 0
      ns.char.bestDPS = dps
      if old > 0 then
        ns.Print(string.format("new personal best: %s DPS (was %s).", ns.Commas(dps), ns.Commas(old)))
      end
    end
  end)
end)

---------------------------------------------------------------------------
-- Stats snapshot for the UI and coach
---------------------------------------------------------------------------
function S:GetStats()
  local now = GetTime()
  local elapsed = now - (self.start or now)
  local hours = math.max(elapsed, 60) / 3600
  local st = {
    elapsed = elapsed, xp = self.xp, kills = self.kills, quests = self.quests,
    deaths = self.deaths, levels = self.levels, mobXP = self.mobXP, questXP = self.questXP,
    inCombat = self.inCombat, lastFight = self.lastFight,
  }
  st.level = Get(UnitLevel, "player") or 1
  st.money = (Get(GetMoney) or 0) - (self.startMoney or 0)
  st.moneyPerHour = st.money / hours
  st.xpPerHour = self.xp / hours
  st.maxLevel = ns.IsMaxLevel()
  st.cur = Get(UnitXP, "player") or 0
  st.max = Get(UnitXPMax, "player") or 1
  if st.max <= 0 then st.max = 1 end
  st.pct = st.cur / st.max * 100
  st.remaining = st.max - st.cur
  st.rested = Get(GetXPExhaustion) or 0
  if self.xp > 0 and elapsed >= 60 and not st.maxLevel then
    st.ttl = st.remaining / (self.xp / elapsed)
  end
  local n = #self.killXP
  if n > 0 then
    local sum = 0
    for i = 1, n do sum = sum + self.killXP[i] end
    st.avgKillXP = sum / n
    st.killsToLevel = math.ceil(st.remaining / st.avgKillXP)
  end
  return st
end
