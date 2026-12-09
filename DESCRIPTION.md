# One2RuleThemAll

**One addon to rule them all. Level faster, die less, track every character, and turn every session into progress.**

*Built for WoW Forever (interface 16001).*

---

## What is One2RuleThemAll?

Most players run a dozen addons to answer a handful of simple questions. How fast am I levelling right now? When will I ding? How many more mobs is that? Am I actually making gold this session? What keeps killing me, and why? Which of my characters needs attention? Am I faster on this level than I was on my last character?

One2RuleThemAll answers all of these in one lightweight package. It sits quietly in a small HUD while you play. It records what matters about every character on your account. When something goes wrong, or something could go better, it tells you in plain language.

It isn't a damage meter, a quest helper or an action-bar replacement, and it doesn't try to be. It is your **personal progress coach**: one window that tracks your speed, your records, your goals and your mistakes, so every hour you play builds toward the best characters you have ever made.

The addon is built specifically for **WoW Forever**. Forever runs the modern addon API with strict combat restrictions: no combat log for addons, health values that are always hidden ("secret"), and no realm names. Many classic-era addons simply break there. One2RuleThemAll was designed around those rules from the first line of code, so it works with what Forever allows instead of fighting it.

---

## Quick start

1. Install the addon (see *Installation* below) and log in.
2. You'll see a chat line: `One2RuleThemAll: v1.0.0 ready.`
3. A small gold-bordered HUD appears near the top of your screen. Drag it wherever you like, then right-click it to lock it in place.
4. Type `/o2r` (or left-click the HUD) to open the main window.
5. Set your first goal: `/o2r goal add Reach level 20 tonight`.
6. Play. Within a minute or two your XP rate, time to level and kills to level fill in.

---

## The HUD

The HUD is a small, semi-transparent box with a gold border and a thin progress bar along the bottom. It updates once per second and shows only what helps you decide what to do next.

**While levelling, it shows:**

- **Level and progress:** for example `Lv 16  47.3%`, plus your rested XP as a percentage of the level when you have any.
- **Time to 60:** `Lv 60 in ~38h played`. Built from your own pace (your last levels, otherwise your whole /played), adjusted because XP per hour rises as you level. The Plan tab adds today's pace and a calendar date based on how many hours a day you usually play.
- **XP per hour and time to level:** `XP/h 18.4k   level in 42m 10s`. The rate is based on the XP you have earned this session, so it reflects how you are actually playing right now.
- **Kills to level:** `~31 kills to level (412 xp/kill)`. This uses the average XP of your recent kills, so it adapts as you move to new zones and new mob levels.
- **Gold per hour and session length:** `Gold/h 1g 25s   session 1h 4m`. It counts everything: loot, vendoring, quest rewards, and what you spent.
- **Combat state or last fight:** `In combat` while fighting. Afterwards, `Last fight 96 DPS (best 140)` when the game's damage meter provides a readable number.

**At max level** the HUD switches to show your item level instead of XP data, and keeps the gold and combat lines.

**Controls:**

- **Left-click:** open or close the main window.
- **Right-click:** lock or unlock the position.
- **Drag:** move it (when unlocked).
- `/o2r hud` hides or shows it. `/o2r scale 1.3` makes it bigger or smaller (from 0.5 to 2).

The HUD remembers its position and size, and stays clamped to the screen so it can't get lost off the edge.

---

## The main window

Open it with `/o2r`, by left-clicking the HUD, or from the addon menu next to the minimap (the addon compartment). The window can be dragged anywhere, closes with Escape, and remembers which tab you had open. It has five tabs.

### 1. Overview

The Overview is your session dashboard. It refreshes every few seconds while it is open.

**Character line:** your name in class colour, level, race and class, current XP against the level total, the exact XP still needed, rested XP, total played time and current gold.

**This session:**

- XP gained, XP per hour, and the projected time until your next level.
- The **XP split**: how much of your XP came from killing mobs versus turning in quests, as percentages. This is one of the most useful numbers for a levelling player. If 90% of your XP comes from grinding, you are probably leaving faster quest XP on the table, and the reverse is true too.
- Kills this session, the average XP per kill, and the estimated number of kills needed to level.
- Quests turned in, levels gained, deaths (highlighted in red if there are any), gold gained or lost, and gold per hour.
- Your last fight's DPS and duration next to your personal best, when available.

