-- Gamble Mate: Main Gambling Table Window ("Obsidian & Gilt" Modern UI)
local _, FG = ...

local UI = {}
FG.UI_Main = UI

local STAGE_W = 640
local STAGE_H = 236
local ROSTER_VISIBLE = 18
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

local function PlayerWonPayout(st, player)
    return st.phase == FG.PHASE.PAYOUT and player ~= nil and player.status ~= "NEXT" and (player.net or 0) > 0
end

local function FormatTotePayout(tote)
    local amount = FG:FormatMoneyPlain(tote.pay)
    if tote.maxPay and tote.maxPay > tote.pay then
        return amount .. "–" .. FG:FormatMoneyPlain(tote.maxPay)
    end
    return string.format("%s (%.1fx)", amount, tote.mult)
end

---------------------------------------------------------------------
-- Initialization & Public Show/Hide API
---------------------------------------------------------------------
function UI:Init()
    self.selectedGame = FG:GetSetting("lastGame", (FG.Games and FG.Games.state and FG.Games.state.game) or FG.GAMES.TUG)
    if not FG:IsActiveGame(self.selectedGame) then self.selectedGame = FG.GAMES.TUG end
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
    FG:RegisterCallback("TUG_STARTED", function(tug) self:OnTugStarted(tug) end)
    FG:RegisterCallback("TUG_TICK", function(tug) self:OnTugTick(tug) end)
    FG:RegisterCallback("TUG_LOCAL_PULL", function(key, mySide, nextKey, totalPulls) self:OnTugLocalPull(key, mySide, nextKey, totalPulls) end)
    FG:RegisterCallback("ROUND_SETTLED", function(st)
        local isParticipant = FG.Games and (FG.Games:IsHost() or FG.Games:GetMyPlayerEntry() ~= nil)
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (FG:IsHideOnCombat() and FG:IsAnyMemberInCombat())
        if isParticipant and not inCombat and self.frame and not self.frame:IsShown() then
            self.frame:Show()
        end
        self:Refresh()
        if self.frame and self.frame:IsShown() then
            self:TriggerRoundSettledCelebration(st)
        end
    end)

    FG:RegisterCallback("COMBAT_STATE_CHANGED", function(inCombat, who)
        self:HandleCombatVisibility(inCombat, who)
    end)
    FG:RegisterCallback("COMBAT_PAUSE_CHANGED", function(paused, who)
        self:UpdateStageAnimationClock()
        if paused then
            self:SetTugKeyboardActive(false)
        end
        self:Refresh()
    end)
    FG:RegisterCallback("SETTINGS_UPDATED", function()
        if self.settingsPopover and self.settingsPopover:IsShown() then
            self.settingsPopover:Refresh()
        end
        self:Refresh()
    end)

    self:Refresh()
end

function UI:HandleCombatVisibility(inCombat, who)
    if inCombat then
        self:SetTugKeyboardActive(false)
        if FG:IsHideOnCombat() then
            local wasMain = (self.frame and self.frame:IsShown()) and true or false
            local wasStats = (FG.UI_Stats and FG.UI_Stats.frame and FG.UI_Stats.frame:IsShown()) and true or false
            if wasMain or wasStats then
                self._combatHidMain = self._combatHidMain or wasMain
                self._combatHidStats = self._combatHidStats or wasStats
                if wasMain and self.frame then self.frame:Hide() end
                if wasStats and FG.UI_Stats and FG.UI_Stats.frame then FG.UI_Stats.frame:Hide() end
                local whoShort = who and FG:ShortName(who) or "group"
                local pauseNote = (FG.Games and FG.Games:HasActiveSession()) and " & paused" or ""
                FG:Print(FG.COLORS.GOLD .. "Combat (" .. whoShort .. ") — Gamble Mate hidden" .. pauseNote .. " until combat ends.|r")
            end
        end
    else
        self:SetTugKeyboardActive(false)
        local restoreMain = self._combatHidMain
        local restoreStats = self._combatHidStats
        self._combatHidMain = false
        self._combatHidStats = false
        if restoreMain or restoreStats then
            if restoreMain and self.frame then
                self.frame:Show()
                self:Refresh()
            end
            if restoreStats and FG.UI_Stats and FG.UI_Stats.frame then
                FG.UI_Stats.frame:Show()
                FG.UI_Stats:Refresh()
            end
            local resumeNote = (FG.Games and FG.Games:HasActiveSession()) and " & resumed" or ""
            FG:Print(FG.COLORS.GREEN .. "Combat ended — Gamble Mate restored" .. resumeNote .. "!|r")
        end
        if not restoreMain then self:Refresh() end
    end
end

function UI:Toggle()
    if not self.frame then return end
    if self.frame:IsShown() then
        self:Hide()
    else
        self:Show()
    end
end

function UI:Show()
    if FG:IsHideOnCombat() and FG:IsAnyMemberInCombat() then return end
    self._combatHidMain = false
    if self.frame then
        self.frame:Show()
        self:Refresh()
        if not FG.simMode and FG:IsInRealGroup() and FG.Comm and FG.Comm.ScheduleAutoPing then
            local s, tot = FG.Comm:GetSyncedCount()
            if tot > 1 and s < tot then
                FG.Comm:ScheduleAutoPing(0.25)
            end
        end
    end
end

function UI:Hide()
    self._combatHidMain = false
    if self.frame then
        self.frame:Hide()
    end
end

function UI:DismissTablePopover()
    local popovers = { "pokerRaisePopover", "railPickPopover", "buyInPopover", "settingsPopover" }
    for _, key in ipairs(popovers) do
        local popover = self[key]
        if popover and popover:IsShown() then
            popover:Hide()
            return true
        end
    end
    return false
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
    die:SetSize(52, 52)

    -- Soft floor shadow underneath (shifts down & shrinks when die bounces in the air!)
    local sh = die:CreateTexture(nil, "BACKGROUND", nil, -8)
    sh:SetTexture("Interface\\Buttons\\WHITE8X8")
    sh:SetSize(52, 14)
    sh:SetPoint("BOTTOM", die, "BOTTOM", 3, -9)
    sh:SetVertexColor(0, 0, 0, 0.42)
    T:Circle(sh)
    die._shadow = sh

    -- 3D Extruded Right Side Bevel
    local sideR = die:CreateTexture(nil, "BACKGROUND", nil, -6)
    sideR:SetTexture("Interface\\Buttons\\WHITE8X8")
    sideR:SetPoint("TOPRIGHT", die, "TOPRIGHT", 5, -3)
    sideR:SetPoint("BOTTOMRIGHT", die, "BOTTOMRIGHT", 5, -5)
    sideR:SetWidth(5)
    sideR:SetVertexColor(0.68, 0.64, 0.56, 1)
    die._sideR = sideR

    -- 3D Extruded Bottom Side Bevel
    local sideB = die:CreateTexture(nil, "BACKGROUND", nil, -6)
    sideB:SetTexture("Interface\\Buttons\\WHITE8X8")
    sideB:SetPoint("BOTTOMLEFT", die, "BOTTOMLEFT", 3, -5)
    sideB:SetPoint("BOTTOMRIGHT", die, "BOTTOMRIGHT", 5, -5)
    sideB:SetHeight(5)
    sideB:SetVertexColor(0.56, 0.52, 0.45, 1)
    die._sideB = sideB

    -- Main Top Face with Ivory Gradient & Glossy Specular Highlight
    local fill = T:Fill(die, T.C.cardTop, "BACKGROUND", -5, 1)
    T:Gradient(fill, "VERTICAL", T.C.cardBot, T.C.cardTop)
    die._fill = fill
    die._border = T:Border(die, { 0, 0, 0, 0.45 }, 1, 1)
    die._glow = T:Glow(die, T.C.gold, 3, 0.35)

    local gloss = die:CreateTexture(nil, "ARTWORK", nil, 0)
    gloss:SetTexture("Interface\\Buttons\\WHITE8X8")
    gloss:SetPoint("TOPLEFT", die, "TOPLEFT", 2, -2)
    gloss:SetPoint("TOPRIGHT", die, "TOPRIGHT", -2, -2)
    gloss:SetHeight(14)
    T:Gradient(gloss, "VERTICAL", { 1, 1, 1, 0 }, { 1, 1, 1, 0.28 })

    local coords = {
        { -13,  13 }, { -13,   0 }, { -13, -13 },
        {   0,   0 },
        {  13,  13 }, {  13,   0 }, {  13, -13 },
    }
    die.pips = {}
    for i = 1, 7 do
        local pip = die:CreateTexture(nil, "OVERLAY")
        pip:SetSize(8, 8)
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
    f:RegisterEvent("DISPLAY_SIZE_CHANGED")
    f:RegisterEvent("UI_SCALE_CHANGED")
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            self:SetTugKeyboardActive(false)
        else
            if event == "PLAYER_REGEN_ENABLED" then self:SetTugKeyboardActive(false) end
            self:Refresh()
        end
    end)
    T:WindowShell(f)

    if FG.db and FG.db.settings and FG.db.settings.windowPos then
        local pos = FG.db.settings.windowPos
        f:ClearAllPoints()
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end

    local escape
    if UISpecialFrames then
        -- Register one Escape target for the table and its popovers. It stays
        -- available in combat without taking keyboard focus or hooking Blizzard.
        escape = CreateFrame("Frame", "GambleMateTableEscape", f)
        table.insert(UISpecialFrames, "GambleMateTableEscape")
        escape:SetScript("OnHide", function(target)
            if target:IsShown() or not f:IsShown() then return end
            if self:DismissTablePopover() then
                target:Show()
            else
                self:Hide()
            end
        end)
        f:SetScript("OnShow", function() escape:Show() end)
    end

    f:SetScript("OnHide", function()
        if escape then escape:Hide() end
        self:SetTugKeyboardActive(false)
        self:StopAllStageAnimations(true)
        if self.settingsPopover and self.settingsPopover:IsShown() then
            self.settingsPopover:Hide()
        end
        if self.buyInPopover and self.buyInPopover:IsShown() then
            self.buyInPopover:Hide()
        end
        if self.pokerRaisePopover and self.pokerRaisePopover:IsShown() then
            self.pokerRaisePopover:Hide()
        end
        if self.railPickPopover and self.railPickPopover:IsShown() then
            self.railPickPopover:Hide()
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
    self:BuildTugMeter(f)
    self:BuildBankView(f)
    self:BuildCelebrationOverlay(self.stageCard)
    self:BuildSimPlayerBar(f)

    f:Hide()
end

---------------------------------------------------------------------
-- Sim Player Control Dock (ONLY shown in Sim Player Mode, OUTSIDE real UI!)
---------------------------------------------------------------------
function UI:BuildSimPlayerBar(parent)
    local T = FG.Theme
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(704, 34)
    bar:SetPoint("TOP", parent, "BOTTOM", 0, -6)
    T:Shadow(bar, 4)
    T:Fill(bar, { 0.08, 0.06, 0.14, 0.96 }, "BACKGROUND", -5, 1)
    T:Border(bar, { T.C.violet[1], T.C.violet[2], T.C.violet[3], 0.72 }, 1, 1)

    local lbl = bar:CreateFontString(nil, "OVERLAY")
    lbl:SetFontObject(T.F.label)
    lbl:SetTextColor(T.C.violetText[1], T.C.violetText[2], T.C.violetText[3], 1)
    lbl:SetPoint("LEFT", bar, "LEFT", 12, 0)
    lbl:SetText("SIM PLAYER VIEW · BOT HOST: JAINA")
    bar.lbl = lbl

    local swBtn = T:Button(bar, "secondary", "S", "Switch Game", { width = 92, height = 22 })
    swBtn:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
    swBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:ResetLocalState()
        FG:FireCallback("STATE_UPDATED")
    end)
    swBtn:SetTooltip("Switch Game", "Close Jaina's simulated table and return to Setup to pick another game or raid size.")
    bar.switchBtn = swBtn

    local stakeBtn = T:Button(bar, "secondary", "S", "+5g Stakes", { width = 82, height = 22 })
    stakeBtn:SetPoint("RIGHT", swBtn, "LEFT", -6, 0)
    stakeBtn:SetScript("OnClick", function()
        FG:PlaySound("COIN")
        local cur = (FG.Games.state and FG.Games.state.betCopper) or 100000
        FG.Games:HostChangeBuyIn(cur + 50000)
    end)
    stakeBtn:SetTooltip("Simulate Host Raising Buy-In", "Have Bot Host Jaina raise stakes by +5g so you can see the real player alert!")
    bar.stakeBtn = stakeBtn

    local lobBtn = T:Button(bar, "secondary", "S", "Bot: Lobby", { width = 82, height = 22 })
    lobBtn:SetPoint("RIGHT", stakeBtn, "LEFT", -6, 0)
    lobBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:ReturnToLobby()
    end)
    lobBtn:SetTooltip("Bot Host: Return to Lobby", "Have Bot Host Jaina return the table to the Lobby.")
    bar.lobbyBtn = lobBtn

    local dealBtn = T:Button(bar, "violet", "S", "Bot: Deal", { width = 86, height = 22 })
    dealBtn:SetPoint("RIGHT", lobBtn, "LEFT", -6, 0)
    dealBtn:SetScript("OnClick", function()
        FG:PlaySound("START")
        local st = FG.Games.state
        if st and st.phase == FG.PHASE.PAYOUT then
            FG.Games:ReturnToLobby()
        else
            FG.Games:StartGame()
        end
    end)
    dealBtn:SetTooltip("Bot Host: Deal / Next Lobby", "In Lobby: force Bot Host Jaina to start the round. In Payout: return to the Lobby for fresh betting!")
    bar.dealBtn = dealBtn

    bar:Hide()
    self.simPlayerBar = bar
end

---------------------------------------------------------------------
-- Zone 1: Header Bar (h = 44)
---------------------------------------------------------------------
function UI:BuildHeader(f)
    local T = FG.Theme
    local hdr = T:HeaderBar(f, 44, function(win)
        self:Refresh()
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
    local gearBtn = T:IconButton(hdr, FG.ICONS.GEAR, 24, "Settings", "Toggle Stealth Mode, Hide & Pause on Combat, chat announcements, trade auto-fill, and sounds.")
    gearBtn:SetPoint("LEFT", simBtn, "RIGHT", 6, 0)
    local gearDot = T:StatusDot(gearBtn, "violet", 6)
    gearDot:SetPoint("TOPRIGHT", gearBtn, "TOPRIGHT", -1, -1)
    gearDot:Hide()
    gearBtn.stealthDot = gearDot
    self.gearBtn = gearBtn

    local popover = T:Popover("GambleMateSettingsPopover", gearBtn, 278, "Settings", {
        {
            label = "Stealth mode",
            help  = "Blocks all party/raid chat messages",
            get   = function() return FG:IsStealthMode() end,
            set   = function(v) FG:SetStealthMode(v) end,
        },
        {
            label = "Hide & pause on combat",
            help  = "Auto-hides UI & pauses on pulls",
            get   = function() return FG:IsHideOnCombat() end,
            set   = function(v) FG:SetHideOnCombat(v) end,
        },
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
            help  = "Cards, dice, and duel SFX",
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
    local closeBtn = T:CloseButton(hdr, function() self:Hide() end)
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

    local simCTA = T:Button(p, "primary", "L", "Host simulator", { width = 148 })
    simCTA:SetPoint("TOP", simSizeSeg, "BOTTOM", -144, -14)
    simCTA:SetScript("OnClick", function()
        FG:PlaySound("START")
        FG:ToggleSimMode(true, FG.simSize or 4, false)
    end)

    local plrCTA = T:Button(p, "gold", "L", "Player simulator", { width = 152 })
    plrCTA:SetPoint("LEFT", simCTA, "RIGHT", 10, 0)
    plrCTA:SetScript("OnClick", function()
        FG:PlaySound("START")
        FG:ToggleSimMode(true, FG.simSize or 4, true)
    end)
    plrCTA:SetTooltip("Simulate Player Experience", "Jaina (Bot Host) opens the table so you see the exact non-host Player UI, Deposits, Rail Betting, and Cash-Outs!")

    local ledCTA = T:Button(p, "secondary", "L", "Ledger", { width = 104, icon = FG.ICONS.BOOK })
    ledCTA:SetPoint("LEFT", plrCTA, "RIGHT", 10, 0)
    ledCTA:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if FG.UI_Stats then FG.UI_Stats:Show() end
    end)

    local hints = { "/gmate simplayer 40", "/gmate sim 40", "/gmate stats" }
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
    self.setupHelperTxt = helper

    -- In Sim Mode, let you toggle between testing as Host vs testing as a regular Player!
    local simRoleSeg = T:Segmented(p, 168, 20, {
        { id = false, label = "Sim: Host",   tooltip = "You host the table and control table settings & dealing." },
        { id = true,  label = "Sim: Player", tooltip = "Jaina (Bot Host) opens the table so you test the real non-host Player experience!" },
    }, function(val)
        FG.simAsPlayer = val and true or false
        self:RefreshSetupPanel()
    end, { gold = true, font = T.F.label })
    simRoleSeg:SetPoint("TOPRIGHT", p, "TOPRIGHT", -16, -8)
    simRoleSeg:Hide()
    self.setupSimRoleSeg = simRoleSeg

    -- Symmetrical 6-Game Grid (2 rows x 3 cards x 208px = 640px!)
    self.setupGameCards = {}
    for idx, gid in ipairs(FG.GAME_ORDER) do
        local info = FG.GAME_INFO[gid]
        local col = (idx - 1) % 3
        local row = math.floor((idx - 1) / 3)
        local cardW = 208
        local stepX = cardW + 8
        local icSz = 40
        local txtX = 62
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
        icBox:SetPoint("LEFT", card, "LEFT", 12, 0)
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
        if FG.simMode and FG.simAsPlayer then
            FG.Games:StartSimAsPlayerTable(self.selectedGame, copper)
        else
            FG.Games:ClaimHost(self.selectedGame, copper)
        end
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
    if self.setupHelperTxt then self.setupHelperTxt:SetShown(not FG.simMode) end
    if self.setupSimRoleSeg then
        self.setupSimRoleSeg:SetShown(FG.simMode and true or false)
        if FG.simMode then self.setupSimRoleSeg:SetSelected(FG.simAsPlayer and true or false) end
    end
    if self.hostBtn then
        if FG.simMode and FG.simAsPlayer then
            self.hostBtn:SetVariant("primary")
            self.hostBtn:SetLabel("Join Jaina's table")
        else
            self.hostBtn:SetVariant("gold")
            self.hostBtn:SetLabel("Host table")
        end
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
                T:SetMoneyText(row.balTxt, T:Hex("emerald") .. "Owes you |r" .. FG:FormatMoneyUI(owed, false, 11))
            elseif owed < 0 then
                T:SetMoneyText(row.balTxt, T:Hex("crimson") .. "You owe |r" .. FG:FormatMoneyUI(math.abs(owed), false, 11))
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
    gName:SetWidth(126)
    gName:SetWordWrap(false)
    bar.gameName = gName

    local phaseChip = T:Chip(bar, "LOBBY", "azure", { dot = true, height = 18 })
    phaseChip:SetPoint("RIGHT", bar, "LEFT", 258, 10)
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
    bar.statBet:EnableMouse(true)
    T:AttachTooltip(bar.statBet, "Buy-in", function() return FG:FormatMoneyPlain(FG.Games.state.betCopper or 0) .. " per round" end)
    bar.statBet:SetPoint("LEFT", bar, "LEFT", 268, 0)

    local changeBetBtn = T:Button(bar, "pill", "XS", "Edit", { width = 38, height = 18 })
    changeBetBtn:SetPoint("TOPRIGHT", bar.statBet, "TOPRIGHT", 0, 4)
    changeBetBtn:SetFrameLevel(bar.statBet:GetFrameLevel() + 2) -- above the tooltip area
    changeBetBtn:SetTooltip("Change Table Buy-In", "Raise or lower the buy-in between rounds. Alerts all players so they can opt in, top up, or cash out.", "ANCHOR_BOTTOM")
    changeBetBtn:Hide()
    bar.changeBetBtn = changeBetBtn

    -- Change Buy-In Popover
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
        onEscape    = function() bPop:Hide() end,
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
    bar.statPot:SetWidth(80)
    bar.statPot:SetPoint("LEFT", bar, "LEFT", 350, 0)

    bar.statPlayers = T:Stat(bar, "PLAYERS", "LEFT")
    bar.statPlayers:SetWidth(64)
    bar.statPlayers:SetPoint("LEFT", bar, "LEFT", 430, 0)

    -- Right controls: Roster Side-Drawer toggle + Post summary icon + End Table / Leave button
    local closeTbl = T:Button(bar, "danger", "S", "End Table", { width = 72, height = 24 })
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
    postBtn:SetPoint("RIGHT", closeTbl, "LEFT", -6, 0)
    postBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        FG.Games:AnnounceSummary(true)
    end)
    bar.postBtn = postBtn

    local rosterBtn = T:Button(bar, "pill", "S", "Roster", { width = 56, height = 24 })
    rosterBtn:SetPoint("RIGHT", postBtn, "LEFT", -6, 0)
    rosterBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local curOpen = self:IsRosterDrawerOpen()
        self.rosterDrawerPref = not curOpen
        self:Refresh()
    end)
    rosterBtn:SetTooltip("Toggle Players Drawer", "Open or close the side Players & Bank Management drawer (opens automatically for Host).", "ANCHOR_BOTTOM")
    bar.rosterBtn = rosterBtn

    bar:Hide()
    self.contextStrip = bar
end

function UI:IsRosterDrawerOpen()
    local isHost = (FG.Games and FG.Games:IsHost()) and true or false
    if self._lastRosterIsHost ~= isHost then
        self._lastRosterIsHost = isHost
        self.rosterDrawerPref = nil
    end
    if self.rosterDrawerPref ~= nil then
        return self.rosterDrawerPref and true or false
    end
    return isHost and UIParent:GetWidth() >= 1080
end

function UI:RefreshContextStrip(st)
    local T = FG.Theme
    local G = FG.Games
    local bar = self.contextStrip
    local info = FG.GAME_INFO[st.game] or { display = st.game, icon = FG.ICONS.COIN }

    bar.gameIcon:SetTexture(info.icon)
    bar.gameName:SetText((st.game == FG.GAMES.POKER and "Texas Hold'em") or info.display or info.name or st.game)

    if st.paused then
        bar.phaseChip:SetTone("amber")
        bar.phaseChip:SetText("PAUSED")
        bar.phaseChip:SetPulse(true)
    elseif st.phase == FG.PHASE.PLAYING then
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
    if st.paused then
        local whoP = (st.pausedBy and st.pausedBy ~= "") and (" (" .. FG:ShortName(st.pausedBy) .. ")") or ""
        hostLine = hostLine .. "  " .. T:Hex("amber") .. "COMBAT PAUSE" .. whoP .. "|r"
    elseif FG:IsStealthMode() then
        hostLine = hostLine .. "  " .. T:Hex("violet") .. "STEALTH|r"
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
    local pStr = tostring(pCount)
    if st.game == FG.GAMES.POKER then
        local seats = #G:GetSeatPlayers(false)
        pStr = seats .. "/" .. G:GetPokerMaxSeats() .. (pCount > seats and (" (+" .. (pCount - seats) .. ")") or "")
    end
    bar.closeTblBtn:SetEnabledState(isHost or st.phase == FG.PHASE.LOBBY)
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
        bar.closeTblBtn:SetTooltip("Leave Table", st.phase == FG.PHASE.LOBBY and "Leave your seat at the table." or "Available in Lobby", "ANCHOR_BOTTOM")
    end
    local showPost = isHost and not G.closingCashoutMode
    bar.postBtn:SetShown(showPost)
    if showPost then
        bar.postBtn:SetAlpha(FG:IsStealthMode() and 0.35 or 1.0)
    end
    if bar.rosterBtn then
        bar.rosterBtn:ClearAllPoints()
        if showPost then
            bar.rosterBtn:SetPoint("RIGHT", bar.postBtn, "LEFT", -6, 0)
        else
            bar.rosterBtn:SetPoint("RIGHT", bar.closeTblBtn, "LEFT", -6, 0)
        end
        bar.rosterBtn:SetActive(self:IsRosterDrawerOpen())
    end
end

---------------------------------------------------------------------
-- Zone 3: Expanded Stage Card (672 x 456 at y = -112)
--   Top:    640 x 236 Game Stage (stageInner)
--   Bottom: 640 x 194 Live Seating & Rail Backing Board (betBoard)
---------------------------------------------------------------------
function UI:BuildStageCard(parent)
    local T = FG.Theme
    local card = T:Card(parent, {})
    card:SetSize(672, 456)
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
    self:BuildStageBlackjack(card)
    self:BuildStageHoldem(inner)
    self:BuildStageDice(inner)
    self:BuildStageSlots(inner)
    self:BuildStageBattle(inner)
    self:BuildStageRace(inner)
    self:BuildStageTug(inner)

    -- Subtle divider separating Top Game Stage from Bottom Live Seating & Backing Board
    local bDiv = T:Line(card, true, STAGE_W, { 1, 1, 1, 0.10 })
    bDiv:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -252)
    self.betBoardDiv = bDiv
    self:BuildBetBoard(card)

    card:Hide()
end

