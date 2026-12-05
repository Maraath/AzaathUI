--[[----------------------------------------------------------------------------
    AzaathUI - Modules/ActionBars.lua
    Barras de ação centralizadas, compactas, sem a arte clássica (grifos etc.).

    Por que botões PRÓPRIOS e não reaproveitar ActionButton1-12?
      * ActionButton_Update() da Blizzard chama self:Show()/Hide(). Se esse
        código rodar a partir de um hook de addon em combate, a execução está
        "tainted" e o jogo bloqueia (ADDON_ACTION_BLOCKED).
      * Aqui cada botão é um CheckButton com SecureActionButtonTemplate (o clique
        é 100% seguro) e TODO o visual é atualizado por código nosso que nunca
        chama métodos protegidos. Os botões ficam sempre visíveis (slots vazios
        aparecem escurecidos), então nada precisa ser mostrado/escondido em combate.

    Paginação (3.3.5a):
      * Barra principal: SecureHandlerStateTemplate + RegisterStateDriver("page").
        O snippet seguro repassa a página aos botões via control:ChildUpdate,
        que recalcula o atributo "action" — funciona em combate.
      * Posturas/formas (bonusbar:1-4), possessão/veículo (bonusbar:5 / vehicleui)
        e Shift+Roda (bar:2-6) seguem a mesma lógica da barra da Blizzard.
      * Barra 2 = slots 61-72 (MultiBarBottomLeft), barra 3 = slots 49-60
        (MultiBarBottomRight): os mesmos slots e keybinds da UI padrão.

    Keybinds: SetOverrideBindingClick reaproveita as teclas já configuradas em
    ACTIONBUTTONx / MULTIACTIONBAR1BUTTONx / MULTIACTIONBAR2BUTTONx (menu Teclas
    de Atalho do jogo continua valendo).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("ActionBars")
local API = Azaath.API

local _G = _G
local pairs, ipairs, select, format = pairs, ipairs, select, string.format
local HasAction, GetActionTexture, GetActionCount = HasAction, GetActionTexture, GetActionCount
local GetActionCooldown, IsUsableAction, IsActionInRange = GetActionCooldown, IsUsableAction, IsActionInRange
local ActionHasRange, IsCurrentAction, IsAutoRepeatAction = ActionHasRange, IsCurrentAction, IsAutoRepeatAction
local IsEquippedAction, IsConsumableAction, IsStackableAction = IsEquippedAction, IsConsumableAction, IsStackableAction

local NUM_BUTTONS = 12

-- Definição das barras: página fixa (ou driver de estado) e comando de keybind.
local BAR_DEFS = {
    {
        id = 1,
        binding = "ACTIONBUTTON%d",
        page = 1,
        pageDriver = "[vehicleui] 11; [bonusbar:5] 11; [bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; "
                  .. "[bonusbar:1] 7; [bonusbar:2] 8; [bonusbar:3] 9; [bonusbar:4] 10; 1",
    },
    { id = 2, binding = "MULTIACTIONBAR1BUTTON%d", page = 6, visibility = "[vehicleui] hide; show" },
    { id = 3, binding = "MULTIACTIONBAR2BUTTON%d", page = 5, visibility = "[vehicleui] hide; show" },
    { id = 4, binding = "MULTIACTIONBAR3BUTTON%d", page = 7, visibility = "[vehicleui] hide; show" },
    { id = 5, binding = "MULTIACTIONBAR4BUTTON%d", page = 4, numButtons = 6, isUtil = true, visibility = "[vehicleui] hide; show" },
    { id = 6, binding = "MULTIACTIONBAR5BUTTON%d", page = 3, numButtons = 6, isUtil = true, visibility = "[vehicleui] hide; show" },
}

-- Botões da Blizzard que ficam inúteis (e gastando CPU com eventos) quando
-- nossas barras assumem.
local BLIZZARD_BUTTON_PREFIXES = {
    "ActionButton", "BonusActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
    "MultiBarRightButton", "MultiBarLeftButton",
}

local bars, buttons = {}, {}
local bindOwner -- frame dono das override bindings
local leaveButton, bagButton

--------------------------------------------------------------------------------
-- Utilitários
--------------------------------------------------------------------------------
local function ShortKey(key)
    if not key then return "" end
    key = key:upper()
    key = key:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A")
    key = key:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD")
    key = key:gsub("BUTTON", "M"):gsub("NUMPAD", "N"):gsub("SPACE", "Sp")
    return key
end
Azaath.ShortKey = ShortKey

--------------------------------------------------------------------------------
-- Visual compartilhado (também usado pelas barras de postura/pet)
--------------------------------------------------------------------------------
local backdrop
local function GetBackdrop()
    if not backdrop then
        local blank = Azaath.media.blank
        backdrop = {
            bgFile = blank, edgeFile = blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        }
    end
    return backdrop
end
Azaath.GetButtonBackdrop = GetBackdrop

-- Espaço de habilidade estilo Azaath: fundo quase preto com degradê e
-- hachura diagonal (Media/ActionBar/Slot.tga). A moldura é uma textura à parte
-- (Media/ActionBar/SlotBorder.tga): filete claro irregular, pintado à mão.
local slotBackdrop
local function GetSlotBackdrop()
    if not slotBackdrop then
        slotBackdrop = {
            bgFile = Azaath.media.path .. "ActionBar\\Slot",
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        }
    end
    return slotBackdrop
end

-- Moldura por botão numa tabela local (fraca), sem gravar campos no botão:
-- seguro também para botões da Blizzard e não duplica se reaplicado.
local slotBorders = setmetatable({}, { __mode = "k" })
local function GetSlotBorder(b)
    local tex = slotBorders[b]
    if not tex then
        tex = b:CreateTexture(nil, "OVERLAY", nil, 6)
        tex:SetTexture(Azaath.media.path .. "ActionBar\\SlotBorder")
        tex:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
        tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
        slotBorders[b] = tex
    end
    return tex
end

local function GetBarStyle(db)
    db = db or (Azaath.db and Azaath.db.actionbars) or M.db
    return Azaath.ResolveModuleStyle and Azaath.ResolveModuleStyle(db) or (db and db.style) or "azaath"
end

local function IsElegancyBars(db)
    return GetBarStyle(db) == "elegancy"
end

local elegButtonDecor = setmetatable({}, { __mode = "k" })

-- Some com a moldura Azaath de um botão (skin Black Desert: pet, StancePetBars.lua)
function Azaath.HideSlotBorder(b)
    GetSlotBorder(b):SetAlpha(0)
    if elegButtonDecor[b] then elegButtonDecor[b]:Hide() end
end

-- Cor da moldura (branca = arte original; verde = item equipado)
local function SetSlotBorderColor(b, r, g, bl)
    if IsElegancyBars() then
        local tex = slotBorders[b]
        if tex then tex:SetAlpha(0) end
        if b.SetBackdropBorderColor then
            if r < 0.8 and g > 0.8 then
                b:SetBackdropBorderColor(0.25, 0.85, 0.35, 1)
            else
                b:SetBackdropBorderColor(0, 0, 0, 1)
            end
        end
        return
    end
    GetSlotBorder(b):SetVertexColor(r, g, bl)
end

local function FlatStateTexture(tex, icon, r, g, b, alpha, blend)
    if not tex then return end
    tex:ClearAllPoints()
    tex:SetAllPoints(icon)
    tex:SetVertexColor(r, g, b)
    tex:SetAlpha(alpha)
    if blend then tex:SetBlendMode(blend) end
end

-- Aplica fundo, borda e texturas de estado planas a QUALQUER botão (nosso ou
-- da Blizzard). Só chama métodos de widget: não grava campos na tabela do
-- botão, então é seguro para botões da Blizzard (sem taint).
function Azaath.StyleButton(b, icon)
    local c, blank = Azaath.colors, Azaath.media.blank
    if IsElegancyBars() then
        Azaath.SetBackdrop(b, {
            bgFile = blank, edgeFile = blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        b:SetBackdropColor(0.07, 0.07, 0.09, 0.94)
        b:SetBackdropBorderColor(0, 0, 0, 1)
        local tex = slotBorders[b]
        if tex then tex:SetAlpha(0) end
        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        if not elegButtonDecor[b] then
            local frame = CreateFrame("Frame", nil, b)
            frame:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
            frame:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
            frame:SetFrameLevel(b:GetFrameLevel() + 1)
            Azaath.SetBackdrop(frame, { edgeFile = blank, edgeSize = 1 })
            frame:SetBackdropBorderColor(0.22, 0.22, 0.26, 0.48)
            local gloss = frame:CreateTexture(nil, "ARTWORK")
            gloss:SetTexture(blank)
            gloss:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
            gloss:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
            gloss:SetHeight(math.max(6, math.floor((b:GetHeight() or 32) * 0.45)))
            if Azaath.Gradient then
                Azaath.Gradient(gloss, "VERTICAL", 1, 1, 1, 0.00, 1, 1, 1, 0.12)
            else
                gloss:SetVertexColor(1, 1, 1, 0.05)
            end
            elegButtonDecor[b] = frame
            b:HookScript("OnEnter", function(self)
                if not IsElegancyBars() then return end
                local ar, ag, ab = (Azaath.GetAccentColor and Azaath:GetAccentColor()) or 0.90, 0.78, 0.45
                if self.SetBackdropBorderColor then self:SetBackdropBorderColor(ar, ag, ab, 1) end
            end)
            b:HookScript("OnLeave", function(self)
                if not IsElegancyBars() then return end
                if self.SetBackdropBorderColor then self:SetBackdropBorderColor(0, 0, 0, 1) end
            end)
        else
            elegButtonDecor[b]:Show()
        end
    else
        if elegButtonDecor[b] then elegButtonDecor[b]:Hide() end
        Azaath.SetBackdrop(b, GetSlotBackdrop())
        b:SetBackdropColor(1, 1, 1, 1)
        GetSlotBorder(b):SetAlpha(1)
        SetSlotBorderColor(b, 1, 1, 1)

        icon:ClearAllPoints()
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    end
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- corta a moldura embutida dos ícones

    b:SetHighlightTexture(blank)
    FlatStateTexture(b:GetHighlightTexture(), icon, 1, 1, 1, 0.15, "ADD")
    b:SetPushedTexture(blank)
    FlatStateTexture(b:GetPushedTexture(), icon, 0, 0, 0, 0.35)
    if b.SetCheckedTexture then
        b:SetCheckedTexture(blank)
        FlatStateTexture(b:GetCheckedTexture(), icon, c.accent[1], c.accent[2], c.accent[3], 0.35, "ADD")
    end
end

local KEYBOX_H = 18 -- altura da caixinha de tecla (estilo Azaath)

-- Caixinha preta arredondada com filete cinza (Media/ActionBar/KeyBox.tga) em
-- 3 fatias: as pontas mantêm os cantos redondos e só o meio estica.
function Azaath.CreateKeyBox(parent)
    local tex = Azaath.media.path .. "ActionBar\\KeyBox"
    local box = CreateFrame("Frame", nil, parent)
    box:SetHeight(KEYBOX_H)
    box:SetWidth(KEYBOX_H)
    local cap = KEYBOX_H / 2
    local left = box:CreateTexture(nil, "BACKGROUND")
    left:SetTexture(tex)
    left:SetTexCoord(0, 0.5, 0, 1)
    left:SetWidth(cap)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    local right = box:CreateTexture(nil, "BACKGROUND")
    right:SetTexture(tex)
    right:SetTexCoord(0.5, 1, 0, 1)
    right:SetWidth(cap)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    local mid = box:CreateTexture(nil, "BACKGROUND")
    mid:SetTexture(tex)
    mid:SetTexCoord(0.49, 0.51, 0, 1)
    mid:SetPoint("TOPLEFT", left, "TOPRIGHT")
    mid:SetPoint("BOTTOMRIGHT", right, "BOTTOMLEFT")
    box.mid = mid
    box.left, box.right = left, right
    return box
end

-- Define o texto de atalho; com caixinha (estilo Azaath), ajusta a largura dela
-- ao texto e a esconde quando não há tecla.
function Azaath.SetHotkeyText(b, text)
    text = text or ""
    b.hotkey:SetText(text)
    local box = b.keyBox
    if not box then return end
    -- Skin Blizzard: a tecla já aparece dentro do botão, então a caixinha de
    -- tecla (que fica abaixo dele) tem de ficar sempre escondida — senão as 12
    -- caixinhas vazias apareciam por cima da barra de XP.
    if Azaath.IsBlizzBars and Azaath.IsBlizzBars() then
        box:Hide()
        return
    end
    if text == "" then
        box:Hide()
    else
        local w = math.max(box.minW or KEYBOX_H, math.floor(b.hotkey:GetStringWidth() + (box.pad or 10) + 0.5))
        box:SetWidth(w)
        if box.mid then
            if w > (box.capsW or KEYBOX_H) then box.mid:Show() else box.mid:Hide() end
        end
        box:Show()
    end
end

local UpdateUsable

-- Estilo de recarga (overlay translúcido + espiral suave + timer nítido)
function Azaath.StyleCooldown(b, size)
    if not b or b.bdo then return end
    local w = size or b:GetWidth() or 36
    if b.cdOverlay then
        b.cdOverlay:SetTexture(Azaath.media.blank)
        b.cdOverlay:SetVertexColor(0, 0, 0, 0.22)
    end
    local cd = b.cooldown
    if cd then
        if cd.SetDrawSwipe then pcall(cd.SetDrawSwipe, cd, true) end
        if cd.SetDrawEdge then pcall(cd.SetDrawEdge, cd, true) end
        if cd.SetHideCountdownNumbers then pcall(cd.SetHideCountdownNumbers, cd, true) end
        if cd.SetSwipeColor then
            pcall(cd.SetSwipeColor, cd, 0, 0, 0, 0.45)
        elseif cd.SetAlpha then
            cd:SetAlpha(0.75)
        end
    end
    if b.cdText then
        local cdFontSize = math.max(11, math.min(16, math.floor(w * 0.36 + 0.5)))
        local font = Azaath.media.fontBold or Azaath.media.font
        local ok = pcall(b.cdText.SetFont, b.cdText, font, cdFontSize, "OUTLINE")
        if not ok or not b.cdText:GetFont() then
            b.cdText:SetFont(Azaath.media.font, cdFontSize, "OUTLINE")
        end
        b.cdText:SetTextColor(1, 0.92, 0.42, 1)
        b.cdText:SetShadowOffset(1, -1)
        b.cdText:SetShadowColor(0, 0, 0, 0.95)
        b.cdText:ClearAllPoints()
        b.cdText:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.cdFontSize = cdFontSize
    end
end

-- Cria ícone, cooldown, atalho e contador para um botão NOVO (nosso).
-- Chame depois de definir o tamanho do botão.
-- opts.keyBox = true: tecla numa caixinha escura ABAIXO do botão (estilo Azaath).
function Azaath.SkinButton(b, name, opts)
    local c = Azaath.colors
    local small = (b:GetWidth() or 34) < 30

    -- 1. Ícone base (layer ARTWORK de b)
    local icon = b:CreateTexture(name .. "Icon", "ARTWORK")
    b.icon = icon
    Azaath.StyleButton(b, icon)

    -- 2. Overlay escuro translúcido para habilidades em recarga (fica atrás da espiral)
    local cdOverlay = b:CreateTexture(name .. "CDOverlay", "OVERLAY")
    cdOverlay:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    cdOverlay:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    cdOverlay:Hide()
    b.cdOverlay = cdOverlay

    -- 2b. Hachura diagonal escura no canto inferior esquerdo, por cima do
    -- ícone e do overlay (como nos espaços do Azaath)
    local hatch = b:CreateTexture(nil, "OVERLAY", nil, 7)
    hatch:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    hatch:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    hatch:SetTexture(Azaath.media.path .. "ActionBar\\Hatch")
    hatch:Hide()
    b.hatch = hatch

    -- 3. CooldownFrame da Blizzard (nível b + 3, roda por cima do overlay)
    local cd = CreateFrame("Cooldown", name .. "Cooldown", b, "CooldownFrameTemplate")
    cd:ClearAllPoints()
    cd:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    cd:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    cd:SetFrameLevel(b:GetFrameLevel() + 3)
    cd:Hide()
    b.cooldown = cd

    -- 4. Camada de texto superior (nível b + 5, acima da espiral para nitidez total)
    local textLayer = CreateFrame("Frame", nil, b)
    textLayer:ClearAllPoints()
    textLayer:SetAllPoints(b)
    textLayer:SetFrameLevel(b:GetFrameLevel() + 5)
    textLayer:EnableMouse(false)
    b.textLayer = textLayer

    -- Texto numérico da recarga no centro
    local cdText = textLayer:CreateFontString(nil, "OVERLAY")
    cdText:Hide()
    b.cdText = cdText

    Azaath.StyleCooldown(b)

    -- Recarga secreta (combate nos clientes novos): quem conta é o próprio
    -- frame nativo; ao terminar ele avisa e o pergaminho sai.
    cd:SetScript("OnCooldownDone", function()
        if b.cdSecret then
            b.cdSecret = nil
            if b.cdOverlay then b.cdOverlay:Hide() end
            if b.cdBinding then pcall(b.cdBinding.SetEnabled, b.cdBinding, false) end
            if b.cdText then b.cdText:Hide() end
        end
        if b.icon and b.icon.SetDesaturated then
            b.icon:SetDesaturated(false)
        end
        if UpdateUsable then UpdateUsable(b) end
    end)

    local hotkey
    local isEleg = IsElegancyBars()
    if opts and opts.keyBox and not isEleg then
        local box = Azaath.CreateKeyBox(b)
        box:SetPoint("TOP", b, "BOTTOM", 0, -3)
        hotkey = box:CreateFontString(nil, "OVERLAY")
        hotkey:SetFont(Azaath.media.font, 11, "OUTLINE")
        hotkey:SetTextColor(1, 1, 1)
        hotkey:SetPoint("CENTER", box, "CENTER", 0, 0)
        box:Hide()
        b.keyBox = box
    else
        hotkey = textLayer:CreateFontString(nil, "OVERLAY")
        hotkey:SetFont(Azaath.media.font, small and 9 or (isEleg and 10 or 11), "OUTLINE")
        if isEleg then
            hotkey:SetTextColor(0.92, 0.92, 0.96)
            hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        else
            hotkey:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
            hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -3)
        end
        hotkey:SetJustifyH("RIGHT")
    end
    b.hotkey = hotkey

    local count = textLayer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local okC = pcall(count.SetFont, count, Azaath.media.fontTitleB, small and 10 or 12, "OUTLINE")
    if not okC or not count:GetFont() then
        count:SetFont("Fonts\\ARIALN.TTF", small and 10 or 12, "OUTLINE")
    end
    count:SetTextColor(1, 1, 1)
    count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 3)
    b.count = count
end

--------------------------------------------------------------------------------
-- Atualização visual de um botão (nunca chama métodos protegidos)
--------------------------------------------------------------------------------
local function UpdateBorder(b)
    if b.action and IsEquippedAction(b.action) then
        SetSlotBorderColor(b, 0.45, 1, 0.45)
    else
        SetSlotBorderColor(b, 1, 1, 1)
    end
end

local function ColorTriplet(t, r, g, b)
    if type(t) == "table" and t[1] then return t[1], t[2] or g, t[3] or b end
    return r, g, b
end

UpdateUsable = function(b)
    local a = b.action
    if not (a and HasAction(a)) then return end
    local icon = b.icon
    if not icon then return end
    local colors = M.db and M.db.colors
    if icon.SetDesaturated then
        local onCD = (colors and colors.desaturateCooldown) and ((b.cdExpiration and b.cdExpiration > GetTime()) or b.cdSecret)
        icon:SetDesaturated(onCD and true or false)
    end
    if b.outOfRange then
        icon:SetVertexColor(ColorTriplet(colors and colors.noRange, 0.85, 0.25, 0.20))
        return
    end

    local isUsable, notEnoughMana = IsUsableAction(a)
    local usable = false
    local noMana = false

    if not Azaath.IsSecret(isUsable) then
        usable = (isUsable and true or false)
    else
        usable = true
    end

    if not Azaath.IsSecret(notEnoughMana) then
        noMana = (notEnoughMana and true or false)
    end

    if usable then
        icon:SetVertexColor(ColorTriplet(colors and colors.usable, 1, 1, 1))
    elseif noMana then
        -- Recurso insuficiente (mana/fúria/energia): escurecida com tom azul
        icon:SetVertexColor(ColorTriplet(colors and colors.noPower, 0.5, 0.5, 0.85))
    else
        -- Não utilizável (condição não atendida, ex: Sobrepujar sem esquiva, postura errada): apagada
        icon:SetVertexColor(ColorTriplet(colors and colors.notUsable, 0.4, 0.4, 0.4))
    end
end

local function FormatCooldown(rem)
    if not rem or rem <= 0 then return "" end
    if rem >= 3600 then
        return format("%dh", math.ceil(rem / 3600))
    elseif rem >= 60 then
        local m = math.floor(rem / 60)
        local s = math.floor(rem % 60)
        return format("%d:%02d", m, s)
    else
        return format("%d", math.ceil(rem))
    end
end
Azaath.FormatCooldown = FormatCooldown

--------------------------------------------------------------------------------
-- Resolução robusta de recargas (100% compatível com a API do Azaath / 3.3.5 / 12.x)
--------------------------------------------------------------------------------
local spellToBookIndex = {}
local spellNameCache = {}
local activeCooldowns = {}

-- Tabela de recargas conhecidas para habilidades de Guerreiro e gerais
-- Garante exibição instantânea do pergaminho e do contador numérico Azaath
local KNOWN_COOLDOWNS = {
    -- Guerreiro / Warrior (IDs)
    [100] = 15,    -- Investida / Charge (Posto 1)
    [6178] = 15,   -- Investida / Charge (Posto 2)
    [11578] = 15,  -- Investida / Charge (Posto 3)
    [2687] = 60,   -- Ira Sangrenta / Bloodrage
    [26297] = 180, -- Fúria Berserker / Berserking (Racial Troll)
    [20572] = 120, -- Fúria Sangrenta / Blood Fury (Racial Orc)
    [20594] = 120, -- Forma de Pedra / Stoneform (Racial Anão)
    [59547] = 180, -- Dádiva dos Naaru / Gift of the Naaru (Racial Draenei)
    [7384] = 5,    -- Golpe Desarmante / Sobrepujar / Overpower (Posto 1)
    [7887] = 5,    -- (Posto 2)
    [11584] = 5,   -- (Posto 3)
    [11585] = 5,   -- (Posto 4)
    [6343] = 6,    -- Trovão / Thunder Clap (Posto 1)
    [8198] = 6,    -- (Posto 2)
    [8204] = 6,    -- (Posto 3)
    [8205] = 6,    -- (Posto 4)
    [11580] = 6,   -- (Posto 5)
    [11581] = 6,   -- (Posto 6)
    [25264] = 6,   -- (Posto 7)
    [355] = 8,     -- Provocar / Taunt
    [23922] = 6,   -- Escudada / Shield Slam (Posto 1)
    [23923] = 6,   -- (Posto 2)
    [23924] = 6,   -- (Posto 3)
    [23925] = 6,   -- (Posto 4)
    [25258] = 6,   -- (Posto 5)
    [30356] = 6,   -- (Posto 6)
    [2565] = 40,   -- Bloqueio com Escudo / Shield Block
    [676] = 60,    -- Desarmar / Disarm
    [20230] = 300, -- Retaliação / Retaliation
    [871] = 300,   -- Muralha de Escudos / Shield Wall
    [1719] = 300,  -- Temeridade / Recklessness
    [6552] = 10,   -- Murro / Pummel (Posto 1)
    [6554] = 10,   -- (Posto 2)
    [20252] = 30,  -- Interceptar / Intercept (Posto 1)
    [20616] = 30,  -- (Posto 2)
    [20617] = 30,  -- (Posto 3)
    [25272] = 30,  -- (Posto 4)
    [25275] = 30,  -- (Posto 5)
    [5246] = 180,  -- Brado Intimidador / Intimidating Shout
    [1161] = 600,  -- Brado Desafiador / Challenging Shout
    [694] = 120,   -- Golpe Provocador / Mocking Blow (Posto 1)
    [7400] = 120,  -- (Posto 2)
    [7402] = 120,  -- (Posto 3)
    [20559] = 120, -- (Posto 4)
    [20560] = 120, -- (Posto 5)
    [25266] = 120, -- (Posto 6)
    [12328] = 30,  -- Golpes Amplos / Sweeping Strikes
    [12292] = 180, -- Desejo de Morte / Death Wish
    [12975] = 180, -- Último Reduto / Last Stand
    [12809] = 45,  -- Golpe Concussivo / Concussion Blow
    [55694] = 180, -- Regeneração Enfurecida / Enraged Regeneration
    [57755] = 60,  -- Arremesso Heroico / Heroic Throw
    [64382] = 300, -- Arremesso Estilhaçante / Shattering Throw
    [23920] = 10,  -- Reflexão de Feitiço / Spell Reflection
    [1680] = 10,   -- Redemoinho / Whirlwind
    [12294] = 6,   -- Golpe Mortal / Mortal Strike (Posto 1)
    [21551] = 6,   -- (Posto 2)
    [21552] = 6,   -- (Posto 3)
    [21553] = 6,   -- (Posto 4)
    [25248] = 6,   -- (Posto 5)
    [30330] = 6,   -- (Posto 6)
    [47485] = 6,   -- (Posto 7)
    [47486] = 6,   -- (Posto 8)
    [23881] = 4,   -- Sede de Sangue / Bloodthirst (Posto 1)
    [23892] = 4,   -- (Posto 2)
    [23893] = 4,   -- (Posto 3)
    [23894] = 4,   -- (Posto 4)
    [25251] = 4,   -- (Posto 5)
    [30335] = 4,   -- (Posto 6)
    [47466] = 4,   -- (Posto 7)
    [47467] = 4,   -- (Posto 8)

    -- Nomes em português e inglês (fallback de contingência)
    ["Investida"] = 15,
    ["Charge"] = 15,
    ["Ira Sangrenta"] = 60,
    ["Bloodrage"] = 60,
    ["Fúria Berserker"] = 180,
    ["Berserking"] = 180,
    ["Fúria Sangrenta"] = 120,
    ["Blood Fury"] = 120,
    ["Golpe Desarmante"] = 5,
    ["Sobrepujar"] = 5,
    ["Overpower"] = 5,
    ["Trovão"] = 6,
    ["Thunder Clap"] = 6,
    ["Provocar"] = 8,
    ["Taunt"] = 8,
    ["Escudada"] = 6,
    ["Shield Slam"] = 6,
    ["Bloqueio com Escudo"] = 40,
    ["Shield Block"] = 40,
    ["Desarmar"] = 60,
    ["Disarm"] = 60,
    ["Retaliação"] = 300,
    ["Retaliation"] = 300,
    ["Muralha de Escudos"] = 300,
    ["Shield Wall"] = 300,
    ["Temeridade"] = 300,
    ["Recklessness"] = 300,
    ["Murro"] = 10,
    ["Pummel"] = 10,
    ["Interceptar"] = 30,
    ["Intercept"] = 30,
    ["Brado Intimidador"] = 180,
    ["Intimidating Shout"] = 180,
    ["Brado Desafiador"] = 600,
    ["Challenging Shout"] = 600,
    ["Golpe Provocador"] = 120,
    ["Mocking Blow"] = 120,
    ["Golpes Amplos"] = 30,
    ["Sweeping Strikes"] = 30,
    ["Desejo de Morte"] = 180,
    ["Death Wish"] = 180,
    ["Último Reduto"] = 180,
    ["Last Stand"] = 180,
    ["Golpe Concussivo"] = 45,
    ["Concussion Blow"] = 45,
    ["Regeneração Enfurecida"] = 180,
    ["Enraged Regeneration"] = 180,
    ["Arremesso Heroico"] = 60,
    ["Heroic Throw"] = 60,
    ["Arremesso Estilhaçante"] = 300,
    ["Shattering Throw"] = 300,
    ["Reflexão de Feitiço"] = 10,
    ["Spell Reflection"] = 10,
    ["Redemoinho"] = 10,
    ["Whirlwind"] = 10,
    ["Golpe Mortal"] = 6,
    ["Mortal Strike"] = 6,
    ["Sede de Sangue"] = 4,
    ["Bloodthirst"] = 4,
}

local function CleanSpellName(name)
    if not name or type(name) ~= "string" then return nil end
    local clean = name:match("^([^(]+)")
    if clean then
        clean = clean:gsub("%s+$", "")
        return clean
    end
    return name
end

local function UpdateSpellBookCache()
    wipe(spellToBookIndex)
    local numTabs = (API.SpellTabCount and API.SpellTabCount()) or (GetNumSpellTabs and GetNumSpellTabs()) or 0
    for tab = 1, numTabs do
        local _, offset, num
        if API.SpellTabInfo then
            _, offset, num = API.SpellTabInfo(tab)
        elseif GetSpellTabInfo then
            _, _, offset, num = GetSpellTabInfo(tab)
        end
        local first = (offset or 0) + 1
        local last = (offset or 0) + (num or 0)
        for i = first, last do
            local name
            if API.SpellName then
                name = API.SpellName(i, "spell")
            elseif GetSpellName then
                name = GetSpellName(i, "spell")
            elseif GetSpellBookItemName then
                name = GetSpellBookItemName(i, "spell")
            end
            if name and name ~= "" and not Azaath.IsSecret(name) then
                spellToBookIndex[name] = i
                local clean = CleanSpellName(name)
                if clean and clean ~= name then
                    spellToBookIndex[clean] = i
                end
            end
            local link = (API.SpellLink and API.SpellLink(i, "spell")) or (GetSpellLink and GetSpellLink(i, "spell"))
            local id = link and tonumber(link:match("spell:(%d+)"))
            if id and not Azaath.IsSecret(id) then
                spellToBookIndex[id] = i
            end
        end
    end
end
Azaath.UpdateSpellBookCache = UpdateSpellBookCache

local function GetSpellNameByID(spellID)
    if not spellID then return nil end
    if spellNameCache[spellID] then return spellNameCache[spellID] end
    local name
    if C_Spell and C_Spell.GetSpellName then
        local ok, n = pcall(C_Spell.GetSpellName, spellID)
        if ok and n and not Azaath.IsSecret(n) and type(n) == "string" and n ~= "" then
            name = n
        end
    end
    if not name and C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and info then
            if type(info) == "table" and info.name and not Azaath.IsSecret(info.name) then
                name = info.name
            elseif type(info) == "string" and not Azaath.IsSecret(info) then
                name = info
            end
        end
    end
    if not name and GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, spellID)
        if ok and n and not Azaath.IsSecret(n) and type(n) == "string" then
            name = n
        end
    end
    if name then
        spellNameCache[spellID] = name
    end
    return name
end

-- Recarga real de um feitiço consultando o jogo (nil se não houver recarga
-- maior que a global ou se o valor for secreto)
local function RealSpellCooldown(id, sName, cleanName)
    -- 2. Consulta C_Spell.GetSpellCooldown
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, id)
        if ok and type(info) == "table" and not Azaath.AnySecret(info.startTime, info.duration) then
            local s = info.startTime or 0
            local d = info.duration or 0
            if s > 0 and d > 1.5 then
                return s, d, info.isEnabled
            end
        end
    end

    -- 3. Consulta GetSpellCooldown por ID
    if GetSpellCooldown then
        local ok, s, d, e = pcall(GetSpellCooldown, id)
        if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
            return s, d, (e == nil) or Azaath.IsOn(e)
        end
    end

    -- 4. Consulta GetSpellCooldown por nome
    if sName and GetSpellCooldown then
        local ok, s, d, e = pcall(GetSpellCooldown, sName)
        if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
            return s, d, (e == nil) or Azaath.IsOn(e)
        end
    end

    -- 5. Consulta Livro de Feitiços
    local bookIndex = spellToBookIndex[id]
        or (sName and spellToBookIndex[sName])
        or (cleanName and spellToBookIndex[cleanName])
    if bookIndex and API and API.SpellCooldown then
        local ok, s, d, e = pcall(API.SpellCooldown, bookIndex, "spell")
        if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
            return s, d, (e == nil) or Azaath.IsOn(e)
        end
    end
