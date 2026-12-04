--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Talents/Panel.lua
    Crisol de talentos: painel do talento, botões Purificar/Selar e seleção.
    Símbolos comuns vêm de Azaath.TalentsUI (Modules/Talents/Core.lua).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.TalentsUI
local _G, format, ipairs, max, min = _G, string.format, ipairs, math.max, math.min
local pairs, pcall, random, sin = pairs, pcall, math.random, math.sin
local tostring, tsort, wipe = tostring, table.sort, wipe
local AURA_TEX, AZ_BRIGHT, At, CORE_X = U.AURA_TEX, U.AZ_BRIGHT, U.At, U.CORE_X
local CORE_Y, CREAM, CYAN, CanRemovePoint = U.CORE_Y, U.CREAM, U.CYAN, U.CanRemovePoint
local CircleMask, DESC_COL, DescFor, EMBLEM_X = U.CircleMask, U.DESC_COL, U.DescFor, U.EMBLEM_X
local EMBLEM_Y, EmitBurst, FitText, GOLD = U.EMBLEM_Y, U.EmitBurst, U.FitText, U.GOLD
local LOCK_COL, M, MEDIA, NodeState = U.LOCK_COL, U.M, U.MEDIA, U.NodeState
local PANEL_X, PURGE_RED, PlayCue, Plural = U.PANEL_X, U.PURGE_RED, U.PlayCue, U.Plural
local TAL, TREE_COLORS, Tex, Text = U.TAL, U.TREE_COLORS, U.Tex, U.Text
local Tracked, Upper, WHITE, WHITE8 = U.Tracked, U.Upper, U.WHITE, U.WHITE8
local anim, applyQueue, bottom, nodeButtons = U.anim, U.applyQueue, U.bottom, U.nodeButtons
local pending, right, top = U.pending, U.right, U.top

--------------------------------------------------------------------------------
-- Painel do talento (direita)
--------------------------------------------------------------------------------
-- Aura viva (a mesma dos medalhões): duas camadas de halo de borda irregular
-- girando em sentidos opostos, respirando em tamanho, cada uma com fase própria.
--------------------------------------------------------------------------------
local function LiveAura(parent, layer, sub, w, h, col)
    local A = { w = w, h = h or w, ph = random() * 6.283, sp = 0.75 + random() * 0.5, strength = 0 }
    A.t1 = Tex(parent, layer, AURA_TEX, "ADD", sub)
    A.t2 = Tex(parent, layer, AURA_TEX, "ADD", sub)
    function A:SetColor(c)
        self.t1:SetVertexColor(c[1], c[2], c[3], 1)
        self.t2:SetVertexColor(0.55 + c[1] * 0.45, 0.55 + c[2] * 0.45, 0.55 + c[3] * 0.45, 1)
    end
    function A:Place(rel, x, y)
        At(self.t1, rel, x, y); At(self.t2, rel, x, y)
    end
    function A:Center(frame)
        self.t1:SetPoint("CENTER", frame, "CENTER"); self.t2:SetPoint("CENTER", frame, "CENTER")
    end
    -- e = intensidade (0 apaga); chamado a cada quadro
    function A:Tick(t, e)
        if e <= 0.01 then self.t1:SetAlpha(0); self.t2:SetAlpha(0); return end
        local s, ph = t * self.sp, self.ph
        local breath = 0.5 + 0.5 * sin(s * 1.9 + ph)
        local flick = 0.5 + 0.5 * sin(s * 4.7 + ph * 1.7) * sin(s * 2.3 + ph * 0.6)
        self.t1:SetSize(self.w * (0.90 + 0.12 * breath), self.h * (0.90 + 0.12 * breath))
        self.t2:SetSize(self.w * (1.05 + 0.18 * flick), self.h * (1.05 + 0.18 * flick))
        if self.t1.SetRotation and self.w == self.h then
            self.t1:SetRotation(s * 0.45 + ph)
            self.t2:SetRotation(-s * 0.30 + ph * 2)
        end
        self.t1:SetAlpha(min(1, e * (0.50 + 0.40 * breath)))
        self.t2:SetAlpha(min(1, e * (0.18 + 0.30 * flick)))
    end
    A:SetColor(col)
    A:Tick(0, 0)
    return A
end

