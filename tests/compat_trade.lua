-- Run from the addon root: lua5.1 tests/compat_trade.lua
--
-- Trade checks against a small model of each client's trade window. The model
-- follows Blizzard's own UI source: TradePlayerInputMoneyFrame is forbidden,
-- PLAYER_TRADE_MONEY reports the player's gold and TRADE_MONEY_CHANGED the
-- partner's, and events only reach frames that registered them. The source does
-- not say how C_TradeInfo.SetTradeMoney treats addons, so each client runs with
-- every possible answer.
assert(_VERSION == "Lua 5.1")

local CLIENTS = {
    -- deferred: the completion message can arrive after TRADE_CLOSED.
    { name = "Retail", version = "12.1.7", deferred = true },
    { name = "Forever", version = "1.60.1", deferred = true },
    { name = "MoP", version = "5.5.4" },
    { name = "Titan", version = "3.80.2" },
    { name = "TBC", version = "2.5.6" },
    { name = "Era", version = "1.15.9" },
}
local ME, BIRD, JAY, FAR_BIRD = "Host-Home", "Blue Bird-Home", "Blue Jay-Home", "Blue Bird-Far"
local ACCEPT = "Accept" .. "Trade"

local function noop() end
local function eq(actual, expected, label)
    if actual ~= expected then
        error((label or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local files = {}
for file in io.lines("GambleMate.toc") do
    file = file:gsub("%s+$", "")
    if file:match("%.lua$") then files[#files + 1] = file end
end
assert(#files > 0, "GambleMate.toc lists no Lua files")

-- Loads a fresh addon into a fresh client. `money` is what SetTradeMoney does
-- for an addon: "open", "click" (needs a button press), "never", or "lag".
local function NewClient(client, money)
    local w = { mine = 0, theirs = 0, gold = 300000000000, popups = 0, accepts = 0, initiated = 0,
        inRange = true, playerItems = {}, targetItems = {}, chat = {}, party = { BIRD, JAY, FAR_BIRD } }
    local clock, timers, frames = 0, {}, {}

    local function widget()
        local self = { _shown = true, _events = {} }
        local methods = {
            RegisterEvent = function(s, event) s._events[event] = true end,
            UnregisterEvent = function(s, event) s._events[event] = nil end,
            SetScript = function(s, name, fn) s["_" .. name] = fn end,
            Show = function(s) s._shown = true end,
            Hide = function(s) s._shown = false end,
            SetShown = function(s, shown) s._shown = shown and true or false end,
            IsShown = function(s) return s._shown end,
            SetText = function(s, text) s._text = text end,
            GetText = function(s) return s._text end,
        }
        return setmetatable(self, { __index = function(_, key)
            if methods[key] then return methods[key] end
            if type(key) ~= "string" or not key:match("^%u") then return nil end
            if key:match("^Create") or key == "GetParent" then return widget end
            if key:match("^Get") then return function() return 0 end end
            if key:match("^Is") then return function() return false end end
            return noop
        end })
    end
    local function newFrame()
        local f = widget()
        frames[#frames + 1] = f
        return f
    end
    function w.fire(event, ...)
        for i = 1, #frames do
            local f = frames[i]
            if f._events[event] and f._OnEvent then f._OnEvent(f, event, ...) end
        end
    end
    function w.advance(seconds)
        local stop = clock + seconds
        while true do
            local best
            for i = #timers, 1, -1 do
                local t = timers[i]
                if t.cancelled then table.remove(timers, i)
                elseif t.due <= stop and (not best or t.due < best.due) then best = t end
            end
            if not best then break end
            clock = best.due
            if best.once then best.cancelled = true else best.due = clock + best.interval end
            best.fn(best)
        end
        clock = stop
    end
    local function timer(delay, fn, once)
        local t = { due = clock + delay, interval = math.max(delay, 0.01), fn = fn, once = once,
            Cancel = function(s) s.cancelled = true end }
        timers[#timers + 1] = t
        return t
    end
    local function split(full)
        local name, realm = full:match("^(.*)%-(.-)$")
        return name, realm ~= "Home" and realm or nil
    end
    local function blocked(name)
        w.popups = w.popups + 1
        w.fire("ADDON_ACTION_FORBIDDEN", "GambleMate", name)
    end

    CreateFrame, CreateFont = newFrame, widget
    UIParent, TradeFrame = widget(), widget()
    SlashCmdList, DEFAULT_CHAT_FRAME = {}, { AddMessage = function(_, text) w.chat[#w.chat + 1] = text end }
    geterrorhandler = function() return error end
    GetTime = function() return clock end
    time = function() return 1700000000 + math.floor(clock) end
    date = os.date
    GetBuildInfo = function() return client.version, w.build or "1" end
    GetMoney = function() return w.gold end
    GetRealmName = function() return "Home" end
    UnitName = function(unit)
        if unit == "NPC" then
            if type(w.partner) ~= "string" then return w.partner end
            return split(w.partner)
        end
        local full = unit == "player" and ME or w.party[tonumber(unit:match("^party(%d+)"))]
        if full then return split(full) end
    end
    UnitExists = function(unit) return UnitName(unit) ~= nil end
    UnitClass = function() return "Warrior", "WARRIOR" end
    UnitIsConnected = function() return true end
    IsInGroup = function() return true end
    IsInRaid = function() return false end
    IsInGuild = function() return false end
    GetNumSubgroupMembers = function() return #w.party end
    GetNumGroupMembers = function() return #w.party + 1 end
    C_Timer = { NewTicker = function(d, fn) return timer(d, fn) end, After = function(d, fn) timer(d, fn, true) end }
    Enum = { RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 2 } }
    C_ChatInfo = { RegisterAddonMessagePrefix = function() return 0 end, SendAddonMessage = function() return 0 end }
    ERR_TRADE_COMPLETE, ERR_TRADE_CANCELLED = "Handel abgeschlossen.", "Handel abgebrochen."
    issecretvalue = function(value) return type(value) == "userdata" end
    InCombatLockdown = function() return w.combat or false end
    CheckInteractDistance = function()
        if w.combat then blocked("CheckInteractDistance()") return nil end
        return w.inRange
    end
    InitiateTrade = function(unit) w.initiated, w.initiatedUnit = w.initiated + 1, unit end
    _G[ACCEPT] = function() w.accepts = w.accepts + 1 end

    -- Trade window
    TradeFrameRecipientNameText = { GetText = function() return w.label end }
    GetPlayerTradeMoney = function() return w.mine end
    GetTargetTradeMoney = function() return w.theirs end
    GetTradePlayerItemInfo = function(slot) return unpack(w.playerItems[slot] or {}, 1, 8) end
    GetTradeTargetItemInfo = function(slot) return unpack(w.targetItems[slot] or {}, 1, 7) end
    local input = setmetatable({}, {
        __index = function(_, key)
            if key == "IsForbidden" then return function() return true end end
            error("forbidden frame read: " .. tostring(key))
        end,
        __newindex = function() w.tainted = true end,
    })
    TradePlayerInputMoneyFrame = input
    MoneyInputFrame_SetCopper = function(f)
        f.expectChanges = 0 -- Blizzard writes this before any frame method
        error("forbidden frame method")
    end
    SetTradeMoney = nil
    function w.type(copper) -- the player types an amount
        w.mine = copper
        w.fire("PLAYER_TRADE_MONEY")
    end
    C_TradeInfo = { SetTradeMoney = function(copper)
        if money == "never" or (money == "click" and not w.clicking) then blocked("SetTradeMoney()") return end
        if money == "lag" then timer(0.2, function() w.type(copper) end, true) else w.type(copper) end
    end }

    local FG = {}
    GambleMateDB, GambleMateCharDB = nil, nil
    for _, file in ipairs(files) do assert(loadfile(file))("GambleMate", FG) end
    FG:InitDB()
    FG:SaveSetting("stealthMode", true)
    FG.Comm:Init()
    FG.Ledger:Init()
    FG.Games:Init()
    FG.Trade:Init()
    w.FG, w.T, w.L, w.G = FG, FG.Trade, FG.Ledger, FG.Games
    w.advance(5)

    function w.host(stack)
        assert(w.G:ClaimHost("DICE", 1000))
        for _, name in ipairs(w.party) do assert(w.G:DepositToBank(name, stack)) end
        for _, p in ipairs(w.G.state.players) do w.G:HandleNextRoundVote(p.name, "CONT") end
    end
    function w.bank(name) return w.L:GetBankBalance(name) end
    function w.open(name, role, amount)
        w.partner, w.mine, w.theirs = name, 0, 0
        if role then w.T:SetIntent(role, type(name) == "string" and name or BIRD, amount) end
        w.fire("TRADE_SHOW")
        w.advance(0.15)
    end
    function w.offer(copper)
        w.theirs = copper
        w.fire("TRADE_MONEY_CHANGED")
    end
    function w.click()
        w.clicking = true
        w.T.banner.fillBtn._OnClick(w.T.banner.fillBtn)
        w.clicking = false
    end
    -- The partner accepts, then the player; the window empties and closes.
    function w.finish(message)
        w.fire("TRADE_ACCEPT_UPDATE", 1, 0)
        w.fire("TRADE_ACCEPT_UPDATE", 1, 1)
        if not client.deferred then w.fire("UI_INFO_MESSAGE", 1, message or ERR_TRADE_COMPLETE) end
        w.mine, w.theirs, w.playerItems, w.targetItems = 0, 0, {}, {}
        w.fire("PLAYER_TRADE_MONEY")
        w.fire("TRADE_MONEY_CHANGED")
        w.fire("TRADE_CLOSED")
        if client.deferred then w.fire("UI_INFO_MESSAGE", 1, message or ERR_TRADE_COMPLETE) end
        w.fire("TRADE_CLOSED")
    end
    function w.status() return w.T.banner.statusTxt._text or "" end
    function w.expectStatus(text, label)
        assert(w.T.banner._shown, (label or "banner") .. ": banner hidden")
        if not w.status():find(text, 1, true) then
            error((label or "banner") .. ": expected '" .. text .. "', got '" .. w.status() .. "'", 2)
        end
    end
    return w
end

local tests = {}
local function test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end

test("automatic fill records the exact cash-out and leaves the forbidden gold box alone", function(client)
    for _, money in ipairs({ "open", "lag" }) do
        local w = NewClient(client, money)
        w.host(10000)
        w.open(BIRD, "CASHOUT", 10000)
        w.advance(0.5)
        eq(w.mine, 10000, money .. " fill")
        w.expectStatus("Gold filled", money)
        assert(not w.tainted, "wrote to the forbidden gold box")
        w.finish()
        eq(w.bank(BIRD), 0, money .. " balance")
        eq(w.popups, 0, money .. " blocked actions")
    end
end)

test("a client that blocks the fill asks once, then stays manual", function(client)
    local w = NewClient(client, "never")
    w.host(10000)
    w.open(BIRD, "CASHOUT", 10000)
    eq(w.popups, 1, "automatic attempt")
    w.expectStatus("Enter ")
    assert(w.T.banner.fillBtn._shown, "a click may still be allowed")
    w.click()
    eq(w.popups, 2, "clicked attempt")
    assert(not w.T.banner.fillBtn._shown, "a button that cannot work is hidden")
    assert(not w.tainted, "wrote to the forbidden gold box")
    w.type(10000)
    w.expectStatus("Gold filled", "typed by hand")
    w.type(9000)
    w.expectStatus("Enter ", "wrong amount")
    w.type(10000)
    w.finish()
    eq(w.bank(BIRD), 0, "typed cash-out")
    w.open(JAY, "CASHOUT", 10000)
    eq(w.popups, 2, "later trades do not ask again")
    w.expectStatus("Enter ", "later trade")
    w.type(10000)
    w.finish()
    eq(w.bank(JAY), 0, "second typed cash-out")
    w.build = "2"
    w.open(FAR_BIRD, "CASHOUT", 10000)
    eq(w.popups, 3, "a new client build is tried again")
end)

test("a client that needs a click keeps the button", function(client)
    local w = NewClient(client, "click")
    w.host(10000)
    w.open(BIRD, "CASHOUT", 10000)
    eq(w.popups, 1, "automatic attempt")
    w.click()
    eq(w.mine, 10000, "clicked fill")
    w.expectStatus("Gold filled")
    w.finish()
    eq(w.bank(BIRD), 0)
    w.open(JAY, "CASHOUT", 10000)
    eq(w.popups, 1, "no second automatic attempt")
    assert(w.T.banner.fillBtn._shown, "button stays available")
    w.click()
    w.finish()
    eq(w.bank(JAY), 0)
end)

test("gold lowered after an earlier offer is not recorded at the old amount", function(client)
    for _, order in ipairs({ "revoke first", "money first", "item update" }) do
        local w = NewClient(client, "open")
        w.FG:SaveSetting("autoFillTrade", false)
        w.host(10000)
        w.open(BIRD, "CASHOUT", 10000)
        w.type(10000)
        if order == "item update" then
            w.fire("TRADE_TARGET_ITEM_CHANGED", 1)
            w.type(5000)
        else
            w.fire("TRADE_ACCEPT_UPDATE", 1, 0)
            if order == "revoke first" then w.fire("TRADE_ACCEPT_UPDATE", 0, 0) end
            w.type(5000)
            if order == "money first" then w.fire("TRADE_ACCEPT_UPDATE", 0, 0) end
        end
        w.finish()
        eq(w.bank(BIRD), 10000, order .. ": 5000 paid must not clear 10000")
        w.open(JAY, "CASHOUT", 10000)
        w.type(5000)
        w.fire("TRADE_ACCEPT_UPDATE", 1, 0)
        w.fire("TRADE_ACCEPT_UPDATE", 0, 0)
        w.type(10000)
        w.finish()
        eq(w.bank(JAY), 0, order .. ": corrected amount is recorded")
    end
end)

test("an unknown or secret partner is never recorded for a namesake", function(client)
    for _, label in ipairs({ "Blue Bird", "Blue Bird (*)" }) do
        for _, hidden in ipairs({ "missing", "secret" }) do
            local w = NewClient(client, "open")
            w.host(10000)
            w.label = label
            w.open(hidden == "secret" and newproxy(false) or nil, "DEPOSIT", 700)
            w.offer(700)
            w.finish()
            eq(w.bank(BIRD), 10000, hidden .. " " .. label)
            eq(w.bank(FAR_BIRD), 10000, hidden .. " " .. label)
        end
    end
end)

test("partners with the same name on two realms stay separate", function(client)
    local w = NewClient(client, "open")
    w.host(10000)
    w.label = "Blue Bird (*)"
    w.open(FAR_BIRD, "DEPOSIT", 700)
    w.offer(700)
    w.finish()
    eq(w.bank(FAR_BIRD), 10700, "other realm")
    eq(w.bank(BIRD), 10000, "same name, own realm")
end)

test("items count before the client knows their names, and empty slots do not", function(client)
    local cases = {
        { "playerItems", 1, { nil, 134400 } }, { "targetItems", 6, { nil, 134400 } },
        { "playerItems", 6, { nil, nil, nil, nil, nil, nil, nil, 6948 } },
        { "targetItems", 1, { nil, nil, nil, nil, nil, nil, 6948 } },
        { "targetItems", 7, { "Hearthstone", 134414 } },
    }
    for _, case in ipairs(cases) do
        local w = NewClient(client, "open")
        w.host(10000)
        w.open(BIRD, "DEPOSIT", 700)
        w.offer(700)
        w[case[1]][case[2]] = case[3]
        w.fire(case[1] == "playerItems" and "TRADE_PLAYER_ITEM_CHANGED" or "TRADE_TARGET_ITEM_CHANGED", case[2])
        w.finish()
        eq(w.bank(BIRD), 10000, case[1] .. " slot " .. case[2])
    end
    local w = NewClient(client, "open")
    w.host(10000)
    for slot = 1, 7 do
        w.playerItems[slot] = { nil, "", 0, nil, nil, nil, nil, 0 }
        w.targetItems[slot] = { nil, 0, 0, nil, nil, nil, 0 }
    end
    w.open(BIRD, "DEPOSIT", 700)
    w.offer(700)
    w.finish()
    eq(w.bank(BIRD), 10700, "empty slots")
end)

test("opening a trade reports range, and works in combat without a blocked call", function(client)
    local w = NewClient(client, "open")
    w.host(10000)
    w.inRange = false
    w.chat = {}
    eq(w.T:OpenTradeWithPlayer(BIRD, "CASHOUT", 10000), false, "out of range")
    eq(w.initiated, 0, "no trade request")
    assert(table.concat(w.chat, "\n"):find("out of trade range", 1, true), "range message")
    w.inRange, w.combat = true, true
    eq(w.T:OpenTradeWithPlayer(FAR_BIRD, "CASHOUT", 10000), true, "in combat")
    eq(w.initiated, 1, "trade request")
    eq(w.initiatedUnit, "party3", "unit of the player on the other realm")
    eq(w.popups, 0, "blocked calls")
    eq(w.bank(BIRD), 10000)
    eq(w.bank(FAR_BIRD), 10000)
end)

test("an accepted trade is recorded when the next partner's window replaces it first", function(client)
    for _, both in ipairs({ 1, 0 }) do
        for _, event in ipairs({ "PLAYER_TRADE_MONEY", "TRADE_MONEY_CHANGED" }) do
            local w = NewClient(client, "open")
            w.host(10000)
            w.open(BIRD, "CASHOUT", 10000)
            w.fire("TRADE_ACCEPT_UPDATE", 1, both)
            w.partner, w.mine = JAY, 0
            w.fire(event)
            w.fire("TRADE_SHOW")
            w.fire("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
            eq(w.bank(BIRD), 0, event .. " accepted cash-out")
            eq(w.bank(JAY), 10000, event .. " next partner")
        end
    end
end)

test("a refusal during combat is not remembered", function(client)
    local w = NewClient(client, "never")
    w.host(10000)
    w.combat = true
    w.open(BIRD, "CASHOUT", 10000)
    w.click()
    eq(w.popups, 2, "refused in combat")
    w.combat = false
    w.partner = nil
    w.fire("TRADE_CLOSED")
    w.open(JAY, "CASHOUT", 10000)
    eq(w.popups, 3, "tried again after combat")
end)

test("an unrelated blocked call does not disable the fill", function(client)
    local w = NewClient(client, "open")
    w.host(10000)
    w.fire("ADDON_ACTION_BLOCKED", "GambleMate", "UNKNOWN()")
    w.fire("ADDON_ACTION_FORBIDDEN", "OtherAddon", "SetTradeMoney()")
    w.open(BIRD, "CASHOUT", 10000)
    eq(w.mine, 10000)
end)

test("ten million gold is recorded to the copper", function(client)
    local amount = 99999999999
    local w = NewClient(client, "open")
    w.host(10000)
    w.open(BIRD, "DEPOSIT", amount)
    w.offer(amount)
    w.finish()
    eq(w.bank(BIRD), amount + 10000, "deposit")
    w.open(BIRD, "CASHOUT", amount + 10000)
    eq(w.mine, amount + 10000, "fill")
    w.finish()
    eq(w.bank(BIRD), 0, "cash-out")
end)

test("cancelled and unfinished trades change nothing", function(client)
    local w = NewClient(client, "open")
    w.host(10000)
    w.open(BIRD, "CASHOUT", 10000)
    w.finish(ERR_TRADE_CANCELLED)
    eq(w.bank(BIRD), 10000, "cancelled")
    w.open(BIRD, "CASHOUT", 10000)
    w.fire("TRADE_ACCEPT_UPDATE", 1, 0)
    w.fire("TRADE_CLOSED")
    w.fire("TRADE_CLOSED")
    w.advance(20)
    w.fire("UI_INFO_MESSAGE", 1, ERR_TRADE_COMPLETE)
    eq(w.bank(BIRD), 10000, "closed long before a completion")
    eq(w.accepts, 0, "acceptance is always manual")
end)

local failures = 0
for _, t in ipairs(tests) do
    local bad = {}
    for _, client in ipairs(CLIENTS) do
        local ok, err = pcall(t.fn, client)
        if not ok then bad[#bad + 1] = client.name .. ": " .. tostring(err) end
    end
    if #bad == 0 then
        print("PASS " .. t.name .. " (" .. #CLIENTS .. " clients)")
    else
        failures = failures + 1
        print("FAIL " .. t.name .. "\n  " .. table.concat(bad, "\n  "))
    end
end
if failures > 0 then error(failures .. " of " .. #tests .. " trade compatibility tests failed", 0) end
print("PASS " .. #tests .. " trade compatibility tests")
