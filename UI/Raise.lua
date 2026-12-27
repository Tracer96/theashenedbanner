-- The Ashen Banner (WoW: Forever): Raise the Banner.
-- Click a crest banner on the window: the world darkens, fire surges up, and
-- the guild banner climbs out of it to the guild's theme.

local L = LeafVE
local K = L.Kit
local R = {}
L.Raise = R

local SOUND = "Interface\\AddOns\\AshenBanner\\Sound\\"
-- Moments in the theme, in seconds: the horns swell, they come back in full, the
-- melody opens up.
local SWELL, CREST, WORDS = 2.2, 8.2, 12.0
-- The whole theme, listened through: every hit worth answering with how hard it
-- lands, and how loud the music is at each second.
local SCORE = {
  { 8.22, 1.00 }, { 10.63, 0.56 }, { 11.53, 0.39 }, { 13.03, 0.47 }, { 13.63, 0.44 }, { 14.24, 0.39 }, { 14.83, 0.48 }, { 15.41, 0.49 },
  { 16.01, 0.42 }, { 16.92, 0.50 }, { 17.81, 0.41 }, { 20.19, 0.80 }, { 21.11, 0.56 }, { 22.61, 0.55 }, { 23.82, 0.62 }, { 24.41, 0.43 },
  { 25.01, 0.56 }, { 25.91, 0.55 }, { 27.40, 0.49 }, { 28.32, 0.31 }, { 28.91, 0.52 }, { 29.53, 0.40 }, { 30.71, 0.50 }, { 31.63, 0.33 },
  { 32.21, 0.65 }, { 33.41, 0.58 }, { 34.01, 0.52 }, { 34.61, 0.61 }, { 35.51, 0.58 }, { 37.02, 0.50 }, { 38.21, 0.64 }, { 38.82, 0.47 },
  { 41.82, 0.48 }, { 46.62, 0.28 }, { 48.11, 0.25 }, { 51.40, 1.00 }, { 52.32, 0.32 }, { 53.22, 0.33 }, { 53.82, 0.32 }, { 54.72, 0.32 },
  { 56.22, 0.35 }, { 57.12, 0.55 }, { 58.32, 0.48 }, { 60.12, 0.48 }, { 61.00, 0.85 }, { 62.20, 0.63 }, { 62.82, 0.65 }, { 66.34, 0.30 },
  { 70.55, 0.51 }, { 71.79, 1.00 }, { 73.91, 0.67 }, { 75.22, 0.60 }, { 76.59, 0.57 }, { 77.81, 0.63 }, { 78.71, 0.57 }, { 79.59, 0.67 },
  { 80.20, 0.57 }, { 81.11, 0.53 }, { 82.00, 0.80 }, { 82.91, 0.50 }, { 83.80, 0.48 }, { 84.41, 0.57 }, { 85.01, 0.64 }, { 85.62, 0.61 },
  { 86.80, 0.70 }, { 87.70, 0.69 }, { 88.31, 0.71 }, { 89.35, 0.57 }, { 90.71, 0.66 }, { 91.59, 0.61 }, { 92.65, 0.66 }, { 94.01, 1.00 },
  { 94.60, 0.60 }, { 95.21, 0.58 }, { 96.40, 0.73 }, { 97.00, 0.63 }, { 97.61, 0.53 }, { 98.20, 0.60 }, { 99.26, 0.50 }, { 100.31, 0.57 },
  { 101.20, 0.57 }, { 102.25, 0.58 }, { 103.40, 0.62 }, { 104.20, 0.52 }, { 104.82, 0.90 }, { 106.00, 0.69 }, { 107.06, 0.65 }, { 107.94, 0.47 },
  { 109.02, 0.44 },
}
local LOUD = {
  0.48, 0.46, 0.61, 0.77, 0.75, 0.54, 0.28, 0.20, 0.47, 0.73, 0.75, 0.74, 0.78, 0.77, 0.71, 0.67, 0.76, 0.89, 0.72, 0.49,
  0.68, 0.77, 0.49, 0.47, 0.57, 0.79, 0.66, 0.37, 0.47, 0.68, 0.91, 0.76, 0.64, 0.72, 0.77, 0.85, 0.77, 0.75, 0.77, 0.61,
  0.11, 0.00, 0.00, 0.01, 0.02, 0.16, 0.21, 0.17, 0.17, 0.28, 0.35, 0.41, 0.66, 0.70, 0.75, 0.82, 0.80, 0.84, 0.79, 0.87,
  0.96, 0.99, 1.00, 0.90, 0.55, 0.23, 0.06, 0.00, 0.00, 0.00, 0.20, 0.71, 0.87, 0.72, 0.77, 0.95, 0.93, 0.88, 0.79, 0.75,
  0.82, 0.98, 0.99, 0.98, 0.97, 0.96, 0.95, 0.95, 0.96, 0.99, 1.00, 0.98, 0.95, 0.92, 0.92, 0.91, 0.90, 0.91, 0.93, 0.96,
  0.97, 0.90, 0.86, 0.88, 0.88, 0.86, 0.86, 0.87, 0.82, 0.53, 0.04, 0.00, 0.00,
}
-- The hits that send a ring and a burst of sparks out of the crest.
local BLASTS = { CREST, 51.40, 71.79, 94.01, 104.82 }
local FADE_IN, FADE_OUT = 1.0, 1.6
R.LENGTH = 112
R.FED = R.LENGTH - 8        -- staying this long feeds the Pyre
local SIZE = 610             -- the banner art is square
local COLS, ROWS = 8, 26
local SPARKS, BURST = 90, 60
local stage, theme

