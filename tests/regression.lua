-- Run from the addon root with lua5.1 tests/regression.lua
assert(_VERSION == "Lua 5.1")
math.randomseed(tonumber(os.getenv("GAMBLEMATE_TEST_SEED")) or 517)
local FG, clock, timers, gold, grouped = {}, 0, {}, 100000000, true
local me, a, b, c = "Host-Home", "Blue Bird-Home", "Blue Jay-Home", "Green-Home"
local party = { a, b, c }
local partner, gave, got, item
local function noop() end
local function eq(actual, expected, label)
    assert(actual == expected, (label or "value") .. " expected " .. tostring(expected) .. ", got " .. tostring(actual))
end
local function frame()
    return { RegisterEvent = noop, SetScript = function(self, k, f) self[k] = f end,
        Hide = noop, CreateTexture = frame, SetTexture = noop, SetFont = noop,
        SetShadowColor = noop, SetShadowOffset = noop, SetTextColor = noop }
end
CreateFrame, CreateFont = frame, frame
SlashCmdList, DEFAULT_CHAT_FRAME = {}, { AddMessage = noop }
geterrorhandler = function() return error end
GetTime = function() return clock end
time = function() return 1700000000 + math.floor(clock) end
date = os.date
GetMoney = function() return gold end
GetRealmName = function() return "Home" end
UnitName = function(unit)
    local full = unit == "player" and me or unit == "NPC" and partner or party[tonumber(unit:match("^party(%d+)"))]
    if full then return full:match("^(.*)%-(.-)$") end
