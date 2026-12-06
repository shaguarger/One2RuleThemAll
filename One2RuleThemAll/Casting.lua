-- One2RuleThemAll - Casting
-- 1. Hold-to-cast: WoW's own "press and hold" setting. Hold a spell key and
--    it casts again and again: the legal way to "auto attack" as a caster.
-- 2. Cast timing bar: fills during your cast or global cooldown and turns
--    green "NOW" when your next press will be accepted (spell queue window),
--    so the next cast follows without a gap.
--
-- Cooldowns are hidden from addons in combat on WoW Forever, so the bar
-- works from cast events: the cast time is read when the game allows it,
-- otherwise learned from your previous cast. The caster GCD is 1.5 s.

local _, ns = ...
local C = ns:NewModule("Casting")
local Get = ns.Get

local GCD = 1.5
local HELD_CVAR = "ActionButtonUseKeyHeldSpell"

---------------------------------------------------------------------------
-- Hold-to-cast
---------------------------------------------------------------------------
local function GetCV(name)
  if _G.C_CVar and C_CVar.GetCVar then return Get(C_CVar.GetCVar, name) end
  return Get(_G.GetCVar, name)
end

local function SetCV(name, value)
  if InCombatLockdown() then return false end
  if _G.C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, name, value) end
  return pcall(_G.SetCVar, name, value)
end

function C.HoldToCast() return GetCV(HELD_CVAR) == "1" end

function C.SetHoldToCast(on)
  if not SetCV(HELD_CVAR, on and "1" or "0") then
    ns.Print("can't change that in combat; try again after the fight.")
    return
  end
  ns.Print("hold-to-cast " .. (on and "|cff40ff40on|r: hold a spell key on your action bar and it keeps casting."
    or "|cffff4040off|r."))
end

local function QueueWindow()
  local v = tonumber(GetCV("SpellQueueWindow"))
  return (v and v > 0 and v or 400) / 1000
end

---------------------------------------------------------------------------
-- Timing state from cast events
---------------------------------------------------------------------------
-- block = { kind, text, untilT }: interrupted / stunned / silenced etc.
local st = { mode = nil, start = 0, finish = 0, lastCast = nil, readyAt = 0,
             pushes = 0, pushedAt = 0, pushAmt = 0, block = nil }

local function CastWindow(fn)
  -- UnitCastingInfo / UnitChannelInfo: name, text, texture, startMS, endMS, ...
  local ok, name, _, _, startMS, endMS = pcall(fn, "player")
  if not ok or name == nil then return nil end
  if type(startMS) == "number" and type(endMS) == "number"
    and not ns.IsSecret(startMS) and not ns.IsSecret(endMS) and endMS > startMS then
    return startMS / 1000, endMS / 1000, true
  end
  return nil, nil, true -- casting, but times hidden
end

local function StillCasting()
  local _, _, c = CastWindow(UnitCastingInfo)
  if c then return true end
  local _, _, ch = CastWindow(UnitChannelInfo)
  return ch and true or false
end

local function Begin(mode, fn)
  local now = GetTime()
  local s, e = CastWindow(fn)
  if not s then
    s = now
    e = now + (st.lastCast or 2.5)
  end
  st.mode, st.start, st.finish = mode, s, math.max(e, s + GCD)
  st.measured, st.pushes, st.block = now, 0, nil
end

-- Re-read the real end time: getting hit pushes a cast back (and shortens a
-- channel). Called every frame while casting and on DELAYED events.
local function Refresh(markPush)
  if st.mode ~= "cast" and st.mode ~= "channel" then return end
  local s, e = CastWindow(st.mode == "cast" and UnitCastingInfo or UnitChannelInfo)
  if not s then
    if markPush and st.mode == "cast" then
      -- times hidden: assume the classic 0.5 s pushback
      st.finish = st.finish + 0.5
      st.pushes, st.pushedAt, st.pushAmt = st.pushes + 1, GetTime(), 0.5
    end
    return
  end
  local diff = e - st.finish
  if markPush or diff > 0.05 or diff < -0.05 then
    if st.mode == "cast" and diff > 0.05 then
      st.pushes, st.pushedAt, st.pushAmt = st.pushes + 1, GetTime(), diff
    elseif st.mode == "channel" and diff < -0.05 then
      st.pushes, st.pushedAt, st.pushAmt = st.pushes + 1, GetTime(), -diff
    end
  end
  st.start, st.finish = s, math.max(e, s + 0.1)
end

local tipAt = 0
local function PushbackTip()
  if st.pushes < 2 or GetTime() - tipAt < 300 then return end
  tipAt = GetTime()
  local _, class = UnitClass("player")
  if class == "MAGE" then
    ns.Print("|cffff8040pushback:|r every hit delays your cast. Frost Nova, step out of melee, then cast (or Fire Blast / wand to finish).")
  else
    ns.Print("|cffff8040pushback:|r every hit delays your cast. Get out of melee or stop the attacker first, then cast.")
  end