local function Smooth(x)
  x = math.max(0, math.min(1, x))
  return x * x * (3 - 2 * x)
end
local function Bump(t, at, wide) return math.exp(-((t - at) / wide) ^ 2) end

-- The banner is a sheet of cloth: a mesh of small squares whose corners move.
local function Mesh(parent, file, layer, x1, x2, y1, y2)
  local out = {}
  for row = 1, ROWS do
    for col = 1, COLS do
      local u1, u2 = (col - 1) / COLS, col / COLS
      local v1, v2 = (row - 1) / ROWS, row / ROWS
      if u2 > x1 and u1 < x2 and v2 > y1 and v1 < y2 then
        local t = K.Tex(parent, K.ART .. file, layer)
        t:SetTexCoord(u1, u2, v1, v2)
        t:SetSize(SIZE * stage.s / COLS, SIZE * stage.s / ROWS)
        t:SetPoint("TOPLEFT", u1 * SIZE * stage.s, -v1 * SIZE * stage.s)
        -- Without this the game rounds each square to whole pixels and slow
        -- movement goes in steps
        if t.SetSnapToPixelGrid then
          t:SetSnapToPixelGrid(false)
          t:SetTexelSnappingBias(0)
        end
        table.insert(out, { t = t, col = col, row = row })
      end
    end
  end
  return out
end

local function Layer(parent, above)
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints()
  f:SetFrameLevel(stage:GetFrameLevel() + above)
  return f
end

-- One line of fire across the whole screen, laid end to end.
local function FireLine(parent, wide, high, y, start, flip, rate)
  local line = {}
  local s = stage.s
  for i = -1, math.ceil(stage.W / (wide * s)) do
    local f = K.Fire(parent, wide * s, high * s, "ARTWORK", start, "wall", flip)
    f:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", (i + (flip and 0.63 or 0.2)) * wide * s, y * s)
    f.rate = rate
    table.insert(line, f)
  end
  return line
end

