-- Gamble Mate: Hardened Group Sync (Throttled Addon Messages, Private WHISPER Hands, & Group Chat)
local _, FG = ...

local Comm = {}
FG.Comm = Comm

Comm.syncedPeers = {} -- [fullName] = { version = string, lastSeen = number }
Comm._handlers = {}
Comm._chunkBuffers = {}
Comm._msgSeq = 0
Comm._salt = string.format("%x", math.random(4096, 65535))
Comm._sendQueue = {}
Comm._draining = false
Comm._wasInGroup = false
Comm._lastAutoPing = 0
Comm._lastMemberCount = 0
Comm._prefixOk = false
Comm._debugSync = false
Comm._lastSendStatus = "none"

local MAX_CHUNK_PAYLOAD = 200 -- Safely under WoW's 255-byte addon message cap
local MAX_CHUNKS = 50
local BUFFER_TTL = 12 -- Expire incomplete reassembly buffers after 12s
local SEND_PACE_SEC = 0.08
local LOCKDOWN_PROBE_SEC = 5 -- Re-check interval while the client blocks addon messages
local MAX_THROTTLE_WAITS = 30 -- About a minute; the allowance refills every second, so longer is not a throttle
local HELD_ACTION_TTL = 60 -- A click made this long before messages resume is no longer intended

local ALLOWED_ADDON_CHANNELS = {
    PARTY = true,
    RAID = true,
    INSTANCE_CHAT = true,
}

local GROUP_TYPES = {
    PING = true, PONG = true, STATE = true, HOST_END = true, JOIN = true,
    LEAVE = true, ACT = true, SIDE = true, RACE_CFG = true, RAIL = true,
    VOTE = true, TUG_PULL = true, TUG_SYNC = true, PAUSE = true, COMBAT = true,
}

local ALLOWED_WHISPER_TYPES = {
    HAND = true, -- Invisible per-player private Poker hand delivery
}

local ALLOWED_GUILD_TYPES = {
    GUILD_REQ  = true, -- Request guildmates' Gamble Mate Ledger summaries
    GUILD_STAT = true, -- Broadcast own Ledger summary + equity curve to Guild
}

-- Only the newest unsent copy matters, so these never pile up behind a throttle.
local COALESCE_TYPES = {
    PING = true, PONG = true, PAUSE = true, COMBAT = true, TUG_SYNC = true, TUG_PULL = true,
    GUILD_REQ = true, GUILD_STAT = true,
}

-- Rebuilt from the live table after a lockdown (see ResyncAfterLockdown), so never held.
local REBUILT_TYPES = {
    HAND = true, PAUSE = true, TUG_SYNC = true, TUG_PULL = true, PING = true, PONG = true,
}

local HELD_ACTION_TYPES = {
    JOIN = true, ACT = true, SIDE = true, RACE_CFG = true, RAIL = true, VOTE = true,
}

-- "LOCKDOWN" and "THROTTLE" clear by themselves. Every other failure is treated as permanent.
local function GetHoldReason(result)
    if not (C_Timer and C_Timer.After) then return nil end
    local codes = Enum and Enum.SendAddonMessageResult or {}
    if result == (codes.AddOnMessageLockdown or 11) then return "LOCKDOWN" end
    if result == (codes.AddonMessageThrottle or 3) or result == (codes.ChannelThrottle or 8) then return "THROTTLE" end
    return nil
end

local function SurvivesLockdown(item)
    if item.snapshot then return item.snapshot.terminal and true or false end
    return not REBUILT_TYPES[item.msgType]
end

local function RegisterPrefix(prefix)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        local ok = C_ChatInfo.RegisterAddonMessagePrefix(prefix)
        local result = Enum and Enum.RegisterAddonMessagePrefixResult
        return ok == true or ok == nil or ok == 0 or (result ~= nil and
            (ok == result.Success or ok == result.DuplicatePrefix or ok == result.AlreadyRegistered or ok == result.Duplicate))
    elseif RegisterAddonMessagePrefix then
        local ok = RegisterAddonMessagePrefix(prefix)
        return (ok ~= false)
    end
    return false
