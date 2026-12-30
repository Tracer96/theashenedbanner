-- The Ashen Banner (WoW: Forever): damage and healing records for each boss.
--
-- The game keeps its own record of every fight, whether or not its meter window
-- is switched on, and shares the numbers once combat ends. After a boss dies
-- this reads that record. Other damage meters don't get in the way.
--
-- A score only stands once two guildmates' addons report it, so nobody can
-- post a number alone. The same rule covers copies passed on later.
--
-- Messages (guild channel):
--  DRH:<one short hash for each dungeon and raid>          compare boards
--  DR:<place>:<boss id>:<boss>:<d or h>=<name>=<level>.<amount>.<time>;...

local R = {}
LeafVE.Records = R
local D, Secret = LeafVE.AchData, LeafVE.Secret
local Now = LeafVE_Clock.Now

R.SHARE = 0.75            -- of the group must be guild
R.WITNESSES = 2
R.TOP = 8                 -- places kept and shared for each boss
R.MIN_FIGHT = 8           -- seconds
R.SAME = 0.06             -- two addons may differ by this much
R.WAIT = 900              -- how long to wait for combat to end
R.EVERY = 900

-------------------------------------------------
-- Places and their level brackets
-------------------------------------------------
local LOW = { rfc = 13, hot = 13, rol = 15, wc = 15, dm = 17, sfk = 20, exc = 26, dal = 28, stk = 24, bfd = 24, gno = 29,
  drc = 35, smg = 30, sml = 33, sma = 36, smc = 38, rfk = 29, kro = 40, rfd = 37, uld = 41, zf = 44, mar = 46, alc = 48,
  st = 50, brd = 52, bmh = 55, lbrs = 55, ubrs = 59, sch = 58, stl = 58, std = 58, dme = 54, dmn = 56, dmw = 56, sha = 58 }