local function Build()
  stage = CreateFrame("Frame", "AshenBannerRaise", UIParent)
  stage:SetAllPoints()
  stage:SetFrameStrata("FULLSCREEN_DIALOG")
  stage:EnableMouse(true)
  stage:Hide()
  -- Escape lowers the banner and nothing else; every other key still works
  stage:EnableKeyboard(true)
  stage:SetScript("OnKeyDown", function(self, key)
    local mine = key == "ESCAPE"
    if not InCombatLockdown() then self:SetPropagateKeyboardInput(not mine) end
    if mine then R.Lower() end
  end)
  local H = UIParent:GetHeight() or 1080
  local W = UIParent:GetWidth() or 1920
  local s = H / 1080
  stage.s, stage.H, stage.W = s, H, W

  local dark = K.Tex(stage, K.WHITE, "BACKGROUND", { 0.010, 0.006, 0.005 }, 0.96)
  dark:SetAllPoints()

  -- Everything that shakes on a big hit lives in this frame
  local world = Layer(stage, 1)
  stage.world = world
  stage.light = K.Tex(world, K.ART .. "glow", "BACKGROUND", { 1, 0.32, 0.08 })
  stage.light:SetBlendMode("ADD")
  stage.light:SetSize(2300 * s, 1050 * s)
  stage.light:SetPoint("CENTER", world, "BOTTOM", 0, 120 * s)
  stage.rays = K.Tex(world, K.ART .. "rays", "BORDER", { 1, 0.52, 0.18 })
  stage.halo = K.Tex(world, K.ART .. "glow", "BORDER", { 1, 0.42, 0.12 })
  stage.ring = K.Tex(world, K.ART .. "ring", "ARTWORK", { 1, 0.62, 0.26 })
  for _, t in ipairs({ stage.rays, stage.halo, stage.ring }) do
    t:SetBlendMode("ADD")
    t:SetPoint("CENTER", world, "BOTTOM", 0, 660 * s)
  end
  stage.rays:SetSize(1500 * s, 1500 * s)
  stage.halo:SetSize(1050 * s, 1050 * s)

  -- Two lines of fire behind the banner, one in front, each at its own size,
  -- moment and pace so they never visibly repeat
  stage.fires = {
    FireLine(Layer(world, 2), 1720, 430, 66, 9, false, 8),
    FireLine(Layer(world, 3), 1290, 322, 50, 40, true, 9.5),
    FireLine(Layer(world, 6), 980, 245, 30, 23, false, 11),
  }

  stage.flag = CreateFrame("Frame", nil, world)
  stage.flag:SetSize(SIZE * s, SIZE * s)
  stage.flag:SetFrameLevel(stage:GetFrameLevel() + 5)
  stage.cloth = Mesh(stage.flag, "raise_banner", "ARTWORK", 0.10, 0.90, 0, 1)
  stage.ember = Mesh(stage.flag, "raise_crest", "OVERLAY", 0.20, 0.80, 0.15, 0.85)
  for _, c in ipairs(stage.cloth) do c.a, c.b = CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1) end
  for _, c in ipairs(stage.ember) do
    c.t:SetBlendMode("ADD")
    c.t:SetVertexColor(1, 0.50, 0.15, 1)
  end

  -- Sparks: most drift up from the fire, the rest fly when the crest ignites
  local air = Layer(world, 7)
  stage.sparks = {}
  for i = 1, SPARKS + BURST do
    local p = { x = math.random(), y = math.random(), life = 5 + math.random() * 6, turn = math.random() * 6.28,
      size = (6 + math.random() ^ 3 * 15) * s, burst = i > SPARKS, dir = math.random() * 6.28, pace = 260 + math.random() * 620 }
    p.t = K.Tex(air, K.ART .. "spark", "OVERLAY", i % 3 == 0 and { 1, 0.74, 0.36 } or { 1, 0.44, 0.13 })
    p.t:SetBlendMode("ADD")
    stage.sparks[i] = p
  end

  -- Cinema bars and words
  local top = Layer(stage, 10)
  for _, p in ipairs({ "TOP", "BOTTOM" }) do
    local bar = K.Tex(top, K.WHITE, "BACKGROUND", { 0, 0, 0 })
    bar:SetPoint(p .. "LEFT")
    bar:SetPoint(p .. "RIGHT")
    bar:SetHeight(74 * s)
    local line = K.Tex(top, K.ART .. "hair", "ARTWORK", { 0.80, 0.56, 0.30 }, 0.8)
    line:SetSize(W, 3)
    line:SetPoint(p, 0, (p == "TOP" and -73 or 73) * s)
  end
  stage.shade = K.Tex(top, K.ART .. "glow", "BACKGROUND", { 0.02, 0.008, 0.004 })
  stage.shade:SetSize(1500 * s, 330 * s)
  stage.shade:SetPoint("CENTER", stage, "BOTTOM", 0, 292 * s)
  stage.name = K.Title(top, math.floor(62 * s), "CENTER", 1200 * s)
  stage.name:SetPoint("CENTER", stage, "BOTTOM", 0, 318 * s)
  stage.name:SetText("The Ashened Banner")
  stage.word = K.Text(top, "GameFontNormalLarge", { 0.97, 0.89, 0.78 }, "CENTER", 1000 * s)
  stage.word:SetPoint("CENTER", stage, "BOTTOM", 0, 262 * s)
  stage.hint = K.Text(top, "GameFontHighlightSmall", K.DIM, "CENTER", 600)
  stage.hint:SetPoint("BOTTOM", 0, 28 * s)
  -- A burning line along the lower bar shows how much of the theme is left
  stage.fuse = K.Tex(top, K.WHITE, "OVERLAY", { 1, 0.55, 0.18 }, 0.9)
  stage.fuse:SetHeight(2)
  stage.fuse:SetPoint("BOTTOMLEFT", 0, 73 * s)
  stage.tip = K.Tex(top, K.ART .. "spark", "OVERLAY", { 1, 0.70, 0.32 })
  stage.tip:SetBlendMode("ADD")
  stage.tip:SetSize(34 * s, 34 * s)

  stage:SetScript("OnUpdate", function(_, elapsed) R.Step(elapsed) end)
  stage:SetScript("OnMouseDown", function() R.Lower() end)
  stage:SetScript("OnHide", function() R.Quiet() end)
