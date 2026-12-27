-- The Ashen Banner (WoW: Forever): the Orders page, and the bell on screen.

local L = LeafVE
local K, C, O = L.Kit, L.Crafts, L.Orders
local ART = K.ART
local GOLD, EMBER, DIM, BONE = K.GOLD, K.EMBER, K.DIM, K.BONE
local GREEN, GREY = { 0.45, 0.85, 0.40 }, { 0.42, 0.38, 0.34 }
local page, detail
local mode, picked, offset = "board", nil, 0
local onlyMine, craft, search = false, nil, ""
local form = { what = nil, q = 1, mats = "me", to = "" }
local ROWS, ROW_H, RECIPES, RECIPE_H = 9, 51, 10, 39

local STATE = { open = { "Open", GOLD }, taken = { "In the works", { 1, 0.62, 0.28 } }, made = { "Ready", GREEN }, done = { "Received", DIM },
  cancelled = { "Cancelled", GREY }, expired = { "Expired", GREY } }

function K.Edit(parent, w, h, max)
  local back = CreateFrame("Frame", nil, parent)
  back:SetSize(w, h)
  local plate = K.Plate(back, "tab")
  plate:SetAllPoints()
  local e = CreateFrame("EditBox", nil, back)
  e:SetPoint("TOPLEFT", 10, -4)
  e:SetSize(w - 20, h - 8)
  e:SetAutoFocus(false)
  e:SetMaxLetters(max)
  K.Face(e, "GameFontHighlight")
  e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  e.back = back
  return e
end

