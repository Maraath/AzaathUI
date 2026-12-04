--[[----------------------------------------------------------------------------
    AzaathUI - Modules/PartyFrames.lua
    Quadros de grupo no estilo Azaath, no canto superior esquerdo:

                  Nome  (coroa)              [debuffs]
        [losango] [========== vida na cor da classe ==========]  82%
          (nível) [========= mana / raiva / energia ==========]

    - Losango metálico facetado na cor da classe com núcleo de obsidiana e
      nível em creme, cruzando a extremidade esquerda das barras.
    - Barra de vida e de recurso com preenchimento escovado (BarFill), trilho
      vazio em obsidiana hachurada (BarEmpty) e aro metálico chanfrado.
    - Debuffs dissipáveis: gemas discretas emolduradas ACIMA da barra de vida,
      alinhadas à direita.

    Interação (botões SEGUROS: SecureUnitButtonTemplate):
      * Clique esquerdo  = selecionar como alvo (seguro, funciona em combate)
      * Clique do meio   = definir foco (ação segura "focus")
      * Clique direito   = menu próprio da Azaath (sussurrar, inspecionar,
        negociar, promover/remover se você for o líder).
        NÃO usamos o menu da Blizzard (UIDropDownMenu): aberto por addon, ele
        contamina UIDROPDOWNMENU_* e passa a bloquear "Definir foco" em todos
        os menus de unidade. Por isso o foco fica no clique do meio.

    Visibilidade: RegisterUnitWatch em cada botão (o driver seguro mostra/
    esconde conforme party1-4 existem) e um driver de visibilidade no
    contêiner para sumir em raides.
    Alcance: UnitInRange a cada 0.5s; fora de alcance = transparente.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("PartyFrames")

local _G = _G
local ipairs = ipairs
local UnitExists, UnitName, UnitClass, UnitLevel = UnitExists, UnitName, UnitClass, UnitLevel
local UnitHealth, UnitHealthMax = UnitHealth, UnitHealthMax
local UnitPower, UnitPowerMax, UnitPowerType = UnitPower, UnitPowerMax, UnitPowerType
local UnitIsDead, UnitIsGhost, UnitIsConnected = UnitIsDead, UnitIsGhost, UnitIsConnected
local UnitInRange, UnitIsUnit = UnitInRange, UnitIsUnit
local floor, max = math.floor, math.max

local NUM_PARTY    = 4
local NAME_ROW     = 17     -- altura da linha do nome
local POWER_H      = 6      -- altura da barra de recurso
local GAP          = 3      -- espaço entre vida e recurso (inclui aros chanfrados)
local BAR_LEFT     = 14     -- centro horizontal do losango / início das barras
local BAR_RIGHT    = 4      -- margem direita das barras
local GEM          = 28     -- tamanho do losango do nível
local NAME_LEFT    = BAR_LEFT + GEM * 0.5 + 4
local DEBUFF_MAX   = 3
local DEBUFF_SIZE  = 11
local DEBUFF_GAP   = 3
local TILE_PX      = 12     -- tamanho visual do ladrilho de hachura
local RANGE_TICK   = 0.5
local OUT_OF_RANGE = 0.45
local LOW_HEALTH   = 0.35

local AZ_BLUE   = { 0.29, 0.56, 0.89 }
local LOW_COLOR = { 0.82, 0.31, 0.25 }

-- Paleta do aro metálico chanfrado das barras (normal vs alvo selecionado)
local BEVEL_NORM = {
    top    = { 0.45, 0.40, 0.31, 0.95 },
    left   = { 0.35, 0.31, 0.25, 0.95 },
    right  = { 0.25, 0.22, 0.18, 0.95 },
    bottom = { 0.18, 0.16, 0.14, 0.95 },
}
local BEVEL_TARGET = {
    top    = { 0.88, 0.72, 0.38, 0.98 },
    left   = { 0.76, 0.61, 0.32, 0.98 },
    right  = { 0.64, 0.51, 0.26, 0.98 },
    bottom = { 0.52, 0.41, 0.21, 0.98 },
}

-- Cores por tipo de recurso (GetPowerType): 0 mana, 1 raiva, 2 foco, 3 energia,
-- 6 runas, 8 poder rúnico.
local POWER_COLORS = {
    [0] = { 0.22, 0.47, 0.88 },
    [1] = { 0.78, 0.20, 0.16 },
    [2] = { 1.00, 0.56, 0.16 },
    [3] = { 0.86, 0.78, 0.20 },
    [6] = { 0.30, 0.62, 0.85 },
    [8] = { 0.55, 0.30, 0.70 },
}

-- Cores dos debuffs dissipáveis (tipo de dissipação da aura)
local DISPEL = {
    magic   = { 0.24, 0.62, 1.00 },
    curse   = { 0.68, 0.34, 0.96 },
    disease = { 0.76, 0.56, 0.24 },
    poison  = { 0.22, 0.82, 0.40 },
}

local EDIT_SAMPLES = {
    { name = "Pala", level = 37, class = { 0.96, 0.55, 0.73 }, hpPct = 100, hp = "3.4k",  pwrPct = 100, pwr = POWER_COLORS[0], leader = true },
    { name = "Krag", level = 38, class = { 0.78, 0.61, 0.43 }, hpPct = 72,  hp = "2.9k",  pwrPct = 45,  pwr = POWER_COLORS[1], debuff = "magic" },
    { name = "Lyra", level = 36, class = { 0.25, 0.78, 0.92 }, hpPct = 100, hp = "2.6k",  pwrPct = 82,  pwr = POWER_COLORS[0], target = true },
    { name = "Vael", level = 39, class = { 0.98, 0.98, 0.98 }, hpPct = 94,  hp = "2.8k",  pwrPct = 90,  pwr = POWER_COLORS[0] },
}

local container
local frames = {}      -- [i] = botão
local byUnit = {}      -- ["party1"] = botão

------------------------------------------------------------------------------
-- Auxiliares
------------------------------------------------------------------------------
local function PartyTex(name)
    return Azaath.media.path .. "Party\\" .. name
end

local function UseElegancyParty()
    local s = Azaath.ResolveModuleStyle and Azaath.ResolveModuleStyle(M.db) or (M.db and M.db.style)
    return s == "elegancy"
end

local function BarHeight()
    local h = M.db and tonumber(M.db.barHeight) or 9
    if h < 4 then h = 4 elseif h > 20 then h = 20 end
    return h
end

local function FrameHeight()
    return NAME_ROW + BarHeight() + GAP + POWER_H + 2
end

local function GemCenterY(hH)
    return -(NAME_ROW + hH * 0.5 + 1.5)
end

-- "18400" -> "18.4k" (compacto; valores secretos nunca chegam aqui)
local function Abbrev(v)
    v = tonumber(v)
    if not v then return "" end
    if v >= 1000000 then return string.format("%.1fM", v / 1000000) end
    if v >= 100000 then return string.format("%.0fk", v / 1000) end
    if v >= 1000 then
        local s = string.format("%.1f", v / 1000)
        s = s:gsub("%.0$", "")
        return s .. "k"
    end
    return tostring(floor(v + 0.5))
end

local function ClassColor(unit)
    local _, class = UnitClass(unit)
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc then return cc.r, cc.g, cc.b end
    local c = Azaath.colors.cream
    return c[1], c[2], c[3]
end

local function PowerColor(unit)
    local ok, ptype = pcall(UnitPowerType, unit)
    if not ok or type(ptype) ~= "number" then ptype = 0 end
    local c = POWER_COLORS[ptype] or POWER_COLORS[0]
    return c[1], c[2], c[3]
end

local function DispelColor(dtype)
    local c = DISPEL[dtype and string.lower(dtype) or ""] or { 0.45, 0.45, 0.50 }
    return c[1], c[2], c[3]
end

local function SafeLevel(unit)
    local ok, lvl = pcall(UnitLevel, unit)
    if not ok or not lvl or Azaath.IsSecret(lvl) then return nil end
    if type(lvl) ~= "number" or lvl <= 0 then return nil end
    return lvl
end

local function UpdateEmptyTile(bar, w, h)
    if not bar or not bar.bg then return end
    local bw = max(16, (w or 190) - BAR_LEFT - BAR_RIGHT)
    local bh = max(4, h or 8)
    bar.bg:SetTexCoord(0, bw / TILE_PX, 0, bh / TILE_PX)
end

local function SetBevelTarget(bar, isTarget)
    if not bar or not bar.bevelEdges then return end
    local pal = isTarget and BEVEL_TARGET or BEVEL_NORM
    local e = bar.bevelEdges
    e.top:SetVertexColor(pal.top[1], pal.top[2], pal.top[3], pal.top[4])
    e.left:SetVertexColor(pal.left[1], pal.left[2], pal.left[3], pal.left[4])
    e.right:SetVertexColor(pal.right[1], pal.right[2], pal.right[3], pal.right[4])
    e.bottom:SetVertexColor(pal.bottom[1], pal.bottom[2], pal.bottom[3], pal.bottom[4])
end

------------------------------------------------------------------------------
-- Atualizações (só métodos não protegidos: texto, cor, valores, alpha)
------------------------------------------------------------------------------
local function UpdateLevel(f)
    local lvl = SafeLevel(f.unit)
    f.level:SetText(lvl and tostring(lvl) or "?")
end

local function UpdateName(f)
    local unit = f.unit
    if not UnitExists(unit) then return end
    local name = UnitName(unit) or ""
    local isTarget = UnitIsUnit("target", unit)
    f.name:SetText(name)
    if isTarget then
        local a = Azaath.colors.accent
        f.name:SetTextColor(a[1], a[2], a[3])
    else
        local c = Azaath.colors.cream
        f.name:SetTextColor(c[1], c[2], c[3])
    end
    SetBevelTarget(f.health, isTarget)
    SetBevelTarget(f.power, isTarget)

    if Azaath.API.IsGroupLeader(unit) then
        local maxW = max(30, (f:GetWidth() or 190) - NAME_LEFT - 20)
        local w = (f.name:GetStringWidth() or 0) + 4
        if w > maxW then w = maxW end
        f.crown:ClearAllPoints()
        f.crown:SetPoint("LEFT", f.name, "LEFT", w, 0.5)
        f.crown:Show()
    else
        f.crown:Hide()
    end
end

-- Porcentagem segura: no motor novo a vida pode vir secreta, e aí só o próprio
-- cliente consegue calcular o % (UnitHealthPercent devolve um valor que o
-- widget formata sem o addon comparar nada).
local function SetHealthPercentText(fs, unit)
    if not _G.UnitHealthPercent then
        fs:SetText("")
        return
    end
    local ok = pcall(function()
        local scale = _G.CurveConstants and CurveConstants.ScaleTo100
        fs:SetFormattedText("%d%%", UnitHealthPercent(unit, true, scale))
    end)
    if not ok then fs:SetText("") end
end

local function SetPowerPercentText(fs, unit)
    if not _G.UnitPowerPercent then
        fs:SetText("")
        return
    end
    local ok = pcall(function()
        local scale = _G.CurveConstants and CurveConstants.ScaleTo100
        fs:SetFormattedText("%d%%", UnitPowerPercent(unit, nil, true, scale))
    end)
    if not ok then fs:SetText("") end
end

-- Estado do aliado sem esbarrar em booleano secreto (instância/combate):
-- se o cliente esconde o dado, simplesmente não mostra estado.
local function UnitStatusText(unit)
    local function flag(fn)
        local ok, v = pcall(fn, unit)
        if not ok or v == nil or Azaath.IsSecret(v) then return nil end
        return v
    end
    if flag(UnitIsConnected) == false then return "Offline" end
    if flag(UnitIsGhost) then return Azaath.L("Fantasma", "Ghost") end
    if flag(UnitIsDead) then return Azaath.L("Morto", "Dead") end
    return nil
end

local function UpdateHealth(f)
    local unit = f.unit
    if not UnitExists(unit) then return end
    local cur, maxHp = UnitHealth(unit), UnitHealthMax(unit)
    local secret = Azaath.AnySecret(cur, maxHp)

    local status = UnitStatusText(unit)

    if status then
        f.health:SetValue(0)
        if Azaath.UpdateHealPrediction then Azaath.UpdateHealPrediction(f.health, unit, true) end
        f.status:SetText(status)
        f.status:Show()
        f.hp:Hide()
        f.pct:Hide()
        local g = 0.42
        f.gem:SetVertexColor(g, g, g)
        return
    end

    f.status:Hide()
    f.hp:Show()
    f.pct:Show()

    -- Valores secretos (motor novo, dentro de instância/combate): o widget
    -- aceita o valor direto; o addon não pode comparar nem calcular.
    if secret then
        if not pcall(f.health.SetMinMaxValues, f.health, 0, maxHp) then
            -- plano B: se o máximo secreto não for aceito, dirige a barra pelo
            -- percentual do cliente (escala 0..100), sem depender do máximo.
            local okPct = pcall(function()
                local scale = _G.CurveConstants and CurveConstants.ScaleTo100
                f.health:SetMinMaxValues(0, 100)
                f.health:SetValue(UnitHealthPercent(unit, true, scale))
            end)
            if not okPct then
                f.health:SetMinMaxValues(0, 1)
                f.health:SetValue(1)
            end
        else
            pcall(f.health.SetValue, f.health, cur)
        end
    else
        if maxHp <= 0 then maxHp = 1 end
        f.health:SetMinMaxValues(0, maxHp)
        f.health:SetValue(cur)
    end

    local r, g, b
    if not secret and cur / maxHp < LOW_HEALTH then
        r, g, b = LOW_COLOR[1], LOW_COLOR[2], LOW_COLOR[3]
    elseif M.db.classColor then
        r, g, b = ClassColor(unit)
    else
        r, g, b = AZ_BLUE[1], AZ_BLUE[2], AZ_BLUE[3]
    end
    f.health:SetStatusBarColor(r, g, b)
    f.gem:SetVertexColor(ClassColor(unit))

    if secret then
        -- número inteiro direto no widget (secret-safe) e % pelo cliente
        if not pcall(f.hp.SetFormattedText, f.hp, "%s", cur) then f.hp:SetText("") end
        SetHealthPercentText(f.pct, unit)
    else
        f.hp:SetText(Abbrev(cur))
        f.pct:SetText(string.format("%d%%", floor(cur / maxHp * 100 + 0.5)))
    end

    -- cura prevista (faixa verde-clara, igual aos quadros do jogador/alvo)
    if Azaath.UpdateHealPrediction then Azaath.UpdateHealPrediction(f.health, unit) end
end

local function UpdatePower(f)
    local unit = f.unit
    if not UnitExists(unit) then return end
    local ok, cur, maxP = pcall(function() return UnitPower(unit), UnitPowerMax(unit) end)
    if not ok then return end

    local r, g, b = PowerColor(unit)
    f.power:SetStatusBarColor(r, g, b)

    if Azaath.AnySecret(cur, maxP) then
        if not pcall(f.power.SetMinMaxValues, f.power, 0, maxP) then
            local okPct = pcall(function()
                local scale = _G.CurveConstants and CurveConstants.ScaleTo100
                f.power:SetMinMaxValues(0, 100)
                f.power:SetValue(UnitPowerPercent(unit, nil, true, scale))
            end)
            if not okPct then
                f.power:SetMinMaxValues(0, 1)
                f.power:SetValue(1)
            end
        else
            pcall(f.power.SetValue, f.power, cur)
        end
        SetPowerPercentText(f.powerVal, unit)
        return
    end

    if not maxP or maxP <= 0 then maxP = 1 end
    f.power:SetMinMaxValues(0, maxP)
    f.power:SetValue(cur or 0)
    f.powerVal:SetText(string.format("%d%%", floor((cur or 0) / maxP * 100 + 0.5)))
end

local function UpdateDebuffs(f)
    local unit = f.unit
    local shown = 0
    if UnitExists(unit) and Azaath.API and Azaath.API.UnitAura then
        for i = 1, 40 do
            local name, _, _, dtype = Azaath.API.UnitAura(unit, i, "HARMFUL")
            if not name then break end
            -- só o que dá para dissipar (tipo conhecido); discreto de propósito
            if dtype and shown < DEBUFF_MAX then
                shown = shown + 1
                local d = f.debuff[shown]
                local r, g, b = DispelColor(dtype)
                d.inner:SetVertexColor(r, g, b)
                d:Show()
            end
            if shown >= DEBUFF_MAX then break end
        end
    end
    for i = shown + 1, DEBUFF_MAX do
        f.debuff[i]:Hide()
    end
end

local function UpdateEditPreview(f)
    local sample = EDIT_SAMPLES[f.index or 1] or EDIT_SAMPLES[1]
    local c = sample.target and Azaath.colors.accent or Azaath.colors.cream
    f.name:SetText(sample.name)
    f.name:SetTextColor(c[1], c[2], c[3])
    f.level:SetText(tostring(sample.level))
    f.gem:SetVertexColor(sample.class[1], sample.class[2], sample.class[3])

    SetBevelTarget(f.health, sample.target)
    SetBevelTarget(f.power, sample.target)

    if sample.leader then
        local w = (f.name:GetStringWidth() or 28) + 4
        f.crown:ClearAllPoints()
        f.crown:SetPoint("LEFT", f.name, "LEFT", w, 0.5)
        f.crown:Show()
    else
        f.crown:Hide()
    end

    f.status:Hide()
    f.hp:Show()
    f.pct:Show()
    f.hp:SetText(sample.hp)
    f.pct:SetText(sample.hpPct .. "%")
    f.powerVal:SetText(sample.pwrPct .. "%")

    f.health:SetMinMaxValues(0, 100)
    f.health:SetValue(sample.hpPct)
    if M.db.classColor then
        f.health:SetStatusBarColor(sample.class[1], sample.class[2], sample.class[3])
    else
        f.health:SetStatusBarColor(AZ_BLUE[1], AZ_BLUE[2], AZ_BLUE[3])
    end

    f.power:SetMinMaxValues(0, 100)
    f.power:SetValue(sample.pwrPct)
    f.power:SetStatusBarColor(sample.pwr[1], sample.pwr[2], sample.pwr[3])

    for i = 1, DEBUFF_MAX do
        if i == 1 and sample.debuff then
            local r, g, b = DispelColor(sample.debuff)
            f.debuff[i].inner:SetVertexColor(r, g, b)
            f.debuff[i]:Show()
        else
            f.debuff[i]:Hide()
        end
    end
    f:SetAlpha(1)
end

local function UpdateAll(f)
    if not UnitExists(f.unit) and M.editing then
        UpdateEditPreview(f)
        return
    end
    UpdateLevel(f)
    UpdateName(f)
    UpdateHealth(f)
    UpdatePower(f)
    UpdateDebuffs(f)
end

local function UpdateRange()
    for i = 1, NUM_PARTY do
        local f = frames[i]
        if f and f:IsVisible() then
            if not UnitExists(f.unit) and M.editing then
                f:SetAlpha(1)
            else
                local inRange = UnitInRange(f.unit)
                local okc, connected = pcall(UnitIsConnected, f.unit)
                if not okc or Azaath.IsSecret(connected) then connected = true end
                if Azaath.IsSecret(inRange) then
                    f:SetAlpha(connected and 1 or OUT_OF_RANGE)
                else
                    f:SetAlpha((inRange or not connected) and 1 or OUT_OF_RANGE)
                end
            end
        end
    end
end

------------------------------------------------------------------------------
-- Menu de contexto (somente ações NÃO protegidas)
------------------------------------------------------------------------------
local function OpenMenu(self, unit)
    if not UnitExists(unit) then return end
    local name, realm = UnitName(unit)
    local fullName = (realm and realm ~= "") and (name .. "-" .. realm) or name
    local isLeader = Azaath.API.IsGroupLeader("player")

    local entries = { title = Azaath.Tracked(name or "") }
    entries[#entries + 1] = { text = Azaath.L("Sussurrar", "Whisper"), func = function() ChatFrame_SendTell(fullName) end }
    entries[#entries + 1] = {
        text = Azaath.L("Inspecionar", "Inspect"),
        disabled = not (UnitIsConnected(unit) and CheckInteractDistance(unit, 1)),
        func = function() InspectUnit(unit) end,
    }
    entries[#entries + 1] = {
        text = Azaath.L("Negociar", "Trade"),
        disabled = not (UnitIsConnected(unit) and CheckInteractDistance(unit, 2)),
        func = function() InitiateTrade(unit) end,
    }
    if isLeader then
        entries[#entries + 1] = { text = Azaath.L("Promover a líder", "Promote to Leader"), func = function() PromoteToLeader(unit) end }
        entries[#entries + 1] = { text = Azaath.L("Remover do grupo", "Uninvite"), func = function() UninviteUnit(fullName) end }
    end
    entries[#entries + 1] = { text = Azaath.L("Foco: clique do meio", "Focus: middle click"), disabled = true }
    Azaath:ShowMenu(entries)
end

------------------------------------------------------------------------------
-- Construção
------------------------------------------------------------------------------
local function CreateText(parent, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.95)
    return fs
end

local function MakeEdge(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "OVERLAY")
    t:SetTexture(Azaath.media.blank)
    t:SetVertexColor(r, g, b, a)
    return t
end

local function SkinBar(f, bar, h, w)
    local blank = Azaath.media.blank
    if UseElegancyParty() then
        bar.bg = bar:CreateTexture(nil, "BACKGROUND")
        bar.bg:SetTexture(blank)
        bar.bg:SetVertexColor(0.06, 0.06, 0.075, 0.92)
        bar.bg:SetAllPoints(bar)

        bar:SetStatusBarTexture(blank)
        bar:SetMinMaxValues(0, 1)
        bar:SetValue(1)
        bar:SetHeight(h)

        local bevel = CreateFrame("Frame", nil, bar)
        bevel:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
        bevel:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
        bevel:SetFrameLevel(bar:GetFrameLevel() + 2)
        if Azaath.SetBackdrop then
            Azaath.SetBackdrop(bevel, { edgeFile = blank, edgeSize = 1 })
            bevel:SetBackdropBorderColor(0, 0, 0, 1)
        end
        bar.bevel = bevel
        return
    end
    local emptyPath = PartyTex("BarEmpty")

    -- Trilho vazio: obsidiana com hachura diagonal "/" em ladrilho
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    if Azaath.IS_MODERN then
        bar.bg:SetTexture(emptyPath, "REPEAT", "REPEAT")
    else
        bar.bg:SetTexture(emptyPath, true)
    end
    bar.bg:SetAllPoints(bar)
    UpdateEmptyTile(bar, w, h)

    bar:SetStatusBarTexture(PartyTex("BarFill"))
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    bar:SetHeight(h)

    -- Moldura metálica chanfrada + sombra externa + sulco interno
    local bevel = CreateFrame("Frame", nil, bar)
    bevel:SetAllPoints(bar)
    bevel:SetFrameLevel(bar:GetFrameLevel() + 2)
    bar.bevel = bevel

    -- Contorno escuro externo (-2 a +2)
    local sTop = MakeEdge(bevel, "BORDER", 0.02, 0.02, 0.03, 0.94)
    sTop:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", -2, 1)
    sTop:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 2, 1)
    sTop:SetHeight(1)

    local sBot = MakeEdge(bevel, "BORDER", 0.02, 0.02, 0.03, 0.94)
    sBot:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", -2, -1)
    sBot:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 2, -1)
    sBot:SetHeight(1)

    local sLeft = MakeEdge(bevel, "BORDER", 0.02, 0.02, 0.03, 0.94)
    sLeft:SetPoint("TOPRIGHT", bar, "TOPLEFT", -1, 1)
    sLeft:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", -1, -1)
    sLeft:SetWidth(1)

    local sRight = MakeEdge(bevel, "BORDER", 0.02, 0.02, 0.03, 0.94)
    sRight:SetPoint("TOPLEFT", bar, "TOPRIGHT", 1, 1)
    sRight:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", 1, -1)
    sRight:SetWidth(1)

    -- Aro chanfrado de 1 px (-1 a +1)
    local bTop = MakeEdge(bevel, "ARTWORK", BEVEL_NORM.top[1], BEVEL_NORM.top[2], BEVEL_NORM.top[3], BEVEL_NORM.top[4])
    bTop:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", -1, 0)
    bTop:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 1, 0)
    bTop:SetHeight(1)

    local bBot = MakeEdge(bevel, "ARTWORK", BEVEL_NORM.bottom[1], BEVEL_NORM.bottom[2], BEVEL_NORM.bottom[3], BEVEL_NORM.bottom[4])
    bBot:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", -1, 0)
    bBot:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 1, 0)
    bBot:SetHeight(1)

    local bLeft = MakeEdge(bevel, "ARTWORK", BEVEL_NORM.left[1], BEVEL_NORM.left[2], BEVEL_NORM.left[3], BEVEL_NORM.left[4])
    bLeft:SetPoint("TOPRIGHT", bar, "TOPLEFT", 0, 0)
    bLeft:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", 0, 0)
    bLeft:SetWidth(1)

    local bRight = MakeEdge(bevel, "ARTWORK", BEVEL_NORM.right[1], BEVEL_NORM.right[2], BEVEL_NORM.right[3], BEVEL_NORM.right[4])
    bRight:SetPoint("TOPLEFT", bar, "TOPRIGHT", 0, 0)
    bRight:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", 0, 0)
    bRight:SetWidth(1)

    bar.bevelEdges = { top = bTop, bottom = bBot, left = bLeft, right = bRight }

    -- Sulco interno sutil para encaixe do preenchimento
    local inTop = bevel:CreateTexture(nil, "OVERLAY")
    inTop:SetTexture(blank)
    inTop:SetVertexColor(0, 0, 0, 0.28)
    inTop:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
    inTop:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
    inTop:SetHeight(1)

    local inBot = bevel:CreateTexture(nil, "OVERLAY")
    inBot:SetTexture(blank)
    inBot:SetVertexColor(0, 0, 0, 0.36)
    inBot:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
    inBot:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, 0)
    inBot:SetHeight(1)
end

local function CreateMember(i)
    local db, c, media = M.db, Azaath.colors, Azaath.media
    local unit = "party" .. i
    local hH = BarHeight()
    local w = db.width or 190

    local f = CreateFrame("Button", "AzaathUIParty" .. i, container, "SecureUnitButtonTemplate")
    f:SetWidth(w)
    f:SetHeight(FrameHeight())
    f:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(i - 1) * db.spacing)
    f:RegisterForClicks("AnyUp")

    -- Atributos seguros (definidos fora de combate, na criação)
    f:SetAttribute("unit", unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", Azaath.IS_MODERN and "togglemenu" or "menu")
    f:SetAttribute("*type3", "focus")
    f.menu = OpenMenu   -- chamado pela ação segura "menu" com (self, unit, button)
    f.unit = unit
    f.index = i
    RegisterUnitWatch(f)

    -- Vida
    f.health = CreateFrame("StatusBar", nil, f)
    f.health:SetPoint("TOPLEFT", f, "TOPLEFT", BAR_LEFT, -NAME_ROW)
    f.health:SetPoint("TOPRIGHT", f, "TOPRIGHT", -BAR_RIGHT, -NAME_ROW)
    SkinBar(f, f.health, hH, w)

    local textLayer = CreateFrame("Frame", nil, f.health)
    textLayer:SetAllPoints(f.health)
    textLayer:SetFrameLevel(f.health:GetFrameLevel() + 4)

    f.hp = CreateText(textLayer, "OVERLAY")
    f.hp:SetFont(media.fontBDOB, 8.5, "")
    f.hp:SetPoint("CENTER", f.health, "CENTER", 6, 0)
    f.hp:SetTextColor(1, 0.98, 0.94)

    f.pct = CreateText(textLayer, "OVERLAY")
    f.pct:SetFont(media.fontBDO, 7.5, "")
    f.pct:SetPoint("RIGHT", f.health, "RIGHT", -4, 0)
    f.pct:SetTextColor(1, 0.98, 0.94, 0.94)

    f.status = CreateText(textLayer, "OVERLAY")
    f.status:SetFont(media.fontBold, 8.5, "")
    f.status:SetPoint("CENTER", f.health, "CENTER", 6, 0)
    f.status:SetTextColor(0.92, 0.40, 0.34)
    f.status:Hide()

    -- Recurso
    f.power = CreateFrame("StatusBar", nil, f)
    f.power:SetPoint("TOPLEFT", f, "TOPLEFT", BAR_LEFT, -(NAME_ROW + hH + GAP))
    f.power:SetPoint("TOPRIGHT", f, "TOPRIGHT", -BAR_RIGHT, -(NAME_ROW + hH + GAP))
    SkinBar(f, f.power, POWER_H, w)

    local pwrTextLayer = CreateFrame("Frame", nil, f.power)
    pwrTextLayer:SetAllPoints(f.power)
    pwrTextLayer:SetFrameLevel(f.power:GetFrameLevel() + 4)

    f.powerVal = CreateText(pwrTextLayer, "OVERLAY")
    f.powerVal:SetFont(media.fontBDO, 6.5, "")
    f.powerVal:SetPoint("RIGHT", f.power, "RIGHT", -4, 0)
    f.powerVal:SetTextColor(1, 1, 1, 0.85)

    -- Losango do nível: aro metálico chanfrado na cor da classe + núcleo obsidiana
    local gemFrame = CreateFrame("Frame", nil, f)
    gemFrame:SetSize(GEM, GEM)
    gemFrame:SetPoint("CENTER", f, "TOPLEFT", BAR_LEFT, GemCenterY(hH))
    gemFrame:SetFrameLevel(f.health:GetFrameLevel() + 6)
    f.gemFrame = gemFrame

    f.gemInner = gemFrame:CreateTexture(nil, "ARTWORK", nil, 0)
    f.gemInner:SetTexture(PartyTex("GemCore"))
    f.gemInner:SetAllPoints(gemFrame)

    f.gem = gemFrame:CreateTexture(nil, "ARTWORK", nil, 1)
    f.gem:SetTexture(PartyTex("GemRim"))
    f.gem:SetAllPoints(gemFrame)

    f.level = CreateText(gemFrame, "OVERLAY")
    f.level:SetFont(media.fontBDOB, 10, "OUTLINE")
    f.level:SetPoint("CENTER", gemFrame, "CENTER", 0, 0.5)
    f.level:SetJustifyH("CENTER")
    f.level:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
    f.level:SetText("60")

    -- Nome (serifa Azaath + coroa de líder em ouro envelhecido logo depois)
    f.name = CreateText(f, "OVERLAY")
    f.name:SetFont(media.fontTitle or media.fontBold, 13, "")
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.name:SetHeight(15)
    f.name:SetPoint("TOPLEFT", f, "TOPLEFT", NAME_LEFT, -1)
    f.name:SetWidth(max(40, w - NAME_LEFT - 18))
    f.name:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
    f.name:SetText("")

    f.crown = f:CreateTexture(nil, "OVERLAY")
    f.crown:SetTexture(PartyTex("LeaderCrown"))
    f.crown:SetSize(12, 12)
    f.crown:SetPoint("LEFT", f.name, "LEFT", 0, 0.5)
    f.crown:Hide()

    -- Debuffs acima da vida (gemas discretas emolduradas, alinhadas à direita)
    f.debuff = {}
    for d = 1, DEBUFF_MAX do
        local box = CreateFrame("Frame", nil, f)
        box:SetSize(DEBUFF_SIZE, DEBUFF_SIZE)
        box:SetFrameLevel(f.health:GetFrameLevel() + 5)

        box.bg = box:CreateTexture(nil, "BACKGROUND")
        box.bg:SetAllPoints(box)
        box.bg:SetTexture(PartyTex("DebuffFrame"))

        box.inner = box:CreateTexture(nil, "ARTWORK")
        box.inner:SetAllPoints(box)
        box.inner:SetTexture(PartyTex("DebuffGem"))
        box.inner:SetVertexColor(0.45, 0.45, 0.50)

        if d == 1 then
            box:SetPoint("BOTTOMRIGHT", f.health, "TOPRIGHT", -1, 3)
        else
            box:SetPoint("BOTTOMRIGHT", f.debuff[d - 1], "BOTTOMLEFT", -DEBUFF_GAP, 0)
        end
        box:Hide()
        f.debuff[d] = box
    end

    -- Tooltip de unidade padrão; atualiza ao aparecer (unit watch mostrou)
    f:SetScript("OnEnter", function(self)
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
        GameTooltip:SetUnit(self.unit)
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:HookScript("OnShow", UpdateAll)

    if UseElegancyParty() then
        gemFrame:Hide()
        f.level:SetParent(f)
        f.level:ClearAllPoints()
        f.level:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -1)
        f.level:SetJustifyH("RIGHT")
        f.name:ClearAllPoints()
        f.name:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -1)
        f.name:SetWidth(max(40, w - 34))
        f.health:ClearAllPoints()
        f.health:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -NAME_ROW)
        f.health:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -NAME_ROW)
        f.power:ClearAllPoints()
        f.power:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -(NAME_ROW + hH + 2))
        f.power:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -(NAME_ROW + hH + 2))
        if Azaath.SkinElegancyBox then Azaath.SkinElegancyBox(f, 0.86, 0, 0, 0, 1, false) end
    end

    frames[i] = f
    byUnit[unit] = f
