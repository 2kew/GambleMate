-- Client-compatibility tests for Core, Comm, Games and Ledger.
-- Run from the addon root with lua5.1 tests/compat_core.lua
assert(_VERSION == "Lua 5.1")
math.randomseed(tonumber(os.getenv("GAMBLEMATE_TEST_SEED")) or 517)
local ROOT = os.getenv("GAMBLEMATE_TEST_ROOT") or "" -- Lets the suite run against another copy of the addon
local FG, clock, timers, printed = {}, 0, {}, {}
local me = "Host-Home"
local party, grouped, raid, instance = {}, true, false, false
local function noop() end
local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or "value") .. " expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

-- Secret stand-in: comparing order, indexing, calling, measuring or doing math on it raises, as in WoW.
-- (Lua cannot trap == against another type or a table-key use, so those are checked by outcome.)
local function boom() error("attempt to use a secret value", 2) end
local secrets = setmetatable({}, { __mode = "k" })
local function secret()
    local s = newproxy(true)
    local mt = getmetatable(s)
    for _, k in ipairs({ "__index", "__newindex", "__call", "__len", "__lt", "__le", "__eq", "__add", "__sub",
        "__mul", "__div", "__mod", "__unm", "__concat", "__tostring" }) do mt[k] = boom end
    secrets[s] = true
    return s
end
issecretvalue = function(v) return v ~= nil and secrets[v] == true end

local frames = {}
local function frame(_, name)
    local f = { events = {}, RegisterEvent = function(self, e) self.events[e] = true end,
        SetScript = function(self, k, fn) self[k] = fn end,
        Hide = noop, CreateTexture = frame, SetTexture = noop, SetFont = noop,
        SetShadowColor = noop, SetShadowOffset = noop, SetTextColor = noop }
    if type(name) == "string" then frames[name] = f end
    return f
