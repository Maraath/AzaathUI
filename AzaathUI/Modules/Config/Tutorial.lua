--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config/Tutorial.lua
    Tutorial ilustrado do AzaathUI.

      * 17 capítulos em quatro grupos: A Ficha do Personagem (Santuário,
        Grimório, Talentos, Ofícios, Relicário, Masmorras), Seu Personagem
        (barras, placas, quadros, mochila, abertura), O Mundo (mapa/bússola/
        missões e combate) e Ajustes (módulos, atalhos, conclusão).
      * Cada aba da ficha usa o print real da interface (Media/Tutorial/*.blp,
        gerado por tools/tutorial-media) com marcadores numerados e legenda.
      * As páginas de barras, placas, quadros e mochila aplicam a escolha na
        hora, para o jogador ver o resultado antes de concluir.
      * Escolhas que só valem depois de /reload ficam marcadas e o botão final
        vira "Aplicar e recarregar".
      * Abre sozinho na primeira vez (Azaath.db.tutorial.seen) e nunca em
        combate: esconde ao entrar e retoma ao sair.

    Este arquivo é grande de propósito (uma página por capítulo) e agrupa tudo
    em T.* para não estourar o limite de 200 locais por arquivo.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.ConfigUI
local M = Azaath:NewModule("Tutorial")

local ipairs, pairs, type, format = ipairs, pairs, type, string.format
local floor, max, min = math.floor, math.max, math.min
local tinsert = table.insert
local C, MEDIA, L, A = U.C, U.MEDIA, U.L, U.Apply
local ART = U.ART
local SHOT = "Interface\\AddOns\\AzaathUI\\Media\\Tutorial\\"

local T = { step = 1, reload = false, built = false }
U.TUT = T
U.OpenTutorial = function() M.Open() end

local win, shade, pages, pageBar, header, footer
local RefreshAll, Show, Localize

--------------------------------------------------------------------------------
-- Medidas do tutorial
--------------------------------------------------------------------------------
T.W, T.H = 1320, 800
T.PAD, T.HEAD, T.FOOT, T.RAIL = 26, 84, 62, 224
T.CX = T.PAD + T.RAIL + 16
T.CW = T.W - T.CX - T.PAD
T.CH = T.H - T.HEAD - T.FOOT - 8
T.SHOTW, T.SHOTH = 600, 338
T.RIGHTW = 410
T.RIGHTH = 386
T.ROWY = -468
T.ROWH = 178

--------------------------------------------------------------------------------
-- Imagens (medidas reais e tela POT em Media/Tutorial)
--------------------------------------------------------------------------------
T.IMG = {
    sanctuary       = { 1024, 576, 1024, 1024 },
    grimoire        = { 1024, 576, 1024, 1024 },
    talents         = { 1024, 576, 1024, 1024 },
    professions     = { 1024, 576, 1024, 1024 },
    reliquary       = { 1024, 576, 1024, 1024 },
    dungeons        = { 1024, 576, 1024, 1024 },
    bars_modern     = { 644, 184, 1024, 256 },
    bars_minimal    = { 616, 176, 1024, 256 },
    bars_blizzard   = { 1216, 136, 2048, 256 },
    plates_azaath   = { 304, 164, 512, 256 },
    plates_modern   = { 480, 196, 512, 256 },
    plates_zerker   = { 300, 192, 512, 256 },
    plates_minimal  = { 320, 156, 512, 256 },
    frames_azaath   = { 416, 84, 512, 128 },
    frames_zerker   = { 472, 96, 512, 128 },
    frames_blizzard = { 336, 172, 512, 256 },
    bag_azaath      = { 496, 764, 512, 1024 },
    bag_classic     = { 416, 700, 512, 1024 },
    inv_panel       = { 208, 496, 256, 512 },
    inv_camera      = { 1024, 680, 1024, 1024 },
    inv_bags        = { 436, 696, 512, 1024 },
}

-- Converte coordenadas da imagem (0..1) para coordenadas da tela POT.
function T.UV(name, u0, u1, v0, v1)
    local m = T.IMG[name]
    local uw, vh = m[1] / m[3], m[2] / m[4]
    return u0 * uw, u1 * uw, v0 * vh, v1 * vh
end

--------------------------------------------------------------------------------
-- Capítulos
--------------------------------------------------------------------------------
T.PAGES = {
    { key = "welcome", group = 1, kind = "cover" },

    { key = "sanctuary", group = 1, kind = "info", img = "sanctuary", tab = "character", keycap = "C",
      dots = { { 0.50, 0.075 }, { 0.085, 0.55 }, { 0.865, 0.235 }, { 0.52, 0.885 } } },
    { key = "grimoire", group = 1, kind = "info", img = "grimoire", tab = "spellbook", keycap = "C / P",
      dots = { { 0.105, 0.30 }, { 0.395, 0.42 }, { 0.675, 0.36 }, { 0.855, 0.855 } } },
    { key = "talents", group = 1, kind = "info", img = "talents", tab = "talents", keycap = "C",
      dots = { { 0.49, 0.42 }, { 0.235, 0.55 }, { 0.85, 0.43 }, { 0.80, 0.87 } } },
    { key = "professions", group = 1, kind = "info", img = "professions", tab = "professions", keycap = "K",
      dots = { { 0.075, 0.35 }, { 0.30, 0.195 }, { 0.40, 0.62 }, { 0.79, 0.55 } } },
    { key = "reliquary", group = 1, kind = "info", img = "reliquary", tab = "drops", keycap = "C",
      dots = { { 0.14, 0.12 }, { 0.16, 0.45 }, { 0.45, 0.45 }, { 0.86, 0.35 } } },
    { key = "dungeons", group = 1, kind = "info", img = "dungeons", tab = "dungeons", keycap = "C",
      dots = { { 0.12, 0.31 }, { 0.30, 0.34 }, { 0.87, 0.31 }, { 0.45, 0.76 } } },

    { key = "bars", group = 2, kind = "variant", img = "bars_minimal",
      path = "actionbars.layout", reload = true, action = "edit",
      onSet = function() A.Layout() end,
      opts = { { v = "az", img = "bars_minimal" },
               { v = "split", img = "bars_modern" },
               { v = "blizzard", img = "bars_blizzard" } } },
    { key = "plates", group = 2, kind = "variant", img = "plates_modern",
      path = "nameplates.style", action = "plates",
      onSet = function(v) A.SyncPlateStyle(v); A.SyncPlateSetting() end,
      opts = { { v = "auto", img = "plates_modern" },
               { v = "azaath", img = "plates_azaath" },
               { v = "zerker", img = "plates_zerker" },
               { v = "minimal", img = "plates_minimal" } } },
    { key = "frames", group = 2, kind = "variant", img = "frames_azaath",
      path = "skin", reload = true,
      onSet = function()
          if Azaath.ApplySkinLook then Azaath.ApplySkinLook() end
          A.Layout()
      end,
      opts = { { v = "modern", img = "frames_azaath" },
               { v = "bdo", img = "frames_zerker" },
               { v = "blizzard", img = "frames_blizzard" } } },
    { key = "bag", group = 2, kind = "variant", img = "bag_azaath",
      path = "inventory.style", reload = true, action = "bag",
      opts = { { v = "azaath", img = "bag_azaath" },
               { v = "classic", img = "bag_classic" } } },
    { key = "openmode", group = 2, kind = "variant", img = "inv_camera",
      path = "inventory.openMode",
      onSet = function(v) A.InventoryUnified(v == "camera") end,
      opts = { { v = "camera", img = "inv_camera" },
               { v = "panel", img = "inv_panel" },
               { v = "bags", img = "inv_bags" } } },

    { key = "world", group = 3, kind = "cards", cards = {
        { icon = "INV_Misc_Spyglass_03", path = "compass.enabled", apply = A.CompassEnabled },
        { icon = "INV_Misc_Map_01", path = "minimap.enabled", reload = true },
        { icon = "INV_Misc_Book_09", path = "worldmap.enabled", reload = true },
        { icon = "INV_Misc_Book_08", path = "questtracker.enabled", reload = true },
        { icon = "Ability_Hunter_Pathfinding", path = "questnav.magicPath", apply = A.MagicPath },
        { icon = "INV_Misc_Eye_01", path = "olho.enabled", apply = A.Olho },
    } },
    { key = "actioncam", group = 3, kind = "cam" },
    { key = "combat", group = 3, kind = "cards", cards = {
        { icon = "Spell_Fire_FlameBolt", path = "castbar.player.enabled", reload = true },
        { icon = "Spell_Holy_WordFortitude", path = "auras.playerBuffs.enabled", reload = true },
        { icon = "Ability_Warrior_Rampage", path = "combattext.enabled" },
        { icon = "Ability_Marksmanship", path = "actionbars.rotation.enabled", apply = A.Rotation },
        { icon = "INV_Misc_Coin_02", path = "lootBeam.enabled", apply = A.LootBeam },
        { icon = "INV_Misc_Coin_01", path = "lootCelebration.enabled", apply = A.LootCelebration },
    } },

    { key = "modules", group = 4, kind = "modules" },
    { key = "shortcuts", group = 4, kind = "list" },
    { key = "finish", group = 4, kind = "finish" },
}

--------------------------------------------------------------------------------
-- Módulos em destaque (mesmos caminhos do assistente, Setup.lua)
--------------------------------------------------------------------------------
T.MODULES = {
    { key = "actionbars", icon = "Ability_DualWield",
      paths = { "actionbars.enabled", "actionbars.stance.enabled", "actionbars.pet.enabled", "hideBlizzard.actionBars" } },
    { key = "player", icon = "INV_Misc_Head_Human_01",
      paths = { "unitframes.player.enabled", "hideBlizzard.playerFrame" } },
    { key = "target", icon = "Ability_Hunter_SniperShot",
      paths = { "unitframes.target.enabled", "hideBlizzard.targetFrame" } },
    { key = "nameplates", icon = "Ability_Warrior_BattleShout", paths = { "nameplates.enabled" } },
    { key = "minimap", icon = "INV_Misc_Spyglass_03",
      paths = { "minimap.enabled", "hideBlizzard.minimap" } },
    { key = "worldmap", icon = "INV_Misc_Map_01", paths = { "worldmap.enabled" } },
    { key = "inventory", icon = "INV_Misc_Bag_08", paths = { "inventory.enabled" } },
    { key = "sheet", icon = "INV_Misc_Book_09", paths = { "sheet.enabled" } },
}

--------------------------------------------------------------------------------
-- Atalhos e comandos (o clique executa quando há comando)
--------------------------------------------------------------------------------
T.CMDS = {
    { k = "C", run = function() return "char" end },
    { k = "P", run = function() return "grimoire" end },
    { k = "K", run = function() return "professions" end },
    { k = "B", run = function() return "bag" end },
    { k = "M", run = function() return "map" end },
    { binding = "AZAATH_MOUSELOOK" },
    { k = "F" },
    { k = "G" },
    { k = "/azaath", run = function() return "config" end },
    { k = "/azaath edit", run = function() return "edit" end },
    { k = "/azaath tutorial" },
    { k = "/azaath setup" },
    { k = "/azplates", run = function() return "plates" end },
    { k = "/olho", run = function() return "olho" end },
    { k = "/saques", run = function() return "saques" end },
    { k = "ESC" },
}

--------------------------------------------------------------------------------
-- Utilidades
--------------------------------------------------------------------------------
local function Fade(f, to, dur, done)
    f.fFrom, f.fTo, f.fT, f.fDur, f.fDone = f:GetAlpha(), to, 0, dur or 0.2, done
    f:SetScript("OnUpdate", function(self, e)
        self.fT = self.fT + e
        local p = min(1, self.fT / self.fDur)
        p = 1 - (1 - p) * (1 - p)
        self:SetAlpha(self.fFrom + (self.fTo - self.fFrom) * p)
        if self.slideY and self.slideParent then
            local y = self.slideY * (1 - p)
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", self.slideParent, "TOPLEFT", 0, -y)
            self:SetPoint("BOTTOMRIGHT", self.slideParent, "BOTTOMRIGHT", 0, -y)
        end
        if p >= 1 then
            self:SetScript("OnUpdate", nil)
            local d = self.fDone
            self.fDone = nil
            if d then d(self) end
        end
    end)
end

local function Upper(s) return Azaath.Upper and Azaath.Upper(s) or s end

function T.Plate(parent, alpha, borderA)
    local card = CreateFrame("Frame", nil, parent)
    U.Box(card, C.card, alpha or 0.55, C.gold, borderA or 0.18)
    U.CardCorners(card, 0.5, 12)
    return card
end

function T.CardTitle(card, key, x, y)
    local mark = U.Tex(card, "ARTWORK", MEDIA .. "Diamond", C.cyan[1], C.cyan[2], C.cyan[3])
    mark:SetSize(9, 9)
    mark:SetPoint("TOPLEFT", x, y - 3)
    local t = U.Text(card, 12, C.accent, Azaath.media.fontBold)
    t:SetWordWrap(false)
    t:SetPoint("TOPLEFT", mark, "TOPRIGHT", 8, 2)
    t.key = key
    return t
end

function T.Shot(parent, x, y, w, h)
    local card = CreateFrame("Frame", nil, parent)
    card:SetSize(w or T.SHOTW, h or T.SHOTH)
    card:SetPoint("TOPLEFT", x, y)
    U.Box(card, C.bg, 0.96, C.gold, 0.32)
    U.CardCorners(card, 0.85, 16)
    card.w, card.h = w or T.SHOTW, h or T.SHOTH
    card.bg = card:CreateTexture(nil, "BORDER")
    card.bg:SetPoint("TOPLEFT", 1, -1)
    card.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    card.main = card:CreateTexture(nil, "ARTWORK")
    card.main:SetPoint("CENTER")
    local glow = U.Tex(card, "BACKGROUND", MEDIA .. "Glow", C.cyan[1], C.cyan[2], C.cyan[3], 0.10)
    glow:SetAllPoints()
    glow:SetBlendMode("ADD")
    return card
end

-- Mostra a imagem inteira (contain) e usa uma copia escurecida (cover) de fundo.
function T.SetShot(card, name)
    if not name or not T.IMG[name] then return end
    local img = T.IMG[name]
    local iw, ih, cw, ch = img[1], img[2], img[3], img[4]
    local uMax, vMax = iw / cw, ih / ch
    local s = min(card.w / iw, card.h / ih)
    card.main:SetTexture(SHOT .. name)
    card.main:SetSize(floor(iw * s + 0.5), floor(ih * s + 0.5))
    card.main:ClearAllPoints()
    card.main:SetPoint("CENTER")
    card.main:SetTexCoord(0, uMax, 0, vMax)
    -- fundo: para imagens panorâmicas um painel escuro; para as altas, a mesma
    -- imagem preenchendo o cartão (recorte central) e escurecida.
    local imgAspect, cardAspect = iw / ih, card.w / card.h
    if imgAspect > cardAspect * 1.18 then
        card.bg:SetColorTexture(0.020, 0.034, 0.048, 0.92)
        card.bg:SetTexCoord(0, 1, 0, 1)
    else
        local u, v = 1, 1
        if imgAspect > cardAspect then u = min(1, cardAspect / imgAspect)
        else v = min(1, imgAspect / cardAspect) end
        local uc0, uc1 = (1 - u) / 2, (1 + u) / 2
        local vc0, vc1 = (1 - v) / 2, (1 + v) / 2
        card.bg:SetTexture(SHOT .. name)
        card.bg:SetSize(card.w, card.h)
        card.bg:ClearAllPoints()
        card.bg:SetPoint("TOPLEFT", 1, -1)
        card.bg:SetPoint("BOTTOMRIGHT", -1, 1)
        card.bg:SetTexCoord(uc0 * uMax, uc1 * uMax, vc0 * vMax, vc1 * vMax)
        card.bg:SetVertexColor(0.40, 0.48, 0.58, 0.30)
    end
    card.img = name
end

-- Miniatura recortada no centro (para os chips de variante).
function T.Thumb(tex, name, w, h)
    local img = T.IMG[name]
    local iw, ih, cw, ch = img[1], img[2], img[3], img[4]
    tex:SetTexture(SHOT .. name)
    tex:SetSize(w, h)
    local u, v = 1, 1
    if iw / ih > w / h then u = (w / h) / (iw / ih) else v = (iw / ih) / (w / h) end
    local uc0, uc1 = (1 - u) / 2, (1 + u) / 2
    local vc0, vc1 = (1 - v) / 2, (1 + v) / 2
    tex:SetTexCoord(uc0 * (iw / cw), uc1 * (iw / cw), vc0 * (ih / ch), vc1 * (ih / ch))
end

function T.Head(p, key)
    p.kick = U.Text(p, 11, C.accent, Azaath.media.fontBold)
    p.kick:SetWordWrap(false)
    p.kick:SetPoint("TOPLEFT", 2, -2)
    p.title = U.Text(p, 23, C.cream, Azaath.media.fontTitleB)
    p.title:SetWordWrap(false)
    p.title:SetPoint("TOPLEFT", 0, -18)
    p.sub = U.Text(p, 14, C.dim, Azaath.media.fontItalic)
    p.sub:SetWordWrap(false)
    p.sub:SetPoint("TOPLEFT", 1, -50)
    local line = U.Tex(p, "ARTWORK", Azaath.media.blank)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, -70)
    line:SetPoint("TOPRIGHT", 0, -70)
    Azaath.Gradient(line, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], 0.45,
        C.gold[1], C.gold[2], C.gold[3], 0)
end

function T.Btn(parent, key, width, onClick, kind, height)
    local b = U.Button(parent, "", width, onClick, kind)
    b:SetHeight(height or 30)
    b.text:SetFont(Azaath.media.fontBold, 13, "")
    b.labelKey = key
    return b
end

function T.Bullets(parent, x, y, w, count)
    local list = {}
    for i = 1, count or 3 do
        local mark = U.Tex(parent, "ARTWORK", MEDIA .. "Diamond", C.cyan[1], C.cyan[2], C.cyan[3], 0.9)
        mark:SetSize(8, 8)
        local t = U.Text(parent, 13, C.cream)
        t:SetWidth(w)
        t:SetSpacing(2)
        list[i] = { mark = mark, text = t }
    end
    return list
end

function T.LayoutBullets(list, x, y, w)
    local cy = y
    for _, b in ipairs(list) do
        b.mark:ClearAllPoints()
        b.mark:SetPoint("TOPLEFT", x, cy - 6)
        b.text:SetWidth(w - 16)
        b.text:ClearAllPoints()
        b.text:SetPoint("TOPLEFT", x + 16, cy)
        cy = cy - (b.text:GetStringHeight() or 16) - 11
    end
    return cy
end

function T.Dot(shot, n, u, v)
    local b = CreateFrame("Button", nil, shot)
    b:SetSize(24, 24)
    b:SetPoint("CENTER", shot, "TOPLEFT", floor(u * shot.w + 0.5), -floor(v * shot.h + 0.5))
    b.disc = U.Tex(b, "ARTWORK", MEDIA .. "Disc", 0.02, 0.05, 0.08, 0.90)
    b.disc:SetAllPoints()
    b.ring = U.Tex(b, "OVERLAY", MEDIA .. "Ring", C.cyan[1], C.cyan[2], C.cyan[3], 0.95)
    b.ring:SetSize(26, 26)
    b.ring:SetPoint("CENTER")
    b.num = U.Text(b, 12, C.cyan, Azaath.media.fontBold, "OVERLAY")
    b.num:SetPoint("CENTER", 0, 0)
    b.num:SetText(n)
    b:SetScript("OnEnter", function(self)
        self:SetSize(30, 30)
        self.disc:SetAllPoints()
        self.ring:SetSize(32, 32)
        self.num:SetTextColor(1, 1, 1)
        if self.legend then self.legend:SetAlpha(1) end
        U.Tooltip(self, format(L("tut.dot"), n), L("tut.c." .. self.pageKey .. "." .. n))
    end)
    b:SetScript("OnLeave", function(self)
        self:SetSize(24, 24)
        self.disc:SetAllPoints()
        self.ring:SetSize(26, 26)
        self.num:SetTextColor(C.cyan[1], C.cyan[2], C.cyan[3])
        if self.legend then self.legend:SetAlpha(0.82) end
        U.HideTip()
    end)
    return b
end

function T.LegendNum(parent, n)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(20, 20)
    local d = U.Tex(f, "ARTWORK", MEDIA .. "Disc", 0.02, 0.05, 0.08, 0.9)
    d:SetAllPoints()
    local r = U.Tex(f, "OVERLAY", MEDIA .. "Ring", C.cyan[1], C.cyan[2], C.cyan[3], 0.85)
    r:SetSize(21, 21)
    r:SetPoint("CENTER")
    local t = U.Text(f, 11, C.cyan, Azaath.media.fontBold, "OVERLAY")
    t:SetPoint("CENTER")
    t:SetText(n)
    return f
end

--------------------------------------------------------------------------------
-- Página 1: capa
--------------------------------------------------------------------------------
function T.BuildCover(p, def)
    local ring = U.Tex(p, "ARTWORK", ART .. "EmblemRing", C.cyan[1], C.cyan[2], C.cyan[3], 0.5)
    ring:SetSize(78, 78)
    ring:SetPoint("TOPLEFT", -6, -8)
    if U.Spin then U.Spin(ring, 46) end
    local gem = U.Tex(p, "OVERLAY", ART .. "Emblem")
    gem:SetSize(56, 56)
    gem:SetPoint("CENTER", ring, "CENTER")

    p.kick = U.Text(p, 11, C.accent, Azaath.media.fontBold)
    p.kick:SetPoint("TOPLEFT", 0, -100)
    p.title = U.Text(p, 30, C.cream, Azaath.media.fontTitleB)
    p.title:SetWidth(580)
    p.title:SetSpacing(4)
    p.title:SetPoint("TOPLEFT", 0, -118)
    p.sub = U.Text(p, 15, C.gold, Azaath.media.fontItalic)
    p.sub:SetWidth(560)
    p.sub:SetPoint("TOPLEFT", 2, -220)
    p.body = U.Text(p, 14, C.cream)
    p.body:SetWidth(545)
    p.body:SetSpacing(3)
    p.body:SetPoint("TOPLEFT", 2, -258)

    p.chips = {}
    for i = 1, 3 do
        local c = CreateFrame("Frame", nil, p)
        c:SetSize(170, 32)
        c:SetPoint("TOPLEFT", 2 + (i - 1) * 178, -356)
        U.Box(c, C.card, 0.8, C.gold, 0.22)
        c.t = U.Text(c, 11, C.cream, Azaath.media.fontBold)
        c.t:SetPoint("CENTER")
        p.chips[i] = c
    end

    p.start = T.Btn(p, "tut.start", 230, function() Show(2) end, "primary", 42)
    p.start:SetPoint("TOPLEFT", 2, -410)
    p.jump = T.Btn(p, "tut.skipToEnd", 240, function() Show(#T.PAGES) end, "ghost", 42)
    p.jump:SetPoint("LEFT", p.start, "RIGHT", 8, 0)

    p.foot = U.Text(p, 12, C.dim, Azaath.media.fontItalic)
    p.foot:SetWidth(560)
    p.foot:SetSpacing(2)
    p.foot:SetPoint("TOPLEFT", 2, -472)

    local shot = T.Shot(p, 620, -30, 408, 584)
    T.SetShot(shot, "sanctuary")
    p.shot = shot
    -- recorte retrato do Santuário para a capa
    local tex = shot.main
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", 3, -3)
    tex:SetPoint("BOTTOMRIGHT", -3, 3)
    tex:SetTexCoord(T.UV("sanctuary", 0.29, 0.71, 0.02, 0.98))

    local cap = CreateFrame("Frame", nil, shot)
    cap:SetPoint("BOTTOMLEFT", 1, 1)
    cap:SetPoint("BOTTOMRIGHT", -1, 1)
    cap:SetHeight(56)
    local shadeT = U.Tex(cap, "BACKGROUND", Azaath.media.blank, 0, 0, 0, 0.85)
    shadeT:SetAllPoints()
    Azaath.Gradient(shadeT, "VERTICAL", 0, 0, 0, 0, 0, 0, 0, 0.92)
    p.cap = U.Text(cap, 12, C.cream, Azaath.media.fontItalic)
    p.cap:SetPoint("LEFT", 14, 4)
    p.cap:SetWidth(380)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p.welcome.kick")))
        p.title:SetText(L("tut.p.welcome.title"))
        p.sub:SetText(L("tut.p.welcome.sub"))
        p.body:SetText(L("tut.p.welcome.body"))
        for i, c in ipairs(p.chips) do c.t:SetText(L("tut.p.welcome.chip" .. i)) end
        p.start.text:SetText(L("tut.start"))
        p.jump.text:SetText(L("tut.skipToEnd"))
        p.foot:SetText(L("tut.p.welcome.foot"))
        p.cap:SetText(L("tut.p.welcome.cap"))
        p.start:SetWidth(max(190, p.start.text:GetStringWidth() + 40))
        p.jump:SetWidth(max(190, p.jump.text:GetStringWidth() + 34))
    end
end

--------------------------------------------------------------------------------
-- Página de informação (print + marcadores + texto)
--------------------------------------------------------------------------------
function T.BuildInfo(p, def)
    p.pageKey = def.key
    T.Head(p, def.key)
    local shot = T.Shot(p, 0, -72, T.SHOTW, T.SHOTH)
    T.SetShot(shot, def.img)
    p.shot = shot
    p.dots = {}
    for n, pos in ipairs(def.dots or {}) do
        local d = T.Dot(shot, n, pos[1], pos[2])
        d.pageKey = def.key
        p.dots[n] = d
    end

    local right = T.Plate(p, 0.5)
    right:SetPoint("TOPLEFT", T.CW - T.RIGHTW, -72)
    right:SetSize(T.RIGHTW, T.RIGHTH)
    p.right = right
    p.rightTitle = T.CardTitle(right, "tut.about", 18, -16)
    p.body = U.Text(right, 14, C.cream)
    p.body:SetWidth(378)
    p.body:SetSpacing(2)
    p.body:SetPoint("TOPLEFT", 18, -40)
    p.bullets = T.Bullets(right, 18, -40, 378, 3)
    p.keycap = CreateFrame("Frame", nil, right)
    p.keycap:SetSize(160, 34)
    p.keycap:SetPoint("BOTTOMRIGHT", -18, 16)
    U.Box(p.keycap, C.bg, 0.9, C.gold, 0.4)
    p.keycap.text = U.Text(p.keycap, 12, C.accent, Azaath.media.fontBold)
    p.keycap.text:SetPoint("CENTER")

    local leg = T.Plate(p, 0.5)
    leg:SetPoint("TOPLEFT", 0, T.ROWY)
    leg:SetSize(T.SHOTW, T.ROWH)
    p.leg = leg
    p.legTitle = T.CardTitle(leg, "tut.legend", 18, -14)
    p.legRows = {}
    for i = 1, 4 do
        local row = CreateFrame("Frame", nil, leg)
        row:SetSize(286, 70)
        row:SetPoint("TOPLEFT", 16 + ((i - 1) % 2) * 296, -34 - floor((i - 1) / 2) * 70)
        row.num = T.LegendNum(row, i)
        row.num:SetPoint("TOPLEFT", 0, -2)
        row.text = U.Text(row, 12, C.dim)
        row.text:SetWidth(256)
        row.text:SetSpacing(1)
        row.text:SetPoint("TOPLEFT", 26, 0)
        row:EnableMouse(true)
        p.legRows[i] = row
        if p.dots[i] then
            p.dots[i].legend = row
            row.dot = p.dots[i]
            row:SetScript("OnEnter", function(self)
                self.text:SetTextColor(C.cream[1], C.cream[2], C.cream[3])
                if self.dot then self.dot.ring:SetVertexColor(1, 1, 1) end
            end)
            row:SetScript("OnLeave", function(self)
                self.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
                if self.dot then self.dot.ring:SetVertexColor(C.cyan[1], C.cyan[2], C.cyan[3]) end
            end)
        end
    end

    local tip = T.Plate(p, 0.5)
    tip:SetPoint("TOPLEFT", T.CW - T.RIGHTW, T.ROWY)
    tip:SetSize(T.RIGHTW, T.ROWH)
    p.tip = tip
    p.tipTitle = T.CardTitle(tip, "tut.tip", 18, -14)
    p.tipText = U.Text(tip, 12, C.dim, Azaath.media.fontItalic)
    p.tipText:SetWidth(378)
    p.tipText:SetSpacing(2)
    p.tipText:SetPoint("TOPLEFT", 18, -40)
    p.open = T.Btn(tip, "tut.openGame", 190, function() T.OpenSheet(def.tab) end, "ghost", 30)
    p.open:SetPoint("BOTTOMLEFT", 14, 12)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        p.rightTitle:SetText(Upper(L("tut.about")))
        p.body:SetText(L("tut.p." .. def.key .. ".body"))
        for i, b in ipairs(p.bullets) do b.text:SetText(L("tut.p." .. def.key .. ".b" .. i)) end
        p.legTitle:SetText(Upper(L("tut.legend")))
        for i, row in ipairs(p.legRows) do row.text:SetText(L("tut.c." .. def.key .. "." .. i)) end
        p.tipTitle:SetText(Upper(L("tut.tip")))
        p.tipText:SetText(L("tut.p." .. def.key .. ".tip"))
        p.open.text:SetText(L("tut.openGame"))
        p.open:SetWidth(max(170, p.open.text:GetStringWidth() + 34))
        p.keycap.text:SetText(format(L("tut.key"), def.keycap or "C"))
        p.keycap:SetWidth(max(120, p.keycap.text:GetStringWidth() + 30))
        T.LayoutBullets(p.bullets, 18, -(p.body:GetStringHeight() or 0) - 56, 378)
    end
end

--------------------------------------------------------------------------------
-- Páginas com variantes aplicadas ao vivo
--------------------------------------------------------------------------------
function T.BuildVariant(p, def)
    p.pageKey = def.key
    p.opts = def.opts
    T.Head(p, def.key)
    local shot = T.Shot(p, 0, -72, T.SHOTW, T.SHOTH)
    T.SetShot(shot, def.img)
    p.shot = shot

    p.right = T.Plate(p, 0.5)
    p.right:SetPoint("TOPLEFT", T.CW - T.RIGHTW, -72)
    p.right:SetSize(T.RIGHTW, T.RIGHTH)
    p.rightTitle = T.CardTitle(p.right, "tut.about", 18, -16)
    p.body = U.Text(p.right, 14, C.cream)
    p.body:SetWidth(378)
    p.body:SetSpacing(2)
    p.body:SetPoint("TOPLEFT", 18, -40)
    p.bullets = T.Bullets(p.right, 18, -40, 378, 3)

    p.chipRow = CreateFrame("Frame", nil, p)
    p.chipRow:SetPoint("TOPLEFT", 0, -416)
    p.chipRow:SetSize(T.SHOTW, 36)
    p.chips = {}
    local n = #def.opts
    local gap = 10
    local cw = floor((T.SHOTW - gap * (n - 1)) / n)
    for i, opt in ipairs(def.opts) do
        local b = CreateFrame("Button", nil, p.chipRow)
        b:SetSize(cw, 36)
        b:SetPoint("LEFT", p.chipRow, "LEFT", (i - 1) * (cw + gap), 0)
        U.Box(b, C.bg, 0.92, C.gold, 0.22)
        b.thumb = U.Tex(b, "ARTWORK")
        T.Thumb(b.thumb, opt.img, 46, 26)
        b.thumb:SetPoint("LEFT", 10, 0)
        b.label = U.Text(b, 12, C.dim, Azaath.media.fontBold)
        b.label:SetWordWrap(false)
        b.label:SetPoint("LEFT", b.thumb, "RIGHT", 8, 0)
        b.label:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b.opt = opt
        b.page = p
        b.mark = U.Tex(b, "OVERLAY", MEDIA .. "Diamond", C.cyan[1], C.cyan[2], C.cyan[3])
        b.mark:SetSize(8, 8)
        b.mark:SetPoint("TOPRIGHT", -6, -6)
        b:SetScript("OnEnter", function(self) T.PaintChip(self, true) end)
        b:SetScript("OnLeave", function(self) T.PaintChip(self, false) end)
        b:SetScript("OnClick", function(self) T.Choose(p, self.opt.v) end)
        p.chips[i] = b
    end

    local status = T.Plate(p, 0.5)
    status:SetPoint("TOPLEFT", 0, T.ROWY)
    status:SetSize(T.SHOTW, T.ROWH)
    p.status = status
    p.statusTitle = T.CardTitle(status, "tut.current", 18, -14)
    p.statusValue = U.Text(status, 20, C.cyan, Azaath.media.fontTitleB)
    p.statusValue:SetWordWrap(false)
    p.statusValue:SetWidth(560)
    p.statusValue:SetPoint("TOPLEFT", 18, -40)
    p.statusNote = U.Text(status, 12, C.dim)
    p.statusNote:SetWidth(360)
    p.statusNote:SetSpacing(1)
    p.statusNote:SetPoint("TOPLEFT", 18, -78)
    p.action = T.Btn(status, "tut.action." .. (def.action or "none"), 190, function()
        T.DoAction(def.action)
    end, "ghost", 30)
    p.action:SetPoint("BOTTOMLEFT", 14, 12)
    p.action:SetShown(def.action ~= nil)

    local tip = T.Plate(p, 0.5)
    tip:SetPoint("TOPLEFT", T.CW - T.RIGHTW, T.ROWY)
    tip:SetSize(T.RIGHTW, T.ROWH)
    p.tip = tip
    p.tipTitle = T.CardTitle(tip, "tut.tip", 18, -14)
    p.tipText = U.Text(tip, 12, C.dim, Azaath.media.fontItalic)
    p.tipText:SetWidth(378)
    p.tipText:SetSpacing(2)
    p.tipText:SetPoint("TOPLEFT", 18, -40)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        p.rightTitle:SetText(Upper(L("tut.about")))
        p.body:SetText(L("tut.p." .. def.key .. ".body"))
        for i, b in ipairs(p.bullets) do b.text:SetText(L("tut.p." .. def.key .. ".b" .. i)) end
        for _, c in ipairs(p.chips) do c.label:SetText(L("tut.v." .. def.key .. "." .. c.opt.v)) end
        p.statusTitle:SetText(Upper(L("tut.current")))
        p.statusNote:SetText(L("tut.p." .. def.key .. ".note"))
        p.tipTitle:SetText(Upper(L("tut.tip")))
        p.tipText:SetText(L("tut.p." .. def.key .. ".tip"))
        if def.action then p.action.text:SetText(L("tut.action." .. def.action)) end
        T.LayoutBullets(p.bullets, 18, -(p.body:GetStringHeight() or 0) - 56, 378)
        p.Refresh()
    end
    function p.Refresh()
        local cur = T.GetPath(def.path)
        for _, c in ipairs(p.chips) do T.PaintChip(c, c:IsMouseOver()) end
        p.statusValue:SetText(L("tut.v." .. def.key .. "." .. tostring(cur or def.opts[1].v)))
        if def.reload then
            p.statusNote:SetTextColor(T.reload and C.reload[1] or C.dim[1],
                T.reload and C.reload[2] or C.dim[2], T.reload and C.reload[3] or C.dim[3])
        end
    end
end

function T.PaintChip(c, hover)
    local cur = c.page and T.GetPath(c.page.def.path)
    local on = c.opt and cur == c.opt.v
    local bc = on and C.cyan or (hover and C.accent or C.gold)
    c:SetBackdropColor(on and 0.06 or C.bg[1], on and 0.12 or C.bg[2], on and 0.17 or C.bg[3], on and 0.98 or 0.92)
    c:SetBackdropBorderColor(bc[1], bc[2], bc[3], on and 0.95 or (hover and 0.75 or 0.22))
    c.label:SetTextColor(on and C.cyan[1] or (hover and C.cream[1] or C.dim[1]),
        on and C.cyan[2] or (hover and C.cream[2] or C.dim[2]),
        on and C.cyan[3] or (hover and C.cream[3] or C.dim[3]))
    c.mark:SetShown(on)
    c.thumb:SetDesaturated(not on and not hover)
    c.thumb:SetAlpha(on and 1 or (hover and 0.9 or 0.7))
end

function T.GetPath(path)
    local t, k = U.Resolve(path)
    return t and t[k]
end

function T.Choose(p, v)
    local def = p.def or T.PAGES[T.step]
    if not def or not def.path then return end
    Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
    local t, k = U.Resolve(def.path)
    if t then t[k] = v end
    if def.onSet then
        local ok, err = pcall(def.onSet, v)
        if not ok and Azaath.LogError then Azaath.LogError("AzaathUI tutorial " .. tostring(err)) end
    end
    if def.reload then
        T.reload = true
        if U.MarkReload then U.MarkReload() end
    end
    local shot = p.shot
    if shot then
        local opt = p.opts and T.FindOpt(p.opts, v)
        if opt and opt.img ~= shot.img then
            T.SetShot(shot, opt.img)
            shot:SetAlpha(0)
            Fade(shot, 1, 0.18)
        end
    end
    RefreshAll()
end

function T.FindOpt(opts, v)
    for _, o in ipairs(opts) do if o.v == v then return o end end
end

function T.DoAction(kind)
    if kind == "plates" then
        T.Close()
        C_Timer.After(0.2, function()
            local ok, err = pcall(A.TestPlates)
            if not ok and Azaath.LogError then Azaath.LogError("AzaathUI tutorial " .. tostring(err)) end
        end)
        return
    end
    if kind == "edit" then T.Run("edit") return end
    if kind == "bag" then T.Run("bag") return end
end

-- Fecha o tutorial e abre a ficha já na aba certa (ou executa um comando).
function T.OpenSheet(tab)
    T.Close()
    C_Timer.After(0.18, function()
        local sheet = Azaath:GetModule("Sheet")
        local ok, err
        if sheet and sheet.Open then
            ok, err = pcall(sheet.Open, sheet, tab or "character")
        else
            ok, err = pcall(Azaath.commands.char)
        end
        if not ok and Azaath.LogError then Azaath.LogError("AzaathUI tutorial " .. tostring(err)) end
    end)
end

function T.Run(which)
    if which == "char" then T.OpenSheet("character") return end
    if which == "grimoire" then T.OpenSheet("spellbook") return end
    if which == "professions" then T.OpenSheet("professions") return end
    T.Close()
    C_Timer.After(0.18, function()
        local fn = Azaath.commands and Azaath.commands[which]
        if fn then
            local ok, err = pcall(fn)
            if not ok and Azaath.LogError then Azaath.LogError("AzaathUI tutorial " .. tostring(err)) end
        end
    end)
end

--------------------------------------------------------------------------------
-- Página da Câmera Action (interruptor grande, aplicado na hora)
--------------------------------------------------------------------------------
T.IGNORE_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
    LALT = true, RALT = true, UNKNOWN = true }
T.MOUSE_BINDS = { RightButton = "BUTTON2", MiddleButton = "BUTTON3",
    Button4 = "BUTTON4", Button5 = "BUTTON5" }

function T.WithMods(key)
    return (IsAltKeyDown and IsAltKeyDown() and "ALT-" or "")
        .. (IsControlKeyDown and IsControlKeyDown() and "CTRL-" or "")
        .. (IsShiftKeyDown and IsShiftKeyDown() and "SHIFT-" or "") .. key
end

function T.KeyLabel(key)
    if not key or key == "" then return L("ui.keyNone") end
    if _G.GetBindingText then
        local ok, txt = pcall(_G.GetBindingText, key, "KEY_")
        if ok and type(txt) == "string" and txt ~= "" and not txt:match("^KEY_") then return txt end
        ok, txt = pcall(_G.GetBindingText, key)
        if ok and type(txt) == "string" and txt ~= "" then return txt end
    end
    return key
end

function T.KeySave(b, key)
    if U.SetBindingKey then U.SetBindingKey(b.binding, key, b.applyFn) end
    Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
    b:Refresh()
end

function T.KeyStart(b)
    if InCombatLockdown and InCombatLockdown() then return end
    b.listening = true
    b:EnableKeyboard(true)
    if b.EnableMouseWheel then b:EnableMouseWheel(true) end
    if b.SetPropagateKeyboardInput then pcall(b.SetPropagateKeyboardInput, b, false) end
    b:SetBackdropColor(C.accent[1] * 0.30, C.accent[2] * 0.22, C.accent[3] * 0.08, 1)
    b:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
    b.text:SetText(L("tut.cam.press"))
    b.text:SetTextColor(1, 0.94, 0.76)
end

function T.KeyStop(b)
    b.listening = false
    b:EnableKeyboard(false)
    if b.EnableMouseWheel then b:EnableMouseWheel(false) end
    if b.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
        pcall(b.SetPropagateKeyboardInput, b, true)
    end
    b:Refresh()
end

function T.KeyButton(parent, binding, applyFn)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(140, 34)
    b.binding, b.applyFn = binding, applyFn
    U.Box(b, C.bg, 0.95, C.gold, 0.40)
    b.text = U.Text(b, 13, C.accent, Azaath.media.fontBold)
    b.text:SetWordWrap(false)
    b.text:SetJustifyH("CENTER")
    b.text:SetPoint("LEFT", 6, 0)
    b.text:SetPoint("RIGHT", -6, 0)
    b:SetScript("OnMouseDown", function(self, mouseBtn)
        if not self.listening then return end
        if mouseBtn == "LeftButton" then
            self.suppressClick = true
            T.KeyStop(self)
            return
        end
        if T.MOUSE_BINDS[mouseBtn] then
            T.KeySave(self, T.WithMods(T.MOUSE_BINDS[mouseBtn]))
            T.KeyStop(self)
        end
    end)
    b:SetScript("OnClick", function(self)
        if self.suppressClick then self.suppressClick = nil; return end
        if not self.listening then T.KeyStart(self) end
    end)
    b:SetScript("OnKeyDown", function(self, key)
        if not self.listening then
            if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
                pcall(self.SetPropagateKeyboardInput, self, true)
            end
            self:EnableKeyboard(false)
            return
        end
        if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, false) end
        if key == "ESCAPE" then T.KeyStop(self) return end
        if T.IGNORE_KEYS[key] then return end
        if key == "BACKSPACE" or key == "DELETE" then
            T.KeySave(self, nil)
        else
            T.KeySave(self, T.WithMods(key))
        end
        T.KeyStop(self)
    end)
    b:SetScript("OnMouseWheel", function(self, delta)
        if not self.listening then return end
        T.KeySave(self, T.WithMods(delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"))
        T.KeyStop(self)
    end)
    b:SetScript("OnHide", function(self)
        if self.listening then T.KeyStop(self) end
    end)
    b:EnableKeyboard(false)
    if b.EnableMouseWheel then b:EnableMouseWheel(false) end
    if b.SetPropagateKeyboardInput then pcall(b.SetPropagateKeyboardInput, b, true) end
    b:SetScript("OnEnter", function(self)
        if self.listening then return end
        U.Tooltip(self, L("tut.cam.key"), L("tut.cam.keyHint"))
    end)
    b:SetScript("OnLeave", function() U.HideTip() end)
    function b:Refresh()
        if self.listening then
            self.text:SetText(L("tut.cam.press"))
            return
        end
        self.text:SetText(T.KeyLabel(_G.GetBindingKey and _G.GetBindingKey(self.binding)))
        self:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.95)
        self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.45)
        self.text:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
    end
    b:Refresh()
    return b
end

function T.CamSwitch(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(380, 70)
    b.track = U.Tex(b, "ARTWORK", Azaath.media.blank, 0.10, 0.16, 0.21, 0.95)
    b.track:SetSize(100, 46)
    b.track:SetPoint("LEFT", 0, 0)
    b.knob = U.Tex(b, "OVERLAY", MEDIA .. "Disc", C.cyan[1], C.cyan[2], C.cyan[3])
    b.knob:SetSize(36, 36)
    b.knob:SetPoint("CENTER", b.track, "LEFT", 18, 0)
    b.name = U.Text(b, 19, C.cream, Azaath.media.fontTitleB)
    b.name:SetWordWrap(false)
    b.name:SetPoint("TOPLEFT", b.track, "TOPRIGHT", 18, -4)
    b.state = U.Text(b, 12, C.dim, Azaath.media.fontBold)
    b.state:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 1, -2)
    b:SetScript("OnClick", function(self)
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        Azaath.db.actioncam.enabled = not Azaath.db.actioncam.enabled
        if Azaath.db.actioncam.enabled then T.camForced = false end
        local ok, err = pcall(A.ActionCam)
        if not ok and Azaath.LogError then Azaath.LogError("AzaathUI tutorial " .. tostring(err)) end
        RefreshAll()
        self:Refresh()
    end)
    function b:Refresh()
        local on = T.GetPath("actioncam.enabled") and true or false
        self.knob:ClearAllPoints()
        self.knob:SetPoint("CENTER", self.track, on and "RIGHT" or "LEFT", on and -16 or 16, 0)
        self.track:SetColorTexture(on and C.cyan[1] * 0.40 or 0.10, on and C.cyan[2] * 0.40 or 0.16,
            on and C.cyan[3] * 0.40 or 0.21, 0.95)
        self.knob:SetVertexColor(on and C.cyan[1] or 0.55, on and C.cyan[2] or 0.58, on and C.cyan[3] or 0.62)
        self.state:SetText(on and L("tut.cam.on") or L("tut.cam.off"))
        self.state:SetTextColor(on and C.cyan[1] or C.dim[1], on and C.cyan[2] or C.dim[2],
            on and C.cyan[3] or C.dim[3])
        self.name:SetTextColor(on and C.cream[1] or C.dim[1], on and C.cream[2] or C.dim[2],
            on and C.cream[3] or C.dim[3])
    end
    return b
end

function T.BuildCam(p, def)
    p.pageKey = def.key
    T.Head(p, def.key)

    p.panel = T.Plate(p, 0.55)
    p.panel:SetPoint("TOPLEFT", 0, -72)
    p.panel:SetSize(T.SHOTW, T.SHOTH)
    p.rays = U.Tex(p.panel, "BACKGROUND", MEDIA .. "Rays", C.cyan[1], C.cyan[2], C.cyan[3], 0.10)
    p.rays:SetSize(360, 360)
    p.rays:SetPoint("CENTER", 0, 26)
    p.rays:SetBlendMode("ADD")
    if U.Spin then U.Spin(p.rays, 70) end
    p.ring = U.Tex(p.panel, "ARTWORK", ART .. "EmblemRing", C.cyan[1], C.cyan[2], C.cyan[3], 0.42)
    p.ring:SetSize(210, 210)
    p.ring:SetPoint("CENTER", 0, 26)
    if U.Spin then U.Spin(p.ring, 44) end
    p.emblem = U.Tex(p.panel, "OVERLAY", ART .. "Emblem")
    p.emblem:SetSize(96, 96)
    p.emblem:SetPoint("CENTER", 0, 26)

    p.switch = T.CamSwitch(p.panel)
    p.switch:SetPoint("CENTER", 0, -86)

    p.panelNote = U.Text(p.panel, 11, C.dim, Azaath.media.fontItalic)
    p.panelNote:SetWidth(560)
    p.panelNote:SetJustifyH("CENTER")
    p.panelNote:SetSpacing(1)
    p.panelNote:SetPoint("BOTTOM", 0, 12)

    p.right = T.Plate(p, 0.5)
    p.right:SetPoint("TOPLEFT", T.CW - T.RIGHTW, -72)
    p.right:SetSize(T.RIGHTW, T.RIGHTH)
    p.rightTitle = T.CardTitle(p.right, "tut.about", 18, -16)
    p.body = U.Text(p.right, 14, C.cream)
    p.body:SetWidth(378)
    p.body:SetSpacing(2)
    p.body:SetPoint("TOPLEFT", 18, -40)
    p.bullets = T.Bullets(p.right, 18, -40, 378, 4)
    p.rule = U.Text(p.right, 11, C.accent, Azaath.media.fontItalic)
    p.rule:SetWidth(378)
    p.rule:SetSpacing(1)
    p.rule:SetPoint("BOTTOMLEFT", 18, 16)

    p.keys = T.Plate(p, 0.5)
    p.keys:SetPoint("TOPLEFT", 0, T.ROWY)
    p.keys:SetSize(T.SHOTW, T.ROWH)
    p.keysTitle = T.CardTitle(p.keys, "tut.cam.keys", 18, -14)
    p.keyRows = {}
    for i = 1, 3 do
        p.keyRows[i] = CreateFrame("Frame", nil, p.keys)
        p.keyRows[i]:SetSize(560, i == 1 and 52 or 38)
        p.keyRows[i]:SetPoint("TOPLEFT", 18, i == 1 and -36 or (i == 2 and -92 or -134))
        U.Box(p.keyRows[i], C.bg, 0.55, C.gold, 0.12)
        p.keyRows[i].label = U.Text(p.keyRows[i], 12, C.dim)
        p.keyRows[i].label:SetWidth(i == 1 and 396 or 480)
        p.keyRows[i].label:SetSpacing(1)
        p.keyRows[i].label:SetPoint("LEFT", i == 1 and 144 or 52, 0)
        if i == 1 then
            p.keyBtn = T.KeyButton(p.keyRows[i], "AZAATH_MOUSELOOK", A.ActionCam)
            p.keyBtn:SetWidth(120)
            p.keyBtn:SetPoint("LEFT", 12, 0)
        else
            p.keyRows[i].chip = U.Text(p.keyRows[i], 12, C.cyan, Azaath.media.fontBold)
            p.keyRows[i].chip:SetWordWrap(false)
            p.keyRows[i].chip:SetPoint("LEFT", 12, 0)
            p.keyRows[i].chip:SetText(({ "", "F", "G" })[i])
        end
    end

    p.tip = T.Plate(p, 0.5)
    p.tip:SetPoint("TOPLEFT", T.CW - T.RIGHTW, T.ROWY)
    p.tip:SetSize(T.RIGHTW, T.ROWH)
    p.tipTitle = T.CardTitle(p.tip, "tut.tip", 18, -14)
    p.tipText = U.Text(p.tip, 12, C.dim, Azaath.media.fontItalic)
    p.tipText:SetWidth(378)
    p.tipText:SetSpacing(1)
    p.tipText:SetPoint("TOPLEFT", 18, -38)
    p.cfgBtn = T.Btn(p.tip, "tut.cam.panel", 200, function() T.Run("config") end, "ghost", 30)
    p.cfgBtn:SetPoint("BOTTOMLEFT", 14, 12)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        p.rightTitle:SetText(Upper(L("tut.about")))
        p.body:SetText(L("tut.p." .. def.key .. ".body"))
        for i, bl in ipairs(p.bullets) do bl.text:SetText(L("tut.p." .. def.key .. ".b" .. i)) end
        p.rule:SetText(L("tut.cam.rule"))
        p.keysTitle:SetText(Upper(L("tut.cam.keys")))
        for i, row in ipairs(p.keyRows) do row.label:SetText(L("tut.cam.k" .. i)) end
        p.tipTitle:SetText(Upper(L("tut.tip")))
        p.tipText:SetText(L("tut.p." .. def.key .. ".tip"))
        p.cfgBtn.text:SetText(L("tut.cam.panel"))
        p.cfgBtn:SetWidth(max(170, p.cfgBtn.text:GetStringWidth() + 30))
        p.switch.name:SetText(L("tut.cam.name"))
        p.keyBtn:Refresh()
        T.LayoutBullets(p.bullets, 18, -(p.body:GetStringHeight() or 0) - 56, 378)
        p.Refresh()
    end
    function p.Refresh()
        p.switch:Refresh()
        p.keyBtn:Refresh()
        p.panelNote:SetText(L(T.camForced and "tut.cam.forced" or "tut.cam.note"))
    end
end


--------------------------------------------------------------------------------
-- Página de cartões com interruptor (mundo / combate)
--------------------------------------------------------------------------------
function T.BuildCards(p, def)
    p.pageKey = def.key
    T.Head(p, def.key)
    p.cards = {}
    local w, h, gap = floor((T.CW - 30) / 3), 268, 15
    for i, info in ipairs(def.cards) do
        local col, row = (i - 1) % 3, floor((i - 1) / 3)
        local card = CreateFrame("Frame", nil, p)
        card:SetSize(w, h)
        card:SetPoint("TOPLEFT", col * (w + gap), -72 - row * (h + 8))
        U.Box(card, C.card, 0.72, C.gold, 0.16)
        U.CardCorners(card, 0.45, 11)
        card.icon = CreateFrame("Frame", nil, card)
        card.icon:SetSize(38, 38)
        card.icon:SetPoint("TOPLEFT", 16, -16)
        U.Box(card.icon, C.bg, 0.9, C.gold, 0.35)
        card.icon.tex = U.Tex(card.icon, "ARTWORK", "Interface\\Icons\\" .. info.icon)
        card.icon.tex:SetPoint("TOPLEFT", 2, -2)
        card.icon.tex:SetPoint("BOTTOMRIGHT", -2, 2)
        card.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        card.water = U.Tex(card, "BACKGROUND", "Interface\\Icons\\" .. info.icon, 1, 1, 1, 0.07)
        card.water:SetSize(124, 124)
        card.water:SetPoint("CENTER", 0, -26)
        card.water:SetDesaturated(true)
        card.title = U.Text(card, 14, C.cream, Azaath.media.fontBold)
        card.title:SetWidth(w - 78)
        card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 10, -6)
        card.desc = U.Text(card, 13, C.dim)
        card.desc:SetWidth(w - 32)
        card.desc:SetSpacing(1)
        card.desc:SetPoint("TOPLEFT", 16, -70)
        card.sw = T.Switch(card, info)
        card.sw:SetPoint("BOTTOMLEFT", 16, 16)
        local sep = U.Tex(card, "ARTWORK", Azaath.media.blank, C.gold[1], C.gold[2], C.gold[3], 0.12)
        sep:SetHeight(1)
        sep:SetPoint("BOTTOMLEFT", 16, 50)
        sep:SetPoint("BOTTOMRIGHT", -16, 50)
        card.idx = i
        p.cards[i] = card
    end
    p.tip = U.Text(p, 12, C.dim, Azaath.media.fontItalic)
    p.tip:SetWidth(T.CW - 20)
    p.tip:SetJustifyH("CENTER")
    p.tip:SetPoint("TOP", 0, -628)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        for i, card in ipairs(p.cards) do
            card.title:SetText(L("tut.card." .. def.key .. "." .. i))
            card.desc:SetText(L("tut.card." .. def.key .. "." .. i .. "d"))
            card.sw:Localize()
        end
        p.tip:SetText(L("tut.p." .. def.key .. ".tip"))
    end
    function p.Refresh()
        for _, card in ipairs(p.cards) do card.sw:Refresh() end
    end
end

function T.Switch(parent, info)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(130, 28)
    b.path = info.path
    b.applyFn = info.apply
    b.needsReload = info.reload
    b.track = U.Tex(b, "ARTWORK", Azaath.media.blank, 0.10, 0.16, 0.21, 0.95)
    b.track:SetSize(44, 24)
    b.track:SetPoint("LEFT", 0, 0)
    b.knob = U.Tex(b, "OVERLAY", MEDIA .. "Disc", C.cyan[1], C.cyan[2], C.cyan[3])
    b.knob:SetSize(20, 20)
    b.knob:SetPoint("CENTER", b.track, "LEFT", 14, 0)
    b.text = U.Text(b, 12, C.dim, Azaath.media.fontBold)
    b.text:SetWordWrap(false)
    b.text:SetPoint("LEFT", b.track, "RIGHT", 9, 0)
    b:SetScript("OnClick", function(self)
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        local t, k = U.Resolve(self.path)
        if t then t[k] = not t[k] end
        if self.applyFn then
            local ok, err = pcall(self.applyFn, t and t[k])
            if not ok and Azaath.LogError then Azaath.LogError("AzaathUI tutorial " .. tostring(err)) end
        end
        if self.needsReload then
            T.reload = true
            if U.MarkReload then U.MarkReload() end
        end
        RefreshAll()
        self:Refresh()
    end)
    function b:Localize() self:Refresh() end
    function b:Refresh()
        local on = T.GetPath(self.path) and true or false
        self.knob:ClearAllPoints()
        self.knob:SetPoint("CENTER", self.track, on and "RIGHT" or "LEFT", on and -12 or 12, 0)
        self.track:SetColorTexture(on and C.cyan[1] * 0.45 or 0.10, on and C.cyan[2] * 0.45 or 0.16,
            on and C.cyan[3] * 0.45 or 0.21, 0.95)
        self.knob:SetVertexColor(on and C.cyan[1] or 0.55, on and C.cyan[2] or 0.58, on and C.cyan[3] or 0.62)
        self.text:SetText(on and L("tut.on") or L("tut.off"))
        self.text:SetTextColor(on and C.cyan[1] or C.dim[1], on and C.cyan[2] or C.dim[2], on and C.cyan[3] or C.dim[3])
    end
    return b
end

--------------------------------------------------------------------------------
-- Página de módulos (AzaathUI x Blizzard)
--------------------------------------------------------------------------------
function T.BuildModules(p, def)
    p.pageKey = def.key
    T.Head(p, def.key)
    p.rows = {}
    local w, h = floor((T.CW - 24) / 2), 94
    for i, info in ipairs(T.MODULES) do
        local col, row = (i - 1) % 2, floor((i - 1) / 2)
        local r = CreateFrame("Frame", nil, p)
        r:SetSize(w, h)
        r:SetPoint("TOPLEFT", col * (w + 24), -78 - row * (h + 14))
        U.Box(r, C.card, 0.7, C.gold, 0.16)
        U.CardCorners(r, 0.45, 10)
        r.icon = CreateFrame("Frame", nil, r)
        r.icon:SetSize(40, 40)
        r.icon:SetPoint("LEFT", 14, 0)
        U.Box(r.icon, C.bg, 0.9, C.gold, 0.35)
        r.icon.tex = U.Tex(r.icon, "ARTWORK", "Interface\\Icons\\" .. info.icon)
        r.icon.tex:SetPoint("TOPLEFT", 2, -2)
        r.icon.tex:SetPoint("BOTTOMRIGHT", -2, 2)
        r.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = U.Text(r, 14, C.cream, Azaath.media.fontBold)
        r.name:SetWidth(250)
        r.name:SetWordWrap(false)
        r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 12, -18)
        r.desc = U.Text(r, 13, C.dim)
        r.desc:SetWidth(240)
        r.desc:SetSpacing(1)
        r.desc:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 12, -42)
        r.m = info
        r.seg = T.Seg(r, info, 170, 30)
        r.seg:SetPoint("RIGHT", -10, 0)
        p.rows[i] = r
    end

    p.note = U.Text(p, 12, C.dim, Azaath.media.fontItalic)
    p.note:SetWidth(T.CW - 40)
    p.note:SetJustifyH("CENTER")
    p.note:SetPoint("TOP", 0, -510)

    p.full = T.Btn(p, "tut.fullSetup", 280, function() T.RunSetup() end, "primary", 34)
    p.full:SetPoint("TOP", 0, -536)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        for _, r in ipairs(p.rows) do
            r.name:SetText(L("setup.m." .. r.m.key))
            r.desc:SetText(L("setup.m." .. r.m.key, 2) or "")
            r.seg:Localize()
        end
        p.note:SetText(L("tut.p." .. def.key .. ".note"))
        p.full.text:SetText(L("tut.fullSetup"))
        p.full:SetWidth(max(240, p.full.text:GetStringWidth() + 40))
    end
    function p.Refresh() for _, r in ipairs(p.rows) do r.seg:Refresh() end end
end

function T.Seg(parent, info, width, height)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(width, height)
    f.btns = {}
    for i, on in ipairs({ true, false }) do
        local b = CreateFrame("Button", nil, f)
        b:SetSize((width - 4) / 2, height)
        b:SetPoint("LEFT", f, "LEFT", (i - 1) * (width / 2) + 1, 0)
        Azaath.SetBackdrop(b, U.Backdrop())
        b.text = U.Text(b, 12, C.dim, Azaath.media.fontBold)
        b.text:SetPoint("CENTER")
        b.on = on
        b:SetScript("OnClick", function()
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            for _, path in ipairs(info.paths) do
                local t, k = U.Resolve(path)
                if t then t[k] = on end
            end
            T.reload = true
            RefreshAll()
        end)
        f.btns[i] = b
    end
    function f:Localize()
        self.btns[1].text:SetText(L("tut.addon"))
        self.btns[2].text:SetText(L("tut.blizz"))
        self:Refresh()
    end
    function f:Refresh()
        local addon = T.GetPath(info.paths[1]) and true or false
        for _, b in ipairs(self.btns) do
            local sel = (b.on == addon)
            b:SetBackdropColor(sel and C.cyan[1] * 0.22 or 0, sel and C.cyan[2] * 0.24 or 0, sel and C.cyan[3] * 0.26 or 0, sel and 1 or 0.35)
            b:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], sel and 0.9 or 0.15)
            b.text:SetTextColor(sel and C.cyan[1] or C.dim[1], sel and C.cyan[2] or C.dim[2], sel and C.cyan[3] or C.dim[3])
        end
    end
    f:Localize()
    return f
end

function T.RunSetup()
    T.Close()
    C_Timer.After(0.18, function()
        if U.OpenSetup then U.OpenSetup() end
    end)
end

--------------------------------------------------------------------------------
-- Página de atalhos
--------------------------------------------------------------------------------
function T.BuildList(p, def)
    p.pageKey = def.key
    T.Head(p, def.key)
    p.rows = {}
    local w, h = floor((T.CW - 24) / 2), 58
    for i, cmd in ipairs(T.CMDS) do
        local col, row = (i - 1) % 2, floor((i - 1) / 2)
        local b = CreateFrame("Button", nil, p)
        b:SetSize(w, h)
        b:SetPoint("TOPLEFT", col * (w + 24), -72 - row * (h + 6))
        U.Box(b, C.card, 0.62, C.gold, 0.14)
        b.key = U.Text(b, 12, C.cyan, Azaath.media.fontBold)
        b.key:SetWordWrap(false)
        b.key:SetPoint("LEFT", 16, 10)
        b.key:SetText(cmd.binding and T.KeyLabel(_G.GetBindingKey and _G.GetBindingKey(cmd.binding)) or cmd.k)
        b.label = U.Text(b, 13, C.cream)
        b.label:SetWidth(w - 170)
        b.label:SetWordWrap(false)
        b.label:SetPoint("LEFT", 16, -11)
        b.run = cmd.run
        b:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.8)
            if self.run then U.Tooltip(self, L("tut.clickRun")) end
        end)
        b:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.14)
            U.HideTip()
        end)
        b:SetScript("OnClick", function(self)
            if not self.run then return end
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            local which = self.run()
            if which then T.Run(which) end
        end)
        p.rows[i] = b
    end
    p.tip = U.Text(p, 12, C.dim, Azaath.media.fontItalic)
    p.tip:SetWidth(T.CW - 40)
    p.tip:SetJustifyH("CENTER")
    p.tip:SetPoint("TOP", 0, -590)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        for i, b in ipairs(p.rows) do b.label:SetText(L("tut.cmd." .. i)) end
        p.tip:SetText(L("tut.p." .. def.key .. ".tip"))
        p.Refresh()
    end
    function p.Refresh()
        for i, b in ipairs(p.rows) do
            b.key:SetText(T.CMDS[i].binding and T.KeyLabel(_G.GetBindingKey and _G.GetBindingKey(T.CMDS[i].binding)) or T.CMDS[i].k)
        end
    end
end

--------------------------------------------------------------------------------
-- Página final: resumo + concluir
--------------------------------------------------------------------------------
function T.BuildFinish(p, def)
    p.pageKey = def.key
    T.Head(p, def.key)

    local card = T.Plate(p, 0.55)
    card:SetPoint("TOPLEFT", 0, -72)
    card:SetSize(600, 400)
    p.card = card
    p.sumTitle = T.CardTitle(card, "tut.summary", 18, -14)
    p.rows = {}
    for i = 1, 7 do
        local r = CreateFrame("Frame", nil, card)
        r:SetSize(568, 48)
        r:SetPoint("TOPLEFT", 16, -40 - (i - 1) * 50)
        U.Box(r, C.bg, 0.55, C.gold, 0.12)
        r.k = U.Text(r, 12, C.cream, Azaath.media.fontBold)
        r.k:SetPoint("TOPLEFT", 12, -6)
        r.st = U.Text(r, 11, C.dim)
        r.st:SetPoint("BOTTOMLEFT", 12, 7)
        r.v = U.Text(r, 12, C.cyan, Azaath.media.fontBold)
        r.v:SetWordWrap(false)
        r.v:SetJustifyH("RIGHT")
        r.v:SetPoint("RIGHT", -12, 0)
        r.v:SetPoint("LEFT", r.k, "RIGHT", 8, 0)
        p.rows[i] = r
    end

    local side = T.Plate(p, 0.55)
    side:SetPoint("TOPLEFT", T.CW - T.RIGHTW, -72)
    side:SetSize(T.RIGHTW, 400)
    p.side = side
    p.ready = U.Text(side, 21, C.gold, Azaath.media.fontTitleB)
    p.ready:SetWordWrap(false)
    p.ready:SetPoint("TOPLEFT", 22, -24)
    p.readyBody = U.Text(side, 12, C.cream)
    p.readyBody:SetWidth(366)
    p.readyBody:SetSpacing(2)
    p.readyBody:SetPoint("TOPLEFT", 22, -58)
    p.finish = T.Btn(side, "tut.finish", 320, function() M.Finish() end, "primary", 40)
    p.finish:SetPoint("TOPLEFT", 22, -164)
    p.setup = T.Btn(side, "tut.fullSetup", 320, function() T.RunSetup() end, "ghost", 34)
    p.setup:SetPoint("TOPLEFT", 22, -212)
    p.back = T.Btn(side, "tut.review", 320, function() Show(2) end, "ghost", 34)
    p.back:SetPoint("TOPLEFT", 22, -252)
    p.where = U.Text(side, 11, C.dim, Azaath.media.fontItalic)
    p.where:SetWidth(366)
    p.where:SetSpacing(2)
    p.where:SetPoint("TOPLEFT", 22, -300)

    local foot = T.Plate(p, 0.5)
    foot:SetPoint("TOPLEFT", 0, -482)
    foot:SetSize(T.CW, 160)
    p.foot = foot
    p.footTitle = T.CardTitle(foot, "tut.quick", 18, -14)
    p.quick = {}
    for i, which in ipairs({ "char", "bag", "plates", "edit" }) do
        local b = T.Btn(foot, "tut.quick." .. which, 236, function() T.Run(which) end, i == 1 and "primary" or nil, 34)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 250, -42)
        p.quick[i] = b
    end
    p.footText = U.Text(foot, 11, C.dim, Azaath.media.fontItalic)
    p.footText:SetWidth(T.CW - 32)
    p.footText:SetSpacing(2)
    p.footText:SetPoint("TOPLEFT", 16, -90)

    function p.Localize()
        p.kick:SetText(Upper(L("tut.p." .. def.key .. ".kick")))
        p.title:SetText(L("tut.p." .. def.key .. ".title"))
        p.sub:SetText(L("tut.p." .. def.key .. ".sub"))
        p.sumTitle:SetText(Upper(L("tut.summary")))
        for i, r in ipairs(p.rows) do
            r.k:SetText(L("tut.sum." .. i))
            r.st:SetText(L("tut.sum." .. i .. "d"))
        end
        p.ready:SetText(L("tut.saved"))
        p.readyBody:SetText(L("tut.p.finish.body"))
        p.finish.text:SetText(T.reload and L("tut.applyReload") or L("tut.finish"))
        p.finish:SetWidth(max(280, p.finish.text:GetStringWidth() + 44))
        p.setup.text:SetText(L("tut.fullSetup"))
        p.back.text:SetText(L("tut.review"))
        p.where:SetText(L("tut.p.finish.where"))
        p.footTitle:SetText(Upper(L("tut.quick")))
        for i, which in ipairs({ "char", "bag", "plates", "edit" }) do
            p.quick[i].text:SetText(L("tut.quick." .. which))
            p.quick[i]:SetWidth(max(180, p.quick[i].text:GetStringWidth() + 34))
        end
        p.footText:SetText(L("tut.p.finish.foot"))
        p.Refresh()
    end
    function p.Refresh()
        local vals = {
            L("o.skin=" .. tostring(T.GetPath("skin"))),
            L("o.actionbars.layout=" .. tostring(T.GetPath("actionbars.layout"))),
            L("o.nameplates.style=" .. tostring(T.GetPath("nameplates.style"))),
            L("o.inventory.style=" .. tostring(T.GetPath("inventory.style"))),
            L("o.inventory.openMode=" .. tostring(T.GetPath("inventory.openMode"))),
            format("%d / %d", T.ModuleCount(), #T.MODULES),
            T.GetPath("actioncam.enabled") and L("tut.cam.on") or L("tut.cam.off"),
        }
        for i, r in ipairs(p.rows) do r.v:SetText(vals[i] or "") end
        p.finish.text:SetText(T.reload and L("tut.applyReload") or L("tut.finish"))
        p.finish:SetWidth(max(280, p.finish.text:GetStringWidth() + 44))
    end
end

function T.ModuleCount()
    local n = 0
    for _, m in ipairs(T.MODULES) do if T.GetPath(m.paths[1]) then n = n + 1 end end
    return n
end

--------------------------------------------------------------------------------
-- Navegação
--------------------------------------------------------------------------------
T.BUILDERS = {
    cover = T.BuildCover,
    info = T.BuildInfo,
    variant = T.BuildVariant,
    cards = T.BuildCards,
    cam = T.BuildCam,
    modules = T.BuildModules,
    list = T.BuildList,
    finish = T.BuildFinish,
}

function T.BuildPages()
    pages = {}
    for i, def in ipairs(T.PAGES) do
        local p = CreateFrame("Frame", nil, win.body)
        p:SetAllPoints(win.body)
        p.slideParent = win.body
        p.def = def
        p:Hide()
        T.BUILDERS[def.kind](p, def)
        pages[i] = p
    end
end

--------------------------------------------------------------------------------
-- Barra lateral de capítulos
--------------------------------------------------------------------------------
function T.PaintRail()
    for i, b in ipairs(pageBar) do
        local cur = (i == T.step)
        local done = i < T.step
        local hover = b:IsMouseOver()
        local bc = cur and C.cyan or (hover and C.accent or C.gold)
        b:SetBackdropColor(cur and C.cyan[1] * 0.10 or 0, cur and C.cyan[2] * 0.16 or 0,
            cur and C.cyan[3] * 0.20 or 0, cur and 0.85 or (hover and 0.28 or 0))
        b:SetBackdropBorderColor(bc[1], bc[2], bc[3], cur and 0.75 or (hover and 0.4 or 0))
        b.stripe:SetShown(cur)
        b.num:SetTextColor(cur and C.cyan[1] or (done and C.gold[1] or C.dim[1]),
            cur and C.cyan[2] or (done and C.gold[2] or C.dim[2]),
            cur and C.cyan[3] or (done and C.gold[3] or C.dim[3]))
        b.label:SetTextColor(cur and C.cream[1] or (hover and C.cream[1] or C.dim[1]),
            cur and C.cream[2] or (hover and C.cream[2] or C.dim[2]),
            cur and C.cream[3] or (hover and C.cream[3] or C.dim[3]))
        b.dot:SetShown(done)
    end
end

function T.BuildRail()
    pageBar = {}
    local rail = CreateFrame("Frame", nil, win)
    rail:SetPoint("TOPLEFT", T.PAD, -(T.HEAD + 2))
    rail:SetSize(T.RAIL, T.CH)
    U.Box(rail, C.bg, 0.35, C.gold, 0.10)
    U.CardCorners(rail, 0.3, 10)
    T.rail = rail

    local y, lastGroup = -10, nil
    for i, def in ipairs(T.PAGES) do
        if def.group ~= lastGroup then
            lastGroup = def.group
            y = y - 4
            local g = U.Text(rail, 11, C.gold, Azaath.media.fontBold)            g:SetWordWrap(false)
            g:SetPoint("TOPLEFT", 14, y)
            g.key = "tut.g." .. def.group
            T.railGroups = T.railGroups or {}
            T.railGroups[#T.railGroups + 1] = g
            local line = U.Tex(rail, "ARTWORK", Azaath.media.blank, C.gold[1], C.gold[2], C.gold[3], 0.16)
            line:SetHeight(1)
            line:SetPoint("LEFT", g, "RIGHT", 10, 0)
            line:SetPoint("RIGHT", rail, "RIGHT", -14, 0)
            y = y - 26
        end
        local b = CreateFrame("Button", nil, rail)
        b:SetSize(T.RAIL - 20, 26)
        b:SetPoint("TOPLEFT", 10, y)
        Azaath.SetBackdrop(b, U.Backdrop())
        b.stripe = U.Tex(b, "ARTWORK", Azaath.media.blank, C.cyan[1], C.cyan[2], C.cyan[3], 0.95)
        b.stripe:SetWidth(2)
        b.stripe:SetPoint("TOPLEFT", 0, -4)
        b.stripe:SetPoint("BOTTOMLEFT", 0, 4)
        b.num = U.Text(b, 11, C.dim, Azaath.media.fontBold)
        b.num:SetWordWrap(false)
        b.num:SetPoint("LEFT", 10, 0)
        b.num:SetText(i)
        b.label = U.Text(b, 12, C.dim)
        b.label:SetWordWrap(false)
        b.label:SetPoint("LEFT", 28, 0)
        b.label:SetPoint("RIGHT", -16, 0)
        b.dot = U.Tex(b, "OVERLAY", MEDIA .. "Diamond", C.gold[1], C.gold[2], C.gold[3], 0.9)
        b.dot:SetSize(6, 6)
        b.dot:SetPoint("RIGHT", -10, 0)
        b:SetScript("OnClick", function() Azaath.PlaySound("igMainMenuOptionCheckBoxOn"); Show(i) end)
        b:SetScript("OnEnter", function() T.PaintRail() end)
        b:SetScript("OnLeave", function() T.PaintRail() end)
        pageBar[i] = b
        y = y - 28
    end
    T.railEnd = y
end

--------------------------------------------------------------------------------
-- Cabeçalho, rodapé e janela
--------------------------------------------------------------------------------
function T.BuildHeader()
    local h = CreateFrame("Frame", nil, win)
    h:SetPoint("TOPLEFT", T.PAD, -22)
    h:SetPoint("TOPRIGHT", -T.PAD, -22)
    h:SetHeight(54)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() win:StartMoving() end)
    h:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
    T.header = h

    local ring = U.Tex(h, "ARTWORK", ART .. "EmblemRing", C.cyan[1], C.cyan[2], C.cyan[3], 0.55)
    ring:SetSize(58, 58)
    ring:SetPoint("LEFT", 0, 0)
    if U.Spin then U.Spin(ring, 38) end
    local gem = U.Tex(h, "OVERLAY", ART .. "Emblem")
    gem:SetSize(44, 44)
    gem:SetPoint("CENTER", ring, "CENTER")

    T.title = U.Text(h, 22, C.gold, Azaath.media.fontTitleB)
    T.title:SetWordWrap(false)
    T.title:SetPoint("TOPLEFT", ring, "TOPRIGHT", 12, -2)
    T.subtitle = U.Text(h, 12, C.dim, Azaath.media.fontItalic)
    T.subtitle:SetWordWrap(false)
    T.subtitle:SetPoint("TOPLEFT", T.title, "BOTTOMLEFT", 1, -2)

    T.close = U.IconButton(h, 32, MEDIA .. "MapUI\\Close", function() T.Close() end)
    T.close:SetPoint("RIGHT", 4, 0)

    T.lang = {}
    local prev
    for _, lang in ipairs({ "enUS", "ptBR" }) do
        local b = T.Btn(h, nil, 44, function()
            Azaath.db.config.lang = lang
            if U.Relocalize then U.Relocalize() elseif Azaath.RelocalizeAll then Azaath.RelocalizeAll() end
            Localize()
        end, nil, 26)
        b.text:SetText(lang == "ptBR" and "PT" or "EN")
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0)
        else b:SetPoint("RIGHT", T.close, "LEFT", -12, 0) end
        T.lang[lang] = b
        prev = b
    end

    local div = CreateFrame("Frame", nil, win)
    div:SetHeight(18)
    div:SetPoint("TOPLEFT", T.PAD, -(T.HEAD - 6))
    div:SetPoint("TOPRIGHT", -T.PAD, -(T.HEAD - 6))
    U.Divider(div, 0.4)
    T.PaintLang()
end

function T.PaintLang()
    local code = U.LangCode()
    for lang, b in pairs(T.lang or {}) do
        local on = (lang == code)
        b:SetBackdropColor(on and C.cyan[1] * 0.22 or 0, on and C.cyan[2] * 0.24 or 0,
            on and C.cyan[3] * 0.26 or 0, on and 1 or 0.35)
        b:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], on and 0.9 or 0.18)
        local t = on and C.cyan or C.dim
        b.text:SetTextColor(t[1], t[2], t[3])
    end
end

function T.BuildFooter()
    local f = CreateFrame("Frame", nil, win)
    f:SetPoint("BOTTOMLEFT", T.PAD, 16)
    f:SetPoint("BOTTOMRIGHT", -T.PAD, 16)
    f:SetHeight(T.FOOT - 18)
    T.footer = f

    local line = CreateFrame("Frame", nil, f)
    line:SetHeight(18)
    line:SetPoint("TOPLEFT", 0, 18)
    line:SetPoint("TOPRIGHT", 0, 18)
    U.Divider(line, 0.3)

    T.cancel = T.Btn(f, "tut.close", 160, function() T.Close() end, "ghost", 32)
    T.cancel:SetPoint("LEFT", -6, -4)

    T.next = T.Btn(f, "tut.next", 170, function() M.Next() end, "primary", 34)
    T.next:SetPoint("RIGHT", 0, -4)
    T.prev = T.Btn(f, "tut.prev", 150, function() Show(T.step - 1) end, nil, 34)
    T.prev:SetPoint("RIGHT", T.next, "LEFT", -8, 0)

    T.pending = U.Text(f, 12, C.reload, Azaath.media.fontBold)
    T.pending:SetWordWrap(false)
    T.pending:SetPoint("LEFT", T.cancel, "RIGHT", 14, 0)

    T.prog = CreateFrame("Frame", nil, f)
    T.prog:SetSize(200, 10)
    T.prog:SetPoint("RIGHT", T.prev, "LEFT", -22, 0)
    T.progTrack = U.Tex(T.prog, "ARTWORK", Azaath.media.blank, C.gold[1], C.gold[2], C.gold[3], 0.18)
    T.progTrack:SetAllPoints()
    T.progFill = U.Tex(T.prog, "OVERLAY", Azaath.media.blank, C.cyan[1], C.cyan[2], C.cyan[3], 0.9)
    T.progFill:SetHeight(10)
    T.progFill:SetPoint("LEFT", 0, 0)
    T.progText = U.Text(f, 12, C.dim, Azaath.media.fontBold)
    T.progText:SetPoint("BOTTOM", T.prog, "TOP", 0, 3)
end

function T.Build()
    shade = CreateFrame("Frame", nil, UIParent)
    shade:SetAllPoints(UIParent)
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:SetFrameLevel(1)
    shade:EnableMouse(true)
    local dark = U.Tex(shade, "BACKGROUND", nil, 0, 0, 0, 0.66)
    dark:SetAllPoints()
    shade:Hide()

    win = CreateFrame("Frame", "AzaathUITutorial", UIParent)
    win:SetSize(T.W, T.H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetFrameLevel(20)
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    U.Box(win, C.bg, 1, C.gold, 0.6)
    U.Chrome(win, 112)
    win:Hide()
    tinsert(UISpecialFrames, "AzaathUITutorial")

    local inner = CreateFrame("Frame", nil, win)
    inner:SetPoint("TOPLEFT", 6, -6)
    inner:SetPoint("BOTTOMRIGHT", -6, 6)
    Azaath.SetBackdrop(inner, { edgeFile = Azaath.media.blank, edgeSize = 1 })
    inner:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.16)

    win.body = CreateFrame("Frame", nil, win)
    win.body:SetPoint("TOPLEFT", T.CX, -(T.HEAD + 2))
    win.body:SetSize(T.CW, T.CH)

    T.BuildHeader()
    T.BuildFooter()
    T.BuildPages()
    T.BuildRail()

    win:SetScript("OnShow", function()
        Azaath.PlaySound("igCharacterInfoOpen")
        T.FitScale()
        shade:Show()
    end)    win:SetScript("OnHide", function()
        T.StopKeyCapture()
        U.HideTip()
        shade:Hide()
        if T.combatHide then return end
        Azaath.PlaySound("igCharacterInfoClose")
        if Azaath.db and Azaath.db.tutorial then
            Azaath.db.tutorial.seen = true
            Azaath.db.tutorial.step = T.step
        end
    end)
    T.built = true
    T.win, T.body, T.pages = win, win.body, pages
end

function T.FitScale()
    local cfg = Azaath.db and Azaath.db.config
    local want = cfg and cfg.scale or 1
    local pw, ph = UIParent:GetWidth() or T.W, UIParent:GetHeight() or T.H
    local fit = min((pw - 40) / T.W, (ph - 50) / T.H)
    win:SetScale(max(0.5, min(want, fit)))
end

--------------------------------------------------------------------------------
-- Mostrar/localizar/atualizar
--------------------------------------------------------------------------------
function T.StopKeyCapture()
    for _, pg in ipairs(pages or {}) do
        if pg.keyBtn and pg.keyBtn.listening then T.KeyStop(pg.keyBtn) end
    end
end

Show = function(i, instant)
    i = max(1, min(#T.PAGES, i or 1))
    T.StopKeyCapture()
    local prev = T.step
    T.step = i
    T.PAGES[i].visited = true
    if Azaath.db and Azaath.db.tutorial then Azaath.db.tutorial.step = i end
    for j, p in ipairs(pages) do if j ~= i then p:Hide() end end
    local p = pages[i]
    p:Show()
    if instant or prev == i then
        p:SetScript("OnUpdate", nil)
        p:SetAlpha(1)
        p:ClearAllPoints()
        p:SetAllPoints(p.slideParent)
    else
        p:SetAlpha(0)
        p.slideY = (i > prev) and 12 or -12
        Fade(p, 1, 0.22, function(self) self.slideY = nil end)
    end
    RefreshAll()
end

RefreshAll = function()
    if not win then return end
    T.PaintRail()
    T.UpdateFooter()
    local p = pages and pages[T.step]
    if p and p.Refresh then p.Refresh() end
end

function T.UpdateFooter()
    local n = #T.PAGES
    T.prev:SetShown(T.step > 1)
    T.next.text:SetText(T.step >= n and (T.reload and L("tut.applyReload") or L("tut.finish")) or L("tut.next"))
    T.next:SetWidth(max(150, T.next.text:GetStringWidth() + 42))
    T.progFill:SetWidth(floor(200 * (T.step / n) + 0.5))
    T.progText:SetText(format(L("tut.chapter"), T.step, n))
    if T.reload then
        T.pending:SetText(U.RELOAD_ICON .. "  " .. L("tut.pending"))
        T.pending:Show()
    else
        T.pending:Hide()
    end
end

Localize = function()
    if not win then return end
    T.title:SetText(Upper(L("tut.title")))
    T.subtitle:SetText(L("tut.subtitle"))
    T.close.tipTitle = L("ui.close")
    T.cancel.text:SetText(L("tut.close"))
    T.prev.text:SetText(L("tut.prev"))
    T.next.text:SetText(L("tut.next"))
    for _, g in ipairs(T.railGroups or {}) do g:SetText(Upper(L(g.key))) end
    for i, b in ipairs(pageBar) do b.label:SetText(L("tut.ch." .. T.PAGES[i].key)) end
    for i = 1, #T.PAGES do if pages[i].Localize then pages[i].Localize() end end
    T.PaintLang()
    RefreshAll()
end
T.Show, T.Localize = Show, Localize

--------------------------------------------------------------------------------
-- API pública
--------------------------------------------------------------------------------
function M.Open(isAuto)
    if InCombatLockdown() then
        T.pendingOpen = true
        if not isAuto then Azaath:Print(L("tut.msg.combat")) end
        return
    end
    -- Regra do tutorial: a Câmera Action começa desligada para o mouse ficar
    -- livre para navegar. Se o jogador ligar na página, é escolha dele.
    T.camForced = false
    if Azaath.db.actioncam and Azaath.db.actioncam.enabled then
        Azaath.db.actioncam.enabled = false
        T.camForced = true
        pcall(A.ActionCam)
    end
    if not T.built then T.Build() end
    if win:IsShown() then return end
    T.pendingOpen = false
    T.combatHide = false
    if U.IsShown and U.IsShown() then U.Hide() end
    Localize()
    Show((Azaath.db.tutorial and Azaath.db.tutorial.step) or 1, true)
    win:SetAlpha(0)
    shade:SetAlpha(0)
    win:Show()
    Fade(win, 1, 0.25)
    Fade(shade, 1, 0.25)
end

function M.Next()
    Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
    if T.step >= #T.PAGES then M.Finish() else Show(T.step + 1) end
end

function T.Close()
    if not (win and win:IsShown()) then return end
    T.StopKeyCapture()
    Fade(shade, 0, 0.16)
    Fade(win, 0, 0.16, function(self) self:Hide() end)
end

function M.Finish()
    local s = Azaath.db.tutorial
    if s then s.seen, s.done, s.step = true, true, 1 end
    if InCombatLockdown() then T.Close(); return end
    if T.reload then ReloadUI(); return end
    Azaath:Print(L("tut.msg.done"))
    T.Close()
end

function M:OnInitialize()
    local db = Azaath.db
    if type(db.tutorial) ~= "table" then
        db.tutorial = { seen = false, done = false, step = 1 }
    end
end

function M:OnEnable()
    local s = Azaath.db.tutorial
    if not s.seen then
        C_Timer.After(3, function()
            if not Azaath.db.tutorial.seen then M.Open(true) end
        end)
    elseif not s.hinted then
        s.hinted = true
        Azaath:Print(L("tut.msg.hint"))
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        T.StopKeyCapture()
        if win and win:IsShown() then
            T.pendingOpen, T.combatHide = true, true
            win:SetScript("OnUpdate", nil)
            win:Hide()
            T.combatHide = false
        end
    elseif T.pendingOpen then
        M.Open(true)
    end
end)

if Azaath.commands then
    Azaath.commands.tutorial = function() M.Open() end
end
