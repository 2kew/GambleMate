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

local ALLOWED_ADDON_CHANNELS = {
    PARTY = true,
    RAID = true,
    INSTANCE_CHAT = true,
}

local ALLOWED_WHISPER_TYPES = {
    HAND = true, -- Invisible per-player private Poker hand delivery
}

local ALLOWED_GUILD_TYPES = {
    GUILD_REQ  = true, -- Request guildmates' Gamble Mate Ledger summaries
    GUILD_STAT = true, -- Broadcast own Ledger summary + equity curve to Guild
}

local function RegisterPrefix(prefix)
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        local ok = C_ChatInfo.RegisterAddonMessagePrefix(prefix)
        return (ok == true or ok == 0 or ok == nil)
    elseif RegisterAddonMessagePrefix then
        local ok = RegisterAddonMessagePrefix(prefix)
        return (ok ~= false)
    end
    return false
end

local function SendRawAddonMessage(prefix, msg, channel, target)
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        local ok
        if target ~= nil then
            ok = C_ChatInfo.SendAddonMessage(prefix, msg, channel, target)
        else
            ok = C_ChatInfo.SendAddonMessage(prefix, msg, channel)
        end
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
    self.frame:SetScript("OnEvent", function(_, event, prefix, text, channel, sender)
        if event == "CHAT_MSG_ADDON" and prefix == FG.PREFIX then
            self:OnAddonMessage(text, channel, sender)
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
    -- Fallback short-name match in case peer synced before realm name resolved
    local targetShort = FG:ShortName(norm):lower()
    if targetShort ~= "" and targetShort ~= "?" then
        for peerName in pairs(self.syncedPeers) do
            if FG:ShortName(peerName):lower() == targetShort then
                return true
            end
        end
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
        self._chunkBuffers = {}
        FG:FireCallback("LEFT_GROUP")
        FG:FireCallback("PEERS_UPDATED")
        return
    end

    local justJoined = not self._wasInGroup
    self._wasInGroup = true

    -- Prune peers who left the group (also check shortName so realm-format diffs never falsely prune!)
    local activeMap = {}
    local activeShort = {}
    local members = FG:GetGroupMembers()
    local hasUnsynced = false
    for i = 1, #members do
        activeMap[members[i].fullName] = true
        activeShort[FG:ShortName(members[i].fullName):lower()] = true
        if not self:IsPeerSynced(members[i].fullName) then
            hasUnsynced = true
        end
    end
    local changed = false
    for peerName in pairs(self.syncedPeers) do
        local pShort = FG:ShortName(peerName):lower()
        if not activeMap[peerName] and not activeShort[pShort] and not FG:IsMe(peerName) then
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
function Comm:EnqueuePackets(packets, msgType)
    -- Coalesce superseded queued STATE snapshots so bursty updates never backlog the queue
    if msgType == "STATE" and #self._sendQueue > 0 then
        local kept = {}
        for i = 1, #self._sendQueue do
            if self._sendQueue[i].msgType ~= "STATE" then
                table.insert(kept, self._sendQueue[i])
            end
        end
        self._sendQueue = kept
    end

    for i = 1, #packets do
        table.insert(self._sendQueue, packets[i])
    end

    if not self._draining then
        self:DrainQueue()
    end
end

function Comm:DrainQueue()
    if FG.simMode then
        self._sendQueue = {}
        self._draining = false
        return
    end
    local item = self._sendQueue[1]
    if not item then
        self._draining = false
        return
    end

    self._draining = true
    if not self._prefixOk then
        self._prefixOk = RegisterPrefix(FG.PREFIX)
    end
    local ok, rawRes = SendRawAddonMessage(FG.PREFIX, item.wire, item.channel, item.target)
    self._lastSendStatus = tostring(item.msgType or "?") .. "@" .. tostring(item.channel) .. "=" .. tostring(rawRes)
    if self._debugSync then
        FG:Print(string.format("[SYNC TX] %s via %s (tgt=%s) -> ok=%s res=%s",
            tostring(item.msgType), tostring(item.channel), tostring(item.target or "-"), tostring(ok), tostring(rawRes)))
    end
    if ok then
        table.remove(self._sendQueue, 1)
    else
        item.retries = (item.retries or 0) + 1
        if item.retries >= 4 then
            table.remove(self._sendQueue, 1)
        end
    end

    if #self._sendQueue > 0 then
        local delay = ok and SEND_PACE_SEC or 0.35
        FG:After(delay, function()
            self:DrainQueue()
        end)
    else
        self._draining = false
    end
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
    return packets
end

-- Send a typed addon message to the active group (Party / Raid / Instance)
function Comm:Send(msgType, payload)
    -- Strict Sim Mode isolation: never leak simulated traffic onto live channels!
    if FG.simMode then return false end

    local channel = FG:GetAddonChannel()
    if not channel or not ALLOWED_ADDON_CHANNELS[channel] then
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
    local whisperTarget = (unit and GetUnitName and GetUnitName(unit, true)) or targetFullName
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
    if FG.simMode then return end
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

    -- WHISPER requires sender to be in current Party/Raid; PARTY/RAID/INSTANCE_CHAT/GUILD are already server-verified by WoW!
    if isWhisper then
        if not FG:IsMe(normSender) and not FG:IsPlayerInGroup(normSender) then
            return
        end
    end
    if not isGuild then
        -- Silently update lastSeen (only fires PEERS_UPDATED if brand new peer!)
        self:MarkPeerSynced(normSender, nil, false)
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
    if channel == "WHISPER" and not ALLOWED_WHISPER_TYPES[msgType] then
        return
    end
    if channel == "GUILD" and not ALLOWED_GUILD_TYPES[msgType] then
        return
    end

    local handler = self._handlers[msgType]
    if handler then
        handler(sender, payload, channel)
    end
end

---------------------------------------------------------------------
-- Party / Raid Chat Announcements (Private Group Channels Only, Compact)
---------------------------------------------------------------------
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
    for i = 1, maxLines do
        local line = tostring(lines[i] or "")
        line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if #line > 245 then
            line = string.sub(line, 1, 242) .. "..."
        end
        if line ~= "" then
            if i == 1 then
                SendChatMessage(line, channel)
            else
                FG:After((i - 1) * 0.25, function()
                    local ch = FG:GetAnnounceChannel()
                    if ch and ALLOWED_ADDON_CHANNELS[ch] then
                        SendChatMessage(line, ch)
                    end
                end)
            end
        end
    end

    return true
end
