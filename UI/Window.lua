-- The Ashen Banner (WoW: Forever): the window, its menu, and the plain lists.

local L = LeafVE
local K = L.Kit
local GOLD, EMBER, DIM, BONE = K.GOLD, K.EMBER, K.DIM, K.BONE
local I = "Interface\\Icons\\"

local win
local page, offset, selected = "home", 0, nil
local LIST_ROWS, LIST_H = 15, 35

-- Grouped: the guild today, who leads, your own pages, then working with others.
-- A page marked true starts a new group.
local PAGES = {
  { "home", "The Banner", "Champions, leaders and today's embers", I .. "INV_BannerPVP_02" },
  { "week", "Weekly", "Rise in your bracket. Claim the purse.", I .. "INV_Crown_01", true },
  { "life", "Lifetime", "The Banner's greatest contributors", I .. "INV_Misc_Book_09" },
  { "records", "Records", "Best damage and healing on every boss", I .. "INV_Sword_27" },
  { "me", "My Stats", "Your record within the Banner", I .. "INV_Misc_Note_01", true },
  { "ach", "Achievements", "Deeds done under the Banner", I .. "INV_Misc_Head_Dragon_01" },
  { "badges", "Badges", "Click an earned badge to pin it", I .. "INV_Jewelry_Talisman_07" },
  { "titles", "Titles", "Pick the name you carry", I .. "INV_Scroll_03" },
  { "orders", "Orders", "Ask the guild to make it", I .. "INV_Hammer_20", true },
  { "recruit", "Recruit", "Bring new faces under the Banner", I .. "INV_Misc_Horn_01" },
  { "roster", "Roster", "Members of the Ashened Banner", I .. "INV_Misc_GroupLooking" },
  { "shout", "Shoutouts", "Recognition between guildmates", I .. "INV_Letter_15" },
}

function L.ShowScroll(total, count, at, top, h)
  win.thumb:SetShown(total > count)
  win.track:SetShown(total > count)
  if total <= count then return end
  local size = math.max(24, h * count / total)
  win.track:SetHeight(h)
  win.track:SetPoint("TOPRIGHT", win, "TOPLEFT", 693, -top)
  win.thumb:SetHeight(size)
  win.thumb:SetPoint("TOPRIGHT", win, "TOPLEFT", 693, -top - (h - size) * at / (total - count))
end

-------------------------------------------------
-- Roster and shoutouts
-------------------------------------------------
local function RosterRows()
  local list, out = {}, {}
  for _, m in ipairs(L.roster.list) do table.insert(list, m) end
  table.sort(list, function(a, b)
    if a.online ~= b.online then return a.online end
    if a.level ~= b.level then return a.level > b.level end
    return a.name < b.name
  end)
  for _, m in ipairs(list) do
    local title = L.Ach.Summary(m.name)
    table.insert(out, { name = m.name, class = m.class, left = m.name, under = title or m.rank or "", mid = "Level " .. m.level,
      right = m.online and (m.zone or "") or "Offline", online = m.online, badges = true })
  end
  return out
end

local function ShoutRows()
  local list, out = {}, {}
  for _, s in pairs(L.EnsureDB().shouts) do table.insert(list, s) end
  table.sort(list, function(a, b) return a.at > b.at end)
  for _, s in ipairs(list) do
    local m = L.Member(s.to)
    table.insert(out, { name = m and m.name, class = m and m.class, left = s.to, under = "recognized by " .. s.from, mid = "",
      right = s.waiting and "Waiting" or date("%b %d", s.at), online = true, badges = m ~= nil })
  end
  return out
end

