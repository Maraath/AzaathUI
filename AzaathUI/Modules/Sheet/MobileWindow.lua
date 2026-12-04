--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Sheet/MobileWindow.lua
    Versão dedicada para modo janela ("mobile"): janela média retangular (920x600)
    com visual autêntico do AzaathUI (StageBackdrop, NavFlare, ItemPowerOrb,
    medalhões circulares com aura e o card real Atributos & Combate).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.SheetUI
local _G, floor, format, ipairs = _G, math.floor, string.format, ipairs
local max, min, pairs, pcall, select, sin, cos, sqrt, tostring, type = math.max, math.min, pairs, pcall, select, math.sin, math.cos, math.sqrt, tostring, type

local M = U.M
local MEDIA_ROOT = U.MEDIA_ROOT
local SHEET_MEDIA = U.SHEET_MEDIA
local MAP_MEDIA = U.MAP_MEDIA
local INV_MEDIA = U.INV_MEDIA
local UF_MEDIA = U.UF_MEDIA

local WIN_W, WIN_H = 950, 620
local HEADER_H = 52
local NAV_H = 36
local PAD = 10
local CONTENT_W = WIN_W - PAD * 2
local CONTENT_H = WIN_H - HEADER_H - NAV_H - PAD - 8

local MAIN_TABS = {
    { key = "character",   pt = "Santuário",  en = "Sanctuary" },
    { key = "spellbook",   pt = "Grimório",   en = "Grimoire" },
    { key = "talents",     pt = "Talentos",   en = "Talents" },
    { key = "professions", pt = "Profissões", en = "Professions" },
    { key = "drops",       pt = "Relicário",  en = "Reliquary" },
    { key = "dungeons",    pt = "Masmorras",  en = "Dungeons" },
}

local EXTRA_TABS = {
    { key = "reputation", pt = "Reputação", en = "Reputation" },
    { key = "skills",     pt = "Perícias",  en = "Skills" },
    { key = "pvp",        pt = "Gladiador", en = "Gladiator" },
    { key = "currency",   pt = "Tesouro",   en = "Treasury" },
    { key = "stats",      pt = "Crônicas",  en = "Chronicles" },
}

local mob = {
    W = WIN_W, H = WIN_H, CW = CONTENT_W, CH = CONTENT_H,
    builders = {},
    refreshers = {},
    relocalizers = {},
    pages = {},
}
U.mob = mob

--------------------------------------------------------------------------------
-- Primitivas Visuais Azaath (1.0x nativo)
--------------------------------------------------------------------------------
local function DropsH()
    local sd = Azaath:GetModule("SheetDrops")
    return sd and sd.H
end

local function MakeText(parent, font, size, col, justify, wrap)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font or Azaath.media.font, size or 12, "")
    local c = col or Azaath.colors.cream
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetShadowOffset(1.2, -1.2)
    fs:SetShadowColor(0, 0, 0, 0.92)
    if wrap ~= nil then fs:SetWordWrap(wrap) end
    return fs
end

local function MakePanel(parent, w, h, skinKey, scale, bgAlpha)
    local f = CreateFrame("Frame", nil, parent)
    if w and h then f:SetSize(w, h) end
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetPoint("TOPLEFT", 5, -5); bg:SetPoint("BOTTOMRIGHT", -5, 5)
    bg:SetTexture(Azaath.media.blank)
    bg:SetVertexColor(0.015, 0.028, 0.052, bgAlpha or 0.86)
    f._bg = bg

    local H = DropsH()
    if H and H.Skin then
        f.skin = H.Skin(f, skinKey or "DropPanel", scale or 0.50, "BORDER", 1)
    else
        local bc = { 0.65, 0.58, 0.40, 0.55 }
        for _, pts in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local t = f:CreateTexture(nil, "BORDER")
            t:SetTexture(Azaath.media.blank); t:SetVertexColor(bc[1], bc[2], bc[3], bc[4])
            t:SetPoint(pts[1], f, pts[1]); t:SetPoint(pts[2], f, pts[2])
            if pts[3] then t:SetHeight(1) else t:SetWidth(1) end
        end
    end
    return f
end

local function MakeAzaathButton(parent, label, w, h, onClick, gold)
    local c, media = Azaath.colors, Azaath.media
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 100, h or 26)
    local H = DropsH()
    if H and H.Skin then
        b.skin = H.Skin(b, gold and "BtnGold" or "PillN", min(0.65, (h or 26) / 54), "BACKGROUND", 1)
        if not gold then b.skin:SetColor(0.75, 0.90, 1.0, 0.95) end
    else
        b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(b); b.bg:SetTexture(media.blank)
        b.bg:SetVertexColor(0.06, 0.11, 0.18, 0.92)
    end
    b.beam = b:CreateTexture(nil, "OVERLAY")
    b.beam:SetTexture(UF_MEDIA .. "ClassicGlassH"); b.beam:SetBlendMode("ADD")
    b.beam:SetHeight(2); b.beam:SetPoint("BOTTOMLEFT", 6, 1); b.beam:SetPoint("BOTTOMRIGHT", -6, 1)
    b.beam:SetVertexColor(gold and 1 or 0.45, gold and 0.82 or 0.92, gold and 0.35 or 1.0, 0)

    b.text = MakeText(b, media.fontTitleB, 11, gold and { 1, 0.94, 0.78 } or c.cream, "CENTER", false)
    b.text:SetPoint("CENTER", 0, 0); b.text:SetText(label or "")
    b.enabledLook = true

    function b:SetEnabledLook(on)
        self.enabledLook = on and true or false
        self:SetAlpha(self.enabledLook and 1 or 0.42)
    end
    b:SetScript("OnEnter", function(self)
        if not self.enabledLook then return end
        if self.skin and not gold then self.skin:Apply("PillA"); self.skin:SetColor(1, 1, 1, 1) end
        self.beam:SetAlpha(0.85)
        self.text:SetTextColor(1, 1, 1)
    end)
    b:SetScript("OnLeave", function(self)
        if self.skin and not gold then self.skin:Apply("PillN"); self.skin:SetColor(0.75, 0.90, 1.0, 0.95) end
        self.beam:SetAlpha(0)
        self.text:SetTextColor(gold and 1 or c.cream[1], gold and 0.94 or c.cream[2], gold and 0.78 or c.cream[3])
    end)
    b:SetScript("OnClick", function(self, btn)
        if not self.enabledLook then return end
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        if onClick then onClick(self, btn) end
    end)
    return b
end

local function MakePill(parent, label, w, h, onClick)
    local media = Azaath.media
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 90, h or 24)
    local H = DropsH()
    if H and H.Skin then
        b.skin = H.Skin(b, "PillN", min(0.60, (h or 24) / 54), "BACKGROUND", 1)
        b.skin:SetColor(0.70, 0.88, 1.0, 0.92)
    else
        b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(b); b.bg:SetTexture(media.blank)
        b.bg:SetVertexColor(0.05, 0.08, 0.14, 0.88)
    end
    b.beam = b:CreateTexture(nil, "OVERLAY")
    b.beam:SetTexture(UF_MEDIA .. "ClassicGlassH"); b.beam:SetBlendMode("ADD")
    b.beam:SetHeight(2); b.beam:SetPoint("BOTTOMLEFT", 6, 1); b.beam:SetPoint("BOTTOMRIGHT", -6, 1)
    b.beam:SetVertexColor(0.45, 0.92, 1.0, 0)

    b.text = MakeText(b, media.fontBold, 11, { 0.72, 0.80, 0.88 }, "CENTER", false)
    b.text:SetPoint("CENTER", 0, 0); b.text:SetText(label or "")

    function b:SetActive(on, col)
        self.active = on and true or false
        local c = col or { 0.42, 0.92, 1.0 }
        if self.skin then
            self.skin:Apply(self.active and "PillA" or "PillN")
            self.skin:SetColor(self.active and 1 or 0.70, self.active and 1 or 0.88, self.active and 1 or 1.0, 0.95)
        elseif self.bg then
            self.bg:SetVertexColor(self.active and 0.08 or 0.05, self.active and 0.18 or 0.08, self.active and 0.28 or 0.14, 0.92)
        end
        self.text:SetTextColor(self.active and 1 or 0.72, self.active and 0.97 or 0.80, self.active and 0.86 or 0.88)
        self.beam:SetVertexColor(c[1], c[2], c[3], self.active and 0.95 or 0)
    end
    b:SetScript("OnEnter", function(self)
        if not self.active then self.text:SetTextColor(0.95, 0.98, 1.0) end
    end)
    b:SetScript("OnLeave", function(self)
        if not self.active then self.text:SetTextColor(0.72, 0.80, 0.88) end
    end)
    b:SetScript("OnClick", function(self, btn)
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        if onClick then onClick(self, btn) end
    end)
    return b
end

local function MakeSearchBox(parent, w, h, placeholder, onChange)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h or 26)
    local H = DropsH()
    if H and H.Skin then
        f.skin = H.Skin(f, "Search", (h or 26) / 70, "BACKGROUND", 1)
    else
        local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(f); bg:SetTexture(Azaath.media.blank)
        bg:SetVertexColor(0.02, 0.04, 0.08, 0.9)
    end
    local eb = CreateFrame("EditBox", nil, f)
    eb:SetPoint("TOPLEFT", 12, -2); eb:SetPoint("BOTTOMRIGHT", -22, 2)
    eb:SetAutoFocus(false); eb:SetFont(Azaath.media.font, 11.5, ""); eb:SetTextColor(0.96, 0.95, 0.90)

    local ph = MakeText(eb, Azaath.media.font, 11, { 0.52, 0.58, 0.66 }, "LEFT", false)
    ph:SetPoint("LEFT", 2, 0); ph:SetText(placeholder or Azaath.L("Buscar...", "Search..."))
    f.ph = ph

    local clr = CreateFrame("Button", nil, f)
    clr:SetSize(18, 18); clr:SetPoint("RIGHT", -6, 0)
    clr.txt = MakeText(clr, Azaath.media.fontBold, 11, { 0.65, 0.72, 0.78 }, "CENTER", false)
    clr.txt:SetPoint("CENTER"); clr.txt:SetText("x"); clr:Hide()
    clr:SetScript("OnClick", function() eb:SetText(""); eb:ClearFocus() end)

    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == ""); clr:SetShown(txt ~= "")
        if onChange then onChange(txt) end
    end)
    f.edit = eb
    return f
end

