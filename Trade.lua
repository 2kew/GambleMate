-- Gamble Mate v2.0: Explicit Trade Intents, Table Bank Reconciliation, & 1.60.1 Verified Auto-Fill
-- Trade acceptance is always manual. Verify actual copper before recording a transfer.
-- ignores item trades so ordinary raid trades never corrupt gambling balances.
local ADDON_NAME, FG = ...

local Trade = {}
FG.Trade = Trade

Trade.active = nil
Trade.closedSnapshot = nil
Trade.banner = nil
Trade._intent = nil -- { role, partner, amount, ts }
Trade._tradeSeq = 0
Trade._overlapQueue = {}
Trade._ambiguousReservations = {}
Trade._recentAcceptedCloseUntil = 0
Trade._unresolvedAmbiguous = nil

local INTENT_TTL = 60
local SNAPSHOT_TTL = 10

local function IsCashout(role)
    return role == "CASHOUT" or role == "HOST_CASHOUT"
end

-- The final (1,1) update can be skipped when the partner accepts last.
local function HasAcceptance(s)
    return s and (s.bothAccepted or s.localAccepted) or false
end

local function SyncLobbyReservationState()
    local G = FG.Games
    if G and G:IsAuthority() and G:HasActiveSession() and G.state.phase == FG.PHASE.LOBBY then
        G:RefreshPlayerBanks()
        G:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
    end
end

-- Retail can return secret values, which raise an error when compared or joined.
local function IsSecret(value)
    return issecretvalue and issecretvalue(value) or false
end

-- The recipient label is no fallback: it hides or shortens the realm, so it
-- can name a different player. An unknown partner is never recorded.
local function GetTradePartnerFullName()
    local name, realm = UnitName("NPC")
    if IsSecret(name) or IsSecret(realm) then return nil end
    if name and name ~= "" and name ~= UNKNOWNOBJECT then
        name = name:match("^%s*(.-)%s*$") or name
        if realm and realm ~= "" then
            return FG:NormalizeName(name .. "-" .. (realm:gsub("[%s%-]", "")))
        end
        return FG:NormalizeName(name)
    end
    return nil
end

-- An item the client has not cached yet has no name, so its icon or ID counts too.
local function HasTradedItem(getInfo, idIndex)
    if not getInfo then return false end
    for i = 1, 7 do
        local name, texture = getInfo(i)
        local itemID = select(idIndex, getInfo(i))
        if name or (texture and texture ~= "" and texture ~= 0) or (tonumber(itemID) or 0) > 0 then return true end
    end
    return false
end

local function HasAnyTradedItems()
    return HasTradedItem(GetTradePlayerItemInfo, 8) or HasTradedItem(GetTradeTargetItemInfo, 7)
end

-- A client that refuses the money call shows the player an error every time, so
-- remember the refusal for this build. The game may allow a button click where
-- it refuses the automatic fill, so the two are remembered separately.
local function ClientBuild()
    local version, build = nil, nil
    if GetBuildInfo then version, build = GetBuildInfo() end
    return tostring(version) .. "." .. tostring(build)
end

local function IsFillBlocked(clicked)
    local build = ClientBuild()
    return FG:GetSetting("tradeFillBlockedBuild") == build
        or (not clicked and FG:GetSetting("tradeAutoFillBlockedBuild") == build)
end

-- Verify the read-back. It can lag, so PLAYER_TRADE_MONEY checks the amount again.
local function TrySetTradeCopper(copper, clicked)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then return false, "ZERO" end

    local myMoney = GetMoney and GetMoney() or 0
    if copper > myMoney then
        FG:PrintError("Not enough gold to offer " .. FG:FormatMoney(copper) .. " (you have " .. FG:FormatMoney(myMoney) .. ").")
        return false, "NO_GOLD"
    end

    if IsFillBlocked(clicked) then return false, "BLOCKED" end

    -- Current clients forbid addons this frame. Touching it taints its fields,
    -- which can then block the gold the player types by hand.
    local input = TradePlayerInputMoneyFrame
    if input and MoneyInputFrame_SetCopper and not (input.IsForbidden and input:IsForbidden()) then
        pcall(MoneyInputFrame_SetCopper, input, copper)
    end
    Trade._filling = clicked and "CLICK" or "AUTO"
    if SetTradeMoney then
        pcall(SetTradeMoney, copper)
    elseif C_TradeInfo and C_TradeInfo.SetTradeMoney then
        pcall(C_TradeInfo.SetTradeMoney, copper)
    end
    Trade._filling = nil

    local actual = (GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
    return (actual == copper), (actual == copper) and "OK" or "RESTRICTED"
end

function Trade:SetIntent(role, partner, amount)
    local G = FG.Games
    local tableId = G and G:HasActiveSession() and G.state.tableId or 0
    if role == "CASHOUT" and G and G:HasActiveSession() and not G:IsHost() and FG:SamePlayer(partner, G.state.host) then
        role = "WITHDRAW"
    end
    self._intent = {
        role = role,
        tableId = tableId,
        partner = partner and FG:NormalizeName(partner) or nil,
        amount = math.floor(tonumber(amount) or 0),
        ts = GetTime and GetTime() or 0,
    }
end

function Trade:GetValidIntent(partner)
    if not self._intent then return nil end
    local now = GetTime and GetTime() or 0
    if (now - (self._intent.ts or 0)) > INTENT_TTL then
        self._intent = nil
        return nil
    end
    if not partner or self._intent.partner ~= partner then
        return nil
    end
    return self._intent
end

function Trade:Init()
    self.frame = CreateFrame("Frame", "GambleMateTradeFrame")
    self.frame:RegisterEvent("TRADE_SHOW")
    self.frame:RegisterEvent("TRADE_MONEY_CHANGED") -- the partner's gold
    self.frame:RegisterEvent("PLAYER_TRADE_MONEY") -- the player's own gold
    self.frame:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED")
    self.frame:RegisterEvent("TRADE_TARGET_ITEM_CHANGED")
    self.frame:RegisterEvent("TRADE_ACCEPT_UPDATE")
    self.frame:RegisterEvent("TRADE_CLOSED")
    self.frame:RegisterEvent("UI_INFO_MESSAGE")
    self.frame:RegisterEvent("ADDON_ACTION_BLOCKED")
    self.frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")

    self.frame:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "TRADE_SHOW" then
            self:OnTradeShow()
        elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_TARGET_ITEM_CHANGED" then
            self:SnapshotTradeMoney(event)
        elseif event == "PLAYER_TRADE_MONEY" then
            self:SnapshotTradeMoney(event)
            self:RefreshFillBanner()
        elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
            if arg1 == ADDON_NAME and self._filling then self:OnFillBlocked(self._filling == "CLICK") end
        elseif event == "TRADE_ACCEPT_UPDATE" then
            local s = self.active
            if not s or s.cancelled or s.ambiguous then return end
            local mine = arg1 == 1 or arg1 == true
            if mine and (arg2 == 1 or arg2 == true) then
                self:SnapshotTradeMoney(event)
                s.bothAccepted, s.localAccepted = true, true
                if s._cancelCandidate then
                    local prior = s._cancelCandidate
                    prior.cancelled = true
                    s._cancelCandidate = nil
                    if IsCashout(prior.role) then SyncLobbyReservationState() end
                end
            else
                local revoked = s.bothAccepted or (s.localAccepted and not mine)
                s.bothAccepted, s.localAccepted = false, mine
                self:SnapshotTradeMoney(revoked and "TRADE_ACCEPT_REVOKED" or event)
            end
        elseif event == "TRADE_CLOSED" then
            self:OnTradeClosed()
        elseif event == "UI_INFO_MESSAGE" then
            local msg = arg2 or arg1
            if IsSecret(msg) then return end
            if msg == "Trade complete." or (msg and msg == ERR_TRADE_COMPLETE) then
                self:OnTradeComplete()
            elseif msg == "Trade cancelled." or (msg and msg == ERR_TRADE_CANCELLED) then
                self:OnTradeCancelled()
            end
        end
    end)

    self:CreateTradeBanner()
