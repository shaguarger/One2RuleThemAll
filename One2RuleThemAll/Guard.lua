-- One2RuleThemAll - Guard
-- Danger warnings on targeting, and a death journal that learns.
--
-- Health is always a secret value on WoW Forever and the combat log is
-- forbidden, so the guard reads what is still allowed: the level, rank and
-- identity of what you engage. Those same observations become the
-- "suspects" recorded when you die.

local _, ns = ...
local G = ns:NewModule("Guard")
local Get = ns.Get

local SUSPECT_WINDOW = 25   -- seconds a hostile target stays a suspect
local MAX_DEATHS = 100

G.recent = {}               -- recent hostile targets, newest last

local RANK = { elite = "Elite", rareelite = "Rare Elite", worldboss = "Boss", rare = "Rare" }

local function DescribeUnit(unit)
  if not Get(UnitExists, unit) then return nil end
  if not Get(UnitCanAttack, "player", unit) then return nil end
  if Get(UnitIsDead, unit) then return nil end
  local info = {
    name = Get(UnitName, unit),
    level = Get(UnitLevel, unit),
    rank = Get(UnitClassification, unit),
    isPlayer = Get(UnitIsPlayer, unit) == true,
    t = GetTime(),
  }
  if not info.name then return nil end
  return info
end

local function Threat(info)
  local my = Get(UnitLevel, "player") or 1
  local cfg = ns.settings.guard
  if info.level == -1 then return "SKULL: " .. info.name .. " is far above you. Walk away.", true end
  if info.rank == "worldboss" then return "BOSS: " .. info.name, true end
  if info.isPlayer and cfg.players then
    return string.format("Hostile player: %s (%s)", info.name, info.level and info.level > 0 and info.level or "??"), true
  end
  if info.level and info.level - my >= cfg.levelDiff then
    return string.format("%s is +%d levels. Expect misses and big hits.", info.name, info.level - my), info.level - my >= 5
  end
  if cfg.elites and (info.rank == "elite" or info.rank == "rareelite") then
    return string.format("%s: %s. Bring friends or a plan.", RANK[info.rank], info.name), false
  end
  return nil
end

ns:On("PLAYER_TARGET_CHANGED", function()
  if not ns.ready then return end
  local info = DescribeUnit("target")
  if not info then return end
  table.insert(G.recent, info)
  if #G.recent > 12 then table.remove(G.recent, 1) end

  if not ns.settings.guard.enabled then return end
  local msg, loud = Threat(info)
  if msg and G.lastWarned ~= info.name then
    G.lastWarned = info.name
    ns.Alert(msg, 1, loud and 0.15 or 0.55, 0.1, loud and ns.settings.guard.sound)
  end
end)

---------------------------------------------------------------------------
-- Deaths
---------------------------------------------------------------------------
local function Suspects()
  local now, out, seen = GetTime(), {}, {}
  for i = #G.recent, 1, -1 do
    local s = G.recent[i]
    if now - s.t <= SUSPECT_WINDOW and not seen[s.name] then
      seen[s.name] = true
      out[#out + 1] = { name = s.name, level = s.level, rank = s.rank, isPlayer = s.isPlayer }
    end
  end
  return out
end

function G.Lesson(d, char)
  local s = d.suspects and d.suspects[1]
  if s and s.isPlayer then return "PvP death. Watch for hostile players and stay near guards." end
  if s and s.level == -1 then return "You fought a skull-level enemy. Leave it until you outlevel it." end
  if s and s.level and d.level and s.level - d.level >= 3 then
    return string.format("%s was %d levels above you. Level elsewhere first.", s.name, s.level - d.level)
  end
  if s and (s.rank == "elite" or s.rank == "rareelite" or s.rank == "worldboss") then
    return "Elite enemy. Group up, use cooldowns early, or skip it."
  end
  if d.suspects and #d.suspects >= 3 then
    return #d.suspects .. " different enemies in the last 25s. Pull fewer at once and clear the area first."
  end
  local zoneDeaths = 1 -- this death (not in the journal yet)
  for _, other in ipairs(char.deaths) do if other.zone == d.zone then zoneDeaths = zoneDeaths + 1 end end
  if zoneDeaths >= 3 then
    return d.zone .. " has killed you " .. zoneDeaths .. " times. Try another zone or come back later."
  end
  if not s then return "No hostile target seen. Falling, drowning or something you didn't target? Watch your surroundings." end
  return "Rest to full before each pull, and keep an escape (potion, bandage, CC) ready."
end

ns:On("PLAYER_DEAD", function()
  if not ns.ready then return end
  local c = ns.char
  local d = {
    at = time(),
    level = Get(UnitLevel, "player"),
    zone = Get(GetRealZoneText) or "?",
    subzone = Get(GetSubZoneText),
    suspects = Suspects(),
    group = Get(_G.IsInGroup) == true,
  }
  d.lesson = G.Lesson(d, c)
  table.insert(c.deaths, 1, d)
  while #c.deaths > MAX_DEATHS do table.remove(c.deaths) end
  c.totalDeaths = (c.totalDeaths or 0) + 1
  if ns.Session then ns.Session.deaths = (ns.Session.deaths or 0) + 1 end

  local who = d.suspects[1] and d.suspects[1].name or "unknown causes"
  ns.Print(string.format("|cffff4040Death #%d|r in %s. Likely: %s.", c.totalDeaths, d.zone, who))
  ns.Print("|cffffd200Lesson:|r " .. d.lesson)
end)

-- Your most common killer across this character's journal.
function G.TopKillers(deaths, n)
  local counts = {}
  for _, d in ipairs(deaths or {}) do
    local s = d.suspects and d.suspects[1]
    local key = s and s.name or "(unknown)"
    counts[key] = (counts[key] or 0) + 1
  end
  local list = {}
  for k, v in pairs(counts) do list[#list + 1] = { name = k, count = v } end
  table.sort(list, function(a, b) return a.count > b.count end)
  while #list > (n or 5) do table.remove(list) end
  return list
end

function G:OnLogin()
  ns:Command("guard", "on|off - danger warnings when targeting", function(arg)
    arg = arg:lower()
    if arg == "on" then ns.settings.guard.enabled = true
    elseif arg == "off" then ns.settings.guard.enabled = false
    else ns.settings.guard.enabled = not ns.settings.guard.enabled end
    ns.Print("danger guard " .. (ns.settings.guard.enabled and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
end