local function MakeScroll(parent, w, h, step)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(w, h)
    local sf = CreateFrame("ScrollFrame", nil, holder)
    sf:SetPoint("TOPLEFT", 0, 0); sf:SetPoint("BOTTOMRIGHT", -8, 0); sf:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(w - 10, 1); sf:SetScrollChild(child)

    local track = holder:CreateTexture(nil, "BORDER")
    track:SetTexture(UF_MEDIA .. "HealthFill"); track:SetVertexColor(0.12, 0.20, 0.30, 0.40)
    track:SetWidth(3); track:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -2, -4); track:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -2, 4)

    local thumb = holder:CreateTexture(nil, "ARTWORK")
    thumb:SetTexture(UF_MEDIA .. "HealthFill"); thumb:SetVertexColor(0.42, 0.88, 1.0, 0.88)
    thumb:SetWidth(3)

    local Num = U.Num
    local sc = { holder = holder, scroll = sf, child = child, track = track, thumb = thumb, w = w - 10, h = h, curScroll = 0 }
    function sc:Update(contentH)
        if contentH then self.child:SetHeight(max(1, contentH)) end
        self.scroll:UpdateScrollChildRect()
        local vh = Num(self.scroll:GetHeight(), self.h)
        local ch = Num(self.child:GetHeight(), 1)
        local range = max(0, ch - vh)
        local cur = min(range, max(0, Num(self.scroll:GetVerticalScroll(), self.curScroll or 0)))
        self.curScroll = cur
        self.scroll:SetVerticalScroll(cur)
        if range <= 1 then
            self.track:Hide(); self.thumb:Hide()
        else
            self.track:Show(); self.thumb:Show()
            local th = max(24, (vh - 8) * (vh / ch))
            self.thumb:SetHeight(th); self.thumb:ClearAllPoints()
            self.thumb:SetPoint("TOPRIGHT", self.track, "TOPRIGHT", 0, -(vh - 8 - th) * (cur / range))
        end
    end
    function sc:Top() self.curScroll = 0; self.scroll:SetVerticalScroll(0); self:Update() end
    sf:SetScript("OnMouseWheel", function(self, delta)
        delta = Num(delta, 0)
        if delta == 0 then return end
        local ch = Num(sc.child:GetHeight(), 1)
        local vh = Num(self:GetHeight(), sc.h)
        local range = max(0, Num(self:GetVerticalScrollRange(), ch - vh))
        local cur = Num(self:GetVerticalScroll(), sc.curScroll or 0)
        local nxt = min(range, max(0, cur - delta * (step or 42)))
        sc.curScroll = nxt
        self:SetVerticalScroll(nxt)
        sc:Update()
    end)
    return sc
end

mob.MakeText = MakeText
mob.MakePanel = MakePanel
mob.MakeButton = MakeAzaathButton
mob.MakePill = MakePill
mob.MakeSearchBox = MakeSearchBox
mob.MakeScroll = MakeScroll

--------------------------------------------------------------------------------
-- Página 1: Santuário (Altar Compacto Real + Medalhões + Códice sem Rolagem)
--------------------------------------------------------------------------------
local function MakeCodexHeader(parent, x, y, w, text)
    local fs = MakeText(parent, Azaath.media.fontTitleB, 10.5, { 0.88, 0.86, 0.78 }, "CENTER", false)
    fs:SetPoint("TOP", parent, "TOPLEFT", x + w * 0.5, y)
    fs:SetText(text)
    local l = parent:CreateTexture(nil, "BORDER")
    l:SetTexture(SHEET_MEDIA .. "AttrHeaderLine"); l:SetBlendMode("ADD")
    l:SetHeight(6); l:SetPoint("LEFT", parent, "TOPLEFT", x, y - 6); l:SetPoint("RIGHT", fs, "LEFT", -6, 0)
    l:SetVertexColor(0.55, 0.82, 0.96, 0.45)
    local r = parent:CreateTexture(nil, "BORDER")
    r:SetTexture(SHEET_MEDIA .. "AttrHeaderLine"); r:SetBlendMode("ADD")
    r:SetHeight(6); r:SetTexCoord(1, 0, 0, 1)
    r:SetPoint("LEFT", fs, "RIGHT", 6, 0); r:SetPoint("RIGHT", parent, "TOPLEFT", x + w, y - 6)
    r:SetVertexColor(0.55, 0.82, 0.96, 0.45)
    return fs
end

local function AddBarFrame(parent, x, y, w, h, relToParent)
    local b = CreateFrame("Frame", nil, parent)
    if relToParent then b:SetPoint("TOPLEFT", -2, 2); b:SetPoint("BOTTOMRIGHT", 2, -2)
    else b:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 2, y + 2); b:SetSize(w + 4, h + 4) end
    b:SetFrameLevel(max(0, parent:GetFrameLevel()))
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b); bg:SetTexture(Azaath.media.blank); bg:SetVertexColor(0.012, 0.022, 0.044, 0.94)
    local rc = { 0.28, 0.40, 0.54, 0.78 }
    for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local ln = b:CreateTexture(nil, "BORDER")
        ln:SetTexture(Azaath.media.blank); ln:SetVertexColor(rc[1], rc[2], rc[3], rc[4])
        ln:SetPoint(p[1], b, p[1]); ln:SetPoint(p[2], b, p[2])
        if p[3] then ln:SetHeight(1) else ln:SetWidth(1) end
    end
    local gloss = b:CreateTexture(nil, "BORDER", nil, 1)
    gloss:SetTexture(UF_MEDIA .. "ClassicGlassH"); gloss:SetBlendMode("ADD")
    gloss:SetPoint("TOPLEFT", 1, -1); gloss:SetPoint("TOPRIGHT", -1, -1); gloss:SetHeight(2)
    gloss:SetVertexColor(0.45, 0.80, 1.0, 0.22)
    return b
end

