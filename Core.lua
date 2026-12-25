-- Gamble Mate: Core namespace, utilities, SavedVariables, and slash commands
local ADDON_NAME, FG = ...
_G.GambleMate = FG

FG.NAME = "Gamble Mate"
FG.VERSION = "2.6.0"
FG.PREFIX = "GMATE"

-- Game identifiers
FG.GAMES = {
    TUG       = "TUG",
    BATTLE    = "BATTLE",
    RACE      = "RACE",
    DICE      = "DICE",
    DEATHROLL = "DEATHROLL",
    POKER     = "POKER",
    BLACKJACK = "BLACKJACK", -- Legacy history lookup only
    SLOTS     = "SLOTS",     -- Legacy history lookup only
}

FG.GAME_INFO = {
    TUG = {
        id = "TUG",
        name = "Tug of War",
        display = "Tug of War",
        short = "Tug of War",
        tagline = "Even teams · Spam A & D!",
        icon = "Interface\\Icons\\INV_Misc_Net_01",
        desc = "Pick a side (must be even teams!). When the countdown hits GO, alternate A & D as fast as you can to drag the enemy team into the pit!",
        minPlayers = 2,
        houseGame = false,
    },
    BLACKJACK = {
        id = "BLACKJACK",
        name = "Blackjack (21)",
        display = "Blackjack",
        short = "21",
        tagline = "Beat the dealer to 21",
        icon = "Interface\\Icons\\INV_Misc_Gem_Diamond_01",
        desc = "Beat Dealer to 21.",
        minPlayers = 1,
        houseGame = true,
        retired = true,
    },
    POKER = {
        id = "POKER",
        name = "Texas Hold'em (5-Man)",
        display = "Texas Hold'em (5-Man)",
        short = "Hold'em",
        tagline = "5-man party · Bet, raise or fold",
        icon = "Interface\\Icons\\INV_Misc_Gem_Ruby_01",
        desc = "5-man party table (2-5 seats). 2 hole cards + 5 community cards (Flop, Turn, River)!",
        minPlayers = 2,
        houseGame = false,
    },
    DICE = {
        id = "DICE",
        name = "High Roll",
        display = "High Roll",
        short = "High Roll",
        tagline = "Highest roll wins",
        icon = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
        desc = "Animated dice with /roll 1-1000. Host rolls are labeled.",
        minPlayers = 2,
        houseGame = false,
    },
    DEATHROLL = {
        id = "DEATHROLL",
        name = "Deathroll",
        display = "Deathroll",
        short = "Deathroll",
        tagline = "Roll a 1 and you're out",
        icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
        desc = "Roll down to 1. Survivors and winning backers share one pot.",
        minPlayers = 2,
        houseGame = false,
    },
    SLOTS = {
        id = "SLOTS",
        name = "Slot Machine",
        display = "Slot Machine",
        short = "Slots",
        tagline = "Triples pay up to 15x",
        icon = "Interface\\Icons\\INV_Misc_Coin_02",
        desc = "Match 2+ icons (1.5x) or 3 matching (3x-15x)!",
        minPlayers = 1,
        houseGame = true,
        retired = true,
    },
    BATTLE = {
        id = "BATTLE",
        name = "Battle Arena",
        display = "Battle Arena",
        short = "Arena",
        tagline = "Back a champion to win",
        icon = "Interface\\Icons\\Ability_DualWield",
        desc = "50/50 3D duel! Winning fighter's side takes pot.",
        minPlayers = 2,
        houseGame = false,
    },
    RACE = {
        id = "RACE",
        name = "Mount Derby",
        display = "Mount Derby",
        short = "Derby",
        tagline = "Name & race 3D mounts",
        icon = "Interface\\Icons\\Ability_Mount_RidingHorse",
        desc = "Pick your 3D mount, give it a funny name, and race across the track! First across the finish line wins the pot.",
        minPlayers = 2,
        houseGame = false,
    },
}

FG.ICONS = {
    READY  = "Interface\\RaidFrame\\ReadyCheck-Ready",
    NO     = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    WAIT   = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    COIN   = "Interface\\Icons\\INV_Misc_Coin_02",
    EYE    = "Interface\\Icons\\INV_Misc_Eye_01",
    CROWN  = "Interface\\Icons\\INV_Crown_01",
    SWORDS = "Interface\\Icons\\Ability_DualWield",
    DICE   = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
    BOOK   = "Interface\\Icons\\INV_Misc_Book_09",
    CHAT   = "Interface\\Icons\\INV_Letter_15",
    GEAR   = "Interface\\Icons\\INV_Misc_Gear_01",
}

function FG:Icon(path, size)
    if not path then return "" end
    local sz = size or 14
    if path:find("ReadyCheck", 1, true) or path:find("UI%-GroupLoot%-Dice") then
        return string.format("|T%s:%d:%d|t", path, sz, sz)
    end
    return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60|t", path, sz, sz)
end

---------------------------------------------------------------------
-- Sound Effects Engine (Native WoW SOUNDKIT, muteable via settings)
---------------------------------------------------------------------
function FG:PlaySound(key)
    if not PlaySound then return end
    if self.db and self.db.settings and self.db.settings.sounds == false then return end

    local SK = SOUNDKIT or {}
    local map = {
        CLICK        = SK.IG_MAINMENU_OPTION_CHECKBOX_ON or 856,
        START        = SK.READY_CHECK or 8960,
        COIN         = SK.LOOT_WINDOW_COIN_SOUND or SK.MONEY_FRAME_OPEN or 120,
        CARD         = SK.IG_ABILITY_PAGE_TURN or 836,
        STAND        = SK.IG_MAINMENU_OPTION_CHECKBOX_OFF or 857,
        DICE_TICK    = SK.IG_CHARACTER_INFO_TAB or 841,
        DICE_STOP    = SK.IG_QUEST_LIST_SELECT or 875,
        SLOT_TICK    = SK.IG_MAINMENU_OPTION_CHECKBOX_ON or 856,
        SLOT_LOCK    = SK.IG_QUEST_LIST_SELECT or 875,
        BATTLE_CAST  = SK.IG_SPELLBOOK_OPEN or 829,
        BATTLE_HIT   = SK.PUT_DOWN_SMALL_CHAIN or SK.IG_PVP_UPDATE or 847,
        BATTLE_CRIT  = SK.RAID_WARNING or 8959,
        BATTLE_PARRY = 1184,
        RACE_SURGE   = SK.IG_ABILITY_PAGE_TURN or 836,
        RACE_STUMBLE = 1184,
        TUG_TICK     = SK.IG_CHARACTER_INFO_TAB or 841,
        TUG_GO       = SK.RAID_WARNING or 8959,
        WIN          = SK.IG_QUEST_COMPLETE or 878,
        JACKPOT      = SK.LEVELUP or 888,
        LOSE         = SK.IG_QUEST_FAILED or 846,
    }

    local id = map[key]
    if id then
        pcall(PlaySound, id, "SFX")
    end
end

