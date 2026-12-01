-- One2RuleThemAll - Junk
-- Sells every grey (Poor quality) item automatically when a merchant
-- window opens. Addons cannot detect being *near* a vendor, only talking
-- to one, so MERCHANT_SHOW is the trigger.
--
-- Items are sold one at a time with a short delay, because selling a whole
-- bag in one frame can make the server reject items as "busy".

local _, ns = ...
local Junk = ns:NewModule("Junk")
local Get = ns.Get

local SELL_INTERVAL = 0.15
local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0

local queue = {}
local merchantOpen = false
local sold, earned = 0, 0

local function SellPrice(itemID)
  local fn = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
  if not (fn and itemID) then return 0 end
  local ok, price = pcall(function() return select(11, fn(itemID)) end)
  if ok and type(price) == "number" and not ns.IsSecret(price) then return price end
  return 0
end

local function SlotInfo(bag, slot)
  local C = _G.C_Container
  if not (C and C.GetContainerItemInfo) then return nil end
  local info = Get(C.GetContainerItemInfo, bag, slot)
  if type(info) ~= "table" then return nil end
  return info
end

function Junk.Scan()
  wipe(queue)
  local C = _G.C_Container
  if not (C and C.GetContainerNumSlots) then return 0 end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local slots = Get(C.GetContainerNumSlots, bag) or 0
    for slot = 1, slots do
      local info = SlotInfo(bag, slot)
      if info and info.quality == POOR and not info.hasNoValue and not info.isLocked then
        queue[#queue + 1] = { bag = bag, slot = slot, id = info.itemID, count = info.stackCount or 1 }
      end
    end
  end
  return #queue
end

local function Finish()
  if sold > 0 then
    local c = ns.char
    c.junkGold = (c.junkGold or 0) + earned
    c.junkSold = (c.junkSold or 0) + sold
    if ns.Session then ns.Session.junkGold = (ns.Session.junkGold or 0) + earned end
    ns.Print(string.format("sold %d junk item%s for %s.", sold, sold == 1 and "" or "s", ns.Money(earned)))
  end
  sold, earned = 0, 0
end

local worker = CreateFrame("Frame")
worker:Hide()
local acc = 0
worker:SetScript("OnUpdate", function(self, elapsed)
  acc = acc + elapsed
  if acc < SELL_INTERVAL then return end
  acc = 0
  if not merchantOpen or InCombatLockdown() then
    self:Hide(); wipe(queue); Finish()
    return
  end
  local item = table.remove(queue, 1)
  if not item then
    self:Hide(); Finish()
    return
  end
  -- make sure the slot still holds the same grey item before selling it
  local info = SlotInfo(item.bag, item.slot)
  if info and info.itemID == item.id and info.quality == POOR and not info.isLocked then
    local ok = pcall(C_Container.UseContainerItem, item.bag, item.slot)
    if ok then
      sold = sold + 1
      earned = earned + SellPrice(item.id) * (info.stackCount or item.count)
    end
  end
end)

ns:On("MERCHANT_SHOW", function()
  merchantOpen = true
  if not (ns.ready and ns.settings.junk.enabled) then return end
  if InCombatLockdown() then return end
  if not (_G.C_Container and C_Container.UseContainerItem) then return end
  if Junk.Scan() > 0 then
    sold, earned, acc = 0, 0, 0
    worker:Show()
  end
end)

ns:On("MERCHANT_CLOSED", function()
  merchantOpen = false
end)

function Junk:OnLogin()
  ns:Command("junk", "on|off - auto-sell grey items at merchants", function(arg)
    arg = arg:lower()
    local cfg = ns.settings.junk
    if arg == "on" then cfg.enabled = true
    elseif arg == "off" then cfg.enabled = false
    else cfg.enabled = not cfg.enabled end
    ns.Print("auto-sell junk " .. (cfg.enabled and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
end