end

local function Build()
    local db = M.db
    container = CreateFrame("Frame", "AzaathUIPartyContainer", Azaath.root, "SecureHandlerStateTemplate")
    container:SetFrameStrata("LOW")
    container:SetScale((db.scale and db.scale > 0) and db.scale or 1)
    container:SetWidth(db.width)
    container:SetHeight(NUM_PARTY * db.spacing)
    container:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", db.offsetX, db.offsetY)
    if not db.showInRaid then
        RegisterStateDriver(container, "visibility", "[group:raid] hide; show")
    end

    for i = 1, NUM_PARTY do CreateMember(i) end

    -- Quadros da Blizzard: botões seguros, então só fora de combate
    if Azaath.db.hideBlizzard.partyFrames and Azaath.DisableBlizzardFrame then
        for i = 1, NUM_PARTY do
            local pf = _G["PartyMemberFrame" .. i]
            if pf then
                Azaath.DisableBlizzardFrame(pf, { unitWatch = true })
                if pf.healthbar and pf.healthbar.UnregisterAllEvents then pf.healthbar:UnregisterAllEvents() end
                if pf.manabar and pf.manabar.UnregisterAllEvents then pf.manabar:UnregisterAllEvents() end
            end
            Azaath.DisableBlizzardFrame("PartyMemberFrame" .. i .. "HealthBar")
            Azaath.DisableBlizzardFrame("PartyMemberFrame" .. i .. "ManaBar")
            Azaath.DisableBlizzardFrame("PartyMemberFrame" .. i .. "PetFrame", { unitWatch = true })
        end
        Azaath.DisableBlizzardFrame("PartyMemberBackground")
        if _G.PartyFrame then
            Azaath.DisableBlizzardFrame("PartyFrame") -- contêiner no cliente moderno
            if _G.PartyFrame.GetChildren then
                for _, child in ipairs({ _G.PartyFrame:GetChildren() }) do
                    if child.UnregisterAllEvents then pcall(child.UnregisterAllEvents, child) end
                    if child.healthbar and child.healthbar.UnregisterAllEvents then
                        pcall(child.healthbar.UnregisterAllEvents, child.healthbar)
                    end
                    if child.manabar and child.manabar.UnregisterAllEvents then
                        pcall(child.manabar.UnregisterAllEvents, child.manabar)
                    end
                end
            end
        end
    end

    for i = 1, NUM_PARTY do UpdateAll(frames[i]) end
