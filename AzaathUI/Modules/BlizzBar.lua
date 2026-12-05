--[[----------------------------------------------------------------------------
    AzaathUI - Modules/BlizzBar.lua
    Réplica fiel 100% da Barra Clássica da Blizzard (bronze/ouro e grifos
    castanhos) com arquitetura em Ilhas no Modo de Edição:
      * Acoplada (padrão): peça clássica completa (BlizzBarFrame), barra de XP
        translúcida de 20 segmentos, setas (^ 1 v), 12 slots com asas esculpidas
        nos espaços vazios, 11 microbotões, chaveiro estreito + 5 bolsas com (%d),
        e grifos castanhos clássicos (BlizzGryphon) nas duas extremidades.
      * Separada (100% customizável em ilhas no Modo de Edição):
        - actionBar1..4 (cada barra com própria bandeja, colunas, tamanho e escala)
        - blizzXP (barra de XP móvel e redimensionável)
        - blizzMicro (micromenu em moldura metálica)
        - blizzBags (chaveiro + 5 bolsas em moldura metálica)
        - blizzCapL / blizzCapR (grifos/ornamentos esquerdo e direito livres)
------------------------------------------------------------------------------]]

local _, Azaath = ...

local BlizzBar = {}
Azaath.BlizzBar = BlizzBar

local _G = _G
local floor, max, min, ceil = math.floor, math.max, math.min, math.ceil
local format = string.format
local ipairs, pcall, type = ipairs, pcall, type
local UnitXP, UnitXPMax, UnitLevel, GetXPExhaustion = UnitXP, UnitXPMax, UnitLevel, GetXPExhaustion

local TEX_AB         = Azaath.media.path .. "ActionBar\\"
local TEX_GRYPHON    = TEX_AB .. "BlizzGryphon"
local TEX_BAR_FRAME  = TEX_AB .. "BlizzBarFrame"
local TEX_WING_SLOT  = TEX_AB .. "BlizzWingSlot"
local TEX_EMPTY_SLOT = TEX_AB .. "BlizzEmptySlot"
local TEX_SLOT_FRAME = TEX_AB .. "BlizzSlotBorder"

local BAR_W = 972
local BAR_H = 53 -- 43 px corpo + 10 px barra de XP no topo
local XP_H  = 10
local BTN_SIZE = 36
local BTN_GAP  = 2
local BAG_SIZE = 32
local BAG_GAP  = 4
local KR_W, KR_H = 18, 34
local MICRO_W, MICRO_H, MICRO_GAP = 23, 33, 0
local CAP_BASE = 114

local frame, bgFill
local artSlices = {}
local xpFrame, xpBgTex, xpRested, xpBar, xpTick, xpHover
local xpDivs = {}
local capLFrame, capLTex, capRFrame, capRTex
local pageHolder, pageUp, pageDown, pageText
local microFrame, microChrome
local microButtons = {}
local bagFrame, bagChrome
local keyRing
local bagButtons = {}
local bagSlots = {}
local backpackCount
local latencyBar
local eventsRegistered = false
local lastLayout

local skinnedButtons = setmetatable({}, { __mode = "k" })
local barTrays = setmetatable({}, { __mode = "k" })

local function UtilityBagWidth(sz, gap, krW, krGap)
    return krW + (krGap or 4) + 5 * sz + 4 * gap
end
local BAG_W_ONE = UtilityBagWidth(BAG_SIZE, BAG_GAP, KR_W, 4)

function BlizzBar.IsDetached()
    local ab = Azaath.db and Azaath.db.actionbars
    return ab ~= nil and ab.blizzAttached == false
end

local function TryAtlas(tex, atlas)
    if not (tex and atlas and _G.C_Texture and _G.C_Texture.GetAtlasInfo) then return false end
    local ok = pcall(function() return _G.C_Texture.GetAtlasInfo(atlas) end)
    if ok then
        local okSet = pcall(tex.SetAtlas, tex, atlas, false)
        if okSet then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- Moldura escurecida metálica Blizzard (usada nas ilhas separadas)
