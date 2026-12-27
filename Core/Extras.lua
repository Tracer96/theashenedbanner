-- The Ashen Banner (WoW: Forever): player notes, the activity feed, rank
-- movement, the words of the Banner, and titles in guild chat.

local X = {}
LeafVE.Extras = X
local Now = LeafVE_Clock.Now

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.extra) ~= "table" then db.extra = {} end
  local e = db.extra
  for _, k in ipairs({ "notes", "feed", "ranks" }) do if type(e[k]) ~= "table" then e[k] = {} end end
  return e, db
end
X.DB = DB

-------------------------------------------------
-- Notes: each member writes their own; guildmates see it in the Dossier.
-------------------------------------------------
X.NOTE_MAX = 75
local noteAt

local function Tidy(text)
  text = string.gsub(string.gsub(text or "", "|", ""), "%c", " ")
  return (string.gsub(string.sub(text, 1, X.NOTE_MAX), "^%s*(.-)%s*$", "%1"))
end

function X.Note(name)
  local e = DB()
  if LeafVE.SamePlayer(name, LeafVE.Me()) then return e.mine or "" end
  return e.notes[name] or ""
end

function X.SetNote(text)
  local e = DB()
  text = Tidy(text)
  if text == (e.mine or "") then return end
  e.mine = text
  noteAt = GetTime() + 2
  LeafVE.Fire("BOOK")
end

-------------------------------------------------
-- Activity feed
-------------------------------------------------
function X.Feed(icon, text, at)
  local feed = DB().feed
  table.insert(feed, 1, { icon = icon, text = text, at = at or Now() })
  while #feed > 40 do table.remove(feed) end
  LeafVE.Fire("BOOK")
end

local I = "Interface\\Icons\\"
LeafVE.On("ACHIEVEMENT", function(def)
  X.Feed(def.icon, (def.sum and "The guild" or "You") .. " earned " .. def.name)
end)
LeafVE.On("GUILD_ACHIEVEMENT", function(name, def) X.Feed(def.icon, name .. " earned " .. def.name) end)
LeafVE.On("BADGE", function(def) X.Feed(def.icon, "You received the badge " .. def.name) end)
LeafVE.On("SHOUT_SEEN", function(from, to) X.Feed(I .. "INV_Letter_15", from .. " recognized " .. to) end)
LeafVE.On("PYRE_LIT", function() X.Feed(I .. "Spell_Fire_Volcano", "The guild set the Pyre ablaze") end)
LeafVE.On("SEALED", function(entries)
  if #entries > 0 then X.Feed(I .. "INV_Crown_01", "The week's champions were crowned") end
end)

-------------------------------------------------
-- Rank movement since yesterday
-------------------------------------------------
function X.TrackRanks()
  if not LeafVE.ready then return end
  local r, today, wk = DB().ranks, LeafVE.DayKey(), LeafVE.WeekKey()
  if r.day ~= today then
    -- Weekly places start over with the week, so those don't carry across.
    r.before = { week = r.wk == wk and r.week or nil, life = r.life }
    r.day, r.wk = today, wk
  end
  for _, mode in ipairs({ "week", "life" }) do
    r[mode] = {}
    for i, row in ipairs(LeafVE.Live.Rows(mode)) do r[mode][row.name] = i end
  end
end

-- Places gained (positive) or lost, 0 for unmoved, nil when unknown.
function X.Moved(mode, name, place)
  local before = DB().ranks.before
  local was = before and before[mode] and before[mode][name]
  return was and was - place or nil
end