end

------------------------------------------------------------------------------
-- Eventos
------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        local f = byUnit[unit]
        if f then UpdateHealth(f) end
    elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER" or event == "UNIT_MAXPOWER"
        or event == "UNIT_DISPLAYPOWER" or event == "UNIT_MANA" or event == "UNIT_RAGE"
        or event == "UNIT_ENERGY" or event == "UNIT_FOCUS" or event == "UNIT_RUNIC_POWER" then
        local f = byUnit[unit]
        if f then UpdatePower(f) end
    elseif event == "UNIT_AURA" then
        local f = byUnit[unit]
        if f then UpdateDebuffs(f) end
    elseif event == "UNIT_LEVEL" then
        local f = byUnit[unit]
        if f then UpdateLevel(f) end
    elseif event == "UNIT_HEAL_PREDICTION" then
        local f = byUnit[unit]
        if f and Azaath.UpdateHealPrediction then Azaath.UpdateHealPrediction(f.health, unit) end
    elseif event == "UNIT_NAME_UPDATE" then
        local f = byUnit[unit]
        if f then UpdateName(f) end
    else
        -- grupo mudou, líder mudou, alvo mudou, membro conectou/desconectou
        for i = 1, NUM_PARTY do
            if frames[i] then UpdateAll(frames[i]) end
        end
    end
