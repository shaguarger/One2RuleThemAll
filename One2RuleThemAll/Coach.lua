-- One2RuleThemAll - Coach
-- Turns what the addon knows into short, actionable advice.

local _, ns = ...
local Coach = ns:NewModule("Coach")
local Get = ns.Get

function Coach.Durability()
  if not _G.GetInventoryItemDurability then return nil end
  local lowest
  for slot = 1, 19 do
    local cur, max = Get(GetInventoryItemDurability, slot)
    if cur and max and max > 0 then
      local pct = cur / max * 100
      if not lowest or pct < lowest then lowest = pct end
    end
  end
  return lowest
end

function Coach.FreeBagSlots()
  local C = _G.C_Container
  if not (C and C.GetContainerNumFreeSlots) then return nil end
  local free = 0
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    local n, family = Get(C.GetContainerNumFreeSlots, bag)
    if n and (family == nil or family == 0) then free = free + n end
  end
  return free
end

-- Average played-time of your last few completed levels on this character.
local function RecentLevelPace(c, lvl, count)
  local sum, n = 0, 0
  for l = lvl - 1, math.max(1, lvl - count), -1 do
    local rec = c.levels[l]
    if rec and rec.took then sum, n = sum + rec.took, n + 1 end
  end
  if n == 0 then return nil end
  return sum / n
end

function Coach.Tips(st)
  local c, tips = ns.char, {}
  local function add(icon, text) tips[#tips + 1] = icon .. " " .. text end

  if not st.maxLevel then
    if st.rested and st.rested > 0 then
      local pct = st.rested / st.max * 100
      add("|cff8080ff*|r", string.format("%s rested XP (%.0f%% of a level): mob kills give double XP now. Grind before you turn quests in.",
        ns.Short(st.rested), pct))
    end
    local rec = c.levels[st.level]
    local pace = RecentLevelPace(c, st.level, 3)
    local inLevel = rec and rec.played and ns.GetPlayed() and (ns.GetPlayed() - rec.played)
    if pace and inLevel and inLevel > pace * 1.5 and inLevel > 900 then
      add("|cffff8040!|r", string.format("This level has taken %s, your recent pace is %s. Try a new zone, a dungeon group, or a quest hub you skipped.",
        ns.Time(inLevel), ns.Time(pace)))
    end
    if st.kills >= 10 and st.quests == 0 and st.elapsed > 1800 then
      add("|cffffd200?|r", "Only grinding this session. Quest XP is usually much faster per hour, so pick up quests where you're killing.")
    end
    local best = ns.BestLevelTime(st.level)
    if best and inLevel and st.pct >= 25 then
      local projected = inLevel / (st.pct / 100)
      if projected < best then
        add("|cff40ff40>|r", string.format("On pace for an account record on this level: ~%s vs your best %s. Keep going!",
          ns.Time(projected), ns.Time(best)))
      end
    end
  else
    add("|cffe6b422*|r", "Max level! Your goals now: gear (item level " .. (c.ilvl or "?") .. "), gold, and the goals list.")
  end

  local overdue = ns.Trainer and ns.Trainer.Overdue()
  if overdue and not st.maxLevel then
    add("|cffffd200!|r", string.format("You haven't visited a trainer in %d levels. New ranks hit harder and level you faster.%s",
      overdue, (ns.char.lastTrainCost or 0) > 0 and (" Last bill: " .. ns.Money(ns.char.lastTrainCost) .. ".") or ""))
  end

  local dura = Coach.Durability()
  if dura and dura < 35 then
    add("|cffff4040!|r", string.format("Gear durability at %d%%. Repair before your next big pull or dungeon.", dura))
  end
  local free = Coach.FreeBagSlots()
  if free and free <= 3 then
    local junkOn = ns.settings.junk and ns.settings.junk.enabled
    add("|cffff8040!|r", free .. " free bag slots left. " ..
      (junkOn and "Talk to any merchant: your greys sell automatically." or "Vendor grey items now so you don't lose loot."))
  end

  if st.deaths >= 2 then
    add("|cffff4040!|r", st.deaths .. " deaths this session. Check the Deaths tab for the pattern.")
  end
  local top = ns.Guard and ns.Guard.TopKillers(c.deaths, 1)[1]
  if top and top.count >= 3 and top.name ~= "(unknown)" then
    add("|cffff8040!|r", top.name .. " has killed you " .. top.count .. " times. Outlevel it, group up, or avoid it.")
  end

  local open = 0
  for _, g in ipairs(c.goals) do if not g.done then open = open + 1 end end
  if open == 0 then
    add("|cffffd200?|r", "No open goals. Set one: /o2r goal add Reach level " .. math.min(st.level + 5, ns.MaxLevel()) .. " this week")
  end

  if #tips == 0 then add("|cff40ff40>|r", "Everything looks good. Go get it.") end
  return tips
end

-- Chat nudges for things that cost you if ignored.
ns:On("UPDATE_INVENTORY_DURABILITY", function()
  if not ns.ready then return end
  local d = Coach.Durability()
  if not d then return end
  if d < 20 and not Coach.warnedDura then
    Coach.warnedDura = true
    ns.Alert(string.format("Gear durability %d%%: repair soon!", d), 1, 0.5, 0.1, false)
  elseif d > 50 then
    Coach.warnedDura = nil
  end
end)
