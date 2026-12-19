-- One2RuleThemAll - Bank
-- Remembers what's in your bank (and bags) for every character, so you can
-- look it up anywhere:
--   * Bank tab in the window: contents of each character's bank, grouped
--   * item tooltips: "Bank 12  Bags 3" plus your other characters
--   * /o2r bank <text>: search all characters
-- The bank can only be read while it's open, so each snapshot is from your
-- last visit (the tab shows when that was).

local _, ns = ...
local B = ns:NewModule("Bank")
local Get = ns.Get

local C, GREY, WHITE = "|cffe6b422", "|cff9d9d9d", "|cffffffff"

---------------------------------------------------------------------------
-- Which container indices are bank
---------------------------------------------------------------------------
local function BankBags()
  local seen, own, warband = {}, {}, {}
  local function add(list, v) if type(v) == "number" and not seen[v] then seen[v] = true; list[#list + 1] = v end end
  local E = _G.Enum and Enum.BagIndex
  add(own, E and E.Bank or -1)
  if E then
    add(own, E.Reagentbank)
    for k, v in pairs(E) do
      if type(k) == "string" then
        if k:find("AccountBank") then add(warband, v)
        elseif k:find("Bank") then add(own, v) end
      end
    end
  end
  local first = (NUM_BAG_SLOTS or 4) + 1
  if not (E and (E.BankBag_1 or E.CharacterBankTab_1)) then
    for i = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do add(own, i) end
  end
  return own, warband
end

local function Scan(bags)
  local CC = _G.C_Container
  if not CC then return nil end
  local snap = { items = {}, links = {}, slots = 0, used = 0, at = time() }
  for _, bag in ipairs(bags) do
    local n = Get(CC.GetContainerNumSlots, bag) or 0
    snap.slots = snap.slots + n
    for slot = 1, n do
      local ci = Get(CC.GetContainerItemInfo, bag, slot)
      if type(ci) == "table" and ci.itemID then
        local id = ci.itemID
        snap.items[id] = (snap.items[id] or 0) + (ci.stackCount or 1)
        if ci.hyperlink then snap.links[id] = ci.hyperlink end
        snap.used = snap.used + 1
      end
    end
  end
  return snap
end

local function CarriedBags()
  local t = {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do t[#t + 1] = bag end
  if _G.Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag then t[#t + 1] = Enum.BagIndex.ReagentBag end
  return t
end

---------------------------------------------------------------------------
-- Snapshots
---------------------------------------------------------------------------
B.open = false

function B:ScanBank()
  if not self.open or not ns.char then return end
  local own, warband = BankBags()
  local snap = Scan(own)
  -- an empty read right at opening usually means "not loaded yet"
  if snap and (snap.slots > 0) then ns.char.bank = snap end
  if #warband > 0 then
    local w = Scan(warband)
    if w and w.slots > 0 then ns.db.warbandBank = w end
  end
  if ns.UI and ns.UI.win and ns.UI.win:IsShown() and ns.settings.tab == "bank" then ns.UI:Refresh() end
end

function B:ScanCarried()
  if not ns.char or InCombatLockdown() then return end
  local snap = Scan(CarriedBags())
  if snap then ns.char.bags = snap end
end

local function Opened()
  B.open = true
  ns:After(0.3, function() B:ScanBank() end)
  ns:After(1.5, function() B:ScanBank() end)
end
local function Closed() B.open = false end

ns:On("BANKFRAME_OPENED", function() if ns.ready then Opened() end end)
ns:On("BANKFRAME_CLOSED", Closed)
local function IsBanker(kind)
  local T = _G.Enum and Enum.PlayerInteractionType
  return T and (kind == T.Banker or kind == T.AccountBanker or kind == T.CharacterBanker)
end
ns:On("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", function(_, kind) if ns.ready and IsBanker(kind) then Opened() end end)
ns:On("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", function(_, kind) if IsBanker(kind) then Closed() end end)

local pending = false
local function Changed()
  if not ns.ready or pending then return end
  pending = true
  ns:After(0.5, function()
    pending = false
    if B.open then B:ScanBank() end
    B:ScanCarried()
  end)
end
ns:On("PLAYERBANKSLOTS_CHANGED", Changed)
ns:On("PLAYERREAGENTBANKSLOTS_CHANGED", Changed)
ns:On("BAG_UPDATE_DELAYED", Changed)

---------------------------------------------------------------------------
-- Lookups
---------------------------------------------------------------------------
local function IDFromLink(link)
  local id = link and link:match("item:(%d+)")
  return id and tonumber(id)
end

-- { {name, bags, bank}, ... } current character first
function B.Where(itemID)
  local out = {}
  local me = ns.char and ns.char.name
  for name, ch in pairs(ns.db.chars or {}) do
    local bags = ch.bags and ch.bags.items[itemID] or 0
    local bank = ch.bank and ch.bank.items[itemID] or 0
    if bags + bank > 0 then
      out[#out + 1] = { name = name, class = ch.classFile, bags = bags, bank = bank, me = (name == me) }
    end
  end
  table.sort(out, function(a, b)
    if a.me ~= b.me then return a.me end
    return (a.bags + a.bank) > (b.bags + b.bank)
  end)
  local w = ns.db.warbandBank and ns.db.warbandBank.items[itemID]
  return out, w
end

local function AddTooltip(tt, link)
  if not ns.settings.bank.tooltips then return end
  local id = IDFromLink(link)
  if not id then return end
  local list, warband = B.Where(id)
  if #list == 0 and not warband then return end
  for i, r in ipairs(list) do
    if i > 6 then break end
    local parts = {}
    if r.bags > 0 then parts[#parts + 1] = "bags " .. r.bags end
    if r.bank > 0 then parts[#parts + 1] = "bank " .. r.bank end
    tt:AddDoubleLine(ns.ClassColor(r.class) .. (r.me and "You" or r.name) .. "|r", table.concat(parts, "  "), 1, 1, 1, 0.8, 0.8, 0.8)
  end
  if warband then tt:AddDoubleLine("Warband bank", tostring(warband), 1, 1, 1, 0.8, 0.8, 0.8) end
  tt:Show()
end

local function HookTooltips()
  local TDP = _G.TooltipDataProcessor
  if TDP and TDP.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TDP.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
      if tt ~= GameTooltip and tt ~= _G.ItemRefTooltip then return end
      local ok, _, link = pcall(tt.GetItem, tt)
      if ok and link and not ns.IsSecret(link) then ns.safecall(AddTooltip, tt, link) end
    end)
  elseif GameTooltip and GameTooltip.HookScript then
    pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetItem", function(tt)
      local ok, _, link = pcall(tt.GetItem, tt)
      if ok and link then ns.safecall(AddTooltip, tt, link) end
    end)
  end
end

---------------------------------------------------------------------------
-- Bank tab
---------------------------------------------------------------------------
local function Ago(t)
  if not t then return "never" end
  local d = time() - t
  if d < 120 then return "just now" end
  return ns.Time(d) .. " ago"
end

local function ItemLines(snap, out)
  local groups, order = {}, {}
  for id, count in pairs(snap.items) do
    local _, itemType, _, _, icon = Get(C_Item and C_Item.GetItemInfoInstant or _G.GetItemInfoInstant, id)
    local g = itemType or "Other"
    if not groups[g] then groups[g] = {}; order[#order + 1] = g end
    local link = snap.links[id] or ("item " .. id)
    local name = link:match("%[(.-)%]") or link
    table.insert(groups[g], { text = (icon and ("|T" .. icon .. ":14|t ") or "") .. link .. GREY .. "  x" .. count .. "|r", name = name })
  end
  table.sort(order)
  for _, g in ipairs(order) do
    table.sort(groups[g], function(a, b) return a.name < b.name end)
    out[#out + 1] = "   " .. C .. g .. "|r"
    for _, it in ipairs(groups[g]) do out[#out + 1] = "      " .. it.text end
  end
end

function B.Render()
  local out = {}
  local add = function(s) out[#out + 1] = s end
  local me = ns.char
  local names = {}
  for name, ch in pairs(ns.db.chars or {}) do if ch.bank and name ~= me.name then names[#names + 1] = name end end
  table.sort(names)
  table.insert(names, 1, me.name)

  for i, name in ipairs(names) do
    local ch = ns.db.chars[name]
    if i > 1 then add("") end
    local head = ns.ClassColor(ch.classFile) .. name .. "|r" .. WHITE .. "'s bank|r"
    if not ch.bank then
      add(head)
      add(GREY .. "   Not seen yet. Open your bank once and it's remembered from then on.|r")
    else
      add(string.format("%s   %s%d/%d slots used, seen %s|r", head, GREY, ch.bank.used, ch.bank.slots, Ago(ch.bank.at)))
      if B.open and name == me.name then add(GREY .. "   (live: bank is open)|r") end
      if ch.bank.used == 0 then add(GREY .. "   empty|r") else ItemLines(ch.bank, out) end
    end
  end
  if ns.db.warbandBank then
    add("")
    add(string.format("%sWarband bank|r   %s%d/%d slots used, seen %s|r", WHITE, GREY, ns.db.warbandBank.used,
      ns.db.warbandBank.slots, Ago(ns.db.warbandBank.at)))
    ItemLines(ns.db.warbandBank, out)
  end
  add("")
  add(GREY .. "Item tooltips show how many you have in bags and bank on every character. /o2r bank <name> searches.|r")
  return table.concat(out, "\n")
end

---------------------------------------------------------------------------
-- Search
---------------------------------------------------------------------------
function B.Search(text)
  text = (text or ""):lower()
  if text == "" then
    if ns.UI then ns.UI.win:Show(); ns.UI:SelectTab("bank") end
    return
  end
  local hits = 0
  local function look(owner, where, snap)
    if not snap then return end
    for id, count in pairs(snap.items) do
      local link = snap.links[id]
      local name = link and link:match("%[(.-)%]")
      if name and name:lower():find(text, 1, true) then
        hits = hits + 1
        if hits <= 20 then ns.Print(string.format("%s x%d  %s(%s, %s)|r", link, count, GREY, owner, where)) end
      end
    end
  end
  for name, ch in pairs(ns.db.chars or {}) do
    look(name, "bags", ch.bags)
    look(name, "bank", ch.bank)
  end
  look("account", "warband bank", ns.db.warbandBank)
  if hits == 0 then ns.Print("nothing matching \"" .. text .. "\" in any bags or bank I've seen.")
  elseif hits > 20 then ns.Print((hits - 20) .. " more; be more specific.") end
end

function B:OnLogin()
  HookTooltips()
  ns:After(3, function() B:ScanCarried() end)
  if ns.UI then
    ns.UI.extraTabs = ns.UI.extraTabs or {}
    ns.UI.extraTabs.bank = B.Render
  end
  ns:Command("bank", "[text] - bank view, or search bags/bank of all characters", function(arg) B.Search(arg) end)
  ns:Command("banktips", "- bag/bank counts on item tooltips on/off", function()
    ns.settings.bank.tooltips = not ns.settings.bank.tooltips
    ns.Print("bank counts on tooltips " .. (ns.settings.bank.tooltips and "|cff40ff40on|r" or "|cffff4040off|r") .. ".")
  end)
end