end)

local ticker = CreateFrame("Frame")
ticker.elapsed = 0
ticker:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = (self.elapsed or 0) + (elapsed or 0)
    if self.elapsed < RANGE_TICK then return end
    self.elapsed = 0
    UpdateRange()
end)
ticker:Hide()

------------------------------------------------------------------------------
-- Ciclo de vida
------------------------------------------------------------------------------
function M:ApplyLayout()
    local db = self.db
    if not db or not container then return end
    Azaath:RunOutOfCombat(function()
        local w = db.width or 190
        local sp = db.spacing or 40
        local hH = BarHeight()
        local sc = (db.scale and db.scale > 0) and db.scale or 1

        container:SetScale(sc)
        container:SetWidth(w)
        container:SetHeight(NUM_PARTY * sp)
        container:ClearAllPoints()
        container:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", db.offsetX or 16, db.offsetY or -140)
        if Azaath.ClampToScreen then Azaath.ClampToScreen(container) end

        if UnregisterStateDriver then
            pcall(UnregisterStateDriver, container, "visibility")
        end
        if self.editing then
            container:Show()
        elseif not db.showInRaid then
            RegisterStateDriver(container, "visibility", "[group:raid] hide; show")
        else
            container:Show()
        end

        for i = 1, NUM_PARTY do
            local f = frames[i]
            if f then
                f:SetWidth(w)
                f:SetHeight(FrameHeight())
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -(i - 1) * sp)

                if UseElegancyParty() then
                    f.name:SetWidth(max(40, w - 34))
                    f.health:ClearAllPoints()
                    f.health:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -NAME_ROW)
                    f.health:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -NAME_ROW)
                    f.health:SetHeight(hH)
                    local py = -(NAME_ROW + hH + 2)
                    f.power:ClearAllPoints()
                    f.power:SetPoint("TOPLEFT", f, "TOPLEFT", 3, py)
                    f.power:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, py)
                    f.power:SetHeight(POWER_H)
                else
                    f.name:SetWidth(max(40, w - NAME_LEFT - 18))

                    f.gemFrame:ClearAllPoints()
                    f.gemFrame:SetPoint("CENTER", f, "TOPLEFT", BAR_LEFT, GemCenterY(hH))

                    f.health:ClearAllPoints()
                    f.health:SetPoint("TOPLEFT", f, "TOPLEFT", BAR_LEFT, -NAME_ROW)
                    f.health:SetPoint("TOPRIGHT", f, "TOPRIGHT", -BAR_RIGHT, -NAME_ROW)
                    f.health:SetHeight(hH)
                    UpdateEmptyTile(f.health, w, hH)

                    local py = -(NAME_ROW + hH + GAP)
                    f.power:ClearAllPoints()
                    f.power:SetPoint("TOPLEFT", f, "TOPLEFT", BAR_LEFT, py)
                    f.power:SetPoint("TOPRIGHT", f, "TOPRIGHT", -BAR_RIGHT, py)
                    f.power:SetHeight(POWER_H)
                    UpdateEmptyTile(f.power, w, POWER_H)
                end

                if self.editing and not UnitExists(f.unit) then
                    UnregisterUnitWatch(f)
                    f:Show()
                else
                    RegisterUnitWatch(f)
                end
                UpdateAll(f)
            end
        end
    end)
