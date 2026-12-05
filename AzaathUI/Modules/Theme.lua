--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Theme.lua
    Motor de Tema Global e Registros (F2):
      * Registros fracos (weak tables) de FontStrings, StatusBars e Frames
      * Aplicação em lotes (100 por tick) respeitando combate (InCombatLockdown)
      * Helpers de borda fina "hairline sandwich" (1px preto + 1px borda)
      * Resolução centralizada de cores de classe e de dispel
------------------------------------------------------------------------------]]

local _, Azaath = ...

local _G = _G
local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local next, unpack = next, unpack
local InCombatLockdown = InCombatLockdown

local BATCH_SIZE = 100
local BATCH_DELAY = 0.03

local BOLD_PAIR = {
    ptsans = "ptsansb",
    noto   = "notob",
    segoe  = "segoeb",
    cinzel = "cinzelb",
}

local STARTUP_BOLD = {}
local STARTUP_ITALIC
if Azaath.media then
    for _, k in ipairs({ "fontBold", "fontTitle", "fontTitleB", "fontCinzel", "fontDamage", "fontCard", "fontBDOB" }) do
        local p = Azaath.media[k]
        if type(p) == "string" and p ~= "" then STARTUP_BOLD[p:lower()] = true end
    end
    STARTUP_ITALIC = Azaath.media.fontItalic
end

Azaath.registry = Azaath.registry or {
    texts     = setmetatable({}, { __mode = "k" }),
    autoTexts = setmetatable({}, { __mode = "k" }),
    bars      = setmetatable({}, { __mode = "k" }),
    frames    = setmetatable({}, { __mode = "k" }),
}

local function ThemeDB()
    return (Azaath.db and Azaath.db.theme) or (Azaath.defaults and Azaath.defaults.theme) or {}
end

local function ResolveThemeFonts()
    local t = ThemeDB()
    local fk = t.font or "ptsans"
    local reg = Azaath:GetFont(fk)
    local boldKey = BOLD_PAIR[fk]
    local bold = boldKey and Azaath:GetFont(boldKey) or reg
    return reg, bold, fk
end

local function SyncMediaFonts()
    local reg, bold, fk = ResolveThemeFonts()
    local m = Azaath.media
    if m then
        m.font        = reg
        m.fontCardR   = reg
        m.fontBDO     = reg
        m.fontTitle   = reg
        m.fontCinzel  = reg
        m.fontDamageR = reg
        m.fontBold    = bold
        m.fontTitleB  = bold
        m.fontDamage  = bold
        m.fontCard    = bold
        m.fontBDOB    = bold
        if STARTUP_ITALIC and (fk == "ptsans" or fk == "imfell") then
            m.fontItalic = STARTUP_ITALIC
        else
            m.fontItalic = reg
        end
    end
    if bold then _G.DAMAGE_TEXT_FONT = bold end
    return reg, bold
end

local function IsBoldPath(path)
    if type(path) ~= "string" or path == "" then return false end
    local low = path:lower()
    if STARTUP_BOLD[low] then return true end
    return low:find("bold", 1, true) ~= nil or low:find("cinzel", 1, true) ~= nil
end

local function ApplyTextStyle(fs, opts)
    if not fs or not fs.SetFont then return end
    opts = opts or Azaath.registry.texts[fs] or {}
    local t = ThemeDB()
    local regPath, boldPath = ResolveThemeFonts()
    local fontPath
    if opts.fixedFont and opts.font then
        fontPath = opts.font
    elseif opts.fontKey then
        fontPath = Azaath:GetFont(opts.fontKey)
    elseif opts.bold then
        fontPath = boldPath
    else
        fontPath = regPath
    end
    local size = opts.size or t.fontSize or 12
    if opts.useGlobalSize then size = t.fontSize or size end
    local outline = opts.outline
    if outline == nil then outline = t.fontOutline or "OUTLINE" end
    local shadow = false
    if outline == "SHADOW" then
        outline = ""
        shadow = true
    elseif outline == "SHADOWOUTLINE" then
        outline = "OUTLINE"
        shadow = true
    elseif outline == "NONE" then
        outline = ""
    end
    local ok, applied = pcall(fs.SetFont, fs, fontPath, size, outline or "")
    if not ok or applied == false or not fs:GetFont() then
        pcall(fs.SetFont, fs, "Fonts\\ARIALN.TTF", size, outline or "")
    end
    if opts.shadow or shadow then
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.85)
    elseif opts.shadow == false then
        fs:SetShadowOffset(0, 0)
    end
end

