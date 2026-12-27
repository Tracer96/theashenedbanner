-- The Ashen Banner (WoW: Forever): achievement tracking, records and sharing.
--
-- Messages (guild channel):
--  AE2:<id>:<time>                          I just earned this
--  AB2:<title id>:<part>:<parts>:<id>-<day>,...   everything I've earned
--  GFQ2:<hash>                              compare guild-first records
--  GF2:<key>:<time>:<holder>                one guild-first record
--  GV:<member>  /  GVA                      an officer vouches / received
-- The 2 marks the rules from alpha 6 on, so older versions aren't mixed in.

local D = LeafVE.AchData
local A = {}
LeafVE.Ach = A
local Now = LeafVE_Clock.Now

A.SWIFT = 30 * 60
A.RULES = 2
A.WIPES = 10
A.NEW_MEMBER = 7 * 86400
A.GREW_FROM, A.GREW_TO = 15, 60
A.GAP = 30 * 60          -- away longer than this and a dungeon run starts over
A.CONFIRM = 86400        -- a guild first is only awarded once it has stood a day
A.SAME_KILL = 120        -- everyone in the same raid logs the kill within this
A.EPOCH = 1793750400     -- November 4, 2026: nothing can be earned before launch

local later, dirty = {}, true

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.ach) ~= "table" then db.ach = {} end
  local a = db.ach
  for _, k in ipairs({ "done", "count", "sets", "book", "firsts", "mine", "wins", "honorDay",
    "wipes", "raidLog", "raidWeeks", "dayClears", "crews", "seen", "vouch", "log" }) do
    if type(a[k]) ~= "table" then a[k] = {} end
  end
  -- Raids and trials used to count with outsiders or high-level help, so
  -- anything earned under those rules starts again.
  if (a.rules or 1) < A.RULES then
    a.rules = A.RULES
    for id = 301, 307 do a.done[id] = nil end
    for id = 401, 409 do a.done[id] = nil end
    for _, id in ipairs({ 708, 709, 801, 802, 803, 804, 805 }) do a.done[id] = nil end
    for _, k in ipairs({ "deathless", "swift", "fiveClass", "flawless", "raidBosses", "cleanBosses" }) do a.count[k] = nil end
    for _, k in ipairs({ "deathlessIn", "swiftIn", "raidKills" }) do a.sets[k] = nil end
    a.firsts, a.mine, a.book, a.run = {}, {}, {}, nil
    if a.title and not a.done[a.title] then a.title = nil end
  end
  return a, db
end
A.DB = DB

local function Bump(key, n) local c = DB().count c[key] = (c[key] or 0) + (n or 1) dirty = true end
local function Mark(set, key)
  local s = DB().sets
  s[set] = s[set] or {}
  if key and not s[set][key] then
    s[set][key] = Now()
    dirty = true
  end
