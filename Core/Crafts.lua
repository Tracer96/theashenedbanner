-- The Ashen Banner (WoW: Forever): who in the guild can make what.
--
-- Professions and skill are read at login. Recipes are found three ways:
--  1. at login, by asking the game whether this character knows each recipe
--     anyone has seen so far (nothing opens on screen);
--  2. whenever a profession window opens, which also finds brand-new recipes;
--  3. the moment a new recipe is learned.
-- Every member's list is shared, so offline crafters can be found too.
--
-- Messages (guild channel):
--  WPH:<8 hashes>                                             compare lists
--  WPI:<group>:<part>:<parts>:<name.profession=stamp;...>     what we hold
--  WP:<name>:<stamp>:<profession>:<skill>:<max>:<part>:<parts>:<recipes>

local C = {}
LeafVE.Crafts = C
local Now, Secret = LeafVE_Clock.Now, LeafVE.Secret
local Seed = LeafVE.CraftSeed
local I = "Interface\\Icons\\"
C.GROUPS = 8
C.EVERY = 1200

-- profession number, name, icon, crafts things
C.LIST = {
  { 171, "Alchemy", "Trade_Alchemy", true }, { 164, "Blacksmithing", "Trade_BlackSmithing", true }, { 333, "Enchanting", "Trade_Engraving", true },
  { 202, "Engineering", "Trade_Engineering", true }, { 165, "Leatherworking", "Trade_LeatherWorking", true }, { 197, "Tailoring", "Trade_Tailoring", true },
  { 185, "Cooking", "INV_Misc_Food_15", true }, { 129, "First Aid", "Spell_Holy_SealOfSacrifice", true },
  { 182, "Herbalism", "Trade_Herbalism", false }, { 186, "Mining", "Trade_Mining", false }, { 393, "Skinning", "INV_Misc_Pelt_Wolf_01", false },
  { 356, "Fishing", "Trade_Fishing", false },
}
C.BY_ID, C.BY_NAME = {}, {}
for i, p in ipairs(C.LIST) do
  local e = { id = p[1], name = p[2], icon = I .. p[3], crafts = p[4], i = i }
  C.LIST[i], C.BY_ID[p[1]], C.BY_NAME[p[2]] = e, e, e
end

local later, sentAt, parts = {}, {}, {}
local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end
local function Later(key, low, high, fn)
  if not later[key] then later[key] = { at = GetTime() + low + math.random() * (high - low), fn = fn } end
end

local function DB()
  local db = LeafVE.EnsureDB()
  if type(db.crafts) ~= "table" then db.crafts = {} end
  local c = db.crafts
  for _, k in ipairs({ "mine", "book", "seen", "scanned" }) do if type(c[k]) ~= "table" then c[k] = {} end end
  return c
end
C.DB = DB

-------------------------------------------------
-- Recipe lists as short text: sorted numbers, each as the step from the last
-------------------------------------------------
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"
local function Pack(set)
  local ids, out, last = {}, {}, 0
  for id in pairs(set) do table.insert(ids, id) end
  table.sort(ids)
  for _, id in ipairs(ids) do
    local n, s = id - last, ""
    repeat
      s = string.sub(DIGITS, n % 36 + 1, n % 36 + 1) .. s
      n = math.floor(n / 36)
    until n == 0
    table.insert(out, s)
    last = id
  end
  return table.concat(out, "."), #ids
end
local function Unpack(text)
  local set, last, n = {}, 0, 0
  for s in string.gmatch(text or "", "[0-9a-z]+") do
    last = last + (tonumber(s, 36) or 0)
    set[last] = true
    n = n + 1
  end
  return set, n
end
C.Pack, C.Unpack = Pack, Unpack

-- A member of the guild, or this character even without a guild.
local function Here(name)
  local m = LeafVE.Member(name)
  if m then return m end
  if LeafVE.SamePlayer(name, LeafVE.Me()) then
    local _, class = UnitClass("player")
    return { name = LeafVE.Me(), online = true, class = not Secret(class) and class or nil, level = UnitLevel("player") }
  end
end

-- The recipes of one member's list, unpacked once.
local sets = setmetatable({}, { __mode = "k" })
local function Set(rec)
  local s = sets[rec]
  if not s or s.ids ~= rec.ids then
    local set, n = Unpack(rec.ids)
    s = { ids = rec.ids, set = set, n = n }
    sets[rec] = s
  end
  return s.set, s.n
end

