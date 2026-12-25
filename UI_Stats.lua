-- Gamble Mate: Win/Loss & Lifetime Ledger Window ("Obsidian & Gilt" Modern UI)
local _, FG = ...

local Stats = {}
FG.UI_Stats = Stats

local VISIBLE_ROWS = 12
local HOST_ACCT_ROWS = 9
local HOST_JRN_ROWS = 11
local ROW_HEIGHT = 28

function Stats:Init()
    self.activeTab = "SUMMARY" -- "HISTORY" | "SUMMARY" | "GUILD" | "HOST"
    self.hostSubTab = "ACCOUNTS" -- "ACCOUNTS" | "JOURNAL"
    self.scrollOffset = 0
    self.resetConfirm = false
    self._confirmClearName = nil
    self.inspectedMemberName = nil

    self:BuildFrame()

    FG:RegisterCallback("LEDGER_UPDATED", function() self:Refresh() end)
    FG:RegisterCallback("GUILD_LEDGER_UPDATED", function()
        if self.frame and self.frame:IsShown() then self:Refresh() end
    end)
    FG:RegisterCallback("STATE_UPDATED", function()
        if self.frame and self.frame:IsShown() then self:Refresh() end
    end)
    FG:RegisterCallback("GROUP_CHANGED", function()
        if self.frame and self.frame:IsShown() then self:Refresh() end
    end)
end

function Stats:Toggle()
    if not self.frame then return end
    if self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

function Stats:Show()
    if FG:IsHideOnCombat() and FG:IsAnyMemberInCombat() then return end
    if FG.UI_Main then FG.UI_Main._combatHidStats = false end
    if self.frame then
        self.frame:Show()
        self:Refresh()
    end
end

function Stats:Hide()
    if FG.UI_Main then FG.UI_Main._combatHidStats = false end
    if self.frame then
        self.frame:Hide()
    end
end

---------------------------------------------------------------------
-- Window Shell (640 x 480)
---------------------------------------------------------------------
function Stats:BuildFrame()
    local T = FG.Theme
    local f = CreateFrame("Frame", "GambleMateStatsFrame", UIParent)
    f:SetSize(T.WIN.ledger[1], T.WIN.ledger[2])
    f:SetPoint("CENTER", UIParent, "CENTER", 60, -20)
    f:SetFrameStrata("HIGH")
    f:SetFrameLevel(35)
    if f.SetToplevel then f:SetToplevel(true) end
    f:SetMovable(true)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetClampedToScreen(true)
    T:WindowShell(f)

    f:SetScript("OnMouseWheel", function(_, delta) self:ScrollBy(-delta * 2) end)
    f:SetScript("OnShow", function()
        if FG.UI_Main and FG.UI_Main.Refresh then FG.UI_Main:Refresh() end
    end)
    f:SetScript("OnHide", function()
        if FG.UI_Main and FG.UI_Main.Refresh then FG.UI_Main:Refresh() end
    end)

    if FG.db and FG.db.settings and FG.db.settings.statsPos then
        local pos = FG.db.settings.statsPos
        f:ClearAllPoints()
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end

    if UISpecialFrames then
        table.insert(UISpecialFrames, "GambleMateStatsFrame")
    end

    self.frame = f

    -- Header Bar (h = 44)
    local hdr = T:HeaderBar(f, 44, function(win)
        local point, _, relPoint, x, y = win:GetPoint()
        if FG.db and FG.db.settings then
            FG.db.settings.statsPos = { point, relPoint, x, y }
        end
    end)

    local med = T:Medallion(hdr, 26, FG.ICONS.BOOK)
    med:SetPoint("LEFT", hdr, "LEFT", 15, 0)

    local title = hdr:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(T.F.h1)
    title:SetPoint("LEFT", med, "RIGHT", 8, 0)
    title:SetText(T:Hex("text") .. "Ledger|r")

    local simChip = T:Chip(hdr, "SIM", "violet", { height = 18 })
    simChip:SetPoint("LEFT", title, "RIGHT", 8, 0)
    simChip:Hide()
    self.simChip = simChip

    local closeBtn = T:CloseButton(hdr, function() self:Hide() end)
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -10, 0)

    local netStat = T:Stat(hdr, "LIFETIME NET", "RIGHT", T.F.h2)
    netStat:SetWidth(180)
    netStat:SetPoint("RIGHT", closeBtn, "LEFT", -14, 0)
    self.netStat = netStat

    -- Underline Tabs Row (y = -44, h = 36)
    local tabBar = CreateFrame("Frame", nil, f)
    tabBar:SetSize(640, 36)
    tabBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -44)
    local tabLine = T:Line(tabBar, true, nil, T.C.line1)
    tabLine:SetPoint("BOTTOMLEFT", tabBar, "BOTTOMLEFT", 1, 0)
    tabLine:SetPoint("BOTTOMRIGHT", tabBar, "BOTTOMRIGHT", -1, 0)

    local tabDefs = {
        { id = "HISTORY", label = "History", w = 78 },
        { id = "SUMMARY", label = "Summary", w = 84 },
        { id = "GUILD",   label = "Guild",   w = 70 },
        { id = "HOST",    label = "Host",    w = 68 },
    }
    self.tabBtns = {}
    local tx = 16
    for _, td in ipairs(tabDefs) do
        local tb = T:Button(tabBar, "tab", "M", td.label, { width = td.w, height = 35 })
        tb:SetPoint("LEFT", tabBar, "LEFT", tx, 0)
        tb:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            if td.id == "SUMMARY" then
                self.inspectedMemberName = nil
            elseif td.id == "GUILD" and FG.Ledger then
                FG.Ledger:RequestGuildSync(true)
            end
            self.activeTab = td.id
            self.scrollOffset = 0
            self.resetConfirm = false
            self:Refresh()
        end)
        self.tabBtns[td.id] = tb
        tx = tx + td.w + 6
    end

    local syncGuildBtn = T:Button(tabBar, "secondary", "S", "Sync Guild", { width = 84, height = 22 })
    syncGuildBtn:SetPoint("RIGHT", tabBar, "RIGHT", -16, 0)
    syncGuildBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.Ledger then FG.Ledger:RequestGuildSync(false) end
    end)
    syncGuildBtn:SetTooltip("Sync Guild Ledger", "Request latest Gamble Mate stats & Profit/Loss curves from online guildmates.")
    syncGuildBtn:Hide()
    self.syncGuildBtn = syncGuildBtn

    local escrowChip = T:Chip(tabBar, "ESCROW 0g", "gold", { height = 20, rawCase = true })
    escrowChip:SetPoint("RIGHT", tabBar, "RIGHT", -16, 0)
    escrowChip:Hide()
    self.escrowChip = escrowChip

    -- Body Container (608 x 452 at x = 16, y = -88)
    local body = CreateFrame("Frame", nil, f)
    body:SetSize(608, 452)
    body:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -88)
    self.body = body

    self:BuildHistoryTab(body)
    self:BuildSummaryTab(body)
    self:BuildGuildTab(body)
    self:BuildHostTab(body)

    -- Footer Pager Row (y = -444)
    local scrollInfo = f:CreateFontString(nil, "OVERLAY")
    scrollInfo:SetFontObject(T.F.small)
    scrollInfo:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    scrollInfo:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    self.scrollInfo = scrollInfo

    local nextBtn = T:IconButton(f, "chevronR", 24, "Next Page", "Scroll down.")
    nextBtn:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 12)
    nextBtn:SetScript("OnClick", function() FG:PlaySound("CLICK"); self:ScrollBy(4) end)
    self.nextBtn = nextBtn

    local prevBtn = T:IconButton(f, "chevronL", 24, "Previous Page", "Scroll up.")
    prevBtn:SetPoint("RIGHT", nextBtn, "LEFT", -6, 0)
    prevBtn:SetScript("OnClick", function() FG:PlaySound("CLICK"); self:ScrollBy(-4) end)
    self.prevBtn = prevBtn

    f:Hide()
end

