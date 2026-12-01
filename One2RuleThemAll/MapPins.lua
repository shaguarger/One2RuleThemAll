-- One2RuleThemAll - MapPins
-- Quest markers on the world map, each labelled with name and live distance,
-- plus a line from you to the quest the arrow points at.
--
-- Pins are plain frames on the world map canvas, positioned by normalized
-- map coordinates of whatever map is displayed. They are scaled against the
-- canvas zoom so they stay the same size on screen.

local _, ns = ...
local M = ns:NewModule("MapPins")
local Get = ns.Get

local PIN_SIZE = 22
local pins = {}
local line

local ICON_OPEN = "Interface\\GossipFrame\\AvailableQuestIcon"   -- yellow "!"
local ICON_DONE = "Interface\\GossipFrame\\ActiveQuestIcon"      -- yellow "?"

local function Canvas()
  local W = _G.WorldMapFrame
  if not (W and W:IsShown()) then return end
  local canvas = (W.GetCanvas and W:GetCanvas()) or (W.ScrollContainer and W.ScrollContainer.Child)
  local mapID = W.GetMapID and W:GetMapID()
  if not (canvas and mapID) then return end
  return W, canvas, mapID
end

local function NewPin(canvas)
  local p = CreateFrame("Button", nil, canvas)
  p:SetSize(PIN_SIZE, PIN_SIZE)
  p:SetFrameLevel(math.min(9000, canvas:GetFrameLevel() + 600))
  p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetAllPoints()
  p.glow = p:CreateTexture(nil, "BACKGROUND")
  p.glow:SetPoint("CENTER")
  p.glow:SetSize(PIN_SIZE * 1.9, PIN_SIZE * 1.9)
  p.glow:SetTexture("Interface\\Cooldown\\star4")
  p.glow:SetBlendMode("ADD")
  p.glow:SetVertexColor(1, 0.8, 0.2, 0.8)
  p.label = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  p.label:SetPoint("TOP", p, "BOTTOM", 0, -1)
  p.label:SetJustifyH("CENTER")
  local font, size = p.label:GetFont()
  if font then p.label:SetFont(font, size or 10, "OUTLINE") end

  p:SetScript("OnClick", function(self, button)
    if button == "RightButton" or ns.settings.arrow.questID == self.questID then
      ns.Quests.SetTarget(nil)
    else
      ns.Quests.SetTarget(self.questID)
    end
  end)
  p:SetScript("OnEnter", function(self)
    local e = ns.Quests.Find(self.questID)
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(e.title, 1, 0.82, 0)
    for _, o in ipairs(e.objectives or {}) do GameTooltip:AddLine(o, 1, 1, 1) end
    if e.complete then GameTooltip:AddLine("Ready to turn in", 0.25, 1, 0.25) end
    GameTooltip:AddLine(ns.Quests.Describe(e) .. "  (" .. ns.Quests.SourceLabel(e) .. ")", 0.9, 0.9, 0.9)
    GameTooltip:AddLine("Click: point the arrow here", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  p:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return p
end

local function HideAll(from)
  for i = from or 1, #pins do pins[i]:Hide() end
  if line then line:Hide() end
end

local function ShortTitle(t)
  if #t > 26 then return t:sub(1, 24) .. "..." end
  return t
end

function M:Update()
  if not ns.settings.mapPins.shown then HideAll() return end
  local W, canvas, mapID = Canvas()
  if not W then return end
  local Q = ns.Quests
  local cw, ch = canvas:GetSize()
  if not (cw and ch and cw > 0) then return end
  local zoom = (W.GetCanvasScale and W:GetCanvasScale()) or 1
  if zoom <= 0 then zoom = 1 end
  local scale = 1 / zoom
  local target = Q.Target()
  local extended = ns.settings.questView == "extended"

  local used = 0
  for _, e in ipairs(Q.list) do
    if e.map then
      local x, y = Q.Project(e.map, e.x, e.y, mapID)
      if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        used = used + 1
        local p = pins[used] or NewPin(canvas)
        pins[used] = p
        if p:GetParent() ~= canvas then p:SetParent(canvas) end
        p.questID = e.questID
        local isTarget = target and target.questID == e.questID
        p:SetScale(scale * (isTarget and 1.25 or 1))
        p:ClearAllPoints()
        local s = p:GetScale()
        p:SetPoint("CENTER", canvas, "TOPLEFT", x * cw / s, -y * ch / s)
        p.icon:SetTexture(e.complete and ICON_DONE or ICON_OPEN)
        if isTarget then p.glow:Show() else p.glow:Hide() end
        local dist = e.dist and Q.Yards(e.dist) or (e.fixedDist and ("~" .. Q.Yards(e.fixedDist))) or ""
        local text
        if extended or isTarget then
          text = ShortTitle(e.title) .. (dist ~= "" and ("\n|cffffffff" .. dist .. "|r") or "")
        else
          text = "|cffffffff" .. dist .. "|r"
        end
        p.label:SetText(text)
        p:Show()
      end
    end
  end
  HideAll(used + 1)

  -- line from you to the arrow's quest
  if target and target.map then
    local pm, px, py = Q.PlayerPos()
    local ax, ay = pm and Q.Project(pm, px, py, mapID)
    local bx, by = Q.Project(target.map, target.x, target.y, mapID)
    if ax and bx and canvas.CreateLine then
      if not line or line:GetParent() ~= canvas then
        line = canvas:CreateLine(nil, "OVERLAY")
        line:SetColorTexture(1, 0.82, 0.1, 0.7)
      end
      line:SetThickness(3 * scale)
      line:SetStartPoint("TOPLEFT", canvas, ax * cw, -ay * ch)
      line:SetEndPoint("TOPLEFT", canvas, bx * cw, -by * ch)
      line:Show()
    end
  end
end

-- Refresh while the map is open (the quest module keeps positions current).
local driver = CreateFrame("Frame")
local acc = 0
driver:SetScript("OnUpdate", function(_, elapsed)
  acc = acc + elapsed
  if acc < 0.2 or not ns.ready then return end
  acc = 0
  local W = _G.WorldMapFrame
  if W and W:IsShown() then
    ns.safecall(M.Update, M)
  elseif #pins > 0 and pins[1]:IsShown() then
    HideAll()
  end
end)

function M:OnLogin()
  ns:Command("mappins", "- show/hide quest markers on the world map", function()
    local cfg = ns.settings.mapPins
    cfg.shown = not cfg.shown
    ns.Print("map quest markers " .. (cfg.shown and "shown." or "hidden."))
    if not cfg.shown then HideAll() end
  end)
end
