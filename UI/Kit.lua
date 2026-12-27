-- The Ashen Banner (WoW: Forever): shared drawing pieces.

local L = LeafVE
local K = {}
L.Kit = K
K.ART = "Interface\\AddOns\\AshenBanner\\Art\\"
K.WHITE = "Interface\\Buttons\\WHITE8X8"
K.GOLD, K.EMBER, K.DIM, K.BONE = { 0.91, 0.71, 0.38 }, { 0.86, 0.33, 0.12 }, { 0.70, 0.64, 0.57 }, { 0.93, 0.90, 0.85 }
K.STEEL = { 0.42, 0.62, 0.80 }
K.EARTH = { 0.17, 0.125, 0.095 }
-- Where the ember came from: login, guild activity, shoutouts.
K.PARTS = { K.GOLD, K.EMBER, K.STEEL }

-- Pictures on the same layer have no promised order: a backdrop can cover the
-- panels on it after one reload and not the next. So each one made gets its own
-- step, first at the back. On the text's layer they all stay behind the text.
local steps = setmetatable({}, { __mode = "k" })
function K.Tex(parent, file, layer, color, a)
  layer = layer or "ARTWORK"
  local of = steps[parent] or {}
  steps[parent] = of
  local step = math.min(of[layer] or -8, layer == "OVERLAY" and -1 or 7)
  of[layer] = step + 1
  local t = parent:CreateTexture(nil, layer, nil, step)
  if file then t:SetTexture(file) end
  if color then t:SetVertexColor(color[1], color[2], color[3], a or 1) end
  return t
end

-- Two faces: carved capitals for headings, menu and buttons, and a plain one
-- for names and everything that's read. If a file is missing, the game's own
-- font stays.
local BANNER, TEXT = "Interface\\AddOns\\AshenBanner\\Fonts\\Title.ttf", "Interface\\AddOns\\AshenBanner\\Fonts\\Read.ttf"
local FACES = {
  GameFontHighlight = { TEXT, 14 }, GameFontHighlightSmall = { TEXT, 12 },
  GameFontNormal = { TEXT, 14 }, GameFontNormalLarge = { BANNER, 15 }, GameFontNormalSmall = { TEXT, 12 },
}
-- Dresses a text or an edit box.
function K.Face(t, font, size)
  local f = FACES[font]
  t.face, t.faceSize = f[1], size or f[2]
  t:SetFontObject(_G[font])
  if t:SetFont(f[1], size or f[2], "") == false then
    t.faceSize = nil
    t:SetFontObject(_G[font])
  end
  t:SetShadowColor(0, 0, 0, 1)
  t:SetShadowOffset(1, -1)
end

-- A one-line text that has a width never gets cut off: when its words are too
-- long for the space, the letters get a little smaller until they fit.
local fits = setmetatable({}, { __mode = "k" })
local function Fit(t)
  local room = not t.wraps and t:GetWidth() or 0
  room = room - 1
  if room <= 0 or not t.GetUnboundedStringWidth or not t.faceSize then return end
  if t.small then t:SetFont(t.face, t.faceSize, "") end
  t.small = nil
  local wide = t:GetUnboundedStringWidth()
  if LeafVE.Secret(wide) or wide <= room then return end
  local size = t.faceSize
  repeat
    size = size - 0.5
    t:SetFont(t.face, size, "")
    wide = t:GetUnboundedStringWidth()
  until wide <= room or size <= t.faceSize * 0.72
  t.small = true
end

-- The game loads a font the first time it's drawn, and until then it can't tell
-- how wide words are. So everything is measured again shortly after.
function K.Refit() for t in pairs(fits) do Fit(t) end end

function K.Text(parent, font, color, justify, width)
  font = font or "GameFontHighlight"
  local t = parent:CreateFontString(nil, "OVERLAY", font)
  K.Face(t, font)
  color = color or K.BONE
  t:SetTextColor(color[1], color[2], color[3])
  t:SetJustifyH(justify or "LEFT")
  t:SetWordWrap(false)
  if width then
    t:SetWidth(width)
    fits[t] = true
    local Set, Wrap = t.SetText, t.SetWordWrap
    function t:SetText(text)
      local room = self:GetWidth()
      if text ~= nil and self.said == text and self.room == room then return end
      self.said, self.room = text, room
      Set(self, text)
      Fit(self)
    end
    function t:SetWordWrap(yes)
      self.wraps = yes
      Wrap(self, yes)
    end
  end
  return t