---------------------------------------------------------------------
-- Tab 4: Host Book (Dedicated Host Escrow, Owed Cash-Outs, IOUs & Financial Journal)
-- Completely separate from Player tabs; persists across reloads & closed tables!
---------------------------------------------------------------------
function Stats:BuildHostTab(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.tabHost = p

    -- 3 Host KPI Tiles (196 x 60, gap 10 = 608)
    self.hostKpiEscrow = T:KPI(p, 196, 60, "ESCROW OWED", T.C.gold)
    self.hostKpiEscrow:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    self.hostKpiCount = T:KPI(p, 196, 60, "PLAYERS OWED", T.C.azure)
    self.hostKpiCount:SetPoint("LEFT", self.hostKpiEscrow, "RIGHT", 10, 0)
    self.hostKpiFree = T:KPI(p, 196, 60, "FREE GOLD", T.C.emerald)
    self.hostKpiFree:SetPoint("LEFT", self.hostKpiCount, "RIGHT", 10, 0)

    -- Sub-toolbar: Accounts | Journal toggle + 1-click Cash Out Next button
    local subBar = CreateFrame("Frame", nil, p)
    subBar:SetSize(608, 28)
    subBar:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -68)

    local seg = T:Segmented(subBar, 196, 24, {
        { id = "ACCOUNTS", label = "Escrow & Tabs" },
        { id = "JOURNAL",  label = "Host Journal" },
    }, function(val)
        self.hostSubTab = val
        self.scrollOffset = 0
        self:Refresh()
    end, { gold = true, font = T.F.small })
    seg:SetPoint("LEFT", subBar, "LEFT", 0, 0)
    self.hostSubSeg = seg

    local cashNextBtn = T:Button(subBar, "gold", "S", "Cash Out Next", { width = 122, height = 24 })
    cashNextBtn:SetPoint("RIGHT", subBar, "RIGHT", 0, 0)
    cashNextBtn:SetScript("OnClick", function()
        FG:PlaySound("COIN")
        local accts = self:GetHostLedgerEntries()
        for i = 1, #accts do
            local a = accts[i]
            if (a.bankBal or 0) > 0 then
                FG.Trade:OpenTradeWithPlayer(a.name, "HOST_CASHOUT", a.bankBal)
                return
            end
        end
    end)
    cashNextBtn:SetTooltip("Cash Out Next Player", "Opens trade with the highest-priority player you owe Table Bank gold to (cash-out requests first).")
    self.hostCashNextBtn = cashNextBtn

    -- Sub-view A: Host Accounts & Owed Tabs Table (9 visible rows x 28px)
    local acctCols = {
        { key = "player",  label = "PLAYER",  x = 12,  w = 162 },
        { key = "status",  label = "STATUS",  x = 180, w = 104 },
        { key = "balance", label = "BALANCE", x = 290, w = 116 },
        { key = "actions", label = "SETTLE",  x = 412, w = 188, align = "RIGHT" },
    }
    local acctTbl = T:Table(p, 608, acctCols, ROW_HEIGHT, HOST_ACCT_ROWS, function(delta)
        self:ScrollBy(-delta * 2)
    end, {
        insetBg = true,
        emptyIcon = FG.ICONS.COIN,
        emptyTitle = "All settled — $0 Host Escrow owed",
        emptyHint = "When you host tables, player chip stacks, cash-out requests, and IOUs are tracked here.",
    })
    acctTbl:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -102)

    for i = 1, HOST_ACCT_ROWS do
        local row = acctTbl.rows[i]
        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.nameTxt:SetWidth(162)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.statusChip = T:Chip(row, "STACK", "emerald", { dot = true, height = 19 })
        row.statusChip:SetPoint("LEFT", row, "LEFT", 180, 0)

        row.balTxt = row:CreateFontString(nil, "OVERLAY")
        row.balTxt:SetFontObject(T.F.num)
        row.balTxt:SetPoint("LEFT", row, "LEFT", 290, 0)
        row.balTxt:SetWidth(116)
        row.balTxt:SetJustifyH("LEFT")
        row.balTxt:SetWordWrap(false)

        row.clearBtn = T:Button(row, "danger", "S", "Clear", { width = 50, height = 20 })
        row.clearBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.clearBtn:Hide()

        row.cashBtn = T:Button(row, "gold", "S", "Cash out", { width = 68, height = 20 })
        row.cashBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.cashBtn:Hide()

        row.depBtn = T:Button(row, "secondary", "S", "Deposit", { width = 58, height = 20 })
        row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -4, 0)
        row.depBtn:Hide()
    end
    self.hostAcctTable = acctTbl

    -- Sub-view B: Host Financial Journal Table (11 visible rows x 22px)
    local jrnCols = {
        { key = "time",   label = "TIME",   x = 10,  w = 56  },
        { key = "type",   label = "TYPE",   x = 70,  w = 78  },
        { key = "player", label = "PLAYER", x = 152, w = 112 },
        { key = "amount", label = "AMOUNT", x = 268, w = 102 },
        { key = "note",   label = "NOTE",   x = 374, w = 224 },
    }
    local jrnTbl = T:Table(p, 608, jrnCols, 22, HOST_JRN_ROWS, function(delta)
        self:ScrollBy(-delta * 2)
    end, {
        headerH = 22,
        insetBg = true,
        emptyIcon = FG.ICONS.BOOK,
        emptyTitle = "No Host journal entries yet",
        emptyHint = "Deposits, bets, wins, host rakes, and cash-outs are logged automatically.",
    })
    jrnTbl:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -102)

    for i = 1, HOST_JRN_ROWS do
        local row = jrnTbl.rows[i]
        row.timeTxt = row:CreateFontString(nil, "OVERLAY")
        row.timeTxt:SetFontObject(T.F.small)
        row.timeTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        row.timeTxt:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.timeTxt:SetWidth(56)

        row.typeChip = T:Chip(row, "TX", "neutral", { height = 17 })
        row.typeChip:SetPoint("LEFT", row, "LEFT", 70, 0)

        row.whoTxt = row:CreateFontString(nil, "OVERLAY")
        row.whoTxt:SetFontObject(T.F.small)
        row.whoTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        row.whoTxt:SetPoint("LEFT", row, "LEFT", 152, 0)
        row.whoTxt:SetWidth(112)
        row.whoTxt:SetWordWrap(false)

        row.amtTxt = row:CreateFontString(nil, "OVERLAY")
        row.amtTxt:SetFontObject(T.F.num)
        row.amtTxt:SetPoint("LEFT", row, "LEFT", 268, 0)
        row.amtTxt:SetWidth(102)

        row.noteTxt = row:CreateFontString(nil, "OVERLAY")
        row.noteTxt:SetFontObject(T.F.small)
        row.noteTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        row.noteTxt:SetPoint("LEFT", row, "LEFT", 374, 0)
        row.noteTxt:SetWidth(224)
        row.noteTxt:SetWordWrap(false)
    end
    jrnTbl:Hide()
    self.hostJrnTable = jrnTbl

    p:Hide()
end

---------------------------------------------------------------------
-- Tab 2: Round History
---------------------------------------------------------------------
function Stats:BuildHistoryTab(parent)
    local T = FG.Theme
    local cols = {
        { key = "when",   label = "WHEN",            x = 12,  w = 78  },
        { key = "game",   label = "GAME",            x = 94,  w = 112 },
        { key = "opp",    label = "OPPONENTS / POT", x = 210, w = 166 },
        { key = "result", label = "RESULT",          x = 382, w = 104 },
        { key = "net",    label = "NET",             x = 492, w = 104, align = "RIGHT" },
    }
    local tbl = T:Table(parent, 608, cols, ROW_HEIGHT, VISIBLE_ROWS, function(delta)
        self:ScrollBy(-delta * 2)
    end, {
        insetBg = true,
        emptyIcon = FG.ICONS.DICE,
        emptyTitle = "No rounds logged yet",
        emptyHint = "Completed rounds are automatically recorded here.",
    })
    tbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    for i = 1, VISIBLE_ROWS do
        local row = tbl.rows[i]
        row.tsTxt = row:CreateFontString(nil, "OVERLAY")
        row.tsTxt:SetFontObject(T.F.small)
        row.tsTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        row.tsTxt:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.tsTxt:SetWidth(78)
        row.tsTxt:SetJustifyH("LEFT")
        row.tsTxt:SetWordWrap(false)

        row.gameIcon = row:CreateTexture(nil, "ARTWORK")
        row.gameIcon:SetSize(16, 16)
        row.gameIcon:SetPoint("LEFT", row, "LEFT", 94, 0)
        row.gameIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        row.gameTxt = row:CreateFontString(nil, "OVERLAY")
        row.gameTxt:SetFontObject(T.F.body)
        row.gameTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        row.gameTxt:SetPoint("LEFT", row.gameIcon, "RIGHT", 6, 0)
        row.gameTxt:SetWidth(90)
        row.gameTxt:SetJustifyH("LEFT")
        row.gameTxt:SetWordWrap(false)

        row.oppTxt = row:CreateFontString(nil, "OVERLAY")
        row.oppTxt:SetFontObject(T.F.small)
        row.oppTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        row.oppTxt:SetPoint("LEFT", row, "LEFT", 210, 0)
        row.oppTxt:SetWidth(166)
        row.oppTxt:SetJustifyH("LEFT")
        row.oppTxt:SetWordWrap(false)

        row.resChip = T:Chip(row, "WIN", "emerald", { height = 18, rawCase = true })
        row.resChip:SetPoint("LEFT", row, "LEFT", 382, 0)

        row.netTxt = row:CreateFontString(nil, "OVERLAY")
        row.netTxt:SetFontObject(T.F.num)
        row.netTxt:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.netTxt:SetWidth(104)
        row.netTxt:SetJustifyH("RIGHT")
        row.netTxt:SetWordWrap(false)
    end

    tbl:Hide()
    self.historyTable = tbl
