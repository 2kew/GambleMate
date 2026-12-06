-- Gamble Mate: Per-Character Financial Journal, Table Bank (Chip-Stack Escrow), & Win/Loss Ledger
local _, FG = ...

local Ledger = {}
FG.Ledger = Ledger

local MAX_HISTORY = 150
local MAX_JOURNAL = 300
local MAX_RECORDED_SESSIONS = 500

function Ledger:Init()
    if not FG.db then FG:InitDB() end
    FG:GetCharDB()
end

function Ledger:GetDB()
    return FG:GetCharDB()
end

---------------------------------------------------------------------
-- Immutable Financial Journal (Audit Trail — Survives Reload/Lobby/Kick)
---------------------------------------------------------------------
function Ledger:LogJournal(entryType, counterparty, copper, roundId, note)
    local db = self:GetDB()
    db.journalSeq = (db.journalSeq or 0) + 1
    local entry = {
        id = db.journalSeq,
        ts = (time and time()) or 0,
        type = entryType or "ADJUST", -- DEPOSIT | CASHOUT | BET | WIN | RAKE | REFUND | ADJUST | DEBT
        counterparty = counterparty and FG:NormalizeName(counterparty) or "",
        copper = math.floor(tonumber(copper) or 0),
        roundId = roundId or 0,
        note = tostring(note or ""),
    }
    table.insert(db.journal, 1, entry)
    while #db.journal > MAX_JOURNAL do
        table.remove(db.journal)
    end
    return entry
end

function Ledger:GetJournal()
    local db = self:GetDB()
    return db.journal or {}
end