end

function K.Title(parent, size, justify, width)
  local t = K.Text(parent, "GameFontNormalLarge", K.GOLD, justify, width)
  K.Face(t, "GameFontNormalLarge", size * 0.94)
  return t
end

function K.ClassColor(class)
  local c = class and (C_ClassColor and C_ClassColor.GetClassColor(class) or RAID_CLASS_COLORS[class])
  if c then return c.r, c.g, c.b end
  return unpack(K.BONE)
end

function K.ClassIcon(tex, class)
  local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
  tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
  if c then tex:SetTexCoord(unpack(c)) end
  tex:SetShown(class ~= nil)
end

-- A bar that can be split into coloured parts.
function K.Bar(parent, w, h, parts)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  local edge = K.Tex(f, K.WHITE, "BACKGROUND", { 0.40, 0.28, 0.15 }, 0.55)
  edge:SetAllPoints()
  local bg = K.Tex(f, K.WHITE, "BORDER", { 0.03, 0.02, 0.02 }, 0.95)
  bg:SetPoint("TOPLEFT", 1, -1)
  bg:SetPoint("BOTTOMRIGHT", -1, 1)
  f.fills = {}
  for i = 1, parts or 1 do
    local t = K.Tex(f, K.ART .. "bar", "ARTWORK", parts and K.PARTS[i] or K.EMBER)
    t:SetHeight(h - 2)
    f.fills[i] = t
  end
  -- Each value is a share of the full width, 0 to 1.
  function f:Set(...)
    local x = 1
    for i, t in ipairs(f.fills) do
      local part = math.max(0, math.min(1, (select(i, ...)) or 0))
      local wide = (w - 2) * part
      t:SetShown(wide >= 0.5)
      if wide >= 0.5 then
        t:SetPoint("TOPLEFT", x, -1)
        t:SetWidth(wide)
        x = x + wide
      end
    end
  end
  return f
end

function K.Button(parent, w, h, label, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h)
  b.art = K.Tex(b, K.ART .. "button", "BACKGROUND")
  b.art:SetAllPoints()
  b.label = K.Text(b, "GameFontNormal", K.GOLD, "CENTER")
  K.Face(b.label, "GameFontNormalLarge", 12)
  b.label:SetPoint("CENTER", 0, 1)
  b.label:SetText(label)
  b:SetScript("OnEnter", function() b.art:SetTexture(K.ART .. "button_hover") end)
  b:SetScript("OnLeave", function() b.art:SetTexture(K.ART .. "button") end)
  b:SetScript("OnMouseDown", function() b.art:SetTexture(K.ART .. "button_down") end)
  b:SetScript("OnMouseUp", function() b.art:SetTexture(K.ART .. "button") end)
  b:SetScript("OnClick", onClick)
  return b
end

-- An icon set in a forged socket, bronze or tinted by rarity.
function K.Icon(parent, size, button)
  local f = CreateFrame(button and "Button" or "Frame", nil, parent)
  f:SetSize(size, size)
  local gap = K.Tex(f, K.WHITE, "BACKGROUND", { 0.02, 0.015, 0.012 })
  local e = math.max(1, math.floor(size * 0.055 + 0.5))
  gap:SetPoint("TOPLEFT", e, -e)
  gap:SetPoint("BOTTOMRIGHT", -e, e)
  f.edge = K.Tex(f, K.ART .. "socket", "OVERLAY", { 0.80, 0.56, 0.30 })
  f.edge:SetAllPoints()
  f.tex = K.Tex(f, nil, "ARTWORK")
  f.tex:SetPoint("TOPLEFT", e + 1, -e - 1)
  f.tex:SetPoint("BOTTOMRIGHT", -e - 1, e + 1)
  f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  return f
end

-- A heading with an ornamental rule beneath it.
function K.Heading(parent, text, x, y, w, center)
  local t = K.Title(parent, 15, center and "CENTER" or "LEFT", w)
  t:SetPoint("TOPLEFT", x, y)
  t:SetText(text)
  local rule = K.Tex(parent, K.ART .. "divider", "ARTWORK")
  rule:SetSize(w, 10)
  rule:SetPoint("TOPLEFT", x, y - 17)
  t.rule = rule
  return t
