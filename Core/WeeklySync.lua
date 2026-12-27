-- The Ashen Banner (WoW: Forever): weekly winner sync
--
-- Problem: a member who was offline at reset only knows the points they saw
-- before logging off, so their addon used to crown the wrong champion.
--
-- How it works now:
--  1. When a week closes, each client freezes the points it knows into a ledger.
--  2. Clients compare short fingerprints of their ledgers and send only the
--     parts that differ, until everyone holds the same points.
--  3. After the collection window, the result is sealed once enough members
--     hold identical ledgers. One client alone can never seal.
--  4. Until a client has the sealed result it shows "Results pending" and
--     no names. Returning members get the sealed result from anyone online.
--
-- Messages (guild channel, all under 255 bytes):
--  WK2D:<week>:<through>:<8 bucket hashes, dash separated>   fingerprint
--  WK2R:<week>:<through>:<bucket>:<hash>:<i>:<n>:<records>   points
--  WK2Q:<week>[:<sealedAt>:<sealer>]                         ask for the result,
--                                                            or name the one held
--  WK2F:<week>:<sealedAt>:<sealer>:<i>:<n>:<bracket>:<name>:<L>:<G>:<S>:<level>

LeafVE.WeekSync = LeafVE.WeekSync or {}
local W = LeafVE.WeekSync
local H = LeafVE.WeekSyncHooks -- file-local helpers handed over by Core.lua

W.WINDOW = 24 * 3600        -- how long members can still turn in points
W.LATE_WINDOW = 72 * 3600   -- after this, one agreeing member is enough
W.AGREE_NEEDED = 3          -- other members that must hold the same ledger
W.COVER_GRACE = 30 * 60     -- someone must have been online this close to the end
W.ASK_EVERY = 180           -- seconds between requests while pending
W.DIGEST_EVERY = 300
W.ANNOUNCE_EVERY = 600      -- one member per guild names the sealed result this often
W.BUCKETS = 8
W.KEEP_WEEKS = 5
W.HASH_MOD = 16777213

W.agree = W.agree or {}
W.outbox = W.outbox or {}
W.incoming = W.incoming or {}

local function Mod(a, b) return a - math.floor(a / b) * b end
local function Cents(n) return math.floor((tonumber(n) or 0) * 100 + 0.5) end
local function Total(r) return r.L + r.G + r.S end

local function Store()
  H.EnsureDB()
  if type(LeafVE_DB.weekSync) ~= "table" then LeafVE_DB.weekSync = {} end
  local s = LeafVE_DB.weekSync
  if type(s.ledger) ~= "table" then s.ledger = {} end
  if type(s.sealed) ~= "table" then s.sealed = {} end
  if type(s.myLevel) ~= "table" then s.myLevel = {} end
  -- First week this client can vouch for. Earlier weeks (before the update, or
  -- a fresh install) are only ever received, never guessed from partial data.
  if not s.since then s.since = H.WeekKey() end
  return s
end

local function Me() return H.Me and H.Me() or H.ShortName(UnitName("player")) end

local function Hash(text)
  local h = 7
  for i = 1, string.len(text) do
    h = Mod(h * 31 + string.byte(text, i), W.HASH_MOD)
  end
  return h
end

-------------------------------------------------
-- Ledger
-------------------------------------------------

-- Points and level are settled separately, each by a rule that gives the same
-- answer whatever order copies arrive in. Points only go up during a week, so
-- the higher total is the more recent one.
local function BetterPoints(a, b)
  if Total(a) ~= Total(b) then return Total(a) > Total(b) end
  if a.L ~= b.L then return a.L > b.L end
  return a.G > b.G
end

-- The member's own report of their level wins (own = 1); otherwise the lowest
-- known one, because a level gained after reset must not move brackets.
local function BetterLevel(a, b)
  if a.level == b.level and a.own == b.own then return false end
  if a.level == 0 or b.level == 0 then return b.level == 0 and a.level > 0 end
  if a.own ~= b.own then return a.own > b.own end
  return a.level < b.level
end

