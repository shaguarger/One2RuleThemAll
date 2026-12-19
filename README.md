# One2RuleThemAll

One addon to rule them all, built for **WoW Forever** (interface 16001).

## What it does

| Feature | What you get |
|---|---|
| **HUD** | Level %, rested, XP/hour, time to level, **time to max level** (played hours from your own pace, plus a calendar date from how much you play), kills to level, gold/hour, last-fight DPS. Drag to move, right-click to lock, left-click for the window. |
| **Overview** | Live session stats, XP split (mobs vs quests), lifetime totals, and a **Coach** with tips: rested XP, slow level, repairs, full bags, repeat killers, records within reach. |
| **Characters** | Every character on the account: level, played, gold, item level, deaths, best DPS, last zone and when you last saw them. Account gold and played time totals. |
| **Goals** | Per-character goal list. "Reach level 40" or "Save 100g" track and complete themselves. |
| **Deaths** | A death journal: where, what level, what you were fighting, top killers, deadliest zones, and a **lesson** for every death. |
| **Timeline** | Exact played time per level, compared with the fastest any of your characters did it. Account records are announced when you level. |
| **Quests** | Every quest in your log, nearest first, with distance in yards and direction ("312 yd ahead-left (NW)"), plus a floating arrow pointing at the quest you click (or the nearest). **Compact** view: one line per quest. **Extended** view: adds zone, location source and live objectives. Uses the game's quest markers when it has them, otherwise positions the addon learns (where you accepted the quest, where you last made progress). |
| **Map markers** | Quest markers on the world map with live distance labels (`!` = in progress, `?` = turn in), and a line from you to the arrow's quest. Click a marker to target it. Works on zone, continent and city maps. `/o2r mappins` toggles it. |
| **Route mode** | Numbers every located quest objective, turn-in and waypoint into the shortest walking order (1, 2, 3...), draws it on the world map, and the arrow walks you through it. Built from your own quest log, so it covers Forever's new quests. Straight-line legs, not road-following. `/o2r route` toggles it. |
| **Waypoints** | TomTom-style `/way 45.2 60.1 Name` (or `/o2r way`), or **Ctrl+click** the world map. Shown in the arrow, list and map, cleared on arrival. `/way clear`, `/way list`. If TomTom is installed, `/way` stays TomTom's. |
| **Coordinates** | Zone and coordinates line on the HUD (the world map already has Forever's built-in coordinates). |
| **Automation** | Auto-repair, auto quest accept and turn-in (no reward choice), single-option gossip skip. Hold **Shift** at an NPC to pause. Steps aside automatically for RestedXP or Guidelime. |
| **Trainer** | "Train all (N) cost" button at trainers, an even-level reminder, and a Coach tip when you've skipped training. |
| **Smart arrow** | **Radar ring:** up to 6 small arrows around the big one, each pointing at another nearby quest or route step, with number and distance (click one to make it the target). **Arrival:** the arrow pulses green and shows the quest's objective progress bars. **No direction known** (no location, or position hidden in dungeons): the arrow sweeps like a radar and shows a quest card with live objective bars for your zone. **Nothing to track:** time and kills to next level. |
| **All quests, everywhere** | **Under the arrow:** every quest with mini arrow, distance and a second line with all objectives and progress. **Quests tab:** compact, one line per quest grouped under its zone, with open objectives, mouse-wheel scrolling. **World map:** objective areas of all quests at once. **Minimap:** every quest with distance; out-of-range quests point from the rim. **Callouts:** "Nearest quest: X, 140 yd ahead-left" and "You're near: Y". |
| **Proximity sonar** | Motion-tracker style ping while you move toward the target, faster the closer you get, and a ding on arrival. Silent in combat and when standing still. Uses WoW's own sounds. `/o2r sonar` toggles it. |
| **Range indicator** | Target an enemy your main spell can't reach (mage: Frostbolt or Fireball) and a pulsing red glow with your greyed spell icon and **TOO FAR** appears on its name plate, right where you look after TAB (or below screen center, or at the mouse: `/o2r rangepos`). Step into range: green flash and a click. Works for every class; `/o2r rangespell Fire Blast` picks another spell, `/o2r range` toggles it. |
| **Casting** | **Hold-to-cast:** switches on WoW's own "press and hold" setting, so holding a spell key keeps casting (`/o2r holdcast`). |
| **Eat & drink** | After each fight a button pops up with your best food and water (conjured first). One click, or one key set with `/o2r eatkey F`, eats *and* drinks. The key only does this while the button is up. WoW requires a key press or click to use items, so it can't be fully automatic. |
| **Options tab** | A checkbox for every feature. |
| **Plan tab** (`/o2r plan`) | **Next steps:** spend talents, train, equip bag upgrades, turn-ins, quests at your level, dungeon quests, low/too-hard quests, quests to pick up nearby, where to level (Forever zone table, since the game reports 0-0). **Trainer outlook:** spells and costs for the next levels, and what can wait. **Professions:** current step, materials in your bags, rank gates, Camping 101, trainer waypoint (`/o2r trainer fishing`). **Bags:** upgrades, sell value, AH items. |
| **Level-up card** | On every ding: new spells and costs, talent point, zones and dungeons now in range, profession rank unlocks. `/o2r levelcard` shows it again. |
| **Gear & loot advisor** | A line on every item tooltip: **UPGRADE +x%** (Forever stat weights, class-aware), **KEEP** (profession material, quest item, future upgrade), **SELL** or **AH**. Chat note when an upgrade lands in your bags; best quest reward highlighted at turn-in. `/o2r bags`. |
| **Questie integration** | With Questie + QuestieDB installed: quests you can pick up now (giver, distance) in the Quests tab, list, route and callouts; objective and turn-in spots for active quests without a game marker. Reads Questie at runtime through QuestieDB's public API; nothing copied. |
| **Gear list** | A **Gear** tab in the window (also the **Gear list** button on the character sheet, or `/o2r gear`) shows every slot: item, item level, required level, stats and Equip: effects, empty slots in red, plus your stats, talents, professions and bag upgrades. Screenshot it or press **Copy text** (top of the window) and paste it to an AI: "what should I upgrade first?" |
| **Bank** | Remembers every character's bank (and the warband bank) from your last visit. **Bank tab:** contents grouped by item type, with when you last saw it. **Tooltips:** "You: bags 3, bank 12" plus your other characters (`/o2r banktips`). **Search:** `/o2r bank linen` finds an item in every bag and bank. |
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
/way 45.2 60.1 Name  waypoint (also /o2r way; /way clear | list)
/o2r route           route mode on/off
/o2r bank [text]     bank tab, or search all bags and banks
/o2r gear            gear list to screenshot or copy
/o2r eatkey F        key for the eat & drink button (/o2r eatkey clear)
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
