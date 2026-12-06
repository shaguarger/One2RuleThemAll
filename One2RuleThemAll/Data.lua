-- One2RuleThemAll - Data
-- Small reference tables gathered from WoW Forever guides (Dec 2026).
-- The game reports 0-0 for every zone level on Forever, so zone ranges live
-- here. Facts only (levels, places, skill thresholds); verify in game where
-- marked "check".

local _, ns = ...
local D = ns:NewModule("Data")

-- Zone level ranges (WoW Forever, no level scaling). faction: A, H or both (nil)
D.zones = {
  { name = "Elwynn Forest", min = 1, max = 10, f = "A" },
  { name = "Dun Morogh", min = 1, max = 10, f = "A" },
  { name = "Teldrassil", min = 1, max = 10, f = "A" },
  { name = "Zephras Isle", min = 1, max = 12 },
  { name = "Westfall", min = 9, max = 18, f = "A" },
  { name = "Loch Modan", min = 10, max = 18, f = "A" },
  { name = "Darkshore", min = 11, max = 19, f = "A" },
  { name = "Redridge Mountains", min = 15, max = 25, f = "A" },
  { name = "Stonetalon Mountains", min = 15, max = 25 },
  { name = "Duskwood", min = 19, max = 30, f = "A" },
  { name = "Ashenvale", min = 19, max = 30 },
  { name = "Wetlands", min = 20, max = 30, f = "A" },
  { name = "Hillsbrad Foothills", min = 20, max = 31 },
  { name = "Thousand Needles", min = 24, max = 35 },
  { name = "Alterac Mountains", min = 27, max = 39 },
  { name = "Arathi Highlands", min = 30, max = 40 },
  { name = "Desolace", min = 30, max = 40 },
  { name = "Stranglethorn Vale", min = 30, max = 45 },
  { name = "Riverglades", min = 36, max = 44 },
  { name = "Swamp of Sorrows", min = 35, max = 45 },
  { name = "Dustwallow Marsh", min = 35, max = 45 },
  { name = "Badlands", min = 35, max = 45 },
  { name = "Tanaris", min = 40, max = 50 },
  { name = "Feralas", min = 40, max = 50 },
  { name = "The Hinterlands", min = 40, max = 50 },
  { name = "Searing Gorge", min = 43, max = 50 },
  { name = "Blasted Lands", min = 45, max = 55 },
  { name = "Un'Goro Crater", min = 48, max = 55 },
  { name = "Azshara", min = 45, max = 55 },
  { name = "Felwood", min = 48, max = 55 },
  { name = "Burning Steppes", min = 50, max = 58 },
  { name = "Western Plaguelands", min = 51, max = 58 },
  { name = "Winterspring", min = 53, max = 60 },
  { name = "Eastern Plaguelands", min = 53, max = 60 },
  { name = "Silithus", min = 55, max = 60 },
  { name = "Mount Hyjal", min = 60, max = 60 },
}

D.dungeons = {
  { name = "Ragefire Chasm", min = 13, max = 18, f = "H" },
  { name = "Hall of Thanes", min = 13, max = 18 },
  { name = "Ruins of Lordaeron", min = 15, max = 20 },
  { name = "Wailing Caverns", min = 17, max = 24 },
  { name = "The Deadmines", min = 18, max = 24, where = "Westfall (Moonbrook)" },
  { name = "Shadowfang Keep", min = 23, max = 29 },
  { name = "The Stockade", min = 22, max = 30, where = "Stormwind" },
  { name = "Excavation Site", min = 24, max = 29, where = "Wetlands" },
  { name = "Blackfathom Deeps", min = 25, max = 31, where = "Ashenvale" },
  { name = "Gnomeregan", min = 28, max = 34, where = "Dun Morogh" },
  { name = "Razorfen Kraul", min = 30, max = 40 },
  { name = "Scarlet Monastery", min = 30, max = 44 },
  { name = "Razorfen Downs", min = 37, max = 46 },
  { name = "Uldaman", min = 41, max = 51 },
  { name = "Zul'Farrak", min = 44, max = 54 },
  { name = "Maraudon", min = 46, max = 55 },
  { name = "Sunken Temple", min = 50, max = 60 },
  { name = "Blackrock Depths", min = 52, max = 60 },
}

