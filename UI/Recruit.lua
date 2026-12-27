-- The Ashen Banner (WoW: Forever): the Recruit page, the invite box and the
-- whisper box.

local L = LeafVE
local K, X = L.Kit, L.Recruit
local ART = K.ART
local GOLD, EMBER, DIM, BONE = K.GOLD, K.EMBER, K.DIM, K.BONE
local GREEN, GREY = { 0.45, 0.85, 0.40 }, { 0.42, 0.38, 0.34 }
local page, detail
local mode, picked, offset = "ad", nil, 0
local ROWS, ROW_H = 8, 42

local function Clock(s)
  s = math.ceil(s)
  return s >= 60 and math.floor(s / 60) .. ":" .. string.format("%02d", s % 60) or s .. "s"
end

-- A plate to write several lines in.
local function Area(parent, w, h, max)
  local back = CreateFrame("Frame", nil, parent)
  back:SetSize(w, h)
  local plate = K.Plate(back, "panel")
  plate:SetAllPoints()
  back:EnableMouse(true)
  local e = CreateFrame("EditBox", nil, back)
  e:SetPoint("TOPLEFT", 14, -12)
  e:SetSize(w - 28, h - 24)
  e:SetMultiLine(true)
  e:SetAutoFocus(false)
  e:SetMaxLetters(max)
  K.Face(e, "GameFontHighlight")
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  back:SetScript("OnMouseDown", function() e:SetFocus() end)
  e.back = back
  return e
end

local function Label(parent, text, x, y, w)
  local t = K.Text(parent, "GameFontHighlightSmall", DIM, "LEFT", w or 200)
  t:SetPoint("TOPLEFT", x, y)
  t:SetText(text)
  return t
end

