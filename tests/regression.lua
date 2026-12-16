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

clean()
local function makeSnapshot(phase,rev)
    local s = G.state
    s.game, s.tableId, s.sessionId, s.host = "DICE", 100, 200, a
    s.phase, s.rev = phase,rev
    if #s.players == 0 then
        for i=1,40 do
            local entry = G:AddPlayerInternal(i == 1 and me or "RaidMember"..i.."-Home")
            entry.resultText = string.rep("x",60)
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
