-- The Ashen Banner (WoW: Forever): Banner page, leaderboards, badges, stats.
-- Every page is 434 wide and hangs below the heading banner.

local L = LeafVE
local K = L.Kit
local ART, WHITE = K.ART, K.WHITE
local GOLD, EMBER, DIM, BONE, STEEL = K.GOLD, K.EMBER, K.DIM, K.BONE, K.STEEL
local W = 434

local function Page(win)
  local p = CreateFrame("Frame", nil, win)
  p:SetSize(W, 532)
  p:SetPoint("TOPLEFT", 259, -138)
  return p
end

local function Until(seconds)
  local d, h = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600)
  if d > 0 then return d .. "d " .. h .. "h" end
  return h .. "h " .. math.floor(seconds % 3600 / 60) .. "m"
end
function L.WeekLeft()
  local now = LeafVE_Clock.Now()
  return Until(LeafVE_Clock.WeekStart(now) + 7 * 86400 - now)
end

-------------------------------------------------
-- The Banner
-------------------------------------------------
local home

function L.BuildHome(win)
  home = Page(win)
  -- The star of this page: last week's champions, one pennant for each bracket
  local light = K.Glow(home, 560, 240, 0.30)
  light:SetPoint("TOP", 0, 26)
  K.Panel(home, 0, -24, W, 184)
  K.Heading(home, "Last Week's Champions", 0, 0, W, true)
  home.pending = K.Text(home, "GameFontHighlight", DIM, "CENTER", W)
  home.pending:SetPoint("TOPLEFT", 0, -184)
  home.cards = {}
  for i = 1, 5 do
    local c = CreateFrame("Button", nil, home)
    c:SetSize(83, 174)
    c:SetPoint("TOPLEFT", 9 + (i - 1) * 83.3, -34)
    c.cloth = K.Tex(c, ART .. "pennant", "BORDER")
    c.cloth:SetSize(82, 126)
    c.cloth:SetPoint("TOP", 0, 0)
    local hover = K.Tex(c, ART .. "pennant", "HIGHLIGHT", nil)
    hover:SetBlendMode("ADD")
    hover:SetAlpha(0.35)
    hover:SetSize(82, 126)
    hover:SetPoint("TOP", 0, 0)
    c.level = K.Text(c, "GameFontHighlightSmall", { 0.92, 0.80, 0.62 }, "CENTER", 78)
    c.level:SetPoint("TOP", 0, -20)
    c.class = K.Tex(c, nil, "ARTWORK")
    c.class:SetSize(25, 25)
    c.class:SetPoint("TOP", 0, -43)
    c.total = K.Title(c, 17, "CENTER", 78)
    c.total:SetPoint("TOP", 0, -75)
    c.name = K.Text(c, "GameFontNormal", BONE, "CENTER", 81)
    c.name:SetPoint("TOP", 0, -130)
    c.name:SetWordWrap(true)
    c.name:SetMaxLines(2)
    c:SetScript("OnClick", function() if c.who then L.SelectMember(c.who) end end)
    home.cards[i] = c
  end

  K.Heading(home, "Bracket Leaders", 0, -216, 202)
  home.leads = {}
  for i = 1, 5 do
    local r = CreateFrame("Button", nil, home)
    r:SetSize(202, 24)
    r:SetPoint("TOPLEFT", 0, -243 - (i - 1) * 25)
    K.Row(r)
    local hover = K.Tex(r, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    r.level = K.Text(r, "GameFontHighlightSmall", DIM, "LEFT", 36)
    r.level:SetPoint("LEFT", 4, 0)
    r.name = K.Text(r, "GameFontHighlight", BONE, "LEFT", 106)
    r.name:SetPoint("LEFT", 42, 0)
    r.total = K.Text(r, "GameFontNormal", GOLD, "RIGHT", 50)
    r.total:SetPoint("RIGHT", -4, 0)
    r:SetScript("OnClick", function() if r.who then L.SelectMember(r.who) end end)
    home.leads[i] = r
  end

  K.Heading(home, "Today's Embers", 232, -216, 202)
  home.goals = {}
  for i = 1, 4 do
    local g = CreateFrame("Frame", nil, home)
    g:SetSize(202, 30)
    K.Row(g)
    g:SetPoint("TOPLEFT", 232, -243 - (i - 1) * 31)
    g.label = K.Text(g, "GameFontHighlightSmall", BONE, "LEFT", 116)
    g.label:SetPoint("TOPLEFT", 8, -4)
    g.value = K.Text(g, "GameFontHighlightSmall", GOLD, "RIGHT", 84)
    g.value:SetPoint("TOPRIGHT", -8, -4)
    g.bar = K.Bar(g, 186, 6)
    g.bar:SetPoint("BOTTOMLEFT", 8, 5)
    home.goals[i] = g
  end

  K.Heading(home, "Latest Beneath the Banner", 0, -382, W)
  home.quiet = K.Text(home, "GameFontHighlight", DIM, "CENTER", W)
  home.quiet:SetPoint("TOPLEFT", 0, -430)
  home.quiet:SetText("Badges, achievements and shoutouts will appear here.")
  home.feed = {}
  for i = 1, 3 do
    local r = CreateFrame("Frame", nil, home)
    r:SetSize(W, 26)
    r:SetPoint("TOPLEFT", 0, -409 - (i - 1) * 27)
    K.Row(r)
    r.icon = K.Icon(r, 20)
    r.icon:SetPoint("LEFT", 4, 0)
    r.text = K.Text(r, "GameFontHighlight", BONE, "LEFT", 320)
    r.text:SetPoint("LEFT", 32, 0)
    r.when = K.Text(r, "GameFontHighlightSmall", DIM, "RIGHT", 70)
    r.when:SetPoint("RIGHT", -4, 0)
    home.feed[i] = r
  end
  home.word = K.Text(home, "GameFontHighlightSmall", { 0.78, 0.68, 0.54 }, "CENTER", 420)
  home.word:SetPoint("TOPLEFT", 7, -501)
  home.word:SetWordWrap(true)
  return home
end

function L.DrawHome()
  local result = L.WeekSync:GetSealed(PreviousWeekKey())
  local entries = result and result.entries or {}
  home.pending:SetText(not result and L.WeekSync:PendingText(PreviousWeekKey()) or #entries == 0 and "No champions last week." or "")
  local won = {}
  for _, e in ipairs(entries) do won[e.bracket] = e end
  for i, c in ipairs(home.cards) do
    local bracket = LEAFVE_WEEKLY_LEVEL_BRACKETS[i]
    local e = won[bracket]
    c.who = e and e.name
    c.cloth:SetTexture(ART .. (e and "pennant" or "pennant_empty"))
    c.class:SetShown(false)
    c.level:SetText("Level " .. bracket)
    c.level:SetTextColor(unpack(e and { 0.92, 0.80, 0.62 } or DIM))
    if not e then
      c.total:SetText("")
      c.name:SetText("Unclaimed")
      c.name:SetTextColor(0.55, 0.50, 0.45)
    end
    if e then
      local m = L.Member(e.name)
      c.name:SetText(e.name)
      c.name:SetTextColor(K.ClassColor(m and m.class))
      c.total:SetText(K.Num(e.total))
      if m then K.ClassIcon(c.class, m.class) end
    end
  end

  local lead = {}
  for _, r in ipairs(L.Live.Rows("week")) do
    local b = L.Bracket(r.level)
    if b and not lead[b] then lead[b] = r end
  end
  for i, b in ipairs(LEAFVE_WEEKLY_LEVEL_BRACKETS) do
    local row, r = home.leads[i], lead[b]
    row.level:SetText(b)
    row.who = r and r.name
    row.name:SetText(r and r.name or "Unclaimed")
    if r then row.name:SetTextColor(K.ClassColor(r.class)) else row.name:SetTextColor(unpack(DIM)) end
    row.total:SetText(r and K.Num(r.total) or "")
  end

  local P = L.Points
  local d = P.Today()
  local used, limit = L.Live.ShoutsToday()
  local goals = {
    { "Daily login", d.login and "Done" or "Not yet", d.login and 1 or 0 },
    { "Grouped up", L.Amount(d.group) .. " / " .. P.GROUP_CAP, d.group / P.GROUP_CAP },
    { "Raid bosses", L.Amount(d.raid) .. " / " .. P.RAID_CAP, d.raid / P.RAID_CAP },
    { "Shoutouts", limit == 0 and used .. " given" or used .. " / " .. limit, limit == 0 and 1 or used / limit },
  }
  for i, g in ipairs(goals) do
    home.goals[i].label:SetText(g[1])
    home.goals[i].value:SetText(g[2])
    home.goals[i].bar:Set(g[3])
  end

  local feed = L.Extras.DB().feed
  home.quiet:SetShown(#feed == 0)
  for i, r in ipairs(home.feed) do
    local e = feed[i]
    r:SetShown(e ~= nil)
    if e then
      r.icon.tex:SetTexture(e.icon)
      r.text:SetText(e.text)
      r.when:SetText(date("%b %d", e.at))
    end
  end
  home.word:SetText("\"" .. L.Extras.Word() .. "\"")
end

-------------------------------------------------
-- Leaderboards
-------------------------------------------------
local board
local BOARD_ROWS, ROW_H = 8, 37
local bracket, offset = "All", 0

local function Movement(tex, label, moved)
  tex:SetShown(moved ~= nil and moved ~= 0)
  label:SetText(moved and moved ~= 0 and math.abs(moved) or "")
  if not moved or moved == 0 then return end
  local up = moved > 0
  tex:SetTexCoord(0, 1, up and 0 or 1, up and 1 or 0)
  tex:SetVertexColor(unpack(up and { 0.35, 0.82, 0.30 } or { 0.85, 0.28, 0.20 }))
  label:SetTextColor(unpack(up and { 0.35, 0.82, 0.30 } or { 0.85, 0.28, 0.20 }))
end

local function RowTip(f)
  K.Tip(f, function(tip)
    local r = f.data
    if not r then return end
    tip:AddLine(r.name, K.ClassColor(r.class))
    tip:AddDoubleLine("Login", K.Num(r.L), 0.8, 0.75, 0.7, unpack(GOLD))
    tip:AddDoubleLine("Guild activity", K.Num(r.G), 0.8, 0.75, 0.7, unpack(EMBER))
    tip:AddDoubleLine("Shoutouts", K.Num(r.S), 0.8, 0.75, 0.7, unpack(STEEL))
    tip:AddDoubleLine("Total", K.Num(r.total), 1, 1, 1, 1, 1, 1)
    tip:AddLine("Click to open their Dossier", 0.4, 0.8, 0.4)
  end)
  f:SetScript("OnClick", function() if f.data then L.SelectMember(f.data.name) end end)
end

local function MiniBadges(parent, n, size, point, x, y)
  local out = {}
  for i = 1, n do
    local b = K.Icon(parent, size, true)
    b:SetPoint(point, x + (i - 1) * (size + 3), y)
    K.BadgeTip(b)
    out[i] = b
  end
  return out
end

local function DrawMini(list, name)
  local have = L.Badges.Of(name)
  for i, b in ipairs(list) do
    b:SetShown(have[i] ~= nil)
    if have[i] then K.SetBadge(b, have[i].def, have[i].at) end
  end
end

function L.BuildBoard(win)
  board = Page(win)
  board.chips = {}
  for i, key in ipairs({ "All", unpack(LEAFVE_WEEKLY_LEVEL_BRACKETS) }) do
    local b = CreateFrame("Button", nil, board)
    b:SetSize(70, 25)
    b:SetPoint("TOPLEFT", (i - 1) * 73, 0)
    b.key = key
    K.TabPlate(b)
    local hover = K.Tex(b, ART .. "glow", "HIGHLIGHT", GOLD, 0.25)
    hover:SetAllPoints()
    b.label = K.Text(b, "GameFontHighlight", DIM, "CENTER")
    b.label:SetPoint("CENTER")
    b.label:SetText(key)
    b:SetScript("OnClick", function()
      bracket, offset = key, 0
      L.RefreshWindow()
    end)
    board.chips[i] = b
  end
  board.note = K.Text(board, "GameFontHighlight", { 0.78, 0.68, 0.54 }, "CENTER", W)
  board.note:SetPoint("TOPLEFT", 0, -5)
  board.note:SetText("Every ember ever earned beneath the Banner")
  board.noteBack = K.Plate(board, "tab")
  board.noteBack:SetSize(W, 25)
  board.noteBack:SetPoint("TOPLEFT", 0, 0)

  -- The star of this page: first place, in the light. The next two stand beside it.
  K.Panel(board, 0, -29, 434, 168)
  board.podium = {}
  local spots = { { 132, 170, -24, 174, 76 }, { 0, 132, -56, 142, 46 }, { 302, 132, -56, 142, 46 } }
  for place, s in ipairs(spots) do
    local first = place == 1
    local c = CreateFrame("Button", nil, board)
    c:SetSize(s[2], s[4])
    c:SetPoint("TOPLEFT", s[1], s[3])
    if first then
      local light = K.Glow(c, 330, 250, 0.55)
      light:SetPoint("TOP", 0, 50)
    end
    c.mine = K.Tex(c, ART .. "glow", "BORDER", EMBER, 0.35)
    c.mine:SetAllPoints()
    local hover = K.Tex(c, ART .. "glow", "HIGHLIGHT", GOLD, 0.16)
    hover:SetAllPoints()
    local big = s[5]
    if first then
      c.flame = K.Flame(c, big + 34, 1)
      c.flame:SetPoint("TOP", 0, 18)
    end
    local shield = K.Tex(c, ART .. "rank_" .. place, "OVERLAY")
    shield:SetSize(big, big)
    shield:SetPoint("TOP", 0, 0)
    c.shield = shield
    c.level = K.Text(c, "GameFontHighlightSmall", DIM, "CENTER", s[2])
    c.level:SetPoint("TOP", 0, -big - (first and 47 or 35))
    c.name = K.Title(c, first and 19 or 14, "CENTER", s[2])
    c.name:SetPoint("TOP", 0, -big - (first and 0 or 2))
    c.total = K.Title(c, first and 26 or 16, "CENTER", s[2])
    c.total:SetPoint("TOP", 0, -big - (first and 21 or 17))
    c.bar = K.Bar(c, first and 146 or 104, first and 8 or 6, 3)
    c.bar:SetPoint("BOTTOM", 0, first and 27 or 28)
    c.badges = MiniBadges(c, 4, 21, "BOTTOMLEFT", s[2] / 2 - 46, 2)
    RowTip(c)
    board.podium[place] = c
  end

  board.rows = {}
  for i = 1, BOARD_ROWS do
    local f = CreateFrame("Button", nil, board)
    f:SetSize(426, ROW_H - 3)
    f:SetPoint("TOPLEFT", 0, -200 - (i - 1) * ROW_H)
    K.Row(f)
    f.pick = K.Tex(f, ART .. "fade", "BORDER", GOLD, 0.20)
    f.pick:SetAllPoints()
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.shield = K.Tex(f, nil, "ARTWORK")
    f.shield:SetSize(34, 34)
    f.shield:SetPoint("LEFT", 0, 0)
    f.num = K.Text(f, "GameFontNormal", BONE, "CENTER", 34)
    f.num:SetPoint("LEFT", 0, 0)
    f.arrow = K.Tex(f, ART .. "arrow", "ARTWORK")
    f.arrow:SetSize(9, 9)
    f.arrow:SetPoint("LEFT", 36, 6)
    f.moved = K.Text(f, "GameFontHighlightSmall", DIM, "CENTER", 20)
    f.moved:SetPoint("LEFT", 31, -8)
    f.icon = K.Tex(f, nil, "ARTWORK")
    f.icon:SetSize(24, 24)
    f.icon:SetPoint("LEFT", 52, 0)
    f.name = K.Text(f, "GameFontNormal", BONE, "LEFT", 132)
    f.name:SetPoint("TOPLEFT", 82, -3)
    f.level = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 60)
    f.level:SetPoint("TOPLEFT", 218, -5)
    f.bar = K.Bar(f, 196, 9, 3)
    f.bar:SetPoint("BOTTOMLEFT", 82, 5)
    f.badges = MiniBadges(f, 3, 20, "LEFT", 288, 0)
    f.total = K.Text(f, "GameFontNormalLarge", GOLD, "RIGHT", 66)
    f.total:SetPoint("RIGHT", -8, 0)
    RowTip(f)
    board.rows[i] = f
  end

  -- Where you stand, always in view
  local foot = CreateFrame("Button", nil, board)
  foot:SetSize(426, 32)
  foot:SetPoint("TOPLEFT", 0, -499)
  K.Row(foot):Lit(true)
  foot.place = K.Text(foot, "GameFontNormalLarge", GOLD, "LEFT", 60)
  foot.place:SetPoint("LEFT", 12, 0)
  foot.text = K.Text(foot, "GameFontHighlight", BONE, "LEFT", 270)
  foot.text:SetPoint("LEFT", 62, 0)
  foot.right = K.Text(foot, "GameFontHighlightSmall", DIM, "RIGHT", 110)
  foot.right:SetPoint("RIGHT", -10, 0)
  board.foot = foot

  board.empty = K.Text(board, "GameFontHighlight", DIM, "CENTER", W)
  board.empty:SetPoint("TOPLEFT", 0, -270)
  board.empty:SetText("No one has earned embers here yet. Be the first.")

  return board
end

function L.DrawBoard(mode, selected)
  local weekly = mode == "week"
  local list = {}
  for _, r in ipairs(L.Live.Rows(mode)) do
    if not weekly or (bracket == "All" or L.Bracket(r.level) == bracket) then table.insert(list, r) end
  end
  for _, c in ipairs(board.chips) do
    c:SetShown(weekly)
    c.label:SetTextColor(unpack(c.key == bracket and GOLD or DIM))
    c:Lit(c.key == bracket)
  end
  board.note:SetShown(not weekly)
  board.noteBack:SetShown(not weekly)
  local top = list[1] and list[1].total or 1
  local compare = not weekly or bracket == "All"

  for place, c in ipairs(board.podium) do
    local r = list[place]
    c:SetShown(#list > 0)
    c.data = r
    c.shield:SetDesaturated(r == nil)
    c.shield:SetAlpha(r and 1 or 0.45)
    c.bar:SetShown(r ~= nil)
    if not r then
      c.name:SetText("Unclaimed")
      c.name:SetTextColor(0.55, 0.50, 0.45)
      c.total:SetText("")
      c.level:SetText("")
      c.mine:SetShown(false)
      for _, b in ipairs(c.badges) do b:SetShown(false) end
    end
    if r then
      c.level:SetText("Level " .. (r.level or "?"))
      c.name:SetText(r.name)
      c.name:SetTextColor(K.ClassColor(r.class))
      c.total:SetText(K.Num(r.total))
      c.bar:Set(r.L / r.total, r.G / r.total, r.S / r.total)
      c.mine:SetShown(r.me)
      DrawMini(c.badges, r.name)
    end
  end

  local rest = math.max(0, #list - 3)
  offset = math.max(0, math.min(offset, rest - BOARD_ROWS))
  for i, f in ipairs(board.rows) do
    local place = i + 3 + offset
    local r = list[place]
    f:SetShown(#list > 0)
    f.data = r
    if not r then
      -- A place still waiting for someone
      f.shield:SetShown(place <= 5)
      if place <= 5 then f.shield:SetTexture(ART .. "rank_" .. place) end
      f.num:SetText(place)
      Movement(f.arrow, f.moved, nil)
      f.icon:SetShown(false)
      f.name:SetText("Unclaimed")
      f.name:SetTextColor(0.55, 0.50, 0.45)
      f.level:SetText("")
      f.bar:Set(0, 0, 0)
      f.total:SetText("")
      f:Lit(false)
      f.pick:SetShown(false)
      f:SetAlpha(0.55)
      for _, b in ipairs(f.badges) do b:SetShown(false) end
    end
    if r then
      f.shield:SetShown(place <= 5)
      if place <= 5 then f.shield:SetTexture(ART .. "rank_" .. place) end
      f.num:SetText(place)
      Movement(f.arrow, f.moved, compare and L.Extras.Moved(mode, r.name, place) or nil)
      K.ClassIcon(f.icon, r.class)
      f.name:SetText(r.name)
      f.name:SetTextColor(K.ClassColor(r.class))
      f.level:SetText("Level " .. (r.level or "?"))
      f.bar:Set(r.L / top, r.G / top, r.S / top)
      f.total:SetText(K.Num(r.total))
      f:Lit(r.me)
      f.pick:SetShown(r.name == selected and not r.me)
      f:SetAlpha(r.online and 1 or 0.78)
      DrawMini(f.badges, r.name)
    end
  end
  L.ShowScroll(rest, BOARD_ROWS, offset, 338, BOARD_ROWS * ROW_H - 3)

  local place
  for i, r in ipairs(list) do if r.me then place = i end end
  board.foot.place:SetText(place and "#" .. place or "")
  local text
  if not place then
    text = weekly and bracket ~= "All" and "You're not in this level bracket." or "Earn your first embers to take a place."
  elseif place == 1 then
    text = list[2] and "You lead by " .. K.Num(list[1].total - list[2].total) .. ". Hold the line." or "You stand alone at the top."
  else
    text = K.Num(math.max(0.5, list[place - 1].total - list[place].total)) .. " more to catch " .. list[place - 1].name
  end
  board.foot.text:SetPoint("LEFT", place and 62 or 12, 0)
  board.foot.text:SetText(text)
  board.foot.right:SetText(weekly and "Ends in " .. L.WeekLeft() or K.Num(#list) .. " members")
  board.foot:SetShown(#list > 0)
  board.empty:SetShown(#list == 0)
end

function L.ScrollBoard(by) offset = offset + by end
function L.ResetBoard() offset = 0 end

-------------------------------------------------
-- Badges
-------------------------------------------------
local wall

function L.BuildBadges(win)
  wall = Page(win)
  wall.count = {}
  for i, q in ipairs(L.Badges.QUALITY) do
    local dot = K.Tex(wall, WHITE, "ARTWORK", { q[2], q[3], q[4] })
    dot:SetSize(9, 9)
    local x = ({ 2, 88, 186, 260, 334 })[i]
    dot:SetPoint("TOPLEFT", x, -4)
    local t = K.Text(wall, "GameFontHighlightSmall", BONE, "LEFT", 86)
    t:SetPoint("TOPLEFT", x + 13, -3)
    wall.count[i] = t
  end
  wall.tracks = {}
  local y = -20
  for i, track in ipairs(L.Badges.TRACKS) do
    local row = CreateFrame("Frame", nil, wall)
    row:SetSize(W, 70)
    row:SetPoint("TOPLEFT", 0, y)
    y = y - 73
    K.Row(row)
    row.name = K.Text(row, "GameFontNormal", GOLD, "LEFT", 112)
    row.name:SetPoint("TOPLEFT", 4, -5)
    row.name:SetText(track.name)
    row.bar = K.Bar(row, 172, 8)
    row.bar:SetPoint("TOPLEFT", 126, -8)
    row.next = K.Text(row, "GameFontHighlightSmall", DIM, "RIGHT", 122)
    row.next:SetPoint("TOPRIGHT", -4, -6)
    row.icons = {}
    for n, def in ipairs(track.badges) do
      local b = K.Icon(row, 41, true)
      b:SetPoint("TOPLEFT", 4 + (n - 1) * 48, -24)
      b.pin = K.Tex(b, ART .. "spark", "OVERLAY", GOLD)
      b.pin:SetSize(20, 20)
      b.pin:SetPoint("TOPRIGHT", 7, 7)
      K.BadgeTip(b, true)
      b:SetScript("OnClick", function() L.Badges.TogglePin(def.num) end)
      row.icons[n] = b
    end
    wall.tracks[i] = row
  end
  return wall
end

function L.DrawBadges()
  local b = L.Badges.DB()
  local got, all, pinned = {}, {}, {}
  for _, n in ipairs(b.pins) do pinned[n] = true end
  for _, def in ipairs(L.Badges.LIST) do
    all[def.quality] = (all[def.quality] or 0) + 1
    if b.done[def.num] then got[def.quality] = (got[def.quality] or 0) + 1 end
  end
  for i, q in ipairs(L.Badges.QUALITY) do
    wall.count[i]:SetText(q[1] .. " " .. (got[i] or 0) .. "/" .. (all[i] or 0))
  end
  for i, track in ipairs(L.Badges.TRACKS) do
    local row = wall.tracks[i]
    local have, goal, last = L.Badges.Count(track.key), nil, 0
    for n, def in ipairs(track.badges) do
      K.SetBadge(row.icons[n], def, b.done[def.num])
      row.icons[n].pin:SetShown(pinned[def.num] or false)
      if not goal and not def.count and have < def.goal then goal = def.goal end
    end
    row.bar:Set(goal and have / goal or 1)
    row.next:SetText(goal and K.Num(math.floor(have)) .. " / " .. K.Num(goal) or "Complete")
  end
end

-------------------------------------------------
-- My Stats
-------------------------------------------------
local stats
local HISTORY = 7

function L.BuildStats(win)
  stats = Page(win)
  -- The star of this page: your week
  local light = K.Glow(stats, 420, 220, 0.5)
  light:SetPoint("TOP", 0, 40)
  stats.rows = {}
  for i, s in ipairs({ { "Today", 18, 92 }, { "This Week", 122, 190 }, { "All-Time", 324, 92 } }) do
    local star = i == 2
    local f = CreateFrame("Frame", nil, stats)
    f:SetSize(s[3], 90)
    f:SetPoint("TOPLEFT", s[2], star and 0 or -14)
    local label = K.Text(f, star and "GameFontNormal" or "GameFontHighlightSmall", DIM, "CENTER", s[3])
    label:SetPoint("TOP", 0, 0)
    label:SetText(s[1])
    local r = {}
    r.total = K.Title(f, star and 38 or 22, "CENTER", s[3] + 20)
    r.total:SetPoint("TOP", 0, star and -18 or -15)
    r.bar = K.Bar(f, s[3], star and 9 or 6, 3)
    r.bar:SetPoint("TOP", 0, star and -62 or -44)
    stats.rows[i] = r
  end
  stats.parts = {}
  for i, label in ipairs({ "Login", "Guild", "Shoutouts" }) do
    local t = K.Text(stats, "GameFontHighlightSmall", ({ GOLD, { 1, 0.56, 0.30 }, { 0.58, 0.76, 0.94 } })[i], "CENTER", 130)
    t:SetPoint("TOPLEFT", 22 + (i - 1) * 130, -82)
    t.word = label
    stats.parts[i] = t
  end
  K.Panel(stats, 0, 6, W, 112)

  stats.tiles = {}
  for i = 1, 8 do
    local t = CreateFrame("Frame", nil, stats)
    t:SetSize(104, 52)
    K.Row(t)
    t:SetPoint("TOPLEFT", ((i - 1) % 4) * 110, -116 - math.floor((i - 1) / 4) * 58)
    t.value = K.Title(t, 20, "CENTER", 104)
    t.value:SetPoint("TOP", 0, -6)
    t.label = K.Text(t, "GameFontHighlightSmall", DIM, "CENTER", 106)
    t.label:SetPoint("BOTTOM", 0, 7)
    stats.tiles[i] = t
  end

  K.Heading(stats, "Embers Earned", 0, -244, W)
  stats.lines = {}
  for i = 1, HISTORY do
    local r = CreateFrame("Frame", nil, stats)
    r:SetSize(426, 32)
    r:SetPoint("TOPLEFT", 0, -276 - (i - 1) * 35)
    K.Row(r)
    r.mark = K.Tex(r, WHITE, "ARTWORK")
    r.mark:SetPoint("LEFT", 2, 0)
    r.mark:SetSize(3, 14)
    r.why = K.Text(r, "GameFontHighlight", BONE, "LEFT", 290)
    r.why:SetPoint("LEFT", 12, 0)
    r.when = K.Text(r, "GameFontHighlightSmall", DIM, "RIGHT", 50)
    r.when:SetPoint("RIGHT", -62, 0)
    r.amount = K.Text(r, "GameFontNormal", GOLD, "RIGHT", 56)
    r.amount:SetPoint("RIGHT", -8, 0)
    stats.lines[i] = r
  end
  return stats
end

local statsAt = 0
function L.ScrollStats(by) statsAt = statsAt + by end

function L.DrawStats()
  local db = L.EnsureDB()
  local sums = { db.days[L.DayKey()] or {}, L.MyWeek(), db.life }
  for i, r in ipairs(stats.rows) do
    local s = sums[i]
    local a, b, c = s.L or 0, s.G or 0, s.S or 0
    local total = a + b + c
    r.total:SetText(K.Num(total))
    if i == 2 then
      for n, v in ipairs({ a, b, c }) do stats.parts[n]:SetText(stats.parts[n].word .. "  " .. K.Num(v)) end
    end
    local by = math.max(1, total)
    r.bar:Set(a / by, b / by, c / by)
  end
  local t, bosses = db.tally, 0
  for _, b in pairs(t.bosses or {}) do bosses = bosses + b.n end
  local streak = L.Badges.DB().streak
  local vals = {
    { bosses, "Bosses slain" }, { t.guildHours or 0, "Guild hours" }, { t.guildHonorKills or 0, "Guild honor kills" }, { streak.now or 0, "Login streak" },
    { L.Ach.DB().count.clears or 0, "Guild clears" }, { t.kills or 0, "Enemies slain" }, { L.Badges.DB().praise or 0, "Shoutouts" }, { t.deaths or 0, "Deaths" },
  }
  for i, v in ipairs(vals) do
    stats.tiles[i].value:SetText(K.Num(v[1]))
    stats.tiles[i].label:SetText(v[2])
  end
  local h = db.history
  statsAt = math.max(0, math.min(statsAt, #h - HISTORY))
  local kinds = { L = GOLD, G = EMBER, S = STEEL }
  for i, r in ipairs(stats.lines) do
    local e = h[i + statsAt]
    r:SetShown(e ~= nil)
    if e then
      r.why:SetText(e.why)
      r.when:SetText(date("%b %d", e.at))
      r.amount:SetText("+" .. K.Num(e.amount))
      r.mark:SetVertexColor(unpack(kinds[e.kind] or GOLD))
    end
  end
  L.ShowScroll(#h, HISTORY, statsAt, 414, HISTORY * 35 - 2)
end