end

-- A hairline that fades at both ends, in place of boxes around rows.
function K.Line(parent, x, y, w, a)
  local t = K.Tex(parent, K.ART .. "hair", "BACKGROUND", { 0.80, 0.56, 0.30 }, a or 0.28)
  t:SetSize(w, 3)
  t:SetPoint("TOPLEFT", x, y)
  return t
end

-- Swings from its top end like something heavy. The texture itself stays put and
-- only what it shows is turned: the game rounds the edges of a turning texture
-- to whole pixels, which makes small swings jump.
function K.Sway(frame, tex, w, h, degrees, seconds)
  if tex.SetSnapToPixelGrid then
    tex:SetSnapToPixelGrid(false)
    tex:SetTexelSnappingBias(0)
  end
  local most, turn, t = math.rad(degrees), 2 * math.pi / seconds, math.random() * 60
  local function At(x, y, c, s) return 0.5 + (x * c - y * s) / w, (x * s + y * c) / h end
  frame:HookScript("OnUpdate", function(_, elapsed)
    t = t + elapsed
    -- Two slow waves that never line up, so it doesn't look like a loop
    local a = most * (0.78 * math.sin(t * turn) + 0.22 * math.sin(t * turn * 0.37 + 1.3))
    local c, s = math.cos(a), math.sin(a)
    local ax, ay = At(-w / 2, 0, c, s)
    local bx, by = At(-w / 2, h, c, s)
    local dx, dy = At(w / 2, 0, c, s)
    local ex, ey = At(w / 2, h, c, s)
    tex:SetTexCoord(ax, ay, bx, by, dx, dy, ex, ey)
  end)
end

-- A pool of warm light, kept for the star of each page.
function K.Glow(parent, w, h, a)
  local t = K.Tex(parent, K.ART .. "glow", "BACKGROUND", { 1, 0.40, 0.12 }, a or 0.4)
  t:SetBlendMode("ADD")
  t:SetSize(w, h)
  return t
end

-- Forged plates. Their corners and edges keep their size however large the
-- plate is, so one piece of art fits everything.
local MARGIN = { tab = 11, tab_lit = 11, row = 8, row_lit = 8, panel = 26 }
function K.Plate(parent, art, layer, a)
  local t = K.Tex(parent, K.ART .. art, layer or "BACKGROUND", { 1, 1, 1 }, a or 1)
  local m = MARGIN[art]
  if t.SetTextureSliceMargins then t:SetTextureSliceMargins(m, m, m, m) end
  return t
end

-- A plate behind one row. The lit one is shown with f:Lit(true).
function K.Row(f)
  local off, on = K.Plate(f, "row"), K.Plate(f, "row_lit")
  off:SetAllPoints()
  on:SetAllPoints()
  on:SetShown(false)
  function f:Lit(yes)
    on:SetShown(yes and true or false)
    off:SetShown(not yes)
  end
  return f
end

function K.TabPlate(f)
  local off, on = K.Plate(f, "tab"), K.Plate(f, "tab_lit")
  off:SetAllPoints()
  on:SetAllPoints()
  on:SetShown(false)
  function f:Lit(yes)
    on:SetShown(yes and true or false)
    off:SetShown(not yes)
  end
  return f
end

function K.Tab(parent, w, h, text, onClick)
  local b = K.TabPlate(CreateFrame("Button", nil, parent))
  b:SetSize(w, h)
  local hover = K.Tex(b, K.ART .. "glow", "HIGHLIGHT", K.GOLD, 0.30)
  hover:SetAllPoints()
  b.label = K.Text(b, "GameFontHighlight", K.DIM, "CENTER", w - 8)
  b.label:SetPoint("CENTER", 0, 0)
  b.label:SetText(text)
  b:SetScript("OnClick", onClick)
  local lit = b.Lit
  function b:Lit(yes)
    lit(b, yes)
    b.label:SetTextColor(unpack(yes and K.GOLD or K.DIM))
  end
  return b
end

function K.Panel(parent, x, y, w, h, a)
  local t = K.Plate(parent, "panel", "BACKGROUND", a)
  t:SetSize(w, h)
  t:SetPoint("TOPLEFT", x, y)
  return t
end

