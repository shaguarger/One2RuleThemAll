-- One2RuleThemAll - Goals
-- Per-character goals. Goals that mention a level ("Reach level 40",
-- "lvl 60") or gold ("Save 100g", "250 gold") track and complete themselves.

local _, ns = ...
local Goals = ns:NewModule("Goals")
local Get = ns.Get

function Goals.Parse(text)
  local t = " " .. (text or ""):lower() .. " "
  local lvl = t:match("level%s*(%d+)") or t:match("lvl%s*(%d+)") or t:match("^%s*reach%s+(%d+)%s")
  if lvl then return "level", tonumber(lvl) end
  local gold = t:match("(%d+)%s*gold") or t:match("(%d+)g[%s%p]")
  if gold then return "gold", tonumber(gold) end
  return nil
end

-- current, target for auto goals
function Goals.Progress(goal)
  local kind, target = Goals.Parse(goal.text)
  if kind == "level" then return Get(UnitLevel, "player") or 0, target, kind end
  if kind == "gold" then return math.floor((Get(GetMoney) or 0) / 10000), target, kind end
end

function Goals.ProgressText(goal)
  local cur, target, kind = Goals.Progress(goal)
  if not cur then return "" end
  cur = math.min(cur, target)
  if kind == "level" then return string.format("Lv %d/%d", cur, target) end
  return string.format("%d/%dg", cur, target)
end

function Goals.List() return ns.char and ns.char.goals or {} end

function Goals.Add(text)
  text = ns.Trim(text)
  if text == "" then return end
  table.insert(ns.char.goals, { text = text, created = time() })
  Goals.Check(true)
  if ns.UI then ns.UI:Refresh() end
  return true
end

function Goals.SetDone(i, done)
  local g = Goals.List()[i]
  if not g then return end
  g.done = done and true or nil
  g.doneAt = done and time() or nil
  if done then
    ns.Print("|cff40ff40Goal complete:|r " .. g.text)
    ns.Alert("Goal complete: " .. g.text, 0.25, 1, 0.25, false)
    if PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01) or 567431, "Master") end
  end
  if ns.UI then ns.UI:Refresh() end
end

function Goals.Remove(i)
  if Goals.List()[i] then table.remove(ns.char.goals, i) end
  if ns.UI then ns.UI:Refresh() end
end

function Goals.Check(quiet)
  if not ns.char then return end
  for i, g in ipairs(ns.char.goals) do
    if not g.done then
      local cur, target = Goals.Progress(g)
      if cur and target and cur >= target then
        if quiet then g.done, g.doneAt = true, time() else Goals.SetDone(i, true) end
      end
    end
  end
end

ns:On("PLAYER_LEVEL_UP", function() if ns.ready then ns:After(1, function() Goals.Check() end) end end)
ns:On("PLAYER_MONEY", function() if ns.ready then Goals.Check() end end)

function Goals:OnLogin()
  Goals.Check(true)
  ns:Command("goal", "add <text> | done <n> | undo <n> | del <n> | list", function(arg)
    local sub, rest = arg:match("^(%S*)%s*(.-)$")
    sub = (sub or ""):lower()
    local n = tonumber(rest)
    if sub == "add" then
      if Goals.Add(rest) then ns.Print("goal added: " .. rest) end
    elseif sub == "done" and n then Goals.SetDone(n, true)
    elseif sub == "undo" and n then Goals.SetDone(n, false)
    elseif (sub == "del" or sub == "remove") and n then Goals.Remove(n); ns.Print("goal removed.")
    else
      local list = Goals.List()
      if #list == 0 then ns.Print("no goals yet. Try: /o2r goal add Reach level 30 tonight") return end
      ns.Print("goals:")
      for i, g in ipairs(list) do
        local prog = Goals.ProgressText(g)
        if prog ~= "" then prog = " (" .. prog .. ")" end
        DEFAULT_CHAT_FRAME:AddMessage(string.format("  %d. %s%s|r%s", i, g.done and "|cff40ff40[x] " or "|cffffffff[ ] ", g.text, prog))
      end
    end
  end)
end