-------------------------------------------------
-- Reading this character
-------------------------------------------------
local changedAt

local function Known(prof)
  local c = DB()
  c.mine[prof] = c.mine[prof] or { rank = 0, max = 0, ids = {} }
  return c.mine[prof]
end

local function Changed(soon)
  -- Without a guild there is nobody to send it to, so show it right away
  changedAt = math.min(changedAt or math.huge, GetTime() + (not IsInGuild() and 0.3 or soon and 6 or 240))
  LeafVE.Fire("CRAFTS")
end

function C.ReadSkills()
  if type(GetProfessions) ~= "function" then return end
  local c, have = DB(), {}
  local list = { GetProfessions() }
  for i = 1, 7 do
    if list[i] then
      local name, _, rank, max, _, _, line = GetProfessionInfo(list[i])
      local p = not Secret(line) and C.BY_ID[line] or not Secret(name) and C.BY_NAME[name]
      if p and not Secret(rank) and rank then
        have[p.id] = true
        local m = c.mine[p.id]
        if not m or m.rank ~= rank or m.max ~= max then
          local new = not m
          m = Known(p.id)
          m.rank, m.max = rank, max or 0
          Changed(new)
        end
      end
    end
  end
  if next(have) then
    for id in pairs(c.mine) do
      if not have[id] then
        c.mine[id], c.scanned[id] = nil, nil -- unlearned
        Changed(true)
      end
    end
  end
end

local function Knows(id)
  if type(IsPlayerSpell) == "function" then
    local yes = IsPlayerSpell(id)
    if not Secret(yes) and yes then return true end
  end
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    local ok, yes = pcall(C_SpellBook.IsSpellKnown, id)
    if ok and not Secret(yes) and yes then return true end
  end
  return false
end

-- Asks about every recipe seen so far. Only ever adds: a "no" may just mean
-- the game answers this question differently.
function C.QuietScan()
  local c, found = DB(), 0
  for prof, m in pairs(c.mine) do
    if C.BY_ID[prof] and C.BY_ID[prof].crafts then
      local try = Unpack(Seed.recipes[prof])
      for id in pairs(c.seen[prof] or {}) do try[id] = true end
      for id in pairs(try) do
        if not m.ids[id] and Knows(id) then
          m.ids[id] = true
          found = found + 1
        end
      end
    end
  end
  if found > 0 then Changed(true) end
  return found
end

-- The open profession window lists everything, so it has the final word.
function C.WindowScan()
  local T = C_TradeSkillUI
  if not T or T.IsTradeSkillReady and not T.IsTradeSkillReady() then
    C.lastScan = "the window wasn't ready"
    return
  end
  if T.IsTradeSkillLinked and T.IsTradeSkillLinked() or T.IsTradeSkillGuild and T.IsTradeSkillGuild()
    or T.IsTradeSkillGuildMember and T.IsTradeSkillGuildMember() or T.IsNPCCrafting and T.IsNPCCrafting() then
    C.lastScan = "that window belongs to someone else"
    return
  end
  local base = T.GetBaseProfessionInfo()
  local p = base and (C.BY_ID[base.professionID or 0] or C.BY_ID[base.parentProfessionID or 0] or C.BY_NAME[base.professionName or ""] or C.BY_NAME[base.parentProfessionName or ""])
  if not p then
    C.lastScan = "unknown profession " .. tostring(base and base.professionID) .. " " .. tostring(base and base.professionName)
    return
  end
  if not p.crafts then return end
  -- The full list, and the one the window shows: either may come back empty
  local ids, had = {}, {}
  for _, fn in ipairs({ "GetAllRecipeIDs", "GetFilteredRecipeIDs" }) do
    local ok, some = pcall(function() return T[fn]() end)
    for _, id in ipairs(ok and type(some) == "table" and some or {}) do
      if not had[id] then
        had[id] = true
        table.insert(ids, id)
      end
    end
  end
  local c, set, n = DB(), {}, 0
  c.seen[p.id] = c.seen[p.id] or {}
  for _, id in ipairs(ids) do
    local info = T.GetRecipeInfo(id)
    if info and not info.isGatheringRecipe and not info.isDummyRecipe and not info.isRecraft and not info.isSalvageRecipe then
      c.seen[p.id][id] = true
      if info.learned then
        set[id] = true
        n = n + 1
      end
    end
  end
  C.lastScan = p.name .. ": " .. #ids .. " listed, " .. n .. " known"
  if n == 0 then return end
  local m = Known(p.id)
  local before, after = Pack(m.ids), Pack(set)
  m.ids = set
  local first = not c.scanned[p.id]
  c.scanned[p.id] = Now()
  if before ~= after or first then Changed(true) end
  if first then
    LeafVE.Print(p.name .. " scanned: " .. n .. (n == 1 and " recipe" or " recipes") .. (IsInGuild() and ". The guild can now ask you for them." or "."))
    LeafVE.Fire("SCANNED", p)
  end
