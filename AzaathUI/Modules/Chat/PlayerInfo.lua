--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Chat/PlayerInfo.lua
    Cache passivo de classe, nível e relacionamento (guilda/amigos) dos
    jogadores vistos no chat, nas unidades, no grupo, na guilda e na lista /who.
    Nunca dispara /who automático nem usa valores secretos.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local C = Azaath.ChatUI
local M = C.M

local _G = _G
local type, ipairs, pairs, pcall, tostring, tonumber, select = type, ipairs, pairs, pcall, tostring, tonumber, select
local math, string, time = math, string, time

local MAX_CACHE_ENTRIES = 500
local runtimeCache = {} -- [lowerBaseName] = { classToken, level, guid, seenAt }
local guidCache = {}    -- [guid] = entry

local function IsSafeStr(val)
    if val == nil or (Azaath.IsSecret and Azaath.IsSecret(val)) then return false end
    return type(val) == "string" and val ~= ""
end

local function IsSafeLevel(val)
    if val == nil or (Azaath.IsSecret and Azaath.IsSecret(val)) then return false end
    return type(val) == "number" and val >= 1 and val <= 999
end

local function NormalizeName(name)
    if not IsSafeStr(name) then return nil end
    local base = name:gsub("%s*%(%*%)%s*$", "")
    base = base:match("^([^%-]+)") or base
    base = base:gsub("^%s+", ""):gsub("%s+$", "")
    if base == "" then return nil end
    return base:lower(), base
end

local function ClassTokenFromHex(hex)
    if not IsSafeStr(hex) then return nil end
    local target = hex:lower()
    local tbl = _G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS
    if not tbl then return nil end
    for token, cc in pairs(tbl) do
        local h = string.format("%02x%02x%02x",
            math.floor((cc.r or 1) * 255 + 0.5),
            math.floor((cc.g or 1) * 255 + 0.5),
            math.floor((cc.b or 1) * 255 + 0.5))
        if h == target then return token end
    end
    return nil
end

local function ClassTokenFromLocalized(localName)
    if not IsSafeStr(localName) then return nil end
    if _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[localName] then
        return localName
    end
    for token, loc in pairs(_G.LOCALIZED_CLASS_NAMES_MALE or {}) do
        if loc == localName then return token end
    end
    for token, loc in pairs(_G.LOCALIZED_CLASS_NAMES_FEMALE or {}) do
        if loc == localName then return token end
    end
    return nil
end

local function GetSavedCache()
    local db = M.db
    if not db then return nil end
    if type(db.playerCache) ~= "table" then
        db.playerCache = {}
    end
    return db.playerCache
end