**Coach:** your personalised tips (see the next section).

**Next goals:** your top three open goals, with live progress for goals that track themselves.

**Lifetime:** everything this character has ever earned while the addon was installed: total XP, total kills, total quests and total deaths.

### 2. Characters

The Characters tab is an account-wide character book. Every character you log in with the addon enabled is remembered, and the list is sorted by level.

**For each character:**

- Name in class colour, level, race and class, with a marker on the character you are playing now.
- Total played time (live for your current character).
- Current gold.
- Equipped item level.
- Total deaths.
- Best recorded DPS.
- The zone where you last logged out, and how long ago that was.

**At the top:** the number of characters, your **total gold across the account**, and your **total played time across the account**. If you have ever wondered how much of your life is in this game, now you know, to the minute.

### 3. Goals

Goals turn a vague plan into a list you can tick off. Each character has its own list.

**Adding goals:** type into the box at the top of the tab and press Enter or click *Add goal*. You can also use chat: `/o2r goal add Finish the Deadmines with a group`.

**Managing goals:**

- **Left-click** a goal to mark it done or undo it.
- **Right-click** a goal to delete it.
- Open goals are listed first and finished goals after, each with the date it was completed.

**Self-tracking goals.** One2RuleThemAll reads your goal text and recognises two kinds of target automatically:

- **Level goals:** any goal that mentions a level, such as "Reach level 30", "lvl 40 by Sunday" or "Get to level 25 on my mage". These show live progress (`Lv 16/30`) and complete themselves the moment you ding.
- **Gold goals:** any goal that mentions an amount of gold, such as "Save 100g for training", "Have 250 gold" or "40g for my mount". These show progress (`64/100g`) and complete themselves when your purse reaches the target.

When a goal completes, you get a green chat message, an on-screen announcement and a sound.

**Chat commands:**

- `/o2r goal add <text>` adds a goal.
- `/o2r goal list` shows all goals with numbers and progress.
- `/o2r goal done <n>` and `/o2r goal undo <n>` mark goal number *n* done or not done.
- `/o2r goal del <n>` deletes goal number *n*.

### 4. Deaths

Every death is a lesson, but only if you remember it. The Deaths tab is your character's death journal.

**What is recorded when you die:**

- The date and time.
- Your level.
- The zone and sub-zone.
- **What you were fighting:** every hostile enemy you targeted in the 25 seconds before your death, with its level and rank (elite, rare elite, boss).
- Whether you were in a group.
- A **lesson**: one sentence of advice chosen from what happened.

**How lessons are chosen.** The addon looks at the circumstances and picks the most relevant advice:

- Killed while fighting a **hostile player:** advice about PvP awareness and staying near guards.
- Fighting a **skull-level** enemy: leave it until you outlevel it.
- The enemy was **3 or more levels above you:** level somewhere else first.
- The enemy was an **elite or boss:** group up, use cooldowns early, or skip it.
- **Three or more different enemies** targeted in the last 25 seconds: you are pulling too much, so clear the area and pull fewer.
- The same **zone has killed you three times or more:** try another zone or come back later.
- **Nothing hostile targeted:** possibly falling, drowning or an enemy you never targeted, so watch your surroundings.
- Otherwise: rest to full before each pull and keep an escape ready (a potion, a bandage, or crowd control).

You also get a short summary in chat right away: the death number, the zone, the most likely killer and the lesson.

**Summaries at the top of the tab:**

- **Top killers:** the enemies that have killed this character most often.
- **Deadliest zones:** where you die most.
- **The journal:** your 30 most recent deaths, newest first, with everything listed above.

Up to 100 deaths are stored per character. If a character has never died, the tab congratulates you and tells you to keep it that way.

### 5. Timeline

The Timeline shows how long each level took, measured in **played time**, not calendar time. A level that took two evenings with long AFKs in between is still measured fairly.

**For each level, it shows:**

