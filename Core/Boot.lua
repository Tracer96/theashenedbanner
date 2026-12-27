-- The Ashen Banner (WoW: Forever): startup, events and slash commands.

local L = LeafVE

function L:ShowInfoPopup(text)
  StaticPopupDialogs["ASHEN_BANNER_INFO"] = {
    text = "|cffd8a24aThe Ashened Banner|r\n\n%s", button1 = OKAY,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  }
  StaticPopup_Show("ASHEN_BANNER_INFO", text)
end

local function UpdateQuiet()
  L.perf.quiet = (UnitAffectingCombat("player") or IsInInstance()) and true or false
end

-- Starts once the roster has loaded, so names are right from the first message.
local function Begin()
  if L.ready or (IsInGuild() and not (UnitGUID("player") and L.roster.byGuid[UnitGUID("player")])) then return end
  L.ready = true
  L.Combat.Start()
  L.Pyre.Begin()
  L.Points.DailyLogin()
  L.Points.OnZone()
  UpdateQuiet()
  L.WeekSync:OnLogin()
  L.Live.Start()
  L.Ach.Start()
  L.Records.Start()
  L.Crafts.Start()
  L.Orders.Start()
  L.Recruit.Start()
  L.Badges.Send(20 + math.random() * 50)
  C_Timer.NewTicker(1, function() UpdateQuiet(); L.Live.Tick(); L.Ach.Tick(); L.Badges.Tick(); L.Extras.Tick(); L.Pyre.Tick(); L.Records.Tick(); L.Crafts.Tick(); L.Orders.Tick(); L.Recruit.Tick() end)
  C_Timer.NewTicker(30, L.Points.CheckGroup)
  C_Timer.NewTicker(60, function()
    L:MarkWeekSeen()
    L.Points.DailyLogin()
    C_GuildInfo.GuildRoster()
  end)
end

local handlers = {
  PLAYER_LOGIN = function()
    local db = L.EnsureDB()
    local oldest = L.DayKey(LeafVE_Clock.Now() - 60 * 86400)
    for day in pairs(db.days) do
      if day < oldest then db.days[day] = nil end
    end
    L.BuildWindow()
    L.BuildMinimapButton()
    L.BuildBell()
    C_GuildInfo.GuildRoster()
    if not IsInGuild() then C_Timer.After(5, Begin) end
  end,
  GUILD_ROSTER_UPDATE = function()
    if L.rosterQueued then return end
    L.rosterQueued = true
    C_Timer.After(1, function()
      L.rosterQueued = false
      L.RebuildRoster()
      Begin()
    end)
  end,
  CHAT_MSG_ADDON = L.Live.OnMessage,
  PLAYER_LEVEL_UP = function(level) if L.ready then L.Ach.OnLevel(level) end end,
  QUEST_TURNED_IN = function(id) L.Points.OnQuest(id) end,
  PLAYER_ENTERING_WORLD = function() if L.ready then L.Points.OnZone() end end,
  PLAYER_UNGHOST = function() if L.ready then L.Points.OnZone() end end,
  ZONE_CHANGED_NEW_AREA = function() if L.ready then L.Ach.Watch() end end,
  PLAYER_LOGOUT = function() if L.ready then L:MarkWeekSeen() end end,
}
L.bootHandlers = handlers

local frame = CreateFrame("Frame")
for event in pairs(handlers) do frame:RegisterEvent(event) end
frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)

function AshenBanner_OnCompartmentClick() L.ToggleWindow() end

SLASH_ASHENBANNER1, SLASH_ASHENBANNER2 = "/ashen", "/lve"
SlashCmdList["ASHENBANNER"] = function(msg)
  local cmd, rest = string.match(msg or "", "^(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd)
  if cmd == "" then return L.ToggleWindow() end
  if cmd == "so" or cmd == "shoutout" then return L.Live.Shoutout(rest) end
  if cmd == "raise" then return L.Raise.Go() end
  if cmd == "pyre" then
    for _, line in ipairs(L.Pyre.Lines()) do L.Print(line) end
    return
  end
  if cmd == "test" and L.Recruit.Mine() then return L.ToggleTest() end
  if cmd == "link" and L.Recruit.Mine() then return L.LinkTest() end
  if cmd == "recruit" and L.Recruit.Mine() then
    if not AshenBannerWindow:IsShown() then L.ToggleWindow() end
    return L.OpenPage("recruit")
  end
  if cmd == "bell" then return L.ToggleBell() end
  if cmd == "orders" then
    if not AshenBannerWindow:IsShown() then L.ToggleWindow() end
    return L.OpenPage("orders")
  end
  if cmd == "crafts" then
    L.Crafts.ReadSkills()
    L.Crafts.QuietScan()
    for _, line in ipairs(L.Crafts.Status()) do L.Print(line) end
    return
  end
  if cmd == "meter" then
    for _, line in ipairs(L.Records.Status()) do L.Print(line) end
    return
  end
  if cmd == "vouch" then return L.Ach.Vouch(rest) end
  if cmd == "minimap" then return L.ToggleMinimapButton() end
  if cmd == "scan" then return L.Scan() end
  if cmd == "delay" then
    if rest == "off" then LeafVE_Comm.off = true elseif rest == "on" then LeafVE_Comm.off = nil end
    for _, line in ipairs(LeafVE_Comm.DelayReport()) do L.Print(line) end
    return
  end
  if cmd == "check" then
    -- What to send back when testing a new game build.
    local missing = L.Combat.missing
    L.Print("Version " .. L.version .. ", character " .. tostring(L.Me()) .. ", week " .. L.WeekKey())
    L.Print("Missing game events: " .. (missing and table.concat(missing, ", ") or "none"))
    for _, line in ipairs(LeafVE_Comm.DelayReport()) do L.Print(line) end
    for _, line in ipairs(L.WeekSync:StatusLines()) do L.Print(line) end
    for _, line in ipairs(L.Ach.Report()) do L.Print(line) end
    for _, line in ipairs(L.Records.Status()) do L.Print(line) end
    for _, line in ipairs(L.Crafts.Status()) do L.Print(line) end
    return
  end
  L.Print("/ashen opens the window. /ashen so <name> gives a shoutout. /ashen raise raises the banner. /ashen pyre shows the monthly goal. /ashen orders opens work orders. " .. (L.Recruit.Mine() and "/ashen recruit opens recruiting. /ashen test shows every popup and title. " or "") .. "/ashen bell shows or hides the bell. /ashen crafts lists the professions it found. /ashen meter shows how the last boss fights were read. /ashen vouch <name> confirms someone joined at 15 or below (officers). /ashen minimap shows or hides the minimap button. /ashen check shows a status report. /ashen scan lists what the game tracks.")
end