end

-------------------------------------------------
-- The theme. The game's own music steps aside while it plays.
-------------------------------------------------
local function Music()
  if type(PlayMusic) == "function" then pcall(PlayMusic, SOUND .. "silence.ogg") end
  local ok, played, handle = pcall(PlaySoundFile, SOUND .. "horns.ogg", "Master")
  theme = ok and played and handle or nil
end

function R.Quiet()
  if theme and type(StopSound) == "function" then pcall(StopSound, theme, FADE_OUT * 1000) end
  theme = nil
  if type(StopMusic) == "function" then pcall(StopMusic) end
end

-------------------------------------------------
-- The ceremony, worked out from how far into the theme we are
-------------------------------------------------
-- How far the cloth is pushed at a point on it (0-1 across, 0-1 down), in
-- units, and how much light that fold catches. The rod and its ties stay put.
local function Fold(u, v, t, wind, drag)
  local d = math.max(0, (v - 0.17) / 0.83)
  local side = u - 0.5
  local a = t * 1.65 - d * 4.6 + side * 2.6
  local b = t * 2.55 - d * 8.2 - side * 4.4
  local big, small = math.sin(a), math.sin(b)
  local x = (big * 15 * d ^ 1.25 + small * 4.5 * d) * wind + side * -34 * drag * d
  local y = (math.cos(a) * 7 * d * side * 2 + small * 3.5 * d) * wind - drag * 20 * d * d
  local light = 1 + (math.cos(a) * 0.24 + math.cos(b) * 0.13) * math.min(1, d * 2.2) * wind
  return x, y, light
end

local gx, gy, gl = {}, {}, {}
local function Drape(t, wind, drag, tilt, warm)
  local s, n = stage.s, 0
  for row = 0, ROWS do
    for col = 0, COLS do
      local u, v = col / COLS, row / ROWS
      local x, y, light = Fold(u, v, t, wind, drag)
      n = n + 1
      gx[n], gy[n], gl[n] = (x + v * SIZE * tilt) * s, (y + (u - 0.5) * SIZE * tilt) * s, light
    end
  end
  local wide = COLS + 1
  local function Move(c)
    local tl = (c.row - 1) * wide + c.col
    local tr, bl, br = tl + 1, tl + wide, tl + wide + 1
    c.t:SetVertexOffset(1, gx[tl], gy[tl])
    c.t:SetVertexOffset(2, gx[bl], gy[bl])
    c.t:SetVertexOffset(3, gx[tr], gy[tr])
    c.t:SetVertexOffset(4, gx[br], gy[br])
    return (gl[tl] + gl[bl]) / 2, (gl[tr] + gl[br]) / 2
  end
  for _, c in ipairs(stage.cloth) do
    local a, b = Move(c)
    -- Firelight from below: warmer and brighter toward the hem
    local low = c.row / ROWS
    local lit = (0.66 + 0.16 * low) * (1 + warm)
    local red, green, blue = lit * 1.06, lit * (0.97 - 0.10 * low), lit * (0.92 - 0.20 * low)
    c.a.r, c.a.g, c.a.b = math.min(1, a * red), math.min(1, a * green), math.min(1, a * blue)
    c.b.r, c.b.g, c.b.b = math.min(1, b * red), math.min(1, b * green), math.min(1, b * blue)
    c.t:SetGradient("HORIZONTAL", c.a, c.b)
  end
  for _, c in ipairs(stage.ember) do Move(c) end