---------------------------------------------------------------------
-- Persistent Table Bank (Chip-Stack Escrow — Decoupled from Seats!)
-- Positive balance = Host holds that copper for player (player's chip stack)
-- Negative balance = Player owes Host an IOU (e.g. credit Double Down)
---------------------------------------------------------------------
function Ledger:GetBankBalance(fullName)
    local norm = FG:NormalizeName(fullName)
    if not norm then return 0 end
    local db = self:GetDB()
    return math.floor((db.bank and db.bank[norm]) or 0)
end

function Ledger:AdjustBank(fullName, deltaCopper, entryType, roundId, note)
    local norm = FG:NormalizeName(fullName)
    if not norm or FG:IsMe(norm) then return 0 end
    deltaCopper = math.floor(tonumber(deltaCopper) or 0)
    if deltaCopper == 0 then return self:GetBankBalance(norm) end

    local db = self:GetDB()
    db.bank = db.bank or {}
    local nextBal = (db.bank[norm] or 0) + deltaCopper
    if nextBal == 0 then
        db.bank[norm] = nil
    else
        db.bank[norm] = nextBal
    end

    self:LogJournal(entryType or "ADJUST", norm, deltaCopper, roundId, note)
    FG:FireCallback("LEDGER_UPDATED")
    return nextBal
end

function Ledger:GetTotalBankLiability()
    local db = self:GetDB()
    local total = 0
    for name, bal in pairs(db.bank or {}) do
        if not FG:IsMe(name) and (bal or 0) > 0 then
            total = total + bal
        end
    end
    return total
end

function Ledger:GetSortedBankAccounts()
    local db = self:GetDB()
    local list = {}
    for name, bal in pairs(db.bank or {}) do
        if not FG:IsMe(name) and (bal or 0) ~= 0 then
            table.insert(list, { name = name, balance = bal })
        end
    end
    table.sort(list, function(a, b)
        if a.balance ~= b.balance then
            return a.balance > b.balance
        end
        return a.name < b.name
    end)
    return list
end

---------------------------------------------------------------------
-- Persisted Session Deduplication (Prevents Double-Counting on /reload)
---------------------------------------------------------------------
function Ledger:HasRecordedSession(sessionId)
    if not sessionId or sessionId == 0 then return false end
    local db = self:GetDB()
    return (db.recordedSessions and db.recordedSessions[tostring(sessionId)]) and true or false
end

function Ledger:MarkSessionRecorded(sessionId)
    if not sessionId or sessionId == 0 then return end
    local db = self:GetDB()
    db.recordedSessions = db.recordedSessions or {}
    db.recordedOrder = db.recordedOrder or {}
    local k = tostring(sessionId)
    if not db.recordedSessions[k] then
        db.recordedSessions[k] = true
        table.insert(db.recordedOrder, k)
        while #db.recordedOrder > MAX_RECORDED_SESSIONS do
            local oldest = table.remove(db.recordedOrder, 1)
            if oldest then db.recordedSessions[oldest] = nil end
        end
    end
end

---------------------------------------------------------------------
-- Head-to-Head Player Records & Owed Tabs
---------------------------------------------------------------------
function Ledger:GetOrCreatePlayer(fullName)
    local norm = FG:NormalizeName(fullName)
    if not norm or FG:IsMe(norm) then return nil end

    local db = self:GetDB()
    db.players = db.players or {}
    local rec = db.players[norm]
    if not rec then
        rec = {
            name = norm,
            games = 0,
            wins = 0,
            losses = 0,
            ties = 0,
            netCopper = 0,
            owedCopper = 0, -- > 0: they owe you; < 0: you owe them
            lastPlayed = 0,
        }
        db.players[norm] = rec
    end
    return rec
end

function Ledger:AdjustOwed(fullName, deltaCopper, note)
    local rec = self:GetOrCreatePlayer(fullName)
    if not rec then return end
    deltaCopper = math.floor(tonumber(deltaCopper) or 0)
    if deltaCopper == 0 then return end
    rec.owedCopper = (rec.owedCopper or 0) + deltaCopper
    self:LogJournal("ADJUST", rec.name, deltaCopper, 0, note or "Tab adjustment")
    FG:FireCallback("LEDGER_UPDATED")
end

function Ledger:ClearOwed(fullName)
    local rec = self:GetOrCreatePlayer(fullName)
    if not rec then return end
    local prev = rec.owedCopper or 0
    if prev ~= 0 then
        self:LogJournal("ADJUST", rec.name, -prev, 0, "Manual clear of owed tab")
    end
    rec.owedCopper = 0
    FG:FireCallback("LEDGER_UPDATED")
end

function Ledger:GetOwedBalance(fullName)
    local norm = FG:NormalizeName(fullName)
    if not norm then return 0 end
    local db = self:GetDB()
    if not db or not db.players or not db.players[norm] then return 0 end
    return db.players[norm].owedCopper or 0
end

function Ledger:AddHistoryEntry(entry)
    local db = self:GetDB()
    db.history = db.history or {}
    table.insert(db.history, 1, entry)
    while #db.history > MAX_HISTORY do
        table.remove(db.history)
    end
end

function Ledger:UpdateGlobalSummary(gameId, netCopper)
    local db = self:GetDB()
    db.games = db.games or {}
    local gs = db.games[gameId]
    if not gs then
        gs = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 }
        db.games[gameId] = gs
    end
    gs.played = (gs.played or 0) + 1
    gs.netCopper = (gs.netCopper or 0) + netCopper
    if netCopper > 0 then
        gs.wins = (gs.wins or 0) + 1
    elseif netCopper < 0 then
        gs.losses = (gs.losses or 0) + 1
    else
        gs.ties = (gs.ties or 0) + 1
    end

    local sum = db.summary
    if netCopper > 0 then
        sum.totalWonCopper = (sum.totalWonCopper or 0) + netCopper
        if netCopper > (sum.biggestWinCopper or 0) then
            sum.biggestWinCopper = netCopper
        end
    elseif netCopper < 0 then
        local lossAbs = math.abs(netCopper)
        sum.totalLostCopper = (sum.totalLostCopper or 0) + lossAbs
        if lossAbs > (sum.biggestLossCopper or 0) then
            sum.biggestLossCopper = lossAbs
        end
    end
end

