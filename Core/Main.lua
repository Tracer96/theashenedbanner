-- The Ashen Banner (WoW: Forever): shared helpers, saved data, guild roster.

LeafVE = LeafVE or {}
LeafVE.version = "20.0.0-alpha42"
LeafVE.perf = { quiet = false }
LEAFVE_WEEKLY_LEVEL_BRACKETS = { "10-19", "20-29", "30-39", "40-49", "50-59" }

local DAY = 86400
local Now = LeafVE_Clock.Now

-- In restricted fights the game hands addons "secret" values that raise an
-- error when compared. Everything from a combat event goes through this first.
function LeafVE.Secret(v)
  return type(issecretvalue) == "function" and issecretvalue(v) and true or false
end

function LeafVE.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffd8a24a[Ashened Banner]|r " .. msg)
end

-------------------------------------------------
-- Callbacks between modules
-------------------------------------------------
local listeners = {}
function LeafVE.On(name, fn)
  listeners[name] = listeners[name] or {}
  table.insert(listeners[name], fn)
end
function LeafVE.Fire(name, ...)
  for _, fn in ipairs(listeners[name] or {}) do
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
  end
end

-------------------------------------------------
-- Saved data
-------------------------------------------------
local function Sub(t, k)
  if type(t[k]) ~= "table" then t[k] = {} end
  return t[k]
end

function LeafVE.EnsureDB()
  if type(LeafVE_DB) ~= "table" then LeafVE_DB = {} end
  if type(LeafVE_GlobalDB) ~= "table" then LeafVE_GlobalDB = {} end
  local db = LeafVE_DB
  Sub(db, "days"); Sub(db, "life"); Sub(db, "history"); Sub(db, "daily")
  Sub(db, "quests"); Sub(db, "tally"); Sub(db, "shouts"); Sub(db, "options")
  Sub(db, "members")
  Sub(Sub(db, "lboard"), "weekly")
  local recap = Sub(db, "weeklyRecap")
  Sub(recap, "byWeek"); Sub(recap, "noticeSeenByPlayer"); Sub(recap, "weekSeenAt")
  return db
end

-------------------------------------------------
-- Days and weeks (server clock)
-------------------------------------------------
function LeafVE.DayKey(ts)
  local d = LeafVE_Clock.Date(ts or Now())
  return string.format("%04d-%02d-%02d", d.year, d.month, d.day)
end
local function WeekKey(ts)
  local d = LeafVE_Clock.Date(LeafVE_Clock.WeekStart(ts or Now()))
  return string.format("%04d%02d%02d", d.year, d.month, d.day)
end
LeafVE.WeekKey = WeekKey

function PreviousWeekKey(ts)
  return WeekKey(LeafVE_Clock.WeekStart(ts or Now()) - 1)
end

local function WeekStartFromKey(wk)
  local y, m, d = string.match(tostring(wk or ""), "^(%d%d%d%d)(%d%d)(%d%d)$")
  return y and LeafVE_Clock.Midnight(tonumber(y), tonumber(m), tonumber(d)) or nil
end

function LeafVE:GetWeekEndTS(wk)
  local start = WeekStartFromKey(wk)
  return start and LeafVE_Clock.WeekStart(start + 7.5 * DAY) or nil
end

function LeafVE:MarkWeekSeen()
  local seen = LeafVE.EnsureDB().weeklyRecap.weekSeenAt
  seen[WeekKey()] = Now()
  local cutoff = tonumber(WeekKey(Now() - 35 * DAY))
  for wk in pairs(seen) do
    if (tonumber(wk) or 0) < cutoff then seen[wk] = nil end
  end
end

function LeafVE:GetWeekDataThrough(wk)
  local through = tonumber(LeafVE.EnsureDB().weeklyRecap.weekSeenAt[tostring(wk)]) or 0
  local weekEnd = self:GetWeekEndTS(wk)
  return weekEnd and math.min(through, weekEnd) or through
end