R.PLACES, R.BY_KEY = {}, {}
local function Place(key, name, low, high, raid, tier)
  local p = { key = key, name = name, low = low, high = high, raid = raid, tier = tier, i = #R.PLACES + 1 }
  table.insert(R.PLACES, p)
  R.BY_KEY[key] = p
end
for _, d in ipairs(D.DUNGEONS) do Place(d[1], d[3], LOW[d[1]] or 1, D.TOP[d[1]] or 60, false, d[2]) end
Place("ony", "Onyxia's Lair", 60, 60, true, 4)
Place("bd", "Barrow Deeps", 60, 60, true, 4)
Place("hs", "Hyjal Summit", 60, 60, true, 4)

function R.Bracket(p) return p.low == p.high and "Level " .. p.low or "Level " .. p.low .. "-" .. p.high end

-- Some places are several dungeons behind one door. Their bosses tell them
-- apart; anything not listed belongs to the first one named.
local WINGS = {
  { "scarletmonastery", "smg", { sml = "loksey doan", sma = "herod", smc = "fairbanks mograine whitemane" } },
  { "diremaul", "dme", { dmn = "moldar kreeg fengus slipkik kromcrush chorush gordok", dmw = "tendris illyanna kalendris immolthar tortheldrin" } },
  { "stratholme", "stl", { std = "barthilas anastari nerubenkan maleki ramstein rivendare" } },
  { "blackrockspire", "lbrs", { ubrs = "emberseer solakar goraluk runewatcher blackhand gyth beast drakkisath" } },
}
local function Plain(s) return (string.gsub(string.gsub(string.lower(s or ""), "[^%a]", ""), "^the", "")) end

local function PlaceOf(key, name, isRaid, ids, names, zone)
  if isRaid then
    for _, n in ipairs({ name, unpack(names or {}) }) do
      local boss, raid = LeafVE.Ach.RaidBoss(n)
      if raid == "alias" then boss, raid = LeafVE.Ach.RaidBoss(boss) end
      if raid then return R.BY_KEY[raid] end
    end
  else
    local ended = LeafVE.Ach.DungeonEnded(key, name, ids)
    if ended then return R.BY_KEY[ended] end
  end
  local z = Plain(zone)
  if z == "" then return end
  for _, w in ipairs(WINGS) do
    if string.find(z, w[1], 1, true) then
      for place, words in pairs(w[3]) do
        for word in string.gmatch(words, "%S+") do
          if string.find(Plain(name), word, 1, true) then return R.BY_KEY[place] end
        end
      end
      return R.BY_KEY[w[2]]
    end
  end
  if string.find(z, "sunkentemple", 1, true) then return R.BY_KEY.st end
  for _, p in ipairs(R.PLACES) do
    local n = Plain(p.name)
    if string.sub(z, 1, #n) == n or string.sub(n, 1, #z) == z then return p end
  end
end
R.PlaceOf = PlaceOf

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.records) ~= "table" then db.records = {} end
  local r = db.records
  for _, k in ipairs({ "boss", "claims", "mine", "log" }) do if type(r[k]) ~= "table" then r[k] = {} end end
  return r
end
R.DB = DB

local later, heard, share = {}, {}, {}
R.last = {} -- each place's hash when it last differed from someone's
local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end
local function Later(key, low, high, fn)
  if not later[key] then later[key] = { at = GetTime() + low + math.random() * (high - low), fn = fn } end
end

local function Log(text)
  local log = DB().log
  table.insert(log, 1, { at = Now(), text = text })
  while #log > 8 do table.remove(log) end
end

-------------------------------------------------
-- The board
-------------------------------------------------
local function Witnesses(c)
  local n = 0
  for _ in pairs(c.by) do n = n + 1 end
  return n
end

-- Confirmed scores for a boss, best first, one for each member.
function R.Top(boss, kind)
  local best, out = {}, {}
  for _, c in ipairs(DB().claims[boss] or {}) do
    if c.kind == kind and c.ok and LeafVE.Member(c.name) then
      local b = best[c.name]
      if not b or c.v > b.v or c.v == b.v and c.at < b.at then best[c.name] = c end
    end
  end
  for _, c in pairs(best) do table.insert(out, c) end
  table.sort(out, function(a, b)
    if a.v ~= b.v then return a.v > b.v end
    if a.at ~= b.at then return a.at < b.at end
    return a.name < b.name
  end)
  while #out > R.TOP do table.remove(out) end
  return out
end

-- Keep what is on the board, and unconfirmed scores that would be.
local function Prune(boss)
  local claims, keep = DB().claims[boss] or {}, {}
  for _, kind in ipairs({ "d", "h" }) do
    local top = R.Top(boss, kind)
    local last = #top >= R.TOP and top[#top].v or 0
    local held = {}
    for _, c in ipairs(top) do
      held[c.name] = c.v
      table.insert(keep, c)
    end
    for _, c in ipairs(claims) do
      if c.kind == kind and not c.ok and c.v > math.max(last, held[c.name] or 0) and Now() - c.at < 30 * 86400 then table.insert(keep, c) end
    end
  end
  DB().claims[boss] = #keep > 0 and keep or nil
end

-- One addon says a member did this much on a boss at this time.
local function Vouch(place, boss, title, kind, name, level, v, at, by)
  local m = LeafVE.Member(name)
  if not m or level > place.high or level < 1 or v < 1 or v > 1e7 or at > Now() + 300 or at < LeafVE.Ach.EPOCH then return end
  local r = DB()
  r.boss[boss] = r.boss[boss] or { name = title, place = place.key }
  r.claims[boss] = r.claims[boss] or {}
  local claim
  for _, c in ipairs(r.claims[boss]) do
    if c.kind == kind and c.name == m.name and math.abs(c.at - at) <= 180 and math.abs(c.v - v) <= math.max(2, R.SAME * math.max(c.v, v)) then claim = c end
  end
  if not claim then
    claim = { kind = kind, name = m.name, level = level, v = v, at = at, by = {} }
    table.insert(r.claims[boss], claim)
  end
  claim.v, claim.at = math.min(claim.v, v), math.min(claim.at, at)
  claim.by[by] = 1
  if not claim.ok and Witnesses(claim) >= R.WITNESSES then
    local held = R.Top(boss, kind)[1]
    claim.ok = true
    local top = R.Top(boss, kind)
    if top[1] == claim and Now() - claim.at < 86400 then LeafVE.Fire("RECORD", claim, r.boss[boss], place, top[2], held, boss) end
    LeafVE.Fire("RECORDS")
  end
  return claim
end

-------------------------------------------------
-- Reading a fight
-------------------------------------------------
local fight, waiting = nil, {}

local function LastSession()
  local id
  pcall(function()
    local list = C_DamageMeter.GetAvailableCombatSessions()
    local last = list and list[#list]
    if last and not Secret(last.sessionID) then id = last.sessionID end
  end)
  return id
end

function R.OnPull(key)
  fight = { key = key, at = GetTime() }
  local f = fight
  C_Timer.After(1, function() f.session = LastSession() end)
end

function R.OnBoss(key, name, isRaid, ids, names)
  local f = fight
  fight = nil
  local boss = tonumber(string.match(key, "^e(%d+)$"))
  if not boss or not IsInGuild() then return end
  local guildies = LeafVE.GroupGuildies()
  if #guildies == 0 then return end
  local place = PlaceOf(key, name, isRaid, ids, names, (GetInstanceInfo()))
  if not place then return Log(name .. ": this place isn't on the board") end
  if type(C_DamageMeter) ~= "table" then return Log(name .. ": this game version has no built-in meter") end
  if not f or f.key ~= key then return Log(name .. ": the pull wasn't seen") end
  local length = GetTime() - f.at
  if length < R.MIN_FIGHT then return Log(name .. ": over too quickly to rank") end
  local total, guild = LeafVE.GroupCheck()
  if guild / total < R.SHARE then
    LeafVE.Print(name .. " isn't ranked: " .. math.floor(guild * 100 / total) .. "% of the group is guild, and it takes 75%.")
    return Log(name .. ": only " .. math.floor(guild * 100 / total) .. "% guild")
  end
  -- Who was there, and at what level
  local who, me = {}, LeafVE.Me()
  local units = LeafVE.OtherUnits()
  table.insert(units, "player")
  for _, unit in ipairs(units) do
    local guid, level = UnitGUID(unit), UnitLevel(unit)
    local m = guid and not Secret(guid) and LeafVE.roster.byGuid[guid]
    if m then
      if Secret(level) or not level or level < 1 then level = m.level end
      table.insert(who, { guid = guid, name = m.name, level = level, me = m.name == me })
    end
  end
  table.insert(waiting, { boss = boss, name = name, place = place, session = f.session or LastSession(), length = length, at = Now(), since = GetTime(), who = who })
end

-- Totals by member, or nil and why not. "wait" means the game still hides them.
local function Totals(p, kind)
  local s = C_DamageMeter.GetCombatSessionFromID(p.session, kind)
  if s == nil then return nil, "the game no longer has this fight" end
  if Secret(s) or Secret(s.combatSources) or Secret(s.totalAmount) then return nil, "wait" end
  local length = s.durationSeconds
  if length and Secret(length) then return nil, "wait" end
  if length and length > p.length * 1.15 + 8 then return nil, "it ran together with other enemies" end
  local out = {}
  for _, src in ipairs(s.combatSources or {}) do
    local guid, name, amount = src.sourceGUID, src.name, src.totalAmount
    if Secret(guid) or Secret(name) or Secret(amount) then return nil, "wait" end
    for _, w in ipairs(p.who) do
      if src.isLocalPlayer and w.me or not src.isLocalPlayer and (guid and guid == w.guid or not guid and LeafVE.SamePlayer(name, w.name)) then
        out[w.name] = (out[w.name] or 0) + (tonumber(amount) or 0)
      end
    end
  end
  return out
end

local function Finish(p)
  if not p.session then return "the game kept no record of it" end
  local types = Enum and Enum.DamageMeterType or {}
  local ok, damage, why = pcall(Totals, p, types.DamageDone or 0)
  if not ok then return "the game's record couldn't be read" end
  if not damage then return why end
  local ok2, healing, why2 = pcall(Totals, p, types.HealingDone or 2)
  if not ok2 then return "the game's record couldn't be read" end
  if not healing then return why2 end
  if not next(damage) then return "the game's record was empty" end

  local r, me = DB(), LeafVE.Me()
  local lead, notes = { d = {}, h = {} }, {}
  for kind, list in pairs({ d = damage, h = healing }) do
    for _, w in ipairs(p.who) do
      local v = math.floor((list[w.name] or 0) / p.length + 0.5)
      if v > (lead[kind].v or 0) then lead[kind] = { name = w.name, v = v } end
      if v >= 1 and w.level <= p.place.high then
        Vouch(p.place, p.boss, p.name, kind, w.name, w.level, v, p.at, me)
        if w.me then
          r.mine[p.boss] = r.mine[p.boss] or {}
          local best = r.mine[p.boss][kind]
          if not best or v > best.v then
            r.mine[p.boss][kind] = { v = v, at = p.at }
            if best then notes[kind] = ", your best yet" end
          end
        end
      end
      if w.me then
        notes.level = w.level
        notes[kind .. "v"] = v
      end
    end
  end
  LeafVE.Print(p.name .. ": you did " .. LeafVE.Kit.Num(notes.dv or 0) .. " damage a second" .. (notes.d or "") .. " and " .. LeafVE.Kit.Num(notes.hv or 0)
    .. " healing a second" .. (notes.h or "") .. "." .. ((notes.level or 0) > p.place.high and " Not ranked: this board is for level " .. p.place.low .. " to " .. p.place.high .. "." or ""))
  if lead.d.name then
    LeafVE.Extras.Feed("Interface\\Icons\\INV_Sword_27", lead.d.name .. " led damage" .. (lead.h.name and lead.h.v > lead.d.v * 0.1 and ", " .. lead.h.name .. " healing" or "") .. " on " .. p.name)
  end
  Prune(p.boss)
  share[p.place.key] = nil
  Later("share" .. p.place.key, 3, 25, function()
    R.Share(p.place)
    Later("digest", 40, 90, R.SendDigest) -- check that everyone ended up the same
  end)
  LeafVE.Fire("RECORDS")
end

local function ReadFights()
  local p = waiting[1]
  if not p or UnitAffectingCombat("player") then return end
  local why = Finish(p)
  if why == "wait" and GetTime() - p.since < R.WAIT then return end
  table.remove(waiting, 1)
  if why == "wait" then why = "the numbers never unlocked" end
  Log(p.name .. ": " .. (why or "read, " .. math.floor(p.length + 0.5) .. " seconds"))
  if why then LeafVE.Print(p.name .. " isn't ranked: " .. why .. ".") end
end

-------------------------------------------------
-- Sharing
-------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function Bosses(place)
  local out = {}
  for id, b in pairs(DB().boss) do if b.place == place.key then table.insert(out, id) end end
  table.sort(out)
  return out
end
R.Bosses = Bosses

local function Hash(place)
  local sum = 0
  for _, boss in ipairs(Bosses(place)) do
    for _, kind in ipairs({ "d", "h" }) do
      for _, c in ipairs(R.Top(boss, kind)) do
        local h, s = 7, boss .. kind .. c.name .. c.v
        for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 16777213 end
        sum = (sum + h) % 16777213
      end
    end
  end
  if sum == 0 then return "0" end
  local n, out = sum % 46655 + 1, ""
  while n > 0 do
    local d = n % 36
    out, n = string.sub(DIGITS, d + 1, d + 1) .. out, math.floor(n / 36)
  end
  return out
end

function R.Digest()
  local parts = {}
  for i, p in ipairs(R.PLACES) do parts[i] = Hash(p) end
  return "DRH:" .. table.concat(parts, ".")
end

function R.SendDigest()
  Send(R.Digest())
  R.digestAt = GetTime() + R.EVERY + math.random() * 200
end

-- Report scores for a place, skipping any that two others just reported.
function R.Share(place)
  local r, me, now = DB(), LeafVE.Me(), GetTime()
  for _, boss in ipairs(Bosses(place)) do
    local head = "DR:" .. place.key .. ":" .. boss .. ":" .. string.gsub(r.boss[boss].name, "[:;=|]", "") .. ":"
    local cur = ""
    for _, c in ipairs(r.claims[boss] or {}) do
      if c.ok or c.by[me] then
        local id = boss .. c.kind .. c.name .. c.at
        heard[id] = heard[id] or {}
        local n = 0
        for _, at in pairs(heard[id]) do if now - at < 600 then n = n + 1 end end
        if n < R.WITNESSES and now - (heard[id][me] or -1000) >= 600 then
          heard[id][me] = now
          local text = c.kind .. "=" .. c.name .. "=" .. c.level .. "." .. c.v .. "." .. c.at
          if cur ~= "" and #head + #cur + #text > 235 then
            Send(head .. cur)
            cur = ""
          end
          cur = cur == "" and text or cur .. ";" .. text
        end
      end
    end
    if cur ~= "" then Send(head .. cur) end
  end
end

-- Answering the same difference over and over helps nobody: wait longer each time.
local function Offer(place)
  local s = share[place.key] or { n = 0, at = 0 }
  share[place.key] = s
  if GetTime() < s.at then return end
  s.n = s.n + 1
  s.at = GetTime() + math.min(7200, 600 * 2 ^ s.n)
  Later("share" .. place.key, 3, 30, function() R.Share(place) end)
end

function R.OnMessage(cmd, f, sender)
  if cmd == "LBQ" then
    share, heard = {}, {} -- someone new may need everything
    return Later("digest", 25, 70, R.SendDigest)
  end
  if cmd == "DRH" then
    local theirs = { strsplit(".", f[2] or "") }
    if #theirs ~= #R.PLACES then return end
    local same, asked, now = true, 0, GetTime()
    -- Differences are worth repeating to; old reports no longer count as heard.
    if now - (R.cleared or -1000) > 240 then heard, R.cleared = {}, now end
    for i, p in ipairs(R.PLACES) do
      local mine = Hash(p)
      if mine ~= theirs[i] then
        same = false
        if mine ~= R.last[i] then share[p.key] = nil end
        R.last[i] = mine
        if mine ~= "0" and asked < 4 then
          asked = asked + 1
          Offer(p)
        end
      end
    end
    if same then
      later.digest = nil
      R.digestAt = GetTime() + R.EVERY + math.random() * 200
    elseif GetTime() - (R.answered or -1000) > 120 then
      R.answered = GetTime()
      Later("digest", 10, 40, R.SendDigest)
    end
  elseif cmd == "DR" then
    local place, boss, m = R.BY_KEY[f[2] or ""], tonumber(f[3]), LeafVE.Member(sender)
    if not place or not boss or not m or (f[4] or "") == "" then return end
    local known = DB().boss[boss]
    if known then place = R.BY_KEY[known.place] end
    for _, text in ipairs({ strsplit(";", f[5] or "") }) do
      local kind, name, level, v, at = string.match(text, "^([dh])=([^=]+)=(%d+)%.(%d+)%.(%d+)$")
      if kind then
        local c = Vouch(place, boss, f[4], kind, name, tonumber(level), tonumber(v), tonumber(at), m.name)
        if c then
          local id = boss .. c.kind .. c.name .. c.at
          heard[id] = heard[id] or {}
          if tonumber(v) == c.v then heard[id][m.name] = GetTime()
          else
            -- We know a slightly lower reading of the same score: pass it on.
            heard[id][LeafVE.Me()] = nil
            Later("share" .. place.key, 5, 30, function() R.Share(place) end)
          end
        end
      end
    end
    Prune(boss)
  end
end

-------------------------------------------------
-- What to show
-------------------------------------------------
-- The best score anywhere in a place, and on which boss.
function R.Leader(place, kind)
  local best, on
  for _, boss in ipairs(Bosses(place)) do
    local c = R.Top(boss, kind)[1]
    if c and (not best or c.v > best.v) then best, on = c, boss end
  end
  return best, on
end

function R.Status()
  local out = {}
  if type(C_DamageMeter) ~= "table" then return { "This game version has no built-in meter to read." } end
  local ok, can, why = pcall(C_DamageMeter.IsDamageMeterAvailable)
  table.insert(out, "The game's fight records: " .. (ok and can and "available" or "not available" .. (type(why) == "string" and why ~= "" and " (" .. why .. ")" or "")))
  table.insert(out, "Fights waiting to be read: " .. #waiting)
  for i = 1, math.min(5, #DB().log) do
    local e = DB().log[i]
    table.insert(out, date("%b %d %H:%M", e.at) .. "  " .. e.text)
  end
  return out
end

function R.Start()
  R.digestAt = GetTime() + 40 + math.random() * 50
end

local pruneAt = 0
function R.Tick()
  ReadFights()
  if LeafVE.perf.quiet or not IsInGuild() then return end
  local now = GetTime()
  if now >= pruneAt then
    pruneAt = now + 600
    for boss in pairs(DB().claims) do Prune(boss) end
  end
  if now >= (R.digestAt or math.huge) then R.SendDigest() end
  for key, job in pairs(later) do
    if now >= job.at then
      later[key] = nil
      job.fn()
      break
    end
  end
end

LeafVE.On("BOSS_START", R.OnPull)
LeafVE.On("BOSS_DOWN", R.OnBoss)
LeafVE.On("RECORD", function(c, boss, _, before)
  local what = c.kind == "d" and "damage" or "healing"
  LeafVE.Extras.Feed("Interface\\Icons\\INV_Crown_01", c.name .. " set the " .. what .. " record on " .. boss.name, c.at)
  if before or LeafVE.SamePlayer(c.name, LeafVE.Me()) then
    LeafVE.Print(c.name .. " set the guild's " .. what .. " record on " .. boss.name .. ": |cffffd700" .. LeafVE.Kit.Num(c.v) .. "|r a second.")
  end
end)
