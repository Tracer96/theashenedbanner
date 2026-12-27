-- The Ashen Banner (WoW: Forever): guild work orders and the bell.
--
-- An order goes: open, taken by a crafter, made, received. Only the member who
-- asked can cancel or confirm it; only the crafter can take it, make it or give
-- it back. Each change raises its version, so the newest copy always wins and
-- anyone can pass orders on to members who were offline.
--
-- Messages (guild channel):
--  WOH:<hash>                      compare orders
--  WO:<id>:<version>:<changed>:<state>:<asked by>:<crafter>:<asked for>:
--     <what>:<count>:<made>:<materials>:<tip>:<posted>:<note>

local O = {}
LeafVE.Orders = O
local C = LeafVE.Crafts
local Now = LeafVE_Clock.Now
local DAY = 86400

O.OPEN_DAYS, O.TAKEN_DAYS, O.MADE_DAYS, O.KEEP_DAYS = 14, 5, 7, 14
O.HOLD = 2 * DAY           -- how long an order for one crafter stays theirs alone
O.MAX_OPEN = 10
O.NOTE_MAX = 40
O.EMBERS, O.EMBERS_DAY, O.PAIR_DAY = 15, 90, 3
O.EVERY = 900

local later, heard = {}, {}
local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end
local function Later(key, low, high, fn)
  if not later[key] then later[key] = { at = GetTime() + low + math.random() * (high - low), fn = fn } end
end

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.orders) ~= "table" then db.orders = {} end
  local o = db.orders
  for _, k in ipairs({ "list", "bell", "told", "paid" }) do if type(o[k]) ~= "table" then o[k] = {} end end
  return o
end
O.DB = DB

-------------------------------------------------
-- The bell
-------------------------------------------------
-- key stops the same news ringing twice, even after a relog.
-- It leads to an order (id), a profession window (craft), a member-to-be (join)
-- or a page of the window.
function O.Ring(key, icon, text, id, loud, craft, join, page)
  local o = DB()
  if o.told[key] then return end
  o.told[key] = Now()
  table.insert(o.bell, 1, { icon = icon, text = text, order = id, craft = craft, join = join, page = page, at = Now(), new = true })
  while #o.bell > 50 do table.remove(o.bell) end
  if loud then LeafVE.Print(text) end
  LeafVE.Fire("BELL", true)
end
function O.Unread()
  local n = 0
  for _, b in ipairs(DB().bell) do if b.new then n = n + 1 end end
  return n
end
-- Takes a profession's request to be scanned off the list.
function O.DropScan(p)
  local o = DB()
  o.told["scan" .. p.id] = nil
  for i = #o.bell, 1, -1 do
    local b = o.bell[i]
    if b.craft == p.id or not b.order and string.find(b.text, "^Open your " .. p.name) then table.remove(o.bell, i) end
  end
  LeafVE.Fire("BELL")
end
LeafVE.On("SCANNED", O.DropScan)

function O.ReadAll()
  for _, b in ipairs(DB().bell) do b.new = nil end
  LeafVE.Fire("BELL")
end
function O.ClearBell()
  DB().bell = {}
  LeafVE.Fire("BELL")
end

-------------------------------------------------
-- Orders
-------------------------------------------------
-- open, taken, made, done, cancelled or expired, as of now.
function O.State(o)
  local now = Now()
  if o.st == "o" then return now - math.max(o.at, o.up) > O.OPEN_DAYS * DAY and "expired" or "open" end
  -- Forgotten by the crafter: back on the board, until it is too old.
  if o.st == "c" then return now - o.up > O.OPEN_DAYS * DAY and "expired" or now - o.up > O.TAKEN_DAYS * DAY and "open" or "taken" end
  if o.st == "r" then return now - o.up > O.MADE_DAYS * DAY and "done" or "made" end
  return o.st == "d" and "done" or "cancelled"
end
function O.Live(o)
  local s = O.State(o)
  return s == "open" or s == "taken" or s == "made"
end
function O.Crafter(o) return O.State(o) ~= "open" and o.who ~= "" and o.who or nil end
function O.Title(o) return (o.q > 1 and o.q .. "x " or "") .. C.Info(o.what).name end
function O.ForMeOnly(o) return o.to ~= "" and Now() - o.at < O.HOLD end

function O.CanTake(o)
  local me = LeafVE.Me()
  if O.State(o) ~= "open" or o.by == me then return false end
  if O.ForMeOnly(o) and o.to ~= me then return false, "Held for " .. o.to .. " for now" end
  -- Anyone may gather; crafting takes the recipe.
  if string.find(o.what, "^i") or C.CanMake(me, o.what) then return true end
  return false, "You don't know this recipe"
end

