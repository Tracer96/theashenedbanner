-- The Ashen Banner (WoW: Forever): recruiting.
--
-- What the game allows sets the shape of this:
--  * a post in a public channel needs a click, so each post is one click;
--  * so does a /who search;
--  * addons may not send guild invites at all, so the officer pastes the
--    ready-made command.
-- Whispers go to one person at a time, never twice to the same person by
-- anyone in the guild, and never again to someone who says no.
--
-- Messages (guild channel):
--  RS:<state>:<name>:<time>                    I contacted them / they said no
--  RSQ                                         who has been contacted?
--  RSL:<part>:<parts>:<name=state.time;...>    everyone contacted lately
--  RJ:<name>:<level>:<class>                   someone asked to join

local X = {}
LeafVE.Recruit = X
local Now, Secret = LeafVE_Clock.Now, LeafVE.Secret
local DAY = 86400

-- Only these characters see or use any of this. For everyone else the page,
-- its notices and its messages don't exist.
X.OWNERS = { "Methl Menthol" }
function X.Mine()
  local name = LeafVE.Me()
  -- The roster may list the first name alone, so ask for the surname too.
  local first, last = UnitName("player")
  if name and not Secret(first) and not Secret(last) and type(last) == "string" and last ~= "" and LeafVE.SamePlayer(name, first) then name = first .. " " .. last end
  for _, o in ipairs(X.OWNERS) do if LeafVE.SamePlayer(name, o) then return true end end
  return false
end

X.TEXT_MAX = 255
X.GAPS = { 5, 10, 15, 30 }     -- minutes between posts in one channel
X.WHISPER_GAP = 0           -- one click, one whisper; no wait between them
X.AGAIN = 90 * DAY             -- how long before anyone may contact them again
X.WHO_WAIT = 8
X.STEP = 5                     -- levels in one search
X.ASK_WINDOW = 2 * 3600        -- after a post, "invite" whispers count this long
X.PHRASES = "ginv, guild invite, join guild"

local ADS = {
  "<{guild}> is recruiting! All levels welcome. Dungeons, raids, PvP and weekly level-bracket races with gold prizes. Whisper me \"invite\" to join.",
  "Leveling alone? <{guild}> has {online} online now. Group up for dungeons and quests with people who stick around. Whisper \"invite\" and come along.",
  "<{guild}> wants new faces, any class, any level. Friendly, active, building toward raids. Whisper me \"join\" and I'll bring you in.",
}
local HELLO = "Hi {name}! <{guild}> is a friendly, active guild and we'd be glad to have another {class}. If you're interested, reply \"invite\". If not, no worries and happy leveling!"

local asked, posted = nil, -1e9
X.found = {}

local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.recruit) ~= "table" then db.recruit = {} end
  local r = db.recruit
  for _, k in ipairs({ "ads", "chans", "seen", "want", "stats", "joined" }) do if type(r[k]) ~= "table" then r[k] = {} end end
  for i, text in ipairs(ADS) do r.ads[i] = r.ads[i] or text end
  r.slot, r.gap, r.hello = r.slot or 1, r.gap or 10, r.hello or HELLO
  r.lo, r.hi = r.lo or 10, r.hi or 30
  r.phrases = r.phrases or X.PHRASES
  return r
end
X.DB = DB

function X.Today()
  local r, key = DB(), LeafVE.DayKey()
  if r.stats.day ~= key then r.stats = { day = key, posts = 0, whispers = 0, asked = 0, joined = 0 } end
  return r.stats
end

function X.CanInvite()
  if not IsInGuild() then return false end
  local yes = type(CanGuildInvite) == "function" and CanGuildInvite()
  return not Secret(yes) and yes and true or false
end

-------------------------------------------------
-- Writing
-------------------------------------------------
local function Tidy(text) return (string.gsub(string.gsub(string.gsub(text or "", "|", ""), "%c", " "), "%s+", " ")) end

