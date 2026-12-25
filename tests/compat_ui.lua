-- Run from the addon root: lua5.1 tests/compat_ui.lua [flavor ...]
--
-- Loads the whole addon in TOC order once per live client and drives every
-- window against strict mock widgets. The WIDGET_API block below was generated
-- from Blizzard_APIDocumentationGenerated of each client (Retail 12.1.7, MoP
-- 5.5.4, Titan 3.80.2, TBC 2.5.6, Era 1.15.9, Forever 1.60.1), so a widget only
-- has the methods, argument types and enum values that client documents.
-- Reading a widget method the client lacks is an error, not a silent no-op.
assert(_VERSION == "Lua 5.1")
math.randomseed(517)

---------------------------------------------------------------------
-- Widget API. First string: every client. Named strings: "modern" is Retail and
-- Forever, "classic" is MoP, Titan, TBC and Era, others are a single client.
-- name:args has no return value, name=args returns something.
-- n number, b bool, s string, x string or file ID, f function, c color, a any,
-- P point, D draw layer, F strata, B blend, H/V justify, O orientation, L loop;
-- "?" optional, "*" repeats.
---------------------------------------------------------------------
local WIDGET_API = {
    SimpleFrameScriptObjectAPI = { [[GetName= GetObjectType= HasAnySecretAspect= HasSecretAspect=a HasSecretValues= IsForbidden= IsObjectType=s IsPreventingSecretValues= SetForbidden: SetToDefaults:]],
        modern = [[AddAccessRestrictions:a AddForbiddenAspects:a AddSecretAspect:a CanBeAccessedInContext= GetAccessRestrictions= GetForbiddenAspects= GetInheritableForbiddenAspects=a GetObjectTable= HasAccessConstraints= HasAnyAccessRestrictions=a? HasAnyForbiddenAspects=a?]],
    },
    SimpleObjectAPI = { [[ClearParentKey: GetDebugName=b? GetParent= GetParentKey= SetParentKey:sb?]],
    },
    SimpleScriptRegionAPI = { [[CanChangeProtectedState= CanPropagateMouseClicks= CanPropagateMouseMotion= ClearScripts: CollapsesLayout= EnableMouse:b? EnableMouseMotion:b? EnableMouseWheel:b? GetBottom= GetCenter= GetHeight=b? GetLeft= GetRect= GetRight= GetScaledRect= GetSize=b? GetSourceLocation= GetTop= GetWidth=b? HasScript=s Hide: Intersects=a IsAnchoringRestricted= IsAnchoringSecret= IsCollapsed= IsDragging= IsMouseClickEnabled= IsMouseEnabled= IsMouseMotionEnabled= IsMouseMotionFocus= IsMouseOver=n?n?n?n? IsMouseWheelEnabled= IsProtected= IsRectValid= IsShown= IsVisible= SetCollapsesLayout:b SetMouseClickEnabled:b? SetMouseMotionEnabled:b? SetParent:a? SetPassThroughButtons:a* SetPropagateMouseClicks:b SetPropagateMouseMotion:b SetScript:sf? SetShown:b? ShouldButtonPassThrough=a Show:]],
        modern = [[FocusEnter:b? FocusExit:b? GetRoundLayoutToNearestPixel= GetScript=sa? HookScript=sfa? MouseDown:s? MouseUp:s? SetRoundLayoutToNearestPixel:b]],
        classic = [[GetScript=sn? HookScript:sfn?]],
    },
    SimpleScriptRegionResizingAPI = { [[AdjustPointsOffset:nn ClearAllPoints: ClearPoint:P ClearPointsOffset: GetNumPoints= GetPoint=n?b? GetPointByName=Pb? SetAllPoints:ab? SetHeight:n SetPoint:PaPnn SetPointsOffset:nn SetSize:nn SetWidth:n]],
    },
    SimpleAnimatableObjectAPI = { [[CreateAnimationGroup=s?s? GetAnimationGroups= StopAnimating:]],
    },
    SimpleRegionAPI = { [[GetAlpha= GetDrawLayer= GetEffectiveScale= GetScale= GetVertexColor= IsIgnoringParentAlpha= IsIgnoringParentScale= IsObjectLoaded= SetAlpha:n SetAlphaFromBoolean:bn?n? SetDrawLayer:Dn? SetIgnoreParentAlpha:b SetIgnoreParentScale:b SetScale:n SetVertexColor:nnnn? SetVertexColorFromBoolean:bcc]],
    },
    SimpleTextureBaseAPI = { [[ClearTextureSlice: ClearVertexOffsets: GetAtlas= GetBlendMode= GetDesaturation= GetHorizTile= GetRotation= GetTexCoord= GetTexelSnappingBias= GetTexture= GetTextureFileID= GetTextureFilePath= GetTextureSliceMargins= GetTextureSliceMode= GetVertTile= GetVertexOffset=n IsBlockingLoadRequested= IsDesaturated= IsSnappingToPixelGrid= ResetTexCoord: SetAtlas:ab?a?b?s?s? SetBlendMode:B SetBlockingLoadsRequested:b? SetColorTexture:nnnn? SetDesaturated:b? SetDesaturation:n SetGradient:Occ SetHorizTile:b? SetMask:s SetRotation:na? SetSnapToPixelGrid:b? SetSpriteSheetCell:nnnn?n? SetTexCoord:nnnn SetTexelSnappingBias:n SetTexture=s?s?s?s? SetTextureSliceMargins:nnnn SetTextureSliceMode:a SetVertTile:b? SetVertexOffset:nnn]],
        modern = [[ClearRadialProgressBar: ClearSVG: GetRadialProgressBarEndOffset= GetRadialProgressBarFeather= GetRadialProgressBarPercent= GetRadialProgressBarReverse= GetRadialProgressBarStartOffset= SetRadialProgressBarEndOffset:n SetRadialProgressBarFeather:n SetRadialProgressBarPercent:n SetRadialProgressBarReverse:b SetRadialProgressBarStartOffset:n SetSVG=x]],
    },
    SimpleTextureAPI = { [[AddMaskTexture:a GetMaskTexture=n GetNumMaskTextures= RemoveMaskTexture:a]],
    },
    SimpleFontStringAPI = { [[CalculateScreenAreaFromCharacterSpan=nn CanNonSpaceWrap= CanWordWrap= ClearAlphaGradient: ClearText: FindCharacterIndexAtCoordinate=nn GetAlphaGradient= GetFieldSize= GetFont= GetFontHeight=b? GetFontObject= GetIndentedWordWrap= GetJustifyH= GetJustifyV= GetLineHeight= GetMaxLines= GetNumLines= GetRotation= GetScaleAnimationMode= GetShadowColor= GetShadowOffset= GetSmoothScaling= GetSpacing= GetStringHeight= GetStringWidth= GetText= GetTextColor= GetTextScale= GetUnboundedStringWidth= GetUnboundedStringWidthForText=s GetWrappedWidth= IsTruncated= OnColorsUpdated: SetAlphaGradient=nn SetFixedColor:b SetFont=xna? SetFontHeight:n SetFontObject:a SetFormattedText:s SetIndentedWordWrap:b SetJustifyH:H SetJustifyV:V SetMaxLines:n SetNonSpaceWrap:b SetRotation:n SetScaleAnimationMode:a SetShadowColor:nnnn? SetShadowOffset:nn SetSmoothScaling:b SetSpacing:n SetText:s? SetTextColor:nnnn? SetTextHeight:n SetTextScale:n SetTextToFit:s? SetWordWrap:b]],
        modern = [[SetDesaturateEmbeddedTextures:b]],
    },
    SimpleFontAPI = { [[CopyFontObject:a GetAlpha= GetFont= GetFontHeight= GetFontObject= GetFontObjectForAlphabet=a GetIndentedWordWrap= GetJustifyH= GetJustifyV= GetShadowColor= GetShadowOffset= GetSpacing= GetTextColor= SetAlpha:n SetFont:sna SetFontHeight:n SetFontObject:a SetIndentedWordWrap:b SetJustifyH:H SetJustifyV:V SetShadowColor:nnnn? SetShadowOffset:nn SetSpacing:n SetTextColor:nnnn?]],
    },
    SimpleFrameAPI = { [[AbortDrag: CanChangeAttribute= ClearAlphaGradient: ClearAttribute=s ClearAttributes: CreateFontString=s?D?s? CreateLine=s?D?s?n? CreateMaskTexture=s?D?s?n? CreateTexture=s?D?s?n? DesaturateHierarchy:nb? DisableDrawLayer:D DoesClipChildren= DoesHyperlinkPropagateToParent= EnableDrawLayer:D EnableGamePadButton:b? EnableGamePadStick:b? EnableKeyboard:b? ExecuteAttribute=ss?* GetAlpha= GetAttribute=s GetBoundsRect= GetChildren= GetClampRectInsets= GetDontSavePosition= GetEffectiveAlpha= GetEffectiveScale= GetEffectivelyFlattensRenderLayers= GetFlattensRenderLayers= GetFrameLevel= GetFrameStrata= GetHighestFrameLevel=b? GetHitRectInsets= GetHyperlinksEnabled= GetID= GetNumChildren= GetNumRegions= GetPropagateKeyboardInput= GetRaisedFrameLevel= GetRegions= GetResizeBounds= GetScale= GetWindow= HasAlphaGradient= HasFixedFrameLevel= HasFixedFrameStrata= Hide: InterceptStartDrag=a IsClampedToScreen= IsDrawLayerEnabled=D IsEventRegistered=s IsFrameBuffer= IsGamePadButtonEnabled= IsGamePadStickEnabled= IsHighlightLocked= IsIgnoringChildrenForBounds= IsIgnoringParentAlpha= IsIgnoringParentScale= IsKeyboardEnabled= IsMovable= IsObjectLoaded= IsResizable= IsShown= IsToplevel= IsUserPlaced= IsUsingParentLevel= IsVisible= LockHighlight: Lower: Raise: RegisterAllEvents: RegisterEvent=s RegisterEventCallback=sa RegisterForDrag:a* RegisterUnitEvent=sa* RegisterUnitEventCallback=saa* RotateTextures:nn?n? SetAlpha:n SetAlphaFromBoolean:bn?n? SetAlphaGradient:na SetAttribute:ss SetAttributeNoHandler:ss SetClampRectInsets:nnnn SetClampedToScreen:b SetClipsChildren:b SetDontSavePosition:b SetDrawLayerEnabled:Db? SetFixedFrameLevel:b SetFixedFrameStrata:b SetFlattensRenderLayers:b SetFrameLevel:n SetFrameStrata:F SetHighlightLocked:b SetHitRectInsets:nnnn SetHyperlinkPropagateToParent:b SetHyperlinksEnabled:b? SetID:n SetIgnoreParentAlpha:b SetIgnoreParentScale:b SetIgnoringChildrenForBounds:b SetIsFrameBuffer:b SetMovable:b SetPropagateKeyboardInput:b SetResizable:b SetResizeBounds:nnn?n? SetScale:n SetShown:b? SetToplevel:b SetUserPlaced:b SetUsingParentLevel:b SetWindow:a? Show: StartMoving:b? StartSizing:P?b? StopMovingOrSizing: UnlockHighlight: UnregisterAllEvents: UnregisterEvent=s]],
        modern = [[AddRoleset:s CreateVectorGraphics=s?D?s?n? GetOnUpdateMode= GetRolesetNames= IsRolesetFiltered= RemoveRoleset:s ResizeToBoundsRect: SetOnUpdateMode:a SetRolesets:s?]],
    },
    SimpleButtonAPI = { [[ClearDisabledTexture: ClearHighlightTexture: ClearNormalTexture: ClearPushedTexture: Click:s?b? Disable: Enable: GetButtonState= GetDisabledFontObject= GetDisabledTexture= GetFontString= GetHighlightFontObject= GetHighlightTexture= GetMotionScriptsWhileDisabled= GetNormalFontObject= GetNormalTexture= GetPushedTextOffset= GetPushedTexture= GetText= GetTextHeight= GetTextWidth= IsEnabled= RegisterForClicks:a* RegisterForMouse:a* SetButtonState:ab? SetDisabledAtlas:a SetDisabledFontObject:a SetDisabledTexture:x SetEnabled:b? SetFontString:a SetFormattedText:s SetHighlightAtlas:aB? SetHighlightFontObject:a SetHighlightTexture:xB? SetMotionScriptsWhileDisabled:b SetNormalAtlas:a SetNormalFontObject:a SetNormalTexture:x SetPushedAtlas:a SetPushedTextOffset:nn SetPushedTexture:x SetText:s?]],
    },
    SimpleEditBoxAPI = { [[AddHistoryLine:s ClearFocus: ClearHighlightText: ClearHistory: Disable: Enable: GetAltArrowKeyMode= GetBlinkSpeed= GetCursorPosition= GetDisplayText= GetFont= GetFontObject= GetHighlightColor= GetHistoryLines= GetIndentedWordWrap= GetInputLanguage= GetJustifyH= GetJustifyV= GetMaxBytes= GetMaxLetters= GetNumLetters= GetNumLines= GetNumber= GetShadowColor= GetShadowOffset= GetSpacing= GetText= GetTextColor= GetTextInsets= GetUTF8CursorPosition= GetVisibleTextByteLimit= HasFocus= HasText= HighlightText:n?n? Insert:s IsAlphabeticOnly= IsAutoFocus= IsCountInvisibleLetters= IsEnabled= IsInIMECompositionMode= IsMultiLine= IsNumeric= IsNumericFullRange= IsPassword= IsSecureText= ResetInputMode: SetAlphabeticOnly:b? SetAltArrowKeyMode:b? SetAutoFocus:b? SetBlinkSpeed:n SetCountInvisibleLetters:b? SetCursorPosition:n SetEnabled:b? SetFocus: SetFont=sna SetFontObject:a SetHighlightColor:nnnn? SetHistoryLines:n SetIndentedWordWrap:b? SetJustifyH:H SetJustifyV:V SetMaxBytes:n SetMaxLetters:n SetMultiLine:b? SetNumber:n SetNumeric:b? SetNumericFullRange:b? SetPassword:b? SetSecureText:b? SetSecurityDisablePaste: SetSecurityDisableSetText: SetShadowColor:nnnn? SetShadowOffset:nn SetSpacing:n SetText:s SetTextColor:nnnn? SetTextInsets:nnnn SetVisibleTextByteLimit:n ToggleInputLanguage:]],
    },
    SimpleStatusBarAPI = { [[GetFillStyle= GetInterpolatedValue= GetMinMaxValues= GetOrientation= GetReverseFill= GetRotatesTexture= GetStatusBarColor= GetStatusBarDesaturation= GetStatusBarTexture= GetTimerDuration= GetValue= IsInterpolating= IsStatusBarDesaturated= SetColorFill:nnnn? SetFillStyle:a SetMinMaxValues:nna? SetOrientation:O SetReverseFill:b SetRotatesTexture:b SetStatusBarColor:nnnn? SetStatusBarDesaturated:b? SetStatusBarDesaturation:n SetStatusBarTexture=x SetTimerDuration:aa?a? SetToTargetValue: SetValue:na?]],
        modern = [[GetRenderMode= SetRenderMode:a]],
    },
    SimpleModelAPI = { [[AdvanceTime: ClearFog: ClearModel: ClearTransform: GetCameraDistance= GetCameraFacing= GetCameraPosition= GetCameraRoll= GetCameraTarget= GetDesaturation= GetFacing= GetFogColor= GetFogFar= GetFogNear= GetLight= GetModelAlpha= GetModelDrawLayer= GetModelFileID= GetModelScale= GetPaused= GetPitch= GetPosition= GetRoll= GetShadowEffect= GetViewInsets= GetViewTranslation= GetWorldScale= HasAttachmentPoints= HasCustomCamera= IsUsingModelCenterToTransform= MakeCurrentCameraCustom: ReplaceIconTexture:x SetCamera:n SetCameraDistance:n SetCameraFacing:n SetCameraPosition:nnn SetCameraRoll:n SetCameraTarget:nnn SetCustomCamera:n SetDesaturation:n SetFacing:n SetFogColor:nnnn? SetFogFar:n SetFogNear:n SetGlow:n SetGradientMask:nnnn SetLight:ba SetModel:xb? SetModelAlpha:n SetModelDrawLayer:D SetModelScale:n SetParticlesEnabled:b SetPaused:b SetPitch:n SetPosition:nnn SetRoll:n SetSequence:n SetSequenceTime:nn SetShadowEffect:n SetTransform:a?a?n? SetUseGBuffer:b SetViewInsets:nnnn SetViewTranslation:nn TransformCameraSpaceToModelSpace=a UseModelCenterToTransform:b]],
    },
    FrameAPICharacterModelBase = { [[ApplySpellVisualKit:nb? CanSetUnit:a FreezeAnimation:nnn GetDisplayInfo= GetDoBlend= GetKeepModelOnHide= HasAnimation=n PlayAnimKit:nb? RefreshCamera: RefreshUnit: SetAnimation:nn? SetBarberShopAlternateForm: SetCamDistanceScale:n SetCreature:nn? SetDisplayInfo:nn? SetDoBlend:b? SetItem:nn?n? SetItemAppearance:nn?a? SetKeepModelOnHide:b SetPortraitZoom:n SetRotation:nb? StopAnimKit: ZeroCachedCenterXY:]],
        modern = [[SetUnit=ab?b?]],
        classic = [[SetUnit=ab?]],
    },
    MinimapFrameAPI = { [[GetPingPosition= GetZoom= GetZoomLevels= PingLocation:nn SetMaskTexture:x SetZoom:n UpdateBlips:]],
        modern = [[SetArchBlobInsideAlpha:n SetArchBlobInsideTexture:x SetArchBlobOutsideAlpha:n SetArchBlobOutsideTexture:x SetArchBlobRingAlpha:n SetArchBlobRingScalar:n SetArchBlobRingTexture:x SetIconScale:n SetQuestBlobInsideAlpha:n SetQuestBlobInsideTexture:x SetQuestBlobOutsideAlpha:n SetQuestBlobOutsideTexture:x SetQuestBlobRingAlpha:n SetQuestBlobRingScalar:n SetQuestBlobRingTexture:x SetTaskBlobInsideAlpha:n SetTaskBlobInsideTexture:x SetTaskBlobOutsideAlpha:n SetTaskBlobOutsideTexture:x SetTaskBlobRingAlpha:n SetTaskBlobRingScalar:n SetTaskBlobRingTexture:x SetUsingSoftCursor:b]],
        classic = [[SetBlipTexture:x SetCorpsePOIArrowTexture:x SetIconTexture:x SetPOIArrowTexture:x SetPlayerTexture:x SetStaticPOIArrowTexture:x]],
        forever = [[UpdateMouseoverAtPoint:nn]],
    },
    FrameAPITooltip = { [[GetLeftLine=n GetMinimumWidth= GetRightLine=n SetMinimumWidth:nb? SetText:snnnn?b?]],
        modern = [[AddFontStrings:aa ClearPadding: GetPadding= SetPadding:nnn?n?]],
    },
    SimpleAnimGroupAPI = { [[CreateAnimation=s?s?s? Finish: GetAnimationSpeedMultiplier= GetAnimations= GetDuration= GetElapsed= GetLoopState= GetLooping= GetProgress= HasScript=s IsDone= IsPaused= IsPendingFinish= IsPlaying= IsReverse= IsSetToFinalAlpha= Pause: Play:b?n? RemoveAnimations: Restart:b?n? SetAnimationSpeedMultiplier:n SetLooping:L SetPlaying:b SetScript:sf? SetToFinalAlpha:b Stop:]],
        modern = [[GetScript=sa? HookScript=sfa?]],
        classic = [[GetScript=sn? HookScript:sfn?]],
    },
    SimpleAnimAPI = { [[GetDuration= GetElapsed= GetEndDelay= GetOrder= GetProgress= GetRegionParent= GetSmoothProgress= GetSmoothing= GetStartDelay= GetTarget= HasScript=s IsDelaying= IsDone= IsPaused= IsPlaying= IsStopped= Pause: Play: Restart: SetChildKey=s SetDuration:nb? SetEndDelay:nb? SetOrder:n SetParent:an? SetPlaying:b SetScript:sf? SetSmoothProgress:n SetSmoothing:a SetStartDelay:nb? SetTarget=a SetTargetKey=s SetTargetName=s SetTargetParent= Stop:]],
        modern = [[GetScript=sa? HookScript=sfa?]],
        classic = [[GetScript=sn? HookScript:sfn?]],
    },
    SimpleAnimAlphaAPI = { [[GetFromAlpha= GetToAlpha= SetFromAlpha:n SetToAlpha:n]],
    },
}
-- GameTooltip's own methods are not in the generated docs. These are used by
-- Blizzard_GameTooltip on every client.
WIDGET_API.GameTooltip = { [[SetOwner:asn?n? AddLine:sn?n?n?b? AddDoubleLine:ssn?n?n?n?n?n? ClearLines: NumLines=]] }

