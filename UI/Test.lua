-- The Ashen Banner (WoW: Forever): the test room. Plays every popup, title and
-- notice on this screen only: nothing is saved, earned or sent. The one exception
-- is the chat link test, which whispers yourself.

local L = LeafVE
local K = L.Kit
local ROWS, ROW_H = 10, 36
local room
local mode, offset = "ach", 0
local I = "Interface\\Icons\\"

local function Say(text) L.Print("|cffb0a090(test)|r " .. text) end

local function ChatLine(t)
  local me = L.Me() or "You"
  L.Extras.GuildLine("|Hplayer:" .. me .. "|h[" .. L.Titles.Styled(me, t) .. "]|h: For the Banner!")
end

-- Does the game's server let a colored title through chat? Whispers one to
-- yourself and reads what comes back.
local LINK = "|cffcf7a6b|Haddon:AshenBanner:t:1|h[the Reaper]|h|r"
local probe
local function LinkTest()
  if probe then return Say("Still waiting for the last one.") end
  local locked = C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
  if L.Secret(locked) or locked then return Say("The game is holding chat back here. Try it in a city.") end
  probe = CreateFrame("Frame")
  local function Done(text)
    if not probe then return end
    probe:UnregisterAllEvents()
    probe = nil
    Say(text)
  end
  probe:RegisterEvent("CHAT_MSG_WHISPER")
  probe:SetScript("OnEvent", function(_, _, text)
    if L.Secret(text) or type(text) ~= "string" or not string.find(text, "Color test", 1, true) then return end
    if string.find(text, LINK, 1, true) then
      Done("|cff66dd66Result: YES.|r The colored title came through whole.")
    else
      Done("|cffff6060Result: NO.|r It arrived without the color: " .. string.gsub(text, "|", "||"))
    end
  end)
  local send = C_ChatInfo.SendChatMessage or SendChatMessage
  local ok, err = pcall(send, "Color test: " .. LINK, "WHISPER", nil, L.Me())
  if not ok then return Done("|cffff6060Result: NO.|r The game refused to send it: " .. string.gsub(tostring(err), "|", "||")) end
  Say("Sent to yourself. Waiting for it to come back...")
  C_Timer.After(8, function() Done("|cffff6060Result: NO.|r The message never arrived.") end)
end

L.LinkTest = LinkTest