local function ItemTip(f)
  f:SetScript("OnEnter", function()
    if not f.item then return end
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(f.item)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-------------------------------------------------
-- Left side
-------------------------------------------------
function L.BuildOrders(win)
  page = CreateFrame("Frame", nil, win)
  page:SetSize(434, 532)
  page:SetPoint("TOPLEFT", 259, -138)
  page.tabs = {}
  for i, t in ipairs({ { "board", "Open Orders" }, { "mine", "My Orders" }, { "new", "New Order" } }) do
    local b = K.Tab(page, 142, 27, t[2], function()
      mode, offset = t[1], 0
      picked = nil
      L.RefreshWindow()
    end)
    b:SetPoint("TOPLEFT", (i - 1) * 146, 0)
    b.word = t[2]
    page.tabs[t[1]] = b
  end
  page.only = K.Tab(page, 180, 23, "", function()
    onlyMine, offset = not onlyMine, 0
    L.RefreshWindow()
  end)
  page.only:SetPoint("TOPLEFT", 0, -32)
  page.help = K.Text(page, "GameFontHighlightSmall", DIM, "RIGHT", 236)
  page.help:SetPoint("TOPRIGHT", -8, -38)

  page.rows = {}
  for i = 1, ROWS do
    local f = CreateFrame("Button", nil, page)
    f:SetSize(426, ROW_H - 4)
    f:SetPoint("TOPLEFT", 0, -61 - (i - 1) * ROW_H)
    K.Row(f)
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.icon = K.Icon(f, 35)
    f.icon:SetPoint("LEFT", 7, 0)
    f.name = K.Text(f, "GameFontNormal", BONE, "LEFT", 230)
    f.name:SetPoint("TOPLEFT", 51, -8)
    f.under = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 240)
    f.under:SetPoint("BOTTOMLEFT", 51, 8)
    f.tip = K.Text(f, "GameFontHighlight", GOLD, "RIGHT", 120)
    f.tip:SetPoint("TOPRIGHT", -10, -8)
    f.state = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 130)
    f.state:SetPoint("BOTTOMRIGHT", -10, 8)
    f:SetScript("OnClick", function()
      if not f.id then return end
      picked = f.id
      L.RefreshWindow()
    end)
    page.rows[i] = f
  end
  page.empty = K.Text(page, "GameFontHighlight", DIM, "CENTER", 380)
  page.empty:SetPoint("TOPLEFT", 27, -250)
  page.empty:SetWordWrap(true)

  -- New order: search, professions, then everything the guild can make
  local new = CreateFrame("Frame", nil, page)
  new:SetAllPoints()
  page.new = new
  new.search = K.Edit(new, 426, 27, 40)
  new.search.back:SetPoint("TOPLEFT", 0, -33)
  new.search:SetScript("OnTextChanged", function(self)
    local text = string.lower(self:GetText() or "")
    if text == search then return end
    search, offset = text, 0
    L.RefreshWindow()
  end)
  new.hint = K.Text(new.search.back, "GameFontHighlight", GREY, "LEFT", 380)
  new.hint:SetPoint("LEFT", 12, 0)
  new.hint:SetText("Search anything the guild can make")
  new.profs = {}
  for i = 0, #C.LIST do
    local p = C.LIST[i]
    local b = K.Icon(new, 30, true)
    b:SetPoint("TOPLEFT", 1 + i * 33.2, -66)
    b.tex:SetTexture(p and p.icon or "Interface\\Icons\\INV_Misc_Bag_10_Blue")
    b.id = p and p.id or nil
    K.Tip(b, function(tip)
      tip:AddLine(p and p.name or "Everything", 0.85, 0.64, 0.29)
      if p then
        local n = #C.Members(p.id)
        tip:AddLine(n == 0 and "No one in the guild has this yet." or n .. (n == 1 and " guildmate" or " guildmates"), 1, 1, 1)
      end
    end)
    b:SetScript("OnClick", function()
      craft, offset = b.id, 0
      L.RefreshWindow()
    end)
    new.profs[i] = b
  end
  new.rows = {}
  for i = 1, RECIPES do
    local f = CreateFrame("Button", nil, new)
    f:SetSize(426, RECIPE_H - 3)
    f:SetPoint("TOPLEFT", 0, -104 - (i - 1) * RECIPE_H)
    K.Row(f)
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.icon = K.Icon(f, 28)
    f.icon:SetPoint("LEFT", 5, 0)
    f.name = K.Text(f, "GameFontNormal", BONE, "LEFT", 236)
    f.name:SetPoint("LEFT", 42, 0)
    f.who = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 130)
    f.who:SetPoint("RIGHT", -10, 0)
    f:SetScript("OnClick", function()
      if not f.what then return end
      if form.what ~= f.what then form.q, form.to = 1, "" end
      form.what = f.what
      L.RefreshWindow()
    end)
    new.rows[i] = f
  end

  -------------------------------------------------
  -- Right side
  -------------------------------------------------
  detail = CreateFrame("Frame", nil, win)
  detail:SetSize(452, 652)
  detail:SetPoint("TOPLEFT", 720, -36)
  local art = K.Tex(detail, ART .. "detail", "BACKGROUND")
  art:SetAllPoints()
  detail.idle = K.Text(detail, "GameFontHighlight", DIM, "CENTER", 320)
  detail.idle:SetPoint("TOP", 0, -300)
  detail.idle:SetWordWrap(true)
  local d = CreateFrame("Frame", nil, detail)
  d:SetAllPoints()
  detail.body = d
  d.icon = K.Icon(d, 72, true)
  d.icon:SetPoint("TOP", 0, -22)
  ItemTip(d.icon)
  d.name = K.Title(d, 23, "CENTER", 420)
  d.name:SetPoint("TOP", 0, -102)
  d.sub = K.Text(d, "GameFontHighlight", BONE, "CENTER", 420)
  d.sub:SetPoint("TOP", 0, -131)

  -- Shared by both: what it takes
  d.matHead = K.Heading(d, "Materials", 236, -250, 196)
  d.mats = {}
  for i = 1, 8 do
    local f = CreateFrame("Button", nil, d)
    f:SetSize(196, 29)
    f:SetPoint("TOPLEFT", 236, -279 - (i - 1) * 31)
    K.Row(f)
    f.icon = K.Icon(f, 22)
    f.icon:SetPoint("LEFT", 4, 0)
    f.name = K.Text(f, "GameFontHighlightSmall", BONE, "LEFT", 112)
    f.name:SetPoint("LEFT", 32, 0)
    f.count = K.Text(f, "GameFontHighlightSmall", GOLD, "RIGHT", 48)
    f.count:SetPoint("RIGHT", -6, 0)
    ItemTip(f)
    d.mats[i] = f
  end

  -- An order that exists
  local v = CreateFrame("Frame", nil, d)
  v:SetAllPoints()
  d.view = v
  v.steps = {}
  for i, word in ipairs({ "Posted", "Taken", "Made", "Received" }) do
    local f = CreateFrame("Frame", nil, v)
    f:SetSize(102, 58)
    f:SetPoint("TOPLEFT", 20 + (i - 1) * 103.5, -160)
    K.Row(f)
    f.shield = K.Tex(f, ART .. "rank_" .. (5 - i), "ARTWORK")
    f.shield:SetSize(34, 34)
    f.shield:SetPoint("TOP", 0, -3)
    f.word = K.Text(f, "GameFontHighlightSmall", DIM, "CENTER", 98)
    f.word:SetPoint("BOTTOM", 0, 6)
    f.word:SetText(word)
    v.steps[i] = f
  end
  v.head = K.Heading(v, "The Order", 20, -250, 196)
  v.facts = {}
  for i = 1, 6 do
    local f = CreateFrame("Frame", nil, v)
    f:SetSize(196, 37)
    f:SetPoint("TOPLEFT", 20, -279 - (i - 1) * 39)
    K.Row(f)
    f.label = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 176)
    f.label:SetPoint("TOPLEFT", 10, -5)
    f.value = K.Text(f, "GameFontHighlight", BONE, "LEFT", 178)
    f.value:SetPoint("BOTTOMLEFT", 10, 5)
    v.facts[i] = f
  end
  v.note = K.Text(v, "GameFontHighlight", { 0.80, 0.62, 0.36 }, "CENTER", 400)
  v.note:SetPoint("TOP", 0, -524)
  v.say = K.Text(v, "GameFontHighlightSmall", DIM, "CENTER", 400)
  v.say:SetPoint("TOP", 0, -546)
  v.say:SetWordWrap(true)
  v.main = K.Button(v, 200, 34, "", function() if v.main.act then v.main.act() end end)
  v.other = K.Button(v, 150, 34, "", function() if v.other.act then v.other.act() end end)
  v.less = K.Button(v, 44, 30, "-1", function() local o = O.DB().list[picked] if o then O.SetMade(o.id, o.made - 1) end end)
  v.more = K.Button(v, 44, 30, "+1", function() local o = O.DB().list[picked] if o then O.SetMade(o.id, o.made + 1) end end)
  v.less:SetPoint("TOP", -80, -570)
  v.more:SetPoint("TOP", 80, -570)
  v.made = K.Text(v, "GameFontNormal", GOLD, "CENTER", 110)
  v.made:SetPoint("TOP", 0, -578)
  v.whisper = K.Button(v, 100, 34, "Whisper", function() if v.whisper.who then K.Whisper(v.whisper.who) end end)

  -- An order being written
  local n = CreateFrame("Frame", nil, d)
  n:SetAllPoints()
  d.form = n
  K.Heading(n, "Who Can Make It", 20, -160, 412)
  n.who = {}
  for i = 1, 3 do
    local f = CreateFrame("Button", nil, n)
    f:SetSize(135, 34)
    f:SetPoint("TOPLEFT", 20 + (i - 1) * 138.5, -188)
    K.Row(f)
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    f.name = K.Text(f, "GameFontHighlight", BONE, "LEFT", 118)
    f.name:SetPoint("TOPLEFT", 9, -4)
    f.rank = K.Text(f, "GameFontHighlightSmall", DIM, "LEFT", 118)
    f.rank:SetPoint("BOTTOMLEFT", 9, 4)
    f:SetScript("OnClick", function()
      if not f.who then return end
      form.to = form.to == f.who and "" or f.who
      L.RefreshWindow()
    end)
    K.Tip(f, function(tip)
      tip:AddLine(f.who or "Anyone", 1, 1, 1)
      tip:AddLine("Click to ask this crafter first. After two days it opens to everyone.", 0.7, 0.64, 0.57, true)
    end)
    n.who[i] = f
  end
  K.Heading(n, "Your Order", 20, -250, 196)
  local function Label(text, y)
    local t = K.Text(n, "GameFontHighlightSmall", DIM, "LEFT", 190)
    t:SetPoint("TOPLEFT", 22, y)
    t:SetText(text)
  end
  Label("How many", -279)
  local function Step(by) form.q = math.max(1, math.min(200, form.q + by)) L.RefreshWindow() end
  for i, s in ipairs({ { "-5", -5, 20 }, { "-1", -1, 60 }, { "+1", 1, 138 }, { "+5", 5, 178 } }) do
    local b = K.Tab(n, 38, 26, s[1], function() Step(s[2]) end)
    b:SetPoint("TOPLEFT", s[3], -294)
  end
  n.q = K.Title(n, 20, "CENTER", 40)
  n.q:SetPoint("TOPLEFT", 98, -297)
  Label("Materials", -330)
  n.me = K.Tab(n, 96, 27, "I bring them", function() form.mats = "me" L.RefreshWindow() end)
  n.me:SetPoint("TOPLEFT", 20, -345)
  n.you = K.Tab(n, 96, 27, "Crafter does", function() form.mats = "you" L.RefreshWindow() end)
  n.you:SetPoint("TOPLEFT", 120, -345)
  Label("Tip: gold and silver", -382)
  n.gold = K.Edit(n, 96, 27, 4)
  n.gold.back:SetPoint("TOPLEFT", 20, -397)
  n.gold:SetNumeric(true)
  n.silver = K.Edit(n, 96, 27, 2)
  n.silver.back:SetPoint("TOPLEFT", 120, -397)
  n.silver:SetNumeric(true)
  for _, c in ipairs({ { n.gold, "g", { 1, 0.84, 0 } }, { n.silver, "s", { 0.75, 0.75, 0.75 } } }) do
    local t = K.Text(c[1].back, "GameFontHighlight", c[3], "RIGHT", 14)
    t:SetPoint("RIGHT", -9, 0)
    t:SetText(c[2])
  end
  Label("Note", -434)
  n.note = K.Edit(n, 196, 27, O.NOTE_MAX)
  n.note.back:SetPoint("TOPLEFT", 20, -449)
  n.sum = K.Text(n, "GameFontHighlightSmall", { 0.80, 0.62, 0.36 }, "CENTER", 400)
  n.sum:SetPoint("TOP", 0, -532)
  n.sum:SetWordWrap(true)
  n.post = K.Button(n, 230, 36, "Post Order", function()
    local tip = (tonumber(n.gold:GetText()) or 0) * 10000 + (tonumber(n.silver:GetText()) or 0) * 100
    local o, why = O.Post(form.what, form.q, form.mats, tip, n.note:GetText(), form.to)
    if not o then return L.Print(why) end
    L.Print("Order posted: " .. O.Title(o) .. ".")
    n.gold:SetText("")
    n.silver:SetText("")
    n.note:SetText("")
    form.what, form.q, form.to = nil, 1, ""
    mode, picked, offset = "mine", o.id, 0
    L.RefreshWindow()
  end)
  n.post:SetPoint("TOP", 0, -575)
  return page, detail
