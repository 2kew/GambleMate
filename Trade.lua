-- Gamble Mate v2.0: Explicit Trade Intents, Table Bank Reconciliation, & 1.60.1 Verified Auto-Fill
-- Trade acceptance is always manual. Verify actual copper before recording a transfer.
-- ignores item trades so ordinary raid trades never corrupt gambling balances.
local _, FG = ...

local Trade = {}
FG.Trade = Trade

Trade.active = nil
Trade.lastSnapshot = nil
Trade.banner = nil
Trade._intent = nil -- { role, partner, amount, ts }
Trade._tradeSeq = 0

local INTENT_TTL = 60
local SNAPSHOT_TTL = 10

local function GetTradePartnerFullName()
    local name, realm = UnitName("NPC")
    if name and name ~= "" and name ~= UNKNOWNOBJECT then
        name = name:match("^%s*(.-)%s*$") or name
        if realm and realm ~= "" then
            return FG:NormalizeName(name .. "-" .. (realm:gsub("[%s%-]", "")))
        end
        return FG:NormalizeName(name)
    end
    if TradeFrameRecipientNameText and TradeFrameRecipientNameText.GetText then
        local txt = TradeFrameRecipientNameText:GetText()
        if txt and txt ~= "" then
            return FG:NormalizeName(txt)
        end
    end
    return nil
end

local function HasAnyTradedItems()
    if GetTradePlayerItemInfo then
        for i = 1, 7 do
            local name = GetTradePlayerItemInfo(i)
            if name then return true end
        end
    end
    if GetTradeTargetItemInfo then
        for i = 1, 7 do
            local name = GetTradeTargetItemInfo(i)
            if name then return true end
        end
    end
    return false
end