function X.Fill(text, who)
  local online, all = 0, #LeafVE.roster.list
  for _, m in ipairs(LeafVE.roster.list) do if m.online then online = online + 1 end end
  local guild = IsInGuild() and GetGuildInfo("player")
  if Secret(guild) or not guild then guild = "The Ashened Banner" end
  local words = { guild = guild, online = online, members = all, name = who and string.match(who.name, "^%S+") or "there",
    class = who and who.class or "adventurer", level = who and who.level or "", zone = who and who.zone or "" }
  return (string.gsub(Tidy(text), "{(%a+)}", function(w) return words[string.lower(w)] ~= nil and tostring(words[string.lower(w)]) or nil end))
end

local function Say(text, kind, target)
  if #text == 0 then return false, "There's nothing to send" end
  if #text > X.TEXT_MAX then return false, "That's too long for one chat message" end
  local fn = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  local ok = pcall(fn, text, kind, nil, target)
  return ok, not ok and "The game refused to send that" or nil
end

-------------------------------------------------
-- Posting in channels
-------------------------------------------------
-- Public channels this character is in, General and group-finding ones first.
function X.Channels()
  local out = {}
  for i = 1, 20 do
    local id, name = GetChannelName(i)
    if id and id > 0 and name and not Secret(name) then
      local base = string.match(name, "^(.-)%s+%-%s") or name
      local low = string.lower(base)
      local rank = string.find(low, "general") and 1 or string.find(low, "looking") and 2 or string.find(low, "recruit") and 3 or string.find(low, "trade") and 4
        or string.find(low, "world") and 5
      if rank then table.insert(out, { id = id, name = base, rank = rank }) end
    end
  end
  table.sort(out, function(a, b) return a.rank < b.rank or a.rank == b.rank and a.id < b.id end)
  return out
end

local function Chosen(c)
  local r = DB()
  if r.chans[c.name] == nil then return c.rank <= 3 end
  return r.chans[c.name]
end
X.Chosen = Chosen
function X.Choose(name, yes)
  DB().chans[name] = yes
  LeafVE.Fire("RECRUIT")
end

-- Seconds until a channel may be posted in again.
function X.Wait(name)
  local last = DB().last and DB().last[name]
  return last and math.max(0, last + DB().gap * 60 - Now()) or 0
end

-- The next chosen channel that's ready, and otherwise how long until one is.
function X.NextChannel()
  local soon
  for _, c in ipairs(X.Channels()) do
    if Chosen(c) then
      local w = X.Wait(c.name)
      if w <= 0 then return c end
      soon = math.min(soon or w, w)
    end
  end
  return nil, soon
end

-- One click, one post.
function X.Post()
  if not X.Mine() then return end
  local c, soon = X.NextChannel()
  if not c then return LeafVE.Print(soon and "Every channel is still cooling down." or "Pick a channel to post in first.") end
  local r = DB()
  local ok, why = Say(X.Fill(r.ads[r.slot]), "CHANNEL", c.id)
  if not ok then return LeafVE.Print(why .. ".") end
  r.last = r.last or {}
  r.last[c.name] = Now()
  posted = Now()
  X.Today().posts = X.Today().posts + 1
  r.remind = true
  LeafVE.Fire("RECRUIT")
end

-------------------------------------------------
-- Who has been contacted
-------------------------------------------------
-- states: w whispered, n asked not to be contacted, s skipped, j joined
local function Key(name) return string.lower(name) end
local function Mark(name, state, at, quiet)
  local seen = DB().seen
  local cur = seen[Key(name)]
  at = at or Now()
  if cur and (cur.st == "n" and state ~= "j" or cur.at >= at and cur.st == state) then return false end
  if cur and cur.at > at and state ~= "n" then return false end
  seen[Key(name)] = { name = name, st = state, at = at }
  if not quiet then Send("RS:" .. state .. ":" .. name .. ":" .. at) end
  return true
end
X.Mark = Mark

function X.Blocked(name)
  local s = DB().seen[Key(name)]
  if not s then return false end
  return s.st == "n" or Now() - s.at < X.AGAIN, s
end

-------------------------------------------------
-- Finding players
-------------------------------------------------
local pending, nextAt = nil, 0
function X.WhoWait() return math.max(0, nextAt - GetTime()) end

function X.SetRange(lo, hi)
  local r = DB()
  r.lo = math.max(1, math.min(60, lo or r.lo))
  r.hi = math.max(r.lo, math.min(60, hi or r.hi))
  r.at = nil
  LeafVE.Fire("RECRUIT")
