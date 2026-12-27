-- The Ashen Banner (WoW: Forever): the Banner Dossier.

local L = LeafVE
local K = L.Kit
local GOLD, DIM, BONE = K.GOLD, K.DIM, K.BONE
local f

local function SaveNote()
  if L.SamePlayer(f.who, L.Me()) then L.Extras.SetNote(f.note:GetText()) end
end

function L.BuildDossier(win)
  f = CreateFrame("Frame", nil, win)
  f:SetSize(452, 652)
  f:SetPoint("TOPLEFT", 720, -36)
  local art = K.Tex(f, K.ART .. "dossier", "BACKGROUND")
  -- The scene fills its column, from the forged rail to the great frame.
  art:SetSize(504, 690)
  art:SetPoint("TOPLEFT", -14, 21)

  K.Heading(f, "Banner Dossier", 126, -6, 200, true)
  f.name = K.Title(f, 26, "CENTER", 320)
  f.name:SetPoint("TOP", 0, -30)
  f.sub = K.Text(f, "GameFontHighlight", { 0.86, 0.78, 0.68 }, "CENTER", 300)
  f.sub:SetPoint("TOP", 0, -56)

  -- The hero, standing before the burning horizon
  f.icon = K.Tex(f, nil, "ARTWORK")
  f.icon:SetSize(92, 92)
  f.icon:SetPoint("TOP", 0, -166)
  f.model = CreateFrame("PlayerModel", nil, f)
  f.model:SetSize(160, 222)
  f.model:SetPoint("TOP", 0, -96)
  local over = CreateFrame("Frame", nil, f)
  over:SetAllPoints()
  over:SetFrameLevel(f.model:GetFrameLevel() + 2)
  local arch = K.Tex(over, K.ART .. "portrait_frame", "ARTWORK")
  arch:SetSize(194, 262)
  arch:SetPoint("TOP", 0, -75)
  -- Chains: the note and the numbers hang from them, the portrait is bound
  local iron = CreateFrame("Frame", nil, f)
  iron:SetAllPoints()
  iron:SetFrameLevel(f.model:GetFrameLevel() + 3)
  local chains = K.Tex(iron, K.ART .. "chains", "OVERLAY")
  chains:SetSize(480, 423)
  chains:SetPoint("TOPLEFT", -14, 51)
  -- Two open shackles, still swinging
  for i, x in ipairs({ 14, 406 }) do
    local s = K.Tex(iron, K.ART .. "shackle", "ARTWORK")
    s:SetSize(30, 68)
    s:SetPoint("TOPLEFT", x, -302)
    K.Sway(iron, s, 30, 68, i == 1 and 2.6 or 2.1, i == 1 and 5.2 or 6.1)
  end

  -- Their note on the left, their numbers on the right, in matching panels.
  -- Your own note can be written on.
  K.Panel(f, 1, -122, 122, 184)
  K.Panel(f, 329, -122, 122, 184)
  local head = K.Text(f, "GameFontNormal", GOLD, "CENTER", 110)
  head:SetPoint("TOPLEFT", 7, -137)
  K.Face(head, "GameFontNormalLarge", 12)
  head:SetText("Player Note")
  K.Line(f, 15, -154, 94)
  f.note = CreateFrame("EditBox", nil, f)
  f.note:SetSize(96, 98)
  f.note:SetPoint("TOPLEFT", 15, -162)
  f.note:SetMultiLine(true)
  f.note:SetAutoFocus(false)
  f.note:SetMaxLetters(L.Extras.NOTE_MAX)
  K.Face(f.note, "GameFontHighlightSmall")
  f.note:SetTextColor(unpack(BONE))
  f.note:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  f.note:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  f.note:SetScript("OnEditFocusLost", SaveNote)
  f.hint = K.Text(f, "GameFontHighlightSmall", DIM, "CENTER", 92)
  f.hint:SetPoint("TOPLEFT", 16, -166)
  f.hint:SetWordWrap(true)
  f.save = K.Button(f, 84, 22, "Save", function() f.note:ClearFocus() end)
  K.Face(f.save.label, "GameFontNormalLarge", 11)
  f.save:SetPoint("TOPLEFT", 20, -274)

  -- Their numbers, on the open side of the scene
  f.stats = {}
  for i = 1, 3 do
    local y = -132 - (i - 1) * 56
    local v = K.Title(f, i == 1 and 28 or 22, "CENTER", 112)
    v:SetPoint("TOPLEFT", 334, y - (i == 1 and 2 or 6))
    local t = K.Text(f, "GameFontHighlightSmall", DIM, "CENTER", 114)
    t:SetPoint("TOPLEFT", 333, y - 33)
    if i > 1 then K.Line(f, 345, y + 2, 90) end
    f.stats[i] = { value = v, label = t }
  end

  f.plate = K.Title(f, 19, "CENTER", 260)
  f.plate:SetPoint("TOP", 0, -341)
  local under = K.Tex(f, K.ART .. "divider", "ARTWORK")
  under:SetSize(220, 9)
  under:SetPoint("TOP", 0, -361)
  -- Your own title opens the titles page.
  f.plateButton = CreateFrame("Button", nil, f)
  f.plateButton:SetSize(200, 30)
  f.plateButton:SetPoint("TOP", 0, -334)
  local lit = K.Tex(f.plateButton, K.ART .. "glow", "HIGHLIGHT", GOLD, 0.35)
  lit:SetAllPoints()
  f.plateButton:SetScript("OnClick", function() L.OpenPage("titles") end)
  K.Tip(f.plateButton, function(tip)
    tip:AddLine("Your title", 0.85, 0.64, 0.29)
    tip:AddLine("Click to choose one you've earned.", 1, 1, 1)
  end)

  K.Panel(f, -3, -374, 458, 91)
  K.Heading(f, "Badges", 8, -384, 436)
  f.badgeCount = K.Text(f, "GameFontHighlightSmall", DIM, "RIGHT", 170)
  f.badgeCount:SetPoint("TOPRIGHT", -10, -387)
  f.badges = {}
  for i = 1, 9 do
    local b = K.Icon(f, 43, true)
    b:SetPoint("TOPLEFT", 9 + (i - 1) * 48.8, -413)
    K.BadgeTip(b)
    f.badges[i] = b
  end

  K.Heading(f, "Achievements", 8, -466, 436)
  f.points = K.Text(f, "GameFontHighlightSmall", GOLD, "RIGHT", 200)
  f.points:SetPoint("TOPRIGHT", -10, -469)
  f.ach = {}
  for i = 1, 4 do
    local r = CreateFrame("Button", nil, f)
    r:SetSize(436, 29)
    r:SetPoint("TOPLEFT", 8, -492 - (i - 1) * 30)
    K.Row(r)
    local hover = K.Tex(r, K.ART .. "fade", "HIGHLIGHT", GOLD, 0.14)
    hover:SetAllPoints()
    r.icon = K.Icon(r, 25)
    r.icon:SetPoint("LEFT", 3, 0)
    r.name = K.Text(r, "GameFontHighlight", BONE, "LEFT", 250)
    r.name:SetPoint("LEFT", 38, 0)
    r.when = K.Text(r, "GameFontHighlightSmall", DIM, "RIGHT", 100)
    r.when:SetPoint("RIGHT", -48, 0)
    r.pts = K.Text(r, "GameFontNormal", GOLD, "RIGHT", 34)
    r.pts:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnClick", function() if r.def then L.ShowAchievement(r.def) end end)
    f.ach[i] = r
  end

  f.left = K.Button(f, 190, 34, "", function()
    if L.SamePlayer(f.who, L.Me()) then L.OpenPage("badges") else L.Live.Shoutout(f.who) end
  end)
  f.left:SetPoint("TOPLEFT", 28, -615)
  f.right = K.Button(f, 190, 34, "All Achievements", function() L.OpenPage("ach") end)
  f.right:SetPoint("TOPLEFT", 234, -615)
  f.whisper = K.Button(f, 100, 34, "Whisper", function() K.Whisper(f.who) end)
  f.whisper:SetPoint("TOPLEFT", 230, -615)
  f.invite = K.Button(f, 100, 34, "Invite", function() C_PartyInfo.InviteUnit(f.who) end)
  f.invite:SetPoint("TOPLEFT", 332, -615)
  return f
