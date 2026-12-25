-- Gamble Mate: "Obsidian & Gilt" Modern UI Theme & Component Kit (Zero External Art)
local _, FG = ...

local T = {}
FG.Theme = T

local WHITE8X8 = "Interface\\Buttons\\WHITE8X8"
local MASK_CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

---------------------------------------------------------------------
-- Feature Detection (one codebase for Retail, Classic and Forever clients)
---------------------------------------------------------------------
local function ProbeCapabilities()
    local f = CreateFrame("Frame")
    local tex = f:CreateTexture(nil, "BACKGROUND")
    tex:SetTexture(WHITE8X8)
    local has = {
        mask           = (f.CreateMaskTexture ~= nil and tex.AddMaskTexture ~= nil),
        rotate         = (tex.SetRotation ~= nil),
        gradColor      = (tex.SetGradient ~= nil and CreateColor ~= nil),
        gradAlpha      = (tex.SetGradientAlpha ~= nil),
        anim           = (f.CreateAnimationGroup ~= nil),
        pixelSnap      = (tex.SetSnapToPixelGrid ~= nil),
        clips          = (f.SetClipsChildren ~= nil),
        motionDisabled = (CreateFrame("Button").SetMotionScriptsWhileDisabled ~= nil),
    }
    f:Hide()
    return has
end

T.HAS = ProbeCapabilities()

---------------------------------------------------------------------
-- Color Tokens ("Obsidian & Gilt")
---------------------------------------------------------------------
T.C = {
    -- Surfaces (elevation ladder)
    bg0         = { 0.043, 0.051, 0.071, 0.97 }, -- #0B0D12 window base
    bg0Top      = { 0.071, 0.082, 0.110, 0.98 }, -- #12151C window gradient top
    header      = { 0.059, 0.071, 0.094, 1.00 }, -- #0F1218 header bar bottom
    bg1         = { 0.078, 0.094, 0.125, 1.00 }, -- #141820 cards / panels
    bg2         = { 0.106, 0.125, 0.161, 1.00 }, -- #1B2029 raised controls
    bg2Top      = { 0.133, 0.157, 0.204, 1.00 }, -- #222834 raised gradient top
    bg3         = { 0.133, 0.157, 0.204, 1.00 }, -- #222834 overlays / popover
    bg3Top      = { 0.165, 0.192, 0.251, 1.00 }, -- #2A3140 overlay top / secondary hover
    pressed     = { 0.090, 0.106, 0.137, 1.00 }, -- #171B23 pressed dark
    inset       = { 0.051, 0.063, 0.086, 1.00 }, -- #0D1016 wells / inputs / tables

    -- Hairlines & accents
    line1       = { 1, 1, 1, 0.06 },
    line2       = { 1, 1, 1, 0.10 },
    line3       = { 1, 1, 1, 0.16 },
    shine       = { 1, 1, 1, 0.05 },
    shadow      = { 0, 0, 0, 0.45 },
    giltEdge    = { 0.851, 0.690, 0.302, 0.40 },

    -- Text
    text        = { 0.910, 0.918, 0.941, 1.00 }, -- #E8EAF0
    text2       = { 0.655, 0.682, 0.741, 1.00 }, -- #A7AEBD
    textNav     = { 0.541, 0.573, 0.639, 1.00 }, -- #8A92A3
    muted       = { 0.420, 0.451, 0.522, 1.00 }, -- #6B7385
    disabled    = { 0.290, 0.314, 0.376, 1.00 }, -- #4A5060
    onGold      = { 0.102, 0.078, 0.031, 1.00 }, -- #1A1408
    white       = { 1.000, 1.000, 1.000, 1.00 },

    -- Semantic Accents
    gold        = { 0.851, 0.690, 0.302, 1.00 }, -- #D9B04D
    goldText    = { 0.949, 0.812, 0.420, 1.00 }, -- #F2CF6B
    emerald     = { 0.184, 0.749, 0.443, 1.00 }, -- #2FBF71
    emeraldText = { 0.271, 0.831, 0.525, 1.00 }, -- #45D486
    crimson     = { 0.878, 0.322, 0.310, 1.00 }, -- #E0524F
    crimsonText = { 0.925, 0.416, 0.400, 1.00 }, -- #EC6A66
    azure       = { 0.310, 0.639, 0.878, 1.00 }, -- #4FA3E0
    azureText   = { 0.435, 0.714, 0.918, 1.00 }, -- #6FB6EA
    amber       = { 0.910, 0.608, 0.235, 1.00 }, -- #E89B3C
    amberText   = { 0.941, 0.690, 0.361, 1.00 }, -- #F0B05C
    violet      = { 0.655, 0.545, 0.980, 1.00 }, -- #A78BFA
    violetText  = { 0.725, 0.635, 1.000, 1.00 }, -- #B9A2FF

    -- Button gradients
    priTop      = { 0.165, 0.616, 0.373, 1.00 }, -- #2A9D5F
    priBot      = { 0.122, 0.478, 0.286, 1.00 }, -- #1F7A49
    priHovTop   = { 0.200, 0.690, 0.424, 1.00 }, -- #33B06C
    priHovBot   = { 0.141, 0.533, 0.322, 1.00 }, -- #248852
    priPrsTop   = { 0.110, 0.431, 0.259, 1.00 }, -- #1C6E42
    priPrsBot   = { 0.098, 0.384, 0.231, 1.00 }, -- #19623B

    gldTop      = { 0.902, 0.761, 0.369, 1.00 }, -- #E6C25E
    gldBot      = { 0.788, 0.627, 0.259, 1.00 }, -- #C9A042
    gldHovTop   = { 0.941, 0.808, 0.431, 1.00 }, -- #F0CE6E
    gldHovBot   = { 0.839, 0.678, 0.306, 1.00 }, -- #D6AD4E
    gldPrsTop   = { 0.722, 0.573, 0.227, 1.00 }, -- #B8923A
    gldPrsBot   = { 0.651, 0.510, 0.196, 1.00 }, -- #A68232
    gldBdr      = { 0.549, 0.420, 0.133, 1.00 }, -- #8C6B22
    gldHovBdr   = { 0.612, 0.478, 0.173, 1.00 }, -- #9C7A2C

    -- Game surfaces
    feltTop     = { 0.063, 0.251, 0.180, 1.00 }, -- #10402E
    feltBot     = { 0.039, 0.165, 0.118, 1.00 }, -- #0A2A1E
    feltRail    = { 1, 1, 1, 0.07 },
    plate       = { 0, 0, 0, 0.28 },
    cardTop     = { 0.969, 0.957, 0.933, 1.00 }, -- #F7F4EE
    cardBot     = { 0.925, 0.906, 0.863, 1.00 }, -- #ECE7DC
    cardRed     = { 0.784, 0.157, 0.180, 1.00 }, -- #C8282E
    cardInk     = { 0.106, 0.118, 0.149, 1.00 }, -- #1B1E26
    backTop     = { 0.141, 0.200, 0.420, 1.00 }, -- #24336B
    backBot     = { 0.094, 0.133, 0.290, 1.00 }, -- #18224A
}

T.HEX = {
    text    = "E8EAF0",
    text2   = "A7AEBD",
    muted   = "6B7385",
    gold    = "F2CF6B",
    emerald = "45D486",
    crimson = "EC6A66",
    azure   = "6FB6EA",
    amber   = "F0B05C",
    violet  = "B9A2FF",
}

function T:Hex(key)
    return "|cFF" .. (self.HEX[key] or "E8EAF0")
end

function T:Alpha(color, a)
    return { color[1], color[2], color[3], a }
end

---------------------------------------------------------------------
-- Spacing & Dimension Tokens
---------------------------------------------------------------------
T.S     = { xxs = 2, xs = 4, sm = 8, md = 12, lg = 16, xl = 24 }
T.H     = { L = 32, M = 26, S = 22, XS = 18 }
T.PAD   = { L = 16, M = 12, S = 10, XS = 6 }
T.MINW  = { L = 92, M = 68, S = 44, XS = 32 }
T.NOTCH = 1
T.WIN   = { main = { 704, 640 }, ledger = { 640, 560 } }

-- Reserve space for open side panels in UIParent units. On narrow screens
-- the optional meter yields to the roster before shrinking the table.
function T:FitTableDocks(frame, drawerOpen, wantsMeter, hasBottomDock)
    local width, height = UIParent:GetWidth() - 16, UIParent:GetHeight() - 16
    if width <= 0 or height <= 0 then return false end
    local right = drawerOpen and 360 or 0
    local meter = wantsMeter and width >= self.WIN.main[1] + right + 276
    local left = meter and 276 or 0
    local bottom = hasBottomDock and 40 or 0
    local scale = math.min(1, width / (self.WIN.main[1] + left + right), height / (self.WIN.main[2] + bottom))
    if frame:GetScale() ~= scale then frame:SetScale(scale) end
    local x, y = frame:GetCenter()
    if x and y then
        local halfW, halfH = self.WIN.main[1] / 2, self.WIN.main[2] / 2
        local boundedX = math.max(halfW + left + 8 / scale, math.min(x, (width + 8) / scale - halfW - right))
        local boundedY = y
        if hasBottomDock then
            boundedY = math.max(halfH + bottom + 8 / scale, math.min(y, (height + 8) / scale - halfH))
        end
        if math.abs(boundedX - x) > 0.5 or math.abs(boundedY - y) > 0.5 then
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", boundedX, boundedY)
        end
    end
    return meter
end

---------------------------------------------------------------------
-- Typography (Created Once)
---------------------------------------------------------------------
local FRIZ   = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local NARROW = "Fonts\\ARIALN.TTF"
local loc    = GetLocale and GetLocale() or "enUS"
if loc == "koKR" or loc == "zhCN" or loc == "zhTW" or loc == "ruRU" then
    NARROW = FRIZ
