--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Profile.lua
    Sistema de Perfis em 3 Escopos (F1):
      * Perfil (Azaath.db / AzaathUIProfilesDB.profiles[chave]): layout, tema,
        barras, unit frames, auras, chat, placas, inventário, mapa, movers.
      * Global (Azaath.global / AzaathUIProfilesDB.global): escala global,
        idioma e preferências de conta compartilhadas entre personagens.
      * Privado (Azaath.private / AzaathUICharPrivateDB): escolhas ligadas ao
        personagem / estado local que exigem reload.
------------------------------------------------------------------------------]]

local _, Azaath = ...

local _G = _G
local type, pairs, ipairs, tostring = type, pairs, ipairs, tostring
local tsort = table.sort
local InCombatLockdown = InCombatLockdown

local TRANSIENT_KEYS = {
    errorLog = true, errors = true, errorsLast = true,
    rotDiag = true, castDiag = true, beamDiag = true,
    hitTrace = true,
}

local MODULE_DB_KEYS = {
    ActionBars      = "actionbars",
    AmmoFrame       = "ammo",
    Auras           = "auras",
    AuraWatch       = "aurawatch",
    CastBar         = "castbar",
    Character       = "character",
    Compass         = "compass",
    DataTexts       = "datatexts",
    Dialog          = "dialog",
    Experience      = "experience",
    Grimoire        = "sheet",
    HideBlizz       = "hideBlizzard",
    Inventory       = "inventory",
    ItemCard        = "skins",
    Loot            = "loot",
    LootRolls       = "lootRolls",
    MapGather       = "worldmap",
    Merchant        = "merchant",
    MicroMenu       = "micromenu",
    Minimap         = "minimap",
    NpcCamera       = "npcCamera",
    PartyFrames     = "party",
    PetFrame        = "unitframes.pet",
    Professions     = "professions",
    QuestNav        = "questnav",
    QuestRoute      = "questroute",
    QuestTracker    = "questtracker",
    RotationAssist  = "actionbars.rotation",
    Skins           = "skins",
    Spellbook       = "spellbook",
    StancePetBars   = "actionbars",
    Tooltip         = "tooltip",
    UnitFrames      = "unitframes",
    WorldMap        = "worldmap",
    Chat            = "chat",
    LootCelebration = "lootCelebration",
    Sheet           = "sheet",
    Talents         = "talents",
}

local function ResolveDBPath(path)
    local t = Azaath.db
    for key in path:gmatch("[^%.]+") do
        if type(t) ~= "table" then return nil end
        t = t[key]
    end
    return t
end

local function RefreshModuleDBs()
    if type(Azaath.db) ~= "table" then return end
    for modName, path in pairs(MODULE_DB_KEYS) do
        local mod = Azaath:GetModule(modName)
        if mod then
            local sub = ResolveDBPath(path)
            if sub ~= nil then mod.db = sub end
        end
    end
    if Azaath.OlhoNS and Azaath.OlhoNS.LoadSettings then
        pcall(Azaath.OlhoNS.LoadSettings)
    end
end

local MODULE_GROUPS = {
    theme      = { "theme", "datatexts", "tooltip" },
    unitframes = { "unitframes", "party", "castbar", "ammo", "bdo", "experience" },
    actionbars = { "actionbars", "micromenu" },
    auras      = { "auras", "aurawatch" },
    nameplates = { "nameplates" },
    chat       = { "chat" },
    inventory  = { "inventory", "character", "merchant", "auction" },
    map        = { "compass", "minimap", "worldmap", "questtracker", "questnav", "questroute" },
    loot       = { "loot", "lootRolls", "lootBeam", "lootCelebration" },
    movers     = { "movers", "layoutContext", "layoutProfiles" },
}

Azaath.PROFILE_MODULE_GROUPS = {
    "theme", "unitframes", "actionbars", "auras", "nameplates",
    "chat", "inventory", "map", "loot", "movers",
}

local function CharKey()
    local name = UnitName and UnitName("player") or Azaath.L("Jogador", "Player")
    local realm = GetRealmName and GetRealmName() or ""
    if realm ~= "" then return name .. " - " .. realm end
    return name
end

local function Store()
    if type(_G.AzaathUIProfilesDB) ~= "table" then
        _G.AzaathUIProfilesDB = {}
    end
    local s = _G.AzaathUIProfilesDB
    s.version = s.version or 1
    if type(s.profileKeys) ~= "table" then s.profileKeys = {} end
    if type(s.profiles) ~= "table" then s.profiles = {} end
    if type(s.global) ~= "table" then s.global = {} end
    s.backups = nil
    return s