end

-- Opens a profession window, from a click. Reading it happens by itself.
function C.Open(prof)
  local p, T = C.BY_ID[prof], C_TradeSkillUI
  if not p or not T or not T.OpenTradeSkill then return false end
  if UnitAffectingCombat("player") then
    LeafVE.Print("You can open " .. p.name .. " once you're out of combat.")
    return false
  end
  local base = T.IsTradeSkillReady and T.IsTradeSkillReady() and T.GetBaseProfessionInfo()
  if base and base.professionID == prof then
    C.WindowScan() -- it's open already
    return true
  end
  local ok, opened = pcall(T.OpenTradeSkill, prof)
  if not ok or opened == false then
    LeafVE.Print("The game didn't open " .. p.name .. ". Open it from your Professions window and it will be scanned.")
    return false
  end
  return true
end

function C.OnLearned(id)
  if Secret(id) or not id or not C_TradeSkillUI then return end
  local ok, info = pcall(C_TradeSkillUI.GetProfessionInfoByRecipeID, id)
  local p = ok and info and (C.BY_ID[info.parentProfessionID or 0] or C.BY_ID[info.professionID or 0] or C.BY_NAME[info.parentProfessionName or info.professionName or ""])
  if not p or not p.crafts then return end
  Known(p.id).ids[id] = true
  DB().seen[p.id] = DB().seen[p.id] or {}
  DB().seen[p.id][id] = true
  Changed(true)
end

-- Put this character's list where everyone's lists are kept, and send it.
local function Publish()
  local c, me = DB(), LeafVE.Me()
  if not me then return end
  c.book[me] = c.book[me] or {}
  local mine = c.book[me]
  for prof, m in pairs(c.mine) do
    local ids = Pack(m.ids)
    local r = mine[prof]
    if not r or r.rank ~= m.rank or r.max ~= m.max or r.ids ~= ids then
      mine[prof] = { at = math.max(Now(), r and r.at + 1 or 0), rank = m.rank, max = m.max, ids = ids }
      if IsInGuild() then C.SendRecord(me, prof) end
    end
  end
  for prof, r in pairs(mine) do
    if not c.mine[prof] and r.max > 0 then
      mine[prof] = { at = math.max(Now(), r.at + 1), rank = 0, max = 0, ids = "" }
      if IsInGuild() then C.SendRecord(me, prof) end
    end
  end
end

-------------------------------------------------
-- What things are called and made of
-------------------------------------------------
local cache = {}
local itemNames = {}
for _, e in ipairs(Seed.items) do itemNames[e[2]] = e[3] end

-- Names the game hasn't loaded yet arrive a moment later; the page is then
-- drawn again. Each is asked for once.
local asked, namesDue = {}, false
function C.OnItem(id, ok)
  if Secret(id) or not asked[id] or namesDue or Secret(ok) or not ok then return end
  namesDue = true
  C_Timer.After(0.2, function()
    namesDue = false
    if LeafVE.RefreshWindow then LeafVE.RefreshWindow() end
  end)
end

function C.ItemName(id)
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)
  if name and not Secret(name) then return name end
  if not asked[id] and C_Item and C_Item.RequestLoadItemDataByID then
    asked[id] = true
    C_Item.RequestLoadItemDataByID(id)
  end
  return itemNames[id] or "Item " .. id
end
function C.ItemIcon(id) return C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or I .. "INV_Misc_QuestionMark" end
function C.ItemCount(id)
  local n = C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id, true) or 0
  return not Secret(n) and tonumber(n) or 0
end

