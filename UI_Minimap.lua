-- Gamble Mate: Metallic Gold Minimap Medallion with Live Session Status Pip
local _, FG = ...

local MinimapUI = {}
FG.UI_Minimap = MinimapUI

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"

local function OpenFromClick(mouseBtn)
    FG:PlaySound("CLICK")
    if mouseBtn == "RightButton" then
        if FG.UI_Stats then FG.UI_Stats:Toggle() end
    else
        if FG.UI_Main then FG.UI_Main:Toggle() end
    end
end

-- Shared by the minimap button and the addon compartment entry.
local function ShowTooltip(owner, anchor, canDrag)
    local T = FG.Theme
    if not GameTooltip then return end
    GameTooltip:SetOwner(owner, anchor)
    GameTooltip:AddDoubleLine("Gamble Mate", "v" .. FG.VERSION, T.C.goldText[1], T.C.goldText[2], T.C.goldText[3], T.C.muted[1], T.C.muted[2], T.C.muted[3])
    if FG.Games and FG.Games:HasActiveSession() then
        local st = FG.Games.state
        local info = FG.GAME_INFO[st.game] or { display = st.game }
        if st.paused then
            local whoP = (st.pausedBy and st.pausedBy ~= "") and (" (" .. FG:ShortName(st.pausedBy) .. ")") or ""
            GameTooltip:AddLine("Paused for combat" .. whoP, T.C.amberText[1], T.C.amberText[2], T.C.amberText[3])
        else
            local turnMe = (st.phase == FG.PHASE.PLAYING and FG.Games:IsMyTurn())
            local line = (info.display or info.name) .. " · Pot " .. FG:FormatMoneyPlain(st.potCopper or 0) .. (turnMe and " · Your turn" or "")
            local lc = turnMe and T.C.emeraldText or T.C.azureText
            GameTooltip:AddLine(line, lc[1], lc[2], lc[3])
        end
        if st.game == FG.GAMES.DICE or st.game == FG.GAMES.DEATHROLL then
            GameTooltip:AddLine("Animated dice · Host rolls are labeled", T.C.muted[1], T.C.muted[2], T.C.muted[3])
        end
    elseif FG.simMode then
        GameTooltip:AddLine("Simulator Mode active", T.C.violetText[1], T.C.violetText[2], T.C.violetText[3])
    end
    if FG:IsStealthMode() or FG:IsHideOnCombat() then
        local flags = {}
        if FG:IsStealthMode() then table.insert(flags, "Stealth") end
        if FG:IsHideOnCombat() then table.insert(flags, "Hide on Combat") end
        GameTooltip:AddLine("Active: " .. table.concat(flags, " · "), T.C.violetText[1], T.C.violetText[2], T.C.violetText[3])
    end
    GameTooltip:AddDoubleLine("Left-click", "Open table", T.C.text2[1], T.C.text2[2], T.C.text2[3], T.C.text[1], T.C.text[2], T.C.text[3])
    GameTooltip:AddDoubleLine("Right-click", "Open ledger", T.C.text2[1], T.C.text2[2], T.C.text2[3], T.C.text[1], T.C.text[2], T.C.text[3])
    if canDrag then
        GameTooltip:AddDoubleLine("Drag", "Move button", T.C.muted[1], T.C.muted[2], T.C.muted[3], T.C.muted[1], T.C.muted[2], T.C.muted[3])
    end
    GameTooltip:Show()
end

---------------------------------------------------------------------
-- Addon Compartment (Retail / Forever). Named in the TOC, so these must be
-- global. They do not depend on the minimap button existing or being shown.
---------------------------------------------------------------------
function GambleMate_OnAddonCompartmentClick(_, mouseBtn)
    OpenFromClick(mouseBtn)
end

function GambleMate_OnAddonCompartmentEnter(_, menuButton)
    if menuButton then ShowTooltip(menuButton, "ANCHOR_LEFT", false) end
end

function GambleMate_OnAddonCompartmentLeave()
    if GameTooltip then GameTooltip:Hide() end
end

