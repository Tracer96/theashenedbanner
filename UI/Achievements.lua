-- The Ashen Banner (WoW: Forever): achievement page, details and pop-ups.

local L = LeafVE
local K, D = L.Kit, L.AchData
local ART, WHITE = K.ART, K.WHITE
local GOLD, EMBER, DIM, BONE = K.GOLD, K.EMBER, K.DIM, K.BONE

local SHOWN, CARD_H = 8, 58
local page, detail
local cat, picked, offset = 1, nil, 0
local DrawTitles, nearest
local titles = false -- showing the titles page instead of a category

-- Every achievement in the category, with the steps of a chain kept together.
local function Root(def)
  while def.after do def = D.BY_ID[def.after] end
  return def.id
end

local function Listed()
  local done, out = L.Ach.DB().done, {}
  for _, def in ipairs(D.LIST) do
    if def.cat == cat then table.insert(out, def) end
  end
  table.sort(out, function(a, b)
    local x, y = done[a.id] ~= nil, done[b.id] ~= nil
    if x ~= y then return y end -- still to do comes first
    local p, q = Root(a), Root(b)
    if p ~= q then return p < q end
    return a.id < b.id
  end)
  return out
end

local Icon, Num = K.Icon, K.Num

-------------------------------------------------
-- Page
-------------------------------------------------
function L.BuildAchievements(win)
  page = CreateFrame("Frame", nil, win)
  page:SetSize(434, 532)
  page:SetPoint("TOPLEFT", 259, -138)

  page.chips = {}
  for i, c in ipairs(D.CATEGORIES) do
    local b = CreateFrame("Button", nil, page)
    b:SetSize(106, 26)
    b:SetPoint("TOPLEFT", ((i - 1) % 4) * 109, -math.floor((i - 1) / 4) * 29)
    K.TabPlate(b)
    local hover = K.Tex(b, ART .. "glow", "HIGHLIGHT", GOLD, 0.25)
    hover:SetAllPoints()
    b.fill = K.Tex(b, WHITE, "BORDER", EMBER)
    b.fill:SetPoint("BOTTOMLEFT", 8, 3)
    b.fill:SetHeight(2)
    b.label = K.Text(b, "GameFontHighlightSmall", DIM, "CENTER", 104)
    b.label:SetPoint("CENTER")
    b.label:SetText(c[2])
    b:SetScript("OnClick", function()
      cat, offset, picked = c[1], 0, nil
      L.RefreshWindow()
    end)
    page.chips[i] = b
  end

  -- Shown in place of the categories on the titles page.
  page.wearing = K.Text(page, "GameFontHighlight", { 0.25, 1, 0.25 }, "CENTER", 430)
  page.wearing:SetPoint("TOP", 0, -8)
  page.how = K.Text(page, "GameFontHighlightSmall", DIM, "CENTER", 420)
  page.how:SetPoint("TOP", 0, -34)

  page.cards = {}
  for i = 1, SHOWN do
    local f = CreateFrame("Button", nil, page)
    f:SetSize(426, CARD_H - 4)
    f:SetPoint("TOPLEFT", 0, -64 - (i - 1) * CARD_H)
    K.Row(f)
    f.lit = K.Tex(f, ART .. "fade", "BORDER", EMBER, 0.30)
    f.lit:SetAllPoints()
    f.pick = K.Tex(f, ART .. "fade", "BORDER", GOLD, 0.26)
    f.pick:SetAllPoints()
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.icon = Icon(f, 40)
    f.icon:SetPoint("LEFT", 7, 0)
    f.name = K.Text(f, "GameFontNormal", GOLD, "LEFT", 290)
    f.name:SetPoint("TOPLEFT", 57, -5)
    f.desc = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 312)
    f.desc:SetPoint("TOPLEFT", 57, -22)
    f.bar = K.Bar(f, 216, 8)
    f.bar:SetPoint("BOTTOMLEFT", 57, 6)
    f.prog = K.Text(f, "GameFontHighlightSmall", BONE, "LEFT", 112)
    f.prog:SetPoint("BOTTOMLEFT", 279, 3)
    f.shield = K.Tex(f, ART .. "rank_1", "ARTWORK")
    f.shield:SetSize(44, 44)
    f.shield:SetPoint("RIGHT", -6, 0)
    f.pts = K.Text(f, "GameFontNormal", BONE, "CENTER", 44)
    f.pts:SetPoint("RIGHT", -6, 0)
    f:SetScript("OnClick", function()
      picked = f.id
      L.RefreshWindow()
    end)
    page.cards[i] = f
  end

  detail = CreateFrame("Frame", nil, win)
  detail:SetSize(452, 652)
  detail:SetPoint("TOPLEFT", 720, -36)
  local art = K.Tex(detail, ART .. "detail", "BACKGROUND")
  art:SetAllPoints()
  -- The star of this page: one achievement, on the altar
  detail.flame = K.Flame(detail, 150, 0.95)
  detail.flame:SetPoint("TOP", 0, 6)
  detail.tag = K.Text(detail, "GameFontHighlightSmall", { 1, 0.62, 0.30 }, "CENTER", 300)
  detail.tag:SetPoint("TOP", 0, -10)
  detail.icon = Icon(detail, 84)
  detail.icon:SetPoint("TOP", 0, -34)
  detail.name = K.Title(detail, 25, "CENTER", 420)
  detail.name:SetPoint("TOP", 0, -126)
  detail.desc = K.Text(detail, "GameFontHighlight", BONE, "CENTER", 340)
  detail.desc:SetPoint("TOP", 0, -158)
  detail.desc:SetWordWrap(true)
  detail.when = K.Text(detail, "GameFontNormal", GOLD, "CENTER", 380)
  detail.when:SetPoint("TOP", 0, -198)
  detail.bar = K.Bar(detail, 280, 11)
  detail.bar:SetPoint("TOP", 0, -218)
  -- Three facts in a row
  local strip = K.Plate(detail, "row")
  strip:SetSize(412, 46)
  strip:SetPoint("TOPLEFT", 20, -240)
  detail.facts = {}
  for i = 1, 3 do
    local x = 26 + (i - 1) * 134
    local v = K.Title(detail, 18, "CENTER", 130)
    v:SetPoint("TOPLEFT", x, -247)
    local t = K.Text(detail, "GameFontHighlightSmall", DIM, "CENTER", 130)
    t:SetPoint("TOPLEFT", x, -268)
    if i > 1 then
      local rail = K.Tex(detail, WHITE, "ARTWORK", { 0.55, 0.38, 0.19 }, 0.35)
      rail:SetSize(1, 34)
      rail:SetPoint("TOPLEFT", x - 2, -246)
    end
    detail.facts[i] = { value = v, label = t }
  end

  -- Left: the path it belongs to, or what to go for next
  detail.leftHead = K.Heading(detail, "", 20, -292, 200)
  detail.path = {}
  for i = 1, 4 do
    local f = CreateFrame("Button", nil, detail)
    f:SetSize(200, 36)
    f:SetPoint("TOPLEFT", 20, -322 - (i - 1) * 38)
    K.Row(f)
    f.pick = K.Tex(f, ART .. "fade", "BORDER", GOLD, 0.24)
    f.pick:SetAllPoints()
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.16)
    hover:SetAllPoints()
    f.icon = Icon(f, 30)
    f.icon:SetPoint("LEFT", 3, 0)
    f.name = K.Text(f, "GameFontHighlight", BONE, "LEFT", 158)
    f.name:SetPoint("TOPLEFT", 40, -3)
    f.bar = K.Bar(f, 92, 6)
    f.bar:SetPoint("BOTTOMLEFT", 40, 7)
    f.state = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 66)
    f.state:SetPoint("BOTTOMLEFT", 138, 3)
    f:SetScript("OnClick", function()
      picked = f.id
      L.RefreshWindow()
    end)
    detail.path[i] = f
  end

  -- Right: who leads, what has counted, or the latest from the guild
  detail.rightHead = K.Heading(detail, "", 232, -292, 200)
  detail.list = {}
  for i = 1, 7 do
    local f = CreateFrame("Button", nil, detail)
    f:SetSize(200, 21)
    f:SetPoint("TOPLEFT", 232, -321 - (i - 1) * 22)
    K.Row(f)
    f.num = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 14)
    f.num:SetPoint("LEFT", 7, 0)
    f.name = K.Text(f, "GameFontHighlightSmall", BONE, "LEFT", 118)
    f.name:SetPoint("LEFT", 18, 0)
    f.value = K.Text(f, "GameFontHighlightSmall", GOLD, "RIGHT", 62)
    f.value:SetPoint("RIGHT", -8, 0)
    detail.list[i] = f
  end

  -- A checklist takes both columns
  detail.wideHead = K.Heading(detail, "Checklist", 20, -292, 412)
  detail.lines = {}
  for i = 1, 18 do
    local x, y = i > 9 and 238 or 24, -320 - ((i - 1) % 9) * 17
    local t = K.Text(detail, "GameFontHighlightSmall", BONE, "LEFT", 180)
    t:SetPoint("TOPLEFT", x + 14, y)
    local dot = K.Tex(detail, ART .. "dot", "ARTWORK")
    dot:SetSize(8, 8)
    dot:SetPoint("TOPLEFT", x, y - 3)
    detail.lines[i] = { text = t, dot = dot }
  end

  -- The first five in the guild
  detail.firstHead = K.Heading(detail, "First to Earn It", 20, -482, 412, true)
  detail.first = {}
  for i = 1, 5 do
    local f = CreateFrame("Button", nil, detail)
    f:SetSize(80, 70)
    f:SetPoint("TOPLEFT", 20 + (i - 1) * 83, -508)
    K.Row(f)
    f.shield = K.Tex(f, ART .. "rank_" .. i, "ARTWORK")
    f.shield:SetSize(36, 36)
    f.shield:SetPoint("TOP", 0, -2)
    f.num = K.Text(f, "GameFontNormal", BONE, "CENTER", 36)
    f.num:SetPoint("TOP", 0, -12)
    f.name = K.Text(f, "GameFontHighlightSmall", BONE, "CENTER", 82)
    f.name:SetPoint("TOP", 0, -40)
    f.when = K.Text(f, "GameFontHighlightSmall", DIM, "CENTER", 82)
    f.when:SetPoint("TOP", 0, -53)
    detail.first[i] = f
  end

  detail.rule = K.Text(detail, "GameFontHighlightSmall", { 0.80, 0.62, 0.36 }, "CENTER", 390)
  detail.rule:SetPoint("TOP", 0, -582)
  detail.rule:SetWordWrap(true)
  detail.title = K.Button(detail, 230, 30, "", function() if picked then L.Ach.SetTitle(picked) end end)
  detail.title:SetPoint("TOP", 0, -613)
  return page, detail