end

local function MakeFont(name, file, size, flags, color, fallback)
    local f = _G[name] or CreateFont(name)
    if fallback then
        pcall(f.SetFontObject, f, fallback)
    end
    pcall(f.SetFont, f, file, size, flags or "")
    f:SetShadowColor(0, 0, 0, 0.75)
    f:SetShadowOffset(1, -1)
    f:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    return f
end

T.F = {
    display = MakeFont("FG_FontDisplay",   FRIZ,   26, "",        T.C.text,  GameFontNormalHuge),
    hero    = MakeFont("FG_FontHero",      FRIZ,   18, "",        T.C.text,  GameFontNormalLarge),
    h1      = MakeFont("FG_FontH1",        FRIZ,   15, "",        T.C.text,  GameFontNormalLarge),
    h2      = MakeFont("FG_FontH2",        FRIZ,   13, "",        T.C.text,  GameFontNormal),
    h2o     = MakeFont("FG_FontH2Outline", FRIZ,   13, "OUTLINE", T.C.text,  GameFontNormal),
    button  = MakeFont("FG_FontButton",    FRIZ,   12, "",        T.C.text,  GameFontNormalSmall),
    body    = MakeFont("FG_FontBody",      NARROW, 13, "",        T.C.text2, GameFontHighlight),
    small   = MakeFont("FG_FontSmall",     NARROW, 12, "",        T.C.text2, GameFontHighlightSmall),
    label   = MakeFont("FG_FontLabel",     NARROW, 10, "",        T.C.muted, GameFontDisableSmall),
    num     = MakeFont("FG_FontNum",       NARROW, 13, "",        T.C.text,  GameFontHighlight),
}

---------------------------------------------------------------------
-- Money text in fixed-width spots
---------------------------------------------------------------------
-- Retail amounts reach seven digits of gold. When the full amount does not fit,
-- drop the copper, then the silver, instead of letting the text cut off digits.
-- For display only. Never use it where the player commits to or must pay the amount.
function T:SetMoneyText(fs, text)
    fs:SetText(text)
    local room = fs:GetWidth() or 0
    if type(text) ~= "string" or room <= 0 then return end
    local measure = fs.GetUnboundedStringWidth or fs.GetStringWidth
    if (measure(fs) or 0) <= room then return end
    local short = text:gsub("|t %d+|T[^|]-CopperIcon[^|]*|t", "|t"):gsub("(%d[gs]) %d+c%f[%W]", "%1")
    if short ~= text then fs:SetText(short) end
    if (measure(fs) or 0) <= room then return end
    local gold = short:gsub("|t %d+|T[^|]-SilverIcon[^|]*|t", "|t"):gsub("(%dg) %d+s%f[%W]", "%1")
    if gold ~= short then fs:SetText(gold) end
end

---------------------------------------------------------------------
-- Low-Level Primitives
---------------------------------------------------------------------
function T:Crisp(tex)
    if T.HAS.pixelSnap and tex then
        pcall(tex.SetSnapToPixelGrid, tex, false)
        pcall(tex.SetTexelSnappingBias, tex, 0)
    end
    return tex
end

function T:SetTexColor(tex, c)
    if not tex or not c then return end
    tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
end

-- Safe gradient helper: for "VERTICAL", cMin = bottom, cMax = top.
function T:Gradient(tex, orientation, cMin, cMax)
    if not tex then return end
    tex:SetTexture(WHITE8X8)
    tex:SetVertexColor(1, 1, 1, 1)
    local orient = orientation or "VERTICAL"
    if T.HAS.gradColor then
        local ok = pcall(
            tex.SetGradient,
            tex,
            orient,
            CreateColor(cMin[1], cMin[2], cMin[3], cMin[4] or 1),
            CreateColor(cMax[1], cMax[2], cMax[3], cMax[4] or 1)
        )
        if ok then return end
    end
    if T.HAS.gradAlpha then
        local ok = pcall(
            tex.SetGradientAlpha,
            tex,
            orient,
            cMin[1], cMin[2], cMin[3], cMin[4] or 1,
            cMax[1], cMax[2], cMax[3], cMax[4] or 1
        )
        if ok then return end
    end
    tex:SetVertexColor(cMax[1], cMax[2], cMax[3], cMax[4] or 1)
end

-- Notched background fill (1px corner notch)
function T:Fill(frame, c, layer, sub, inset)
    local ins = (inset ~= nil) and inset or T.NOTCH
    local tex = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -6)
    tex:SetTexture(WHITE8X8)
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", ins, -ins)
    tex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -ins, ins)
    if c then
        tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
    end
    self:Crisp(tex)
    return tex
end

-- 4-edge 1px hairline border with notched corners
function T:Border(frame, c, size, notch, layer, sub)
    local sz = size or 1
    local n = (notch ~= nil) and notch or T.NOTCH
    local lyr = layer or "BORDER"
    local sl = sub or 0
    local col = c or T.C.line2

    local function edge()
        local t = frame:CreateTexture(nil, lyr, nil, sl)
        t:SetTexture(WHITE8X8)
        t:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
        self:Crisp(t)
        return t
    end

    local top = edge()
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", n, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -n, 0)
    top:SetHeight(sz)

    local bot = edge()
    bot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", n, 0)
    bot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -n, 0)
    bot:SetHeight(sz)

    local left = edge()
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -n)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, n)
    left:SetWidth(sz)

    local right = edge()
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -n)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, n)
    right:SetWidth(sz)

    local handle = { top = top, bot = bot, left = left, right = right }
    function handle:SetColor(nc)
        if not nc then return end
        top:SetVertexColor(nc[1], nc[2], nc[3], nc[4] or 1)
        bot:SetVertexColor(nc[1], nc[2], nc[3], nc[4] or 1)
        left:SetVertexColor(nc[1], nc[2], nc[3], nc[4] or 1)
        right:SetVertexColor(nc[1], nc[2], nc[3], nc[4] or 1)
    end
    function handle:SetThickness(nsz)
        top:SetHeight(nsz)
        bot:SetHeight(nsz)
        left:SetWidth(nsz)
        right:SetWidth(nsz)
    end
    function handle:SetShown(show)
        top:SetShown(show)
        bot:SetShown(show)
        left:SetShown(show)
        right:SetShown(show)
    end
    return handle
end

-- 1px subtle inner top highlight on raised surfaces
function T:Shine(frame, c)
    local col = c or T.C.shine
    local tex = frame:CreateTexture(nil, "ARTWORK", nil, -6)
    tex:SetTexture(WHITE8X8)
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
    tex:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
    tex:SetHeight(1)
    tex:SetVertexColor(col[1], col[2], col[3], col[4] or 0.05)
    self:Crisp(tex)
    return tex
end

-- Soft 2-layer notched drop shadow behind windows/popovers/banners
function T:Shadow(frame, spread)
    local sp = spread or 4
    local outer = frame:CreateTexture(nil, "BACKGROUND", nil, -8)
    outer:SetTexture(WHITE8X8)
    outer:SetPoint("TOPLEFT", frame, "TOPLEFT", -sp, sp - 1)
    outer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", sp, -(sp + 2))
    outer:SetVertexColor(0, 0, 0, 0.22)

    local inner = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    inner:SetTexture(WHITE8X8)
    inner:SetPoint("TOPLEFT", frame, "TOPLEFT", -2, 1)
    inner:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 2, -3)
    inner:SetVertexColor(0, 0, 0, 0.36)

    return outer, inner
end

-- Soft accent glow with optional AnimationGroup bounce pulse
function T:Glow(frame, c, spread, alpha)
    local sp = spread or 3
    local col = c or T.C.emerald
    local a = alpha or 0.28

    local g = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
    g:SetTexture(WHITE8X8)
    g:SetPoint("TOPLEFT", frame, "TOPLEFT", -sp, sp)
    g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", sp, -sp)
    g:SetVertexColor(col[1], col[2], col[3], a)
    g:Hide()

    local ag = nil
    if T.HAS.anim then
        local ok, group = pcall(g.CreateAnimationGroup, g)
        if ok and group then
            local aOk, anim = pcall(group.CreateAnimation, group, "Alpha")
            if aOk and anim and anim.SetFromAlpha and anim.SetToAlpha then
                anim:SetFromAlpha(0.35)
                anim:SetToAlpha(1.0)
                anim:SetDuration(0.8)
                if group.SetLooping then group:SetLooping("BOUNCE") end
                ag = group
            end
        end
    end

    local handle = { tex = g, ag = ag }
    function handle:SetColor(nc, na)
        if nc then
            g:SetVertexColor(nc[1], nc[2], nc[3], na or a)
        end
    end
    function handle:Show(pulse)
        g:Show()
        if ag then
            if pulse then
                if not ag:IsPlaying() then ag:Play() end
            else
                if ag:IsPlaying() then ag:Stop() end
                g:SetAlpha(1)
            end
        end
    end
    function handle:Hide()
        if ag and ag:IsPlaying() then ag:Stop() end
        g:Hide()
    end
    function handle:SetShown(show, pulse)
        if show then self:Show(pulse) else self:Hide() end
    end

    if frame.HookScript then
        frame:HookScript("OnHide", function()
            if ag and ag:IsPlaying() then ag:Stop() end
        end)
    end
    return handle
end