--------------------------------------------------------------------------------
local function EnsurePanelChrome(holder, padX, padY)
    local b = CreateFrame("Frame", nil, holder, _G.BackdropTemplateMixin and "BackdropTemplate" or nil)
    b:SetPoint("TOPLEFT", holder, "TOPLEFT", -padX, padY)
    b:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", padX, -padY)
    b:SetFrameLevel(max(1, holder:GetFrameLevel() - 1))
    b:EnableMouse(false)
    if b.SetBackdrop then
        b:SetBackdrop({
            bgFile   = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile     = true, tileSize = 16, edgeSize = 10,
            insets   = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        b:SetBackdropColor(0.06, 0.055, 0.05, 0.90)
        b:SetBackdropBorderColor(0.62, 0.52, 0.36, 0.95)
    end
    return b
end

local function SetTrayVisible(bar, show)
    local tray = barTrays[bar]
    if show then
        if not tray then
            tray = EnsurePanelChrome(bar, 5, 4)
            barTrays[bar] = tray
        end
        tray:SetFrameLevel(max(1, bar:GetFrameLevel() - 1))
        tray:Show()
    elseif tray then
        tray:Hide()
    end
end

--------------------------------------------------------------------------------
-- Skin clássico fiel dos botões de ação / postura
--------------------------------------------------------------------------------
function BlizzBar.SkinButton(b, size, isMainBar)
    if not b then return end
    size = size or b:GetWidth() or BTN_SIZE
    local texScale = size / 36

    if b.keyBox then b.keyBox:Hide() end
    if b.hatch then b.hatch:Hide(); b.hatch:SetAlpha(0) end
    if Azaath.HideSlotBorder then Azaath.HideSlotBorder(b) end
    -- Fundo do backdrop 100% transparente para deixar aparecer a asa (Barra 1) ou transparência (Barra 2-4)
    if b.SetBackdropColor then b:SetBackdropColor(0, 0, 0, 0) end
    if b.SetBackdropBorderColor then b:SetBackdropBorderColor(0, 0, 0, 0) end

    if b.icon then
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        b.icon:SetDrawLayer("ARTWORK", 0)
    end
    for _, t in ipairs({ b.cdOverlay, b.cooldown }) do
        if t then
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
            t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        end
    end
    if Azaath.StyleCooldown then Azaath.StyleCooldown(b, size) end

    if not skinnedButtons[b] then
        local slotBg = b:CreateTexture(nil, "ARTWORK", nil, -2)
        slotBg:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        slotBg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)

        local border = b:CreateTexture(nil, "OVERLAY", nil, 4)
        border:SetTexture(TEX_SLOT_FRAME)
        border:SetTexCoord(0, 1, 0, 1)
        border:SetPoint("CENTER", b, "CENTER", 0, -1)

        skinnedButtons[b] = { border = border, slotBg = slotBg }

        b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
        local pt = b:GetPushedTexture()
        if pt then pt:ClearAllPoints(); pt:SetAllPoints(b) end

        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
        local hl = b:GetHighlightTexture()
        if hl then hl:ClearAllPoints(); hl:SetAllPoints(b); hl:SetBlendMode("ADD"); hl:SetAlpha(0.35) end

        if b.SetCheckedTexture then
            b:SetCheckedTexture("Interface\\Buttons\\CheckButtonHilight")
            local ck = b:GetCheckedTexture()
            if ck then ck:ClearAllPoints(); ck:SetAllPoints(b); ck:SetBlendMode("ADD"); ck:SetAlpha(0.55) end
        end
    end

    local skin = skinnedButtons[b]
    if isMainBar then
        skin.slotBg:SetTexture(TEX_WING_SLOT)
        skin.slotBg:SetTexCoord(0, 1, 0, 1)
        skin.slotBg:SetVertexColor(1, 1, 1, 0.96)
    else
        skin.slotBg:SetTexture(TEX_EMPTY_SLOT)
        skin.slotBg:SetTexCoord(0.18, 0.82, 0.18, 0.82)
        skin.slotBg:SetVertexColor(1, 1, 1, 0.92)
    end
    skin.slotBg:Show()

    skin.border:SetSize(floor(58 * texScale + 0.5), floor(58 * texScale + 0.5))
    skin.border:Show()

    if b.hotkey and b.textLayer then
        b.hotkey:SetParent(b.textLayer)
        b.hotkey:ClearAllPoints()
        b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
        b.hotkey:SetJustifyH("RIGHT")
        b.hotkey:SetFont(Azaath.media.font, max(9, floor(10 * texScale + 0.5)), "OUTLINE")
        b.hotkey:SetTextColor(0.92, 0.92, 0.92)
    end
    if b.count then
        b.count:ClearAllPoints()
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    end
end

--------------------------------------------------------------------------------
-- Barra de XP clássica (20 segmentos finos translúcidos; acoplada ou ilha)
--------------------------------------------------------------------------------
local function UpdateXP()
    if not xpBar then return end
    local level = UnitLevel("player") or 1
    local maxLvl = (Azaath.API and Azaath.API.MaxLevel and Azaath.API.MaxLevel()) or 60
    local isMax = level >= maxLvl
    local cur = UnitXP("player") or 0
    local maxXP = UnitXPMax("player") or 1
    if isMax or maxXP <= 0 then cur, maxXP = 1, 1 end

    xpBar:SetMinMaxValues(0, maxXP)
    xpBar:SetValue(cur)
    xpRested:SetMinMaxValues(0, maxXP)

    local ex = (not isMax and GetXPExhaustion and GetXPExhaustion()) or 0
    if ex > 0 then
        xpBar:SetStatusBarColor(0.06, 0.42, 0.92, 1)
        xpRested:SetValue(min(maxXP, cur + ex))
        if xpTick then
            local pct = min(1, (cur + ex) / maxXP)
            local w = xpBar:GetWidth()
            if not w or w <= 0 then
                w = (lastLayout and (lastLayout.mainW - 8)) or (BAR_W - 8)
            end
            xpTick:ClearAllPoints()
            xpTick:SetPoint("CENTER", xpBar, "LEFT", w * pct, 0)
            xpTick:Show()
        end
    else
        xpBar:SetStatusBarColor(0.58, 0.0, 0.55, 1)
        xpRested:SetValue(0)
        if xpTick then xpTick:Hide() end
    end
end

local function BuildXPBar()
    if xpFrame then return xpFrame end
    xpFrame = CreateFrame("Frame", "AzaathUIBlizzXPBar", Azaath.root)
    xpFrame:SetSize(BAR_W - 8, XP_H)
    xpFrame:SetFrameStrata("MEDIUM")
    xpFrame:SetFrameLevel(18)

    xpBgTex = xpFrame:CreateTexture(nil, "BACKGROUND")
    xpBgTex:SetAllPoints(xpFrame)
    xpBgTex:SetTexture(Azaath.media.blank)
    xpBgTex:SetVertexColor(0.02, 0.02, 0.03, 0.72)

    xpRested = CreateFrame("StatusBar", nil, xpFrame)
    xpRested:SetPoint("TOPLEFT", 1, -1)
    xpRested:SetPoint("BOTTOMRIGHT", -1, 1)
    xpRested:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    xpRested:SetStatusBarColor(0.20, 0.58, 0.96, 0.42)
    xpRested:SetFrameLevel(xpFrame:GetFrameLevel() + 1)

    xpBar = CreateFrame("StatusBar", nil, xpFrame)
    xpBar:SetPoint("TOPLEFT", 1, -1)
    xpBar:SetPoint("BOTTOMRIGHT", -1, 1)
    xpBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    xpBar:SetStatusBarColor(0.06, 0.42, 0.92, 1)
    xpBar:SetFrameLevel(xpFrame:GetFrameLevel() + 2)

    local overlay = CreateFrame("Frame", nil, xpFrame)
    overlay:SetAllPoints(xpFrame)
    overlay:SetFrameLevel(xpFrame:GetFrameLevel() + 4)

    -- Moldura bronze-dourada fina + 19 divisórias finas (20 segmentos) idêntica ao original
    local topOut = overlay:CreateTexture(nil, "OVERLAY")
    topOut:SetTexture(Azaath.media.blank); topOut:SetVertexColor(0.52, 0.42, 0.24, 0.92); topOut:SetHeight(1)
    topOut:SetPoint("TOPLEFT", overlay, "TOPLEFT", 0, 0); topOut:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", 0, 0)
    local topIn = overlay:CreateTexture(nil, "OVERLAY")
    topIn:SetTexture(Azaath.media.blank); topIn:SetVertexColor(0.06, 0.05, 0.04, 0.85); topIn:SetHeight(1)
    topIn:SetPoint("TOPLEFT", overlay, "TOPLEFT", 0, -1); topIn:SetPoint("TOPRIGHT", overlay, "TOPRIGHT", 0, -1)
    local botOut = overlay:CreateTexture(nil, "OVERLAY")
    botOut:SetTexture(Azaath.media.blank); botOut:SetVertexColor(0.50, 0.40, 0.22, 0.92); botOut:SetHeight(1)
    botOut:SetPoint("BOTTOMLEFT", overlay, "BOTTOMLEFT", 0, 0); botOut:SetPoint("BOTTOMRIGHT", overlay, "BOTTOMRIGHT", 0, 0)

    for i = 1, 19 do
        local div = overlay:CreateTexture(nil, "OVERLAY")
        div:SetTexture(Azaath.media.blank)
        div:SetVertexColor(0.05, 0.04, 0.03, 0.92)
        div:SetSize(1, XP_H - 2)
        local hi = overlay:CreateTexture(nil, "OVERLAY", nil, 1)
        hi:SetTexture(Azaath.media.blank)
        hi:SetVertexColor(0.45, 0.36, 0.20, 0.42)
        hi:SetSize(1, XP_H - 2)
        div.hi = hi
        xpDivs[i] = div
    end

    xpTick = overlay:CreateTexture(nil, "OVERLAY", nil, 3)
    xpTick:SetTexture("Interface\\MainMenuBar\\UI-ExhaustionTickNormal")
    xpTick:SetSize(15, 15)
    xpTick:Hide()

    xpHover = CreateFrame("Frame", nil, xpFrame)
    xpHover:SetAllPoints(xpFrame)
    xpHover:SetFrameLevel(xpFrame:GetFrameLevel() + 6)
    xpHover:EnableMouse(true)
    xpHover:SetScript("OnEnter", function(self)
        local level = UnitLevel("player") or 1
        local cur = UnitXP("player") or 0
        local maxXP = UnitXPMax("player") or 1
        local ex = (GetXPExhaustion and GetXPExhaustion()) or 0
        local pct = (maxXP > 0) and (cur / maxXP * 100) or 0
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(format(Azaath.L("Nível %d", "Level %d"), level), 1, 0.82, 0)
        GameTooltip:AddLine(format("XP: %s / %s (%.1f%%)", BreakUpLargeNumbers(cur), BreakUpLargeNumbers(maxXP), pct), 1, 1, 1)
        if maxXP > cur then
            GameTooltip:AddLine(format(Azaath.L("Faltam: %s", "Remaining: %s"), BreakUpLargeNumbers(maxXP - cur)), 0.75, 0.75, 0.75)
        end
        if ex > 0 then
            GameTooltip:AddLine(format(Azaath.L("Descansado: %s (%.0f%%)", "Rested: %s (%.0f%%)"), BreakUpLargeNumbers(ex), ex / maxXP * 100), 0.35, 0.75, 1)
        end
        GameTooltip:Show()
    end)
    xpHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return xpFrame
end

local function LayoutXPDividers(w)
    local segW = w / 20
    for i = 1, 19 do
        local div = xpDivs[i]
        if div then
            local x = floor(i * segW + 0.5)
            div:ClearAllPoints()
            div:SetPoint("LEFT", xpFrame, "LEFT", x, 0)
            if div.hi then
                div.hi:ClearAllPoints()
                div.hi:SetPoint("LEFT", xpFrame, "LEFT", x + 1, 0)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Setas de paginação (^ 1 v) à esquerda do slot 1
--------------------------------------------------------------------------------
local function UpdatePageNumber()
    if not pageText then return end
    pageText:SetText((GetActionBarPage and GetActionBarPage()) or 1)
end

local function BuildPageButtons(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(18, 40)
    holder:SetFrameLevel(parent:GetFrameLevel() + 16)
    pageHolder = holder

    pageUp = CreateFrame("Button", nil, holder)
    pageUp:SetSize(16, 14)
    pageUp:SetPoint("TOP", holder, "TOP", 0, 0)
    pageUp:SetNormalTexture("Interface\\MainMenuBar\\UI-MainMenu-ScrollUpButton-Up")
    pageUp:SetPushedTexture("Interface\\MainMenuBar\\UI-MainMenu-ScrollUpButton-Down")
    pageUp:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    pageUp:SetScript("OnClick", function()
        if not InCombatLockdown() and _G.ActionBar_PageUp then _G.ActionBar_PageUp() end
    end)

    pageText = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    pageText:SetPoint("CENTER", holder, "CENTER", 0, 0)
    pageText:SetTextColor(1, 0.82, 0)
    pageText:SetText("1")

    pageDown = CreateFrame("Button", nil, holder)
    pageDown:SetSize(16, 14)
    pageDown:SetPoint("BOTTOM", holder, "BOTTOM", 0, 0)
    pageDown:SetNormalTexture("Interface\\MainMenuBar\\UI-MainMenu-ScrollDownButton-Up")
    pageDown:SetPushedTexture("Interface\\MainMenuBar\\UI-MainMenu-ScrollDownButton-Down")
    pageDown:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    pageDown:SetScript("OnClick", function()
        if not InCombatLockdown() and _G.ActionBar_PageDown then _G.ActionBar_PageDown() end
    end)

    UpdatePageNumber()
end

--------------------------------------------------------------------------------
-- 11 Microbotões clássicos embutidos
--------------------------------------------------------------------------------
local MICRO_DEFS = {
    { key = "character", label = "Ficha / Santuário", labelEN = "Character / Sanctuary", tex = "Interface\\Buttons\\UI-MicroButtonCharacter-Up", portrait = true,
      hint = "Clique esquerdo: Santuário (Azaath) · Clique direito: Ficha da Blizzard",
      hintEN = "Left-click: Sanctuary (Azaath) · Right-click: Blizzard Character",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleCharacter(btn) end },
    { key = "professions", label = "Ofícios & Profissões", labelEN = "Crafts & Professions", atlas = "UI-HUD-MicroMenu-Professions-Up", tex = "Interface\\Buttons\\UI-MicroButton-Abilities-Up",
      hint = "Clique esquerdo: Ofícios (Azaath) · Clique direito: Profissões da Blizzard",
      hintEN = "Left-click: Crafts (Azaath) · Right-click: Blizzard Professions",
      onClick = function(btn)
          local pr = Azaath:GetModule("Professions")
          if btn ~= "RightButton" and pr and pr.Toggle and Azaath.db.professions and Azaath.db.professions.enabled then
              pr:Toggle()
          elseif _G.ToggleProfessionBook then
              _G.ToggleProfessionBook()
          elseif _G.ToggleSpellBook then
              _G.ToggleSpellBook(_G.BOOKTYPE_PROFESSION or "professions")
          end
      end },
    { key = "spellbook", label = "Grimório / Feitiços", labelEN = "Grimoire / Spellbook", tex = "Interface\\Buttons\\UI-MicroButton-Spellbook-Up",
      hint = "Clique esquerdo: Grimório (Azaath) · Clique direito: Livro da Blizzard",
      hintEN = "Left-click: Grimoire (Azaath) · Right-click: Blizzard Spellbook",
      secureBook = true,
      onClick = function(btn)
          if btn == "RightButton" then
              if not InCombatLockdown() then Azaath.API.OpenDefaultSpellbook() end
              return
          end
          local g = Azaath:GetModule("Grimoire")
          if g and g.Toggle then g:Toggle() end
      end },
    { key = "talents", label = "Talentos / Crisol", labelEN = "Talents / Crucible", tex = "Interface\\Buttons\\UI-MicroButton-Talents-Up",
      hint = "Clique esquerdo: Crisol de Talentos (Azaath) · Clique direito: Talentos da Blizzard",
      hintEN = "Left-click: Talent Crucible (Azaath) · Right-click: Blizzard Talents",
      badge = function() return Azaath.MicroMenuAPI.GetUnspentTalents() end,
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleTalents(btn) end },
    { key = "achievements", label = "Conquistas", labelEN = "Achievements", tex = "Interface\\Buttons\\UI-MicroButton-Achievement-Up",
      hint = "Abre as Conquistas.",
      hintEN = "Opens Achievements.",
      onClick = function() Azaath.MicroMenuAPI.ToggleAchievements() end },
    { key = "quests", label = "Missões / Mapa", labelEN = "Quests / Map", tex = "Interface\\Buttons\\UI-MicroButton-Quest-Up",
      hint = "Clique esquerdo: Mapa-Múndi (Azaath) · Clique direito: Registro da Blizzard",
      hintEN = "Left-click: World Map (Azaath) · Right-click: Blizzard Quest Log",
      badge = function() return Azaath.MicroMenuAPI.GetActiveQuests() end,
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleQuests(btn) end },
    { key = "social", label = "Social & Guilda", labelEN = "Social & Guild", tex = "Interface\\Buttons\\UI-MicroButton-Socials-Up",
      hint = "Clique esquerdo: Amigos · Clique direito: Guilda",
      hintEN = "Left-click: Friends · Right-click: Guild",
      onClick = function(btn)
          if btn == "RightButton" then Azaath.MicroMenuAPI.ToggleGuild() else Azaath.MicroMenuAPI.ToggleSocial() end
      end },
    { key = "lfd", label = "Localizador de Grupos", labelEN = "Group Finder", tex = "Interface\\Buttons\\UI-MicroButton-LFG-Up",
      hint = "Clique esquerdo: Localizador · Clique direito: JxJ",
      hintEN = "Left-click: Group Finder · Right-click: PvP",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleGroupFinder(btn) end },
    { key = "collections", label = "Coleções & Guia", labelEN = "Collections & Journal", tex = "Interface\\Buttons\\UI-MicroButton-Mounts-Up", fallbackTex = "Interface\\Buttons\\UI-MicroButton-EJ-Up",
      hint = "Abre Montarias, Mascotes e Coleções.",
      hintEN = "Opens Mounts, Pets and Collections.",
      onClick = function() Azaath.MicroMenuAPI.ToggleCollections() end },
    { key = "map", label = "Mapa-Múndi", labelEN = "World Map", tex = "Interface\\Buttons\\UI-MicroButton-BStore-Up", fallbackTex = "Interface\\Buttons\\UI-MicroButton-World-Up",
      hint = "Clique esquerdo: Mapa-Múndi (Azaath) · Clique direito: Mapa da Blizzard",
      hintEN = "Left-click: World Map (Azaath) · Right-click: Blizzard Map",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleWorldMap(btn) end },
    { key = "menu", label = "AzaathUI / Menu do Jogo", labelEN = "AzaathUI / Game Menu", tex = "Interface\\Buttons\\UI-MicroButton-MainMenu-Up", isMenu = true,
      hint = "Clique esquerdo: Opções AzaathUI (/azaath) · Clique direito: Menu do Jogo (Blizzard)",
      hintEN = "Left-click: AzaathUI Options (/azaath) · Right-click: Game Menu (Blizzard)",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleMainMenu(btn) end },
}

local function UpdateMicroExtras()
    for _, b in ipairs(microButtons) do
        if b.portraitTex then SetPortraitTexture(b.portraitTex, "player") end
        if b.dot and b.def and b.def.badge then
            b.dot:SetShown((b.def.badge() or 0) > 0)
        end
    end
    if latencyBar then
        local _, _, home, world = GetNetStats()
        local lat = max(home or 0, world or 0)
        if lat > 300 then
            latencyBar:SetVertexColor(0.95, 0.20, 0.20)
        elseif lat > 150 then
            latencyBar:SetVertexColor(0.95, 0.80, 0.15)
        else
            latencyBar:SetVertexColor(0.18, 0.88, 0.25)
        end
    end
end

local function BuildMicroMenu()
    local API = Azaath.MicroMenuAPI
    local mf = CreateFrame("Frame", "AzaathUIBlizzMicroMenu", Azaath.root)
    mf:SetSize(11 * MICRO_W + 10 * MICRO_GAP, MICRO_H)
    mf:SetFrameStrata("MEDIUM")
    mf:SetFrameLevel(20)
    microFrame = mf
    microChrome = EnsurePanelChrome(mf, 4, 4)
    microChrome:Hide()

    for i, def in ipairs(MICRO_DEFS) do
        local name = "AzaathUIBlizzMicro_" .. def.key
        local proxy = API and API.BLIZZ_CLICK and API.BLIZZ_CLICK[def.key]
        local template = (proxy or def.secureBook) and "SecureActionButtonTemplate" or nil
        local b = CreateFrame("Button", name, mf, template)
        b:SetSize(MICRO_W, MICRO_H)
        b:SetPoint("BOTTOMLEFT", mf, "BOTTOMLEFT", (i - 1) * (MICRO_W + MICRO_GAP), 0)
        b:SetFrameLevel(mf:GetFrameLevel() + 6)
        b:RegisterForClicks("AnyUp")
        b.def = def

        local bg = b:CreateTexture(nil, "BACKGROUND")
        if def.atlas and TryAtlas(bg, def.atlas) then
            bg:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -6)
            bg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 6)
            bg:SetDrawLayer("ARTWORK", 1)
            local under = b:CreateTexture(nil, "BACKGROUND", nil, -1)
            under:SetAllPoints(b)
            if not TryAtlas(under, "UI-HUD-MicroMenu-ButtonBG-Up") then
                under:SetTexture(Azaath.media.blank)
                under:SetVertexColor(0.14, 0.11, 0.08, 0.92)
            end
        else
            bg:SetAllPoints(b)
            bg:SetTexture(def.tex)
            bg:SetTexCoord(0.06, 0.94, 0.38, 0.98)
            if not bg:GetTexture() and def.fallbackTex then
                bg:SetTexture(def.fallbackTex)
            end
        end

        if def.portrait then
            local p = b:CreateTexture(nil, "ARTWORK")
            p:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -5)
            p:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 5)
            p:SetTexCoord(0.16, 0.84, 0.08, 0.92)
            SetPortraitTexture(p, "player")
            b.portraitTex = p
        end

        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(b)
        hl:SetTexture("Interface\\Buttons\\UI-MicroButton-Hilight")
        hl:SetTexCoord(0.06, 0.94, 0.38, 0.98)
        hl:SetBlendMode("ADD")

        if def.badge then
            local dot = b:CreateTexture(nil, "OVERLAY")
            dot:SetTexture(Azaath.media.path .. "Diamond")
            dot:SetVertexColor(0.35, 0.88, 1.0, 1)
            dot:SetSize(8, 8)
            dot:SetPoint("TOP", b, "TOP", 0, 3)
            dot:Hide()
            b.dot = dot
        end

        if def.isMenu then
            latencyBar = b:CreateTexture(nil, "OVERLAY")
            latencyBar:SetTexture(Azaath.media.blank)
            latencyBar:SetSize(14, 2)
            latencyBar:SetPoint("BOTTOM", b, "BOTTOM", 0, 1)
            latencyBar:SetVertexColor(0.18, 0.88, 0.25)
        end

        if def.secureBook and API then
            local sbBlizz = API.ResolveBlizzButton({ "PlayerSpellsMicroButton", "SpellbookMicroButton" })
            b:SetAttribute("useOnKeyDown", false)
            if sbBlizz then
                b:SetAttribute("type2", "macro")
                b:SetAttribute("macrotext2", "/click " .. sbBlizz)
            end
            b:SetScript("OnClick", function(_, mouseButton)
                if mouseButton ~= "RightButton" then
                    def.onClick("LeftButton")
                elseif not sbBlizz then
                    def.onClick("RightButton")
                end
            end)
        elseif proxy and API then
            b:SetAttribute("useOnKeyDown", false)
            API.ApplyBlizzClick(b, proxy)
            b:SetScript("PreClick", function(self, mouseButton)
                if not InCombatLockdown() then API.ApplyBlizzClick(self, proxy) end
                local slot = (mouseButton == "RightButton") and 2 or 1
                self.azViaBlizz = self:GetAttribute("type" .. slot) ~= nil
            end)
            b:HookScript("OnClick", function(self, mouseButton)
                if not self.azViaBlizz and def.onClick then def.onClick(mouseButton) end
            end)
        else
            b:SetScript("OnClick", function(_, mouseButton)
                if def.onClick then def.onClick(mouseButton) end
            end)
        end

        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(Azaath.L(def.label, def.labelEN or def.label), 1, 0.82, 0)
            if def.hint then GameTooltip:AddLine(Azaath.L(def.hint, def.hintEN or def.hint), 0.78, 0.78, 0.78, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)

        microButtons[#microButtons + 1] = b
    end
end

--------------------------------------------------------------------------------
-- Chaveiro estreito (UI-Button-KeyRing) + 5 Bolsas clássicas com asa nos vazios
--------------------------------------------------------------------------------
local function UpdateBags()
    local free = 0
    for bag = 0, 4 do
        free = free + ((Azaath.API and Azaath.API.GetContainerNumFreeSlots and Azaath.API.GetContainerNumFreeSlots(bag)) or 0)
    end
    if backpackCount then
        backpackCount:SetText(format("(%d)", free))
    end
    for i = 1, 4 do
        local slot = bagSlots[i]
        if slot and slot.icon then
            local invID = C_Container and C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(i)
                or (_G.ContainerIDToInventoryID and _G.ContainerIDToInventoryID(i))
            local tex = invID and GetInventoryItemTexture("player", invID)
            if tex then
                slot.icon:SetTexture(tex)
                slot.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
                slot.icon:SetVertexColor(1, 1, 1, 1)
                slot.icon:Show()
            else
                slot.icon:SetTexture(TEX_WING_SLOT)
                slot.icon:SetTexCoord(0, 1, 0, 1)
                slot.icon:SetVertexColor(1, 1, 1, 0.96)
                slot.icon:Show()
            end
        end
    end
end

local function OpenAzaathOrBlizzBags(mouseButton, bagID)
    if mouseButton ~= "RightButton" then
        local inv = Azaath:GetModule("Inventory", true)
        if inv and inv.Toggle and Azaath.db.inventory and Azaath.db.inventory.enabled then
            inv:Toggle()
            return
        end
    end
    if bagID and _G.ToggleBag then
        _G.ToggleBag(bagID)
    elseif _G.ToggleAllBags then
        _G.ToggleAllBags()
    end
end

local function BuildBags()
    local bf = CreateFrame("Frame", "AzaathUIBlizzBags", Azaath.root)
    bf:SetSize(BAG_W_ONE, BAG_SIZE)
    bf:SetFrameStrata("MEDIUM")
    bf:SetFrameLevel(20)
    bagFrame = bf
    bagChrome = EnsurePanelChrome(bf, 5, 4)
    bagChrome:Hide()

    -- Chaveiro clássico estreito (UI-Button-KeyRing)
    local kr = CreateFrame("Button", "AzaathUIBlizzKeyRing", bf)
    kr:SetSize(KR_W, KR_H)
    kr:SetPoint("BOTTOMLEFT", bf, "BOTTOMLEFT", 0, -1)
    kr:SetFrameLevel(bf:GetFrameLevel() + 6)
    kr:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    local krIcon = kr:CreateTexture(nil, "ARTWORK")
    krIcon:SetAllPoints(kr)
    krIcon:SetTexture("Interface\\Buttons\\UI-Button-KeyRing")
    krIcon:SetTexCoord(0.0, 0.56, 0.0, 0.58)
    krIcon:SetVertexColor(1.0, 0.94, 0.80, 1)
    kr.icon = krIcon
    kr:SetScript("OnClick", function(_, btn)
        if _G.ToggleKeyRing and btn == "RightButton" then
            _G.ToggleKeyRing()
        else
            OpenAzaathOrBlizzBags(btn)
        end
    end)
    kr:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(Azaath.L("Chaveiro / Bolsas", "Key Ring / Bags"), 1, 0.82, 0)
        GameTooltip:AddLine(Azaath.L("Clique esquerdo: Inventário Azaath · Clique direito: Chaveiro/Bolsas Blizzard", "Left-click: Azaath Inventory · Right-click: Blizzard Key Ring/Bags"), 0.78, 0.78, 0.78, true)
        GameTooltip:Show()
    end)
    kr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    keyRing = kr

    -- 4 Bolsas equipadas (4..1) + Mochila principal (0)
    local startX = KR_W + 4
    local order = { 4, 3, 2, 1, 0 }
    for idx, bagID in ipairs(order) do
        local b = CreateFrame("Button", "AzaathUIBlizzBag" .. bagID, bf)
        b:SetSize(BAG_SIZE, BAG_SIZE)
        b:SetPoint("BOTTOMLEFT", bf, "BOTTOMLEFT", startX + (idx - 1) * (BAG_SIZE + BAG_GAP), 0)
        b:SetFrameLevel(bf:GetFrameLevel() + 6)
        b:RegisterForClicks("AnyUp")

        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        b.icon = icon

        local border = b:CreateTexture(nil, "OVERLAY")
        border:SetTexture(TEX_SLOT_FRAME)
        border:SetSize(52, 52)
        border:SetPoint("CENTER", b, "CENTER", 0, -1)
        b.border = border

        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

        if bagID == 0 then
            icon:SetTexture("Interface\\Buttons\\Button-Backpack-Up")
            backpackCount = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            backpackCount:SetPoint("BOTTOM", b, "BOTTOM", 0, 2)
            backpackCount:SetTextColor(1, 1, 1)
        else
            bagSlots[bagID] = b
        end

        b:SetScript("OnClick", function(_, mouseButton) OpenAzaathOrBlizzBags(mouseButton, bagID) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(bagID == 0 and Azaath.L("Mochila", "Backpack") or (Azaath.L("Bolsa ", "Bag ") .. bagID), 1, 0.82, 0)
            GameTooltip:AddLine(Azaath.L("Clique esquerdo: Inventário (Azaath) · Clique direito: Bolsa da Blizzard", "Left-click: Inventory (Azaath) · Right-click: Blizzard Bag"), 0.78, 0.78, 0.78, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bagButtons[#bagButtons + 1] = b
    end
    UpdateBags()
end

--------------------------------------------------------------------------------
-- Grifos clássicos marrons / Ornamentos laterais em frames independentes
--------------------------------------------------------------------------------
local function EnsureEndCapFrames()
    if capLFrame then return end
    capLFrame = CreateFrame("Frame", "AzaathUIBlizzCapL", Azaath.root)
    capLFrame:SetSize(CAP_BASE, CAP_BASE)
    capLFrame:SetFrameStrata("MEDIUM")
    capLTex = capLFrame:CreateTexture(nil, "OVERLAY", nil, 5)
    capLTex:SetAllPoints(capLFrame)

    capRFrame = CreateFrame("Frame", "AzaathUIBlizzCapR", Azaath.root)
    capRFrame:SetSize(CAP_BASE, CAP_BASE)
    capRFrame:SetFrameStrata("MEDIUM")
    capRTex = capRFrame:CreateTexture(nil, "OVERLAY", nil, 5)
    capRTex:SetAllPoints(capRFrame)
end

local function ApplyCapArtwork(db, capH)
    local mode = (db and db.blizzEndCap) or "gryphon"
    if mode == "none" then return false end
    local usePaladin = (mode == "paladin")
    if mode == "auto" then
        local _, cls = UnitClass("player")
        usePaladin = (cls == "PALADIN")
    end

    if usePaladin then
        local tex = TEX_AB .. "PaladinEndCap"
        capLTex:SetTexture(tex); capLTex:SetTexCoord(0, 1, 0, 1)
        capRTex:SetTexture(tex); capRTex:SetTexCoord(1, 0, 0, 1)
        return true, capH, capH, false
    end

    capLTex:SetTexture(TEX_GRYPHON); capLTex:SetTexCoord(0, 1, 0, 1)
    capRTex:SetTexture(TEX_GRYPHON); capRTex:SetTexCoord(1, 0, 0, 1)
    return true, capH, capH, true
end

local function PlaceCapIsland(capF, cfg, main, isLeft, w, h, overlap, L)
    if BlizzBar.IsDetached() then
        local sc = (cfg and cfg.scaleCustom and cfg.scale and cfg.scale > 0) and cfg.scale or (L.ms or 1)
        capF:SetParent(Azaath.root)
        capF:SetScale(sc)
        capF:SetSize(w, h)
        capF:ClearAllPoints()
        if cfg and cfg.customPos then
            capF:SetPoint("BOTTOM", Azaath.root, "BOTTOM", cfg.offsetX or 0, cfg.offsetY or 0)
            if Azaath.ClampToScreen then Azaath.ClampToScreen(capF) end
        else
            local k = (L.ms or 1) / sc
            if isLeft then
                capF:SetPoint("BOTTOMRIGHT", main, "BOTTOMLEFT", overlap * k, -2 * k)
            else
                capF:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", -overlap * k, -2 * k)
            end
        end
        capF:SetFrameLevel(34)
        capF:Show()
    else
        capF:SetParent(main)
        capF:SetScale(1)
        capF:SetSize(w, h)
        capF:ClearAllPoints()
        if isLeft then
            capF:SetPoint("BOTTOMRIGHT", main, "BOTTOMLEFT", overlap, -2)
        else
            capF:SetPoint("BOTTOMLEFT", main, "BOTTOMRIGHT", -overlap, -2)
        end
        capF:SetFrameLevel(main:GetFrameLevel() + 12)
        capF:Show()
    end
end

local function ApplyEndCaps(db, L)
    EnsureEndCapFrames()
    if (db and db.blizzEndCap) == "none" then
        capLFrame:Hide()
        capRFrame:Hide()
        return
    end
    local bodyH = (L and L.artH) or (BAR_H - XP_H)
    local mainH = (L and L.mainH) or BAR_H
    local capScale = min(1.25, max(0.85, mainH / BAR_H))
    local capH = floor(CAP_BASE * capScale + 0.5)
    local ok, w, h, isGryphon = ApplyCapArtwork(db, capH)
    if not ok then
        capLFrame:Hide(); capRFrame:Hide()
        return
    end
    local overlap = isGryphon and floor(w * 0.21 + 0.5) or floor(w * 0.14 + 0.5)
    local ab = Azaath.db and Azaath.db.actionbars or {}
    PlaceCapIsland(capLFrame, ab.blizzCapL, frame, true,  w, h, overlap, L)
    PlaceCapIsland(capRFrame, ab.blizzCapR, frame, false, w, h, overlap, L)
end

--------------------------------------------------------------------------------
-- Construção do frame clássico principal e Eventos
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event)
    if event == "BAG_UPDATE" or event == "UNIT_INVENTORY_CHANGED" then
        UpdateBags()
    elseif event == "ACTIONBAR_PAGE_CHANGED" then
        UpdatePageNumber()
    elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" or event == "UPDATE_EXHAUSTION" or event == "PLAYER_ENTERING_WORLD" then
        UpdateXP()
        UpdateMicroExtras()
    else
        UpdateMicroExtras()
    end
end)

local function BuildMainFrame()
    if frame then return frame end
    frame = CreateFrame("Frame", "AzaathUIBlizzMainBar", Azaath.root)
    frame:SetSize(BAR_W, BAR_H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(8)

    bgFill = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    bgFill:SetTexture(Azaath.media.blank)
    bgFill:SetVertexColor(0.05, 0.04, 0.03, 0.90)
    bgFill:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -XP_H)
    bgFill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 0)

    local artH = BAR_H - XP_H
    local padCrop = 21 / 256
    -- Slice 3 usa u0=0.148 para pular as 2 caixinhas vazias; Slice 4 usa a moldura limpa das bolsas
    local slices = {
        { u0 = 0.000, u1 = 1.000, v0 = 0.75 + padCrop, v1 = 1.00 },
        { u0 = 0.000, u1 = 1.000, v0 = 0.50 + padCrop, v1 = 0.75 },
        { u0 = 0.148, u1 = 1.000, v0 = 0.25 + padCrop, v1 = 0.50 },
        { u0 = 0.020, u1 = 0.340, v0 = padCrop,        v1 = 0.25 },
    }
    for i, s in ipairs(slices) do
        local t = frame:CreateTexture(nil, "BACKGROUND")
        t:SetTexture(TEX_BAR_FRAME)
        t:SetTexCoord(s.u0, s.u1, s.v0, s.v1)
        t:SetSize(256, artH)
        t:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", (i - 1) * 256, 0)
        artSlices[i] = { tex = t, u0 = s.u0, u1 = s.u1, v0 = s.v0, v1 = s.v1 }
    end

    EnsureEndCapFrames()
    BuildXPBar()
    BuildPageButtons(frame)
    BuildMicroMenu()
    BuildBags()

    if not eventsRegistered then
        eventsRegistered = true
        for _, ev in ipairs({
            "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_ENTERING_WORLD",
            "BAG_UPDATE", "UNIT_INVENTORY_CHANGED", "ACTIONBAR_PAGE_CHANGED",
            "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "QUEST_LOG_UPDATE",
        }) do
            Azaath.SafeRegister(events, ev)
        end
    end

    return frame
