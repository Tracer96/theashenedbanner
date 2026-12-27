-- The Ashen Banner (WoW: Forever): combat tracking without the combat log.
--
-- Old source (1.12)                     New source (Forever)
--  boss death text                       ENCOUNTER_END with its kill/wipe flag
--  world boss death text                 UNIT_DIED on a boss this group targeted
--  "You have slain X"                    PARTY_KILL, by creature ID
--  honor gain text                       PLAYER_PVP_KILLS_CHANGED + lifetime total
--  "You fall for X damage"               IsFalling() just before death
--  "You suffocate for X damage"          the game's breath timer at zero

local Secret = LeafVE.Secret
local C = {}
LeafVE.Combat = C

-- World bosses have no instance encounter, so they are matched by name.
C.WORLD_BOSSES = {
  ["Azuregos"] = true, ["Lord Kazzak"] = true, ["Emeriss"] = true,
  ["Lethon"] = true, ["Taerar"] = true, ["Ysondre"] = true,
}
C.DEDUP = 30

local recent = {}   -- boss -> GetTime() of the last credit
local engaged = {}  -- unit ID -> { name, at } for world bosses this group targeted
local lastFall = -100
local breathOn = false

local function Tally()
  local t = LeafVE.EnsureDB().tally
  t.kills = t.kills or 0
  t.creatures = t.creatures or {}
  t.bosses = t.bosses or {}
  return t
end

-------------------------------------------------
-- Bosses
-------------------------------------------------
local function BossDown(key, name, isRaid, ids, names)
  local now = GetTime()
  if recent[key] and now - recent[key] < C.DEDUP then return end
  recent[key] = now
  local t = Tally()
  local b = t.bosses[key] or { n = 0 }
  b.n, b.name, b.at = b.n + 1, name, LeafVE_Clock.Now()
  t.bosses[key] = b
  LeafVE.Fire("BOSS_DOWN", key, name, isRaid, ids, names)
end

function C.OnEncounterStart(id)
  if not Secret(id) and id then LeafVE.Fire("BOSS_START", "e" .. id) end
end

-- Creature IDs and names of the bosses in the fight, when the game shares them.
local function BossIDs(units)
  local ids, names = {}, {}
  pcall(function()
    for _, u in ipairs(units) do
      if u.creatureID and not Secret(u.creatureID) then table.insert(ids, u.creatureID) end
      if u.creatureName and not Secret(u.creatureName) then table.insert(names, u.creatureName) end
    end
  end)
  return ids, names
end

function C.OnEncounterEnd(id, name, _, _, success, units)
  if Secret(id) or Secret(success) then return end
  if Secret(name) or not name then name = "Encounter " .. id end
  local _, kind = IsInInstance()
  if success ~= 1 then
    LeafVE.Fire("BOSS_WIPE", "e" .. id, name, kind == "raid")
    return
  end
  BossDown("e" .. id, name, kind == "raid", BossIDs(units))
end