-- This character's points for a week, summed from its own daily totals.
function LeafVE.MyWeek(wk)
  local sum = { L = 0, G = 0, S = 0 }
  local start = WeekStartFromKey(wk or WeekKey())
  if not start then return sum end
  local days = LeafVE.EnsureDB().days
  for i = 0, 6 do
    local e = days[LeafVE.DayKey(start + i * DAY + DAY / 2)]
    if e then
      for k in pairs(sum) do sum[k] = sum[k] + (e[k] or 0) end
    end
  end
  return sum
end

function AggForWeekKey(wk)
  local out, me = {}, LeafVE.Me()
  if me then out[me] = LeafVE.MyWeek(wk) end
  return out
end

-- Called by the weekly sync when a week rolls over.
function LeafVE:PurgeStaleWeeklyData()
  local weekly, cur = LeafVE.EnsureDB().lboard.weekly, WeekKey()
  for wk in pairs(weekly) do
    if wk ~= cur then
      self:SnapshotWeeklyLeaderboardWinner(wk)
      weekly[wk] = nil
    end
  end
end

-------------------------------------------------
-- Names and guild roster
-- Forever characters have a first and last name, and different game functions
-- may write them differently. The roster's spelling, matched by unique
-- character ID, is the one name used everywhere.
-------------------------------------------------
local roster = { byGuid = {}, byName = {}, list = {} }
LeafVE.roster = roster

local function Short(name)
  if type(name) ~= "string" or LeafVE.Secret(name) then return nil end
  name = string.match(name, "^([^%-]+)") or name
  return name ~= "" and name or nil
end
LeafVE.ShortName = Short

local function Squash(name)
  return (string.gsub(string.lower(Short(name) or ""), "[%s%p]", ""))
end

function LeafVE.SamePlayer(a, b)
  a, b = Squash(a), Squash(b)
  return a ~= "" and a == b
end

function LeafVE.RebuildRoster()
  if not IsInGuild() then return end
  local n = GetNumGuildMembers() or 0
  if n == 0 then return end
  roster.byGuid, roster.byName, roster.list = {}, {}, {}
  for i = 1, n do
    local full, rank, rankIndex, level, _, zone, note, _, online, _, class, _, _, _, _, _, guid = GetGuildRosterInfo(i)
    local name = Short(full)
    if name then
      local m = { name = name, rank = rank, rankIndex = rankIndex, level = level or 0, zone = zone,
        note = note, online = online and true or false, class = class, guid = guid }
      roster.byName[Squash(name)] = m
      if guid then roster.byGuid[guid] = m end
      table.insert(roster.list, m)
    end
  end
  LeafVE.Fire("ROSTER")
end

function LeafVE.Me()
  local guid = UnitGUID("player")
  local m = guid and roster.byGuid[guid]
  if m then
    LeafVE.EnsureDB().rosterName = m.name
    return m.name
  end
  if LeafVE.EnsureDB().rosterName then return LeafVE.EnsureDB().rosterName end
  -- Forever gives first name and surname apart
  local first, last = UnitName("player")
  first = Short(first)
  if first and type(last) == "string" and not LeafVE.Secret(last) and last ~= "" and not string.find(first, " ") then return first .. " " .. last end
  return first
end

function LeafVE.Member(name) return roster.byName[Squash(name)] end

function LeafVE.Level(name)
  if LeafVE.SamePlayer(name, LeafVE.Me()) then return UnitLevel("player") end
  local m = LeafVE.Member(name)
  if m and m.level > 0 then return m.level end
  local seen = LeafVE.EnsureDB().members[name]
  return seen and seen.level or nil
end

local function Bracket(level)
  level = tonumber(level)
  if not level or level < 10 or level >= 60 then return nil end
  local low = math.floor(level / 10) * 10
  return low .. "-" .. (low + 9)
end
LeafVE.Bracket = Bracket

-- Is this group member in the guild? The game answers this directly, and the
-- roster backs it up by character ID.
local function InGuild(unit)
  if type(UnitIsInMyGuild) == "function" then
    local yes = UnitIsInMyGuild(unit)
    if not LeafVE.Secret(yes) and yes then return true end
  end
  local guid = UnitGUID(unit)
  return guid and not LeafVE.Secret(guid) and roster.byGuid[guid] ~= nil or false