-- Mage spells by level on WoW Forever (Method's Forever spell list; prices
-- approximate, check at the trainer). skip = fine to postpone when gold is tight.
D.classSpells = {
  MAGE = {
    [18] = { cost = 1800, spells = { "Remove Lesser Curse", "Amplify Magic", "Fireball (Rank 4)" }, skip = { "Amplify Magic" } },
    [20] = { cost = 2100, spells = { "Blink", "Evocation", "Mana Shield", "Blizzard", "Fire Ward", "Polymorph (Rank 2)",
      "Frostbolt (Rank 4)", "Frost Armor (Rank 3)", "Conjure Water (Rank 3)", "Teleport: Stormwind" },
      skip = { "Polymorph (Rank 2)", "Fire Ward", "Teleport: Stormwind" },
      note = "Big level: Blink, Evocation, Mana Shield, Frostbolt R4. Spend a talent point on Ice Lance." },
    [22] = { cost = 3300, spells = { "Scorch", "Frost Ward", "Fire Blast (Rank 3)", "Arcane Explosion (Rank 2)", "Conjure Food (Rank 3)" },
      skip = { "Scorch", "Frost Ward", "Arcane Explosion (Rank 2)" } },
    [24] = { cost = 4300, spells = { "Counterspell", "Fireball (Rank 5)", "Arcane Missiles (Rank 3)", "Flamestrike (Rank 2)", "Dampen Magic (Rank 2)" },
      skip = { "Flamestrike (Rank 2)", "Dampen Magic (Rank 2)", "Fireball (Rank 5)" } },
    [26] = { cost = 4800, spells = { "Cone of Cold", "Frost Nova (Rank 2)", "Frostbolt (Rank 5)" } },
    [28] = { cost = 5500, spells = { "Arcane Intellect (Rank 3)", "Mana Shield (Rank 2)", "Blizzard (Rank 2)", "Scorch (Rank 2)", "Conjure Mana Agate" },
      skip = { "Scorch (Rank 2)" } },
    [30] = { cost = 6200, spells = { "Ice Armor", "Fireball (Rank 6)", "Fire Blast (Rank 4)", "Conjure Water (Rank 4)", "Arcane Explosion (Rank 3)" },
      skip = { "Fireball (Rank 6)" } },
  },
}

-- Professions: skill-line IDs, trainers, and the next step by skill.
D.trainerMaps = { Stormwind = 1453, Elwynn = 1429, Redridge = 1433, Westfall = 1436, ["Loch Modan"] = 1432 }