end

local function Sparks(t, rate, blast)
  local s, W, H = stage.s, stage.W, stage.H
  for _, p in ipairs(stage.sparks) do
    local x, y, a, size = 0, 0, 0, p.size
    if p.burst then
      local q = (t - blast) / (1.4 + p.y * 1.8)
      if q > 0 and q < 1 then
        local far = p.pace * (1 - (1 - q) ^ 2.6)
        x = W / 2 + math.cos(p.dir) * far * s
        y = (660 + math.sin(p.dir) * far * 0.8 - 210 * q * q) * s
        a, size = (1 - q) ^ 1.3, p.size * (1.7 - q)
      end
    elseif t > 0.4 then
      local q = ((t + p.y * p.life) / p.life) % 1
      x = p.x * W + (math.sin(t * 0.9 + p.turn) * 26 + math.sin(t * 2.3 + p.turn * 3) * 9) * s
      y = 80 * s + q ^ 0.85 * H * (0.45 + 0.4 * p.y)
      a = math.min(1, q * 7) * (1 - q) * (0.75 + 0.25 * math.sin(t * 9 + p.turn)) * rate
    end
    p.t:SetAlpha(math.max(0, a))
    if a > 0 then
      p.t:SetSize(size, size)
      p.t:SetPoint("CENTER", stage.world, "BOTTOMLEFT", x, y)
    end
  end
end