-- mode: "board" (open to anyone) or "mine" (asked for or taken by me)
function O.List(mode, only)
  local out, me = {}, LeafVE.Me()
  for id, o in pairs(DB().list) do
    local s = O.State(o)
    if mode == "board" and s == "open" and LeafVE.Member(o.by) and (not only or O.CanTake(o)) then table.insert(out, o) end
    if mode == "mine" and (o.by == me or o.who == me and s ~= "open") and (O.Live(o) or Now() - o.up < 3 * DAY) then table.insert(out, o) end
  end
  local rank = { made = 1, taken = 2, open = 3, done = 4, cancelled = 5, expired = 5 }
  table.sort(out, function(a, b)
    if mode == "board" then
      local x, y = O.CanTake(a), O.CanTake(b)
      if x ~= y then return x end
    else
      local x, y = rank[O.State(a)], rank[O.State(b)]
      if x ~= y then return x < y end
    end
    if a.at ~= b.at then return a.at > b.at end
    return a.id < b.id
  end)
  return out
end

local function Clean(text, max)
  text = string.gsub(string.gsub(text or "", "[:|;]", " "), "%c", " ")
  return (string.gsub(string.sub(text, 1, max), "^%s*(.-)%s*$", "%1"))
end

local function Wire(o)
  return table.concat({ "WO", o.id, o.rev, o.up, o.st, o.by, o.who, o.to, o.what, o.q, o.made, o.mats, o.tip, o.at, o.note }, ":")
end

local News -- what a change means to this member

local function Save(o, old)
  DB().list[o.id] = o
  News(o, old)
  LeafVE.Fire("ORDERS")
end

-- Changes made here.
local function Change(id, st, fields)
  local old = DB().list[id]
  local o = {}
  for k, v in pairs(old) do o[k] = v end
  o.rev, o.up, o.st = old.rev + 1, math.max(Now(), old.up + 1), st
  for k, v in pairs(fields or {}) do o[k] = v end
  Save(o, old)
  Send(Wire(o))
  return o
end

function O.Post(what, q, mats, tip, note, to)
  local me = LeafVE.Me()
  if not me or not IsInGuild() then return nil, "You need to be in the guild to post an order." end
  local n = 0
  for _, o in pairs(DB().list) do if o.by == me and O.Live(o) then n = n + 1 end end
  if n >= O.MAX_OPEN then return nil, "You have " .. O.MAX_OPEN .. " orders running already." end
  local at = Now()
  local o = { id = string.format("%d-%d", at, math.random(1000, 9999)), rev = 1, up = at, st = "o", by = me, who = "", to = to or "", what = tostring(what),
    q = math.max(1, math.min(200, math.floor(q or 1))), made = 0, mats = mats == "you" and "you" or "me", tip = math.max(0, math.min(99999999, math.floor(tip or 0))),
    at = at, note = Clean(note, O.NOTE_MAX) }
  Save(o)
  Send(Wire(o))
  return o
end

function O.Take(id)
  local o = DB().list[id]
  if not o then return end
  local can, why = O.CanTake(o)
  if not can then return LeafVE.Print((why or "This order can't be taken") .. ".") end
  return Change(id, "c", { who = LeafVE.Me(), made = 0 })
end
function O.GiveBack(id)
  local o = DB().list[id]
  if o and o.who == LeafVE.Me() and (O.State(o) == "taken" or O.State(o) == "made") then return Change(id, "o", { who = "", made = 0 }) end
end
function O.SetMade(id, n)
  local o = DB().list[id]
  if not o or o.who ~= LeafVE.Me() or not (O.State(o) == "taken" or O.State(o) == "made") then return end
  n = math.max(0, math.min(o.q, n))
  if n == o.made and o.st == "c" and n < o.q then return end
  return Change(id, n >= o.q and "r" or "c", { made = n })
end
function O.Confirm(id)
  local o = DB().list[id]
  if o and o.by == LeafVE.Me() and (O.State(o) == "made" or O.State(o) == "taken") then return Change(id, "d", { made = o.q }) end
end
function O.Cancel(id)
  local o = DB().list[id]
  if o and o.by == LeafVE.Me() and O.Live(o) then return Change(id, "x") end
end

-- Making the item counts by itself, oldest order first.
LeafVE.On("CRAFTED", function(item, n)
  local me, todo = LeafVE.Me(), {}
  for _, o in pairs(DB().list) do
    if o.who == me and o.st == "c" and O.State(o) == "taken" and C.Info(o.what).item == item then table.insert(todo, o) end
  end
  table.sort(todo, function(a, b) return a.at < b.at end)
  for _, o in ipairs(todo) do
    if n <= 0 then break end
    local add = math.min(n, o.q - o.made)
    n = n - add
    local new = O.SetMade(o.id, o.made + add)
    if new then
      LeafVE.Print(O.Title(o) .. " for " .. o.by .. ": " .. new.made .. " of " .. o.q .. " made" .. (new.st == "r" and ". " .. o.by .. " has been told it's ready." or "."))
    end
  end
end)

