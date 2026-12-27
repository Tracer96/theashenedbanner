-- The Ashen Banner (WoW: Forever): the popup when something is earned. It drops
-- in on chains, lands hard, and is hauled back up.

local L = LeafVE
local K = L.Kit
local ART = K.ART
local W, H, REST, STAY = 404, 104, -150, 5.4
local pop, queue = nil, {}

local GOLD_LIGHT = { 1, 0.62, 0.24 }

local function Build()
  pop = CreateFrame("Frame", nil, UIParent)
  pop:SetSize(W, H)
  pop:SetFrameStrata("DIALOG")
  -- Light behind the plate
  pop.halo = K.Tex(pop, ART .. "glow", "BACKGROUND", GOLD_LIGHT)
  pop.halo:SetSize(W * 1.9, H * 3.4)
  pop.rays = K.Tex(pop, ART .. "rays", "BACKGROUND", GOLD_LIGHT)
  pop.rays:SetSize(460, 460)
  pop.ring = K.Tex(pop, ART .. "ring", "BACKGROUND", GOLD_LIGHT)
  for _, t in ipairs({ pop.halo, pop.rays, pop.ring }) do
    t:SetBlendMode("ADD")
    t:SetPoint("CENTER")
    t:SetAlpha(0)
  end
  for _, x in ipairs({ -W / 2 + 34, W / 2 - 34 }) do
    for i = 0, 2 do
      local c = K.Tex(pop, ART .. "hang", "BORDER")
      c:SetSize(17, 136)
      c:SetPoint("BOTTOM", pop, "TOP", x, -7 + i * 134)
    end
  end

  local plate = CreateFrame("Frame", nil, pop)
  plate:SetAllPoints()
  plate:SetFrameLevel(pop:GetFrameLevel() + 2)
  local solid = K.Tex(plate, K.WHITE, "BACKGROUND", { 0.040, 0.026, 0.021 }, 0.97)
  solid:SetPoint("TOPLEFT", 5, -5)
  solid:SetPoint("BOTTOMRIGHT", -5, 5)
  pop.warm = K.Tex(plate, ART .. "glow", "BORDER", GOLD_LIGHT)
  pop.warm:SetBlendMode("ADD")
  pop.warm:SetSize(230, 150)
  pop.warm:SetPoint("CENTER", plate, "LEFT", 58, 0)
  local face = K.Plate(plate, "panel", "ARTWORK")
  face:SetAllPoints()
  pop.icon = K.Icon(plate, 62)
  pop.icon:SetPoint("LEFT", 26, 0)
  pop.head = K.Title(plate, 12, "LEFT", 214)
  pop.head:SetPoint("TOPLEFT", 104, -17)
  pop.name = K.Title(plate, 20, "LEFT", 214)
  pop.name:SetPoint("TOPLEFT", 104, -36)
  pop.line = K.Text(plate, "GameFontHighlight", K.BONE, "LEFT", 214)
  pop.line:SetPoint("TOPLEFT", 104, -66)
  pop.shield = K.Tex(plate, ART .. "rank_1", "OVERLAY")
  pop.shield:SetSize(64, 64)
  pop.shield:SetPoint("RIGHT", -17, 0)
  local over = CreateFrame("Frame", nil, plate)
  over:SetAllPoints()
  pop.pts = K.Text(over, "GameFontNormalLarge", K.GOLD, "CENTER", 60)
  pop.pts:SetPoint("CENTER", pop.shield, "CENTER", 0, 0)
  pop.flash = K.Tex(over, ART .. "glow", "OVERLAY", { 1, 0.80, 0.52 })
  pop.flash:SetBlendMode("ADD")
  pop.flash:SetSize(W * 1.25, H * 1.7)
  pop.flash:SetPoint("CENTER")

  pop.sparks = {}
  for i = 1, 26 do
    local t = K.Tex(over, ART .. "spark", "OVERLAY", i % 3 == 0 and { 1, 0.80, 0.42 } or { 1, 0.46, 0.14 })
    t:SetBlendMode("ADD")
    pop.sparks[i] = { t = t }
  end
  pop:Hide()
end

local function Next()
  local q = table.remove(queue, 1)
  if not q then return pop:Hide() end
  local c = q.q and { q.q[2], q.q[3], q.q[4] } or { 0.93, 0.66, 0.32 }
  pop.icon.tex:SetTexture(q.icon)
  pop.icon.edge:SetVertexColor(c[1], c[2], c[3], 1)
  pop.head:SetText(q.head or "Achievement Earned")
  pop.head:SetTextColor(c[1], c[2], c[3])
  pop.name:SetText(q.name)
  pop.line:SetText(q.line or "")
  pop.shield:SetShown(q.pts ~= "")
  pop.pts:SetText(q.pts)
  pop.warm:SetVertexColor(c[1], c[2], c[3], 1)
  for _, p in ipairs(pop.sparks) do
    local side = math.random() < 0.5 and -1 or 1
    p.x, p.y = side * (W / 2 - 30 - math.random() * 70), -H / 2 + math.random() * 14
    p.vx, p.vy = side * (30 + math.random() * 150), 90 + math.random() * 190
    p.life, p.size = 0.7 + math.random() * 0.9, 7 + math.random() * 11
  end
  pop.t = 0
  pop:SetAlpha(1)
  pop:Show()
  pop:Step(0)