end

--------------------------------------------------------------------------------
-- Cálculo de geometria
--------------------------------------------------------------------------------
local function ComputeLayout(db)
    db = db or (Azaath.db and Azaath.db.actionbars) or {}
    local detached = (db.blizzAttached == false)
    local btnSz = (db.blizzBtnSize and db.blizzBtnSize > 0) and db.blizzBtnSize or BTN_SIZE
    btnSz = max(24, min(64, floor(btnSz + 0.5)))
    local btnGap = (btnSz == BTN_SIZE) and BTN_GAP or max(1, min(3, floor(btnSz / 16 + 0.5)))

    local n1 = Azaath.GetBarButtonCount(1, db)
    local cols = (db.blizzCols and db.blizzCols > 0) and db.blizzCols or 12
    cols = max(4, min(12, floor(cols + 0.5)))
    cols = min(cols, n1)
    local rows = ceil(n1 / cols)

    local bar1W = cols * btnSz + (cols - 1) * btnGap
    local bar1H = rows * btnSz + (rows - 1) * btnGap

    local padL = 22
    local padMid, padR = 14, 14
    local oneRowUtilW = (11 * MICRO_W + 10 * MICRO_GAP) + 10 + BAG_W_ONE
    local oneRowMinW = padL + bar1W + padMid + oneRowUtilW + padR

    local stackMicroW, stackMicroH, stackMicroGap = 19, 20, 0.5
    local stackBagSz, stackBagGap, stackKrW = 20, 3, 14
    local stackPadV = 4
    if bar1H >= 46 then
        stackMicroW, stackMicroH, stackMicroGap = 21, 25, 1
        stackBagSz, stackBagGap, stackKrW = 24, 4, 16
        stackPadV = 8
    end
    if bar1H >= 64 then
        stackMicroW, stackMicroH, stackMicroGap = 22, 28, 1
        stackBagSz, stackBagGap, stackKrW = 28, 4, 18
        stackPadV = 10
    end
    local stackUtilW = max(11 * stackMicroW + 10 * stackMicroGap, stackKrW + 4 + 5 * stackBagSz + 4 * stackBagGap)
    local stackUtilH = stackBagSz + 2 + stackMicroH
    local stackMinW = padL + bar1W + 12 + stackUtilW + padR

    local customW = (db.blizzWidth and db.blizzWidth > 0) and db.blizzWidth or nil
    local utilStacked = (not detached) and (rows > 1)
    local neededW = detached and (padL + bar1W + padR)
        or (utilStacked and stackMinW or oneRowMinW)
    local baseW = (detached and max(BAR_W, oneRowMinW)) or BAR_W
    local reqW = max(customW or baseW, neededW)
    reqW = max(neededW, min(1400, floor(reqW + 0.5)))

    local padBody = (btnSz == BTN_SIZE and rows == 1 and not utilStacked) and 7 or 10
    local artH = utilStacked and max(bar1H + padBody, stackUtilH + stackPadV, 43) or max(bar1H + padBody, 43)
    local showXP = (db.blizzShowXP ~= false)
    local xpSpace = showXP and XP_H or 0
    local mainW = reqW
    local mainH = artH + xpSpace

    return {
        btnSz = btnSz,
        btnGap = btnGap,
        cols = cols,
        rows = rows,
        padL = padL,
        padR = padR,
        bar1W = bar1W,
        bar1H = bar1H,
        mainW = mainW,
        mainH = mainH,
        artH = artH,
        xpSpace = xpSpace,
        showXP = showXP,
        utilStacked = utilStacked,
        stackMicroW = stackMicroW,
        stackMicroH = stackMicroH,
        stackMicroGap = stackMicroGap,
        stackBagSz = stackBagSz,
        stackBagGap = stackBagGap,
        stackKrW = stackKrW,
        stackUtilW = stackUtilW,
        stackUtilH = stackUtilH,
        minW = neededW,
        oneRowMinW = oneRowMinW,
        detached = detached,
        ms = (db.scale and db.scale > 0) and db.scale or 1,
    }