end

-------------------------------------------------
-- Drawing
-------------------------------------------------
local function DrawMats(info, count, show)
  local d = detail.body
  d.matHead:SetText(info.material and "" or "Materials")
  d.matHead.rule:SetShown(not info.material)
  for i, f in ipairs(d.mats) do
    local r = info.reagents[i]
    f:SetShown(r ~= nil)
    if r then
      local need, have = r[2] * count, C.ItemCount(r[1])
      f.item = r[1]
      f.icon.tex:SetTexture(C.ItemIcon(r[1]))
      f.icon.tex:SetDesaturated(show and have < need)
      f.name:SetText(C.ItemName(r[1]))
      f.count:SetText(show and K.Num(math.min(have, need)) .. "/" .. K.Num(need) or K.Num(need))
      f.count:SetTextColor(unpack(show and have >= need and GREEN or GOLD))
    end
  end
end

local function Place(buttons)
  local w = 0
  for _, b in ipairs(buttons) do w = w + b:GetWidth() + 8 end
  local x = -w / 2 + 4
  for _, b in ipairs(buttons) do
    b:SetPoint("TOP", x + b:GetWidth() / 2, -608)
    x = x + b:GetWidth() + 8
  end
end

local function DrawOrder(o)
  local d, me, s = detail.body, L.Me(), O.State(o)
  local v, info, who = d.view, C.Info(o.what), O.Crafter(o)
  d.icon.tex:SetTexture(info.icon)
  d.icon.tex:SetDesaturated(not O.Live(o))
  d.icon.item = info.item
  d.name:SetText(O.Title(o))
  d.sub:SetText(STATE[s][1])
  d.sub:SetTextColor(unpack(STATE[s][2]))
  local at = ({ open = 1, taken = 2, made = 3, done = 4 })[s] or 1
  for i, f in ipairs(v.steps) do
    local lit = i <= at and O.Live(o) or s == "done"
    f:Lit(i == at and O.Live(o))
    f.shield:SetDesaturated(not lit)
    f.shield:SetAlpha(lit and 1 or 0.45)
    f.word:SetTextColor(unpack(lit and GOLD or GREY))
  end
  local by = L.Member(o.by)
  local facts = {
    { "Asked for by", o.by .. (by and not by.online and o.by ~= me and "  (offline)" or "") },
    { "Crafter", who or o.to ~= "" and (O.ForMeOnly(o) and "Held for " .. o.to or "Hoped for " .. o.to) or "Waiting for someone" },
    { "Materials", info.material and "To be gathered" or o.mats == "me" and o.by .. " brings them" or "The crafter supplies them" },
    { "Tip", O.Money(o.tip) }, { "Made so far", o.made .. " of " .. o.q }, { "Posted", date("%B %d", o.at) },
  }
  for i, f in ipairs(v.facts) do
    f.label:SetText(facts[i][1])
    f.value:SetText(facts[i][2])
  end
  v.note:SetText(o.note ~= "" and "\"" .. o.note .. "\"" or "")
  local asker, maker = o.by == me, who == me
  DrawMats(info, o.q, asker and o.mats == "me" or not asker and o.mats == "you")

  local say, main, other = "", nil, nil
  if s == "open" then
    local can, why = O.CanTake(o)
    if asker then
      say = "You'll hear the bell when someone takes it."
      other = { "Cancel order", function() O.Cancel(o.id) end }
    elseif can then
      say = "Taking it tells " .. o.by .. " you're on it. You have " .. O.TAKEN_DAYS .. " days."
      main = { "Take this order", function() O.Take(o.id) end }
    else say = (why or "This order can't be taken") .. "." end
  elseif s == "taken" then
    if maker then
      say = "Counts by itself as you craft. Use the buttons if it misses one."
      main = { "It's ready", function() O.SetMade(o.id, o.q) end }
      other = { "Give it back", function() O.GiveBack(o.id) end }
    elseif asker then
      say = who .. " is working on it."
      main = { "I got it", function() O.Confirm(o.id) end }
      other = { "Cancel order", function() O.Cancel(o.id) end }
    else say = who .. " is working on it." end
  elseif s == "made" then
    if maker then
      say = "Mail it or trade it to " .. o.by .. ". They confirm once they have it."
      other = { "Not ready yet", function() O.SetMade(o.id, o.made - 1) end }
    elseif asker then
      say = "Collect it from " .. who .. ", then confirm. That's what earns them their embers."
      main = { "I got it", function() O.Confirm(o.id) end }
    else say = "Waiting for " .. o.by .. " to collect it." end
  end
  v.say:SetText(say)
  local count = maker and s == "taken" and o.q > 1
  v.less:SetShown(count or false)
  v.more:SetShown(count or false)
  v.made:SetText(count and o.made .. " of " .. o.q or "")
  local shown = {}
  for _, e in ipairs({ { v.main, main }, { v.other, other } }) do
    e[1]:SetShown(e[2] ~= nil)
    if e[2] then
      e[1].label:SetText(e[2][1])
      e[1].act = e[2][2]
      table.insert(shown, e[1])
    end
  end
  local mate = asker and who or not asker and o.by or nil
  v.whisper.who = mate
  v.whisper:SetShown(mate ~= nil and mate ~= me)
  if v.whisper:IsShown() then table.insert(shown, v.whisper) end
  Place(shown)