end

local function Step(self, elapsed)
  self.t = self.t + elapsed
  local t = self.t
  -- Dropped, caught by the chains, and settled
  local y = 330 * math.exp(-6.2 * t) * math.cos(8.6 * t)
  local leave = t - STAY
  if leave > 0 then
    local q = leave / 0.55
    y = y - 16 * math.sin(math.min(1, q * 2.2) * math.pi) * (q < 0.46 and 1 or 0) + 360 * math.max(0, q - 0.30) ^ 2 * 2.1
    self:SetAlpha(1 - math.max(0, math.min(1, (q - 0.55) / 0.45)))
    if q >= 1 then return Next() end
  end
  self:SetPoint("TOP", UIParent, "TOP", 0, REST + y)
  local land = t - 0.18
  if land >= 0 and not self.landed then
    self.landed = true
    pcall(PlaySound, 12891) -- the game's achievement sound
  elseif land < 0 then self.landed = false end
  local hit = land >= 0 and math.exp(-land * 3.4) or 0
  local out = leave > 0 and math.max(0, 1 - leave / 0.3) or 1
  self.flash:SetAlpha(0.85 * hit * hit)
  self.halo:SetAlpha(math.min(1, (land >= 0 and 0.26 or 0) + 0.04 * math.sin(t * 3) + 0.70 * hit) * out)
  self.rays:SetAlpha(((land >= 0 and 0.20 or 0) + 0.55 * hit) * out)
  self.rays:SetRotation(t * 0.10)
  self.warm:SetAlpha(0.42 + 0.06 * math.sin(t * 2.6) + 0.4 * hit)
  local r = land / 0.9
  local ring = r > 0 and r < 1
  self.ring:SetAlpha(ring and (1 - r) ^ 1.4 * 0.65 or 0)
  if ring then
    local wide = 180 + 620 * (1 - (1 - r) ^ 2.4)
    self.ring:SetSize(wide, wide)
  end
  for _, p in ipairs(self.sparks) do
    local q = land / p.life
    if q > 0 and q < 1 then
      p.t:SetAlpha((1 - q) ^ 1.2)
      p.t:SetSize(p.size * (1.3 - 0.8 * q), p.size * (1.3 - 0.8 * q))
      p.t:SetPoint("CENTER", self, "CENTER", p.x + p.vx * land, p.y + p.vy * land - 210 * land * land)
    else p.t:SetAlpha(0) end
  end
end

-- icon, name, points; then what kind of thing it is, its rarity and a last line
function L.PopAchievement(icon, name, pts, head, q, line)
  if not pop then
    Build()
    pop.Step = Step
    pop:SetScript("OnUpdate", Step)
  end
  -- After an update many can complete at once: show a few, then one summary.
  local last = queue[#queue]
  if #queue >= 3 and last.more then
    last.more = last.more + 1
    last.name = last.more .. " More Earned"
    return
  elseif #queue >= 3 then
    table.insert(queue, { icon = icon, name = "1 More Earned", pts = "", more = 1, line = "See them on the Achievements page." })
    return
  end
  table.insert(queue, { icon = icon, name = name, pts = pts > 0 and pts or "", head = head, q = q, line = line })
  if not pop:IsShown() then Next() end
end

local function TitleLine(id)
  local t = L.Titles.BY_ID[id]
  return t and t.text and "New title: |cff" .. t.color .. t.text .. "|r" or nil
end

function L.PopDeed(def)
  local Q = L.Badges.QUALITY
  L.PopAchievement(def.icon, def.name, def.pts, def.first and "Guild First" or nil, def.pts >= 50 and Q[5] or def.pts >= 40 and Q[4] or def.pts >= 25 and Q[3] or nil,
    TitleLine(def.id))
end
function L.PopBadge(def)
  L.PopAchievement(def.icon, def.name, 0, L.Badges.QUALITY[def.quality][1] .. " Badge", L.Badges.QUALITY[def.quality], TitleLine(1000 + def.num) or def.track.what .. ": " .. L.Kit.Num(def.goal))
end
function L.PopPyre()
  L.PopAchievement("Interface\\Icons\\Spell_Fire_Volcano", "The Pyre Is Ablaze", 0, "Guild Goal Reached", nil, "Embers count double for 3 days.")
end

L.On("ACHIEVEMENT", function(def)
  L.PopDeed(def)
  L.RefreshWindow()
end)
L.On("BADGE", L.PopBadge)
L.On("PYRE_LIT", function() if L.Pyre.Double() then L.PopPyre() end end)