-------------------------------------------------
-- Build
-------------------------------------------------
function L.BuildRecruit(win)
  page = CreateFrame("Frame", nil, win)
  page:SetSize(434, 532)
  page:SetPoint("TOPLEFT", 259, -138)
  page.tabs = {}
  for i, t in ipairs({ { "ad", "Guild Ad" }, { "find", "Find Players" }, { "want", "Wants In" } }) do
    local b = K.Tab(page, 142, 27, t[2], function()
      mode, picked, offset = t[1], nil, 0
      L.RefreshWindow()
    end)
    b:SetPoint("TOPLEFT", (i - 1) * 146, 0)
    b.say = t[2]
    page.tabs[t[1]] = b
  end

  -- Guild ad
  local ad = CreateFrame("Frame", nil, page)
  ad:SetAllPoints()
  page.ad = ad
  ad.slots = {}
  for i = 1, 3 do
    local b = K.Tab(ad, 100, 25, "Ad " .. i, function()
      ad.text:ClearFocus()
      X.DB().slot = i
      L.RefreshWindow()
    end)
    b:SetPoint("TOPLEFT", (i - 1) * 104, -36)
    ad.slots[i] = b
  end
  ad.size = K.Text(ad, "GameFontHighlightSmall", DIM, "RIGHT", 110)
  ad.size:SetPoint("TOPRIGHT", -12, -43)
  ad.text = Area(ad, 434, 132, 400)
  ad.text.back:SetPoint("TOPLEFT", 0, -66)
  ad.text:SetScript("OnTextChanged", function(self)
    local r = X.DB()
    if self.slot == r.slot and self:GetText() ~= r.ads[r.slot] then
      r.ads[r.slot] = self:GetText()
      L.RefreshWindow()
    end
  end)
  Label(ad, "Click to add:", 4, -207, 80)
  for i, w in ipairs({ "guild", "online", "members" }) do
    local b = K.Tab(ad, 88, 23, "{" .. w .. "}", function()
      local r = X.DB()
      r.ads[r.slot] = r.ads[r.slot] .. " {" .. w .. "}"
      ad.text.slot = nil
      L.RefreshWindow()
    end)
    b:SetPoint("TOPLEFT", 82 + (i - 1) * 92, -201)
  end
  K.Heading(ad, "Post In", 0, -238, 434)
  ad.chans = {}
  for i = 1, 5 do
    local f = CreateFrame("Button", nil, ad)
    f:SetSize(434, 31)
    f:SetPoint("TOPLEFT", 0, -268 - (i - 1) * 34)
    K.Row(f)
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.name = K.Text(f, "GameFontHighlight", BONE, "LEFT", 240)
    f.name:SetPoint("LEFT", 14, 0)
    f.state = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 140)
    f.state:SetPoint("RIGHT", -12, 0)
    f:SetScript("OnClick", function() if f.chan then X.Choose(f.chan.name, not X.Chosen(f.chan)) end end)
    ad.chans[i] = f
  end
  ad.none = K.Text(ad, "GameFontHighlight", DIM, "CENTER", 400)
  ad.none:SetPoint("TOPLEFT", 17, -320)
  ad.none:SetText("No public channels here. Try a city or an open zone.")
  Label(ad, "Wait between posts", 4, -448, 150)
  ad.gaps = {}
  for i, m in ipairs(X.GAPS) do
    local b = K.Tab(ad, 66, 24, m .. " min", function()
      X.DB().gap = m
      L.RefreshWindow()
    end)
    b:SetPoint("TOPLEFT", 152 + (i - 1) * 71, -442)
    b.gap = m
    ad.gaps[i] = b
  end
  ad.post = K.Button(ad, 260, 38, "", X.Post)
  ad.post:SetPoint("TOP", 0, -480)

  -- Find players
  local find = CreateFrame("Frame", nil, page)
  find:SetAllPoints()
  page.find = find
  local function Range(which, by)
    local r = X.DB()
    if which == "lo" then X.SetRange(r.lo + by, math.max(r.hi, r.lo + by)) else X.SetRange(math.min(r.lo, r.hi + by), r.hi + by) end
  end
  for i, side in ipairs({ { "lo", "From level", 0 }, { "hi", "To level", 146 } }) do
    Label(find, side[2], side[3] + 6, -36, 130)
    local x = side[3]
    for _, s in ipairs({ { "-5", -5, 0 }, { "+5", 5, 98 } }) do
      local b = K.Tab(find, 40, 26, s[1], function() Range(side[1], s[2]) end)
      b:SetPoint("TOPLEFT", x + s[3], -50)
    end
    local v = K.Title(find, 19, "CENTER", 54)
    v:SetPoint("TOPLEFT", x + 42, -53)
    find[side[1]] = v
  end
  find.go = K.Button(find, 140, 34, "", X.Search)
  find.go:SetPoint("TOPLEFT", 292, -45)
  find.said = K.Text(find, "GameFontHighlightSmall", { 0.80, 0.62, 0.36 }, "CENTER", 430)
  find.said:SetPoint("TOPLEFT", 2, -88)
  page.rows = {}
  for i = 1, ROWS + 2 do
    local f = CreateFrame("Button", nil, page)
    f:SetSize(426, ROW_H - 3)
    K.Row(f)
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.icon = K.Tex(f, nil, "ARTWORK")
    f.icon:SetSize(27, 27)
    f.icon:SetPoint("LEFT", 8, 0)
    f.name = K.Text(f, "GameFontNormal", BONE, "LEFT", 210)
    f.name:SetPoint("TOPLEFT", 44, -5)
    f.under = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 210)
    f.under:SetPoint("BOTTOMLEFT", 44, 5)
    f.right = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 150)
    f.right:SetPoint("RIGHT", -10, 0)
    f:SetScript("OnClick", function()
      picked = f.who and f.who.name
      L.RefreshWindow()
    end)
    page.rows[i] = f
  end
  -- Phrases that always ask for the guild
  local want = CreateFrame("Frame", nil, page)
  want:SetAllPoints()
  page.want = want
  Label(want, "Whispering any of these asks for a guild invite", 4, -466, 310)
  want.phrases = K.Edit(want, 308, 30, 160)
  want.phrases.back:SetPoint("TOPLEFT", 0, -484)
  want.phrases:SetText(X.DB().phrases)
  want.phrases:SetScript("OnTextChanged", function(self) X.DB().phrases = self:GetText() end)
  want.phrases:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  want.pop = K.Tab(want, 116, 28, "", function()
    X.DB().noPop = not X.DB().noPop or nil
    L.RefreshWindow()
  end)
  want.pop:SetPoint("TOPLEFT", 316, -485)
  page.empty = K.Text(page, "GameFontHighlight", DIM, "CENTER", 370)
  page.empty:SetPoint("TOPLEFT", 32, -240)
  page.empty:SetWordWrap(true)

  -------------------------------------------------
  -- Right side
  -------------------------------------------------
  detail = CreateFrame("Frame", nil, win)
  detail:SetSize(452, 652)
  detail:SetPoint("TOPLEFT", 720, -36)
  local art = K.Tex(detail, K.WHITE, "BACKGROUND", { 0.05, 0.03, 0.025 }, 0.35)
  art:SetPoint("TOPLEFT", -4, 0)
  art:SetPoint("BOTTOMRIGHT", -14, 0)
  detail.head = K.Heading(detail, "", 20, -20, 412, true)
  local light = K.Glow(detail, 420, 200, 0.28)
  light:SetPoint("TOP", 0, -20)
  detail.box = CreateFrame("Frame", nil, detail)
  detail.box:SetSize(412, 128)
  detail.box:SetPoint("TOPLEFT", 20, -52)
  local plate = K.Plate(detail.box, "panel")
  plate:SetAllPoints()
  detail.show = K.Text(detail.box, "GameFontHighlight", { 1, 0.76, 0.74 }, "LEFT", 380)
  detail.show:SetPoint("TOPLEFT", 16, -14)
  detail.show:SetWordWrap(true)
  detail.note = K.Text(detail, "GameFontHighlightSmall", DIM, "CENTER", 400)
  detail.note:SetPoint("TOP", 0, -190)
  detail.note:SetWordWrap(true)
  detail.main = K.Button(detail, 176, 36, "", function() if detail.main.act then detail.main.act() end end)
  detail.main:SetPoint("TOP", -120, -222)
  detail.skip = K.Button(detail, 100, 34, "", function() if detail.skip.act then detail.skip.act() end end)
  detail.skip:SetPoint("TOP", 24, -223)
  detail.never = K.Button(detail, 118, 34, "", function() if detail.never.act then detail.never.act() end end)
  detail.never:SetPoint("TOP", 138, -223)

  detail.inv = K.Button(detail, 102, 34, "Invite", function() if detail.inv.who then L.InviteBox(detail.inv.who) end end)
  detail.inv:SetPoint("TOPLEFT", 148, -223)

  detail.helloHead = K.Heading(detail, "Your First Whisper", 20, -276, 412)
  detail.hello = Area(detail, 412, 118, 400)
  detail.hello.back:SetPoint("TOPLEFT", 20, -304)
  detail.hello:SetScript("OnTextChanged", function(self)
    local r = X.DB()
    if self.ready and self:GetText() ~= r.hello then
      r.hello = self:GetText()
      L.RefreshWindow()
    end
  end)
  detail.words = Label(detail, "Fills in for each player: {name} {class} {level} {zone} {guild} {online}", 24, -427, 400)

  K.Heading(detail, "Today", 20, -454, 412)
  detail.tiles = {}
  for i, t in ipairs({ "Posts", "Whispers", "Asked to join", "Joined" }) do
    local f = CreateFrame("Frame", nil, detail)
    f:SetSize(100, 50)
    f:SetPoint("TOPLEFT", 20 + (i - 1) * 104, -482)
    K.Row(f)
    f.v = K.Title(f, 20, "CENTER", 96)
    f.v:SetPoint("TOP", 0, -6)
    local l = K.Text(f, "GameFontHighlightSmall", DIM, "CENTER", 96)
    l:SetPoint("BOTTOM", 0, 7)
    l:SetText(t)
    detail.tiles[i] = f
  end
  K.Heading(detail, "Newest Recruits", 20, -546, 412)
  detail.new = {}
  for i = 1, 4 do
    local f = CreateFrame("Button", nil, detail)
    f:SetSize(203, 30)
    f:SetPoint("TOPLEFT", 20 + ((i - 1) % 2) * 209, -574 - math.floor((i - 1) / 2) * 33)
    K.Row(f)
    f.name = K.Text(f, "GameFontHighlight", BONE, "LEFT", 122)
    f.name:SetPoint("LEFT", 10, 0)
    f.when = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 54)
    f.when:SetPoint("RIGHT", -9, 0)
    f:SetScript("OnClick", function()
      if not f.who then return end
      L.SelectMember(f.who)
      L.OpenPage("roster")
    end)
    detail.new[i] = f
  end

  -- Countdowns move by themselves while the page is open
  local tick = 0
  page:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + elapsed
    if tick < 0.5 then return end
    tick = 0
    L.DrawRecruit()
  end)
  return page, detail
