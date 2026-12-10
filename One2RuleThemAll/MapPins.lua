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
    local src = ns.Quests.SourceLabel(e)
    GameTooltip:AddLine(ns.Quests.Describe(e) .. (src and ("  (" .. src .. ")") or ""), 0.9, 0.9, 0.9)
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

  -- most important first: target, then route steps, then by distance;
  -- later markers that would overlap an earlier label only show their number
  local order = {}
  for _, e in ipairs(Q.list) do
    -- quests to pick up only get a label when they're part of the route
    if e.map and (not e.isAvailable or e.step) then order[#order + 1] = e end
  end
  local function prio(e)
    if target and e.questID == target.questID then return -1 end
    if e.step then return e.step end
    return 1000 + (e.dist or 1e7) / 1e4
  end
  table.sort(order, function(a, b) return prio(a) < prio(b) end)
  local placed = {}

  local used = 0
  for _, e in ipairs(order) do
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
        -- Blizzard and Questie draw the quest icons; we only add labels.
        -- Your own waypoints are the exception: nobody else shows them.
        if e.isWaypoint then p.icon:SetTexture(ICON_WAY); p.icon:Show() else p.icon:Hide() end
        if isTarget then p.glow:Show() else p.glow:Hide() end
        local dist = e.dist and Q.Yards(e.dist) or (e.fixedDist and ("~" .. Q.Yards(e.fixedDist))) or ""
        local step = e.step and (ns.C .. e.step .. ".|r ") or ""
        local text
        local sx, sy = x * cw * zoom, y * ch * zoom
        local crowded = false
        for _, q in ipairs(placed) do
          if math.abs(q[1] - sx) < 90 and math.abs(q[2] - sy) < 34 then crowded = true break end
        end
        if crowded and not isTarget then
          text = e.step and (ns.C .. e.step .. "|r") or ""
        elseif extended or isTarget or e.isWaypoint then
          placed[#placed + 1] = { sx, sy }
          text = step .. ShortTitle(e.title) .. (dist ~= "" and ("\n|cffffffff" .. dist .. "|r") or "")
        else
          placed[#placed + 1] = { sx, sy }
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

  M:UpdateAreas(canvas, mapID)
end

---------------------------------------------------------------------------
-- Objective areas of ALL quests at once (Blizzard only draws the one you
-- select). Uses the game's own quest-blob frame; if this client doesn't
-- support it, the feature quietly turns itself off.
---------------------------------------------------------------------------
local blob            -- nil = not tried yet, false = unsupported
local blobKey

function M:UpdateAreas(canvas, mapID)
  if not ns.settings.mapPins.areas then
    if blob then blob:Hide() end
    return
  end
  if blob == false then return end
  if not blob then
    local ok, f = pcall(CreateFrame, "QuestPOIFrame", nil, canvas)
    if not (ok and f and f.DrawBlob) then blob = false return end
    blob = f
    pcall(f.SetFillTexture, f, "Interface\\WorldMap\\UI-QuestBlob-Inside")
    pcall(f.SetBorderTexture, f, "Interface\\WorldMap\\UI-QuestBlob-Outside")
    pcall(f.SetFillAlpha, f, 90)
    pcall(f.SetBorderAlpha, f, 170)
    pcall(f.SetBorderScalar, f, 1.0)
  end
  if blob:GetParent() ~= canvas then blob:SetParent(canvas) end
  blob:ClearAllPoints()
  blob:SetAllPoints(canvas)
  blob:SetFrameLevel(canvas:GetFrameLevel() + 1)
  blob:Show()

  -- redraw only when the map or the quest log changed
  local key = mapID .. ":" .. tostring(ns.Quests.lastScan)
  if key == blobKey then return end
  blobKey = key
  if blob.SetMapID then pcall(blob.SetMapID, blob, mapID) end
  if blob.DrawNone then pcall(blob.DrawNone, blob) end
  for _, e in ipairs(ns.Quests.list) do
    if not e.isWaypoint and not e.isAvailable and e.questID > 0 and not e.complete then
      pcall(blob.DrawBlob, blob, e.questID, true)
    end
  end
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