-------------------------------------------------
-- Words of the Banner, a new one each day
-------------------------------------------------
X.WORDS = {
  "The Banner burns brightest when its people hold the line for one another.",
  "A banner burns brightest when every member keeps moving for the people counting on them.",
  "Even a quiet day in the guild can become the step that sharpens tomorrow's legend.",
  "Real resolve is choosing the hard path again after doubt already had its turn.",
  "No one carries the whole Banner alone; strength multiplies when the guild keeps faith.",
  "Progress is still progress when it comes one mission, one promise, and one good deed at a time.",
  "The Banner burns brightest in those who lift others while chasing their own goals.",
  "Your path does not need to be easy to be worthy of becoming legendary.",
  "Every small act of effort strengthens the Banner you are helping protect.",
  "The bravest champions are the ones who stay kind while carrying difficult battles.",
  "Belief becomes power the moment you act on it instead of waiting to feel ready.",
}
function X.Word(shift)
  return X.WORDS[(math.floor(Now() / 86400) + (shift or 0)) % #X.WORDS + 1]
end

function X.OnMessage(cmd, message, sender)
  if cmd == "LBQ" then
    if (DB().mine or "") ~= "" then noteAt = noteAt or GetTime() + 30 + math.random() * 60 end
  elseif cmd == "PN" then
    local m = LeafVE.Member(sender)
    if m then
      DB().notes[m.name] = Tidy(string.sub(message, 4))
      LeafVE.Fire("BOOK")
    end
  end
end

local ranksAt = 0
function X.Tick()
  if LeafVE.perf.quiet then return end
  local now = GetTime()
  if now >= ranksAt then
    ranksAt = now + 60
    X.TrackRanks()
  end
  if noteAt and now >= noteAt then
    noteAt = nil
    LeafVE_SendAddonMessage("LeafVE", "PN:" .. (DB().mine or ""), "GUILD")
  end
end

-------------------------------------------------
-- Titles: worn after your first name in guild chat, like "Methl the Reaper"
-------------------------------------------------
-- They come from achievements (numbered as the achievement), badges (1000 plus
-- the badge's number) and guild rank (2000). Numbers are saved and shared.
local T = { LIST = {}, BY_ID = {} }
LeafVE.Titles = T
T.RANK = 2000
T.RANK_COLOR = "e6b98a"

local RANKS = { ["flame"] = "the Flame", ["born"] = "the Emberborn" }

-- Badge number -> title.
local FROM_BADGE = { [1] = "the Kindled", [2] = "the Bannerforged", [5] = "Legend of the Banner", [6] = "the Ashen Immortal",
  [8] = "the Steadfast", [10] = "the Oathbound", [12] = "of the Vanguard", [13] = "the Ironbound", [14] = "the Unforsaken",
  [19] = "of the Front Line", [20] = "the Grim Sentinel", [21] = "the Warcommander", [22] = "the Crimson", [23] = "Hero of the Warhost",
  [24] = "the Ashen Blade", [26] = "the Devoted", [30] = "the Warlord", [33] = "the Renowned", [36] = "of the Old Guard",
  [37] = "Born of the Banner", [38] = "the Torchbearer" }

-- One warm beige for all of them; the hard ones wear a dusty red.
local BEIGE, RED = "e6b98a", "cf7a6b"
local function Color(quality) return quality >= 4 and RED or BEIGE end

local function AddTitle(t)
  t.color = t.color or Color(t.quality)
  table.insert(T.LIST, t)
  T.BY_ID[t.id] = t
end

AddTitle({ id = T.RANK, color = T.RANK_COLOR, quality = 0, icon = I .. "Spell_Fire_Fire", from = "your guild rank",
  desc = "Your rank in the guild. It changes when you're promoted." })
for _, def in ipairs(LeafVE.AchData.LIST) do
  if def.title then
    AddTitle({ id = def.id, text = def.title, quality = def.pts >= 50 and 5 or def.pts >= 40 and 4 or 3, icon = def.icon,
      from = def.name, desc = def.desc, ach = def })
  end
end
for num, def in ipairs(LeafVE.Badges.LIST) do
  if FROM_BADGE[num] then
    AddTitle({ id = 1000 + num, text = FROM_BADGE[num], quality = def.quality, icon = def.icon, from = "the badge " .. def.name,
      desc = (def.text or def.track.what .. ": " .. def.goal) .. ".", badge = def })
  end
end

-- The words a title shows for one member. Only the rank title differs by member.
function T.Text(t, name)
  if t.id ~= T.RANK then return t.text end
  local m = LeafVE.Member(name or "")
  local rank = m and m.rank or ""
  rank = string.match(string.gsub(rank, "|", ""), "^%s*(.-)%s*$")
  if rank == "" then return nil end
  return RANKS[string.lower(rank)] or "the " .. string.sub(string.gsub(rank, "^[Tt]he%s+", ""), 1, 20)
end

function T.Colored(t, name)
  local text = T.Text(t, name)
  return text and "|cff" .. t.color .. text .. "|r" or nil
end

-- When this character earned a title, or nil.
function T.Earned(t)
  if t.ach then return LeafVE.Ach.DB().done[t.id] end
  if t.badge then return LeafVE.Badges.DB().done[t.badge.num] end
  return T.Text(t, LeafVE.Me()) and 1 or nil
end

function T.Progress(t)
  if t.ach then return LeafVE.Ach.Progress(t.ach) end
  if t.badge then return math.min(math.floor(LeafVE.Badges.Count(t.badge.count or t.badge.track.key)), t.badge.goal), t.badge.goal end
  return T.Earned(t) and 1 or 0, 1
end

-- The title a member is wearing.
function T.Of(name)
  local a = LeafVE.Ach.DB()
  local book = LeafVE.SamePlayer(name, LeafVE.Me()) and a or a.book[name]
  return book and book.title and T.BY_ID[book.title] or nil
end

-- The game asks each filter how a sender's name should read in chat. In
-- dungeons, raids and battlegrounds it hides chat from addons, so names there
-- are left alone.
local CHAT = { CHAT_MSG_GUILD = true, CHAT_MSG_OFFICER = true }
function T.ChatName(event, shown, _, sender)
  if not CHAT[event] or LeafVE.Secret(sender) or LeafVE.Secret(shown) or type(sender) ~= "string" then return shown end
  local m = LeafVE.Member(sender)
  local t = m and T.Of(m.name)
  local title = t and T.Colored(t, m.name)
  if not title then return shown end
  -- The surname gives way to the title. Clicking the name still finds the
  -- right person: that part of the link isn't touched.
  local color = string.match(shown, "^(|c%x%x%x%x%x%x%x%x)")
  local first = string.match(m.name, "^%S+")
  return (color and color .. first .. "|r" or first) .. " " .. title
end

-- A member the way guild chat shows them.
function T.Styled(name, wear)
  local m = LeafVE.Member(name)
  if m then name = m.name end
  local class = m and m.class or LeafVE.SamePlayer(name, LeafVE.Me()) and select(2, UnitClass("player")) or nil
  local r, g, b = LeafVE.Kit.ClassColor(class)
  local t = wear or T.Of(name)
  local title = t and T.Colored(t, name)
  return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, title and string.match(name, "^%S+") or name) .. (title and " " .. title or "")
end

-------------------------------------------------
-- News in guild chat, in the words the game uses for its own achievements.
-- Badges, achievements and shoutouts are posted as real guild chat, so members without
-- the addon read them too. Members with it see the same line in full color.
-------------------------------------------------
function X.GuildLine(text)
  local c = ChatTypeInfo and ChatTypeInfo.GUILD or { r = 0.25, g = 1, b = 0.25 }
  text = "|Hchannel:GUILD|h[Guild]|h " .. text
  local shown = false
  for i = 1, NUM_CHAT_WINDOWS or 0 do
    local f = _G["ChatFrame" .. i]
    if f and f.IsEventRegistered and f:IsEventRegistered("CHAT_MSG_GUILD") then
      f:AddMessage(text, c.r, c.g, c.b)
      shown = true
    end
  end
  if not shown then DEFAULT_CHAT_FRAME:AddMessage(text, c.r, c.g, c.b) end
end

local function Color3(q) return q and string.format("%02x%02x%02x", q[2] * 255, q[3] * 255, q[4] * 255) or "ffd700" end
local function Link(what, def)
  local color = what == "badge" and Color3(LeafVE.Badges.QUALITY[def.quality]) or "ffd700"
  return "the " .. what .. " |cff" .. color .. "|Haddon:AshenBanner:" .. (what == "badge" and "b" or "a") .. ":" .. (def.id or def.num) .. "|h[" .. def.name .. "]|h|r"
end
local function Who(name, styled) return "|Hplayer:" .. name .. "|h[" .. (styled or T.Styled(name)) .. "]|h" end

local byName
local function Find(what, name)
  if not byName then
    byName = { achievement = {}, badge = {} }
    for _, d in ipairs(LeafVE.AchData.LIST) do byName.achievement[d.name] = d end
    for _, d in ipairs(LeafVE.Badges.LIST) do byName.badge[d.name] = d end
  end
  return byName[what][name]
end

-- The game puts the sender's name in front, so a posted line starts with the
-- sender's title, or with nothing.
local function IsTitle(who)
  if who == "" or string.sub(who, 1, 4) == "the " then return true end
  for _, t in ipairs(T.LIST) do if t.text == who then return true end end
  return false
end

-- A posted line as members with the addon see it, or nil if it isn't one.
function X.ReadNews(text, sender)
  if LeafVE.Secret(text) or LeafVE.Secret(sender) or type(text) ~= "string" or type(sender) ~= "string" then return nil end
  local by, to = string.match(" " .. text, "^(.-) gave (.+) a shoutout!$")
  if by then
    local from, target = LeafVE.Member(sender), LeafVE.Member(to)
    if not from or not target or not IsTitle(string.sub(by, 2)) then return nil end
    return Who(from.name) .. " gave " .. Who(target.name) .. " a shoutout!"
  end
  local who, what = string.match(" " .. text, "^(.-) has earned (the .+)!$")
  local m = who and LeafVE.Member(sender)
  if not m then return nil end
  who = string.sub(who, 2)
  local known = true
  what = string.gsub(what, "the (%a+) %[(.-)%]", function(kind, name)
    local def = (kind == "achievement" or kind == "badge") and Find(kind, name)
    if not def then known = false return nil end
    return Link(kind, def)
  end)
  if not known or not string.find(what, "|Haddon", 1, true) then return nil end
  if who == "The guild" then return "The guild has earned " .. what .. "!" end
  if not IsTitle(who) then return nil end
  return Who(m.name) .. " has earned " .. what .. "!"
end

-- Posting. Several earned together go out as one message. In dungeons and raids
-- the game may hold addon chat back; the news then waits until it's allowed.
local waiting, guildNews, posting, echo = {}, {}, false, {}
local function Locked()
  local fn = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
  local on = fn and fn()
  return LeafVE.Secret(on) or on == true
end

local function Say(text)
  local fn = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
  echo[text] = true
  pcall(fn, text, "GUILD")
  -- If it never shows up in chat, at least show it here.
  C_Timer.After(6, function()
    if not echo[text] then return end
    echo[text] = nil
    X.GuildLine(X.ReadNews(text, LeafVE.Me() or "") or text)
  end)
end

-- What a line I post starts with: my title, if I wear one.
local function Mine()
  local me = LeafVE.Me() or "?"
  local t = T.Of(me)
  local title = t and T.Text(t, me)
  return title and title .. " " or ""
end

local function Post()
  if Locked() then return C_Timer.After(10, Post) end
  posting = false
  if #waiting == 0 or not IsInGuild() then waiting = {} return end
  local parts = {}
  for i = 1, math.min(3, #waiting) do parts[i] = "the " .. waiting[i][1] .. " [" .. waiting[i][2].name .. "]" end
  if #waiting > 3 then table.insert(parts, (#waiting - 3) .. " more") end
  local last = table.remove(parts)
  local list = #parts > 0 and table.concat(parts, ", ") .. " and " .. last or last
  waiting = {}
  Say(Mine() .. "has earned " .. list .. "!")
end

-- what: "achievement" or "badge".
function X.Earned(what, def)
  table.insert(waiting, { what, def })
  if posting then return end
  posting = true
  C_Timer.After(4, Post)
end

-- The whole guild earns these at once, so one member speaks for everyone:
-- each waits a random moment, and stays quiet if somebody else was first.
function X.GuildEarned(def)
  local text = "The guild has earned the achievement [" .. def.name .. "]!"
  guildNews[text] = true
  local function Try()
    if not guildNews[text] then return end
    if Locked() then return C_Timer.After(10 + math.random() * 20, Try) end
    guildNews[text] = nil
    if IsInGuild() then Say(text) end
  end
  C_Timer.After(2 + math.random() * 20, Try)
end

-- Shows a line only here, for the test room.
function X.Preview(what, def)
  local me = LeafVE.Me() or "You"
  X.GuildLine((def.sum and "The guild" or Who(me)) .. " has earned " .. Link(what, def) .. "!")
end

-- The plain message is swapped for the colored line.
local ears = CreateFrame("Frame")
ears:RegisterEvent("CHAT_MSG_GUILD")
ears:SetScript("OnEvent", function(_, _, text, sender)
  if LeafVE.Secret(text) or type(text) ~= "string" then return end
  echo[text], guildNews[text] = nil, nil
  local line = X.swaps and X.ReadNews(text, sender)
  if line then X.GuildLine(line) end
end)
if ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter then
  X.swaps = true
  ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_GUILD", function(_, _, text, sender) return X.ReadNews(text, sender) ~= nil end)
end

function X.ShoutLine(to)
  if Locked() then return C_Timer.After(10, function() X.ShoutLine(to) end) end
  if IsInGuild() then Say(Mine() .. "gave " .. to .. " a shoutout!") end
end

-- Clicking one opens it.
if EventRegistry and EventRegistry.RegisterCallback then
  EventRegistry:RegisterCallback("SetItemRef", function(_, link)
    local kind, id = string.match(type(link) == "string" and link or "", "^addon:AshenBanner:(%a):(%d+)$")
    if not kind or not AshenBannerWindow then return end
    if not AshenBannerWindow:IsShown() then LeafVE.ToggleWindow() end
    local def = LeafVE.AchData.BY_ID[tonumber(id)]
    if kind == "a" and def then LeafVE.ShowAchievement(def) else LeafVE.OpenPage("badges") end
  end, X)
end
if ChatFrameUtil and ChatFrameUtil.AddSenderNameFilter then ChatFrameUtil.AddSenderNameFilter(T.ChatName) end