local function TrimSavedCache(saved)
    if not saved then return end
    local count = 0
    for _ in pairs(saved) do count = count + 1 end
    if count <= MAX_CACHE_ENTRIES then return end

    local list = {}
    for k, v in pairs(saved) do
        list[#list + 1] = { k = k, t = (type(v) == "table" and tonumber(v.t)) or 0 }
    end
    table.sort(list, function(a, b) return a.t < b.t end)
    local toRemove = count - MAX_CACHE_ENTRIES
    for i = 1, toRemove do
        if list[i] then saved[list[i].k] = nil end
    end
end

local function StoreEntry(rawName, classToken, level, guid)
    local key = NormalizeName(rawName)
    if not key then return nil end

    local entry = runtimeCache[key]
    if not entry then
        entry = {}
        runtimeCache[key] = entry
    end

    local now = time()
    entry.seenAt = now

    if IsSafeStr(guid) then
        entry.guid = guid
        guidCache[guid] = entry
    end
    if IsSafeStr(classToken) and (not _G.RAID_CLASS_COLORS or _G.RAID_CLASS_COLORS[classToken]) then
        entry.classToken = classToken
    end
    if IsSafeLevel(level) then
        local lvl = math.floor(level)
        if not entry.level or lvl > entry.level then
            entry.level = lvl
        end
    end

    -- Persiste no SavedVariables quando temos classe ou nível útil
    if entry.classToken or entry.level then
        local saved = GetSavedCache()
        if saved then
            local rec = saved[key]
            if type(rec) ~= "table" then
                rec = {}
                saved[key] = rec
            end
            if entry.classToken then rec.c = entry.classToken end
            if entry.level and (not rec.l or entry.level > rec.l) then
                rec.l = entry.level
            end
            rec.t = now
        end
    end

    return entry
end

local function LookupByGUID(guid)
    if not IsSafeStr(guid) or not _G.GetPlayerInfoByGUID then return nil end
    local ok, _, classToken, _, _, _, name = pcall(_G.GetPlayerInfoByGUID, guid)
    if ok and IsSafeStr(classToken) then
        return classToken, name
    end
    return nil
end

local function ScanUnit(unit)
    if not _G.UnitExists then return end
    local okEx, exists = pcall(_G.UnitExists, unit)
    if not okEx or (Azaath.IsSecret and Azaath.IsSecret(exists)) or not exists then return end
    if _G.UnitIsPlayer then
        local okPl, isPl = pcall(_G.UnitIsPlayer, unit)
        if not okPl or (Azaath.IsSecret and Azaath.IsSecret(isPl)) or not isPl then return end
    end

    local name = (_G.UnitName and _G.UnitName(unit)) or (_G.GetUnitName and _G.GetUnitName(unit, false))
    if not IsSafeStr(name) then return end

    local _, classToken = _G.UnitClass and _G.UnitClass(unit)
    local level = _G.UnitLevel and _G.UnitLevel(unit)
    local guid = _G.UnitGUID and _G.UnitGUID(unit)
    StoreEntry(name, classToken, level, guid)
end

local function ScanAllKnownUnits()
    for _, u in ipairs({ "player", "target", "mouseover", "focus" }) do
        ScanUnit(u)
    end
    if _G.IsInRaid and _G.IsInRaid() then
        for i = 1, 40 do ScanUnit("raid" .. i) end
    elseif _G.IsInGroup and _G.IsInGroup() then
        for i = 1, 4 do ScanUnit("party" .. i) end
    end
    for i = 1, 20 do ScanUnit("nameplate" .. i) end
end

local function ScanGroup()
    ScanUnit("player")
    if _G.IsInRaid and _G.IsInRaid() then
        for i = 1, 40 do
            ScanUnit("raid" .. i)
            if _G.GetRaidRosterInfo then
                local rName, _, _, rLevel, _, rClass = _G.GetRaidRosterInfo(i)
                if IsSafeStr(rName) and IsSafeLevel(rLevel) then
                    StoreEntry(rName, rClass, rLevel, nil)
                end
            end
        end
    else
        for i = 1, 4 do
            ScanUnit("party" .. i)
        end
    end
end

local function ScanGuild()
    if not _G.IsInGuild or not _G.IsInGuild() then return end
    if not _G.GetNumGuildMembers or not _G.GetGuildRosterInfo then return end
    local ok, total = pcall(_G.GetNumGuildMembers)
    if not ok or type(total) ~= "number" then return end
    for i = 1, math.min(total, 600) do
        local name, _, _, level, className, _, _, _, _, _, classToken, _, _, _, _, _, guid = _G.GetGuildRosterInfo(i)
        if IsSafeStr(name) then
            local token = IsSafeStr(classToken) and classToken or ClassTokenFromLocalized(className)
            StoreEntry(name, token, level, guid)
        end
    end
end

local function ScanFriends()
    if not _G.C_FriendList then return end
    if type(_G.C_FriendList.GetNumFriends) ~= "function" or type(_G.C_FriendList.GetFriendInfoByIndex) ~= "function" then
        return
    end
    local ok, total = pcall(_G.C_FriendList.GetNumFriends)
    if not ok or type(total) ~= "number" then return end
    for i = 1, math.min(total, 250) do
        local good, info = pcall(_G.C_FriendList.GetFriendInfoByIndex, i)
        if good and type(info) == "table" and not (Azaath.IsSecret and Azaath.IsSecret(info)) then
            if IsSafeStr(info.name) then
                local token = ClassTokenFromLocalized(info.className)
                StoreEntry(info.name, token, info.level, info.guid)
            end
        end
    end
end

local function ScanWho()
    if not _G.C_FriendList then return end
    if type(_G.C_FriendList.GetNumWhoResults) ~= "function" or type(_G.C_FriendList.GetWhoInfo) ~= "function" then
        return
    end
    local ok, total = pcall(_G.C_FriendList.GetNumWhoResults)
    if not ok or type(total) ~= "number" then return end
    for i = 1, math.min(total, 50) do
        local good, info = pcall(_G.C_FriendList.GetWhoInfo, i)
        if good and type(info) == "table" and not (Azaath.IsSecret and Azaath.IsSecret(info)) then
            if IsSafeStr(info.fullName) then
                local token = IsSafeStr(info.filename) and info.filename or ClassTokenFromLocalized(info.classStr)
                StoreEntry(info.fullName, token, info.level, nil)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- API Pública para Chat/Core e Chat/Whisper
--------------------------------------------------------------------------------
function C.GetPlayerInfo(name, guid, fallbackHex)
    local key = NormalizeName(name)
    local entry = (key and runtimeCache[key]) or (IsSafeStr(guid) and guidCache[guid]) or nil

    -- Hidrata a partir do cache salvo se ainda não estiver na sessão
    if not entry and key then
        local saved = GetSavedCache()
        local rec = saved and saved[key]
        if type(rec) == "table" then
            entry = {
                classToken = IsSafeStr(rec.c) and rec.c or nil,
                level      = IsSafeLevel(rec.l) and rec.l or nil,
            }
            runtimeCache[key] = entry
        end
    end

    -- Se faltar classe ou nível, varre unidades ativas sob demanda (grupo, alvo, mouseover, placas)
    if (key or IsSafeStr(guid)) and (not entry or not entry.classToken or not entry.level) then
        ScanAllKnownUnits()
        entry = (key and runtimeCache[key]) or (IsSafeStr(guid) and guidCache[guid]) or entry
    end

    -- Se veio GUID mas ainda não temos a classe, resolve imediatamente
    if IsSafeStr(guid) and (not entry or not entry.classToken) then
        local token, gName = LookupByGUID(guid)
        if token then
            entry = StoreEntry(name or gName, token, nil, guid) or entry
        end
    end

    -- Fallback pela cor de classe já aplicada pela Blizzard
    if key and IsSafeStr(fallbackHex) and (not entry or not entry.classToken) then
        local token = ClassTokenFromHex(fallbackHex)
        if token then
            entry = StoreEntry(name, token, nil, guid) or entry
        end
    end

    -- Verifica se é o próprio jogador (por nome ou GUID)
    local myName = _G.UnitName and _G.UnitName("player")
    local myKey = NormalizeName(myName)
    local myGuid = _G.UnitGUID and _G.UnitGUID("player")
    if (key and myKey and key == myKey) or (IsSafeStr(guid) and IsSafeStr(myGuid) and guid == myGuid) then
        local _, myClass = _G.UnitClass and _G.UnitClass("player")
        local myLevel = _G.UnitLevel and _G.UnitLevel("player")
        entry = StoreEntry(myName, myClass, myLevel, myGuid) or entry
    end

    if entry and entry.classToken and not entry.className then
        entry.className = (_G.LOCALIZED_CLASS_NAMES_MALE or {})[entry.classToken]
    end
    return entry
end

function C.GetClassColorHex(classToken)
    if not IsSafeStr(classToken) then return nil end
    local tbl = _G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS
    local cc = tbl and tbl[classToken]
    if not cc then return nil end
    return string.format("%02x%02x%02x",
        math.floor((cc.r or 1) * 255 + 0.5),
        math.floor((cc.g or 1) * 255 + 0.5),
        math.floor((cc.b or 1) * 255 + 0.5))
end

function C.GetClassIconMarkup(classToken, size)
    if not IsSafeStr(classToken) then return nil end
    local coords = _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[classToken]
    if not coords then return nil end
    size = size or 14
    local x1 = math.floor(coords[1] * 256 + 4)
    local x2 = math.floor(coords[2] * 256 - 4)
    local y1 = math.floor(coords[3] * 256 + 4)
    local y2 = math.floor(coords[4] * 256 - 4)
    return string.format("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:%d:%d:0:0:256:256:%d:%d:%d:%d|t",
        size, size, x1, x2, y1, y2)
end

function C.GetRelationshipType(name, guid)
    if IsSafeStr(guid) then
        if type(_G.UnitIsPlayerInGuildFromGUID) == "function" then
            local ok, inGuild = pcall(_G.UnitIsPlayerInGuildFromGUID, guid)
            if ok and inGuild then return "GUILD" end
        end
        if _G.C_FriendList and type(_G.C_FriendList.IsFriend) == "function" then
            local ok, isFriend = pcall(_G.C_FriendList.IsFriend, guid)
            if ok and isFriend then return "FRIEND" end
        end
    end

    local key = NormalizeName(name)
    if not key then return nil end

    if _G.IsInGuild and _G.IsInGuild() and _G.GetNumGuildMembers and _G.GetGuildRosterInfo then
        local ok, total = pcall(_G.GetNumGuildMembers)
        if ok and type(total) == "number" then
            for i = 1, math.min(total, 500) do
                local gName = _G.GetGuildRosterInfo(i)
                if NormalizeName(gName) == key then
                    return "GUILD"
                end
            end
        end
    end

    if _G.C_FriendList and _G.C_FriendList.GetNumFriends and _G.C_FriendList.GetFriendInfoByIndex then
        local ok, total = pcall(_G.C_FriendList.GetNumFriends)
        if ok and type(total) == "number" then
            for i = 1, math.min(total, 250) do
                local good, info = pcall(_G.C_FriendList.GetFriendInfoByIndex, i)
                if good and type(info) == "table" and NormalizeName(info.name) == key then
                    return "FRIEND"
                end
            end
        end
    end
    return nil
end

--------------------------------------------------------------------------------
-- Eventos Passivos de Captura
--------------------------------------------------------------------------------
local CHAT_CAPTURE_EVENTS = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE",
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER",
    "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
    "CHAT_MSG_CHANNEL",
}

