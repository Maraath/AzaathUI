--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Sheet/MobilePages.lua
    Páginas principais da janela dedicada ("mobile") com visual autêntico Azaath:
      * Grimório  : páginas em pergaminho (GrimPage), marcadores GrimTab, medalhões
                    circulares GrimMedal/GrimSeal e diagrama GrimDiagram com tinta.
      * Talentos  : Crisol interativo por árvore (CrucibleBG + correntes CrucibleStream
                    + medalhões TalentRings) + Códice dourado (DropCodexOuro) à direita.
      * Ofícios   : DropPanel + WideN/WideA + medalhões RingBronze + DropCodexOuro.
      * Drops     : DropPanel + CardN/CardA + medalhões SlotBezel + DropCodexOuro.
      * Masmorras : 3 colunas DropPanel + WideN/WideA com arte da masmorra + CardN.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.SheetUI
local mob = U.mob
local _G, cos, floor, format, ipairs = _G, math.cos, math.floor, string.format, ipairs
local max, min, pairs, pcall, sin, tonumber, tostring = math.max, math.min, pairs, pcall, math.sin, tonumber, tostring

local MEDIA_ROOT = U.MEDIA_ROOT
local SHEET_MEDIA = U.SHEET_MEDIA
local INV_MEDIA = U.INV_MEDIA
local GRIM = MEDIA_ROOT .. "Grimoire\\"
local TAL = MEDIA_ROOT .. "Talents\\"
local IMFELL = MEDIA_ROOT .. "Fonts\\IMFell-Regular.ttf"

local MakeText, MakePanel, MakeButton = mob.MakeText, mob.MakePanel, mob.MakeButton
local MakePill, MakeSearchBox, MakeScroll = mob.MakePill, mob.MakeSearchBox, mob.MakeScroll
local CW, CH = mob.CW, mob.CH

local function DropsH()
    local sd = Azaath:GetModule("SheetDrops")
    return sd and sd.H
end

local function ApplyMask(parent, tex)
    if not (parent.CreateMaskTexture and tex.AddMaskTexture) then return end
    local m = parent:CreateMaskTexture()
    m:SetAllPoints(tex)
    if not pcall(m.SetTexture, m, INV_MEDIA .. "RoundMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE") then
        pcall(m.SetTexture, m, INV_MEDIA .. "RoundMask")
    end
    pcall(tex.AddMaskTexture, tex, m)
end

local function AttachCodexCrown(panel, w)
    local scX = w / 512
    local topH = 148 * scX
    local cr = panel:CreateTexture(nil, "ARTWORK", nil, 0)
    cr:SetTexture(SHEET_MEDIA .. "DropCodexOuro")
    cr:SetTexCoord(0, 1, 0, 148 / 1024)
    cr:SetPoint("TOPLEFT", 2, -2); cr:SetPoint("TOPRIGHT", -2, -2)
    cr:SetHeight(topH)
    cr:SetAlpha(0.75)
end