end

---------------------------------------------------------------------
-- Tab 3: Lifetime Summary (Inspect Banner + 4 KPIs + Profit/Loss Graph + By-Game Table)
---------------------------------------------------------------------
function Stats:BuildSummaryTab(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.tabSummary = p

    -- Top Profile Inspect Banner (shown when clicking a teammate from Guild tab, or compact self label!)
    local profBar = CreateFrame("Frame", nil, p)
    profBar:SetSize(608, 26)
    profBar:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    T:Fill(profBar, { 0.05, 0.07, 0.11, 0.86 }, "BACKGROUND", -5, 1)
    profBar._border = T:Border(profBar, T.C.line2, 1, 1)

    local profTxt = profBar:CreateFontString(nil, "OVERLAY")
    profTxt:SetFontObject(T.F.h2)
    profTxt:SetPoint("LEFT", profBar, "LEFT", 10, 0)
    profTxt:SetWidth(420)
    profTxt:SetJustifyH("LEFT")
    profTxt:SetWordWrap(false)
    profBar.text = profTxt

    local backMeBtn = T:Button(profBar, "primary", "S", "My Summary", { width = 92, height = 20 })
    backMeBtn:SetPoint("RIGHT", profBar, "RIGHT", -6, 0)
    backMeBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        self.inspectedMemberName = nil
        self:Refresh()
    end)
    backMeBtn:Hide()
    profBar.meBtn = backMeBtn
    self.summaryProfileBar = profBar

    -- 4 KPI Tiles (146 x 64, gap 8 = 608)
    self.kpiNet = T:KPI(p, 146, 64, "CAREER NET", T.C.gold)
    self.kpiNet:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -32)
    self.kpiWon = T:KPI(p, 146, 64, "TOTAL WON", T.C.emerald)
    self.kpiWon:SetPoint("LEFT", self.kpiNet, "RIGHT", 8, 0)
    self.kpiLost = T:KPI(p, 146, 64, "TOTAL LOST", T.C.crimson)
    self.kpiLost:SetPoint("LEFT", self.kpiWon, "RIGHT", 8, 0)
    self.kpiBest = T:KPI(p, 146, 64, "BEST WIN", T.C.gold)
    self.kpiBest:SetPoint("LEFT", self.kpiLost, "RIGHT", 8, 0)

    -- Interactive Profit / Loss Equity Curve Graph (608 x 126 at y = -104)
    local graphCard = CreateFrame("Frame", nil, p)
    graphCard:SetSize(608, 126)
    graphCard:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -104)
    T:Fill(graphCard, { 0.03, 0.04, 0.06, 0.90 }, "BACKGROUND", -6, 1)
    T:Border(graphCard, T.C.line2, 1, 1)

    local gHdr = graphCard:CreateFontString(nil, "OVERLAY")
    gHdr:SetFontObject(T.F.label)
    gHdr:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    gHdr:SetPoint("TOPLEFT", graphCard, "TOPLEFT", 10, -7)
    gHdr:SetText("PROFIT / LOSS GRAPH")
    graphCard.hdr = gHdr

    local gEndChip = T:Chip(graphCard, "0g", "neutral", { height = 17, rawCase = true, font = T.F.small })
    gEndChip:SetPoint("TOPRIGHT", graphCard, "TOPRIGHT", -10, -5)
    graphCard.endChip = gEndChip

    -- Y-Axis Labels (Max / Zero / Min)
    local yTop = graphCard:CreateFontString(nil, "OVERLAY")
    yTop:SetFontObject(T.F.small)
    yTop:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 0.85)
    yTop:SetPoint("TOPLEFT", graphCard, "TOPLEFT", 6, -24)
    yTop:SetWidth(60)
    yTop:SetJustifyH("RIGHT")
    graphCard.yTop = yTop

    local yZero = graphCard:CreateFontString(nil, "OVERLAY")
    yZero:SetFontObject(T.F.small)
    yZero:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 0.9)
    yZero:SetWidth(60)
    yZero:SetJustifyH("RIGHT")
    yZero:SetText("0g")
    graphCard.yZero = yZero

    local yBot = graphCard:CreateFontString(nil, "OVERLAY")
    yBot:SetFontObject(T.F.small)
    yBot:SetTextColor(T.C.crimsonText[1], T.C.crimsonText[2], T.C.crimsonText[3], 0.85)
    yBot:SetPoint("BOTTOMLEFT", graphCard, "BOTTOMLEFT", 6, 8)
    yBot:SetWidth(60)
    yBot:SetJustifyH("RIGHT")
    graphCard.yBot = yBot

    -- Plot Canvas (524 x 92 inside graphCard at x = 72, y = -26)
    local canvas = CreateFrame("Frame", nil, graphCard)
    canvas:SetSize(524, 92)
    canvas:SetPoint("TOPLEFT", graphCard, "TOPLEFT", 72, -26)
    if canvas.SetClipsChildren then canvas:SetClipsChildren(true) end
    T:Fill(canvas, { 0.02, 0.03, 0.04, 0.65 }, "BACKGROUND", -5, 0)
    T:Border(canvas, { 1, 1, 1, 0.06 }, 1, 0)
    graphCard.canvas = canvas

    -- Subtle gridlines & dynamic 0g baseline
    local gridTop = canvas:CreateTexture(nil, "BACKGROUND", nil, -3)
    gridTop:SetTexture("Interface\\Buttons\\WHITE8X8")
    gridTop:SetPoint("TOPLEFT", canvas, "TOPLEFT", 1, -12)
    gridTop:SetPoint("TOPRIGHT", canvas, "TOPRIGHT", -1, -12)
    gridTop:SetHeight(1)
    gridTop:SetVertexColor(1, 1, 1, 0.05)

    local gridBot = canvas:CreateTexture(nil, "BACKGROUND", nil, -3)
    gridBot:SetTexture("Interface\\Buttons\\WHITE8X8")
    gridBot:SetPoint("BOTTOMLEFT", canvas, "BOTTOMLEFT", 1, 12)
    gridBot:SetPoint("BOTTOMRIGHT", canvas, "BOTTOMRIGHT", -1, 12)
    gridBot:SetHeight(1)
    gridBot:SetVertexColor(1, 1, 1, 0.05)

    local zeroLine = canvas:CreateTexture(nil, "BACKGROUND", nil, -2)
    zeroLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    zeroLine:SetHeight(1)
    zeroLine:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.35)
    graphCard.zeroLine = zeroLine

    local emptyLbl = canvas:CreateFontString(nil, "OVERLAY")
    emptyLbl:SetFontObject(T.F.small)
    emptyLbl:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    emptyLbl:SetPoint("CENTER", canvas, "CENTER", 0, 0)
    emptyLbl:SetText("Play a round to plot your Profit / Loss curve!")
    graphCard.emptyLbl = emptyLbl

    -- Pool of 27 rotated connecting line segments + 28 vertical area bars + 28 interactive hoverable dots!
    graphCard.segs = {}
    graphCard.bars = {}
    graphCard.dots = {}
    for i = 1, 28 do
        if i < 28 then
            local seg = canvas:CreateTexture(nil, "ARTWORK", nil, 2)
            seg:SetTexture("Interface\\Buttons\\WHITE8X8")
            seg:SetHeight(2)
            seg:Hide()
            graphCard.segs[i] = seg
        end
        local bar = canvas:CreateTexture(nil, "ARTWORK", nil, 0)
        bar:SetTexture("Interface\\Buttons\\WHITE8X8")
        bar:Hide()
        graphCard.bars[i] = bar

        local dot = CreateFrame("Button", nil, canvas)
        dot:SetSize(10, 10)
        local dTex = dot:CreateTexture(nil, "OVERLAY", nil, 3)
        dTex:SetSize(6, 6)
        dTex:SetPoint("CENTER")
        dTex:SetTexture("Interface\\Buttons\\WHITE8X8")
        T:Circle(dTex)
        dot.tex = dTex
        dot:SetScript("OnEnter", function(selfD)
            if selfD._ttTitle then
                GameTooltip:SetOwner(selfD, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(selfD._ttTitle, 1, 0.92, 0.72)
                if selfD._ttBody then GameTooltip:AddLine(selfD._ttBody, 0.85, 0.90, 0.95) end
                GameTooltip:Show()
            end
        end)
        dot:SetScript("OnLeave", function() GameTooltip:Hide() end)
        dot:Hide()
        graphCard.dots[i] = dot
    end
    self.profitGraph = graphCard

    -- Real multi-column BY GAME Table (6 rows x 26px + 24px header = 180px at y = -238)
    local cols = {
        { key = "game",    label = "BY GAME",  x = 12,  w = 166 },
        { key = "played",  label = "PLAYED",   x = 184, w = 56, align = "CENTER" },
        { key = "record",  label = "W-L-T",    x = 248, w = 88  },
        { key = "winrate", label = "WIN RATE", x = 342, w = 136 },
        { key = "net",     label = "NET",      x = 484, w = 112, align = "RIGHT" },
    }
    local tbl = T:Table(p, 608, cols, 26, #FG.GAME_ORDER, nil, { insetBg = true })
    tbl:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -238)

    self.summaryRows = {}
    for idx, gid in ipairs(FG.GAME_ORDER) do
        local info = FG.GAME_INFO[gid]
        local row = tbl.rows[idx]
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.icon:SetTexture(info.icon)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        row.nameTxt:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.nameTxt:SetWidth(138)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)
        row.nameTxt:SetText(info.display or info.name)

        row.playedTxt = row:CreateFontString(nil, "OVERLAY")
        row.playedTxt:SetFontObject(T.F.num)
        row.playedTxt:SetPoint("LEFT", row, "LEFT", 184, 0)
        row.playedTxt:SetWidth(56)
        row.playedTxt:SetJustifyH("CENTER")

        row.wltTxt = row:CreateFontString(nil, "OVERLAY")
        row.wltTxt:SetFontObject(T.F.num)
        row.wltTxt:SetPoint("LEFT", row, "LEFT", 248, 0)
        row.wltTxt:SetWidth(88)
        row.wltTxt:SetJustifyH("LEFT")

        local track = CreateFrame("Frame", nil, row)
        track:SetSize(82, 6)
        track:SetPoint("LEFT", row, "LEFT", 342, 0)
        T:Fill(track, T.C.bg2, "BACKGROUND", -4, 0)
        local fill = track:CreateTexture(nil, "ARTWORK")
        fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        fill:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0)
        fill:SetHeight(6)
        fill:SetWidth(1)
        fill:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 1)
        row.barFill = fill

        row.pctTxt = row:CreateFontString(nil, "OVERLAY")
        row.pctTxt:SetFontObject(T.F.small)
        row.pctTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        row.pctTxt:SetPoint("LEFT", track, "RIGHT", 8, 0)

        row.netTxt = row:CreateFontString(nil, "OVERLAY")
        row.netTxt:SetFontObject(T.F.num)
        row.netTxt:SetPoint("RIGHT", row, "RIGHT", -10, 0)
        row.netTxt:SetWidth(112)
        row.netTxt:SetJustifyH("RIGHT")

        row:Show()
        self.summaryRows[gid] = row
    end

    -- Danger Zone Footer (shown ONLY for your own Summary!)
    local div = T:Line(p, true, nil, T.C.line1)
    div:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 32)
    div:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 32)
    self.summaryDangerDiv = div

    local dHint = p:CreateFontString(nil, "OVERLAY")
    dHint:SetFontObject(T.F.small)
    dHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    dHint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 2, 8)
    dHint:SetText("Resets stats and history for this character (preserves active Table Bank escrow).")
    self.summaryDangerHint = dHint

    local resetBtn = T:Button(p, "danger", "S", "Reset ledger", { width = 126, height = 22 })
    resetBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 4)
    resetBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if not self.resetConfirm then
            self.resetConfirm = true
            resetBtn:SetLabel("Click again to reset")
            FG:After(4, function()
                self.resetConfirm = false
                if resetBtn then resetBtn:SetLabel("Reset ledger") end
            end)
        else
            self.resetConfirm = false
            resetBtn:SetLabel("Reset ledger")
            FG.Ledger:ResetAll()
        end
    end)
    self.resetBtn = resetBtn

    p:Hide()
