-- One2RuleThemAll - Core
-- Event bus, timers, saved variables, safe API helpers, slash commands.
--
-- WoW Forever (interface 16001) runs the modern API with Midnight combat
-- restrictions: no combat log, "secret" values for health and many getters,
-- blank realm names. Every game call that might be missing, forbidden or
-- secret goes through ns.Get() so the addon degrades instead of erroring.

local ADDON, ns = ...
_G.One2RuleThemAll = ns

ns.name = ADDON
ns.C = "|cffe6b422"          -- signature gold
ns.modules = {}

---------------------------------------------------------------------------
-- Safe API access
---------------------------------------------------------------------------
local issecret = _G.issecretvalue or function() return false end
ns.IsSecret = issecret

-- Calls fn(...) protected. Returns up to 4 results, or nil if the call
-- errored, the function does not exist, or any result is a secret value.
function ns.Get(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if not ok then return nil end
  if issecret(a) or issecret(b) or issecret(c) or issecret(d) then return nil end
  return a, b, c, d
end
local Get = ns.Get

local getMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
ns.version = Get(getMeta, ADDON, "Version") or "1.0.0"

---------------------------------------------------------------------------
-- Output helpers
---------------------------------------------------------------------------
function ns.Print(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
  DEFAULT_CHAT_FRAME:AddMessage(ns.C .. "One2RuleThemAll|r: " .. table.concat(parts, " "))
end

-- Big centre-screen warning with optional sound. Falls back gracefully.
function ns.Alert(msg, r, g, b, withSound)
  r, g, b = r or 1, g or 0.3, b or 0.2
  local shown = false
  if RaidNotice_AddMessage and RaidWarningFrame then
    shown = pcall(RaidNotice_AddMessage, RaidWarningFrame, msg, { r = r, g = g, b = b })
  end
  if not shown and UIErrorsFrame then
    shown = pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, msg, r, g, b, 1)
  end
  if not shown then ns.Print(msg) end
  if withSound and PlaySound then
    local kit = (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959
    pcall(PlaySound, kit, "Master")
  end
end

---------------------------------------------------------------------------
-- Formatting
---------------------------------------------------------------------------
function ns.Commas(n)
  n = math.floor((n or 0) + 0.5)
  local s, k = tostring(math.abs(n))
  repeat s, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2") until k == 0
  return (n < 0 and "-" or "") .. s
end

function ns.Short(n)
  n = n or 0
  local a = math.abs(n)
  if a >= 1e6 then return string.format("%.2fm", n / 1e6) end
  if a >= 1e4 then return string.format("%.1fk", n / 1e3) end
  return ns.Commas(n)
end

function ns.Time(sec)
  if not sec or sec ~= sec or sec == math.huge then return "?" end
  sec = math.floor(math.max(0, sec))
  local d = math.floor(sec / 86400); sec = sec % 86400
  local h = math.floor(sec / 3600); sec = sec % 3600
  local m = math.floor(sec / 60); local s = sec % 60
  if d > 0 then return string.format("%dd %dh", d, h) end
  if h > 0 then return string.format("%dh %dm", h, m) end
  if m > 0 then return string.format("%dm %ds", m, s) end
  return string.format("%ds", s)
end

function ns.Money(copper)
  copper = math.floor(copper or 0)
  local neg = copper < 0
  copper = math.abs(copper)
  local g = math.floor(copper / 10000)
  local s = math.floor((copper % 10000) / 100)
  local c = copper % 100
  local out = {}
  if g > 0 then out[#out + 1] = ns.Commas(g) .. "|cffffd700g|r" end
  if s > 0 or g > 0 then out[#out + 1] = s .. "|cffc7c7cfs|r" end
  if g == 0 then out[#out + 1] = c .. "|cffeda55fc|r" end
  return (neg and "-" or "") .. table.concat(out, " ")
end

function ns.Ago(t)
  if not t then return "never" end
  local d = time() - t
  if d < 90 then return "just now" end
  return ns.Time(d) .. " ago"
end

function ns.ClassColor(classFile)
  local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
  if not c then return "|cffffffff" end
  return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
end

function ns.Trim(s) return (s or ""):match("^%s*(.-)%s*$") end

---------------------------------------------------------------------------
-- Events (each handler isolated; each distinct error reported only once)
---------------------------------------------------------------------------
local frame = CreateFrame("Frame")
local handlers = {}
local reported = {}

local function safecall(fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    err = tostring(err)
    if not reported[err] then
      reported[err] = true
      local h = geterrorhandler and geterrorhandler()
      if h then h(err) end
    end
  end
  return ok
end
ns.safecall = safecall

-- Returns false if the client refuses the event (missing or forbidden).
function ns:On(event, fn)
  if not handlers[event] then
    if not pcall(frame.RegisterEvent, frame, event) then return false end
    handlers[event] = {}
  end
  table.insert(handlers[event], fn)
  return true
end

frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do safecall(list[i], event, ...) end
end)

---------------------------------------------------------------------------
-- Timers: 1-second ticker + one-shot delays (no C_Timer dependency)
---------------------------------------------------------------------------
local tickers, timers, acc = {}, {}, 0
function ns:Every(fn) tickers[#tickers + 1] = fn end
function ns:After(sec, fn) timers[#timers + 1] = { at = GetTime() + sec, fn = fn } end

frame:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < 1 then return end
  acc = 0
  local now = GetTime()
  for i = #timers, 1, -1 do
    if timers[i].at <= now then
      local t = table.remove(timers, i)
      safecall(t.fn)
    end
  end
  if ns.ready then
    for i = 1, #tickers do safecall(tickers[i]) end
  end
end)

---------------------------------------------------------------------------
-- Modules
---------------------------------------------------------------------------
function ns:NewModule(name)
  local m = { name = name }
  self[name] = m
  self.modules[#self.modules + 1] = m
  return m
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------
local DEFAULTS = {
  settings = {
    hud = { shown = true, locked = false, scale = 1 },
    window = {},
    tab = "overview",
    guard = { enabled = true, levelDiff = 3, sound = true, elites = true, players = true },
    coach = { chatTips = true },
    junk = { enabled = true },
    arrow = { shown = true, locked = false, radar = false, list = false, objectives = true, height = 520 },
    mapPins = { shown = true, areas = true, minimap = true },
    auto = { repair = true, quests = true, gossip = true, yieldToGuides = true },
    route = { enabled = true },
    coords = { map = true, hud = true },
    trainer = { button = true, remind = true },
    consume = { enabled = true },
    sonar = { enabled = true },
    callouts = { enabled = true },
    range = { enabled = true, sound = true, flash = true, anchor = "auto" },
    questie = { use = true, available = true, availableInRoute = true, hideOwnPins = true },
    advisor = { tooltips = true, upgrades = true, rewards = true },
    plan = { levelCard = true },
    bank = { tooltips = true },
    questView = "compact",
  },
  chars = {},
}

local CHAR_DEFAULTS = {
  levels = {}, deaths = {}, goals = {}, questPos = {}, waypoints = {},
  kills = 0, quests = 0, bestDPS = 0, xpEarned = 0,
}

local function merge(dst, src)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      merge(dst[k], v)
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
  return dst
end

-- WoW Forever has no realms and character names are unique per region,
-- so the name alone is the key.
function ns.CharKey()
  return Get(UnitName, "player") or "Unknown"
end

ns:On("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  One2RuleThemAllDB = merge(type(One2RuleThemAllDB) == "table" and One2RuleThemAllDB or {}, DEFAULTS)
  ns.db = One2RuleThemAllDB
  ns.settings = ns.db.settings

  -- one-time migrations when defaults change meaningfully
  local s = ns.settings
  if (ns.db.schema or 1) < 2 then
    -- v2: no radar ring and no on-screen list (both live in the original
    -- maps / the window now); minimap shows one rim arrow instead of icons
    s.arrow.radar = false
    s.arrow.list = false
    ns.db.schema = 2
  end
end)

ns:On("PLAYER_LOGIN", function()
  local key = ns.CharKey()
  local char = merge(ns.db.chars[key] or {}, CHAR_DEFAULTS)
  ns.db.chars[key] = char
  ns.char, ns.charKey = char, key

  char.name = key
  local _, classFile = Get(UnitClass, "player")
  char.class = Get(UnitClass, "player") or char.class
  char.classFile = classFile or char.classFile
  char.race = Get(UnitRace, "player") or char.race
  char.faction = Get(UnitFactionGroup, "player") or char.faction
  if not char.created then char.created = time() end

  for _, m in ipairs(ns.modules) do
    if m.OnLogin then safecall(m.OnLogin, m) end
  end
  ns.ready = true
  ns.Print("v" .. ns.version .. " ready. " .. ns.C .. "/o2r|r opens the window, " .. ns.C .. "/o2r help|r lists commands.")
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
ns.commands, ns.commandOrder = {}, {}
function ns:Command(name, usage, fn)
  self.commands[name] = { usage = usage, fn = fn }
  self.commandOrder[#self.commandOrder + 1] = name
end

local function help()
  ns.Print("commands:")
  for _, name in ipairs(ns.commandOrder) do
    DEFAULT_CHAT_FRAME:AddMessage("  " .. ns.C .. "/o2r " .. name .. "|r " .. ns.commands[name].usage)
  end
end

SLASH_ONE2RULETHEMALL1 = "/o2r"
SLASH_ONE2RULETHEMALL2 = "/one2rule"
SlashCmdList.ONE2RULETHEMALL = function(msg)
  if not ns.ready then return end
  local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then
    if ns.UI then ns.UI:Toggle() end
  elseif cmd == "help" or cmd == "?" then
    help()
  elseif ns.commands[cmd] then
    ns.commands[cmd].fn(rest or "")
  else
    ns.Print("unknown command '" .. cmd .. "'.")
    help()
  end
end