end
BlizzBar.ComputeLayout = ComputeLayout

function BlizzBar.GetSize(db)
    local L = ComputeLayout(db)
    return L.mainW, L.mainH
end

function BlizzBar.GetUtilitySize(key)
    if key == "micro" then
        return 11 * MICRO_W + 10 * MICRO_GAP, MICRO_H
    end
    return BAG_W_ONE, BAG_SIZE
end

function BlizzBar.GetXPSize(db)
    db = db or (Azaath.db and Azaath.db.actionbars) or {}
    local c = db.blizzXP or {}
    local L = ComputeLayout(db)
    local w = (c.width and c.width > 0) and c.width or (L.mainW - 8)
    return max(200, min(1200, floor(w + 0.5))), XP_H
end

function BlizzBar.GetCapSize(key, db)
    db = db or (Azaath.db and Azaath.db.actionbars) or {}
    local L = ComputeLayout(db)
    local capScale = min(1.25, max(0.85, L.mainH / BAR_H))
    local capH = floor(CAP_BASE * capScale + 0.5)
    local mode = db.blizzEndCap or "gryphon"
    local usePaladin = (mode == "paladin")
    if mode == "auto" then
        local _, cls = UnitClass("player")
        usePaladin = (cls == "PALADIN")
    end
    return capH, capH