end

---------------------------------------------------------------------
-- Tab 4: Guild Leaderboard (Synced Across Guild · Click Any Member for Summary + Graph!)
---------------------------------------------------------------------
function Stats:BuildGuildTab(parent)
    local T = FG.Theme
    local cols = {
        { key = "rank",    label = "#",         x = 10,  w = 34  },
        { key = "member",  label = "GUILDMATE", x = 46,  w = 180 },
        { key = "record",  label = "W-L-T",     x = 232, w = 92  },
        { key = "winrate", label = "WIN %",     x = 330, w = 64  },
        { key = "net",     label = "NET P/L",   x = 400, w = 116, align = "RIGHT" },
        { key = "inspect", label = "",          x = 522, w = 78,  align = "RIGHT" },
    }
    local tbl = T:Table(parent, 608, cols, ROW_HEIGHT, VISIBLE_ROWS, function(delta)
        self:ScrollBy(-delta * 2)
    end, {
        insetBg = true,
        emptyIcon = FG.ICONS.CROWN,
        emptyTitle = "No guild stats synced yet",
        emptyHint = "Click Sync Guild to pull Gamble Mate ledgers from online guildmates.",
    })
    tbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    for i = 1, VISIBLE_ROWS do
        local row = tbl.rows[i]
        row.rankTxt = row:CreateFontString(nil, "OVERLAY")
        row.rankTxt:SetFontObject(T.F.num)
        row.rankTxt:SetPoint("LEFT", row, "LEFT", 10, 0)
        row.rankTxt:SetWidth(34)
        row.rankTxt:SetJustifyH("LEFT")

        row.dot = T:StatusDot(row, "emerald", 6)
        row.dot:SetPoint("LEFT", row, "LEFT", 46, 0)

        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetPoint("LEFT", row.dot, "RIGHT", 6, 0)
        row.nameTxt:SetWidth(166)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.wltTxt = row:CreateFontString(nil, "OVERLAY")
        row.wltTxt:SetFontObject(T.F.num)
        row.wltTxt:SetPoint("LEFT", row, "LEFT", 232, 0)
        row.wltTxt:SetWidth(92)
        row.wltTxt:SetJustifyH("LEFT")

        row.pctTxt = row:CreateFontString(nil, "OVERLAY")
        row.pctTxt:SetFontObject(T.F.small)
        row.pctTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        row.pctTxt:SetPoint("LEFT", row, "LEFT", 330, 0)
        row.pctTxt:SetWidth(64)

        row.netTxt = row:CreateFontString(nil, "OVERLAY")
        row.netTxt:SetFontObject(T.F.num)
        row.netTxt:SetPoint("LEFT", row, "LEFT", 400, 0)
        row.netTxt:SetWidth(116)
        row.netTxt:SetJustifyH("RIGHT")

        row.viewBtn = T:Button(row, "secondary", "S", "Summary", { width = 66, height = 20 })
        row.viewBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)

        -- Clicking anywhere on a guildmate row opens their Summary + Profit/Loss Graph!
        row:SetScript("OnMouseUp", function(selfR)
            if selfR._guildProfile then
                FG:PlaySound("CLICK")
                self:InspectGuildMember(selfR._guildProfile)
            end
        end)
    end

    tbl:Hide()
    self.guildTable = tbl
