-- The Ashen Banner (WoW: Forever): live leaderboard and shoutouts.
--
-- Each member reports their own totals, stamped with the server's time. The
-- newest stamp always wins, so copies can safely be passed on by anyone, and
-- members who are offline still show with their latest points.
--
-- Messages (guild channel):
--  LB:<week>:<name>:<L>:<G>:<S>:<lifetime>:<level>:<stamp>:<dungeon bosses>:
--     <raid bosses>:<quests>:<honor kills>:<lifetime L>:<lifetime S>:
--     <full guild clears>:<levels gained>:<grew here>        own totals
--  LBQ                                                        ask everyone
--  LBC:<week>:<records>                                       copies of others
--  SO:<id>:<from>:<to>:<at>  /  SOA:<id>                      shoutout / received

local V = {}
LeafVE.Live = V
local Now = LeafVE_Clock.Now
V.EVERY = 300
V.SHOUT_POINTS = 50
V.SHOUT_KEEP = 14 * 86400
V.COPIES_MAX = 60

local later = {}
local lastSent, dirty = -1000, false

local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end
local function Cents(n) return math.floor((tonumber(n) or 0) * 100 + 0.5) end
local function Num(text, max)
  local n = tonumber(text)
  if not n or n < 0 or n > max or n ~= math.floor(n) then return nil end
  return n
end

local function Later(key, delay, fn)
  if not later[key] then later[key] = { at = GetTime() + delay, fn = fn } end
end

local function Record(m)
  return table.concat({ m.L, m.G, m.S, m.life, m.level or 0, m.at, m.gb or 0, m.rb or 0, m.gq or 0, m.hk or 0, m.lL or 0, m.lS or 0, m.fc or 0, m.lv or 0, m.hg or 0 }, ",")
end

-------------------------------------------------
-- Storing and sending totals
-------------------------------------------------
-- Points here are whole hundredths, so nothing is lost to rounding.
function V.Store(wk, name, rec)
  local db = LeafVE.EnsureDB()
  local known = LeafVE.Member(name)
  if known then name = known.name end
  local cur = db.members[name]
  if cur and cur.at >= rec.at then return false end
  rec.wk = wk
  db.members[name] = rec
  if wk == LeafVE.WeekKey() then
    local weekly = db.lboard.weekly
    weekly[wk] = weekly[wk] or {}
    weekly[wk][name] = { L = rec.L / 100, G = rec.G / 100, S = rec.S / 100 }
  end
  LeafVE.Fire("BOARD")
  return true
end

function V.SendMine()
  local me = LeafVE.Me()
  if not me or not LeafVE.ready then return end
  local wk, w, life = LeafVE.WeekKey(), LeafVE.MyWeek(), LeafVE.EnsureDB().life
  local rec = { L = Cents(w.L), G = Cents(w.G), S = Cents(w.S), level = UnitLevel("player"), at = Now(),
    life = Cents((life.L or 0) + (life.G or 0) + (life.S or 0)) }
  rec.lL, rec.lS = Cents(life.L), Cents(life.S)
  rec.gb, rec.rb, rec.gq, rec.hk, rec.fc, rec.lv, rec.hg = LeafVE.Ach.Shares()
  V.Store(wk, me, rec)
  lastSent, dirty = GetTime(), false
  Send(table.concat({ "LB", wk, me, rec.L, rec.G, rec.S, rec.life, rec.level, rec.at,
    rec.gb, rec.rb, rec.gq, rec.hk, rec.lL, rec.lS, rec.fc, rec.lv, rec.hg }, ":"))
end