end

function BlizzBar.GetRootOffset(f)
    if not f then return 0, 0 end
    local root = Azaath.root
    local s = f:GetEffectiveScale()
    local cx, cy = f:GetCenter()
    local rl, rr, rb = root and root:GetLeft(), root and root:GetRight(), root and root:GetBottom()
    if not (s and s > 0 and cx and cy and rl and rr and rb) then return 0, 0 end
    local rx = (rl + rr) / 2
    return floor((cx - rx) / s + 0.5), floor((cy - rb) / s - (f:GetHeight() or 0) / 2 + 0.5)
end

--------------------------------------------------------------------------------
-- Acoplar / Desacoplar módulos em ilhas
--------------------------------------------------------------------------------
function BlizzBar.DetachModules()
    local ab = Azaath.db and Azaath.db.actionbars
    if not ab then return end
    ab.blizzAttachedSize = {
        width = ab.blizzWidth or 0,
        btn = ab.blizzBtnSize or 0,
        cols = ab.blizzCols or 0,
        scale = (ab.scale and ab.scale > 0) and ab.scale or 1,
        mainX = ab.bar1 and ab.bar1.offsetX or 0,
        mainY = ab.bar1 and ab.bar1.offsetY or 0,
    }
    local snap = ab.blizzDetachedLayout
    if type(snap) == "table" and snap.bar1 then
        for id = 1, 4 do
            local src = snap["bar" .. id]
            if type(src) == "table" then
                ab["bar" .. id] = ab["bar" .. id] or {}
                local dst = ab["bar" .. id]
                dst.offsetX = src.offsetX or 0
                dst.offsetY = src.offsetY or 0
                dst.customPos = src.customPos and true or false
                dst.buttonSize = src.buttonSize or 0
                dst.cols = src.cols or 0
                dst.scale = (src.scale and src.scale > 0) and src.scale or 1
                dst.scaleCustom = src.scaleCustom and true or false
            end
        end
        for _, key in ipairs({ "blizzMicro", "blizzBags", "blizzXP", "blizzCapL", "blizzCapR" }) do
            local src = snap[key]
            if type(src) == "table" then
                ab[key] = ab[key] or {}
                local dst = ab[key]
                dst.offsetX = src.offsetX or 0
                dst.offsetY = src.offsetY or 0
                dst.customPos = src.customPos and true or false
                dst.scale = (src.scale and src.scale > 0) and src.scale or 1
                dst.scaleCustom = src.scaleCustom and true or false
                if src.width ~= nil then dst.width = src.width end
                if src.size ~= nil then dst.size = src.size end
            end
        end
    end
    local function Capture(cfg, f)
        if not (cfg and f) or not f:IsShown() then return end
        if not cfg.customPos then
            cfg.offsetX, cfg.offsetY = BlizzBar.GetRootOffset(f)
            cfg.customPos = true
        end
        if not cfg.scaleCustom then
            local sc = ab.scale
            cfg.scale = (sc and sc > 0) and sc or 1
            cfg.scaleCustom = true
        end
    end
    local L = ComputeLayout(ab)
    for id = 1, 4 do
        local cfg = ab["bar" .. id]
        local f = _G["AzaathUIBar" .. id]
        if cfg and f and f:IsShown() then
            Capture(cfg, f)
            if not (cfg.buttonSize and cfg.buttonSize > 0) then cfg.buttonSize = L.btnSz end
            if not (cfg.cols and cfg.cols > 0) then
                local n = Azaath.GetBarButtonCount(id, ab)
                local fit = (n * L.btnSz + (n - 1) * L.btnGap + 16 <= L.mainW)
                cfg.cols = (id == 1) and L.cols or (fit and n or max(1, min(n, L.cols)))
            end
        end
    end
    ab.blizzXP   = ab.blizzXP   or {}
    ab.blizzCapL = ab.blizzCapL or {}
    ab.blizzCapR = ab.blizzCapR or {}
    if not (ab.blizzXP.width and ab.blizzXP.width > 0) then
        ab.blizzXP.width = L.mainW - 8
    end
    Capture(ab.blizzMicro, microFrame)
    Capture(ab.blizzBags, bagFrame)
    Capture(ab.blizzXP, xpFrame)
    Capture(ab.blizzCapL, capLFrame)
    Capture(ab.blizzCapR, capRFrame)
