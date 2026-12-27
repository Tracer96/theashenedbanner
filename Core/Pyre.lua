-- The Ashen Banner (WoW: Forever): the Pyre, the guild's monthly goal.
--
-- Playing with guildmates feeds the fire, and more guildmates feed it more.
-- Raising the banner to the end of the theme adds a little once a day. When the
-- guild reaches the month's goal, every ember counts double for the next three
-- days.
--
-- Each member's fuel only ever goes up, so copies can be passed on by anyone in
-- any order and the higher number is always the right one. Members who were
-- offline catch up from whoever is online.
--
-- Messages (guild channel):
--  PY:<month>:<play>:<raises>                        own fuel
--  PYH:<month>:<hash>:<goal>:<set at>:<reached at>   compare what we hold
--  PYC:<month>:<hash>:<name=play.raises;...>         everyone's fuel
--  RB:S / RB:D / RB:X                                raise started / done / dropped

local Y = {}
LeafVE.Pyre = Y
local Now = LeafVE_Clock.Now
local DAY = 86400

Y.PER_MEMBER = 1000        -- goal for each active member
Y.MIN_MEMBERS = 3
Y.ACTIVE = 14 * DAY        -- active: seen by the addon this close to the month's start
Y.REWARD = 3 * DAY         -- how long embers count double
Y.DAY_CAP = 300            -- fuel one member can add in a day by playing
Y.RAISE, Y.RAISE_TOGETHER = 25, 35
Y.EARLY = 3 * DAY          -- while a new month's goal is still being settled
Y.LISTEN = 180             -- seconds after login to hear from others first
Y.EVERY = 600
Y.LATE = 3 * DAY           -- fuel from offline members can still finish last month

local later, startedAt, peers = {}, nil, {}
local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end
local function Later(key, low, high, fn)
  if not later[key] then later[key] = { at = GetTime() + low + math.random() * (high - low), fn = fn } end
end

-------------------------------------------------
-- Months
-------------------------------------------------
function Y.Month(ts)
  local d = LeafVE_Clock.Date(ts or Now())
  return string.format("%04d%02d", d.year, d.month)
end
local function Start(month)
  return LeafVE_Clock.Midnight(tonumber(string.sub(month, 1, 4)), tonumber(string.sub(month, 5, 6)), 1)
end
local function End(month) return Start(Y.Month(Start(month) + 32 * DAY)) end
local function Previous() return Y.Month(Start(Y.Month()) - DAY / 2) end
Y.Start, Y.End = Start, End

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.pyre) ~= "table" then db.pyre = {} end
  local p = db.pyre
  for _, k in ipairs({ "book", "goal", "hit", "won", "today" }) do if type(p[k]) ~= "table" then p[k] = {} end end
  p.since = p.since or Now()
  return p, db
end
Y.DB = DB

local function Book(month)
  local p = DB()
  p.book[month] = p.book[month] or {}
  return p.book[month]
end

function Y.Fuel(month)
  local n = 0
  -- Members who have since left still count: they fed it too.
  for _, r in pairs(Book(month or Y.Month())) do n = n + r.play + r.raise end
  return n
end

function Y.Goal(month)
  local g = DB().goal[month or Y.Month()]
  return g and g.n or nil
end

-- One member's own fuel this month.
function Y.Of(name)
  local r = Book(Y.Month())[name or ""]
  return r and r.play + r.raise or 0
end

-------------------------------------------------
-- Double embers: from the moment the goal is reached, for three days
-------------------------------------------------
-- The end of the double embers covering a moment, or nil.
function Y.Double(ts)
  ts = ts or Now()
  local ends
  for _, at in pairs(DB().hit) do
    if ts >= at and ts < at + Y.REWARD then ends = math.max(ends or 0, at + Y.REWARD) end
  end
  return ends
end

function Y.Left()
  local ends = Y.Double()
  if not ends then return "" end
  local h = math.ceil((ends - Now()) / 3600)
  if h <= 1 then return "less than an hour" end
  if h < 48 then return h .. " hours" end
  return math.floor(h / 24) .. " days" .. (h % 24 > 0 and " " .. h % 24 .. "h" or "")
end

function Y.Won()
  local n = 0
  for _ in pairs(DB().won) do n = n + 1 end
  return n
end

-- Someone inside a dungeon or offline may hear late that the goal was reached.
-- Whatever they earned since that moment is doubled as soon as they do.
function Y.CatchUp()
  local p, db = DB()
  if not next(p.hit) then return end
  local sum = 0
  for _, e in ipairs(db.history) do
    if not e.x2 and Y.Double(e.at) then
      local day = db.days[LeafVE.DayKey(e.at)]
      if day then
        day[e.kind] = (day[e.kind] or 0) + e.amount
        db.life[e.kind] = (db.life[e.kind] or 0) + e.amount
        sum = sum + e.amount
        e.amount, e.x2 = e.amount * 2, true
      end
    end
  end
  if sum > 0 then
    LeafVE.Print(string.format("+%s Ashen Embers: double embers for what you earned since the Pyre was lit", LeafVE.Amount(sum)))
    LeafVE.Fire("POINTS")
  end
