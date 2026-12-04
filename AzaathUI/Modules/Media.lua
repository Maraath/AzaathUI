--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Media.lua
    Catálogo central de mídia (fontes e texturas de barras) com validação e
    integração opcional ao LibSharedMedia-3.0.
------------------------------------------------------------------------------]]

local _, Azaath = ...

local _G = _G
local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local tsort = table.sort

local MEDIA = "Interface\\AddOns\\AzaathUI\\Media\\"

local FONT_CATALOG = {
    ptsans   = { path = MEDIA .. "Fonts\\PTSans-Regular.ttf",    label = "PT Sans" },
    ptsansb  = { path = MEDIA .. "Fonts\\PTSans-Bold.ttf",       label = "PT Sans Bold" },
    noto     = { path = MEDIA .. "Fonts\\NotoSans-Medium.ttf",   label = "Noto Sans" },
    notob    = { path = MEDIA .. "Fonts\\NotoSans-SemiBold.ttf", label = "Noto Sans Bold" },
    segoe    = { path = MEDIA .. "Fonts\\SegoeUI-Regular.ttf",   label = "Segoe UI" },
    segoeb   = { path = MEDIA .. "Fonts\\SegoeUI-Semibold.ttf",  label = "Segoe UI Semibold" },
    cinzel   = { path = MEDIA .. "Fonts\\Cinzel-Regular.ttf",    label = "Cinzel" },
    cinzelb  = { path = MEDIA .. "Fonts\\Cinzel-Bold.ttf",       label = "Cinzel Bold" },
    imfell   = { path = MEDIA .. "Fonts\\IMFell-Regular.ttf",    label = "IM Fell DW Pica" },
    imfelli  = { path = MEDIA .. "Fonts\\IMFell-Italic.ttf",     label = "IM Fell Italic" },
    blizz    = { path = "Fonts\\FRIZQT__.TTF",                   label = "Friz Quadrata (Blizzard)" },
    arialn   = { path = "Fonts\\ARIALN.TTF",                     label = "Arial Narrow" },
    morpheus = { path = "Fonts\\MORPHEUS.TTF",                   label = "Morpheus (Blizzard)" },
    skurri   = { path = "Fonts\\SKURRI.TTF",                     label = "Skurri (Blizzard)" },
}

local FONT_ORDER = {
    "ptsans", "ptsansb", "noto", "notob", "segoe", "segoeb",
    "cinzel", "cinzelb", "imfell", "imfelli", "blizz", "arialn",
    "morpheus", "skurri",
}

local BAR_CATALOG = {
    flat       = { path = "Interface\\Buttons\\WHITE8X8",              label = "Flat (Liso)",     labelEN = "Flat" },
    hudfill    = { path = MEDIA .. "UnitFrames\\HudFill",              label = "Azaath HUD",      labelEN = "Azaath HUD" },
    healthfill = { path = MEDIA .. "UnitFrames\\HealthFill",           label = "Azaath Degradê",  labelEN = "Azaath Gradient" },
    powerfill  = { path = MEDIA .. "UnitFrames\\PowerFill",            label = "Azaath Escovado", labelEN = "Azaath Brushed" },
    glass      = { path = MEDIA .. "UnitFrames\\ClassicGlassH",        label = "Vidro Clássico",  labelEN = "Classic Glass" },
}

local BAR_ORDER = { "flat", "hudfill", "healthfill", "powerfill", "glass" }

Azaath.Media = {
    fonts          = FONT_CATALOG,
    fontOrder      = FONT_ORDER,
    statusbars     = BAR_CATALOG,
    statusbarOrder = BAR_ORDER,
}

local probeFS
local validFontCache = {}

local function NormFontPath(p)
    return tostring(p or ""):gsub("/", "\\"):lower()
end