-- One member answers a newcomer with copies for everyone who is offline.
function V.SendCopies()
  local wk, cur, list = LeafVE.WeekKey(), "", {}
  for name, rec in pairs(LeafVE.EnsureDB().members) do
    local m = LeafVE.Member(name)
    if m and not m.online then table.insert(list, { name = name, rec = rec }) end
  end
  table.sort(list, function(a, b) return a.rec.at > b.rec.at end)
  for i = 1, math.min(#list, V.COPIES_MAX) do
    local rec = list[i].rec
    local text = list[i].name .. "=" .. rec.wk .. "," .. Record(rec)
    if cur ~= "" and #cur + #text + 1 > 230 then
      Send("LBC:" .. wk .. ":" .. cur)
      cur = ""
    end
    cur = cur == "" and text or cur .. ";" .. text
  end
  if cur ~= "" then Send("LBC:" .. wk .. ":" .. cur) end
end

local function Parse(L, G, S, life, level, at, gb, rb, gq, hk, lL, lS, fc, lv, hg)
  local r = { L = Num(L, 1e8), G = Num(G, 1e8), S = Num(S, 1e8), life = Num(life, 1e11), level = Num(level, 100), at = Num(at, 1e11),
    gb = Num(gb, 1e6) or 0, rb = Num(rb, 1e6) or 0, gq = Num(gq, 1e6) or 0, hk = Num(hk, 1e7) or 0,
    lL = Num(lL, 1e11) or 0, lS = Num(lS, 1e11) or 0, fc = Num(fc, 1e6) or 0, lv = Num(lv, 60) or 0, hg = Num(hg, 1) or 0 }
  if r.L and r.G and r.S and r.life and r.level and r.at and r.at <= Now() + 300 then return r end
end

-------------------------------------------------
-- Shoutouts
-------------------------------------------------
local LIMITS = { ["flame"] = 0, ["flame keeper"] = 0, ["banner warden"] = 10, ["oath captain"] = 10, ["flamebound"] = 3 }
local function Limit(name)
  local m = LeafVE.Member(name)
  return m and LIMITS[string.lower(m.rank or "")] or 2 -- 0 means unlimited
end

local function CountToday(from)
  local n, today = 0, LeafVE.DayKey()
  for _, s in pairs(LeafVE.EnsureDB().shouts) do
    if LeafVE.SamePlayer(s.from, from) and LeafVE.DayKey(s.at) == today then n = n + 1 end
  end
  return n
end

function V.ShoutsToday()
  local me = LeafVE.Me()
  return me and CountToday(me) or 0, me and Limit(me) or 2
end

function V.Shoutout(target)
  local me, m = LeafVE.Me(), LeafVE.Member(target)
  if not me or not m then
    return LeafVE.Print((target ~= "" and target or "That player") .. " isn't in the guild.")
  end
  if LeafVE.SamePlayer(m.name, me) then return LeafVE.Print("You can't shout out yourself.") end
  local limit = Limit(me)
  if limit > 0 and CountToday(me) >= limit then
    return LeafVE.Print("You've used all " .. limit .. " shoutouts for today.")
  end
  local at = Now()
  local id = string.format("%d-%d", at, math.random(1000, 9999))
  LeafVE.EnsureDB().shouts[id] = { from = me, to = m.name, at = at, waiting = true }
  V.SendShout(id)
  LeafVE.Fire("SHOUT", "to", m.name)
  LeafVE.Fire("SHOUT_SEEN", me, m.name)
  LeafVE.Fire("BOARD")
  LeafVE.Extras.ShoutLine(m.name)
  LeafVE.Print("It counts for " .. string.match(m.name, "^%S+") .. " as soon as their addon answers yours, any time in the next 14 days.")
end

function V.SendShout(id)
  local s = LeafVE.EnsureDB().shouts[id]
  Send(table.concat({ "SO", id, s.from, s.to, s.at }, ":"))
end

-- Unlike 1.12, a shoutout to an offline member is kept and sent again until
-- that member's own addon confirms it.
function V.RetryShouts()
  local shouts = LeafVE.EnsureDB().shouts
  for id, s in pairs(shouts) do
    if Now() - s.at > V.SHOUT_KEEP then
      shouts[id] = nil
    elseif s.waiting then
      local m = LeafVE.Member(s.to)
      if m and m.online then V.SendShout(id) end
    end
  end
end

local function OnShout(sender, id, from, to, at)
  at = Num(at, 1e11)
  if not at or not string.match(id or "", "^%d+%-%d+$") or not LeafVE.SamePlayer(sender, from) then return end
  if at > Now() + 300 or Now() - at > V.SHOUT_KEEP then return end
  local m = LeafVE.Member(from)
  if not m then return end
  local shouts = LeafVE.EnsureDB().shouts
  local forMe = LeafVE.SamePlayer(to, LeafVE.Me())
  if not shouts[id] then
    if forMe then
      -- The receiver checks the giver's daily limit too.
      local limit, used, day = Limit(from), 0, LeafVE.DayKey(at)
      for _, s in pairs(shouts) do
        if LeafVE.SamePlayer(s.from, from) and LeafVE.DayKey(s.at) == day then used = used + 1 end
      end
      if limit > 0 and used >= limit then return end
    end
    shouts[id] = { from = m.name, to = to, at = at }
    LeafVE.Fire("SHOUT_SEEN", m.name, to)
    if forMe then
      LeafVE.Fire("SHOUT", "from", m.name)
      LeafVE.Points.Add("S", V.SHOUT_POINTS, "Shoutout from " .. m.name)
    end
  end
  if forMe then Send("SOA:" .. id) end
end

-------------------------------------------------
-- Incoming messages
-------------------------------------------------
function V.OnMessage(prefix, message, channel, sender)
  if prefix ~= "LeafVE" or channel ~= "GUILD" then return end
  if LeafVE.Secret(message) or LeafVE.Secret(sender) then return end
  local cmd = string.match(message, "^(%w+)")
  if string.find(cmd or "", "^WK2") then
    LeafVE.WeekSync:OnMessage(cmd, message, channel, LeafVE.ShortName(sender))
    return
  end
  if LeafVE.SamePlayer(sender, LeafVE.Me()) then return end
  local f = { strsplit(":", message) }
  LeafVE.Ach.OnMessage(cmd, f, sender)
  LeafVE.Badges.OnMessage(cmd, f, sender)
  LeafVE.Extras.OnMessage(cmd, message, sender)
  LeafVE.Pyre.OnMessage(cmd, f, sender)
  LeafVE.Records.OnMessage(cmd, f, sender)
  LeafVE.Crafts.OnMessage(cmd, f, sender)
  LeafVE.Orders.OnMessage(cmd, f, sender)
  LeafVE.Recruit.OnMessage(cmd, f, sender)

  if cmd == "LB" then
    local rec = Parse(f[4], f[5], f[6], f[7], f[8], f[9], f[10], f[11], f[12], f[13], f[14], f[15], f[16], f[17], f[18])
    if rec and LeafVE.SamePlayer(sender, f[3]) and string.match(f[2], "^%d%d%d%d%d%d%d%d$") then
      V.Store(f[2], f[3], rec)
    end
  elseif cmd == "LBQ" then
    Later("mine", 1 + math.random() * 15, V.SendMine)
    Later("copies", 2 + math.random() * 20, V.SendCopies)
  elseif cmd == "LBC" then
    later.copies = nil -- someone else already answered
    for _, text in ipairs({ strsplit(";", f[3] or "") }) do
      local name, body = string.match(text, "^([^=]+)=(.+)$")
      if name and LeafVE.Member(name) and not LeafVE.SamePlayer(name, LeafVE.Me()) then
        local v = { strsplit(",", body) }
        local rec = Parse(v[2], v[3], v[4], v[5], v[6], v[7], v[8], v[9], v[10], v[11], v[12], v[13], v[14], v[15], v[16])
        if rec and string.match(v[1] or "", "^%d%d%d%d%d%d%d%d$") then V.Store(v[1], name, rec) end
      end
    end
  elseif cmd == "SO" then
    OnShout(sender, f[2], f[3], f[4], f[5])
  elseif cmd == "SOA" then
    local s = LeafVE.EnsureDB().shouts[f[2] or ""]
    if s and LeafVE.SamePlayer(s.to, sender) then s.waiting = nil end
  end
end

-------------------------------------------------
-- Timing
-------------------------------------------------
function V.Tick()
  if not LeafVE.ready or LeafVE.perf.quiet or not IsInGuild() then return end
  local now = GetTime()
  if (dirty and now - lastSent > 10) or now - lastSent > V.EVERY then V.SendMine() end
  if now >= (V.shoutAt or 0) then
    V.shoutAt = now + 120
    V.RetryShouts()
  end
  for key, job in pairs(later) do
    if now >= job.at then
      later[key] = nil
      job.fn()
      break -- one per tick
    end
  end
end

function V.Start() Send("LBQ") end
LeafVE.On("POINTS", function() dirty = true end)

-- Rows for the leaderboard: { name, total, L, G, S, level, class, online, me }
-- This character's own row is always worked out fresh, so it is right even
-- before anything has been sent, or when not in a guild.
function V.Rows(mode)
  local rows, wk, me = {}, LeafVE.WeekKey(), LeafVE.Me()
  local db = LeafVE.EnsureDB()
  local function Add(name, level, L, G, S, m, mine)
    local total = L + G + S
    if total <= 0 then return end
    local class = m and m.class
    if mine and not class then class = select(2, UnitClass("player")) end
    table.insert(rows, { name = name, total = total, L = L, G = G, S = S, level = level,
      class = class, online = mine or m.online, me = mine or false })
  end
  if me then
    local t = mode == "life" and db.life or LeafVE.MyWeek()
    Add(me, UnitLevel("player"), t.L or 0, t.G or 0, t.S or 0, LeafVE.Member(me), true)
  end
  for name, r in pairs(db.members) do
    local m = LeafVE.Member(name)
    if m and not LeafVE.SamePlayer(name, me) then
      local level = m.level > 0 and m.level or r.level
      if mode == "life" then
        local lL, lS = r.lL or 0, r.lS or 0
        Add(name, level, lL / 100, math.max(0, r.life - lL - lS) / 100, lS / 100, m)
      elseif r.wk == wk then
        Add(name, level, r.L / 100, r.G / 100, r.S / 100, m)
      end
    end
  end
  table.sort(rows, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return a.name < b.name
  end)
  return rows
end