end

function BlizzBar.AttachModules()
    local ab = Azaath.db and Azaath.db.actionbars
    if not ab then return end
    local snap = {}
    for id = 1, 4 do
        local b = ab["bar" .. id]
        if type(b) == "table" then
            snap["bar" .. id] = {
                offsetX = b.offsetX or 0,
                offsetY = b.offsetY or 0,
                customPos = b.customPos and true or false,
                buttonSize = b.buttonSize or 0,
                cols = b.cols or 0,
                scale = (b.scale and b.scale > 0) and b.scale or 1,
                scaleCustom = b.scaleCustom and true or false,
            }
        end
    end
    for _, key in ipairs({ "blizzMicro", "blizzBags", "blizzXP", "blizzCapL", "blizzCapR" }) do
        local c = ab[key]
        if type(c) == "table" then
            snap[key] = {
                offsetX = c.offsetX or 0,
                offsetY = c.offsetY or 0,
                customPos = c.customPos and true or false,
                scale = (c.scale and c.scale > 0) and c.scale or 1,
                scaleCustom = c.scaleCustom and true or false,
                width = c.width,
                size = c.size,
            }
        end
    end
    ab.blizzDetachedLayout = snap

    local s = ab.blizzAttachedSize
    if type(s) == "table" then
        ab.blizzWidth = s.width or 0
        ab.blizzBtnSize = s.btn or 0
        ab.blizzCols = s.cols or 0
        ab.scale = (s.scale and s.scale > 0) and s.scale or 1
        if ab.bar1 and s.mainX ~= nil then
            ab.bar1.offsetX = s.mainX
            ab.bar1.offsetY = s.mainY or 0
            ab.bar1.customPos = false
        end
    else
        ab.blizzWidth, ab.blizzBtnSize, ab.blizzCols, ab.scale = 0, 0, 0, 1
        if ab.bar1 then ab.bar1.customPos = false end
    end
    for id = 1, 4 do
        local b = ab["bar" .. id]
        if b then
            b.buttonSize = 0
            b.cols = 0
            b.scale = 1
            b.scaleCustom = false
        end
    end
    for _, key in ipairs({ "blizzMicro", "blizzBags", "blizzXP", "blizzCapL", "blizzCapR" }) do
        local c = ab[key]
        if c then
            c.scale = 1
            c.scaleCustom = false
        end
    end
end

local function SetFrameParent(f, parent)
    if f and f:GetParent() ~= parent then f:SetParent(parent) end
end

local function LayoutMicroButtons(w, h, gap)
    if not microFrame then return end
    microFrame:SetSize(11 * w + 10 * gap, h)
    for i, b in ipairs(microButtons) do
        b:SetSize(w, h)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", microFrame, "BOTTOMLEFT", (i - 1) * (w + gap), 0)
    end
    if latencyBar then latencyBar:SetSize(max(10, floor(w * 0.6)), 2) end
end