end

local function NameOf(unit)
  local guid = UnitGUID(unit)
  if guid and not LeafVE.Secret(guid) and roster.byGuid[guid] then return roster.byGuid[guid].name end
  local name = Short(UnitName(unit))
  local m = name and LeafVE.Member(name)
  return m and m.name or name or "Someone"
end

-- Units in the group besides this character.
function LeafVE.OtherUnits()
  local out, n, inRaid = {}, GetNumGroupMembers() or 0, IsInRaid()
  local mine = UnitGUID("player")
  for i = 1, inRaid and n or n - 1 do
    local unit = (inRaid and "raid" or "party") .. i
    if inRaid then
      local guid = UnitGUID(unit)
      if LeafVE.Secret(guid) or guid ~= mine then table.insert(out, unit) end
    else
      table.insert(out, unit)
    end
  end
  return out, n
end

-- Guildmates in the current group (not counting this character).
function LeafVE.GroupGuildies()
  local out, units, n = {}, LeafVE.OtherUnits()
  if n == 0 then return out, 0 end
  local connected = 1
  for _, unit in ipairs(units) do
    if UnitExists(unit) and UnitIsConnected(unit) then
      connected = connected + 1
      if InGuild(unit) then table.insert(out, NameOf(unit)) end
    end
  end
  table.sort(out)
  return out, connected
end

-- Everyone in the group, offline members included: how many there are, how many
-- are in the guild, and the name of the first one who isn't.
function LeafVE.GroupCheck()
  local units, n = LeafVE.OtherUnits()
  if n == 0 or not IsInGuild() then return n, 0 end
  local guild, outsider = 1, nil
  for _, unit in ipairs(units) do
    if InGuild(unit) then guild = guild + 1 else outsider = outsider or NameOf(unit) end
  end
  return n, guild, outsider
end

-------------------------------------------------
-- Champions and recap text
-------------------------------------------------
local PURSE = 5 -- gold for each level-bracket champion
function LeafVE:GetWeeklyBracketChampionReward() return PURSE end

function LeafVE.Amount(n)
  n = math.floor((tonumber(n) or 0) * 100 + 0.5) / 100
  if n == math.floor(n) then return tostring(n) end
  return (string.gsub(string.format("%.2f", n), "0$", ""))
end

local LINES = {
  "%s, you led the Level %s bracket this week. %dg is yours.",
  "%s, you claimed the Level %s bracket. Your %dg champion reward is waiting.",
  "%s, the Level %s bracket belongs to you this week. Claim your %dg purse.",
}
function LeafVE:BuildWeeklyRecapPersonalMessage(e, wk)
  local pick = (tonumber(wk) + string.len(e.name) + tonumber(string.sub(e.bracket, 1, 2))) % #LINES + 1
  return string.format(LINES[pick], e.name, e.bracket, e.reward)
end

function LeafVE:BuildWeeklyTopShinobisText(result)
  if #result.entries == 0 then return "No champions last week." end
  local lines = {}
  for _, e in ipairs(result.entries) do
    table.insert(lines, string.format("|cffd8a24aLv %s|r  %s  |cffffd700%s AE|r", e.bracket, e.name, LeafVE.Amount(e.total)))
  end
  return table.concat(lines, "\n")
end

function LeafVE:BuildWeeklyRecapPopupMessage(me, result)
  local lines = { "Last week's champions:", "", self:BuildWeeklyTopShinobisText(result) }
  for _, e in ipairs(result.entries) do
    if LeafVE.SamePlayer(e.name, me) then
      table.insert(lines, "")
      table.insert(lines, "|cffffd700" .. e.message .. "|r")
    end
  end
  return table.concat(lines, "\n")
end

LeafVE.WeekSyncHooks = {
  Now = Now, EnsureDB = LeafVE.EnsureDB, ShortName = Short, SamePlayer = LeafVE.SamePlayer,
  Me = LeafVE.Me, Level = LeafVE.Level, Bracket = Bracket, WeekKey = WeekKey,
  InGuild = function() return IsInGuild() and true or false end,
}