-- what: a recipe number, or "i" and an item number for materials.
-- Returns { name, icon, item, reagents = { { item, count } }, yield }
function C.Info(what)
  if cache[what] then return cache[what] end
  local item = string.match(tostring(what), "^i(%d+)$")
  if item then
    item = tonumber(item)
    return { name = C.ItemName(item), icon = C.ItemIcon(item), item = item, reagents = {}, material = true }
  end
  local id = tonumber(what)
  local out = { reagents = {} }
  local T = C_TradeSkillUI
  local ok, s = pcall(function() return T.GetRecipeSchematic(id, false) end)
  if ok and s and s.name and not Secret(s.name) and s.name ~= "" then
    out.name, out.icon, out.item, out.yield = s.name, s.icon, s.outputItemID, s.quantityMax
    for _, slot in ipairs(s.reagentSlotSchematics or {}) do
      local r = slot.reagents and slot.reagents[1]
      if slot.required and slot.reagentType == 1 and r and r.itemID then table.insert(out.reagents, { r.itemID, slot.quantityRequired or 1 }) end
    end
  end
  if not out.name and C_Spell and C_Spell.GetSpellInfo then
    local s2 = C_Spell.GetSpellInfo(id)
    if s2 then out.name, out.icon = s2.name, s2.iconID end
  end
  if out.item and (not out.icon or out.icon == 0) then out.icon = C.ItemIcon(out.item) end
  if not out.name then return { name = "Recipe " .. id, icon = I .. "INV_Scroll_03", reagents = {} } end
  out.icon = out.icon or I .. "INV_Scroll_03"
  cache[what] = out
  return out
end

-------------------------------------------------
-- Finding crafters
-------------------------------------------------
-- Members with a profession: { name, rank, max, n, online }, best first.
function C.Members(prof)
  local out = {}
  for name, book in pairs(DB().book) do
    local r, m = book[prof], Here(name)
    if r and r.max > 0 and m then
      local _, n = Set(r)
      table.insert(out, { name = m.name, rank = r.rank, max = r.max, n = n, online = m.online, class = m.class })
    end
  end
  table.sort(out, function(a, b)
    if a.online ~= b.online then return a.online end
    if a.rank ~= b.rank then return a.rank > b.rank end
    return a.name < b.name
  end)
  return out
end

-- Everything the guild can make: { what, prof, who = count, online = count }
local listed, listedAt
function C.Catalog()
  if listed and listedAt == C.version then return listed end
  local by = {}
  for name, book in pairs(DB().book) do
    local m = Here(name)
    if m then
      for prof, r in pairs(book) do
        if C.BY_ID[prof] and r.max > 0 then
          for id in pairs(Set(r)) do
            local e = by[id] or { what = id, prof = prof, who = 0, online = 0 }
            by[id] = e
            e.who = e.who + 1
            if m.online then e.online = e.online + 1 end
          end
        end
      end
    end
  end
  listed, listedAt = {}, C.version
  for _, e in pairs(by) do table.insert(listed, e) end
  for _, s in ipairs(Seed.items) do table.insert(listed, { what = "i" .. s[2], prof = s[1], material = true, who = 0, online = 0 }) end
  return listed
end
C.version = 0
for _, e in ipairs({ "CRAFTS", "ROSTER" }) do LeafVE.On(e, function() C.version = C.version + 1 end) end

function C.ProfessionOf(what)
  local item = string.match(tostring(what), "^i(%d+)$")
  if item then
    for _, s in ipairs(Seed.items) do if s[2] == tonumber(item) then return s[1] end end
    return 0
  end
  for _, e in ipairs(C.Catalog()) do if e.what == tonumber(what) then return e.prof end end
end

-- Can this member make it? For materials: do they gather that kind of thing?
function C.CanMake(name, what)
  local book = DB().book[name]
  if not book then return false end
  if string.find(tostring(what), "^i") then
    local prof = C.ProfessionOf(what)
    return prof ~= 0 and book[prof] ~= nil and book[prof].max > 0
  end
  for _, r in pairs(book) do if r.max > 0 and Set(r)[tonumber(what)] then return true end end
  return false
end

function C.Makers(what)
  local out, prof = {}, C.ProfessionOf(what)
  for _, m in ipairs(prof and C.BY_ID[prof] and C.Members(prof) or {}) do
    if C.CanMake(m.name, what) then table.insert(out, m) end
  end
  return out
end

-------------------------------------------------
-- Sharing
-------------------------------------------------
local function Hash(text)
  local h = 7
  for i = 1, #text do h = (h * 31 + string.byte(text, i)) % 16777213 end
  return h
end
local function Group(name) return Hash(name) % C.GROUPS + 1 end

local function Hashes()
  local sum, out = {}, {}
  for g = 1, C.GROUPS do sum[g] = 0 end
  for name, book in pairs(DB().book) do
    if LeafVE.Member(name) then
      local g = Group(name)
      for prof, r in pairs(book) do sum[g] = (sum[g] + Hash(name .. prof .. "." .. r.at)) % 16777213 end
    end
  end
  for g = 1, C.GROUPS do out[g] = string.format("%x", sum[g] % 65521) end
  return out
