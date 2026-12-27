-- The Ashen Banner (WoW: Forever): shared server clock
-- Every guild member must agree on when a day and a week end. The PC clock
-- can't do that (time zones, wrong clocks), so days and weeks are cut at
-- midnight on the server's clock. Works on 1.12 and on WoW: Forever.

LeafVE_Clock = LeafVE_Clock or {}
local K = LeafVE_Clock
local DAY = 86400

local function Mod(a, b) return a - math.floor(a / b) * b end

-- Seconds since 1970. Uses the server's own clock where the client has one.
function K.Now()
  if type(GetServerTime) == "function" then
    local ts = tonumber(GetServerTime())
    if ts and ts > 0 then return ts end
  end
  return time()
end

-- Seconds to add to K.Now() to get the server's wall clock.
function K.Offset()
  local now = K.Now()
  if K.offset and K.checkedAt and now >= K.checkedAt and now - K.checkedAt < 60 then
    return K.offset
  end
  local raw = nil
  if type(GetGameTime) == "function" then
    local h, m = GetGameTime()
    h, m = tonumber(h), tonumber(m)
    -- Before login finishes the game reports 0:00; keep the last known value.
    if h and m and (h > 0 or m > 0 or K.offset) then
      raw = h * 3600 + m * 60 - Mod(now, DAY)
      if raw > 13.5 * 3600 then raw = raw - DAY end
      if raw < -10.5 * 3600 then raw = raw + DAY end
    end
  end
  if raw then
    K.checkedAt = now
    -- 12 minutes of slack stops a slightly wrong PC clock flapping the value.
    if not K.offset or math.abs(raw - K.offset) > 720 then
      K.offset = math.floor(raw / 900 + 0.5) * 900
    end
    return K.offset
  end
  if K.offset then return K.offset end
  -- Game clock not ready yet: fall back to this PC's time zone, uncached.
  local d = date("*t", now)
  raw = d.hour * 3600 + d.min * 60 - Mod(now, DAY)
  if raw > 13.5 * 3600 then raw = raw - DAY end
  if raw < -10.5 * 3600 then raw = raw + DAY end
  return math.floor(raw / 900 + 0.5) * 900
end

-- Days since 1970 <-> calendar date.
local function CivilFromDays(z)
  z = z + 719468
  local era = math.floor(z / 146097)
  local doe = z - era * 146097
  local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
  local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
  local mp = math.floor((5 * doy + 2) / 153)
  local d = doy - math.floor((153 * mp + 2) / 5) + 1
  local m = mp < 10 and mp + 3 or mp - 9
  local y = yoe + era * 400
  if m <= 2 then y = y + 1 end
  return y, m, d
end

local function DaysFromCivil(y, m, d)
  if m <= 2 then y = y - 1 end
  local era = math.floor(y / 400)
  local yoe = y - era * 400
  local mp = m > 2 and m - 3 or m + 9
  local doy = math.floor((153 * mp + 2) / 5) + d - 1
  local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
  return era * 146097 + doe - 719468
end

-- Server calendar date of a timestamp. wday: Sunday=1 ... Saturday=7.
function K.Date(ts)
  local days = math.floor((ts + K.Offset()) / DAY)
  local y, m, d = CivilFromDays(days)
  return { year = y, month = m, day = d, wday = Mod(days + 4, 7) + 1 }
end

-- Timestamp of server midnight at the start of a calendar date.
function K.Midnight(y, m, d)
  return DaysFromCivil(y, m, d) * DAY - K.Offset()
end

-- Weeks run Wednesday to Tuesday: start of the week holding ts.
function K.WeekStart(ts)
  local days = math.floor((ts + K.Offset()) / DAY)
  local sinceWednesday = Mod(days + 1, 7)
  return (days - sinceWednesday) * DAY - K.Offset()
end