end
UnitExists = function(unit) return UnitName(unit) ~= nil end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitIsConnected = function() return true end
IsInGroup = function() return grouped end
IsInRaid = function() return false end
GetNumSubgroupMembers = function() return #party end
GetNumGroupMembers = function() return #party+1 end
IsInGuild = function() return false end
GetPlayerTradeMoney = function() return gave end
GetTargetTradeMoney = function() return got end
GetTradeTargetItemInfo = function(slot) if slot == 7 then return item end end
local function timer(delay, fn, count)
    local t = { due = clock + delay, interval = delay, fn = fn, count = count,
        Cancel = function(self) self.cancelled = true end }
    timers[#timers+1] = t
    return t
end
C_Timer = { NewTicker = timer, After = function(d,f) return timer(d,f,1) end }
local function advance(seconds)
    local stop = clock + seconds
    while true do
        local nextTimer
        for i = #timers, 1, -1 do
            local t = timers[i]
            if t.cancelled then table.remove(timers,i)
            elseif t.due <= stop and (not nextTimer or t.due < nextTimer.due) then nextTimer = t end
        end
        if not nextTimer then break end
        clock = nextTimer.due
        nextTimer.due = clock + nextTimer.interval
        if nextTimer.count then
            nextTimer.count = nextTimer.count - 1
            if nextTimer.count <= 0 then nextTimer:Cancel() end
        end
        nextTimer.fn(nextTimer)
    end
    clock = stop
end
local sent, fail = {}, false
Enum = { RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 2 } }
C_ChatInfo = { RegisterAddonMessagePrefix = function() return 2 end,
    SendAddonMessage = function(_, msg)
        if fail then return 5 end
        sent[#sent+1] = msg
        return 0
    end }
local function read(path)
    local file = assert(io.open(path, "r"))
    local s = file:read("*a")
    file:close()
    return s
end
local modules = 0
for file in io.lines("GambleMate.toc") do
    if file:match("%.lua$") then
        local source = read(file)
        for _, forbidden in ipairs({"Accept".."Trade%s*%(", "UIPanelButton".."Template", "BasicFrame".."Template", "InputBox".."Template"}) do
            assert(not source:match(forbidden), file .. " contains " .. forbidden)
        end
        assert(loadfile(file))("GambleMate", FG)
        modules = modules + 1
    end
end
eq(modules,9)
eq(FG.VERSION, "2.6.0")
eq(read("GambleMate.toc"):match("## Version: ([%d.]+)"), FG.VERSION, "TOC version")
assert(FG.GAME_INFO.SLOTS.retired and FG.GAME_INFO.BLACKJACK.retired)
local G,L,C,T = FG.Games,FG.Ledger,FG.Comm,FG.Trade
FG:InitDB()
C:Init()
L:Init()
G:Init()
T:Init()
assert(C._prefixOk)
advance(5)
print("PASS Lua 5.1 TOC load 9/9 and module constraints")

local function clean()
    G:ResetLocalState()
    FG.simMode, FG.simAsPlayer, FG._simCharDB = false, false, nil
    GambleMateDB = nil
    FG:InitDB()
    G.state = G:CreateEmptyState()
    timers, sent, C._sendQueue, C._draining = {}, {}, {}, false
    T.active, T.closedSnapshot, T._intent, T._overlapQueue, T._ambiguousReservations = nil, nil, nil, {}, {}
    T._recentAcceptedCloseUntil, T._unresolvedAmbiguous = 0, nil
    grouped, party, gold = true, { a,b,c }, 100000000
    FG:SaveSetting("stealthMode", true)
end
local function lock()
    for _, p in ipairs(G.state.players) do G:HandleNextRoundVote(p.name,"CONT") end
end
local function host(game, count, stack)
    clean()
    assert(G:ClaimHost(game,1000))
    for i=1,count do assert(G:DepositToBank(party[i],stack or 10000)) end
    lock()
end
local function runRound()
    local st = G.state
    for i=1,1200 do
        if st.phase == "PAYOUT" then return end
        if st.game == "DICE" and not G:GetMyPlayerEntry().roll then G:SendAction("ROLL")
        elseif G:IsMyTurn() and st.game == "DEATHROLL" then G:SendAction("ROLL")
        elseif G:IsMyTurn() and st.game == "POKER" then
            G:SendAction(st.poker.currentBet > G:GetMyPlayerEntry().streetBet and "CALL" or "CHECK")
        end
        advance(0.2)
    end
    error("stalled " .. st.game .. " " .. st.phase .. " seat " .. st.turnIndex)
end
local combinations = 0
for _, game in ipairs(FG.GAME_ORDER) do
    for _, size in ipairs({4,10,20,40}) do
        for _, player in ipairs({false,true}) do
            clean()
            FG:SaveSetting("lastGame", game)
            FG:SaveSetting("defaultBetCopper",1003)
            FG:SaveSetting("pvpRakePct",3)
            FG:ToggleSimMode(true,size,player)
            if player then G:HandlePlayerJoin(me) else assert(G:ClaimHost(game,1003)) end
            local st = G.state
            eq(st.game,game)
            eq(G:IsHost(),not player)
            eq(#st.players,size,game .. " roster")
            local banks = {}
            for i,p in ipairs(st.players) do
                if p.name ~= st.host then
                    L:AdjustBank(p.name,50000-L:GetBankBalance(p.name),"DEPOSIT")
                    banks[p.name] = 50000
                end
                p.side = (i%2)+1
            end
            G:RefreshPlayerBanks()
            lock()
            assert(G:CanStartRound())
            G:StartGame()
            eq(#st.players,size,"funded participants")
            runRound()
            local net, committed, paid = st.rakeCopper,0,st.rakeCopper
            for _, p in ipairs(st.players) do
                net = net + p.net
                paid = paid + p.payout
                committed = committed + p.collectedCopper
                if banks[p.name] then eq(L:GetBankBalance(p.name),banks[p.name]+p.net,game.." bank") end
            end
            eq(net,0,game.." net + rake")
            eq(paid,committed,game.." payouts + rake")
            assert(L:HasRecordedSession(st.sessionId))
            combinations = combinations+1
        end
    end
end
eq(combinations,48)
print("PASS 48/48 funded simulations (6 games x 4 sizes x 2 roles), exact copper and Bank reconciliation")

-- Recovery uses only saved variables. Throw away all in-memory players.
host("POKER",2)
G:StartGame()
G:SendAction("BET:250")
G:HandlePlayerAction(a,"RAISE:300")
eq(L:GetBankBalance(a),9350)
local db = FG:GetCharDB()
eq(db.activeSession.players[2].committed,650)
eq(db.activeSession.settled,false)
eq(G:ClaimHost("DICE",500),false)
G:ReturnToLobby()
eq(G.state.phase,"PLAYING")
G.state = G:CreateEmptyState()
G:RestoreHostSessionIfNeeded()
eq(G.state.phase,"LOBBY")
eq(L:GetBankBalance(a),10000)
eq(L:GetBankBalance(b),10000)
G:RestoreHostSessionIfNeeded()
G:RecoverInterruptedRound()
eq(L:GetBankBalance(a),10000)
lock()
G:StartGame()
FG:FireCallback("LEFT_GROUP")
FG:FireCallback("LEFT_GROUP")
eq(L:GetBankBalance(a),10000)
eq(db.activeSession,nil)
host("DICE",1)
G:StartGame()
G.state = G:CreateEmptyState()
grouped = false
G:RestoreHostSessionIfNeeded()
eq(L:GetBankBalance(a),10000)
host("POKER",1)
G:StartGame()
G:SendAction("BET:300")
G:HandlePlayerAction(a,"CALL")
db = FG:GetCharDB()
db.activeSession = {tableId=G.state.tableId, sessionId=G.state.sessionId, players={{name=me},{name=a}}}
G.state = G:CreateEmptyState()
G:RecoverInterruptedRound()
G:RecoverInterruptedRound()
eq(L:GetBankBalance(a),10000,"legacy interrupted snapshot")
host("DICE",1)
G:StartGame()
G:ApplyDiceRoll(G:GetMyPlayerEntry(),1,999)
G:ApplyDiceRoll(G:GetPlayerEntry(a),2,1)
advance(2)
db = FG:GetCharDB()
db.activeSession = {tableId=G.state.tableId, sessionId=G.state.sessionId, players={{name=me},{name=a}}}
G.state = G:CreateEmptyState()
G:RecoverInterruptedRound()
eq(L:GetBankBalance(a),9000,"legacy settled snapshot")
print("PASS C1 interrupted raises, duplicate restore, leave, ungrouped reload and host replacement")

host("POKER",2)
local st = G.state
L:AdjustBank(a,-9750,"ADJUST")
G:RefreshPlayerBanks()
G:StartGame()
G:SendAction("BET:400")
G:HandlePlayerAction(a,"CALL")
assert(G:GetPlayerEntry(a).allIn)
G:HandlePlayerAction(b,"CALL")
eq(st.poker.street,"FLOP")
G:SendAction("CHECK")
eq(G:GetCurrentTurnPlayer().name,b)
G:HandlePlayerAction(b,"CHECK")
eq(st.poker.street,"TURN")
G:RefundActiveRoundBets()
eq(L:GetBankBalance(a),250)
local function tiers(rail,rake)
    local p = { {name=me,bet=100}, {name=a,bet=300}, {name=b,bet=500}, {name=c,bet=400,status="FOLD"} }
    if rail then p[5] = {name="Fan-Home",role="RAIL",backTarget=me,bet=50} end
    G.state.players, G.state.pvpRakePct = p,rake
    G:SettleHoldemPools({p[1]},{[me]=true},1300,false,{{score=3},{score=2},{score=1}})
    local total = G.state.rakeCopper
    for _, v in ipairs(p) do total=total+v.net end
    eq(total,0)
    return p
end
local p = tiers(false,0)
eq(p[1].net,300)
eq(p[2].net,300)
eq(p[3].net,-200)
eq(p[4].net,-400)
p = tiers(true,10)
eq(p[1].net,188)
eq(p[2].net,240)
eq(p[3].net,-220)
eq(p[5].net,67)
eq(G.state.rakeCopper,125)
p = {{name=me,bet=500}, {name=a,bet=500}, {name=b,bet=100,status="FOLD"},
    {name=c,role="RAIL",backTarget=me,bet=100}}
G.state.players, G.state.pvpRakePct = p,0
G:SettleHoldemPools({p[1]},{[me]=true},1100,false,{{score=3},{score=2}})
eq(p[4].net,220,"folded chips stay in the main pot")
eq(p[1].net,380)
host("POKER",2,100)
G:StartGame()
eq(G.state.phase,"PAYOUT","all-in antes run out")
eq(#G.state.poker.board,5)
local savedBalance = L:GetBankBalance(a)
assert(FG:GetCharDB().activeSession.settled)
G.state = G:CreateEmptyState()
G:RestoreHostSessionIfNeeded()
eq(L:GetBankBalance(a),savedBalance)
print("PASS C2 all-in turns, tiered pots, folded chips, uncalled excess, rail and rake")

host("POKER",1)
gold = 10099
G:StartGame()
eq(G.state.phase,"LOBBY")
gold = 10300
G:StartGame()
eq(G:GetHostLiquidityStatus().freeGold,200)
G:SendAction("BET:201")
eq(G:GetMyPlayerEntry().bet,100)
G:SendAction("CHECK")
G:HandlePlayerAction(a,"BET:300")
G:SendAction("CALL")
G:SendAction("RAISE:100")
eq(G:GetMyPlayerEntry().bet,100)
eq(G:GetHostLiquidityStatus().freeGold,200)
print("PASS C3 bankroll start, bet, call and raise limits")

clean()
G.state.host, G.state.phase, G.state.tableId = a,"LOBBY",1
G:AddPlayerInternal(me).bankCopper = 50
L:AdjustBank(a,5000,"DEPOSIT")
T:SetIntent("CASHOUT",a,50)
eq(T:ResolveTradeContext(a).autoFillCopper,0)
eq(T:ResolveTradeContext(a).role,"WITHDRAW")
partner,gave,got = a,0,50
local filled = 0
SetTradeMoney = function(amount) filled=amount end
T:OnTradeShow()
advance(0.5)
eq(filled,0)
T:SnapshotTradeMoney()
T:OnTradeComplete()
eq(L:GetBankBalance(a),5000)
T:SetIntent("DEPOSIT",a,100)
eq(T:ResolveTradeContext(a).autoFillCopper,100)
host("DICE",1)
local function trade(role,outgoing,incoming,expected,confirm)
    T._intent = nil
    partner,gave,got = a,outgoing,incoming
    if role then T:SetIntent(role,a,expected) end
    T:OnTradeShow()
    T:SnapshotTradeMoney()
    if confirm then T:ConfirmBankTrade() end
    T:OnTradeComplete()
    T:OnTradeComplete()
end
local journal = #L:GetJournal()
trade(nil,0,500)
trade(nil,500,0)
trade("DEPOSIT",500,0,500)
trade("DEPOSIT",0,501,500)
trade("DEPOSIT",100,600,500)
trade("CASHOUT",9999,0,10000)
item = "Enchant"
trade("DEPOSIT",0,500,500)
item = nil
T:SetIntent("DEPOSIT",a,500)
partner, gave, got = b,0,500
T:OnTradeShow()
T:SnapshotTradeMoney()
T:OnTradeComplete()
T:SetIntent("DEPOSIT",a,500)
partner = a
T:OnTradeShow()
partner = b
T:SnapshotTradeMoney()
T:OnTradeComplete()
eq(#L:GetJournal(),journal)
eq(L:GetBankBalance(a),10000)
trade(nil,0,500,nil,true)
eq(L:GetBankBalance(a),10500)
trade("DEPOSIT",0,500,500)
eq(L:GetBankBalance(a),11000)
trade("CASHOUT",11000,0,11000)
eq(L:GetBankBalance(a),0)
print("PASS C4/H7 directional intents, exact gold-only confirmation and duplicate completion")

host("DICE",2)
assert(G._autoContinuePending)
local sid = G.state.sessionId
G:HostChangeBuyIn(2000)
assert(not G._autoContinuePending)
C:DispatchBody(a,"VOTE|"..sid.."|0|CONT","PARTY")
eq(G:GetPlayerEntry(a).nextVote,"")
advance(2)
eq(G.state.phase,"LOBBY")
lock()
G:SetLobbyOption("pvpRakePct",G.RAKE_OPTIONS[2])
assert(not G._autoContinuePending and not G:CanStartRound())
lock()
G:HandlePlayerJoin(c)
assert(not G._autoContinuePending)
G:HandleNextRoundVote(b,"")
G:StartGame()
eq(#G.state.players,2)
eq(L:GetBankBalance(b),10000)
G:HostForceTurn()
G:HostForceTurn()
advance(2)
eq(G.state.phase,"PAYOUT")
eq(G:GetPlayerEntry(b).status,"NEXT")
eq(G.state.potCopper,4000,"waiting player excluded from pot")
local waiting = G:GetPlayerEntry(b)
local wireState = G:DeserializeState(G:SerializeState())
wireState.sessionId = sid+100
wireState.host = a
wireState.players[1].name = "Other-Home"
for _, row in ipairs(wireState.players) do
    if row.name == waiting.name then row.name = me end
end
local oldState = G.state
G.state = wireState
local countBefore = #L:GetDB().history
G:RecordRoundToLedgerIfNeeded()
eq(#L:GetDB().history,countBefore,"remote NEXT has no tie")
G.state = oldState
eq(L:GetDB().players[b],nil)
G:HandleNextRoundVote(a,"CASH")
G:ReturnToLobby()
assert(not G:GetPlayerEntry(a))
host("DICE",2)
assert(G._autoContinuePending)
party = {a,c}
FG:FireCallback("GROUP_CHANGED")
assert(not G._autoContinuePending)
assert(not G:IsConfirmed(G:GetPlayerEntry(b)))
print("PASS H1 terms, timer cancellation, locked-only Force Start, CASH and NEXT exclusion")

-- Replay actual wire snapshots as another client, including same-session starts.
for _, game in ipairs({"BATTLE","RACE","TUG"}) do
    host(game,1)
    local function wire()
        local old = G.state.host
        G.state.host = a
        local data = G:SerializeState()
        G.state.host = old
        return data
    end
    local lobby = wire()
    G:StartGame()
    local playing = wire()
    G.state.rev = G.state.rev + 1
    local update = wire()
    G:ResetLocalState()
    local calls = 0
    FG:RegisterCallback(game.."_STARTED",function() calls = calls+1 end)
    G:OnReceiveState(a,lobby)
    G:OnReceiveState(a,playing)
    G:OnReceiveState(a,update)
    eq(calls,1,game.." starts")
    assert(FG.UI_Main:BeginAnimation(game))
    assert(not FG.UI_Main:BeginAnimation(game))
    local oldId = G.state.tableId
    local newer = lobby:gsub("^%d+",tostring(oldId+1))
    G:OnReceiveState(a,newer)
    G:OnReceiveState(a,update)
    eq(G.state.tableId,oldId+1)
    C:DispatchBody(a,"HOST_END|"..(oldId+1),"PARTY")
    G:OnReceiveState(a,newer)
    assert(not G:HasActiveSession())
end
host("POKER",1)
G.state.host = a
G.state.phase = "LOBBY"
G:OnReceivePrivateHand(a, G.state.tableId..":"..G.state.sessionId..":AS,KS")
eq(#G:GetMyPlayerEntry().cards,0)
print("PASS H2 same-session remote starts, duplicate guard and table replay rejection")

do
    clean()
    local st = G.state
    st.host, st.game, st.phase = a, "POKER", "PLAYING"
    st.tableId, st.sessionId, st.rev = 4294967301, 4294967302, 1
    G:AddPlayerInternal(me)
    local hand = st.tableId .. ":" .. st.sessionId .. ":AS,KS"
    G:OnReceivePrivateHand(a, hand)
    eq(G._myPrivatePokerHand.host, a)
    eq(G:GetMyPlayerEntry().cards[1], "AS")

    G:OnReceiveState(a, G:SerializeState())
    eq(G:GetMyPlayerEntry().cards[2], "KS", "same-host updates reattach the private hand")
    st = G.state
    st.host, st.rev = b, 2
    local swap = G:SerializeState()
    st.host, st.rev = a, 1
    party = { b, c }
    G:OnReceiveState(b, swap)
    eq(G.state.host, b)
    eq(G.state.sessionId, st.sessionId)
    eq(G.state.tableId, st.tableId)
    eq(G._myPrivatePokerHand, nil)
    eq(G:GetMyPlayerEntry().cards[1], "??", "identical round IDs from a different host cannot inherit cards")
    G:OnReceivePrivateHand(a, hand)
    eq(G._myPrivatePokerHand, nil)
    G:OnReceivePrivateHand(b, st.tableId .. ":" .. st.sessionId .. ":2S,3S")
    eq(G:GetMyPlayerEntry().cards[1], "2S")
    G.state.phase, G.state.rev = "LOBBY", 3
    G:OnReceiveState(b, G:SerializeState())
    eq(G._myPrivatePokerHand, nil)
end
print("PASS Hold'em private hands are scoped to the host and round")

clean()
local function makeSnapshot(phase,rev)
    local s = G.state
    s.game, s.tableId, s.sessionId, s.host = "DICE", 100, 200, a
    s.phase, s.rev = phase,rev
    if #s.players == 0 then
        for i=1,40 do
            local entry = G:AddPlayerInternal(i == 1 and me or "RaidMember"..i.."-Home")
            entry.resultText = string.rep("x",68)
            entry.net = i == 1 and 39000 or -1000
        end
    end
    return G:SerializeState()
end
local playing = makeSnapshot("PLAYING",1)
local terminal = makeSnapshot("PAYOUT",2)
local lobby = makeSnapshot("LOBBY",3)
local chunks = #C:BuildPackets("STATE",terminal,"RAID")
assert(chunks >= 28)
C:Send("STATE",playing)
C:Send("STATE",terminal)
C:Send("STATE",lobby)
eq(C._lastSendStatus,"STATE enqueued")
advance(15)
eq(#sent,3*chunks,"all chunks")
G.state = G:CreateEmptyState()
for _, packet in ipairs(sent) do C:OnAddonMessage(packet,"RAID",a) end
eq(G.state.phase,"LOBBY")
eq(#L:GetDB().history,1)
eq(L:GetDB().history[1].netCopper,39000)
-- Do not discard an unsent PLAYING snapshot needed by a queued private hand.
C._draining = true
assert(C:Send("STATE",playing))
assert(C:SendWhisper(a,"HAND","100:200:AS,KS"))
assert(C:Send("STATE",lobby))
eq(#C._sendQueue,2*chunks+1)
eq(C._sendQueue[chunks+1].msgType,"HAND")
print("PASS H3 40-player "..chunks.."-chunk payout delivered and recorded before lobby")

host("DICE",2)
assert(not FG:SamePlayer("Blue Jay-Other",b))
assert(not FG:IsMe("Host-Elsewhere"))
assert(not FG:IsPlayerInGroup("Blue Bird-Elsewhere"))
assert(FG:SamePlayer("Blue Bird",a))
party[4] = "Blue Bird-Other"
eq(FG:ResolveGroupName("Blue Bird"),nil)
eq(FG:ResolveGroupName("Blue Bird-Other"),party[4])
G:StartGame()
G:OnSystemChatRoll("Blue Bird rolls 55 (1-1000)")
eq(G:GetPlayerEntry(a).roll,nil)
party[4] = nil
G:OnSystemChatRoll("Blue rolls 4 (1-1000)")
G:OnSystemChatRoll("Blue Sky rolls 10 (1-1000)")
G:OnSystemChatRoll("Blue Bird-Other rolls 10 (1-1000)")
assert(not G:GetPlayerEntry(a).roll and not G:GetPlayerEntry(b).roll)
G:OnSystemChatRoll("Blue Jay rolls 88 (1-1000)")
eq(G:GetPlayerEntry(b).roll,88)
assert(not G:GetPlayerEntry(a).roll)
G.state.paused=true
G:HostForceTurn()
G:OnSystemChatRoll("Blue Bird rolls 42 (1-1000)")
G:HandlePlayerAction(me,"ROLL")
assert(not G:GetMyPlayerEntry().roll and not G:GetPlayerEntry(a).roll)
G.state.paused=false
G:HostForceTurn()
assert(G:GetMyPlayerEntry().forcedRoll)
G:OnSystemChatRoll("Blue Bird rolls 100 (1-1000)")
G.state.paused=true
advance(4)
eq(G.state.phase,"PLAYING")
G.state.paused=false
advance(2)
eq(G.state.phase,"PAYOUT")
assert(G:GetMyPlayerEntry().resultText:find("Host roll"))
host("DEATHROLL",2)
G:StartGame()
G.state.turnIndex = 2
G:GetPlayerEntry(a).status = "PLAYING"
G:OnSystemChatRoll("Blue Jay rolls 50 (1-"..G.state.deathrollMax..")")
eq(G.state.turnIndex,2)
G:HostForceTurn()
G.state.paused=true
advance(3)
eq(G.state.turnIndex,0)
G.state.paused=false
advance(2)
assert(G.state.turnIndex > 0)
for _, game in ipairs({"BATTLE","RACE","TUG"}) do
    host(game,1)
    G:StartGame()
    G.state.paused=true
    advance(60)
    eq(G.state.phase,"PLAYING")
    G.state.paused=false
    advance(60)
    eq(G.state.phase,"PAYOUT")
end
print("PASS H4/H5 realm and roll identity, host labels, paused actions and timers")

host("POKER",1)
G:StartGame()
G.state.paused = true
G:SendAction("FOLD")
G:HandlePlayerAction(me,"BET:200")
G:HostForceTurn()
eq(G:GetMyPlayerEntry().bet,100)
eq(G.state.turnIndex,1)
G.state.paused = false
local function redacted()
    local wire = G:DeserializeState(G:SerializeState())
    for _, seat in ipairs(wire.players) do
        for _, card in ipairs(seat.cards) do eq(card,"??","private card") end
    end
end
redacted()
G.state.poker.currentBet = 6000000000
G.state.poker.betStep = 4000000000
local pk = G:DeserializeState(G:SerializeState()).poker
eq(pk.currentBet,6000000000)
eq(pk.betStep,4000000000)
G:SendAction("FOLD")
eq(G.state.phase,"PAYOUT")
redacted()
host("POKER",2)
G:StartGame()
G:CloseTable()
redacted()
for _, seat in ipairs(G.state.players) do eq(#seat.cards,0) end
host("POKER",2)
G:StartGame()
G:SendAction("FOLD")
while G.state.phase=="PLAYING" do G:HostForceTurn() end
local showdown = G:DeserializeState(G:SerializeState())
eq(showdown.players[1].cards[1],"??")
assert(showdown.players[2].cards[1] ~= "??")
print("PASS H5/H6 poker pause, cancellation, muck, fold-only, showdown and >32-bit amounts")

host("TUG",1)
G:StartGame()
advance(3.2)
local tg = G.state.tug
sid = G.state.sessionId
eq(tg.phase,"PULLING")
C:DispatchBody(a,"TUG_PULL|"..(sid-1).."|5","PARTY")
C:DispatchBody(a,"TUG_PULL|5","PARTY")
eq(tg.p2,0)
for i=1,100 do C:DispatchBody(a,"TUG_PULL|"..sid.."|5","PARTY") end
assert(tg.p2 > 0 and tg.p2 <= 1+16*tg.elapsed)
G.state.paused = true
local frozen = tg.p2
advance(10)
G:HandleTugPull(a,5,sid)
eq(tg.p2,frozen)
G.state.paused = false
tg.ropePos, G._tugPendingDelta1, G._tugPendingDelta2 = 0, 0, 0
advance(1.05)
C:DispatchBody(a,"TUG_PULL|"..sid.."|9","PARTY")
eq(tg.p2,frozen+9,"a throttled second of clicks counts in full")
tg.ropePos, G._tugPendingDelta1, G._tugPendingDelta2 = 0, 0, 0
for i=1,10 do advance(0.15) G:HandleTugPull(a,5,sid) end
assert(tg.p2 <= 1+16*tg.elapsed and tg.p2 > 10)
print("PASS H8 session-bound cumulative Tug budget and pause")

host("DICE",2)
G:ForceResumeCombat()
assert(not G._combatOverride)
G:OnReceiveMemberCombat(a,"1")
G:ForceResumeCombat()
assert(not G._combatOverride)
G:OnReceiveMemberCombat(a,"1")
assert(G:IsCombatPaused())
G:HandlePlayerLeave(a)
assert(not G:IsCombatPaused() and not G._remoteCombatants[a])
G:OnReceiveMemberCombat(b,"1")
party = {a,c}
FG:FireCallback("GROUP_CHANGED")
assert(not G:IsCombatPaused() and not G._remoteCombatants[b])
clean()
G.state.host,G.state.phase,G.state.tableId = a,"LOBBY",12
G:AddPlayerInternal(me)
FG._inCombatState = true
FG:SaveSetting("hideOnCombat",true)
FG:SetHideOnCombat(false,true)
eq(sent[#sent],"S|COMBAT|0")
G:RequestLeave()
eq(sent[#sent-1],"S|COMBAT|0")
eq(sent[#sent],"S|LEAVE|")
print("PASS combat clear on disable, leave and roster departure, idle Resume")

clean()
for _, kind in ipairs({"GUILD_REQ","GUILD_STAT","HAND","ACT"}) do
    local old, calls = C._handlers[kind],0
    C:RegisterHandler(kind,function() calls = calls + 1 end)
    for _,ch in ipairs({"RAID","PARTY","INSTANCE_CHAT","GUILD","WHISPER","SAY"}) do
        C:DispatchBody(a,kind.."|test",ch)
    end
    eq(calls,kind == "ACT" and 3 or 1,kind)
    C:RegisterHandler(kind,old)
end
C.frame:OnEvent("PLAYER_LOGIN")
assert(C._prefixOk)
fail = true
C:Send("PING","test")
assert(C._lastSendStatus:find("retry"))
advance(2)
eq(#C._sendQueue,0)
assert(C._lastSendStatus:find("dropped after 4 attempts"))
fail = false
print("PASS channel allowlists, duplicate prefix and retry exhaustion")

clean()
SlashCmdList.GAMBLEMATE("simplayer 10")
assert(FG.simAsPlayer and G:IsAuthority() and not G:IsHost())
G._simPending, G._autoContinuePending = true,true
SlashCmdList.GAMBLEMATE("sim")
assert(FG.simMode and not FG.simAsPlayer and G:IsHost() and G:IsAuthority())
assert(not G._simPending and not G._autoContinuePending)
SlashCmdList.GAMBLEMATE("simplayer 4")
assert(FG.simAsPlayer and not G:IsHost() and G:IsAuthority())
eq(FG.simSize,4)
G:ResetLocalState()
assert(not G._simPending and not G._autoContinuePending)
print("PASS simulator role switch and pending flag reset")

clean()
local realm = "Home"
GetRealmName = function() return realm end
GetGuildInfo = function() return "Raiders" end
IsInGuild = function() return true end
local guild = L:GetGuildRosterStore()
guild[a],guild[b] = {name=a},{name=b}
realm = "Away"
assert(not L:GetGuildRosterStore()[a])
realm = "Home"
GetNumGuildMembers = function() return 2 end
GetGuildRosterInfo = function(i) if i == 1 then return a end end
L:GetSortedGuildLeaderboard()
assert(guild[b],"partial roster must not prune")
GetGuildRosterInfo = function(i) return i==1 and a or me end
L:GetSortedGuildLeaderboard()
assert(guild[a] and not guild[b])
for i=1,180 do L:AddHistoryEntry({game="DICE",ts=i,netCopper=i}) end
local profile = L:BuildMyGuildProfile()
eq(#profile.curve,24)
eq(profile.rounds[24].round,150)
eq(profile.rounds[24].net,180)
local remote = L:DeserializeGuildProfile(a,L:SerializeGuildProfile(profile))
for i=2,24 do
    local point = remote.rounds[i]
    eq(point.ts,point.round+30)
    eq(point.game,"DICE")
    eq(point.net,point.ts)
    eq(remote.curve[i],(31+point.ts)*point.round/2)
end
IsInGuild = function() return false end
local readme = read("README.md")
assert(readme:find("shared pot") and readme:find("animated dice") and readme:find("Host roll"))
assert(not readme:find("ToS") and readme:find("manually"))
assert(read("UI_Stats.lua"):find("Last 150 rounds"))
print("PASS guild realm isolation, roster pruning, equity sample metadata and documentation")

-- Exercise the real action-bar and header functions with small widget doubles.
local function widget()
    return setmetatable({SetText=function(self,v) self.text=v end,
        SetValue=function(self,v) self.value=v end,
        SetEnabledState=function(self,v) self.enabled=v end,
        SetTooltip=function(self,title,body) self.tip=body end,
        IsShown=function() return false end}, {__index=function() return noop end})
end
local ui = FG.UI_Main
host("POKER",3)
for i=1,5 do G:AddPlayerInternal("More"..i.."-Home") end
ui.contextStrip = {}
for _,key in ipairs({"gameIcon","gameName","phaseChip","subLine","statBet","statPot","statPlayers","closeTblBtn","postBtn","rosterBtn"}) do
    ui.contextStrip[key] = widget()
end
UIParent = {GetWidth=function() return 800 end,GetHeight=function() return 600 end}
ui:RefreshContextStrip(G.state)
eq(ui.contextStrip.statPlayers.value,"5/5 (+4)")
G.state.host, G.state.phase = a,"PLAYING"
ui:RefreshContextStrip(G.state)
eq(ui.contextStrip.closeTblBtn.enabled,false)
eq(ui.contextStrip.closeTblBtn.tip,"Available in Lobby")
G.state.host,G.state.paused = me,true
ui.actionBar = {dot=widget(),title=widget(),sub=widget()}
local buttons
ui.LayoutActionButtons = function(_,btns) buttons=btns end
ui:RefreshActionBar(G.state)
eq(buttons[1].label,"Resume")
eq(#buttons,1)
buttons[1].onClick()
assert(not G:IsCombatPaused())
local dock = {GetScale=function() return 1 end, SetScale=function(self,n) self.scale=n end,
    GetCenter=function() return 400,300 end,ClearAllPoints=noop, SetPoint=noop}
assert(not FG.Theme:FitTableDocks(dock,true,true))
assert(dock.scale*1064 <= 800 and dock.scale*640 <= 600)
UIParent.GetWidth = function() return 1600 end
UIParent.GetHeight = function() return 900 end
assert(FG.Theme:FitTableDocks(dock,true,true))
ui.lobbyTug,ui.lobbyTugTitle1,ui.lobbyTugTitle2 = widget(),widget(),widget()
ui.lobbyTugModels = {{},{}}
for i=1,4 do
    ui.lobbyTugModels[1][i],ui.lobbyTugModels[2][i] = widget(),widget()
end
ui.ApplyTugPlayerModel = noop
G:AddPlayerInternal("Last-Home")
for i,seat in ipairs(G.state.players) do seat.side = i%2+1 end
ui:RefreshLobbyTug(G.state)
assert(ui.lobbyTugTitle1.text:find("+1 more",1,true))
assert(ui.lobbyTugTitle2.text:find("+1 more",1,true))
local src = read("UI_Main.lua")
assert(src:find("drawer:SetClampedToScreen(true)",1,true))
assert(src:find("stageRace:IsVisible()",1,true))
assert(src:find('SchedulePausableAfter("race_open"',1,true))
assert(src:find("TugOverflow(t1)",1,true) and src:find("TugOverflow(t2)",1,true))
assert(src:find("laneH - 2",1,true) and src:find("lane.popTxt:SetSize",1,true))
print("PASS header, pause controls, Leave, docking and animation layout guards")

-- Regression tests: Simulator PerformMyRoll, OnSystemChatRoll exact-vs-FirstName priority,
-- and Mount Derby horse selection before/after Join in 4/10-man Sim Player & Live Multiplayer!
clean()
local liveRollCalls = 0
RandomRoll = function() liveRollCalls = liveRollCalls + 1 end
FG:SaveSetting("lastGame", "DICE")
FG:ToggleSimMode(true, 4, true)
G:RequestJoin()
L:AdjustBank(me, 500000, "DEPOSIT")
G:RefreshPlayerBanks()
advance(2)
G:SendNextRoundVote("CONT")
advance(1.5)
eq(G.state.phase, "PLAYING", "sim player dice auto-started")
assert(G:IsMyTurn(), "sim player dice isMyTurn")
G:PerformMyRoll()
eq(liveRollCalls, 0, "sim PerformMyRoll must not call live RandomRoll")
assert(G:GetMyPlayerEntry().roll ~= nil, "sim PerformMyRoll applied locally")
assert(not G:GetMyPlayerEntry().forcedRoll, "sim PerformMyRoll not labeled host roll")
advance(6)
eq(G.state.phase, "PAYOUT", "sim player dice finished cleanly")
-- Verify live multiplayer still uses RandomRoll when available
clean()
host("DICE", 1)
G:StartGame()
G:PerformMyRoll()
eq(liveRollCalls, 1, "live PerformMyRoll uses server RandomRoll")
RandomRoll = nil

-- Exact match must beat FirstName fallback (e.g., player named "Blue" alongside "Blue Bird")
clean()
party = { "Blue-Home", "Blue Bird-Home", "Green-Home" }
assert(G:ClaimHost("DICE", 1000))
for i = 1, 3 do assert(G:DepositToBank(party[i], 10000)) end
lock()
G:StartGame()
G:OnSystemChatRoll("Blue rolls 777 (1-1000)")
eq(G:GetPlayerEntry("Blue-Home").roll, 777, "exact match wins over FirstName collision")
eq(G:GetPlayerEntry("Blue Bird-Home").roll, nil, "FirstName sibling untouched")

-- Mount Derby: pick horse BEFORE Join + 10-man Sim Player takes a racing lane + Take Seat toggle
clean()
FG:SaveSetting("lastGame", "RACE")
FG:ToggleSimMode(true, 10, true)
advance(2)
eq(#G:GetSeatPlayers(false), 6, "bots fill 6 lanes initially in 10-man sim player")
assert(G:GetMyPlayerEntry() == nil, "not joined yet")
local stateUpdates = 0
FG:RegisterCallback("STATE_UPDATED", function() stateUpdates = stateUpdates + 1 end)
G:RequestSetMount(5, "Thunder Hoof")
assert(stateUpdates >= 1, "RequestSetMount before join refreshes preview")
eq(FG:GetSetting("raceMountId"), 5)
eq(FG:GetSetting("raceMountName"), "Thunder Hoof")
G:RequestJoin()
local meRace = G:GetMyPlayerEntry()
assert(meRace ~= nil, "joined 10-man sim player race")
eq(meRace.role, "SEAT", "human player claims a racing lane in 10-man sim player")
eq(#G:GetSeatPlayers(false), 6, "still exactly 6 racing lanes")
eq(meRace.mountId, 5, "pre-join mount preserved on join")
eq(meRace.mountName, "Thunder Hoof", "pre-join mount name preserved on join")
G:RequestSetMount(7, "Zoom Bone")
eq(meRace.mountId, 7, "can switch horse as seated player in sim player mode")
eq(meRace.mountName, "Zoom Bone")
G:RequestToggleRole(true)
eq(meRace.role, "RAIL", "can switch to trackside rail")
assert(G:CanTakeSimSeat(), "CanTakeSimSeat true while bots hold lanes")
G:RequestToggleRole(false)
eq(meRace.role, "SEAT", "can take seat back from bot in 10-man sim player")
advance(1.5) -- Bots whose seats or picks changed must lock their new bets.
-- Locking bet then changing mount species keeps auto-start alive; changing rail target unlocks cleanly
L:AdjustBank(me, 500000, "DEPOSIT")
G:RefreshPlayerBanks()
G:SendNextRoundVote("CONT")
assert(G._autoContinuePending, "auto-start armed after CONT")
G:RequestSetMount(3, "Frosty Wolf")
assert(G._autoContinuePending, "changing mount species re-arms auto-start cleanly")
G:RequestToggleRole(true)
eq(meRace.nextVote, "", "switching role unlocks bet cleanly")
-- Live multiplayer JOIN carries pre-join mount selection to Host
clean()
host("RACE", 1)
C:DispatchBody(b, "JOIN|6|TurboStrider", "PARTY")
local remoteRacer = G:GetPlayerEntry(b)
assert(remoteRacer ~= nil)
eq(remoteRacer.mountId, 6, "remote JOIN preserves pre-join mountId")
eq(remoteRacer.mountName, "TurboStrider", "remote JOIN preserves pre-join mountName")
print("PASS simulator PerformMyRoll, exact-vs-FirstName roll resolution, and Mount Derby player horse selection")

do
    clean()
    G.state.host, G.state.phase, G.state.tableId = a, "LOBBY", 17
    local amount = 4294967890
    gold = amount + 100
    L:AdjustBank(a, amount, "DEPOSIT")
    T:SetIntent("HOST_CASHOUT", a, amount)
    eq(T:ResolveTradeContext(a).autoFillCopper, amount)
    eq(T:ResolveTradeContext(a).role, "HOST_CASHOUT")
    partner, gave, got = a, amount, 0
    T:OnTradeShow()
    T:SnapshotTradeMoney()
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 0, "Host Book cash-out at another player's table")

    L:AdjustBank(a, -amount, "ADJUST")
    T:SetIntent("HOST_COLLECT", a, amount)
    eq(T:ResolveTradeContext(a).autoFillCopper, 0)
    T:OnTradeShow()
    T:SnapshotTradeMoney()
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), -amount, "outgoing payment is never collected as an IOU")
    got, gave = amount, 0
    T:SetIntent("HOST_COLLECT", a, amount)
    T:OnTradeShow()
    T:SnapshotTradeMoney()
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 0, "Host Book collection at another player's table")

    host("DICE", 1, 1000)
    assert(G._autoContinuePending)
    T:SetIntent("HOST_CASHOUT", a, 1000)
    partner, gave, got = a, 1000, 0
    T:OnTradeShow()
    T:SnapshotTradeMoney()
    eq(T:GetReservedCashoutCopper(a), 1000)
    eq(G._autoContinuePending, false)
    eq(#G:GetReadyPlayers(), 1)
    assert(not G:CanStartRound())
    G:StartGame()
    eq(L:GetBankBalance(a), 1000, "round must leave the open cash-out reserved")
    local errorText
    local printError = FG.PrintError
    FG.PrintError = function(_, msg) errorText = msg end
    L:AdjustBank(a, -1, "ADJUST")
    T:OnTradeComplete()
    assert(errorText and errorText:find(a, 1, true) and errorText:find("1000 copper", 1, true))
    eq(L:GetBankBalance(a), 999)
    FG.PrintError = printError
    eq(T:GetReservedCashoutCopper(a), 0)
end
print("PASS Host Book trade direction, exact large copper, cash-out reservation and reconciliation failures")

do
    host("DICE", 2)
    local function OpenDeposit(name, amount)
        partner, gave, got = name, 0, amount
        T:SetIntent("DEPOSIT", name, amount)
        T:OnTradeShow()
        T.frame:OnEvent("TRADE_MONEY_CHANGED")
    end
    OpenDeposit(a, 300)
    got = 0
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T.frame:OnEvent("TRADE_CLOSED")
    eq(T.active, nil)
    eq(T.closedSnapshot.theirCopper, 300, "pre-close acceptance must preserve the offer")
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 10300)

    OpenDeposit(a, 500)
    got = 0
    T.frame:OnEvent("TRADE_MONEY_CHANGED")
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeComplete()
    T:OnTradeClosed()
    eq(L:GetBankBalance(a), 10300, "explicit money changes may clear an offer")

    OpenDeposit(a, 700)
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeClosed()
    OpenDeposit(b, 900)
    T:OnTradeComplete()
    eq(L:GetBankBalance(b), 10000, "a late completion must not settle the new offer")
    eq(L:GetBankBalance(a), 11000, "the uniquely accepted deposit settles")
    assert(T.active and T.active.partner == b)
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeComplete()
    T:OnTradeClosed()
    eq(L:GetBankBalance(b), 10900, "the new trade can complete before its close")
    eq(L:GetBankBalance(a), 11000)

    OpenDeposit(a, 600)
    T:OnTradeClosed()
    advance(11)
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 11000, "expired snapshots cannot settle")

    item = "Enchant"
    OpenDeposit(a, 200)
    item, got = nil, 0
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeClosed()
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 11000, "empty teardown cannot erase captured items")
end
print("PASS trade teardown, close ordering, overlapping completion and item safeguards")

do
    host("DICE", 3)
    local function Open(name, role, amount, mine, theirs, tradedItem)
        partner, gave, got, item = name, mine, theirs, tradedItem
        if role then T:SetIntent(role, name, amount) end
        T.frame:OnEvent("TRADE_SHOW")
        T.frame:OnEvent("TRADE_MONEY_CHANGED")
    end
    local function Accept() T.frame:OnEvent("TRADE_ACCEPT_UPDATE", true, 1) end
    local function Close() T.frame:OnEvent("TRADE_CLOSED") end
    local function Complete() T.frame:OnEvent("UI_INFO_MESSAGE", 0, "Trade complete.") end
    local function Cancel() T.frame:OnEvent("UI_INFO_MESSAGE", 0, "Trade cancelled.") end

    for _, tradedItem in ipairs({ false, "Enchant" }) do
        Open(a, nil, 0, 0, 0, tradedItem or nil)
        Accept()
        Close()
        Open(b, "DEPOSIT", 50, 0, 50)
        local open = T.active
        local hides, hideBanner = 0, T.HideBanner
        T.HideBanner = function(self) hides = hides + 1; hideBanner(self) end
        eq(#T._overlapQueue, 1, "ordinary accepted closes can emit completion")
        Complete()
        Complete()
        eq(T.active, open)
        eq(hides, 0, "late or duplicate completion keeps the new banner visible")
        T.HideBanner = hideBanner
        Accept()
        Complete()
    end
    eq(L:GetBankBalance(a), 10000)
    eq(L:GetBankBalance(b), 10100)

    Open(a, "DEPOSIT", 80, 0, 80)
    Close()
    Open(b, "DEPOSIT", 60, 0, 60)
    eq(#T._overlapQueue, 0, "unaccepted close must not mask the new trade")
    Accept()
    Complete()
    eq(L:GetBankBalance(a), 10000)
    eq(L:GetBankBalance(b), 10160)

    Open(a, "DEPOSIT", 80, 0, 80, "Enchant")
    Accept()
    gave, got, item = 0, 0, nil
    T.frame:OnEvent("TRADE_TARGET_ITEM_CHANGED")
    eq(T.active.theirCopper, 80)
    eq(T.active.hasItems, true)
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 0, 0)
    eq(T.active.bothAccepted, false)
    eq(T.active.theirCopper, 0)
    eq(T.active.hasItems, false)
    Accept()
    Close()
    Complete()
    Open(a, "DEPOSIT", 80, 0, 80, "Enchant")
    got, item = 0, nil
    T.frame:OnEvent("TRADE_PLAYER_ITEM_CHANGED")
    eq(T.active.theirCopper, 0, "unaccepted item updates replace copper and items together")
    eq(T.active.hasItems, false)
    Accept()
    Complete()
    eq(L:GetBankBalance(a), 10000)

    Open(a, "HOST_CASHOUT", 10000, 10000, 0)
    Accept()
    Close()
    eq(T:GetReservedCashoutCopper(a), 10000)
    Open(a, "CASHOUT", 10000, 10000, 0)
    local unconfirmed = T.active
    eq(unconfirmed.role, nil)
    eq(T:GetReservedCashoutCopper(a), 10000)
    Cancel()
    eq(T.active, unconfirmed, "the earlier cancellation leaves the new window open")
    eq(#T._overlapQueue, 0)
    eq(T:GetReservedCashoutCopper(a), 10000, "the cancellation is unresolved until another event")
    Close()
    Cancel()
    eq(T:GetReservedCashoutCopper(a), 0, "a second cancellation clears both windows")
    Open(a, "CASHOUT", 10000, 10000, 0)
    Cancel()
    eq(T:GetReservedCashoutCopper(a), 0, "an open cancellation releases its reservation immediately")
    assert(T.active.cancelled and not T.active.confirmed and not T.active.bothAccepted)
    Complete()
    eq(L:GetBankBalance(a), 10000, "a cancelled snapshot cannot settle")
    Close()
    eq(T.closedSnapshot, nil)
    eq(T:GetReservedCashoutCopper(a), 0)
    Open(a, "CASHOUT", 10000, 10000, 0)
    Accept()
    Complete()
    eq(L:GetBankBalance(a), 0)
    Open(b, "HOST_CASHOUT", 10160, 10160, 0)
    Accept()
    Close()
    eq(T:GetReservedCashoutCopper(b), 10160)
    local originalCancel = ERR_TRADE_CANCELLED
    ERR_TRADE_CANCELLED = "Localized cancellation"
    T.frame:OnEvent("UI_INFO_MESSAGE", 0, ERR_TRADE_CANCELLED)
    ERR_TRADE_CANCELLED = originalCancel
    eq(T:GetReservedCashoutCopper(b), 0)
    Open(b, "HOST_CASHOUT", 10160, 10160, 0)
    Accept()
    Close()
    Open(c, nil, 0, 0, 0)
    T.active = nil
    Cancel()
    eq(#T._overlapQueue, 0)
    eq(T:GetReservedCashoutCopper(b), 0)
    Open(b, "HOST_CASHOUT", 10160, 10160, 0)
    Accept()
    Close()
    advance(11)
    eq(T:GetReservedCashoutCopper(b), 0)
    Complete()
    eq(L:GetBankBalance(b), 10160)

    local warnings, printError = {}, FG.PrintError
    FG.PrintError = function(_, msg) warnings[#warnings + 1] = msg end
    L:AdjustOwed(a, 444, "Test receivable")
    L:AdjustBank(c, -10433, "BET", 0, "Test collection")
    Open(a, "DEPOSIT", 222, 0, 222)
    Accept()
    Close()
    Open(c, "HOST_COLLECT", 433, 0, 433)
    Accept()
    Close()
    Open(a, "LEDGER_SETTLE", 444, 0, 444)
    Accept()
    Complete()
    assert(T.active.ambiguous)
    eq(#T._overlapQueue, 0)
    for i, amount in ipairs({ "222", "433", "444" }) do
        assert(warnings[i]:find(i == 2 and c or a, 1, true))
        assert(warnings[i]:find(amount .. " copper", 1, true))
    end
    Close()
    Complete()
    Complete()
    eq(L:GetBankBalance(a), 0)
    eq(L:GetBankBalance(c), -433)
    eq(L:GetOwedBalance(a), 444)
    Open(b, "HOST_CASHOUT", 10160, 10160, 0)
    Accept()
    Close()
    Open(a, "DEPOSIT", 55, 0, 55)
    Accept()
    Close()
    Open(b, "DEPOSIT", 35, 0, 35)
    Complete()
    assert(T.active and not T.active.bothAccepted)
    eq(#warnings, 5, "multi-overlap warns for every transfer even with an unaccepted window")
    Complete()
    Accept()
    Complete()
    eq(L:GetBankBalance(b), 10195)

    Open(a, "DEPOSIT", 99, 0, 99)
    Accept()
    Close()
    Open(b, "DEPOSIT", 91, 0, 91)
    Close()
    Complete()
    eq(T.closedSnapshot, nil)
    eq(L:GetBankBalance(a), 99, "only the accepted close can settle when both windows closed")
    eq(L:GetBankBalance(b), 10195)

    Open(a, "DEPOSIT", 63, 0, 63)
    Accept()
    Close()
    Open(b, "DEPOSIT", 62, 0, 62)
    Accept()
    Close()
    Complete()
    eq(T.closedSnapshot, nil)
    eq(#T._overlapQueue, 0)
    eq(#warnings, 7)
    eq(L:GetBankBalance(a), 99)
    eq(L:GetBankBalance(b), 10195, "two accepted closes are ambiguous")
    FG.PrintError = printError
    eq(T:GetReservedCashoutCopper(b), 10160)
    advance(11)

    Open(a, "DEPOSIT", 101, 0, 101)
    Accept()
    Close()
    Open(b, "DEPOSIT", 103, 0, 103)
    Complete()
    Close()
    Complete()
    eq(T.closedSnapshot, nil)
    eq(L:GetBankBalance(a), 200)
    eq(L:GetBankBalance(b), 10195, "a duplicate completion cannot settle a closed, unaccepted deposit")

    Open(b, "HOST_CASHOUT", 10195, 10195, 0)
    Accept()
    Close()
    Open(a, "DEPOSIT", 101, 0, 101)
    Close()
    Cancel()
    eq(T.closedSnapshot, nil)
    eq(#T._overlapQueue, 1, "a closed, unaccepted cancellation leaves the previous accepted snapshot pending")
    eq(T:GetReservedCashoutCopper(b), 10195)
    Cancel()
    eq(T:GetReservedCashoutCopper(b), 0)

    Open(a, "DEPOSIT", 222, 7, 222, "Enchant")
    gave, item = 0, nil
    Accept()
    eq(T.active.myCopper, 7, "acceptance preserves a side of a two-way offer that disappears early")
    eq(T.active.hasItems, true)
    gave, got = 333, 0
    Accept()
    T.frame:OnEvent("TRADE_MONEY_CHANGED")
    eq(T.active.myCopper, 7)
    eq(T.active.theirCopper, 222)
    eq(T.active.hasItems, true)
    Close()
    Complete()
    eq(L:GetBankBalance(a), 200)
    Open(a, "DEPOSIT", 222, 7, 222)
    gave = 0
    Accept()
    Close()
    Complete()
    eq(L:GetBankBalance(a), 200, "partial teardown cannot turn a two-way offer into a one-way deposit")

    assert(G:DepositToBank(c, 1433))
    Open(b, "HOST_CASHOUT", 10195, 10195, 0)
    Accept()
    Close()
    Open(c, "CASHOUT", 1000, 1000, 0)
    Accept()
    Close()
    Open(a, "DEPOSIT", 42, 0, 42)
    Complete()
    eq(#T._overlapQueue, 0)
    eq(#T._ambiguousReservations, 2)
    eq(T:GetReservedCashoutCopper(b), 10195)
    eq(T:GetReservedCashoutCopper(c), 1000)
    Complete()
    Accept()
    Complete()
    eq(L:GetBankBalance(a), 242)
    Cancel()
    eq(T:GetReservedCashoutCopper(b), 10195, "later cancellation cannot release an unresolved overlap")
    advance(11)
    Cancel()
    eq(#T._ambiguousReservations, 0)
    eq(T:GetReservedCashoutCopper(b), 0)
    eq(T:GetReservedCashoutCopper(c), 0)

    for _, overlapEvent in ipairs({ Cancel, Complete }) do
        Open(b, "CASHOUT", 10195, 10195, 0)
        Accept()
        Close()
        Open(c, "CASHOUT", 1000, 1000, 0)
        local current = T.active
        Accept()
        overlapEvent()
        eq(T.active, current)
        assert(current.ambiguous)
        eq(T:GetReservedCashoutCopper(c), 1000, "an open ambiguous cash-out is counted once")
        eq(T:GetReservedCashoutCopper(c, current), 0)
        eq(T:GetReservedCashoutCopper(b), 10195)
        Complete()
        eq(T:GetReservedCashoutCopper(c), 1000, "completion cannot resolve the ambiguous open cash-out")
        eq(L:GetBankBalance(c), 1000)
        advance(11)
        eq(T:GetReservedCashoutCopper(c), 0)
    end

    Open(b, "HOST_CASHOUT", 10195, 10195, 0)
    Accept()
    Close()
    Open(b, nil, 0, 10195, 0)
    T:ConfirmBankTrade()
    eq(T.active.role, "BANK_TRADE", "manual confirmation must respect pending cash-out reservations")
    Cancel()
    Accept()
    T:ConfirmBankTrade()
    eq(T.active.role, "CASHOUT", "the open window can be confirmed once acceptance resolves the earlier cancellation")
    Complete()
    eq(L:GetBankBalance(b), 0)

    local sets, setter, printError = 0, SetTradeMoney, FG.PrintError
    local fillError
    SetTradeMoney = function() sets = sets + 1 end
    FG.PrintError = function(_, msg) fillError = msg end
    FG:SaveSetting("autoFillTrade", true)
    Open(c, "CASHOUT", 1000, 0, 0)
    assert(T.active.confirmed)
    assert(G:CashOutFromBank(c, 1000, "Test concurrent withdrawal"))
    advance(0.2)
    eq(sets, 0)
    eq(T.active.confirmed, false)
    eq(T.active.autoFillCopper, 0)
    eq(T.active.expectedAmount, 0)
    eq(T:GetReservedCashoutCopper(c), 0)
    eq(fillError, "Cash-out autofill cancelled: available Table Bank balance changed.")
    Close()
    Cancel()
    SetTradeMoney, FG.PrintError = setter, printError
end
print("PASS FIFO trade completion, revocation, cancellation and cash-out reservations")

do
    local function Open(name, role, amount)
        partner, item = name, nil
        gave, got = 0, amount
        if role == "CASHOUT" then gave, got = amount, 0 end
        T:SetIntent(role, name, amount)
        T:OnTradeShow()
        T:SnapshotTradeMoney("TRADE_MONEY_CHANGED")
        return T.active
    end
    local function Accept() T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1) end
    local function StartOverlap()
        host("DICE", 3)
        local first = Open(a, "CASHOUT", 10000)
        Accept()
        T:OnTradeClosed()
        return first, Open(b, "DEPOSIT", 70)
    end

    host("DICE", 3)
    Open(a, "DEPOSIT", 50)
    Accept()
    T:OnTradeComplete()
    local pending = Open(b, "DEPOSIT", 70)
    assert(pending.hadPriorAcceptedClose)
    local warning, warnings, oldError = nil, 0, FG.PrintError
    FG.PrintError = function(_, msg) warning, warnings = msg, warnings + 1 end
    T:OnTradeComplete()
    eq(T.active, pending, "P4-1 duplicate completion keeps a new unaccepted window open")
    T:OnTradeClosed()
    T:OnTradeComplete()
    FG.PrintError = oldError
    assert(warning and warning:find(b, 1, true) and warning:find("70 copper", 1, true),
        "an offer without both acceptances needs manual verification")
    eq(warnings, 1, "the disputed offer warns once across complete and close")
    eq(T.closedSnapshot, nil)
    eq(L:GetBankBalance(b), 10000, "P4-1 duplicate completion cannot settle a new unaccepted snapshot")

    StartOverlap()
    Accept()
    T:OnTradeClosed()
    Open(c, "DEPOSIT", 80)
    Accept()
    T:OnTradeComplete()
    eq(T._unresolvedAmbiguous.count, 2, "P4-1 a group of three leaves two events outstanding")
    pending = Open(b, "DEPOSIT", 90)
    T:OnTradeComplete()
    eq(T.active, pending)
    eq(T._unresolvedAmbiguous.count, 1)
    T:OnTradeClosed()
    T:OnTradeComplete()
    eq(T._unresolvedAmbiguous, nil)
    eq(T.closedSnapshot, nil)
    Open(b, "DEPOSIT", 100)
    T:OnTradeComplete()
    eq(L:GetBankBalance(b), 10000, "P4-1 the accepted cooldown outlasts ambiguity consumption")

    StartOverlap()
    Accept()
    T:OnTradeComplete()
    local nextAccepted = Open(c, "CASHOUT", 10000)
    Accept()
    T:OnTradeComplete()
    assert(nextAccepted.ambiguous and nextAccepted.closedAt)
    eq(T.active, nextAccepted)
    eq(L:GetBankBalance(c), 10000, "P4-1 an accepted window is ambiguous with an outstanding completion")
    T:OnTradeCancelled()
    assert(nextAccepted.confirmed and nextAccepted.bothAccepted and not nextAccepted.cancelled)
    eq(T._unresolvedAmbiguous, nil)
    eq(T:GetReservedCashoutCopper(c), 10000, "P4-2 cancel-before-close keeps the ambiguous reservation")
    partner = b
    T:FillTradeCopper(nextAccepted)
    eq(T:GetReservedCashoutCopper(c), 10000, "P4-5 a stale fill cannot release an ambiguous reservation")
    advance(9.9)
    eq(T:GetReservedCashoutCopper(c), 10000)
    advance(0.2)
    eq(T:GetReservedCashoutCopper(c), 0, "P4-2 ambiguous reservation expires without a close event")

    host("DICE", 3)
    local missed = Open(a, "CASHOUT", 10000)
    Accept()
    Open(b, "DEPOSIT", 70)
    eq(T._overlapQueue[1], missed, "P4-2 the new window queues the accepted trade after a missed close")
    assert(missed.closedAt)
    advance(10.1)
    T:OnTradeComplete()
    eq(#T._overlapQueue, 0)
    eq(T:GetReservedCashoutCopper(a), 0)
    eq(L:GetBankBalance(b), 10000)

    local prior, current = StartOverlap()
    T:OnTradeCancelled()
    eq(current._cancelCandidate, prior)
    eq(T:GetReservedCashoutCopper(a), 10000)
    Accept()
    eq(current._cancelCandidate, nil)
    eq(T:GetReservedCashoutCopper(a), 0, "P4-2 acceptance proves the previous window was cancelled")
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 10000)
    eq(L:GetBankBalance(b), 10070)

    prior, current = StartOverlap()
    T:OnTradeCancelled()
    T:OnTradeClosed()
    eq(T.closedSnapshot._cancelCandidate, prior)
    eq(T:GetReservedCashoutCopper(a), 10000)
    T:OnTradeComplete()
    eq(T.closedSnapshot, nil)
    eq(L:GetBankBalance(a), 0, "P4-2 completion after the unaccepted close settles the earlier trade")
    eq(L:GetBankBalance(b), 10000)

    StartOverlap()
    T:OnTradeCancelled()
    T:OnTradeClosed()
    T:OnTradeCancelled()
    eq(T.closedSnapshot, nil)
    eq(T:GetReservedCashoutCopper(a), 0)
    eq(L:GetBankBalance(a), 10000, "P4-2 two cancellations settle neither trade")

    prior = StartOverlap()
    T:OnTradeCancelled()
    T:OnTradeClosed()
    Open(c, "DEPOSIT", 80)
    eq(T._overlapQueue[1], prior)
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 0, "P4-2 a third window preserves the earlier candidate")
    eq(L:GetBankBalance(c), 10000)

    host("DICE", 3)
    local oldSetter, sets = SetTradeMoney, 0
    SetTradeMoney = function() sets = sets + 1 end
    local stale = Open(a, "CASHOUT", 10000)
    local manual = Open(b, "CASHOUT", 10000)
    eq(T:GetReservedCashoutCopper(a), 0)
    T:FillTradeCopper(stale)
    item = "Enchant"
    T:FillTradeCopper(manual)
    eq(sets, 0, "P4-5 manual fill rejects a stale snapshot or a trade with items")
    partner, item = c, nil
    T:FillTradeCopper(manual)
    eq(sets, 0)
    assert(manual.wrongPartner and not manual.confirmed)
    eq(manual.autoFillCopper, 0)
    eq(manual.expectedAmount, 0)
    eq(T:GetReservedCashoutCopper(b), 0, "P4-5 partner mismatch releases the reservation")
    assert(G:GetPlayerEntry(b).paidBet)
    manual.wrongPartner, manual.autoFillCopper, manual.expectedAmount, partner = nil, 10000, 10000, b
    T:FillTradeCopper(manual)
    eq(sets, 0, "P4-5 unconfirmed offers cannot fill or reserve copper")
    eq(T:GetReservedCashoutCopper(b), 0)

    FG:SaveSetting("autoFillTrade", true)
    manual = Open(a, "CASHOUT", 10000)
    partner = c
    advance(0.13)
    assert(manual.wrongPartner and not manual.confirmed)
    eq(T:GetReservedCashoutCopper(a), 0, "P4-5 delayed autofill also releases a mismatched reservation")
    for _, auto in ipairs({false, true}) do
        FG:SaveSetting("autoFillTrade", auto)
        manual = Open(a, "CASHOUT", 10000)
        partner = nil
        if auto then advance(0.13) else T:FillTradeCopper(manual) end
        eq(sets, 0, "a missing trade recipient prevents manual and delayed fill")
        eq(T:GetReservedCashoutCopper(a), 0, "an aborted fill releases the reservation")
    end
    eq(sets, 0)
    SetTradeMoney = oldSetter
end
print("PASS P4-1/P4-2/P4-5 delayed trade notifications, cancellation ordering and autofill guards")

do
    local function Open(name, role, amount, extra, tradedItem)
        partner, item = name, tradedItem
        gave, got = 0, amount
        if role == "HOST_CASHOUT" then gave, got = amount, extra or 0 end
        T:SetIntent(role, name, amount)
        T.frame:OnEvent("TRADE_SHOW")
        T.frame:OnEvent("TRADE_MONEY_CHANGED")
        return T.active
    end
    local function AcceptUpdate(mine, theirs) T.frame:OnEvent("TRADE_ACCEPT_UPDATE", mine, theirs) end
    local function Close() T.frame:OnEvent("TRADE_CLOSED") end
    local function Complete() T.frame:OnEvent("UI_INFO_MESSAGE", 0, "Trade complete.") end
    local function Cancel() T.frame:OnEvent("UI_INFO_MESSAGE", 0, "Trade cancelled.") end
    local function Finish(order)
        if order == "close" then Close(); Complete() else Complete(); Close() end
    end
    local function Prime()
        host("DICE", 3)
        Open(c, "DEPOSIT", 10)
        AcceptUpdate(1, 1)
        Close()
        Complete()
        eq(L:GetBankBalance(c), 10010)
        advance(4)
    end
    local warnings, oldError = 0, FG.PrintError
    FG.PrintError = function() warnings = warnings + 1 end

    for _, order in ipairs({ "close", "complete" }) do
        for _, case in ipairs({ { a, "HOST_CASHOUT", 10000, 0, true, false }, { b, "DEPOSIT", 500, 10500, 1, 0 } }) do
            local name, role, amount, expected, mine, theirs = case[1], case[2], case[3], case[4], case[5], case[6]
            local label = role .. " " .. order .. "-first"
            Prime()
            warnings = 0
            local snap = Open(name, role, amount)
            assert(snap.hadPriorAcceptedClose)
            AcceptUpdate(mine, theirs)
            assert(snap.localAccepted and not snap.bothAccepted, label .. " tracks local acceptance")
            gave, got = 0, 0
            T.frame:OnEvent("TRADE_MONEY_CHANGED")
            eq(snap.myCopper + snap.theirCopper, amount, label .. " teardown zeros keep accepted copper")
            if role == "HOST_CASHOUT" then
                if order == "close" then Close() end
                eq(T:GetReservedCashoutCopper(a), 10000, label .. " locally accepted cash-out stays reserved")
                if order == "close" then Complete() else Complete(); Close() end
            else
                Finish(order)
            end
            eq(L:GetBankBalance(name), expected, label .. " local acceptance books the unique completion")
            eq(warnings, 0, label .. " books without a dispute warning")
            eq(T:GetReservedCashoutCopper(a), 0)
            Complete()
            eq(L:GetBankBalance(name), expected, label .. " duplicate completion is ignored")
            local later = Open(b, "DEPOSIT", 70)
            assert(later.hadPriorAcceptedClose, label .. " the local-accepted completion renews the 10s guard")
            Finish(order)
            eq(L:GetBankBalance(b), name == b and expected or 10000, label .. " a later unaccepted offer is not booked")
            eq(warnings, 1, label .. " the later disputed offer warns once")

            -- Revoked or cancelled local acceptance cannot book; warn once without detaching.
            for _, undo in ipairs({ "revoke", "cancel" }) do
                Prime()
                warnings = 0
                snap = Open(name, role, amount)
                AcceptUpdate(mine, theirs)
                if undo == "revoke" then AcceptUpdate(0, 0) else Cancel() end
                assert(not snap.localAccepted, label .. " " .. undo .. " clears local acceptance")
                if order == "complete" then
                    Complete()
                    if undo == "revoke" then eq(T.active, snap, label .. " dispute keeps the open offer attached") end
                    Close()
                    Complete()
                else
                    Close()
                    Complete()
                    Complete()
                end
                eq(L:GetBankBalance(name), 10000, label .. " " .. undo .. " books nothing")
                eq(warnings, undo == "revoke" and 1 or 0, label .. " " .. undo .. " warning count")
                eq(T:GetReservedCashoutCopper(a), 0)
            end
        end
    end

    -- Acceptance alone books nothing; the closed reservation expires with the snapshot.
    Prime()
    Open(a, "HOST_CASHOUT", 10000)
    AcceptUpdate(true, false)
    Close()
    eq(T:GetReservedCashoutCopper(a), 10000)
    advance(10.1)
    eq(T:GetReservedCashoutCopper(a), 0, "delayed close releases the local-accepted reservation")
    Complete()
    eq(L:GetBankBalance(a), 10000, "local acceptance without a timely completion books nothing")

    -- Item and two-way transfers are not booked from local acceptance.
    for _, variant in ipairs({ "item", "two-way" }) do
        Prime()
        Open(a, "HOST_CASHOUT", 10000, variant == "two-way" and 5 or 0, variant == "item" and "Enchant" or nil)
        AcceptUpdate(1, 0)
        Close()
        Complete()
        eq(L:GetBankBalance(a), 10000, variant .. " transfer is not booked")
    end

    -- A queued fully accepted trade plus a local-accepted window is genuinely ambiguous.
    host("DICE", 3)
    warnings = 0
    local prior = Open(a, "HOST_CASHOUT", 10000)
    AcceptUpdate(1, 1)
    local current = Open(b, "DEPOSIT", 500)
    eq(T._overlapQueue[1], prior)
    AcceptUpdate(1, 0)
    Complete()
    assert(prior.ambiguous and current.ambiguous)
    Close()
    Complete()
    eq(L:GetBankBalance(a), 10000, "ambiguous overlap books neither cash-out")
    eq(L:GetBankBalance(b), 10000, "ambiguous overlap books neither deposit")
    eq(warnings, 2, "each ambiguous transfer warns once")
    eq(T:GetReservedCashoutCopper(a), 10000, "ambiguous cash-out stays reserved")
    advance(10.1)
    eq(T:GetReservedCashoutCopper(a), 0)
    FG.PrintError = oldError
end
print("PASS local acceptance books missed (1,1) completions in both orders and directions, guards revocation, overlap and duplicates")

do
    host("RACE", 3)
    local rail = G:GetPlayerEntry(c)
    rail.role, rail.backTarget = "RAIL", a
    G:HandlePlayerLeave(a)
    assert(rail.backTarget ~= a and rail.backTarget ~= "")
    eq(rail.nextVote, "")
    eq(rail.voteRev, nil)
    eq(G._autoContinuePending, false)
    G:HandleNextRoundVote(c, "CONT")
    G:StartGame()
    local livePick = rail.backTarget
    local queuedPick = livePick == me and b or me
    G:HandleRailMessage(c, "TARGET|" .. FG:EscapeField(queuedPick))
    eq(rail.nextBackTarget, queuedPick)
    rail.net = 100
    G:FinalizeRound("Test payout")
    eq(rail.backTarget, livePick, "PAYOUT still describes the bet that just settled")
    eq(rail.nextBackTarget, queuedPick)
    G:ReturnToLobby()
    eq(G:GetPlayerEntry(c).backTarget, queuedPick)
    eq(G:GetPlayerEntry(c).nextBackTarget, "")

    host("RACE", 2)
    party = { b, c }
    local dep = G:GetPlayerEntry(a)
    assert(dep.nextVote == "CONT")
    eq(#G:GetReadyPlayers(), 2, "departed players are ineligible even before roster cleanup")
    FG:FireCallback("GROUP_CHANGED")
    local body = "VOTE|" .. G.state.sessionId .. "|" .. (G.state.termsRev or 0) .. "|CONT"
    C:OnAddonMessage("S|" .. body, "PARTY", a)
    C:DispatchBody(a, body, "PARTY")
    G:HandleNextRoundVote(a, "CONT")
    eq(dep.nextVote, "")
    local mountId = dep.mountId
    G:HandleSetMount(a, "6|New name")
    eq(dep.mountId, mountId)
    G:HandleRailMessage(a, "TARGET|" .. FG:EscapeField(b))
    eq(dep.role, "SEAT")
    G:HandlePlayerJoin("Departed-Home", "")
    eq(G:GetPlayerEntry("Departed-Home"), nil)
    G:StartGame()
    eq(L:GetBankBalance(a), 10000, "late votes cannot cause a Bank debit")
end
print("PASS rail reconfirmation, queued pick promotion and group departure guards")

do
    clean()
    local sid, tid = 4294967411, 4294967413
    local settled = { host = a, tableId = tid, sessionId = sid, game = "DICE",
        players = { { name = me, net = 100 }, { name = a, net = -100 } } }
    L:RecordSettledSession(settled)
    assert(L:HasRecordedSession(sid, a, tid) and L:HasRecordedSession(sid))
    assert(not L:HasRecordedSession(sid, b, tid))
    assert(not L:HasRecordedSession(sid, a, tid + 1))
    settled.host, settled.players[2].name = b, b
    L:RecordSettledSession(settled)
    L:RecordSettledSession(settled)
    eq(#L:GetDB().history, 2)
    L:MarkSessionRecorded(sid + 1)
    assert(L:HasRecordedSession(sid + 1))

    host("DICE", 1)
    G:StartGame()
    local db = FG:GetCharDB()
    eq(db.activeSession.host, me)
    db.activeSession.game = "BLACKJACK"
    G.state = G:CreateEmptyState()
    G:RestoreHostSessionIfNeeded()
    eq(L:GetBankBalance(a), 10000)
    eq(db.activeSession, nil)
    eq(G.state.phase, "IDLE")
    G.state.host, G.state.phase, G.state.game, G.state.tableId = a, "LOBBY", "SLOTS", tid
    local retired = G:SerializeState()
    G.state = G:CreateEmptyState()
    G:OnReceiveState(a, retired)
    eq(G.state.phase, "IDLE")
    G.state = G:DeserializeState(retired)
    C:DispatchBody(a, "HOST_END|" .. tid, "PARTY")
    eq(G.state.phase, "IDLE", "a matching close must still clear a previously active retired table")

    host("RACE", 1)
    G:StartGame()
    local originalId = G.state.sessionId
    G:CloseTable()
    assert(G.closingCashoutMode and G.state.sessionId > originalId)
    eq(G.state.race, nil)
    eq(G.state.battle, nil)
    eq(G.state.tug, nil)
    eq(G.state.deathrollLast, nil)
    G:CancelClosingMode()
    lock()
    G:StartGame()
    eq(G.state.phase, "PLAYING")
    assert(G.state.sessionId > originalId)
end
print("PASS composite settlement deduplication, retired recovery and fresh session after a refunded close")

do
    host("DICE", 3)
    local st = G.state
    local function EnqueueSnapshot(phase, revision)
        st.phase, st.rev = phase, revision
        local packets = C:BuildPackets("STATE", G:SerializeState(), "RAID")
        C:EnqueuePackets(packets, "STATE")
        return packets[1].snapshot
    end
    local function IsQueued(snapshot)
        for _, p in ipairs(C._sendQueue) do
            if p.snapshot == snapshot then return true end
        end
        return false
    end
    C._sendQueue, C._draining = {}, true
    local started = EnqueueSnapshot("PAYOUT", 1)
    started.started = true
    local required = EnqueueSnapshot("PAYOUT", 2)
    required.required = true
    local superseded = EnqueueSnapshot("PAYOUT", 3)
    local newest = EnqueueSnapshot("PAYOUT", 4)
    eq(newest.phase, "PAYOUT")
    eq(tonumber(newest.sessionId), st.sessionId)
    assert(not IsQueued(superseded) and IsQueued(started) and IsQueued(required) and IsQueued(newest))
    st.sessionId = st.sessionId + 1
    local anotherRound = EnqueueSnapshot("PAYOUT", 5)
    EnqueueSnapshot("LOBBY", 6)
    assert(IsQueued(newest) and IsQueued(anotherRound))
end
print("PASS payout sync coalesces same-round votes and preserves required round snapshots")

do
    host("POKER", 1)
    G:StartGame()
    local st = G.state
    local first = G:GetCurrentTurnPlayer().name
    local sid, initialTurn = st.sessionId, st.turnSeq
    assert(initialTurn > 0)
    eq(G:DeserializeState(G:SerializeState()).turnSeq, initialTurn)
    local legacy = "ACT|" .. sid .. "|CHECK"
    C:DispatchBody(first, legacy, "PARTY")
    eq(st.turnSeq, initialTurn, "legacy live Hold'em ACT lacks a turn")
    local firstAction = "ACT|" .. sid .. "|" .. initialTurn .. "|CHECK"
    C:DispatchBody(first, firstAction, "PARTY")
    assert(st.turnSeq > initialTurn)
    local nextPlayer = G:GetCurrentTurnPlayer().name
    G:HandlePlayerAction(nextPlayer, "CHECK")
    eq(st.poker.street, "FLOP")
    eq(G:GetCurrentTurnPlayer().name, first)
    local flopTurn = st.turnSeq
    C:DispatchBody(first, firstAction, "PARTY")
    C:DispatchBody(first, "ACT|" .. (sid - 1) .. "|" .. flopTurn .. "|CHECK", "PARTY")
    eq(st.turnSeq, flopTurn, "stale ACTs cannot advance a new street")

    ui.activeMainView = "TABLE"
    if not G:IsMyTurn() then
        G:HandlePlayerAction(first, "CHECK")
        assert(G:IsMyTurn())
    end
    local sends, send = 0, G.SendAction
    G.SendAction = function() sends = sends + 1 end
    ui:SendPokerAction("CHECK", st.sessionId, st.turnSeq, "CLICK")
    ui:SendPokerAction("FOLD", st.sessionId, st.turnSeq, "CLICK")
    ui:SendPokerAction("FOLD", st.sessionId, st.turnSeq - 1, "CLICK")
    eq(sends, 1, "the UI sends at most one action from rapid clicks for the current turn")
    G.SendAction = send
end
print("PASS Hold'em wire turn identity, cross-street replay rejection and button debounce")

do
    host("DICE", 2)
    FG:SaveSetting("hideOnCombat", true)
    FG._inCombatState, FG._combatantName = true, me
    G:UpdateCombatPauseState()
    G:ForceResumeCombat()
    assert(G._combatOverride and not G.state.paused)
    G:OnReceiveMemberCombat(a, "1")
    eq(G.state.pausedBy, a)
    FG._inCombatState, FG._combatantName = false, nil
    G:UpdateCombatPauseState()
    eq(G._combatOverride, false)
    eq(G.state.pausedBy, a, "remote combat survives the local combat ending")
    G:OnReceiveMemberCombat(a, "0")
    eq(G.state.paused, false)
end
print("PASS local force-resume cannot suppress a new remote combat report")

do
    host("DEATHROLL", 3)
    G.state.deathrollMode, G.state.pvpRakePct = "SUDDEN", 10
    local backer = G:GetPlayerEntry(c)
    backer.role, backer.backTarget = "RAIL", a
    local tote = G:GetSeatToteOdds(me)
    eq(tote.pay, 1200, "minimum survivor share after house rake")
    eq(tote.maxPay, 1800, "largest share when the eliminated seat has a backer")
    UnitClass = function() return "Mage", "MAGE" end
    eq(L:BuildMyGuildProfile().class, "MAGE")
    UnitClass = function() return "Warrior", "WARRIOR" end
    eq(G:SanitizeMountName(("é馬🐎a"):rep(5) .. "尾", 1), ("é馬🐎a"):rep(5))
    eq(G:SanitizeMountName(("🐎"):rep(21), 1), ("🐎"):rep(20))

    clean()
    FG.simMode = true
    gold = 3
    FG:SetSimSize(4)
    assert(G:ClaimHost("DICE", 1000))
    eq(G:GetMyPlayerEntry().bankCopper, 500000000)
    FG:SetSimSize(10)
    advance(1.5)
    for _, p in ipairs(G.state.players) do
        if FG:IsSimBot(p.name) and p.bankCopper >= 1000 then
            assert(p.nextVote ~= "", p.name .. " has not voted after the resize")
        end
    end
    G:HandleNextRoundVote(me, "CONT")
    G:StartGame()
    eq(G.state.phase, "PLAYING")
    eq(G:GetMyPlayerEntry().bankCopper, 500000000)
    G:OnSystemChatRoll("You roll 1000 (1-1000)")
    eq(G:GetMyPlayerEntry().roll, nil)
    G:FinalizeRound("Test sim payout")
    eq(G:GetMyPlayerEntry().bankCopper, 500000000)
end
print("PASS Sudden Deathroll shares, guild class, UTF-8 names, simulator resize and virtual bankroll")

local function panel(parent)
    local w = widget()
    w.shown = true
    w.scripts = {}
    w.GetWidth = function() return 140 end
    w.GetScale = function() return 1 end
    w.GetFrameLevel = function() return 1 end
    w.GetCenter = function() return 400, 300 end
    w.Show = function(self)
        local changed = not self.shown
        self.shown = true
        if changed and self.scripts.OnShow then self.scripts.OnShow(self) end
    end
    w.Hide = function(self)
        local changed = self.shown
        self.shown = false
        if changed and self.scripts.OnHide then self.scripts.OnHide(self) end
    end
    w.SetShown = function(self, shown) if shown then self:Show() else self:Hide() end end
    w.IsShown = function(self) return self.shown end
    w.IsVisible = function(self) return self.shown and (not parent or parent:IsVisible()) end
    w.SetScript = function(self, event, fn) self.scripts[event] = fn end
    w.HookScript = w.SetScript
    w.CreateTexture = function(self) return panel(self) end
    w.CreateFontString = w.CreateTexture
    w.SetPoint = function(self, ...) self.point = {...} end
    return w
end

local function AddPanels(parent, keys)
    for _, key in ipairs(keys) do parent[key] = panel() end
end

do
    host("RACE", 1)
    local view = setmetatable({ activeMainView = "TABLE" }, { __index = ui })
    local normalCreateFrame, windowShell = CreateFrame, FG.Theme.WindowShell
    local special, frames = UISpecialFrames, {}
    UISpecialFrames = {}
    CreateFrame = function(_, name, parent)
        local f = panel(name == "GambleMateTableEscape" and parent or nil)
        if name then frames[name] = f end
        return f
    end
    FG.Theme.WindowShell = noop
    for _, key in ipairs({"BuildHeader", "BuildSoloEmptyState", "BuildSetupPanel", "BuildIdleGroupRoster",
        "BuildContextStrip", "BuildStageCard", "BuildActionBar", "BuildSessionRoster", "BuildTugMeter",
        "BuildBankView", "BuildCelebrationOverlay", "BuildSimPlayerBar"}) do
        view[key] = noop
    end
    view:BuildFrame()
    CreateFrame, FG.Theme.WindowShell = normalCreateFrame, windowShell
    eq(#UISpecialFrames, 1)
    local escape = frames[UISpecialFrames[1]]
    UISpecialFrames = special
    view.frame:Show()
    view.buyInPopover = panel()
    escape:Hide()
    assert(view.frame:IsShown() and escape:IsShown() and not view.buyInPopover:IsShown())
    escape:Hide()
    assert(not view.frame:IsShown() and not escape:IsShown())

    local stats = setmetatable({ frame = panel(), Refresh = noop }, { __index = FG.UI_Stats })
    local mainObject, statsObject = FG.UI_Main, FG.UI_Stats
    FG.UI_Main, FG.UI_Stats = view, stats
    FG:SaveSetting("hideOnCombat", true)
    view.frame:Show()
    view:HandleCombatVisibility(true, me)
    assert(view._combatHidMain and view._combatHidStats)
    view:Hide()
    stats:Hide()
    view:HandleCombatVisibility(false)
    assert(not view.frame:IsShown() and not stats.frame:IsShown())
    FG.UI_Main, FG.UI_Stats = mainObject, statsObject

    AddPanels(view, {"modePill", "simBtn", "tabTable", "tabBank", "tabLedger", "soloPanel", "setupPanel",
        "idleRosterCard", "contextStrip", "stageCard", "actionBar", "rosterCard", "bankView", "epicOverlay",
        "buyInPopover", "pokerRaisePopover", "railPickPopover", "raceWinFrame", "battleImpact"})
    view.RefreshContextStrip, view.RefreshBankView = noop, noop
    local callbacks = 0
    view._racePendingStart = true
    G:SchedulePausableAfter("race_open", 0.5, function() callbacks = callbacks + 1 end)
    for _, key in ipairs({"diceAnimTicker", "battleAnimTicker", "_battleFxTicker", "raceAnimTicker",
        "raceSparkleTicker", "slotAnimTicker", "epicAnimTicker"}) do
        view[key] = timer(0.5, function() callbacks = callbacks + 1 end, 1)
    end
    view.frame:Show()
    view.activeMainView = "BANK"
    view:Refresh()
    advance(0.75)
    eq(callbacks, 0, "Bank view stops visual animations and their deferred starts")
    assert(not view._racePendingStart)
    assert(not view.epicOverlay:IsShown() and not view.buyInPopover:IsShown()
        and not view.pokerRaisePopover:IsShown() and not view.railPickPopover:IsShown())

    view.simPlayerBar = panel()
    AddPanels(view.simPlayerBar, {"dealBtn", "lobbyBtn", "stakeBtn"})
    FG.simMode, FG.simAsPlayer = true, true
    G.state.phase = "PLAYING"
    view:Refresh()
    eq(view.simPlayerBar.lobbyBtn.enabled, false)
    G.state.phase = "PAYOUT"
    view:Refresh()
    eq(view.simPlayerBar.lobbyBtn.enabled, true)
    FG.simMode, FG.simAsPlayer = false, false

    local visible = true
    local battleLoads, raceLoads = 0, 0
    view.stageBattle = { IsVisible = function() return visible end }
    view.stageRace = view.stageBattle
    view.RenderBattleFrame, view.LayoutRaceTrack = noop, noop
    view.LoadBattleModels = function() battleLoads = battleLoads + 1; return battleLoads > 1 end
    view.LoadRaceModels = function() raceLoads = raceLoads + 1; return raceLoads > 1 end
    G.state.phase = "PAYOUT"
    view:RefreshStageBattle(G.state)
    eq(battleLoads, 0)
    view.activeMainView = "TABLE"
    visible = false
    view:RefreshStageRace(G.state)
    eq(raceLoads, 0)
    visible = true
    view:RefreshStageBattle(G.state)
    view:RefreshStageRace(G.state)
    eq(view._loadedBattleSession, nil)
    eq(view._loadedRaceSession, nil)
    view:RefreshStageBattle(G.state)
    view:RefreshStageRace(G.state)
    eq(view._loadedBattleSession, G.state.sessionId)
    eq(view._loadedRaceSession, G.state.sessionId)
end
print("PASS Escape popover priority, manual combat dismiss, hidden animations and model retries")

do
    host("TUG", 1)
    G.state.phase, G.state.tug = "PLAYING", { phase = "PULLING" }
    local view = setmetatable({ activeMainView = "TABLE", stageTug = panel(), Refresh = noop }, { __index = ui })
    local cap, locked, keyboardCalls, propagationCalls = panel(), false, 0, 0
    view.tugKeyFrame = cap
    InCombatLockdown = function() return locked end
    cap.EnableKeyboard = function(self, enable)
        keyboardCalls = keyboardCalls + 1
        assert(not locked, "keyboard change blocked")
        self.enabled = enable
    end
    cap.SetPropagateKeyboardInput = function(self, enable)
        propagationCalls = propagationCalls + 1
        assert(not locked, "propagation blocked")
        self.propagate = enable
    end
    assert(view:IsTugKeyboardEligible())
    view:SetTugKeyboardActive(true)
    assert(cap.enabled and cap.propagate)
    locked = true
    view:HandleCombatVisibility(true, me)
    view:SetTugKeyboardActive(true)
    view:SetTugKeyboardActive(false)
    eq(keyboardCalls, 1, "lockdown must not invoke even a protected EnableKeyboard call")
    eq(propagationCalls, 1)
    assert(not view:IsTugKeyboardEligible() and not cap:IsShown() and view._tugKeyboardResetPending)
    locked = false
    view:HandleCombatVisibility(false)
    assert(not cap.enabled and cap.propagate and not view._tugKeyboardResetPending)
    eq(keyboardCalls, 2)
    eq(propagationCalls, 2)
    InCombatLockdown = nil
    view.RefreshStageTug = function() error("hidden Tug stage refreshed") end
    view.activeMainView = "BANK"
    view:OnTugTick(G.state.tug)
end
print("PASS Tug keyboard releases across combat lockdown and hidden stages skip tick refresh")

do
    host("POKER", 1)
    local view = setmetatable({}, { __index = ui })
    view.RenderPlayingCard = function(_, card, value) card.value = value end
    AddPanels(view, {"pokerOverflowStub", "pokerPotStat", "pokerToCallTxt", "pokerStreetStat", "pokerRaisesTxt"})
    view.pokerOppSeats, view.pokerBoardCards = {}, {{}, {}, {}, {}, {}}
    for i = 1, 4 do
        local seat = panel()
        AddPanels(seat, { "nameTxt", "betTxt", "statusChip", "_border", "_glow" })
        seat.cards = {{}, {}}
        view.pokerOppSeats[i] = seat
    end
    local hero = panel()
    AddPanels(hero, {"eyebrow", "rankTxt", "subTxt", "_border", "_glow", "winChip"})
    hero.cards = {{}, {}}
    view.pokerHeroPlate = hero

    local st, opponent = G.state, G:GetPlayerEntry(a)
    st.phase, st.poker = "PAYOUT", { street = "SHOWDOWN", board = {"2s", "3s", "4s", "5s", "6s"} }
    opponent.cards, opponent.status, opponent.net = {"As", "Ks"}, "DONE", 100
    view:RefreshStageHoldem(st)
    eq(view.pokerOppSeats[1].cards[1].value, "??")
    eq(view.pokerOppSeats[1].statusChip.text, "WINNER")
    opponent.status, opponent.resultText = "NEXT", "Place bet"
    view:RefreshStageHoldem(st)
    eq(view.pokerOppSeats[1].statusChip.text, "Place bet")
    opponent.status = "DONE"
    G:GetMyPlayerEntry().role, G:GetMyPlayerEntry().backTarget = "RAIL", a
    view:RefreshStageHoldem(st)
    eq(hero.cards[1].value, "??")
    opponent.revealHand = true
    local wire = G:DeserializeState(G:SerializeState())
    assert(wire.players[2].revealHand)
    view:RefreshStageHoldem(wire)
    eq(hero.cards[1].value, "As")

    host("DICE", 1)
    G:StartGame()
    local sounds, prompts = 0, 0
    local oldPrint, oldPlaySound = FG.Print, PlaySound
    FG.Print = function() prompts = prompts + 1 end
    PlaySound = function() sounds = sounds + 1 end
    AddPanels(view, {"diceTitle", "diceRangeChip", "diceModeChip", "dicePotStat", "diceYourTurnBanner",
        "diceRollBox", "diceRollNumTxt", "diceRollWhoTxt", "diceStripLbl", "stageDice"})
    AddPanels(view.diceYourTurnBanner, {"text", "_glow"})
    AddPanels(view.diceRollBox, {"_border", "_glow"})
    view.diceInfoChips = {panel(), panel(), panel(), panel(), panel()}
    G.state.paused = true
    view:RefreshStageDice(G.state)
    assert(not view.diceYourTurnBanner:IsShown())
    eq(prompts, 0)
    eq(sounds, 0)
    G.state.paused = false
    FG:SaveSetting("sounds", false)
    view:RefreshStageDice(G.state)
    assert(view.diceYourTurnBanner:IsShown())
    eq(prompts, 1)
    eq(sounds, 0, "the roll chime follows the sound setting")
    FG.Print, PlaySound = oldPrint, oldPlaySound
end
print("PASS live Hold'em card privacy and combat-paused, sound-aware roll prompts")

do
    clean()
    local summary = setmetatable({ summaryRows = {} }, { __index = FG.UI_Stats })
    AddPanels(summary, {"kpiNet", "kpiWon", "kpiLost", "kpiBest", "summaryDangerDiv"})
    summary.kpiNet.SetData = function(self, value) self.value = value end
    summary.Refresh = summary.RefreshSummaryTab
    local board, getBoard = {{ name = a, totalWonCopper = 1234 }}, L.GetSortedGuildLeaderboard
    L.GetSortedGuildLeaderboard = function() return board end
    summary:InspectGuildMember(board[1])
    eq(summary.kpiNet.value, FG:FormatMoneyUI(1234, true, 12))
    board[1] = { name = a, totalWonCopper = 5678 }
    summary:Refresh()
    eq(summary.kpiNet.value, FG:FormatMoneyUI(5678, true, 12))
    board = {}
    summary:Refresh()
    eq(summary.inspectedMemberName, nil)
    assert(summary.summaryDangerDiv:IsShown())
    summary:InspectGuildMember({ name = me })
    eq(summary.inspectedMemberName, nil)
    L.GetSortedGuildLeaderboard = getBoard

    UIParent.GetWidth, UIParent.GetHeight = function() return 1600 end, function() return 690 end
    local tableFrame = panel()
    tableFrame.SetScale = function(self, scale) self.scale = scale end
    FG.Theme:FitTableDocks(tableFrame, false, false, true)
    assert(tableFrame.scale * 680 <= 674)

    local create, fill, border, glow = CreateFrame, FG.Theme.Fill, FG.Theme.Border, FG.Theme.Glow
    CreateFrame = function()
        local f = panel()
        f.SetMaxLetters = function(self, length) self.letterLimit = length end
        return f
    end
    FG.Theme.Fill, FG.Theme.Border, FG.Theme.Glow = function() return panel() end, function() return panel() end, function() return panel() end
    local escaped = false
    local input = FG.Theme:Input(panel(), 180, 28, { maxLetters = 20, onEscape = function() escaped = true end })
    local editBox = input:GetEditBox()
    eq(editBox.letterLimit, 20)
    editBox.scripts.OnEscapePressed(editBox)
    assert(escaped)
    CreateFrame, FG.Theme.Fill, FG.Theme.Border, FG.Theme.Glow = create, fill, border, glow
    assert(src:match("maxLetters%s*=%s*20") and src:find("self.raceNameInput:GetEditBox()", 1, true))

    local savedCreate, minimap, mask, statusDot = CreateFrame, Minimap, FG.Theme.HAS.mask, FG.Theme.StatusDot
    local width = 140
    Minimap = panel()
    Minimap.GetWidth = function() return width end
    CreateFrame = function() return panel() end
    FG.Theme.HAS.mask, FG.Theme.StatusDot = false, noop
    FG:SaveSetting("minimapAngle", 0)
    FG.UI_Minimap:Init()
    local button = FG.UI_Minimap.button
    eq(button.point[4], 80)
    width = 220
    Minimap.scripts.OnSizeChanged()
    eq(button.point[4], 120)
    width = 250
    button.scripts.OnEvent(button, "PLAYER_LOGIN")
    eq(button.point[4], 135)
    CreateFrame, Minimap, FG.Theme.HAS.mask, FG.Theme.StatusDot = savedCreate, minimap, mask, statusDot
end
print("PASS fresh guild inspection, Simulator dock fit and Minimap resize/login positioning")

do
    host("TUG", 1)
    local view = setmetatable({ betBoard = panel() }, { __index = ui })
    local board = view.betBoard
    board.seatCards, board.battleSides, board.diceTiles = {}, {}, {}
    AddPanels(board, {"roleBtn", "subChip", "title"})
    for i = 1, 9 do
        local card = panel()
        AddPanels(card, {"_stripe", "_border", "_bg", "_glow", "badge", "nameTxt", "statusTxt", "backersTxt"})
        board.seatCards[i] = card
    end
    for i = 1, 12 do board.diceTiles[i] = panel() end
    for i = 1, 2 do
        local side = panel()
        AddPanels(side, {"hdrTxt", "oddsTxt", "pickChip", "_border", "_glow", "listTxt"})
        side._sideCol = {1, 1, 1}
        board.battleSides[i] = side
    end
    local st, player = G.state, G:GetMyPlayerEntry()
    st.pvpRakePct = 10
    view:RefreshBetBoard(st)
    local side = board.battleSides[player.side]
    assert(side.oddsTxt.text:find("1.8x", 1, true))
    st.phase, st.tug = "PAYOUT", {winnerSide = player.side}
    player.status, player.net = "NEXT", 100
    view:RefreshBetBoard(st)
    eq(side.pickChip.text, "WINNERS")
    player.status, player.net = "DONE", 0
    view:RefreshBetBoard(st)
    eq(side.pickChip.text, "WINNERS")
    player.net = 100
    view:RefreshBetBoard(st)
    eq(side.pickChip.text, "YOU WON!")

    host("RACE", 1)
    st, player = G.state, G:GetMyPlayerEntry()
    player.nextVote = "SKIP"
    view:RefreshBetBoard(st)
    assert(board.title.text:find("Click Lock Bet", 1, true))
    player.role, player.backTarget = "RAIL", a
    view:RefreshBetBoard(st)
    assert(board.title.text:find("Click any horse", 1, true))
    st.phase = "PAYOUT"
    view:RefreshBetBoard(st)
    assert(not board.title.text:find("jump back in", 1, true))
end
print("PASS rake-aware Tug payout UI, sat-out winner badges and Derby rejoin instructions")

do
    host("RACE", 3)
    local skip, cash, deciding = G:GetPlayerEntry(b), G:GetPlayerEntry(c), G:GetMyPlayerEntry()
    skip.role, skip.backTarget, skip.nextVote = "RAIL", a, "SKIP"
    cash.role, cash.backTarget, cash.nextVote = "RAIL", a, "CASH"
    deciding.role, deciding.backTarget, deciding.nextVote, deciding.voteRev = "RAIL", a, "", nil
    local fallback = "Standing-RailRealm"
    party[#party + 1] = fallback
    assert(G:DepositToBank(fallback, 10000))
    G:HandlePlayerLeave(a)
    local function Vote(name, fields)
        C:DispatchBody(name, "VOTE|" .. G.state.sessionId .. "|" .. (G.state.termsRev or 0) .. "|" .. fields, "PARTY")
    end
    eq(skip.nextVote, "SKIP")
    eq(cash.nextVote, "CASH")
    eq(skip.wagerRev, 1)
    eq(cash.wagerRev, 1)
    eq(deciding.wagerRev, 1)
    eq(G.state.playerWagerRev[a], 1, "the lobby retains the departed seat revision")
    Vote(me, "CONT|RAIL|" .. FG:EscapeField(a) .. "|T2|1")
    Vote(me, "CONT|SEAT||T2|1")
    Vote(me, "CONT|RAIL|" .. FG:EscapeField(fallback) .. "|T2")
    Vote(me, "CONT")
    eq(deciding.nextVote, "", "stale role, target or unbound vote must not fund the reassigned ticket")
    Vote(me, "CONT|RAIL|" .. FG:EscapeField(fallback) .. "|T2|1")
    eq(deciding.nextVote, "CONT")
    eq(deciding.wagerRev, 1, "an accepted vote preserves the wager revision")
    G:HandleRailMessage(b, "TARGET|" .. FG:EscapeField(fallback))
    eq(skip.wagerRev, 1, "choosing an existing target preserves the revision")
    Vote(b, "CONT")
    eq(skip.nextVote, "", "a legacy vote remains stale after an explicit pick")

    local function Target(name, target)
        G:HandleRailMessage(name, "TARGET|" .. FG:EscapeField(target))
    end
    G:HandlePlayerJoin(a, "1||T2", true)
    local rejoined = G:GetPlayerEntry(a)
    eq(rejoined.wagerRev, 1)
    Vote(a, "CONT")
    Vote(a, "CONT|SEAT||T2|0")
    eq(rejoined.nextVote, "", "leave and rejoin invalidates even a vote with the same role")
    Vote(a, "CONT|SEAT||T2|1")
    eq(rejoined.nextVote, "CONT")

    local firstPick = "CONT|RAIL|" .. FG:EscapeField(fallback) .. "|T2|1"
    Target(me, a)
    Target(me, fallback)
    eq(deciding.wagerRev, 3)
    Vote(me, firstPick)
    eq(deciding.nextVote, "", "A-to-B-to-A cannot revive the original locked ticket")
    G:HandleRailMessage(me, "TO_SEAT")
    eq(deciding.wagerRev, 4)
    G:HandleRailMessage(me, "TO_RAIL")
    eq(deciding.wagerRev, 5, "a role change and its normalized target advance a single revision")
    Target(me, fallback)
    eq(deciding.backTarget, fallback)
    Vote(me, "CONT|RAIL|" .. FG:EscapeField(fallback) .. "|T2|" .. deciding.wagerRev)
    eq(deciding.nextVote, "CONT")

    local rev = G.state.rev
    Target(a, a)
    eq(rejoined.role, "SEAT")
    eq(rejoined.wagerRev, 1)
    eq(G.state.rev, rev, "self-targeting does not mutate or broadcast the wager")
    G:HandleRailMessage(a, "TO_RAIL")
    eq(#G:GetSeatPlayers(false), 1)
    Target(fallback, fallback)
    eq(#G:GetSeatPlayers(false), 1, "the last seat cannot disappear by targeting itself")

    local sentType, payload, saveSend = nil, nil, C.Send
    C.Send = function(_, kind, body) sentType, payload = kind, body end
    G.state.host = fallback
    local prefix = G.state.sessionId .. "|" .. (G.state.termsRev or 0) .. "|"
    G:SendNextRoundVote("CONT")
    eq(payload, prefix .. "CONT|RAIL|" .. FG:EscapeField(fallback) .. "|T2|" .. deciding.wagerRev)
    G:RequestJoin()
    eq(sentType, "JOIN")
    eq(FG:Split(payload, "|")[3], "T2")
    local msg = FG:Split(G:SerializeState(), "|")
    local h = FG:Split(msg[1], ":")
    eq(h[33], "2")
    local released = G:DeserializeState(table.concat(h, ":", 1, 31) .. "|" .. msg[2])
    eq(released.protoVer, 1)
    eq(released.playerWagerRev[me], deciding.wagerRev)
    eq(released.playerWagerRev[a], rejoined.wagerRev)
    G.state = released
    G:SendNextRoundVote("CONT")
    eq(payload, prefix .. "CONT")
    G:RequestJoin()
    eq(#FG:Split(payload, "|"), 2)
    C.Send = saveSend

    host("RACE", 2)
    G:HandleRailMessage(a, "TO_RAIL")
    assert(G:GetPlayerEntry(a).wagerRev > 0)
    local lobbyId = G.state.sessionId
    G:ReturnToLobby()
    assert(G.state.sessionId ~= lobbyId)
    eq(G:GetPlayerEntry(a).wagerRev, 0, "a fresh lobby starts with fresh wager revisions")

    FG.simMode = true
    local bot = G:AddPlayerInternal(FG.SIM_BOTS[1].fullName)
    bot.nextVote = "CONT"
    local botRev = bot.wagerRev
    assert(G:FreeSimBotSeatForHuman())
    eq(bot.role, "RAIL")
    eq(bot.wagerRev, botRev + 1)
    eq(bot.nextVote, "")
end
print("PASS lobby wager revisions, rail-role changes, rejoin replay rejection and legacy hosts")

do
    local function Vote(name, fields)
        local st = G.state
        C:DispatchBody(name, "VOTE|" .. st.sessionId .. "|" .. (st.termsRev or 0) .. "|" .. fields, "PARTY")
    end
    for _, withdrawal in ipairs({ "CASH", "SKIP", "" }) do
        host("RACE", 2)
        local st, p = G.state, G:GetPlayerEntry(a)
        local cont = "CONT|SEAT||T2|0"
        Vote(a, cont)
        Vote(a, withdrawal)
        eq(p.wagerRev, 1)
        eq(st.playerWagerRev[a], 1)
        local request = G.cashoutRequests[a]
        eq(request ~= nil, withdrawal == "CASH")
        Vote(a, withdrawal)
        eq(p.wagerRev, 1, "P4-3 repeated withdrawals preserve the same revision")
        local rev = st.rev
        Vote(a, cont)
        eq(st.rev, rev)
        eq(p.nextVote, withdrawal, "P4-3 a replayed Continue cannot reverse a withdrawal")
        eq(G.cashoutRequests[a], request)
        eq(L:GetBankBalance(a), 10000)
        Vote(a, "CONT|SEAT||T2|1")
        eq(p.nextVote, "CONT", "a new confirmation can use the advertised revision")
    end

    clean()
    assert(G:ClaimHost("RACE", 1000))
    assert(G:DepositToBank(a, 10000))
    assert(G:DepositToBank(b, 10000))
    local st, p = G.state, G:GetPlayerEntry(a)
    G:HandleRailMessage(a, "TARGET|" .. FG:EscapeField(b))
    eq(p.role, "RAIL")
    local target = FG:EscapeField(b)
    for _, fields in ipairs({ "CONT|SEAT||T2|1", "CONT|RAIL|" .. FG:EscapeField(me) .. "|T2|1",
        "CONT|RAIL|" .. target .. "|T2|0", "CONT" }) do
        Vote(a, fields)
        eq(G._turnSeqPeers[a], nil, "P4-4 invalid Continue preserves the unknown wire capability")
        eq(p._legacyNoTurnSeq, nil)
        eq(p.nextVote, "")
    end
    G._turnSeqPeers[a], p._legacyNoTurnSeq = false, true
    Vote(a, "CONT|RAIL|" .. target .. "|T2|0")
    eq(G._turnSeqPeers[a], false, "P4-4 an invalid tagged vote cannot upgrade a known legacy peer")
    eq(p._legacyNoTurnSeq, true)
    Vote(a, "CONT|RAIL|" .. target .. "|T2|" .. p.wagerRev)
    eq(G._turnSeqPeers[a], true)
    eq(p._legacyNoTurnSeq, nil)

    st.spectators = { c }
    local rev, players = st.rev, #st.players
    for _, invalid in ipairs({ "Missing-Home", c, a }) do
        C:DispatchBody(c, "RAIL|TARGET|" .. FG:EscapeField(invalid), "PARTY")
        eq(#st.players, players, "P4-9 invalid spectator target cannot add a player")
        eq(#st.spectators, 1)
        eq(st.spectators[1], c)
        eq(st.rev, rev)
    end
    C:DispatchBody(c, "RAIL|TARGET|" .. target, "PARTY")
    local rail = assert(G:GetPlayerEntry(c))
    eq(rail.role, "RAIL")
    eq(rail.backTarget, b)
    eq(#st.spectators, 0)

    clean()
    assert(G:ClaimHost("POKER", 1000))
    assert(G:DepositToBank(a, 10000))
    st, p = G.state, G:GetPlayerEntry(a)
    for _, vote in ipairs({ "SKIP", "CASH", "LOBBY", "" }) do
        Vote(a, vote)
        eq(p.nextVote, vote)
        eq(G._turnSeqPeers[a], nil, "P4-10 an auto-seated peer can vote without advertising T2")
        eq(p._legacyNoTurnSeq, nil)
    end
    Vote(a, "CONT|SEAT||T2|" .. p.wagerRev)
    assert(G:IsConfirmed(p) and G._turnSeqPeers[a])
    G._autoContinuePending = true
    local autoFired = false
    G:SchedulePausableAfter("auto_start", 0.2, function() autoFired = true end)
    rev = st.rev
    C:DispatchBody(a, "JOIN|", "PARTY")
    eq(p.nextVote, "", "P4-4 a legacy Hold'em join releases the prior lock")
    eq(p.voteRev, nil)
    assert(p._legacyNoTurnSeq and not G._autoContinuePending and st.rev > rev)
    advance(0.3)
    assert(not autoFired)
    C:DispatchBody(a, "JOIN|T2", "PARTY")
    assert(not G:IsConfirmed(p), "a later T2 join cannot restore the old lock")
end
print("PASS P4-3/P4-4/P4-9/P4-10 vote replays, capability changes and spectator target validation")

do
    for _, game in ipairs({ "DICE", "DEATHROLL", "POKER" }) do
        host(game, 1)
        G:StartGame()
        local st = G.state
        local departed, idx = G:GetPlayerEntry(a)
        if game == "DICE" then
            G:HandlePlayerAction(me, "ROLL")
        else
            G:SetTurnIndex(idx)
            departed.status = "PLAYING"
            if game == "POKER" then st.poker.currentBet = (departed.streetBet or 0) + 100 end
        end
        party = { b, c }
        local verb = game == "POKER" and "FOLD" or "ROLL"
        G:HandlePlayerAction(a, verb)
        G:HandlePlayerAction(a, st.sessionId .. "|" .. st.turnSeq .. "|" .. verb, true)
        G:HandlePlayerAction(a, game == "POKER" and "CALL" or "HIT", true)
        eq(departed.roll, nil)
        assert(departed.status ~= "FOLD")
        G._turnSeqPeers[a], departed._legacyNoTurnSeq = false, true
        G:HostForceTurn()
        eq(G._turnSeqPeers[a], false, "a forced action cannot certify wire capability")
        eq(departed._legacyNoTurnSeq, true)
        if game == "POKER" then
            eq(departed.status, "FOLD")
        else
            assert(departed.roll and departed.forcedRoll)
        end
    end

    host("POKER", 1)
    G:StartGame()
    local p, idx = G:GetPlayerEntry(a)
    local st = G.state
    p.status = "PLAYING"
    G:SetTurnIndex(idx)
    st.poker.currentBet = p.streetBet + 500
    local turn, bet = st.turnSeq, p.bet
    local function Call() C:DispatchBody(a, "ACT|" .. st.sessionId .. "|" .. turn .. "|CALL", "PARTY") end
    L:AdjustBank(a, 300 - L:GetBankBalance(a), "BET", 0, "Test stack")
    partner, gave, got = a, 300, 0
    T:SetIntent("CASHOUT", a, 300)
    T:OnTradeShow()
    T:SnapshotTradeMoney()
    L:AdjustBank(a, 300, "DEPOSIT", 0, "Test concurrent credit")
    Call()
    eq(L:GetBankBalance(a), 600, "a reservation cannot turn a full call into a short all-in")
    eq(p.bet, bet)
    eq(st.turnSeq, turn)
    T:OnTradeClosed()
    T.frame:OnEvent("UI_INFO_MESSAGE", 0, "Trade cancelled.")
    L:AdjustBank(a, -600, "BET", 0, "Test empty stack")
    Call()
    eq(p.bet, bet)
    eq(p.status, "PLAYING")
    eq(st.turnSeq, turn)
    assert(not p.allIn)
    L:AdjustBank(a, 300, "DEPOSIT", 0, "Test funded short stack")
    Call()
    assert(p.allIn and p.bet == bet + 300, "a real short-stack call commits positive copper")
end
print("PASS forced actions on departed seats and positive, unreserved Hold'em calls")

do
    local function OpenPartialCashout(toCall, avail)
        host("POKER", 2)
        G:StartGame()
        local p, idx = G:GetPlayerEntry(a)
        local st = G.state
        p.status = "PLAYING"
        G:SetTurnIndex(idx)
        st.poker.currentBet = p.streetBet + toCall
        st.poker.betStep, st.poker.streetRaises = 100, 0
        L:AdjustBank(a, 300 - L:GetBankBalance(a), "BET", 0, "Test stack")
        partner, gave, got, item = a, 300, 0, nil
        T:SetIntent("CASHOUT", a, 300)
        T:OnTradeShow()
        L:AdjustBank(a, avail, "DEPOSIT", 0, "Test credit after reservation")
        local function Act(verb)
            C:DispatchBody(a, "ACT|" .. st.sessionId .. "|" .. st.turnSeq .. "|" .. verb, "PARTY")
        end
        return p, st, Act
    end

    local p, st, act = OpenPartialCashout(400, 400)
    local before = p.bet
    act("CALL")
    eq(p.bet, before + 400)
    eq(L:GetBankBalance(a), 300)
    eq(p.allIn, false, "an exact call with reserved funds left does not mark the player all-in")
    T:OnTradeCancelled()
    eq(G:GetAvailablePlayerBankCopper(a), 300)
    assert(not p.allIn)

    for _, test in ipairs({ {"BET", 0, 50}, {"BET", 0, 100}, {"RAISE:500", 200, 450}, {"RAISE", 200, 300} }) do
        p, st, act = OpenPartialCashout(test[2], test[3])
        local bet, turn = p.bet, st.turnSeq
        local printError, warning = FG.PrintError
        FG.PrintError = function(_, msg) warning = msg end
        act(test[1])
        FG.PrintError = printError
        assert(warning and warning:find("pending cash-out", 1, true))
        eq(p.bet, bet)
        eq(st.turnSeq, turn)
        eq(L:GetBankBalance(a), 300 + test[3])
        assert(not p.allIn)
    end

    p, st, act = OpenPartialCashout(200, 450)
    before = p.bet
    act("RAISE:125")
    eq(p.bet, before + 325, "a funded raise with room above the reservation is allowed")
    eq(p.allIn, false)

    p, st, act = OpenPartialCashout(400, 400)
    act("CALL")
    eq(L:GetBankBalance(a), 300)
    assert(not p.allIn)
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeComplete()
    eq(L:GetBankBalance(a), 0)
    assert(p.allIn, "P4-6 a matched seat goes all-in when its reserved cash-out completes")
    eq(p.resultText, "All-In")

    p, st = OpenPartialCashout(0, 0)
    st.paused = true
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeComplete()
    assert(p.allIn and G:GetCurrentTurnPlayer() == p)
    st.paused = false
    advance(0.06)
    assert(G:GetCurrentTurnPlayer() ~= p, "P4-6 the turn advances after combat resumes")

    p, st = OpenPartialCashout(100, 0)
    assert(G:CashOutFromBank(a, 300, "Test completed cash-out before matching the street bet"))
    assert(not p.allIn and G:GetCurrentTurnPlayer() == p, "a seat facing an unmatched bet still decides how to act")
end
print("PASS Hold'em calls and raises with partial cash-out reservations")

do
    clean()
    assert(G:ClaimHost("POKER", 1000))
    local errors, printError = 0, FG.PrintError
    FG.PrintError = function(_, msg)
        if msg:find("needs to update Gamble Mate", 1, true) then errors = errors + 1 end
    end
    for _, name in ipairs({ a, b, c }) do assert(G:DepositToBank(name, 10000)) end
    C:DispatchBody(a, "JOIN|", "PARTY")
    C:DispatchBody(b, "JOIN|T2", "PARTY")
    local st = G.state
    local pa, pb, pc = G:GetPlayerEntry(a), G:GetPlayerEntry(b), G:GetPlayerEntry(c)
    local prefix = "VOTE|" .. st.sessionId .. "|" .. (st.termsRev or 0) .. "|CONT"
    C:DispatchBody(a, "JOIN|T2", "PARTY")
    eq(G._turnSeqPeers[a], true)
    C:DispatchBody(a, prefix, "PARTY")
    C:DispatchBody(a, prefix, "PARTY")
    eq(errors, 1)
    eq(pa.nextVote, "")
    assert(pa._legacyNoTurnSeq)
    eq(G._turnSeqPeers[a], false, "a cached T2 cannot authorize an untagged Continue")
    C:DispatchBody(b, "JOIN|", "PARTY")
    eq(G._turnSeqPeers[b], false)
    assert(pb._legacyNoTurnSeq)
    C:DispatchBody(b, prefix .. "|T2", "PARTY")
    eq(pb.nextVote, "CONT")
    C:DispatchBody(c, prefix .. "|SEAT||T2|0", "PARTY")
    eq(pc.nextVote, "CONT")
    assert(G._turnSeqPeers[b] and G._turnSeqPeers[c] and not pc._legacyNoTurnSeq)
    G:HandlePlayerLeave(a)
    eq(G._turnSeqPeers[a], nil)
    eq(G._turnSeqWarned[a], nil)
    C:DispatchBody(a, "JOIN|", "PARTY")
    pa = G:GetPlayerEntry(a)
    G:HandleNextRoundVote(me, "CONT")
    pa.nextVote, pa.voteRev = "CONT", st.termsRev
    eq(#G:GetReadyPlayers(), 3, "a legacy wire join is barred even with an otherwise locked vote")
    G:LaunchPlayingRound(false)
    eq(st.phase, "PLAYING")
    eq(G:GetPlayerEntry(a), nil)
    eq(L:GetBankBalance(a), 10000, "launch cannot debit a legacy player")
    assert(L:GetBankBalance(b) < 10000 and L:GetBankBalance(c) < 10000)
    FG.PrintError = printError
    G:ResetLocalState()
    eq(next(G._turnSeqPeers), nil)
end
print("PASS mixed-version Hold'em joins, votes and ante eligibility")

do
    local invalid = "\192\175\237\160\128\224\128\128\244\144\128\128\245\128\128\128"
    eq(G:SanitizeMountName(("a"):rep(19) .. "\195", 1), ("a"):rep(19))
    eq(G:SanitizeMountName("  馬" .. invalid .. " 🐎\127\001 ", 1), "馬 🐎")
    eq(G:SanitizeMountName(invalid, 2), G:GetRaceMount(2).name)

    for _, glyph in ipairs({ "馬", "🐎" }) do
        clean()
        FG.simMode = true
        local st = G.state
        st.game, st.phase = "RACE", "LOBBY"
        st.tableId, st.sessionId = 4294967401, 4294967402
        local extra = 4294967403
        for i = 1, 40 do
            local name = string.format("%s%02d-Longrealm", ("R"):rep(68), i)
            if i == 1 then st.host = name end
            local p = G:AddPlayerInternal(name)
            p.mountName, p.paidBet, p.bet, p.bankCopper, p.collectedCopper = glyph:rep(20), true, extra, extra, extra
        end
        for _, p in ipairs(G:GetRailPlayers(false)) do p.nextBackTarget = st.players[2].name end
        st.potCopper = extra * #st.players
        local function CheckRacePayload()
            local payload = G:SerializeState()
            assert(#payload < 9500 and C:BuildPackets("STATE", payload, "RAID"), st.phase .. " bytes: " .. #payload)
            local received = G:DeserializeState(payload)
            eq(#received.players, 40)
            eq(received.tableId, st.tableId)
            eq(received.sessionId, st.sessionId)
            eq(received.potCopper, st.potCopper)
            eq(received.phase, st.phase)
            for i, p in ipairs(received.players) do
                eq(p.name, st.players[i].name)
                eq(p.mountName, p.role == "RAIL" and "" or glyph:rep(20))
                eq(p.resultText, st.players[i].resultText)
                eq(p.bet, extra)
                eq(p.bankCopper, st.players[i].bankCopper)
                eq(p.collectedCopper, extra)
                eq(p.payout, st.players[i].payout)
                eq(p.backTarget, st.players[i].backTarget)
                eq(p.nextBackTarget, st.players[i].nextBackTarget)
                eq(p.net, st.players[i].net)
            end
            local rows = FG:Split(FG:Split(payload, "|")[2], ";")
            local railRow = FG:Split(rows[40], ":")
            assert(railRow[21]:match("^#%d+$"))
            eq(railRow[22], "#2")
            if st.phase ~= "LOBBY" then eq(railRow[9], "", "large Derby snapshots compact predictable labels") end
        end
        CheckRacePayload()
        st.phase = "PLAYING"
        G:StartRace()
        CheckRacePayload()
        G:FinishRace()
        eq(st.phase, "PAYOUT")
        CheckRacePayload()
        st.finishBanner = glyph:rep(4000)
        st.players[40].resultText = glyph:rep(4000)
        local overflow = G:SerializeState()
        assert(#overflow <= C:GetMaxPayloadBytes() and C:BuildPackets("STATE", overflow, "RAID"))
        local trimmed = G:DeserializeState(overflow)
        eq(trimmed.finishBanner, "")
        eq(trimmed.players[40].net, st.players[40].net)
        eq(trimmed.players[40].name, st.players[40].name)
        eq(trimmed.players[40].nextBackTarget, st.players[40].nextBackTarget)
        st.players[40].nextBackTarget = glyph:rep(4000)
        local lastResort = G:SerializeState()
        assert(#lastResort <= C:GetMaxPayloadBytes() and C:BuildPackets("STATE", lastResort, "RAID"))
        trimmed = G:DeserializeState(lastResort)
        eq(trimmed.players[40].nextBackTarget, "")
        eq(trimmed.players[40].backTarget, st.players[40].backTarget)
        eq(trimmed.players[40].net, st.players[40].net)
        st.game = "DICE"
        local playerRow = FG:Split(FG:Split(FG:Split(G:SerializeState(), "|")[2], ";")[1], ":")
        eq(playerRow[18], "")
        eq(playerRow[19], "")
    end
    eq(C:GetMaxPayloadBytes(), 9990)

    host("RACE", 2)
    local st = G.state
    G:HandleRailMessage(b, "TARGET|" .. FG:EscapeField(a))
    st.phase = "PLAYING"
    G:StartRace()
    local parts = FG:Split(G:SerializeState(), "|")
    local rows = FG:Split(parts[2], ";")
    local railFields
    for _, row in ipairs(rows) do
        local fields = FG:Split(row, ":")
        if fields[1] == FG:EscapeField(b) then railFields = fields end
    end
    eq(FG:UnescapeField(railFields[9]), G:GetPlayerEntry(b).resultText, "small Derby tables keep v2.5.1 wire labels")
    eq(FG:UnescapeField(railFields[21]), a, "small tables keep v2.5.1 wire rail target names")
    for i, row in ipairs(rows) do
        if FG:Split(row, ":")[1] == railFields[1] then
            railFields[21], railFields[22] = FG:EscapeField(a), FG:EscapeField("Legacy: Name-Home")
            rows[i] = table.concat(railFields, ":", 1, 24)
        end
    end
    local legacy = G:DeserializeState(parts[1] .. "|" .. table.concat(rows, ";"))
    for _, p in ipairs(legacy.players) do
        if p.name == b then
            eq(p.backTarget, a)
            eq(p.nextBackTarget, "Legacy: Name-Home")
            eq(p.wagerRev, 0)
        end
    end
end
print("PASS 40-player Derby snapshots with 3-byte and 4-byte UTF-8, malformed names and payload budget")

do
    clean()
    local tid, sid = 4294967420, 4294967421
    local function Payout(name, id, rev)
        local saved = G.state
        local st = G:CreateEmptyState()
        G.state = st
        st.host, st.game, st.phase = name, "DICE", "PAYOUT"
        st.tableId, st.sessionId, st.rev = id, sid, rev
        local p = G:AddPlayerInternal(me)
        p.net, p.status = 123, "DONE"
        local payload = G:SerializeState()
        G.state = saved
        return payload
    end
    local db = L:GetDB()
    db.recordedSessions = { [tostring(sid)] = true }
    db.recordedOrder = { tostring(sid) }
    assert(L:HasRecordedSession(sid, a, tid))
    G:OnReceiveState(a, Payout(a, tid, 1))
    eq(#db.history, 0, "an old bare round key suppresses a duplicate payout after upgrade")
    db.recordedSessions, db.recordedOrder = {}, {}
    G:OnReceiveState(a, Payout(a, tid + 1, 1))
    eq(#db.history, 1, "same round ID, different table")
    G:OnReceiveState(a, Payout(a, tid + 1, 2))
    eq(#db.history, 1, "higher revision of the same payout")
    party = { b, c }
    G:OnReceiveState(b, Payout(b, tid + 1, 1))
    eq(#db.history, 2, "same table and round IDs, different host")
    assert(L:HasRecordedSession(sid, a, tid + 1) and L:HasRecordedSession(sid, b, tid + 1))
end
print("PASS legacy round keys and composite receive-side payout identity")

do
    for _, sim in ipairs({ false, true }) do
        host("RACE", 3)
        local st = G.state
        local rail, first, target = G:GetPlayerEntry(c), G:GetPlayerEntry(a), G:GetPlayerEntry(b)
        st.players = { G:GetMyPlayerEntry(), rail, first, target }
        rail.role, rail.backTarget, rail.nextBackTarget = "RAIL", a, b
        target.mountName = ("a"):rep(19) .. "\195"
        st.phase = "PAYOUT"
        if sim then
            FG.simMode = true
            assert(G:StartSimAsPlayerTable("RACE", 1000, true))
        else
            assert(G:ClaimHost("RACE", 1000))
        end
        local rebuilt = G:GetPlayerEntry(c)
        eq(rebuilt.backTarget, b)
        eq(rebuilt.nextBackTarget, "")
        eq(rebuilt.role, "RAIL")
        eq(G:GetPlayerEntry(b).mountName, ("a"):rep(19))
    end
end
print("PASS queued rail picks and valid mount names survive both Lobby rebuilds")

do
    host("DICE", 2)
    FG:SaveSetting("hideOnCombat", true)
    local find, combatant = FG.FindGroupCombatant, a
    FG.FindGroupCombatant = function() return combatant end
    FG:EvaluateCombatState(true)
    eq(G.state.pausedBy, a)
    G:ForceResumeCombat()
    assert(G._combatOverride and G._combatOverrideWho == a and not G.state.paused)
    FG:EvaluateCombatState(true)
    assert(not G.state.paused)
    combatant = b
    FG:EvaluateCombatState(true)
    eq(G.state.pausedBy, b)
    eq(G._combatOverride, false)
    eq(G._combatOverrideWho, nil)
    combatant = nil
    FG:EvaluateCombatState(true)
    FG.FindGroupCombatant = find

    host("DEATHROLL", 3)
    G.state.deathrollMode = "SUDDEN"
    G:GetPlayerEntry(a).nextVote = "SKIP"
    local mine, other = G:GetMyPlayerEntry(), G:GetPlayerEntry(c)
    mine.role, mine.backTarget = "RAIL", a
    other.role, other.backTarget = "RAIL", b
    local skipped, eligible = G:GetSeatToteOdds(a), G:GetSeatToteOdds(b)
    eq(skipped.livePot, 2000)
    eq(skipped.backers, 0)
    eq(skipped.maxPay, 0)
    assert(not skipped.myOnThis)
    eq(eligible.backers, 1)
    eq(eligible.pot, 3000, "only the eligible rail bettor is already in the projected pool")

    local function ZeroTote(odds, livePot)
        for _, field in ipairs({ "pay", "mult", "curPay", "curMult", "maxPay", "backers", "otherBackers", "tickets", "curTickets" }) do
            eq(odds[field], 0, field)
        end
        eq(odds.livePot, livePot)
        eq(odds.pot, livePot)
        eq(odds.myOnThis, false)
    end
    ZeroTote(skipped, 2000)
    G:GetPlayerEntry(a).nextVote = "CASH"
    ZeroTote(G:GetSeatToteOdds(a), 2000)
    G:GetPlayerEntry(a).nextVote = "CONT"
    partner, gave, got, item = a, 10000, 0, nil
    T:SetIntent("CASHOUT", a, 10000)
    T:OnTradeShow()
    ZeroTote(G:GetSeatToteOdds(a), 2000)
    T:OnTradeCancelled()
    assert(G:GetSeatToteOdds(a).pay > 0)
    T:OnTradeClosed()

    T:SetIntent("CASHOUT", c, 10000)
    partner = c
    T:OnTradeShow()
    eq(G:GetSeatToteOdds(b).backers, 0, "a reserved rail bettor contributes no tickets")
    eq(G:GetSeatToteOdds(b).livePot, 3000)
    local function PeerTote(payload, name)
        local state, getName = G.state, FG.GetMyFullName
        G.state = assert(G:DeserializeState(payload))
        FG.GetMyFullName = function() return b end
        assert(not G:IsAuthority())
        local odds = G:GetSeatToteOdds(name)
        G.state, FG.GetMyFullName = state, getName
        return odds
    end
    local remote = PeerTote(G:SerializeState(), b)
    eq(remote.backers, 0, "P4-8 a peer excludes the reserved rail bettor")
    eq(remote.livePot, 3000)
    T:OnTradeCancelled()
    T:OnTradeClosed()

    host("RACE", 3)
    G:HandleRailMessage(c, "TARGET|" .. FG:EscapeField(a))
    eq(G:GetSeatToteOdds(a).backers, 1)
    local oldSend, snapshot = C.Send
    C.Send = function(self, kind, payload, ...)
        if kind == "STATE" then snapshot = payload end
        return oldSend(self, kind, payload, ...)
    end
    partner, gave, got = a, 10000, 0
    T:SetIntent("CASHOUT", a, 10000)
    T:OnTradeShow()
    assert(snapshot, "P4-8 opening a reservation broadcasts STATE")
    local localOdds = G:GetSeatToteOdds(a)
    remote = PeerTote(snapshot, a)
    eq(localOdds.backers, 0)
    eq(localOdds.curPay, 0)
    eq(remote.backers, localOdds.backers, "P4-8 the remote Derby tote excludes a reserved racer")
    eq(remote.curPay, localOdds.curPay)
    eq(remote.pay, 0)
    T:OnTradeCancelled()
    T:OnTradeClosed()
    assert(PeerTote(snapshot, a).curPay > 0, "cash-out cancellation restores the advertised odds")

    partner = c
    T:OnTradeShow()
    T:ConfirmBankTrade()
    eq(PeerTote(snapshot, a).backers, 0, "manual confirmation advertises an ineligible rail bettor")
    T.frame:OnEvent("TRADE_ACCEPT_UPDATE", 1, 1)
    T:OnTradeClosed()
    eq(PeerTote(snapshot, a).backers, 0, "the accepted close still reserves the rail bettor's balance")
    advance(10.1)
    eq(PeerTote(snapshot, a).backers, 1, "the advertised odds recover when a reserved snapshot expires")
    C.Send = oldSend
end
print("PASS local combatant handoff, Sudden Deathroll tickets and P4-8 Derby tote synchronization")

do
    local previousKey = ui._animationKey
    ui._animationKey = nil
    local function StageView()
        local view = setmetatable({ activeMainView = "TABLE", frame = panel() }, { __index = ui })
        view.stageRace, view.stageBattle, view.epicOverlay = panel(view.frame), panel(view.frame), panel(view.frame)
        view.frame:SetScript("OnHide", function() view:StopAllStageAnimations(true) end)
        view.raceLanes = { {}, {} }
        view._stageSessionId = G.state.sessionId
        view.LoadRaceModels, view.LoadBattleModels = function() return true end, function() return true end
        view.Refresh = function(self)
            if G.state.game == "RACE" then self:RefreshStageRace(G.state) else self:RefreshStageBattle(G.state) end
        end
        return view
    end

    host("RACE", 1)
    local st = G.state
    st.phase = "PLAYING"
    st.race = { totalTicks = 3, winnerIdx = 1, racers = {
        { path = {60, 80, 100}, events = {1, 0, 1} }, { path = {30, 50, 90}, events = {} },
    } }
    local race = StageView()
    local drawn, sound, originalSound = {}, {}, FG.PlaySound
    FG.PlaySound = function(_, event) sound[#sound + 1] = event end
    race.LayoutRaceTrack = function(_, _, progress, running, winner)
        drawn[#drawn + 1] = { progress[1], running, winner }
    end
    race:Hide()
    race:PlayRaceAnimation(st.race)
    assert(race._animStartTime[st.tableId .. ":" .. st.sessionId .. ":RACE"], "hidden start is timestamped")
    advance(0.20)
    race:Show()
    assert(race._racePendingStart and not race.raceAnimTicker)
    advance(0.16)
    race:Hide()
    eq(race._animationKey, nil)
    local raceClock = race._animClock
    st.paused = true
    advance(3)
    eq(race._animClock, raceClock, "a hidden stage continues sampling the pause state")
    st.paused = false
    advance(0.66)
    race:Show()
    local frameNumber = math.floor((1.02 - 0.70) / 0.03) + 1
    eq(drawn[#drawn][1], 60 * (frameNumber / 20))
    assert(drawn[#drawn][2] and race.raceAnimTicker)
    eq(#sound, 0, "resuming does not replay the gate or earlier surge")
    race.epicOverlay:Show()
    st.phase = "PAYOUT"
    race:Refresh()
    eq(drawn[#drawn][1], 100)
    eq(drawn[#drawn][3], 1)
    assert(race.epicOverlay:IsShown() and not race.raceAnimTicker)
    local count = #drawn
    advance(1)
    assert(raceClock.ticker.cancelled and not race._animClock)
    eq(#drawn, count)
    eq(#sound, 0)

    st.phase, st.sessionId = "PLAYING", st.sessionId + 1
    race._stageSessionId = st.sessionId
    race.activeMainView = "BANK"
    race:PlayRaceAnimation(st.race)
    advance(3)
    race.activeMainView = "TABLE"
    race:Refresh()
    eq(race._finishedRaceSession, st.sessionId)
    assert(not race.raceAnimTicker)

    host("BATTLE", 1)
    st = G.state
    st.phase = "PLAYING"
    st.battle = { matchupId = 1, winnerSide = 1, steps = {
        { attacker = 1, dmg = 40, crit = 0, hp1 = 100, hp2 = 60 },
        { attacker = 2, dmg = 30, crit = 0, hp1 = 70, hp2 = 60 },
        { attacker = 1, dmg = 60, crit = 1, hp1 = 70, hp2 = 0 },
    } }
    local battle, frames = StageView(), {}
    battle.RenderBattleFrame = function(_, _, hp1, hp2, _, winner, _, _, label)
        frames[#frames + 1] = { hp1, hp2, winner, label }
    end
    battle.activeMainView = "BANK"
    battle:PlayBattleAnimation(st.battle)
    eq(#frames, 0)
    advance(2.35)
    local battleClock = battle._animClock
    local callbacks = FG._callbacks
    FG._callbacks = {}
    local callbackView = setmetatable({ BuildFrame = noop, Refresh = noop, _animClock = battleClock }, { __index = ui })
    callbackView:Init()
    local pauseChanged = FG._callbacks.COMBAT_PAUSE_CHANGED[1]
    FG._callbacks = callbacks
    st.paused = true
    pauseChanged(true, a)
    advance(4)
    assert(math.abs(battleClock.elapsed - 2.35) < 0.06)
    battle.activeMainView = "TABLE"
    battle:Refresh()
    eq(frames[1][2], 60, "Bank-to-Table resumes from the previous exchange HP")
    st.paused = false
    pauseChanged(false)
    advance(0.06)
    assert(battle.battleAnimTicker and battle._battleFxTicker)
    battle.epicOverlay:Show()
    st.phase = "PAYOUT"
    battle:Refresh()
    eq(frames[#frames][4], "FINAL")
    eq(frames[#frames][2], 0)
    count = #frames
    assert(battle.epicOverlay:IsShown() and not battle.battleAnimTicker and not battle._battleFxTicker)
    advance(2)
    assert(battleClock.ticker.cancelled and not battle._animClock)
    eq(#frames, count, "payout cancels future exchanges and in-flight effects")

    st.phase, st.sessionId = "PLAYING", st.sessionId + 1
    battle._stageSessionId = st.sessionId
    battle:Hide()
    battle:PlayBattleAnimation(st.battle)
    advance(6)
    battle:Show()
    eq(battle._finishedBattleSession, st.sessionId)
    eq(frames[#frames][4], "FINAL")
    assert(not battle.battleAnimTicker)

    st.sessionId = st.sessionId + 1
    battle._stageSessionId = st.sessionId
    battle:Hide()
    battle:Show()
    battle.battleExTxt = panel()
    advance(2.20)
    eq(battle.battleExTxt.text, "ROUND 1/3")
    st.paused = true
    advance(0.21)
    eq(battle.battleExTxt.text, "ROUND 1/3")
    battle:UpdateStageAnimationClock()
    st.paused = false
    advance(0.16)
    eq(battle.battleExTxt.text, "ROUND 2/3", "P4-7 a short pause cannot skip an entire exchange interval")

    battle:Hide()
    advance(0.80)
    local soundCount = #sound
    battle:Show()
    local resumed = frames[#frames]
    eq(resumed[1], 70, "P4-7 reopening after impact restores current HP")
    eq(resumed[2], 60)
    eq(resumed[4], "ROUND 2/3")
    assert(battle.battleAnimTicker and not battle._battleFxTicker)
    advance(0.5)
    eq(#sound, soundCount, "P4-7 a reconstructed impact plays no duplicate sound or hit")
    eq(frames[#frames], resumed)
    advance(0.45)
    eq(battle.battleExTxt.text, "ROUND 3/3")
    assert(battle._battleFxTicker)
    battle:Hide()
    advance(0.75)
    battle:Show()
    eq(frames[#frames][2], 0)
    eq(frames[#frames][4], "ROUND 3/3")
    assert(not battle._battleFxTicker)
    advance(1.05)
    eq(frames[#frames][4], "FINAL")
    eq(battle._finishedBattleSession, st.sessionId)
    FG.PlaySound = originalSound
    ui._animationKey = previousKey
end
print("PASS Derby and Battle animation resume from elapsed time and stop immediately on payout")

do
    host("DICE", 1)
    local st, p = G.state, G:GetMyPlayerEntry()
    st.game, st.phase = "BLACKJACK", "PAYOUT"
    p.status, p.net = "NEXT", 0
    local title
    local view = setmetatable({ PlayEpicCelebration = function(_, value) title = value end }, { __index = ui })
    view:TriggerRoundSettledCelebration(st)
    eq(title, nil, "a NEXT Blackjack seat does not receive a push celebration")
    p.status = "DONE"
    view:TriggerRoundSettledCelebration(st)
    eq(title, "PUSH")
end
print("PASS retired Blackjack payout celebration ignores NEXT seats")

do
    clean()
    FG.simMode, gold = true, 123
    local stats = setmetatable({ scrollOffset = 0, hostSubTab = "ACCOUNTS" }, { __index = FG.UI_Stats })
    AddPanels(stats, { "hostKpiEscrow", "hostKpiCount", "hostKpiFree", "hostAcctTable", "hostJrnTable",
        "prevBtn", "nextBtn", "scrollInfo", "frame" })
    stats.hostAcctTable.rows = {}
    for i = 1, 9 do stats.hostAcctTable.rows[i] = panel() end
    stats.GetHostLedgerEntries = function() return {} end
    stats.hostKpiFree.SetData = function(self, text) self.text = text end
    L:AdjustBank(a, 5000, "DEPOSIT", 0, "Test simulated liability")
    stats:RefreshHostTab()
    eq(stats.hostKpiFree.text, FG:FormatMoneyUI(500000000 - 5000, false, 12))

    local view = setmetatable({ frame = panel(), Refresh = noop }, { __index = ui })
    stats.Refresh = noop
    local mainUI, statsUI = FG.UI_Main, FG.UI_Stats
    FG.UI_Main, FG.UI_Stats = view, stats
    FG:SaveSetting("hideOnCombat", true)
    FG._inCombatState, FG._combatantName = true, me
    view:HandleCombatVisibility(true, me)
    view:Toggle()
    stats:Toggle()
    assert(not view.frame:IsShown() and not stats.frame:IsShown())
    assert(view._combatHidMain and view._combatHidStats, "combat toggles preserve the restore flags")
    FG._inCombatState, FG._combatantName = false, nil
    view:HandleCombatVisibility(false)
    assert(view.frame:IsShown() and stats.frame:IsShown())
    FG.UI_Main, FG.UI_Stats = mainUI, statsUI
end
print("PASS idle Simulator Host Book bankroll and combat-hidden window toggles")

do
    host("DICE", 1)
    local view = setmetatable({ betBoard = panel() }, { __index = ui })
    local board = view.betBoard
    board.seatCards, board.battleSides, board.diceTiles = {}, {}, {}
    AddPanels(board, {"roleBtn", "subChip", "title"})
    for i = 1, 9 do board.seatCards[i] = panel() end
    for i = 1, 2 do board.battleSides[i] = panel() end
    for i = 1, 12 do
        local tile = panel()
        AddPanels(tile, {"rankTxt", "nameTxt", "valTxt", "_border"})
        tile._border.SetColor = function(self, color) self.color = color end
        board.diceTiles[i] = tile
    end
    local p = G:GetPlayerEntry(a)
    G.state.phase, G:GetMyPlayerEntry().roll = "PAYOUT", 1000
    p.roll, p.status, p.net = 500, "NEXT", 100
    view:RefreshBetBoard(G.state)
    assert(board.diceTiles[2]._border.color ~= FG.Theme.C.gold)
    p.status = "DONE"
    view:RefreshBetBoard(G.state)
    eq(board.diceTiles[2]._border.color, FG.Theme.C.gold)
end
print("PASS NEXT seats cannot receive High Roll or Hold'em winner highlights")

do
    local function Vote(name, fields)
        local st = G.state
        C:DispatchBody(name, "VOTE|" .. st.sessionId .. "|" .. (st.termsRev or 0) .. "|" .. fields, "PARTY")
    end
    local function Bound(p, rev)
        local role = p.role == "RAIL" and "RAIL|" .. FG:EscapeField(p.backTarget or "") or "SEAT|"
        return "CONT|" .. role .. "|T2|" .. (rev or p.wagerRev or 0)
    end
    for _, game in ipairs(FG.GAME_ORDER) do
        host(game, 1)
        local st, p = G.state, G:GetPlayerEntry(a)
        local stale = Bound(p, 0)
        Vote(a, stale)
        assert(G:IsConfirmed(p), game .. " accepts a modern Continue at the advertised revision")
        Vote(a, "CASH")
        eq(p.wagerRev, 1, game .. " withdrawal advances the wager revision")
        local rev = st.rev
        Vote(a, "CONT")
        Vote(a, stale)
        eq(p.nextVote, "CASH", game .. " replayed bare or bound Continue cannot reverse Cash Out")
        eq(st.rev, rev, game .. " rejected Continue does not mutate or broadcast")
        advance(1.3)
        eq(st.phase, "LOBBY", game .. " replayed Continue cannot start a round")
        eq(L:GetBankBalance(a), 10000, game .. " replayed Continue cannot debit the stack")
        Vote(a, Bound(p))
        assert(G:IsConfirmed(p), game .. " a fresh confirmation at the new revision relocks")

        local sentType, payload, saveSend = nil, nil, C.Send
        C.Send = function(_, kind, body) sentType, payload = kind, body end
        host(game, 1)
        st = G.state
        st.host = a
        local mine = G:GetMyPlayerEntry()
        local prefix = st.sessionId .. "|" .. (st.termsRev or 0) .. "|"
        G:SendNextRoundVote("CONT")
        eq(sentType, "VOTE")
        eq(payload, prefix .. Bound(mine), game .. " modern clients bind Continue to role, target and revision")
        st.protoVer = 1
        G:SendNextRoundVote("CONT")
        eq(payload, prefix .. "CONT", game .. " protocol-1 hosts still receive the legacy vote")
        C.Send = saveSend
    end

    for _, game in ipairs({ "DICE", "TUG", "BATTLE" }) do
        host(game, 1)
        local p = G:GetPlayerEntry(a)
        G:HandleNextRoundVote(a, "SKIP")
        G:HandleNextRoundVote(a, "")
        eq(p.wagerRev, 2)
        Vote(a, "CONT")
        eq(p.nextVote, "", game .. " an unbound legacy Continue is refused once the revision has advanced")
        Vote(a, Bound(p))
        assert(G:IsConfirmed(p))
    end

    for _, game in ipairs({ "BATTLE", "TUG" }) do
        host(game, 1)
        local st, p = G.state, G:GetPlayerEntry(a)
        p.nextVote, p.voteRev = "", nil
        Vote(a, Bound(p))
        assert(G:IsConfirmed(p))
        local stale, from = Bound(p), p.side
        local to = from == 1 and 2 or 1
        C:DispatchBody(a, "SIDE|" .. to, "PARTY")
        eq(p.side, to)
        eq(p.nextVote, "", game .. " changing sides releases the lock")
        eq(p.wagerRev, 1, game .. " changing sides advances the wager revision")
        Vote(a, stale)
        Vote(a, "CONT")
        eq(p.nextVote, "", game .. " a delayed Continue cannot lock the new side")
        advance(1.3)
        eq(st.phase, "LOBBY")
        eq(L:GetBankBalance(a), 10000)
        Vote(a, Bound(p))
        assert(G:IsConfirmed(p), game .. " a fresh confirmation locks the new side")
        stale = Bound(p)
        C:DispatchBody(a, "SIDE|" .. to, "PARTY")
        eq(p.nextVote, "", game .. " re-picking the same side releases the lock")
        eq(p.wagerRev, 2)
        Vote(a, stale)
        eq(p.nextVote, "", game .. " a released same-side lock cannot be replayed")
        local rev = p.wagerRev
        C:DispatchBody(a, "SIDE|" .. to, "PARTY")
        eq(p.wagerRev, rev, game .. " an unlocked same-side pick keeps the revision")
        C:DispatchBody(a, "SIDE|" .. from, "PARTY")
        eq(p.wagerRev, rev + 1, game .. " an unlocked side change still advances the revision")
        Vote(a, Bound(p))
        assert(G:IsConfirmed(p) and p.side == from)
    end

    host("POKER", 1)
    local st, p = G.state, G:GetPlayerEntry(a)
    p.nextVote, p.voteRev = "", nil
    local stale = Bound(p)
    Vote(a, stale)
    assert(G:IsConfirmed(p) and G._turnSeqPeers[a])
    C:DispatchBody(a, "JOIN|", "PARTY")
    eq(p.nextVote, "", "a legacy Hold'em join releases the lock")
    eq(p.wagerRev, 1, "the legacy downgrade advances the wager revision")
    assert(p._legacyNoTurnSeq)
    Vote(a, stale)
    eq(p.nextVote, "", "a replayed T2 Continue cannot reinstate the downgraded lock")
    eq(G._turnSeqPeers[a], false, "a rejected replay cannot re-enable T2")
    assert(p._legacyNoTurnSeq)
    advance(1.3)
    eq(st.phase, "LOBBY")
    eq(L:GetBankBalance(a), 10000, "a replayed Continue after downgrade cannot debit")
    Vote(a, Bound(p))
    assert(G:IsConfirmed(p) and G._turnSeqPeers[a] and not p._legacyNoTurnSeq,
        "a fresh modern confirmation relocks after the downgrade")
end
print("PASS all-game bound Continue revisions, side-change invalidation and Hold'em downgrade replay")

do
    host("POKER", 1)
    G:StartGame()
    local st, player = G.state, G:GetMyPlayerEntry()
    st.host, st.turnIndex, player.status, player.streetBet = a, 1, "TURN", 0
    st.poker.currentBet = 200
    local bar = setmetatable({actionBar = {dot=widget(), title=widget(), sub=widget()}}, {__index=FG.UI_Main})
    local actions
    bar.LayoutActionButtons = function(_, btns) actions = btns end
    for _, amount in ipairs({0, 50, 200}) do
        player.bankCopper = amount
        bar:RefreshActionBar(st)
        eq(actions[2].enabled, amount > 0, "Call requires chips but still allows a short all-in")
    end
    st.poker.currentBet, player.bankCopper = 0, 0
    bar:RefreshActionBar(st)
    eq(actions[2].label, "Check")
    assert(actions[2].enabled)

    host("DICE", 1)
    G:StartGame()
    G:HostForceTurn()
    G:HostForceTurn()
    advance(5)
    st = G.state
    eq(st.phase, "PAYOUT")
    local prefix = "VOTE|" .. st.sessionId .. "|" .. (st.termsRev or 0) .. "|"
    C:DispatchBody(a, prefix .. "CASH", "PARTY")
    local request = assert(G.cashoutRequests[a])
    for _, invalid in ipairs({"CONT", "CONT|SEAT||T2|0", "SKIP", ""}) do
        C:DispatchBody(a, prefix .. invalid, "PARTY")
        eq(G:GetPlayerEntry(a).nextVote, "CASH")
        eq(G.cashoutRequests[a], request, "Lobby-only votes cannot cancel a payout withdrawal")
    end
    C:DispatchBody(a, prefix .. "LOBBY", "PARTY")
    eq(G:GetPlayerEntry(a).nextVote, "LOBBY")
end
print("PASS zero-stack Hold'em controls and payout vote restrictions")