end
function C.Digest() return "WPH:" .. table.concat(Hashes(), ".") end
function C.SendDigest()
  Send(C.Digest())
  C.digestAt = GetTime() + C.EVERY + math.random() * 300
end

function C.SendRecord(name, prof)
  local r = (DB().book[name] or {})[prof]
  if not r then return end
  sentAt[name .. prof] = r.at
  local list, cur = {}, ""
  for s in string.gmatch(r.ids, "[^.]+") do
    if #cur + #s > 160 then
      table.insert(list, cur)
      cur = ""
    end
    cur = cur == "" and s or cur .. "." .. s
  end
  table.insert(list, cur)
  for i, p in ipairs(list) do
    Send(table.concat({ "WP", name, r.at, prof, r.rank, r.max, i, #list, p }, ":"))
  end
end

local function SendIndex(g)
  local list, cur = {}, ""
  for name, book in pairs(DB().book) do
    if LeafVE.Member(name) and Group(name) == g then
      for prof, r in pairs(book) do
        local s = name .. "." .. prof .. "=" .. r.at
        if cur ~= "" and #cur + #s > 210 then
          table.insert(list, cur)
          cur = ""
        end
        cur = cur == "" and s or cur .. ";" .. s
      end
    end
  end
  table.insert(list, cur)
  for i, p in ipairs(list) do Send("WPI:" .. g .. ":" .. i .. ":" .. #list .. ":" .. p) end
end

local function Whole(text, max)
  local n = string.match(text or "", "^%d+$") and tonumber(text)
  return n and n <= max and n or nil
end

function C.OnMessage(cmd, f, sender)
  if cmd == "LBQ" then return Later("digest", 30, 80, C.SendDigest) end
  if cmd == "WPH" then
    local theirs, mine, same = { strsplit(".", f[2] or "") }, Hashes(), true
    if #theirs ~= C.GROUPS then return end
    for g = 1, C.GROUPS do
      if theirs[g] ~= mine[g] then
        same = false
        Later("index" .. g, 2, 25, function() SendIndex(g) end)
      end
    end
    if same then
      later.digest = nil
      C.digestAt = GetTime() + C.EVERY + math.random() * 300
    end
  elseif cmd == "WPI" then
    local g, i, n = Whole(f[2], C.GROUPS), Whole(f[3], 99), Whole(f[4], 99)
    if not g or not i or not n then return end
    local key = sender .. "i" .. g
    local p = parts[key]
    if not p or p.n ~= n or i == 1 then p = { n = n, got = 0, seen = {}, list = {} } parts[key] = p end
    if p.seen[i] then return end
    p.seen[i], p.got = true, p.got + 1
    for name, prof, at in string.gmatch(f[5] or "", "([^;=]+)%.(%d+)=(%d+)") do p.list[name .. "." .. prof] = tonumber(at) end
    if p.got < n then return end
    parts[key] = nil
    local behind = false
    for name, book in pairs(DB().book) do
      if LeafVE.Member(name) and Group(name) == g then
        for prof, r in pairs(book) do
          local id = name .. "." .. prof
          local at = p.list[id]
          p.list[id] = nil
          if not at or at < r.at then
            sentAt[name .. prof] = nil
            Later("rec" .. id, 1, 20, function() if sentAt[name .. prof] ~= r.at then C.SendRecord(name, prof) end end)
          elseif at > r.at then behind = true end
        end
      end
    end
    for id in pairs(p.list) do if LeafVE.Member(string.match(id, "^(.-)%.") or "") then behind = true end end
    -- They hold something newer: say what we hold, and they will send it.
    if behind then Later("index" .. g, 1, 8, function() SendIndex(g) end) end
  elseif cmd == "WP" then
    local m, at, prof = LeafVE.Member(f[2] or ""), Whole(f[3], 1e11), Whole(f[4], 9999)
    local rank, max, i, n = Whole(f[5], 999), Whole(f[6], 999), Whole(f[7], 60), Whole(f[8], 60)
    if not m or not at or not C.BY_ID[prof or 0] or not rank or not max or not i or not n or i < 1 or i > n or at > Now() + 300 then return end
    if string.find(f[9] or "", "[^0-9a-z.]") then return end
    local book = DB().book[m.name]
    local cur = book and book[prof]
    if cur and cur.at >= at then
      if cur.at == at then sentAt[m.name .. prof] = at end
      return
    end
    local key = sender .. m.name .. prof
    local p = parts[key]
    if not p or p.at ~= at or p.n ~= n then p = { at = at, n = n, got = 0, text = {} } parts[key] = p end
    if not p.text[i] then p.got = p.got + 1 end
    p.text[i] = f[9] or ""
    if p.got < n then return end
    parts[key] = nil
    local c = DB()
    c.book[m.name] = c.book[m.name] or {}
    local ids = table.concat(p.text, ".")
    local rec = { at = at, rank = rank, max = max, ids = string.gsub(ids, "^%.+", "") }
    c.book[m.name][prof] = rec
    sentAt[m.name .. prof] = at
    -- Recipes we hadn't heard of are worth checking on this character too.
    if C.BY_ID[prof].crafts then
      c.seen[prof] = c.seen[prof] or {}
      for id in pairs(Set(rec)) do
        if not c.seen[prof][id] then
          c.seen[prof][id] = true
          if c.mine[prof] then C.checkAgain = true end
        end
      end
    end
    -- An old list of our own, from before a reinstall: answer with today's.
    if m.name == LeafVE.Me() then Changed(true) end
    LeafVE.Fire("CRAFTS")
  end
end

-------------------------------------------------
-- Timing
-------------------------------------------------
function C.Status()
  local out = {}
  for _, p in ipairs(C.LIST) do
    local m = DB().mine[p.id]
    if m then
      local n = 0
      for _ in pairs(m.ids) do n = n + 1 end
      table.insert(out, p.name .. " " .. m.rank .. "/" .. m.max .. (p.crafts and ": " .. n .. " recipes" .. (DB().scanned[p.id] and ", fully scanned" or ", open its window once to finish the scan") or ""))
    end
  end
  if #out == 0 then out[1] = "No professions found on this character." end
  if C.lastScan then table.insert(out, "Last window read: " .. C.lastScan .. ".") end
  return out
end

-- Crafting professions whose window hasn't been open yet.
function C.Unscanned()
  local out = {}
  for _, p in ipairs(C.LIST) do if p.crafts and DB().mine[p.id] and not DB().scanned[p.id] then table.insert(out, p) end end
  return out
end

local scanAt
local events = {
  TRADE_SKILL_SHOW = function() scanAt = GetTime() + 0.6 end,
  TRADE_SKILL_LIST_UPDATE = function() scanAt = GetTime() + 0.6 end,
  TRADE_SKILL_DATA_SOURCE_CHANGED = function() scanAt = GetTime() + 0.6 end,
  NEW_RECIPE_LEARNED = C.OnLearned,
  ITEM_DATA_LOAD_RESULT = C.OnItem,
  SKILL_LINES_CHANGED = function() C.skillAt = C.skillAt or GetTime() + 3 end,
  TRADE_SKILL_ITEM_CRAFTED_RESULT = function(data)
    if type(data) == "table" and not Secret(data.itemID) and data.itemID then LeafVE.Fire("CRAFTED", data.itemID, not Secret(data.quantity) and data.quantity or 1) end
  end,
}
C.events = events
local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...) events[event](...) end)

function C.Start()
  for event in pairs(events) do pcall(frame.RegisterEvent, frame, event) end
  C.ReadSkills()
  C.QuietScan()
  -- Drop members who left long ago is not needed: lists of non-members are ignored.
  C.digestAt = GetTime() + 35 + math.random() * 50
  changedAt = changedAt or GetTime() + 20
end

function C.Tick()
  local now = GetTime()
  if scanAt and now >= scanAt then
    scanAt = nil
    local ok, why = pcall(C.WindowScan)
    if not ok then C.lastScan = "error, " .. tostring(why) end
  end
  if C.skillAt and now >= C.skillAt then
    C.skillAt = nil
    C.ReadSkills()
  end
  if C.checkAgain and not UnitAffectingCombat("player") then
    C.checkAgain = false
    C.QuietScan()
  end
  if LeafVE.perf.quiet then return end
  if changedAt and now >= changedAt then
    changedAt = nil
    Publish()
    LeafVE.Fire("CRAFTS")
  end
  if not IsInGuild() then return end
  if now >= (C.digestAt or math.huge) then C.SendDigest() end
  for key, job in pairs(later) do
    if now >= job.at then
      later[key] = nil
      job.fn()
      break
    end
  end
end
