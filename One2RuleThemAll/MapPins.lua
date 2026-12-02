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
local lines = {}

local ICON_OPEN = "Interface\\GossipFrame\\AvailableQuestIcon"   -- yellow "!"
local ICON_DONE = "Interface\\GossipFrame\\ActiveQuestIcon"      -- yellow "?"
local ICON_WAY = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1" -- star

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

local function HideLines(from)
  for i = from or 1, #lines do lines[i]:Hide() end
end

local function HideAll(from)
  for i = from or 1, #pins do pins[i]:Hide() end
  HideLines()
end

-- draw segment i from (ax,ay) to (bx,by) in normalized canvas coordinates
local function Segment(i, canvas, ax, ay, bx, by, thickness, r, g, b, a)
  if not canvas.CreateLine then return end
  local l = lines[i]
  if not l or l:GetParent() ~= canvas then
    l = canvas:CreateLine(nil, "OVERLAY")
    lines[i] = l
  end
  local cw, ch = canvas:GetSize()
  l:SetColorTexture(r, g, b, a)
  l:SetThickness(thickness)
  l:SetStartPoint("TOPLEFT", canvas, ax * cw, -ay * ch)
  l:SetEndPoint("TOPLEFT", canvas, bx * cw, -by * ch)
  l:Show()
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
        p.icon:SetTexture(e.isWaypoint and ICON_WAY or (e.complete and ICON_DONE or ICON_OPEN))
        if isTarget then p.glow:Show() else p.glow:Hide() end
        local dist = e.dist and Q.Yards(e.dist) or (e.fixedDist and ("~" .. Q.Yards(e.fixedDist))) or ""
        local step = e.step and (ns.C .. e.step .. ".|r ") or ""
        local text
        if extended or isTarget or e.isWaypoint then
          text = step .. ShortTitle(e.title) .. (dist ~= "" and ("\n|cffffffff" .. dist .. "|r") or "")
        else
          text = step .. "|cffffffff" .. dist .. "|r"
        end
        p.label:SetText(text)
        p:Show()
      end
    end
  end
  HideAll(used + 1)

  -- route line through every step, or a single line to the arrow's target
  local seg = 0
  local pm, px, py = Q.PlayerPos()
  local ax, ay
  if pm then ax, ay = Q.Project(pm, px, py, mapID) end
  local chain = {}
  if ns.settings.route.enabled and Q.route and #Q.route > 0 and not ns.settings.arrow.questID then
    chain = Q.route
  elseif target and target.map then
    chain = { target }
  end
  for i, e in ipairs(chain) do
    local bx, by = Q.Project(e.map, e.x, e.y, mapID)
    if ax and bx then
      seg = seg + 1
      local first = i == 1
      Segment(seg, canvas, ax, ay, bx, by, (first and 3 or 2) * scale, 1, 0.82, 0.1, first and 0.8 or 0.45)
    end
    ax, ay = bx, by
  end
  HideLines(seg + 1)

  -- coordinates
  M:UpdateCoords(W, mapID)
end

---------------------------------------------------------------------------
-- Coordinates on the world map (you + cursor)
---------------------------------------------------------------------------
function M:UpdateCoords(W, mapID)
  if not self.coords then
    local holder = W.ScrollContainer or W
    self.coords = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    self.coords:SetPoint("BOTTOM", holder, "BOTTOM", 0, 6)
    local font, size = self.coords:GetFont()
    if font then self.coords:SetFont(font, size or 12, "OUTLINE") end
  end
  if not ns.settings.coords.map then self.coords:Hide() return end
  local parts = {}
  local pm, px, py = ns.Quests.PlayerPos()
  if pm then
    local x, y = ns.Quests.Project(pm, px, py, mapID)
    if x then parts[#parts + 1] = "You  |cffffffff" .. ns.Quests.CoordText(x, y) .. "|r" end
  end
  local sc = W.ScrollContainer
  if sc and sc.GetNormalizedCursorPosition and sc:IsMouseOver() then
    local cx, cy = Get(sc.GetNormalizedCursorPosition, sc)
    if cx and cx >= 0 and cx <= 1 and cy >= 0 and cy <= 1 then
      parts[#parts + 1] = "Cursor  |cffffffff" .. ns.Quests.CoordText(cx, cy) .. "|r"
    end
  end
  parts[#parts + 1] = "|cff9d9d9dCtrl+click: waypoint|r"
  self.coords:SetText(table.concat(parts, "     "))
  self.coords:Show()
end

---------------------------------------------------------------------------
-- Ctrl+click the map to drop a waypoint
---------------------------------------------------------------------------
function M:HookClicks()
  local W = _G.WorldMapFrame
  if self.hooked or not (W and W.AddCanvasClickHandler) then return end
  self.hooked = true
  W:AddCanvasClickHandler(function(_, button, cx, cy)
    if button ~= "LeftButton" or not IsControlKeyDown() then return false end
    local mapID = W.GetMapID and W:GetMapID()
    if not (mapID and cx and cy) then return false end
    ns.Quests.AddWaypoint(mapID, cx, cy)
    return true
  end, 100)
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
    if not M.hooked then ns.safecall(M.HookClicks, M) end
    ns.safecall(M.Update, M)
  elseif #pins > 0 and pins[1]:IsShown() then
    HideAll()
  end
end)

function M:OnLogin()
  ns.safecall(M.HookClicks, M)
  ns:Command("mappins", "- show/hide quest markers on the world map", function()
    local cfg = ns.settings.mapPins
    cfg.shown = not cfg.shown
    ns.Print("map quest markers " .. (cfg.shown and "shown." or "hidden."))
    if not cfg.shown then HideAll() end
  end)
end
