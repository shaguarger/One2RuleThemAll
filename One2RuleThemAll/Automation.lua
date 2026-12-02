-- One2RuleThemAll - Automation
-- The quality-of-life automation players install Leatrix Plus for:
--   * auto-repair at merchants
--   * auto-accept quests, auto turn-in (only when there is no reward choice)
--   * skip gossip when an NPC has exactly one option and no quests
-- Hold SHIFT while talking to an NPC to pause all of it.

local _, ns = ...
local A = ns:NewModule("Automation")
local Get = ns.Get

local function cfg() return ns.settings.auto end

-- Route guides (RestedXP, Guidelime) automate quests themselves; two addons
-- answering the same quest window fight each other, so we step aside.
local GUIDES = { "RXPGuides", "Guidelime" }
function A.GuideLoaded()
  local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or _G.IsAddOnLoaded
  for _, name in ipairs(GUIDES) do
    if Get(isLoaded, name) then return name end
  end
end

local function Paused() return IsShiftKeyDown() end
local function QuestAutomation()
  if not (ns.ready and cfg().quests) or Paused() then return false end
  if cfg().yieldToGuides and A.GuideLoaded() then return false end
  return true
end

---------------------------------------------------------------------------
-- Repair
---------------------------------------------------------------------------
ns:On("MERCHANT_SHOW", function()
  if not (ns.ready and cfg().repair) or Paused() then return end
  if not Get(_G.CanMerchantRepair) then return end
  local cost, canRepair = Get(_G.GetRepairAllCost)
  if not (cost and cost > 0 and canRepair) then return end
  if (Get(GetMoney) or 0) < cost then
    ns.Print("|cffff4040can't afford repairs|r (" .. ns.Money(cost) .. ").")
    return
  end
  if pcall(RepairAllItems) then
    ns.char.repairGold = (ns.char.repairGold or 0) + cost
    ns.Print("repaired all gear for " .. ns.Money(cost) .. ".")
  end
end)

---------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------
ns:On("QUEST_DETAIL", function()
  if not QuestAutomation() then return end
  pcall(AcceptQuest)
end)

ns:On("QUEST_ACCEPT_CONFIRM", function()  -- escort quests started by others
  if not QuestAutomation() then return end
  pcall(_G.ConfirmAcceptQuest)
  if StaticPopup_Hide then pcall(StaticPopup_Hide, "QUEST_ACCEPT") end
end)

ns:On("QUEST_PROGRESS", function()
  if not QuestAutomation() then return end
  if Get(_G.IsQuestCompletable) then pcall(CompleteQuest) end
end)

ns:On("QUEST_COMPLETE", function()
  if not QuestAutomation() then return end
  local choices = Get(_G.GetNumQuestChoices) or 0
  if choices <= 1 then
    pcall(GetQuestReward, choices)
  else
    ns.Print("|cffffd200pick your reward|r: this quest has " .. choices .. " choices.")
  end
end)

-- Old-style quest greeting (NPC with several quests, no gossip).
ns:On("QUEST_GREETING", function()
  if not QuestAutomation() then return end
  for i = 1, (Get(_G.GetNumActiveQuests) or 0) do
    local _, complete = Get(_G.GetActiveTitle, i)
    if complete then pcall(SelectActiveQuest, i) return end
  end
  if (Get(_G.GetNumAvailableQuests) or 0) > 0 then pcall(SelectAvailableQuest, 1) end
end)

---------------------------------------------------------------------------
-- Gossip
---------------------------------------------------------------------------
ns:On("GOSSIP_SHOW", function()
  if not ns.ready or Paused() then return end
  local G = _G.C_GossipInfo
  if not G then return end

  if QuestAutomation() then
    for _, q in ipairs(Get(G.GetActiveQuests) or {}) do
      if type(q) == "table" and q.isComplete and q.questID then
        pcall(G.SelectActiveQuest, q.questID)
        return
      end
    end
    local available = Get(G.GetAvailableQuests) or {}
    if type(available[1]) == "table" and available[1].questID then
      pcall(G.SelectAvailableQuest, available[1].questID)
      return
    end
  end

  if cfg().gossip then
    local options = Get(G.GetOptions) or {}
    local active = Get(G.GetActiveQuests) or {}
    local avail = Get(G.GetAvailableQuests) or {}
    if #options == 1 and #active == 0 and #avail == 0 and type(options[1]) == "table" and options[1].gossipOptionID then
      pcall(G.SelectOption, options[1].gossipOptionID)
    end
  end
end)

function A:OnLogin()
  local guide = A.GuideLoaded()
  if guide and cfg().quests and cfg().yieldToGuides then
    ns.Print(guide .. " detected: it handles quest accept/turn-in, so ours stays off. Repair, junk and gossip still work.")
  end
end