end

local function SendRawAddonMessage(prefix, msg, channel, target)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        local ok, code
        if target ~= nil then
            ok, code = C_ChatInfo.SendAddonMessage(prefix, msg, channel, target)
        else
            ok, code = C_ChatInfo.SendAddonMessage(prefix, msg, channel)
        end
        if code ~= nil then ok = code end -- Some builds return (success, code)
        -- Classic / Retail: true, 0 (Enum.SendAddonMessageResult.Success), or nil = sent; false or err > 0 = failed
        local success = (ok == true or ok == 0 or ok == nil)
        return success, ok
    elseif SendAddonMessage then
        if target ~= nil then
            SendAddonMessage(prefix, msg, channel, target)
        else
            SendAddonMessage(prefix, msg, channel)
        end
        return true, "legacy"
    end
    return false, "no_api"
end

function Comm:Init()
    self._prefixOk = RegisterPrefix(FG.PREFIX)
    self._salt = string.format("%x", math.random(4096, 65535))

    self.frame = CreateFrame("Frame", "GambleMateCommFrame")
    self.frame:RegisterEvent("CHAT_MSG_ADDON")
    self.frame:RegisterEvent("PLAYER_LOGIN")
    pcall(self.frame.RegisterEvent, self.frame, "ADDON_RESTRICTION_STATE_CHANGED")
    self.frame:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
        if event == "CHAT_MSG_ADDON" then
            if not FG:IsSecret(prefix, text, channel, sender) and prefix == FG.PREFIX then
                self:OnAddonMessage(text, channel, sender)
            end
        elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
            -- Restrictions only settle once this event has finished dispatching.
            if self._locked then self:ScheduleLockdownProbe(0.1) end
        elseif event == "PLAYER_LOGIN" then
            self._prefixOk = RegisterPrefix(FG.PREFIX)
            local meNow = FG:GetMyFullName()
            self.syncedPeers[meNow] = { version = FG.VERSION, lastSeen = GetTime and GetTime() or 0 }
        end
    end)

    -- Always mark self as synced
    local me = FG:GetMyFullName()
    self.syncedPeers[me] = { version = FG.VERSION, lastSeen = GetTime and GetTime() or 0 }

    -- Built-in discovery handlers
    self:RegisterHandler("PING", function(sender, payload)
        local ver = payload or "?"
        self:MarkPeerSynced(sender, ver, true)
        if not FG:IsMe(sender) then
            self:Send("PONG", FG.VERSION)
            -- If we are the active Host, send a state sync (and private Poker hand if applicable)
            if FG.Games and FG.Games:IsHost() and FG.Games:HasActiveSession() then
                FG.Games:BroadcastState()
                if FG.Games.ResendPrivateHand then
                    FG.Games:ResendPrivateHand(sender)
                end
            end
        end
    end)

    self:RegisterHandler("PONG", function(sender, payload)
        self:MarkPeerSynced(sender, payload or "?", true)
    end)

    FG:RegisterCallback("GROUP_CHANGED", function()
        self:OnGroupChanged()
    end)
end

function Comm:RegisterHandler(msgType, fn)
    self._handlers[msgType] = fn
end

function Comm:MarkPeerSynced(fullName, version, forceNotify)
    local norm = FG:ResolveGroupName(fullName)
    if not norm then return end
    local prev = self.syncedPeers[norm]
    local isNew = (prev == nil) or (version and prev.version ~= version)
    self.syncedPeers[norm] = {
        version = version or (prev and prev.version) or FG.VERSION,
        lastSeen = GetTime and GetTime() or 0,
    }
    if isNew or forceNotify then
        FG:FireCallback("PEERS_UPDATED")
    end
end

function Comm:IsPeerSynced(fullName)
    local norm = FG:ResolveGroupName(fullName)
    if not norm then return false end
    if FG:IsMe(norm) then return true end
    if FG.simMode and FG:IsSimBot(norm) then return true end
    if self.syncedPeers[norm] ~= nil then return true end
    for peerName in pairs(self.syncedPeers) do
        if FG:SamePlayer(peerName, norm) then return true end
    end
    return false