local function ApplyAutoTextStyle(obj, meta)
    if not obj or not obj.SetFont or Azaath.registry.texts[obj] then return end
    if obj.IsForbidden and obj:IsForbidden() then return end
    local regPath, boldPath = ResolveThemeFonts()
    local fontPath = meta.bold and boldPath or regPath
    local ok, applied = pcall(obj.SetFont, obj, fontPath, meta.size, meta.flags or "")
    if not ok or applied == false or not (obj.GetFont and obj:GetFont()) then
        pcall(obj.SetFont, obj, "Fonts\\ARIALN.TTF", meta.size, meta.flags or "")
    end
end

function Azaath:RegisterText(fs, opts)
    if not fs then return fs end
    opts = opts or {}
    Azaath.registry.texts[fs] = opts
    ApplyTextStyle(fs, opts)
    return fs
end

local function ApplyBarStyle(bar, opts)
    if not bar or not bar.SetStatusBarTexture then return end
    opts = opts or Azaath.registry.bars[bar] or {}
    if opts.fixedTexture then return end
    local tex = Azaath:GetStatusBar(opts.texKey)
    pcall(bar.SetStatusBarTexture, bar, tex)
end

function Azaath:RegisterBar(bar, opts)
    if not bar then return bar end
    opts = opts or {}
    Azaath.registry.bars[bar] = opts
    ApplyBarStyle(bar, opts)
    return bar
end

local function ApplyFrameStyle(frame, opts)
    if not frame then return end
    opts = opts or Azaath.registry.frames[frame] or {}
    local t = ThemeDB()
    local hairline = (t.panelHairline ~= false) and (opts.hairline ~= false)
    if hairline and not frame._azHairline then
        local ib = CreateFrame("Frame", nil, frame)
        ib:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        ib:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        ib:SetFrameLevel(frame:GetFrameLevel())
        Azaath.SetBackdrop(ib, { edgeFile = Azaath.media.blank, edgeSize = 1 })
        ib:SetBackdropBorderColor(0, 0, 0, 0.92)
        frame._azHairline = ib
    end
    if frame._azHairline then
        frame._azHairline:SetShown(hairline)
    end
end

function Azaath:RegisterFrame(frame, opts)
    if not frame then return frame end
    opts = opts or {}
    Azaath.registry.frames[frame] = opts
    ApplyFrameStyle(frame, opts)
    return frame
end

Azaath.ElegancyColors = {
    bg     = { 0.06, 0.06, 0.075 },
    bgBar  = { 0.11, 0.11, 0.135 },
    border = { 0.00, 0.00, 0.00 },
    inner  = { 0.22, 0.22, 0.26 },
    slot   = { 0.08, 0.08, 0.10 },
}