end

local function Facts(...)
  for i, f in ipairs(detail.facts) do
    local value, label, color = unpack((select(i, ...)))
    f.value:SetText(value)
    f.value:SetTextColor(unpack(color or GOLD))
    f.label:SetText(label)
  end
end

-- Up to four linked rows on the left.
local function Path(head, rows)
  detail.leftHead:SetText(head)
  for i, f in ipairs(detail.path) do
    local r = rows[i]
    f:SetShown(r ~= nil)
    if r then
      f.id = r.id
      f.icon.tex:SetTexture(r.icon)
      f.icon.tex:SetDesaturated(not r.done)
      f.name:SetText(r.name)
      f.name:SetTextColor(unpack(r.done and GOLD or BONE))
      f.pick:SetShown(r.id == picked)
      f.bar:Set(r.done and 1 or r.have / r.need)
      f.state:SetText(r.done and "Earned" or r.need >= 5000 and math.floor(r.have * 100 / r.need) .. "%" or Num(r.have) .. "/" .. Num(r.need))
      f.state:SetTextColor(unpack(r.done and GOLD or DIM))
    end
  end
end

-- Up to seven lines on the right. Empty places stay visible, waiting.
local function List(head, rows, numbered, none)
  detail.rightHead:SetText(head)
  for i, f in ipairs(detail.list) do
    local r = rows[i]
    f:SetShown(true)
    f.num:SetText(numbered and i or "")
    f.name:SetPoint("LEFT", numbered and 20 or 8, 0)
    f.name:SetWidth(numbered and 112 or 124)
    f.name:SetText(r and r.name or numbered and "Unclaimed" or i == 1 and none or "")
    f.value:SetText(r and r.value or "")
    if r and r.who then f.value:SetTextColor(K.ClassColor(r.who)) else f.value:SetTextColor(unpack(GOLD)) end
    if r and r.class then f.name:SetTextColor(K.ClassColor(r.class)) else f.name:SetTextColor(unpack(r and BONE or { 0.42, 0.38, 0.34 })) end
    f:SetScript("OnEnter", nil)
    f:SetScript("OnLeave", nil)
    if r and r.tip then K.Tip(f, function(tip) tip:AddLine(r.tip, 1, 1, 1) end) end
  end