-------------------------------------------------
-- What a change means to me
-------------------------------------------------
function O.Money(c)
  local g, s, p = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then table.insert(out, g .. "|cffffd700g|r") end
  if s > 0 then table.insert(out, s .. "|cffc0c0c0s|r") end
  if p > 0 then table.insert(out, p .. "|cffd08050c|r") end
  return #out > 0 and table.concat(out, " ") or "No tip"
end

function News(o, old)
  local me, s = LeafVE.Me(), O.State(o)
  local icon, title = C.Info(o.what).icon, O.Title(o)
  local was = old and O.State(old)
  local key = o.id .. "." .. o.rev
  if o.by == me then
    if s == "taken" and (was ~= "taken" or old.who ~= o.who) then O.Ring(key, icon, o.who .. " is making your " .. title .. ".", o.id, true)
    elseif s == "made" and was ~= "made" then O.Ring(key, icon, "Your " .. title .. " is ready. " .. o.who .. " has it.", o.id, true)
    elseif s == "open" and was and was ~= "open" and old.who ~= "" and old.who ~= me then O.Ring(key, icon, old.who .. " can't finish your " .. title .. ". It's open again.", o.id, true) end
  elseif s == "open" then
    -- One ring for each order I could fill, not one for every change to it.
    if o.to == me then O.Ring(o.id .. ".to", icon, o.by .. " asked you for " .. title .. ".", o.id, true)
    elseif O.CanTake(o) and C.CanMake(me, o.what) then O.Ring(o.id .. ".new", icon, o.by .. " needs " .. title .. ". You can make it.", o.id) end
  end
  if old and old.who == me and o.by ~= me then
    if s == "cancelled" then O.Ring(key, icon, o.by .. " cancelled the order for " .. title .. ".", o.id, true)
    elseif o.who ~= me and o.who ~= "" then O.Ring(key, icon, o.who .. " took " .. o.by .. "'s order for " .. title .. " first.", o.id, true) end
  end
  if o.who == me and o.by ~= me and o.st == "d" and not DB().paid[o.id] then
    DB().paid[o.id] = Now()
    local today, pair, all = LeafVE.DayKey(), 0, 0
    for id, at in pairs(DB().paid) do
      if id ~= o.id and LeafVE.DayKey(at) == today then
        all = all + 1
        local other = DB().list[id]
        if other and other.by == o.by then pair = pair + 1 end
      end
    end
    local pays = pair < O.PAIR_DAY and all * O.EMBERS < O.EMBERS_DAY
    if pays then LeafVE.Points.Add("G", O.EMBERS, "Made " .. title .. " for " .. o.by) end
    O.Ring(key, icon, o.by .. " received " .. title .. "." .. (pays and " +" .. O.EMBERS .. " embers." or ""), o.id, true)
  end
end

-- New recipes may make old orders fillable.
LeafVE.On("CRAFTS", function() O.lookAt = O.lookAt or GetTime() + 5 end)

-------------------------------------------------
-- Sharing
-------------------------------------------------
local function Hash()
  local sum, n = 0, 0
  for id, o in pairs(DB().list) do
    local h, s = 7, id .. o.rev .. o.who .. o.up
    for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 16777213 end
    sum, n = (sum + h) % 16777213, n + 1
  end
  return n .. "." .. sum
end
O.Hash = Hash
function O.SendHash()
  Send("WOH:" .. Hash())
  O.hashAt = GetTime() + O.EVERY + math.random() * 200
end

local function SendAll()
  local now = GetTime()
  for id, o in pairs(DB().list) do
    local h = heard[id]
    if not (h and h.rev == o.rev and h.up == o.up and now - h.at < 300) then
      heard[id] = { rev = o.rev, up = o.up, at = now }
      Send(Wire(o))
    end
  end
end

local function Whole(text, max)
  local n = string.match(text or "", "^%d+$") and tonumber(text)
  return n and n <= max and n or nil
end

-- Newer version wins. Two changes at the same version: the earlier one stands.
local function Beats(a, b)
  if a.rev ~= b.rev then return a.rev > b.rev end
  if a.up ~= b.up then return a.up < b.up end
  if a.st ~= b.st then return a.st < b.st end
  return a.who < b.who
end

