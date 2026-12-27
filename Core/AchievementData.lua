-- The Ashen Banner (WoW: Forever): achievement definitions.
-- Everything here is earned with the guild or by the guild as a whole.

local D = {}
LeafVE.AchData = D

D.CATEGORIES = {
  { 1, "Brotherhood" }, { 2, "Champions" }, { 3, "Dungeons" }, { 4, "Raids" },
  { 5, "War" }, { 6, "Service" }, { 7, "Whole Guild" }, { 8, "Feats" },
}

-------------------------------------------------
-- Dungeons: key, tier, name, last boss (with other spellings).
-- Tier 0 counts as a clear but isn't on any checklist: The Stockade is out of
-- reach for the Horde.
-- The game's own Spelunker challenges override these when it lists them.
-------------------------------------------------
D.DUNGEONS = {
  { "rfc", 1, "Ragefire Chasm", "Taragaman the Hungerer" },
  { "hot", 1, "Hall of Thanes", "Durgen Dirgehammer" },
  { "rol", 1, "Ruins of Lordaeron", "Rath'mael" },
  { "wc", 1, "Wailing Caverns", "Mutanus the Devourer" },
  { "dm", 1, "The Deadmines", "Edwin VanCleef" },
  { "sfk", 1, "Shadowfang Keep", "Archmage Arugal" },
  { "exc", 1, "Excavation Site: Wetlands", "Relic Guardian" },
  { "dal", 2, "City of Dalaran", "Shade of the Archmage" },
  { "stk", 0, "The Stockade", "Bazil Thredd" },
  { "bfd", 2, "Blackfathom Deeps", "Aku'mai" },
  { "gno", 2, "Gnomeregan", "Mekgineer Thermaplugg" },
  { "drc", 2, "The Drowned City", "Min'loth the Serpent" },
  { "smg", 2, "Scarlet Monastery Graveyard", "Bloodmage Thalnos" },
  { "sml", 2, "Scarlet Monastery Library", "Arcanist Doan" },
  { "sma", 2, "Scarlet Monastery Armory", "Herod" },
  { "smc", 2, "Scarlet Monastery Cathedral", "High Inquisitor Whitemane", "Scarlet Commander Mograine", "Mograine and Whitemane" },
  { "rfk", 2, "Razorfen Kraul", "Charlga Razorflank" },
  { "kro", 2, "Krol'dok Stronghold", "Overlord Mugg", "Overseer Mugg" },
  { "rfd", 3, "Razorfen Downs", "Amnennar the Coldbringer" },
  { "uld", 3, "Uldaman", "Archaedas" },
  { "zf", 3, "Zul'Farrak", "Chief Ukorz Sandscalp" },
  { "mar", 3, "Maraudon", "Princess Theradras" },
  { "alc", 3, "Alcaz Prison", "Blazeroar" },
  { "st", 3, "The Temple of Atal'Hakkar", "Shade of Eranikus" },
  { "brd", 3, "Blackrock Depths", "Emperor Dagran Thaurissan" },
  { "bmh", 3, "Blackmaw Hold", "Varrox Bleakhoof" },
  { "lbrs", 3, "Lower Blackrock Spire", "Overlord Wyrmthalak" },
  { "ubrs", 3, "Upper Blackrock Spire", "General Drakkisath" },
  { "sch", 3, "Scholomance", "Darkmaster Gandling" },
  { "stl", 3, "Stratholme Live", "Balnazzar", "Grand Crusader Dathrohan" },
  { "std", 3, "Stratholme Dead", "Baron Rivendare", "Lord Aurius Rivendare" },
  { "dme", 3, "Dire Maul East", "Alzzin the Wildshaper" },
  { "dmn", 3, "Dire Maul North", "King Gordok" },
  { "dmw", 3, "Dire Maul West", "Prince Tortheldrin" },
  { "sha", 3, "The Shaper's Terrace", "Nanaya" },
}

