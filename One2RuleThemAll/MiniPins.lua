-- One2RuleThemAll - MiniPins
-- Every located quest on the minimap, with distance. Quests beyond the
-- minimap's range sit on its edge, pointing the way.
--
-- Position: the quest module gives each entry its bearing (theta, from
-- north) and distance in yards. Scaled by the minimap's view radius and,
-- if the minimap rotates, turned by the player's facing.

local _, ns = ...
local MP = ns:NewModule("MiniPins")
local Get = ns.Get

local PIN = 14
local pins = {}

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

local function Rotating()
  local v = Get(_G.GetCVar, "rotateMinimap")
  return v == "1"
end

local function NewPin()
  local p = CreateFrame("Button", nil, Minimap)
  p:SetSize(PIN, PIN)
  p:SetFrameLevel(Minimap:GetFrameLevel() + 6)
  p.icon = p:CreateTexture(nil, "OVERLAY")
  p.icon:SetAllPoints()
  p.edge = p:CreateTexture(nil, "OVERLAY")
  p.edge:SetAllPoints()
  ns.Quests.SetArrowTexture(p.edge)
  p.label = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.label:SetPoint("TOP", p, "BOTTOM", 0, 2)
  local font, size = p.label:GetFont()
  if font then p.label:SetFont(font, math.max(8, (size or 10) - 2), "OUTLINE") end
  p:SetScript("OnEnter", function(self)
    local e = self.questID and ns.Quests.Find(self.questID)
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(e.title, 1, 0.82, 0)
    for _, o in ipairs(e.objectives or {}) do GameTooltip:AddLine(o, 1, 1, 1) end
    GameTooltip:AddLine(ns.Quests.Describe(e), 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Click: point the arrow here", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  p:SetScript("OnClick", function(self) if self.questID then ns.Quests.SetTarget(self.questID) end end)
  return p
end

local ICON_OPEN = "Interface\\GossipFrame\\AvailableQuestIcon"
local ICON_DONE = "Interface\\GossipFrame\\ActiveQuestIcon"
local ICON_WAY = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"

function MP:Update()
  local Q = ns.Quests
  local used = 0
  if ns.settings.mapPins.minimap and Q and Q.hasPosition and Minimap and Minimap:IsVisible() then
    local radius = ViewRadius()
    local half = Minimap:GetWidth() / 2
    local rotate = Rotating()
    local target = Q.Target()
    for _, e in ipairs(Q.list) do
      if e.dist and e.theta then
        used = used + 1
        local p = pins[used] or NewPin()
        pins[used] = p
        -- angle on the minimap, counter-clockwise from "up"
        local angle = (rotate and e.rel) or e.theta
        local d = e.dist / radius
        local onEdge = d > 0.92
        if onEdge then d = 0.92 end
        p:ClearAllPoints()
        p:SetPoint("CENTER", Minimap, "CENTER", -math.sin(angle) * d * half, math.cos(angle) * d * half)
        p.questID = e.questID
        local isTarget = target and target.questID == e.questID
        if onEdge then
          -- beyond range: an arrow on the rim pointing outward
          p.icon:Hide()
          p.edge:Show()
          p.edge:SetRotation(angle)
          if e.complete then p.edge:SetVertexColor(0.3, 1, 0.3) else p.edge:SetVertexColor(1, 0.82, 0.1) end
          p:SetAlpha(isTarget and 1 or 0.65)
        else
          p.edge:Hide()
          p.icon:Show()
          p.icon:SetTexture(e.isWaypoint and ICON_WAY or (e.complete and ICON_DONE or ICON_OPEN))
          p:SetAlpha(1)
        end
        p:SetSize(isTarget and PIN + 4 or PIN, isTarget and PIN + 4 or PIN)
        -- distances only where they help: target, and quests in range
        if isTarget or not onEdge then
          p.label:SetText((e.step and (ns.C .. e.step .. "|r ") or "") .. Q.Yards(e.dist))
        else
          p.label:SetText(e.step and (ns.C .. e.step .. "|r") or "")
        end
        p:Show()
      end
    end
  end
  for i = used + 1, #pins do pins[i]:Hide() end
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
  ns:Command("minimap", "- quest markers on the minimap on/off", function()
    ns.settings.mapPins.minimap = not ns.settings.mapPins.minimap
    ns.Print("minimap quest markers " .. (ns.settings.mapPins.minimap and "shown." or "hidden."))
  end)
end