end

local function SanitizeProfileCopy(src)
    local out = Azaath.CopyDeep(src)
    if type(out) ~= "table" then return {} end
    for k in pairs(TRANSIENT_KEYS) do out[k] = nil end
    if type(out.chat) == "table" then out.chat.whispers = nil end
    return out
end

local function BindActiveProfile(name, tbl)
    local s = Store()
    s.profileKeys[CharKey()] = name
    Azaath.MergeDefaults(Azaath.defaults, tbl)
    Azaath.db = tbl
    _G.AzaathUIDB = tbl
    _G.AzaathUICharDB = tbl
end

function Azaath.InitProfiles()
    local s = Store()
    local ck = CharKey()

    if type(_G.AzaathUICharPrivateDB) ~= "table" then
        _G.AzaathUICharPrivateDB = {}
    end
    local priv = _G.AzaathUICharPrivateDB
    if priv.skin == nil and Azaath.db then priv.skin = Azaath.db.skin or "modern" end
    Azaath.private = priv

    if s.global.locale == nil then
        s.global.locale = (Azaath.db and Azaath.db.config and Azaath.db.config.lang) or "auto"
    end
    if s.global.configScale == nil then
        s.global.configScale = (Azaath.db and Azaath.db.config and Azaath.db.config.scale) or 1
    end
    Azaath.global = s.global

    local key = s.profileKeys[ck]
    if not key or type(s.profiles[key]) ~= "table" then
        if not s.profiles["Default"] then
            s.profiles["Default"] = SanitizeProfileCopy(Azaath.db or Azaath.defaults)
            key = "Default"
        elseif not Azaath.freshDB and type(Azaath.db) == "table" and not key then
            -- Personagem já tinha configurações próprias antes do sistema de perfis
            key = ck
            s.profiles[key] = SanitizeProfileCopy(Azaath.db)
        else
            key = "Default"
        end
    end

    BindActiveProfile(key, s.profiles[key])
end

function Azaath:CurrentProfile()
    local s = Store()
    local k = s.profileKeys[CharKey()]
    if k and type(s.profiles[k]) == "table" then return k end
    return "Default"
end