local function Clean(name)
  name = H.ShortName(name)
  if not name or name == "" or string.find(name, "[:;,|=]") then return nil end
  return name
end

local function Merge(ledger, name, rec)
  if Total(rec) <= 0 then return false end
  if rec.level == 0 then rec.own = 0 end
  local cur = ledger.points[name]
  local changed = false
  if not cur then
    ledger.points[name] = rec
    changed = true
  else
    if BetterPoints(rec, cur) then
      cur.L, cur.G, cur.S = rec.L, rec.G, rec.S
      changed = true
    end
    if BetterLevel(rec, cur) then
      cur.level, cur.own = rec.level, rec.own
      changed = true
    end
  end
  if changed then ledger.hashes = nil end
  return changed
end

function W:Hashes(ledger)
  if ledger.hashes then return ledger.hashes end
  local out = {}
  for b = 1, self.BUCKETS do out[b] = 0 end
  for name, r in pairs(ledger.points) do
    local b = Mod(Hash(name), self.BUCKETS) + 1
    out[b] = Mod(out[b] + Hash(name .. ":" .. r.L .. ":" .. r.G .. ":" .. r.S .. ":" .. r.level .. ":" .. r.own), self.HASH_MOD)
  end
  ledger.hashes = out
  return out
end

-- Freeze what this client knows about a closed week. Must run before Core
-- deletes the old week's points.
function W:Capture(wk)
  local s = Store()
  if s.ledger[wk] or s.sealed[wk] then return s.ledger[wk] end
  if tonumber(wk) < tonumber(s.since) then return nil end
  local ledger = { points = {}, through = LeafVE:GetWeekDataThrough(wk) }
  local me = Me()

  local function Add(name, pts, own)
    local key = Clean(name)
    if not key or type(pts) ~= "table" then return end
    local level = tonumber(H.Level(key)) or 0
    if own == 1 then level = tonumber(s.myLevel[wk]) or level end
    Merge(ledger, key, { L = Cents(pts.L), G = Cents(pts.G), S = Cents(pts.S), level = level, own = own })
  end

  local shared = LeafVE_GlobalDB and LeafVE_GlobalDB.lboardCache and LeafVE_GlobalDB.lboardCache.weekly
  local sources = { LeafVE_DB.lboard.weekly[wk], shared and shared[wk], (AggForWeekKey(wk)) }
  for i = 1, 3 do
    if type(sources[i]) == "table" then
      for name, pts in pairs(sources[i]) do
        Add(name, pts, (me and H.SamePlayer(name, me)) and 1 or 0)
      end
    end
  end
  s.ledger[wk] = ledger
  return ledger
end

-------------------------------------------------
-- Champions
-------------------------------------------------
function W:Champions(ledger)
  local best = {}
  for name, r in pairs(ledger.points) do
    local bracket = H.Bracket(r.level)
    if bracket then
      local cur = best[bracket]
      if not cur or Total(r) > cur.sum
        or (Total(r) == cur.sum and string.lower(name) < string.lower(cur.name)) then
        best[bracket] = { name = name, sum = Total(r), L = r.L, G = r.G, S = r.S, level = r.level, bracket = bracket }
      end
    end
  end
  local out = {}
  for i = 1, #(LEAFVE_WEEKLY_LEVEL_BRACKETS) do
    local e = best[LEAFVE_WEEKLY_LEVEL_BRACKETS[i]]
    if e then table.insert(out, e) end
  end
  return out
end

function W:GetSealed(wk)
  return Store().sealed[tostring(wk)]
end

