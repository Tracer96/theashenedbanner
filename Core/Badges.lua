-- The Ashen Banner (WoW: Forever): badges.
-- Badges mark dedication over time, in tiers of rising rarity. They are worked
-- out from totals the addon already keeps, so none can be missed.
--
-- Message: BG:<pinned, dot separated>:<number>-<day>,...

local B = {}
LeafVE.Badges = B
local Now = LeafVE_Clock.Now
local I = "Interface\\Icons\\"

B.QUALITY = {
  { "Common", 0.62, 0.62, 0.62 }, { "Uncommon", 0.12, 0.85, 0.10 }, { "Rare", 0.10, 0.50, 0.95 },
  { "Epic", 0.68, 0.28, 0.95 }, { "Legendary", 1.00, 0.52, 0.05 },
}

-- Each track: key, name, what is counted, then { goal, badge name, icon, quality }.
-- Badges are shared by number: only ever add new ones at the end of LIST.
B.TRACKS = {
  { "life", "Milestones", "Ashen Embers earned", {
    { 4000, "Core Member", "INV_Jewelry_Talisman_07", 3 }, { 10000, "Bannerforged", "INV_Misc_Head_Dragon_Red", 4 },
    { 25000, "Ashen Elite", "INV_Jewelry_Talisman_09", 4 }, { 60000, "Standard Bearer", "INV_Misc_Head_Dragon_Black", 4 },
    { 125000, "Banner Legend", "INV_Crown_02", 5 }, { 250000, "Ashen Immortal", "INV_Crown_01", 5 } } },
  { "hours", "Grouping", "Hours grouped with guildmates", {
    { 3, "First Steps Together", "INV_Misc_GroupLooking", 1 }, { 15, "Squadmate", "INV_Misc_Gift_02", 2 },
    { 40, "Trusted Company", "INV_Misc_Gift_03", 2 }, { 75, "Bondmate", "INV_BannerPVP_01", 3 },
    { 150, "Captain", "INV_BannerPVP_02", 3 }, { 300, "Vanguard", "INV_Shield_06", 4 },
    { 600, "Battalion", "INV_Helmet_66", 4 }, { 1000, "Legendmate", "INV_Crown_01", 4 }, { 10000, "One Banner, Always", "INV_Crown_02", 5 } } },
  { "honor", "Banner Vanguard", "Honorable kills with guildmates", {
    { 200, "Skirmisher", "Ability_Warrior_Challange", 1 }, { 750, "Duelist", "Ability_DualWield", 2 },
    { 1500, "Ambusher", "Ability_Rogue_Ambush", 2 }, { 3500, "Frontliner", "INV_Sword_27", 3 },
    { 7000, "Sentinel", "INV_Shield_05", 3 }, { 12000, "Commander", "INV_Axe_09", 4 },
    { 20000, "Crimson", "INV_Misc_Head_Dragon_Red", 4 }, { 40000, "War Hero", "INV_Crown_01", 4 }, { 75000, "Ashen Blade", "INV_Sword_48", 5 } } },
  { "streak", "Devotion", "Days in a row logged in", {
    { 14, "Dedicated", "Spell_Holy_SealOfWisdom", 2 }, { 45, "Truly Dedicated", "INV_Misc_PocketWatch_01", 3 }, { 120, "Unbreakable", "INV_Misc_PocketWatch_02", 4 } } },
  { "raids", "Raids", "Nights raiding with an all-guild raid", {
    { 10, "Raider", "Spell_Fire_Immolation", 2 }, { 50, "Raid Veteran", "INV_Misc_Head_Dragon_Black", 3 }, { 100, "Raid Warlord", "INV_Misc_Head_Dragon_01", 4 } } },
  { "praise", "Recognition", "Shoutouts received", {
    { 3, "Recognized", "INV_Misc_Note_01", 1 }, { 20, "Well Known", "Spell_Holy_GreaterBlessingofKings", 2 }, { 75, "Guild Celebrity", "INV_Crown_02", 3 } } },
  { "days", "Loyalty", "Days in the guild", {
    { 30, "One Month Strong", "INV_Misc_Rune_01", 2 }, { 90, "Three Month Veteran", "INV_Shield_06", 3 }, { 365, "One Year Legend", "Spell_Fire_Fire", 5 },
    { 60, "Grew With The Banner", "INV_Misc_Herb_07", 5, "grew", "Join the guild at level 15 or below and reach level 60" },
    { 30, "Torchbearer", "INV_Torch_Lit", 3, "raises", "Raise the banner to the end on 30 different days" } } },
}