end

-- A guild-wide goal shows how far it has come instead.
local function Milestones(have, need, done)
  for i, f in ipairs(detail.first) do
    local at = need * i / 5
    local lit = done or have >= at
    f.shield:SetDesaturated(not lit)
    f.shield:SetAlpha(lit and 1 or 0.45)
    f.num:SetText("")
    f.name:SetText(i * 20 .. "%")
    f.name:SetTextColor(unpack(lit and GOLD or { 0.42, 0.38, 0.34 }))
    f.when:SetText(Num(math.ceil(at)))
  end
end

local function First(holders, waiting)
  for i, f in ipairs(detail.first) do
    local h = holders[i]
    local m = h and L.Member(h.name)
    f.shield:SetDesaturated(h == nil)
    f.shield:SetAlpha(h and 1 or 0.45)
    f.num:SetText(i)
    f.num:SetTextColor(unpack(h and BONE or { 0.42, 0.38, 0.34 }))
    f.name:SetText(h and h.name or waiting or "Unclaimed")
    if h then f.name:SetTextColor(K.ClassColor(m and m.class)) else f.name:SetTextColor(0.42, 0.38, 0.34) end
    f.when:SetText(h and date("%b %d", h.at) or "")
  end
end

local function Columns(steps)
  for _, f in ipairs(detail.path) do if steps then f:SetShown(false) end end
  for _, f in ipairs(detail.list) do if steps then f:SetShown(false) end end
  for i, line in ipairs(detail.lines) do
    local n = steps and #steps or 0
    -- Short lists share the two columns evenly.
    local per = math.max(1, math.min(9, math.ceil(n / 2)))
    local col, row = i > 9 and 2 or 1, (i - 1) % 9 + 1
    local s = steps and row <= per and steps[(col - 1) * per + row]
    if s then
      local x, y = i > 9 and 238 or 24, -320 - (row - 1) * math.min(22, 153 / per)
      line.text:SetPoint("TOPLEFT", x + 14, y)
      line.dot:SetPoint("TOPLEFT", x, y - 3)
    end
    line.text:SetShown(s and true or false)
    line.dot:SetShown(s and true or false)
    if s then
      line.text:SetText(s[1])
      line.text:SetTextColor(unpack(s[2] and BONE or DIM))
      line.dot:SetVertexColor(unpack(s[2] and EMBER or { 0.30, 0.27, 0.25 }))
    end
  end
  detail.wideHead:SetText(steps and "Checklist" or "")
  detail.wideHead.rule:SetShown(steps ~= nil)
  detail.leftHead.rule:SetShown(steps == nil)
  detail.rightHead.rule:SetShown(steps == nil)
  if steps then
    detail.leftHead:SetText("")
    detail.rightHead:SetText("")
  end
