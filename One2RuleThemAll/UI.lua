-- One2RuleThemAll - UI
-- A compact draggable HUD and a tabbed main window.

local _, ns = ...
local UI = ns:NewModule("UI")
local Get = ns.Get

local BACKDROP_TEMPLATE = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
local WIDTH, HEIGHT = 620, 470
local CONTENT_W = WIDTH - 44

local function Skin(f, alpha)
  if not f.SetBackdrop then return end
  f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 14,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  f:SetBackdropColor(0.04, 0.04, 0.07, alpha or 0.9)
  f:SetBackdropBorderColor(0.9, 0.7, 0.15, 1)
end

local function SavePoint(f, store)
  local p, _, rp, x, y = f:GetPoint()
  store.point = { p, rp, x, y }
end

local function RestorePoint(f, store, default)
  f:ClearAllPoints()
  local pt = store.point
  if pt then f:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
  else f:SetPoint(unpack(default)) end
end

local function ColorTex(tex, r, g, b, a)
  if tex.SetColorTexture then tex:SetColorTexture(r, g, b, a) else tex:SetTexture(r, g, b, a) end
end

local function H(text) return "\n" .. ns.C .. text .. "|r\n" end
local GREY, WHITE, GREEN, RED = "|cff9d9d9d", "|cffffffff", "|cff40ff40", "|cffff4040"

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
function UI:CreateHUD()
  local cfg = ns.settings.hud
  local hud = CreateFrame("Button", "One2RuleThemAllHUD", UIParent, BACKDROP_TEMPLATE)
  hud:SetSize(260, 60)
  hud:SetFrameStrata("MEDIUM")
  hud:SetClampedToScreen(true)
  hud:SetMovable(true)
  hud:RegisterForDrag("LeftButton")
  hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  hud:SetScale(cfg.scale or 1)
  Skin(hud, 0.75)
  RestorePoint(hud, cfg, { "TOP", UIParent, "TOP", 0, -120 })

  hud.text = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hud.text:SetPoint("TOPLEFT", 9, -8)
  hud.text:SetWidth(242)
  hud.text:SetJustifyH("LEFT")
  if hud.text.SetSpacing then hud.text:SetSpacing(2) end

  hud.bar = CreateFrame("StatusBar", nil, hud)
  hud.bar:SetPoint("BOTTOMLEFT", 5, 5)
  hud.bar:SetPoint("BOTTOMRIGHT", -5, 5)
  hud.bar:SetHeight(3)
  hud.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  hud.bar:SetStatusBarColor(0.9, 0.7, 0.15)
  hud.bar:SetMinMaxValues(0, 100)

  hud:SetScript("OnDragStart", function(self) if not cfg.locked then self:StartMoving() end end)
  hud:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePoint(self, cfg) end)
  hud:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      cfg.locked = not cfg.locked
      ns.Print("HUD " .. (cfg.locked and "locked." or "unlocked: drag to move."))
    else
      UI:Toggle()
    end
  end)
  hud:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    GameTooltip:AddLine("One2RuleThemAll", 0.9, 0.7, 0.15)
    GameTooltip:AddLine("Left-click: open window", 1, 1, 1)
    GameTooltip:AddLine("Right-click: " .. (cfg.locked and "unlock" or "lock") .. " position", 1, 1, 1)
    GameTooltip:AddLine("Drag: move", 1, 1, 1)
    GameTooltip:Show()
  end)
  hud:SetScript("OnLeave", function() GameTooltip:Hide() end)

  self.hud = hud
  if not cfg.shown then hud:Hide() end
end