- The played time you spent on it.
- The **fastest time any of your characters** has ever spent on the same level, and which character set that record.
- A green **record** tag when this character holds the account record.
- The date you reached it.
- For your current level, a live **in progress** timer.

**Account records on level-up.** Every time you ding, the addon announces the level, how long the previous level took, and how that compares with your record: either *New account record!* or the record time and who holds it. Over several characters this becomes a personal speedrun board. Each new character can race all of your previous ones, level by level.

**Exact timing.** The addon quietly asks the game for your played time at login and a few seconds after every level-up. The usual "Total time played" message is kept out of your chat. Because the game reports how long you have spent on the current level, level start times are exact, even for the level you were on when you installed the addon.

---

## The Coach

The Coach turns the numbers into advice. It appears on the Overview tab, and each tip is one or two sentences you can act on right away.

**Tips you may see:**

- **Rested XP available:** how much rested XP you have and what fraction of a level it is. Mob kills give double XP while it lasts, so grind before turning in quests.
- **This level is taking longer than usual:** if your current level has taken more than one and a half times your recent average (and over 15 minutes), the Coach suggests a new zone, a dungeon group or a quest hub you skipped.
- **Only grinding:** after half an hour of kills with no quests turned in, a reminder that quest XP is usually much faster per hour.
- **On pace for an account record:** once you are at least a quarter of the way through a level, the Coach projects your finish time. If you are ahead of your account record, it tells you, with both times, so you know a record is within reach.
- **Low durability:** below 35%, a reminder to repair before your next big pull or dungeon.
- **Bags almost full:** three or fewer free slots in your normal bags. With auto-sell on, any merchant clears your greys.
- **Several deaths this session:** after two or more deaths, a pointer to the Deaths tab to look for the pattern.
- **A repeat killer:** when the same enemy has killed this character three or more times, advice to outlevel it, group up or avoid it.
- **No open goals:** a suggested goal five levels above where you are.
- **Max level:** a shift in focus to gear, gold and your goals list.

If none of these apply, the Coach simply says everything looks good. Go get it.

**Durability alarm.** Separately from the Coach, the addon shows an on-screen warning when your gear's durability drops below 20%. It warns once per drop and resets after you repair.

---

## Danger Guard

The Danger Guard watches what you target and warns you before you make a fatal mistake. Warnings appear as large centre-screen text, like a raid warning, and the most serious ones play a sound.

**You'll be warned about:**

- **Skull-level enemies** (level shown as ??): "far above you, walk away". Loud.
- **World bosses.** Loud.
- **Hostile players:** name and level. Loud.
- **Enemies 3 or more levels above you:** how many levels above, with a reminder to expect misses and big hits. Loud when the gap is 5 or more levels.
- **Elites and rare elites:** a reminder to bring friends or a plan.

Each enemy only triggers one warning in a row, so retargeting the same mob doesn't spam you. The Guard also remembers the hostile enemies you targeted recently, and that list becomes the "what you were fighting" record if you die.

**Commands:** `/o2r guard` toggles it, and `/o2r guard on` or `/o2r guard off` set it directly.

---

## Quests: distance and direction

The **Quests** tab lists every quest in your log, **nearest first**. Each one shows its distance in yards and a direction relative to the way you are facing, like `312 yd ahead-left (NW)`. A small arrow on each row turns as you turn. Finished quests show green with *turn in*.

**Click a quest** and a floating **quest arrow** points at it, with its name and distance. It says *you're there* when you arrive. Right-click a row to go back to pointing at the nearest quest. Left-click the arrow to open the list, right-click it to lock its position.

**Compact or extended.** Compact view shows one line per quest, fitting 14 on screen. Extended view adds the zone, where the location comes from, and live objective progress (`Kobold Vermin slain: 3/8`). Switch with the button in the tab or `/o2r view`.

**On the world map.** Every located quest gets a marker on the world map: `!` while in progress, `?` when it's ready to turn in. Each is labelled with your live distance, and in extended view with the quest name too. The quest the arrow points at glows, and a gold line runs from you to it. Click a marker to make it the target. Markers work on zone, continent and city maps and stay the same size when you zoom. `/o2r mappins` toggles them.