-- Whispers are written in our own box. Typing into the game's chat line from an
-- addon can make it refuse protected commands such as /ginvite afterwards.
function K.Whisper(name) L.WhisperBox(name) end

function K.Tip(frame, fill)
  frame:SetScript("OnEnter", function()
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    fill(GameTooltip)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function K.Num(n)
  local s = L.Amount(n)
  while true do
    local t, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
    s = t
    if k == 0 then return s end
  end
end

-- Draw a badge icon with its rarity border; locked ones are grey.
function K.SetBadge(f, def, have)
  f.def, f.have = def, have
  local q = L.Badges.QUALITY[def.quality]
  f.tex:SetTexture(def.icon)
  f.tex:SetDesaturated(not have)
  f.tex:SetAlpha(have and 1 or 0.55)
  if have then f.edge:SetVertexColor(q[2], q[3], q[4], 1) else f.edge:SetVertexColor(0.42, 0.36, 0.31, 1) end
end

function K.BadgeTip(f, mine)
  K.Tip(f, function(tip)
    local own = mine
    local def = f.def
    if not def then return end
    if f.own ~= nil then own = f.own end
    local q = L.Badges.QUALITY[def.quality]
    tip:AddLine(def.name, q[2], q[3], q[4])
    tip:AddLine(q[1] .. " badge", 0.6, 0.55, 0.5)
    tip:AddLine(def.text or def.track.what .. ": " .. K.Num(def.goal), 1, 1, 1)
    if f.have then tip:AddLine("Received " .. date("%B %d, %Y", f.have), 0.9, 0.7, 0.38)
    elseif own and def.count == "grew" then
      tip:AddLine(L.Ach.Grew() and "On track: level " .. UnitLevel("player") .. " of 60" or "The addon has no record of you here at 15 or below. An officer can vouch for you.", 0.6, 0.55, 0.5, true)
    elseif own then tip:AddLine("You have " .. K.Num(math.floor(L.Badges.Count(def.track.key))), 0.6, 0.55, 0.5) end
    if own and f.have then tip:AddLine("Click to pin it to your Dossier", 0.4, 0.8, 0.4) end
  end)
end

-------------------------------------------------
-- Movement: drifting embers, a breathing crest, flames
-------------------------------------------------
function K.Pulse(tex, low, high, seconds)
  local g = tex:CreateAnimationGroup()
  g:SetLooping("BOUNCE")
  local a = g:CreateAnimation("Alpha")
  a:SetFromAlpha(low)
  a:SetToAlpha(high)
  a:SetDuration(seconds)
  a:SetSmoothing("IN_OUT")
  g:Play()
end

function K.Embers(parent, count, w, h)
  for i = 1, count do
    local size = 3 + math.random() * 5
    local t = K.Tex(parent, K.ART .. "spark", "OVERLAY", i % 3 == 0 and K.GOLD or { 1, 0.42, 0.12 })
    t:SetBlendMode("ADD")
    t:SetSize(size, size)
    t:SetPoint("BOTTOMLEFT", 40 + math.random() * (w - 80), 34 + math.random() * 60)
    t:SetAlpha(0)
    local g = t:CreateAnimationGroup()
    g:SetLooping("REPEAT")
    local long = 6 + math.random() * 7
    local wait = math.random() * 8
    local move = g:CreateAnimation("Translation")
    move:SetOffset(-50 + math.random() * 100, h * (0.35 + math.random() * 0.5))
    move:SetDuration(long)
    move:SetStartDelay(wait)
    local show = g:CreateAnimation("Alpha")
    show:SetFromAlpha(0)
    show:SetToAlpha(0.85)
    show:SetDuration(long * 0.25)
    show:SetStartDelay(wait)
    local hide = g:CreateAnimation("Alpha")
    hide:SetFromAlpha(0.85)
    hide:SetToAlpha(0)
    hide:SetDuration(long * 0.7)
    hide:SetStartDelay(wait + long * 0.3)
    g:Play()
  end
end

-- A sheet of fire: 64 frames of a fluid simulation in 8 rows of 8. Two
-- neighbouring frames are blended on every screen refresh, so it stays smooth
-- at a slow, heavy burn. Runs only while its parent can be seen.
K.FIRE_RATE = 11.5
-- "wall" is a second sheet, wide and low, whose sides join up so it can be
-- laid end to end.
K.FIRES = { blaze = { 8, 8 }, wall = { 4, 16 } }
function K.Fire(parent, w, h, layer, start, sheet, flip)
  sheet = sheet or "blaze"
  local cols, rows = unpack(K.FIRES[sheet])
  local f = { level = 1, heat = 1, rate = K.FIRE_RATE }
  f.now, f.nxt = K.Tex(parent, K.ART .. sheet, layer), K.Tex(parent, K.ART .. sheet, layer)
  for _, t in ipairs({ f.now, f.nxt }) do
    t:SetBlendMode("ADD")
    t:SetSize(w, h)
  end
  local at, shown = start or math.random() * 64, -1
  local function Cell(t, n)
    local col, row = n % cols, math.floor(n / cols)
    local a, b = col / cols, (col + 1) / cols
    if flip then a, b = b, a end
    t:SetTexCoord(a, b, row / rows, (row + 1) / rows)
  end
  function f:SetPoint(...)
    self.now:SetPoint(...)
    self.nxt:SetPoint(...)
  end
  function f:Step(elapsed)
    at = (at + elapsed * self.rate) % 64
    local n = math.floor(at)
    if n ~= shown then
      shown = n
      Cell(self.now, n)
      Cell(self.nxt, (n + 1) % 64)
    end
    -- Dim fire is red fire
    local heat = self.heat * math.min(1, self.level)
    if heat ~= self.shownHeat then
      self.shownHeat = heat
      self.now:SetVertexColor(1, 0.34 + 0.66 * heat, 0.14 + 0.86 * heat, 1)
      self.nxt:SetVertexColor(1, 0.34 + 0.66 * heat, 0.14 + 0.86 * heat, 1)
    end
    self.now:SetAlpha((1 - (at - n)) * self.level)
    self.nxt:SetAlpha((at - n) * self.level)
  end
  f:Step(0)
  parent:HookScript("OnUpdate", function(_, elapsed) f:Step(elapsed) end)
  return f
end

-- The fire behind the guild banner, with a warm light that breathes under it.
function K.Blaze(parent, w, h, x, y)
  local light = K.Tex(parent, K.ART .. "glow", "BORDER", { 1, 0.36, 0.10 })
  light:SetBlendMode("ADD")
  light:SetSize(w * 1.05, h * 1.05)
  light:SetPoint("TOPLEFT", x - w * 0.025, y)
  local fire = K.Fire(parent, w, h, "BORDER")
  fire:SetPoint("BOTTOM", parent, "TOPLEFT", x + w / 2, y - h)
  -- It grows and shrinks smoothly, and flares when something feeds it.
  local size, goal, flare = 1, 1, 0
  function fire:Grow(share, now)
    goal = 0.20 + 0.80 * math.max(0, math.min(1, share))
    if now then size = goal end
  end
  function fire:Flare() flare = 1 end
  parent:HookScript("OnUpdate", function(_, elapsed)
    local t = GetTime()
    size = size + (goal - size) * math.min(1, elapsed * 0.8)
    flare = math.max(0, flare - elapsed / 2.5)
    local s = math.min(1, size + 0.30 * flare)
    if s ~= fire.size then
      fire.size, fire.level = s, 0.45 + 0.55 * s
      fire.now:SetSize(w * (0.86 + 0.14 * s), h * s)
      fire.nxt:SetSize(w * (0.86 + 0.14 * s), h * s)
    end
    light:SetAlpha((0.32 + 0.05 * math.sin(t * 1.7) + 0.04 * math.sin(t * 4.3)) * (0.5 + 0.5 * s) + 0.25 * flare)
  end)
  return fire
end

-- Eight-frame flame. Runs only while its frame can be seen.
function K.Flame(parent, size, a)
  local t = K.Tex(parent, K.ART .. "fire", "ARTWORK", nil)
  t:SetBlendMode("ADD")
  t:SetSize(size, size)
  t:SetAlpha(a or 1)
  local frame = math.random(0, 7)
  t:SetTexCoord(frame / 8, (frame + 1) / 8, 0, 1)
  local due = 0
  parent:HookScript("OnUpdate", function(_, elapsed)
    due = due - elapsed
    if due > 0 then return end
    due = 0.08
    frame = (frame + 1) % 8
    t:SetTexCoord(frame / 8, (frame + 1) / 8, 0, 1)
  end)
  return t
end