end
local function Size(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-- Boss names differ slightly between game data and guides ("Bandalar" and
-- "Bandalar, the Summit Guardian"), so a match on the start is enough.
local function Plain(s)
  s = string.gsub(string.lower(s or ""), "[^%a]", "")
  return (string.gsub(s, "^the", ""))
end
local function SameBoss(a, b)
  a, b = Plain(a), Plain(b)
  if #a < 5 or #b < 5 then return a == b and a ~= "" end
  return string.sub(a, 1, #b) == b or string.sub(b, 1, #a) == a
end

-- The checklist name of a raid boss, from any of its known spellings.
local RAIDS = { ony = { "Onyxia" }, bd = D.BARROW, hs = D.HYJAL }
function A.RaidBoss(name)
  for other, boss in pairs(D.ALIAS) do
    if SameBoss(name, other) then return boss, "alias" end
  end
  for raid, list in pairs(RAIDS) do
    for _, boss in ipairs(list) do
      if SameBoss(name, boss) then return boss, raid end
    end
  end
end

-- Tries the game's own IDs first, then the fight's name, then each boss in it.
local function KnownRaidBoss(key, name, ids, names)
  local known = A.raidIDs or {}
  local boss = known["enc" .. string.match(key, "%d*$")]
  for _, id in ipairs(ids or {}) do boss = boss or known["npc" .. id] end
  boss = boss or A.RaidBoss(name)
  for _, n in ipairs(names or {}) do boss = boss or A.RaidBoss(n) end
  -- "Ravus and Darlissa" may be listed either way round, or one at a time.
  if not boss then
    for _, n in ipairs(names or {}) do
      if SameBoss(n, "Ravus") or SameBoss(n, "Darlissa") then boss = "Ravus and Darlissa" end
    end
    if string.find(name, "Darlissa") then boss = "Ravus and Darlissa" end
  end
  return boss
end

-------------------------------------------------
-- Which boss ends which dungeon
-------------------------------------------------
-- The game's own "Spelunker" challenges list the last boss of every dungeon.
-- Reading them keeps this right through hotfixes and boss renames.
function A.ReadGameList()
  A.enders, A.raidIDs = {}, {}
  if type(GetCategoryList) ~= "function" then return end
  pcall(function()
    for _, cat in ipairs(GetCategoryList() or {}) do
      for i = 1, GetCategoryNumAchievements(cat, true) or 0 do
        local id, name = GetAchievementInfo(cat, i)
        if id and name and not LeafVE.Secret(name) then
          local dungeons = string.find(name, "Spelunker")
          for c = 1, GetAchievementNumCriteria(id) or 0 do
            local text, kind, _, _, _, _, _, asset = GetAchievementCriteriaInfo(id, c)
            if text and asset and not LeafVE.Secret(text) and not LeafVE.Secret(asset) then
              local boss = A.RaidBoss(text)
              if boss and (kind == 0 or kind == 165) then A.raidIDs[(kind == 0 and "npc" or "enc") .. asset] = boss end
              for _, d in ipairs(dungeons and D.DUNGEONS or {}) do
                if SameBoss(text, d[3]) or SameBoss(text, d[4]) then
                  A.enders[(kind == 0 and "npc" or "enc") .. asset] = d[1]
                end
              end
            end
          end
        end
      end
    end
  end)
end

function A.DungeonEnded(key, name, ids)
  local enders = A.enders or {}
  local hit = enders["enc" .. string.match(key, "%d*$")]
  for _, id in ipairs(ids or {}) do hit = hit or enders["npc" .. id] end
  if hit then return hit end
  for _, d in ipairs(D.DUNGEONS) do
    for i = 4, #d do
      if SameBoss(name, d[i]) then return d[1] end
    end
  end
end

local TIER = {}
for _, d in ipairs(D.DUNGEONS) do TIER[d[1]] = d[2] end

-------------------------------------------------
-- The current run: time, bosses and deaths. Saved, so /reload or a
-- disconnect doesn't lose it.
-------------------------------------------------
local fallen, fightDeaths, fight, strange = {}, 0, nil, 0

local function Units()
  local list = LeafVE.OtherUnits()
  table.insert(list, 1, "player")
  return list
end

function A.Watch()
  local a = DB()
  local inside, kind = IsInInstance()
  local now = Now()
  if inside and (kind == "party" or kind == "raid") then
    local id = select(8, GetInstanceInfo())
    local r = a.run
    if not r or r.id ~= id or now - r.seen > A.GAP then
      r = { id = id, at = now, deaths = 0, bosses = 0, top = 0, met = {} }
      a.run = r
      fallen = {}
    end
    r.seen = now
    -- Three looks in a row, so someone still loading in isn't taken for an outsider.
    local _, _, outsider = LeafVE.GroupCheck()
    strange = outsider and strange + 1 or 0
    if strange >= 3 then
      if r.bosses > 0 then r.outsider = r.outsider or outsider end
      if fight then fight.outsider = fight.outsider or outsider end
    end
    for _, unit in ipairs(Units()) do
      local dead = UnitExists(unit) and UnitIsDeadOrGhost(unit)
      if not LeafVE.Secret(dead) then
        dead = dead and true or false
        local guid = UnitGUID(unit)
        if guid and not LeafVE.Secret(guid) then
          if dead and not fallen[guid] then
            r.deaths = r.deaths + 1
            fightDeaths = fightDeaths + 1
          end
          fallen[guid] = dead or nil
          -- The level each member arrived at: gaining one inside is fine.
          local level = not r.met[guid] and UnitLevel(unit) or 0
          if not LeafVE.Secret(level) and level > 0 then
            r.met[guid] = true
            r.top = math.max(r.top, level)
          end
        end
      end
    end
  elseif a.run and (a.run.finished or now - a.run.seen > A.GAP) then
    a.run = nil
  end
end

local function Classes()
  local seen, n = {}, 0
  for i, unit in ipairs(Units()) do
    local _, class = UnitClass(unit)
    if class and not LeafVE.Secret(class) then
      if not seen[class] then n = n + 1 end
      seen[class] = true
      if i > 1 then Mark("classes", class) end
    end
  end
  return n
end

-- What happened to the last few bosses, for /ashen check and the chat line.
local function Log(name, counted, why)
  local log = DB().log
  table.insert(log, 1, { name = name, ok = counted, why = why, at = Now() })
  while #log > 10 do table.remove(log) end
  LeafVE.Print(name .. (counted and " counts for guild achievements" or " doesn't count for guild achievements") .. (why and ": " .. why or "") .. ".")
end

-------------------------------------------------
-- What counts
-------------------------------------------------
local function DungeonDone(dungeon, name, guildies)
  local a = DB()
  local r = a.run
  -- Two bosses in one run, so zoning in for the last kill earns nothing.
  if not r or r.finished or r.bosses < 2 then return end
  r.finished = true

  local myLevel, guided = UnitLevel("player"), false
  for _, g in ipairs(guildies) do
    local m = LeafVE.Member(g)
    if m and m.level > 0 and m.level <= myLevel - 10 then
      Mark("pupils", m.guid or g)
      guided = true
    end
    local joined = m and m.guid and a.seen[m.guid] or 0
    if joined > 0 and Now() - joined < A.NEW_MEMBER then Mark("welcomed", m.guid) end
  end
  if guided then Bump("guided") end

  local total, inGuild, outsider = LeafVE.GroupCheck()
  outsider = r.outsider or outsider
  if outsider then return Log(name, false, outsider .. " isn't in the guild") end
  if total < 5 or inGuild < total then return Log(name, false, "it takes a full group of five guildmates") end

  Bump("clears")
  Mark("clearedIn", dungeon)
  local day, today = a.dayClears, LeafVE.DayKey()
  if day.day ~= today then day.day, day.n = today, 0 end
  day.n = day.n + 1
  day.best = math.max(day.best or 0, day.n)
  local crew = {}
  for _, unit in ipairs(Units()) do
    local guid = UnitGUID(unit)
    if guid and not LeafVE.Secret(guid) then table.insert(crew, guid) end
  end
  table.sort(crew)
  crew = table.concat(crew, ",")
  a.crews[crew] = (a.crews[crew] or 0) + 1
  a.count.crew = math.max(a.count.crew or 0, a.crews[crew])
  local classes = Classes()
  if classes == 1 then Bump("oneClass") end

  -- Trials
  local took, notes = Now() - r.at, {}
  if r.top > (D.TOP[dungeon] or 60) then
    return Log(name, true, "but not for trials, a level " .. r.top .. " is above its range")
  end
  local clean, swift, five = r.deaths == 0, took < A.SWIFT, classes >= 5
  if clean then Bump("deathless") Mark("deathlessIn", dungeon) table.insert(notes, "no deaths") end
  if swift then Bump("swift") Mark("swiftIn", dungeon) end
  if five then Bump("fiveClass") table.insert(notes, "five classes") end
  table.insert(notes, math.floor(took / 60) .. " minutes")
  if clean and swift and five and TIER[dungeon] == 3 then
    Bump("flawless")
    A.Claim("flaw", LeafVE.Me() or "?")
  end
  Log(name, true, table.concat(notes, ", "))
end

-- Every boss on the list, each last beaten within this many hours of the others.
local function OneNight(list, hours)
  local log, first, last = DB().raidLog, nil, nil
  for _, boss in ipairs(list) do
    local at = log[boss]
    if not at then return false end
    first, last = math.min(first or at, at), math.max(last or at, at)
  end
  return last - first <= hours * 3600
end

local function RaidBoss(key, name, guildies, ids, names)
  local a = DB()
  local total, inGuild, outsider = LeafVE.GroupCheck()
  local f = fight and fight.key == key and fight or nil
  outsider = f and f.outsider or outsider
  if outsider then return Log(name, false, outsider .. " isn't in the guild") end
  if total < 2 or inGuild < total then return Log(name, false, "the raid wasn't all guild") end
  local boss = KnownRaidBoss(key, name, ids, names)

  Bump("raidBosses")
  LeafVE.Fire("GUILD_RAID_BOSS")
  for _, g in ipairs(guildies) do
    local m = LeafVE.Member(g)
    Mark("mates", m and m.guid or g)
    Mark("raidMates", m and m.guid or g)
  end
  a.raidWeeks[LeafVE.WeekKey()] = true
  local clean = f and fightDeaths == 0
  if clean then Bump("cleanBosses") end
  if (a.wipes[key] or 0) >= A.WIPES then Bump("persist") end
  a.wipes[key] = nil
  if boss then
    Mark("raidKills", boss)
    if clean then Mark("cleanKills", boss) end
    a.raidLog[boss] = Now()
    local _, raid = A.RaidBoss(boss)
    if raid == "hs" and inGuild >= 20 then a.count.twenty = 1 end
    if raid == "ony" and inGuild >= 40 then a.count.forty = 1 end
    if raid == "bd" and OneNight(D.BARROW, 4) then a.count.nightBD = 1 end
    if raid == "hs" and OneNight(D.HYJAL, 5) then
      a.count.nightHS = 1
      A.Claim("night", LeafVE.Me() or "?")
    end
    if D.FIRST_BOSS[raid] == boss then A.Claim(raid, LeafVE.Me() or "?") end
  end
  dirty = true
  Log(name, true, inGuild .. " guildmates" .. (clean and ", no deaths" or "") .. (boss and "" or ", but it isn't on a checklist"))
end

function A.OnBoss(key, name, isRaid, ids, names)
  A.Watch() -- catch a death in the last second
  local a = DB()
  local guildies = LeafVE.GroupGuildies()
  if a.run then
    a.run.bosses = a.run.bosses + 1
    a.run.outsider = a.run.outsider or select(3, LeafVE.GroupCheck())
  end
  if #guildies > 0 then
    if isRaid then
      RaidBoss(key, name, guildies, ids, names)
    else
      for _, g in ipairs(guildies) do
        local m = LeafVE.Member(g)
        Mark("mates", m and m.guid or g)
      end
      Bump("dungeonBosses")
      local dungeon = A.DungeonEnded(key, name, ids)
      if dungeon then DungeonDone(dungeon, name, guildies) end
    end
  end
  fight = nil
end

function A.OnWipe(key, _, isRaid)
  local outsider = fight and fight.outsider or select(3, LeafVE.GroupCheck())
  if isRaid and not outsider and #(LeafVE.GroupGuildies()) > 0 then
    local w = DB().wipes
    w[key] = (w[key] or 0) + 1
  end
  fight = nil
end

-------------------------------------------------
-- Levels gained as a member of this guild
-------------------------------------------------
-- The level this character was at when it joined, or when the addon first saw
-- it here. Leaving the guild ends the record; joining again starts a new one.
local outside = 0
function A.WatchOrigin()
  if not IsInGuild() then
    outside = outside + 1
    if outside >= 60 then DB().origin = nil end
    return
  end
  outside = 0
  local guild, level = GetGuildInfo("player"), UnitLevel("player")
  if not guild or LeafVE.Secret(guild) or not level or level < 1 then return end
  local a = DB()
  if not a.origin or a.origin.guild ~= guild then
    a.origin = { guild = guild, level = level, at = Now() }
    dirty = true
  end
end

function A.LevelsGained()
  local o = DB().origin
  return o and math.max(0, UnitLevel("player") - o.level) or 0
end

-- Grew With The Banner: joined at 15 or below and still here at 60.
function A.Grew()
  local o = DB().origin
  return o and (o.level <= A.GREW_FROM or o.vouched) and true or false
end

function A.OnLevel()
  if #(LeafVE.GroupGuildies()) > 0 then Bump("levelsTogether") end
  dirty = true
  LeafVE.Fire("POINTS")
end

-- Members who levelled before the addon existed: an officer can vouch that
-- they joined at 15 or below. It is sent again until that member's addon has it.
function A.Vouch(name)
  local me, m = LeafVE.Member(LeafVE.Me() or ""), LeafVE.Member(name)
  if not me or me.rankIndex > 1 then return LeafVE.Print("Only the top two guild ranks can vouch for someone.") end
  if not m then return LeafVE.Print((name ~= "" and name or "That player") .. " isn't in the guild.") end
  if LeafVE.SamePlayer(m.name, me.name) then
    if DB().origin then DB().origin.vouched = me.name end
    LeafVE.Fire("POINTS")
  else
    DB().vouch[m.name] = Now()
    A.vouchAt = 0
  end
  LeafVE.Print("You vouched that " .. m.name .. " joined at level " .. A.GREW_FROM .. " or below."
    .. (m.online and "" or " They'll get it when you're next online together."))
end

local function SendVouches()
  for name in pairs(DB().vouch) do
    local m = LeafVE.Member(name)
    if not m then DB().vouch[name] = nil
    elseif m.online then LeafVE_SendAddonMessage("LeafVE", "GV:" .. name, "GUILD") end
  end
end

-------------------------------------------------
-- New members, as they appear on the roster
-------------------------------------------------
local settled
function A.WatchRoster()
  local a, now = DB(), Now()
  -- Everyone on the first full list was already here, and so was anyone who
  -- turned up while this character was away for more than a week.
  settled = settled or GetTime() + 60
  local old = not a.seenAt or now - a.seenAt > A.NEW_MEMBER 
  for _, m in ipairs(LeafVE.roster.list) do
    if m.guid and not a.seen[m.guid] then a.seen[m.guid] = old and 0 or now end
  end
  if GetTime() >= settled then a.seenAt = now end
end
LeafVE.On("ROSTER", A.WatchRoster)

LeafVE.On("BATTLEGROUND", function(won, mates, map)
  if not won or mates < 4 then return end
  Bump("bgWins")
  if map then Mark("bgIn", map) end
end)
LeafVE.On("BOSS_WIPE", A.OnWipe)
LeafVE.On("BOSS_START", function(key) fightDeaths, strange = 0, 0 fight = { key = key, outsider = select(3, LeafVE.GroupCheck()) } end)
LeafVE.On("BOSS_DOWN", A.OnBoss)
LeafVE.On("HONOR_KILLS", function(kills)
  if #(LeafVE.GroupGuildies()) == 0 then return end
  local h, today = DB().honorDay, LeafVE.DayKey()
  if h.day ~= today then h.day, h.n = today, 0 end
  h.n = h.n + kills
  h.best = math.max(h.best or 0, h.n)
  dirty = true
end)
LeafVE.On("SHOUT", function(way, name)
  local m = LeafVE.Member(name)
  Mark(way == "from" and "shoutFrom" or "shoutTo", m and m.guid or name)
end)
for _, e in ipairs({ "POINTS", "BOARD", "ROSTER", "RESULT", "PYRE" }) do LeafVE.On(e, function() dirty = true end) end

-- The longest run of back-to-back weeks in a list of week keys.
local function Streak(list)
  table.sort(list)
  local best, run, last = 0, 0, nil
  for _, wk in ipairs(list) do
    run = last and PreviousWeekKey(LeafVE:GetWeekEndTS(wk) - 86400) == last and run + 1 or 1
    best, last = math.max(best, run), wk
  end
  return best
end

-- Weekly wins are read from the confirmed results, never from a live board.
local function ReadWins()
  local a, me = DB(), LeafVE.Me()
  for wk, result in pairs((LeafVE.EnsureDB().weekSync or {}).sealed or {}) do
    a.wins[wk] = nil
    for _, e in ipairs(result.entries) do
      if LeafVE.SamePlayer(e.name, me) then a.wins[wk] = e.bracket end
    end
  end
  a.sets.brackets = a.sets.brackets or {}
  local list = {}
  for wk, bracket in pairs(a.wins) do
    a.sets.brackets[bracket] = a.sets.brackets[bracket] or Now()
    table.insert(list, wk)
  end
  a.count.wins, a.count.streak = #list, Streak(list)
end

local function ReadWeeks()
  local a, list = DB(), {}
  for wk in pairs(a.raidWeeks) do table.insert(list, wk) end
  a.count.raidStreak = Streak(list)
  local w, wk = LeafVE.MyWeek(), LeafVE.WeekKey()
  if w.L + w.G + w.S >= 750 then Mark("goodWeeks", wk) end
end

-------------------------------------------------
-- Progress
-------------------------------------------------
local function Count(key)
  local a, db = DB()
  if key == "hours" then return db.tally.guildHours or 0 end
  if key == "honor" then return db.tally.guildHonorKills or 0 end
  if key == "honorDay" then return a.honorDay.best or 0 end
  if key == "dayClears" then return a.dayClears.best or 0 end
  if key == "quests" then return Size(db.quests) end
  if key == "embers" then return (db.life.L or 0) + (db.life.G or 0) + (db.life.S or 0) end
  if key == "bestWeek" then
    local w = LeafVE.MyWeek()
    a.count.bestWeek = math.max(a.count.bestWeek or 0, w.L + w.G + w.S)
  end
  return a.count[key] or 0
end

-- This character's share of the whole-guild goals, sent with the leaderboard.
function A.Shares()
  return Count("dungeonBosses"), Count("raidBosses"), Count("quests"), Count("honor"),
    Count("clears"), A.LevelsGained(), A.Grew() and UnitLevel("player") >= A.GREW_TO and 1 or 0
end

function A.GuildTotal(key)
  if key == "pyre" then return LeafVE.Pyre.Won() end
  local n = 0
  -- Members who have since left still count: they helped build it.
  for _, rec in pairs(LeafVE.EnsureDB().members) do n = n + (rec[key] or 0) end
  return key == "life" and math.floor(n / 100) or n
end

-- Returns how far along an achievement is: have, need, checklist
function A.Progress(def)
  local a = DB()
  if def.count then return math.min(Count(def.count), def.goal), def.goal end
  if def.set then return math.min(Size(a.sets[def.set]), def.goal), def.goal end
  if def.sum then
    if a.firsts["g" .. def.id] then return def.goal, def.goal end
    return math.min(A.GuildTotal(def.sum), def.goal), def.goal
  end
  if def.list or def.need then
    local out, have = {}, 0
    if def.list then
      local got = a.sets[def.list] or {}
      for i, s in ipairs(def.steps) do
        local ok = (got[s[2]] or s[3] and got[s[3]]) and true or false
        out[i] = { s[1], ok }
        if ok then have = have + 1 end
      end
    else
      for i, id in ipairs(def.need) do
        out[i] = { D.BY_ID[id].name, a.done[id] ~= nil }
        if out[i][2] then have = have + 1 end
      end
    end
    return have, #out, out
  end
  -- Guild firsts
  local key = def.first
  local rec, mine = a.firsts[key], a.mine[key]
  local held = rec and mine and mine - rec.at <= A.SAME_KILL and Now() - rec.at >= A.CONFIRM
  return held and 1 or 0, 1, nil, rec
end

function A.Points(done)
  local n = 0
  for id in pairs(done or DB().done) do n = n + (D.BY_ID[id] and D.BY_ID[id].pts or 0) end
  return n
end

local function Earn(def)
  local a = DB()
  local rec = def.sum and a.firsts["g" .. def.id]
  local at = rec and rec.at or Now()
  a.done[def.id] = at
  if def.claim then A.Claim(def.claim, LeafVE.Me() or "?") end
  if def.sum then if Now() - at < 900 then LeafVE.Extras.GuildEarned(def) end else LeafVE.Extras.Earned("achievement", def) end
  LeafVE_SendAddonMessage("LeafVE", "AE2:" .. def.id .. ":" .. at, "GUILD")
  LeafVE.Fire("ACHIEVEMENT", def)
end

function A.Check()
  if not dirty or not LeafVE.ready then return end
  dirty = false
  local a = DB()
  ReadWins()
  ReadWeeks()
  for _, def in ipairs(D.LIST) do
    if not a.done[def.id] then
      local have, need = A.Progress(def)
      if have >= need then
        if def.sum and not a.firsts["g" .. def.id] then A.Claim("g" .. def.id, "The guild") end
        Earn(def)
        dirty = true -- one achievement can complete another
      end
    end
  end
end

-------------------------------------------------
-- Guild-first records. The earliest time wins, whatever order news arrives.
-------------------------------------------------
local FIRST_KEYS = {}
for _, def in ipairs(D.LIST) do if def.first then FIRST_KEYS[def.first] = true end end
for _, def in ipairs(D.LIST) do if def.sum then FIRST_KEYS["g" .. def.id] = true end end

local function SendFirst(key)
  local r = DB().firsts[key]
  if r then LeafVE_SendAddonMessage("LeafVE", "GF2:" .. key .. ":" .. r.at .. ":" .. r.by, "GUILD") end
end

local function KeepFirst(key, at, by)
  local f = DB().firsts
  local cur = f[key]
  if cur and (cur.at < at or cur.at == at and cur.by <= by) then return false end
  f[key] = { at = at, by = by }
  dirty = true
  return true
end

function A.Claim(key, by)
  local a = DB()
  a.mine[key] = a.mine[key] or Now()
  if KeepFirst(key, a.mine[key], by) then SendFirst(key) end
  dirty = true
end

local function FirstsHash()
  local h = 0
  for key, r in pairs(DB().firsts) do
    local s, x = key .. r.at .. r.by, 7
    for i = 1, #s do x = (x * 31 + string.byte(s, i)) % 16777213 end
    h = (h + x) % 16777213
  end
  return string.format("%.0f", h)
end

local function Later(key, delay, fn)
  if not later[key] then later[key] = { at = GetTime() + delay, fn = fn } end
end

local function SendFirsts()
  for key in pairs(DB().firsts) do SendFirst(key) end
  LeafVE_SendAddonMessage("LeafVE", "GFQ2:" .. FirstsHash(), "GUILD")
end

-------------------------------------------------
-- Sharing what each member has earned
-------------------------------------------------
local function SendBook()
  local a, parts, cur = DB(), {}, ""
  for id, at in pairs(a.done) do
    local s = id .. "-" .. math.floor(at / 86400)
    if #cur + #s + 1 > 200 then
      table.insert(parts, cur)
      cur = ""
    end
    cur = cur == "" and s or cur .. "," .. s
  end
  table.insert(parts, cur)
  for i, p in ipairs(parts) do
    LeafVE_SendAddonMessage("LeafVE", "AB2:" .. (a.title or 0) .. ":" .. i .. ":" .. #parts .. ":" .. p, "GUILD")
  end
end

local function Book(name)
  local m = LeafVE.Member(name)
  if not m then return nil end
  local b = DB().book
  b[m.name] = b[m.name] or { done = {} }
  return b[m.name], m.name
end

function A.OnMessage(cmd, f, sender)
  if cmd == "AE2" then
    local def, at = D.BY_ID[tonumber(f[2])], tonumber(f[3])
    local b, name = Book(sender)
    if not def or not at or not b or at < A.EPOCH or at > Now() + 300 then return end
    if not b.done[def.id] then
      b.done[def.id] = at
      if not def.sum then LeafVE.Fire("GUILD_ACHIEVEMENT", name, def) end
      LeafVE.Fire("BOOK")
    end
  elseif cmd == "AB2" then
    local b = Book(sender)
    if not b then return end
    local t = LeafVE.Titles.BY_ID[tonumber(f[2])]
    b.title = t and t.id or nil
    for id, day in string.gmatch(f[5] or "", "(%d+)%-(%d+)") do
      id = tonumber(id)
      if D.BY_ID[id] and not b.done[id] then b.done[id] = tonumber(day) * 86400 + 43200 end
    end
    LeafVE.Fire("BOOK")
  elseif cmd == "GFQ2" then
    if f[2] == FirstsHash() then later.firsts = nil
    else Later("firsts", 2 + math.random() * 18, SendFirsts) end
  elseif cmd == "GF2" then
    local key, at, by = f[2], tonumber(f[3]), LeafVE.ShortName(f[4])
    if not FIRST_KEYS[key or ""] or not at or not by or at < A.EPOCH or at > Now() + 300 then return end
    KeepFirst(key, math.floor(at), by)
  elseif cmd == "GV" then
    local m = LeafVE.Member(sender)
    if m and m.rankIndex <= 1 and LeafVE.SamePlayer(f[2], LeafVE.Me()) and DB().origin then
      if not DB().origin.vouched then LeafVE.Print(m.name .. " confirmed that you joined the guild at level " .. A.GREW_FROM .. " or below.") end
      DB().origin.vouched = m.name
      LeafVE.Fire("POINTS")
      LeafVE_SendAddonMessage("LeafVE", "GVA", "GUILD")
    end
  elseif cmd == "GVA" then
    local m = LeafVE.Member(sender)
    if m then DB().vouch[m.name] = nil end
  elseif cmd == "LBQ" then
    Later("book", 20 + math.random() * 60, SendBook) -- someone logged in
  end
end

-- Members who have earned an achievement, earliest first.
function A.Holders(id)
  local out, a, me = {}, DB(), LeafVE.Me()
  if a.done[id] and me then table.insert(out, { name = me, at = a.done[id] }) end
  for name, b in pairs(a.book) do
    if b.done[id] and LeafVE.Member(name) and not LeafVE.SamePlayer(name, me) then
      table.insert(out, { name = name, at = b.done[id] })
    end
  end
  table.sort(out, function(x, y) return x.at < y.at or x.at == y.at and x.name < y.name end)
  return out
end

-------------------------------------------------
-- The story around one achievement
-------------------------------------------------
-- Every step of the chain it belongs to, first to last.
function A.Chain(def)
  while def.after do def = D.BY_ID[def.after] end
  local out = { def }
  local more = true
  while more do
    more = false
    for _, d in ipairs(D.LIST) do
      if d.after == out[#out].id then
        table.insert(out, d)
        more = true
        break
      end
    end
  end
  return out
end

-- Others in the same category to go for next, closest first.
function A.Alike(def, n)
  local a, out = DB(), {}
  for i, d in ipairs(D.LIST) do
    if d.cat == def.cat and d ~= def and not a.done[d.id] and not d.first then
      local have, need = A.Progress(d)
      table.insert(out, { def = d, share = have / need, i = i })
    end
  end
  table.sort(out, function(x, y) return x.share > y.share or x.share == y.share and x.i < y.i end)
  while #out > n do table.remove(out) end
  for i, e in ipairs(out) do out[i] = e.def end
  return out
end

-- How many members with the addon have it, and how many there are.
function A.Rarity(def)
  local names, n = {}, 0
  for name in pairs(LeafVE.EnsureDB().members) do if LeafVE.Member(name) then names[name] = true end end
  for name in pairs(DB().book) do if LeafVE.Member(name) then names[name] = true end end
  if LeafVE.Me() then names[LeafVE.Me()] = true end
  for _ in pairs(names) do n = n + 1 end
  return #A.Holders(def.id), n
end

-- Totals every member already shares, so the guild's leaders can be shown.
local SHARED = { clears = "fc", raidBosses = "rb", quests = "gq", honor = "hk", embers = "life",
  gb = "gb", rb = "rb", gq = "gq", hk = "hk", life = "life", lv = "lv", fc = "fc" }
local OWN = { gb = "dungeonBosses", rb = "raidBosses", gq = "quests", hk = "honor", fc = "clears", life = "embers" }
function A.Leaders(def)
  local key = SHARED[def.count or def.sum or ""]
  if not key then return nil end
  local out, me = {}, LeafVE.Me()
  for name, rec in pairs(LeafVE.EnsureDB().members) do
    if LeafVE.Member(name) and not LeafVE.SamePlayer(name, me) then
      local v = key == "life" and rec.life / 100 or rec[key] or 0
      if v > 0 then table.insert(out, { name = name, v = v }) end
    end
  end
  local mine = key == "lv" and A.LevelsGained() or Count(OWN[key])
  if me and mine > 0 then table.insert(out, { name = me, v = mine }) end
  table.sort(out, function(x, y) return x.v > y.v or x.v == y.v and x.name < y.name end)
  return out
end

-- What has counted toward a "how many different" goal so far, newest first.
local FIELDS = { [30] = "Alterac Valley", [489] = "Warsong Gulch", [529] = "Arathi Basin" }
function A.Counted(def)
  if not def.set then return nil end
  local out = {}
  for key, at in pairs(DB().sets[def.set] or {}) do
    local m = LeafVE.roster.byGuid[key]
    local text = m and m.name
    if not text and def.set == "goodWeeks" then
      local ends = LeafVE:GetWeekEndTS(key)
      text = ends and "Week of " .. date("%b %d", ends - 7 * 86400 + 43200)
    elseif not text and def.set == "bgIn" then
      text = FIELDS[tonumber(key)] or "Battleground " .. key
    elseif not text and def.set == "classes" then
      text = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[key] or key
    elseif not text then
      for _, d in ipairs(D.DUNGEONS) do if d[1] == key then text = d[3] end end
      if not text then text = string.find(tostring(key), "^Player%-") and "A former member" or tostring(key) end
    end
    table.insert(out, { name = text, at = tonumber(at) or 0, class = m and m.class })
  end
  table.sort(out, function(x, y) return x.at > y.at or x.at == y.at and x.name < y.name end)
  return out
end

-- The guild's newest achievements in a category.
function A.News(cat)
  local out, a, me = {}, DB(), LeafVE.Me()
  local function Read(name, done)
    for id, at in pairs(done) do
      local d = D.BY_ID[id]
      if d and d.cat == cat then table.insert(out, { name = name, def = d, at = at }) end
    end
  end
  if me then Read(me, a.done) end
  for name, b in pairs(a.book) do
    if LeafVE.Member(name) and not LeafVE.SamePlayer(name, me) then Read(name, b.done) end
  end
  table.sort(out, function(x, y) return x.at > y.at or x.at == y.at and (x.name < y.name or x.name == y.name and x.def.id < y.def.id) end)
  return out
end

-- Newest achievements a member has earned.
function A.Latest(name, n)
  local a = DB()
  local b = LeafVE.SamePlayer(name, LeafVE.Me()) and a or a.book[name]
  local out = {}
  for id, at in pairs(b and b.done or {}) do
    if D.BY_ID[id] then table.insert(out, { def = D.BY_ID[id], at = at }) end
  end
  table.sort(out, function(x, y) return x.at > y.at or x.at == y.at and x.def.id > y.def.id end)
  local count = #out
  while #out > n do table.remove(out) end
  return out, count
end

-- Achievements still to earn, for showing unlit. For this character the ones
-- closest to done come first; for others only what's missing is known.
function A.Next(name, n)
  local a, own = DB(), LeafVE.SamePlayer(name, LeafVE.Me())
  local b = own and a or a.book[name]
  local out = {}
  for i, def in ipairs(D.LIST) do
    if not (b and b.done[def.id]) and not def.first and not def.sum then
      local have, need = 0, 1
      if own then have, need = A.Progress(def) end
      table.insert(out, { def = def, have = have, need = need, share = have / need, i = i, own = own })
    end
  end
  table.sort(out, function(x, y) return x.share > y.share or x.share == y.share and x.i < y.i end)
  while #out > n do table.remove(out) end
  return out
end

-- Title in color, and points, for the Dossier and roster.
function A.Summary(name)
  local a = DB()
  local b = LeafVE.SamePlayer(name, LeafVE.Me()) and a or a.book[name]
  if not b then return nil, 0 end
  local t = LeafVE.Titles.Of(name)
  return t and LeafVE.Titles.Colored(t, name) or nil, A.Points(b.done)
end

function A.SetTitle(id)
  local a, t = DB(), LeafVE.Titles.BY_ID[id]
  if a.title == id then id = nil end
  if id and not (t and LeafVE.Titles.Earned(t)) then return end
  a.title = id
  Later("book", 3, SendBook)
  LeafVE.Fire("BOOK")
end

-------------------------------------------------
-- Timing
-------------------------------------------------
function A.Tick()
  A.Watch()
  A.WatchOrigin()
  if LeafVE.perf.quiet then return end
  A.Check()
  local now = GetTime()
  if now >= (A.vouchAt or 0) then
    A.vouchAt = now + 120
    SendVouches()
  end
  for key, job in pairs(later) do
    if now >= job.at then
      later[key] = nil
      job.fn()
      break
    end
  end
end

-- What /ashen check reports: is each source of information there, and what
-- happened to the last bosses.
function A.Report()
  local out, gone = {}, {}
  for _, fn in ipairs({ "UnitIsInMyGuild", "UnitGUID", "UnitLevel", "UnitClass", "UnitIsDeadOrGhost", "GetInstanceInfo", "GetNumGroupMembers",
    "GetPVPLifetimeStats", "GetBattlefieldArenaFaction", "GetGuildInfo", "GetGuildRosterInfo", "IsInInstance" }) do
    if type(_G[fn]) ~= "function" then table.insert(gone, fn) end
  end
  table.insert(out, "Missing game functions: " .. (#gone > 0 and table.concat(gone, ", ") or "none"))
  local dungeons, raids = 0, 0
  for _ in pairs(A.enders or {}) do dungeons = dungeons + 1 end
  for _ in pairs(A.raidIDs or {}) do raids = raids + 1 end
  table.insert(out, "Bosses matched to the game's own lists: " .. dungeons .. " dungeon, " .. raids .. " raid")
  local n, guild, outsider = LeafVE.GroupCheck()
  if n > 0 then table.insert(out, "Group: " .. guild .. " of " .. n .. " are guild" .. (outsider and " (" .. outsider .. " isn't)" or "")) end
  local o = DB().origin
  if o then
    table.insert(out, "In the guild since level " .. o.level .. " as far as the addon knows" .. (o.vouched and ", vouched for by " .. o.vouched or "")
      .. ". Levels gained since: " .. A.LevelsGained())
  end
  for i = 1, math.min(5, #DB().log) do
    local e = DB().log[i]
    table.insert(out, date("%b %d %H:%M", e.at) .. "  " .. e.name .. (e.ok and ": counted" or ": not counted") .. (e.why and " (" .. e.why .. ")" or ""))
  end
  return out
end

function A.Start()
  A.ReadGameList()
  Later("book", 15 + math.random() * 45, SendBook)
  Later("hello", 10 + math.random() * 10, function()
    LeafVE_SendAddonMessage("LeafVE", "GFQ2:" .. FirstsHash(), "GUILD")
  end)
end