end

-------------------------------------------------
-- Draw
-------------------------------------------------
-- Four buttons when there's someone to invite as well (their name goes in who),
-- otherwise up to three wider ones.
local function Buttons(main, skip, never, who)
  detail.inv.who = who
  detail.inv:SetShown(who ~= nil)
  detail.main:SetWidth(who and 122 or 176)
  detail.skip:SetWidth(who and 82 or 100)
  detail.never:SetWidth(who and 86 or 118)
  for b, at in pairs({ [detail.main] = who and 20 or 14, [detail.skip] = who and 257 or 200, [detail.never] = who and 346 or 305 }) do
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", at, b == detail.main and -222 or -223)
  end
  for b, def in pairs({ [detail.main] = main or false, [detail.skip] = skip or false, [detail.never] = never or false }) do
    b:SetShown(def and true or false)
    if def then
      b.label:SetText(def[1])
      b.act = def[2]
    end
  end
end

local function Rows(list, top, shown, fill)
  offset = math.max(0, math.min(offset, #list - shown))
  for i, f in ipairs(page.rows) do
    local w = i <= shown and list[i + offset] or nil
    f:SetPoint("TOPLEFT", 0, top - (i - 1) * ROW_H)
    f:SetShown(w ~= nil)
    f.who = w
    if w then
      fill(f, w)
      f:Lit(w.name == picked)
    end
  end
  L.ShowScroll(#list, shown, offset, 138 - top, shown * ROW_H - 3)
end

local function DrawAd()
  local r, ad = X.DB(), page.ad
  if ad.text.slot ~= r.slot then
    ad.text.slot = r.slot
    ad.text:SetText(r.ads[r.slot])
  end
  local text = X.Fill(r.ads[r.slot])
  for i, b in ipairs(ad.slots) do b:Lit(i == r.slot) end
  ad.size:SetText(#text .. " of " .. X.TEXT_MAX)
  ad.size:SetTextColor(unpack(#text > X.TEXT_MAX and { 0.95, 0.30, 0.20 } or DIM))
  local chans = X.Channels()
  for i, f in ipairs(ad.chans) do
    local c = chans[i]
    f:SetShown(c ~= nil)
    f.chan = c
    if c then
      local on, wait = X.Chosen(c), X.Wait(c.name)
      f:Lit(on)
      f.name:SetText(c.id .. ". " .. c.name)
      f.name:SetTextColor(unpack(on and GOLD or DIM))
      f.state:SetText(not on and "Click to use" or wait > 0 and "Ready in " .. Clock(wait) or "Ready")
      f.state:SetTextColor(unpack(on and wait <= 0 and GREEN or DIM))
    end
  end
  ad.none:SetShown(#chans == 0)
  for _, b in ipairs(ad.gaps) do b:Lit(b.gap == r.gap) end
  local c, soon = X.NextChannel()
  ad.post.label:SetText(c and "Post in " .. c.name or soon and "Ready in " .. Clock(soon) or "Pick a channel")
  ad.post:SetAlpha(c and #text > 0 and #text <= X.TEXT_MAX and 1 or 0.55)

  detail.head:SetText("How It Will Look")
  detail.show:SetText("|cffffc0c0[" .. (c and c.id .. ". " .. c.name or "2. General") .. "] [" .. (L.Me() or "You") .. "]:|r " .. text)
  detail.note:SetText("Each click posts in one channel. The bell tells you when it's time again.")
  Buttons()
end

local function DrawFind()
  local r, find = X.DB(), page.find
  find.lo:SetText(r.lo)
  find.hi:SetText(r.hi)
  local from, to = X.NextRange()
  local wait = X.WhoWait()
  find.go.label:SetText(wait > 0 and "Wait " .. Clock(wait) or "Search " .. from .. "-" .. to)
  find.go:SetAlpha(wait > 0 and 0.55 or 1)
  find.said:SetText(X.said or "Each click searches the next five levels for players without a guild.")
  local list = {}
  for _, w in ipairs(X.found) do table.insert(list, w) end
  table.sort(list, function(a, b) return a.level > b.level or a.level == b.level and a.name < b.name end)
  local who
  for _, w in ipairs(list) do if w.name == picked then who = w end end
  if not who then
    who = list[1]
    picked = who and who.name
  end
  Rows(list, -110, 10, function(f, w)
    K.ClassIcon(f.icon, w.file)
    f.name:SetText(w.name)
    f.name:SetTextColor(K.ClassColor(w.file))
    f.under:SetText("Level " .. w.level .. " " .. (w.race or "") .. " " .. (w.class or ""))
    f.right:SetText(w.zone or "")
  end)
  page.empty:SetShown(#list == 0)
  page.empty:SetText("No one listed yet. Pick a level range and search. People the guild has already contacted are left out.")

  detail.head:SetText(who and who.name or "Find Players")
  detail.show:SetText(who and "|cffff80ffTo [" .. who.name .. "]:|r " .. X.Fill(r.hello, who) or "Choose someone on the left to see what they'd get.")
  local gap = X.WhisperWait()
  detail.note:SetText(gap > 0 and "Next whisper in " .. Clock(gap) .. "." or "Ready. Nobody hears from the guild twice within 90 days.")
  if who then
    Buttons({ "Whisper", function() X.Hello(who) end }, { "Skip", function() X.Skip(who.name) end }, { "Never", function() X.Never(who.name) end }, X.CanInvite() and who.name or nil)
    detail.main:SetAlpha(gap > 0 and 0.55 or 1)
  else Buttons() end
end

local function DrawWant()
  local list = {}
  for _, w in pairs(X.DB().want) do table.insert(list, w) end
  table.sort(list, function(a, b) return a.at > b.at or a.at == b.at and a.name < b.name end)
  local who
  for _, w in ipairs(list) do if w.name == picked then who = w end end
  if not who then
    who = list[1]
    picked = who and who.name
  end
  Rows(list, -36, 10, function(f, w)
    f.icon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
    f.icon:SetTexCoord(0, 1, 0, 1)
    f.icon:SetShown(true)
    f.name:SetText(w.name)
    f.name:SetTextColor(unpack(GOLD))
    f.under:SetText((w.class and w.class .. ", whispered " or "Whispered ") .. (w.from or "a guildmate"))
    f.right:SetText(date("%b %d %H:%M", w.at))
  end)
  page.empty:SetShown(#list == 0)
  page.empty:SetText("Anyone who whispers one of your phrases shows up here. So does anyone who answers \"invite\" or \"join\" after an ad or a whisper about the guild.")
  page.want.pop:Lit(not X.DB().noPop)
  page.want.pop.label:SetText(X.DB().noPop and "Pop up: off" or "Pop up: on")
  detail.head:SetText(who and who.name or "Wants In")
  detail.show:SetText(who and who.name .. " asked to join. The game doesn't let addons send guild invites, so Invite gives you the finished command to copy and paste into chat."
    or "Nobody is waiting right now.")
  detail.note:SetText(who and (X.CanInvite() and "Once they join, they leave this list by themselves." or "Your rank can't invite, so ask an officer.") or "")
  detail.main:SetAlpha(1)
  if who then
    Buttons(X.CanInvite() and { "Invite", function() L.InviteBox(who.name) end } or nil, { "Whisper", function() K.Whisper(who.name) end }, { "Remove", function() X.Forget(who.name) end })
  else Buttons() end
end

function L.DrawRecruit()
  if not page or not page:IsShown() then return end
  local waiting = 0
  for _ in pairs(X.DB().want) do waiting = waiting + 1 end
  for k, b in pairs(page.tabs) do
    b:Lit(k == mode)
    b.label:SetText(b.say .. (k == "want" and waiting > 0 and "  " .. waiting or k == "find" and #X.found > 0 and "  " .. #X.found or ""))
  end
  page.ad:SetShown(mode == "ad")
  page.find:SetShown(mode == "find")
  page.want:SetShown(mode == "want")
  if mode == "ad" then
    for _, f in ipairs(page.rows) do f:SetShown(false) end
    page.empty:SetShown(false)
    L.ShowScroll(1, 1, 0, 138, 10)
    DrawAd()
  elseif mode == "find" then DrawFind() else DrawWant() end
  if not detail.hello.ready then
    detail.hello:SetText(X.DB().hello)
    detail.hello.ready = true
  end
  local t = X.Today()
  for i, v in ipairs({ t.posts, t.whispers, t.asked, t.joined }) do detail.tiles[i].v:SetText(v) end
  for i, f in ipairs(detail.new) do
    local j = X.DB().joined[i]
    f.who = j and j.name
    f.name:SetText(j and j.name or "Your next recruit")
    local m = j and L.Member(j.name)
    if j then f.name:SetTextColor(K.ClassColor(m and m.class)) else f.name:SetTextColor(unpack(GREY)) end
    f.when:SetText(j and date("%b %d", j.at) or "")
  end
end

function L.ScrollRecruit(by) offset = offset + by end
function L.ShowWants() mode, picked, offset = "want", nil, 0 end

-------------------------------------------------
-- Small boxes
-------------------------------------------------
function K.Box(name, w, h, title)
  local f = CreateFrame("Frame", name, UIParent)
  f:SetSize(w, h)
  f:SetPoint("CENTER", 0, 160)
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  table.insert(UISpecialFrames, name)
  local solid = K.Tex(f, K.WHITE, "BACKGROUND", { 0.035, 0.024, 0.02 }, 0.97)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  local plate = K.Plate(f, "panel", "BORDER")
  plate:SetAllPoints()
  f.head = K.Heading(f, title, 16, -14, w - 32, true)
  f:Hide()
  return f
end

-- The invite command, ready to copy.
local invite
-- With auto it came up by itself: it waits its turn and leaves the keyboard
-- alone, so nobody stops running because someone whispered.
function L.InviteBox(name, auto)
  if auto and invite and invite:IsShown() then return false end
  if L.Member(name) then
    if not auto then L.Print(name .. " is in the guild already.") end
    return true
  end
  if not invite then
    invite = K.Box("AshenBannerInvite", 380, 178, "")
    invite.edit = K.Edit(invite, 340, 32, 80)
    invite.edit.back:SetPoint("TOP", 0, -50)
    invite.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    -- Always the command, whatever is typed
    invite.edit:SetScript("OnTextChanged", function(self)
      if self:GetText() ~= invite.text then
        self:SetText(invite.text)
        self:HighlightText()
      end
    end)
    invite.edit:SetScript("OnEscapePressed", function() invite:Hide() end)
    invite.how = K.Text(invite, "GameFontHighlightSmall", BONE, "CENTER", 340)
    invite.how:SetPoint("TOP", 0, -92)
    invite.how:SetWordWrap(true)
    local ok = K.Button(invite, 120, 30, "Done", function() invite:Hide() end)
    ok:SetPoint("BOTTOM", 0, 14)
  end
  invite.text = X.Command(name)
  invite.who = name
  invite.head:SetText("Invite " .. name)
  invite.how:SetText((auto and "Click the line above, then press" or "Press") .. " Ctrl+C, Enter, Ctrl+V and Enter. The game only accepts guild invites typed by you.")
  invite.edit:SetText(invite.text)
  invite:Show()
  if auto then
    invite.edit:ClearFocus()
  else
    invite.edit:SetFocus()
    invite.edit:HighlightText()
  end
  return true
end
L.On("ROSTER", function() if invite and invite:IsShown() and L.Member(invite.who) then invite:Hide() end end)

-- Write a whisper without touching the game's own chat line.
local box
function L.WhisperBox(name)
  if not name then return end
  if not box then
    box = K.Box("AshenBannerWhisper", 420, 150, "")
    box.edit = K.Edit(box, 380, 32, 255)
    box.edit.back:SetPoint("TOP", 0, -50)
    local function Go()
      local text = box.edit:GetText() or ""
      if string.gsub(text, "%s", "") == "" then return end
      local fn = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
      if not pcall(fn, text, "WHISPER", nil, box.who) then return L.Print("The game refused to send that.") end
      box:Hide()
    end
    box.edit:SetScript("OnEnterPressed", Go)
    box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
    local send = K.Button(box, 120, 30, "Send", Go)
    send:SetPoint("BOTTOM", -66, 14)
    local no = K.Button(box, 120, 30, "Cancel", function() box:Hide() end)
    no:SetPoint("BOTTOM", 66, 14)
  end
  box.who = name
  box.head:SetText("Whisper " .. name)
  box.edit:SetText("")
  box:Show()
  box.edit:SetFocus()
end
