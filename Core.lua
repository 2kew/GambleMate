-- Gamble Mate: Core namespace, utilities, SavedVariables, and slash commands
local ADDON_NAME, FG = ...
_G.GambleMate = FG

FG.NAME = "Gamble Mate"
FG.VERSION = "2.2.1"
FG.PREFIX = "GMATE"

-- Game identifiers
FG.GAMES = {
    BLACKJACK = "BLACKJACK",
    POKER     = "POKER",
    DICE      = "DICE",
    DEATHROLL = "DEATHROLL",
    SLOTS     = "SLOTS",
    BATTLE    = "BATTLE",
    RACE      = "RACE",
}

FG.GAME_INFO = {
    BLACKJACK = {
        id = "BLACKJACK",
        name = "Blackjack (21)",
        display = "Blackjack",
        short = "21",
        tagline = "Beat the dealer to 21",
        icon = "Interface\\Icons\\INV_Misc_Gem_Diamond_01",
        desc = "Beat Dealer to 21. Choose Casino, Vegas, or Classic rules.",
        minPlayers = 1,
        houseGame = true,
    },
    POKER = {
        id = "POKER",
        name = "Texas Hold'em",
        display = "Texas Hold'em",
        short = "Hold'em",
        tagline = "Bet, raise or fold",
        icon = "Interface\\Icons\\INV_Misc_Gem_Ruby_01",
        desc = "2 hole cards + 5 community cards (Flop, Turn, River). Check, Call, Bet/Raise, or Fold!",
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
        desc = "Server /roll 1-1000. Highest roll takes the pot.",
        minPlayers = 2,
        houseGame = false,
    },
    DEATHROLL = {
        id = "DEATHROLL",
        name = "Deathroll",
        display = "Deathroll",
        short = "Deathroll",
        tagline = "Roll a 1 and you're out",
        icon = "Interface\\Icons\\INV_Misc_Bone_Skull_01",
        desc = "Server /roll 1-N down to 1. Last man standing (or survivors) take the pot!",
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
        BATTLE_PARRY = SK.UI_BAG_SORTING_01 or 1184,
        RACE_SURGE   = SK.IG_ABILITY_PAGE_TURN or 836,
        RACE_STUMBLE = SK.UI_BAG_SORTING_01 or 1184,
        WIN          = SK.IG_QUEST_COMPLETE or 878,
        JACKPOT      = SK.LEVELUP or 888,
        LOSE         = SK.IG_QUEST_FAILED or 846,
    }

    local id = map[key]
    if id then
        pcall(PlaySound, id, "SFX")
    end
end

FG.GAME_ORDER = { "BLACKJACK", "POKER", "DICE", "DEATHROLL", "SLOTS", "BATTLE", "RACE" }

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
function FG:GetRealmNameSafe()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if realm and realm ~= "" then
        return realm
    end
    realm = GetRealmName and GetRealmName() or "Realm"
    return (realm:gsub("[%s%-]", ""))
end

function FG:NormalizeName(name)
    if not name or name == "" then return nil end
    local short, realm = name:match("^([^%-]+)%-(.+)$")
    if short and realm then
        return short .. "-" .. (realm:gsub("[%s%-]", ""))
    end
    return name .. "-" .. self:GetRealmNameSafe()
end

function FG:ShortName(name)
    if not name or name == "" then return "?" end
    return (name:match("^([^%-]+)")) or name
end

function FG:GetMyFullName()
    local name, realm = UnitName("player")
    if not name then return "Player-" .. self:GetRealmNameSafe() end
    if realm and realm ~= "" then
        return name .. "-" .. (realm:gsub("[%s%-]", ""))
    end
    return name .. "-" .. self:GetRealmNameSafe()
end

function FG:IsMe(name)
    if not name then return false end
    return self:NormalizeName(name) == self:GetMyFullName()
end

---------------------------------------------------------------------
-- Solo Simulator Mode (Test 4-, 10-, 20-, or 40-man raids solo!)
---------------------------------------------------------------------
FG.simMode = false
FG.SIM_SIZE_PRESETS = { 4, 10, 20, 40 }
FG.simSize = 4

-- 39 iconic Azeroth bots (+ you = up to full 40-man raid!)
FG.SIM_BOT_POOL = {
    { fullName = "Jaina-SimBot",       shortName = "Jaina",       class = "MAGE",    defaultPaid = true  },
    { fullName = "Uther-SimBot",       shortName = "Uther",       class = "PALADIN", defaultPaid = true  },
    { fullName = "Sylvanas-SimBot",    shortName = "Sylvanas",    class = "HUNTER",  defaultPaid = false },
    { fullName = "Thrall-SimBot",      shortName = "Thrall",      class = "SHAMAN",  defaultPaid = true  },
    { fullName = "Bolvar-SimBot",      shortName = "Bolvar",      class = "PALADIN", defaultPaid = true  },
    { fullName = "Varian-SimBot",      shortName = "Varian",      class = "WARRIOR", defaultPaid = true  },
    { fullName = "Tirion-SimBot",      shortName = "Tirion",      class = "PALADIN", defaultPaid = true  },
    { fullName = "Khadgar-SimBot",     shortName = "Khadgar",     class = "MAGE",    defaultPaid = true  },
    { fullName = "Malfurion-SimBot",   shortName = "Malfurion",   class = "DRUID",   defaultPaid = true  },
    { fullName = "Tyrande-SimBot",     shortName = "Tyrande",     class = "PRIEST",  defaultPaid = true  },
    { fullName = "Cairne-SimBot",      shortName = "Cairne",      class = "WARRIOR", defaultPaid = true  },
    { fullName = "Voljin-SimBot",      shortName = "Voljin",      class = "HUNTER",  defaultPaid = true  },
    { fullName = "Grom-SimBot",        shortName = "Grom",        class = "WARRIOR", defaultPaid = true  },
    { fullName = "Saurfang-SimBot",    shortName = "Saurfang",    class = "WARRIOR", defaultPaid = true  },
    { fullName = "Rhonin-SimBot",      shortName = "Rhonin",      class = "MAGE",    defaultPaid = true  },
    { fullName = "Kaelthas-SimBot",    shortName = "Kaelthas",    class = "MAGE",    defaultPaid = true  },
    { fullName = "Illidan-SimBot",     shortName = "Illidan",     class = "ROGUE",   defaultPaid = true  },
    { fullName = "Maiev-SimBot",       shortName = "Maiev",       class = "ROGUE",   defaultPaid = true  },
    { fullName = "Akama-SimBot",       shortName = "Akama",       class = "SHAMAN",  defaultPaid = true  },
    { fullName = "Anduin-SimBot",      shortName = "Anduin",      class = "PRIEST",  defaultPaid = true  },
    { fullName = "Velen-SimBot",       shortName = "Velen",       class = "PRIEST",  defaultPaid = true  },
    { fullName = "Baine-SimBot",       shortName = "Baine",       class = "WARRIOR", defaultPaid = true  },
    { fullName = "Garrosh-SimBot",     shortName = "Garrosh",     class = "WARRIOR", defaultPaid = true  },
    { fullName = "Rexxar-SimBot",      shortName = "Rexxar",      class = "HUNTER",  defaultPaid = true  },
    { fullName = "Chen-SimBot",        shortName = "Chen",        class = "DRUID",   defaultPaid = true  },
    { fullName = "Brann-SimBot",       shortName = "Brann",       class = "HUNTER",  defaultPaid = true  },
    { fullName = "Magni-SimBot",       shortName = "Magni",       class = "WARRIOR", defaultPaid = true  },
    { fullName = "Muradin-SimBot",     shortName = "Muradin",     class = "WARRIOR", defaultPaid = true  },
    { fullName = "Mekkatorque-SimBot", shortName = "Mekkatorque", class = "MAGE",    defaultPaid = true  },
    { fullName = "Gallywix-SimBot",    shortName = "Gallywix",    class = "ROGUE",   defaultPaid = true  },
    { fullName = "Katrana-SimBot",     shortName = "Katrana",     class = "WARLOCK", defaultPaid = true  },
    { fullName = "Benedictus-SimBot",  shortName = "Benedictus",  class = "PRIEST",  defaultPaid = true  },
    { fullName = "Mograine-SimBot",    shortName = "Mograine",    class = "PALADIN", defaultPaid = true  },
    { fullName = "Whitemane-SimBot",   shortName = "Whitemane",   class = "PRIEST",  defaultPaid = true  },
    { fullName = "VanCleef-SimBot",    shortName = "VanCleef",    class = "ROGUE",   defaultPaid = true  },
    { fullName = "Turalyon-SimBot",    shortName = "Turalyon",    class = "PALADIN", defaultPaid = true  },
    { fullName = "Alleria-SimBot",     shortName = "Alleria",     class = "HUNTER",  defaultPaid = true  },
    { fullName = "Lorthemar-SimBot",   shortName = "Lorthemar",   class = "HUNTER",  defaultPaid = true  },
    { fullName = "Chromie-SimBot",     shortName = "Chromie",     class = "WARLOCK", defaultPaid = true  },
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

function FG:ToggleSimMode(forceState, optionalSize)
    if optionalSize then
        self:SetSimSize(optionalSize, true)
    elseif self.db and self.db.settings and self.db.settings.simSize then
        RebuildActiveSimBots(self.db.settings.simSize)
    end

    local nextState = (forceState ~= nil) and (forceState and true or false) or (not self.simMode)
    if nextState == self.simMode then
        if self.simMode and optionalSize then
            if FG.Games and FG.Games.SyncSimLobbyRoster then FG.Games:SyncSimLobbyRoster() end
            FG:Print(string.format("%sSimulator Raid Size:|r %d players (You + %d bots).", FG.COLORS.PURPLE, self.simSize, #self.SIM_BOTS))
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
        FG:Print(string.format("%sSolo Simulator Mode ON (%d-man)!|r Sandboxed Bank & Ledger active (You + %d bots). Click the violet SIM pill or type %s/gmate sim 10|r / %s20|r / %s40|r to scale raid size!",
            FG.COLORS.PURPLE, self.simSize, #self.SIM_BOTS, FG.COLORS.BLUE, FG.COLORS.BLUE, FG.COLORS.BLUE))
        if FG.UI_Main then FG.UI_Main:Show() end
    else
        if FG.Games and FG.Games:HasActiveSession() then
            FG.Games:ResetLocalState()
        end
        self.simMode = false
        self._simCharDB = nil
        FG:Print(FG.COLORS.ORANGE .. "Solo Simulator Mode OFF.|r Back to live Party/Raid mode.")
    end
    FG:FireCallback("GROUP_CHANGED")
    FG:FireCallback("LEDGER_UPDATED")
    FG:FireCallback("STATE_UPDATED")
end

---------------------------------------------------------------------
-- Group Utilities
---------------------------------------------------------------------
function FG:IsInActiveGroup()
    if self.simMode then
        return true
    end
    if IsInRaid and IsInRaid() then
        return true
    end
    if IsInGroup and IsInGroup() then
        return true
    end
    return false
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

    local function addUnit(unit)
        if not UnitExists(unit) then return end
        local name, realm = UnitName(unit)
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
        table.insert(members, {
            fullName = full,
            shortName = name,
            unit = unit,
            online = UnitIsConnected(unit) and true or false,
            class = class,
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
    end

    return members
end

function FG:FindGroupUnitByName(targetName)
    if not targetName then return nil, nil end
    local normTarget = self:NormalizeName(targetName)
    local members = self:GetGroupMembers()
    -- Strict exact normalized fullName match ONLY (prevents cross-realm short-name collisions!)
    for i = 1, #members do
        if members[i].fullName == normTarget then
            return members[i].unit, members[i]
        end
    end
    return nil, nil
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

-- Parses "10", "10.5", "10g", "5g 25s", "50s", "1g 20s 5c" -> copper integer
function FG:ParseGoldInput(text)
    if type(text) == "number" then
        return math.max(0, math.floor(text * 10000 + 0.5))
    end
    if type(text) ~= "string" then return 0 end
    local trimmed = text:match("^%s*(.-)%s*$"):lower()
    if trimmed == "" then return 0 end

    -- Plain number means gold (e.g. "10" -> 10g, "2.5" -> 2g 50s)
    local numOnly = tonumber(trimmed)
    if numOnly then
        return math.max(0, math.floor(numOnly * 10000 + 0.5))
    end

    local g = tonumber(trimmed:match("(%d+%.?%d*)%s*g")) or 0
    local s = tonumber(trimmed:match("(%d+%.?%d*)%s*s")) or 0
    local c = tonumber(trimmed:match("(%d+)%s*c")) or 0

    local total = math.floor(g * 10000 + s * 100 + c + 0.5)
    return math.max(0, total)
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
        autoFillTrade = true,
        sounds = true,
        lastGame = "BLACKJACK",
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
-- Core Addon Lifecycle Frame
---------------------------------------------------------------------
local coreFrame = CreateFrame("Frame", "GambleMateCoreFrame")
coreFrame:RegisterEvent("ADDON_LOADED")
coreFrame:RegisterEvent("PLAYER_LOGIN")
coreFrame:RegisterEvent("GROUP_ROSTER_UPDATE")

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
        FG:Print("v" .. FG.VERSION .. " loaded! Type " .. FG.COLORS.BLUE .. "/gmate|r to open the table or " .. FG.COLORS.BLUE .. "/gmate stats|r for your ledger.")
    elseif event == "PLAYER_LOGIN" then
        if FG.Comm and FG.Comm.PingGroup then
            FG:After(2, function()
                if FG:IsInActiveGroup() then
                    FG.Comm:PingGroup()
                end
            end)
        end
    elseif event == "GROUP_ROSTER_UPDATE" then
        FG:FireCallback("GROUP_CHANGED")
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
        if FG.Games then FG.Games:ClaimHost() end
    elseif cmd == "sync" or cmd == "ping" then
        if FG.Comm then FG.Comm:PingGroup(true) end
    elseif cmd == "pay" or cmd == "trade" then
        if FG.Trade then FG.Trade:TradeNextPending() end
    elseif cmd == "chat" or cmd == "post" then
        if FG.Games then FG.Games:AnnounceSummary() end
    elseif cmd == "sim" or cmd == "test" or cmd == "solo" then
        local arg = (input or ""):match("^%s*%S+%s+(%d+)")
        local sz = arg and tonumber(arg) or nil
        if sz then
            FG:ToggleSimMode(true, sz)
        else
            FG:ToggleSimMode()
        end
    else
        FG:Print("Commands:")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate|r - Toggle main gambling table")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate sim [4|10|20|40]|r - Solo Simulator (party, 10-, 20-, or 40-man raid!)")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate stats|r - Toggle Win/Loss & Ledger window")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate host|r - Open table and claim Host")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate sync|r - Ping & sync with group members")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate pay|r - Open trade with next winner / host")
        FG:Print("  " .. FG.COLORS.BLUE .. "/gmate post|r - Post current payout summary to Party/Raid chat")
    end
end