-- Store the official result. If two were ever made, everyone keeps the
-- earlier one, so the guild still ends up with a single answer.
function W:AcceptSeal(wk, sealedAt, sealer, champions)
  local s = Store()
  local cur = s.sealed[wk]
  if cur and (cur.sealedAt < sealedAt or (cur.sealedAt == sealedAt and cur.sealer <= sealer)) then
    return false
  end

  local reward = tonumber(LeafVE:GetWeeklyBracketChampionReward()) or 0
  local entries, overall = {}, nil
  for i = 1, #(champions) do
    local c = champions[i]
    local e = {
      rank = 1, bracket = c.bracket, level = c.level, name = c.name, reward = reward,
      L = c.L / 100, G = c.G / 100, S = c.S / 100, total = (c.L + c.G + c.S) / 100,
    }
    e.message = LeafVE:BuildWeeklyRecapPersonalMessage(e, wk)
    entries[i] = e
    if not overall or e.total > overall.total then overall = e end
  end
  s.sealed[wk] = {
    weekKey = wk, format = "level_brackets_v1", entries = entries, reward = reward,
    name = overall and overall.name or nil, total = overall and overall.total or 0,
    L = overall and overall.L or 0, G = overall and overall.G or 0, S = overall and overall.S or 0,
    capturedAt = sealedAt, sealedAt = sealedAt, sealer = sealer,
    -- Older addon versions read this field: a sealed week is complete.
    dataThrough = LeafVE:GetWeekEndTS(wk) or sealedAt,
  }
  s.ledger[wk] = nil
  self.agree[wk] = nil

  local recap = LeafVE_DB.weeklyRecap
  recap.byWeek[wk] = s.sealed[wk]
  if (tonumber(wk) or 0) >= (tonumber(recap.lastWinnerWeek) or 0) then
    recap.lastWinner = s.sealed[wk]
    recap.lastWinnerWeek = wk
  end
  self:RefreshPanel(wk)
  if not cur then LeafVE.Fire("SEALED", entries) end
  if cur and wk == PreviousWeekKey() then
    -- A corrected result must be shown even if the old one was already seen.
    recap.noticeSeenByPlayer[string.lower(Me() or "")] = nil
  end
  return true
end

function W:RefreshPanel() LeafVE.Fire("RESULT") end

function W:PendingText(wk)
  if tonumber(wk) < tonumber(Store().since) then
    return "No confirmed result for last week yet."
  end
  local weekEnd = LeafVE:GetWeekEndTS(wk) or 0
  local left = weekEnd + self.WINDOW - H.Now()
  if left > 0 then
    local hours = math.ceil(left / 3600)
    return "Results pending. Final in about " .. hours .. (hours == 1 and " hour." or " hours.")
  end
  return "Results pending. Waiting for guildmates to confirm."
end

-------------------------------------------------
-- Sending
-------------------------------------------------
local function Send(msg) LeafVE_SendAddonMessage("LeafVE", msg, "GUILD") end

-- Delayed sends let one member answer for everyone: whoever is first is heard
-- by the rest, who then cancel their own copy.
function W:Later(key, minDelay, maxDelay, fn)
  if self.outbox[key] then return end
  self.outbox[key] = { at = GetTime() + minDelay + math.random() * (maxDelay - minDelay), fn = fn }
end

function W:SendDigest(wk)
  local ledger = Store().ledger[wk]
  if not ledger then return end
  local h = self:Hashes(ledger)
  local text = tostring(h[1])
  for b = 2, self.BUCKETS do text = text .. "-" .. h[b] end
  Send("WK2D:" .. wk .. ":" .. string.format("%.0f", ledger.through or 0) .. ":" .. text)
end

function W:SendBucket(wk, bucket)
  local ledger = Store().ledger[wk]
  if not ledger then return end
  local hash = self:Hashes(ledger)[bucket]
  local chunks, cur = {}, ""
  for name, r in pairs(ledger.points) do
    if Mod(Hash(name), self.BUCKETS) + 1 == bucket then
      local rec = name .. "=" .. r.L .. "," .. r.G .. "," .. r.S .. "," .. r.level .. "," .. r.own
      if cur ~= "" and string.len(cur) + 1 + string.len(rec) > 190 then
        table.insert(chunks, cur)
        cur = ""
      end
      cur = cur == "" and rec or (cur .. ";" .. rec)
    end
  end
  if cur ~= "" then table.insert(chunks, cur) end
  local n = #(chunks)
  for i = 1, n do
    Send("WK2R:" .. wk .. ":" .. string.format("%.0f", ledger.through or 0) .. ":" .. bucket .. ":" .. hash .. ":" .. i .. ":" .. n .. ":" .. chunks[i])
  end
