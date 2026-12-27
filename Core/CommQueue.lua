-- The Ashen Banner (WoW: Forever): outgoing addon message queue
-- WoW: Forever allows a burst of 10 messages per prefix, then about one per
-- second, and drops the rest. This queue paces them so nothing is lost.
-- On 1.12, which has no such limit, messages go straight out as before.

LeafVE_Comm = LeafVE_Comm or {}
local Q = LeafVE_Comm
Q.BURST = 8
Q.PER_SECOND = 0.9
Q.MAX_QUEUED = 400
Q.items = Q.items or {}
Q.buckets = Q.buckets or {}
Q.dropped = Q.dropped or 0

local THROTTLED = { [3] = true, [8] = true, [9] = true, [11] = true }

local function Modern()
  return type(C_ChatInfo) == "table" and type(C_ChatInfo.SendAddonMessage) == "function"
end

local function Bucket(prefix)
  local now = GetTime()
  local b = Q.buckets[prefix]
  if not b then
    b = { tokens = Q.BURST, at = now }
    Q.buckets[prefix] = b
  end
  b.tokens = math.min(Q.BURST, b.tokens + (now - b.at) * Q.PER_SECOND)
  b.at = now
  return b
end

-- True when the message is finished with (sent, or can never be sent).
local function Transmit(item)
  local result = C_ChatInfo.SendAddonMessage(item.prefix, item.msg, item.chatType, item.target)
  if result == false or THROTTLED[result] then return false end
  return true
end

-- Typed chat always goes first: background messages wait while the chat box is
-- open and for a few seconds after something is sent (never more than a minute).
local heldSince
local function Yield()
  local now = GetTime()
  local fn = ChatFrameUtil and ChatFrameUtil.GetActiveWindow
  if (fn and fn()) or now - (Q.typedAt or -99) < 3 then
    heldSince = heldSince or now
    return now - heldSince < 60
  end
  heldSince = nil
  return false
end

-- How long typed chat takes to come back from the server.
Q.times = {}
local sent = {}
local BACK = { CHAT_MSG_GUILD = "GUILD", CHAT_MSG_SAY = "SAY", CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY", CHAT_MSG_YELL = "YELL" }
if hooksecurefunc and C_ChatInfo and C_ChatInfo.SendChatMessage then
  hooksecurefunc(C_ChatInfo, "SendChatMessage", function(_, kind)
    Q.typedAt = GetTime()
    if type(kind) == "string" then
      sent[kind] = sent[kind] or {}
      table.insert(sent[kind], Q.typedAt)
      if #sent[kind] > 20 then table.remove(sent[kind], 1) end
    end
  end)
  local ears = CreateFrame("Frame")
  for event in pairs(BACK) do ears:RegisterEvent(event) end
  ears:SetScript("OnEvent", function(_, event, _, sender)
    local list, me = sent[BACK[event]], LeafVE and LeafVE.Me and LeafVE.Me()
    if not list or not list[1] or not me or LeafVE.Secret(sender) or not LeafVE.SamePlayer(sender, me) then return end
    table.insert(Q.times, { kind = BACK[event], took = GetTime() - table.remove(list, 1) })
    if #Q.times > 5 then table.remove(Q.times, 1) end
  end)
end

function Q.DelayReport()
  local out = {}
  for _, t in ipairs(Q.times) do table.insert(out, string.format("%s %.1f s", string.lower(t.kind), t.took)) end
  local _, _, home, world = GetNetStats()
  return {
    "Your last messages took: " .. (#out > 0 and table.concat(out, ", ") or "none yet. Say something in guild chat, then type this again."),
    "Lag: " .. (home or 0) .. " ms home, " .. (world or 0) .. " ms world. Addon messages: " .. (Q.sent or 0) .. " sent since login, " .. #Q.items .. " waiting" .. (Q.off and " (switched off)" or "") .. ".",
  }
end

function Q.Pump()
  if Q.off or Yield() then return end
  local blocked = {}
  local i = 1
  while Q.items[i] do
    local item = Q.items[i]
    local b = Bucket(item.prefix)
    if blocked[item.prefix] or b.tokens < 1 then
      blocked[item.prefix] = true
      i = i + 1
    elseif Transmit(item) then
      b.tokens = b.tokens - 1
      Q.sent = (Q.sent or 0) + 1
      table.remove(Q.items, i)
    else
      -- The game refused it (throttle or a boss-fight lockdown): wait, keep order.
      b.tokens = -2
      blocked[item.prefix] = true
      i = i + 1
    end
  end
  if not Q.items[1] and Q.frame then Q.frame:Hide() end
end

function LeafVE_SendAddonMessage(prefix, msg, chatType, target)
  if not Modern() then
    if type(SendAddonMessage) == "function" then
      SendAddonMessage(prefix, msg, chatType, target)
    end
    return
  end

  local count = 0
  for i = 1, #(Q.items) do
    local it = Q.items[i]
    count = count + 1
    if it.msg == msg and it.prefix == prefix and it.chatType == chatType and it.target == target then
      return -- the same message is already waiting
    end
  end
  if count >= Q.MAX_QUEUED then
    Q.dropped = Q.dropped + 1
    return
  end
  table.insert(Q.items, { prefix = prefix, msg = msg, chatType = chatType, target = target })

  if not Q.frame then
    Q.frame = CreateFrame("Frame")
    Q.frame.nextAt = 0
    Q.frame:SetScript("OnUpdate", function()
      local now = GetTime()
      if now < Q.frame.nextAt then return end
      Q.frame.nextAt = now + 0.2
      Q.Pump()
    end)
  end
  Q.frame:Show()
  Q.Pump()
end

-- Modern clients only deliver prefixes that were registered first.
if type(C_ChatInfo) == "table" and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
  C_ChatInfo.RegisterAddonMessagePrefix("LeafVE")
end