B.LIST = {}
for _, t in ipairs(B.TRACKS) do
  t.key, t.name, t.what, t.badges = t[1], t[2], t[3], {}
  for _, b in ipairs(t[4]) do
    local def = { goal = b[1], name = b[2], icon = I .. b[3], quality = b[4], count = b[5], text = b[6], track = t, num = #B.LIST + 1 }
    table.insert(B.LIST, def)
    table.insert(t.badges, def)
  end
end

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.badges) ~= "table" then db.badges = {} end
  local b = db.badges
  for _, k in ipairs({ "done", "pins", "book", "raidDays", "streak" }) do
    if type(b[k]) ~= "table" then b[k] = {} end
  end
  -- Raid nights now need an all-guild raid, so the old count starts again.
  if (b.rules or 1) < 2 then
    b.rules, b.raidDays = 2, {}
    for num = 28, 30 do
      b.done[num] = nil
      for i = #b.pins, 1, -1 do if b.pins[i] == num then table.remove(b.pins, i) end end
    end
  end
  return b, db
end
B.DB = DB

function B.Count(key)
  local b, db = DB()
  if key == "life" then return (db.life.L or 0) + (db.life.G or 0) + (db.life.S or 0) end
  if key == "hours" then return db.tally.guildHours or 0 end
  if key == "honor" then return db.tally.guildHonorKills or 0 end
  if key == "grew" then return LeafVE.Ach.Grew() and UnitLevel("player") or 0 end
  if key == "raises" then return db.tally.raises or 0 end
  if key == "streak" then return b.streak.best or 0 end
  if key == "praise" then return b.praise or 0 end
  if key == "days" then return b.joined and math.floor((Now() - b.joined) / 86400) or 0 end
  local n = 0
  for _ in pairs(b.raidDays) do n = n + 1 end
  return n
end

local dirty, sendAt = true, nil

function B.Check()
  if not dirty or not LeafVE.ready then return end
  dirty = false
  local b = DB()
  local guild = IsInGuild() and GetGuildInfo("player") or nil
  if guild and b.guild ~= guild then b.guild, b.joined = guild, Now() end
  for _, def in ipairs(B.LIST) do
    if not b.done[def.num] and B.Count(def.count or def.track.key) >= def.goal then
      b.done[def.num] = Now()
      LeafVE.Extras.Earned("badge", def)
      LeafVE_SendAddonMessage("LeafVE", "BE:" .. def.num .. ":" .. b.done[def.num], "GUILD")
      LeafVE.Fire("BADGE", def)
      B.Send(3)
    end
  end
end

-- Pinned badges show first in the Dossier. Up to nine.
function B.TogglePin(num)
  local b = DB()
  if not b.done[num] then return end
  for i, n in ipairs(b.pins) do
    if n == num then
      table.remove(b.pins, i)
      B.Send(3)
      return LeafVE.Fire("BOOK")
    end
  end
  if #b.pins >= 9 then return LeafVE.Print("Nine badges are pinned already. Click one to unpin it.") end
  table.insert(b.pins, num)
  B.Send(3)
  LeafVE.Fire("BOOK")
end

-- A member's badges for display: pinned first, then rarest, then newest.
function B.Of(name)
  local own = DB()
  local b = LeafVE.SamePlayer(name, LeafVE.Me()) and own or own.book[name]
  if not b then return {} end
  local out, pinned = {}, {}
  for i, n in ipairs(b.pins or {}) do pinned[n] = i end
  for num, at in pairs(b.done) do
    if B.LIST[num] then table.insert(out, { def = B.LIST[num], at = at, pin = pinned[num] }) end
  end
  table.sort(out, function(x, y)
    if (x.pin or 99) ~= (y.pin or 99) then return (x.pin or 99) < (y.pin or 99) end
    if x.def.quality ~= y.def.quality then return x.def.quality > y.def.quality end
    if x.at ~= y.at then return x.at > y.at end
    return x.def.num > y.def.num
  end)
  return out