-------------------------------------------------
-- Creatures
-------------------------------------------------
local function CreatureID(guid)
  local kind, id = string.match(guid, "^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
end

-- Remember names from units we can see, so kills can be shown by name.
local function LearnName(unit)
  if not UnitExists(unit) then return end
  local guid, name = UnitGUID(unit), UnitName(unit)
  if not guid or not name or Secret(guid) or Secret(name) then return end
  local id = CreatureID(guid)
  if not id then return end
  C.names = C.names or {}
  C.names[id] = name
  if C.WORLD_BOSSES[name] then engaged[guid] = { name = name, at = GetTime() } end
end

function C.OnPartyKill(attacker, target)
  local t = Tally()
  if Secret(target) then
    -- The game hid which creature it was; the kill itself still counts.
    t.kills = t.kills + 1
    LeafVE.Fire("KILL")
    return
  end
  local id = target and CreatureID(target)
  if not id then return end -- players are counted as honorable kills
  t.kills = t.kills + 1
  local c = t.creatures[id] or { n = 0 }
  c.n = c.n + 1
  c.name = C.names and C.names[id] or c.name
  t.creatures[id] = c
  LeafVE.Fire("KILL", id, c.name)
end

function C.OnUnitDied(guid)
  if Secret(guid) or not guid then return end
  local boss = engaged[guid]
  if not boss then return end
  engaged[guid] = nil
  if GetTime() - boss.at < 600 then BossDown("w" .. boss.name, boss.name, true) end
end

-------------------------------------------------
-- Honorable kills
-------------------------------------------------
local function LifetimeKills()
  local hk = GetPVPLifetimeStats()
  if Secret(hk) then return nil end
  return tonumber(hk)
end

function C.CheckHonor()
  local hk = LifetimeKills()
  if not hk then return end
  local t = Tally()
  local before = t.honorKills
  t.honorKills = hk
  if before and hk > before then LeafVE.Fire("HONOR_KILLS", hk - before) end
end

-- A finished battleground, and whether this character's side won it.
function C.OnMatch(winner)
  local _, kind = IsInInstance()
  if kind ~= "pvp" or Secret(winner) or type(GetBattlefieldArenaFaction) ~= "function" then return end
  local side = GetBattlefieldArenaFaction()
  if Secret(side) or side == nil then return end
  local mates = 0
  for _, unit in ipairs((LeafVE.OtherUnits())) do
    local yes = UnitIsInMyGuild(unit)
    if not Secret(yes) and yes then mates = mates + 1 end
  end
  LeafVE.Fire("BATTLEGROUND", winner == side, mates, (select(8, GetInstanceInfo())))
end

-------------------------------------------------
-- How this character died
-------------------------------------------------
function C.OnDeath()
  local t = Tally()
  t.deaths = (t.deaths or 0) + 1
  local cause = "other"
  if breathOn and (GetMirrorTimerProgress("BREATH") or 1) <= 0 then
    t.drownings = (t.drownings or 0) + 1
    cause = "drowned"
  elseif not C.wasFighting and GetTime() - lastFall < 1 then
    t.falls = (t.falls or 0) + 1
    cause = "fell"
  end
  LeafVE.Fire("DIED", cause)
end

-------------------------------------------------
-- Events
-------------------------------------------------
local handlers = {
  ENCOUNTER_START = C.OnEncounterStart,
  ENCOUNTER_END = C.OnEncounterEnd,
  PARTY_KILL = C.OnPartyKill,
  UNIT_DIED = C.OnUnitDied,
  PLAYER_PVP_KILLS_CHANGED = function() C_Timer.After(1, C.CheckHonor) end,
  PVP_MATCH_COMPLETE = C.OnMatch,
  PLAYER_DEAD = C.OnDeath,
  PLAYER_TARGET_CHANGED = function() LearnName("target") end,
  UPDATE_MOUSEOVER_UNIT = function() LearnName("mouseover") end,
  NAME_PLATE_UNIT_ADDED = function(unit) LearnName(unit) end,
  MIRROR_TIMER_START = function(timer) if timer == "BREATH" then breathOn = true end end,
  MIRROR_TIMER_STOP = function(timer) if timer == "BREATH" then breathOn = false end end,
  PLAYER_ALIVE = function() breathOn = false end,
}
C.handlers = handlers

local frame = CreateFrame("Frame")
frame:SetScript("OnEvent", function(_, event, ...) handlers[event](...) end)
C.frame = frame

function C.Start()
  for event in pairs(handlers) do
    -- An event missing from this client build must not stop the others.
    if not pcall(frame.RegisterEvent, frame, event) then
      C.missing = C.missing or {}
      table.insert(C.missing, event)
    end
  end
  C.CheckHonor()
  C_Timer.NewTicker(0.25, C.Watch)
end

-- Falling, and whether a fight was on, both from just before a death.
function C.Watch()
  if UnitIsDeadOrGhost("player") then return end
  if IsFalling() then lastFall = GetTime() end
  C.wasFighting = UnitAffectingCombat("player") and true or false
end
