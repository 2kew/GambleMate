-- Gamble Mate: Main Gambling Table Window ("Obsidian & Gilt" Modern UI)
local _, FG = ...

local UI = {}
FG.UI_Main = UI

local STAGE_W = 640
local STAGE_H = 236
local ROSTER_VISIBLE = 6
local IDLE_VISIBLE = 9
local BANK_ACCT_VISIBLE = 5
local BANK_JRN_VISIBLE = 6

local ANIM_STAND      = 0
local ANIM_DEATH      = 1
local ANIM_RUN        = 5
local ANIM_DEAD       = 6
local ANIM_WOUND      = 9
local ANIM_CRIT       = 10
local ANIM_ATTACK     = 16
local ANIM_READY      = 26
local ANIM_SPELL_CAST = 51
local ANIM_SPELL_OMNI = 53
local ANIM_CHEER      = 68

local DIE_FACES = {
    [1] = { false, false, false, true,  false, false, false },
    [2] = { true,  false, false, false, false, false, true  },
    [3] = { true,  false, false, true,  false, false, true  },
    [4] = { true,  false, true,  false, true,  false, true  },
    [5] = { true,  false, true,  true,  true,  false, true  },
    [6] = { true,  true,  true,  false, true,  true,  true  },
}

---------------------------------------------------------------------
-- Initialization & Public Show/Hide API
---------------------------------------------------------------------
function UI:Init()
    self.selectedGame = FG:GetSetting("lastGame", (FG.Games and FG.Games.state and FG.Games.state.game) or FG.GAMES.BLACKJACK)
    if not FG.GAME_INFO[self.selectedGame] then self.selectedGame = FG.GAMES.BLACKJACK end
    self.slotAnimTicker = nil
    self.slotDisplayReels = { 1, 6, 3 }
    self.battleAnimTicker = nil
    self.raceAnimTicker = nil
    self.diceAnimTicker = nil
    self.epicAnimTicker = nil
    self.rosterOffset = 0
    self.idleOffset = 0
    self.bankAcctOffset = 0
    self.bankJrnOffset = 0
    self.activeMainView = "TABLE" -- "TABLE" | "BANK"

    self:BuildFrame()

    FG:RegisterCallback("STATE_UPDATED", function() self:Refresh() end)
    FG:RegisterCallback("GROUP_CHANGED", function() self:Refresh() end)
    FG:RegisterCallback("PEERS_UPDATED", function() self:Refresh() end)
    FG:RegisterCallback("LEDGER_UPDATED", function() self:Refresh() end)
    FG:RegisterCallback("SLOTS_SPUN", function(playerName) self:PlaySlotAnimation(playerName) end)
    FG:RegisterCallback("DICE_ROLLED", function(playerName, rollVal, maxVal) self:PlayDiceAnimation(playerName, rollVal, maxVal) end)
    FG:RegisterCallback("BATTLE_STARTED", function(battle) self:PlayBattleAnimation(battle) end)
    FG:RegisterCallback("RACE_STARTED", function(race) self:PlayRaceAnimation(race) end)
    FG:RegisterCallback("ROUND_SETTLED", function(st)
        local isParticipant = FG.Games and (FG.Games:IsHost() or FG.Games:GetMyPlayerEntry() ~= nil)
        local inCombat = InCombatLockdown and InCombatLockdown()
        if isParticipant and not inCombat and self.frame and not self.frame:IsShown() then
            self.frame:Show()
        end
        self:Refresh()
        if self.frame and self.frame:IsShown() then
            self:TriggerRoundSettledCelebration(st)
        end
    end)

    self:Refresh()
end

function UI:Toggle()
    if not self.frame then return end
    if self.frame:IsShown() then
        self.frame:Hide()
    else
        self.frame:Show()
        self:Refresh()
    end
end

function UI:Show()
    if self.frame then
        self.frame:Show()
        self:Refresh()
    end
end

function UI:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

---------------------------------------------------------------------
-- Helpers: Playing Card Factory & Visual Die Factory
---------------------------------------------------------------------
local function CreatePlayingCard(parent, sizeKey)
    local T = FG.Theme
    local dims = {
        L = { w = 40, h = 56, rankFont = T.F.h2,    pip = 10, big = 14 },
        M = { w = 34, h = 48, rankFont = T.F.button, pip = 8,  big = 12 },
        S = { w = 22, h = 30, rankFont = T.F.label,  pip = 0,  big = 8  },
    }
    local d = dims[sizeKey or "L"] or dims.L
    local c = CreateFrame("Frame", nil, parent)
    c:SetSize(d.w, d.h)
    c._sizeKey = sizeKey or "L"
    c._dims = d

    -- Subtle drop shadow behind card
    local sh = c:CreateTexture(nil, "BACKGROUND", nil, -8)
    sh:SetTexture("Interface\\Buttons\\WHITE8X8")
    sh:SetPoint("TOPLEFT", c, "TOPLEFT", 2, -2)
    sh:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 2, -2)
    sh:SetVertexColor(0, 0, 0, 0.35)
    c._shadow = sh

    c._fill = T:Fill(c, T.C.cardTop, "BACKGROUND", -5, 1)
    c._border = T:Border(c, { 0, 0, 0, 0.45 }, 1, 1)

    -- Card back inner gold lattice trim + center diamond
    c.backBorder = T:Border(c, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.38 }, 1, 3, "ARTWORK", 0)
    c.backBorder:SetShown(false)
    local bDia = c:CreateTexture(nil, "ARTWORK", nil, 1)
    bDia:SetTexture("Interface\\Buttons\\WHITE8X8")
    local diaSz = math.max(5, math.floor(d.w * 0.24))
    bDia:SetSize(diaSz, diaSz)
    bDia:SetPoint("CENTER", c, "CENTER", 0, 0)
    bDia:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.55)
    if T.HAS.rotate then bDia:SetRotation(math.pi / 4) end
    bDia:Hide()
    c.backDiamond = bDia

    -- Corner rank
    local rank = c:CreateFontString(nil, "OVERLAY")
    rank:SetFontObject(d.rankFont)
    rank:SetShadowColor(0, 0, 0, 0)
    rank:SetPoint("TOPLEFT", c, "TOPLEFT", 3, -3)
    rank:SetJustifyH("LEFT")
    c.cornerRank = rank

    -- Procedural suit shapes (circle-masked lobes when supported)
    local function MakeShape(masked)
        local t = c:CreateTexture(nil, "ARTWORK", nil, 2)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        if masked then T:Circle(t) end
        t:Hide()
        return t
    end
    c.suitA = MakeShape(false)
    c.suitB = MakeShape(true)
    c.suitC = MakeShape(true)
    c.suitD = MakeShape(true)
    c.suitStem = MakeShape(false)

    c:Hide()
    return c
end

local function CreateVisualDie(parent)
    local T = FG.Theme
    local die = CreateFrame("Frame", nil, parent)
    die:SetSize(56, 56)

    local sh = die:CreateTexture(nil, "BACKGROUND", nil, -8)
    sh:SetTexture("Interface\\Buttons\\WHITE8X8")
    sh:SetPoint("TOPLEFT", die, "TOPLEFT", 2, -2)
    sh:SetPoint("BOTTOMRIGHT", die, "BOTTOMRIGHT", 2, -2)
    sh:SetVertexColor(0, 0, 0, 0.35)

    local fill = T:Fill(die, T.C.cardTop, "BACKGROUND", -5, 1)
    T:Gradient(fill, "VERTICAL", T.C.cardBot, T.C.cardTop)
    T:Border(die, { 0, 0, 0, 0.40 }, 1, 1)

    local coords = {
        { -14,  14 }, { -14,   0 }, { -14, -14 },
        {   0,   0 },
        {  14,  14 }, {  14,   0 }, {  14, -14 },
    }
    die.pips = {}
    for i = 1, 7 do
        local pip = die:CreateTexture(nil, "OVERLAY")
        pip:SetSize(9, 9)
        pip:SetTexture("Interface\\Buttons\\WHITE8X8")
        pip:SetVertexColor(T.C.cardInk[1], T.C.cardInk[2], T.C.cardInk[3], 1)
        T:Circle(pip)
        pip:SetPoint("CENTER", die, "CENTER", coords[i][1], coords[i][2])
        pip:Hide()
        die.pips[i] = pip
    end
    return die
end

---------------------------------------------------------------------
-- Master Window Shell (704 x 640)
---------------------------------------------------------------------
function UI:BuildFrame()
    local T = FG.Theme
    local f = CreateFrame("Frame", "GambleMateMainFrame", UIParent)
    f:SetSize(T.WIN.main[1], T.WIN.main[2])
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetFrameLevel(30)
    if f.SetToplevel then f:SetToplevel(true) end
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    T:WindowShell(f)

    if FG.db and FG.db.settings and FG.db.settings.windowPos then
        local pos = FG.db.settings.windowPos
        f:ClearAllPoints()
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end

    if UISpecialFrames then
        table.insert(UISpecialFrames, "GambleMateMainFrame")
    end

    f:SetScript("OnHide", function()
        if self.settingsPopover and self.settingsPopover:IsShown() then
            self.settingsPopover:Hide()
        end
        if self.buyInPopover and self.buyInPopover:IsShown() then
            self.buyInPopover:Hide()
        end
        if self.pokerRaisePopover and self.pokerRaisePopover:IsShown() then
            self.pokerRaisePopover:Hide()
        end
    end)

    self.frame = f

    self:BuildHeader(f)
    self:BuildSoloEmptyState(f)
    self:BuildSetupPanel(f)
    self:BuildIdleGroupRoster(f)
    self:BuildContextStrip(f)
    self:BuildStageCard(f)
    self:BuildActionBar(f)
    self:BuildSessionRoster(f)
    self:BuildBankView(f)
    self:BuildCelebrationOverlay(self.stageCard)

    f:Hide()
end

---------------------------------------------------------------------
-- Zone 1: Header Bar (h = 44)
---------------------------------------------------------------------
function UI:BuildHeader(f)
    local T = FG.Theme
    local hdr = T:HeaderBar(f, 44, function(win)
        local point, _, relPoint, x, y = win:GetPoint()
        if FG.db and FG.db.settings then
            FG.db.settings.windowPos = { point, relPoint, x, y }
        end
    end)
    self.headerBar = hdr

    local med = T:Medallion(hdr, 26, FG.ICONS.COIN)
    med:SetPoint("LEFT", hdr, "LEFT", 15, 0)
    T:AttachTooltip(med, "Gamble Mate v" .. FG.VERSION, "Synchronized party & raid gambling with Table Bank & Ledger.", "ANCHOR_BOTTOM")

    local wordmark = hdr:CreateFontString(nil, "OVERLAY")
    wordmark:SetFontObject(T.F.h1)
    wordmark:SetPoint("LEFT", med, "RIGHT", 8, 0)
    wordmark:SetText(T:Hex("text") .. "Gamble|r " .. T:Hex("gold") .. "Mate|r")
    self.wordmark = wordmark

    -- Clickable Mode / Sync status pill (in SIM mode, cycles 4 / 10 / 20 / 40-man raid size!)
    local modePill = T:Chip(hdr, "SOLO", "neutral", { dot = true, clickable = true, height = 20 })
    modePill:SetPoint("LEFT", wordmark, "RIGHT", 10, 0)
    modePill:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.simMode then
            FG:CycleSimSize()
        else
            FG.Comm:PingGroup(true)
        end
    end)
    T:AttachTooltip(modePill, "Group / Sim Raid Size", function()
        if FG.simMode then
            return string.format("Currently simulating a %d-man group (You + %d bots).\nClick to cycle: 4-man -> 10-man -> 20-man -> 40-man Raid!\nOr type /gmate sim 10 | 20 | 40.",
                FG.simSize or 4, #(FG.SIM_BOTS or {}))
        end
        return "Click to re-sync with your party or raid."
    end, "ANCHOR_BOTTOM")
    self.modePill = modePill

    -- Nav tabs: Table | Bank (with badge) | Ledger
    local tabTable = T:Button(hdr, "tab", "M", "Table", { width = 58, height = 42 })
    tabTable:SetPoint("LEFT", hdr, "LEFT", 318, 0)
    tabTable:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        self.activeMainView = "TABLE"
        self:Refresh()
    end)
    self.tabTable = tabTable

    local tabBank = T:Button(hdr, "tab", "M", "Bank", { width = 76, height = 42, icon = FG.ICONS.COIN, iconSize = 12 })
    tabBank:SetPoint("LEFT", tabTable, "RIGHT", 6, 0)
    tabBank:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.Games and FG.Games:HasActiveSession() then
            self.activeMainView = "BANK"
            self:Refresh()
        end
    end)
    tabBank:SetTooltip("Table Bank", function()
        if not (FG.Games and FG.Games:HasActiveSession()) then
            return "Host or join a table to use the Table Bank."
        end
        if FG.Games:IsHost() then
            local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
            return "Player escrow held: " .. FG:FormatMoneyPlain(liab) .. ". Click to cash out players or inspect the Journal."
        else
            local me = FG.Games:GetMyPlayerEntry()
            return "Your escrowed stack: " .. FG:FormatMoneyPlain((me and me.bankCopper) or 0) .. "."
        end
    end, "ANCHOR_BOTTOM")
    self.tabBank = tabBank

    -- Subtle 6px gold indicator dot (never overlaps the Bank label!)
    local bankDot = T:StatusDot(tabBank, "gold", 6)
    bankDot:SetPoint("TOPRIGHT", tabBank, "TOPRIGHT", -6, -12)
    bankDot:Hide()
    self.bankDot = bankDot

    local tabLedger = T:Button(hdr, "tab", "M", "Ledger", { width = 80, height = 42, icon = FG.ICONS.BOOK, iconSize = 12 })
    tabLedger:SetPoint("LEFT", tabBank, "RIGHT", 6, 0)
    tabLedger:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.UI_Stats then FG.UI_Stats:Toggle() end
        self:Refresh()
    end)
    tabLedger:SetTooltip("Win/Loss Ledger", "Open lifetime stats, head-to-head records, and round history.", "ANCHOR_BOTTOM")
    self.tabLedger = tabLedger

    local div = T:Line(hdr, false, 20, T.C.line2)
    div:SetPoint("LEFT", hdr, "LEFT", 574, 0)

    -- Sim Toggle Pill
    local simBtn = T:Button(hdr, "pill", "S", "SIM", { width = 50, height = 22 })
    simBtn:SetPoint("LEFT", div, "RIGHT", 10, 0)
    simBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG:ToggleSimMode()
    end)
    simBtn:SetTooltip("Solo Simulator Mode", "Test every game solo with 4-, 10-, 20-, or 40-man simulated raids (click the violet SIM pill or type /gmate sim 40 to change size).", "ANCHOR_BOTTOM")
    self.simBtn = simBtn

    -- Gear Settings Popover Button
    local gearBtn = T:IconButton(hdr, FG.ICONS.GEAR, 24, "Settings", "Toggle chat announcements, trade auto-fill, and sound effects.")
    gearBtn:SetPoint("LEFT", simBtn, "RIGHT", 6, 0)
    self.gearBtn = gearBtn

    local popover = T:Popover("GambleMateSettingsPopover", gearBtn, 252, "Settings", {
        {
            label = "Announce to party/raid chat",
            help  = "Compact 1-line round results",
            get   = function() return FG:GetSetting("announceChat", true) end,
            set   = function(v) FG:SaveSetting("announceChat", v) end,
        },
        {
            label = "Auto-fill trade gold",
            help  = "Never auto-accepts trades",
            get   = function() return FG:GetSetting("autoFillTrade", true) end,
            set   = function(v) FG:SaveSetting("autoFillTrade", v) end,
        },
        {
            label = "Sound effects",
            help  = "Cards, dice, slots, and duel SFX",
            get   = function() return FG:GetSetting("sounds", true) end,
            set   = function(v) FG:SaveSetting("sounds", v) end,
        },
    })
    self.settingsPopover = popover

    gearBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        popover:ToggleFor(gearBtn)
    end)

    -- Drawn Hide Window X Button
    local closeBtn = T:CloseButton(hdr, function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -10, 0)
    T:AttachTooltip(closeBtn, "Hide Window", "Hides the window without closing the active table.", "ANCHOR_BOTTOM")
end

---------------------------------------------------------------------
-- Zone: Solo Empty State (672 x 568 at y = -56)
---------------------------------------------------------------------
function UI:BuildSoloEmptyState(parent)
    local T = FG.Theme
    local p = T:Card(parent, {})
    p:SetSize(672, 568)
    p:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -56)

    local med = T:Medallion(p, 64, FG.ICONS.COIN)
    med:SetPoint("TOP", p, "TOP", 0, -142)

    local title = p:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(T.F.display)
    title:SetPoint("TOP", med, "BOTTOM", 0, -22)
    title:SetText("Gather your party")

    local body = p:CreateFontString(nil, "OVERLAY")
    body:SetFontObject(T.F.body)
    body:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    body:SetWidth(420)
    body:SetJustifyH("CENTER")
    body:SetPoint("TOP", title, "BOTTOM", 0, -12)
    body:SetText("Gamble Mate tables sync across your party or raid. Join a group to host or take a seat — or launch the Solo Simulator for 4-, 10-, 20-, or 40-man raid testing.")

    local simSizeSeg = T:Segmented(p, 296, 26, {
        { id = 4,  label = "4-Man",  tooltip = "Simulate a 4-player party (You + 3 bots)." },
        { id = 10, label = "10-Man", tooltip = "Simulate a 10-man raid (tests seat caps + rail betting!)." },
        { id = 20, label = "20-Man", tooltip = "Simulate a 20-man raid (tests seat caps + rail betting!)." },
        { id = 40, label = "40-Man", tooltip = "Simulate a full 40-man raid (tests full raid scaling!)." },
    }, function(val)
        FG:SetSimSize(val, true)
    end, { gold = true })
    simSizeSeg:SetPoint("TOP", body, "BOTTOM", 0, -16)
    simSizeSeg:SetSelected(FG.simSize or 4)
    self.soloSimSizeSeg = simSizeSeg

    local simCTA = T:Button(p, "primary", "L", "Launch simulator", { width = 186 })
    simCTA:SetPoint("TOP", simSizeSeg, "BOTTOM", -74, -14)
    simCTA:SetScript("OnClick", function()
        FG:PlaySound("START")
        FG:ToggleSimMode(true, FG.simSize or 4)
    end)

    local ledCTA = T:Button(p, "secondary", "L", "Open ledger", { width = 136, icon = FG.ICONS.BOOK })
    ledCTA:SetPoint("LEFT", simCTA, "RIGHT", 12, 0)
    ledCTA:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.UI_Stats then FG.UI_Stats:Show() end
    end)

    local hints = { "/gmate sim 10", "/gmate sim 20", "/gmate sim 40", "/gmate stats" }
    local totalW = 0
    local chips = {}
    for i = 1, #hints do
        local ch = T:Chip(p, hints[i], "neutral", { rawCase = true, height = 20 })
        chips[i] = ch
        totalW = totalW + ch:GetWidth() + ((i > 1) and 8 or 0)
    end
    local cx = -math.floor(totalW / 2)
    for i = 1, #chips do
        chips[i]:SetPoint("TOPLEFT", p, "TOP", cx, -424)
        cx = cx + chips[i]:GetWidth() + 8
    end

    p:Hide()
    self.soloPanel = p
end

---------------------------------------------------------------------
-- Zone: Setup Card (in group, no session) — 672 x 280 at y = -56
---------------------------------------------------------------------
function UI:BuildSetupPanel(parent)
    local T = FG.Theme
    local p = T:Card(parent, { eyebrow = "NEW TABLE", pad = 16 })
    p:SetSize(672, 280)
    p:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -56)

    local helper = p:CreateFontString(nil, "OVERLAY")
    helper:SetFontObject(T.F.small)
    helper:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    helper:SetPoint("TOPRIGHT", p, "TOPRIGHT", -16, -11)
    helper:SetText("Anyone in your group can host — tables sync automatically.")

    -- Balanced 7-Game Grid (Row 1: 4 cards x 154px = 640px | Row 2: 3 cards x 208px = 640px)
    self.setupGameCards = {}
    for idx, gid in ipairs(FG.GAME_ORDER) do
        local info = FG.GAME_INFO[gid]
        local isRow1 = (idx <= 4)
        local col = isRow1 and (idx - 1) or (idx - 5)
        local row = isRow1 and 0 or 1
        local cardW = isRow1 and 154 or 208
        local stepX = cardW + 8
        local icSz = isRow1 and 34 or 40
        local txtX = isRow1 and 50 or 62
        local txtW = cardW - txtX - 8

        local card = CreateFrame("Button", nil, p)
        card:SetSize(cardW, 68)
        card:SetPoint("TOPLEFT", p, "TOPLEFT", 16 + col * stepX, -34 - row * 76)

        local fill = T:Fill(card, T.C.bg2, "BACKGROUND", -5, 1)
        local bdr = T:Border(card, T.C.line2, 1, 1)
        local shine = T:Shine(card)
        local glow = T:Glow(card, T.C.gold, 2, 0.28)
        local selTint = T:Fill(card, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.05 }, "BACKGROUND", -4, 1)
        selTint:Hide()
        local selBar = card:CreateTexture(nil, "ARTWORK", nil, 0)
        selBar:SetTexture("Interface\\Buttons\\WHITE8X8")
        selBar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -2)
        selBar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 2)
        selBar:SetWidth(3)
        selBar:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 1)
        selBar:Hide()

        -- Icon frame
        local icBox = CreateFrame("Frame", nil, card)
        icBox:SetSize(icSz, icSz)
        icBox:SetPoint("LEFT", card, "LEFT", isRow1 and 10 or 12, 0)
        icBox:EnableMouse(false)
        T:Fill(icBox, T.C.inset, "BACKGROUND", -4, 1)
        T:Border(icBox, { 1, 1, 1, 0.14 }, 1, 1)
        local ic = icBox:CreateTexture(nil, "ARTWORK")
        ic:SetPoint("TOPLEFT", icBox, "TOPLEFT", 2, -2)
        ic:SetPoint("BOTTOMRIGHT", icBox, "BOTTOMRIGHT", -2, 2)
        ic:SetTexture(info.icon)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        -- 3 single-line text stack (no overflow, no collision!)
        local tag = card:CreateFontString(nil, "OVERLAY")
        tag:SetFontObject(T.F.label)
        local tagCol = info.houseGame and T.C.goldText or T.C.azureText
        tag:SetTextColor(tagCol[1], tagCol[2], tagCol[3], 1)
        tag:SetPoint("TOPLEFT", card, "TOPLEFT", txtX, -10)
        tag:SetWidth(txtW)
        tag:SetJustifyH("LEFT")
        tag:SetWordWrap(false)
        tag:SetText(info.houseGame and "VS HOUSE" or "PVP")

        local title = card:CreateFontString(nil, "OVERLAY")
        title:SetFontObject(T.F.h2)
        title:SetPoint("TOPLEFT", card, "TOPLEFT", txtX, -24)
        title:SetWidth(txtW)
        title:SetJustifyH("LEFT")
        title:SetWordWrap(false)
        title:SetText(info.display or info.name)

        local sub = card:CreateFontString(nil, "OVERLAY")
        sub:SetFontObject(T.F.small)
        sub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        sub:SetPoint("TOPLEFT", card, "TOPLEFT", txtX, -43)
        sub:SetWidth(txtW)
        sub:SetJustifyH("LEFT")
        sub:SetWordWrap(false)
        sub:SetText(info.tagline or "")

        card._gid = gid
        card._fill = fill
        card._bdr = bdr
        card._glow = glow
        card._selTint = selTint
        card._selBar = selBar
        card._hovered = false

        function card:UpdateVisual(isSelected)
            if isSelected then
                fill:SetVertexColor(T.C.bg2[1], T.C.bg2[2], T.C.bg2[3], 1)
                bdr:SetColor({ T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.95 })
                selTint:Show()
                selBar:Show()
                glow:Show(false)
            elseif card._hovered then
                fill:SetVertexColor(T.C.bg3Top[1], T.C.bg3Top[2], T.C.bg3Top[3], 1)
                bdr:SetColor(T.C.line3)
                selTint:Hide()
                selBar:Hide()
                glow:Hide()
            else
                fill:SetVertexColor(T.C.bg2[1], T.C.bg2[2], T.C.bg2[3], 1)
                bdr:SetColor(T.C.line2)
                selTint:Hide()
                selBar:Hide()
                glow:Hide()
            end
        end

        card:SetScript("OnEnter", function()
            card._hovered = true
            card:UpdateVisual(self.selectedGame == gid)
        end)
        card:SetScript("OnLeave", function()
            card._hovered = false
            card:UpdateVisual(self.selectedGame == gid)
        end)
        card:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            self.selectedGame = gid
            FG:SaveSetting("lastGame", gid)
            self:RefreshSetupPanel()
        end)
        T:AttachTooltip(card, info.display or info.name, info.desc, "ANCHOR_TOP")

        self.setupGameCards[gid] = card
    end

    local div = T:Line(p, true, nil, T.C.line1)
    div:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -196)
    div:SetPoint("TOPRIGHT", p, "TOPRIGHT", -16, -196)

    local betLbl = p:CreateFontString(nil, "OVERLAY")
    betLbl:SetFontObject(T.F.label)
    betLbl:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -208)
    betLbl:SetText("BUY-IN PER ROUND")
    self.setupBetLbl = betLbl

    local betInput = T:Input(p, 134, 32, {
        prefixIcon  = FG.ICONS.COIN,
        placeholder = "e.g. 10g",
        tooltip     = "Round Buy-In",
        tooltipBody = "Accepts 10, 10g, 5g 25s or 50s. Minimum 1s.",
        onChange    = function() self:RefreshBetPresetPills() end,
    })
    betInput:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -226)
    local defBet = FG:GetSetting("defaultBetCopper", 100000)
    betInput:SetText(FG:FormatMoneyPlain(defBet))
    self.setupBetInput = betInput

    self.betPresetBtns = {}
    local presets = {
        { label = "1g",   copper = 10000 },
        { label = "5g",   copper = 50000 },
        { label = "10g",  copper = 100000 },
        { label = "25g",  copper = 250000 },
        { label = "100g", copper = 1000000 },
    }
    for i, pr in ipairs(presets) do
        local pb = T:Button(p, "pill", "S", pr.label, { width = 44, height = 24 })
        pb:SetPoint("LEFT", betInput, "RIGHT", 10 + (i - 1) * 50, 0)
        pb._copper = pr.copper
        pb:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            betInput:SetText(pr.label)
            betInput:SetError(nil)
            self:RefreshBetPresetPills()
        end)
        self.betPresetBtns[i] = pb
    end

    local hostBtn = T:Button(p, "gold", "L", "Host table", { width = 176, height = 34, icon = FG.ICONS.CROWN })
    hostBtn:SetPoint("TOPRIGHT", p, "TOPRIGHT", -16, -225)
    hostBtn:SetScript("OnClick", function()
        local copper = FG:ParseGoldInput(betInput:GetText())
        if copper < 100 then
            betInput:SetError("Minimum buy-in is 1s")
            FG:PlaySound("LOSE")
            return
        end
        betInput:SetError(nil)
        FG:PlaySound("START")
        FG:SaveSetting("defaultBetCopper", copper)
        FG:SaveSetting("lastGame", self.selectedGame)
        FG.Games:ClaimHost(self.selectedGame, copper)
    end)
    self.hostBtn = hostBtn

    p:Hide()
    self.setupPanel = p
end

function UI:RefreshBetPresetPills()
    if not self.setupBetInput or not self.betPresetBtns then return end
    local cur = FG:ParseGoldInput(self.setupBetInput:GetText())
    for i = 1, #self.betPresetBtns do
        local pb = self.betPresetBtns[i]
        pb:SetActive(cur == pb._copper)
    end
    if self.setupBetLbl then
        if self.selectedGame == FG.GAMES.POKER and FG.Games then
            local unit = FG.Games:GetPokerUnitCopper(cur >= 100 and cur or 100000)
            local uStr = FG:FormatMoneyPlain(unit)
            self.setupBetLbl:SetText("TABLE BUY-IN (STACK)  ·  ANTE " .. string.upper(uStr) .. "  ·  BET/RAISE " .. string.upper(uStr))
        else
            self.setupBetLbl:SetText("BUY-IN PER ROUND")
        end
    end
end

function UI:RefreshSetupPanel()
    for gid, card in pairs(self.setupGameCards or {}) do
        card:UpdateVisual(gid == self.selectedGame)
    end
    self:RefreshBetPresetPills()
end

---------------------------------------------------------------------
-- Zone: Group Roster (idle in group) — 672 x 280 at y = -344
---------------------------------------------------------------------
function UI:BuildIdleGroupRoster(parent)
    local T = FG.Theme
    local card = T:Card(parent, {})
    card:SetSize(672, 280)
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -344)

    local cols = {
        { key = "player",  label = "YOUR GROUP", x = 12,  w = 210 },
        { key = "addon",   label = "ADDON",      x = 230, w = 110 },
        { key = "balance", label = "BALANCE",    x = 348, w = 210 },
        { key = "action",  label = "",           x = 566, w = 80, align = "RIGHT" },
    }
    local tbl = T:Table(card, 656, cols, 25, IDLE_VISIBLE, function(delta)
        self.idleOffset = math.max(0, (self.idleOffset or 0) - delta)
        self:RefreshIdleGroupRoster()
    end, { emptyIcon = FG.ICONS.COIN, emptyTitle = "No group members", emptyHint = "Join a party or raid to play together." })
    tbl:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -8)

    for i = 1, IDLE_VISIBLE do
        local row = tbl.rows[i]
        row.dot = T:StatusDot(row, "neutral", 6)
        row.dot:SetPoint("LEFT", row, "LEFT", 12, 0)

        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetPoint("LEFT", row, "LEFT", 24, 0)
        row.nameTxt:SetWidth(196)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.syncChip = T:Chip(row, "NO ADDON", "neutral", { height = 18 })
        row.syncChip:SetPoint("LEFT", row, "LEFT", 230, 0)

        row.balTxt = row:CreateFontString(nil, "OVERLAY")
        row.balTxt:SetFontObject(T.F.num)
        row.balTxt:SetPoint("LEFT", row, "LEFT", 348, 0)
        row.balTxt:SetWidth(210)
        row.balTxt:SetJustifyH("LEFT")
        row.balTxt:SetWordWrap(false)

        row.tradeBtn = T:Button(row, "secondary", "S", "Trade", { width = 64, height = 20 })
        row.tradeBtn:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.tradeBtn:Hide()
    end

    card:Hide()
    self.idleRosterCard = card
    self.idleTable = tbl
end

function UI:RefreshIdleGroupRoster()
    local T = FG.Theme
    local members = FG:GetGroupMembers()
    local total = #members
    local maxOff = math.max(0, total - IDLE_VISIBLE)
    self.idleOffset = math.max(0, math.min(maxOff, self.idleOffset or 0))

    self.idleTable:SetHeaderLabel("player", "YOUR GROUP · " .. total)
    self.idleTable:SetEmptyShown(total == 0)
    self.idleTable:UpdateScroll(self.idleOffset, total)

    for i = 1, IDLE_VISIBLE do
        local row = self.idleTable.rows[i]
        local m = members[self.idleOffset + i]
        if m then
            local synced = FG.Comm:IsPeerSynced(m.fullName)
            local isMe = FG:IsMe(m.fullName)
            row:SetTone(isMe and "you" or nil)
            row.dot:SetTone(synced and "emerald" or "neutral")

            local r, g, b = FG:GetClassColorRGB(m.fullName)
            local suffix = isMe and (T:Hex("muted") .. " (you)|r") or ""
            row.nameTxt:SetTextColor(r, g, b, 1)
            row.nameTxt:SetText(m.shortName .. suffix)

            row.syncChip:SetTone(synced and "emerald" or "neutral")
            row.syncChip:SetText(synced and "SYNCED" or "NO ADDON")

            local owed = FG.Ledger and FG.Ledger:GetOwedBalance(m.fullName) or 0
            if owed > 0 then
                row.balTxt:SetText(T:Hex("emerald") .. "Owes you |r" .. FG:FormatMoneyUI(owed, false, 11))
            elseif owed < 0 then
                row.balTxt:SetText(T:Hex("crimson") .. "You owe |r" .. FG:FormatMoneyUI(math.abs(owed), false, 11))
            else
                row.balTxt:SetText(T:Hex("muted") .. "Even|r")
            end

            if owed ~= 0 and not isMe then
                local target = m.fullName
                row.tradeBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(target, "LEDGER_SETTLE", math.abs(owed))
                end)
                row.tradeBtn:Show()
            else
                row.tradeBtn:Hide()
            end
            row._tooltipTitle = m.fullName
            row._tooltipBody = synced and "Gamble Mate detected and synced." or "Addon not detected yet (click the group pill to re-sync)."
            row:Show()
        else
            row:Hide()
        end
    end
end

---------------------------------------------------------------------
-- Zone 2: Context Strip (session active) — 672 x 48 at y = -56
---------------------------------------------------------------------
function UI:BuildContextStrip(parent)
    local T = FG.Theme
    local bar = T:Card(parent, {})
    bar:SetSize(672, 48)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -56)

    -- 32x32 Game tile
    local tile = CreateFrame("Frame", nil, bar)
    tile:SetSize(32, 32)
    tile:SetPoint("LEFT", bar, "LEFT", 8, 0)
    T:Fill(tile, T.C.inset, "BACKGROUND", -4, 1)
    T:Border(tile, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.45 }, 1, 1)
    local tIcon = tile:CreateTexture(nil, "ARTWORK")
    tIcon:SetPoint("TOPLEFT", tile, "TOPLEFT", 2, -2)
    tIcon:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -2, 2)
    tIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    bar.gameIcon = tIcon

    local gName = bar:CreateFontString(nil, "OVERLAY")
    gName:SetFontObject(T.F.h2)
    gName:SetPoint("TOPLEFT", bar, "TOPLEFT", 48, -8)
    gName:SetJustifyH("LEFT")
    gName:SetWordWrap(false)
    bar.gameName = gName

    local phaseChip = T:Chip(bar, "LOBBY", "azure", { dot = true, height = 18 })
    phaseChip:SetPoint("LEFT", gName, "RIGHT", 8, 0)
    bar.phaseChip = phaseChip

    local sub = bar:CreateFontString(nil, "OVERLAY")
    sub:SetFontObject(T.F.small)
    sub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    sub:SetPoint("TOPLEFT", bar, "TOPLEFT", 48, -26)
    sub:SetWidth(220)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    bar.subLine = sub

    -- Stat blocks
    bar.statBet = T:Stat(bar, "BUY-IN", "LEFT")
    bar.statBet:SetWidth(76)
    bar.statBet:SetPoint("LEFT", bar, "LEFT", 268, 0)

    local changeBetBtn = T:Button(bar, "pill", "XS", "Edit", { width = 38, height = 18 })
    changeBetBtn:SetPoint("LEFT", bar.statBet, "RIGHT", 2, 0)
    changeBetBtn:SetTooltip("Change Table Buy-In", "Raise or lower the buy-in between rounds. Alerts all players so they can opt in, top up, or cash out.", "ANCHOR_BOTTOM")
    changeBetBtn:Hide()
    bar.changeBetBtn = changeBetBtn

    -- Change Buy-In Popover (DIALOG strata, UISpecialFrames Escape priority)
    local bPop = CreateFrame("Frame", "GambleMateBuyInPopover", UIParent)
    bPop:SetSize(276, 166)
    bPop:SetFrameStrata("DIALOG")
    bPop:SetClampedToScreen(true)
    bPop:EnableMouse(true)
    T:Shadow(bPop, 5)
    local bPopBg = T:Fill(bPop, T.C.bg3, "BACKGROUND", -5, 1)
    T:Gradient(bPopBg, "VERTICAL", T.C.bg3, T.C.bg3Top)
    T:Border(bPop, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.45 }, 1, 1)
    T:Shine(bPop)
    if UISpecialFrames then table.insert(UISpecialFrames, "GambleMateBuyInPopover") end

    local bEb = bPop:CreateFontString(nil, "OVERLAY")
    bEb:SetFontObject(T.F.label)
    bEb:SetPoint("TOPLEFT", bPop, "TOPLEFT", 12, -11)
    bEb:SetText("CHANGE TABLE BUY-IN")

    local bCur = bPop:CreateFontString(nil, "OVERLAY")
    bCur:SetFontObject(T.F.small)
    bCur:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    bCur:SetPoint("TOPRIGHT", bPop, "TOPRIGHT", -12, -10)
    bPop.curTxt = bCur

    local function ApplyNewBuyIn(copper)
        if not copper or copper < 100 then
            bPop.input:SetError("Min 1s")
            FG:PlaySound("LOSE")
            return
        end
        bPop.input:SetError(nil)
        if FG.Games:HostChangeBuyIn(copper) then
            bPop:Hide()
        end
    end

    local bInp = T:Input(bPop, 174, 28, {
        prefixIcon  = FG.ICONS.COIN,
        placeholder = "e.g. 25g",
        onCommit    = function(txt) ApplyNewBuyIn(FG:ParseGoldInput(txt)) end,
    })
    bInp:SetPoint("TOPLEFT", bPop, "TOPLEFT", 12, -28)
    bPop.input = bInp

    local bApply = T:Button(bPop, "gold", "S", "Apply", { width = 70, height = 28 })
    bApply:SetPoint("LEFT", bInp, "RIGHT", 8, 0)
    bApply:SetScript("OnClick", function()
        bInp:ClearFocus()
        ApplyNewBuyIn(FG:ParseGoldInput(bInp:GetText()))
    end)

    -- Preset buy-in pills
    local presets = {
        { label = "1g",   c = 10000 },
        { label = "5g",   c = 50000 },
        { label = "10g",  c = 100000 },
        { label = "25g",  c = 250000 },
        { label = "100g", c = 1000000 },
    }
    bPop.presetBtns = {}
    for i, pr in ipairs(presets) do
        local pb = T:Button(bPop, "pill", "S", pr.label, { width = 46, height = 22 })
        pb:SetPoint("TOPLEFT", bPop, "TOPLEFT", 12 + (i - 1) * 51, -66)
        pb._copper = pr.c
        pb:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            ApplyNewBuyIn(pr.c)
        end)
        bPop.presetBtns[i] = pb
    end

    -- Quick step pills (Half, 2x, +5g, +25g)
    local steps = {
        { label = "Half", fn = function(cur) return math.max(100, math.floor(cur / 2)) end },
        { label = "2x",   fn = function(cur) return cur * 2 end },
        { label = "+5g",  fn = function(cur) return cur + 50000 end },
        { label = "+25g", fn = function(cur) return cur + 250000 end },
    }
    for i, sp in ipairs(steps) do
        local sb = T:Button(bPop, "secondary", "S", sp.label, { width = 58, height = 22 })
        sb:SetPoint("TOPLEFT", bPop, "TOPLEFT", 12 + (i - 1) * 64, -94)
        sb:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            local cur = (FG.Games and FG.Games.state and FG.Games.state.betCopper) or 100000
            ApplyNewBuyIn(sp.fn(cur))
        end)
    end

    local bNote = bPop:CreateFontString(nil, "OVERLAY")
    bNote:SetFontObject(T.F.small)
    bNote:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    bNote:SetPoint("TOPLEFT", bPop, "TOPLEFT", 12, -124)
    bNote:SetWidth(252)
    bNote:SetJustifyH("LEFT")
    bNote:SetText("Alerts all players & resets Continue votes so everyone can opt in, deposit, or cash out.")

    bPop:SetScript("OnHide", function() changeBetBtn:SetActive(false) end)
    bPop:Hide()
    self.buyInPopover = bPop

    changeBetBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if bPop:IsShown() then
            bPop:Hide()
        else
            local cur = (FG.Games and FG.Games.state and FG.Games.state.betCopper) or 100000
            bPop.curTxt:SetText("Now " .. FG:FormatMoneyPlain(cur))
            bPop.input:SetText(FG:FormatMoneyPlain(cur))
            bPop.input:SetError(nil)
            for _, pb in ipairs(bPop.presetBtns) do pb:SetActive(pb._copper == cur) end
            bPop:ClearAllPoints()
            bPop:SetPoint("TOP", changeBetBtn, "BOTTOM", 0, -8)
            bPop:Show()
            changeBetBtn:SetActive(true)
        end
    end)

    bar.statPot = T:Stat(bar, "POT", "LEFT")
    bar.statPot:SetWidth(94)
    bar.statPot:SetPoint("LEFT", bar, "LEFT", 392, 0)

    bar.statPlayers = T:Stat(bar, "PLAYERS", "LEFT")
    bar.statPlayers:SetWidth(60)
    bar.statPlayers:SetPoint("LEFT", bar, "LEFT", 492, 0)

    -- Right controls: Post summary icon + End Table / Leave button
    local closeTbl = T:Button(bar, "danger", "S", "End Table", { width = 76, height = 24 })
    closeTbl:SetPoint("RIGHT", bar, "RIGHT", -10, 0)
    closeTbl:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.Games:IsHost() then
            if FG.Games.closingCashoutMode then
                FG.Games:CancelClosingMode()
            else
                FG.Games:CloseTable()
            end
        else
            FG.Games:RequestLeave()
        end
    end)
    bar.closeTblBtn = closeTbl

    local postBtn = T:IconButton(bar, FG.ICONS.CHAT, 24, "Post Summary to Chat", "Send a compact round summary to party/raid chat.")
    postBtn:SetPoint("RIGHT", closeTbl, "LEFT", -8, 0)
    postBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:AnnounceSummary(true)
    end)
    bar.postBtn = postBtn

    bar:Hide()
    self.contextStrip = bar
end

function UI:RefreshContextStrip(st)
    local T = FG.Theme
    local G = FG.Games
    local bar = self.contextStrip
    local info = FG.GAME_INFO[st.game] or { display = st.game, icon = FG.ICONS.COIN }

    bar.gameIcon:SetTexture(info.icon)
    bar.gameName:SetText(info.display or info.name or st.game)

    if st.phase == FG.PHASE.PLAYING then
        bar.phaseChip:SetTone("emerald")
        bar.phaseChip:SetText("PLAYING")
        bar.phaseChip:SetPulse(true)
    elseif st.phase == FG.PHASE.PAYOUT then
        bar.phaseChip:SetTone("gold")
        bar.phaseChip:SetText("PAYOUT")
        bar.phaseChip:SetPulse(false)
    else
        bar.phaseChip:SetTone("azure")
        bar.phaseChip:SetText("LOBBY")
        bar.phaseChip:SetPulse(false)
    end

    local isHost = G:IsHost()
    local hostLine = FG:Icon(FG.ICONS.CROWN, 11) .. " " .. FG:ShortName(st.host) .. (isHost and " (you)" or "")
    local specCount = #(st.spectators or {})
    if specCount > 0 then
        hostLine = hostLine .. "  " .. FG:Icon(FG.ICONS.EYE, 11) .. " " .. specCount
    end
    if G:IsSpectator() and st.phase ~= FG.PHASE.LOBBY then
        hostLine = hostLine .. "  " .. T:Hex("amber") .. "SPECTATING|r"
    end
    bar.subLine:SetText(hostLine)

    bar.statBet:SetValue(FG:FormatMoneyUI(st.betCopper or 0, false, 11), T.C.text)
    local canEditBet = isHost and (st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT) and not G.closingCashoutMode
    if bar.changeBetBtn then
        bar.changeBetBtn:SetShown(canEditBet)
        if not canEditBet and self.buyInPopover and self.buyInPopover:IsShown() then
            self.buyInPopover:Hide()
        end
    end
    bar.statPot:SetValue(FG:FormatMoneyUI(st.potCopper or 0, false, 11), T.C.goldText)
    local pCount = #(st.players or {})
    local pStr = (st.game == FG.GAMES.POKER) and (pCount .. "/" .. G:GetPokerMaxSeats()) or tostring(pCount)
    bar.statPlayers:SetValue(pStr, T.C.text)

    if isHost and G.closingCashoutMode then
        bar.closeTblBtn:SetVariant("secondary")
        bar.closeTblBtn:SetLabel("Cancel")
        bar.closeTblBtn:SetTooltip("Cancel Closing", "Return to the active table without closing.", "ANCHOR_BOTTOM")
    elseif isHost then
        bar.closeTblBtn:SetVariant("danger")
        bar.closeTblBtn:SetLabel("End Table")
        bar.closeTblBtn:SetTooltip("End Table", "Close this table. If players have Table Bank stacks, opens the Bank cash-out list first.", "ANCHOR_BOTTOM")
    else
        bar.closeTblBtn:SetVariant("danger")
        bar.closeTblBtn:SetLabel("Leave")
        bar.closeTblBtn:SetTooltip("Leave Table", "Leave your seat at the table.", "ANCHOR_BOTTOM")
    end
    bar.postBtn:SetShown(isHost and not G.closingCashoutMode)
end

---------------------------------------------------------------------
-- Zone 3: Stage Card (672 x 260 at y = -112, inner 640 x 236)
---------------------------------------------------------------------
function UI:BuildStageCard(parent)
    local T = FG.Theme
    local card = T:Card(parent, {})
    card:SetSize(672, 260)
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -112)
    card._glow = T:Glow(card, T.C.emerald, 3, 0.30)

    -- Shared Emerald Felt background (used by Blackjack & Texas Hold'em)
    local felt = card:CreateTexture(nil, "BACKGROUND", nil, -4)
    felt:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    felt:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
    T:Gradient(felt, "VERTICAL", T.C.feltBot, T.C.feltTop)
    felt:Hide()
    card._felt = felt

    local rail = CreateFrame("Frame", nil, card)
    rail:SetPoint("TOPLEFT", card, "TOPLEFT", 6, -6)
    rail:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -6, 6)
    rail:EnableMouse(false)
    T:Border(rail, T.C.feltRail, 1, 1)
    rail:Hide()
    card._feltRail = rail

    -- Subtle top wash for Dice / Deathroll / Slots
    local wash = card:CreateTexture(nil, "BACKGROUND", nil, -4)
    wash:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    wash:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
    wash:SetHeight(156)
    wash:Hide()
    card._wash = wash

    -- Dual team washes for Battle Arena
    local washL = card:CreateTexture(nil, "BACKGROUND", nil, -4)
    washL:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
    washL:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 1)
    washL:SetWidth(335)
    T:Gradient(washL, "HORIZONTAL", { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.11 }, { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0 })
    washL:Hide()
    card._washL = washL

    local washR = card:CreateTexture(nil, "BACKGROUND", nil, -4)
    washR:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)
    washR:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
    washR:SetWidth(335)
    T:Gradient(washR, "HORIZONTAL", { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0 }, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.11 })
    washR:Hide()
    card._washR = washR

    -- Inner content frame (exact 640 x 236)
    local inner = CreateFrame("Frame", nil, card)
    inner:SetSize(STAGE_W, STAGE_H)
    inner:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -12)
    self.stageCard = card
    self.stageInner = inner

    self:BuildStageLobby(inner)
    self:BuildStageBlackjack(inner)
    self:BuildStageHoldem(inner)
    self:BuildStageDice(inner)
    self:BuildStageSlots(inner)
    self:BuildStageBattle(inner)
    self:BuildStageRace(inner)

    card:Hide()
end

---------------------------------------------------------------------
-- Stage 3A: Lobby (Host Game Switcher + About + Settings / Battle Lobby)
---------------------------------------------------------------------
function UI:BuildStageLobby(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageLobby = p

    -- Locked Single-Game Lobby Header Row (table must be ended to host a different game)
    local pHdr = CreateFrame("Frame", nil, p)
    pHdr:SetSize(STAGE_W, 28)
    pHdr:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    local pIcon = pHdr:CreateTexture(nil, "ARTWORK")
    pIcon:SetSize(22, 22)
    pIcon:SetPoint("LEFT", pHdr, "LEFT", 0, 0)
    pIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    pHdr.icon = pIcon
    local pTitle = pHdr:CreateFontString(nil, "OVERLAY")
    pTitle:SetFontObject(T.F.h1)
    pTitle:SetPoint("LEFT", pIcon, "RIGHT", 8, 0)
    pHdr.title = pTitle
    local pBadge = T:Chip(pHdr, "LOBBY", "azure", { height = 18 })
    pBadge:SetPoint("LEFT", pTitle, "RIGHT", 10, 0)
    pHdr.badge = pBadge
    local pCapChip = T:Chip(pHdr, "0/4 SEATS", "neutral", { height = 18 })
    pCapChip:SetPoint("LEFT", pBadge, "RIGHT", 6, 0)
    pHdr.capChip = pCapChip
    local pLockHint = pHdr:CreateFontString(nil, "OVERLAY")
    pLockHint:SetFontObject(T.F.small)
    pLockHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    pLockHint:SetPoint("RIGHT", pHdr, "RIGHT", 0, 0)
    pLockHint:SetText("End table to host a different game")
    pHdr.lockHint = pLockHint
    self.lobbyHeader = pHdr

    -- Standard Lobby Container (non-Battle games)
    local std = CreateFrame("Frame", nil, p)
    std:SetSize(STAGE_W, 198)
    std:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -38)
    self.lobbyStd = std

    -- Left Column: About + Rule Chips + Tip
    local aboutTitle = std:CreateFontString(nil, "OVERLAY")
    aboutTitle:SetFontObject(T.F.h2)
    aboutTitle:SetPoint("TOPLEFT", std, "TOPLEFT", 0, -2)
    aboutTitle:SetWidth(388)
    aboutTitle:SetJustifyH("LEFT")
    self.lobbyAboutTitle = aboutTitle

    local aboutDesc = std:CreateFontString(nil, "OVERLAY")
    aboutDesc:SetFontObject(T.F.body)
    aboutDesc:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    aboutDesc:SetPoint("TOPLEFT", std, "TOPLEFT", 0, -22)
    aboutDesc:SetWidth(388)
    aboutDesc:SetJustifyH("LEFT")
    self.lobbyAboutDesc = aboutDesc

    self.lobbyRuleChips = {}
    for i = 1, 6 do
        local ch = T:Chip(std, "", "neutral", { height = 18 })
        ch:Hide()
        self.lobbyRuleChips[i] = ch
    end

    -- Raid Seat-Cap & Rail Betting / Bet-Behind Strip (sits cleanly above bottom tip inside left column!)
    local railBar = CreateFrame("Frame", nil, std)
    railBar:SetSize(388, 50)
    railBar:SetPoint("BOTTOMLEFT", std, "BOTTOMLEFT", 0, 22)
    railBar._bg = T:Fill(railBar, T.C.bg2, "BACKGROUND", -5, 1)
    railBar._border = T:Border(railBar, T.C.line1, 1, 1)

    local rbTitle = railBar:CreateFontString(nil, "OVERLAY")
    rbTitle:SetFontObject(T.F.label)
    rbTitle:SetPoint("TOPLEFT", railBar, "TOPLEFT", 10, -8)
    rbTitle:SetWidth(200)
    rbTitle:SetJustifyH("LEFT")
    rbTitle:SetWordWrap(false)
    railBar.title = rbTitle

    local rbSub = railBar:CreateFontString(nil, "OVERLAY")
    rbSub:SetFontObject(T.F.small)
    rbSub:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    rbSub:SetPoint("BOTTOMLEFT", railBar, "BOTTOMLEFT", 10, 8)
    rbSub:SetWidth(210)
    rbSub:SetJustifyH("LEFT")
    rbSub:SetWordWrap(false)
    railBar.sub = rbSub

    local rbRoleBtn = T:Button(railBar, "secondary", "S", "Move to Rail", { width = 88, height = 24 })
    rbRoleBtn:SetPoint("RIGHT", railBar, "RIGHT", -8, 0)
    rbRoleBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local meP = FG.Games:GetMyPlayerEntry()
        if not meP then return end
        FG.Games:RequestToggleRole(meP.role ~= "RAIL")
    end)
    railBar.roleBtn = rbRoleBtn

    local rbPickBtn = T:Button(railBar, "gold", "S", "Switch Pick", { width = 86, height = 24 })
    rbPickBtn:SetPoint("RIGHT", rbRoleBtn, "LEFT", -6, 0)
    rbPickBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local meP = FG.Games:GetMyPlayerEntry()
        local seats = FG.Games:GetSeatPlayers(false)
        if not meP or #seats == 0 then return end
        local curIdx = 0
        for idx = 1, #seats do
            if seats[idx].name == meP.backTarget then curIdx = idx; break end
        end
        local nextSeat = seats[(curIdx % #seats) + 1]
        if nextSeat then FG.Games:RequestSetRailTarget(nextSeat.name) end
    end)
    rbPickBtn:SetTooltip("Switch Bet-Behind Pick", "Cycle which seated player you are backing on the Rail.")
    rbPickBtn:Hide()
    railBar.pickBtn = rbPickBtn

    railBar:Hide()
    self.lobbyRailBar = railBar

    local tipIcon = std:CreateTexture(nil, "ARTWORK")
    tipIcon:SetSize(14, 14)
    tipIcon:SetPoint("BOTTOMLEFT", std, "BOTTOMLEFT", 0, 2)
    tipIcon:SetTexture(FG.ICONS.COIN)
    tipIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local tipTxt = std:CreateFontString(nil, "OVERLAY")
    tipTxt:SetFontObject(T.F.small)
    tipTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    tipTxt:SetPoint("LEFT", tipIcon, "RIGHT", 6, 0)
    tipTxt:SetText("Deposit once into the Table Bank to play continuous rounds.")

    -- Right Column: Table Settings Card (w = 236, h = 196)
    local sc = T:Card(std, { bg = T.C.bg2, border = T.C.line1, eyebrow = "TABLE SETTINGS", pad = 12 })
    sc:SetSize(236, 196)
    sc:SetPoint("TOPRIGHT", std, "TOPRIGHT", 0, 0)
    self.lobbySettingsCard = sc

    local function MakeSettingRow(y, labelText)
        local row = CreateFrame("Frame", nil, sc)
        row:SetSize(212, 42)
        row:SetPoint("TOPLEFT", sc, "TOPLEFT", 12, y)
        local lbl = row:CreateFontString(nil, "OVERLAY")
        lbl:SetFontObject(T.F.small)
        lbl:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        lbl:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        lbl:SetText(labelText)
        row.label = lbl
        row:Hide()
        return row
    end

    -- Blackjack Rules Segmented
    local rBJ = MakeSettingRow(-28, "House rules")
    rBJ.seg = T:Segmented(rBJ, 212, 24, {
        { id = "CASINO",  label = "Casino",  tooltip = "Dealer hits S17, BJ 1:1, House wins 17-19 ties (~8.7% edge)" },
        { id = "VEGAS",   label = "Vegas",   tooltip = "Dealer hits S17, BJ 6:5, Ties push (~2.6% edge)" },
        { id = "CLASSIC", label = "Classic", tooltip = "Dealer stands S17, BJ 3:2, Ties push (~0.6% edge)" },
    }, function(val) FG.Games:SetLobbyOption("bjRules", val) end)
    rBJ.seg:SetPoint("TOPLEFT", rBJ, "TOPLEFT", 0, -16)
    rBJ.helper = rBJ:CreateFontString(nil, "OVERLAY")
    rBJ.helper:SetFontObject(T.F.small)
    rBJ.helper:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    rBJ.helper:SetPoint("TOPLEFT", rBJ.seg, "BOTTOMLEFT", 0, -4)
    self.setRowBJ = rBJ

    -- Bankroll Cover Meter (Blackjack & Slots)
    local rCov = CreateFrame("Frame", nil, sc)
    rCov:SetSize(212, 42)
    rCov:SetPoint("TOPLEFT", sc, "TOPLEFT", 12, -104)
    local covLbl = rCov:CreateFontString(nil, "OVERLAY")
    covLbl:SetFontObject(T.F.small)
    covLbl:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    covLbl:SetPoint("TOPLEFT", rCov, "TOPLEFT", 0, 0)
    covLbl:SetText("Bankroll cover")
    local covTrack = CreateFrame("Frame", nil, rCov)
    covTrack:SetSize(212, 7)
    covTrack:SetPoint("TOPLEFT", rCov, "TOPLEFT", 0, -18)
    T:Fill(covTrack, T.C.inset, "BACKGROUND", -4, 0)
    T:Border(covTrack, T.C.line1, 1, 0)
    local covFill = covTrack:CreateTexture(nil, "ARTWORK")
    covFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    covFill:SetPoint("TOPLEFT", covTrack, "TOPLEFT", 1, -1)
    covFill:SetHeight(5)
    covFill:SetWidth(1)
    rCov.fill = covFill
    local covSub = rCov:CreateFontString(nil, "OVERLAY")
    covSub:SetFontObject(T.F.small)
    covSub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    covSub:SetPoint("TOPLEFT", covTrack, "BOTTOMLEFT", 0, -4)
    covSub:SetWidth(212)
    covSub:SetJustifyH("LEFT")
    covSub:SetWordWrap(false)
    rCov.sub = covSub
    rCov:Hide()
    self.setRowCover = rCov

    -- Deathroll Mode Segmented
    local rDRMode = MakeSettingRow(-28, "Elimination mode")
    rDRMode.seg = T:Segmented(rDRMode, 212, 24, {
        { id = "ELIM",   label = "Last Man",     tooltip = "Players eliminated on rolling 1 until 1 champion remains." },
        { id = "SUDDEN", label = "Sudden Death", tooltip = "First player to roll 1 loses; all survivors split the pot." },
    }, function(val) FG.Games:SetLobbyOption("deathrollMode", val) end)
    rDRMode.seg:SetPoint("TOPLEFT", rDRMode, "TOPLEFT", 0, -16)
    self.setRowDRMode = rDRMode

    -- Deathroll Start Max Segmented
    local rDRMax = MakeSettingRow(-78, "Starting roll")
    rDRMax.seg = T:Segmented(rDRMax, 212, 24, {
        { id = 0,     label = "Auto" },
        { id = 100,   label = "100" },
        { id = 500,   label = "500" },
        { id = 1000,  label = "1k" },
        { id = 5000,  label = "5k" },
        { id = 10000, label = "10k" },
    }, function(val) FG.Games:SetLobbyOption("deathrollMax", val) end, { font = T.F.label })
    rDRMax.seg:SetPoint("TOPLEFT", rDRMax, "TOPLEFT", 0, -16)
    self.setRowDRMax = rDRMax

    -- Poker Stakes Segmented (% of table buy-in -> ante & bet/raise step!)
    local rPKStake = MakeSettingRow(-28, "Stakes (ante & raise)")
    rPKStake.seg = T:Segmented(rPKStake, 212, 24, {
        { id = 5,  label = "5% Deep",  tooltip = "Ante & Bet/Raise = 5% of table buy-in (20 bets deep)." },
        { id = 10, label = "10% Std",  tooltip = "Ante & Bet/Raise = 10% of table buy-in (10 bets deep)." },
        { id = 20, label = "20% Fast", tooltip = "Ante & Bet/Raise = 20% of table buy-in (5 bets deep)." },
    }, function(val) FG.Games:SetLobbyOption("pokerStakePct", val) end, { gold = true, font = T.F.label })
    rPKStake.seg:SetPoint("TOPLEFT", rPKStake, "TOPLEFT", 0, -16)
    self.setRowPKStake = rPKStake

    -- Poker Host Plays Segmented
    local rPKHost = MakeSettingRow(-78, "Host role")
    rPKHost.seg = T:Segmented(rPKHost, 212, 24, {
        { id = true,  label = "Plays",       tooltip = "Host takes a seat and plays their own hand." },
        { id = false, label = "Dealer only", tooltip = "Host deals and manages the table without playing." },
    }, function(val) FG.Games:SetLobbyOption("pokerHostPlays", val) end)
    rPKHost.seg:SetPoint("TOPLEFT", rPKHost, "TOPLEFT", 0, -16)
    self.setRowPKHost = rPKHost

    -- PvP Rake Segmented (shared across DR / Hold'em / High Roll)
    local rRake = MakeSettingRow(-128, "House rake")
    rRake.seg = T:Segmented(rRake, 212, 24, {
        { id = 0, label = "0%", tooltip = "No house rake — 100% of pot goes to winners." },
        { id = 2, label = "2%", tooltip = "2% transparent host rake on PvP pot." },
        { id = 5, label = "5%", tooltip = "5% transparent host rake on PvP pot." },
    }, function(val) FG.Games:SetLobbyOption("pvpRakePct", val) end, { gold = true })
    rRake.seg:SetPoint("TOPLEFT", rRake, "TOPLEFT", 0, -16)
    self.setRowRake = rRake

    -- Non-host Read-only Table Info rows (up to 4)
    self.infoKVRows = {}
    for i = 1, 4 do
        local kv = CreateFrame("Frame", nil, sc)
        kv:SetSize(212, 22)
        kv:SetPoint("TOPLEFT", sc, "TOPLEFT", 12, -30 - (i - 1) * 26)
        kv.k = kv:CreateFontString(nil, "OVERLAY")
        kv.k:SetFontObject(T.F.small)
        kv.k:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        kv.k:SetPoint("LEFT", kv, "LEFT", 0, 0)
        kv.v = kv:CreateFontString(nil, "OVERLAY")
        kv.v:SetFontObject(T.F.small)
        kv.v:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        kv.v:SetPoint("RIGHT", kv, "RIGHT", 0, 0)
        kv.v:SetJustifyH("RIGHT")
        kv:Hide()
        self.infoKVRows[i] = kv
    end

    -- Battle Lobby Container (Unified 3D Face-Off Arena + Bottom Side Picker!)
    local bat = CreateFrame("Frame", nil, p)
    bat:SetSize(STAGE_W, 198)
    bat:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -38)
    bat:Hide()
    self.lobbyBattle = bat

    -- Single Unified 3D Arena Viewport (640 x 146) where BOTH champions face each other!
    local lArena = CreateFrame("Frame", nil, bat)
    lArena:SetSize(STAGE_W, 146)
    lArena:SetPoint("TOPLEFT", bat, "TOPLEFT", 0, 0)
    T:Fill(lArena, { 0.03, 0.04, 0.06, 0.72 }, "BACKGROUND", -6, 1)

    local lWashL = lArena:CreateTexture(nil, "BACKGROUND", nil, -5)
    lWashL:SetPoint("TOPLEFT", lArena, "TOPLEFT", 1, -1)
    lWashL:SetPoint("BOTTOMRIGHT", lArena, "BOTTOM", 0, 1)
    T:Gradient(lWashL, "HORIZONTAL", { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.22 }, { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.02 })

    local lWashR = lArena:CreateTexture(nil, "BACKGROUND", nil, -5)
    lWashR:SetPoint("TOPLEFT", lArena, "TOP", 0, -1)
    lWashR:SetPoint("BOTTOMRIGHT", lArena, "BOTTOMRIGHT", -1, 1)
    T:Gradient(lWashR, "HORIZONTAL", { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.02 }, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.22 })

    -- Subtle arena stone floor + horizon + center clash glow
    local lFloor = lArena:CreateTexture(nil, "BACKGROUND", nil, -4)
    lFloor:SetPoint("BOTTOMLEFT", lArena, "BOTTOMLEFT", 1, 1)
    lFloor:SetPoint("BOTTOMRIGHT", lArena, "BOTTOMRIGHT", -1, 1)
    lFloor:SetHeight(38)
    T:Gradient(lFloor, "VERTICAL", { 0.02, 0.02, 0.03, 0.65 }, { 0.09, 0.11, 0.16, 0.18 })

    local lHorizon = lArena:CreateTexture(nil, "BACKGROUND", nil, -3)
    lHorizon:SetTexture("Interface\\Buttons\\WHITE8X8")
    lHorizon:SetPoint("BOTTOMLEFT", lArena, "BOTTOMLEFT", 1, 39)
    lHorizon:SetPoint("BOTTOMRIGHT", lArena, "BOTTOMRIGHT", -1, 39)
    lHorizon:SetHeight(1)
    lHorizon:SetVertexColor(1, 1, 1, 0.08)

    local lClash = lArena:CreateTexture(nil, "BACKGROUND", nil, -3)
    lClash:SetSize(200, 18)
    lClash:SetPoint("BOTTOM", lArena, "BOTTOM", 0, 12)
    lClash:SetTexture("Interface\\Buttons\\WHITE8X8")
    lClash:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.10)
    T:Circle(lClash)

    lArena._border = T:Border(lArena, T.C.line2, 1, 1)
    self.lobbyArena = lArena

    -- Both 3D PlayerModels inside the SAME unified lobbyArena facing each other (large overlapping viewports!)
    local function CreateLobbyArenaModel(sideIdx)
        local mdl = CreateFrame("PlayerModel", nil, lArena)
        mdl:SetSize(360, 144)
        mdl:SetPoint("CENTER", lArena, "CENTER", (sideIdx == 1) and -108 or 108, 0)
        mdl:EnableMouse(false)

        local fb = lArena:CreateTexture(nil, "ARTWORK")
        fb:SetSize(52, 52)
        fb:SetPoint("CENTER", mdl, "CENTER", 0, 0)
        fb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        fb:Hide()
        return mdl, fb
    end

    local lMdl1, lFb1 = CreateLobbyArenaModel(1)
    local lMdl2, lFb2 = CreateLobbyArenaModel(2)
    local lMaxMdlLvl = math.max(lMdl1:GetFrameLevel(), lMdl2:GetFrameLevel())

    -- Clickable left/right arena halves ABOVE models so players can click directly on a fighter!
    local function CreateLobbyArenaHalf(sideIdx)
        local half = CreateFrame("Button", nil, lArena)
        half:SetSize(STAGE_W / 2, 146)
        half:SetPoint(sideIdx == 1 and "TOPLEFT" or "TOPRIGHT", lArena, sideIdx == 1 and "TOPLEFT" or "TOPRIGHT", 0, 0)
        half:SetFrameLevel(lMaxMdlLvl + 3)
        local sideCol = (sideIdx == 1) and T.C.crimson or T.C.azure
        half._sideCol = sideCol

        local hi = half:CreateTexture(nil, "BACKGROUND", nil, 0)
        hi:SetPoint("TOPLEFT", half, "TOPLEFT", 1, -1)
        hi:SetPoint("BOTTOMRIGHT", half, "BOTTOMRIGHT", -1, 1)
        hi:SetTexture("Interface\\Buttons\\WHITE8X8")
        hi:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0)
        half._hi = hi

        local topEdge = half:CreateTexture(nil, "ARTWORK")
        topEdge:SetTexture("Interface\\Buttons\\WHITE8X8")
        topEdge:SetPoint("TOPLEFT", half, "TOPLEFT", 1, -1)
        topEdge:SetPoint("TOPRIGHT", half, "TOPRIGHT", -1, -1)
        topEdge:SetHeight(2)
        topEdge:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0.45)
        half._topEdge = topEdge

        half:SetScript("OnEnter", function(selfBtn)
            if not selfBtn._picked then
                selfBtn._hi:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0.08)
                selfBtn._topEdge:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0.95)
            end
            if selfBtn._ttTitle then
                GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(selfBtn._ttTitle, 1, 0.92, 0.72)
                if selfBtn._ttBody then GameTooltip:AddLine(selfBtn._ttBody, 0.78, 0.82, 0.90, true) end
                GameTooltip:Show()
            end
        end)
        half:SetScript("OnLeave", function(selfBtn)
            if not selfBtn._picked then
                selfBtn._hi:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0)
                selfBtn._topEdge:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0.45)
            end
            GameTooltip:Hide()
        end)
        half:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            FG.Games:RequestPickSide(sideIdx)
        end)
        return half
    end

    local lHalf1 = CreateLobbyArenaHalf(1)
    local lHalf2 = CreateLobbyArenaHalf(2)

    -- High-level non-interactive HUD Overlay ABOVE models & click halves!
    local lOv = CreateFrame("Frame", nil, lArena)
    lOv:SetAllPoints()
    lOv:EnableMouse(false)
    lOv:SetFrameLevel(lMaxMdlLvl + 6)

    -- Top-center compact VS Medallion
    local vsMed = CreateFrame("Frame", nil, lOv)
    vsMed:SetSize(34, 34)
    vsMed:SetPoint("TOP", lOv, "TOP", 0, -6)
    local vsFill = T:Fill(vsMed, T.C.bg3, "BACKGROUND", -4, 1)
    T:Circle(vsFill)
    T:Border(vsMed, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.70 }, 1, 1)
    local vsTxt = vsMed:CreateFontString(nil, "OVERLAY")
    vsTxt:SetFontObject(T.F.h2)
    vsTxt:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    vsTxt:SetPoint("CENTER")
    vsTxt:SetText("VS")

    -- Corner fighter headers + ability icon pips + bottom picker buttons
    local function BuildLobbyChampSlot(sideIdx, mdl, fb, half)
        local isLeft = (sideIdx == 1)
        local sideCol = isLeft and T.C.crimson or T.C.azure
        local slot = {
            side = sideIdx, model = mdl, fallbackIcon = fb, half = half, _sideCol = sideCol,
            abIcons = {},
        }

        local icBox = CreateFrame("Frame", nil, lOv)
        icBox:SetSize(26, 26)
        icBox:SetPoint(isLeft and "TOPLEFT" or "TOPRIGHT", lOv, isLeft and "TOPLEFT" or "TOPRIGHT", isLeft and 10 or -10, -8)
        T:Fill(icBox, T.C.inset, "BACKGROUND", -4, 1)
        T:Border(icBox, { sideCol[1], sideCol[2], sideCol[3], 0.70 }, 1, 1)
        local ic = icBox:CreateTexture(nil, "ARTWORK")
        ic:SetPoint("TOPLEFT", icBox, "TOPLEFT", 2, -2)
        ic:SetPoint("BOTTOMRIGHT", icBox, "BOTTOMRIGHT", -2, 2)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        slot.icon = ic

        local nameTxt = lOv:CreateFontString(nil, "OVERLAY")
        nameTxt:SetFontObject(T.F.h2o)
        if isLeft then
            nameTxt:SetPoint("TOPLEFT", icBox, "TOPRIGHT", 8, 1)
            nameTxt:SetJustifyH("LEFT")
        else
            nameTxt:SetPoint("TOPRIGHT", icBox, "TOPLEFT", -8, 1)
            nameTxt:SetJustifyH("RIGHT")
        end
        nameTxt:SetWidth(150)
        slot.nameTxt = nameTxt

        -- 3 compact ability icon squares beneath fighter name
        for k = 1, 3 do
            local abBox = CreateFrame("Frame", nil, lOv)
            abBox:SetSize(16, 16)
            if isLeft then
                abBox:SetPoint("TOPLEFT", icBox, "TOPRIGHT", 8 + (k - 1) * 20, -16)
            else
                abBox:SetPoint("TOPRIGHT", icBox, "TOPLEFT", -8 - (k - 1) * 20, -16)
            end
            T:Fill(abBox, T.C.inset, "BACKGROUND", -4, 0)
            T:Border(abBox, { 1, 1, 1, 0.20 }, 1, 0)
            local aTex = abBox:CreateTexture(nil, "ARTWORK")
            aTex:SetPoint("TOPLEFT", abBox, "TOPLEFT", 1, -1)
            aTex:SetPoint("BOTTOMRIGHT", abBox, "BOTTOMRIGHT", -1, 1)
            aTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            slot.abIcons[k] = aTex
        end

        local pickChip = T:Chip(lOv, "YOUR PICK", "emerald", { height = 18 })
        pickChip:SetPoint(isLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", lOv, isLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", isLeft and 10 or -10, 8)
        pickChip:Hide()
        slot.pickChip = pickChip

        -- Bottom Side-Picker Button (218 x 44)
        local pBtn = CreateFrame("Button", nil, bat)
        pBtn:SetSize(218, 44)
        pBtn:SetPoint(isLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", bat, isLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, 0)
        pBtn._bg = T:Fill(pBtn, T.C.bg2, "BACKGROUND", -5, 1)
        pBtn._border = T:Border(pBtn, { sideCol[1], sideCol[2], sideCol[3], 0.50 }, 1, 1)
        pBtn._glow = T:Glow(pBtn, T.C.emerald, 2, 0.30)

        local stripe = pBtn:CreateTexture(nil, "ARTWORK")
        stripe:SetTexture("Interface\\Buttons\\WHITE8X8")
        stripe:SetWidth(3)
        if isLeft then
            stripe:SetPoint("TOPLEFT", pBtn, "TOPLEFT", 1, -1)
            stripe:SetPoint("BOTTOMLEFT", pBtn, "BOTTOMLEFT", 1, 1)
        else
            stripe:SetPoint("TOPRIGHT", pBtn, "TOPRIGHT", -1, -1)
            stripe:SetPoint("BOTTOMRIGHT", pBtn, "BOTTOMRIGHT", -1, 1)
        end
        stripe:SetVertexColor(sideCol[1], sideCol[2], sideCol[3], 0.90)
        pBtn._stripe = stripe

        local bTop = pBtn:CreateFontString(nil, "OVERLAY")
        bTop:SetFontObject(T.F.h2)
        bTop:SetPoint("TOPLEFT", pBtn, "TOPLEFT", isLeft and 12 or 10, -7)
        bTop:SetPoint("TOPRIGHT", pBtn, "TOPRIGHT", isLeft and -10 or -12, -7)
        bTop:SetJustifyH(isLeft and "LEFT" or "RIGHT")
        bTop:SetWordWrap(false)
        pBtn.topTxt = bTop

        local bSub = pBtn:CreateFontString(nil, "OVERLAY")
        bSub:SetFontObject(T.F.small)
        bSub:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        bSub:SetPoint("BOTTOMLEFT", pBtn, "BOTTOMLEFT", isLeft and 12 or 10, 7)
        bSub:SetPoint("BOTTOMRIGHT", pBtn, "BOTTOMRIGHT", isLeft and -10 or -12, 7)
        bSub:SetJustifyH(isLeft and "LEFT" or "RIGHT")
        bSub:SetWordWrap(false)
        pBtn.subTxt = bSub

        pBtn:SetScript("OnEnter", function(selfBtn)
            if not selfBtn._picked then
                selfBtn._border:SetColor({ sideCol[1], sideCol[2], sideCol[3], 0.92 })
                selfBtn._bg:SetVertexColor(T.C.bg3[1], T.C.bg3[2], T.C.bg3[3], 1)
            end
            if half._ttTitle then
                GameTooltip:SetOwner(selfBtn, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(half._ttTitle, 1, 0.92, 0.72)
                if half._ttBody then GameTooltip:AddLine(half._ttBody, 0.78, 0.82, 0.90, true) end
                GameTooltip:Show()
            end
        end)
        pBtn:SetScript("OnLeave", function(selfBtn)
            if not selfBtn._picked then
                selfBtn._border:SetColor({ sideCol[1], sideCol[2], sideCol[3], 0.50 })
                selfBtn._bg:SetVertexColor(T.C.bg2[1], T.C.bg2[2], T.C.bg2[3], 1)
            end
            GameTooltip:Hide()
        end)
        pBtn:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            FG.Games:RequestPickSide(sideIdx)
        end)
        slot.pickBtn = pBtn
        return slot
    end

    self.lobbyChamp1 = BuildLobbyChampSlot(1, lMdl1, lFb1, lHalf1)
    self.lobbyChamp2 = BuildLobbyChampSlot(2, lMdl2, lFb2, lHalf2)

    -- Center Host Controls (Swap + Rake) & Player Caption (width = 192 between the 2 pickers)
    local bCenter = CreateFrame("Frame", nil, bat)
    bCenter:SetSize(192, 44)
    bCenter:SetPoint("BOTTOM", bat, "BOTTOM", 0, 0)

    local swapBtn = T:Button(bCenter, "secondary", "S", "Swap", { width = 66, height = 22 })
    swapBtn:SetPoint("TOPLEFT", bCenter, "TOPLEFT", 6, -3)
    swapBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:RerollBattleMatchup()
    end)
    swapBtn:SetTooltip("Swap Matchup", "Cycle to the next iconic Azeroth champion duel.")
    self.battleSwapBtn = swapBtn

    local bRakeLbl = bCenter:CreateFontString(nil, "OVERLAY")
    bRakeLbl:SetFontObject(T.F.label)
    bRakeLbl:SetPoint("LEFT", swapBtn, "RIGHT", 6, 0)
    bRakeLbl:SetText("RAKE")
    bRakeLbl:Hide()
    self.battleRakeLbl = bRakeLbl

    local bRakeSeg = T:Segmented(bCenter, 106, 22, {
        { id = 0, label = "0%" },
        { id = 2, label = "2%" },
        { id = 5, label = "5%" },
    }, function(val) FG.Games:SetLobbyOption("pvpRakePct", val) end, { gold = true, font = T.F.label })
    bRakeSeg:SetPoint("TOPRIGHT", bCenter, "TOPRIGHT", -6, -3)
    self.battleRakeSeg = bRakeSeg

    local bFoot = bCenter:CreateFontString(nil, "OVERLAY")
    bFoot:SetFontObject(T.F.small)
    bFoot:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    bFoot:SetPoint("BOTTOM", bCenter, "BOTTOM", 0, 4)
    bFoot:SetWidth(188)
    bFoot:SetJustifyH("CENTER")
    bFoot:SetWordWrap(false)
    bFoot:SetText("Click a fighter · Winners split pot")
    self.battleLobbyFoot = bFoot

    -- Mount Derby Lobby Container (Your 3D Stable + Name Your Mount + 8-Mount Picker!)
    local rLob = CreateFrame("Frame", nil, p)
    rLob:SetSize(STAGE_W, 198)
    rLob:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -38)
    rLob:Hide()
    self.lobbyRace = rLob

    -- Left Stable Card (306 x 196): Live 3D Mount Preview + Custom Mount Name Input
    local stCard = CreateFrame("Frame", nil, rLob)
    stCard:SetSize(306, 196)
    stCard:SetPoint("TOPLEFT", rLob, "TOPLEFT", 0, 0)
    T:Fill(stCard, { 0.03, 0.05, 0.05, 0.80 }, "BACKGROUND", -6, 1)
    local stGlow = stCard:CreateTexture(nil, "BACKGROUND", nil, -5)
    stGlow:SetPoint("TOPLEFT", stCard, "TOPLEFT", 1, -1)
    stGlow:SetPoint("BOTTOMRIGHT", stCard, "BOTTOMRIGHT", -1, 44)
    T:Gradient(stGlow, "VERTICAL", { T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.05 }, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.14 })
    local stFloor = stCard:CreateTexture(nil, "BACKGROUND", nil, -4)
    stFloor:SetSize(220, 20)
    stFloor:SetPoint("BOTTOM", stCard, "BOTTOM", 0, 48)
    stFloor:SetTexture("Interface\\Buttons\\WHITE8X8")
    stFloor:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.14)
    T:Circle(stFloor)
    T:Border(stCard, T.C.line2, 1, 1)

    local rMdl = CreateFrame("PlayerModel", nil, stCard)
    rMdl:SetSize(296, 152)
    rMdl:SetPoint("TOP", stCard, "TOP", 0, -2)
    rMdl:EnableMouse(false)
    self.lobbyRaceModel = rMdl

    local rFb = stCard:CreateTexture(nil, "ARTWORK")
    rFb:SetSize(56, 56)
    rFb:SetPoint("CENTER", rMdl, "CENTER", 0, 0)
    rFb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    rFb:Hide()
    self.lobbyRaceFallback = rFb

    local rOv = CreateFrame("Frame", nil, stCard)
    rOv:SetAllPoints()
    rOv:EnableMouse(false)
    rOv:SetFrameLevel(rMdl:GetFrameLevel() + 6)

    local rStLbl = rOv:CreateFontString(nil, "OVERLAY")
    rStLbl:SetFontObject(T.F.label)
    rStLbl:SetPoint("TOPLEFT", rOv, "TOPLEFT", 10, -8)
    rStLbl:SetText("YOUR MOUNT")
    self.lobbyRaceLeftTitle = rStLbl

    local rMountChip = T:Chip(rOv, "Swift Palomino", "gold", { height = 18, rawCase = true })
    rMountChip:SetPoint("TOPRIGHT", rOv, "TOPRIGHT", -8, -6)
    self.lobbyRaceSpeciesChip = rMountChip

    local rNamePreview = rOv:CreateFontString(nil, "OVERLAY")
    rNamePreview:SetFontObject(T.F.h2o)
    rNamePreview:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    rNamePreview:SetPoint("BOTTOM", rOv, "BOTTOM", 0, 46)
    rNamePreview:SetWidth(286)
    rNamePreview:SetJustifyH("CENTER")
    rNamePreview:SetWordWrap(false)
    self.lobbyRaceNamePreview = rNamePreview

    -- Bottom Name Input Bar inside Stable Card (frameLevel above model!)
    local nameBar = CreateFrame("Frame", nil, stCard)
    nameBar:SetSize(292, 34)
    nameBar:SetPoint("BOTTOM", stCard, "BOTTOM", 0, 6)
    nameBar:SetFrameLevel(rMdl:GetFrameLevel() + 8)
    self.raceNameBar = nameBar

    -- Bottom Trackside Bettor Bar inside Stable Card (shown when on Rail instead of rename input)
    local railNoteBar = CreateFrame("Frame", nil, stCard)
    railNoteBar:SetSize(292, 30)
    railNoteBar:SetPoint("BOTTOM", stCard, "BOTTOM", 0, 8)
    railNoteBar:SetFrameLevel(rMdl:GetFrameLevel() + 8)
    T:Fill(railNoteBar, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.14 }, "BACKGROUND", -4, 0)
    T:Border(railNoteBar, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.55 }, 1, 0)
    local rnTxt = railNoteBar:CreateFontString(nil, "OVERLAY")
    rnTxt:SetFontObject(T.F.small)
    rnTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
    rnTxt:SetPoint("CENTER")
    rnTxt:SetWidth(280)
    rnTxt:SetJustifyH("CENTER")
    rnTxt:SetWordWrap(false)
    railNoteBar.text = rnTxt
    railNoteBar:Hide()
    self.raceRailNoteBar = railNoteBar

    local function CommitMountConfig(forceMountId, forceName)
        local me = FG.Games:GetMyPlayerEntry()
        local mid = forceMountId or (me and me.mountId) or tonumber(FG:GetSetting("raceMountId", 1)) or 1
        local txt = forceName or (self.raceNameInput and self.raceNameInput:GetText()) or ""
        FG.Games:RequestSetMount(mid, txt)
    end

    local nameInp = T:Input(nameBar, 188, 28, {
        placeholder = "Name your mount...",
        tooltip     = "Mount Name",
        tooltipBody = "Give your mount a funny name (up to 20 characters). Press Enter or click Save!",
        onCommit    = function(txt)
            FG:PlaySound("CLICK")
            CommitMountConfig(nil, txt)
        end,
    })
    if nameInp.box and nameInp.box.SetMaxLetters then nameInp.box:SetMaxLetters(20) end
    nameInp:SetPoint("LEFT", nameBar, "LEFT", 0, 0)
    self.raceNameInput = nameInp

    local randBtn = T:Button(nameBar, "secondary", "S", "", { width = 30, height = 28, icon = FG.ICONS.DICE })
    randBtn:SetPoint("LEFT", nameInp, "RIGHT", 6, 0)
    randBtn:SetScript("OnClick", function()
        FG:PlaySound("DICE_TICK")
        local funny = FG.Games:PickRandomFunnyMountName(nameInp:GetText())
        nameInp:SetText(funny)
        CommitMountConfig(nil, funny)
    end)
    randBtn:SetTooltip("Random Funny Name", "Roll a hilarious derby horse name!")
    self.raceRandNameBtn = randBtn

    local saveNameBtn = T:Button(nameBar, "gold", "S", "Save", { width = 62, height = 28 })
    saveNameBtn:SetPoint("LEFT", randBtn, "RIGHT", 6, 0)
    saveNameBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if nameInp.ClearFocus then nameInp:ClearFocus() end
        CommitMountConfig(nil, nameInp:GetText())
    end)
    self.raceSaveNameBtn = saveNameBtn

    -- Right Panel (322 x 196): 8-Mount Grid (4x2) for Racers OR 6-Lane Picker for Trackside Rail Bettors!
    local rPickCard = T:Card(rLob, { bg = T.C.bg2, border = T.C.line1, eyebrow = "CHOOSE YOUR MOUNT", pad = 10 })
    rPickCard:SetSize(322, 196)
    rPickCard:SetPoint("TOPRIGHT", rLob, "TOPRIGHT", 0, 0)
    self.racePickCard = rPickCard

    local rRoleBtn = T:Button(rPickCard, "secondary", "S", "Bet on Rail", { width = 82, height = 18 })
    rRoleBtn:SetPoint("TOPRIGHT", rPickCard, "TOPRIGHT", -8, -5)
    rRoleBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local meP = FG.Games:GetMyPlayerEntry()
        if not meP then return end
        FG.Games:RequestToggleRole(meP.role ~= "RAIL")
    end)
    self.raceRoleToggleBtn = rRoleBtn

    -- 6 Clickable Trackside Bet Tiles (2x3 grid, shown when player is on the Rail!)
    self.raceRailTiles = {}
    for idx = 1, 6 do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        local rTile = CreateFrame("Button", nil, rPickCard)
        rTile:SetSize(148, 38)
        rTile:SetPoint("TOPLEFT", rPickCard, "TOPLEFT", 10 + col * 154, -28 - row * 42)
        rTile._bg = T:Fill(rTile, T.C.inset, "BACKGROUND", -4, 1)
        rTile._border = T:Border(rTile, T.C.line2, 1, 1)
        rTile._glow = T:Glow(rTile, T.C.emerald, 2, 0.25)

        local ric = rTile:CreateTexture(nil, "ARTWORK")
        ric:SetSize(24, 24)
        ric:SetPoint("LEFT", rTile, "LEFT", 6, 0)
        ric:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        rTile.icon = ric

        local rTop = rTile:CreateFontString(nil, "OVERLAY")
        rTop:SetFontObject(T.F.small)
        rTop:SetPoint("TOPLEFT", ric, "TOPRIGHT", 6, 1)
        rTop:SetPoint("TOPRIGHT", rTile, "TOPRIGHT", -6, -5)
        rTop:SetJustifyH("LEFT")
        rTop:SetWordWrap(false)
        rTile.topTxt = rTop

        local rSub = rTile:CreateFontString(nil, "OVERLAY")
        rSub:SetFontObject(T.F.small)
        rSub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        rSub:SetPoint("BOTTOMLEFT", ric, "BOTTOMRIGHT", 6, -1)
        rSub:SetPoint("BOTTOMRIGHT", rTile, "BOTTOMRIGHT", -6, 5)
        rSub:SetJustifyH("LEFT")
        rSub:SetWordWrap(false)
        rTile.subTxt = rSub

        rTile:SetScript("OnEnter", function(selfT)
            if not selfT._selected and selfT._laneRgb then
                selfT._border:SetColor({ selfT._laneRgb[1], selfT._laneRgb[2], selfT._laneRgb[3], 0.92 })
                selfT._bg:SetVertexColor(T.C.bg3[1], T.C.bg3[2], T.C.bg3[3], 1)
            end
        end)
        rTile:SetScript("OnLeave", function(selfT)
            if not selfT._selected and selfT._laneRgb then
                selfT._border:SetColor({ selfT._laneRgb[1], selfT._laneRgb[2], selfT._laneRgb[3], 0.40 })
                selfT._bg:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
            end
        end)
        rTile:SetScript("OnClick", function(selfT)
            if selfT._targetName then
                FG:PlaySound("CLICK")
                FG.Games:RequestSetRailTarget(selfT._targetName)
            end
        end)
        rTile:Hide()
        self.raceRailTiles[idx] = rTile
    end

    self.raceMountTiles = {}
    for idx = 1, #FG.Games.RACE_MOUNTS do
        local mt = FG.Games.RACE_MOUNTS[idx]
        local col = (idx - 1) % 4
        local row = math.floor((idx - 1) / 4)

        local tile = CreateFrame("Button", nil, rPickCard)
        tile:SetSize(72, 58)
        tile:SetPoint("TOPLEFT", rPickCard, "TOPLEFT", 10 + col * 76, -28 - row * 64)
        tile._bg = T:Fill(tile, T.C.inset, "BACKGROUND", -4, 1)
        tile._border = T:Border(tile, T.C.line2, 1, 1)
        tile._glow = T:Glow(tile, T.C.emerald, 2, 0.28)
        tile._mountId = mt.id

        local ic = tile:CreateTexture(nil, "ARTWORK")
        ic:SetSize(28, 28)
        ic:SetPoint("TOP", tile, "TOP", 0, -7)
        ic:SetTexture(mt.icon)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local lbl = tile:CreateFontString(nil, "OVERLAY")
        lbl:SetFontObject(T.F.small)
        lbl:SetPoint("BOTTOM", tile, "BOTTOM", 0, 5)
        lbl:SetWidth(68)
        lbl:SetJustifyH("CENTER")
        lbl:SetWordWrap(false)
        lbl:SetText(mt.short)
        tile.lbl = lbl

        tile:SetScript("OnEnter", function(selfT)
            if not selfT._selected then
                selfT._border:SetColor({ mt.rgb[1], mt.rgb[2], mt.rgb[3], 0.85 })
                selfT._bg:SetVertexColor(T.C.bg3[1], T.C.bg3[2], T.C.bg3[3], 1)
            end
        end)
        tile:SetScript("OnLeave", function(selfT)
            if not selfT._selected then
                selfT._border:SetColor(T.C.line2)
                selfT._bg:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
            end
        end)
        tile:SetScript("OnClick", function()
            FG:PlaySound("CLICK")
            CommitMountConfig(mt.id, nameInp:GetText())
        end)
        T:AttachTooltip(tile, mt.name, "Click to ride " .. mt.name .. " in the Mount Derby! All mounts have equal winning odds.", "ANCHOR_TOP")
        self.raceMountTiles[idx] = tile
    end

    local rRakeLbl = rPickCard:CreateFontString(nil, "OVERLAY")
    rRakeLbl:SetFontObject(T.F.label)
    rRakeLbl:SetPoint("BOTTOMLEFT", rPickCard, "BOTTOMLEFT", 12, 14)
    rRakeLbl:SetText("HOUSE RAKE")
    self.raceRakeLbl = rRakeLbl

    local rRakeSeg = T:Segmented(rPickCard, 126, 22, {
        { id = 0, label = "0%" },
        { id = 2, label = "2%" },
        { id = 5, label = "5%" },
    }, function(val) FG.Games:SetLobbyOption("pvpRakePct", val) end, { gold = true, font = T.F.label })
    rRakeSeg:SetPoint("BOTTOMRIGHT", rPickCard, "BOTTOMRIGHT", -10, 10)
    self.raceRakeSeg = rRakeSeg

    local rPlayerFoot = rPickCard:CreateFontString(nil, "OVERLAY")
    rPlayerFoot:SetFontObject(T.F.small)
    rPlayerFoot:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    rPlayerFoot:SetPoint("BOTTOM", rPickCard, "BOTTOM", 0, 13)
    rPlayerFoot:SetText("All mounts race at equal odds · 1st place takes pot!")
    self.raceLobbyFoot = rPlayerFoot

    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3B: Blackjack Felt Stage
---------------------------------------------------------------------
function UI:BuildStageBlackjack(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageBlackjack = p

    local dLbl = p:CreateFontString(nil, "OVERLAY")
    dLbl:SetFontObject(T.F.label)
    dLbl:SetTextColor(1, 1, 1, 0.55)
    dLbl:SetPoint("TOP", p, "TOP", 0, 0)
    dLbl:SetText("DEALER")

    self.bjDealerCards = {}
    for i = 1, 6 do
        self.bjDealerCards[i] = CreatePlayingCard(p, "L")
    end

    local dTot = T:Chip(p, "0", "neutral", { height = 22, font = T.F.button, rawCase = true })
    self.bjDealerChip = dTot

    local feltPrint = p:CreateFontString(nil, "OVERLAY")
    feltPrint:SetFontObject(T.F.label)
    feltPrint:SetTextColor(1, 1, 1, 0.22)
    feltPrint:SetPoint("TOP", p, "TOP", 0, -90)
    feltPrint:SetJustifyH("CENTER")
    self.bjFeltPrint = feltPrint

    -- 4 Seat plates (148 x 114, gap 10)
    self.bjSeats = {}
    for s = 1, 4 do
        local plate = CreateFrame("Frame", nil, p)
        plate:SetSize(148, 114)
        plate._fill = T:Fill(plate, T.C.plate, "BACKGROUND", -5, 1)
        plate._border = T:Border(plate, { 1, 1, 1, 0.08 }, 1, 1)
        plate._glow = T:Glow(plate, T.C.emerald, 3, 0.30)

        local hdrBg = plate:CreateTexture(nil, "BACKGROUND", nil, -4)
        hdrBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        hdrBg:SetPoint("TOPLEFT", plate, "TOPLEFT", 1, -1)
        hdrBg:SetPoint("TOPRIGHT", plate, "TOPRIGHT", -1, -1)
        hdrBg:SetHeight(22)
        hdrBg:SetVertexColor(0, 0, 0, 0.16)
        plate._hdrBg = hdrBg

        local nameTxt = plate:CreateFontString(nil, "OVERLAY")
        nameTxt:SetFontObject(T.F.small)
        nameTxt:SetPoint("TOPLEFT", plate, "TOPLEFT", 8, -5)
        nameTxt:SetWidth(94)
        nameTxt:SetJustifyH("LEFT")
        nameTxt:SetWordWrap(false)
        plate.nameTxt = nameTxt

        local tagChip = T:Chip(plate, "YOU", "solidGold", { height = 15 })
        tagChip:SetPoint("TOPRIGHT", plate, "TOPRIGHT", -5, -4)
        tagChip:Hide()
        plate.tagChip = tagChip

        plate.cards = {}
        for c = 1, 5 do
            plate.cards[c] = CreatePlayingCard(plate, "M")
        end

        local footChip = T:Chip(plate, "", "neutral", { height = 18, rawCase = true })
        footChip:SetPoint("BOTTOM", plate, "BOTTOM", 0, 6)
        plate.footChip = footChip

        plate:Hide()
        self.bjSeats[s] = plate
    end

    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3C: Texas Hold'em Felt Stage
---------------------------------------------------------------------
function UI:BuildStageHoldem(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageHoldem = p

    -- Up to 4 opponent seats (152 x 50) + overflow stub (+N)
    self.pokerOppSeats = {}
    for i = 1, 4 do
        local seat = CreateFrame("Frame", nil, p)
        seat:SetSize(152, 50)
        seat._fill = T:Fill(seat, T.C.plate, "BACKGROUND", -5, 1)
        seat._border = T:Border(seat, { 1, 1, 1, 0.08 }, 1, 1)
        seat._glow = T:Glow(seat, T.C.azure, 2, 0.25)

        seat.cards = { CreatePlayingCard(seat, "S"), CreatePlayingCard(seat, "S") }
        seat.cards[1]:SetPoint("LEFT", seat, "LEFT", 6, 0)
        seat.cards[2]:SetPoint("LEFT", seat, "LEFT", 20, 0)

        seat.nameTxt = seat:CreateFontString(nil, "OVERLAY")
        seat.nameTxt:SetFontObject(T.F.small)
        seat.nameTxt:SetPoint("TOPLEFT", seat, "TOPLEFT", 48, -7)
        seat.nameTxt:SetWidth(98)
        seat.nameTxt:SetJustifyH("LEFT")
        seat.nameTxt:SetWordWrap(false)

        seat.statusChip = T:Chip(seat, "WAIT", "neutral", { height = 17, dot = true })
        seat.statusChip:SetPoint("BOTTOMLEFT", seat, "BOTTOMLEFT", 48, 7)

        seat.betTxt = seat:CreateFontString(nil, "OVERLAY")
        seat.betTxt:SetFontObject(T.F.small)
        seat.betTxt:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
        seat.betTxt:SetPoint("BOTTOMRIGHT", seat, "BOTTOMRIGHT", -6, 8)
        seat.betTxt:SetJustifyH("RIGHT")

        seat:Hide()
        self.pokerOppSeats[i] = seat
    end

    -- Overflow stub for 5+ opponents
    local ovStub = CreateFrame("Frame", nil, p)
    ovStub:SetSize(56, 50)
    ovStub:EnableMouse(true)
    T:Fill(ovStub, T.C.plate, "BACKGROUND", -5, 1)
    T:Border(ovStub, { 1, 1, 1, 0.14 }, 1, 1)
    local ovTxt = ovStub:CreateFontString(nil, "OVERLAY")
    ovTxt:SetFontObject(T.F.h2)
    ovTxt:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    ovTxt:SetPoint("CENTER", ovStub, "CENTER", 0, 5)
    local ovSub = ovStub:CreateFontString(nil, "OVERLAY")
    ovSub:SetFontObject(T.F.label)
    ovSub:SetPoint("BOTTOM", ovStub, "BOTTOM", 0, 7)
    ovSub:SetText("MORE")
    ovStub.countTxt = ovTxt
    ovStub:Hide()
    self.pokerOverflowStub = ovStub

    -- Center Board Row: Pot (left) | 5 Community Slots (center) | Street (right)
    self.pokerPotStat = T:Stat(p, "POT", "LEFT", T.F.hero)
    self.pokerPotStat:SetWidth(134)
    self.pokerPotStat:SetPoint("TOPLEFT", p, "TOPLEFT", 24, -74)
    self.pokerToCallTxt = p:CreateFontString(nil, "OVERLAY")
    self.pokerToCallTxt:SetFontObject(T.F.small)
    self.pokerToCallTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    self.pokerToCallTxt:SetPoint("TOPLEFT", self.pokerPotStat, "BOTTOMLEFT", 0, -4)

    self.pokerBoardSlots = {}
    self.pokerBoardCards = {}
    local slotXs = { 196, 242, 288, 344, 400 } -- Flop | Turn | River grouping
    for i = 1, 5 do
        local sl = CreateFrame("Frame", nil, p)
        sl:SetSize(40, 56)
        sl:SetPoint("TOPLEFT", p, "TOPLEFT", slotXs[i], -72)
        T:Fill(sl, { 0, 0, 0, 0.22 }, "BACKGROUND", -5, 1)
        T:Border(sl, { 1, 1, 1, 0.10 }, 1, 1)
        self.pokerBoardSlots[i] = sl

        local card = CreatePlayingCard(p, "L")
        card:SetPoint("CENTER", sl, "CENTER", 0, 0)
        self.pokerBoardCards[i] = card
    end

    self.pokerStreetStat = T:Stat(p, "ROUND", "RIGHT", T.F.h2)
    self.pokerStreetStat:SetWidth(150)
    self.pokerStreetStat:SetPoint("TOPRIGHT", p, "TOPRIGHT", -24, -74)
    self.pokerRaisesTxt = p:CreateFontString(nil, "OVERLAY")
    self.pokerRaisesTxt:SetFontObject(T.F.small)
    self.pokerRaisesTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    self.pokerRaisesTxt:SetPoint("TOPRIGHT", self.pokerStreetStat, "BOTTOMRIGHT", 0, -4)
    self.pokerRaisesTxt:SetJustifyH("RIGHT")

    -- Hero Plate (440 x 74 centered at bottom)
    local hero = CreateFrame("Frame", nil, p)
    hero:SetSize(440, 74)
    hero:SetPoint("BOTTOM", p, "BOTTOM", 0, 2)
    hero._fill = T:Fill(hero, T.C.plate, "BACKGROUND", -5, 1)
    hero._border = T:Border(hero, { 1, 1, 1, 0.12 }, 1, 1)
    hero._glow = T:Glow(hero, T.C.emerald, 3, 0.30)

    hero.cards = { CreatePlayingCard(hero, "L"), CreatePlayingCard(hero, "L") }
    hero.cards[1]:SetPoint("LEFT", hero, "LEFT", 12, 0)
    hero.cards[2]:SetPoint("LEFT", hero, "LEFT", 58, 0)

    hero.eyebrow = hero:CreateFontString(nil, "OVERLAY")
    hero.eyebrow:SetFontObject(T.F.label)
    hero.eyebrow:SetPoint("TOPLEFT", hero, "TOPLEFT", 112, -11)
    hero.eyebrow:SetText("YOUR HAND")

    hero.rankTxt = hero:CreateFontString(nil, "OVERLAY")
    hero.rankTxt:SetFontObject(T.F.h2)
    hero.rankTxt:SetPoint("TOPLEFT", hero, "TOPLEFT", 112, -26)
    hero.rankTxt:SetWidth(240)
    hero.rankTxt:SetJustifyH("LEFT")
    hero.rankTxt:SetWordWrap(false)

    hero.subTxt = hero:CreateFontString(nil, "OVERLAY")
    hero.subTxt:SetFontObject(T.F.small)
    hero.subTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    hero.subTxt:SetPoint("TOPLEFT", hero, "TOPLEFT", 112, -48)
    hero.subTxt:SetWidth(316)
    hero.subTxt:SetJustifyH("LEFT")
    hero.subTxt:SetWordWrap(false)

    hero.winChip = T:Chip(hero, "WINNER", "solidGold", { height = 19 })
    hero.winChip:SetPoint("TOPRIGHT", hero, "TOPRIGHT", -10, -10)
    hero.winChip:Hide()

    self.pokerHeroPlate = hero
    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3D: High Roll & Deathroll Stage
---------------------------------------------------------------------
function UI:BuildStageDice(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageDice = p

    local title = p:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(T.F.h2)
    title:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -2)
    self.diceTitle = title

    local rangeChip = T:Chip(p, "1-1000", "neutral", { height = 19, rawCase = true })
    rangeChip:SetPoint("LEFT", title, "RIGHT", 10, 0)
    self.diceRangeChip = rangeChip

    local modeChip = T:Chip(p, "LAST MAN STANDING", "crimson", { height = 19 })
    modeChip:SetPoint("LEFT", rangeChip, "RIGHT", 8, 0)
    modeChip:Hide()
    self.diceModeChip = modeChip

    self.dicePotStat = T:Stat(p, "POT", "RIGHT", T.F.hero)
    self.dicePotStat:SetWidth(140)
    self.dicePotStat:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, 0)

    -- Center Readout Box (216 x 88)
    local box = CreateFrame("Frame", nil, p)
    box:SetSize(216, 88)
    box:SetPoint("TOP", p, "TOP", 0, -48)
    T:Fill(box, T.C.inset, "BACKGROUND", -5, 1)
    box._border = T:Border(box, T.C.line2, 1, 1)
    box._glow = T:Glow(box, T.C.crimson, 3, 0.35)

    local numTxt = box:CreateFontString(nil, "OVERLAY")
    numTxt:SetFontObject(T.F.display)
    numTxt:SetPoint("TOP", box, "TOP", 0, -14)
    numTxt:SetText("1 - 1000")
    self.diceRollNumTxt = numTxt

    local whoTxt = box:CreateFontString(nil, "OVERLAY")
    whoTxt:SetFontObject(T.F.small)
    whoTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    whoTxt:SetPoint("BOTTOM", box, "BOTTOM", 0, 12)
    whoTxt:SetWidth(200)
    whoTxt:SetJustifyH("CENTER")
    whoTxt:SetWordWrap(false)
    self.diceRollWhoTxt = whoTxt
    self.diceRollBox = box

    -- Twin Ivory Dice at center +- 168
    self.visualDie1 = CreateVisualDie(p)
    self.visualDie1:SetPoint("CENTER", box, "CENTER", -168, 0)
    self:SetDieFace(self.visualDie1, 6)

    self.visualDie2 = CreateVisualDie(p)
    self.visualDie2:SetPoint("CENTER", box, "CENTER", 168, 0)
    self:SetDieFace(self.visualDie2, 6)

    -- Bottom Info Strip (pooled chips — zero pipe strings!)
    local stripLbl = p:CreateFontString(nil, "OVERLAY")
    stripLbl:SetFontObject(T.F.label)
    stripLbl:SetPoint("TOP", p, "TOP", 0, -156)
    stripLbl:SetText("LEADERS")
    self.diceStripLbl = stripLbl

    self.diceInfoChips = {}
    for i = 1, 5 do
        local ch = T:Chip(p, "", "neutral", { height = 22, rawCase = true, font = T.F.small })
        ch:Hide()
        self.diceInfoChips[i] = ch
    end

    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3E: Slot Machine Cabinet Stage
---------------------------------------------------------------------
function UI:BuildStageSlots(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageSlots = p

    local eb = p:CreateFontString(nil, "OVERLAY")
    eb:SetFontObject(T.F.label)
    eb:SetPoint("TOP", p, "TOP", 0, -2)
    eb:SetText("SLOT MACHINE")

    local lastChip = T:Chip(p, "READY TO SPIN", "neutral", { height = 20, rawCase = true })
    lastChip:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, 0)
    self.slotLastChip = lastChip

    -- Reel Cabinet Window (376 x 120)
    local win = CreateFrame("Frame", nil, p)
    win:SetSize(376, 120)
    win:SetPoint("TOP", p, "TOP", 0, -24)
    T:Fill(win, T.C.inset, "BACKGROUND", -5, 1)
    win._border = T:Border(win, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.45 }, 1, 1)
    win._glow = T:Glow(win, T.C.gold, 3, 0.35)
    if T.HAS.clips and win.SetClipsChildren then pcall(win.SetClipsChildren, win, true) end
    self.slotWindow = win

    -- Horizontal gold payline behind reel icons
    local payline = win:CreateTexture(nil, "BORDER", nil, 0)
    payline:SetTexture("Interface\\Buttons\\WHITE8X8")
    payline:SetPoint("LEFT", win, "LEFT", 4, 4)
    payline:SetPoint("RIGHT", win, "RIGHT", -4, 4)
    payline:SetHeight(1)
    payline:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.30)

    self.slotReelBoxes = {}
    local reelXs = { 8, 132, 256 }
    for i = 1, 3 do
        local rb = CreateFrame("Frame", nil, win)
        rb:SetSize(112, 104)
        rb:SetPoint("TOPLEFT", win, "TOPLEFT", reelXs[i], -8)

        -- Subtle curved-drum shading (top dark -> center lighter -> bottom dark)
        local topHalf = rb:CreateTexture(nil, "BACKGROUND", nil, -4)
        topHalf:SetPoint("TOPLEFT", rb, "TOPLEFT", 1, -1)
        topHalf:SetPoint("TOPRIGHT", rb, "TOPRIGHT", -1, -1)
        topHalf:SetHeight(51)
        T:Gradient(topHalf, "VERTICAL", T.C.bg2, T.C.inset)

        local botHalf = rb:CreateTexture(nil, "BACKGROUND", nil, -4)
        botHalf:SetPoint("BOTTOMLEFT", rb, "BOTTOMLEFT", 1, 1)
        botHalf:SetPoint("BOTTOMRIGHT", rb, "BOTTOMRIGHT", -1, 1)
        botHalf:SetHeight(51)
        T:Gradient(botHalf, "VERTICAL", T.C.inset, T.C.bg2)

        rb._border = T:Border(rb, { 1, 1, 1, 0.12 }, 1, 1)
        rb._glow = T:Glow(rb, T.C.emerald, 2, 0.35)

        local ic = rb:CreateTexture(nil, "ARTWORK", nil, 1)
        ic:SetSize(52, 52)
        ic:SetPoint("CENTER", rb, "CENTER", 0, 7)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        rb.icon = ic

        local lbl = rb:CreateFontString(nil, "OVERLAY")
        lbl:SetFontObject(T.F.label)
        lbl:SetPoint("BOTTOM", rb, "BOTTOM", 0, 7)
        rb.text = lbl

        self.slotReelBoxes[i] = rb
    end

    -- Visual Paytable Row (y = -164, h = 34, centered)
    self.slotPayCells = {}
    local totalPayW = 96 + 6 * 66 + 6 * 6 -- 96 + 396 + 36 = 528
    local px = math.floor((STAGE_W - totalPayW) / 2)

    local pairCell = CreateFrame("Frame", nil, p)
    pairCell:SetSize(96, 34)
    pairCell:SetPoint("TOPLEFT", p, "TOPLEFT", px, -164)
    T:Fill(pairCell, T.C.inset, "BACKGROUND", -5, 1)
    pairCell._border = T:Border(pairCell, T.C.line1, 1, 1)
    local pairTop = pairCell:CreateFontString(nil, "OVERLAY")
    pairTop:SetFontObject(T.F.label)
    pairTop:SetPoint("TOP", pairCell, "TOP", 0, -5)
    pairTop:SetText("ANY PAIR")
    local pairVal = pairCell:CreateFontString(nil, "OVERLAY")
    pairVal:SetFontObject(T.F.num)
    pairVal:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    pairVal:SetPoint("BOTTOM", pairCell, "BOTTOM", 0, 5)
    pairVal:SetText("1.5x")
    self.slotPayPair = pairCell
    px = px + 102

    for i = 1, 6 do
        local sym = FG.Games.SLOT_SYMBOLS[i]
        local cell = CreateFrame("Frame", nil, p)
        cell:SetSize(66, 34)
        cell:SetPoint("TOPLEFT", p, "TOPLEFT", px, -164)
        T:Fill(cell, T.C.inset, "BACKGROUND", -5, 1)
        cell._border = T:Border(cell, T.C.line1, 1, 1)

        local ic = cell:CreateTexture(nil, "ARTWORK")
        ic:SetSize(20, 20)
        ic:SetPoint("LEFT", cell, "LEFT", 7, 0)
        if sym then ic:SetTexture(sym.icon) end
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        local mt = cell:CreateFontString(nil, "OVERLAY")
        mt:SetFontObject(T.F.num)
        local isCrown = (i == 6)
        local mc = isCrown and T.C.goldText or T.C.text2
        mt:SetTextColor(mc[1], mc[2], mc[3], 1)
        mt:SetPoint("LEFT", ic, "RIGHT", 5, 0)
        mt:SetText(sym and (sym.mult3 .. "x") or "")
        self.slotPayCells[i] = cell
        px = px + 72
    end

    self:RenderSlotReels(1, 6, 3, false)
    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3F: Unified 3D Battle Arena Stage (Both Champions in One Arena!)
---------------------------------------------------------------------
function UI:BuildStageBattle(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageBattle = p

    -- Single Unified Battleground Canvas (640 x 196)
    local arena = CreateFrame("Frame", nil, p)
    arena:SetSize(STAGE_W, 196)
    arena:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    T:Fill(arena, { 0.03, 0.04, 0.06, 0.78 }, "BACKGROUND", -6, 1)

    local washL = arena:CreateTexture(nil, "BACKGROUND", nil, -5)
    washL:SetPoint("TOPLEFT", arena, "TOPLEFT", 1, -1)
    washL:SetPoint("BOTTOMRIGHT", arena, "BOTTOM", 0, 1)
    T:Gradient(washL, "HORIZONTAL", { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.22 }, { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.02 })

    local washR = arena:CreateTexture(nil, "BACKGROUND", nil, -5)
    washR:SetPoint("TOPLEFT", arena, "TOP", 0, -1)
    washR:SetPoint("BOTTOMRIGHT", arena, "BOTTOMRIGHT", -1, 1)
    T:Gradient(washR, "HORIZONTAL", { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.02 }, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.22 })

    -- Arena floor + horizon + subtle shadows beneath both champions
    local floorTex = arena:CreateTexture(nil, "BACKGROUND", nil, -4)
    floorTex:SetPoint("BOTTOMLEFT", arena, "BOTTOMLEFT", 1, 1)
    floorTex:SetPoint("BOTTOMRIGHT", arena, "BOTTOMRIGHT", -1, 1)
    floorTex:SetHeight(46)
    T:Gradient(floorTex, "VERTICAL", { 0.02, 0.02, 0.03, 0.72 }, { 0.10, 0.12, 0.18, 0.18 })

    local horizon = arena:CreateTexture(nil, "BACKGROUND", nil, -3)
    horizon:SetTexture("Interface\\Buttons\\WHITE8X8")
    horizon:SetPoint("BOTTOMLEFT", arena, "BOTTOMLEFT", 1, 47)
    horizon:SetPoint("BOTTOMRIGHT", arena, "BOTTOMRIGHT", -1, 47)
    horizon:SetHeight(1)
    horizon:SetVertexColor(1, 1, 1, 0.09)

    local clashGlow = arena:CreateTexture(nil, "BACKGROUND", nil, -3)
    clashGlow:SetSize(240, 22)
    clashGlow:SetPoint("BOTTOM", arena, "BOTTOM", 0, 14)
    clashGlow:SetTexture("Interface\\Buttons\\WHITE8X8")
    clashGlow:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.11)
    T:Circle(clashGlow)

    arena._border = T:Border(arena, T.C.line2, 1, 1)
    arena._glow = T:Glow(arena, T.C.gold, 3, 0.35)
    self.battleArena = arena

    -- Both 3D PlayerModels inside the SAME unified arena (large overlapping 376x194 viewports — zero edge cutoffs!)
    local baseMdlLvl = arena:GetFrameLevel() + 1
    local function CreateArenaFighterModel(sideIdx)
        local baseX = (sideIdx == 1) and -104 or 104
        local baseY = 0
        local mdl = CreateFrame("PlayerModel", nil, arena)
        mdl:SetSize(376, 194)
        mdl:SetPoint("CENTER", arena, "CENTER", baseX, baseY)
        mdl:SetFrameLevel(baseMdlLvl)
        mdl:EnableMouse(false)

        local fb = arena:CreateTexture(nil, "ARTWORK")
        fb:SetSize(60, 60)
        fb:SetPoint("CENTER", mdl, "CENTER", 0, 0)
        fb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        fb:Hide()
        return mdl, fb, baseX, baseY
    end

    local mdl1, fb1, bx1, by1 = CreateArenaFighterModel(1)
    local mdl2, fb2, bx2, by2 = CreateArenaFighterModel(2)

    -- Real 3D WoW Spell Model Frames (created BEFORE HUD overlay so they ALWAYS sit behind HUD & damage pops!)
    local function CreateSpellModelFrame(w, h, lvlOffset)
        local sm = CreateFrame("PlayerModel", nil, arena)
        sm:SetSize(w, h)
        sm:SetPoint("CENTER", arena, "CENTER", 0, 0)
        sm:SetFrameLevel(baseMdlLvl + lvlOffset)
        sm:EnableMouse(false)
        if sm.SetKeepModelOnHide then pcall(sm.SetKeepModelOnHide, sm, false) end
        sm:Hide()
        return sm
    end

    self.battleCastMdl   = CreateSpellModelFrame(320, 192, 3)
    self.battleProjMdl   = CreateSpellModelFrame(300, 170, 4)
    self.battleImpactMdl = CreateSpellModelFrame(360, 192, 5)

    -- Dedicated High-Level HUD + Combat FX Overlay created AFTER all 5 PlayerModels!
    local ov = CreateFrame("Frame", nil, arena)
    ov:SetAllPoints()
    ov:EnableMouse(false)
    ov:SetFrameLevel(baseMdlLvl + 13)
    self.battleOverlay = ov

    -- Dedicated Top-Most Damage Number Frame (ALWAYS above all 3D models, spells, & starbursts!)
    local dmgFrame = CreateFrame("Frame", nil, ov)
    dmgFrame:SetAllPoints()
    dmgFrame:EnableMouse(false)
    dmgFrame:SetFrameLevel(baseMdlLvl + 23)
    self.battleDmgFrame = dmgFrame

    -- Top-Center compact VS Pill + Round Counter
    local vsMed = CreateFrame("Frame", nil, ov)
    vsMed:SetSize(38, 22)
    vsMed:SetPoint("TOP", ov, "TOP", 0, -8)
    T:Fill(vsMed, { T.C.bg3[1], T.C.bg3[2], T.C.bg3[3], 0.94 }, "BACKGROUND", -4, 1)
    T:Border(vsMed, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.70 }, 1, 1)
    local vsT = vsMed:CreateFontString(nil, "OVERLAY")
    vsT:SetFontObject(T.F.h2)
    vsT:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    vsT:SetPoint("CENTER")
    vsT:SetText("VS")

    local exTxt = ov:CreateFontString(nil, "OVERLAY")
    exTxt:SetFontObject(T.F.label)
    exTxt:SetPoint("TOP", vsMed, "BOTTOM", 0, -4)
    exTxt:SetWidth(90)
    exTxt:SetJustifyH("CENTER")
    exTxt:SetText("DUEL")
    self.battleExTxt = exTxt

    -- Fighter HUD Panels (Left & Right top corners of unified overlay)
    local function CreateBattleFighterHUD(sideIdx, mdl, fb, baseX, baseY)
        local isLeft = (sideIdx == 1)
        local sideCol = isLeft and T.C.crimson or T.C.azure
        local box = {
            side = sideIdx, model = mdl, fallbackIcon = fb,
            baseX = baseX, baseY = baseY, _sideCol = sideCol, _lastHP = 100,
        }

        local hud = CreateFrame("Frame", nil, ov)
        hud:SetSize(252, 60)
        hud:SetPoint(isLeft and "TOPLEFT" or "TOPRIGHT", ov, isLeft and "TOPLEFT" or "TOPRIGHT", isLeft and 10 or -10, -8)
        box.infoCol = hud

        local icBox = CreateFrame("Frame", nil, hud)
        icBox:SetSize(28, 28)
        icBox:SetPoint(isLeft and "TOPLEFT" or "TOPRIGHT", hud, isLeft and "TOPLEFT" or "TOPRIGHT", 0, 0)
        T:Fill(icBox, T.C.inset, "BACKGROUND", -4, 1)
        icBox._border = T:Border(icBox, { sideCol[1], sideCol[2], sideCol[3], 0.75 }, 1, 1)
        local ic = icBox:CreateTexture(nil, "ARTWORK")
        ic:SetPoint("TOPLEFT", icBox, "TOPLEFT", 2, -2)
        ic:SetPoint("BOTTOMRIGHT", icBox, "BOTTOMRIGHT", -2, 2)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        box.icon = ic
        box.iconBox = icBox

        local nameTxt = hud:CreateFontString(nil, "OVERLAY")
        nameTxt:SetFontObject(T.F.h2o)
        if isLeft then
            nameTxt:SetPoint("TOPLEFT", hud, "TOPLEFT", 35, 0)
            nameTxt:SetJustifyH("LEFT")
        else
            nameTxt:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -35, 0)
            nameTxt:SetJustifyH("RIGHT")
        end
        nameTxt:SetWidth(148)
        nameTxt:SetWordWrap(false)
        box.nameTxt = nameTxt

        local hpTxt = hud:CreateFontString(nil, "OVERLAY")
        hpTxt:SetFontObject(T.F.num)
        hpTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        if isLeft then
            hpTxt:SetPoint("TOPRIGHT", hud, "TOPRIGHT", 0, -1)
            hpTxt:SetJustifyH("RIGHT")
        else
            hpTxt:SetPoint("TOPLEFT", hud, "TOPLEFT", 0, -1)
            hpTxt:SetJustifyH("LEFT")
        end
        box.hpTxt = hpTxt

        -- Flat Fighting-Game HP Bar + White Damage-Ghost Trail (217 x 10)
        local hpWrap = CreateFrame("Frame", nil, hud)
        hpWrap:SetSize(217, 10)
        if isLeft then
            hpWrap:SetPoint("TOPLEFT", hud, "TOPLEFT", 35, -18)
        else
            hpWrap:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -35, -18)
        end
        T:Fill(hpWrap, T.C.inset, "BACKGROUND", -4, 0)
        hpWrap._border = T:Border(hpWrap, T.C.line1, 1, 0)

        local hpGhost = CreateFrame("StatusBar", nil, hpWrap)
        hpGhost:SetPoint("TOPLEFT", hpWrap, "TOPLEFT", 1, -1)
        hpGhost:SetPoint("BOTTOMRIGHT", hpWrap, "BOTTOMRIGHT", -1, 1)
        hpGhost:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        hpGhost:SetStatusBarColor(1, 0.94, 0.78, 0.72)
        hpGhost:SetMinMaxValues(0, 100)
        hpGhost:SetValue(100)
        if not isLeft and hpGhost.SetReverseFill then pcall(hpGhost.SetReverseFill, hpGhost, true) end
        box.hpGhost = hpGhost

        local hpBar = CreateFrame("StatusBar", nil, hpWrap)
        hpBar:SetPoint("TOPLEFT", hpWrap, "TOPLEFT", 1, -1)
        hpBar:SetPoint("BOTTOMRIGHT", hpWrap, "BOTTOMRIGHT", -1, 1)
        hpBar:SetFrameLevel(hpGhost:GetFrameLevel() + 1)
        hpBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        hpBar:SetStatusBarColor(sideCol[1], sideCol[2], sideCol[3], 1)
        hpBar:SetMinMaxValues(0, 100)
        hpBar:SetValue(100)
        if not isLeft and hpBar.SetReverseFill then pcall(hpBar.SetReverseFill, hpBar, true) end
        T:Shine(hpBar, { 1, 1, 1, 0.25 })
        box.hpBar = hpBar

        -- Chips row beneath HP bar
        local backChip = T:Chip(hud, "0 BACKERS", "neutral", { height = 17 })
        if isLeft then
            backChip:SetPoint("TOPLEFT", hpWrap, "BOTTOMLEFT", 0, -5)
        else
            backChip:SetPoint("TOPRIGHT", hpWrap, "BOTTOMRIGHT", 0, -5)
        end
        box.backChip = backChip

        local sideChip = T:Chip(hud, "YOUR SIDE", "gold", { height = 17 })
        if isLeft then
            sideChip:SetPoint("LEFT", backChip, "RIGHT", 5, 0)
        else
            sideChip:SetPoint("RIGHT", backChip, "LEFT", -5, 0)
        end
        sideChip:Hide()
        box.sideChip = sideChip

        local resChip = T:Chip(ov, "WINNER", "solidGold", { height = 20 })
        resChip:SetPoint(isLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", ov, isLeft and "BOTTOMLEFT" or "BOTTOMRIGHT", isLeft and 12 or -12, 10)
        resChip:Hide()
        box.resChip = resChip

        -- Floating Ability Cast Pill (appears near attacker when casting/striking)
        local castPill = CreateFrame("Frame", nil, ov)
        castPill:SetSize(156, 24)
        castPill:SetPoint("CENTER", ov, "CENTER", isLeft and -182 or 182, -4)
        T:Fill(castPill, { 0.04, 0.05, 0.08, 0.92 }, "BACKGROUND", -4, 1)
        castPill._border = T:Border(castPill, T.C.gold, 1, 1)
        local cIc = castPill:CreateTexture(nil, "ARTWORK")
        cIc:SetSize(16, 16)
        cIc:SetPoint("LEFT", castPill, "LEFT", 5, 0)
        cIc:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        castPill.icon = cIc
        local cTxt = castPill:CreateFontString(nil, "OVERLAY")
        cTxt:SetFontObject(T.F.small)
        cTxt:SetPoint("LEFT", cIc, "RIGHT", 5, 0)
        cTxt:SetJustifyH("LEFT")
        cTxt:SetWordWrap(false)
        castPill.text = cTxt
        castPill:Hide()
        box.castPill = castPill

        -- Floating Damage Pop on dedicated top-most frame (ALWAYS in front of 3D models!)
        local dmgTxt = dmgFrame:CreateFontString(nil, "OVERLAY")
        dmgTxt:SetFontObject(T.F.hero)
        dmgTxt:SetShadowColor(0, 0, 0, 1)
        dmgTxt:SetShadowOffset(2, -2)
        dmgTxt:SetPoint("CENTER", dmgFrame, "CENTER", baseX, 24)
        box.dmgTxt = dmgTxt

        return box
    end

    self.battleBox1 = CreateBattleFighterHUD(1, mdl1, fb1, bx1, by1)
    self.battleBox2 = CreateBattleFighterHUD(2, mdl2, fb2, bx2, by2)

    -- Additive Pure-Energy Spell Bolt Glow & Wake (paired with 3D battleProjMdl — ZERO square icons!)
    local proj = CreateFrame("Frame", nil, ov)
    proj:SetSize(56, 56)
    proj:SetPoint("CENTER", ov, "CENTER", 0, -6)
    proj:SetFrameLevel(ov:GetFrameLevel() + 4)

    local pStar = proj:CreateTexture(nil, "ARTWORK", nil, 1)
    pStar:SetSize(56, 56)
    pStar:SetPoint("CENTER")
    pStar:SetTexture("Interface\\Cooldown\\star4")
    pStar:SetBlendMode("ADD")
    proj.star = pStar

    local pGlow = proj:CreateTexture(nil, "BACKGROUND", nil, -1)
    pGlow:SetSize(38, 38)
    pGlow:SetPoint("CENTER")
    pGlow:SetTexture("Interface\\Buttons\\WHITE8X8")
    pGlow:SetBlendMode("ADD")
    T:Circle(pGlow)
    proj.glow = pGlow

    local pCore = proj:CreateTexture(nil, "OVERLAY", nil, 1)
    pCore:SetSize(16, 16)
    pCore:SetPoint("CENTER")
    pCore:SetTexture("Interface\\Buttons\\WHITE8X8")
    pCore:SetBlendMode("ADD")
    pCore:SetVertexColor(1, 1, 1, 0.90)
    T:Circle(pCore)
    proj.core = pCore

    local pTrail1 = proj:CreateTexture(nil, "BACKGROUND", nil, -2)
    pTrail1:SetSize(22, 22)
    pTrail1:SetTexture("Interface\\Cooldown\\star4")
    pTrail1:SetBlendMode("ADD")
    proj.trail1 = pTrail1

    local pTrail2 = proj:CreateTexture(nil, "BACKGROUND", nil, -2)
    pTrail2:SetSize(14, 14)
    pTrail2:SetTexture("Interface\\Cooldown\\star4")
    pTrail2:SetBlendMode("ADD")
    proj.trail2 = pTrail2

    local pTrail3 = proj:CreateTexture(nil, "BACKGROUND", nil, -2)
    pTrail3:SetSize(9, 9)
    pTrail3:SetTexture("Interface\\Buttons\\WHITE8X8")
    pTrail3:SetBlendMode("ADD")
    T:Circle(pTrail3)
    proj.trail3 = pTrail3

    proj:Hide()
    self.battleProj = proj

    -- Additive Starburst Impact Flash on Defender (paired with 3D battleImpactMdl — ZERO square icons!)
    local imp = CreateFrame("Frame", nil, ov)
    imp:SetSize(96, 96)
    imp:SetPoint("CENTER", ov, "CENTER", 0, -6)
    imp:SetFrameLevel(ov:GetFrameLevel() + 3)

    local iOuter = imp:CreateTexture(nil, "BACKGROUND", nil, -1)
    iOuter:SetAllPoints()
    iOuter:SetTexture("Interface\\Cooldown\\star4")
    iOuter:SetBlendMode("ADD")
    imp.outer = iOuter

    local iRing = imp:CreateTexture(nil, "ARTWORK", nil, 0)
    iRing:SetSize(56, 56)
    iRing:SetPoint("CENTER")
    iRing:SetTexture("Interface\\Buttons\\WHITE8X8")
    iRing:SetBlendMode("ADD")
    T:Circle(iRing)
    imp.ring = iRing

    local iInner = imp:CreateTexture(nil, "OVERLAY", nil, 1)
    iInner:SetSize(38, 38)
    iInner:SetPoint("CENTER")
    iInner:SetTexture("Interface\\Cooldown\\star4")
    iInner:SetBlendMode("ADD")
    imp.inner = iInner

    imp:Hide()
    self.battleImpact = imp

    -- Combat Log Bar at bottom (640 x 34)
    local logBar = CreateFrame("Frame", nil, p)
    logBar:SetSize(STAGE_W, 34)
    logBar:SetPoint("BOTTOM", p, "BOTTOM", 0, 0)
    T:Fill(logBar, { 0, 0, 0, 0.36 }, "BACKGROUND", -5, 1)
    T:Border(logBar, T.C.line1, 1, 1)

    local logTxt = logBar:CreateFontString(nil, "OVERLAY")
    logTxt:SetFontObject(T.F.body)
    logTxt:SetPoint("LEFT", logBar, "LEFT", 12, 0)
    logTxt:SetPoint("RIGHT", logBar, "RIGHT", -12, 0)
    logTxt:SetJustifyH("CENTER")
    logTxt:SetWordWrap(false)
    self.battleLogTxt = logTxt

    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3G: 3D Mount Derby Race Track Stage
---------------------------------------------------------------------
function UI:BuildStageRace(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageRace = p

    -- Unified 3D Racetrack Canvas (640 x 198)
    local track = CreateFrame("Frame", nil, p)
    track:SetSize(STAGE_W, 198)
    track:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    T:Fill(track, { 0.03, 0.07, 0.05, 0.88 }, "BACKGROUND", -6, 1)

    local turfGrad = track:CreateTexture(nil, "BACKGROUND", nil, -5)
    turfGrad:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
    turfGrad:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", -1, 1)
    T:Gradient(turfGrad, "HORIZONTAL", { 0.05, 0.14, 0.08, 0.36 }, { 0.12, 0.09, 0.04, 0.28 })

    -- Dedicated Left Starting-Stall Column (x = 1..142) so lane nameplates NEVER block the 3D mounts!
    local stallBg = track:CreateTexture(nil, "BACKGROUND", nil, -4)
    stallBg:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
    stallBg:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
    stallBg:SetWidth(141)
    stallBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    stallBg:SetVertexColor(0.03, 0.04, 0.06, 0.88)

    -- Start Gate Line (x = 142) & Mid-Track 50% Marker (x = 359)
    local startLine = track:CreateTexture(nil, "BACKGROUND", nil, -3)
    startLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    startLine:SetPoint("TOPLEFT", track, "TOPLEFT", 142, -2)
    startLine:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 142, 2)
    startLine:SetWidth(2)
    startLine:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.45)

    local midLine = track:CreateTexture(nil, "BACKGROUND", nil, -3)
    midLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    midLine:SetPoint("TOPLEFT", track, "TOPLEFT", 359, -2)
    midLine:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 359, 2)
    midLine:SetWidth(1)
    midLine:SetVertexColor(1, 1, 1, 0.08)

    -- Checkered Finish Line (x = 574..586, crisp alternating white & obsidian squares!)
    for r = 0, 23 do
        for c = 0, 1 do
            local sq = track:CreateTexture(nil, "BACKGROUND", nil, -2)
            sq:SetSize(6, 8)
            sq:SetPoint("TOPLEFT", track, "TOPLEFT", 574 + c * 6, -3 - r * 8)
            sq:SetTexture("Interface\\Buttons\\WHITE8X8")
            local isWhite = ((r + c) % 2 == 0)
            if isWhite then
                sq:SetVertexColor(0.95, 0.96, 0.98, 0.78)
            else
                sq:SetVertexColor(0.05, 0.06, 0.08, 0.85)
            end
        end
    end

    track._border = T:Border(track, T.C.line2, 1, 1)
    track._glow = T:Glow(track, T.C.gold, 3, 0.32)
    self.raceTrack = track

    local MAX_LANES = 6
    local baseMdlLvl = track:GetFrameLevel() + 2
    self.raceLanes = {}

    -- Create ALL 6 3D PlayerModel mounts FIRST (BEFORE raceOverlay so labels/badges always draw on top!)
    for i = 1, MAX_LANES do
        local lane = { idx = i }

        local band = track:CreateTexture(nil, "BACKGROUND", nil, -4)
        band:SetTexture("Interface\\Buttons\\WHITE8X8")
        band:SetVertexColor(1, 1, 1, (i % 2 == 0) and 0.035 or 0.01)
        band:Hide()
        lane.band = band

        local div = track:CreateTexture(nil, "BACKGROUND", nil, -3)
        div:SetTexture("Interface\\Buttons\\WHITE8X8")
        div:SetHeight(1)
        div:SetVertexColor(1, 1, 1, 0.07)
        div:Hide()
        lane.div = div

        local rail = track:CreateTexture(nil, "ARTWORK", nil, 0)
        rail:SetTexture("Interface\\Buttons\\WHITE8X8")
        rail:SetHeight(2)
        rail:SetWidth(1)
        rail:Hide()
        lane.rail = rail

        local dust = track:CreateTexture(nil, "ARTWORK", nil, 1)
        dust:SetSize(44, 14)
        dust:SetTexture("Interface\\Buttons\\WHITE8X8")
        dust:SetBlendMode("ADD")
        T:Gradient(dust, "HORIZONTAL", { 1, 0.82, 0.25, 0 }, { 1, 0.85, 0.30, 0.55 })
        dust:Hide()
        lane.dust = dust

        -- Large overlapping 3D viewport (126 x 96) so big mounts never clip into a square!
        local mdl = CreateFrame("PlayerModel", nil, track)
        mdl:SetSize(126, 96)
        mdl:SetFrameLevel(baseMdlLvl + i)
        mdl:EnableMouse(false)
        mdl:Hide()
        lane.model = mdl

        local fb = track:CreateTexture(nil, "ARTWORK")
        fb:SetSize(24, 24)
        fb:SetPoint("CENTER", mdl, "CENTER", 0, 0)
        fb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        fb:Hide()
        lane.fallbackIcon = fb

        self.raceLanes[i] = lane
    end

    -- Dedicated Top-Most Overlay created AFTER all 6 PlayerModels!
    local ov = CreateFrame("Frame", nil, track)
    ov:SetAllPoints()
    ov:EnableMouse(false)
    ov:SetFrameLevel(baseMdlLvl + 20)
    self.raceOverlay = ov

    local finLbl = T:Chip(ov, "FINISH", "gold", { height = 16 })
    finLbl:SetPoint("TOPRIGHT", ov, "TOPRIGHT", -8, -4)
    self.raceFinishChip = finLbl

    for i = 1, MAX_LANES do
        local lane = self.raceLanes[i]

        local plate = CreateFrame("Frame", nil, ov)
        plate:SetSize(132, 20)
        T:Fill(plate, { 0.05, 0.06, 0.09, 0.90 }, "BACKGROUND", -4, 0)
        plate._border = T:Border(plate, { 1, 1, 1, 0.14 }, 1, 0)
        local pTxt = plate:CreateFontString(nil, "OVERLAY")
        pTxt:SetFontObject(T.F.small)
        pTxt:SetPoint("LEFT", plate, "LEFT", 5, 0)
        pTxt:SetPoint("RIGHT", plate, "RIGHT", -5, 0)
        pTxt:SetJustifyH("LEFT")
        pTxt:SetWordWrap(false)
        plate.text = pTxt
        plate:Hide()
        lane.plate = plate

        local pop = ov:CreateFontString(nil, "OVERLAY")
        pop:SetFontObject(T.F.h2o)
        pop:SetShadowColor(0, 0, 0, 1)
        pop:SetShadowOffset(2, -2)
        pop:Hide()
        lane.popTxt = pop
    end

    -- Dedicated Winner Row Glow Frame + Twinkling Gold Sparkles (strictly ABOVE models on raceOverlay!)
    local winFrame = CreateFrame("Frame", nil, ov)
    winFrame:SetSize(STAGE_W - 4, 48)
    winFrame:EnableMouse(false)
    local winGlow = winFrame:CreateTexture(nil, "BACKGROUND", nil, -2)
    winGlow:SetAllPoints()
    winGlow:SetTexture("Interface\\Buttons\\WHITE8X8")
    winGlow:SetBlendMode("ADD")
    winGlow:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.22)
    winFrame.glow = winGlow
    winFrame._border = T:Border(winFrame, T.C.gold, 2, 0)

    local winBadge = T:Chip(winFrame, "WINNER", "solidGold", { height = 18 })
    winBadge:SetPoint("RIGHT", winFrame, "RIGHT", -68, 0)
    winFrame.badge = winBadge
    winFrame:Hide()
    self.raceWinFrame = winFrame

    self.raceSparkles = {}
    for s = 1, 12 do
        local sp = ov:CreateTexture(nil, "OVERLAY", nil, 3)
        sp:SetTexture("Interface\\Cooldown\\star4")
        sp:SetBlendMode("ADD")
        sp:SetSize(18, 18)
        sp:Hide()
        self.raceSparkles[s] = {
            tex = sp,
            xFrac = ((s - 0.5) / 12),
            yOff = (((s * 37) % 100) / 100) - 0.5,
            phase = s * 0.85,
            speed = 3.2 + (s % 4) * 0.9,
            baseSz = 14 + (s % 3) * 6,
            isWhite = (s % 3 == 0),
        }
    end

    -- Bottom Live Race Announcer Bar (640 x 32)
    local annBar = CreateFrame("Frame", nil, p)
    annBar:SetSize(STAGE_W, 32)
    annBar:SetPoint("BOTTOM", p, "BOTTOM", 0, 0)
    T:Fill(annBar, { 0, 0, 0, 0.38 }, "BACKGROUND", -5, 1)
    T:Border(annBar, T.C.line1, 1, 1)

    local annTxt = annBar:CreateFontString(nil, "OVERLAY")
    annTxt:SetFontObject(T.F.body)
    annTxt:SetPoint("LEFT", annBar, "LEFT", 12, 0)
    annTxt:SetPoint("RIGHT", annBar, "RIGHT", -12, 0)
    annTxt:SetJustifyH("CENTER")
    annTxt:SetWordWrap(false)
    self.raceAnnouncerTxt = annTxt

    p:Hide()
end

---------------------------------------------------------------------
-- Celebration Overlay (Sleek Obsidian Banner + Particle Physics)
---------------------------------------------------------------------
function UI:BuildCelebrationOverlay(stageCard)
    local T = FG.Theme
    local epic = CreateFrame("Frame", nil, stageCard)
    epic:SetAllPoints(stageCard)
    epic:SetFrameLevel(stageCard:GetFrameLevel() + 30)
    epic:EnableMouse(false)

    local banner = CreateFrame("Frame", nil, epic)
    banner:SetSize(420, 92)
    banner:SetPoint("CENTER", epic, "CENTER", 0, 6)
    T:Shadow(banner, 5)
    banner._fill = T:Fill(banner, { T.C.bg3[1], T.C.bg3[2], T.C.bg3[3], 0.97 }, "BACKGROUND", -5, 1)
    banner._border = T:Border(banner, T.C.gold, 1, 1)
    banner._glow = T:Glow(banner, T.C.gold, 4, 0.35)

    local topBar = banner:CreateTexture(nil, "ARTWORK")
    topBar:SetTexture("Interface\\Buttons\\WHITE8X8")
    topBar:SetPoint("TOPLEFT", banner, "TOPLEFT", 1, -1)
    topBar:SetPoint("TOPRIGHT", banner, "TOPRIGHT", -1, -1)
    topBar:SetHeight(3)
    banner._topBar = topBar

    local title = banner:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(T.F.hero)
    title:SetPoint("TOP", banner, "TOP", 0, -18)
    title:SetWidth(396)
    title:SetJustifyH("CENTER")
    title:SetWordWrap(false)
    banner.title = title

    local sub = banner:CreateFontString(nil, "OVERLAY")
    sub:SetFontObject(T.F.body)
    sub:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
    sub:SetPoint("TOP", title, "BOTTOM", 0, -10)
    sub:SetWidth(396)
    sub:SetJustifyH("CENTER")
    sub:SetWordWrap(false)
    banner.sub = sub
    epic.banner = banner

    local icons = { FG.ICONS.COIN, FG.ICONS.CROWN, FG.ICONS.COIN, FG.ICONS.DICE, FG.ICONS.SWORDS }
    epic.particles = {}
    for i = 1, 18 do
        local tex = epic:CreateTexture(nil, "OVERLAY")
        local sz = (i % 3 == 0) and 22 or 16
        tex:SetSize(sz, sz)
        tex:SetTexture(icons[((i - 1) % #icons) + 1])
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        tex:Hide()
        epic.particles[i] = { tex = tex, x = 0, y = 0, vx = 0, vy = 0, rot = 0, vrot = 0 }
    end

    epic:Hide()
    self.epicOverlay = epic
end

---------------------------------------------------------------------
-- Zone 4: Dedicated Action Bar (672 x 48 at y = -380, OUTSIDE stage!)
---------------------------------------------------------------------
function UI:BuildActionBar(parent)
    local T = FG.Theme
    local bar = T:Card(parent, {})
    bar:SetSize(672, 48)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -380)
    T:Gradient(bar._fill, "VERTICAL", T.C.bg1, T.C.bg2)

    local dot = T:StatusDot(bar, "neutral", 8)
    dot:SetPoint("LEFT", bar, "LEFT", 12, 0)
    bar.dot = dot

    local title = bar:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(T.F.h2)
    title:SetPoint("TOPLEFT", bar, "TOPLEFT", 28, -8)
    title:SetWidth(270)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    bar.title = title

    local sub = bar:CreateFontString(nil, "OVERLAY")
    sub:SetFontObject(T.F.small)
    sub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    sub:SetPoint("TOPLEFT", bar, "TOPLEFT", 28, -26)
    sub:SetWidth(270)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)
    bar.sub = sub

    -- 3 pooled right-aligned contextual action buttons + Host Skip AFK button
    bar.btn1 = T:Button(bar, "primary", "L", "", { height = 32 })
    bar.btn2 = T:Button(bar, "secondary", "L", "", { height = 32 })
    bar.btn3 = T:Button(bar, "gold", "M", "", { height = 32 })

    bar.skipDiv = T:Line(bar, false, 20, T.C.line2)
    bar.skipDiv:Hide()
    bar.skipBtn = T:Button(bar, "ghost", "S", "Skip AFK", { width = 72, height = 24 })
    bar.skipBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:HostForceTurn()
    end)
    bar.skipBtn:SetTooltip("Skip AFK Player", "Host override to advance the current turn if a player is unresponsive.")
    bar.skipBtn:Hide()

    -- Custom Poker Bet / Raise Popover (DIALOG strata, anchors cleanly above Action Bar)
    local rPop = CreateFrame("Frame", "GambleMatePokerRaisePopover", UIParent)
    rPop:SetSize(284, 152)
    rPop:SetFrameStrata("DIALOG")
    rPop:SetClampedToScreen(true)
    rPop:EnableMouse(true)
    T:Shadow(rPop, 5)
    local rBg = T:Fill(rPop, T.C.bg3, "BACKGROUND", -5, 1)
    T:Gradient(rBg, "VERTICAL", T.C.bg3, T.C.bg3Top)
    T:Border(rPop, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.50 }, 1, 1)
    T:Shine(rPop)
    if UISpecialFrames then table.insert(UISpecialFrames, "GambleMatePokerRaisePopover") end

    local rEb = rPop:CreateFontString(nil, "OVERLAY")
    rEb:SetFontObject(T.F.label)
    rEb:SetPoint("TOPLEFT", rPop, "TOPLEFT", 12, -11)
    rEb:SetText("CUSTOM RAISE")
    rPop.eyebrow = rEb

    local rMax = rPop:CreateFontString(nil, "OVERLAY")
    rMax:SetFontObject(T.F.small)
    rMax:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    rMax:SetPoint("TOPRIGHT", rPop, "TOPRIGHT", -12, -10)
    rPop.maxTxt = rMax

    local rPreview = rPop:CreateFontString(nil, "OVERLAY")
    rPreview:SetFontObject(T.F.small)
    rPreview:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    rPreview:SetPoint("TOPLEFT", rPop, "TOPLEFT", 12, -64)
    rPreview:SetWidth(260)
    rPreview:SetJustifyH("LEFT")
    rPreview:SetWordWrap(false)
    rPop.previewTxt = rPreview

    local function UpdateRaisePreview(rawTxt)
        local ctx = rPop._ctx
        if not ctx then return end
        local add = FG:ParseGoldInput(rawTxt)
        if add <= 0 then
            rPreview:SetText("Enter amount (e.g. 2g, 5, 50s)")
            return
        end
        local totalStreet = ctx.currentBet + add
        local cost = ctx.toCall + add
        rPreview:SetText(string.format("Street bet: %s · Costs %s from stack",
            FG:FormatMoneyPlain(totalStreet), FG:FormatMoneyPlain(cost)))
    end

    local function SubmitCustomRaise(addCopper)
        local ctx = rPop._ctx
        if not ctx then rPop:Hide(); return end
        addCopper = math.floor(tonumber(addCopper) or 0)
        if addCopper <= 0 then
            rPop.input:SetError("Enter a valid amount")
            FG:PlaySound("LOSE")
            return
        end
        if addCopper < ctx.minAdd and addCopper < ctx.maxAdd then
            rPop.input:SetError("Min " .. FG:FormatMoneyPlain(ctx.minAdd))
            FG:PlaySound("LOSE")
            return
        end
        if addCopper > ctx.maxAdd then
            rPop.input:SetError("Max " .. FG:FormatMoneyPlain(ctx.maxAdd))
            FG:PlaySound("LOSE")
            return
        end
        rPop.input:SetError(nil)
        rPop:Hide()
        FG:PlaySound("COIN")
        FG.Games:SendAction((ctx.toCall > 0 and "RAISE:" or "BET:") .. tostring(addCopper))
    end

    local rInp = T:Input(rPop, 174, 28, {
        prefixIcon  = FG.ICONS.COIN,
        placeholder = "e.g. 5g",
        onChange    = function(txt) UpdateRaisePreview(txt) end,
        onCommit    = function(txt) SubmitCustomRaise(FG:ParseGoldInput(txt)) end,
    })
    rInp:SetPoint("TOPLEFT", rPop, "TOPLEFT", 12, -28)
    rPop.input = rInp

    local rGo = T:Button(rPop, "gold", "S", "Raise", { width = 78, height = 28 })
    rGo:SetPoint("LEFT", rInp, "RIGHT", 8, 0)
    rGo:SetScript("OnClick", function()
        rInp:ClearFocus()
        SubmitCustomRaise(FG:ParseGoldInput(rInp:GetText()))
    end)
    rPop.goBtn = rGo

    -- Quick sizing presets: Min | 1/2 Pot | Pot | All-In
    local qDefs = {
        { id = "MIN",   label = "Min",     w = 58 },
        { id = "HPOT",  label = "1/2 Pot", w = 64 },
        { id = "POT",   label = "Pot",     w = 58 },
        { id = "ALLIN", label = "All-In",  w = 64 },
    }
    rPop.quickBtns = {}
    local qx = 12
    for i, qd in ipairs(qDefs) do
        local qb = T:Button(rPop, "secondary", "S", qd.label, { width = qd.w, height = 24 })
        qb:SetPoint("TOPLEFT", rPop, "TOPLEFT", qx, -86)
        qb._qid = qd.id
        qb:SetScript("OnClick", function()
            local ctx = rPop._ctx
            if not ctx then return end
            local amt = ctx.minAdd
            if qd.id == "HPOT" then
                amt = math.max(ctx.minAdd, math.floor(ctx.pot / 2))
            elseif qd.id == "POT" then
                amt = math.max(ctx.minAdd, ctx.pot)
            elseif qd.id == "ALLIN" then
                amt = ctx.maxAdd
            end
            amt = math.min(ctx.maxAdd, math.max(1, amt))
            SubmitCustomRaise(amt)
        end)
        rPop.quickBtns[i] = qb
        qx = qx + qd.w + 5
    end

    local rHint = rPop:CreateFontString(nil, "OVERLAY")
    rHint:SetFontObject(T.F.small)
    rHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    rHint:SetPoint("BOTTOMLEFT", rPop, "BOTTOMLEFT", 12, 10)
    rHint:SetText("Amount added above current street bet · Esc closes")

    function rPop:OpenFor(anchor, ctx)
        self._ctx = ctx
        self.eyebrow:SetText(ctx.toCall > 0 and "CUSTOM RAISE (+ABOVE CALL)" or "CUSTOM BET")
        self.goBtn:SetLabel(ctx.toCall > 0 and "Raise" or "Bet")
        self.maxTxt:SetText("Max " .. FG:FormatMoneyPlain(ctx.maxAdd))
        local defAmt = math.min(ctx.minAdd, ctx.maxAdd)
        self.input:SetText(FG:FormatMoneyPlain(defAmt))
        self.input:SetError(nil)
        UpdateRaisePreview(self.input:GetText())
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 8)
        self:Show()
    end

    rPop:Hide()
    self.pokerRaisePopover = rPop

    bar:Hide()
    self.actionBar = bar
end

function UI:LayoutActionButtons(btns, showSkip)
    local bar = self.actionBar
    local all = { bar.btn1, bar.btn2, bar.btn3 }
    for i = 1, 3 do all[i]:Hide() end
    bar.skipDiv:Hide()
    bar.skipBtn:Hide()

    local rightX = -10
    local count = #(btns or {})
    -- Lay out right-to-left (last spec in list is rightmost CTA!)
    for idx = count, 1, -1 do
        local spec = btns[idx]
        local b = all[idx]
        if b and spec then
            b._fixedWidth = spec.width
            b:SetVariant(spec.variant or "secondary")
            b:SetIcon(spec.icon)
            b:SetLabel(spec.label or "")
            b:SetActive(spec.active and true or false)
            b:SetEnabledState(spec.enabled ~= false)
            b:SetTooltip(spec.ttTitle, spec.ttBody)
            b:SetScript("OnClick", spec.onClick)
            b:ClearAllPoints()
            b:SetPoint("RIGHT", bar, "RIGHT", rightX, 0)
            b:Show()
            rightX = rightX - b:GetWidth() - 8
        end
    end

    if showSkip then
        if count > 0 then
            bar.skipDiv:ClearAllPoints()
            bar.skipDiv:SetPoint("RIGHT", bar, "RIGHT", rightX + 2, 0)
            bar.skipDiv:Show()
            rightX = rightX - 10
        end
        bar.skipBtn:ClearAllPoints()
        bar.skipBtn:SetPoint("RIGHT", bar, "RIGHT", rightX, 0)
        bar.skipBtn:Show()
        rightX = rightX - bar.skipBtn:GetWidth() - 10
    end

    local statusW = math.max(140, 672 + rightX - 34)
    bar.title:SetWidth(statusW)
    bar.sub:SetWidth(statusW)
end

function UI:RefreshActionBar(st)
    local T = FG.Theme
    local G = FG.Games
    local bar = self.actionBar
    local isHost = G:IsHost()
    local me = G:GetMyPlayerEntry()
    local betNeed = st.betCopper or 0
    local entryNeed = G:GetRoundEntryCopper()
    local myBank = (me and me.bankCopper) or 0
    local isMyTurn = G:IsMyTurn()
    local curTurn = G:GetCurrentTurnPlayer()
    local btns = {}
    local showSkip = false

    if self.pokerRaisePopover and self.pokerRaisePopover:IsShown() then
        if st.phase ~= FG.PHASE.PLAYING or st.game ~= FG.GAMES.POKER or not isMyTurn then
            self.pokerRaisePopover:Hide()
        end
    end

    local function SetStatus(dotTone, pulse, titleTxt, subTxt, titleCol, useHero)
        bar.dot:SetTone(dotTone or "neutral")
        bar.dot:SetPulse(pulse and true or false)
        bar.title:SetFontObject(useHero and T.F.hero or T.F.h2)
        local tc = titleCol or T.C.text
        bar.title:SetTextColor(tc[1], tc[2], tc[3], 1)
        bar.title:SetText(titleTxt or "")
        bar.sub:SetText(subTxt or "")
    end

    -- 1. LOBBY PHASE
    if st.phase == FG.PHASE.LOBBY then
        if isHost then
            local canStart, startReason = G:CanStartRound()
            local funded = 0
            local shortNames = {}
            local total = #(st.players or {})
            for i = 1, total do
                local pl = st.players[i]
                if pl.name == st.host or (pl.bankCopper or 0) >= entryNeed then
                    funded = funded + 1
                else
                    table.insert(shortNames, FG:ShortName(pl.name))
                end
            end
            local nextDep, nextNeed = G:GetNextPlayerNeedingDeposit()

            if canStart then
                local shortNote = (#shortNames > 0)
                    and (" · " .. #shortNames .. " short (" .. table.concat(shortNames, ", ") .. " will spectate)")
                    or (" · Pot " .. FG:FormatMoneyPlain(st.potCopper or (entryNeed * funded)))
                SetStatus(#shortNames > 0 and "amber" or "emerald", false, "Ready to deal",
                    funded .. " funded" .. shortNote, T.C.text)
            else
                SetStatus("amber", false, "Waiting for buy-ins",
                    string.format("%d of %d funded · %s", funded, total, startReason or ""), T.C.text)
            end

            table.insert(btns, {
                label = "Invite group", variant = "secondary", width = 104,
                ttTitle = "Seat Group", ttBody = "Seat all group members into the lobby.",
                onClick = function()
                    FG:PlaySound("CLICK")
                    local members = FG:GetGroupMembers()
                    for _, m in ipairs(members) do
                        if not (st.game == FG.GAMES.BLACKJACK and m.fullName == st.host) then
                            G:HostAddGroupMember(m.fullName)
                        end
                    end
                end,
            })

            if nextDep then
                local needAmt = nextNeed or nextDep.need or betNeed
                table.insert(btns, {
                    label = "Collect: " .. FG:ShortName(nextDep.name), variant = "gold",
                    ttTitle = "Collect Buy-In",
                    ttBody = "Open trade to deposit " .. FG:FormatMoneyPlain(needAmt) .. " from " .. FG:ShortName(nextDep.name) .. " into Table Bank.",
                    onClick = function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(nextDep.name, "DEPOSIT", needAmt)
                    end,
                })
            else
                table.insert(btns, {
                    label = "All funded", variant = "secondary", enabled = false,
                    ttTitle = "All Funded", ttBody = "Every seated player has enough chips in the Table Bank.",
                })
            end

            local startLbl = canStart and ("Start round · " .. funded) or "Start round"
            if not canStart and startReason then
                if startReason:find("both", 1, true) or startReason:find("each champion", 1, true) then
                    startLbl = "Need both sides"
                elseif startReason:find("free gold", 1, true) then
                    startLbl = "Low bankroll"
                elseif #startReason <= 18 then
                    startLbl = startReason
                else
                    startLbl = "Need funded"
                end
            end
            table.insert(btns, {
                label = startLbl, variant = "primary", enabled = canStart,
                ttTitle = canStart and "Start Round" or "Cannot Start Yet",
                ttBody = canStart and "Deal the round immediately." or (startReason or "Waiting for players."),
                onClick = function()
                    FG:PlaySound("START")
                    G:StartGame()
                end,
            })
        else
            local betChg = G._betChangedNotice
            if not me then
                SetStatus("azure", false, "Table open",
                    "Buy-in " .. FG:FormatMoneyPlain(betNeed) .. " · Host " .. FG:ShortName(st.host), T.C.text)
                table.insert(btns, {
                    label = "Join table", variant = "primary", width = 124,
                    onClick = function() FG:PlaySound("CLICK"); G:RequestJoin() end,
                })
            elseif myBank < entryNeed then
                local need = math.max(entryNeed - math.max(0, myBank), betNeed - math.max(0, myBank))
                if betChg then
                    SetStatus("amber", true, "Stakes " .. betChg.dir .. " to " .. FG:FormatMoneyPlain(betChg.to),
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Deposit " .. FG:FormatMoneyPlain(need) .. " or cash out", T.C.amberText)
                else
                    SetStatus("amber", false, "Deposit to play",
                        "You need " .. FG:FormatMoneyPlain(need) .. " more in Table Bank", T.C.text)
                end
                if myBank > 0 then
                    table.insert(btns, {
                        label = "Cash out " .. FG:FormatMoneyPlain(myBank), variant = "secondary",
                        onClick = function() FG:PlaySound("COIN"); FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank) end,
                    })
                else
                    table.insert(btns, {
                        label = "Leave", variant = "danger", width = 76,
                        onClick = function() FG:PlaySound("CLICK"); G:RequestLeave() end,
                    })
                end
                table.insert(btns, {
                    label = "Deposit " .. FG:FormatMoneyPlain(need), variant = "gold",
                    onClick = function() FG:PlaySound("CLICK"); FG.Trade:OpenTradeWithPlayer(st.host, "DEPOSIT", need) end,
                })
            else
                if betChg then
                    SetStatus("amber", true, "Stakes " .. betChg.dir .. " to " .. FG:FormatMoneyPlain(betChg.to),
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Stay in or cash out", T.C.amberText)
                else
                    SetStatus("emerald", false, "You're in",
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Waiting for host to deal", T.C.text)
                end
                if myBank > 0 then
                    table.insert(btns, {
                        label = "Cash out " .. FG:FormatMoneyPlain(myBank), variant = "gold",
                        onClick = function() FG:PlaySound("COIN"); FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank) end,
                    })
                end
                table.insert(btns, {
                    label = "Leave", variant = "danger", width = 76,
                    onClick = function() FG:PlaySound("CLICK"); G:RequestLeave() end,
                })
            end
        end

    -- 2. PLAYING PHASE
    elseif st.phase == FG.PHASE.PLAYING then
        if st.game == FG.GAMES.BLACKJACK then
            local dCard = st.dealer and st.dealer.cards and st.dealer.cards[1]
            local dHint = dCard and ("Dealer shows " .. string.sub(dCard, 1, #dCard - 1)) or "Blackjack in progress"
            if isMyTurn and me then
                local tot, soft = G:ScoreBlackjackHand(me.cards or {})
                local mySub = (soft and ("Soft " .. tot) or ("Total " .. tot)) .. " · " .. dHint
                SetStatus("emerald", true, "Your turn", mySub, T.C.emeraldText)
                local canDouble = (#(me.cards or {}) == 2 and (me.bankCopper or 0) >= betNeed)
                if canDouble then
                    table.insert(btns, {
                        label = "Double", variant = "gold", width = 84,
                        ttTitle = "Double Down", ttBody = "Double your wager and receive 1 final card.",
                        onClick = function() FG:PlaySound("COIN"); G:SendAction("DOUBLE") end,
                    })
                end
                table.insert(btns, {
                    label = "Stand", variant = "secondary", width = 94,
                    onClick = function() FG:PlaySound("STAND"); G:SendAction("STAND") end,
                })
                table.insert(btns, {
                    label = "Hit", variant = "primary", width = 94,
                    onClick = function() FG:PlaySound("CARD"); G:SendAction("HIT") end,
                })
            else
                local who = curTurn and (FG:ShortName(curTurn.name) .. " is playing") or "Dealer draws..."
                if me and me.role == "RAIL" and me.backTarget and me.backTarget ~= "" then
                    SetStatus("azure", false, "Betting behind " .. FG:ShortName(me.backTarget), who .. " · " .. dHint, T.C.text)
                else
                    SetStatus("azure", false, who, dHint, T.C.text)
                end
                showSkip = isHost and (curTurn ~= nil)
            end

        elseif st.game == FG.GAMES.POKER then
            local pk = st.poker or {}
            local stName = (pk.street == "PREFLOP" and "Pre-Flop") or (pk.street == "FLOP" and "Flop")
                or (pk.street == "TURN" and "Turn") or (pk.street == "RIVER" and "River") or "Showdown"
            if isMyTurn and me then
                local toCall = math.max(0, (pk.currentBet or 0) - (me.streetBet or 0))
                local step = pk.betStep or G:GetPokerUnitCopper()
                local avail = isHost
                    and (FG.simMode and math.max((GetMoney and GetMoney()) or 0, (st.betCopper or 100000) * 10) or ((GetMoney and GetMoney()) or 0))
                    or (me.bankCopper or 0)
                local maxAdd = math.max(0, avail - toCall)
                local canRaise = ((pk.streetRaises or 0) < 2) and (maxAdd > 0)
                SetStatus("emerald", true, "Your turn · " .. stName,
                    (toCall > 0 and ("To call " .. FG:FormatMoneyPlain(toCall)) or "No bet to call") .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0),
                    T.C.emeraldText)
                table.insert(btns, {
                    label = "Fold", variant = "danger", width = 76,
                    onClick = function()
                        if self.pokerRaisePopover then self.pokerRaisePopover:Hide() end
                        FG:PlaySound("STAND"); G:SendAction("FOLD")
                    end,
                })
                table.insert(btns, {
                    label = (toCall > 0) and ("Call " .. FG:FormatMoneyPlain(math.min(toCall, math.max(0, avail)))) or "Check",
                    variant = "secondary", width = 104,
                    onClick = function()
                        if self.pokerRaisePopover then self.pokerRaisePopover:Hide() end
                        FG:PlaySound("CLICK"); G:SendAction(toCall > 0 and "CALL" or "CHECK")
                    end,
                })
                table.insert(btns, {
                    label = (toCall > 0) and "Raise..." or "Bet...",
                    variant = "gold", width = 110, enabled = canRaise,
                    ttTitle = canRaise and (toCall > 0 and "Custom Raise" or "Custom Bet") or "Raise Unavailable",
                    ttBody = canRaise
                        and ("Choose Min (" .. FG:FormatMoneyPlain(math.min(step, maxAdd)) .. "), 1/2 Pot, Pot, All-In, or type any custom amount.")
                        or (((pk.streetRaises or 0) >= 2) and "Max 2 raises per street." or "Not enough chips in your Table Bank."),
                    onClick = function(selfBtn)
                        FG:PlaySound("CLICK")
                        if self.pokerRaisePopover:IsShown() then
                            self.pokerRaisePopover:Hide()
                        else
                            self.pokerRaisePopover:OpenFor(selfBtn, {
                                toCall     = toCall,
                                currentBet = pk.currentBet or 0,
                                minAdd     = math.min(step, maxAdd),
                                maxAdd     = maxAdd,
                                pot        = st.potCopper or 0,
                            })
                        end
                    end,
                })
            else
                if self.pokerRaisePopover and self.pokerRaisePopover:IsShown() then
                    self.pokerRaisePopover:Hide()
                end
                local who = curTurn and (FG:ShortName(curTurn.name) .. " to act") or "Dealing street..."
                if me and me.role == "RAIL" and me.backTarget and me.backTarget ~= "" then
                    local rPot = G:GetRailPotCopper()
                    SetStatus("azure", false, "Rail bet: " .. FG:ShortName(me.backTarget),
                        who .. " · " .. stName .. " · Rail Pot " .. FG:FormatMoneyPlain(rPot), T.C.text)
                else
                    SetStatus("azure", false, who, stName .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0), T.C.text)
                end
                showSkip = isHost and (curTurn ~= nil)
            end

        elseif st.game == FG.GAMES.DICE then
            local totalP = #(st.players or {})
            local rolledCnt = 0
            for i = 1, totalP do
                if st.players[i].roll ~= nil then rolledCnt = rolledCnt + 1 end
            end
            if isMyTurn then
                SetStatus("emerald", true, "Your roll · " .. rolledCnt .. "/" .. totalP .. " rolled",
                    "Simultaneous open roll · Click Roll or /roll 1000", T.C.emeraldText)
                table.insert(btns, {
                    label = "Roll 1-1000", variant = "primary", width = 160, icon = FG.ICONS.DICE,
                    onClick = function() FG:PlaySound("DICE_TICK"); G:PerformMyRoll() end,
                })
            else
                SetStatus("azure", false, "Waiting for rolls (" .. rolledCnt .. "/" .. totalP .. ")",
                    "Simultaneous open roll · Highest takes " .. FG:FormatMoneyPlain(st.potCopper or 0), T.C.text)
            end
            showSkip = isHost and (rolledCnt < totalP)

        elseif st.game == FG.GAMES.DEATHROLL then
            local maxR = st.deathrollMax or 1000
            if isMyTurn then
                SetStatus("emerald", true, "Your roll", "Roll 1-" .. maxR .. " · avoid rolling 1", T.C.emeraldText)
                table.insert(btns, {
                    label = "Roll 1-" .. maxR, variant = "primary", width = 160, icon = FG.ICONS.DICE,
                    onClick = function() FG:PlaySound("DICE_TICK"); G:PerformMyRoll() end,
                })
            else
                local who = curTurn and (FG:ShortName(curTurn.name) .. " is rolling...") or "Resolving..."
                if me and me.role == "RAIL" and me.backTarget and me.backTarget ~= "" then
                    SetStatus("azure", false, "Rail bet: " .. FG:ShortName(me.backTarget),
                        who .. " · Range 1-" .. maxR .. " · Rail Pot " .. FG:FormatMoneyPlain(G:GetRailPotCopper()), T.C.text)
                else
                    SetStatus("azure", false, who, "Range 1-" .. maxR, T.C.text)
                end
                showSkip = isHost and (curTurn ~= nil)
            end

        elseif st.game == FG.GAMES.SLOTS then
            if isMyTurn then
                SetStatus("emerald", true, "Your spin", "Pairs pay 1.5x · Triples pay 3x-15x", T.C.emeraldText)
                table.insert(btns, {
                    label = "Spin reels", variant = "primary", width = 148, icon = FG.ICONS.COIN,
                    onClick = function() FG:PlaySound("CLICK"); G:SendAction("SPIN") end,
                })
            else
                local who = curTurn and (FG:ShortName(curTurn.name) .. " is spinning...") or "Settling..."
                if me and me.role == "RAIL" and me.backTarget and me.backTarget ~= "" then
                    SetStatus("azure", false, "Betting behind " .. FG:ShortName(me.backTarget), who .. " · Mirrors spin payout", T.C.text)
                else
                    SetStatus("azure", false, who, "Slot Machine · Buy-in " .. FG:FormatMoneyPlain(betNeed), T.C.text)
                end
                showSkip = isHost and (curTurn ~= nil)
            end

        elseif st.game == FG.GAMES.BATTLE then
            local m = G:GetBattleMatchup((st.battle and st.battle.matchupId) or st.battleMatchup)
            SetStatus("azure", false, "Duel in progress", m.f1.name .. " vs " .. m.f2.name .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0), T.C.text)

        elseif st.game == FG.GAMES.RACE then
            local seatCnt = #G:GetSeatPlayers(false)
            local railCnt = #G:GetRailPlayers(false)
            if me and me.role == "RAIL" and me.backTarget and me.backTarget ~= "" then
                local tgt = G:GetPlayerEntry(me.backTarget)
                local tIdx = G:GetPlayerSeatIndex(me.backTarget) or 1
                local tName = (tgt and tgt.mountName and tgt.mountName ~= "") and tgt.mountName or FG:ShortName(me.backTarget)
                SetStatus("emerald", true, "Backing #" .. tIdx .. " \"" .. tName .. "\"",
                    seatCnt .. " mounts" .. (railCnt > 0 and (" · " .. railCnt .. " trackside") or "") .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0), T.C.emeraldText)
            else
                SetStatus("emerald", true, "Mount Derby racing!",
                    seatCnt .. " mounts" .. (railCnt > 0 and (" · " .. railCnt .. " trackside") or "") .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0), T.C.emeraldText)
            end
        end

    -- 3. PAYOUT PHASE
    elseif st.phase == FG.PHASE.PAYOUT then
        if isHost then
            local canCont, contReason = G:CanContinueNextRound()
            local cashAcct, isCashReq = G:GetNextBankCashoutAccount()
            local nextDep, nextNeed = G:GetNextPlayerNeedingDeposit()
            local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
            local readyCnt = 0
            local shortNames = {}
            for i = 1, #(st.players or {}) do
                local pl = st.players[i]
                if pl.nextVote == "CONT" then readyCnt = readyCnt + 1 end
                if pl.name ~= st.host and pl.nextVote ~= "CASH" and (pl.bankCopper or 0) < entryNeed then
                    table.insert(shortNames, FG:ShortName(pl.name))
                end
            end
            local shortTag = (#shortNames > 0) and (" · " .. #shortNames .. " short (will spectate)") or ""

            local betChg = G._betChangedNotice
            if cashAcct and G.cashoutRequests and G.cashoutRequests[cashAcct.name] then
                SetStatus("gold", true, "Cash-out requested",
                    FG:ShortName(cashAcct.name) .. " · " .. FG:FormatMoneyPlain(cashAcct.balance), T.C.goldText)
            elseif betChg then
                SetStatus("amber", true, "Buy-in " .. betChg.dir .. ": " .. FG:FormatMoneyPlain(betChg.to),
                    "Votes reset · " .. readyCnt .. " opted in" .. shortTag, T.C.amberText)
            elseif st.game == FG.GAMES.BLACKJACK then
                local hNet = G:GetHouseNetCopper()
                local hc = (hNet > 0 and T.C.emeraldText) or (hNet < 0 and T.C.crimsonText) or T.C.goldText
                SetStatus("gold", false, "House " .. FG:FormatMoneyPlain(hNet, true),
                    "Escrow " .. FG:FormatMoneyPlain(liab) .. " · " .. readyCnt .. " ready" .. shortTag, hc, true)
            elseif (st.rakeCopper or 0) > 0 then
                SetStatus("gold", false, "Rake +" .. FG:FormatMoneyPlain(st.rakeCopper),
                    "Escrow " .. FG:FormatMoneyPlain(liab) .. " · " .. readyCnt .. " ready" .. shortTag, T.C.goldText, true)
            else
                SetStatus("gold", false, "Round complete",
                    "Escrow " .. FG:FormatMoneyPlain(liab) .. " · " .. readyCnt .. " ready" .. shortTag, T.C.goldText)
            end

            table.insert(btns, {
                label = "Lobby", variant = "secondary", width = 76,
                ttTitle = "Return to Lobby", ttBody = "Return to the lobby to adjust table settings or seat players while keeping Table Bank stacks.",
                onClick = function() FG:PlaySound("CLICK"); G:NewRoundSameHost() end,
            })

            if cashAcct and isCashReq then
                table.insert(btns, {
                    label = "Cash out: " .. FG:ShortName(cashAcct.name), variant = "gold",
                    ttTitle = "Cash Out Requested", ttBody = FG:ShortName(cashAcct.name) .. " requested to cash out " .. FG:FormatMoneyPlain(cashAcct.balance) .. " from Table Bank.",
                    onClick = function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(cashAcct.name, "CASHOUT", cashAcct.balance)
                    end,
                })
            elseif nextDep then
                local needAmt = nextNeed or nextDep.need or betNeed
                table.insert(btns, {
                    label = "Collect: " .. FG:ShortName(nextDep.name), variant = "gold",
                    ttTitle = "Collect Top-Up", ttBody = "Open trade to deposit " .. FG:FormatMoneyPlain(needAmt) .. ".",
                    onClick = function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(nextDep.name, "DEPOSIT", needAmt)
                    end,
                })
            end

            table.insert(btns, {
                label = canCont and "Continue" or "Need funded", variant = "primary", width = 104, enabled = canCont,
                ttTitle = canCont and "Deal Next Round" or "Cannot Continue Yet",
                ttBody = canCont and "Immediately start the next round using Table Bank stacks." or (contReason or "Waiting for funded players."),
                onClick = function() FG:PlaySound("START"); G:ContinueNextRound() end,
            })
        else
            -- Player or Spectator Payout Controls (Hands-free Continue / Cash Out voting!)
            local betChg = G._betChangedNotice
            if me then
                local net = me.net or 0
                local resCol = (net > 0 and T.C.emeraldText) or (net < 0 and T.C.crimsonText) or T.C.goldText
                local resTitle = (net ~= 0) and FG:FormatMoneyPlain(net, true) or "Push"
                local subTxt = (me.resultText and me.resultText ~= "" and (me.resultText .. " · ") or "") .. "Stack " .. FG:FormatMoneyPlain(myBank)

                if myBank >= entryNeed then
                    if betChg then
                        SetStatus("amber", true,
                            "Stakes " .. betChg.dir .. ": " .. FG:FormatMoneyPlain(betChg.from) .. " -> " .. FG:FormatMoneyPlain(betChg.to),
                            "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Continue to accept or Cash out",
                            T.C.amberText, false)
                    else
                        SetStatus(net > 0 and "emerald" or (net < 0 and "crimson" or "gold"), false, resTitle, subTxt, resCol, true)
                    end
                    local votedCash = (me.nextVote == "CASH")
                    local votedCont = (me.nextVote == "CONT")
                    table.insert(btns, {
                        label = votedCash and "Cash requested" or ("Cash out " .. FG:FormatMoneyPlain(myBank)),
                        variant = "gold", enabled = not votedCash,
                        ttTitle = "Cash Out Stack", ttBody = "Notifies the host and opens trade to withdraw your chips.",
                        onClick = function()
                            FG:PlaySound("COIN")
                            G:SendNextRoundVote("CASH")
                            FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank)
                        end,
                    })
                    table.insert(btns, {
                        label = votedCont and "Ready" or "Continue",
                        variant = "primary", width = 108, enabled = not votedCont,
                        ttTitle = "Vote Continue", ttBody = "Auto-deals the next round at " .. FG:FormatMoneyPlain(betNeed) .. " once funded players vote Continue.",
                        onClick = function()
                            FG:PlaySound("START")
                            G:SendNextRoundVote("CONT")
                        end,
                    })
                else
                    local need = math.max(entryNeed - math.max(0, myBank), betNeed - math.max(0, myBank))
                    if betChg then
                        SetStatus("amber", true,
                            "Stakes " .. betChg.dir .. " to " .. FG:FormatMoneyPlain(betChg.to),
                            "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Deposit " .. FG:FormatMoneyPlain(need) .. " or Cash out",
                            T.C.amberText, false)
                    else
                        SetStatus("amber", false, resTitle, "Stack " .. FG:FormatMoneyPlain(myBank) .. " · need " .. FG:FormatMoneyPlain(need), resCol, true)
                    end
                    if myBank > 0 then
                        table.insert(btns, {
                            label = "Cash out " .. FG:FormatMoneyPlain(myBank), variant = "secondary",
                            onClick = function()
                                FG:PlaySound("COIN")
                                G:SendNextRoundVote("CASH")
                                FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank)
                            end,
                        })
                    end
                    table.insert(btns, {
                        label = "Deposit " .. FG:FormatMoneyPlain(need), variant = "gold",
                        onClick = function()
                            FG:PlaySound("CLICK")
                            FG.Trade:OpenTradeWithPlayer(st.host, "DEPOSIT", need)
                        end,
                    })
                end
            else
                SetStatus("neutral", false, "Spectated round", "Deposit to join the next round", T.C.text2)
                table.insert(btns, {
                    label = "Deposit " .. FG:FormatMoneyPlain(betNeed), variant = "gold",
                    onClick = function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(st.host, "DEPOSIT", betNeed)
                    end,
                })
            end
        end
    end

    self:LayoutActionButtons(btns, showSkip)
end

---------------------------------------------------------------------
-- Zone 5: Session Roster Table (672 x 188 at y = -436)
---------------------------------------------------------------------
function UI:BuildSessionRoster(parent)
    local T = FG.Theme
    local card = T:Card(parent, {})
    card:SetSize(672, 188)
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -436)

    local cols = {
        { key = "player",  label = "PLAYERS", x = 10,  w = 154 },
        { key = "stack",   label = "STACK",   x = 170, w = 96  },
        { key = "game",    label = "HAND",    x = 272, w = 148 },
        { key = "result",  label = "RESULT",  x = 426, w = 104 },
        { key = "actions", label = "",        x = 536, w = 112, align = "RIGHT" },
    }
    local tbl = T:Table(card, 656, cols, 25, ROSTER_VISIBLE, function(delta)
        self.rosterOffset = math.max(0, (self.rosterOffset or 0) - delta)
        if FG.Games and FG.Games:HasActiveSession() then
            self:RefreshSessionRoster(FG.Games.state)
        end
    end, { emptyIcon = FG.ICONS.COIN, emptyTitle = "No one seated yet", emptyHint = "Players join from their own table window, or click Invite group." })
    tbl:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -8)

    for i = 1, ROSTER_VISIBLE do
        local row = tbl.rows[i]
        row.dot = T:StatusDot(row, "neutral", 6)
        row.dot:SetPoint("LEFT", row, "LEFT", 10, 0)

        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetPoint("LEFT", row, "LEFT", 22, 0)
        row.nameTxt:SetWidth(142)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.stackTxt = row:CreateFontString(nil, "OVERLAY")
        row.stackTxt:SetFontObject(T.F.num)
        row.stackTxt:SetPoint("LEFT", row, "LEFT", 170, 0)
        row.stackTxt:SetWidth(96)
        row.stackTxt:SetJustifyH("LEFT")
        row.stackTxt:SetWordWrap(false)

        row.gameTxt = row:CreateFontString(nil, "OVERLAY")
        row.gameTxt:SetFontObject(T.F.small)
        row.gameTxt:SetPoint("LEFT", row, "LEFT", 272, 0)
        row.gameTxt:SetWidth(148)
        row.gameTxt:SetJustifyH("LEFT")
        row.gameTxt:SetWordWrap(false)

        row.resTxt = row:CreateFontString(nil, "OVERLAY")
        row.resTxt:SetFontObject(T.F.small)
        row.resTxt:SetPoint("LEFT", row, "LEFT", 426, 0)
        row.resTxt:SetWidth(104)
        row.resTxt:SetJustifyH("LEFT")
        row.resTxt:SetWordWrap(false)

        -- Fitted row actions: Deposit (54) + Cash (50) or X (20) — NEVER clipped!
        row.cashBtn = T:Button(row, "gold", "S", "Cash", { width = 50, height = 20 })
        row.cashBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.cashBtn:Hide()

        row.kickBtn = T:IconButton(row, "x", 20, "Remove Player", "Remove this player from the lobby.")
        row.kickBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.kickBtn:Hide()

        row.depBtn = T:Button(row, "secondary", "S", "Deposit", { width = 54, height = 20 })
        row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -4, 0)
        row.depBtn:Hide()
    end

    card:Hide()
    self.rosterCard = card
    self.rosterTable = tbl
end

function UI:RefreshSessionRoster(st)
    local T = FG.Theme
    local G = FG.Games
    local isHost = G:IsHost()
    local players = st.players or {}
    local total = #players
    local maxOff = math.max(0, total - ROSTER_VISIBLE)
    self.rosterOffset = math.max(0, math.min(maxOff, self.rosterOffset or 0))

    local gameColLbl = (st.game == FG.GAMES.DICE or st.game == FG.GAMES.DEATHROLL) and "ROLL"
        or (st.game == FG.GAMES.SLOTS and "REELS")
        or (st.game == FG.GAMES.BATTLE and "SIDE")
        or (st.game == FG.GAMES.RACE and "MOUNT")
        or "HAND"

    self.rosterTable:SetHeaderLabel("player", "PLAYERS · " .. total)
    self.rosterTable:SetHeaderLabel("game", gameColLbl)
    self.rosterTable:SetHeaderLabel("result", "RESULT")
    self.rosterTable:SetEmptyShown(total == 0)
    self.rosterTable:UpdateScroll(self.rosterOffset, total)

    for i = 1, ROSTER_VISIBLE do
        local row = self.rosterTable.rows[i]
        local pIdx = self.rosterOffset + i
        local p = players[pIdx]
        if p then
            local synced = FG.Comm:IsPeerSynced(p.name)
            local isMeRow = FG:IsMe(p.name)
            local isRail = (p.role == "RAIL")
            local isTurn = (st.phase == FG.PHASE.PLAYING) and (
                (st.game == FG.GAMES.DICE and p.status == "PLAYING" and p.roll == nil and isMeRow)
                or (not isRail and st.turnIndex == pIdx)
            )

            if isTurn and isMeRow then
                row:SetTone("turnMe")
            elseif isTurn then
                row:SetTone("turnOther")
            elseif p.status == "OUT" or p.status == "FOLD" then
                row:SetTone("out")
            elseif isMeRow then
                row:SetTone("you")
            else
                row:SetTone(nil)
            end

            row.dot:SetTone(synced and "emerald" or "neutral")
            local r, g, b = FG:GetClassColorRGB(p.name)
            local raceSeatIdx = (st.game == FG.GAMES.RACE and not isRail) and G:GetPlayerSeatIndex(p.name) or nil
            if raceSeatIdx then
                local lc = G:GetRaceLaneColor(raceSeatIdx)
                r, g, b = lc.rgb[1], lc.rgb[2], lc.rgb[3]
            end
            row.nameTxt:SetTextColor(r, g, b, 1)
            local crown = (p.name == st.host) and (" " .. FG:Icon(FG.ICONS.CROWN, 11)) or ""
            local railTag = isRail and (" " .. T:Hex("azure") .. "RAIL|r") or ""
            local voteTag = ""
            if st.phase == FG.PHASE.PAYOUT then
                if p.nextVote == "CONT" then voteTag = " " .. T:Hex("emerald") .. "READY|r"
                elseif p.nextVote == "CASH" then voteTag = " " .. T:Hex("gold") .. "CASH|r" end
            end
            row.nameTxt:SetText(FG:ShortName(p.name) .. crown .. railTag .. voteTag)

            -- Stack column
            local stack = p.bankCopper or 0
            local entryNeed = G:GetRoundEntryCopper()
            if p.name == st.host then
                local roleTag = (st.game == FG.GAMES.BLACKJACK) and "DEALER" or "HOST"
                row.stackTxt:SetText(T:Hex("gold") .. roleTag .. "|r")
            elseif stack >= entryNeed then
                local sCol = isMeRow and T:Hex("gold") or T:Hex("text")
                row.stackTxt:SetText(FG:Icon(FG.ICONS.READY, 11) .. " " .. sCol .. FG:FormatMoneyPlain(stack) .. "|r")
            elseif stack > 0 then
                row.stackTxt:SetText(FG:Icon(FG.ICONS.WAIT, 11) .. " " .. T:Hex("amber") .. FG:FormatMoneyPlain(stack) .. "|r")
            elseif stack < 0 then
                row.stackTxt:SetText(T:Hex("crimson") .. FG:FormatMoneyPlain(stack, true) .. " IOU|r")
            else
                row.stackTxt:SetText(T:Hex("muted") .. "—|r")
            end

            -- Game column
            if isRail and st.game == FG.GAMES.RACE then
                local tgt = p.backTarget and G:GetPlayerEntry(p.backTarget) or nil
                local tgtIdx = (tgt and G:GetPlayerSeatIndex(tgt.name)) or 1
                local lc = G:GetRaceLaneColor(tgtIdx)
                local tmt = G:GetRaceMount(tgt and tgt.mountId or 1)
                local tmName = (tgt and tgt.mountName and tgt.mountName ~= "") and tgt.mountName or tmt.name
                row.gameTxt:SetText(string.format("%sBet #%d: %s|r", lc.hex, tgtIdx, tmName))
            elseif isRail then
                local tgtShort = (p.backTarget and p.backTarget ~= "") and FG:ShortName(p.backTarget) or "Seat 1"
                row.gameTxt:SetText(T:Hex("azure") .. "Bet: " .. tgtShort .. "|r")
            elseif st.game == FG.GAMES.BLACKJACK and #(p.cards or {}) > 0 then
                local cStr = {}
                for c = 1, #p.cards do table.insert(cStr, G:FormatCard(p.cards[c])) end
                local tot = G:ScoreBlackjackHand(p.cards)
                row.gameTxt:SetText(table.concat(cStr, " ") .. " " .. T:Hex("text2") .. "(" .. tot .. ")|r")
            elseif st.game == FG.GAMES.POKER and #(p.cards or {}) > 0 then
                if (st.phase == FG.PHASE.PAYOUT and p.status ~= "FOLD") or isMeRow then
                    local ev = G:EvaluateBestHoldemHand(p.cards, st.poker and st.poker.board)
                    row.gameTxt:SetText(T:Hex("gold") .. ev.label .. "|r")
                elseif p.status == "FOLD" then
                    row.gameTxt:SetText(T:Hex("muted") .. "Folded|r")
                else
                    row.gameTxt:SetText(T:Hex("muted") .. "2 Hole Cards|r")
                end
            elseif (st.game == FG.GAMES.DICE or st.game == FG.GAMES.DEATHROLL) and p.roll then
                row.gameTxt:SetText(T:Hex("gold") .. tostring(p.roll) .. "|r")
            elseif st.game == FG.GAMES.SLOTS and #(p.reels or {}) == 3 then
                row.gameTxt:SetText(
                    G:FormatSlotIconInline(p.reels[1], 16) .. " " ..
                    G:FormatSlotIconInline(p.reels[2], 16) .. " " ..
                    G:FormatSlotIconInline(p.reels[3], 16)
                )
            elseif st.game == FG.GAMES.BATTLE then
                local m = G:GetBattleMatchup((st.battle and st.battle.matchupId) or st.battleMatchup)
                local f = (p.side == 2) and m.f2 or m.f1
                row.gameTxt:SetText(string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t %s%s|r", f.icon, f.color, f.name))
            elseif st.game == FG.GAMES.RACE then
                local mt = G:GetRaceMount(p.mountId)
                local mName = (p.mountName and p.mountName ~= "") and p.mountName or mt.name
                local lc = G:GetRaceLaneColor(raceSeatIdx or 1)
                row.gameTxt:SetText(string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t %s#%d %s|r", mt.icon, lc.hex, raceSeatIdx or 1, mName))
            else
                row.gameTxt:SetText(T:Hex("muted") .. (p.status or "READY") .. "|r")
            end

            -- Result column
            if st.phase == FG.PHASE.PAYOUT then
                local net = p.net or 0
                if net > 0 then
                    row.resTxt:SetText(T:Hex("emerald") .. "WIN +" .. FG:FormatMoneyPlain(net) .. "|r")
                elseif net < 0 then
                    row.resTxt:SetText(T:Hex("crimson") .. "LOSS " .. FG:FormatMoneyPlain(net) .. "|r")
                else
                    row.resTxt:SetText(T:Hex("gold") .. "PUSH|r")
                end
            else
                row.resTxt:SetText(T:Hex("text2") .. (p.resultText or "") .. "|r")
            end

            -- Row Action Buttons (Host only, not self, Lobby or Payout)
            row.depBtn:Hide()
            row.cashBtn:Hide()
            row.kickBtn:Hide()
            if isHost and not isMeRow and (st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT) then
                local pName = p.name
                local pStack = stack
                row.depBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(pName, "DEPOSIT", st.betCopper)
                end)
                row.depBtn:Show()

                if pStack > 0 then
                    row.cashBtn:SetScript("OnClick", function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(pName, "CASHOUT", pStack)
                    end)
                    row.cashBtn:Show()
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -4, 0)
                elseif st.phase == FG.PHASE.LOBBY then
                    row.kickBtn:SetScript("OnClick", function()
                        FG:PlaySound("CLICK")
                        G:HostRemovePlayer(pName)
                    end)
                    row.kickBtn:Show()
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row.kickBtn, "LEFT", -4, 0)
                else
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
                end
            end

            row._tooltipTitle = p.name
            row._tooltipBody = (p.resultText and p.resultText ~= "") and p.resultText or ("Table Bank stack: " .. FG:FormatMoneyPlain(stack, stack < 0))
            row:Show()
        else
            row:Hide()
        end
    end
end

---------------------------------------------------------------------
-- Zone 6: Table Bank View (672 x 512 at y = -112)
---------------------------------------------------------------------
function UI:BuildBankView(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(672, 512)
    p:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -112)
    self.bankView = p

    -- Closing Alert Bar (shown only during 1-by-1 closing cashout mode)
    local alert = CreateFrame("Frame", nil, p)
    alert:SetSize(672, 36)
    alert:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    T:Fill(alert, { T.C.amber[1], T.C.amber[2], T.C.amber[3], 0.14 }, "BACKGROUND", -5, 1)
    T:Border(alert, { T.C.amber[1], T.C.amber[2], T.C.amber[3], 0.55 }, 1, 1)
    local aTxt = alert:CreateFontString(nil, "OVERLAY")
    aTxt:SetFontObject(T.F.body)
    aTxt:SetTextColor(T.C.amberText[1], T.C.amberText[2], T.C.amberText[3], 1)
    aTxt:SetPoint("LEFT", alert, "LEFT", 12, 0)
    aTxt:SetWidth(430)
    aTxt:SetJustifyH("LEFT")
    aTxt:SetWordWrap(false)
    aTxt:SetText("Closing table — cash out each player below, then the table closes.")
    alert.text = aTxt

    local forceBtn = T:Button(alert, "danger", "S", "Force close", { width = 94, height = 24 })
    forceBtn:SetPoint("RIGHT", alert, "RIGHT", -8, 0)
    forceBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:CloseTable(true)
    end)
    forceBtn:SetTooltip("Force Close Table", "Close immediately even if escrow remains (balances stay saved in your Ledger).")

    local cashNextBtn = T:Button(alert, "gold", "S", "Cash out next", { width = 104, height = 24 })
    cashNextBtn:SetPoint("RIGHT", forceBtn, "LEFT", -6, 0)
    cashNextBtn:SetScript("OnClick", function()
        FG:PlaySound("COIN")
        local acct = FG.Games:GetNextBankCashoutAccount()
        if acct and acct.balance > 0 then
            FG.Trade:OpenTradeWithPlayer(acct.name, "CASHOUT", acct.balance)
        end
    end)
    cashNextBtn:SetTooltip("Cash Out Next Player", "Open trade to pay out the next player with a positive Table Bank stack.")
    alert.cashNextBtn = cashNextBtn

    alert:Hide()
    self.bankClosingAlert = alert

    -- Content holder (shifts down 44px when alert is shown)
    local body = CreateFrame("Frame", nil, p)
    body:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    body:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
    self.bankBody = body

    -- 3 KPI Tiles (216 x 64, gap 12)
    self.bankKpi1 = T:KPI(body, 216, 64, "ESCROW HELD", T.C.gold)
    self.bankKpi1:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    self.bankKpi2 = T:KPI(body, 216, 64, "FREE GOLD", T.C.emerald)
    self.bankKpi2:SetPoint("LEFT", self.bankKpi1, "RIGHT", 12, 0)
    self.bankKpi3 = T:KPI(body, 216, 64, "MAX RISK", T.C.azure)
    self.bankKpi3:SetPoint("LEFT", self.bankKpi2, "RIGHT", 12, 0)

    -- Accounts Card (h = 198)
    local acctCard = T:Card(body, { eyebrow = "ACCOUNTS", pad = 12 })
    acctCard:SetSize(672, 198)
    acctCard:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -76)
    self.bankAcctCard = acctCard

    local acctCols = {
        { key = "player",  label = "PLAYER",  x = 12,  w = 176 },
        { key = "balance", label = "BALANCE", x = 196, w = 136 },
        { key = "status",  label = "STATUS",  x = 340, w = 126 },
        { key = "actions", label = "",        x = 474, w = 174, align = "RIGHT" },
    }
    local acctTbl = T:Table(acctCard, 656, acctCols, 28, BANK_ACCT_VISIBLE, function(delta)
        self.bankAcctOffset = math.max(0, (self.bankAcctOffset or 0) - delta)
        if FG.Games and FG.Games:HasActiveSession() then self:RefreshBankView(FG.Games.state) end
    end, { emptyIcon = FG.ICONS.COIN, emptyTitle = "No active escrow balances", emptyHint = "Deposits into the Table Bank appear here." })
    acctTbl:SetPoint("TOPLEFT", acctCard, "TOPLEFT", 8, -26)

    for i = 1, BANK_ACCT_VISIBLE do
        local row = acctTbl.rows[i]
        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.body)
        row.nameTxt:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.nameTxt:SetWidth(176)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.balTxt = row:CreateFontString(nil, "OVERLAY")
        row.balTxt:SetFontObject(T.F.num)
        row.balTxt:SetPoint("LEFT", row, "LEFT", 196, 0)
        row.balTxt:SetWidth(136)
        row.balTxt:SetJustifyH("LEFT")
        row.balTxt:SetWordWrap(false)

        row.statusChip = T:Chip(row, "STACK", "emerald", { dot = true, height = 19 })
        row.statusChip:SetPoint("LEFT", row, "LEFT", 340, 0)

        row.cashBtn = T:Button(row, "gold", "S", "Cash out", { width = 72, height = 22 })
        row.cashBtn:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.depBtn = T:Button(row, "secondary", "S", "Deposit", { width = 64, height = 22 })
        row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -6, 0)
    end
    self.bankAcctTable = acctTbl

    -- Financial Journal Card (h = 226)
    local jrnCard = T:Card(body, { eyebrow = "FINANCIAL JOURNAL", pad = 12 })
    jrnCard:SetPoint("TOPLEFT", acctCard, "BOTTOMLEFT", 0, -10)
    jrnCard:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 0)

    local jrnHint = jrnCard:CreateFontString(nil, "OVERLAY")
    jrnHint:SetFontObject(T.F.small)
    jrnHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    jrnHint:SetPoint("TOPRIGHT", jrnCard, "TOPRIGHT", -12, -9)
    jrnHint:SetText("Last 300 entries kept · scroll to inspect")

    local jrnCols = {
        { key = "time",   label = "TIME",   x = 12,  w = 66  },
        { key = "type",   label = "TYPE",   x = 82,  w = 84  },
        { key = "player", label = "PLAYER", x = 172, w = 114 },
        { key = "amount", label = "AMOUNT", x = 292, w = 108 },
        { key = "note",   label = "NOTE",   x = 406, w = 240 },
    }
    local jrnTbl = T:Table(jrnCard, 656, jrnCols, 22, BANK_JRN_VISIBLE, function(delta)
        self.bankJrnOffset = math.max(0, (self.bankJrnOffset or 0) - delta)
        if FG.Games and FG.Games:HasActiveSession() then self:RefreshBankView(FG.Games.state) end
    end, { headerH = 22, emptyIcon = FG.ICONS.BOOK, emptyTitle = "No journal entries yet", emptyHint = "Deposits, wins, bets, and cash-outs are logged here automatically." })
    jrnTbl:SetPoint("TOPLEFT", jrnCard, "TOPLEFT", 8, -24)

    for i = 1, BANK_JRN_VISIBLE do
        local row = jrnTbl.rows[i]
        row.timeTxt = row:CreateFontString(nil, "OVERLAY")
        row.timeTxt:SetFontObject(T.F.small)
        row.timeTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        row.timeTxt:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.timeTxt:SetWidth(66)
        row.timeTxt:SetJustifyH("LEFT")

        row.typeChip = T:Chip(row, "TX", "neutral", { height = 17 })
        row.typeChip:SetPoint("LEFT", row, "LEFT", 82, 0)

        row.whoTxt = row:CreateFontString(nil, "OVERLAY")
        row.whoTxt:SetFontObject(T.F.small)
        row.whoTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        row.whoTxt:SetPoint("LEFT", row, "LEFT", 172, 0)
        row.whoTxt:SetWidth(114)
        row.whoTxt:SetJustifyH("LEFT")
        row.whoTxt:SetWordWrap(false)

        row.amtTxt = row:CreateFontString(nil, "OVERLAY")
        row.amtTxt:SetFontObject(T.F.num)
        row.amtTxt:SetPoint("LEFT", row, "LEFT", 292, 0)
        row.amtTxt:SetWidth(108)
        row.amtTxt:SetJustifyH("LEFT")
        row.amtTxt:SetWordWrap(false)

        row.noteTxt = row:CreateFontString(nil, "OVERLAY")
        row.noteTxt:SetFontObject(T.F.small)
        row.noteTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        row.noteTxt:SetPoint("LEFT", row, "LEFT", 406, 0)
        row.noteTxt:SetWidth(236)
        row.noteTxt:SetJustifyH("LEFT")
        row.noteTxt:SetWordWrap(false)
    end
    self.bankJrnTable = jrnTbl

    p:Hide()
end

function UI:RefreshBankView(st)
    local T = FG.Theme
    local G = FG.Games
    local isHost = G:IsHost()
    local showClosing = isHost and G.closingCashoutMode

    self.bankClosingAlert:SetShown(showClosing)
    self.bankBody:ClearAllPoints()
    self.bankBody:SetPoint("TOPLEFT", self.bankView, "TOPLEFT", 0, showClosing and -44 or 0)
    self.bankBody:SetPoint("BOTTOMRIGHT", self.bankView, "BOTTOMRIGHT", 0, 0)

    if isHost then
        local liq = G:GetHostLiquidityStatus()
        local accts = FG.Ledger and FG.Ledger:GetSortedBankAccounts() or {}
        self.bankKpi1:SetLabel("ESCROW HELD")
        self.bankKpi1:SetData(FG:FormatMoneyUI(liq.obligations or 0, false, 13), "Owed to " .. #accts .. " player(s)", T.C.goldText, T.C.gold)

        self.bankKpi2:SetLabel("FREE GOLD")
        local fCol = liq.canCover and T.C.emeraldText or T.C.crimsonText
        self.bankKpi2:SetData(FG:FormatMoneyUI(liq.freeGold or 0, false, 13), "Bags minus escrow", fCol, liq.canCover and T.C.emerald or T.C.crimson)

        if FG.GAME_INFO[st.game] and FG.GAME_INFO[st.game].houseGame then
            self.bankKpi3:SetLabel("MAX EXPOSURE")
            local short = math.max(0, (liq.maxExposure or 0) - (liq.freeGold or 0))
            local sub = liq.canCover and "Covered by free gold" or ("Short by " .. FG:FormatMoneyPlain(short))
            self.bankKpi3:SetData(FG:FormatMoneyUI(liq.maxExposure or 0, false, 13), sub, liq.canCover and T.C.text or T.C.crimsonText, liq.canCover and T.C.azure or T.C.crimson)
        else
            self.bankKpi3:SetLabel("TABLE RAKE")
            self.bankKpi3:SetData((st.pvpRakePct or 0) .. "%", "Last round: " .. FG:FormatMoneyPlain(st.rakeCopper or 0), T.C.goldText, T.C.gold)
        end

        local posCount = 0
        for i = 1, #accts do
            if (accts[i].balance or 0) > 0 then posCount = posCount + 1 end
        end
        if showClosing and self.bankClosingAlert and self.bankClosingAlert.text then
            self.bankClosingAlert.text:SetText(string.format(
                "Closing table — %d player(s) left to cash out (%s total).",
                posCount, FG:FormatMoneyPlain(liq.obligations or 0)
            ))
            if self.bankClosingAlert.cashNextBtn then
                self.bankClosingAlert.cashNextBtn:SetEnabledState(posCount > 0)
            end
        end

        local scrollNote = (#accts > BANK_ACCT_VISIBLE) and " · SCROLL" or ""
        self.bankAcctCard.eyebrow:SetText("ACCOUNTS · " .. #accts .. scrollNote)
        local maxOff = math.max(0, #accts - BANK_ACCT_VISIBLE)
        self.bankAcctOffset = math.max(0, math.min(maxOff, self.bankAcctOffset or 0))
        self.bankAcctTable:SetEmptyShown(#accts == 0)
        self.bankAcctTable:UpdateScroll(self.bankAcctOffset, #accts)

        for i = 1, BANK_ACCT_VISIBLE do
            local row = self.bankAcctTable.rows[i]
            local ac = accts[self.bankAcctOffset + i]
            if ac then
                local isReq = G.cashoutRequests and G.cashoutRequests[ac.name]
                row:SetTone(isReq and "cashReq" or nil)
                local r, g, b = FG:GetClassColorRGB(ac.name)
                row.nameTxt:SetTextColor(r, g, b, 1)
                row.nameTxt:SetText(FG:ShortName(ac.name))
                row.balTxt:SetText(FG:FormatMoneyUI(ac.balance, ac.balance < 0, 12))

                if isReq then
                    row.statusChip:SetTone("gold")
                    row.statusChip:SetText("CASH-OUT")
                    row.statusChip:SetPulse(true)
                elseif ac.balance > 0 then
                    row.statusChip:SetTone("emerald")
                    row.statusChip:SetText("STACK")
                    row.statusChip:SetPulse(false)
                else
                    row.statusChip:SetTone("crimson")
                    row.statusChip:SetText("IOU")
                    row.statusChip:SetPulse(false)
                end

                local tName = ac.name
                local balAmt = ac.balance
                row.depBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(tName, "DEPOSIT", st.betCopper)
                end)
                row.depBtn:Show()
                row.cashBtn:SetShown(balAmt > 0)
                if balAmt > 0 then
                    row.cashBtn:SetScript("OnClick", function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(tName, "CASHOUT", balAmt)
                    end)
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -6, 0)
                else
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                end
                row._tooltipTitle = ac.name
                row._tooltipBody = isReq and ("Requested cash-out of " .. FG:FormatMoneyPlain(balAmt)) or ("Escrow balance: " .. FG:FormatMoneyPlain(balAmt, balAmt < 0))
                row:Show()
            else
                row:Hide()
            end
        end
    else
        local me = G:GetMyPlayerEntry()
        local myBal = (me and me.bankCopper) or 0
        local betNeed = st.betCopper or 0
        local need = math.max(0, betNeed - myBal)

        self.bankKpi1:SetLabel("YOUR STACK")
        self.bankKpi1:SetData(FG:FormatMoneyUI(myBal, false, 13), "Held by " .. FG:ShortName(st.host), T.C.goldText, T.C.gold)
        self.bankKpi2:SetLabel("BUY-IN")
        self.bankKpi2:SetData(FG:FormatMoneyUI(betNeed, false, 13), "Per round", T.C.text, T.C.azure)
        self.bankKpi3:SetLabel("STATUS")
        if need == 0 then
            self.bankKpi3:SetData("Funded", "Ready for next round", T.C.emeraldText, T.C.emerald)
        else
            self.bankKpi3:SetData("Need " .. FG:FormatMoneyPlain(need), "Deposit to play", T.C.amberText, T.C.amber)
        end

        self.bankAcctCard.eyebrow:SetText("HOST ESCROW")
        self.bankAcctTable:SetEmptyShown(false)
        self.bankAcctTable:UpdateScroll(0, 1)
        for i = 1, BANK_ACCT_VISIBLE do
            local row = self.bankAcctTable.rows[i]
            if i == 1 then
                row:SetTone("you")
                row.nameTxt:SetTextColor(T.C.azureText[1], T.C.azureText[2], T.C.azureText[3], 1)
                row.nameTxt:SetText(FG:ShortName(st.host) .. " (Host)")
                row.balTxt:SetText(FG:FormatMoneyUI(myBal, false, 12))
                row.statusChip:SetTone(myBal >= betNeed and "emerald" or "amber")
                row.statusChip:SetText(myBal >= betNeed and "FUNDED" or "TOP UP")
                row.statusChip:SetPulse(false)
                row.depBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(st.host, "DEPOSIT", need > 0 and need or betNeed)
                end)
                row.depBtn:Show()
                row.cashBtn:SetShown(myBal > 0)
                if myBal > 0 then
                    row.cashBtn:SetScript("OnClick", function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBal)
                    end)
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -6, 0)
                else
                    row.depBtn:ClearAllPoints()
                    row.depBtn:SetPoint("RIGHT", row, "RIGHT", -8, 0)
                end
                row:Show()
            else
                row:Hide()
            end
        end
    end

    -- Financial Journal Table
    local journal = FG.Ledger and FG.Ledger:GetJournal() or {}
    local jTotal = #journal
    local jMax = math.max(0, jTotal - BANK_JRN_VISIBLE)
    self.bankJrnOffset = math.max(0, math.min(jMax, self.bankJrnOffset or 0))
    self.bankJrnTable:SetEmptyShown(jTotal == 0)
    self.bankJrnTable:UpdateScroll(self.bankJrnOffset, jTotal)

    local typeTones = {
        DEPOSIT = "emerald", CASHOUT = "gold", WIN = "emerald", BET = "neutral",
        RAKE = "gold", REFUND = "azure", ADJUST = "azure", DEBT = "crimson",
    }
    for i = 1, BANK_JRN_VISIBLE do
        local row = self.bankJrnTable.rows[i]
        local j = journal[self.bankJrnOffset + i]
        if j then
            row:SetTone(nil)
            local tsStr = (date and j.ts and j.ts > 0) and date("%H:%M", j.ts) or "--:--"
            row.timeTxt:SetText(tsStr)
            local tKey = j.type or "TX"
            row.typeChip:SetTone(typeTones[tKey] or "neutral")
            row.typeChip:SetText(tKey)
            local who = (j.counterparty and j.counterparty ~= "") and FG:ShortName(j.counterparty) or "-"
            row.whoTxt:SetText(who)
            row.amtTxt:SetText(FG:FormatMoneyUI(j.copper or 0, true, 11))
            row.noteTxt:SetText(j.note or "")
            row._tooltipTitle = tKey .. " · " .. who
            row._tooltipBody = (j.note or "") .. " (" .. FG:FormatMoneyPlain(j.copper or 0, true) .. ")"
            row:Show()
        else
            row:Hide()
        end
    end
end

---------------------------------------------------------------------
-- Playing Card Renderer (Ivory Face + Circle-Masked Suits + Lattice Back)
---------------------------------------------------------------------
function UI:RenderPlayingCard(card, code)
    local T = FG.Theme
    if not card then return end
    if not code then card:Hide(); return end
    card:Show()
    card.suitA:Hide(); card.suitB:Hide(); card.suitC:Hide(); card.suitD:Hide(); card.suitStem:Hide()
    card.backBorder:SetShown(false)
    card.backDiamond:Hide()

    if code == "??" then
        T:Gradient(card._fill, "VERTICAL", T.C.backBot, T.C.backTop)
        card._border:SetColor({ T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.55 })
        card.backBorder:SetShown(true)
        card.backDiamond:Show()
        card.cornerRank:SetText("")
        return
    end

    T:Gradient(card._fill, "VERTICAL", T.C.cardBot, T.C.cardTop)
    card._border:SetColor({ 0, 0, 0, 0.45 })

    local rank = string.sub(code, 1, #code - 1)
    local suit = string.sub(code, #code)
    local isRed = (suit == "H" or suit == "D")
    local col = isRed and T.C.cardRed or T.C.cardInk

    card.cornerRank:SetTextColor(col[1], col[2], col[3], 1)
    card.cornerRank:SetText(rank)

    local scale = (card._sizeKey == "S") and 0.58 or ((card._sizeKey == "M") and 0.84 or 1.0)
    local cy = (card._sizeKey == "S") and -4 or -5
    local function Paint(tex, w, h, ox, oy, rot)
        tex:SetSize(math.max(2, math.floor(w * scale + 0.5)), math.max(2, math.floor(h * scale + 0.5)))
        tex:ClearAllPoints()
        tex:SetPoint("CENTER", card, "CENTER", math.floor(ox * scale), math.floor((oy + cy) * scale))
        tex:SetVertexColor(col[1], col[2], col[3], 1)
        if T.HAS.rotate and tex.SetRotation then tex:SetRotation(rot or 0) end
        tex:Show()
    end

    if suit == "D" then
        Paint(card.suitA, 12, 12, 0, 0, math.pi / 4)
    elseif suit == "H" then
        Paint(card.suitA, 10, 10, 0, -2, math.pi / 4)
        Paint(card.suitB, 8, 8, -4, 2, 0)
        Paint(card.suitC, 8, 8, 4, 2, 0)
    elseif suit == "S" then
        Paint(card.suitA, 10, 10, 0, 2, math.pi / 4)
        Paint(card.suitB, 7, 7, -4, -1, 0)
        Paint(card.suitC, 7, 7, 4, -1, 0)
        Paint(card.suitStem, 3, 8, 0, -6, 0)
    else
        Paint(card.suitB, 8, 8, 0, 4, 0)
        Paint(card.suitC, 8, 8, -4, -1, 0)
        Paint(card.suitD, 8, 8, 4, -1, 0)
        Paint(card.suitStem, 3, 8, 0, -6, 0)
    end
end

function UI:LayoutCardFan(cards, count, centerFrame, anchorY, cardW, step, parentFrame)
    local p = parentFrame or centerFrame
    local totalW = (count > 0) and (cardW + (count - 1) * step) or 0
    local startX = -math.floor(totalW / 2)
    for i = 1, count do
        cards[i]:ClearAllPoints()
        cards[i]:SetPoint("TOPLEFT", p, "TOP", startX + (i - 1) * step, anchorY)
        cards[i]:SetFrameLevel(p:GetFrameLevel() + i + 1)
    end
    return totalW
end

---------------------------------------------------------------------
-- Animations: Slots, Dice, Celebration, 3D Battle Arena
---------------------------------------------------------------------
function UI:RenderSlotReels(r1, r2, r3, isFinal)
    local T = FG.Theme
    local ids = { r1, r2, r3 }
    local isTriple = isFinal and (r1 == r2 and r2 == r3)
    local anyPair = isFinal and (r1 == r2 or r1 == r3 or r2 == r3)

    if self.slotWindow then
        self.slotWindow._border:SetColor(isTriple and T.C.gold or { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.45 })
        self.slotWindow._glow:SetShown(isTriple, true)
    end

    for i = 1, 3 do
        local sym = FG.Games.SLOT_SYMBOLS[ids[i]] or FG.Games.SLOT_SYMBOLS[1]
        local rb = self.slotReelBoxes[i]
        if rb then
            if rb.icon and sym.icon then rb.icon:SetTexture(sym.icon) end
            rb.text:SetText(string.upper(sym.label or ""))
            local match = isFinal and ((i == 1 and (r1 == r2 or r1 == r3)) or (i == 2 and (r2 == r1 or r2 == r3)) or (i == 3 and (r3 == r1 or r3 == r2)))
            if isTriple then
                rb._border:SetColor(T.C.gold)
                rb._border:SetThickness(2)
                rb._glow:SetColor(T.C.gold, 0.35)
                rb._glow:Show(true)
            elseif match then
                rb._border:SetColor(T.C.emerald)
                rb._border:SetThickness(2)
                rb._glow:SetColor(T.C.emerald, 0.30)
                rb._glow:Show(false)
            else
                rb._border:SetColor({ 1, 1, 1, 0.12 })
                rb._border:SetThickness(1)
                rb._glow:Hide()
            end
        end
    end

    -- Highlight winning paytable cell
    if self.slotPayPair then
        self.slotPayPair._border:SetColor((anyPair and not isTriple) and T.C.emerald or T.C.line1)
    end
    for i = 1, 6 do
        local cell = self.slotPayCells and self.slotPayCells[i]
        if cell then
            cell._border:SetColor((isTriple and r1 == i) and T.C.emerald or T.C.line1)
        end
    end
end

function UI:PlaySlotAnimation(playerName)
    local p = FG.Games:GetPlayerEntry(playerName)
    if not p or #(p.reels or {}) < 3 then return end
    local target = { p.reels[1], p.reels[2], p.reels[3] }
    self._lastSlotPlayer = p.name

    if self.slotLastChip then
        self.slotLastChip:SetTone("azure")
        self.slotLastChip:SetText(FG:ShortName(p.name) .. " SPINNING...")
    end

    if self.slotAnimTicker and self.slotAnimTicker.Cancel then self.slotAnimTicker:Cancel() end

    local ticks = 0
    local maxTicks = 12
    self.slotAnimTicker = FG:NewTicker(0.08, function()
        ticks = ticks + 1
        local d1 = (ticks >= 6) and target[1] or math.random(1, #FG.Games.SLOT_SYMBOLS)
        local d2 = (ticks >= 9) and target[2] or math.random(1, #FG.Games.SLOT_SYMBOLS)
        local d3 = (ticks >= maxTicks) and target[3] or math.random(1, #FG.Games.SLOT_SYMBOLS)
        FG:PlaySound((ticks == 6 or ticks == 9 or ticks == maxTicks) and "SLOT_LOCK" or "SLOT_TICK")
        self:RenderSlotReels(d1, d2, d3, ticks >= maxTicks)
        if ticks >= maxTicks then
            self.slotAnimTicker = nil
            local mult = p.mult or 0
            if FG:IsMe(p.name) then
                if mult >= 3 then
                    self:PlayEpicCelebration(
                        string.upper(p.resultText or "JACKPOT!"),
                        "You win " .. FG:FormatMoneyPlain(math.floor((p.bet or 0) * mult)) .. "!",
                        "MEGA"
                    )
                elseif mult >= 1.5 then
                    self:PlayEpicCelebration(
                        p.resultText or "PAIR WIN!",
                        "You win " .. FG:FormatMoneyPlain(math.floor((p.bet or 0) * mult)) .. "!",
                        "WIN"
                    )
                else
                    self:PlayEpicCelebration(
                        "NO MATCH (" .. FG:FormatMoneyPlain(-(p.bet or 0)) .. ")",
                        "Better luck on the next spin",
                        "LOSE"
                    )
                end
            end
            self:Refresh()
        end
    end, maxTicks)

    if not self.slotAnimTicker then
        self:RenderSlotReels(target[1], target[2], target[3], true)
    end
end

function UI:SetDieFace(dieFrame, faceNum, isRed)
    local T = FG.Theme
    if not dieFrame or not dieFrame.pips then return end
    local mask = DIE_FACES[faceNum] or DIE_FACES[1]
    local col = isRed and T.C.cardRed or T.C.cardInk
    for i = 1, 7 do
        local pip = dieFrame.pips[i]
        pip:SetVertexColor(col[1], col[2], col[3], 1)
        pip:SetShown(mask[i])
    end
end

function UI:PlayDiceAnimation(rollerName, finalRoll, maxRoll)
    local T = FG.Theme
    if not self.visualDie1 or not self.visualDie2 or not self.diceRollBox then return end
    if self.diceAnimTicker and self.diceAnimTicker.Cancel then
        self.diceAnimTicker:Cancel()
        self.diceAnimTicker = nil
    end

    self._lastDiceRoll = { player = rollerName, roll = finalRoll, max = maxRoll, sessionId = FG.Games.state and FG.Games.state.sessionId or 0 }
    FG:PlaySound("DICE_TICK")

    local who = FG:ShortName(rollerName or "?")
    local ceiling = math.max(1, tonumber(maxRoll) or 1000)
    local target = tonumber(finalRoll) or 1
    local ticks = 0
    local maxTicks = 13

    self.diceRollWhoTxt:SetText(who .. " rolling...")
    self.diceRollBox._glow:Hide()

    self.diceAnimTicker = FG:NewTicker(0.065, function()
        ticks = ticks + 1
        local done = (ticks >= maxTicks)
        local bounceY = done and 0 or (((ticks % 2 == 0) and 6 or -5))
        local bounceX = done and 0 or (((ticks % 3 == 0) and 4 or -3))

        self.visualDie1:ClearAllPoints()
        self.visualDie1:SetPoint("CENTER", self.diceRollBox, "CENTER", -168 + bounceX, bounceY)
        self.visualDie2:ClearAllPoints()
        self.visualDie2:SetPoint("CENTER", self.diceRollBox, "CENTER", 168 - bounceX, -bounceY)

        if done then
            local f1 = (target == 1) and 1 or ((target % 6) + 1)
            local f2 = (target == 1) and 1 or ((math.floor(target / 7) % 6) + 1)
            local isDeathOne = (target == 1 and FG.Games.state.game == FG.GAMES.DEATHROLL)
            self:SetDieFace(self.visualDie1, f1, isDeathOne)
            self:SetDieFace(self.visualDie2, f2, isDeathOne)
            FG:PlaySound(isDeathOne and "LOSE" or "DICE_STOP")
            local col = isDeathOne and T.C.crimsonText or T.C.goldText
            self.diceRollNumTxt:SetTextColor(col[1], col[2], col[3], 1)
            self.diceRollNumTxt:SetText(tostring(target))
            self.diceRollWhoTxt:SetText(who .. " · 1-" .. ceiling)
            self.diceRollBox._border:SetColor(isDeathOne and T.C.crimson or T.C.emerald)
            if isDeathOne then self.diceRollBox._glow:Show(false) end

            if FG.Games.state.game == FG.GAMES.DICE and target >= 800 and FG:IsMe(rollerName) then
                local tier = (target >= 900) and "MEGA" or "WIN"
                local hdr = (target >= 900) and ("MONSTER ROLL " .. target .. "!") or ("HIGH ROLL " .. target)
                self:PlayEpicCelebration(hdr, "You set the bar high!", tier)
            end
            self.diceAnimTicker = nil
        else
            if ticks % 3 == 0 then FG:PlaySound("DICE_TICK") end
            self:SetDieFace(self.visualDie1, math.random(1, 6), false)
            self:SetDieFace(self.visualDie2, math.random(1, 6), false)
            self.diceRollNumTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
            self.diceRollNumTxt:SetText(tostring(math.random(1, ceiling)))
        end
    end, maxTicks)
end

function UI:PlayEpicCelebration(titleText, subText, tier)
    local T = FG.Theme
    local epic = self.epicOverlay
    if not epic then return end
    if self.epicAnimTicker and self.epicAnimTicker.Cancel then
        self.epicAnimTicker:Cancel()
        self.epicAnimTicker = nil
    end

    local isMega    = (tier == "MEGA")
    local isWin     = (tier == "WIN")
    local isLose    = (tier == "LOSE")
    local isNeutral = (tier == "NEUTRAL")

    if isMega then
        FG:PlaySound("JACKPOT")
    elseif isWin then
        FG:PlaySound("WIN")
    elseif isLose then
        FG:PlaySound("LOSE")
    else
        FG:PlaySound("STAND")
    end

    local accent = isMega and T.C.gold or (isWin and T.C.emerald or (isLose and T.C.crimson or T.C.azure))
    local txtCol = isMega and T.C.goldText or (isWin and T.C.emeraldText or (isLose and T.C.crimsonText or T.C.text))
    epic.banner.title:SetTextColor(txtCol[1], txtCol[2], txtCol[3], 1)
    epic.banner.title:SetText(titleText or "ROUND COMPLETE")
    epic.banner.sub:SetText(subText or "")
    epic.banner._border:SetColor(accent)
    epic.banner._topBar:SetVertexColor(accent[1], accent[2], accent[3], 1)
    epic.banner._glow:SetColor(accent, isLose and 0.22 or (isNeutral and 0.14 or 0.35))
    epic.banner._glow:Show(false)

    -- Only burst celebratory coins/crowns when YOU actually won!
    local count = isMega and #epic.particles or (isWin and 12 or 0)
    for i = 1, #epic.particles do
        local pt = epic.particles[i]
        if i <= count then
            local angle = ((i - 1) / count) * math.pi * 2 + (math.random() * 0.4 - 0.2)
            local speed = (isMega and 5.2 or 4.0) + math.random() * 4.2
            pt.x, pt.y = 0, 8
            pt.vx = math.cos(angle) * speed * 1.45
            pt.vy = math.sin(angle) * speed + 2.6
            pt.rot = math.random() * 6.28
            pt.vrot = (math.random() - 0.5) * 0.35
            pt.tex:ClearAllPoints()
            pt.tex:SetPoint("CENTER", epic, "CENTER", 0, 8)
            pt.tex:SetAlpha(1)
            pt.tex:Show()
        else
            pt.tex:Hide()
        end
    end

    epic:SetAlpha(1)
    epic:Show()

    local tick = 0
    local maxTicks = isMega and 52 or (isWin and 42 or 46)
    self.epicAnimTicker = FG:NewTicker(0.038, function()
        tick = tick + 1
        local progress = tick / maxTicks
        if self.stageCard and self.stageCard._border then
            if tick >= maxTicks then
                self.stageCard._border:SetColor(T.C.line2)
            elseif isLose then
                self.stageCard._border:SetColor({ T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.75 })
            elseif isNeutral then
                self.stageCard._border:SetColor(T.C.line3)
            elseif tick % 4 < 2 then
                self.stageCard._border:SetColor(T.C.gold)
            else
                self.stageCard._border:SetColor(isMega and T.C.violet or T.C.emerald)
            end
        end
        for i = 1, count do
            local pt = epic.particles[i]
            pt.x = pt.x + pt.vx
            pt.y = pt.y + pt.vy
            pt.vy = pt.vy - 0.24
            pt.rot = pt.rot + pt.vrot
            pt.tex:ClearAllPoints()
            pt.tex:SetPoint("CENTER", epic, "CENTER", pt.x, pt.y)
            if T.HAS.rotate and pt.tex.SetRotation then pt.tex:SetRotation(pt.rot) end
            if progress > 0.65 then
                pt.tex:SetAlpha(math.max(0, 1 - (progress - 0.65) / 0.35))
            end
        end
        if progress > 0.72 then
            epic:SetAlpha(math.max(0, 1 - (progress - 0.72) / 0.28))
        end
        if tick >= maxTicks then
            epic:Hide()
            self.epicAnimTicker = nil
        end
    end, maxTicks)
end

function UI:TriggerRoundSettledCelebration(st)
    if not st or not st.players then return end
    local potTxt = FG:FormatMoneyPlain(st.potCopper or 0)
    local me = FG.Games:GetMyPlayerEntry()
    local myNet = me and (me.net or 0) or nil
    local iWon  = (myNet ~= nil and myNet > 0)
    local iLost = (myNet ~= nil and myNet < 0)

    local function ShowPersonalOutcome(winTitle, winSub, loseTitle, winnerSummary, megaWin)
        if iWon then
            self:PlayEpicCelebration(winTitle, winSub, megaWin and "MEGA" or "WIN")
        elseif iLost then
            self:PlayEpicCelebration(loseTitle .. " (" .. FG:FormatMoneyPlain(myNet) .. ")", winnerSummary, "LOSE")
        else
            self:PlayEpicCelebration(me and "PUSH" or "ROUND COMPLETE", winnerSummary, "NEUTRAL")
        end
    end

    if st.game == FG.GAMES.DEATHROLL then
        local winners = {}
        for i = 1, #st.players do
            if st.players[i].status == "DONE" then table.insert(winners, FG:ShortName(st.players[i].name)) end
        end
        local wStr = (#winners > 1)
            and (table.concat(winners, " & ") .. " split the " .. potTxt .. " pot")
            or ((winners[1] or "Winner") .. " wins the " .. potTxt .. " pot")
        ShowPersonalOutcome(
            (#winners > 1) and "YOU SURVIVED!" or "LAST MAN STANDING!",
            "You win " .. FG:FormatMoneyPlain(myNet or 0, true) .. " · " .. wStr,
            "YOU ROLLED A 1",
            wStr,
            true
        )
    elseif st.game == FG.GAMES.BATTLE and st.battle then
        local m = FG.Games:GetBattleMatchup(st.battle.matchupId)
        local wf = (st.battle.winnerSide == 2) and m.f2 or m.f1
        local wStr = wf.name .. " wins — backers take " .. potTxt
        ShowPersonalOutcome(
            string.upper(wf.name) .. " WINS!",
            "You win " .. FG:FormatMoneyPlain(myNet or 0, true) .. " (" .. potTxt .. " pot)",
            "YOUR CHAMPION FELL",
            wStr,
            true
        )
    elseif st.game == FG.GAMES.RACE and st.race then
        local seats = FG.Games:GetSeatPlayers(false)
        local wp = seats[st.race.winnerIdx or 1]
        local wmName = (wp and wp.mountName and wp.mountName ~= "") and wp.mountName or "Winner"
        local wOwner = wp and FG:ShortName(wp.name) or "Winner"
        local wStr = "\"" .. wmName .. "\" (" .. wOwner .. ") takes " .. potTxt
        local winHdr = (me and me.role == "RAIL") and "TRACKSIDE WIN!" or "DERBY WINNER!"
        ShowPersonalOutcome(
            winHdr,
            "\"" .. wmName .. "\" paid " .. FG:FormatMoneyPlain(myNet or 0, true) .. " (" .. potTxt .. " pot)",
            (me and me.role == "RAIL") and "YOUR PICK LOST" or "OUTRUN AT THE WIRE",
            wStr,
            true
        )
    elseif st.game == FG.GAMES.DICE then
        local winners = {}
        for i = 1, #st.players do
            if (st.players[i].net or 0) > 0 then
                table.insert(winners, FG:ShortName(st.players[i].name) .. " (" .. (st.players[i].roll or 0) .. ")")
            end
        end
        local wStr = (#winners > 0) and (table.concat(winners, " & ") .. " wins " .. potTxt) or "Round complete"
        ShowPersonalOutcome(
            "HIGH ROLL WIN!",
            "You win " .. FG:FormatMoneyPlain(myNet or 0, true) .. " (" .. potTxt .. " pot)",
            "YOU LOST",
            wStr,
            true
        )
    elseif st.game == FG.GAMES.POKER then
        local winners, bestLabel = {}, ""
        for i = 1, #st.players do
            if (st.players[i].net or 0) > 0 then
                table.insert(winners, FG:ShortName(st.players[i].name))
                bestLabel = st.players[i].resultText or ""
            end
        end
        local wStr = (#winners > 0)
            and (table.concat(winners, " & ") .. " wins " .. potTxt .. (bestLabel ~= "" and (" · " .. bestLabel) or ""))
            or "Hand complete"
        ShowPersonalOutcome(
            "YOU WIN THE POT!",
            FG:FormatMoneyPlain(myNet or 0, true) .. (bestLabel ~= "" and (" · " .. bestLabel) or ""),
            (me and me.status == "FOLD") and "FOLDED" or "YOU LOST THE HAND",
            wStr,
            true
        )
    elseif st.game == FG.GAMES.BLACKJACK then
        if me then
            if me.resultText and me.resultText:find("BLACKJACK", 1, true) and iWon then
                self:PlayEpicCelebration("BLACKJACK!", "Natural 21 · You win " .. FG:FormatMoneyPlain(me.net, true), "MEGA")
            elseif iWon then
                self:PlayEpicCelebration("BLACKJACK WIN!", (me.resultText or "WIN") .. " · " .. FG:FormatMoneyPlain(me.net, true), "WIN")
            elseif iLost then
                self:PlayEpicCelebration("DEALER WINS (" .. FG:FormatMoneyPlain(me.net) .. ")", me.resultText or "House takes your wager", "LOSE")
            else
                self:PlayEpicCelebration("PUSH", "Wager returned to your stack", "NEUTRAL")
            end
        elseif FG.Games:IsHost() then
            local hNet = FG.Games:GetHouseNetCopper()
            if hNet > 0 then
                self:PlayEpicCelebration("HOUSE WINS!", "Dealer profit: " .. FG:FormatMoneyPlain(hNet, true), "WIN")
            elseif hNet < 0 then
                self:PlayEpicCelebration("HOUSE LOST (" .. FG:FormatMoneyPlain(hNet) .. ")", "Players beat the dealer this round", "LOSE")
            else
                self:PlayEpicCelebration("EVEN ROUND", "House broke even", "NEUTRAL")
            end
        end
    end
end

-- 3D Battle Model Loading (Visibility-Guarded + Permanent OnModelLoaded + Safe Fallback)
function UI:ApplyChampionModel(mdl, fighter, facingRad, fallbackIcon)
    if not mdl or not fighter then return false end
    if fallbackIcon then
        fallbackIcon:SetTexture(fighter.icon)
        fallbackIcon:Show()
    end
    if mdl.IsVisible and not mdl:IsVisible() then return false end

    if mdl.SetKeepModelOnHide then pcall(mdl.SetKeepModelOnHide, mdl, true) end
    if mdl.ClearModel then mdl:ClearModel() end

    local function ApplyCameraAndPose(targetMdl)
        local m = targetMdl or mdl
        if not m then return end
        if m.SetPortraitZoom then m:SetPortraitZoom(0) end
        if m.SetPosition then m:SetPosition(fighter.posX or 0, fighter.posY or 0, (fighter.posZ or 0) - 0.04) end
        if m.SetCamDistanceScale then m:SetCamDistanceScale((fighter.camScale or 1.0) + 0.14) end
        if m.RefreshCamera then m:RefreshCamera() end
        if m.SetFacing then m:SetFacing(facingRad) end
        if m.SetAnimation then m:SetAnimation(fighter.idleAnim or ANIM_READY) end
    end

    mdl._fgRequestedDisplayId = fighter.displayId
    mdl._fgIdleAnim = fighter.idleAnim or ANIM_READY
    mdl._fgDead = false
    mdl._fgCorpseLocked = false
    if mdl.SetPaused then pcall(mdl.SetPaused, mdl, false) end
    mdl._fgApplyPose = ApplyCameraAndPose

    if mdl.SetScript then
        pcall(mdl.SetScript, mdl, "OnModelLoaded", function(selfMdl)
            if selfMdl._fgApplyPose then selfMdl._fgApplyPose(selfMdl) end
            if fallbackIcon then fallbackIcon:Hide() end
        end)
        pcall(mdl.SetScript, mdl, "OnAnimFinished", function(selfMdl)
            if selfMdl._fgDead then
                UI:LockChampionCorpse(selfMdl)
            elseif selfMdl.SetAnimation then
                selfMdl:SetAnimation(selfMdl._fgIdleAnim or ANIM_READY)
            end
        end)
    end

    if fighter.displayId and mdl.SetDisplayInfo then
        mdl:SetDisplayInfo(fighter.displayId)
    end
    ApplyCameraAndPose(mdl)

    local reqId = fighter.displayId
    FG:After(0.35, function()
        if not mdl or mdl._fgRequestedDisplayId ~= reqId then return end
        if mdl.IsVisible and not mdl:IsVisible() then return end
        local loadedId = mdl.GetDisplayInfo and mdl:GetDisplayInfo() or nil
        if loadedId and loadedId > 0 then
            if fallbackIcon then fallbackIcon:Hide() end
        elseif loadedId == 0 then
            if mdl.SetDisplayInfo then mdl:SetDisplayInfo(reqId) end
            ApplyCameraAndPose(mdl)
            FG:After(0.45, function()
                if not mdl or mdl._fgRequestedDisplayId ~= reqId then return end
                local secondId = mdl.GetDisplayInfo and mdl:GetDisplayInfo() or 0
                if fallbackIcon then fallbackIcon:SetShown(secondId == 0) end
            end)
        else
            -- Client without GetDisplayInfo: hide fallback after set
            if fallbackIcon then fallbackIcon:Hide() end
        end
    end)
    return true
end

function UI:HideSpellModel(mdl)
    if not mdl then return end
    mdl._fgSpellFile = nil
    if mdl.ClearModel then pcall(mdl.ClearModel, mdl) end
    mdl:Hide()
end

function UI:ShowSpellModel(mdl, fileId, x, y, facingRad, camScale, posZ)
    if not mdl or not fileId or not self.battleArena then return false end
    mdl:ClearAllPoints()
    mdl:SetPoint("CENTER", self.battleArena, "CENTER", x or 0, y or -6)
    mdl:Show() -- Must be visible BEFORE calling SetModel on Classic 1.15/Forever!
    if mdl.ClearModel then pcall(mdl.ClearModel, mdl) end

    local function ApplySpellCam(m)
        if not m then return end
        if m.SetPortraitZoom then pcall(m.SetPortraitZoom, m, 0) end
        if m.SetPosition then pcall(m.SetPosition, m, 0, 0, posZ or 0) end
        if m.SetCamDistanceScale then pcall(m.SetCamDistanceScale, m, camScale or 1.25) end
        if m.RefreshCamera then pcall(m.RefreshCamera, m) end
        if m.SetFacing then pcall(m.SetFacing, m, facingRad or 0) end
        if m.SetAnimation then pcall(m.SetAnimation, m, 0) end
    end

    mdl._fgSpellFile = fileId
    mdl._fgSpellCam = ApplySpellCam
    if mdl.SetScript then
        pcall(mdl.SetScript, mdl, "OnModelLoaded", function(selfMdl)
            if selfMdl._fgSpellCam then selfMdl._fgSpellCam(selfMdl) end
        end)
    end
    if mdl.SetModel then
        pcall(mdl.SetModel, mdl, fileId)
    end
    ApplySpellCam(mdl)
    return true
end

function UI:LockChampionCorpse(mdl)
    if not mdl or not mdl._fgDead or mdl._fgCorpseLocked then return end
    mdl._fgCorpseLocked = true
    if mdl.FreezeAnimation then
        pcall(mdl.FreezeAnimation, mdl, ANIM_DEATH, 0, -1)
    elseif mdl.SetSequenceTime then
        pcall(mdl.SetSequenceTime, mdl, ANIM_DEATH, 10000)
    end
    if mdl.SetPaused then
        pcall(mdl.SetPaused, mdl, true)
    end
end

function UI:SyncBattleLayers(atkSide)
    if not self.battleArena then return end
    local base = self.battleArena:GetFrameLevel() or 1
    local m1 = self.battleBox1 and self.battleBox1.model
    local m2 = self.battleBox2 and self.battleBox2.model
    if m1 then m1:SetFrameLevel(base + ((atkSide == 1) and 2 or 1)) end
    if m2 then m2:SetFrameLevel(base + ((atkSide == 2) and 2 or 1)) end
    if self.battleCastMdl then self.battleCastMdl:SetFrameLevel(base + 4) end
    if self.battleProjMdl then self.battleProjMdl:SetFrameLevel(base + 5) end
    if self.battleImpactMdl then self.battleImpactMdl:SetFrameLevel(base + 6) end
    if self.battleOverlay then self.battleOverlay:SetFrameLevel(base + 14) end
    if self.battleImpact then self.battleImpact:SetFrameLevel(base + 16) end
    if self.battleProj then self.battleProj:SetFrameLevel(base + 17) end
    if self.battleDmgFrame then self.battleDmgFrame:SetFrameLevel(base + 24) end
end

function UI:ResetBattleFX()
    local T = FG.Theme
    if self._battleFxTicker and self._battleFxTicker.Cancel then
        self._battleFxTicker:Cancel()
        self._battleFxTicker = nil
    end
    local boxes = { self.battleBox1, self.battleBox2 }
    for i = 1, 2 do
        local b = boxes[i]
        if b then
            if b.model and self.battleArena then
                b.model:ClearAllPoints()
                b.model:SetPoint("CENTER", self.battleArena, "CENTER", b.baseX or ((i == 1) and -104 or 104), b.baseY or 0)
            end
            if b.castPill then
                b.castPill:SetAlpha(1)
                b.castPill:Hide()
            end
            if b.dmgTxt and self.battleDmgFrame then
                b.dmgTxt:ClearAllPoints()
                b.dmgTxt:SetPoint("CENTER", self.battleDmgFrame, "CENTER", b.baseX or ((i == 1) and -104 or 104), 24)
                b.dmgTxt:SetAlpha(1)
            end
        end
    end
    self:SyncBattleLayers(nil)
    self:HideSpellModel(self.battleCastMdl)
    self:HideSpellModel(self.battleProjMdl)
    self:HideSpellModel(self.battleImpactMdl)
    if self.battleProj then self.battleProj:Hide() end
    if self.battleImpact then self.battleImpact:Hide() end
    if self.battleArena then
        self.battleArena._border:SetColor(T.C.line2)
        self.battleArena._glow:Hide()
    end
end

function UI:LoadBattleModels(matchupId)
    self:ResetBattleFX()
    local m = FG.Games:GetBattleMatchup(matchupId)
    local ok1 = self.battleBox1 and self:ApplyChampionModel(self.battleBox1.model, m.f1, 0.88, self.battleBox1.fallbackIcon)
    local ok2 = self.battleBox2 and self:ApplyChampionModel(self.battleBox2.model, m.f2, -0.88, self.battleBox2.fallbackIcon)
    self._battleNames = { m.f1.name, m.f2.name }
    return (ok1 and ok2)
end

function UI:TriggerModelAnim(box, animId)
    local mdl = box and box.model
    if not mdl or not mdl.SetAnimation or not animId then return end
    mdl._fgAnimToken = (mdl._fgAnimToken or 0) + 1
    local tok = mdl._fgAnimToken
    local idleAnim = mdl._fgIdleAnim or ANIM_READY

    if animId == ANIM_DEATH or animId == ANIM_DEAD then
        mdl._fgDead = true
        mdl._fgCorpseLocked = false
        if mdl.SetPaused then pcall(mdl.SetPaused, mdl, false) end
        mdl:SetAnimation(ANIM_DEATH)
        -- Fallback lock in case a model doesn't fire OnAnimFinished on death
        FG:After(1.10, function()
            if mdl and mdl._fgAnimToken == tok and mdl._fgDead then
                self:LockChampionCorpse(mdl)
            end
        end)
        return
    end

    mdl._fgDead = false
    mdl._fgCorpseLocked = false
    if mdl.SetPaused then pcall(mdl.SetPaused, mdl, false) end
    mdl:SetAnimation(animId)

    -- Belt-and-suspenders fallback: always return to combat-ready idle stance so models NEVER freeze mid-swing!
    if animId ~= idleAnim and animId ~= ANIM_STAND and animId ~= ANIM_READY and animId ~= ANIM_CHEER then
        local resetDelay = (animId == ANIM_WOUND or animId == ANIM_CRIT) and 0.55 or 0.78
        FG:After(resetDelay, function()
            if mdl and mdl._fgAnimToken == tok and not mdl._fgDead and mdl.SetAnimation then
                mdl:SetAnimation(idleAnim)
            end
        end)
    end
end

function UI:RenderBattleFrame(matchupId, hp1, hp2, logLine, winnerSide, dmg1, dmg2, exStr, syncGhost)
    local T = FG.Theme
    local G = FG.Games
    local st = G.state
    local m = G:GetBattleMatchup(matchupId)
    local me = G:GetMyPlayerEntry()
    local c1, c2 = 0, 0
    for _, pl in ipairs(st and st.players or {}) do
        if pl.side == 2 then c2 = c2 + 1 else c1 = c1 + 1 end
    end

    local function UpdateBox(box, fighter, hp, dmg, isWin, isLose, backers, isMySide)
        if not box then return end
        box.icon:SetTexture(fighter.icon)
        box.nameTxt:SetText(fighter.color .. fighter.name .. "|r")
        local h = (hp ~= nil) and hp or 100
        box._lastHP = h
        box.hpBar:SetValue(h)
        if syncGhost and box.hpGhost then box.hpGhost:SetValue(h) end
        box.hpTxt:SetText((h <= 0) and (T:Hex("crimson") .. "KO|r") or (h .. "/100"))
        if dmg ~= nil then box.dmgTxt:SetText(dmg) end
        box.backChip:SetText(backers .. (backers == 1 and " BACKER" or " BACKERS"))
        box.sideChip:SetShown(isMySide)
        box.infoCol:SetAlpha(isLose and 0.52 or 1.0)

        if isWin then
            if box.iconBox and box.iconBox._border then box.iconBox._border:SetColor(T.C.emerald) end
            box.resChip:SetTone("solidGold")
            box.resChip:SetText("WINNER")
            box.resChip:Show()
        elseif isLose then
            if box.iconBox and box.iconBox._border then box.iconBox._border:SetColor({ T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.40 }) end
            box.resChip:SetTone("crimson")
            box.resChip:SetText("KO")
            box.resChip:Show()
        else
            if box.iconBox and box.iconBox._border then box.iconBox._border:SetColor({ box._sideCol[1], box._sideCol[2], box._sideCol[3], 0.75 }) end
            box.resChip:Hide()
        end
    end

    UpdateBox(self.battleBox1, m.f1, hp1, dmg1, winnerSide == 1, winnerSide == 2, c1, me and me.side == 1)
    UpdateBox(self.battleBox2, m.f2, hp2, dmg2, winnerSide == 2, winnerSide == 1, c2, me and me.side == 2)

    if self.battleArena and winnerSide then
        self.battleArena._border:SetColor(T.C.emerald)
        self.battleArena._glow:SetColor(T.C.emerald)
        self.battleArena._glow:Show(false)
    end

    if self.battleExTxt and exStr then self.battleExTxt:SetText(exStr) end
    if self.battleLogTxt and logLine then self.battleLogTxt:SetText(logLine) end
end

function UI:PlayBattleAnimation(battle)
    local T = FG.Theme
    if not battle or not battle.steps then return end
    if self.battleAnimTicker and self.battleAnimTicker.Cancel then
        self.battleAnimTicker:Cancel()
        self.battleAnimTicker = nil
    end
    self._battleRunId = (self._battleRunId or 0) + 1
    self._battlePendingStart = true
    local runId = self._battleRunId
    self:ResetBattleFX()

    local m = FG.Games:GetBattleMatchup(battle.matchupId)
    local steps = battle.steps
    if self.stageBattle then self.stageBattle:Show() end
    self._loadedBattleSession = FG.Games.state and FG.Games.state.sessionId or 0
    self:LoadBattleModels(battle.matchupId)

    self:RenderBattleFrame(battle.matchupId, 100, 100, T:Hex("gold") .. m.f1.name .. " vs " .. m.f2.name .. " — Champions square off!|r", nil, "", "", "READY", true)

    local idx = 0
    local prevHP = { 100, 100 }

    local function RunNextExchange()
        if self._battleRunId ~= runId then return end
        idx = idx + 1
        local step = steps[idx]
        if not step then self.battleAnimTicker = nil; return end

        self:ResetBattleFX()

        local atkSide = (step.attacker == 2) and 2 or 1
        local defSide = 3 - atkSide
        local dir = (atkSide == 1) and 1 or -1
        local atk = (atkSide == 1) and m.f1 or m.f2
        local def = (atkSide == 1) and m.f2 or m.f1
        local atkBox = (atkSide == 1) and self.battleBox1 or self.battleBox2
        local defBox = (atkSide == 1) and self.battleBox2 or self.battleBox1
        local abilities = atk.abilities or {}
        local ab = abilities[step.ab or 1] or abilities[1] or {
            name = "Strike", icon = atk.icon, kind = "MELEE", anim = ANIM_ATTACK, color = T.C.gold, verb = "strikes",
        }
        local abCol = ab.color or T.C.gold
        local isCrit = (step.crit == 1)
        local isParry = (step.dmg == 0)
        local isFinal = (idx >= #steps)
        local iconTag = string.format("|T%s:15:15:0:0:64:64:4:60:4:60|t ", ab.icon or atk.icon)

        local atkBaseX = atkBox and atkBox.baseX or (-104 * dir)
        local atkBaseY = atkBox and atkBox.baseY or 0
        local defBaseX = defBox and defBox.baseX or (104 * dir)
        local defBaseY = defBox and defBox.baseY or 0

        -- Place attacking champion IN FRONT of defender & keep damage numbers strictly on top!
        self:SyncBattleLayers(atkSide)

        -- Show floating Ability Cast Pill over attacker
        if atkBox and atkBox.castPill then
            local cp = atkBox.castPill
            cp.icon:SetTexture(ab.icon or atk.icon)
            cp.text:SetText((isCrit and (T:Hex("gold") .. string.upper(ab.name) .. "!|r")) or (T:Hex("text") .. ab.name .. "|r"))
            local pw = math.min(188, math.max(96, (cp.text:GetStringWidth() or 70) + 34))
            cp:SetWidth(pw)
            cp._border:SetColor(isCrit and T.C.gold or { abCol[1], abCol[2], abCol[3], 0.85 })
            cp:SetAlpha(1)
            cp:Show()
        end

        -- Trigger attacker animation, 3D precast aura, & cast audio
        local castAnim = ab.anim or ((ab.kind == "MELEE") and ANIM_ATTACK or ANIM_SPELL_CAST)
        self:TriggerModelAnim(atkBox, castAnim)
        if ab.castModel then
            self:ShowSpellModel(self.battleCastMdl, ab.castModel, atkBaseX, 0, dir > 0 and 0.4 or -0.4, 1.95, -0.04)
        end
        if ab.kind == "PROJECTILE" or ab.kind == "BURST" then
            FG:PlaySound("BATTLE_CAST")
        end

        -- Pre-impact cast log line
        local castAction = (ab.kind == "MELEE") and "charges with" or "casts"
        local castLine = string.format("%s%s%s|r %s %s%s|r...", iconTag, atk.color, atk.name, castAction, isCrit and T:Hex("gold") or T:Hex("text"), ab.name)
        if self.battleLogTxt then self.battleLogTxt:SetText(castLine) end
        if self.battleExTxt then self.battleExTxt:SetText("ROUND " .. idx .. "/" .. #steps) end

        -- Impact text & final combat log line
        local popText, line
        if isParry then
            popText = T:Hex("text2") .. "PARRY!|r"
            line = string.format("%s%s%s|r uses %s — %sPARRIED|r by %s%s|r!", iconTag, atk.color, atk.name, ab.name, T:Hex("muted"), def.color, def.name)
        elseif isCrit then
            popText = T:Hex("gold") .. "-" .. step.dmg .. " CRIT!|r"
            line = string.format("%s%s%s|r %s %s%s|r for %s-%d CRIT!|r", iconTag, atk.color, atk.name, ab.verb or "crits", def.color, def.name, T:Hex("gold"), step.dmg)
        else
            popText = T:Hex("crimson") .. "-" .. step.dmg .. "|r"
            line = string.format("%s%s%s|r %s %s%s|r for %s-%d|r", iconTag, atk.color, atk.name, ab.verb or "hits", def.color, def.name, T:Hex("crimson"), step.dmg)
        end

        local winSide = nil
        if isFinal then
            winSide = battle.winnerSide
            local wf = (winSide == 1) and m.f1 or m.f2
            line = line .. "  ·  " .. T:Hex("emerald") .. wf.name .. " WINS!|r"
        end

        local oldDefHP = prevHP[defSide]
        local newDefHP = (defSide == 1) and step.hp1 or step.hp2
        prevHP[1] = step.hp1
        prevHP[2] = step.hp2

        -- Slower, dramatic sub-frame animation (0.03s x 50 ticks = 1.50s inside 1.75s exchange!)
        local launchTick = (ab.kind == "PROJECTILE") and 6 or 4
        local impactTick = (ab.kind == "PROJECTILE") and 22 or ((ab.kind == "BURST") and 16 or 14)
        local totalTicks = 50
        local tick = 0
        local impacted = false
        local projSpawned = false

        local function FireImpact()
            if impacted then return end
            impacted = true

            self:HideSpellModel(self.battleCastMdl)
            self:HideSpellModel(self.battleProjMdl)
            if self.battleProj then self.battleProj:Hide() end

            if isParry then
                FG:PlaySound("BATTLE_PARRY")
            elseif isCrit then
                FG:PlaySound("BATTLE_CRIT")
                self:TriggerModelAnim(defBox, ANIM_CRIT)
            else
                FG:PlaySound("BATTLE_HIT")
                self:TriggerModelAnim(defBox, ANIM_WOUND)
            end

            -- Launch REAL 3D WoW spell impact/explosion .m2 directly on defender (generous camera margin = zero box cutoff!)
            if not isParry and ab.impactModel then
                self:ShowSpellModel(self.battleImpactMdl, ab.impactModel, defBaseX, 0, dir > 0 and math.pi or 0, (ab.impactScale or 1.25) * 1.45, -0.04)
            end

            -- Show additive starburst energy flash on defender (white parry glint if parried!)
            if self.battleImpact then
                local imp = self.battleImpact
                imp:ClearAllPoints()
                imp:SetPoint("CENTER", self.battleOverlay, "CENTER", defBaseX, -6)
                if isParry then
                    imp.outer:SetVertexColor(0.85, 0.92, 1.0, 0.72)
                    imp.ring:SetVertexColor(1, 1, 1, 0.40)
                    imp.inner:SetVertexColor(1, 1, 1, 0.95)
                    imp:SetSize(48, 48)
                else
                    imp.outer:SetVertexColor(abCol[1], abCol[2], abCol[3], isCrit and 0.88 or 0.68)
                    imp.ring:SetVertexColor(abCol[1], abCol[2], abCol[3], isCrit and 0.42 or 0.28)
                    imp.inner:SetVertexColor(1, isCrit and 0.96 or 0.92, isCrit and 0.78 or 0.88, 0.92)
                    imp:SetSize(isCrit and 78 or 58, isCrit and 78 or 58)
                end
                imp:SetAlpha(1)
                imp:Show()
            end

            -- Flash arena border on Crit / Burst
            if self.battleArena and (isCrit or ab.kind == "BURST") and not isParry then
                local fc = isCrit and T.C.gold or abCol
                self.battleArena._border:SetColor(fc)
                self.battleArena._glow:SetColor(fc)
                self.battleArena._glow:Show(false)
            end

            local dmg1 = (defSide == 1) and popText or ""
            local dmg2 = (defSide == 2) and popText or ""
            self:SyncBattleLayers(atkSide)
            self:RenderBattleFrame(battle.matchupId, step.hp1, step.hp2, line, winSide, dmg1, dmg2, "ROUND " .. idx .. "/" .. #steps, false)

            -- Hold white ghost bar at old HP briefly before smooth drain
            if defBox and defBox.hpGhost then
                defBox.hpGhost:SetValue(oldDefHP)
            end

            if isFinal then
                local winBox = (winSide == 1) and self.battleBox1 or self.battleBox2
                local loseBox = (winSide == 1) and self.battleBox2 or self.battleBox1
                self:TriggerModelAnim(winBox, ANIM_CHEER)
                if loseBox and loseBox.model then
                    self:TriggerModelAnim(loseBox, ANIM_DEATH)
                end
                self._finishedBattleSession = FG.Games.state and FG.Games.state.sessionId or 0
                self.battleAnimTicker = nil
            end
        end

        self._battleFxTicker = FG:NewTicker(0.03, function()
            if self._battleRunId ~= runId then return end
            tick = tick + 1

            -- 1. Pre-impact motion (Melee charge / 3D Spell missile flight / Burst channel)
            if ab.kind == "MELEE" then
                if tick >= launchTick and tick <= impactTick then
                    local t = (tick - launchTick) / math.max(1, impactTick - launchTick)
                    local ease = 1 - (1 - t) * (1 - t)
                    if atkBox and atkBox.model then
                        atkBox.model:ClearAllPoints()
                        atkBox.model:SetPoint("CENTER", self.battleArena, "CENTER", atkBaseX + dir * (78 * ease), atkBaseY)
                    end
                elseif tick > impactTick and tick <= impactTick + 14 then
                    local t = (tick - impactTick) / 14
                    local ease = 1 - t
                    if atkBox and atkBox.model then
                        atkBox.model:ClearAllPoints()
                        atkBox.model:SetPoint("CENTER", self.battleArena, "CENTER", atkBaseX + dir * (78 * ease * ease), atkBaseY)
                    end
                end
            elseif ab.kind == "PROJECTILE" then
                if tick >= launchTick and tick < impactTick then
                    local t = (tick - launchTick) / math.max(1, impactTick - launchTick)
                    local startX = atkBaseX + dir * 32
                    local endX = defBaseX - dir * 8
                    local px = startX + (endX - startX) * t
                    local py = -2 + math.sin(t * math.pi) * 10

                    -- Hide precast aura once missile launches
                    if not projSpawned then
                        projSpawned = true
                        self:HideSpellModel(self.battleCastMdl)
                        if ab.projModel then
                            self:ShowSpellModel(self.battleProjMdl, ab.projModel, px, py, dir > 0 and 0 or math.pi, (ab.projScale or 1.20) * 1.50, 0)
                        end
                    elseif self.battleProjMdl and self.battleProjMdl:IsShown() then
                        self.battleProjMdl:ClearAllPoints()
                        self.battleProjMdl:SetPoint("CENTER", self.battleArena, "CENTER", px, py)
                    end

                    -- Pure additive energy core + rotating starburst + wake trails (no icons!)
                    local proj = self.battleProj
                    if proj then
                        proj:ClearAllPoints()
                        proj:SetPoint("CENTER", self.battleOverlay, "CENTER", px, py)
                        proj.star:SetVertexColor(abCol[1], abCol[2], abCol[3], 0.85)
                        if proj.star.SetRotation then proj.star:SetRotation(tick * 0.28 * dir) end
                        proj.glow:SetVertexColor(abCol[1], abCol[2], abCol[3], 0.45)
                        proj.trail1:ClearAllPoints()
                        proj.trail1:SetPoint("CENTER", proj, "CENTER", -dir * 20, -2)
                        proj.trail1:SetVertexColor(abCol[1], abCol[2], abCol[3], 0.58)
                        proj.trail2:ClearAllPoints()
                        proj.trail2:SetPoint("CENTER", proj, "CENTER", -dir * 36, -3)
                        proj.trail2:SetVertexColor(abCol[1], abCol[2], abCol[3], 0.36)
                        proj.trail3:ClearAllPoints()
                        proj.trail3:SetPoint("CENTER", proj, "CENTER", -dir * 48, -4)
                        proj.trail3:SetVertexColor(abCol[1], abCol[2], abCol[3], 0.22)
                        proj:Show()
                    end
                elseif tick >= impactTick then
                    if self.battleProj then self.battleProj:Hide() end
                    if self.battleProjMdl and self.battleProjMdl:IsShown() then self:HideSpellModel(self.battleProjMdl) end
                end
            elseif ab.kind == "BURST" then
                if tick <= impactTick then
                    local t = tick / impactTick
                    if atkBox and atkBox.model then
                        atkBox.model:ClearAllPoints()
                        atkBox.model:SetPoint("CENTER", self.battleArena, "CENTER", atkBaseX + dir * (28 * t), atkBaseY)
                    end
                elseif tick <= impactTick + 12 then
                    local t = 1 - (tick - impactTick) / 12
                    if atkBox and atkBox.model then
                        atkBox.model:ClearAllPoints()
                        atkBox.model:SetPoint("CENTER", self.battleArena, "CENTER", atkBaseX + dir * (28 * t), atkBaseY)
                    end
                end
            end

            -- 2. Trigger Impact
            if tick == impactTick then
                FireImpact()
            end

            -- 3. Post-impact FX: Defender recoil, starburst expansion, floating damage pop, ghost HP drain
            if impacted then
                local pt = tick - impactTick

                -- Defender recoil & smooth recovery
                if defBox and defBox.model and pt <= 14 then
                    local rDist = isParry and 6 or (isCrit and 24 or 15)
                    local shake = (isCrit and pt <= 6) and (((pt % 2 == 0) and 4 or -4)) or 0
                    local rt = math.max(0, 1 - (pt / 14))
                    defBox.model:ClearAllPoints()
                    defBox.model:SetPoint("CENTER", self.battleArena, "CENTER", defBaseX + dir * (rDist * rt) + shake, defBaseY)
                end

                -- Additive starburst expansion & fade (14 ticks = 0.42s)
                if self.battleImpact and self.battleImpact:IsShown() then
                    if pt <= 14 then
                        local stp = pt / 14
                        local baseSz = isParry and 48 or (isCrit and 78 or 58)
                        local maxAdd = isParry and 28 or (isCrit and 72 or 48)
                        local sz = baseSz + maxAdd * stp
                        self.battleImpact:SetSize(sz, sz)
                        if self.battleImpact.ring then self.battleImpact.ring:SetSize(sz * 0.56, sz * 0.56) end
                        if self.battleImpact.inner then
                            self.battleImpact.inner:SetSize(sz * 0.44, sz * 0.44)
                            if self.battleImpact.inner.SetRotation then self.battleImpact.inner:SetRotation(-pt * 0.22) end
                        end
                        if self.battleImpact.outer and self.battleImpact.outer.SetRotation then
                            self.battleImpact.outer:SetRotation(pt * 0.16)
                        end
                        self.battleImpact:SetAlpha(math.max(0, 1 - stp))
                    else
                        self.battleImpact:Hide()
                    end
                end

                -- Let the 3D spell explosion .m2 play cleanly for ~0.78s (26 ticks) before clearing!
                if pt == 26 and self.battleImpactMdl and self.battleImpactMdl:IsShown() then
                    self:HideSpellModel(self.battleImpactMdl)
                end

                -- Floating damage text rises gently on top-most damage frame (ALWAYS in front of models!)
                if defBox and defBox.dmgTxt and self.battleDmgFrame then
                    local rise = math.min(26, pt * 1.1)
                    defBox.dmgTxt:ClearAllPoints()
                    defBox.dmgTxt:SetPoint("CENTER", self.battleDmgFrame, "CENTER", defBaseX, 24 + rise)
                end

                -- Damage Ghost HP bar smooth drain (starts 6 ticks after impact, takes 16 ticks)
                if defBox and defBox.hpGhost and pt >= 6 and pt <= 22 then
                    local gt = (pt - 6) / 16
                    local curGhost = oldDefHP + (newDefHP - oldDefHP) * gt
                    defBox.hpGhost:SetValue(curGhost)
                end

                -- Fade ability cast pill near end of exchange
                if atkBox and atkBox.castPill and pt >= 20 then
                    local fade = math.max(0, 1 - (pt - 20) / 8)
                    atkBox.castPill:SetAlpha(fade)
                end

                -- Clear arena hit flash if not final win
                if not isFinal and pt == 14 and self.battleArena then
                    self.battleArena._border:SetColor(T.C.line2)
                    self.battleArena._glow:Hide()
                end
            end

            if tick >= totalTicks then
                if defBox and defBox.hpGhost then defBox.hpGhost:SetValue(newDefHP) end
                if atkBox and atkBox.model then
                    atkBox.model:ClearAllPoints()
                    atkBox.model:SetPoint("CENTER", self.battleArena, "CENTER", atkBaseX, atkBaseY)
                end
                if defBox and defBox.model then
                    defBox.model:ClearAllPoints()
                    defBox.model:SetPoint("CENTER", self.battleArena, "CENTER", defBaseX, defBaseY)
                end
                if atkBox and atkBox.castPill then atkBox.castPill:Hide() end
                self:HideSpellModel(self.battleCastMdl)
                self:HideSpellModel(self.battleProjMdl)
                self:HideSpellModel(self.battleImpactMdl)
                if self.battleProj then self.battleProj:Hide() end
                if self.battleImpact then self.battleImpact:Hide() end
                self._battleFxTicker = nil
            end
        end, totalTicks)
    end

    -- Brief 0.55s opening face-off beat, then 1.75s per exchange!
    FG:After(0.55, function()
        self._battlePendingStart = false
        if self._battleRunId ~= runId then return end
        RunNextExchange()
        if #steps > 1 then
            self.battleAnimTicker = FG:NewTicker(1.75, function()
                RunNextExchange()
            end, #steps - 1)
        end
    end)
end

---------------------------------------------------------------------
-- Master Refresh
---------------------------------------------------------------------
function UI:Refresh()
    local T = FG.Theme
    if not self.frame or not self.frame:IsShown() then return end

    local inGroup = FG:IsInActiveGroup()
    local G = FG.Games
    local hasSession = inGroup and G and G:HasActiveSession()

    -- Header Mode / Sync Pill
    if FG.simMode then
        self.modePill:SetTone("violet")
        self.modePill:SetText(string.format("SIM · %d-MAN", FG.simSize or 4))
    elseif not inGroup then
        self.modePill:SetTone("neutral")
        self.modePill:SetText("SOLO")
    else
        local synced, total = FG.Comm:GetSyncedCount()
        local gtype = FG:GetGroupType()
        self.modePill:SetTone((synced == total) and "emerald" or "azure")
        self.modePill:SetText(string.format("%s · %d/%d", gtype, synced, total))
    end

    if self.soloSimSizeSeg and not inGroup then
        self.soloSimSizeSeg:SetSelected(FG.simSize or 4)
    end

    -- Header Sim Pill
    self.simBtn:SetVariant(FG.simMode and "violet" or "pill")
    self.simBtn:SetLabel(FG.simMode and "SIM ON" or "SIM")

    -- Header Nav Tabs
    if not hasSession then self.activeMainView = "TABLE" end
    self.tabTable:SetActive(self.activeMainView == "TABLE")
    self.tabBank:SetEnabledState(hasSession)
    self.tabBank:SetActive(hasSession and self.activeMainView == "BANK")
    local ledgerOpen = (FG.UI_Stats and FG.UI_Stats.frame and FG.UI_Stats.frame:IsShown()) and true or false
    self.tabLedger:SetActive(ledgerOpen)

    if hasSession then
        local amt = 0
        if G:IsHost() then
            amt = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
        else
            local me = G:GetMyPlayerEntry()
            amt = (me and me.bankCopper) or 0
        end
        if self.bankDot then
            self.bankDot:SetShown(amt > 0)
            local hasCashReq = G:IsHost() and G.cashoutRequests and next(G.cashoutRequests) ~= nil
            self.bankDot:SetPulse(hasCashReq)
        end
    else
        if self.bankDot then
            self.bankDot:SetPulse(false)
            self.bankDot:Hide()
        end
    end

    local showTable = hasSession and (self.activeMainView == "TABLE")
    local showBank = hasSession and (self.activeMainView == "BANK")

    -- Strictly SetShown (NEVER hide & re-show already visible panels so 3D models stay alive!)
    self.soloPanel:SetShown(not inGroup)
    self.setupPanel:SetShown(inGroup and not hasSession)
    self.idleRosterCard:SetShown(inGroup and not hasSession)
    self.contextStrip:SetShown(hasSession)
    self.stageCard:SetShown(showTable)
    self.actionBar:SetShown(showTable)
    self.rosterCard:SetShown(showTable)
    self.bankView:SetShown(showBank)

    if not inGroup then return end

    if not hasSession then
        self:RefreshSetupPanel()
        self:RefreshIdleGroupRoster()
        return
    end

    local st = G.state
    self:RefreshContextStrip(st)
    if showBank then
        self:RefreshBankView(st)
    else
        self:RefreshStage(st)
        self:RefreshActionBar(st)
        self:RefreshSessionRoster(st)
    end
end

---------------------------------------------------------------------
-- Stage Refresh Dispatch (Lobby / BJ / Hold'em / Dice / Slots / Battle)
---------------------------------------------------------------------
function UI:RefreshStage(st)
    local T = FG.Theme
    local G = FG.Games
    local isLobby = (st.phase == FG.PHASE.LOBBY)
    local isBJ = (not isLobby and st.game == FG.GAMES.BLACKJACK)
    local isHoldem = (not isLobby and st.game == FG.GAMES.POKER)
    local isDice = (not isLobby and (st.game == FG.GAMES.DICE or st.game == FG.GAMES.DEATHROLL))
    local isSlots = (not isLobby and st.game == FG.GAMES.SLOTS)
    local isBattle = (not isLobby and st.game == FG.GAMES.BATTLE)
    local isRace = (not isLobby and st.game == FG.GAMES.RACE)

    -- Surface themes on stageCard
    local useFelt = isBJ or isHoldem
    self.stageCard._felt:SetShown(useFelt)
    self.stageCard._feltRail:SetShown(useFelt)
    self.stageCard._washL:SetShown(isBattle)
    self.stageCard._washR:SetShown(isBattle)

    if isDice then
        local c = (st.game == FG.GAMES.DEATHROLL) and T.C.crimson or T.C.gold
        T:Gradient(self.stageCard._wash, "VERTICAL", { c[1], c[2], c[3], 0 }, { c[1], c[2], c[3], 0.09 })
        self.stageCard._wash:Show()
    elseif isSlots then
        T:Gradient(self.stageCard._wash, "VERTICAL", { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0 }, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.07 })
        self.stageCard._wash:Show()
    elseif isRace then
        T:Gradient(self.stageCard._wash, "VERTICAL", { T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0 }, { T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.09 })
        self.stageCard._wash:Show()
    else
        self.stageCard._wash:Hide()
    end

    -- Stage active-turn emerald glow (unless celebration is currently pulsing)
    local isMyTurn = (st.phase == FG.PHASE.PLAYING and G:IsMyTurn())
    if not self.epicAnimTicker then
        self.stageCard._border:SetColor(isMyTurn and T.C.emerald or T.C.line2)
        self.stageCard._glow:SetShown(isMyTurn, true)
    end

    self.stageLobby:SetShown(isLobby)
    self.stageBlackjack:SetShown(isBJ)
    self.stageHoldem:SetShown(isHoldem)
    self.stageDice:SetShown(isDice)
    self.stageSlots:SetShown(isSlots)
    self.stageBattle:SetShown(isBattle)
    self.stageRace:SetShown(isRace)
    if not isBattle and (self.battleAnimTicker or self._battleFxTicker or self._battlePendingStart) then
        self._battlePendingStart = false
        self._battleRunId = (self._battleRunId or 0) + 1
        if self.battleAnimTicker and self.battleAnimTicker.Cancel then
            self.battleAnimTicker:Cancel()
            self.battleAnimTicker = nil
        end
        self:ResetBattleFX()
    end
    if not isRace and (self.raceAnimTicker or self._racePendingStart or self.raceSparkleTicker) then
        self._racePendingStart = false
        self._raceRunId = (self._raceRunId or 0) + 1
        if self.raceAnimTicker and self.raceAnimTicker.Cancel then
            self.raceAnimTicker:Cancel()
            self.raceAnimTicker = nil
        end
        self:StopRaceWinnerSparkles()
    end

    if isLobby then
        self:RefreshStageLobby(st)
    elseif isBJ then
        self:RefreshStageBlackjack(st)
    elseif isHoldem then
        self:RefreshStageHoldem(st)
    elseif isDice then
        self:RefreshStageDice(st)
    elseif isSlots then
        self:RefreshStageSlots(st)
    elseif isBattle then
        self:RefreshStageBattle(st)
    elseif isRace then
        self:RefreshStageRace(st)
    end
end

function UI:RefreshStageLobby(st)
    local T = FG.Theme
    local G = FG.Games
    local isHost = G:IsHost()
    local info = FG.GAME_INFO[st.game] or { display = st.game, desc = "", icon = FG.ICONS.COIN }

    self.lobbyHeader.icon:SetTexture(info.icon)
    self.lobbyHeader.title:SetText(info.display or info.name)
    self.lobbyHeader.lockHint:SetShown(isHost)

    -- Live Raid Seat-Capacity Chip in Lobby Header
    if self.lobbyHeader.capChip then
        if G:SupportsRailBetting(st.game) then
            local maxS = G:GetMaxActiveSeats(st.game)
            local seatCnt = #G:GetSeatPlayers(false)
            local railCnt = #G:GetRailPlayers(false)
            local capTxt = (railCnt > 0)
                and string.format("%d/%d SEATS · %d RAIL", seatCnt, maxS, railCnt)
                or string.format("%d/%d SEATS", seatCnt, maxS)
            self.lobbyHeader.capChip:SetTone((seatCnt >= maxS) and "amber" or "neutral")
            self.lobbyHeader.capChip:SetText(capTxt)
        else
            self.lobbyHeader.capChip:SetTone("emerald")
            self.lobbyHeader.capChip:SetText("40-MAN READY")
        end
        self.lobbyHeader.capChip:Show()
    end

    local isBat = (st.game == FG.GAMES.BATTLE)
    local isRace = (st.game == FG.GAMES.RACE)
    self.lobbyStd:SetShown(not isBat and not isRace)
    self.lobbyBattle:SetShown(isBat)
    self.lobbyRace:SetShown(isRace)
    if not isBat then
        self._lobbyBattleLoaded = false
    end
    if not isRace then
        self._lobbyRaceLoaded = false
    end

    if isRace then
        local me = G:GetMyPlayerEntry()
        local seats = G:GetSeatPlayers(false)
        local maxS = G:GetMaxActiveSeats(FG.GAMES.RACE)
        local isMeRail = (me ~= nil and me.role == "RAIL")

        -- Determine which mount to preview in the left 3D Stable Card (own mount if seated, backed racer's mount if on Rail!)
        local prevPlayer = me
        local prevLaneIdx = (me and not isMeRail) and G:GetPlayerSeatIndex(me.name) or nil
        if isMeRail then
            local tgt = (me.backTarget and G:GetPlayerEntry(me.backTarget)) or seats[1]
            prevPlayer = tgt
            prevLaneIdx = tgt and G:GetPlayerSeatIndex(tgt.name) or 1
        end
        local myMountId = (prevPlayer and prevPlayer.mountId) or tonumber(FG:GetSetting("raceMountId", 1)) or 1
        local mt = G:GetRaceMount(myMountId)
        local myMountName = (prevPlayer and prevPlayer.mountName and prevPlayer.mountName ~= "") and prevPlayer.mountName or FG:GetSetting("raceMountName", mt.name)
        if not myMountName or myMountName == "" then myMountName = mt.name end

        if self._lobbyRaceMountId ~= myMountId or self._lobbyRaceLoaded ~= true then
            local ok = self:ApplyChampionModel(self.lobbyRaceModel, {
                displayId = mt.displayId, camScale = mt.camScale, posZ = mt.posZ,
                icon = mt.icon, idleAnim = ANIM_STAND,
            }, 0.65, self.lobbyRaceFallback)
            self._lobbyRaceMountId = myMountId
            self._lobbyRaceLoaded = ok
        end

        if prevLaneIdx then
            local lc = G:GetRaceLaneColor(prevLaneIdx)
            self.lobbyRaceLeftTitle:SetText(isMeRail
                and (lc.hex .. "BACKING LANE #" .. prevLaneIdx .. "|r")
                or (lc.hex .. "YOUR LANE #" .. prevLaneIdx .. "|r"))
        else
            self.lobbyRaceLeftTitle:SetText("YOUR MOUNT")
        end

        self.lobbyRaceSpeciesChip:SetText(mt.name)
        self.lobbyRaceNamePreview:SetText("\"" .. myMountName .. "\"")

        if self.raceNameBar then self.raceNameBar:SetShown(not isMeRail) end
        if self.raceRailNoteBar then
            self.raceRailNoteBar:SetShown(isMeRail)
            if isMeRail and prevPlayer then
                self.raceRailNoteBar.text:SetText("Trackside Bet · Split pot if " .. FG:ShortName(prevPlayer.name) .. "'s mount wins!")
            end
        end

        if self.raceRoleToggleBtn then
            if me then
                self.raceRoleToggleBtn:Show()
                if isMeRail then
                    self.raceRoleToggleBtn:SetVariant(#seats < maxS and "primary" or "secondary")
                    self.raceRoleToggleBtn:SetLabel(#seats < maxS and "Take Seat" or "6/6 Full")
                    self.raceRoleToggleBtn:SetEnabledState(#seats < maxS)
                    self.raceRoleToggleBtn:SetTooltip("Enter Race Lane", #seats < maxS and "Claim an open racing lane to ride your own mount." or "All 6 racing lanes are full. Bet on your favorite mount from the trackside!")
                else
                    self.raceRoleToggleBtn:SetVariant("secondary")
                    self.raceRoleToggleBtn:SetLabel("Bet on Rail")
                    self.raceRoleToggleBtn:SetEnabledState(#seats > 1)
                    self.raceRoleToggleBtn:SetTooltip("Move to Trackside Rail", "Step off the track and bet on any of the racing mounts instead.")
                end
            else
                self.raceRoleToggleBtn:Hide()
            end
        end

        if self.racePickCard and self.racePickCard.eyebrow then
            self.racePickCard.eyebrow:SetText(isMeRail and "PICK A MOUNT TO BACK" or "CHOOSE YOUR MOUNT")
        end

        if not isMeRail then
            local focused = self.raceNameInput and self.raceNameInput.box and self.raceNameInput.box.HasFocus and self.raceNameInput.box:HasFocus()
            if not focused and self.raceNameInput and self.raceNameInput:GetText() ~= myMountName then
                self.raceNameInput:SetText(myMountName)
            end
        end

        for i = 1, #self.raceMountTiles do
            local tile = self.raceMountTiles[i]
            tile:SetShown(not isMeRail)
            if not isMeRail then
                local mInfo = G:GetRaceMount(tile._mountId)
                local sel = (tile._mountId == myMountId)
                tile._selected = sel
                if sel then
                    tile._border:SetColor(T.C.emerald)
                    tile._border:SetThickness(2)
                    tile._bg:SetVertexColor(T.C.emerald[1] * 0.14 + T.C.bg2[1] * 0.86, T.C.emerald[2] * 0.14 + T.C.bg2[2] * 0.86, T.C.emerald[3] * 0.14 + T.C.bg2[3] * 0.86, 1)
                    tile._glow:Show(false)
                    tile.lbl:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 1)
                else
                    tile._border:SetColor(T.C.line2)
                    tile._border:SetThickness(1)
                    tile._bg:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
                    tile._glow:Hide()
                    tile.lbl:SetTextColor(mInfo.rgb[1], mInfo.rgb[2], mInfo.rgb[3], 0.92)
                end
            end
        end

        for i = 1, #(self.raceRailTiles or {}) do
            local rTile = self.raceRailTiles[i]
            local sp = isMeRail and seats[i] or nil
            if sp then
                local smt = G:GetRaceMount(sp.mountId)
                local slc = G:GetRaceLaneColor(i)
                local smName = (sp.mountName and sp.mountName ~= "") and sp.mountName or smt.name
                local sel = (me and me.backTarget == sp.name)
                local bCnt = G:GetRailBackersCount(sp.name)
                rTile._targetName = sp.name
                rTile._selected = sel
                rTile._laneRgb = slc.rgb
                rTile.icon:SetTexture(smt.icon)
                rTile.topTxt:SetText(string.format("%s#%d %s|r", slc.hex, i, smName))
                rTile.subTxt:SetText(FG:ShortName(sp.name) .. (bCnt > 0 and (" · " .. bCnt .. " rail") or ""))
                if sel then
                    rTile._border:SetColor(T.C.emerald)
                    rTile._border:SetThickness(2)
                    rTile._bg:SetVertexColor(T.C.emerald[1] * 0.14 + T.C.bg2[1] * 0.86, T.C.emerald[2] * 0.14 + T.C.bg2[2] * 0.86, T.C.emerald[3] * 0.14 + T.C.bg2[3] * 0.86, 1)
                    rTile._glow:Show(false)
                else
                    rTile._border:SetColor({ slc.rgb[1], slc.rgb[2], slc.rgb[3], 0.42 })
                    rTile._border:SetThickness(1)
                    rTile._bg:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
                    rTile._glow:Hide()
                end
                rTile:Show()
            else
                rTile:Hide()
            end
        end

        self.raceRakeLbl:SetShown(isHost)
        self.raceRakeSeg:SetShown(isHost)
        self.raceLobbyFoot:SetShown(not isHost)
        if isHost then
            self.raceRakeSeg:SetSelected(st.pvpRakePct or 0)
        else
            local rk = st.pvpRakePct or 0
            self.raceLobbyFoot:SetText(rk > 0 and ("Equal odds · Winners split pot (" .. rk .. "% rake)") or "Equal odds · Winning mount & backers split pot!")
        end
        return
    end

    if isBat then
        local m = G:GetBattleMatchup(st.battleMatchup)
        local odds = G:GetBattleImpliedPayouts() or { c1 = 0, c2 = 0, mult1 = 0, mult2 = 0, pay1 = 0, pay2 = 0 }
        local me = G:GetMyPlayerEntry()

        if self._lobbyBattleMatchup ~= st.battleMatchup or self._lobbyBattleLoaded ~= true then
            local ok1 = self:ApplyChampionModel(self.lobbyChamp1.model, m.f1, 0.82, self.lobbyChamp1.fallbackIcon)
            local ok2 = self:ApplyChampionModel(self.lobbyChamp2.model, m.f2, -0.82, self.lobbyChamp2.fallbackIcon)
            self._lobbyBattleMatchup = st.battleMatchup
            self._lobbyBattleLoaded = (ok1 and ok2)
        end

        local function PaintChamp(slot, fighter, cnt, mult, pay, picked)
            slot.icon:SetTexture(fighter.icon)
            slot.nameTxt:SetText(fighter.color .. fighter.name .. "|r")
            cnt = tonumber(cnt) or 0

            -- Ability icon pips & tooltip list
            local abNames = {}
            for k = 1, 3 do
                local ab = fighter.abilities and fighter.abilities[k]
                if slot.abIcons[k] then
                    slot.abIcons[k]:SetTexture(ab and ab.icon or fighter.icon)
                end
                if ab then table.insert(abNames, ab.name) end
            end
            local ttTitle = "Back " .. fighter.name
            local ttBody = "Click to back " .. fighter.name .. " in this 50/50 duel."
            if #abNames > 0 then
                ttBody = ttBody .. "\nAbilities: " .. table.concat(abNames, " · ")
            end

            local half = slot.half
            half._picked = picked
            half._ttTitle = ttTitle
            half._ttBody = ttBody
            if picked then
                half._hi:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.08)
                half._topEdge:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.95)
            else
                half._hi:SetVertexColor(slot._sideCol[1], slot._sideCol[2], slot._sideCol[3], 0)
                half._topEdge:SetVertexColor(slot._sideCol[1], slot._sideCol[2], slot._sideCol[3], 0.45)
            end
            slot.pickChip:SetShown(picked)

            local pb = slot.pickBtn
            pb._picked = picked
            local backTxt = cnt .. (cnt == 1 and " backer" or " backers")
            local oddsTxt = (mult and mult > 0) and string.format("%.1fx (%s)", mult, FG:FormatMoneyPlain(pay or 0)) or "Even odds"
            if picked then
                pb._border:SetColor(T.C.emerald)
                pb._border:SetThickness(2)
                pb._bg:SetVertexColor(T.C.emerald[1] * 0.14 + T.C.bg2[1] * 0.86, T.C.emerald[2] * 0.14 + T.C.bg2[2] * 0.86, T.C.emerald[3] * 0.14 + T.C.bg2[3] * 0.86, 1)
                pb._stripe:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 1)
                pb._glow:Show(false)
                pb.topTxt:SetText(T:Hex("emerald") .. "Backing " .. fighter.name .. "|r")
                pb.subTxt:SetText(backTxt .. " · " .. T:Hex("gold") .. oddsTxt .. "|r")
            else
                pb._border:SetColor({ slot._sideCol[1], slot._sideCol[2], slot._sideCol[3], 0.50 })
                pb._border:SetThickness(1)
                pb._bg:SetVertexColor(T.C.bg2[1], T.C.bg2[2], T.C.bg2[3], 1)
                pb._stripe:SetVertexColor(slot._sideCol[1], slot._sideCol[2], slot._sideCol[3], 0.90)
                pb._glow:Hide()
                pb.topTxt:SetText((me and "Pick " or "") .. fighter.color .. fighter.name .. "|r")
                pb.subTxt:SetText(backTxt .. " · " .. T:Hex("gold") .. oddsTxt .. "|r")
            end
        end
        PaintChamp(self.lobbyChamp1, m.f1, odds.c1, odds.mult1, odds.pay1, me and me.side == 1)
        PaintChamp(self.lobbyChamp2, m.f2, odds.c2, odds.mult2, odds.pay2, me and me.side == 2)

        self.battleSwapBtn:SetShown(isHost)
        self.battleRakeSeg:SetShown(isHost)
        if isHost then
            self.battleRakeSeg:SetSelected(st.pvpRakePct or 0)
            self.battleLobbyFoot:SetText("Winners split pot")
        else
            local rk = st.pvpRakePct or 0
            self.battleLobbyFoot:SetText(rk > 0 and ("50/50 Duel · " .. rk .. "% rake") or "50/50 Duel · Winners split pot")
        end
        return
    end

    -- Standard Lobby: About + Rule Chips + Settings Card
    self.lobbyAboutTitle:SetText(info.display or info.name)
    self.lobbyAboutDesc:SetText(info.desc or "")

    local chips = {}
    if st.game == FG.GAMES.BLACKJACK then
        local r = G:GetBlackjackRules()
        local dk = r.decks or 6
        table.insert(chips, { dk .. (dk == 1 and " DECK" or " DECKS"), "neutral" })
        table.insert(chips, { r.hitSoft17 and "HITS SOFT 17" or "STANDS SOFT 17", "neutral" })
        table.insert(chips, { "BJ PAYS " .. (r.payoutLabel or "1:1"), "gold" })
        if r.dealerWinsLowTies then table.insert(chips, { "HOUSE WINS 17-19 TIES", "amber" }) end
        table.insert(chips, { "4 SEATS + BET BEHIND", "azure" })
    elseif st.game == FG.GAMES.DEATHROLL then
        table.insert(chips, { "START 1-" .. G:GetDeathrollStartMax(), "neutral" })
        table.insert(chips, { string.upper(G:GetDeathrollModeLabel()), "crimson" })
        table.insert(chips, { "8 SEATS + RAIL POT", "azure" })
    elseif st.game == FG.GAMES.POKER then
        local unitStr = string.upper(FG:FormatMoneyPlain(G:GetPokerUnitCopper()))
        table.insert(chips, { "ANTE " .. unitStr, "gold" })
        table.insert(chips, { "BET/RAISE " .. unitStr, "emerald" })
        table.insert(chips, { "9 SEATS + RAIL POT", "azure" })
        table.insert(chips, { st.pokerHostPlays and "HOST PLAYS" or "DEALER ONLY", "neutral" })
        table.insert(chips, { "2 RAISES / STREET", "neutral" })
    elseif st.game == FG.GAMES.DICE then
        table.insert(chips, { "SERVER /ROLL 1-1000", "neutral" })
        table.insert(chips, { "HIGHEST WINS", "gold" })
        table.insert(chips, { "OPEN ROLL · 40-MAN", "emerald" })
    elseif st.game == FG.GAMES.SLOTS then
        table.insert(chips, { "93% RTP", "neutral" })
        table.insert(chips, { "PAIRS 1.5X", "emerald" })
        table.insert(chips, { "TRIPLES 3-15X", "gold" })
        table.insert(chips, { "8 SEATS + BET BEHIND", "azure" })
    end
    if not info.houseGame and (st.pvpRakePct or 0) > 0 then
        table.insert(chips, { "RAKE " .. st.pvpRakePct .. "%", "gold" })
    end

    local cx, cy = 0, -72
    for i = 1, #self.lobbyRuleChips do
        local ch = self.lobbyRuleChips[i]
        local d = chips[i]
        if d then
            ch:SetTone(d[2])
            ch:SetText(d[1])
            if cx + ch:GetWidth() > 388 then cx = 0; cy = cy - 22 end
            ch:ClearAllPoints()
            ch:SetPoint("TOPLEFT", self.lobbyStd, "TOPLEFT", cx, cy)
            ch:Show()
            cx = cx + ch:GetWidth() + 6
        else
            ch:Hide()
        end
    end

    -- Refresh Raid Seat-Cap / Rail Betting Strip for Standard Lobby games
    if self.lobbyRailBar then
        local rb = self.lobbyRailBar
        local me = G:GetMyPlayerEntry()
        if me and G:SupportsRailBetting(st.game) then
            local seats = G:GetSeatPlayers(false)
            local maxS = G:GetMaxActiveSeats(st.game)
            local isRail = (me.role == "RAIL")
            local isHouseBetBehind = (st.game == FG.GAMES.BLACKJACK or st.game == FG.GAMES.SLOTS)
            if isRail then
                local tgtShort = (me.backTarget and me.backTarget ~= "") and FG:ShortName(me.backTarget) or "Seat 1"
                rb._border:SetColor({ T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.70 })
                rb.title:SetWidth(186)
                rb.sub:SetWidth(186)
                rb.title:SetText(T:Hex("azure") .. "RAIL · BACKING " .. string.upper(tgtShort) .. "|r")
                rb.sub:SetText(isHouseBetBehind
                    and ("Mirrors " .. tgtShort .. "'s payout vs House")
                    or ("Splits Rail Pot if " .. tgtShort .. " wins"))
                rb.pickBtn:Show()
                rb.pickBtn:SetEnabledState(#seats > 1)
                rb.roleBtn:SetVariant(#seats < maxS and "primary" or "secondary")
                rb.roleBtn:SetLabel(#seats < maxS and "Take Seat" or (maxS .. "/" .. maxS .. " Full"))
                rb.roleBtn:SetEnabledState(#seats < maxS)
                rb.roleBtn:SetTooltip("Take Active Seat", #seats < maxS and "Move into an open active seat." or ("All " .. maxS .. " active seats are full. Bet on the Rail instead!"))
            else
                local mySeatIdx = G:GetPlayerSeatIndex(me.name) or 1
                rb._border:SetColor(T.C.line1)
                rb.title:SetWidth(274)
                rb.sub:SetWidth(274)
                rb.title:SetText(T:Hex("emerald") .. "SEATED · SEAT #" .. mySeatIdx .. " OF " .. maxS .. "|r")
                rb.sub:SetText(isHouseBetBehind
                    and ("Max " .. maxS .. " seats · Extras Bet Behind on Rail")
                    or ("Max " .. maxS .. " seats · Extras bet in Rail Side-Pot"))
                rb.pickBtn:Hide()
                rb.roleBtn:SetVariant("secondary")
                rb.roleBtn:SetLabel("Move to Rail")
                rb.roleBtn:SetEnabledState(#seats > 1)
                rb.roleBtn:SetTooltip("Move to Rail Betting", "Give up your active seat and bet behind another seated player instead.")
            end
            rb:Show()
        else
            rb:Hide()
        end
    end

    -- Settings Card (Host interactive vs Player read-only KV rows)
    self.lobbySettingsCard.eyebrow:SetText(isHost and "TABLE SETTINGS" or "TABLE INFO")
    self.setRowBJ:Hide()
    self.setRowCover:Hide()
    self.setRowDRMode:Hide()
    self.setRowDRMax:Hide()
    self.setRowPKStake:Hide()
    self.setRowPKHost:Hide()
    self.setRowRake:Hide()
    for i = 1, #self.infoKVRows do self.infoKVRows[i]:Hide() end

    if isHost then
        if st.game == FG.GAMES.BLACKJACK then
            local r = G:GetBlackjackRules()
            self.setRowBJ:Show()
            self.setRowBJ.seg:SetSelected(st.bjRules or "CASINO")
            self.setRowBJ.helper:SetText("House edge " .. (r.edgeHint or "~8.7%"))
            self.setRowCover:ClearAllPoints()
            self.setRowCover:SetPoint("TOPLEFT", self.lobbySettingsCard, "TOPLEFT", 12, -104)
            self.setRowCover:Show()
        elseif st.game == FG.GAMES.SLOTS then
            self.setRowCover:ClearAllPoints()
            self.setRowCover:SetPoint("TOPLEFT", self.lobbySettingsCard, "TOPLEFT", 12, -32)
            self.setRowCover:Show()
        elseif st.game == FG.GAMES.DEATHROLL then
            self.setRowDRMode:Show()
            self.setRowDRMode.seg:SetSelected(st.deathrollMode or "ELIM")
            self.setRowDRMax:Show()
            self.setRowDRMax.seg:SetSelected(st.deathrollStartCfg or 0)
            self.setRowRake:ClearAllPoints()
            self.setRowRake:SetPoint("TOPLEFT", self.lobbySettingsCard, "TOPLEFT", 12, -130)
            self.setRowRake:Show()
            self.setRowRake.seg:SetSelected(st.pvpRakePct or 0)
        elseif st.game == FG.GAMES.POKER then
            local unitStr = FG:FormatMoneyPlain(G:GetPokerUnitCopper())
            self.setRowPKStake.label:SetText("Stakes (" .. unitStr .. " ante & raise)")
            self.setRowPKStake:Show()
            self.setRowPKStake.seg:SetSelected(st.pokerStakePct or 10)
            self.setRowPKHost:Show()
            self.setRowPKHost.seg:SetSelected(st.pokerHostPlays and true or false)
            self.setRowRake:ClearAllPoints()
            self.setRowRake:SetPoint("TOPLEFT", self.lobbySettingsCard, "TOPLEFT", 12, -130)
            self.setRowRake:Show()
            self.setRowRake.seg:SetSelected(st.pvpRakePct or 0)
        elseif st.game == FG.GAMES.DICE then
            self.setRowRake:ClearAllPoints()
            self.setRowRake:SetPoint("TOPLEFT", self.lobbySettingsCard, "TOPLEFT", 12, -32)
            self.setRowRake:Show()
            self.setRowRake.seg:SetSelected(st.pvpRakePct or 0)
        end

        if self.setRowCover:IsShown() then
            local liq = G:GetHostLiquidityStatus()
            local exp = math.max(1, liq.maxExposure or 1)
            local pct = math.max(0.03, math.min(1.0, (liq.freeGold or 0) / exp))
            self.setRowCover.fill:SetWidth(math.floor(210 * pct))
            local fc = liq.canCover and T.C.emerald or T.C.crimson
            self.setRowCover.fill:SetVertexColor(fc[1], fc[2], fc[3], 1)
            self.setRowCover.sub:SetText("Free " .. FG:FormatMoneyPlain(liq.freeGold or 0) .. " · Max risk " .. FG:FormatMoneyPlain(liq.maxExposure or 0))
        end
    else
        local kvs = {
            { "Buy-in", FG:FormatMoneyPlain(st.betCopper or 0) },
            { "Host",   FG:ShortName(st.host) },
        }
        if st.game == FG.GAMES.BLACKJACK then
            local r = G:GetBlackjackRules()
            table.insert(kvs, { "Rules", (r.name or "Casino") .. " (" .. (r.edgeHint or "") .. ")" })
        elseif st.game == FG.GAMES.DEATHROLL then
            table.insert(kvs, { "Mode", G:GetDeathrollModeLabel() })
            table.insert(kvs, { "Start roll", "1-" .. G:GetDeathrollStartMax() })
        elseif st.game == FG.GAMES.POKER then
            local unitStr = FG:FormatMoneyPlain(G:GetPokerUnitCopper())
            table.insert(kvs, { "Ante & Raise", unitStr .. " (" .. (st.pokerStakePct or 10) .. "%)" })
            table.insert(kvs, { "Host role", st.pokerHostPlays and "Plays" or "Dealer only" })
        end
        if not info.houseGame then
            table.insert(kvs, { "House rake", (st.pvpRakePct or 0) .. "%" })
        end
        for i = 1, math.min(#kvs, #self.infoKVRows) do
            local r = self.infoKVRows[i]
            r.k:SetText(kvs[i][1])
            r.v:SetText(kvs[i][2])
            r:Show()
        end
    end
end

function UI:RefreshStageBlackjack(st)
    local T = FG.Theme
    local G = FG.Games
    local r = G:GetBlackjackRules()
    local payStr = (r.bjProfitMult == 1.5 and "3 TO 2") or (r.bjProfitMult == 1.2 and "6 TO 5") or "1 TO 1"
    self.bjFeltPrint:SetText(string.format("BLACKJACK PAYS %s · DEALER %s SOFT 17%s",
        payStr, r.hitSoft17 and "HITS" or "STANDS", r.dealerWinsLowTies and " · HOUSE WINS 17-19 TIES" or ""))

    -- Dealer Cards
    local dCards = (st.dealer and st.dealer.cards) or {}
    local hideHole = not (st.dealer and st.dealer.revealHole)
    local shown = math.min(#dCards, 6)
    for i = 1, 6 do
        if i <= shown then
            self:RenderPlayingCard(self.bjDealerCards[i], (hideHole and i == 2) and "??" or dCards[i])
        else
            self.bjDealerCards[i]:Hide()
        end
    end
    local dW = self:LayoutCardFan(self.bjDealerCards, shown, self.stageBlackjack, -16, 40, 26, self.stageBlackjack)

    local dTot, _, dBJ = G:ScoreBlackjackHand(hideHole and { dCards[1] } or dCards)
    self.bjDealerChip:ClearAllPoints()
    self.bjDealerChip:SetPoint("LEFT", self.stageBlackjack, "TOP", math.floor(dW / 2) + 10, -44)
    if hideHole then
        self.bjDealerChip:SetTone("neutral")
        self.bjDealerChip:SetText(dTot .. " + ?")
    elseif dBJ then
        self.bjDealerChip:SetTone("gold")
        self.bjDealerChip:SetText("BLACKJACK")
    elseif dTot > 21 then
        self.bjDealerChip:SetTone("crimson")
        self.bjDealerChip:SetText("BUST " .. dTot)
    else
        self.bjDealerChip:SetTone("neutral")
        self.bjDealerChip:SetText(tostring(dTot))
    end

    -- Player Seat Plates (up to 4 active SEAT players, centered by count; RAIL bettors bet behind them!)
    local players = G:GetSeatPlayers(false)
    local curTurn = G:GetCurrentTurnPlayer()
    local me = G:GetMyPlayerEntry()
    local count = math.min(4, #players)
    local totalW = count * 148 + math.max(0, count - 1) * 10
    local startX = math.floor((STAGE_W - totalW) / 2)

    for s = 1, 4 do
        local plate = self.bjSeats[s]
        local pl = players[s]
        if pl then
            plate:ClearAllPoints()
            plate:SetPoint("TOPLEFT", self.stageBlackjack, "TOPLEFT", startX + (s - 1) * 158, -120)
            local isTurn = (st.phase == FG.PHASE.PLAYING and curTurn ~= nil and curTurn.name == pl.name)
            local isMe = FG:IsMe(pl.name)
            local isMyPick = (me and me.role == "RAIL" and me.backTarget == pl.name)
            local backCnt = G:GetRailBackersCount(pl.name)

            local cr, cg, cb = FG:GetClassColorRGB(pl.name)
            plate.nameTxt:SetTextColor(cr, cg, cb, 1)
            plate.nameTxt:SetText(FG:ShortName(pl.name))

            if pl.doubled then
                plate.tagChip:SetTone("gold")
                plate.tagChip:SetText("2X")
                plate.tagChip:Show()
            elseif isMyPick then
                plate.tagChip:SetTone("azure")
                plate.tagChip:SetText(backCnt > 1 and ("BACKED +" .. (backCnt - 1)) or "YOUR BET")
                plate.tagChip:Show()
            elseif isMe then
                plate.tagChip:SetTone("solidGold")
                plate.tagChip:SetText(backCnt > 0 and ("YOU +" .. backCnt) or "YOU")
                plate.tagChip:Show()
            elseif backCnt > 0 then
                plate.tagChip:SetTone("azure")
                plate.tagChip:SetText("+" .. backCnt .. " RAIL")
                plate.tagChip:Show()
            else
                plate.tagChip:Hide()
            end

            local pCards = pl.cards or {}
            local cShown = math.min(#pCards, 5)
            for c = 1, 5 do
                self:RenderPlayingCard(plate.cards[c], (c <= cShown) and pCards[c] or nil)
            end
            self:LayoutCardFan(plate.cards, cShown, plate, -28, 34, 20, plate)

            local tot, soft, isBJ = G:ScoreBlackjackHand(pCards)
            if st.phase == FG.PHASE.PAYOUT then
                local net = pl.net or 0
                if net > 0 then
                    plate.footChip:SetTone("emerald")
                    plate.footChip:SetText("+" .. FG:FormatMoneyPlain(net))
                    plate._border:SetColor({ T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.85 })
                    plate:SetAlpha(1)
                elseif net < 0 then
                    plate.footChip:SetTone("crimson")
                    plate.footChip:SetText(FG:FormatMoneyPlain(net))
                    plate._border:SetColor({ T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.55 })
                    plate:SetAlpha(0.85)
                else
                    plate.footChip:SetTone("neutral")
                    plate.footChip:SetText("PUSH")
                    plate._border:SetColor({ 1, 1, 1, 0.22 })
                    plate:SetAlpha(1)
                end
                plate._glow:Hide()
                plate._hdrBg:SetVertexColor(0, 0, 0, 0.16)
            else
                plate:SetAlpha(1)
                if isBJ then
                    plate.footChip:SetTone("gold"); plate.footChip:SetText("BLACKJACK")
                elseif tot > 21 then
                    plate.footChip:SetTone("crimson"); plate.footChip:SetText("BUST " .. tot)
                elseif pl.status == "STAND" or pl.status == "DONE" then
                    plate.footChip:SetTone("azure"); plate.footChip:SetText("STAND " .. tot)
                else
                    plate.footChip:SetTone("neutral"); plate.footChip:SetText((soft and "SOFT " or "") .. tot)
                end
                plate._border:SetColor(isTurn and T.C.emerald or { 1, 1, 1, 0.08 })
                plate._glow:SetShown(isTurn, true)
                if isTurn then
                    plate._hdrBg:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.16)
                else
                    plate._hdrBg:SetVertexColor(0, 0, 0, 0.16)
                end
            end
            plate:Show()
        else
            plate:Hide()
        end
    end
end

function UI:RefreshStageHoldem(st)
    local T = FG.Theme
    local G = FG.Games
    local pk = st.poker or {}
    local seats = G:GetSeatPlayers(false)
    local curTurn = G:GetCurrentTurnPlayer()
    local me = G:GetMyPlayerEntry()
    local isMeRail = (me ~= nil and me.role == "RAIL")
    local hero = nil
    if me and not isMeRail then
        hero = me
    elseif isMeRail and me.backTarget and me.backTarget ~= "" then
        hero = G:GetPlayerEntry(me.backTarget) or seats[1]
    else
        hero = seats[1]
    end
    local opps = {}
    for i = 1, #seats do
        if seats[i] ~= hero then
            table.insert(opps, { p = seats[i], idx = i })
        end
    end

    -- Opponent Rail (up to 4, or 3 + overflow stub when > 4 opponents!)
    local hasOverflow = (#opps > 4)
    local shownOpps = hasOverflow and 3 or #opps
    local railW = shownOpps * 152 + math.max(0, shownOpps - 1) * 8 + (hasOverflow and 64 or 0)
    local rx = math.floor((STAGE_W - railW) / 2)

    for i = 1, 4 do
        local seat = self.pokerOppSeats[i]
        local entry = (i <= shownOpps) and opps[i] or nil
        if entry then
            local op = entry.p
            seat:ClearAllPoints()
            seat:SetPoint("TOPLEFT", self.stageHoldem, "TOPLEFT", rx + (i - 1) * 160, 0)

            local isTurn = (st.phase == FG.PHASE.PLAYING and curTurn ~= nil and curTurn.name == op.name)
            local isFold = (op.status == "FOLD")
            local showFace = (st.phase == FG.PHASE.PAYOUT and not isFold)
            self:RenderPlayingCard(seat.cards[1], showFace and (op.cards and op.cards[1]) or "??")
            self:RenderPlayingCard(seat.cards[2], showFace and (op.cards and op.cards[2]) or "??")

            local cr, cg, cb = FG:GetClassColorRGB(op.name)
            seat.nameTxt:SetTextColor(cr, cg, cb, 1)
            seat.nameTxt:SetText(FG:ShortName(op.name))
            seat.betTxt:SetText((op.streetBet or 0) > 0 and FG:FormatMoneyPlain(op.streetBet) or "")

            if isFold then
                seat.statusChip:SetTone("neutral"); seat.statusChip:SetText("FOLDED"); seat.statusChip:SetPulse(false)
            elseif isTurn then
                seat.statusChip:SetTone("azure"); seat.statusChip:SetText("THINKING"); seat.statusChip:SetPulse(true)
            elseif st.phase == FG.PHASE.PAYOUT and (op.net or 0) > 0 then
                seat.statusChip:SetTone("emerald"); seat.statusChip:SetText("WINNER"); seat.statusChip:SetPulse(false)
            else
                seat.statusChip:SetTone("neutral")
                seat.statusChip:SetText((op.resultText and op.resultText ~= "") and op.resultText or "IN")
                seat.statusChip:SetPulse(false)
            end

            seat:SetAlpha(isFold and 0.48 or 1.0)
            local winPayout = (st.phase == FG.PHASE.PAYOUT and (op.net or 0) > 0)
            seat._border:SetColor(winPayout and T.C.emerald or (isTurn and T.C.azure or { 1, 1, 1, 0.08 }))
            seat._glow:SetShown(isTurn, false)
            seat:Show()
        else
            seat:Hide()
        end
    end

    if hasOverflow then
        local extra = #opps - 3
        self.pokerOverflowStub:ClearAllPoints()
        self.pokerOverflowStub:SetPoint("TOPLEFT", self.stageHoldem, "TOPLEFT", rx + 3 * 160, 0)
        self.pokerOverflowStub.countTxt:SetText("+" .. extra)
        local lines = {}
        for j = 4, #opps do
            local op = opps[j].p
            table.insert(lines, FG:ShortName(op.name) .. " · " .. (op.status == "FOLD" and "Folded" or (op.resultText or "In")))
        end
        T:AttachTooltip(self.pokerOverflowStub, extra .. " More Opponents", table.concat(lines, "\n"), "ANCHOR_BOTTOM")
        self.pokerOverflowStub:Show()
    else
        self.pokerOverflowStub:Hide()
    end

    -- Board Row
    self.pokerPotStat:SetValue(FG:FormatMoneyUI(st.potCopper or 0, false, 13), T.C.goldText)
    local toCall = hero and math.max(0, (pk.currentBet or 0) - (hero.streetBet or 0)) or 0
    self.pokerToCallTxt:SetText(toCall > 0 and ("To call " .. FG:FormatMoneyPlain(toCall)) or "No bet to call")

    local board = pk.board or {}
    for i = 1, 5 do
        self:RenderPlayingCard(self.pokerBoardCards[i], board[i])
    end

    local stMap = { PREFLOP = "Pre-Flop", FLOP = "Flop", TURN = "Turn", RIVER = "River", SHOWDOWN = "Showdown" }
    self.pokerStreetStat:SetValue(stMap[pk.street or "PREFLOP"] or "Pre-Flop", T.C.text)
    self.pokerRaisesTxt:SetText("Raises " .. (pk.streetRaises or 0) .. "/2")

    -- Hero Plate
    local hp = self.pokerHeroPlate
    if hero then
        local isMe = FG:IsMe(hero.name)
        if isMe then
            hp.eyebrow:SetText("YOUR HAND")
        elseif isMeRail then
            hp.eyebrow:SetText("RAIL BET · BACKING " .. string.upper(FG:ShortName(hero.name)))
        else
            hp.eyebrow:SetText(string.upper(FG:ShortName(hero.name)) .. "'S HAND")
        end
        local hCards = hero.cards or {}
        local canSee = isMe or (st.phase == FG.PHASE.PAYOUT and hero.status ~= "FOLD")
        self:RenderPlayingCard(hp.cards[1], canSee and hCards[1] or "??")
        self:RenderPlayingCard(hp.cards[2], canSee and hCards[2] or "??")

        if hero.status == "FOLD" then
            hp.rankTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
            hp.rankTxt:SetText("Folded")
        elseif canSee and #hCards > 0 then
            local ev = G:EvaluateBestHoldemHand(hCards, board)
            hp.rankTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
            hp.rankTxt:SetText(ev.label or "High Card")
        else
            hp.rankTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
            hp.rankTxt:SetText("Hidden hole cards")
        end

        local betInfo = ((hero.streetBet or 0) > 0)
            and (" · Bet this round: " .. FG:FormatMoneyPlain(hero.streetBet))
            or (" · In pot: " .. FG:FormatMoneyPlain(hero.bet or 0))
        hp.subTxt:SetText(T:Hex("gold") .. "Stack " .. FG:FormatMoneyPlain(hero.bankCopper or 0) .. "|r" .. T:Hex("text2") .. betInfo .. "|r")
        local heroTurn = (st.phase == FG.PHASE.PLAYING and G:IsMyTurn() and isMe)
        local heroWin = (st.phase == FG.PHASE.PAYOUT and (hero.net or 0) > 0)
        hp._border:SetColor((heroTurn or heroWin) and T.C.emerald or { 1, 1, 1, 0.12 })
        hp._glow:SetShown(heroTurn, true)
        hp.winChip:SetShown(heroWin)
        hp:Show()
    else
        hp:Hide()
    end
end

function UI:RefreshStageDice(st)
    local T = FG.Theme
    local G = FG.Games
    local isDR = (st.game == FG.GAMES.DEATHROLL)
    local maxR = isDR and (st.deathrollMax or 1000) or 1000

    self.diceTitle:SetTextColor(isDR and T.C.crimsonText[1] or T.C.goldText[1], isDR and T.C.crimsonText[2] or T.C.goldText[2], isDR and T.C.crimsonText[3] or T.C.goldText[3], 1)
    self.diceTitle:SetText(isDR and "DEATHROLL" or "HIGH ROLL")
    self.diceRangeChip:SetTone(isDR and "crimson" or "neutral")
    self.diceRangeChip:SetText("1-" .. maxR)
    self.diceModeChip:SetShown(isDR)
    if isDR then self.diceModeChip:SetText(string.upper(G:GetDeathrollModeLabel())) end
    self.dicePotStat:SetValue(FG:FormatMoneyUI(st.potCopper or 0, false, 13), T.C.goldText)

    if not self.diceAnimTicker then
        if self._lastDiceRoll and self._lastDiceRoll.sessionId == st.sessionId then
            local lr = self._lastDiceRoll
            local isOne = (isDR and lr.roll == 1)
            local col = isOne and T.C.crimsonText or T.C.goldText
            self.diceRollNumTxt:SetTextColor(col[1], col[2], col[3], 1)
            self.diceRollNumTxt:SetText(tostring(lr.roll))
            self.diceRollWhoTxt:SetText(FG:ShortName(lr.player) .. " · 1-" .. (lr.max or maxR))
        else
            self.diceRollNumTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
            self.diceRollNumTxt:SetText("1 - " .. maxR)
            self.diceRollWhoTxt:SetText("Waiting for first /roll")
            self.diceRollBox._border:SetColor(T.C.line2)
            self.diceRollBox._glow:Hide()
        end
    end

    -- Bottom Info Chip Strip
    local chips = {}
    if isDR then
        self.diceStripLbl:SetText("TABLE STATUS")
        if st.deathrollLast and st.deathrollLast.roll then
            table.insert(chips, { "LAST: " .. FG:ShortName(st.deathrollLast.player) .. " (" .. st.deathrollLast.roll .. ")", "neutral" })
        end
        local cur = G:GetCurrentTurnPlayer()
        if st.phase == FG.PHASE.PLAYING and cur then
            local meTurn = FG:IsMe(cur.name)
            table.insert(chips, { "UP NEXT: " .. (meTurn and "YOU" or FG:ShortName(cur.name)), meTurn and "emerald" or "azure" })
        end
        local drSeats = G:GetSeatPlayers(false)
        local alive, outNames = 0, {}
        for _, pl in ipairs(drSeats) do
            if pl.status == "OUT" then table.insert(outNames, FG:ShortName(pl.name)) else alive = alive + 1 end
        end
        table.insert(chips, { "ALIVE " .. alive .. "/" .. #drSeats, "gold" })
        local rPot = G:GetRailPotCopper()
        if rPot > 0 then
            table.insert(chips, { "RAIL POT " .. FG:FormatMoneyPlain(rPot), "azure" })
        elseif #outNames > 0 then
            table.insert(chips, { "OUT: " .. table.concat(outNames, ", "), "crimson" })
        end
    else
        self.diceStripLbl:SetText("OPEN ROLL LEADERS")
        local rolled = {}
        local totalP = #(st.players or {})
        for _, pl in ipairs(st.players or {}) do
            if pl.roll then table.insert(rolled, pl) end
        end
        table.sort(rolled, function(a, b) return (a.roll or 0) > (b.roll or 0) end)
        table.insert(chips, { "ROLLED " .. #rolled .. "/" .. totalP, (#rolled >= totalP) and "emerald" or "azure" })
        for i = 1, math.min(3, #rolled) do
            local pl = rolled[i]
            local tone = (i == 1) and "gold" or (FG:IsMe(pl.name) and "emerald" or "neutral")
            table.insert(chips, { "#" .. i .. " " .. FG:ShortName(pl.name) .. " · " .. pl.roll, tone })
        end
        if #rolled == 0 then
            table.insert(chips, { "Everyone roll at once!", "neutral" })
        end
    end

    local totalW = 0
    for i = 1, #self.diceInfoChips do
        local ch = self.diceInfoChips[i]
        local d = chips[i]
        if d then
            ch:SetTone(d[2]); ch:SetText(d[1]); ch:Show()
            totalW = totalW + ch:GetWidth() + ((i > 1) and 8 or 0)
        else
            ch:Hide()
        end
    end
    local cx = -math.floor(totalW / 2)
    for i = 1, #chips do
        local ch = self.diceInfoChips[i]
        ch:ClearAllPoints()
        ch:SetPoint("TOPLEFT", self.stageDice, "TOP", cx, -174)
        cx = cx + ch:GetWidth() + 8
    end
end

function UI:RefreshStageSlots(st)
    if self.slotAnimTicker then return end
    local lastP = self._lastSlotPlayer and FG.Games:GetPlayerEntry(self._lastSlotPlayer) or nil
    if lastP and #(lastP.reels or {}) == 3 then
        self:RenderSlotReels(lastP.reels[1], lastP.reels[2], lastP.reels[3], true)
        local win = (lastP.mult or 0) >= 1.5
        self.slotLastChip:SetTone(win and "emerald" or "neutral")
        self.slotLastChip:SetText(FG:ShortName(lastP.name) .. " · " .. (lastP.resultText or "No win"))
    else
        self:RenderSlotReels(1, 6, 3, false)
        self.slotLastChip:SetTone("neutral")
        self.slotLastChip:SetText("READY TO SPIN")
    end
end

function UI:RefreshStageBattle(st)
    if self.battleAnimTicker then return end
    local b = st.battle
    local mid = (b and b.matchupId) or st.battleMatchup or 1
    if self._loadedBattleSession ~= st.sessionId then
        local ok = self:LoadBattleModels(mid)
        if ok then self._loadedBattleSession = st.sessionId end
    end
    if b and b.steps and #b.steps > 0 and (st.phase == FG.PHASE.PAYOUT or self._finishedBattleSession == st.sessionId) then
        local last = b.steps[#b.steps]
        local m = FG.Games:GetBattleMatchup(mid)
        local wf = (b.winnerSide == 2) and m.f2 or m.f1
        self:RenderBattleFrame(mid, last.hp1, last.hp2, FG.Theme:Hex("emerald") .. wf.name .. " wins the duel!|r", b.winnerSide, "", "", "FINAL", true)
    else
        self:RenderBattleFrame(mid, 100, 100, "Champions entering the arena...", nil, "", "", "DUEL", true)
    end
end

---------------------------------------------------------------------
-- Mount Derby 3D Race Engine & Smooth Gallop Renderer
---------------------------------------------------------------------
function UI:StopRaceWinnerSparkles()
    if self.raceSparkleTicker and self.raceSparkleTicker.Cancel then
        self.raceSparkleTicker:Cancel()
        self.raceSparkleTicker = nil
    end
    self._raceSparkleLaneKey = nil
    if self.raceWinFrame then self.raceWinFrame:Hide() end
    for i = 1, #(self.raceSparkles or {}) do
        if self.raceSparkles[i] and self.raceSparkles[i].tex then
            self.raceSparkles[i].tex:Hide()
        end
    end
end

function UI:StartRaceWinnerSparkles(topY, laneH)
    local T = FG.Theme
    if not self.raceWinFrame or not self.raceOverlay then return end
    local key = tostring(topY) .. ":" .. tostring(laneH)
    if self.raceSparkleTicker and self._raceSparkleLaneKey == key then
        self.raceWinFrame:Show()
        return
    end
    self:StopRaceWinnerSparkles()
    self._raceSparkleLaneKey = key

    local wf = self.raceWinFrame
    wf:ClearAllPoints()
    wf:SetPoint("TOPLEFT", self.raceOverlay, "TOPLEFT", 2, topY)
    wf:SetSize(STAGE_W - 4, laneH)
    wf:Show()

    local t = 0
    local midY = topY - math.floor(laneH / 2)
    local halfH = math.max(6, math.floor(laneH * 0.38))

    self.raceSparkleTicker = FG:NewTicker(0.05, function()
        if not self.stageRace or not self.stageRace:IsShown() then
            self:StopRaceWinnerSparkles()
            return
        end
        t = t + 0.05
        -- Gentle pulsing golden aura on winning row
        local pulse = 0.12 + 0.14 * (0.5 + 0.5 * math.sin(t * 4.4))
        if wf.glow then
            wf.glow:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], pulse)
        end
        -- Twinkling rotating golden & white stars across the winning row!
        for i = 1, #(self.raceSparkles or {}) do
            local sp = self.raceSparkles[i]
            local wave = math.sin(t * sp.speed + sp.phase)
            if wave > 0.05 then
                local a = math.min(1, wave * 1.15)
                local sz = sp.baseSz * (0.65 + 0.55 * wave)
                local sx = 24 + sp.xFrac * (STAGE_W - 76) + math.sin(t * 1.4 + sp.phase) * 14
                local sy = midY + sp.yOff * (halfH * 2)
                sp.tex:ClearAllPoints()
                sp.tex:SetPoint("CENTER", self.raceOverlay, "TOPLEFT", sx, sy)
                sp.tex:SetSize(sz, sz)
                if sp.isWhite then
                    sp.tex:SetVertexColor(1, 0.98, 0.88, a)
                else
                    sp.tex:SetVertexColor(1, 0.84, 0.24, a)
                end
                if sp.tex.SetRotation then sp.tex:SetRotation(t * 1.6 + sp.phase) end
                sp.tex:Show()
            else
                sp.tex:Hide()
            end
        end
    end)
end

function UI:SyncRaceLayers()
    if not self.raceTrack then return end
    local base = self.raceTrack:GetFrameLevel() or 1
    for i = 1, #(self.raceLanes or {}) do
        local ln = self.raceLanes[i]
        if ln and ln.model then ln.model:SetFrameLevel(base + 1 + i) end
    end
    if self.raceOverlay then self.raceOverlay:SetFrameLevel(base + 22) end
end

function UI:LayoutRaceTrack(players, progressList, isRunning, winnerIdx, eventTexts)
    local T = FG.Theme
    local G = FG.Games
    if not self.raceTrack or not self.raceLanes then return end
    local count = math.min(#self.raceLanes, #(players or {}))
    if count < 1 then return end

    self:SyncRaceLayers()
    local laneH = math.floor(192 / count)
    local gateX = 144
    local startX = 172
    local finishX = 568
    local spanX = finishX - startX

    -- Live leaderboard rank order
    local ranks = {}
    for i = 1, count do
        local sc = (progressList and progressList[i]) or 0
        if winnerIdx and i == winnerIdx then sc = 1000 end
        table.insert(ranks, { idx = i, sc = sc })
    end
    table.sort(ranks, function(a, b) return a.sc > b.sc end)
    local rankOf = {}
    for pos, r in ipairs(ranks) do rankOf[r.idx] = pos end

    for i = 1, #self.raceLanes do
        local lane = self.raceLanes[i]
        if i <= count then
            local p = players[i]
            local mt = G:GetRaceMount(p.mountId)
            local laneCol = G:GetRaceLaneColor(i)
            local mName = (p.mountName and p.mountName ~= "") and p.mountName or mt.name
            local topY = -3 - (i - 1) * laneH
            local midY = topY - math.floor(laneH / 2)
            local pct = math.max(0, math.min(100, (progressList and progressList[i]) or 0))
            local mx = startX + math.floor((pct / 100) * spanX)
            local isWin = (winnerIdx == i)
            local isMe = FG:IsMe(p.name)

            lane.band:ClearAllPoints()
            lane.band:SetPoint("TOPLEFT", self.raceTrack, "TOPLEFT", 1, topY)
            lane.band:SetPoint("TOPRIGHT", self.raceTrack, "TOPRIGHT", -1, topY)
            lane.band:SetHeight(laneH)
            if isWin then
                lane.band:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.14)
            elseif isMe then
                lane.band:SetVertexColor(laneCol.rgb[1], laneCol.rgb[2], laneCol.rgb[3], 0.10)
            else
                lane.band:SetVertexColor(laneCol.rgb[1], laneCol.rgb[2], laneCol.rgb[3], (i % 2 == 0) and 0.045 or 0.02)
            end
            lane.band:Show()

            if i < count then
                lane.div:ClearAllPoints()
                lane.div:SetPoint("TOPLEFT", self.raceTrack, "TOPLEFT", 2, topY - laneH)
                lane.div:SetPoint("TOPRIGHT", self.raceTrack, "TOPRIGHT", -2, topY - laneH)
                lane.div:Show()
            else
                lane.div:Hide()
            end

            lane.rail:ClearAllPoints()
            lane.rail:SetPoint("TOPLEFT", self.raceTrack, "TOPLEFT", gateX, topY - laneH + 3)
            lane.rail:SetWidth(math.max(2, mx - gateX))
            lane.rail:SetVertexColor(laneCol.rgb[1], laneCol.rgb[2], laneCol.rgb[3], isWin and 0.98 or 0.72)
            lane.rail:Show()

            -- Position 3D Mount Model smoothly along the open track (x = 172..568, never blocked by nameplates!)
            local mdlH = math.min(96, math.max(58, laneH + 32))
            local mdlW = math.floor(mdlH * 1.32)
            lane.model:SetSize(mdlW, mdlH)
            lane.model:ClearAllPoints()
            lane.model:SetPoint("CENTER", self.raceTrack, "TOPLEFT", mx, midY + 4)
            lane.model:Show()

            -- Compact Lane Nameplate inside dedicated left Starting-Stall Column (exact 1:1 lane silk color with bottom Roster!)
            local rk = rankOf[i] or i
            local rkCol = (rk == 1) and T:Hex("gold") or T:Hex("muted")
            lane.plate:ClearAllPoints()
            lane.plate:SetPoint("LEFT", self.raceOverlay, "TOPLEFT", 5, midY)
            lane.plate._border:SetColor(isWin and T.C.gold or { laneCol.rgb[1], laneCol.rgb[2], laneCol.rgb[3], isMe and 0.95 or 0.55 })
            lane.plate._border:SetThickness((isWin or isMe) and 2 or 1)
            lane.plate:SetAlpha((winnerIdx and not isWin) and 0.55 or 1.0)
            lane.plate.text:SetText(string.format("%s#%d|r %s%s|r", rkCol, rk, laneCol.hex, mName))
            lane.plate:Show()

            -- Surge speed-streak & floating pop right beside mount
            local evTxt = eventTexts and eventTexts[i] or nil
            if evTxt and evTxt ~= "" then
                lane.popTxt:ClearAllPoints()
                lane.popTxt:SetPoint("BOTTOM", self.raceOverlay, "TOPLEFT", math.max(176, math.min(548, mx)), midY + 12)
                lane.popTxt:SetText(evTxt)
                lane.popTxt:Show()
                if (mx - 18) > (gateX + 8) and (evTxt:find("TURBO", 1, true) or evTxt:find("NITRO", 1, true) or evTxt:find("SPRINT", 1, true)) then
                    lane.dust:ClearAllPoints()
                    lane.dust:SetPoint("RIGHT", self.raceTrack, "TOPLEFT", mx - 18, midY)
                    lane.dust:Show()
                else
                    lane.dust:Hide()
                end
            else
                lane.popTxt:Hide()
                lane.dust:Hide()
            end
        else
            lane.band:Hide()
            lane.div:Hide()
            lane.rail:Hide()
            lane.dust:Hide()
            lane.model:Hide()
            lane.fallbackIcon:Hide()
            lane.plate:Hide()
            lane.popTxt:Hide()
        end
    end

    if winnerIdx and winnerIdx >= 1 and winnerIdx <= count then
        local winTopY = -3 - (winnerIdx - 1) * laneH
        self.raceTrack._border:SetColor(T.C.gold)
        self.raceTrack._glow:SetColor(T.C.gold)
        self.raceTrack._glow:Show(false)
        self:StartRaceWinnerSparkles(winTopY, laneH)
    else
        self.raceTrack._border:SetColor(T.C.line2)
        self.raceTrack._glow:Hide()
        self:StopRaceWinnerSparkles()
    end
end

function UI:LoadRaceModels(players, animId)
    local G = FG.Games
    local count = math.min(#(self.raceLanes or {}), #(players or {}))
    local allOk = (count > 0)
    for i = 1, count do
        local p = players[i]
        local mt = G:GetRaceMount(p.mountId)
        local lane = self.raceLanes[i]
        if lane and lane.model then
            lane.model:Show()
            local ok = self:ApplyChampionModel(lane.model, {
                displayId = mt.displayId,
                camScale = (mt.camScale or 1.04) + 0.14,
                posZ = mt.posZ or -0.05,
                icon = mt.icon,
                idleAnim = animId or ANIM_STAND,
            }, math.pi / 2, lane.fallbackIcon)
            if not ok then allOk = false end
        end
    end
    return allOk
end

function UI:PlayRaceAnimation(race)
    local T = FG.Theme
    local G = FG.Games
    local st = G.state
    if not race or not race.racers or not st or not st.players then return end
    if self.raceAnimTicker and self.raceAnimTicker.Cancel then
        self.raceAnimTicker:Cancel()
        self.raceAnimTicker = nil
    end
    self:StopRaceWinnerSparkles()

    self._raceRunId = (self._raceRunId or 0) + 1
    self._racePendingStart = true
    local runId = self._raceRunId
    local players = G:GetSeatPlayers(false)
    local count = math.min(#self.raceLanes, #players)
    if count < 1 then return end
    local totalTicks = race.totalTicks or 12
    local zeroProg = {}
    for i = 1, count do zeroProg[i] = 0 end

    if self.stageRace then self.stageRace:Show() end
    self._loadedRaceSession = st.sessionId or 0
    self:LayoutRaceTrack(players, zeroProg, false, nil, nil)
    self:LoadRaceModels(players, ANIM_STAND)
    if self.raceAnnouncerTxt then
        self.raceAnnouncerTxt:SetText(T:Hex("gold") .. "Mounts at the gate — READY... SET...|r")
    end

    local surgeTags = { "TURBO!", "NITRO!", "SPRINT!" }
    local stumbleTags = { "TRIPPED!", "ATE GRASS!", "LAGGED!" }

    FG:After(0.70, function()
        self._racePendingStart = false
        if self._raceRunId ~= runId then return end

        FG:PlaySound("START")
        if self.raceAnnouncerTxt then
            self.raceAnnouncerTxt:SetText(T:Hex("emerald") .. "AND THEY'RE OFF!!|r")
        end

        -- Switch every racing 3D mount into full galloping run animation!
        for i = 1, count do
            local lane = self.raceLanes[i]
            if lane and lane.model and lane.model.SetAnimation then
                lane.model._fgIdleAnim = ANIM_RUN
                lane.model:SetAnimation(ANIM_RUN)
            end
        end

        local subPerTick = 20 -- 20 x 0.03s = 0.60s per synced race tick!
        local totalFrames = totalTicks * subPerTick
        local frame = 0
        local lastAnnTick = 0
        local activeEvTexts = {}

        self.raceAnimTicker = FG:NewTicker(0.03, function()
            if self._raceRunId ~= runId then return end
            frame = frame + 1

            local curTick = math.min(totalTicks, math.floor((frame - 1) / subPerTick) + 1)
            local sub = ((frame - 1) % subPerTick + 1) / subPerTick

            -- Interpolate every mount smoothly between previous tick & current tick!
            local prog = {}
            local leaderIdx, leaderVal = 1, -1
            for i = 1, count do
                local r = race.racers[i]
                local pth = r and r.path or {}
                local p0 = (curTick > 1) and (pth[curTick - 1] or 0) or 0
                local p1 = pth[curTick] or p0
                local val = p0 + (p1 - p0) * sub
                prog[i] = val
                if val > leaderVal then leaderVal = val; leaderIdx = i end
            end

            -- Trigger surge/stumble popups & live announcer once per tick boundary
            if curTick ~= lastAnnTick then
                lastAnnTick = curTick
                activeEvTexts = {}
                local surgeWho, stumbleWho = nil, nil
                for i = 1, count do
                    local r = race.racers[i]
                    local ev = r and r.events and r.events[curTick] or 0
                    if ev == 1 then
                        activeEvTexts[i] = T:Hex("gold") .. surgeTags[((curTick + i) % #surgeTags) + 1] .. "|r"
                        if not surgeWho then surgeWho = i end
                    elseif ev == 2 then
                        activeEvTexts[i] = T:Hex("amber") .. stumbleTags[((curTick + i) % #stumbleTags) + 1] .. "|r"
                        if not stumbleWho then stumbleWho = i end
                    end
                end
                if surgeWho then
                    FG:PlaySound("RACE_SURGE")
                    local sp = players[surgeWho]
                    local smt = G:GetRaceMount(sp.mountId)
                    local slc = G:GetRaceLaneColor(surgeWho)
                    local smName = (sp.mountName and sp.mountName ~= "") and sp.mountName or smt.name
                    if self.raceAnnouncerTxt then
                        self.raceAnnouncerTxt:SetText(string.format("%s%s|r (%s) hits a %sTURBO SURGE!|r", slc.hex, smName, FG:ShortName(sp.name), T:Hex("gold")))
                    end
                elseif stumbleWho then
                    FG:PlaySound("RACE_STUMBLE")
                    local sp = players[stumbleWho]
                    local smt = G:GetRaceMount(sp.mountId)
                    local slc = G:GetRaceLaneColor(stumbleWho)
                    local smName = (sp.mountName and sp.mountName ~= "") and sp.mountName or smt.name
                    if self.raceAnnouncerTxt then
                        self.raceAnnouncerTxt:SetText(string.format("%s%s|r (%s) %sstumbled on the track!|r", slc.hex, smName, FG:ShortName(sp.name), T:Hex("amber")))
                    end
                else
                    local lp = players[leaderIdx]
                    if lp and self.raceAnnouncerTxt then
                        local lmt = G:GetRaceMount(lp.mountId)
                        local llc = G:GetRaceLaneColor(leaderIdx)
                        local lmName = (lp.mountName and lp.mountName ~= "") and lp.mountName or lmt.name
                        self.raceAnnouncerTxt:SetText(string.format("%s%s|r (%s) leads the pack!", llc.hex, lmName, FG:ShortName(lp.name)))
                    end
                end
            end

            local isDone = (frame >= totalFrames)
            local winIdx = isDone and (race.winnerIdx or leaderIdx) or nil
            if isDone then
                activeEvTexts = {}
                activeEvTexts[winIdx] = T:Hex("gold") .. "1ST PLACE!|r"
                for i = 1, count do
                    local lane = self.raceLanes[i]
                    if lane and lane.model and lane.model.SetAnimation then
                        lane.model._fgIdleAnim = ANIM_STAND
                        lane.model:SetAnimation((i == winIdx) and ANIM_CHEER or ANIM_STAND)
                    end
                end
                local wp = players[winIdx]
                if wp and self.raceAnnouncerTxt then
                    local wmt = G:GetRaceMount(wp.mountId)
                    local wlc = G:GetRaceLaneColor(winIdx)
                    local wmName = (wp.mountName and wp.mountName ~= "") and wp.mountName or wmt.name
                    self.raceAnnouncerTxt:SetText(string.format("%sPHOTO FINISH!|r %s\"%s\"|r (%s) wins the Mount Derby!", T:Hex("emerald"), wlc.hex, wmName, FG:ShortName(wp.name)))
                end
                self._finishedRaceSession = st.sessionId or 0
                self.raceAnimTicker = nil
            end

            self:LayoutRaceTrack(players, prog, not isDone, winIdx, activeEvTexts)
        end, totalFrames)
    end)
end

function UI:RefreshStageRace(st)
    if self.raceAnimTicker or self._racePendingStart then return end
    local G = FG.Games
    local rc = st.race
    local players = G:GetSeatPlayers(false)
    local prog = {}
    local winIdx = nil
    local evTxt = nil

    if rc and rc.racers and (st.phase == FG.PHASE.PAYOUT or self._finishedRaceSession == st.sessionId) then
        winIdx = rc.winnerIdx or 1
        for i = 1, #players do
            local r = rc.racers[i]
            prog[i] = (r and r.path and r.path[#r.path]) or 50
        end
        evTxt = { [winIdx] = FG.Theme:Hex("gold") .. "1ST PLACE!|r" }
        local wp = players[winIdx]
        if wp and self.raceAnnouncerTxt then
            local wlc = G:GetRaceLaneColor(winIdx)
            local wmName = (wp.mountName and wp.mountName ~= "") and wp.mountName or G:GetRaceMount(wp.mountId).name
            self.raceAnnouncerTxt:SetText(wlc.hex .. "\"" .. wmName .. "\"|r (" .. FG:ShortName(wp.name) .. ") " .. FG.Theme:Hex("emerald") .. "won the Mount Derby!|r")
        end
    else
        for i = 1, #players do prog[i] = 0 end
        if self.raceAnnouncerTxt then
            self.raceAnnouncerTxt:SetText("Mounts lining up at the gate...")
        end
    end

    self:LayoutRaceTrack(players, prog, false, winIdx, evTxt)
    if self._loadedRaceSession ~= st.sessionId then
        local ok = self:LoadRaceModels(players, ANIM_STAND)
        if ok then self._loadedRaceSession = st.sessionId end
    end
end