function Azaath:ListProfiles()
    local s = Store()
    local list = {}
    for name, tbl in pairs(s.profiles) do
        if type(tbl) == "table" then list[#list + 1] = name end
    end
    tsort(list)
    return list
end

function Azaath:ApplyProfileLive()
    RefreshModuleDBs()
    -- um perfil antigo só é reparado na primeira vez que fica ativo
    if Azaath.RepairAuraPins then pcall(Azaath.RepairAuraPins) end
    if Azaath.EnforceSkinBars then Azaath.EnforceSkinBars() end
    if Azaath.InitLayoutProfiles then Azaath.InitLayoutProfiles() end
    if Azaath.ApplyAccent then Azaath:ApplyAccent() end
    if Azaath.ApplyTheme then Azaath:ApplyTheme("all") end
    if Azaath.Movers and Azaath.Movers.ApplyAll then Azaath.Movers.ApplyAll() end
    if Azaath.ApplyScale then Azaath:ApplyScale() end

    local function ApplyModules()
        RefreshModuleDBs()
        for _, mod in Azaath:IterateModules() do
            if mod.ApplyLayout then
                local ok, err = pcall(mod.ApplyLayout, mod)
                if not ok and Azaath.LogError then Azaath.LogError("AzaathUI profile " .. tostring(err)) end
            end
            if mod.RefreshStyle then pcall(mod.RefreshStyle, mod) end
            if mod.ApplyConfig then pcall(mod.ApplyConfig, mod) end
        end
        if Azaath.ConfigUI and Azaath.ConfigUI.Apply and Azaath.ConfigUI.Apply.SyncPlateSetting then
            pcall(Azaath.ConfigUI.Apply.SyncPlateSetting)
        end
        if Azaath.Tags and Azaath.Tags.UpdateAll then Azaath.Tags.UpdateAll() end
    end

    if InCombatLockdown and InCombatLockdown() then
        Azaath:RunOutOfCombat(ApplyModules)
    else
        ApplyModules()
    end

    local U = Azaath.ConfigUI
    if U and U.Relocalize and U.IsShown and U.IsShown() then
        U.Relocalize()
    elseif U and U.RefreshVisible then
        U.RefreshVisible()
    end
end

function Azaath:SetProfile(name)
    if type(name) ~= "string" then return false end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false end
    if InCombatLockdown and InCombatLockdown() then
        Azaath:Print(Azaath.L("não é possível trocar de perfil em combate.", "cannot switch profile in combat."))
        return false
    end
    local cur = Azaath:CurrentProfile()
    if cur == name then return true end

    if Azaath.SaveLayoutProfile then pcall(Azaath.SaveLayoutProfile) end
    local s = Store()
    if type(s.profiles[name]) ~= "table" then
        s.profiles[name] = Azaath.CopyDeep(Azaath.defaults)
    end
    BindActiveProfile(name, s.profiles[name])
    Azaath:ApplyProfileLive()
    return true
end

function Azaath:CreateProfile(name, copyCurrent)
    if type(name) ~= "string" then return false end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return false end
    if InCombatLockdown and InCombatLockdown() then
        Azaath:Print(Azaath.L("não é possível criar perfil em combate.", "cannot create profile in combat."))
        return false
    end
    local s = Store()
    if type(s.profiles[name]) == "table" then return false end
    if Azaath.SaveLayoutProfile then pcall(Azaath.SaveLayoutProfile) end
    s.profiles[name] = copyCurrent and SanitizeProfileCopy(Azaath.db) or Azaath.CopyDeep(Azaath.defaults)
    BindActiveProfile(name, s.profiles[name])
    Azaath:ApplyProfileLive()
    return true
end

function Azaath:CopyProfile(fromName)
    local s = Store()
    if type(s.profiles[fromName]) ~= "table" then return false end
    if fromName == Azaath:CurrentProfile() then return false end
    if InCombatLockdown and InCombatLockdown() then
        Azaath:Print(Azaath.L("não é possível copiar perfil em combate.", "cannot copy profile in combat."))
        return false
    end
    local cur = Azaath:CurrentProfile()
    local copy = SanitizeProfileCopy(s.profiles[fromName])
    s.profiles[cur] = copy
    BindActiveProfile(cur, copy)
    Azaath:ApplyProfileLive()
    return true
end

function Azaath:CopyProfileModule(fromName, groupKey)
    if groupKey == "__all__" then
        return Azaath:CopyProfile(fromName)
    end
    local s = Store()
    local src = s.profiles[fromName]
    local keys = MODULE_GROUPS[groupKey]
    if type(src) ~= "table" or not keys or fromName == Azaath:CurrentProfile() then return false end
    if InCombatLockdown and InCombatLockdown() then
        Azaath:Print(Azaath.L("não é possível copiar área em combate.", "cannot copy section in combat."))
        return false
    end
    for _, k in ipairs(keys) do
        if src[k] ~= nil then
            Azaath.db[k] = Azaath.CopyDeep(src[k])
        end
    end
    Azaath.MergeDefaults(Azaath.defaults, Azaath.db)
    Azaath:ApplyProfileLive()
    return true
end

function Azaath:RenameProfile(oldName, newName)
    if type(newName) ~= "string" then return false end
    newName = newName:gsub("^%s+", ""):gsub("%s+$", "")
    if newName == "" or oldName == newName then return false end
    local s = Store()
    if type(s.profiles[oldName]) ~= "table" or type(s.profiles[newName]) == "table" then return false end
    s.profiles[newName] = s.profiles[oldName]
    s.profiles[oldName] = nil
    for ck, pn in pairs(s.profileKeys) do
        if pn == oldName then s.profileKeys[ck] = newName end
    end
    return true
end

function Azaath:DeleteProfile(name)
    local s = Store()
    if name == Azaath:CurrentProfile() or type(s.profiles[name]) ~= "table" then return false end
    local count = 0
    for _ in pairs(s.profiles) do count = count + 1 end
    if count <= 1 then return false end
    s.profiles[name] = nil
    local fallback = Azaath:CurrentProfile()
    for ck, pn in pairs(s.profileKeys) do
        if pn == name then s.profileKeys[ck] = fallback end
    end
    return true
end

function Azaath:ResetProfile()
    if InCombatLockdown and InCombatLockdown() then
        Azaath:Print(Azaath.L("não é possível resetar o perfil em combate.", "cannot reset profile in combat."))
        return false
    end
    local cur = Azaath:CurrentProfile()
    local s = Store()
    s.profiles[cur] = Azaath.CopyDeep(Azaath.defaults)
    BindActiveProfile(cur, s.profiles[cur])
    Azaath:ApplyProfileLive()
    return true
end

local function MergePresetTable(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" and v[1] == nil and k ~= "bar1" and k ~= "bar2" and k ~= "bar3" and k ~= "bar4" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            MergePresetTable(dst[k], v)
        else
            dst[k] = Azaath.CopyDeep(v)
        end
    end
end

local function BarSlotReset(cols, btnSize)
    return {
        scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0,
        cols = cols or 0, buttonSize = btnSize or 0, customPos = false,
    }
end

Azaath.SKIN_PRESETS = {
    modern = {
        profile = "Azaath",
        npStyle = "azaath",
        patch = {
            skin = "modern",
            hideBlizzard = {
                actionBars = true, playerFrame = true, targetFrame = true,
                petFrame = true, buffs = true, minimap = true,
                partyFrames = true, questTracker = true,
            },
            theme = {
                useClassAccent = false,
                accent = { 0.96, 0.78, 0.38 },
                font = "ptsans", fontSize = 12, fontOutline = "OUTLINE",
                statusbar = "flat", panelHairline = true,
            },
            actionbars = {
                enabled = true, layout = "az", style = "azaath",
                bars = 3, orientation = "horizontal",
                buttonSize = 46, smallSize = 36, spacing = 6, scale = 1,
                offsetX = 0, offsetY = 34, showHotkeys = true, bagButton = true,
                bar1 = BarSlotReset(0, 0), bar2 = BarSlotReset(0, 0),
                bar3 = BarSlotReset(0, 0), bar4 = BarSlotReset(0, 0),
                stance = { enabled = true, offsetX = 0, offsetY = 0, customPos = false },
                pet    = { enabled = true, offsetX = 0, offsetY = 0, customPos = false },
                colors = { desaturateCooldown = false },
                fade = { oocAlpha = 1.0, mouseover = false },
                text = { hotkeyPos = "TOPRIGHT", hotkeyFontSize = 10, countFontSize = 11, showMacroText = false },
            },
            unitframes = {
                style = "azaath",
                player = {
                    enabled = true, width = 320, healthHeight = 20, powerHeight = 7,
                    healthFont = 13, powerFont = 0, scale = 1,
                    offsetX = 0, offsetY = 100, customPos = false,
                    fadeOutOfCombat = false, healthTag = "",
                },
                target = {
                    enabled = true, width = 300, healthHeight = 14, powerHeight = 4,
                    healthFont = 11, powerFont = 0, nameFont = 14, scale = 1,
                    offsetX = 0, offsetY = -78, customPos = false,
                    nameTag = "", healthTag = "",
                },
                pet = {
                    enabled = true, width = 180, healthHeight = 14, powerHeight = 5,
                    scale = 1, offsetX = 270, offsetY = 226, customPos = false,
                },
            },
            experience = {
                enabled = true, showBadge = true, width = 0, height = 5, segments = 20,
                scale = 1, offsetX = 0, offsetY = 6,
            },
            castbar = {
                player = {
                    enabled = true, ringSize = 56, width = 300, height = 14, scale = 1,
                    offsetX = 0, offsetY = 18, customPos = false, showLatency = true,
                    ticks = true, showIcon = true, hideName = false, format = "REMAINING", holdTime = 0.4,
                },
                target = {
                    enabled = true, width = 300, height = 12, scale = 1,
                    offsetX = 0, offsetY = -8, customPos = false,
                    ticks = true, showIcon = true, hideName = false, format = "REMAINING", holdTime = 0.4,
                },
            },
            auras = {
                playerBuffs = { enabled = true, size = 24, spacing = 6, perRow = 10, offsetX = -12, offsetY = -52, customPos = false },
            },
            aurawatch = {
                enabled = true, showMissing = true, size = 28, spacing = 4, scale = 1, offsetX = 0, offsetY = 190,
            },
            datatexts = {
                enabled = true, backdrop = true, width = 460, height = 22, scale = 1, offsetX = 18, offsetY = -14,
            },
            chat = {
                enabled = true, backdrop = true, cleanTabs = true, cleanEditBox = true, hideButtons = true,
                activeAlpha = 0.88, idleAlpha = 0.0, width = 420, height = 290, offsetX = 28, offsetY = 48, scale = 1,
            },
            party = { enabled = true, style = "azaath", width = 190, barHeight = 9, classColor = true },
            inventory = { enabled = true, style = "azaath", columns = 8, slotSize = 44 },
            micromenu = { enabled = true, style = "azaath" },
            minimap = { enabled = true, shape = "square" },
            worldmap = { enabled = true, style = "azaath" },
            questtracker = { enabled = true, style = "azaath" },
            nameplates = { enabled = true, style = "azaath" },
        },
    },

    elegancy = {
        profile = "Elegancy",
        npStyle = "elegancy",
        patch = {
            skin = "elegancy",
            hideBlizzard = {
                actionBars = true, playerFrame = true, targetFrame = true,
                petFrame = true, buffs = true, minimap = true,
                partyFrames = true, questTracker = true,
            },
            theme = {
                useClassAccent = true,
                font = "ptsans", fontSize = 12, fontOutline = "OUTLINE",
                statusbar = "flat", panelHairline = true,
            },
            actionbars = {
                enabled = true, layout = "az", style = "elegancy",
                bars = 2, orientation = "horizontal",
                buttonSize = 32, smallSize = 32, spacing = 2, scale = 1,
                offsetX = 0, offsetY = 16, showHotkeys = true,
                bar1 = BarSlotReset(12, 32), bar2 = BarSlotReset(12, 32),
                bar3 = BarSlotReset(12, 32), bar4 = BarSlotReset(12, 32),
                colors = { desaturateCooldown = true },
                fade = { oocAlpha = 1.0, mouseover = false },
                text = { hotkeyPos = "TOPRIGHT", hotkeyFontSize = 10, countFontSize = 11, showMacroText = false },
            },
            unitframes = {
                style = "elegancy",
                player = {
                    enabled = true, width = 230, healthHeight = 32, powerHeight = 5,
                    healthFont = 12, powerFont = 10, scale = 1,
                    offsetX = 0, offsetY = 98, customPos = false,
                    fadeOutOfCombat = false, healthTag = "[health:cur]",
                },
                target = {
                    enabled = true, width = 230, healthHeight = 32, powerHeight = 5,
                    healthFont = 12, powerFont = 0, nameFont = 12, scale = 1,
                    offsetX = 0, offsetY = -90, customPos = false,
                    nameTag = "[classcolor][name]", healthTag = "[health:cur]",
                },
                pet = {
                    enabled = true, width = 180, healthHeight = 14, powerHeight = 5,
                    scale = 1, offsetX = 270, offsetY = 226, customPos = false,
                },
            },
            experience = {
                enabled = true, showBadge = false, width = 520, height = 6, segments = 20,
                scale = 1, offsetX = 0, offsetY = 4,
            },
            castbar = {
                player = {
                    enabled = true, width = 260, height = 16, scale = 1,
                    offsetX = 0, offsetY = 14, customPos = false, showLatency = true,
                    ticks = true, showIcon = true, hideName = false, format = "REMAINING", holdTime = 0.3,
                },
                target = {
                    enabled = true, width = 260, height = 14, scale = 1,
                    offsetX = 0, offsetY = -8, customPos = false,
                    ticks = true, showIcon = true, hideName = false, format = "REMAINING", holdTime = 0.3,
                },
            },
            auras = {
                playerBuffs = { enabled = true, size = 24, spacing = 4, perRow = 12,
                                offsetX = -12, offsetY = -52, customPos = false },
            },
            aurawatch = {
                enabled = true, showMissing = true, size = 28, spacing = 4, scale = 1, offsetX = 0, offsetY = 175,
            },
            datatexts = {
                enabled = true, backdrop = true, width = 410, height = 22, scale = 1, offsetX = 10, offsetY = 8,
            },
            tooltip = {
                enabled = true, classColorNames = true, targetInfo = true, guildRanks = true,
                role = true, npcID = true, mount = true, healthText = true,
            },
            chat = {
                enabled = true, backdrop = true, cleanTabs = true, cleanEditBox = true, hideButtons = true,
                urlLinks = true, shortChannels = false,
                activeAlpha = 0.88, idleAlpha = 0.18, width = 410, height = 190, offsetX = 10, offsetY = 34, scale = 1,
            },
            party = { enabled = true, style = "elegancy", width = 180, barHeight = 10, classColor = true },
            inventory = { enabled = true, style = "elegancy", columns = 8, slotSize = 44 },
            micromenu = { enabled = true, style = "elegancy" },
            minimap = { enabled = true, shape = "square" },
            worldmap = { enabled = true, style = "elegancy" },
            questtracker = { enabled = true, style = "elegancy" },
            nameplates = { enabled = true, style = "auto" },
        },
    },

    bdo = {
        profile = "Zerker",
        npStyle = "bdo",
        patch = {
            skin = "bdo",
            hideBlizzard = {
                actionBars = true, playerFrame = true, targetFrame = true,
                petFrame = true, buffs = true, minimap = true,
                partyFrames = true, questTracker = true,
            },
            theme = {
                useClassAccent = false,
                accent = { 0.96, 0.78, 0.38 },
                font = "ptsans", fontSize = 12, fontOutline = "OUTLINE",
                statusbar = "flat", panelHairline = true,
            },
            bdo = { scale = 1, offsetX = 8, offsetY = 6 },
            actionbars = {
                enabled = true, layout = "az", style = "bdo",
                bars = 3, orientation = "horizontal",
                buttonSize = 46, smallSize = 36, spacing = 6, scale = 1,
                offsetX = 0, offsetY = 34, showHotkeys = true, bagButton = true,
                bar1 = BarSlotReset(0, 0), bar2 = BarSlotReset(0, 0),
                bar3 = BarSlotReset(0, 0), bar4 = BarSlotReset(0, 0),
                stance = { enabled = true, offsetX = 0, offsetY = 0, customPos = false },
                pet    = { enabled = true, offsetX = 0, offsetY = 0, customPos = false },
                colors = { desaturateCooldown = false },
                fade = { oocAlpha = 1.0, mouseover = false },
            },
            unitframes = {
                style = "auto",
                player = { enabled = true, fadeOutOfCombat = false },
                target = {
                    enabled = true, width = 300, healthHeight = 14, powerHeight = 4,
                    healthFont = 11, powerFont = 0, nameFont = 14, scale = 1,
                    offsetX = 0, offsetY = -78, customPos = false,
                    nameTag = "", healthTag = "",
                },
                pet = {
                    enabled = true, width = 180, healthHeight = 14, powerHeight = 5,
                    scale = 1, offsetX = 122, offsetY = -100, customPos = false,
                },
            },
            castbar = {
                player = {
                    enabled = true, ringSize = 56, width = 300, height = 14, scale = 1,
                    offsetX = 0, offsetY = 18, customPos = false,
                },
                target = {
                    enabled = true, width = 300, height = 12, scale = 1,
                    offsetX = 0, offsetY = -8, customPos = false,
                },
            },
            auras = {
                playerBuffs = { enabled = true, size = 24, spacing = 6, perRow = 10,
                                offsetX = -12, offsetY = -52, customPos = false },
            },
            party = { enabled = true, style = "azaath", width = 190, barHeight = 9, classColor = true },
            inventory = { enabled = true, style = "azaath", columns = 8, slotSize = 44 },
            micromenu = { enabled = true, style = "bdo" },
            minimap = { enabled = true, shape = "square" },
            worldmap = { enabled = true, style = "azaath" },
            questtracker = { enabled = true, style = "azaath" },
            nameplates = { enabled = true, style = "zerker" },
        },
    },

    blizzard = {
        profile = "Blizzard",
        npStyle = "blizzard",
        patch = {
            skin = "blizzard",
            hideBlizzard = {
                actionBars = true, playerFrame = true, targetFrame = false,
                petFrame = true, buffs = true, minimap = true,
                partyFrames = false, questTracker = true,
            },
            theme = {
                useClassAccent = false,
                accent = { 0.96, 0.78, 0.38 },
                font = "ptsans", fontSize = 12, fontOutline = "OUTLINE",
                statusbar = "flat", panelHairline = true,
            },
            actionbars = {
                enabled = true, layout = "blizzard", style = "blizzard",
                blizzAttached = true, blizzEndCap = "gryphon", blizzShowXP = true,
                blizzWidth = 0, blizzBtnSize = 0, blizzCols = 0,
                scale = 1, showHotkeys = true,
                bar1 = BarSlotReset(0, 0), bar2 = BarSlotReset(0, 0),
                bar3 = BarSlotReset(0, 0), bar4 = BarSlotReset(0, 0),
                stance = { enabled = true, offsetX = 0, offsetY = 0, customPos = false },
                pet    = { enabled = true, offsetX = 0, offsetY = 0, customPos = false },
            },
            unitframes = {
                blizzPlayer = { border = "auto", scale = 1, offsetX = 18, offsetY = -12 },
            },
            castbar = {
                player = {
                    enabled = true, width = 260, height = 16, scale = 1,
                    offsetX = 0, offsetY = 14, customPos = false, showLatency = true,
                },
                target = {
                    enabled = true, width = 260, height = 14, scale = 1,
                    offsetX = 0, offsetY = -8, customPos = false,
                },
            },
            party = { enabled = false, style = "azaath" },
            inventory = { enabled = true, style = "blizzard", columns = 10, slotSize = 38 },
            micromenu = { enabled = true, style = "tabletop" },
            minimap = { enabled = true, shape = "round" },
            worldmap = { enabled = true, style = "blizzard" },
            questtracker = { enabled = true, style = "blizzard" },
            nameplates = { enabled = true, style = "blizzard" },
        },
    },
}

--------------------------------------------------------------------------------
-- Estilos que acompanham a skin principal ("tema" do painel).
-- Trocar a skin leva barras, quadros, grupo, castbar, mochila, menu, minimapa,
-- mapa-múndi, rastreador e placas junto (medidas/posições continuam por conta
-- do jogador e dos Conjuntos de Skin, que também as reposicionam).
--------------------------------------------------------------------------------
local SKIN_LOOK_PATHS = {
    { "unitframes", "style" },
    { "actionbars", "style" },
    { "party", "style" },
    -- Conjuração (anel/barra) NÃO entra aqui: `castbar.player.style` é
    -- escolha do jogador e vale em todas as skins e conjuntos.
    { "inventory", "style" },
    { "micromenu", "style" },
    { "minimap", "shape" },
    { "worldmap", "style" },
    { "questtracker", "style" },
    { "nameplates", "style" },
}

local function LookGet(root, keys)
    local t = root
    for _, k in ipairs(keys) do
        if type(t) ~= "table" then return nil end
        t = t[k]
    end
    return t
end

local function LookSet(root, keys, value)
    local t = root
    for i = 1, #keys - 1 do
        local k = keys[i]
        if type(t[k]) ~= "table" then t[k] = {} end
        t = t[k]
    end
    t[keys[#keys]] = value
end

function Azaath.ApplySkinLook(skinKey)
    local db = Azaath.db
    local skin = skinKey or (Azaath.GetSkin and Azaath.GetSkin())
    local preset = Azaath.SKIN_PRESETS[skin]
    if not (db and preset) then return false end
    for _, keys in ipairs(SKIN_LOOK_PATHS) do
        local v = LookGet(preset.patch, keys)
        if v ~= nil then LookSet(db, keys, v) end
    end
    -- O preset Blizzard não mexe em unitframes.style (usa a réplica do jogo).
    if LookGet(preset.patch, { "unitframes", "style" }) == nil and db.unitframes then
        db.unitframes.style = "auto"
    end
    -- Barras: a skin Blizzard usa o layout "blizzard"; as outras voltam ao
    -- layout que o jogador usava antes (az ou split), nunca ao da Blizzard.
    local ab = db.actionbars
    if ab then
        if skin == "blizzard" then
            if ab.layout ~= "blizzard" then
                ab.layoutBeforeBlizz = ab.layout
                ab.layout = "blizzard"
            end
        elseif ab.layout == "blizzard" then
            ab.layout = (ab.layoutBeforeBlizz == "split") and "split" or "az"
            ab.layoutBeforeBlizz = nil
        end
    end
    -- Grupo: na skin Blizzard vale o quadro do jogo (como no Conjunto Blizzard);
    -- as outras skins devolvem o quadro do AzaathUI.
    if skin == "blizzard" then
        if db.party and db.party.enabled ~= false then
            db.blizzParty = {
                enabled = db.party.enabled,
                hide = db.hideBlizzard and db.hideBlizzard.partyFrames,
            }
            db.party.enabled = false
            if db.hideBlizzard then db.hideBlizzard.partyFrames = false end
        end
    elseif db.blizzParty then
        if db.party then db.party.enabled = db.blizzParty.enabled end
        if db.hideBlizzard then db.hideBlizzard.partyFrames = db.blizzParty.hide end
        db.blizzParty = nil
    end
    if preset.npStyle and Azaath.NP and Azaath.NP.ApplyBarStylePreset then
        pcall(Azaath.NP.ApplyBarStylePreset, preset.npStyle, false)
    end
    db.themeLookV1 = true
    return true
end

function Azaath:ApplySkinPreset(skinKey, profileName)
    local preset = Azaath.SKIN_PRESETS[skinKey]
    if not preset then return false, false end
    if InCombatLockdown and InCombatLockdown() then
        Azaath:Print(Azaath.L("não é possível aplicar a predefinição de skin em combate.", "cannot apply skin preset in combat."))
        return false, false
    end
    profileName = (type(profileName) == "string" and profileName ~= "") and profileName or preset.profile

    local cur = Azaath:CurrentProfile()
    local oldSkin = Azaath.db and Azaath.db.skin
    local oldBarLayout = Azaath.db and Azaath.db.actionbars and Azaath.db.actionbars.layout
    local oldBarStyle = Azaath.db and Azaath.db.actionbars and Azaath.db.actionbars.style
    local oldUfStyle = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.style
    local oldCastStyle = Azaath.db and Azaath.db.castbar and Azaath.db.castbar.player and Azaath.db.castbar.player.style
    local oldInvStyle = Azaath.db and Azaath.db.inventory and Azaath.db.inventory.style
    local oldInvView = Azaath.db and Azaath.db.inventory and Azaath.db.inventory.viewMode
    local oldPartyStyle = Azaath.db and Azaath.db.party and Azaath.db.party.style
    local oldPartyEnabled = Azaath.db and Azaath.db.party and Azaath.db.party.enabled
    local oldNpStyle = Azaath.db and Azaath.db.nameplates and Azaath.db.nameplates.style
    local oldMapStyle = Azaath.db and Azaath.db.worldmap and Azaath.db.worldmap.style
    local oldMmStyle = Azaath.db and Azaath.db.micromenu and Azaath.db.micromenu.style
    local oldMiniShape = Azaath.db and Azaath.db.minimap and Azaath.db.minimap.shape
    local oldQtStyle = Azaath.db and Azaath.db.questtracker and Azaath.db.questtracker.style

    if cur ~= profileName then
        if Azaath.SaveLayoutProfile then pcall(Azaath.SaveLayoutProfile) end
        local s = Store()
        if type(s.profiles[profileName]) ~= "table" then
            s.profiles[profileName] = SanitizeProfileCopy(Azaath.db or Azaath.defaults)
        end
        BindActiveProfile(profileName, s.profiles[profileName])
    end

    local db = Azaath.db
    db.layoutProfiles = nil
    -- O Conjunto define tudo de uma vez: descarta o estado transitório da troca
    -- de skin (layout/grupo guardados para voltar ao sair da skin Blizzard).
    db.blizzParty = nil
    if type(db.actionbars) == "table" then db.actionbars.layoutBeforeBlizz = nil end
    MergePresetTable(db, preset.patch)
    db.themeLookV1 = true -- o conjunto já é o tema completo; não normalizar de novo no login
    if Azaath.private then Azaath.private.skin = preset.patch.skin end

    if preset.npStyle and Azaath.NP and Azaath.NP.ApplyBarStylePreset then
        pcall(Azaath.NP.ApplyBarStylePreset, preset.npStyle, false)
    end

    Azaath:ApplyProfileLive()
    if Azaath.ApplyFontToAll then Azaath:ApplyFontToAll() end

    local needsReload = (oldSkin ~= db.skin)
        or (oldBarLayout ~= (db.actionbars and db.actionbars.layout))
        or (oldBarStyle ~= (db.actionbars and db.actionbars.style))
        or (oldUfStyle ~= (db.unitframes and db.unitframes.style))
        or (oldCastStyle ~= (db.castbar and db.castbar.player and db.castbar.player.style))
        or (oldInvStyle ~= (db.inventory and db.inventory.style))
        or (oldInvView ~= (db.inventory and db.inventory.viewMode))
        or (oldPartyStyle ~= (db.party and db.party.style))
        or (oldPartyEnabled ~= (db.party and db.party.enabled))
        or (oldNpStyle ~= (db.nameplates and db.nameplates.style))
        or (oldMapStyle ~= (db.worldmap and db.worldmap.style))
        or (oldMmStyle ~= (db.micromenu and db.micromenu.style))
        or (oldMiniShape ~= (db.minimap and db.minimap.shape))
        or (oldQtStyle ~= (db.questtracker and db.questtracker.style))

    if needsReload then
        Azaath:Print(Azaath.L("perfil '%s' ativado com a predefinição %s! Dê |cffe3c78b/reload|r para aplicar toda a skin.", "profile '%s' activated with the %s preset! Run |cffe3c78b/reload|r to apply the full skin."), profileName, preset.profile)
    else
        Azaath:Print(Azaath.L("perfil '%s' ativado com a predefinição %s!", "profile '%s' activated with the %s preset!"), profileName, preset.profile)
    end
    return true, needsReload
end

function Azaath:ApplyElegancyPreset(profileName)
    return self:ApplySkinPreset("elegancy", profileName)
end