end

function Stats:InspectGuildMember(profile)
    if not profile then return end
    if FG:IsMe(profile.name) then
        self.inspectedMemberName = nil
    else
        self.inspectedMemberName = FG:NormalizeName(profile.name)
    end
    self.activeTab = "SUMMARY"
    self:Refresh()
end

function Stats:GetHostLedgerEntries()
    local G = FG.Games
    local db = FG:GetCharDB()
    local seen = {}
    local list = {}

    -- 1. All Table Bank escrow balances (persisted across reloads & closed tables!)
    local bankAccts = FG.Ledger and FG.Ledger:GetSortedBankAccounts() or {}
    for i = 1, #bankAccts do
        local a = bankAccts[i]
        if a and a.name and not FG:IsMe(a.name) and (a.balance or 0) ~= 0 then
            local pRec = db and db.players and db.players[a.name]
            seen[a.name] = true
            table.insert(list, {
                name = a.name,
                bankBal = a.balance or 0,
                owedCopper = (pRec and pRec.owedCopper) or 0,
                cashReq = (G and G.cashoutRequests and G.cashoutRequests[a.name]) and true or false,
            })
        end
    end

    -- 2. Any legacy/unpaid 1v1 IOU tabs
    for name, rec in pairs((db and db.players) or {}) do
        if not seen[name] and not FG:IsMe(name) and (rec.owedCopper or 0) ~= 0 then
            seen[name] = true
            table.insert(list, {
                name = name,
                bankBal = 0,
                owedCopper = rec.owedCopper or 0,
                cashReq = false,
            })
        end
    end

    table.sort(list, function(a, b)
        if a.cashReq ~= b.cashReq then return a.cashReq end
        local aPos = (a.bankBal > 0)
        local bPos = (b.bankBal > 0)
        if aPos ~= bPos then return aPos end
        local aMag = math.abs(a.bankBal) + math.abs(a.owedCopper)
        local bMag = math.abs(b.bankBal) + math.abs(b.owedCopper)
        if aMag ~= bMag then return aMag > bMag end
        return a.name < b.name
    end)
    return list
end

---------------------------------------------------------------------
-- Scrolling & Refresh
---------------------------------------------------------------------
function Stats:GetCurrentListCount()
    local db = FG:GetCharDB()
    if self.activeTab == "HISTORY" then
        return #(db and db.history or {})
    elseif self.activeTab == "GUILD" then
        return #(FG.Ledger:GetSortedGuildLeaderboard())
    elseif self.activeTab == "HOST" then
        if self.hostSubTab == "JOURNAL" then
            return #(FG.Ledger and FG.Ledger:GetJournal() or {})
        else
            return #(self:GetHostLedgerEntries())
        end
    end
    return 0
end

function Stats:GetCurrentVisibleRows()
    if self.activeTab == "HOST" then
        return (self.hostSubTab == "JOURNAL") and HOST_JRN_ROWS or HOST_ACCT_ROWS
    end
    return VISIBLE_ROWS
end

function Stats:ScrollBy(delta)
    local total = self:GetCurrentListCount()
    local vis = self:GetCurrentVisibleRows()
    local maxOffset = math.max(0, total - vis)
    self.scrollOffset = math.max(0, math.min(maxOffset, (self.scrollOffset or 0) + delta))
    self:Refresh()
end