end

function Comm:ScheduleAutoPing(delaySec)
    if FG.simMode or not FG:IsInRealGroup() then return end
    local now = GetTime and GetTime() or 0
    if (now - (self._lastAutoPing or 0)) < 2.2 then return end
    self._lastAutoPing = now
    FG:After(delaySec or 0.8, function()
        if FG.simMode or not FG:IsInRealGroup() then return end
        self:PingGroup(false)
    end)
end

function Comm:ToggleDebugSync()
    self._debugSync = not self._debugSync
    local ch = FG:GetAddonChannel() or "NONE"
    local members = FG:GetGroupMembers()
    local mList = {}
    for i = 1, #members do
        table.insert(mList, members[i].fullName .. (self:IsPeerSynced(members[i].fullName) and "[SYNC]" or "[NO]"))
    end
    FG:Print(string.format("Sync Debug %s | prefix=%s (%s) | ch=%s | me=%s | lastSend=%s",
        self._debugSync and (FG.COLORS.GREEN .. "ON|r") or (FG.COLORS.ORANGE .. "OFF|r"),
        tostring(FG.PREFIX), tostring(self._prefixOk), tostring(ch),
        tostring(FG:GetMyFullName()), tostring(self._lastSendStatus)))
    if self._locked then FG:Print("WoW is currently blocking addon messages (" .. #self._sendQueue .. " held).") end
    if self._lastDrop then FG:Print("Last failure: " .. self._lastDrop) end
    FG:Print("Roster (" .. #members .. "): " .. table.concat(mList, ", "))
    if FG:IsInRealGroup() then
        self:PingGroup(true)
    end
end

function Comm:GetSyncedCount()
    local members = FG:GetGroupMembers()
    local synced = 0
    for i = 1, #members do
        if self:IsPeerSynced(members[i].fullName) then
            synced = synced + 1
        end
    end
    return synced, #members
end

function Comm:OnGroupChanged()
    if FG.simMode then return end
    local inGroup = FG:IsInActiveGroup()
    if not inGroup then
        self._wasInGroup = false
        self._lastMemberCount = 0
        local me = FG:GetMyFullName()
        self.syncedPeers = {
            [me] = { version = FG.VERSION, lastSeen = GetTime and GetTime() or 0 },
        }
        self._sendQueue = {}
        self._locked = false
        self._chunkBuffers = {}
        FG._lastRoster = nil -- Never carry remembered names into the next group
        FG:FireCallback("LEFT_GROUP")
        FG:FireCallback("PEERS_UPDATED")
        return
    end

    local justJoined = not self._wasInGroup
    self._wasInGroup = true

    -- Prune by canonical full name.
    local activeMap = {}
    local members = FG:GetGroupMembers()
    local hasUnsynced = false
    for i = 1, #members do
        activeMap[members[i].fullName] = true
        if not self:IsPeerSynced(members[i].fullName) then
            hasUnsynced = true
        end
    end
    local changed = false
    for peerName in pairs(self.syncedPeers) do

        if not activeMap[peerName] and not FG:IsMe(peerName) then
            self.syncedPeers[peerName] = nil
            changed = true
        end
    end

    local countGrew = (#members > (self._lastMemberCount or 0))
    self._lastMemberCount = #members

    if changed then
        FG:FireCallback("PEERS_UPDATED")
    end

    -- Auto-ping when joining a party/raid or when a new unsynced member joins!
    if justJoined or (countGrew and hasUnsynced) then
        self:ScheduleAutoPing(0.8)
        if justJoined then
            -- Follow-up ping once roster units finish loading off "Unknown"
            FG:After(3.2, function()
                if FG.simMode or not FG:IsInRealGroup() then return end
                local s, tot = self:GetSyncedCount()
                if tot > 1 and s < tot then
                    self:PingGroup(false)
                end
            end)
        end
    end
end

function Comm:PingGroup(verbose)
    if FG.simMode then
        if verbose then
            FG:Print(FG.COLORS.PURPLE .. "[SIM]|r Solo Simulator Mode active — 3 bots synced locally.")
        end
        return true
    end
    if not FG:IsInActiveGroup() then
        if verbose then
            FG:PrintError("You must be in a Party or Raid to sync with a group.")
        end
        return false
    end
    self:Send("PING", FG.VERSION)
    if verbose then
        FG:Print("Pinged " .. FG:GetGroupType():lower() .. " for Gamble Mate users...")
    end
    return true
end

---------------------------------------------------------------------
-- Throttled Send Queue (Prevents Classic/Forever Addon Throttle Drops)
---------------------------------------------------------------------
function Comm:DropUnsent(msgType, channel, target)
    for i = #self._sendQueue, 1, -1 do
        local item = self._sendQueue[i]
        if item.msgType == msgType and item.channel == channel and item.target == target
            and not (item.group and (item.group.sent or 0) > 0) then
            table.remove(self._sendQueue, i)
        end
    end
end

function Comm:EnqueuePackets(packets, msgType)
    local first = packets[1]
    if self._locked and first and not SurvivesLockdown(first) then return end
    if msgType == "TUG_PULL" and first then
        -- Pulls add up: fold the waiting count into this one (the Host accepts at most 16 per message).
        local sid, count = first.wire:match("^S|TUG_PULL|(%d+)|(%d+)$")
        for _, item in ipairs(self._sendQueue) do
            local oldSid, oldCount = item.wire:match("^S|TUG_PULL|(%d+)|(%d+)$")
            if sid and oldSid == sid then count = math.min(16, count + oldCount) end
        end
        if sid then first.wire = "S|TUG_PULL|" .. sid .. "|" .. count end
    end
    if first and (COALESCE_TYPES[msgType] or (self._locked and msgType ~= "STATE" and msgType ~= "HOST_END")) then
        self:DropUnsent(msgType, first.channel, first.target)
    end
    -- Preserve a partially sent or required snapshot. An untouched payout may
    -- be superseded by a newer payout from the same table and round.
    if msgType == "STATE" then
        local incoming = packets[1] and packets[1].snapshot
        local kept = {}
        for _, item in ipairs(self._sendQueue) do
            local group = item.snapshot
            local samePayout = group and incoming and incoming.terminal and incoming.sessionId
                and group.tableId == incoming.tableId and group.sessionId == incoming.sessionId
            if not group or group.started or group.required or (group.terminal and not samePayout) then
                table.insert(kept, item)
            end
        end
        self._sendQueue = kept
    elseif msgType == "HAND" then
        -- Private hands require the preceding PLAYING snapshot to arrive first.
        for _, item in ipairs(self._sendQueue) do
            if item.snapshot then item.snapshot.required = true end
        end
    end
    self._lastSendStatus = msgType .. " enqueued"
    local now = GetTime and GetTime() or 0
    for i = 1, #packets do
        packets[i].queuedAt = now
        table.insert(self._sendQueue, packets[i])
    end

    if not self._draining and not self._locked then
        self:DrainQueue()
    end
end

function Comm:ScheduleLockdownProbe(delay)
    self._probeSeq = (self._probeSeq or 0) + 1
    local seq = self._probeSeq
    FG:After(delay, function()
        if self._locked and not self._draining and self._probeSeq == seq then self:ProbeLockdown() end
    end)
end

-- Try the oldest held message. Only the send result says whether addon messages work again.
function Comm:ProbeLockdown()
    local now = GetTime and GetTime() or 0
    local channel = FG:GetAddonChannel()
    for i = #self._sendQueue, 1, -1 do
        local item = self._sendQueue[i]
        if HELD_ACTION_TYPES[item.msgType] and now - (item.queuedAt or now) > HELD_ACTION_TTL then
            table.remove(self._sendQueue, i)
        elseif channel and ALLOWED_ADDON_CHANNELS[item.channel] then
            item.channel = channel -- Leaving an instance turns INSTANCE_CHAT back into PARTY or RAID
        end
    end
    if #self._sendQueue == 0 and not FG.simMode then
        if not channel then
            self._locked = false
            return
        end
        -- Peers never answer a PONG, so it is a silent probe.
        self._sendQueue = self:BuildPackets("PONG", FG.VERSION, channel, nil)
    end
    self:DrainQueue()
end

function Comm:HoldForLockdown()
    self._draining = false
    if not self._locked then
        self._locked = true
        -- Receivers expire half-delivered messages, so a started one must be sent again in full.
        local head = self._sendQueue[1]
        local restart = head.group and (head.group.sent or 0) > 0 and head.group or nil
        local items = {}
        for _, item in ipairs(restart or {}) do table.insert(items, item) end
        for _, item in ipairs(self._sendQueue) do
            if not restart or item.group ~= restart then table.insert(items, item) end
        end
        if restart then restart.sent = 0 end
        self._sendQueue = {}
        for _, item in ipairs(items) do
            if SurvivesLockdown(item) then
                item.retries = nil
                if item.snapshot then item.snapshot.started, item.snapshot.required = nil, nil end
                table.insert(self._sendQueue, item)
            end
        end
        if FG.Games and FG.Games:HasActiveSession() then
            FG:Print(FG.COLORS.ORANGE .. "WoW is blocking addon messages here (dungeon, raid, or PvP).|r Table sync is on hold and resumes automatically.")
        end
    end
    self:ScheduleLockdownProbe(LOCKDOWN_PROBE_SEC)
end

function Comm:ResyncAfterLockdown()
    local G = FG.Games
    if FG.simMode or not (G and G:HasActiveSession()) or not FG:IsInRealGroup() then return end
    FG:Print(FG.COLORS.GREEN .. "Table sync resumed.|r")
    if G:IsHost() then
        G:BroadcastState()
        G:BroadcastAllPrivatePokerHands()
    else
        -- The Host answers a PING with the current table and our private hand. Spread a raid's requests out.
        FG:After(0.5 + math.random() * 2.5, function()
            if G:HasActiveSession() then self:Send("PING", FG.VERSION) end
        end)
    end
end

function Comm:DrainQueue()
    if FG.simMode then
        self._sendQueue = {}
        self._draining = false
        self._locked = false
        return
    end
    local item = self._sendQueue[1]
    if not item then
        self._draining = false
        return
    end

    if item.snapshot then item.snapshot.started = true end
    self._draining = true
    if not self._prefixOk then
        self._prefixOk = RegisterPrefix(FG.PREFIX)
    end
    local ok, rawRes = SendRawAddonMessage(FG.PREFIX, item.wire, item.channel, item.target)
    self._lastSendStatus = tostring(item.msgType or "?") .. "@" .. tostring(item.channel) .. (ok and " sent " or " retry ") .. tostring(rawRes)
    if self._debugSync then
        FG:Print(string.format("[SYNC TX] %s via %s (tgt=%s) -> ok=%s res=%s",
            tostring(item.msgType), tostring(item.channel), tostring(item.target or "-"), tostring(ok), tostring(rawRes)))
    end
    local hold = not ok and GetHoldReason(rawRes) or nil
    if hold and item.snapshot and (item.group.sent or 0) == 0 then item.snapshot.started = nil end
    if hold == "LOCKDOWN" then
        self:HoldForLockdown()
        return
    end

    local delay = ok and SEND_PACE_SEC or 0.35
    if ok then
        table.remove(self._sendQueue, 1)
        if item.group then item.group.sent = (item.group.sent or 0) + 1 end
        if self._locked then
            self._locked = false
            FG:After(SEND_PACE_SEC, function() self:ResyncAfterLockdown() end)
        end
    elseif hold == "THROTTLE" and (item.throttled or 0) < MAX_THROTTLE_WAITS then
        item.throttled = (item.throttled or 0) + 1
        delay = math.min(2, 0.35 * item.throttled)
    else
        item.retries = (item.retries or 0) + 1

        if item.retries >= 4 then
            self._lastSendStatus = tostring(item.msgType) .. "@" .. item.channel .. " dropped after 4 attempts (" .. tostring(rawRes) .. ")"
            self._lastDrop = self._lastSendStatus
            if self._debugSync then FG:Print("[SYNC TX] " .. self._lastSendStatus) end
            if item.msgType == "HAND" then
                FG:PrintError("Could not deliver private Hold'em cards to " .. FG:ShortName(item.target) .. ".")
            end
            table.remove(self._sendQueue, 1)
        end
    end

    if #self._sendQueue > 0 then
        FG:After(delay, function()
            self:DrainQueue()
        end)
    else
        self._draining = false
        -- The probe itself was dropped for another reason: keep checking.
        if self._locked then self:ScheduleLockdownProbe(LOCKDOWN_PROBE_SEC) end
    end
end

function Comm:GetMaxPayloadBytes()
    -- Leave room for the message type and separator.
    return MAX_CHUNKS * MAX_CHUNK_PAYLOAD - 10
end

function Comm:BuildPackets(msgType, payload, channel, target)
    payload = tostring(payload or "")
    local fullBody = msgType .. "|" .. payload
    local packets = {}

    if #fullBody <= MAX_CHUNK_PAYLOAD then
        table.insert(packets, {
            wire = "S|" .. fullBody,
            channel = channel,
            target = target,
            msgType = msgType,
        })
    else
        local total = math.ceil(#fullBody / MAX_CHUNK_PAYLOAD)
        if total > MAX_CHUNKS then
            FG:PrintError("Sync payload exceeded max chunk limit (" .. total .. "/" .. MAX_CHUNKS .. ").")
            return nil
        end
        self._msgSeq = (self._msgSeq + 1) % 99999
        local msgId = self._salt .. tostring(self._msgSeq)
        for i = 1, total do
            local chunk = string.sub(fullBody, (i - 1) * MAX_CHUNK_PAYLOAD + 1, i * MAX_CHUNK_PAYLOAD)
            local wire = string.format("M|%s|%d|%d|%s", msgId, i, total, chunk)
            table.insert(packets, {
                wire = wire,
                channel = channel,
                target = target,
                msgType = msgType,
            })
        end
    end
    if msgType == "STATE" then
        local tableId, sessionId, phase = payload:match("^([^:]*):([^:]*):[^:]*:[^:]*:[^:]*:([^:|]+)")
        local snapshot = { tableId = tableId, phase = phase, sessionId = sessionId, terminal = phase == FG.PHASE.PAYOUT }
        for _, packet in ipairs(packets) do packet.snapshot = snapshot end
    end
    for _, packet in ipairs(packets) do packet.group = packets end
    return packets
end

-- Send a typed addon message to the active group (Party / Raid / Instance)
function Comm:Send(msgType, payload)
    -- Strict Sim Mode isolation: never leak simulated traffic onto live channels!
    if FG.simMode then return false end

    local channel = FG:GetAddonChannel()
    if not GROUP_TYPES[msgType] or not channel or not ALLOWED_ADDON_CHANNELS[channel] then
        return false
    end

    local packets = self:BuildPackets(msgType, payload, channel, nil)
    if not packets then return false end
    self:EnqueuePackets(packets, msgType)
    return true
end

-- Invisible addon-to-addon GUILD channel sync strictly for Guild Ledger summaries
function Comm:SendGuild(msgType, payload)
    if FG.simMode then return false end
    if not ALLOWED_GUILD_TYPES[msgType] then return false end
    if not (IsInGuild and IsInGuild()) then return false end

    local packets = self:BuildPackets(msgType, payload, "GUILD", nil)
    if not packets then return false end
    self:EnqueuePackets(packets, msgType)
    return true
end

-- Invisible addon-to-addon WHISPER strictly for private cards (e.g. Poker hands)
function Comm:SendWhisper(targetFullName, msgType, payload)
    if FG.simMode then return false end
    if not ALLOWED_WHISPER_TYPES[msgType] then return false end
    if not targetFullName or FG:IsMe(targetFullName) then return false end
    local unit, member = FG:FindGroupUnitByName(targetFullName)
    if not unit and not member then return false end

    -- Use client-native GetUnitName(unit, true) so WoW Forever "First Last" whispers always route cleanly!
    local whisperTarget = unit and GetUnitName and GetUnitName(unit, true) or nil
    if FG:IsSecret(whisperTarget) or not whisperTarget then whisperTarget = targetFullName end
    self._realmWarned = self._realmWarned or {}
    if unit and UnitRealmRelationship and LE_REALM_RELATION_COALESCED and not self._realmWarned[targetFullName]
        and FG:Readable(UnitRealmRelationship(unit)) == LE_REALM_RELATION_COALESCED then
        self._realmWarned[targetFullName] = true
        FG:PrintError(FG:ShortName(targetFullName) .. " is on an unconnected realm, so WoW may not deliver their private Hold'em cards.")
    end
    local packets = self:BuildPackets(msgType, payload, "WHISPER", whisperTarget)
    if not packets then return false end
    self:EnqueuePackets(packets, msgType)
    return true
end

function Comm:SweepExpiredBuffers(now)
    for k, buf in pairs(self._chunkBuffers) do
        if (now - (buf.ts or 0)) > BUFFER_TTL then
            self._chunkBuffers[k] = nil
        end
    end
end

function Comm:OnAddonMessage(text, channel, sender)
    -- Ignore all live addon messages while running Solo Simulator Mode
    if FG.simMode or FG:IsSecret(text, channel, sender) then return end
    if not text or text == "" then return end

    -- Strictly allowlist inbound distribution channels BEFORE trusting sender
    local isWhisper = (channel == "WHISPER")
    local isGuild = (channel == "GUILD")
    if not ALLOWED_ADDON_CHANNELS[channel] and not isWhisper and not isGuild then
        return
    end

    local normSender = FG:ResolveGroupName(sender)
    if not normSender then return end

    if self._debugSync then
        FG:Print(string.format("[SYNC RX] ch=%s raw=%s norm=%s body=%s",
            tostring(channel), tostring(sender), tostring(normSender), string.sub(tostring(text), 1, 36)))
    end

    -- Group messages can be delivered after their sender leaves the roster.
    if isWhisper then
        if not FG:IsMe(normSender) and not FG:IsPlayerInGroup(normSender) then
            return
        end
    end
    local kind = string.sub(text, 1, 2)
    if kind == "S|" then
        self:DispatchBody(normSender, string.sub(text, 3), channel)
    elseif kind == "M|" then
        -- Format: M|msgId|idx|total|chunk
        local rest = string.sub(text, 3)
        local msgId, idxStr, totalStr, chunk = rest:match("^([^|]+)|(%d+)|(%d+)|(.*)$")
        local idx = tonumber(idxStr)
        local total = tonumber(totalStr)
        if not msgId or not idx or not total or total < 1 or total > MAX_CHUNKS or idx < 1 or idx > total then
            return
        end

        local now = GetTime and GetTime() or 0
        self:SweepExpiredBuffers(now)

        local key = normSender .. ":" .. channel .. ":" .. msgId
        local buf = self._chunkBuffers[key]
        if not buf or buf.total ~= total then
            buf = { total = total, received = 0, parts = {}, ts = now }
            self._chunkBuffers[key] = buf
        end
        if not buf.parts[idx] then
            buf.parts[idx] = chunk
            buf.received = buf.received + 1
            buf.ts = now
        end
        if buf.received >= buf.total then
            local assembled = table.concat(buf.parts, "")
            self._chunkBuffers[key] = nil
            self:DispatchBody(normSender, assembled, channel)
        end
    end
end

function Comm:DispatchBody(sender, body, channel)
    local sep = string.find(body, "|", 1, true)
    local msgType, payload
    if sep then
        msgType = string.sub(body, 1, sep - 1)
        payload = string.sub(body, sep + 1)
    else
        msgType = body
        payload = ""
    end

    -- WHISPER and GUILD channels only allow explicitly whitelisted message types
    if channel ~= "WHISPER" and channel ~= "GUILD" and
        (not ALLOWED_ADDON_CHANNELS[channel] or not GROUP_TYPES[msgType]) then return end
    if channel == "WHISPER" and not ALLOWED_WHISPER_TYPES[msgType] then
        return
    end
    if channel == "GUILD" and not ALLOWED_GUILD_TYPES[msgType] then
        return
    end

    if channel ~= "GUILD" then
        if not FG.simMode and msgType ~= "PING" and msgType ~= "PONG"
            and not FG:IsPlayerInGroup(sender) and not FG:IsMe(sender) then return end
        self:MarkPeerSynced(sender, nil, false)
    end

    local handler = self._handlers[msgType]
    if handler then
        handler(sender, payload, channel)
    end
end

---------------------------------------------------------------------
-- Party / Raid Chat Announcements (Private Group Channels Only, Compact)
---------------------------------------------------------------------
local function PostChatLine(line, channel)
    local info = C_ChatInfo
    if info and info.InChatMessagingLockdown and info.InChatMessagingLockdown() then return false end
    -- The bare global is only a deprecation shim that players can switch off.
    local send = (info and info.SendChatMessage) or SendChatMessage
    if not send then return false end
    return (pcall(send, line, channel))
end

function Comm:SendGroupChat(lines, force)
    -- Stealth Mode: NEVER touch Party/Raid chat (even on manual /gmate post)
    if FG.IsStealthMode and FG:IsStealthMode() then
        if force then
            if type(lines) == "string" then lines = { lines } end
            local preview = tostring((lines and lines[1]) or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            FG:Print(FG.COLORS.BLUE .. "[Stealth Mode]|r Party/Raid chat blocked" .. (preview ~= "" and (" — private preview: " .. preview) or "."))
        end
        return false
    end

    if not force and FG.db and FG.db.settings and not FG.db.settings.announceChat then
        return false
    end

    if type(lines) == "string" then
        lines = { lines }
    end

    -- In Solo Simulator Mode, echo announcements locally so you never touch real chat
    if FG.simMode then
        local maxLines = math.min(#lines, force and 2 or 1)
        for i = 1, maxLines do
            local line = tostring(lines[i] or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            if line ~= "" then
                DEFAULT_CHAT_FRAME:AddMessage("|cFFFF7F00[SIM RAID CHAT]|r " .. line)
            end
        end
        return true
    end

    local channel = FG:GetAnnounceChannel()
    if not channel or not ALLOWED_ADDON_CHANNELS[channel] then
        if force then
            FG:PrintError("Not in a Party or Raid — cannot post to group chat.")
        end
        return false
    end

    -- Compact 1-line automatic announcements (2 lines max on manual /gmate post) to stay raid-friendly
    local maxLines = math.min(#lines, force and 2 or 1)
    local posted = true
    for i = 1, maxLines do
        local line = tostring(lines[i] or "")
        line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        line = line:gsub("|", "||") -- A lone "|" is an invalid escape code in chat; "||" displays as one
        if #line > 245 then
            -- Chat also rejects text cut in the middle of a UTF-8 character or a "||".
            line = string.sub(line, 1, 242):gsub("[\192-\255][\128-\191]*$", ""):gsub("|+$", "") .. "..."
        end
        if line ~= "" then
            if i == 1 then
                posted = PostChatLine(line, channel)
                if not posted then break end
            else
                FG:After((i - 1) * 0.25, function()
                    local ch = FG:GetAnnounceChannel()
                    if ch and ALLOWED_ADDON_CHANNELS[ch] then
                        PostChatLine(line, ch)
                    end
                end)
            end
        end
    end

    if not posted and force then
        FG:PrintError("WoW is not allowing group chat posts from addons right now.")
    end
    return posted
end