function Ledger:RecordSettledSession(state)
    if not state or not state.players or #state.players == 0 then return end
    if state.sessionId and self:HasRecordedSession(state.sessionId) then
        return
    end
    if state.sessionId then
        self:MarkSessionRecorded(state.sessionId)
    end

    local me = FG:GetMyFullName()
    local isHost = (state.host == me)
    local info = FG.GAME_INFO[state.game]
    local isHouseGame = info and info.houseGame
    local now = (time and time()) or 0

    local myEntry = nil
    for i = 1, #state.players do
        if state.players[i].name == me then
            myEntry = state.players[i]
            break
        end
    end

    if isHouseGame then
        if isHost then
            local totalHouseNet = 0
            local oppNames = {}
            for i = 1, #state.players do
                local p = state.players[i]
                if not FG:IsMe(p.name) then
                    local houseNetVsP = -(p.net or 0)
                    totalHouseNet = totalHouseNet + houseNetVsP
                    table.insert(oppNames, FG:ShortName(p.name))

                    local rec = self:GetOrCreatePlayer(p.name)
                    if rec then
                        rec.games = rec.games + 1
                        rec.netCopper = rec.netCopper + houseNetVsP
                        rec.lastPlayed = now
                        if houseNetVsP > 0 then
                            rec.wins = rec.wins + 1
                        elseif houseNetVsP < 0 then
                            rec.losses = rec.losses + 1
                        else
                            rec.ties = rec.ties + 1
                        end
                    end
                end
            end

            if #oppNames > 0 then
                self:UpdateGlobalSummary(state.game, totalHouseNet)
                self:AddHistoryEntry({
                    ts = now,
                    game = state.game,
                    host = state.host,
                    opponent = table.concat(oppNames, ", "),
                    betCopper = state.betCopper,
                    netCopper = totalHouseNet,
                    result = (totalHouseNet > 0 and "HOUSE WIN") or (totalHouseNet < 0 and "HOUSE LOSS") or "EVEN",
                    detail = "Hosted vs " .. #oppNames .. " player(s)",
                })
            end
        elseif myEntry then
            local net = myEntry.net or 0
            local rec = self:GetOrCreatePlayer(state.host)
            if rec then
                rec.games = rec.games + 1
                rec.netCopper = rec.netCopper + net
                rec.lastPlayed = now
                if net > 0 then
                    rec.wins = rec.wins + 1
                elseif net < 0 then
                    rec.losses = rec.losses + 1
                else
                    rec.ties = rec.ties + 1
                end
            end

            self:UpdateGlobalSummary(state.game, net)
            self:AddHistoryEntry({
                ts = now,
                game = state.game,
                host = state.host,
                opponent = FG:ShortName(state.host) .. " (Host)",
                betCopper = myEntry.bet or state.betCopper,
                netCopper = net,
                result = myEntry.resultText or (net > 0 and "WIN" or (net < 0 and "LOSE" or "PUSH")),
                detail = "Host: " .. FG:ShortName(state.host),
            })
        end
    else
        -- PvP Pot games (Poker, High Roll, Deathroll, Battle Arena)
        local rakeCopper = state.rakeCopper or 0
        if isHost and not myEntry and rakeCopper > 0 then
            -- Host dealt (e.g. Dealer-Only Poker) and collected transparent rake
            self:UpdateGlobalSummary(state.game, rakeCopper)
            self:AddHistoryEntry({
                ts = now,
                game = state.game,
                host = state.host,
                opponent = #state.players .. " player pot",
                betCopper = state.betCopper,
                netCopper = rakeCopper,
                result = "HOST RAKE (" .. (state.pvpRakePct or 0) .. "%)",
                detail = "Pot: " .. FG:FormatMoneyPlain(state.potCopper or 0),
            })
        elseif myEntry then
            local net = (myEntry.net or 0) + (isHost and rakeCopper or 0)
            local winners, losers = {}, {}
            for i = 1, #state.players do
                local p = state.players[i]
                if not FG:IsMe(p.name) then
                    if (p.net or 0) > 0 then
                        table.insert(winners, p)
                    elseif (p.net or 0) < 0 then
                        table.insert(losers, p)
                    end
                end
            end

            if net > 0 and #losers > 0 then
                local share = math.floor(net / #losers)
                for i = 1, #losers do
                    local rec = self:GetOrCreatePlayer(losers[i].name)
                    if rec then
                        rec.games = rec.games + 1
                        rec.wins = rec.wins + 1
                        rec.netCopper = rec.netCopper + share
                        rec.lastPlayed = now
                    end
                end
            elseif net < 0 and #winners > 0 then
                local share = math.floor(math.abs(net) / #winners)
                for i = 1, #winners do
                    local rec = self:GetOrCreatePlayer(winners[i].name)
                    if rec then
                        rec.games = rec.games + 1
                        rec.losses = rec.losses + 1
                        rec.netCopper = rec.netCopper - share
                        rec.lastPlayed = now
                    end
                end
            else
                for i = 1, #state.players do
                    local p = state.players[i]
                    if not FG:IsMe(p.name) then
                        local rec = self:GetOrCreatePlayer(p.name)
                        if rec then
                            rec.games = rec.games + 1
                            rec.ties = rec.ties + 1
                            rec.lastPlayed = now
                        end
                    end
                end
            end

            self:UpdateGlobalSummary(state.game, net)
            local oppCount = math.max(0, #state.players - 1)
            self:AddHistoryEntry({
                ts = now,
                game = state.game,
                host = state.host,
                opponent = oppCount .. " player pot",
                betCopper = myEntry.bet or state.betCopper,
                netCopper = net,
                result = myEntry.resultText or (net > 0 and "WIN" or (net < 0 and "LOSE" or "TIE")),
                detail = "Pot: " .. FG:FormatMoneyPlain(state.potCopper or 0),
            })
        end
    end

    FG:FireCallback("LEDGER_UPDATED")
end

function Ledger:GetSortedPlayers()
    local db = self:GetDB()
    local list = {}
    local seen = {}

    for name, rec in pairs(db.players or {}) do
        seen[name] = true
        table.insert(list, rec)
    end
    -- Also include anyone with a non-zero Table Bank balance even before their first settled game!
    for name, bal in pairs(db.bank or {}) do
        if not seen[name] and not FG:IsMe(name) and (bal or 0) ~= 0 then
            table.insert(list, {
                name = name,
                games = 0, wins = 0, losses = 0, ties = 0,
                netCopper = 0, owedCopper = 0, lastPlayed = 0,
            })
        end
    end

    table.sort(list, function(a, b)
        local aBal = math.abs(self:GetBankBalance(a.name)) + math.abs(a.owedCopper or 0)
        local bBal = math.abs(self:GetBankBalance(b.name)) + math.abs(b.owedCopper or 0)
        if (aBal > 0) ~= (bBal > 0) then return aBal > 0 end
        if (a.games or 0) ~= (b.games or 0) then
            return (a.games or 0) > (b.games or 0)
        end
        return (a.netCopper or 0) > (b.netCopper or 0)
    end)
    return list
end

function Ledger:ResetAll()
    local db = self:GetDB()
    -- Preserve any players with non-zero owed tabs AND preserve ALL Table Bank escrow stacks!
    local keptPlayers = {}
    local preservedCount = 0
    for name, rec in pairs(db.players or {}) do
        if (rec.owedCopper or 0) ~= 0 then
            keptPlayers[name] = {
                name = name,
                games = 0, wins = 0, losses = 0, ties = 0,
                netCopper = 0,
                owedCopper = rec.owedCopper,
                lastPlayed = rec.lastPlayed or 0,
            }
            preservedCount = preservedCount + 1
        end
    end

    db.players = keptPlayers
    db.history = {}
    db.games = {
        BLACKJACK = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        POKER     = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        DICE      = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        DEATHROLL = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        SLOTS     = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        BATTLE    = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
    }
    db.summary = {
        totalWonCopper = 0,
        totalLostCopper = 0,
        biggestWinCopper = 0,
        biggestLossCopper = 0,
    }
    local bankLiab = self:GetTotalBankLiability()
    if bankLiab > 0 or preservedCount > 0 then
        FG:Print("W/L stats & history reset. Active Table Bank (" .. FG:FormatMoney(bankLiab) .. ") and unpaid tabs were safely preserved!")
    else
        FG:Print("Ledger and statistics have been reset.")
    end
    FG:FireCallback("LEDGER_UPDATED")
end