function R.Step(elapsed)
  stage.t = stage.t + elapsed
  local t, s = stage.t, stage.s
  if stage.ending then
    stage.ending = stage.ending - elapsed
    if stage.ending <= 0 then return stage:Hide() end
  elseif t >= R.LENGTH - FADE_OUT then
    R.Lower()
  end
  local leave = stage.ending and 1 - stage.ending / FADE_OUT or 0
  stage:SetAlpha(Smooth(t / FADE_IN) * (1 - Smooth((leave - 0.25) / 0.75)))

  -- The light answers every hit in the theme and dies away between them
  stage.push = stage.push * math.exp(-elapsed / 0.62)
  while SCORE[stage.next] and t >= SCORE[stage.next][1] do
    local at, hard = unpack(SCORE[stage.next])
    stage.push = math.max(stage.push, hard * math.exp(-(t - at) / 0.62))
    stage.next = stage.next + 1
  end
  -- A quick rise instead of a jump
  stage.hit = stage.hit + (stage.push - stage.hit) * math.min(1, elapsed * 26)
  local hit = stage.hit
  -- Between hits everything breathes with how loud the music is
  local sec = math.max(1, math.min(#LOUD - 1, math.floor(t) + 1))
  local now = LOUD[sec] + (LOUD[sec + 1] - LOUD[sec]) * Smooth(t - math.floor(t))
  local loud = 1 + (0.30 + 0.70 * now - 1) * Smooth((t - CREST - 1) / 2)
  local blast = CREST
  for _, at in ipairs(BLASTS) do if t >= at then blast = at end end

  -- Fire: a low line in the dark, roaring up as the horns swell
  local swell = 0.35 * Smooth(t / 1.6) + 0.65 * Smooth((t - SWELL + 0.5) / 1.5)
  local power = swell * math.min(1, (0.80 + 0.20 * hit) * (0.45 + 0.55 * loud) + 0.10 * hit)
  for i, line in ipairs(stage.fires) do
    for _, f in ipairs(line) do f.level, f.heat = power * (i == 1 and 0.60 or i == 2 and 0.70 or 0.92), i == 1 and 0.35 or i == 2 and 0.60 or 0.95 end
  end
  stage.light:SetAlpha(math.min(1, (0.36 + 0.05 * math.sin(t * 1.3) + 0.03 * math.sin(t * 3.7) + 0.12 * loud - 0.10 + 0.42 * hit) * swell))

  -- The climb: one long, steady rise that lands as the horns return
  local p = math.max(0, math.min(1, (t - SWELL + 0.4) / (CREST - SWELL + 0.3)))
  local up = Smooth(p)
  local speed = 4 * p * (1 - p)
  stage.drag = stage.drag + (speed * 0.75 - stage.drag) * math.min(1, elapsed * 5)
  local since = t - (CREST - 0.1)
  local settle = since > 0 and math.sin(since * 4.2) * math.exp(-since * 1.5) * 7 * Smooth(since / 0.5) or 0
  local low, high = -SIZE * 0.62, 676
  stage.flag:SetPoint("CENTER", stage.world, "BOTTOM", 0, (low + (high - low) * up + settle - 260 * leave * leave) * s)
  local gust = 0.80 + 0.20 * math.sin(t * 0.37) + 0.10 * math.sin(t * 0.91)
  local wind = (0.45 + 0.55 * Smooth((t - SWELL) / 5)) * gust + 0.55 * hit
  local tilt = math.sin(t * 0.8) * 0.010 * Smooth(t / 3)
  Drape(t, wind, stage.drag, tilt, 0.30 * hit)

  -- The crest catches fire, then glows like a coal and answers every hit
  local lit = since > 0 and Smooth(since / 0.35) or 0
  local coal = lit * (0.30 + 0.07 * math.sin(t * 1.9) + 0.03 * math.sin(t * 5.3) + 0.62 * hit)
  for _, c in ipairs(stage.ember) do c.t:SetAlpha(math.min(1, coal)) end
  stage.halo:SetAlpha(math.min(1, lit * (0.05 + 0.12 * loud + 0.88 * hit)))
  stage.rays:SetAlpha(math.min(1, lit * (0.05 + 0.15 * loud + 0.03 * math.sin(t * 0.7) + 0.95 * hit)))
  stage.rays:SetRotation(t * 0.035)
  local r = (t - blast) / 1.3
  local ring = r > 0 and r < 1
  stage.ring:SetAlpha(ring and (1 - r) ^ 1.5 * 0.42 or 0)
  if ring then
    local wide = (160 + 1900 * (1 - (1 - r) ^ 2.4)) * s
    stage.ring:SetSize(wide, wide)
  end
  local shake = hit > 0.55 and (hit - 0.55) * 15 * s or 0
  local sx, sy = math.sin(t * 61) * shake, math.sin(t * 73 + 1) * shake
  stage.world:SetPoint("TOPLEFT", sx, sy)
  stage.world:SetPoint("BOTTOMRIGHT", sx, sy)
  Sparks(t, (0.4 + 0.6 * swell) * (0.55 + 0.45 * loud), blast)

  -- Staying to the end feeds the Pyre
  if not stage.fed and not stage.ending and t >= R.FED then
    stage.fed = true
    stage.word:SetText(L.Pyre.Raised())
  end
  local burn = stage.W * math.min(1, t / R.FED)
  stage.fuse:SetWidth(math.max(1, burn))
  stage.fuse:SetAlpha(stage.fed and 0.9 * math.max(0, 1 - (t - R.FED) / 2) or 0.9)
  stage.tip:SetPoint("CENTER", stage, "BOTTOMLEFT", burn, 74 * s)
  stage.tip:SetAlpha(stage.fed and 0 or 0.8 + 0.2 * math.sin(t * 13))

  local words = Smooth((t - WORDS) / 1.6)
  stage.shade:SetAlpha(0.88 * words)
  stage.name:SetAlpha(words)
  stage.word:SetAlpha(Smooth((t - WORDS - 1.3) / 1.6) * (1 - Bump(t, R.FED, 0.6)))
  stage.hint:SetAlpha(0.8 * Smooth((t - WORDS - 3) / 1.5))
end

function R.Lower()
  if stage and stage:IsShown() and not stage.ending then
    stage.ending = FADE_OUT
    if not stage.fed then L.Pyre.Tell("X") end
    R.Quiet()
  end
end

function R.Go()
  if UnitAffectingCombat("player") then return L.Print("You can't raise the banner in combat.") end
  if not stage then Build() end
  if stage:IsShown() then return end
  stage.t, stage.ending, stage.drag, stage.fed = 0, nil, 0, false
  stage.push, stage.hit, stage.next = 0, 0, 1
  stage.hint:SetText((L.Pyre.RaisedToday() and "You've raised the banner today. " or IsInGuild() and "Stay to the end to feed the Pyre. " or "") .. "Click or press Escape to lower it.")
  if R.toast then R.toast:Hide() end
  L.Pyre.Tell("S")
  stage.word:SetText(L.Extras.Word())
  stage:SetAlpha(0)
  stage:Show()
  R.Step(0)
  Music()
end

-- A clickable crest banner on the window.
function R.Button(win, w, h, x, y)
  local b = CreateFrame("Button", nil, win)
  b:SetSize(w, h)
  b:SetPoint("TOPLEFT", x, y)
  b:SetFrameLevel(win:GetFrameLevel() + 8)
  local lit = K.Tex(b, K.ART .. "glow", "HIGHLIGHT", { 1, 0.50, 0.18 }, 0.40)
  lit:SetBlendMode("ADD")
  lit:SetAllPoints()
  K.Tip(b, function(tip)
    tip:AddLine("Raise the Banner", 0.85, 0.64, 0.29)
    tip:AddLine("Click to raise it to the guild's theme.", 1, 1, 1)
    if IsInGuild() then
      tip:AddLine(L.Pyre.RaisedToday() and "Your raise fed the Pyre today." or "Stay to the end and it feeds the Pyre, once a day.", 0.7, 0.64, 0.57)
    end
  end)
  b:SetScript("OnClick", function()
    GameTooltip:Hide()
    R.Go()
  end)
  return b
end

-- A guildmate in the group raised it: offer to raise it with them.
function R.Invite(name)
  if UnitAffectingCombat("player") or IsInInstance() or (stage and stage:IsShown()) then return end
  local f = R.toast
  if not f then
    f = CreateFrame("Frame", nil, UIParent)
    R.toast = f
    f:SetSize(380, 92)
    f:SetPoint("TOP", 0, -150)
    f:SetFrameStrata("DIALOG")
    local edge = K.Tex(f, K.WHITE, "BACKGROUND", { 0.55, 0.38, 0.19 }, 0.9)
    edge:SetAllPoints()
    local bg = K.Tex(f, K.WHITE, "BORDER", { 0.035, 0.022, 0.018 }, 1)
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    f.text = K.Text(f, "GameFontNormal", K.BONE, "CENTER", 360)
    f.text:SetPoint("TOP", 0, -16)
    local join = K.Button(f, 150, 30, "Raise it too", function() R.Go() end)
    join:SetPoint("BOTTOMLEFT", 32, 16)
    local no = K.Button(f, 150, 30, "Not now", function() f:Hide() end)
    no:SetPoint("BOTTOMRIGHT", -32, 16)
    f:SetScript("OnUpdate", function(_, elapsed)
      f.left = f.left - elapsed
      f:SetAlpha(math.min(1, f.left))
      if f.left <= 0.05 then f:Hide() end
    end)
  end
  f.left = 25
  f.text:SetText(name .. " is raising the banner")
  f:SetAlpha(1)
  f:Show()
end

-- A fight always comes first.
local guard = CreateFrame("Frame")
guard:RegisterEvent("PLAYER_REGEN_DISABLED")
guard:SetScript("OnEvent", function()
  if stage then stage:Hide() end
  if R.toast then R.toast:Hide() end
end)