local REGION = "SimpleFrameScriptObjectAPI SimpleObjectAPI SimpleScriptRegionAPI SimpleScriptRegionResizingAPI SimpleAnimatableObjectAPI SimpleRegionAPI "
local FRAME = REGION .. "SimpleFrameAPI "
local CLASS_APIS = {
    Texture = REGION .. "SimpleTextureBaseAPI SimpleTextureAPI",
    MaskTexture = REGION .. "SimpleTextureBaseAPI",
    FontString = REGION .. "SimpleFontStringAPI",
    Font = "SimpleFrameScriptObjectAPI SimpleFontAPI",
    Frame = FRAME,
    Button = FRAME .. "SimpleButtonAPI",
    EditBox = FRAME .. "SimpleEditBoxAPI",
    StatusBar = FRAME .. "SimpleStatusBarAPI",
    PlayerModel = FRAME .. "SimpleModelAPI FrameAPICharacterModelBase",
    Minimap = FRAME .. "MinimapFrameAPI",
    GameTooltip = FRAME .. "FrameAPITooltip GameTooltip",
    AnimationGroup = "SimpleFrameScriptObjectAPI SimpleObjectAPI SimpleAnimGroupAPI",
    Animation = "SimpleFrameScriptObjectAPI SimpleObjectAPI SimpleAnimAPI SimpleAnimAlphaAPI",
}