local function LayoutBagButtons(sz, gap, krW, krGap)
    if not bagFrame then return end
    bagFrame:SetSize(UtilityBagWidth(sz, gap, krW, krGap), sz)
    local bd = floor(52 * sz / BAG_SIZE + 0.5)
    if keyRing then
        keyRing:SetSize(krW, floor(sz * 1.06 + 0.5))
        keyRing:ClearAllPoints()
        keyRing:SetPoint("BOTTOMLEFT", bagFrame, "BOTTOMLEFT", 0, -1)
    end
    local bagsX = krW + (krGap or 4)
    for idx, b in ipairs(bagButtons) do
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", bagFrame, "BOTTOMLEFT", bagsX + (idx - 1) * (sz + gap), 0)
        if b.border then b.border:SetSize(bd, bd) end
    end
end

local function PlaceUtilityModule(f, chrome, cfg, main, defX, defY, L)
    if not f then return end
    local detached = BlizzBar.IsDetached()
    if detached then
        local sc = (cfg and cfg.scaleCustom and cfg.scale and cfg.scale > 0) and cfg.scale or (L.ms or 1)
        SetFrameParent(f, Azaath.root)
        f:SetScale(sc)
        f:ClearAllPoints()
        if cfg and cfg.customPos then
            f:SetPoint("BOTTOM", Azaath.root, "BOTTOM", cfg.offsetX or 0, cfg.offsetY or 0)
            if Azaath.ClampToScreen then Azaath.ClampToScreen(f) end
        else
            local k = (L.ms or 1) / sc
            f:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", defX * k, defY * k)
        end
        f:SetFrameLevel(30)
        if chrome then chrome:Hide() end
    else
        SetFrameParent(f, main)
        f:SetScale(1)
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", defX, defY)
        f:SetFrameLevel(main:GetFrameLevel() + 6)
        if chrome then chrome:Hide() end
    end
    local lvl = f:GetFrameLevel() + 2
    if f == microFrame then
        for _, b in ipairs(microButtons) do b:SetFrameLevel(lvl) end
    elseif f == bagFrame then
        if keyRing then keyRing:SetFrameLevel(lvl) end
        for _, b in ipairs(bagButtons) do b:SetFrameLevel(lvl) end
    end
    f:Show()
end

local function LayoutXPModule(main, L, db)
    if not xpFrame then return end
    if L.showXP == false then
        xpFrame:Hide()
        return
    end
    local ab = db or {}
    local cfg = ab.blizzXP
    if type(cfg) ~= "table" then cfg = {}; ab.blizzXP = cfg end

    if BlizzBar.IsDetached() then
        local sc = (cfg.scaleCustom and cfg.scale and cfg.scale > 0) and cfg.scale or (L.ms or 1)
        local w = BlizzBar.GetXPSize(ab)
        SetFrameParent(xpFrame, Azaath.root)
        xpFrame:SetScale(sc)
        xpFrame:SetSize(w, XP_H)
        xpFrame:ClearAllPoints()
        if cfg.customPos then
            xpFrame:SetPoint("BOTTOM", Azaath.root, "BOTTOM", cfg.offsetX or 0, cfg.offsetY or 0)
            if Azaath.ClampToScreen then Azaath.ClampToScreen(xpFrame) end
        else
            local k = (L.ms or 1) / sc
            xpFrame:SetPoint("TOPLEFT", main, "TOPLEFT", 4 * k, 0)
        end
        xpFrame:SetFrameLevel(28)
        xpFrame:Show()
        LayoutXPDividers(w)
    else
        SetFrameParent(xpFrame, main)
        xpFrame:SetScale(1)
        local w = L.mainW - 8
        xpFrame:SetSize(w, XP_H)
        xpFrame:ClearAllPoints()
        xpFrame:SetPoint("TOPLEFT", main, "TOPLEFT", 4, 0)
        xpFrame:SetFrameLevel(main:GetFrameLevel() + 4)
        xpFrame:Show()
        LayoutXPDividers(w)
    end
end

local function LayoutUtilityModules(main, L)
    local ab = (Azaath.db and Azaath.db.actionbars) or {}
    local microCfg = ab.blizzMicro
    if type(microCfg) ~= "table" then microCfg = {}; ab.blizzMicro = microCfg end
    local bagCfg = ab.blizzBags
    if type(bagCfg) ~= "table" then bagCfg = {}; ab.blizzBags = bagCfg end

    local microW = 11 * MICRO_W + 10 * MICRO_GAP

    if L.utilStacked then
        local mW, mH, mGap = L.stackMicroW, L.stackMicroH, L.stackMicroGap
        local bSz, bGap, krW = L.stackBagSz, L.stackBagGap, L.stackKrW
        local microTotalW = 11 * mW + 10 * mGap
        local bagTotalW = UtilityBagWidth(bSz, bGap, krW, 3)
        local stackH = bSz + 2 + mH
        local baseY = max(3, floor((L.artH - stackH) * 0.5))
        local utilRight = L.mainW - L.padR
        LayoutMicroButtons(mW, mH, mGap)
        LayoutBagButtons(bSz, bGap, krW, 3)
        PlaceUtilityModule(microFrame, microChrome, { scale = 1 }, main, utilRight - microTotalW, baseY + bSz + 2, L)
        PlaceUtilityModule(bagFrame, bagChrome, { scale = 1 }, main, utilRight - bagTotalW, baseY, L)
        return
    end

    LayoutMicroButtons(MICRO_W, MICRO_H, MICRO_GAP)
    LayoutBagButtons(BAG_SIZE, BAG_GAP, KR_W, 4)
    local utilRight = L.mainW - 14
    local bagsX = utilRight - BAG_W_ONE
    local microX = bagsX - 8 - microW
    local utilY = max(5, floor((L.artH - MICRO_H) * 0.5))
    PlaceUtilityModule(microFrame, microChrome, microCfg, main, microX, utilY, L)
    PlaceUtilityModule(bagFrame, bagChrome, bagCfg, main, bagsX, utilY, L)
end

local function LayoutMainFrame(db)
    local main = BuildMainFrame()
    local L = ComputeLayout(db)
    lastLayout = L

    main:SetSize(L.mainW, L.mainH)
    local detached = BlizzBar.IsDetached()

    if detached then
        if bgFill then bgFill:Hide() end
        for _, s in ipairs(artSlices) do s.tex:Hide() end
    else
        if bgFill then
            bgFill:ClearAllPoints()
            bgFill:SetPoint("TOPLEFT", main, "TOPLEFT", 2, -L.xpSpace)
            bgFill:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT", -2, 0)
            bgFill:Show()
        end
        for _, s in ipairs(artSlices) do s.tex:Show() end
        if L.rows == 1 and L.btnSz == BTN_SIZE and not L.utilStacked and L.mainW >= 900 then
            local leftW = min(L.mainW - 472, max(L.bar1W + 26, floor(L.mainW * 0.51)))
            local rightW = L.mainW - leftW
            local widths = { leftW * 0.5, leftW * 0.5, rightW * 0.55, rightW * 0.45 }
            local x = 0
            for i, s in ipairs(artSlices) do
                local w = widths[i]
                s.tex:SetTexCoord(s.u0, s.u1, s.v0, s.v1)
                s.tex:SetSize(max(1, w), L.artH)
                s.tex:ClearAllPoints()
                s.tex:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", x, 0)
                x = x + w
            end
        else
            local sliceW = L.mainW / 4
            for i, s in ipairs(artSlices) do
                s.tex:SetTexCoord(0.18, 0.82, s.v0, s.v1)
                s.tex:SetSize(max(1, sliceW), L.artH)
                s.tex:ClearAllPoints()
                s.tex:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", (i - 1) * sliceW, 0)
            end
        end
    end

    ApplyEndCaps(db, L)
    LayoutXPModule(main, L, db)
    LayoutUtilityModules(main, L)

    return main, L
end

function BlizzBar.Hide()
    if frame then frame:Hide() end
    if xpFrame then xpFrame:Hide() end
    if capLFrame then capLFrame:Hide() end
    if capRFrame then capRFrame:Hide() end
    if microFrame then microFrame:Hide() end
    if bagFrame then bagFrame:Hide() end
    for i = 1, 4 do
        local b = _G["AzaathUIBar" .. i]
        if b then SetTrayVisible(b, false) end
    end
end

function BlizzBar.GetAnchorFrames(count, bars)
    local main = frame or BuildMainFrame()
    local L2 = lastLayout or ComputeLayout()
    if BlizzBar.IsDetached() and bars and bars[1] then
        local top = (count >= 4 and bars[4]) or (count >= 3 and bars[3]) or (count >= 2 and bars[2]) or bars[1]
        return {
            stance = { frame = top, point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = 0, y = 8 },
            pet    = { frame = top, point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = 0, y = 8 },
        }
    end
    if count <= 1 or not (bars and bars[2]) then
        return {
            stance = { frame = main, point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = L2.padL or 22, y = 6 },
            pet    = { frame = main, point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = -8, y = 6 },
        }
    end
    if count == 2 or not bars[3] then
        local b2w = L2.bar2W or bars[2]:GetWidth() or L2.bar1W
        local petRight = (b2w > L2.mainW * 0.68)
            and { frame = bars[2], point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = 0, y = 6 }
            or  { frame = main,    point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = -8, y = 6 }
        return {
            stance = { frame = bars[2], point = "BOTTOMLEFT", relPoint = "TOPLEFT", x = 0, y = 6 },
            pet    = petRight,
        }
    end
    if count >= 4 and bars[4] then
        if L2.bar3Stacked then
            return {
                stance = { frame = bars[4], point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = 0, y = 6 },
                pet    = { frame = bars[4], point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = 0, y = 6 },
            }
        end
        return {
            stance = { frame = bars[4], point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = 0, y = 6 },
            pet    = { frame = bars[3], point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = 0, y = 6 },
        }
    end
    if L2.bar3Stacked then
        return {
            stance = { frame = bars[3], point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = 0, y = 6 },
            pet    = { frame = bars[3], point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = 0, y = 6 },
        }
    end
    return {
        stance = { frame = bars[2], point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = 0, y = 6 },
        pet    = { frame = bars[3], point = "BOTTOMRIGHT", relPoint = "TOPRIGHT", x = 0, y = 6 },
    }