---------------------------------------------------------------------
-- Zone 3H: Live Seating & Rail Backing Board (640 x 194 inside stageCard)
-- Shows EVERY active seat, WHO YOU are betting on, and WHO everyone else is betting on!
---------------------------------------------------------------------
function UI:BuildBetBoard(card)
    local T = FG.Theme
    local bd = CreateFrame("Frame", nil, card)
    bd:SetSize(STAGE_W, 194)
    bd:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -256)
    self.betBoard = bd

    -- Header bar (640 x 22): Bold "YOUR BET" status + Rail Pot chip + Role Toggle
    local hdr = CreateFrame("Frame", nil, bd)
    hdr:SetSize(STAGE_W, 22)
    hdr:SetPoint("TOPLEFT", bd, "TOPLEFT", 0, 0)

    local bTitle = hdr:CreateFontString(nil, "OVERLAY")
    bTitle:SetFontObject(T.F.h2)
    bTitle:SetPoint("LEFT", hdr, "LEFT", 0, 0)
    bTitle:SetWidth(420)
    bTitle:SetJustifyH("LEFT")
    bTitle:SetWordWrap(false)
    bd.title = bTitle

    local bRoleBtn = T:Button(hdr, "secondary", "S", "Move to Rail", { width = 92, height = 20 })
    bRoleBtn:SetPoint("RIGHT", hdr, "RIGHT", 0, 0)
    bRoleBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local meP = FG.Games:GetMyPlayerEntry()
        if not meP then return end
        FG.Games:RequestToggleRole(meP.role ~= "RAIL")
    end)
    bRoleBtn:Hide()
    bd.roleBtn = bRoleBtn

    local bSubChip = T:Chip(hdr, "CLICK A SEAT TO BACK", "azure", { height = 18 })
    bSubChip:SetPoint("RIGHT", bRoleBtn, "LEFT", -6, 0)
    bSubChip:Hide()
    bd.subChip = bSubChip

    -- Mode A: 9 Interactive Seat & Backers Cards (Blackjack 4, Derby 6, DR/Slots 8, Hold'em 9)
    bd.seatCards = {}
    for i = 1, 9 do
        local sc = CreateFrame("Button", nil, bd)
        sc:SetSize(154, 76)
        sc._bg = T:Fill(sc, { 0.05, 0.06, 0.09, 0.86 }, "BACKGROUND", -5, 1)
        sc._border = T:Border(sc, { 1, 1, 1, 0.12 }, 1, 1)
        sc._glow = T:Glow(sc, T.C.emerald, 2, 0.30)

        local stripe = sc:CreateTexture(nil, "ARTWORK", nil, 0)
        stripe:SetTexture("Interface\\Buttons\\WHITE8X8")
        stripe:SetPoint("TOPLEFT", sc, "TOPLEFT", 1, -1)
        stripe:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -1, -1)
        stripe:SetHeight(2)
        sc._stripe = stripe

        local badge = T:Chip(sc, "YOUR BET", "solidGold", { height = 15 })
        badge:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -5, -5)
        badge:Hide()
        sc.badge = badge

        local nameTxt = sc:CreateFontString(nil, "OVERLAY")
        nameTxt:SetFontObject(T.F.body)
        nameTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -6)
        nameTxt:SetJustifyH("LEFT")
        nameTxt:SetWordWrap(false)
        sc.nameTxt = nameTxt

        local statusTxt = sc:CreateFontString(nil, "OVERLAY")
        statusTxt:SetFontObject(T.F.small)
        statusTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        statusTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -23)
        statusTxt:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -8, -23)
        statusTxt:SetJustifyH("LEFT")
        statusTxt:SetWordWrap(false)
        sc.statusTxt = statusTxt

        local backersTxt = sc:CreateFontString(nil, "OVERLAY")
        backersTxt:SetFontObject(T.F.small)
        backersTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        backersTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -39)
        backersTxt:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -8, 5)
        backersTxt:SetJustifyH("LEFT")
        backersTxt:SetJustifyV("TOP")
        backersTxt:SetWordWrap(true)
        sc.backersTxt = backersTxt

        sc:SetScript("OnEnter", function(selfC)
            if selfC._canClick and not selfC._isMyBet then
                selfC._border:SetColor({ T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.95 })
                selfC._bg:SetVertexColor(0.09, 0.11, 0.16, 0.94)
            end
            if selfC._ttTitle then
                GameTooltip:SetOwner(selfC, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(selfC._ttTitle, 1, 0.92, 0.72)
                if selfC._ttBody then GameTooltip:AddLine(selfC._ttBody, 0.82, 0.86, 0.92, true) end
                GameTooltip:Show()
            end
        end)
        sc:SetScript("OnLeave", function(selfC)
            if selfC._idleBorder and not selfC._isMyBet then
                selfC._border:SetColor(selfC._idleBorder)
                selfC._bg:SetVertexColor(selfC._idleBg[1], selfC._idleBg[2], selfC._idleBg[3], selfC._idleBg[4])
            end
            GameTooltip:Hide()
        end)
        sc:SetScript("OnClick", function(selfC)
            if selfC._isOpenSeat then
                FG:PlaySound("CLICK")
                local meP = FG.Games:GetMyPlayerEntry()
                if not meP then
                    FG.Games:RequestJoin()
                elseif meP.role == "RAIL" then
                    FG.Games:RequestToggleRole(false)
                end
            elseif selfC._canClick and selfC._targetName then
                FG:PlaySound("CLICK")
                FG.Games:RequestSetRailTarget(selfC._targetName)
            end
        end)
        sc:Hide()
        bd.seatCards[i] = sc
    end

    -- Mode B: 2 Battle Arena Side-Backer Cards (315 x 164 each)
    bd.battleSides = {}
    for s = 1, 2 do
        local isL = (s == 1)
        local sCol = isL and T.C.crimson or T.C.azure
        local bc = CreateFrame("Button", nil, bd)
        bc:SetSize(315, 164)
        bc:SetPoint("TOPLEFT", bd, "TOPLEFT", isL and 0 or 325, -28)
        bc._bg = T:Fill(bc, { 0.05, 0.06, 0.09, 0.82 }, "BACKGROUND", -5, 1)
        bc._border = T:Border(bc, { sCol[1], sCol[2], sCol[3], 0.45 }, 1, 1)
        bc._glow = T:Glow(bc, T.C.emerald, 2, 0.30)
        bc._sideCol = sCol

        local topLine = bc:CreateTexture(nil, "ARTWORK", nil, 0)
        topLine:SetTexture("Interface\\Buttons\\WHITE8X8")
        topLine:SetPoint("TOPLEFT", bc, "TOPLEFT", 1, -1)
        topLine:SetPoint("TOPRIGHT", bc, "TOPRIGHT", -1, -1)
        topLine:SetHeight(2)
        topLine:SetVertexColor(sCol[1], sCol[2], sCol[3], 0.90)
        bc._topLine = topLine

        local bHdr = bc:CreateFontString(nil, "OVERLAY")
        bHdr:SetFontObject(T.F.h2)
        bHdr:SetPoint("TOPLEFT", bc, "TOPLEFT", 10, -8)
        bHdr:SetWidth(200)
        bHdr:SetJustifyH("LEFT")
        bHdr:SetWordWrap(false)
        bc.hdrTxt = bHdr

        local bChip = T:Chip(bc, "YOUR BET", "solidGold", { height = 16 })
        bChip:SetPoint("TOPRIGHT", bc, "TOPRIGHT", -8, -7)
        bChip:Hide()
        bc.pickChip = bChip

        local bOdds = bc:CreateFontString(nil, "OVERLAY")
        bOdds:SetFontObject(T.F.small)
        bOdds:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
        bOdds:SetPoint("TOPLEFT", bc, "TOPLEFT", 10, -26)
        bOdds:SetWidth(295)
        bOdds:SetJustifyH("LEFT")
        bOdds:SetWordWrap(false)
        bc.oddsTxt = bOdds

        local bList = bc:CreateFontString(nil, "OVERLAY")
        bList:SetFontObject(T.F.small)
        bList:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        bList:SetPoint("TOPLEFT", bc, "TOPLEFT", 10, -44)
        bList:SetPoint("BOTTOMRIGHT", bc, "BOTTOMRIGHT", -10, 8)
        bList:SetJustifyH("LEFT")
        bList:SetJustifyV("TOP")
        bList:SetWordWrap(true)
        bc.listTxt = bList

        bc:SetScript("OnClick", function()
            local st = FG.Games and FG.Games.state
            if st and (st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT) then
                FG:PlaySound("CLICK")
                FG.Games:RequestPickSide(s)
            end
        end)
        bc:Hide()
        bd.battleSides[s] = bc
    end

    -- Mode C: 12 High Roll Open Leaderboard Tiles (3 cols x 4 rows of 208 x 37)
    bd.diceTiles = {}
    for i = 1, 12 do
        local col = (i - 1) % 3
        local row = math.floor((i - 1) / 3)
        local dt = CreateFrame("Frame", nil, bd)
        dt:SetSize(208, 37)
        dt:SetPoint("TOPLEFT", bd, "TOPLEFT", col * 216, -28 - row * 42)
        dt._bg = T:Fill(dt, { 0.05, 0.06, 0.09, 0.80 }, "BACKGROUND", -5, 1)
        dt._border = T:Border(dt, { 1, 1, 1, 0.10 }, 1, 1)

        local dRank = dt:CreateFontString(nil, "OVERLAY")
        dRank:SetFontObject(T.F.small)
        dRank:SetPoint("LEFT", dt, "LEFT", 8, 0)
        dRank:SetWidth(24)
        dRank:SetJustifyH("LEFT")
        dt.rankTxt = dRank

        local dName = dt:CreateFontString(nil, "OVERLAY")
        dName:SetFontObject(T.F.small)
        dName:SetPoint("LEFT", dRank, "RIGHT", 2, 0)
        dName:SetWidth(118)
        dName:SetJustifyH("LEFT")
        dName:SetWordWrap(false)
        dt.nameTxt = dName

        local dVal = dt:CreateFontString(nil, "OVERLAY")
        dVal:SetFontObject(T.F.num)
        dVal:SetPoint("RIGHT", dt, "RIGHT", -8, 0)
        dVal:SetJustifyH("RIGHT")
        dt.valTxt = dVal

        dt:Hide()
        bd.diceTiles[i] = dt
    end
end

function UI:RefreshBetBoard(st)
    local T = FG.Theme
    local G = FG.Games
    local bd = self.betBoard
    if not bd or not st then return end

    -- Blackjack uses ONE unified full-felt stage during Playing & Payout (no duplicate bottom seats!)
    local hideForBJ = (st.phase ~= FG.PHASE.LOBBY and st.game == FG.GAMES.BLACKJACK)
    bd:SetShown(not hideForBJ)
    if self.betBoardDiv then self.betBoardDiv:SetShown(not hideForBJ) end
    if hideForBJ then return end

    for i = 1, 9 do bd.seatCards[i]:Hide() end
    for s = 1, 2 do bd.battleSides[s]:Hide() end
    for i = 1, 12 do bd.diceTiles[i]:Hide() end
    bd.roleBtn:Hide()
    bd.subChip:Hide()

    local me = G:GetMyPlayerEntry()
    local isMeRail = (me ~= nil and me.role == "RAIL")

    -- Mode B: 2-Side Backers / Teams Board (Battle Arena AND Tug of War!)
    if st.game == FG.GAMES.BATTLE or st.game == FG.GAMES.TUG then
        local isTug = (st.game == FG.GAMES.TUG)
        local f1Info, f2Info, odds
        if isTug then
            f1Info = { name = "Team Crimson", color = "|cFFFF5C5C" }
            f2Info = { name = "Team Azure",   color = "|cFF4DA6FF" }
            odds = nil
        else
            local m = G:GetBattleMatchup((st.battle and st.battle.matchupId) or st.battleMatchup)
            f1Info, f2Info = m.f1, m.f2
            odds = G:GetBattleImpliedPayouts() or { c1 = 0, c2 = 0, mult1 = 0, mult2 = 0, pay1 = 0, pay2 = 0 }
        end
        local s1, s2 = {}, {}
        local r1, r2 = 0, 0
        local entry = G:GetRoundEntryCopper()
        for _, pl in ipairs(st.players or {}) do
            local target = (pl.side == 2) and s2 or s1
            if FG:IsMe(pl.name) then
                table.insert(target, 1, pl)
            else
                table.insert(target, pl)
            end
            local active = (st.phase == FG.PHASE.PLAYING) or (pl.nextVote ~= "SKIP" and pl.nextVote ~= "CASH" and (pl.name == st.host or (pl.bankCopper or 0) >= entry))
            if active then
                if pl.side == 2 then r2 = r2 + 1 else r1 = r1 + 1 end
            end
        end
        if isTug then
            local even = (r1 >= 1 and r1 == r2)
            if me and me.nextVote == "SKIP" and st.phase == FG.PHASE.LOBBY then
                bd.title:SetText(T:Hex("amber") .. "SITTING OUT|r " .. T:Hex("muted") .. "· Click either team to jump back in! (" .. r1 .. " vs " .. r2 .. ")|r")
            elseif me then
                local myF = (me.side == 2) and f2Info or f1Info
                local balTag = even and (T:Hex("emerald") .. " · EVEN (" .. r1 .. "v" .. r2 .. ")|r") or (T:Hex("crimson") .. " · UNEVEN (" .. r1 .. "v" .. r2 .. ")|r")
                bd.title:SetText(T:Hex("emerald") .. "YOUR TEAM:|r " .. myF.color .. myF.name .. "|r" .. balTag)
            else
                local balTag = even and (T:Hex("emerald") .. "EVEN (" .. r1 .. "v" .. r2 .. ")|r") or (T:Hex("crimson") .. "UNEVEN (" .. r1 .. "v" .. r2 .. ")|r")
                bd.title:SetText(T:Hex("text") .. "TUG OF WAR TEAMS|r · " .. balTag)
            end
        elseif me then
            local myF = (me.side == 2) and f2Info or f1Info
            bd.title:SetText(T:Hex("emerald") .. "YOUR BET:|r " .. myF.color .. myF.name .. "|r " .. T:Hex("muted") .. "· " .. #(st.players or {}) .. " total backers|r")
        else
            bd.title:SetText(T:Hex("text") .. "BATTLE ARENA BACKERS|r " .. T:Hex("muted") .. "· " .. #(st.players or {}) .. " total|r")
        end
        if st.phase == FG.PHASE.LOBBY then
            bd.subChip:ClearAllPoints()
            bd.subChip:SetPoint("RIGHT", bd, "TOPRIGHT", 0, -11)
            if isTug and not (r1 >= 1 and r1 == r2) then
                bd.subChip:SetTone("crimson")
                bd.subChip:SetText("MUST BE EVEN TEAMS!")
            else
                bd.subChip:SetTone("gold")
                bd.subChip:SetText(isTug and "CLICK A TEAM TO SWITCH" or "CLICK A SIDE TO SWITCH")
            end
            bd.subChip:Show()
        elseif st.phase == FG.PHASE.PAYOUT then
            bd.subChip:ClearAllPoints()
            bd.subChip:SetPoint("RIGHT", bd, "TOPRIGHT", 0, -11)
            bd.subChip:SetTone("neutral")
            bd.subChip:SetText(isTug and "TUG RESULTS" or "DUEL RESULTS")
            bd.subChip:Show()
        end

        local function PaintSide(idx, fighter, list, mult, pay, activeCnt)
            local bc = bd.battleSides[idx]
            local isMySide = (me ~= nil and ((me.side or 1) == idx))
            local winSide = isTug and (st.tug and st.tug.winnerSide) or (st.battle and st.battle.winnerSide)
            local isWin = (st.phase == FG.PHASE.PAYOUT and winSide == idx)
            bc.hdrTxt:SetText(fighter.color .. fighter.name .. "|r " .. T:Hex("muted") .. "(" .. (isTug and activeCnt or #list) .. ")|r")
            local oddsStr
            if isTug then
                local bet = st.betCopper or 0
                local winPay = G:ComputePvpDistribution(bet * 2, 1)
                local tugMult = (bet > 0) and (winPay / bet) or 0
                oddsStr = (activeCnt > 0) and string.format("%.1fx (%s) · %d ready", tugMult, FG:FormatMoneyPlain(winPay), activeCnt) or "Click to join side"
            else
                oddsStr = (mult and mult > 0) and string.format("Implied %.1fx (%s)", mult, FG:FormatMoneyPlain(pay or 0)) or "Even odds"
            end
            bc.oddsTxt:SetText(oddsStr)
            if isWin then
                bc.pickChip:SetTone("solidGold"); bc.pickChip:SetText(isMySide and PlayerWonPayout(st, me) and "YOU WON!" or "WINNERS"); bc.pickChip:Show()
            elseif isMySide then
                bc.pickChip:SetTone("emerald"); bc.pickChip:SetText(isTug and "YOUR TEAM" or "YOUR BET"); bc.pickChip:Show()
            else
                bc.pickChip:Hide()
            end
            bc._border:SetColor((isMySide or isWin) and T.C.emerald or { bc._sideCol[1], bc._sideCol[2], bc._sideCol[3], 0.45 })
            bc._border:SetThickness((isMySide or isWin) and 2 or 1)
            bc._glow:SetShown(isMySide or isWin, false)
            if #list == 0 then
                bc.listTxt:SetText(T:Hex("muted") .. "No players yet — click to join " .. fighter.name .. "!|r")
            else
                local parts = {}
                for k = 1, math.min(18, #list) do
                    local pl = list[k]
                    local outTag = (st.phase == FG.PHASE.LOBBY and pl.nextVote == "SKIP") and (T:Hex("amber") .. " (OUT)|r") or ""
                    if FG:IsMe(pl.name) then
                        table.insert(parts, T:Hex("gold") .. "YOU|r" .. outTag)
                    else
                        local r, g, b = FG:GetClassColorRGB(pl.name)
                        table.insert(parts, string.format("|cFF%02X%02X%02X%s|r%s", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255), FG:ShortName(pl.name), outTag))
                    end
                end
                if #list > 18 then
                    table.insert(parts, T:Hex("muted") .. "+" .. (#list - 18) .. " more|r")
                end
                bc.listTxt:SetText(table.concat(parts, ", "))
            end
            bc:Show()
        end
        PaintSide(1, f1Info, s1, odds and odds.mult1, odds and odds.pay1, r1)
        PaintSide(2, f2Info, s2, odds and odds.mult2, odds and odds.pay2, r2)
        return
    end

    -- Mode C: High Roll 40-Man Live Open Roll Board
    if st.game == FG.GAMES.DICE then
        local allP = {}
        local rolledCnt = 0
        for _, pl in ipairs(st.players or {}) do
            table.insert(allP, pl)
            if pl.roll ~= nil then rolledCnt = rolledCnt + 1 end
        end
        table.sort(allP, function(a, b)
            local ra, rb = a.roll or -1, b.roll or -1
            if ra ~= rb then return ra > rb end
            if FG:IsMe(a.name) ~= FG:IsMe(b.name) then return FG:IsMe(a.name) end
            return a.name < b.name
        end)
        bd.title:SetText(string.format("%sOPEN HIGH ROLL BOARD|r %s· %d/%d rolled|r", T:Hex("gold"), T:Hex("muted"), rolledCnt, #allP))
        if #allP > 12 then
            bd.subChip:ClearAllPoints()
            bd.subChip:SetPoint("RIGHT", bd, "TOPRIGHT", 0, -11)
            bd.subChip:SetTone("neutral")
            bd.subChip:SetText("TOP 12 OF " .. #allP)
            bd.subChip:Show()
        end

        -- Guarantee YOU always appear in the 12-tile board even in a 40-man raid!
        local shown = {}
        local meShown = false
        for i = 1, math.min(12, #allP) do
            shown[i] = { p = allP[i], rank = i }
            if FG:IsMe(allP[i].name) then meShown = true end
        end
        if not meShown and me then
            for i = 13, #allP do
                if FG:IsMe(allP[i].name) then
                    shown[12] = { p = allP[i], rank = i }
                    break
                end
            end
        end

        for i = 1, #shown do
            local dt = bd.diceTiles[i]
            local pl = shown[i].p
            local rk = shown[i].rank
            local isMeRow = FG:IsMe(pl.name)
            local isWin = PlayerWonPayout(st, pl)
            dt.rankTxt:SetText((pl.roll ~= nil) and (((rk == 1) and T:Hex("gold") or T:Hex("muted")) .. "#" .. rk .. "|r") or (T:Hex("muted") .. "·|r"))
            local r, g, b = FG:GetClassColorRGB(pl.name)
            dt.nameTxt:SetTextColor(r, g, b, 1)
            dt.nameTxt:SetText(isMeRow and (T:Hex("gold") .. "YOU|r (" .. FG:FirstName(pl.name) .. ")") or FG:ShortName(pl.name))
            if pl.roll ~= nil then
                dt.valTxt:SetText(((rk == 1 or isWin) and T:Hex("gold") or T:Hex("text")) .. tostring(pl.roll) .. "|r")
            else
                dt.valTxt:SetText(T:Hex("muted") .. "Waiting|r")
            end
            dt._border:SetColor(isWin and T.C.gold or (isMeRow and T.C.emerald or { 1, 1, 1, 0.10 }))
            dt._border:SetThickness((isWin or isMeRow) and 2 or 1)
            dt:Show()
        end
        return
    end

    -- Mode A: Capped Games (Blackjack 4, Mount Derby 6, Deathroll 8, Slots 8, Texas Hold'em 5)
    local seats = G:GetSeatPlayers(false)
    local rails = G:GetRailPlayers(false)
    local maxS = G:GetMaxActiveSeats(st.game)
    local isRace = (st.game == FG.GAMES.RACE)
    local canLive = G:CanLiveSwitchRailPick()
    local isPreFlop = (st.phase == FG.PHASE.PLAYING and st.game == FG.GAMES.POKER and canLive)
    local curTurn = G:GetCurrentTurnPlayer()
    local isHouseBetBehind = (st.game == FG.GAMES.BLACKJACK or st.game == FG.GAMES.SLOTS)

    -- Bold, crystal-clear Board Header showing YOUR EXACT SIDE BET / TOTE PAYOUT or YOUR SEAT!
    local isToteGame = (st.game == FG.GAMES.RACE or st.game == FG.GAMES.DEATHROLL)
    local isSittingOut = (me ~= nil and (st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT) and me.nextVote == "SKIP")
    if isSittingOut then
        local instruction = ""
        if st.phase == FG.PHASE.LOBBY then
            local action = isMeRail and (isRace and "any horse" or "any card") or "Lock Bet"
            instruction = " " .. T:Hex("muted") .. "· Click " .. action .. " to jump back in!|r"
        end
        bd.title:SetText(T:Hex("amber") .. "SITTING OUT THIS ROUND|r" .. instruction)
    elseif isMeRail then
        local tgt = me.backTarget and G:GetPlayerEntry(me.backTarget) or nil
        local tgtLabel = tgt and FG:ShortName(tgt.name) or "None"
        local oddsNote = ""
        if isRace and tgt then
            local tIdx = G:GetPlayerSeatIndex(tgt.name) or 1
            local lc = G:GetRaceLaneColor(tIdx)
            local mName = (tgt.mountName and tgt.mountName ~= "") and tgt.mountName or G:GetRaceMount(tgt.mountId).name
            local tote = G:GetSeatToteOdds(tgt.name)
            tgtLabel = string.format("%s#%d \"%s\"|r", lc.hex, tIdx, mName)
            if tote.pay > 0 then
                oddsNote = string.format(" %s· Pays %s (%.1fx)|r %s(Pot %s)|r", T:Hex("gold"), FG:FormatMoneyPlain(tote.pay), tote.mult, T:Hex("muted"), FG:FormatMoneyPlain(tote.pot))
            end
        elseif st.game == FG.GAMES.DEATHROLL and tgt then
            local tote = G:GetSeatToteOdds(tgt.name)
            tgtLabel = T:Hex("gold") .. tgtLabel .. "|r"
            if tote.pay > 0 then
                oddsNote = " " .. T:Hex("gold") .. "· Pays " .. FormatTotePayout(tote) .. "|r"
            end
        else
            tgtLabel = T:Hex("gold") .. tgtLabel .. "|r"
        end
        local qSuffix = (me.nextBackTarget and me.nextBackTarget ~= "")
            and (" " .. T:Hex("azure") .. "· Next: " .. FG:FirstName(me.nextBackTarget) .. "|r") or ""
        local pref = isPreFlop and (T:Hex("gold") .. "PRE-FLOP SIDE BET:|r ")
            or (isHouseBetBehind and (T:Hex("emerald") .. "BET BEHIND:|r ") or (T:Hex("emerald") .. "SIDE BET:|r "))
        bd.title:SetText(pref .. tgtLabel .. oddsNote .. qSuffix)
    elseif me then
        local mySeatIdx = G:GetPlayerSeatIndex(me.name) or 1
        local myBackers = G:GetRailBackers(me.name)
        local backNote = (#myBackers > 0)
            and (T:Hex("azure") .. " · " .. #myBackers .. (#myBackers == 1 and " side bettor on YOU" or " side bettors on YOU") .. "|r")
            or (T:Hex("muted") .. " · " .. #seats .. "/" .. maxS .. (isRace and " racers" or " seats") .. (#rails > 0 and (" · " .. #rails .. " side bettors") or "") .. "|r")
        bd.title:SetText(T:Hex("gold") .. (isRace and "YOUR LANE #" or "YOUR SEAT #") .. mySeatIdx .. "|r" .. backNote)
    else
        bd.title:SetText(string.format("%s%s (%d/%d)|r %s· Click any %s to side bet!|r", T:Hex("text"), isRace and "RACERS" or "ACTIVE SEATS", #seats, maxS, T:Hex("muted"), isRace and "horse" or "seat"))
    end

    -- Optional Role Toggle Button right on the board header (in Lobby only — Payout is clean results!)
    local showRoleBtn = (me ~= nil and st.phase == FG.PHASE.LOBBY)
    if showRoleBtn then
        if isMeRail then
            local canTakeSeat = (#seats < maxS) or G:CanTakeSimSeat()
            bd.roleBtn:SetVariant(canTakeSeat and "primary" or "secondary")
            bd.roleBtn:SetLabel(canTakeSeat and "Take Seat" or (maxS .. "/" .. maxS .. " Full"))
            bd.roleBtn:SetEnabledState(canTakeSeat)
            bd.roleBtn:SetTooltip("Take Active Seat", canTakeSeat and "Move into an active seat." or ("All " .. maxS .. " active seats are full. Click any card below to place your side bet!"))
        else
            bd.roleBtn:SetVariant("secondary")
            bd.roleBtn:SetLabel("Side Bet")
            bd.roleBtn:SetEnabledState(#seats > 1)
            bd.roleBtn:SetTooltip("Switch to Side Betting", "Give up your active seat and place a side bet on any player instead.")
        end
        bd.roleBtn:Show()
    end

    -- Right status chip
    bd.subChip:ClearAllPoints()
    if showRoleBtn then
        bd.subChip:SetPoint("RIGHT", bd.roleBtn, "LEFT", -6, 0)
    else
        bd.subChip:SetPoint("RIGHT", bd, "TOPRIGHT", 0, -11)
    end
    local rPot = G:GetRailPotCopper()
    if st.phase == FG.PHASE.PAYOUT then
        bd.subChip:SetTone("neutral")
        bd.subChip:SetText("ROUND RESULTS")
        bd.subChip:Show()
    elseif st.game == FG.GAMES.POKER and rPot > 0 then
        bd.subChip:SetTone("azure")
        bd.subChip:SetText("SIDE POOL " .. FG:FormatMoneyPlain(rPot) .. " +20% POT")
        bd.subChip:Show()
    elseif st.phase == FG.PHASE.LOBBY and (isMeRail or not me) then
        bd.subChip:SetTone("gold")
        bd.subChip:SetText(isRace and "CLICK A HORSE TO BET" or "CLICK A CARD TO BET")
        bd.subChip:Show()
    elseif isMeRail then
        bd.subChip:SetTone(canLive and "gold" or "azure")
        bd.subChip:SetText(canLive and "CLICK A CARD TO BET" or "CLICK TO QUEUE NEXT")
        bd.subChip:Show()
    elseif isToteGame and #rails > 0 then
        bd.subChip:SetTone("gold")
        bd.subChip:SetText("TOTE POOL " .. FG:FormatMoneyPlain(st.potCopper or 0))
        bd.subChip:Show()
    end

    -- Include 1 clickable "+ OPEN SEAT" card whenever an active seat is open in LOBBY!
    local showOpenSlot = (#seats < maxS) and (st.phase == FG.PHASE.LOBBY)
    local cnt = math.min(9, #seats + (showOpenSlot and 1 or 0))
    if cnt == 0 then return end
    local cols, rows, cardW, cardH, gapX, gapY
    if cnt <= 4 then
        cols, rows, cardW, cardH, gapX, gapY = cnt, 1, 154, 158, 8, 0
    elseif cnt <= 6 then
        cols, rows, cardW, cardH, gapX, gapY = 3, 2, 208, 76, 8, 8
    elseif cnt <= 8 then
        cols, rows, cardW, cardH, gapX, gapY = 4, 2, 154, 76, 8, 8
    else
        cols, rows, cardW, cardH, gapX, gapY = 3, 3, 208, 50, 8, 6
    end
    local totalGridW = cols * cardW + (cols - 1) * gapX
    local startX = math.floor((STAGE_W - totalGridW) / 2)
    local compact = (cardH <= 54)

    for i = 1, cnt do
        local sc = bd.seatCards[i]
        local sp = seats[i]
        local c = (i - 1) % cols
        local r = math.floor((i - 1) / cols)
        sc:SetSize(cardW, cardH)
        sc:ClearAllPoints()
        sc:SetPoint("TOPLEFT", bd, "TOPLEFT", startX + c * (cardW + gapX), -28 - r * (cardH + gapY))

        if not sp then
            -- Render "+ OPEN SEAT" Card so players immediately see & click an available seat!
            local openCount = maxS - #seats
            local canTake = (not me) or isMeRail
            sc._isOpenSeat = canTake
            sc._canClick = canTake
            sc._targetName = nil
            sc._isMyBet = false
            sc._stripe:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], canTake and 0.85 or 0.35)
            sc._idleBorder = canTake and { T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.55 } or { 1, 1, 1, 0.14 }
            sc._idleBg = { 0.04, 0.07, 0.06, 0.65 }
            sc._border:SetColor(sc._idleBorder)
            sc._border:SetThickness(1)
            sc._bg:SetVertexColor(sc._idleBg[1], sc._idleBg[2], sc._idleBg[3], sc._idleBg[4])
            sc._glow:Hide()
            sc:SetAlpha(1)
            sc.badge:SetTone("emerald")
            sc.badge:SetText(openCount .. " OPEN")
            sc.badge:Show()
            sc.nameTxt:SetWidth(math.max(66, cardW - sc.badge:GetWidth() - 18))
            sc.nameTxt:SetText(T:Hex("emerald") .. "+ OPEN " .. (isRace and "LANE" or "SEAT") .. "|r")
            sc.statusTxt:ClearAllPoints()
            sc.statusTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, compact and -21 or -24)
            sc.statusTxt:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -8, compact and -21 or -24)
            sc.statusTxt:SetText(canTake and (not me and "Click to join table!" or "Click to take this seat!") or "Waiting for player...")
            sc.backersTxt:ClearAllPoints()
            sc.backersTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, compact and -34 or -41)
            sc.backersTxt:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -8, 4)
            sc.backersTxt:SetText(T:Hex("muted") .. (#seats .. "/" .. maxS .. " filled") .. "|r")
            sc._ttTitle = "Open " .. (isRace and "Racing Lane" or "Table Seat")
            sc._ttBody = canTake and "Click to claim this open seat directly!" or (openCount .. " open seat(s) available for raid members to join.")
            sc:Show()
        else
            sc._isOpenSeat = false
            local isMeSeat = FG:IsMe(sp.name)
            local isMyBet = (isMeRail and not isSittingOut and me.status ~= "NEXT" and me.backTarget == sp.name)
            local isMyNext = (isMeRail and me.nextBackTarget == sp.name)
            local isTurn = (st.phase == FG.PHASE.PLAYING and curTurn ~= nil and curTurn.name == sp.name)
            local isFold = (sp.status == "FOLD" or sp.status == "OUT")
            local isWin = PlayerWonPayout(st, sp)
            -- PAYOUT is a clean read-only results screen (never clickable so winning horses can't falsely show YOU WON!)
            local canClick = (st.phase ~= FG.PHASE.PAYOUT)
                and ((isMeRail and not (isPreFlop and sp.status == "FOLD"))
                    or ((not me) and st.phase == FG.PHASE.LOBBY and not G:IsHost()))

            local cr, cg, cb = FG:GetClassColorRGB(sp.name)
            local accentRgb = { cr, cg, cb }
            local titleLine, statusLine

            if isRace then
                local lc = G:GetRaceLaneColor(i)
                local mt = G:GetRaceMount(sp.mountId)
                local mName = (sp.mountName and sp.mountName ~= "") and sp.mountName or mt.name
                local tote = G:GetSeatToteOdds(sp.name)
                accentRgb = lc.rgb
                titleLine = string.format("|T%s:13:13:0:0:64:64:4:60:4:60|t %s#%d %s|r", mt.icon, lc.hex, i, mName)
                if st.phase == FG.PHASE.PAYOUT then
                    local net = sp.net or 0
                    local resStr = (net > 0 and (T:Hex("emerald") .. "WIN +" .. FG:FormatMoneyPlain(net) .. "|r"))
                        or (sp.resultText and sp.resultText ~= "" and sp.resultText)
                        or (T:Hex("muted") .. "Finished|r")
                    statusLine = FG:FirstName(sp.name) .. " · " .. resStr
                else
                    local dispPay = (st.phase == FG.PHASE.PLAYING) and tote.curPay or tote.pay
                    local dispMult = (st.phase == FG.PHASE.PLAYING) and tote.curMult or tote.mult
                    local toteTag = (dispPay > 0)
                        and (" · " .. T:Hex("gold") .. string.format("Pays %s (%.1fx)|r", FG:FormatMoneyPlain(dispPay), dispMult)) or ""
                    statusLine = FG:FirstName(sp.name) .. toteTag
                end
            else
                local hex = string.format("|cFF%02X%02X%02X", math.floor(cr * 255), math.floor(cg * 255), math.floor(cb * 255))
                titleLine = string.format("%s#%d|r %s%s|r", T:Hex("muted"), i, hex, FG:ShortName(sp.name))
                if st.phase == FG.PHASE.PAYOUT then
                    local net = sp.net or 0
                    statusLine = (net > 0 and (T:Hex("emerald") .. "WIN +" .. FG:FormatMoneyPlain(net) .. "|r"))
                        or (net < 0 and (T:Hex("crimson") .. "LOSS " .. FG:FormatMoneyPlain(net) .. "|r"))
                        or (T:Hex("gold") .. (sp.resultText and sp.resultText ~= "" and sp.resultText or "PUSH") .. "|r")
                elseif st.game == FG.GAMES.DEATHROLL then
                    local tote = G:GetSeatToteOdds(sp.name)
                    if sp.status == "OUT" then
                        statusLine = T:Hex("crimson") .. "Rolled 1 (OUT)|r"
                    elseif sp.roll then
                        statusLine = "Rolled " .. T:Hex("gold") .. sp.roll .. "|r" .. (tote.pay > 0 and (" · " .. FormatTotePayout(tote)) or "")
                    else
                        statusLine = (tote.pay > 0) and (T:Hex("gold") .. "Pays " .. FormatTotePayout(tote) .. "|r") or (T:Hex("emerald") .. "Ready|r")
                    end
                elseif st.game == FG.GAMES.SLOTS and #(sp.reels or {}) == 3 then
                    statusLine = G:FormatSlotIconInline(sp.reels[1], 13) .. " " .. G:FormatSlotIconInline(sp.reels[2], 13) .. " " .. G:FormatSlotIconInline(sp.reels[3], 13) .. " " .. (sp.resultText or "")
                elseif sp.resultText and sp.resultText ~= "" then
                    statusLine = sp.resultText
                else
                    statusLine = (sp.paidBet and (T:Hex("emerald") .. "Ready|r") or (T:Hex("amber") .. "Needs buy-in|r"))
                end
            end

            -- Badge priority: YOUR BET > NEXT > YOU > WIN
            if isMyBet then
                local won = PlayerWonPayout(st, me)
                sc.badge:SetTone(won and "solidGold" or "emerald")
                sc.badge:SetText(won and "YOU WON!" or "YOUR BET")
                sc.badge:Show()
            elseif isMyNext then
                sc.badge:SetTone("azure")
                sc.badge:SetText("NEXT")
                sc.badge:Show()
            elseif isMeSeat then
                sc.badge:SetTone("solidGold")
                sc.badge:SetText("YOU")
                sc.badge:Show()
            elseif isWin then
                sc.badge:SetTone("gold")
                sc.badge:SetText("WINNER")
                sc.badge:Show()
            else
                sc.badge:Hide()
            end

            sc.nameTxt:SetWidth(sc.badge:IsShown() and math.max(66, cardW - sc.badge:GetWidth() - 18) or (cardW - 16))
            sc.nameTxt:SetText(titleLine)

            -- Side Bettors List (clearly labeled "Side Bets" / "Bet Behind" with YOU highlighted first!)
            local backers = G:GetRailBackers(sp.name)
            local maxInline = (cardH >= 140) and 8 or (compact and 2 or 3)
            local sideLbl = isHouseBetBehind and "Bet Behind" or "Side Bets"
            local backerStr
            if #backers == 0 then
                backerStr = T:Hex("muted") .. (canClick and ("No " .. sideLbl:lower() .. " · Click to bet") or ("No " .. sideLbl:lower())) .. "|r"
            else
                local names = {}
                for b = 1, math.min(maxInline, #backers) do
                    local bp = backers[b]
                    if FG:IsMe(bp.name) then
                        table.insert(names, T:Hex("gold") .. "YOU|r")
                    else
                        table.insert(names, FG:FirstName(bp.name))
                    end
                end
                if #backers > maxInline then
                    table.insert(names, "+" .. (#backers - maxInline))
                end
                local bCol = isMyBet and T:Hex("emerald") or T:Hex("azure")
                backerStr = bCol .. sideLbl .. " (" .. #backers .. "):|r " .. table.concat(names, ", ")
            end

            if compact then
                sc.statusTxt:ClearAllPoints()
                sc.statusTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -21)
                sc.statusTxt:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -8, -21)
                T:SetMoneyText(sc.statusTxt, statusLine)
                sc.backersTxt:ClearAllPoints()
                sc.backersTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -34)
                sc.backersTxt:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -8, 3)
                sc.backersTxt:SetWordWrap(false)
                sc.backersTxt:SetText(backerStr)
            else
                sc.statusTxt:ClearAllPoints()
                sc.statusTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -24)
                sc.statusTxt:SetPoint("TOPRIGHT", sc, "TOPRIGHT", -8, -24)
                T:SetMoneyText(sc.statusTxt, statusLine)
                sc.backersTxt:ClearAllPoints()
                sc.backersTxt:SetPoint("TOPLEFT", sc, "TOPLEFT", 8, -41)
                sc.backersTxt:SetPoint("BOTTOMRIGHT", sc, "BOTTOMRIGHT", -8, 6)
                sc.backersTxt:SetWordWrap(true)
                sc.backersTxt:SetText(backerStr)
            end

            sc._targetName = sp.name
            sc._canClick = canClick
            sc._isMyBet = isMyBet
            sc._stripe:SetVertexColor(accentRgb[1], accentRgb[2], accentRgb[3], (isMyBet or isWin) and 1.0 or 0.72)

            if isMyBet then
                sc._idleBorder = T.C.emerald
                sc._idleBg = { T.C.emerald[1] * 0.14 + 0.05, T.C.emerald[2] * 0.14 + 0.06, T.C.emerald[3] * 0.14 + 0.09, 0.94 }
                sc._border:SetColor(T.C.emerald)
                sc._border:SetThickness(2)
                sc._bg:SetVertexColor(sc._idleBg[1], sc._idleBg[2], sc._idleBg[3], sc._idleBg[4])
                sc._glow:SetColor(T.C.emerald, 0.32)
                sc._glow:Show(false)
            elseif isMyNext then
                sc._idleBorder = T.C.azure
                sc._idleBg = { T.C.azure[1] * 0.12 + 0.05, T.C.azure[2] * 0.12 + 0.06, T.C.azure[3] * 0.12 + 0.09, 0.92 }
                sc._border:SetColor(T.C.azure)
                sc._border:SetThickness(2)
                sc._bg:SetVertexColor(sc._idleBg[1], sc._idleBg[2], sc._idleBg[3], sc._idleBg[4])
                sc._glow:Hide()
            elseif isWin then
                sc._idleBorder = T.C.gold
                sc._idleBg = { T.C.gold[1] * 0.10 + 0.05, T.C.gold[2] * 0.10 + 0.06, T.C.gold[3] * 0.10 + 0.09, 0.92 }
                sc._border:SetColor(T.C.gold)
                sc._border:SetThickness(2)
                sc._bg:SetVertexColor(sc._idleBg[1], sc._idleBg[2], sc._idleBg[3], sc._idleBg[4])
                sc._glow:SetColor(T.C.gold, 0.25)
                sc._glow:Show(false)
            elseif isMeSeat or isTurn then
                sc._idleBorder = isTurn and T.C.azure or { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.72 }
                sc._idleBg = { 0.06, 0.07, 0.11, 0.88 }
                sc._border:SetColor(sc._idleBorder)
                sc._border:SetThickness(isTurn and 2 or 1)
                sc._bg:SetVertexColor(sc._idleBg[1], sc._idleBg[2], sc._idleBg[3], sc._idleBg[4])
                sc._glow:Hide()
            else
                sc._idleBorder = isRace and { accentRgb[1], accentRgb[2], accentRgb[3], 0.42 } or { 1, 1, 1, 0.12 }
                sc._idleBg = { 0.05, 0.06, 0.09, 0.84 }
                sc._border:SetColor(sc._idleBorder)
                sc._border:SetThickness(1)
                sc._bg:SetVertexColor(sc._idleBg[1], sc._idleBg[2], sc._idleBg[3], sc._idleBg[4])
                sc._glow:Hide()
            end
            sc:SetAlpha((isFold and not isMyBet) and 0.56 or 1.0)

            -- Full Hover Tooltip showing EVERY backer's full name & live payout!
            sc._ttTitle = (isRace and "Lane #" or "Seat #") .. i .. " — " .. FG:ShortName(sp.name)
            local ttLines = {}
            if isToteGame then
                local tote = G:GetSeatToteOdds(sp.name)
                if tote.pay > 0 then
                    local outcome = st.game == FG.GAMES.DEATHROLL and st.deathrollMode == "SUDDEN" and "survives" or "wins"
                    table.insert(ttLines, string.format("Projected payout: %s if #%d %s", FormatTotePayout(tote), i, outcome))
                end
            elseif st.game == FG.GAMES.POKER then
                table.insert(ttLines, "Side Bettors backing the winner split all Side Bets + 20% of the Main Pot!")
            elseif isHouseBetBehind then
                table.insert(ttLines, "Bet Behind mirrors this seat's payout directly against the House!")
            end
            if #backers > 0 then
                local fullNames = {}
                for b = 1, #backers do
                    table.insert(fullNames, FG:IsMe(backers[b].name) and "YOU" or FG:ShortName(backers[b].name))
                end
                table.insert(ttLines, sideLbl .. " (" .. #backers .. "): " .. table.concat(fullNames, ", "))
            else
                table.insert(ttLines, "No side bettors backing this seat yet.")
            end
            if canClick then
                table.insert(ttLines, canLive
                    and (isPreFlop and "Click to switch your live Pre-Flop side bet here!" or "Click to place your side bet here!")
                    or "Click to queue this seat as your side bet for next round!")
            end
            sc._ttBody = table.concat(ttLines, "\n")
            sc:Show()
        end
    end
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

    local rbPickBtn = T:Button(railBar, "gold", "S", "Pick Seat...", { width = 88, height = 24 })
    rbPickBtn:SetPoint("RIGHT", rbRoleBtn, "LEFT", -6, 0)
    rbPickBtn:SetScript("OnClick", function(selfBtn)
        FG:PlaySound("CLICK")
        if self.railPickPopover then
            if self.railPickPopover:IsShown() then
                self.railPickPopover:Hide()
            else
                self.railPickPopover:OpenFor(selfBtn)
            end
        end
    end)
    rbPickBtn:SetTooltip("Choose Player to Back", "Open the full list of seated players and click who you want to back directly (or click Back on any player in the roster below!).")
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
        maxLetters  = 20,
        tooltip     = "Mount Name",
        tooltipBody = "Give your mount a funny name (up to 20 characters). Press Enter or click Save!",
        onCommit    = function(txt)
            FG:PlaySound("CLICK")
            CommitMountConfig(nil, txt)
        end,
    })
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

    -- Clean Side Bettor Tote Guide inside right card (shown when on Rail — NO duplicate 6-tile grid above the board!)
    local rGuide = CreateFrame("Frame", nil, rPickCard)
    rGuide:SetSize(302, 130)
    rGuide:SetPoint("TOPLEFT", rPickCard, "TOPLEFT", 10, -30)
    T:Fill(rGuide, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.08 }, "BACKGROUND", -4, 1)
    T:Border(rGuide, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.35 }, 1, 1)

    local rgTitle = rGuide:CreateFontString(nil, "OVERLAY")
    rgTitle:SetFontObject(T.F.h2)
    rgTitle:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    rgTitle:SetPoint("TOPLEFT", rGuide, "TOPLEFT", 12, -12)
    rgTitle:SetWidth(278)
    rgTitle:SetJustifyH("LEFT")
    rgTitle:SetText("Derby Tote Side Betting")
    rGuide.title = rgTitle

    local rgBody = rGuide:CreateFontString(nil, "OVERLAY")
    rgBody:SetFontObject(T.F.body)
    rgBody:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    rgBody:SetPoint("TOPLEFT", rgTitle, "BOTTOMLEFT", 0, -8)
    rgBody:SetWidth(278)
    rgBody:SetJustifyH("LEFT")
    rgBody:SetText("Click any of the 6 color-coded horse cards below to place your side bet!\n\nWinning horse + its side bettors split the entire Derby pool — pick an underdog for huge 5x-15x payouts!")
    rGuide.body = rgBody

    rGuide:Hide()
    self.raceRailGuide = rGuide
    self.raceRailTiles = {}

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
            local meP = FG.Games:GetMyPlayerEntry()
            local prevId = (meP and meP.mountId) or tonumber(FG:GetSetting("raceMountId", 1)) or 1
            local prevMt = FG.Games:GetRaceMount(prevId)
            local curTxt = (nameInp and nameInp:GetText()) or ""
            local nextTxt = (curTxt == "" or (prevMt and curTxt == prevMt.name)) and mt.name or curTxt
            if nameInp and nextTxt ~= curTxt then nameInp:SetText(nextTxt) end
            CommitMountConfig(mt.id, nextTxt)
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

    -- Tug of War Lobby Container (3D Player Models on Crimson vs Azure + Even-Teams Balance Strip!)
    local tLob = CreateFrame("Frame", nil, p)
    tLob:SetSize(STAGE_W, 198)
    tLob:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -38)
    tLob:Hide()
    self.lobbyTug = tLob

    local tArena = CreateFrame("Frame", nil, tLob)
    tArena:SetSize(STAGE_W, 152)
    tArena:SetPoint("TOPLEFT", tLob, "TOPLEFT", 0, 0)
    T:Fill(tArena, { 0.03, 0.04, 0.06, 0.84 }, "BACKGROUND", -6, 1)
    T:Border(tArena, T.C.line2, 1, 1)
    local tWashL = tArena:CreateTexture(nil, "BACKGROUND", nil, -5)
    tWashL:SetPoint("TOPLEFT", tArena, "TOPLEFT", 1, -1)
    tWashL:SetPoint("BOTTOMLEFT", tArena, "BOTTOMLEFT", 1, 1)
    tWashL:SetWidth(318)
    T:Gradient(tWashL, "HORIZONTAL", { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.16 }, { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.01 })
    local tWashR = tArena:CreateTexture(nil, "BACKGROUND", nil, -5)
    tWashR:SetPoint("TOPRIGHT", tArena, "TOPRIGHT", -1, -1)
    tWashR:SetPoint("BOTTOMRIGHT", tArena, "BOTTOMRIGHT", -1, 1)
    tWashR:SetWidth(318)
    T:Gradient(tWashR, "HORIZONTAL", { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.01 }, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.16 })

    local tPitLine = tArena:CreateTexture(nil, "BACKGROUND", nil, -3)
    tPitLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    tPitLine:SetSize(2, 146)
    tPitLine:SetPoint("CENTER", tArena, "CENTER", 0, 0)
    tPitLine:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.35)

    local tRope = tArena:CreateTexture(nil, "BACKGROUND", nil, -2)
    tRope:SetTexture("Interface\\Buttons\\WHITE8X8")
    tRope:SetSize(480, 5)
    tRope:SetPoint("CENTER", tArena, "CENTER", 0, -10)
    tRope:SetVertexColor(0.84, 0.68, 0.36, 0.85)

    local tKnot = tArena:CreateTexture(nil, "BACKGROUND", nil, -1)
    tKnot:SetTexture("Interface\\Buttons\\WHITE8X8")
    tKnot:SetSize(10, 22)
    tKnot:SetPoint("CENTER", tRope, "CENTER", 0, 0)
    tKnot:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 1)

    self.lobbyTugModels = { {}, {} }
    local baseLobLvl = tArena:GetFrameLevel() or 1
    for side = 1, 2 do
        for k = 1, 4 do
            local m = CreateFrame("PlayerModel", nil, tArena)
            m:SetSize(86, 118)
            m:EnableMouse(false)
            m:SetFrameLevel(baseLobLvl + 2 + k)
            local xOff = (side == 1) and (-66 - (k - 1) * 58) or (66 + (k - 1) * 58)
            m:SetPoint("CENTER", tArena, "CENTER", xOff, -6)
            m:Hide()
            local fb = tArena:CreateTexture(nil, "ARTWORK")
            fb:SetSize(34, 34)
            fb:SetPoint("CENTER", m, "CENTER", 0, 0)
            fb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            fb:Hide()
            m._fb = fb
            self.lobbyTugModels[side][k] = m
        end
    end

    local tLobOv = CreateFrame("Frame", nil, tArena)
    tLobOv:SetAllPoints()
    tLobOv:EnableMouse(false)
    tLobOv:SetFrameLevel(baseLobLvl + 12)
    local tl1 = tLobOv:CreateFontString(nil, "OVERLAY")
    tl1:SetFontObject(T.F.h2o)
    tl1:SetPoint("TOPLEFT", tLobOv, "TOPLEFT", 12, -8)
    tl1:SetText(T:Hex("crimson") .. "TEAM CRIMSON|r")
    self.lobbyTugTitle1 = tl1

    local tl2 = tLobOv:CreateFontString(nil, "OVERLAY")
    tl2:SetFontObject(T.F.h2o)
    tl2:SetPoint("TOPRIGHT", tLobOv, "TOPRIGHT", -12, -8)
    tl2:SetText(T:Hex("azure") .. "TEAM AZURE|r")
    self.lobbyTugTitle2 = tl2

    local tVs = T:Chip(tLobOv, "VS", "gold", { height = 20, font = T.F.button })
    tVs:SetPoint("TOP", tLobOv, "TOP", 0, -6)
    self.lobbyTugVsChip = tVs

    local tBalBar = CreateFrame("Frame", nil, tLob)
    tBalBar:SetSize(STAGE_W, 38)
    tBalBar:SetPoint("BOTTOMLEFT", tLob, "BOTTOMLEFT", 0, 0)
    tBalBar._fill = T:Fill(tBalBar, { 0.04, 0.06, 0.08, 0.85 }, "BACKGROUND", -5, 1)
    tBalBar._border = T:Border(tBalBar, T.C.line2, 1, 1)
    local tBalTxt = tBalBar:CreateFontString(nil, "OVERLAY")
    tBalTxt:SetFontObject(T.F.h2)
    tBalTxt:SetPoint("LEFT", tBalBar, "LEFT", 12, 0)
    tBalTxt:SetWidth(468)
    tBalTxt:SetJustifyH("LEFT")
    tBalTxt:SetWordWrap(false)
    tBalBar.text = tBalTxt
    self.lobbyTugBalBar = tBalBar

    local tRakeSeg = T:Segmented(tBalBar, 126, 22, {
        { id = 0, label = "0%" },
        { id = 2, label = "2%" },
        { id = 5, label = "5%" },
    }, function(val) FG.Games:SetLobbyOption("pvpRakePct", val) end, { gold = true, font = T.F.label })
    tRakeSeg:SetPoint("RIGHT", tBalBar, "RIGHT", -10, 0)
    self.tugRakeSeg = tRakeSeg

    p:Hide()
end

---------------------------------------------------------------------
-- Stage 3B: Unified Full-Felt Blackjack Stage (640 x 432 — click seats directly!)
---------------------------------------------------------------------
function UI:BuildStageBlackjack(cardParent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, cardParent)
    p:SetSize(STAGE_W, 432)
    p:SetPoint("TOPLEFT", cardParent, "TOPLEFT", 16, -12)
    self.stageBlackjack = p

    local dLbl = p:CreateFontString(nil, "OVERLAY")
    dLbl:SetFontObject(T.F.label)
    dLbl:SetTextColor(1, 1, 1, 0.55)
    dLbl:SetPoint("TOP", p, "TOP", 0, -2)
    dLbl:SetText("DEALER")

    self.bjDealerCards = {}
    for i = 1, 6 do
        self.bjDealerCards[i] = CreatePlayingCard(p, "L")
    end

    local dTot = T:Chip(p, "0", "neutral", { height = 22, font = T.F.button, rawCase = true })
    self.bjDealerChip = dTot

    local feltPrint = p:CreateFontString(nil, "OVERLAY")
    feltPrint:SetFontObject(T.F.label)
    feltPrint:SetTextColor(1, 1, 1, 0.25)
    feltPrint:SetPoint("TOP", p, "TOP", 0, -96)
    feltPrint:SetJustifyH("CENTER")
    self.bjFeltPrint = feltPrint

    -- 4 Interactive Full-Height Seat Plates (154 x 244, gap 8 — shows cards, result, AND Side Bets right on the table!)
    self.bjSeats = {}
    for s = 1, 4 do
        local plate = CreateFrame("Button", nil, p)
        plate:SetSize(154, 244)
        plate._fill = T:Fill(plate, T.C.plate, "BACKGROUND", -5, 1)
        plate._border = T:Border(plate, { 1, 1, 1, 0.10 }, 1, 1)
        plate._glow = T:Glow(plate, T.C.emerald, 3, 0.30)

        local hdrBg = plate:CreateTexture(nil, "BACKGROUND", nil, -4)
        hdrBg:SetTexture("Interface\\Buttons\\WHITE8X8")
        hdrBg:SetPoint("TOPLEFT", plate, "TOPLEFT", 1, -1)
        hdrBg:SetPoint("TOPRIGHT", plate, "TOPRIGHT", -1, -1)
        hdrBg:SetHeight(24)
        hdrBg:SetVertexColor(0, 0, 0, 0.22)
        plate._hdrBg = hdrBg

        local nameTxt = plate:CreateFontString(nil, "OVERLAY")
        nameTxt:SetFontObject(T.F.small)
        nameTxt:SetPoint("TOPLEFT", plate, "TOPLEFT", 8, -6)
        nameTxt:SetWidth(94)
        nameTxt:SetJustifyH("LEFT")
        nameTxt:SetWordWrap(false)
        plate.nameTxt = nameTxt

        local tagChip = T:Chip(plate, "YOU", "solidGold", { height = 15 })
        tagChip:SetPoint("TOPRIGHT", plate, "TOPRIGHT", -5, -5)
        tagChip:Hide()
        plate.tagChip = tagChip

        plate.cards = {}
        for c = 1, 5 do
            plate.cards[c] = CreatePlayingCard(plate, "M")
        end

        local footChip = T:Chip(plate, "", "neutral", { height = 19, rawCase = true })
        footChip:SetPoint("TOP", plate, "TOP", 0, -114)
        plate.footChip = footChip

        local sDiv = T:Line(plate, true, 138, { 1, 1, 1, 0.10 })
        sDiv:SetPoint("TOP", plate, "TOP", 0, -142)
        plate.sDiv = sDiv

        local sideHdr = plate:CreateFontString(nil, "OVERLAY")
        sideHdr:SetFontObject(T.F.label)
        sideHdr:SetPoint("TOPLEFT", plate, "TOPLEFT", 8, -149)
        sideHdr:SetWidth(138)
        sideHdr:SetJustifyH("LEFT")
        plate.sideHdr = sideHdr

        local sideList = plate:CreateFontString(nil, "OVERLAY")
        sideList:SetFontObject(T.F.small)
        sideList:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        sideList:SetPoint("TOPLEFT", plate, "TOPLEFT", 8, -165)
        sideList:SetPoint("BOTTOMRIGHT", plate, "BOTTOMRIGHT", -8, 8)
        sideList:SetJustifyH("LEFT")
        sideList:SetJustifyV("TOP")
        sideList:SetWordWrap(true)
        plate.sideList = sideList

        local openTxt = plate:CreateFontString(nil, "OVERLAY")
        openTxt:SetFontObject(T.F.h2)
        openTxt:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 1)
        openTxt:SetPoint("CENTER", plate, "CENTER", 0, 8)
        openTxt:SetText("+ OPEN SEAT")
        openTxt:Hide()
        plate.openTxt = openTxt

        local openSub = plate:CreateFontString(nil, "OVERLAY")
        openSub:SetFontObject(T.F.small)
        openSub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        openSub:SetPoint("TOP", openTxt, "BOTTOM", 0, -6)
        openSub:SetWidth(136)
        openSub:SetJustifyH("CENTER")
        openSub:Hide()
        plate.openSub = openSub

        plate:SetScript("OnEnter", function(selfP)
            if selfP._canClick and not selfP._isMyBet then
                selfP._border:SetColor({ T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.95 })
            end
            if selfP._ttTitle then
                GameTooltip:SetOwner(selfP, "ANCHOR_TOP")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(selfP._ttTitle, 1, 0.92, 0.72)
                if selfP._ttBody then GameTooltip:AddLine(selfP._ttBody, 0.82, 0.86, 0.92, true) end
                GameTooltip:Show()
            end
        end)
        plate:SetScript("OnLeave", function(selfP)
            if selfP._idleBorder and not selfP._isMyBet then
                selfP._border:SetColor(selfP._idleBorder)
            end
            GameTooltip:Hide()
        end)
        plate:SetScript("OnClick", function(selfP)
            if selfP._isOpenSeat then
                FG:PlaySound("CLICK")
                local meP = FG.Games:GetMyPlayerEntry()
                if not meP then
                    FG.Games:RequestJoin()
                elseif meP.role == "RAIL" then
                    FG.Games:RequestToggleRole(false)
                end
            elseif selfP._canClick and selfP._targetName then
                FG:PlaySound("CLICK")
                FG.Games:RequestSetRailTarget(selfP._targetName)
            end
        end)

        plate:Hide()
        self.bjSeats[s] = plate
    end

    -- Bottom Unified Blackjack Bet-Behind Status Strip (640 x 44 at bottom of felt!)
    local bBar = CreateFrame("Frame", nil, p)
    bBar:SetSize(STAGE_W, 44)
    bBar:SetPoint("BOTTOM", p, "BOTTOM", 0, 4)
    T:Fill(bBar, { 0.03, 0.05, 0.05, 0.72 }, "BACKGROUND", -5, 1)
    T:Border(bBar, { 1, 1, 1, 0.12 }, 1, 1)

    local bTitle = bBar:CreateFontString(nil, "OVERLAY")
    bTitle:SetFontObject(T.F.h2)
    bTitle:SetPoint("TOPLEFT", bBar, "TOPLEFT", 12, -7)
    bTitle:SetWidth(480)
    bTitle:SetJustifyH("LEFT")
    bTitle:SetWordWrap(false)
    bBar.title = bTitle

    local bSub = bBar:CreateFontString(nil, "OVERLAY")
    bSub:SetFontObject(T.F.small)
    bSub:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    bSub:SetPoint("BOTTOMLEFT", bBar, "BOTTOMLEFT", 12, 7)
    bSub:SetWidth(480)
    bSub:SetJustifyH("LEFT")
    bSub:SetWordWrap(false)
    bBar.sub = bSub

    local bRole = T:Button(bBar, "secondary", "S", "Side Bet", { width = 94, height = 24 })
    bRole:SetPoint("RIGHT", bBar, "RIGHT", -10, 0)
    bRole:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local meP = FG.Games:GetMyPlayerEntry()
        if not meP then return end
        FG.Games:RequestToggleRole(meP.role ~= "RAIL")
    end)
    bRole:Hide()
    bBar.roleBtn = bRole
    self.bjBottomBar = bBar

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

    -- Up to 4 opponent seats (152 x 50, clickable by Side Bettors!) + overflow stub (+N)
    self.pokerOppSeats = {}
    for i = 1, 4 do
        local seat = CreateFrame("Button", nil, p)
        seat:SetSize(152, 50)
        seat._fill = T:Fill(seat, T.C.plate, "BACKGROUND", -5, 1)
        seat._border = T:Border(seat, { 1, 1, 1, 0.08 }, 1, 1)
        seat._glow = T:Glow(seat, T.C.azure, 2, 0.25)
        seat:SetScript("OnClick", function(selfS)
            local meP = FG.Games and FG.Games:GetMyPlayerEntry()
            if meP and meP.role == "RAIL" and selfS._targetName then
                FG:PlaySound("CLICK")
                FG.Games:RequestSetRailTarget(selfS._targetName)
            end
        end)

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

    -- Prominent "YOUR TURN TO ROLL!" Alert Banner (impossible to miss in 40-man High Roll & Deathroll!)
    local turnBanner = CreateFrame("Frame", nil, p)
    turnBanner:SetSize(356, 24)
    turnBanner:SetPoint("TOP", p, "TOP", 0, -22)
    T:Fill(turnBanner, { T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.20 }, "BACKGROUND", -4, 1)
    T:Border(turnBanner, T.C.emerald, 1, 1)
    turnBanner._glow = T:Glow(turnBanner, T.C.emerald, 2, 0.35)
    local tbTxt = turnBanner:CreateFontString(nil, "OVERLAY")
    tbTxt:SetFontObject(T.F.h2)
    tbTxt:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 1)
    tbTxt:SetPoint("CENTER")
    tbTxt:SetText("YOUR TURN TO ROLL — CLICK ROLL BELOW!")
    turnBanner.text = tbTxt
    turnBanner:Hide()
    self.diceYourTurnBanner = turnBanner

    -- Left 3D Roller Character Spotlight (154 x 116 — shows each player's 3D model stepping up to roll!)
    local rCard = CreateFrame("Frame", nil, p)
    rCard:SetSize(154, 116)
    rCard:SetPoint("TOPLEFT", p, "TOPLEFT", 0, -48)
    T:Fill(rCard, { 0.03, 0.04, 0.06, 0.88 }, "BACKGROUND", -6, 1)
    rCard._border = T:Border(rCard, T.C.line2, 1, 1)
    local rFloor = rCard:CreateTexture(nil, "BACKGROUND", nil, -4)
    rFloor:SetSize(110, 18)
    rFloor:SetPoint("BOTTOM", rCard, "BOTTOM", 0, 18)
    rFloor:SetTexture("Interface\\Buttons\\WHITE8X8")
    rFloor:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.16)
    T:Circle(rFloor)
    rCard._floor = rFloor

    local rMdl = CreateFrame("PlayerModel", nil, rCard)
    rMdl:SetSize(144, 102)
    rMdl:SetPoint("TOP", rCard, "TOP", 0, -2)
    rMdl:EnableMouse(false)
    local rFb = rCard:CreateTexture(nil, "ARTWORK")
    rFb:SetSize(38, 38)
    rFb:SetPoint("CENTER", rMdl, "CENTER", 0, 2)
    rFb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    rFb:Hide()
    rMdl._fb = rFb
    self.diceRollerCard = rCard
    self.diceRollerModel = rMdl

    local rNameBg = CreateFrame("Frame", nil, rCard)
    rNameBg:SetSize(152, 20)
    rNameBg:SetPoint("BOTTOM", rCard, "BOTTOM", 0, 1)
    rNameBg:SetFrameLevel((rMdl:GetFrameLevel() or 1) + 4)
    T:Fill(rNameBg, { 0.02, 0.03, 0.05, 0.86 }, "BACKGROUND", -4, 0)
    local rNameTxt = rNameBg:CreateFontString(nil, "OVERLAY")
    rNameTxt:SetFontObject(T.F.small)
    rNameTxt:SetPoint("LEFT", rNameBg, "LEFT", 6, 0)
    rNameTxt:SetPoint("RIGHT", rNameBg, "RIGHT", -6, 0)
    rNameTxt:SetJustifyH("CENTER")
    rNameTxt:SetWordWrap(false)
    rNameTxt:SetText("Waiting for roller...")
    self.diceRollerNameTxt = rNameTxt

    -- Center Animated Dice Table Felt (276 x 116)
    local felt = CreateFrame("Frame", nil, p)
    felt:SetSize(276, 116)
    felt:SetPoint("LEFT", rCard, "RIGHT", 6, 0)
    T:Fill(felt, { 0.03, 0.08, 0.06, 0.86 }, "BACKGROUND", -6, 1)
    T:Border(felt, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.22 }, 1, 1)
    local feltLine = T:Line(felt, true, 240, { 1, 1, 1, 0.08 })
    feltLine:SetPoint("BOTTOM", felt, "BOTTOM", 0, 22)
    self.diceFelt = felt

    -- Twin Beveled Tumbling Ivory Dice inside the felt track!
    self.visualDie1 = CreateVisualDie(felt)
    self.visualDie1:SetPoint("CENTER", felt, "CENTER", -42, 4)
    self:SetDieFace(self.visualDie1, 6)

    self.visualDie2 = CreateVisualDie(felt)
    self.visualDie2:SetPoint("CENTER", felt, "CENTER", 42, -4)
    self:SetDieFace(self.visualDie2, 6)

    -- Right Roll Result Readout Box (198 x 116)
    local box = CreateFrame("Frame", nil, p)
    box:SetSize(198, 116)
    box:SetPoint("LEFT", felt, "RIGHT", 6, 0)
    T:Fill(box, T.C.inset, "BACKGROUND", -5, 1)
    box._border = T:Border(box, T.C.line2, 1, 1)
    box._glow = T:Glow(box, T.C.crimson, 3, 0.35)

    local numTxt = box:CreateFontString(nil, "OVERLAY")
    numTxt:SetFontObject(T.F.display)
    numTxt:SetPoint("TOP", box, "TOP", 0, -24)
    numTxt:SetText("1 - 1000")
    self.diceRollNumTxt = numTxt

    local whoTxt = box:CreateFontString(nil, "OVERLAY")
    whoTxt:SetFontObject(T.F.small)
    whoTxt:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    whoTxt:SetPoint("BOTTOM", box, "BOTTOM", 0, 16)
    whoTxt:SetWidth(184)
    whoTxt:SetJustifyH("CENTER")
    whoTxt:SetWordWrap(false)
    self.diceRollWhoTxt = whoTxt
    self.diceRollBox = box

    -- Bottom Info Strip (pooled chips — zero pipe strings!)
    local stripLbl = p:CreateFontString(nil, "OVERLAY")
    stripLbl:SetFontObject(T.F.label)
    stripLbl:SetPoint("TOP", p, "TOP", 0, -172)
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
-- Stage 3H: 3D Raid Tug of War Live Stage (Even Teams · Spam A & D!)
---------------------------------------------------------------------
function UI:BuildStageTug(parent)
    local T = FG.Theme
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    self.stageTug = p

    -- Top 3D Rope Arena (640 x 168)
    local arena = CreateFrame("Frame", nil, p)
    arena:SetSize(STAGE_W, 168)
    arena:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
    T:Fill(arena, { 0.03, 0.04, 0.06, 0.90 }, "BACKGROUND", -6, 1)
    arena._border = T:Border(arena, T.C.line2, 1, 1)
    arena._glow = T:Glow(arena, T.C.gold, 3, 0.32)
    self.tugArena = arena

    -- Pit Hazard Zones on Left & Right Edges
    local pitL = arena:CreateTexture(nil, "BACKGROUND", nil, -5)
    pitL:SetPoint("TOPLEFT", arena, "TOPLEFT", 1, -1)
    pitL:SetPoint("BOTTOMLEFT", arena, "BOTTOMLEFT", 1, 1)
    pitL:SetWidth(96)
    T:Gradient(pitL, "HORIZONTAL", { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.34 }, { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.02 })

    local pitR = arena:CreateTexture(nil, "BACKGROUND", nil, -5)
    pitR:SetPoint("TOPRIGHT", arena, "TOPRIGHT", -1, -1)
    pitR:SetPoint("BOTTOMRIGHT", arena, "BOTTOMRIGHT", -1, 1)
    pitR:SetWidth(96)
    T:Gradient(pitR, "HORIZONTAL", { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.02 }, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.34 })

    -- Center Pit Hazard Line (x = 320)
    local midLine = arena:CreateTexture(nil, "BACKGROUND", nil, -4)
    midLine:SetTexture("Interface\\Buttons\\WHITE8X8")
    midLine:SetSize(2, 162)
    midLine:SetPoint("CENTER", arena, "CENTER", 0, 0)
    midLine:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.42)

    -- Left & Right Win Lines (x = 120 and x = 520)
    local wlL = arena:CreateTexture(nil, "BACKGROUND", nil, -4)
    wlL:SetTexture("Interface\\Buttons\\WHITE8X8")
    wlL:SetSize(2, 148)
    wlL:SetPoint("LEFT", arena, "LEFT", 112, 0)
    wlL:SetVertexColor(T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.55)
    local wlR = arena:CreateTexture(nil, "BACKGROUND", nil, -4)
    wlR:SetTexture("Interface\\Buttons\\WHITE8X8")
    wlR:SetSize(2, 148)
    wlR:SetPoint("RIGHT", arena, "RIGHT", -112, 0)
    wlR:SetVertexColor(T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.55)

    -- Sliding Rope & Glowing Center Flag Ribbon!
    local rope = arena:CreateTexture(nil, "BACKGROUND", nil, -2)
    rope:SetTexture("Interface\\Buttons\\WHITE8X8")
    rope:SetSize(460, 6)
    rope:SetPoint("CENTER", arena, "CENTER", 0, -10)
    rope:SetVertexColor(0.86, 0.70, 0.36, 0.92)
    self.tugRope = rope

    local flag = arena:CreateTexture(nil, "BACKGROUND", nil, -1)
    flag:SetTexture("Interface\\Buttons\\WHITE8X8")
    flag:SetSize(12, 28)
    flag:SetPoint("CENTER", rope, "CENTER", 0, 0)
    flag:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 1)
    self.tugFlag = flag

    -- Up to 4 3D Player Models per side sliding along the rope in real time!
    self.tugModels = { {}, {} }
    local baseLvl = arena:GetFrameLevel() or 1
    for side = 1, 2 do
        for k = 1, 4 do
            local m = CreateFrame("PlayerModel", nil, arena)
            m:SetSize(84, 114)
            m:EnableMouse(false)
            m:SetFrameLevel(baseLvl + 2 + k)
            m:Hide()
            local fb = arena:CreateTexture(nil, "ARTWORK")
            fb:SetSize(34, 34)
            fb:SetPoint("CENTER", m, "CENTER", 0, 0)
            fb:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            fb:Hide()
            m._fb = fb
            self.tugModels[side][k] = m
        end
    end

    -- Top-Most Arena HUD Overlay (created AFTER models so text & countdown draw crisply above 3D characters!)
    local ov = CreateFrame("Frame", nil, arena)
    ov:SetAllPoints()
    ov:EnableMouse(false)
    ov:SetFrameLevel(baseLvl + 14)
    self.tugOverlay = ov

    local s1Txt = ov:CreateFontString(nil, "OVERLAY")
    s1Txt:SetFontObject(T.F.h2o)
    s1Txt:SetPoint("TOPLEFT", ov, "TOPLEFT", 12, -8)
    s1Txt:SetText(T:Hex("crimson") .. "TEAM CRIMSON · 0|r")
    self.tugScore1 = s1Txt

    local s2Txt = ov:CreateFontString(nil, "OVERLAY")
    s2Txt:SetFontObject(T.F.h2o)
    s2Txt:SetPoint("TOPRIGHT", ov, "TOPRIGHT", -12, -8)
    s2Txt:SetText(T:Hex("azure") .. "0 · TEAM AZURE|r")
    self.tugScore2 = s2Txt

    local timerChip = T:Chip(ov, "20.0s", "gold", { height = 20, font = T.F.button, rawCase = true })
    timerChip:SetPoint("TOP", ov, "TOP", 0, -6)
    self.tugTimerChip = timerChip

    -- Giant Centered 3..2..1..PULL! Countdown Banner
    local cdBox = CreateFrame("Frame", nil, ov)
    cdBox:SetSize(280, 66)
    cdBox:SetPoint("CENTER", ov, "CENTER", 0, 4)
    T:Fill(cdBox, { 0.04, 0.05, 0.08, 0.92 }, "BACKGROUND", -5, 1)
    cdBox._border = T:Border(cdBox, T.C.gold, 2, 1)
    cdBox._glow = T:Glow(cdBox, T.C.gold, 4, 0.40)
    local cdTxt = cdBox:CreateFontString(nil, "OVERLAY")
    cdTxt:SetFontObject(T.F.hero)
    cdTxt:SetPoint("CENTER", cdBox, "CENTER", 0, 0)
    cdTxt:SetText("GET READY... 3")
    cdBox.text = cdTxt
    cdBox:Hide()
    self.tugCountdownBox = cdBox

    -- Bottom Interactive [ A ] / [ D ] Key-Cap Smasher Bar (640 x 62)
    local deck = CreateFrame("Frame", nil, p)
    deck:SetSize(STAGE_W, 62)
    deck:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 0, 0)
    T:Fill(deck, { 0.04, 0.05, 0.08, 0.90 }, "BACKGROUND", -5, 1)
    T:Border(deck, T.C.line2, 1, 1)
    self.tugDeck = deck

    local function MakeKeyCap(letter, anchorPt, xOff)
        local btn = CreateFrame("Button", nil, deck)
        btn:SetSize(116, 46)
        btn:SetPoint(anchorPt, deck, anchorPt, xOff, 0)
        btn._fill = T:Fill(btn, { 0.08, 0.10, 0.14, 0.95 }, "BACKGROUND", -4, 1)
        btn._border = T:Border(btn, T.C.line2, 2, 1)
        btn._glow = T:Glow(btn, T.C.emerald, 3, 0.42)
        local keyLbl = btn:CreateFontString(nil, "OVERLAY")
        keyLbl:SetFontObject(T.F.hero)
        keyLbl:SetPoint("CENTER", btn, "CENTER", 0, 2)
        keyLbl:SetText("[ " .. letter .. " ]")
        btn.lbl = keyLbl
        btn:SetScript("OnClick", function()
            FG.Games:RecordLocalTugPull(letter)
        end)
        return btn
    end

    self.tugKeyA = MakeKeyCap("A", "LEFT", 12)
    self.tugKeyD = MakeKeyCap("D", "RIGHT", -12)

    local dTitle = deck:CreateFontString(nil, "OVERLAY")
    dTitle:SetFontObject(T.F.h2)
    dTitle:SetPoint("TOP", deck, "TOP", 0, -10)
    dTitle:SetWidth(360)
    dTitle:SetJustifyH("CENTER")
    dTitle:SetText("ALTERNATE  A  AND  D  AS FAST AS YOU CAN!")
    self.tugDeckTitle = dTitle

    local dSub = deck:CreateFontString(nil, "OVERLAY")
    dSub:SetFontObject(T.F.small)
    dSub:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    dSub:SetPoint("BOTTOM", deck, "BOTTOM", 0, 12)
    dSub:SetWidth(360)
    dSub:SetJustifyH("CENTER")
    dSub:SetText("Press A & D on your keyboard (or click the keys!)")
    self.tugDeckSub = dSub

    -- Dedicated Keyboard Capture Frame (consumes ONLY A & D during active TUG PULLING; lets ESC/chat/spells pass through!)
    local keyCap = CreateFrame("Frame", nil, p)
    keyCap:SetAllPoints()
    keyCap:EnableKeyboard(false)
    keyCap:Hide()
    keyCap:SetScript("OnKeyDown", function(selfK, key)
        local k = tostring(key or ""):upper()
        local isPullKey = (k == "A" or k == "D") and self:IsTugKeyboardEligible()
        if selfK.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(selfK.SetPropagateKeyboardInput, selfK, not isPullKey)
        end
        if isPullKey then
            FG.Games:RecordLocalTugPull(k)
        end
    end)
    self.tugKeyFrame = keyCap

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
-- Zone 4: Dedicated Action Bar (672 x 48 at y = -576, bottom of main window!)
---------------------------------------------------------------------
function UI:BuildActionBar(parent)
    local T = FG.Theme
    local bar = T:Card(parent, {})
    bar:SetSize(672, 48)
    bar:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -576)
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
    bar.skipBtn:SetTooltip("Skip AFK Player", "Advance an unresponsive player. In dice games this generates a local result labeled Host roll.")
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
        if not rPop:IsShown() or not ctx or not self:IsPokerActionCurrent(ctx.sessionId, ctx.turnSeq) then
            rPop:Hide()
            return
        end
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
        self:SendPokerAction((ctx.toCall > 0 and "RAISE:" or "BET:") .. tostring(addCopper), ctx.sessionId, ctx.turnSeq, "COIN")
    end

    local rInp = T:Input(rPop, 174, 28, {
        prefixIcon  = FG.ICONS.COIN,
        placeholder = "e.g. 5g",
        onChange    = function(txt) UpdateRaisePreview(txt) end,
        onCommit    = function(txt) SubmitCustomRaise(FG:ParseGoldInput(txt)) end,
        onEscape    = function() rPop:Hide() end,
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
        ctx.sessionId = FG.Games.state.sessionId
        ctx.turnSeq = FG.Games.state.turnSeq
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

    -- Direct All-Seats Rail Picker Popover (pick any seated player in 1 click from Lobby, Pre-Flop, Mid-Hand, or Payout!)
    local rp = CreateFrame("Frame", "GambleMateRailPickPopover", UIParent)
    rp:SetSize(348, 120)
    rp:SetFrameStrata("DIALOG")
    rp:SetClampedToScreen(true)
    rp:EnableMouse(true)
    T:Shadow(rp, 5)
    local rpBg = T:Fill(rp, T.C.bg3, "BACKGROUND", -5, 1)
    T:Gradient(rpBg, "VERTICAL", T.C.bg3, T.C.bg3Top)
    T:Border(rp, { T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.65 }, 1, 1)
    T:Shine(rp)

    local rpEb = rp:CreateFontString(nil, "OVERLAY")
    rpEb:SetFontObject(T.F.label)
    rpEb:SetTextColor(T.C.azureText[1], T.C.azureText[2], T.C.azureText[3], 1)
    rpEb:SetPoint("TOPLEFT", rp, "TOPLEFT", 12, -11)
    rpEb:SetText("PICK PLAYER TO BACK")
    rp.eyebrow = rpEb

    local rpClose = T:IconButton(rp, "x", 18, "Close", "Close seat picker (Esc).")
    rpClose:SetPoint("TOPRIGHT", rp, "TOPRIGHT", -8, -7)
    rpClose:SetScript("OnClick", function() rp:Hide() end)

    local rpHint = rp:CreateFontString(nil, "OVERLAY")
    rpHint:SetFontObject(T.F.small)
    rpHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    rpHint:SetPoint("BOTTOMLEFT", rp, "BOTTOMLEFT", 12, 8)
    rpHint:SetPoint("BOTTOMRIGHT", rp, "BOTTOMRIGHT", -12, 8)
    rpHint:SetJustifyH("LEFT")
    rpHint:SetWordWrap(false)
    rp.hintTxt = rpHint

    rp.tiles = {}
    for idx = 1, 9 do
        local col = (idx - 1) % 2
        local row = math.floor((idx - 1) / 2)
        local tile = CreateFrame("Button", nil, rp)
        tile:SetSize(158, 34)
        tile:SetPoint("TOPLEFT", rp, "TOPLEFT", 12 + col * 166, -30 - row * 40)
        tile._bg = T:Fill(tile, T.C.inset, "BACKGROUND", -4, 1)
        tile._border = T:Border(tile, T.C.line2, 1, 1)
        tile._glow = T:Glow(tile, T.C.emerald, 2, 0.24)

        local topT = tile:CreateFontString(nil, "OVERLAY")
        topT:SetFontObject(T.F.small)
        topT:SetPoint("TOPLEFT", tile, "TOPLEFT", 8, -4)
        topT:SetPoint("TOPRIGHT", tile, "TOPRIGHT", -8, -4)
        topT:SetJustifyH("LEFT")
        topT:SetWordWrap(false)
        tile.topTxt = topT

        local subT = tile:CreateFontString(nil, "OVERLAY")
        subT:SetFontObject(T.F.small)
        subT:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        subT:SetPoint("BOTTOMLEFT", tile, "BOTTOMLEFT", 8, 4)
        subT:SetPoint("BOTTOMRIGHT", tile, "BOTTOMRIGHT", -8, 4)
        subT:SetJustifyH("LEFT")
        subT:SetWordWrap(false)
        tile.subTxt = subT

        tile:SetScript("OnEnter", function(selfT)
            if selfT._enabled and not selfT._selected then
                selfT._border:SetColor({ T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.90 })
                selfT._bg:SetVertexColor(T.C.bg2[1], T.C.bg2[2], T.C.bg2[3], 1)
            end
        end)
        tile:SetScript("OnLeave", function(selfT)
            if selfT._enabled and not selfT._selected then
                selfT._border:SetColor(selfT._idleBorder or T.C.line2)
                selfT._bg:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
            end
        end)
        tile:SetScript("OnClick", function(selfT)
            if not selfT._enabled or not selfT._targetName then return end
            FG:PlaySound("CLICK")
            FG.Games:RequestSetRailTarget(selfT._targetName)
            rp:Hide()
        end)
        tile:Hide()
        rp.tiles[idx] = tile
    end

    function rp:OpenFor(anchor)
        local G = FG.Games
        local st = G and G.state
        if not st or not G:SupportsRailBetting(st.game) then self:Hide(); return end
        local me = G:GetMyPlayerEntry()
        local seats = G:GetSeatPlayers(false)
        if #seats == 0 then self:Hide(); return end

        local isRace = (st.game == FG.GAMES.RACE)
        local canLive = G:CanLiveSwitchRailPick()
        local isPreFlop = (st.phase == FG.PHASE.PLAYING and st.game == FG.GAMES.POKER and canLive)
        local activePick = (me and not canLive and me.nextBackTarget and me.nextBackTarget ~= "")
            and me.nextBackTarget or (me and me.backTarget) or ""

        if isPreFlop then
            self.eyebrow:SetText("LIVE PRE-FLOP PICK · SWITCH NOW")
            self.hintTxt:SetText("Pre-Flop is open — click any active seat to switch this hand's bet!")
        elseif not canLive then
            self.eyebrow:SetText("QUEUE PICK FOR NEXT HAND")
            self.hintTxt:SetText("Current round is locked — your new pick applies automatically next round.")
        else
            self.eyebrow:SetText(isRace and "PICK A MOUNT TO BACK" or "PICK A SEATED PLAYER TO BACK")
            self.hintTxt:SetText("Click any seat to back them immediately · You can also click Back in the roster.")
        end

        local shown = math.min(9, #seats)
        for i = 1, 9 do
            local tile = self.tiles[i]
            local sp = (i <= shown) and seats[i] or nil
            if sp then
                local sel = (activePick == sp.name)
                local folded = (isPreFlop and sp.status == "FOLD")
                local bCnt = G:GetRailBackersCount(sp.name)
                tile._targetName = sp.name
                tile._selected = sel
                tile._enabled = not folded
                tile:SetAlpha(folded and 0.42 or 1.0)

                if isRace then
                    local lc = G:GetRaceLaneColor(i)
                    local mt = G:GetRaceMount(sp.mountId)
                    local mName = (sp.mountName and sp.mountName ~= "") and sp.mountName or mt.name
                    tile._idleBorder = { lc.rgb[1], lc.rgb[2], lc.rgb[3], 0.45 }
                    tile.topTxt:SetText(string.format("%s#%d %s|r", lc.hex, i, mName))
                    tile.subTxt:SetText(FG:ShortName(sp.name) .. (bCnt > 0 and (" · " .. bCnt .. " rail") or "") .. (sel and " · PICKED" or ""))
                else
                    local r, g, b = FG:GetClassColorRGB(sp.name)
                    local hex = string.format("|cFF%02X%02X%02X", math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
                    tile._idleBorder = T.C.line2
                    tile.topTxt:SetText(string.format("%s#%d|r %s%s|r", T:Hex("muted"), i, hex, FG:ShortName(sp.name)))
                    local sub = folded and "Folded"
                        or (sel and (canLive and "Current pick" or "Queued for next round"))
                        or (bCnt > 0 and (bCnt .. (bCnt == 1 and " rail bettor" or " rail bettors")) or "Click to back")
                    tile.subTxt:SetText(sub)
                end

                if sel then
                    tile._border:SetColor(T.C.emerald)
                    tile._border:SetThickness(2)
                    tile._bg:SetVertexColor(T.C.emerald[1] * 0.14 + T.C.bg2[1] * 0.86, T.C.emerald[2] * 0.14 + T.C.bg2[2] * 0.86, T.C.emerald[3] * 0.14 + T.C.bg2[3] * 0.86, 1)
                    tile._glow:Show(false)
                else
                    tile._border:SetColor(tile._idleBorder)
                    tile._border:SetThickness(1)
                    tile._bg:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
                    tile._glow:Hide()
                end
                tile:Show()
            else
                tile:Hide()
            end
        end

        local rows = math.ceil(shown / 2)
        self:SetHeight(56 + rows * 40)
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 8)
        self:Show()
    end

    rp:Hide()
    self.railPickPopover = rp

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

function UI:IsPokerActionCurrent(sessionId, turnSeq)
    local G = FG.Games
    local st = G.state
    return self.activeMainView == "TABLE" and st.game == FG.GAMES.POKER and st.phase == FG.PHASE.PLAYING
        and not G:IsCombatPaused() and G:IsMyTurn() and st.sessionId == sessionId and st.turnSeq == turnSeq
end

function UI:SendPokerAction(action, sessionId, turnSeq, sound)
    if not self:IsPokerActionCurrent(sessionId, turnSeq) then return end
    local now = GetTime()
    if self._pokerSentSession == sessionId and self._pokerSentTurn == turnSeq
        and now - self._pokerSentAt < 1 then return end
    self._pokerSentSession, self._pokerSentTurn = sessionId, turnSeq
    self._pokerSentAt = now
    FG:PlaySound(sound)
    FG.Games:SendAction(action)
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
    if self.railPickPopover and self.railPickPopover:IsShown() then
        if not me or me.role ~= "RAIL" or not G:SupportsRailBetting(st.game) then
            self.railPickPopover:Hide()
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

    if st.paused then
        if self.pokerRaisePopover then self.pokerRaisePopover:Hide() end
        if self.railPickPopover then self.railPickPopover:Hide() end
        local who = st.pausedBy and st.pausedBy ~= "" and (" · " .. FG:ShortName(st.pausedBy)) or ""
        SetStatus("amber", true, "Paused for combat" .. who, "Play resumes when combat ends.", T.C.amberText)
        if G:IsAuthority() then
            btns[1] = { label = "Resume", variant = "primary", width = 96,
                ttTitle = "Resume play", ttBody = "Override this combat pause.",
                onClick = function() G:ForceResumeCombat() end }
        end
        self:LayoutActionButtons(btns, false)
        return
    end

    -- 1. LOBBY PHASE
    if st.phase == FG.PHASE.LOBBY then
        if isHost then
            local canStart, startReason = G:CanStartRound()
            local chk = G:GetBettingCheckInCounts()
            local funded = 0
            local shortNames = {}
            local total = #(st.players or {})
            for i = 1, total do
                local pl = st.players[i]
                if pl.nextVote ~= "SKIP" and pl.nextVote ~= "CASH" then
                    if pl.name == st.host or (pl.bankCopper or 0) >= entryNeed then
                        funded = funded + 1
                    else
                        table.insert(shortNames, FG:ShortName(pl.name))
                    end
                end
            end
            local nextDep, nextNeed = G:GetNextPlayerNeedingDeposit()

            if canStart then
                local sitTag = (chk.sittingOut > 0) and (" · " .. chk.sittingOut .. " sitting out") or ""
                local shortNote = (#shortNames > 0)
                    and (" · " .. #shortNames .. " short (" .. table.concat(shortNames, ", ") .. " will spectate)")
                    or (" · Pot " .. FG:FormatMoneyPlain(st.potCopper or (entryNeed * funded)))
                SetStatus(#shortNames > 0 and "amber" or "emerald", false, "Ready to deal",
                    chk.locked .. " betting" .. sitTag .. shortNote, T.C.text)
            else
                SetStatus("amber", false, "Waiting for locked bets",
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

            local hostNeedsLock = (me ~= nil and not G:IsConfirmed(me) and me.nextVote ~= "SKIP")
            if not hostNeedsLock then
                if nextDep then
                    local needAmt = nextNeed or nextDep.need or betNeed
                    table.insert(btns, {
                        label = "Collect: " .. FG:FirstName(nextDep.name), variant = "gold",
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
            end

            local hasWaiting = (chk.deciding > 0 or chk.unfunded > 0)
            local startLbl = canStart and (hasWaiting and ("Force start · " .. chk.locked) or ("Start round · " .. chk.locked)) or "Start round"
            if not canStart and startReason then
                if startReason:find("even", 1, true) then
                    startLbl = "Need even teams"
                elseif startReason:find("both", 1, true) or startReason:find("each champion", 1, true) then
                    startLbl = "Need both sides"
                elseif startReason:find("free gold", 1, true) then
                    startLbl = "Low bankroll"
                elseif #startReason <= 18 then
                    startLbl = startReason
                else
                    startLbl = "Need locked bets"
                end
            end
            table.insert(btns, {
                label = startLbl, variant = hostNeedsLock and "secondary" or "primary", enabled = canStart,
                ttTitle = canStart and (hasWaiting and "Force Start Round" or "Start Round") or "Cannot Start Yet",
                ttBody = canStart and (hostNeedsLock and "Start without locking your own bet (you will spectate this round)." or (hasWaiting and "Start with locked bets only. Undecided players will spectate." or "Deal the round immediately.")) or (startReason or "Waiting for players."),
                onClick = function()
                    FG:PlaySound("START")
                    G:StartGame()
                end,
            })
            if hostNeedsLock then
                table.insert(btns, {
                    label = "Lock Bet " .. FG:FormatMoneyPlain(entryNeed), variant = "primary",
                    ttTitle = "Confirm your stake", ttBody = "Join this round as a player. Other players must lock their own bets.",
                    onClick = function() FG:PlaySound("START"); G:SendNextRoundVote("CONT") end,
                })
            end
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
                        onClick = function() FG:PlaySound("COIN"); G:SendNextRoundVote("CASH"); FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank) end,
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
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Lock Bet, Sit Out, or Cash Out", T.C.amberText)
                elseif me.nextVote == "SKIP" then
                    SetStatus("amber", false, "Sitting out Round 1",
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " safe in Table Bank · Click Lock Bet to join", T.C.amberText)
                elseif me.nextVote == "CONT" then
                    SetStatus("emerald", false, "Bet locked in!",
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Waiting for Host to start", T.C.emeraldText)
                else
                    SetStatus("emerald", false, "Place your bet!",
                        "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Pick your bet above, then Lock Bet or Sit Out", T.C.text)
                end
                local votedSkip = (me.nextVote == "SKIP")
                local votedCont = (me.nextVote == "CONT")
                table.insert(btns, {
                    label = votedSkip and "Sitting out" or "Sit Out", variant = "secondary", width = 84, enabled = not votedSkip,
                    ttTitle = "Sit Out Round", ttBody = "Skip this round without cashing out. Your chips stay safely in Table Bank.",
                    onClick = function() FG:PlaySound("CLICK"); G:SendNextRoundVote("SKIP") end,
                })
                if myBank > 0 then
                    table.insert(btns, {
                        label = "Cash out " .. FG:FormatMoneyPlain(myBank), variant = "gold",
                        onClick = function() FG:PlaySound("COIN"); G:SendNextRoundVote("CASH"); FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank) end,
                    })
                end
                table.insert(btns, {
                    label = votedCont and "Locked In" or ("Lock Bet (" .. FG:FormatMoneyPlain(entryNeed) .. ")"),
                    variant = "primary", enabled = not votedCont,
                    ttTitle = "Lock In Bet", ttBody = "Confirm you are betting " .. FG:FormatMoneyPlain(entryNeed) .. " on this round.",
                    onClick = function() FG:PlaySound("START"); G:SendNextRoundVote("CONT") end,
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
                    local qNote = (me.nextBackTarget and me.nextBackTarget ~= "") and (" · Next: " .. FG:FirstName(me.nextBackTarget)) or ""
                    SetStatus("azure", false, "Betting behind " .. FG:ShortName(me.backTarget), who .. " · " .. dHint .. qNote, T.C.text)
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
                local sessionId, turnSeq = st.sessionId, st.turnSeq
                local toCall = math.max(0, (pk.currentBet or 0) - (me.streetBet or 0))
                local step = pk.betStep or G:GetPokerUnitCopper()
                local avail = isHost and G:GetHostLiquidityStatus().freeGold or (me.bankCopper or 0)
                local maxAdd = math.max(0, avail - toCall)
                local canRaise = ((pk.streetRaises or 0) < 2) and (maxAdd > 0)
                SetStatus("emerald", true, "Your turn · " .. stName,
                    (toCall > 0 and ("To call " .. FG:FormatMoneyPlain(toCall)) or "No bet to call") .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0),
                    T.C.emeraldText)
                table.insert(btns, {
                    label = "Fold", variant = "danger", width = 76,
                    onClick = function()
                        if self.pokerRaisePopover then self.pokerRaisePopover:Hide() end
                        self:SendPokerAction("FOLD", sessionId, turnSeq, "STAND")
                    end,
                })
                table.insert(btns, {
                    label = (toCall > 0) and ("Call " .. FG:FormatMoneyPlain(math.min(toCall, math.max(0, avail)))) or "Check",
                    variant = "secondary", width = toCall == 0 and 104 or nil,
                    enabled = toCall == 0 or (avail > 0 and (not isHost or toCall <= avail)),
                    onClick = function()
                        if self.pokerRaisePopover then self.pokerRaisePopover:Hide() end
                        self:SendPokerAction(toCall > 0 and "CALL" or "CHECK", sessionId, turnSeq, "CLICK")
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
                        if not self:IsPokerActionCurrent(sessionId, turnSeq) then return end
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
                    local qNote = (me.nextBackTarget and me.nextBackTarget ~= "") and (" · Next: " .. FG:FirstName(me.nextBackTarget)) or ""
                    SetStatus("azure", false, "Rail bet: " .. FG:ShortName(me.backTarget),
                        who .. " · " .. stName .. " · Rail Pot " .. FG:FormatMoneyPlain(rPot) .. qNote, T.C.text)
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
                        who .. " · Range 1-" .. maxR .. " · Shared pot " .. FG:FormatMoneyPlain(st.potCopper), T.C.text)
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
                local qNote = (me.nextBackTarget and me.nextBackTarget ~= "") and (" · Next: " .. FG:FirstName(me.nextBackTarget)) or ""
                SetStatus("emerald", true, "Backing #" .. tIdx .. " \"" .. tName .. "\"",
                    seatCnt .. " mounts" .. (railCnt > 0 and (" · " .. railCnt .. " trackside") or "") .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0) .. qNote, T.C.emeraldText)
            else
                SetStatus("emerald", true, "Mount Derby racing!",
                    seatCnt .. " mounts" .. (railCnt > 0 and (" · " .. railCnt .. " side bettors") or "") .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0), T.C.emeraldText)
            end

        elseif st.game == FG.GAMES.TUG then
            local tg = st.tug or {}
            if tg.phase == "COUNTDOWN" then
                SetStatus("gold", true, "GET READY... " .. tostring(tg.countdown or 3),
                    "Hands on A & D! Alternate A and D as fast as you can when it hits GO!", T.C.goldText)
            else
                local myTeam = (me and me.side == 2) and (T:Hex("azure") .. "Team Azure|r") or (T:Hex("crimson") .. "Team Crimson|r")
                local potTxt = FG:FormatMoneyPlain(st.potCopper or 0)
                if me then
                    SetStatus("emerald", true, "SPAM  A  &  D  TO PULL!!",
                        "Pulling for " .. myTeam .. " · Pot " .. potTxt .. " · Press A & D (or click keys above!)", T.C.emeraldText)
                else
                    SetStatus("azure", false, "Tug of War in progress!",
                        "Team Crimson (" .. tostring(tg.p1 or 0) .. ") vs Team Azure (" .. tostring(tg.p2 or 0) .. ") · Pot " .. potTxt, T.C.text)
                end
            end
        end

    -- 3. PAYOUT PHASE (Pure, Clean Results Screen — Always Returns to Lobby Between Games!)
    elseif st.phase == FG.PHASE.PAYOUT then
        if isHost then
            local cashAcct, isCashReq = G:GetNextBankCashoutAccount()
            local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
            local lobbyReady = 0
            for i = 1, #(st.players or {}) do
                if st.players[i].nextVote == "LOBBY" then lobbyReady = lobbyReady + 1 end
            end
            local readyNote = (lobbyReady > 0) and (" · " .. lobbyReady .. " ready for lobby") or " · Return to Lobby for next round"

            if cashAcct and G.cashoutRequests and G.cashoutRequests[cashAcct.name] then
                SetStatus("gold", true, "Cash-out requested",
                    FG:ShortName(cashAcct.name) .. " · " .. FG:FormatMoneyPlain(cashAcct.balance), T.C.goldText)
            elseif st.game == FG.GAMES.BLACKJACK then
                local hNet = G:GetHouseNetCopper()
                local hc = (hNet > 0 and T.C.emeraldText) or (hNet < 0 and T.C.crimsonText) or T.C.goldText
                SetStatus("gold", false, "House " .. FG:FormatMoneyPlain(hNet, true),
                    "Escrow " .. FG:FormatMoneyPlain(liab) .. readyNote, hc, true)
            elseif (st.rakeCopper or 0) > 0 then
                SetStatus("gold", false, "Rake +" .. FG:FormatMoneyPlain(st.rakeCopper),
                    "Escrow " .. FG:FormatMoneyPlain(liab) .. readyNote, T.C.goldText, true)
            else
                SetStatus("gold", false, "Round complete!",
                    "Escrow " .. FG:FormatMoneyPlain(liab) .. readyNote, T.C.goldText)
            end

            if cashAcct and isCashReq then
                table.insert(btns, {
                    label = "Cash out: " .. FG:FirstName(cashAcct.name), variant = "gold",
                    ttTitle = "Cash Out Requested", ttBody = FG:ShortName(cashAcct.name) .. " requested to cash out " .. FG:FormatMoneyPlain(cashAcct.balance) .. " from Table Bank.",
                    onClick = function()
                        FG:PlaySound("CLICK")
                        FG.Trade:OpenTradeWithPlayer(cashAcct.name, "CASHOUT", cashAcct.balance)
                    end,
                })
            end

            table.insert(btns, {
                label = "Next Round (Lobby)", variant = "primary", width = 148,
                ttTitle = "Return to Lobby for Next Round",
                ttBody = "Return everyone to the Lobby with all Table Bank stacks intact to place fresh bets (rolls new Battle Arena champions!).",
                onClick = function() FG:PlaySound("CLICK"); G:ReturnToLobby() end,
            })
        else
            -- Player or Spectator Results Screen (Clean Result + Cash Out + Next Round Lobby!)
            if me then
                local net = me.net or 0
                local resCol = (net > 0 and T.C.emeraldText) or (net < 0 and T.C.crimsonText) or T.C.goldText
                local resTitle = (net > 0 and ("Won +" .. FG:FormatMoneyPlain(net)))
                    or (net < 0 and ("Lost " .. FG:FormatMoneyPlain(net)))
                    or (me.status == "NEXT" and "Joined for next round" or "Push")
                local resSub = (me.resultText and me.resultText ~= "" and (me.resultText .. " · ") or "")
                    .. "Stack " .. FG:FormatMoneyPlain(myBank) .. " · Return to Lobby to place next bet"
                SetStatus(net > 0 and "emerald" or (net < 0 and "crimson" or "gold"), false, resTitle, resSub, resCol, net ~= 0)

                local votedCash = (me.nextVote == "CASH")
                local votedLobby = (me.nextVote == "LOBBY")
                if myBank > 0 then
                    table.insert(btns, {
                        label = votedCash and "Cash req." or ("Cash out " .. FG:FormatMoneyPlain(myBank)),
                        variant = "gold", enabled = not votedCash,
                        ttTitle = "Cash Out Stack", ttBody = "Notifies the host and opens trade to withdraw your chips.",
                        onClick = function()
                            FG:PlaySound("COIN")
                            G:SendNextRoundVote("CASH")
                            FG.Trade:OpenTradeWithPlayer(st.host, "CASHOUT", myBank)
                        end,
                    })
                end
                table.insert(btns, {
                    label = (votedLobby and not G:IsAuthority()) and "Waiting for Lobby" or "Next Round (Lobby)",
                    variant = "primary", width = 148, enabled = G:IsAuthority() or not votedLobby,
                    ttTitle = "Return to Lobby",
                    ttBody = "Head back to the Lobby to see fresh matchups, switch horses/fighters, deposit, or sit out.",
                    onClick = function()
                        FG:PlaySound("CLICK")
                        G:SendNextRoundVote("LOBBY")
                    end,
                })
            else
                SetStatus("neutral", false, "Round complete!", "Return to Lobby to join & place your bet for the next round", T.C.text2)
                if G:IsAuthority() then
                    table.insert(btns, {
                        label = "Next Round (Lobby)", variant = "primary", width = 148,
                        onClick = function() FG:PlaySound("CLICK"); G:ReturnToLobby() end,
                    })
                else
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
    end

    self:LayoutActionButtons(btns, showSkip)
end

---------------------------------------------------------------------
-- Zone 5: Dockable Side Roster Drawer (352 x 640, right of main window!)
-- Auto-opens for Host; optional toggle for Players via Context Strip "Roster"
---------------------------------------------------------------------
function UI:BuildSessionRoster(parent)
    local T = FG.Theme
    local drawer = CreateFrame("Frame", "GambleMateRosterDrawer", parent)
    drawer:SetSize(352, 640)
    drawer:SetClampedToScreen(true)
    drawer:SetPoint("TOPLEFT", parent, "TOPRIGHT", 8, 0)
    drawer:EnableMouse(true)
    T:Shadow(drawer, 6)
    local bg = T:Fill(drawer, T.C.bg0, "BACKGROUND", -6, 1)
    T:Gradient(bg, "VERTICAL", T.C.bg0, T.C.bg1)
    T:Border(drawer, T.C.line2, 1, 1)
    T:Shine(drawer)

    -- Drawer Header (h = 44, matches main window HeaderBar!)
    local dHdr = CreateFrame("Frame", nil, drawer)
    dHdr:SetHeight(44)
    dHdr:SetPoint("TOPLEFT", drawer, "TOPLEFT", 1, -1)
    dHdr:SetPoint("TOPRIGHT", drawer, "TOPRIGHT", -1, -1)
    T:Fill(dHdr, T.C.bg1, "BACKGROUND", -5, 0)
    local hDiv = T:Line(dHdr, true, nil, T.C.line1)
    hDiv:SetPoint("BOTTOMLEFT", dHdr, "BOTTOMLEFT", 0, 0)
    hDiv:SetPoint("BOTTOMRIGHT", dHdr, "BOTTOMRIGHT", 0, 0)

    local dTitle = dHdr:CreateFontString(nil, "OVERLAY")
    dTitle:SetFontObject(T.F.h2)
    dTitle:SetPoint("LEFT", dHdr, "LEFT", 12, 0)
    dTitle:SetText("Table Roster")

    local dCountChip = T:Chip(dHdr, "0", "neutral", { height = 18 })
    dCountChip:SetPoint("LEFT", dTitle, "RIGHT", 8, 0)
    drawer.countChip = dCountChip

    local dClose = T:IconButton(dHdr, "x", 22, "Hide Roster Drawer", "Collapse the side roster drawer (click Roster to reopen).")
    dClose:SetPoint("RIGHT", dHdr, "RIGHT", -10, 0)
    dClose:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        self.rosterDrawerPref = false
        self:Refresh()
    end)

    -- Tall 18-Row Table inside Drawer (336px wide, 28px rows)
    local cols = {
        { key = "player",  label = "PLAYER", x = 8,   w = 136 },
        { key = "stack",   label = "STACK",  x = 148, w = 68  },
        { key = "actions", label = "STATUS", x = 218, w = 110, align = "RIGHT" },
    }
    local tbl = T:Table(drawer, 336, cols, 28, ROSTER_VISIBLE, function(delta)
        self.rosterOffset = math.max(0, (self.rosterOffset or 0) - delta)
        if FG.Games and FG.Games:HasActiveSession() then
            self:RefreshSessionRoster(FG.Games.state)
        end
    end, { emptyIcon = FG.ICONS.COIN, emptyTitle = "No one seated yet", emptyHint = "Players join from their table or via Invite group." })
    tbl:SetPoint("TOPLEFT", drawer, "TOPLEFT", 8, -52)

    for i = 1, ROSTER_VISIBLE do
        local row = tbl.rows[i]
        row.dot = T:StatusDot(row, "neutral", 6)
        row.dot:SetPoint("LEFT", row, "LEFT", 6, 0)

        row.nameTxt = row:CreateFontString(nil, "OVERLAY")
        row.nameTxt:SetFontObject(T.F.small)
        row.nameTxt:SetPoint("LEFT", row, "LEFT", 16, 0)
        row.nameTxt:SetWidth(128)
        row.nameTxt:SetJustifyH("LEFT")
        row.nameTxt:SetWordWrap(false)

        row.stackTxt = row:CreateFontString(nil, "OVERLAY")
        row.stackTxt:SetFontObject(T.F.num)
        row.stackTxt:SetPoint("LEFT", row, "LEFT", 148, 0)
        row.stackTxt:SetWidth(68)
        row.stackTxt:SetJustifyH("LEFT")
        row.stackTxt:SetWordWrap(false)

        -- Right column shows either Host management buttons (Dep/Cash/X) OR compact Bet/Hand/Result text!
        row.gameTxt = row:CreateFontString(nil, "OVERLAY")
        row.gameTxt:SetFontObject(T.F.small)
        row.gameTxt:SetPoint("RIGHT", row, "RIGHT", -8, 0)
        row.gameTxt:SetWidth(112)
        row.gameTxt:SetJustifyH("RIGHT")
        row.gameTxt:SetWordWrap(false)

        row.cashBtn = T:Button(row, "gold", "S", "Cash", { width = 44, height = 20 })
        row.cashBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.cashBtn:Hide()

        row.kickBtn = T:IconButton(row, "x", 20, "Remove Player", "Remove this player from the lobby.")
        row.kickBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.kickBtn:Hide()

        row.depBtn = T:Button(row, "secondary", "S", "Dep", { width = 38, height = 20 })
        row.depBtn:SetPoint("RIGHT", row.cashBtn, "LEFT", -4, 0)
        row.depBtn:Hide()

        row.backBtn = T:Button(row, "secondary", "S", "Back", { width = 54, height = 20 })
        row.backBtn:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.backBtn:Hide()
    end

    drawer:Hide()
    self.rosterCard = drawer
    self.rosterDrawer = drawer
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

    if self.rosterDrawer and self.rosterDrawer.countChip then
        self.rosterDrawer.countChip:SetText(tostring(total))
    end
    self.rosterTable:SetHeaderLabel("player", "PLAYER · " .. total)
    self.rosterTable:SetHeaderLabel("actions", (isHost and (st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT)) and "MANAGE" or "STATUS")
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
            local crown = (p.name == st.host) and (" " .. FG:Icon(FG.ICONS.CROWN, 10)) or ""
            local railTag = isRail and (" " .. T:Hex("azure") .. "R|r") or ""
            local voteTag = ""
            if st.phase == FG.PHASE.PAYOUT or st.phase == FG.PHASE.LOBBY then
                if p.nextVote == "CONT" then voteTag = " " .. T:Hex("emerald") .. "RDY|r"
                elseif p.nextVote == "LOBBY" then voteTag = " " .. T:Hex("azure") .. "LOB|r"
                elseif p.nextVote == "SKIP" then voteTag = " " .. T:Hex("amber") .. "OUT|r"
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
                T:SetMoneyText(row.stackTxt, sCol .. FG:FormatMoneyPlain(stack) .. "|r")
            elseif stack > 0 then
                T:SetMoneyText(row.stackTxt, T:Hex("amber") .. FG:FormatMoneyPlain(stack) .. "|r")
            elseif stack < 0 then
                T:SetMoneyText(row.stackTxt, T:Hex("crimson") .. FG:FormatMoneyPlain(stack, true) .. "|r")
            else
                row.stackTxt:SetText(T:Hex("muted") .. "—|r")
            end

            -- Compact status text for right column (shown when buttons aren't taking that slot)
            local statusStr = ""
            if st.phase == FG.PHASE.PAYOUT then
                local net = p.net or 0
                local ppsSuf = (st.game == FG.GAMES.TUG) and string.format(" %s%.1f/s|r", T:Hex("gold"), p.tugPps or p.mult or 0) or ""
                if net > 0 then statusStr = T:Hex("emerald") .. "+" .. FG:FormatMoneyPlain(net) .. "|r" .. ppsSuf
                elseif net < 0 then statusStr = T:Hex("crimson") .. FG:FormatMoneyPlain(net) .. "|r" .. ppsSuf
                else statusStr = T:Hex("gold") .. "PUSH|r" .. ppsSuf end
            elseif isRail and st.game == FG.GAMES.RACE then
                local tgtIdx = G:GetPlayerSeatIndex(p.backTarget) or 1
                local lc = G:GetRaceLaneColor(tgtIdx)
                statusStr = lc.hex .. "Bet #" .. tgtIdx .. "|r"
            elseif isRail then
                statusStr = T:Hex("azure") .. "Bet: " .. FG:FirstName(p.backTarget or "?") .. "|r"
            elseif st.game == FG.GAMES.RACE then
                local lc = G:GetRaceLaneColor(raceSeatIdx or 1)
                statusStr = lc.hex .. "#" .. (raceSeatIdx or 1) .. " " .. ((p.mountName and p.mountName ~= "") and p.mountName or "Mount") .. "|r"
            elseif st.game == FG.GAMES.BATTLE then
                local m = G:GetBattleMatchup((st.battle and st.battle.matchupId) or st.battleMatchup)
                local f = (p.side == 2) and m.f2 or m.f1
                statusStr = f.color .. f.name .. "|r"
            elseif st.game == FG.GAMES.TUG then
                local teamStr = (p.side == 2) and (T:Hex("azure") .. "Azure|r") or (T:Hex("crimson") .. "Crimson|r")
                if st.phase == FG.PHASE.PLAYING then
                    local pps = p.tugPps or p.mult or 0
                    statusStr = string.format("%s · %s%.1f/s|r", teamStr, T:Hex("gold"), pps)
                else
                    statusStr = (p.side == 2) and (T:Hex("azure") .. "Team Azure|r") or (T:Hex("crimson") .. "Team Crimson|r")
                end
            elseif (st.game == FG.GAMES.DICE or st.game == FG.GAMES.DEATHROLL) and p.roll then
                statusStr = T:Hex("gold") .. (p.forcedRoll and "Host roll " or "Roll ") .. tostring(p.roll) .. "|r"
            else
                statusStr = T:Hex("muted") .. (p.resultText ~= "" and p.resultText or (p.status or "READY")) .. "|r"
            end

            row.depBtn:Hide()
            row.cashBtn:Hide()
            row.kickBtn:Hide()
            row.backBtn:Hide()
            row.gameTxt:Hide()

            local showingHostBtns = isHost and not isMeRow and (st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT)
            if showingHostBtns then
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
            else
                T:SetMoneyText(row.gameTxt, statusStr)
                row.gameTxt:Show()
            end

            local betLine = isRail and ("Backing: " .. FG:ShortName(p.backTarget or "?")) or (p.resultText or "")
            row._tooltipTitle = FG:ShortName(p.name)
            row._tooltipBody = (betLine ~= "" and (betLine .. "\n") or "") .. "Table Bank stack: " .. FG:FormatMoneyPlain(stack, stack < 0)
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
    self.bankJrnCard = jrnCard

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
        self.bankKpi2:SetData(FG:FormatMoneyUI(liq.freeGold or 0, false, 13), "After escrow and wagers", fCol, liq.canCover and T.C.emerald or T.C.crimson)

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
                T:SetMoneyText(row.balTxt, FG:FormatMoneyUI(ac.balance, ac.balance < 0, 12))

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
                row.cashBtn:SetLabel("Cash out")
                row.cashBtn:SetTooltip("Cash Out Player", "Open trade to return " .. FG:FormatMoneyPlain(balAmt) .. " from Table Bank to " .. FG:ShortName(tName) .. ".")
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
            self.bankKpi3:SetData("Deposit needed", FG:FormatMoneyPlain(need), T.C.amberText, T.C.amber)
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
                T:SetMoneyText(row.balTxt, FG:FormatMoneyUI(myBal, false, 12))
                row.statusChip:SetTone(myBal >= betNeed and "emerald" or "amber")
                row.statusChip:SetText(myBal >= betNeed and "FUNDED" or "TOP UP")
                row.statusChip:SetPulse(false)
                row.depBtn:SetScript("OnClick", function()
                    FG:PlaySound("CLICK")
                    FG.Trade:OpenTradeWithPlayer(st.host, "DEPOSIT", need > 0 and need or betNeed)
                end)
                row.depBtn:Show()
                row.cashBtn:SetLabel("Req. Cash")
                row.cashBtn:SetTooltip("Request Cash Out", "Notify " .. FG:ShortName(st.host) .. " that you want to cash out your " .. FG:FormatMoneyPlain(myBal) .. " stack and open trade.")
                row.cashBtn:SetShown(myBal > 0)
                if myBal > 0 then
                    row.cashBtn:SetScript("OnClick", function()
                        FG:PlaySound("COIN")
                        if st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT then
                            G:SendNextRoundVote("CASH")
                        end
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

    -- Financial Journal Table (Host sees full Escrow Journal; Players see ONLY their own transactions!)
    local rawJournal = FG.Ledger and FG.Ledger:GetJournal() or {}
    local journal = rawJournal
    if not isHost then
        journal = {}
        for i = 1, #rawJournal do
            local j = rawJournal[i]
            if j and j.counterparty and FG:IsMe(j.counterparty) then
                table.insert(journal, j)
            end
        end
    end
    local jTotal = #journal
    if self.bankJrnCard and self.bankJrnCard.eyebrow then
        self.bankJrnCard.eyebrow:SetText((isHost and "FINANCIAL JOURNAL · " or "YOUR TRANSACTIONS · ") .. jTotal)
    end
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
            T:SetMoneyText(row.amtTxt, FG:FormatMoneyUI(j.copper or 0, true, 11))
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

function UI:IsTableStageVisible(stage)
    return self.activeMainView == "TABLE" and stage and stage:IsVisible()
        and FG.Games and FG.Games:HasActiveSession()
end

function UI:StopAllStageAnimations(includeCelebration)
    self._animationKey = nil
    if self.battleAnimTicker or self._battleFxTicker then self._loadedBattleSession = nil end
    if self.raceAnimTicker or self._racePendingStart then self._loadedRaceSession = nil end
    local tickers = { "diceAnimTicker", "battleAnimTicker", "raceAnimTicker", "slotAnimTicker" }
    if includeCelebration then table.insert(tickers, "epicAnimTicker") end
    for _, key in ipairs(tickers) do
        local ticker = self[key]
        if ticker and ticker.Cancel then ticker:Cancel() end
        self[key] = nil
    end
    if FG.Games then
        FG.Games:CancelPausableTimer("race_open")
        if self.battleBox1 and self.battleBox1.model then FG.Games:CancelPausableTimer(self.battleBox1.model) end
        if self.battleBox2 and self.battleBox2.model then FG.Games:CancelPausableTimer(self.battleBox2.model) end
    end
    self._racePendingStart = false
    self._battleRunId = (self._battleRunId or 0) + 1
    self._raceRunId = (self._raceRunId or 0) + 1
    self:ResetBattleFX()
    self:StopRaceWinnerSparkles()
    if includeCelebration and self.epicOverlay then self.epicOverlay:Hide() end
end

function UI:PlaySlotAnimation(playerName)
    local p = FG.Games:GetPlayerEntry(playerName)
    if not p or #(p.reels or {}) < 3 then return end
    local target = { p.reels[1], p.reels[2], p.reels[3] }
    self._lastSlotPlayer = p.name
    if not self:IsTableStageVisible(self.stageSlots) then return end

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
    local roller = FG.Games:GetPlayerEntry(rollerName)
    local st = FG.Games.state
    self._lastDiceRoll = {
        player = rollerName, roll = finalRoll, max = maxRoll,
        sessionId = st.sessionId, forced = roller and roller.forcedRoll,
    }
    if not self:IsTableStageVisible(self.stageDice) then return end
    if not self.visualDie1 or not self.visualDie2 or not self.diceRollBox or not self.diceFelt then return end
    if self.diceAnimTicker and self.diceAnimTicker.Cancel then
        self.diceAnimTicker:Cancel()
        self.diceAnimTicker = nil
    end

    FG:PlaySound("DICE_TICK")

    local who = FG:ShortName(rollerName or "?")
    if self._lastDiceRoll.forced then who = who .. " (host roll)" end
    local ceiling = math.max(1, tonumber(maxRoll) or 1000)
    local target = tonumber(finalRoll) or 1
    local ticks = 0
    local maxTicks = 16

    -- Bring up this player's 3D character model and play their THROW animation!
    if self.diceRollerModel and rollerName then
        if self._diceRollerShown ~= rollerName then
            self._diceRollerShown = rollerName
            self:ApplyTugPlayerModel(self.diceRollerModel, rollerName, 0.72, ANIM_READY)
        end
        if self.diceRollerModel.SetAnimation then
            self.diceRollerModel:SetAnimation(51) -- Cast/Throw motion!
        end
        if self.diceRollerNameTxt then
            local cr, cg, cb = FG:GetClassColorRGB(rollerName)
            self.diceRollerNameTxt:SetTextColor(cr, cg, cb, 1)
            self.diceRollerNameTxt:SetText(FG:IsMe(rollerName) and "YOU (Rolling!)" or who)
        end
        if self.diceRollerCard then
            self.diceRollerCard._border:SetColor(T.C.gold)
        end
    end

    self.diceRollWhoTxt:SetText(who .. " throws...")
    self.diceRollBox._glow:Hide()
    if self.visualDie1._glow then self.visualDie1._glow:Hide() end
    if self.visualDie2._glow then self.visualDie2._glow:Hide() end

    self.diceAnimTicker = FG:NewTicker(0.048, function()
        if FG.Games and FG.Games:IsCombatPaused() then return end
        ticks = ticks + 1
        local done = (ticks >= maxTicks)
        local t = ticks / maxTicks

        -- Parabolic throw arc launching from the 3D character on the left across the rolling felt!
        local easeX = 1 - (1 - t) * (1 - t)
        local x1 = -112 + easeX * 70
        local x2 = -98 + easeX * 140
        local damp = math.max(0, 1 - t)
        local bounce1 = done and 4 or (math.abs(math.sin(t * math.pi * 2.5)) * 34 * damp + 2)
        local bounce2 = done and -4 or (math.abs(math.sin(t * math.pi * 3.0 + 0.6)) * 38 * damp - 4)

        self.visualDie1:ClearAllPoints()
        self.visualDie1:SetPoint("CENTER", self.diceFelt, "CENTER", math.floor(x1), math.floor(bounce1))
        self.visualDie2:ClearAllPoints()
        self.visualDie2:SetPoint("CENTER", self.diceFelt, "CENTER", math.floor(x2), math.floor(bounce2))

        -- Dynamic 3D shadow scaling & 3D bevel shifting during tumble!
        if self.visualDie1._shadow then
            local sc1 = math.max(0.55, 1 - (bounce1 / 65))
            self.visualDie1._shadow:SetSize(math.floor(52 * sc1), math.floor(14 * sc1))
            self.visualDie1._shadow:ClearAllPoints()
            self.visualDie1._shadow:SetPoint("BOTTOM", self.visualDie1, "BOTTOM", 3, -9 - math.floor(bounce1 * 0.45))
        end
        if self.visualDie2._shadow then
            local sc2 = math.max(0.55, 1 - (math.max(0, bounce2) / 65))
            self.visualDie2._shadow:SetSize(math.floor(52 * sc2), math.floor(14 * sc2))
            self.visualDie2._shadow:ClearAllPoints()
            self.visualDie2._shadow:SetPoint("BOTTOM", self.visualDie2, "BOTTOM", 3, -9 - math.floor(math.max(0, bounce2) * 0.45))
        end

        -- Subtle 3D tumbling perspective squash/depth on mid-air frames
        local d1w = done and 52 or (46 + ((ticks % 3) * 3))
        local d2w = done and 52 or (46 + (((ticks + 1) % 3) * 3))
        self.visualDie1:SetSize(d1w, 52)
        self.visualDie2:SetSize(d2w, 52)

        if done then
            local f1 = (target == 1) and 1 or ((target % 6) + 1)
            local f2 = (target == 1) and 1 or ((math.floor(target / 7) % 6) + 1)
            local isDeathOne = (target == 1 and FG.Games.state.game == FG.GAMES.DEATHROLL)
            self:SetDieFace(self.visualDie1, f1, isDeathOne)
            self:SetDieFace(self.visualDie2, f2, isDeathOne)
            if self.visualDie1._glow then
                self.visualDie1._glow:SetColor(isDeathOne and T.C.crimson or T.C.gold, 0.40)
                self.visualDie1._glow:Show(false)
            end
            if self.visualDie2._glow then
                self.visualDie2._glow:SetColor(isDeathOne and T.C.crimson or T.C.gold, 0.40)
                self.visualDie2._glow:Show(false)
            end
            FG:PlaySound(isDeathOne and "LOSE" or "DICE_STOP")
            local col = isDeathOne and T.C.crimsonText or T.C.goldText
            self.diceRollNumTxt:SetTextColor(col[1], col[2], col[3], 1)
            self.diceRollNumTxt:SetText(tostring(target))
            self.diceRollWhoTxt:SetText(who .. " · 1-" .. ceiling)
            local resultColor = isDeathOne and T.C.crimson or (FG.Games:IsCombatPaused() and T.C.line2 or T.C.emerald)
            self.diceRollBox._border:SetColor(resultColor)
            if isDeathOne then self.diceRollBox._glow:Show(false) end

            -- 3D Character reaction pose (CHEER on huge roll, DEATH/WOUND on Deathroll 1!)
            if self.diceRollerModel and self.diceRollerModel.SetAnimation then
                if isDeathOne then
                    self.diceRollerModel._fgIdleAnim = 1
                    self.diceRollerModel:SetAnimation(1)
                elseif target >= math.max(800, ceiling * 0.85) then
                    self.diceRollerModel._fgIdleAnim = 68
                    self.diceRollerModel:SetAnimation(68)
                else
                    self.diceRollerModel._fgIdleAnim = ANIM_READY
                end
            end
            if self.diceRollerCard then
                self.diceRollerCard._border:SetColor(resultColor)
            end
            if self.diceRollerNameTxt then
                self.diceRollerNameTxt:SetText(who .. " rolled " .. tostring(target))
            end

            if FG.Games.state.game == FG.GAMES.DICE and target >= 800 and FG:IsMe(rollerName) then
                local tier = (target >= 900) and "MEGA" or "WIN"
                local hdr = (target >= 900) and ("MONSTER ROLL " .. target .. "!") or ("HIGH ROLL " .. target)
                self:PlayEpicCelebration(hdr, "You set the bar high!", tier)
            end
            if self.diceAnimTicker and self.diceAnimTicker.Cancel then
                self.diceAnimTicker:Cancel()
            end
            self.diceAnimTicker = nil
        else
            if ticks % 4 == 0 then FG:PlaySound("DICE_TICK") end
            self:SetDieFace(self.visualDie1, math.random(1, 6), false)
            self:SetDieFace(self.visualDie2, math.random(1, 6), false)
            self.diceRollNumTxt:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
            self.diceRollNumTxt:SetText(tostring(math.random(1, ceiling)))
        end
    end)
end

function UI:PlayEpicCelebration(titleText, subText, tier)
    local T = FG.Theme
    local epic = self.epicOverlay
    if not epic or not self:IsTableStageVisible(self.stageCard)
        or FG.Games.state.phase == FG.PHASE.LOBBY then return end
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
    local participated = me and me.status ~= "NEXT"
    local myNet = participated and (me.net or 0) or nil
    local iWon  = PlayerWonPayout(st, me)
    local iLost = (myNet ~= nil and myNet < 0)

    local function ShowPersonalOutcome(winTitle, winSub, loseTitle, winnerSummary, megaWin)
        if iWon then
            self:PlayEpicCelebration(winTitle, winSub, megaWin and "MEGA" or "WIN")
        elseif iLost then
            self:PlayEpicCelebration(loseTitle .. " (" .. FG:FormatMoneyPlain(myNet) .. ")", winnerSummary, "LOSE")
        else
            self:PlayEpicCelebration(participated and "PUSH" or "ROUND COMPLETE", winnerSummary, "NEUTRAL")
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
            if me.status == "NEXT" then return end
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

-- A display ID can be accepted without having a model on this client, so trust
-- only the load event or an actual model file (display ID on older clients).
local function IsModelLoaded(mdl)
    if mdl._fgLoaded then return true end
    local getter = mdl.GetModelFileID or mdl.GetDisplayInfo
    if not getter then return true end
    return (tonumber(getter(mdl)) or 0) ~= 0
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
    mdl._fgLoaded = false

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
            selfMdl._fgLoaded = true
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
        if IsModelLoaded(mdl) then
            if fallbackIcon then fallbackIcon:Hide() end
            return
        end
        if mdl.SetDisplayInfo then mdl:SetDisplayInfo(reqId) end
        ApplyCameraAndPose(mdl)
        FG:After(0.45, function()
            if not mdl or mdl._fgRequestedDisplayId ~= reqId then return end
            if fallbackIcon and IsModelLoaded(mdl) then fallbackIcon:Hide() end
        end)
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
        FG.Games:SchedulePausableAfter(mdl, 1.10, function()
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
        FG.Games:SchedulePausableAfter(mdl, resetDelay, function()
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

local function StageRoundPlaying(tableId, sid, game)
    local current = FG.Games.state
    return current.phase == FG.PHASE.PLAYING and current.sessionId == sid
        and current.tableId == tableId and current.game == game
end

local function StageAnimationKey(st)
    return table.concat({ st.tableId, st.sessionId, st.game }, ":")
end

function UI:UpdateStageAnimationClock()
    local clock, G = self._animClock, FG.Games
    if not clock then return 0 end
    if not G or not G:HasActiveSession() or G.state.phase ~= FG.PHASE.PLAYING or StageAnimationKey(G.state) ~= clock.key then
        if clock.ticker then clock.ticker:Cancel() end
        self._animClock = nil
        return 0
    end
    local now = GetTime and GetTime() or 0
    local dt = math.max(0, now - clock.lastAt)
    clock.lastAt = now
    if not G:IsCombatPaused() then clock.elapsed = clock.elapsed + dt end
    return clock.elapsed
end

function UI:GetStageAnimationElapsed(st)
    local key = StageAnimationKey(st)
    local clock = self._animClock
    if not clock or clock.key ~= key then
        if clock and clock.ticker then clock.ticker:Cancel() end
        local now = GetTime and GetTime() or 0
        clock = { key = key, elapsed = 0, lastAt = now }
        self._animClock = clock
        -- Sample combat pauses even while the Table stage is hidden.
        clock.ticker = FG:NewTicker(0.05, function() self:UpdateStageAnimationClock() end)
        self._animStartTime = { [key] = now }
        self._finishedBattleSession, self._finishedRaceSession = nil, nil
        self._loadedBattleSession, self._loadedRaceSession = nil, nil
    end
    return self:UpdateStageAnimationClock()
end

function UI:BeginAnimation(game)
    local st = FG.Games.state
    if st.phase ~= FG.PHASE.PLAYING or st.game ~= game then return false end
    local key = table.concat({ st.tableId, st.sessionId, game }, ":")
    if self._animationKey == key then return false end
    self._animationKey = key
    return true
end

function UI:PlayBattleAnimation(battle)
    local T = FG.Theme
    local G = FG.Games
    local st = G.state
    if st.phase ~= FG.PHASE.PLAYING or st.game ~= FG.GAMES.BATTLE or not battle or not battle.steps or #battle.steps == 0 then return end
    local elapsed = self:GetStageAnimationElapsed(st)
    if self._finishedBattleSession == st.sessionId then return end
    if not self:IsTableStageVisible(self.stageBattle) then return end
    if self._stageSessionId ~= st.sessionId then return end
    if not self:BeginAnimation(FG.GAMES.BATTLE) then return end
    if self.battleAnimTicker and self.battleAnimTicker.Cancel then
        self.battleAnimTicker:Cancel()
        self.battleAnimTicker = nil
    end
    self._battleRunId = (self._battleRunId or 0) + 1
    local runId = self._battleRunId
    self:ResetBattleFX()

    local m = G:GetBattleMatchup(battle.matchupId)
    local steps = battle.steps
    local tableId, sid = st.tableId, st.sessionId
    if self._loadedBattleSession ~= sid and self:LoadBattleModels(battle.matchupId) then
        self._loadedBattleSession = sid
    end

    local opening, exchange, fxStep = 0.55, 1.75, 0.03
    local function GetAbility(step)
        local fighter = step.attacker == 2 and m.f2 or m.f1
        local abilities = fighter.abilities or {}
        return abilities[step.ab or 1] or abilities[1] or {
            name = "Strike", icon = fighter.icon, kind = "MELEE", anim = ANIM_ATTACK, color = T.C.gold, verb = "strikes",
        }
    end
    local function ImpactTick(ability)
        return ability.kind == "PROJECTILE" and 22 or (ability.kind == "BURST" and 16 or 14)
    end

    local sinceOpen = elapsed - opening
    local idx = math.floor(math.max(0, sinceOpen) / exchange)
    if idx >= #steps then
        self._finishedBattleSession = sid
        self:RenderBattleResult(battle, battle.matchupId)
        return
    end
    local offset = sinceOpen - idx * exchange
    if offset >= ImpactTick(GetAbility(steps[idx + 1])) * fxStep then
        idx = idx + 1
    end

    local prevHP = { 100, 100 }
    if idx > 0 then
        prevHP = { steps[idx].hp1, steps[idx].hp2 }
        self:RenderBattleFrame(battle.matchupId, prevHP[1], prevHP[2], nil, nil, "", "", "ROUND " .. idx .. "/" .. #steps, true)
    else
        self:RenderBattleFrame(battle.matchupId, 100, 100, T:Hex("gold") .. m.f1.name .. " vs " .. m.f2.name .. " — Champions square off!|r", nil, "", "", "READY", true)
    end

    local function RunNextExchange()
        idx = idx + 1
        local step = steps[idx]

        self:ResetBattleFX()

        local atkSide = (step.attacker == 2) and 2 or 1
        local defSide = 3 - atkSide
        local dir = (atkSide == 1) and 1 or -1
        local atk = (atkSide == 1) and m.f1 or m.f2
        local def = (atkSide == 1) and m.f2 or m.f1
        local atkBox = (atkSide == 1) and self.battleBox1 or self.battleBox2
        local defBox = (atkSide == 1) and self.battleBox2 or self.battleBox1
        local ab = GetAbility(step)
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
        if ab.castSound then
            FG:PlaySoundFileId(ab.castSound, (ab.kind == "MELEE") and nil or "BATTLE_CAST")
        elseif ab.kind == "PROJECTILE" or ab.kind == "BURST" then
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
        local impactTick = ImpactTick(ab)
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
                FG:PlaySoundFileId({ 567838, 567837 }, "BATTLE_PARRY")
            elseif isCrit then
                FG:PlaySoundFileId(ab.critSound or ab.impactSound, "BATTLE_CRIT")
                self:TriggerModelAnim(defBox, ANIM_CRIT)
            else
                FG:PlaySoundFileId(ab.impactSound, "BATTLE_HIT")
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
                self._finishedBattleSession = sid
                if self.battleAnimTicker and self.battleAnimTicker.Cancel then self.battleAnimTicker:Cancel() end
                self.battleAnimTicker = nil
            end
        end

        local fxTicker
        fxTicker = FG:NewTicker(fxStep, function()
            if self._battleRunId ~= runId or not StageRoundPlaying(tableId, sid, FG.GAMES.BATTLE) then
                if fxTicker and fxTicker.Cancel then fxTicker:Cancel() end
                if self._battleFxTicker == fxTicker then self._battleFxTicker = nil end
                return
            end
            if FG.Games:IsCombatPaused() then return end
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
                if fxTicker and fxTicker.Cancel then fxTicker:Cancel() end
                if self._battleFxTicker == fxTicker then self._battleFxTicker = nil end
            end
        end)
        self._battleFxTicker = fxTicker
    end

    local function TickExchanges()
        if self._battleRunId ~= runId then return end
        if not StageRoundPlaying(tableId, sid, FG.GAMES.BATTLE) then
            if self.battleAnimTicker then self.battleAnimTicker:Cancel() end
            self.battleAnimTicker = nil
            return
        end
        if G:IsCombatPaused() or self:GetStageAnimationElapsed(st) < opening + idx * exchange then return end
        if idx < #steps then
            RunNextExchange()
        elseif not self._battleFxTicker then
            -- A reopened stage can already be past the last hit.
            if self.battleAnimTicker then self.battleAnimTicker:Cancel() end
            self.battleAnimTicker = nil
            self._finishedBattleSession = sid
            self:RenderBattleResult(battle, battle.matchupId)
        end
    end
    self.battleAnimTicker = FG:NewTicker(0.05, TickExchanges)
    TickExchanges()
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
        local suffix = FG.simAsPlayer and " · PLR" or ""
        self.modePill:SetText(string.format("SIM · %d-MAN%s", FG.simSize or 4, suffix))
    elseif not inGroup then
        self.modePill:SetTone("neutral")
        self.modePill:SetText("SOLO")
    else
        local synced, total = FG.Comm:GetSyncedCount()
        local gtype = FG:GetGroupType()
        self.modePill:SetTone((synced == total) and "emerald" or "azure")
        self.modePill:SetText(string.format("%s · %d/%d", gtype, synced, total))
    end

    local showSimPlr = (FG.simMode and FG.simAsPlayer and hasSession) and true or false
    if self.simPlayerBar then
        self.simPlayerBar:SetShown(showSimPlr)
        if showSimPlr then
            local st = G.state
            local canDeal = (st.phase == FG.PHASE.LOBBY and G:CanStartRound()) or (st.phase == FG.PHASE.PAYOUT)
            self.simPlayerBar.dealBtn:SetEnabledState(canDeal and true or false)
            self.simPlayerBar.dealBtn:SetLabel(st.phase == FG.PHASE.PAYOUT and "Bot: Next" or "Bot: Force")
            self.simPlayerBar.lobbyBtn:SetEnabledState(st.phase == FG.PHASE.PAYOUT)
            self.simPlayerBar.stakeBtn:SetEnabledState(st.phase == FG.PHASE.LOBBY or st.phase == FG.PHASE.PAYOUT)
        end
    end

    if self.soloSimSizeSeg and not inGroup then
        self.soloSimSizeSeg:SetSelected(FG.simSize or 4)
    end

    -- Header Sim Pill & Stealth/Combat Indicator Dot
    self.simBtn:SetVariant(FG.simMode and "violet" or "pill")
    self.simBtn:SetLabel(FG.simMode and "SIM ON" or "SIM")
    if self.gearBtn and self.gearBtn.stealthDot then
        local stealthOn = FG:IsStealthMode()
        local combatOn = FG:IsHideOnCombat()
        if stealthOn or combatOn then
            self.gearBtn.stealthDot:SetTone(stealthOn and "violet" or "amber")
            self.gearBtn.stealthDot:Show()
        else
            self.gearBtn.stealthDot:Hide()
        end
    end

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
    local showDrawer = showTable and self:IsRosterDrawerOpen()
    local wantsMeter = showTable and G.state.game == FG.GAMES.TUG and G.state.phase ~= FG.PHASE.LOBBY and not self._tugMeterDismissed
    self._meterFits = T:FitTableDocks(self.frame, showDrawer, wantsMeter, showSimPlr)

    -- Strictly SetShown (NEVER hide & re-show already visible panels so 3D models stay alive!)
    self.soloPanel:SetShown(not inGroup)
    self.setupPanel:SetShown(inGroup and not hasSession)
    self.idleRosterCard:SetShown(inGroup and not hasSession)
    self.contextStrip:SetShown(hasSession)
    self.stageCard:SetShown(showTable)
    self.actionBar:SetShown(showTable)
    self.rosterCard:SetShown(showDrawer)
    if not showTable then
        self:SetTugKeyboardActive(false)
        self:StopAllStageAnimations(true)
        if self.tugMeter then self.tugMeter:Hide() end
        if self.pokerRaisePopover then self.pokerRaisePopover:Hide() end
        if self.railPickPopover then self.railPickPopover:Hide() end
        if self.buyInPopover then self.buyInPopover:Hide() end
    elseif self.pokerRaisePopover and self.pokerRaisePopover:IsShown() then
        local ctx = self.pokerRaisePopover._ctx
        if not ctx or not self:IsPokerActionCurrent(ctx.sessionId, ctx.turnSeq) then self.pokerRaisePopover:Hide() end
    end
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
        if showDrawer then
            self:RefreshSessionRoster(st)
        end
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
    local isTug = (not isLobby and st.game == FG.GAMES.TUG)
    local stageKey = table.concat({ st.tableId, st.sessionId, st.game, isLobby and "lobby" or "round" }, ":")
    if self._stageKey and self._stageKey ~= stageKey then
        self:StopAllStageAnimations(true)
    end
    self._stageKey = stageKey
    self._stageSessionId = st.sessionId

    -- Surface themes on stageCard
    local useFelt = isBJ or isHoldem
    self.stageCard._felt:SetShown(useFelt)
    self.stageCard._feltRail:SetShown(useFelt)
    self.stageCard._washL:SetShown(isBattle or isTug)
    self.stageCard._washR:SetShown(isBattle or isTug)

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
    local isMyTurn = (st.phase == FG.PHASE.PLAYING and not st.paused and G:IsMyTurn())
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
    if self.stageTug then self.stageTug:SetShown(isTug) end
    if not isTug or st.phase ~= FG.PHASE.PLAYING then
        self:SetTugKeyboardActive(false)
    end
    if self.tugMeter then
        if self._meterFits and isTug and (st.phase == FG.PHASE.PLAYING or st.phase == FG.PHASE.PAYOUT) and not self._tugMeterDismissed then
            self.tugMeter:Show()
            self:RefreshTugMeter(st)
        else
            self.tugMeter:Hide()
            if not isTug then self._tugMeterDismissed = false end
        end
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
    elseif isTug then
        self:RefreshStageTug(st)
    end
    self:RefreshBetBoard(st)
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
    local isTug = (st.game == FG.GAMES.TUG)
    self.lobbyStd:SetShown(not isBat and not isRace and not isTug)
    self.lobbyBattle:SetShown(isBat)
    self.lobbyRace:SetShown(isRace)
    if self.lobbyTug then self.lobbyTug:SetShown(isTug) end
    if not isBat then
        self._lobbyBattleLoaded = false
    end
    if not isRace then
        self._lobbyRaceLoaded = false
    end
    if not isTug then
        self._lobbyTugKey = nil
    end

    if isTug then
        self:RefreshLobbyTug(st)
        return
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
                    local canTakeSeat = (#seats < maxS) or G:CanTakeSimSeat()
                    self.raceRoleToggleBtn:SetVariant(canTakeSeat and "primary" or "secondary")
                    self.raceRoleToggleBtn:SetLabel(canTakeSeat and "Take Seat" or "6/6 Full")
                    self.raceRoleToggleBtn:SetEnabledState(canTakeSeat)
                    self.raceRoleToggleBtn:SetTooltip("Enter Race Lane", canTakeSeat and "Claim a racing lane to ride and customize your own mount." or "All 6 racing lanes are full. Bet on your favorite mount from the trackside!")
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
            self.racePickCard.eyebrow:SetText(isMeRail and "SIDE BETTOR MODE" or "CHOOSE YOUR MOUNT")
        end

        if not isMeRail then
            local eb = self.raceNameInput and self.raceNameInput:GetEditBox()
            local focused = eb and eb.HasFocus and eb:HasFocus()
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

        if self.raceRailGuide then
            self.raceRailGuide:SetShown(isMeRail)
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
        table.insert(chips, { "8 SEATS · SHARED POT", "azure" })
    elseif st.game == FG.GAMES.POKER then
        local unitStr = string.upper(FG:FormatMoneyPlain(G:GetPokerUnitCopper()))
        table.insert(chips, { "ANTE " .. unitStr, "gold" })
        table.insert(chips, { "BET/RAISE " .. unitStr, "emerald" })
        table.insert(chips, { "5 SEATS + RAIL POT", "azure" })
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

    -- Old lobbyRailBar retired: the unified Live Seating & Backing Board below handles all seat picking & role toggling!
    if self.lobbyRailBar then
        self.lobbyRailBar:Hide()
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

    -- 4 Unified Interactive Blackjack Seat Plates (cards + result + Side Bets + Open Seat slots — NO duplicate bottom grid!)
    local players = G:GetSeatPlayers(false)
    local rails = G:GetRailPlayers(false)
    local curTurn = G:GetCurrentTurnPlayer()
    local me = G:GetMyPlayerEntry()
    local isMeRail = (me ~= nil and me.role == "RAIL")
    local showOpenSlots = false
    local shownSlots = math.max(1, math.min(4, #players))
    local totalW = shownSlots * 154 + math.max(0, shownSlots - 1) * 8
    local startX = math.floor((STAGE_W - totalW) / 2)

    for s = 1, 4 do
        local plate = self.bjSeats[s]
        local pl = players[s]
        if pl then
            plate:ClearAllPoints()
            plate:SetPoint("TOPLEFT", self.stageBlackjack, "TOPLEFT", startX + (s - 1) * 162, -118)
            local isTurn = (st.phase == FG.PHASE.PLAYING and curTurn ~= nil and curTurn.name == pl.name)
            local isMe = FG:IsMe(pl.name)
            local isMyPick = (isMeRail and me.backTarget == pl.name)
            local isMyNext = (isMeRail and me.nextBackTarget == pl.name)
            local backers = G:GetRailBackers(pl.name)

            plate._isOpenSeat = false
            plate._canClick = (isMeRail and st.phase == FG.PHASE.PLAYING)
            plate._targetName = pl.name
            plate._isMyBet = isMyPick
            plate.openTxt:Hide()
            plate.openSub:Hide()
            plate.sDiv:Show()
            plate.sideHdr:Show()
            plate.sideList:Show()
            plate.footChip:Show()

            local cr, cg, cb = FG:GetClassColorRGB(pl.name)
            plate.nameTxt:SetTextColor(cr, cg, cb, 1)
            plate.nameTxt:SetText(FG:ShortName(pl.name))

            if isMyPick then
                local won = PlayerWonPayout(st, me)
                plate.tagChip:SetTone(won and "solidGold" or "emerald")
                plate.tagChip:SetText(won and "YOU WON!" or "YOUR BET")
                plate.tagChip:Show()
            elseif isMyNext then
                plate.tagChip:SetTone("azure")
                plate.tagChip:SetText("NEXT")
                plate.tagChip:Show()
            elseif pl.doubled then
                plate.tagChip:SetTone("gold")
                plate.tagChip:SetText("2X")
                plate.tagChip:Show()
            elseif isMe then
                plate.tagChip:SetTone("solidGold")
                plate.tagChip:SetText("YOU")
                plate.tagChip:Show()
            else
                plate.tagChip:Hide()
            end
            plate.nameTxt:SetWidth(plate.tagChip:IsShown() and math.max(58, 138 - plate.tagChip:GetWidth()) or 138)

            local pCards = pl.cards or {}
            local cShown = math.min(#pCards, 5)
            for c = 1, 5 do
                self:RenderPlayingCard(plate.cards[c], (c <= cShown) and pCards[c] or nil)
            end
            self:LayoutCardFan(plate.cards, cShown, plate, -32, 34, 20, plate)

            -- Side Bets / Bet Behind List right inside the Blackjack seat plate!
            if #backers == 0 then
                plate.sideHdr:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
                plate.sideHdr:SetText("BET BEHIND (0)")
                plate.sideList:SetText(T:Hex("muted") .. (isMeRail and "Click this seat to Bet Behind!" or "No side bettors yet") .. "|r")
            else
                local hc = isMyPick and T.C.emeraldText or T.C.azureText
                plate.sideHdr:SetTextColor(hc[1], hc[2], hc[3], 1)
                plate.sideHdr:SetText("BET BEHIND (" .. #backers .. ")")
                local bNames = {}
                for b = 1, math.min(6, #backers) do
                    if FG:IsMe(backers[b].name) then
                        table.insert(bNames, T:Hex("gold") .. "YOU|r")
                    else
                        table.insert(bNames, FG:FirstName(backers[b].name))
                    end
                end
                if #backers > 6 then table.insert(bNames, "+" .. (#backers - 6)) end
                plate.sideList:SetText(table.concat(bNames, ", "))
            end

            -- Full hover tooltip with every side bettor's full name
            plate._ttTitle = "Seat #" .. s .. " — " .. FG:ShortName(pl.name)
            local ttLines = {}
            if #backers > 0 then
                local fullN = {}
                for b = 1, #backers do table.insert(fullN, FG:IsMe(backers[b].name) and "YOU" or FG:ShortName(backers[b].name)) end
                table.insert(ttLines, "Betting Behind (" .. #backers .. "): " .. table.concat(fullN, ", "))
            else
                table.insert(ttLines, "No players betting behind this seat.")
            end
            if isMeRail then
                table.insert(ttLines, (st.phase == FG.PHASE.PAYOUT)
                    and "Click to Bet Behind this seat next hand!"
                    or "Click to queue this seat as your Bet Behind for next hand!")
            end
            plate._ttBody = table.concat(ttLines, "\n")

            local tot, soft, isBJ = G:ScoreBlackjackHand(pCards)
            if st.phase == FG.PHASE.PAYOUT then
                local net = pl.net or 0
                if net > 0 then
                    plate.footChip:SetTone("emerald")
                    plate.footChip:SetText("+" .. FG:FormatMoneyPlain(net))
                    plate._idleBorder = isMyPick and T.C.emerald or { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.85 }
                    plate:SetAlpha(1)
                elseif net < 0 then
                    plate.footChip:SetTone("crimson")
                    plate.footChip:SetText(FG:FormatMoneyPlain(net))
                    plate._idleBorder = isMyPick and T.C.emerald or { T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.55 }
                    plate:SetAlpha(isMyPick and 1 or 0.86)
                else
                    plate.footChip:SetTone("neutral")
                    plate.footChip:SetText("PUSH")
                    plate._idleBorder = isMyPick and T.C.emerald or { 1, 1, 1, 0.22 }
                    plate:SetAlpha(1)
                end
                plate._border:SetColor(plate._idleBorder)
                plate._border:SetThickness((isMyPick or isMyNext or net > 0) and 2 or 1)
                plate._glow:SetShown(isMyPick, false)
                plate._hdrBg:SetVertexColor(isMyPick and T.C.emerald[1] or 0, isMyPick and T.C.emerald[2] or 0, isMyPick and T.C.emerald[3] or 0, isMyPick and 0.18 or 0.22)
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
                plate._idleBorder = isMyPick and T.C.emerald or (isMyNext and T.C.azure or (isTurn and T.C.gold or { 1, 1, 1, 0.10 }))
                plate._border:SetColor(plate._idleBorder)
                plate._border:SetThickness((isTurn or isMyPick or isMyNext) and 2 or 1)
                plate._glow:SetColor(isTurn and T.C.gold or T.C.emerald, 0.30)
                plate._glow:SetShown(isTurn or isMyPick, isTurn)
                if isTurn then
                    plate._hdrBg:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.22)
                elseif isMyPick then
                    plate._hdrBg:SetVertexColor(T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.18)
                else
                    plate._hdrBg:SetVertexColor(0, 0, 0, 0.22)
                end
            end
            plate:Show()
        elseif showOpenSlots and s <= shownSlots then
            -- Render "+ OPEN SEAT" right on the Blackjack felt!
            plate:ClearAllPoints()
            plate:SetPoint("TOPLEFT", self.stageBlackjack, "TOPLEFT", startX + (s - 1) * 162, -118)
            local canTake = (not me) or isMeRail
            plate._isOpenSeat = canTake
            plate._canClick = canTake
            plate._targetName = nil
            plate._isMyBet = false
            plate._idleBorder = canTake and { T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.55 } or { 1, 1, 1, 0.10 }
            plate._border:SetColor(plate._idleBorder)
            plate._border:SetThickness(1)
            plate._glow:Hide()
            plate._hdrBg:SetVertexColor(0, 0, 0, 0.16)
            plate:SetAlpha(0.85)
            plate.nameTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
            plate.nameTxt:SetWidth(138)
            plate.nameTxt:SetText("Seat #" .. s)
            plate.tagChip:Hide()
            for c = 1, 5 do plate.cards[c]:Hide() end
            plate.footChip:Hide()
            plate.sDiv:Hide()
            plate.sideHdr:Hide()
            plate.sideList:Hide()
            plate.openTxt:Show()
            plate.openSub:SetText(canTake and "Click to claim seat!" or "Open for next hand")
            plate.openSub:Show()
            plate._ttTitle = "Open Blackjack Seat #" .. s
            plate._ttBody = canTake and "Click to move into this open seat and play your own Blackjack hand!" or "Available seat for another raid member."
            plate:Show()
        else
            plate:Hide()
        end
    end

    -- Refresh Bottom Blackjack Bet-Behind Bar
    if self.bjBottomBar then
        local bb = self.bjBottomBar
        if isMeRail then
            local qNote = (me.nextBackTarget and me.nextBackTarget ~= "") and (" · Next: " .. FG:FirstName(me.nextBackTarget)) or ""
            bb.title:SetText(T:Hex("emerald") .. "YOUR BET:|r Betting Behind " .. T:Hex("gold") .. FG:ShortName(me.backTarget or "Seat 1") .. "|r" .. T:Hex("azure") .. qNote .. "|r")
            bb.sub:SetText((st.phase == FG.PHASE.PAYOUT)
                and "Hand complete — click Next Round (Lobby) below to change seats or place your next bet!"
                or "Mirrors your backed seat's Win / Blackjack / Push vs Dealer · Click any seat above to queue next hand.")
        elseif me then
            local myBackers = G:GetRailBackers(me.name)
            bb.title:SetText(T:Hex("gold") .. "YOUR SEAT|r · " .. (#myBackers > 0 and (T:Hex("azure") .. #myBackers .. " player(s) betting behind YOU|r") or (T:Hex("muted") .. #players .. "/4 seats · " .. #rails .. " betting behind|r")))
            bb.sub:SetText("Play your hand against the Dealer — anyone betting behind you shares your exact win/loss result!")
        else
            bb.title:SetText(T:Hex("text") .. "BLACKJACK TABLE|r · " .. #players .. "/4 seats · " .. #rails .. " betting behind")
            bb.sub:SetText(G:IsHost() and "You are the Dealer (House) — covering all active seats & Bet-Behind players." or "Return to Lobby to join an open seat or Bet Behind any player.")
        end
        bb.roleBtn:Hide()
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
            local showFace = FG:IsMe(op.name) or (st.phase == FG.PHASE.PAYOUT and not isFold and op.revealHand == true)
            self:RenderPlayingCard(seat.cards[1], showFace and (op.cards and op.cards[1]) or "??")
            self:RenderPlayingCard(seat.cards[2], showFace and (op.cards and op.cards[2]) or "??")

            local cr, cg, cb = FG:GetClassColorRGB(op.name)
            seat._targetName = op.name
            seat.nameTxt:SetTextColor(cr, cg, cb, 1)
            seat.nameTxt:SetText(FG:ShortName(op.name))
            seat.betTxt:SetText((op.streetBet or 0) > 0 and FG:FormatMoneyPlain(op.streetBet) or "")

            if isFold then
                seat.statusChip:SetTone("neutral"); seat.statusChip:SetText("FOLDED"); seat.statusChip:SetPulse(false)
            elseif isTurn then
                seat.statusChip:SetTone("azure"); seat.statusChip:SetText("THINKING"); seat.statusChip:SetPulse(true)
            elseif PlayerWonPayout(st, op) then
                seat.statusChip:SetTone("emerald"); seat.statusChip:SetText("WINNER"); seat.statusChip:SetPulse(false)
            else
                seat.statusChip:SetTone("neutral")
                seat.statusChip:SetText((op.resultText and op.resultText ~= "") and op.resultText or "IN")
                seat.statusChip:SetPulse(false)
            end

            seat:SetAlpha(isFold and 0.48 or 1.0)
            local winPayout = PlayerWonPayout(st, op)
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
        local canSee = isMe or (st.phase == FG.PHASE.PAYOUT and hero.status ~= "FOLD" and hero.revealHand == true)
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
        local heroWin = PlayerWonPayout(st, hero)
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

    -- Prominent "YOUR TURN TO ROLL!" Alert Banner + Ready-Check Chime & Chat Ping (once per turn!)
    local myRollTurn = (st.phase == FG.PHASE.PLAYING and not st.paused and G:IsMyTurn())
    if self.diceYourTurnBanner then
        self.diceYourTurnBanner:SetShown(myRollTurn)
        if myRollTurn then
            self.diceYourTurnBanner.text:SetText("YOUR TURN TO ROLL (1-" .. maxR .. ") — CLICK ROLL BELOW!")
            self.diceYourTurnBanner._glow:Show(true)
            self.diceRollBox._border:SetColor(T.C.emerald)
            self.diceRollBox._glow:SetColor(T.C.emerald, 0.40)
            self.diceRollBox._glow:Show(true)
            local alertKey = tostring(st.sessionId or 0) .. ":" .. tostring(maxR) .. ":" .. tostring(st.turnSeq or 0)
            if self._lastRollTurnAlertKey ~= alertKey then
                self._lastRollTurnAlertKey = alertKey
                FG:PlaySound("START")
                FG:Print(FG.COLORS.GREEN .. "YOUR TURN TO ROLL!|r Click " .. FG.COLORS.GOLD .. "Roll 1-" .. maxR .. "|r or type " .. FG.COLORS.BLUE .. "/roll " .. maxR .. "|r!")
            end
        else
            self.diceYourTurnBanner._glow:Hide()
            if st.paused or not self.diceAnimTicker then
                local lr = self._lastDiceRoll
                local isOne = (isDR and lr and lr.sessionId == st.sessionId and lr.roll == 1)
                self.diceRollBox._border:SetColor(isOne and T.C.crimson or T.C.line2)
                if st.paused or not isOne then self.diceRollBox._glow:Hide() end
            end
        end
    end

    if not self.diceAnimTicker then
        -- Show the active turn roller's 3D character model stepping up to the table (or latest roller!)
        local curRoller = nil
        if st.phase == FG.PHASE.PLAYING and not st.paused then
            local ct = G:GetCurrentTurnPlayer()
            if ct then
                curRoller = ct.name
            elseif myRollTurn then
                curRoller = FG:GetMyFullName()
            end
        end
        if not curRoller and self._lastDiceRoll and self._lastDiceRoll.sessionId == st.sessionId then
            curRoller = self._lastDiceRoll.player
        elseif not curRoller and st.players and st.players[1] then
            curRoller = st.players[1].name
        end
        if curRoller and self.diceRollerModel then
            if self._diceRollerShown ~= curRoller then
                self._diceRollerShown = curRoller
                self:ApplyTugPlayerModel(self.diceRollerModel, curRoller, 0.72, ANIM_READY)
            end
            if self.diceRollerNameTxt then
                local cr, cg, cb = FG:GetClassColorRGB(curRoller)
                self.diceRollerNameTxt:SetTextColor(cr, cg, cb, 1)
                if st.phase == FG.PHASE.PLAYING and not st.paused
                    and ((isDR and G:GetCurrentTurnPlayer() and G:GetCurrentTurnPlayer().name == curRoller) or (not isDR and FG:IsMe(curRoller) and myRollTurn)) then
                    self.diceRollerNameTxt:SetText(FG:IsMe(curRoller) and "YOU — Your Turn!" or (FG:FirstName(curRoller) .. " (Up Next)"))
                else
                    self.diceRollerNameTxt:SetText(FG:IsMe(curRoller) and "YOU" or FG:ShortName(curRoller))
                end
            end
        end

        if self._lastDiceRoll and self._lastDiceRoll.sessionId == st.sessionId then
            local lr = self._lastDiceRoll
            local isOne = (isDR and lr.roll == 1)
            local col = isOne and T.C.crimsonText or T.C.goldText
            self.diceRollNumTxt:SetTextColor(col[1], col[2], col[3], 1)
            self.diceRollNumTxt:SetText(tostring(lr.roll))
            self.diceRollWhoTxt:SetText(FG:ShortName(lr.player) .. (lr.forced and " (host roll)" or "") .. " · 1-" .. (lr.max or maxR))
        else
            self.diceRollNumTxt:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
            self.diceRollNumTxt:SetText("1 - " .. maxR)
            self.diceRollWhoTxt:SetText("Waiting for first /roll")
            if not myRollTurn then
                self.diceRollBox._border:SetColor(T.C.line2)
                self.diceRollBox._glow:Hide()
            end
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
        if st.phase == FG.PHASE.PLAYING and not st.paused and cur then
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
            table.insert(chips, { "RAIL IN POT " .. FG:FormatMoneyPlain(rPot), "azure" })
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
        ch:SetPoint("TOPLEFT", self.stageDice, "TOP", cx, -190)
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

function UI:RenderBattleResult(battle, matchupId)
    local last = battle.steps[#battle.steps]
    local m = FG.Games:GetBattleMatchup(matchupId)
    local winner = battle.winnerSide == 2 and m.f2 or m.f1
    self:RenderBattleFrame(matchupId, last.hp1, last.hp2, FG.Theme:Hex("emerald") .. winner.name
        .. " wins the duel!|r", battle.winnerSide, "", "", "FINAL", true)
end

function UI:RefreshStageBattle(st)
    if st.phase == FG.PHASE.PAYOUT and (self.battleAnimTicker or self._battleFxTicker) then
        self:StopAllStageAnimations(false)
    end
    if not self:IsTableStageVisible(self.stageBattle) then return end
    local b = st.battle
    if st.phase == FG.PHASE.PLAYING then self:PlayBattleAnimation(b) end
    if self.battleAnimTicker or self._battleFxTicker then return end
    local mid = (b and b.matchupId) or st.battleMatchup or 1
    if self._loadedBattleSession ~= st.sessionId then
        local ok = self:LoadBattleModels(mid)
        if ok then self._loadedBattleSession = st.sessionId end
    end
    if b and b.steps and #b.steps > 0 and (st.phase == FG.PHASE.PAYOUT or self._finishedBattleSession == st.sessionId) then
        self:RenderBattleResult(b, mid)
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
        if not self.stageRace or not self.stageRace:IsVisible() then
            self:StopRaceWinnerSparkles()
            return
        end
        if FG.Games:IsCombatPaused() then return end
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

    local me = G:GetMyPlayerEntry()
    local isMeRail = (me ~= nil and me.role == "RAIL")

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
            local isMyBet = (isMeRail and me.status ~= "NEXT" and me.backTarget == p.name)

            lane.band:ClearAllPoints()
            lane.band:SetPoint("TOPLEFT", self.raceTrack, "TOPLEFT", 1, topY)
            lane.band:SetPoint("TOPRIGHT", self.raceTrack, "TOPRIGHT", -1, topY)
            lane.band:SetHeight(laneH)
            if isWin then
                lane.band:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.14)
            elseif isMyBet then
                lane.band:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.14)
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
            local mdlH = math.min(96, laneH - 2)
            local mdlW = math.floor(mdlH * 1.32)
            lane.model:SetSize(mdlW, mdlH)
            lane.model:ClearAllPoints()
            lane.model:SetPoint("CENTER", self.raceTrack, "TOPLEFT", mx, midY)
            lane.model:Show()

            -- Compact Lane Nameplate inside dedicated left Starting-Stall Column (highlights YOUR BET with emerald border + gold *!)
            local rk = rankOf[i] or i
            local rkCol = (rk == 1) and T:Hex("gold") or T:Hex("muted")
            local betStar = isMyBet and (T:Hex("gold") .. "*|r") or ""
            lane.plate:ClearAllPoints()
            lane.plate:SetPoint("LEFT", self.raceOverlay, "TOPLEFT", 5, midY)
            lane.plate._border:SetColor(isWin and T.C.gold or (isMyBet and T.C.emerald or { laneCol.rgb[1], laneCol.rgb[2], laneCol.rgb[3], isMe and 0.95 or 0.55 }))
            lane.plate._border:SetThickness((isWin or isMe or isMyBet) and 2 or 1)
            lane.plate:SetAlpha((winnerIdx and not isWin) and 0.55 or 1.0)
            lane.plate.text:SetText(string.format("%s%s#%d|r %s%s|r", betStar, rkCol, rk, laneCol.hex, mName))
            lane.plate:Show()

            -- Surge speed-streak & floating pop right beside mount
            local evTxt = eventTexts and eventTexts[i] or nil
            if evTxt and evTxt ~= "" then
                lane.popTxt:ClearAllPoints()
                local tagX = mx < 462 and (mx + mdlW / 2 + 46) or (mx - mdlW / 2 - 46)
                lane.popTxt:SetSize(90, math.min(20, laneH - 2))
                lane.popTxt:SetWordWrap(false)
                lane.popTxt:SetPoint("CENTER", self.raceOverlay, "TOPLEFT", math.max(210, math.min(550, tagX)), midY)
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
                camScale = (mt.camScale or 1.04) + (#players >= 5 and 0.26 or 0.14),
                posZ = mt.posZ or -0.05,
                icon = mt.icon,
                idleAnim = animId or ANIM_STAND,
            }, math.pi / 2, lane.fallbackIcon)
            if not ok then allOk = false end
        else
            allOk = false
        end
    end
    return allOk
end

function UI:PlayRaceAnimation(race)
    local T = FG.Theme
    local G = FG.Games
    local st = G.state
    if st.phase ~= FG.PHASE.PLAYING or st.game ~= FG.GAMES.RACE or not race or not race.racers then return end
    local elapsed = self:GetStageAnimationElapsed(st)
    if self._finishedRaceSession == st.sessionId then return end
    if not self:IsTableStageVisible(self.stageRace) then return end
    if self._stageSessionId ~= st.sessionId then return end
    local players = G:GetSeatPlayers(false)
    local count = math.min(#self.raceLanes, #players)
    if count < 1 then return end
    if not self:BeginAnimation(FG.GAMES.RACE) then return end
    if self.raceAnimTicker and self.raceAnimTicker.Cancel then
        self.raceAnimTicker:Cancel()
        self.raceAnimTicker = nil
    end
    self:StopRaceWinnerSparkles()

    self._raceRunId = (self._raceRunId or 0) + 1
    local runId = self._raceRunId
    local tableId, sid = st.tableId, st.sessionId
    local totalTicks = math.max(1, race.totalTicks or 12)
    local subPerTick = 20 -- 20 x 0.03s = 0.60s per synced race tick!
    local totalFrames = totalTicks * subPerTick
    local frame = 0
    local lastAnnTick = 0
    local activeEvTexts = {}

    local surgeTags = { "TURBO!", "NITRO!", "SPRINT!" }
    local stumbleTags = { "TRIPPED!", "ATE GRASS!", "LAGGED!" }

    local function RenderFrame(announce)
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
            if announce and surgeWho then
                FG:PlaySound("RACE_SURGE")
                local sp = players[surgeWho]
                local smt = G:GetRaceMount(sp.mountId)
                local slc = G:GetRaceLaneColor(surgeWho)
                local smName = (sp.mountName and sp.mountName ~= "") and sp.mountName or smt.name
                if self.raceAnnouncerTxt then
                    self.raceAnnouncerTxt:SetText(string.format("%s%s|r (%s) hits a %sTURBO SURGE!|r", slc.hex, smName, FG:ShortName(sp.name), T:Hex("gold")))
                end
            elseif announce and stumbleWho then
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
            self._finishedRaceSession = sid
            if self.raceAnimTicker and self.raceAnimTicker.Cancel then self.raceAnimTicker:Cancel() end
            self.raceAnimTicker = nil
        end

        self:LayoutRaceTrack(players, prog, not isDone, winIdx, activeEvTexts)
    end

    local function OpenRace()
        if self._raceRunId ~= runId then return end
        self._racePendingStart = false
        if not StageRoundPlaying(tableId, sid, FG.GAMES.RACE) then return end
        for i = 1, count do
            local lane = self.raceLanes[i]
            if lane and lane.model and lane.model.SetAnimation then
                lane.model._fgIdleAnim = ANIM_RUN
                lane.model:SetAnimation(ANIM_RUN)
            end
        end
        if elapsed >= 0.70 then
            frame = math.min(totalFrames, math.floor((elapsed - 0.70) / 0.03) + 1)
            RenderFrame(false)
            if frame >= totalFrames then return end
        else
            FG:PlaySound("START")
            if self.raceAnnouncerTxt then
                self.raceAnnouncerTxt:SetText(T:Hex("emerald") .. "AND THEY'RE OFF!!|r")
            end
        end
        local ticker
        ticker = FG:NewTicker(0.03, function()
            if self._raceRunId ~= runId or not StageRoundPlaying(tableId, sid, FG.GAMES.RACE) then
                ticker:Cancel()
                if self.raceAnimTicker == ticker then self.raceAnimTicker = nil end
                return
            end
            if G:IsCombatPaused() then return end
            frame = frame + 1
            RenderFrame(true)
        end)
        self.raceAnimTicker = ticker
    end

    if elapsed < 0.70 then
        local zeroProg = {}
        for i = 1, count do zeroProg[i] = 0 end
        self:LayoutRaceTrack(players, zeroProg, false, nil, nil)
        if self.raceAnnouncerTxt then
            self.raceAnnouncerTxt:SetText(T:Hex("gold") .. "Mounts at the gate — READY... SET...|r")
        end
    end
    if self._loadedRaceSession ~= sid and self:LoadRaceModels(players, ANIM_STAND) then
        self._loadedRaceSession = sid
    end
    if elapsed >= 0.70 then
        OpenRace()
    else
        self._racePendingStart = true
        G:SchedulePausableAfter("race_open", 0.70 - elapsed, OpenRace)
    end
end

function UI:RefreshStageRace(st)
    if st.phase == FG.PHASE.PAYOUT and (self.raceAnimTicker or self._racePendingStart) then
        self:StopAllStageAnimations(false)
    end
    if not self.stageRace:IsVisible() or not self:IsTableStageVisible(self.stageRace) then return end
    if st.phase == FG.PHASE.PLAYING then self:PlayRaceAnimation(st.race) end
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

---------------------------------------------------------------------
-- 3D Raid Tug of War: Model Renderer, Live Rope Physics & A/D Controls
---------------------------------------------------------------------
function UI:IsTugKeyboardEligible()
    local G = FG.Games
    if not self:IsTableStageVisible(self.stageTug) or not G or G:IsCombatPaused()
        or (InCombatLockdown and InCombatLockdown()) then return false end
    local st = G.state
    return st.game == FG.GAMES.TUG and st.phase == FG.PHASE.PLAYING and st.tug
        and st.tug.phase == "PULLING" and G:GetMyPlayerEntry() ~= nil
end

function UI:SetTugKeyboardActive(active)
    local kf = self.tugKeyFrame
    if not kf then return end
    local locked = InCombatLockdown and InCombatLockdown()
    local want = active and not locked and true or false
    if not want then kf:Hide() end
    if locked then
        self._tugKeyboardResetPending = true
        return
    end
    if self._tugKbActive == want and not self._tugKeyboardResetPending then return end
    local keyboardOK = kf.EnableKeyboard and pcall(kf.EnableKeyboard, kf, want)
    if keyboardOK then self._tugKbActive = want end
    local propagationOK = not kf.SetPropagateKeyboardInput
    if kf.SetPropagateKeyboardInput then
        propagationOK = pcall(kf.SetPropagateKeyboardInput, kf, true)
    end
    self._tugKeyboardResetPending = not (keyboardOK and propagationOK)
    if want and not self._tugKeyboardResetPending then
        kf:Show()
    end
end

function UI:ApplyTugPlayerModel(mdl, fullName, facingRad, animId)
    if not mdl or not fullName then return false end
    local fb = mdl._fb
    local fallbackMeta = FG.Games and FG.Games:GetTugBotModel(fullName) or { displayId = 4527, camScale = 0.92, posZ = -0.05, icon = FG.ICONS.SWORDS }

    if mdl.SetKeepModelOnHide then pcall(mdl.SetKeepModelOnHide, mdl, true) end
    if mdl.ClearModel then mdl:ClearModel() end
    mdl._fgLoaded = false
    mdl._fgLoadSeq = (mdl._fgLoadSeq or 0) + 1
    local loadSeq = mdl._fgLoadSeq

    local function ApplyPose(m)
        if not m then return end
        if m.SetPortraitZoom then m:SetPortraitZoom(0) end
        if m.SetPosition then m:SetPosition(0, 0, fallbackMeta.posZ or -0.05) end
        if m.SetCamDistanceScale then m:SetCamDistanceScale((fallbackMeta.camScale or 0.94) + 0.16) end
        if m.RefreshCamera then m:RefreshCamera() end
        if m.SetFacing then m:SetFacing(facingRad) end
        if m.SetAnimation then m:SetAnimation(animId or ANIM_READY) end
    end

    mdl._fgIdleAnim = animId or ANIM_READY
    mdl._fgApplyPose = ApplyPose
    if mdl.SetScript then
        pcall(mdl.SetScript, mdl, "OnModelLoaded", function(selfM)
            selfM._fgLoaded = true
            if selfM._fgApplyPose then selfM._fgApplyPose(selfM) end
            if fb then fb:Hide() end
        end)
        pcall(mdl.SetScript, mdl, "OnAnimFinished", function(selfM)
            if selfM.SetAnimation then
                selfM:SetAnimation(selfM._fgIdleAnim or ANIM_READY)
            end
        end)
    end

    -- Use native 3D SetUnit for YOU ("player") and any visible party/raid member; verified Classic hero model for Sim Bots / far players!
    local usedUnit = false
    if FG:IsMe(fullName) and mdl.SetUnit then
        local ok = pcall(mdl.SetUnit, mdl, "player")
        usedUnit = ok and true or false
    elseif not FG.simMode and mdl.SetUnit then
        local unit = FG:FindGroupUnitByName(fullName)
        if unit and (not UnitIsVisible or UnitIsVisible(unit)) then
            local ok = pcall(mdl.SetUnit, mdl, unit)
            usedUnit = ok and true or false
        end
    end
    if not usedUnit and mdl.SetDisplayInfo then
        mdl:SetDisplayInfo(fallbackMeta.displayId)
    end
    ApplyPose(mdl)
    if fb then
        fb:SetTexture(fallbackMeta.icon)
        fb:Hide()
    end

    -- Units can fail to load (out of range, phased, restricted identity). Show the
    -- icon first, so a slow load is not replaced, then try the hero model once.
    -- OnModelLoaded hides the icon again.
    local function StillMissing()
        return mdl._fgLoadSeq == loadSeq and (not mdl.IsVisible or mdl:IsVisible()) and not IsModelLoaded(mdl)
    end
    FG:After(0.50, function()
        if not StillMissing() then return end
        if fb then fb:Show() end
        FG:After(2.50, function()
            if not StillMissing() then return end
            if mdl.SetDisplayInfo then mdl:SetDisplayInfo(fallbackMeta.displayId) end
            ApplyPose(mdl)
        end)
    end)
    return true
end

local function TugOverflow(list)
    return #list > 4 and ("  +" .. (#list - 4) .. " more") or ""
end

function UI:RefreshLobbyTug(st)
    local T = FG.Theme
    local G = FG.Games
    if not self.lobbyTug then return end

    local t1, t2 = G:GetTugTeams(true)
    local all1, all2 = G:GetTugTeams(false)
    local r1, r2 = #t1, #t2
    local even = (r1 >= 1 and r1 == r2)

    if self.lobbyTugTitle1 then
        self.lobbyTugTitle1:SetText(string.format("%sTEAM CRIMSON (%d)|r", T:Hex("crimson"), r1) .. TugOverflow(all1))
    end
    if self.lobbyTugTitle2 then
        self.lobbyTugTitle2:SetText(string.format("%s(%d) TEAM AZURE|r", T:Hex("azure"), r2) .. TugOverflow(all2))
    end
    if self.lobbyTugVsChip then
        self.lobbyTugVsChip:SetTone(even and "emerald" or "crimson")
        self.lobbyTugVsChip:SetText(even and (r1 .. "v" .. r2 .. " EVEN") or (r1 .. "v" .. r2 .. " UNEVEN"))
    end
    if self.lobbyTugBalBar then
        if even then
            self.lobbyTugBalBar._border:SetColor(T.C.emerald)
            self.lobbyTugBalBar.text:SetText(T:Hex("emerald") .. "TEAMS EVEN (" .. r1 .. " vs " .. r2 .. ")!|r " .. T:Hex("text2") .. "Lock Bet to start — alternate A & D when it hits GO!|r")
        else
            self.lobbyTugBalBar._border:SetColor(T.C.crimson)
            self.lobbyTugBalBar.text:SetText(T:Hex("crimson") .. "UNEVEN TEAMS (" .. r1 .. " vs " .. r2 .. ")!|r " .. T:Hex("amber") .. "Click a team below to switch, join, or Sit Out!|r")
        end
    end
    if self.tugRakeSeg then
        self.tugRakeSeg:SetShown(G:IsHost())
        self.tugRakeSeg:SetSelected(st.pvpRakePct or 0)
    end

    -- Build cache key so 3D player models only reload when team lineups actually change!
    local keyParts = {}
    for side = 1, 2 do
        local list = (side == 1) and all1 or all2
        for k = 1, 4 do
            table.insert(keyParts, (list[k] and list[k].name or "-") .. ":" .. side)
        end
    end
    local lineKey = table.concat(keyParts, "|")
    if self._lobbyTugKey ~= lineKey then
        self._lobbyTugKey = lineKey
        for side = 1, 2 do
            local list = (side == 1) and all1 or all2
            local facing = (side == 1) and 0.95 or -0.95
            for k = 1, 4 do
                local m = self.lobbyTugModels[side][k]
                local pl = list[k]
                if pl then
                    m:Show()
                    self:ApplyTugPlayerModel(m, pl.name, facing, ANIM_READY)
                else
                    m:Hide()
                    if m._fb then m._fb:Hide() end
                end
            end
        end
    end
end

function UI:UpdateTugKeyVisuals(nextKey, active)
    local T = FG.Theme
    if not self.tugKeyA or not self.tugKeyD then return end
    local function PaintKey(btn, isLit)
        if not active then
            btn:SetAlpha(0.45)
            btn._border:SetColor(T.C.line2)
            btn._fill:SetVertexColor(0.07, 0.08, 0.11, 0.90)
            btn._glow:Hide()
            btn.lbl:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        elseif isLit then
            btn:SetAlpha(1.0)
            btn._border:SetColor(T.C.emerald)
            btn._fill:SetVertexColor(0.06, 0.20, 0.14, 0.98)
            btn._glow:SetColor(T.C.emerald, 0.50)
            btn._glow:Show(true)
            btn.lbl:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
        else
            btn:SetAlpha(0.75)
            btn._border:SetColor(T.C.line2)
            btn._fill:SetVertexColor(0.08, 0.10, 0.14, 0.95)
            btn._glow:Hide()
            btn.lbl:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
        end
    end
    local litA = active and (nextKey == nil or nextKey == "A")
    local litD = active and (nextKey == nil or nextKey == "D")
    PaintKey(self.tugKeyA, litA)
    PaintKey(self.tugKeyD, litD)
end

function UI:LayoutTugModelsAndRope(t1, t2, ropePos, winSide, shakeX)
    if not self.tugArena or not self.tugRope or not self.tugFlag then return end
    local pos = math.max(-100, math.min(100, tonumber(ropePos) or 0))
    -- Slide center knot from -140px (Team Crimson pit win) to +140px (Team Azure pit win)!
    local shiftX = math.floor((pos / 100) * 140) + (shakeX or 0)

    self.tugRope:ClearAllPoints()
    self.tugRope:SetPoint("CENTER", self.tugArena, "CENTER", shiftX, -12)
    self.tugFlag:ClearAllPoints()
    self.tugFlag:SetPoint("CENTER", self.tugRope, "CENTER", 0, 0)

    for side = 1, 2 do
        local list = (side == 1) and t1 or t2
        for k = 1, 4 do
            local m = self.tugModels[side][k]
            local pl = list[k]
            if pl then
                local baseOff = (side == 1) and (-64 - (k - 1) * 52) or (64 + (k - 1) * 52)
                local mx = math.max(-276, math.min(276, baseOff + shiftX))
                m:ClearAllPoints()
                m:SetPoint("CENTER", self.tugArena, "CENTER", mx, -6)
                m:Show()
            else
                m:Hide()
                if m._fb then m._fb:Hide() end
            end
        end
    end
end

function UI:OnTugStarted(tug)
    if not self:BeginAnimation(FG.GAMES.TUG) then return end
    self._loadedTugSession = nil
    self._tugLocalShake = 0
    self._tugMeterDismissed = false
    self._tugMeterOffset = 0
    self:Refresh()
end

function UI:OnTugTick(tug)
    local G = FG.Games
    if not G or not G.state or G.state.game ~= FG.GAMES.TUG then return end
    if self:IsTableStageVisible(self.stageTug) then
        self:RefreshStageTug(G.state)
        self:RefreshTugMeter(G.state)
        self:RefreshActionBar(G.state)
        if self:IsRosterDrawerOpen() then
            self:RefreshSessionRoster(G.state)
        end
    end
end

function UI:OnTugLocalPull(key, mySide, nextKey, totalPulls)
    local G = FG.Games
    if not self:IsTableStageVisible(self.stageTug) then return end
    self:UpdateTugKeyVisuals(nextKey, true)
    local rate = G and G:GetMyTugPullRate() or 0
    if self.tugDeckSub then
        self.tugDeckSub:SetText(string.format("%sYOUR PULLS: %d|r %s(%.1f/sec)|r · Keep alternating A & D!",
            FG.Theme:Hex("gold"), totalPulls or 0, FG.Theme:Hex("emerald"), rate))
    end
    -- Crisp micro-yank animation on your team's front 3D character!
    local sideIdx = (mySide == 2) and 2 or 1
    local frontMdl = self.tugModels and self.tugModels[sideIdx] and self.tugModels[sideIdx][1]
    if frontMdl and frontMdl:IsShown() and frontMdl.SetAnimation then
        frontMdl:SetAnimation(16) -- Melee pull burst!
    end
    local tg = G and G.state and G.state.tug
    if tg then
        local t1, t2 = G:GetTugTeams(false)
        self:LayoutTugModelsAndRope(t1, t2, tg.ropePos or 0, 0, (sideIdx == 1) and -4 or 4)
    end
end

function UI:RefreshStageTug(st)
    local T = FG.Theme
    local G = FG.Games
    if not self:IsTableStageVisible(self.stageTug) then return end

    local tg = st.tug or { phase = "COUNTDOWN", countdown = 3, ropePos = 0, p1 = 0, p2 = 0, elapsed = 0, maxTime = 20, winnerSide = 0 }
    local t1, t2 = G:GetTugTeams(false)
    local me = G:GetMyPlayerEntry()
    local isPulling = (st.phase == FG.PHASE.PLAYING and tg.phase == "PULLING")
    local isCountdown = (st.phase == FG.PHASE.PLAYING and tg.phase == "COUNTDOWN")
    local isDone = (st.phase == FG.PHASE.PAYOUT or tg.phase == "DONE")

    -- Load 3D player models once per round session!
    if self._loadedTugSession ~= st.sessionId then
        self._loadedTugSession = st.sessionId
        for side = 1, 2 do
            local list = (side == 1) and t1 or t2
            local facing = (side == 1) and 0.95 or -0.95
            for k = 1, 4 do
                local m = self.tugModels[side][k]
                local pl = list[k]
                if pl then
                    m:Show()
                    self:ApplyTugPlayerModel(m, pl.name, facing, ANIM_READY)
                else
                    m:Hide()
                    if m._fb then m._fb:Hide() end
                end
            end
        end
    end

    -- Trigger victory CHEER & losing WOUND poses on round finish!
    if isDone and (tg.winnerSide == 1 or tg.winnerSide == 2) and self._tugDonePoseSession ~= st.sessionId then
        self._tugDonePoseSession = st.sessionId
        for side = 1, 2 do
            local won = (side == tg.winnerSide)
            for k = 1, 4 do
                local m = self.tugModels[side][k]
                if m and m:IsShown() and m.SetAnimation then
                    m._fgIdleAnim = won and 68 or 1
                    m:SetAnimation(won and 68 or 1)
                end
            end
        end
    end

    self:LayoutTugModelsAndRope(t1, t2, tg.ropePos or 0, tg.winnerSide or 0, 0)

    if self.tugScore1 then
        self.tugScore1:SetText(string.format("%sTEAM CRIMSON · %d|r", T:Hex("crimson"), tg.p1 or 0) .. TugOverflow(t1))
    end
    if self.tugScore2 then
        self.tugScore2:SetText(string.format("%s%d · TEAM AZURE|r", T:Hex("azure"), tg.p2 or 0) .. TugOverflow(t2))
    end
    if self.tugTimerChip then
        if isCountdown then
            self.tugTimerChip:SetTone("gold")
            self.tugTimerChip:SetText("READY...")
        elseif isPulling then
            local rem = math.max(0, (tg.maxTime or 20) - (tg.elapsed or 0))
            self.tugTimerChip:SetTone(rem <= 5 and "crimson" or "emerald")
            self.tugTimerChip:SetText(string.format("%.1fs", rem))
        else
            self.tugTimerChip:SetTone("gold")
            self.tugTimerChip:SetText(tg.winnerSide == 1 and "CRIMSON WINS!" or (tg.winnerSide == 2 and "AZURE WINS!" or "TIE!"))
        end
    end

    if self.tugCountdownBox then
        self.tugCountdownBox:SetShown(isCountdown)
        if isCountdown then
            local cd = math.max(1, tg.countdown or 3)
            self.tugCountdownBox.text:SetText("GET READY...  " .. cd)
            self.tugCountdownBox.text:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
            self.tugCountdownBox._glow:Show(true)
        else
            self.tugCountdownBox._glow:Hide()
        end
    end

    -- Enable keyboard A/D capture ONLY while YOU are actively pulling (never while combat-paused!)
    self:SetTugKeyboardActive(self:IsTugKeyboardEligible())

    if self.tugKeyA and self.tugKeyD then
        self.tugKeyA:SetShown(not isDone)
        self.tugKeyD:SetShown(not isDone)
        self:UpdateTugKeyVisuals(G._tugNextKey, isPulling and me ~= nil)
    end

    if self.tugDeckTitle and self.tugDeckSub then
        if isCountdown then
            self.tugDeckTitle:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
            self.tugDeckTitle:SetText("HANDS ON  A  AND  D  —  GET READY!")
            self.tugDeckSub:SetText("Wait for GO, then alternate A & D as fast as you can!")
        elseif isPulling then
            self.tugDeckTitle:SetTextColor(T.C.emeraldText[1], T.C.emeraldText[2], T.C.emeraldText[3], 1)
            self.tugDeckTitle:SetText(me and "PULL!!  ALTERNATE  A  AND  D  FAST!!" or "WATCHING TUG OF WAR LIVE!")
            local rate = G:GetMyTugPullRate()
            if me then
                self.tugDeckSub:SetText(string.format("%sYOUR PULLS: %d|r %s(%.1f/sec)|r · Press A & D or click the keys!",
                    T:Hex("gold"), G._tugMyPulls or 0, T:Hex("emerald"), rate))
            else
                self.tugDeckSub:SetText("Team Crimson vs Team Azure — first to drag across the pit line wins!")
            end
        else
            local wCol = (tg.winnerSide == 1) and T.C.crimsonText or ((tg.winnerSide == 2) and T.C.azureText or T.C.goldText)
            self.tugDeckTitle:SetTextColor(wCol[1], wCol[2], wCol[3], 1)
            local wLbl = (tg.winnerSide == 1) and "TEAM CRIMSON WINS THE TUG OF WAR!" or ((tg.winnerSide == 2) and "TEAM AZURE WINS THE TUG OF WAR!" or "DEAD-HEAT STALEMATE — ALL BETS PUSHED!")
            self.tugDeckTitle:SetText(wLbl)
            local mvpStr = (tg.mvpName and tg.mvpName ~= "" and (tg.mvpPulls or 0) > 0)
                and string.format("MVP Puller: %s (%d pulls) · Crimson %d vs Azure %d", FG:ShortName(tg.mvpName), tg.mvpPulls, tg.p1 or 0, tg.p2 or 0)
                or string.format("Final Pulls: Crimson %d vs Azure %d", tg.p1 or 0, tg.p2 or 0)
            self.tugDeckSub:SetText(mvpStr)
        end
    end
end

---------------------------------------------------------------------
-- Details!-Style Floating Tug of War Damage Meter (GambleMateTugMeter)
-- Auto-pops on the LEFT of the main frame during PLAYING & PAYOUT!
---------------------------------------------------------------------
local TUG_METER_ROWS = 12

function UI:BuildTugMeter(parent)
    local T = FG.Theme
    self._tugMeterMode = "PPS" -- "PPS" (Pulls/sec) | "PPM" (Pulls/min)
    self._tugMeterOffset = 0
    self._tugMeterDismissed = false

    local m = CreateFrame("Frame", "GambleMateTugMeter", parent)
    m:SetSize(268, 356)
    m:SetPoint("TOPRIGHT", parent, "TOPLEFT", -8, 0)
    m:SetFrameStrata("HIGH")
    m:SetFrameLevel(34)
    m:SetMovable(true)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    m:SetClampedToScreen(true)
    T:Shadow(m, 6)
    local bg = T:Fill(m, T.C.bg0, "BACKGROUND", -6, 1)
    T:Gradient(bg, "VERTICAL", T.C.bg0, T.C.bg1)
    T:Border(m, T.C.line2, 1, 1)
    T:Shine(m)

    m:SetScript("OnMouseWheel", function(_, delta)
        self._tugMeterOffset = math.max(0, (self._tugMeterOffset or 0) - delta * 2)
        if FG.Games and FG.Games.state then self:RefreshTugMeter(FG.Games.state) end
    end)

    -- Draggable Details!-Style Header Bar (h = 28)
    local hdr = CreateFrame("Frame", nil, m)
    hdr:SetHeight(28)
    hdr:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -1)
    hdr:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -1)
    hdr:EnableMouse(true)
    hdr:RegisterForDrag("LeftButton")
    hdr:SetScript("OnDragStart", function() m:StartMoving() end)
    hdr:SetScript("OnDragStop", function() m:StopMovingOrSizing() end)
    T:Fill(hdr, T.C.bg2, "BACKGROUND", -5, 0)
    local hLine = T:Line(hdr, true, nil, T.C.line1)
    hLine:SetPoint("BOTTOMLEFT", hdr, "BOTTOMLEFT", 0, 0)
    hLine:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", 0, 0)

    local ic = hdr:CreateTexture(nil, "ARTWORK")
    ic:SetSize(16, 16)
    ic:SetPoint("LEFT", hdr, "LEFT", 8, 0)
    ic:SetTexture("Interface\\Icons\\INV_Misc_Net_01")
    ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local ttl = hdr:CreateFontString(nil, "OVERLAY")
    ttl:SetFontObject(T.F.h2)
    ttl:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    ttl:SetPoint("LEFT", ic, "RIGHT", 6, 0)
    ttl:SetText("TUG METER")

    local closeBtn = T:CloseButton(hdr, function()
        self._tugMeterDismissed = true
        m:Hide()
    end)
    closeBtn:SetPoint("RIGHT", hdr, "RIGHT", -4, 0)

    local modeBtn = T:Button(hdr, "secondary", "S", "PPS", { width = 44, height = 18 })
    modeBtn:SetPoint("RIGHT", closeBtn, "LEFT", -4, 0)
    modeBtn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        self._tugMeterMode = (self._tugMeterMode == "PPS") and "PPM" or "PPS"
        if FG.Games and FG.Games.state then self:RefreshTugMeter(FG.Games.state) end
    end)
    modeBtn:SetTooltip("Toggle Meter Rate", "Click to switch between Pulls Per Second (PPS) and Pulls Per Minute (PPM).")
    m.modeBtn = modeBtn

    -- Team Total Sub-Header (h = 22)
    local sub = CreateFrame("Frame", nil, m)
    sub:SetHeight(22)
    sub:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, 0)
    sub:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", 0, 0)
    T:Fill(sub, { 0.03, 0.04, 0.06, 0.92 }, "BACKGROUND", -5, 0)
    local sLine = T:Line(sub, true, nil, T.C.line1)
    sLine:SetPoint("BOTTOMLEFT", sub, "BOTTOMLEFT", 0, 0)
    sLine:SetPoint("BOTTOMRIGHT", sub, "BOTTOMRIGHT", 0, 0)

    local t1Txt = sub:CreateFontString(nil, "OVERLAY")
    t1Txt:SetFontObject(T.F.small)
    t1Txt:SetPoint("LEFT", sub, "LEFT", 8, 0)
    t1Txt:SetJustifyH("LEFT")
    m.team1Txt = t1Txt

    local t2Txt = sub:CreateFontString(nil, "OVERLAY")
    t2Txt:SetFontObject(T.F.small)
    t2Txt:SetPoint("RIGHT", sub, "RIGHT", -8, 0)
    t2Txt:SetJustifyH("RIGHT")
    m.team2Txt = t2Txt

    -- 12 Live Ranked Horizontal Parse Bars (252 x 21 each, gap 2 = 274px)
    m.bars = {}
    for i = 1, TUG_METER_ROWS do
        local row = CreateFrame("Frame", nil, m)
        row:SetSize(252, 21)
        row:SetPoint("TOPLEFT", m, "TOPLEFT", 8, -56 - (i - 1) * 23)
        row:EnableMouse(true)

        -- Dark Track Background
        T:Fill(row, { 0.04, 0.05, 0.08, 0.88 }, "BACKGROUND", -5, 0)

        -- Class-Colored Details! Status Bar Fill
        local fill = row:CreateTexture(nil, "BACKGROUND", nil, -3)
        fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        fill:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -1)
        fill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 3, 1)
        fill:SetWidth(20)
        row.fill = fill

        -- Subtle top specular highlight on the bar
        local sheen = row:CreateTexture(nil, "BACKGROUND", nil, -2)
        sheen:SetTexture("Interface\\Buttons\\WHITE8X8")
        sheen:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0)
        sheen:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0)
        sheen:SetHeight(8)
        sheen:SetVertexColor(1, 1, 1, 0.14)

        -- Left 3px Team Color Pip (Crimson vs Azure)
        local pip = row:CreateTexture(nil, "ARTWORK", nil, 0)
        pip:SetTexture("Interface\\Buttons\\WHITE8X8")
        pip:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        pip:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        pip:SetWidth(3)
        row.pip = pip

        local leftTxt = row:CreateFontString(nil, "OVERLAY")
        leftTxt:SetFontObject(T.F.small)
        leftTxt:SetShadowColor(0, 0, 0, 1)
        leftTxt:SetShadowOffset(1, -1)
        leftTxt:SetPoint("LEFT", row, "LEFT", 8, 0)
        leftTxt:SetWidth(124)
        leftTxt:SetJustifyH("LEFT")
        leftTxt:SetWordWrap(false)
        row.leftTxt = leftTxt

        local rightTxt = row:CreateFontString(nil, "OVERLAY")
        rightTxt:SetFontObject(T.F.small)
        rightTxt:SetShadowColor(0, 0, 0, 1)
        rightTxt:SetShadowOffset(1, -1)
        rightTxt:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        rightTxt:SetWidth(116)
        rightTxt:SetJustifyH("RIGHT")
        rightTxt:SetWordWrap(false)
        row.rightTxt = rightTxt

        row:SetScript("OnEnter", function(selfR)
            if selfR._ttTitle then
                GameTooltip:SetOwner(selfR, "ANCHOR_LEFT")
                GameTooltip:ClearLines()
                GameTooltip:AddLine(selfR._ttTitle, 1, 0.92, 0.72)
                if selfR._ttBody then GameTooltip:AddLine(selfR._ttBody, 0.85, 0.90, 0.95, true) end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        m.bars[i] = row
    end

    -- Footer Status Strip (h = 22)
    local foot = CreateFrame("Frame", nil, m)
    foot:SetHeight(22)
    foot:SetPoint("BOTTOMLEFT", m, "BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -1, 1)
    T:Fill(foot, { 0.03, 0.04, 0.06, 0.92 }, "BACKGROUND", -5, 0)
    local fLine = T:Line(foot, true, nil, T.C.line1)
    fLine:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, 0)
    fLine:SetPoint("TOPRIGHT", foot, "TOPRIGHT", 0, 0)

    local fLeft = foot:CreateFontString(nil, "OVERLAY")
    fLeft:SetFontObject(T.F.small)
    fLeft:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    fLeft:SetPoint("LEFT", foot, "LEFT", 8, 0)
    m.footLeft = fLeft

    local fRight = foot:CreateFontString(nil, "OVERLAY")
    fRight:SetFontObject(T.F.small)
    fRight:SetTextColor(T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], 1)
    fRight:SetPoint("RIGHT", foot, "RIGHT", -8, 0)
    m.footRight = fRight

    m:Hide()
    self.tugMeter = m
end

function UI:RefreshTugMeter(st)
    local T = FG.Theme
    local m = self.tugMeter
    if not m or not m:IsShown() or not st or st.game ~= FG.GAMES.TUG then return end

    local tg = st.tug or {}
    local isPpm = (self._tugMeterMode == "PPM")
    m.modeBtn:SetLabel(isPpm and "PPM" or "PPS")

    local entries = {}
    local totalPulls = 0
    local sumP1, sumP2 = 0, 0
    local sumR1, sumR2 = 0, 0

    for i = 1, #(st.players or {}) do
        local p = st.players[i]
        local pulls = p.tugPulls or p.roll or 0
        local pps = p.tugPps or p.mult or 0
        local side = (p.side == 2) and 2 or 1
        totalPulls = totalPulls + pulls
        if side == 2 then
            sumP2 = sumP2 + pulls; sumR2 = sumR2 + pps
        else
            sumP1 = sumP1 + pulls; sumR1 = sumR1 + pps
        end
        table.insert(entries, {
            name = p.name,
            pulls = pulls,
            pps = pps,
            ppm = pps * 60,
            side = side,
            isMe = FG:IsMe(p.name),
        })
    end

    table.sort(entries, function(a, b)
        if a.pps ~= b.pps then return a.pps > b.pps end
        if a.pulls ~= b.pulls then return a.pulls > b.pulls end
        if a.isMe ~= b.isMe then return a.isMe end
        return a.name < b.name
    end)

    local t1Rate = isPpm and string.format("%d/m", math.floor(sumR1 * 60 + 0.5)) or string.format("%.1f/s", sumR1)
    local t2Rate = isPpm and string.format("%d/m", math.floor(sumR2 * 60 + 0.5)) or string.format("%.1f/s", sumR2)
    m.team1Txt:SetText(string.format("%sCRIMSON|r %d (%s)", T:Hex("crimson"), sumP1, t1Rate))
    m.team2Txt:SetText(string.format("(%s) %d %sAZURE|r", t2Rate, sumP2, T:Hex("azure")))

    local topPps = (entries[1] and entries[1].pps > 0) and entries[1].pps or 1
    local topPulls = (entries[1] and entries[1].pulls > 0) and entries[1].pulls or 1
    local maxOff = math.max(0, #entries - TUG_METER_ROWS)
    self._tugMeterOffset = math.max(0, math.min(maxOff, self._tugMeterOffset or 0))

    for i = 1, TUG_METER_ROWS do
        local row = m.bars[i]
        local rank = self._tugMeterOffset + i
        local e = entries[rank]
        if e then
            local cr, cg, cb = FG:GetClassColorRGB(e.name)
            local frac = (e.pps > 0) and (e.pps / topPps) or ((e.pulls > 0) and (e.pulls / topPulls) or 0.04)
            local barW = math.max(8, math.floor(248 * math.min(1, frac)))
            row.fill:SetWidth(barW)
            row.fill:SetVertexColor(cr * 0.78, cg * 0.78, cb * 0.78, e.isMe and 0.92 or 0.72)

            local tCol = (e.side == 2) and T.C.azure or T.C.crimson
            row.pip:SetVertexColor(tCol[1], tCol[2], tCol[3], 1)

            local dispName = e.isMe and (T:Hex("gold") .. "YOU|r") or FG:ShortName(e.name)
            row.leftTxt:SetText(string.format("%d. %s", rank, dispName))

            local pct = (totalPulls > 0) and math.floor((e.pulls / totalPulls) * 100 + 0.5) or 0
            local rateStr = isPpm and string.format("%d/m", math.floor(e.ppm + 0.5)) or string.format("%.1f/s", e.pps)
            row.rightTxt:SetText(string.format("%d (%s · %d%%)", e.pulls, rateStr, pct))

            row._ttTitle = string.format("#%d %s · %s", rank, FG:ShortName(e.name), e.side == 2 and "Team Azure" or "Team Crimson")
            row._ttBody = string.format("Total Pulls: %d (%d%% of raid)\nRate: %.1f pulls/sec (%d pulls/min)",
                e.pulls, pct, e.pps, math.floor(e.ppm + 0.5))
            row:Show()
        else
            row:Hide()
        end
    end

    local isDone = (st.phase == FG.PHASE.PAYOUT or tg.phase == "DONE")
    local scrollNote = (#entries > TUG_METER_ROWS) and " · Scroll" or ""
    m.footLeft:SetText("Total: " .. totalPulls .. " pulls" .. scrollNote)
    m.footRight:SetText(isDone and "FINAL PARSE" or string.format("LIVE · %.1fs", tg.elapsed or 0))
end