end

-- The levels the next search covers.
function X.NextRange()
  local r = DB()
  local from = r.at and r.at >= r.lo and r.at <= r.hi and r.at or r.lo
  return from, math.min(r.hi, from + X.STEP - 1)
end

-- One click, one search.
function X.Search()
  if not X.Mine() then return end
  if X.WhoWait() > 0 then return end
  local from, to = X.NextRange()
  pending = { from = from, to = to, at = GetTime() }
  nextAt = GetTime() + X.WHO_WAIT
  C_FriendList.SetWhoToUi(true)
  local ok = pcall(C_FriendList.SendWho, from .. "-" .. to)
  if not ok then
    pending = nil
    LeafVE.Print("The game refused that search.")
  end
  LeafVE.Fire("RECRUIT")
end

local function Restore()
  C_FriendList.SetWhoToUi(false)
end

function X.OnWho()
  if not pending then return end
  local p = pending
  pending = nil
  local n, new, free = C_FriendList.GetNumWhoResults(), 0, 0
  local have = {}
  for _, f in ipairs(X.found) do have[Key(f.name)] = true end
  for i = 1, n or 0 do
    local w = C_FriendList.GetWhoInfo(i)
    if w and not Secret(w.fullName) and w.fullName and (w.fullGuildName or "") == "" then
      free = free + 1
      if not have[Key(w.fullName)] and not X.Blocked(w.fullName) and not LeafVE.Member(w.fullName) then
        new = new + 1
        table.insert(X.found, { name = w.fullName, level = w.level, class = w.classStr, file = w.filename, race = w.raceStr, zone = w.area })
      end
    end
  end
  Restore()
  while #X.found > 200 do table.remove(X.found, 1) end
  local r = DB()
  r.at = p.to >= r.hi and r.lo or p.to + 1
  X.said = "Levels " .. p.from .. "-" .. p.to .. ": " .. (n or 0) .. " online, " .. free .. " without a guild, " .. new .. " new."
  LeafVE.Fire("RECRUIT")
end

function X.Drop(name)
  for i = #X.found, 1, -1 do if X.found[i].name == name then table.remove(X.found, i) end end
  LeafVE.Fire("RECRUIT")
end

function X.WhisperWait()
  return math.max(0, (DB().lastWhisper or 0) + X.WHISPER_GAP - Now())
end

-- One click, one person.
function X.Hello(who)
  if not X.Mine() then return end
  local wait = X.WhisperWait()
  if wait > 0 then return LeafVE.Print("Give it " .. math.ceil(wait) .. " more seconds.") end
  if X.Blocked(who.name) then
    X.Drop(who.name)
    return LeafVE.Print(who.name .. " has already been contacted by the guild.")
  end
  local ok, why = Say(X.Fill(DB().hello, who), "WHISPER", who.name)
  if not ok then return LeafVE.Print(why .. ".") end
  DB().lastWhisper = Now()
  X.Today().whispers = X.Today().whispers + 1
  Mark(who.name, "w")
  X.Drop(who.name)
end

function X.Never(name)
  Mark(name, "n")
  DB().want[name] = nil
  X.Drop(name)
end
function X.Skip(name)
  Mark(name, "s", nil, true)
  X.Drop(name)
end

-------------------------------------------------
-- People who want in
-------------------------------------------------
local function Want(name, level, class, from)
  local r = DB()
  if r.want[name] or LeafVE.Member(name) then return end
  r.want[name] = { name = name, level = level, class = class, at = Now(), from = from }
  if X.CanInvite() then
    LeafVE.Orders.Ring("join." .. Key(name) .. "." .. LeafVE.DayKey(), "Interface\\Icons\\INV_Misc_GroupLooking", name .. " wants to join the guild. Click to invite them.", nil, true, nil, name)
  end
  LeafVE.Fire("RECRUIT")
end

-- The next person waiting whose invite hasn't been shown yet, oldest first.
function X.NextUp()
  local first
  for _, w in pairs(DB().want) do
    if not w.shown and (not first or w.at < first.at or w.at == first.at and w.name < first.name) then first = w end
  end
  return first