end

function W:SendSeal(wk)
  local r = self:GetSealed(wk)
  if not r then return end
  local head = "WK2F:" .. wk .. ":" .. string.format("%.0f", r.sealedAt) .. ":" .. r.sealer .. ":"
  local n = #(r.entries)
  if n == 0 then
    Send(head .. "0:0::::::")
    return
  end
  for i = 1, n do
    local e = r.entries[i]
    Send(head .. i .. ":" .. n .. ":" .. e.bracket .. ":" .. e.name .. ":" .. Cents(e.L) .. ":" .. Cents(e.G) .. ":" .. Cents(e.S) .. ":" .. (e.level or 0))
  end
end

-------------------------------------------------
-- Receiving
-------------------------------------------------
local function Split(text, sep)
  local out, from = {}, 1
  while true do
    local at = string.find(text, sep, from, true)
    if not at then
      table.insert(out, string.sub(text, from))
      return out
    end
    table.insert(out, string.sub(text, from, at - 1))
    from = at + 1
  end
end

local function Whole(text, max)
  if not string.find(text or "", "^%d+$") then return nil end
  local n = tonumber(text)
  if n > max then return nil end
  return n
end

function W:ValidWeek(wk)
  if not string.find(wk or "", "^%d%d%d%d%d%d%d%d$") then return false end
  local weekEnd = LeafVE:GetWeekEndTS(wk)
  local now = H.Now()
  if not weekEnd or weekEnd > now + 60 then return false end
  return now - weekEnd < self.KEEP_WEEKS * 7 * 86400
end

function W:OnMessage(cmd, message, channel, sender)
  if channel ~= "GUILD" then return end
  local me = Me()
  if not me or H.SamePlayer(sender, me) then return end
  local f = Split(message, ":")
  local wk = f[2]
  if not self:ValidWeek(wk) then return end

  local sealed = self:GetSealed(wk)
  if cmd == "WK2Q" and f[3] then
    -- They named the result they hold. Same one: no need to announce ours.
    -- A later duplicate: send ours. An earlier one: ask them for it.
    local at, by = Whole(f[3], 99999999999), Clean(f[4])
    if not at or not by then return end
    if sealed and sealed.sealedAt == at and sealed.sealer == by then
      self.announceAt = GetTime() + self.ANNOUNCE_EVERY + math.random() * 60
    elseif sealed and (sealed.sealedAt < at or (sealed.sealedAt == at and sealed.sealer < by)) then
      self:Later("F" .. wk, 0.5, 6, function() W:SendSeal(wk) end)
    else
      self:Later("Q" .. wk, 0.5, 6, function() Send("WK2Q:" .. wk) end)
    end
    return
  end
  if cmd == "WK2Q" or (cmd == "WK2D" and sealed) then
    if sealed then
      self:Later("F" .. wk, 0.5, 6, function() W:SendSeal(wk) end)
    end
    return
  end
  if cmd == "WK2F" then return self:OnSeal(wk, f, sender) end
  if self:GetSealed(wk) then return end

  local ledger = Store().ledger[wk]
  if not ledger then
    -- Only last week is still open; older unsealed weeks are not rebuilt.
    if wk ~= PreviousWeekKey() then return end
    ledger = self:Capture(wk)
    if not ledger then return end
  end
  if cmd == "WK2D" then return self:OnDigest(wk, ledger, f, sender) end
  if cmd == "WK2R" then return self:OnRecords(wk, ledger, f, sender) end
end

local function TakeThrough(wk, ledger, text)
  local through = Whole(text, 99999999999)
  local weekEnd = LeafVE:GetWeekEndTS(wk)
  if through and weekEnd then
    ledger.through = math.max(ledger.through or 0, math.min(through, weekEnd))
  end
end

