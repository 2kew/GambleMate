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
    self._lastGuildBroadcast = 0
    self._simGuildCache = nil

    if FG.Comm then
        FG.Comm:RegisterHandler("GUILD_REQ", function(sender)
            if FG:IsMe(sender) then return end
            -- Small random jitter (0.3s - 1.6s) so large guilds never spike addon traffic simultaneously
            FG:After(0.3 + math.random() * 1.3, function()
                self:BroadcastMyGuildStats(false)
            end)
        end)

        FG.Comm:RegisterHandler("GUILD_STAT", function(sender, payload)
            self:OnReceiveGuildStat(sender, payload)
        end)
    end

    -- Auto-sync once shortly after login if in a guild
    FG:After(4.0, function()
        if not FG.simMode and IsInGuild and IsInGuild() then
            self:RequestGuildSync(true)
            self:BroadcastMyGuildStats(true)
        end
    end)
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
    if not norm or (FG:IsMe(norm) and not (FG.simMode and FG.simAsPlayer)) then return 0 end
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
    local allowMe = (FG.simMode and FG.simAsPlayer)
    local total = 0
    for name, bal in pairs(db.bank or {}) do
        if (allowMe or not FG:IsMe(name)) and (bal or 0) > 0 then
            total = total + bal
        end
    end
    return total
end

function Ledger:GetSortedBankAccounts()
    local db = self:GetDB()
    local allowMe = (FG.simMode and FG.simAsPlayer)
    local list = {}
    for name, bal in pairs(db.bank or {}) do
        if (allowMe or not FG:IsMe(name)) and (bal or 0) ~= 0 then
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
local function RecordedSessionKey(sessionId, host, tableId)
    if host and tableId then
        return host .. ":" .. tostring(tableId) .. ":" .. tostring(sessionId)
    end
    return tostring(sessionId)
end

