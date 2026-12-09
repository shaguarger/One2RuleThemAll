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

---------------------------------------------------------------------------
-- Time to max level
---------------------------------------------------------------------------
-- XP needed per level (classic curve). Forever's own numbers come from
-- UnitXPMax for the current level; the rest of the curve is scaled to match.
local XP_TABLE = {
  400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600,
  8800, 10100, 11400, 12900, 14400, 16000, 17700, 19400, 21300, 23200,
  25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400,
  50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700,
  95800, 101000, 106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500,
  153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800,
}

-- XP per kill grows with level (same-level mob: 45 + 5 x level), so your XP
-- per hour does too. "Effort" = XP divided by that, a level-neutral unit.
local function MobXP(level) return 45 + 5 * level end

local function LevelXP(level, scale)
  local base = XP_TABLE[level] or XP_TABLE[#XP_TABLE] * (1 + 0.04 * (level - #XP_TABLE))
  return base * scale
end

-- Pace = effort per played second, from three sources.
function S:ToCap(st)
  st = st or self:GetStats()
  local cap = ns.MaxLevel()
  local lvl = st.level
  if st.maxLevel or lvl >= cap then return nil end
  local scale = (XP_TABLE[lvl] and st.max > 1) and (st.max / XP_TABLE[lvl]) or 1

  -- effort still to do
  local effort = st.remaining / MobXP(lvl)
  for L = lvl + 1, cap - 1 do effort = effort + LevelXP(L, scale) / MobXP(L) end

  local c = ns.char
  local paces = {}

  -- 1. your last finished levels (played time per level, exact)
  local e, t, n = 0, 0, 0
  for L = lvl - 1, math.max(1, lvl - 5), -1 do
    local rec = c.levels and c.levels[L]
    if rec and rec.took and rec.took > 60 and not rec.partial then
      e, t, n = e + LevelXP(L, scale) / MobXP(L), t + rec.took, n + 1
    end
  end
  if n >= 1 and t > 0 then paces.recent = { pace = e / t, levels = n } end

  -- 2. the whole character: all XP so far over total played time
  local played = ns.GetPlayed and ns.GetPlayed()
  if played and played > 600 then
    local done = st.cur / MobXP(lvl)
    for L = 1, lvl - 1 do done = done + LevelXP(L, scale) / MobXP(L) end
    paces.life = { pace = done / played }
  end

  -- 3. this session
  if st.xp > 0 and st.elapsed >= 900 then
    paces.session = { pace = (st.xp / MobXP(lvl)) / st.elapsed }
  end

  local main = paces.recent or paces.life or paces.session
  if not main then return { cap = cap, effort = effort } end
  local res = { cap = cap, effort = effort, secs = effort / main.pace,
    basis = paces.recent and string.format("your last %d level%s", paces.recent.levels, paces.recent.levels > 1 and "s" or "")
      or paces.life and "your whole /played" or "this session" }
  if paces.session and main ~= paces.session then res.sessionSecs = effort / paces.session.pace end

  -- calendar estimate: how much of real time you usually play
  local first
  for L, rec in pairs(c.levels or {}) do
    if rec.at and rec.played and not rec.partial and (not first or rec.at < first.at) then first = rec end
  end
  if first and played then
    local real, game = time() - first.at, played - first.played
    if real >= 3 * 86400 and game > 0 then
      res.perDay = game / real * 86400
      res.date = time() + res.secs / (game / real)
    end
  end
  return res
end

-- "~41h played" (+ calendar date) for HUD and tabs
function S:ToCapText(st, long)
  local r = self:ToCap(st)
  if not r then return nil end
  if not r.secs then return string.format("%d in ? (need /played or 15 min of data)", r.cap) end
  local s = string.format("%d in ~%s played", r.cap, ns.Time(r.secs))
  if long then
    s = s .. " |cff999999(pace of " .. r.basis
    if r.sessionSecs then s = s .. "; today's pace: " .. ns.Time(r.sessionSecs) end
    s = s .. ")|r"
    if r.date then
      s = s .. string.format("\n  you play ~%s a day, so around |cffffffff%s|r",
        ns.Time(r.perDay), date("%d %b", r.date))
    end
  end
  return s
end