function W:OnDigest(wk, ledger, f, sender)
  local theirs = Split(f[4] or "", "-")
  if #(theirs) ~= self.BUCKETS then return end
  TakeThrough(wk, ledger, f[3])
  local mine = self:Hashes(ledger)
  local same = true
  for b = 1, self.BUCKETS do
    if tostring(mine[b]) ~= theirs[b] then
      same = false
      if mine[b] ~= 0 then
        local bucket = b
        self:Later("R" .. wk .. ":" .. b, 0.5, 8, function() W:SendBucket(wk, bucket) end)
      else
        -- We have nothing here to send; our own fingerprint asks for theirs.
        self:Later("D" .. wk, 1, 10, function() W:SendDigest(wk) end)
      end
    end
  end
  self.agree[wk] = self.agree[wk] or {}
  self.agree[wk][sender] = same and f[4] or nil
end

function W:OnRecords(wk, ledger, f, sender)
  local bucket, hash = Whole(f[4], self.BUCKETS), Whole(f[5], self.HASH_MOD)
  local i, n = Whole(f[6], 200), Whole(f[7], 200)
  if not bucket or bucket < 1 or not hash or not i or not n or i < 1 or i > n then return end
  TakeThrough(wk, ledger, f[3])

  local changed = false
  local recs = Split(f[8] or "", ";")
  for r = 1, #(recs) do
    local eq = string.find(recs[r], "=", 1, true)
    local name = eq and Clean(string.sub(recs[r], 1, eq - 1))
    local v = eq and Split(string.sub(recs[r], eq + 1), ",") or {}
    local L, G, S = Whole(v[1], 99999999), Whole(v[2], 99999999), Whole(v[3], 99999999)
    local level, own = Whole(v[4], 60), Whole(v[5], 1)
    if name and L and G and S and level and own then
      if Merge(ledger, name, { L = L, G = G, S = S, level = level, own = own }) then changed = true end
    end
  end

  local key = "R" .. wk .. ":" .. bucket
  -- Someone just sent exactly what we were about to send.
  if self.outbox[key] and self:Hashes(ledger)[bucket] == hash then self.outbox[key] = nil end
  -- Our fingerprint moved: tell the others, which also confirms agreement.
  if changed or i == n then
    self:Later("D" .. wk, 3, 12, function() W:SendDigest(wk) end)
  end
end

function W:OnSeal(wk, f, sender)
  local sealedAt, sealer = Whole(f[3], 99999999999), Clean(f[4])
  local i, n = Whole(f[5], 20), Whole(f[6], 20)
  if not sealedAt or not sealer or not i or not n or i > n or (n > 0 and i < 1) then return end
  -- Reject results sealed before the window closed or in the future.
  local weekEnd = LeafVE:GetWeekEndTS(wk)
  if sealedAt < weekEnd + self.WINDOW - 60 or sealedAt > H.Now() + 900 then return end

  local mine = self:GetSealed(wk)
  if mine and mine.sealedAt == sealedAt and mine.sealer == sealer then
    if i == n then self.outbox["F" .. wk] = nil end -- already answered
    return
  end
  if mine and (mine.sealedAt < sealedAt or (mine.sealedAt == sealedAt and mine.sealer < sealer)) then
    -- They hold a later duplicate: send them the one that counts.
    self:Later("F" .. wk, 0.5, 6, function() W:SendSeal(wk) end)
    return
  end
  if n == 0 then
    self:AcceptSeal(wk, sealedAt, sealer, {})
    return
  end

  local key = sender .. ":" .. wk .. ":" .. sealedAt .. ":" .. sealer
  local buf = self.incoming[key]
  if not buf or buf.n ~= n then
    buf = { n = n, got = 0, list = {} }
    self.incoming[key] = buf
  end
  local name = Clean(f[8])
  local L, G, S, level = Whole(f[9], 99999999), Whole(f[10], 99999999), Whole(f[11], 99999999), Whole(f[12], 60)
  if not name or not L or not G or not S or not level or H.Bracket(level) ~= f[7] then return end
  if not buf.list[i] then buf.got = buf.got + 1 end
  buf.list[i] = { bracket = f[7], name = name, L = L, G = G, S = S, level = level }
  if buf.got == n then
    self.incoming[key] = nil
    self:AcceptSeal(wk, sealedAt, sealer, buf.list)
  end