-- Circle mask helper (safe fallback on clients without CreateMaskTexture)
function T:Circle(tex)
    if not tex or not T.HAS.mask then return nil end
    local parent = tex:GetParent()
    if not parent or not parent.CreateMaskTexture then return nil end
    local ok, mask = pcall(parent.CreateMaskTexture, parent)
    if not ok or not mask then return nil end
    pcall(mask.SetTexture, mask, MASK_CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    pcall(tex.AddMaskTexture, tex, mask)
    return mask
end

-- 1px horizontal or vertical divider line
function T:Line(parent, horizontal, len, c)
    local col = c or T.C.line1
    local t = parent:CreateTexture(nil, "ARTWORK", nil, 0)
    t:SetTexture(WHITE8X8)
    t:SetVertexColor(col[1], col[2], col[3], col[4] or 0.08)
    if horizontal then
        t:SetHeight(1)
        if len then t:SetWidth(len) end
    else
        t:SetWidth(1)
        if len then t:SetHeight(len) end
    end
    self:Crisp(t)
    return t
end

-- Procedural rotated-bar glyphs (x, check, chevronL, chevronR, plus) with text fallback
function T:Glyph(parent, kind, size, c)
    local sz = size or 12
    local col = c or T.C.text2
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(sz, sz)
    holder:EnableMouse(false)

    local bars = {}
    local fallbackFS = nil

    if T.HAS.rotate then
        local function Bar(w, h, ox, oy, rot)
            local b = holder:CreateTexture(nil, "OVERLAY")
            b:SetTexture(WHITE8X8)
            b:SetSize(w, h)
            b:SetPoint("CENTER", holder, "CENTER", ox, oy)
            b:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
            b:SetRotation(rot)
            table.insert(bars, b)
            return b
        end
        if kind == "x" then
            Bar(sz, 2, 0, 0, math.pi / 4)
            Bar(sz, 2, 0, 0, -math.pi / 4)
        elseif kind == "check" then
            local s1 = math.max(4, math.floor(sz * 0.45))
            local s2 = math.max(7, math.floor(sz * 0.85))
            Bar(s1, 2, -math.floor(sz * 0.22), -1, -math.pi / 4)
            Bar(s2, 2,  math.floor(sz * 0.14),  0,  math.pi / 4)
        elseif kind == "chevronL" then
            local len = math.max(6, math.floor(sz * 0.6))
            Bar(len, 2, 0,  2,  math.pi / 4)
            Bar(len, 2, 0, -2, -math.pi / 4)
        elseif kind == "chevronR" then
            local len = math.max(6, math.floor(sz * 0.6))
            Bar(len, 2, 0,  2, -math.pi / 4)
            Bar(len, 2, 0, -2,  math.pi / 4)
        elseif kind == "plus" then
            Bar(sz - 2, 2, 0, 0, 0)
            Bar(sz - 2, 2, 0, 0, math.pi / 2)
        end
    else
        local map = { x = "x", check = "v", chevronL = "<", chevronR = ">", plus = "+" }
        fallbackFS = holder:CreateFontString(nil, "OVERLAY")
        fallbackFS:SetFontObject(T.F.button)
        fallbackFS:SetPoint("CENTER")
        fallbackFS:SetText(map[kind] or "?")
        fallbackFS:SetTextColor(col[1], col[2], col[3], col[4] or 1)
    end

    function holder:SetColor(nc)
        if not nc then return end
        for i = 1, #bars do
            bars[i]:SetVertexColor(nc[1], nc[2], nc[3], nc[4] or 1)
        end
        if fallbackFS then
            fallbackFS:SetTextColor(nc[1], nc[2], nc[3], nc[4] or 1)
        end
    end
    return holder
end

-- Attach standard GameTooltip cleanly
function T:AttachTooltip(frame, title, body, anchor)
    frame._ttTitle = title
    frame._ttBody = body
    frame._ttAnchor = anchor or "ANCHOR_TOP"
    if not frame._ttHooked then
        frame._ttHooked = true
        if T.HAS.motionDisabled and frame.SetMotionScriptsWhileDisabled then
            pcall(frame.SetMotionScriptsWhileDisabled, frame, true)
        end
        frame:HookScript("OnEnter", function(self)
            if not GameTooltip then return end
            local t = (type(self._ttTitle) == "function") and self._ttTitle(self) or self._ttTitle
            local b = (type(self._ttBody) == "function") and self._ttBody(self) or self._ttBody
            if (not t or t == "") and (not b or b == "") then return end
            GameTooltip:SetOwner(self, self._ttAnchor or "ANCHOR_TOP")
            if t and t ~= "" then
                GameTooltip:AddLine(t, T.C.goldText[1], T.C.goldText[2], T.C.goldText[3])
            end
            if b and b ~= "" then
                GameTooltip:AddLine(b, T.C.text2[1], T.C.text2[2], T.C.text2[3], true)
            end
            GameTooltip:Show()
        end)
        frame:HookScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
    end
end

---------------------------------------------------------------------
-- Window Shell, Header Bar, & Medallion
---------------------------------------------------------------------
function T:WindowShell(frame)
    self:Shadow(frame, 5)
    local bg = self:Fill(frame, T.C.bg0, "BACKGROUND", -6)
    self:Gradient(bg, "VERTICAL", T.C.bg0, T.C.bg0Top)
    local bdr = self:Border(frame, { 1, 1, 1, 0.12 }, 1, 1)

    -- Signature 1px gilt edge along the top
    local gilt = frame:CreateTexture(nil, "OVERLAY", nil, 2)
    gilt:SetTexture(WHITE8X8)
    gilt:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, 0)
    gilt:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, 0)
    gilt:SetHeight(1)
    gilt:SetVertexColor(T.C.giltEdge[1], T.C.giltEdge[2], T.C.giltEdge[3], T.C.giltEdge[4])
    self:Crisp(gilt)

    frame._bg = bg
    frame._border = bdr
    frame._gilt = gilt
    return frame
end

function T:HeaderBar(window, h, onDragSave)
    local hdr = CreateFrame("Frame", nil, window)
    hdr:SetHeight(h or 44)
    hdr:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -1)
    hdr:SetPoint("TOPRIGHT", window, "TOPRIGHT", -1, -1)
    hdr:EnableMouse(true)
    hdr:RegisterForDrag("LeftButton")
    hdr:SetScript("OnDragStart", function() window:StartMoving() end)
    hdr:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        if onDragSave then onDragSave(window) end
    end)

    local bg = hdr:CreateTexture(nil, "BACKGROUND", nil, -4)
    bg:SetAllPoints()
    self:Gradient(bg, "VERTICAL", T.C.header, T.C.bg0Top)

    local bot = hdr:CreateTexture(nil, "BORDER")
    bot:SetTexture(WHITE8X8)
    bot:SetPoint("BOTTOMLEFT", hdr, "BOTTOMLEFT", 0, 0)
    bot:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", 0, 0)
    bot:SetHeight(1)
    bot:SetVertexColor(1, 1, 1, 0.10)
    self:Crisp(bot)

    hdr._bg = bg
    return hdr
end

function T:Medallion(parent, size, iconPath)
    local sz = size or 26
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(sz, sz)

    if T.HAS.mask then
        local ring = f:CreateTexture(nil, "BACKGROUND", nil, 0)
        ring:SetAllPoints()
        self:Gradient(ring, "VERTICAL", T.C.gldPrsBot, T.C.gldHovTop)
        self:Circle(ring)

        local disk = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        disk:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
        disk:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
        disk:SetTexture(WHITE8X8)
        disk:SetVertexColor(T.C.bg0[1], T.C.bg0[2], T.C.bg0[3], 1)
        self:Circle(disk)

        local icon = f:CreateTexture(nil, "ARTWORK")
        local pad = math.max(3, math.floor(sz * 0.12))
        icon:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -pad)
        icon:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -pad, pad)
        icon:SetTexture(iconPath or FG.ICONS.COIN)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        self:Circle(icon)
        f.icon = icon
    else
        self:Fill(f, T.C.bg0, "BACKGROUND", 0, 1)
        self:Border(f, { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.65 }, 1, 1)
        local icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
        icon:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
        icon:SetTexture(iconPath or FG.ICONS.COIN)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.icon = icon
    end
    return f
end