end

-------------------------------------------------
-- Feeding the fire
-------------------------------------------------
local function Mine()
  local me = LeafVE.Me()
  if not me or not IsInGuild() then return end
  local book = Book(Y.Month())
  book[me] = book[me] or { play = 0, raise = 0 }
  return book[me]
end

local function Today()
  local p = DB()
  local key = LeafVE.DayKey()
  if p.today.day ~= key then p.today = { day = key, play = 0 } end
  return p.today
end

local function SendMine()
  local r = Mine()
  if r then Send("PY:" .. Y.Month() .. ":" .. math.floor(r.play) .. ":" .. r.raise) end
end

-- Embers earned with guildmates, before any doubling.
function Y.Feed(amount)
  local r, d = Mine(), Today()
  if not r then return end
  amount = math.min(amount, Y.DAY_CAP - d.play)
  if amount <= 0 then return end
  d.play = d.play + amount
  r.play = r.play + amount
  Later("mine", 15, 40, SendMine)
  Y.CheckGoal()
  LeafVE.Fire("PYRE", true)
end

function Y.RaisedToday() return Today().raise and true or false end

-- Guildmates in the group who raised it with us.
local function Together()
  for _, name in ipairs(LeafVE.GroupGuildies()) do
    local peer = peers[name]
    if peer and peer.state ~= "X" and GetTime() - peer.at < 2 * LeafVE.Raise.LENGTH then return true end
  end
  return false
end

-- The banner was raised to the end. Returns what to show under it.
function Y.Raised()
  local r, d = Mine(), Today()
  if not r then return "The Banner stands." end
  Y.Tell("D")
  local worth = Together() and Y.RAISE_TOGETHER or Y.RAISE
  local had = d.raise or 0
  if had == 0 then
    local _, db = DB()
    db.tally.raises = (db.tally.raises or 0) + 1
  end
  if worth <= had then return "Raised again. Today's fuel is already on the Pyre." end
  d.raise = worth
  r.raise = r.raise + worth - had
  Later("mine", 1, 4, SendMine)
  Y.CheckGoal()
  LeafVE.Fire("PYRE", true)
  local text = worth == Y.RAISE_TOGETHER and "Raised together" or "The Banner is raised"
  local goal = Y.Goal()
  return text .. ". +" .. (worth - had) .. " fuel for the Pyre" .. (goal and ": " .. LeafVE.Kit.Num(math.floor(Y.Fuel())) .. " of " .. LeafVE.Kit.Num(goal) or "") .. "."
end

-- Tell guildmates in the group, so they can raise it too.
function Y.Tell(state)
  if IsInGuild() and #(LeafVE.GroupGuildies()) > 0 then Send("RB:" .. state) end
end

-------------------------------------------------
-- The goal, and reaching it
-------------------------------------------------
-- Everyone must settle on the same goal. In a month's first days the largest
-- wins, since it comes from whoever knows the most members. After that a goal
-- never moves: the earliest one stands.
local function Better(month, a, b)
  if not b then return true end
  local cut = Start(month) + Y.EARLY
  local ea, eb = a.at < cut, b.at < cut
  if ea ~= eb then return ea end
  if ea then
    if a.n ~= b.n then return a.n > b.n end
    return a.at < b.at
  end
  if a.at ~= b.at then return a.at < b.at end
  return a.n > b.n
end

local function SetGoal()
  local p, db = DB()
  local month = Y.Month()
  -- A goal starts with a month. Someone who installed later waits to hear it.
  if p.goal[month] or p.since >= Start(month) then return end
  local n, me = 1, LeafVE.Me()
  for name, rec in pairs(db.members) do
    if rec.at >= Start(month) - Y.ACTIVE and LeafVE.Member(name) and not LeafVE.SamePlayer(name, me) then n = n + 1 end
  end
  p.goal[month] = { n = math.max(Y.MIN_MEMBERS, n) * Y.PER_MEMBER, at = Now() }
  Later("hash", 1, 5, Y.SendHash)
  LeafVE.Fire("PYRE")
end

local function Reached(month, at)
  local p = DB()
  local cur = p.hit[month]
  if cur and cur <= at then return end
  p.hit[month], p.won[month] = at, p.won[month] or at
  Later("hash", 1, 5, Y.SendHash)
  if not cur then
    if Y.Double() then LeafVE.Print("|cffffb347The Pyre is ablaze!|r Every ember counts double for " .. Y.Left() .. ".") end
    LeafVE.Fire("PYRE_LIT", month)
  end
  Y.CatchUp()
  LeafVE.Fire("PYRE", true)