local STATES = { o = true, c = true, r = true, d = true, x = true }
local function Read(f)
  local o = { id = f[2], rev = Whole(f[3], 9999), up = Whole(f[4], 1e11), st = f[5], by = f[6], who = f[7] or "", to = f[8] or "", what = f[9],
    q = Whole(f[10], 200), made = Whole(f[11], 200), mats = f[12], tip = Whole(f[13], 99999999), at = Whole(f[14], 1e11), note = Clean(f[15], O.NOTE_MAX) }
  if not string.match(o.id or "", "^%d+%-%d+$") or not o.rev or o.rev < 1 or not o.up or not STATES[o.st or ""] or not o.q or o.q < 1 or not o.made or not o.tip or not o.at then return end
  if o.mats ~= "me" and o.mats ~= "you" or not (string.match(o.what or "", "^i%d+$") or string.match(o.what or "", "^%d+$")) then return end
  local now = Now()
  if o.at > now + 300 or o.up > now + 300 or o.up < o.at or now - o.up > (O.OPEN_DAYS + O.KEEP_DAYS) * DAY then return end
  local by = LeafVE.Member(o.by or "")
  if not by then return end
  o.by = by.name
  if (o.st == "c" or o.st == "r" or o.st == "d") and o.who == "" and o.st ~= "d" then return end
  if o.st == "o" and o.who ~= "" then return end
  return o
end

function O.OnMessage(cmd, f, sender)
  if cmd == "LBQ" then
    heard = {}
    return Later("hash", 15, 50, O.SendHash)
  end
  if cmd == "WOH" then
    if f[2] == Hash() then
      later.hash = nil
      O.hashAt = GetTime() + O.EVERY + math.random() * 200
    else Later("all", 2, 25, SendAll) end
    return
  end
  if cmd ~= "WO" then return end
  local o, m = Read(f), LeafVE.Member(sender)
  if not o or not m then return end
  local cur = DB().list[o.id]
  if cur and (cur.by ~= o.by or cur.what ~= o.what or cur.q ~= o.q or cur.at ~= o.at) then return end -- never rewritten
  -- Nobody can cancel, confirm or take an order in someone else's name.
  local mine = LeafVE.Me()
  if m.name ~= mine and (o.by == mine and (o.st == "x" or o.st == "d") or o.who == mine and (o.st == "c" or o.st == "r")) and (not cur or o.rev > cur.rev) and cur then return end
  heard[o.id] = { rev = o.rev, up = o.up, at = GetTime() }
  if cur and not Beats(o, cur) then
    -- They are behind: tell them, unless they already have this one.
    if Beats(cur, o) then Later("back" .. o.id, 2, 12, function()
      local now = DB().list[o.id]
      if now then Send(Wire(now)) end
    end) end
    return
  end
  if later["back" .. o.id] then later["back" .. o.id] = nil end
  Save(o, cur)
  if not cur or cur.rev ~= o.rev then Later("hash", 60, 120, O.SendHash) end
end

-------------------------------------------------
-- Timing
-------------------------------------------------
function O.Counts()
  local open, can = 0, 0
  for _, o in ipairs(O.List("board")) do
    open = open + 1
    if O.CanTake(o) and C.CanMake(LeafVE.Me(), o.what) then can = can + 1 end
  end
  return open, can, #O.List("mine")
end

function O.Start()
  O.hashAt = GetTime() + 20 + math.random() * 30
  O.lookAt = GetTime() + 40
  O.nagAt = GetTime() + 45
end

local slowAt = 0
function O.Tick()
  local now = GetTime()
  if O.nagAt and now >= O.nagAt then
    O.nagAt = nil
    for _, p in ipairs(C.Unscanned()) do
      -- Asked again each login until it's done.
      O.DropScan(p)
      O.Ring("scan" .. p.id, p.icon, "Click to open " .. p.name .. " once, so the guild can see everything you make.", nil, false, p.id)
    end
    for id, o in pairs(DB().list) do
      if o.who == LeafVE.Me() and O.State(o) == "taken" and Now() - o.up > 2 * DAY then
        O.Ring(id .. ".late" .. o.rev, C.Info(o.what).icon, o.by .. " is still waiting for " .. O.Title(o) .. ".", id)
      end
    end
  end
  if O.lookAt and now >= O.lookAt then
    O.lookAt = nil
    for _, o in ipairs(O.List("board")) do News(o) end
    LeafVE.Fire("ORDERS")
  end
  if now >= slowAt then
    slowAt = now + 300
    local db, t = DB(), Now()
    for id, o in pairs(db.list) do if not O.Live(o) and t - o.up > ((o.st == "o" or o.st == "c") and O.OPEN_DAYS + O.KEEP_DAYS or O.KEEP_DAYS) * DAY then db.list[id] = nil end end
    for _, k in ipairs({ "told", "paid" }) do for id, at in pairs(db[k]) do if t - at > 60 * DAY then db[k][id] = nil end end end
  end
  if LeafVE.perf.quiet or not IsInGuild() then return end
  if now >= (O.hashAt or math.huge) then O.SendHash() end
  for key, job in pairs(later) do
    if now >= job.at then
      later[key] = nil
      job.fn()
      break
    end
  end
end