---------------------------------------------------------------------
-- Component: T:Button (7 Flat Variants, Full State Machine)
---------------------------------------------------------------------
local BTN_STYLES = {
    primary = {
        normal  = { top = T.C.priTop,    bot = T.C.priBot,    bdr = { 1, 1, 1, 0.14 }, txt = T.C.white, shine = true },
        hover   = { top = T.C.priHovTop, bot = T.C.priHovBot, bdr = { 1, 1, 1, 0.24 }, txt = T.C.white, shine = true },
        pressed = { top = T.C.priPrsTop, bot = T.C.priPrsBot, bdr = { 1, 1, 1, 0.10 }, txt = T.C.white, shine = false },
    },
    gold = {
        normal  = { top = T.C.gldTop,    bot = T.C.gldBot,    bdr = T.C.gldBdr,        txt = T.C.onGold, shine = true, noShadow = true },
        hover   = { top = T.C.gldHovTop, bot = T.C.gldHovBot, bdr = T.C.gldHovBdr,     txt = T.C.onGold, shine = true, noShadow = true },
        pressed = { top = T.C.gldPrsTop, bot = T.C.gldPrsBot, bdr = T.C.gldBdr,        txt = T.C.onGold, shine = false, noShadow = true },
    },
    secondary = {
        normal  = { top = T.C.bg2Top,    bot = T.C.bg2,       bdr = { 1, 1, 1, 0.12 }, txt = T.C.text,  shine = true },
        hover   = { top = T.C.bg3Top,    bot = T.C.bg2Top,    bdr = { 1, 1, 1, 0.22 }, txt = T.C.text,  shine = true },
        pressed = { top = T.C.pressed,   bot = T.C.pressed,   bdr = { 1, 1, 1, 0.10 }, txt = T.C.text,  shine = false },
    },
    danger = {
        normal  = { flat = { 0.878, 0.322, 0.310, 0.11 }, bdr = { 0.878, 0.322, 0.310, 0.45 }, txt = T.C.crimsonText },
        hover   = { flat = { 0.878, 0.322, 0.310, 0.22 }, bdr = { 0.878, 0.322, 0.310, 0.72 }, txt = { 0.949, 0.541, 0.525, 1 } },
        pressed = { flat = { 0.878, 0.322, 0.310, 0.30 }, bdr = { 0.878, 0.322, 0.310, 0.78 }, txt = { 0.949, 0.541, 0.525, 1 } },
    },
    ghost = {
        normal  = { flat = { 1, 1, 1, 0.00 }, bdr = nil, txt = T.C.text2 },
        hover   = { flat = { 1, 1, 1, 0.06 }, bdr = nil, txt = T.C.text },
        pressed = { flat = { 1, 1, 1, 0.10 }, bdr = nil, txt = T.C.text },
        active  = { flat = { 1, 1, 1, 0.06 }, bdr = nil, txt = T.C.goldText },
    },
    pill = {
        normal  = { flat = T.C.inset, bdr = { 1, 1, 1, 0.10 }, txt = T.C.text2 },
        hover   = { flat = T.C.inset, bdr = { 1, 1, 1, 0.22 }, txt = T.C.text },
        pressed = { flat = T.C.pressed, bdr = { 1, 1, 1, 0.16 }, txt = T.C.text },
        active  = { flat = { 0.851, 0.690, 0.302, 0.14 }, bdr = { 0.851, 0.690, 0.302, 0.62 }, txt = T.C.goldText },
    },
    violet = {
        normal  = { flat = { 0.655, 0.545, 0.980, 0.16 }, bdr = { 0.655, 0.545, 0.980, 0.62 }, txt = T.C.violetText },
        hover   = { flat = { 0.655, 0.545, 0.980, 0.24 }, bdr = { 0.655, 0.545, 0.980, 0.80 }, txt = T.C.violetText },
        pressed = { flat = { 0.655, 0.545, 0.980, 0.30 }, bdr = { 0.655, 0.545, 0.980, 0.85 }, txt = T.C.violetText },
    },
    tab = {
        normal  = { flat = { 1, 1, 1, 0.00 }, bdr = nil, txt = T.C.textNav, underline = nil },
        hover   = { flat = { 1, 1, 1, 0.00 }, bdr = nil, txt = T.C.text2,   underline = { 1, 1, 1, 0.14 } },
        pressed = { flat = { 1, 1, 1, 0.03 }, bdr = nil, txt = T.C.text,    underline = { 1, 1, 1, 0.20 } },
        active  = { flat = { 1, 1, 1, 0.00 }, bdr = nil, txt = T.C.text,    underline = T.C.gold },
    },
}

function T:Button(parent, variant, sizeKey, text, opts)
    opts = opts or {}
    local szKey = sizeKey or "M"
    local h = opts.height or T.H[szKey] or 26
    local btn = CreateFrame("Button", opts.name, parent)
    btn:SetHeight(h)

    btn._variant = variant or "secondary"
    btn._sizeKey = szKey
    btn._fixedWidth = opts.width
    btn._hovered = false
    btn._pressed = false
    btn._active = false
    btn._enabled = true
    btn._iconPath = opts.icon

    btn._fill = self:Fill(btn, T.C.bg2, "BACKGROUND", -5, 1)
    btn._border = self:Border(btn, T.C.line2, 1, 1)
    btn._shine = self:Shine(btn)

    -- Tab underline (used by "tab" variant)
    btn._underline = btn:CreateTexture(nil, "OVERLAY", nil, 2)
    btn._underline:SetTexture(WHITE8X8)
    btn._underline:SetHeight(2)
    btn._underline:SetPoint("BOTTOM", btn, "BOTTOM", 0, 0)
    btn._underline:Hide()

    -- Content anchor frame (shifts 1px down when pressed)
    local content = CreateFrame("Frame", nil, btn)
    content:SetAllPoints()
    content:EnableMouse(false)
    btn._content = content

    local iconSz = opts.iconSize or ((szKey == "S" or szKey == "XS") and 12 or 14)
    local icon = content:CreateTexture(nil, "ARTWORK")
    icon:SetSize(iconSz, iconSz)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:Hide()
    btn._icon = icon
    btn._iconSize = iconSz

    local lbl = content:CreateFontString(nil, "OVERLAY")
    lbl:SetFontObject((szKey == "XS" or btn._variant == "pill") and T.F.small or T.F.button)
    lbl:SetWordWrap(false)
    lbl:SetMaxLines(1)
    btn._label = lbl

    local function LayoutContent()
        local yOff = (btn._pressed and btn._enabled) and -1 or 0
        icon:ClearAllPoints()
        lbl:ClearAllPoints()
        if btn._iconPath and btn._iconPath ~= "" then
            icon:SetTexture(btn._iconPath)
            icon:Show()
            local strW = lbl:GetStringWidth() or 0
            local gap = (strW > 0) and 5 or 0
            local totalW = btn._iconSize + gap + strW
            local startX = -math.floor(totalW / 2)
            icon:SetPoint("LEFT", content, "CENTER", startX, yOff)
            lbl:SetPoint("LEFT", icon, "RIGHT", gap, 0)
        else
            icon:Hide()
            lbl:SetPoint("CENTER", content, "CENTER", 0, yOff)
        end

        if not btn._fixedWidth then
            local pad = T.PAD[btn._sizeKey] or 12
            local minW = T.MINW[btn._sizeKey] or 64
            local w = (lbl:GetStringWidth() or 0) + pad * 2 + (btn._iconPath and (btn._iconSize + 6) or 0)
            btn:SetWidth(math.max(minW, math.ceil(w)))
        else
            btn:SetWidth(btn._fixedWidth)
        end

        if btn._variant == "tab" then
            local uw = math.max(24, math.ceil((lbl:GetStringWidth() or 24) + (btn._iconPath and (btn._iconSize + 14) or 10)))
            btn._underline:SetWidth(math.min(btn:GetWidth() - 4, uw))
        end
    end

    local function Restyle()
        local vDef = BTN_STYLES[btn._variant] or BTN_STYLES.secondary
        if not btn._enabled then
            btn._fill:SetTexture(WHITE8X8)
            if btn._variant == "ghost" or btn._variant == "tab" then
                btn._fill:SetVertexColor(0, 0, 0, 0)
                btn._border:SetShown(false)
            else
                btn._fill:SetVertexColor(T.C.bg2[1], T.C.bg2[2], T.C.bg2[3], 0.55)
                btn._border:SetShown(true)
                btn._border:SetColor(T.C.line1)
            end
            btn._shine:Hide()
            btn._underline:Hide()
            lbl:SetTextColor(T.C.disabled[1], T.C.disabled[2], T.C.disabled[3], 1)
            lbl:SetShadowColor(0, 0, 0, 0.4)
            if btn._iconPath then
                if icon.SetDesaturated then icon:SetDesaturated(true) end
                icon:SetAlpha(0.38)
            end
            LayoutContent()
            return
        end

        local stKey = "normal"
        if btn._pressed then
            stKey = "pressed"
        elseif btn._active and vDef.active then
            stKey = "active"
        elseif btn._hovered then
            stKey = "hover"
        end
        local st = vDef[stKey] or vDef.normal

        if st.top and st.bot then
            T:Gradient(btn._fill, "VERTICAL", st.bot, st.top)
        elseif st.flat then
            btn._fill:SetTexture(WHITE8X8)
            btn._fill:SetVertexColor(st.flat[1], st.flat[2], st.flat[3], st.flat[4] or 1)
        end

        if st.bdr then
            btn._border:SetShown(true)
            btn._border:SetColor(st.bdr)
        else
            btn._border:SetShown(false)
        end

        btn._shine:SetShown(st.shine and true or false)

        if st.underline then
            btn._underline:SetVertexColor(st.underline[1], st.underline[2], st.underline[3], st.underline[4] or 1)
            btn._underline:Show()
        else
            btn._underline:Hide()
        end

        local tc = st.txt or T.C.text
        lbl:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1)
        lbl:SetShadowColor(0, 0, 0, st.noShadow and 0 or 0.75)

        if btn._iconPath then
            if icon.SetDesaturated then icon:SetDesaturated(false) end
            icon:SetAlpha(1)
        end
        LayoutContent()
    end

    btn:SetScript("OnEnter", function()
        btn._hovered = true
        Restyle()
    end)
    btn:SetScript("OnLeave", function()
        btn._hovered = false
        btn._pressed = false
        Restyle()
    end)
    btn:SetScript("OnMouseDown", function(_, mouseBtn)
        if mouseBtn == "LeftButton" and btn._enabled then
            btn._pressed = true
            Restyle()
        end
    end)
    btn:SetScript("OnMouseUp", function()
        btn._pressed = false
        Restyle()
    end)

    function btn:SetLabel(txt)
        lbl:SetText(txt or "") -- never shorten: a button must show the exact amount it commits
        LayoutContent()
    end
    btn.SetText = btn.SetLabel

    function btn:SetVariant(v)
        btn._variant = v or "secondary"
        lbl:SetFontObject((btn._sizeKey == "XS" or btn._variant == "pill") and T.F.small or T.F.button)
        Restyle()
    end

    function btn:SetIcon(path)
        btn._iconPath = path
        Restyle()
    end

    function btn:SetActive(active)
        btn._active = active and true or false
        Restyle()
    end

    function btn:SetEnabledState(enabled)
        btn._enabled = enabled and true or false
        if btn._enabled then btn:Enable() else btn:Disable() end
        Restyle()
    end

    function btn:SetTooltip(title, body, anchor)
        T:AttachTooltip(btn, title, body, anchor)
    end

    if opts.tooltip then
        btn:SetTooltip(opts.tooltip, opts.tooltipBody, opts.tooltipAnchor)
    end

    lbl:SetText(text or "")
    Restyle()
    return btn