end

function Y.CheckGoal()
  -- Wait until others have had time to say when it was reached.
  if not startedAt or GetTime() - startedAt < Y.LISTEN then return end
  for _, month in ipairs({ Y.Month(), Previous() }) do
    local goal = Y.Goal(month)
    if goal and not DB().hit[month] and Now() < End(month) + Y.LATE and Y.Fuel(month) >= goal then Reached(month, Now()) end
  end
end

-------------------------------------------------
-- Sharing
-------------------------------------------------
local function Hash(text)
  local h = 7
  for i = 1, #text do h = (h * 31 + string.byte(text, i)) % 16777213 end
  return h
end

function Y.Hash(month)
  local sum = 0
  for name, r in pairs(Book(month)) do
    local play = math.floor(r.play)
    if play + r.raise > 0 then sum = (sum + Hash(name .. ":" .. play .. ":" .. r.raise)) % 16777213 end
  end
  return sum
end

-- Last month still matters while its reward may be running.
local function Months()
  local out = { Y.Month() }
  if Now() - Start(out[1]) < 8 * DAY then out[2] = Previous() end
  return out
end

function Y.SendHash()
  local p = DB()
  for _, month in ipairs(Months()) do
    local g = p.goal[month]
    Send(table.concat({ "PYH", month, Y.Hash(month), g and g.n or 0, g and g.at or 0, p.hit[month] or 0 }, ":"))
  end
  Y.hashAt = GetTime() + Y.EVERY + math.random() * 120
end

local function SendCopies(month)
  local head, cur = "PYC:" .. month .. ":" .. Y.Hash(month) .. ":", ""
  for name, r in pairs(Book(month)) do
    local play = math.floor(r.play)
    if play + r.raise > 0 then
      local text = name .. "=" .. play .. "." .. r.raise
      if cur ~= "" and #cur + #text > 200 then
        Send(head .. cur)
        cur = ""
      end
      cur = cur == "" and text or cur .. ";" .. text
    end
  end
  Send(head .. cur)
end

local function Whole(text, max)
  local n = string.match(text or "", "^%d+$") and tonumber(text)
  return n and n <= max and n or nil
end

local function Merge(month, name, play, raise)
  local days = math.floor((math.min(Now(), End(month) - 1) - Start(month)) / DAY) + 2
  play, raise = Whole(play, days * Y.DAY_CAP), Whole(raise, days * Y.RAISE_TOGETHER)
  if not play or not raise or play + raise == 0 then return false end
  local book, me = Book(month), LeafVE.Me()
  if LeafVE.SamePlayer(name, me) then name = me end
  local r = book[name] or { play = 0, raise = 0 }
  if book[name] and play <= math.floor(r.play) and raise <= r.raise then return false end
  book[name] = r
  if play > math.floor(r.play) then r.play = play end
  r.raise = math.max(r.raise, raise)
  return true
end

local function Changed()
  Y.CheckGoal()
  LeafVE.Fire("PYRE", true)
end

function Y.OnMessage(cmd, f, sender)
  if cmd == "LBQ" then return Later("hash", 3, 20, Y.SendHash) end
  if cmd == "RB" then
    local m = LeafVE.Member(sender)
    if not m or not (f[2] == "S" or f[2] == "D" or f[2] == "X") then return end
    if f[2] == "S" or not peers[m.name] then peers[m.name] = { at = GetTime() } end
    peers[m.name].state = f[2]
    if f[2] == "S" then
      for _, name in ipairs(LeafVE.GroupGuildies()) do
        if name == m.name then LeafVE.Raise.Invite(m.name) end
      end
    end
    return
  end
  if cmd ~= "PY" and cmd ~= "PYH" and cmd ~= "PYC" then return end
  local month = f[2]
  if month ~= Y.Month() and month ~= Previous() then return end

  if cmd == "PY" then
    local m = LeafVE.Member(sender)
    if m and Merge(month, m.name, f[3], f[4]) then Changed() end
  elseif cmd == "PYC" then
    local new = false
    for _, text in ipairs({ strsplit(";", f[4] or "") }) do
      local name, play, raise = string.match(text, "^([^=]+)=(%d+)%.(%d+)$")
      if name and Merge(month, name, play, raise) then new = true end
    end
    if tostring(Y.Hash(month)) == f[3] then later["copies" .. month] = nil
    else Later("copies" .. month, 4, 14, function() SendCopies(month) end) end
    if new then
      Later("hash", 4, 14, Y.SendHash)
      Changed()
    end
  else
    local p = DB()
    local n, at, hit = Whole(f[4], 1e8), Whole(f[5], 1e11), Whole(f[6], 1e11)
    if not n or not at or not hit then return end
    local g, same = p.goal[month], true
    local ok = n > 0 and at >= Start(month) and at < End(month) and at <= Now() + 300
    if ok and not (g and g.n == n and g.at == at) then
      same = false
      if Better(month, { n = n, at = at }, g) then
        p.goal[month] = { n = n, at = at }
        Changed()
      end
    elseif g and n == 0 then same = false end
    local mine = p.hit[month]
    if hit > 0 and hit >= Start(month) and hit < End(month) + Y.LATE + 300 and hit <= Now() + 300 then
      if hit ~= mine then same = false end
      Reached(month, hit)
    elseif mine then same = false end
    if tostring(Y.Hash(month)) ~= f[3] then
      Later("copies" .. month, 1, 10, function() SendCopies(month) end)
    elseif same then
      -- Someone just said exactly what we would have.
      if month == Y.Month() then later.hash = nil end
      Y.hashAt = GetTime() + Y.EVERY + math.random() * 120
      return
    end
    if not same then Later("hash", 2, 12, Y.SendHash) end
  end