-- The top of each dungeon's level range. Trials only count when nobody in the
-- group is above it, so high-level members can't rush them.
D.TOP = { rfc = 18, hot = 20, rol = 22, wc = 24, dm = 26, sfk = 30, exc = 33, stk = 32, dal = 35, bfd = 32,
  gno = 38, drc = 42, smg = 38, sml = 41, sma = 44, smc = 46, rfk = 38, kro = 47, rfd = 46, uld = 51, zf = 54,
  mar = 55, alc = 55 } -- everything else goes to 60

D.BARROW = { "Chillhowl", "Elder Tangleclaw", "Khalith the Dreadspinner", "Well of Sorrow", "Amethrax",
  "Del'lynar Songwood", "Ravus and Darlissa", "Sonya Darkhallow" }
D.HYJAL = { "Bandalar", "Ancient of Decay", "Time-Lost Battalion", "Sylvestris Dusksong", "Old Gloomlurker",
  "Gharalis the Abyssal", "Kathris the Haunted", "Anara Chillwind", "Elder Minderel", "Tracker Stillwind",
  "Council of Thorns", "Nythus the Dreambound", "The Wild King" }

-- Other spellings seen in guides and older builds.
D.ALIAS = { ["Deepscar Matriarch"] = "Chillhowl", ["Elder Minderei"] = "Elder Minderel",
  ["Nythus the Dreadbound"] = "Nythus the Dreambound" }

-- Guild-first records: last boss of each raid.
D.FIRST_BOSS = { bd = "Sonya Darkhallow", hs = "The Wild King", ony = "Onyxia" }

-------------------------------------------------
-- Achievements
--  count = a running total     set  = how many different entries
--  list  = a checklist         sum  = the whole guild's total
--  need  = other achievements  first = a guild-first record
--  rule  = the fine print shown under the achievement
--  claim = finishing this one first is itself a guild first
-- Achievement numbers are saved and shared: never reuse or renumber them.
-------------------------------------------------
local I = "Interface\\Icons\\"
local function Tiers(tier)
  local steps = {}
  for _, d in ipairs(D.DUNGEONS) do
    if d[2] == tier and d[1] ~= "hot" then
      -- Each faction has its own first dungeon; either one counts.
      if d[1] == "rfc" then table.insert(steps, { "Ragefire Chasm or Hall of Thanes", "rfc", "hot" })
      else table.insert(steps, { d[3], d[1] }) end
    end
  end
  return steps
end
local function Steps(names)
  local steps = {}
  for i, n in ipairs(names) do steps[i] = { n, n } end
  return steps
end