end

local function DrawForm()
  local d, info = detail.body, C.Info(form.what)
  local n = d.form
  d.icon.tex:SetTexture(info.icon)
  d.icon.tex:SetDesaturated(false)
  d.icon.item = info.item
  d.name:SetText(info.name)
  local prof = C.BY_ID[C.ProfessionOf(form.what) or 0]
  local makers = C.Makers(form.what)
  d.sub:SetTextColor(unpack(BONE))
  d.sub:SetText(info.material and (prof and "Gathered with " .. prof.name or "Anyone can gather this") or prof and prof.name or "")
  for i, f in ipairs(n.who) do
    local m = makers[i]
    f.who = m and m.name
    f.name:SetText(m and m.name or i == 1 and #makers == 0 and "Anyone" or "")
    if m then f.name:SetTextColor(K.ClassColor(m.class)) else f.name:SetTextColor(unpack(DIM)) end
    f.rank:SetText(m and (m.online and "Online" or "Offline") .. ", skill " .. m.rank or "")
    f:Lit(m ~= nil and form.to == m.name)
  end
  n.q:SetText(form.q)
  n.me:Lit(form.mats == "me")
  n.you:Lit(form.mats == "you")
  n.me:SetShown(not info.material)
  n.you:SetShown(not info.material)
  DrawMats(info, form.q, form.mats == "me")
  n.sum:SetText((form.to ~= "" and form.to .. " is asked first, then everyone after two days." or "Goes to everyone who can make it.")
    .. (#makers > 3 and " " .. #makers .. " guildmates can." or ""))
end

-- Why a profession's list is empty, and what to do about it.
local function Nothing()
  local p = craft and C.BY_ID[craft]
  if p and p.crafts and C.DB().mine[craft] then return "Open your " .. p.name .. " window once and your recipes appear here." end
  if not IsInGuild() then return "You're not in a guild yet, so only your own recipes show here." end
  return "No recipes here yet. They appear as guildmates with the addon log in."
end

local function Recipes()
  local out = {}
  for _, e in ipairs(C.Catalog()) do
    if (craft == nil and (search ~= "" or not e.material) or e.prof == craft) then
      local info = C.Info(e.what)
      if search == "" or string.find(string.lower(info.name), search, 1, true) then table.insert(out, { e = e, name = info.name, icon = info.icon }) end
    end
  end
  table.sort(out, function(a, b)
    if (a.e.online > 0) ~= (b.e.online > 0) then return a.e.online > 0 end
    if a.name ~= b.name then return a.name < b.name end
    return tostring(a.e.what) < tostring(b.e.what)
  end)
  return out
end

function L.DrawOrders()
  local open, can, mine = O.Counts()
  for k, b in pairs(page.tabs) do
    b:Lit(k == mode)
    b.label:SetText(b.word .. (k == "board" and open > 0 and "  " .. open or k == "mine" and mine > 0 and "  " .. mine or ""))
  end
  local writing = mode == "new"
  page.new:SetShown(writing)
  page.only:SetShown(mode == "board")
  page.help:SetShown(not writing)
  page.only:Lit(onlyMine)
  page.only.label:SetText("Only what I can make  " .. can)
  page.help:SetText(mode == "board" and "Click an order to take it" or "Asked for or taken by you")

  local list = {}
  if not writing then
    list = O.List(mode, onlyMine)
    offset = math.max(0, math.min(offset, #list - ROWS))
    local found = false
    for _, o in ipairs(list) do if o.id == picked then found = true end end
    if not found and not (picked and O.DB().list[picked]) then picked = list[1] and list[1].id end
    for i, f in ipairs(page.rows) do
      local o = list[i + offset]
      f:SetShown(o ~= nil)
      f.id = o and o.id
      if o then
        local info, s = C.Info(o.what), O.State(o)
        local free = s ~= "open" or O.CanTake(o) or o.by == L.Me()
        f.icon.tex:SetTexture(info.icon)
        f.icon.tex:SetDesaturated(not O.Live(o) or not free)
        f.name:SetText(O.Title(o))
        f.name:SetTextColor(unpack(O.Live(o) and free and GOLD or DIM))
        f.under:SetText((mode == "mine" and (o.by == L.Me() and (O.Crafter(o) and "Made by " .. o.who or "Asked for by you") or "For " .. o.by) or "For " .. o.by)
          .. "   " .. (info.material and "Gathering" or o.mats == "me" and "Materials included" or "Bring materials"))
        f.tip:SetText(O.Money(o.tip))
        f.state:SetText(s == "taken" and o.q > 1 and o.made .. " of " .. o.q .. " made" or s == "open" and O.ForMeOnly(o) and "For " .. (o.to == L.Me() and "you" or o.to) or STATE[s][1])
        f.state:SetTextColor(unpack(STATE[s][2]))
        f:Lit(o.id == picked)
      end
    end
    L.ShowScroll(#list, ROWS, offset, 199, ROWS * ROW_H - 4)
  else
    for _, f in ipairs(page.rows) do f:SetShown(false) end
    local new = page.new
    new.hint:SetShown(search == "" and not new.search:HasFocus())
    for i = 0, #C.LIST do
      local b = new.profs[i]
      local lit = b.id == craft
      b.edge:SetVertexColor(unpack(lit and { 1, 0.66, 0.30 } or { 0.55, 0.38, 0.20 }))
      b.tex:SetDesaturated(b.id ~= nil and #C.Members(b.id) == 0)
      b:SetAlpha(lit and 1 or 0.75)
    end
    local all = Recipes()
    offset = math.max(0, math.min(offset, #all - RECIPES))
    for i, f in ipairs(new.rows) do
      local r = all[i + offset]
      f:SetShown(r ~= nil)
      f.what = r and r.e.what
      if r then
        f.icon.tex:SetTexture(r.icon)
        f.icon.tex:SetDesaturated(not r.e.material and r.e.online == 0)
        f.name:SetText(r.name)
        f.name:SetTextColor(unpack((r.e.material or r.e.online > 0) and GOLD or BONE))
        f.who:SetText(r.e.material and "Gather" or r.e.online > 0 and r.e.online .. " online" or r.e.who .. (r.e.who == 1 and " crafter, offline" or " crafters, offline"))
        f.who:SetTextColor(unpack(r.e.online > 0 and GREEN or DIM))
        f:Lit(r.e.what == form.what)
      end
    end
    L.ShowScroll(#all, RECIPES, offset, 242, RECIPES * RECIPE_H - 3)
    list = all
  end
  page.empty:SetShown(#list == 0)
  page.empty:SetText(writing and (search ~= "" and "Nothing the guild can make matches that." or Nothing())
    or mode == "board" and (onlyMine and "Nothing you can make right now." or "No open orders. Need something? Start a new one.")
    or "You have no orders. Ask for something, or take one from the board.")

  local o = not writing and picked and O.DB().list[picked]
  local body = writing and form.what ~= nil or o ~= nil and o ~= false
  detail.body:SetShown(body and true or false)
  detail.idle:SetText(body and "" or writing and "Pick something on the left to order it." or "Orders show up here.")
  detail.body.view:SetShown(not writing)
  detail.body.form:SetShown(writing)
  if body then if writing then DrawForm() else DrawOrder(o) end end
end

function L.ScrollOrders(by) offset = offset + by end
function L.ShowOrder(id)
  local o = O.DB().list[id]
  mode, picked, offset = "mine", id, 0
  if o and O.State(o) == "open" and o.by ~= L.Me() then mode = "board" end
  if not AshenBannerWindow:IsShown() then L.ToggleWindow() end
  L.OpenPage("orders")
end

-------------------------------------------------
-- The bell
-------------------------------------------------
local bell, list
local swing, LIST = 0, 7

local function DrawBell()
  if not bell then return end
  local n = O.Unread()
  bell.pip:SetShown(n > 0)
  bell.count:SetText(n > 0 and (n > 9 and "9+" or n) or "")
  bell.glow:SetAlpha(n > 0 and 0.55 or 0)
  bell.tex:SetDesaturated(false)
  bell.tex:SetAlpha(n > 0 and 1 or 0.82)
  if not list or not list:IsShown() then return end
  local all = O.DB().bell
  list.at = math.max(0, math.min(list.at or 0, #all - LIST))
  for i, f in ipairs(list.rows) do
    local b = all[i + list.at]
    f:SetShown(b ~= nil)
    f.b = b
    if b then
      f.icon.tex:SetTexture(b.icon)
      f.text:SetText(b.text)
      f.text:SetTextColor(unpack(b.new and BONE or DIM))
      f.when:SetText(date("%b %d %H:%M", b.at))
      f:Lit(b.new or false)
    end
  end
  list.none:SetShown(#all == 0)
end

local function BuildList()
  list = CreateFrame("Frame", "AshenBannerBellList", UIParent)
  list:SetSize(352, 392)
  list:SetFrameStrata("DIALOG")
  list:SetClampedToScreen(true)
  list:EnableMouse(true)
  table.insert(UISpecialFrames, "AshenBannerBellList")
  local solid = K.Tex(list, K.WHITE, "BACKGROUND", { 0.035, 0.024, 0.02 }, 0.96)
  solid:SetPoint("TOPLEFT", 4, -4)
  solid:SetPoint("BOTTOMRIGHT", -4, 4)
  local plate = K.Plate(list, "panel", "BORDER")
  plate:SetAllPoints()
  local head = K.Heading(list, "News", 16, -14, 320, true)
  list.rows = {}
  for i = 1, LIST do
    local f = CreateFrame("Button", nil, list)
    f:SetSize(324, 40)
    f:SetPoint("TOPLEFT", 14, -46 - (i - 1) * 42)
    K.Row(f)
    local hover = K.Tex(f, ART .. "fade", "HIGHLIGHT", GOLD, 0.16)
    hover:SetAllPoints()
    f.icon = K.Icon(f, 28)
    f.icon:SetPoint("LEFT", 6, 0)
    f.text = K.Text(f, "GameFontHighlightSmall", BONE, "LEFT", 276)
    f.text:SetPoint("TOPLEFT", 42, -5)
    f.text:SetWordWrap(true)
    f.text:SetMaxLines(2)
    f.when = K.Text(f, "GameFontHighlightSmall", GREY, "RIGHT", 90)
    f.when:SetPoint("BOTTOMRIGHT", -8, 3)
    f:SetScript("OnClick", function()
      if not f.b then return end
      local b = f.b
      if b.craft then
        -- Stays new until the scan is really done
        if C.Open(b.craft) then list:Hide() end
        return
      end
      b.new = nil
      list:Hide()
      if b.join then L.InviteBox(b.join)
      elseif b.page then
        if not AshenBannerWindow:IsShown() then L.ToggleWindow() end
        L.OpenPage(b.page)
      elseif b.order and O.DB().list[b.order] then L.ShowOrder(b.order)
      else
        if not AshenBannerWindow:IsShown() then L.ToggleWindow() end
        L.OpenPage("orders")
      end
      L.Fire("BELL")
    end)
    list.rows[i] = f
  end
  list.none = K.Text(list, "GameFontHighlight", DIM, "CENTER", 300)
  list.none:SetPoint("TOP", 0, -170)
  list.none:SetText("Nothing new.")
  local read = K.Button(list, 100, 28, "Mark read", O.ReadAll)
  read:SetPoint("BOTTOMLEFT", 16, 14)
  local clear = K.Button(list, 86, 28, "Clear", O.ClearBell)
  clear:SetPoint("BOTTOMLEFT", 128, 14)
  local open = K.Button(list, 110, 28, "Open orders", function()
    list:Hide()
    if not AshenBannerWindow:IsShown() then L.ToggleWindow() end
    L.OpenPage("orders")
  end)
  open:SetPoint("BOTTOMRIGHT", -16, 14)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(_, by)
    list.at = (list.at or 0) - by
    DrawBell()
  end)
  list:Hide()
end

local function ToggleList()
  if not list then BuildList() end
  if list:IsShown() then return list:Hide() end
  -- Open toward the middle of the screen
  local x, y = bell:GetCenter()
  local w, h = UIParent:GetWidth(), UIParent:GetHeight()
  local right, top = (x or 0) > w / 2, (y or 0) > h / 2
  list:ClearAllPoints()
  list:SetPoint((top and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT"), bell, (top and "BOTTOM" or "TOP") .. (right and "RIGHT" or "LEFT"), 0, top and -6 or 6)
  list.at = 0
  list:Show()
  DrawBell()
end

function L.BuildBell()
  if bell then return end
  local ui = L.EnsureDB().ui or {}
  L.EnsureDB().ui = ui
  bell = CreateFrame("Button", "AshenBannerBell", UIParent)
  bell:SetSize(52, 52)
  bell:SetFrameStrata("MEDIUM")
  bell:SetMovable(true)
  bell:SetClampedToScreen(true)
  bell:RegisterForDrag("LeftButton")
  bell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  -- It hangs just off the lower left of the minimap until it's moved
  local free, moving = false, false
  local function Home()
    bell:ClearAllPoints()
    if ui.bellPoint then return bell:SetPoint(ui.bellPoint, UIParent, ui.bellPoint, ui.bellX, ui.bellY) end
    if not Minimap then return bell:SetPoint("TOPRIGHT", -300, -160) end
    local k = Minimap:GetEffectiveScale() / bell:GetEffectiveScale()
    bell:SetPoint("CENTER", Minimap, "CENTER", -0.59 * Minimap:GetWidth() * k, -0.465 * Minimap:GetHeight() * k)
  end
  Home()
  bell:SetScript("OnDragStart", function()
    if not free then return end
    moving = true
    GameTooltip:Hide()
    bell:StartMoving()
  end)
  bell:SetScript("OnDragStop", function()
    if not moving then return end
    moving = false
    bell:StopMovingOrSizing()
    local point, _, _, x, y = bell:GetPoint()
    ui.bellPoint, ui.bellX, ui.bellY = point, x, y
  end)
  bell.glow = K.Tex(bell, ART .. "glow", "BACKGROUND", { 1, 0.45, 0.14 })
  bell.glow:SetBlendMode("ADD")
  bell.glow:SetSize(92, 92)
  bell.glow:SetPoint("CENTER")
  bell.tex = K.Tex(bell, ART .. "bell", "ARTWORK")
  bell.tex:SetSize(48, 48)
  bell.tex:SetPoint("CENTER")
  local hover = K.Tex(bell, ART .. "bell", "HIGHLIGHT", { 1, 0.7, 0.4 }, 0.35)
  hover:SetBlendMode("ADD")
  hover:SetSize(48, 48)
  hover:SetPoint("CENTER")
  -- Shown while it's unlocked
  bell.free = K.Tex(bell, ART .. "ring", "BACKGROUND", { 1, 0.66, 0.30 })
  bell.free:SetBlendMode("ADD")
  bell.free:SetSize(74, 74)
  bell.free:SetPoint("CENTER")
  bell.free:SetShown(false)
  bell.pip = K.Tex(bell, ART .. "dot", "OVERLAY", { 0.86, 0.20, 0.08 })
  bell.pip:SetSize(20, 20)
  bell.pip:SetPoint("TOPRIGHT", 0, 0)
  local over = CreateFrame("Frame", nil, bell)
  over:SetAllPoints()
  bell.count = K.Text(over, "GameFontNormalSmall", { 1, 1, 1 }, "CENTER", 24)
  bell.count:SetPoint("CENTER", bell.pip, "CENTER", 0, 0)
  K.Tip(bell, function(tip)
    local n, open, can = O.Unread(), O.Counts()
    tip:AddLine("The Bell", 0.85, 0.64, 0.29)
    tip:AddLine(n > 0 and n .. " new" or "Nothing new", 1, 1, 1)
    tip:AddLine(open .. " open orders, " .. can .. " you can make", 0.7, 0.64, 0.57)
    if free then
      tip:AddLine("Unlocked. Drag it anywhere, then right-click to lock it.", 1, 0.66, 0.30)
      tip:AddLine("Shift-right-click puts it back by the minimap.", 0.5, 0.46, 0.42)
    else tip:AddLine("Click for news. Right-click to unlock and move it.", 0.5, 0.46, 0.42) end
  end)
  bell:SetScript("OnClick", function(_, button)
    GameTooltip:Hide()
    if button == "RightButton" then
      if free and IsShiftKeyDown() then
        ui.bellPoint, ui.bellX, ui.bellY = nil, nil, nil
        return Home()
      end
      free = not free
      bell.free:SetShown(free)
      return L.Print(free and "The bell is unlocked. Drag it where you want it, then right-click it to lock it." or "The bell is locked in place.")
    end
    ToggleList()
  end)
  -- It swings when it rings, then settles.
  bell:SetScript("OnUpdate", function(_, elapsed)
    if swing <= 0 then return end
    swing = math.max(0, swing - elapsed)
    bell.tex:SetRotation(math.sin((2.4 - swing) * 13) * 0.34 * (swing / 2.4) ^ 1.4)
  end)
  bell:SetShown(not ui.hideBell)
  DrawBell()
end

function L.ToggleBell()
  local ui = L.EnsureDB().ui
  ui.hideBell = not ui.hideBell or nil
  bell:SetShown(not ui.hideBell)
  if list then list:Hide() end
  L.Print(ui.hideBell and "The bell is hidden. /ashen bell brings it back." or "The bell is showing.")
end

L.On("BELL", function(rang)
  if rang and bell and bell:IsShown() then
    if swing <= 0 and not UnitAffectingCombat("player") then pcall(PlaySound, 3175) end
    swing = 2.4
  end
  DrawBell()
end)