end

-------------------------------------------------
-- Sealing
-------------------------------------------------
function W:AgreeCount(wk, ledger)
  local h = self:Hashes(ledger)
  local text = tostring(h[1])
  for b = 2, self.BUCKETS do text = text .. "-" .. h[b] end
  local n = 0
  for _, theirs in pairs(self.agree[wk] or {}) do
    if theirs == text then n = n + 1 end
  end
  return n
end

function W:CanSeal(wk)
  local ledger = Store().ledger[wk]
  local weekEnd = LeafVE:GetWeekEndTS(wk)
  if not ledger or not weekEnd or self:GetSealed(wk) then return false end
  local age = H.Now() - weekEnd
  if age < self.WINDOW then return false end
  local late = age >= self.LATE_WINDOW
  -- Several members who were all away must not confirm each other's old data.
  if not late and (ledger.through or 0) < weekEnd - self.COVER_GRACE then return false end
  return self:AgreeCount(wk, ledger) >= (late and 1 or self.AGREE_NEEDED)
end

function W:TrySeal(wk)
  if not self:CanSeal(wk) then return end
  self:Later("SEAL" .. wk, 5, 45, function()
    if not W:CanSeal(wk) then return end -- someone else sealed first
    local champions = W:Champions(Store().ledger[wk])
    if W:AcceptSeal(wk, H.Now(), Me(), champions) then W:SendSeal(wk) end
  end)
end

-------------------------------------------------
-- Clock
-------------------------------------------------
function W:Prune()
  local s = Store()
  local oldest = H.Now() - self.KEEP_WEEKS * 7 * 86400
  local prev = PreviousWeekKey()
  self.incoming = {}
  for wk in pairs(s.ledger) do
    if wk ~= prev then s.ledger[wk] = nil end
  end
  local lists = { s.sealed, s.myLevel }
  for i = 1, 2 do
    for wk in pairs(lists[i]) do
      local weekEnd = LeafVE:GetWeekEndTS(wk)
      if not weekEnd or weekEnd < oldest then lists[i][wk] = nil end
    end
  end
end

function W:Tick()
  if not self.ready then return end
  local now = GetTime()

  if now >= (self.slowAt or 0) then
    self.slowAt = now + 20
    local wk = H.WeekKey()
    local s = Store()
    local level = UnitLevel and tonumber(UnitLevel("player"))
    if level and level > 0 then s.myLevel[wk] = level end
    if self.lastWeek ~= wk then
      self.lastWeek = wk
      LeafVE:PurgeStaleWeeklyData()
      self:Prune()
      self.askAt, self.digestAt = 0, 0
    end
    self:Capture(PreviousWeekKey())
  end

  -- Nothing leaves while in combat, a raid or an instance.
  if LeafVE.perf and LeafVE.perf.quiet then return end
  if not H.InGuild() then return end
  if now >= self.popupAt then
    self.popupAt = now + 10
    LeafVE:MaybeShowWeeklyRecapPopup(false)
  end

  local prev = PreviousWeekKey()
  if not self:GetSealed(prev) then
    if now >= (self.askAt or 0) then
      self.askAt = now + self.ASK_EVERY + math.random() * 30
      local weekEnd = LeafVE:GetWeekEndTS(prev)
      if weekEnd and H.Now() >= weekEnd + self.WINDOW then Send("WK2Q:" .. prev) end
    end
    if now >= (self.digestAt or 0) then
      self.digestAt = now + self.DIGEST_EVERY + math.random() * 60
      self:Later("D" .. prev, 0, 5, function() W:SendDigest(prev) end)
    end
    self:TrySeal(prev)
  elseif now >= (self.announceAt or 0) then
    -- Catches the rare case where lost messages left two results in the guild.
    self.announceAt = now + self.ANNOUNCE_EVERY + math.random() * 60
    local r = self:GetSealed(prev)
    Send("WK2Q:" .. prev .. ":" .. string.format("%.0f", r.sealedAt) .. ":" .. r.sealer)
  end

  local due = {}
  for key, job in pairs(self.outbox) do
    if now >= job.at then table.insert(due, key) end
  end
  for i = 1, #(due) do
    local job = self.outbox[due[i]]
    if job then
      self.outbox[due[i]] = nil
      job.fn()
    end
  end