function MinimapUI:Init()
    if not Minimap then return end
    local T = FG.Theme

    local btn = CreateFrame("Button", "GambleMateMinimapButton", Minimap)
    btn:SetSize(32, 32)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local icon, glow, ring
    if T and T.HAS.mask then
        -- Hover glow behind ring
        glow = btn:CreateTexture(nil, "BACKGROUND", nil, -8)
        glow:SetSize(40, 40)
        glow:SetPoint("CENTER")
        glow:SetTexture(WHITE8X8)
        glow:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.28)
        T:Circle(glow)
        glow:Hide()

        -- Shadow disk
        local sh = btn:CreateTexture(nil, "BACKGROUND", nil, -7)
        sh:SetSize(34, 34)
        sh:SetPoint("CENTER", btn, "CENTER", 0, -1)
        sh:SetTexture(WHITE8X8)
        sh:SetVertexColor(0, 0, 0, 0.50)
        T:Circle(sh)

        -- Metallic gold ring bevel
        ring = btn:CreateTexture(nil, "BACKGROUND", nil, -5)
        ring:SetSize(32, 32)
        ring:SetPoint("CENTER")
        T:Gradient(ring, "VERTICAL", T.C.gldPrsBot, T.C.gldHovTop)
        T:Circle(ring)

        -- Obsidian inner disk
        local disk = btn:CreateTexture(nil, "BACKGROUND", nil, -4)
        disk:SetSize(27, 27)
        disk:SetPoint("CENTER")
        disk:SetTexture(WHITE8X8)
        disk:SetVertexColor(T.C.bg0[1], T.C.bg0[2], T.C.bg0[3], 1)
        T:Circle(disk)

        -- Circle-masked coin icon
        icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(22, 22)
        icon:SetPoint("CENTER")
        icon:SetTexture(FG.ICONS.COIN)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        T:Circle(icon)
    else
        -- Clean fallback when mask API is absent
        btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        local overlay = btn:CreateTexture(nil, "OVERLAY")
        overlay:SetSize(54, 54)
        overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        overlay:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)

        icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetTexture(FG.ICONS.COIN)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetPoint("CENTER")
    end

    -- Live Session Status Pip (bottom-right)
    local pipHolder = CreateFrame("Frame", nil, btn)
    pipHolder:SetSize(10, 10)
    pipHolder:SetPoint("CENTER", btn, "CENTER", 11, -11)
    pipHolder:SetFrameLevel(btn:GetFrameLevel() + 2)
    if T and T.HAS.mask then
        local pipBg = pipHolder:CreateTexture(nil, "BACKGROUND")
        pipBg:SetAllPoints()
        pipBg:SetTexture(WHITE8X8)
        pipBg:SetVertexColor(T.C.bg0[1], T.C.bg0[2], T.C.bg0[3], 1)
        T:Circle(pipBg)
    end
    local pip = T and T:StatusDot(pipHolder, "emerald", 7) or nil
    if pip then pip:SetPoint("CENTER") end
    pipHolder:Hide()
    self.pipHolder = pipHolder
    self.pip = pip

    local function UpdatePosition(angleDeg)
        local rad = math.rad(angleDeg or 215)
        local r = ((Minimap:GetWidth() or 140) / 2) + 10
        local cosA, sinA = math.cos(rad), math.sin(rad)
        local x, y = cosA * r, sinA * r
        -- Square-minimap support (ElvUI / SexyMap / BasicMinimap)
        if GetMinimapShape and GetMinimapShape() == "SQUARE" then
            x = math.max(-r, math.min(r, cosA * r * 1.42))
            y = math.max(-r, math.min(r, sinA * r * 1.42))
        end
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end

    btn._dragging = false
    btn._didDrag = false

    btn:SetScript("OnDragStart", function(selfBtn)
        selfBtn._dragging = true
        selfBtn._didDrag = true
        if glow then glow:Show() end
        selfBtn:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            if FG.db and FG.db.settings then
                FG.db.settings.minimapAngle = angle
            end
            UpdatePosition(angle)
        end)
    end)

    btn:SetScript("OnDragStop", function(selfBtn)
        selfBtn._dragging = false
        selfBtn:SetScript("OnUpdate", nil)
        if glow then glow:Hide() end
        FG:After(0.05, function() selfBtn._didDrag = false end)
    end)

    btn:SetScript("OnMouseDown", function()
        if icon then icon:ClearAllPoints(); icon:SetPoint("CENTER", btn, "CENTER", 1, -1) end
    end)
    btn:SetScript("OnMouseUp", function()
        if icon then icon:ClearAllPoints(); icon:SetPoint("CENTER", btn, "CENTER", 0, 0) end
    end)

    btn:SetScript("OnClick", function(selfBtn, mouseBtn)
        if selfBtn._didDrag then return end
        OpenFromClick(mouseBtn)
    end)

    btn:SetScript("OnEnter", function(selfBtn)
        if glow then glow:Show() end
        if ring and T then T:Gradient(ring, "VERTICAL", T.C.gldPrsTop, { 0.969, 0.855, 0.522, 1 }) end
        ShowTooltip(selfBtn, "ANCHOR_LEFT", true)
    end)

    btn:SetScript("OnLeave", function(selfBtn)
        if not selfBtn._dragging then
            if glow then glow:Hide() end
            if ring and T then T:Gradient(ring, "VERTICAL", T.C.gldPrsBot, T.C.gldHovTop) end
        end
        if GameTooltip then GameTooltip:Hide() end
    end)

    local function RestorePosition()
        UpdatePosition(FG.db and FG.db.settings and FG.db.settings.minimapAngle or 215)
    end
    if Minimap.HookScript then Minimap:HookScript("OnSizeChanged", RestorePosition) end
    btn:RegisterEvent("PLAYER_LOGIN")
    btn:SetScript("OnEvent", RestorePosition)
    RestorePosition()
    self.button = btn

    FG:RegisterCallback("STATE_UPDATED", function() self:RefreshPip() end)
    FG:RegisterCallback("GROUP_CHANGED", function() self:RefreshPip() end)
    FG:RegisterCallback("COMBAT_PAUSE_CHANGED", function() self:RefreshPip() end)
    FG:RegisterCallback("SETTINGS_UPDATED", function() self:RefreshPip() end)
    self:RefreshPip()
end

function MinimapUI:RefreshPip()
    if not self.pipHolder or not self.pip then return end
    local G = FG.Games
    if G and G:HasActiveSession() then
        if G:IsCombatPaused() then
            self.pip:SetTone("amber")
            self.pip:SetPulse(true)
        else
            local myTurn = (G.state.phase == FG.PHASE.PLAYING and G:IsMyTurn())
            self.pip:SetTone(FG.simMode and not myTurn and "violet" or "emerald")
            self.pip:SetPulse(myTurn)
        end
        self.pipHolder:Show()
    elseif FG.simMode then
        self.pip:SetTone("violet")
        self.pip:SetPulse(false)
        self.pipHolder:Show()
    else
        self.pip:SetPulse(false)
        self.pipHolder:Hide()
    end
end