**More than one arrow.** A **radar ring** around the big arrow holds up to six small arrows, one for each of the next route steps or nearby quests. Each shows its number and distance and turns as you turn. Click one to make it the main target.

**When you arrive**, the arrow pulses green and the quest's **objective progress bars** appear, so you see what's left right where you stand. **When no direction is known**, because the quest has no location yet or you're in a dungeon where your position is hidden, the arrow sweeps like a radar and a quest card shows live progress bars for every quest in your zone. With nothing to track, it shows the time and kills to your next level.

**Every quest, everywhere, without clicking.** Under the arrow, every quest in your log is listed with its own mini arrow, its distance and a second line of objectives with progress (`3/8 Kobold Vermin slain`, green when done). The Quests tab always shows zone, location source and objectives, and scrolls with the mouse wheel. The world map draws the objective areas of **all** quests at once, not only the one you select. The minimap shows every quest with its distance, and quests beyond its range sit on the rim pointing the way. Callouts speak up by themselves: *Nearest quest: Westfall Stew (140 yd ahead-left)* when the nearest quest changes, and *You're near: Goretusk Liver Pie* within 60 yards.

**Proximity sonar.** While you move toward your target you hear a motion-tracker style ping. It gets faster the closer you get, and a ding marks your arrival. It's silent in combat and when you stand still, and `/o2r sonar` turns it off.

**Where locations come from**, best first: the game's own quest marker on your map, the game's route waypoint toward another zone, or positions the addon **learns**: where you last made progress on the quest, and where you accepted it (usually the quest giver and turn-in). Every row says which source it uses. In instances, where your position is hidden, the list and arrow pause.

---

## Plan, level-ups and gear: your personal coach

**Plan tab.** One look tells you what to do next, in order:
- spend your talent point
- visit the trainer (with the spells waiting there)
- equip the upgrade sitting in your bags
- turn in finished quests
- the quests at your level, nearest first
- dungeon quests, and which dungeon fits now
- low quests to finish fast or drop, and quests to leave for later
- quests you could pick up nearby
- where to level next: WoW Forever's own zone table, since the game itself reports no zone levels

Below that:
- **Trainer outlook:** the spells and costs for your next few levels, and what can wait when gold is tight.
- **Profession coach:** your current step, the materials already in your bags, rank gates, Camping 101 goals, and a waypoint to the trainer.
- **Bag summary:** upgrades, items to sell and their value, and items for the Auction House.

**Level-up card.** Every ding pops up a card: new spells and their cost, your talent point, zones and dungeons that just came into range, and profession ranks you can now train.

**Gear and loot advisor.** Every item tooltip gets a verdict:
- **UPGRADE +x%** against what you wear, scored with WoW Forever leveling weights and aware of what your class can use
- **KEEP**: profession material, quest item, or an upgrade once you reach its level
- **SELL**: too weak, or soulbound and useless to you
- **AH**: bind-on-equip worth more at the Auction House

When an upgrade lands in your bags you get a note in chat. At quest turn-in the best reward is highlighted: the biggest upgrade, or the highest vendor value if nothing is an upgrade.

**Works with Questie.** With Questie and QuestieDB installed, the quests you could pick up right now show up with their quest giver, distance and direction, in the Quests tab, the route and the callouts. Active quests without a game marker get their objective or turn-in spot from Questie. The data is read live through QuestieDB's public interface; nothing is copied.

---

## Route mode, waypoints and coordinates

**Route mode** numbers every quest objective, turn-in and waypoint with a known location into the shortest walking order. You see `1.`, `2.`, `3.` in the quest list and on the map, and a gold route line connects the stops. The floating arrow shows *step 1/7* and moves on to the next stop as you go. The route is built live from your own quest log, so it also covers WoW Forever's new quests, with no route file to buy. Legs are straight lines between stops; the game gives addons no road data.

**Waypoints** work like TomTom: `/way 45.2 60.1 Inn`, or **Ctrl+click** anywhere on the world map. A waypoint gets a star marker, joins the quest list and the route, and clears itself when you arrive. `/way list` and `/way clear` manage them. If TomTom is installed, `/way` stays TomTom's, and `/o2r way` still works.