-- Play authentic Classic WoW FileDataID sound effects (with random variant selection & safe fallback!)
function FG:PlaySoundFileId(fileIdOrList, fallbackKey)
    if self.db and self.db.settings and self.db.settings.sounds == false then return end
    local fid = fileIdOrList
    if type(fileIdOrList) == "table" and #fileIdOrList > 0 then
        fid = fileIdOrList[math.random(1, #fileIdOrList)]
    end
    if fid and PlaySoundFile then
        local ok, willPlay = pcall(PlaySoundFile, fid, "SFX")
        if ok and willPlay then
            return true
        end
    end
    if fallbackKey then
        self:PlaySound(fallbackKey)
    end
    return false
end

FG.GAME_ORDER = { "TUG", "BATTLE", "RACE", "DICE", "DEATHROLL", "POKER" }

function FG:IsActiveGame(gid)
    local info = gid and self.GAME_INFO and self.GAME_INFO[gid]
    return (info ~= nil and not info.retired) and true or false
end

-- Session phases
FG.PHASE = {
    IDLE    = "IDLE",
    LOBBY   = "LOBBY",
    PLAYING = "PLAYING",
    PAYOUT  = "PAYOUT",
}

-- Tuned "Obsidian & Gilt" inline color palette
FG.COLORS = {
    GOLD   = "|cFFF2CF6B",
    GREEN  = "|cFF45D486",
    RED    = "|cFFEC6A66",
    BLUE   = "|cFF6FB6EA",
    GRAY   = "|cFF8A92A3",
    WHITE  = "|cFFE8EAF0",
    ORANGE = "|cFFF0B05C",
    PURPLE = "|cFFB9A2FF",
    END    = "|r",
}

---------------------------------------------------------------------
-- Internal Event Bus
---------------------------------------------------------------------
FG._callbacks = {}

function FG:RegisterCallback(event, fn)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], fn)
end

function FG:FireCallback(event, ...)
    local list = self._callbacks[event]
    if not list then return end
    for i = 1, #list do
        local ok, err = pcall(list[i], ...)
        if not ok and geterrorhandler then
            geterrorhandler()(err)
        end
    end
end

---------------------------------------------------------------------
-- Print Helpers
---------------------------------------------------------------------
function FG:Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(FG.COLORS.GOLD .. "[Gamble Mate]|r " .. tostring(msg))
end

function FG:PrintError(msg)
    DEFAULT_CHAT_FRAME:AddMessage(FG.COLORS.RED .. "[Gamble Mate]|r " .. tostring(msg))
end

---------------------------------------------------------------------
-- Player & Name Utilities
---------------------------------------------------------------------
-- Retail and Forever can hand addons "secret" values during encounters, Mythic+, PvP and in instances.
-- Comparing, indexing or measuring one is a Lua error, so check at the boundary before touching it.
function FG:IsSecret(...)
    if not issecretvalue then return false end
    for i = 1, select("#", ...) do
        if issecretvalue((select(i, ...))) then return true end
    end
    return false
end

-- The value itself, or nil while the client keeps it secret.
function FG:Readable(value)
    if self:IsSecret(value) then return nil end
    return value
end

function FG:GetRealmNameSafe()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if realm and realm ~= "" then
        return realm
    end
    realm = GetRealmName and GetRealmName() or "Realm"
    return (realm:gsub("[%s%-]", ""))
end