local watcher
local filterRegistered = false

local function PreCaptureChatFilter(_, _, _, playerName, ...)
    local guid = select(10, ...)
    if IsSafeStr(playerName) and IsSafeStr(guid) then
        local token = LookupByGUID(guid)
        StoreEntry(playerName, token, nil, guid)
    end
    return false
end

function C.InitPlayerInfo()
    if not filterRegistered and _G.ChatFrame_AddMessageEventFilter then
        filterRegistered = true
        for _, ev in ipairs(CHAT_CAPTURE_EVENTS) do
            pcall(_G.ChatFrame_AddMessageEventFilter, ev, PreCaptureChatFilter)
        end
    end

    if watcher then return end
    watcher = CreateFrame("Frame")

    for _, ev in ipairs(CHAT_CAPTURE_EVENTS) do
        Azaath.SafeRegister(watcher, ev)
    end
    for _, ev in ipairs({
        "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP",
        "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED",
        "NAME_PLATE_UNIT_ADDED", "UNIT_LEVEL",
        "GROUP_ROSTER_UPDATE", "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "WHO_LIST_UPDATE",
        "PLAYER_LOGOUT",
    }) do
        Azaath.SafeRegister(watcher, ev)
    end

    watcher:SetScript("OnEvent", function(_, event, ...)
        if event:sub(1, 9) == "CHAT_MSG_" then
            local _, playerName, _, _, _, _, _, _, _, _, _, guid = ...
            if IsSafeStr(playerName) and IsSafeStr(guid) then
                local token = LookupByGUID(guid)
                StoreEntry(playerName, token, nil, guid)
            end
        elseif event == "PLAYER_TARGET_CHANGED" then
            ScanUnit("target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            ScanUnit("mouseover")
        elseif event == "PLAYER_FOCUS_CHANGED" then
            ScanUnit("focus")
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            local unit = ...
            if IsSafeStr(unit) then ScanUnit(unit) end
        elseif event == "UNIT_LEVEL" then
            local unit = ...
            if IsSafeStr(unit) then ScanUnit(unit) end
        elseif event == "PLAYER_LEVEL_UP" then
            local newLevel = ...
            local myName = _G.UnitName and _G.UnitName("player")
            local _, myClass = _G.UnitClass and _G.UnitClass("player")
            StoreEntry(myName, myClass, tonumber(newLevel), _G.UnitGUID and _G.UnitGUID("player"))
        elseif event == "GROUP_ROSTER_UPDATE" then
            ScanGroup()
        elseif event == "GUILD_ROSTER_UPDATE" then
            ScanGuild()
        elseif event == "FRIENDLIST_UPDATE" then
            ScanFriends()
        elseif event == "WHO_LIST_UPDATE" then
            ScanWho()
        elseif event == "PLAYER_ENTERING_WORLD" then
            if _G.IsInGuild and _G.IsInGuild() then
                if _G.C_GuildInfo and type(_G.C_GuildInfo.GuildRoster) == "function" then
                    pcall(_G.C_GuildInfo.GuildRoster)
                elseif type(_G.GuildRoster) == "function" then
                    pcall(_G.GuildRoster)
                end
            end
            if _G.C_FriendList and type(_G.C_FriendList.ShowFriends) == "function" then
                pcall(_G.C_FriendList.ShowFriends)
            end
            ScanGroup()
            ScanGuild()
            ScanFriends()
        elseif event == "PLAYER_LOGOUT" then
            TrimSavedCache(GetSavedCache())
        end
    end)
end