function Ledger:HasRecordedSession(sessionId, host, tableId)
    if not sessionId or sessionId == 0 then return false end
    local db = self:GetDB()
    if db.recordedSessions and (db.recordedSessions[tostring(sessionId)]
        or db.recordedSessions[RecordedSessionKey(sessionId, host, tableId)]) then
        return true
    end
    if not host or not tableId then
        -- A legacy caller has only the round ID.
        local suffix = ":" .. tostring(sessionId)
        for _, key in ipairs(db.recordedOrder or {}) do
            if tostring(key):sub(-#suffix) == suffix then return true end
        end
    end
    return false
end

function Ledger:MarkSessionRecorded(sessionId, host, tableId)
    if not sessionId or sessionId == 0 then return end
    local db = self:GetDB()
    db.recordedSessions = db.recordedSessions or {}
    db.recordedOrder = db.recordedOrder or {}
    local k = RecordedSessionKey(sessionId, host, tableId)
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
    self:BroadcastMyGuildStats(true)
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
    self:BroadcastMyGuildStats(true)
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
    if state.sessionId and self:HasRecordedSession(state.sessionId, state.host, state.tableId) then
        return
    end
    if state.sessionId then
        self:MarkSessionRecorded(state.sessionId, state.host, state.tableId)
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
    self:BroadcastMyGuildStats(true)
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
        TUG       = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        BATTLE    = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        RACE      = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        DICE      = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        DEATHROLL = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        POKER     = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        BLACKJACK = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        SLOTS     = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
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
    self:BroadcastMyGuildStats(true)
end

---------------------------------------------------------------------
-- Profit / Loss Equity Curve & Cross-Guild Ledger Sync
---------------------------------------------------------------------
function Ledger:GetLocalProfitCurve(maxPoints)
    local db = self:GetDB()
    local hist = (db and db.history) or {}
    local limit = maxPoints or 24
    -- History is stored newest-first; walk oldest-to-newest to compute cumulative P/L curve
    local allPts = { 0 }
    local cum = 0
    local metadata = { { round = 0 } }
    for i = #hist, 1, -1 do
        cum = cum + (tonumber(hist[i].netCopper) or 0)
        table.insert(allPts, cum)
        metadata[#allPts] = { round = #hist - i + 1, game = hist[i].game, ts = hist[i].ts, net = hist[i].netCopper }
    end
    if #allPts <= limit then
        return allPts, metadata
    end
    -- Downsample evenly while preserving start (0) and exact latest net value
    local out = { allPts[1] }
    local sampled = { metadata[1] }
    local span = #allPts - 1
    for k = 1, limit - 2 do
        local idx = math.floor(1 + (k / (limit - 1)) * span + 0.5)
        table.insert(out, allPts[math.max(1, math.min(#allPts, idx))])
        table.insert(sampled, metadata[idx])
    end
    table.insert(out, allPts[#allPts])
    table.insert(sampled, metadata[#metadata])
    return out, sampled
end

function Ledger:BuildMyGuildProfile()
    local db = self:GetDB()
    local sum = (db and db.summary) or {}
    local games = (db and db.games) or {}
    local cls
    if UnitClass then
        local _, classToken = UnitClass("player")
        cls = FG:Readable(classToken)
    end
    local played, wins, losses, ties = 0, 0, 0, 0
    local byGame = {}
    for _, gid in ipairs(FG.GAME_ORDER) do
        local g = games[gid] or { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 }
        byGame[gid] = {
            played = g.played or 0,
            wins = g.wins or 0,
            losses = g.losses or 0,
            ties = g.ties or 0,
            netCopper = g.netCopper or 0,
        }
        played = played + (g.played or 0)
        wins = wins + (g.wins or 0)
        losses = losses + (g.losses or 0)
        ties = ties + (g.ties or 0)
    end
    local totalWon = sum.totalWonCopper or 0
    local totalLost = sum.totalLostCopper or 0
    local curve, rounds = self:GetLocalProfitCurve(24)
    return {
        name = FG:GetMyFullName(),
        class = cls or "WARRIOR",
        played = played,
        wins = wins,
        losses = losses,
        ties = ties,
        totalWonCopper = totalWon,
        totalLostCopper = totalLost,
        netCopper = totalWon - totalLost,
        biggestWinCopper = sum.biggestWinCopper or 0,
        biggestLossCopper = sum.biggestLossCopper or 0,
        byGame = byGame,
        curve = curve, rounds = rounds,
        lastSeen = (time and time()) or 0,
        online = true,
        isMe = true,
    }
end

function Ledger:SerializeGuildProfile(prof)
    if not prof then return "" end
    local gParts = {}
    for _, gid in ipairs(FG.GAME_ORDER) do
        local g = (prof.byGame and prof.byGame[gid]) or {}
        if (g.played or 0) > 0 or (g.netCopper or 0) ~= 0 then
            table.insert(gParts, table.concat({
                gid,
                tostring(g.played or 0),
                tostring(g.wins or 0),
                tostring(g.losses or 0),
                tostring(g.ties or 0),
                tostring(g.netCopper or 0),
            }, ","))
        end
    end
    local cParts = {}
    for i = 1, #(prof.curve or {}) do
        cParts[i] = tostring(math.floor(tonumber(prof.curve[i]) or 0))
    end
    local meta = {}
    for i, point in ipairs(prof.rounds or {}) do
        meta[i] = table.concat({ point.round or 0, point.game or "", point.ts or 0, point.net or 0 }, ",")
    end
    return table.concat({
        FG.VERSION or "2.2",
        tostring(prof.class or "WARRIOR"),
        tostring(prof.played or 0),
        tostring(prof.wins or 0),
        tostring(prof.losses or 0),
        tostring(prof.ties or 0),
        tostring(prof.totalWonCopper or 0),
        tostring(prof.totalLostCopper or 0),
        tostring(prof.biggestWinCopper or 0),
        tostring(prof.biggestLossCopper or 0),
        table.concat(gParts, "~"),
        table.concat(cParts, ","),
        table.concat(meta, "~"),
    }, "|")
end

function Ledger:DeserializeGuildProfile(senderName, payload)
    local parts = FG:Split(tostring(payload or ""), "|")
    if #parts < 12 then return nil end
    local norm = FG:NormalizeName(senderName)
    if not norm then return nil end

    local totalWon = tonumber(parts[7]) or 0
    local totalLost = tonumber(parts[8]) or 0
    local byGame = {}
    if parts[11] and parts[11] ~= "" then
        local rows = FG:Split(parts[11], "~")
        for i = 1, #rows do
            local f = FG:Split(rows[i], ",")
            if #f >= 6 and f[1] ~= "" then
                byGame[f[1]] = {
                    played = tonumber(f[2]) or 0,
                    wins = tonumber(f[3]) or 0,
                    losses = tonumber(f[4]) or 0,
                    ties = tonumber(f[5]) or 0,
                    netCopper = tonumber(f[6]) or 0,
                }
            end
        end
    end
    local curve = {}
    if parts[12] and parts[12] ~= "" then
        local pts = FG:Split(parts[12], ",")
        for i = 1, math.min(28, #pts) do
            table.insert(curve, tonumber(pts[i]) or 0)
        end
    end
    if #curve == 0 then curve = { 0, totalWon - totalLost } end
    local rounds = {}
    for i, raw in ipairs(FG:Split(parts[13] or "", "~")) do
        local f = FG:Split(raw, ",")
        if i <= #curve and tonumber(f[1]) then
            rounds[i] = { round = tonumber(f[1]), game = f[2], ts = tonumber(f[3]), net = tonumber(f[4]) }
        end
    end

    return {
        name = norm,
        version = parts[1] or "?",
        class = parts[2] or "WARRIOR",
        played = tonumber(parts[3]) or 0,
        wins = tonumber(parts[4]) or 0,
        losses = tonumber(parts[5]) or 0,
        ties = tonumber(parts[6]) or 0,
        totalWonCopper = totalWon,
        totalLostCopper = totalLost,
        netCopper = totalWon - totalLost,
        biggestWinCopper = tonumber(parts[9]) or 0,
        biggestLossCopper = tonumber(parts[10]) or 0,
        byGame = byGame,
        curve = curve,
        rounds = rounds,
        lastSeen = (time and time()) or 0,
        online = true,
    }
end

function Ledger:GetGuildRosterStore()
    if not FG.db then FG:InitDB() end
    local guild = GetGuildInfo and GetGuildInfo("player")
    if not guild then return {} end
    local guildKey = FG:GetRealmNameSafe() .. ":" .. guild
    FG.db.guildRosters = FG.db.guildRosters or {}
    FG.db.guildRosters[guildKey] = FG.db.guildRosters[guildKey] or {}
    return FG.db.guildRosters[guildKey]
end

function Ledger:OnReceiveGuildStat(sender, payload)
    if FG.simMode then return end
    local norm = FG:NormalizeName(sender)
    if not norm or FG:IsMe(norm) then return end
    local prof = self:DeserializeGuildProfile(norm, payload)
    if not prof then return end
    local store = self:GetGuildRosterStore()
    store[norm] = prof
    FG:FireCallback("GUILD_LEDGER_UPDATED")
end

function Ledger:BroadcastMyGuildStats(force)
    if FG.simMode then return false end
    if not (IsInGuild and IsInGuild()) or not FG.Comm then return false end
    local now = GetTime and GetTime() or 0
    if not force and (now - (self._lastGuildBroadcast or 0)) < 15 then
        return false
    end
    self._lastGuildBroadcast = now
    local prof = self:BuildMyGuildProfile()
    return FG.Comm:SendGuild("GUILD_STAT", self:SerializeGuildProfile(prof))
end

function Ledger:RequestGuildSync(silent)
    if FG.simMode then
        self._simGuildCache = nil
        if not silent then
            FG:Print(FG.COLORS.PURPLE .. "[SIM GUILD]|r Synced simulated guild leaderboard & profit curves!")
        end
        FG:FireCallback("GUILD_LEDGER_UPDATED")
        return true
    end
    if not (IsInGuild and IsInGuild()) then
        if not silent then FG:PrintError("You are not currently in a Guild.") end
        return false
    end
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
    FG.Comm:SendGuild("GUILD_REQ", FG.VERSION or "2.2")
    self:BroadcastMyGuildStats(true)
    if not silent then
        FG:Print("Synced Gamble Mate Ledger with online guildmates...")
    end
    return true
end

function Ledger:GetSimGuildProfiles()
    if self._simGuildCache and #self._simGuildCache > 0 then
        return self._simGuildCache
    end
    local out = {}
    local bots = FG.SIM_BOTS or {}
    for i = 1, math.min(14, #bots) do
        local b = bots[i]
        -- Deterministic realistic guildmate career profile + 18-point P/L equity curve!
        local seed = 0
        for c = 1, #b.fullName do seed = (seed * 33 + string.byte(b.fullName, c)) % 99991 end
        local bias = ((seed % 11) - 5) * 18000 -- Ranges from lucky winners to unlucky whales
        local curve = { 0 }
        local cum, won, lost, bestW, worstL, wins, losses, ties = 0, 0, 0, 0, 0, 0, 0, 0
        local byGame = {}
        for _, gid in ipairs(FG.GAME_ORDER) do
            byGame[gid] = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 }
        end
        for r = 1, 16 do
            seed = (seed * 1103515245 + 12345) % 2147483647
            local gid = FG.GAME_ORDER[(seed % #FG.GAME_ORDER) + 1]
            local g = byGame[gid]
            local swing = ((seed % 9) - 4) * 50000 + bias
            swing = math.floor(swing / 10000) * 10000
            if swing == 0 then swing = 100000 end
            cum = cum + swing
            table.insert(curve, cum)
            g.played = g.played + 1
            g.netCopper = g.netCopper + swing
            if swing > 0 then
                wins = wins + 1; g.wins = g.wins + 1
                won = won + swing
                if swing > bestW then bestW = swing end
            else
                losses = losses + 1; g.losses = g.losses + 1
                lost = lost + math.abs(swing)
                if math.abs(swing) > worstL then worstL = math.abs(swing) end
            end
        end
        table.insert(out, {
            name = b.fullName,
            class = b.class or "WARRIOR",
            played = wins + losses + ties,
            wins = wins,
            losses = losses,
            ties = ties,
            totalWonCopper = won,
            totalLostCopper = lost,
            netCopper = won - lost,
            biggestWinCopper = bestW,
            biggestLossCopper = worstL,
            byGame = byGame,
            curve = curve,
            lastSeen = (time and time()) or 0,
            online = (i <= 10),
        })
    end
    self._simGuildCache = out
    return out
end

function Ledger:GetSortedGuildLeaderboard()
    local list = {}
    local myProf = self:BuildMyGuildProfile()
    table.insert(list, myProf)

    if FG.simMode then
        local simList = self:GetSimGuildProfiles()
        for i = 1, #simList do
            table.insert(list, simList[i])
        end
    elseif IsInGuild and IsInGuild() then
        -- Build live online lookup from WoW guild roster
        local onlineMap = {}
        local nGuild = (GetNumGuildMembers and GetNumGuildMembers()) or 0
        local complete = nGuild > 0
        for i = 1, nGuild do
            local gName, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(i)
            if gName then
                local norm = FG:NormalizeName(gName)
                if norm then onlineMap[norm] = isOnline and true or false else complete = false end
            else complete = false
            end
        end
        local store = self:GetGuildRosterStore()
        for nm, rec in pairs(store) do
            if complete and onlineMap[nm] == nil then
                store[nm] = nil
            elseif not FG:IsMe(nm) then
                rec.online = onlineMap[nm] and true or false
                table.insert(list, rec)
            end
        end
    end

    table.sort(list, function(a, b)
        if (a.netCopper or 0) ~= (b.netCopper or 0) then
            return (a.netCopper or 0) > (b.netCopper or 0)
        end
        if (a.wins or 0) ~= (b.wins or 0) then
            return (a.wins or 0) > (b.wins or 0)
        end
        return (a.name or "") < (b.name or "")
    end)
    return list
end