function FG:NormalizeName(name)
    if self:IsSecret(name) or not name or name == "" then return nil end
    local s = tostring(name)
    -- Strip WoW color codes and trim surrounding whitespace
    s = s:gsub("|cn[^:]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:match("^%s*(.-)%s*$") or ""
    if s == "" then return nil end

    -- Handle literal unnormalized multi-word realm suffix (e.g. "First Last-WoW Forever")
    local rawRealm = GetRealmName and GetRealmName() or nil
    if rawRealm and rawRealm ~= "" then
        local suffix = "-" .. rawRealm
        if #s > #suffix and s:sub(-#suffix) == suffix then
            local charPart = s:sub(1, #s - #suffix):match("^%s*(.-)%s*$") or ""
            if charPart ~= "" then
                return charPart .. "-" .. (rawRealm:gsub("[%s%-]", ""))
            end
        end
    end

    -- Match ONLY a trailing "-Realm" where Realm has no spaces (preserves "First Last" AND hyphenated names like "Jean-Luc Picard"!)
    local charName, realm = s:match("^(.+)%-([^%-%s]+)$")
    if charName and realm then
        charName = charName:match("^%s*(.-)%s*$") or charName
        return charName .. "-" .. realm
    end
    return s .. "-" .. self:GetRealmNameSafe()
end

function FG:ShortName(name)
    if self:IsSecret(name) or not name or name == "" then return "?" end
    local s = tostring(name)
    s = s:gsub("|cn[^:]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:match("^%s*(.-)%s*$") or ""
    if s == "" then return "?" end
    local rawRealm = GetRealmName and GetRealmName() or nil
    if rawRealm and rawRealm ~= "" then
        local suffix = "-" .. rawRealm
        if #s > #suffix and s:sub(-#suffix) == suffix then
            return s:sub(1, #s - #suffix):match("^%s*(.-)%s*$") or s
        end
    end
    local charName = s:match("^(.+)%-([^%-%s]+)$")
    return (charName and charName ~= "") and (charName:match("^%s*(.-)%s*$") or charName) or s
end

-- First word of a character's name (helpful for compact buttons & /roll fallback matching on First+Last realms)
function FG:FirstName(name)
    local short = self:ShortName(name)
    return (short:match("^([^%s]+)")) or short
end

function FG:GetMyFullName()
    local name, realm = UnitName("player")
    if self:IsSecret(name, realm) then
        name, realm = self._myName, self._myRealm
    else
        self._myName, self._myRealm = name, realm
    end
    if not name then return "Player-" .. self:GetRealmNameSafe() end
    name = name:match("^%s*(.-)%s*$") or name
    if realm and realm ~= "" then
        return name .. "-" .. (realm:gsub("[%s%-]", ""))
    end
    return name .. "-" .. self:GetRealmNameSafe()
end

function FG:IsMe(name)
    return self:SamePlayer(name, self:GetMyFullName())
end

-- Canonical identity comparison across clients (handles realm-suffix / casing differences cleanly)
function FG:SamePlayer(a, b)
    if not a or not b then return false end
    local na = self:NormalizeName(a)
    local nb = self:NormalizeName(b)
    if not na or not nb then return false end
    if na == nb or na:lower() == nb:lower() then return true end
    -- A missing suffix may match a full name. Never discard two explicit realms.
    local sa, sb = self:ShortName(a):lower(), self:ShortName(b):lower()
    return sa ~= "?" and sa == sb and (sa == tostring(a):lower() or sb == tostring(b):lower())
end

---------------------------------------------------------------------
-- Solo Simulator Mode (Test 4-, 10-, 20-, or 40-man raids solo!)
---------------------------------------------------------------------
FG.simMode = false
FG.simAsPlayer = false
FG.SIM_SIZE_PRESETS = { 4, 10, 20, 40 }
FG.simSize = 4

-- 39 iconic Azeroth bots with WoW Forever First + Last names (+ you = up to full 40-man raid!)
FG.SIM_BOT_POOL = {
    { fullName = "Jaina Proudmoore-SimBot",     shortName = "Jaina Proudmoore",     class = "MAGE",    defaultPaid = true  },
    { fullName = "Uther Lightbringer-SimBot",   shortName = "Uther Lightbringer",   class = "PALADIN", defaultPaid = true  },
    { fullName = "Sylvanas Windrunner-SimBot",  shortName = "Sylvanas Windrunner",  class = "HUNTER",  defaultPaid = false },
    { fullName = "Thrall Doomhammer-SimBot",    shortName = "Thrall Doomhammer",    class = "SHAMAN",  defaultPaid = true  },
    { fullName = "Bolvar Fordragon-SimBot",     shortName = "Bolvar Fordragon",     class = "PALADIN", defaultPaid = true  },
    { fullName = "Varian Wrynn-SimBot",         shortName = "Varian Wrynn",         class = "WARRIOR", defaultPaid = true  },
    { fullName = "Tirion Fordring-SimBot",      shortName = "Tirion Fordring",      class = "PALADIN", defaultPaid = true  },
    { fullName = "Khadgar Karazhan-SimBot",     shortName = "Khadgar Karazhan",     class = "MAGE",    defaultPaid = true  },
    { fullName = "Malfurion Stormrage-SimBot",  shortName = "Malfurion Stormrage",  class = "DRUID",   defaultPaid = true  },
    { fullName = "Tyrande Whisperwind-SimBot",  shortName = "Tyrande Whisperwind",  class = "PRIEST",  defaultPaid = true  },
    { fullName = "Cairne Bloodhoof-SimBot",     shortName = "Cairne Bloodhoof",     class = "WARRIOR", defaultPaid = true  },
    { fullName = "Voljin Darkspear-SimBot",     shortName = "Voljin Darkspear",     class = "HUNTER",  defaultPaid = true  },
    { fullName = "Grom Hellscream-SimBot",      shortName = "Grom Hellscream",      class = "WARRIOR", defaultPaid = true  },
    { fullName = "Varok Saurfang-SimBot",       shortName = "Varok Saurfang",       class = "WARRIOR", defaultPaid = true  },
    { fullName = "Rhonin Redhair-SimBot",       shortName = "Rhonin Redhair",       class = "MAGE",    defaultPaid = true  },
    { fullName = "Kaelthas Sunstrider-SimBot",  shortName = "Kaelthas Sunstrider",  class = "MAGE",    defaultPaid = true  },
    { fullName = "Illidan Stormrage-SimBot",    shortName = "Illidan Stormrage",    class = "ROGUE",   defaultPaid = true  },
    { fullName = "Maiev Shadowsong-SimBot",     shortName = "Maiev Shadowsong",     class = "ROGUE",   defaultPaid = true  },
    { fullName = "Akama Ashtongue-SimBot",      shortName = "Akama Ashtongue",      class = "SHAMAN",  defaultPaid = true  },
    { fullName = "Anduin Wrynn-SimBot",         shortName = "Anduin Wrynn",         class = "PRIEST",  defaultPaid = true  },
    { fullName = "Velen Exodar-SimBot",         shortName = "Velen Exodar",         class = "PRIEST",  defaultPaid = true  },
    { fullName = "Baine Bloodhoof-SimBot",      shortName = "Baine Bloodhoof",      class = "WARRIOR", defaultPaid = true  },
    { fullName = "Garrosh Hellscream-SimBot",   shortName = "Garrosh Hellscream",   class = "WARRIOR", defaultPaid = true  },
    { fullName = "Rexxar Moknathal-SimBot",     shortName = "Rexxar Moknathal",     class = "HUNTER",  defaultPaid = true  },
    { fullName = "Chen Stormstout-SimBot",      shortName = "Chen Stormstout",      class = "DRUID",   defaultPaid = true  },
    { fullName = "Brann Bronzebeard-SimBot",    shortName = "Brann Bronzebeard",    class = "HUNTER",  defaultPaid = true  },
    { fullName = "Magni Bronzebeard-SimBot",    shortName = "Magni Bronzebeard",    class = "WARRIOR", defaultPaid = true  },
    { fullName = "Muradin Bronzebeard-SimBot",  shortName = "Muradin Bronzebeard",  class = "WARRIOR", defaultPaid = true  },
    { fullName = "Gelbin Mekkatorque-SimBot",   shortName = "Gelbin Mekkatorque",   class = "MAGE",    defaultPaid = true  },
    { fullName = "Jastor Gallywix-SimBot",      shortName = "Jastor Gallywix",      class = "ROGUE",   defaultPaid = true  },
    { fullName = "Katrana Prestor-SimBot",      shortName = "Katrana Prestor",      class = "WARLOCK", defaultPaid = true  },
    { fullName = "Alonsus Faol-SimBot",         shortName = "Alonsus Faol",         class = "PRIEST",  defaultPaid = true  },
    { fullName = "Alexandros Mograine-SimBot",  shortName = "Alexandros Mograine",  class = "PALADIN", defaultPaid = true  },
    { fullName = "Sally Whitemane-SimBot",      shortName = "Sally Whitemane",      class = "PRIEST",  defaultPaid = true  },
    { fullName = "Edwin VanCleef-SimBot",       shortName = "Edwin VanCleef",       class = "ROGUE",   defaultPaid = true  },
    { fullName = "Turalyon Silverhand-SimBot",  shortName = "Turalyon Silverhand",  class = "PALADIN", defaultPaid = true  },
    { fullName = "Alleria Windrunner-SimBot",   shortName = "Alleria Windrunner",   class = "HUNTER",  defaultPaid = true  },
    { fullName = "Lorthemar Theron-SimBot",     shortName = "Lorthemar Theron",     class = "HUNTER",  defaultPaid = true  },
    { fullName = "Chronormu Bronze-SimBot",     shortName = "Chronormu Bronze",     class = "WARLOCK", defaultPaid = true  },
}

FG.SIM_BOTS = {}
local function RebuildActiveSimBots(totalSize)
    local n = tonumber(totalSize) or FG.simSize or 4
    if n < 2 then n = 2 end
    if n > (#FG.SIM_BOT_POOL + 1) then n = #FG.SIM_BOT_POOL + 1 end
    FG.simSize = n
    local bots = {}
    for i = 1, math.min(n - 1, #FG.SIM_BOT_POOL) do
        bots[i] = FG.SIM_BOT_POOL[i]
    end
    FG.SIM_BOTS = bots
end
RebuildActiveSimBots(4)

function FG:IsSimBot(name)
    if not name then return false end
    local norm = self:NormalizeName(name)
    if norm and norm:sub(-7) == "-SimBot" then
        return true
    end
    for i = 1, #self.SIM_BOT_POOL do
        if self.SIM_BOT_POOL[i].fullName == norm then
            return true
        end
    end
    return false
end

function FG:SetSimSize(totalPlayers, silent)
    local n = math.floor(tonumber(totalPlayers) or 4)
    if n < 2 then n = 2 end
    if n > (#self.SIM_BOT_POOL + 1) then n = #self.SIM_BOT_POOL + 1 end
    RebuildActiveSimBots(n)
    if self.db and self.db.settings then
        self:SaveSetting("simSize", n)
    end
    if self.simMode then
        if FG.Games and FG.Games.SyncSimLobbyRoster then
            FG.Games:SyncSimLobbyRoster()
        end
        if not silent then
            FG:Print(string.format("%sSimulator Raid Size:|r %d players (You + %d bots).", FG.COLORS.PURPLE, n, #self.SIM_BOTS))
        end
        FG:FireCallback("GROUP_CHANGED")
        FG:FireCallback("STATE_UPDATED")
    end
end

function FG:CycleSimSize()
    local cur = self.simSize or 4
    local nextSize = self.SIM_SIZE_PRESETS[1]
    for i = 1, #self.SIM_SIZE_PRESETS do
        if self.SIM_SIZE_PRESETS[i] == cur then
            nextSize = self.SIM_SIZE_PRESETS[(i % #self.SIM_SIZE_PRESETS) + 1]
            break
        end
    end
    self:SetSimSize(nextSize)
end

local function CreateFreshCharDB()
    return {
        players = {},
        games = {
            TUG       = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
            BLACKJACK = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
            POKER     = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
            DICE      = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
            DEATHROLL = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
            SLOTS     = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
            BATTLE    = { played = 0, wins = 0, losses = 0, ties = 0, netCopper = 0 },
        },
        summary = {
            totalWonCopper = 0,
            totalLostCopper = 0,
            biggestWinCopper = 0,
            biggestLossCopper = 0,
        },
        history = {},
        recordedSessions = {},
        recordedOrder = {},
        bank = {},        -- [counterpartyFullName] = copper held in Table Bank escrow
        journal = {},     -- immutable financial audit trail (last 300 entries)
        journalSeq = 0,
        activeSession = nil,
    }
end

FG._simCharDB = nil

function FG:GetCharDB()
    if self.simMode then
        if not self._simCharDB then
            self._simCharDB = CreateFreshCharDB()
        end
        return self._simCharDB
    end
    if not self.db then self:InitDB() end
    local key = self:GetMyFullName()
    if type(self.db.chars) ~= "table" then self.db.chars = {} end
    if type(self.db.chars[key]) ~= "table" then
        self.db.chars[key] = CreateFreshCharDB()
    else
        -- Ensure newly added keys exist on existing character records
        local c = self.db.chars[key]
        local def = CreateFreshCharDB()
        for k, v in pairs(def) do
            if c[k] == nil then
                c[k] = v
            elseif type(v) == "table" and k == "games" then
                for gk, gv in pairs(v) do
                    if c.games[gk] == nil then c.games[gk] = gv end
                end
            end
        end
    end
    return self.db.chars[key]
end

function FG:ToggleSimMode(forceState, optionalSize, forceAsPlayer)
    if optionalSize then
        self:SetSimSize(optionalSize, true)
    elseif self.db and self.db.settings and self.db.settings.simSize then
        RebuildActiveSimBots(self.db.settings.simSize)
    end
    local nextState = forceState
    if nextState == nil then nextState = not self.simMode end
    if forceAsPlayer ~= nil and nextState then
        if self.simMode and self.simAsPlayer ~= forceAsPlayer then
            self:SetSimRole(forceAsPlayer)
            return
        end
        self.simAsPlayer = forceAsPlayer
    end
    if nextState == self.simMode then
        if self.simMode and (optionalSize or forceAsPlayer ~= nil) then
            if self.simAsPlayer and FG.Games and not FG.Games:HasActiveSession() then
                local defG = FG:GetSetting("lastGame", FG.GAMES.TUG)
                if not FG:IsActiveGame(defG) then defG = FG.GAMES.TUG end
                FG.Games:StartSimAsPlayerTable(defG, FG:GetSetting("defaultBetCopper", 100000))
            elseif FG.Games and FG.Games.SyncSimLobbyRoster then
                FG.Games:SyncSimLobbyRoster()
            end
            FG:Print(string.format("%sSimulator:|r %d-man %s mode.", FG.COLORS.PURPLE, self.simSize, self.simAsPlayer and "PLAYER (Host: Jaina)" or "HOST"))
            FG:FireCallback("GROUP_CHANGED")
            FG:FireCallback("STATE_UPDATED")
        end
        return
    end

    if nextState then
        -- Never enter Sim Mode on top of an active live hosted table
        if FG.Games and FG.Games:HasActiveSession() and not self.simMode then
            FG:PrintError("Close or leave your active live table before entering Solo Simulator Mode.")
            return
        end
        self.simMode = true
        self._simCharDB = CreateFreshCharDB()
        if self.simAsPlayer then
            FG:Print(string.format("%sSim Player Mode ON (%d-man)!|r Jaina (Bot Host) runs the table so you experience the exact non-host Player UI.", FG.COLORS.PURPLE, self.simSize))
            if FG.UI_Main then FG.UI_Main:Show() end
            if FG.Games then
                local defG = FG:GetSetting("lastGame", FG.GAMES.TUG)
                if not FG:IsActiveGame(defG) then defG = FG.GAMES.TUG end
                FG.Games:StartSimAsPlayerTable(defG, FG:GetSetting("defaultBetCopper", 100000))
            end
        else
            FG:Print(string.format("%sSolo Simulator Mode ON (%d-man)!|r Sandboxed Bank & Ledger active (You + %d bots). Click the violet SIM pill or type %s/gmate simplayer|r to test as a Player!",
                FG.COLORS.PURPLE, self.simSize, #self.SIM_BOTS, FG.COLORS.BLUE))
            if FG.UI_Main then FG.UI_Main:Show() end
        end
    else
        if FG.Games and FG.Games:HasActiveSession() then
            FG.Games:ResetLocalState()
        end
        self.simMode = false
        self.simAsPlayer = false
        self._simCharDB = nil
        if self._simCombatActive then
            self._simCombatActive = false
            self:EvaluateCombatState(true)
        end
        FG:Print(FG.COLORS.ORANGE .. "Solo Simulator Mode OFF.|r Back to live Party/Raid mode.")
    end
    FG:FireCallback("GROUP_CHANGED")
    FG:FireCallback("LEDGER_UPDATED")
    FG:FireCallback("STATE_UPDATED")
end

function FG:SetSimRole(asPlayer)
    local want = asPlayer and true or false
    if self.simAsPlayer == want then return end
    if self.simMode and FG.Games then FG.Games:RefundActiveRoundBets() end
    self.simAsPlayer = want
    if self.simMode and FG.Games then
        local g = FG.Games.state.game
        local b = FG.Games.state.betCopper
        FG.Games:ResetLocalState()
        if want then
            FG.Games:StartSimAsPlayerTable(g, b)
        else
            FG.Games:ClaimHost(g, b)
        end
    end
    FG:FireCallback("STATE_UPDATED")
end

---------------------------------------------------------------------
-- Group Utilities
---------------------------------------------------------------------
function FG:IsInRealGroup()
    if IsInRaid and IsInRaid() then
        return true
    end
    if IsInGroup and IsInGroup() then
        return true
    end
    return false
end

function FG:IsInActiveGroup()
    if self.simMode then
        return true
    end
    return self:IsInRealGroup()
end

function FG:GetGroupType()
    if self.simMode then
        return "SIM"
    end
    if IsInRaid and IsInRaid() then
        return "RAID"
    elseif IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return "SOLO"
end

-- Channel for addon sync messages (C_ChatInfo.SendAddonMessage)
function FG:GetAddonChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if IsInRaid and IsInRaid() then
        return "RAID"
    end
    if IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return nil
end

-- Channel for visible chat announcements (Party or Raid chat)
function FG:GetAnnounceChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then
        return "INSTANCE_CHAT"
    end
    if IsInRaid and IsInRaid() then
        return "RAID"
    end
    if IsInGroup and IsInGroup() then
        return "PARTY"
    end
    return nil
end

-- Returns list of { fullName, shortName, unit, online, class }
function FG:GetGroupMembers()
    local members = {}
    local seen = {}
    local hidden = false

    local function addUnit(unit)
        if not UnitExists(unit) then return end
        local name, realm = UnitName(unit)
        if self:IsSecret(name, realm) then
            hidden = true
            return
        end
        if not name or name == UNKNOWNOBJECT or name == "Unknown" then return end
        local full
        if realm and realm ~= "" then
            full = name .. "-" .. (realm:gsub("[%s%-]", ""))
        else
            full = name .. "-" .. self:GetRealmNameSafe()
        end
        if seen[full] then return end
        seen[full] = true
        local _, class = UnitClass(unit)
        local online = UnitIsConnected(unit)
        table.insert(members, {
            fullName = full,
            shortName = name,
            unit = unit,
            online = (self:IsSecret(online) or online) and true or false,
            class = self:Readable(class),
        })
    end

    addUnit("player")

    if self.simMode then
        for i = 1, #self.SIM_BOTS do
            local b = self.SIM_BOTS[i]
            if not seen[b.fullName] then
                seen[b.fullName] = true
                table.insert(members, {
                    fullName = b.fullName,
                    shortName = b.shortName,
                    unit = nil,
                    online = true,
                    class = b.class,
                    isBot = true,
                })
            end
        end
        return members
    end

    if IsInRaid and IsInRaid() then
        local count = GetNumGroupMembers and GetNumGroupMembers() or 0
        for i = 1, count do
            addUnit("raid" .. i)
        end
    elseif IsInGroup and IsInGroup() then
        local count = (GetNumSubgroupMembers and GetNumSubgroupMembers()) or ((GetNumGroupMembers and GetNumGroupMembers() or 1) - 1)
        for i = 1, count do
            addUnit("party" .. i)
        end
    else
        self._lastRoster = nil
    end

    if hidden then
        -- Someone's name is secret right now, not gone: keep the last known roster so nobody "leaves" the table.
        for _, m in ipairs(self._lastRoster or {}) do
            if not seen[m.fullName] then
                seen[m.fullName] = true
                table.insert(members, {
                    fullName = m.fullName, shortName = m.shortName, unit = nil, online = m.online, class = m.class, remembered = true,
                })
            end
        end
    else
        self._lastRoster = members
    end
    return members
end

function FG:FindGroupUnitByName(targetName)
    if not targetName then return nil, nil end
    local normTarget = self:NormalizeName(targetName)
    if not normTarget then return nil, nil end
    local normLower = normTarget:lower()
    local shortLower = self:ShortName(normTarget):lower()
    local members = self:GetGroupMembers()
    local explicit = self:ShortName(targetName) ~= targetName
    -- Pass 1: Exact normalized fullName match (supports WoW Forever "First Last-Realm" names cleanly!)
    for i = 1, #members do
        if explicit and (members[i].fullName == normTarget or members[i].fullName:lower() == normLower) then
            return members[i].unit, members[i]
        end
    end
    -- Pass 2: Fallback shortName match (handles realm-string discrepancies in CHAT_MSG_ADDON on Classic/Forever!)
    if not explicit and shortLower ~= "" and shortLower ~= "?" then
        local matchUnit, matchMember, matchCount = nil, nil, 0
        for i = 1, #members do
            local ms = (members[i].shortName or self:ShortName(members[i].fullName)):lower()
            if ms == shortLower then
                matchUnit, matchMember = members[i].unit, members[i]
                matchCount = matchCount + 1
            end
        end
        if matchCount == 1 then
            return matchUnit, matchMember
        elseif matchCount > 1 then
            return nil, nil, true
        end
    end
    return nil, nil
end

-- Resolves any inbound sender name to the exact canonical fullName from GetGroupMembers() when present
function FG:ResolveGroupName(targetName)
    if not targetName then return nil end
    if self:ShortName(targetName) ~= targetName and self:IsMe(targetName) then return self:GetMyFullName() end
    local _, member, ambiguous = self:FindGroupUnitByName(targetName)
    if ambiguous then return nil end
    if member and member.fullName then
        return member.fullName
    end
    return self:NormalizeName(targetName)
end

-- Before taking a bet: a remembered name only shows who was here before names became secret.
function FG:IsPlayerVerifiedInGroup(targetName)
    local _, member = self:FindGroupUnitByName(targetName)
    return member ~= nil and not member.remembered
end

function FG:IsPlayerInGroup(targetName)
    local unit, member = self:FindGroupUnitByName(targetName)
    return (unit ~= nil) or (member ~= nil)
end

---------------------------------------------------------------------
-- Currency Formatting & Parsing (Copper-based)
---------------------------------------------------------------------
function FG:FormatMoney(copper, showSign)
    copper = math.floor(tonumber(copper) or 0)
    local neg = copper < 0
    local absVal = math.abs(copper)

    local g = math.floor(absVal / 10000)
    local s = math.floor((absVal % 10000) / 100)
    local c = absVal % 100

    local parts = {}
    if g > 0 then
        local gStr = (g >= 1000 and BreakUpLargeNumbers) and BreakUpLargeNumbers(g) or tostring(g)
        table.insert(parts, string.format("%s|cFFF2CF6Bg|r", gStr))
    end
    if s > 0 then
        table.insert(parts, string.format("%d|cFFC7C7CFs|r", s))
    end
    if c > 0 or #parts == 0 then
        table.insert(parts, string.format("%d|cFFE09D65c|r", c))
    end

    local str = table.concat(parts, " ")
    if showSign then
        if neg then
            return "|cFFEC6A66-|r" .. str
        elseif copper > 0 then
            return "|cFF45D486+|r" .. str
        end
    elseif neg then
        return "|cFFEC6A66-|r" .. str
    end
    return str
end

-- Modern UI currency display with native coin icons (fallbacks safely on all Classic clients)
function FG:FormatMoneyUI(copper, showSign, iconSize)
    copper = math.floor(tonumber(copper) or 0)
    local neg = copper < 0
    local absVal = math.abs(copper)
    local sz = iconSize or 12

    local g = math.floor(absVal / 10000)
    local s = math.floor((absVal % 10000) / 100)
    local c = absVal % 100

    local gIcon = string.format("|TInterface\\MoneyFrame\\UI-GoldIcon:%d:%d:2:0|t", sz, sz)
    local sIcon = string.format("|TInterface\\MoneyFrame\\UI-SilverIcon:%d:%d:2:0|t", sz, sz)
    local cIcon = string.format("|TInterface\\MoneyFrame\\UI-CopperIcon:%d:%d:2:0|t", sz, sz)

    local parts = {}
    if g > 0 then
        local gStr = (g >= 1000 and BreakUpLargeNumbers) and BreakUpLargeNumbers(g) or tostring(g)
        table.insert(parts, gStr .. gIcon)
    end
    if s > 0 then
        table.insert(parts, tostring(s) .. sIcon)
    end
    if c > 0 or #parts == 0 then
        table.insert(parts, tostring(c) .. cIcon)
    end

    local body = table.concat(parts, " ")
    if showSign then
        if neg then
            return "|cFFEC6A66-" .. body .. "|r"
        elseif copper > 0 then
            return "|cFF45D486+" .. body .. "|r"
        end
    elseif neg then
        return "|cFFEC6A66-" .. body .. "|r"
    end
    return body
end

-- Resolve a player's WoW class color (RGB 0..1) from live group or Sim bots
function FG:GetClassColorRGB(fullName)
    if fullName then
        local norm = self:NormalizeName(fullName)
        local members = self:GetGroupMembers()
        for i = 1, #members do
            if members[i].fullName == norm and members[i].class then
                local cc = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[members[i].class])
                    or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[members[i].class])
                if cc then
                    return cc.r, cc.g, cc.b
                end
            end
        end
    end
    return 0.910, 0.918, 0.941
end

-- Plain-text formatting for Party/Raid chat (no color escape codes!)
function FG:FormatMoneyPlain(copper, showSign)
    copper = math.floor(tonumber(copper) or 0)
    local neg = copper < 0
    local absVal = math.abs(copper)

    local g = math.floor(absVal / 10000)
    local s = math.floor((absVal % 10000) / 100)
    local c = absVal % 100

    local parts = {}
    if g > 0 then table.insert(parts, g .. "g") end
    if s > 0 then table.insert(parts, s .. "s") end
    if c > 0 or #parts == 0 then table.insert(parts, c .. "c") end

    local str = table.concat(parts, " ")
    if showSign then
        if neg then return "-" .. str end
        if copper > 0 then return "+" .. str end
    elseif neg then
        return "-" .. str
    end
    return str
end

FG.MAX_COPPER = 99999999999 -- Largest amount any client can hold: 9,999,999g 99s 99c

local function ClampCopper(copper)
    if copper ~= copper then return 0 end
    return math.min(FG.MAX_COPPER, math.max(0, math.floor(copper + 0.5)))
end

-- Parses "10", "10.5", "1,500g", "10g", "5g 25s", "50s", "1g 20s 5c" -> copper integer
function FG:ParseGoldInput(text)
    if type(text) == "number" then
        return ClampCopper(text * 10000)
    end
    if type(text) ~= "string" then return 0 end
    local trimmed = text:match("^%s*(.-)%s*$"):lower()
    if trimmed == "" then return 0 end

    -- Drop thousands separators: "1,500g" must not read as 500g
    local n
    repeat trimmed, n = trimmed:gsub("(%d),(%d%d%d)%f[%D]", "%1%2") until n == 0

    -- Plain number means gold (e.g. "10" -> 10g, "2.5" -> 2g 50s)
    local numOnly = tonumber(trimmed)
    if numOnly then
        return ClampCopper(numOnly * 10000)
    end

    -- Read each unit once. Anything left over ("1,5g", "1 500g") is unclear, so reject it
    -- instead of betting a different amount than the player typed.
    local total = 0
    for _, unit in ipairs({ { "(%d+%.?%d*)%s*g[old]*", 10000 }, { "(%d+%.?%d*)%s*s[ilver]*", 100 }, { "(%d+)%s*c[oper]*", 1 } }) do
        trimmed = trimmed:gsub(unit[1], function(amount)
            total = total + (tonumber(amount) or 0) * unit[2]
            return " "
        end, 1)
    end
    if trimmed:find("%S") then return 0 end
    return ClampCopper(total)
end

---------------------------------------------------------------------
-- Timer & UI Helpers
---------------------------------------------------------------------
function FG:After(delay, fn)
    if C_Timer and C_Timer.After then
        C_Timer.After(delay, fn)
    else
        fn()
    end
end

function FG:NewTicker(interval, fn, iterations)
    if C_Timer and C_Timer.NewTicker then
        return C_Timer.NewTicker(interval, fn, iterations)
    end
    return nil
end

function FG:CreateBackdropFrame(frameType, name, parent, extraTemplates)
    local templates = extraTemplates
    if BackdropTemplateMixin then
        if templates and templates ~= "" then
            templates = templates .. ",BackdropTemplate"
        else
            templates = "BackdropTemplate"
        end
    end
    return CreateFrame(frameType, name, parent, templates)
end

function FG:ApplyBackdrop(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(bgR or 0.05, bgG or 0.06, bgB or 0.08, bgA or 0.96)
    frame:SetBackdropBorderColor(borderR or 1, borderG or 1, borderB or 1, borderA or 0.12)
end

function FG:ApplyInnerBackdrop(frame)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = false,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(0.04, 0.05, 0.07, 0.9)
    frame:SetBackdropBorderColor(0.28, 0.26, 0.22, 0.85)
end

---------------------------------------------------------------------
-- Serialization Helpers (Safe for WoW 255-byte Addon Messages)
---------------------------------------------------------------------
function FG:EscapeField(str)
    str = tostring(str or "")
    str = str:gsub("%%", "%%25")
    str = str:gsub("|", "%%7C")
    str = str:gsub(";", "%%3B")
    str = str:gsub(",", "%%2C")
    str = str:gsub(":", "%%3A")
    str = str:gsub("\n", " ")
    return str
end

function FG:UnescapeField(str)
    if not str then return "" end
    str = str:gsub("%%3A", ":")
    str = str:gsub("%%2C", ",")
    str = str:gsub("%%3B", ";")
    str = str:gsub("%%7C", "|")
    str = str:gsub("%%25", "%%")
    return str
end

function FG:Split(str, sep)
    local out = {}
    if not str or str == "" then return out end
    local start = 1
    while true do
        local idx = string.find(str, sep, start, true)
        if not idx then
            table.insert(out, string.sub(str, start))
            break
        end
        table.insert(out, string.sub(str, start, idx - 1))
        start = idx + #sep
    end
    return out
end

---------------------------------------------------------------------
-- SavedVariables Initialization
---------------------------------------------------------------------
local DB_DEFAULTS = {
    settings = {
        announceChat = true,
        stealthMode = false,       -- Mute ALL party/raid chat messages (addon comms only)
        hideOnCombat = false,      -- Auto-hide windows & pause games when you or a member enters combat
        autoFillTrade = true,
        sounds = true,
        lastGame = "TUG",
        defaultBetCopper = 100000, -- 10g
        bjRules = "CASINO",
        deathrollMax = 0,          -- 0 = Auto (100x Bet), or fixed 100 / 500 / 1000 / 5000 / 10000
        deathrollMode = "ELIM",    -- "ELIM" (Last Man Standing) | "SUDDEN" (Sudden Death)
        battleMatchup = 1,
        pokerMaxDiscard = 3,       -- 3 (Classic) or 5 (Open Draw)
        pokerHostPlays = true,     -- Host sits in Hold'em by default; toggleable to Dealer Only in Lobby
        pvpRakePct = 0,            -- Optional transparent host rake on PvP pots: 0, 2, or 5%
        minimapAngle = 215,
        mainPos = nil,
        statsPos = nil,
    },
    chars = {},
    migratedToChars = false,
}

local function CopyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then
                dst[k] = {}
            end
            CopyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function FG:InitDB()
    if type(GambleMateDB) ~= "table" then
        GambleMateDB = {}
    end
    CopyDefaults(GambleMateDB, DB_DEFAULTS)
    self.db = GambleMateDB

    -- One-time migration from v1 top-level DB to per-character namespaced DB
    if not self.db.migratedToChars then
        local hasLegacy = (type(self.db.players) == "table" and next(self.db.players) ~= nil)
            or (type(self.db.history) == "table" and #self.db.history > 0)
        if hasLegacy then
            local c = self:GetCharDB()
            if type(self.db.players) == "table" then c.players = self.db.players end
            if type(self.db.games) == "table" then
                for gk, gv in pairs(self.db.games) do c.games[gk] = gv end
            end
            if type(self.db.summary) == "table" then c.summary = self.db.summary end
            if type(self.db.history) == "table" then c.history = self.db.history end
            self.db.players = nil
            self.db.games = nil
            self.db.summary = nil
            self.db.history = nil
        end
        self.db.migratedToChars = true
    end
end

function FG:SaveSetting(key, val)
    if self.db and self.db.settings and key then
        self.db.settings[key] = val
    end
end

function FG:GetSetting(key, fallback)
    if self.db and self.db.settings and self.db.settings[key] ~= nil then
        return self.db.settings[key]
    end
    return fallback
end

---------------------------------------------------------------------
-- Stealth Mode & Hide/Pause on Combat Engine
---------------------------------------------------------------------
FG._inCombatState = false
FG._playerInCombat = false
FG._combatantName = nil
FG._combatClearSeq = 0
FG._combatWatcher = nil
FG._simCombatActive = false

function FG:IsStealthMode()
    return self:GetSetting("stealthMode", false) and true or false
end

function FG:SetStealthMode(enabled, silent)
    local val = enabled and true or false
    self:SaveSetting("stealthMode", val)
    if not silent then
        if val then
            self:Print(self.COLORS.BLUE .. "Stealth Mode ON|r — all Party/Raid chat messages are muted (syncs silently via addon comms).")
        else
            self:Print(self.COLORS.GOLD .. "Stealth Mode OFF|r — normal chat announcement settings restored.")
        end
    end
    self:FireCallback("SETTINGS_UPDATED")
    self:FireCallback("STATE_UPDATED")
end

function FG:IsHideOnCombat()
    return self:GetSetting("hideOnCombat", false) and true or false
end

function FG:SetHideOnCombat(enabled, silent)
    local val = enabled and true or false
    self:SaveSetting("hideOnCombat", val)
    self:EnsureCombatWatcher()
    local prevCombat = self._inCombatState
    self:EvaluateCombatState(true)
    if val and self._inCombatState and prevCombat then
        -- Already in combat when toggled ON: immediately hide & pause!
        self:FireCallback("COMBAT_STATE_CHANGED", true, self._combatantName)
    elseif not val then
        -- Toggled OFF: restore any window that was hidden by combat
        self:FireCallback("COMBAT_STATE_CHANGED", false, nil)
    end
    if not silent then
        if val then
            self:Print(self.COLORS.BLUE .. "Hide & Pause on Combat ON|r — windows auto-hide and active games pause whenever you or a member enters combat.")
        else
            self:Print(self.COLORS.GOLD .. "Hide & Pause on Combat OFF|r.")
        end
    end
    self:FireCallback("SETTINGS_UPDATED")
    self:FireCallback("STATE_UPDATED")
end

function FG:ToggleSimCombat(forceState)
    if not self.simMode then
        self:PrintError("Sim Combat test is only available in Simulator Mode (/gmate sim).")
        return
    end
    if forceState ~= nil then
        self._simCombatActive = forceState and true or false
    else
        self._simCombatActive = not self._simCombatActive
    end
    self:EvaluateCombatState(true)
end

local function IsUnitFighting(unit)
    return FG:Readable(UnitAffectingCombat(unit)) and true or false
end

-- Detects whether YOU, any table member, or any nearby visible party/raid member is currently in combat.
function FG:FindGroupCombatant()
    if self.simMode and self._simCombatActive then
        return "Thrall Doomhammer-SimBot"
    end
    if self._playerInCombat or (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and IsUnitFighting("player")) then
        return self:GetMyFullName()
    end
    if not UnitAffectingCombat or not self:IsInRealGroup() then
        return nil
    end

    -- Priority 1: Anyone seated at the active gambling table
    if self.Games and self.Games:HasActiveSession() and self.Games.state and self.Games.state.players then
        for i = 1, #self.Games.state.players do
            local p = self.Games.state.players[i]
            if p and p.name and not self:IsMe(p.name) then
                local unit = self:FindGroupUnitByName(p.name)
                if unit and IsUnitFighting(unit) then
                    return p.name
                end
            end
        end
    end

    -- Priority 2: Any nearby visible party/raid member (catches tank pulling trash/boss before raid combat ticks!)
    if IsInRaid and IsInRaid() then
        local n = GetNumGroupMembers and GetNumGroupMembers() or 0
        for i = 1, n do
            local u = "raid" .. i
            -- Your own raid unit needs no exclusion: your combat was ruled out above.
            if UnitExists(u) and (not UnitIsVisible or FG:Readable(UnitIsVisible(u))) and IsUnitFighting(u) then
                local nm = self:NormalizeName(GetUnitName and GetUnitName(u, true) or UnitName(u))
                if nm then return nm end
            end
        end
    elseif IsInGroup and IsInGroup() then
        local n = GetNumSubgroupMembers and GetNumSubgroupMembers() or 4
        for i = 1, n do
            local u = "party" .. i
            if UnitExists(u) and (not UnitIsVisible or FG:Readable(UnitIsVisible(u))) and IsUnitFighting(u) then
                local nm = self:NormalizeName(GetUnitName and GetUnitName(u, true) or UnitName(u))
                if nm then return nm end
            end
        end
    end
    return nil
end

function FG:IsAnyMemberInCombat()
    return self._inCombatState and true or false, self._combatantName
end

function FG:EvaluateCombatState(immediate)
    local who = self:FindGroupCombatant()
    local nowInCombat = (who ~= nil)
    if nowInCombat then
        self._combatClearSeq = (self._combatClearSeq or 0) + 1
        local was = self._inCombatState
        local prevWho = self._combatantName
        self._inCombatState = true
        self._combatantName = who
        if not was then
            self:EnsureCombatWatcher()
        end
        if not was or prevWho ~= who then
            self:FireCallback("COMBAT_STATE_CHANGED", true, who)
        end
    else
        if self._inCombatState then
            if immediate then
                self._combatClearSeq = (self._combatClearSeq or 0) + 1
                self._inCombatState = false
                self._combatantName = nil
                self:FireCallback("COMBAT_STATE_CHANGED", false, nil)
                self:EnsureCombatWatcher()
            else
                -- Brief 0.45s debounce prevents flicker during feign-death / chain-pull drops
                local seq = (self._combatClearSeq or 0) + 1
                self._combatClearSeq = seq
                self:After(0.45, function()
                    if self._combatClearSeq ~= seq then return end
                    if self:FindGroupCombatant() ~= nil then return end
                    if self._inCombatState then
                        self._inCombatState = false
                        self._combatantName = nil
                        self:FireCallback("COMBAT_STATE_CHANGED", false, nil)
                        self:EnsureCombatWatcher()
                    end
                end)
            end
        end
    end
end

function FG:EnsureCombatWatcher()
    local need = self:IsHideOnCombat() or self._inCombatState
    if need then
        if not self._combatWatcher then
            self._combatWatcher = self:NewTicker(0.50, function()
                if not self:IsHideOnCombat() and not self._inCombatState then
                    if self._combatWatcher and self._combatWatcher.Cancel then
                        self._combatWatcher:Cancel()
                    end
                    self._combatWatcher = nil
                    return
                end
                self:EvaluateCombatState(false)
            end)
        end
    else
        if self._combatWatcher and self._combatWatcher.Cancel then
            self._combatWatcher:Cancel()
        end
        self._combatWatcher = nil
    end
end

---------------------------------------------------------------------
-- Core Addon Lifecycle Frame
---------------------------------------------------------------------
local coreFrame = CreateFrame("Frame", "GambleMateCoreFrame")
coreFrame:RegisterEvent("ADDON_LOADED")
coreFrame:RegisterEvent("PLAYER_LOGIN")
coreFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
coreFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
coreFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
coreFrame:RegisterEvent("UNIT_FLAGS")

coreFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        FG:InitDB()
        if FG.Comm and FG.Comm.Init then FG.Comm:Init() end
        if FG.Ledger and FG.Ledger.Init then FG.Ledger:Init() end
        if FG.Games and FG.Games.Init then FG.Games:Init() end
        if FG.Trade and FG.Trade.Init then FG.Trade:Init() end
        if FG.UI_Main and FG.UI_Main.Init then FG.UI_Main:Init() end
        if FG.UI_Stats and FG.UI_Stats.Init then FG.UI_Stats:Init() end
        if FG.UI_Minimap and FG.UI_Minimap.Init then FG.UI_Minimap:Init() end
        FG:EnsureCombatWatcher()
        FG:Print("v" .. FG.VERSION .. " loaded! Type " .. FG.COLORS.BLUE .. "/gmate|r to open the table or " .. FG.COLORS.BLUE .. "/gmate stats|r for your ledger.")
    elseif event == "PLAYER_LOGIN" then
        FG:EnsureCombatWatcher()
        FG:EvaluateCombatState(true)
        if FG.Comm and FG.Comm.PingGroup then
            FG:After(2, function()
                if FG:IsInActiveGroup() then
                    FG.Comm:PingGroup()
                end
            end)
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        FG:FireCallback("GROUP_CHANGED")
        FG:EvaluateCombatState(false)
    elseif event == "PLAYER_REGEN_DISABLED" then
        FG._playerInCombat = true
        FG:EvaluateCombatState(false)
    elseif event == "PLAYER_REGEN_ENABLED" then
        FG._playerInCombat = false
        FG:EvaluateCombatState(false)
    elseif event == "UNIT_FLAGS" then
        if FG:IsSecret(arg1) then return end
        if arg1 == "player" or (type(arg1) == "string" and (arg1:sub(1, 5) == "party" or arg1:sub(1, 4) == "raid")) then
            if FG:IsHideOnCombat() or FG._inCombatState then
                FG:EvaluateCombatState(false)
            end
        end
    end
end)

---------------------------------------------------------------------
-- Slash Commands
---------------------------------------------------------------------
SLASH_GAMBLEMATE1 = "/gmate"
SLASH_GAMBLEMATE2 = "/gamble"
SLASH_GAMBLEMATE3 = "/gamblemate"

SlashCmdList["GAMBLEMATE"] = function(input)
    local cmd = (input or ""):match("^%s*(%S*)"):lower()
    if cmd == "" or cmd == "show" or cmd == "toggle" then
        if FG.UI_Main then FG.UI_Main:Toggle() end
    elseif cmd == "hide" then
        if FG.UI_Main then FG.UI_Main:Hide() end
    elseif cmd == "stats" or cmd == "ledger" or cmd == "history" then
        if FG.UI_Stats then FG.UI_Stats:Toggle() end
    elseif cmd == "host" then
        if FG.UI_Main then FG.UI_Main:Show() end
        if FG.Games and FG.Games:HasActiveSession() then
            FG:PrintError("Close the current table before hosting another.")
        elseif FG.Games then
            FG.Games:ClaimHost()
        end
    elseif cmd == "sync" or cmd == "ping" then
        if FG.Comm then FG.Comm:PingGroup(true) end
    elseif cmd == "debugsync" then
        if FG.Comm then FG.Comm:ToggleDebugSync() end
    elseif cmd == "pay" or cmd == "trade" then
        if FG.Trade then FG.Trade:TradeNextPending() end
    elseif cmd == "chat" or cmd == "post" then
        if FG.Games then FG.Games:AnnounceSummary() end
    elseif cmd == "stealth" or cmd == "silent" then
        FG:SetStealthMode(not FG:IsStealthMode())
    elseif cmd == "combat" or cmd == "hidecombat" then
        FG:SetHideOnCombat(not FG:IsHideOnCombat())
    elseif cmd == "resume" or cmd == "unpause" then
        if FG.Games then FG.Games:ForceResumeCombat() end
    elseif cmd == "simcombat" then
        FG:ToggleSimCombat()
    elseif cmd == "sim" or cmd == "test" or cmd == "solo" then
        local arg = (input or ""):match("^%s*%S+%s+(%d+)")
        local sz = arg and tonumber(arg) or nil
        if sz then
            FG:ToggleSimMode(true, sz, false)
        else
            FG:ToggleSimMode(FG.simAsPlayer or nil, nil, false)
        end
    elseif cmd == "simplayer" or cmd == "player" or cmd == "simp" then
        local arg = (input or ""):match("^%s*%S+%s+(%d+)")
        local sz = arg and tonumber(arg) or nil
        FG:ToggleSimMode(true, sz, true)
    else
        FG:Print("Commands:")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate|r - Toggle main gambling table")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate sim [4|10|20|40]|r - Solo Simulator as Host")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate simplayer [4|10|20|40]|r - Solo Simulator as a regular Player (Host: Jaina)")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate stats|r - Toggle Win/Loss & Ledger window")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate host|r - Open table and claim Host")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate sync|r - Ping & sync with group members")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate pay|r - Open trade with next winner / host")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate post|r - Post current payout summary to Party/Raid chat")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate stealth|r - Toggle Stealth Mode (mutes all Party/Raid chat)")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate combat|r - Toggle Hide & Pause on Combat")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate resume|r - Force-resume table if stuck paused in combat")
    end
end
