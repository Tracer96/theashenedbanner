-- The Ashen Banner (WoW: Forever): the minimap button.
-- Left-click opens the window, right-click opens the weekly board, drag moves it.

local L = LeafVE
local button

local function Options() return L.EnsureDB().options end

-- Round maps put the button on a circle; addons that make the map square say so.
local function Place()
  local angle = math.rad(Options().minimapAngle or 205)
  local x, y = math.cos(angle), math.sin(angle)
  local w, h = Minimap:GetWidth() / 2 + 8, Minimap:GetHeight() / 2 + 8
  if type(GetMinimapShape) == "function" and GetMinimapShape() == "SQUARE" then
    x = math.max(-1, math.min(1, x * 1.42))
    y = math.max(-1, math.min(1, y * 1.42))
  end
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x * w, y * h)
end

local function Follow()
  local mx, my = Minimap:GetCenter()
  local px, py = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  Options().minimapAngle = math.deg(math.atan2(py / scale - my, px / scale - mx)) % 360
  Place()
end

function L.BuildMinimapButton()
  if button or not Minimap then return end
  button = CreateFrame("Button", "AshenBannerMinimapButton", Minimap)
  button:SetSize(32, 32)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(Minimap:GetFrameLevel() + 10)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")

  local face = button:CreateTexture(nil, "ARTWORK")
  face:SetTexture(L.Kit.ART .. "minimap")
  face:SetAllPoints()
  local glow = button:CreateTexture(nil, "HIGHLIGHT")
  glow:SetTexture(L.Kit.ART .. "minimap")
  glow:SetBlendMode("ADD")
  glow:SetAlpha(0.45)
  glow:SetAllPoints()

  button:SetScript("OnClick", function(_, which)
    if which == "RightButton" then
      L.OpenPage("week")
      if AshenBannerWindow:IsShown() then return end
    end
    L.ToggleWindow()
  end)
  button:SetScript("OnDragStart", function(self)
    GameTooltip:Hide()
    self:SetScript("OnUpdate", Follow)
  end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  L.Kit.Tip(button, function(tip)
    tip:AddLine("The Ashened Banner", 0.85, 0.64, 0.29)
    local place
    for i, r in ipairs(L.Live.Rows("week")) do if r.me then place = i end end
    local w = L.MyWeek()
    tip:AddLine(L.Amount(w.L + w.G + w.S) .. " Ashen Embers this week" .. (place and ", place " .. place or ""), 1, 1, 1)
    tip:AddLine("Left-click to open. Right-click for the weekly board.", 0.6, 0.55, 0.5)
    tip:AddLine("Drag to move.", 0.6, 0.55, 0.5)
  end)
  Place()
  button:SetShown(not Options().hideMinimap)
end

function L.ToggleMinimapButton()
  local o = Options()
  o.hideMinimap = not o.hideMinimap or nil
  button:SetShown(not o.hideMinimap)
  L.Print(o.hideMinimap and "Minimap button hidden. Type /ashen minimap to bring it back." or "Minimap button shown.")
end