end

local function Plain(text) return " " .. string.gsub(string.gsub(string.lower(text or ""), "['’]", ""), "[^%w]+", " ") .. " " end

-- Your own phrases ask for the guild whoever says them, whenever.
function X.Phrase(text)
  local t = Plain(text)
  for p in string.gmatch(DB().phrases, "[^,;]+") do
    p = Plain(p)
    if string.find(p, "%w") and string.find(t, (string.gsub(p, "^%s*(.-)%s*$", " %1 ")), 1, true) then return true end
  end
  return false
end

-- Reads a reply: "yes", "no" or nothing.
function X.Read(text)
  local t = Plain(text)
  local function Has(...) for _, w in ipairs({ ... }) do if string.find(t, " " .. w .. " ", 1, true) then return true end end return false end
  if Has("stop", "not", "dont", "reported", "reporting", "spam") then return "no" end
  if Has("invite", "inv", "ginvite", "ginv", "join", "invited", "invites") then return "yes" end
  if Has("no", "nope", "nah", "pass") then return "no" end
end

-- Whispers about the guild that you sent some other way: typed, or with another
-- addon. Answers to them count too.
local wrote = {}
function X.OnWrote(text, to)
  if not X.Mine() or Secret(text) or Secret(to) or type(text) ~= "string" or type(to) ~= "string" then return end
  local name = LeafVE.ShortName(to)
  if name and string.find(string.lower(text), "guild", 1, true) then wrote[Key(name)] = Now() end
end

function X.OnWhisper(text, sender, _, _, _, _, _, _, _, _, _, guid)
  if not X.Mine() or Secret(text) or Secret(sender) or type(text) ~= "string" or type(sender) ~= "string" then return end
  local name = LeafVE.ShortName(sender)
  if not name or LeafVE.Member(name) then return end
  local seen = DB().seen[Key(name)]
  local ours = seen and seen.st == "w" and Now() - seen.at < 3 * DAY or Now() - (wrote[Key(name)] or -1e9) < X.ASK_WINDOW
  -- "inv" from a stranger usually means a party. It counts only when it
  -- answers our whisper or follows one of our posts, unless it's one of the
  -- phrases that always mean the guild.
  local says = X.Read(text)
  local phrase = says ~= "no" and X.Phrase(text)
  if phrase then says = "yes" end
  if not ours and not phrase and Now() - math.max(posted, X.LastPost()) > X.ASK_WINDOW then return end
  if says == "no" and ours then
    Mark(name, "n")
    DB().want[name] = nil
    LeafVE.Print(name .. " isn't interested. No one in the guild will be shown them again.")
    LeafVE.Fire("RECRUIT")
  elseif says == "yes" then
    local class
    if type(GetPlayerInfoByGUID) == "function" and guid and not Secret(guid) then
      local ok, c = pcall(GetPlayerInfoByGUID, guid)
      class = ok and not Secret(c) and c or nil
    end
    X.Today().asked = X.Today().asked + 1
    Want(name, nil, class, "you")
    Send("RJ:" .. name .. ":0:" .. (class or ""))
    if not X.CanInvite() then LeafVE.Print(name .. " wants to join. Your rank can't invite, so ask an officer.") end
  end
end

function X.LastPost()
  local last = -1e9
  for _, at in pairs(DB().last or {}) do last = math.max(last, at) end
  return last
end

function X.Command(name) return "/ginvite " .. name end
function X.Forget(name)
  DB().want[name] = nil
  LeafVE.Fire("RECRUIT")
end

-- Someone we were waiting for is in the guild now.
LeafVE.On("ROSTER", function()
  if not X.Mine() then return end
  local r = DB()
  for name in pairs(r.want) do
    if LeafVE.Member(name) then
      r.want[name] = nil
      Mark(name, "j", nil, true)
      X.Today().joined = X.Today().joined + 1
      table.insert(r.joined, 1, { name = LeafVE.Member(name).name, at = Now() })
      while #r.joined > 20 do table.remove(r.joined) end
      LeafVE.Print("|cffffb347Welcome!|r " .. LeafVE.Member(name).name .. " joined the guild.")
      LeafVE.Fire("RECRUIT")
    end
  end
  for i = #X.found, 1, -1 do if LeafVE.Member(X.found[i].name) then table.remove(X.found, i) end end
end)