end

local function GetButtonCooldown(b)
    local a = b.action
    if not (a and HasAction(a)) then return 0, 0, false end

    if GetActionInfo then
        local actionType, id = GetActionInfo(a)
        if actionType == "spell" and id then
            local sName = GetSpellNameByID(id)
            local cleanName = CleanSpellName(sName)

            -- O valor real do jogo vem antes do rastreador: o rastreador guarda
            -- um palpite no momento do lançamento (ex.: Fusão Sombria registra
            -- a base de 10 s, mas em combate o jogo aplica 2 min logo depois).
            local s, d, e = RealSpellCooldown(id, sName, cleanName)
            if s then return s, d, e end

            -- Valor secreto (combate): o palpite do rastreador pode estar errado
            -- (Fusão Sombria: base 10 s, real 2 min). Repassa os valores
            -- secretos ao frame nativo e só avisa se havia recarga registrada.
            local as, ad, ae, am = GetActionCooldown(a)
            if Azaath.AnySecret(as, ad) then
                local c = activeCooldowns[id]
                    or (sName and activeCooldowns[sName])
                    or (cleanName and activeCooldowns[cleanName])
                return as, ad, ae, am, (c and (c.start + c.duration) > GetTime()) and true or false
            end

            -- 1. Rastreador ativo: cobre os momentos em que o jogo devolve
            -- valores secretos (combate nos clientes novos)
            local cached = activeCooldowns[id]
                or (sName and activeCooldowns[sName])
                or (cleanName and activeCooldowns[cleanName])
            if cached then
                if (cached.start + cached.duration) > GetTime() then
                    return cached.start, cached.duration, true
                end
                activeCooldowns[id] = nil
                if sName then activeCooldowns[sName] = nil end
                if cleanName then activeCooldowns[cleanName] = nil end
            end

        elseif actionType == "macro" and id then
            local macroSpell = GetMacroSpell and GetMacroSpell(id)
            if macroSpell then
                if GetSpellCooldown then
                    local ok, s, d, e = pcall(GetSpellCooldown, macroSpell)
                    if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
                        return s, d, (e == nil) or Azaath.IsOn(e)
                    end
                end
                local clean = CleanSpellName(macroSpell)
                local cached = activeCooldowns[macroSpell] or (clean and activeCooldowns[clean])
                if cached and (cached.start + cached.duration) > GetTime() then
                    return cached.start, cached.duration, true
                end
            end

        elseif actionType == "item" and id then
            local getItemCD = Azaath.API.GetItemCooldown or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
            if getItemCD then
                local ok, s, d, e = pcall(getItemCD, id)
                if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
                    return s, d, (e == nil) or Azaath.IsOn(e)
                end
            end
        end
    end

    -- 6. Consulta nativa GetActionCooldown
    local aStart, aDuration, aEnable, aModRate = GetActionCooldown(a)
    if not Azaath.AnySecret(aStart, aDuration) and aStart and aDuration then
        local enabled = (aEnable == nil) or (not Azaath.IsSecret(aEnable) and Azaath.IsOn(aEnable))
        if aStart > 0 and aDuration > 0 then
            return aStart, aDuration, enabled, aModRate
        else
            return 0, 0, enabled, aModRate
        end
    end

    -- 7. Se for secret value, repassa ao frame C++
    return aStart, aDuration, aEnable, aModRate
