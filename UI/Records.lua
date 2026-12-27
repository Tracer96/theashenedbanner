-- The Ashen Banner (WoW: Forever): the Records page. Every dungeon and raid,
-- then every boss inside it, by damage or by healing.

local L = LeafVE
local K = L.Kit
local R = L.Records
local ART = K.ART
local GOLD, EMBER, DIM, BONE = K.GOLD, K.EMBER, K.DIM, K.BONE
local W, ROWS, ROW_H, BOSSES = 434, 13, 36, 14
local page
local kind, place, boss, offset = "d", nil, nil, 0
local MAPS = { [0] = "INV_Misc_Map_01", "INV_Misc_Map_01", "INV_Misc_Map02", "INV_Misc_Map03", "INV_Misc_Head_Dragon_01" }

local function Hover(f)
  local t = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
  t:SetAllPoints()
end

local function Chip(text, x, onClick)
  local b = CreateFrame("Button", nil, page)
  b:SetSize(100, 24)
  b:SetPoint("TOPLEFT", x, 0)
  K.TabPlate(b)
  Hover(b)
  b.label = K.Text(b, "GameFontHighlight", DIM, "CENTER")
  b.label:SetPoint("CENTER")
  b.label:SetText(text)
  b:SetScript("OnClick", function()
    onClick()
    L.RefreshWindow()
  end)
  return b
end

function L.BuildRecords(win)
  page = CreateFrame("Frame", nil, win)
  page:SetSize(W, 532)
  page:SetPoint("TOPLEFT", 259, -138)
  page.kinds = { d = Chip("Damage", 0, function() kind = "d" end), h = Chip("Healing", 104, function() kind = "h" end) }
  page.back = Chip("All places", 326, function() place, boss = nil, nil end)
  page.count = K.Text(page, "GameFontHighlightSmall", DIM, "RIGHT", 200)
  page.count:SetPoint("TOPRIGHT", -8, -7)

  -- Every dungeon and raid
  page.rows = {}
  for i = 1, ROWS do
    local f = CreateFrame("Button", nil, page)
    f:SetSize(426, ROW_H - 3)
    f:SetPoint("TOPLEFT", 0, -34 - (i - 1) * ROW_H)
    K.Row(f)
    Hover(f)
    f.icon = K.Icon(f, 28)
    f.icon:SetPoint("LEFT", 5, 0)
    f.name = K.Text(f, "GameFontNormal", BONE, "LEFT", 210)
    f.name:SetPoint("TOPLEFT", 42, -3)
    f.range = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 210)
    f.range:SetPoint("BOTTOMLEFT", 42, 3)
    f.who = K.Text(f, "GameFontHighlight", BONE, "RIGHT", 116)
    f.who:SetPoint("TOPRIGHT", -56, -3)
    f.on = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 150)
    f.on:SetPoint("BOTTOMRIGHT", -56, 3)
    f.v = K.Text(f, "GameFontNormalLarge", GOLD, "RIGHT", 48)
    f.v:SetPoint("RIGHT", -6, 0)
    f:SetScript("OnClick", function()
      place, boss = f.place, nil
      L.RefreshWindow()
    end)
    page.rows[i] = f
  end

  -- One place: its bosses on the left, the chosen boss's best on the right
  local one = CreateFrame("Frame", nil, page)
  one:SetAllPoints()
  page.one = one
  one.name = K.Heading(one, "", 0, -34, W, true)
  one.range = K.Text(one, "GameFontHighlightSmall", { 0.78, 0.68, 0.54 }, "CENTER", W)
  one.range:SetPoint("TOPLEFT", 0, -64)
  one.bosses = {}
  for i = 1, BOSSES do
    local b = CreateFrame("Button", nil, one)
    b:SetSize(154, 29)
    b:SetPoint("TOPLEFT", 0, -88 - (i - 1) * 30)
    K.Row(b)
    Hover(b)
    b.label = K.Text(b, "GameFontHighlight", BONE, "LEFT", 142)
    b.label:SetPoint("LEFT", 8, 0)
    b:SetScript("OnClick", function()
      boss = b.boss
      L.RefreshWindow()
    end)
    one.bosses[i] = b
  end
  K.Panel(one, 164, -82, 268, 82)
  local light = K.Glow(one, 300, 190, 0.42)
  light:SetPoint("TOPLEFT", 156, -64)
  one.shield = K.Tex(one, ART .. "rank_1", "ARTWORK")
  one.shield:SetSize(66, 66)
  one.shield:SetPoint("TOPLEFT", 172, -88)
  one.first = K.Title(one, 19, "LEFT", 190)
  one.first:SetPoint("TOPLEFT", 244, -92)
  one.value = K.Title(one, 26, "LEFT", 190)
  one.value:SetPoint("TOPLEFT", 244, -113)
  one.when = K.Text(one, "GameFontHighlightSmall", DIM, "LEFT", 190)
  one.when:SetPoint("TOPLEFT", 244, -143)
  one.places = {}
  for i = 2, R.TOP do
    local f = CreateFrame("Button", nil, one)
    f:SetSize(260, 38)
    f:SetPoint("TOPLEFT", 168, -166 - (i - 2) * 40)
    K.Row(f)
    Hover(f)
    f.shield = K.Tex(f, ART .. "rank_" .. math.min(i, 5), "ARTWORK")
    f.shield:SetSize(32, 32)
    f.shield:SetPoint("LEFT", 2, 0)
    f.num = K.Text(f, "GameFontNormal", BONE, "CENTER", 32)
    f.num:SetPoint("LEFT", 2, 0)
    f.num:SetText(i)
    f.name = K.Text(f, "GameFontNormal", BONE, "LEFT", 150)
    f.name:SetPoint("TOPLEFT", 42, -5)
    f.bar = K.Bar(f, 150, 7)
    f.bar:SetPoint("BOTTOMLEFT", 42, 7)
    f.v = K.Text(f, "GameFontNormalLarge", GOLD, "RIGHT", 58)
    f.v:SetPoint("RIGHT", -4, 0)
    f:SetScript("OnClick", function() if f.who then L.SelectMember(f.who) end end)
    one.places[i] = f
  end
  one.mine = K.Text(one, "GameFontHighlight", GOLD, "CENTER", 260)
  one.mine:SetPoint("TOPLEFT", 168, -454)
  one.foot = K.Text(one, "GameFontHighlightSmall", DIM, "CENTER", 420)
  one.foot:SetPoint("TOPLEFT", 7, -514)
  return page