local EVENTS = {
  { "Chat link test", "Whispers yourself a colored title", I .. "INV_Letter_15", LinkTest },
  { "Several earned at once", "Popups queue up, then a summary", I .. "INV_Misc_Bag_10", function()
    local list = L.AchData.LIST
    for i = 1, 6 do L.PopDeed(list[(i * 7) % #list + 1]) end
  end },
  { "The Pyre is lit", "Popup, chat line and a flare of the fire", I .. "Spell_Fire_Volcano", function()
    L.PopPyre()
    Say("|cffffb347The Pyre is ablaze!|r Every ember counts double for 3 days.")
    L.FlareBlaze()
  end },
  { "Bell rings", "It swings and chimes, no notice is added", I .. "INV_Misc_Bell_01", function() L.Fire("BELL", true) end },
  { "Guildmate raises the banner", "The invitation to raise it with them", I .. "INV_BannerPVP_02", function() L.Raise.Invite("Test Guildmate") end },
  { "Raise the Banner", "The whole ceremony", I .. "INV_Misc_Horn_01", function() L.Raise.Go() end },
  { "Embers earned", "The chat line for a boss", I .. "Spell_Fire_Fire", function() Say("+24 Ashen Embers: Edwin VanCleef slain with 4 guildies") end },
  { "Damage record broken", "The chat line everyone gets", I .. "INV_Crown_01", function() Say((L.Me() or "You") .. " set the guild's damage record on Edwin VanCleef: |cffffd70061|r a second.") end },
  { "Takes the lead", "How it looks with the addon, then without", I .. "INV_Crown_02", function()
    local other = L.Me() or "You"
    for _, r in ipairs(L.Live.Rows("week")) do if not r.me then other = r.name break end end
    L.Extras.PreviewRumor("just knocked " .. other .. " off the top of the Level 10-19 board!")
  end },
  { "Guild record", "How it looks with the addon, then without", I .. "INV_Sword_27", function() L.Extras.PreviewRumor("now holds the guild record on Edwin VanCleef: 84 dps!") end },
  { "Close to a title", "How it looks with the addon, then without", I .. "INV_Misc_Head_Dragon_Black", function() L.Extras.PreviewRumor("is one raid boss away from becoming the Reaper!") end },
  { "New recruit joins", "The welcome line", I .. "INV_Misc_GroupLooking", function() Say("|cffffb347Welcome!|r Test Recruit joined the guild.") end },
}

local function List()
  local out = {}
  if mode == "ach" then
    for _, d in ipairs(L.AchData.LIST) do
      table.insert(out, { d.icon, d.name, d.title and "Title: " .. d.title or d.desc, d.pts .. " points", function()
        L.PopDeed(d)
        L.Extras.Preview("achievement", d)
      end })
    end
  elseif mode == "badge" then
    for _, d in ipairs(L.Badges.LIST) do
      local q = L.Badges.QUALITY[d.quality]
      table.insert(out, { d.icon, d.name, d.track.name, q[1], function()
        L.PopBadge(d)
        L.Extras.Preview("badge", d)
      end, q })
    end
  elseif mode == "title" then
    for _, t in ipairs(L.Titles.LIST) do
      local c = t.color
      local rgb = { 0, tonumber(string.sub(c, 1, 2), 16) / 255, tonumber(string.sub(c, 3, 4), 16) / 255, tonumber(string.sub(c, 5, 6), 16) / 255 }
      table.insert(out, { t.icon, L.Titles.Text(t, L.Me() or "") or "Guild rank", "From " .. t.from, "See it in chat", function()
        ChatLine(t)
        L.PopAchievement(t.icon, L.Titles.Text(t, L.Me() or "") or "Guild rank", 0, "New Title", rgb, "From " .. t.from)
      end, rgb })
    end
  else
    for _, e in ipairs(EVENTS) do table.insert(out, { e[3], e[1], e[2], "Play", e[4] }) end
  end
  return out
end

local function Draw()
  local list = List()
  offset = math.max(0, math.min(offset, #list - ROWS))
  for k, b in pairs(room.tabs) do b:Lit(k == mode) end
  for i, f in ipairs(room.rows) do
    local e = list[i + offset]
    f:SetShown(e ~= nil)
    f.go = e and e[5]
    if e then
      f.icon.tex:SetTexture(e[1])
      f.name:SetText(e[2])
      if e[6] then f.name:SetTextColor(e[6][2], e[6][3], e[6][4]) else f.name:SetTextColor(unpack(K.GOLD)) end
      f.under:SetText(e[3])
      f.right:SetText(e[4])
    end
  end
  room.count:SetText(#list > ROWS and (offset + 1) .. " to " .. math.min(#list, offset + ROWS) .. " of " .. #list .. ". Scroll for more." or "")
end

local function Build()
  room = K.Box("AshenBannerTest", 480, 510, "Test Room")
  room:ClearAllPoints()
  room:SetPoint("BOTTOM", 0, 130)
  room.tabs = {}
  for i, t in ipairs({ { "ach", "Achievements" }, { "badge", "Badges" }, { "title", "Titles" }, { "event", "Events" } }) do
    local b = K.Tab(room, 108, 26, t[2], function()
      mode, offset = t[1], 0
      Draw()
    end)
    b:SetPoint("TOPLEFT", 18 + (i - 1) * 112, -46)
    room.tabs[t[1]] = b
  end
  room.rows = {}
  for i = 1, ROWS do
    local f = CreateFrame("Button", nil, room)
    f:SetSize(444, ROW_H - 3)
    f:SetPoint("TOPLEFT", 18, -80 - (i - 1) * ROW_H)
    K.Row(f)
    local hover = K.Tex(f, K.ART .. "fade", "HIGHLIGHT", K.GOLD, 0.18)
    hover:SetAllPoints()
    f.icon = K.Icon(f, 27)
    f.icon:SetPoint("LEFT", 4, 0)
    f.name = K.Text(f, "GameFontNormal", K.GOLD, "LEFT", 290)
    f.name:SetPoint("TOPLEFT", 40, -2)
    f.under = K.Text(f, "GameFontHighlightSmall", K.DIM, "LEFT", 290)
    f.under:SetPoint("BOTTOMLEFT", 40, 3)
    f.right = K.Text(f, "GameFontHighlightSmall", K.DIM, "RIGHT", 90)
    f.right:SetPoint("RIGHT", -10, 0)
    f:SetScript("OnClick", function() if f.go then f.go() end end)
    room.rows[i] = f
  end
  room:EnableMouseWheel(true)
  room:SetScript("OnMouseWheel", function(_, d)
    offset = offset - d * 3
    Draw()
  end)
  room.count = K.Text(room, "GameFontHighlightSmall", K.DIM, "LEFT", 200)
  room.count:SetPoint("BOTTOMLEFT", 22, 50)
  local note = K.Text(room, "GameFontHighlightSmall", { 0.80, 0.62, 0.36 }, "RIGHT", 240)
  note:SetPoint("BOTTOMRIGHT", -22, 50)
  note:SetText("Only the chat link test sends anything.")
  local lucky = K.Button(room, 150, 32, "Surprise Me", function()
    local list = List()
    local e = list[math.random(#list)]
    if e[5] == LinkTest then e = list[#list] end
    e[5]()
  end)
  lucky:SetPoint("BOTTOM", -84, 12)
  local done = K.Button(room, 150, 32, "Close", function() room:Hide() end)
  done:SetPoint("BOTTOM", 84, 12)
end

function L.ToggleTest()
  if not L.Recruit.Mine() then return end
  if not room then Build() end
  room:SetShown(not room:IsShown())
  if room:IsShown() then Draw() end
end