end

-- Badges still to earn, for showing unlit: closest first for this character,
-- otherwise the easiest first.
function B.Next(name, n)
  local own = LeafVE.SamePlayer(name, LeafVE.Me())
  local b = own and DB() or DB().book[name]
  local out = {}
  for i, def in ipairs(B.LIST) do
    if not (b and b.done[i]) then
      local share = own and math.min(1, B.Count(def.count or def.track.key) / def.goal) or 0
      table.insert(out, { def = def, share = share })
    end
  end
  table.sort(out, function(x, y)
    if x.share ~= y.share then return x.share > y.share end
    if x.def.quality ~= y.def.quality then return x.def.quality < y.def.quality end
    return x.def.num < y.def.num
  end)
  while #out > n do table.remove(out) end
  return out
end

-------------------------------------------------
-- What counts
-------------------------------------------------
LeafVE.On("LOGIN_DAY", function()
  local s = DB().streak
  local today, before = LeafVE.DayKey(), LeafVE.DayKey(Now() - 86400)
  if s.last == today then return end
  s.now = s.last == before and (s.now or 0) + 1 or 1
  s.last, s.best = today, math.max(s.best or 0, s.now)
  dirty = true
end)
LeafVE.On("SHOUT", function(way)
  if way ~= "from" then return end
  local b = DB()
  b.praise = (b.praise or 0) + 1
  dirty = true
end)
LeafVE.On("GUILD_RAID_BOSS", function() DB().raidDays[LeafVE.DayKey()] = true dirty = true end)
for _, e in ipairs({ "POINTS", "ROSTER", "PYRE" }) do LeafVE.On(e, function() dirty = true end) end

-------------------------------------------------
-- Sharing
-------------------------------------------------
function B.Send(delay) sendAt = sendAt or GetTime() + (delay or 0) end

local function SendNow()
  local b, cur = DB(), ""
  local pins = table.concat(b.pins, ".")
  for num, at in pairs(b.done) do
    local s = num .. "-" .. math.floor(at / 86400)
    if #cur + #s > 190 then
      LeafVE_SendAddonMessage("LeafVE", "BG:" .. pins .. ":" .. cur, "GUILD")
      cur = ""
    end
    cur = cur == "" and s or cur .. "," .. s
  end
  LeafVE_SendAddonMessage("LeafVE", "BG:" .. pins .. ":" .. cur, "GUILD")
end

function B.OnMessage(cmd, f, sender)
  if cmd == "LBQ" then return B.Send(25 + math.random() * 60) end
  if cmd ~= "BG" and cmd ~= "BE" then return end
  local m = LeafVE.Member(sender)
  if not m then return end
  local book = DB().book
  local b = book[m.name] or { done = {} }
  book[m.name] = b
  if cmd == "BE" then
    local def, at = B.LIST[tonumber(f[2]) or 0], tonumber(f[3])
    if def and at and at > LeafVE.Ach.EPOCH and at <= Now() + 300 and not b.done[def.num] then
      b.done[def.num] = at
      LeafVE.Fire("BOOK")
    end
    return
  end
  b.pins = {}
  for num, day in string.gmatch(f[3] or "", "(%d+)%-(%d+)") do
    num = tonumber(num)
    if B.LIST[num] then b.done[num] = tonumber(day) * 86400 + 43200 end
  end
  for num in string.gmatch(f[2] or "", "%d+") do
    if #b.pins < 9 and B.LIST[tonumber(num)] then table.insert(b.pins, tonumber(num)) end
  end
  LeafVE.Fire("BOOK")
end

function B.Tick()
  if LeafVE.perf.quiet then return end
  B.Check()
  if sendAt and GetTime() >= sendAt then
    sendAt = nil
    SendNow()
  end
end