-- Safe 1.60.1-compatible money fill: wraps setters in pcall and verifies actual read-back!
local function TrySetTradeCopper(copper)
    copper = math.floor(tonumber(copper) or 0)
    if copper <= 0 then return false, "ZERO" end

    local myMoney = GetMoney and GetMoney() or 0
    if copper > myMoney then
        FG:PrintError("Not enough gold to offer " .. FG:FormatMoney(copper) .. " (you have " .. FG:FormatMoney(myMoney) .. ").")
        return false, "NO_GOLD"
    end

    if TradePlayerInputMoneyFrame and MoneyInputFrame_SetCopper then
        pcall(MoneyInputFrame_SetCopper, TradePlayerInputMoneyFrame, copper)
    end
    if SetTradeMoney then
        pcall(SetTradeMoney, copper)
    elseif C_TradeInfo and C_TradeInfo.SetTradeMoney then
        pcall(C_TradeInfo.SetTradeMoney, copper)
    end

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
    self.frame:RegisterEvent("TRADE_MONEY_CHANGED")
    self.frame:RegisterEvent("TRADE_PLAYER_ITEM_CHANGED")
    self.frame:RegisterEvent("TRADE_TARGET_ITEM_CHANGED")
    self.frame:RegisterEvent("TRADE_ACCEPT_UPDATE")
    self.frame:RegisterEvent("TRADE_CLOSED")
    self.frame:RegisterEvent("UI_INFO_MESSAGE")

    self.frame:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "TRADE_SHOW" then
            self:OnTradeShow()
        elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_PLAYER_ITEM_CHANGED" or event == "TRADE_TARGET_ITEM_CHANGED" then
            self:SnapshotTradeMoney()
        elseif event == "TRADE_ACCEPT_UPDATE" then
            self:SnapshotTradeMoney()
        elseif event == "TRADE_CLOSED" then
            if self.active then
                self.active.closedAt = GetTime and GetTime() or 0
                self.lastSnapshot = self.active
            end
            self.active = nil
            self:HideBanner()
        elseif event == "UI_INFO_MESSAGE" then
            local msg = arg2 or arg1
            if msg == ERR_TRADE_COMPLETE or msg == "Trade complete." then
                self:OnTradeComplete()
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
        if self.active and (self.active.autoFillCopper or 0) > 0 then
            local ok = TrySetTradeCopper(self.active.autoFillCopper)
            self:SnapshotTradeMoney()
            self:ShowBannerCtx(self.active, ok and "FILLED" or "MANUAL")
        end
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
    if status == "FILLED" then
        self.banner.statusTxt:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 1)
        self.banner.statusTxt:SetText("Gold filled — review, then click Trade")
        self.banner.fillBtn:SetVariant("ghost")
        self.banner.fillBtn:SetLabel("Refill")
        self.banner.fillBtn:SetShown(fillAmt > 0)
    elseif status == "MANUAL" then
        self.banner.statusTxt:SetTextColor(T.C.amberText[1], T.C.amberText[2], T.C.amberText[3], 1)
        self.banner.statusTxt:SetText("Enter " .. FG:FormatMoneyPlain(fillAmt) .. " in your gold box")
        self.banner.fillBtn:SetVariant("gold")
        self.banner.fillBtn:SetLabel("Try Fill")
        self.banner.fillBtn:SetShown(fillAmt > 0)
    elseif status == "PENDING" and fillAmt > 0 then
        self.banner.statusTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        self.banner.statusTxt:SetText("Filling " .. FG:FormatMoneyPlain(fillAmt) .. " — never auto-accepts")
        self.banner.fillBtn:SetVariant("gold")
        self.banner.fillBtn:SetLabel("Fill " .. FG:FormatMoneyPlain(fillAmt))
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
        if intent.tableId ~= tableId then return nil end
        if intent.role == "WITHDRAW" then
            return { role = "WITHDRAW", amount = intent.amount, autoFillCopper = 0,
                label = "Receive " .. FG:FormatMoney(intent.amount) .. " from " .. FG:ShortName(partner) }
        elseif intent.role == "CASHOUT" then
            local bal = FG.Ledger:GetBankBalance(partner)
            if bal <= 0 or (intent.amount > 0 and bal ~= intent.amount) then return nil end
            return { role = "CASHOUT", amount = bal, autoFillCopper = bal,
                label = "Pay " .. FG:FormatMoney(bal) .. " to " .. FG:ShortName(partner) }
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
    if not s or s.role ~= "BANK_TRADE" or not FG.Games:IsHost() then return end
    self:SnapshotTradeMoney()
    if s.wrongPartner or s.hasItems or s.myCopper == s.theirCopper or math.min(s.myCopper, s.theirCopper) > 0 then
        FG:PrintError("Confirm a one-way gold offer without items.")
        return
    end
    s.expectedAmount = math.abs(s.myCopper - s.theirCopper)
    if s.myCopper > FG.Ledger:GetBankBalance(s.partner) and s.myCopper > 0 then
        FG:PrintError("Outgoing gold exceeds the player’s Table Bank balance.")
        return
    end
    s.role = s.myCopper > 0 and "CASHOUT" or "DEPOSIT"
    s.baseLabel = (s.myCopper > 0 and "Pay " or "Receive ") .. FG:FormatMoney(s.expectedAmount)
    s.confirmed = true
    self:ShowBannerCtx(s, "INFO")
end

---------------------------------------------------------------------
-- Trade Event Handlers
---------------------------------------------------------------------
function Trade:SnapshotTradeMoney()
    local current = GetTradePartnerFullName()
    if self.active and current and current ~= self.active.partner then
        self.active.confirmed = false
        self.active.wrongPartner = true
    end
    if not self.active then return end
    self.active.myCopper = (GetPlayerTradeMoney and GetPlayerTradeMoney()) or 0
    self.active.theirCopper = (GetTargetTradeMoney and GetTargetTradeMoney()) or 0
    self.active.hasItems = HasAnyTradedItems()
end

