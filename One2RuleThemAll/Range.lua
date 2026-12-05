-- One2RuleThemAll - Range
-- A range indicator where you look: on the target's name plate (TAB
-- targeting), below screen center, or at the mouse cursor (/o2r rangepos).
--
-- Target an enemy your main spell can't reach: a red glow with your spell's
-- (greyed) icon and "TOO FAR" pulses on it. Step into range: a quick
-- green flash and a click, then it fades away.
--
-- On WoW Forever unit distances are hidden, but spell range checks still
-- work: C_Spell.IsSpellInRange, and IsActionInRange (the check behind red
-- action buttons), which stays readable in combat.

local _, ns = ...
local R = ns:NewModule("Range")
local Get = ns.Get

-- Main spell to judge range by, per class (first one you know wins).
local CLASS_SPELLS = {
  MAGE = { 116, 133, 5143, 2136 },          -- Frostbolt, Fireball, Arcane Missiles, Fire Blast
  WARLOCK = { 686, 172 },                    -- Shadow Bolt, Corruption
  PRIEST = { 585, 589 },                     -- Smite, Shadow Word: Pain
  DRUID = { 5176, 8921 },                    -- Wrath, Moonfire
  SHAMAN = { 403, 8042 },                    -- Lightning Bolt, Earth Shock
  HUNTER = { 75, 3044 },                     -- Auto Shot, Arcane Shot
  PALADIN = { 20271, 635 },                  -- Judgement, Holy Light
  WARRIOR = { 78, 100 },                     -- Heroic Strike, Charge
  ROGUE = { 1752, 53 },                      -- Sinister Strike, Backstab
}

local function Known(id)
  if _G.C_SpellBook and C_SpellBook.IsSpellKnown and Get(C_SpellBook.IsSpellKnown, id) then return true end
  if Get(_G.IsPlayerSpell, id) then return true end
  return Get(_G.IsSpellKnown, id) == true
end

local function SpellName(id)
  if _G.C_Spell and C_Spell.GetSpellName then return Get(C_Spell.GetSpellName, id) end
  return Get(_G.GetSpellInfo, id)
end

local function SpellIcon(id)
  if _G.C_Spell and C_Spell.GetSpellTexture then return Get(C_Spell.GetSpellTexture, id) end
  local _, _, icon = Get(_G.GetSpellInfo, id)
  return icon
end

-- Pick the spell: your override (by name) or the first known class spell.
function R:PickSpell()
  self.spell, self.slot = nil, nil
  local override = ns.settings.range.spell
  if override and override ~= "" then
    self.spell = override
  else
    local _, class = Get(UnitClass, "player")
    for _, id in ipairs(CLASS_SPELLS[class or ""] or {}) do
      if Known(id) then self.spell = id break end
    end
  end
  if not self.spell then return end
  -- find it on your action bars for the in-combat fallback check
  local name = type(self.spell) == "number" and SpellName(self.spell) or self.spell
  self.spellName = name
  for slot = 1, 180 do
    local kind, id = Get(_G.GetActionInfo, slot)
    if kind == "spell" and id and (id == self.spell or SpellName(id) == name) then
      self.slot = slot
      break
    end
  end
  self.icon = SpellIcon(self.spell) or (self.slot and Get(_G.GetActionTexture, self.slot))
  if self.frame then self.frame.icon:SetTexture(self.icon or "Interface\\Icons\\INV_Misc_QuestionMark") end
end

-- true = in range, false = out of range, nil = can't tell
function R:Check()
  if not self.spell then return nil end
  local r
  if _G.C_Spell and C_Spell.IsSpellInRange then r = Get(C_Spell.IsSpellInRange, self.spell, "target") end
  if r == nil and _G.IsSpellInRange and self.spellName then
    local v = Get(_G.IsSpellInRange, self.spellName, "target")
    if v ~= nil then r = (v == 1 or v == true) end
  end
  if r == nil and self.slot then r = Get(_G.IsActionInRange, self.slot) end
  if r == nil then return nil end
  return r == true or r == 1
end

---------------------------------------------------------------------------
-- The cursor frame
---------------------------------------------------------------------------
local function Build()
  local f = CreateFrame("Frame", "One2RuleThemAllRange", UIParent)
  f:SetSize(40, 40)
  f:SetFrameStrata("TOOLTIP")
  f:EnableMouse(false)
  f.glow = f:CreateTexture(nil, "BACKGROUND")
  f.glow:SetPoint("CENTER")
  f.glow:SetSize(96, 96)
  f.glow:SetTexture("Interface\\Cooldown\\star4")
  f.glow:SetBlendMode("ADD")
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(26, 26)
  f.icon:SetPoint("CENTER", 22, -22)        -- just below-right of the pointer
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.border = f:CreateTexture(nil, "OVERLAY")
  f.border:SetPoint("CENTER", f.icon)
  f.border:SetSize(30, 30)
  if f.border.SetColorTexture then f.border:SetColorTexture(1, 1, 1, 1) else f.border:SetTexture(1, 1, 1, 1) end
  f.border:SetDrawLayer("BORDER")
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.text:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
  local font, size = f.text:GetFont()
  if font then f.text:SetFont(font, (size or 12) + 1, "OUTLINE") end
  f:Hide()
  return f
