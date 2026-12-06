-- One2RuleThemAll - Casting
-- Hold-to-cast: WoW's own "press and hold" setting. Hold a spell key and
-- it casts again and again: the legal way to "auto attack" as a caster.

local _, ns = ...
local C = ns:NewModule("Casting")
local Get = ns.Get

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

function C:OnLogin()
  ns:Command("holdcast", "- hold a spell key to keep casting (WoW setting) on/off", function()
    C.SetHoldToCast(not C.HoldToCast())
  end)
end
