-- Gamble Mate: Win/Loss & Lifetime Ledger Window ("Obsidian & Gilt" Modern UI)
local _, FG = ...

local Stats = {}
FG.UI_Stats = Stats

local VISIBLE_ROWS = 10
local ROW_HEIGHT = 28

function Stats:Init()
    self.activeTab = "PLAYERS" -- "PLAYERS" | "HISTORY" | "SUMMARY"
    self.scrollOffset = 0
    self.resetConfirm = false
    self._confirmClearName = nil

    self:BuildFrame()

    FG:RegisterCallback("LEDGER_UPDATED", function() self:Refresh() end)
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
        self.frame:Hide()
    else
        self.frame:Show()
        self:Refresh()
    end
end

function Stats:Show()
    if self.frame then
        self.frame:Show()
        self:Refresh()
    end
end

function Stats:Hide()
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

    local closeBtn = T:CloseButton(hdr, function() f:Hide() end)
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
        { id = "PLAYERS", label = "Players", w = 78 },
        { id = "HISTORY", label = "History", w = 78 },
        { id = "SUMMARY", label = "Summary", w = 86 },
    }
    self.tabBtns = {}
    local tx = 16
    for _, td in ipairs(tabDefs) do
        local tb = T:Button(tabBar, "tab", "M", td.label, { width = td.w, height = 35 })
        tb:SetPoint("LEFT", tabBar, "LEFT", tx, 0)
        tb:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            self.activeTab = td.id
            self.scrollOffset = 0
            self.resetConfirm = false
            self:Refresh()
        end)
        self.tabBtns[td.id] = tb
        tx = tx + td.w + 8
    end

    local escrowChip = T:Chip(tabBar, "ESCROW 0g", "gold", { height = 20, rawCase = true })
    escrowChip:SetPoint("RIGHT", tabBar, "RIGHT", -16, 0)
    escrowChip:Hide()
    self.escrowChip = escrowChip

    -- Body Container (608 x 348 at x = 16, y = -88)
    local body = CreateFrame("Frame", nil, f)
    body:SetSize(608, 348)
    body:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -88)
    self.body = body

    self:BuildPlayersTab(body)
    self:BuildHistoryTab(body)
    self:BuildSummaryTab(body)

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
-- Tab 1: Players (Head-to-Head Records & Balances)
---------------------------------------------------------------------
function Stats:BuildPlayersTab(parent)
    local T = FG.Theme
    local cols = {
        { key = "player",  label = "PLAYER",  x = 12,  w = 148 },
        { key = "record",  label = "W-L-T",   x = 166, w = 86  },
        { key = "net",     label = "NET",     x = 258, w = 104 },
        { key = "balance", label = "BALANCE", x = 368, w = 114 },
        { key = "settle",  label = "SETTLE",  x = 486, w = 112, align = "RIGHT" },
    }
    local tbl = T:Table(parent, 608, cols, ROW_HEIGHT, VISIBLE_ROWS, function(delta)
        self:ScrollBy(-delta * 2)
    end, {
        insetBg = true,
        emptyIcon = FG.ICONS.BOOK,
        emptyTitle = "No head-to-head games yet",
        emptyHint = "Play a round with your party or raid to start tracking.",
    })
    tbl:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    for i = 1, VISIBLE_ROWS do
        local row = tbl.rows[i]
        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        row.nameTxt:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.nameTxt:SetWidth(148)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.wltTxt = row:CreateFontString(nil, "OVERLAY")
        row.wltTxt:SetFontObject(T.F.num)
        row.wltTxt:SetPoint("LEFT", row, "LEFT", 166, 0)
        row.wltTxt:SetWidth(86)
        row.wltTxt:SetJustifyH("LEFT")
        row.wltTxt:SetWordWrap(false)

        row.netTxt = row:CreateFontString(nil, "OVERLAY")
        row.netTxt:SetFontObject(T.F.num)
        row.netTxt:SetPoint("LEFT", row, "LEFT", 258, 0)
        row.netTxt:SetWidth(104)
        row.netTxt:SetJustifyH("LEFT")
        row.netTxt:SetWordWrap(false)

        row.balChip = T:Chip(row, "SETTLED", "neutral", { height = 19, rawCase = true })
        row.balChip:SetPoint("LEFT", row, "LEFT", 368, 0)

        row.clearBtn = T:Button(row, "danger", "S", "Clear", { width = 50, height = 20 })
        row.clearBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.clearBtn:Hide()

        row.tradeBtn = T:Button(row, "gold", "S", "Cash out", { width = 62, height = 20 })
        row.tradeBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.tradeBtn:Hide()
    end

    self.playersTable = tbl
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
-- Tab 3: Lifetime Summary (4 KPI Tiles + Real By-Game Table + Reset)
---------------------------------------------------------------------
function Stats:BuildSummaryTab(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.tabSummary = p

    -- 4 KPI Tiles (146 x 72, gap 8 = 608)
    self.kpiNet = T:KPI(p, 146, 72, "CAREER NET", T.C.gold)
    self.kpiNet:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    self.kpiWon = T:KPI(p, 146, 72, "TOTAL WON", T.C.emerald)
    self.kpiWon:SetPoint("LEFT", self.kpiNet, "RIGHT", 8, 0)
    self.kpiLost = T:KPI(p, 146, 72, "TOTAL LOST", T.C.crimson)
    self.kpiLost:SetPoint("LEFT", self.kpiWon, "RIGHT", 8, 0)
    self.kpiBest = T:KPI(p, 146, 72, "BEST WIN", T.C.gold)
    self.kpiBest:SetPoint("LEFT", self.kpiLost, "RIGHT", 8, 0)

    -- Real multi-column BY GAME Table (no space-padded proportional text!)
    local cols = {
        { key = "game",    label = "BY GAME",  x = 12,  w = 166 },
        { key = "played",  label = "PLAYED",   x = 184, w = 56, align = "CENTER" },
        { key = "record",  label = "W-L-T",    x = 248, w = 88  },
        { key = "winrate", label = "WIN RATE", x = 342, w = 136 },
        { key = "net",     label = "NET",      x = 484, w = 112, align = "RIGHT" },
    }
    local tbl = T:Table(p, 608, cols, 30, #FG.GAME_ORDER, nil, { insetBg = true })
    tbl:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -84)

    self.summaryRows = {}
    for idx, gid in ipairs(FG.GAME_ORDER) do
        local info = FG.GAME_INFO[gid]
        local row = tbl.rows[idx]
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(20, 20)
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

    -- Danger Zone Footer
    local div = T:Line(p, true, nil, T.C.line1)
    div:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 42)
    div:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 42)

    local dHint = p:CreateFontString(nil, "OVERLAY")
    dHint:SetFontObject(T.F.small)
    dHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    dHint:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 2, 12)
    dHint:SetText("Resets stats and history for this character (preserves active Table Bank escrow).")

    local resetBtn = T:Button(p, "danger", "S", "Reset ledger", { width = 126, height = 24 })
    resetBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 8)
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
-- Scrolling & Refresh
---------------------------------------------------------------------
function Stats:GetCurrentListCount()
    local db = FG:GetCharDB()
    if self.activeTab == "PLAYERS" then
        return #(FG.Ledger:GetSortedPlayers())
    elseif self.activeTab == "HISTORY" then
        return #(db and db.history or {})
    end
    return 0