end

ns:On("UNIT_SPELLCAST_START", function(_, unit)
  if unit == "player" then Begin("cast", UnitCastingInfo) end
end)
ns:On("UNIT_SPELLCAST_CHANNEL_START", function(_, unit)
  if unit == "player" then Begin("channel", UnitChannelInfo) end
end)
ns:On("UNIT_SPELLCAST_DELAYED", function(_, unit)
  if unit == "player" then Refresh(true); PushbackTip() end
end)
ns:On("UNIT_SPELLCAST_CHANNEL_UPDATE", function(_, unit)
  if unit == "player" then Refresh(true); PushbackTip() end
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit)
  if unit ~= "player" then return end
  local now = GetTime()
  if st.mode == "cast" then
    local took = now - (st.measured or now)
    -- learn the base cast time only from casts that weren't pushed back
    if st.pushes == 0 and took >= 1 and took <= 10 then st.lastCast = took end
    st.mode, st.readyAt = nil, now
  elseif st.mode ~= "channel" then
    -- instant spell: global cooldown
    st.mode, st.start, st.finish = "gcd", now, now + GCD
  end
end)
ns:On("UNIT_SPELLCAST_INTERRUPTED", function(_, unit)
  if unit ~= "player" or (st.mode ~= "cast" and st.mode ~= "channel") then return end
  st.mode, st.readyAt = nil, 0
  -- a kick locks the school for a few seconds; plain movement just cancels
  st.block = { kind = "interrupt", text = "INTERRUPTED", untilT = GetTime() + 1.2 }
end)
local function Stop(_, unit)
  if unit ~= "player" or (st.mode ~= "cast" and st.mode ~= "channel") then return end
  if StillCasting() then return end
  st.mode, st.readyAt = nil, GetTime()
end
ns:On("UNIT_SPELLCAST_STOP", Stop)
ns:On("UNIT_SPELLCAST_CHANNEL_STOP", Stop)
-- FAILED fires when you press a key mid-cast ("another action is in
-- progress"), so it must never end the bar on its own.
ns:On("UNIT_SPELLCAST_FAILED", Stop)

---------------------------------------------------------------------------
-- Loss of control: stun, fear, silence, school lockout
---------------------------------------------------------------------------
local LOC_TEXT = {
  STUN = "STUNNED", STUN_MECHANIC = "STUNNED", FEAR = "FEARED", FEAR_MECHANIC = "FEARED",
  CHARM = "CHARMED", CONFUSE = "INCAPACITATED", POSSESS = "POSSESSED",
  SILENCE = "SILENCED", PACIFYSILENCE = "SILENCED", SCHOOL_INTERRUPT = "LOCKED OUT",
  DISARM = "DISARMED", ROOT = nil,
}
local locCheck, locState = 0, nil

local function LossOfControl(now)
  if now - locCheck < 0.1 then return locState end
  locCheck, locState = now, nil
  local L = _G.C_LossOfControl
  if not L then return nil end
  local data
  if L.GetActiveLossOfControlDataByUnit then
    data = Get(L.GetActiveLossOfControlDataByUnit, "player", 1)
  elseif L.GetActiveLossOfControlData then
    data = Get(L.GetActiveLossOfControlData, 1)
  end
  if type(data) ~= "table" then return nil end
  local okT, locType = pcall(function() return data.locType end)
  if not okT or ns.IsSecret(locType) then return nil end
  local label = LOC_TEXT[locType]
  if not label then return nil end
  local left = data.timeRemaining
  if ns.IsSecret(left) or type(left) ~= "number" then left = nil end
  local school = data.lockoutSchool
  if locType == "SCHOOL_INTERRUPT" and type(school) == "number" and not ns.IsSecret(school)
    and _G.GetSchoolString then
    local okS, name = pcall(GetSchoolString, school)
    if okS and type(name) == "string" and not ns.IsSecret(name) then label = name:upper() .. " LOCKED" end
  end
  locState = { text = label, left = left }
  return locState
end

---------------------------------------------------------------------------
-- The bar
---------------------------------------------------------------------------
local W, H = 220, 14

local function Build()
  local f = CreateFrame("Frame", "One2RuleThemAllCastTiming", UIParent)
  f:SetSize(W, H)
  f:SetMovable(true)
  f:EnableMouse(false)
  local pt = ns.settings.casting.point
  if pt then f:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 0, -150) end

  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  if f.bg.SetColorTexture then f.bg:SetColorTexture(0, 0, 0, 0.6) else f.bg:SetTexture(0, 0, 0, 0.6) end
  f.bar = CreateFrame("StatusBar", nil, f)
  f.bar:SetAllPoints()
  f.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  f.bar:SetMinMaxValues(0, 1)
  -- the "press now" zone at the end of the bar
  f.zone = f:CreateTexture(nil, "ARTWORK")
  f.zone:SetPoint("TOPRIGHT")
  f.zone:SetPoint("BOTTOMRIGHT")
  if f.zone.SetColorTexture then f.zone:SetColorTexture(0.2, 1, 0.3, 0.35) else f.zone:SetTexture(0.2, 1, 0.3, 0.35) end
  f.border = CreateFrame("Frame", nil, f, _G.BackdropTemplateMixin and "BackdropTemplate" or nil)
  f.border:SetPoint("TOPLEFT", -2, 2)
  f.border:SetPoint("BOTTOMRIGHT", 2, -2)
  if f.border.SetBackdrop then
    f.border:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 })
    f.border:SetBackdropBorderColor(0.9, 0.7, 0.15, 0.9)
  end
  f.text = f.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.text:SetPoint("CENTER")
  local font, size = f.text:GetFont()
  if font then f.text:SetFont(font, size or 10, "OUTLINE") end
  f:Hide()
  return f