end

local function DrawPlaces()
  offset = math.max(0, math.min(offset, #R.PLACES - ROWS))
  local claimed = 0
  for _, p in ipairs(R.PLACES) do if R.Leader(p, kind) then claimed = claimed + 1 end end
  page.count:SetText(claimed .. " of " .. #R.PLACES .. " claimed")
  for i, f in ipairs(page.rows) do
    local p = R.PLACES[i + offset]
    local c, on = R.Leader(p, kind)
    f.place = p
    f.icon.tex:SetTexture("Interface\\Icons\\" .. MAPS[p.tier])
    f.icon.tex:SetDesaturated(c == nil)
    f.name:SetText(p.name)
    f.name:SetTextColor(unpack(c and GOLD or BONE))
    f.range:SetText(R.Bracket(p) .. (p.raid and "   Raid" or ""))
    f.who:SetText(c and c.name or "Unclaimed")
    local m = c and L.Member(c.name)
    if c then f.who:SetTextColor(K.ClassColor(m and m.class)) else f.who:SetTextColor(unpack(DIM)) end
    f.on:SetText(c and L.EnsureDB().records.boss[on].name or "")
    f.v:SetText(c and K.Num(c.v) or "")
  end
  L.ShowScroll(#R.PLACES, ROWS, offset, 172, ROWS * ROW_H - 3)
end

local function DrawPlace()
  local one, db, me = page.one, R.DB(), L.Me()
  local ids = R.Bosses(place)
  table.sort(ids, function(a, b) return db.boss[a].name < db.boss[b].name end)
  local found = false
  for _, id in ipairs(ids) do if id == boss then found = true end end
  if not found then boss = ids[1] end
  one.name:SetText(place.name)
  one.range:SetText(R.Bracket(place) .. "   At least 75% guild")
  for i, b in ipairs(one.bosses) do
    local id = ids[i]
    b:SetShown(id ~= nil or i == 1)
    b.boss = id
    b:Lit(id ~= nil and id == boss)
    b.label:SetText(id and db.boss[id].name or "No boss yet")
    b.label:SetTextColor(unpack(id == boss and id and GOLD or id and BONE or DIM))
  end
  local top = boss and R.Top(boss, kind) or {}
  local c = top[1]
  local m = c and L.Member(c.name)
  one.shield:SetDesaturated(c == nil)
  one.shield:SetAlpha(c and 1 or 0.5)
  one.first:SetText(c and c.name or "Unclaimed")
  if c then one.first:SetTextColor(K.ClassColor(m and m.class)) else one.first:SetTextColor(unpack(DIM)) end
  one.value:SetText(c and K.Num(c.v) or "")
  one.when:SetText(c and (kind == "d" and "damage" or "healing") .. " a second   Level " .. c.level .. "   " .. date("%b %d", c.at) or "Beat a boss here to take the first place.")
  for i = 2, R.TOP do
    local f, r = one.places[i], top[i]
    f.who = r and r.name
    f.shield:SetDesaturated(r == nil)
    f:SetAlpha(r and 1 or 0.5)
    f.name:SetText(r and r.name or "Unclaimed")
    local rm = r and L.Member(r.name)
    if r then f.name:SetTextColor(K.ClassColor(rm and rm.class)) else f.name:SetTextColor(unpack(DIM)) end
    f.bar:Set(r and r.v / top[1].v or 0)
    f.v:SetText(r and K.Num(r.v) or "")
    f:Lit(r ~= nil and L.SamePlayer(r.name, me))
  end
  local mine = boss and db.mine[boss] and db.mine[boss][kind]
  local shown = false
  for _, r in ipairs(top) do if mine and L.SamePlayer(r.name, me) and r.v >= mine.v * (1 - R.SAME) - 2 then shown = true end end
  one.mine:SetText(mine and "Your best: " .. K.Num(mine.v) .. (not shown and #top < R.TOP and "   waiting for a second addon" or "") or "")
  one.foot:SetText("Two guildmates' addons must agree before a score counts.")
  L.ShowScroll(1, 1, 0, 172, 10)
end

function L.DrawRecords()
  for k, b in pairs(page.kinds) do
    b:Lit(k == kind)
    b.label:SetTextColor(unpack(k == kind and GOLD or DIM))
  end
  for _, f in ipairs(page.rows) do f:SetShown(place == nil) end
  page.one:SetShown(place ~= nil)
  page.back:SetShown(place ~= nil)
  page.count:SetShown(place == nil)
  if place then DrawPlace() else DrawPlaces() end
end

function L.ScrollRecords(by) offset = offset + by end
function L.OpenRecord(key) place, boss = R.BY_KEY[key], nil end