**Coordinates** show on the HUD with your zone name. The world map already shows your and the cursor's coordinates in WoW Forever, so the addon doesn't repeat them there.

---

## Automation and trainer

Opening a merchant **repairs all gear** (and tells you the cost), on top of selling junk. Quests are **accepted automatically**, and **turned in automatically** when there's no reward choice to make. When there is a choice, the addon leaves it to you. NPCs with a single gossip option and no quests are **clicked through**. Hold **Shift** while talking to an NPC to pause all of this. If **RestedXP or Guidelime** is installed, quest automation steps aside so the two addons don't fight over the same window.

At any trainer, a **Train all** button shows how many skills are available and the total cost, then buys everything you can afford. At even levels you get a reminder that new ranks are usually waiting. If you skip your class trainer for two levels or more, the Coach brings it up.

**Range where you look.** Tab to an enemy your main spell can't reach yet, and a pulsing red glow appears right on its name plate with your spell's greyed-out icon and **TOO FAR**. The moment you step into range it flashes green with a soft click, then gets out of the way. Without name plates it sits just below the middle of the screen, and click-targeters can pin it to the mouse cursor with `/o2r rangepos cursor`. For mages it uses Frostbolt (or Fireball before you learn Frostbolt), and every other class has its own main spell. `/o2r rangespell Fire Blast` picks a different one. Exact distances to enemies are hidden on WoW Forever, but spell range checks still work, even in combat.

**Cast without gaps.** One checkbox switches on WoW's own **hold-to-cast**: hold your Frostbolt key and the Frostbolts keep coming. That's the legal way to "auto attack" as a caster, because addons themselves may never cast for you.

**Eat & drink after every fight.** When combat ends, a glowing button pops up with your best food and water: conjured items first, then the highest level you can use. **One click or one key eats and drinks at once.** Set the key with `/o2r eatkey F`; it only acts this way while the button is visible. The button disappears when you eat, when the next fight starts, or after 25 seconds. WoW requires a real key press or click to use items, so a single press is as close to automatic as any addon can get.

Every feature has a checkbox in the **Options** tab.

---

## Auto-sell junk

Never sell grey items by hand again. The moment you open **any merchant**, One2RuleThemAll sells every grey (Poor quality) item in your bags. Items are sold one by one with a short pause, so the server never rejects them as busy. Each item is checked again right before it is sold. When it's done you get one chat line: `sold 9 junk items for 1g 12s`.

Junk gold shows on the Overview for the session, and as a lifetime total per character. Selling stops if you close the merchant or enter combat. Addons can't detect when you are merely *near* a vendor, so the trigger is opening one. `/o2r junk` toggles it.

---

## How the tracking works

Being honest about how the numbers are made matters, because it tells you how far to trust them.

**XP.** The addon compares your XP after every update, including across level boundaries, and adds the difference to the session total. Overflow XP when you ding is counted correctly, even when the game reports the level change a moment after the XP change.

**Kills.** WoW Forever doesn't give addons the combat log, so kills can't be read directly. Instead, an XP gain that happens during combat, or within a few seconds after it, and that isn't a quest turn-in, is counted as a mob kill. In practice this is very close to the real number. Rare edge cases, like discovering a new area right after a fight, may be counted as a kill. The average XP per kill uses your 15 most recent kills, so it adapts quickly when you change zones.

**Quest XP.** XP gained within a moment of turning in a quest is counted as quest XP. That is where the mob-versus-quest split comes from.

**Gold.** Gold per hour is simply your current gold minus your gold at the start of the session, divided by the session length. Spending counts too, so a big training bill shows honestly as a dip.

**Rates.** Rates use the whole session and need at least a minute of data before showing a time to level. That keeps the first few seconds from producing wild numbers. `/o2r reset` starts a fresh session at any time, for example after a long break.

**DPS.** Because the combat log is unavailable, DPS comes from WoW Forever's built-in damage meter, read after each fight ends. The addon only shows it when the game provides a plain, readable number. If the game keeps that information hidden, the DPS line simply stays away instead of showing something wrong. Personal bests only count for fights of at least six seconds, so one-shotting a critter doesn't become your record.

