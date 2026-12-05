--[[----------------------------------------------------------------------------
    AzaathUI - Modules/BlizzPlayerFrame.lua
    Cópia do quadro de jogador estilo Blizzard criada pelo Azaath (skin "blizzard").
    Modo "paladin" usa exatamente a arte conceitual esculpida (PaladinPlayerFrame.tga):
      * Coroa do Punho de Prata, asas em bronze envelhecido, anel do retrato,
        círculo do nível e moldura das barras recortados da arte aprovada.
      * Retrato 2D/3D vivo, nome, vida, recurso, nível, líder, descanso e combate
        encaixados nos recortes exatos da textura.
    Modo "none" (ou "auto" fora de Paladino) usa os atlas padrão da Blizzard (c60).

    * SecureUnitButtonTemplate: clique esquerdo seleciona o jogador, clique
      direito abre o menu de unidade nativo da Blizzard ("togglemenu") sem taint.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("BlizzPlayerFrame")

local _G = _G
local pairs, ipairs, pcall, format = pairs, ipairs, pcall, string.format
local UnitName, UnitLevel, UnitEffectiveLevel = UnitName, UnitLevel, UnitEffectiveLevel
local UnitHealth, UnitHealthMax = UnitHealth, UnitHealthMax
local UnitPower, UnitPowerMax, UnitPowerType = UnitPower, UnitPowerMax, UnitPowerType
local UnitClass, UnitFactionGroup, UnitAffectingCombat = UnitClass, UnitFactionGroup, UnitAffectingCombat
local UnitIsGroupLeader, UnitHasVehicleUI, IsResting = UnitIsGroupLeader, UnitHasVehicleUI, IsResting
local SetPortraitTexture = SetPortraitTexture

-- Escala 0.58 sobre o TGA 512x256 -> quadro de 297x148 px
local PAL_S = 0.58
local PAL_W, PAL_H = math.floor(512 * PAL_S + 0.5), math.floor(256 * PAL_S + 0.5)
local BLZ_W, BLZ_H = 232, 100
local POWER_POLL = 0.05

local POWER_ATLAS = {
    MANA        = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana",
    RAGE        = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Rage",
    ENERGY      = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Energy",
    FOCUS       = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Focus",
    RUNIC_POWER = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-RunicPower",
}
local POWER_COLORS = {
    [0] = { 0.08, 0.36, 0.85 },
    [1] = { 0.85, 0.14, 0.12 },
    [2] = { 0.86, 0.50, 0.18 },
    [3] = { 0.90, 0.78, 0.18 },
    [6] = { 0.12, 0.72, 0.88 },
}

local playerFrame, targetAnchor, targetHooked
local portBg, portrait, portMask
local barBackdrop, healthBar, healthText, manaBar, manaText
local paladinArt, blizzArt, blizzFrameTex, statusTex, flashTex
local nameText, levelText, levelBg, levelSocketBg, factionIcon
local attackIcon, restIcon, leaderIcon
local powerElapsed, inCombat, isHovered, usingPaladin = 0, false, false, true

local function TryAtlas(tex, atlas, useSize)
    if tex and tex.SetAtlas then
        local ok = pcall(tex.SetAtlas, tex, atlas, useSize and true or false)
        if ok and tex:GetAtlas() then return true end
    end
    return false
end

local function SetBarAtlasOrColor(bar, atlas, r, g, b)
    local tex = bar:GetStatusBarTexture()
    if tex and tex.SetAtlas then
        local ok = pcall(tex.SetAtlas, tex, atlas)
        if ok and tex:GetAtlas() then
            bar:SetStatusBarColor(1, 1, 1, 1)
            return
        end
    end
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(r, g, b, 1)
end

local function ActiveUnit()
    if UnitHasVehicleUI and UnitHasVehicleUI("player") then return "vehicle" end
    return "player"
end

-- Texto de status da vida/mana, como na Blizzard:
-- "auto" (só no hover / CVar statusText), "none", "percent", "numeric" ou "both"
local STATUS_MODES = { auto = true, none = true, percent = true, numeric = true, both = true }

local function StatusMode()
    local db = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer
    local mode = db and db.statusText
    if type(mode) == "string" and STATUS_MODES[mode] then return mode end
    return "auto"
end

local function ShouldShowTexts()
    local mode = StatusMode()
    if mode ~= "auto" then return mode ~= "none" end
    if isHovered then return true end
    if GetCVar then
        local st = GetCVar("statusText")
        if st and st ~= "0" then return true end
    end
    return false
end

local function IsPaladinMode()
    local db = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer
    local mode = (db and db.border) or "paladin"
    if mode == "paladin" then return true end
    if mode == "auto" then
        local _, cls = UnitClass("player")
        return cls == "PALADIN"
    end
    return false
end

local function SetPairText(fs, cur, max)
    if Azaath.AnySecret(cur, max) then
        if not pcall(fs.SetFormattedText, fs, "%s / %s", cur, max) then
            pcall(fs.SetText, fs, cur)
        end
    else
        fs:SetFormattedText("%s / %s", cur or 0, max or 0)
    end
end

-- Porcentagem de vida/recurso. Em combate o valor pode vir secreto (o Lua não
-- pode comparar), então pedimos a curva ao cliente (UnitHealthPercent /
-- UnitPowerPercent), que devolve a porcentagem já calculada por ele.
local function StatusPercent(unit, cur, max, isPower)
    local fn
    if isPower then
        fn = _G.UnitPowerPercent
    else
        fn = _G.UnitHealthPercent
    end
    local curve = _G.CurveConstants and _G.CurveConstants.ScaleTo100
    if fn and curve then
        local ok, pct
        if isPower then
            ok, pct = pcall(fn, unit, nil, true, curve)
        else
            ok, pct = pcall(fn, unit, true, curve)
        end
        if not ok then pct = nil end
        if pct ~= nil then return pct end
    end
    if not Azaath.AnySecret(cur, max) and max and max > 0 then
        return math.floor((cur / max) * 100 + 0.5)
    end
end

-- Porcentagem protegida: o cliente formata o valor; "%.0f" arredonda (sem isso
-- o valor sai com todos os decimais: "98.812126159668%").
local function SetSecretPercent(fs, pct)
    if pcall(fs.SetFormattedText, fs, "%.0f%%", pct) then return end
    if pcall(fs.SetFormattedText, fs, "%d%%", pct) then return end
    pcall(fs.SetFormattedText, fs, "%s%%", pct)
end

local function SetSecretBoth(fs, cur, pct)
    if pcall(fs.SetFormattedText, fs, "%s (%.0f%%)", cur, pct) then return end
    if pcall(fs.SetFormattedText, fs, "%s (%d%%)", cur, pct) then return end
    pcall(fs.SetFormattedText, fs, "%s (%s%%)", cur, pct)
end

-- Vida/mana no formato escolhido (porcentagem, número real ou ambos)
local function SetStatusText(fs, unit, cur, max, mode, isPower)
    if mode == "auto" then
        SetPairText(fs, cur, max)
        return
    end

    local secret = Azaath.AnySecret(cur, max)
    local pct = StatusPercent(unit, cur, max, isPower)
    local pctSecret = pct ~= nil and Azaath.IsSecret(pct) or false
    local pctNum
    if pct ~= nil and not pctSecret then pctNum = math.floor(pct + 0.5) end

    if mode == "percent" then
        if pctSecret then
            SetSecretPercent(fs, pct)
        elseif pctNum then
            fs:SetText(pctNum .. "%")
        elseif secret then
            pcall(fs.SetFormattedText, fs, "%s", cur)
        else
            fs:SetText(Azaath.Thousands(cur))
        end
    elseif mode == "numeric" then
        if secret then
            pcall(fs.SetFormattedText, fs, "%s", cur)
        else
            fs:SetText(Azaath.Thousands(cur))
        end
    else -- both
        if secret then
            if pctSecret then
                SetSecretBoth(fs, cur, pct)
            elseif pctNum then
                pcall(fs.SetFormattedText, fs, "%s (" .. pctNum .. "%%)", cur)
            else
                pcall(fs.SetFormattedText, fs, "%s", cur)
            end
        elseif pctNum then
            fs:SetText(Azaath.Thousands(cur) .. " (" .. pctNum .. "%)")
        else
            fs:SetText(Azaath.Thousands(cur))
        end
    end
end

local function UpdateHealth()
    if not healthBar then return end
    local u = ActiveUnit()
    local cur, max = UnitHealth(u), UnitHealthMax(u)
    if cur and max then
        pcall(healthBar.SetMinMaxValues, healthBar, 0, max)
        pcall(healthBar.SetValue, healthBar, cur)
    end
    if healthText then
        if ShouldShowTexts() then
            SetStatusText(healthText, u, cur, max, StatusMode(), false)
            healthText:Show()
        else
            healthText:Hide()
        end
    end
end

local function UpdatePower()
    if not manaBar then return end
    local u = ActiveUnit()
    local ok, pType, pToken = pcall(UnitPowerType, u)
    if not ok or Azaath.IsSecret(pType) then pType = nil end
    if not ok or Azaath.IsSecret(pToken) then pToken = nil end
    local atlas = POWER_ATLAS[pToken or "MANA"] or POWER_ATLAS.MANA
    local col = POWER_COLORS[pType or 0] or POWER_COLORS[0]
    if manaBar._token ~= pToken then
        manaBar._token = pToken
        SetBarAtlasOrColor(manaBar, atlas, col[1], col[2], col[3])
    end
    local cur, max = UnitPower(u, pType), UnitPowerMax(u, pType)
    if cur and max then
        pcall(manaBar.SetMinMaxValues, manaBar, 0, max)
        pcall(manaBar.SetValue, manaBar, cur)
    end
    if manaText then
        if ShouldShowTexts() then
            SetStatusText(manaText, u, cur, max, StatusMode(), true)
            manaText:Show()
        else
            manaText:Hide()
        end
    end
end

local function UpdateStatus()
    if not playerFrame then return end
    local resting = IsResting and IsResting()
    if inCombat then
        if not usingPaladin and statusTex then statusTex:SetVertexColor(1, 0, 0, 0.85); statusTex:Show() end
        if not usingPaladin and flashTex then flashTex:Show() end
        if attackIcon then attackIcon:Show() end
        if restIcon then restIcon:Hide() end
    elseif resting then
        if not usingPaladin and statusTex then statusTex:SetVertexColor(1, 0.88, 0.25, 0.85); statusTex:Show() end
        if flashTex then flashTex:Hide() end
        if attackIcon then attackIcon:Hide() end
        if restIcon then restIcon:Show() end
    else
        if statusTex then statusTex:Hide() end
        if flashTex then flashTex:Hide() end
        if attackIcon then attackIcon:Hide() end
        if restIcon then restIcon:Hide() end
    end
end

local function UpdateIdentity()
    if not playerFrame then return end
    local u = ActiveUnit()
    if portrait then SetPortraitTexture(portrait, u) end
    if nameText then nameText:SetText(UnitName(u) or "") end
    if levelText then
        local lvl = (UnitEffectiveLevel and UnitEffectiveLevel("player")) or UnitLevel("player") or 1
        levelText:SetText(lvl)
    end
    if leaderIcon then
        leaderIcon:SetShown(UnitIsGroupLeader and UnitIsGroupLeader("player") and true or false)
    end
    if factionIcon then
        local fac = UnitFactionGroup and UnitFactionGroup("player")
        if usingPaladin then
            -- A arte conceitual já traz o brasão da Aliança pintado; só sobrepõe se for Horda
            if fac == "Horde" then
                TryAtlas(factionIcon, "UI-HUD-UnitFrame-SmallCircle-Horde", false)
                factionIcon:Show()
            else
                factionIcon:Hide()
            end
        elseif fac == "Alliance" then
            TryAtlas(factionIcon, "UI-HUD-UnitFrame-SmallCircle-Alliance", false)
            factionIcon:Show()
        elseif fac == "Horde" then
            TryAtlas(factionIcon, "UI-HUD-UnitFrame-SmallCircle-Horde", false)
            factionIcon:Show()
        else
            factionIcon:Hide()
        end
    end
end

-- Ajusta todas as âncoras para bater com a arte conceitual (512x256 * PAL_S) ou com o quadro c60.
local function ApplyModeGeometry()
    if not playerFrame then return end
    usingPaladin = IsPaladinMode()
    local f = playerFrame

    if usingPaladin then
        f:SetSize(PAL_W, PAL_H)
        paladinArt:Show()
        blizzArt:Hide()
        levelBg:Hide()
        levelSocketBg:Show()

        local pDiam = 112 * PAL_S
        local pX, pY = 171.3 * PAL_S, -129.5 * PAL_S
        portBg:SetSize(pDiam, pDiam)
        portBg:ClearAllPoints()
        portBg:SetPoint("CENTER", f, "TOPLEFT", pX, pY)

        portrait:SetSize(pDiam, pDiam)
        portrait:ClearAllPoints()
        portrait:SetPoint("CENTER", f, "TOPLEFT", pX, pY)
        if portMask then portMask:SetSize(pDiam, pDiam) end

        local bx = 242 * PAL_S
        local bw = 219 * PAL_S
        barBackdrop:SetSize(bw, (171 - 85) * PAL_S)
        barBackdrop:ClearAllPoints()
        barBackdrop:SetPoint("TOPLEFT", f, "TOPLEFT", bx, -85 * PAL_S)

        nameText:SetSize(bw - 8, (117 - 86) * PAL_S)
        nameText:ClearAllPoints()
        nameText:SetPoint("CENTER", f, "TOPLEFT", bx + bw / 2, -101 * PAL_S)

        healthBar:SetSize(bw, (148.5 - 122.5) * PAL_S)
        healthBar:ClearAllPoints()
        healthBar:SetPoint("TOPLEFT", f, "TOPLEFT", bx, -122.5 * PAL_S)

        manaBar:SetSize(bw, (171 - 151.5) * PAL_S)
        manaBar:ClearAllPoints()
        manaBar:SetPoint("TOPLEFT", f, "TOPLEFT", bx, -151.5 * PAL_S)

        local lx, ly = 130.1 * PAL_S, -176.3 * PAL_S
        local ld = 47 * PAL_S
        levelSocketBg:SetSize(ld, ld)
        levelSocketBg:ClearAllPoints()
        levelSocketBg:SetPoint("CENTER", f, "TOPLEFT", lx, ly)

        levelText:SetFont(Azaath.media.fontTitleB or Azaath.media.fontBold, 14, "OUTLINE")
        levelText:ClearAllPoints()
        levelText:SetPoint("CENTER", f, "TOPLEFT", lx, ly)

        factionIcon:ClearAllPoints()
        factionIcon:SetPoint("CENTER", f, "TOPLEFT", 105 * PAL_S, -153 * PAL_S)

        attackIcon:ClearAllPoints()
        attackIcon:SetPoint("CENTER", f, "TOPLEFT", 214 * PAL_S, -166 * PAL_S)

        restIcon:ClearAllPoints()
        restIcon:SetPoint("CENTER", f, "TOPLEFT", 214 * PAL_S, -72 * PAL_S)

        leaderIcon:ClearAllPoints()
        leaderIcon:SetPoint("TOPLEFT", f, "TOPLEFT", bx + 2, -74 * PAL_S)

        if f.comboBar then
            f.comboBar:ClearAllPoints()
            f.comboBar:SetPoint("TOPLEFT", f, "TOPLEFT", bx, -177 * PAL_S)
        end
    else
        f:SetSize(BLZ_W, BLZ_H)
        paladinArt:Hide()
        blizzArt:Show()
        levelBg:Show()
        levelSocketBg:Hide()

        portBg:SetSize(60, 60)
        portBg:ClearAllPoints()
        portBg:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -19)

        portrait:SetSize(60, 60)
        portrait:ClearAllPoints()
        portrait:SetPoint("TOPLEFT", f, "TOPLEFT", 24, -19)
        if portMask then portMask:SetSize(60, 60) end

        barBackdrop:SetSize(124, 31)
        barBackdrop:ClearAllPoints()
        barBackdrop:SetPoint("TOPLEFT", f, "TOPLEFT", 85, -40)

        nameText:SetSize(116, 12)
        nameText:ClearAllPoints()
        nameText:SetPoint("TOPLEFT", f, "TOPLEFT", 89, -27)

        healthBar:SetSize(122, 16)
        healthBar:ClearAllPoints()
        healthBar:SetPoint("TOPLEFT", f, "TOPLEFT", 86, -44)

        manaBar:SetSize(120, 9)
        manaBar:ClearAllPoints()
        manaBar:SetPoint("TOPLEFT", f, "TOPLEFT", 86, -62)

        levelText:SetFont(Azaath.media.fontBold, 12, "OUTLINE")
        levelText:ClearAllPoints()
        levelText:SetPoint("CENTER", levelBg, "CENTER", 0, 0)

        factionIcon:ClearAllPoints()
        factionIcon:SetPoint("TOP", levelBg, "TOPLEFT", 6, 4)

        attackIcon:ClearAllPoints()
        attackIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 64, -62)

        restIcon:ClearAllPoints()
        restIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 64, -8)

        leaderIcon:ClearAllPoints()
        leaderIcon:SetPoint("TOPLEFT", f, "TOPLEFT", 86, -10)

        if f.comboBar then
            f.comboBar:ClearAllPoints()
            f.comboBar:SetPoint("TOPLEFT", manaBar, "BOTTOMLEFT", 0, -5)
        end
    end