function Stats:Refresh()
    local T = FG.Theme
    if not self.frame then return end
    local db = FG:GetCharDB()
    if not db then return end

    local sum = db.summary or {}
    local netTotal = (sum.totalWonCopper or 0) - (sum.totalLostCopper or 0)
    self.simChip:SetShown(FG.simMode and true or false)
    local nCol = (netTotal > 0 and T.C.emeraldText) or (netTotal < 0 and T.C.crimsonText) or T.C.text
    self.netStat:SetValue(FG:FormatMoneyUI(netTotal, true, 12), nCol)

    local G = FG.Games
    local hasSession = G and G:HasActiveSession()
    local isHost = G and G:IsHost()
    local isSimPlayer = (FG.simMode and FG.simAsPlayer) and true or false
    local isPlayerAtOtherTable = (hasSession and not isHost) or isSimPlayer

    -- Hide Host tab strictly in Sim Player Mode (so simulated players never see Jaina's bot escrow);
    -- in live WoW, Hosts (and anyone with saved Host escrow) can always open the Host tab!
    local canShowHostTab = not isSimPlayer
    if self.tabBtns["HOST"] then
        self.tabBtns["HOST"]:SetShown(canShowHostTab)
    end
    if not canShowHostTab and self.activeTab == "HOST" then
        self.activeTab = "SUMMARY"
    end

    if isPlayerAtOtherTable then
        local me = hasSession and G:GetMyPlayerEntry() or nil
        local myBal = (me and me.bankCopper) or 0
        if myBal > 0 then
            self.escrowChip:SetText("YOUR STACK " .. FG:FormatMoneyPlain(myBal))
            self.escrowChip:Show()
        else
            self.escrowChip:Hide()
        end
    else
        local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
        if liab > 0 then
            self.escrowChip:SetText("HOST ESCROW " .. FG:FormatMoneyPlain(liab))
            self.escrowChip:Show()
        else
            self.escrowChip:Hide()
        end
    end

    local showGuildSync = (self.activeTab == "GUILD")
    if self.syncGuildBtn then
        self.syncGuildBtn:SetShown(showGuildSync)
    end
    if showGuildSync then
        self.escrowChip:Hide()
    end

    for id, btn in pairs(self.tabBtns) do
        btn:SetActive(id == self.activeTab)
    end

    self.historyTable:SetShown(self.activeTab == "HISTORY")
    self.tabSummary:SetShown(self.activeTab == "SUMMARY")
    if self.guildTable then self.guildTable:SetShown(self.activeTab == "GUILD") end
    if self.tabHost then self.tabHost:SetShown(self.activeTab == "HOST") end

    local showPager = (self.activeTab == "HISTORY" or self.activeTab == "GUILD" or self.activeTab == "HOST")
    self.prevBtn:SetShown(showPager)
    self.nextBtn:SetShown(showPager)
    self.scrollInfo:SetShown(showPager)

    if self.activeTab == "HISTORY" then
        self:RefreshHistoryTab()
    elseif self.activeTab == "GUILD" then
        self:RefreshGuildTab()
    elseif self.activeTab == "HOST" then
        self:RefreshHostTab()
    else
        self:RefreshSummaryTab()
    end
end

function Stats:RefreshHostTab()
    local T = FG.Theme
    local G = FG.Games
    local entries = self:GetHostLedgerEntries()
    local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
    local liquidity = G and G:IsAuthority() and G:GetHostLiquidityStatus()
    if liquidity then liab = liquidity.obligations end
    local freeGold = liquidity and liquidity.freeGold
        or (G and G.GetHostBankrollCopper and G:GetHostBankrollCopper() or ((GetMoney and GetMoney()) or 0)) - liab

    local owedCount, reqCount = 0, 0
    for i = 1, #entries do
        if (entries[i].bankBal or 0) > 0 then owedCount = owedCount + 1 end
        if entries[i].cashReq then reqCount = reqCount + 1 end
    end

    self.hostKpiEscrow:SetData(FG:FormatMoneyUI(liab, false, 12), "Total chips held", T.C.goldText, T.C.gold)
    self.hostKpiCount:SetData(tostring(owedCount), reqCount > 0 and (reqCount .. " requested cash-out!") or "Active escrow stacks", reqCount > 0 and T.C.goldText or T.C.azureText, reqCount > 0 and T.C.gold or T.C.azure)
    self.hostKpiFree:SetData(FG:FormatMoneyUI(freeGold, freeGold < 0, 12), "After escrow and wagers", freeGold >= 0 and T.C.emeraldText or T.C.crimsonText, freeGold >= 0 and T.C.emerald or T.C.crimson)

    if self.hostSubSeg then self.hostSubSeg:SetSelected(self.hostSubTab) end
    if self.hostCashNextBtn then
        self.hostCashNextBtn:SetShown(self.hostSubTab == "ACCOUNTS")
        self.hostCashNextBtn:SetEnabledState(owedCount > 0)
        self.hostCashNextBtn:SetLabel(reqCount > 0 and ("Cash Out (" .. reqCount .. "!)") or "Cash Out Next")
    end

    local isJrn = (self.hostSubTab == "JOURNAL")
    self.hostAcctTable:SetShown(not isJrn)
    self.hostJrnTable:SetShown(isJrn)

    if isJrn then
        local journal = FG.Ledger and FG.Ledger:GetJournal() or {}
        local total = #journal
        local maxOffset = math.max(0, total - HOST_JRN_ROWS)
        if self.scrollOffset > maxOffset then self.scrollOffset = maxOffset end
        self.hostJrnTable:SetEmptyShown(total == 0)
        self.hostJrnTable:UpdateScroll(self.scrollOffset, total)
        self.prevBtn:SetEnabledState(self.scrollOffset > 0)
        self.nextBtn:SetEnabledState(self.scrollOffset < maxOffset)
        self.scrollInfo:SetText(total > 0 and string.format("Host Journal · %d-%d of %d entries",
            self.scrollOffset + 1, math.min(total, self.scrollOffset + HOST_JRN_ROWS), total) or "No Host journal entries yet")

        local typeTones = {
            DEPOSIT = "emerald", CASHOUT = "gold", WIN = "emerald", BET = "neutral",
            RAKE = "gold", REFUND = "azure", ADJUST = "azure", DEBT = "crimson",
        }
        for i = 1, HOST_JRN_ROWS do
            local row = self.hostJrnTable.rows[i]
            local j = journal[self.scrollOffset + i]
            if j then
                row:SetTone(nil)
                local tsStr = (date and j.ts and j.ts > 0) and date("%H:%M", j.ts) or "--:--"
                row.timeTxt:SetText(tsStr)
                local tKey = j.type or "TX"
                row.typeChip:SetTone(typeTones[tKey] or "neutral")
                row.typeChip:SetText(tKey)
                local who = (j.counterparty and j.counterparty ~= "") and FG:ShortName(j.counterparty) or "-"
                row.whoTxt:SetText(who)
                T:SetMoneyText(row.amtTxt, FG:FormatMoneyUI(j.copper or 0, true, 11))
                row.noteTxt:SetText(j.note or "")
                row._tooltipTitle = tKey .. " · " .. who
                row._tooltipBody = (j.note or "") .. " (" .. FG:FormatMoneyPlain(j.copper or 0, true) .. ")"
                row:Show()
            else
                row:Hide()
            end
        end
        return
    end

    -- Host Escrow Accounts & Owed Tabs View
    local total = #entries
    local maxOffset = math.max(0, total - HOST_ACCT_ROWS)
    if self.scrollOffset > maxOffset then self.scrollOffset = maxOffset end
    self.hostAcctTable:SetEmptyShown(total == 0)
    self.hostAcctTable:UpdateScroll(self.scrollOffset, total)
    self.prevBtn:SetEnabledState(self.scrollOffset > 0)
    self.nextBtn:SetEnabledState(self.scrollOffset < maxOffset)
    self.scrollInfo:SetText(total > 0 and string.format("Host Book · %d-%d of %d accounts with balances",
        self.scrollOffset + 1, math.min(total, self.scrollOffset + HOST_ACCT_ROWS), total) or "All Host balances settled!")

    local defBet = (G and G.state and G.state.betCopper) or FG:GetSetting("defaultBetCopper", 100000)
    for i = 1, HOST_ACCT_ROWS do
        local row = self.hostAcctTable.rows[i]
        local e = entries[self.scrollOffset + i]
        if e then
            local pName = e.name
            local bankBal = e.bankBal or 0
            local owed = e.owedCopper or 0

            row:SetTone(e.cashReq and "cashReq" or nil)
            local r, g, b = FG:GetClassColorRGB(pName)
            row.nameTxt:SetTextColor(r, g, b, 1)
            row.nameTxt:SetText(FG:ShortName(pName))

            row.depBtn:Hide()
            row.cashBtn:Hide()
            row.clearBtn:Hide()

            if bankBal > 0 then
                T:SetMoneyText(row.balTxt, FG:FormatMoneyUI(bankBal, false, 12))
                if e.cashReq then
                    row.statusChip:SetTone("gold")
                    row.statusChip:SetText("CASH-OUT")
                    row.statusChip:SetPulse(true)
                else
                    row.statusChip:SetTone("emerald")
                    row.statusChip:SetText("OWED")
                    row.statusChip:SetPulse(false)
                end
                row.cashBtn:SetVariant("gold")
                row.cashBtn:SetLabel("Cash out")
                row.cashBtn:ClearAllPoints()
                row.cashBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.cashBtn:SetScript("OnClick", function()
                    FG:PlaySound("COIN")
                    FG.Trade:OpenTradeWithPlayer(pName, "HOST_CASHOUT", bankBal)
                end)
                row.cashBtn:Show()

                row.depBtn:ClearAllPoints()
                row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -4, 0)
                row.depBtn:SetScript("OnClick", function()
                    if not G:IsHost() then return end
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(pName, "DEPOSIT", defBet)
                end)
                row.depBtn:SetShown(G and G:IsHost())
            elseif bankBal < 0 then
                T:SetMoneyText(row.balTxt, FG:FormatMoneyUI(bankBal, true, 12))
                row.statusChip:SetTone("crimson")
                row.statusChip:SetText("IOU")
                row.statusChip:SetPulse(false)
                row.cashBtn:SetVariant("gold")
                row.cashBtn:SetLabel("Collect")
                row.cashBtn:ClearAllPoints()
                row.cashBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.cashBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(pName, "HOST_COLLECT", math.abs(bankBal))
                end)
                row.cashBtn:Show()
            elseif owed ~= 0 then
                T:SetMoneyText(row.balTxt, FG:FormatMoneyUI(owed, true, 12))
                row.statusChip:SetTone(owed > 0 and "emerald" or "crimson")
                row.statusChip:SetText(owed > 0 and "OWES YOU" or "YOU OWE")
                row.statusChip:SetPulse(false)
                row.clearBtn:ClearAllPoints()
                row.clearBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                local isConfirm = (self._confirmClearName == pName)
                row.clearBtn:SetLabel(isConfirm and "Sure?" or "Clear")
                row.clearBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    if self._confirmClearName ~= pName then
                        self._confirmClearName = pName
                        self:Refresh()
                        FG:After(4, function()
                            if self._confirmClearName == pName then
                                self._confirmClearName = nil
                                self:Refresh()
                            end
                        end)
                    else
                        self._confirmClearName = nil
                        FG.Ledger:ClearOwed(pName)
                    end
                end)
                row.clearBtn:Show()

                row.cashBtn:SetVariant("secondary")
                row.cashBtn:SetLabel("Trade")
                row.cashBtn:ClearAllPoints()
                row.cashBtn:SetPoint("RIGHT", row.clearBtn, "LEFT", -4, 0)
                row.cashBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(pName, "LEDGER_SETTLE", math.abs(owed))
                end)
                row.cashBtn:Show()
            end

            row._tooltipTitle = FG:ShortName(pName) .. (e.cashReq and " (Requested Cash-Out!)" or "")
            row._tooltipBody = (bankBal > 0)
                and ("You hold " .. FG:FormatMoneyPlain(bankBal) .. " of their chips in Table Bank escrow. Click Cash out to trade them back.")
                or ((bankBal < 0) and ("Player owes you " .. FG:FormatMoneyPlain(math.abs(bankBal)) .. " in Table Bank.") or ("Unsettled tab: " .. FG:FormatMoneyPlain(owed, true)))
            row:Show()
        else
            row:Hide()
        end
    end
end