local function MakeCodexFill(parent, x, y, bw, h, capW, bodyTex, capTex, isStatusBar)
    if isStatusBar then
        local sb = CreateFrame("StatusBar", nil, parent)
        sb:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); sb:SetSize(bw, h)
        sb:SetStatusBarTexture(bodyTex); sb:SetMinMaxValues(0, 1); sb:SetValue(0)
        local bg = sb:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT", -2, 2); bg:SetPoint("BOTTOMRIGHT", capW + 2, -2)
        bg:SetTexture(Azaath.media.blank); bg:SetVertexColor(0.012, 0.022, 0.044, 0.94)
        for _, p in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local ln = sb:CreateTexture(nil, "BORDER")
            ln:SetTexture(Azaath.media.blank); ln:SetVertexColor(0.28, 0.40, 0.54, 0.78)
            ln:SetPoint(p[1], bg, p[1]); ln:SetPoint(p[2], bg, p[2])
            if p[3] then ln:SetHeight(1) else ln:SetWidth(1) end
        end
        local cap = sb:CreateTexture(nil, "ARTWORK")
        cap:SetTexture(capTex); cap:SetSize(capW, h)
        cap:SetPoint("TOPLEFT", sb:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
        sb.cap = cap
        function sb:SetFillTextures(bt, ct)
            self:SetStatusBarTexture(bt)
            self.cap:ClearAllPoints()
            self.cap:SetPoint("TOPLEFT", self:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
            self.cap:SetTexture(ct)
        end
        function sb:SetFillColor(r, g, b)
            self:SetStatusBarColor(r, g, b); self.cap:SetVertexColor(r, g, b)
        end
        return sb
    end
    local f = { bodyW = bw }
    AddBarFrame(parent, x, y, bw + capW, h, false)
    f.body = parent:CreateTexture(nil, "ARTWORK"); f.body:SetTexture(bodyTex)
    f.body:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); f.body:SetHeight(h)
    f.cap = parent:CreateTexture(nil, "ARTWORK"); f.cap:SetTexture(capTex)
    f.cap:SetSize(capW, h); f.cap:SetPoint("TOPLEFT", f.body, "TOPRIGHT", 0, 0)
    function f:SetRatio(ratio)
        ratio = max(0, min(1, ratio or 0))
        if ratio <= 0 then self.body:Hide(); self.cap:Hide(); return end
        local w = max(1, ratio * self.bodyW)
        self.body:SetWidth(w); self.body:SetTexCoord(0, w / self.bodyW, 0, 1)
        self.body:Show(); self.cap:Show()
    end
    f:SetRatio(0)
    return f
end

local function BuildMobileAltar(page, leftW, slots)
    local media = Azaath.media
    local charMod = U.Char and U.Char()
    local S = U.SANCT or {
        altar = { 790, 762 }, feet = 772,
        flow = { x = 100, y = 260, w = 1340, h = 750, fw = 670, fh = 375, cellW = 680, cellH = 376, cols = 3, frames = 8, speed = 0.55 },
    }

    local leftBox = MakePanel(page, leftW, CONTENT_H, "DropPanel", 0.45, 0)
    leftBox:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    leftBox:SetClipsChildren(true)
    if leftBox.skin and leftBox.skin.SetCenterAlpha then leftBox.skin:SetCenterAlpha(0) end
    if leftBox._bg then leftBox._bg:SetAlpha(0) end

    local artCrop = CreateFrame("Frame", nil, leftBox)
    artCrop:SetPoint("TOPLEFT", 4, -4); artCrop:SetPoint("BOTTOMRIGHT", -4, 4)
    artCrop:SetFrameLevel(leftBox:GetFrameLevel())
    artCrop:SetClipsChildren(true)

    local inW, inH = leftW - 8, CONTENT_H - 8
    local y0, y1 = 52, 1085
    local k = inH / (y1 - y0)
    local wArt = inW / k
    local x0 = 775 - wArt * 0.5
    local x1 = 775 + wArt * 0.5
    local function MapX(cx) return (cx - x0) * k end
    local function MapY(cy) return -(cy - y0) * k end

    local sbg = artCrop:CreateTexture(nil, "BACKGROUND", nil, -1)
    sbg:SetAllPoints(artCrop)
    sbg:SetTexture(SHEET_MEDIA .. "SanctuaryBG")
    sbg:SetTexCoord(x0 / 2048, x1 / 2048, y0 / 2048, y1 / 2048)
    sbg:SetVertexColor(0.96, 0.99, 1.0, 1)

    -- Vinheta inferior suave para leitura da barra de status
    local bShade = artCrop:CreateTexture(nil, "BACKGROUND", nil, 1)
    bShade:SetTexture(media.blank); bShade:SetPoint("BOTTOMLEFT"); bShade:SetPoint("BOTTOMRIGHT"); bShade:SetHeight(66)
    Azaath.Gradient(bShade, "VERTICAL", 0.01, 0.02, 0.04, 0.78, 0.01, 0.02, 0.04, 0)

    -- Pulsos animados dos fios do altar (SanctuaryFlow)
    local F = S.flow
    local flowLayer = CreateFrame("Frame", nil, artCrop)
    flowLayer:SetAllPoints(artCrop); flowLayer:SetFrameLevel(artCrop:GetFrameLevel() + 1)
    local flowTex = {}
    for i = 1, 2 do
        local tx = flowLayer:CreateTexture(nil, "BORDER", nil, 0)
        tx:SetTexture(SHEET_MEDIA .. "SanctuaryFlow"); tx:SetBlendMode("ADD")
        tx:SetSize(F.w * k, F.h * k)
        tx:SetPoint("TOPLEFT", artCrop, "TOPLEFT", MapX(F.x), MapY(F.y))
        flowTex[i] = tx
    end
    local function SetFlowFrame(tx, frIdx)
        local col, row = frIdx % F.cols, floor(frIdx / F.cols)
        local u0, v0 = col * F.cellW / 2048, row * F.cellH / 2048
        tx:SetTexCoord(u0, u0 + F.fw / 2048, v0, v0 + F.fh / 2048)
    end

    -- Halo e ondas de energia sobre o tampo do altar
    local ax, ay = MapX(S.altar[1]), MapY(S.altar[2])
    local altarGlow = flowLayer:CreateTexture(nil, "BORDER", nil, 1)
    altarGlow:SetTexture(MEDIA_ROOT .. "Glow"); altarGlow:SetBlendMode("ADD")
    altarGlow:SetVertexColor(0.20, 0.85, 1.0); altarGlow:SetPoint("CENTER", artCrop, "TOPLEFT", ax, ay)
    local altarCore = flowLayer:CreateTexture(nil, "BORDER", nil, 2)
    altarCore:SetTexture(MEDIA_ROOT .. "Glow"); altarCore:SetBlendMode("ADD")
    altarCore:SetVertexColor(0.70, 0.98, 1.0); altarCore:SetPoint("CENTER", artCrop, "TOPLEFT", ax, ay)
    local shockwaves = {}
    for w = 1, 2 do
        local ring = flowLayer:CreateTexture(nil, "BORDER", nil, 3)
        ring:SetTexture(MEDIA_ROOT .. "CastRingThin"); ring:SetBlendMode("ADD")
        ring:SetPoint("CENTER", artCrop, "TOPLEFT", ax, ay)
        shockwaves[w] = ring
    end

    local astro = flowLayer:CreateTexture(nil, "BORDER", nil, 1)
    astro:SetTexture(SHEET_MEDIA .. "AstrolabeRing"); astro:SetBlendMode("ADD")
    astro:SetSize(224, 224); astro:SetPoint("CENTER", artCrop, "TOPLEFT", ax, ay + 94)
    astro:SetVertexColor(0.32, 0.84, 1.0, 0.24)

    -- Modelo 3D posicionado sobre o altar
    local modelW, modelH = 236, 282
    local model = CreateFrame("PlayerModel", nil, artCrop)
    model:SetSize(modelW, modelH)
    model:SetPoint("TOPLEFT", artCrop, "TOPLEFT", ax - modelW * 0.5, MapY(S.feet) + modelH * 0.824)
    model:SetFrameLevel(artCrop:GetFrameLevel() + 5)
    model:EnableMouse(true); model:EnableMouseWheel(true)
    model.facing, model.poseIdx, model.zoomLevel = 0, 1, 1.0
    local function ApplyPose(idx)
        local poses = U.HERO_POSES
        local p = poses and poses[idx or model.poseIdx or 1]
        model.poseIdx = idx or model.poseIdx or 1
        if p and model.SetAnimation then pcall(model.SetAnimation, model, p.id) end
    end
    model:SetScript("OnMouseWheel", function(self, delta)
        self.zoomLevel = max(0.70, min(1.50, (self.zoomLevel or 1.0) - delta * 0.08))
        if self.SetCamDistanceScale then pcall(self.SetCamDistanceScale, self, self.zoomLevel) end
    end)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    model:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x = GetCursorPosition()
        self.facing = self.facing + (x - self.dragX) * 0.02
        self.dragX = x
        if self.SetFacing then pcall(self.SetFacing, self, self.facing) end
    end)

    -- Barra de Pose
    local poseBar = CreateFrame("Frame", nil, leftBox)
    poseBar:SetSize(164, 22); poseBar:SetPoint("BOTTOM", leftBox, "BOTTOM", 0, 74)
    poseBar:SetFrameLevel(leftBox:GetFrameLevel() + 9)
    local poseTxt = MakeText(poseBar, media.fontTitleB, 11, { 0.76, 0.88, 0.96 }, "CENTER", false)
    poseTxt:SetPoint("CENTER", 0, 0)
    local function UpdatePoseLabel()
        local poses = U.HERO_POSES
        local p = poses and poses[model.poseIdx or 1]
        local lbl = p and (Azaath.IsPT() and (p.pt or p.label) or (p.en or p.label)) or Azaath.L("GUARDIÃO", "GUARDIAN")
        poseTxt:SetText("POSE: " .. lbl)
    end
    UpdatePoseLabel()
    mob.UpdatePoseLabel = UpdatePoseLabel
    local function PoseArrow(side, dir)
        local a = CreateFrame("Button", nil, poseBar); a:SetSize(22, 22); a:SetPoint(side, 0, 0)
        local t = a:CreateTexture(nil, "OVERLAY"); t:SetTexture(INV_MEDIA .. "Arrow"); t:SetSize(10, 10); t:SetPoint("CENTER")
        t:SetVertexColor(0.72, 0.84, 0.94); if dir < 0 then t:SetTexCoord(1, 0, 0, 1) end
        a:SetScript("OnEnter", function() t:SetVertexColor(0.55, 0.95, 1.0) end)
        a:SetScript("OnLeave", function() t:SetVertexColor(0.72, 0.84, 0.94) end)
        a:SetScript("OnClick", function()
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            local n = U.HERO_POSES and #U.HERO_POSES or 1
            ApplyPose(((model.poseIdx or 1) - 1 + dir) % n + 1); UpdatePoseLabel()
        end)
    end
    PoseArrow("LEFT", -1); PoseArrow("RIGHT", 1)

    -- Medalhões Circulares Reais (somente ícones, sem textos laterais)
    if charMod and charMod.CreateEquipSlot and U.BuildCircularOrbSlot then
        for i, name in ipairs(U.LEFT_SLOTS) do
            local b = charMod.CreateEquipSlot(leftBox, name, 38, "LEFT", "AzaathUIMob")
            if b then
                local curve = floor(sin((i - 1) / (#U.LEFT_SLOTS - 1) * math.pi) * 6)
                b:ClearAllPoints(); b:SetPoint("TOPLEFT", leftBox, "TOPLEFT", 20 - curve, -14 - (i - 1) * 48)
                b:SetFrameLevel(leftBox:GetFrameLevel() + 8)
                U.BuildCircularOrbSlot(leftBox, b, name, "LEFT", 0)
                slots[#slots + 1] = b
            end
        end
        for i, name in ipairs(U.RIGHT_SLOTS) do
            local b = charMod.CreateEquipSlot(leftBox, name, 38, "RIGHT", "AzaathUIMob")
            if b then
                local curve = floor(sin((i - 1) / (#U.RIGHT_SLOTS - 1) * math.pi) * 6)
                b:ClearAllPoints(); b:SetPoint("TOPRIGHT", leftBox, "TOPRIGHT", -(20 - curve), -14 - (i - 1) * 48)
                b:SetFrameLevel(leftBox:GetFrameLevel() + 8)
                U.BuildCircularOrbSlot(leftBox, b, name, "RIGHT", 0)
                slots[#slots + 1] = b
            end
        end
        local wStep = 50
        local wStart = floor((leftW - (#U.WEAPON_SLOTS * wStep - (wStep - 38))) / 2)
        for i, name in ipairs(U.WEAPON_SLOTS) do
            local b = charMod.CreateEquipSlot(leftBox, name, 38, "RIGHT", "AzaathUIMob")
            if b then
                b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", leftBox, "BOTTOMLEFT", wStart + (i - 1) * wStep, 32)
                b:SetFrameLevel(leftBox:GetFrameLevel() + 8)
                U.BuildCircularOrbSlot(leftBox, b, name, "BOTTOM", 0)
                slots[#slots + 1] = b
            end
        end
    end

    local statusLine = MakeText(leftBox, media.fontTitleB, 11, { 0.78, 0.88, 0.98 }, "CENTER", false)
    statusLine:SetPoint("BOTTOM", leftBox, "BOTTOM", 0, 9)

    local animT = 0
    leftBox:SetScript("OnUpdate", function(_, dt)
        if dt > 0.05 then dt = 0.05 end
        animT = animT + dt
        if astro.SetRotation then pcall(astro.SetRotation, astro, animT * 0.08) end
        local ph = (animT * F.speed) % 1 * F.frames
        local f0 = floor(ph)
        local fr = ph - f0
        SetFlowFrame(flowTex[1], f0); SetFlowFrame(flowTex[2], (f0 + 1) % F.frames)
        flowTex[1]:SetAlpha(1 - fr); flowTex[2]:SetAlpha(fr)
        local breath = (sin(animT * 2.2) + 1) * 0.5
        local ignite = 0.45 + breath * 0.35
        altarGlow:SetSize((330 + breath * 30) * k, (92 + breath * 8) * k)
        altarGlow:SetAlpha(0.18 + ignite * 0.18)
        altarCore:SetSize((170 + breath * 18) * k, (44 + breath * 5) * k)
        altarCore:SetAlpha(0.16 + ignite * 0.20)
        for wIdx, ring in ipairs(shockwaves) do
            local prog = (animT * 0.36 + (wIdx - 1) * 0.5) % 1
            local ease = 1 - (1 - prog) * (1 - prog)
            local rw = (180 + ease * 300) * k
            ring:SetSize(rw, rw * 0.25)
            ring:SetVertexColor(0.38, 0.92, 1.0, (1 - prog) * (0.18 + ignite * 0.18))
        end
        if U.AnimateOrbSlots then U.AnimateOrbSlots(slots, animT) end
        if U.StepConstellation then U.StepConstellation(animT) end
    end)

    return model, ApplyPose, statusLine
end

local function BuildMobileCodexAttr(sp, bw)
    local c, media = Azaath.colors, Azaath.media
    local Num, Display = U.Num, U.Display
    local codex = {}

    if U.SyncAttrTables then U.SyncAttrTables() end
    -- 1. Sinais Vitais no topo em largura total (y=0 .. -66)
    codex.hdrVitals = MakeCodexHeader(sp, 0, -2, bw, Azaath.L("SINAIS VITAIS", "VITALS"))
    local vitCol = floor((bw - 16) * 0.5)
    codex.hpLbl = MakeText(sp, media.fontBold, 11.5, { 0.86, 0.90, 0.94 }, "LEFT", false)
    codex.hpLbl:SetPoint("TOPLEFT", 2, -18); codex.hpLbl:SetText(Azaath.L("VITALIDADE", "HEALTH"))
    codex.hpVal = MakeText(sp, media.fontBold, 12, { 0.97, 0.99, 1.0 }, "RIGHT", false)
    codex.hpVal:SetPoint("TOPRIGHT", sp, "TOPLEFT", vitCol - 2, -18)
    codex.hpBar = MakeCodexFill(sp, 2, -34, vitCol - 10, 13, 6, SHEET_MEDIA .. "AttrFillHealth", SHEET_MEDIA .. "AttrFillHealthCap", true)

    local px = vitCol + 16
    codex.pwLbl = MakeText(sp, media.fontBold, 11.5, { 0.86, 0.90, 0.94 }, "LEFT", false)
    codex.pwLbl:SetPoint("TOPLEFT", px, -18); codex.pwLbl:SetText("MANA")
    codex.pwVal = MakeText(sp, media.fontBold, 12, { 0.97, 0.99, 1.0 }, "RIGHT", false)
    codex.pwVal:SetPoint("TOPRIGHT", sp, "TOPLEFT", bw - 2, -18)
    codex.pwBar = MakeCodexFill(sp, px, -34, vitCol - 10, 13, 6, SHEET_MEDIA .. "AttrFillPower", SHEET_MEDIA .. "AttrFillPowerCap", true)

    local jBtn = CreateFrame("Button", nil, sp)
    jBtn:SetPoint("TOPLEFT", 0, -50); jBtn:SetSize(bw, 18)
    codex.journey = MakeText(jBtn, media.fontBold, 11, { 0.76, 0.82, 0.88 }, "CENTER", false)
    codex.journey:SetPoint("CENTER")
    jBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(Azaath.L("Jornada", "Journey"), 0.38, 0.92, 1.0)
        if self.xpTip then GameTooltip:AddLine(self.xpTip, 0.92, 0.95, 1.0, true) end
        if self.duraTip then GameTooltip:AddLine(self.duraTip, 0.45, 0.95, 0.68, true) end
        GameTooltip:Show()
    end)
    jBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    codex.journeyBtn = jBtn

    -- 2. Meio: Constelação Alquímica (esquerda: 318w) + Selo Elemental (direita: 212w)
    local constW = 318
    codex.hdrConst = MakeCodexHeader(sp, 0, -71, constW, Azaath.L("CONSTELAÇÃO ALQUÍMICA", "ALCHEMICAL CONSTELLATION"))
    local constLayer = CreateFrame("Frame", nil, sp)
    constLayer:SetPoint("TOPLEFT", 0, -85); constLayer:SetSize(constW, 158)
    constLayer:SetFrameLevel(sp:GetFrameLevel() + 1)
    local orbLayer = CreateFrame("Frame", nil, constLayer)
    orbLayer:SetAllPoints(constLayer); orbLayer:SetFrameLevel(constLayer:GetFrameLevel() + 4)

    local PCX, PCY, PR = 158, 70, 44
    local CONST_PTS = {
        { id = 1, pt = "FORÇA",     en = "STRENGTH",  r = 17, gold = true,  la = "LEFT",   lp = "LEFT",  rp = "RIGHT",  lx = 7,  ly = 0 },
        { id = 3, pt = "VIGOR",     en = "STAMINA",   r = 15, gold = true,  la = "LEFT",   lp = "LEFT",  rp = "RIGHT",  lx = 7,  ly = 0 },
        { id = 4, pt = "INTELECTO", en = "INTELLECT", r = 15, gold = false, la = "CENTER", lp = "TOP",   rp = "BOTTOM", lx = 0,  ly = -5 },
        { id = 5, pt = "ESPÍRITO",  en = "SPIRIT",    r = 15, gold = false, la = "CENTER", lp = "TOP",   rp = "BOTTOM", lx = 0,  ly = -5 },
        { id = 2, pt = "AGILIDADE", en = "AGILITY",   r = 15, gold = false, la = "RIGHT",  lp = "RIGHT", rp = "LEFT",   lx = -7, ly = 0 },
    }
    for i, pt in ipairs(CONST_PTS) do
        local ang = -math.pi * 0.5 + (i - 1) * (math.pi * 2 / 5)
        pt.cx = PCX + cos(ang) * PR
        pt.cy = PCY + sin(ang) * PR
    end
    local EDGES = { { 1, 2, true }, { 1, 3, true }, { 2, 3, true }, { 2, 4, true }, { 1, 5 }, { 1, 4 }, { 5, 2 }, { 5, 4 }, { 5, 3 }, { 4, 3 } }
    if U.SanctFX and U.SanctFX.Chain then
        local goldCol = (U.SANCT and U.SANCT.gold) or { 1.0, 0.78, 0.36 }
        local cyanCol = (U.SANCT and U.SANCT.cyan) or { 0.42, 0.90, 1.0 }
        for _, e in ipairs(EDGES) do
            local a, b = CONST_PTS[e[1]], CONST_PTS[e[2]]
            local dx, dy = b.cx - a.cx, b.cy - a.cy
            local len = max(1, sqrt(dx * dx + dy * dy))
            local ux, uy = dx / len, dy / len
            U.SanctFX.Chain(constLayer, { { a.cx + ux * (a.r + 1), a.cy + uy * (a.r + 1) }, { b.cx - ux * (b.r + 1), b.cy - uy * (b.r + 1) } }, 9.5, e[3] and goldCol or cyanCol, { lit = true, halo = 1.9 })
        end
    end

    codex.attrNodes = {}
    for _, pt in ipairs(CONST_PTS) do
        local def
        for _, d in ipairs(U.ATTR_CARDS_DEF or {}) do if d.id == pt.id then def = d end end
        local n = CreateFrame("Frame", nil, orbLayer)
        n:SetSize(pt.r * 2, pt.r * 2)
        n:SetPoint("CENTER", orbLayer, "TOPLEFT", pt.cx, -pt.cy)
        n:EnableMouse(true)
        local bg = n:CreateTexture(nil, "BACKGROUND"); bg:SetTexture(INV_MEDIA .. "SlotRound"); bg:SetAllPoints(n)
        bg:SetVertexColor(pt.gold and 0.16 or 0.06, pt.gold and 0.12 or 0.10, pt.gold and 0.04 or 0.18, 0.96)
        local rim = n:CreateTexture(nil, "BORDER"); rim:SetTexture(SHEET_MEDIA .. "SlotRimLine"); rim:SetBlendMode("ADD")
        rim:SetSize(pt.r * 2.45, pt.r * 2.45); rim:SetPoint("CENTER")
        rim:SetVertexColor(pt.gold and 1.0 or 0.38, pt.gold and 0.80 or 0.88, pt.gold and 0.34 or 1.0, 0.95)
        local bez = n:CreateTexture(nil, "ARTWORK"); bez:SetTexture(SHEET_MEDIA .. "SlotBezel")
        bez:SetSize(pt.r * 2.45, pt.r * 2.45); bez:SetPoint("CENTER")
        local glow = n:CreateTexture(nil, "OVERLAY"); glow:SetTexture(MEDIA_ROOT .. "Glow"); glow:SetBlendMode("ADD")
        glow:SetSize(pt.r * 3.4, pt.r * 3.4); glow:SetPoint("CENTER")
        glow:SetVertexColor(pt.gold and 1.0 or 0.35, pt.gold and 0.82 or 0.90, pt.gold and 0.38 or 1.0, 0.50)
        glow:Hide()
        n.val = MakeText(n, media.fontBold, pt.gold and 14 or 13, pt.gold and { 1.0, 0.92, 0.64 } or { 0.94, 0.98, 1.0 }, "CENTER", false)
        n.val:SetPoint("CENTER", 0, 0)
        local lbl = MakeText(orbLayer, media.fontBold, 11.5, { 0.90, 0.94, 0.98 }, pt.la, false)
        lbl:SetPoint(pt.lp, n, pt.rp, pt.lx, pt.ly); lbl:SetText(Azaath.L(pt.pt, pt.en))
        n.def, n.pt, n.lbl = def, pt, lbl
        n:SetScript("OnEnter", function(self)
            glow:Show()
            GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(Azaath.L(pt.pt, pt.en), 1, 1, 1)
            if def and def.desc then GameTooltip:AddLine(def.desc, c.cream[1], c.cream[2], c.cream[3], true) end
            if self.tooltipBonus then GameTooltip:AddLine(" "); GameTooltip:AddLine(self.tooltipBonus, 0.38, 0.90, 1.0, true) end
            GameTooltip:Show()
        end)
        n:SetScript("OnLeave", function() glow:Hide(); GameTooltip:Hide() end)
        codex.attrNodes[#codex.attrNodes + 1] = n
    end

    local vDiv = sp:CreateTexture(nil, "BORDER")
    vDiv:SetTexture(media.blank); vDiv:SetVertexColor(0.35, 0.70, 0.92, 0.22)
    vDiv:SetWidth(1); vDiv:SetPoint("TOPLEFT", constW + 4, -74); vDiv:SetHeight(164)

    local RESIST_ICONS = {
        [3] = "Interface\\Icons\\Spell_Nature_Regeneration",
        [2] = "Interface\\Icons\\Spell_Fire_FlameBolt",
        [6] = "Interface\\Icons\\Spell_Holy_MagicalSentry",
        [4] = "Interface\\Icons\\Spell_Frost_FrostBolt02",
        [5] = "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
    }
    local H = DropsH()

    -- Selo Elemental em linhas nítidas à direita da Constelação (ícone elemental + nome + valor)
    local ex, ew = constW + 10, bw - constW - 10
    codex.hdrElem = MakeCodexHeader(sp, ex, -71, ew, Azaath.L("SELO ELEMENTAL", "ELEMENTAL SEAL"))
    codex.resists = {}
    for i, r in ipairs(U.RESIST_ORBS or {}) do
        local row = CreateFrame("Frame", nil, sp)
        row:SetSize(ew, 27); row:SetPoint("TOPLEFT", ex, -90 - (i - 1) * 29); row:EnableMouse(true)
        if H and H.Skin then row.skin = H.Skin(row, "WideN", 0.28, "BACKGROUND", 1) end
        local orb = row:CreateTexture(nil, "BORDER"); orb:SetTexture(INV_MEDIA .. "SlotRound"); orb:SetSize(22, 22); orb:SetPoint("LEFT", 8, 0)
        orb:SetVertexColor(r.color[1] * 0.25, r.color[2] * 0.25, r.color[3] * 0.25, 0.96)
        local ico = row:CreateTexture(nil, "ARTWORK"); ico:SetSize(18, 18); ico:SetPoint("CENTER", orb, "CENTER")
        ico:SetTexture(RESIST_ICONS[r.id] or 134400); ico:SetTexCoord(0.08, 0.92, 0.08, 0.92); U.ApplyCircleMask(row, ico)
        local bez = row:CreateTexture(nil, "OVERLAY"); bez:SetTexture(SHEET_MEDIA .. "SlotBezel")
        bez:SetSize(26, 26); bez:SetPoint("CENTER", orb, "CENTER")
        local rim = row:CreateTexture(nil, "OVERLAY", nil, 1); rim:SetTexture(SHEET_MEDIA .. "SlotRimLine"); rim:SetBlendMode("ADD")
        rim:SetSize(28, 28); rim:SetPoint("CENTER", orb, "CENTER"); rim:SetVertexColor(r.color[1], r.color[2], r.color[3], 0.95)
        local lbl = MakeText(row, media.fontBold, 11.5, { 0.88, 0.92, 0.96 }, "LEFT", false)
        lbl:SetPoint("LEFT", orb, "RIGHT", 9, 0); lbl:SetText(r.label)
        row.lbl = lbl
        row.val = MakeText(row, media.fontBold, 12.5, { 0.96, 0.98, 1.0 }, "RIGHT", false)
        row.val:SetPoint("RIGHT", -12, 0)
        row.def = r
        row:SetScript("OnEnter", function(self)
            if self.skin then self.skin:Apply("WideA") end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(format(Azaath.L("Resistência a %s: %d", "%s Resistance: %d"), r.label, self.total or 0), r.color[1], r.color[2], r.color[3])
            GameTooltip:AddLine(format(Azaath.L("Mitiga o dano mágico recebido de feitiços e efeitos de %s.", "Mitigates magical damage taken from %s spells and effects."), r.label), 0.9, 0.9, 0.95, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self) if self.skin then self.skin:Apply("WideN") end; GameTooltip:Hide() end)
        codex.resists[i] = row
    end

    -- 3. Telemetria de Combate (metade inferior inteira: y=-242 .. -464)
    local hDiv = sp:CreateTexture(nil, "BORDER")
    hDiv:SetTexture(SHEET_MEDIA .. "NavLine"); hDiv:SetBlendMode("ADD")
    hDiv:SetHeight(2); hDiv:SetPoint("TOPLEFT", 4, -242); hDiv:SetSize(bw - 8, 2); hDiv:SetVertexColor(0.45, 0.85, 1.0, 0.30)

    local tTabs = U.TELEMETRY_TABS or {}
    local pillW = floor((bw - 12) / 3)
    codex.pills = {}
    for i, t in ipairs(tTabs) do
        local b = MakePill(sp, t.label, pillW, 25, function()
            M.db.telemetry = t.key
            if mob.refreshers.character then mob.refreshers.character() end
        end)
        b:SetPoint("TOPLEFT", (i - 1) * (pillW + 6), -248)
        b.key = t.key
        codex.pills[i] = b
    end
    codex.teleHdr = MakeCodexHeader(sp, 0, -279, bw, (U.TELE_HEADERS and U.TELE_HEADERS[M.db.telemetry or "offense"]) or Azaath.L("TELEMETRIA DE COMBATE OFENSIVA", "OFFENSIVE COMBAT TELEMETRY"))

    local colW = floor((bw - 10) * 0.5)
    codex.heroes = {}
    for i = 1, 2 do
        local hx = (i - 1) * (colW + 10)
        local hb = CreateFrame("Frame", nil, sp)
        hb:SetPoint("TOPLEFT", hx, -296); hb:SetSize(colW, 48); hb:EnableMouse(true)
        if H and H.Skin then hb.skin = H.Skin(hb, "CardN", 0.32, "BACKGROUND", 1) end
        local val = MakeText(hb, media.fontBold, 22, { 0.97, 0.99, 1.0 }, "CENTER", false); val:SetPoint("TOP", 0, -4)
        local lbl = MakeText(hb, media.fontTitleB, 10.5, { 0.72, 0.80, 0.88 }, "CENTER", false); lbl:SetPoint("BOTTOM", 0, 5)
        hb.val, hb.lbl = val, lbl
        hb:SetScript("OnEnter", function(self)
            if self.skin then self.skin:Apply("CardA") end
            self.val:SetTextColor(0.62, 0.95, 1.0)
            if self.def then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.def.label, 1, 0.88, 0.45); GameTooltip:AddLine(self.def.desc, 0.9, 0.92, 0.96, true); GameTooltip:Show() end
        end)
        hb:SetScript("OnLeave", function(self)
            if self.skin then self.skin:Apply("CardN") end
            self.val:SetTextColor(0.97, 0.99, 1.0); GameTooltip:Hide()
        end)
        codex.heroes[i] = hb
    end

    codex.gauges = {}
    for i = 1, 4 do
        local cIdx, rIdx = (i - 1) % 2, floor((i - 1) / 2)
        local gx, gy = cIdx * (colW + 10), -349 - rIdx * 41
        local gb = CreateFrame("Frame", nil, sp)
        gb:SetPoint("TOPLEFT", gx, gy); gb:SetSize(colW, 38); gb:EnableMouse(true)
        if H and H.Skin then gb.skin = H.Skin(gb, "CardN", 0.28, "BACKGROUND", 1) end
        gb.lbl = MakeText(gb, media.fontBold, 11, { 0.86, 0.90, 0.94 }, "LEFT", false); gb.lbl:SetPoint("TOPLEFT", 12, -5)
        gb.val = MakeText(gb, media.fontBold, 11, { 0.62, 0.90, 0.96 }, "RIGHT", false); gb.val:SetPoint("TOPRIGHT", -12, -5)
        gb.fill = MakeCodexFill(gb, 12, -23, colW - 30, 8, 5, SHEET_MEDIA .. "AttrFillGauge", SHEET_MEDIA .. "AttrFillGaugeCap", false)
        gb:SetScript("OnEnter", function(self)
            if self.skin then self.skin:Apply("CardA") end
            self.lbl:SetTextColor(1, 1, 1)
            if self.def then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.def.label, 1, 0.88, 0.45); GameTooltip:AddLine(self.def.desc, 0.9, 0.92, 0.96, true); GameTooltip:Show() end
        end)
        gb:SetScript("OnLeave", function(self)
            if self.skin then self.skin:Apply("CardN") end
            self.lbl:SetTextColor(0.86, 0.90, 0.94); GameTooltip:Hide()
        end)
        codex.gauges[i] = gb
    end

    codex.chips = {}
    for i = 1, 2 do
        local cx = (i - 1) * (colW + 10)
        local cb = CreateFrame("Frame", nil, sp)
        cb:SetPoint("TOPLEFT", cx, -434); cb:SetSize(colW, 28); cb:EnableMouse(true)
        if H and H.Skin then cb.skin = H.Skin(cb, "CardN", 0.28, "BACKGROUND", 1) end
        cb.txt = MakeText(cb, media.fontBold, 11.5, { 0.84, 0.90, 0.96 }, "CENTER", false); cb.txt:SetPoint("CENTER", 0, 0)
        cb:SetScript("OnEnter", function(self)
            if self.skin then self.skin:Apply("CardA") end
            if self.def then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(self.def.label, 1, 0.88, 0.45); GameTooltip:AddLine(self.def.desc, 0.9, 0.92, 0.96, true); GameTooltip:Show() end
        end)
        cb:SetScript("OnLeave", function(self) if self.skin then self.skin:Apply("CardN") end; GameTooltip:Hide() end)
        codex.chips[i] = cb
    end

    local _, playerClass = UnitClass("player")
    local casters = { MAGE = true, WARLOCK = true, PRIEST = true }
    if not M.db.telemetry then M.db.telemetry = casters[playerClass] and "arcane" or "offense" end

    function codex.RefreshVitals()
        local cur, mx = UnitHealth("player"), UnitHealthMax("player")
        if U.SetVital then U.SetVital(codex.hpBar, cur, mx) end
        codex.hpVal:SetText(Azaath.IsSecret(cur) and cur or Azaath.Thousands(cur or 0))
        local ptype, ptoken = UnitPowerType("player")
        local pcur, pmax = UnitPower("player"), UnitPowerMax("player")
        local secretType = Azaath.IsSecret(ptype)
        if not secretType and U.WARM_POWER and U.WARM_POWER[ptype] then
            codex.pwBar:SetFillTextures(SHEET_MEDIA .. "AttrFillPower", SHEET_MEDIA .. "AttrFillPowerCap")
            codex.pwBar:SetFillColor(1, 1, 1)
        else
            local cm = U.Char and U.Char()
            local col = (cm and cm.POWER_COLORS and not secretType and cm.POWER_COLORS[ptype]) or { 0.24, 0.47, 0.85 }
            codex.pwBar:SetFillTextures(SHEET_MEDIA .. "AttrFillPowerGray", SHEET_MEDIA .. "AttrFillPowerGrayCap")
            codex.pwBar:SetFillColor(min(1, col[1] * 1.25), min(1, col[2] * 1.25), min(1, col[3] * 1.25))
        end
        if U.SetVital then U.SetVital(codex.pwBar, pcur, pmax) end
        local pname = (not Azaath.IsSecret(ptoken) and ptoken and _G[ptoken]) or Azaath.L("Recurso", "Resource")
        codex.pwLbl:SetText(Azaath.Upper(pname))
        codex.pwVal:SetText(Azaath.IsSecret(pcur) and pcur or Azaath.Thousands(pcur or 0))

        local level, xmax = UnitLevel("player") or 0, UnitXPMax("player")
        local xpL, xpV, xpT
        if Azaath.API.MaxLevel() <= level or not xmax or Azaath.IsSecret(xmax) or xmax <= 0 then
            xpL, xpV, xpT = Azaath.L("NÍVEL", "LEVEL"), Azaath.L("MÁX", "MAX"), Azaath.L("Nível máximo alcançado", "Maximum level reached")
        else
            local xp = UnitXP("player") or 0
            if Azaath.IsSecret(xp) then xpL, xpV, xpT = "EXP", "", Azaath.L("Experiência atual", "Current experience")
            else
                local rested = Num(_G.GetXPExhaustion and _G.GetXPExhaustion(), 0)
                local pct = floor(xp / xmax * 100)
                xpL = rested > 0 and Azaath.L("DESCANSADO", "RESTED") or "EXP"
                xpV = format("%d%%", rested > 0 and min(150, floor(rested / xmax * 100 + 0.5)) or pct)
                xpT = format(Azaath.L("Experiência: %s / %s (%d%%)", "Experience: %s / %s (%d%%)"), Azaath.Thousands(xp), Azaath.Thousands(xmax), pct)
            end
        end
        local cm = U.Char and U.Char()
        local dPct = floor(((cm and cm.Durability and cm.Durability()) or 1) * 100 + 0.5)
        codex.journey:SetText(format(Azaath.L("%s |cffffffff%s|r  ·  INTEGRIDADE |cffffffff%d%%|r", "%s |cffffffff%s|r  ·  DURABILITY |cffffffff%d%%|r"), xpL, xpV, dPct))
        codex.journeyBtn.xpTip, codex.journeyBtn.duraTip = xpT, format(Azaath.L("Integridade: %d%%", "Durability: %d%%"), dPct)
    end

    function codex.RefreshStats()
        for _, n in ipairs(codex.attrNodes) do
            local _, stat, pos, neg = UnitStat("player", n.pt.id)
            if Azaath.AnySecret(stat, pos, neg) then
                n.val:SetText(stat or "0"); n.tooltipBonus = nil
            else
                stat = stat or 0
                local bonus = (pos or 0) + (neg or 0)
                n.val:SetText(floor(stat + 0.5))
                local base = floor(stat - bonus + 0.5)
                n.tooltipBonus = bonus ~= 0 and format(Azaath.L("Base: %d   ·   Bônus: %s%d", "Base: %d   ·   Bonus: %s%d"), base, bonus > 0 and "+" or "", floor(bonus + 0.5)) or format("Base: %d", base)
            end
        end
        for _, r in ipairs(codex.resists) do
            local ok, _, tot = pcall(_G.UnitResistance, "player", r.def.id)
            r.total = ok and Num(tot, 0) or 0
            r.val:SetText(tostring(r.total))
        end
        local key = M.db.telemetry or "offense"
        local def = tTabs[1]
        for i, t in ipairs(tTabs) do
            if t.key == key then def = t end
            codex.pills[i]:SetActive(t.key == key)
        end
        if def then
            codex.teleHdr:SetText((U.TELE_HEADERS and U.TELE_HEADERS[def.key]) or def.header)
            for i, hw in ipairs(codex.heroes) do
                local d = def.heroes[i]; hw.def = d
                if d then hw.lbl:SetText(d.label); local ok, v = pcall(d.fn); hw.val:SetText(Display(ok and v or nil)) end
            end
            for i, gw in ipairs(codex.gauges) do
                local d = def.gauges[i]; gw.def = d
                if d then gw.lbl:SetText(d.label); local ok, v, ratio = pcall(d.fn); gw.val:SetText(Display(ok and v or nil)); gw.fill:SetRatio(ok and ratio or 0) end
            end
            for i, cw in ipairs(codex.chips) do
                local d = def.chips[i]; cw.def = d
                if d then local ok, v = pcall(d.fn); cw.txt:SetText(d.label .. "  |cff9edee3" .. Display(ok and v or nil) .. "|r") end
            end
        end
        codex.RefreshVitals()
    end
    mob.relocalizers[#mob.relocalizers + 1] = function()
        if U.SyncAttrTables then U.SyncAttrTables() end
        codex.hdrVitals:SetText(Azaath.L("SINAIS VITAIS", "VITALS"))
        codex.hpLbl:SetText(Azaath.L("VITALIDADE", "HEALTH"))
        codex.hdrConst:SetText(Azaath.L("CONSTELAÇÃO ALQUÍMICA", "ALCHEMICAL CONSTELLATION"))
        codex.hdrElem:SetText(Azaath.L("SELO ELEMENTAL", "ELEMENTAL SEAL"))
        for _, n in ipairs(codex.attrNodes) do
            if n.lbl and n.pt then n.lbl:SetText(Azaath.L(n.pt.pt, n.pt.en)) end
        end
        for _, r in ipairs(codex.resists) do
            if r.lbl and r.def then r.lbl:SetText(r.def.label) end
        end
        for i, t in ipairs(tTabs) do
            if codex.pills[i] then codex.pills[i].text:SetText(t.label) end
        end
        codex.RefreshStats()
    end
    return codex
end

local function BuildMobileCodexSets(sp, bw, bh)
    local c, media, H = Azaath.colors, Azaath.media, DropsH()
    local ES = _G.C_EquipmentSet
    local Call = U.Call
    local sc = MakeScroll(sp, bw, bh - 76, 36); sc.holder:SetPoint("TOPLEFT", 0, 0)
    local rows = {}
    local empty = MakeText(sp, media.font, 11.5, c.dim, "CENTER", true)
    empty:SetPoint("CENTER", sc.holder, "CENTER", 0, 10); empty:SetWidth(bw - 40)
    empty:SetText(Azaath.L("Nenhum conjunto de arsenal registrado.\nEquipe seus itens e salve um novo conjunto abaixo.", "No equipment sets saved.\nEquip your items and save a new set below."))

    local input = CreateFrame("Frame", nil, sp)
    input:SetSize(bw - 104, 26); input:SetPoint("BOTTOMLEFT", 0, 36)
    if H and H.Skin then input.skin = H.Skin(input, "Search", 26 / 70, "BACKGROUND", 1) end
    local eb = CreateFrame("EditBox", nil, input); eb:SetPoint("TOPLEFT", 10, -2); eb:SetPoint("BOTTOMRIGHT", -10, 2)
    eb:SetAutoFocus(false); eb:SetFont(media.font, 11, ""); eb:SetTextColor(0.96, 0.95, 0.90); eb:SetMaxLetters(32)
    local ph = MakeText(eb, media.font, 10.5, c.dim, "LEFT", false); ph:SetPoint("LEFT", 2, 0); ph:SetText(Azaath.L("Nome do novo conjunto...", "New set name..."))
    eb:SetScript("OnTextChanged", function(self) ph:SetShown((self:GetText() or "") == "") end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)

    local bEq, bSv, bDel
    local function Refresh()
        local entries = (U.CollectSets and U.CollectSets()) or {}
        empty:SetShown(#entries == 0)
        local y = 0
        for i, e in ipairs(entries) do
            local r = rows[i]
            if not r then
                r = CreateFrame("Button", nil, sc.child); r:SetSize(sc.w, 34)
                if H and H.Skin then r.skin = H.Skin(r, "WideN", 0.34, "BACKGROUND", 1) end
                r.ico = r:CreateTexture(nil, "ARTWORK"); r.ico:SetSize(22, 22); r.ico:SetPoint("LEFT", 8, 0); U.ApplyCircleMask(r, r.ico)
                r.name = MakeText(r, media.fontBold, 11.5, c.cream, "LEFT", false); r.name:SetPoint("LEFT", r.ico, "RIGHT", 8, 0); r.name:SetWidth(sc.w - 135)
                r.val = MakeText(r, media.fontBold, 10, c.gold, "RIGHT", false); r.val:SetPoint("RIGHT", -10, 0)
                r:SetScript("OnClick", function(self) if self.fn then self.fn(); Refresh() end end)
                rows[i] = r
            end
            r.fn = e.onClick; r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
            r.ico:SetTexture(e.icon or 134400); r.name:SetText(e.name or ""); r.val:SetText(e.value or "")
            if r.skin then r.skin:Apply(e.selected and "WideA" or "WideN", true, not e.selected) end
            r:Show(); y = y + 36
        end
        for i = #entries + 1, #rows do rows[i]:Hide() end
        sc:Update(y)
        if bEq then
            local has = U.selected and U.selected.sets ~= nil
            bEq:SetEnabledLook(has and not InCombatLockdown()); bSv:SetEnabledLook(has); bDel:SetEnabledLook(has)
            bDel.text:SetText((U.selected and U.selected.deleteSet and U.selected.deleteSet == U.selected.sets) and Azaath.L("Confirmar!", "Confirm!") or Azaath.L("Excluir", "Delete"))
        end
    end

    local function CreateSet()
        local nm = (eb:GetText() or ""):gsub("^%s+", ""):gsub("%s+$", "")
        if nm == "" or not ES then return end
        Call(ES.CreateEquipmentSet, nm, GetInventoryItemTexture("player", 16) or 134400)
        eb:SetText(""); eb:ClearFocus(); Refresh()
    end
    eb:SetScript("OnEnterPressed", CreateSet)
    local bNew = MakeAzaathButton(sp, Azaath.L("Criar", "Create"), 96, 26, CreateSet, true); bNew:SetPoint("BOTTOMRIGHT", 0, 36)

    local btnW = floor((bw - 12) / 3)
    bEq = MakeAzaathButton(sp, Azaath.L("Equipar", "Equip"), btnW, 26, function()
        if U.selected and U.selected.sets and not InCombatLockdown() and ES then Call(ES.UseEquipmentSet, U.selected.sets) end
    end); bEq:SetPoint("BOTTOMLEFT", 0, 2)
    bSv = MakeAzaathButton(sp, Azaath.L("Salvar", "Save"), btnW, 26, function()
        if U.selected and U.selected.sets and ES then Call(ES.SaveEquipmentSet, U.selected.sets); Refresh() end
    end); bSv:SetPoint("LEFT", bEq, "RIGHT", 6, 0)
    bDel = MakeAzaathButton(sp, Azaath.L("Excluir", "Delete"), btnW, 26, function()
        local sel = U.selected
        if not (sel and sel.sets and ES) then return end
        if sel.deleteSet == sel.sets then Call(ES.DeleteEquipmentSet, sel.sets); sel.sets, sel.deleteSet = nil, nil
        else sel.deleteSet = sel.sets end
        Refresh()
    end); bDel:SetPoint("LEFT", bSv, "RIGHT", 6, 0)

    mob.relocalizers[#mob.relocalizers + 1] = function()
        empty:SetText(Azaath.L("Nenhum conjunto de arsenal registrado.\nEquipe seus itens e salve um novo conjunto abaixo.", "No equipment sets saved.\nEquip your items and save a new set below."))
        ph:SetText(Azaath.L("Nome do novo conjunto...", "New set name..."))
        bNew.text:SetText(Azaath.L("Criar", "Create"))
        bEq.text:SetText(Azaath.L("Equipar", "Equip"))
        bSv.text:SetText(Azaath.L("Salvar", "Save"))
        Refresh()
    end

    return Refresh
end

local function BuildMobileCodexTitles(sp, bw, bh)
    local c, media, H = Azaath.colors, Azaath.media, DropsH()
    local sc = MakeScroll(sp, bw, bh, 32); sc.holder:SetPoint("TOPLEFT", 0, 0)
    local rows = {}
    local function Refresh()
        local entries = (U.CollectTitles and U.CollectTitles()) or {}
        local y = 0
        for i, e in ipairs(entries) do
            local r = rows[i]
            if not r then
                r = CreateFrame("Button", nil, sc.child); r:SetSize(sc.w, 30)
                if H and H.Skin then r.skin = H.Skin(r, "WideN", 0.30, "BACKGROUND", 1) end
                r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetSize(8, 8); r.dot:SetPoint("LEFT", 12, 0); r.dot:SetTexture(MEDIA_ROOT .. "Diamond")
                r.name = MakeText(r, media.fontBold, 11.5, c.cream, "LEFT", false); r.name:SetPoint("LEFT", 28, 0); r.name:SetPoint("RIGHT", -12, 0)
                r:SetScript("OnClick", function(self) if self.fn then self.fn(); Refresh() end end)
                rows[i] = r
            end
            r.fn = e.onClick; r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
            r.name:SetText(e.name or "")
            r.name:SetTextColor(e.dim and c.dim[1] or (e.selected and 0.45 or c.cream[1]), e.dim and c.dim[2] or (e.selected and 0.94 or c.cream[2]), e.dim and c.dim[3] or (e.selected and 1.0 or c.cream[3]))
            r.dot:SetVertexColor(e.selected and 0.45 or 0.40, e.selected and 0.94 or 0.46, e.selected and 1.0 or 0.52, e.selected and 1 or 0.45)
            if r.skin then r.skin:Apply(e.selected and "WideA" or "WideN", true, not e.selected) end
            r:Show(); y = y + 32
        end
        for i = #entries + 1, #rows do rows[i]:Hide() end
        sc:Update(y)
    end
    return Refresh
end

local function BuildMobileCharacter(page)
    local charMod = U.Char and U.Char()
    local leftW = 360
    local rightW = CONTENT_W - leftW - 10
    local slots = {}

    local model, ApplyPose, statusLine = BuildMobileAltar(page, leftW, slots)

    local rightBox = MakePanel(page, rightW, CONTENT_H, "DropPanel", 0.45, 0.96)
    rightBox:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    if rightBox.skin and rightBox.skin.SetCenterAlpha then rightBox.skin:SetCenterAlpha(0) end
    local cardTex = rightBox:CreateTexture(nil, "BACKGROUND", nil, 0)
    cardTex:SetPoint("TOPLEFT", 5, -5); cardTex:SetPoint("BOTTOMRIGHT", -5, 5)
    cardTex:SetTexture(SHEET_MEDIA .. "AttrCardEmpty")
    cardTex:SetTexCoord(0.05, 0.95, 0.08, 0.94)
    cardTex:SetVertexColor(0.92, 0.96, 1.0, 0.88)

    local subDefs = U.SUBTABS or {
        { key = "attributes", pt = "Atributos & Combate", en = "Attributes & Combat" },
        { key = "sets",       pt = "Arsenal Salvo",       en = "Equipment Sets" },
        { key = "titles",     pt = "Títulos",             en = "Titles" },
    }
    local subBtns, subPages = {}, {}
    local subW = floor((rightW - 16) / #subDefs)
    local fontCinzel = Azaath.media.fontCinzel or Azaath.media.fontTitleB
    for i, d in ipairs(subDefs) do
        local b = CreateFrame("Button", nil, rightBox)
        b:SetSize(subW, 30); b:SetPoint("TOPLEFT", 8 + (i - 1) * subW, -6)
        b.key, b.def = d.key, d
        b.txt = MakeText(b, fontCinzel, 11, { 0.62, 0.68, 0.74 }, "CENTER", false); b.txt:SetPoint("CENTER", 0, 1)
        b.txt:SetText(Azaath.Upper(d.label or Azaath.L(d.pt, d.en)))
        b.flare = b:CreateTexture(nil, "ARTWORK"); b.flare:SetTexture(SHEET_MEDIA .. "NavFlare"); b.flare:SetBlendMode("ADD")
        b.flare:SetSize(subW + 30, 18); b.flare:SetPoint("CENTER", b, "CENTER", 0, -11); b.flare:Hide()
        b.chev = b:CreateTexture(nil, "ARTWORK", nil, 1); b.chev:SetTexture(SHEET_MEDIA .. "NavChevron"); b.chev:SetBlendMode("ADD")
        b.chev:SetSize(9, 9); b.chev:SetPoint("CENTER", b, "CENTER", 0, -14); b.chev:Hide()
        b:SetScript("OnClick", function()
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            mob.charSub = d.key
            if mob.refreshers.character then mob.refreshers.character() end
        end)
        subBtns[i] = b
    end
    local subLine = rightBox:CreateTexture(nil, "BORDER"); subLine:SetTexture(SHEET_MEDIA .. "NavLine"); subLine:SetBlendMode("ADD")
    subLine:SetHeight(2); subLine:SetPoint("TOPLEFT", 10, -34); subLine:SetPoint("TOPRIGHT", -10, -34); subLine:SetVertexColor(1, 1, 1, 0.25)

    local bw, bh = rightW - 20, CONTENT_H - 46
    local body = CreateFrame("Frame", nil, rightBox)
    body:SetPoint("TOPLEFT", 10, -38); body:SetSize(bw, bh)
    for _, d in ipairs(subDefs) do
        local sp = CreateFrame("Frame", nil, body); sp:SetAllPoints(body); sp:Hide()
        subPages[d.key] = sp
    end

    local codexAttr = BuildMobileCodexAttr(subPages.attributes, bw)
    local refreshSets = BuildMobileCodexSets(subPages.sets, bw, bh)
    local refreshTitles = BuildMobileCodexTitles(subPages.titles, bw, bh)
    mob.charSub = M.db.sub or "attributes"
    mob.refreshCharVitals = function() if mob.charSub == "attributes" then codexAttr.RefreshVitals() end end

    mob.refreshers.character = function()
        if charMod and U.PaintOrbSlot then
            for _, b in ipairs(slots) do U.PaintOrbSlot(b, charMod) end
        end
        if model then
            pcall(model.SetUnit, model, "player")
            if model.SetFacing then pcall(model.SetFacing, model, model.facing or 0) end
            ApplyPose(model.poseIdx or 1)
        end
        local d = charMod and charMod.Durability and charMod.Durability() or 1
        local duraPct = floor(d * 100 + 0.5)
        local free, total = 0, 0
        for bag = 0, 4 do
            local ns = Azaath.API.GetContainerNumSlots and Azaath.API.GetContainerNumSlots(bag) or 0
            if ns and ns > 0 then
                total = total + ns
                local nf = Azaath.API.GetContainerNumFreeSlots and select(1, Azaath.API.GetContainerNumFreeSlots(bag)) or 0
                free = free + (nf or 0)
            end
        end
        statusLine:SetText(format(Azaath.L("INTEGRIDADE  |cffffffff%d%%|r   ·   BOLSAS  |cff38bdf8%d / %d|r LIVRES", "DURABILITY  |cffffffff%d%%|r   ·   BAGS  |cff38bdf8%d / %d|r FREE"), duraPct, free, total))

        local activeSub = mob.charSub or "attributes"
        for _, b in ipairs(subBtns) do
            local act = (b.key == activeSub)
            b.flare:SetShown(act); b.chev:SetShown(act)
            if act then b.txt:SetTextColor(0.88, 0.98, 1.0) else b.txt:SetTextColor(0.62, 0.68, 0.74) end
        end
        for k, sp in pairs(subPages) do sp:SetShown(k == activeSub) end
        if activeSub == "attributes" then codexAttr.RefreshStats()
        elseif activeSub == "sets" then refreshSets()
        elseif activeSub == "titles" then refreshTitles() end
    end
    mob.relocalizers[#mob.relocalizers + 1] = function()
        if mob.UpdatePoseLabel then mob.UpdatePoseLabel() end
        for _, b in ipairs(subBtns) do
            local d = b.def
            if d and b.txt then b.txt:SetText(Azaath.Upper(d.label or Azaath.L(d.pt, d.en))) end
        end
    end
end
mob.builders.character = BuildMobileCharacter

--------------------------------------------------------------------------------
-- Janela Principal Mobile (920x600)
--------------------------------------------------------------------------------
local function BuildMobileWindow()
    if U.mobileFrame then return U.mobileFrame end
    local media = Azaath.media
    local fontCinzel = media.fontCinzel or media.fontTitleB

    local f = CreateFrame("Frame", "AzaathUISheetMobile", UIParent)
    f:SetSize(WIN_W, WIN_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetClipsChildren(true)
    f:Hide()
    tinsert(UISpecialFrames, "AzaathUISheetMobile")
    U.mobileFrame = f

    -- Fundo atmosférico idêntico ao Santuário em tela cheia
    local abyss = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    abyss:SetAllPoints(f); abyss:SetTexture(media.blank); abyss:SetVertexColor(0.01, 0.02, 0.04, 0.98)

    local backdrop = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    backdrop:SetAllPoints(f)
    backdrop:SetTexture(SHEET_MEDIA .. "StageBackdrop")
    backdrop:SetTexCoord(0.06, 0.94, 0.04, 0.98)
    backdrop:SetVertexColor(0.75, 0.85, 1.0, 0.88)

    local vignette = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    vignette:SetAllPoints(f)
    vignette:SetTexture(MAP_MEDIA .. "MinimapVignette")
    vignette:SetVertexColor(0.01, 0.02, 0.05, 0.84)

    -- Moldura externa fora do ClipsChildren para sombra/ouro/ciano
    local chrome = CreateFrame("Frame", nil, f)
    chrome:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); chrome:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    chrome:SetFrameLevel(f:GetFrameLevel() + 20)
    for _, s in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true }, { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local t = chrome:CreateTexture(nil, "OVERLAY")
        t:SetTexture(media.blank); t:SetVertexColor(0.78, 0.70, 0.48, 0.92)
        t:SetPoint(s[1], chrome, s[1]); t:SetPoint(s[2], chrome, s[2])
        if s[3] then t:SetHeight(1.5) else t:SetWidth(1.5) end

        local gl = chrome:CreateTexture(nil, "OVERLAY", nil, 1)
        gl:SetTexture(media.blank); gl:SetBlendMode("ADD"); gl:SetVertexColor(0.38, 0.82, 1.0, 0.25)
        gl:SetPoint(s[1], chrome, s[1]); gl:SetPoint(s[2], chrome, s[2])
        if s[3] then gl:SetHeight(2) else gl:SetWidth(2) end
    end

    -- Cabeçalho arrastável com retrato e ItemPowerOrb
    local hdr = CreateFrame("Frame", nil, f)
    hdr:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -4)
    hdr:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -4)
    hdr:SetHeight(HEADER_H)
    hdr:EnableMouse(true); hdr:RegisterForDrag("LeftButton")
    hdr:SetScript("OnDragStart", function() f:StartMoving() end)
    hdr:SetScript("OnDragStop", function()
        f:StopMovingOrSizing(); f:SetUserPlaced(false)
        local l, t = f:GetLeft(), f:GetTop()
        if l and t then M.db.mobilePos = { left = l, top = t } end
    end)

    local pf = CreateFrame("Frame", nil, hdr)
    pf:SetSize(44, 44); pf:SetPoint("LEFT", 4, 0)
    local pHalo = pf:CreateTexture(nil, "BACKGROUND")
    pHalo:SetTexture(MEDIA_ROOT .. "CastRingHalo"); pHalo:SetBlendMode("ADD")
    pHalo:SetSize(58, 58); pHalo:SetPoint("CENTER"); pHalo:SetVertexColor(0.32, 0.78, 0.96, 0.38)
    local pSphere = pf:CreateTexture(nil, "BACKGROUND", nil, 1)
    pSphere:SetTexture(INV_MEDIA .. "SlotRound"); pSphere:SetSize(40, 40); pSphere:SetPoint("CENTER"); pSphere:SetVertexColor(0.06, 0.08, 0.12, 0.96)
    mob.portrait = pf:CreateTexture(nil, "ARTWORK")
    mob.portrait:SetSize(38, 38); mob.portrait:SetPoint("CENTER")
    U.ApplyCircleMask(pf, mob.portrait)
    local pRing = pf:CreateTexture(nil, "OVERLAY")
    pRing:SetTexture(SHEET_MEDIA .. "RoundSlotFrame"); pRing:SetSize(46, 46); pRing:SetPoint("CENTER"); pRing:SetVertexColor(0.80, 0.75, 0.62, 0.96)

    mob.nameText = MakeText(hdr, fontCinzel, 17, { 0.96, 0.94, 0.88 }, "LEFT", false)
    mob.nameText:SetPoint("BOTTOMLEFT", pf, "RIGHT", 12, 1)
    mob.infoText = MakeText(hdr, fontCinzel, 9.5, { 0.72, 0.76, 0.82 }, "LEFT", false)
    mob.infoText:SetPoint("TOPLEFT", pf, "RIGHT", 12, -3)

    local function IconBtn(tex, ptTip, enTip, onClick)
        local b = CreateFrame("Button", nil, hdr)
        b:SetSize(26, 26)
        local bbg = b:CreateTexture(nil, "BACKGROUND"); bbg:SetTexture(INV_MEDIA .. "SlotRound"); bbg:SetAllPoints(b); bbg:SetVertexColor(0.05, 0.08, 0.12, 0.92)
        local rim = b:CreateTexture(nil, "BORDER"); rim:SetTexture(MEDIA_ROOT .. "MapUI\\Rim"); rim:SetAllPoints(b); rim:SetVertexColor(0.80, 0.75, 0.62, 0.90)
        local ico = b:CreateTexture(nil, "ARTWORK"); ico:SetTexture(tex); ico:SetSize(13, 13); ico:SetPoint("CENTER"); ico:SetVertexColor(0.76, 0.86, 0.94)
        b:SetScript("OnEnter", function(self) ico:SetVertexColor(1, 1, 1); GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(Azaath.L(ptTip, enTip)); GameTooltip:Show() end)
        b:SetScript("OnLeave", function() ico:SetVertexColor(0.76, 0.86, 0.94); GameTooltip:Hide() end)
        b:SetScript("OnClick", function() Azaath.PlaySound("igMainMenuOptionCheckBoxOn"); onClick() end)
        return b
    end
    local btnClose = IconBtn(MEDIA_ROOT .. "MapUI\\Close", "Fechar", "Close", function() M:Close() end)
    btnClose:SetPoint("RIGHT", -2, 0)
    local btnMax = IconBtn(MEDIA_ROOT .. "MapUI\\Maximize", "Tela cheia", "Fullscreen", function() U.ToggleSanctuaryWindow() end)
    btnMax:SetPoint("RIGHT", btnClose, "LEFT", -6, 0)

    local orb = CreateFrame("Frame", nil, hdr)
    orb:SetSize(46, 46); orb:SetPoint("RIGHT", btnMax, "LEFT", -14, 0)
    local orbArt = orb:CreateTexture(nil, "ARTWORK")
    orbArt:SetTexture(SHEET_MEDIA .. "ItemPowerOrb"); orbArt:SetSize(46, 46); orbArt:SetPoint("CENTER")
    mob.ilvlText = MakeText(orb, fontCinzel, 14, { 0.82, 0.95, 0.98 }, "CENTER", false)
    mob.ilvlText:SetPoint("CENTER", 0, 0)
    orb:EnableMouse(true)
    orb:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(Azaath.L("Poder de Item", "Item Level")); GameTooltip:Show() end)
    orb:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Barra de navegação no estilo NavLine + NavFlare + NavChevron
    local nav = CreateFrame("Frame", nil, f)
    nav:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(HEADER_H + 2))
    nav:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -(HEADER_H + 2))
    nav:SetHeight(NAV_H)

    local navCluster = CreateFrame("Frame", nil, nav)
    navCluster:SetHeight(NAV_H); navCluster:SetPoint("LEFT", 0, 0)
    local horizon = navCluster:CreateTexture(nil, "BORDER")
    horizon:SetTexture(SHEET_MEDIA .. "NavLine"); horizon:SetBlendMode("ADD")
    horizon:SetHeight(3); horizon:SetPoint("LEFT", 8, -10); horizon:SetPoint("RIGHT", -8, -10); horizon:SetVertexColor(1, 1, 1, 0.24)

    mob.tabBtns = {}
    for i, def in ipairs(MAIN_TABS) do
        local t = CreateFrame("Button", nil, navCluster)
        t.key, t.def = def.key, def
        t.text = MakeText(t, fontCinzel, 11.5, { 0.62, 0.68, 0.74 }, "CENTER", false)
        t.text:SetPoint("CENTER", 0, 2)

        t.flare = t:CreateTexture(nil, "ARTWORK", nil, 1)
        t.flare:SetTexture(SHEET_MEDIA .. "NavFlare"); t.flare:SetBlendMode("ADD")
        t.flare:SetSize(220, 32); t.flare:SetPoint("CENTER", t, "CENTER", 0, -10); t.flare:Hide()

        t.chev = t:CreateTexture(nil, "ARTWORK", nil, 2)
        t.chev:SetTexture(SHEET_MEDIA .. "NavChevron"); t.chev:SetBlendMode("ADD")
        t.chev:SetSize(11, 11); t.chev:SetPoint("CENTER", t, "CENTER", 0, -18); t.chev:Hide()

        t:SetScript("OnClick", function() Azaath.PlaySound("igMainMenuOptionCheckBoxOn"); U.MobileSelectTab(def.key) end)
        t:SetScript("OnEnter", function(self) if U.current ~= self.key then self.text:SetTextColor(0.90, 0.94, 0.98) end end)
        t:SetScript("OnLeave", function(self) if U.current ~= self.key then self.text:SetTextColor(0.62, 0.68, 0.74) end end)
        mob.tabBtns[i] = t
    end
    local function LayoutMobTabs()
        local nx = 0
        for _, t in ipairs(mob.tabBtns) do
            t.text:SetText(Azaath.Upper(Azaath.L(t.def.pt, t.def.en)))
            local tw = floor((t.text:GetStringWidth() or 70) + 32)
            t:SetSize(tw, NAV_H); t:ClearAllPoints(); t:SetPoint("LEFT", nx, 0); nx = nx + tw
        end
        navCluster:SetWidth(max(1, nx))
    end
    LayoutMobTabs()

    local moreBtn = MakeAzaathButton(nav, Azaath.L("Outras  v", "More  v"), 88, 24, function()
        local items = { title = Azaath.L("Abrir em Tela Cheia", "Open Fullscreen") }
        for _, def in ipairs(EXTRA_TABS) do
            items[#items + 1] = {
                text = Azaath.L(def.pt, def.en),
                func = function()
                    M.db.tab = def.key; M.db.windowMode = false
                    U.MobileClose(true)
                    if U.frame then U.frame:Show() end
                end,
            }
        end
        Azaath:ShowMenu(items)
    end)
    moreBtn:SetPoint("RIGHT", 0, 2)

    Azaath:RegisterRelocalize(function()
        LayoutMobTabs()
        moreBtn.text:SetText(Azaath.L("Outras  v", "More  v"))
        for _, fn in ipairs(mob.relocalizers) do pcall(fn) end
        U.mobileDirty = true
        U.MobileRefresh()
    end)

    -- Área de conteúdo
    local content = CreateFrame("Frame", nil, f)
    content:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(HEADER_H + NAV_H + 6))
    content:SetSize(CONTENT_W, CONTENT_H)
    mob.content = content

    for _, def in ipairs(MAIN_TABS) do
        local pg = CreateFrame("Frame", nil, content)
        pg:SetAllPoints(content); pg:Hide()
        mob.pages[def.key] = pg
        if mob.builders[def.key] then mob.builders[def.key](pg) end
    end

    local elapsed = 0
    f:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.25 then return end
        elapsed = 0
        if U.mobileDirty then
            U.mobileDirty = false
            U.MobileRefresh(U.current)
        elseif U.current == "character" and mob.refreshCharVitals then
            mob.refreshCharVitals()
        end
    end)
    f:SetScript("OnHide", function()
        local prof = Azaath:GetModule("Professions")
        if prof and prof.MobileAttachProf then prof:MobileAttachProf(nil) end
    end)
    return f
end

function U.MobileRefresh(onlyTab)
    local f = U.mobileFrame
    if not (f and f:IsShown()) then return end
    if onlyTab and onlyTab ~= U.current then return end

    if mob.portrait and _G.SetPortraitTexture then pcall(SetPortraitTexture, mob.portrait, "player") end
    mob.nameText:SetText(Azaath.Upper(UnitName("player") or ""))
    mob.infoText:SetText(Azaath.Upper(format(Azaath.L("NÍVEL %d %s %s", "LEVEL %d %s %s"), UnitLevel("player") or 0, UnitRace("player") or "", UnitClass("player") or "")))
    local cm = U.Char and U.Char()
    mob.ilvlText:SetText(tostring(cm and cm.AverageItemLevel and cm.AverageItemLevel() or 0))

    local fn = mob.refreshers[U.current]
    if fn then fn() end
end

function U.MobileSelectTab(key)
    local valid = false
    for _, d in ipairs(MAIN_TABS) do if d.key == key then valid = true break end end
    if not valid then key = "character" end
    U.current = key
    M.db.tab = key

    for _, t in ipairs(mob.tabBtns or {}) do
        local act = (t.key == key)
        t.flare:SetShown(act); t.chev:SetShown(act)
        if act then t.text:SetTextColor(0.86, 0.96, 1.0) else t.text:SetTextColor(0.62, 0.68, 0.74) end
    end
    for k, pg in pairs(mob.pages or {}) do pg:SetShown(k == key) end
    U.MobileRefresh()
end

function U.MobileOpen(tab)
    local f = BuildMobileWindow()
    local pos = M.db.mobilePos
    f:ClearAllPoints()
    if pos and pos.left and pos.top then
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end
    if not f:IsShown() then
        f:Show()
        Azaath.PlaySound("igCharacterInfoOpen")
    end
    U.MobileSelectTab(tab or M.db.tab or "character")
end

function U.MobileClose(quiet)
    local f = U.mobileFrame
    if f and f:IsShown() then
        f:Hide()
        if not quiet then Azaath.PlaySound("igCharacterInfoClose") end
    end
end
