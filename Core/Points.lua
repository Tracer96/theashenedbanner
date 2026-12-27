-- The Ashen Banner (WoW: Forever): how Ashen Embers are earned.
-- Same rules as the 1.12 addon, except that raids need to be 75% guild and
-- everything pays a little less.

local P = {}
LeafVE.Points = P
local Now = LeafVE_Clock.Now

P.LOGIN = 10
P.QUEST = 8
P.DUNGEON_BOSS, P.RAID_BOSS, P.PER_GUILDIE = 8, 20, 4
P.DUNGEON_RUN, P.RAID_RUN = 8, 20
P.RUNS_PER_DAY = 20
P.MIN_RUN = 150             -- seconds inside before a run can count
P.GROUP_TICK, P.GROUP_EVERY = 4, 3600
P.GROUP_CAP = 400           -- group time and honorable kills, per day
P.HONOR_KILL = 0.5
P.RAID_CAP, P.RAID_SHARE, P.RAID_MAX_GUILDIES = 1000, 0.75, 20

local function Today()
  local d = LeafVE.EnsureDB().daily
  local key = LeafVE.DayKey()
  if d.day ~= key then
    for k in pairs(d) do d[k] = nil end
    d.day, d.group, d.raid, d.paid = key, 0, 0, {}
  end
  return d
end
P.Today = Today

-- kind: L = login, G = guild activity, S = shoutout. Returns what was added.
function P.Add(kind, amount, reason)
  if amount <= 0 then return 0 end
  if kind == "G" then LeafVE.Pyre.Feed(amount) end
  -- Daily caps count what was earned before doubling.
  local base, double = amount, LeafVE.Pyre.Double()
  if double then
    LeafVE.Pyre.CatchUp()
    amount = amount * 2
  end
  local db = LeafVE.EnsureDB()
  local key = LeafVE.DayKey()
  local day = db.days[key] or {}
  db.days[key] = day
  day[kind] = (day[kind] or 0) + amount
  db.life[kind] = (db.life[kind] or 0) + amount
  table.insert(db.history, 1, { at = Now(), kind = kind, amount = amount, why = reason, x2 = double and true or nil })
  while #db.history > 200 do table.remove(db.history) end
  LeafVE.Print(string.format("+%s Ashen Embers: %s", LeafVE.Amount(amount), reason .. (double and " (double)" or "")))
  LeafVE.Fire("POINTS")
  return base
end

function P.DailyLogin()
  local d = Today()
  if d.login then return end
  d.login = true
  LeafVE.Fire("LOGIN_DAY")
  P.Add("L", P.LOGIN, "Daily login")
end

-------------------------------------------------
-- Bosses and dungeon runs
-------------------------------------------------
local run = nil

function P.OnBoss(key, name, isRaid)
  if run then run.bosses = run.bosses + 1 end
  local guildies, connected = LeafVE.GroupGuildies()
  local n = #guildies
  if n == 0 then return end
  if run then run.guildie = true end
  if not isRaid then
    P.Add("G", P.DUNGEON_BOSS + n * P.PER_GUILDIE, name .. " slain with " .. n .. (n == 1 and " guildie" or " guildies"))
    return
  end

  local d = Today()
  local refuse
  if d.paid[key] then refuse = "already paid today"
  elseif connected > 0 and (n + 1) / connected < P.RAID_SHARE then
    refuse = "only " .. math.floor((n + 1) * 100 / connected) .. "% of the raid is guild"
  elseif d.raid >= P.RAID_CAP then refuse = "daily raid cap reached" end
  if refuse then
    LeafVE.Print(name .. " slain, no Ashen Embers (" .. refuse .. ").")
    return
  end
  local pts = math.min(P.RAID_BOSS + math.min(n, P.RAID_MAX_GUILDIES) * P.PER_GUILDIE, P.RAID_CAP - d.raid)
  d.paid[key] = true
  d.raid = d.raid + pts
  P.Add("G", pts, name .. " slain with " .. n .. (n == 1 and " guildie" or " guildies"))
end

function P.OnZone()
  local inside, kind = IsInInstance()
  local counts = inside and (kind == "party" or kind == "raid")
  if counts and not run then
    run = { at = Now(), zone = GetRealZoneText() or "Dungeon", raid = kind == "raid", bosses = 0,
      guildie = #(LeafVE.GroupGuildies()) > 0 }
  elseif not inside and run then
    -- Releasing after a death puts you outside for a moment; keep the run open.
    if UnitIsDeadOrGhost("player") then return end
    local r = run
    run = nil
    local d = Today()
    if r.guildie and r.bosses > 0 and Now() - r.at >= P.MIN_RUN and (d.runs or 0) < P.RUNS_PER_DAY then
      d.runs = (d.runs or 0) + 1
      P.Add("G", r.raid and P.RAID_RUN or P.DUNGEON_RUN, "Finished " .. r.zone)
    end
  end
end

-------------------------------------------------
-- Quests, group time, honorable kills
-------------------------------------------------
function P.OnQuest(questID)
  if LeafVE.Secret(questID) or not questID then return end
  local db = LeafVE.EnsureDB()
  if db.quests[questID] or #(LeafVE.GroupGuildies()) == 0 then return end
  db.quests[questID] = Now()
  LeafVE.Fire("BOARD")
  local title = C_QuestLog.GetTitleForQuestID(questID)
  P.Add("G", P.QUEST, "Quest: " .. (title or questID))
end

local function CappedGroup(points, reason)
  local d = Today()
  local left = P.GROUP_CAP - d.group
  if left <= 0 then return end
  d.group = d.group + P.Add("G", math.min(points, left), reason)
end

local group = {}
function P.CheckGroup()
  local guildies = LeafVE.GroupGuildies()
  local who = table.concat(guildies, ", ")
  if #guildies == 0 then
    group = {}
    return
  end
  if group.who ~= who then
    group = { who = who, since = Now() }
    return
  end
  if Now() - group.since < P.GROUP_EVERY then return end
  group.since = Now()
  -- The game hides this inside dungeons, where nobody is idle for an hour.
  local afk = UnitIsAFK("player")
  if not LeafVE.Secret(afk) and afk then
    LeafVE.Print("Group embers skipped because you're AFK.")
    return
  end
  local db = LeafVE.EnsureDB()
  db.tally.guildHours = (db.tally.guildHours or 0) + 1
  CappedGroup(P.GROUP_TICK * #guildies, "An hour grouped with " .. who)
end

function P.OnHonor(kills)
  if #(LeafVE.GroupGuildies()) == 0 then return end
  local db = LeafVE.EnsureDB()
  db.tally.guildHonorKills = (db.tally.guildHonorKills or 0) + kills
  CappedGroup(kills * P.HONOR_KILL, kills == 1 and "Honorable kill with guildies" or kills .. " honorable kills with guildies")
end

LeafVE.On("BOSS_DOWN", P.OnBoss)
LeafVE.On("HONOR_KILLS", P.OnHonor)