function Stats:RefreshHistoryTab()
    local T = FG.Theme
    local db = FG:GetCharDB()
    local list = (db and db.history) or {}
    local total = #list
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    if self.scrollOffset > maxOffset then self.scrollOffset = maxOffset end

    self.historyTable:SetEmptyShown(total == 0)
    self.historyTable:UpdateScroll(self.scrollOffset, total)
    self.prevBtn:SetEnabledState(self.scrollOffset > 0)
    self.nextBtn:SetEnabledState(self.scrollOffset < maxOffset)
    self.scrollInfo:SetText(total > 0 and string.format("%d-%d of %d rounds · newest first",
        self.scrollOffset + 1, math.min(total, self.scrollOffset + VISIBLE_ROWS), total) or "")

    for i = 1, VISIBLE_ROWS do
        local row = self.historyTable.rows[i]
        local h = list[self.scrollOffset + i]
        if h then
            row:SetTone(nil)
            local tsStr = (date and h.ts and h.ts > 0) and date("%m/%d %H:%M", h.ts) or "-"
            local info = FG.GAME_INFO[h.game] or { display = h.game or "?", icon = FG.ICONS.COIN }
            row.tsTxt:SetText(tsStr)
            row.gameIcon:SetTexture(info.icon)
            row.gameTxt:SetText(info.display or info.short or "?")
            row.oppTxt:SetText(h.opponent or "-")

            local net = h.netCopper or 0
            local rTone = (net > 0 and "emerald") or (net < 0 and "crimson") or "neutral"
            local rShort = (h.result and #h.result > 14) and (string.sub(h.result, 1, 13) .. "...") or (h.result or (net > 0 and "WIN" or (net < 0 and "LOSS" or "PUSH")))
            row.resChip:SetTone(rTone)
            row.resChip:SetText(rShort)
            T:SetMoneyText(row.netTxt, FG:FormatMoneyUI(net, true, 11))

            row._tooltipTitle = (info.display or h.game or "Round") .. " · " .. tsStr
            row._tooltipBody = (h.opponent or "-") .. "\nResult: " .. (h.result or "-") .. " (" .. FG:FormatMoneyPlain(net, true) .. ")"
            row:Show()
        else
            row:Hide()
        end
    end
end

function Stats:RenderProfitGraph(curve, ownerLabel, rounds)
    local T = FG.Theme
    local gc = self.profitGraph
    if not gc then return end
    local pts = curve or {}
    local n = #pts
    local W, H = 524, 92
    local padX, padY = 12, 12

    for i = 1, 28 do
        if gc.segs[i] then gc.segs[i]:Hide() end
        if gc.bars[i] then gc.bars[i]:Hide() end
        if gc.dots[i] then gc.dots[i]:Hide() end
    end

    if n < 2 then
        gc.emptyLbl:Show()
        gc.yTop:SetText("+10g")
        gc.yBot:SetText("-10g")
        gc.zeroLine:ClearAllPoints()
        gc.zeroLine:SetPoint("LEFT", gc.canvas, "LEFT", 1, 0)
        gc.zeroLine:SetPoint("RIGHT", gc.canvas, "RIGHT", -1, 0)
        gc.yZero:ClearAllPoints()
        gc.yZero:SetPoint("LEFT", gc, "LEFT", 6, -12)
        gc.endChip:SetTone("neutral")
        gc.endChip:SetText("0g")
        return
    end
    gc.emptyLbl:Hide()

    local minV, maxV = 0, 0
    for i = 1, n do
        local v = tonumber(pts[i]) or 0
        if v < minV then minV = v end
        if v > maxV then maxV = v end
    end
    if maxV == minV then
        maxV = minV + 100000
        minV = minV - 100000
    else
        local span = maxV - minV
        maxV = maxV + span * 0.12
        minV = minV - span * 0.12
    end

    local function ValToY(v)
        local frac = (v - minV) / math.max(1, maxV - minV)
        return padY + frac * (H - padY * 2)
    end

    local zeroY = ValToY(0)
    gc.zeroLine:ClearAllPoints()
    gc.zeroLine:SetPoint("BOTTOMLEFT", gc.canvas, "BOTTOMLEFT", 1, math.floor(zeroY))
    gc.zeroLine:SetPoint("BOTTOMRIGHT", gc.canvas, "BOTTOMRIGHT", -1, math.floor(zeroY))

    local function FormatAxisMoney(c)
        local sign = (c > 0 and "+") or (c < 0 and "-") or ""
        local a = math.abs(math.floor(tonumber(c) or 0))
        if a >= 10000 then
            local g = a / 10000
            if g >= 100 then return string.format("%s%dg", sign, math.floor(g + 0.5)) end
            if math.abs(g - math.floor(g + 0.5)) < 0.05 then
                return string.format("%s%dg", sign, math.floor(g + 0.5))
            end
            return string.format("%s%.1fg", sign, g)
        elseif a >= 100 then
            return string.format("%s%ds", sign, math.floor(a / 100 + 0.5))
        end
        return string.format("%s%dc", sign, a)
    end

    gc.yTop:SetText(FormatAxisMoney(maxV))
    gc.yBot:SetText(FormatAxisMoney(minV))
    gc.yZero:ClearAllPoints()
    gc.yZero:SetPoint("BOTTOMLEFT", gc, "BOTTOMLEFT", 6, math.max(18, math.min(92, math.floor(zeroY) + 2)))

    local lastVal = tonumber(pts[n]) or 0
    gc.endChip:SetTone(lastVal > 0 and "emerald" or (lastVal < 0 and "crimson" or "neutral"))
    gc.endChip:SetText(FG:FormatMoneyPlain(lastVal, true))

    local plotW = W - padX * 2
    local stepX = plotW / math.max(1, n - 1)
    local coords = {}
    for i = 1, n do
        local v = tonumber(pts[i]) or 0
        local x = padX + (i - 1) * stepX
        local y = ValToY(v)
        coords[i] = { x = x, y = y, v = v }
    end

    -- Draw soft vertical area tint bars (strictly clamped inside canvas!) & crisp rotated connecting line segments!
    for i = 1, n do
        local c = coords[i]
        local isPos = (c.v >= 0)
        local col = isPos and T.C.emerald or T.C.crimson

        -- Subtle area fill column from 0g baseline to point (capped width + clamped strictly within [2, W-2]!)
        local bar = gc.bars[i]
        if bar then
            local bLow = math.min(zeroY, c.y)
            local bH = math.max(1, math.abs(c.y - zeroY))
            local halfW = math.min(9, math.max(2, math.floor(stepX * 0.28)))
            local xL = math.max(2, math.floor(c.x - halfW))
            local xR = math.min(W - 2, math.floor(c.x + halfW))
            bar:ClearAllPoints()
            bar:SetSize(math.max(2, xR - xL), bH)
            bar:SetPoint("BOTTOMLEFT", gc.canvas, "BOTTOMLEFT", xL, math.floor(bLow))
            bar:SetVertexColor(col[1], col[2], col[3], 0.16)
            bar:Show()
        end

        -- Rotated connecting segment to next point
        if i < n and gc.segs[i] then
            local nxt = coords[i + 1]
            local dx = nxt.x - c.x
            local dy = nxt.y - c.y
            local len = math.sqrt(dx * dx + dy * dy)
            local seg = gc.segs[i]
            local sCol = (nxt.v >= 0) and T.C.emerald or T.C.crimson
            seg:ClearAllPoints()
            seg:SetSize(math.max(2, len + 1), 2)
            seg:SetPoint("CENTER", gc.canvas, "BOTTOMLEFT", (c.x + nxt.x) / 2, (c.y + nxt.y) / 2)
            seg:SetVertexColor(sCol[1], sCol[2], sCol[3], 0.95)
            if seg.SetRotation then
                seg:SetRotation(math.atan2(dy, dx))
            end
            seg:Show()
        end

        -- Interactive hoverable dot
        local dot = gc.dots[i]
        if dot then
            dot:ClearAllPoints()
            dot:SetPoint("CENTER", gc.canvas, "BOTTOMLEFT", math.floor(c.x), math.floor(c.y))
            local isEnd = (i == n)
            dot.tex:SetSize(isEnd and 8 or 5, isEnd and 8 or 5)
            dot.tex:SetVertexColor(isEnd and T.C.gold[1] or col[1], isEnd and T.C.gold[2] or col[2], isEnd and T.C.gold[3] or col[3], 1)
            local point = rounds and rounds[i]
            local game = point and FG.GAME_INFO[point.game]
            dot._ttTitle = (ownerLabel or "Equity") .. (i == 1 and " · Start" or
                (point and (" · Round " .. point.round) or " · Sample"))
            dot._ttBody = "Cumulative net " .. FG:FormatMoneyPlain(c.v, true)
            if game and point.net then
                local stamp = point.ts and point.ts > 0 and date("%m/%d %H:%M", point.ts) or ""
                dot._ttBody = game.name .. " " .. FG:FormatMoneyPlain(point.net, true) .. " · " .. stamp .. "\n" .. dot._ttBody
            end
            dot:Show()
        end
    end
end

function Stats:RefreshGuildTab()
    local T = FG.Theme
    local list = FG.Ledger and FG.Ledger:GetSortedGuildLeaderboard() or {}
    local total = #list
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    if self.scrollOffset > maxOffset then self.scrollOffset = maxOffset end

    self.guildTable:SetEmptyShown(total == 0)
    self.guildTable:UpdateScroll(self.scrollOffset, total)
    self.prevBtn:SetEnabledState(self.scrollOffset > 0)
    self.nextBtn:SetEnabledState(self.scrollOffset < maxOffset)
    local guildTag = FG.simMode and "Sim Guild" or ((GetGuildInfo and GetGuildInfo("player")) or "Guild")
    self.scrollInfo:SetText(total > 0 and string.format("%s · %d-%d of %d synced · Click any member to inspect Summary & Graph",
        guildTag, self.scrollOffset + 1, math.min(total, self.scrollOffset + VISIBLE_ROWS), total) or "")

    for i = 1, VISIBLE_ROWS do
        local row = self.guildTable.rows[i]
        local rec = list[self.scrollOffset + i]
        if rec then
            local rk = self.scrollOffset + i
            local isMe = FG:IsMe(rec.name)
            row:SetTone(isMe and "you" or nil)
            local rkHex = (rk == 1 and T:Hex("gold")) or (rk == 2 and T:Hex("text")) or (rk == 3 and T:Hex("amber")) or T:Hex("muted")
            row.rankTxt:SetText(rkHex .. "#" .. rk .. "|r")
            row.dot:SetTone(rec.online and "emerald" or "neutral")

            local cc = (rec.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[rec.class]) or nil
            if cc then
                row.nameTxt:SetTextColor(cc.r, cc.g, cc.b, 1)
            else
                local r, g, b = FG:GetClassColorRGB(rec.name)
                row.nameTxt:SetTextColor(r, g, b, 1)
            end
            row.nameTxt:SetText(isMe and (FG:ShortName(rec.name) .. " " .. T:Hex("gold") .. "(YOU)|r") or FG:ShortName(rec.name))
            row.wltTxt:SetText(string.format("%s%d|r-%s%d|r-%s%d|r",
                T:Hex("emerald"), rec.wins or 0,
                T:Hex("crimson"), rec.losses or 0,
                T:Hex("muted"), rec.ties or 0))
            local played = rec.played or ((rec.wins or 0) + (rec.losses or 0) + (rec.ties or 0))
            local wp = (played > 0) and math.floor(((rec.wins or 0) / played) * 100 + 0.5) or 0
            row.pctTxt:SetText(played > 0 and (wp .. "%") or "—")
            T:SetMoneyText(row.netTxt, FG:FormatMoneyUI(rec.netCopper or 0, true, 11))

            local targetProf = rec
            row._guildProfile = targetProf
            row.viewBtn:SetScript("OnClick", function()
                FG:PlaySound("CLICK")
                self:InspectGuildMember(targetProf)
            end)
            row._tooltipTitle = FG:ShortName(rec.name) .. (rec.online and " (Online)" or " (Offline)")
            row._tooltipBody = string.format("Record: %dW / %dL / %dT (%d%%) · Net: %s\nClick to view their full Summary & Profit/Loss Graph!",
                rec.wins or 0, rec.losses or 0, rec.ties or 0, wp, FG:FormatMoneyPlain(rec.netCopper or 0, true))
            row:Show()
        else
            row._guildProfile = nil
            row:Hide()
        end
    end
end

function Stats:RefreshSummaryTab()
    local T = FG.Theme
    local prof
    if FG.Ledger and self.inspectedMemberName then
        for _, member in ipairs(FG.Ledger:GetSortedGuildLeaderboard()) do
            if member.name == self.inspectedMemberName then
                prof = member
                break
            end
        end
        if not prof then self.inspectedMemberName = nil end
    end
    local isViewingOther = prof ~= nil
    if not prof and FG.Ledger then prof = FG.Ledger:BuildMyGuildProfile() end

    if self.summaryProfileBar then
        if isViewingOther then
            local cc = (prof.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[prof.class]) or nil
            local hex = cc and string.format("|cFF%02X%02X%02X", math.floor(cc.r * 255), math.floor(cc.g * 255), math.floor(cc.b * 255)) or T:Hex("gold")
            self.summaryProfileBar.text:SetText(T:Hex("muted") .. "GUILD PROFILE:|r " .. hex .. FG:ShortName(prof.name) .. "|r " .. T:Hex("muted") .. "· " .. (prof.online and "Online" or "Synced") .. "|r")
            self.summaryProfileBar._border:SetColor(T.C.azure)
            self.summaryProfileBar.meBtn:Show()
        else
            self.summaryProfileBar.text:SetText(T:Hex("gold") .. "YOUR CAREER SUMMARY|r " .. T:Hex("muted") .. "· " .. FG:ShortName(FG:GetMyFullName()) .. "|r")
            self.summaryProfileBar._border:SetColor(T.C.line2)
            self.summaryProfileBar.meBtn:Hide()
        end
    end

    if self.summaryDangerDiv then self.summaryDangerDiv:SetShown(not isViewingOther) end
    if self.summaryDangerHint then self.summaryDangerHint:SetShown(not isViewingOther) end
    if self.resetBtn then self.resetBtn:SetShown(not isViewingOther) end

    local totalPlayed = 0
    local byGame = (prof and prof.byGame) or {}
    for _, gid in ipairs(FG.GAME_ORDER) do
        local gs = byGame[gid] or { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 }
        local played = gs.played or 0
        totalPlayed = totalPlayed + played
        local winPct = (played > 0) and math.floor(((gs.wins or 0) / played) * 100 + 0.5) or 0
        local row = self.summaryRows[gid]
        if row then
            row.playedTxt:SetText(tostring(played))
            row.wltTxt:SetText(string.format("%s%d|r-%s%d|r-%s%d|r",
                T:Hex("emerald"), gs.wins or 0,
                T:Hex("crimson"), gs.losses or 0,
                T:Hex("muted"), gs.ties or 0))
            row.barFill:SetWidth(math.max(1, math.floor(82 * (winPct / 100))))
            row.barFill:SetShown(played > 0 and winPct > 0)
            row.pctTxt:SetText(played > 0 and (winPct .. "%") or "—")
            T:SetMoneyText(row.netTxt, FG:FormatMoneyUI(gs.netCopper or 0, true, 11))
        end
    end

    local totalWon = (prof and prof.totalWonCopper) or 0
    local totalLost = (prof and prof.totalLostCopper) or 0
    local netTotal = totalWon - totalLost
    local nCol = (netTotal > 0 and T.C.emeraldText) or (netTotal < 0 and T.C.crimsonText) or T.C.text
    self.kpiNet:SetData(FG:FormatMoneyUI(netTotal, true, 12), totalPlayed .. " rounds played", nCol, netTotal >= 0 and T.C.emerald or T.C.crimson)
    self.kpiWon:SetData(FG:FormatMoneyUI(totalWon, false, 12), "Lifetime gross wins", T.C.emeraldText, T.C.emerald)
    self.kpiLost:SetData(FG:FormatMoneyUI(totalLost, false, 12), "Lifetime gross losses", T.C.crimsonText, T.C.crimson)
    self.kpiBest:SetData(FG:FormatMoneyUI((prof and prof.biggestWinCopper) or 0, false, 12), "Worst loss -" .. FG:FormatMoneyPlain((prof and prof.biggestLossCopper) or 0), T.C.goldText, T.C.gold)

    -- Render Profit / Loss Equity Curve Graph!
    if self.profitGraph then
        self.profitGraph.hdr:SetText("EQUITY CURVE · Last 150 rounds")
        self:RenderProfitGraph(prof and prof.curve or {}, isViewingOther and FG:ShortName(prof.name) or "Your equity", prof and prof.rounds)
    end
end