local function set(text)
    local out = {}
    for word in text:gmatch("%S+") do out[word] = true end
    return out
end
local ENUMS = {
    P = set("TOPLEFT TOP TOPRIGHT LEFT CENTER RIGHT BOTTOMLEFT BOTTOM BOTTOMRIGHT"),
    D = set("BACKGROUND BORDER ARTWORK OVERLAY HIGHLIGHT"),
    F = set("BACKGROUND LOW MEDIUM HIGH DIALOG FULLSCREEN FULLSCREEN_DIALOG TOOLTIP"),
    B = set("DISABLE BLEND ALPHAKEY ADD MOD"),
    H = set("LEFT CENTER RIGHT"),
    V = set("TOP MIDDLE BOTTOM"),
    O = set("HORIZONTAL VERTICAL"),
    L = set("NONE REPEAT BOUNCE"),
}
local SCRIPTS = {
    Frame = set("OnLoad OnShow OnHide OnUpdate OnEvent OnEnter OnLeave OnMouseDown OnMouseUp OnMouseWheel OnDragStart OnDragStop OnReceiveDrag OnKeyDown OnKeyUp OnChar OnSizeChanged OnAttributeChanged"),
    Button = set("OnClick OnDoubleClick PreClick PostClick OnEnable OnDisable"),
    EditBox = set("OnTextChanged OnTextSet OnEnterPressed OnEscapePressed OnTabPressed OnSpacePressed OnEditFocusGained OnEditFocusLost OnCursorChanged OnEnable OnDisable"),
    StatusBar = set("OnValueChanged OnMinMaxChanged"),
    PlayerModel = set("OnModelLoaded OnAnimFinished OnAnimStarted"),
}
-- Methods other clients had, which the addon reads only to detect support.
local PROBED_METHODS = set("SetGradientAlpha SetMotionScriptsWhileDisabled")
-- Globals the UI files read only to detect support or another addon.
local PROBED_GLOBALS = set("GetMinimapShape CUSTOM_CLASS_COLORS")

---------------------------------------------------------------------
-- Client profiles
---------------------------------------------------------------------
local VANILLA = "WARRIOR PALADIN HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID"
local COLORS_ALL = VANILLA .. " DEATHKNIGHT MONK DEMONHUNTER EVOKER"
local FLAVORS = {
    { id = "live", family = "modern", locale = "enUS", minimap = 198, classes = COLORS_ALL, colors = COLORS_ALL, gold = 1e11, width = 2389, height = 1000 },
    { id = "classic", family = "classic", locale = "enUS", minimap = 140, classes = VANILLA .. " DEATHKNIGHT MONK", colors = COLORS_ALL, gold = 1e10, width = 1365, height = 768 },
    { id = "classic_titan", family = "classic", locale = "zhCN", minimap = 140, classes = VANILLA .. " DEATHKNIGHT", colors = COLORS_ALL, gold = 1e10, width = 1365, height = 768 },
    { id = "classic_anniversary", family = "classic", locale = "enUS", minimap = 140, classes = VANILLA, colors = COLORS_ALL, gold = 1e9, width = 1365, height = 768 },
    { id = "classic_era", family = "classic", locale = "enUS", minimap = 140, classes = VANILLA, colors = VANILLA .. " DEATHKNIGHT MONK DEMONHUNTER", gold = 1e8, width = 1024, height = 768 },
    { id = "forever", family = "modern", locale = "enUS", minimap = 198, classes = VANILLA, colors = COLORS_ALL, gold = 1e8, width = 1365, height = 768, spaced = true },
}

local function read(path)
    local file = assert(io.open(path, "r"))
    local text = file:read("*a")
    file:close()
    return text