end

function M:SetEditing(editing)
    self.editing = editing and true or false
    self:ApplyLayout()
end

function M:OnInitialize()
    self.db = Azaath.db.party
end

function M:OnEnable()
    if not self.db.enabled then return end
    -- Com os quadros da Blizzard restaurados, não duplica
    if not Azaath.db.hideBlizzard.partyFrames then return end

    -- Botões seguros: criar/registrar só fora de combate
    Azaath:RunOutOfCombat(function()
        Build()
        for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEAL_PREDICTION", "UNIT_NAME_UPDATE",
                             "UNIT_LEVEL", "UNIT_AURA",
                             "UNIT_POWER_UPDATE", "UNIT_POWER", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
                             "UNIT_MANA", "UNIT_RAGE", "UNIT_ENERGY", "UNIT_FOCUS", "UNIT_RUNIC_POWER",
                             "PARTY_MEMBERS_CHANGED", "PARTY_LEADER_CHANGED",
                             "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION", -- cliente moderno
                             "PARTY_MEMBER_ENABLE", "PARTY_MEMBER_DISABLE",
                             "PLAYER_TARGET_CHANGED", "PLAYER_ENTERING_WORLD" }) do
            Azaath.SafeRegister(events, e)
        end
        ticker:Show()
    end)
end
