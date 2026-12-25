-- Gamble Mate v2.0: Hardened Host-Authoritative Game Engine
-- Features: Table Bank (Chip-Stack), Native Server /roll (High Roll & Deathroll),
-- Private WHISPER 5-Card Draw Poker, Blackjack Dealer Peek & Honest Edge Presets,
-- Optional Transparent PvP Rake, Host Liquidity Checks, & Persistent Reload Recovery.
local _, FG = ...

local Games = {}
FG.Games = Games

---------------------------------------------------------------------
-- Cards, Slots, & Battle Arena Tables
---------------------------------------------------------------------
local SUITS = { "S", "H", "D", "C" }
local RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }

Games.SUIT_DISPLAY = {
    S = { sym = "S", label = "Spades",   color = "|cFFCCCCCC" },
    H = { sym = "H", label = "Hearts",   color = "|cFFFF5555" },
    D = { sym = "D", label = "Diamonds", color = "|cFFFF7755" },
    C = { sym = "C", label = "Clubs",    color = "|cFF99DDAA" },
}

-- Slot Machine Symbol Table (exact 216-combo math: 93.0045% RTP, 6.9955% edge, 53.86% hit rate)
Games.SLOT_SYMBOLS = {
    { id = 1, code = "COIN",   label = "Coin",   short = "COIN", weight = 30, mult3 = 3,  color = "|cFFFFD700", icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    { id = 2, code = "FLASK",  label = "Flask",  short = "FLSK", weight = 25, mult3 = 4,  color = "|cFF66CCFF", icon = "Interface\\Icons\\INV_Potion_54" },
    { id = 3, code = "HEARTH", label = "Hearth", short = "HRTH", weight = 18, mult3 = 5,  color = "|cFFCCAAFF", icon = "Interface\\Icons\\INV_Misc_Rune_01" },
    { id = 4, code = "FEL",    label = "Fel",    short = "FEL!", weight = 14, mult3 = 7,  color = "|cFF33FF66", icon = "Interface\\Icons\\INV_Misc_Gem_Emerald_01" },
    { id = 5, code = "DRAGON", label = "Dragon", short = "DRGN", weight = 9,  mult3 = 10, color = "|cFFFF6633", icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01" },
    { id = 6, code = "CROWN",  label = "Crown",  short = "777!", weight = 4,  mult3 = 15, color = "|cFFFF33CC", icon = "Interface\\Icons\\INV_Crown_01" },
}

function Games:FormatSlotIconInline(symId, size)
    local sym = self.SLOT_SYMBOLS[symId]
    if not sym or not sym.icon then return "?" end
    local sz = size or 16
    return string.format("|T%s:%d:%d:0:0:64:64:4:60:4:60|t", sym.icon, sz, sz)
end

-- Battle Arena Matchups (Symmetric 50/50 duels with verified Classic 3D DisplayIDs + real Classic 3D Spell .m2 FileDataIDs)
Games.BATTLE_MATCHUPS = {
    {
        id = 1,
        f1 = {
            name = "Hogger", color = "|cFFFF5544", displayId = 384, camScale = 0.86, posZ = -0.05,
            icon = "Interface\\Icons\\INV_Misc_MonsterClaw_04", verbs = { "claws", "mauls", "gnaws" },
            abilities = {
                { name = "Ravage",         icon = "Interface\\Icons\\Ability_Gouge",            kind = "MELEE",      anim = 16, color = { 1.00, 0.36, 0.28 }, verb = "ravages",                      impactModel = 165737, impactScale = 1.25, castSound = 567835, impactSound = { 568003, 567621 }, critSound = 567619 },
                { name = "Headbutt",       icon = "Interface\\Icons\\Ability_Warrior_Charge",   kind = "MELEE",      anim = 16, color = { 1.00, 0.56, 0.22 }, verb = "headbutts",                    impactModel = 166890, impactScale = 1.25, castSound = 567836, impactSound = { 567788, 567803 }, critSound = 567787 },
                { name = "Elwynn Rampage", icon = "Interface\\Icons\\Ability_Racial_BloodRage", kind = "BURST",      anim = 16, color = { 1.00, 0.24, 0.20 }, verb = "unleashes Elwynn Rampage on",  castModel = 165725, impactModel = 165665, impactScale = 1.15, castSound = { 550351, 550344, 550341 }, impactSound = 568519, critSound = 568519 },
            },
        },
        f2 = {
            name = "Murloc", color = "|cFF44AAFF", displayId = 617, camScale = 0.86, posZ = -0.02,
            icon = "Interface\\Icons\\INV_Misc_MonsterHead_02", verbs = { "mrgl-slaps", "spears", "bites" },
            abilities = {
                { name = "Tide Spear",      icon = "Interface\\Icons\\INV_Spear_04",            kind = "MELEE",      anim = 16, color = { 0.32, 0.74, 1.00 }, verb = "skewers",                      impactModel = 165798, impactScale = 1.25, castSound = 567835, impactSound = { 567621, 567620 }, critSound = 567619 },
                { name = "Water Bolt",      icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", kind = "PROJECTILE", anim = 51, color = { 0.40, 0.84, 1.00 }, verb = "hurls Water Bolt at",          castModel = 166378, projModel = 167174, projScale = 1.15, impactModel = 166368, impactScale = 1.25, castSound = 568220, impactSound = { 568542, 568843 }, critSound = 569378 },
                { name = "Mrglglgl Frenzy", icon = "Interface\\Icons\\Spell_Frost_FrostNova",   kind = "BURST",      anim = 16, color = { 0.28, 0.80, 1.00 }, verb = "unleashes Mrglglgl Frenzy on", castModel = 166378, impactModel = 166210, impactScale = 1.55, castSound = { 556000, 555997, 555992 }, impactSound = 569378, critSound = 569378 },
            },
        },
    },
    {
        id = 2,
        f1 = {
            name = "Nefarian", color = "|cFFFF6633", displayId = 11380, camScale = 0.90, posZ = -0.08,
            icon = "Interface\\Icons\\INV_Misc_Head_Dragon_01", verbs = { "Shadowflames", "tail-lashes", "cleaves" },
            abilities = {
                { name = "Dragon Cleave",  icon = "Interface\\Icons\\Ability_Warrior_Cleave",   kind = "MELEE",      anim = 16, color = { 1.00, 0.48, 0.22 }, verb = "cleaves",                      impactModel = 165798, impactScale = 1.25, castSound = 567836, impactSound = 568227, critSound = 567894 },
                { name = "Shadowflame",    icon = "Interface\\Icons\\Spell_Fire_Incinerate",    kind = "PROJECTILE", anim = 51, color = { 0.92, 0.34, 0.88 }, verb = "blasts Shadowflame at",        castModel = 166805, projModel = 166613, projScale = 1.45, impactModel = 166614, impactScale = 1.30, castSound = 569609, impactSound = 568641, critSound = 568641 },
                { name = "Bellowing Roar", icon = "Interface\\Icons\\Spell_Shadow_DeathScream", kind = "BURST",      anim = 51, color = { 0.82, 0.30, 1.00 }, verb = "shatters with Bellowing Roar", castModel = 166805, impactModel = 166065, impactScale = 1.20, castSound = 547618, impactSound = 567950, critSound = 567950 },
            },
        },
        f2 = {
            name = "Onyxia", color = "|cFFCC66FF", displayId = 8570, camScale = 0.88, posZ = -0.08,
            icon = "Interface\\Icons\\INV_Misc_Head_Dragon_Black", verbs = { "deep-breaths", "wing-buffets", "rends" },
            abilities = {
                { name = "Wing Buffet", icon = "Interface\\Icons\\Ability_ThunderClap",   kind = "MELEE",      anim = 16, color = { 0.82, 0.48, 1.00 }, verb = "buffets",                     impactModel = 167120, impactScale = 1.50, castSound = 567836, impactSound = 569222, critSound = 569222 },
                { name = "Fireball",    icon = "Interface\\Icons\\Spell_Fire_Fireball02", kind = "PROJECTILE", anim = 51, color = { 1.00, 0.52, 0.16 }, verb = "launches Fireball at",        castModel = 166011, projModel = 166128, projScale = 1.20, impactModel = 166118, impactScale = 1.25, castSound = 568462, impactSound = { 568461, 568429 }, critSound = 569449 },
                { name = "Deep Breath", icon = "Interface\\Icons\\Spell_Fire_Fireball",   kind = "PROJECTILE", anim = 51, color = { 1.00, 0.34, 0.12 }, verb = "incinerates with Deep Breath",castModel = 166011, projModel = 165964, projScale = 1.45, impactModel = 166189, impactScale = 1.35, castSound = 568212, impactSound = 568641, critSound = 568641 },
            },
        },
    },
    {
        id = 3,
        f1 = {
            name = "Baron Geddon", color = "|cFFFF7722", displayId = 12129, camScale = 0.92, posZ = -0.04,
            icon = "Interface\\Icons\\Spell_Fire_LavaSpawn", verbs = { "Living-Bombs", "Infernos", "ignites" },
            abilities = {
                { name = "Ignite Mana", icon = "Interface\\Icons\\Spell_Fire_FlameBolt",    kind = "PROJECTILE", anim = 51, color = { 1.00, 0.56, 0.18 }, verb = "ignites",                    castModel = 166011, projModel = 166128, projScale = 1.15, impactModel = 166186, impactScale = 1.25, castSound = 568462, impactSound = 569153, critSound = 569449 },
                { name = "Inferno",     icon = "Interface\\Icons\\Spell_Fire_SelfDestruct", kind = "BURST",      anim = 53, color = { 1.00, 0.40, 0.12 }, verb = "scorches with Inferno",      castModel = 166011, impactModel = 166675, impactScale = 1.65, castSound = 568212, impactSound = 568641, critSound = 568641 },
                { name = "Living Bomb", icon = "Interface\\Icons\\Spell_Fire_LavaSpawn",    kind = "PROJECTILE", anim = 51, color = { 1.00, 0.26, 0.10 }, verb = "detonates Living Bomb on",   castModel = 166011, projModel = 166674, projScale = 1.25, impactModel = 165813, impactScale = 1.25, castSound = 568212, impactSound = 569449, critSound = 568641 },
            },
        },
        f2 = {
            name = "Patchwerk", color = "|cFF66DD55", displayId = 16174, camScale = 0.94, posZ = -0.05,
            icon = "Interface\\Icons\\Ability_Warrior_SavageBlow", verbs = { "Hateful-Strikes", "cleaves", "smashes" },
            abilities = {
                { name = "Cleaver Smash",  icon = "Interface\\Icons\\Ability_Warrior_Cleave",     kind = "MELEE", anim = 16, color = { 0.42, 0.88, 0.38 }, verb = "smashes",                  impactModel = 165798, impactScale = 1.25, castSound = 567836, impactSound = { 567645, 568227 }, critSound = 567647 },
                { name = "Hateful Strike", icon = "Interface\\Icons\\Ability_Warrior_SavageBlow", kind = "MELEE", anim = 16, color = { 0.56, 0.96, 0.34 }, verb = "lands Hateful Strike on",  impactModel = 166890, impactScale = 1.25, castSound = 567836, impactSound = 567787, critSound = 567787 },
                { name = "Frenzy Slam",    icon = "Interface\\Icons\\Spell_Shadow_UnholyFrenzy",  kind = "BURST", anim = 16, color = { 0.36, 0.96, 0.42 }, verb = "crushes with Frenzy Slam", castModel = 165725, impactModel = 165738, impactScale = 1.25, castSound = 568028, impactSound = 569222, critSound = 569222 },
            },
        },
    },
    {
        id = 4,
        f1 = {
            name = "Thrall", color = "|cFFFF4444", displayId = 4527, camScale = 0.88, posZ = -0.05,
            icon = "Interface\\Icons\\INV_BannerPVP_01", verbs = { "Doomhammers", "Lightning-strikes", "cleaves" },
            abilities = {
                { name = "Doomhammer",      icon = "Interface\\Icons\\Ability_Warrior_SavageBlow",  kind = "MELEE",      anim = 16, color = { 1.00, 0.40, 0.28 }, verb = "slams Doomhammer into",   impactModel = 166890, impactScale = 1.25, castSound = 567836, impactSound = { 567788, 567801 }, critSound = 567787 },
                { name = "Chain Lightning", icon = "Interface\\Icons\\Spell_Nature_ChainLightning", kind = "PROJECTILE", anim = 51, color = { 0.46, 0.84, 1.00 }, verb = "zaps with Chain Lightning",castModel = 166488, projModel = 166497, projScale = 1.25, impactModel = 165780, impactScale = 1.25, castSound = 568291, impactSound = 568516, critSound = 568516 },
                { name = "Feral Spirit",    icon = "Interface\\Icons\\Spell_Nature_SpiritWolf",     kind = "BURST",      anim = 53, color = { 1.00, 0.68, 0.22 }, verb = "unleashes Feral Spirit on",castModel = 166488, impactModel = 165619, impactScale = 1.20, castSound = { 564215, 564222, 564229 }, impactSound = 569708, critSound = 569708 },
            },
        },
        f2 = {
            name = "Bolvar", color = "|cFF5599FF", displayId = 5566, camScale = 0.88, posZ = -0.05,
            icon = "Interface\\Icons\\INV_BannerPVP_02", verbs = { "smites", "shield-slams", "judges" },
            abilities = {
                { name = "Crusader Strike", icon = "Interface\\Icons\\Spell_Holy_SealOfMight", kind = "MELEE",      anim = 16, color = { 1.00, 0.86, 0.36 }, verb = "strikes",                    impactModel = 166325, impactScale = 1.25, castSound = 567836, impactSound = 568504, critSound = 567894 },
                { name = "Holy Smite",      icon = "Interface\\Icons\\Spell_Holy_HolySmite",   kind = "PROJECTILE", anim = 51, color = { 1.00, 0.92, 0.46 }, verb = "smites with Holy Light",     castModel = 166334, projModel = 166333, projScale = 1.20, impactModel = 166328, impactScale = 1.25, castSound = 568371, impactSound = 569402, critSound = 569402 },
                { name = "Avenging Wrath",  icon = "Interface\\Icons\\Spell_Holy_InnerFire",   kind = "BURST",      anim = 53, color = { 1.00, 0.84, 0.22 }, verb = "judges with Avenging Wrath", castModel = 166334, impactModel = 166782, impactScale = 1.30, castSound = 568440, impactSound = 568274, critSound = 569402 },
            },
        },
    },
    {
        id = 5,
        f1 = {
            name = "Kel'Thuzad", color = "|cFF99CCFF", displayId = 15945, camScale = 0.92, posZ = -0.04,
            icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", verbs = { "Frostbolts", "Shadow-Fissures", "chills" },
            abilities = {
                { name = "Frostbolt",      icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", kind = "PROJECTILE", anim = 51, color = { 0.46, 0.84, 1.00 }, verb = "hurls Frostbolt at",          castModel = 166378, projModel = 166377, projScale = 1.20, impactModel = 166371, impactScale = 1.25, castSound = 568220, impactSound = { 568542, 568493 }, critSound = 569378 },
                { name = "Shadow Bolt",    icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt", kind = "PROJECTILE", anim = 51, color = { 0.74, 0.40, 1.00 }, verb = "blasts Shadow Bolt at",       castModel = 166805, projModel = 165891, projScale = 1.20, impactModel = 166799, impactScale = 1.25, castSound = 568426, impactSound = 568670, critSound = 568670 },
                { name = "Shadow Fissure", icon = "Interface\\Icons\\Spell_Frost_IceStorm",    kind = "BURST",      anim = 53, color = { 0.68, 0.46, 1.00 }, verb = "shatters with Shadow Fissure",castModel = 166805, impactModel = 166791, impactScale = 1.45, castSound = 553978, impactSound = 567950, critSound = 567950 },
            },
        },
        f2 = {
            name = "Jaina", color = "|cFF69CCF0", displayId = 2970, camScale = 0.86, posZ = -0.05,
            icon = "Interface\\Icons\\Spell_Fire_FlameBolt", verbs = { "Blizzards", "Arcane-blasts", "Pyroblasts" },
            abilities = {
                { name = "Fireball",        icon = "Interface\\Icons\\Spell_Fire_FlameBolt",  kind = "PROJECTILE", anim = 51, color = { 1.00, 0.52, 0.20 }, verb = "casts Fireball at",         castModel = 166011, projModel = 166128, projScale = 1.20, impactModel = 166119, impactScale = 1.25, castSound = 568462, impactSound = { 568461, 568429 }, critSound = 569449 },
                { name = "Arcane Missiles", icon = "Interface\\Icons\\Spell_Nature_StarFall", kind = "PROJECTILE", anim = 51, color = { 0.74, 0.54, 1.00 }, verb = "fires Arcane Missiles at",  castModel = 166805, projModel = 165573, projScale = 1.20, impactModel = 165578, impactScale = 1.25, castSound = 568054, impactSound = { 569631, 569565, 569554 }, critSound = 568678 },
                { name = "Blizzard",        icon = "Interface\\Icons\\Spell_Frost_IceStorm",  kind = "BURST",      anim = 53, color = { 0.44, 0.86, 1.00 }, verb = "calls Blizzard upon",       castModel = 166378, impactModel = 165716, impactScale = 1.50, castSound = 568220, impactSound = 569378, critSound = 569378 },
            },
        },
    },
}

function Games:GetBattleMatchup(id)
    return self.BATTLE_MATCHUPS[id or 1] or self.BATTLE_MATCHUPS[1]
end

-- Mount Derby: 8 Verified Classic Vanilla Epic Mount DisplayIDs + Funny Default Names
Games.RACE_MOUNTS = {
    { id = 1, name = "Swift Palomino",  short = "Palomino", displayId = 14582, camScale = 1.02, posZ = -0.06, icon = "Interface\\Icons\\Ability_Mount_RidingHorse",   color = "|cFFFFD466", rgb = { 1.00, 0.83, 0.40 } },
    { id = 2, name = "Timber Wolf",     short = "Wolf",     displayId = 14575, camScale = 1.00, posZ = -0.04, icon = "Interface\\Icons\\Ability_Mount_BlackDireWolf", color = "|cFFFF6B57", rgb = { 1.00, 0.42, 0.34 } },
    { id = 3, name = "Frostsaber",      short = "Tiger",    displayId = 14331, camScale = 1.00, posZ = -0.05, icon = "Interface\\Icons\\Ability_Mount_WhiteTiger",    color = "|cFF69CCF0", rgb = { 0.41, 0.80, 0.94 } },
    { id = 4, name = "Battle Ram",      short = "Ram",      displayId = 14346, camScale = 1.02, posZ = -0.05, icon = "Interface\\Icons\\Ability_Mount_MountainRam",   color = "|cFFE8E4D8", rgb = { 0.91, 0.89, 0.85 } },
    { id = 5, name = "Razzashi Raptor", short = "Raptor",   displayId = 15289, camScale = 1.05, posZ = -0.06, icon = "Interface\\Icons\\Ability_Mount_Raptor",        color = "|cFF4ADE80", rgb = { 0.29, 0.87, 0.50 } },
    { id = 6, name = "Great Kodo",      short = "Kodo",     displayId = 14349, camScale = 1.18, posZ = -0.08, icon = "Interface\\Icons\\Ability_Mount_Kodo_01",       color = "|cFFF59E0B", rgb = { 0.96, 0.62, 0.04 } },
    { id = 7, name = "Turbo Strider",   short = "Strider",  displayId = 14377, camScale = 1.04, posZ = -0.05, icon = "Interface\\Icons\\Ability_Mount_MechaStrider",  color = "|cFF38BDF8", rgb = { 0.22, 0.74, 0.97 } },
    { id = 8, name = "Deathcharger",    short = "Steed",    displayId = 10718, camScale = 1.04, posZ = -0.06, icon = "Interface\\Icons\\Ability_Mount_Undeadhorse",   color = "|cFFC084FC", rgb = { 0.75, 0.52, 0.99 } },
}

-- 6 Distinct Racing Lane Silk Colors (shared 1:1 between top Race Track & bottom Players Roster!)
Games.RACE_LANE_COLORS = {
    { hex = "|cFFFF5C5C", rgb = { 1.00, 0.36, 0.36 }, name = "Red" },
    { hex = "|cFF4DA6FF", rgb = { 0.30, 0.65, 1.00 }, name = "Blue" },
    { hex = "|cFF34D399", rgb = { 0.20, 0.83, 0.60 }, name = "Green" },
    { hex = "|cFFFFD147", rgb = { 1.00, 0.82, 0.28 }, name = "Gold" },
    { hex = "|cFFC084FC", rgb = { 0.75, 0.52, 0.99 }, name = "Violet" },
    { hex = "|cFFFB923C", rgb = { 0.98, 0.57, 0.24 }, name = "Orange" },
}

function Games:GetRaceLaneColor(laneIdx)
    local i = ((math.max(1, tonumber(laneIdx) or 1) - 1) % #self.RACE_LANE_COLORS) + 1
    return self.RACE_LANE_COLORS[i]
end

-- Per-game active seat limits (0 = unlimited 40-man! Overflow players become Rail / Bet-Behind bettors!)
Games.MAX_ACTIVE_SEATS = {
    TUG       = 0, -- Unlimited 40-man Even-Team Tug of War (1v1 up to 20v20!)
    BATTLE    = 0, -- Unlimited 40-man 2-side Champion backing!
    RACE      = 6, -- 6 3D mount lanes; extras bet on any of the 6 mounts (parimutuel Derby pool)
    DICE      = 0, -- Unlimited 40-man Simultaneous Open Roll!
    DEATHROLL = 8, -- 8 active rollers; extras back a roller in the Tote Pool
    POKER     = 5, -- 5-Man Party Texas Hold'em table!
    BLACKJACK = 4, -- Legacy
    SLOTS     = 8, -- Legacy
}

-- Verified Classic humanoid models for Sim Bots & out-of-range raid members in Tug of War!
Games.TUG_BOT_MODELS = {
    { displayId = 4527,  camScale = 0.92, posZ = -0.05, icon = "Interface\\Icons\\INV_BannerPVP_01" }, -- Thrall
    { displayId = 5566,  camScale = 0.92, posZ = -0.05, icon = "Interface\\Icons\\INV_BannerPVP_02" }, -- Bolvar
    { displayId = 2970,  camScale = 0.90, posZ = -0.05, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02" }, -- Jaina
    -- Retail no longer has the Classic Sylvanas display.
    { displayId = (GetBuildInfo and (tonumber((select(4, GetBuildInfo()))) or 0) >= 100000) and 28213 or 11657, camScale = 0.92, posZ = -0.05, icon = "Interface\\Icons\\Ability_Marksmanship" }, -- Sylvanas
    { displayId = 3597,  camScale = 0.96, posZ = -0.06, icon = "Interface\\Icons\\Ability_Warrior_ShieldBash" }, -- Magni
    { displayId = 7274,  camScale = 0.92, posZ = -0.05, icon = "Interface\\Icons\\Spell_Arcane_StarFire" }, -- Tyrande
    { displayId = 4307,  camScale = 1.06, posZ = -0.08, icon = "Interface\\Icons\\Ability_WarStomp" }, -- Cairne
    { displayId = 4526,  camScale = 0.92, posZ = -0.05, icon = "Interface\\Icons\\Ability_Whirlwind" }, -- Troll
}

function Games:GetTugBotModel(fullName)
    local s = tostring(fullName or "Bot")
    local h = 0
    for i = 1, #s do
        h = (h * 31 + string.byte(s, i)) % 100000
    end
    return self.TUG_BOT_MODELS[(h % #self.TUG_BOT_MODELS) + 1]
end

function Games:GetMaxActiveSeats(gameId)
    local gid = gameId or (self.state and self.state.game)
    return self.MAX_ACTIVE_SEATS[gid] or 0
end

function Games:SupportsRailBetting(gameId)
    return self:GetMaxActiveSeats(gameId) > 0
end

function Games:GetSeatPlayers(onlyReady)
    local out = {}
    local entry = self:GetRoundEntryCopper()
    for i = 1, #(self.state and self.state.players or {}) do
        local p = self.state.players[i]
        if p.role ~= "RAIL" then
            if not onlyReady then
                table.insert(out, p)
            elseif p.nextVote ~= "CASH" and p.nextVote ~= "SKIP" and (p.name == self.state.host or (p.bankCopper or 0) >= entry) then
                table.insert(out, p)
            end
        end
    end
    return out
end

function Games:GetRailPlayers(onlyReady)
    local out = {}
    local entry = self:GetRoundEntryCopper()
    for i = 1, #(self.state and self.state.players or {}) do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            if not onlyReady then
                table.insert(out, p)
            elseif p.nextVote ~= "CASH" and p.nextVote ~= "SKIP" and (p.name == self.state.host or (p.bankCopper or 0) >= entry) then
                table.insert(out, p)
            end
        end
    end
    return out
end

function Games:GetPlayerSeatIndex(fullName)
    local norm = FG:NormalizeName(fullName)
    if not norm then return nil end
    local sIdx = 0
    for i = 1, #(self.state and self.state.players or {}) do
        local p = self.state.players[i]
        if p.role ~= "RAIL" then
            sIdx = sIdx + 1
            if p.name == norm then return sIdx end
        end
    end
    return nil
end

function Games:GetRailPotCopper()
    local total = 0
    for i = 1, #(self.state and self.state.players or {}) do
        local p = self.state.players[i]
        if p.role == "RAIL" and p.paidBet then
            total = total + (p.bet or 0)
        end
    end
    return total
end

function Games:BumpPlayerWagerRev(name)
    local norm = FG:NormalizeName(name)
    local st = self.state
    st.playerWagerRev = st.playerWagerRev or {}
    local rev = (st.playerWagerRev[norm] or 0) + 1
    st.playerWagerRev[norm] = rev
    local p = self:GetPlayerEntry(norm)
    if p then p.wagerRev = rev end
end

function Games:NormalizeSeatAndRailRoles(promoteToFillMin, previous)
    if not self.state then return end
    local players = self.state.players
    previous = previous or {}
    if self.state.phase == FG.PHASE.LOBBY then
        for _, p in ipairs(players) do
            previous[p] = previous[p] or { role = p.role, backTarget = p.backTarget }
        end
    end
    local maxS = self:GetMaxActiveSeats(self.state.game)
    -- Cap active SEATs strictly at maxS (overflow automatically becomes RAIL)
    local seatList = {}
    local seatMap = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role ~= "RAIL" or maxS == 0 then
            if maxS == 0 or #seatList < maxS then
                p.role = "SEAT"
                p.backTarget = ""
                table.insert(seatList, p)
                seatMap[p.name] = p
            else
                p.role = "RAIL"
            end
        end
    end

    -- If active seats dropped below game minPlayers (e.g., seated players left/went broke), promote rail players
    local info = FG.GAME_INFO[self.state.game]
    local minP = (info and info.minPlayers) or 1
    if maxS > 0 and promoteToFillMin and #seatList < minP then
        for i = 1, #self.state.players do
            local p = self.state.players[i]
            if p.role == "RAIL" and #seatList < minP then
                p.role = "SEAT"
                p.backTarget = ""
                table.insert(seatList, p)
                seatMap[p.name] = p
            end
        end
    end

    -- Ensure every RAIL bettor has a valid backTarget pointing to an active SEAT player.
    -- Sim Bots pick with realistic favorite/underdog weighting instead of all stacking onto Seat #1!
    local defaultTarget = seatList[1] and seatList[1].name or ""
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            if not p.backTarget or p.backTarget == "" or not seatMap[p.backTarget] then
                if FG:IsSimBot(p.name) and #seatList > 1 then
                    p.backTarget = self:PickWeightedSimRailTarget(seatList)
                else
                    p.backTarget = defaultTarget
                end
            end
        end
    end
    local changed, rescheduleBots
    for p, old in pairs(previous) do
        if p.role ~= old.role or p.backTarget ~= old.backTarget then
            self:BumpPlayerWagerRev(p.name)
            if p.nextVote == "CONT" then
                p.nextVote, p.voteRev = "", nil
                changed = true
            elseif p.nextVote == "" and FG.simMode and FG:IsSimBot(p.name) then
                rescheduleBots = true
            end
        end
    end
    if changed or rescheduleBots then self:CancelAutoStart() end
    if FG.simMode and (changed or rescheduleBots) then self:ScheduleSimBotLobbyVotes() end
end

-- In Simulator Mode, never let Sim Bots lock the human player out of an active seat / racing lane!
function Games:CanTakeSimSeat()
    if not FG.simMode or not self:IsAuthority() or not self.state then return false end
    if not self:SupportsRailBetting(self.state.game) then return false end
    for i = #(self.state.players or {}), 1, -1 do
        local p = self.state.players[i]
        if p.role ~= "RAIL" and FG:IsSimBot(p.name) and p.name ~= self.state.host then
            return true
        end
    end
    return false
end

function Games:FreeSimBotSeatForHuman()
    if not FG.simMode or not self:IsAuthority() or not self.state then return false end
    for i = #(self.state.players or {}), 1, -1 do
        local p = self.state.players[i]
        if p.role ~= "RAIL" and FG:IsSimBot(p.name) and p.name ~= self.state.host then
            p.role = "RAIL"
            p.backTarget = ""
            p.nextBackTarget = ""
            if self.state.phase == FG.PHASE.LOBBY then
                self:BumpPlayerWagerRev(p.name)
                if p.nextVote == "CONT" then
                    p.nextVote, p.voteRev = "", nil
                    self:CancelAutoStart()
                    self:ScheduleSimBotLobbyVotes()
                end
            end
            return true
        end
    end
    return false
end

-- Realistic favorite/underdog distribution for Sim Bot side bettors so Tote odds vary naturally across seats!
function Games:PickWeightedSimRailTarget(seatList)
    if not seatList or #seatList == 0 then return "" end
    if #seatList == 1 then return seatList[1].name end
    local sid = (self.state and self.state.sessionId) or 1
    local fav1 = (sid % #seatList) + 1
    local fav2 = ((fav1) % #seatList) + 1
    local roll = math.random(1, 100)
    if roll <= 34 then
        return seatList[fav1].name
    elseif roll <= 58 then
        return seatList[fav2].name
    else
        return seatList[math.random(1, #seatList)].name
    end
end

function Games:GetRailBackers(seatFullName, includeInactive)
    local norm = FG:NormalizeName(seatFullName)
    local list = {}
    if not norm or not self.state or not self.state.players then return list end
    local inBreak = (self.state.phase == FG.PHASE.LOBBY or self.state.phase == FG.PHASE.PAYOUT)
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" and p.backTarget == norm then
            local skipped = inBreak and (p.nextVote == "SKIP" or p.nextVote == "CASH")
            if includeInactive or not skipped then
                if FG:IsMe(p.name) then
                    table.insert(list, 1, p) -- Always put YOU first so your bet stands out immediately!
                else
                    table.insert(list, p)
                end
            end
        end
    end
    return list
end

-- Live Parimutuel Tote Odds for Mount Derby & Deathroll:
-- Returns both the seat's CURRENT odds and exact preview payout IF YOU back this seat!
local function SuddenDeathShareRange(G, pot, ticketCount, seats, tickets, target, oldPick, newPick)
    local minShare, maxShare
    for name in pairs(seats) do
        if name ~= target then
            local losingTickets = 1 + (tickets[name] or 0)
            if name == oldPick then losingTickets = losingTickets - 1 end
            if name == newPick then losingTickets = losingTickets + 1 end
            local _, share = G:ComputePvpDistribution(pot, ticketCount - losingTickets)
            minShare = math.min(minShare or share, share)
            maxShare = math.max(maxShare or share, share)
        end
    end
    return minShare or 0, maxShare or 0
end

function Games:GetSeatToteOdds(seatFullName)
    local st = self.state
    local norm = FG:NormalizeName(seatFullName)
    if not st or not norm then return { backers = 0, otherBackers = 0, pay = 0, mult = 0, curPay = 0, curMult = 0, pot = 0, livePot = 0, tickets = 1, curTickets = 1 } end
    local bet = st.betCopper or 0
    local entry = self:GetRoundEntryCopper()
    local me = self:GetMyPlayerEntry()
    local isPlaying = (st.phase == FG.PHASE.PLAYING)
    local isAuth = self:IsAuthority()

    -- Compute active funded pool + active funded backers on this seat
    local activeCount = 0
    local meInPool = false
    local activeBackers = 0
    local otherBackers = 0
    local sudden = st.game == FG.GAMES.DEATHROLL and st.deathrollMode == "SUDDEN"
    local activeSeats, railTickets = {}, {}
    local function Eligible(p)
        if isPlaying then return true end
        if p.nextVote == "SKIP" or p.nextVote == "CASH" then return false end
        if p.name == st.host then return true end
        if not isAuth then return p.paidBet == true end
        return self:GetAvailablePlayerBankCopper(p.name) >= entry
    end
    for _, p in ipairs(st.players or {}) do
        if p.role ~= "RAIL" and Eligible(p) then
            activeSeats[p.name] = true
            activeCount = activeCount + 1
            if FG:IsMe(p.name) then meInPool = true end
        end
    end
    for _, p in ipairs(st.players or {}) do
        if p.role == "RAIL" and Eligible(p) and (isPlaying or activeSeats[p.backTarget]) then
            activeCount = activeCount + 1
            if FG:IsMe(p.name) then meInPool = true end
            if p.backTarget then
                railTickets[p.backTarget] = (railTickets[p.backTarget] or 0) + 1
            end
            if p.backTarget == norm then
                activeBackers = activeBackers + 1
                if not FG:IsMe(p.name) then
                    otherBackers = otherBackers + 1
                end
            end
        end
    end

    local livePot = (isPlaying and (st.potCopper or 0) > 0) and st.potCopper or (activeCount * bet)
    if not isPlaying and not activeSeats[norm] then
        return { pay = 0, mult = 0, curPay = 0, curMult = 0, maxPay = sudden and 0 or nil,
            pot = livePot, livePot = livePot, backers = 0, otherBackers = 0, tickets = 0, curTickets = 0, myOnThis = false }
    end
    -- If YOU are not yet counted in the funded active pool (unfunded / sitting out / spectator), preview pot WITH your bet!
    local previewPot = livePot
    if not isPlaying and not meInPool then
        previewPot = livePot + bet
    end

    local curTickets = 1 + activeBackers
    local myTickets = 1 + otherBackers + 1 -- 1 racer + other backers on this seat + YOU
    local myOnThis = (me ~= nil and me.role == "RAIL" and me.backTarget == norm
        and (isPlaying or (me.nextVote ~= "SKIP" and me.nextVote ~= "CASH")))

    local curDist = self:ComputePvpDistribution(livePot, 1)
    local curPay = (curTickets > 0) and math.floor(curDist / curTickets) or 0
    local dist = self:ComputePvpDistribution(previewPot, 1)
    local pay = (myTickets > 0) and math.floor(dist / myTickets) or 0
    local curMaxPay, maxPay
    if sudden then
        curPay, curMaxPay = SuddenDeathShareRange(self, livePot, activeCount, activeSeats, railTickets, norm)
        if isPlaying or (me and me.role ~= "RAIL") then
            pay, maxPay = curPay, curMaxPay
        else
            local previousPick = meInPool and me and me.backTarget or nil
            pay, maxPay = SuddenDeathShareRange(self, previewPot, activeCount + (meInPool and 0 or 1),
                activeSeats, railTickets, norm, previousPick, norm)
        end
    end
    local curMult = (bet > 0 and curPay > 0) and (curPay / bet) or 0
    local mult = (bet > 0 and pay > 0) and (pay / bet) or 0

    return {
        backers = activeBackers,
        otherBackers = otherBackers,
        pay = pay,
        mult = mult,
        curPay = curPay,
        curMult = curMult,
        maxPay = maxPay,
        pot = previewPot,
        livePot = livePot,
        tickets = myTickets,
        curTickets = curTickets,
        myOnThis = myOnThis,
    }
end

function Games:GetRailBackersCount(seatFullName)
    return #self:GetRailBackers(seatFullName)
end

Games.FUNNY_MOUNT_NAMES = {
    "Sir Neighs-a-Lot", "Glue Factory", "Leeroy Hooves", "Hoof Hearted",
    "Biscuit Rocket", "Chonky Kodo", "Mrgl Express", "Captain Clop",
    "Tax Evader", "Zoomy Boy", "Fast & Furlong", "Elwynn Express",
    "Onyxia's Taxi", "Wi-Fi Lag", "Crit Happens", "Saddle Sore",
    "Galloping Gallywix", "Trot Bot 3000", "Pony Soprano", "Jon Bon Pony",
    "Hay There", "Neighsayer", "Gold Sink", "No Brakes",
}

function Games:GetRaceMount(id)
    local idx = tonumber(id) or 1
    return self.RACE_MOUNTS[idx] or self.RACE_MOUNTS[1]
end

function Games:SanitizeMountName(raw, fallbackId)
    local s = tostring(raw or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", "")
    s = s:gsub("[:;~@]", " ")
    local chars = {}
    local pos = 1
    while pos <= #s and #chars < 20 do
        local lead = s:byte(pos)
        local width, low, high = 0, 0x80, 0xBF
        if lead >= 0x20 and lead <= 0x7E then width = 1
        elseif lead >= 0xC2 and lead <= 0xDF then width = 2
        elseif lead >= 0xE0 and lead <= 0xEF then
            width = 3
            if lead == 0xE0 then low = 0xA0 elseif lead == 0xED then high = 0x9F end
        elseif lead >= 0xF0 and lead <= 0xF4 then
            width = 4
            if lead == 0xF0 then low = 0x90 elseif lead == 0xF4 then high = 0x8F end
        end
        local valid = width > 0
        for offset = 1, width - 1 do
            local byte = s:byte(pos + offset)
            if not byte or byte < low or byte > high then
                valid = false
                break
            end
            low, high = 0x80, 0xBF
        end
        if valid then
            local ch = s:sub(pos, pos + width - 1)
            if ch ~= " " or (#chars > 0 and chars[#chars] ~= " ") then
                chars[#chars + 1] = ch
            end
        end
        pos = pos + (valid and width or 1)
    end
    s = table.concat(chars):gsub(" +$", "")
    if s == "" then
        local m = self:GetRaceMount(fallbackId)
        return m.name
    end
    return s
end

function Games:PickRandomFunnyMountName(avoid)
    local pool = self.FUNNY_MOUNT_NAMES
    local pick = pool[math.random(1, #pool)]
    if avoid and pick == avoid and #pool > 1 then
        pick = pool[(math.random(1, #pool - 1) % #pool) + 1]
    end
    return pick
end

function Games:FormatCard(card)
    if not card or card == "??" then
        return "|cFF888888[??]|r"
    end
    local rank = string.sub(card, 1, #card - 1)
    local suit = string.sub(card, #card)
    local info = self.SUIT_DISPLAY[suit] or { color = "|cFFFFFFFF" }
    return info.color .. "[" .. rank .. suit .. "]|r"
end

function Games:FormatCardPlain(card)
    if not card or card == "??" then return "[??]" end
    return "[" .. card .. "]"
end

---------------------------------------------------------------------
-- Blackjack Deck, Rules (Monte Carlo Verified Basic-Strategy Edges), & Scoring
---------------------------------------------------------------------
Games.BJ_RULES_ORDER = { "CASINO", "VEGAS", "CLASSIC" }
Games.BJ_RULES = {
    CASINO = {
        id = "CASINO",
        name = "Casino",
        short = "Casino (~8.7%)",
        edgeHint = "~8.7%",
        payoutLabel = "1:1",
        decks = 6,
        hitSoft17 = true,
        bjProfitMult = 1.0, -- 1:1 (2x total return)
        dealerWinsLowTies = true, -- Dealer wins ties on 17-19 (20-21 push)
        desc = "6-Deck | H17 | BJ 1:1 | House wins 17-19 ties (~8.7% basic / ~14% casual)",
    },
    VEGAS = {
        id = "VEGAS",
        name = "Vegas",
        short = "Vegas (~2.6%)",
        edgeHint = "~2.6%",
        payoutLabel = "6:5",
        decks = 6,
        hitSoft17 = true,
        bjProfitMult = 1.2, -- 6:5 (2.2x total return)
        dealerWinsLowTies = false,
        desc = "6-Deck | H17 | BJ 6:5 | Push all ties (~2.6% basic / ~7.5% casual)",
    },
    CLASSIC = {
        id = "CLASSIC",
        name = "Classic",
        short = "Classic (~0.6%)",
        edgeHint = "~0.6%",
        payoutLabel = "3:2",
        decks = 1,
        hitSoft17 = false,
        bjProfitMult = 1.5, -- 3:2 (2.5x total return)
        dealerWinsLowTies = false,
        desc = "1-Deck | S17 | BJ 3:2 | Push all ties (~0.6% basic / ~5.8% casual)",
    },
}

function Games:GetBlackjackRules()
    local id = (self.state and self.state.bjRules) or "CASINO"
    return self.BJ_RULES[id] or self.BJ_RULES.CASINO
end

function Games:CycleBlackjackRules()
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local cur = self.state.bjRules or "CASINO"
    local nextId = self.BJ_RULES_ORDER[1]
    for i = 1, #self.BJ_RULES_ORDER do
        if self.BJ_RULES_ORDER[i] == cur then
            nextId = self.BJ_RULES_ORDER[(i % #self.BJ_RULES_ORDER) + 1]
            break
        end
    end
    self.state.bjRules = nextId
    FG:SaveSetting("bjRules", nextId)
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:ScoreBlackjackHand(cards)
    local total = 0
    local aces = 0
    for i = 1, #cards do
        local c = cards[i]
        if c and c ~= "??" then
            local rank = string.sub(c, 1, #c - 1)
            if rank == "A" then
                aces = aces + 1
                total = total + 11
            elseif rank == "K" or rank == "Q" or rank == "J" or rank == "10" then
                total = total + 10
            else
                total = total + (tonumber(rank) or 0)
            end
        end
    end
    local softAces = aces
    while total > 21 and softAces > 0 do
        total = total - 10
        softAces = softAces - 1
    end
    local isBlackjack = (#cards == 2 and total == 21)
    return total, (softAces > 0), isBlackjack
end

local function CreateShuffledDeck(numDecks, excludeMap)
    local deck = {}
    local decks = math.max(1, numDecks or 1)
    local usedCounts = {}
    if excludeMap then
        for card, cnt in pairs(excludeMap) do usedCounts[card] = cnt end
    end
    for _ = 1, decks do
        for s = 1, #SUITS do
            for r = 1, #RANKS do
                local code = RANKS[r] .. SUITS[s]
                if usedCounts[code] and usedCounts[code] > 0 then
                    usedCounts[code] = usedCounts[code] - 1
                else
                    table.insert(deck, code)
                end
            end
        end
    end
    for i = #deck, 2, -1 do
        local j = math.random(i)
        deck[i], deck[j] = deck[j], deck[i]
    end
    return deck
end

function Games:GetHouseNetCopper()
    local houseNet = 0
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        if p.name ~= self.state.host then
            houseNet = houseNet - (p.net or 0)
        end
    end
    return houseNet
end

---------------------------------------------------------------------
-- Configurable Deathroll, Poker, & Optional PvP Host Rake Settings
---------------------------------------------------------------------
Games.DEATHROLL_MAX_OPTIONS = { 0, 100, 500, 1000, 5000, 10000 }
Games.RAKE_OPTIONS = { 0, 2, 5 }
Games.POKER_STAKE_OPTIONS = { 5, 10, 20 }

-- For Texas Hold'em, table buy-in is the stack size; ante & bet/raise step scale cleanly from it (default 10%, e.g. 10g table -> 1g ante & 1g raises!)
function Games:GetPokerUnitCopper(buyInCopper, stakePct)
    local base = buyInCopper or (self.state and self.state.betCopper) or 100000
    local pct = stakePct or (self.state and self.state.pokerStakePct) or FG:GetSetting("pokerStakePct", 10)
    if pct ~= 5 and pct ~= 10 and pct ~= 20 then pct = 10 end
    return math.max(10, math.floor(base * pct / 100))
end

-- Amount debited at the start of a round (full buy-in for standard games; 1 ante for Texas Hold'em!)
function Games:GetRoundEntryCopper()
    if self.state and self.state.game == FG.GAMES.POKER then
        return self:GetPokerUnitCopper()
    end
    return (self.state and self.state.betCopper) or 0
end

function Games:GetDeathrollStartMax()
    local cfg = (self.state and self.state.deathrollStartCfg) or 0
    if cfg and cfg > 0 then return cfg end
    local gold = math.max(1, math.floor((self.state.betCopper or 100000) / 10000))
    local startMax = math.max(100, math.min(10000, gold * 100))
    if startMax < 1000 then startMax = 1000 end
    return startMax
end

function Games:GetDeathrollMaxLabel()
    local cfg = (self.state and self.state.deathrollStartCfg) or 0
    if cfg == 0 then return "Auto (" .. self:GetDeathrollStartMax() .. ")" end
    return tostring(cfg)
end

function Games:GetDeathrollModeLabel()
    local mode = (self.state and self.state.deathrollMode) or "ELIM"
    return (mode == "SUDDEN") and "Sudden Death" or "Last Man"
end

function Games:CycleDeathrollStartMax()
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local cur = self.state.deathrollStartCfg or 0
    local nextVal = self.DEATHROLL_MAX_OPTIONS[1]
    for i = 1, #self.DEATHROLL_MAX_OPTIONS do
        if self.DEATHROLL_MAX_OPTIONS[i] == cur then
            nextVal = self.DEATHROLL_MAX_OPTIONS[(i % #self.DEATHROLL_MAX_OPTIONS) + 1]
            break
        end
    end
    self.state.deathrollStartCfg = nextVal
    self.state.deathrollMax = self:GetDeathrollStartMax()
    FG:SaveSetting("deathrollMax", nextVal)
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:ToggleDeathrollMode()
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local nextMode = (self.state.deathrollMode == "SUDDEN") and "ELIM" or "SUDDEN"
    self.state.deathrollMode = nextMode
    FG:SaveSetting("deathrollMode", nextMode)
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:GetPokerMaxSeats()
    return self:GetMaxActiveSeats(FG.GAMES.POKER)
end

function Games:IsHostSeatedGame(gameId)
    local gid = gameId or (self.state and self.state.game)
    if gid == FG.GAMES.BLACKJACK then return false end -- Host is strictly the Dealer in Blackjack
    if gid == FG.GAMES.SLOTS then return true end      -- Host can spin the Slot Machine right alongside everyone!
    if gid == FG.GAMES.POKER then
        return (self.state and self.state.pokerHostPlays) and true or false
    end
    return true
end

function Games:TogglePokerMaxDiscard()
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local nextMax = ((self.state.pokerMaxDiscard or 3) == 3) and 5 or 3
    self.state.pokerMaxDiscard = nextMax
    FG:SaveSetting("pokerMaxDiscard", nextMax)
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:TogglePokerHostPlays()
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local nextVal = not (self.state.pokerHostPlays and true or false)
    self.state.pokerHostPlays = nextVal
    FG:SaveSetting("pokerHostPlays", nextVal)
    if self.state.game == FG.GAMES.POKER then
        if nextVal then
            if not self:GetPlayerEntry(self.state.host) then
                self:AddPlayerInternal(self.state.host)
            end
        else
            for i = #self.state.players, 1, -1 do
                if self.state.players[i].name == self.state.host then
                    table.remove(self.state.players, i)
                end
            end
        end
    end
    self:RefreshPlayerBanks()
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:CyclePvpRake()
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local cur = self.state.pvpRakePct or 0
    local nextVal = self.RAKE_OPTIONS[1]
    for i = 1, #self.RAKE_OPTIONS do
        if self.RAKE_OPTIONS[i] == cur then
            nextVal = self.RAKE_OPTIONS[(i % #self.RAKE_OPTIONS) + 1]
            break
        end
    end
    self.state.pvpRakePct = nextVal
    FG:SaveSetting("pvpRakePct", nextVal)
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

-- Direct setter for modern segmented rule controls in the Lobby
function Games:SetLobbyOption(key, value)
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end

    if key == "bjRules" then
        for i = 1, #self.BJ_RULES_ORDER do
            if self.BJ_RULES_ORDER[i] == value then
                if self.state.bjRules == value then return end
                self.state.bjRules = value
                FG:SaveSetting("bjRules", value)
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
                return
            end
        end
    elseif key == "pvpRakePct" then
        for i = 1, #self.RAKE_OPTIONS do
            if self.RAKE_OPTIONS[i] == value then
                if self.state.pvpRakePct == value then return end
                self.state.pvpRakePct = value
                FG:SaveSetting("pvpRakePct", value)
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
                return
            end
        end
    elseif key == "deathrollMax" then
        for i = 1, #self.DEATHROLL_MAX_OPTIONS do
            if self.DEATHROLL_MAX_OPTIONS[i] == value then
                if self.state.deathrollStartCfg == value then return end
                self.state.deathrollStartCfg = value
                self.state.deathrollMax = self:GetDeathrollStartMax()
                FG:SaveSetting("deathrollMax", value)
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
                return
            end
        end
    elseif key == "deathrollMode" then
        if value == "ELIM" or value == "SUDDEN" then
            if self.state.deathrollMode == value then return end
            self.state.deathrollMode = value
            FG:SaveSetting("deathrollMode", value)
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
        end
    elseif key == "pokerHostPlays" then
        local want = value and true or false
        local cur = self.state.pokerHostPlays and true or false
        if want ~= cur then
            self:TogglePokerHostPlays()
        end
    elseif key == "pokerStakePct" then
        for i = 1, #self.POKER_STAKE_OPTIONS do
            if self.POKER_STAKE_OPTIONS[i] == value then
                if self.state.pokerStakePct == value then return end
                self.state.pokerStakePct = value
                FG:SaveSetting("pokerStakePct", value)
                self:RefreshPlayerBanks()
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
                return
            end
        end
    end
end

function Games:ComputePvpDistribution(potCopper, winnerCount)
    local pct = math.max(0, math.min(10, self.state.pvpRakePct or 0))
    local rake = math.floor(potCopper * pct / 100)
    local distributable = math.max(0, potCopper - rake)
    local share = (winnerCount > 0) and math.floor(distributable / winnerCount) or 0
    local remainder = (winnerCount > 0) and (distributable - share * winnerCount) or 0
    return distributable, share, remainder, rake
end

---------------------------------------------------------------------
-- 5-Card Draw Poker Hand Evaluator (Full Standard Rankings + Kickers)
---------------------------------------------------------------------
local POKER_RANK_VAL = {
    ["2"] = 2, ["3"] = 3, ["4"] = 4, ["5"] = 5, ["6"] = 6, ["7"] = 7, ["8"] = 8,
    ["9"] = 9, ["10"] = 10, ["J"] = 11, ["Q"] = 12, ["K"] = 13, ["A"] = 14,
}
local POKER_RANK_NAME = {
    [2] = "2", [3] = "3", [4] = "4", [5] = "5", [6] = "6", [7] = "7", [8] = "8",
    [9] = "9", [10] = "10", [11] = "J", [12] = "Q", [13] = "K", [14] = "A",
}
local POKER_RANK_PLURAL = {
    [2] = "2s", [3] = "3s", [4] = "4s", [5] = "5s", [6] = "6s", [7] = "7s", [8] = "8s",
    [9] = "9s", [10] = "10s", [11] = "Jacks", [12] = "Queens", [13] = "Kings", [14] = "Aces",
}

local function PackPokerScore(category, k1, k2, k3, k4, k5)
    return (((((category * 15 + (k1 or 0)) * 15 + (k2 or 0)) * 15 + (k3 or 0)) * 15 + (k4 or 0)) * 15 + (k5 or 0))
end

function Games:EvaluatePokerHand(cards)
    if not cards or #cards < 5 then
        return { rank = 0, score = 0, label = "Waiting..." }
    end
    for i = 1, 5 do
        if not cards[i] or cards[i] == "??" then
            return { rank = 0, score = 0, label = "Hidden" }
        end
    end

    local vals, counts, suitCounts = {}, {}, {}
    for i = 1, 5 do
        local c = cards[i]
        local rStr = string.sub(c, 1, #c - 1)
        local sStr = string.sub(c, #c)
        local v = POKER_RANK_VAL[rStr] or 2
        vals[i] = v
        counts[v] = (counts[v] or 0) + 1
        suitCounts[sStr] = (suitCounts[sStr] or 0) + 1
    end

    table.sort(vals, function(a, b) return a > b end)

    local isFlush = false
    for _, sc in pairs(suitCounts) do
        if sc == 5 then isFlush = true; break end
    end

    local groups = {}
    for v, cnt in pairs(counts) do
        table.insert(groups, { v = v, cnt = cnt })
    end
    table.sort(groups, function(a, b)
        if a.cnt ~= b.cnt then return a.cnt > b.cnt end
        return a.v > b.v
    end)

    local isStraight = false
    local straightHigh = vals[1]
    if #groups == 5 then
        if vals[1] - vals[5] == 4 then
            isStraight = true
            straightHigh = vals[1]
        elseif vals[1] == 14 and vals[2] == 5 and vals[3] == 4 and vals[4] == 3 and vals[5] == 2 then
            isStraight = true
            straightHigh = 5
        end
    end

    if isStraight and isFlush then
        if straightHigh == 14 then
            return { rank = 9, score = PackPokerScore(9, 14), label = "ROYAL FLUSH!" }
        end
        return { rank = 8, score = PackPokerScore(8, straightHigh), label = "Straight Flush (" .. POKER_RANK_NAME[straightHigh] .. " hi)" }
    elseif groups[1].cnt == 4 then
        return { rank = 7, score = PackPokerScore(7, groups[1].v, groups[2].v), label = "Four of a Kind (" .. POKER_RANK_PLURAL[groups[1].v] .. ")" }
    elseif groups[1].cnt == 3 and groups[2] and groups[2].cnt == 2 then
        return { rank = 6, score = PackPokerScore(6, groups[1].v, groups[2].v), label = "Full House (" .. POKER_RANK_PLURAL[groups[1].v] .. ")" }
    elseif isFlush then
        return { rank = 5, score = PackPokerScore(5, vals[1], vals[2], vals[3], vals[4], vals[5]), label = "Flush (" .. POKER_RANK_NAME[vals[1]] .. " hi)" }
    elseif isStraight then
        return { rank = 4, score = PackPokerScore(4, straightHigh), label = "Straight (" .. POKER_RANK_NAME[straightHigh] .. " hi)" }
    elseif groups[1].cnt == 3 then
        return { rank = 3, score = PackPokerScore(3, groups[1].v, groups[2].v, groups[3].v), label = "Three of a Kind (" .. POKER_RANK_PLURAL[groups[1].v] .. ")" }
    elseif groups[1].cnt == 2 and groups[2] and groups[2].cnt == 2 then
        return { rank = 2, score = PackPokerScore(2, groups[1].v, groups[2].v, groups[3].v), label = "Two Pair (" .. POKER_RANK_PLURAL[groups[1].v] .. " & " .. POKER_RANK_PLURAL[groups[2].v] .. ")" }
    elseif groups[1].cnt == 2 then
        return { rank = 1, score = PackPokerScore(1, groups[1].v, groups[2].v, groups[3].v, groups[4].v), label = "Pair of " .. POKER_RANK_PLURAL[groups[1].v] }
    else
        return { rank = 0, score = PackPokerScore(0, vals[1], vals[2], vals[3], vals[4], vals[5]), label = POKER_RANK_NAME[vals[1]] .. " High" }
    end
end

local function ChooseSimHoldemAction(p, poker, betStep)
    local hole = p.cards or {}
    local board = (poker and poker.board) or {}
    local toCall = math.max(0, (poker and poker.currentBet or 0) - (p.streetBet or 0))
    local canRaise = ((poker and poker.streetRaises or 0) < 2) and ((p.bankCopper or 0) >= (toCall + betStep))
    local canCall = (toCall > 0) and ((p.bankCopper or 0) > 0)

    local strength = 0 -- 0..10 scale
    if #board == 0 and #hole == 2 then
        local v1 = POKER_RANK_VAL[string.sub(hole[1], 1, #hole[1] - 1)] or 2
        local v2 = POKER_RANK_VAL[string.sub(hole[2], 1, #hole[2] - 1)] or 2
        local suited = (string.sub(hole[1], #hole[1]) == string.sub(hole[2], #hole[2]))
        if v1 == v2 then
            strength = (v1 >= 10) and 8 or 6
        elseif math.max(v1, v2) >= 13 and math.min(v1, v2) >= 10 then
            strength = suited and 7 or 6
        elseif math.max(v1, v2) >= 12 or suited then
            strength = 4
        else
            strength = 2
        end
    else
        local ev = Games:EvaluateBestHoldemHand(hole, board)
        if ev.rank >= 4 then strength = 9
        elseif ev.rank >= 2 then strength = 7
        elseif ev.rank == 1 then strength = 5
        else strength = 2 end
    end

    local rng = math.random(1, 100)
    if toCall == 0 then
        if canRaise and (strength >= 7 or (strength >= 5 and rng <= 35) or rng <= 12) then
            return "BET"
        end
        return "CHECK"
    else
        if canRaise and (strength >= 8 or (strength >= 6 and rng <= 25)) then
            return "RAISE"
        elseif canCall and (strength >= 4 or (strength >= 2 and rng <= 45)) then
            return "CALL"
        end
        return "FOLD"
    end
end

function Games:EvaluateBestHoldemHand(hole, board)
    local all = {}
    for i = 1, #(hole or {}) do
        if hole[i] and hole[i] ~= "??" then table.insert(all, hole[i]) end
    end
    for i = 1, #(board or {}) do
        if board[i] and board[i] ~= "??" then table.insert(all, board[i]) end
    end

    if #all < 5 then
        if #all == 2 then
            local v1 = POKER_RANK_VAL[string.sub(all[1], 1, #all[1] - 1)] or 2
            local v2 = POKER_RANK_VAL[string.sub(all[2], 1, #all[2] - 1)] or 2
            local hi, lo = math.max(v1, v2), math.min(v1, v2)
            local suited = (string.sub(all[1], #all[1]) == string.sub(all[2], #all[2]))
            if hi == lo then
                return { rank = 1, score = hi, label = "Pocket " .. POKER_RANK_PLURAL[hi] .. "!" }
            end
            return { rank = 0, score = hi, label = POKER_RANK_NAME[hi] .. "-" .. POKER_RANK_NAME[lo] .. (suited and " Suited" or " Offsuit") }
        end
        return { rank = 0, score = 0, label = "Waiting..." }
    end

    if #all == 5 then
        return self:EvaluatePokerHand(all)
    end

    -- Exact best 5-card hand out of 6 or 7 cards (C(7,5) = 21 combos)
    local best = nil
    local n = #all
    for a = 1, n - 4 do
        for b = a + 1, n - 3 do
            for c = b + 1, n - 2 do
                for d = c + 1, n - 1 do
                    for e = d + 1, n do
                        local ev = self:EvaluatePokerHand({ all[a], all[b], all[c], all[d], all[e] })
                        if not best or ev.score > best.score then
                            best = ev
                        end
                    end
                end
            end
        end
    end
    return best or { rank = 0, score = 0, label = "High Card" }
end

local function SpinWeightedSlotSymbol()
    local roll = math.random(1, 100)
    local acc = 0
    for i = 1, #Games.SLOT_SYMBOLS do
        acc = acc + Games.SLOT_SYMBOLS[i].weight
        if roll <= acc then return i end
    end
    return 1
end

function Games:EvaluateSlots(r1, r2, r3)
    local s1 = self.SLOT_SYMBOLS[r1]
    local s2 = self.SLOT_SYMBOLS[r2]
    local s3 = self.SLOT_SYMBOLS[r3]
    if not (s1 and s2 and s3) then return 0, "No match" end
    if r1 == r2 and r2 == r3 then
        if r1 == 6 then return s1.mult3, "JACKPOT 3x Crown (15x)" end
        return s1.mult3, "3x " .. s1.label .. " (" .. s1.mult3 .. "x)"
    elseif r1 == r2 or r1 == r3 then
        return 1.5, "Pair of " .. s1.label .. " (1.5x)"
    elseif r2 == r3 then
        return 1.5, "Pair of " .. s2.label .. " (1.5x)"
    end
    return 0, "No match (need 2+)"
end

---------------------------------------------------------------------
-- Session State, Table Pinning, & Reload Persistence
---------------------------------------------------------------------
function Games:CreateEmptyState()
    local savedGame = FG:GetSetting("lastGame", FG.GAMES.TUG)
    if not FG:IsActiveGame(savedGame) then savedGame = FG.GAMES.TUG end
    return {
        tableId = 0,
        sessionId = 0,
        rev = 0,
        host = nil,
        game = savedGame,
        phase = FG.PHASE.IDLE,
        betCopper = FG:GetSetting("defaultBetCopper", 100000),
        players = {},
        playerWagerRev = {},
        dealer = { cards = {}, revealHole = false },
        turnIndex = 0,
        turnSeq = 0,
        protoVer = 2,
        deathrollMax = 1000,
        deathrollStartCfg = FG:GetSetting("deathrollMax", 0),
        deathrollMode = FG:GetSetting("deathrollMode", "ELIM"),
        deathrollOpener = 0,
        deathrollLast = nil,
        battleMatchup = FG:GetSetting("battleMatchup", 1),
        battle = nil,
        race = nil, -- { winnerIdx, totalTicks, racers = { { path = {}, events = {} }, ... } }
        tug = nil,  -- { phase, countdown, ropePos, p1, p2, elapsed, maxTime, winnerSide, mvpName, mvpPulls, teamSize }
        poker = nil, -- { street, board = {}, currentBet = 0, streetRaises = 0, betStep = 0 }
        spectators = {},
        finishBanner = "",
        bjRules = FG:GetSetting("bjRules", "CASINO"),
        pokerMaxDiscard = FG:GetSetting("pokerMaxDiscard", 3),
        pokerHostPlays = FG:GetSetting("pokerHostPlays", true),
        pokerStakePct = FG:GetSetting("pokerStakePct", 10),
        pvpRakePct = FG:GetSetting("pvpRakePct", 0),
        rakeCopper = 0,
        potCopper = 0,
        paused = false,
        pausedBy = "",
        summaryLines = {},
        ledgerRecorded = false,
    }
end

Games.state = Games:CreateEmptyState()
Games._deck = {}
Games._pokerDiscards = {}
Games._lastAcceptedRev = 0
Games._myPrivatePokerHand = nil -- { host, tableId, sessionId, cards = { ... } }
Games._hostDisconnectPending = false
Games._localAgreedMaxCopper = 0
Games._pausableTimers = {}
Games._remoteCombatants = {}
Games._combatOverride = false
Games._turnSeqPeers = {}
Games._turnSeqWarned = {}

Games.cashoutRequests = {} -- [fullName] = timestamp (priority queue from inbound whispers!)
Games.closingCashoutMode = false

local function BuildRollPattern()
    local tmpl = _G.RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
    -- Korean picks a particle with a "|1a;b;" escape, which may arrive raw or already resolved.
    tmpl = tmpl:gsub("|1[^;]*;[^;]*;", "\1")
    -- Handle both standard (%s/%d) and positional (%1$s/%2$d) WoW global strings cleanly!
    local pat = tmpl:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    pat = pat:gsub("%%%%%d+%%%$s", "(.+)")
    pat = pat:gsub("%%%%s", "(.+)")
    pat = pat:gsub("%%%%%d+%%%$d", "([%%d,]+)")
    pat = pat:gsub("%%%%d", "([%%d,]+)")
    pat = pat:gsub("\1", ".-")
    return "^" .. pat .. "$"
end

function Games:Init()
    self.state = self:CreateEmptyState()
    self._rollPattern = BuildRollPattern()
    -- Recover before discovery or a fast /host can replace the saved table.
    self:RecoverInterruptedRound()

    -- Listen for native WoW server /roll messages AND inbound "cash out" whispers!
    self.rollFrame = CreateFrame("Frame", "GambleMateRollFrame")
    self.rollFrame:RegisterEvent("CHAT_MSG_SYSTEM")
    self.rollFrame:RegisterEvent("CHAT_MSG_WHISPER")
    self.rollFrame:SetScript("OnEvent", function(_, event, msg, sender)
        if event == "CHAT_MSG_SYSTEM" and msg then
            self:OnSystemChatRoll(msg)
        elseif event == "CHAT_MSG_WHISPER" and msg and sender then
            self:OnInboundWhisper(msg, sender)
        end
    end)

    -- Register addon message handlers
    FG.Comm:RegisterHandler("STATE", function(sender, payload)
        self:OnReceiveState(sender, payload)
    end)

    FG.Comm:RegisterHandler("HAND", function(sender, payload)
        self:OnReceivePrivateHand(sender, payload)
    end)

    FG.Comm:RegisterHandler("JOIN", function(sender, payload)
        if self:IsHost() then self:HandlePlayerJoin(sender, payload, true) end
    end)

    FG.Comm:RegisterHandler("LEAVE", function(sender)
        if self:IsHost() then self:HandlePlayerLeave(sender) end
    end)

    FG.Comm:RegisterHandler("ACT", function(sender, payload)
        if self:IsHost() and payload:match("^%d+|") then self:HandlePlayerAction(sender, payload) end
    end)

    FG.Comm:RegisterHandler("SIDE", function(sender, payload)
        if self:IsHost() then self:HandlePickSide(sender, tonumber(payload)) end
    end)

    FG.Comm:RegisterHandler("RACE_CFG", function(sender, payload)
        if self:IsHost() then self:HandleSetMount(sender, payload) end
    end)

    FG.Comm:RegisterHandler("RAIL", function(sender, payload)
        if self:IsHost() then self:HandleRailMessage(sender, payload) end
    end)

    FG.Comm:RegisterHandler("VOTE", function(sender, payload)
        local parts = FG:Split(payload, "|")
        if self:IsHost() and tonumber(parts[1]) == self.state.sessionId and tonumber(parts[2]) == (self.state.termsRev or 0) then
            local role, target, capTag = parts[4], parts[5], parts[6]
            if role == "T2" and not target then capTag, role = role, nil end
            self:HandleNextRoundVote(sender, parts[3], role, FG:UnescapeField(target), true, capTag, tonumber(parts[7]))
        end
    end)

    FG.Comm:RegisterHandler("TUG_PULL", function(sender, payload)
        local sid, count = payload:match("^(%d+)|(%d+)$")
        if self:IsHost() then self:HandleTugPull(sender, tonumber(count), tonumber(sid)) end
    end)

    FG.Comm:RegisterHandler("TUG_SYNC", function(sender, payload)
        self:OnReceiveTugSync(sender, payload)
    end)

    FG.Comm:RegisterHandler("PAUSE", function(sender, payload)
        self:OnReceivePause(sender, payload)
    end)

    FG.Comm:RegisterHandler("COMBAT", function(sender, payload)
        if self:IsHost() then self:OnReceiveMemberCombat(sender, payload) end
    end)

    FG:RegisterCallback("COMBAT_STATE_CHANGED", function(inCombat, who)
        if not self:HasActiveSession() then return end
        if self:IsAuthority() then
            self:UpdateCombatPauseState()
        elseif not FG.simMode and (FG:IsHideOnCombat() or not inCombat) then
            -- Inform Host when we enter/leave combat so Host can pause even if out of range
            FG.Comm:Send("COMBAT", inCombat and "1" or "0")
        end
    end)

    FG:RegisterCallback("SETTINGS_UPDATED", function()
        if self:HasActiveSession() and self:IsAuthority() then
            self:UpdateCombatPauseState()
        end
    end)

    FG.Comm:RegisterHandler("HOST_END", function(sender, payload)
        if self.state.host and FG:SamePlayer(sender, self.state.host) then
            local tid = tonumber(payload)
            if not tid or tid ~= self.state.tableId then
                return
            end
            local tables = FG:GetCharDB().latestHostTable
            if tables then tables[self.state.host:lower()] = { id = self.state.tableId, closed = true } end
            self:ResetLocalState()

            FG:Print(FG:ShortName(sender) .. " closed the gambling table. Any remaining Table Bank balances are safely preserved in your Ledger.")
            FG:FireCallback("STATE_UPDATED")
        end
    end)

    FG:RegisterCallback("LEFT_GROUP", function()
        if not FG.simMode and self:HasActiveSession() then
            -- Never wipe Bank/Journal balances — only close the active table view!
            self:RefundActiveRoundBets()
            self:ClearPersistedSession()
            self:ResetLocalState()
            FG:Print("Left group — table closed. Any Table Bank stacks remain safely saved in your Ledger/Bank.")
            FG:FireCallback("STATE_UPDATED")
        end
    end)

    FG:RegisterCallback("GROUP_CHANGED", function()
        if FG.simMode then return end
        self:UpdateCombatPauseState()
        if self:IsHost() and self.state.phase == FG.PHASE.LOBBY then
            local changed = false
            for _, p in ipairs(self.state.players) do
                if self:IsConfirmed(p) and not FG:IsPlayerInGroup(p.name) then
                    p.nextVote, p.voteRev, changed = "", nil, true
                end
            end
            if changed then
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
            end
        end
        -- Roster grace period (5s): prevents false disconnects when UnitName briefly returns "Unknown" during zoning!
        if self.state.host and not self:IsHost() and not FG:IsPlayerInGroup(self.state.host) then
            if not self._hostDisconnectPending then
                self._hostDisconnectPending = true
                local expectedHost = self.state.host
                local expectedTable = self.state.tableId
                FG:After(5.0, function()
                    self._hostDisconnectPending = false
                    if not FG.simMode and self.state.host == expectedHost and self.state.tableId == expectedTable and not FG:IsPlayerInGroup(expectedHost) then
                        FG:Print("Host " .. FG:ShortName(expectedHost) .. " left the group. Table closed (Bank/Ledger preserved).")
                        self:ResetLocalState()
                        FG:FireCallback("STATE_UPDATED")
                    end
                end)
            end
        end
    end)

    -- Recover Host's saved table if Host just reloaded mid-session while still in group!
    FG:After(1.5, function()
        self:RestoreHostSessionIfNeeded()
    end)
end

function Games:PersistActiveSession()
    if FG.simMode then return end
    local db = FG:GetCharDB()
    if not db then return end
    if self:IsHost() and self:HasActiveSession() then
        local s = self.state
        -- Persist actual debits separately from the lobby stake preview.
        local playerNames = {}
        for i = 1, #(s.players or {}) do
            table.insert(playerNames, {
                name = s.players[i].name, side = s.players[i].side or 1,
                committed = s.phase == FG.PHASE.PLAYING and s.players[i].collectedCopper or 0,
                cash = s.players[i].nextVote == "CASH",
            })
        end
        db.activeSession = {
            phase = s.phase,
            host = s.host,
            settled = s.phase ~= FG.PHASE.PLAYING,
            pokerStakePct = s.pokerStakePct,
            tableId = s.tableId,
            sessionId = s.sessionId,
            rev = s.rev,
            game = s.game,
            betCopper = s.betCopper,
            bjRules = s.bjRules,
            deathrollStartCfg = s.deathrollStartCfg,
            deathrollMode = s.deathrollMode,
            battleMatchup = s.battleMatchup,
            pokerMaxDiscard = s.pokerMaxDiscard,
            pokerHostPlays = s.pokerHostPlays,
            pvpRakePct = s.pvpRakePct,
            players = playerNames,
        }
    else
        db.activeSession = nil
    end
end

function Games:ClearPersistedSession()
    if FG.simMode then return end
    local db = FG:GetCharDB()
    if db then db.activeSession = nil end
end

function Games:RecoverInterruptedRound()
    if FG.simMode or self:HasActiveSession() then return end
    local db = FG:GetCharDB()
    local saved = db and db.activeSession
    -- Pre-upgrade snapshots lacked the phase. Only use actual journal
    -- debits for that exact round, net of any earlier cancellation.
    if not saved or FG.Ledger:HasRecordedSession(saved.sessionId, saved.host, saved.tableId) then return end
    if not saved.phase and saved.sessionId then
        local unpaid = {}
        for _, entry in ipairs(db.journal or {}) do
            if entry.roundId == saved.sessionId then
                if entry.type == "WIN" or entry.type == "RAKE" then return end
                if entry.type == "BET" or entry.type == "REFUND" then
                    local name = entry.counterparty
                    unpaid[name] = (unpaid[name] or 0) - entry.copper
                end
            end
        end
        for _, p in ipairs(saved.players or {}) do p.committed = unpaid[p.name] end
        saved.phase = FG.PHASE.PLAYING
    end
    if saved.phase ~= FG.PHASE.PLAYING or saved.settled then return end
    for _, p in ipairs(saved.players or {}) do
        if (p.committed or 0) > 0 and p.name and not FG:IsMe(p.name) then
            local amount = p.committed
            p.committed = 0
            FG.Ledger:AdjustBank(p.name, amount, "REFUND", saved.sessionId, "Interrupted round")
        end
    end
    saved.settled = true
    saved.phase = FG.PHASE.LOBBY
end

function Games:RestoreHostSessionIfNeeded()
    self:RecoverInterruptedRound()
    if FG.simMode or self:HasActiveSession() then return end
    local db = FG:GetCharDB()
    local saved = db and db.activeSession
    if not saved or not saved.tableId then return end
    if not FG:IsActiveGame(saved.game) or not FG:IsInActiveGroup() then
        self:ClearPersistedSession()
        return
    end

    self.state = self:CreateEmptyState()
    self.state.tableId = saved.tableId
    self.state.sessionId = self:NextId(saved.sessionId or saved.tableId)
    self.state.rev = (saved.rev or 0) + 1
    self.state.host = FG:GetMyFullName()
    self.state.game = saved.game or self.state.game
    self.state.phase = FG.PHASE.LOBBY
    self.state.betCopper = saved.betCopper or self.state.betCopper
    self.state.bjRules = saved.bjRules or self.state.bjRules
    self.state.deathrollStartCfg = saved.deathrollStartCfg or 0
    self.state.deathrollMode = saved.deathrollMode or "ELIM"
    self.state.battleMatchup = saved.battleMatchup or 1
    self.state.pokerMaxDiscard = saved.pokerMaxDiscard or 3
    self.state.pokerStakePct = saved.pokerStakePct or self.state.pokerStakePct
    self.state.pokerHostPlays = saved.pokerHostPlays and true or false
    self.state.pvpRakePct = saved.pvpRakePct or 0
    self.state.deathrollMax = self:GetDeathrollStartMax()

    for i = 1, #(saved.players or {}) do
        local sp = saved.players[i]
        if sp.name and not sp.cash and (FG:IsMe(sp.name) or FG:IsPlayerInGroup(sp.name)) then
            local p = self:AddPlayerInternal(sp.name)
            if p then p.side = sp.side or 1 end
        end
    end
    self:RefreshPlayerBanks()
    self:UpdateCombatPauseState()
    self:BroadcastState()
    FG:Print(FG.COLORS.GREEN .. "Restored your active Gamble Mate table & Table Bank balances after reload!|r")
    FG:FireCallback("STATE_UPDATED")
end

function Games:ResetLocalState()
    if self:IsAuthority() then
        self:RefundActiveRoundBets()
    elseif not FG.simMode and self:HasActiveSession() and FG._inCombatState then
        FG.Comm:Send("COMBAT", "0")
    end
    self._simPending = false
    self._autoContinuePending = false
    self._pendingRejoin, self._sittingOutNext, self._pendingRailTarget = nil, nil, nil
    self.closingCashoutMode = false
    self.cashoutRequests = {}
    self:StopTugTimers()
    self:CancelAllPausableTimers()
    self._remoteCombatants = {}
    self._combatOverride = false
    self._combatOverrideWho = nil
    self._turnSeqPeers = {}
    self._turnSeqWarned = {}
    local prevBet = (self.state and self.state.betCopper) or FG:GetSetting("defaultBetCopper", 100000)
    local prevGame = (self.state and self.state.game) or FG:GetSetting("lastGame", FG.GAMES.TUG)
    if not FG:IsActiveGame(prevGame) then prevGame = FG.GAMES.TUG end
    self.state = self:CreateEmptyState()
    self.state.betCopper = prevBet
    self.state.game = prevGame
    self._deck = {}
    self._pokerDiscards = {}
    self._lastAcceptedRev = 0
    self._myPrivatePokerHand = nil
    self._localAgreedMaxCopper = 0
end

---------------------------------------------------------------------
-- Combat Pause Engine & Pausable Game Timers
---------------------------------------------------------------------
function Games:IsCombatPaused()
    return self.state and self.state.paused and true or false
end

function Games:CancelPausableTimer(key)
    local entry = self._pausableTimers and self._pausableTimers[key]
    if entry then
        if entry.ticker and entry.ticker.Cancel then
            entry.ticker:Cancel()
        end
        self._pausableTimers[key] = nil
    end
end

function Games:CancelAllPausableTimers()
    if not self._pausableTimers then return end
    for k, entry in pairs(self._pausableTimers) do
        if entry and entry.ticker and entry.ticker.Cancel then
            entry.ticker:Cancel()
        end
        self._pausableTimers[k] = nil
    end
end

function Games:SchedulePausableAfter(key, delaySec, fn)
    self._pausableTimers = self._pausableTimers or {}
    self:CancelPausableTimer(key)
    local remaining = tonumber(delaySec) or 0
    if remaining <= 0 and not self:IsCombatPaused() then fn() return end
    local step = 0.05
    local entry = {}
    self._pausableTimers[key] = entry
    local function tick()
        if self._pausableTimers[key] ~= entry then return end
        if not self:IsCombatPaused() then
            remaining = remaining - step
            if remaining <= 0.000001 then
                self:CancelPausableTimer(key)
                fn()
                return
            end
        end
        if not entry.ticker then FG:After(step, tick) end
    end
    entry.ticker = FG:NewTicker(step, tick)
    if not entry.ticker and C_Timer and C_Timer.After then FG:After(step, tick) end
end

function Games:BroadcastPauseState()
    if not self:IsAuthority() or not self.state then return end
    local payload = (self.state.paused and "1" or "0") .. "|" .. FG:EscapeField(self.state.pausedBy or "")
    if not FG.simMode then
        FG.Comm:Send("PAUSE", payload)
    end
end

function Games:OnReceivePause(sender, payload)
    if self:IsAuthority() then return end
    if not self.state or not self.state.host or not FG:SamePlayer(sender, self.state.host) then return end
    local parts = FG:Split(tostring(payload or ""), "|")
    local want = (parts[1] == "1")
    local who = FG:UnescapeField(parts[2] or "")
    local changed = (self.state.paused ~= want) or (self.state.pausedBy ~= who)
    self.state.paused = want
    self.state.pausedBy = want and who or ""
    if changed then
        FG:FireCallback("COMBAT_PAUSE_CHANGED", want, self.state.pausedBy)
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:OnReceiveMemberCombat(sender, payload)
    if not self:IsAuthority() or not self:HasActiveSession() then return end
    local norm = FG:NormalizeName(sender)
    if not norm or not self:GetPlayerEntry(norm) then return end
    self._remoteCombatants = self._remoteCombatants or {}
    if tostring(payload or "") == "1" then
        self._remoteCombatants[norm] = true
    else
        self._remoteCombatants[norm] = nil
    end
    self:UpdateCombatPauseState()
end

function Games:UpdateCombatPauseState()
    if not self:IsAuthority() or not self:HasActiveSession() then return end
    local combatant = nil

    -- Local combat detection (active when Host has Hide & Pause on Combat enabled)
    local inCombat, who
    if FG:IsHideOnCombat() then inCombat, who = FG:IsAnyMemberInCombat() end
    local currentWho = who or FG:GetMyFullName()
    if not inCombat or (self._combatOverride and not FG:SamePlayer(self._combatOverrideWho, currentWho)) then
        self._combatOverride = false
        self._combatOverrideWho = nil
    end
    if inCombat and not self._combatOverride then
        combatant = currentWho
    end

    -- Remote table member combat report (any player at the table with Hide & Pause enabled)
    if self._remoteCombatants then
        for nm, active in pairs(self._remoteCombatants) do
            if not self:GetPlayerEntry(nm) or not FG:IsPlayerInGroup(nm) then
                self._remoteCombatants[nm] = nil
            elseif active and not combatant then
                combatant = nm
            end
        end
    end

    local wantPause = (combatant ~= nil)
    local wantBy = wantPause and combatant or ""
    if self.state.paused ~= wantPause or self.state.pausedBy ~= wantBy then
        self.state.paused = wantPause
        self.state.pausedBy = wantBy
        self:BroadcastPauseState()
        FG:FireCallback("COMBAT_PAUSE_CHANGED", wantPause, wantBy)
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:ForceResumeCombat()
    if not self:HasActiveSession() then return end
    if not self:IsAuthority() then
        FG:PrintError("Only the table Host can force-resume a combat pause.")
        return
    end
    if not self:IsCombatPaused() then return end
    -- Suppress the current locally observed combat only. A remote-only
    -- override must not swallow the next independent combat report.
    local localCombat, localWho
    if FG:IsHideOnCombat() then localCombat, localWho = FG:IsAnyMemberInCombat() end
    self._combatOverride = localCombat and true or false
    self._combatOverrideWho = localCombat and (localWho or FG:GetMyFullName()) or nil
    self._remoteCombatants = {}
    if FG.simMode and FG._simCombatActive then
        FG._simCombatActive = false
        FG:EvaluateCombatState(true)
    end
    self.state.paused = false
    self.state.pausedBy = ""
    self:BroadcastPauseState()
    FG:Print(FG.COLORS.GREEN .. "Table force-resumed by Host.|r")
    FG:FireCallback("COMBAT_PAUSE_CHANGED", false, "")
    FG:FireCallback("STATE_UPDATED")
end

function Games:HasActiveSession()
    return self.state and self.state.host ~= nil and self.state.phase ~= FG.PHASE.IDLE
end

function Games:IsHost()
    return self.state and self.state.host ~= nil and FG:IsMe(self.state.host)
end

-- True when this client owns game engine authority (real Host, OR local Bot Host in Sim Player Mode!)
function Games:IsAuthority()
    if self:IsHost() then return true end
    return FG.simMode and FG.simAsPlayer and self.state and self.state.host ~= nil and FG:IsSimBot(self.state.host)
end

function Games:GetPlayerEntry(name)
    local norm = FG:NormalizeName(name)
    if not norm then return nil, nil end
    for i = 1, #self.state.players do
        if self.state.players[i].name == norm then
            return self.state.players[i], i
        end
    end
    for i = 1, #self.state.players do
        if FG:SamePlayer(self.state.players[i].name, norm) then
            return self.state.players[i], i
        end
    end
    return nil, nil
end

function Games:GetMyPlayerEntry()
    return self:GetPlayerEntry(FG:GetMyFullName())
end

function Games:SetTurnIndex(index)
    self.state.turnIndex = index
    if index > 0 then self.state.turnSeq = (self.state.turnSeq or 0) + 1 end
end

function Games:GetCurrentTurnPlayer()
    local idx = self.state.turnIndex
    if idx and idx >= 1 and idx <= #self.state.players then
        return self.state.players[idx]
    end
    return nil
end

function Games:IsMyTurn()
    if self.state and self.state.phase == FG.PHASE.PLAYING and self.state.game == FG.GAMES.DICE then
        local me = self:GetMyPlayerEntry()
        return me ~= nil and me.status == "PLAYING" and me.roll == nil
    end
    local p = self:GetCurrentTurnPlayer()
    return p ~= nil and p.role ~= "RAIL" and FG:IsMe(p.name)
end

---------------------------------------------------------------------
-- Table Bank Sync & Host Liquidity / Exposure Checks
---------------------------------------------------------------------
function Games:GetHostBankrollCopper()
    return FG.simMode and 500000000 or ((GetMoney and GetMoney()) or 0)
end

function Games:GetAvailablePlayerBankCopper(name)
    local balance = FG.Ledger and FG.Ledger:GetBankBalance(name) or 0
    local reserved = FG.Trade and FG.Trade:GetReservedCashoutCopper(name) or 0
    return balance - reserved
end

function Games:RefreshPlayerBanks()
    if not self.state then return end
    local entry = self:GetRoundEntryCopper()
    local isAuth = self:IsAuthority()
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        if isAuth then
            if p.name == self.state.host then
                p.bankCopper = self:GetHostBankrollCopper()
            else
                p.bankCopper = FG.Ledger and FG.Ledger:GetBankBalance(p.name) or 0
            end
        end
        if self.state.phase == FG.PHASE.LOBBY then
            p.bet = entry
            if isAuth then
                p.paidBet = (p.name == self.state.host) or self:GetAvailablePlayerBankCopper(p.name) >= entry
            end
            p.collectedCopper = 0
        end
    end
    self:RecalcPot()
end

function Games:DepositToBank(playerName, copperReceived, note)
    if not self:IsAuthority() then return false end
    local norm = FG:NormalizeName(playerName)
    if not norm or norm == self.state.host then return false end
    copperReceived = math.floor(tonumber(copperReceived) or 0)
    if copperReceived <= 0 then return false end

    FG.Ledger:AdjustBank(norm, copperReceived, "DEPOSIT", self.state.sessionId or 0, note or "Table Bank deposit")

    -- Auto-seat player if they aren't seated yet (in Lobby or Payout), or queue auto-rejoin if mid-round!
    if self.state.phase == FG.PHASE.LOBBY or self.state.phase == FG.PHASE.PAYOUT then
        local existing = self:GetPlayerEntry(norm)
        if not existing then
            local p = self:AddPlayerInternal(norm)
            if p then
                p.nextVote = "" -- Pause so they can pick their horse / bet before locking in!
                if self.state.phase == FG.PHASE.PAYOUT then
                    p.status = "NEXT"
                    p.resultText = "Deposited"
                    p.payoutPaid = true
                end
                if self._pendingRailTarget and self._pendingRailTarget[norm] and p.role == "RAIL" then
                    local qt = self:GetPlayerEntry(self._pendingRailTarget[norm])
                    if qt and qt.role ~= "RAIL" then p.backTarget = qt.name end
                    self._pendingRailTarget[norm] = nil
                end
            end
            for i = #(self.state.spectators or {}), 1, -1 do
                if self.state.spectators[i] == norm then
                    table.remove(self.state.spectators, i)
                end
            end
        elseif existing.nextVote == "CASH" or existing.nextVote == "SKIP" then
            existing.nextVote = ""
        end
        if self._pendingRejoin then self._pendingRejoin[norm] = nil end
        if self._sittingOutNext then self._sittingOutNext[norm] = nil end
    elseif self.state.phase == FG.PHASE.PLAYING then
        if not self:GetPlayerEntry(norm) then
            self._pendingRejoin = self._pendingRejoin or {}
            self._pendingRejoin[norm] = true
        end
    end

    self:RefreshPlayerBanks()
    self:BalanceSimTugBots()
    self:RecalcPot()
    FG:PlaySound("COIN")
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
    return true
end

function Games:OnInboundWhisper(msg, sender)
    if FG.simMode or FG:IsSecret(msg, sender) then return end
    if not self:IsHost() or not self:HasActiveSession() then return end
    local lower = tostring(msg or ""):lower()
    if not (lower:find("cash out", 1, true) or lower:find("cashout", 1, true) or lower:match("^%s*cash%s*$") or lower:find("withdraw", 1, true)) then
        return
    end
    local norm = FG:NormalizeName(sender)
    if not norm or FG:IsMe(norm) then return end
    local bal = FG.Ledger and FG.Ledger:GetBankBalance(norm) or 0
    if bal <= 0 then return end

    self.cashoutRequests[norm] = (GetTime and GetTime()) or 1
    FG:PlaySound("COIN")
    FG:Print(FG.COLORS.GOLD .. FG:ShortName(norm) .. " whispered to CASH OUT (" .. FG:FormatMoney(bal) .. ")!|r Click " .. FG.COLORS.GREEN .. "'Cash Out " .. FG:ShortName(norm) .. "'|r or type " .. FG.COLORS.BLUE .. "/gmate pay|r to open trade!")
    FG:FireCallback("STATE_UPDATED")
end

function Games:CashOutFromBank(playerName, copperPaid, note)
    if not self:IsAuthority() then return false end
    local norm = FG:NormalizeName(playerName)
    if not norm or norm == self.state.host then return false end
    copperPaid = math.floor(tonumber(copperPaid) or 0)
    if copperPaid <= 0 or copperPaid > FG.Ledger:GetBankBalance(norm) then return false end

    local newBal = FG.Ledger:AdjustBank(norm, -copperPaid, "CASHOUT", self.state.sessionId or 0, note or "Table Bank cash-out")
    if newBal <= 0 then
        self.cashoutRequests[norm] = nil
    end
    self:RefreshPlayerBanks()
    if self.state.phase == FG.PHASE.PLAYING and self.state.game == FG.GAMES.POKER then
        local p = self:GetPlayerEntry(norm)
        if p and p.role ~= "RAIL" and p.status ~= "FOLD" and not p.allIn and newBal <= 0
            and (p.streetBet or 0) >= ((self.state.poker and self.state.poker.currentBet) or 0) then
            p.allIn, p.resultText = true, "All-In"
            if p == self:GetCurrentTurnPlayer() then
                p.status, p.acted = "WAITING", true
                if self:IsCombatPaused() then
                    local st, turnSeq = self.state, self.state.turnSeq
                    self:SchedulePausableAfter("poker_cashout_turn", 0, function()
                        if self.state ~= st or st.phase ~= FG.PHASE.PLAYING or st.turnSeq ~= turnSeq
                            or self:GetCurrentTurnPlayer() ~= p then return end
                        self:AdvancePokerTurn(st.turnIndex)
                        self:BroadcastState()
                        FG:FireCallback("STATE_UPDATED")
                        self:ScheduleSimBotTurn()
                    end)
                else
                    self:AdvancePokerTurn(self.state.turnIndex)
                    self:ScheduleSimBotTurn()
                end
            end
        end
    end
    FG:PlaySound("COIN")

    -- If we are closing the table and cashing out players one by one, advance cleanly!
    if self.closingCashoutMode then
        local nextAcct = self:GetNextBankCashoutAccount()
        if not nextAcct then
            self.closingCashoutMode = false
            FG:Print(FG.COLORS.GREEN .. "All players cashed out — closing table!|r")
            self:CloseTable(true)
            return true
        else
            FG:Print(FG.COLORS.GOLD .. "Next Cash Out:|r " .. FG:ShortName(nextAcct.name) .. " (" .. FG:FormatMoney(nextAcct.balance) .. ") — click Close or Cash Out to trade next!")
        end
    end

    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
    return true
end

function Games:GetHostLiquidityStatus()
    local hostGold = self:GetHostBankrollCopper()
    local obligations = (FG.Ledger and FG.Ledger:GetTotalBankLiability()) or 0
    local hostCommitted, escrowCommitted = 0, 0
    if self.state and self.state.phase == FG.PHASE.PLAYING then
        for _, p in ipairs(self.state.players) do
            if p.name == self.state.host then
                hostCommitted = p.collectedCopper or 0
            else
                escrowCommitted = escrowCommitted + (p.collectedCopper or 0)
            end
        end
    end
    -- Chips in the pot are unavailable even after being debited from the Bank.
    obligations = obligations + escrowCommitted
    local freeGold = hostGold - obligations - hostCommitted
    local bet = (self.state and self.state.betCopper) or 0
    local readyCount = #(self:GetReadyPlayers())
    local maxExposure = 0
    if self.state and self.state.game == FG.GAMES.SLOTS then
        maxExposure = readyCount * bet * 14 -- 15x Crown minus 1x bet already debited
    elseif self.state and self.state.game == FG.GAMES.BLACKJACK then
        maxExposure = readyCount * bet * 3 -- worst-case double / blackjack
    end
    return {
        hostGold = hostGold,
        obligations = obligations,
        hostCommitted = hostCommitted,
        freeGold = freeGold,
        maxExposure = maxExposure,
        canCover = (freeGold >= maxExposure),
    }
end

function Games:GetBattleImpliedPayouts()
    local st = self.state
    if not st then return { c1 = 0, c2 = 0, pot = 0, mult1 = 0, mult2 = 0, pay1 = 0, pay2 = 0 } end
    local isPlaying = (st.phase == FG.PHASE.PLAYING)
    local entry = self:GetRoundEntryCopper()
    local c1, c2 = 0, 0
    for i = 1, #(st.players or {}) do
        local p = st.players[i]
        local active = isPlaying or (p.nextVote ~= "SKIP" and p.nextVote ~= "CASH" and (p.name == st.host or (p.bankCopper or 0) >= entry))
        if active then
            if p.side == 2 then c2 = c2 + 1 else c1 = c1 + 1 end
        end
    end
    local bet = st.betCopper or 0
    local pot = (isPlaying and (st.potCopper or 0) > 0) and st.potCopper or ((c1 + c2) * bet)
    local dist = self:ComputePvpDistribution(pot, 1)
    local pay1 = (c1 > 0) and math.floor(dist / c1) or 0
    local pay2 = (c2 > 0) and math.floor(dist / c2) or 0
    local mult1 = (bet > 0 and pay1 > 0) and (pay1 / bet) or 0
    local mult2 = (bet > 0 and pay2 > 0) and (pay2 / bet) or 0
    return { c1 = c1, c2 = c2, pot = pot, mult1 = mult1, mult2 = mult2, pay1 = pay1, pay2 = pay2 }
end

---------------------------------------------------------------------
-- Host Controls
---------------------------------------------------------------------
-- Monotonic across fast lobby cycles and reloads (time() has second precision).
function Games:NextId(previous)
    local db = FG:GetCharDB()
    db.lastTableSequence = math.max((time and time() or 1000) * 100 + math.random(10, 99),
        (db.lastTableSequence or 0) + 1, (previous or 0) + 1)
    return db.lastTableSequence
end

function Games:ClaimHost(gameId, betCopper)
    if self:HasActiveSession() and (self.state.phase == FG.PHASE.PLAYING or self.closingCashoutMode or self:IsCombatPaused()) then
        FG:PrintError("Finish or cancel the current round and close out the table first.")
        return false
    end
    self:RecoverInterruptedRound()
    if not FG:IsInActiveGroup() then
        FG:PrintError("You must be in a Party or Raid to host a gambling table.")
        return false
    end

    -- Strictly block hijacking any other host's active table in ANY phase!
    if self.state.host and not FG:IsMe(self.state.host) and self.state.phase ~= FG.PHASE.IDLE then
        FG:PrintError(FG:ShortName(self.state.host) .. " is already hosting an active table.")
        return false
    end

    local chosenGame = gameId or (self.state and self.state.game) or FG:GetSetting("lastGame", FG.GAMES.TUG)
    if not FG:IsActiveGame(chosenGame) then chosenGame = FG.GAMES.TUG end
    local chosenBet = betCopper or (self.state and self.state.betCopper) or FG:GetSetting("defaultBetCopper", 100000)
    if chosenBet < 100 then chosenBet = 100 end

    FG:SaveSetting("lastGame", chosenGame)
    FG:SaveSetting("defaultBetCopper", chosenBet)
    self:CancelAutoStart()

    local prevPlayers = (self:IsHost() and self.state.players) or nil
    local prevTableId = (self:IsHost() and self.state.tableId and self.state.tableId > 0) and self.state.tableId or nil
    local prevRev = (self:IsHost() and self.state.rev) or 0

    self.state = self:CreateEmptyState()
    self.state.tableId = prevTableId or self:NextId()
    if not prevTableId then
        self._turnSeqPeers, self._turnSeqWarned = {}, {}
    end
    self.state.sessionId = self:NextId()
    self.state.rev = prevRev + 1
    self.state.host = FG:GetMyFullName()
    self.state.game = chosenGame
    self.state.phase = FG.PHASE.LOBBY
    self.state.betCopper = chosenBet
    self.state.deathrollMax = self:GetDeathrollStartMax()
    local savedMatchup = FG:GetSetting("battleMatchup", 1)
    if savedMatchup < 1 or savedMatchup > #self.BATTLE_MATCHUPS then savedMatchup = 1 end
    self.state.battleMatchup = savedMatchup
    self._deck = {}
    self._pokerDiscards = {}
    self._myPrivatePokerHand = nil

    if self:IsHostSeatedGame(chosenGame) then
        self:AddPlayerInternal(self.state.host, nil, true)
    end

    -- Preserve seated group players when returning to Lobby (skip anyone who cashed out; Bank stacks stay 100% intact!)
    if prevPlayers then
        for i = 1, #prevPlayers do
            local prevP = prevPlayers[i]
            local nm = prevP.name
            if nm == self.state.host or (prevP.nextVote ~= "CASH" and FG:IsPlayerInGroup(nm)) then
                local p = self:AddPlayerInternal(nm, nil, true)
                if p then
                    p.side = prevP.side or 1
                    p.mountId = prevP.mountId or p.mountId
                    p.mountName = self:SanitizeMountName(prevP.mountName, p.mountId)
                    p.role = prevP.role or p.role
                    p.backTarget = prevP.nextBackTarget ~= "" and prevP.nextBackTarget or prevP.backTarget or p.backTarget
                    p.nextBackTarget = ""
                    p.nextVote = ""
                end
            end
        end
    end

    -- Only a newly opened table can invite existing Bank accounts automatically.
    if not prevPlayers and FG.Ledger then
        local accts = FG.Ledger:GetSortedBankAccounts()
        for i = 1, #accts do
            if accts[i].balance > 0 and FG:IsPlayerInGroup(accts[i].name) then
                self:AddPlayerInternal(accts[i].name, nil, true)
            end
        end
    end

    -- In Solo Simulator Mode, populate simulated bots and seed their virtual Table Bank stacks once!
    if FG.simMode then
        for i = 1, #FG.SIM_BOTS do
            local b = FG.SIM_BOTS[i]
            if b.defaultPaid and FG.Ledger:GetBankBalance(b.fullName) == 0 then
                FG.Ledger:AdjustBank(b.fullName, chosenBet * 10, "DEPOSIT", self.state.sessionId, "Sim Bot starting stack")
            end
            if not self.cashoutRequests[b.fullName] then self:AddPlayerInternal(b.fullName, nil, true) end
        end
    end

    self:NormalizeSeatAndRailRoles(false)
    self:RefreshPlayerBanks()
    self:UpdateCombatPauseState()
    self:BalanceSimTugBots()
    self:RecalcPot()
    self:BroadcastState()

    if not prevTableId then
        local info = FG.GAME_INFO[chosenGame]
        FG.Comm:SendGroupChat(string.format(
            "[Gamble Mate] %s is hosting %s (%s bet)! Deposit gold to Host's Table Bank to play.",
            FG:ShortName(self.state.host),
            info and info.name or chosenGame,
            FG:FormatMoneyPlain(chosenBet)
        ))
    end
    FG:FireCallback("STATE_UPDATED")
    if FG.simMode then
        self:ScheduleSimBotLobbyVotes()
    end
    return true
end

-- Start a Bot-Hosted table (Jaina-SimBot as Host) so you can test the 100% authentic Player experience locally!
function Games:StartSimAsPlayerTable(gameId, betCopper, preserveExisting)
    if not FG.simMode then return false end
    self:RefundActiveRoundBets()
    self:CancelAutoStart()
    FG.simAsPlayer = true

    local chosenGame = gameId or (self.state and self.state.game) or FG:GetSetting("lastGame", FG.GAMES.TUG)
    if not FG:IsActiveGame(chosenGame) then chosenGame = FG.GAMES.TUG end
    local chosenBet = betCopper or (self.state and self.state.betCopper) or FG:GetSetting("defaultBetCopper", 100000)
    if chosenBet < 100 then chosenBet = 100 end

    FG:SaveSetting("lastGame", chosenGame)
    FG:SaveSetting("defaultBetCopper", chosenBet)

    local botHost = FG.SIM_BOT_POOL[1].fullName
    local prevPlayers = (preserveExisting and self.state and self.state.players) or nil
    local prevTableId = (preserveExisting and self.state and self.state.tableId and self.state.tableId > 0) and self.state.tableId or nil
    local prevRev = (preserveExisting and self.state and self.state.rev) or 0

    self.state = self:CreateEmptyState()
    self.state.tableId = prevTableId or self:NextId()
    self.state.sessionId = self:NextId()
    self.state.rev = prevRev + 1
    self.state.host = botHost
    self._turnSeqPeers, self._turnSeqWarned = {}, {}
    self.state.termsRev = 0
    self.state.game = chosenGame
    self.state.phase = FG.PHASE.LOBBY
    self.state.betCopper = chosenBet
    self.state.deathrollMax = self:GetDeathrollStartMax()
    local savedMatchup = FG:GetSetting("battleMatchup", 1)
    if savedMatchup < 1 or savedMatchup > #self.BATTLE_MATCHUPS then savedMatchup = 1 end
    self.state.battleMatchup = savedMatchup
    self._deck = {}
    self._pokerDiscards = {}
    self._myPrivatePokerHand = nil
    self._betChangedNotice = nil

    -- Seat Bot Host Jaina if this game seats the host
    if self:IsHostSeatedGame(chosenGame) then
        self:AddPlayerInternal(botHost, nil, true)
    end

    -- Preserve players if returning to Lobby from Payout (keeps YOUR seat & Table Bank stack; skips cashed-out players!)
    if prevPlayers then
        for i = 1, #prevPlayers do
            local prevP = prevPlayers[i]
            local nm = prevP.name
            if nm == botHost or prevP.nextVote ~= "CASH" then
                local p = self:AddPlayerInternal(nm, nil, true)
                if p then
                    p.side = prevP.side or 1
                    p.mountId = prevP.mountId or p.mountId
                    p.mountName = self:SanitizeMountName(prevP.mountName, p.mountId)
                    p.role = prevP.role or p.role
                    p.backTarget = prevP.nextBackTarget ~= "" and prevP.nextBackTarget or prevP.backTarget or p.backTarget
                    p.nextBackTarget = ""
                    p.nextVote = ""
                end
            end
        end
    end

    -- Populate remaining Sim Bots and seed their virtual Table Bank stacks
    for i = 2, #FG.SIM_BOTS do
        local b = FG.SIM_BOTS[i]
        if b.defaultPaid and FG.Ledger and FG.Ledger:GetBankBalance(b.fullName) == 0 then
            FG.Ledger:AdjustBank(b.fullName, chosenBet * 10, "DEPOSIT", self.state.sessionId, "Sim Bot starting stack")
        end
        if not self.cashoutRequests[b.fullName] then self:AddPlayerInternal(b.fullName, nil, true) end
    end

    self:NormalizeSeatAndRailRoles(false)
    self:RefreshPlayerBanks()
    self:UpdateCombatPauseState()
    self:BalanceSimTugBots()
    self:RecalcPot()
    FG:FireCallback("STATE_UPDATED")
    self:ScheduleSimBotLobbyVotes()

    self:SyncLobbyTerms()
    if not preserveExisting then
        local info = FG.GAME_INFO[chosenGame]
        FG:Print(string.format("%s[SIM PLAYER]|r %s opened a %s table (%s buy-in). Click %sJoin table|r -> %sDeposit|r, pick your bet, then click %sLock Bet|r!",
            FG.COLORS.PURPLE, FG:ShortName(botHost), info and info.display or chosenGame, FG:FormatMoneyPlain(chosenBet),
            FG.COLORS.GREEN, FG.COLORS.GOLD, FG.COLORS.GREEN))
    end
    return true
end

-- Dynamically adds or trims Sim Bots when switching between 4 / 10 / 20 / 40-man raid size in Lobby!
function Games:SyncSimLobbyRoster()
    if not FG.simMode or not self:IsAuthority() or not self:HasActiveSession() then return end
    if self.state.phase ~= FG.PHASE.LOBBY then return end
    local allowed = {}
    for i = 1, #FG.SIM_BOTS do
        allowed[FG.SIM_BOTS[i].fullName] = true
    end
    -- Trim bots above the newly selected raid size (never remove Bot Host!)
    for i = #self.state.players, 1, -1 do
        local nm = self.state.players[i].name
        if FG:IsSimBot(nm) and nm ~= self.state.host and not allowed[nm] then
            table.remove(self.state.players, i)
        end
    end
    -- Add any newly enabled bots and seed their virtual stacks
    local bet = self.state.betCopper or 100000
    for i = 1, #FG.SIM_BOTS do
        local b = FG.SIM_BOTS[i]
        if b.fullName ~= self.state.host or self:IsHostSeatedGame(self.state.game) then
            if b.fullName ~= self.state.host and b.defaultPaid and FG.Ledger and FG.Ledger:GetBankBalance(b.fullName) == 0 then
                FG.Ledger:AdjustBank(b.fullName, bet * 10, "DEPOSIT", self.state.sessionId or 0, "Sim Bot starting stack")
            end
            self:AddPlayerInternal(b.fullName)
        end
    end
    self:NormalizeSeatAndRailRoles(false)
    self:RefreshPlayerBanks()
    self:BalanceSimTugBots()
    self:CancelPausableTimer("sim_vote_1")
    self:CancelPausableTimer("sim_vote_2")
    if self.state.game ~= FG.GAMES.TUG then self:ScheduleSimBotLobbyVotes() end
    self:RecalcPot()
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

-- Dynamically balance Sim Bots around human player(s) in Tug of War Lobby so Sim Mode always forms clean even teams (N vs N)!
function Games:BalanceSimTugBots()
    if not FG.simMode or not self:IsAuthority() or not self.state then return end
    if self.state.game ~= FG.GAMES.TUG or self.state.phase ~= FG.PHASE.LOBBY then return end

    local entry = self:GetRoundEntryCopper()
    local h1, h2 = 0, 0
    local bots = {}
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        local funded = (p.name == self.state.host) or ((p.bankCopper or 0) >= entry)
        if funded and p.nextVote ~= "CASH" then
            if FG:IsSimBot(p.name) then
                -- Re-evaluate all funded Sim Bots (including any bot that previously sat out for parity!)
                table.insert(bots, p)
            elseif p.nextVote ~= "SKIP" then
                if p.side == 2 then h2 = h2 + 1 else h1 = h1 + 1 end
            end
        end
    end

    local totalFunded = h1 + h2 + #bots
    if (totalFunded % 2) == 1 and #bots > 0 then
        local sitBot = table.remove(bots)
        sitBot.nextVote = "SKIP"
    end

    local targetEach = math.floor((h1 + h2 + #bots) / 2)
    local c1, c2 = h1, h2
    for i = 1, #bots do
        local b = bots[i]
        if c1 < targetEach then
            b.side = 1; c1 = c1 + 1
        else
            b.side = 2; c2 = c2 + 1
        end
        b.nextVote = "CONT"
        b.voteRev = self.state.termsRev or 0
    end
end

function Games:HostChangeBuyIn(newBetCopper)
    if not self:IsAuthority() or not self:HasActiveSession() then return false end
    if self.state.phase ~= FG.PHASE.PAYOUT and self.state.phase ~= FG.PHASE.LOBBY then
        FG:PrintError("You can only change the buy-in between rounds or in the Lobby.")
        return false
    end

    newBetCopper = math.floor(tonumber(newBetCopper) or 0)
    if newBetCopper < 100 then
        FG:PrintError("Minimum buy-in is 1s.")
        return false
    end
    if newBetCopper > FG.MAX_COPPER then newBetCopper = FG.MAX_COPPER end

    local oldBet = self.state.betCopper or 0
    if newBetCopper == oldBet then return true end

    local dir = (newBetCopper > oldBet) and "raised" or "lowered"
    self.state.betCopper = newBetCopper
    FG:SaveSetting("defaultBetCopper", newBetCopper)

    -- Reset all Continue votes & cancel pending auto-continue so every player explicitly opts in or cashes out!
    self._autoContinuePending = false
    for i = 1, #(self.state.players or {}) do
        if self.state.players[i].nextVote == "CONT" then
            self.state.players[i].nextVote = ""
        end
    end

    if self.state.game == FG.GAMES.DEATHROLL then
        self.state.deathrollMax = self:GetDeathrollStartMax()
    end

    self._betChangedNotice = {
        from = oldBet,
        to   = newBetCopper,
        dir  = dir,
        sid  = self.state.sessionId or 0,
    }

    self:RefreshPlayerBanks()
    self:BroadcastState()

    local extra = (self.state.game == FG.GAMES.POKER)
        and (" (Ante/Raise: " .. FG:FormatMoneyPlain(self:GetPokerUnitCopper()) .. ")")
        or ""
    FG.Comm:SendGroupChat(string.format(
        "[Gamble Mate] %s %s the buy-in: %s -> %s%s! Click Continue, Deposit, or Cash Out.",
        FG:ShortName(self.state.host), dir, FG:FormatMoneyPlain(oldBet), FG:FormatMoneyPlain(newBetCopper), extra
    ))
    FG:PlaySound("COIN")
    FG:Print(string.format(
        "%sBuy-in %s:|r %s -> %s%s. All players alerted and Continue votes reset.",
        FG.COLORS.GOLD, dir, FG:FormatMoney(oldBet), FG:FormatMoney(newBetCopper), extra
    ))
    FG:FireCallback("STATE_UPDATED")

    if FG.simMode and self.state.phase == FG.PHASE.PAYOUT then
        self:ScheduleSimBotVotes()
    end
    return true
end

function Games:SetLobbyConfig(gameId, betCopper)
    if not self:IsHost() then return end
    if self.state.phase ~= FG.PHASE.LOBBY then
        FG:PrintError("You can only change table settings while in the Lobby.")
        return
    end

    if gameId and gameId ~= self.state.game then
        FG:PrintError("Close the current table before hosting a different game.")
        return
    end

    if betCopper and betCopper >= 100 then
        self.state.betCopper = betCopper
        FG:SaveSetting("defaultBetCopper", betCopper)
    end

    self:RefreshPlayerBanks()
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

-- Return to Lobby WITHOUT ever wiping Table Bank stacks!
-- For Battle Arena, rolls a brand-new champion matchup right as you enter Lobby so everyone sees who's fighting BEFORE betting!
function Games:ReturnToLobby()
    if not self:IsAuthority() then return end
    if self.state.phase == FG.PHASE.PLAYING or self:IsCombatPaused() then return end
    self:StopTugTimers()
    self._autoContinuePending = false
    if self.state and self.state.game == FG.GAMES.BATTLE and #self.BATTLE_MATCHUPS > 1 then
        local prevM = self.state.battleMatchup or 1
        local nextM = prevM
        local tries = 0
        while nextM == prevM and tries < 8 do
            nextM = math.random(1, #self.BATTLE_MATCHUPS)
            tries = tries + 1
        end
        FG:SaveSetting("battleMatchup", nextM)
    end
    if FG.simMode and FG.simAsPlayer then
        self:StartSimAsPlayerTable(self.state.game, self.state.betCopper, true)
        return
    end
    self:ClaimHost(self.state.game, self.state.betCopper)
end

function Games:NewRoundSameHost()
    self:ReturnToLobby()
end

-- Refund any in-flight active round bets back into Table Bank if the Host cancels mid-round!
function Games:RefundActiveRoundBets()
    if not self:IsAuthority() or not self.state or self.state.phase ~= FG.PHASE.PLAYING then return end
    local refundedAny = false
    self:CancelAllPausableTimers()
    self:StopTugTimers()
    self._simPending = false
    self._myPrivatePokerHand = nil
    self.state.poker = nil
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        p.cards, p.revealHand = {}, nil
        p.wagerRev = 0
        local amt = math.max(0, p.collectedCopper or p.bet or 0)
        if p.name ~= self.state.host and amt > 0 then
            p.bankCopper = FG.Ledger:AdjustBank(p.name, amt, "REFUND", self.state.sessionId or 0, "Table closed mid-round (bet refunded)")
            p.collectedCopper = 0
            p.bet = 0
            refundedAny = true
        end
    end
    self.state.phase = FG.PHASE.LOBBY
    self.state.sessionId = self:NextId(self.state.sessionId)
    self.state.playerWagerRev = {}
    self.state.turnIndex = 0
    self.state.potCopper = 0
    self.state.battle = nil
    self.state.race = nil
    self.state.tug = nil
    self.state.deathrollLast = nil
    self:RefreshPlayerBanks()
    self:PersistActiveSession()
    if refundedAny then
        FG:Print(FG.COLORS.BLUE .. "Refunded active round wagers back into players' Table Bank stacks.|r")
    end
end

function Games:CancelClosingMode()
    self.closingCashoutMode = false
    if FG.UI_Main then
        FG.UI_Main.activeMainView = "TABLE"
        FG.UI_Main:Refresh()
    end
    FG:FireCallback("STATE_UPDATED")
end

function Games:CloseTable(forceNow)
    self:CancelAutoStart()
    for _, player in ipairs(self.state.players or {}) do player.cards, player.revealHand = {}, nil end
    self._myPrivatePokerHand = nil
    if not self:IsHost() then
        self.closingCashoutMode = false
        self.cashoutRequests = {}
        self:ResetLocalState()
        FG:FireCallback("STATE_UPDATED")
        return
    end

    -- If closing during an unfinished round, refund active pot wagers back to players' Table Bank first!
    if self.state.phase == FG.PHASE.PLAYING then
        self:RefundActiveRoundBets()
    end

    local nextAcct = self:GetNextBankCashoutAccount()
    if not forceNow and nextAcct and nextAcct.balance > 0 then
        -- Enter closing mode and display ALL player accounts in the Bank view (do NOT silently cash out #1 before showing the list!)
        self.closingCashoutMode = true
        if FG.UI_Main then
            FG.UI_Main.activeMainView = "BANK"
            FG.UI_Main:Refresh()
        end
        local accts = FG.Ledger and FG.Ledger:GetSortedBankAccounts() or {}
        local countPos = 0
        for i = 1, #accts do
            if (accts[i].balance or 0) > 0 then countPos = countPos + 1 end
        end
        FG:Print(string.format(
            "%sClosing Table:|r %d player(s) have gold in Table Bank (%s total). Click Cash out on each player below, or Force close.",
            FG.COLORS.GOLD, countPos, FG:FormatMoney(FG.Ledger:GetTotalBankLiability())
        ))
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
        return
    end

    self.closingCashoutMode = false
    self.cashoutRequests = {}
    local tid = self.state.tableId or 0
    local liab = FG.Ledger and FG.Ledger:GetTotalBankLiability() or 0
    FG.Comm:Send("HOST_END", tostring(tid))
    self:ClearPersistedSession()
    self:ResetLocalState()
    if liab > 0 then
        FG:Print(FG.COLORS.GOLD .. "Table closed.|r Reminder: you still hold " .. FG:FormatMoney(liab) .. " in player Table Bank stacks — open Ledger anytime to Cash Out.")
    else
        FG:Print("Gambling table closed.")
    end
    FG:FireCallback("STATE_UPDATED")
end

function Games:AddPlayerInternal(fullName, preferRail, deferNormalize)
    local norm = FG:NormalizeName(fullName)
    if not norm then return nil end
    local existing = self:GetPlayerEntry(norm)
    if existing then return existing end

    if norm == self.state.host and not self:IsHostSeatedGame(self.state.game) then
        return nil
    end

    local isHostSelf = (norm == self.state.host)
    local bankBal = isHostSelf and self:GetHostBankrollCopper() or (FG.Ledger and FG.Ledger:GetBankBalance(norm) or 0)
    local entry = self:GetRoundEntryCopper()
    local paid = isHostSelf or (bankBal >= entry)

    local c1, c2 = 0, 0
    for i = 1, #self.state.players do
        if self.state.players[i].side == 2 then c2 = c2 + 1 else c1 = c1 + 1 end
    end
    local defaultSide = (c1 <= c2) and 1 or 2

    -- Default mount & hilarious name (uses saved player preference for local user; distinct mounts for bots/others!)
    local defMountId = ((#self.state.players) % #self.RACE_MOUNTS) + 1
    local defMountName
    if FG:IsMe(norm) then
        local savedM = tonumber(FG:GetSetting("raceMountId", 0)) or 0
        if savedM >= 1 and savedM <= #self.RACE_MOUNTS then defMountId = savedM end
        local savedN = FG:GetSetting("raceMountName", "")
        defMountName = (savedN and savedN ~= "") and self:SanitizeMountName(savedN, defMountId) or self:PickRandomFunnyMountName()
    elseif FG:IsSimBot(norm) then
        local botNames = { Jaina = "Frosty Biscuits", Uther = "Holy Honse", Sylvanas = "Banshee Zoomer" }
        defMountName = botNames[FG:FirstName(norm)] or self:PickRandomFunnyMountName()
    else
        defMountName = self:GetRaceMount(defMountId).name
    end

    -- Auto-assign SEAT up to game cap; in Sim Mode let the human player claim a bot's seat on Join!
    local maxS = self:GetMaxActiveSeats(self.state.game)
    local curSeats = self:GetSeatPlayers(false)
    if not deferNormalize and not preferRail and FG.simMode and FG:IsMe(norm) and maxS > 0 and #curSeats >= maxS then
        if self:FreeSimBotSeatForHuman() then
            curSeats = self:GetSeatPlayers(false)
        end
    end
    local curRails = self:GetRailPlayers(false)
    local role = (preferRail or (maxS > 0 and #curSeats >= maxS)) and "RAIL" or "SEAT"
    local targetSeat = (role == "RAIL" and #curSeats > 0) and curSeats[(#curRails % #curSeats) + 1] or nil
    local backTarget = targetSeat and targetSeat.name or ""

    local entryRow = {
        name = norm,
        bet = entry,
        bankCopper = bankBal,
        collectedCopper = 0,
        paidBet = paid,
        payout = 0,
        owesHost = 0,
        net = 0,
        payoutPaid = false,
        status = "WAITING",
        resultText = "",
        cards = {},
        roll = nil,
        reels = {},
        mult = 0,
        side = defaultSide,
        mountId = defMountId,
        mountName = defMountName,
        role = role,
        backTarget = backTarget,
        nextBackTarget = "",
        wagerRev = (self.state.playerWagerRev and self.state.playerWagerRev[norm]) or 0,
        eliminated = false,
        doubled = false,
        nextVote = "", -- "" | "CONT" | "CASH"
        streetBet = 0,
        acted = false,
        _legacyNoTurnSeq = self._turnSeqPeers[norm] == false or nil,
    }
    table.insert(self.state.players, entryRow)
    if not deferNormalize then
        self:NormalizeSeatAndRailRoles(false)
        self:RecalcPot()
    end
    return entryRow
end

function Games:RecalcPot()
    local pot = 0
    local separateRail = (self.state.game == FG.GAMES.POKER) -- Poker seats raise independently; Derby & Deathroll share unified Tote Pool!
    local lobby = self.state.phase == FG.PHASE.LOBBY
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        local active = p.status ~= "NEXT" and (not lobby or (p.nextVote ~= "SKIP" and p.nextVote ~= "CASH"))
        if active and p.paidBet and (not separateRail or p.role ~= "RAIL") then
            pot = pot + (p.bet or 0)
        end
    end
    self.state.potCopper = pot
end

function Games:CancelAutoStart()
    self:CancelPausableTimer("auto_start")
    self:CancelPausableTimer("auto_lobby")
    self._autoContinuePending = false
end

-- Consent is tied to the lobby terms, independently of ordinary STATE revisions.
function Games:SyncLobbyTerms()
    local s = self.state
    if s.phase ~= FG.PHASE.LOBBY and s.phase ~= FG.PHASE.PAYOUT then return end
    local terms = table.concat({ s.sessionId, s.phase, s.game, s.betCopper, s.pvpRakePct,
        s.pokerStakePct, tostring(s.pokerHostPlays), s.pokerMaxDiscard, s.battleMatchup,
        s.deathrollStartCfg, s.deathrollMode, s.bjRules }, "|")
    local changed = s._terms and terms ~= s._terms
    if changed then
        s.termsRev = (s.termsRev or 0) + 1
        if FG.simMode then self:ScheduleSimBotLobbyVotes() end
    end
    s._terms = terms
    local participation = {}
    for i, p in ipairs(s.players) do
        if changed and p.nextVote == "CONT" then p.nextVote = "" end
        participation[i] = table.concat({ p.name, p.nextVote or "", p.role or "", p.side or 0,
            p.backTarget or "", p.mountId or 0, p.bankCopper or 0 }, "|")
    end
    local roster = table.concat(participation, ";")
    if changed or roster ~= s._roster then self:CancelAutoStart() end
    s._roster = roster
end

function Games:IsConfirmed(p)
    return p.nextVote == "CONT" and p.voteRev == (self.state.termsRev or 0)
end

local function IsCurrentGroupPlayer(name)
    return name ~= nil and (FG.simMode or FG:IsMe(name) or FG:IsPlayerInGroup(name))
end

local function CanTakeBetFrom(name)
    return name ~= nil and (FG.simMode or FG:IsMe(name) or FG:IsPlayerVerifiedInGroup(name))
end

local function LacksHoldemTurnSeq(st, p)
    return not FG.simMode and st.game == FG.GAMES.POKER and not FG:SamePlayer(p.name, st.host) and p._legacyNoTurnSeq
end

function Games:GetReadyPlayers(includeUndecided)
    local ready = {}
    local entry = self:GetRoundEntryCopper()
    local isAuthority = self:IsAuthority()
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        -- Anyone who voted Cash Out or Sit Out steps out of this round cleanly!
        if (self:IsConfirmed(p) or (includeUndecided and p.nextVote == "")) and CanTakeBetFrom(p.name)
            and not LacksHoldemTurnSeq(self.state, p) then
            local available = isAuthority and self:GetAvailablePlayerBankCopper(p.name) or (p.bankCopper or 0)
            local hasStack = p.name == self.state.host or available >= entry
            if hasStack then
                table.insert(ready, p)
            end
        end
    end
    return ready
end

function Games:GetBettingCheckInCounts()
    local st = self.state
    local entry = self:GetRoundEntryCopper()
    local locked, deciding, sittingOut, unfunded, total = 0, 0, 0, 0, 0
    for i = 1, #(st and st.players or {}) do
        local p = st.players[i]
        total = total + 1
        local funded = (p.name == st.host) or ((p.bankCopper or 0) >= entry)
        if p.nextVote == "SKIP" or p.nextVote == "CASH" then
            sittingOut = sittingOut + 1
        elseif not funded then
            unfunded = unfunded + 1
        elseif p.nextVote == "CONT" then
            locked = locked + 1
        else
            deciding = deciding + 1
        end
    end
    return { locked = locked, deciding = deciding, sittingOut = sittingOut, unfunded = unfunded, total = total }
end

---------------------------------------------------------------------
-- Player Voting:
--   In LOBBY: "CONT" (Lock Bet) | "SKIP" (Sit Out) | "CASH" (Cash Out) | ""
--             Auto-starts the round once ALL players lock in / sit out!
--   In PAYOUT: "LOBBY" (Ready for Next Lobby) | "CASH" (Cash Out)
--             Always returns cleanly to LOBBY between rounds!
---------------------------------------------------------------------
function Games:SendNextRoundVote(vote)
    if not self:HasActiveSession() or (self.state.phase ~= FG.PHASE.PAYOUT and self.state.phase ~= FG.PHASE.LOBBY) then return end
    if vote ~= "CONT" and vote ~= "SKIP" and vote ~= "CASH" and vote ~= "LOBBY" and vote ~= "" then return end
    self._betChangedNotice = nil
    if self.state.phase == FG.PHASE.PAYOUT and vote == "LOBBY" and self:IsAuthority() then
        self:ReturnToLobby()
        return
    end
    if self:IsAuthority() then
        self:HandleNextRoundVote(FG:GetMyFullName(), vote)
    else
        local st = self.state
        local fields = { st.sessionId, st.termsRev or 0, vote }
        if vote == "CONT" and (st.protoVer or 1) >= 2 then
            local me = self:GetMyPlayerEntry()
            if me then
                fields[4] = me.role == "RAIL" and "RAIL" or "SEAT"
                fields[5] = me.role == "RAIL" and FG:EscapeField(me.backTarget or "") or ""
                fields[6] = "T2"
                fields[7] = tostring(me.wagerRev or 0)
            elseif st.game == FG.GAMES.POKER then
                fields[4] = "T2"
            end
        end
        FG.Comm:Send("VOTE", table.concat(fields, "|"))
    end
end

function Games:HandleNextRoundVote(sender, vote, expectedRole, expectedTarget, fromWire, capTag, expectedWagerRev)
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or (self.state.phase ~= FG.PHASE.PAYOUT and self.state.phase ~= FG.PHASE.LOBBY) then return end
    if self.state.phase == FG.PHASE.PAYOUT and vote ~= "LOBBY" and vote ~= "CASH" then return end
    if vote ~= "CONT" and vote ~= "SKIP" and vote ~= "CASH" and vote ~= "LOBBY" and vote ~= "" then return end
    local norm = FG:NormalizeName(sender)
    if not IsCurrentGroupPlayer(norm) then return end
    local p = self:GetPlayerEntry(norm)
    if not p then return end

    -- Every protocol-2 Continue is bound to the player's current role, rail target and wager revision,
    -- so a delayed or replayed lock cannot survive a withdrawal, side change or capability downgrade.
    if vote == "CONT" and fromWire then
        local curRole = p.role == "RAIL" and "RAIL" or "SEAT"
        local curRev = (self.state.playerWagerRev and self.state.playerWagerRev[norm]) or p.wagerRev or 0
        if expectedRole then
            if expectedRole ~= curRole or expectedWagerRev ~= curRev
                or (curRole == "RAIL" and (not expectedTarget or not FG:SamePlayer(expectedTarget, p.backTarget))) then return end
        elseif curRev > 0 then
            return
        end
    end
    if fromWire and not FG.simMode and not FG:IsMe(norm) then
        if self.state.game == FG.GAMES.POKER and vote == "CONT" and capTag ~= "T2" then
            self._turnSeqPeers[norm], p._legacyNoTurnSeq = false, true
            if not self._turnSeqWarned[norm] then
                self._turnSeqWarned[norm] = true
                FG:PrintError(FG:ShortName(norm) .. " needs to update Gamble Mate to play Texas Hold'em on this table.")
            end
            return
        end
        if capTag == "T2" then
            self._turnSeqPeers[norm], p._legacyNoTurnSeq = true, nil
        elseif vote == "CONT" and self:SupportsRailBetting(self.state.game) and not self._turnSeqPeers[norm] then
            self._turnSeqPeers[norm], p._legacyNoTurnSeq = false, true
        end
    elseif not fromWire then
        self._turnSeqPeers[norm], p._legacyNoTurnSeq = true, nil
    end
    if self.state.phase == FG.PHASE.LOBBY and vote ~= "CONT" and p.nextVote ~= vote then
        self:BumpPlayerWagerRev(norm)
    end
    p.nextVote = vote
    p.voteRev = self.state.termsRev or 0
    if vote == "CASH" and norm ~= self.state.host then
        local bal = FG.Ledger and FG.Ledger:GetBankBalance(norm) or 0
        if bal > 0 then
            self.cashoutRequests[norm] = (GetTime and GetTime()) or 1
            FG:PlaySound("COIN")
            if self:IsHost() then
                FG:Print(FG.COLORS.GOLD .. FG:ShortName(norm) .. " voted CASH OUT (" .. FG:FormatMoney(bal) .. ")!|r Added to Cash-Out queue.")
            end
        end
    else
        if self.cashoutRequests and self.cashoutRequests[norm] then
            self.cashoutRequests[norm] = nil
        end
        FG:PlaySound("CLICK")
    end

    self:BalanceSimTugBots()
    self:RecalcPot()
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
    if self.state.phase == FG.PHASE.LOBBY then
        self:CheckAutoStartFromLobbyVotes()
    elseif self.state.phase == FG.PHASE.PAYOUT then
        self:CheckAutoReturnToLobby()
    end
end

-- Auto-start from LOBBY once every player at the table has locked their bet or chosen Sit Out / Cash Out!
-- NEVER auto-starts while ANY human player is still undecided (or while a non-seated Dealer Host hasn't clicked Start)!
function Games:CheckAutoStartFromLobbyVotes()
    if self:IsAuthority() then self:SyncLobbyTerms() end
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.LOBBY then return end
    if self.closingCashoutMode then return end
    if self._autoContinuePending then return end

    -- In Host mode (non-SimPlayer), if the human Host is Dealer (not seated in players, e.g. Blackjack), let the Host click Start!
    if self:IsHost() and not self:GetPlayerEntry(self.state.host) then
        return
    end

    local entry = self:GetRoundEntryCopper()
    local contCount = 0
    local eligibleCount = 0
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        local isBot = FG:IsSimBot(p.name)
        local isFunded = (p.name == self.state.host) or ((p.bankCopper or 0) >= entry)

        -- NEVER auto-start while ANY human player at the table hasn't clicked Lock Bet / Sit Out / Cash Out!
        if not isBot and p.nextVote == "" then
            return
        end

        if isFunded then
            eligibleCount = eligibleCount + 1
            if p.nextVote == "" then
                return
            elseif p.nextVote == "CONT" then
                contCount = contCount + 1
            end
        end
    end

    if eligibleCount == 0 or contCount == 0 then return end
    if not self:CanStartRound() then return end

    local sid = self.state.sessionId
    self._autoContinuePending = true
    self:SchedulePausableAfter("auto_start", 1.1, function()
        self._autoContinuePending = false
        if self:IsAuthority() and self.state and self.state.phase == FG.PHASE.LOBBY and self.state.sessionId == sid and not self.closingCashoutMode then
            if self:CanStartRound() then
                self:StartGame()
            end
        end
    end)
end

-- In real multiplayer PAYOUT, if every player clicks Next Lobby (or Cash Out), automatically return everyone to LOBBY!
function Games:CheckAutoReturnToLobby()
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.PAYOUT then return end
    if self.closingCashoutMode or self._autoContinuePending then return end
    local total = 0
    local lobbyVotes = 0
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        if not FG:IsSimBot(p.name) then
            total = total + 1
            if p.nextVote == "LOBBY" then
                lobbyVotes = lobbyVotes + 1
            elseif p.nextVote ~= "CASH" then
                return
            end
        end
    end
    if total == 0 or lobbyVotes == 0 then return end
    local sid = self.state.sessionId
    self._autoContinuePending = true
    self:SchedulePausableAfter("auto_lobby", 0.7, function()
        self._autoContinuePending = false
        if self:IsAuthority() and self.state and self.state.phase == FG.PHASE.PAYOUT and self.state.sessionId == sid and not self.closingCashoutMode then
            self:ReturnToLobby()
        end
    end)
end

-- Staggered Sim Bot betting in LOBBY: bots pick realistic horses / Battle Arena sides / balanced Tug teams and lock in, then PAUSE for YOU!
function Games:ScheduleSimBotLobbyVotes()
    if not FG.simMode or not self:IsAuthority() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local sid = self.state.sessionId
    local hasRail = self:SupportsRailBetting(self.state.game)
    local isBattle = (self.state.game == FG.GAMES.BATTLE)
    local isTug = (self.state.game == FG.GAMES.TUG)

    -- Wave 1 (0.65s): Half the bots pick horses / Battle Arena sides and lock in so live odds visibly shift!
    self:SchedulePausableAfter("sim_vote_1", 0.65, function()
        if not FG.simMode or not self:IsAuthority() or not self.state or self.state.phase ~= FG.PHASE.LOBBY or self.state.sessionId ~= sid then return end
        local entry = self:GetRoundEntryCopper()
        local curSeats = self:GetSeatPlayers(false)
        for i = 1, #self.state.players do
            if i % 2 == 1 then
                local p = self.state.players[i]
                local fundedBot = (p.name == self.state.host) or ((p.bankCopper or 0) >= entry)
                if FG:IsSimBot(p.name) and p.nextVote == "" and fundedBot then
                    if hasRail and p.role == "RAIL" and #curSeats > 1 then
                        p.backTarget = self:PickWeightedSimRailTarget(curSeats)
                    elseif isBattle then
                        p.side = (math.random(1, 100) <= 55) and 1 or 2
                    end
                    if not isTug then
                        p.nextVote = "CONT"
                        p.voteRev = self.state.termsRev or 0
                    end
                end
            end
        end
        self:RecalcPot()
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
    end)

    -- Wave 2 (1.35s): Remaining bots place bets (with balanced Tug teams, balanced Battle sides & varied Derby horses), then PAUSE for YOU!
    self:SchedulePausableAfter("sim_vote_2", 1.35, function()
        if not FG.simMode or not self:IsAuthority() or not self.state or self.state.phase ~= FG.PHASE.LOBBY or self.state.sessionId ~= sid then return end
        local entry = self:GetRoundEntryCopper()
        local curSeats = self:GetSeatPlayers(false)
        local railCnt = #self:GetRailPlayers(false)

        if isTug then
            self:BalanceSimTugBots()
        else
            local b1, b2 = 0, 0
            for i = 1, #self.state.players do
                local p = self.state.players[i]
                local fundedBot = (p.name == self.state.host) or ((p.bankCopper or 0) >= entry)
                if FG:IsSimBot(p.name) and fundedBot then
                    if isBattle and p.nextVote == "CONT" then
                        if p.side == 2 then b2 = b2 + 1 else b1 = b1 + 1 end
                    elseif p.nextVote == "" then
                        if hasRail and p.role == "RAIL" and #curSeats > 1 then
                            p.backTarget = self:PickWeightedSimRailTarget(curSeats)
                            if railCnt >= 4 and math.random(1, 100) <= 18 then
                                p.nextVote = "SKIP"
                            else
                                p.nextVote = "CONT"
                                p.voteRev = self.state.termsRev or 0
                            end
                        elseif isBattle then
                            if b1 == 0 then p.side = 1
                            elseif b2 == 0 then p.side = 2
                            else p.side = (math.random(1, 100) <= 52) and 1 or 2 end
                            if p.side == 2 then b2 = b2 + 1 else b1 = b1 + 1 end
                            p.nextVote = "CONT"
                            p.voteRev = self.state.termsRev or 0
                        else
                            p.nextVote = "CONT"
                            p.voteRev = self.state.termsRev or 0
                        end
                    end
                end
            end
        end
        self:RecalcPot()
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
        -- Only auto-start if YOU already locked in / sat out (never rushes while YOU decide!)
        if self:GetMyPlayerEntry() then
            self:CheckAutoStartFromLobbyVotes()
        end
    end)
end

-- Backwards-compatible aliases
function Games:CheckAutoContinueFromVotes()
    if self.state and self.state.phase == FG.PHASE.LOBBY then
        self:CheckAutoStartFromLobbyVotes()
    end
end

function Games:ScheduleSimBotVotes()
    if self.state and self.state.phase == FG.PHASE.LOBBY then
        self:ScheduleSimBotLobbyVotes()
    end
end

function Games:GetPaidPlayers()
    return self:GetReadyPlayers()
end

function Games:IsSpectator(fullName)
    local norm = FG:NormalizeName(fullName or FG:GetMyFullName())
    if not norm then return false end
    local p = self:GetPlayerEntry(norm)
    if p then
        if self.state.phase == FG.PHASE.LOBBY then
            return not p.paidBet
        end
        return false
    end
    for i = 1, #(self.state.spectators or {}) do
        if self.state.spectators[i] == norm then return true end
    end
    return self:HasActiveSession() and not (self.state.host == norm)
end

function Games:CanStartOrContinue(isContinue)
    if self:IsAuthority() then self:SyncLobbyTerms() end
    if self:IsCombatPaused() or self.closingCashoutMode then return false, "Table paused or closing.", 0, 1 end
    local targetPhase = isContinue and FG.PHASE.PAYOUT or FG.PHASE.LOBBY
    if not self:HasActiveSession() or self.state.phase ~= targetPhase then
        return false, "Wrong phase.", 0, 1
    end
    local info = FG.GAME_INFO[self.state.game]
    local minP = (info and info.minPlayers) or 1
    local ready = self:GetReadyPlayers()
    local readySeats = {}
    for _, p in ipairs(ready) do
        if p.role ~= "RAIL" then table.insert(readySeats, p) end
    end
    local entry = self:GetRoundEntryCopper()
    if #ready < minP then
        return false, string.format("Need %d locked bets with %s+ in Table Bank (%d/%d ready).", minP, FG:FormatMoneyPlain(entry), #ready, minP), #ready, minP
    end
    if self:SupportsRailBetting(self.state.game) and #readySeats < minP then
        return false, string.format("Need %d funded seated player(s) (%d/%d seated).", minP, #readySeats, minP), #readySeats, minP
    end
    if self.state.game == FG.GAMES.BATTLE then
        local c1, c2 = 0, 0
        for i = 1, #ready do
            if ready[i].side == 2 then c2 = c2 + 1 else c1 = c1 + 1 end
        end
        if c1 == 0 or c2 == 0 then
            return false, "Battle Arena needs at least 1 funded player on each champion's side!", #ready, minP
        end
    elseif self.state.game == FG.GAMES.TUG then
        local c1, c2 = 0, 0
        for i = 1, #ready do
            if ready[i].side == 2 then c2 = c2 + 1 else c1 = c1 + 1 end
        end
        if c1 == 0 or c2 == 0 or c1 ~= c2 then
            return false, string.format("Teams must be even (%d vs %d) — switch sides, join, or sit out!", c1, c2), #ready, minP
        end
    end
    local liq = self:GetHostLiquidityStatus()
    for _, p in ipairs(ready) do
        if p.name == self.state.host and liq.freeGold < entry then
            return false, "Insufficient free gold for your stake.", #ready, minP
        end
    end
    if not liq.canCover then
        return false, "Insufficient free gold to cover worst-case house payout (" .. FG:FormatMoneyPlain(liq.maxExposure) .. ").", #ready, minP
    end
    return true, nil, #ready, minP
end

function Games:CanStartRound()
    return self:CanStartOrContinue(false)
end

function Games:CanContinueNextRound()
    return self:CanStartOrContinue(true)
end

function Games:RequestJoin()
    if not FG:IsInActiveGroup() then
        FG:PrintError("You must be in a Party or Raid to join.")
        return
    end
    if not self:HasActiveSession() or (self.state.phase ~= FG.PHASE.LOBBY and self.state.phase ~= FG.PHASE.PAYOUT) then
        FG:PrintError("Wait for the current round to finish before joining.")
        return
    end
    local joinPayload = ""
    if self.state.game == FG.GAMES.RACE then
        local mid = math.max(1, math.min(#self.RACE_MOUNTS, tonumber(FG:GetSetting("raceMountId", 1)) or 1))
        local savedName = FG:GetSetting("raceMountName", "")
        if savedName and savedName ~= "" then
            joinPayload = tostring(mid) .. "|" .. FG:EscapeField(self:SanitizeMountName(savedName, mid))
        else
            joinPayload = tostring(mid) .. "|"
        end
    end
    if (self.state.protoVer or 1) >= 2 then
        joinPayload = self.state.game == FG.GAMES.RACE and (joinPayload .. "|T2") or "T2"
    end
    if self:IsAuthority() then
        self:HandlePlayerJoin(FG:GetMyFullName(), joinPayload)
    else
        FG.Comm:Send("JOIN", joinPayload)
    end
end

function Games:RequestLeave()
    if not self:HasActiveSession() or self.state.phase ~= FG.PHASE.LOBBY then return end
    if self:IsAuthority() then
        self:HandlePlayerLeave(FG:GetMyFullName())
    else
        FG.Comm:Send("COMBAT", "0")
        FG.Comm:Send("LEAVE", "")
    end
end

function Games:RequestPickSide(side)
    if side ~= 1 and side ~= 2 then return end
    if not self:HasActiveSession() or self.state.phase ~= FG.PHASE.LOBBY then return end
    if self:IsAuthority() then
        self:HandlePickSide(FG:GetMyFullName(), side)
    else
        FG.Comm:Send("SIDE", tostring(side))
    end
end

function Games:HandlePickSide(sender, side)
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.LOBBY then return end
    if side ~= 1 and side ~= 2 then return end
    local norm = FG:NormalizeName(sender)
    if not IsCurrentGroupPlayer(norm) then return end
    local p = self:GetPlayerEntry(norm)
    if not p then
        p = self:AddPlayerInternal(norm)
        if p then p.nextVote = "" end
    end
    if not p then return end
    -- A side change (or releasing a lock) invalidates any Continue issued for the previous side.
    if p.side ~= side or p.nextVote == "CONT" then self:BumpPlayerWagerRev(norm) end
    p.side = side
    if p.nextVote == "SKIP" or p.nextVote == "CONT" then p.nextVote, p.voteRev = "", nil end
    self:RefreshPlayerBanks()
    self:BalanceSimTugBots()
    self:RecalcPot()
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:RerollBattleMatchup()
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local cur = self.state.battleMatchup or 1
    self.state.battleMatchup = (cur % #self.BATTLE_MATCHUPS) + 1
    FG:SaveSetting("battleMatchup", self.state.battleMatchup)
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:RequestSetMount(mountId, mountName)
    if not self:HasActiveSession() or (self.state.phase ~= FG.PHASE.LOBBY and self.state.phase ~= FG.PHASE.PAYOUT) then return end
    local mid = math.max(1, math.min(#self.RACE_MOUNTS, tonumber(mountId) or 1))
    local mname = self:SanitizeMountName(mountName, mid)
    FG:SaveSetting("raceMountId", mid)
    FG:SaveSetting("raceMountName", mname)
    local payload = tostring(mid) .. "|" .. FG:EscapeField(mname)
    local me = self:GetMyPlayerEntry()
    if self:IsAuthority() then
        if me then
            self:HandleSetMount(FG:GetMyFullName(), payload)
        else
            -- Refresh local lobby preview immediately even before clicking Join Table!
            FG:FireCallback("STATE_UPDATED")
        end
    else
        if me then
            FG.Comm:Send("RACE_CFG", payload)
        end
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:HandleSetMount(sender, payload)
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or (self.state.phase ~= FG.PHASE.LOBBY and self.state.phase ~= FG.PHASE.PAYOUT) then return end
    local norm = FG:NormalizeName(sender)
    if not IsCurrentGroupPlayer(norm) then return end
    local p = self:GetPlayerEntry(norm)
    if not p then return end
    local parts = FG:Split(tostring(payload or ""), "|")
    local mid = math.max(1, math.min(#self.RACE_MOUNTS, tonumber(parts[1]) or p.mountId or 1))
    local mname = self:SanitizeMountName(FG:UnescapeField(parts[2] or ""), mid)
    p.mountId = mid
    p.mountName = mname
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
    if self.state.phase == FG.PHASE.LOBBY then
        self:CheckAutoStartFromLobbyVotes()
    end
end

-- True when a Rail Bettor can switch their LIVE bet immediately (Lobby, or Hold'em Pre-Flop before the Flop is dealt!)
-- PAYOUT is a pure read-only results screen — switching bets always happens cleanly back in LOBBY!
function Games:CanLiveSwitchRailPick()
    if not self.state or not self:SupportsRailBetting(self.state.game) then return false end
    if self.state.phase == FG.PHASE.LOBBY then
        return true
    end
    if self.state.phase == FG.PHASE.PLAYING and self.state.game == FG.GAMES.POKER then
        return (self.state.poker and self.state.poker.street == "PREFLOP") and true or false
    end
    return false
end

function Games:RequestSetRailTarget(targetName)
    if not self:HasActiveSession() or self.state.phase == FG.PHASE.IDLE or self.state.phase == FG.PHASE.PAYOUT then return end
    if not self:SupportsRailBetting(self.state.game) then return end
    local payload = "TARGET|" .. FG:EscapeField(FG:NormalizeName(targetName) or "")
    if self:IsAuthority() then
        self:HandleRailMessage(FG:GetMyFullName(), payload)
    else
        FG.Comm:Send("RAIL", payload)
    end
end

function Games:RequestToggleRole(wantRail)
    if not self:HasActiveSession() or self.state.phase ~= FG.PHASE.LOBBY then return end
    if not self:SupportsRailBetting(self.state.game) then return end
    local payload = wantRail and "TO_RAIL" or "TO_SEAT"
    if self:IsAuthority() then
        self:HandleRailMessage(FG:GetMyFullName(), payload)
    else
        FG.Comm:Send("RAIL", payload)
    end
end

function Games:HandleRailMessage(sender, payload)
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or self.state.phase == FG.PHASE.IDLE or self.state.phase == FG.PHASE.PAYOUT then return end
    if not self:SupportsRailBetting(self.state.game) then return end
    local norm = FG:NormalizeName(sender)
    if not IsCurrentGroupPlayer(norm) then return end
    local p = self:GetPlayerEntry(norm)
    local parts = FG:Split(tostring(payload or ""), "|")
    local cmd = parts[1]
    local tgt
    if cmd == "TARGET" then
        tgt = self:GetPlayerEntry(FG:UnescapeField(parts[2] or ""))
        if not tgt or FG:SamePlayer(tgt.name, norm) or tgt.role == "RAIL" then return end
    end

    -- Allow a spectator clicking a horse/seat card in LOBBY or PAYOUT to auto-join directly as a Side Bettor!
    if not p then
        if cmd == "TARGET" and (self.state.phase == FG.PHASE.LOBBY or self.state.phase == FG.PHASE.PAYOUT) then
            if norm == self.state.host and not self:IsHostSeatedGame(self.state.game) then return end
            p = self:AddPlayerInternal(norm, true)
            if p then
                p.role = "RAIL"
                p.nextVote = ""
                for i = #(self.state.spectators or {}), 1, -1 do
                    if self.state.spectators[i] == norm then table.remove(self.state.spectators, i) end
                end
            end
        elseif cmd == "TARGET" and self.state.phase == FG.PHASE.PLAYING then
            self._pendingRailTarget = self._pendingRailTarget or {}
            self._pendingRailTarget[norm] = tgt.name
            FG:Print(FG.COLORS.BLUE .. "Queued side bet on " .. FG:ShortName(tgt.name) .. " for the next round!|r")
            return
        else
            return
        end
    end
    if not p then return end
    local previous
    if self.state.phase == FG.PHASE.LOBBY then
        previous = { [p] = { role = p.role, backTarget = p.backTarget } }
    end

    if cmd == "TO_RAIL" then
        if self.state.phase ~= FG.PHASE.LOBBY and self.state.phase ~= FG.PHASE.PAYOUT then return end
        if p.role == "RAIL" then return end
        local seats = self:GetSeatPlayers(false)
        if #seats <= 1 then return end -- Keep at least 1 active seat!
        p.role = "RAIL"
        p.nextBackTarget = ""
        self:NormalizeSeatAndRailRoles(false, previous)
    elseif cmd == "TO_SEAT" then
        if self.state.phase ~= FG.PHASE.LOBBY and self.state.phase ~= FG.PHASE.PAYOUT then return end
        if p.role ~= "RAIL" then return end
        local maxS = self:GetMaxActiveSeats(self.state.game)
        local seats = self:GetSeatPlayers(false)
        if #seats >= maxS and FG.simMode and FG:IsMe(p.name) and self:FreeSimBotSeatForHuman() then
            seats = self:GetSeatPlayers(false)
        end
        if #seats < maxS then
            p.role = "SEAT"
            p.backTarget = ""
            p.nextBackTarget = ""
            if p.nextVote == "SKIP" then
                p.nextVote, p.voteRev = "", nil
                self:CancelAutoStart()
            end
            self:NormalizeSeatAndRailRoles(false, previous)
        else
            FG:Print(FG.COLORS.ORANGE .. "All " .. maxS .. " active seats are full — " .. FG:ShortName(p.name) .. " stays on Rail Betting.|r")
        end
    elseif cmd == "TARGET" then
        if p.role ~= "RAIL" and #self:GetSeatPlayers(false) <= 1 then return end

        if self:CanLiveSwitchRailPick() then
            -- In Hold'em Pre-Flop, only allow live switch onto an active (non-folded) player while on the Rail
            if self.state.phase == FG.PHASE.PLAYING then
                if p.role ~= "RAIL" or tgt.status == "FOLD" then return end
                p.backTarget = tgt.name
                p.nextBackTarget = ""
                p.resultText = "Rail: " .. FG:ShortName(tgt.name)
            else
                local changed = (p.role ~= "RAIL" or p.backTarget ~= tgt.name)
                p.role = "RAIL"
                p.backTarget = tgt.name
                p.nextBackTarget = ""
                -- Clicking a horse/seat while sitting out brings you right back into betting; switching while locked unlocks for confirmation!
                if p.nextVote == "SKIP" or (changed and p.nextVote == "CONT") then
                    p.nextVote, p.voteRev = "", nil
                    self:CancelAutoStart()
                end
                if changed then self:NormalizeSeatAndRailRoles(false, previous) end
            end
        elseif self.state.phase == FG.PHASE.PLAYING and p.role == "RAIL" then
            -- Mid-round after lock-in: queue the pick cleanly for the next round!
            p.nextBackTarget = (tgt.name == p.backTarget) and "" or tgt.name
        else
            return
        end
    else
        return
    end
    self:RefreshPlayerBanks()
    self:RecalcPot()
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

-- Settles Texas Hold'em Main Pot + Side Bettors with exact copper conservation:
-- When Side Bettors pick a winner, 20% of the Main Pot flows into the Side-Bet Pool (so even 1 lone side bettor wins big!).
-- When NO Side Bettor picks a winner, the Hold'em winner(s) sweep the losing side bets as a bonus!
function Games:SettleHoldemPools(mainWinners, winSet, mainPot, wonByFold, evals)
    local railBettors = {}
    local railWinners = {}
    local railPot = 0
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            table.insert(railBettors, p)
            railPot = railPot + (p.bet or 0)
            if p.backTarget and winSet[p.backTarget] then
                table.insert(railWinners, p)
            end
        end
    end

    -- Slice seat contributions into tiers. Folded chips fund every tier
    -- they reached, but only live hands at that level can win it.
    local levels, seen, awards, won = {}, {}, {}, {}
    for _, p in ipairs(self.state.players) do
        if p.role ~= "RAIL" and not seen[p.bet] then
            seen[p.bet] = true
            table.insert(levels, p.bet)
        end
    end
    table.sort(levels)
    local seatPool, seatRake, sideBonus, previous = 0, 0, 0, 0
    local pending, main = 0, true
    for _, level in ipairs(levels) do
        local continuing, liveCap = 0, false
        local contributors, winners, best = {}, {}, -1
        for i, p in ipairs(self.state.players) do
            if p.role ~= "RAIL" and p.bet >= level then
                table.insert(contributors, p)
                if p.bet > level then continuing = continuing + 1 end
                if p.bet == level and p.status ~= "FOLD" then liveCap = true end
                if p.status ~= "FOLD" then
                    local score = wonByFold and 0 or evals[i].score
                    if score > best then winners, best = {}, score end
                    if score == best then table.insert(winners, p) end
                end
            end
        end
        local increment = level - previous
        previous = level
        if #contributors == 1 or #winners == 0 then
            -- No rake or rail bonus on uncalled chips.
            for _, p in ipairs(contributors) do awards[p] = (awards[p] or 0) + increment end
        else
            -- A folded player's smaller contribution alone does not
            -- split the main pot or reduce the rail bonus.
            pending = pending + increment * #contributors
        end
        if pending > 0 and (liveCap or continuing < 2) then
            local pool = pending
            pending = 0
            if main then
                main = false
                -- Rail bets follow the main-pot result only.
                sideBonus = #railWinners > 0 and math.floor(pool / 5) or 0
                pool = pool - sideBonus + (#railWinners == 0 and railPot or 0)
            end
            local _, share, remainder, rake = self:ComputePvpDistribution(pool, #winners)
            seatPool, seatRake = seatPool + pool, seatRake + rake
            for i, p in ipairs(winners) do
                awards[p] = (awards[p] or 0) + share + (i == 1 and remainder or 0)
                won[p] = true
            end
        end
    end
    local sidePool = #railWinners > 0 and (railPot + sideBonus) or 0
    local _, sideShare, sideRem, sideRake = self:ComputePvpDistribution(sidePool, #railWinners)
    self.state.rakeCopper = seatRake + sideRake

    local winNames, winLabel = {}, ""
    for i, p in ipairs(self.state.players) do
        if p.role ~= "RAIL" then
            p.net = (awards[p] or 0) - p.bet
            local label = evals and evals[i] and evals[i].label or "Best Hand"
            if won[p] then
                p.status = "DONE"
                table.insert(winNames, FG:ShortName(p.name))
                if winSet[p.name] then winLabel = label end
                p.resultText = wonByFold and "WIN (Opponents Folded)" or
                    ((winSet[p.name] and (#mainWinners > 1 and "TIE: " or "WIN: ") or "SIDE POT: ") .. label)
            elseif p.status == "FOLD" then
                p.resultText = "Folded"
            else
                p.status, p.resultText = "OUT", label
            end
        end
    end

    local railNote = ""
    if #railBettors > 0 then
        if #railWinners > 0 then
            local firstRail = false
            for i = 1, #railBettors do
                local rp = railBettors[i]
                local tgtShort = FG:ShortName(rp.backTarget or "?")
                if rp.backTarget and winSet[rp.backTarget] then
                    local extra = (not firstRail) and sideRem or 0
                    firstRail = true
                    rp.net = (sideShare + extra) - rp.bet
                    rp.status = "DONE"
                    rp.resultText = "SIDE BET WIN! (" .. tgtShort .. ")"
                else
                    rp.net = -rp.bet
                    rp.status = "OUT"
                    rp.resultText = "Side bet lost (" .. tgtShort .. ")"
                end
            end
            railNote = string.format(" | Side Bets: %d backer(s) split %s (incl. 20%% pot bonus)", #railWinners, FG:FormatMoneyPlain(sidePool - sideRake))
        else
            for i = 1, #railBettors do
                local rp = railBettors[i]
                rp.net = -rp.bet
                rp.status = "OUT"
                rp.resultText = "Side bet lost (" .. FG:ShortName(rp.backTarget or "?") .. ")"
            end
            railNote = string.format(" | Winner swept %s in losing side bets!", FG:FormatMoneyPlain(railPot))
        end
    end

    return winNames, winLabel, seatPool - seatRake, seatRake + sideRake, railNote
end

function Games:HandlePlayerJoin(sender, payload, fromWire)
    if not self:IsAuthority() or (self.state.phase ~= FG.PHASE.LOBBY and self.state.phase ~= FG.PHASE.PAYOUT) then return end
    local norm = FG:NormalizeName(sender)
    if not IsCurrentGroupPlayer(norm) then return end
    if norm == self.state.host and not self:IsHostSeatedGame(self.state.game) then
        FG:Print("You are the Dealer/House in this mode.")
        return
    end
    local isRace = self.state.game == FG.GAMES.RACE
    local parts = isRace and FG:Split(payload, "|") or {}
    local hasT2 = (isRace and parts[3] == "T2") or (not isRace and payload == "T2")
    self._turnSeqPeers[norm] = not fromWire or hasT2
    local existing = self:GetPlayerEntry(norm)
    if existing then
        existing._legacyNoTurnSeq = self._turnSeqPeers[norm] == false or nil
        if existing._legacyNoTurnSeq and self.state.game == FG.GAMES.POKER
            and self.state.phase == FG.PHASE.LOBBY and existing.nextVote == "CONT" then
            self:BumpPlayerWagerRev(norm)
            existing.nextVote, existing.voteRev = "", nil
            self:CancelAutoStart()
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
        end
    else
        local p = self:AddPlayerInternal(norm)
        if p then
            p.nextVote = ""
            if isRace then
                local mid = tonumber(parts[1])
                if mid and mid >= 1 and mid <= #self.RACE_MOUNTS then
                    p.mountId = mid
                    local rawName = FG:UnescapeField(parts[2] or "")
                    if rawName ~= "" then
                        p.mountName = self:SanitizeMountName(rawName, mid)
                    else
                        p.mountName = self:GetRaceMount(mid).name
                    end
                end
            end
            if self.state.phase == FG.PHASE.PAYOUT then
                p.status = "NEXT"
                p.resultText = "Joined"
                p.payoutPaid = true
            end
        end
        for i = #(self.state.spectators or {}), 1, -1 do
            if self.state.spectators[i] == norm then table.remove(self.state.spectators, i) end
        end
        self:RefreshPlayerBanks()
        self:RecalcPot()
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:HandlePlayerLeave(sender)
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.LOBBY then return end
    local norm = FG:NormalizeName(sender)
    if not norm then return end
    self._turnSeqPeers[norm], self._turnSeqWarned[norm] = nil, nil
    local _, idx = self:GetPlayerEntry(norm)
    if idx then
        self:BumpPlayerWagerRev(norm)
        table.remove(self.state.players, idx)
        self:NormalizeSeatAndRailRoles(false)
        if self._remoteCombatants then self._remoteCombatants[norm] = nil end
        self:UpdateCombatPauseState()
        -- Player's Table Bank stack stays 100% intact for Cash Out!
        local bal = FG.Ledger and FG.Ledger:GetBankBalance(norm) or 0
        if bal > 0 then
            FG:Print(FG:ShortName(norm) .. " stepped off the table (" .. FG:FormatMoney(bal) .. " safely kept in Table Bank for Cash Out).")
        end
        self:RecalcPot()
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:HostAddGroupMember(fullName)
    if not self:IsHost() or self.state.phase ~= FG.PHASE.LOBBY then return end
    if self:AddPlayerInternal(fullName) then
        self:RefreshPlayerBanks()
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:HostRemovePlayer(fullName)
    self:HandlePlayerLeave(fullName)
end

-- Host quick helper: find next player who needs a Bank deposit or Cash-Out
function Games:GetNextPlayerNeedingDeposit()
    if not self:IsHost() then return nil, 0 end
    local entry = self:GetRoundEntryCopper()
    local fullBuyIn = self.state.betCopper or entry
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        local stack = p.bankCopper or 0
        if not FG:IsMe(p.name) and p.nextVote ~= "CASH" and stack < entry then
            -- Suggest topping up to the full table buy-in (e.g. 10g stack for Hold'em!)
            local need = math.max(entry - math.max(0, stack), fullBuyIn - math.max(0, stack))
            p.need = need
            return p, need
        end
    end
    return nil, 0
end

function Games:GetNextBankCashoutAccount()
    if not self:IsHost() or not FG.Ledger then return nil end
    local accts = FG.Ledger:GetSortedBankAccounts()
    -- Prioritize anyone who whispered "cash out" FIRST!
    for i = 1, #accts do
        if accts[i].balance > 0 and self.cashoutRequests and self.cashoutRequests[accts[i].name] then
            return accts[i], true
        end
    end
    for i = 1, #accts do
        if accts[i].balance > 0 then
            return accts[i], false
        end
    end
    return nil, false
end

---------------------------------------------------------------------
-- Starting & Continuing Rounds Directly from Table Bank!
---------------------------------------------------------------------
function Games:LaunchPlayingRound(isContinue)
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() then return end
    self:RefreshPlayerBanks()
    local canGo, reason = self:CanStartOrContinue(isContinue)
    if not canGo then
        FG:PrintError(reason or "Cannot start round yet.")
        return
    end
    self:CancelAutoStart()

    if isContinue then
        self.state.sessionId = self:NextId()
    end

    local entry = self:GetRoundEntryCopper()
    local info = FG.GAME_INFO[self.state.game]
    local gameShort = (info and info.short) or self.state.game
    local entryNote = (self.state.game == FG.GAMES.POKER) and "Hold'em ante" or (gameShort .. " buy-in")

    -- Move unfunded / sitting-out / cashing-out seats to Spectators (their Bank gold stays 100% preserved in Ledger!)
    -- Track sitting-out players so they automatically rejoin the betting prompt right after the round ends!
    -- Consent to a rail bet does not authorize switching to another seat.
    local confirmedSeats = {}
    for _, p in ipairs(self:GetReadyPlayers()) do
        if p.role ~= "RAIL" then confirmedSeats[p.name] = true end
    end
    local prevSpecs = self.state.spectators or {}
    local active = {}
    local specs = {}
    local seenSpec = {}
    self._sittingOutNext = {}

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        local isHostSelf = (p.name == self.state.host)
        local available = isHostSelf and self:GetHostBankrollCopper() or self:GetAvailablePlayerBankCopper(p.name)
        if self:IsConfirmed(p) and CanTakeBetFrom(p.name) and not LacksHoldemTurnSeq(self.state, p)
            and (isHostSelf or available >= entry) and
            (p.role ~= "RAIL" or confirmedSeats[p.backTarget]) then
            -- Debit round entry (buy-in or Hold'em ante) directly from Table Bank!
            if not isHostSelf then
                p.bankCopper = FG.Ledger:AdjustBank(p.name, -entry, "BET", self.state.sessionId, entryNote)
            else
                p.bankCopper = available
            end
            p.bet = entry
            p.collectedCopper = entry
            p.paidBet = true
            p.payout = 0
            p.owesHost = 0
            p.net = 0
            p.payoutPaid = false
            p.status = "WAITING"
            p.resultText = ""
            p.cards = {}
            p.roll = nil
            p.forcedRoll, p.pullBudget, p.pullTime = false, nil, nil
            p.reels = {}
            p.mult = 0
            p.eliminated = false
            p.doubled = false
            p.nextVote = ""
            p.streetBet = 0
            p.acted = false
            table.insert(active, p)
        else
            if p.nextVote == "SKIP" or (p.nextVote ~= "CASH" and not isHostSelf) then
                -- Remember sat-out or temporarily short players so they're invited back to place bets next round!
                self._sittingOutNext[p.name] = { role = p.role, backTarget = p.backTarget }
            end
            if not seenSpec[p.name] then
                seenSpec[p.name] = true
                table.insert(specs, p.name)
            end
        end
    end
    for i = 1, #prevSpecs do
        local nm = prevSpecs[i]
        if not seenSpec[nm] then
            seenSpec[nm] = true
            table.insert(specs, nm)
        end
    end

    self.state.players = active
    self.state.spectators = specs
    self:NormalizeSeatAndRailRoles(true)
    self.state.phase = FG.PHASE.PLAYING
    self._betChangedNotice = nil
    self.state.finishBanner = ""
    self.state.summaryLines = {}
    self.state.ledgerRecorded = false
    self.state.rakeCopper = 0
    self.state.battle = nil
    self.state.race = nil
    self.state.tug = nil
    self.state.deathrollLast = nil
    self:StopTugTimers()
    self:CancelPausableTimer("sim_turn")
    self._simPending = false
    self._deck = {}
    self._pokerDiscards = {}
    self._myPrivatePokerHand = nil
    self:PersistActiveSession()
    self:RecalcPot()
    FG:PlaySound("START")

    if self.state.game == FG.GAMES.BLACKJACK then
        self:StartBlackjack()
    elseif self.state.game == FG.GAMES.POKER then
        self:StartPoker()
    elseif self.state.game == FG.GAMES.DICE then
        self:StartDice()
    elseif self.state.game == FG.GAMES.DEATHROLL then
        self:StartDeathroll()
    elseif self.state.game == FG.GAMES.SLOTS then
        self:StartSlots()
    elseif self.state.game == FG.GAMES.BATTLE then
        self:StartBattle()
    elseif self.state.game == FG.GAMES.RACE then
        self:StartRace()
    elseif self.state.game == FG.GAMES.TUG then
        self:StartTugOfWar()
    end

    self:BroadcastState()
    if self.state.game == FG.GAMES.POKER then
        self:BroadcastAllPrivatePokerHands()
    end
    FG:FireCallback("STATE_UPDATED")

    if self.state.game == FG.GAMES.BATTLE then
        FG:FireCallback("BATTLE_STARTED", self.state.battle)
    elseif self.state.game == FG.GAMES.RACE then
        FG:FireCallback("RACE_STARTED", self.state.race)
    elseif self.state.game == FG.GAMES.TUG then
        FG:FireCallback("TUG_STARTED", self.state.tug)
    elseif FG.simMode then
        self:ScheduleSimBotTurn()
    end
end

function Games:StartGame()
    if not self:IsAuthority() then return end
    self:LaunchPlayingRound(false)
end

function Games:ContinueNextRound()
    if not self:IsAuthority() then return end
    self:LaunchPlayingRound(true)
end

---------------------------------------------------------------------
-- Game 1: Blackjack (Dealer Peek + Safe Reshuffle + Private Hole Card)
---------------------------------------------------------------------
function Games:GetTableCardCounts()
    local used = {}
    if self.state.dealer and self.state.dealer.cards then
        for i = 1, #self.state.dealer.cards do
            local c = self.state.dealer.cards[i]
            used[c] = (used[c] or 0) + 1
        end
    end
    for i = 1, #(self.state.players or {}) do
        local cards = self.state.players[i].cards or {}
        for j = 1, #cards do
            used[cards[j]] = (used[cards[j]] or 0) + 1
        end
    end
    return used
end

function Games:DrawCard()
    if #self._deck == 0 then
        local rules = self:GetBlackjackRules()
        self._deck = CreateShuffledDeck(rules.decks, self:GetTableCardCounts())
    end
    return table.remove(self._deck)
end

function Games:StartBlackjack()
    local rules = self:GetBlackjackRules()
    self._deck = CreateShuffledDeck(rules.decks)
    self.state.dealer = {
        cards = { self:DrawCard(), self:DrawCard() },
        revealHole = false,
    }

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            p.cards = {}
            p.doubled = false
            p.status = "RAIL"
            p.resultText = "Bet behind " .. FG:ShortName(p.backTarget or "?")
        else
            p.cards = { self:DrawCard(), self:DrawCard() }
            p.doubled = false
            local total, _, isBJ = self:ScoreBlackjackHand(p.cards)
            if isBJ then
                p.status = "BLACKJACK"
                p.resultText = "BLACKJACK!"
            else
                p.status = "WAITING"
                p.resultText = tostring(total)
            end
        end
    end

    -- Dealer Peek: if Dealer has Natural Blackjack, reveal & settle immediately (prevents losing 2x on Double Down!)
    local _, _, dBJ = self:ScoreBlackjackHand(self.state.dealer.cards)
    if dBJ then
        self.state.dealer.revealHole = true
        self.state.turnIndex = 0
        self:SettleBlackjackHands()
        return
    end

    self.state.turnIndex = 0
    self:AdvanceBlackjackTurn()
end

function Games:AdvanceBlackjackTurn()
    local nextIdx = 0
    for i = (self.state.turnIndex or 0) + 1, #self.state.players do
        if self.state.players[i].status == "WAITING" then
            nextIdx = i
            break
        end
    end

    if nextIdx > 0 then
        self:SetTurnIndex(nextIdx)
        self.state.players[nextIdx].status = "PLAYING"
    else
        self.state.turnIndex = 0
        self:FinishBlackjackDealer()
    end
end

function Games:FinishBlackjackDealer()
    local sid = self.state.sessionId
    self.state.dealer.revealHole = true
    FG:PlaySound("CARD")

    local needDealerDraw = false
    for i = 1, #self.state.players do
        if self.state.players[i].status == "STAND" then
            needDealerDraw = true
            break
        end
    end

    local rules = self:GetBlackjackRules()
    local function StepDealerDraw()
        if not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING then
            return
        end
        local dTotal, dSoft, dBJ = self:ScoreBlackjackHand(self.state.dealer.cards)
        local mustHit = (dTotal < 17) or (rules.hitSoft17 and dTotal == 17 and dSoft)
        if needDealerDraw and not dBJ and mustHit then
            table.insert(self.state.dealer.cards, self:DrawCard())
            FG:PlaySound("CARD")
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
            self:SchedulePausableAfter("dealer", 0.95, StepDealerDraw)
        else
            self:SettleBlackjackHands()
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
        end
    end

    self:SchedulePausableAfter("dealer", 0.95, StepDealerDraw)
end

function Games:SettleBlackjackHands()
    local rules = self:GetBlackjackRules()
    local dTotal, _, dBJ = self:ScoreBlackjackHand(self.state.dealer.cards)
    local seatMultByName = {}
    local seatOutcomeByName = {}

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role ~= "RAIL" then
            local pTotal, _, pBJ = self:ScoreBlackjackHand(p.cards)
            local pMult, oTag
            if pTotal > 21 then
                p.net = -p.bet
                p.resultText = "BUST (" .. pTotal .. ")"
                pMult, oTag = -1, "BUST"
            elseif pBJ and not dBJ then
                pMult = rules.bjProfitMult or 1.0
                p.net = math.floor(p.bet * pMult)
                p.resultText = string.format("BLACKJACK %.1fx!", 1 + pMult)
                oTag = "BLACKJACK!"
            elseif dBJ and not pBJ then
                p.net = -p.bet
                p.resultText = "LOSE (Dealer BJ)"
                pMult, oTag = -1, "LOSE"
            elseif pBJ and dBJ then
                p.net = 0
                p.resultText = "PUSH (Both BJ)"
                pMult, oTag = 0, "PUSH"
            elseif dTotal > 21 then
                p.net = p.bet
                p.resultText = "WIN (Dealer Bust " .. dTotal .. ")"
                pMult, oTag = 1, "WIN"
            elseif pTotal > dTotal then
                p.net = p.bet
                p.resultText = "WIN (" .. pTotal .. " beat " .. dTotal .. ")"
                pMult, oTag = 1, "WIN"
            elseif pTotal == dTotal then
                if rules.dealerWinsLowTies and pTotal <= 19 then
                    p.net = -p.bet
                    p.resultText = "HOUSE TIE (" .. pTotal .. ")"
                    pMult, oTag = -1, "HOUSE TIE"
                else
                    p.net = 0
                    p.resultText = "PUSH (Tied " .. pTotal .. ")"
                    pMult, oTag = 0, "PUSH"
                end
            else
                p.net = -p.bet
                p.resultText = "LOSE (" .. dTotal .. " beat " .. pTotal .. ")"
                pMult, oTag = -1, "LOSE"
            end
            seatMultByName[p.name] = pMult
            seatOutcomeByName[p.name] = oTag
        end
    end

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            local mult = seatMultByName[p.backTarget]
            local oTag = seatOutcomeByName[p.backTarget] or "PUSH"
            local tShort = FG:ShortName(p.backTarget or "?")
            if mult == nil then
                p.net = 0
                p.status = "DONE"
                p.resultText = "Bet Behind Push"
            else
                p.net = math.floor(p.bet * mult)
                p.status = (mult >= 0) and "DONE" or "OUT"
                p.resultText = "Behind " .. tShort .. ": " .. oTag
            end
        end
    end

    local houseNet = self:GetHouseNetCopper()
    local headline
    if dTotal > 21 then
        headline = string.format("Dealer BUSTED (%d)! House Net: %s", dTotal, FG:FormatMoneyPlain(houseNet, true))
    elseif dBJ then
        headline = string.format("Dealer BLACKJACK (21)! House Net: %s", FG:FormatMoneyPlain(houseNet, true))
    elseif rules.dealerWinsLowTies and dTotal <= 19 then
        headline = string.format("Dealer stood %d (House wins %d ties). House Net: %s", dTotal, dTotal, FG:FormatMoneyPlain(houseNet, true))
    else
        headline = string.format("Dealer stood %d — House Net: %s", dTotal, FG:FormatMoneyPlain(houseNet, true))
    end
    self:FinalizeRound(headline)
end

---------------------------------------------------------------------
-- Game 2 & 3: High Roll & Deathroll (Native WoW Server /roll!)
---------------------------------------------------------------------
function Games:PerformMyRoll()
    if self:IsCombatPaused() then return end
    if not self:HasActiveSession() or self.state.phase ~= FG.PHASE.PLAYING then return end
    if not self:IsMyTurn() then return end

    local maxR = 1000
    if self.state.game == FG.GAMES.DEATHROLL then
        maxR = math.max(1, self.state.deathrollMax or 1000)
    elseif self.state.game ~= FG.GAMES.DICE then
        return
    end

    -- In Solo Simulator Mode, roll directly through the sandboxed engine (zero live /roll chat spam or bot name collisions).
    -- In live Party/Raid play, use Blizzard's authentic server-backed RandomRoll; fallback host rolls are labeled on the table.
    if FG.simMode or not RandomRoll then
        self:SendAction("ROLL")
    else
        RandomRoll(1, maxR)
    end
end

function Games:OnSystemChatRoll(msg)
    if FG.simMode then return end
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.PLAYING then return end
    if self.state.game ~= FG.GAMES.DICE and self.state.game ~= FG.GAMES.DEATHROLL then return end
    if FG:IsSecret(msg) then
        -- Can't tell whose roll this is, or whether it is one. Never guess.
        if self._hiddenRollNotice ~= self.state.sessionId then
            self._hiddenRollNotice = self.state.sessionId
            FG:PrintError("WoW is hiding chat here, so /roll results can't be read. Roll again after leaving the dungeon, raid, or PvP match.")
        end
        return
    end

    -- Strip WoW color codes (hex & named |cn), player hyperlinks, textures, atlases, & whitespace
    local clean = tostring(msg or "")
    clean = clean:gsub("|cn[^:]+:", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    clean = clean:gsub("|H.-|h", ""):gsub("|h", "")
    clean = clean:gsub("|T.-|t", ""):gsub("|A.-|a", "")
    clean = clean:match("^%s*(.-)%s*$") or ""
    if clean == "" then return end

    local roller, valStr, minStr, maxStr = clean:match(self._rollPattern)
    if not roller then
        -- Universal English / Forever fallback pattern (handles surnames/titles & commas like 1,000)
        roller, valStr, minStr, maxStr = clean:match("^(.+)%s+rolls?%s+([%d,]+)%s*%(([%d,]+)%s*%-%s*([%d,]+)%)")
    end
    if not roller then
        -- Locale-agnostic fallback: "<Name...> <num> (<min>-<max>)"
        roller, valStr, minStr, maxStr = clean:match("^(.+)%s+([%d,]+)%s*%(([%d,]+)%s*%-%s*([%d,]+)%)")
    end
    if not roller then return end

    roller = roller:gsub("^%[", ""):gsub("%]$", ""):match("^%s*(.-)%s*$") or ""
    if roller:lower() == "you" then
        roller = FG:GetMyFullName()
    end

    local rollVal = tonumber((valStr:gsub(",", "")))
    local minVal  = tonumber((minStr:gsub(",", "")))
    local maxVal  = tonumber((maxStr:gsub(",", "")))
    if not rollVal or not minVal or not maxVal then return end

    if rollVal < minVal or rollVal > maxVal then return end
    -- Resolve against everyone, including spectators and players who already rolled.
    -- Pass 1: exact canonical identity match (never let a FirstName fallback shadow an exact match!).
    -- Pass 2: unambiguous FirstName fallback ONLY when Pass 1 finds zero matches (WoW Forever surnames).
    local names = {}
    for _, member in ipairs(FG:GetGroupMembers()) do names[member.fullName:lower()] = member.fullName end
    for _, p in ipairs(self.state.players) do names[p.name:lower()] = p.name end
    local match
    for _, name in pairs(names) do
        if FG:SamePlayer(roller, name) then
            if match then return end
            match = name
        end
    end
    if not match then
        local short = FG:ShortName(roller)
        if short == roller then
            for _, name in pairs(names) do
                if FG:FirstName(name):lower() == roller:lower() then
                    if match then return end
                    match = name
                end
            end
        end
    end
    if not match then return end
    local matchedP, matchedIdx = self:GetPlayerEntry(match)
    if not matchedP or matchedP.status ~= "PLAYING" then return end
    local expectedMax = math.max(1, self.state.deathrollMax or 1000)
    if self.state.game == FG.GAMES.DICE then
        if minVal ~= 1 or maxVal ~= 1000 then
            FG:Print(FG.COLORS.ORANGE .. "Ignored roll (" .. minVal .. "-" .. maxVal .. ") — need /roll 1-1000!|r")
            return
        end
        matchedP.forcedRoll = false
        self:ApplyDiceRoll(matchedP, matchedIdx, rollVal)
    elseif self.state.game == FG.GAMES.DEATHROLL then
        local cur = self:GetCurrentTurnPlayer()
        if not cur or cur.role == "RAIL" or cur ~= matchedP then return end
        if minVal ~= 1 or maxVal ~= expectedMax then
            FG:Print(FG.COLORS.ORANGE .. "Ignored roll (" .. minVal .. "-" .. maxVal .. ") — need /roll 1-" .. expectedMax .. "!|r")
            return
        end
        cur.forcedRoll = false
        self:ApplyDeathrollRoll(cur, self.state.turnIndex, rollVal)
    end
end

function Games:StartDice()
    -- Simultaneous Open Roll: up to 40 raid members roll /roll 1-1000 at the same time!
    self.state.turnIndex = 0
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        p.roll = nil
        p.status = "PLAYING"
        p.resultText = "Roll 1-1000!"
    end
end

function Games:ApplyDiceRoll(p, idx, rollVal)
    if self:IsCombatPaused() then return end
    if not p or p.roll ~= nil then return end
    p.roll = rollVal
    p.status = "ROLLED"
    p.resultText = (p.forcedRoll and "Host roll " or "Rolled ") .. p.roll
    FG:FireCallback("DICE_ROLLED", p.name, p.roll, 1000)

    local remaining = 0
    for i = 1, #self.state.players do
        if self.state.players[i].roll == nil then remaining = remaining + 1 end
    end

    if remaining == 0 then
        local sid = self.state.sessionId
        self:SchedulePausableAfter("dice", 1.10, function()
            if not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING then return end
            self:CheckDiceComplete()
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
        end)
    elseif FG.simMode then
        if FG:IsMe(p.name) then
            -- Give the player's own 3D dice throw animation a full beat to land before the next bot rolls!
            self:CancelPausableTimer("sim_turn")
            self._simPending = false
            self:ScheduleSimBotTurn(0.95)
        else
            self:ScheduleSimBotTurn()
        end
    end

    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:CheckDiceComplete()
    if self:IsCombatPaused() then return end
    local highest = -1
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if not p.roll then return end
        if p.roll > highest then highest = p.roll end
    end

    local winners = {}
    for i = 1, #self.state.players do
        if self.state.players[i].roll == highest then
            table.insert(winners, self.state.players[i])
        end
    end

    local pot = self.state.potCopper
    local _, share, rem, rake = self:ComputePvpDistribution(pot, #winners)
    self.state.rakeCopper = rake
    local winnerNames = {}
    local firstWinDone = false

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.roll == highest then
            local extra = (not firstWinDone) and rem or 0
            firstWinDone = true
            p.net = (share + extra) - p.bet
            p.resultText = (#winners > 1) and ("TIE WIN (" .. p.roll .. ")") or ("WINNER! (" .. p.roll .. ")")
            table.insert(winnerNames, FG:ShortName(p.name))
        else
            p.net = -p.bet
            p.resultText = "Lost (" .. p.roll .. " < " .. highest .. ")"
        end
    end

    local rakeNote = (rake > 0) and (" (Rake " .. FG:FormatMoneyPlain(rake) .. ")") or ""
    local headline = (#winners > 1)
        and string.format("TIE at %d! %s split %s%s.", highest, table.concat(winnerNames, " & "), FG:FormatMoneyPlain(pot - rake), rakeNote)
        or string.format("%s rolled highest (%d) and wins %s%s!", winnerNames[1] or "?", highest, FG:FormatMoneyPlain(pot - rake), rakeNote)
    self:FinalizeRound(headline)
end

function Games:FindNextAliveDeathrollIndex(fromIdx)
    local n = #self.state.players
    if n == 0 then return 0 end
    for step = 1, n do
        local cand = ((fromIdx + step - 1) % n) + 1
        local p = self.state.players[cand]
        if p.role ~= "RAIL" and p.status ~= "OUT" then return cand end
    end
    return 0
end

function Games:StartDeathroll()
    local startMax = self:GetDeathrollStartMax()
    self.state.deathrollMax = startMax
    self.state.deathrollLast = nil

    local seatIndices = {}
    for i = 1, #self.state.players do
        if self.state.players[i].role ~= "RAIL" then table.insert(seatIndices, i) end
    end
    local openerPos = ((self.state.deathrollOpener or 0) % math.max(1, #seatIndices)) + 1
    self.state.deathrollOpener = openerPos
    local opener = seatIndices[openerPos] or 0
    self:SetTurnIndex(opener)

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        p.roll = nil
        p.eliminated = false
        if p.role == "RAIL" then
            p.status = "RAIL"
            p.resultText = "Backing " .. FG:ShortName(p.backTarget or "?")
        else
            p.status = (i == opener) and "PLAYING" or "WAITING"
            p.resultText = (i == opener) and ("/roll 1-" .. startMax) or "Alive"
        end
    end
end

function Games:ApplyDeathrollRoll(p, idx, rolled)
    if self:IsCombatPaused() then return end
    if self.state.turnIndex ~= idx then return end
    local maxR = math.max(1, self.state.deathrollMax or 1000)
    p.roll = rolled
    p.status = "ROLLED"
    p.resultText = (p.forcedRoll and "Host roll " or "Rolled ") .. rolled .. "/" .. maxR
    self.state.deathrollLast = { player = p.name, roll = rolled, max = maxR }
    self.state.turnIndex = 0
    FG:FireCallback("DICE_ROLLED", p.name, rolled, maxR)

    local sid = self.state.sessionId
    self:SchedulePausableAfter("deathroll", 1.25, function()
        if not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING then return end
        if rolled == 1 then
            self:EliminateDeathrollPlayer(p, idx)
        else
            self.state.deathrollMax = rolled
            p.status = "WAITING"
            local nextIdx = self:FindNextAliveDeathrollIndex(idx)
            self:SetTurnIndex(nextIdx)
            if nextIdx > 0 then
                self.state.players[nextIdx].status = "PLAYING"
                self.state.players[nextIdx].resultText = "/roll 1-" .. rolled
            end
        end
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
        if FG.simMode and self.state.phase == FG.PHASE.PLAYING then self:ScheduleSimBotTurn() end
    end)

    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

function Games:EliminateDeathrollPlayer(loserPlayer, loserIdx)
    if self:IsCombatPaused() then return end
    loserPlayer.status = "OUT"
    loserPlayer.eliminated = true
    loserPlayer.net = -loserPlayer.bet
    loserPlayer.resultText = "ELIMINATED (Rolled 1)"

    local survivors = {}
    local winnerSet = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role ~= "RAIL" and p.status ~= "OUT" then
            table.insert(survivors, p)
            winnerSet[p.name] = true
        end
    end

    if (self.state.deathrollMode == "SUDDEN" and #survivors >= 1) or (#survivors <= 1) then
        -- Unified Tote Pool: winning survivor(s) AND any Side Bettors backing a survivor split the full pot!
        local allWinners = {}
        local sideWinCount = 0
        for i = 1, #self.state.players do
            local p = self.state.players[i]
            if (p.role ~= "RAIL" and p.status ~= "OUT") or (p.role == "RAIL" and p.backTarget and winnerSet[p.backTarget]) then
                table.insert(allWinners, p)
                if p.role == "RAIL" then sideWinCount = sideWinCount + 1 end
            end
        end

        local pot = self.state.potCopper
        local _, share, rem, rake = self:ComputePvpDistribution(pot, #allWinners)
        self.state.rakeCopper = rake
        local survNames = {}
        local firstGiven = false

        for i = 1, #self.state.players do
            local p = self.state.players[i]
            if p.role == "RAIL" then
                local tgtShort = FG:ShortName(p.backTarget or "?")
                if p.backTarget and winnerSet[p.backTarget] then
                    local extra = (not firstGiven) and rem or 0
                    firstGiven = true
                    p.net = (share + extra) - p.bet
                    p.status = "DONE"
                    p.resultText = "SIDE BET WIN! (" .. tgtShort .. ")"
                else
                    p.net = -p.bet
                    p.status = "OUT"
                    p.resultText = "Side bet lost (" .. tgtShort .. ")"
                end
            else
                if p.status ~= "OUT" then
                    local extra = (not firstGiven) and rem or 0
                    firstGiven = true
                    p.net = (share + extra) - p.bet
                    p.status = "DONE"
                    p.resultText = (#survivors == 1) and "LAST MAN STANDING!" or "SURVIVED (SPLIT)!"
                    table.insert(survNames, FG:ShortName(p.name))
                else
                    p.net = -p.bet
                end
            end
        end
        self.state.deathrollMax = 1
        self.state.turnIndex = 0
        local sideNote = (sideWinCount > 0) and (" (+" .. sideWinCount .. " side bettor" .. (sideWinCount == 1 and "" or "s") .. " split)") or ""
        local rakeNote = (rake > 0) and (" (Rake " .. FG:FormatMoneyPlain(rake) .. ")") or ""
        local headline
        if #survivors > 1 then
            headline = string.format("%s rolled 1 (Sudden Death)! %s split %s%s%s!", FG:ShortName(loserPlayer.name), table.concat(survNames, " & "), FG:FormatMoneyPlain(pot - rake), sideNote, rakeNote)
        else
            headline = string.format("%s is LAST MAN STANDING for %s%s%s!", survNames[1] or "?", FG:FormatMoneyPlain(pot - rake), sideNote, rakeNote)
        end
        self:FinalizeRound(headline)
    else
        local resetMax = self:GetDeathrollStartMax()
        self.state.deathrollMax = resetMax
        local nextIdx = self:FindNextAliveDeathrollIndex(loserIdx)
        self:SetTurnIndex(nextIdx)
        for i = 1, #self.state.players do
            local p = self.state.players[i]
            if p.role ~= "RAIL" and p.status ~= "OUT" then
                p.status = (i == nextIdx) and "PLAYING" or "WAITING"
                p.resultText = (i == nextIdx) and ("/roll 1-" .. resetMax) or ("Alive (" .. #survivors .. " left)")
            end
        end
        FG:Print(FG.COLORS.RED .. FG:ShortName(loserPlayer.name) .. " rolled 1 and was ELIMINATED!|r " .. #survivors .. " remain (reset to 1-" .. resetMax .. ").")
    end
end

---------------------------------------------------------------------
-- Game 4: Azeroth Slot Machine
---------------------------------------------------------------------
function Games:StartSlots()
    local firstSeat = 0
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        p.reels = {}
        p.mult = 0
        if p.role == "RAIL" then
            p.status = "RAIL"
            p.resultText = "Bet behind " .. FG:ShortName(p.backTarget or "?")
        else
            if firstSeat == 0 then
                firstSeat = i
                p.status = "PLAYING"
                p.resultText = "Your Turn!"
            else
                p.status = "WAITING"
                p.resultText = "Waiting..."
            end
        end
    end
    self:SetTurnIndex(firstSeat)
end

function Games:CheckSlotsComplete()
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role ~= "RAIL" and p.status ~= "DONE" then return end
    end

    local multBySeat = {}
    local labelBySeat = {}
    local winNotes = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role ~= "RAIL" then
            local totalReturn = math.floor(p.bet * (p.mult or 0))
            p.net = totalReturn - p.bet
            multBySeat[p.name] = p.mult or 0
            labelBySeat[p.name] = p.resultText or ""
            if (p.mult or 0) > 0 then
                table.insert(winNotes, string.format("%s (%s -> %s)", FG:ShortName(p.name), p.resultText, FG:FormatMoneyPlain(totalReturn)))
            end
        end
    end
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            local m = multBySeat[p.backTarget] or 0
            local tShort = FG:ShortName(p.backTarget or "?")
            p.mult = m
            local totalReturn = math.floor(p.bet * m)
            p.net = totalReturn - p.bet
            p.status = (m > 0) and "DONE" or "OUT"
            p.resultText = "Behind " .. tShort .. ": " .. ((m > 0) and (labelBySeat[p.backTarget] or (m .. "x")) or "No match")
        end
    end

    local headline = (#winNotes > 0)
        and ("Slots winners: " .. table.concat(winNotes, " | "))
        or "No one matched 2+ icons — House sweeps!"
    self:FinalizeRound(headline)
end

---------------------------------------------------------------------
-- Game 5: Battle Arena (50/50 Animated 3D Duel)
---------------------------------------------------------------------
function Games:StartBattle()
    local mId = self.state.battleMatchup or 1
    local hp = { 100, 100 }
    local turn = math.random(1, 2)
    local steps = {}
    local safety = 0

    while hp[1] > 0 and hp[2] > 0 and safety < 30 do
        safety = safety + 1
        local roll = math.random(1, 100)
        local dmg, crit = 0, 0
        if roll <= 12 then
            dmg = 0
        elseif roll <= 30 then
            dmg = math.random(34, 46)
            crit = 1
        else
            dmg = math.random(16, 30)
        end

        local target = 3 - turn
        local ab = (crit == 1) and 3 or ((math.random(1, 100) <= 52) and 1 or 2)
        hp[target] = math.max(0, hp[target] - dmg)
        table.insert(steps, { attacker = turn, dmg = dmg, crit = crit, hp1 = hp[1], hp2 = hp[2], ab = ab })
        turn = target
    end

    local winnerSide = (hp[1] > 0) and 1 or 2
    self.state.battle = { matchupId = mId, winnerSide = winnerSide, steps = steps }

    local m = self:GetBattleMatchup(mId)
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        p.status = "PLAYING"
        p.resultText = "Backing " .. ((p.side == 2) and m.f2.name or m.f1.name)
    end

    local sid = self.state.sessionId
    local koSec = math.max(3.0, 0.55 + #steps * 1.75 + 0.95)
    self:SchedulePausableAfter("battle", koSec, function()
        if self:IsAuthority() and self.state and self.state.sessionId == sid and self.state.phase == FG.PHASE.PLAYING and self.state.game == FG.GAMES.BATTLE then
            self:FinishBattle()
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
        end
    end)
end

function Games:FinishBattle()
    if self:IsCombatPaused() then return end
    local b = self.state.battle
    if not b then return end
    local m = self:GetBattleMatchup(b.matchupId)
    local winFighter = (b.winnerSide == 2) and m.f2 or m.f1
    local loseFighter = (b.winnerSide == 2) and m.f1 or m.f2
    local lastStep = b.steps and b.steps[#b.steps]
    local winHP = lastStep and ((b.winnerSide == 1) and lastStep.hp1 or lastStep.hp2) or 1

    local winners = {}
    for i = 1, #self.state.players do
        if (self.state.players[i].side or 1) == b.winnerSide then
            table.insert(winners, self.state.players[i])
        end
    end

    local pot = self.state.potCopper
    local _, share, rem, rake = self:ComputePvpDistribution(pot, #winners)
    self.state.rakeCopper = rake
    local firstGiven = false

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if (p.side or 1) == b.winnerSide then
            local extra = (not firstGiven) and rem or 0
            firstGiven = true
            p.net = (share + extra) - p.bet
            p.status = "DONE"
            p.resultText = "WON! Backed " .. winFighter.name
        else
            p.net = -p.bet
            p.status = "OUT"
            p.resultText = "LOST: " .. loseFighter.name .. " KO'd"
        end
    end

    local rakeNote = (rake > 0) and (" (Rake " .. FG:FormatMoneyPlain(rake) .. ")") or ""
    self:FinalizeRound(string.format("%s KO'd %s (%d HP left)! %s backers split %s%s.",
        winFighter.name, loseFighter.name, winHP, winFighter.name, FG:FormatMoneyPlain(pot - rake), rakeNote))
end

---------------------------------------------------------------------
-- Game 7: Mount Derby (Equal-Odds Synchronized 3D Mount Racing!)
---------------------------------------------------------------------
function Games:StartRace()
    local seats = self:GetSeatPlayers(false)
    local n = #seats
    if n < 1 then return end

    local pos = {}
    local racers = {}
    for i = 1, n do
        local p = seats[i]
        p.mountId = math.max(1, math.min(#self.RACE_MOUNTS, tonumber(p.mountId) or (((i - 1) % #self.RACE_MOUNTS) + 1)))
        p.mountName = self:SanitizeMountName(p.mountName, p.mountId)
        p.status = "PLAYING"
        p.resultText = "Racing " .. p.mountName
        pos[i] = 0
        racers[i] = { path = {}, events = {} }
    end
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            local tgt = self:GetPlayerEntry(p.backTarget)
            local mName = (tgt and tgt.mountName and tgt.mountName ~= "") and tgt.mountName or FG:ShortName(p.backTarget or "?")
            p.status = "RAIL"
            p.resultText = "Backing " .. mName
        end
    end

    -- Completely symmetric, fair equal-odds race with exciting surges, stumbles, & photo finishes!
    local totalTicks = 0
    local finished = false
    while not finished and totalTicks < 18 do
        totalTicks = totalTicks + 1
        for i = 1, n do
            local roll = math.random(1, 100)
            local step, ev = 0, 0
            if roll <= 14 then
                -- Funny stumble!
                step = math.random(1, 3)
                ev = 2
            elseif roll <= 32 then
                -- Turbo surge!
                step = math.random(12, 16)
                ev = 1
            else
                -- Normal gallop stride
                step = math.random(5, 10)
                ev = 0
            end
            pos[i] = pos[i] + step
            table.insert(racers[i].path, pos[i])
            table.insert(racers[i].events, ev)
            if pos[i] >= 100 then
                finished = true
            end
        end
    end

    -- Determine winner fairly (random tie-break if two mounts hit exact same top progress!)
    local bestVal = -1
    local tied = {}
    for i = 1, n do
        if pos[i] > bestVal then
            bestVal = pos[i]
            tied = { i }
        elseif pos[i] == bestVal then
            table.insert(tied, i)
        end
    end
    local winnerIdx = tied[math.random(1, #tied)] or 1

    -- Clamp final positions cleanly so winner hits 100 and non-winners cap at <= 98 (clear visual finish!)
    for i = 1, n do
        local pth = racers[i].path
        if i == winnerIdx then
            pth[totalTicks] = 100
        else
            pth[totalTicks] = math.min(97, math.max(10, pth[totalTicks] or 50))
        end
    end

    self.state.race = {
        winnerIdx = winnerIdx,
        totalTicks = totalTicks,
        racers = racers,
    }

    local sid = self.state.sessionId
    local raceSec = math.max(3.5, 0.70 + totalTicks * 0.62 + 0.90)
    self:SchedulePausableAfter("race", raceSec, function()
        if self:IsAuthority() and self.state and self.state.sessionId == sid and self.state.phase == FG.PHASE.PLAYING and self.state.game == FG.GAMES.RACE then
            self:FinishRace()
            self:BroadcastState()
            FG:FireCallback("STATE_UPDATED")
        end
    end)
end

local function RacePlaces(race, seats)
    local order = {}
    for i, p in ipairs(seats) do
        local racer = race.racers and race.racers[i]
        local score = (racer and racer.path and racer.path[#racer.path]) or 0
        if i == race.winnerIdx then score = 101 end
        order[i] = { name = p.name, score = score }
    end
    table.sort(order, function(a, b) return a.score > b.score end)
    local places = {}
    for rank, entry in ipairs(order) do places[entry.name] = rank end
    return places
end

local function RaceOrdinal(place)
    if place == 1 then return "1st" elseif place == 2 then return "2nd" elseif place == 3 then return "3rd" end
    return place .. "th"
end

function Games:FinishRace()
    if self:IsCombatPaused() then return end
    local rc = self.state.race
    if not rc then return end
    local seats = self:GetSeatPlayers(false)
    local wIdx = rc.winnerIdx or 1
    local winP = seats[wIdx] or seats[1]
    if not winP then return end

    local winners = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.name == winP.name or (p.role == "RAIL" and p.backTarget == winP.name) then
            table.insert(winners, p)
        end
    end

    local pot = self.state.potCopper
    local _, share, rem, rake = self:ComputePvpDistribution(pot, #winners)
    self.state.rakeCopper = rake

    local placeByName = RacePlaces(rc, seats)

    local winMountName = winP.mountName or self:GetRaceMount(winP.mountId).name
    local firstGiven = false
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role == "RAIL" then
            if p.backTarget == winP.name then
                local extra = (not firstGiven) and rem or 0
                firstGiven = true
                p.net = (share + extra) - p.bet
                p.status = "DONE"
                p.resultText = "WON! Backed " .. winMountName
            else
                local tgt = self:GetPlayerEntry(p.backTarget)
                local tmName = (tgt and tgt.mountName and tgt.mountName ~= "") and tgt.mountName or FG:ShortName(p.backTarget or "?")
                p.net = -p.bet
                p.status = "OUT"
                p.resultText = "Backed " .. tmName
            end
        else
            local pl = placeByName[p.name] or i
            local mName = p.mountName or self:GetRaceMount(p.mountId).name
            if p.name == winP.name then
                local extra = (not firstGiven) and rem or 0
                firstGiven = true
                p.net = (share + extra) - p.bet
                p.status = "DONE"
                p.resultText = "1st! " .. mName
            else
                p.net = -p.bet
                p.status = "OUT"
                p.resultText = RaceOrdinal(pl) .. " (" .. mName .. ")"
            end
        end
    end

    local backerNote = (#winners > 1) and (" (" .. #winners .. " backers split)") or ""
    local rakeNote = (rake > 0) and (" (Rake " .. FG:FormatMoneyPlain(rake) .. ")") or ""
    self:FinalizeRound(string.format("\"%s\" (%s) wins the Mount Derby for %s%s%s!",
        winMountName, FG:ShortName(winP.name), FG:FormatMoneyPlain(pot - rake), backerNote, rakeNote))
end

---------------------------------------------------------------------
-- Game 7: 3D Raid Tug of War (Even Teams · Spam Alternating A & D!)
---------------------------------------------------------------------
function Games:StopTugTimers()
    if self._tugTicker and self._tugTicker.Cancel then
        self._tugTicker:Cancel()
    end
    self._tugTicker = nil
    if self._tugFlushTicker and self._tugFlushTicker.Cancel then
        self._tugFlushTicker:Cancel()
    end
    self._tugFlushTicker = nil
    self._tugUnsentPulls = 0
    self._tugPendingDelta1 = 0
    self._tugPendingDelta2 = 0
    self._tugLastKeyTime = 0
    self._tugNextKey = nil
    self._tugPullTimes = {}
end

function Games:GetTugTeams(onlyReady)
    local t1, t2 = {}, {}
    local list = onlyReady and self:GetReadyPlayers(true) or (self.state and self.state.players or {})
    for i = 1, #list do
        local p = list[i]
        local target = (p.side == 2) and t2 or t1
        if FG:IsMe(p.name) then
            table.insert(target, 1, p) -- Always put YOU at the front/anchor spot of your team!
        else
            table.insert(target, p)
        end
    end
    return t1, t2
end

function Games:GetMyTugPullRate()
    local now = GetTime and GetTime() or 0
    local arr = self._tugPullTimes or {}
    local kept = {}
    for i = 1, #arr do
        if (now - arr[i]) <= 1.2 then
            table.insert(kept, arr[i])
        end
    end
    self._tugPullTimes = kept
    return #kept / 1.2
end

function Games:StartTugOfWar()
    self:StopTugTimers()
    local t1, t2 = self:GetTugTeams(false)
    local teamSize = math.max(1, math.min(#t1, #t2))
    self._tugPullsByPlayer = {}
    self._tugMyPulls = 0
    self._tugPendingDelta1 = 0
    self._tugPendingDelta2 = 0
    self._tugUnsentPulls = 0
    self._tugNextKey = nil
    self._tugPullTimes = {}

    for i = 1, #self.state.players do
        local p = self.state.players[i]
        p.status = "PLAYING"
        p.tugPulls = 0
        p.tugPps = 0
        p.mult = 0
        p.resultText = (p.side == 2) and "Team Azure" or "Team Crimson"
        self._tugPullsByPlayer[p.name] = 0
    end

    self.state.tug = {
        phase = "COUNTDOWN",
        countdown = 3,
        ropePos = 0, -- -100 = Team Crimson wins, +100 = Team Azure wins
        p1 = 0,
        p2 = 0,
        elapsed = 0,
        maxTime = 20,
        winnerSide = 0,
        mvpName = "",
        mvpPulls = 0,
        teamSize = teamSize,
    }

    local sid = self.state.sessionId
    FG:PlaySound("TUG_TICK")

    -- Start 3-2-1-GO countdown!
    local function StepCountdown(sec)
        if not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING or not self.state.tug then
            return
        end
        if sec > 0 then
            self.state.tug.phase = "COUNTDOWN"
            self.state.tug.countdown = sec
            FG:PlaySound("TUG_TICK")
            self:BroadcastTugSync()
            FG:FireCallback("TUG_TICK", self.state.tug)
            self:SchedulePausableAfter("tug_cd", 0.95, function() StepCountdown(sec - 1) end)
        else
            self.state.tug.phase = "PULLING"
            self.state.tug.countdown = 0
            self.state.tug.elapsed = 0
            FG:PlaySound("TUG_GO")
            self:BroadcastTugSync()
            FG:FireCallback("TUG_TICK", self.state.tug)
            self:StartTugPhysicsLoop(sid)
        end
    end

    self:SchedulePausableAfter("tug_cd", 0.95, function() StepCountdown(2) end)
end

function Games:BroadcastTugSync()
    if not self:IsAuthority() or not self.state or not self.state.tug then return end
    local tg = self.state.tug
    local pCounts = {}
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        pCounts[i] = tostring(p.tugPulls or 0)
    end
    local payload = string.format("%s|%s|%d|%.1f|%d|%d|%.1f|%s",
        tostring(self.state.sessionId or 0),
        tg.phase or "PULLING",
        tg.countdown or 0,
        tg.ropePos or 0,
        tg.p1 or 0,
        tg.p2 or 0,
        tg.elapsed or 0,
        table.concat(pCounts, ","))
    if not FG.simMode then
        FG.Comm:Send("TUG_SYNC", payload)
    end
end

function Games:OnReceiveTugSync(sender, payload)
    if self:IsAuthority() then return end
    if not self.state or not self.state.host or not FG:SamePlayer(sender, self.state.host) then return end
    if self.state.game ~= FG.GAMES.TUG or self.state.phase ~= FG.PHASE.PLAYING then return end
    local parts = FG:Split(tostring(payload or ""), "|")
    if #parts < 7 then return end
    local sid = tonumber(parts[1]) or 0
    if sid ~= (self.state.sessionId or 0) then return end

    local prevPhase = self.state.tug and self.state.tug.phase
    local prevCd = self.state.tug and self.state.tug.countdown
    self.state.tug = self.state.tug or {}
    local tg = self.state.tug
    tg.phase = parts[2]
    tg.countdown = tonumber(parts[3]) or 0
    tg.ropePos = tonumber(parts[4]) or 0
    tg.p1 = tonumber(parts[5]) or 0
    tg.p2 = tonumber(parts[6]) or 0
    tg.elapsed = tonumber(parts[7]) or 0
    tg.maxTime = tg.maxTime or 20

    if parts[8] and parts[8] ~= "" then
        local dur = math.max(0.3, tg.elapsed or 0.3)
        local pVals = FG:Split(parts[8], ",")
        for i = 1, #(self.state.players or {}) do
            local p = self.state.players[i]
            local cnt = tonumber(pVals[i]) or 0
            p.tugPulls = cnt
            p.tugPps = (tg.phase == "PULLING" and tg.elapsed and tg.elapsed > 0) and (cnt / dur) or 0
            p.mult = math.floor((p.tugPps or 0) * 10 + 0.5) / 10
        end
    end

    if tg.phase == "COUNTDOWN" and tg.countdown ~= prevCd then
        FG:PlaySound("TUG_TICK")
    elseif tg.phase == "PULLING" and prevPhase ~= "PULLING" then
        FG:PlaySound("TUG_GO")
        self._tugNextKey = nil
        self._tugMyPulls = 0
        self._tugPullTimes = {}
        self:EnsureTugFlushTicker()
    end
    FG:FireCallback("TUG_TICK", tg)
end

function Games:EnsureTugFlushTicker()
    if self._tugFlushTicker then return end
    local sid = self.state and self.state.sessionId or 0
    self._tugFlushTicker = FG:NewTicker(0.20, function()
        if not self.state or self.state.phase ~= FG.PHASE.PLAYING or self.state.game ~= FG.GAMES.TUG or self.state.sessionId ~= sid then
            if self._tugFlushTicker and self._tugFlushTicker.Cancel then self._tugFlushTicker:Cancel() end
            self._tugFlushTicker = nil
            return
        end
        if self:IsCombatPaused() then return end
        local cnt = self._tugUnsentPulls or 0
        if cnt > 0 then
            self._tugUnsentPulls = 0
            if self:IsAuthority() then
                self:HandleTugPull(FG:GetMyFullName(), cnt, sid)
            else
                FG.Comm:Send("TUG_PULL", sid .. "|" .. cnt)
            end
        end
    end)
end

-- Called by local keyboard (A / D) or clickable [A] / [D] buttons during PULLING phase!
function Games:RecordLocalTugPull(key)
    local k = tostring(key or ""):upper()
    if k ~= "A" and k ~= "D" then return false end
    local st = self.state
    if not st or st.game ~= FG.GAMES.TUG or st.phase ~= FG.PHASE.PLAYING or not st.tug then return false end
    if st.tug.phase ~= "PULLING" or self:IsCombatPaused() then return false end
    local me = self:GetMyPlayerEntry()
    if not me then return false end

    -- Strict alternating A <-> D check (first press can be either A or D!)
    if self._tugNextKey and self._tugNextKey ~= k then
        return false
    end

    -- Anti-macro rate guard (~15.3 pulls/sec max human burst)
    local now = GetTime and GetTime() or 0
    if self._tugLastKeyTime and (now - self._tugLastKeyTime) < 0.065 then
        return false
    end
    self._tugLastKeyTime = now
    self._tugNextKey = (k == "A") and "D" or "A"

    self._tugMyPulls = (self._tugMyPulls or 0) + 1
    self._tugPullTimes = self._tugPullTimes or {}
    table.insert(self._tugPullTimes, now)

    if self:IsAuthority() then
        self:HandleTugPull(FG:GetMyFullName(), 1, st.sessionId)
    else
        self._tugUnsentPulls = (self._tugUnsentPulls or 0) + 1
        self:EnsureTugFlushTicker()
    end

    FG:FireCallback("TUG_LOCAL_PULL", k, me.side or 1, self._tugNextKey, self._tugMyPulls)
    return true
end

function Games:HandleTugPull(sender, count, sid)
    if not sid or sid ~= self.state.sessionId then return end
    if not self:IsAuthority() or not self.state or self.state.game ~= FG.GAMES.TUG or self.state.phase ~= FG.PHASE.PLAYING then return end
    if self:IsCombatPaused() then return end
    local tg = self.state.tug
    if not tg or tg.phase ~= "PULLING" then return end
    local norm = FG:NormalizeName(sender)
    if not IsCurrentGroupPlayer(norm) then return end
    local p = self:GetPlayerEntry(norm)
    if not p then return end
    -- One second of pulls: throttled clients combine their clicks into one message.
    local n = math.max(0, math.min(16, math.floor(tonumber(count) or 0)))
    if n <= 0 then return end

    self._tugPullsByPlayer = self._tugPullsByPlayer or {}
    -- Use active physics time so pauses cannot build credit. Bound idle bursts too.
    local elapsed = tg.elapsed or 0
    local earned = math.max(0, elapsed - (p.pullTime or 0)) * 16
    local budget = math.min(16, (p.pullBudget or 1) + earned)
    n = math.min(n, math.floor(budget))
    p.pullBudget, p.pullTime = budget - n, elapsed
    if n <= 0 then return end
    self._tugPullsByPlayer[p.name] = (self._tugPullsByPlayer[p.name] or 0) + n
    if p.side == 2 then
        self._tugPendingDelta2 = (self._tugPendingDelta2 or 0) + n
        tg.p2 = (tg.p2 or 0) + n
    else
        self._tugPendingDelta1 = (self._tugPendingDelta1 or 0) + n
        tg.p1 = (tg.p1 or 0) + n
    end
end

function Games:StartTugPhysicsLoop(sid)
    local tickSec = 0.15
    self._tugTicker = FG:NewTicker(tickSec, function()
        if not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING or not self.state.tug then
            self:StopTugTimers()
            return
        end
        local tg = self.state.tug
        if tg.phase ~= "PULLING" or self:IsCombatPaused() then return end

        tg.elapsed = (tg.elapsed or 0) + tickSec

        -- In Sim Mode, every Sim Bot pulls at a competitive human pace (~5.3-6.9 pulls/sec avg with natural rhythm)
        -- so YOUR A/D spamming genuinely carries your team to victory (or costs the match if you slack!)
        if FG.simMode then
            for i = 1, #self.state.players do
                local p = self.state.players[i]
                if FG:IsSimBot(p.name) then
                    -- Average ~0.92 pulls per 0.15s tick (~6.1 pulls/sec) with lively variance
                    local r = math.random(1, 100)
                    local bp = (r <= 24) and 0 or ((r <= 82) and 1 or 2)
                    if bp > 0 then
                        self._tugPullsByPlayer[p.name] = (self._tugPullsByPlayer[p.name] or 0) + bp
                        if p.side == 2 then
                            self._tugPendingDelta2 = (self._tugPendingDelta2 or 0) + bp
                            tg.p2 = (tg.p2 or 0) + bp
                        else
                            self._tugPendingDelta1 = (self._tugPendingDelta1 or 0) + bp
                            tg.p1 = (tg.p1 or 0) + bp
                        end
                    end
                end
            end
        end

        local d1 = self._tugPendingDelta1 or 0
        local d2 = self._tugPendingDelta2 or 0
        self._tugPendingDelta1 = 0
        self._tugPendingDelta2 = 0

        -- Scale rope speed by sqrt(teamSize) so 1v1, 2v2, 5v5, and 20v20 all feel snappy & dramatic!
        local stepPerPull = 4.2 / math.sqrt(math.max(1, tg.teamSize or 1))
        tg.ropePos = math.max(-100, math.min(100, (tg.ropePos or 0) + (d2 - d1) * stepPerPull))

        -- Update every player's live pulls/sec so everyone sees live rates next to every name!
        local dur = math.max(0.3, tg.elapsed or 0.3)
        for i = 1, #self.state.players do
            local p = self.state.players[i]
            local cnt = (self._tugPullsByPlayer and self._tugPullsByPlayer[p.name]) or 0
            p.tugPulls = cnt
            p.tugPps = cnt / dur
            p.mult = math.floor(p.tugPps * 10 + 0.5) / 10
        end

        local hitEdge = (math.abs(tg.ropePos) >= 100)
        local timeUp = (tg.elapsed >= (tg.maxTime or 20))
        if hitEdge or timeUp then
            self:FinishTugOfWar(hitEdge)
        else
            self:BroadcastTugSync()
            FG:FireCallback("TUG_TICK", tg)
        end
    end)
end

function Games:FinishTugOfWar(draggedIn)
    if self:IsCombatPaused() then return end
    self:StopTugTimers()
    local tg = self.state and self.state.tug
    if not tg then return end
    tg.phase = "DONE"

    -- Determine winning side (-ropePos = Team Crimson, +ropePos = Team Azure; tiebreak by total pulls)
    local winSide = 0
    if (tg.ropePos or 0) < -0.5 then
        winSide = 1
    elseif (tg.ropePos or 0) > 0.5 then
        winSide = 2
    elseif (tg.p1 or 0) > (tg.p2 or 0) then
        winSide = 1
    elseif (tg.p2 or 0) > (tg.p1 or 0) then
        winSide = 2
    end
    tg.winnerSide = winSide

    -- Find MVP Puller!
    local mvpName, mvpPulls = "", 0
    for nm, cnt in pairs(self._tugPullsByPlayer or {}) do
        if cnt > mvpPulls then
            mvpName = nm; mvpPulls = cnt
        end
    end
    tg.mvpName = mvpName
    tg.mvpPulls = mvpPulls

    local dur = math.max(0.5, tg.elapsed or 0.5)
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        local cnt = (self._tugPullsByPlayer and self._tugPullsByPlayer[p.name]) or 0
        p.tugPulls = cnt
        p.roll = cnt -- Reuses existing wire field so every client gets exact final pulls in PAYOUT!
        p.tugPps = cnt / dur
        p.mult = math.floor(p.tugPps * 10 + 0.5) / 10
    end

    local pot = self.state.potCopper or 0
    if winSide == 0 then
        -- Exact dead-heat tie: refund everyone!
        self.state.rakeCopper = 0
        for i = 1, #self.state.players do
            local p = self.state.players[i]
            p.net = 0
            p.status = "DONE"
            p.resultText = string.format("Tie! (%.1f/s)", p.tugPps or 0)
        end
        self:FinalizeRound("Tug of War ended in an exact stalemate — all bets pushed!")
        self:BroadcastState()
        FG:FireCallback("STATE_UPDATED")
        return
    end

    local winners = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if (p.side or 1) == winSide then
            table.insert(winners, p)
        end
    end
    local _, share, rem, rake = self:ComputePvpDistribution(pot, #winners)
    self.state.rakeCopper = rake

    local firstGiven = false
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        local pps = p.tugPps or 0
        if (p.side or 1) == winSide then
            local extra = (not firstGiven) and rem or 0
            firstGiven = true
            p.net = (share + extra) - p.bet
            p.status = "DONE"
            p.resultText = string.format("WON! (%.1f/s)", pps)
        else
            p.net = -p.bet
            p.status = "OUT"
            p.resultText = string.format("Pulled in (%.1f/s)", pps)
        end
    end

    local teamLabel = (winSide == 1) and "Team Crimson" or "Team Azure"
    local mvpPps = (mvpPulls > 0) and (mvpPulls / dur) or 0
    local mvpNote = (mvpName ~= "" and mvpPulls > 0) and string.format(" · MVP: %s (%.1f/s)", FG:ShortName(mvpName), mvpPps) or ""
    local verb = draggedIn and "dragged them into the pit" or "won the rope battle"
    local rakeNote = (rake > 0) and (" (Rake " .. FG:FormatMoneyPlain(rake) .. ")") or ""
    self:FinalizeRound(string.format("%s %s for %s!%s%s", teamLabel, verb, FG:FormatMoneyPlain(pot - rake), mvpNote, rakeNote))
    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
end

---------------------------------------------------------------------
-- Game 6: Texas Hold'em Poker (2 Hole Cards + Flop / Turn / River + Real Betting!)
---------------------------------------------------------------------
function Games:DrawPokerCard()
    if #self._deck == 0 then
        self._deck = CreateShuffledDeck(1, self:GetTableCardCounts())
    end
    return table.remove(self._deck)
end

function Games:SendPrivatePokerHand(p)
    if not self:IsAuthority() or not p or not p.cards or #p.cards < 2 then return end
    if FG:IsMe(p.name) then
        self._myPrivatePokerHand = {
            host = self.state.host,
            tableId = self.state.tableId,
            sessionId = self.state.sessionId,
            cards = { p.cards[1], p.cards[2] },
        }
        return
    end
    if FG.simMode then return end
    local payload = string.format("%s:%s:%s", tostring(self.state.tableId or 0), tostring(self.state.sessionId or 0), table.concat(p.cards, ","))
    FG.Comm:SendWhisper(p.name, "HAND", payload)
end

function Games:BroadcastAllPrivatePokerHands()
    if not self:IsAuthority() or self.state.game ~= FG.GAMES.POKER or self.state.phase ~= FG.PHASE.PLAYING then return end
    for i = 1, #self.state.players do
        self:SendPrivatePokerHand(self.state.players[i])
    end
end

function Games:ResendPrivateHand(targetName)
    if not self:IsHost() or self.state.game ~= FG.GAMES.POKER or self.state.phase ~= FG.PHASE.PLAYING then return end
    local p = self:GetPlayerEntry(targetName)
    if p then self:SendPrivatePokerHand(p) end
end

function Games:OnReceivePrivateHand(sender, payload)
    if self.state.game ~= FG.GAMES.POKER or self.state.phase ~= FG.PHASE.PLAYING then return end
    if FG.simMode or self:IsHost() then return end
    if not self.state.host or not FG:SamePlayer(sender, self.state.host) then return end
    local parts = FG:Split(payload, ":")
    if #parts < 3 then return end
    local tid = tonumber(parts[1]) or 0
    local sid = tonumber(parts[2]) or 0
    if tid ~= self.state.tableId or sid ~= self.state.sessionId then return end
    local cards = FG:Split(parts[3], ",")
    if #cards < 2 then return end

    self._myPrivatePokerHand = { host = self.state.host, tableId = tid, sessionId = sid, cards = cards }
    local me = self:GetMyPlayerEntry()
    if me and self.state.sessionId == sid then
        me.cards = cards
        FG:FireCallback("STATE_UPDATED")
    end
end

function Games:StartPoker()
    self._deck = CreateShuffledDeck(1)
    self._pokerDiscards = {}
    local unit = self:GetPokerUnitCopper()
    self.state.poker = {
        street = "PREFLOP",
        board = {},
        currentBet = 0,
        streetRaises = 0,
        betStep = unit,
    }
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        p.streetBet = 0
        p.acted = false
        if p.role == "RAIL" then
            p.cards = {}
            p.status = "RAIL"
            p.resultText = "Rail: " .. FG:ShortName(p.backTarget or "?")
        else
            p.cards = { self:DrawPokerCard(), self:DrawPokerCard() }
            p.revealHand = false
            p.allIn = (p.name == self.state.host and self:GetHostLiquidityStatus().freeGold <= 0)
                or (p.name ~= self.state.host and p.bankCopper <= 0)
            p.status = "WAITING"
            p.resultText = p.allIn and "All-In" or "Waiting..."
        end
    end
    self:AdvancePokerTurn(0)
end

function Games:GetActivePokerPlayers()
    local list = {}
    for i = 1, #(self.state.players or {}) do
        local p = self.state.players[i]
        if p.role ~= "RAIL" and p.status ~= "FOLD" then
            table.insert(list, { p = p, idx = i })
        end
    end
    return list
end

function Games:AdvancePokerTurn(fromIdx)
    if self:IsCombatPaused() then return end
    local active = self:GetActivePokerPlayers()
    if #active <= 1 then
        self.state.turnIndex = 0
        self:SettlePokerHands(true)
        return
    end

    local able = 0
    for _, seat in ipairs(active) do
        if not seat.p.allIn then able = able + 1 end
    end
    local n = #self.state.players
    for step = 1, n do
        local candIdx = ((fromIdx + step - 1) % n) + 1
        local cp = self.state.players[candIdx]
        if cp.role ~= "RAIL" and cp.status ~= "FOLD" and not cp.allIn and not cp.acted
            and (able > 1 or cp.streetBet < self.state.poker.currentBet) then
            self:SetTurnIndex(candIdx)
            cp.status = "PLAYING"
            return
        end
    end

    self:AdvancePokerStreet()
end

function Games:AdvancePokerStreet()
    if self:IsCombatPaused() then return end
    local pk = self.state.poker
    if not pk then return end

    if pk.street == "PREFLOP" then
        pk.street = "FLOP"
        table.insert(pk.board, self:DrawPokerCard())
        table.insert(pk.board, self:DrawPokerCard())
        table.insert(pk.board, self:DrawPokerCard())
        FG:PlaySound("CARD")
    elseif pk.street == "FLOP" then
        pk.street = "TURN"
        table.insert(pk.board, self:DrawPokerCard())
        FG:PlaySound("CARD")
    elseif pk.street == "TURN" then
        pk.street = "RIVER"
        table.insert(pk.board, self:DrawPokerCard())
        FG:PlaySound("CARD")
    else
        pk.street = "SHOWDOWN"
        self.state.turnIndex = 0
        self:SettlePokerHands(false)
        return
    end

    pk.currentBet = 0
    pk.streetRaises = 0
    for _, p in ipairs(self.state.players) do
        p.streetBet = 0
        if p.role ~= "RAIL" and p.status ~= "FOLD" then
            p.acted = false
            p.status = "WAITING"
        end
    end
    self:AdvancePokerTurn(0)
end

function Games:SettlePokerHands(wonByFold)
    if self:IsCombatPaused() then return end
    local pk = self.state.poker or { board = {} }
    pk.street = "SHOWDOWN"
    local pot = self.state.potCopper

    if wonByFold then
        local active = self:GetActivePokerPlayers()
        local winner = active[1] and active[1].p
        local mainWinners = winner and { winner } or {}
        local winSet = {}
        if winner then winSet[winner.name] = true end
        local winNames, _, paidSeat, totalRake, railNote = self:SettleHoldemPools(mainWinners, winSet, pot, true, nil)
        local rakeNote = (totalRake > 0) and (" (Rake " .. FG:FormatMoneyPlain(totalRake) .. ")") or ""
        self:FinalizeRound(string.format("%s wins %s — everyone else folded!%s%s", winNames[1] or "?", FG:FormatMoneyPlain(paidSeat), rakeNote, railNote))
        return
    end

    local bestScore = -1
    local evals = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.role ~= "RAIL" and p.status ~= "FOLD" then
            p.revealHand = true
            local ev = self:EvaluateBestHoldemHand(p.cards, pk.board)
            evals[i] = ev
            if ev.score > bestScore then bestScore = ev.score end
        end
    end

    local winners = {}
    local winSet = {}
    for i = 1, #self.state.players do
        if evals[i] and evals[i].score == bestScore then
            table.insert(winners, self.state.players[i])
            winSet[self.state.players[i].name] = true
        end
    end

    local winNames, winLabel, paidSeat, totalRake, railNote = self:SettleHoldemPools(winners, winSet, pot, false, evals)
    local rakeNote = (totalRake > 0) and (" (Rake " .. FG:FormatMoneyPlain(totalRake) .. ")") or ""
    local headline = (#winners > 1)
        and string.format("SPLIT POT! %s tied with %s (%s%s).%s", table.concat(winNames, " & "), winLabel, FG:FormatMoneyPlain(paidSeat), rakeNote, railNote)
        or string.format("%s wins %s with %s%s!%s", winNames[1] or "?", FG:FormatMoneyPlain(paidSeat), winLabel, rakeNote, railNote)
    if #winNames > #winners then
        headline = "Pot winners: " .. table.concat(winNames, ", ") .. " (" .. FG:FormatMoneyPlain(paidSeat) .. " total)" .. rakeNote .. railNote
    end
    self:FinalizeRound(headline)
end

---------------------------------------------------------------------
-- Player Actions (Client -> Host, or Host Local)
---------------------------------------------------------------------
function Games:SendAction(action, targetName)
    if self:IsCombatPaused() then return end
    if not self:HasActiveSession() or self.state.phase ~= FG.PHASE.PLAYING then return end
    if action == "DOUBLE" and not self:IsHost() then
        -- Client-side trust boundary: track locally agreed double down
        self._localAgreedMaxCopper = (self.state.betCopper or 0) * 2
    end
    if self:IsAuthority() then
        self:HandlePlayerAction(targetName or FG:GetMyFullName(), action)
    else
        local st = self.state
        local fields = { st.sessionId }
        if (st.turnSeq or 0) > 0 then table.insert(fields, st.turnSeq) end
        table.insert(fields, action)
        FG.Comm:Send("ACT", table.concat(fields, "|"))
    end
end

function Games:HandlePlayerAction(sender, rawAction, forced)
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.PLAYING then return end

    local norm = FG:NormalizeName(sender)
    if not forced and not IsCurrentGroupPlayer(norm) then return end
    -- Local actions are unwrapped. Live Hold'em requires the current turn as well.
    local action = rawAction
    local actSid, stripped = tostring(rawAction or ""):match("^(%d+)|(.*)$")
    local turnSeq
    if actSid then
        if forced then return end
        if tonumber(actSid) ~= (self.state.sessionId or 0) then return end
        local wrappedAction
        turnSeq, wrappedAction = stripped:match("^(%d+)|(.*)$")
        if turnSeq then
            if tonumber(turnSeq) ~= self.state.turnSeq then return end
            action = wrappedAction
        else
            if not FG.simMode and self.state.game == FG.GAMES.POKER then return end
            action = stripped
        end
    end

    local p, idx = self:GetPlayerEntry(norm)
    if not p then return end
    if forced and (not p.paidBet or p.role == "RAIL" or p.status == "NEXT"
        or (action ~= "ROLL" and action ~= "STAND" and action ~= "CHECK" and action ~= "FOLD" and action ~= "SPIN")) then return end
    if turnSeq ~= nil or (not forced and not actSid and (FG.simMode or FG:IsMe(norm))) then
        self._turnSeqPeers[norm], p._legacyNoTurnSeq = true, nil
    end

    if self.state.game == FG.GAMES.BLACKJACK then
        if self.state.turnIndex ~= idx or p.status ~= "PLAYING" then return end

        if action == "HIT" then
            table.insert(p.cards, self:DrawCard())
            local total = self:ScoreBlackjackHand(p.cards)
            if total > 21 then
                p.status = "BUST"
                p.resultText = "BUST " .. total
                FG:PlaySound("LOSE")
                self:AdvanceBlackjackTurn()
            elseif total == 21 then
                p.status = "STAND"
                p.resultText = "21!"
                FG:PlaySound("WIN")
                self:AdvanceBlackjackTurn()
            else
                p.resultText = tostring(total)
                FG:PlaySound("CARD")
            end
        elseif action == "STAND" then
            local total = self:ScoreBlackjackHand(p.cards)
            p.status = "STAND"
            p.resultText = "Stand " .. total
            FG:PlaySound("STAND")
            self:AdvanceBlackjackTurn()
        elseif action == "DOUBLE" then
            if #p.cards ~= 2 or p.doubled then return end
            local extra = p.bet
            if p.name ~= self.state.host and FG.Trade:GetReservedCashoutCopper(p.name) > 0
                and self:GetAvailablePlayerBankCopper(p.name) < extra then return end
            p.doubled = true
            p.bet = p.bet + extra
            p.collectedCopper = (p.collectedCopper or 0) + extra
            -- Debit additional 1x stake straight from Table Bank (if insufficient, records negative Bank IOU cleanly!)
            if p.name ~= self.state.host then
                p.bankCopper = FG.Ledger:AdjustBank(p.name, -extra, "BET", self.state.sessionId, "Blackjack Double Down")
            end
            self:RecalcPot()
            table.insert(p.cards, self:DrawCard())
            local total = self:ScoreBlackjackHand(p.cards)
            if total > 21 then
                p.status = "BUST"
                p.resultText = "DBL BUST " .. total
                FG:PlaySound("LOSE")
            else
                p.status = "STAND"
                p.resultText = "DBL " .. total
                FG:PlaySound("CARD")
            end
            self:AdvanceBlackjackTurn()
        end

    elseif self.state.game == FG.GAMES.DICE then
        if action ~= "ROLL" or p.roll ~= nil then return end
        p.forcedRoll = forced or not FG.simMode
        self:ApplyDiceRoll(p, idx, math.random(1, 1000))
        return

    elseif self.state.game == FG.GAMES.DEATHROLL then
        if action ~= "ROLL" or self.state.turnIndex ~= idx then return end
        local maxR = math.max(1, self.state.deathrollMax or 1000)
        p.forcedRoll = forced or not FG.simMode
        self:ApplyDeathrollRoll(p, idx, math.random(1, maxR))
        return

    elseif self.state.game == FG.GAMES.SLOTS then
        if action ~= "SPIN" or self.state.turnIndex ~= idx or p.status ~= "PLAYING" then return end
        local r1 = SpinWeightedSlotSymbol()
        local r2 = SpinWeightedSlotSymbol()
        local r3 = SpinWeightedSlotSymbol()
        local mult, label = self:EvaluateSlots(r1, r2, r3)
        p.reels = { r1, r2, r3 }
        p.mult = mult
        p.status = "DONE"
        p.resultText = label
        self.state.turnIndex = 0

        local sid = self.state.sessionId
        local nextIdx = 0
        for j = idx + 1, #self.state.players do
            if self.state.players[j].role ~= "RAIL" and self.state.players[j].status == "WAITING" then
                nextIdx = j
                break
            end
        end
        self:SchedulePausableAfter("slots", 1.35, function()
            if not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING then return end
            if nextIdx > 0 then
                self:SetTurnIndex(nextIdx)
                self.state.players[nextIdx].status = "PLAYING"
                self.state.players[nextIdx].resultText = "Your Turn!"
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
                if FG.simMode then self:ScheduleSimBotTurn() end
            else
                self:CheckSlotsComplete()
                self:BroadcastState()
                FG:FireCallback("STATE_UPDATED")
            end
        end)

    elseif self.state.game == FG.GAMES.POKER then
        if p.allIn or self.state.turnIndex ~= idx or p.status ~= "PLAYING" then return end
        local pk = self.state.poker
        if not pk then return end
        local betStep = pk.betStep or self:GetPokerUnitCopper()
        local toCall = math.max(0, (pk.currentBet or 0) - (p.streetBet or 0))
        local isHostSelf = (p.name == self.state.host)
        local totalBank = isHostSelf and self:GetHostLiquidityStatus().freeGold or FG.Ledger:GetBankBalance(p.name)
        local reserved = (not isHostSelf and FG.Trade) and FG.Trade:GetReservedCashoutCopper(p.name) or 0
        local avail = totalBank - reserved

        local verb, rawAmt = tostring(action or ""):match("^(%u+):?(%d*)$")
        local customAdd = (rawAmt and rawAmt ~= "") and tonumber(rawAmt) or nil

        if verb == "FOLD" then
            p.status = "FOLD"
            p.acted = true
            p.resultText = "Folded"
            FG:PlaySound("STAND")
            self:AdvancePokerTurn(idx)
        elseif verb == "CHECK" then
            if toCall > 0 then return end
            p.status = "WAITING"
            p.acted = true
            p.resultText = "Check"
            FG:PlaySound("STAND")
            self:AdvancePokerTurn(idx)
        elseif verb == "CALL" then
            if toCall <= 0 then return end
            if isHostSelf and avail < toCall then FG:PrintError("Insufficient free gold to call.") return end
            if reserved > 0 and avail < toCall then
                if FG:IsMe(p.name) or self:IsHost() then
                    FG:PrintError("Finish or cancel the pending cash-out trade before calling.")
                end
                return
            end
            local pay = math.min(toCall, avail)
            if pay <= 0 then return end
            if not isHostSelf then
                p.bankCopper = FG.Ledger:AdjustBank(p.name, -pay, "BET", self.state.sessionId, "Hold'em Call")
            end
            p.streetBet = (p.streetBet or 0) + pay
            p.bet = (p.bet or 0) + pay
            p.collectedCopper = (p.collectedCopper or 0) + pay
            self:RecalcPot()
            p.status = "WAITING"
            p.acted = true
            p.allIn = (reserved <= 0) and (pay >= avail)
            p.resultText = p.allIn and ("All-In " .. FG:FormatMoneyPlain(pay)) or ("Call " .. FG:FormatMoneyPlain(pay))
            FG:PlaySound("COIN")
            self:AdvancePokerTurn(idx)
        elseif verb == "BET" or verb == "RAISE" then
            if (pk.streetRaises or 0) >= 2 then return end
            local maxAdd = math.max(0, avail - toCall)
            if maxAdd <= 0 and reserved <= 0 then return end
            local addAmt = customAdd or betStep
            addAmt = math.floor(addAmt)
            if isHostSelf and addAmt > maxAdd then FG:PrintError("Insufficient free gold to raise.") return end
            if addAmt > maxAdd then addAmt = maxAdd end
            -- Enforce min raise = betStep unless going all-in with remaining stack
            if addAmt < betStep and addAmt < maxAdd then
                addAmt = math.min(betStep, maxAdd)
            end
            if reserved > 0 and (maxAdd < betStep or (customAdd and customAdd > maxAdd) or (toCall + addAmt >= avail)) then
                FG:PrintError("Finish or cancel the pending cash-out trade before betting or raising.")
                return
            end
            if addAmt <= 0 then return end

            local newBet = (pk.currentBet or 0) + addAmt
            local needed = newBet - (p.streetBet or 0)
            if needed <= 0 or avail < needed then return end
            p.allIn = (reserved <= 0) and (needed >= avail)

            if not isHostSelf then
                p.bankCopper = FG.Ledger:AdjustBank(p.name, -needed, "BET", self.state.sessionId, (toCall == 0) and "Hold'em Bet" or "Hold'em Raise")
            end
            p.streetBet = newBet
            p.bet = (p.bet or 0) + needed
            p.collectedCopper = (p.collectedCopper or 0) + needed
            pk.currentBet = newBet
            pk.streetRaises = (pk.streetRaises or 0) + 1
            self:RecalcPot()

            -- Everyone else still in the hand must respond to the bet/raise!
            for j = 1, #self.state.players do
                local op = self.state.players[j]
                if j ~= idx and op.role ~= "RAIL" and op.status ~= "FOLD" and not op.allIn then
                    op.acted = false
                end
            end
            p.status = "WAITING"
            p.acted = true
            if p.allIn then
                p.resultText = "All-In " .. FG:FormatMoneyPlain(newBet)
            else
                p.resultText = ((toCall == 0) and "Bet " or "Raise ") .. FG:FormatMoneyPlain(newBet)
            end
            FG:PlaySound("COIN")
            self:AdvancePokerTurn(idx)
        else
            return
        end
    end

    self:BroadcastState()
    FG:FireCallback("STATE_UPDATED")
    if self.state.game == FG.GAMES.SLOTS and action == "SPIN" then
        FG:FireCallback("SLOTS_SPUN", p.name)
    end
    if FG.simMode and self.state.phase == FG.PHASE.PLAYING then
        self:ScheduleSimBotTurn()
    end
end

-- Automated AI turns for simulated bots when running Solo Simulator Mode (/gmate sim)
function Games:ScheduleSimBotTurn(minDelay)
    if not FG.simMode or not self:IsAuthority() or self.state.phase ~= FG.PHASE.PLAYING then return end
    if self._simPending then return end

    local cur = self:GetCurrentTurnPlayer()
    local unrolledBots = 0
    if self.state.game == FG.GAMES.DICE then
        for i = 1, #self.state.players do
            local cand = self.state.players[i]
            if FG:IsSimBot(cand.name) and cand.roll == nil then
                unrolledBots = unrolledBots + 1
                if not cur then cur = cand end
            end
        end
    end
    if not cur or not FG:IsSimBot(cur.name) then return end

    local sid = self.state.sessionId
    self._simPending = true
    local delay = (self.state.game == FG.GAMES.BLACKJACK) and 0.85 or 0.55
    if self.state.game == FG.GAMES.DICE then
        -- Let 4-man throws finish their full 0.77s 3D animation cleanly; keep 10/20/40-man raids brisk one-by-one!
        if unrolledBots <= 4 then
            delay = 0.92
        elseif unrolledBots <= 12 then
            delay = 0.28
        else
            delay = 0.16
        end
    end
    if minDelay and minDelay > delay then delay = minDelay end
    self:SchedulePausableAfter("sim_turn", delay, function()
        self._simPending = false
        if not FG.simMode or not self:IsAuthority() or not self.state or self.state.sessionId ~= sid or self.state.phase ~= FG.PHASE.PLAYING then
            return
        end
        if self.state.game == FG.GAMES.DICE then
            for i = 1, #self.state.players do
                if self.state.phase ~= FG.PHASE.PLAYING then break end
                local cand = self.state.players[i]
                if FG:IsSimBot(cand.name) and cand.roll == nil then
                    self:HandlePlayerAction(cand.name, "ROLL")
                    break
                end
            end
            return
        end
        local active = self:GetCurrentTurnPlayer()
        if not active or not FG:IsSimBot(active.name) then return end

        if self.state.game == FG.GAMES.BLACKJACK then
            local tot = self:ScoreBlackjackHand(active.cards or {})
            self:HandlePlayerAction(active.name, (tot < 17) and "HIT" or "STAND")
        elseif self.state.game == FG.GAMES.POKER then
            local step = (self.state.poker and self.state.poker.betStep) or self:GetPokerUnitCopper()
            local act = ChooseSimHoldemAction(active, self.state.poker, step)
            self:HandlePlayerAction(active.name, act)
        elseif self.state.game == FG.GAMES.DEATHROLL then
            self:HandlePlayerAction(active.name, "ROLL")
        elseif self.state.game == FG.GAMES.SLOTS then
            self:HandlePlayerAction(active.name, "SPIN")
        end
    end)
end

-- Host helper to force-advance an AFK player so a game never stalls
function Games:HostForceTurn()
    if self:IsCombatPaused() then return end
    if not self:IsAuthority() or self.state.phase ~= FG.PHASE.PLAYING then return end
    if self.state.game == FG.GAMES.DICE then
        for i = 1, #self.state.players do
            local p = self.state.players[i]
            if p.roll == nil and p.paidBet and p.role ~= "RAIL" and p.status ~= "NEXT" then
                self:HandlePlayerAction(p.name, "ROLL", true)
                return
            end
        end
        return
    end
    local cur = self:GetCurrentTurnPlayer()
    if not cur then return end
    if self.state.game == FG.GAMES.BLACKJACK then
        self:HandlePlayerAction(cur.name, "STAND", true)
    elseif self.state.game == FG.GAMES.POKER then
        local toCall = math.max(0, (self.state.poker and self.state.poker.currentBet or 0) - (cur.streetBet or 0))
        self:HandlePlayerAction(cur.name, (toCall == 0) and "CHECK" or "FOLD", true)
    elseif self.state.game == FG.GAMES.DEATHROLL then
        self:HandlePlayerAction(cur.name, "ROLL", true)
    elseif self.state.game == FG.GAMES.SLOTS then
        self:HandlePlayerAction(cur.name, "SPIN", true)
    end
end

---------------------------------------------------------------------
-- Round Settlement (Auto-Credits Table Bank!) & Compact Chat Summary
---------------------------------------------------------------------
function Games:FinalizeRound(headline)
    if self:IsCombatPaused() or self.state.phase ~= FG.PHASE.PLAYING then return end
    self:CancelPausableTimer("sim_turn")
    self._simPending = false
    self.state.phase = FG.PHASE.PAYOUT
    self.state.finishBanner = headline or "Round Complete!"

    local info = FG.GAME_INFO[self.state.game]
    local gameShort = (info and info.short) or self.state.game

    -- Log optional PvP rake to Host's Financial Journal
    if (self.state.rakeCopper or 0) > 0 then
        FG.Ledger:LogJournal("RAKE", self.state.host, self.state.rakeCopper, self.state.sessionId, gameShort .. " host rake (" .. (self.state.pvpRakePct or 0) .. "%)")
    end

    local payoutParts = {}
    for i = 1, #self.state.players do
        local p = self.state.players[i]
        if p.forcedRoll then p.resultText = "Host roll · " .. p.resultText end
        local totalReturn = math.max(0, (p.collectedCopper or 0) + (p.net or 0))

        p.nextVote = ""
        if p.name == self.state.host then
            p.payout = totalReturn
            p.owesHost = 0
            p.payoutPaid = true
            p.bankCopper = self:GetHostBankrollCopper()
        else
            p.payout = totalReturn
            p.owesHost = 0
            p.payoutPaid = true -- Credited immediately to Table Bank chip stack!
            if totalReturn > 0 then
                p.bankCopper = FG.Ledger:AdjustBank(p.name, totalReturn, "WIN", self.state.sessionId, gameShort .. ": " .. (p.resultText or "Return"))
            else
                p.bankCopper = FG.Ledger:GetBankBalance(p.name)
            end
        end

        if (p.net or 0) > 0 then
            table.insert(payoutParts, string.format("%s +%s", FG:ShortName(p.name), FG:FormatMoneyPlain(p.net)))
        end

    end

    self:PersistActiveSession()
    self:RecordRoundToLedgerIfNeeded()

    -- Automatically bring back anyone who sat out or deposited mid-round so everyone is prompted to place bets!
    local rejoinMap = {}
    if self._sittingOutNext then
        for nm, meta in pairs(self._sittingOutNext) do rejoinMap[nm] = meta end
        self._sittingOutNext = nil
    end
    if self._pendingRejoin then
        for nm in pairs(self._pendingRejoin) do
            if not rejoinMap[nm] then rejoinMap[nm] = { role = "RAIL" } end
        end
        self._pendingRejoin = nil
    end
    local rejoinedAny = false
    for nm, meta in pairs(rejoinMap) do
        if not self:GetPlayerEntry(nm) then
            local rp = self:AddPlayerInternal(nm)
            if rp then
                rp.nextVote = ""
                rp.status = "NEXT"
                rp.resultText = "Place bet"
                rp.payoutPaid = true
                if self:SupportsRailBetting(self.state.game) and meta and meta.role == "RAIL" then
                    rp.role = "RAIL"
                end
                local pref = (self._pendingRailTarget and self._pendingRailTarget[nm]) or (meta and meta.backTarget)
                if pref and pref ~= "" and rp.role == "RAIL" then
                    local qt = self:GetPlayerEntry(pref)
                    if qt and qt.role ~= "RAIL" then rp.backTarget = qt.name end
                end
                if self._pendingRailTarget then self._pendingRailTarget[nm] = nil end
                for k = #(self.state.spectators or {}), 1, -1 do
                    if self.state.spectators[k] == nm then table.remove(self.state.spectators, k) end
                end
                rejoinedAny = true
            end
        end
    end
    if rejoinedAny then
        self:NormalizeSeatAndRailRoles(false)
        self:RefreshPlayerBanks()
    end
    self:RecalcPot()

    local compactLine = string.format("[Gamble Mate] %s: %s", gameShort, headline or "Complete")
    if #payoutParts > 0 then
        compactLine = compactLine .. " | Winners: " .. table.concat(payoutParts, ", ")
    end
    self.state.summaryLines = { compactLine }

    FG.Comm:SendGroupChat(self.state.summaryLines)

    local meEntry = self:GetMyPlayerEntry()
    if meEntry then
        if (meEntry.mult or 0) >= 3 or (meEntry.resultText and meEntry.resultText:find("BLACKJACK", 1, true)) then
            FG:PlaySound("JACKPOT")
        elseif (meEntry.net or 0) > 0 then
            FG:PlaySound("WIN")
        elseif (meEntry.net or 0) < 0 then
            FG:PlaySound("LOSE")
        else
            FG:PlaySound("STAND")
        end
    elseif self:IsHost() then
        local hNet = (info and info.houseGame) and self:GetHouseNetCopper() or (self.state.rakeCopper or 0)
        if hNet > 0 then
            FG:PlaySound("WIN")
        elseif hNet < 0 then
            FG:PlaySound("LOSE")
        else
            FG:PlaySound("STAND")
        end
    end

    FG:FireCallback("ROUND_SETTLED", self.state)
end

function Games:AnnounceSummary()
    if not self.state or not self.state.summaryLines or #self.state.summaryLines == 0 then
        if self.state and self.state.phase == FG.PHASE.LOBBY then
            local info = FG.GAME_INFO[self.state.game]
            local ready = self:GetReadyPlayers()
            local msg = string.format("[Gamble Mate] %s Lobby (%s bet) — %d bets locked.",
                info and info.short or self.state.game,
                FG:FormatMoneyPlain(self.state.betCopper),
                #ready
            )
            FG.Comm:SendGroupChat(msg, true)
        else
            FG:PrintError("No round summary to post yet.")
        end
        return
    end
    FG.Comm:SendGroupChat(self.state.summaryLines, true)
end

function Games:RecordRoundToLedgerIfNeeded()
    if not FG.Ledger then return end
    if self.state.phase ~= FG.PHASE.PAYOUT then return end
    if not self.state.sessionId or self.state.sessionId == 0 then return end
    if FG.Ledger:HasRecordedSession(self.state.sessionId, self.state.host, self.state.tableId) then return end

    self.state.ledgerRecorded = true
    local settled = {}
    for key, value in pairs(self.state) do settled[key] = value end
    settled.players = {}
    for _, p in ipairs(self.state.players) do
        if p.status ~= "NEXT" then table.insert(settled.players, p) end
    end
    FG.Ledger:RecordSettledSession(settled)
end

---------------------------------------------------------------------
-- Compact Privacy-Safe State Serialization (Host -> Group)
-- Strips Blackjack hole card until reveal & strips all Poker hands until Showdown!
---------------------------------------------------------------------
local function RaceWireResults(games, st)
    local results = {}
    if st.game ~= FG.GAMES.RACE or not st.race
        or (st.phase ~= FG.PHASE.PLAYING and st.phase ~= FG.PHASE.PAYOUT) then return results end

    local seats, mounts = {}, {}
    for _, p in ipairs(st.players) do
        if p.role ~= "RAIL" and p.status ~= "NEXT" then
            seats[#seats + 1] = p
            mounts[p.name] = p.mountName and p.mountName ~= "" and p.mountName or games:GetRaceMount(p.mountId).name
        end
    end
    local places = st.phase == FG.PHASE.PAYOUT and RacePlaces(st.race, seats) or {}
    local winner = seats[st.race.winnerIdx or 1]
    for _, p in ipairs(st.players) do
        if p.role == "RAIL" then
            local mount = mounts[p.backTarget] or FG:ShortName(p.backTarget or "?")
            if st.phase == FG.PHASE.PLAYING and p.status == "RAIL" then
                results[p.name] = "Backing " .. mount
            elseif st.phase == FG.PHASE.PAYOUT then
                if p.status == "DONE" and winner and p.backTarget == winner.name then
                    results[p.name] = "WON! Backed " .. mount
                elseif p.status == "OUT" then
                    results[p.name] = "Backed " .. mount
                end
            end
        elseif mounts[p.name] then
            if st.phase == FG.PHASE.PLAYING and p.status == "PLAYING" then
                results[p.name] = "Racing " .. mounts[p.name]
            elseif p == winner and p.status == "DONE" then
                results[p.name] = "1st! " .. mounts[p.name]
            elseif p.status == "OUT" and places[p.name] then
                results[p.name] = RaceOrdinal(places[p.name]) .. " (" .. mounts[p.name] .. ")"
            end
        end
    end
    return results
end

function Games:SerializeState()
    local s = self.state
    local battleStr = ""
    if s.battle and s.battle.steps then
        local stepParts = {}
        for i = 1, #s.battle.steps do
            local st = s.battle.steps[i]
            table.insert(stepParts, string.format("%d-%d-%d-%d-%d-%d", st.attacker, st.dmg, st.crit, st.hp1, st.hp2, st.ab or 1))
        end
        battleStr = string.format("%d,%d,%s", s.battle.matchupId or 1, s.battle.winnerSide or 1, table.concat(stepParts, "~"))
    end

    local specParts = {}
    for i = 1, #(s.spectators or {}) do
        table.insert(specParts, FG:EscapeField(s.spectators[i]))
    end

    -- Wire secrecy: NEVER broadcast unrevealed Blackjack hole card!
    local wireDealerCards = {}
    if s.dealer and s.dealer.cards then
        for i = 1, #s.dealer.cards do
            if i == 2 and not s.dealer.revealHole then
                wireDealerCards[i] = "??"
            else
                wireDealerCards[i] = s.dealer.cards[i]
            end
        end
    end

    local raceStr = ""
    if s.race and s.race.racers then
        local rParts = {}
        for i = 1, #s.race.racers do
            local r = s.race.racers[i]
            local pNums = {}
            for k = 1, #(r.path or {}) do pNums[k] = tostring(r.path[k]) end
            local eNums = {}
            for k = 1, #(r.events or {}) do eNums[k] = tostring(r.events[k]) end
            table.insert(rParts, table.concat(pNums, "-") .. "@" .. table.concat(eNums, ""))
        end
        raceStr = string.format("%d,%d,%s", s.race.winnerIdx or 1, s.race.totalTicks or 0, table.concat(rParts, "~"))
    end

    local header = {
        tostring(s.tableId or 0),
        tostring(s.sessionId or 0),
        tostring(s.rev or 0),
        FG:EscapeField(s.host or ""),
        tostring(s.game or FG.GAMES.BLACKJACK),
        tostring(s.phase or FG.PHASE.IDLE),
        tostring(s.betCopper or 0),
        tostring(s.turnIndex or 0),
        tostring(s.deathrollMax or 1000),
        tostring(s.potCopper or 0),
        (s.dealer and s.dealer.revealHole) and "1" or "0",
        table.concat(wireDealerCards, ","),
        s.deathrollLast and (FG:EscapeField(s.deathrollLast.player) .. "," .. tostring(s.deathrollLast.roll) .. "," .. tostring(s.deathrollLast.max)) or "",
        tostring(s.battleMatchup or 1),
        battleStr,
        table.concat(specParts, ","),
        FG:EscapeField(s.finishBanner or ""),
        tostring(s.bjRules or "CASINO"),
        tostring(s.deathrollStartCfg or 0),
        tostring(s.deathrollMode or "ELIM"),
        tostring(s.pokerMaxDiscard or 3),
        s.pokerHostPlays and "1" or "0",
        tostring(s.pvpRakePct or 0),
        tostring(s.rakeCopper or 0),
        s.poker and table.concat({ s.poker.street or "PREFLOP", tostring(s.poker.currentBet or 0),
            tostring(s.poker.streetRaises or 0), table.concat(s.poker.board or {}, "~"),
            tostring(s.poker.betStep or self:GetPokerUnitCopper()) }, ",") or "",
        tostring(s.pokerStakePct or 10),
        raceStr,
        s.tug and string.format("%s,%d,%.1f,%d,%d,%d,%s,%d,%d",
            s.tug.phase or "DONE",
            s.tug.winnerSide or 0,
            s.tug.ropePos or 0,
            s.tug.p1 or 0,
            s.tug.p2 or 0,
            s.tug.countdown or 0,
            FG:EscapeField(s.tug.mvpName or ""),
            s.tug.mvpPulls or 0,
            s.tug.teamSize or 1) or "",
        s.paused and "1" or "0",
        FG:EscapeField(s.pausedBy or ""),
        tostring(s.termsRev or 0),
        tostring(s.turnSeq or 0),
        tostring(s.protoVer or 2),
    }

    local rows = {}
    local isRace = s.game == FG.GAMES.RACE
    local playerIdx = {}
    for i, p in ipairs(s.players) do playerIdx[p.name] = i end
    local function PackTarget(target)
        local idx = playerIdx[target]
        return idx and ("#" .. idx) or FG:EscapeField(target or "")
    end
    for i = 1, #s.players do
        local p = s.players[i]
        local wireCards = p.cards or {}
        if s.game == FG.GAMES.POKER and #wireCards > 0 and not
            (s.phase == FG.PHASE.PAYOUT and s.poker and s.poker.street == "SHOWDOWN"
                and p.revealHand and p.status ~= "FOLD" and p.role ~= "RAIL") then
            wireCards = { "??", "??" }
        end
        rows[i] = {
            FG:EscapeField(p.name),
            tostring(p.bet or 0),
            tostring(p.bankCopper or 0),
            tostring(p.collectedCopper or 0),
            p.paidBet and "1" or "0",
            tostring(p.payout or 0),
            tostring(p.net or 0),
            FG:EscapeField(p.status or ""),
            FG:EscapeField(p.resultText or ""),
            table.concat(wireCards, ","),
            p.roll and tostring(p.roll) or "",
            table.concat(p.reels or {}, ","),
            tostring(p.mult or 0),
            p.doubled and "1" or "0",
            tostring(p.side or 1),
            FG:EscapeField(p.nextVote or ""),
            tostring(p.streetBet or 0),
            isRace and tostring(p.mountId or 1) or "",
            isRace and p.role ~= "RAIL" and FG:EscapeField(p.mountName or "") or "",
            (p.role == "RAIL") and "R" or "",
            FG:EscapeField(p.backTarget or ""),
            FG:EscapeField(p.nextBackTarget or ""),
            p.allIn and "1" or "",
            p.forcedRoll and "1" or "",
            (p.wagerRev or 0) > 0 and tostring(p.wagerRev) or "",
        }
    end

    -- Note: summaryLines omitted from wire STATE to keep packets small & throttle-safe!
    local function Pack()
        local pChunks = {}
        for i, fields in ipairs(rows) do pChunks[i] = table.concat(fields, ":") end
        return table.concat(header, ":") .. "|" .. table.concat(pChunks, ";")
    end
    local serialized = Pack()
    local maxBytes = FG.Comm:GetMaxPayloadBytes()
    if #serialized > maxBytes or #s.players > 12 then
        local raceResults = isRace and RaceWireResults(self, s) or nil
        for i, p in ipairs(s.players) do
            rows[i][21] = PackTarget(p.backTarget)
            rows[i][22] = PackTarget(p.nextBackTarget)
            if raceResults and p.resultText == raceResults[p.name] then rows[i][9] = "" end
        end
        serialized = Pack()
    end
    if #serialized > maxBytes then
        header[17] = ""
        for _, fields in ipairs(rows) do fields[9] = "" end
        serialized = Pack()
    end
    if #serialized > maxBytes then
        for _, fields in ipairs(rows) do fields[22] = "" end
        serialized = Pack()
    end
    return serialized
end

function Games:DeserializeState(payload)
    local top = FG:Split(payload, "|")
    if #top < 2 then return nil end
    local h = FG:Split(top[1], ":")
    if #h < 12 then return nil end

    local st = self:CreateEmptyState()
    st.tableId = tonumber(h[1]) or 0
    st.sessionId = tonumber(h[2]) or 0
    st.rev = tonumber(h[3]) or 0
    st.host = FG:UnescapeField(h[4])
    if st.host == "" then st.host = nil end
    st.game = h[5]
    st.phase = h[6]
    st.betCopper = tonumber(h[7]) or 100000
    st.turnIndex = tonumber(h[8]) or 0
    st.deathrollMax = tonumber(h[9]) or 1000
    st.potCopper = tonumber(h[10]) or 0
    st.dealer = {
        revealHole = (h[11] == "1"),
        cards = (h[12] and h[12] ~= "") and FG:Split(h[12], ",") or {},
    }
    if h[13] and h[13] ~= "" then
        local dl = FG:Split(h[13], ",")
        if #dl >= 3 then
            st.deathrollLast = {
                player = FG:UnescapeField(dl[1]),
                roll = tonumber(dl[2]) or 0,
                max = tonumber(dl[3]) or 1000,
            }
        end
    end
    st.battleMatchup = tonumber(h[14]) or 1
    if h[15] and h[15] ~= "" then
        local bf = FG:Split(h[15], ",")
        if #bf >= 3 then
            local steps = {}
            local rawSteps = FG:Split(bf[3], "~")
            for i = 1, #rawSteps do
                local a, d, c, h1, h2, ab = rawSteps[i]:match("^(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)$")
                if not a then
                    a, d, c, h1, h2 = rawSteps[i]:match("^(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)$")
                end
                if a then
                    table.insert(steps, {
                        attacker = tonumber(a), dmg = tonumber(d), crit = tonumber(c),
                        hp1 = tonumber(h1), hp2 = tonumber(h2), ab = tonumber(ab) or 1,
                    })
                end
            end
            st.battle = { matchupId = tonumber(bf[1]) or st.battleMatchup, winnerSide = tonumber(bf[2]) or 1, steps = steps }
        end
    end
    st.spectators = {}
    if h[16] and h[16] ~= "" then
        local spRaw = FG:Split(h[16], ",")
        for i = 1, #spRaw do
            local nm = FG:UnescapeField(spRaw[i])
            if nm ~= "" then table.insert(st.spectators, nm) end
        end
    end
    st.finishBanner = FG:UnescapeField(h[17] or "")
    st.bjRules = (h[18] and h[18] ~= "") and h[18] or "CASINO"
    st.deathrollStartCfg = tonumber(h[19]) or 0
    st.deathrollMode = (h[20] and h[20] ~= "") and h[20] or "ELIM"
    st.pokerMaxDiscard = tonumber(h[21]) or 3
    st.pokerHostPlays = (h[22] == "1")
    st.pvpRakePct = tonumber(h[23]) or 0
    st.rakeCopper = tonumber(h[24]) or 0
    st.pokerStakePct = tonumber(h[26]) or 10
    if h[25] and h[25] ~= "" then
        local pkf = FG:Split(h[25], ",")
        local step = tonumber(pkf[5])
        st.poker = {
            street = pkf[1] or "PREFLOP",
            currentBet = tonumber(pkf[2]) or 0,
            streetRaises = tonumber(pkf[3]) or 0,
            betStep = (step and step > 0) and step or self:GetPokerUnitCopper(st.betCopper, st.pokerStakePct),
            board = (pkf[4] and pkf[4] ~= "") and FG:Split(pkf[4], "~") or {},
        }
    end
    if h[27] and h[27] ~= "" then
        local rcf = FG:Split(h[27], ",")
        if #rcf >= 3 then
            local racers = {}
            local rChunks = FG:Split(rcf[3], "~")
            for i = 1, #rChunks do
                local parts = FG:Split(rChunks[i], "@")
                local pRaw = (parts[1] and parts[1] ~= "") and FG:Split(parts[1], "-") or {}
                local pth = {}
                for k = 1, #pRaw do pth[k] = tonumber(pRaw[k]) or 0 end
                local evs = {}
                local evStr = parts[2] or ""
                for k = 1, #evStr do evs[k] = tonumber(string.sub(evStr, k, k)) or 0 end
                table.insert(racers, { path = pth, events = evs })
            end
            st.race = {
                winnerIdx = tonumber(rcf[1]) or 1,
                totalTicks = tonumber(rcf[2]) or (#racers > 0 and #(racers[1].path or {}) or 0),
                racers = racers,
            }
        end
    end
    if h[28] and h[28] ~= "" then
        local tgf = FG:Split(h[28], ",")
        if #tgf >= 5 then
            st.tug = {
                phase = tgf[1] or "DONE",
                winnerSide = tonumber(tgf[2]) or 0,
                ropePos = tonumber(tgf[3]) or 0,
                p1 = tonumber(tgf[4]) or 0,
                p2 = tonumber(tgf[5]) or 0,
                countdown = tonumber(tgf[6]) or 0,
                mvpName = FG:UnescapeField(tgf[7] or ""),
                mvpPulls = tonumber(tgf[8]) or 0,
                teamSize = tonumber(tgf[9]) or 1,
                maxTime = 20,
            }
        end
    end
    st.paused = (h[29] == "1")
    st.pausedBy = FG:UnescapeField(h[30] or "")
    st.termsRev = tonumber(h[31]) or 0
    st.turnSeq = tonumber(h[32]) or 0
    st.protoVer = tonumber(h[33]) or 1

    st.players = {}
    if top[2] and top[2] ~= "" then
        local pRows = FG:Split(top[2], ";")
        for i = 1, #pRows do
            local pf = FG:Split(pRows[i], ":")
            if #pf >= 13 then
                local reelsRaw = (pf[12] ~= "") and FG:Split(pf[12], ",") or {}
                local reelsNum = {}
                for r = 1, #reelsRaw do reelsNum[r] = tonumber(reelsRaw[r]) or 1 end
                local cards = (pf[10] ~= "") and FG:Split(pf[10], ",") or {}
                local mountId = tonumber(pf[18]) or (((i - 1) % #self.RACE_MOUNTS) + 1)
                local mountName = FG:UnescapeField(pf[19] or "")
                if st.game == FG.GAMES.RACE and mountName ~= "" then
                    mountName = self:SanitizeMountName(mountName, mountId)
                end
                table.insert(st.players, {
                    name = FG:UnescapeField(pf[1]),
                    bet = tonumber(pf[2]) or 0,
                    bankCopper = tonumber(pf[3]) or 0,
                    collectedCopper = tonumber(pf[4]) or 0,
                    paidBet = (pf[5] == "1"),
                    payout = tonumber(pf[6]) or 0,
                    owesHost = 0,
                    net = tonumber(pf[7]) or 0,
                    payoutPaid = true,
                    status = FG:UnescapeField(pf[8]),
                    resultText = FG:UnescapeField(pf[9]),
                    cards = cards,
                    revealHand = st.game == FG.GAMES.POKER and st.phase == FG.PHASE.PAYOUT
                        and st.poker ~= nil and st.poker.street == "SHOWDOWN" and #cards == 2
                        and cards[1] ~= "??" and cards[2] ~= "??",
                    roll = (pf[11] ~= "") and tonumber(pf[11]) or nil,
                    reels = reelsNum,
                    mult = tonumber(pf[13]) or 0,
                    doubled = (pf[14] == "1"),
                    side = tonumber(pf[15]) or 1,
                    nextVote = FG:UnescapeField(pf[16] or ""),
                    voteRev = st.termsRev,
                    streetBet = tonumber(pf[17]) or 0,
                    mountId = mountId,
                    mountName = mountName,
                    role = (pf[20] == "R") and "RAIL" or "SEAT",
                    backTarget = FG:UnescapeField(pf[21] or ""),
                    nextBackTarget = FG:UnescapeField(pf[22] or ""),
                    allIn = pf[23] == "1",
                    forcedRoll = pf[24] == "1",
                    wagerRev = tonumber(pf[25]) or 0,
                })
            end
        end
    end

    local function UnpackTarget(target)
        local idx = tonumber(target:match("^#(%d+)$"))
        local p = st.players[idx]
        return p and p.name or target
    end
    for _, p in ipairs(st.players) do
        p.backTarget = UnpackTarget(p.backTarget)
        p.nextBackTarget = UnpackTarget(p.nextBackTarget)
        st.playerWagerRev[p.name] = p.wagerRev
    end

    if st.protoVer >= 2 and st.game == FG.GAMES.RACE then
        local raceResults = RaceWireResults(self, st)
        for _, p in ipairs(st.players) do
            if p.resultText == "" and raceResults[p.name] then p.resultText = raceResults[p.name] end
        end
    end
    return st
end

function Games:BroadcastState()
    if self:IsAuthority() then self:SyncLobbyTerms() end
    if not self:IsHost() then return end
    self.state.rev = (self.state.rev or 0) + 1
    self:PersistActiveSession()
    FG.Comm:Send("STATE", self:SerializeState())
end

function Games:OnReceiveState(sender, payload)
    if FG.simMode then return end
    if FG:IsMe(sender) then return end
    -- A real Host NEVER lets another group member overwrite its active table!
    if self:IsHost() and self:HasActiveSession() then return end

    local newState = self:DeserializeState(payload)
    if not newState or not newState.host then return end
    if not FG:SamePlayer(sender, newState.host) then return end
    if not FG:IsActiveGame(newState.game) then return end

    local db = FG:GetCharDB()
    db.latestHostTable = db.latestHostTable or {}
    local key = newState.host:lower()
    local latest = db.latestHostTable[key]
    if latest and (newState.tableId < latest.id or
        (newState.tableId == latest.id and latest.closed)) then return end
    -- Table authority & monotonic revision check:
    if self:HasActiveSession() and self.state.host then
        if not FG:SamePlayer(self.state.host, newState.host) then
            -- Refuse hijack while our pinned host is still in the group!
            if FG:IsPlayerInGroup(self.state.host) then
                return
            end
        elseif self.state.tableId == newState.tableId and (newState.rev or 0) <= (self._lastAcceptedRev or 0) then
            return -- Ignore stale/out-of-order snapshot!
        end
    end

    local prevPhase = self.state and self.state.phase
    local prevSessionId = self.state and self.state.sessionId
    local prevTableId = self.state and self.state.tableId
    local prevHost = self.state and self.state.host
    local sameRound = prevSessionId == newState.sessionId and prevTableId == newState.tableId
        and prevHost ~= nil and FG:SamePlayer(prevHost, newState.host)
    local prevBet = self.state and self.state.betCopper
    local prevReels = {}
    local prevRolls = {}
    local prevDrLast = self.state and self.state.deathrollLast and (self.state.deathrollLast.player .. ":" .. tostring(self.state.deathrollLast.roll)) or ""
    if self.state then
        for i = 1, #(self.state.players or {}) do
            local p = self.state.players[i]
            prevReels[p.name] = #(p.reels or {})
            prevRolls[p.name] = p.roll
        end
    end

    db.latestHostTable[key] = { id = newState.tableId }
    local enteringPlay = prevPhase ~= FG.PHASE.PLAYING or not sameRound
    if newState.phase ~= FG.PHASE.PLAYING or not sameRound then self._myPrivatePokerHand = nil end
    self._lastAcceptedRev = newState.rev or 0
    self.state = newState

    -- Alert players immediately whenever the Host raises or lowers the table buy-in!
    if newState.phase == FG.PHASE.PLAYING then
        self._betChangedNotice = nil
    elseif prevTableId and prevTableId > 0 and prevTableId == newState.tableId
        and prevBet and prevBet > 0 and (newState.betCopper or 0) ~= prevBet then
        local dir = ((newState.betCopper or 0) > prevBet) and "raised" or "lowered"
        self._betChangedNotice = {
            from = prevBet,
            to   = newState.betCopper,
            dir  = dir,
            sid  = newState.sessionId or 0,
        }
        FG:PlaySound("START")
        FG:Print(string.format(
            "%sSTAKES CHANGED!|r %s %s the buy-in from %s to %s. Click Continue to accept, Deposit to top up, or Cash Out!",
            FG.COLORS.ORANGE, FG:ShortName(newState.host), dir, FG:FormatMoney(prevBet), FG:FormatMoney(newState.betCopper)
        ))
    end

    -- Re-attach locally received private Poker cards during PLAYING!
    if newState.game == FG.GAMES.POKER and newState.phase == FG.PHASE.PLAYING and self._myPrivatePokerHand then
        if FG:SamePlayer(self._myPrivatePokerHand.host, newState.host)
            and self._myPrivatePokerHand.tableId == newState.tableId and self._myPrivatePokerHand.sessionId == newState.sessionId then
            local me = self:GetMyPlayerEntry()
            if me then me.cards = self._myPrivatePokerHand.cards end
        end
    end

    if newState.game == FG.GAMES.SLOTS then
        for i = 1, #newState.players do
            local p = newState.players[i]
            if #(p.reels or {}) == 3 and (prevReels[p.name] or 0) < 3 then
                FG:FireCallback("SLOTS_SPUN", p.name)
            end
        end
    elseif newState.game == FG.GAMES.DICE then
        for i = 1, #newState.players do
            local p = newState.players[i]
            if p.roll and prevRolls[p.name] ~= p.roll then
                FG:FireCallback("DICE_ROLLED", p.name, p.roll, 1000)
            end
        end
    elseif newState.game == FG.GAMES.DEATHROLL and newState.deathrollLast then
        local curDrKey = newState.deathrollLast.player .. ":" .. tostring(newState.deathrollLast.roll)
        if curDrKey ~= prevDrLast then
            FG:FireCallback("DICE_ROLLED", newState.deathrollLast.player, newState.deathrollLast.roll, newState.deathrollLast.max)
        end
    elseif newState.game == FG.GAMES.BATTLE and newState.phase == FG.PHASE.PLAYING and newState.battle and enteringPlay then
        FG:FireCallback("BATTLE_STARTED", newState.battle)
    elseif newState.game == FG.GAMES.RACE and newState.phase == FG.PHASE.PLAYING and newState.race and enteringPlay then
        FG:FireCallback("RACE_STARTED", newState.race)
    elseif newState.game == FG.GAMES.TUG and newState.phase == FG.PHASE.PLAYING and newState.tug and enteringPlay then
        FG:FireCallback("TUG_STARTED", newState.tug)
    end

    if newState.phase == FG.PHASE.PAYOUT and (prevPhase ~= FG.PHASE.PAYOUT or not sameRound) then
        self:RecordRoundToLedgerIfNeeded()
        local me = self:GetMyPlayerEntry()
        if me then
            if (me.mult or 0) >= 3 or (me.resultText and me.resultText:find("BLACKJACK", 1, true)) then
                FG:PlaySound("JACKPOT")
            elseif (me.net or 0) > 0 then
                FG:PlaySound("WIN")
            elseif (me.net or 0) < 0 then
                FG:PlaySound("LOSE")
            else
                FG:PlaySound("STAND")
            end
        end
        FG:FireCallback("ROUND_SETTLED", newState)
    end

    FG:FireCallback("STATE_UPDATED")
end