end

---------------------------------------------------------------------
-- Attached Modern Trade Banner on Blizzard's TradeFrame ("Obsidian & Gilt")
---------------------------------------------------------------------
local ROLE_META = {
    DEPOSIT       = { tag = "TABLE BANK DEPOSIT", colorKey = "emerald" },
    CASHOUT       = { tag = "CASH OUT",           colorKey = "gold"    },
    HOST_CASHOUT  = { tag = "HOST BOOK CASH OUT", colorKey = "gold"    },
    HOST_COLLECT  = { tag = "HOST BOOK COLLECT",  colorKey = "emerald" },
    WITHDRAW      = { tag = "RECEIVING CASH OUT", colorKey = "gold" },
    LEDGER_SETTLE = { tag = "SETTLE TAB",         colorKey = "azure"   },
    BANK_TRADE    = { tag = "TABLE BANK",         colorKey = "gold"    },
}

function Trade:CreateTradeBanner()
    if not TradeFrame then return end
    local T = FG.Theme
    local banner = CreateFrame("Frame", "GambleMateTradeBanner", TradeFrame)
    local w = math.min(math.max(336, (TradeFrame:GetWidth() or 344) - 16), 360)
    banner:SetSize(w, 64)
    banner:SetPoint("BOTTOM", TradeFrame, "TOP", 0, 4)
    banner:SetFrameStrata("DIALOG")
    banner:EnableMouse(true)

    T:Shadow(banner, 5)
    local bg = T:Fill(banner, T.C.bg2, "BACKGROUND", -5, 1)
    T:Gradient(bg, "VERTICAL", T.C.bg2, T.C.bg3Top)
    T:Border(banner, { 1, 1, 1, 0.14 }, 1, 1)
    T:Shine(banner)

    local accent = banner:CreateTexture(nil, "ARTWORK")
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    accent:SetPoint("TOPLEFT", banner, "TOPLEFT", 1, -2)
    accent:SetPoint("BOTTOMLEFT", banner, "BOTTOMLEFT", 1, 2)
    accent:SetWidth(3)
    banner._accent = accent

    local med = T:Medallion(banner, 30, FG.ICONS.COIN)
    med:SetPoint("LEFT", banner, "LEFT", 12, 0)
    T:AttachTooltip(med, "Gamble Mate Trade Helper", "Gamble Mate never accepts trades for you. Review the gold, then click Trade.", "ANCHOR_TOP")

    local eyebrow = banner:CreateFontString(nil, "OVERLAY")
    eyebrow:SetFontObject(T.F.label)
    eyebrow:SetPoint("TOPLEFT", banner, "TOPLEFT", 50, -9)
    eyebrow:SetPoint("RIGHT", banner, "RIGHT", -92, 0)
    eyebrow:SetJustifyH("LEFT")
    eyebrow:SetWordWrap(false)
    banner.eyebrow = eyebrow

    local mainTxt = banner:CreateFontString(nil, "OVERLAY")
    mainTxt:SetFontObject(T.F.body)
    mainTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
    mainTxt:SetPoint("TOPLEFT", banner, "TOPLEFT", 50, -23)
    mainTxt:SetPoint("RIGHT", banner, "RIGHT", -92, 0)
    mainTxt:SetJustifyH("LEFT")
    mainTxt:SetWordWrap(false)
    banner.text = mainTxt

    local statusTxt = banner:CreateFontString(nil, "OVERLAY")
    statusTxt:SetFontObject(T.F.small)
    statusTxt:SetPoint("TOPLEFT", banner, "TOPLEFT", 50, -42)
    statusTxt:SetPoint("RIGHT", banner, "RIGHT", -92, 0)
    statusTxt:SetJustifyH("LEFT")
    statusTxt:SetWordWrap(false)
    banner.statusTxt = statusTxt

    local fillBtn = T:Button(banner, "gold", "S", "Fill", { width = 76, height = 24 })
    fillBtn:SetPoint("RIGHT", banner, "RIGHT", -10, 0)
    fillBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if self.active and self.active.role == "BANK_TRADE" then
            self:ConfirmBankTrade()
            return
        end
        if self.active then self:FillTradeCopper(self.active, true) end
    end)
    banner.fillBtn = fillBtn

    banner:Hide()
    self.banner = banner