end

-- Recarga secreta: objeto de duração do jogo (cliente 12.x)
local function SecretCooldownDuration(b)
    local a = b.action
    if C_ActionBar and C_ActionBar.GetActionCooldownDuration then
        local ok, d = pcall(C_ActionBar.GetActionCooldownDuration, a)
        if ok and d then return d end
    end
    if GetActionInfo and C_Spell and C_Spell.GetSpellCooldownDuration then
        local t, id = GetActionInfo(a)
        if t == "macro" and id and GetMacroSpell then id = GetMacroSpell(id) end
        if (t == "spell" or t == "macro") and id then
            local ok, d = pcall(C_Spell.GetSpellCooldownDuration, id)
            if ok and d then return d end
        end
    end
end

-- Formatador do jogo no mesmo formato do FormatCooldown (s, m:ss, h)
local cdFormatter
local function CooldownFormatter()
    if cdFormatter ~= nil then return cdFormatter or nil end
    cdFormatter = false
    if not (C_StringUtil and C_StringUtil.CreateNumericRuleFormatter) then return nil end
    local ok, f = pcall(C_StringUtil.CreateNumericRuleFormatter)
    if not (ok and f) then return nil end
    local DOWN = 2 -- arredonda para baixo (mesmo valor usado pelo BetterNamePlates)
    pcall(f.AddBreakpoint, f, { threshold = 0, step = 1, rounding = DOWN, format = "%d" })
    pcall(f.AddBreakpoint, f, { threshold = 60, format = "%d:%02d", components = {
        { div = 60, step = 1, rounding = DOWN }, { mod = 60, step = 1, rounding = DOWN } } })
    pcall(f.AddBreakpoint, f, { threshold = 3600, format = "%dh", components = {
        { div = 3600, step = 1, rounding = DOWN } } })
    cdFormatter = f
    return f
end

-- Liga o texto da recarga ao objeto de duração: o jogo atualiza o número
local function BindCooldownText(b, dur)
    if not (b.cdText and C_DurationUtil and C_DurationUtil.CreateDurationTextBinding) then return false end
    local fmt = CooldownFormatter()
    if not fmt then return false end
    local bind = b.cdBinding
    if not bind then
        local ok, nb = pcall(C_DurationUtil.CreateDurationTextBinding)
        if not (ok and nb) then return false end
        bind = nb
        pcall(bind.SetFontString, bind, b.cdText)
        pcall(bind.SetFormatter, bind, fmt)
        pcall(bind.SetExpiredText, bind, "")
        pcall(bind.SetZeroDurationText, bind, "")
        pcall(bind.SetUpdateInterval, bind, 0.1)
        b.cdBinding = bind
    end
    if not pcall(bind.SetDuration, bind, dur) then return false end
    pcall(bind.SetEnabled, bind, true)
    b.cdText:Show()
    return true
end

local function UnbindCooldownText(b)
    if b.cdBinding then pcall(b.cdBinding.SetEnabled, b.cdBinding, false) end
end