end

---------------------------------------------------------------------
-- Component: T:IconButton & T:CloseButton
---------------------------------------------------------------------
function T:IconButton(parent, iconOrGlyph, size, ttTitle, ttBody)
    local sz = size or 24
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(sz, sz)
    btn._enabled = true
    btn._hovered = false
    btn._active = false

    local bg = self:Fill(btn, { 1, 1, 1, 0 }, "BACKGROUND", -5, 1)
    btn._bg = bg

    local isGlyph = (iconOrGlyph == "x" or iconOrGlyph == "check" or iconOrGlyph == "chevronL" or iconOrGlyph == "chevronR" or iconOrGlyph == "plus")
    if isGlyph then
        btn._glyph = self:Glyph(btn, iconOrGlyph, math.floor(sz * 0.5), T.C.text2)
        btn._glyph:SetPoint("CENTER")
    else
        local ic = btn:CreateTexture(nil, "ARTWORK")
        local isz = math.max(12, sz - 8)
        ic:SetSize(isz, isz)
        ic:SetPoint("CENTER")
        ic:SetTexture(iconOrGlyph)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn._icon = ic
    end

    local function Restyle()
        if not btn._enabled then
            bg:SetVertexColor(0, 0, 0, 0)
            if btn._glyph then btn._glyph:SetColor(T.C.disabled) end
            if btn._icon then
                if btn._icon.SetDesaturated then btn._icon:SetDesaturated(true) end
                btn._icon:SetAlpha(0.32)
            end
            return
        end
        if btn._active then
            bg:SetVertexColor(1, 1, 1, 0.08)
            if btn._glyph then btn._glyph:SetColor(T.C.goldText) end
            if btn._icon then
                if btn._icon.SetDesaturated then btn._icon:SetDesaturated(false) end
                btn._icon:SetVertexColor(1, 1, 1, 1)
                btn._icon:SetAlpha(1)
            end
        elseif btn._hovered then
            bg:SetVertexColor(1, 1, 1, 0.07)
            if btn._glyph then btn._glyph:SetColor(T.C.text) end
            if btn._icon then
                if btn._icon.SetDesaturated then btn._icon:SetDesaturated(false) end
                btn._icon:SetVertexColor(1, 1, 1, 1)
                btn._icon:SetAlpha(1)
            end
        else
            bg:SetVertexColor(0, 0, 0, 0)
            if btn._glyph then btn._glyph:SetColor(T.C.text2) end
            if btn._icon then
                if btn._icon.SetDesaturated then btn._icon:SetDesaturated(true) end
                btn._icon:SetVertexColor(0.85, 0.87, 0.92, 1)
                btn._icon:SetAlpha(0.88)
            end
        end
    end

    btn:SetScript("OnEnter", function() btn._hovered = true; Restyle() end)
    btn:SetScript("OnLeave", function() btn._hovered = false; Restyle() end)
    function btn:SetEnabledState(en)
        btn._enabled = en and true or false
        if btn._enabled then btn:Enable() else btn:Disable() end
        Restyle()
    end
    function btn:SetActive(a)
        btn._active = a and true or false
        Restyle()
    end
    if ttTitle then self:AttachTooltip(btn, ttTitle, ttBody, "ANCHOR_BOTTOM") end
    Restyle()
    return btn
end

function T:CloseButton(parent, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(24, 24)
    local bg = self:Fill(btn, { 1, 1, 1, 0 }, "BACKGROUND", -5, 1)
    local glyph = self:Glyph(btn, "x", 11, T.C.text2)
    glyph:SetPoint("CENTER")

    btn:SetScript("OnEnter", function()
        bg:SetVertexColor(T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.18)
        glyph:SetColor({ 0.949, 0.541, 0.525, 1 })
    end)
    btn:SetScript("OnLeave", function()
        bg:SetVertexColor(0, 0, 0, 0)
        glyph:SetColor(T.C.text2)
    end)
    btn:SetScript("OnMouseDown", function()
        bg:SetVertexColor(T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.30)
    end)
    btn:SetScript("OnMouseUp", function()
        bg:SetVertexColor(T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.18)
    end)
    btn:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        if onClick then onClick() else parent:Hide() end
    end)
    self:AttachTooltip(btn, "Close", nil, "ANCHOR_BOTTOM")
    return btn
end

---------------------------------------------------------------------
-- Component: T:Toggle (Modern Sliding Switch)
---------------------------------------------------------------------
function T:Toggle(parent, label, help, getFn, setFn)
    local h = help and 40 or 32
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(h)

    local hovBg = self:Fill(row, { 1, 1, 1, 0 }, "BACKGROUND", -5, 0)

    local lbl = row:CreateFontString(nil, "OVERLAY")
    lbl:SetFontObject(T.F.body)
    lbl:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
    lbl:SetPoint("TOPLEFT", row, "TOPLEFT", 12, help and -6 or -9)
    lbl:SetPoint("RIGHT", row, "RIGHT", -50, 0)
    lbl:SetJustifyH("LEFT")
    lbl:SetWordWrap(false)
    lbl:SetText(label)

    if help then
        local hlp = row:CreateFontString(nil, "OVERLAY")
        hlp:SetFontObject(T.F.small)
        hlp:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
        hlp:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -2)
        hlp:SetPoint("RIGHT", row, "RIGHT", -50, 0)
        hlp:SetJustifyH("LEFT")
        hlp:SetWordWrap(false)
        hlp:SetText(help)
    end

    local track = CreateFrame("Frame", nil, row)
    track:SetSize(30, 16)
    track:SetPoint("RIGHT", row, "RIGHT", -12, 0)
    track:EnableMouse(false)
    local trackFill = self:Fill(track, T.C.inset, "BACKGROUND", -4, 1)
    local trackBdr = self:Border(track, { 1, 1, 1, 0.16 }, 1, 1)

    local knob = track:CreateTexture(nil, "ARTWORK")
    knob:SetSize(12, 12)
    knob:SetTexture(WHITE8X8)
    self:Circle(knob)

    row._hovered = false
    function row:Refresh()
        local on = getFn and getFn() and true or false
        knob:ClearAllPoints()
        if on then
            local fc = row._hovered and T.C.emeraldText or T.C.emerald
            trackFill:SetVertexColor(fc[1], fc[2], fc[3], 1)
            trackBdr:SetShown(false)
            knob:SetVertexColor(1, 1, 1, 1)
            knob:SetPoint("RIGHT", track, "RIGHT", -2, 0)
        else
            trackFill:SetVertexColor(T.C.inset[1], T.C.inset[2], T.C.inset[3], 1)
            trackBdr:SetShown(true)
            trackBdr:SetColor(row._hovered and { 1, 1, 1, 0.28 } or { 1, 1, 1, 0.16 })
            knob:SetVertexColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
            knob:SetPoint("LEFT", track, "LEFT", 2, 0)
        end
    end

    row:SetScript("OnEnter", function()
        row._hovered = true
        hovBg:SetVertexColor(1, 1, 1, 0.04)
        row:Refresh()
    end)
    row:SetScript("OnLeave", function()
        row._hovered = false
        hovBg:SetVertexColor(0, 0, 0, 0)
        row:Refresh()
    end)
    row:SetScript("OnClick", function()
        FG:PlaySound("CLICK")
        local nextVal = not (getFn and getFn())
        if setFn then setFn(nextVal) end
        row:Refresh()
    end)

    row:Refresh()
    return row
end