D.LIST = {
  -- Brotherhood
  { id = 101, cat = 3, name = "Under One Banner", desc = "Clear a dungeon in a full guild group.", pts = 5, icon = "INV_BannerPVP_02", count = "clears", goal = 1 },
  { id = 102, cat = 3, name = "Banner Company", desc = "Clear 10 dungeons in full guild groups.", pts = 10, icon = "INV_BannerPVP_02", count = "clears", goal = 10, after = 101 },
  { id = 103, cat = 3, name = "Banner Battalion", desc = "Clear 50 dungeons in full guild groups.", pts = 20, icon = "INV_BannerPVP_01", count = "clears", goal = 50, after = 102 },
  { id = 104, cat = 3, name = "Banner Legion", desc = "Clear 200 dungeons in full guild groups.", pts = 40, icon = "INV_BannerPVP_01", count = "clears", goal = 200, after = 103, title = "the Bannerlord" },
  { id = 105, cat = 3, name = "The First Embers", desc = "Clear every early dungeon in a full guild group.", pts = 15, icon = "INV_Misc_Map_01", list = "clearedIn", steps = Tiers(1) },
  { id = 106, cat = 3, name = "The Spreading Flame", desc = "Clear every mid-level dungeon in a full guild group.", pts = 25, icon = "INV_Misc_Map02", list = "clearedIn", steps = Tiers(2) },
  { id = 107, cat = 3, name = "The Roaring Blaze", desc = "Clear every high-level dungeon in a full guild group.", pts = 40, icon = "INV_Misc_Map03", list = "clearedIn", steps = Tiers(3) },
  { id = 108, cat = 3, name = "Banner Across Azeroth", desc = "Clear every dungeon in Azeroth in full guild groups.", pts = 50, icon = "INV_Misc_Map_01", need = { 105, 106, 107 }, claim = "dung", title = "the Unbroken" },
  { id = 109, cat = 1, name = "Familiar Faces", desc = "Slay bosses alongside 10 different guildmates.", pts = 10, icon = "INV_Misc_GroupLooking", set = "mates", goal = 10 },
  { id = 110, cat = 1, name = "Shoulder to Shoulder", desc = "Slay bosses alongside 25 different guildmates.", pts = 15, icon = "INV_Misc_GroupLooking", set = "mates", goal = 25, after = 109 },
  { id = 111, cat = 1, name = "Everyone Knows Your Name", desc = "Slay bosses alongside 50 different guildmates.", pts = 25, icon = "INV_Misc_GroupLooking", set = "mates", goal = 50, after = 110, title = "Sworn of the Banner" },
  { id = 112, cat = 1, name = "Good Company", desc = "Spend 10 hours grouped with guildmates.", pts = 10, icon = "INV_Misc_PocketWatch_01", count = "hours", goal = 10 },
  { id = 113, cat = 1, name = "Better Company", desc = "Spend 50 hours grouped with guildmates.", pts = 15, icon = "INV_Misc_PocketWatch_01", count = "hours", goal = 50, after = 112 },
  { id = 114, cat = 1, name = "The Best Company", desc = "Spend 200 hours grouped with guildmates.", pts = 25, icon = "INV_Misc_PocketWatch_02", count = "hours", goal = 200, after = 113 },
  { id = 115, cat = 1, name = "Shared Errands", desc = "Complete 50 quests while grouped with guildmates.", pts = 10, icon = "INV_Misc_Note_01", count = "quests", goal = 50 },
  { id = 116, cat = 1, name = "Shared Destiny", desc = "Complete 250 quests while grouped with guildmates.", pts = 20, icon = "INV_Misc_Book_09", count = "quests", goal = 250, after = 115 },
  { id = 117, cat = 1, name = "Kindling", desc = "Gain 5 levels while grouped with guildmates.", pts = 10, icon = "Spell_Fire_FlameTounge", count = "levelsTogether", goal = 5, rule = "level" },
  { id = 118, cat = 1, name = "Rising Together", desc = "Gain 20 levels while grouped with guildmates.", pts = 20, icon = "Spell_Fire_FlameTounge", count = "levelsTogether", goal = 20, after = 117, rule = "level" },
  { id = 119, cat = 1, name = "Forged in Company", desc = "Gain 40 levels while grouped with guildmates.", pts = 40, icon = "Spell_Fire_FlameTounge", count = "levelsTogether", goal = 40, after = 118, title = "the Flameforged", rule = "level" },

  -- Champions
  { id = 201, cat = 2, name = "Crowned in Ash", desc = "Win your level bracket for the week.", pts = 15, icon = "INV_Crown_01", count = "wins", goal = 1 },
  { id = 202, cat = 2, name = "Five Crowns", desc = "Win your level bracket in five different weeks.", pts = 25, icon = "INV_Crown_02", count = "wins", goal = 5, after = 201 },
  { id = 203, cat = 2, name = "The Ember Throne", desc = "Win your level bracket in 15 different weeks.", pts = 40, icon = "INV_Crown_02", count = "wins", goal = 15, after = 202, claim = "throne", title = "Champion of Ash" },
  { id = 204, cat = 2, name = "Undisputed", desc = "Win your level bracket three weeks in a row.", pts = 30, icon = "INV_Misc_Gem_Pearl_05", count = "streak", goal = 3 },
  { id = 205, cat = 2, name = "Ascension", desc = "Win the week in every level bracket as you rise.", pts = 50, icon = "Spell_Fire_Fire", list = "brackets", steps = Steps(LEAFVE_WEEKLY_LEVEL_BRACKETS), title = "the Ascendant" },
  { id = 206, cat = 2, name = "Stoking the Fire", desc = "Earn 750 Ashen Embers in one week.", pts = 10, icon = "Spell_Fire_Fireball", count = "bestWeek", goal = 750 },
  { id = 207, cat = 2, name = "Bonfire", desc = "Earn 2,250 Ashen Embers in one week.", pts = 15, icon = "Spell_Fire_Fireball02", count = "bestWeek", goal = 2250, after = 206 },
  { id = 208, cat = 2, name = "Inferno", desc = "Earn 5,000 Ashen Embers in one week.", pts = 25, icon = "Spell_Fire_Incinerate", count = "bestWeek", goal = 5000, after = 207 },
  { id = 209, cat = 2, name = "Ten Thousand Embers", desc = "Earn 10,000 Ashen Embers in total.", pts = 20, icon = "Spell_Fire_SelfDestruct", count = "embers", goal = 10000 },
  { id = 210, cat = 2, name = "Eternal Flame", desc = "Earn 75,000 Ashen Embers in total.", pts = 40, icon = "Spell_Fire_SelfDestruct", count = "embers", goal = 75000, after = 209, title = "the Eternal Flame" },
  { id = 211, cat = 2, name = "Steady Flame", desc = "Earn 750 Ashen Embers in each of 5 different weeks.", pts = 15, icon = "Spell_Fire_Flare", set = "goodWeeks", goal = 5 },
  { id = 212, cat = 2, name = "It Never Goes Out", desc = "Earn 750 Ashen Embers in each of 20 different weeks.", pts = 30, icon = "Spell_Fire_Flare", set = "goodWeeks", goal = 20, after = 211 },

  -- Trials
  { id = 301, cat = 3, name = "Not One Fell", desc = "Clear a dungeon in a full guild group without a single death.", pts = 10, icon = "Spell_Holy_GuardianSpirit", count = "deathless", goal = 1 },
  { id = 302, cat = 3, name = "No Graves for Us", desc = "Clear 10 different dungeons as a guild group, no deaths.", pts = 30, icon = "Spell_Holy_DivineIntervention", set = "deathlessIn", goal = 10, after = 301 },
  { id = 303, cat = 3, name = "Swift as Embers", desc = "Clear a dungeon in a full guild group in under 30 minutes.", pts = 10, icon = "Ability_Rogue_Sprint", count = "swift", goal = 1 },
  { id = 304, cat = 3, name = "Wildfire", desc = "Clear 10 different dungeons as a guild group, under 30 min.", pts = 25, icon = "Spell_Fire_BurningSpeed", set = "swiftIn", goal = 10, after = 303 },
  { id = 305, cat = 3, name = "Five Trades, One Banner", desc = "Clear a dungeon with five guildmates of five different classes.", pts = 10, icon = "INV_Misc_Coin_01", count = "fiveClass", goal = 1 },
  { id = 306, cat = 3, name = "Every Hand Needed", desc = "Clear 25 dungeons with five guildmates of five different classes.", pts = 20, icon = "INV_Misc_Coin_02", count = "fiveClass", goal = 25, after = 305 },
  { id = 307, cat = 3, name = "Flawless", desc = "High-level dungeon, five classes, no deaths, under 30 min.", pts = 40, icon = "INV_Misc_Gem_Diamond_01", count = "flawless", goal = 1, title = "the Flawless" },
  { id = 308, cat = 3, name = "The Old Crew", desc = "Clear 10 dungeons with the same group of guildmates.", pts = 20, icon = "INV_Misc_Drum_05", count = "crew", goal = 10, rule = "full" },
  { id = 309, cat = 3, name = "Long Night", desc = "Clear 3 dungeons in full guild groups in one day.", pts = 10, icon = "INV_Torch_Lit", count = "dayClears", goal = 3, rule = "full" },
  { id = 310, cat = 3, name = "Burning the Midnight Oil", desc = "Clear 6 dungeons in full guild groups in one day.", pts = 20, icon = "INV_Torch_Lit", count = "dayClears", goal = 6, after = 309, rule = "full" },
  { id = 311, cat = 3, name = "Every Walk of Life", desc = "Clear dungeons with guildmates of 8 different classes.", pts = 15, icon = "INV_Misc_Book_11", set = "classes", goal = 8, rule = "full" },
  { id = 312, cat = 3, name = "Of One Mind", desc = "Clear a dungeon as five guildmates of the same class.", pts = 20, icon = "Spell_Shadow_MindSteal", count = "oneClass", goal = 1, rule = "full" },

  -- Raids: only when everyone in the raid is in the guild
  { id = 401, cat = 4, name = "First Into the Fire", desc = "Defeat a raid boss.", pts = 10, icon = "INV_Misc_Head_Dragon_01", count = "raidBosses", goal = 1 },
  { id = 402, cat = 4, name = "Seasoned Raider", desc = "Defeat 50 raid bosses.", pts = 20, icon = "INV_Misc_Head_Dragon_Black", count = "raidBosses", goal = 50, after = 401 },
  { id = 403, cat = 4, name = "Pillar of the Raid", desc = "Defeat 250 raid bosses.", pts = 40, icon = "INV_Misc_Head_Dragon_Black", count = "raidBosses", goal = 250, after = 402, title = "the Reaper" },
  { id = 404, cat = 4, name = "Banner in the Lair", desc = "Defeat Onyxia.", pts = 20, icon = "INV_Misc_Head_Dragon_01", list = "raidKills", steps = Steps({ "Onyxia" }) },
  { id = 405, cat = 4, name = "Banner in the Deeps", desc = "Defeat every boss of the Barrow Deeps.", pts = 25, icon = "INV_Misc_Key_14", list = "raidKills", steps = Steps(D.BARROW) },
  { id = 406, cat = 4, name = "Banner on the Summit", desc = "Defeat every boss of Hyjal Summit.", pts = 30, icon = "INV_Misc_Herb_07", list = "raidKills", steps = Steps(D.HYJAL) },
  { id = 407, cat = 4, name = "Conquerors of Ash", desc = "Conquer Onyxia's Lair, the Barrow Deeps and Hyjal Summit.", pts = 50, icon = "INV_Crown_01", need = { 404, 405, 406 }, title = "the Conqueror" },
  { id = 408, cat = 4, name = "All Still Standing", desc = "Defeat a raid boss with no deaths in the fight.", pts = 15, icon = "Spell_Holy_PrayerOfHealing", count = "cleanBosses", goal = 1 },
  { id = 409, cat = 4, name = "Unscathed", desc = "Defeat 25 raid bosses with no deaths in the fight.", pts = 30, icon = "Spell_Holy_PrayerOfHealing02", count = "cleanBosses", goal = 25, after = 408 },
  { id = 410, cat = 4, name = "The Deeps, Untouched", desc = "Defeat each Barrow Deeps boss with no deaths in the fight.", pts = 30, icon = "Spell_Holy_GuardianSpirit", list = "cleanKills", steps = Steps(D.BARROW) },
  { id = 411, cat = 4, name = "The Summit, Untouched", desc = "Defeat each Hyjal Summit boss with no deaths in the fight.", pts = 40, icon = "Spell_Holy_GuardianSpirit", list = "cleanKills", steps = Steps(D.HYJAL), title = "the Untouched" },
  { id = 412, cat = 4, name = "One Night in the Deeps", desc = "Defeat all 8 Barrow Deeps bosses within 4 hours.", pts = 30, icon = "INV_Misc_PocketWatch_01", count = "nightBD", goal = 1 },
  { id = 413, cat = 4, name = "One Night on the Summit", desc = "Defeat all 13 Hyjal Summit bosses within 5 hours.", pts = 40, icon = "INV_Misc_PocketWatch_02", count = "nightHS", goal = 1 },
  { id = 414, cat = 4, name = "Never Say Die", desc = "Defeat a raid boss after 10 failed attempts at it.", pts = 20, icon = "Spell_Holy_Resurrection", count = "persist", goal = 1 },
  { id = 415, cat = 4, name = "Twenty Strong", desc = "Defeat a Hyjal Summit boss with 20 guildmates in the raid.", pts = 15, icon = "INV_Misc_GroupLooking", count = "twenty", goal = 1 },
  { id = 416, cat = 4, name = "Forty Strong", desc = "Defeat Onyxia with 40 guildmates in the raid.", pts = 30, icon = "INV_Misc_GroupLooking", count = "forty", goal = 1 },
  { id = 417, cat = 4, name = "Same Time Next Week", desc = "Defeat raid bosses 4 weeks in a row.", pts = 15, icon = "INV_Misc_Note_02", count = "raidStreak", goal = 4 },
  { id = 418, cat = 4, name = "Clockwork", desc = "Defeat raid bosses 12 weeks in a row.", pts = 30, icon = "INV_Misc_Note_02", count = "raidStreak", goal = 12, after = 417 },
  { id = 419, cat = 4, name = "War Council", desc = "Defeat raid bosses alongside 40 different guildmates.", pts = 20, icon = "INV_BannerPVP_02", set = "raidMates", goal = 40 },

  -- War
  { id = 501, cat = 5, name = "Blood and Banner", desc = "Earn 100 honorable kills grouped with guildmates.", pts = 10, icon = "INV_Sword_27", count = "honor", goal = 100 },
  { id = 502, cat = 5, name = "Warband", desc = "Earn 1,000 honorable kills grouped with guildmates.", pts = 20, icon = "INV_Sword_48", count = "honor", goal = 1000, after = 501 },
  { id = 503, cat = 5, name = "The Ashen Tide", desc = "Earn 10,000 honorable kills grouped with guildmates.", pts = 40, icon = "Ability_Warrior_BattleShout", count = "honor", goal = 10000, after = 502, title = "the Warbringer" },
  { id = 504, cat = 5, name = "Day of Reckoning", desc = "Earn 50 honorable kills with guildmates in one day.", pts = 15, icon = "Ability_Warrior_Rampage", count = "honorDay", goal = 50 },
  { id = 505, cat = 5, name = "Banner Over the Field", desc = "Win a battleground with at least 4 guildmates.", pts = 10, icon = "INV_BannerPVP_01", count = "bgWins", goal = 1, rule = "bg" },
  { id = 506, cat = 5, name = "Field Command", desc = "Win 25 battlegrounds with at least 4 guildmates.", pts = 20, icon = "INV_BannerPVP_01", count = "bgWins", goal = 25, after = 505, rule = "bg" },
  { id = 507, cat = 5, name = "Warhost", desc = "Win 100 battlegrounds with at least 4 guildmates.", pts = 40, icon = "INV_BannerPVP_02", count = "bgWins", goal = 100, after = 506, title = "Marshal of the Warhost", rule = "bg" },
  { id = 508, cat = 5, name = "Every Battlefield", desc = "Win 4 different battlegrounds with at least 4 guildmates.", pts = 25, icon = "INV_Misc_Map_01", set = "bgIn", goal = 4, rule = "bg" },
  { id = 509, cat = 5, name = "No Quarter", desc = "Earn 200 honorable kills with guildmates in one day.", pts = 25, icon = "Ability_Warrior_Rampage", count = "honorDay", goal = 200, after = 504 },

  -- Service
  { id = 601, cat = 6, name = "Well Regarded", desc = "Receive shoutouts from 5 different guildmates.", pts = 10, icon = "INV_Misc_Ribbon_01", set = "shoutFrom", goal = 5 },
  { id = 602, cat = 6, name = "Heart of the Banner", desc = "Receive shoutouts from 25 different guildmates.", pts = 30, icon = "INV_ValentinesCard01", set = "shoutFrom", goal = 25, after = 601, title = "Heart of the Banner" },
  { id = 603, cat = 6, name = "Credit Where Due", desc = "Give shoutouts to 10 different guildmates.", pts = 10, icon = "INV_Letter_15", set = "shoutTo", goal = 10 },
  { id = 604, cat = 6, name = "Voice of the Banner", desc = "Give shoutouts to 30 different guildmates.", pts = 20, icon = "INV_Letter_15", set = "shoutTo", goal = 30, after = 603 },
  { id = 605, cat = 6, name = "Helping Hand", desc = "Clear 5 dungeons with a guildmate 10 or more levels below.", pts = 10, icon = "Spell_Holy_LayOnHands", count = "guided", goal = 5 },
  { id = 606, cat = 6, name = "Mentor", desc = "Clear 25 dungeons with a guildmate 10 or more levels below.", pts = 20, icon = "Spell_Holy_LayOnHands", count = "guided", goal = 25, after = 605 },
  { id = 607, cat = 6, name = "Keeper of the Flame", desc = "Guide 15 different lower-level guildmates through dungeons.", pts = 30, icon = "Spell_Fire_Fire", set = "pupils", goal = 15, title = "Keeper of the Flame" },
  { id = 608, cat = 6, name = "Warm Welcome", desc = "Clear a dungeon with someone who joined in the last 7 days.", pts = 10, icon = "INV_Misc_Gift_02", set = "welcomed", goal = 1, rule = "welcome" },
  { id = 609, cat = 6, name = "The Door Is Open", desc = "Clear dungeons with 10 different new members.", pts = 25, icon = "INV_Misc_Gift_03", set = "welcomed", goal = 10, after = 608, rule = "welcome" },

  -- Whole guild: every member's own total, added together
  { id = 701, cat = 7, name = "A Thousand Blows", desc = "Together, earn 1,000 dungeon boss kills with guildmates.", pts = 10, icon = "INV_Hammer_16", sum = "gb", goal = 1000 },
  { id = 702, cat = 7, name = "Ten Thousand Blows", desc = "Together, earn 10,000 dungeon boss kills with guildmates.", pts = 25, icon = "INV_Hammer_20", sum = "gb", goal = 10000, after = 701 },
  { id = 703, cat = 7, name = "The Raid Machine", desc = "Together, earn 2,500 raid boss kills with the guild.", pts = 25, icon = "INV_Misc_Head_Dragon_Black", sum = "rb", goal = 2500 },
  { id = 704, cat = 7, name = "Errands of an Army", desc = "Together, complete 5,000 quests with guildmates.", pts = 15, icon = "INV_Scroll_03", sum = "gq", goal = 5000 },
  { id = 705, cat = 7, name = "Our War", desc = "Together, earn 25,000 honorable kills with guildmates.", pts = 20, icon = "INV_Axe_09", sum = "hk", goal = 25000 },
  { id = 706, cat = 7, name = "Quarter Million Embers", desc = "Together, earn 250,000 Ashen Embers.", pts = 20, icon = "Spell_Fire_Volcano", sum = "life", goal = 250000 },
  { id = 707, cat = 7, name = "A Million Embers", desc = "Together, earn 1,000,000 Ashen Embers.", pts = 40, icon = "Spell_Fire_Volcano", sum = "life", goal = 1000000, after = 706 },
  { id = 710, cat = 7, name = "Raised From Embers", desc = "Together, gain 500 levels as members of the guild.", pts = 15, icon = "Spell_Holy_BlessingOfStrength", sum = "lv", goal = 500 },
  { id = 711, cat = 7, name = "A Rising Tide", desc = "Together, gain 2,500 levels as members of the guild.", pts = 30, icon = "Spell_Holy_GreaterBlessingofKings", sum = "lv", goal = 2500, after = 710 },
  { id = 712, cat = 7, name = "Homegrown", desc = "Have 5 members earn the badge Grew With The Banner.", pts = 20, icon = "INV_Misc_Herb_07", sum = "hg", goal = 5 },
  { id = 713, cat = 7, name = "An Army We Raised", desc = "Have 25 members earn the badge Grew With The Banner.", pts = 40, icon = "INV_Misc_Herb_07", sum = "hg", goal = 25, after = 712 },
  { id = 714, cat = 7, name = "One Banner, Many Roads", desc = "Together, earn 1,000 dungeon clears in full guild groups.", pts = 25, icon = "INV_Misc_Map_01", sum = "fc", goal = 1000 },

  { id = 715, cat = 7, name = "The Pyre Ablaze", desc = "Together, reach the monthly goal of the Pyre.", pts = 25, icon = "Spell_Fire_Volcano", sum = "pyre", goal = 1 },

  -- Feats: one-time honors, no points
  { id = 801, cat = 8, name = "Guild First: Onyxia", desc = "Take part in the first Onyxia kill by an all-guild raid.", pts = 0, icon = "INV_Misc_Head_Dragon_01", first = "ony" },
  { id = 802, cat = 8, name = "Guild First: Barrow Deeps", desc = "Take part in the first all-guild kill of Sonya Darkhallow.", pts = 0, icon = "INV_Misc_Key_14", first = "bd" },
  { id = 803, cat = 8, name = "Guild First: Hyjal Summit", desc = "Take part in the first all-guild kill of The Wild King.", pts = 0, icon = "INV_Misc_Herb_07", first = "hs" },
  { id = 806, cat = 8, name = "Guild First: Flawless", desc = "Be in the first group to earn Flawless.", pts = 0, icon = "INV_Misc_Gem_Diamond_01", first = "flaw" },
  { id = 807, cat = 8, name = "Guild First: One Night on the Summit", desc = "Be in the first raid to clear Hyjal Summit within 5 hours.", pts = 0, icon = "INV_Misc_PocketWatch_02", first = "night" },
  { id = 808, cat = 8, name = "Guild First: Every Dungeon", desc = "Be the first to earn Banner Across Azeroth.", pts = 0, icon = "INV_Misc_Map_01", first = "dung" },
  { id = 809, cat = 8, name = "Guild First: The Ember Throne", desc = "Be the first to win 15 different weeks.", pts = 0, icon = "INV_Crown_02", first = "throne" },
}

-- The fine print, shown with each achievement.
D.RULES = {
  full = "Everyone in the group must be in the guild, at least five of you, from start to finish.",
  trial = "Full guild group only, and nobody above the dungeon's level range.",
  raid = "Everyone in the raid must be in the guild, from the pull to the kill.",
  level = "Counts levels gained since the addon was installed.",
  bg = "Counts wins where at least 4 guildmates are on your team when it ends.",
  welcome = "Counts members who joined while your addon was running.",
  day = "Awarded once the record has stood for a day.",
}

D.BY_ID = {}
for _, a in ipairs(D.LIST) do
  if not a.rule then
    if a.cat == 4 then a.rule = "raid"
    elseif a.first then a.rule = "day"
    elseif a.id >= 301 and a.id <= 307 then a.rule = "trial"
    elseif a.id >= 101 and a.id <= 108 then a.rule = "full" end
  end
  a.icon = I .. a.icon
  D.BY_ID[a.id] = a
end