local function IsFontValid(path)
    if type(path) ~= "string" or path == "" then return false end
    local want = NormFontPath(path)
    if validFontCache[want] ~= nil then return validFontCache[want] end
    if not probeFS and UIParent then
        probeFS = UIParent:CreateFontString(nil, "BACKGROUND", "GameFontNormal")
        probeFS:Hide()
    end
    if not probeFS then return true end
    local sentinel = (want == "fonts\\arialn.ttf") and "Fonts\\FRIZQT__.TTF" or "Fonts\\ARIALN.TTF"
    pcall(probeFS.SetFont, probeFS, sentinel, 12, "")
    local ok, applied = pcall(probeFS.SetFont, probeFS, path, 12, "")
    local cur = ok and probeFS:GetFont()
    local curNorm = cur and NormFontPath(cur) or ""
    local sentNorm = NormFontPath(sentinel)
    local good = ok and (applied ~= false)
        and curNorm ~= ""
        and curNorm ~= sentNorm
        and ((applied == true or applied == 1) or curNorm == want or curNorm:find(want, 1, true) ~= nil)
    validFontCache[want] = good and true or false
    return validFontCache[want]
end
Azaath.IsFontValid = IsFontValid

function Azaath:GetFont(key)
    local t = Azaath.db and Azaath.db.theme
    key = key or (t and t.font) or "ptsans"
    local entry = FONT_CATALOG[key]
    if entry and IsFontValid(entry.path) then
        return entry.path
    end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM then
        local ok, lsmPath = pcall(LSM.Fetch, LSM, "font", key, true)
        if ok and lsmPath and IsFontValid(lsmPath) then
            return lsmPath
        end
    end
    if FONT_CATALOG.ptsans and IsFontValid(FONT_CATALOG.ptsans.path) then
        return FONT_CATALOG.ptsans.path
    end
    return "Fonts\\ARIALN.TTF"
end

function Azaath:GetStatusBar(key)
    local t = Azaath.db and Azaath.db.theme
    key = key or (t and t.statusbar) or "flat"
    local entry = BAR_CATALOG[key]
    if entry then return entry.path end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM then
        local ok, lsmPath = pcall(LSM.Fetch, LSM, "statusbar", key, true)
        if ok and lsmPath then return lsmPath end
    end
    return (Azaath.media and Azaath.media.blank) or "Interface\\Buttons\\WHITE8X8"
end

function Azaath:GetFontOptions()
    local map, order, seenPaths = {}, {}, {}
    for _, k in ipairs(FONT_ORDER) do
        local e = FONT_CATALOG[k]
        if e and IsFontValid(e.path) then
            map[k] = e.label
            order[#order + 1] = k
            seenPaths[NormFontPath(e.path)] = true
        end
    end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM and LSM.List and LSM.Fetch then
        local ok, list = pcall(LSM.List, LSM, "font")
        if ok and type(list) == "table" then
            local extra = {}
            for _, name in ipairs(list) do
                if not map[name] then
                    local okF, lsmPath = pcall(LSM.Fetch, LSM, "font", name, true)
                    if okF and lsmPath and IsFontValid(lsmPath) then
                        local norm = NormFontPath(lsmPath)
                        if not seenPaths[norm] then
                            seenPaths[norm] = true
                            extra[#extra + 1] = name
                        end
                    end
                end
            end
            tsort(extra)
            for _, name in ipairs(extra) do
                map[name] = name
                order[#order + 1] = name
            end
        end
    end
    return map, order
end

function Azaath:GetStatusBarOptions()
    local map, order = {}, {}
    for _, k in ipairs(BAR_ORDER) do
        local e = BAR_CATALOG[k]
        if e then
            map[k] = Azaath.L and Azaath.L(e.label, e.labelEN or e.label) or e.label
            order[#order + 1] = k
        end
    end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM and LSM.List then
        local ok, list = pcall(LSM.List, LSM, "statusbar")
        if ok and type(list) == "table" then
            local extra = {}
            for _, name in ipairs(list) do
                if not map[name] then
                    local dup = false
                    for _, k in ipairs(order) do
                        if map[k] == name then dup = true; break end
                    end
                    if not dup then extra[#extra + 1] = name end
                end
            end
            tsort(extra)
            for _, name in ipairs(extra) do
                map[name] = name
                order[#order + 1] = name
            end
        end
    end
    return map, order
end