**Played time.** It is requested silently at login and after level-ups, then counted forward between requests, so it stays accurate to the second without filling your chat.

---

## Built for WoW Forever

WoW Forever is different from both Retail and Classic. It uses the modern addon API with combat restrictions. Many older addons fail on it, and some throw errors on every pull. One2RuleThemAll was designed for these rules:

- **No combat log.** The addon never registers for combat-log events, which Forever forbids. Kills, deaths and danger use the information that is still allowed.
- **Secret values.** Health is always a hidden value on Forever, and many other numbers are hidden during combat. Every game call the addon makes goes through one safe-call helper. It catches errors and recognises hidden values, so a restricted value is ignored instead of causing a Lua error.
- **No realms.** Forever has no realm names, and character names are unique per region. Characters are stored by name, so your character book works without realm data.
- **Modern APIs only.** Bag space, addon metadata and other calls use the modern `C_` namespaces that Forever provides, not the removed classic globals.
- **Graceful degradation.** If a future Forever patch removes or restricts something, only the feature that depends on it switches off. The rest keeps working.

---

## Command reference

| Command | What it does |
|---|---|
| `/o2r` | Open or close the main window |
| `/o2r help` | List all commands |
| `/o2r goal add <text>` | Add a goal |
| `/o2r goal list` | Show all goals with numbers and progress |
| `/o2r goal done <n>` / `undo <n>` | Mark a goal done or not done |
| `/o2r goal del <n>` | Delete a goal |
| `/o2r guard [on\|off]` | Toggle the Danger Guard |
| `/o2r junk [on\|off]` | Toggle auto-selling grey items at merchants |
| `/o2r quests` | Open the quest distance list |
| `/o2r arrow` | Show or hide the quest arrow |
| `/o2r view [compact\|extended]` | Switch quest list, arrow and map label detail |
| `/o2r mappins` | Show or hide quest markers on the world map |
| `/o2r hud` | Show or hide the HUD |
| `/o2r lock` | Lock or unlock the HUD position |
| `/o2r scale <0.5–2>` | Resize the HUD |
| `/o2r reset` | Start a fresh session |

`/one2rule` works as an alternative to `/o2r`. The window is also in the minimap addon menu.

---

## Installation

1. Download the addon and extract it.
2. Copy the `One2RuleThemAll` folder into:
   `World of Warcraft\_forever_\Interface\AddOns\`
3. The folder must contain `One2RuleThemAll.toc` directly. Don't nest it in another folder.
4. Start the game (or type `/reload` if you are already in), and make sure One2RuleThemAll is ticked in the AddOn List on the character screen.

The source includes an `install.ps1` script for Windows that copies the addon into the default WoW Forever folder in one step.

---

## Frequently asked questions

**The HUD says "level in ..." without a time. Is it broken?**
No. Time to level needs at least a minute of play and some XP this session. Kill a mob or turn in a quest and it fills in.

**Why doesn't kills to level show yet?**
It needs at least one kill this session to know your average XP per kill.

**Why is there no DPS line?**
DPS comes from the game's own damage meter. It only appears when the game provides a readable number after a fight. If Forever hides that information, the addon shows nothing rather than a wrong number.

**My first level shows "started before tracking". Why?**
Levels you finished before installing the addon have no recorded start, so there is no time to show. Everything from your current level on is timed exactly.

**Does the death journal know exactly what killed me?**
Forever doesn't let addons read the combat log, so the journal records what you were *fighting*: every hostile enemy you targeted in the 25 seconds before you died. The first name listed is the most likely killer. Deaths with nothing targeted (falling, drowning) are marked as such.

**How do I start fresh?**
`/o2r reset` resets the session. To wipe all saved data, delete `One2RuleThemAll.lua` from your account's `SavedVariables` folder while the game is closed.

---

## The philosophy

Great characters aren't made by luck. They come from many small, good decisions: use the rested XP, skip the elite, repair before the dungeon, move zones when a level drags, set a goal and finish it. One2RuleThemAll makes those decisions visible. It doesn't play the game for you. It shows you how you are playing, remembers what you have done, and helps you do it a little better every session.

One ring. One window. Every character you'll ever be proud of.

**Good hunting.**