end

--------------------------------------------------------------------------------
-- Posicionamento das 4 barras de ação
--------------------------------------------------------------------------------
function BlizzBar.PlaceBar(bar, id, db)
    local main, L
    if id == 1 or not lastLayout or not frame then
        main, L = LayoutMainFrame(db)
        local sc = (db.scale and db.scale > 0) and db.scale or 1
        local b1cfg = db.bar1 or {}
        local ox = (not b1cfg.customPos and b1cfg.offsetX) or 0
        local oy = (not b1cfg.customPos and b1cfg.offsetY) or 0

        main:SetScale(sc)
        main:ClearAllPoints()
        main:SetPoint("BOTTOM", Azaath.root, "BOTTOM", ox, oy)
        if Azaath.ClampToScreen then Azaath.ClampToScreen(main) end
        main:Show()
    else
        main = frame
        L = lastLayout
    end

    local sc = (db.scale and db.scale > 0) and db.scale or 1
    local btnSz, btnGap = L.btnSz, L.btnGap
    local useCols, useRows
    local detached = BlizzBar.IsDetached()
    local bcfg = db["bar" .. id] or {}
    local nBtn = Azaath.GetBarButtonCount(id, db)

    if id >= 5 then
        btnSz = (bcfg.buttonSize and bcfg.buttonSize > 0) and max(24, min(64, floor(bcfg.buttonSize + 0.5))) or btnSz
        btnGap = max(1, min(3, floor(btnSz / 16 + 0.5)))
        useCols = (bcfg.cols and bcfg.cols > 0) and max(1, min(nBtn, floor(bcfg.cols + 0.5))) or nBtn
        useRows = ceil(nBtn / useCols)
        local barW = useCols * btnSz + (useCols - 1) * btnGap
        local barH = useRows * btnSz + (useRows - 1) * btnGap
        local bsc = (bcfg.scaleCustom and bcfg.scale and bcfg.scale > 0) and bcfg.scale or sc
        bar:SetScale(bsc)
        bar:SetWidth(barW)
        bar:SetHeight(barH)
        bar:ClearAllPoints()
        if bcfg.customPos then
            bar:SetPoint("BOTTOM", Azaath.root, "BOTTOM", bcfg.offsetX or 0, bcfg.offsetY or 0)
            if Azaath.ClampToScreen then Azaath.ClampToScreen(bar) end
        elseif id == 5 then
            local cap = (capLFrame and capLFrame:IsShown()) and capLFrame or main
            local k = (cap:GetScale() or sc) / bsc
            bar:SetPoint("BOTTOMRIGHT", cap, "BOTTOMLEFT", -2 * k, 2 * k)
        else
            local cap = (capRFrame and capRFrame:IsShown()) and capRFrame or main
            local k = (cap:GetScale() or sc) / bsc
            bar:SetPoint("BOTTOMLEFT", cap, "BOTTOMRIGHT", 2 * k, 2 * k)
        end
        bar:SetFrameLevel(25)
        SetTrayVisible(bar, false)
        if bar.buttons then
            for i, b in ipairs(bar.buttons) do
                if i > nBtn then
                    b:Hide()
                else
                    local r, c = floor((i - 1) / useCols), (i - 1) % useCols
                    b:SetSize(btnSz, btnSz)
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", bar, "TOPLEFT", c * (btnSz + btnGap), -r * (btnSz + btnGap))
                    BlizzBar.SkinButton(b, btnSz, false)
                    b:Show()
                end
            end
        end
        return
    end

    if detached then
        btnSz = (bcfg.buttonSize and bcfg.buttonSize > 0) and max(24, min(64, floor(bcfg.buttonSize + 0.5))) or btnSz
        btnGap = max(1, min(3, floor(btnSz / 16 + 0.5)))
        useCols = (bcfg.cols and bcfg.cols > 0) and max(1, min(nBtn, floor(bcfg.cols + 0.5))) or min(nBtn, L.cols)
        useRows = ceil(nBtn / useCols)
    elseif id == 1 then
        useCols, useRows = L.cols, L.rows
    else
        if nBtn * btnSz + (nBtn - 1) * btnGap + 16 <= L.mainW then
            useCols, useRows = nBtn, 1
        else
            useCols = max(1, min(nBtn, L.cols))
            useRows = ceil(nBtn / useCols)
        end
    end

    local barW = useCols * btnSz + (useCols - 1) * btnGap
    local barH = useRows * btnSz + (useRows - 1) * btnGap
    local stackGap = btnGap + 1

    if detached then
        local bsc = (bcfg.scaleCustom and bcfg.scale and bcfg.scale > 0) and bcfg.scale or sc
        local k = (L.ms or 1) / bsc
        bar:SetScale(bsc)
        bar:SetWidth(barW)
        bar:SetHeight(barH)
        bar:ClearAllPoints()
        if bcfg.customPos then
            bar:SetPoint("BOTTOM", Azaath.root, "BOTTOM", bcfg.offsetX or 0, bcfg.offsetY or 0)
        elseif id == 1 then
            local b1y = max(3, floor((L.artH - barH) * 0.5))
            bar:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", L.padL * k, b1y * k)
        else
            local sideBySide = (L.padL + 2 * L.bar1W + btnGap <= L.mainW)
            local x, y = L.padL, stackGap
            if id == 3 and sideBySide then
                x = L.padL + L.bar1W + btnGap
            elseif id == 3 then
                y = stackGap + L.bar1H + stackGap
            elseif id == 4 then
                y = sideBySide and (stackGap + L.bar1H + stackGap) or (stackGap + 2 * (L.bar1H + stackGap))
            end
            bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", x * k, y * k)
        end
        bar:SetFrameLevel(25)
        if bcfg.customPos and Azaath.ClampToScreen then Azaath.ClampToScreen(bar) end
        SetTrayVisible(bar, false)
    else
        SetTrayVisible(bar, false)
        bar:SetScale(sc)
        bar:SetWidth(barW)
        bar:SetHeight(barH)
        bar:ClearAllPoints()
        if id == 1 then
            local b1y = max(3, floor((L.artH - barH) * 0.5))
            bar:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", L.padL, b1y)
        elseif id == 2 then
            L.bar2W, L.bar2H = barW, barH
            bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL, stackGap)
        elseif id == 3 then
            local sideBySide = (L.padL + 2 * barW + btnGap <= L.mainW)
            L.bar3Stacked = not sideBySide
            L.bar3H = barH
            if sideBySide then
                bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL + barW + btnGap, stackGap)
            else
                local b2h = L.bar2H or barH
                bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL, stackGap + b2h + stackGap)
            end
        else
            local y
            if L.bar3Stacked then
                y = stackGap + (L.bar2H or barH) + stackGap + (L.bar3H or barH) + stackGap
            else
                y = stackGap + (L.bar2H or barH) + stackGap
            end
            bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL, y)
        end
        bar:SetFrameLevel(main:GetFrameLevel() + 5)
    end

    if id == 1 and pageHolder then
        if detached then
            SetFrameParent(pageHolder, bar)
            pageHolder:SetFrameLevel(bar:GetFrameLevel() + 8)
            pageHolder:ClearAllPoints()
            pageHolder:SetPoint("RIGHT", bar, "LEFT", -3, 0)
        else
            SetFrameParent(pageHolder, main)
            pageHolder:SetFrameLevel(main:GetFrameLevel() + 16)
            pageHolder:ClearAllPoints()
            pageHolder:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", 4, max(2, floor((L.artH - 40) * 0.5)))
        end
    end

    if bar.buttons then
        local isMainBar = (id == 1)
        for i, b in ipairs(bar.buttons) do
            if i > nBtn then
                b:Hide()
            else
                local r, c = floor((i - 1) / useCols), (i - 1) % useCols
                b:SetSize(btnSz, btnSz)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", bar, "TOPLEFT", c * (btnSz + btnGap), -r * (btnSz + btnGap))
                BlizzBar.SkinButton(b, btnSz, isMainBar)
                b:Show()
            end
        end
    end

    UpdateXP()
    UpdateBags()
    UpdatePageNumber()
    UpdateMicroExtras()
end