end

local function Row(def)
  local have, need = L.Ach.Progress(def)
  return { id = def.id, icon = def.icon, name = def.name, done = L.Ach.DB().done[def.id] ~= nil, have = have, need = need }
end

local function DrawDetail(def)
  local A = L.Ach
  local a = A.DB()
  local done = a.done[def.id]
  local have, need, steps, record = A.Progress(def)
  detail.icon.tex:SetTexture(def.icon)
  detail.icon.tex:SetDesaturated(not done)
  detail.flame:SetShown(done ~= nil)
  detail.name:SetText(def.name)
  detail.desc:SetText(def.desc)
  detail.when:SetText(done and "Earned " .. date("%B %d, %Y", done) or record and "Claimed by " .. record.by
    or def.first and "Unclaimed" or Num(have) .. " of " .. Num(need))
  detail.bar:SetShown(not def.first)
  detail.bar:Set(done and 1 or have / need)
  detail.tag:SetText(def == nearest and "Closest to earning" or "")

  local got, all = A.Rarity(def)
  Facts({ def.pts > 0 and def.pts or "Honor", def.pts > 0 and "points" or "one of a kind" },
    { def.sum and (done and "Earned" or math.floor(have * 100 / need) .. "%") or got .. " of " .. all, def.sum and "by the whole guild" or "members have it" },
    { def.title or "None", def.title and "title reward" or "title", def.title and { 0.95, 0.62, 0.95 } or DIM })

  Columns(steps)
  if not steps then
    local chain, rows = A.Chain(def), {}
    for _, d in ipairs(#chain > 1 and chain or A.Alike(def, 4)) do table.insert(rows, Row(d)) end
    Path(#chain > 1 and "The Path" or "Go for Next", rows)

    local leaders, counted, list = A.Leaders(def), A.Counted(def), {}
    if leaders then
      for _, e in ipairs(leaders) do
        local m = L.Member(e.name)
        table.insert(list, { name = e.name, value = Num(math.floor(e.v)), class = m and m.class })
      end
      List("Leading the Guild", list, true)
    elseif counted then
      for _, e in ipairs(counted) do table.insert(list, { name = e.name, value = e.at > 1e9 and date("%b %d", e.at) or "", class = e.class }) end
      List("Counted So Far", list, false, "Nothing has counted yet.")
    else
      for _, e in ipairs(A.News(def.cat)) do
        local m = L.Member(e.name)
        table.insert(list, { name = e.def.name, value = string.match(e.name, "^%S+"), who = m and m.class, tip = e.name .. ", " .. date("%B %d", e.at) })
      end
      List("Latest in " .. D.CATEGORIES[def.cat][2], list, false, "No one has yet.")
    end
  end

  -- A guild first has one holder, or the raid that shared the kill.
  detail.firstHead:SetText(def.sum and "Guild Milestones" or def.first and "Those Who Were There" or "First to Earn It")
  if def.sum and def.goal >= 5 then Milestones(have, need, done ~= nil) else First(A.Holders(def.id), def.sum and "Together" or nil) end
  detail.rule:SetText(record and not done and "Awarded once it has stood for a day." or def.rule and D.RULES[def.rule]
    or def.sum and "Every member's addon adds their share, even while they're offline." or "Counts from the day you installed the addon.")
  detail.title:SetShown(def.title ~= nil and done ~= nil)
  if def.title then detail.title.label:SetText(a.title == def.id and "Remove title" or "Use \"" .. def.title .. "\"") end
end

-------------------------------------------------
-- Titles: the same page, listing every title instead
-------------------------------------------------
local function DrawTitle(t)
  local T, a, me = L.Titles, L.Ach.DB(), L.Me()
  local earned = T.Earned(t)
  local have, need = T.Progress(t)
  detail.icon.tex:SetTexture(t.icon)
  detail.icon.tex:SetDesaturated(not earned)
  detail.flame:SetShown(earned ~= nil)
  detail.name:SetText(T.Colored(t, me) or "Guild rank")
  detail.desc:SetText(t.desc)
  detail.when:SetText(t.id == T.RANK and "" or earned and "Earned " .. date("%B %d, %Y", earned) or Num(have) .. " of " .. Num(need))
  detail.bar:SetShown(not earned)
  detail.bar:Set(have / need)
  detail.tag:SetText(a.title == t.id and "In use" or "")
  Columns(nil)
  local worn, holders = {}, {}
  for _, m in ipairs(L.roster.list) do
    if T.Of(m.name) == t then table.insert(worn, { name = m.name, value = m.online and "Online" or "", class = m.class }) end
  end
  if t.ach then holders = L.Ach.Holders(t.id)
  elseif t.badge then
    local b = L.Badges.DB()
    if b.done[t.badge.num] then table.insert(holders, { name = me, at = b.done[t.badge.num] }) end
    for name, book in pairs(b.book) do
      if book.done[t.badge.num] and L.Member(name) and not L.SamePlayer(name, me) then table.insert(holders, { name = name, at = book.done[t.badge.num] }) end
    end
    table.sort(holders, function(x, y) return x.at < y.at or x.at == y.at and x.name < y.name end)
  end
  local q = L.Badges.QUALITY[t.quality]
  Facts({ t.id == T.RANK and "Rank" or t.ach and "Deed" or "Badge", "comes from" },
    { t.id == T.RANK and "All" or #holders, t.id == T.RANK and "members have one" or #holders == 1 and "member has it" or "members have it" },
    { q and q[1] or "Guild", "rarity", q and { q[2], q[3], q[4] } })
  -- Titles still to earn, closest first
  local rows = {}
  for i, o in ipairs(T.LIST) do
    if o ~= t and not T.Earned(o) then
      local h, n = T.Progress(o)
      table.insert(rows, { id = o.id, icon = o.icon, name = T.Colored(o, me) or "Guild rank", done = false, have = h, need = n, i = i })
    end
  end
  table.sort(rows, function(x, y)
    local p, r = x.have / x.need, y.have / y.need
    return p > r or p == r and x.i < y.i
  end)
  Path("Closest Titles", rows)
  List("Worn By", worn, false, "No one right now.")
  detail.firstHead:SetText("First to Earn It")
  First(holders, t.id == T.RANK and "By rank" or nil)
  detail.rule:SetText("Worn after your first name in guild chat, for members who have the addon.")
  detail.title:SetShown(earned ~= nil)
  detail.title.label:SetText(a.title == t.id and "Remove title" or "Use \"" .. (T.Text(t, me) or "") .. "\"")
end

function DrawTitles()
  local T, a, me = L.Titles, L.Ach.DB(), L.Me()
  local worn = a.title and T.BY_ID[a.title]
  local title = worn and T.Colored(worn, me)
  page.wearing:SetText("[Guild] [" .. T.Styled(me or "You") .. "]: For the Banner!")
  page.how:SetText(title and "This is how you look in guild chat." or "Pick a title you've earned to wear it in guild chat.")

  local list = {}
  for _, t in ipairs(T.LIST) do table.insert(list, t) end
  table.sort(list, function(x, y)
    local p, q = T.Earned(x) ~= nil, T.Earned(y) ~= nil
    if p ~= q then return p end
    if x.quality ~= y.quality then return x.quality < y.quality end
    return x.id < y.id
  end)
  offset = math.max(0, math.min(offset, #list - SHOWN))
  if not T.BY_ID[picked or 0] then picked = list[1].id end
  for i, f in ipairs(page.cards) do
    local t = list[i + offset]
    f:SetShown(t ~= nil)
    if t then
      local earned = T.Earned(t)
      local have, need = T.Progress(t)
      f.id = t.id
      f.icon.tex:SetTexture(t.icon)
      f.icon.tex:SetDesaturated(not earned)
      f.name:SetTextColor(unpack(BONE))
      f.name:SetText((T.Colored(t, me) or "Guild rank") .. (a.title == t.id and "   |cff66cc66In use|r" or ""))
      f.desc:SetText("From " .. t.from)
      f.lit:SetShown(earned ~= nil)
      f.pick:SetShown(t.id == picked)
      f.shield:SetTexture(ART .. (earned and "rank_1" or "rank_5"))
      f.pts:SetText("")
      f.bar:SetShown(not earned)
      f.bar:Set(have / need)
      f.prog:SetPoint("BOTTOMLEFT", earned and 57 or 279, 3)
      f.prog:SetWidth(earned and 300 or 112)
      f.prog:SetText(earned and (t.id == T.RANK and "Always yours" or "Earned " .. date("%b %d, %Y", earned)) or Num(have) .. " / " .. Num(need))
    end
  end
  L.ShowScroll(#list, SHOWN, offset, 202, SHOWN * CARD_H - 4)
  DrawTitle(T.BY_ID[picked])
end

function L.DrawAchievements(asTitles)
  asTitles = asTitles and true or false
  if asTitles ~= titles then titles, picked, offset = asTitles, asTitles and L.Ach.DB().title or nil, 0 end
  local A = L.Ach
  local a = A.DB()
  for i, c in ipairs(D.CATEGORIES) do
    local got, all = 0, 0
    for _, def in ipairs(D.LIST) do
      if def.cat == c[1] then
        all = all + 1
        if a.done[def.id] then got = got + 1 end
      end
    end
    local b = page.chips[i]
    b:SetShown(not titles)
    b.label:SetText(c[2] .. "  " .. got .. "/" .. all)
    b.label:SetTextColor(unpack(c[1] == cat and GOLD or DIM))
    b:Lit(c[1] == cat)
    b.fill:SetShown(got > 0)
    b.fill:SetWidth(math.max(1, 90 * got / all))
  end

  page.wearing:SetShown(titles)
  page.how:SetShown(titles)
  if titles then return DrawTitles() end

  local list = Listed()
  offset = math.max(0, math.min(offset, #list - SHOWN))
  local found = false
  for _, def in ipairs(list) do if def.id == picked then found = true end end
  -- Start on whichever is closest to done, so there is always a next goal.
  local best = 0
  nearest = nil
  for _, def in ipairs(list) do
    if not a.done[def.id] and not def.first then
      local have, need = A.Progress(def)
      if have / need > best then best, nearest = have / need, def end
    end
  end
  if not found then
    local start = nearest or list[1]
    picked = start and start.id
    for i, def in ipairs(list) do
      if def == start and i > SHOWN then offset = math.min(i - 4, #list - SHOWN) end
    end
  end
  for i, f in ipairs(page.cards) do
    local def = list[i + offset]
    f:SetShown(def ~= nil)
    if def then
      local done = a.done[def.id]
      local have, need, _, record = A.Progress(def)
      f.id = def.id
      f.icon.tex:SetTexture(def.icon)
      f.icon.tex:SetDesaturated(not done)
      f.name:SetText(def.name)
      f.name:SetTextColor(unpack(done and GOLD or BONE))
      f.desc:SetText(def.desc)
      f.lit:SetShown(done ~= nil)
      f.pick:SetShown(def.id == picked)
      f.shield:SetTexture(ART .. (done and "rank_1" or "rank_5"))
      f.pts:SetText(def.pts > 0 and def.pts or "")
      f.pts:SetTextColor(unpack(done and GOLD or DIM))
      f.bar:SetShown(not done and not def.first)
      f.bar:Set(have / need)
      f.prog:SetPoint("BOTTOMLEFT", (done or def.first) and 57 or 279, 3)
      f.prog:SetWidth((done or def.first) and 300 or 112)
      f.prog:SetText(done and "Earned " .. date("%b %d, %Y", done) or record and "Claimed by " .. record.by
        or def.first and "Unclaimed" or Num(have) .. " / " .. Num(need))
    end
  end
  L.ShowScroll(#list, SHOWN, offset, 202, SHOWN * CARD_H - 4)
  if picked then DrawDetail(D.BY_ID[picked]) end
end

function L.ScrollAchievements(by) offset = offset + by end

function L.AchievementSummary()
  local n = 0
  for _ in pairs(L.Ach.DB().done) do n = n + 1 end
  return Num(L.Ach.Points()) .. " points   " .. n .. " of " .. #D.LIST .. " earned"
end

-- Jump to one achievement from elsewhere in the window.
function L.ShowAchievement(def)
  titles, cat, picked, offset = false, def.cat, def.id, 0
  for i, d in ipairs(Listed()) do if d.id == def.id then offset = math.max(0, i - 4) end end
  L.OpenPage("ach")
end