end

function Stats:ScrollBy(delta)
    local total = self:GetCurrentListCount()
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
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

    local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
    if liab > 0 then
        self.escrowChip:SetText("ESCROW " .. FG:FormatMoneyPlain(liab))
        self.escrowChip:Show()
    else
        self.escrowChip:Hide()
    end

    for id, btn in pairs(self.tabBtns) do
        btn:SetActive(id == self.activeTab)
    end

    self.playersTable:SetShown(self.activeTab == "PLAYERS")
    self.historyTable:SetShown(self.activeTab == "HISTORY")
    self.tabSummary:SetShown(self.activeTab == "SUMMARY")

    local showPager = (self.activeTab == "PLAYERS" or self.activeTab == "HISTORY")
    self.prevBtn:SetShown(showPager)
    self.nextBtn:SetShown(showPager)
    self.scrollInfo:SetShown(showPager)

    if self.activeTab == "PLAYERS" then
        self:RefreshPlayersTab()
    elseif self.activeTab == "HISTORY" then
        self:RefreshHistoryTab()
    else
        self:RefreshSummaryTab()
    end
end

function Stats:RefreshPlayersTab()
    local T = FG.Theme
    local list = FG.Ledger:GetSortedPlayers()
    local total = #list
    local maxOffset = math.max(0, total - VISIBLE_ROWS)
    if self.scrollOffset > maxOffset then self.scrollOffset = maxOffset end

    self.playersTable:SetEmptyShown(total == 0)
    self.playersTable:UpdateScroll(self.scrollOffset, total)
    self.prevBtn:SetEnabledState(self.scrollOffset > 0)
    self.nextBtn:SetEnabledState(self.scrollOffset < maxOffset)
    self.scrollInfo:SetText(total > 0 and string.format("%d-%d of %d players",
        self.scrollOffset + 1, math.min(total, self.scrollOffset + VISIBLE_ROWS), total) or "")

    for i = 1, VISIBLE_ROWS do
        local row = self.playersTable.rows[i]
        local rec = list[self.scrollOffset + i]
        if rec then
            row:SetTone(nil)
            local r, g, b = FG:GetClassColorRGB(rec.name)
            row.nameTxt:SetTextColor(r, g, b, 1)
            row.nameTxt:SetText(FG:ShortName(rec.name))
            row.wltTxt:SetText(string.format("%s%d|r-%s%d|r-%s%d|r",
                T:Hex("emerald"), rec.wins or 0,
                T:Hex("crimson"), rec.losses or 0,
                T:Hex("muted"), rec.ties or 0))
            row.netTxt:SetText(FG:FormatMoneyUI(rec.netCopper or 0, true, 11))

            local bankBal = FG.Ledger and FG.Ledger:GetBankBalance(rec.name) or 0
            local owed = rec.owedCopper or 0
            local pName = rec.name

            row.tradeBtn:Hide()
            row.clearBtn:Hide()

            if bankBal > 0 then
                row.balChip:SetTone("gold")
                row.balChip:SetText("BANK " .. FG:FormatMoneyPlain(bankBal))
                row.tradeBtn._fixedWidth = 66
                row.tradeBtn:SetVariant("gold")
                row.tradeBtn:SetLabel("Cash out")
                row.tradeBtn:ClearAllPoints()
                row.tradeBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.tradeBtn:SetScript("OnClick", function() FG:PlaySound("CLICK"); FG.Trade:OpenTradeWithPlayer(pName, "CASHOUT", bankBal) end)
                row.tradeBtn:Show()
            elseif bankBal < 0 then
                row.balChip:SetTone("crimson")
                row.balChip:SetText("IOU " .. FG:FormatMoneyPlain(math.abs(bankBal)))
                row.tradeBtn._fixedWidth = 62
                row.tradeBtn:SetVariant("gold")
                row.tradeBtn:SetLabel("Collect")
                row.tradeBtn:ClearAllPoints()
                row.tradeBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                row.tradeBtn:SetScript("OnClick", function() FG:PlaySound("CLICK"); FG.Trade:OpenTradeWithPlayer(pName, "DEPOSIT", math.abs(bankBal)) end)
                row.tradeBtn:Show()
            elseif owed > 0 then
                row.balChip:SetTone("emerald")
                row.balChip:SetText("OWES " .. FG:FormatMoneyPlain(owed))
                self:BindOwedButtons(row, pName, owed)
            elseif owed < 0 then
                row.balChip:SetTone("crimson")
                row.balChip:SetText("OWE " .. FG:FormatMoneyPlain(math.abs(owed)))
                self:BindOwedButtons(row, pName, owed)
            else
                row.balChip:SetTone("neutral")
                row.balChip:SetText("SETTLED")
            end

            row._tooltipTitle = rec.name
            row._tooltipBody = string.format("Record: %dW / %dL / %dT · Lifetime Net: %s",
                rec.wins or 0, rec.losses or 0, rec.ties or 0, FG:FormatMoneyPlain(rec.netCopper or 0, true))
            row:Show()
        else
            row:Hide()
        end
    end