end

-- Where the indicator sits:
--   nameplate: on the target's name plate (where you look after TAB)
--   center:    a fixed spot just below the middle of the screen
--   cursor:    follows the mouse (for click-targeting)
--   auto:      name plate when available, otherwise center
local function TargetPlate()
  local NP = _G.C_NamePlate
  local plate = NP and NP.GetNamePlateForUnit and Get(NP.GetNamePlateForUnit, "target")
  if not plate or (plate.IsForbidden and plate:IsForbidden()) or not plate:IsVisible() then return nil end
  return plate
end

function R:Place(f)
  local mode = ns.settings.range.anchor or "auto"
  f:ClearAllPoints()
  if mode == "cursor" then
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
    return
  end
  if mode == "nameplate" or mode == "auto" then
    local plate = TargetPlate()
    if plate and pcall(f.SetPoint, f, "BOTTOM", plate, "TOP", -22, 10) then return end
    f:ClearAllPoints()
  end
  f:SetPoint("CENTER", UIParent, "CENTER", -22, -110)
end

local state, changedAt = nil, 0
local IN_SOUND = (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) or 856

function R:Update(now)
  local f = self.frame
  local enemy = ns.settings.range.enabled and Get(UnitExists, "target") and Get(UnitCanAttack, "player", "target")
    and not Get(UnitIsDead, "target")
  local inRange = enemy and self:Check()
  if not enemy or inRange == nil then
    state = nil
    f:Hide()
    return
  end
  if inRange ~= state then
    if inRange and state == false and ns.settings.range.sound and PlaySound then pcall(PlaySound, IN_SOUND, "SFX") end
    state, changedAt = inRange, now
  end

  self:Place(f)

  if inRange then
    -- brief green flash, then gone
    local t = now - changedAt
    if t > 0.9 or not ns.settings.range.flash then f:Hide() return end
    local a = 1 - t / 0.9
    f.glow:SetVertexColor(0.2, 1, 0.3, 0.8 * a)
    f.icon:SetDesaturated(false)
    f.icon:SetAlpha(a)
    f.border:SetVertexColor(0.2, 1, 0.3, 0.6 * a)
    f.text:SetText("|cff40ff40IN RANGE|r")
    f.text:SetAlpha(a)
  else
    local pulse = 0.55 + 0.35 * math.sin(now * 7)
    f.glow:SetVertexColor(1, 0.15, 0.1, pulse)
    f.glow:SetSize(84 + 16 * pulse, 84 + 16 * pulse)
    f.icon:SetDesaturated(true)
    f.icon:SetAlpha(1)
    f.border:SetVertexColor(1, 0.2, 0.2, 0.7)
    f.text:SetText("|cffff4040TOO FAR|r")
    f.text:SetAlpha(1)
  end
  f:Show()
end

local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function()
  if ns.ready and R.frame then ns.safecall(R.Update, R, GetTime()) end
end)

-- Re-pick the spell when you learn new spells or change your bars.
for _, ev in ipairs({ "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED", "PLAYER_LEVEL_UP", "LEARNED_SPELL_IN_TAB" }) do
  ns:On(ev, function() if ns.ready then R.repick = true end end)
end
ns:Every(function() if R.repick then R.repick = false; R:PickSpell() end end)

function R:OnLogin()
  self.frame = Build()
  self:PickSpell()
  ns:Command("rangespell", "<spell name>|auto - spell used for the cursor range check", function(arg)
    arg = ns.Trim(arg)
    ns.settings.range.spell = (arg ~= "" and arg:lower() ~= "auto") and arg or nil
    R:PickSpell()
    ns.Print("range check uses: |cffffffff" .. tostring(R.spellName or "nothing found") .. "|r" ..
      (R.slot and (" (action slot " .. R.slot .. ")") or ""))
  end)
  ns:Command("rangepos", "auto|nameplate|center|cursor - where the range indicator sits", function(arg)
    arg = ns.Trim(arg):lower()
    if arg ~= "nameplate" and arg ~= "center" and arg ~= "cursor" then arg = "auto" end
    ns.settings.range.anchor = arg
    ns.Print("range indicator position: |cffffffff" .. arg .. "|r" ..
      (arg == "auto" and " (on the target's name plate, else below screen center)" or "") .. ".")
  end)
  ns:Command("range", "- range indicator on/off", function()
    ns.settings.range.enabled = not ns.settings.range.enabled
    ns.Print("cursor range indicator " .. (ns.settings.range.enabled and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
end