---------------------------------------------------------------------
-- Component: T:Input (Modern EditBox with Prefix Icon & Error State)
---------------------------------------------------------------------
function T:Input(parent, w, h, opts)
    opts = opts or {}
    local wrap = CreateFrame("Frame", nil, parent)
    wrap:SetSize(w or 132, h or 30)

    local fill = self:Fill(wrap, T.C.inset, "BACKGROUND", -5, 1)
    local bdr = self:Border(wrap, { 1, 1, 1, 0.12 }, 1, 1)
    local glow = self:Glow(wrap, T.C.gold, 2, 0.22)

    local leftPad = 10
    if opts.prefixIcon then
        local ic = wrap:CreateTexture(nil, "ARTWORK")
        ic:SetSize(14, 14)
        ic:SetPoint("LEFT", wrap, "LEFT", 9, 0)
        ic:SetTexture(opts.prefixIcon)
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        wrap._prefixIcon = ic
        leftPad = 28
    end

    local eb = CreateFrame("EditBox", opts.name, wrap)
    eb:SetPoint("TOPLEFT", wrap, "TOPLEFT", leftPad, -2)
    eb:SetPoint("BOTTOMRIGHT", wrap, "BOTTOMRIGHT", -8, 2)
    eb:SetFontObject(T.F.body)
    eb:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(opts.maxLetters or 24) -- fits "9999999g 99s 99c"
    eb:SetJustifyH("LEFT")

    local ph = wrap:CreateFontString(nil, "ARTWORK")
    ph:SetFontObject(T.F.body)
    ph:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    ph:SetPoint("LEFT", eb, "LEFT", 0, 0)
    ph:SetText(opts.placeholder or "")

    local errTxt = wrap:CreateFontString(nil, "OVERLAY")
    errTxt:SetFontObject(T.F.small)
    errTxt:SetTextColor(T.C.crimsonText[1], T.C.crimsonText[2], T.C.crimsonText[3], 1)
    errTxt:SetPoint("TOPLEFT", wrap, "BOTTOMLEFT", 2, -3)
    errTxt:SetJustifyH("LEFT")
    errTxt:Hide()

    wrap._focused = false
    wrap._hovered = false
    wrap._error = nil
    wrap._lastValid = ""

    local function UpdateVisual()
        local empty = (eb:GetText() or "") == ""
        ph:SetShown(empty and not wrap._focused)
        if wrap._error then
            bdr:SetColor({ T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.85 })
            glow:Hide()
            errTxt:SetText(wrap._error)
            errTxt:Show()
        elseif wrap._focused then
            bdr:SetColor({ T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.85 })
            glow:Show(false)
            errTxt:Hide()
        elseif wrap._hovered then
            bdr:SetColor({ 1, 1, 1, 0.22 })
            glow:Hide()
            errTxt:Hide()
        else
            bdr:SetColor({ 1, 1, 1, 0.12 })
            glow:Hide()
            errTxt:Hide()
        end
    end

    eb:SetScript("OnEditFocusGained", function(selfEb)
        wrap._focused = true
        wrap._lastValid = selfEb:GetText() or ""
        selfEb:HighlightText()
        UpdateVisual()
    end)
    eb:SetScript("OnEditFocusLost", function(selfEb)
        wrap._focused = false
        selfEb:HighlightText(0, 0)
        UpdateVisual()
    end)
    eb:SetScript("OnEnterPressed", function(selfEb)
        wrap._lastValid = selfEb:GetText() or ""
        selfEb:ClearFocus()
        if opts.onCommit then opts.onCommit(selfEb:GetText() or "") end
    end)
    eb:SetScript("OnEscapePressed", function(selfEb)
        selfEb:SetText(wrap._lastValid or "")
        selfEb:ClearFocus()
        if opts.onEscape then opts.onEscape() end
    end)
    eb:SetScript("OnTextChanged", function(selfEb, userInput)
        if wrap._error then wrap._error = nil end
        UpdateVisual()
        if opts.onChange then opts.onChange(selfEb:GetText() or "", userInput) end
    end)
    eb:SetScript("OnEnter", function() wrap._hovered = true; UpdateVisual() end)
    eb:SetScript("OnLeave", function() wrap._hovered = false; UpdateVisual() end)

    function wrap:GetText() return eb:GetText() or "" end
    function wrap:SetText(t) eb:SetText(t or ""); wrap._lastValid = t or ""; UpdateVisual() end
    function wrap:ClearFocus() eb:ClearFocus() end
    function wrap:SetError(msg) wrap._error = msg; UpdateVisual() end
    function wrap:GetEditBox() return eb end

    if opts.tooltip then
        self:AttachTooltip(eb, opts.tooltip, opts.tooltipBody, "ANCHOR_TOP")
    end

    wrap.editBox = eb
    wrap._fill = fill
    wrap._border = bdr
    UpdateVisual()
    return wrap
end

---------------------------------------------------------------------
-- Component: T:Card
---------------------------------------------------------------------
function T:Card(parent, opts)
    opts = opts or {}
    local card = CreateFrame("Frame", opts.name, parent)
    local fill = self:Fill(card, opts.bg or T.C.bg1, "BACKGROUND", -5, 1)
    local bdr = self:Border(card, opts.border or T.C.line2, 1, 1)
    local shine = (opts.noShine ~= true) and self:Shine(card) or nil

    if opts.eyebrow then
        local eb = card:CreateFontString(nil, "OVERLAY")
        eb:SetFontObject(T.F.label)
        eb:SetPoint("TOPLEFT", card, "TOPLEFT", opts.pad or 14, -10)
        eb:SetText(string.upper(opts.eyebrow))
        card.eyebrow = eb
    end
    if opts.title then
        local tt = card:CreateFontString(nil, "OVERLAY")
        tt:SetFontObject(T.F.h2)
        tt:SetPoint("TOPLEFT", card, "TOPLEFT", opts.pad or 14, opts.eyebrow and -23 or -12)
        tt:SetText(opts.title)
        card.title = tt
    end

    card._fill = fill
    card._border = bdr
    card._shine = shine
    return card
end

---------------------------------------------------------------------
-- Component: T:StatusDot & T:Chip (8 Semantic Tones + Optional Pulse)
---------------------------------------------------------------------
local CHIP_TONES = {
    neutral    = { fill = { 1, 1, 1, 0.06 },               bdr = { 1, 1, 1, 0.10 },               txt = T.C.text2,       dot = T.C.muted },
    gold       = { fill = { 0.851, 0.690, 0.302, 0.14 },   bdr = { 0.851, 0.690, 0.302, 0.42 },   txt = T.C.goldText,    dot = T.C.gold },
    emerald    = { fill = { 0.184, 0.749, 0.443, 0.14 },   bdr = { 0.184, 0.749, 0.443, 0.42 },   txt = T.C.emeraldText, dot = T.C.emerald },
    crimson    = { fill = { 0.878, 0.322, 0.310, 0.14 },   bdr = { 0.878, 0.322, 0.310, 0.42 },   txt = T.C.crimsonText, dot = T.C.crimson },
    azure      = { fill = { 0.310, 0.639, 0.878, 0.14 },   bdr = { 0.310, 0.639, 0.878, 0.42 },   txt = T.C.azureText,   dot = T.C.azure },
    amber      = { fill = { 0.910, 0.608, 0.235, 0.14 },   bdr = { 0.910, 0.608, 0.235, 0.42 },   txt = T.C.amberText,   dot = T.C.amber },
    violet     = { fill = { 0.655, 0.545, 0.980, 0.15 },   bdr = { 0.655, 0.545, 0.980, 0.48 },   txt = T.C.violetText,  dot = T.C.violet },
    solidGold  = { fill = T.C.gold,                        bdr = nil,                             txt = T.C.onGold,      dot = T.C.onGold, noShadow = true },
}

function T:StatusDot(parent, tone, size)
    local sz = size or 8
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(sz, sz)
    f:EnableMouse(false)

    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(WHITE8X8)
    self:Circle(tex)

    local ag = nil
    if T.HAS.anim then
        local ok, g = pcall(tex.CreateAnimationGroup, tex)
        if ok and g then
            local aOk, anim = pcall(g.CreateAnimation, g, "Alpha")
            if aOk and anim and anim.SetFromAlpha then
                anim:SetFromAlpha(0.35)
                anim:SetToAlpha(1.0)
                anim:SetDuration(0.85)
                if g.SetLooping then g:SetLooping("BOUNCE") end
                ag = g
            end
        end
    end

    function f:SetTone(t)
        local def = CHIP_TONES[t] or CHIP_TONES.neutral
        local c = def.dot or T.C.muted
        tex:SetVertexColor(c[1], c[2], c[3], 1)
    end
    function f:SetColor(c)
        if c then tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
    end
    function f:SetPulse(on)
        if not ag then return end
        if on then
            if not ag:IsPlaying() then ag:Play() end
        else
            if ag:IsPlaying() then ag:Stop() end
            tex:SetAlpha(1)
        end
    end
    f:SetScript("OnHide", function()
        if ag and ag:IsPlaying() then ag:Stop() end
    end)

    f:SetTone(tone or "neutral")
    return f
end

function T:Chip(parent, text, tone, opts)
    opts = opts or {}
    local isBtn = opts.clickable and true or false
    local f = CreateFrame(isBtn and "Button" or "Frame", nil, parent)
    f:SetHeight(opts.height or 19)

    local fill = self:Fill(f, T.C.inset, "BACKGROUND", -4, 1)
    local bdr = self:Border(f, T.C.line2, 1, 1)

    local dot = nil
    if opts.dot then
        dot = self:StatusDot(f, tone or "neutral", 6)
        dot:SetPoint("LEFT", f, "LEFT", 6, 0)
    end

    local icon = nil
    if opts.icon then
        icon = f:CreateTexture(nil, "ARTWORK")
        icon:SetSize(12, 12)
        icon:SetPoint("LEFT", f, "LEFT", 5, 0)
        icon:SetTexture(opts.icon)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    local lbl = f:CreateFontString(nil, "OVERLAY")
    lbl:SetFontObject(opts.font or T.F.label)
    lbl:SetWordWrap(false)
    lbl:SetMaxLines(1)
    local leftX = dot and 16 or (icon and 20 or 7)
    lbl:SetPoint("LEFT", f, "LEFT", leftX, 0)

    f._tone = tone or "neutral"
    f._dot = dot
    f._icon = icon
    f._label = lbl

    local function Measure()
        if opts.fixedWidth then
            f:SetWidth(opts.fixedWidth)
        else
            local sw = lbl:GetStringWidth() or 0
            f:SetWidth(math.max(opts.minWidth or 24, math.ceil(leftX + sw + 7)))
        end
    end

    function f:SetTone(nt)
        f._tone = nt or "neutral"
        local def = CHIP_TONES[f._tone] or CHIP_TONES.neutral
        fill:SetVertexColor(def.fill[1], def.fill[2], def.fill[3], def.fill[4] or 1)
        if def.bdr then
            bdr:SetShown(true)
            bdr:SetColor(def.bdr)
        else
            bdr:SetShown(false)
        end
        lbl:SetTextColor(def.txt[1], def.txt[2], def.txt[3], 1)
        lbl:SetShadowColor(0, 0, 0, def.noShadow and 0 or 0.75)
        if dot then dot:SetTone(f._tone) end
    end

    function f:SetText(s)
        lbl:SetText(opts.rawCase and (s or "") or string.upper(s or ""))
        Measure()
    end

    function f:SetDotTone(dt)
        if dot then dot:SetTone(dt) end
    end

    function f:SetPulse(on)
        if dot then dot:SetPulse(on) end
    end

    if isBtn then
        f:SetScript("OnEnter", function()
            local def = CHIP_TONES[f._tone] or CHIP_TONES.neutral
            if def.bdr then
                bdr:SetColor({ def.bdr[1], def.bdr[2], def.bdr[3], math.min(1, (def.bdr[4] or 0.4) + 0.25) })
            end
        end)
        f:SetScript("OnLeave", function()
            f:SetTone(f._tone)
        end)
    end

    f:SetTone(f._tone)
    f:SetText(text or "")
    return f