local function UpdateCooldown(b)
    local a = b.action
    if not (a and HasAction(a)) then
        b.cooldown:Hide()
        b.cdExpiration = nil
        b.cdSecret = nil
        if b.cdOverlay then b.cdOverlay:Hide() end
        if b.cdText then b.cdText:Hide() end
        if b.icon and b.icon.SetDesaturated then b.icon:SetDesaturated(false) end
        return
    end

    local start, duration, enable, modRate, tracked = GetButtonCooldown(b)

    -- Se são números normais em Lua:
    if not Azaath.AnySecret(start, duration) then
        b.cdSecret = nil
        UnbindCooldownText(b)
        local enabled = (enable == nil) or Azaath.IsOn(enable)
        local now = GetTime()
        local active = enabled and start and duration and (start > 0) and (duration > 0)
        local rem = active and ((start + duration) - now) or 0

        if active and rem > 0.05 then
            b.cooldown:Show()
            pcall(b.cooldown.SetCooldown, b.cooldown, start, duration)
            if duration > 1.5 then
                -- Recarga real da habilidade: exibe visual Azaath (pergaminho #c4a982 + número)
                b.cdExpiration = start + duration
                if b.cdOverlay then b.cdOverlay:Show() end
                if b.cdText then
                    b.cdText:SetText(FormatCooldown(rem))
                    b.cdText:Show()
                end
            else
                -- GCD (<= 1.5s): apenas o frame nativo roda, sem overlay opaco
                b.cdExpiration = nil
                if b.cdOverlay then b.cdOverlay:Hide() end
                if b.cdText then b.cdText:Hide() end
            end
        else
            -- Pronta / sem recarga
            b.cooldown:Hide()
            b.cdExpiration = nil
            if b.cdOverlay then b.cdOverlay:Hide() end
            if b.cdText then b.cdText:Hide() end
        end
        if b.icon and b.icon.SetDesaturated then
            local desat = (M.db and M.db.colors and M.db.colors.desaturateCooldown) and (b.cdExpiration ~= nil)
            b.icon:SetDesaturated(desat and true or false)
        end
    else
        -- Valores secretos (combate, cliente 12.x): o jogo entrega um objeto de
        -- duração que o frame nativo e um texto ligado a ele sabem usar sem o
        -- addon ler o número (mesmo caminho do BetterNamePlates).
        b.cdExpiration = nil
        local cd = b.cooldown
        cd:Show()
        local dur = SecretCooldownDuration(b)
        local applied = false
        if dur and cd.SetCooldownFromDurationObject then
            applied = pcall(cd.SetCooldownFromDurationObject, cd, dur)
        end
        if not applied then
            if modRate ~= nil then
                applied = pcall(cd.SetCooldown, cd, start, duration, modRate)
            end
            if not applied then pcall(cd.SetCooldown, cd, start, duration) end
        end

        -- pergaminho e número: só se houve um lançamento registrado (evita
        -- piscar na recarga global); saem no OnCooldownDone do frame nativo
        if tracked then
            b.cdSecret = true
            if b.cdOverlay then b.cdOverlay:Show() end
            if not (dur and BindCooldownText(b, dur)) and b.cdText then b.cdText:Hide() end
        else
            if not b.cdSecret then
                if b.cdOverlay then b.cdOverlay:Hide() end
                UnbindCooldownText(b)
                if b.cdText then b.cdText:Hide() end
            end
        end
        if b.icon and b.icon.SetDesaturated then
            local desat = (M.db and M.db.colors and M.db.colors.desaturateCooldown) and (b.cdSecret and true or false)
            b.icon:SetDesaturated(desat and true or false)
        end
    end
end

local function UpdateState(b)
    local a = b.action
    local checked = false
    if a and HasAction(a) then
        local cur = IsCurrentAction(a)
        local rep = IsAutoRepeatAction(a)
        if not Azaath.AnySecret(cur, rep) and (cur or rep) then
            checked = true
        end
    end
    if b:GetChecked() ~= checked then
        b:SetChecked(checked)
    end
end

local function UpdateCount(b)
    local a = b.action
    if a and HasAction(a) and (IsConsumableAction(a) or IsStackableAction(a)) then
        local n = GetActionCount(a)
        if Azaath.IsSecret(n) then
            b.count:SetText(n or "")
        elseif type(n) == "number" and n > 1 then
            b.count:SetText(n > 9999 and "*" or n)
        else
            b.count:SetText("")
        end
    else
        b.count:SetText("")
    end
end

local function IsHelpfulActionSlot(action)
    if not (action and HasAction(action) and GetActionInfo) then return false end
    local kind, id = GetActionInfo(action)
    if Azaath.AnySecret(kind, id) then return false end

    local spellKey
    if kind == "spell" and id then
        spellKey = id
    elseif kind == "macro" and id and GetMacroSpell then
        local ok, ms1, _, ms3 = pcall(GetMacroSpell, id)
        local ms = (type(ms3) == "number" and ms3) or ms1
        if ok and ms and not Azaath.IsSecret(ms) then
            spellKey = ms
        end
    end

    if spellKey then
        local spellName = (type(spellKey) == "number" and GetSpellNameByID(spellKey))
            or (type(spellKey) == "string" and spellKey) or nil
        local helpful, harmful
        if _G.C_Spell and _G.C_Spell.IsSpellHelpful then
            local ok, res = pcall(_G.C_Spell.IsSpellHelpful, spellKey)
            if ok and not Azaath.IsSecret(res) then helpful = res end
        end
        if helpful == nil and _G.IsHelpfulSpell then
            local ok, res = pcall(_G.IsHelpfulSpell, spellName or spellKey)
            if ok and not Azaath.IsSecret(res) then helpful = res end
        end
        if _G.C_Spell and _G.C_Spell.IsSpellHarmful then
            local ok, res = pcall(_G.C_Spell.IsSpellHarmful, spellKey)
            if ok and not Azaath.IsSecret(res) then harmful = res end
        end
        if harmful == nil and _G.IsHarmfulSpell then
            local ok, res = pcall(_G.IsHarmfulSpell, spellName or spellKey)
            if ok and not Azaath.IsSecret(res) then harmful = res end
        end
        return (helpful == true or helpful == 1) and not (harmful == true or harmful == 1)
    end

    if kind == "item" and id then
        local fnHelp = (_G.C_Item and _G.C_Item.IsHelpfulItem) or _G.IsHelpfulItem
        local fnHarm = (_G.C_Item and _G.C_Item.IsHarmfulItem) or _G.IsHarmfulItem
        local helpful, harmful
        if fnHelp then
            local ok, res = pcall(fnHelp, id)
            if ok and not Azaath.IsSecret(res) then helpful = res end
        end
        if fnHarm then
            local ok, res = pcall(fnHarm, id)
            if ok and not Azaath.IsSecret(res) then harmful = res end
        end
        return (helpful == true or helpful == 1) and not (harmful == true or harmful == 1)
    end

    return false
end

-- Impede que curas e buffs caiam automaticamente em softfriend / softinteract sem target:
-- sem alvo amigável selecionado, força "player"; com alvo amigo selecionado, usa "target".
local function ApplyButtonUnitDriver(b)
    if InCombatLockdown() then
        if not b.pendingUnitDriver then
            b.pendingUnitDriver = true
            Azaath:RunOutOfCombat(function()
                b.pendingUnitDriver = nil
                ApplyButtonUnitDriver(b)
            end)
        end
        return
    end
    local bar = b:GetParent()
    local idx = b:GetAttribute("index")
    local support = Azaath.db and Azaath.db.actioncam and Azaath.db.actioncam.supportModeActive == true
    local mode = support and "support" or "self"

    if bar and bar.def and bar.def.pageDriver and idx then
        b.helpfulCache = b.helpfulCache or {}
        for page = 1, 11 do
            local slot = idx + (page - 1) * NUM_BUTTONS
            local rule = IsHelpfulActionSlot(slot) and mode or nil
            if b.helpfulCache[slot] ~= rule then
                b.helpfulCache[slot] = rule
                b:SetAttribute("helpful-" .. slot, rule)
            end
        end
    elseif b.action then
        b.helpfulCache = b.helpfulCache or {}
        local slot = b.action
        local rule = IsHelpfulActionSlot(slot) and mode or nil
        if b.helpfulCache[slot] ~= rule then
            b.helpfulCache[slot] = rule
            b:SetAttribute("helpful-" .. slot, rule)
        end
    end

    local act = b:GetAttribute("action")
    local ht = (bar and bar:GetAttribute("helptarget"))
        or ((UnitExists("target") and UnitCanAssist("player", "target")) and "target" or "player")
    if b:GetAttribute("helptarget") ~= ht then
        b:SetAttribute("helptarget", ht)
    end
    local activeRule = act and b:GetAttribute("helpful-" .. act)
    local wantUnit
    if activeRule then
        if activeRule == "support" then
            wantUnit = ht
        elseif ht == "target" then
            wantUnit = "target"
        else
            wantUnit = "player"
        end
    end
    if b:GetAttribute("unit") ~= wantUnit then
        b:SetAttribute("unit", wantUnit)
    end
end

local function UpdateButton(b)
    local a = b.action
    local hasAction = a and HasAction(a)
    if hasAction then
        b.icon:SetTexture(GetActionTexture(a))
        b.icon:Show()
        if b.hatch then b.hatch:Show() end
        b.outOfRange = nil
        UpdateUsable(b)
    else
        b.icon:Hide()
        if b.hatch then b.hatch:Hide() end
        b.outOfRange = nil
        b.cdExpiration = nil
        if b.cdOverlay then b.cdOverlay:Hide() end
        if b.cdText then b.cdText:Hide() end
    end
    ApplyButtonUnitDriver(b)
    UpdateCooldown(b)
    UpdateState(b)
    UpdateCount(b)
    UpdateBorder(b)
    if b.macroName then
        local showMacro = M.db and M.db.text and M.db.text.showMacroText
        if showMacro and hasAction and GetActionText then
            local txt = GetActionText(a)
            if txt and not Azaath.IsSecret(txt) and txt ~= "" then
                b.macroName:SetText(txt)
                b.macroName:Show()
            else
                b.macroName:Hide()
            end
        else
            b.macroName:Hide()
        end
    end
end

local function ForEachButton(fn)
    for i = 1, #buttons do fn(buttons[i]) end
end

function M:RefreshUnitDrivers()
    ForEachButton(ApplyButtonUnitDriver)
end

-- /azaath cd [nome]: mostra no chat o que o jogo responde sobre a recarga de
-- cada botão (filtra pelo nome da habilidade; sem nome, só os que têm recarga)
function Azaath.DebugCooldowns(filter)
    local function v(x)
        if Azaath.IsSecret(x) then return "SECRETO" end
        if type(x) == "number" then return format("%.1f", x) end
        return tostring(x)
    end
    local now = GetTime()
    local out = DEFAULT_CHAT_FRAME
    out:AddMessage(format("|cffe3c78bAzaath cd|r agora=%.1f filtro=%s", now, filter ~= "" and filter or "-"))
    local shown = 0
    for i = 1, #buttons do
        local b = buttons[i]
        local a = b.action
        if a and HasAction(a) and GetActionInfo then
            local t, id = GetActionInfo(a)
            local name = (t == "spell" and id and GetSpellNameByID(id))
                or (t == "macro" and id and GetMacroSpell and GetMacroSpell(id)) or tostring(id)
            local as, ad, ae = GetActionCooldown(a)
            local bs, bd, be = GetButtonCooldown(b)
            local match
            if filter and filter ~= "" then
                match = type(name) == "string" and name:lower():find(filter, 1, true)
            else
                match = Azaath.AnySecret(as, bs) or (as and as > 0 and ad and ad > 1.5) or (bs and bs > 0)
                    or b.cdExpiration
            end
            if match then
                shown = shown + 1
                out:AddMessage(format("[%d] %s %s id=%s  ação: %s/%s/%s  botão: %s/%s/%s  exp=%s vis=%s",
                    a, t or "?", tostring(name), tostring(id), v(as), v(ad), v(ae), v(bs), v(bd), v(be),
                    b.cdExpiration and format("%.1f", b.cdExpiration - now) or "-",
                    tostring(b.cooldown:IsShown())))
                if t == "spell" and id then
                    if C_Spell and C_Spell.GetSpellCooldown then
                        local ok, info = pcall(C_Spell.GetSpellCooldown, id)
                        if ok and type(info) == "table" then
                            out:AddMessage(format("    C_Spell: início=%s dur=%s ativo=%s modRate=%s cat=%s",
                                v(info.startTime), v(info.duration), v(info.isEnabled), v(info.modRate),
                                v(info.activeCategory)))
                        else
                            out:AddMessage("    C_Spell: " .. tostring(info))
                        end
                    end
                    if GetSpellCooldown then
                        local ok, s, d, e = pcall(GetSpellCooldown, id)
                        out:AddMessage(format("    GetSpellCooldown: %s %s/%s/%s", tostring(ok), v(s), v(d), v(e)))
                    end
                    if GetSpellBaseCooldown then
                        local ok, base = pcall(GetSpellBaseCooldown, id)
                        out:AddMessage(format("    base=%s", ok and v(base) or "erro"))
                    end
                    local c = activeCooldowns[id] or (name and activeCooldowns[name])
                    out:AddMessage(c and format("    rastreador: início=%.1f dur=%.1f", c.start, c.duration)
                        or "    rastreador: -")
                    out:AddMessage(format("    12.x: durAção=%s durFeitiço=%s duração=%s fromDur=%s texto=%s formato=%s ligado=%s",
                        tostring(C_ActionBar and C_ActionBar.GetActionCooldownDuration ~= nil),
                        tostring(C_Spell and C_Spell.GetSpellCooldownDuration ~= nil),
                        type(SecretCooldownDuration(b)),
                        tostring(b.cooldown.SetCooldownFromDurationObject ~= nil),
                        tostring(C_DurationUtil and C_DurationUtil.CreateDurationTextBinding ~= nil),
                        tostring(CooldownFormatter() ~= nil),
                        tostring(b.cdBinding ~= nil)))
                end
            end
        end
    end
    if shown == 0 then out:AddMessage("nenhum botão encontrado") end
end

--------------------------------------------------------------------------------
-- Scripts dos botões
--------------------------------------------------------------------------------
local function Button_OnAttributeChanged(self, name, value)
    if name == "action" then
        self.action = value
        UpdateButton(self)
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end
end

local function Button_OnEnter(self)
    if not (self.action and HasAction(self.action)) then return end
    GameTooltip_SetDefaultAnchor(GameTooltip, self)
    GameTooltip:SetAction(self.action)
end

local function Button_OnLeave(self)
    GameTooltip:Hide()
end

-- PickupAction/PlaceAction são protegidas em combate quando chamadas por addon
-- (a Blizzard pode, pois o código dela é seguro). Sem esta guarda, arrastar em
-- combate gera ADDON_ACTION_BLOCKED. Clicar num botão segurando uma magia
-- continua funcionando em combate: isso passa pelo clique seguro (UseAction).
local function Button_OnDragStart(self)
    if InCombatLockdown() then return end
    if not Azaath.API.ActionBarsLocked() or IsModifiedClick("PICKUPACTION") then
        PickupAction(self.action)
    end
end

local function Button_OnReceiveDrag(self)
    if InCombatLockdown() then return end
    PlaceAction(self.action)
end

local function Button_PostClick(self)
    UpdateState(self) -- CheckButton alterna "checked" sozinho; corrigimos pelo estado real
end

--------------------------------------------------------------------------------
-- Arte do losango da skin Black Desert, mantida para a postura do layout
-- "split" (StancePetBars.lua) e para o contador de municao (AmmoFrame.lua).
-- As skins de barras Reforged e Losyx ("bdo") foram removidas do addon.
--------------------------------------------------------------------------------
local function IsBlizz() return Azaath.IsBlizzBars and Azaath.IsBlizzBars() and Azaath.BlizzBar ~= nil end
local function BDOTex(n) return Azaath.media.path .. "BDO\\Bar\\" .. n end

-- Ícone no losango: o da frente fica menor (Azaath.BDO_BAR.icon do botão) com
-- máscara de bordas esfumadas, e uma cópia escura em tamanho cheio atrás
-- cobre as pontas do losango. A cópia segue o ícone (textura e visibilidade).
function Azaath.BDOIconLayers(b, icon, size)
    local diamond = b:CreateMaskTexture()
    diamond:SetTexture(BDOTex("Mask"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    diamond:SetAllPoints(b)
    local front = b:CreateMaskTexture()
    front:SetTexture(BDOTex("IconMask"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    front:SetAllPoints(b)
    icon:AddMaskTexture(front)
    local back = b:CreateTexture(nil, "BACKGROUND", nil, 4)
    back:SetAllPoints(b)
    back:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    back:SetVertexColor(0.32, 0.31, 0.33)
    if back.SetDesaturation then back:SetDesaturation(0.35) end
    back:AddMaskTexture(diamond)
    back:SetTexture(icon:GetTexture())
    if icon:IsShown() then back:Show() else back:Hide() end
    hooksecurefunc(icon, "SetTexture", function(_, tex) back:SetTexture(tex) end)
    hooksecurefunc(icon, "Show", function() back:Show() end)
    hooksecurefunc(icon, "Hide", function() back:Hide() end)
    if icon.SetShown then hooksecurefunc(icon, "SetShown", function(_, v) back:SetShown(v) end) end
    return diamond, back
end

function Azaath.BDOPlaceIcon(b, icon, r)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", b, "CENTER")
    icon:SetSize(2 * r * Azaath.BDO_BAR.icon, 2 * r * Azaath.BDO_BAR.icon)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
end

local function BDOSkinButton(b, wing, radius)
    local G = Azaath.BDO_BAR
    local kind = wing and "Wing" or "Slot"
    local r = radius or (wing and G.wr or G.r)
    if b.bdoKind == kind .. r then return end
    b.bdoKind = kind .. r
    local t = b.bdo
    if not t then
        t = {}
        b.bdo = t
        t.bg = b:CreateTexture(nil, "BACKGROUND", nil, 2)
        t.bg:SetAllPoints(b)
        -- vidro e moldura acima da espiral de recarga (camada de texto, b + 5)
        t.gloss = b.textLayer:CreateTexture(nil, "BACKGROUND", nil, 1)
        t.gloss:SetAllPoints(b)
        t.frame = b.textLayer:CreateTexture(nil, "BACKGROUND", nil, 2)
        t.frame:SetAllPoints(b)
        t.proc = b.textLayer:CreateTexture(nil, "ARTWORK", nil, 3)
        t.proc:SetPoint("CENTER", b, "CENTER")
        t.proc:SetBlendMode("ADD")
        t.proc:Hide()
        local ag = t.proc:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local al = ag:CreateAnimation("Alpha")
        al:SetFromAlpha(0.55)
        al:SetToAlpha(1)
        al:SetDuration(0.55)
        t.procAnim = ag
        -- ícone, recarga e estados recortados em losango
        if b.CreateMaskTexture and b.icon.AddMaskTexture then
            local m = Azaath.BDOIconLayers(b, b.icon)
            for _, tex in ipairs({ b.cdOverlay, b:GetHighlightTexture(), b:GetPushedTexture(),
                b.GetCheckedTexture and b:GetCheckedTexture() or nil }) do
                if tex and tex.AddMaskTexture then tex:AddMaskTexture(m) end
            end
            t.mask = m
        end
        if not b.keyBox then
            -- layout sem caixinha de tecla: cria uma e põe o texto da tecla nela
            local box = Azaath.CreateKeyBox(b)
            box:SetFrameLevel(b.textLayer:GetFrameLevel() - 1)
            b.hotkey:ClearAllPoints()
            b.hotkey:SetPoint("CENTER", box, "CENTER", 0, 0)
            b.hotkey:SetJustifyH("CENTER")
            box:Hide()
            b.keyBox = box
        end
    end

    -- some a arte Azaath do botão
    b:SetBackdropColor(0, 0, 0, 0)
    if b.SetBackdropBorderColor then b:SetBackdropBorderColor(0, 0, 0, 0) end
    GetSlotBorder(b):SetAlpha(0)
    if b.hatch then b.hatch:SetAlpha(0) end

    t.bg:SetTexture(BDOTex(kind .. "BG"))
    t.gloss:SetTexture(BDOTex(kind .. "Gloss"))
    t.frame:SetTexture(BDOTex(kind .. "Frame"))
    t.proc:SetTexture(BDOTex(kind .. "Proc"))
    local pb = wing and G.procBox.wing * r / G.wr or G.procBox.slot * r / G.r
    t.proc:SetSize(pb, pb)

    b.cdOverlay:ClearAllPoints()
    b.cdOverlay:SetAllPoints(b)
    Azaath.BDOPlaceIcon(b, b.icon, r)
    for _, tex in ipairs({ b:GetHighlightTexture(), b:GetPushedTexture(), b.GetCheckedTexture and b:GetCheckedTexture() or nil }) do
        if tex then tex:ClearAllPoints(); tex:SetAllPoints(b) end
    end
    b.cdOverlay:SetTexture(Azaath.media.blank)
    b.cdOverlay:SetVertexColor(0.235, 0.133, 0.44, 0.28) -- roxo translúcido da recarga
    local cd = b.cooldown
    cd:ClearAllPoints()
    cd:SetAllPoints(b)
    if cd.SetSwipeTexture then pcall(cd.SetSwipeTexture, cd, BDOTex("Mask")) end
    if cd.SetSwipeColor then pcall(cd.SetSwipeColor, cd, 0, 0, 0, 0.45) end
    if cd.SetDrawEdge then pcall(cd.SetDrawEdge, cd, false) end

    -- área de clique: o quadrado dentro do losango (sem invadir os vizinhos)
    local ins = math.floor(r * 0.3)
    b:SetHitRectInsets(ins, ins, ins, ins)

    local fontB = Azaath.media.fontBDOB or Azaath.media.font
    b.cdText:SetFont(fontB, math.floor(r * (wing and 0.64 or 0.6) + 0.5), "OUTLINE")
    b.cdText:SetTextColor(0.96, 0.94, 1)
    b.cdText:SetShadowOffset(1, -1)
    b.cdText:SetShadowColor(0, 0, 0, 0.8)
    b.cdText:ClearAllPoints()
    b.cdText:SetPoint("CENTER", b, "CENTER", 0, 1)

    -- plaquinha da tecla no vértice de baixo, dentro do losango
    local box = b.keyBox
    local key = BDOTex("Key")
    box:SetHeight(G.keyH)
    box.left:SetTexture(key); box.left:SetTexCoord(0, 0.5, 0, 1); box.left:SetWidth(G.keyH / 2)
    box.right:SetTexture(key); box.right:SetTexCoord(0.5, 1, 0, 1); box.right:SetWidth(G.keyH / 2)
    box.mid:SetTexture(key); box.mid:SetTexCoord(0.49, 0.51, 0, 1)
    box.minW, box.pad, box.capsW = G.keyH + 2, 8, G.keyH
    box:ClearAllPoints()
    box:SetPoint("CENTER", b, "BOTTOM", 0, r * 0.42)
    b.hotkey:SetFont(fontB, r < 20 and 9 or (wing and 9.5 or 10.5), "")
    b.hotkey:SetTextColor(0.94, 0.91, 0.85)
    b.hotkey:SetShadowOffset(1, -1)
    b.hotkey:SetShadowColor(0, 0, 0, 0.9)

    b.count:SetFont(fontB, wing and 11 or 13, "OUTLINE")
    b.count:ClearAllPoints()
    b.count:SetPoint("RIGHT", b, "RIGHT", -r * 0.3, 0)
end

Azaath.BDOSkinButton = BDOSkinButton -- postura (StancePetBars.lua)

--------------------------------------------------------------------------------
-- Construção
--------------------------------------------------------------------------------
local function CreateButton(bar, index, size, keyBox)
    local name = format("AzaathUIBar%dButton%d", bar.def.id, index)

    local b = CreateFrame("CheckButton", name, bar, "SecureActionButtonTemplate")
    b:SetWidth(size)
    b:SetHeight(size)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:RegisterForDrag("LeftButton", "RightButton")
    b:EnableMouse(true)

    -- Atributos seguros
    b:SetAttribute("type", "action")
    b:SetAttribute("index", index)
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("checkselfcast", true)   -- Alt+clique = auto-alvo (padrão Blizzard)
    b:SetAttribute("checkfocuscast", true)
    b:SetAttribute("_childupdate-actionpage", [[
        local act = self:GetAttribute("index") + (tonumber(message) - 1) * 12
        self:SetAttribute("action", act)
        local rule = self:GetAttribute("helpful-" .. act)
        if not rule then
            self:SetAttribute("unit", nil)
        else
            local msg = self:GetAttribute("helptarget") or "player"
            if rule == "support" then
                self:SetAttribute("unit", msg)
            elseif msg == "target" then
                self:SetAttribute("unit", "target")
            else
                self:SetAttribute("unit", "player")
            end
        end
    ]])
    b:SetAttribute("_childupdate-helptarget", [[
        self:SetAttribute("helptarget", message)
        local act = self:GetAttribute("action")
        local rule = act and self:GetAttribute("helpful-" .. act)
        if not rule then
            self:SetAttribute("unit", nil)
        elseif rule == "support" then
            self:SetAttribute("unit", message)
        elseif message == "target" then
            self:SetAttribute("unit", "target")
        else
            self:SetAttribute("unit", "player")
        end
    ]])

    -- Visual: slot escuro, borda fina, ícone recortado, textos
    Azaath.SkinButton(b, name, { keyBox = keyBox })

    b:SetScript("OnAttributeChanged", Button_OnAttributeChanged)
    b:SetScript("OnEnter", Button_OnEnter)
    b:SetScript("OnLeave", Button_OnLeave)
    b:SetScript("OnDragStart", Button_OnDragStart)
    b:SetScript("OnReceiveDrag", Button_OnReceiveDrag)
    b:SetScript("PostClick", Button_PostClick)

    b.bindingCommand = format(bar.def.binding, index)

    -- Slot inicial (o driver de página da barra principal sobrescreve logo depois)
    b:SetAttribute("action", (bar.def.page - 1) * NUM_BUTTONS + index)

    buttons[#buttons + 1] = b
    return b
end

--------------------------------------------------------------------------------
-- Geometria de cada barra conforme a disposição escolhida.
--   "az": barra principal à direita e barras secundárias à esquerda da vida.
--   "split": barra 1 à direita e barra 2 à esquerda, na base da tela.
--------------------------------------------------------------------------------
-- Opção 2 (split): octógonos com filete dourado, abas de tecla inclinadas e faixa escura com linha dourada
-- atrás de cada bloco (referência do usuário). As texturas vêm de tools/split-bar-concept/gen.js.
local SPLIT_MARGIN = 32 -- distância da borda da tela
local function ABTex(n) return Azaath.media.path .. "ActionBar" .. string.char(92) .. n end

local function SplitStyleKeyBox(box)
    if box.split then return end
    box.split = true
    local tex, cap = ABTex("SplitKeyTab"), 10 / 64
    box:SetHeight(15)
    if box.left then box.left:SetTexture(tex); box.left:SetTexCoord(0, cap, 0, 1); box.left:SetWidth(10) end
    if box.right then box.right:SetTexture(tex); box.right:SetTexCoord(1 - cap, 1, 0, 1); box.right:SetWidth(10) end
    if box.mid then box.mid:SetTexture(tex); box.mid:SetTexCoord(cap, 1 - cap, 0, 1) end
    box.minW, box.pad, box.capsW = 24, 16, 20
end

local function SplitSkinButton(b, size)
    local inset = math.floor(size * 0.11 + 0.5)
    if b.splitInset ~= inset then
        b.splitInset = inset
        for _, t in ipairs({ b.icon, b.cdOverlay, b.cooldown }) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
            t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
        end
        if Azaath.StyleCooldown then Azaath.StyleCooldown(b, math.max(28, size - inset)) end
    end
    if b.splitOn then return end
    b.splitOn = true
    b:SetBackdropColor(0, 0, 0, 0)
    if b.SetBackdropBorderColor then b:SetBackdropBorderColor(0, 0, 0, 0) end
    GetSlotBorder(b):SetAlpha(0)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(b)
    bg:SetTexture(ABTex("SplitSlotBg"))
    local ring = b.textLayer:CreateTexture(nil, "ARTWORK")
    ring:SetAllPoints(b)
    ring:SetTexture(ABTex("SplitSlot"))
    b.splitRing = ring
    if b.keyBox then
        SplitStyleKeyBox(b.keyBox)
        b.keyBox.minW = math.max(24, math.floor(size * 0.7 + 0.5)) -- aba com ~70% da largura do botão
        b.keyBox:ClearAllPoints()
        b.keyBox:SetPoint("TOP", b, "BOTTOM", 0, -3)
    end
    b.hotkey:SetFont(Azaath.media.font, 11, "")
    b.hotkey:SetTextColor(0.93, 0.93, 0.91)
end

-- Faixa de vidro atrás das duas fileiras: a da esquerda (barra 2) termina inclinada para o centro e a
-- da direita (barra 1) começa inclinada ("/" nas duas), com degradê e filetes, como na referência.
local function SplitDeco(bar, size, spacing, left)
    local d = bar.splitDeco
    if not d then
        d = CreateFrame("Frame", nil, bar)
        d:SetFrameLevel(math.max(1, bar:GetFrameLevel() - 1))
        d.mid = d:CreateTexture(nil, "BACKGROUND")
        d.mid:SetTexture(ABTex("SplitBandMid"))
        d.cap = d:CreateTexture(nil, "BACKGROUND")
        d.cap:SetTexture(ABTex(left and "SplitBandSlantA" or "SplitBandSlantB"))
        d.cap:SetWidth(24)
        d.fade = d:CreateTexture(nil, "BACKGROUND")
        d.fade:SetTexture(ABTex("SplitBandFade"))
        d.fade:SetWidth(48)
        if not left then d.fade:SetTexCoord(1, 0, 0, 1) end -- esmaece para a borda da tela
        d.line = d:CreateTexture(nil, "ARTWORK")
        d.line:SetTexture(Azaath.media.blank)
        d.line:SetVertexColor(0.80, 0.66, 0.38, 0.45)
        d.dots = {}
        for k = 1, 3 do
            local t = d:CreateTexture(nil, "OVERLAY")
            t:SetTexture(Azaath.media.path .. "Diamond")
            t:SetVertexColor(0.92, 0.76, 0.44, 0.8)
            t:SetWidth(8)
            t:SetHeight(8)
            d.dots[k] = t
        end
        bar.splitDeco = d
    end
    local keyH = KEYBOX_H + 3
    local rowStep = size + spacing + keyH
    local top, bottom = size * 0.55, rowStep + size * 0.35
    local lineY = size + keyH + spacing / 2
    local outer, inner = size * 0.6, size * (left and 0.7 or 0.3)
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT", bar, "TOPLEFT", -(left and outer or inner), -top)
    d:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", (left and inner or outer), -bottom)
    d.cap:ClearAllPoints()
    d.mid:ClearAllPoints()
    d.fade:ClearAllPoints()
    if left then
        d.cap:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
        d.cap:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 0)
        d.fade:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
        d.fade:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 0)
        d.mid:SetPoint("TOPLEFT", d.fade, "TOPRIGHT", 0, 0)
        d.mid:SetPoint("BOTTOMRIGHT", d.cap, "BOTTOMLEFT", 0, 0)
    else
        d.cap:SetPoint("TOPLEFT", d, "TOPLEFT", 0, 0)
        d.cap:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 0)
        d.fade:SetPoint("TOPRIGHT", d, "TOPRIGHT", 0, 0)
        d.fade:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 0)
        d.mid:SetPoint("TOPLEFT", d.cap, "TOPRIGHT", 0, 0)
        d.mid:SetPoint("BOTTOMRIGHT", d.fade, "BOTTOMLEFT", 0, 0)
    end
    d.line:ClearAllPoints()
    d.line:SetPoint("TOPLEFT", d, "TOPLEFT", 8, -(lineY - top))
    d.line:SetPoint("TOPRIGHT", d, "TOPRIGHT", -8, -(lineY - top))
    d.line:SetHeight(1)
    local W = bar:GetWidth()
    for k, t in ipairs(d.dots) do
        t:ClearAllPoints()
        t:SetPoint("CENTER", bar, "TOPLEFT", W * (0.25 * k), -lineY)
    end
    d:Show()
end

--[[ Geometria flexível ("Edição Inteligente") --------------------------------
    Cada barra tem buttonSize, cols, numButtons, scale, offsetX e offsetY. "cols"
    é quantos botões por linha (horizontal) ou por fileira/coluna (vertical),
    escolhido barra a barra; "numButtons" é o total de botões que a barra mostra
    (1 a 12, vale em todas as skins) e actionbars.orientation decide a direção do
    crescimento. A posição de fábrica vem da disposição ("az"/"split") e o
    deslocamento livre do Modo de Edição (offsetX/offsetY) é somado por cima dela.
--------------------------------------------------------------------------- ]]
local KEY_STEP = KEYBOX_H + 3

-- Medidas de uma barra (tamanho do botão, grade e caixa final).
local function BarMetrics(id, db)
    local bcfg = db["bar" .. id] or {}
    local nBtn = Azaath.GetBarButtonCount(id, db)
    local defSize = ((id == 1) and (db.buttonSize or 46)) or (db.smallSize or 36)
    local size = (bcfg.buttonSize and bcfg.buttonSize > 0) and bcfg.buttonSize or defSize
    if size < 12 then size = 12 end
    local spacing = db.spacing or 6
    local perLine = (bcfg.cols and bcfg.cols > 0) and math.min(nBtn, bcfg.cols) or math.min(nBtn, 6)
    local vertical = (db.orientation == "vertical")
    local cols, rows
    if vertical then
        rows = perLine                    -- botões por fileira (coluna)
        cols = math.ceil(nBtn / rows)
    else
        cols = perLine                    -- botões por linha
        rows = math.ceil(nBtn / cols)
    end
    local keyStep = IsElegancyBars(db) and 0 or KEY_STEP
    local cellW, cellH = size + spacing, size + spacing + keyStep
    return {
        nBtn = nBtn,
        size = size, perLine = perLine, spacing = spacing, vertical = vertical,
        cols = cols, rows = rows, cellW = cellW, cellH = cellH, keyH = keyStep,
        width = cols * cellW - spacing,
        height = rows * cellH - spacing,
    }
end

-- Posição de fábrica de cada barra na disposição escolhida.
local function BarBase(id, db, m1, m2)
    local y = db.offsetY or 34
    local ox = db.offsetX or 0
    if IsElegancyBars(db) and (db.bars or 3) <= 2 and not Azaath.IsSplitLayout(db.layout) then
        if id == 1 then return "BOTTOM", Azaath.root, "BOTTOM", ox, y end
        if id == 2 then return "BOTTOM", Azaath.root, "BOTTOM", ox, y + m1.height + 6 end
    end
    if Azaath.IsSplitLayout(db.layout) then
        if id == 1 then return "BOTTOMRIGHT", Azaath.root, "BOTTOMRIGHT", -SPLIT_MARGIN + ox, y end
        if id == 2 then return "BOTTOMLEFT", Azaath.root, "BOTTOMLEFT", SPLIT_MARGIN + ox, y end
        if id == 3 then return "BOTTOMLEFT", Azaath.root, "BOTTOMLEFT", SPLIT_MARGIN + ox, y + m2.height + 10 end
        return "BOTTOMRIGHT", Azaath.root, "BOTTOMRIGHT", -SPLIT_MARGIN + ox, y + m1.height + 10
    end
    local pCfg = Azaath.db.unitframes and Azaath.db.unitframes.player
    local pWidth = (pCfg and pCfg.width) or 270
    local pScale = (pCfg and pCfg.scale and pCfg.scale > 0) and pCfg.scale or 1
    local side = math.floor((pWidth * pScale) / 2) + 22 + ox
    if id == 1 then return "BOTTOMLEFT", Azaath.root, "BOTTOM", side, y end
    if id == 2 then return "BOTTOMRIGHT", Azaath.root, "BOTTOM", -side, y end
    if id == 3 then return "BOTTOMRIGHT", Azaath.root, "BOTTOM", -side, y + m2.height + 10 end
    return "BOTTOMLEFT", Azaath.root, "BOTTOM", side, y + m1.height + 10
end

-- Aplica medidas, posição e grade dos botões a uma barra já criada.
local function LayoutBar(bar, id, db)
    local m1, m2 = BarMetrics(1, db), BarMetrics(2, db)
    local m = BarMetrics(id, db)
    local bcfg = db["bar" .. id] or {}
    local scale = (bcfg.scale and bcfg.scale > 0) and bcfg.scale or (db.scale or 1)
    bar:SetScale(scale > 0 and scale or 1)
    bar:SetWidth(m.width)
    bar:SetHeight(m.height)
    local point, rel, relPoint, x, y = BarBase(id, db, m1, m2)
    bar:ClearAllPoints()
    bar:SetPoint(point, rel, relPoint, x + (bcfg.offsetX or 0), y + (bcfg.offsetY or 0))
    local barStyle = GetBarStyle(db)
    local isSplit = Azaath.IsSplitLayout(db.layout)
    local restyle = (not isSplit) and (bar._azStyledMode ~= nil and bar._azStyledMode ~= barStyle)
    if isSplit then bar._azStyledMode = nil else bar._azStyledMode = barStyle end
    for i, b in ipairs(bar.buttons or {}) do
        local r, c
        if m.vertical then
            r, c = (i - 1) % m.rows, math.floor((i - 1) / m.rows)
        else
            r, c = math.floor((i - 1) / m.cols), (i - 1) % m.cols
        end
        b:SetWidth(m.size)
        b:SetHeight(m.size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", c * m.cellW, -r * m.cellH)
        if isSplit then
            SplitSkinButton(b, m.size)
        else
            if restyle and b.icon then
                Azaath.StyleButton(b, b.icon)
                UpdateButton(b)
            end
            if Azaath.StyleCooldown then
                Azaath.StyleCooldown(b, m.size)
            end
        end
        -- estilo aplicado em todos (troca de skin com botões ocultos não deixa
        -- os que voltarem com a arte antiga); só os primeiros m.nBtn aparecem
        if i <= m.nBtn then b:Show() else b:Hide() end
    end
    -- arte da faixa de vidro (split): horizontal mantém a faixa inclinada;
    -- na vertical fica só o anel octogonal de cada botão.
    if Azaath.IsSplitLayout(db.layout) then
        if m.vertical then
            if bar.splitDeco then bar.splitDeco:Hide() end
        else
            SplitDeco(bar, m.size, m.spacing, id ~= 1)
        end
    elseif bar.splitDeco then
        bar.splitDeco:Hide()
    end
    if IsElegancyBars(db) then
        if not bar.elegancyBg then
            local bg = CreateFrame("Frame", nil, bar)
            bg:SetPoint("TOPLEFT", bar, "TOPLEFT", -2, 2)
            bg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 2, -2)
            bg:SetFrameLevel(math.max(0, bar:GetFrameLevel() - 1))
            if Azaath.SkinElegancyBox then Azaath.SkinElegancyBox(bg, 0.88, 0, 0, 0, 1, true) end
            bar.elegancyBg = bg
        end
        bar.elegancyBg:Show()
    elseif bar.elegancyBg then
        bar.elegancyBg:Hide()
    end
    if Azaath.ClampToScreen then Azaath.ClampToScreen(bar) end
    return m
end

local function CreateBar(def, db, count)
    -- já existe (ApplyLayout pode criar antes do Build): criar de novo deixaria a
    -- cópia antiga, com o mesmo nome global, congelada por baixo da nova ("fantasma")
    if bars[def.id] then return bars[def.id] end
    local m = BarMetrics(def.id, db)

    local bar = CreateFrame("Frame", "AzaathUIBar" .. def.id, Azaath.root, "SecureHandlerStateTemplate")
    bar.def = def
    bar.buttons = {}
    bar:SetWidth(m.width)
    bar:SetHeight(m.height)
    bar:SetFrameStrata("MEDIUM")
    bar:SetFrameLevel(10)
    local point, rel, relPoint, x, y = BarBase(def.id, db, BarMetrics(1, db), BarMetrics(2, db))
    bar:SetPoint(point, rel, relPoint, x, y)

    local nBtn = def.numButtons or NUM_BUTTONS
    for i = 1, nBtn do
        local b = CreateButton(bar, i, m.size, true)
        bar.buttons[i] = b
        local baseLevel = bar:GetFrameLevel() + 2
        b:SetFrameLevel(baseLevel)
        if b.cooldown then
            b.cooldown:SetFrameLevel(baseLevel + 3)
        end
        if b.textLayer then
            b.textLayer:SetFrameLevel(baseLevel + 5)
        end
        if b.keyBox then
            b.keyBox:SetFrameLevel(baseLevel + 6)
        end
    end

    if def.pageDriver then
        bar:SetAttribute("_onstate-page", [[
            self:SetAttribute("actionpage", newstate)
            control:ChildUpdate("actionpage", newstate)
        ]])
        RegisterStateDriver(bar, "page", def.pageDriver)
    end
    bar:SetAttribute("_onstate-helptarget", [[
        self:SetAttribute("helptarget", newstate)
        control:ChildUpdate("helptarget", newstate)
    ]])
    RegisterStateDriver(bar, "helptarget", "[@target,help] target; [@softfriend,help,nodead] softfriend; player")
    if def.visibility then
        RegisterStateDriver(bar, "visibility", def.visibility)
    end

    bars[def.id] = bar
    return bar
end

-- Botão "sair do veículo" (não seguro: VehicleExit() não é protegida).
local function CreateLeaveButton(mainBar, size, azLayout)
    local c, blank = Azaath.colors, Azaath.media.blank
    local b = CreateFrame("Button", "AzaathUILeaveVehicle", Azaath.root)
    b:SetWidth(size)
    b:SetHeight(size)
    if azLayout then
        b:SetPoint("BOTTOMLEFT", mainBar, "TOPLEFT", 0, 10)
    else
        b:SetPoint("LEFT", mainBar, "RIGHT", 10, 0)
    end
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(15)
    b:RegisterForClicks("AnyDown", "AnyUp")
    Azaath.SetBackdrop(b, GetBackdrop())
    b:SetBackdropColor(c.dark[1], c.dark[2], c.dark[3], 0.75)
    b:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 0.8)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    icon:SetTexture("Interface\\Vehicles\\UI-Vehicles-Button-Exit-Up")
    icon:SetTexCoord(0.14, 0.86, 0.14, 0.86)

    b:SetHighlightTexture(blank)
    local hl = b:GetHighlightTexture()
    hl:SetAllPoints(icon)
    hl:SetVertexColor(1, 1, 1)
    hl:SetAlpha(0.15)

    b:SetScript("OnClick", function(self)
        if UnitOnTaxi and UnitOnTaxi("player") and TaxiRequestEarlyLanding then
            pcall(TaxiRequestEarlyLanding)
        end
        if VehicleExit then
            pcall(VehicleExit)
        end
        self:Hide()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
        GameTooltip:SetText(LEAVE_VEHICLE or Azaath.L("Sair do veículo", "Leave Vehicle"))
    end)
    b:SetScript("OnLeave", Button_OnLeave)
    b:Hide()
    return b
end

-- Botão redondo de inventário (o MainMenuBar, com as bolsas e o micro menu,
-- está oculto). Não é seguro: abrir bolsas não é ação protegida.
local function FreeBagSlots()
    local free, total = 0, 0
    for bag = 0, 4 do
        free = free + (Azaath.API.GetContainerNumFreeSlots(bag) or 0)
        total = total + (Azaath.API.GetContainerNumSlots(bag) or 0)
    end
    return free, total
end

local function CreateBagButton(anchor, size)
    local c, media = Azaath.colors, Azaath.media
    local d = size + 4
    local b = CreateFrame("Button", "AzaathUIBagButton", Azaath.root)
    b:SetWidth(d)
    b:SetHeight(d)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(15)
    b:RegisterForClicks("AnyUp")      -- (só ao soltar: arrastar não abre o inventário)
    -- Canto direito inferior da tela (estilo Azaath); arrastável, a posição fica em db.bag.offsetX/Y
    b:SetPoint("BOTTOMRIGHT", Azaath.root, "BOTTOMRIGHT", -24, 30)
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        GameTooltip:Hide()
        self:StartMoving()
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local root, es = Azaath.root, self:GetEffectiveScale()
        local rs = root:GetEffectiveScale()
        local ox = (self:GetRight() * es - root:GetRight() * rs) / es
        local oy = (self:GetBottom() * es - root:GetBottom() * rs) / es
        M.db.bag = M.db.bag or {}
        M.db.bag.offsetX, M.db.bag.offsetY = ox, oy
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", ox, oy)
    end)

    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetTexture(media.path .. "Glow")
    back:SetVertexColor(c.dark[1], c.dark[2], c.dark[3])
    back:SetAlpha(0.9)
    back:SetAllPoints(b)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Buttons\\Button-Backpack-Up")
    icon:SetWidth(size * 0.55)
    icon:SetHeight(size * 0.55)
    icon:SetPoint("CENTER", b, "CENTER", 0, 0)
    icon:SetDesaturated(true)
    icon:SetVertexColor(0.85, 0.85, 0.85)
    b.icon = icon

    local ring = b:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(media.path .. "Ring")
    ring:SetVertexColor(c.cream[1], c.cream[2], c.cream[3])
    ring:SetAlpha(0.75)
    ring:SetAllPoints(b)

    b:SetHighlightTexture(media.path .. "Glow")
    local hl = b:GetHighlightTexture()
    hl:SetVertexColor(1, 1, 1)
    hl:SetAlpha(0.12)
    hl:SetBlendMode("ADD")

    -- caixinha de tecla abaixo, como nos botões de ação
    local box = Azaath.CreateKeyBox(b)
    box:SetPoint("TOP", b, "BOTTOM", 0, -3)
    local key = box:CreateFontString(nil, "OVERLAY")
    key:SetFont(media.font, 11, "")
    key:SetPoint("CENTER", box, "CENTER", 0, 0)
    b.keyBox, b.hotkey = box, key

    local function UpdateKey()
        local k = GetBindingKey("OPENALLBAGS") or GetBindingKey("TOGGLEBACKPACK")
        Azaath.SetHotkeyText(b, k and Azaath.ShortKey(k) or "")
    end
    UpdateKey()
    Azaath.SafeRegister(b, "UPDATE_BINDINGS")
    b:SetScript("OnEvent", UpdateKey)

    b:SetScript("OnClick", function()
        local inv = Azaath:GetModule("Inventory", true)
        if inv and inv.Toggle then
            inv:Toggle()
        elseif ToggleAllBags then
            ToggleAllBags()
        elseif OpenAllBags then
            OpenAllBags()
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local free, total = FreeBagSlots()
        GameTooltip:AddLine(Azaath.L("Inventário", "Inventory"), c.cream[1], c.cream[2], c.cream[3])
        GameTooltip:AddLine(format(Azaath.L("%d de %d espaços livres", "%d of %d free slots"), free, total), 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", Button_OnLeave)
    return b
end

local function UpdateLeaveButton()
    if not leaveButton then return end
    local onTaxi = UnitOnTaxi and UnitOnTaxi("player")
    if Azaath.IsSecret(onTaxi) then onTaxi = false end
    local inVeh = true
    if UnitInVehicle then
        local v = UnitInVehicle("player")
        local ui = UnitHasVehicleUI and UnitHasVehicleUI("player")
        if not Azaath.AnySecret(v, ui) then
            inVeh = (v or ui) and true or false
        end
    end
    local canExit = inVeh and CanExitVehicle and CanExitVehicle()
    if Azaath.IsSecret(canExit) then canExit = false end
    local show = (onTaxi or canExit) and true or false
    if leaveButton:IsShown() ~= show then
        leaveButton:SetShown(show)
    end
end

--------------------------------------------------------------------------------
-- Keybinds
--------------------------------------------------------------------------------
local lastBindingSignature

function M:UpdateBindings()
    -- Texto de atalho pode ser atualizado a qualquer momento
    local parts = {}
    for i = 1, #buttons do
        local b = buttons[i]
        local key1, key2 = GetBindingKey(b.bindingCommand)
        Azaath.SetHotkeyText(b, self.db.showHotkeys and ShortKey(key1) or "")
        parts[#parts + 1] = (key1 or "") .. "," .. (key2 or "")
    end

    -- Evita reaplicar se nada mudou (SetOverrideBinding pode disparar UPDATE_BINDINGS)
    local signature = table.concat(parts, ";")
    if signature == lastBindingSignature then return end

    Azaath:RunOutOfCombat(function()
        if not bindOwner then return end
        lastBindingSignature = signature
        ClearOverrideBindings(bindOwner)
        for i = 1, #buttons do
            local b = buttons[i]
            local name = b:GetName()
            for k = 1, select("#", GetBindingKey(b.bindingCommand)) do
                local key = select(k, GetBindingKey(b.bindingCommand))
                if key and key ~= "" then
                    SetOverrideBindingClick(bindOwner, false, key, name, "LeftButton")
                end
            end
        end
    end)
end

--------------------------------------------------------------------------------
-- Eventos e checagem de alcance
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")

local function UpdateAllCooldowns()
    ForEachButton(function(b)
        UpdateCooldown(b)
        UpdateUsable(b)
    end)
end

local function OnCooldownEvent()
    UpdateAllCooldowns()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, UpdateAllCooldowns)
        C_Timer.After(0.15, UpdateAllCooldowns)
        C_Timer.After(0.3, UpdateAllCooldowns)
    end
end

local function HandleSpellcastSucceeded(unit, ...)
    if unit ~= "player" then return end
    local a1, a2, a3, _, a5 = ...
    local spellID, spellName
    if type(a1) == "string" and (type(a2) == "string" or not a2) and type(a3) == "number" then
        spellName = a1
        spellID = a3
    elseif type(a1) == "string" and type(a2) == "string" and type(a5) == "number" then
        spellName = a1
        spellID = a5
    elseif type(a3) == "number" then
        spellID = a3
    elseif type(a2) == "number" then
        spellID = a2
    elseif type(a1) == "number" then
        spellID = a1
    elseif type(a1) == "string" then
        spellName = a1
    end

    if not spellName and spellID then
        spellName = GetSpellNameByID(spellID)
    end

    local cleanName = CleanSpellName(spellName)

    -- Resolve a duração da recarga
    local start, duration
    if spellID and C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
        if ok and type(info) == "table" and not Azaath.AnySecret(info.startTime, info.duration) then
            local s = info.startTime or 0
            local d = info.duration or 0
            if s > 0 and d > 1.5 then
                start, duration = s, d
            end
        end
    end
    if not duration and spellID and GetSpellCooldown then
        local ok, s, d = pcall(GetSpellCooldown, spellID)
        if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
            start, duration = s, d
        end
    end
    if not duration and spellName and GetSpellCooldown then
        local ok, s, d = pcall(GetSpellCooldown, spellName)
        if ok and not Azaath.AnySecret(s, d) and s and d and s > 0 and d > 1.5 then
            start, duration = s, d
        end
    end
    if not duration and spellID and GetSpellBaseCooldown then
        local ok, base = pcall(GetSpellBaseCooldown, spellID)
        if ok and base and base > 1500 then
            start = GetTime()
            duration = base / 1000
        end
    end
    if not duration and spellID and KNOWN_COOLDOWNS[spellID] then
        start = GetTime()
        duration = KNOWN_COOLDOWNS[spellID]
    end
    if not duration and (cleanName or spellName) then
        local kd = (cleanName and KNOWN_COOLDOWNS[cleanName]) or (spellName and KNOWN_COOLDOWNS[spellName])
        if kd then
            start = GetTime()
            duration = kd
        end
    end

    if start and duration and duration > 1.5 then
        local entry = { start = start, duration = duration }
        if spellID then activeCooldowns[spellID] = entry end
        if spellName then activeCooldowns[spellName] = entry end
        if cleanName then activeCooldowns[cleanName] = entry end
    end

    OnCooldownEvent()
end

local function UpdateAllUsable()
    ForEachButton(UpdateUsable)
end

local EVENT_HANDLERS = {
    ACTIONBAR_UPDATE_STATE     = function() ForEachButton(UpdateState) end,
    ACTIONBAR_UPDATE_USABLE    = UpdateAllUsable,
    SPELL_UPDATE_USABLE        = UpdateAllUsable,
    PLAYER_TARGET_CHANGED      = UpdateAllUsable,
    UNIT_POWER_UPDATE          = function(unit) if unit == "player" then UpdateAllUsable() end end,
    UNIT_MANA                  = function(unit) if unit == "player" then UpdateAllUsable() end end,
    UNIT_RAGE                  = function(unit) if unit == "player" then UpdateAllUsable() end end,
    UNIT_ENERGY                = function(unit) if unit == "player" then UpdateAllUsable() end end,
    ACTIONBAR_UPDATE_COOLDOWN  = OnCooldownEvent,
    SPELL_UPDATE_COOLDOWN      = OnCooldownEvent,
    SPELL_UPDATE_CHARGES       = OnCooldownEvent,
    SPELLS_CHANGED             = function() UpdateSpellBookCache(); OnCooldownEvent() end,
    UNIT_SPELLCAST_SUCCEEDED   = HandleSpellcastSucceeded,
    BAG_UPDATE                 = function() ForEachButton(UpdateCount) end,
    UPDATE_BINDINGS            = function() M:UpdateBindings() end,
    PLAYER_ENTERING_WORLD      = function() UpdateSpellBookCache(); ForEachButton(UpdateButton); UpdateLeaveButton() end,
}
local function UpdateAllStates()
    ForEachButton(UpdateState)
end
local function UpdateAllButtons()
    UpdateSpellBookCache()
    ForEachButton(UpdateButton)
end
local function UpdateEquipment()
    ForEachButton(UpdateBorder)
    ForEachButton(UpdateCount)
end

for _, e in ipairs({ "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL",
                     "STOP_AUTOREPEAT_SPELL", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE",
                     "UPDATE_SHAPESHIFT_FORM", "COMPANION_UPDATE" }) do
    EVENT_HANDLERS[e] = UpdateAllStates
end
for _, e in ipairs({ "UPDATE_SHAPESHIFT_FORMS", "LEARNED_SPELL_IN_TAB", "UPDATE_MACROS" }) do
    EVENT_HANDLERS[e] = UpdateAllButtons
end
EVENT_HANDLERS.UPDATE_VEHICLE_ACTIONBAR = function()
    UpdateAllButtons()
    UpdateLeaveButton()
end
for _, e in ipairs({ "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST", "UPDATE_BONUS_ACTIONBAR", "VEHICLE_UPDATE" }) do
    EVENT_HANDLERS[e] = UpdateLeaveButton
end
for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED" }) do
    EVENT_HANDLERS[e] = UpdateEquipment
end

events:SetScript("OnEvent", function(_, event, arg1, arg2, arg3, arg4, arg5)
    if event == "ACTIONBAR_SLOT_CHANGED" then
        for i = 1, #buttons do
            local b = buttons[i]
            if arg1 == 0 or b.action == arg1 then
                UpdateButton(b)
            elseif arg1 and arg1 > 0 and b:GetParent() == bars[1] and ((arg1 - 1) % NUM_BUTTONS) + 1 == b:GetAttribute("index") then
                ApplyButtonUnitDriver(b)
            end
        end
    elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
        if arg1 == "player" then
            UpdateAllButtons()
            UpdateLeaveButton()
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        HandleSpellcastSucceeded(arg1, arg2, arg3, arg4, arg5)
    else
        local fn = EVENT_HANDLERS[event]
        if fn then fn(arg1, arg2, arg3, arg4, arg5) end
    end
end)

-- Ticker contínuo para atualizar as contagens de recarga ativas (Azaath) e o alcance
local function MainTick(self, elapsed)
    local now = GetTime()

    -- Atualiza as contagens numéricas das recargas ativas
    for i = 1, #buttons do
        local b = buttons[i]
        local exp = b.cdExpiration
        if exp then
            local rem = exp - now
            if rem > 0 then
                if b.cdText then
                    b.cdText:SetText(FormatCooldown(rem))
                end
            else
                b.cdExpiration = nil
                if b.cdOverlay then b.cdOverlay:Hide() end
                if b.cdText then b.cdText:Hide() end
                b.cooldown:Hide()
                -- confere de novo: a recarga real pode ser maior que a contada
                -- (o jogo estendeu depois do lançamento sem novo evento)
                UpdateCooldown(b)
                UpdateUsable(b)
            end
        elseif b.cdSecret and b.cooldown and not b.cooldown:IsShown() then
            b.cdSecret = nil
            if b.cdOverlay then b.cdOverlay:Hide() end
            if b.cdBinding then pcall(b.cdBinding.SetEnabled, b.cdBinding, false) end
            if b.cdText then b.cdText:Hide() end
            UpdateUsable(b)
        end
    end

    self.elapsed = (self.elapsed or 0) + (elapsed or 0)
    if self.elapsed < (self.interval or 0.2) then return end
    self.elapsed = 0
    UpdateLeaveButton()

    local fade = M.db and M.db.fade
    if fade and (not M.editing) and ((fade.oocAlpha or 1) < 0.99 or fade.mouseover) then
        local inCombat = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
        local targetAlpha = 1
        if not inCombat then
            local hover = false
            if fade.mouseover then
                for _, bar in pairs(bars) do
                    if bar:IsShown() and bar:IsMouseOver() then hover = true; break end
                end
                if not hover then
                    for i = 1, #buttons do
                        local b = buttons[i]
                        if b:IsVisible() and b:IsMouseOver() then hover = true; break end
                    end
                end
            end
            targetAlpha = hover and 1 or (fade.oocAlpha or 1)
        end
        for _, bar in pairs(bars) do
            if bar:IsShown() then
                local cur = bar:GetAlpha()
                if math.abs(cur - targetAlpha) > 0.02 then
                    bar:SetAlpha(targetAlpha)
                end
            end
        end
    elseif M.editing then
        for _, bar in pairs(bars) do
            if bar:IsShown() and bar:GetAlpha() < 1 then bar:SetAlpha(1) end
        end
    end
    for i = 1, #buttons do
        local b = buttons[i]
        local a = b.action
        if a and HasAction(a) then
            local hasR = ActionHasRange(a)
            local out
            if hasR and not Azaath.IsSecret(hasR) then
                local r = IsActionInRange(a)
                if r ~= nil and not Azaath.IsSecret(r) and (r == 0 or r == false) then
                    out = true
                end
            end
            if out ~= b.outOfRange then
                b.outOfRange = out
                UpdateUsable(b)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Ciclo de vida
--------------------------------------------------------------------------------
function M:OnInitialize()
    self.db = Azaath.db.actionbars
    self.buttons = buttons -- outros módulos (Config, RotationAssist) percorrem os botões
    self.bars = bars
end

-- Reler ícones e atalhos de todos os botões (depois do /reload o cliente pode
-- entregar ações/atalhos um pouco depois do PLAYER_LOGIN)
local function RefreshAllButtons()
    UpdateSpellBookCache()
    ForEachButton(UpdateButton)
    lastBindingSignature = nil
    M:UpdateBindings()
end

-- Diagnóstico: AzaathUICharDB.abDiag (gravado no /reload ou ao sair)
local function WriteBarDiag()
    local d = { time = date("%Y-%m-%d %H:%M:%S"), built = M.built and true or false,
        buttons = #buttons, layout = tostring(M.db and M.db.layout), owner = bindOwner and bindOwner:GetName() or "nil",
        bars = {}, sample = {} }
    for id = 1, #BAR_DEFS do
        local bar = bars[id]
        d.bars[id] = bar and format("%s shown=%s vis=%s", bar:GetName() or "?", tostring(bar:IsShown()), tostring(bar:IsVisible())) or "nil"
    end
    for _, i in ipairs({ 1, 2, 13, 14, 25 }) do
        local b = buttons[i]
        if b then
            local a = b:GetAttribute("action")
            local k = GetBindingKey(b.bindingCommand)
            d.sample[#d.sample + 1] = format("%s action=%s has=%s key=%s icon=%s shown=%s",
                b:GetName() or "?", tostring(a), tostring(a and HasAction(a)), tostring(k),
                tostring(b.icon and b.icon:GetTexture()), tostring(b:IsVisible()))
        end
    end
    Azaath.db.abDiag = d
end

function M:Build()
    -- uma vez só: os botões, a saída de veículo e a mochila têm nome global
    if self.built then return self:ApplyLayout() end
    self.built = true
    local db = self.db
    local count = math.max(1, math.min(4, db.bars or 3))

    for i = 1, count do
        CreateBar(BAR_DEFS[i], db, count)
    end
    if IsBlizz() then
        local utilCount = math.max(0, math.min(2, db.blizzUtilBars or 0))
        for i = 5, 4 + utilCount do
            CreateBar(BAR_DEFS[i], db, count)
        end
    end
    -- Âncora das barras de postura/pet: a fileira mais alta da pilha (barra 3,
    -- que fica acima da barra 2; sem ela, a 2 e depois a 1).
    self.mainBar = bars[1]
    self.topBar = bars[3] or bars[2] or bars[1]
    bindOwner = bars[1]
    leaveButton = CreateLeaveButton(bars[1], db.buttonSize, Azaath.IsSixCols(db.layout))
    if Azaath.IsAzLayout(db.layout) and db.bagButton then
        bagButton = CreateBagButton(bars[1], db.buttonSize) -- à esquerda da fileira de baixo
    end

    -- Neutraliza os botões e a barra de veículo da Blizzard (já ocultos pelo HideBlizz).
    if Azaath.SilenceBlizzardActionBars then
        pcall(Azaath.SilenceBlizzardActionBars)
    end
    for _, prefix in ipairs(BLIZZARD_BUTTON_PREFIXES) do
        for i = 1, NUM_BUTTONS do
            local f = _G[prefix .. i]
            if f and f.UnregisterAllEvents then pcall(f.UnregisterAllEvents, f) end
        end
    end
    if Azaath.DisableBlizzardFrame then
        pcall(Azaath.DisableBlizzardFrame, "VehicleMenuBar")
    end

    UpdateSpellBookCache()
    ForEachButton(UpdateButton)
    self:UpdateBindings()

    Azaath.SafeRegister(events, "ACTIONBAR_SLOT_CHANGED")
    Azaath.SafeRegister(events, "UNIT_ENTERED_VEHICLE")
    Azaath.SafeRegister(events, "UNIT_EXITED_VEHICLE")
    for event in pairs(EVENT_HANDLERS) do
        Azaath.SafeRegister(events, event)
    end

    events.elapsed = 0
    events.interval = math.max(0.1, db.rangeInterval or 0.2)
    events:SetScript("OnUpdate", MainTick)

    self:ApplyLayout()
    if C_Timer and C_Timer.After then
        C_Timer.After(1, RefreshAllButtons)
        C_Timer.After(4, function() RefreshAllButtons(); pcall(WriteBarDiag) end)
    end
end

function M:ApplyLayout()
    if not Azaath.HideBlizzOn("actionBars") then return end
    -- só depois do Build: barras criadas antes dele ficavam sem eventos nem atalhos
    if not self.built then return end
    if self.applyingLayout then return end
    self.applyingLayout = true
    Azaath:RunOutOfCombat(function()
        self.applyingLayout = false
        local db = self.db
        if not db then return end
        local count = math.max(1, math.min(4, db.bars or 3))

        for id = 1, count do
            if not bars[id] then
                CreateBar(BAR_DEFS[id], db, count)
            end
        end

        if not IsBlizz() and Azaath.BlizzBar then
            Azaath.BlizzBar.Hide()
        end

        for id = 1, 4 do
            local bar = bars[id]
            if bar then
                if not db.enabled or id > count then
                    UnregisterStateDriver(bar, "visibility")
                    bar:Hide()
                else
                    if IsBlizz() then
                        if bar.def.visibility then
                            RegisterStateDriver(bar, "visibility", bar.def.visibility)
                        else
                            bar:Show()
                        end
                        Azaath.BlizzBar.PlaceBar(bar, id, db)
                    else
                        if bar.def.visibility then
                            RegisterStateDriver(bar, "visibility", bar.def.visibility)
                        else
                            bar:Show()
                        end
                        LayoutBar(bar, id, db)
                    end
                end
            end
        end

        local utilCount = (db.enabled and IsBlizz()) and math.max(0, math.min(2, db.blizzUtilBars or 0)) or 0
        for id = 5, #BAR_DEFS do
            local def = BAR_DEFS[id]
            local utilOn = (id - 4) <= utilCount
            if utilOn and not bars[id] then
                CreateBar(def, db, count)
            end
            local bar = bars[id]
            if bar then
                if not utilOn then
                    UnregisterStateDriver(bar, "visibility")
                    bar:Hide()
                else
                    if def.visibility then
                        RegisterStateDriver(bar, "visibility", def.visibility)
                    else
                        bar:Show()
                    end
                    Azaath.BlizzBar.PlaceBar(bar, id, db)
                end
            end
        end

        self.mainBar = bars[1]
        self.blizzAnchors = nil
        if IsBlizz() then
            if Azaath.BlizzBar.GetAnchorFrames then
                self.blizzAnchors = Azaath.BlizzBar.GetAnchorFrames(count, bars)
            end
            self.topBar = (self.blizzAnchors and self.blizzAnchors.stance and self.blizzAnchors.stance.frame)
                or (count >= 2 and bars[2]) or bars[1]
        else
            self.topBar = bars[3] or bars[2] or bars[1] -- fileira mais alta da pilha
        end

        if db.enabled and db.bagButton and not IsBlizz() then
            if not bagButton and bars[1] then
                bagButton = CreateBagButton(bars[1], db.buttonSize or 42)
            end
            if bagButton then
                local bagCfg = db.bag or {}
                local bSize = (bagCfg.size and bagCfg.size > 0) and bagCfg.size or db.buttonSize or 42
                local d = bSize + 4
                bagButton:SetScale((bagCfg.scale and bagCfg.scale > 0) and bagCfg.scale or 1)
                bagButton:SetWidth(d)
                bagButton:SetHeight(d)
                if bagButton.icon then
                    bagButton.icon:SetWidth(bSize * 0.55)
                    bagButton.icon:SetHeight(bSize * 0.55)
                end
                bagButton:ClearAllPoints()
                bagButton:SetPoint("BOTTOMRIGHT", Azaath.root, "BOTTOMRIGHT", bagCfg.offsetX or -24, bagCfg.offsetY or 30)
                if Azaath.ClampToScreen then Azaath.ClampToScreen(bagButton) end
                bagButton:Show()
            end
        elseif bagButton then
            bagButton:Hide()
        end

        local tcfg = db.text or {}
        local hkPos = tcfg.hotkeyPos or "TOPRIGHT"
        local hkSz = tcfg.hotkeyFontSize or 10
        local ctSz = tcfg.countFontSize or 11
        local hkPts = {
            TOPRIGHT    = { "TOPRIGHT", -2, -3, "RIGHT" },
            TOPLEFT     = { "TOPLEFT", 2, -3, "LEFT" },
            BOTTOMRIGHT = { "BOTTOMRIGHT", -2, 3, "RIGHT" },
        }
        local pt = hkPts[hkPos] or hkPts.TOPRIGHT
        for _, b in ipairs(buttons) do
            if b.hotkey and not b.keyBox then
                pcall(b.hotkey.SetFont, b.hotkey, Azaath.media.font, hkSz, "OUTLINE")
                b.hotkey:ClearAllPoints()
                b.hotkey:SetPoint(pt[1], b, pt[1], pt[2], pt[3])
                b.hotkey:SetJustifyH(pt[4])
            end
            if b.count then
                pcall(b.count.SetFont, b.count, Azaath.media.fontTitleB, ctSz, "OUTLINE")
            end
            if tcfg.showMacroText and not b.macroName and b.textLayer then
                local mn = b.textLayer:CreateFontString(nil, "OVERLAY")
                pcall(mn.SetFont, mn, Azaath.media.font, 9, "OUTLINE")
                mn:SetTextColor(0.90, 0.90, 0.90)
                mn:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
                mn:SetWidth(b:GetWidth() or 40)
                mn:SetWordWrap(false)
                b.macroName = mn
            end
        end

        ForEachButton(UpdateButton)
        if not (db.fade and ((db.fade.oocAlpha or 1) < 0.99 or db.fade.mouseover)) then
            for _, bar in pairs(bars) do bar:SetAlpha(1) end
        end

        lastBindingSignature = nil
        self:UpdateBindings()

        local sp = Azaath:GetModule("StancePetBars")
        if sp and sp.ApplyLayout then sp:ApplyLayout() end
        local uf = Azaath:GetModule("UnitFrames")
        if uf and uf.ApplyLayout then uf:ApplyLayout() end
        local cb = Azaath:GetModule("CastBar")
        if cb and cb.ApplyLayout then cb:ApplyLayout() end
    end)
end

function M:OnEnable()
    if not self.db.enabled then return end
    if not Azaath.HideBlizzOn("actionBars") then
        -- Barras da Blizzard restauradas (/azaath blizz actionbars): não sobrepõe.
        return
    end
    -- Frames seguros só podem ser criados/posicionados fora de combate.
    if not Azaath:RunOutOfCombat(function() self:Build() end) then
        Azaath:Print(Azaath.L("em combate: as barras de ação serão criadas ao sair do combate.", "in combat: action bars will be created after leaving combat."))
    end
end