end

-- Unit to show in 3D: this character, or a group member who is close enough.
local function UnitFor(name)
  if L.SamePlayer(name, L.Me()) then return "player" end
  for i = 1, GetNumGroupMembers() or 0 do
    local unit = (IsInRaid() and "raid" or "party") .. i
    local guid = UnitExists(unit) and UnitIsVisible(unit) and UnitGUID(unit)
    local m = guid and not L.Secret(guid) and L.roster.byGuid[guid]
    if m and m.name == name then return unit end
  end
end

function L.DrawDossier(name)
  if not name then return end
  if f.who ~= name then f.note:ClearFocus() end
  f.who = name
  local m = L.Member(name)
  local me = L.SamePlayer(name, L.Me())
  local class = m and m.class or me and select(2, UnitClass("player")) or nil
  f.name:SetText(name)
  f.name:SetTextColor(K.ClassColor(class))
  local nice = class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class) or ""
  local title, points = L.Ach.Summary(name)
  f.sub:SetText("Level " .. (me and UnitLevel("player") or m and m.level or "?") .. " " .. nice)
  local rank = m and m.rank or ""
  f.plate:SetText(title or (rank ~= "" and rank) or "Wanderer")
  f.plateButton:SetShown(me)

  local unit = UnitFor(name)
  f.model:SetShown(unit ~= nil)
  K.ClassIcon(f.icon, unit == nil and class or nil)
  if unit and f.posed ~= name .. unit then
    f.model:SetUnit(unit)
    if f.model.SetCamDistanceScale then f.model:SetCamDistanceScale(0.85) end
    f.posed = name .. unit
  elseif not unit then
    f.posed = nil
  end

  local week, place, life = 0, nil, 0
  for i, r in ipairs(L.Live.Rows("week")) do if r.name == name then week, place = r.total, i end end
  for _, r in ipairs(L.Live.Rows("life")) do if r.name == name then life = r.total end end
  local numbers = { { K.Num(week), place and "this week, #" .. place or "this week" }, { K.Num(life), "all time" },
    { K.Num(points), "achievement points" } }
  for i, n in ipairs(numbers) do
    f.stats[i].value:SetText(n[1])
    f.stats[i].label:SetText(n[2])
  end

  local note = L.Extras.Note(name)
  if not f.note:HasFocus() then f.note:SetText(note) end
  f.note:EnableMouse(me)
  f.save:SetShown(me)
  f.hint:SetShown(note == "" and not f.note:HasFocus())
  f.hint:SetText(me and "Click here to write something for your guildmates." or "No note yet.")

  -- Earned badges first, lit; the next ones to earn fill the rest, unlit.
  local list = L.Badges.Of(name)
  local ahead = L.Badges.Next(name, #f.badges)
  f.badgeCount:SetText(#list .. " of " .. #L.Badges.LIST .. " earned")
  for i, b in ipairs(f.badges) do
    local have, coming = list[i], ahead[i - #list]
    b.own = me
    b:SetShown(have ~= nil or coming ~= nil)
    if have then K.SetBadge(b, have.def, have.at) elseif coming then K.SetBadge(b, coming.def, nil) end
  end

  local latest, count = L.Ach.Latest(name, #f.ach - 1)
  local goals = L.Ach.Next(name, #f.ach)
  f.points:SetText(count .. " of " .. #L.AchData.LIST .. " earned")
  for i, r in ipairs(f.ach) do
    local a, g = latest[i], goals[i - #latest]
    r:SetShown(a ~= nil or g ~= nil)
    local def = a and a.def or g and g.def
    if def then
      r.def = def
      r.icon.tex:SetTexture(def.icon)
      r.icon.tex:SetDesaturated(not a)
      r.icon.tex:SetAlpha(a and 1 or 0.6)
      r.icon.edge:SetVertexColor(unpack(a and { 0.92, 0.64, 0.32 } or { 0.42, 0.36, 0.31 }))
      r.name:SetText(def.name)
      r.name:SetTextColor(unpack(a and BONE or { 0.55, 0.50, 0.45 }))
      r.when:SetText(a and date("%b %d", a.at) or g.own and K.Num(g.have) .. " / " .. K.Num(g.need) or "")
      r.pts:SetText(def.pts > 0 and def.pts or "")
      r.pts:SetTextColor(unpack(a and GOLD or { 0.55, 0.50, 0.45 }))
    end
  end

  local other = m ~= nil and not me
  f.left.label:SetText(me and "All Badges" or "Give Shoutout")
  f.left:SetShown(me or other)
  f.right:SetShown(me or not (m and m.online))
  f.whisper:SetShown(other and m.online)
  f.invite:SetShown(other and m.online)
end