end

function Trade:PositionBanner()
    if not self.banner or not TradeFrame then return end
    self.banner:ClearAllPoints()
    -- Smart docking: if TradeFrame is very close to the top of the screen, dock below instead!
    local topY = TradeFrame:GetTop() or 0
    local screenH = UIParent and UIParent:GetTop() or 768
    if topY > 0 and (screenH - topY) < 74 then
        self.banner:SetPoint("TOP", TradeFrame, "BOTTOM", 0, -4)
    else
        self.banner:SetPoint("BOTTOM", TradeFrame, "TOP", 0, 4)
    end
end

function Trade:ShowBannerCtx(ctx, status)
    if not self.banner then self:CreateTradeBanner() end
    if not self.banner or not ctx then return end
    local T = FG.Theme
    local meta = ROLE_META[ctx.role] or ROLE_META.BANK_TRADE
    local ac = T.C[meta.colorKey] or T.C.gold

    self:PositionBanner()
    self.banner._accent:SetVertexColor(ac[1], ac[2], ac[3], 1)
    self.banner.eyebrow:SetText("GAMBLE MATE · " .. T:Hex("text2") .. meta.tag .. "|r")
    self.banner.text:SetText(ctx.baseLabel or ctx.label or "")

    if ctx.role == "BANK_TRADE" then
        self.banner.statusTxt:SetText("Optional · confirm gold before trading")
        self.banner.fillBtn:SetVariant("gold")
        self.banner.fillBtn:SetLabel("Bank")
        self.banner.fillBtn:Show()
        self.banner:Show()
        return
    end
    local fillAmt = ctx.autoFillCopper or 0
    local canFill = fillAmt > 0 and not IsFillBlocked(true)
    if status == "FILLED" then
        self.banner.statusTxt:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 1)
        self.banner.statusTxt:SetText("Gold filled — review, then click Trade")
        self.banner.fillBtn:SetVariant("ghost")
        self.banner.fillBtn:SetLabel("Refill")
        self.banner.fillBtn:SetShown(canFill)
    elseif status == "MANUAL" then
        self.banner.statusTxt:SetTextColor(T.C.amberText[1], T.C.amberText[2], T.C.amberText[3], 1)
        self.banner.statusTxt:SetText("Enter " .. FG:FormatMoneyPlain(fillAmt) .. " in your gold box")
        self.banner.fillBtn:SetVariant("gold")
        self.banner.fillBtn:SetLabel("Try Fill")
        self.banner.fillBtn:SetShown(canFill)
    elseif status == "PENDING" and fillAmt > 0 then
        self.banner.statusTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        self.banner.statusTxt:SetText("Filling " .. FG:FormatMoneyPlain(fillAmt) .. " — never auto-accepts")
        self.banner.fillBtn:SetVariant("gold")
        self.banner.fillBtn:SetLabel("Fill")
        self.banner.fillBtn:SetShown(true)
    else
        self.banner.statusTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        self.banner.statusTxt:SetText("Review the amount, then click Trade")
        self.banner.fillBtn:SetShown(false)
    end

    self.banner:Show()
end

function Trade:ShowBanner(msg, showRefill)
    self:ShowBannerCtx({
        role = self.active and self.active.role or "BANK_TRADE",
        label = msg,
        autoFillCopper = showRefill and (self.active and self.active.autoFillCopper or 0) or 0,
    }, showRefill and "PENDING" or "INFO")
end

function Trade:HideBanner()
    if self.banner then self.banner:Hide() end
end

local function SnapshotExpired(s)
    return s.closedAt and (GetTime and GetTime() or 0) - s.closedAt > SNAPSHOT_TTL
end

local function IsCashoutSnapshot(s)
    return s and IsCashout(s.role)
end

local function MarkSnapshotClosed(s, now)
    if s.closedAt then return end
    s.closedAt = now
    if IsCashoutSnapshot(s) and s.confirmed and HasAcceptance(s) then
        -- Update advertised funding even if no further trade event arrives.
        FG:After(SNAPSHOT_TTL + 0.05, function()
            if not s.settled and not s.cancelled and s.confirmed and SnapshotExpired(s) then
                SyncLobbyReservationState()
            end
        end)
    end
end

function Trade:GetReservedCashoutCopper(name, excludeSnap)
    if FG.simMode then return 0 end
    local function Reserved(s, requireAccepted)
        if s and s ~= excludeSnap and not s.cancelled and (not requireAccepted or HasAcceptance(s)) and not SnapshotExpired(s)
            and s.confirmed and not s.settled and not s.wrongPartner and IsCashout(s.role) and FG:SamePlayer(s.partner, name) then
            return s.expectedAmount or 0
        end
        return 0
    end
    local total = Reserved(self.active, false) + Reserved(self.closedSnapshot, true)
    if self.active then total = total + Reserved(self.active._cancelCandidate, true) end
    if self.closedSnapshot then total = total + Reserved(self.closedSnapshot._cancelCandidate, true) end
    for _, s in ipairs(self._overlapQueue) do total = total + Reserved(s, true) end
    for _, s in ipairs(self._ambiguousReservations) do
        if s ~= self.active and s ~= self.closedSnapshot then total = total + Reserved(s, true) end
    end
    return total
end