end

local function UpdateVehicleUnit()
    if not playerFrame then return end
    local u = ActiveUnit()
    if playerFrame:GetAttribute("unit") ~= u then
        Azaath:RunOutOfCombat(function()
            playerFrame:SetAttribute("unit", u)
        end)
    end
    UpdateIdentity()
    UpdateHealth()
    UpdatePower()
end

--------------------------------------------------------------------------------
-- Construção
--------------------------------------------------------------------------------
local function BuildFrame()
    if playerFrame then return playerFrame end

    local f = CreateFrame("Button", "AzaathUIBlizzPlayer", Azaath.root, "SecureUnitButtonTemplate")
    f:SetSize(PAL_W, PAL_H)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(5)
    f:RegisterForClicks("AnyUp")
    f:SetAttribute("unit", "player")
    f:SetAttribute("*type1", "target")
    if Azaath.IS_MODERN then
        f:SetAttribute("*type2", "togglemenu")
        if Azaath.RegisterAzMenuOwner then Azaath.RegisterAzMenuOwner(f) end
    end

    portBg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    portBg:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    portBg:SetVertexColor(0.03, 0.03, 0.04, 0.94)

    portrait = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    if f.CreateMaskTexture and portrait.AddMaskTexture then
        portMask = f:CreateMaskTexture()
        portMask:SetPoint("CENTER", portrait, "CENTER", 0, 0)
        if not TryAtlas(portMask, "UI-HUD-UnitFrame-Player-Portrait-Mask", false) then
            portMask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        end
        portrait:AddMaskTexture(portMask)
    end

    barBackdrop = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    barBackdrop:SetTexture(Azaath.media.blank)
    barBackdrop:SetVertexColor(0.06, 0.04, 0.02, 0.92)

    healthBar = CreateFrame("StatusBar", nil, f)
    healthBar:SetFrameLevel(f:GetFrameLevel() + 2)
    SetBarAtlasOrColor(healthBar, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health", 0.20, 0.78, 0.14)

    manaBar = CreateFrame("StatusBar", nil, f)
    manaBar:SetFrameLevel(f:GetFrameLevel() + 2)
    SetBarAtlasOrColor(manaBar, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Mana", 0.08, 0.35, 0.85)

    -- Arte completa do conceito de Paladino
    paladinArt = CreateFrame("Frame", nil, f)
    paladinArt:SetAllPoints(f)
    paladinArt:SetFrameLevel(f:GetFrameLevel() + 4)

    local palTex = paladinArt:CreateTexture(nil, "ARTWORK")
    palTex:SetTexture(Azaath.media.path .. "UnitFrames\\PaladinPlayerFrame")
    palTex:SetAllPoints(paladinArt)

    -- Arte padrão Blizzard (c60) quando borda = none (atrás das barras para não escurecê-las)
    blizzArt = CreateFrame("Frame", nil, f)
    blizzArt:SetAllPoints(f)
    blizzArt:SetFrameLevel(f:GetFrameLevel() + 1)

    blizzFrameTex = blizzArt:CreateTexture(nil, "ARTWORK")
    blizzFrameTex:SetPoint("CENTER", f, "CENTER", 0, 0)
    if not TryAtlas(blizzFrameTex, "UI-HUD-UnitFrame-Player-PortraitOn", true) then
        blizzFrameTex:SetSize(198, 71)
        blizzFrameTex:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame")
    end

    -- Textos e emblemas acima da moldura
    local topLayer = CreateFrame("Frame", nil, f)
    topLayer:SetAllPoints(f)
    topLayer:SetFrameLevel(f:GetFrameLevel() + 7)

    statusTex = topLayer:CreateTexture(nil, "ARTWORK", nil, 1)
    statusTex:SetPoint("TOPLEFT", f, "TOPLEFT", 17, -14)
    if not TryAtlas(statusTex, "UI-HUD-UnitFrame-Player-PortraitOn-Status", true) then
        statusTex:SetSize(198, 71)
    end
    statusTex:Hide()

    flashTex = topLayer:CreateTexture(nil, "ARTWORK", nil, 2)
    flashTex:SetPoint("CENTER", f, "CENTER", -1.5, 1)
    TryAtlas(flashTex, "UI-HUD-UnitFrame-Player-PortraitOn-InCombat", true)
    flashTex:SetVertexColor(1, 0.2, 0.2, 0.75)
    flashTex:Hide()

    nameText = topLayer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nameText:SetJustifyH("CENTER")
    nameText:SetTextColor(1, 0.82, 0)

    healthText = topLayer:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    healthText:SetPoint("CENTER", healthBar, "CENTER", 0, 0)
    healthText:SetTextColor(1, 1, 1)
    healthText:Hide()

    manaText = topLayer:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    manaText:SetPoint("CENTER", manaBar, "CENTER", 0, 0)
    manaText:SetTextColor(1, 1, 1)
    manaText:Hide()

    levelSocketBg = topLayer:CreateTexture(nil, "BACKGROUND")
    levelSocketBg:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    levelSocketBg:SetVertexColor(0.06, 0.04, 0.02, 0.96)

    levelBg = topLayer:CreateTexture(nil, "BACKGROUND")
    levelBg:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 13, 7)
    if not TryAtlas(levelBg, "UI-HUD-UnitFrame-SmallCircle", true) then
        levelBg:SetSize(32, 32)
        levelBg:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        levelBg:SetVertexColor(0.12, 0.10, 0.08, 0.95)
    end

    levelText = topLayer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    levelText:SetTextColor(1, 1, 1)
    levelText:SetShadowOffset(1, -1)
    levelText:SetShadowColor(0, 0, 0, 0.9)

    factionIcon = topLayer:CreateTexture(nil, "OVERLAY", nil, 2)
    factionIcon:SetSize(20, 22)

    attackIcon = topLayer:CreateTexture(nil, "OVERLAY", nil, 3)
    if not TryAtlas(attackIcon, "UI-HUD-UnitFrame-Player-CombatIcon", true) then
        attackIcon:SetSize(18, 18)
        attackIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
        attackIcon:SetTexCoord(0.5, 1, 0, 0.5)
    end
    attackIcon:Hide()

    restIcon = topLayer:CreateTexture(nil, "OVERLAY", nil, 3)
    restIcon:SetSize(24, 24)
    restIcon:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
    restIcon:SetTexCoord(0, 0.5, 0, 0.5)
    restIcon:Hide()

    leaderIcon = topLayer:CreateTexture(nil, "OVERLAY", nil, 3)
    if not TryAtlas(leaderIcon, "UI-HUD-UnitFrame-Player-Group-LeaderIcon", true) then
        leaderIcon:SetSize(16, 16)
        leaderIcon:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    end
    leaderIcon:Hide()

    f:SetScript("OnEnter", function(self)
        isHovered = true
        UpdateHealth()
        UpdatePower()
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
        GameTooltip:SetUnit(ActiveUnit())
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function()
        isHovered = false
        UpdateHealth()
        UpdatePower()
        GameTooltip:Hide()
    end)

    f:SetScript("OnUpdate", function(_, elapsed)
        powerElapsed = powerElapsed + elapsed
        if powerElapsed >= POWER_POLL then
            powerElapsed = 0
            UpdatePower()
        end
    end)

    -- Pontos de Combo (orbes estilo Blizzard abaixo das barras)
    local cb = CreateFrame("Frame", nil, f)
    cb:SetFrameLevel(f:GetFrameLevel() + 6)
    cb:SetSize(1, 15)
    cb.pips = {}
    local orbPath = Azaath.media.path .. "Nameplates\\res-orbs-"
    for i = 1, 10 do
        local p = CreateFrame("StatusBar", nil, cb)
        p:SetSize(15, 15)
        p:SetMinMaxValues(i - 1, i)
        p:SetValue(0)
        local slot = p:CreateTexture(nil, "BACKGROUND", nil, 1)
        slot:SetAllPoints()
        p.slot = slot
        p.orbPath = orbPath
        p:Hide()
        cb.pips[i] = p
    end
    cb:Hide()
    f.comboBar = cb
    f.UpdateCombo = function()
        local active, cur, mx, isDruid = Azaath.GetComboPointsState()
        if not active then cb:Hide(); return end
        local sz, sp = 15, 3
        cb:SetSize(mx * sz + (mx - 1) * sp, sz)
        local bgAtlas = isDruid and "UF-DruidCP-BG-Dis" or "uf-roguecp-bg-dis"
        local fillAtlas = isDruid and "UF-DruidCP-Icon" or "uf-roguecp-icon-red"
        for i = 1, 10 do
            local p = cb.pips[i]
            if i <= mx then
                p:ClearAllPoints()
                p:SetPoint("LEFT", cb, "LEFT", (i - 1) * (sz + sp), 0)
                local tex = p:GetStatusBarTexture()
                if not (tex and TryAtlas(tex, fillAtlas, false) and TryAtlas(p.slot, bgAtlas, false)) then
                    p:SetOrientation("VERTICAL")
                    p:SetStatusBarTexture(p.orbPath .. "body.png")
                    p:SetStatusBarColor(isDruid and 1 or 0.92, isDruid and 0.45 or 0.16, isDruid and 0.14 or 0.14, 1)
                    p.slot:SetTexture(p.orbPath .. "slot.png")
                    p.slot:SetVertexColor(0.30, 0.28, 0.28, 0.90)
                else
                    p:SetOrientation("HORIZONTAL")
                    p:SetStatusBarColor(1, 1, 1, 1)
                    p.slot:SetVertexColor(1, 1, 1, 1)
                end
                p:SetValue(cur)
                p:Show()
            else
                p:Hide()
            end
        end
        cb:Show()
    end

    playerFrame = f
    return f
end

--------------------------------------------------------------------------------
-- Eventos e Ciclo de vida
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
local function TargetFrameEnabled()
    if not (Azaath.IsBlizzSkin and Azaath.IsBlizzSkin()) then return false end
    local t = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.target
    return not t or t.enabled ~= false
end

local function EnsureTargetAnchor()
    if targetAnchor then return targetAnchor end
    local f = CreateFrame("Frame", "AzaathUIBlizzTarget", Azaath.root)
    f:SetSize(BLZ_W, BLZ_H)
    f:EnableMouse(false)
    targetAnchor = f
    return f
end

local function SyncTargetFramePosition()
    if not TargetFrameEnabled() then return end
    local tf = _G.TargetFrame
    if not (tf and targetAnchor) then return end
    local bt = (Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.blizzTarget) or {}
    local sc = (bt.scale and bt.scale > 0) and bt.scale or 1
    local raw = Azaath.RawFrameCall
    if raw then
        raw(tf, "SetScale", sc)
        raw(tf, "ClearAllPoints")
        raw(tf, "SetPoint", "TOPLEFT", targetAnchor, "TOPLEFT", 0, 0)
    else
        tf:SetScale(sc)
        tf:ClearAllPoints()
        tf:SetPoint("TOPLEFT", targetAnchor, "TOPLEFT", 0, 0)
    end
end

local function InstallTargetHooks()
    if targetHooked then return end
    targetHooked = true
    local function ReapplyIfBlizz()
        if TargetFrameEnabled() then
            Azaath:RunOutOfCombat(SyncTargetFramePosition)
        end
    end
    if _G.UIParent_UpdateTopFramePositions then
        hooksecurefunc("UIParent_UpdateTopFramePositions", ReapplyIfBlizz)
    end
    local em = _G.EditModeManagerFrame
    if em then
        if em.UpdateLayoutInfo then hooksecurefunc(em, "UpdateLayoutInfo", ReapplyIfBlizz) end
        if em.ExitEditMode then hooksecurefunc(em, "ExitEditMode", ReapplyIfBlizz) end
    end
end

events:SetScript("OnEvent", function(_, event, unit)
    if event == "EDIT_MODE_LAYOUTS_UPDATED" or event == "UI_SCALE_CHANGED" then
        M:ApplyTarget()
    elseif event == "PLAYER_TARGET_CHANGED" then
        if TargetFrameEnabled() and not InCombatLockdown() and _G.TargetFrame and targetAnchor then
            local _, rel = _G.TargetFrame:GetPoint(1)
            local bt = (Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.blizzTarget) or {}
            local sc = (bt.scale and bt.scale > 0) and bt.scale or 1
            if rel ~= targetAnchor or math.abs((_G.TargetFrame:GetScale() or 1) - sc) > 0.001 then
                SyncTargetFramePosition()
            end
        end
    end
    if not (playerFrame and playerFrame:IsShown()) then return end
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        if unit == ActiveUnit() then UpdateHealth() end
    elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" or event == "UNIT_DISPLAYPOWER" then
        if unit == ActiveUnit() then UpdatePower() end
        if (unit == "player" or unit == ActiveUnit()) and playerFrame.UpdateCombo then playerFrame.UpdateCombo() end
    elseif event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" or event == "UNIT_NAME_UPDATE" then
        if unit == ActiveUnit() then UpdateIdentity() end
    elseif event == "PLAYER_LEVEL_CHANGED" or event == "PLAYER_LEVEL_UP" or event == "GROUP_ROSTER_UPDATE" or event == "PARTY_LEADER_CHANGED" then
        UpdateIdentity()
    elseif event == "PLAYER_REGEN_DISABLED" then
        inCombat = true
        UpdateStatus()
    elseif event == "PLAYER_REGEN_ENABLED" then
        inCombat = false
        UpdateStatus()
    elseif event == "PLAYER_UPDATE_RESTING" then
        UpdateStatus()
    elseif event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE" then
        if unit == "player" then UpdateVehicleUnit() end
    elseif event == "PLAYER_ENTERING_WORLD" then
        inCombat = UnitAffectingCombat("player") and true or false
        UpdateVehicleUnit()
        UpdateStatus()
        if playerFrame and playerFrame.UpdateCombo then playerFrame.UpdateCombo() end
        M:ApplyTarget()
    elseif event == "UNIT_COMBO_POINTS" or event == "PLAYER_TARGET_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" then
        if playerFrame and playerFrame.UpdateCombo then playerFrame.UpdateCombo() end
    end
end)

function M:ApplyTarget()
    if not TargetFrameEnabled() then
        if targetAnchor then targetAnchor:Hide() end
        return
    end
    InstallTargetHooks()
    local f = EnsureTargetAnchor()
    local tf = _G.TargetFrame
    local w = (tf and tf.GetWidth and tf:GetWidth()) or 0
    local h = (tf and tf.GetHeight and tf:GetHeight()) or 0
    f:SetSize(w >= 10 and w or BLZ_W, h >= 10 and h or BLZ_H)
    local bt = (Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.blizzTarget) or {}
    local sc = (bt.scale and bt.scale > 0) and bt.scale or 1
    f:SetScale(sc)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", bt.offsetX or 320, bt.offsetY or -12)
    if Azaath.ClampToScreen then Azaath.ClampToScreen(f) end
    f:Show()
    Azaath:RunOutOfCombat(SyncTargetFramePosition)
end

function M:ApplyLayout()
    if not (Azaath.IsBlizzSkin and Azaath.IsBlizzSkin()) then
        if playerFrame then
            Azaath:RunOutOfCombat(function() playerFrame:Hide() end)
        end
        if targetAnchor then targetAnchor:Hide() end
        return
    end
    self:ApplyTarget()
    local pCfg = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.player
    if pCfg and pCfg.enabled == false then
        if playerFrame then
            Azaath:RunOutOfCombat(function() playerFrame:Hide() end)
        end
        return
    end
    Azaath:RunOutOfCombat(function()
        local f = BuildFrame()
        ApplyModeGeometry()
        local bp = (Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer) or {}
        local sc = (bp.scale and bp.scale > 0) and bp.scale or 1
        f:SetScale(sc)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", bp.offsetX or 18, bp.offsetY or -12)
        if Azaath.ClampToScreen then Azaath.ClampToScreen(f) end
        f:Show()
        UpdateIdentity()
        UpdateHealth()
        UpdatePower()
        UpdateStatus()
        if f.UpdateCombo then f.UpdateCombo() end
    end)
end

function M:OnEnable()
    if not (Azaath.IsBlizzSkin and Azaath.IsBlizzSkin()) then return end
    for _, ev in ipairs({
        "UNIT_HEALTH", "UNIT_MAXHEALTH",
        "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED", "UNIT_NAME_UPDATE",
        "PLAYER_LEVEL_CHANGED", "PLAYER_LEVEL_UP",
        "GROUP_ROSTER_UPDATE", "PARTY_LEADER_CHANGED",
        "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING",
        "UNIT_ENTERED_VEHICLE", "UNIT_EXITED_VEHICLE", "PLAYER_ENTERING_WORLD",
        "PLAYER_TARGET_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED", "UI_SCALE_CHANGED",
    }) do
        Azaath.SafeRegister(events, ev)
    end
    if Azaath.RegisterComboEvents then Azaath.RegisterComboEvents(events) end
    inCombat = UnitAffectingCombat("player") and true or false
    self:ApplyLayout()
end