-------------------------------------------------
-- Sharing
-------------------------------------------------
local listAt
local STATES = { w = true, n = true }
local function SendList()
  local all, list, cur = {}, {}, ""
  for _, s in pairs(DB().seen) do if STATES[s.st] and (s.st == "n" or Now() - s.at < X.AGAIN) then table.insert(all, s) end end
  table.sort(all, function(a, b) return (a.st == "n" and 1 or 0) > (b.st == "n" and 1 or 0) or a.st == b.st and a.at > b.at end)
  for i = 1, math.min(#all, 150) do
    local s = all[i].name .. "=" .. all[i].st .. "." .. all[i].at
    if cur ~= "" and #cur + #s > 225 then
      table.insert(list, cur)
      cur = ""
    end
    cur = cur == "" and s or cur .. ";" .. s
  end
  if cur ~= "" then table.insert(list, cur) end
  for i, p in ipairs(list) do Send("RSL:" .. i .. ":" .. #list .. ":" .. p) end
end

local function Take(name, state, at)
  at = tonumber(at)
  if STATES[state] and name and name ~= "" and #name < 40 and at and at <= Now() + 300 and at > LeafVE.Ach.EPOCH then
    if Mark(name, state, at, true) then X.Drop(name) end
  end
end

function X.OnMessage(cmd, f, sender)
  if not X.Mine() then return end
  if not LeafVE.Member(sender) then return end
  if cmd == "RS" then Take(f[3], f[2], f[4])
  elseif cmd == "RSQ" then
    if next(DB().seen) then listAt = listAt or GetTime() + 3 + math.random() * 25 end
  elseif cmd == "RSL" then
    listAt = nil -- answered already
    for name, st, at in string.gmatch(f[4] or "", "([^;=]+)=(%a)%.(%d+)") do Take(name, st, at) end
  elseif cmd == "RJ" then
    local name = LeafVE.ShortName(f[2])
    if name and #name < 40 then Want(name, nil, f[4] ~= "" and f[4] or nil, sender) end
  end
end

-------------------------------------------------
-- Timing
-------------------------------------------------
local frame = CreateFrame("Frame")
local events = { WHO_LIST_UPDATE = X.OnWho, CHAT_MSG_WHISPER = X.OnWhisper, CHAT_MSG_WHISPER_INFORM = X.OnWrote }
frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)

function X.Start()
  for event in pairs(events) do pcall(frame.RegisterEvent, frame, event) end
  asked = GetTime() + 30
  local seen = DB().seen
  for k, s in pairs(seen) do if s.st ~= "n" and Now() - s.at > X.AGAIN then seen[k] = nil end end
end

function X.Tick()
  if not X.Mine() then return end
  local now = GetTime()
  if pending and now - pending.at > 12 then
    pending = nil
    Restore()
    X.said = "The game didn't answer. Try again in a moment."
    LeafVE.Fire("RECRUIT")
  end
  local r = DB()
  -- Ring once when a posting round is ready again.
  if r.remind and not r.noBell and Now() - X.LastPost() < 4 * 3600 then
    local c = X.NextChannel()
    if c then
      r.remind = nil
      LeafVE.Orders.Ring("post." .. X.LastPost(), "Interface\\Icons\\INV_Letter_15", "Your guild ad can go out again.", nil, false, nil, nil, "recruit")
    end
  end
  for name, w in pairs(r.want) do if Now() - w.at > 3 * DAY then r.want[name] = nil end end
  if LeafVE.perf.quiet or not IsInGuild() then return end
  -- The invite comes up by itself, but never in a fight and one at a time.
  if not r.noPop and X.CanInvite() and not UnitAffectingCombat("player") then
    local w = X.NextUp()
    if w and LeafVE.InviteBox(w.name, true) then w.shown = true end
  end
  if asked and now >= asked then
    asked = nil
    Send("RSQ")
  end
  if listAt and now >= listAt then
    listAt = nil
    SendList()
  end
end