end

-------------------------------------------------
-- Timing
-------------------------------------------------
function Y.Begin()
  startedAt = GetTime()
  Y.hashAt = startedAt + 6 + math.random() * 10
  Y.CatchUp()
end

local slowAt = 0
function Y.Tick()
  if not LeafVE.ready or not startedAt then return end
  local now = GetTime()
  if now >= slowAt then
    slowAt = now + 20
    local p = DB()
    local guild = IsInGuild() and GetGuildInfo("player") or nil
    if guild and not LeafVE.Secret(guild) and p.guild ~= guild then
      -- A different guild has its own fire.
      if p.guild then p.book, p.goal, p.hit, p.won, p.since = {}, {}, {}, {}, Now() end
      p.guild = guild
    end
    local keep = Previous()
    for _, list in ipairs({ p.book, p.goal, p.hit }) do
      for month in pairs(list) do if month < keep then list[month] = nil end end
    end
    local double = Y.Double() and true or false
    if Y.wasDouble and not double then LeafVE.Print("The Pyre settles. Embers count as usual again.") end
    if double ~= Y.wasDouble then
      Y.wasDouble = double
      LeafVE.Fire("PYRE")
    end
    Y.CatchUp()
    if IsInGuild() and now - startedAt >= Y.LISTEN then
      SetGoal()
      Y.CheckGoal()
    end
  end
  if LeafVE.perf.quiet or not IsInGuild() then return end
  if now >= (Y.hashAt or 0) then Y.SendHash() end
  for key, job in pairs(later) do
    if now >= job.at then
      later[key] = nil
      job.fn()
      break -- one per tick
    end
  end
end

-------------------------------------------------
-- What to show
-------------------------------------------------
-- The month the addon arrives has no goal; the first one starts with the next.
-- Until then the fire burns high just for show.
function Y.Before() return not Y.Goal() and DB().since >= Start(Y.Month()) end

-- share of the goal (nil before the first goal), short text, reward running
function Y.Status()
  if Y.Double() then return 1, "x2 for " .. Y.Left(), true end
  local goal = Y.Goal()
  if DB().hit[Y.Month()] then return 1, "Goal reached", false end
  if not goal then return nil, Y.Before() and "Pyre starts " .. date("%b 1", End(Y.Month()) + 43200) or "The Pyre", false end
  local fuel = math.floor(Y.Fuel())
  return math.min(1, fuel / goal), LeafVE.Kit.Num(fuel) .. " / " .. LeafVE.Kit.Num(goal), false
end

function Y.Lines()
  local out, goal, fuel = {}, Y.Goal(), LeafVE.Kit.Num(math.floor(Y.Fuel()))
  if not IsInGuild() then return { "Join the guild to feed the Pyre." } end
  table.insert(out, goal and "The guild has burned " .. fuel .. " of " .. LeafVE.Kit.Num(goal) .. " fuel this month."
    or "The guild has burned " .. fuel .. " fuel this month. " .. (DB().since >= Start(Y.Month()) and "The first goal starts next month." or "This month's goal is being set."))
  if Y.Double() then table.insert(out, "Ablaze! Every ember counts double for " .. Y.Left() .. ".")
  elseif DB().hit[Y.Month()] then table.insert(out, "Goal reached this month. A new fire starts next month.")
  else table.insert(out, "Reach the goal and every ember counts double for three days.") end
  table.insert(out, "Your fuel: " .. LeafVE.Kit.Num(math.floor(Y.Of(LeafVE.Me()))) .. ". Today: " .. math.floor(Today().play) .. " of " .. Y.DAY_CAP
    .. (Y.RaisedToday() and ", banner raised." or ", banner not raised yet."))
  return out
end