-- Acendimento de botão: aura viva achatada atrás do texto, sem linhas nem
-- caixas (os filetes antigos cortavam o texto). SetAlpha/GetAlpha guardam a
-- intensidade; o pulso é dado pelo relógio do módulo.
local buttonLights = {}
local function ButtonLight(btn, w, h, col)
    local A = LiveAura(btn, "BACKGROUND", 1, w * 0.92, h * 1.15, col)
    A.Center(A, btn)
    A.a = 0
    function A:SetAlpha(a) self.a = a end
    function A:GetAlpha() return self.a end
    buttonLights[#buttonLights + 1] = A
    return A
end

-- Texto de botão: Cinzel sem o espaçamento largo, sombra macia logo abaixo
local function ButtonText(parent, size, col)
    local fs = Text(parent, Azaath.media.fontCinzel or Azaath.media.fontTitleB, size, col, "CENTER")
    fs:SetShadowOffset(0, -1)
    fs:SetShadowColor(0, 0, 0, 0.95)
    fs:SetPoint("CENTER", parent, "CENTER", 0, 0)
    return fs
end

--------------------------------------------------------------------------------
-- Card do talento (painel da direita)
--------------------------------------------------------------------------------
-- A arte fixa (coroa, corpo, molduras) vem de Media/Talents/TalentBG.tga; textos,
-- emblema, graus e botão são desenhados aqui, nas coordenadas do card: 300x577 a
-- partir de (1040,123) na arte do Crisol. Descrição longa = emblema menor, para o
-- texto continuar no mesmo tamanho — a leitura vem antes do enfeite.
local CS = 300 / 540
local CARD_X, CARD_Y = 1040, 123
local CARD_W, CARD_TEX_V = 300, 985 / 1024
local CARD_CX = CARD_X + CARD_W / 2
local META_X = 124
local HERO_TOP, HERO_FLOOR = 177, 73
local EFF_X, EFF_W = 29, 258
local REQ_X, REQ_W = 30, 252
local REQ_PANEL_X, REQ_PANEL_W = 20, 271
local HINT_Y = 458
local BTN_X, BTN_Y, BTN_W, BTN_H = 16, 472, 268, 44
local SUB_BTN_Y, SUB_BTN_W, SUB_BTN_H = 533, 130, 28
local ICON_MAX = 52
local ICON_STEPS = { 1.0, 0.93, 0.86, 0.79, 0.72, 0.66 }
local BODY_SIZE, BODY_MIN = 14, 11.5
local LAB_H, RULE_H, REQ_GAP = 13, 19, 8
local MAX_RANK_PIPS = 5

-- paleta do card
local PLAQUE_COL = { 0.90, 0.81, 0.60 }
local NAME_COL   = { 0.95, 0.97, 0.99 }
local MUTED_COL  = { 0.60, 0.68, 0.76 }
local GOLD_TXT   = { 1.00, 0.85, 0.61 }
local CYAN_TXT   = { 0.55, 0.91, 1.00 }
local RED_TXT    = { 1.00, 0.62, 0.56 }
local REQ_COL    = { 1.00, 0.82, 0.76 }
local BTN_TXT    = { 0.92, 0.99, 1.00 }
local TONE = { cyan = CYAN_TXT, gold = GOLD_TXT, red = RED_TXT, off = MUTED_COL }

local BG_TEX, GLOW_TEX = TAL .. "TalentBG", TAL .. "TalentArtIcons"
local BTN_TEX, PIP_TEX = TAL .. "TalentBtn", TAL .. "TalentPips"
local RING_TEX, RUNE_TEX = TAL .. "TalentEmbRing", TAL .. "TalentEmbRunes"
local FLANK_TEX, RULE_TEX, BAR_TEX = TAL .. "TalentFlank", TAL .. "TalentRule", TAL .. "TalentBar"
local BTN_UV = {
    cyan = { 0, 90 / 512 }, gold = { 128 / 512, 218 / 512 }, off = { 256 / 512, 346 / 512 },
    red = { 0, 248 / 512, 384 / 512, 440 / 512 },
    blue = { 256 / 512, 504 / 512, 384 / 512, 440 / 512 },
}

-- posiciona no espaço do card (x da esquerda, y do topo, em pixels da arte)
local function Put(f, x, y, point)
    f:ClearAllPoints()
    f:SetPoint(point or "LEFT", U.rightF, "TOPLEFT", CARD_X + x, -(CARD_Y + y))
end

local function BuildRight()
    U.rightF = CreateFrame("Frame", nil, U.art)
    U.rightF:SetAllPoints(U.art)
    U.rightF:SetFrameLevel(U.art:GetFrameLevel() + 5)

    local fontCinzel = Azaath.media.fontCinzel or Azaath.media.fontTitleB
    local fontTitle = Azaath.media.fontTitleB or fontCinzel
    local fontBody = Azaath.media.fontCardR or Azaath.media.fontCard or Azaath.media.font
    local blocks = {}
    local function Block(r) blocks[#blocks + 1] = r; return r end

    -- arte do card e o brilho das runas da coroa (pulsa)
    right.card = Block(Tex(U.rightF, "BACKGROUND", BG_TEX, "BLEND", 1))
    right.card:SetSize(CARD_W, 577)
    right.card:SetTexCoord(0, 1, 0, CARD_TEX_V)
    At(right.card, U.rightF, CARD_X, CARD_Y, "TOPLEFT")
    right.cardGlow = Block(Tex(U.rightF, "BORDER", GLOW_TEX, "ADD", 1))
    right.cardGlow:SetSize(CARD_W, 577)
    right.cardGlow:SetTexCoord(0, 1, 0, CARD_TEX_V)
    At(right.cardGlow, U.rightF, CARD_X, CARD_Y, "TOPLEFT")

    -- placa (senda · círculo) e estado, com filetes que seguem a largura do texto
    right.kind = Block(Text(U.rightF, fontCinzel, 9.5, PLAQUE_COL, "CENTER"))
    right.state = Block(Text(U.rightF, fontCinzel, 8.6, CYAN_TXT, "CENTER"))
    right.flank = {}
    for i = 1, 4 do
        local t = Block(Tex(U.rightF, "OVERLAY", FLANK_TEX, "BLEND", 2))
        t:SetVertexColor(0.88, 0.80, 0.60, 1)
        right.flank[i] = t
    end

    -- nome
    right.name = Block(Text(U.rightF, fontTitle, 19, NAME_COL, "CENTER"))
    right.name:SetWidth(272)
    right.name:SetWordWrap(false)

    -- emblema: raios, brilho, aro, runas e o ícone do talento
    right.iconHolder = CreateFrame("Frame", nil, U.rightF)
    right.iconHolder:SetSize(98, 98)
    At(right.iconHolder, U.rightF, CARD_X + 63, CARD_Y + 226)
    right.rays = Tex(right.iconHolder, "BACKGROUND", MEDIA .. "Rays", "ADD", 1)
    right.rays:SetPoint("CENTER")
    right.rays:SetSize(196, 196)
    right.glow = Tex(right.iconHolder, "BACKGROUND", MEDIA .. "Glow", "ADD", 2)
    right.glow:SetPoint("CENTER")
    right.glow:SetSize(168, 168)
    right.ring = Tex(right.iconHolder, "ARTWORK", RING_TEX, "BLEND", 1)
    right.ring:SetPoint("CENTER")
    right.ring:SetSize(98, 98)
    right.runes = Tex(right.iconHolder, "ARTWORK", RUNE_TEX, "ADD", 1)
    right.runes:SetPoint("CENTER")
    right.runes:SetSize(98, 98)
    right.icon = Tex(right.iconHolder, "ARTWORK", nil, nil, 2)
    right.icon:SetPoint("CENTER")
    right.icon:SetSize(ICON_MAX, ICON_MAX)
    right.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    CircleMask(right.iconHolder, right.icon)
    right.iconSheen = Tex(right.iconHolder, "OVERLAY", MEDIA .. "Glow", "ADD", 1)
    right.iconSheen:SetPoint("CENTER")
    right.iconSheen:SetSize(60, 60)
    right.flash = Tex(right.iconHolder, "OVERLAY", MEDIA .. "Glow", "ADD", 2)
    right.flash:SetPoint("CENTER")
    right.flash:SetSize(120, 120)
    right.flash:SetVertexColor(0.65, 0.98, 1.00, 1)
    right.flash:SetAlpha(0)
    right.iconD, right.raysD, right.glowD = ICON_MAX, 196, 168

    -- grau: rótulo, número, máximo e os losangos
    right.rankLab = Block(Text(U.rightF, fontCinzel, 8, MUTED_COL, "LEFT"))
    right.rankLab:SetText(Tracked(Azaath.L("GRAU", "RANK")))
    right.rankNum = Block(Text(U.rightF, fontTitle, 23, GOLD_TXT, "LEFT"))
    right.rankMax = Block(Text(U.rightF, fontCinzel, 12, MUTED_COL, "LEFT"))
    right.pips, right.pipGlow = {}, {}
    for i = 1, MAX_RANK_PIPS do
        local p = Block(Tex(U.rightF, "OVERLAY", PIP_TEX, "BLEND", 3))
        p:SetSize(11, 11)
        right.pips[i] = p
        right.pipGlow[i] = LiveAura(U.rightF, "OVERLAY", 2, 30, 30, { 1, 0.78, 0.32 })
    end

    -- tipo (passiva/ativa) e custo
    right.tagDia = Block(Tex(U.rightF, "OVERLAY", PIP_TEX, "BLEND", 3))
    right.tagDia:SetSize(5, 5)
    right.tagDia:SetTexCoord(0, 0.25, 0, 1)
    right.kindChip = Block(Text(U.rightF, fontCinzel, 8, GOLD_TXT, "LEFT"))
    right.costDia = Block(Tex(U.rightF, "OVERLAY", PIP_TEX, "BLEND", 3))
    right.costDia:SetSize(6, 6)
    right.costDia:SetTexCoord(0.75, 1, 0, 1)
    right.cost = Block(Text(U.rightF, fontCinzel, 7.4, MUTED_COL, "LEFT"))

    -- bloco do efeito: barra de estado, rótulos, corpo, régua e requisitos
    right.effBar = Block(Tex(U.rightF, "ARTWORK", BAR_TEX, "ADD", 4))
    right.effBar:SetWidth(2)
    right.effLab = Block(Text(U.rightF, fontCinzel, 8, GOLD_TXT, "LEFT"))
    right.rule = Block(Tex(U.rightF, "ARTWORK", RULE_TEX, "BLEND", 4))
    right.rule:SetSize(EFF_W, 16)
    right.nextLab = Block(Text(U.rightF, fontCinzel, 8, CYAN_TXT, "LEFT"))
    right.desc = Block(Text(U.rightF, fontBody, BODY_SIZE, DESC_COL, "LEFT"))
    right.desc:SetWidth(EFF_W)
    right.desc:SetWordWrap(true)
    right.next = Block(Text(U.rightF, fontBody, BODY_SIZE, DESC_COL, "LEFT"))
    right.next:SetWidth(EFF_W)
    right.next:SetWordWrap(true)
    if right.desc.SetSpacing then right.desc:SetSpacing(2); right.next:SetSpacing(2) end
    -- requisitos: um cartão próprio (fundo escuro + fio vermelho), com o texto
    -- dentro das bordas — nada de sobra escura atrás das letras
    right.reqFill = Block(Tex(U.rightF, "ARTWORK", WHITE8, "BLEND", 0))
    right.reqFill:SetVertexColor(0.20, 0.055, 0.065, 1)
    right.reqFill.realAlpha = 1
    right.reqEdge = {}
    for i = 1, 4 do
        local e = Block(Tex(U.rightF, "OVERLAY", WHITE8, "BLEND", 2))
        e:SetVertexColor(0.95, 0.50, 0.42, 0.30)
        right.reqEdge[i] = e
    end
    right.reqLab = Block(Text(U.rightF, fontCinzel, 8, RED_TXT, "LEFT"))
    right.reqText = Block(Text(U.rightF, fontBody, 12, REQ_COL, "LEFT"))
    right.reqText:SetWidth(REQ_W)
    right.reqText:SetWordWrap(true)

    -- fio decorativo entre o fim do texto e o atalho (preenche o vazio do card)
    right.tailBar = Block(Tex(U.rightF, "ARTWORK", BAR_TEX, "ADD", 3))
    right.tailBar:SetWidth(1)
    right.tailBar.realAlpha = 0.55
    right.tailDia = Block(Tex(U.rightF, "OVERLAY", PIP_TEX, "BLEND", 3))
    right.tailDia:SetSize(6, 6)
    right.tailDia:SetTexCoord(0, 0.25, 0, 1)
    right.tailDia.realAlpha = 0.85

    -- atalho acima do botão
    right.hint = Block(Text(U.rightF, fontCinzel, 8, MUTED_COL, "CENTER"))

    -- botão principal: prato na cor do estado, cristais e realce
    right.imbuirBtn = CreateFrame("Button", nil, U.rightF)
    right.imbuirBtn:SetSize(BTN_W, BTN_H)
    right.imbuirBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Put(right.imbuirBtn, BTN_X, BTN_Y, "TOPLEFT")
    right.imbuirPlate = Tex(right.imbuirBtn, "BACKGROUND", BTN_TEX, "BLEND", 1)
    right.imbuirPlate:SetAllPoints(right.imbuirBtn)
    right.imbuirPlate:SetTexCoord(0, 1, 0, 90 / 512)
    right.imbuirGlow = ButtonLight(right.imbuirBtn, 250, 44, CYAN)
    right.imbuirText = ButtonText(right.imbuirBtn, 12.5, CREAM)
    right.crystals = {}
    for i, x in ipairs({ 27, 273 }) do
        local g = LiveAura(U.rightF, "OVERLAY", 4, 26, 26, CYAN)
        g:Place(U.rightF, CARD_X + x, CARD_Y + BTN_Y + BTN_H / 2)
        right.crystals[i] = g
    end
    right.imbuirBtn:SetScript("OnEnter", function(self) self.hover = true end)
    right.imbuirBtn:SetScript("OnLeave", function(self) self.hover = false end)
    right.imbuirBtn:SetScript("OnClick", function(_, button)
        if not U.selKey then return end
        if button == "RightButton" then U.RefundNode(U.selKey) else U.ImbueNode(U.selKey) end
    end)

    -- rodapé do card: PURIFICAR FLUXO (vermelho) | SELAR INFUSÃO (azul)
    local function MakeSubBtn(x, uv, glowCol, textCol, label, tipTitle, tipBody, onClick)
        local b = CreateFrame("Button", nil, U.rightF)
        b:SetSize(SUB_BTN_W, SUB_BTN_H)
        Put(b, x, SUB_BTN_Y, "TOPLEFT")
        local plate = Tex(b, "BACKGROUND", BTN_TEX, "BLEND", 1)
        plate:SetAllPoints(b)
        plate:SetTexCoord(uv[1], uv[2], uv[3], uv[4])
        local glow = ButtonLight(b, SUB_BTN_W - 8, SUB_BTN_H - 2, glowCol)
        local fs = ButtonText(b, 8.6, textCol)
        fs.fixed = Tracked(label)
        fs:SetText(fs.fixed)
        b:SetScript("OnEnter", function(self)
            self.hover = true
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(tipTitle, 1, 0.85, 0.35)
            GameTooltip:AddLine(tipBody, 0.85, 0.90, 0.95, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.hover = false
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", onClick)
        return b, plate, glow, fs
    end
    right.purgeBtn, right.purgePlate, right.purgeGlow, right.purgeText = MakeSubBtn(
        BTN_X, BTN_UV.red, PURGE_RED, { 1.00, 0.84, 0.82 }, Azaath.L("PURIFICAR FLUXO", "RESET PREVIEW"),
        Azaath.L("Purificar fluxo", "Reset preview"), Azaath.L("Desfaz a prévia: devolve todos os pontos ainda não selados.", "Cancels preview: refunds all unsealed points."),
        function() if U.UndoAll then U.UndoAll() end end)
    right.sealBtn, right.sealPlate, right.sealGlow, right.sealText = MakeSubBtn(
        BTN_X + BTN_W - SUB_BTN_W, BTN_UV.blue, { 0.28, 0.66, 1.00 }, { 0.86, 0.94, 1.00 }, Azaath.L("SELAR INFUSÃO", "APPLY TALENTS"),
        Azaath.L("Selar infusão", "Apply talents"), Azaath.L("Aprende de vez os pontos da prévia.", "Permanently learns the previewed points."),
        function() if U.ApplyAll then U.ApplyAll() end end)

    right.blocks = blocks
end

-- filetes em volta de um texto centralizado (placa e estado)
local function Flanks(fs, i, y)
    local w = (fs:GetStringWidth() or 0) / 2
    local gap = 9
    local l, r = right.flank[i], right.flank[i + 1]
    local lw = min(32, max(10, 74 - w))
    l:SetSize(lw, 8)
    l:SetTexCoord(1, 0, 0, 1)
    l:ClearAllPoints()
    l:SetPoint("RIGHT", U.rightF, "TOPLEFT", CARD_CX - w - gap, -(CARD_Y + y))
    r:SetSize(lw, 8)
    r:SetTexCoord(0, 1, 0, 1)
    r:ClearAllPoints()
    r:SetPoint("LEFT", U.rightF, "TOPLEFT", CARD_CX + w + gap, -(CARD_Y + y))
    l:SetShown(w > 6)
    r:SetShown(w > 6)
end

-- losangos: tantos quantos o grau máximo; dourado = grau, ciano = prévia,
-- tracejado = o próximo ponto
local function LayoutPips(r)
    local n = r and min(MAX_RANK_PIPS, r.max) or 0
    for i = 1, MAX_RANK_PIPS do
        local p, g = right.pips[i], right.pipGlow[i]
        if i <= n then
            local x, y = META_X + 5 + (i - 1) * 17, 228
            Put(p, x, y, "CENTER")
            local lit = i <= r.rank
            local stagedPip = lit and i > r.baseRank
            if lit then
                -- célula 0 = aceso dourado, 3 = aceso ciano (ponto na prévia)
                if stagedPip then p:SetTexCoord(0.75, 1, 0, 1) else p:SetTexCoord(0, 0.25, 0, 1) end
                p:SetVertexColor(1, 1, 1, 1)
                g:SetColor(stagedPip and AZ_BRIGHT or { 1, 0.78, 0.32 })
            elseif i == r.rank + 1 and r.rank < r.max then
                p:SetTexCoord(0.5, 0.75, 0, 1) -- tracejado: para onde o ponto vai
                p:SetVertexColor(0.78, 0.94, 1.00, 1)
                g:SetColor(AZ_BRIGHT)
            else
                p:SetTexCoord(0.25, 0.5, 0, 1)
                p:SetVertexColor(1, 1, 1, 1)
                g:SetColor({ 0.35, 0.35, 0.35 })
            end
            g.lit = lit or i == r.rank + 1
            p:Show()
            g:Place(U.rightF, CARD_X + x, CARD_Y + y)
        else
            p:Hide()
            g.lit = false
            g:Place(U.rightF, -400, -400)
        end
    end
end

local function LockReason(r)
    local tabInfo = U.treeData.tabs[r.tab]
    local tabName = tabInfo and tabInfo.name or (Azaath.L("Senda ", "Path ") .. r.tab)
    local reasons = {}
    if not r.tierUnlocked then
        local falta = r.reqPoints - r.pointsBelow
        reasons[#reasons + 1] = format(Azaath.L(
            "Gaste mais %d %s em %s nos círculos anteriores (precisa de %d, tem %d).",
            "Spend %d more %s in %s across previous tiers (need %d, have %d)."
        ), falta, Azaath.IsPT() and Plural(falta, "ponto", "pontos") or Plural(falta, "point", "points"), tabName, r.reqPoints, r.pointsBelow)
    end
    for _, pr in ipairs(r.prereqs) do
        local p = pr.parentKey and U.treeData.byKey[pr.parentKey]
        if p and not pr.ok then
            reasons[#reasons + 1] = format(Azaath.L("Precisa de %s no grau máximo (%d/%d).", "Requires %s at max rank (%d/%d)."), p.name, p.rank, p.max)
        end
    end
    if #reasons == 0 then
        reasons[1] = Azaath.L("O jogo ainda não libera este talento.", "This talent cannot be unlocked yet.")
    end
    return table.concat(reasons, "\n")
end

-- números do texto em dourado (só quando o texto não traz cor própria)
local function Mark(s)
    s = s or ""
    if s:find("|c", 1, true) then return s end
    return (s:gsub("(%d+[%d%.,]*%s?%%?)", "|cffffd9a0%1|r"))
end

-- coloca o texto do corpo e devolve a altura ocupada
local function Body(fs, size, text, w)
    fs:SetFont(fs.baseFont, size, fs.baseFlags)
    fs:SetText(text or "")
    fs:SetWidth(w or EFF_W)
    return fs:GetStringHeight() or 0
end

-- mede o bloco do efeito nesta fonte: altura total + alturas de cada parte
local function Measure(o, size)
    local dh = Body(right.desc, size, o.effect)
    local h = LAB_H + dh
    local nh = 0
    if o.next then
        nh = Body(right.next, size, o.next)
        h = h + RULE_H + LAB_H + nh
    end
    local rh = 0
    if o.req then
        rh = Body(right.reqText, max(11.5, size - 1.5), o.req, REQ_W)
        h = h + REQ_GAP + 17 + rh + 8 + 8
    end
    return h, dh, nh, rh
end

-- desenha o bloco medido a partir de effTop
local function Place(o, effTop, dh, nh, rh)
    local cy = effTop
    Put(right.effLab, EFF_X, cy + 6)
    cy = cy + LAB_H
    Put(right.desc, EFF_X, cy, "TOPLEFT")
    cy = cy + dh
    if o.next then
        right.rule:ClearAllPoints()
        right.rule:SetPoint("LEFT", U.rightF, "TOPLEFT", CARD_X + 16, -(CARD_Y + cy + RULE_H / 2))
        cy = cy + RULE_H
        Put(right.nextLab, EFF_X, cy + 6)
        cy = cy + LAB_H
        Put(right.next, EFF_X, cy, "TOPLEFT")
        cy = cy + nh
    end
    if o.req then
        local top = cy + REQ_GAP
        local bottom = top + 17 + rh + 8
        right.reqFill:ClearAllPoints()
        right.reqFill:SetPoint("TOPLEFT", U.rightF, "TOPLEFT", CARD_X + REQ_PANEL_X, -(CARD_Y + top))
        right.reqFill:SetPoint("BOTTOMRIGHT", U.rightF, "TOPLEFT", CARD_X + REQ_PANEL_X + REQ_PANEL_W, -(CARD_Y + bottom))
        -- fios do cartão acompanham o fundo
        local e = right.reqEdge
        e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT", right.reqFill, "TOPLEFT", 0, 0)
        e[1]:SetPoint("TOPRIGHT", right.reqFill, "TOPRIGHT", 0, 0); e[1]:SetHeight(1)
        e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT", right.reqFill, "BOTTOMLEFT", 0, 0)
        e[2]:SetPoint("BOTTOMRIGHT", right.reqFill, "BOTTOMRIGHT", 0, 0); e[2]:SetHeight(1)
        e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT", right.reqFill, "TOPLEFT", 0, 0)
        e[3]:SetPoint("BOTTOMLEFT", right.reqFill, "BOTTOMLEFT", 0, 0); e[3]:SetWidth(1)
        e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT", right.reqFill, "TOPRIGHT", 0, 0)
        e[4]:SetPoint("BOTTOMRIGHT", right.reqFill, "BOTTOMRIGHT", 0, 0); e[4]:SetWidth(1)
        Put(right.reqLab, REQ_X, top + 11)
        Put(right.reqText, REQ_X, top + 17, "TOPLEFT")
        cy = bottom + 8
    end
    right.effBar:ClearAllPoints()
    right.effBar:SetPoint("TOPLEFT", U.rightF, "TOPLEFT", CARD_X + 16, -(CARD_Y + effTop + 6))
    right.effBar:SetPoint("BOTTOMLEFT", U.rightF, "TOPLEFT", CARD_X + 16, -(CARD_Y + cy + 2))
    return cy
end

-- escolhe o tamanho do emblema (e, se ainda faltar, da fonte) para o texto caber
local function LayoutCard(o)
    local size, effTop, avail = BODY_SIZE, 0, 0
    local h, dh, nh, rh, iconS = 0, 0, 0, 0, 1
    for _, s in ipairs(ICON_STEPS) do
        iconS = s
        local heroH = max(ICON_MAX * s * 1.885, HERO_FLOOR)
        effTop = HERO_TOP + heroH + 8
        avail = HINT_Y - 14 - effTop
        h, dh, nh, rh = Measure(o, size)
        if h <= avail then break end
    end
    while size > BODY_MIN and h > avail do
        size = size - 0.5
        h, dh, nh, rh = Measure(o, size)
    end
    if h > avail and o.next then
        o.next = nil
        h, dh, nh, rh = Measure(o, size)
    end

    local d = ICON_MAX * iconS
    local box = d * 1.885
    local rays, glow = box * 1.33, box * 0.80
    right.iconD, right.raysD, right.glowD = d, rays, glow
    right.icon:SetSize(d, d)
    right.rays:SetSize(rays, rays)
    right.glow:SetSize(glow, glow)
    right.iconSheen:SetSize(d * 1.15, d * 1.15)
    right.flash:SetSize(box * 1.15, box * 1.15)
    right.ring:SetSize(box, box)
    right.runes:SetSize(box, box)
    right.iconHolder:SetSize(box, box)
    right.iconHolder:ClearAllPoints()
    right.iconHolder:SetPoint("CENTER", U.rightF, "TOPLEFT", CARD_X + 63, -(CARD_Y + HERO_TOP + max(box, HERO_FLOOR) / 2))

    FitText(right.kind, Tracked(o.plaque), 250, 7.4)
    Put(right.kind, 150, 110, "CENTER")
    Flanks(right.kind, 1, 110)

    FitText(right.name, Upper(o.name), 252, 12.5)
    Put(right.name, 150, 132, "CENTER")

    FitText(right.state, Tracked(o.state), 236, 7.2)
    local tone = TONE[o.tone] or CYAN_TXT
    right.state:SetTextColor(tone[1], tone[2], tone[3], 1)
    Put(right.state, 150, 165.5, "CENTER")
    Flanks(right.state, 3, 165.5)

    right.rankNum:SetText(o.rank)
    right.rankMax:SetText("/" .. o.max)
    Put(right.rankLab, META_X, 185)
    Put(right.rankNum, META_X, 205)
    Put(right.rankMax, META_X + (right.rankNum:GetStringWidth() or 0) + 1, 209)
    LayoutPips(o.rec)

    FitText(right.kindChip, Tracked(o.kind), 58, 6.4)
    Put(right.tagDia, META_X + 2, 243, "CENTER")
    Put(right.kindChip, META_X + 8, 243)
    local cx = META_X + 13 + (right.kindChip:GetStringWidth() or 0)
    FitText(right.cost, Tracked(Azaath.L("CUSTO ", "COST ") .. o.cost), 104, 6.4)
    Put(right.costDia, cx + 3, 243, "CENTER")
    Put(right.cost, cx + 8, 243)

    right.effLab:SetText(Tracked(o.effLab))
    right.nextLab:SetText(Tracked(Azaath.L("PRÓXIMO GRAU", "NEXT RANK")))
    right.reqLab:SetText(Tracked(Azaath.L("REQUISITOS", "REQUIREMENTS")))
    right.effBar:SetVertexColor(tone[1], tone[2], tone[3], 1)
    right.rule:SetVertexColor(0.72, 0.78, 0.84, 1)
    local cyEnd = Place(o, effTop, dh, nh, rh)

    -- fio de ligação até o atalho, só quando sobra altura
    local tailTop, tailBottom = cyEnd + 12, HINT_Y - 18
    local hasTail = tailBottom - tailTop > 18
    right.tailBar:SetShown(hasTail)
    right.tailDia:SetShown(hasTail)
    if hasTail then
        right.tailBar:SetAlpha(right.tailBar.realAlpha)
        right.tailBar:SetVertexColor(0.72, 0.80, 0.88, 1)
        right.tailBar:ClearAllPoints()
        right.tailBar:SetPoint("TOPLEFT", U.rightF, "TOPLEFT", CARD_CX, -(CARD_Y + tailTop))
        right.tailBar:SetPoint("BOTTOMLEFT", U.rightF, "TOPLEFT", CARD_CX, -(CARD_Y + tailBottom))
        right.tailDia:SetAlpha(right.tailDia.realAlpha)
        Put(right.tailDia, 150, tailTop - 2, "CENTER")
    end

    right.reqLab:SetShown(o.req ~= nil)
    right.reqText:SetShown(o.req ~= nil)
    right.reqFill:SetShown(o.req ~= nil)
    for i = 1, 4 do right.reqEdge[i]:SetShown(o.req ~= nil) end
    right.nextLab:SetShown(o.next ~= nil)
    right.next:SetShown(o.next ~= nil)
    right.rule:SetShown(o.next ~= nil)

    right.hint:SetText(Upper(o.hint or ""))
    Put(right.hint, 150, HINT_Y, "CENTER")

    local uv = BTN_UV[o.btnTone] or BTN_UV.cyan
    right.imbuirPlate:SetTexCoord(0, 1, uv[1], uv[2])
    right.imbuirPlate:SetAlpha(o.btnTone == "off" and 0.9 or 1)
    FitText(right.imbuirText, Tracked(o.btn), 238, 9.5)
    local bcol = o.btnTone == "gold" and GOLD_TXT or (o.btnTone == "off" and MUTED_COL or BTN_TXT)
    right.imbuirText:SetTextColor(bcol[1], bcol[2], bcol[3], 1)

    FitText(right.purgeText, right.purgeText.fixed, 116, 6.6)
    FitText(right.sealText, right.sealText.fixed, 116, 6.6)
end

U.UpdateRight = function(reveal)
    local key = U.hovKey or U.selKey
    local r = U.treeData and key and U.treeData.byKey[key]
    if not r then
        right.purgeBtn:Hide()
        right.sealBtn:Hide()
        LayoutCard({
            plaque = Azaath.L("CRISOL DE AZAATH · TALENTOS", "CRUCIBLE OF AZAATH · TALENTS"), name = Azaath.L("NÚCLEO PRIMORDIAL", "PRIMORDIAL CORE"),
            state = "", tone = "cyan", rank = "", max = "", kind = "", cost = Azaath.L("1 ESSÊNCIA", "1 ESSENCE"),
            effLab = Azaath.L("EFEITO", "EFFECT"), effect = Azaath.L("Passe o mouse sobre um medalhão para ver o que ele faz.", "Hover over a talent node to inspect its effect."),
            hint = "", btn = "", btnTone = "off", rec = nil,
        })
        right.icon:SetTexture(nil)
        right.rankNum:SetText("")
        right.rankMax:SetText("")
        right.kindChip:SetText("")
        right.cost:SetText("")
        for i = 1, MAX_RANK_PIPS do right.pips[i]:Hide() end
        right.lockedGlow = true
        if reveal then
            anim.rightReveal = { t = 0 }
            for _, blk in ipairs(right.blocks) do blk:SetAlpha(0) end
        elseif not anim.rightReveal then
            for _, blk in ipairs(right.blocks) do blk:SetAlpha(blk.realAlpha or 1) end
        end
        return
    end
    right.purgeBtn:Show()
    right.sealBtn:Show()

    local tabInfo = U.treeData.tabs[r.tab]
    local tabName = tabInfo and tabInfo.name or (Azaath.L("Senda ", "Path ") .. r.tab)
    local col = TREE_COLORS[r.tab] or CYAN
    local curDesc, nextDesc = DescFor(r)
    local st = NodeState(r)
    local staged = r.rank - r.baseRank

    local tone = "cyan"
    local stateTxt = Azaath.L("SEM ESSÊNCIAS LIVRES", "NO POINTS AVAILABLE")
    if st == "max" then tone, stateTxt = "gold", Azaath.L("GRAU MÁXIMO", "MAX RANK")
    elseif st == "locked" then tone, stateTxt = "red", Azaath.L("BLOQUEADO", "LOCKED")
    elseif st == "buy" then stateTxt = Azaath.L("PRONTO PARA INFUNDIR", "READY TO INFUSE") end
    if staged > 0 then stateTxt = stateTxt .. "   +" .. staged .. Azaath.L(" NA PRÉVIA", " PREVIEW") end

    local effect = (r.rank == 0 and Azaath.L("Ao infundir: ", "On learn: ") or "") .. (curDesc ~= "" and curDesc or "-")
    local nextTxt = nil
    if nextDesc and nextDesc ~= "" and r.rank < r.max then nextTxt = nextDesc end
    local reason = (st == "locked") and LockReason(r) or nil

    local sel = U.treeData.byKey[U.selKey or ""] or r
    local sst = NodeState(sel)
    local btn, btnTone, hint = Azaath.L("SEM ESSÊNCIAS", "NO POINTS"), "off", Azaath.L("clique esquerdo infunde · direito devolve 1 ponto", "left-click learns · right-click refunds 1 point")
    if sst == "buy" then btn, btnTone = Azaath.L("INFUNDIR  +1", "INFUSE  +1"), "cyan"
    elseif sst == "max" then btn, btnTone, hint = Azaath.L("GRAU MÁXIMO", "MAX RANK"), "gold", Azaath.L("clique direito devolve 1 ponto", "right-click refunds 1 point")
    elseif sst == "locked" then btn, btnTone, hint = Azaath.L("BLOQUEADO", "LOCKED"), "off", Azaath.L("cumpra os requisitos para liberar este talento", "meet requirements to unlock this talent")
    end

    right.sealText.fixed = Tracked(staged > 0 and format(Azaath.L("SELAR INFUSÃO (%d)", "APPLY (%d)"), staged) or Azaath.L("SELAR INFUSÃO", "APPLY TALENTS"))
    right.sealText:SetTextColor(staged > 0 and 0.92 or 0.80, staged > 0 and 0.97 or 0.88,
        staged > 0 and 1.00 or 0.98, 1)

    LayoutCard({
        rec = r,
        plaque = Upper(tabName) .. " · " .. (r.cap and Azaath.L("TALENTO PRIMORDIAL", "CAPSTONE TALENT") or format(Azaath.L("CÍRCULO %d", "TIER %d"), r.tier)),
        name = Upper(r.name),
        state = stateTxt, tone = tone,
        rank = tostring(r.rank), max = tostring(r.max),
        kind = r.passive == true and Azaath.L("PASSIVA", "PASSIVE") or (r.passive == false and Azaath.L("ATIVA", "ACTIVE") or Azaath.L("TALENTO", "TALENT")),
        cost = Azaath.L("1 ESSÊNCIA", "1 POINT"),
        effLab = r.rank > 0 and format(Azaath.L("EFEITO · GRAU %d", "EFFECT · RANK %d"), r.rank) or Azaath.L("EFEITO ATUAL", "CURRENT EFFECT"),
        effect = Mark(effect), next = nextTxt and Mark(nextTxt) or nil, req = reason and Mark(reason) or nil,
        hint = hint, btn = btn, btnTone = btnTone,
    })

    right.icon:SetTexture(r.icon)
    right.icon:SetDesaturated(st == "locked")
    right.icon:SetVertexColor(st == "locked" and 0.55 or 1, st == "locked" and 0.55 or 1, st == "locked" and 0.58 or 1, 1)
    right.glow:SetVertexColor(col[1], col[2], col[3], 1)
    right.rays:SetVertexColor(col[1], col[2], col[3], 1)
    right.iconSheen:SetVertexColor(col[1], col[2], col[3], 1)
    right.runes:SetVertexColor(col[1], col[2], col[3], 1)
    right.ring:SetVertexColor(0.93, 0.80, 0.56, 1)
    right.lockedGlow = (st == "locked")

    if reveal then
        anim.rightReveal = { t = 0 }
        anim.iconPop = { t = 0 }
        for _, blk in ipairs(right.blocks) do blk:SetAlpha(0) end
    elseif not anim.rightReveal then
        for _, blk in ipairs(right.blocks) do blk:SetAlpha(blk.realAlpha or 1) end
    end
end

--------------------------------------------------------------------------------
-- PURIFICAR FLUXO / SELAR INFUSÃO e rodapé
--------------------------------------------------------------------------------

U.UpdateTotals = function()
    if not (U.topF and right.sealText and right.purgeText) then return end
    local unspent = U.treeData and U.treeData.unspent or 0
    local staged = U.treeData and U.treeData.staged or 0
    local pt = Azaath.IsPT()
    FitText(top.points, Tracked(format(pt and "%d %s DE AZAATH" or "%d AZAATH %s", unspent, pt and Plural(unspent, "ESSÊNCIA", "ESSÊNCIAS") or Plural(unspent, "POINT", "POINTS"))), 190, 9)
    FitText(top.spec, Tracked(U.specMode == 1 and Azaath.L("ESPECIALIZAÇÃO PRINCIPAL", "PRIMARY SPECIALIZATION") or Azaath.L("ESPECIALIZAÇÃO SECUNDÁRIA", "SECONDARY SPECIALIZATION")), 170, 7)

    if right.rankLab then right.rankLab:SetText(Tracked(Azaath.L("GRAU", "RANK"))) end
    if right.purgeText then
        right.purgeText.fixed = Tracked(Azaath.L("PURIFICAR FLUXO", "RESET PREVIEW"))
        if right.purgeBtn then right.purgeBtn.tipTitle, right.purgeBtn.tipBody = Azaath.L("Purificar fluxo", "Reset preview"), Azaath.L("Desfaz a prévia: devolve todos os pontos ainda não selados.", "Cancels preview: refunds all unsealed points.") end
    end
    if right.sealText then
        right.sealText.fixed = Tracked(staged > 0 and format(Azaath.L("SELAR INFUSÃO (%d)", "APPLY (%d)"), staged) or Azaath.L("SELAR INFUSÃO", "APPLY TALENTS"))
        if right.sealBtn then right.sealBtn.tipTitle, right.sealBtn.tipBody = Azaath.L("Selar infusão", "Apply talents"), Azaath.L("Aprende de vez os pontos da prévia.", "Permanently learns the previewed points.") end
    end
    FitText(right.sealText, right.sealText.fixed, 116, 6.6)
    FitText(right.purgeText, right.purgeText.fixed, 116, 6.6)
    right.sealText:SetTextColor(staged > 0 and 0.92 or 0.80, staged > 0 and 0.97 or 0.88,
        staged > 0 and 1.00 or 0.98, 1)
    bottom.stagedText:SetText(staged > 0 and format(pt and "%d %s na prévia, ainda não %s" or "%d %s previewed, not yet %s", staged,
        pt and Plural(staged, "ponto", "pontos") or Plural(staged, "point", "points"), pt and Plural(staged, "selado", "selados") or "applied") or "")
end

local function UndoAll()
    if InCombatLockdown() then return end
    if U.treeData and U.treeData.mode == "traits" then
        local CT = _G.C_Traits
        if CT.RollbackConfig then
            pcall(CT.RollbackConfig, U.treeData.configID)
        else
            local list = {}
            for _, r in ipairs(U.treeData.nodes) do
                for _ = 1, r.rank - r.baseRank do list[#list + 1] = r end
            end
            tsort(list, function(a, b) return a.tier > b.tier end)
            for _, r in ipairs(list) do pcall(CT.RefundRank, U.treeData.configID, r.node) end
        end
    elseif U.treeData and U.treeData.hasPreviewAPI then
        if _G.ResetGroupPreviewTalentPoints then pcall(ResetGroupPreviewTalentPoints, false, U.specMode) end
    else
        wipe(pending)
    end
    if U.treeData and (U.treeData.staged or 0) > 0 then
        PlayCue("Purify", U.selKey)
    else
        Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
    end
    U.dirty = true
end

local function ApplyAll()
    if InCombatLockdown() or not (U.treeData and (U.treeData.staged or 0) > 0) then return end
    if U.treeData.mode == "traits" then
        -- o jogo aplica conjurando por alguns segundos (como a janela dele)
        local CT, CCT = _G.C_Traits, _G.C_ClassTalents
        local commit = CT.CommitConfig or (CCT and CCT.CommitConfig)
        local ok, res = false, nil
        if commit then ok, res = pcall(commit, U.treeData.configID) end
        if not ok or res == false then
            Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
            bottom.stagedText:SetText(ok and Azaath.L("O jogo não aceitou as mudanças.", "The game did not accept those changes.") or (Azaath.L("O jogo recusou: ", "Game rejected: ") .. tostring(res)))
            return
        end
        if _G.C_Timer then
            C_Timer.After(1.5, function() U.dirty = true end)
            C_Timer.After(5, function() U.dirty = true end)
        end
    elseif U.treeData.hasPreviewAPI then
        pcall(LearnPreviewTalents, false)
    else
        wipe(applyQueue)
        for key, n in pairs(pending) do
            local r = U.treeData.byKey[key]
            if r then
                for _ = 1, n do applyQueue[#applyQueue + 1] = { tab = r.tab, idx = r.idx, tier = r.tier } end
            end
        end
        tsort(applyQueue, function(a, b) return a.tier < b.tier end)
        wipe(pending)
        U.applyWait = 0
    end
    PlayCue("Seal")
    EmitBurst(CORE_X, CORE_Y, CYAN, 26)
    EmitBurst(EMBLEM_X, EMBLEM_Y, AZ_BRIGHT, 16)
    U.dirty = true
end

local function ProcessApplyQueue(dt)
    if #applyQueue == 0 then return end
    U.applyWait = U.applyWait - dt
    if U.applyWait > 0 or InCombatLockdown() then return end
    local q = table.remove(applyQueue, 1)
    pcall(LearnTalent, q.tab, q.idx)
    U.applyWait = 0.3
    U.dirty = true
end

local function BuildBottom()
    U.bottomF = CreateFrame("Frame", nil, U.art)
    U.bottomF:SetAllPoints(U.art)
    U.bottomF:SetFrameLevel(U.art:GetFrameLevel() + 5)

    -- Purificar/Selar moram dentro do card (BuildRight); aqui fica só o rodapé
    -- com o resumo da prévia e o FECHAR.
    bottom.stagedText = Text(U.bottomF, Azaath.media.fontCard or Azaath.media.font, 9.5, CYAN, "RIGHT")
    At(bottom.stagedText, U.bottomF, 1338, 712, "RIGHT")

    bottom.closeBtn = CreateFrame("Button", nil, U.bottomF)
    bottom.closeBtn:SetSize(110, 22)
    At(bottom.closeBtn, U.bottomF, 1340, 749, "RIGHT")
    bottom.closeText = Text(bottom.closeBtn, Azaath.media.fontTitleB, 9.5, { 0.74, 0.78, 0.82 }, "RIGHT")
    bottom.closeText:SetPoint("RIGHT")
    bottom.closeText:SetText(Tracked(Azaath.L("FECHAR (ESC)", "CLOSE (ESC)")))
    bottom.closeBtn:SetScript("OnEnter", function() bottom.closeText:SetTextColor(1, 1, 1) end)
    bottom.closeBtn:SetScript("OnLeave", function() bottom.closeText:SetTextColor(0.74, 0.78, 0.82) end)
    bottom.closeBtn:SetScript("OnClick", function() M:Close() end)
end

U.UndoAll, U.ApplyAll = UndoAll, ApplyAll

--------------------------------------------------------------------------------
-- Seleção, Infundir e Retirar
--------------------------------------------------------------------------------
local function FlashNode(key)
    for _, b in ipairs(nodeButtons) do
        if b.rec and b.rec.key == key then b.flashAlpha = 1; break end
    end
end

U.SelectNode = function(key)
    if not (U.treeData and U.treeData.byKey[key]) then return end
    local changed = (U.selKey ~= key)
    U.selKey = key
    if changed then U.UpdateRight(true) end
end

-- quiet: o clique só escolheu o talento (o som de escolher toca no lugar do "não")
U.ImbueNode = function(key, quiet)
    local r = U.treeData and U.treeData.byKey[key or U.selKey]
    if not r then return end
    if InCombatLockdown() then
        if not quiet then Azaath.PlaySound("igMainMenuOptionCheckBoxOff") end
        return
    end
    if not r.canBuy then
        if not quiet then Azaath.PlaySound("igMainMenuOptionCheckBoxOff") end
        anim.reqFlash = { t = 0 }
        return
    end
    if U.treeData.mode == "traits" then
        local CT = _G.C_Traits
        local ok, res = pcall(CT.PurchaseRank, U.treeData.configID, r.node)
        if not ok or res == false then
            Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
            right.reqText:SetText(ok and Azaath.L("O jogo não aceitou este ponto agora.", "The game could not learn this point right now.") or (Azaath.L("O jogo recusou: ", "Game rejected: ") .. tostring(res)))
            anim.reqFlash = { t = 0 }
            return
        end
    elseif U.treeData.hasPreviewAPI then
        pcall(AddPreviewTalentPoints, r.tab, r.idx, 1, false, U.specMode)
    else
        pending[r.key] = (pending[r.key] or 0) + 1
    end
    PlayCue("Infuse", r.key)
    FlashNode(r.key)
    anim.iconPop = { t = 0 }
    EmitBurst(r.cx, r.cy, TREE_COLORS[r.tab] or CYAN, 14)
    U.dirty = true
    return true
end

U.RefundNode = function(key, quiet)
    local r = U.treeData and U.treeData.byKey[key or U.selKey]
    if not r or InCombatLockdown() then return end
    local ok, why = CanRemovePoint(r)
    if not ok then
        if not (quiet and not why) then Azaath.PlaySound("igMainMenuOptionCheckBoxOff") end
        if why then
            right.reqText:SetText(why)
            right.reqText:SetAlpha(1)
            anim.reqFlash = { t = 0 }
        end
        return
    end
    if U.treeData.mode == "traits" then
        local ok2, res = pcall(_G.C_Traits.RefundRank, U.treeData.configID, r.node)
        if not ok2 or res == false then
            Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
            right.reqText:SetText(Azaath.L("O jogo não devolveu este ponto.", "The game could not refund this point."))
            anim.reqFlash = { t = 0 }
            return
        end
    elseif U.treeData.hasPreviewAPI then
        pcall(AddPreviewTalentPoints, r.tab, r.idx, -1, false, U.specMode)
    else
        local n = (pending[r.key] or 0) - 1
        pending[r.key] = (n > 0) and n or nil
    end
    PlayCue("Purify", r.key)
    U.dirty = true
    return true
end

-- compartilhado com os outros arquivos de Modules/Talents/
U.BuildBottom, U.BuildRight, U.CS, U.ProcessApplyQueue = BuildBottom, BuildRight, CS, ProcessApplyQueue
U.buttonLights, U.LockReason = buttonLights, LockReason