local function DrawList(rows)
  offset = math.max(0, math.min(offset, #rows - LIST_ROWS))
  for i, f in ipairs(win.rows) do
    local r = rows[i + offset]
    f:SetShown(r ~= nil)
    if r then
      f.data = r
      K.ClassIcon(f.icon, r.class)
      f.left:SetText(r.left)
      f.left:SetTextColor(K.ClassColor(r.class))
      f.under:SetText(r.under)
      f.mid:SetText(r.mid)
      f.right:SetText(r.right)
      f.right:SetTextColor(unpack(r.online and GOLD or DIM))
      f.pick:SetShown(r.name ~= nil and r.name == selected)
      f:SetAlpha(r.online and 1 or 0.6)
      local have = r.badges and L.Badges.Of(r.name) or {}
      for n, b in ipairs(f.badges) do
        b:SetShown(have[n] ~= nil)
        if have[n] then K.SetBadge(b, have[n].def, have[n].at) end
      end
    end
  end
  L.ShowScroll(#rows, LIST_ROWS, offset, 142, LIST_ROWS * LIST_H - 3)
end

-------------------------------------------------
-- Refresh
-------------------------------------------------
-- The menu closes up when Recruit isn't in it.
local laid
local function LayMenu(mine)
  if laid == mine then return end
  laid = mine
  local down = -262
  for i, p in ipairs(PAGES) do
    local here = mine or p[1] ~= "recruit"
    win.nav[i]:SetShown(here)
    if here then
      if p[5] then down = down - 6 end
      win.nav[i]:SetPoint("TOPLEFT", 38, down)
      down = down - (mine and 24.6 or 26.6)
    end
  end
end

function L.RefreshWindow()
  if not win or not win:IsShown() then return end
  local mine = L.Recruit.Mine()
  if page == "recruit" and not mine then page = "home" end
  LayMenu(mine)
  for i, p in ipairs(PAGES) do
    local on = p[1] == page
    local n = win.nav[i]
    n:Lit(on)
    n.mark:SetShown(on)
    -- Only the open page is in colour
    n.icon.tex:SetDesaturated(not on)
    n.icon.tex:SetVertexColor(1, on and 1 or 0.80, on and 1 or 0.58)
    n.icon.tex:SetAlpha(on and 1 or 0.75)
    n.label:SetTextColor(unpack(on and GOLD or DIM))
    if on then
      win.title:SetText(p[2])
      win.sub:SetText(p[3])
    end
  end
  win.home:SetShown(page == "home")
  win.board:SetShown(page == "week" or page == "life")
  win.wall:SetShown(page == "badges")
  win.records:SetShown(page == "records")
  win.stats:SetShown(page == "me")
  local deeds = page == "ach" or page == "titles"
  local orders, recruit = page == "orders", page == "recruit"
  win.orders:SetShown(orders)
  win.orderDetail:SetShown(orders)
  win.recruit:SetShown(recruit)
  win.recruitDetail:SetShown(recruit)
  win.ach:SetShown(deeds)
  win.achDetail:SetShown(deeds)
  win.dossier:SetShown(not deeds and not orders and not recruit)

  local rows = page == "roster" and RosterRows() or page == "shout" and ShoutRows() or {}
  DrawList(rows)
  win.empty:SetShown(#rows == 0 and (page == "roster" or page == "shout"))
  win.empty:SetText(page == "shout" and "No shoutouts yet. Pick a guildmate and be the first." or "Join the guild on this character to see its members.")
  if page == "home" then L.DrawHome()
  elseif page == "week" or page == "life" then L.DrawBoard(page, selected)
  elseif page == "badges" then L.DrawBadges()
  elseif page == "records" then L.DrawRecords()
  elseif orders then L.DrawOrders()
  elseif recruit then L.DrawRecruit()
  elseif page == "me" then L.DrawStats()
  elseif deeds then
    L.DrawAchievements(page == "titles")
    if page == "ach" then win.sub:SetText(L.AchievementSummary()) end
  end

  local wk = L.MyWeek()
  win.mine:SetText(K.Num(wk.L + wk.G + wk.S))
  win.reset:SetText("Week ends in " .. L.WeekLeft())
  local share, text, double = L.Pyre.Status()
  win.pyre:Set(share or 0)
  win.pyreText:SetText(text)
  win.blaze:Grow(share or L.Pyre.Before() and 1 or 0, not win.lit)
  win.lit = true
  win.mineLabel:SetText(double and "Your embers this week, now x2" or "Your embers this week")
  win.mineLabel:SetTextColor(unpack(double and GOLD or DIM))
  -- Pages about you always show your own Dossier beside them.
  if page == "me" or page == "badges" then L.DrawDossier(L.Me())
  elseif not deeds and not orders and not recruit then L.DrawDossier(selected or L.Me()) end
end

local fitted = {}
function L.OpenPage(name)
  if not fitted[name] then
    fitted[name] = true
    C_Timer.After(0.3, K.Refit)
  end
  page, offset = name, 0
  L.ResetBoard()
  L.RefreshWindow()
end

function L.SelectMember(name)
  selected = name
  L.RefreshWindow()
end

-------------------------------------------------
-- Build
-------------------------------------------------
local function BuildList()
  win.rows = {}
  for i = 1, LIST_ROWS do
    local f = CreateFrame("Button", nil, win)
    f:SetSize(426, LIST_H - 3)
    f:SetPoint("TOPLEFT", 259, -142 - (i - 1) * LIST_H)
    K.Row(f)
    f.pick = K.Tex(f, K.ART .. "fade", "BORDER", GOLD, 0.22)
    f.pick:SetAllPoints()
    local hover = K.Tex(f, K.ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.icon = K.Tex(f, nil, "ARTWORK")
    f.icon:SetSize(25, 25)
    f.icon:SetPoint("LEFT", 6, 0)
    f.left = K.Text(f, "GameFontNormal", BONE, "LEFT", 150)
    f.left:SetPoint("TOPLEFT", 38, -3)
    f.under = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 160)
    f.under:SetPoint("BOTTOMLEFT", 38, 3)
    f.mid = K.Text(f, "GameFontHighlightSmall", BONE, "LEFT", 54)
    f.mid:SetPoint("LEFT", 196, 0)
    f.badges = {}
    for n = 1, 3 do
      f.badges[n] = K.Icon(f, 19, true)
      f.badges[n]:SetPoint("LEFT", 252 + (n - 1) * 22, 0)
      K.BadgeTip(f.badges[n])
    end
    f.right = K.Text(f, "GameFontHighlight", GOLD, "RIGHT", 100)
    f.right:SetPoint("RIGHT", -8, 0)
    f:SetScript("OnClick", function() if f.data and f.data.name then L.SelectMember(f.data.name) end end)
    win.rows[i] = f
  end
end

function L.BuildWindow()
  if win then return end
  local ui = L.EnsureDB().ui or {}
  L.EnsureDB().ui = ui
  win = CreateFrame("Frame", "AshenBannerWindow", UIParent)
  win:SetSize(1200, 720)
  win:SetPoint(ui.point or "CENTER", UIParent, ui.point or "CENTER", ui.x or 0, ui.y or 0)
  -- Fit smaller screens until the player picks a size with Ctrl and the wheel.
  win:SetScale(ui.scale or math.min(1, (UIParent:GetHeight() or 900) / 830))
  win:SetFrameStrata("HIGH")
  win:SetToplevel(true)
  win:SetMovable(true)
  win:SetClampedToScreen(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", function()
    win:StopMovingOrSizing()
    local point, _, _, x, y = win:GetPoint()
    ui.point, ui.x, ui.y = point, x, y
  end)
  win:Hide()
  table.insert(UISpecialFrames, "AshenBannerWindow") -- Escape closes it
  local art = K.Tex(win, K.ART .. "window", "BACKGROUND")
  -- The great frame stands outside the page it surrounds.
  art:SetPoint("TOPLEFT", -48, 44)
  art:SetPoint("BOTTOMRIGHT", 48, -36)

  -- Sidebar: living fire, with the guild banner hanging in front of it
  win.blaze = K.Blaze(win, 214, 190, 30, -44)
  local cloth = K.Tex(win, K.ART .. "banner", "ARTWORK")
  cloth:SetSize(190, 186)
  cloth:SetPoint("TOPLEFT", 42, -40)
  local crest = K.Tex(win, K.ART .. "crest_glow", "OVERLAY", { 1, 0.38, 0.10 })
  crest:SetBlendMode("ADD")
  crest:SetSize(190, 186)
  crest:SetPoint("TOPLEFT", 42, -40)
  crest:SetAlpha(0)
  K.Pulse(crest, 0, 0.16, 3.2)
  local sparks = CreateFrame("Frame", nil, win)
  sparks:SetSize(200, 190)
  sparks:SetPoint("TOPLEFT", 38, -44)
  K.Embers(sparks, 14, 200, 170)
  -- Both crest banners can be raised.
  L.Raise.Button(win, 190, 180, 42, -42)
  L.Raise.Button(win, 88, 104, 556, 44)
  local name = K.Title(win, 18, "CENTER", 200)
  name:SetPoint("TOPLEFT", 37, -224)
  name:SetText("The Ashened Banner")
  -- The Pyre: how far the guild is toward this month's goal
  win.pyre = K.Bar(win, 180, 15)
  win.pyre:SetPoint("TOPLEFT", 48, -243)
  win.pyre:EnableMouse(true)
  local over = CreateFrame("Frame", nil, win.pyre)
  over:SetAllPoints()
  win.pyreText = K.Text(over, "GameFontHighlightSmall", BONE, "CENTER", 176)
  win.pyreText:SetPoint("CENTER", 0, 0)
  K.Tip(win.pyre, function(tip)
    tip:AddLine("The Pyre", 0.85, 0.64, 0.29)
    for _, line in ipairs(L.Pyre.Lines()) do tip:AddLine(line, 1, 1, 1, true) end
    tip:AddLine("Play with guildmates to feed it. More guildmates, more fuel. Raising the banner once a day helps.", 0.7, 0.64, 0.57, true)
  end)

  win.nav = {}
  for i, p in ipairs(PAGES) do
    local b = CreateFrame("Button", nil, win)
    b:SetSize(200, 23)
    K.Row(b)
    b.mark = K.Tex(b, K.WHITE, "ARTWORK", GOLD)
    b.mark:SetSize(3, 18)
    b.mark:SetPoint("LEFT")
    b.icon = K.Icon(b, 19)
    b.icon:SetPoint("LEFT", 12, 0)
    b.icon.tex:SetTexture(p[4])
    b.icon.edge:SetAlpha(0.55)
    b.label = K.Text(b, "GameFontNormalLarge", DIM)
    b.label:SetPoint("LEFT", 47, 0)
    b.label:SetText(p[2])
    local hover = K.Tex(b, K.ART .. "fade", "HIGHLIGHT", GOLD, 0.18)
    hover:SetAllPoints()
    b:SetScript("OnClick", function() L.OpenPage(p[1]) end)
    win.nav[i] = b
  end
  local warm = K.Glow(win, 230, 120, 0.32)
  warm:SetPoint("TOPLEFT", 23, -562)
  local foot = K.Plate(win, "panel")
  foot:SetSize(206, 84)
  foot:SetPoint("TOPLEFT", 35, -575)
  win.mine = K.Title(win, 32, "CENTER", 200)
  win.mine:SetPoint("TOPLEFT", 38, -598)
  win.mineLabel = K.Text(win, "GameFontHighlightSmall", DIM, "CENTER", 200)
  win.mineLabel:SetPoint("TOPLEFT", 38, -582)
  win.reset = K.Text(win, "GameFontHighlightSmall", DIM, "CENTER", 200)
  win.reset:SetPoint("TOPLEFT", 38, -638)

  -- Heading, on the hanging banner
  win.title = K.Title(win, 23, "CENTER", 300)
  win.title:SetPoint("TOP", win, "TOPLEFT", 476, -76)
  win.sub = K.Text(win, "GameFontHighlight", { 0.78, 0.68, 0.54 }, "CENTER", 320)
  win.sub:SetPoint("TOP", win, "TOPLEFT", 476, -101)

  win.track = K.Tex(win, K.WHITE, "ARTWORK", { 0, 0, 0 }, 0.6)
  win.track:SetWidth(5)
  win.thumb = K.Tex(win, K.WHITE, "OVERLAY", EMBER, 0.9)
  win.thumb:SetWidth(5)
  win.empty = K.Text(win, "GameFontHighlight", DIM, "CENTER", 420)
  win.empty:SetPoint("TOPLEFT", 266, -380)

  BuildList()
  win.home = L.BuildHome(win)
  win.board = L.BuildBoard(win)
  win.wall = L.BuildBadges(win)
  win.records = L.BuildRecords(win)
  win.orders, win.orderDetail = L.BuildOrders(win)
  win.recruit, win.recruitDetail = L.BuildRecruit(win)
  win.stats = L.BuildStats(win)
  win.dossier = L.BuildDossier(win)
  win.ach, win.achDetail = L.BuildAchievements(win)

  -- Embers drift over everything but never block a click
  local air = CreateFrame("Frame", nil, win)
  air:SetAllPoints()
  air:SetFrameLevel(win:GetFrameLevel() + 20)
  air:EnableMouse(false)
  K.Embers(air, 22, 1200, 720)

  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 6, 2)
  close:SetFrameLevel(win:GetFrameLevel() + 30)

  win:EnableMouseWheel(true)
  win:SetScript("OnMouseWheel", function(_, delta)
    if IsControlKeyDown() then
      ui.scale = math.max(0.6, math.min(1.4, (ui.scale or 1) + delta * 0.05))
      win:SetScale(ui.scale)
      return
    end
    offset = offset - delta * 3
    if page == "ach" or page == "titles" then L.ScrollAchievements(-delta)
    elseif page == "me" then L.ScrollStats(-delta * 2)
    elseif page == "records" then L.ScrollRecords(-delta * 2)
    elseif page == "orders" then L.ScrollOrders(-delta * 2)
    elseif page == "recruit" then L.ScrollRecruit(-delta * 2)
    else L.ScrollBoard(-delta * 2) end
    L.RefreshWindow()
  end)
  win:SetScript("OnShow", function()
    L.RefreshWindow()
    C_Timer.After(0.3, K.Refit)
    C_Timer.After(1.5, K.Refit)
  end)
end

function L.ToggleWindow()
  if win then win:SetShown(not win:IsShown()) end
end

for _, event in ipairs({ "BOARD", "POINTS", "ROSTER", "RESULT", "BOOK", "BADGE", "PYRE", "RECORDS", "ORDERS", "CRAFTS", "RECRUIT" }) do L.On(event, L.RefreshWindow) end
function L.FlareBlaze() if win then win.blaze:Flare() end end
L.On("PYRE", function(fed) if fed and win then win.blaze:Flare() end end)