D.professions = {
  Fishing = {
    skillLine = 356,
    trainers = { { "Arnold Leland", "Stormwind", 55.1, 69.6, "pole and bait from Catherine Leland next to him" },
                 { "Lee Brown", "Elwynn", 47.6, 62.3, "Crystal Lake near Goldshire" },
                 { "Matthew Hooper", "Redridge", 21.5, 51.0, "Lakeshire" } },
    steps = {
      { 1, 20, "Fish any water in Elwynn or Westfall. Skill 20 completes Camping 101: Fishing (Fish Bowl: +8% stats at camp)." },
      { 20, 75, "Keep fishing Elwynn lakes and the Westfall coast. Cook what you catch." },
      { 75, 150, "Journeyman from any fishing trainer at 50+. Fish the Stormwind canals, the Westfall coast or Lake Everstill in Redridge." },
    },
    why = "Fish feed Cooking (food with stat buffs, more healing in Forever), sell for gold, and the Fish Bowl camp buff is one of the strongest.",
  },
  Alchemy = {
    skillLine = 171,
    steps = {
      { 1, 12, "Elixir of Minor Force: Silverleaf.", { 765 } },
      { 12, 55, "Elixir of Minor Defense: Silverleaf + Peacebloom.", { 765, 2447 } },
      { 55, 65, "Minor Mana Potion: Mageroyal + Peacebloom (keep them!).", { 785, 2447 } },
      { 65, 90, "Elixir of Minor Fortitude: 2 Earthroot + Peacebloom.", { 2449, 2447 } },
      { 90, 120, "Elixir of Wisdom: Mageroyal + 2 Briarthorn.", { 785, 2450 } },
      { 120, 150, "Lesser Mana Potion: Mageroyal + Stranglekelp.", { 785, 3820 } },
    },
    note = "Every recipe needs an Empty Vial from a trade-supplies vendor. Skill 20 completes Camping 101: Alchemy (Mana Well at camp).",
  },
  ["First Aid"] = {
    skillLine = 129,
    steps = {
      { 1, 40, "Linen Bandage: 1 Linen Cloth.", { 2589 } },
      { 40, 80, "Heavy Linen Bandage: 2 Linen Cloth.", { 2589 } },
      { 80, 115, "Wool Bandage: 1 Wool Cloth.", { 2592 } },
      { 115, 150, "Heavy Wool Bandage: 2 Wool Cloth.", { 2592 } },
    },
    note = "Bandages heal without mana between fights, and heal 25% more in Forever. Skill 20: First Aid Kit camp object (Stamina).",
  },
  Cooking = {
    skillLine = 185,
    steps = {
      { 1, 50, "Brilliant Smallfish from your fishing.", { 6291 } },
      { 50, 100, "Longjaw Mud Snapper (recipe: Tharynn Bouden, Goldshire).", { 6289 } },
      { 100, 150, "Bristle Whisker Catfish.", { 6308 } },
    },
    note = "Cooking 1 gives the Basic Campfire every camp object needs. Food heals 25% more in Forever and Well Fed buffs add Stamina/Spirit.",
  },
  Herbalism = {
    skillLine = 182,
    steps = {
      { 1, 70, "Peacebloom, Silverleaf, Earthroot, Mageroyal in starting zones." },
      { 70, 115, "Briarthorn, Bruiseweed (100), Stranglekelp (85) on coasts: Darkshore, Loch Modan, Redridge, Wetlands." },
      { 115, 150, "Wild Steelbloom (115), Kingsblood (125): Wetlands, Duskwood, Hillsbrad. Train Expert between 125 and 150." },
    },
    note = "Keep herbs for Alchemy. Skill 20 gives the Incense Candle camp object (Intellect).",
  },
}

-- Items worth keeping, by itemID (profession materials a leveling player meets).
D.keep = {
  [765] = "Alchemy", [2447] = "Alchemy", [2449] = "Alchemy", [785] = "Alchemy", [2450] = "Alchemy",
  [3820] = "Alchemy", [2453] = "Alchemy", [3355] = "Alchemy", [3356] = "Alchemy", [3357] = "Alchemy",
  [3369] = "Alchemy", [3371] = "Alchemy",
  [2589] = "First Aid", [2592] = "First Aid",
  [6291] = "Cooking", [6289] = "Cooking", [6308] = "Cooking", [6303] = "Cooking", [6317] = "Cooking",
  [17020] = "Arcane Brilliance (later)",
}

function D.ZonesFor(level, faction)
  local f = faction == "Alliance" and "A" or (faction == "Horde" and "H" or nil)
  local now, soon = {}, {}
  for _, z in ipairs(D.zones) do
    if not z.f or not f or z.f == f then
      if level >= z.min and level <= z.max - 2 then now[#now + 1] = z
      elseif z.min > level and z.min <= level + 4 then soon[#soon + 1] = z end
    end
  end
  return now, soon
end

function D.DungeonsFor(level, faction)
  local f = faction == "Alliance" and "A" or (faction == "Horde" and "H" or nil)
  local out = {}
  for _, d in ipairs(D.dungeons) do
    if (not d.f or not f or d.f == f) and level >= d.min - 1 and level <= d.max - 2 then out[#out + 1] = d end
  end
  return out
end
