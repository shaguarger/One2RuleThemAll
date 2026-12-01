# One2RuleThemAll

One addon to rule them all, built for **WoW Forever** (interface 16001).

## What it does

| Feature | What you get |
|---|---|
| **HUD** | Level %, rested, XP/hour, time to level, kills to level, gold/hour, last-fight DPS. Drag to move, right-click to lock, left-click for the window. |
| **Overview** | Live session stats, XP split (mobs vs quests), lifetime totals, and a **Coach** with tips: rested XP, slow level, repairs, full bags, repeat killers, records within reach. |
| **Characters** | Every character on the account: level, played, gold, item level, deaths, best DPS, last zone and when you last saw them. Account gold and played time totals. |
| **Goals** | Per-character goal list. "Reach level 40" or "Save 100g" track and complete themselves. |
| **Deaths** | A death journal: where, what level, what you were fighting, top killers, deadliest zones, and a **lesson** for every death. |
| **Timeline** | Exact played time per level, compared with the fastest any of your characters did it. Account records are announced when you level. |
| **Quests** | Every quest in your log, nearest first, with distance in yards and direction ("312 yd ahead-left (NW)"), plus a floating arrow pointing at the quest you click (or the nearest). **Compact** view: one line per quest. **Extended** view: adds zone, location source and live objectives. Uses the game's quest markers when it has them, otherwise positions the addon learns (where you accepted the quest, where you last made progress). |
| **Map markers** | Quest markers on the world map with live distance labels (`!` = in progress, `?` = turn in), and a line from you to the arrow's quest. Click a marker to target it. Works on zone, continent and city maps. `/o2r mappins` toggles it. |
| **Auto-sell junk** | Opening any merchant sells every grey item automatically and prints what you earned. Lifetime junk gold is tracked. `/o2r junk` toggles it. |
| **Danger guard** | Warns when you target skull-level enemies, mobs +3 levels or more, elites, bosses or hostile players. |

## Commands

```
/o2r                 open/close the window
/o2r goal add <text> add a goal         /o2r goal list | done <n> | undo <n> | del <n>
/o2r guard [on|off]  danger warnings    /o2r hud | lock | scale <0.5-2>
/o2r junk [on|off]   auto-sell greys at merchants
/o2r quests          quest distance list   /o2r arrow  show/hide quest arrow
/o2r view [compact|extended]  quest list/arrow/map label detail
/o2r mappins         quest markers on the world map
/o2r reset           restart session    /o2r help
```

Also in the minimap addon menu (addon compartment).

## Install

```powershell
.\install.ps1
```

Then `/reload` in game (or restart). Re-run after every change.

## WoW Forever API notes

Forever uses the modern addon API with Midnight's combat restrictions, so:

- **No combat log.** Kills are inferred from XP gained in or right after combat. Quest XP is separated by `QUEST_TURNED_IN`.
- **Health is always a secret value**, so the guard judges danger by target level/rank, not HP.
- **DPS** is read from Blizzard's damage meter (`C_DamageMeter`) after combat, only when it returns plain numbers. Otherwise it stays hidden.
- **No realms.** Characters are keyed by name (unique per region).
- Every game call goes through `ns.Get()` (pcall + `issecretvalue`), so a missing or restricted API disables only that feature without throwing errors.
