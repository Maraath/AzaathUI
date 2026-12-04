--[[----------------------------------------------------------------------------
    AzaathUI - Modules/TagsCatalog.lua
    Catálogo nativo de tags (F3) com guarda para valores secretos em combate.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local Tags = Azaath.Tags
local SECRET = Tags and Tags.SECRET

local floor, format, tostring = math.floor, string.format, tostring
local UnitName = UnitName
local UnitHealth, UnitHealthMax = UnitHealth, UnitHealthMax
local UnitPower, UnitPowerMax, UnitPowerType = UnitPower, UnitPowerMax, UnitPowerType
local UnitClass, UnitLevel, UnitClassification = UnitClass, UnitLevel, UnitClassification
local UnitIsDead, UnitIsGhost, UnitIsConnected, UnitIsAFK = UnitIsDead, UnitIsGhost, UnitIsConnected, UnitIsAFK
local UnitIsResting = UnitIsResting
local UnitIsPlayer, UnitReaction = UnitIsPlayer, UnitReaction
local GetGuildInfo = GetGuildInfo

local function Safe(v)
    if Azaath.IsSecret and Azaath.IsSecret(v) then return nil, true end
    return v, false
end

local function ShortNum(v)
    if v >= 1e6 then return format("%.1fm", v / 1e6) end
    if v >= 1e4 then return format("%.1fk", v / 1e3) end
    return tostring(floor(v + 0.5))
end

local function TruncName(s, maxLen)
    if type(s) ~= "string" then return "" end
    if #s <= maxLen then return s end
    return s:sub(1, maxLen)
end

local function HexRGB(r, g, b)
    return format("|cff%02x%02x%02x", floor((r or 1) * 255 + 0.5), floor((g or 1) * 255 + 0.5), floor((b or 1) * 255 + 0.5))
end

local HP_EVENTS = "UNIT_HEALTH UNIT_MAXHEALTH UNIT_CONNECTION PLAYER_ENTERING_WORLD PLAYER_TARGET_CHANGED"
local PWR_EVENTS = "UNIT_POWER_UPDATE UNIT_MAXPOWER UNIT_DISPLAYPOWER UNIT_MANA UNIT_RAGE UNIT_ENERGY PLAYER_TARGET_CHANGED"
local INFO_EVENTS = "UNIT_NAME_UPDATE UNIT_LEVEL UNIT_CLASSIFICATION_CHANGED PLAYER_TARGET_CHANGED GROUP_ROSTER_UPDATE"

-- Vida ------------------------------------------------------------------------
Azaath:AddTag("health:cur", HP_EVENTS, function(u)
    local cur, sec = Safe(UnitHealth(u))
    if sec then return SECRET end
    return cur and Azaath.Thousands(cur) or ""
end, "health", "tag.health:cur")
if Tags and Tags.methods then
    Tags.methods["health:current"] = Tags.methods["health:cur"]
    Tags.compiled = {}
end

Azaath:AddTag("health:max", HP_EVENTS, function(u)
    local m, sec = Safe(UnitHealthMax(u))
    if sec then return SECRET end
    return m and Azaath.Thousands(m) or ""
end, "health", "tag.health:max")

Azaath:AddTag("health:current:short", HP_EVENTS, function(u)
    local cur, sec = Safe(UnitHealth(u))
    if sec then return SECRET end
    return cur and ShortNum(cur) or ""
end, "health", "tag.health:current:short")

Azaath:AddTag("health:percent", HP_EVENTS, function(u)
    local cur, s1 = Safe(UnitHealth(u))
    local m, s2 = Safe(UnitHealthMax(u))
    if s1 or s2 then return SECRET end
    if not cur or not m or m <= 0 then return "0%" end
    return floor(cur / m * 100 + 0.5) .. "%"
end, "health", "tag.health:percent")

Azaath:AddTag("health:deficit", HP_EVENTS, function(u)
    local cur, s1 = Safe(UnitHealth(u))
    local m, s2 = Safe(UnitHealthMax(u))
    if s1 or s2 then return SECRET end
    if not cur or not m or cur >= m then return "" end
    return "-" .. ShortNum(m - cur)
end, "health", "tag.health:deficit")

Azaath:AddTag("health:current-percent", HP_EVENTS, function(u)
    local cur, s1 = Safe(UnitHealth(u))
    local m, s2 = Safe(UnitHealthMax(u))
    if s1 or s2 then return SECRET end
    if not cur or not m or m <= 0 then return "" end
    return ShortNum(cur) .. " (" .. floor(cur / m * 100 + 0.5) .. "%)"
end, "health", "tag.health:current-percent")

Azaath:AddTag("healthcolor", HP_EVENTS, function(u)
    local cur, s1 = Safe(UnitHealth(u))
    local m, s2 = Safe(UnitHealthMax(u))
    if s1 or s2 then return SECRET end
    if not cur or not m or m <= 0 then return "|cffffffff" end
    local pct = cur / m
    if pct > 0.6 then return HexRGB(0.35, 0.88, 0.42)
    elseif pct > 0.3 then return HexRGB(0.96, 0.80, 0.25)
    else return HexRGB(0.90, 0.25, 0.22) end
end, "health", "tag.healthcolor")

-- Poder / Recurso -------------------------------------------------------------
Azaath:AddTag("power:cur", PWR_EVENTS, function(u)
    local cur, sec = Safe(UnitPower(u))
    if sec then return SECRET end
    return cur and ShortNum(cur) or ""
end, "power", "tag.power:cur")

Azaath:AddTag("power:max", PWR_EVENTS, function(u)
    local m, sec = Safe(UnitPowerMax(u))
    if sec then return SECRET end
    return m and ShortNum(m) or ""
end, "power", "tag.power:max")

Azaath:AddTag("power:percent", PWR_EVENTS, function(u)
    local cur, s1 = Safe(UnitPower(u))
    local m, s2 = Safe(UnitPowerMax(u))
    if s1 or s2 then return SECRET end
    if not cur or not m or m <= 0 then return "" end
    return floor(cur / m * 100 + 0.5) .. "%"
end, "power", "tag.power:percent")

Azaath:AddTag("mana:percent", PWR_EVENTS, function(u)
    local ptype = UnitPowerType and UnitPowerType(u)
    if ptype ~= 0 then return "" end
    local cur, s1 = Safe(UnitPower(u, 0))
    local m, s2 = Safe(UnitPowerMax(u, 0))
    if s1 or s2 then return SECRET end
    if not cur or not m or m <= 0 then return "" end
    return floor(cur / m * 100 + 0.5) .. "%"
end, "power", "tag.mana:percent")

local PWR_HEX = {
    [0] = "|cff3a7de0", [1] = "|cffe0332e", [2] = "|cffe08a38",
    [3] = "|cffe6c838", [6] = "|cff26b8e0", [8] = "|cff8d4db3",
}
Azaath:AddTag("powercolor", PWR_EVENTS, function(u)
    local ptype = UnitPowerType and UnitPowerType(u)
    return PWR_HEX[ptype] or "|cffffffff"
end, "power", "tag.powercolor")

-- Identidade ------------------------------------------------------------------
Azaath:AddTag("name", INFO_EVENTS, function(u)
    local n, sec = Safe(UnitName(u))
    if sec then return SECRET end
    return n or ""
end, "identity", "tag.name")

Azaath:AddTag("name:veryshort", INFO_EVENTS, function(u)
    local n, sec = Safe(UnitName(u))
    if sec then return SECRET end
    return TruncName(n, 6)
end, "identity", "tag.name:veryshort")

Azaath:AddTag("name:short", INFO_EVENTS, function(u)
    local n, sec = Safe(UnitName(u))
    if sec then return SECRET end
    return TruncName(n, 10)
end, "identity", "tag.name:short")

Azaath:AddTag("name:medium", INFO_EVENTS, function(u)
    local n, sec = Safe(UnitName(u))
    if sec then return SECRET end
    return TruncName(n, 16)
end, "identity", "tag.name:medium")

Azaath:AddTag("name:long", INFO_EVENTS, function(u)
    local n, sec = Safe(UnitName(u))
    if sec then return SECRET end
    return TruncName(n, 24)
end, "identity", "tag.name:long")

Azaath:AddTag("class", INFO_EVENTS, function(u)
    local loc, _, sec = UnitClass(u)
    if Azaath.IsSecret and Azaath.IsSecret(loc) then return SECRET end
    return loc or ""
end, "identity", "tag.class")

Azaath:AddTag("classcolor", INFO_EVENTS, function(u)
    if UnitIsPlayer and UnitIsPlayer(u) then
        local _, cls = UnitClass(u)
        if Azaath.IsSecret and Azaath.IsSecret(cls) then return SECRET end
        local r, g, b = Azaath:ClassColor(cls)
        return HexRGB(r, g, b)
    end
    local react = UnitReaction and UnitReaction(u, "player")
    if react and react <= 3 then return HexRGB(0.82, 0.25, 0.20)
    elseif react == 4 then return HexRGB(0.95, 0.80, 0.20)
    elseif react and react >= 5 then return HexRGB(0.35, 0.78, 0.35) end
    return "|cffe8e2d4"
end, "identity", "tag.classcolor")

Azaath:AddTag("guild", INFO_EVENTS, function(u)
    if not (GetGuildInfo and UnitIsPlayer and UnitIsPlayer(u)) then return "" end
    local g = Safe(GetGuildInfo(u))
    return g and ("<" .. g .. ">") or ""
end, "identity", "tag.guild")

-- Nível & Classificação -------------------------------------------------------
local CLASSIF_SHORT = { elite = "+", rareelite = "R+", rare = "R", worldboss = "B" }

Azaath:AddTag("level", INFO_EVENTS, function(u)
    local lvl, sec = Safe(UnitLevel(u))
    if sec then return SECRET end
    return (lvl and lvl > 0) and tostring(lvl) or "??"
end, "level", "tag.level")

Azaath:AddTag("smartlevel", INFO_EVENTS, function(u)
    local lvl, sec = Safe(UnitLevel(u))
    if sec then return SECRET end
    local cls = Safe(UnitClassification and UnitClassification(u))
    local sfx = (cls and CLASSIF_SHORT[cls]) or ""
    if not lvl or lvl <= 0 then return "??" .. sfx end
    return tostring(lvl) .. sfx
end, "level", "tag.smartlevel")

Azaath:AddTag("difficultycolor", INFO_EVENTS, function(u)
    local lvl, sec = Safe(UnitLevel(u))
    if sec then return SECRET end
    if not lvl or lvl <= 0 then return "|cffff3322" end
    local fn = GetQuestDifficultyColor or GetDifficultyColor
    local dc = fn and fn(lvl)
    if dc then return HexRGB(dc.r, dc.g, dc.b) end
    return "|cffffffff"
end, "level", "tag.difficultycolor")

Azaath:AddTag("shortclassification", INFO_EVENTS, function(u)
    local cls, sec = Safe(UnitClassification and UnitClassification(u))
    if sec then return SECRET end
    return (cls and CLASSIF_SHORT[cls]) or ""
end, "level", "tag.shortclassification")

-- Status & Grupo --------------------------------------------------------------
Azaath:AddTag("status", "UNIT_HEALTH UNIT_CONNECTION PLAYER_FLAGS_CHANGED PLAYER_UPDATE_RESTING PLAYER_TARGET_CHANGED", function(u)
    if UnitIsConnected and not UnitIsConnected(u) then return "Offline" end
    if UnitIsGhost and UnitIsGhost(u) then return Azaath.L("Fantasma", "Ghost") end
    if UnitIsDead and UnitIsDead(u) then return Azaath.L("Morto", "Dead") end
    if UnitIsAFK and UnitIsAFK(u) then return "AFK" end
    if u == "player" and UnitIsResting and UnitIsResting(u) then return Azaath.L("Descanso", "Resting") end
    return ""
end, "status", "tag.status")

Azaath:AddTag("dead", HP_EVENTS, function(u)
    if UnitIsGhost and UnitIsGhost(u) then return Azaath.L("Fantasma", "Ghost") end
    if UnitIsDead and UnitIsDead(u) then return Azaath.L("Morto", "Dead") end
    return ""
end, "status", "tag.dead")

Azaath:AddTag("offline", "UNIT_CONNECTION PLAYER_TARGET_CHANGED", function(u)
    return (UnitIsConnected and not UnitIsConnected(u)) and "Offline" or ""
end, "status", "tag.offline")

Azaath:AddTag("target", "UNIT_TARGET PLAYER_TARGET_CHANGED", function(u)
    local t = Safe(UnitName(u .. "target"))
    return t or ""
end, "status", "tag.target")

Azaath:AddTag("mouseover", "", function() return "" end, "status", "tag.mouseover")