function Azaath.SkinElegancyBox(frame, bgAlpha, br, bg, bb, ba, innerBorder)
    if not frame then return end
    local ec = Azaath.ElegancyColors
    local blank = (Azaath.media and Azaath.media.blank) or "Interface\\Buttons\\WHITE8X8"
    Azaath.SetBackdrop(frame, {
        bgFile = blank,
        edgeFile = blank,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(ec.bg[1], ec.bg[2], ec.bg[3], bgAlpha or 0.90)
    frame:SetBackdropBorderColor(br or ec.border[1], bg or ec.border[2], bb or ec.border[3], ba or 1.0)
    if innerBorder and not frame._azElegInner then
        local ib = CreateFrame("Frame", nil, frame)
        ib:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        ib:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        ib:SetFrameLevel(frame:GetFrameLevel())
        Azaath.SetBackdrop(ib, { edgeFile = blank, edgeSize = 1 })
        ib:SetBackdropBorderColor(ec.inner[1], ec.inner[2], ec.inner[3], 0.75)
        frame._azElegInner = ib
    end
end

function Azaath.SkinPanel(frame, bg, bgA, border, borderA, hairline)
    if not frame then return end
    if Azaath.IsElegancy and Azaath.IsElegancy() then
        Azaath.SkinElegancyBox(frame, bgA or 0.90, 0, 0, 0, 1, hairline ~= false)
        return
    end
    local c = Azaath.colors
    bg = bg or c.dark
    border = border or c.slate
    Azaath.SetBackdrop(frame, {
        bgFile = Azaath.media.blank,
        edgeFile = Azaath.media.blank,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bgA or 0.94)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], borderA or 0.75)
    Azaath:RegisterFrame(frame, { hairline = hairline ~= false })
end

-- Varredura em lotes para não travar o jogo ao atualizar centenas de elementos
local function RunBatched(tbl, fn)
    local items = {}
    for k, v in pairs(tbl) do
        items[#items + 1] = { k, v }
    end
    local total = #items
    if total == 0 then return end
    if total <= BATCH_SIZE or not (C_Timer and C_Timer.After) then
        for i = 1, total do
            fn(items[i][1], items[i][2])
        end
        return
    end
    local idx = 1
    local function Step()
        if InCombatLockdown and InCombatLockdown() then
            Azaath:RunOutOfCombat(Step)
            return
        end
        local stop = math.min(total, idx + BATCH_SIZE - 1)
        for i = idx, stop do
            fn(items[i][1], items[i][2])
        end
        idx = stop + 1
        if idx <= total then
            C_Timer.After(BATCH_DELAY, Step)
        end
    end
    Step()
end

local function TrackAutoObj(obj, autoTexts)
    if not obj or Azaath.registry.texts[obj] or autoTexts[obj] then return end
    if obj.IsForbidden and obj:IsForbidden() then return end
    if not (obj.GetFont and obj.SetFont) then return end
    local ok, curFont, curSize, curFlags = pcall(obj.GetFont, obj)
    if ok and curFont and curSize and curSize > 0 then
        autoTexts[obj] = {
            size  = curSize,
            flags = curFlags or "",
            bold  = IsBoldPath(curFont),
        }
    end
end

local function WalkFontTree(frame, visited, autoTexts)
    if not frame or visited[frame] then return end
    if frame.IsForbidden and frame:IsForbidden() then return end
    visited[frame] = true

    if frame.IsObjectType and (frame:IsObjectType("EditBox") or frame:IsObjectType("ScrollingMessageFrame")) then
        TrackAutoObj(frame, autoTexts)
    end

    if frame.GetRegions then
        local ok, regions = pcall(function() return { frame:GetRegions() } end)
        if ok and regions then
            for _, r in ipairs(regions) do
                if r and r.IsObjectType and r:IsObjectType("FontString") then
                    TrackAutoObj(r, autoTexts)
                end
            end
        end
    end

    if frame.GetChildren then
        local ok, children = pcall(function() return { frame:GetChildren() } end)
        if ok and children then
            for _, child in ipairs(children) do
                WalkFontTree(child, visited, autoTexts)
            end
        end
    end
end

local MODULE_FRAME_KEYS = { "frame", "win", "container", "bar", "panel", "mainFrame", "header" }

local function CollectAutoFontTargets()
    Azaath.registry.autoTexts = Azaath.registry.autoTexts or setmetatable({}, { __mode = "k" })
    local autoTexts = Azaath.registry.autoTexts
    local visited = {}

    if Azaath.root then
        WalkFontTree(Azaath.root, visited, autoTexts)
    end
    if Azaath.IterateModules then
        for _, mod in Azaath:IterateModules() do
            if type(mod) == "table" then
                for _, k in ipairs(MODULE_FRAME_KEYS) do
                    local f = mod[k]
                    if type(f) == "table" and f.GetObjectType then
                        WalkFontTree(f, visited, autoTexts)
                    end
                end
            end
        end
    end
    for k, v in pairs(_G) do
        if type(k) == "string" and k:sub(1, 6) == "Azaath" and type(v) == "table" and v.GetObjectType then
            WalkFontTree(v, visited, autoTexts)
        end
    end
    return autoTexts
end

function Azaath:ApplyTheme(kind)
    kind = kind or "all"
    if kind == "all" or kind == "font" then
        SyncMediaFonts()
        RunBatched(Azaath.registry.texts, ApplyTextStyle)
        local autoTexts = CollectAutoFontTargets()
        RunBatched(autoTexts, ApplyAutoTextStyle)
    end
    if kind == "all" or kind == "bar" then
        RunBatched(Azaath.registry.bars, ApplyBarStyle)
    end
    if kind == "all" or kind == "frame" then
        RunBatched(Azaath.registry.frames, ApplyFrameStyle)
    end
    if kind == "all" or kind == "colors" then
        if Azaath.ApplyAccent then Azaath:ApplyAccent() end
    end
end

function Azaath:ApplyFontToAll()
    local t = ThemeDB()
    Azaath:ApplyTheme("font")
    if Azaath.db and Azaath.db.chat then
        Azaath.db.chat.fontSize = math.max(10, math.min(20, t.fontSize or 13))
    end
    local chat = Azaath:GetModule("Chat")
    if chat and chat.RefreshStyle then pcall(chat.RefreshStyle, chat) end
    local uf = Azaath:GetModule("UnitFrames")
    if uf and uf.ApplyLayout and not (InCombatLockdown and InCombatLockdown()) then
        pcall(uf.ApplyLayout, uf)
    end
    local U = Azaath.ConfigUI
    if U and U.Relocalize and U.IsShown and U.IsShown() then U.Relocalize() end
end

function Azaath:ClassColor(classToken)
    local cc = classToken and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classToken]
    if cc and cc.r and cc.g and cc.b then
        return cc.r, cc.g, cc.b
    end
    local cream = Azaath.colors and Azaath.colors.cream
    if cream then return cream[1], cream[2], cream[3] end
    return 1, 1, 1
end

function Azaath:DispelColor(dispelType)
    local dc = ThemeDB().dispelColors
    local c = dispelType and dc and dc[dispelType]
    if c then return c[1], c[2], c[3] end
    return 0.6, 0.6, 0.6
end
