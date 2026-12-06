-- One2RuleThemAll - MiniPins
-- One marker on Blizzard's own minimap for your current target (or next
-- route step): a small arrow on the rim pointing the way while it's out of
-- range, a dot with distance once it's on the minimap. Quest icons
-- themselves are left to Blizzard and Questie.

local _, ns = ...
local MP = ns:NewModule("MiniPins")
local Get = ns.Get

-- Minimap view radius in yards per zoom level (fallback when the game
-- doesn't report it).
local OUTDOOR = { [0] = 233.3, 200, 166.7, 133.3, 100, 66.7 }
local INDOOR = { [0] = 150, 120, 90, 60, 40, 25 }

local function ViewRadius()
  local CM = _G.C_Minimap
  local r = CM and Get(CM.GetViewRadius)
  if r and r > 0 then return r end
  local zoom = Minimap.GetZoom and Minimap:GetZoom() or 0
  local t = Get(_G.IsIndoors) and INDOOR or OUTDOOR
  return t[zoom] or 233.3
end

local function Rotating() return Get(_G.GetCVar, "rotateMinimap") == "1" end

local pin

local function Build()
  local p = CreateFrame("Button", nil, Minimap)
  p:SetSize(18, 18)
  p:SetFrameLevel(Minimap:GetFrameLevel() + 8)
  p.arrow = p:CreateTexture(nil, "OVERLAY")
  p.arrow:SetAllPoints()
  ns.Quests.SetArrowTexture(p.arrow)
  p.dot = p:CreateTexture(nil, "OVERLAY")
  p.dot:SetSize(10, 10)
  p.dot:SetPoint("CENTER")
  p.dot:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
  p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.label:SetPoint("TOP", p, "BOTTOM", 0, 2)
  local font, size = p.label:GetFont()
  if font then p.label:SetFont(font, math.max(8, (size or 10) - 2), "OUTLINE") end
  p:SetScript("OnEnter", function(self)
    local e = self.questID and ns.Quests.Find(self.questID)
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine((e.step and (e.step .. ". ") or "") .. e.title, 1, 0.82, 0)
    for _, o in ipairs(e.objectives or {}) do GameTooltip:AddLine(o, 1, 1, 1) end
    GameTooltip:AddLine(ns.Quests.Describe(e), 0.9, 0.9, 0.9)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return p
end

function MP:Update()
  local Q = ns.Quests
  local e = Q and Q.hasPosition and ns.settings.mapPins.minimap and Q.Target()
  if not (e and e.dist and e.theta and Minimap and Minimap:IsVisible()) then
    if pin then pin:Hide() end
    return
  end
  pin = pin or Build()
  local half = Minimap:GetWidth() / 2
  local angle = (Rotating() and e.rel) or e.theta   -- counter-clockwise from "up"
  local d = e.dist / ViewRadius()
  local onRim = d > 0.9
  if onRim then d = 0.9 end
  pin:ClearAllPoints()
  pin:SetPoint("CENTER", Minimap, "CENTER", -math.sin(angle) * d * half, math.cos(angle) * d * half)
  pin.questID = e.questID
  local r, g, b = 1, 0.82, 0.1
  if e.complete then r, g, b = 0.3, 1, 0.3 elseif e.isAvailable then r, g, b = 1, 1, 0.3 end
  if onRim then
    pin.dot:Hide()
    pin.arrow:Show()
    pin.arrow:SetRotation(angle)
    pin.arrow:SetVertexColor(r, g, b)
  else
    pin.arrow:Hide()
    pin.dot:Show()
  end
  pin.label:SetText((e.step and (ns.C .. e.step .. "|r ") or "") .. Q.Yards(e.dist))
  pin:Show()
end

local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < 0.1 or not ns.ready then return end
  acc = 0
  ns.safecall(MP.Update, MP)
end)

function MP:OnLogin()
  ns:Command("minimap", "- target arrow on the minimap rim on/off", function()
    ns.settings.mapPins.minimap = not ns.settings.mapPins.minimap
    ns.Print("minimap target arrow " .. (ns.settings.mapPins.minimap and "shown." or "hidden."))
  end)
end