function UI:UpdateHUD()
  local hud = self.hud
  if not (hud and hud:IsShown()) then return end
  local st = ns.Session:GetStats()
  local lines = {}
  if st.maxLevel then
    lines[1] = string.format("%sLv %d|r  MAX   ilvl %s", ns.C, st.level, ns.char.ilvl or "?")
    hud.bar:SetValue(100)
  else
    local rested = st.rested > 0 and string.format("  |cff8080ffrested %.0f%%|r", st.rested / st.max * 100) or ""
    lines[1] = string.format("%sLv %d|r  %.1f%%%s", ns.C, st.level, st.pct, rested)
    lines[2] = string.format("XP/h %s%s|r   level in %s%s|r", WHITE, ns.Short(st.xpPerHour), WHITE, st.ttl and ns.Time(st.ttl) or "...")
    local cap = ns.Session:ToCapText(st)
    if cap then lines[#lines + 1] = "Lv " .. cap end
    if st.killsToLevel then
      lines[#lines + 1] = string.format("~%s%d|r kills to level  (%s xp/kill)", WHITE, st.killsToLevel, ns.Short(st.avgKillXP))
    end
    hud.bar:SetValue(st.pct)
  end
  lines[#lines + 1] = string.format("Gold/h %s   session %s", ns.Money(st.moneyPerHour), ns.Time(st.elapsed))
  if ns.settings.coords.hud and ns.Quests then
    local c, zone = ns.Quests.PlayerCoords()
    if c then lines[#lines + 1] = GREY .. (zone or "") .. "  " .. c .. "|r" end
  end
  if st.inCombat then
    lines[#lines + 1] = RED .. "In combat|r"
  elseif st.lastFight and st.lastFight.dps then
    lines[#lines + 1] = string.format("Last fight %s DPS  (best %s)", ns.Commas(st.lastFight.dps), ns.Commas(ns.char.bestDPS or 0))
  end
  hud.text:SetText(table.concat(lines, "\n"))
  hud:SetHeight(hud.text:GetStringHeight() + 22)
end

---------------------------------------------------------------------------
-- Main window
---------------------------------------------------------------------------
local TABS = {
  { key = "overview", label = "Overview" },
  { key = "plan", label = "Plan" },
  { key = "chars", label = "Chars" },
  { key = "gear", label = "Gear" },
  { key = "quests", label = "Quests" },
  { key = "bank", label = "Bank" },
  { key = "goals", label = "Goals" },
  { key = "deaths", label = "Deaths" },
  { key = "timeline", label = "Timeline" },
  { key = "options", label = "Options" },
}

function UI:CreateWindow()
  local cfg = ns.settings.window
  local win = CreateFrame("Frame", "One2RuleThemAllFrame", UIParent, BACKDROP_TEMPLATE)
  win:SetSize(WIDTH, HEIGHT)
  win:SetFrameStrata("DIALOG")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePoint(self, cfg) end)
  Skin(win, 1)
  -- solid backing so chat and world text never shine through
  local bg = win:CreateTexture(nil, "BACKGROUND", nil, -8)
  bg:SetPoint("TOPLEFT", 4, -4)
  bg:SetPoint("BOTTOMRIGHT", -4, 4)
  ColorTex(bg, 0.03, 0.03, 0.05, 0.97)
  RestorePoint(win, cfg, { "CENTER", UIParent, "CENTER", 0, 40 })
  win:Hide()
  tinsert(UISpecialFrames, "One2RuleThemAllFrame") -- Esc closes it

  local icon = win:CreateTexture(nil, "ARTWORK")
  icon:SetSize(26, 26)
  icon:SetPoint("TOPLEFT", 14, -12)
  icon:SetTexture("Interface\\Icons\\INV_Jewelry_Ring_03")

  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
  title:SetText(ns.C .. "One2RuleThemAll|r " .. GREY .. "v" .. ns.version .. "|r")

  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)

  local viewBtn = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
  viewBtn:SetSize(96, 20)
  viewBtn:SetPoint("TOPRIGHT", -38, -11)
  viewBtn:SetScript("OnClick", function()
    ns.settings.questView = ns.settings.questView == "extended" and "compact" or "extended"
    UI:ApplyView()
  end)
  win.viewBtn = viewBtn

  win.tabs = {}
  for i, def in ipairs(TABS) do
    local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    b:SetSize(57, 22)
    b:SetPoint("TOPLEFT", 14 + (i - 1) * 59, -46)
    b:SetText(def.label)
    local fs = b.GetFontString and b:GetFontString()
    if fs then fs:SetFontObject(GameFontNormalSmall) end
    b:SetScript("OnClick", function() UI:SelectTab(def.key) end)
    b.key = def.key
    win.tabs[i] = b
  end

  -- scrolling text area (all tabs except Goals)
  local scroll = CreateFrame("ScrollFrame", nil, win)
  scroll:SetPoint("TOPLEFT", 20, -78)
  scroll:SetPoint("BOTTOMRIGHT", -20, 16)
  local child = CreateFrame("Frame", nil, scroll)
  child:SetSize(CONTENT_W, 10)
  scroll:SetScrollChild(child)
  local text = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", 0, 0)
  text:SetWidth(CONTENT_W)
  text:SetJustifyH("LEFT")
  text:SetJustifyV("TOP")
  if text.SetSpacing then text:SetSpacing(3) end
  scroll:EnableMouseWheel(true)
  scroll:SetScript("OnMouseWheel", function(self, delta)
    local maxScroll = math.max(0, child:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.min(maxScroll, math.max(0, self:GetVerticalScroll() - delta * 40)))
  end)
  win.scroll, win.child, win.text = scroll, child, text

  self.win = win
  self:CreateGoalsPanel()
  self:CreateQuestsPanel()
  self:CreateOptionsPanel()
  self:ApplyView()
  win:SetScript("OnShow", function() UI:Refresh() end)
end

function UI:SetText(s)
  local w = self.win
  w.text:SetText(s)
  w.child:SetHeight(w.text:GetStringHeight() + 20)
end

---------------------------------------------------------------------------
-- Goals panel (interactive)
---------------------------------------------------------------------------
local GOAL_ROWS = 13

function UI:CreateGoalsPanel()
  local win = self.win
  local p = CreateFrame("Frame", nil, win)
  p:SetPoint("TOPLEFT", 20, -78)
  p:SetPoint("BOTTOMRIGHT", -20, 16)
  p:Hide()

  local box = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
  box:SetSize(CONTENT_W - 110, 22)
  box:SetPoint("TOPLEFT", 6, -2)
  box:SetAutoFocus(false)
  box:SetMaxLetters(120)
  local add = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  add:SetSize(90, 22)
  add:SetPoint("LEFT", box, "RIGHT", 10, 0)
  add:SetText("Add goal")
  local function submit()
    if ns.Goals.Add(box:GetText()) then box:SetText("") end
    box:ClearFocus()
  end
  add:SetScript("OnClick", submit)
  box:SetScript("OnEnterPressed", submit)
  box:SetScript("OnEscapePressed", box.ClearFocus)

  local hint = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", 0, -30)
  hint:SetText("Left-click: done/undo   Right-click: delete   Goals with \"level 40\" or \"100g\" track themselves.")

  p.rows = {}
  for i = 1, GOAL_ROWS do
    local row = CreateFrame("Button", nil, p)
    row:SetSize(CONTENT_W, 24)
    row:SetPoint("TOPLEFT", 0, -48 - (i - 1) * 25)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    ColorTex(hl, 1, 1, 1, 0.08)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("LEFT", 6, 0)
    row.label:SetPoint("RIGHT", -110, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.prog = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.prog:SetPoint("RIGHT", -6, 0)
    row:SetScript("OnClick", function(self, button)
      local g = ns.Goals.List()[self.index]
      if not g then return end
      if button == "RightButton" then ns.Goals.Remove(self.index)
      else ns.Goals.SetDone(self.index, not g.done) end
    end)
    p.rows[i] = row
  end
  p.more = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.more:SetPoint("BOTTOMLEFT", 6, 0)
  self.goalsPanel = p
end

function UI:RenderGoals()
  local p = self.goalsPanel
  local list = ns.Goals.List()
  -- open goals first, then completed
  local order = {}
  for i, g in ipairs(list) do if not g.done then order[#order + 1] = i end end
  for i, g in ipairs(list) do if g.done then order[#order + 1] = i end end
  for r = 1, GOAL_ROWS do
    local row, idx = p.rows[r], order[r]
    local g = idx and list[idx]
    if g then
      row.index = idx
      row.label:SetText((g.done and GREEN .. "[x] " or WHITE .. "[  ] ") .. g.text .. "|r")
      local prog = ns.Goals.ProgressText(g)
      row.prog:SetText(g.done and (GREY .. date("%d %b", g.doneAt or time()) .. "|r") or prog)
      row:Show()
    else
      row:Hide()
    end
  end
  if #list == 0 then
    p.more:SetText("No goals yet. Ideas: \"Reach level 30\", \"Save 100g for my mount\", \"Finish Deadmines\".")
  elseif #list > GOAL_ROWS then
    p.more:SetText("+" .. (#list - GOAL_ROWS) .. " more: /o2r goal list")
  else
    p.more:SetText("")
  end
end

---------------------------------------------------------------------------
-- Quests panel: distance + direction, compact or extended rows
---------------------------------------------------------------------------
local QROWS = 16

local function LevelColor(level)
  local c = level and Get(_G.GetQuestDifficultyColor, level)
  if type(c) == "table" and c.r then
    return string.format("|cff%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255)
  end
  return WHITE
end

function UI:CreateQuestsPanel()
  local p = CreateFrame("Frame", nil, self.win)
  p:SetPoint("TOPLEFT", 20, -78)
  p:SetPoint("BOTTOMRIGHT", -20, 16)
  p:Hide()

  p.header = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.header:SetPoint("TOPLEFT", 2, -4)
  p.header:SetWidth(CONTENT_W - 140)
  p.header:SetJustifyH("LEFT")

  p.mode = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
  p.mode:SetSize(126, 20)
  p.mode:SetPoint("TOPRIGHT", 0, 0)
  p.mode:SetScript("OnClick", function()
    p.showAvail = not p.showAvail
    p.offset = 0
    UI:RenderQuests()
  end)

  p.rows = {}
  for i = 1, QROWS do
    local row = CreateFrame("Button", nil, p)
    row:SetWidth(CONTENT_W)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    ColorTex(hl, 1, 1, 1, 0.08)
    row.sel = row:CreateTexture(nil, "BACKGROUND")
    row.sel:SetAllPoints()
    ColorTex(row.sel, 0.9, 0.7, 0.15, 0.12)

    row.arrow = row:CreateTexture(nil, "ARTWORK")
    row.arrow:SetSize(16, 16)
    ns.Quests.SetArrowTexture(row.arrow)

    row.title = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.title:SetJustifyH("LEFT")
    row.title:SetWordWrap(false)
    row.dist = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.dist:SetJustifyH("RIGHT")
    row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.detail:SetJustifyH("LEFT")
    row.detail:SetWordWrap(false)

    row:SetScript("OnClick", function(self, button)
      if not self.questID then return end
      if button == "RightButton" and self.questID < 0 then
        ns.Quests.RemoveWaypoint(-self.questID)
      elseif button == "RightButton" or ns.settings.arrow.questID == self.questID then
        ns.Quests.SetTarget(nil)
      else
        ns.Quests.SetTarget(self.questID)
      end
    end)
    row:SetScript("OnEnter", function(self)
      local e = self.questID and ns.Quests.Find(self.questID)
      if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(e.title, 1, 0.82, 0)
      if e.zone then GameTooltip:AddLine(e.zone, 0.7, 0.7, 0.7) end
      for _, o in ipairs(e.objectives or {}) do GameTooltip:AddLine(o, 1, 1, 1) end
      if e.complete then GameTooltip:AddLine("Ready to turn in", 0.25, 1, 0.25) end
      GameTooltip:AddLine(" ")
      local src = ns.Quests.SourceLabel(e)
      GameTooltip:AddLine(ns.Quests.Describe(e) .. (src and ("  (" .. src .. ")") or ""), 0.9, 0.9, 0.9)
      GameTooltip:AddLine("Click: point the arrow here   Right-click: nearest", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.rows[i] = row
  end

  -- mouse wheel scrolls through every quest
  p.offset = 0
  p:EnableMouseWheel(true)
  p:SetScript("OnMouseWheel", function(_, delta)
    local maxOff = math.max(0, (p.itemCount or 0) - UI.questRowsVisible)
    p.offset = math.min(maxOff, math.max(0, p.offset - delta * 3))
    UI:RenderQuests()
  end)

  p.footer = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  p.footer:SetPoint("BOTTOMLEFT", 2, 0)
  p.footer:SetWidth(CONTENT_W)
  p.footer:SetJustifyH("LEFT")
  self.questsPanel = p
  self:LayoutQuestRows()
end

-- One line per quest, grouped under a zone heading:
--   Redridge Mountains
--   > 1. [17] Show of Force   0/5 Spiked Collar          76 yd left (NW)
function UI:LayoutQuestRows()
  local p = self.questsPanel
  local h = 18
  self.questRowsVisible = QROWS
  p.mode:Show()
  for i, row in ipairs(p.rows) do
    row:SetHeight(h)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", 0, -24 - (i - 1) * (h + 2))
    row.arrow:ClearAllPoints()
    row.arrow:SetPoint("LEFT", 14, 0)
    row.title:ClearAllPoints()
    row.title:SetPoint("LEFT", 34, 0)
    row.dist:ClearAllPoints()
    row.dist:SetPoint("RIGHT", -4, 0)
    row.dist:SetWidth(150)
    row.detail:ClearAllPoints()
    row.detail:SetPoint("LEFT", row.title, "RIGHT", 8, 0)
    row.detail:SetPoint("RIGHT", row.dist, "LEFT", -6, 0)
    row.detail:Show()
    if i > self.questRowsVisible then row:Hide() end
  end
end

local function ShortObjectives(e)
  if e.complete or not e.objectives then return "" end
  local open = {}
  for _, o in ipairs(e.objectives) do
    -- hide objectives that are already done ("5/5 Crisp Spider Meat")
    local have, need = o:match("(%d+)%s*/%s*(%d+)")
    if not (have and tonumber(have) >= tonumber(need)) then open[#open + 1] = o end
  end
  return table.concat(open, ", ")
end

function UI:RenderQuests()
  local p, Q = self.questsPanel, ns.Quests
  -- two views: your quests, or quests you could pick up (from Questie)
  local list, availCount = {}, 0
  for _, e in ipairs(Q.DisplayList()) do
    if e.isAvailable then availCount = availCount + 1 end
    if (e.isAvailable and true or false) == (p.showAvail and true or false) then list[#list + 1] = e end
  end
  local QB = ns.QuestieBridge
  p.mode:SetText(p.showAvail and "My quests" or ("To pick up (" .. availCount .. ")"))
  if not (QB and QB.ready) and not p.showAvail then p.mode:SetText("To pick up") end
  local target = ns.settings.arrow.questID

  -- group by zone; zones ordered by their nearest quest, quests keep the
  -- nearest-first (or route) order inside a zone
  local zones, byZone = {}, {}
  for _, e in ipairs(list) do
    local z = e.isWaypoint and "Waypoints" or e.zone or e.mapName or "Other"
    if not byZone[z] then byZone[z] = {}; zones[#zones + 1] = z end
    table.insert(byZone[z], e)
  end
  local items = {}
  for _, z in ipairs(zones) do
    if #zones > 1 or z ~= (Get(GetRealZoneText) or "") then items[#items + 1] = { zone = z, n = #byZone[z] } end
    for _, e in ipairs(byZone[z]) do items[#items + 1] = e end
  end
  p.itemCount = #items
  p.offset = math.min(p.offset or 0, math.max(0, #items - self.questRowsVisible))

  if #list == 0 and p.showAvail then
    p.header:SetText((QB and QB.ready) and "No quests to pick up at your level nearby."
      or "Install Questie (with QuestieDB) to see quests you haven't started.")
  elseif #list == 0 then
    p.header:SetText("Your quest log is empty.")
  elseif not Q.hasPosition then
    p.header:SetText("Your position isn't available here.")
  else
    p.header:SetText(#list .. (p.showAvail and " to pick up" or " quests"))
  end

  for i, row in ipairs(p.rows) do
    local e = i <= self.questRowsVisible and items[i + p.offset]
    row.sel:Hide()
    if e and e.zone and e.n then
      row.questID = nil
      row.arrow:Hide()
      row.title:SetText(ns.C .. e.zone .. "|r" .. GREY .. "  " .. e.n .. "|r")
      row.title:SetPoint("LEFT", 4, 0)
      row.title:SetWidth(CONTENT_W - 20)
      row.detail:SetText("")
      row.dist:SetText("")
      row:Show()
    elseif e then
      row.questID = e.questID
      row.title:SetPoint("LEFT", 34, 0)
      local lvl = e.level and e.level > 0 and (LevelColor(e.level) .. "[" .. e.level .. "]|r ") or ""
      local mark = e.step and (ns.C .. e.step .. ".|r ") or ""
      if e.isWaypoint then lvl = "" end
      if e.isAvailable then lvl = "|cffffff40!|r " .. lvl end
      local done = e.complete and " |cff40ff40turn in|r" or ""
      row.title:SetText(mark .. lvl .. e.title .. done)
      row.title:SetWidth(math.min(row.title:GetStringWidth() + 2, CONTENT_W - 200))
      row.detail:SetText(e.isAvailable and ("from " .. (e.giver or "?")) or ShortObjectives(e))
      row.dist:SetText(Q.Describe(e))
      if e.dist then
        row.arrow:Show()
        row.arrow:SetRotation(e.rel or e.theta)
        if e.complete then row.arrow:SetVertexColor(0.3, 1, 0.3) else row.arrow:SetVertexColor(1, 0.82, 0.1) end
      else
        row.arrow:Hide()
      end
      if target == e.questID then row.sel:Show() end
      row:Show()
    else
      row.questID = nil
      row:Hide()
    end
  end

  local unknown = 0
  for _, e in ipairs(list) do if not e.dist and not e.fixedDist then unknown = unknown + 1 end end
  local foot = {}
  if #items > self.questRowsVisible then
    foot[#foot + 1] = string.format("%d-%d of %d, mouse wheel scrolls.", p.offset + 1,
      math.min(#items, p.offset + self.questRowsVisible), #items)
  end
  local routeOn = ns.settings.route.enabled and Q.route and #Q.route > 1
  foot[#foot + 1] = (routeOn and "Numbers = route. " or "") .. "Click: arrow. Hover: details."
  if unknown > 0 then foot[#foot + 1] = unknown .. " without location yet." end
  p.footer:SetText(table.concat(foot, "  "))
end

function UI:RenderQuestsIfShown()
  if self.win and self.win:IsShown() and ns.settings.tab == "quests" then self:RenderQuests() end
end

---------------------------------------------------------------------------
-- Options panel: one checkbox per feature
---------------------------------------------------------------------------
local function Opt(label, tip, get, set) return { label = label, tip = tip, get = get, set = set } end
local function Flag(tbl, key) -- getter/setter pair for ns.settings.<tbl>.<key>
  return function() return ns.settings[tbl][key] and true or false end,
         function(v) ns.settings[tbl][key] = v end
end

local OPTIONS = {
  { title = "Automation & general", items = {
    Opt("Auto-sell junk", "Sell grey items when you open a merchant.", Flag("junk", "enabled")),
    Opt("Auto-repair", "Repair all gear at merchants that can repair.", Flag("auto", "repair")),
    Opt("Auto accept & turn in quests", "Only quests without a reward choice are turned in automatically.", Flag("auto", "quests")),
    Opt("Step aside for RestedXP / Guidelime", "If a route guide is loaded, let it handle quests.", Flag("auto", "yieldToGuides")),
    Opt("Skip single-option gossip", "Pick the only dialogue option of NPCs without quests.", Flag("auto", "gossip")),
    Opt("Train-all button at trainers", "Adds a button with count and total cost.", Flag("trainer", "button")),
    Opt("Trainer reminder at even levels", "Chat reminder when new ranks are usually available.", Flag("trainer", "remind")),
    Opt("Eat & drink button after combat", "After each fight, one click or one key (/o2r eatkey F) eats and drinks your best food and water.",
      function() return ns.settings.consume.enabled end,
      function(v) ns.settings.consume.enabled = v; if not v and ns.Consume then ns.Consume:Hide() end end),
    Opt("Show HUD", "The small stats box.",
      function() return ns.settings.hud.shown end,
      function(v) ns.settings.hud.shown = v; UI.hud:SetShown(v); UI:UpdateHUD() end),
    Opt("Coordinates on HUD", "Zone and coordinates line on the HUD.", Flag("coords", "hud")),
    Opt("Extended view", "Full-size window with all details. Off = compact window, quest list, arrow and map labels.",
      function() return ns.settings.questView == "extended" end,
      function(v) ns.settings.questView = v and "extended" or "compact"; UI:ApplyView() end),
    Opt("Danger guard", "Warn when targeting dangerous enemies.", Flag("guard", "enabled")),
    Opt("Danger guard sound", "Play a sound for serious warnings.", Flag("guard", "sound")),
  } },
  { title = "Navigation & maps", items = {
    Opt("Quest arrow", "Floating arrow to your target or next route step.", Flag("arrow", "shown")),
    Opt("Range indicator", "Target an enemy out of your spell's range: a red glow with \"TOO FAR\" on its name plate (or below screen center; /o2r rangepos). In range: a short green flash.", Flag("range", "enabled")),
    Opt("Range sound", "A click when you step into range.", Flag("range", "sound")),
    Opt("Hold-to-cast", "WoW's own setting: hold a spell key on your action bar and it keeps casting. The legal way to auto-attack as a caster.",
      function() return ns.Casting and ns.Casting.HoldToCast() end,
      function(v) if ns.Casting then ns.Casting.SetHoldToCast(v) end end),
    Opt("Quest callouts", "On-screen: \"Nearest quest: X, 140 yd ahead-left\" when it changes, and \"You're near: Y\" within 60 yd.", Flag("callouts", "enabled")),
    Opt("All quests under the arrow", "Every quest with a mini arrow and its distance, nearest first. Click one to target it.", Flag("arrow", "list")),
    Opt("Proximity sonar", "Motion-tracker style ping while you move: faster the closer you get, a ding on arrival. Silent in combat.", Flag("sonar", "enabled")),
    Opt("Route mode", "Number quests into the shortest route; the arrow follows it.",
      function() return ns.settings.route.enabled end,
      function(v) ns.settings.route.enabled = v; ns.Quests.routeStale = true end),
    Opt("Objectives under each quest", "Second line per quest in the arrow list: every objective with progress (3/8 ...).", Flag("arrow", "objectives")),
    Opt("Quest areas on world map", "Draw the objective areas of ALL quests at once, not only the one you click.", Flag("mapPins", "areas")),
    Opt("Target arrow on minimap", "One arrow on the rim of Blizzard's minimap toward your target / next route step, with distance.", Flag("mapPins", "minimap")),
    Opt("Route & distances on world map", "Route line plus number and distance labels next to the map's own quest markers.", Flag("mapPins", "shown")),
    Opt("Questie: quests to pick up", "With Questie installed: quests you can start now join the list, route and callouts.", Flag("questie", "available")),
    Opt("Questie: pick-ups in route", "Include quest givers in the shortest route.", Flag("questie", "availableInRoute")),
  } },
}

function UI:CreateOptionsPanel()
  local p = CreateFrame("Frame", nil, self.win)
  p:SetPoint("TOPLEFT", 20, -78)
  p:SetPoint("BOTTOMRIGHT", -20, 16)
  p:Hide()
  p.boxes = {}
  for col, group in ipairs(OPTIONS) do
    local x = (col - 1) * (CONTENT_W / 2)
    local head = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", x, -2)
    head:SetText(group.title)
    for i, opt in ipairs(group.items) do
      local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
      cb:SetSize(24, 24)
      cb:SetPoint("TOPLEFT", x, -18 - (i - 1) * 23)
      local label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
      label:SetText(opt.label)
      cb.opt = opt
      cb:SetScript("OnClick", function(self)
        opt.set(self:GetChecked() and true or false)
        UI:UpdateHUD()
      end)
      cb:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(opt.label, 0.9, 0.7, 0.15)
        GameTooltip:AddLine(opt.tip, 1, 1, 1, true)
        GameTooltip:Show()
      end)
      cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
      p.boxes[#p.boxes + 1] = cb
    end
  end
  local foot = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  foot:SetPoint("BOTTOMLEFT", 0, 0)
  foot:SetWidth(CONTENT_W)
  foot:SetJustifyH("LEFT")
  foot:SetText("Hold SHIFT while talking to an NPC to pause automation.   /way 45.2 60.1 Name or Ctrl+click the map for waypoints.")
  self.optionsPanel = p
end

function UI:RenderOptions()
  for _, cb in ipairs(self.optionsPanel.boxes) do cb:SetChecked(cb.opt.get()) end
end

---------------------------------------------------------------------------
-- Text tabs
---------------------------------------------------------------------------
-- Compact overview: the essentials, no blank lines.
local function OverviewCompact(st, c)
  local out = {}
  local add = function(s) out[#out + 1] = s end
  local head = string.format("%s%s|r  %sLv %d|r", ns.ClassColor(c.classFile), c.name, WHITE, st.level)
  if not st.maxLevel then
    head = head .. string.format("  %.1f%%", st.pct)
    if st.rested > 0 then head = head .. string.format("  |cff8080ffrested %.0f%%|r", st.rested / st.max * 100) end
  end
  add(head .. "   " .. ns.Money(c.money or 0))
  if not st.maxLevel then
    add(string.format("XP/h %s%s|r   level in %s%s|r   kills %d%s   quests %d", WHITE, ns.Short(st.xpPerHour),
      WHITE, st.ttl and ns.Time(st.ttl) or "...", st.kills,
      st.killsToLevel and (GREY .. " (~" .. st.killsToLevel .. " to go)|r") or "", st.quests))
    local cap = ns.Session:ToCapText(st)
    if cap then add("Level " .. cap) end
  end
  add(string.format("Session %s   gold/h %s   deaths %s%d|r", ns.Time(st.elapsed), ns.Money(st.moneyPerHour),
    st.deaths > 0 and RED or WHITE, st.deaths))
  local tips = ns.Coach.Tips(st)
  add("")
  for i = 1, math.min(3, #tips) do add(tips[i]) end
  for _, g in ipairs(c.goals) do
    if not g.done then
      local prog = ns.Goals.ProgressText(g)
      add("")
      add(ns.C .. "Next goal:|r " .. g.text .. (prog ~= "" and (GREY .. "  " .. prog .. "|r") or ""))
      break
    end
  end
  return table.concat(out, "\n")
end

local function Overview()
  local st, c, out = ns.Session:GetStats(), ns.char, {}
  if ns.settings.questView ~= "extended" then return OverviewCompact(st, c) end
  local add = function(s) out[#out + 1] = s end

  add(string.format("%s%s|r  %sLevel %d %s %s|r", ns.ClassColor(c.classFile), c.name, WHITE, st.level, c.race or "", c.class or ""))
  if st.maxLevel then
    add("Max level reached.   Item level " .. (c.ilvl or "?"))
  else
    add(string.format("XP %s / %s  (%.1f%%)   %s to go   rested %s", ns.Commas(st.cur), ns.Commas(st.max), st.pct,
      ns.Commas(st.remaining), ns.Short(st.rested)))
    local cap = ns.Session:ToCapText(st, true)
    if cap then add("Level " .. cap) end
  end
  add("Played " .. ns.Time(ns.GetPlayed()) .. "   Gold " .. ns.Money(c.money or 0))

  add(H("This session  (" .. ns.Time(st.elapsed) .. ")"))
  if not st.maxLevel then
    add(string.format("XP gained %s%s|r   XP/hour %s%s|r   level in %s%s|r", WHITE, ns.Commas(st.xp), WHITE, ns.Short(st.xpPerHour),
      WHITE, st.ttl and ns.Time(st.ttl) or "(need a minute of data)"))
    local total = st.mobXP + st.questXP
    if total > 0 then
      add(string.format("XP from mobs %d%%  |  quests %d%%", math.floor(st.mobXP / st.xp * 100 + 0.5),
        math.floor(st.questXP / st.xp * 100 + 0.5)))
    end
    if st.killsToLevel then
      add(string.format("Kills %d  (avg %s XP)  ->  ~%d kills to level", st.kills, ns.Commas(st.avgKillXP), st.killsToLevel))
    else
      add("Kills " .. st.kills)
    end
  end
  add(string.format("Quests %d   Levels %d   Deaths %s%d|r", st.quests, st.levels, st.deaths > 0 and RED or WHITE, st.deaths))
  add("Gold " .. ns.Money(st.money) .. "   per hour " .. ns.Money(st.moneyPerHour) ..
    ((ns.Session.junkGold or 0) > 0 and ("   junk sold " .. ns.Money(ns.Session.junkGold)) or ""))
  if st.lastFight and st.lastFight.dps then
    add(string.format("Last fight %s DPS over %s   personal best %s", ns.Commas(st.lastFight.dps), ns.Time(st.lastFight.duration), ns.Commas(c.bestDPS or 0)))
  end

  add(H("Coach"))
  for _, tip in ipairs(ns.Coach.Tips(st)) do add(tip) end

  local open = {}
  for _, g in ipairs(c.goals) do if not g.done then open[#open + 1] = g end end
  if #open > 0 then
    add(H("Next goals"))
    for i = 1, math.min(3, #open) do
      local prog = ns.Goals.ProgressText(open[i])
      add("- " .. open[i].text .. (prog ~= "" and (GREY .. "  " .. prog .. "|r") or ""))
    end
  end

  add(H("Lifetime"))
  add(string.format("XP earned %s   kills %s   quests %s   deaths %d", ns.Commas(c.xpEarned or 0), ns.Commas(c.kills or 0),
    ns.Commas(c.quests or 0), c.totalDeaths or 0))
  if (c.junkSold or 0) > 0 then
    add(string.format("Junk auto-sold: %s items for %s", ns.Commas(c.junkSold), ns.Money(c.junkGold or 0)))
  end
  return table.concat(out, "\n")
end

local function Characters()
  local list, totalGold, totalPlayed = {}, 0, 0
  for _, ch in pairs(ns.db.chars) do
    list[#list + 1] = ch
    totalGold = totalGold + (ch.money or 0)
    totalPlayed = totalPlayed + (ch.played or 0)
  end
  table.sort(list, function(a, b)
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) > (b.level or 0) end
    return (a.name or "") < (b.name or "")
  end)
  local out = {}
  out[#out + 1] = string.format("%d characters   total gold %s   total played %s", #list, ns.Money(totalGold), ns.Time(totalPlayed))
  for _, ch in ipairs(list) do
    local me = ch == ns.char and (ns.C .. "  < you|r") or ""
    out[#out + 1] = ""
    out[#out + 1] = string.format("%s%s|r  %sLevel %d %s %s|r%s", ns.ClassColor(ch.classFile), ch.name or "?", WHITE,
      ch.level or 0, ch.race or "", ch.class or "", me)
    out[#out + 1] = string.format("%s   played %s  |  gold %s  |  ilvl %s  |  deaths %d  |  best DPS %s|r", GREY,
      ns.Time(ch == ns.char and ns.GetPlayed() or ch.played), ns.Money(ch.money or 0), ch.ilvl or "?", ch.totalDeaths or 0,
      ns.Commas(ch.bestDPS or 0))
    out[#out + 1] = string.format("%s   %s  |  seen %s|r", GREY, ch.zone or "?", ch == ns.char and "now" or ns.Ago(ch.lastSeen))
  end
  return table.concat(out, "\n")
end

local function Deaths()
  local c, out = ns.char, {}
  local deaths = c.deaths
  if #deaths == 0 then
    return GREEN .. "No deaths recorded on " .. c.name .. ". Keep it that way.|r\n\n" ..
      GREY .. "When you die, this tab shows what you were fighting, where, and a lesson to take from it.|r"
  end
  out[#out + 1] = ns.C .. "Top killers|r"
  for _, k in ipairs(ns.Guard.TopKillers(deaths, 5)) do
    out[#out + 1] = string.format("%s%dx|r  %s", RED, k.count, k.name)
  end
  local zones, zlist = {}, {}
  for _, d in ipairs(deaths) do zones[d.zone or "?"] = (zones[d.zone or "?"] or 0) + 1 end
  for z, n in pairs(zones) do zlist[#zlist + 1] = { z = z, n = n } end
  table.sort(zlist, function(a, b) return a.n > b.n end)
  out[#out + 1] = H("Deadliest zones")
  for i = 1, math.min(3, #zlist) do out[#out + 1] = string.format("%s%dx|r  %s", RED, zlist[i].n, zlist[i].z) end

  out[#out + 1] = H("Journal  (newest first)")
  for i = 1, math.min(30, #deaths) do
    local d = deaths[i]
    local where = d.zone .. ((d.subzone and d.subzone ~= "") and (", " .. d.subzone) or "")
    out[#out + 1] = string.format("%s%s|r  Lv %s  %s", GREY, date("%Y-%m-%d %H:%M", d.at), d.level or "?", where)
    local names = {}
    for j, s in ipairs(d.suspects or {}) do
      if j > 4 then break end
      local tag = s.level == -1 and "??" or (s.level or "?")
      local rank = (s.rank and s.rank ~= "normal" and s.rank ~= "minus" and s.rank ~= "trivial") and (" " .. s.rank) or ""
      names[#names + 1] = string.format("%s (%s%s)", s.name, tag, rank)
    end
    out[#out + 1] = "   Fighting: " .. (#names > 0 and table.concat(names, ", ") or "nothing targeted")
    out[#out + 1] = "   |cffffd200Lesson:|r " .. (d.lesson or "")
  end
  return table.concat(out, "\n")
end

local function Timeline()
  local c, out = ns.char, {}
  local levels = {}
  for lvl in pairs(c.levels) do levels[#levels + 1] = lvl end
  table.sort(levels, function(a, b) return a > b end)
  out[#out + 1] = GREY .. "Played time spent on each level, compared with the fastest any of your characters did it.|r\n"
  local cur = Get(UnitLevel, "player")
  for _, lvl in ipairs(levels) do
    local rec = c.levels[lvl]
    local took = rec.took
    local line
    if lvl == cur and rec.played and ns.GetPlayed() then
      line = string.format("%sLv %d|r  in progress: %s", ns.C, lvl, ns.Time(ns.GetPlayed() - rec.played))
    elseif took then
      local best, who = ns.BestLevelTime(lvl)
      local tag = ""
      if best then
        tag = (took <= best) and (GREEN .. "  record|r") or string.format("%s  (best %s by %s)|r", GREY, ns.Time(best), who)
      end
      line = string.format("%sLv %d|r  %s%s", ns.C, lvl, ns.Time(took), tag)
    else
      line = string.format("%sLv %d|r  %s(started before tracking)|r", ns.C, lvl, GREY)
    end
    out[#out + 1] = line .. GREY .. "   reached " .. date("%Y-%m-%d", rec.at or time()) .. "|r"
  end
  return table.concat(out, "\n")
end

local RENDER = { overview = Overview, chars = Characters, deaths = Deaths, timeline = Timeline }

---------------------------------------------------------------------------
-- Tab switching / refresh
---------------------------------------------------------------------------
function UI:SelectTab(key)
  ns.settings.tab = key
  for _, b in ipairs(self.win.tabs) do
    if b.key == key then b:LockHighlight() else b:UnlockHighlight() end
  end
  self:Refresh()
end

function UI:Refresh()
  local win = self.win
  if not (win and win:IsShown()) then return end
  local key = ns.settings.tab or "overview"
  self.goalsPanel:SetShown(key == "goals")
  self.questsPanel:SetShown(key == "quests")
  self.optionsPanel:SetShown(key == "options")
  win.scroll:SetShown(key ~= "goals" and key ~= "quests" and key ~= "options")
  if key == "goals" then
    self:RenderGoals()
  elseif key == "options" then
    self:RenderOptions()
  elseif key == "quests" then
    self:LayoutQuestRows()
    self:RenderQuests()
  else
    local render = RENDER[key] or (self.extraTabs and self.extraTabs[key]) or Overview
    self:SetText(render())
  end
end

function UI:Toggle()
  if not self.win then return end
  if self.win:IsShown() then self.win:Hide()
  else self.win:Show(); self:SelectTab(ns.settings.tab or "overview") end
end

-- Compact: smaller window and font, condensed overview. Extended: full detail.
function UI:ApplyView()
  local win = self.win
  if not win then return end
  local compact = ns.settings.questView ~= "extended"
  win:SetScale(compact and 0.82 or 1)
  win.text:SetFontObject(compact and GameFontHighlightSmall or GameFontHighlight)
  win.viewBtn:SetText(compact and "Extended" or "Compact")
  if self.questsPanel then self:LayoutQuestRows() end
  self:Refresh()
  if ns.Quests then ns.Quests:UpdateArrow() end
end

function UI:OnLogin()
  self:CreateHUD()
  self:CreateWindow()
  self.ticks = 0
  ns:Every(function()
    UI:UpdateHUD()
    UI.ticks = UI.ticks + 1
    -- live tabs refresh every few seconds while open
    if UI.win:IsShown() then
      local tab = ns.settings.tab
      -- Plan: distances to turn-ins change as you walk
      if (tab == "overview" and UI.ticks % 3 == 0) or (tab == "plan" and UI.ticks % 2 == 0) then UI:Refresh() end
    end
  end)
  UI:UpdateHUD()

  ns:Command("hud", "- show/hide the HUD", function()
    local cfg = ns.settings.hud
    cfg.shown = not cfg.shown
    if cfg.shown then UI.hud:Show(); UI:UpdateHUD() else UI.hud:Hide() end
  end)
  ns:Command("lock", "- lock/unlock the HUD position", function()
    ns.settings.hud.locked = not ns.settings.hud.locked
    ns.Print("HUD " .. (ns.settings.hud.locked and "locked." or "unlocked."))
  end)
  ns:Command("scale", "<0.5-2> - HUD size", function(arg)
    local s = tonumber(arg)
    if s and s >= 0.5 and s <= 2 then ns.settings.hud.scale = s; UI.hud:SetScale(s) end
  end)
end

ns:On("PLAYER_REGEN_DISABLED", function() if UI.hud then UI:UpdateHUD() end end)

---------------------------------------------------------------------------
-- Addon compartment (minimap addon menu)
---------------------------------------------------------------------------
function One2RuleThemAll_OnAddonCompartmentClick() if ns.ready then UI:Toggle() end end
function One2RuleThemAll_OnAddonCompartmentEnter(_, button)
  local owner = button or UIParent
  GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
  GameTooltip:AddLine("One2RuleThemAll", 0.9, 0.7, 0.15)
  GameTooltip:AddLine("Click to open", 1, 1, 1)
  GameTooltip:Show()
end
function One2RuleThemAll_OnAddonCompartmentLeave() GameTooltip:Hide() end