end

local function ShowBlocked(f, text, left)
  f.bar:SetValue(1)
  f.bar:SetStatusBarColor(0.85, 0.1, 0.1)
  f.zone:Hide()
  f.text:SetText("|cffffffff" .. text .. (left and string.format(" %.1f", left) or "") .. "|r")
  f:Show()
end

function C:Update(now)
  local f = self.bar
  if not ns.settings.casting.bar then f:Hide() return end
  if self.moving then
    st.mode, st.start, st.finish = "gcd", now - 1, now + 30
  end
  local q = QueueWindow()

  -- 1. You can't cast at all right now: say so instead of "NOW"
  local loc = LossOfControl(now)
  if loc then ShowBlocked(f, loc.text, loc.left) return end
  if st.block then
    if now < st.block.untilT then ShowBlocked(f, st.block.text) return end
    st.block = nil
  end

  if st.mode then
    if st.mode == "cast" or st.mode == "channel" then Refresh(false) end
    local dur = math.max(st.finish - st.start, 0.1)
    local left = st.finish - now
    if left <= -0.3 and (st.mode == "gcd" or not StillCasting()) then
      -- prediction ran out without an event: treat as done
      st.mode, st.readyAt = nil, now
    else
      if left < 0 then left = 0 end
      local pushed = now - st.pushedAt < 0.8
      f.bar:SetValue(math.min(math.max((now - st.start) / dur, 0), 1))
      f.zone:SetWidth(math.min(q / dur, 1) * W)
      f.zone:Show()
      if pushed then
        f.bar:SetStatusBarColor(1, 0.35, 0.1)
        f.text:SetText(string.format("|cffffffffPUSHBACK +%.1f|r  %.1f", st.pushAmt, left))
      elseif left <= q then
        f.bar:SetStatusBarColor(0.2, 0.95, 0.3)
        f.text:SetText("|cffffffffNOW|r")
      else
        f.bar:SetStatusBarColor(1, 0.75, 0.1)
        f.text:SetText(string.format("%.1f", left))
      end
      f:Show()
      return
    end
  end
  -- just finished: a short green "NOW" so you see you're free to cast
  if st.readyAt and now - st.readyAt < 0.6 and InCombatLockdown() then
    f.bar:SetValue(1)
    f.bar:SetStatusBarColor(0.2, 0.95, 0.3)
    f.zone:Hide()
    f.text:SetText("|cffffffffNOW|r")
    f:Show()
    return
  end
  f:Hide()
end

local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function()
  if ns.ready and C.bar then ns.safecall(C.Update, C, GetTime()) end
end)

function C:OnLogin()
  self.bar = Build()
  ns:Command("holdcast", "- hold a spell key to keep casting (WoW setting) on/off", function()
    C.SetHoldToCast(not C.HoldToCast())
  end)
  ns:Command("castbar", "- cast timing bar on/off", function()
    ns.settings.casting.bar = not ns.settings.casting.bar
    ns.Print("cast timing bar " .. (ns.settings.casting.bar and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
  ns:Command("castbarpos", "- move the cast timing bar (drag it, then run again to lock)", function()
    local f = C.bar
    if C.moving then
      C.moving = false
      f:EnableMouse(false)
      f:SetScript("OnMouseDown", nil)
      f:SetScript("OnMouseUp", nil)
      local p, _, rp, x, y = f:GetPoint()
      ns.settings.casting.point = { p, rp, x, y }
      st.mode = nil
      ns.Print("cast timing bar locked.")
    else
      C.moving = true
      f:EnableMouse(true)
      f:SetScript("OnMouseDown", function(self) self:StartMoving() end)
      f:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)
      ns.Print("drag the cast timing bar, then type /o2r castbarpos again.")
    end
  end)
end