function Trade:AbortTradeFill(s)
    local reserved = s.confirmed and IsCashoutSnapshot(s)
    s.confirmed, s.autoFillCopper, s.expectedAmount = false, 0, 0
    self:HideBanner()
    if reserved then SyncLobbyReservationState() end
end

function Trade:RefreshFillBanner()
    local s = self.active
    if s and s.confirmed and not s.ambiguous and (s.autoFillCopper or 0) > 0 then
        self:ShowBannerCtx(s, s.myCopper == s.autoFillCopper and "FILLED" or "MANUAL")
    end
end

function Trade:OnFillBlocked(clicked)
    if IsFillBlocked(clicked) then return end
    if InCombatLockdown and InCombatLockdown() then
        FG:Print("The game blocked the gold fill during combat. Type the amount shown above the trade window.")
        return -- It may work again after combat, so do not remember this refusal.
    end
    FG:SaveSetting(clicked and "tradeFillBlockedBuild" or "tradeAutoFillBlockedBuild", ClientBuild())
    FG:Print(clicked and "This game version does not let addons enter trade gold. Type the amount shown above the trade window."
        or "The game blocked the automatic gold fill. Type the amount shown above the trade window, or click Try Fill.")
end

function Trade:FillTradeCopper(s, clicked)
    if not s or s ~= self.active or s.cancelled or s.ambiguous or s.bothAccepted then return end
    local current = GetTradePartnerFullName()
    if not current or not FG:SamePlayer(current, s.partner) then s.wrongPartner = true end
    if s.wrongPartner then
        self:AbortTradeFill(s)
        return
    end
    local fillAmt = s.autoFillCopper or 0
    if not s.confirmed or HasAnyTradedItems() or fillAmt <= 0 then return end
    if IsCashout(s.role) then
        local avail = (FG.Ledger and FG.Ledger:GetBankBalance(s.partner) or 0) - self:GetReservedCashoutCopper(s.partner, s)
        if avail < fillAmt then
            self:AbortTradeFill(s)
            FG:PrintError("Cash-out autofill cancelled: available Table Bank balance changed.")
            return
        end
    end
    local ok = TrySetTradeCopper(fillAmt, clicked)
    self:SnapshotTradeMoney()
    if self.active == s and s.confirmed then self:ShowBannerCtx(s, ok and "FILLED" or "MANUAL") end
end

local function CancelAutoStartForCashout()
    local G = FG.Games
    if G and G:IsAuthority() then G:CancelAutoStart() end
end

---------------------------------------------------------------------
-- Resolve Trade Context (Explicit Intent First, Then Safe Session Fallback)
---------------------------------------------------------------------
function Trade:ResolveTradeContext(partner)
    if not partner then return nil end
    local G = FG.Games
    local st = G and G.state
    local intent = self:GetValidIntent(partner)

    -- 1. Explicit button-initiated intent takes top priority!
    if intent then
        local tableId = G and G:HasActiveSession() and st.tableId or 0
        if intent.tableId ~= tableId and intent.role ~= "HOST_CASHOUT" and intent.role ~= "HOST_COLLECT" then return nil end
        if intent.role == "WITHDRAW" then
            return { role = "WITHDRAW", amount = intent.amount, autoFillCopper = 0,
                label = "Receive " .. FG:FormatMoney(intent.amount) .. " from " .. FG:ShortName(partner) }
        elseif IsCashout(intent.role) then
            local bal = FG.Ledger:GetBankBalance(partner)
            local avail = bal - self:GetReservedCashoutCopper(partner)
            if bal <= 0 or avail <= 0 or ((intent.role == "HOST_CASHOUT" or intent.amount > 0)
                and (bal ~= intent.amount or avail < intent.amount)) then return nil end
            return { role = intent.role, amount = avail, autoFillCopper = avail,
                label = "Pay " .. FG:FormatMoney(avail) .. " to " .. FG:ShortName(partner) }
        elseif intent.role == "HOST_COLLECT" then
            local owed = -FG.Ledger:GetBankBalance(partner)
            if owed <= 0 or owed ~= intent.amount then return nil end
            return { role = intent.role, amount = owed, autoFillCopper = 0,
                label = "Collect " .. FG:FormatMoney(owed) .. " from " .. FG:ShortName(partner) }
        elseif intent.role == "DEPOSIT" then
            local amt = (intent.amount and intent.amount > 0) and intent.amount or (st and st.betCopper) or 0
            local isHost = G and G:IsHost()
            return {
                role = "DEPOSIT",
                amount = amt,
                autoFillCopper = isHost and 0 or amt,
                label = isHost
                    and ("Deposit from " .. FG:ShortName(partner) .. " into Table Bank")
                    or ("Deposit " .. FG:FormatMoney(amt) .. " into Host's Table Bank"),
            }
        elseif intent.role == "LEDGER_SETTLE" and FG.Ledger then
            local owed = FG.Ledger:GetOwedBalance(partner)
            if owed < 0 then
                local amt = math.abs(owed)
                return { role = "LEDGER_SETTLE", amount = amt, autoFillCopper = amt, label = "Settling tab: Pay " .. FG:ShortName(partner) .. " " .. FG:FormatMoney(amt) }
            elseif owed > 0 then
                return { role = "LEDGER_SETTLE", amount = owed, autoFillCopper = 0, label = "Settling tab: Collect " .. FG:FormatMoney(owed) .. " from " .. FG:ShortName(partner) }
            end
        end
    end

    -- A regular trade carries no banking authority. The host may explicitly
    -- bind a gold-only offer to this table using the banner.
    if G and G:IsHost() and FG:IsPlayerInGroup(partner) then
        return { role = "BANK_TRADE", amount = 0, autoFillCopper = 0,
            label = "Record as Table Bank transfer?" }
    end
end

