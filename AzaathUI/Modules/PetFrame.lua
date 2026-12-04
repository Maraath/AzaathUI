--[[----------------------------------------------------------------------------
    AzaathUI - Modules/PetFrame.lua
    Quadro do ajudante (pet) para Caçadores, Bruxos, Cavaleiros da Morte etc.

      * Segue automaticamente a skin de quadro de personagem selecionada:
          - "modern"   : HUD Azaath Modern (HudEmpty, HudFill, PixelBorder)
          - "bdo"      : HUD Zerker / Black Desert (Diamond, HPFill/Res com
                         correnteza líquida e faíscas)
          - "blizzard" : desativado; o PetFrame original do jogo permanece
      * Ícone de felicidade do pet (GetPetHappiness) visível ao lado da barra
        do pet, com tooltip de felicidade e modificador de dano.
      * Interação segura via SecureUnitButtonTemplate + RegisterUnitWatch:
          - Clique esquerdo = selecionar pet
          - Clique direito  = menu do pet (togglemenu com visual Azaath)
          - Clique do meio  = definir foco
      * Valores secretos (combate, motor moderno): repassados apenas aos
        widgets, sem comparações nem aritmética.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("PetFrame")

local _G = _G
local ipairs, pairs, pcall, tostring, type = ipairs, pairs, pcall, tostring, type
local floor, max, min, format = math.floor, math.max, math.min, string.format
local UnitExists, UnitName, UnitLevel = UnitExists, UnitName, UnitLevel
local UnitHealth, UnitHealthMax = UnitHealth, UnitHealthMax
local UnitPower, UnitPowerMax, UnitPowerType = UnitPower, UnitPowerMax, UnitPowerType
local UnitIsDead, UnitIsGhost, UnitIsConnected = UnitIsDead, UnitIsGhost, UnitIsConnected
local GetPetHappiness = _G.GetPetHappiness

local PS = 0.58 -- escala da arte Zerker/BDO para o quadro do pet

local HAPPINESS_TEX = "Interface\\PetPaperDollFrame\\UI-PetHappiness"
local HAPPINESS_ATLAS = {
    [1] = "UI-PetMad",
    [2] = "UI-PetNeutral",
    [3] = "UI-PetHappiness",
}
local HAPPINESS_COORDS = {
    [1] = { 0.375, 0.5625, 0, 0.359375 }, -- Infeliz
    [2] = { 0.1875, 0.375, 0, 0.359375 }, -- Contente
    [3] = { 0, 0.1875, 0, 0.359375 },     -- Feliz
}

local HEALTH_FRIENDLY = { 0.34, 0.74, 0.38 }
local BDO_FRIENDLY    = { 0.36, 0.86, 0.44 }
local POWER_COLORS = {
    [0] = { 0.14, 0.36, 0.78 }, -- mana (bruxo/mago)
    [1] = { 0.94, 0.14, 0.12 }, -- raiva
    [2] = { 0.88, 0.56, 0.24 }, -- foco (caçador)
    [3] = { 0.82, 0.66, 0.24 }, -- energia (carniçal)
    [6] = { 0.10, 0.72, 0.88 }, -- poder rúnico
}
local POWER_FALLBACK = { 0.60, 0.60, 0.60 }

local BDO_POWER_TEX = { MANA = "ResBlue", RUNIC_POWER = "ResBlue", ENERGY = "ResSilver" }
local BDO_SPARK_COL = { ResGold = { 1, 0.95, 0.80 }, ResBlue = { 0.75, 0.88, 1 }, ResSilver = { 1, 1, 1 } }
local BDO_FLOW_COL  = { ResGold = { 0.95, 0.72, 0.2 }, ResBlue = { 0.45, 0.7, 1 }, ResSilver = { 0.9, 0.9, 0.85 } }

local petFrame
local activeSkin
local eventsRegistered = false
local powerPollAcc = 0

local function UFTex(n) return Azaath.media.path .. "UnitFrames\\" .. n end
local function BDOTex(n) return Azaath.media.path .. "BDO\\" .. n end
local function TargetTex(n) return Azaath.media.path .. "Target\\" .. n end

local function CurrentSkin()
    if Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then return "blizzard" end
    if Azaath.IsBDO and Azaath.IsBDO() and Azaath.BDO then return "bdo" end
    return "modern"
end

local function Short(v)
    if v >= 1e6 then return format("%.1fm", v / 1e6) end
    if v >= 1e4 then return format("%.1fk", v / 1e3) end
    return tostring(v)
end

local function CreateFS(parent, font, size, outline, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font or Azaath.media.font, size or 11, outline or "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    if justify then fs:SetJustifyH(justify) end
    return fs
end

--------------------------------------------------------------------------------
-- Ícone de felicidade (compartilhado entre as skins)
--------------------------------------------------------------------------------
local function QueryPetHappiness()
    local fn = _G.GetPetHappiness or (_G.C_PetInfo and _G.C_PetInfo.GetPetHappiness)
    if fn then
        local ok, h, dmg, loy = pcall(fn)
        if ok and h ~= nil and not Azaath.IsSecret(h) then
            return h, (not Azaath.IsSecret(dmg)) and dmg or nil, (not Azaath.IsSecret(loy)) and loy or nil
        end
    end
    return nil, nil, nil
end

local function TooltipHasDiet()
    local prefix = (_G.PET_DIET_TEMPLATE and _G.PET_DIET_TEMPLATE:match("^([^%%]+)")) or Azaath.L("Dieta:", "Diet:")
    local n = GameTooltip:NumLines() or 0
    for i = 1, n do
        local fs = _G["GameTooltipTextLeft" .. i]
        local txt = fs and fs:GetText()
        if txt and not Azaath.IsSecret(txt) and txt:find(prefix, 1, true) then
            return true
        end
    end
    return false
end

local function SetHappinessVisual(icon, h)
    local atlas = HAPPINESS_ATLAS[h]
    if atlas and icon.SetAtlas then
        local ok = pcall(icon.SetAtlas, icon, atlas, false)
        if ok and icon:GetAtlas() then
            icon:SetTexCoord(0, 1, 0, 1)
            return true
        end
    end
    local coords = HAPPINESS_COORDS[h]
    if coords then
        icon:SetTexture(HAPPINESS_TEX)
        icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        return true
    end
    return false
end

local function AddDietLine()
    if TooltipHasDiet() then return end
    local fn = (_G.C_PetInfo and _G.C_PetInfo.GetPetFoodTypes) or _G.GetPetFoodTypes
    if not fn then return end
    local ok, res = pcall(function() return { fn() } end)
    if not (ok and res) then return end
    -- C_PetInfo.GetPetFoodTypes() retorna uma tabela { "Carne", "Peixe" };
    -- a antiga GetPetFoodTypes() retornava múltiplos strings soltos.
    local src = (type(res[1]) == "table") and res[1] or res
    local clean = {}
    for _, f in ipairs(src) do
        if type(f) == "string" and not Azaath.IsSecret(f) and f ~= "" then
            clean[#clean + 1] = f
        end
    end
    if #clean == 0 then return end
    local delim = _G.PET_FOOD_DELIMIT or ", "
    local list = table.concat(clean, delim)
    local fmt = _G.PET_DIET_TEMPLATE or Azaath.L("Dieta: %s", "Diet: %s")
    local okFmt, line = pcall(format, fmt, list)
    GameTooltip:AddLine(okFmt and line or (Azaath.L("Dieta: ", "Diet: ") .. list), 1, 0.82, 0)
end

local function Happiness_OnEnter(self)
    local h, dmgPct, loyaltyRate = QueryPetHappiness()
    if not h then
        local blizzHap = _G.PetFrameHappiness
        local td = blizzHap and blizzHap.tooltipData
        if td and td.happiness then
            h, dmgPct, loyaltyRate = td.happiness, td.damagePercentage, td.loyaltyRate
        end
    end
    if not h and M.editing and not UnitExists("pet") then h, dmgPct = 3, 125 end
    if not h then return end

    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local fallback = (h == 3 and Azaath.L("Feliz", "Happy")) or (h == 2 and Azaath.L("Contente", "Content")) or Azaath.L("Infeliz", "Unhappy")
    local title = _G["PET_HAPPINESS" .. h] or fallback
    GameTooltip:SetText(title, 1, 1, 1)
    if dmgPct and not Azaath.IsSecret(dmgPct) then
        local fmt = _G.PET_DAMAGE_PERCENTAGE or Azaath.L("Dano: %d%%", "Damage: %d%%")
        local ok, line = pcall(format, fmt, dmgPct)
        GameTooltip:AddLine(ok and line or format(Azaath.L("Dano: %d%%", "Damage: %d%%"), dmgPct), 1, 0.82, 0)
    end
    if loyaltyRate and not Azaath.IsSecret(loyaltyRate) and loyaltyRate ~= 0 then
        local ltxt = loyaltyRate > 0 and (_G.GAINING_LOYALTY or Azaath.L("Ganhando lealdade", "Gaining loyalty"))
            or (_G.LOSING_LOYALTY or Azaath.L("Perdendo lealdade", "Losing loyalty"))
        GameTooltip:AddLine(ltxt, 1, 0.82, 0)
    end
    AddDietLine()
    GameTooltip:Show()
end

local function Happiness_OnLeave()
    GameTooltip:Hide()
end

local function CreateHappinessWidget(parent, size, style)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(size, size)
    box:SetFrameLevel(parent:GetFrameLevel() + 10)
    box:EnableMouse(true)
    box:SetScript("OnEnter", Happiness_OnEnter)
    box:SetScript("OnLeave", Happiness_OnLeave)

    if style == "bdo" then
        local bg = box:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(Azaath.media.blank)
        bg:SetVertexColor(0.06, 0.06, 0.08, 0.90)
        bg:SetAllPoints(box)
        if Azaath.PixelBorder then
            Azaath.PixelBorder(box, box, { 0.34, 0.32, 0.28, 0.9 })
        end
    elseif style == "blizzard" then
        -- Na skin Blizzard usa o atlas nativo (24x23 já traz a moldura dourada)
        box:SetSize(24, 23)
    else
        local bg = box:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(UFTex("HudEmpty"))
        bg:SetAllPoints(box)
        if Azaath.PixelBorder then
            local H = Azaath.HUD
            Azaath.PixelBorder(box, box, H and H.BORDER or { 0.28, 0.30, 0.34, 1 })
        end
    end

    local pad = (style == "blizzard") and 0 or 2
    local icon = box:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", box, "TOPLEFT", pad, -pad)
    icon:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -pad, pad)
    SetHappinessVisual(icon, 3)
    box.icon = icon
    box:Hide()
    return box
end

local function UpdateHappiness(s)
    if not s or not s.happiness then return end
    local h = QueryPetHappiness()
    if not h then
        local blizzHap = _G.PetFrameHappiness
        local td = blizzHap and blizzHap.tooltipData
        if td and td.happiness then h = td.happiness end
    end
    if not h and M.editing and not UnitExists("pet") then
        h = 3
    end
    if h and SetHappinessVisual(s.happiness.icon, h) then
        s.happiness:Show()
        return
    end
    local blizzHap = _G.PetFrameHappiness
    if UnitExists("pet") and blizzHap and blizzHap.IsShown and blizzHap:IsShown() then
        local tex = _G.PetFrameHappinessTexture or blizzHap.Texture
        if tex and tex.GetAtlas then
            local ok, atlas = pcall(tex.GetAtlas, tex)
            if ok and atlas and s.happiness.icon.SetAtlas then
                pcall(s.happiness.icon.SetAtlas, s.happiness.icon, atlas, false)
                s.happiness:Show()
                return
            end
        end
        if tex and tex.GetTexCoord then
            local ok, l, r, t, b = pcall(tex.GetTexCoord, tex)
            if ok and l and r and t and b then
                s.happiness.icon:SetTexture(HAPPINESS_TEX)
                s.happiness.icon:SetTexCoord(l, r, t, b)
                s.happiness:Show()
                return
            end
        end
        SetHappinessVisual(s.happiness.icon, 3)
        s.happiness:Show()
        return
    end
    s.happiness:Hide()
end

--------------------------------------------------------------------------------
-- Clarão de dano (funciona também com valores secretos)
--------------------------------------------------------------------------------
local function TriggerFlash(trail, bar, state, prevVal, curVal, maxVal, instant)
    if not trail then return end
    trail:SetMinMaxValues(0, maxVal)
    if instant or not state.has then
        if trail.azAG then trail.azAG:Stop() end
        state.active = false
        trail:SetValue(curVal)
        trail:SetAlpha(0)
        state.last, state.has = curVal, true
        return
    end

    local shouldFlash = false
    if Azaath.AnySecret(curVal, maxVal, state.last) then
        shouldFlash = not state.active
    elseif prevVal and curVal < prevVal then
        shouldFlash = true
    elseif curVal >= (state.last or curVal) then
        if trail.azAG then trail.azAG:Stop() end
        state.active = false
        trail:SetValue(curVal)
        trail:SetAlpha(0)
        state.last, state.has = curVal, true
        return
    end

    if shouldFlash then
        if not trail.azAG then
            local ag = trail:CreateAnimationGroup()
            local fade = ag:CreateAnimation("Alpha")
            fade:SetFromAlpha(0.90)
            fade:SetToAlpha(0)
            fade:SetStartDelay(0.18)
            fade:SetDuration(0.42)
            if ag.SetToFinalAlpha then ag:SetToFinalAlpha(true) end
            ag:SetScript("OnFinished", function()
                trail:SetAlpha(0)
                trail:SetValue(bar:GetValue())
                state.active = false
            end)
            trail.azAG = ag
        end
        trail:SetValue(state.last or curVal)
        trail:SetAlpha(0.90)
        state.active = true
        trail.azAG:Stop()
        trail.azAG:Play()
    end
    state.last, state.has = curVal, true
end

--------------------------------------------------------------------------------
-- Skin 1: Modern (Azaath Modern HUD)
--------------------------------------------------------------------------------
local function BuildModern(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetAllPoints(parent)
    s.skin = "modern"
    s.trailSt = { active = false, has = false, last = nil }

    local bars = CreateFrame("Frame", nil, s)
    bars:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 0, 0)
    bars:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 0, 0)
    s.bars = bars

    local pBg = bars:CreateTexture(nil, "BACKGROUND")
    pBg:SetTexture(UFTex("HudEmpty"))
    local power = CreateFrame("StatusBar", nil, bars)
    power:SetStatusBarTexture(UFTex("HudFill"))
    power:SetMinMaxValues(0, 1)
    power:SetValue(1)
    power:SetFrameLevel(bars:GetFrameLevel() + 2)
    pBg:SetAllPoints(power)
    s.power, s.powerBg = power, pBg

    local hBg = bars:CreateTexture(nil, "BACKGROUND")
    hBg:SetTexture(UFTex("HudEmpty"))
    local trail = CreateFrame("StatusBar", nil, bars)
    trail:SetStatusBarTexture(TargetTex("Flash"))
    trail:SetStatusBarColor(1, 1, 1)
    trail:SetAlpha(0)
    trail:SetMinMaxValues(0, 1)
    trail:SetValue(1)
    trail:SetFrameLevel(bars:GetFrameLevel() + 1)

    local health = CreateFrame("StatusBar", nil, bars)
    health:SetStatusBarTexture(UFTex("HudFill"))
    health:SetStatusBarColor(HEALTH_FRIENDLY[1], HEALTH_FRIENDLY[2], HEALTH_FRIENDLY[3])
    health:SetMinMaxValues(0, 1)
    health:SetValue(1)
    health:SetFrameLevel(bars:GetFrameLevel() + 2)
    hBg:SetAllPoints(health)
    trail:SetAllPoints(health)
    s.health, s.healthTrail, s.healthBg = health, trail, hBg

    local overlay = CreateFrame("Frame", nil, bars)
    overlay:SetAllPoints(bars)
    overlay:SetFrameLevel(bars:GetFrameLevel() + 5)
    local H = Azaath.HUD or {}
    if Azaath.PixelBorder then
        Azaath.PixelBorder(overlay, health, H.BORDER or { 0.28, 0.30, 0.34, 1 })
        s.powerBorder = Azaath.PixelBorder(overlay, power, H.OUTLINE or { 0.16, 0.17, 0.20, 0.95 })
    end

    s.healthText = CreateFS(overlay, Azaath.media.fontBold, 10, "", "CENTER")
    s.healthText:SetPoint("CENTER", health, "CENTER", 0, 0)
    s.healthText:SetTextColor(0.96, 0.96, 0.96)

    s.nameText = CreateFS(s, Azaath.media.fontBold, 12, "OUTLINE", "LEFT")
    s.nameText:SetPoint("BOTTOMLEFT", bars, "TOPLEFT", 1, 3)
    s.nameText:SetPoint("BOTTOMRIGHT", bars, "TOPRIGHT", -28, 3)
    s.nameText:SetWordWrap(false)
    s.nameText:SetTextColor(0.93, 0.90, 0.83)

    s.levelText = CreateFS(s, Azaath.media.fontBold, 10, "OUTLINE", "RIGHT")
    s.levelText:SetPoint("BOTTOMRIGHT", bars, "TOPRIGHT", -1, 3)
    s.levelText:SetTextColor(0.79, 0.66, 0.42)

    -- Felicidade ao lado direito do quadro do pet (como no quadro oficial)
    s.happiness = CreateHappinessWidget(s, 20, "modern")
    s.happiness:SetPoint("LEFT", s, "RIGHT", 4, 0)
    s:Hide()
    return s
end

--------------------------------------------------------------------------------
-- Skin 1b: Blizzard (fiel ao PetFrame oficial c60 da Blizzard)
--------------------------------------------------------------------------------
local BLZ_PET_W, BLZ_PET_H = 120, 49

local function FindBlizzPetAtlas(frameTex)
    local pf = _G.PetFrame
    local src = (pf and pf.PetFrameContainer and pf.PetFrameContainer.FrameTexture) or _G.PetFrameTexture
    if src and src.GetAtlas then
        local ok, atlas = pcall(src.GetAtlas, src)
        if ok and atlas and frameTex.SetAtlas and pcall(frameTex.SetAtlas, frameTex, atlas, true) and frameTex:GetAtlas() then
            return true
        end
    end
    for _, atlas in ipairs({
        "UI-HUD-UnitFrame-TargetofTarget-PortraitOn",
        "UI-HUD-UnitFrame-Target-MinusMob-PortraitOn",
        "UI-HUD-UnitFrame-Target-Pet-PortraitOn",
        "UI-HUD-UnitFrame-Pet-PortraitOn",
    }) do
        if frameTex.SetAtlas and pcall(frameTex.SetAtlas, frameTex, atlas, true) and frameTex:GetAtlas() then
            return true
        end
    end
    return false
end

local function BuildBlizzard(parent)
    local s = CreateFrame("Frame", nil, parent)
    s:SetAllPoints(parent)
    s.skin = "blizzard"
    s.trailSt = { active = false, has = false, last = nil }

    local portBg = s:CreateTexture(nil, "BACKGROUND", nil, 0)
    portBg:SetSize(33, 33)
    portBg:SetPoint("TOPLEFT", s, "TOPLEFT", 6, -8)
    portBg:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
    portBg:SetVertexColor(0.03, 0.03, 0.04, 0.94)

    local port = s:CreateTexture(nil, "BACKGROUND", nil, 1)
    port:SetSize(33, 33)
    port:SetPoint("TOPLEFT", s, "TOPLEFT", 6, -8)
    if s.CreateMaskTexture and port.AddMaskTexture then
        local mask = s:CreateMaskTexture()
        mask:SetPoint("CENTER", port, "CENTER", 0, 0)
        mask:SetSize(33, 33)
        if not (mask.SetAtlas and pcall(mask.SetAtlas, mask, "UI-HUD-UnitFrame-Player-Portrait-Mask", false) and mask:GetAtlas()) then
            mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        end
        port:AddMaskTexture(mask)
    end
    s.portrait = port

    local frameArt = CreateFrame("Frame", nil, s)
    frameArt:SetAllPoints(s)
    frameArt:SetFrameLevel(s:GetFrameLevel() + 1)
    local frameTex = frameArt:CreateTexture(nil, "ARTWORK")
    frameTex:SetPoint("CENTER", s, "CENTER", 0, 0)
    if not FindBlizzPetAtlas(frameTex) then
        frameTex:SetSize(BLZ_PET_W, BLZ_PET_H)
        frameTex:SetTexture("Interface\\TargetingFrame\\UI-SmallTargetingFrame")
        frameTex:SetTexCoord(0, 0.9375, 0, 0.765625)
    end

    local blizzTex = "Interface\\TargetingFrame\\UI-StatusBar"
    local bars = CreateFrame("Frame", nil, s)
    bars:SetPoint("TOPLEFT", s, "TOPLEFT", 44, -20)
    bars:SetSize(70, 20)
    bars:SetFrameLevel(s:GetFrameLevel() + 2)
    s.bars = bars

    local trail = CreateFrame("StatusBar", nil, bars)
    trail:SetStatusBarTexture(blizzTex)
    trail:SetStatusBarColor(1, 1, 1)
    trail:SetAlpha(0)
    trail:SetMinMaxValues(0, 1)
    trail:SetValue(1)
    trail:SetPoint("TOPLEFT", bars, "TOPLEFT", 0, 0)
    trail:SetSize(70, 11)
    trail:SetFrameLevel(bars:GetFrameLevel() + 1)

    local health = CreateFrame("StatusBar", nil, bars)
    health:SetPoint("TOPLEFT", bars, "TOPLEFT", 0, 0)
    health:SetSize(70, 11)
    health:SetFrameLevel(bars:GetFrameLevel() + 2)
    local hTex = health:GetStatusBarTexture()
    if not (hTex and hTex.SetAtlas and pcall(hTex.SetAtlas, hTex, "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health") and hTex:GetAtlas()) then
        health:SetStatusBarTexture(blizzTex)
        health:SetStatusBarColor(0.18, 0.78, 0.16)
    else
        health:SetStatusBarColor(1, 1, 1, 1)
    end
    health:SetMinMaxValues(0, 1)
    health:SetValue(1)
    s.health, s.healthTrail = health, trail

    local power = CreateFrame("StatusBar", nil, bars)
    power:SetPoint("TOPLEFT", bars, "TOPLEFT", 0, -13)
    power:SetSize(70, 7)
    power:SetFrameLevel(bars:GetFrameLevel() + 2)
    power:SetStatusBarTexture(blizzTex)
    power:SetMinMaxValues(0, 1)
    power:SetValue(1)
    s.power = power

    local overlay = CreateFrame("Frame", nil, s)
    overlay:SetAllPoints(s)
    overlay:SetFrameLevel(s:GetFrameLevel() + 6)

    s.healthText = CreateFS(overlay, Azaath.media.fontBold, 9, "OUTLINE", "CENTER")
    s.healthText:SetPoint("CENTER", health, "CENTER", 0, 0)
    s.healthText:SetTextColor(1, 1, 1)

    s.nameText = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    s.nameText:SetJustifyH("LEFT")
    s.nameText:SetPoint("TOPLEFT", s, "TOPLEFT", 44, -7)
    s.nameText:SetSize(70, 12)
    s.nameText:SetWordWrap(false)
    s.nameText:SetTextColor(1, 0.82, 0)

    s.happiness = CreateHappinessWidget(overlay, 24, "blizzard")
    s.happiness:SetPoint("LEFT", s, "RIGHT", 0, -4)
    s:Hide()
    return s
end

--------------------------------------------------------------------------------
-- Skin 2: Zerker / Black Desert (Media/BDO)
--------------------------------------------------------------------------------
local function BDOPlace(region, x, y, w, h, parent)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then region:SetSize(w, h) end
end

local function AddBDOFlow(bar, box, maskName, tint, flowList)
    if not (bar.CreateMaskTexture and bar.SetClipsChildren) then return nil end
    local B = Azaath.BDO
    local clip = CreateFrame("Frame", nil, bar)
    clip:SetPoint("TOPLEFT", bar, "TOPLEFT")
    clip:SetPoint("BOTTOMRIGHT", bar:GetStatusBarTexture(), "BOTTOMRIGHT")
    clip:SetFrameLevel(bar:GetFrameLevel() + 1)
    if not pcall(clip.SetClipsChildren, clip, true) then clip:Hide(); return nil end
    local mask = clip:CreateMaskTexture()
    mask:SetTexture(BDOTex(maskName), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(bar)
    local set = { clip = clip, layers = {} }
    for i, f in ipairs(B.flow) do
        local t = clip:CreateTexture(nil, "ARTWORK", nil, i)
        t:SetTexture(BDOTex("Flow"), "REPEAT", "REPEAT")
        t:SetAllPoints(bar)
        t:SetBlendMode("ADD")
        t:AddMaskTexture(mask)
        t:SetVertexColor(tint[1], tint[2], tint[3])
        t:SetAlpha(f.alpha)
        t.cfg, t.span = f, box.w / f.tile
        set.layers[i] = t
        flowList[#flowList + 1] = t
    end
    return set
end

local function AddBDOSparks(bar, box, count, r, g, b, sparkList)
    local clip = CreateFrame("Frame", nil, bar)
    clip:SetAllPoints(bar)
    clip:SetFrameLevel(bar:GetFrameLevel() + 2)
    local clips = clip.SetClipsChildren and pcall(clip.SetClipsChildren, clip, true)
    local set = { bar = bar, box = box, clip = clip, clips = clips, list = {} }
    local fill = bar:GetStatusBarTexture()
    for i = 1, count do
        local sp = clip:CreateTexture(nil, "OVERLAY")
        sp:SetTexture(BDOTex("Spark"))
        sp:SetBlendMode("ADD")
        sp:SetVertexColor(r, g, b)
        sp:SetAlpha(0)
        sp.fill = fill
        sp.t, sp.life = math.random() * 1.2, 0
        set.list[i] = sp
    end
    sparkList[#sparkList + 1] = set
    return set
end

local function RespawnSpark(set, sp)
    local box = set.box
    local frac = 1
    if not set.clips then
        local v = set.bar:GetValue()
        local _, hi = set.bar:GetMinMaxValues()
        if not Azaath.AnySecret(v, hi) and hi and hi > 0 then
            frac = max(0, min(1, v / hi))
        end
    end
    sp.life = 0.55 + math.random() * 0.75
    sp.t = 0
    sp.peak = 0.55 + math.random() * 0.45
    sp.size = 3 + math.random() * 4.5
    sp.vx = 2.5 + math.random() * 7
    local drift = sp.vx * sp.life
    sp.d = drift + math.random() * max(0, box.w * frac - drift)
    sp.dy = (math.random() - 0.5) * box.h * 0.55
    sp:SetSize(sp.size, sp.size)
end

local function BuildBDO(parent)
    local B = Azaath.BDO
    local s = CreateFrame("Frame", nil, parent)
    s:SetAllPoints(parent)
    s.skin = "bdo"
    s.trailSt = { active = false, has = false, last = nil }
    s.flowLayers = {}
    s.sparkSets = {}
    s.flowClock = 0

    local function Scaled(box)
        return { x = box.x * PS, y = box.y * PS, w = box.w * PS, h = box.h * PS }
    end
    local function NewBar(box, tex, lvl)
        local b = CreateFrame("StatusBar", nil, s)
        BDOPlace(b, box.x, box.y, box.w, box.h, s)
        b:SetStatusBarTexture(BDOTex(tex))
        b:SetMinMaxValues(0, 1)
        b:SetValue(1)
        b:SetFrameLevel(s:GetFrameLevel() + lvl)
        return b
    end

    local d = B.diamond
    local diamond = s:CreateTexture(nil, "ARTWORK", nil, 1)
    diamond:SetTexture(BDOTex("Diamond"))
    BDOPlace(diamond, 0, 0, d.size * PS, d.size * PS, s)

    local hb = Scaled(B.hp)
    local hpBg = s:CreateTexture(nil, "BACKGROUND", nil, 1)
    hpBg:SetTexture(BDOTex("HPBg"))
    BDOPlace(hpBg, hb.x, hb.y, hb.w, hb.h, s)
    local hpTrail = NewBar(hb, "HPFill", 2)
    hpTrail:GetStatusBarTexture():SetVertexColor(1, 0.92, 0.85)
    hpTrail:GetStatusBarTexture():SetBlendMode("ADD")
    hpTrail:SetAlpha(0)
    local hp = NewBar(hb, "HPFill", 3)
    local hpFill = hp:GetStatusBarTexture()
    hpFill:SetDesaturated(true)
    hpFill:SetVertexColor(BDO_FRIENDLY[1], BDO_FRIENDLY[2], BDO_FRIENDLY[3])
    hp.flow = AddBDOFlow(hp, hb, "HPMask", BDO_FRIENDLY, s.flowLayers)
    hp.sparks = AddBDOSparks(hp, hb, 10, 0.68, 0.93, 0.72, s.sparkSets)
    s.health, s.healthTrail = hp, hpTrail

    local rb = Scaled(B.res)
    local resBg = s:CreateTexture(nil, "BACKGROUND", nil, 1)
    resBg:SetTexture(BDOTex("ResBg"))
    BDOPlace(resBg, rb.x, rb.y, rb.w, rb.h, s)
    local res = NewBar(rb, "ResGold", 3)
    res.flow = AddBDOFlow(res, rb, "ResMask", BDO_FLOW_COL.ResGold, s.flowLayers)
    res.sparks = AddBDOSparks(res, rb, 6, 1, 0.95, 0.80, s.sparkSets)
    s.power, s.powerBg = res, resBg

    local top = CreateFrame("Frame", nil, s)
    top:SetAllPoints(s)
    top:SetFrameLevel(s:GetFrameLevel() + 8)
    local fontBDO = Azaath.media.fontBDO or Azaath.media.font
    s.levelText = CreateFS(top, Azaath.media.fontBDOB or fontBDO, B.fonts.level * PS, "", "CENTER")
    s.levelText:SetPoint("CENTER", s, "TOPLEFT", d.size * PS / 2, -d.size * PS / 2)
    s.levelText:SetTextColor(0.95, 0.94, 0.93)

    s.healthText = CreateFS(top, fontBDO, max(9, B.fonts.bar * PS * 1.15), "", "CENTER")
    s.healthText:SetPoint("CENTER", s, "TOPLEFT", B.hpText[1] * PS, -B.hpText[2] * PS)
    s.healthText:SetTextColor(0.95, 0.94, 0.93)

    s.nameText = CreateFS(top, fontBDO, 12, "", "LEFT")
    s.nameText:SetPoint("BOTTOMLEFT", s, "TOPLEFT", hb.x + 8, -hb.y + 2)
    s.nameText:SetWidth(hb.w - 16)
    s.nameText:SetWordWrap(false)
    s.nameText:SetTextColor(0.95, 0.92, 0.82)

    s.happiness = CreateHappinessWidget(top, 20, "bdo")
    s.happiness:SetPoint("LEFT", s, "RIGHT", 4, 6)

    s:SetScript("OnUpdate", function(self, elapsed)
        for _, set in ipairs(self.sparkSets) do
            if set.bar:IsVisible() then
                for _, sp in ipairs(set.list) do
                    sp.t = sp.t + elapsed
                    if sp.t >= sp.life then RespawnSpark(set, sp) end
                    local p = sp.t / sp.life
                    local a = math.sin(p * math.pi)
                    sp:SetAlpha(a * a * (sp.peak or 0))
                    sp:ClearAllPoints()
                    sp:SetPoint("CENTER", sp.fill, "RIGHT", -(sp.d or 0) + (sp.vx or 0) * sp.t, sp.dy or 0)
                end
            end
        end
        self.flowClock = self.flowClock + elapsed
        for _, t in ipairs(self.flowLayers) do
            local f = t.cfg
            local u = (self.flowClock * f.speed) % 1
            local v = 0.08 * math.sin(self.flowClock * 0.6 + f.tile)
            t:SetTexCoord(u, u + t.span, v, v + f.vScale)
        end
    end)

    s:Hide()
    return s
end

--------------------------------------------------------------------------------
-- Atualizações
--------------------------------------------------------------------------------
local function ActiveSkinFrame()
    if not (petFrame and petFrame.skins) then return nil end
    return petFrame.skins[activeSkin]
end

local function UpdateHealth(instant)
    local s = ActiveSkinFrame()
    if not s then return end
    if M.editing and not UnitExists("pet") then return end
    local cur, maxV = UnitHealth("pet"), UnitHealthMax("pet")
    s.health:SetMinMaxValues(0, maxV)
    s.health:SetValue(cur)
    TriggerFlash(s.healthTrail, s.health, s.trailSt, s.lastHealth, cur, maxV, instant)
    if not Azaath.IsSecret(cur) then s.lastHealth = cur else s.lastHealth = nil end

    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("pet") then
        s.healthText:SetText(Azaath.L("Morto", "Dead"))
    elseif not UnitIsConnected("pet") then
        s.healthText:SetText("Offline")
    elseif Azaath.AnySecret(cur, maxV) then
        if not pcall(s.healthText.SetFormattedText, s.healthText, "%s / %s", cur, maxV) then
            s.healthText:SetText(cur)
        end
    else
        s.healthText:SetText(format("%s / %s", Short(cur), Short(maxV)))
    end

    if Azaath.UpdateHealPrediction then
        Azaath.UpdateHealPrediction(s.health, "pet")
    end
end

local function UpdatePower()
    local s = ActiveSkinFrame()
    if not s or not s.power then return end
    if M.editing and not UnitExists("pet") then return end

    local cfg = M.db
    local ph = (s.skin == "bdo") and 1 or (cfg and cfg.powerHeight or 5)
    local cur, maxV = UnitPower("pet"), UnitPowerMax("pet")
    local secretMax = Azaath.IsSecret(maxV)

    if ph <= 0 or (not secretMax and (maxV <= 0 or not UnitIsConnected("pet"))) then
        s.power:Hide()
        if s.powerBg then s.powerBg:Hide() end
        if s.powerBorder then
            for _, l in ipairs(s.powerBorder) do l:Hide() end
        end
        petFrame.lastPower = nil
        return
    end

    s.power:Show()
    if s.powerBg then s.powerBg:Show() end
    if s.powerBorder then
        for _, l in ipairs(s.powerBorder) do l:Show() end
    end

    local ok, ptype, token = pcall(UnitPowerType, "pet")
    if not ok or Azaath.IsSecret(ptype) then ptype = nil end
    if not ok or Azaath.IsSecret(token) then token = nil end

    if s.skin == "bdo" then
        local texName = BDO_POWER_TEX[token or ""] or "ResGold"
        if s.resTex ~= texName then
            s.resTex = texName
            s.power:SetStatusBarTexture(BDOTex(texName))
            local spc = BDO_SPARK_COL[texName]
            for _, sp in ipairs(s.power.sparks.list) do
                sp:SetVertexColor(spc[1], spc[2], spc[3])
                sp.fill = s.power:GetStatusBarTexture()
            end
            if s.power.flow then
                local fc = BDO_FLOW_COL[texName]
                s.power.flow.clip:SetPoint("BOTTOMRIGHT", s.power:GetStatusBarTexture(), "BOTTOMRIGHT")
                for _, t in ipairs(s.power.flow.layers) do t:SetVertexColor(fc[1], fc[2], fc[3]) end
            end
        end
    else
        local col = POWER_COLORS[ptype] or POWER_FALLBACK
        s.power:SetStatusBarColor(col[1], col[2], col[3])
    end

    s.power:SetMinMaxValues(0, maxV)
    s.power:SetValue(cur)
    petFrame.lastPower = not Azaath.IsSecret(cur) and cur or nil
end

local function UpdateInfo()
    local s = ActiveSkinFrame()
    if not s or not UnitExists("pet") then return end
    if s.portrait and _G.SetPortraitTexture then
        pcall(_G.SetPortraitTexture, s.portrait, "pet")
    end
    local ok, name = pcall(UnitName, "pet")
    if ok then pcall(s.nameText.SetText, s.nameText, name or "") end

    local lvl = UnitLevel("pet")
    if s.levelText then
        if Azaath.IsSecret(lvl) then
            pcall(s.levelText.SetFormattedText, s.levelText, "%s", lvl)
        elseif lvl and lvl > 0 then
            s.levelText:SetText(s.skin == "bdo" and tostring(lvl) or (Azaath.L("Nv. ", "Lv. ") .. lvl))
        else
            s.levelText:SetText("")
        end
    end
    UpdateHappiness(s)
end

local function ShowPreview()
    local s = ActiveSkinFrame()
    if not s then return end
    if s.portrait and _G.SetPortraitTexture then
        pcall(_G.SetPortraitTexture, s.portrait, "player")
    end
    s.nameText:SetText(Azaath.L("Ajudante", "Pet"))
    if s.levelText then
        s.levelText:SetText(s.skin == "bdo" and "80" or Azaath.L("Nv. 80", "Lv. 80"))
    end
    s.health:SetMinMaxValues(0, 100)
    s.health:SetValue(85)
    if s.healthTrail then s.healthTrail:SetAlpha(0) end
    s.healthText:SetText(s.skin == "bdo" and "8,500 / 10,000" or "8.5k / 10.0k")
    if s.power then
        local ph = (s.skin == "bdo") and 1 or (M.db and M.db.powerHeight or 5)
        if ph > 0 then
            s.power:Show()
            if s.powerBg then s.powerBg:Show() end
            if s.powerBorder then for _, l in ipairs(s.powerBorder) do l:Show() end end
            if s.skin ~= "bdo" then
                s.power:SetStatusBarColor(POWER_COLORS[2][1], POWER_COLORS[2][2], POWER_COLORS[2][3])
            end
            s.power:SetMinMaxValues(0, 100)
            s.power:SetValue(75)
        else
            s.power:Hide()
            if s.powerBg then s.powerBg:Hide() end
            if s.powerBorder then for _, l in ipairs(s.powerBorder) do l:Hide() end end
        end
    end
    UpdateHappiness(s)
end

local function Refresh(instant)
    if not petFrame then return end
    if M.editing and not UnitExists("pet") then
        ShowPreview()
        return
    end
    if not UnitExists("pet") then return end
    UpdateInfo()
    UpdateHealth(instant)
    UpdatePower()
end

--------------------------------------------------------------------------------
-- Construção e layout
--------------------------------------------------------------------------------
local function EnsureSkin(skinName)
    if not petFrame then return nil end
    petFrame.skins = petFrame.skins or {}
    if not petFrame.skins[skinName] then
        if skinName == "bdo" then
            petFrame.skins[skinName] = BuildBDO(petFrame)
        elseif skinName == "blizzard" then
            petFrame.skins[skinName] = BuildBlizzard(petFrame)
        else
            petFrame.skins[skinName] = BuildModern(petFrame)
        end
    end
    for k, sf in pairs(petFrame.skins) do
        sf:SetShown(k == skinName)
    end
    activeSkin = skinName
    return petFrame.skins[skinName]
end

local function BuildPetFrame()
    if petFrame then return petFrame end
    local f = CreateFrame("Button", "AzaathUIPet", Azaath.root, "SecureUnitButtonTemplate")
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(2)
    f:RegisterForClicks("AnyUp")
    f:SetAttribute("unit", "pet")
    f:SetAttribute("*type1", "target")
    if Azaath.IS_MODERN then
        f:SetAttribute("*type2", "togglemenu")
        if Azaath.RegisterAzMenuOwner then Azaath.RegisterAzMenuOwner(f) end
    else
        f:SetAttribute("*type2", "menu")
        f.menu = function()
            if _G.PetFrameDropDown then
                ToggleDropDownMenu(1, nil, _G.PetFrameDropDown, "cursor")
            end
        end
    end
    f:SetAttribute("*type3", "focus")
    f:SetScript("OnEnter", function(self)
        if UnitExists("pet") then
            GameTooltip_SetDefaultAnchor(GameTooltip, self)
            GameTooltip:SetUnit("pet")
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:HookScript("OnShow", function() Refresh(true) end)
    f:SetScript("OnUpdate", function(_, elapsed)
        powerPollAcc = powerPollAcc + elapsed
        if powerPollAcc < 0.1 then return end
        powerPollAcc = 0
        if not UnitExists("pet") then return end
        local cur = UnitPower("pet")
        if Azaath.IsSecret(cur) or petFrame.lastPower == nil or cur ~= petFrame.lastPower then
            UpdatePower()
        end
        UpdateHappiness(ActiveSkinFrame())
    end)
    f:Hide()
    petFrame = f
    return f
end

local function LayoutSkinGeometry(s, cfg)
    if s.skin == "bdo" then
        local B = Azaath.BDO
        petFrame:SetSize(B.hud.w * PS, B.hud.h * PS)
        return
    elseif s.skin == "blizzard" then
        petFrame:SetSize(BLZ_PET_W, BLZ_PET_H)
        return
    end
    local w = max(120, cfg.width or 180)
    local hh = max(6, cfg.healthHeight or 14)
    local ph = max(0, cfg.powerHeight or 5)
    local pad = 0
    local nameRow = 16
    local barGap = ph > 0 and 1 or 0
    local barsH = hh + (ph > 0 and (ph + barGap) or 0)

    petFrame:SetSize(w + pad * 2, nameRow + barsH + pad * 2)
    s.bars:SetHeight(barsH)

    s.health:ClearAllPoints()
    s.power:ClearAllPoints()
    if ph > 0 then
        s.power:SetHeight(ph)
        s.power:SetPoint("TOPLEFT", s.bars, "TOPLEFT", 0, 0)
        s.power:SetPoint("TOPRIGHT", s.bars, "TOPRIGHT", 0, 0)
        s.health:SetHeight(hh)
        s.health:SetPoint("BOTTOMLEFT", s.bars, "BOTTOMLEFT", 0, 0)
        s.health:SetPoint("BOTTOMRIGHT", s.bars, "BOTTOMRIGHT", 0, 0)
    else
        s.health:SetHeight(hh)
        s.health:SetPoint("TOPLEFT", s.bars, "TOPLEFT", 0, 0)
        s.health:SetPoint("BOTTOMRIGHT", s.bars, "BOTTOMRIGHT", 0, 0)
    end
    if s.healthText then
        s.healthText:SetFont(Azaath.media.fontBold, max(8, cfg.healthFont or 10), "")
    end
end

--------------------------------------------------------------------------------
-- Eventos e ciclo de vida
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1)
    if not (petFrame and Azaath.PetFrameOn and Azaath.PetFrameOn()) then return end
    if event == "UNIT_PET" then
        if arg1 == "player" then Refresh(true) end
    elseif event == "UNIT_HAPPINESS" then
        if not arg1 or arg1 == "pet" then UpdateHappiness(ActiveSkinFrame()) end
    elseif event == "PET_UI_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        Refresh(true)
    elseif arg1 == "pet" then
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_HEALTH_FREQUENT" then
            UpdateHealth(event == "UNIT_MAXHEALTH")
        elseif event == "UNIT_HEAL_PREDICTION" then
            local s = ActiveSkinFrame()
            if s and Azaath.UpdateHealPrediction then Azaath.UpdateHealPrediction(s.health, "pet") end
        elseif event == "UNIT_POWER_UPDATE" or event == "UNIT_POWER_FREQUENT" or event == "UNIT_MAXPOWER"
            or event == "UNIT_DISPLAYPOWER" or event == "UNIT_MANA" or event == "UNIT_MAXMANA"
            or event == "UNIT_FOCUS" or event == "UNIT_MAXFOCUS" or event == "UNIT_ENERGY"
            or event == "UNIT_MAXENERGY" or event == "UNIT_RAGE" or event == "UNIT_MAXRAGE" then
            UpdatePower()
        elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_LEVEL"
            or event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" then
            UpdateInfo()
        elseif event == "UNIT_FLAGS" or event == "UNIT_CONNECTION" then
            UpdateHealth(true)
            UpdateInfo()
        end
    end
end)

local PET_EVENTS = {
    "UNIT_PET", "UNIT_HAPPINESS", "PET_UI_UPDATE", "PLAYER_ENTERING_WORLD",
    "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEALTH_FREQUENT", "UNIT_HEAL_PREDICTION",
    "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
    "UNIT_MANA", "UNIT_MAXMANA", "UNIT_FOCUS", "UNIT_MAXFOCUS",
    "UNIT_ENERGY", "UNIT_MAXENERGY", "UNIT_RAGE", "UNIT_MAXRAGE",
    "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FLAGS", "UNIT_CONNECTION",
    "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED",
}

local function EnsureEvents()
    if eventsRegistered then return end
    eventsRegistered = true
    for _, ev in ipairs(PET_EVENTS) do
        Azaath.SafeRegister(events, ev)
    end
end

function M:ApplyLayout()
    local db = (Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.pet) or self.db
    self.db = db
    if not db then return end

    Azaath:RunOutOfCombat(function()
        if not Azaath.PetFrameOn() then
            if petFrame then
                if petFrame._azWatched then
                    UnregisterUnitWatch(petFrame)
                    petFrame._azWatched = false
                end
                petFrame:Hide()
            end
            return
        end

        BuildPetFrame()
        EnsureEvents()

        local skinName = CurrentSkin()
        local s = EnsureSkin(skinName)
        LayoutSkinGeometry(s, db)

        petFrame:SetScale((db.scale and db.scale > 0) and db.scale or 1)
        petFrame:ClearAllPoints()
        if skinName == "bdo" then
            local ox = (db.offsetX ~= nil) and db.offsetX or 122
            local oy = (db.offsetY ~= nil) and db.offsetY or -100
            petFrame:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", ox, oy)
        elseif skinName == "blizzard" then
            local useSaved = db.offsetY ~= nil and db.offsetY <= 0
            local ox = useSaved and (db.offsetX ~= nil and db.offsetX or 74) or 74
            local oy = useSaved and db.offsetY or -106
            petFrame:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", ox, oy)
        else
            local ox = (db.offsetX ~= nil) and db.offsetX or 270
            local oy = (db.offsetY ~= nil) and db.offsetY or 226
            petFrame:SetPoint("BOTTOM", Azaath.root, "BOTTOM", ox, oy)
        end
        if Azaath.ClampToScreen then Azaath.ClampToScreen(petFrame) end

        if self.editing and not UnitExists("pet") then
            if petFrame._azWatched then
                UnregisterUnitWatch(petFrame)
                petFrame._azWatched = false
            end
            petFrame:Show()
            ShowPreview()
        else
            if not petFrame._azWatched then
                RegisterUnitWatch(petFrame)
                petFrame._azWatched = true
            end
            if UnitExists("pet") then
                petFrame:Show()
                Refresh(true)
            else
                petFrame:Hide()
            end
        end
        if Azaath.ApplyPetTarget then Azaath.ApplyPetTarget() end
    end)
end

function M:SetEditing(editing)
    self.editing = editing and true or false
    self:ApplyLayout()
end

function M:OnInitialize()
    self.db = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.pet
end

function M:OnEnable()
    if not Azaath.PetFrameOn() then return end
    self:ApplyLayout()
end

function M:OnVisibilityChanged(shown)
    if shown and Azaath.PetFrameOn() then
        Refresh(true)
    end
end