end
local function fire(name, event, ...) frames[name].OnEvent(frames[name], event, ...) end
CreateFrame, CreateFont = frame, frame
SlashCmdList, DEFAULT_CHAT_FRAME = {}, { AddMessage = function(_, m) printed[#printed + 1] = m end }
geterrorhandler = function() return error end
GetTime = function() return clock end
time = function() return 1700000000 + math.floor(clock) end
date = os.date
GetMoney = function() return 100000000 end
GetRealmName = function() return "Home" end
local hiddenUnits, combat, hideClass = {}, {}, false
local function fullOf(unit)
    if unit == "player" then return me end
    return party[tonumber(unit:match("^party(%d+)") or unit:match("^raid(%d+)"))]
end
UnitName = function(unit)
    if hiddenUnits[unit] then return secret(), secret() end
    local full = fullOf(unit)
    if not full then return nil end
    local name, realm = full:match("^(.*)%-(.-)$")
    return name, realm ~= "Home" and realm or nil
end
GetUnitName = function(unit)
    if hiddenUnits[unit] then return secret() end
    local name, realm = UnitName(unit)
    return realm and (name .. "-" .. realm) or name
end
UnitExists = function(unit) return fullOf(unit) ~= nil end
UnitClass = function(unit)
    if hiddenUnits[unit] or hideClass then return secret(), secret() end
    return "Warrior", "WARRIOR"
end
UnitIsConnected = function() return true end
UnitIsVisible = function() return true end
UnitIsUnit = function() return secret() end
UnitAffectingCombat = function(unit) return combat[unit] or false end
LE_REALM_RELATION_COALESCED = 2
local coalesced = {}
UnitRealmRelationship = function(unit) return coalesced[unit] and 2 or 1 end
LE_PARTY_CATEGORY_INSTANCE = 2
IsInGroup = function(category)
    if category == 2 then return grouped and instance end
    return grouped
end
IsInRaid = function() return grouped and raid end
GetNumSubgroupMembers = function() return #party end
GetNumGroupMembers = function() return raid and #party or #party + 1 end
IsInGuild = function() return false end
local function timer(delay, fn, count)
    local t = { due = clock + delay, interval = delay, fn = fn, count = count,
        Cancel = function(self) self.cancelled = true end }
    timers[#timers + 1] = t
    return t
end
C_Timer = { NewTicker = timer, After = function(d, f) return timer(d, f, 1) end }
local fired = 0
local function advance(seconds)
    local stop = clock + seconds
    while true do
        local nextTimer
        for i = #timers, 1, -1 do
            local t = timers[i]
            if t.cancelled then table.remove(timers, i)
            elseif t.due <= stop and (not nextTimer or t.due < nextTimer.due) then nextTimer = t end
        end
        if not nextTimer then break end
        clock = nextTimer.due
        nextTimer.due = clock + nextTimer.interval
        if nextTimer.count then
            nextTimer.count = nextTimer.count - 1
            if nextTimer.count <= 0 then nextTimer:Cancel() end
        end
        fired = fired + 1
        nextTimer.fn(nextTimer)
    end
    clock = stop
end

local OK, NOT_IN_GROUP, THROTTLED, LOCKED = 0, 5, 3, 11
Enum = {
    RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 1, InvalidPrefix = 2, MaxPrefixes = 3 },
    SendAddonMessageResult = { Success = 0, AddonMessageThrottle = 3, NotInGroup = 5, ChannelThrottle = 8, AddOnMessageLockdown = 11 },
}
local sent, attempts, result = {}, 0, OK -- result: a code, or function(msg, channel, target) -> code
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() return 0 end,
    SendAddonMessage = function(_, msg, channel, target)
        attempts = attempts + 1
        local code = result
        if type(code) == "function" then code = code(msg, channel, target) end
        if code == OK then sent[#sent + 1] = { msg = msg, channel = channel, target = target } end
        return code
    end,
}

for file in io.lines(ROOT .. "GambleMate.toc") do
    file = file:gsub("\r$", "")
    if file:match("%.lua$") then assert(loadfile(ROOT .. file))("GambleMate", FG) end
end
local G, L, C = FG.Games, FG.Ledger, FG.Comm

local function sentTypes()
    local t = {}
    for _, s in ipairs(sent) do
        t[#t + 1] = s.msg:match("^S|([^|]+)|") or (s.msg:match("^M|[^|]+|%d+|%d+|") and "M") or "?"
    end
    return t
end
local function count(kind)
    local n = 0
    for _, t in ipairs(sentTypes()) do if t == kind then n = n + 1 end end
    return n
end
local function printedMatch(text)
    for _, m in ipairs(printed) do if tostring(m):find(text, 1, true) then return true end end
    return false
end
local function reset()
    hiddenUnits, combat, coalesced = {}, {}, {}
    G:ResetLocalState()
    FG.simMode, FG.simAsPlayer, FG._simCharDB = false, false, nil
    GambleMateDB = nil
    FG:InitDB()
    G.state = G:CreateEmptyState()
    timers, sent, printed, attempts, result, fired = {}, {}, {}, 0, OK, 0
    C._sendQueue, C._draining, C._locked, C._realmWarned = {}, false, nil, nil
    party, grouped, raid, instance = { "Blue Bird-Home", "Blue Jay-Home", "Green-Other" }, true, false, false
    FG:SaveSetting("stealthMode", true)
end
local function host(game, seats)
    reset()
    assert(G:ClaimHost(game, 1000))
    for i = 1, seats or 2 do assert(G:DepositToBank(party[i], 100000)) end
    for _, p in ipairs(G.state.players) do G:HandleNextRoundVote(p.name, "CONT") end
    advance(3)
    sent, printed, attempts = {}, {}, 0
end
local function startRound(game, seats)
    host(game, seats)
    if G.state.phase ~= "PLAYING" then G:StartGame() end
    eq(G.state.phase, "PLAYING")
end

local only, tests, failures = os.getenv("GAMBLEMATE_TEST_ONLY"), 0, 0
local function test(name, fn)
    if only and not name:find(only, 1, true) then return end
    tests = tests + 1
    reset()
    local ok, err = xpcall(fn, function(e) return debug.traceback(tostring(e), 2) end)
    if ok then print("PASS " .. name)
    else
        failures = failures + 1
        print("FAIL " .. name .. "\n     " .. tostring(err):gsub("\n.*", ""))
    end
end

FG:InitDB()
C:Init()
L:Init()
G:Init()
advance(5)

---------------------------------------------------------------------
-- Secret values
---------------------------------------------------------------------
test("secret names never normalize, match or read as a player", function()
    eq(FG:NormalizeName(secret()), nil, "normalized")
    eq(FG:ShortName(secret()), "?", "short")
    eq(FG:SamePlayer(secret(), me), false, "same player")
    eq(FG:IsPlayerInGroup(secret()), false, "in group")
end)

test("hidden unit names keep the last known roster", function()
    eq(#FG:GetGroupMembers(), 4, "readable roster")
    hiddenUnits = { party1 = true, party3 = true }
    local members = FG:GetGroupMembers()
    eq(#members, 4, "roster while hidden")
    assert(FG:IsPlayerInGroup("Blue Bird-Home") and FG:IsPlayerInGroup("Green-Other"))
    for _, m in ipairs(members) do
        assert(not issecretvalue(m.fullName) and not issecretvalue(m.class))
        if m.fullName == "Blue Bird-Home" then eq(m.unit, nil, "unverified unit") end
    end
    hiddenUnits, party = {}, { "Blue Jay-Home" }
    eq(#FG:GetGroupMembers(), 2, "real departures count once names are readable")
    grouped, hiddenUnits = false, { player = true }
    eq(#FG:GetGroupMembers(), 0, "ungrouped")
    grouped, hiddenUnits = true, { party1 = true }
    eq(#FG:GetGroupMembers(), 1, "an old group's roster is not reused")
end)

test("a secret class is left out, not stored", function()
    hideClass = true
    local members = FG:GetGroupMembers()
    local mine = L:BuildMyGuildProfile()
    hideClass = false
    eq(#members, 4)
    for _, m in ipairs(members) do eq(m.class, nil, "class") end
    for _, v in pairs(mine) do assert(not issecretvalue(v), "secret in the guild profile") end
end)

test("my own name survives being hidden", function()
    eq(FG:GetMyFullName(), me)
    hiddenUnits = { player = true }
    eq(FG:GetMyFullName(), me, "cached name")
    eq(FG:IsMe(me), true)
end)

test("hidden names do not close the table or touch banks", function()
    host("DICE")
    local before = L:GetBankBalance("Blue Bird-Home")
    assert(before > 0)
    hiddenUnits = { player = true, party1 = true, party2 = true, party3 = true }
    fire("GambleMateCoreFrame", "GROUP_ROSTER_UPDATE")
    advance(10)
    assert(G:IsHost() and G:HasActiveSession(), "table still open")
    eq(L:GetBankBalance("Blue Bird-Home"), before, "bank")
    eq(#G.state.players >= 2, true, "seats kept")
end)

test("secret chat and addon events are ignored without error", function()
    startRound("DICE")
    fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", secret())
    fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", secret())
    for _, p in ipairs(G.state.players) do eq(p.roll, nil, "no roll assigned") end
    local notices = 0
    for _, m in ipairs(printed) do if m:find("hiding chat here", 1, true) then notices = notices + 1 end end
    eq(notices, 1, "hidden-roll notice shown once")
    fire("GambleMateRollFrame", "CHAT_MSG_WHISPER", secret(), secret())
    fire("GambleMateRollFrame", "CHAT_MSG_WHISPER", "cash out", secret())
    eq(next(G.cashoutRequests), nil, "no cash-out attributed")
    fire("GambleMateCommFrame", "CHAT_MSG_ADDON", secret(), secret(), secret(), secret())
    fire("GambleMateCommFrame", "CHAT_MSG_ADDON", FG.PREFIX, "S|LEAVE|1", "PARTY", secret())
    fire("GambleMateCommFrame", "CHAT_MSG_ADDON", FG.PREFIX, secret(), "PARTY", "Blue Bird-Home")
    fire("GambleMateCoreFrame", "UNIT_FLAGS", secret())
end)

test("combat scan copes with secret unit data", function()
    raid, party = true, { me, "Blue Bird-Home" }
    combat.raid2 = true
    eq(FG:FindGroupCombatant(), "Blue Bird-Home")
    hiddenUnits.raid2 = true
    FG:FindGroupCombatant()
    combat.raid2 = secret()
    eq(FG:FindGroupCombatant(), nil, "secret combat flag")
end)

test("clients without secret values behave as before", function()
    local saved = issecretvalue
    issecretvalue = nil
    local ok, isSecret = pcall(FG.IsSecret, FG, "x", nil)
    local name = FG:NormalizeName("Blue Bird")
    issecretvalue = saved
    assert(ok and isSecret == false)
    eq(name, "Blue Bird-Home")
end)

---------------------------------------------------------------------
-- Bets need a verified member; repeated events must not multiply sends
---------------------------------------------------------------------
test("a remembered name is never charged for a new round", function()
    assert(G:ClaimHost("RACE", 1000))
    for i = 1, 3 do
        assert(G:DepositToBank(party[i], 100000))
        G:HandleNextRoundVote(party[i], "CONT")
    end
    party, hiddenUnits = { "Blue Bird-Home", "Blue Jay-Home" }, { party1 = true, party2 = true }
    assert(FG:IsPlayerInGroup("Green-Other"), "still shown at the table")
    G:HandleNextRoundVote(me, "CONT")
    advance(10)
    for _, name in ipairs({ "Blue Bird-Home", "Blue Jay-Home", "Green-Other" }) do
        eq(L:GetBankBalance(name), 100000, name)
    end
end)

test("leaving a group forgets its names", function()
    eq(#FG:GetGroupMembers(), 4)
    grouped = false
    C._wasInGroup = true
    C:OnGroupChanged()
    eq(FG._lastRoster, nil)
end)

test("restriction events during a throttled probe do not multiply sends", function()
    host("DICE")
    result = LOCKED
    C:Send("HOST_END", "1")
    advance(1)
    result = THROTTLED
    attempts = 0
    for _ = 1, 6 do
        fire("GambleMateCommFrame", "ADDON_RESTRICTION_STATE_CHANGED")
        advance(0.2)
    end
    advance(20)
    assert(attempts <= 20, "send attempts " .. attempts)
    eq(#C._sendQueue, 1, "table closure still held")
end)

---------------------------------------------------------------------
-- Addon messages: lockdown, throttle, permanent failures
---------------------------------------------------------------------
test("a lockdown holds, does not spin, and resumes with current state", function()
    host("DICE")
    result = LOCKED
    G:BroadcastState()
    G:BroadcastState()
    attempts, fired = 0, 0
    advance(300)
    assert(attempts >= 30 and attempts <= 70, "slow probing, got " .. attempts)
    assert(fired < 200, "timers fired " .. fired)
    eq(#sent, 0)
    assert(printedMatch("blocking addon messages"), "player told")
    G.state.betCopper = 7777
    result = OK
    advance(8)
    eq(C._locked, false, "unlocked")
    eq(#C._sendQueue, 0, "drained")
    local text = ""
    for _, s in ipairs(sent) do text = text .. s.msg end
    assert(text:find("7777", 1, true), "current state sent after resume")
    assert(printedMatch("sync resumed"))
end)

test("(success, code) returns are recognised as a lockdown", function()
    host("DICE")
    local original = C_ChatInfo.SendAddonMessage
    C_ChatInfo.SendAddonMessage = function() attempts = attempts + 1 return false, LOCKED end
    C:Send("HOST_END", "1")
    advance(20)
    C_ChatInfo.SendAddonMessage = original
    eq(#C._sendQueue, 1, "held, not dropped")
end)

test("the restriction event resumes sooner than the slow check", function()
    host("DICE")
    result = LOCKED
    C:Send("COMBAT", "1")
    advance(0.5)
    result = OK
    fire("GambleMateCommFrame", "ADDON_RESTRICTION_STATE_CHANGED", 5, 0)
    advance(0.2)
    eq(count("COMBAT"), 1, "sent right after the event")
end)

test("a locked queue stays bounded and keeps only the latest action", function()
    host("DICE")
    result = LOCKED
    for i = 1, 400 do
        G:BroadcastState()
        C:Send("COMBAT", tostring(i % 2))
        C:Send("PING", FG.VERSION)
        C:Send("RAIL", "bet" .. i)
        C:Send("PAUSE", "x" .. i)
    end
    assert(#C._sendQueue <= 4, "queue grew to " .. #C._sendQueue)
    result = OK
    advance(10)
    local rail, last = 0, nil
    for _, s in ipairs(sent) do
        local v = s.msg:match("^S|RAIL|(.*)$")
        if v then rail, last = rail + 1, v end
    end
    eq(rail, 1, "one rail action")
    eq(last, "bet400", "the latest one")
end)

test("old clicks expire, but leaving and closing a table do not", function()
    host("DICE")
    result = LOCKED
    C:Send("ACT", "1|ROLL")
    C:Send("LEAVE", "1")
    C:Send("HOST_END", "101")
    C:Send("HOST_END", "102")
    advance(90)
    result = OK
    advance(10)
    eq(count("ACT"), 0, "stale action")
    eq(count("LEAVE"), 1, "leave")
    eq(count("HOST_END"), 2, "each closed table")
end)

local function statePayload(phase, session, size)
    return table.concat({ 900, session, "DICE", 1000, 1, phase }, ":") .. "|" .. string.rep("x", size or 10)
end

test("a payout is re-sent whole after a lockdown interrupts it", function()
    host("DICE")
    local allowed = 2
    result = function()
        if allowed > 0 then allowed = allowed - 1 return OK end
        return LOCKED
    end
    C:Send("STATE", statePayload("PAYOUT", 5, 700))
    advance(30) -- longer than receivers keep a partial message
    eq(#sent, 2, "interrupted after two parts")
    sent, result = {}, OK
    G.state.host = nil
    advance(10)
    local parts, id = {}, nil
    for _, s in ipairs(sent) do
        local mid, i, total = s.msg:match("^M|([^|]+)|(%d+)|(%d+)|")
        if mid then id = id or mid; if mid == id then parts[tonumber(i)], parts.total = true, tonumber(total) end end
    end
    for i = 1, assert(parts.total, "payout sent") do assert(parts[i], "missing part " .. i) end
end)

test("a held in-progress snapshot is never replayed", function()
    host("DICE")
    result = LOCKED
    C:Send("STATE", statePayload("PLAYING", 5))
    C:Send("STATE", statePayload("LOBBY", 6))
    C:SendWhisper("Blue Bird-Home", "HAND", "900:5:1,2")
    eq(#C._sendQueue, 0, "nothing stale kept")
    result = OK
    advance(10)
    for _, s in ipairs(sent) do assert(not s.msg:find("900:5", 1, true), "stale: " .. s.msg) end
end)

test("held messages follow the group out of an instance", function()
    host("DICE")
    instance, result = true, LOCKED
    C:Send("HOST_END", "55")
    instance, result = false, function(_, channel) return channel == "PARTY" and OK or NOT_IN_GROUP end
    advance(10)
    eq(count("HOST_END"), 1)
end)

test("a non-host asks the host for the table after a lockdown", function()
    G.state.host, G.state.phase, G.state.tableId = "Blue Bird-Home", "LOBBY", 9
    result = LOCKED
    C:Send("PING", FG.VERSION)
    advance(6)
    result = OK
    advance(12)
    assert(count("PING") >= 1, "resync requested")
end)

test("leaving the group clears a lockdown", function()
    host("DICE")
    result = LOCKED
    C:Send("LEAVE", "1")
    eq(C._locked, true)
    grouped = false
    advance(12)
    result = OK
    C:OnGroupChanged()
    eq(C._locked, false)
    grouped = true
    C:Send("PING", FG.VERSION)
    advance(1)
    eq(count("PING"), 1, "sends normally again")
end)

test("a probe that fails another way does not wedge the queue", function()
    result = LOCKED
    C:Send("LEAVE", "1")
    result = NOT_IN_GROUP
    advance(30)
    result = OK
    advance(12)
    eq(C._locked, false, "still checking")
end)

test("throttling delays messages instead of dropping them", function()
    host("DICE")
    result = THROTTLED
    C:Send("HOST_END", "77")
    attempts = 0
    advance(20)
    assert(attempts <= 20, "backs off, got " .. attempts)
    eq(#C._sendQueue, 1, "still queued")
    result = 8
    advance(5)
    result = OK
    advance(3)
    eq(count("HOST_END"), 1)
end)

test("an endless throttle eventually drops the message", function()
    result = THROTTLED
    C:Send("LEAVE", "1")
    advance(120)
    eq(#C._sendQueue, 0)
end)

test("a throttled queue stays bounded", function()
    host("TUG")
    result = THROTTLED
    for i = 1, 300 do
        C:Send("TUG_SYNC", "s" .. i)
        C:Send("TUG_PULL", "42|1")
        C:Send("PING", FG.VERSION)
        G:BroadcastState()
    end
    assert(#C._sendQueue <= 12, "queue grew to " .. #C._sendQueue)
    result = OK
    advance(10)
    local pulls
    for _, s in ipairs(sent) do pulls = s.msg:match("^S|TUG_PULL|42|(%d+)$") or pulls end
    eq(pulls, "16", "waiting pulls are combined up to the host's limit")
end)

test("permanent failures still drop after four tries", function()
    result = NOT_IN_GROUP
    C:Send("LEAVE", "1")
    advance(3)
    eq(attempts, 4)
    eq(#C._sendQueue, 0)
    assert(C._lastSendStatus:find("dropped after 4 attempts", 1, true))
end)

test("private cards: undeliverable targets are reported once", function()
    host("POKER")
    coalesced.party1 = true
    C:SendWhisper("Blue Bird-Home", "HAND", "1:2:3,4")
    C:SendWhisper("Blue Bird-Home", "HAND", "1:2:3,4")
    local warnings = 0
    for _, m in ipairs(printed) do if m:find("unconnected realm", 1, true) then warnings = warnings + 1 end end
    eq(warnings, 1)
    advance(2)
    result = NOT_IN_GROUP
    C:SendWhisper("Blue Jay-Home", "HAND", "1:2:3,4")
    advance(3)
    assert(printedMatch("Could not deliver private"), "host told")
end)

test("whisper targets use the readable full name when units are hidden", function()
    FG:GetGroupMembers()
    C:SendWhisper("Green-Other", "HAND", "1:2:3,4")
    eq(sent[1].target, "Green-Other")
    hiddenUnits.party3 = true
    advance(1)
    C:SendWhisper("Green-Other", "HAND", "1:2:3,4")
    eq(sent[2] and sent[2].target, "Green-Other")
end)

test("instance groups use INSTANCE_CHAT", function()
    instance = true
    eq(FG:GetAddonChannel(), "INSTANCE_CHAT")
    eq(FG:GetAnnounceChannel(), "INSTANCE_CHAT")
    C:Send("PING", FG.VERSION)
    eq(sent[1].channel, "INSTANCE_CHAT")
end)

---------------------------------------------------------------------
-- Group chat posts
---------------------------------------------------------------------
local function withChat(native, shim, fn)
    local savedNative, savedShim, savedLock = C_ChatInfo.SendChatMessage, SendChatMessage, C_ChatInfo.InChatMessagingLockdown
    C_ChatInfo.SendChatMessage, SendChatMessage = native, shim
    FG:SaveSetting("stealthMode", false)
    local ok, err = pcall(fn)
    C_ChatInfo.SendChatMessage, SendChatMessage, C_ChatInfo.InChatMessagingLockdown = savedNative, savedShim, savedLock
    if not ok then error(err, 0) end
end

test("chat posts use C_ChatInfo first, then the global", function()
    local native, shim = {}, {}
    local function toNative(m, ch) native[#native + 1] = m .. "@" .. ch end
    local function toShim(m, ch) shim[#shim + 1] = m .. "@" .. ch end
    withChat(toNative, toShim, function()
        C:SendGroupChat({ "one", "two" }, true)
        advance(1)
        eq(#native, 2) eq(#shim, 0) eq(native[1], "one@PARTY") eq(native[2], "two@PARTY")
    end)
    withChat(toNative, nil, function() C:SendGroupChat("three", true) eq(native[3], "three@PARTY") end)
    withChat(nil, toShim, function()
        C:SendGroupChat({ "four", "five" }, true)
        advance(1)
        eq(shim[1], "four@PARTY") eq(shim[2], "five@PARTY")
    end)
end)

test("chat posts never error", function()
    withChat(nil, nil, function()
        eq(C:SendGroupChat({ "a", "b" }, true), false)
        advance(1)
        assert(printedMatch("not allowing group chat posts"))
    end)
    withChat(function() error("blocked") end, nil, function()
        eq(C:SendGroupChat({ "a", "b" }, true), false)
        advance(1)
    end)
    local calls = 0
    withChat(function() calls = calls + 1 end, nil, function()
        C_ChatInfo.InChatMessagingLockdown = function() return true end
        eq(C:SendGroupChat("a", true), false)
        eq(calls, 0, "not attempted in a chat lockdown")
    end)
end)

test("chat text is valid: pipes escaped, UTF-8 whole, within 255 bytes", function()
    local got
    withChat(function(m) got = m end, nil, function()
        C:SendGroupChat("|cFFFF0000Pot 5g|r | Winners: A", true)
        eq(got, "Pot 5g || Winners: A")
        for pad = 0, 5 do
            C:SendGroupChat(string.rep("a", pad) .. string.rep("\208\150", 200), true)
            assert(#got <= 255)
            local body = got:gsub("%.%.%.$", ""):gsub("^a*", "")
            eq(#body % 2, 0, "cut inside a character")
            C:SendGroupChat(string.rep("a", pad) .. string.rep("|", 240), true)
            assert(#got <= 255)
            eq(#got:gsub("[^|]", "") % 2, 0, "unpaired pipe")
        end
    end)
end)

---------------------------------------------------------------------
-- /roll parsing
---------------------------------------------------------------------
-- Live client strings, plus how the client prints them.
local KO = "%s \235\139\152\236\157\180 \236\163\188\236\130\172\236\156\132\235\165\188 \234\181\180\235\160\164 %d|1\236\157\180;\234\176\128; \235\130\152\236\153\148\236\138\181\235\139\136\235\139\164. (%d-%d)"
local ROLL_STRINGS = {
    enUS = "%s rolls %d (%d-%d)",
    deDE = "%1$s w\195\188rfelt. Ergebnis: %2$d (%3$d-%4$d)",
    frFR = "%s obtient un %d (%d-%d).",
    esES = "%s tira los dados y obtiene %d (%d-%d)",
    ptBR = "%s tira %d (%d-%d)",
    ruRU = "%s \208\178\209\139\208\177\209\128\208\176\209\129\209\139\208\178\208\176\208\181\209\130 %d (%d-%d)",
    koKR = KO,
    zhCN = "%s\230\142\183\229\135\186%d\239\188\136%d-%d\239\188\137",
    zhTW = "%s\230\147\178\229\135\186%d(%d-%d)",
}
local function rollText(template, name, value)
    return (string.format((template:gsub("%%%d%$", "%%")), name, value, 1, 1000))
end
local function rollRound(locale)
    RANDOM_ROLL_RESULT = ROLL_STRINGS[locale]
    G:Init()
    startRound("DICE", 3)
end
local function rollOf(name) return (G:GetPlayerEntry(name) or {}).roll end

for locale, template in pairs(ROLL_STRINGS) do
    test("rolls parse in " .. locale, function()
        rollRound(locale)
        fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", rollText(template, "Blue Bird", 412))
        eq(rollOf("Blue Bird-Home"), 412, "First Last name")
        eq(rollOf("Blue Jay-Home"), nil, "nobody else")
        fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", rollText(template, "Green-Other", 77))
        eq(rollOf("Green-Other"), 77, "cross-realm name")
    end)
end

test("Korean rolls also parse once the particle is resolved", function()
    rollRound("koKR")
    local text = rollText(KO, "Blue Jay", 9):gsub("|1([^;]*);[^;]*;", "%1")
    fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", text)
    eq(rollOf("Blue Jay-Home"), 9)
end)

test("a roll that could be two people is ignored", function()
    rollRound("enUS")
    fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", "Blue rolls 500 (1-1000)")
    fire("GambleMateRollFrame", "CHAT_MSG_SYSTEM", "Blue Bird-Elsewhere rolls 500 (1-1000)")
    eq(rollOf("Blue Bird-Home"), nil)
    eq(rollOf("Blue Jay-Home"), nil)
end)

---------------------------------------------------------------------
-- Large money (Retail gold cap)
---------------------------------------------------------------------
test("gold input: separators, bounds and junk", function()
    eq(FG:ParseGoldInput("1,500g"), 15000000)
    eq(FG:ParseGoldInput("1,000"), 10000000)
    eq(FG:ParseGoldInput("9,999,999g 99s 99c"), 99999999999)
    eq(FG:ParseGoldInput("9999999"), 99999990000)
    eq(FG:ParseGoldInput("99999999999999"), 99999999999)
    eq(FG:ParseGoldInput(1e300), 99999999999)
    eq(FG:ParseGoldInput(0 / 0), 0)
    eq(FG:ParseGoldInput("2.5"), 25000)
    eq(FG:ParseGoldInput("5g 25s"), 52500)
    eq(FG:ParseGoldInput("50s"), 5000)
    for _, unclear in ipairs({ "1,5g", "10,5g", "1,50g", "1.500,50g", "1 500g", "1,5", "5x", "2.5c" }) do
        eq(FG:ParseGoldInput(unclear), 0, unclear)
    end
    eq(FG:ParseGoldInput("5 gold 20 silver 3 copper"), 52003)
    eq(FG:ParseGoldInput("1g20s5c"), 12005)
    eq(FG:ParseGoldInput("-5"), 0)
end)

test("gold-cap amounts format and sync exactly", function()
    eq(FG:FormatMoneyPlain(99999999999), "9999999g 99s 99c")
    assert(G:ClaimHost("DICE", 1000))
    assert(G:DepositToBank("Blue Bird-Home", 100000))
    assert(G:HostChangeBuyIn(99999999999))
    eq(G.state.betCopper, 99999999999, "buy-in limit")
    L:AdjustBank("Blue Bird-Home", 90000000000, "DEPOSIT", 0, "test")
    sent = {}
    G:BroadcastState()
    advance(5)
    local text = {}
    for _, s in ipairs(sent) do text[#text + 1] = s.msg:match("^M|[^|]+|%d+|%d+|(.*)$") or s.msg end
    text = table.concat(text)
    assert(text:find("99999999999", 1, true), "exact on the wire")
    assert(not text:find("e+", 1, true) and not text:find("-2147483648", 1, true))
end)

if failures > 0 then error(failures .. " of " .. tests .. " compatibility tests failed", 0) end
print("PASS all " .. tests .. " compatibility tests")
