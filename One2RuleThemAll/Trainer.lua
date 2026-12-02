-- One2RuleThemAll - Trainer
-- What players install "What's Training?" for:
--   * a "Train all" button on any trainer, showing count and total cost
--   * a reminder at even levels, when new class ranks usually unlock
--   * a Coach tip if you have skipped your trainer for a while

local _, ns = ...
local T = ns:NewModule("Trainer")
local Get = ns.Get

local BUY_INTERVAL = 0.35
local open = false

local function IsClassTrainer() return not Get(_G.IsTradeskillTrainer) end

local function Available()
  local list, total = {}, 0
  for i = 1, (Get(_G.GetNumTrainerServices) or 0) do
    local name, _, kind = Get(_G.GetTrainerServiceInfo, i)
    if name and kind == "available" then
      local cost = Get(_G.GetTrainerServiceCost, i) or 0
      list[#list + 1] = { index = i, name = name, cost = cost }
      total = total + cost
    end
  end
  return list, total
end

---------------------------------------------------------------------------
-- Buying, one service at a time (the list shifts after each purchase)
---------------------------------------------------------------------------
local buyer = CreateFrame("Frame")
buyer:Hide()
local acc, bought, spent = 0, 0, 0
buyer:SetScript("OnUpdate", function(self, elapsed)
  acc = acc + elapsed
  if acc < BUY_INTERVAL then return end
  acc = 0
  local money = Get(GetMoney) or 0
  local nextOne
  if open then
    for _, s in ipairs((Available())) do
      if s.cost <= money then nextOne = s break end
    end
  end
  if not nextOne then
    self:Hide()
    if bought > 0 then
      ns.Print(string.format("trained %d skill%s for %s.", bought, bought == 1 and "" or "s", ns.Money(spent)))
      if IsClassTrainer() then ns.char.lastTrainLevel = Get(UnitLevel, "player") end
    end
    local left = open and #(Available()) or 0
    if left > 0 then ns.Print("|cffffd200" .. left .. " more need more gold.|r") end
    T:UpdateButton()
    return
  end
  if pcall(BuyTrainerService, nextOne.index) then
    bought, spent = bought + 1, spent + nextOne.cost
  else
    self:Hide()
  end
end)

function T:TrainAll()
  bought, spent, acc = 0, 0, BUY_INTERVAL
  buyer:Show()
end

---------------------------------------------------------------------------
-- Button on the trainer window
---------------------------------------------------------------------------
function T:UpdateButton()
  local frame = _G.ClassTrainerFrame
  if not (frame and ns.settings.trainer.button) then return end
  if not self.button then
    local b = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    b:SetSize(170, 22)
    b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -30, -32)
    b:SetScript("OnClick", function() T:TrainAll() end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine("One2RuleThemAll: Train all", 0.9, 0.7, 0.15)
      for _, s in ipairs(self.list or {}) do
        GameTooltip:AddDoubleLine(s.name, ns.Money(s.cost), 1, 1, 1, 1, 1, 1)
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.button = b
  end
  local list, total = Available()
  self.button.list = list
  if #list == 0 then
    self.button:SetText("Nothing to train")
    self.button:Disable()
  else
    self.button:SetText(string.format("Train all (%d) %s", #list, ns.Money(total)))
    self.button:Enable()
  end
  self.button:Show()
end

local function Defer(fn)
  if _G.C_Timer and C_Timer.After then C_Timer.After(0.1, fn) else ns:After(0, fn) end
end

ns:On("TRAINER_SHOW", function()
  open = true
  if not ns.ready then return end
  Defer(function()
    local list, total = Available()
    if IsClassTrainer() then
      if #list == 0 then ns.char.lastTrainLevel = Get(UnitLevel, "player") end
      ns.char.lastTrainCost = total
    end
    T:UpdateButton()
  end)
end)
ns:On("TRAINER_UPDATE", function() if open and T.button then Defer(function() T:UpdateButton() end) end end)
ns:On("TRAINER_CLOSED", function() open = false end)

ns:On("PLAYER_LEVEL_UP", function(_, level)
  level = tonumber(level)
  if not (ns.ready and level and ns.settings.trainer.remind) then return end
  if level % 2 == 0 and level >= 4 then
    ns:After(2, function()
      ns.Print("|cffffd200Level " .. level .. ":|r new class skill ranks are usually waiting at your trainer.")
    end)
  end
end)

-- Training before the addon was installed is unknown: start counting now.
function T:OnLogin()
  if not ns.char.lastTrainLevel then
    ns.char.lastTrainLevel = Get(UnitLevel, "player") or 1
  end
end

-- Used by the Coach.
function T.Overdue()
  local lvl = Get(UnitLevel, "player") or 1
  local last = ns.char.lastTrainLevel or lvl
  if lvl >= 4 and lvl - last >= 2 then return lvl - last end
end