end

---------------------------------------------------------------------
-- Component: T:Stat & T:KPI
---------------------------------------------------------------------
function T:Stat(parent, label, align, valFont)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(96, 32)
    local al = align or "LEFT"

    local eb = f:CreateFontString(nil, "OVERLAY")
    eb:SetFontObject(T.F.label)
    eb:SetJustifyH(al)
    eb:SetWordWrap(false)
    eb:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    eb:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    eb:SetText(string.upper(label or ""))

    local val = f:CreateFontString(nil, "OVERLAY")
    val:SetFontObject(valFont or T.F.num)
    val:SetJustifyH(al)
    val:SetWordWrap(false)
    val:SetPoint("TOPLEFT", eb, "BOTTOMLEFT", 0, -2)
    val:SetPoint("TOPRIGHT", eb, "BOTTOMRIGHT", 0, -2)

    function f:SetLabel(s) eb:SetText(string.upper(s or "")) end
    function f:SetValue(s, c)
        T:SetMoneyText(val, s or "")
        if c then val:SetTextColor(c[1], c[2], c[3], c[4] or 1) end
    end
    f.label = eb
    f.value = val
    return f
end

function T:KPI(parent, w, h, label, accentColor)
    local card = self:Card(parent, {})
    card:SetSize(w or 212, h or 64)

    local bar = card:CreateTexture(nil, "ARTWORK")
    bar:SetTexture(WHITE8X8)
    bar:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -2)
    bar:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 1, 2)
    bar:SetWidth(2)
    if accentColor then
        bar:SetVertexColor(accentColor[1], accentColor[2], accentColor[3], 0.9)
    else
        bar:Hide()
    end
    card._accent = bar

    local eb = card:CreateFontString(nil, "OVERLAY")
    eb:SetFontObject(T.F.label)
    eb:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -9)
    eb:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -9)
    eb:SetJustifyH("LEFT")
    eb:SetWordWrap(false)
    eb:SetText(string.upper(label or ""))

    local val = card:CreateFontString(nil, "OVERLAY")
    val:SetFontObject(T.F.hero)
    val:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -23)
    val:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -23)
    val:SetJustifyH("LEFT")
    val:SetWordWrap(false)

    local sub = card:CreateFontString(nil, "OVERLAY")
    sub:SetFontObject(T.F.small)
    sub:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    sub:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -45)
    sub:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -45)
    sub:SetJustifyH("LEFT")
    sub:SetWordWrap(false)

    function card:SetData(valueText, subText, valColor, barColor)
        T:SetMoneyText(val, valueText or "")
        if valColor then
            val:SetTextColor(valColor[1], valColor[2], valColor[3], 1)
        else
            val:SetTextColor(T.C.text[1], T.C.text[2], T.C.text[3], 1)
        end
        T:SetMoneyText(sub, subText or "")
        if barColor then
            bar:SetVertexColor(barColor[1], barColor[2], barColor[3], 0.95)
            bar:Show()
        elseif not accentColor then
            bar:Hide()
        end
    end
    function card:SetLabel(s) eb:SetText(string.upper(s or "")) end

    card.eyebrow = eb
    card.value = val
    card.sub = sub
    return card
end