end
local FILES = {}
for name in read("GambleMate.toc"):gmatch("[^\r\n]+") do
    if name:match("^[%w_]+%.lua$") then FILES[#FILES + 1] = name end
end

-- The game rejects %d values outside 32 bits. Desktop Lua hides that, so check.
local rawFormat = string.format
local formatFailure
string.format = function(fmt, ...)
    local args, index = { ... }, 0
    for conversion in tostring(fmt):gsub("%%%%", ""):gmatch("%%[%-+ #0-9.]*(%a)") do
        index = index + 1
        local value = tonumber(args[index])
        if (conversion == "d" or conversion == "i") and value and math.abs(value) >= 2147483648 then
            formatFailure = "%d overflow for " .. tostring(value) .. " in " .. tostring(fmt)
            error(formatFailure, 2)
        end
    end
    return rawFormat(fmt, ...)
end

---------------------------------------------------------------------
-- Strict widgets
---------------------------------------------------------------------
local STATE = {} -- private key, so addon fields can never collide with it
local Sim        -- the client being simulated
local failures

local function fail(message, level)
    local where = debug.traceback("", (level or 1) + 1):gsub("\n%s*%[C%][^\n]*", "")
    failures[#failures + 1] = message .. where
    error(message, 0)
end

local function describe(value)
    return type(value) == "string" and rawFormat("%q", value) or tostring(value)
end

local CHECK = {
    n = function(v) v = tonumber(v); return v and v - v == 0 end, -- false for NaN and infinity
    b = function(v) return type(v) == "boolean" end,
    s = function(v) return type(v) == "string" or type(v) == "number" end,
    x = function(v) return type(v) == "string" or (type(v) == "number" and v > 0 and v == math.floor(v)) end,
    f = function(v) return type(v) == "function" end,
    c = function(v) return type(v) == "table" and type(v.GetRGBA) == "function" end,
    a = function(v) return v ~= nil end,
}
for code, values in pairs(ENUMS) do
    CHECK[code] = function(v) return type(v) == "string" and values[v:upper()] end
end

local function parseSpec(into, text)
    for name, kind, args in (text or ""):gmatch("(%w+)([:=])(%S*)") do
        local list, repeatLast = {}, false
        for code, mark in args:gmatch("(%a)([?*]?)") do
            list[#list + 1] = { code = code, check = assert(CHECK[code], code), optional = mark ~= "" }
            if mark == "*" then repeatLast = true end
        end
        into[name] = { args = list, returns = kind == "=", varargs = repeatLast }
    end
end

local function isObject(value) return type(value) == "table" and rawget(value, STATE) ~= nil end
local function isA(value, class) return isObject(value) and value[STATE].class == class end

local Custom = {} -- methods with several documented or legacy argument forms
local Impl = {}   -- behaviour the addon depends on

local function checkArgs(class, name, spec, ...)
    local count = select("#", ...)
    local args = spec.args
    if count > #args and not spec.varargs then
        fail(rawFormat("%s:%s takes %d arguments, got %d", class, name, #args, count), 3)
    end
    local v1, v2, v3, v4 = ...
    for i = 1, #args do
        local arg, value = args[i], nil
        if i == 1 then value = v1 elseif i == 2 then value = v2 elseif i == 3 then value = v3 elseif i == 4 then value = v4
        else value = (select(i, ...)) end
        if value == nil then
            if not arg.optional then fail(rawFormat("%s:%s argument %d is required", class, name, i), 3) end
        elseif not arg.check(value) then
            fail(rawFormat("%s:%s argument %d (%s) rejects %s", class, name, i, arg.code, describe(value)), 3)
        end
    end
end

local function buildClass(family, flavor, class)
    local specs, methods = {}, {}
    for api in CLASS_APIS[class]:gmatch("%S+") do
        local source = assert(WIDGET_API[api], api)
        parseSpec(specs, source[1])
        parseSpec(specs, source[family])
        parseSpec(specs, source[flavor])
    end
    for name, spec in pairs(specs) do
        methods[name] = function(self, ...)
            if not isObject(self) then fail(class .. ":" .. name .. " called without a widget", 2) end
            Sim.calls = Sim.calls + 1
            local custom = Custom[name]
            if custom then
                local problem = custom(self, ...)
                if problem then fail(class .. ":" .. name .. " " .. problem, 2) end
            else
                checkArgs(class, name, spec, ...)
            end
            local run = Impl[class .. "." .. name] or Impl[name]
            if run then return run(self, self[STATE], ...) end
            if spec.returns then fail(class .. ":" .. name .. " returns a value the mock does not model", 2) end
        end
    end
    return {
        methods = methods,
        meta = { __index = function(_, key)
            local method = methods[key]
            if method then return method end
            if type(key) == "string" and key:match("^%u%l") and not PROBED_METHODS[key] then
                fail(class .. " has no method " .. key .. " on " .. flavor, 2)
            end
        end },
    }
end

local function newObject(class, parent, name)
    local built = Sim.classes[class]
    if not built then
        built = buildClass(Sim.flavor.family, Sim.flavor.id, class)
        Sim.classes[class] = built
    end
    local object = { [STATE] = {
        class = class, parent = parent, name = name, shown = true, alpha = 1, scale = 1,
        points = {}, children = {}, regions = {}, scripts = {}, hooks = {}, events = {},
    } }
    return setmetatable(object, built.meta)
end

local isVisible
function isVisible(object)
    while object do
        local s = object[STATE]
        if not s.shown then return false end
        object = s.parent
    end
    return true
end

local function runScript(object, script, ...)
    local s = object[STATE]
    if s.scripts[script] then s.scripts[script](object, ...) end
    for _, hook in ipairs(s.hooks[script] or {}) do hook(object, ...) end
end

---------------------------------------------------------------------
-- Layout: enough of the anchor solver for sizes, centres and overflow checks
---------------------------------------------------------------------
local function effectiveScale(object)
    local scale = 1
    while object do
        scale = scale * object[STATE].scale
        object = object[STATE].parent
    end
    return scale
end

local NARROW, WIDE = set("i l j t f r I . , : ; ' ! ( ) [ ] / |"), set("M W m w % @")
local function charWidth(c, digit)
    if #c >= 3 and c:byte() >= 0xE3 then return 1 end
    if NARROW[c] or c == " " then return digit * 0.55 end
    if WIDE[c] then return digit * 1.6 end
    if c:match("%u") then return digit * 1.25 end
    return digit
end
-- Digits are 0.456 em in Arial Narrow and about 0.56 em in Friz Quadrata.
local function lineWidth(line, size, digit)
    local icons = 0
    line = line:gsub("|T.-:?(%d*)[^|]-|t", function() icons = icons + size; return "" end)
    line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local total = 0
    for c in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do total = total + charWidth(c, digit) end
    return total * size + icons
end
local function fontOf(s)
    local font = s.font
    while font and not font.path and font.object do font = font.object[STATE].font end
    return font
end
local function textSize(s)
    local font = fontOf(s)
    if not s.text or s.text == "" then return 0, 0 end
    if not font or not font.path then fail("FontString text shown without a font", 3) end
    local digit = font.path:upper():match("ARIALN") and 0.456 or 0.56
    local width, lines = 0, 0
    for line in (s.text .. "\n"):gmatch("(.-)\n") do
        width, lines = math.max(width, lineWidth(line, font.size, digit)), lines + 1
    end
    return width, lines * font.size * 1.2
end

local ANCHOR = {
    TOPLEFT = { 0, 1 }, TOP = { 0.5, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { 0, 0.5 }, CENTER = { 0.5, 0.5 },
    RIGHT = { 1, 0.5 }, BOTTOMLEFT = { 0, 0 }, BOTTOM = { 0.5, 0 }, BOTTOMRIGHT = { 1, 0 },
}
local rect
-- One axis: positions of the 0, 0.5 and 1 edges fixed by anchors, plus a size.
local function solveAxis(fixed, size)
    local lo, mid, hi = fixed[0], fixed[0.5], fixed[1]
    if lo and hi then return lo, hi end
    if lo and mid then return lo, 2 * mid - lo end
    if hi and mid then return 2 * mid - hi, hi end
    if lo then return lo, lo + size end
    if hi then return hi - size, hi end
    if mid then return mid - size / 2, mid + size / 2 end
end
function rect(object)
    local s = object[STATE]
    if s.rectVersion == Sim.layout then return s.l, s.b, s.r, s.t end
    if object == Sim.UIParent then return 0, 0, s.w * s.scale, s.h * s.scale end
    if s.solving then fail((s.name or s.class) .. " is anchored to itself", 2) end
    s.solving = true
    local scale = effectiveScale(object)
    local w, h = s.w or 0, s.h or 0
    if s.class == "FontString" then
        local tw, th = textSize(s)
        if w == 0 then w = tw end
        if h == 0 then h = th end
    end
    local xs, ys = {}, {}
    for point, p in pairs(s.points) do
        local l, b, r, t = rect(p.to or Sim.UIParent)
        if l then
            local from, at = ANCHOR[p.at], ANCHOR[point]
            xs[at[1]] = l + (r - l) * from[1] + p.x * scale
            ys[at[2]] = b + (t - b) * from[2] + p.y * scale
        end
    end
    s.l, s.r = solveAxis(xs, w * scale)
    s.b, s.t = solveAxis(ys, h * scale)
    if not s.l or not s.b then s.l, s.r, s.b, s.t = nil, nil, nil, nil end
    s.solving, s.rectVersion = nil, Sim.layout
    return s.l, s.b, s.r, s.t
end
local function sizeOf(object)
    local l, b, r, t = rect(object)
    local s = object[STATE]
    if not l then return s.w or 0, s.h or 0 end
    local scale = effectiveScale(object)
    return (r - l) / scale, (t - b) / scale
end
local function moved() Sim.layout = Sim.layout + 1 end

---------------------------------------------------------------------
-- Widget behaviour
---------------------------------------------------------------------
function Custom.SetPoint(self, point, a, b, c, d)
    if not CHECK.P(point) then return "rejects anchor " .. describe(point) end
    if a == nil and (b ~= nil or c ~= nil) and type(b) ~= "string" then return "has a nil relative frame" end
    local x, y = c, d
    if type(a) == "number" then x, y = a, b
    elseif type(b) == "number" then x, y = b, c
    elseif b ~= nil and not CHECK.P(b) then return "rejects anchor " .. describe(b) end
    if type(a) == "string" and not Sim.env[a] then return "names unknown frame " .. a end
    if type(a) == "table" and not isObject(a) then return "is relative to a plain table" end
    if a == self then return "is relative to itself" end
    if (x ~= nil and not CHECK.n(x)) or (y ~= nil and not CHECK.n(y)) then
        return "rejects offsets " .. describe(x) .. ", " .. describe(y)
    end
end
function Custom.SetAllPoints(_, to)
    if to ~= nil and to ~= true and not isObject(to) then return "needs a widget" end
end
function Custom.SetTexture(_, asset, ...)
    if asset ~= nil and not CHECK.x(asset) then return "rejects " .. describe(asset) end
    if type(asset) == "string" and asset:find("%.%.") then return "rejects " .. asset end
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        if v ~= nil and type(v) ~= "string" then return "rejects wrap or filter " .. describe(v) end
    end
end
function Custom.SetTexCoord(_, ...)
    local count = select("#", ...)
    if count ~= 4 and count ~= 8 then return "needs 4 or 8 numbers, got " .. count end
    for i = 1, count do
        if not CHECK.n((select(i, ...))) then return "rejects " .. describe((select(i, ...))) end
    end
end
function Custom.SetFontObject(_, font)
    if not isA(font, "Font") then return "needs a font object, got " .. describe(font) end
end
Custom.CopyFontObject = Custom.SetFontObject
function Custom.SetFont(_, path, size, flags)
    if type(path) ~= "string" then return "needs a font path" end
    if not CHECK.n(size) or size <= 0 then return "rejects size " .. describe(size) end
    if type(flags) ~= "string" then return "needs a flags string on this client" end
end
function Custom.SetParent(_, parent)
    if parent ~= nil and not isObject(parent) then return "needs a widget" end
end
Custom.AddMaskTexture = function(_, mask)
    if not isA(mask, "MaskTexture") then return "needs a MaskTexture" end
end

local function set2(name) return function(_, s, v) s[name] = v end end
local function get(name, default)
    return function(_, s)
        if s[name] == nil then return default end
        return s[name]
    end
end

function Impl.SetPoint(self, s, point, a, b, c, d)
    local to, at, x, y = a, b, c, d
    if type(a) == "number" then to, at, x, y = nil, nil, a, b
    elseif type(b) == "number" then at, x, y = nil, b, c end
    if type(to) == "string" then to = Sim.env[to] end
    point = point:upper()
    s.points[point] = { to = to or s.parent, at = (at or point):upper(), x = x or 0, y = y or 0 }
    s.lastPoint = point
    moved()
end
function Impl.SetAllPoints(self, s, to)
    to = isObject(to) and to or s.parent
    s.points = { TOPLEFT = { to = to, at = "TOPLEFT", x = 0, y = 0 }, BOTTOMRIGHT = { to = to, at = "BOTTOMRIGHT", x = 0, y = 0 } }
    moved()
end
function Impl.ClearAllPoints(_, s) s.points = {}; moved() end
function Impl.GetPoint(_, s, index)
    if index and index > 1 then return end
    local point, p = next(s.points)
    if point then return point, p.to, p.at, p.x, p.y end
end
function Impl.SetSize(_, s, w, h) s.w, s.h = w, h; moved() end
function Impl.SetWidth(_, s, w) s.w = w; moved() end
function Impl.SetHeight(_, s, h) s.h = h; moved() end
function Impl.GetWidth(self) return (sizeOf(self)) end
function Impl.GetHeight(self) return select(2, sizeOf(self)) end
function Impl.GetSize(self) return sizeOf(self) end
function Impl.GetCenter(self)
    local l, b, r, t = rect(self)
    local scale = effectiveScale(self)
    if l then return (l + r) / 2 / scale, (b + t) / 2 / scale end
end
function Impl.GetEffectiveScale(self) return effectiveScale(self) end
function Impl.SetScale(_, s, scale)
    if scale <= 0 then fail("SetScale needs a positive scale", 3) end
    s.scale = scale
    moved()
end
Impl.GetScale = get("scale")
Impl.GetParent = get("parent")
Impl.GetName = get("name")
Impl.GetObjectType = get("class")

local function visibilityChanged(object, script)
    local s = object[STATE]
    runScript(object, script)
    for _, child in ipairs(s.children) do
        if child[STATE].shown then visibilityChanged(child, script) end
    end
end
function Impl.Show(self, s)
    if s.shown then return end
    s.shown = true
    if s.scripts and isVisible(self) then visibilityChanged(self, "OnShow") end
end
function Impl.Hide(self, s)
    if not s.shown then return end
    local was = isVisible(self)
    s.shown = false
    if was then visibilityChanged(self, "OnHide") end
    if s.class == "EditBox" and Sim.focus == self then self:ClearFocus() end
end
function Impl.SetShown(self, s, shown) if shown then Impl.Show(self, s) else Impl.Hide(self, s) end end
Impl.IsShown = get("shown")
Impl.IsVisible = isVisible
function Impl.SetAlpha(_, s, alpha)
    if alpha < 0 or alpha > 1 then alpha = math.max(0, math.min(1, alpha)) end
    s.alpha = alpha
end
Impl.GetAlpha = get("alpha")

local function checkScript(self, s, script)
    local allowed = SCRIPTS[s.class]
    if s.class == "AnimationGroup" or s.class == "Animation" then
        if script == "OnFinished" or script == "OnPlay" or script == "OnStop" or script == "OnUpdate" or script == "OnLoop" then return end
    elseif s.scripts and (SCRIPTS.Frame[script] or (allowed and allowed[script])) then
        return
    end
    fail(s.class .. " does not support script " .. script, 3)
end
function Impl.SetScript(self, s, script, handler)
    checkScript(self, s, script)
    s.scripts[script] = handler
    if script == "OnUpdate" and not s.updates then
        s.updates = true
        table.insert(Sim.updating, self)
    end
end
function Impl.HookScript(self, s, script, handler)
    checkScript(self, s, script)
    s.hooks[script] = s.hooks[script] or {}
    table.insert(s.hooks[script], handler)
    if Sim.flavor.family == "modern" then return true end
end
function Impl.GetScript(_, s, script) return s.scripts[script] end

-- Events the UI files may use. Every client documents these.
local EVENTS = set([[DISPLAY_SIZE_CHANGED UI_SCALE_CHANGED PLAYER_REGEN_DISABLED PLAYER_REGEN_ENABLED PLAYER_LOGIN
    GROUP_ROSTER_UPDATE]])
function Impl.RegisterEvent(self, s, event)
    if debug.getinfo(3, "S").source:match("^@UI_") and not EVENTS[event] then fail("unknown event " .. event, 3) end
    s.events[event] = true
    if not s.listens then
        s.listens = true
        table.insert(Sim.listeners, self)
    end
    return true
end
function Impl.UnregisterEvent(_, s, event) s.events[event] = nil; return true end

local function level(value) if value < 0 or value > 10000 then fail("frame level " .. value .. " is out of range", 4) end end
function Impl.SetFrameLevel(_, s, value) level(value); s.level = value end
function Impl.GetFrameLevel(_, s)
    if s.level then return s.level end
    return s.parent and s.parent:GetFrameLevel() + 1 or 0
end
Impl.SetFrameStrata = set2("strata")
Impl.SetClampedToScreen = set2("clamped")
Impl.SetClipsChildren = set2("clips")
Impl.SetMovable = set2("movable")
Impl.EnableMouse = set2("mouse")
Impl.EnableMouseWheel = set2("wheel")
Impl.EnableKeyboard = set2("keyboard")
function Impl.StartMoving(_, s) if not s.movable then fail("StartMoving on a frame that is not movable", 3) end end
function Impl.SetPropagateKeyboardInput()
    if Sim.combat then fail("SetPropagateKeyboardInput is blocked in combat", 3) end
end

local function region(class)
    return function(self, _, name, layer, template, sublevel)
        if template ~= nil then fail(class .. " template " .. describe(template) .. " is not used by this addon", 3) end
        if sublevel and (sublevel < -8 or sublevel > 7) then fail("draw sublevel " .. sublevel .. " is outside -8..7", 3) end
        local object = newObject(class, self, name)
        if class == "MaskTexture" or class == "Texture" then object[STATE].layer = layer end
        table.insert(self[STATE].regions, object)
        if name then Sim.env[name] = object end
        return object
    end
end
Impl.CreateTexture, Impl.CreateMaskTexture = region("Texture"), region("MaskTexture")
Impl.CreateFontString = region("FontString")
function Impl.SetDrawLayer(_, _, _, sublevel)
    if sublevel and (sublevel < -8 or sublevel > 7) then fail("draw sublevel " .. sublevel .. " is outside -8..7", 3) end
end
function Impl.SetTexture(_, s, asset) s.texture = asset; return true end
Impl.GetTexture = get("texture")
Impl.AddMaskTexture = set2("mask")

-- Fonts and text
function Impl.SetFont(_, s, path, size) s.font = { path = path, size = size }; moved(); return true end
function Impl.SetFontObject(_, s, font) s.font = { object = font }; moved() end
Impl.CopyFontObject = Impl.SetFontObject
function Impl.GetFont(_, s)
    local font = fontOf(s)
    if font then return font.path, font.size, "" end
end
function Impl.SetText(_, s, text) s.text = text and tostring(text); moved() end
function Impl.GetText(_, s) return s.text end
function Impl.GetStringWidth(_, s)
    local width = textSize(s)
    if s.w and s.w > 0 then width = math.min(width, s.w) end
    return width
end
function Impl.GetUnboundedStringWidth(_, s) return (textSize(s)) end
function Impl.GetStringHeight(_, s) return select(2, textSize(s)) end
Impl.SetWordWrap, Impl.SetMaxLines, Impl.SetJustifyH = set2("wrap"), set2("maxLines"), set2("justifyH")

-- Buttons
function Impl.Enable(_, s) s.disabled = false end
function Impl.Disable(_, s) s.disabled = true end
function Impl.SetEnabled(_, s, on) s.disabled = not on end
function Impl.IsEnabled(_, s) return not s.disabled end
local CLICKS = set("LeftButtonUp LeftButtonDown RightButtonUp RightButtonDown MiddleButtonUp AnyUp AnyDown LeftButton RightButton")
local function clicks(_, _, ...)
    for i = 1, select("#", ...) do
        if not CLICKS[select(i, ...)] then fail("unknown mouse button " .. describe((select(i, ...))), 3) end
    end
end
Impl.RegisterForClicks, Impl.RegisterForDrag = clicks, clicks

-- Edit boxes. OnTextChanged runs on the next frame, as in the client.
Impl["EditBox.SetMaxLetters"] = set2("maxLetters")
Impl["EditBox.SetText"] = function(self, s, text)
    text = tostring(text)
    if s.maxLetters and s.maxLetters > 0 then text = text:sub(1, s.maxLetters) end
    s.text = text
    Sim.textChanged[self] = false
end
Impl["EditBox.GetText"] = get("text", "")
function Impl.SetFocus(self)
    if Sim.focus == self then return end
    if Sim.focus then Sim.focus:ClearFocus() end
    Sim.focus = self
    runScript(self, "OnEditFocusGained")
end
function Impl.ClearFocus(self)
    if Sim.focus ~= self then return end
    Sim.focus = nil
    runScript(self, "OnEditFocusLost")
end
function Impl.HasFocus(self) return Sim.focus == self end

-- Status bars
function Impl.SetMinMaxValues(_, s, low, high) if low > high then fail("status bar minimum exceeds maximum", 3) end s.low, s.high = low, high end
function Impl.SetValue(_, s, value) s.value = value end
function Impl.SetStatusBarTexture(_, s, texture) s.texture = texture; return true end

-- Models load on a later frame, or never when the client lacks the file.
local function startLoad(self, s, id)
    s.model = nil
    s.requested = id
    if Sim.modelsLoad then Sim.loading[self] = id else Sim.loading[self] = nil end
end
function Impl.ClearModel(self, s) s.model, s.requested, Sim.loading[self] = nil, nil, nil end
function Impl.SetDisplayInfo(self, s, id)
    if id <= 0 then fail("SetDisplayInfo needs a display ID", 3) end
    startLoad(self, s, id)
end
function Impl.SetModel(self, s, id) startLoad(self, s, id) end
function Impl.SetUnit(self, s, unit)
    if Sim.unitModels == "error" then error("unit identity is restricted", 0) end
    if not Sim.modelsLoad then s.model = nil; return false end
    startLoad(self, s, unit)
    return true
end
function Impl.GetModelFileID(_, s) return s.model and 1 or nil end
function Impl.GetDisplayInfo(_, s) return s.requested and tonumber(s.requested) or 0 end
function Impl.SetCamDistanceScale(_, _, value) if value <= 0 then fail("SetCamDistanceScale needs a positive value", 3) end end

-- Animations
function Impl.CreateAnimationGroup(self, _, name)
    local group = newObject("AnimationGroup", self, name)
    group[STATE].anims = {}
    return group
end
local ANIMATIONS = set("Alpha Translation Scale Rotation Path FlipBook")
function Impl.CreateAnimation(self, s, kind)
    if not ANIMATIONS[kind or ""] then fail("unknown animation type " .. describe(kind), 3) end
    if kind ~= "Alpha" then fail("animation type " .. kind .. " is not modelled", 3) end
    local anim = newObject("Animation", self)
    table.insert(s.anims, anim)
    return anim
end
function Impl.SetDuration(_, s, duration) if duration < 0 then fail("negative animation duration", 3) end s.duration = duration end
Impl.SetLooping = set2("looping")
function Impl.Play(self, s)
    s.elapsed = 0
    Sim.playing[self] = true
end
function Impl.Stop(self) Sim.playing[self] = nil end
function Impl.IsPlaying(self) return Sim.playing[self] == true end

-- Tooltip
local TOOLTIP_ANCHORS = set("ANCHOR_TOP ANCHOR_RIGHT ANCHOR_BOTTOM ANCHOR_LEFT ANCHOR_TOPRIGHT ANCHOR_BOTTOMRIGHT ANCHOR_TOPLEFT ANCHOR_BOTTOMLEFT ANCHOR_CURSOR ANCHOR_CURSOR_RIGHT ANCHOR_PRESERVE ANCHOR_NONE")
Impl["GameTooltip.SetOwner"] = function(_, s, owner, anchor)
    if not isObject(owner) then fail("GameTooltip:SetOwner needs a widget", 3) end
    if not TOOLTIP_ANCHORS[anchor] then fail("unknown tooltip anchor " .. describe(anchor), 3) end
    s.owner, s.lines = owner, {}
end
local function addLine(_, s, text, right)
    if not s.owner then fail("GameTooltip has no owner", 3) end
    table.insert(s.lines, text .. (type(right) == "string" and " " .. right or ""))
end
Impl["GameTooltip.AddLine"], Impl["GameTooltip.AddDoubleLine"] = addLine, addLine
Impl["GameTooltip.SetText"] = function(self, s, text) s.lines = {}; addLine(self, s, text) end
Impl["GameTooltip.ClearLines"] = function(_, s) s.lines = {} end
Impl["GameTooltip.NumLines"] = function(_, s) return #s.lines end

---------------------------------------------------------------------
-- Client environment
---------------------------------------------------------------------
local BASE = {}
for name in ([[assert error getfenv getmetatable ipairs loadstring math newproxy next pairs pcall print rawequal rawget
    rawset select setfenv setmetatable string table tonumber tostring type unpack xpcall]]):gmatch("%S+") do
    BASE[name] = _G[name]
end
local sources, patches = {}, {} -- patches replace a file for the self-check
for _, file in ipairs(FILES) do sources[file] = read(file) end
-- Retail and Forever can hand addons "secret" values that error on almost any use.
local SECRET = newproxy(true)
for _, event in ipairs({ "__index", "__newindex", "__call", "__concat", "__len", "__eq", "__lt", "__le", "__add", "__sub",
    "__mul", "__div", "__mod", "__unm", "__tostring" }) do
    getmetatable(SECRET)[event] = function() fail("used a secret value (" .. event .. ")", 2) end
end
local COLOR = { WARRIOR = { 0.78, 0.61, 0.43 }, EVOKER = { 0.2, 0.58, 0.5 } }
local me = "Tester"

local function newClient(flavor)
    local env = {}
    for name, value in pairs(BASE) do env[name] = value end
    env._G = env
    Sim = {
        flavor = flavor, env = env, classes = {}, layout = 1, calls = 0, clock = 1000, timers = {}, listeners = {},
        playing = {}, updating = {}, loading = {}, textChanged = {}, modelsLoad = true, unitModels = "ok", cursorX = 0, cursorY = 0,
        frames = {}, money = flavor.gold, party = {},
    }

    function env.CreateFrame(kind, name, parent, template)
        if not SCRIPTS[kind] then fail("CreateFrame cannot create " .. describe(kind), 2) end
        if template ~= nil then fail("CreateFrame template " .. describe(template) .. " is not known on every client", 2) end
        if parent ~= nil and not isObject(parent) then fail("CreateFrame parent is not a widget", 2) end
        local frame = newObject(kind, parent, name)
        if parent then table.insert(parent[STATE].children, frame) end
        table.insert(Sim.frames, frame)
        if name then env[name] = frame end
        return frame
    end
    function env.CreateFont(name)
        if type(name) ~= "string" then fail("CreateFont needs a name", 2) end
        local font = newObject("Font", nil, name)
        font[STATE].font, env[name] = {}, font
        return font
    end
    local fonts = { GameFontNormal = 12, GameFontNormalSmall = 10, GameFontNormalLarge = 16, GameFontNormalHuge = 20,
        GameFontHighlight = 12, GameFontHighlightSmall = 10, GameFontDisableSmall = 10 }
    env.STANDARD_TEXT_FONT = flavor.locale == "zhCN" and "Fonts\\ARKai_T.ttf" or "Fonts\\FRIZQT__.TTF"
    for name, size in pairs(fonts) do env.CreateFont(name):SetFont(env.STANDARD_TEXT_FONT, size, "") end
    function env.CreateColor(r, g, b, a)
        if not (CHECK.n(r) and CHECK.n(g) and CHECK.n(b)) then fail("CreateColor needs numbers", 2) end
        return { r = r, g = g, b = b, a = a or 1, GetRGBA = function(c) return c.r, c.g, c.b, c.a end }
    end

    env.UIParent = env.CreateFrame("Frame", "UIParent")
    Sim.UIParent = env.UIParent
    local ui = env.UIParent[STATE]
    ui.scale = flavor.scale or 1
    function Sim.resize(width, height, scale)
        ui.w, ui.h, ui.scale = width, height, scale or ui.scale
        moved()
    end
    env.Minimap = newObject("Minimap", env.UIParent, "Minimap")
    env.Minimap:SetSize(flavor.minimap, flavor.minimap)
    env.Minimap:SetPoint("TOPRIGHT", env.UIParent, "TOPRIGHT", -20, -30)
    table.insert(ui.children, env.Minimap)
    table.insert(Sim.frames, env.Minimap)
    env.GameTooltip = newObject("GameTooltip", env.UIParent, "GameTooltip")
    env.GameTooltip:Hide()
    env.UISpecialFrames = {}

    env.RAID_CLASS_COLORS = {}
    for class in flavor.colors:gmatch("%S+") do
        local c = COLOR[class] or { 0.5, 0.6, 0.7 }
        env.RAID_CLASS_COLORS[class] = { r = c[1], g = c[2], b = c[3], colorStr = "ff808080" }
    end
    env.GetLocale = function() return flavor.locale end
    env.BreakUpLargeNumbers = function(value)
        local text = tostring(math.floor(value)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
        return (text:gsub("^,", ""))
    end
    env.GetTime = function() return Sim.clock end
    env.time = function(t) return t and os.time(t) or 1700000000 + math.floor(Sim.clock) end
    env.date = os.date
    env.InCombatLockdown = function() return Sim.combat == true end
    env.GetCursorPosition = function() return Sim.cursorX, Sim.cursorY end
    env.GetMoney = function() return Sim.money end
    env.geterrorhandler = function() return function(message) fail("addon error: " .. tostring(message), 2) end end
    env.PlaySound = function(id) if not CHECK.x(id) then fail("PlaySound rejects " .. describe(id), 2) end return true, 1 end
    env.PlaySoundFile = env.PlaySound
    env.SOUNDKIT = setmetatable({}, { __index = function() return 1 end })
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) if type(text) ~= "string" then fail("chat message is not text", 2) end end }
    env.SlashCmdList = {}
    env.RandomRoll = function() end
    env.LE_PARTY_CATEGORY_INSTANCE = 2
    env.Enum = { SendAddonMessageResult = { Success = 0 }, RegisterAddonMessagePrefixResult = { Success = 0, DuplicatePrefix = 1 } }
    env.C_ChatInfo = { RegisterAddonMessagePrefix = function() return 0 end, SendAddonMessage = function() return 0 end,
        SendChatMessage = function() end }
    env.issecretvalue = function(value) return rawequal(value, SECRET) end
    env.GetBuildInfo = function() return flavor.id, "1", "today", flavor.toc end

    -- Group: Sim.party holds { name, class } entries.
    local realm = "Home"
    env.GetRealmName = function() return realm end
    env.GetNormalizedRealmName = env.GetRealmName
    local function member(unit)
        if unit == "player" then return { me, "WARRIOR" } end
        return Sim.party[tonumber(unit:match("^party(%d+)$") or unit:match("^raid(%d+)$"))]
    end
    env.UnitExists = function(unit) return member(unit) ~= nil end
    env.UnitName = function(unit)
        local m = member(unit)
        if m then return m[1], nil end
    end
    env.GetUnitName = env.UnitName
    env.UnitClass = function(unit)
        local m = member(unit)
        if m and rawequal(m[1], SECRET) then return SECRET, SECRET, SECRET end
        if m then return m[2], m[2], 1 end
    end
    env.UnitIsUnit = function(a, b) return a == b end
    env.UnitIsConnected = env.UnitExists
    env.UnitIsVisible = env.UnitExists
    env.UnitAffectingCombat = function() return Sim.combat == true end
    env.IsInGroup = function(category) return category ~= 2 and #Sim.party > 0 end
    env.IsInRaid = function() return false end
    env.GetNumSubgroupMembers = function() return #Sim.party end
    env.GetNumGroupMembers = function() return #Sim.party > 0 and #Sim.party + 1 or 0 end
    env.IsInGuild = function() return true end
    env.GetGuildInfo = function() return "Test Guild", "Member", 1 end
    env.GetNumGuildMembers = function() return 0, 0, 0 end

    local function timer(delay, fn, count)
        if not CHECK.n(delay) or type(fn) ~= "function" then fail("bad timer arguments", 3) end
        local t = { due = Sim.clock + delay, interval = delay, fn = fn, count = count }
        t.Cancel = function(self) self.cancelled = true end
        t.IsCancelled = function(self) return self.cancelled == true end
        table.insert(Sim.timers, t)
        return t
    end
    env.C_Timer = { NewTicker = timer, After = function(d, fn) timer(d, fn, 1) end, NewTimer = function(d, fn) return timer(d, fn, 1) end }

    -- UI files may only read globals this client has, and only write the
    -- compartment functions named in the TOC.
    local written = set("GambleMate_OnAddonCompartmentClick GambleMate_OnAddonCompartmentEnter GambleMate_OnAddonCompartmentLeave")
    Sim.uiEnv = setmetatable({}, {
        __index = function(_, key)
            local value = env[key]
            if value == nil and not PROBED_GLOBALS[key] then fail("undefined global " .. tostring(key), 2) end
            return value
        end,
        __newindex = function(_, key, value)
            if not written[key] then fail("leaked global " .. tostring(key), 2) end
            env[key] = value
        end,
    })
    Sim.resize(flavor.width, flavor.height, flavor.scale)

    local FG = {}
    Sim.FG = FG
    for _, file in ipairs(FILES) do
        local chunk = assert(loadstring(patches[file] or sources[file], "@" .. file))
        setfenv(chunk, file:match("^UI_") and Sim.uiEnv or env)
        chunk("GambleMate", FG)
    end
    return FG
end

local function fireEvent(event, ...)
    for i = 1, #Sim.listeners do
        local frame = Sim.listeners[i]
        if frame[STATE].events[event] then runScript(frame, "OnEvent", event, ...) end
    end
end

local function resized()
    for _, frame in ipairs(Sim.frames) do
        local s = frame[STATE]
        if s.scripts.OnSizeChanged or s.hooks.OnSizeChanged then
            local w, h = sizeOf(frame)
            if s.lastW and (w ~= s.lastW or h ~= s.lastH) then runScript(frame, "OnSizeChanged", w, h) end
            s.lastW, s.lastH = w, h
        end
    end
end

-- One rendered frame: timers, model loads, deferred text events, animations, OnUpdate.
local function step(dt)
    Sim.clock = Sim.clock + dt
    local due = {}
    for i = #Sim.timers, 1, -1 do
        local t = Sim.timers[i]
        if t.cancelled then table.remove(Sim.timers, i) elseif t.due <= Sim.clock then table.insert(due, 1, t) end
    end
    for _, t in ipairs(due) do
        if not t.cancelled then
            t.due = Sim.clock + t.interval
            if t.count then
                t.count = t.count - 1
                if t.count <= 0 then t.cancelled = true end
            end
            t.fn(t)
        end
    end
    local loading = Sim.loading
    Sim.loading = {}
    for model, id in pairs(loading) do
        model[STATE].model = id
        runScript(model, "OnModelLoaded")
        if isVisible(model) and model[STATE].scripts.OnAnimFinished then runScript(model, "OnAnimFinished") end
    end
    local changed = Sim.textChanged
    Sim.textChanged = {}
    for box, byUser in pairs(changed) do runScript(box, "OnTextChanged", byUser) end
    for group in pairs(Sim.playing) do
        local s = group[STATE]
        s.elapsed = s.elapsed + dt
        local longest = 0
        for _, anim in ipairs(s.anims) do longest = math.max(longest, anim[STATE].duration or 0) end
        if (s.looping or "NONE") == "NONE" and s.elapsed >= longest then
            Sim.playing[group] = nil
            runScript(group, "OnFinished")
        end
    end
    for i = 1, #Sim.updating do
        local frame = Sim.updating[i]
        if frame[STATE].scripts.OnUpdate and isVisible(frame) then runScript(frame, "OnUpdate", dt) end
    end
end
local function run(seconds, dt)
    for _ = 1, math.ceil(seconds / (dt or 0.1)) do step(dt or 0.1) end
end

local function visibleFrames(filter)
    local list = {}
    for _, frame in ipairs(Sim.frames) do
        if frame ~= Sim.UIParent and filter(frame[STATE]) and isVisible(frame) then list[#list + 1] = frame end
    end
    return list
end
local function hoverAll()
    for _, frame in ipairs(visibleFrames(function(s) return s.scripts.OnEnter or s.hooks.OnEnter end)) do
        runScript(frame, "OnEnter", true)
        if isVisible(frame) then runScript(frame, "OnLeave", true) end
    end
end
local function click(button, mouse)
    local s = button[STATE]
    if s.disabled or not isVisible(button) then return false end
    runScript(button, "OnEnter", true)
    runScript(button, "OnMouseDown", mouse or "LeftButton")
    runScript(button, "OnMouseUp", mouse or "LeftButton")
    if s.scripts.OnClick or s.hooks.OnClick then runScript(button, "OnClick", mouse or "LeftButton", false) end
    if isVisible(button) then runScript(button, "OnLeave", true) end
    return true
end
local function wheelAll()
    for _, frame in ipairs(visibleFrames(function(s) return s.scripts.OnMouseWheel end)) do
        runScript(frame, "OnMouseWheel", -1)
        runScript(frame, "OnMouseWheel", 1)
    end
end
local function escapeKey()
    for _, name in ipairs(Sim.env.UISpecialFrames) do
        local frame = Sim.env[name]
        if frame and frame:IsShown() then frame:Hide() end
    end
end

---------------------------------------------------------------------
-- Scenarios
---------------------------------------------------------------------
local screens, clicked, commits

local function boot(flavor, setup)
    local FG = newClient(flavor)
    if setup then setup(FG) end
    fireEvent("ADDON_LOADED", "GambleMate")
    fireEvent("PLAYER_LOGIN")
    run(0.5)
    assert(FG.UI_Main.frame and FG.UI_Stats.frame and FG.UI_Minimap.button, "a window was not built")
    FG:SaveSetting("stealthMode", true)
    -- The simulator host has a fixed 50,000g, too little for Retail-sized bets.
    FG.Games.GetHostBankrollCopper = function() return flavor.gold * 100 end
    return FG
end

-- A label that is only an amount must show all of it, at any amount of gold.
local function amountOnly(text)
    text = text:gsub("|T.-GoldIcon.-|t", "g"):gsub("|T.-SilverIcon.-|t", "s"):gsub("|T.-CopperIcon.-|t", "c")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[%s,+%-]", "")
    return text:match("^%d+[gsc][%dsc]*$") ~= nil
end
local function checkAmounts(frame, name)
    local s = frame[STATE]
    for _, region in ipairs(s.regions) do
        local r = region[STATE]
        if r.class == "FontString" and r.shown and r.text and r.text:find("%d") and amountOnly(r.text) then
            local width, room = textSize(r), sizeOf(region)
            if width > room + 1 then
                fail(rawFormat("%s: amount %s needs %d of %d pixels", name, r.text, width, room), 2)
            end
        end
    end
    for _, child in ipairs(s.children) do
        if child[STATE].shown then checkAmounts(child, name) end
    end
end

-- A button that commits gold must show the exact amount, uncut.
local function checkCommitButtons(name)
    local FG = Sim.FG
    local G, bar = FG.Games, FG.UI_Main.actionBar
    if not isVisible(bar) then return end
    local st, me = G.state, G:GetMyPlayerEntry()
    for _, button in ipairs({ bar.btn1, bar.btn2, bar.btn3 }) do
        local text = button:IsShown() and button._label:GetText() or ""
        local exact
        if text:find("^Lock Bet") then exact = G:GetRoundEntryCopper()
        elseif text:find("^Call") and not G:IsHost() then
            exact = math.min(st.poker.currentBet - (me.streetBet or 0), me.bankCopper)
        elseif text:find("^Cash out") then exact = me.bankCopper end
        if exact then
            local want = FG:FormatMoneyPlain(exact)
            if not text:find(want, 1, true) then fail(rawFormat("%s: button %q hides the exact amount %s", name, text, want), 2) end
            local width, room = textSize(button._label[STATE]), sizeOf(button)
            if width > room then fail(rawFormat("%s: button %q needs %d of %d pixels", name, text, width, room), 2) end
            commits = commits + 1
        end
    end
end

local function screen(name)
    resized()
    screens = screens + 1
    checkCommitButtons(name)
    for _, window in ipairs({ Sim.FG.UI_Main.frame, Sim.FG.UI_Stats.frame }) do
        if isVisible(window) then checkAmounts(window, name) end
    end
end

-- Setting up a table fires a full refresh per player. One at the end is enough.
local function quietly(FG, fn)
    local fire = FG.FireCallback
    FG.FireCallback = function() end
    fn()
    FG.FireCallback = fire
    FG:FireCallback("STATE_UPDATED")
end

local function vote(FG)
    quietly(FG, function()
        for _, p in ipairs(FG.Games.state.players) do FG.Games:HandleNextRoundVote(p.name, "CONT") end
    end)
end

local function fund(FG, copper)
    local G, L = FG.Games, FG.Ledger
    local classes = {}
    for class in Sim.flavor.classes:gmatch("%S+") do classes[#classes + 1] = class end
    for i, p in ipairs(G.state.players) do
        p.classFile = classes[(i - 1) % #classes + 1]
        if p.name ~= G.state.host then L:AdjustBank(p.name, copper - L:GetBankBalance(p.name), "DEPOSIT") end
        p.side = i % 2 + 1
    end
    G:RefreshPlayerBanks()
end

local function table_(FG, game, size, asPlayer, bet)
    local G = FG.Games
    if G:HasActiveSession() then G:ResetLocalState() end
    if FG.simMode then FG:ToggleSimMode(false) end
    FG:SaveSetting("lastGame", game)
    FG:SaveSetting("defaultBetCopper", bet)
    FG:ToggleSimMode(true, size, asPlayer)
    if asPlayer then G:HandlePlayerJoin(G.state.players[1] and FG:GetMyFullName()) else assert(G:ClaimHost(game, bet)) end
    quietly(FG, function() fund(FG, bet * 20) end)
    FG.UI_Main:Show()
    FG.UI_Main:Refresh()
    run(1.2)
    assert(FG.UI_Main.frame:IsVisible(), "table is not visible")
    assert(G.state.game == game and G.state.phase == "LOBBY", "no lobby for " .. game)
    return G
end

local function act(G)
    local st, mine = G.state, G:GetMyPlayerEntry()
    if st.game == "DICE" and mine and not mine.roll then G:SendAction("ROLL")
    elseif st.game == "DEATHROLL" and G:IsMyTurn() then G:SendAction("ROLL")
    elseif st.game == "POKER" and G:IsMyTurn() then
        G:SendAction(st.poker.currentBet > mine.streetBet and "CALL" or "CHECK")
    end
end

local function playRound(FG, game, label)
    local G = FG.Games
    vote(FG)
    assert(G:CanStartRound())
    G:StartGame()
    assert(G.state.phase == "PLAYING", label .. " did not start")
    local keys = FG.UI_Main.tugKeyFrame
    local pulled, seen = false, {}
    -- A 40-player Deathroll takes hundreds of rolls, so only its start is played.
    local partial = game == "DEATHROLL" and #G.state.players > 10
    for i = 1, partial and 160 or 4000 do
        if G.state.phase == "PAYOUT" then break end
        if game == "TUG" and isVisible(keys) and keys[STATE].keyboard then
            for _, key in ipairs({ "A", "D", "W" }) do runScript(keys, "OnKeyDown", key) end
            pulled = true
        elseif i % 2 == 0 then act(G) end
        step(0.25)
        local street = G.state.poker and G.state.poker.street or G.state.tug and G.state.tug.phase or "PLAYING"
        if not seen[street] or i % 100 == 0 then
            seen[street] = true
            screen(label .. " " .. street)
            hoverAll()
        end
    end
    if partial then return end
    assert(G.state.phase == "PAYOUT", label .. " never settled")
    if game == "TUG" and G:GetMyPlayerEntry() then assert(pulled, "tug never took keyboard input") end
    run(0.5)
    screen(label .. " PAYOUT")
    hoverAll()
    wheelAll()
    run(5)
    screen(label .. " PAYOUT settled")
end

local function inside(frame, ancestor)
    while frame and frame ~= ancestor do frame = frame[STATE].parent end
    return frame ~= nil
end

-- Press every visible button once, rebuilding the screen when one changes it.
-- Buttons in "seen" were already pressed in this phase of another game; the
-- action bar reuses its buttons for different actions, so it is always pressed.
local function pressAll(rebuild, label, known, actionBar)
    rebuild()
    local index, seen = 1, {}
    for button in pairs(known) do
        if not (actionBar and inside(button, actionBar)) then seen[button] = true end
    end
    while true do
        local buttons = visibleFrames(function(s) return s.class == "Button" and not s.disabled and (s.scripts.OnClick or s.hooks.OnClick) end)
        local target
        for _, button in ipairs(buttons) do
            if not seen[button] then target = button; break end
        end
        if not target then break end
        seen[target], known[target] = true, true
        click(target)
        step(0.1)
        screen(label .. " click")
        index, clicked = index + 1, clicked + 1
        assert(index < 400, label .. " has too many buttons")
        for _, box in ipairs(visibleFrames(function(s) return s.class == "EditBox" end)) do
            if not seen[box] then
                seen[box] = true
                box:SetFocus()
                box:SetText("12500g 50s 25c")
                step(0.05)
                runScript(box, "OnEnterPressed")
                box:SetFocus()
                runScript(box, "OnEscapePressed")
            end
        end
        rebuild(true)
    end
end

local function checkModels(FG, label)
    -- Every 3D champion, tug puller and dice roller must fall back to its icon.
    local shown = 0
    for _, model in ipairs(visibleFrames(function(s) return s.class == "PlayerModel" end)) do
        local icon = rawget(model, "_fb")
        if icon and model[STATE].requested then
            local missing = not model[STATE].model
            assert(icon:IsShown() == missing, label .. (missing and ": blank model without its icon" or ": icon covers a loaded model"))
            if missing then shown = shown + 1 end
        end
    end
    local UI = FG.UI_Main
    local boxes = { UI.lobbyChamp1, UI.lobbyChamp2, UI.battleBox1, UI.battleBox2,
        { model = UI.lobbyRaceModel, fallbackIcon = UI.lobbyRaceFallback } }
    for _, lane in ipairs(UI.raceLanes) do boxes[#boxes + 1] = lane end
    for i, box in ipairs(boxes) do
        if isVisible(box.model) and box.model[STATE].requested then
            local missing = not box.model[STATE].model
            assert(box.fallbackIcon:IsShown() == missing, label .. ": champion or mount " .. i .. " icon does not match its model")
            if missing then shown = shown + 1 end
        end
    end
    return shown
end

local SMALL_BET = 100000

local function scenarioGames(flavor)
    local FG = boot(flavor)
    for _, game in ipairs(FG.GAME_ORDER) do
        for _, seat in ipairs({ { 4, false }, { 10, true }, { 40, false } }) do
            local size, asPlayer = seat[1], seat[2]
            local label = game .. " x" .. size .. (asPlayer and " player" or " host")
            local G = table_(FG, game, size, asPlayer, math.floor(flavor.gold * 0.987654321 / (size == 4 and 20 or 10000)))
            screen(label .. " LOBBY")
            hoverAll()
            wheelAll()
            playRound(FG, game, label)
            checkModels(FG, label)
            if not asPlayer and G.state.phase == "PAYOUT" then
                G:ReturnToLobby()
                run(0.3)
                screen(label .. " next LOBBY")
            end
        end
    end
    -- Ledger after real rounds, in simulator mode.
    local Stats = FG.UI_Stats
    Stats:Show()
    for _, tab in ipairs({ "HISTORY", "SUMMARY", "GUILD", "HOST" }) do
        click(Stats.tabBtns[tab])
        run(0.2)
        screen("ledger " .. tab)
        hoverAll()
        wheelAll()
    end
    Stats:Hide()
end

local function scenarioButtons(flavor)
    local FG = boot(flavor)
    local UI = FG.UI_Main
    for _, asPlayer in ipairs({ false, true }) do
        local known = { LOBBY = {}, PLAYING = {}, PAYOUT = {} }
        for _, game in ipairs(FG.GAME_ORDER) do
            for _, phase in ipairs({ "LOBBY", "PLAYING", "PAYOUT" }) do
                local label = game .. " " .. phase
                pressAll(function(again)
                    local G = FG.Games
                    if again and FG.simMode and FG.simAsPlayer == asPlayer and G.state.game == game
                        and G.state.phase == phase and isVisible(UI.frame) then return end
                    table_(FG, game, 6, asPlayer, SMALL_BET)
                    if phase == "LOBBY" then return end
                    vote(FG)
                    G:StartGame()
                    run(0.3)
                    if phase == "PAYOUT" then
                        for i = 1, 400 do
                            if G.state.phase == "PAYOUT" then break end
                            act(G)
                            step(0.6)
                        end
                    end
                end, label, known[phase], UI.actionBar)
            end
        end
    end
    pressAll(function(again)
        if not again then
            FG.Games:ResetLocalState()
            if FG.simMode then FG:ToggleSimMode(false) end
        end
        FG.UI_Stats:Show()
    end, "ledger", {})
end

-- Live group, no simulator: idle rosters, minimap, compartment, Escape, combat.
local function scenarioShell(flavor)
    local names = flavor.spaced and { "Anna Blue", "Bob Green", "Cid Red" } or { "Anna", "Bob", "Cid" }
    local FG = boot(flavor)
    local UI, Stats, env = FG.UI_Main, FG.UI_Stats, Sim.env
    UI:Show()
    screen("solo")
    hoverAll()
    local classes = {}
    for class in flavor.colors:gmatch("%S+") do classes[#classes + 1] = class end
    for i = 1, #classes, 3 do
        Sim.party = {}
        for j = 1, 3 do Sim.party[j] = { names[j], classes[i + j - 1] or "ADVENTURER" } end
        fireEvent("GROUP_ROSTER_UPDATE")
        run(0.3)
        screen("group setup")
        hoverAll()
    end
    if flavor.family == "modern" then
        Sim.party[2] = { SECRET, SECRET }
        fireEvent("GROUP_ROSTER_UPDATE")
        run(0.3)
        screen("group with a secret name")
        hoverAll()
    end
    assert(FG.Games:ClaimHost("TUG", 10000))
    run(1)
    screen("live lobby")
    hoverAll()

    -- Escape closes a popover first, then the table.
    click(UI.frame.gearBtn or UI.gearBtn or visibleFrames(function(s) return s.class == "Button" end)[1])
    for _ = 1, 3 do if UI.frame:IsShown() then escapeKey() end end
    assert(not UI.frame:IsShown(), "Escape did not close the table")
    UI:Show()

    -- Combat blocks keyboard propagation changes on every client.
    Sim.combat = true
    fireEvent("PLAYER_REGEN_DISABLED")
    UI:SetTugKeyboardActive(true)
    runScript(UI.tugKeyFrame, "OnKeyDown", "A")
    UI:Hide()
    UI:Show()
    run(1)
    Sim.combat = false
    fireEvent("PLAYER_REGEN_ENABLED")
    run(3)

    -- Minimap button: sits on the edge of this client's minimap and can be dragged.
    local button = FG.UI_Minimap.button
    local map = env.Minimap
    local function distance()
        local bx, by = button:GetCenter()
        local mx, my = map:GetCenter()
        return math.sqrt((bx - mx) ^ 2 + (by - my) ^ 2)
    end
    assert(math.abs(distance() - flavor.minimap / 2 - 10) < 0.01, "minimap button is off the minimap edge")
    runScript(button, "OnEnter", true)
    runScript(button, "OnDragStart", "LeftButton")
    local mx, my = map:GetCenter()
    local scale = map:GetEffectiveScale()
    Sim.cursorX, Sim.cursorY = (mx + 50) * scale, my * scale
    step(0.05)
    runScript(button, "OnDragStop")
    run(0.2)
    local bx = button:GetCenter()
    assert(math.abs(bx - mx - flavor.minimap / 2 - 10) < 0.01, "minimap drag did not follow the cursor")
    map:SetSize(260, 260)
    resized()
    resized()
    assert(math.abs(distance() - 140) < 0.01, "minimap button ignored a resized minimap")
    UI:Hide()
    click(button)
    assert(UI.frame:IsShown(), "minimap left-click")
    click(button, "RightButton")
    assert(Stats.frame:IsShown(), "minimap right-click")

    -- Addon compartment, with the minimap button hidden.
    button:Hide()
    local menuButton = env.CreateFrame("Button", nil, env.UIParent)
    env.GambleMate_OnAddonCompartmentEnter("GambleMate", menuButton)
    assert(env.GameTooltip:IsShown() and env.GameTooltip[STATE].lines[1]:match("^Gamble Mate"), "compartment tooltip")
    env.GambleMate_OnAddonCompartmentLeave("GambleMate", menuButton)
    assert(not env.GameTooltip:IsShown(), "compartment tooltip stayed open")
    env.GambleMate_OnAddonCompartmentClick("GambleMate", "LeftButton")
    env.GambleMate_OnAddonCompartmentClick("GambleMate", "RightButton")
    assert(not UI.frame:IsShown() and not Stats.frame:IsShown(), "compartment clicks")
end

local function scenarioScreens(flavor)
    local FG = boot(flavor)
    local UI = FG.UI_Main
    -- Smallest 4:3, 16:9, ultrawide, and 4K at a low UI scale. Width, height, scale.
    for _, size in ipairs({ { 1024, 768, 1 }, { 1365, 768, 1 }, { 2752, 1152, 1 }, { 3840, 2160, 0.36 }, { 1706, 960, 0.8 } }) do
        Sim.resize(size[1], size[2], size[3])
        fireEvent("DISPLAY_SIZE_CHANGED")
        fireEvent("UI_SCALE_CHANGED")
        table_(FG, "POKER", 10, false, SMALL_BET)
        for _, game in ipairs(FG.GAME_ORDER) do
            table_(FG, game, 10, false, SMALL_BET)
            local l, b, r, t = rect(UI.frame)
            local w, h = Sim.UIParent:GetWidth() * size[3], Sim.UIParent:GetHeight() * size[3]
            assert(l >= -1 and b >= -1 and r <= w + 1 and t <= h + 1,
                rawFormat("%s table leaves a %dx%d screen", game, size[1], size[2]))
            screen(game .. " " .. size[1] .. "x" .. size[2])
        end
    end
end

local function scenarioModels(flavor)
    for _, unitModels in ipairs({ "ok", "error" }) do
        local FG = boot(flavor, function() Sim.modelsLoad, Sim.unitModels = false, unitModels end)
        local fallbacks = 0
        for _, game in ipairs({ "TUG", "DICE", "BATTLE", "RACE" }) do
            local G = table_(FG, game, 10, false, SMALL_BET)
            run(4)
            fallbacks = fallbacks + checkModels(FG, game .. " lobby")
            vote(FG)
            G:StartGame()
            run(6)
            fallbacks = fallbacks + checkModels(FG, game .. " round")
        end
        assert(fallbacks > 0, "no model used its fallback icon")
        -- A model that arrives late replaces its icon.
        Sim.modelsLoad = true
        local model
        for _, m in ipairs(visibleFrames(function(s) return s.class == "PlayerModel" and s.requested end)) do
            if rawget(m, "_fb") then model = m end
        end
        if model then
            model[STATE].model = 1
            runScript(model, "OnModelLoaded")
            assert(not rawget(model, "_fb"):IsShown(), "a late model stayed behind its icon")
        end
    end
end

-- Silver and copper in the bet must reach the button that commits it.
local function scenarioCommits(flavor)
    for _, bet in ipairs({ 1005000, 1005025, 12505025, 99999999999 }) do
        local FG = boot(flavor)
        for _, game in ipairs({ "DICE", "POKER", "RACE" }) do
            local before = commits
            table_(FG, game, 6, true, bet)
            step(0.5)
            screen(game .. " player lobby")
            assert(commits > before, game .. ": no button shows the bet")
        end
    end
end

local SCENARIOS = {
    { "commits", scenarioCommits },
    { "games", scenarioGames }, { "buttons", scenarioButtons }, { "shell", scenarioShell },
    { "screens", scenarioScreens }, { "models", scenarioModels },
}

-- Returns nil, or the first failure. Failures inside an addon pcall still count.
local function runFlavor(flavor, only)
    failures, screens, clicked, commits = {}, 0, 0, 0
    for _, scenario in ipairs(SCENARIOS) do
        if not only or only == scenario[1] then
            local ok, message = xpcall(function() scenario[2](flavor) end, function(e)
                return tostring(e) .. debug.traceback("", 2)
            end)
            if failures[1] then return scenario[1] .. ": " .. failures[1] end
            if not ok then return scenario[1] .. ": " .. message end
        end
    end
end

-- Self-check: known-bad edits must fail, or passing would prove nothing.
-- scenario, file, text to replace, replacement, expected failure
local BAD = {
    { "shell", "UI_Theme.lua", "lbl:SetMaxLines(1)", "lbl:SetMinResize(1, 1)", "has no method SetMinResize" },
    { "shell", "UI_Theme.lua", "CreateColor(cMin[1], cMin[2], cMin[3], cMin[4] or 1)", "cMin[1], cMin[2], cMin[3]", "SetGradient" },
    { "shell", "UI_Main.lua", "LEFT\", 12, 0)", "LEFT\", isRow1 and 10 or 12, 0)", "undefined global isRow1" },
    { "shell", "UI_Main.lua", "SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown())", "SetPropagateKeyboardInput", "blocked in combat" },
    { "models", "UI_Main.lua", "if fb then fb:Show() end", "", "blank model without its icon" },
    { "commits", "UI_Theme.lua", "lbl:SetText(txt or \"\")", "lbl:SetText((string.gsub(txt or \"\", \" %d+c\", \"\")))", "hides the exact amount" },
    { "games", "UI_Theme.lua", "if (measure(fs) or 0) <= room then return end", "if true then return end", "amount .- needs" },
}
for _, bad in ipairs(BAD) do
    local source = sources[bad[2]]
    local from, to = source:find(bad[3], 1, true)
    assert(from, "self-check text is gone from " .. bad[2] .. ": " .. bad[3])
    patches[bad[2]] = source:sub(1, from - 1) .. bad[4] .. source:sub(to + 1)
    local problem = runFlavor(FLAVORS[1], bad[1])
    patches[bad[2]] = nil
    assert(problem and problem:find(bad[5]), "self-check was not caught: " .. bad[5] .. "\n" .. tostring(problem))
end
print("PASS self-check: " .. #BAD .. " known-bad edits are caught")

local wanted = set(table.concat(arg or {}, " "))
for _, flavor in ipairs(FLAVORS) do
    if not next(wanted) or wanted[flavor.id] then
        local problem = runFlavor(flavor, os.getenv("ONLY"))
        if problem then error(flavor.id .. " " .. problem, 0) end
        print("PASS " .. flavor.id .. ": " .. screens .. " screens, " .. clicked .. " clicks")
    end
end