local function InkText(parent, size, col, justify, wrap)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    if not pcall(fs.SetFont, fs, IMFELL, size or 13, "") then
        fs:SetFont(Azaath.media.fontCardR or Azaath.media.font, size or 13, "")
    end
    fs:SetTextColor(col[1], col[2], col[3], col[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetShadowOffset(0, 0)
    if wrap ~= nil then fs:SetWordWrap(wrap) end
    return fs
end

--------------------------------------------------------------------------------
-- 2. Grimório (Livro Aberto Autêntico: GrimBG + Marcadores + Medalhões + Diagrama)
--------------------------------------------------------------------------------
local function BuildMobileGrimoire(page)
    local gm = Azaath:GetModule("Grimoire")
    local C = (gm and gm.CONST) or {}
    local INK = C.INK or { 0.16, 0.11, 0.08 }
    local INK_SOFT = C.INK_SOFT or { 0.26, 0.19, 0.13 }
    local CREAM = C.CREAM or { 0.93, 0.88, 0.78 }
    local CYAN = C.CYAN or { 0.37, 0.89, 1.00 }
    local ROMAN = C.ROMAN or { "I", "II", "III", "IV", "V", "VI", "VII", "VIII" }
    local API = Azaath.API
    local media = Azaath.media

    -- Mapa 1:1 compacto do conceito (1376x768) cobrindo marcadores + as 2 páginas abertas
    local X0, Y0, VW, VH = 152, 132, 974, 538
    local S = min(CW / VW, CH / VH)
    local BOX_W, BOX_H = floor(VW * S + 0.5), floor(VH * S + 0.5)
    local function MX(x) return (x - X0) * S end
    local function MY(y) return -(y - Y0) * S end
    local function At(reg, rel, x, y, pt)
        reg:ClearAllPoints()
        reg:SetPoint(pt or "CENTER", rel, "TOPLEFT", MX(x), MY(y))
    end
    local function InkFs(parent, font, size, col, justify, wrap)
        local fs = parent:CreateFontString(nil, "OVERLAY")
        fs:SetFont(font or media.fontCard or media.font, size or 12, "")
        col = col or INK
        fs:SetTextColor(col[1], col[2], col[3], col[4] or 1)
        fs:SetJustifyH(justify or "CENTER")
        if wrap ~= nil then fs:SetWordWrap(wrap) end
        return fs
    end

    local book = MakePanel(page, BOX_W, BOX_H, "DropPanel", 0.44, 0)
    book:SetPoint("CENTER", page, "CENTER", 0, 0)
    book:SetClipsChildren(true)
    if book.skin and book.skin.SetCenterAlpha then book.skin:SetCenterAlpha(0) end
    if book._bg then book._bg:SetAlpha(0) end

    local stage = CreateFrame("Frame", nil, book)
    stage:SetPoint("TOPLEFT", 3, -3); stage:SetPoint("BOTTOMRIGHT", -3, 3)
    stage:SetFrameLevel(book:GetFrameLevel())
    stage:SetClipsChildren(true)

    local bg = stage:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetAllPoints(stage); bg:SetTexture(GRIM .. "GrimBG")
    bg:SetTexCoord(X0 / 2048, (X0 + VW) / 2048, Y0 / 1024, (Y0 + VH) / 1024)

    -- Luz ambiente discreta de vela + cristais nos cantos da mesa
    local candleGlow = stage:CreateTexture(nil, "BORDER", nil, 0)
    candleGlow:SetTexture(MEDIA_ROOT .. "Glow"); candleGlow:SetBlendMode("ADD")
    candleGlow:SetSize(220 * S, 200 * S); candleGlow:SetVertexColor(1, 0.65, 0.28, 0.14)
    At(candleGlow, stage, 175, 190)

    local selSchool, selSpell, query = 1, nil, ""
    local subPage, schools, tabs, medals, seals, edgeLines, particles = {}, {}, {}, {}, {}, {}, {}
    local clock, anim = 0, {}
    local flip = { active = false, t = 0, dir = 1 }
    local RefreshAll, TurnTo, RenderLeft, RenderRight, UpdateSelection

    -- Barra de busca discreta acima da borda superior direita do livro + totais acima da esquerda
    local totalsTxt = MakeText(stage, media.fontTitleB, 10, { 0.86, 0.80, 0.68 }, "LEFT", false)
    totalsTxt:SetPoint("TOPLEFT", stage, "TOPLEFT", 12, -8)

    local search = MakeSearchBox(stage, 196, 22, Azaath.L("Filtrar magia...", "Filter spells..."), function(txt)
        query = (txt or ""):lower()
        if schools[selSchool] then subPage[schools[selSchool].key] = 1 end
        RefreshAll(false)
    end)
    search:SetPoint("TOPRIGHT", stage, "TOPRIGHT", -10, -5)
    search:SetFrameLevel(stage:GetFrameLevel() + 25)

    -- 1. Marcadores de couro deslizantes à esquerda do livro
    local tabsF = CreateFrame("Frame", nil, stage)
    tabsF:SetAllPoints(stage); tabsF:SetFrameLevel(stage:GetFrameLevel() + 4)
    local TABS, TAB_CUT, TAB_FX = C.TABS or {}, C.TAB_CUT or {}, C.TAB_FX or {}
    local PULL_SEL, PULL_HOV = C.TAB_PULL_SEL or 9, C.TAB_PULL_HOVER or 4

    local function PlaceTab(b, i)
        local d, box, fx, p = TABS[i], b.box, b.fxd, b.pull
        if not (d and box and fx) then return end
        b.cut:ClearAllPoints(); b.cut:SetPoint("TOPLEFT", tabsF, "TOPLEFT", MX(box[1] - p), MY(box[2]))
        b.text:ClearAllPoints(); b.text:SetPoint("CENTER", tabsF, "TOPLEFT", MX((b.tcx or d[1]) - p), MY(d[2]))
        b.gemGlow:ClearAllPoints(); b.gemGlow:SetPoint("CENTER", tabsF, "TOPLEFT", MX(fx[5] - p), MY(fx[6]))
        b.gem:ClearAllPoints(); b.gem:SetPoint("CENTER", tabsF, "TOPLEFT", MX(fx[5] - p), MY(fx[6]))
        b.gemCore:ClearAllPoints(); b.gemCore:SetPoint("CENTER", tabsF, "TOPLEFT", MX(fx[5] - p), MY(fx[6]))
    end

    for i, d in ipairs(TABS) do
        local b = CreateFrame("Button", nil, tabsF)
        b:SetSize((d[5] - d[3]) * S, (d[6] - d[4]) * S)
        At(b, tabsF, d[3], d[4], "TOPLEFT")
        local box, fx = TAB_CUT[i], TAB_FX[i]
        b.box, b.fxd, b.pull, b.fxAlpha, b.idx = box, fx, 0, 0, i
        b.cut = tabsF:CreateTexture(nil, "ARTWORK")
        b.cut:SetTexture(GRIM .. (i <= 4 and "GrimTabsCut" or "GrimTab"))
        b.cut:SetSize(box[3] * S, box[4] * S)
        if i <= 4 then b.cut:SetTexCoord((i - 1) * 128 / 512, ((i - 1) * 128 + box[3]) / 512, 0, box[4] / 64)
        else b.cut:SetTexCoord(0, 106 / 128, 0, 54 / 64) end
        b.gemGlow = tabsF:CreateTexture(nil, "OVERLAY", nil, 2); b.gemGlow:SetTexture(MEDIA_ROOT .. "Glow"); b.gemGlow:SetBlendMode("ADD")
        b.gemGlow:SetSize(16 * S, 16 * S); b.gemGlow:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 1); b.gemGlow:SetAlpha(0)
        b.gem = tabsF:CreateTexture(nil, "OVERLAY", nil, 3); b.gem:SetTexture(MEDIA_ROOT .. "Diamond"); b.gem:SetBlendMode("ADD")
        b.gem:SetSize(6 * S, 8 * S); b.gem:SetVertexColor(0.45, 0.95, 1.0, 1); b.gem:SetAlpha(0)
        b.gemCore = tabsF:CreateTexture(nil, "OVERLAY", nil, 4); b.gemCore:SetTexture(MEDIA_ROOT .. "Diamond"); b.gemCore:SetBlendMode("ADD")
        b.gemCore:SetSize(3 * S, 4 * S); b.gemCore:SetVertexColor(0.95, 1.0, 1.0, 1); b.gemCore:SetAlpha(0)
        b.text = MakeText(tabsF, media.fontCinzel or media.fontTitleB, 11.5, CREAM, "CENTER", false)
        b:SetScript("OnClick", function(self) if self.idx ~= selSchool and schools[self.idx] then TurnTo(self.idx, subPage[schools[self.idx].key] or 1) end end)
        b:SetScript("OnEnter", function(self) self.hover = true end)
        b:SetScript("OnLeave", function(self) self.hover = false end)
        tabs[i] = b
    end

    -- 2. Página esquerda: constelação de medalhões + selos de passivas + linhas de tinta
    local leftF = CreateFrame("Frame", nil, stage)
    leftF:SetAllPoints(stage); leftF:SetFrameLevel(stage:GetFrameLevel() + 3)
    local leftLabels = CreateFrame("Frame", nil, leftF)
    leftLabels:SetAllPoints(leftF); leftLabels:SetFrameLevel(leftF:GetFrameLevel() + 20)

    local lTitle = InkFs(leftLabels, media.fontTitleB, 16.5, INK, "CENTER", false); At(lTitle, leftF, 507, 188)
    local lSub = InkFs(leftLabels, media.fontCard, 11, INK_SOFT, "CENTER", false); At(lSub, leftF, 506, 208)
    local function InkLine(parent)
        if not parent.CreateLine then return nil end
        local ln = parent:CreateLine(nil, "ARTWORK", nil, 1)
        ln:SetTexture(media.blank); ln:SetVertexColor(INK[1], INK[2], INK[3], 0.80); ln:SetThickness(1.2)
        return ln
    end
    local function PlaceInkLine(ln, x1, y1, x2, y2)
        if not ln then return end
        ln:SetStartPoint("TOPLEFT", leftF, MX(x1), MY(y1))
        ln:SetEndPoint("TOPLEFT", leftF, MX(x2), MY(y2)); ln:Show()
    end
    local flL, flR, flL2, flR2 = InkLine(leftF), InkLine(leftF), InkLine(leftF), InkLine(leftF)
    local EDGES = C.EDGES or {}
    for i, e in ipairs(EDGES) do
        local g = { main = InkLine(leftF) }
        if e[5] then g.a1, g.a2 = InkLine(leftF), InkLine(leftF) end
        edgeLines[i] = g
    end
    local lJunc = leftF:CreateTexture(nil, "ARTWORK", nil, 2); lJunc:SetTexture(MEDIA_ROOT .. "Ring")
    lJunc:SetSize(11 * S, 11 * S); lJunc:SetVertexColor(INK[1], INK[2], INK[3], 0.9); At(lJunc, leftF, 510, 399)
    local lDot = leftF:CreateTexture(nil, "ARTWORK", nil, 2); lDot:SetTexture(MEDIA_ROOT .. "Disc")
    lDot:SetSize(4 * S, 4 * S); lDot:SetVertexColor(INK[1], INK[2], INK[3], 0.9); At(lDot, leftF, 501, 386)

    local function NewMedal(isSeal, x, y)
        local sz, icSz = (isSeal and 63 or 80) * S, (isSeal and 42 or 48) * S
        local b = CreateFrame("Button", nil, leftF)
        b:SetSize(sz, sz); b:RegisterForClicks("LeftButtonUp"); b:RegisterForDrag("LeftButton")
        b.x, b.y, b.fx, b.pop, b.lift = x, y, 0, 1, 1
        b.aura = b:CreateTexture(nil, "BACKGROUND"); b.aura:SetTexture(MEDIA_ROOT .. "CastRingHalo")
        b.aura:SetPoint("CENTER"); b.aura:SetSize(sz * 1.12, sz * 1.12); b.aura:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 1); b.aura:SetAlpha(0)
        b.auraCore = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.auraCore:SetTexture(MEDIA_ROOT .. "CastRingHalo"); b.auraCore:SetBlendMode("ADD")
        b.auraCore:SetPoint("CENTER"); b.auraCore:SetSize(sz * 1.06, sz * 1.06); b.auraCore:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 1); b.auraCore:SetAlpha(0)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetPoint("CENTER"); b.icon:SetSize(icSz, icSz)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93); ApplyMask(b, b.icon)
        b.ring = b:CreateTexture(nil, "OVERLAY"); b.ring:SetAllPoints(b); b.ring:SetTexture(GRIM .. (isSeal and "GrimSeal" or "GrimMedal"))
        b:SetScript("OnEnter", function(self)
            self.hover = true
            if self.sp then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(API.SetSpellTooltip, GameTooltip, self.sp.index, self.sp.book); GameTooltip:Show() end
        end)
        b:SetScript("OnLeave", function(self) self.hover = false; GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self)
            local sp = self.sp; if not sp then return end
            if IsModifiedClick and IsModifiedClick("CHATLINK") then
                local link = API.SpellLink(sp.index, sp.book)
                if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
                return
            end
            if sp ~= selSpell then
                selSpell = sp; Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
                UpdateSelection(); RenderRight(true)
            end
        end)
        b:SetScript("OnDragStart", function(self)
            if self.sp and not self.sp.passive and not InCombatLockdown() then API.PickupSpell(self.sp.index, self.sp.book) end
        end)
        return b
    end
    local function PlaceMedal(b)
        local sc = max(0.05, b.pop * b.lift)
        b:SetScale(sc); b:ClearAllPoints()
        b:SetPoint("CENTER", leftF, "TOPLEFT", MX(b.x) / sc, MY(b.y) / sc)
    end
    for i, sl in ipairs(C.SLOTS or {}) do
        local b = NewMedal(false, sl[1], sl[2])
        b.label = InkFs(leftLabels, media.fontCard, 12.5, INK, "CENTER", true); b.label:SetWidth(148 * S); At(b.label, leftF, sl[3], sl[4] - 6, "TOP")
        b.rank = InkFs(leftLabels, media.fontCard, 11.5, INK, "CENTER", false); b.rank:SetPoint("TOP", b.label, "BOTTOM", 0, -1)
        medals[i] = b
    end
    for i, sl in ipairs(C.SEALS or {}) do seals[i] = NewMedal(true, sl[1], sl[2]) end

    local pageText = InkFs(leftF, media.fontTitleB, 10.5, INK_SOFT, "CENTER", false); At(pageText, leftF, 492, 592)
    local prevBtn = CreateFrame("Button", nil, leftF); prevBtn:SetSize(26, 22); At(prevBtn, leftF, 452, 592)
    prevBtn.t = InkFs(prevBtn, media.fontTitleB, 16, INK, "CENTER", false); prevBtn.t:SetPoint("CENTER"); prevBtn.t:SetText("<")
    local nextBtn = CreateFrame("Button", nil, leftF); nextBtn:SetSize(26, 22); At(nextBtn, leftF, 532, 592)
    nextBtn.t = InkFs(nextBtn, media.fontTitleB, 16, INK, "CENTER", false); nextBtn.t:SetPoint("CENTER"); nextBtn.t:SetText(">")

    -- 3. Página direita: inscrição com GrimDiagram, IMFell, GrimHint e escala automática
    local rightF = CreateFrame("Frame", nil, stage)
    rightF:SetAllPoints(stage); rightF:SetFrameLevel(stage:GetFrameLevel() + 3)
    local rBlocks, DIAG_BOX, DIAG_ICON, HINT_BOX = {}, C.DIAG_BOX or { 755, 230, 226, 207 }, C.DIAG_ICON or { 112.5, 98 }, C.HINT_BOX or { 735, 553, 300, 32 }
    local function RBlock(fs) rBlocks[#rBlocks + 1] = fs; return fs end

    local rKind = RBlock(InkFs(rightF, media.fontCinzel or media.fontTitleB, 11.5, INK_SOFT, "CENTER", false)); At(rKind, rightF, 868, 184)
    local rName = RBlock(InkFs(rightF, media.fontTitleB, 22, INK, "CENTER", false)); At(rName, rightF, 868, 207)
    local rGrau = RBlock(InkFs(rightF, media.fontCinzel or media.fontTitleB, 10.5, INK_SOFT, "CENTER", false)); At(rGrau, rightF, 868, 226)
    local rGem = rightF:CreateTexture(nil, "OVERLAY"); rGem:SetTexture(MEDIA_ROOT .. "Diamond")
    rGem:SetSize(7 * S, 7 * S); rGem:SetVertexColor(0.85, 0.66, 0.28, 1); rBlocks[#rBlocks + 1] = rGem

    local rDiag = rightF:CreateTexture(nil, "BORDER"); rDiag:SetTexture(GRIM .. "GrimDiagram")
    rDiag:SetTexCoord(0, DIAG_BOX[3] / 256, 0, DIAG_BOX[4] / 256)
    local rDiagGlow = rightF:CreateTexture(nil, "BORDER", nil, 1); rDiagGlow:SetTexture(GRIM .. "GrimDiagramGlow")
    rDiagGlow:SetTexCoord(0, DIAG_BOX[3] / 256, 0, DIAG_BOX[4] / 256)
    local rScale, rTarget = 1, 1

    local rHolder = CreateFrame("Frame", nil, rightF); rHolder:SetSize(60 * S, 60 * S)
    local rRing = rHolder:CreateTexture(nil, "OVERLAY", nil, 2); rRing:SetTexture(GRIM .. "GrimIconRing"); rRing:SetPoint("CENTER")
    local rIcon = rHolder:CreateTexture(nil, "ARTWORK"); rIcon:SetPoint("CENTER"); rIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93); ApplyMask(rHolder, rIcon)
    local rRim = rHolder:CreateTexture(nil, "OVERLAY"); rRim:SetTexture(MEDIA_ROOT .. "Ring"); rRim:SetPoint("CENTER"); rRim:SetVertexColor(INK[1], INK[2], INK[3], 0.9)
    local rFlash = rHolder:CreateTexture(nil, "OVERLAY", nil, 1); rFlash:SetTexture(MEDIA_ROOT .. "Glow"); rFlash:SetBlendMode("ADD")
    rFlash:SetPoint("CENTER"); rFlash:SetVertexColor(0.70, 0.96, 1.0, 1); rFlash:SetAlpha(0)

    local rStats = RBlock(InkFs(rightF, media.fontCard, 13.5, INK_SOFT, "CENTER", true))
    if not rStats:SetFont(IMFELL, 14, "") then rStats:SetFont(media.fontCard or media.font, 12.5, "") end
    rStats:SetWidth(320 * S)
    local rReq = RBlock(InkFs(rightF, media.fontCard, 12, INK_SOFT, "CENTER", true)); rReq:SetWidth(310 * S)
    local rDesc = RBlock(InkFs(rightF, media.fontCard, 12.5, INK, "CENTER", true)); rDesc:SetWidth(305 * S)
    if rDesc.SetSpacing then rDesc:SetSpacing(0.8) end

    local rHover = CreateFrame("Frame", nil, rightF); rHover:EnableMouse(true)
    rHover:SetScript("OnEnter", function(self)
        if selSpell then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(API.SetSpellTooltip, GameTooltip, selSpell.index, selSpell.book); GameTooltip:Show() end
    end)
    rHover:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local rHint = rightF:CreateTexture(nil, "ARTWORK"); rHint:SetTexture(GRIM .. "GrimHint")
    rHint:SetSize(HINT_BOX[3] * S, HINT_BOX[4] * S); rHint:SetTexCoord(0, 1200 / 2048, 0, 1); rHint:SetVertexColor(1, 1, 1, 0.92)
    At(rHint, rightF, HINT_BOX[1], HINT_BOX[2], "TOPLEFT")

    -- 4. Folha virando com sombra e partículas arcanas
    local flipF = CreateFrame("Frame", nil, stage)
    flipF:SetAllPoints(stage); flipF:SetFrameLevel(stage:GetFrameLevel() + 50)
    local fSheet = flipF:CreateTexture(nil, "ARTWORK"); fSheet:SetTexture(GRIM .. "GrimPage"); fSheet:Hide()
    local fShade = flipF:CreateTexture(nil, "ARTWORK", nil, 1); fShade:SetTexture(media.blank); fShade:Hide()
    local fCast = flipF:CreateTexture(nil, "BORDER"); fCast:SetTexture(media.blank); fCast:Hide()
    local fEdge = flipF:CreateTexture(nil, "OVERLAY"); fEdge:SetTexture(MEDIA_ROOT .. "Glow"); fEdge:SetBlendMode("ADD")
    fEdge:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 0.5); fEdge:Hide()
    for i = 1, 32 do
        local t = flipF:CreateTexture(nil, "OVERLAY", nil, 2)
        t:SetTexture((i % 5 == 0) and (MEDIA_ROOT .. "Star") or (MEDIA_ROOT .. "Glow")); t:SetBlendMode("ADD"); t:Hide()
        particles[i] = { tex = t, life = 0 }
    end
    local pIdx = 0
    local function EmitParticle(x, y)
        pIdx = pIdx % #particles + 1
        local p = particles[pIdx]
        p.x, p.y = x + (math.random() - 0.5) * 6, y
        p.vx, p.vy = (math.random() - 0.5) * 40, -(15 + math.random() * 34)
        p.life = 0.65 + math.random() * 0.45; p.L = p.life; p.size = (1.8 + math.random() * 3) * S
        p.tex:SetVertexColor(CYAN[1], CYAN[2], CYAN[3], 1); p.tex:Show()
    end

    -- Paginação e layout das magias (suporta filtro sem quebrar as páginas do livro)
    local function BuildFilteredLayout(s)
        if not s then return {}, 1 end
        if query == "" and s.layout then return s.layout, s.pages or #s.layout end
        local act, pas, lay = {}, {}, {}
        for _, sp in ipairs(s.actives or {}) do if (sp.name or ""):lower():find(query, 1, true) then act[#act + 1] = sp end end
        for _, sp in ipairs(s.passives or {}) do if (sp.name or ""):lower():find(query, 1, true) then pas[#pas + 1] = sp end end
        local ai, qi, perM, perS = 1, 1, #(C.SLOTS or {}), #(C.SEALS or {})
        repeat
            local pg = { medals = {}, seals = {} }
            for k = 1, perM do if act[ai] then pg.medals[k] = act[ai]; ai = ai + 1 end end
            for k = 1, perS do if pas[qi] then pg.seals[k] = pas[qi]; qi = qi + 1 end end
            for k = 1, perM do if not pg.medals[k] and pas[qi] then pg.medals[k] = pas[qi]; qi = qi + 1 end end
            lay[#lay + 1] = pg
        until not act[ai] and not pas[qi]
        return lay, #lay
    end

    local function LayoutRight()
        local s = rScale * S
        local w, h = DIAG_BOX[3] * s, DIAG_BOX[4] * s
        local leftX = DIAG_BOX[1] + DIAG_BOX[3] * 0.5 - (DIAG_BOX[3] * rScale) * 0.5
        local topY = DIAG_BOX[2] + 6 * (1 - rScale)
        rDiag:SetSize(w, h); At(rDiag, rightF, leftX, topY, "TOPLEFT")
        rDiagGlow:SetSize(w, h); At(rDiagGlow, rightF, leftX, topY, "TOPLEFT")
        At(rHolder, rightF, leftX + DIAG_ICON[1] * rScale, topY + DIAG_ICON[2] * rScale)
        rRing:SetSize((C.ICON_RING_K or 105) * s, (C.ICON_RING_K or 105) * s)
        rRim:SetSize(64 * s, 64 * s); rFlash:SetSize(108 * s, 108 * s)
        if not anim.iconPop then rIcon:SetSize(60 * s, 60 * s) end
        local y0 = DIAG_BOX[2] + 6 * (1 - rScale) + (C.DIAG_INK_H or 197) * rScale + 8
        local y = y0
        for _, fs in ipairs({ rStats, rReq, rDesc }) do
            if (fs.h or 0) > 0 then At(fs, rightF, 884, y, "TOP"); y = y + (fs.h / S) + 6 end
        end
        rHover:SetSize(320 * S, max(1, (y - y0) * S)); At(rHover, rightF, 884, y0, "TOP")
    end

    UpdateSelection = function()
        for _, b in ipairs(medals) do
            local on = b:IsShown() and b.sp == selSpell
            local n = on and tonumber((b.sp.rank or ""):match("%d+"))
            b.rank:SetText(n and format(Azaath.L("(Grau %d)", "(Rank %d)"), n) or "")
        end
    end

    RenderLeft = function(reveal)
        local s = schools[selSchool]
        if not s then
            lTitle:SetText(""); lSub:SetText("")
            for _, b in ipairs(medals) do b:Hide(); b.label:SetText(""); b.rank:SetText("") end
            for _, b in ipairs(seals) do b:Hide() end
            return
        end
        local lay, totalPgs = BuildFilteredLayout(s)
        local p = min(totalPgs, max(1, subPage[s.key] or 1))
        subPage[s.key] = p
        lTitle:SetText(format(Azaath.L("CAPÍTULO %s · %s", "CHAPTER %s · %s"), ROMAN[selSchool] or tostring(selSchool), Azaath.Upper(s.name or "")))
        lSub:SetText(format(Azaath.L("%d Feitiços  ·  Técnicas de %s", "%d Spells  ·  %s Techniques"), #(s.actives or {}), s.name or ""))
        if flL then
            local w = (lTitle:GetStringWidth() or 180) / S
            local x0, x1 = 507 - w * 0.5 - 8, 507 + w * 0.5 + 8
            PlaceInkLine(flL, x0 - 32, 189, x0, 189); PlaceInkLine(flL2, x0 - 26, 191.5, x0 - 4, 191.5)
            PlaceInkLine(flR, x1, 189, x1 + 32, 189); PlaceInkLine(flR2, x1 + 4, 191.5, x1 + 26, 191.5)
        end
        local pg, filled = lay[p] or { medals = {}, seals = {} }, {}
        for i, b in ipairs(medals) do
            local sp = pg.medals[i]; b.sp = sp
            if sp then
                filled[i] = true; b.icon:SetTexture(sp.icon or 134400)
                b.icon:SetDesaturated(sp.passive)
                if sp.passive then b.icon:SetVertexColor(0.78, 0.74, 0.92) else b.icon:SetVertexColor(1, 1, 1) end
                b.label:SetText(sp.name or ""); b:Show()
            else b:Hide(); b.label:SetText(""); b.rank:SetText("") end
            if reveal then b.pop = 0.01 end
            PlaceMedal(b)
        end
        for i, b in ipairs(seals) do
            local sp = pg.seals[i]; b.sp = sp
            if sp then
                b.icon:SetTexture(sp.icon or 134400); b.icon:SetDesaturated(true); b.icon:SetVertexColor(0.78, 0.74, 0.92); b:Show()
            else b:Hide() end
            if reveal then b.pop = 0.01 end
            PlaceMedal(b)
        end
        for i, e in ipairs(EDGES) do
            local g, ok = edgeLines[i], true
            if g and g.main then
                for k = 6, #e do if not filled[e[k]] then ok = false end end
                if ok then
                    PlaceInkLine(g.main, e[1], e[2], e[3], e[4])
                    if g.a1 then
                        local dx, dy = e[3] - e[1], e[4] - e[2]
                        local ln = math.sqrt(dx * dx + dy * dy); dx, dy = dx / ln, dy / ln
                        for side, aln in ipairs({ g.a1, g.a2 }) do
                            local a = (side == 1) and 0.45 or -0.45
                            PlaceInkLine(aln, e[3], e[4], e[3] - (dx * cos(a) - dy * sin(a)) * 7, e[4] - (dx * sin(a) + dy * cos(a)) * 7)
                        end
                    end
                else g.main:Hide(); if g.a1 then g.a1:Hide(); g.a2:Hide() end end
            end
        end
        local junc = filled[3] and filled[4]
        lJunc:SetShown(junc and true or false); lDot:SetShown(junc and true or false)
        local multi = totalPgs > 1
        pageText:SetShown(multi); prevBtn:SetShown(multi); nextBtn:SetShown(multi)
        if multi then pageText:SetText(format("%s / %s", ROMAN[p] or p, ROMAN[totalPgs] or totalPgs)) end
        prevBtn:SetAlpha(p > 1 and 1 or 0.3); nextBtn:SetAlpha(p < totalPgs and 1 or 0.3)
        if reveal then anim.leftReveal = { t = 0 } end
    end

    RenderRight = function(reveal)
        local sp, s = selSpell, schools[selSchool]
        if not (sp and s) then
            for _, b in ipairs(rBlocks) do b:Hide() end
            rHolder:Hide(); rDiag:Hide(); rDiagGlow:Hide(); return
        end
        if gm and gm.ParseTooltip and not sp.desc then gm.ParseTooltip(sp) end
        rKind:SetText(format("%s · %s", Azaath.Upper(s.name or ""), sp.passive and Azaath.L("PASSIVA", "PASSIVE") or Azaath.L("TÉCNICA", "TECHNIQUE")))
        local nsz = 22; rName:SetFont(media.fontTitleB, nsz, ""); rName:SetText(Azaath.Upper(sp.name or ""))
        while nsz > 13.5 and (rName:GetStringWidth() or 0) > 260 * S do nsz = nsz - 1; rName:SetFont(media.fontTitleB, nsz, ""); rName:SetText(Azaath.Upper(sp.name or "")) end
        local rn = tonumber((sp.rank or ""):match("%d+"))
        rGrau:SetText(rn and format(Azaath.L("GRAU %d", "RANK %d"), rn) or (sp.passive and Azaath.L("SEMPRE ATIVA", "ALWAYS ACTIVE") or Azaath.Upper((sp.rank ~= "" and sp.rank) or Azaath.L("SEM GRAUS", "UNRANKED"))))
        At(rGem, rightF, 868 - ((rGrau:GetStringWidth() or 40) / S) * 0.5 - 9, 225.5)
        rIcon:SetTexture(sp.icon or 134400); rHolder:Show(); rDiag:Show(); rDiagGlow:Show()

        local reqParts = {}
        for _, rq in ipairs(sp.req or {}) do reqParts[#reqParts + 1] = rq.met and rq.text or ("|cff7a2418" .. rq.text .. "|r") end
        local stTxt, rqTxt, dsTxt = table.concat(sp.stats or {}, "   ·   "), table.concat(reqParts, "  ·  "), sp.desc or ""
        local function Room(sc) return 543 - (DIAG_BOX[2] + 6 * (1 - sc) + (C.DIAG_INK_H or 197) * sc + 8) end
        local bestS, total = 1, 0
        for _, fsz in ipairs({ 12.5, 12, 11.5, 11 }) do
            rDesc:SetFont(media.fontCard or media.font, fsz, "")
            total = 0
            for fs, txt in pairs({ [rStats] = stTxt, [rReq] = rqTxt, [rDesc] = dsTxt }) do
                if fs.SetMaxLines then fs:SetMaxLines(0) end
                fs:SetText(txt); fs.h = (txt ~= "") and (fs:GetStringHeight() or 0) or 0
                if fs.h > 0 then total = total + (fs.h / S) + 6 end
            end
            bestS = max(0.54, min(1, (Room(0) - total) / (Room(0) - Room(1))))
            if Room(bestS) >= total then break end
        end
        local over = total - Room(bestS)
        if over > 0 and rDesc.SetMaxLines and rDesc.h > 0 then
            local _, fsz = rDesc:GetFont()
            rDesc:SetMaxLines(max(1, floor((rDesc.h / S - over) / ((fsz or 12) + 1.5))))
            rDesc.h = rDesc:GetStringHeight() or rDesc.h
        end
        rTarget = bestS
        if not reveal then rScale = rTarget end
        LayoutRight()
        for _, b in ipairs(rBlocks) do b:Show() end
        if reveal then
            anim.rightReveal = { t = 0 }; anim.iconPop = { t = 0 }
            for _, b in ipairs(rBlocks) do b:SetAlpha(0) end
            rFlash:SetAlpha(1)
        else
            for _, b in ipairs(rBlocks) do b:SetAlpha(1) end
            rFlash:SetAlpha(0)
        end
    end

    local function StartFlip(dir, applyStart, applyEnd)
        if flip.active and flip.applyEnd then flip.applyEnd() end
        flip.active, flip.t, flip.dir, flip.applyEnd = true, 0, dir, applyEnd
        if applyStart then applyStart() end
        fSheet:Show(); fShade:Show(); fCast:Show(); fEdge:Show()
        Azaath.PlaySound("igAbiliityPageTurn")
    end

    TurnTo = function(sIdx, pNum)
        local s = schools[sIdx]; if not s then return end
        local lay, totalPgs = BuildFilteredLayout(s)
        local oldS, oldP = selSchool, subPage[schools[selSchool] and schools[selSchool].key or ""] or 1
        pNum = max(1, min(totalPgs, pNum or (subPage[s.key] or 1)))
        if sIdx == oldS and pNum == oldP then return end
        local dir = (sIdx > oldS or (sIdx == oldS and pNum > oldP)) and 1 or -1
        local function Apply(which)
            return function()
                selSchool = sIdx; subPage[s.key] = pNum
                local nLay = BuildFilteredLayout(s)
                local pg = nLay[pNum] or nLay[1] or { medals = {}, seals = {} }
                local keep = false
                for _, sp in ipairs(pg.medals) do if sp == selSpell then keep = true end end
                for _, sp in ipairs(pg.seals) do if sp == selSpell then keep = true end end
                if not keep or sIdx ~= oldS then selSpell = pg.medals[1] or pg.seals[1] end
                if which == "left" then RenderLeft(true); UpdateSelection() else RenderRight(true) end
            end
        end
        if dir == 1 then StartFlip(1, Apply("right"), Apply("left")) else StartFlip(-1, Apply("left"), Apply("right")) end
    end

    prevBtn:SetScript("OnClick", function() if schools[selSchool] then TurnTo(selSchool, (subPage[schools[selSchool].key] or 1) - 1) end end)
    nextBtn:SetScript("OnClick", function() if schools[selSchool] then TurnTo(selSchool, (subPage[schools[selSchool].key] or 1) + 1) end end)
    leftF:EnableMouseWheel(true)
    leftF:SetScript("OnMouseWheel", function(_, delta)
        local s = schools[selSchool]; if not s then return end
        local _, totalPgs = BuildFilteredLayout(s)
        if totalPgs > 1 then TurnTo(selSchool, (subPage[s.key] or 1) - delta) end
    end)

    RefreshAll = function(reveal)
        schools = (gm and gm.GetSchools and gm:GetSchools()) or {}
        if selSchool > #schools then selSchool = 1 end
        local actTot, pasTot = 0, 0
        for _, sc in ipairs(schools) do actTot = actTot + #(sc.actives or {}); pasTot = pasTot + #(sc.passives or {}) end
        totalsTxt:SetText(format(Azaath.L("FEITIÇOS  %d   ·   PASSIVAS  %d", "SPELLS  %d   ·   PASSIVES  %d"), actTot, pasTot))
        for i, b in ipairs(tabs) do
            local s = schools[i]
            local show = s and true or false
            b:SetShown(show); b.text:SetShown(show); b.cut:SetShown(show); b.gem:SetShown(show); b.gemGlow:SetShown(show); b.gemCore:SetShown(show)
            if s then
                local box, fx = b.box, b.fxd
                local fsz = 11.5
                b.text:SetFont(media.fontCinzel or media.fontTitleB, fsz, ""); b.text:SetText(Azaath.Upper(s.name or ""))
                while fsz > 8 and (b.text:GetStringWidth() or 0) > ((box[1] + box[3] - 5) - (fx[5] + 12)) * S do
                    fsz = fsz - 0.5; b.text:SetFont(media.fontCinzel or media.fontTitleB, fsz, "")
                end
                b.tcx = ((fx[5] + 12) + (box[1] + box[3] - 5)) * 0.5
                b.pull = (i == selSchool) and PULL_SEL or 0; b.fxAlpha = (i == selSchool) and 1 or 0
                PlaceTab(b, i)
            end
        end
        local s = schools[selSchool]
        local lay = BuildFilteredLayout(s)
        local pg = lay[subPage[s and s.key or ""] or 1] or lay[1] or { medals = {}, seals = {} }
        if not selSpell then selSpell = pg.medals[1] or pg.seals[1] end
        RenderLeft(reveal); UpdateSelection(); RenderRight(reveal)
    end

    local function Damp(a, b, k, dt) return a + (b - a) * (1 - k ^ dt) end
    stage:SetScript("OnUpdate", function(_, dt)
        if dt > 0.05 then dt = 0.05 end
        clock = clock + dt
        local t, pulse = clock, 0.5 + 0.5 * sin(clock * 2.4)
        candleGlow:SetAlpha(0.11 + 0.05 * sin(t * 8.2))
        if flip.active then
            flip.t = flip.t + dt
            local u = min(1, flip.t / (C.FLIP_TIME or 0.8))
            local e = u * u * (3 - 2 * u)
            local lift = sin(math.pi * e)
            local PW, PH, SPINE, PTOP = C.PW or 396, C.PH or 452, C.SPINE or 692, C.PTOP or 160
            local onRight = (flip.dir == 1) == (e < 0.5)
            local w, h, top = max(1, PW * math.abs(1 - 2 * e)), PH * (1 + 0.03 * lift), PTOP - 10 * lift
            fSheet:ClearAllPoints(); fSheet:SetSize(w * S, h * S)
            if onRight then fSheet:SetPoint("TOPLEFT", flipF, "TOPLEFT", MX(SPINE), MY(top)); fSheet:SetTexCoord(PW / 512, 0, 0, PH / 512)
            else fSheet:SetPoint("TOPRIGHT", flipF, "TOPLEFT", MX(SPINE), MY(top)); fSheet:SetTexCoord(0, PW / 512, 0, PH / 512) end
            local lt = 0.62 + 0.38 * (w / PW); fSheet:SetVertexColor(lt, lt * 0.97, lt * 0.92)
            fShade:ClearAllPoints(); fShade:SetSize(min(w, 60) * S, h * S)
            if onRight then fShade:SetPoint("TOPLEFT", fSheet, "TOPLEFT"); Azaath.Gradient(fShade, "HORIZONTAL", 0, 0, 0, 0.35 * lift, 0, 0, 0, 0)
            else fShade:SetPoint("TOPRIGHT", fSheet, "TOPRIGHT"); Azaath.Gradient(fShade, "HORIZONTAL", 0, 0, 0, 0, 0, 0, 0, 0.35 * lift) end
            local edgeX = onRight and (SPINE + w) or (SPINE - w)
            fCast:ClearAllPoints(); fCast:SetSize((40 * lift + 1) * S, PH * S)
            if onRight then fCast:SetPoint("TOPLEFT", flipF, "TOPLEFT", MX(edgeX), MY(PTOP)); Azaath.Gradient(fCast, "HORIZONTAL", 0, 0, 0, 0.3 * lift, 0, 0, 0, 0)
            else fCast:SetPoint("TOPRIGHT", flipF, "TOPLEFT", MX(edgeX), MY(PTOP)); Azaath.Gradient(fCast, "HORIZONTAL", 0, 0, 0, 0, 0, 0, 0, 0.3 * lift) end
            fEdge:ClearAllPoints(); fEdge:SetSize(18 * S, h * 0.9 * S); At(fEdge, flipF, edgeX, top + h * 0.5)
            fEdge:SetAlpha(0.38 * lift); EmitParticle(edgeX, top + 20 + math.random() * (h - 40))
            if u >= 1 then
                flip.active = false; fSheet:Hide(); fShade:Hide(); fCast:Hide(); fEdge:Hide()
                if flip.applyEnd then local fn = flip.applyEnd; flip.applyEnd = nil; fn() end
            end
        end
        for _, p in ipairs(particles) do
            if p.life > 0 then
                p.life = p.life - dt; p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt; p.vy = p.vy + 8 * dt
                At(p.tex, flipF, p.x, p.y); local k = max(0, p.life / p.L)
                p.tex:SetSize(p.size * (0.35 + 0.65 * k), p.size * (0.35 + 0.65 * k)); p.tex:SetAlpha(k * 0.78)
                if p.life <= 0 then p.tex:Hide() end
            end
        end
        for i, b in ipairs(tabs) do if b:IsShown() then
            local on = (i == selSchool)
            b.pull = Damp(b.pull, on and PULL_SEL or (b.hover and PULL_HOV or 0), 0.002, dt)
            b.fxAlpha = Damp(b.fxAlpha or 0, on and 1 or (b.hover and 0.4 or 0), 0.003, dt)
            PlaceTab(b, i)
            local a = b.fxAlpha; b.gemGlow:SetAlpha((on and a or a * 0.5) * (0.35 + 0.2 * pulse))
            b.gem:SetAlpha(on and a or a * 0.5); b.gemCore:SetAlpha((on and a or a * 0.5) * (0.7 + 0.3 * pulse))
            if on then b.text:SetTextColor(1.0, 0.88, 0.6) elseif b.hover then b.text:SetTextColor(1.0, 0.96, 0.88)
            else b.text:SetTextColor(CREAM[1], CREAM[2], CREAM[3]) end
        end end
        local lr, order = anim.leftReveal, 0
        if lr then lr.t = lr.t + dt end
        for _, list in ipairs({ medals, seals }) do for _, b in ipairs(list) do if b:IsShown() then
            order = order + 1
            if lr then local q = max(0, min(1, (lr.t - order * 0.05) / 0.38)) - 1; b.pop = max(0.01, 1 + 2.7 * q * q * q + 1.7 * q * q) end
            b.lift = Damp(b.lift, b.hover and 1.08 or 1, 0.002, dt); PlaceMedal(b)
            local sel = (b.sp == selSpell); b.fx = Damp(b.fx, sel and 1 or (b.hover and 0.45 or 0), 0.003, dt)
            b.aura:SetAlpha(b.fx * (sel and (0.88 + 0.12 * sin(t * 2.2)) or 0.65))
            b.auraCore:SetAlpha(b.fx * (sel and (0.55 + 0.15 * sin(t * 2.2)) or 0.25))
            if b.label then b.label:SetAlpha(lr and max(0, min(1, (lr.t - order * 0.05) / 0.28)) or 1) end
        end end end
        if lr and lr.t > 1.1 then anim.leftReveal = nil end
        local rr = anim.rightReveal
        if rr then
            rr.t = rr.t + dt; local done = true
            for i, b in ipairs(rBlocks) do local q = 1 - max(0, min(1, (rr.t - i * 0.05) / 0.42)); b:SetAlpha(1 - q * q * q); if q > 0 then done = false end end
            if done then anim.rightReveal = nil end
        end
        local ip = anim.iconPop
        if ip then
            ip.t = ip.t + dt; local u = min(1, ip.t / 0.50); local q = u - 1
            local sc = (0.3 + 0.7 * (1 + 2.7 * q * q * q + 1.7 * q * q)) * rScale * S
            rIcon:SetSize(60 * sc, 60 * sc); rFlash:SetAlpha(1 - u); if u >= 1 then anim.iconPop = nil end
        end
        local gk = ip and min(1, ip.t / 0.55) or 1
        rDiagGlow:SetAlpha(gk * (0.84 + 0.16 * sin(t * 2))); rRing:SetAlpha(gk * (0.9 + 0.1 * sin(t * 2.6)))
        if math.abs(rScale - rTarget) > 0.001 then rScale = Damp(rScale, rTarget, 0.004, dt); LayoutRight() end
    end)

    mob.refreshers.spellbook = function() RefreshAll(false) end
    mob.relocalizers[#mob.relocalizers + 1] = function()
        if search.ph then search.ph:SetText(Azaath.L("Filtrar magia...", "Filter spells...")) end
        RefreshAll(false)
    end
end
mob.builders.spellbook = BuildMobileGrimoire

--------------------------------------------------------------------------------
-- 3. Talentos (Crisol Cósmico CrucibleMobileBG + Card Inédito TalentMobileCardBG)
--------------------------------------------------------------------------------
local function BuildMobileTalents(page)
    local c, media = Azaath.colors, Azaath.media
    local fontCinzel = media.fontCinzel or media.fontTitleB
    local TREE_COLS = { { 1.0, 0.78, 0.32 }, { 1.0, 0.46, 0.18 }, { 0.30, 0.86, 1.0 } }
    local selTab, tiling = 1, true
    local treeBtns, nodeBtns, segs, beads, sparks = {}, {}, {}, {}, {}
    local clock, iconPopT = 0, nil

    -- Barra superior: 3 sendas + Dual Spec + Purificar / Selar + Essências
    local topBar = CreateFrame("Frame", nil, page)
    topBar:SetPoint("TOPLEFT", 0, 0); topBar:SetSize(CW, 32)

    local orbHdr = CreateFrame("Frame", nil, topBar)
    orbHdr:SetSize(24, 24); orbHdr:SetPoint("RIGHT", 0, 0)
    local oBg = orbHdr:CreateTexture(nil, "BACKGROUND"); oBg:SetTexture(INV_MEDIA .. "SlotRound"); oBg:SetAllPoints(orbHdr); oBg:SetVertexColor(0.05, 0.14, 0.22, 0.96)
    local oGlow = orbHdr:CreateTexture(nil, "ARTWORK"); oGlow:SetTexture(TAL .. "TalentBtnImbuir"); oGlow:SetBlendMode("ADD"); oGlow:SetSize(34, 34); oGlow:SetPoint("CENTER"); oGlow:SetVertexColor(0.30, 0.88, 1.0, 0.85)
    local oRim = orbHdr:CreateTexture(nil, "OVERLAY"); oRim:SetTexture(SHEET_MEDIA .. "SlotBezel"); oRim:SetSize(30, 30); oRim:SetPoint("CENTER")
    local freeTxt = MakeText(topBar, fontCinzel, 11.5, c.gold, "RIGHT", false); freeTxt:SetPoint("RIGHT", orbHdr, "LEFT", -8, 0)

    local btnApply = MakeButton(topBar, Azaath.L("Selar", "Apply"), 76, 25, function()
        local TU = Azaath.TalentsUI
        if TU and TU.ApplyAll then TU.ApplyAll() end
        if mob.refreshers.talents then mob.refreshers.talents() end
    end, true)
    local btnUndo = MakeButton(topBar, Azaath.L("Purificar", "Reset"), 82, 25, function()
        local TU = Azaath.TalentsUI
        if TU and TU.UndoAll then TU.UndoAll() end
        if mob.refreshers.talents then mob.refreshers.talents() end
    end)
    btnApply:SetPoint("RIGHT", freeTxt, "LEFT", -12, 0)
    btnUndo:SetPoint("RIGHT", btnApply, "LEFT", -6, 0)

    local btnSpec = MakePill(topBar, "Spec I", 70, 24, function()
        local TU = Azaath.TalentsUI
        if _G.GetNumTalentGroups and _G.SetActiveTalentGroup and not InCombatLockdown() then
            local ng = select(2, pcall(_G.GetNumTalentGroups, false, false)) or 1
            if ng > 1 and TU then
                pcall(_G.SetActiveTalentGroup, (TU.specMode == 1) and 2 or 1)
                Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
                TU.dirty = true
            end
        end
    end)
    btnSpec:SetPoint("RIGHT", btnUndo, "LEFT", -8, 0); btnSpec:Hide()

    -- Painel esquerdo: Árvore do Crisol (588 x 476, fundo cósmico limpo CrucibleMobileBG)
    local treeW = 588
    local detW = CW - treeW - 10
    local treeH = CH - 38
    local treeBox = MakePanel(page, treeW, treeH, "DropPanel", 0.44, 0)
    treeBox:SetPoint("TOPLEFT", 0, -38); treeBox:SetClipsChildren(true)
    if treeBox.skin and treeBox.skin.SetCenterAlpha then treeBox.skin:SetCenterAlpha(0) end
    if treeBox._bg then treeBox._bg:SetAlpha(0) end

    local cbg = treeBox:CreateTexture(nil, "BACKGROUND", nil, -1)
    cbg:SetPoint("TOPLEFT", 4, -4); cbg:SetPoint("BOTTOMRIGHT", -4, 4)
    cbg:SetTexture(TAL .. "CrucibleMobileBG"); cbg:SetTexCoord(0, 1, 0, 768 / 1024)

    local coreGlow = treeBox:CreateTexture(nil, "BORDER", nil, 0)
    coreGlow:SetTexture(MEDIA_ROOT .. "Glow"); coreGlow:SetBlendMode("ADD")
    coreGlow:SetSize(280, 160); coreGlow:SetPoint("CENTER", treeBox, "CENTER", 0, 24); coreGlow:SetVertexColor(0.28, 0.86, 1.0, 0.16)

    local treeScroll = MakeScroll(treeBox, treeW - 14, treeH - 14, 48)
    treeScroll.holder:SetPoint("TOPLEFT", 7, -7)
    local graph = treeScroll.child
    for i = 1, 20 do
        local spk = treeBox:CreateTexture(nil, "BORDER", nil, 2)
        spk:SetTexture((i % 4 == 0) and (MEDIA_ROOT .. "Star") or (MEDIA_ROOT .. "Glow")); spk:SetBlendMode("ADD")
        sparks[i] = { tex = spk, x = math.random() * treeW, y = math.random() * treeH, vy = 9 + math.random() * 15, vx = (math.random() - 0.5) * 12, sz = 2 + math.random() * 2.5, ph = math.random() * 6.28 }
    end

    -- Painel direito: Card de Detalhes construído do zero (TalentMobileCardBG, zero texturas antigas!)
    local detBox = MakePanel(page, detW, treeH, "DropPanel", 0.44, 0)
    detBox:SetPoint("TOPRIGHT", 0, -38)
    if detBox.skin and detBox.skin.SetCenterAlpha then detBox.skin:SetCenterAlpha(0) end
    if detBox._bg then detBox._bg:SetAlpha(0) end

    local detBg = detBox:CreateTexture(nil, "BACKGROUND", nil, -1)
    detBg:SetPoint("TOPLEFT", 4, -4); detBg:SetPoint("BOTTOMRIGHT", -4, 4)
    detBg:SetTexture(TAL .. "TalentMobileCardBG"); detBg:SetTexCoord(0, 1, 0, 740 / 1024)

    local dKind = MakeText(detBox, fontCinzel, 10, { 0.86, 0.78, 0.58 }, "CENTER", false)
    dKind:SetPoint("TOP", detBox, "TOP", 0, -14)
    local hL = detBox:CreateTexture(nil, "BORDER"); hL:SetTexture(SHEET_MEDIA .. "AttrHeaderLine"); hL:SetBlendMode("ADD")
    hL:SetHeight(6); hL:SetPoint("LEFT", detBox, "TOPLEFT", 16, -19); hL:SetPoint("RIGHT", dKind, "LEFT", -6, 0); hL:SetVertexColor(0.85, 0.74, 0.46, 0.55)
    local hR = detBox:CreateTexture(nil, "BORDER"); hR:SetTexture(SHEET_MEDIA .. "AttrHeaderLine"); hR:SetBlendMode("ADD")
    hR:SetHeight(6); hR:SetTexCoord(1, 0, 0, 1); hR:SetPoint("LEFT", dKind, "RIGHT", 6, 0); hR:SetPoint("RIGHT", detBox, "TOPRIGHT", -16, -19); hR:SetVertexColor(0.85, 0.74, 0.46, 0.55)

    local dName = MakeText(detBox, fontCinzel, 14.5, { 0.96, 0.94, 0.88 }, "CENTER", true)
    dName:SetPoint("TOP", detBox, "TOP", 0, -33); dName:SetWidth(detW - 36)

    -- Emblema construído do zero (alinhado ao poço de TalentMobileCardBG em y = -112)
    local emb = CreateFrame("Frame", nil, detBox)
    emb:SetSize(84, 84); emb:SetPoint("CENTER", detBox, "TOP", 0, -112)
    local embRays = emb:CreateTexture(nil, "BACKGROUND", nil, 1)
    embRays:SetTexture(MEDIA_ROOT .. "Rays"); embRays:SetBlendMode("ADD"); embRays:SetSize(110, 110); embRays:SetPoint("CENTER")
    local embHalo = emb:CreateTexture(nil, "BACKGROUND", nil, 2)
    embHalo:SetTexture(MEDIA_ROOT .. "Glow"); embHalo:SetBlendMode("ADD"); embHalo:SetSize(94, 94); embHalo:SetPoint("CENTER")
    local embBg = emb:CreateTexture(nil, "BACKGROUND", nil, 3)
    embBg:SetTexture(INV_MEDIA .. "SlotRound"); embBg:SetSize(62, 62); embBg:SetPoint("CENTER"); embBg:SetVertexColor(0.03, 0.05, 0.09, 1)
    local dIcon = emb:CreateTexture(nil, "ARTWORK"); dIcon:SetSize(56, 56); dIcon:SetPoint("CENTER")
    dIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92); ApplyMask(emb, dIcon)
    local embRim = emb:CreateTexture(nil, "OVERLAY", nil, 1)
    embRim:SetTexture(SHEET_MEDIA .. "SlotRimLine"); embRim:SetBlendMode("ADD"); embRim:SetSize(74, 74); embRim:SetPoint("CENTER")
    local embBez = emb:CreateTexture(nil, "OVERLAY", nil, 2)
    embBez:SetTexture(SHEET_MEDIA .. "SlotBezel"); embBez:SetSize(72, 72); embBez:SetPoint("CENTER")
    local embRing = emb:CreateTexture(nil, "OVERLAY", nil, 3)
    embRing:SetTexture(TAL .. "TalentRings"); embRing:SetBlendMode("ADD"); embRing:SetSize(86, 86); embRing:SetPoint("CENTER")
    local embFlash = emb:CreateTexture(nil, "OVERLAY", nil, 4)
    embFlash:SetTexture(MEDIA_ROOT .. "Glow"); embFlash:SetBlendMode("ADD"); embFlash:SetSize(96, 96); embFlash:SetPoint("CENTER")
    embFlash:SetVertexColor(0.65, 0.98, 1.0, 1); embFlash:SetAlpha(0)

    local pips, pipGlows = {}, {}
    for i = 1, 5 do
        local g = detBox:CreateTexture(nil, "OVERLAY", nil, 1)
        g:SetTexture(TAL .. "TalentBtnImbuir"); g:SetBlendMode("ADD"); g:SetSize(26, 26)
        pipGlows[i] = g
        local p = detBox:CreateTexture(nil, "OVERLAY", nil, 2)
        p:SetTexture(TAL .. "TalentBtnApply"); p:SetSize(18, 18)
        pips[i] = p
    end

    local dRank = MakeText(detBox, fontCinzel, 11.5, { 0.48, 0.92, 1.0 }, "CENTER", false)
    dRank:SetPoint("TOP", detBox, "TOP", 0, -177)

    local pillKind = MakePill(detBox, Azaath.L("PASSIVA", "PASSIVE"), floor((detW - 28) / 2), 22)
    pillKind:SetPoint("TOPLEFT", 11, -197); pillKind:EnableMouse(false)
    local pillState = MakePill(detBox, Azaath.L("DISPONÍVEL", "AVAILABLE"), floor((detW - 28) / 2), 22)
    pillState:SetPoint("TOPRIGHT", -11, -197); pillState:EnableMouse(false)

    local descPanel = MakePanel(detBox, detW - 20, 198, "CardN", 0.30, 0.78)
    descPanel:SetPoint("TOPLEFT", 10, -225)
    local detScroll = MakeScroll(descPanel, detW - 34, 182, 28)
    detScroll.holder:SetPoint("TOPLEFT", 7, -8)
    local dc = detScroll.child
    local dReq = MakeText(dc, media.fontBold, 11, { 0.96, 0.45, 0.38 }, "CENTER", true)
    dReq:SetPoint("TOPLEFT", 2, 0); dReq:SetWidth(detScroll.w - 4)
    local dDesc = MakeText(dc, media.font, 12.5, { 0.90, 0.93, 0.97 }, "LEFT", true)
    dDesc:SetPoint("TOP", dReq, "BOTTOM", 0, -6); dDesc:SetWidth(detScroll.w - 4); dDesc:SetSpacing(3)

    local btnW2 = floor((detW - 26) / 2)
    local btnAdd = MakeButton(detBox, Azaath.L("Infundir (+1)", "Learn (+1)"), btnW2, 28, function()
        local TU = Azaath.TalentsUI
        if TU and TU.ImbueNode and TU.selKey then
            if TU.ImbueNode(TU.selKey) then iconPopT = 0; embFlash:SetAlpha(0.95) end
        end
        if mob.refreshers.talents then mob.refreshers.talents() end
    end, true)
    btnAdd:SetPoint("BOTTOMLEFT", 10, 11)
    local btnRem = MakeButton(detBox, Azaath.L("Retirar (-1)", "Refund (-1)"), btnW2, 28, function()
        local TU = Azaath.TalentsUI
        if TU and TU.RefundNode and TU.selKey then TU.RefundNode(TU.selKey) end
        if mob.refreshers.talents then mob.refreshers.talents() end
    end)
    btnRem:SetPoint("BOTTOMRIGHT", -10, 11)

    -- Correntes cortadas exatamente na borda dos medalhões (r = 22px)
    local segCount, beadCount = 0, 0
    local function GetSeg(i)
        if segs[i] then return segs[i] end
        local ln = graph.CreateLine and graph:CreateLine(nil, "BORDER", nil, 3) or graph:CreateTexture(nil, "BORDER", nil, 3)
        if not (tiling and pcall(ln.SetTexture, ln, TAL .. "CrucibleStream", "REPEAT", "CLAMP")) then
            tiling = false; ln:SetTexture(TAL .. "CrucibleStream")
        end
        segs[i] = { ln = ln }; return segs[i]
    end
    local function DrawChain(ax, ay, bx, by, w, style, col)
        local dx, dy = bx - ax, by - ay
        local full = math.sqrt(dx * dx + dy * dy); if full < 46 then return end
        local ux, uy = dx / full, dy / full
        local x1, y1, x2, y2 = ax + ux * 22, ay + uy * 22, bx - ux * 22, by - uy * 22
        local len = max(1, full - 44)
        segCount = segCount + 1
        local s = GetSeg(segCount)
        local ln = s.ln
        if ln.SetStartPoint then
            ln:SetStartPoint("TOPLEFT", graph, x1, -y1); ln:SetEndPoint("TOPLEFT", graph, x2, -y2); ln:SetThickness(w)
        else
            ln:ClearAllPoints(); ln:SetSize(len, w); ln:SetPoint("CENTER", graph, "TOPLEFT", (x1 + x2) * 0.5, -(y1 + y2) * 0.5)
            if ln.SetRotation then pcall(ln.SetRotation, ln, math.atan2(-dy, dx)) end
        end
        s.u0, s.u1, s.style = 0, len / (w * 4), style
        s.speed = (style == "lit") and 0.55 or ((style == "open") and 0.18 or 0)
        if style == "smoke" then ln:SetBlendMode("BLEND"); ln:SetVertexColor(0.14, 0.16, 0.22, 0.62)
        else ln:SetBlendMode("ADD"); ln:SetVertexColor(col[1], col[2], col[3], style == "lit" and 0.96 or 0.42) end
        ln:Show()
        if style ~= "smoke" then
            local step = w * 1.15
            local d = 0
            while d <= len do
                local u = d / len
                beadCount = beadCount + 1
                local bd = beads[beadCount]
                if not bd then
                    bd = graph:CreateTexture(nil, "BORDER", nil, 0)
                    bd:SetTexture(TAL .. "TalentBtnImbuir"); bd:SetBlendMode("ADD")
                    beads[beadCount] = bd
                end
                bd:SetSize(w * 2.3, w * 2.3); bd:ClearAllPoints()
                bd:SetPoint("CENTER", graph, "TOPLEFT", x1 + (x2 - x1) * u, -(y1 + (y2 - y1) * u))
                bd:SetVertexColor(col[1], col[2], col[3], style == "lit" and 0.34 or 0.10); bd:Show()
                d = d + step
            end
        end
    end

    local function Refresh()
        local TU = Azaath.TalentsUI; if not TU then return end
        if TU.RebuildCrucible then pcall(TU.RebuildCrucible); TU.dirty = false end
        local td = TU.treeData
        local tabs = td and td.tabs or {}
        if selTab > #tabs then selTab = 1 end

        local bx = 0
        for i = 1, max(#treeBtns, #tabs) do
            local t, b = tabs[i], treeBtns[i]
            if t then
                if not b then
                    b = MakePill(topBar, "", 115, 25, function(self) selTab = self.idx; treeScroll:Top(); Refresh() end)
                    treeBtns[i] = b
                end
                local stg = 0
                for _, nr in ipairs(t.nodes or {}) do stg = stg + max(0, (nr.rank or 0) - (nr.baseRank or 0)) end
                b.idx = i
                b.text:SetText(stg > 0 and format("%s (%d |cff52e6ff+%d|r)", t.name or "?", t.spent or 0, stg) or format("%s (%d)", t.name or "?", t.spent or 0))
                local bw = max(92, floor((b.text:GetStringWidth() or 60) + 24))
                b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("LEFT", bx, 0)
                b:SetActive(i == selTab, TREE_COLS[i]); b:Show(); bx = bx + bw + 5
            elseif b then b:Hide() end
        end

        local numGroups = (_G.GetNumTalentGroups and select(2, pcall(_G.GetNumTalentGroups, false, false))) or 1
        btnSpec:SetShown(numGroups > 1)
        if numGroups > 1 then btnSpec.text:SetText("Spec " .. ((TU.specMode == 2) and "II" or "I")); btnSpec:SetActive(true) end

        local unspent, staged = td and td.unspent or 0, td and td.staged or 0
        freeTxt:SetText(format(Azaath.L("Essências: %d", "Points: %d"), unspent))
        btnUndo:SetShown(staged > 0); btnApply:SetShown(staged > 0)
        btnApply:SetEnabledLook(not InCombatLockdown())
        oGlow:SetAlpha(unspent > 0 and 0.90 or 0.25)

        local tabInfo = tabs[selTab]
        local nodes = (tabInfo and tabInfo.nodes) or {}
        if not (TU.selKey and td and td.byKey[TU.selKey] and td.byKey[TU.selKey].tab == selTab) and nodes[1] then
            TU.selKey = nodes[1].key
        end

        local maxTier, maxCol = 1, 4
        for _, r in ipairs(nodes) do maxTier = max(maxTier, r.tier or 1); maxCol = max(maxCol, r.col or 1) end
        local usableW = treeScroll.w - 32
        local colW = floor(usableW / maxCol)
        local rowH = (maxTier <= 7) and 60 or 56
        local xPad = floor((treeScroll.w - maxCol * colW) * 0.5)
        local posByKey, tCol = {}, TREE_COLS[selTab] or TREE_COLS[1]
        coreGlow:SetVertexColor(tCol[1], tCol[2], tCol[3], 0.16)

        for i, r in ipairs(nodes) do
            local b = nodeBtns[i]
            if not b then
                b = CreateFrame("Button", nil, graph)
                b:SetSize(46, 46); b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                b.aura = b:CreateTexture(nil, "BACKGROUND"); b.aura:SetTexture(TAL .. "TalentDiagramGlow"); b.aura:SetBlendMode("ADD")
                b.aura:SetSize(66, 66); b.aura:SetPoint("CENTER")
                b.aura2 = b:CreateTexture(nil, "BACKGROUND"); b.aura2:SetTexture(TAL .. "TalentDiagramGlow"); b.aura2:SetBlendMode("ADD")
                b.aura2:SetSize(76, 76); b.aura2:SetPoint("CENTER")
                b.sphere = b:CreateTexture(nil, "BACKGROUND", nil, 1); b.sphere:SetTexture(INV_MEDIA .. "SlotRound")
                b.sphere:SetSize(38, 38); b.sphere:SetPoint("CENTER"); b.sphere:SetVertexColor(0.03, 0.05, 0.08, 1)
                b.ico = b:CreateTexture(nil, "ARTWORK"); b.ico:SetSize(36, 36); b.ico:SetPoint("CENTER")
                b.ico:SetTexCoord(0.08, 0.92, 0.08, 0.92); ApplyMask(b, b.ico)
                b.ring = b:CreateTexture(nil, "OVERLAY", nil, 1); b.ring:SetTexture(TAL .. "TalentRings"); b.ring:SetBlendMode("ADD")
                b.ring:SetSize(56, 56); b.ring:SetPoint("CENTER")
                b.ring2 = b:CreateTexture(nil, "OVERLAY", nil, 2); b.ring2:SetTexture(TAL .. "TalentRings"); b.ring2:SetBlendMode("ADD")
                b.ring2:SetSize(58, 58); b.ring2:SetPoint("CENTER")
                b.sel = b:CreateTexture(nil, "OVERLAY", nil, 3); b.sel:SetTexture(MEDIA_ROOT .. "CastRingThin"); b.sel:SetBlendMode("ADD")
                b.sel:SetSize(52, 52); b.sel:SetPoint("CENTER"); b.sel:SetVertexColor(0.85, 0.97, 1.0, 0.95)
                b.stage = b:CreateTexture(nil, "OVERLAY", nil, 4); b.stage:SetTexture(MEDIA_ROOT .. "CastRingThin"); b.stage:SetBlendMode("ADD")
                b.stage:SetSize(54, 54); b.stage:SetPoint("CENTER"); b.stage:SetVertexColor(0.32, 0.92, 1.0, 0.90)
                b.rkBg = b:CreateTexture(nil, "OVERLAY", nil, 4); b.rkBg:SetTexture(media.blank)
                b.rkBg:SetSize(28, 13); b.rkBg:SetPoint("TOP", b, "BOTTOM", 0, 4); b.rkBg:SetVertexColor(0.02, 0.04, 0.08, 0.85)
                b.ph, b.sp, b.spin = math.random() * 6.28, 0.75 + math.random() * 0.4, (i % 2 == 0) and 1 or -1
                b.rk = MakeText(b, media.fontBold, 10.5, { 1, 1, 1 }, "CENTER", false); b.rk:SetPoint("CENTER", b.rkBg, "CENTER", 0, 0)
                b:SetScript("OnEnter", function(self)
                    self.hover = true
                    if self.rec then
                        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.rec.name or "", 1, 1, 1)
                        GameTooltip:AddLine(format(Azaath.L("Grau %d / %d", "Rank %d / %d"), self.rec.rank or 0, self.rec.max or 1), 0.74, 0.80, 0.86)
                        GameTooltip:AddLine(Azaath.L("Clique: selecionar  ·  Duplo-clique: +1  ·  Dir.: -1", "Click: select  ·  Double-click: +1  ·  Right: -1"), 0.55, 0.92, 1.0)
                        GameTooltip:Show()
                    end
                end)
                b:SetScript("OnLeave", function(self) self.hover = false; GameTooltip:Hide() end)
                b:SetScript("OnClick", function(self, btn)
                    local tu = Azaath.TalentsUI; if not (tu and self.rec) then return end
                    local changed = (tu.selKey ~= self.rec.key)
                    tu.selKey = self.rec.key
                    if changed then iconPopT = 0; embFlash:SetAlpha(0.85) end
                    if btn == "RightButton" then
                        if tu.RefundNode then tu.RefundNode(self.rec.key) end
                    elseif self._lastClick and (GetTime() - self._lastClick) < 0.35 then
                        if tu.ImbueNode and tu.ImbueNode(self.rec.key) then iconPopT = 0; embFlash:SetAlpha(0.95) end
                    else
                        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
                    end
                    self._lastClick = GetTime(); Refresh()
                end)
                nodeBtns[i] = b
            end
            local cx = xPad + ((r.col or 1) - 0.5) * colW
            local cy = 32 + ((r.tier or 1) - 1) * rowH
            posByKey[r.key] = { cx, cy }
            b.rec, b.cx, b.cy, b.tCol = r, cx, cy, tCol
            b:ClearAllPoints(); b:SetPoint("CENTER", graph, "TOPLEFT", cx, -cy)
            b.ico:SetTexture(r.icon or 134400)
            local inv, mx, stagedNode = (r.rank or 0) > 0, (r.rank or 0) >= (r.max or 1), (r.rank or 0) > (r.baseRank or 0)
            b.staged = stagedNode; b.dormant = not (inv or r.canBuy)
            b.ico:SetDesaturated(not inv and not r.available)
            b.ico:SetVertexColor((inv or r.available) and 1 or 0.45, (inv or r.available) and 1 or 0.48, (inv or r.available) and 1 or 0.52, 1)
            local rc = mx and { 1.0, 0.82, 0.32 } or tCol
            if b.dormant then
                b.ring:SetBlendMode("BLEND"); b.ring:SetVertexColor(0.30, 0.32, 0.36, 0.55)
                b.ring2:SetBlendMode("BLEND"); b.ring2:SetVertexColor(0.18, 0.20, 0.24, 0.40)
            else
                b.ring:SetBlendMode("ADD"); b.ring:SetVertexColor(rc[1], rc[2], rc[3], 1)
                b.ring2:SetBlendMode("ADD"); b.ring2:SetVertexColor(0.55 + rc[1] * 0.45, 0.55 + rc[2] * 0.45, 0.55 + rc[3] * 0.45, 0.85)
            end
            b.aura:SetVertexColor(rc[1], rc[2], rc[3], (inv or r.canBuy) and 0.60 or 0)
            b.aura2:SetVertexColor(0.55 + rc[1] * 0.45, 0.55 + rc[2] * 0.45, 0.55 + rc[3] * 0.45, (inv or r.canBuy) and 0.40 or 0)
            b.sel:SetShown(TU.selKey == r.key); b.stage:SetShown(stagedNode)
            b.rk:SetText(format("%d/%d", r.rank or 0, r.max or 1))
            if mx then b.rk:SetTextColor(1, 0.82, 0.32) elseif stagedNode then b.rk:SetTextColor(0.42, 0.94, 1.0)
            elseif inv then b.rk:SetTextColor(0.86, 0.94, 1.0) elseif r.canBuy then b.rk:SetTextColor(0.38, 0.92, 0.52)
            else b.rk:SetTextColor(0.60, 0.66, 0.74) end
            b:Show()
        end
        for i = #nodes + 1, #nodeBtns do nodeBtns[i]:Hide() end

        segCount, beadCount = 0, 0
        for _, r in ipairs(nodes) do
            local p2 = posByKey[r.key]
            for _, pr in ipairs(r.prereqs or {}) do
                local p1 = pr.parentKey and posByKey[pr.parentKey]
                if p1 and p2 then
                    local st = (pr.ok and (r.rank or 0) > 0) and "lit" or (pr.ok and "open" or "smoke")
                    DrawChain(p1[1], p1[2], p2[1], p2[2], 10, st, tCol)
                end
            end
        end
        for i = segCount + 1, #segs do segs[i].ln:Hide() end
        for i = beadCount + 1, #beads do beads[i]:Hide() end
        treeScroll:Update(maxTier * rowH + 22)

        local sel = TU.selKey and td and td.byKey[TU.selKey]
        if sel then
            emb:Show(); dIcon:SetTexture(sel.icon or 134400)
            local tc = TREE_COLS[sel.tab] or tCol
            local tnm = (tabs[sel.tab] and tabs[sel.tab].name) or ""
            dKind:SetText(format(Azaath.L("%s  ·  CÍRCULO %d", "%s  ·  TIER %d"), Azaath.Upper(tnm), sel.tier or 1))
            dName:SetText(Azaath.Upper(sel.name or ""))
            embRays:SetVertexColor(tc[1], tc[2], tc[3], 0.52); embHalo:SetVertexColor(tc[1], tc[2], tc[3], 0.58)
            embRim:SetVertexColor(tc[1], tc[2], tc[3], 0.92); embRing:SetVertexColor(tc[1], tc[2], tc[3], 0.85)
            dIcon:SetDesaturated(not sel.available and (sel.rank or 0) == 0)

            local mx = min(5, sel.max or 1)
            for i = 1, 5 do
                if i <= mx then
                    local px = (i - (mx + 1) * 0.5) * 22
                    pips[i]:ClearAllPoints(); pips[i]:SetPoint("CENTER", detBox, "TOP", px, -162)
                    pipGlows[i]:ClearAllPoints(); pipGlows[i]:SetPoint("CENTER", pips[i], "CENTER")
                    local lit = i <= (sel.rank or 0)
                    pips[i]:SetTexCoord(lit and 0 or 0.5, lit and 0.5 or 1, 0, 1)
                    local stg = lit and i > (sel.baseRank or 0)
                    pips[i]:SetVertexColor(stg and 0.55 or 1, stg and 0.95 or 1, 1, 1)
                    pipGlows[i]:SetVertexColor(stg and 0.45 or 1, stg and 0.95 or 0.78, stg and 1 or 0.32, lit and 0.85 or 0)
                    pips[i]:Show(); pipGlows[i]:SetShown(lit)
                else pips[i]:Hide(); pipGlows[i]:Hide() end
            end

            dRank:SetText(format(Azaath.L("GRAU %d DE %d", "RANK %d OF %d"), sel.rank or 0, sel.max or 1))
            pillKind:Show(); pillKind.text:SetText((sel.passive ~= false) and Azaath.L("PASSIVA", "PASSIVE") or Azaath.L("ATIVA", "ACTIVE")); pillKind:SetActive(true, { 0.96, 0.82, 0.38 })
            pillState:Show()
            if (sel.rank or 0) >= (sel.max or 1) then pillState.text:SetText(Azaath.L("MÁXIMO", "MAXED")); pillState:SetActive(true, { 1, 0.82, 0.32 })
            elseif sel.canBuy then pillState.text:SetText(Azaath.L("DISPONÍVEL", "AVAILABLE")); pillState:SetActive(true, tc)
            elseif sel.available then pillState.text:SetText(Azaath.L("SEM ESSÊNCIAS", "NO POINTS")); pillState:SetActive(false)
            else pillState.text:SetText(Azaath.L("BLOQUEADO", "LOCKED")); pillState:SetActive(false) end

            local reason = (not sel.available and TU.LockReason) and TU.LockReason(sel) or ""
            dReq:SetText(reason)
            local cur, nxt = "", nil
            if TU.DescFor then cur, nxt = TU.DescFor(sel) end
            local body = cur or ""
            if nxt and nxt ~= "" then body = body .. Azaath.L("\n\n|cff6be6ffPróximo grau:|r\n", "\n\n|cff6be6ffNext rank:|r\n") .. nxt end
            dDesc:SetText(body)
            dDesc:ClearAllPoints()
            if reason ~= "" then dDesc:SetPoint("TOP", dReq, "BOTTOM", 0, -8) else dDesc:SetPoint("TOPLEFT", 2, 0) end
            detScroll:Update((reason ~= "" and ((dReq:GetStringHeight() or 0) + 8) or 0) + (dDesc:GetStringHeight() or 0) + 12)
            btnAdd:SetEnabledLook(sel.canBuy and not InCombatLockdown())
            local canRem = TU.CanRemovePoint and select(1, TU.CanRemovePoint(sel)) or ((sel.rank or 0) > (sel.baseRank or 0))
            btnRem:SetEnabledLook(canRem and not InCombatLockdown())
        else
            emb:Hide(); dKind:SetText(Azaath.L("CRISOL DE AZAATH", "CRUCIBLE OF AZAATH")); dName:SetText(Azaath.L("Selecione um talento", "Select a talent")); dRank:SetText("")
            for i = 1, 5 do pips[i]:Hide(); pipGlows[i]:Hide() end
            pillKind:Hide(); pillState:Hide(); dReq:SetText(""); dDesc:SetText("")
            btnAdd:SetEnabledLook(false); btnRem:SetEnabledLook(false)
        end
    end

    treeBox:SetScript("OnUpdate", function(_, dt)
        if dt > 0.05 then dt = 0.05 end
        clock = clock + dt
        local TU = Azaath.TalentsUI
        if TU then
            if TU.ProcessApplyQueue then TU.ProcessApplyQueue(dt) end
            if TU.dirty then Refresh() end
        end
        coreGlow:SetAlpha(0.14 + 0.08 * sin(clock * 2.1))
        if embRays.SetRotation then embRays:SetRotation(clock * 0.22) end
        if embRing.SetRotation then embRing:SetRotation(-clock * 0.45) end
        if iconPopT then
            iconPopT = iconPopT + dt
            local u = min(1, iconPopT / 0.40); local q = u - 1
            local sc = 0.45 + 0.55 * (1 + 2.7 * q * q * q + 1.7 * q * q)
            dIcon:SetSize(56 * sc, 56 * sc); embFlash:SetAlpha((1 - u) * 0.85)
            if u >= 1 then iconPopT = nil; dIcon:SetSize(56, 56); embFlash:SetAlpha(0) end
        end
        if tiling then
            for i = 1, segCount do
                local s = segs[i]
                if s and s.speed > 0 then
                    local off = clock * s.speed
                    if not pcall(s.ln.SetTexCoord, s.ln, s.u0 - off, s.u1 - off, 0, 1) then tiling = false; break end
                end
            end
        end
        for _, b in ipairs(nodeBtns) do if b:IsShown() then
            if b.ring.SetRotation and not b.dormant then
                b.ring:SetRotation(clock * 0.65 * b.sp * b.spin + b.ph)
                b.ring2:SetRotation(-clock * 0.90 * b.sp * b.spin + b.ph * 2)
            end
            b.aura:SetAlpha((b.dormant and 0 or 0.50) + (b.hover and 0.35 or 0) + 0.14 * sin(clock * 2.0 + b.ph))
            b.aura2:SetAlpha((b.dormant and 0 or 0.30) + (b.hover and 0.25 or 0) + 0.10 * sin(clock * 2.7 + b.ph))
        end end
        local tCol = TREE_COLS[selTab] or TREE_COLS[1]
        for _, spk in ipairs(sparks) do
            spk.y = spk.y + spk.vy * dt; spk.x = spk.x + spk.vx * dt
            if spk.y > treeH then spk.y = 4; spk.x = math.random() * treeW end
            spk.tex:ClearAllPoints(); spk.tex:SetPoint("CENTER", treeBox, "BOTTOMLEFT", spk.x, spk.y)
            spk.tex:SetSize(spk.sz, spk.sz); spk.tex:SetVertexColor(tCol[1], tCol[2], tCol[3], 0.35 + 0.35 * sin(clock * 2.5 + spk.ph))
        end
    end)

    mob.refreshers.talents = Refresh
    mob.relocalizers[#mob.relocalizers + 1] = function()
        btnApply.text:SetText(Azaath.L("Selar", "Apply"))
        btnUndo.text:SetText(Azaath.L("Purificar", "Reset"))
        btnAdd.text:SetText(Azaath.L("Infundir (+1)", "Learn (+1)"))
        btnRem.text:SetText(Azaath.L("Retirar (-1)", "Refund (-1)"))
        Refresh()
    end
end
mob.builders.talents = BuildMobileTalents

--------------------------------------------------------------------------------
-- 4. Ofícios (ProfessionsBG + DropPanel + WideN/WideA + RingBronze + DropCodexOuro)
--------------------------------------------------------------------------------
local DIFF_COL = {
    optimal = { 1.00, 0.50, 0.25 }, medium = { 1.00, 0.82, 0.25 },
    easy = { 0.32, 0.82, 0.40 }, trivial = { 0.58, 0.60, 0.64 },
}

local function BuildMobileProfessions(page)
    local c, media = Azaath.colors, Azaath.media
    local query, onlyAvail, qty = "", false, 1
    local profBtns, recRows, reagRows = {}, {}, {}

    local pbg = page:CreateTexture(nil, "BACKGROUND", nil, -1)
    pbg:SetAllPoints(page); pbg:SetTexture(SHEET_MEDIA .. "ProfessionsBG")
    pbg:SetTexCoord(0.05, 0.90, 0.08, 0.92); pbg:SetAlpha(0.35)

    local topBar = CreateFrame("Frame", nil, page); topBar:SetPoint("TOPLEFT", 0, 0); topBar:SetSize(CW, 30)
    local chkAvail = MakePill(topBar, Azaath.L("Criáveis", "Craftable"), 74, 24, function(self)
        onlyAvail = not onlyAvail; self:SetActive(onlyAvail)
        if mob.refreshers.professions then mob.refreshers.professions() end
    end)
    chkAvail:SetPoint("RIGHT", 0, 0)
    local search = MakeSearchBox(topBar, 175, 24, Azaath.L("Buscar receita...", "Search recipe..."), function(txt)
        query = (txt or ""):lower(); if mob.refreshers.professions then mob.refreshers.professions() end
    end)
    search:SetPoint("RIGHT", chkAvail, "LEFT", -6, 0)

    local listW = 456
    local detW = CW - listW - 10
    local listBox = MakePanel(page, listW, CH - 38, "DropPanel", 0.44, 0.88)
    listBox:SetPoint("TOPLEFT", 0, -38)
    local listScroll = MakeScroll(listBox, listW - 16, CH - 54, 34)
    listScroll.holder:SetPoint("TOPLEFT", 8, -8)

    local detBox = MakePanel(page, detW, CH - 38, "DropPanel", 0.44, 0.90)
    detBox:SetPoint("TOPRIGHT", 0, -38)
    AttachCodexCrown(detBox, detW)

    local detScroll = MakeScroll(detBox, detW - 16, CH - 92, 32)
    detScroll.holder:SetPoint("TOPLEFT", 8, -8)
    local dc = detScroll.child

    local H = DropsH()
    local dMed = H and H.CircleIcon and H.CircleIcon(dc, 42, 54, "RingBronze", true) or nil
    if dMed then dMed:SetPoint("TOPLEFT", 10, -8) end
    local dIcon = (dMed and dMed.icon) or dc:CreateTexture(nil, "ARTWORK")
    if not dMed then dIcon:SetSize(40, 40); dIcon:SetPoint("TOPLEFT", 10, -8) end
    local dName = MakeText(dc, media.fontCinzel or media.fontTitleB, 14, { 0.98, 0.92, 0.72 }, "LEFT", true)
    dName:SetPoint("TOPLEFT", dMed or dIcon, "TOPRIGHT", 10, -4); dName:SetWidth(detScroll.w - 80)
    local dSub = MakeText(dc, media.font, 11, { 0.42, 0.90, 1.0 }, "LEFT", false)
    dSub:SetPoint("TOPLEFT", dName, "BOTTOMLEFT", 0, -3)
    local dDesc = MakeText(dc, media.font, 11.5, c.cream, "LEFT", true)
    dDesc:SetPoint("TOPLEFT", dMed or dIcon, "BOTTOMLEFT", 0, -10); dDesc:SetWidth(detScroll.w - 22)
    local reagHdr = MakeText(dc, media.fontTitleB, 11, c.gold, "LEFT", false); reagHdr:SetText(Azaath.L("MATERIAIS NECESSÁRIOS", "REQUIRED REAGENTS"))

    local btnMinus = MakeButton(detBox, "-", 28, 26, function() qty = max(1, qty - 1); if mob.refreshers.professions then mob.refreshers.professions() end end)
    btnMinus:SetPoint("BOTTOMLEFT", 10, 10)
    local qtyTxt = MakeText(detBox, media.fontBold, 12, c.cream, "CENTER", false)
    qtyTxt:SetPoint("LEFT", btnMinus, "RIGHT", 6, 0); qtyTxt:SetWidth(30)
    local btnPlus = MakeButton(detBox, "+", 28, 26, function() qty = qty + 1; if mob.refreshers.professions then mob.refreshers.professions() end end)
    btnPlus:SetPoint("LEFT", qtyTxt, "RIGHT", 6, 0)
    local btnCraft = MakeButton(detBox, Azaath.L("Criar", "Craft"), 140, 26, function()
        local pm = Azaath:GetModule("Professions")
        local st = pm and pm.GetMobileState and pm:GetMobileState()
        local rec = st and st.selectedRecipe and st.liveByName[st.selectedRecipe]
        if pm and pm.MobileCraft and rec then pm:MobileCraft(rec, qty) end
    end, true)
    btnCraft:SetPoint("BOTTOMRIGHT", -10, 10)

    local function Refresh()
        local pm = Azaath:GetModule("Professions")
        if not (pm and pm.GetMobileState) then return end
        local st = pm:GetMobileState()
        local profs = st.professions or {}

        local bx = 0
        for i = 1, max(#profBtns, #profs) do
            local p, b = profs[i], profBtns[i]
            if p then
                if not b then
                    b = MakePill(topBar, "", 96, 26, function(self)
                        pm:MobileSelectProf(self.prof); listScroll:Top(); Refresh()
                    end)
                    b.isMobileMed = true
                    b:HookScript("OnEnter", function(self) if pm.MobileAttachProf then pm:MobileAttachProf(self) end end)
                    profBtns[i] = b
                end
                b.prof = p; b.text:SetText(format("%s (%d)", p.name, p.rank or 0))
                local bw = max(72, floor((b.text:GetStringWidth() or 50) + 20))
                b:SetWidth(bw); b:ClearAllPoints(); b:SetPoint("LEFT", bx, 0)
                b:SetActive(st.activeProf == p.name); b:Show(); bx = bx + bw + 4
            elseif b then b:Hide() end
        end

        local list = {}
        for _, r in ipairs(st.liveRecipes or {}) do
            if not r.header then
                local okQ = (query == "" or (r.name or ""):lower():find(query, 1, true))
                local okA = (not onlyAvail or (r.numAvail or 0) > 0)
                if okQ and okA then list[#list + 1] = r end
            end
        end

        local y = 0
        for i, rec in ipairs(list) do
            local row = recRows[i]
            if not row then
                row = CreateFrame("Button", nil, listScroll.child)
                row:SetSize(listScroll.w, 32)
                if H and H.Skin then row.skin = H.Skin(row, "WideN", 0.36, "BACKGROUND", 1) end
                row.dot = row:CreateTexture(nil, "ARTWORK"); row.dot:SetSize(10, 10); row.dot:SetPoint("LEFT", 12, 0)
                if H and H.AtlasTex then H.AtlasTex(row.dot, "Diamond") else row.dot:SetTexture(media.blank) end
                row.name = MakeText(row, media.font, 11.5, c.cream, "LEFT", false)
                row.name:SetPoint("LEFT", row.dot, "RIGHT", 8, 0); row.name:SetPoint("RIGHT", -48, 0)
                row.cnt = MakeText(row, media.fontBold, 11, { 0.42, 0.90, 1.0 }, "RIGHT", false); row.cnt:SetPoint("RIGHT", -12, 0)
                row:SetScript("OnClick", function(self) qty = 1; pm:MobileSelectRecipe(self.rec); Refresh() end)
                recRows[i] = row
            end
            row.rec = rec; row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y)
            local dcCol = DIFF_COL[rec.diff] or DIFF_COL.trivial
            row.dot:SetVertexColor(dcCol[1], dcCol[2], dcCol[3])
            row.name:SetText(rec.name or "?")
            row.cnt:SetText((rec.numAvail or 0) > 0 and format("[%d]", rec.numAvail) or "")
            local isSel = (st.selectedRecipe == rec.name)
            if row.skin then row.skin:Apply(isSel and "WideA" or "WideN", true, not isSel) end
            row:Show(); y = y + 34
        end
        for i = #list + 1, #recRows do recRows[i]:Hide() end
        listScroll:Update(y)

        local sel = st.selectedRecipe and st.liveByName[st.selectedRecipe]
        if sel then
            if dMed then dMed:Show() end
            dIcon:SetTexture(sel.icon or 134400); dIcon:Show()
            dName:SetText(sel.name or "")
            dSub:SetText((st.activeMode == "cached") and Azaath.L("Clique na profissão acima para abrir", "Click a profession above to open") or format(Azaath.L("Disponível: %d", "Available: %d"), sel.numAvail or 0))
            dDesc:SetText(sel.desc or "")
            local ry = 74 + (dDesc:GetStringHeight() or 0) + 12
            reagHdr:ClearAllPoints(); reagHdr:SetPoint("TOPLEFT", 10, -ry); reagHdr:Show(); ry = ry + 20
            local rgs = sel.reagents or {}
            for i, rg in ipairs(rgs) do
                local rr = reagRows[i]
                if not rr then
                    rr = CreateFrame("Frame", nil, dc); rr:SetSize(detScroll.w - 20, 26)
                    rr.med = H and H.CircleIcon and H.CircleIcon(rr, 20, 26, "RingSmall") or nil
                    if rr.med then rr.med:SetPoint("LEFT", 0, 0); rr.ico = rr.med.icon
                    else rr.ico = rr:CreateTexture(nil, "ARTWORK"); rr.ico:SetSize(20, 20); rr.ico:SetPoint("LEFT", 0, 0) end
                    rr.name = MakeText(rr, media.font, 11.5, c.cream, "LEFT", false)
                    rr.name:SetPoint("LEFT", rr.med or rr.ico, "RIGHT", 8, 0); rr.name:SetPoint("RIGHT", -56, 0)
                    rr.cnt = MakeText(rr, media.fontBold, 11, c.cream, "RIGHT", false); rr.cnt:SetPoint("RIGHT", 0, 0)
                    reagRows[i] = rr
                end
                rr:ClearAllPoints(); rr:SetPoint("TOPLEFT", 10, -ry); rr.ico:SetTexture(rg.texture or 134400); rr.name:SetText(rg.name or "?")
                local have = rg.have or (_G.GetItemCount and GetItemCount(rg.link or rg.name) or 0)
                local need = (rg.count or 1) * qty
                rr.cnt:SetText(format("%d / %d", have or 0, need))
                if (have or 0) >= need then rr.cnt:SetTextColor(0.34, 0.88, 0.56) else rr.cnt:SetTextColor(0.95, 0.42, 0.36) end
                rr:Show(); ry = ry + 28
            end
            for i = #rgs + 1, #reagRows do reagRows[i]:Hide() end
            detScroll:Update(ry + 12)
            qty = max(1, min(qty, max(1, sel.numAvail or 1))); qtyTxt:SetText(tostring(qty))
            btnCraft:SetEnabledLook(st.activeMode ~= "cached" and (sel.numAvail or 0) > 0 and not InCombatLockdown())
        else
            if dMed then dMed:Hide() else dIcon:Hide() end
            dName:SetText(Azaath.L("Selecione uma receita", "Select a recipe")); dSub:SetText(""); dDesc:SetText(""); reagHdr:Hide()
            for _, rr in ipairs(reagRows) do rr:Hide() end
            qtyTxt:SetText("1"); btnCraft:SetEnabledLook(false)
        end
    end

    mob.refreshers.professions = Refresh
    mob.relocalizers[#mob.relocalizers + 1] = function()
        chkAvail.text:SetText(Azaath.L("Criáveis", "Craftable"))
        if search.ph then search.ph:SetText(Azaath.L("Buscar receita...", "Search recipe...")) end
        reagHdr:SetText(Azaath.L("MATERIAIS NECESSÁRIOS", "REQUIRED REAGENTS"))
        btnCraft.text:SetText(Azaath.L("Criar", "Craft"))
        Refresh()
    end
end
mob.builders.professions = BuildMobileProfessions

--------------------------------------------------------------------------------
-- 5. Drops (DropPanel + CardN/CardA + SlotBezel + DropCodexOuro)
--------------------------------------------------------------------------------
local QUAL_OPTS = {
    { 0, "Qualidade: Todas", "Quality: All" },
    { 2, "Incomum+",         "Uncommon+" },
    { 3, "Raro+",            "Rare+" },
    { 4, "Épico+",           "Epic+" },
}

local function BuildMobileDrops(page)
    local c, media = Azaath.colors, Azaath.media
    local H = DropsH()
    local query, origin, favOnly, zoneOnly, qIdx = "", 0, false, false, 1
    local selEntry
    local itemRows, srcRows = {}, {}

    local topBar = CreateFrame("Frame", nil, page); topBar:SetPoint("TOPLEFT", 0, 0); topBar:SetSize(CW, 30)
    local search = MakeSearchBox(topBar, 200, 24, Azaath.L("Buscar item ou local...", "Search item or zone..."), function(txt)
        query = txt or ""; if mob.refreshers.drops then mob.refreshers.drops() end
    end)
    search:SetPoint("LEFT", 0, 0)

    local fBtns = {}
    local fDefs = {
        { pt = "Todos",    en = "All",     fn = function() origin = 0; favOnly = false; zoneOnly = false end },
        { pt = "Zona",     en = "Zone",    fn = function() zoneOnly = not zoneOnly end },
        { pt = "Masmorra", en = "Dungeon", fn = function() origin = (origin == 2) and 0 or 2; favOnly = false end },
        { pt = "Craft",    en = "Craft",   fn = function() origin = (origin == 4) and 0 or 4; favOnly = false end },
        { pt = "Salvos",   en = "Saved",   fn = function() favOnly = not favOnly end },
    }
    local fx = 208
    for i, d in ipairs(fDefs) do
        local b = MakePill(topBar, Azaath.L(d.pt, d.en), 84, 24, function() d.fn(); if mob.refreshers.drops then mob.refreshers.drops() end end)
        b.loc = d; b:SetPoint("LEFT", fx, 0); fBtns[i] = b; fx = fx + 88
    end
    local qBtn = MakeButton(topBar, Azaath.IsPT() and QUAL_OPTS[1][2] or QUAL_OPTS[1][3], 136, 24, function(self)
        qIdx = (qIdx % #QUAL_OPTS) + 1
        local qo = QUAL_OPTS[qIdx]
        self.text:SetText(Azaath.IsPT() and qo[2] or qo[3])
        if mob.refreshers.drops then mob.refreshers.drops() end
    end)
    qBtn:SetPoint("RIGHT", 0, 0)

    local listW = 456
    local detW = CW - listW - 10
    local listBox = MakePanel(page, listW, CH - 38, "DropPanel", 0.44, 0.88); listBox:SetPoint("TOPLEFT", 0, -38)
    local listScroll = MakeScroll(listBox, listW - 16, CH - 54, 48); listScroll.holder:SetPoint("TOPLEFT", 8, -8)

    local detBox = MakePanel(page, detW, CH - 38, "DropPanel", 0.44, 0.90); detBox:SetPoint("TOPRIGHT", 0, -38)
    AttachCodexCrown(detBox, detW)

    local detHdr = CreateFrame("Button", nil, detBox)
    detHdr:SetPoint("TOPLEFT", 12, -12); detHdr:SetSize(detW - 24, 54)
    local dMed = H and H.CircleIcon and H.CircleIcon(detHdr, 42, 54, "bezel", true) or nil
    if dMed then dMed:SetPoint("LEFT", 0, 0) end
    local dIcon = (dMed and dMed.icon) or detHdr:CreateTexture(nil, "ARTWORK")
    if not dMed then dIcon:SetSize(42, 42); dIcon:SetPoint("LEFT", 0, 0) end
    local dName = MakeText(detHdr, media.fontCinzel or media.fontTitleB, 14, c.cream, "LEFT", true)
    dName:SetPoint("TOPLEFT", dMed or dIcon, "TOPRIGHT", 10, -4); dName:SetWidth(detW - 92)
    local dSub = MakeText(detHdr, media.font, 11, { 0.62, 0.78, 0.92 }, "LEFT", false)
    dSub:SetPoint("TOPLEFT", dName, "BOTTOMLEFT", 0, -3)
    detHdr:SetScript("OnEnter", function(self)
        local sd = Azaath:GetModule("SheetDrops")
        if selEntry and sd and sd.ShowItemTooltip then sd.ShowItemTooltip(self, selEntry) end
    end)
    detHdr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    detHdr:SetScript("OnClick", function()
        local sd = Azaath:GetModule("SheetDrops")
        if selEntry and sd and sd.LinkItemToChat then sd.LinkItemToChat(selEntry.id) end
    end)

    local srcHdr = MakeText(detBox, media.fontTitleB, 11, c.gold, "LEFT", false)
    srcHdr:SetPoint("TOPLEFT", 14, -74); srcHdr:SetText(Azaath.L("FONTES DE OBTENÇÃO", "DROP SOURCES"))
    local srcScroll = MakeScroll(detBox, detW - 22, CH - 140, 40); srcScroll.holder:SetPoint("TOPLEFT", 11, -94)

    local function Refresh()
        local idrops = Azaath:GetModule("ItemDrops")
        local sd = Azaath:GetModule("SheetDrops")
        if not idrops then return end

        fBtns[1]:SetActive(origin == 0 and not favOnly and not zoneOnly)
        fBtns[2]:SetActive(zoneOnly); fBtns[3]:SetActive(origin == 2); fBtns[4]:SetActive(origin == 4); fBtns[5]:SetActive(favOnly)

        local mapID = 0
        if zoneOnly and _G.C_Map and _G.C_Map.GetBestMapForUnit then
            local ok, m = pcall(_G.C_Map.GetBestMapForUnit, "player")
            if ok and m then mapID = m end
        end

        local list = idrops:Query({
            mapID = mapID, query = query, favOnly = favOnly,
            origin = origin, minQuality = QUAL_OPTS[qIdx][1], limit = 70,
        }) or {}
        if not selEntry and list[1] then selEntry = list[1].entry end

        local qcTbl = sd and sd.QUALITY_COLORS or {}
        local y = 0
        for i, res in ipairs(list) do
            local e = res.entry
            local meta = (sd and sd.GetItemMeta) and sd.GetItemMeta(e.id, e.quality) or {}
            local r = itemRows[i]
            if not r then
                r = CreateFrame("Button", nil, listScroll.child)
                r:SetSize(listScroll.w, 48)
                if H and H.Skin then r.skin = H.Skin(r, "CardN", 0.34, "BACKGROUND", 1) end
                r.med = H and H.CircleIcon and H.CircleIcon(r, 30, 38, "bezel") or nil
                if r.med then r.med:SetPoint("LEFT", 10, 0); r.ico = r.med.icon
                else r.ico = r:CreateTexture(nil, "ARTWORK"); r.ico:SetSize(30, 30); r.ico:SetPoint("LEFT", 10, 0) end
                r.name = MakeText(r, media.fontBold, 12, c.cream, "LEFT", false)
                r.name:SetPoint("TOPLEFT", r.med or r.ico, "TOPRIGHT", 8, -4); r.name:SetWidth(listScroll.w - 88)
                r.sub = MakeText(r, media.font, 10.5, c.dim, "LEFT", false)
                r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
                r.fav = CreateFrame("Button", nil, r); r.fav:SetSize(22, 22); r.fav:SetPoint("RIGHT", -10, 0)
                r.favTex = r.fav:CreateTexture(nil, "ARTWORK"); r.favTex:SetSize(15, 15); r.favTex:SetPoint("CENTER")
                if H and H.AtlasTex then H.AtlasTex(r.favTex, "StarGold") else r.favTex:SetTexture(MEDIA_ROOT .. "Star") end
                r.fav:SetScript("OnClick", function(self)
                    local id = self:GetParent().itemID
                    if id then idrops:ToggleFavorite(id); Refresh() end
                end)
                r:SetScript("OnClick", function(self) selEntry = self.entry; Refresh() end)
                r:SetScript("OnEnter", function(self)
                    if self.entry and sd and sd.ShowItemTooltip then sd.ShowItemTooltip(self, self.entry) end
                end)
                r:SetScript("OnLeave", function() GameTooltip:Hide() end)
                itemRows[i] = r
            end
            r.entry, r.itemID = e, e.id; r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
            r.ico:SetTexture(meta.icon or 134400)
            local qc = qcTbl[meta.quality or e.quality] or c.cream
            r.name:SetTextColor(qc[1], qc[2], qc[3])
            r.name:SetText((sd and sd.ItemName and sd.ItemName(e, meta)) or idrops:DisplayName(e) or ("Item #" .. e.id))
            r.sub:SetText(format(Azaath.L("iLvl %d  ·  %d fonte(s)", "iLvl %d  ·  %d source(s)"), meta.iLvl or e.iLvl or 0, #(e.list or {})))
            local fav = idrops:IsFavorite(e.id)
            r.favTex:SetVertexColor(fav and 1 or 0.45, fav and 0.85 or 0.50, fav and 0.35 or 0.58, fav and 1 or 0.35)
            local isSel = (selEntry == e)
            if r.skin then r.skin:Apply(isSel and "CardA" or "CardN", true, not isSel) end
            r:Show(); y = y + 50
        end
        for i = #list + 1, #itemRows do itemRows[i]:Hide() end
        listScroll:Update(y)

        if selEntry then
            local meta = (sd and sd.GetItemMeta) and sd.GetItemMeta(selEntry.id, selEntry.quality) or {}
            local qc = qcTbl[meta.quality or selEntry.quality] or c.cream
            if dMed then dMed:Show() end
            dIcon:SetTexture(meta.icon or 134400)
            dName:SetTextColor(qc[1], qc[2], qc[3])
            dName:SetText((sd and sd.ItemName and sd.ItemName(selEntry, meta)) or idrops:DisplayName(selEntry) or "")
            dSub:SetText(format(Azaath.L("iLvl %d  ·  Clique no cabeçalho para linkar", "iLvl %d  ·  Click header to link in chat"), meta.iLvl or selEntry.iLvl or 0))
            local srcs = selEntry.list or {}
            local sy = 0
            for i, s in ipairs(srcs) do
                local sr = srcRows[i]
                if not sr then
                    sr = CreateFrame("Frame", nil, srcScroll.child); sr:SetSize(srcScroll.w, 46)
                    if H and H.Skin then sr.skin = H.Skin(sr, "WideN", 0.42, "BACKGROUND", 1) end
                    sr.med = H and H.CircleIcon and H.CircleIcon(sr, 22, 28, "RingSmall") or nil
                    if sr.med then sr.med:SetPoint("LEFT", 10, 0); sr.ico = sr.med.icon
                    else sr.ico = sr:CreateTexture(nil, "ARTWORK"); sr.ico:SetSize(22, 22); sr.ico:SetPoint("LEFT", 10, 0) end
                    sr.name = MakeText(sr, media.fontBold, 11.5, c.cream, "LEFT", false)
                    sr.name:SetPoint("TOPLEFT", sr.med or sr.ico, "TOPRIGHT", 8, -4); sr.name:SetWidth(srcScroll.w - 135)
                    sr.loc = MakeText(sr, media.font, 10, { 0.55, 0.82, 0.96 }, "LEFT", false)
                    sr.loc:SetPoint("TOPLEFT", sr.name, "BOTTOMLEFT", 0, -2); sr.loc:SetWidth(srcScroll.w - 135)
                    sr.pct = MakeText(sr, media.fontBold, 11, c.gold, "RIGHT", false); sr.pct:SetPoint("TOPRIGHT", -10, -6)
                    sr.btn = MakeButton(sr, Azaath.L("Chefe", "Boss"), 66, 20, function(self)
                        local dg = Azaath:GetModule("SheetDungeons")
                        if self.src and self.src.key and dg and dg:HasBoss(self.src.key) then
                            U.MobileSelectTab("dungeons")
                            if mob.selectDungeonBoss then mob.selectDungeonBoss(self.src.key) end
                        end
                    end)
                    sr.btn:SetPoint("BOTTOMRIGHT", -8, 5)
                    srcRows[i] = sr
                end
                sr:ClearAllPoints(); sr:SetPoint("TOPLEFT", 0, -sy)
                if H and H.SkillIconTex then
                    H.SkillIconTex(sr.ico, s.kind == "craft" and "hammer" or (s.kind == "quest" and "book" or "star"))
                end
                sr.name:SetText(s.name or "?")
                local place = (s.kind == "craft" and (s.sub or Azaath.L("Profissão", "Profession"))) or (s.vendor and Azaath.L("Vendedor", "Vendor"))
                    or (s.map and s.map > 0 and sd and sd.MapName and format("%s (%.1f, %.1f)", sd.MapName(s.map), s.x or 0, s.y or 0))
                    or (sd and sd.SourcePlace and sd.SourcePlace(s)) or Azaath.L("Masmorra / Mundo", "Dungeon / World")
                sr.loc:SetText(place)
                sr.pct:SetText(s.kind == "craft" and "100%" or (s.chance and s.chance > 0 and format("%.1f%%", s.chance) or "?"))
                local dg = Azaath:GetModule("SheetDungeons")
                sr.btn.src = s
                sr.btn:SetShown(not s.vendor and s.key and dg and dg:HasBoss(s.key) or false)
                sr:Show(); sy = sy + 48
            end
            for i = #srcs + 1, #srcRows do srcRows[i]:Hide() end
            srcScroll:Update(sy)
        else
            if dMed then dMed:Hide() else dIcon:Hide() end
            dName:SetText(Azaath.L("Selecione um item", "Select an item")); dSub:SetText("")
            for _, sr in ipairs(srcRows) do sr:Hide() end
            srcScroll:Update(0)
        end
    end

    mob.refreshers.drops = Refresh
    mob.relocalizers[#mob.relocalizers + 1] = function()
        if search.ph then search.ph:SetText(Azaath.L("Buscar item ou local...", "Search item or zone...")) end
        for _, b in ipairs(fBtns) do b.text:SetText(Azaath.L(b.loc.pt, b.loc.en)) end
        local qo = QUAL_OPTS[qIdx]
        qBtn.text:SetText(Azaath.IsPT() and qo[2] or qo[3])
        srcHdr:SetText(Azaath.L("FONTES DE OBTENÇÃO", "DROP SOURCES"))
        for _, sr in ipairs(srcRows) do if sr.btn then sr.btn.text:SetText(Azaath.L("Chefe", "Boss")) end end
        Refresh()
    end
end
mob.builders.drops = BuildMobileDrops

--------------------------------------------------------------------------------
-- 6. Masmorras (3 Colunas DropPanel + Arte da Masmorra + Saques/Missões)
--------------------------------------------------------------------------------
local function BuildMobileDungeons(page)
    local c, media = Azaath.colors, Azaath.media
    local H = DropsH()
    local selDungeon, selBoss, mode = nil, nil, "loot"
    local dRows, bRows, lRows = {}, {}, {}

    local topBar = CreateFrame("Frame", nil, page); topBar:SetPoint("TOPLEFT", 0, 0); topBar:SetSize(CW, 30)
    local function SetFilter(flt)
        local dg = Azaath:GetModule("SheetDungeons")
        local dd = dg and dg.GetMobileData and dg:GetMobileData()
        if dd then dd.SetFilter(flt); selDungeon, selBoss = nil, nil; if mob.refreshers.dungeons then mob.refreshers.dungeons() end end
    end
    local fAll = MakePill(topBar, Azaath.L("Todas", "All"), 76, 24, function() SetFilter("all") end)
    local fDung = MakePill(topBar, Azaath.L("Masmorras", "Dungeons"), 92, 24, function() SetFilter("dungeon") end)
    local fRaid = MakePill(topBar, Azaath.L("Raides", "Raids"), 76, 24, function() SetFilter("raid") end)
    fAll:SetPoint("LEFT", 0, 0); fDung:SetPoint("LEFT", fAll, "RIGHT", 4, 0); fRaid:SetPoint("LEFT", fDung, "RIGHT", 4, 0)

    local search = MakeSearchBox(topBar, 220, 24, Azaath.L("Buscar masmorra ou chefe...", "Search dungeon or boss..."), function(txt)
        local dg = Azaath:GetModule("SheetDungeons")
        local dd = dg and dg.GetMobileData and dg:GetMobileData()
        if dd then dd.SetQuery(txt or "") end
        if mob.refreshers.dungeons then mob.refreshers.dungeons() end
    end)
    search:SetPoint("RIGHT", 0, 0)

    local col1 = MakePanel(page, 256, CH - 38, "DropPanel", 0.42, 0.88); col1:SetPoint("TOPLEFT", 0, -38)
    local col2 = MakePanel(page, 232, CH - 38, "DropPanel", 0.42, 0.88); col2:SetPoint("TOPLEFT", 264, -38)
    local col3 = MakePanel(page, CW - 504, CH - 38, "DropPanel", 0.42, 0.90); col3:SetPoint("TOPRIGHT", 0, -38)

    local mLoot = MakePill(col3, Azaath.L("Saques", "Loot"), 104, 24, function() mode = "loot"; if mob.refreshers.dungeons then mob.refreshers.dungeons() end end)
    local mQuest = MakePill(col3, Azaath.L("Missões", "Quests"), 104, 24, function() mode = "quests"; if mob.refreshers.dungeons then mob.refreshers.dungeons() end end)
    mLoot:SetPoint("TOPLEFT", 10, -10); mQuest:SetPoint("LEFT", mLoot, "RIGHT", 6, 0)

    local s1 = MakeScroll(col1, 240, CH - 54, 44); s1.holder:SetPoint("TOPLEFT", 8, -8)
    local s2 = MakeScroll(col2, 216, CH - 54, 36); s2.holder:SetPoint("TOPLEFT", 8, -8)
    local s3 = MakeScroll(col3, CW - 520, CH - 88, 42); s3.holder:SetPoint("TOPLEFT", 8, -40)

    local function Refresh()
        local dg = Azaath:GetModule("SheetDungeons")
        local sd = Azaath:GetModule("SheetDrops")
        if not (dg and dg.GetMobileData) then return end
        local dd = dg:GetMobileData()
        local flt = dd.GetFilter()
        fAll:SetActive(flt == "all"); fDung:SetActive(flt == "dungeon"); fRaid:SetActive(flt == "raid")
        mLoot:SetActive(mode == "loot"); mQuest:SetActive(mode == "quests")

        local dList = dd.Filtered() or {}
        local foundD = false
        for _, d in ipairs(dList) do if d == selDungeon then foundD = true break end end
        if not foundD then selDungeon = dList[1]; selBoss = nil end
        if selDungeon and not selBoss then selBoss = selDungeon.bosses and selDungeon.bosses[1] end

        local y1 = 0
        for i, d in ipairs(dList) do
            local r = dRows[i]
            if not r then
                r = CreateFrame("Button", nil, s1.child); r:SetSize(s1.w, 44)
                r.art = r:CreateTexture(nil, "BACKGROUND", nil, 0)
                r.art:SetPoint("TOPLEFT", 4, -4); r.art:SetPoint("BOTTOMRIGHT", -4, 4)
                if H and H.Skin then r.skin = H.Skin(r, "WideN", 0.36, "BORDER", 1) end
                r.name = MakeText(r, media.fontBold, 11.5, c.cream, "LEFT", false)
                r.name:SetPoint("TOPLEFT", 10, -7); r.name:SetWidth(s1.w - 18)
                r.sub = MakeText(r, media.font, 10, { 0.72, 0.80, 0.88 }, "LEFT", false)
                r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.sub:SetWidth(s1.w - 18)
                r:SetScript("OnClick", function(self)
                    selDungeon = self.d; selBoss = self.d and self.d.bosses and self.d.bosses[1]
                    s2:Top(); s3:Top(); Refresh()
                end)
                dRows[i] = r
            end
            r.d = d; r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y1)
            if d.artFid then
                r.art:SetTexture(d.artFid); r.art:SetTexCoord(0.05, 0.65, 0.15, 0.65); r.art:SetAlpha(0.42); r.art:Show()
            else r.art:Hide() end
            r.name:SetText(dd.DName(d))
            r.sub:SetText(format(Azaath.L("Nv %s  ·  %s", "Lv %s  ·  %s"), d.level or "?", dd.DLoc(d)))
            local isSel = (selDungeon == d)
            if r.skin then r.skin:Apply(isSel and "WideA" or "WideN", true, not isSel) end
            r:Show(); y1 = y1 + 46
        end
        for i = #dList + 1, #dRows do dRows[i]:Hide() end
        s1:Update(y1)

        local bosses = (selDungeon and selDungeon.bosses) or {}
        local y2 = 0
        for i, b in ipairs(bosses) do
            local r = bRows[i]
            if not r then
                r = CreateFrame("Button", nil, s2.child); r:SetSize(s2.w, 34)
                if H and H.Skin then r.skin = H.Skin(r, "WideN", 0.34, "BACKGROUND", 1) end
                r.name = MakeText(r, media.font, 11.5, c.cream, "LEFT", false)
                r.name:SetPoint("LEFT", 10, 0); r.name:SetPoint("RIGHT", -32, 0)
                r.cnt = MakeText(r, media.fontBold, 10.5, { 0.42, 0.90, 1.0 }, "RIGHT", false); r.cnt:SetPoint("RIGHT", -10, 0)
                r:SetScript("OnClick", function(self) selBoss = self.b; mode = "loot"; s3:Top(); Refresh() end)
                bRows[i] = r
            end
            r.b = b; r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y2)
            r.name:SetText(dd.BName(b)); r.cnt:SetText(tostring(#(b.items or {})))
            local isSel = (selBoss == b)
            if r.skin then r.skin:Apply(isSel and "WideA" or "WideN", true, not isSel) end
            r:Show(); y2 = y2 + 36
        end
        for i = #bosses + 1, #bRows do bRows[i]:Hide() end
        s2:Update(y2)

        local y3, qcTbl = 0, (sd and sd.QUALITY_COLORS or {})
        local function BindCol3Row(r)
            r:SetScript("OnEnter", function(self)
                if self.itemID then
                    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                    pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.itemID); GameTooltip:Show()
                elseif self.qTitle then
                    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(self.qTitle, 1, 0.85, 0.35)
                    if self.qObj then GameTooltip:AddLine(self.qObj, 0.9, 0.9, 0.9, true) end
                    if self.qNpc then GameTooltip:AddLine("NPC: " .. self.qNpc, 0.45, 0.85, 1.0, true) end
                    GameTooltip:Show()
                end
            end)
            r:SetScript("OnLeave", function() GameTooltip:Hide() end)
            r:SetScript("OnClick", function(self)
                if self.itemID and sd and sd.LinkItemToChat then sd.LinkItemToChat(self.itemID) end
            end)
        end
        if mode == "loot" then
            local items = (selBoss and selBoss.items) or {}
            for i, it in ipairs(items) do
                local meta = (sd and sd.GetItemMeta) and sd.GetItemMeta(it.id) or {}
                local r = lRows[i]
                if not r then
                    r = CreateFrame("Button", nil, s3.child); r:SetSize(s3.w, 42)
                    if H and H.Skin then r.skin = H.Skin(r, "CardN", 0.32, "BACKGROUND", 1) end
                    r.med = H and H.CircleIcon and H.CircleIcon(r, 26, 34, "bezel") or nil
                    if r.med then r.med:SetPoint("LEFT", 8, 0); r.ico = r.med.icon
                    else r.ico = r:CreateTexture(nil, "ARTWORK"); r.ico:SetSize(26, 26); r.ico:SetPoint("LEFT", 8, 0) end
                    r.name = MakeText(r, media.fontBold, 11.5, c.cream, "LEFT", false)
                    r.name:SetPoint("TOPLEFT", r.med or r.ico, "TOPRIGHT", 8, -3); r.name:SetWidth(s3.w - 100)
                    r.sub = MakeText(r, media.font, 10, c.dim, "LEFT", false)
                    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1)
                    r.pct = MakeText(r, media.fontBold, 11, { 0.42, 0.90, 1.0 }, "RIGHT", false); r.pct:SetPoint("RIGHT", -10, 0)
                    BindCol3Row(r)
                    lRows[i] = r
                end
                r.itemID = it.id; r.qTitle = nil; r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y3)
                if r.med then r.med:Show() end
                r.ico:ClearAllPoints()
                if r.med then r.ico:SetSize(26, 26); r.ico:SetPoint("CENTER") else r.ico:SetSize(26, 26); r.ico:SetPoint("LEFT", 8, 0) end
                r.ico:SetTexture(meta.icon or 134400)
                local qc = qcTbl[meta.quality] or c.cream
                r.name:SetTextColor(qc[1], qc[2], qc[3]); r.name:SetText(meta.name or ("Item #" .. it.id))
                r.sub:SetText(meta.equipLoc and _G[meta.equipLoc] or (meta.subType or ""))
                r.pct:SetText(it.pct and it.pct > 0 and format("%.1f%%", it.pct) or "?")
                r:Show(); y3 = y3 + 44
            end
            for i = #items + 1, #lRows do lRows[i]:Hide() end
        else
            local qList = dd.DungeonQuests(selDungeon) or {}
            local pt = Azaath.IsPT()
            for i, v in ipairs(qList) do
                local r = lRows[i]
                if not r then
                    r = CreateFrame("Button", nil, s3.child); r:SetSize(s3.w, 42)
                    if H and H.Skin then r.skin = H.Skin(r, "CardN", 0.32, "BACKGROUND", 1) end
                    r.med = H and H.CircleIcon and H.CircleIcon(r, 26, 34, "bezel") or nil
                    if r.med then r.med:SetPoint("LEFT", 8, 0); r.ico = r.med.icon
                    else r.ico = r:CreateTexture(nil, "ARTWORK"); r.ico:SetSize(20, 20); r.ico:SetPoint("LEFT", 12, 0) end
                    r.name = MakeText(r, media.fontBold, 11.5, c.cream, "LEFT", false)
                    r.name:SetPoint("TOPLEFT", r.med or r.ico, "TOPRIGHT", 8, -3); r.name:SetWidth(s3.w - 118)
                    r.sub = MakeText(r, media.font, 10, c.dim, "LEFT", false)
                    r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1); r.sub:SetWidth(s3.w - 118)
                    r.pct = MakeText(r, media.fontBold, 10, c.gold, "RIGHT", false); r.pct:SetPoint("RIGHT", -10, 0)
                    BindCol3Row(r)
                    lRows[i] = r
                end
                r.itemID = nil; r.qTitle = dd.QTitle(v.cur, pt); r.qObj = dd.QObjective(v.cur, pt); r.qNpc = dd.QNpc(v.cur, pt)
                if r.med then r.med:Show() end
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y3)
                local stInfo = dd.QSTATE[v.state] or { "?", c.cream, 3, 134400 }
                r.ico:SetTexture(stInfo[4] or 134400); r.ico:Show()
                r.name:SetTextColor(c.cream[1], c.cream[2], c.cream[3]); r.name:SetText(r.qTitle)
                r.sub:SetText(r.qNpc or r.qObj or "")
                r.pct:SetTextColor(stInfo[2][1], stInfo[2][2], stInfo[2][3])
                r.pct:SetText(v.state == "low" and format(stInfo[1], v.cur.minLevel or 0) or stInfo[1])
                r:Show(); y3 = y3 + 44
            end
            for i = #qList + 1, #lRows do lRows[i]:Hide() end
        end
        s3:Update(y3)
    end

    mob.selectDungeonBoss = function(bossKey)
        local dg = Azaath:GetModule("SheetDungeons")
        local dd = dg and dg.GetMobileData and dg:GetMobileData()
        if not dd then return end
        dd.SetFilter("all"); dd.SetQuery("")
        for _, d in ipairs(dd.Filtered() or {}) do
            for _, b in ipairs(d.bosses or {}) do
                if b.key == bossKey then selDungeon, selBoss, mode = d, b, "loot"; Refresh(); return end
            end
        end
    end
    mob.refreshers.dungeons = Refresh
    mob.relocalizers[#mob.relocalizers + 1] = function()
        fAll.text:SetText(Azaath.L("Todas", "All"))
        fDung.text:SetText(Azaath.L("Masmorras", "Dungeons"))
        fRaid.text:SetText(Azaath.L("Raides", "Raids"))
        if search.ph then search.ph:SetText(Azaath.L("Buscar masmorra ou chefe...", "Search dungeon or boss...")) end
        mLoot.text:SetText(Azaath.L("Saques", "Loot"))
        mQuest.text:SetText(Azaath.L("Missões", "Quests"))
        Refresh()
    end
end
mob.builders.dungeons = BuildMobileDungeons