---------------------------------------------------------------------
-- Component: T:Segmented (Host Rule Selector / Game Switcher)
---------------------------------------------------------------------
function T:Segmented(parent, w, h, items, onSelect, opts)
    opts = opts or {}
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(w or 208, h or 24)
    self:Fill(box, T.C.inset, "BACKGROUND", -5, 1)
    self:Border(box, { 1, 1, 1, 0.08 }, 1, 1)

    box._items = items or {}
    box._selected = nil
    box._enabled = true
    box._gold = opts.gold and true or false
    box._segs = {}

    local n = math.max(1, #box._items)
    local innerW = (w or 208) - 4 - (n - 1) * 2
    local baseW = math.floor(innerW / n)
    local rem = innerW - baseW * n
    local x = 2

    for i = 1, #box._items do
        local item = box._items[i]
        local sw = baseW + ((i == #box._items) and rem or 0)
        local seg = CreateFrame("Button", nil, box)
        seg:SetSize(sw, (h or 24) - 4)
        seg:SetPoint("LEFT", box, "LEFT", x, 0)
        x = x + sw + 2

        local sFill = self:Fill(seg, { 0, 0, 0, 0 }, "BACKGROUND", -4, 0)
        local sBdr = self:Border(seg, { 1, 1, 1, 0.14 }, 1, 1)
        sBdr:SetShown(false)
        local sShine = self:Shine(seg)
        sShine:Hide()

        local ic = nil
        if item.icon then
            ic = seg:CreateTexture(nil, "ARTWORK")
            ic:SetSize(14, 14)
            ic:SetTexture(item.icon)
            ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end

        local lbl = seg:CreateFontString(nil, "OVERLAY")
        lbl:SetFontObject(opts.font or T.F.small)
        lbl:SetWordWrap(false)
        lbl:SetMaxLines(1)
        lbl:SetText(item.label or tostring(item.id))

        if ic then
            local tw = 14 + 4 + (lbl:GetStringWidth() or 30)
            local sx = -math.floor(tw / 2)
            ic:SetPoint("LEFT", seg, "CENTER", sx, 0)
            lbl:SetPoint("LEFT", ic, "RIGHT", 4, 0)
        else
            lbl:SetPoint("CENTER")
        end

        seg._id = item.id
        seg._fill = sFill
        seg._bdr = sBdr
        seg._shine = sShine
        seg._lbl = lbl
        seg._ic = ic
        seg._hovered = false

        if item.tooltip then
            self:AttachTooltip(seg, item.label, item.tooltip, "ANCHOR_TOP")
        end

        seg:SetScript("OnEnter", function()
            if not box._enabled then return end
            seg._hovered = true
            box:Restyle()
        end)
        seg:SetScript("OnLeave", function()
            seg._hovered = false
            box:Restyle()
        end)
        seg:SetScript("OnClick", function()
            if not box._enabled then return end
            if box._selected == item.id then return end
            FG:PlaySound("CLICK")
            box._selected = item.id
            box:Restyle()
            if onSelect then onSelect(item.id) end
        end)

        box._segs[i] = seg
    end

    function box:Restyle()
        for i = 1, #self._segs do
            local seg = self._segs[i]
            local isSel = (seg._id == self._selected)
            if isSel then
                seg._fill:SetVertexColor(T.C.bg3Top[1], T.C.bg3Top[2], T.C.bg3Top[3], 1)
                seg._bdr:SetShown(true)
                seg._bdr:SetColor(self._gold and { T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.45 } or { 1, 1, 1, 0.14 })
                seg._shine:Show()
                local tc = self._gold and T.C.goldText or T.C.text
                seg._lbl:SetTextColor(tc[1], tc[2], tc[3], 1)
                if seg._ic then seg._ic:SetAlpha(1) end
            elseif not self._enabled then
                seg._fill:SetVertexColor(0, 0, 0, 0)
                seg._bdr:SetShown(false)
                seg._shine:Hide()
                seg._lbl:SetTextColor(T.C.disabled[1], T.C.disabled[2], T.C.disabled[3], 0.7)
                if seg._ic then seg._ic:SetAlpha(0.35) end
            elseif seg._hovered then
                seg._fill:SetVertexColor(1, 1, 1, 0.05)
                seg._bdr:SetShown(false)
                seg._shine:Hide()
                seg._lbl:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
                if seg._ic then seg._ic:SetAlpha(0.9) end
            else
                seg._fill:SetVertexColor(0, 0, 0, 0)
                seg._bdr:SetShown(false)
                seg._shine:Hide()
                seg._lbl:SetTextColor(T.C.textNav[1], T.C.textNav[2], T.C.textNav[3], 1)
                if seg._ic then seg._ic:SetAlpha(0.75) end
            end
        end
    end

    function box:SetSelected(id)
        self._selected = id
        self:Restyle()
    end

    function box:SetEnabledState(en)
        self._enabled = en and true or false
        self:Restyle()
    end

    box:Restyle()
    return box
end

---------------------------------------------------------------------
-- Component: T:Table (Pooled Rows, Scrollbar Thumb, Row Tones)
---------------------------------------------------------------------
function T:Table(parent, w, columns, rowH, visibleRows, onWheel, opts)
    opts = opts or {}
    local hdrH = opts.headerH or 24
    local totalH = hdrH + rowH * visibleRows
    local tbl = CreateFrame("Frame", nil, parent)
    tbl:SetSize(w, totalH)
    tbl:EnableMouseWheel(true)

    if opts.insetBg then
        self:Fill(tbl, T.C.inset, "BACKGROUND", -5, 1)
        self:Border(tbl, T.C.line1, 1, 1)
    end

    -- Header strip
    local hdr = CreateFrame("Frame", nil, tbl)
    hdr:SetHeight(hdrH)
    hdr:SetPoint("TOPLEFT", tbl, "TOPLEFT", 0, 0)
    hdr:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", 0, 0)
    local hBg = hdr:CreateTexture(nil, "BACKGROUND", nil, -4)
    hBg:SetAllPoints()
    hBg:SetTexture(WHITE8X8)
    hBg:SetVertexColor(1, 1, 1, 0.03)
    local hLine = self:Line(hdr, true, nil, T.C.line1)
    hLine:SetPoint("BOTTOMLEFT", hdr, "BOTTOMLEFT", 0, 0)
    hLine:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", 0, 0)

    tbl.headers = {}
    for _, col in ipairs(columns) do
        local fs = hdr:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(T.F.label)
        fs:SetPoint("LEFT", hdr, "LEFT", col.x, 0)
        fs:SetWidth(col.w)
        fs:SetJustifyH(col.align or "LEFT")
        fs:SetWordWrap(false)
        fs:SetText(string.upper(col.label or ""))
        tbl.headers[col.key] = fs
    end

    -- Pooled rows
    tbl.rows = {}
    for i = 1, visibleRows do
        local row = CreateFrame("Frame", nil, tbl)
        row:SetHeight(rowH)
        row:SetPoint("TOPLEFT", tbl, "TOPLEFT", 0, -hdrH - (i - 1) * rowH)
        row:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -6, -hdrH - (i - 1) * rowH)
        row:EnableMouse(true)
        row:EnableMouseWheel(true)

        local bg = row:CreateTexture(nil, "BACKGROUND", nil, -4)
        bg:SetAllPoints()
        bg:SetTexture(WHITE8X8)
        bg:SetVertexColor(0, 0, 0, 0)

        local hov = row:CreateTexture(nil, "BACKGROUND", nil, -3)
        hov:SetAllPoints()
        hov:SetTexture(WHITE8X8)
        hov:SetVertexColor(1, 1, 1, 0.035)
        hov:Hide()

        local accent = row:CreateTexture(nil, "ARTWORK", nil, 0)
        accent:SetTexture(WHITE8X8)
        accent:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
        accent:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 1)
        accent:SetWidth(2)
        accent:Hide()

        local div = self:Line(row, true, nil, T.C.line1)
        div:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 4, 0)
        div:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -4, 0)

        row._bg = bg
        row._hov = hov
        row._accent = accent

        function row:SetTone(tone)
            self:SetAlpha(1)
            accent:Hide()
            if tone == "turnMe" then
                bg:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 0.11)
                accent:SetVertexColor(T.C.emerald[1], T.C.emerald[2], T.C.emerald[3], 1)
                accent:Show()
            elseif tone == "turnOther" then
                bg:SetVertexColor(T.C.azure[1], T.C.azure[2], T.C.azure[3], 0.09)
                accent:SetVertexColor(T.C.azure[1], T.C.azure[2], T.C.azure[3], 1)
                accent:Show()
            elseif tone == "cashReq" then
                bg:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.08)
                accent:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 1)
                accent:Show()
            elseif tone == "you" then
                bg:SetVertexColor(1, 1, 1, 0.025)
                accent:SetVertexColor(T.C.gold[1], T.C.gold[2], T.C.gold[3], 0.85)
                accent:Show()
            elseif tone == "out" then
                bg:SetVertexColor(T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.07)
                accent:SetVertexColor(T.C.crimson[1], T.C.crimson[2], T.C.crimson[3], 0.7)
                accent:Show()
                self:SetAlpha(0.55)
            else
                bg:SetVertexColor(0, 0, 0, 0)
            end
        end

        row:SetScript("OnEnter", function(selfRow)
            hov:Show()
            if selfRow._tooltipTitle and GameTooltip then
                GameTooltip:SetOwner(selfRow, "ANCHOR_RIGHT")
                GameTooltip:AddLine(selfRow._tooltipTitle, T.C.goldText[1], T.C.goldText[2], T.C.goldText[3])
                if selfRow._tooltipBody and selfRow._tooltipBody ~= "" then
                    GameTooltip:AddLine(selfRow._tooltipBody, T.C.text2[1], T.C.text2[2], T.C.text2[3], true)
                end
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function()
            hov:Hide()
            if GameTooltip then GameTooltip:Hide() end
        end)
        if onWheel then
            row:SetScript("OnMouseWheel", function(_, delta) onWheel(delta) end)
        end

        row:Hide()
        tbl.rows[i] = row
    end

    if onWheel then
        tbl:SetScript("OnMouseWheel", function(_, delta) onWheel(delta) end)
    end

    -- Minimal 3px scroll indicator thumb on the right edge
    local trackH = rowH * visibleRows - 6
    local track = tbl:CreateTexture(nil, "ARTWORK", nil, 0)
    track:SetTexture(WHITE8X8)
    track:SetWidth(3)
    track:SetHeight(trackH)
    track:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -2, -(hdrH + 3))
    track:SetVertexColor(1, 1, 1, 0.05)
    track:Hide()

    local thumb = tbl:CreateTexture(nil, "OVERLAY", nil, 1)
    thumb:SetTexture(WHITE8X8)
    thumb:SetWidth(3)
    thumb:SetVertexColor(1, 1, 1, 0.28)
    thumb:Hide()

    function tbl:UpdateScroll(offset, total)
        if not total or total <= visibleRows then
            track:Hide()
            thumb:Hide()
            return
        end
        track:Show()
        thumb:Show()
        local maxOff = math.max(1, total - visibleRows)
        local thumbH = math.max(18, math.floor(trackH * (visibleRows / total)))
        local travel = math.max(0, trackH - thumbH)
        local posY = math.floor((math.max(0, math.min(maxOff, offset or 0)) / maxOff) * travel)
        thumb:SetHeight(thumbH)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOPRIGHT", tbl, "TOPRIGHT", -2, -(hdrH + 3 + posY))
    end

    -- Centered empty state
    local empty = CreateFrame("Frame", nil, tbl)
    empty:SetPoint("TOPLEFT", tbl, "TOPLEFT", 0, -hdrH)
    empty:SetPoint("BOTTOMRIGHT", tbl, "BOTTOMRIGHT", 0, 0)
    empty:Hide()
    local eIcon = empty:CreateTexture(nil, "ARTWORK")
    eIcon:SetSize(26, 26)
    eIcon:SetPoint("CENTER", empty, "CENTER", 0, 18)
    eIcon:SetTexture(opts.emptyIcon or FG.ICONS.COIN)
    eIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if eIcon.SetDesaturated then eIcon:SetDesaturated(true) end
    eIcon:SetAlpha(0.45)

    local eTitle = empty:CreateFontString(nil, "OVERLAY")
    eTitle:SetFontObject(T.F.h2)
    eTitle:SetTextColor(T.C.text2[1], T.C.text2[2], T.C.text2[3], 1)
    eTitle:SetPoint("TOP", eIcon, "BOTTOM", 0, -6)
    eTitle:SetText(opts.emptyTitle or "Nothing here yet")

    local eHint = empty:CreateFontString(nil, "OVERLAY")
    eHint:SetFontObject(T.F.small)
    eHint:SetTextColor(T.C.muted[1], T.C.muted[2], T.C.muted[3], 1)
    eHint:SetPoint("TOP", eTitle, "BOTTOM", 0, -3)
    eHint:SetText(opts.emptyHint or "")

    tbl.empty = empty
    function tbl:SetEmptyShown(show) empty:SetShown(show and true or false) end
    function tbl:SetHeaderLabel(key, text)
        if self.headers[key] then self.headers[key]:SetText(string.upper(text or "")) end
    end

    return tbl
end

---------------------------------------------------------------------
-- Component: T:Popover (Settings Gear Menu)
---------------------------------------------------------------------
function T:Popover(name, anchorBtn, w, titleText, toggles)
    local pop = CreateFrame("Frame", name, UIParent)
    local h = 34 + (#toggles * 40) + 10
    pop:SetSize(w or 252, h)
    pop:SetFrameStrata("DIALOG")
    pop:SetClampedToScreen(true)
    pop:EnableMouse(true)

    self:Shadow(pop, 5)
    local bg = self:Fill(pop, T.C.bg3, "BACKGROUND", -5, 1)
    self:Gradient(bg, "VERTICAL", T.C.bg3, T.C.bg3Top)
    self:Border(pop, { 1, 1, 1, 0.16 }, 1, 1)
    self:Shine(pop)

    local eb = pop:CreateFontString(nil, "OVERLAY")
    eb:SetFontObject(T.F.label)
    eb:SetPoint("TOPLEFT", pop, "TOPLEFT", 12, -12)
    eb:SetText(string.upper(titleText or "SETTINGS"))

    local line = self:Line(pop, true, nil, T.C.line1)
    line:SetPoint("TOPLEFT", pop, "TOPLEFT", 12, -26)
    line:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -12, -26)

    pop._toggles = {}
    local y = -32
    for i = 1, #toggles do
        local def = toggles[i]
        local tg = self:Toggle(pop, def.label, def.help, def.get, def.set)
        tg:SetPoint("TOPLEFT", pop, "TOPLEFT", 0, y)
        tg:SetPoint("TOPRIGHT", pop, "TOPRIGHT", 0, y)
        y = y - (def.help and 40 or 32)
        pop._toggles[i] = tg
    end
    pop:SetHeight(-y + 8)

    function pop:Refresh()
        for i = 1, #self._toggles do
            self._toggles[i]:Refresh()
        end
    end

    function pop:ToggleFor(btn)
        if self:IsShown() then
            self:Hide()
            if btn and btn.SetActive then btn:SetActive(false) end
        else
            self:ClearAllPoints()
            self:SetPoint("TOPRIGHT", btn, "BOTTOMRIGHT", 0, -6)
            self:Refresh()
            self:Show()
            if btn and btn.SetActive then btn:SetActive(true) end
        end
    end

    pop:SetScript("OnHide", function()
        if anchorBtn and anchorBtn.SetActive then anchorBtn:SetActive(false) end
    end)

    pop:Hide()
    return pop
end