end

function W:OnLogin()
  self.ready = true
  self.slowAt, self.askAt, self.digestAt = 0, GetTime() + 6, GetTime() + 8
  self.popupAt = GetTime() + 24
  self.announceAt = GetTime() + 15 + math.random() * 45
end

-- A member who resets their own data also leaves the open ledger.
function W:ForgetPlayer(name)
  local key = Clean(name)
  local s = Store()
  for _, ledger in pairs(s.ledger) do
    if key and ledger.points[key] then
      ledger.points[key] = nil
      ledger.hashes = nil
    end
  end
end

function W:StatusLines()
  local wk = PreviousWeekKey()
  local r = self:GetSealed(wk)
  if r then
    return { "Week " .. wk .. ": final, sealed by " .. r.sealer .. "." }
  end
  local ledger = Store().ledger[wk]
  local count = 0
  if ledger then for _ in pairs(ledger.points) do count = count + 1 end end
  return {
    "Week " .. wk .. ": " .. self:PendingText(wk),
    "Members with points: " .. count .. ". Guildmates agreeing: " .. (ledger and self:AgreeCount(wk, ledger) or 0) .. " of " .. self.AGREE_NEEDED .. " needed.",
  }
end

-------------------------------------------------
-- Replace the old recap functions in Core.lua
-------------------------------------------------

-- Core calls this just before deleting an old week's points.
function LeafVE:SnapshotWeeklyLeaderboardWinner(wk)
  wk = tostring(wk or "")
  if wk == "" then return nil end
  if wk == PreviousWeekKey() then W:Capture(wk) end
  return W:GetSealed(wk)
end

function LeafVE:GetCachedWeeklyWinnerSnapshot(wk)
  return W:GetSealed(tostring(wk or PreviousWeekKey()))
end

function LeafVE:IsWeeklyRecapSnapshotFinal(snapshot)
  return type(snapshot) == "table" and snapshot.sealedAt ~= nil
end

-- Older versions guess winners from partial data, so their results are ignored.
function LeafVE:ReceiveWeeklyRecapEntry() end
function LeafVE:RequestWeeklyRecapSync() end

local OldTopText = LeafVE.BuildWeeklyTopShinobisText
function LeafVE:BuildWeeklyTopShinobisText(snapshot)
  if type(snapshot) ~= "table" then
    return "|cFF888888" .. W:PendingText(PreviousWeekKey()) .. "|r"
  end
  return OldTopText(self, snapshot)
end

function LeafVE:MaybeShowWeeklyRecapPopup(force)
  H.EnsureDB()
  local me = Me()
  if not me then return false end
  local seen = LeafVE_DB.weeklyRecap.noticeSeenByPlayer
  local current = H.WeekKey()
  if not force and tostring(seen[string.lower(me)] or "") == current then return false end
  local result = W:GetSealed(PreviousWeekKey())
  if not result or #(result.entries) < 1 then return false end
  seen[string.lower(me)] = current
  self:ShowInfoPopup(self:BuildWeeklyRecapPopupMessage(me, result))
  return true
end

W.frame = W.frame or CreateFrame("Frame")
W.frame.nextAt = 0
W.frame:SetScript("OnUpdate", function()
  local now = GetTime()
  if now < W.frame.nextAt then return end
  W.frame.nextAt = now + 0.5
  W:Tick()
end)

SLASH_LVESYNC1 = "/lvesync"
SlashCmdList["LVESYNC"] = function()
  local lines = W:StatusLines()
  for i = 1, #(lines) do
    DEFAULT_CHAT_FRAME:AddMessage("|cFFD8A24A[Ashened Banner]|r " .. lines[i])
  end
end