function Trade:OnTradeShow()
    self._tradeSeq = self._tradeSeq + 1
    local seq = self._tradeSeq
    local partner = GetTradePartnerFullName()
    local ctx = self:ResolveTradeContext(partner)
    self._intent = nil -- Consume intent on trade open

    self.active = {
        seq = seq,
        partner = partner,
        tableId = FG.Games:HasActiveSession() and FG.Games.state.tableId or 0,
        confirmed = ctx and ctx.role ~= "BANK_TRADE",
        expectedPartner = partner,
        myCopper = 0,
        theirCopper = 0,
        hasItems = HasAnyTradedItems(),
        role = ctx and ctx.role or nil,
        expectedAmount = ctx and ctx.amount or 0,
        autoFillCopper = ctx and ctx.autoFillCopper or 0,
        baseLabel = ctx and ctx.label or "",
    }
    self.lastSnapshot = self.active

    if not ctx then
        self:HideBanner()
        return
    end

    local wantsFill = (ctx.autoFillCopper or 0) > 0 and FG:GetSetting("autoFillTrade", true)
    self:ShowBannerCtx(self.active, wantsFill and "PENDING" or ((ctx.autoFillCopper or 0) > 0 and "MANUAL" or "INFO"))

    if wantsFill then
        local fillAmt = ctx.autoFillCopper
        -- Bind delayed fill strictly to this trade instance `seq` + `partner` and read back actual copper!
        FG:After(0.12, function()
            if self.active and self.active.seq == seq and self.active.partner == partner and GetTradePartnerFullName() == partner and not HasAnyTradedItems() then
                local ok = TrySetTradeCopper(fillAmt)
                self:SnapshotTradeMoney()
                self:ShowBannerCtx(self.active, ok and "FILLED" or "MANUAL")
            end
        end)
    end
end

function Trade:OnTradeComplete()
    local snap = self.active or self.lastSnapshot
    self.active = nil
    self.lastSnapshot = nil
    self:HideBanner()

    if not snap or not snap.partner then return end
    local now = GetTime and GetTime() or 0
    if snap.closedAt and (now - snap.closedAt) > SNAPSHOT_TTL then
        return -- Expired snapshot
    end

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
    if snap.wrongPartner or not snap.confirmed or snap.expectedPartner ~= partner or snap.seq ~= self._tradeSeq then return end
    local tableId = G:HasActiveSession() and G.state.tableId or 0
    if snap.tableId ~= tableId or snap.role == "WITHDRAW" then return end
    local net = got - gave
    local expected = snap.expectedAmount or 0
    if expected <= 0 or math.abs(net) ~= expected or math.min(got, gave) > 0 then
        FG:PrintError("Trade amount differed from the confirmed offer. Bank and Ledger unchanged.")
        return
    end
    if snap.role == "LEDGER_SETTLE" then
        if FG.Ledger:GetOwedBalance(partner) == net then
            FG.Ledger:AdjustOwed(partner, -net, "Trade tab settlement")
        end
    elseif snap.role == "DEPOSIT" and net > 0 and G:IsHost() and FG:IsPlayerInGroup(partner) then
        G:DepositToBank(partner, net, "Confirmed trade deposit")
    elseif snap.role == "CASHOUT" and net < 0 and FG.Ledger:GetBankBalance(partner) >= expected then
        if tableId == 0 then
            FG.Ledger:AdjustBank(partner, net, "CASHOUT", 0, "Post-table Bank cash-out")
        elseif G:IsHost() and FG:IsPlayerInGroup(partner) then
            G:CashOutFromBank(partner, expected, "Confirmed trade cash-out")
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

    if CheckInteractDistance and not CheckInteractDistance(unit, 2) then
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

    if intentRole == "CASHOUT" or (not intentRole and bal > 0 and G and G.state.phase == FG.PHASE.PAYOUT) then
        if bal > 0 then
            FG:Print(FG.COLORS.PURPLE .. "[SIM BANK]|r Cashed out " .. FG:FormatMoney(bal) .. " to " .. short .. " (1 netted trade!).")
            if G and G:HasActiveSession() and G:IsHost() then
                G:CashOutFromBank(botName, bal, "Sim Bank cash-out")
            else
                FG.Ledger:AdjustBank(botName, -bal, "CASHOUT", 0, "Sim Bank cash-out")
            end
            return true
        end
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