end

function Stats:BindOwedButtons(row, pName, owed)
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

    row.tradeBtn._fixedWidth = 52
    row.tradeBtn:SetVariant("secondary")
    row.tradeBtn:SetLabel("Trade")
    row.tradeBtn:ClearAllPoints()
    row.tradeBtn:SetPoint("RIGHT", row.clearBtn, "LEFT", -4, 0)
    row.tradeBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Trade:OpenTradeWithPlayer(pName, "LEDGER_SETTLE", math.abs(owed))
    end)
    row.tradeBtn:Show()
end

function Stats:RefreshHistoryTab()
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
            row.netTxt:SetText(FG:FormatMoneyUI(net, true, 11))

            row._tooltipTitle = (info.display or h.game or "Round") .. " · " .. tsStr
            row._tooltipBody = (h.opponent or "-") .. "\nResult: " .. (h.result or "-") .. " (" .. FG:FormatMoneyPlain(net, true) .. ")"
            row:Show()
        else
            row:Hide()
        end
    end
end

function Stats:RefreshSummaryTab()
    local T = FG.Theme
    local db = FG:GetCharDB()
    local totalPlayed = 0

    for _, gid in ipairs(FG.GAME_ORDER) do
        local gs = (db and db.games and db.games[gid]) or { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 }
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
            row.netTxt:SetText(FG:FormatMoneyUI(gs.netCopper or 0, true, 11))
        end
    end

    local sum = (db and db.summary) or {}
    local netTotal = (sum.totalWonCopper or 0) - (sum.totalLostCopper or 0)
    local nCol = (netTotal > 0 and T.C.emeraldText) or (netTotal < 0 and T.C.crimsonText) or T.C.text
    self.kpiNet:SetData(FG:FormatMoneyUI(netTotal, true, 12), totalPlayed .. " rounds played", nCol, netTotal >= 0 and T.C.emerald or T.C.crimson)
    self.kpiWon:SetData(FG:FormatMoneyUI(sum.totalWonCopper or 0, false, 12), "Lifetime gross wins", T.C.emeraldText, T.C.emerald)
    self.kpiLost:SetData(FG:FormatMoneyUI(sum.totalLostCopper or 0, false, 12), "Lifetime gross losses", T.C.crimsonText, T.C.crimson)
    self.kpiBest:SetData(FG:FormatMoneyUI(sum.biggestWinCopper or 0, false, 12), "Worst loss -" .. FG:FormatMoneyPlain(sum.biggestLossCopper or 0), T.C.goldText, T.C.gold)
end