function Trade:ConfirmBankTrade()
    local s = self.active
    if not s or s.cancelled or s.ambiguous or s.role ~= "BANK_TRADE" or not FG.Games:IsHost() then return end
    self:SnapshotTradeMoney()
    if s.wrongPartner or s.hasItems or s.myCopper == s.theirCopper or math.min(s.myCopper, s.theirCopper) > 0 then
        FG:PrintError("Confirm a one-way gold offer without items.")
        return
    end
    s.expectedAmount = math.abs(s.myCopper - s.theirCopper)
    if s.myCopper > 0 and s.myCopper > (FG.Ledger:GetBankBalance(s.partner) - self:GetReservedCashoutCopper(s.partner, s)) then
        FG:PrintError("Outgoing gold exceeds the player’s Table Bank balance.")
        return
    end
    s.role = s.myCopper > 0 and "CASHOUT" or "DEPOSIT"
    s.baseLabel = (s.myCopper > 0 and "Pay " or "Receive ") .. FG:FormatMoney(s.expectedAmount)
    s.confirmed = true
    if IsCashout(s.role) then
        CancelAutoStartForCashout()
        SyncLobbyReservationState()
    end
    self:ShowBannerCtx(s, "INFO")
end

---------------------------------------------------------------------
-- Trade Event Handlers
---------------------------------------------------------------------
function Trade:SnapshotTradeMoney(event)
    local s = self.active
    if not s or s.cancelled or s.ambiguous then return end
    local current = GetTradePartnerFullName()
    if current and not FG:SamePlayer(current, s.partner) then
        -- The next trade can replace the unit before this accepted one reports completion.
        if HasAcceptance(s) then return end
        s.wrongPartner = true
        self:AbortTradeFill(s)
    end
    if s.bothAccepted then return end
    local mine = (GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
    local theirs = (GetTargetTradeMoney and GetTargetTradeMoney()) or 0
    local hasItems = HasAnyTradedItems()
    -- Teardown can report empty money and item slots during acceptance.
    if event == "TRADE_ACCEPT_UPDATE" or s.localAccepted then
        if mine == 0 and theirs == 0 and not hasItems then return end
        s.myCopper = math.max(s.myCopper, mine)
        s.theirCopper = math.max(s.theirCopper, theirs)
        s.hasItems = s.hasItems or hasItems
    else
        s.myCopper, s.theirCopper, s.hasItems = mine, theirs, hasItems
    end
end

local function PruneOverlapQueue(queue)
    for i = #queue, 1, -1 do
        if SnapshotExpired(queue[i]) then table.remove(queue, i) end
    end
end

local function WarnOverlappingTransfer(s)
    if s and s.confirmed and s.partner and (IsCashout(s.role)
        or s.role == "HOST_COLLECT" or s.role == "DEPOSIT" or s.role == "LEDGER_SETTLE") then
        local copper = math.abs((s.myCopper or 0) - (s.theirCopper or 0))
        FG:PrintError(string.format("Verify transfer with %s (%.0f copper): trade completion overlapped another trade.", s.partner, copper))
    end
end

function Trade:RetainAmbiguousTransfer(s)
    if s.ambiguous then return end
    WarnOverlappingTransfer(s)
    s.ambiguous = true
    if IsCashout(s.role) then
        table.insert(self._ambiguousReservations, s)
    end
end

local function GetUnresolvedAmbiguous(trade, now)
    local unresolved = trade._unresolvedAmbiguous
    if unresolved and now <= unresolved.expiresAt and unresolved.count > 0 then return unresolved end
    trade._unresolvedAmbiguous = nil
end

local function ConsumeAmbiguousEvent(trade, unresolved)
    unresolved.count = unresolved.count - 1
    if unresolved.count <= 0 then trade._unresolvedAmbiguous = nil end
end

local function NoteAcceptedCompletion(trade, now, current)
    trade._recentAcceptedCloseUntil = math.max(trade._recentAcceptedCloseUntil or 0, now + SNAPSHOT_TTL)
    if current then current.hadPriorAcceptedClose = true end
end

local function RetainAmbiguousGroup(trade, current, now)
    local queue = trade._overlapQueue
    local outstanding = GetUnresolvedAmbiguous(trade, now)
    local count = #queue + (outstanding and outstanding.count or 0) - 1
    for _, prior in ipairs(queue) do trade:RetainAmbiguousTransfer(prior) end
    if HasAcceptance(current) then
        if not current.ambiguous then count = count + 1 end
        trade:RetainAmbiguousTransfer(current)
        MarkSnapshotClosed(current, now)
    end
    trade._overlapQueue = {}
    trade._unresolvedAmbiguous = { count = count, expiresAt = now + SNAPSHOT_TTL }
end

function Trade:OnTradeCancelled()
    local now = GetTime and GetTime() or 0
    local queue, active = self._overlapQueue, self.active
    PruneOverlapQueue(queue)
    PruneOverlapQueue(self._ambiguousReservations)
    if self.closedSnapshot and SnapshotExpired(self.closedSnapshot) then self.closedSnapshot = nil end
    local closed = self.closedSnapshot
    local unresolved = GetUnresolvedAmbiguous(self, now)
    local released

    if active then
        if active.ambiguous then
            MarkSnapshotClosed(active, now)
            if unresolved then ConsumeAmbiguousEvent(self, unresolved) end
            self:HideBanner()
            return
        elseif #queue > 0 then
            if active.bothAccepted then
                RetainAmbiguousGroup(self, active, now)
            else
                released = active._cancelCandidate
                active._cancelCandidate = table.remove(queue, 1)
            end
        else
            released = active._cancelCandidate or active
            active._cancelCandidate = nil
            active.cancelled, active.bothAccepted, active.localAccepted, active.confirmed = true, false, false, false
            self:HideBanner()
        end
    elseif closed and not closed.bothAccepted then
        released = closed._cancelCandidate or closed
        self.closedSnapshot = nil
    elseif #queue > 0 then
        released = table.remove(queue, 1)
    else
        released = closed
        self.closedSnapshot = nil
    end
    if released then released.cancelled = true end
    if IsCashoutSnapshot(released) or (active and active.cancelled and IsCashoutSnapshot(active)) then
        SyncLobbyReservationState()
    end
end

function Trade:OnTradeClosed()
    local active = self.active
    if active then
        MarkSnapshotClosed(active, GetTime and GetTime() or 0)
        if not active.cancelled and not active.ambiguous then self.closedSnapshot = active end
    end
    self.active = nil
    self:HideBanner()
    if IsCashoutSnapshot(active) or (active and IsCashoutSnapshot(active._cancelCandidate)) then
        SyncLobbyReservationState()
    end
end

function Trade:OnTradeShow()
    local now = GetTime and GetTime() or 0
    local active, closed = self.active, self.closedSnapshot
    local queue = self._overlapQueue
    self.active, self.closedSnapshot = nil, nil
    -- A new window can replace an old trade before its close event arrives.
    local function QueuePrior(prior)
        if not prior then return end
        MarkSnapshotClosed(prior, now)
        if not prior.ambiguous and not prior.cancelled then
            if HasAcceptance(prior) then
                table.insert(queue, prior)
            elseif prior._cancelCandidate then
                table.insert(queue, 1, prior._cancelCandidate)
                prior._cancelCandidate = nil
            end
        end
    end
    QueuePrior(closed)
    QueuePrior(active)
    PruneOverlapQueue(queue)
    PruneOverlapQueue(self._ambiguousReservations)
    local unresolved = GetUnresolvedAmbiguous(self, now)
    local recentUntil = self._recentAcceptedCloseUntil or 0
    local hasRecentAccepted = #queue > 0 or (recentUntil > 0 and now <= recentUntil) or unresolved ~= nil

    self._tradeSeq = self._tradeSeq + 1
    local seq = self._tradeSeq
    local partner = GetTradePartnerFullName()
    if not partner and not FG.simMode and self._intent and now - (self._intent.ts or 0) <= INTENT_TTL then
        FG:PrintError("Could not identify your trade partner. This trade will not be recorded. Cancel it and open the trade again.")
    end
    local ctx = not FG.simMode and self:ResolveTradeContext(partner)
    self._intent = nil -- Consume intent on trade open

    local G = FG.Games
    self.active = {
        seq = seq,
        simMode = FG.simMode and true or false,
        partner = partner,
        tableId = G and G:HasActiveSession() and G.state.tableId or 0,
        confirmed = ctx and ctx.role ~= "BANK_TRADE",
        bothAccepted = false,
        hadPriorAcceptedClose = hasRecentAccepted,
        expectedPartner = partner,
        myCopper = 0,
        theirCopper = 0,
        hasItems = HasAnyTradedItems(),
        role = ctx and ctx.role or nil,
        expectedAmount = ctx and ctx.amount or 0,
        autoFillCopper = ctx and ctx.autoFillCopper or 0,
        baseLabel = ctx and ctx.label or "",
    }

    local cashout = IsCashoutSnapshot(self.active)
    if cashout then CancelAutoStartForCashout() end
    if cashout or IsCashoutSnapshot(active) or IsCashoutSnapshot(closed) then SyncLobbyReservationState() end
    if not ctx then
        self:HideBanner()
        return
    end

    local wantsFill = (ctx.autoFillCopper or 0) > 0 and FG:GetSetting("autoFillTrade", true) and not IsFillBlocked()
    self:ShowBannerCtx(self.active, wantsFill and "PENDING" or ((ctx.autoFillCopper or 0) > 0 and "MANUAL" or "INFO"))

    if wantsFill then
        -- Bind delayed fill strictly to this trade instance `seq` + `partner` and read back actual copper!
        FG:After(0.12, function()
            if self.active and self.active.seq == seq and self.active.partner == partner then
                self:FillTradeCopper(self.active)
            end
        end)
    end
end

function Trade:OnTradeComplete()
    -- The completion notification has no partner or trade ID. An earlier
    -- closed offer can still complete while the new window is open.
    local now = GetTime and GetTime() or 0
    local queue = self._overlapQueue
    PruneOverlapQueue(queue)
    PruneOverlapQueue(self._ambiguousReservations)
    local active, closed = self.active, self.closedSnapshot
    if closed and SnapshotExpired(closed) then
        self.closedSnapshot, closed = nil, nil
    end
    local snap = active or closed
    local unresolved = GetUnresolvedAmbiguous(self, now)
    local candidate = snap and snap._cancelCandidate
    if candidate and SnapshotExpired(candidate) then
        snap._cancelCandidate, candidate = nil, nil
    end
    if #queue > 0 or (candidate and not unresolved) then
        if candidate then
            table.insert(queue, 1, candidate)
            snap._cancelCandidate = nil
        end
        NoteAcceptedCompletion(self, now, active)
        self.closedSnapshot = nil
        if #queue == 1 and not unresolved and not HasAcceptance(snap) then
            local prior = table.remove(queue, 1)
            local synced = self:SettleSnapshot(prior)
            if IsCashoutSnapshot(prior) and not synced then SyncLobbyReservationState() end
        else
            RetainAmbiguousGroup(self, snap, now)
        end
        if not active then self:HideBanner() end
        return
    end

    if unresolved then
        if HasAcceptance(snap) then
            NoteAcceptedCompletion(self, now, active)
            self:RetainAmbiguousTransfer(snap)
            MarkSnapshotClosed(snap, now)
        else
            ConsumeAmbiguousEvent(self, unresolved)
        end
        if not active then
            self.closedSnapshot = nil
            self:HideBanner()
            if IsCashoutSnapshot(candidate) then SyncLobbyReservationState() end
        end
        return
    end
    if not snap then return end
    if not snap.ambiguous and (snap.cancelled or (snap.hadPriorAcceptedClose and not HasAcceptance(snap))) then
        -- A duplicate completion and a second transfer with no acceptance
        -- event look alike. Leave balances alone and flag it once.
        if not snap.cancelled and not snap.disputeWarned and not snap.hasItems and snap.myCopper ~= snap.theirCopper then
            snap.disputeWarned = true
            WarnOverlappingTransfer(snap)
        end
        if not active then
            self.closedSnapshot = nil
            self:HideBanner()
        end
        return
    end
    self.active, self.closedSnapshot = nil, nil
    self:HideBanner()
    if HasAcceptance(snap) then NoteAcceptedCompletion(self, now) end
    if snap.ambiguous then
        MarkSnapshotClosed(snap, now)
        return
    end
    local synced = self:SettleSnapshot(snap)
    if IsCashoutSnapshot(snap) and not synced then SyncLobbyReservationState() end
end

function Trade:SettleSnapshot(snap)
    if not snap or snap.ambiguous or snap.cancelled or snap.settled or not snap.partner or SnapshotExpired(snap) then return end
    snap.settled = true

    -- Ignore ordinary item trades (e.g. buying flasks/enchants in raid) so gambling balances stay clean!
    if snap.hasItems then
        if snap.role then
            FG:Print(FG.COLORS.GRAY .. "Item trade with " .. FG:ShortName(snap.partner) .. " ignored by Gamble Mate Bank/Ledger.|r")
        end
        return
    end

    local partner = snap.partner
    local gave = snap.myCopper or 0
    local got = snap.theirCopper or 0
    if gave == 0 and got == 0 then return end
    local G = FG.Games
    if snap.wrongPartner or not snap.confirmed or snap.expectedPartner ~= partner then return end
    local tableId = G and G:HasActiveSession() and G.state.tableId or 0
    if snap.role == "WITHDRAW" then return end
    local net = got - gave
    local expected = snap.expectedAmount or 0
    local cashout = IsCashout(snap.role) and net < 0
    local function WarnCashout()
        FG:PrintError("Cash-out with " .. partner .. " (" .. tostring(-net) .. " copper) could not be reconciled with the Ledger.")
    end
    if snap.simMode ~= (FG.simMode and true or false) then
        if cashout then WarnCashout() end
        return
    end
    if expected <= 0 or math.abs(net) ~= expected or math.min(got, gave) > 0 then
        if cashout then WarnCashout()
        else FG:PrintError("Trade amount differed from the confirmed offer. Bank and Ledger unchanged.") end
        return
    end
    local hostBook = snap.role == "HOST_CASHOUT" or snap.role == "HOST_COLLECT"
    if not hostBook and snap.tableId ~= tableId then
        if cashout then WarnCashout() end
        return
    end
    local hosting = G and G:IsHost() and FG:IsPlayerInGroup(partner)
    local hostingPartner = hosting and (G:GetPlayerEntry(partner) or G.cashoutRequests[partner])
    if hosting and hostBook and not hostingPartner then
        for _, name in ipairs(G.state.spectators or {}) do
            if FG:SamePlayer(name, partner) then
                hostingPartner = true
                break
            end
        end
    end
    if snap.role == "LEDGER_SETTLE" then
        if FG.Ledger:GetOwedBalance(partner) == net then
            FG.Ledger:AdjustOwed(partner, -net, "Trade tab settlement")
        end
    elseif snap.role == "DEPOSIT" and net > 0 and hosting then
        G:DepositToBank(partner, net, "Confirmed trade deposit")
    elseif cashout then
        if FG.Ledger:GetBankBalance(partner) < expected then
            WarnCashout()
        elseif hosting and (not hostBook or hostingPartner) then
            if G:CashOutFromBank(partner, expected, "Confirmed trade cash-out") then return true end
            WarnCashout()
        elseif hostBook or tableId == 0 then
            FG.Ledger:AdjustBank(partner, net, "CASHOUT", 0, hostBook and "Host Book cash-out" or "Post-table Bank cash-out")
        else
            WarnCashout()
        end
    elseif snap.role == "HOST_COLLECT" and net > 0 then
        if FG.Ledger:GetBankBalance(partner) ~= -expected then
            FG:PrintError("IOU collection from " .. partner .. " (" .. tostring(net) .. " copper) could not be reconciled with the Ledger.")
        elseif hostingPartner then
            G:DepositToBank(partner, net, "Host Book IOU collection")
        else
            FG.Ledger:AdjustBank(partner, net, "DEPOSIT", 0, "Host Book IOU collection")
        end
    end
end

---------------------------------------------------------------------
-- Hardware-Event Trade Initiators (Called from Button OnClick / Slash)
---------------------------------------------------------------------
function Trade:OpenTradeWithPlayer(fullName, intentRole, intentAmount)
    if not fullName then return false end
    if FG:IsMe(fullName) then return false end

    local norm = FG:NormalizeName(fullName)
    self._intent = nil

    -- In Solo Simulator Mode, simulate instant Table Bank deposits / cash-outs with bots
    if FG.simMode and FG:IsSimBot(norm) then
        return self:SimulateBotTrade(norm, intentRole, intentAmount)
    end

    local unit = FG:FindGroupUnitByName(norm)
    if not unit then
        FG:PrintError(FG:ShortName(norm) .. " is not currently in your Party or Raid.")
        return false
    end

    -- Newer clients block this check in combat, which looks like "out of range".
    -- Skip it there; the game reports its own error if the trade cannot open.
    local inCombat = InCombatLockdown and InCombatLockdown()
    if not inCombat and CheckInteractDistance and not CheckInteractDistance(unit, 2) then
        FG:PrintError(FG:ShortName(norm) .. " is out of trade range — move closer and click Trade again.")
        return false
    end

    if InitiateTrade then
        if intentRole then self:SetIntent(intentRole, norm, intentAmount) end
        InitiateTrade(unit)
        return true
    end
    return false
end

function Trade:SimulateBotTrade(botName, intentRole, intentAmount)
    local G = FG.Games
    local short = FG:ShortName(botName)
    local bet = (G and G.state and G.state.betCopper) or 100000

    -- Player Sim Mode: YOU are trading with the Bot Host (Jaina)! Never allow cashing out other bots!
    if FG.simAsPlayer then
        if intentRole == "HOST_CASHOUT" or intentRole == "HOST_COLLECT" then return false end
        if G and G:HasActiveSession() and G.state.host == botName then
            local meFull = FG:GetMyFullName()
            local myBal = FG.Ledger and FG.Ledger:GetBankBalance(meFull) or 0
            if intentRole == "CASHOUT" then
                if myBal > 0 then
                    FG:Print(FG.COLORS.PURPLE .. "[SIM PLAYER]|r " .. short .. " traded " .. FG:FormatMoney(myBal) .. " back to your bags (Cash Out complete!).")
                    G:CashOutFromBank(meFull, myBal, "Sim Player cash-out from " .. short)
                    return true
                end
            else
                local depAmt = (intentAmount and intentAmount > 0) and intentAmount or bet
                FG:Print(FG.COLORS.PURPLE .. "[SIM PLAYER]|r You deposited " .. FG:FormatMoney(depAmt) .. " into " .. short .. "'s Table Bank!")
                G:DepositToBank(meFull, depAmt, "Sim Player deposit to " .. short)
                return true
            end
            return false
        end
        FG:PrintError("Only the Host can deposit or cash out other players.")
        return false
    end

    local bal = FG.Ledger and FG.Ledger:GetBankBalance(botName) or 0

    if IsCashout(intentRole) or (not intentRole and bal > 0 and G and G.state.phase == FG.PHASE.PAYOUT) then
        if bal > 0 and (intentRole ~= "HOST_CASHOUT" or intentAmount == bal) then
            FG:Print(FG.COLORS.PURPLE .. "[SIM BANK]|r Cashed out " .. FG:FormatMoney(bal) .. " to " .. short .. " (1 netted trade!).")
            if G and G:HasActiveSession() and G:IsHost() then
                G:CashOutFromBank(botName, bal, "Sim Bank cash-out")
            else
                FG.Ledger:AdjustBank(botName, -bal, "CASHOUT", 0, "Sim Bank cash-out")
            end
            return true
        end
        if intentRole == "HOST_CASHOUT" then return false end
    end

    if intentRole == "HOST_COLLECT" then
        if bal >= 0 or intentAmount ~= -bal then return false end
        if G and G:IsHost() and G:GetPlayerEntry(botName) then
            return G:DepositToBank(botName, intentAmount, "Sim Host Book IOU collection")
        end
        FG.Ledger:AdjustBank(botName, intentAmount, "DEPOSIT", 0, "Sim Host Book IOU collection")
        return true
    end

    if intentRole == "DEPOSIT" or (G and G:HasActiveSession() and G:IsHost()) then
        local depAmt = (intentAmount and intentAmount > 0) and intentAmount or (bet * 5)
        FG:Print(FG.COLORS.PURPLE .. "[SIM BANK]|r " .. short .. " deposited " .. FG:FormatMoney(depAmt) .. " into your Table Bank!")
        G:DepositToBank(botName, depAmt, "Sim Bank deposit")
        return true
    end

    if FG.Ledger then
        local owed = FG.Ledger:GetOwedBalance(botName)
        if owed ~= 0 then
            FG.Ledger:ClearOwed(botName)
            FG:Print(FG.COLORS.PURPLE .. "[SIM TRADE]|r Settled ledger tab (" .. FG:FormatMoney(math.abs(owed)) .. ") with " .. short .. ".")
            return true
        end
    end
    FG:Print(FG.COLORS.PURPLE .. "[SIM TRADE]|r No pending balance with " .. short .. ".")
    return false
end

function Trade:TradeNextPending()
    local G = FG.Games
    if not G or not G:HasActiveSession() then
        -- Even outside a session, allow cashing out lingering Table Bank balances!
        if FG.Ledger then
            local accts = FG.Ledger:GetSortedBankAccounts()
            if accts[1] and accts[1].balance > 0 then
                return self:OpenTradeWithPlayer(accts[1].name, "CASHOUT", accts[1].balance)
            end
        end
        FG:PrintError("No active gambling table or pending Bank cash-out.")
        return false
    end

    if G:IsHost() then
        -- Priority 1: Anyone who explicitly whispered or clicked "Cash Out" (or if Closing Table one by one!)
        local acct, isReq = G:GetNextBankCashoutAccount()
        if acct and (isReq or G.closingCashoutMode) then
            return self:OpenTradeWithPlayer(acct.name, "CASHOUT", acct.balance)
        end

        if G.state.phase == FG.PHASE.LOBBY then
            local needDep, need = G:GetNextPlayerNeedingDeposit()
            if needDep then
                return self:OpenTradeWithPlayer(needDep.name, "DEPOSIT", need)
            end
            if acct then
                return self:OpenTradeWithPlayer(acct.name, "CASHOUT", acct.balance)
            end
            FG:Print(FG.COLORS.GREEN .. "All seated players have enough gold in their Table Bank!|r")
            return false
        else
            if acct then
                return self:OpenTradeWithPlayer(acct.name, "CASHOUT", acct.balance)
            end
            FG:Print(FG.COLORS.GREEN .. "All Table Bank stacks are cashed out!|r")
            return false
        end
    else
        if G.state.host then
            local me = G:GetMyPlayerEntry()
            local myBank = (me and me.bankCopper) or 0
            local need = math.max(0, (G.state.betCopper or 0) - myBank)
            if me and me.nextVote == "CASH" then
                return self:OpenTradeWithPlayer(G.state.host, "CASHOUT", myBank)
            end
            if need > 0 then
                return self:OpenTradeWithPlayer(G.state.host, "DEPOSIT", need)
            else
                return self:OpenTradeWithPlayer(G.state.host, "CASHOUT", myBank)
            end
        end
    end
    return false
end
