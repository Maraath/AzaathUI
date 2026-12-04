--[[----------------------------------------------------------------------------
    AzaathUI - Modules/PetTargetFrame.lua
    Quadro do alvo do pet (unidade "pettarget"): mostra o que o ajudante está
    atacando, na mesma linha de skin dos quadros do Azaath.

      * "modern"   : losango do nível + nome + vida + recurso (arte Azaath)
      * "bdo"      : HUD Zerker (losango, vida e recurso) em escala menor
      * "blizzard" : quadro no padrão do jogo (retrato, nome, nível, vida e
                     recurso com as texturas da Blizzard), porque a Blizzard
                     não tem um quadro de alvo do pet próprio

      * Fica junto do quadro do pet e o acompanha (acima dele, ou abaixo na
        skin Zerker; na skin Blizzard segue o PetFrame original).
      * Aparece só quando o pet existe e tem alvo (RegisterUnitWatch, seguro
        em combate).
      * Clique esquerdo seleciona o alvo do pet; direito abre o menu de
        unidade; meio marca como foco. Valores secretos nunca são comparados.
-------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("PetTargetFrame")

local _G = _G
local pairs, pcall, tostring, format = pairs, pcall, tostring, string.format
local UnitExists, UnitName, UnitLevel, UnitClassification = UnitExists, UnitName, UnitLevel, UnitClassification
local UnitHealth, UnitHealthMax = UnitHealth, UnitHealthMax
local UnitPower, UnitPowerMax, UnitPowerType = UnitPower, UnitPowerMax, UnitPowerType
local UnitIsDeadOrGhost, UnitIsConnected = UnitIsDeadOrGhost, UnitIsConnected
local UnitIsPlayer, UnitClass, UnitReaction = UnitIsPlayer, UnitClass, UnitReaction
local UnitIsEnemy = UnitIsEnemy
local SetPortraitTexture = SetPortraitTexture
local GetQuestDifficultyColor = _G.GetQuestDifficultyColor or _G.GetDifficultyColor
local REACTION, RAID_CLASS_COLORS = _G.REACTION, _G.RAID_CLASS_COLORS

local CLASSIFICATION_SUFFIX = { elite = "+", rareelite = " R+", rare = " R", worldboss = " Chefe" }
local RARE_TEX = {
    rare = "RareSilver", rareelite = "RareSilver",
    elite = "RareGold", worldboss = "RareGold",
}
local HEALTH_COLOR = {
    hostile  = { 0.80, 0.16, 0.14 },
    neutral  = { 0.95, 0.72, 0.16 },
    friendly = { 0.34, 0.76, 0.38 },
    tapped   = { 0.55, 0.55, 0.55 },
}
local POWER_COLORS = {
    [0] = { 0.14, 0.36, 0.78 }, -- mana
    [1] = { 0.88, 0.18, 0.12 }, -- raiva
    [2] = { 0.86, 0.52, 0.20 }, -- foco
    [3] = { 0.90, 0.80, 0.18 }, -- energia
    [6] = { 0.10, 0.72, 0.88 }, -- poder rúnico
}
local POWER_FALLBACK = { 0.60, 0.60, 0.60 }
local BDO_POWER_TEX = { MANA = "ResBlue", RUNIC_POWER = "ResBlue", ENERGY = "ResSilver" }

local MW, MH = 168, 40  -- medidas do quadro "modern" / "blizzard"
local BS = 0.42         -- HUD BDO (470x137) em escala menor
local B = Azaath.BDO or {}

local frame, skins, activeSkin
local eventsRegistered, events

local function TargetTex(n) return Azaath.media.path .. "Target\\" .. n end
local function UFTex(n) return Azaath.media.path .. "UnitFrames\\" .. n end
local function BDOTex(n) return Azaath.media.path .. "BDO\\" .. n end

local function CreateFS(parent, font, size, outline, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font or Azaath.media.font, size or 10, outline or "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    if justify then fs:SetJustifyH(justify) end
    return fs
end

local function HealthPair(cur, maxV)
    if maxV >= 1e4 then
        return format("%.1fk / %.1fk", cur / 1e3, maxV / 1e3)
    end
    return format("%d / %d", cur, maxV)
end

local function CurrentSkin()
    if Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then return "blizzard" end
    if Azaath.IsBDO and Azaath.IsBDO() then return "bdo" end
    return "modern"
end

local function ReactionKey(unit)
    local okC, conn = pcall(UnitIsConnected, unit)
    if okC and conn == false then return "tapped" end
    local ok, r = pcall(UnitReaction, unit, "player")
    if ok and r and not Azaath.IsSecret(r) then
        if r <= 3 then return "hostile" end
        if r == 4 then return "neutral" end
        return "friendly"
    end
    if UnitIsEnemy then
        local okE, enemy = pcall(UnitIsEnemy, "player", unit)
        if okE and enemy then return "hostile" end
    end
    return "friendly"
end

-- Barra com fundo escuro; devolve a StatusBar e o fundo
local function NewBar(parent, bgTex, fillTex, level)
    local bar = CreateFrame("StatusBar", nil, parent)
    bar:SetStatusBarTexture(fillTex)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(1)
    bar:SetFrameLevel(parent:GetFrameLevel() + (level or 2))
    local bg = bar:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetTexture(bgTex)
    bg:SetAllPoints(bar)
    return bar, bg
end

local function Place(region, x, y, w, h, parent)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then region:SetSize(w, h) end
end

--------------------------------------------------------------------------------
-- Skin 1: Modern (Azaath)
--------------------------------------------------------------------------------
local function BuildModern()
    local s = CreateFrame("Frame", nil, frame)
    s:SetAllPoints(frame)
    s.skin = "modern"

    local dia = CreateFrame("Frame", nil, s)
    dia:SetSize(20, 20)
    dia:SetPoint("TOPLEFT", s, "TOPLEFT", 1, 0)
    local dtex = dia:CreateTexture(nil, "ARTWORK")
    dtex:SetTexture(TargetTex("AllyDiamond"))
    dtex:SetSize(24, 24)
    dtex:SetPoint("CENTER", dia, "CENTER")
    local rare = dia:CreateTexture(nil, "ARTWORK", nil, 2)
    rare:SetSize(37, 37)
    rare:SetPoint("CENTER", dia, "CENTER")
    rare:Hide()
    local lvl = CreateFS(dia, Azaath.media.fontBold, 10, "", "CENTER")
    lvl:SetPoint("CENTER", dia, "CENTER", 0, 0)
    s.diamond, s.levelText, s.rare = dia, lvl, rare

    s.nameText = CreateFS(s, Azaath.media.fontTitle, 13, "OUTLINE", "LEFT")
    s.nameText:SetPoint("LEFT", dia, "RIGHT", 5, 0)
    s.nameText:SetPoint("RIGHT", s, "RIGHT", -2, 0)
    s.nameText:SetHeight(16)

    local hp, hpBg = NewBar(s, UFTex("BarBg"), UFTex("HealthFill"))
    hp:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -20)
    hp:SetPoint("TOPRIGHT", s, "TOPRIGHT", 0, -20)
    hp:SetHeight(12)
    if Azaath.PixelBorder then
        Azaath.PixelBorder(s, hp, { 0.86, 0.76, 0.56, 0.85 })
    end
    s.health, s.healthBg = hp, hpBg
    s.healthText = CreateFS(hp, Azaath.media.fontBold, 9, "", "CENTER")
    s.healthText:SetPoint("CENTER", hp, "CENTER", 0, 0)
    s.healthText:SetTextColor(0.98, 0.97, 0.94)

    local pw, pwBg = NewBar(s, UFTex("BarBg"), UFTex("HealthFill"))
    pw:SetPoint("TOPLEFT", hp, "BOTTOMLEFT", 0, -1)
    pw:SetPoint("TOPRIGHT", hp, "BOTTOMRIGHT", 0, -1)
    pw:SetHeight(6)
    s.power, s.powerBg = pw, pwBg

    return s
end

--------------------------------------------------------------------------------
-- Skin 2: Zerker / Black Desert (Media/BDO)
--------------------------------------------------------------------------------
local function BuildBDO()
    local s = CreateFrame("Frame", nil, frame)
    s:SetAllPoints(frame)
    s.skin = "bdo"

    local d = B.diamond
    local dia = s:CreateTexture(nil, "ARTWORK", nil, 1)
    dia:SetTexture(BDOTex("Diamond"))
    Place(dia, d.x * BS, d.y * BS, d.size * BS, d.size * BS, s)
    s.diamond = dia

    local rare = s:CreateTexture(nil, "ARTWORK", nil, 2)
    rare:SetSize(d.size * BS * 1.5, d.size * BS * 1.5)
    rare:SetPoint("CENTER", s, "TOPLEFT", d.size * BS / 2, -d.size * BS / 2)
    rare:Hide()
    s.rare = rare

    local hb = B.hp
    local hp, hpBg = NewBar(s, BDOTex("HPBg"), BDOTex("HPFill"), 3)
    Place(hp, hb.x * BS, hb.y * BS, hb.w * BS, hb.h * BS, s)
    s.health, s.healthBg = hp, hpBg

    local rb = B.res
    local pw, pwBg = NewBar(s, BDOTex("ResBg"), BDOTex("ResGold"), 3)
    Place(pw, rb.x * BS, rb.y * BS, rb.w * BS, rb.h * BS, s)
    s.power, s.powerBg = pw, pwBg

    local top = CreateFrame("Frame", nil, s)
    top:SetAllPoints(s)
    top:SetFrameLevel(s:GetFrameLevel() + 8)

    s.levelText = CreateFS(top, Azaath.media.fontBDOB or Azaath.media.fontBDO, 12, "", "CENTER")
    s.levelText:SetPoint("CENTER", s, "TOPLEFT", d.size * BS / 2, -d.size * BS / 2)
    s.levelText:SetTextColor(0.95, 0.94, 0.93)

    s.healthText = CreateFS(top, Azaath.media.fontBDO, 9, "", "CENTER")
    s.healthText:SetPoint("CENTER", s, "TOPLEFT", B.hpText[1] * BS, -B.hpText[2] * BS)
    s.healthText:SetTextColor(0.95, 0.94, 0.93)

    s.nameText = CreateFS(top, Azaath.media.fontBDO, 11, "", "LEFT")
    s.nameText:SetPoint("BOTTOMLEFT", s, "TOPLEFT", hb.x * BS + 8, -(hb.y * BS) + 2)
    s.nameText:SetWidth(hb.w * BS - 16)
    s.nameText:SetWordWrap(false)
    s.nameText:SetTextColor(0.95, 0.92, 0.82)

    return s
end

--------------------------------------------------------------------------------
-- Skin 3: Blizzard (quadro no padrão do jogo)
--------------------------------------------------------------------------------
local function BuildBlizzard()
    local s = CreateFrame("Frame", nil, frame)
    s:SetAllPoints(frame)
    s.skin = "blizzard"

    local bg = s:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(Azaath.media.blank)
    bg:SetVertexColor(0.02, 0.02, 0.03, 0.55)
    bg:SetAllPoints(s)
    if Azaath.PixelBorder then
        Azaath.PixelBorder(s, s, { 0.34, 0.32, 0.28, 0.90 })
    end

    local pf = CreateFrame("Frame", nil, s)
    pf:SetSize(26, 26)
    pf:SetPoint("BOTTOMLEFT", s, "BOTTOMLEFT", 3, 3)
    local pbg = pf:CreateTexture(nil, "BACKGROUND")
    pbg:SetTexture(Azaath.media.blank)
    pbg:SetVertexColor(0.05, 0.05, 0.06, 1)
    pbg:SetAllPoints(pf)
    local port = pf:CreateTexture(nil, "ARTWORK")
    port:SetAllPoints(pf)
    if pf.CreateMaskTexture and port.AddMaskTexture then
        local mask = pf:CreateMaskTexture()
        mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask",
            "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(port)
        port:AddMaskTexture(mask)
    end
    s.portrait = port

    s.nameText = s:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    s.nameText:SetPoint("TOPLEFT", s, "TOPLEFT", 34, -2)
    s.nameText:SetPoint("TOPRIGHT", s, "TOPRIGHT", -3, -2)
    s.nameText:SetJustifyH("LEFT")
    s.nameText:SetWordWrap(false)

    local hp, hpBg = NewBar(s, Azaath.media.blank, "Interface\\TargetingFrame\\UI-StatusBar")
    hp:SetPoint("TOPLEFT", s, "TOPLEFT", 34, -18)
    hp:SetPoint("TOPRIGHT", s, "TOPRIGHT", -3, -18)
    hp:SetHeight(12)
    hpBg:SetVertexColor(0.10, 0.10, 0.10, 0.85)
    s.health, s.healthBg = hp, hpBg
    s.healthText = s:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    s.healthText:SetPoint("CENTER", hp, "CENTER", 0, 0)
    s.healthText:SetTextColor(1, 1, 1)
    s.levelText = s:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    s.levelText:SetPoint("LEFT", hp, "LEFT", 3, 0)
    s.levelText:SetTextColor(1, 1, 1)

    local pw, pwBg = NewBar(s, Azaath.media.blank, "Interface\\TargetingFrame\\UI-StatusBar")
    pw:SetPoint("TOPLEFT", hp, "BOTTOMLEFT", 0, -1)
    pw:SetPoint("TOPRIGHT", hp, "BOTTOMRIGHT", 0, -1)
    pw:SetHeight(7)
    pwBg:SetVertexColor(0.10, 0.10, 0.10, 0.85)
    s.power, s.powerBg = pw, pwBg

    return s
end

--------------------------------------------------------------------------------
-- Atualizações
--------------------------------------------------------------------------------
local function ActiveSkinFrame()
    if not (skins and activeSkin) then return nil end
    return skins[activeSkin]
end

local function UpdateIdentity(s)
    if not s or not UnitExists("pettarget") then return end
    local ok, name = pcall(UnitName, "pettarget")
    if ok and name then pcall(s.nameText.SetText, s.nameText, name) end

    local r, g, b
    if UnitIsPlayer("pettarget") then
        local okc, _, class = pcall(UnitClass, "pettarget")
        local cc = okc and class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if cc then r, g, b = cc.r, cc.g, cc.b end
    end
    if not r then
        local key = ReactionKey("pettarget")
        local col = REACTION and REACTION[key]
        if col then r, g, b = col[1], col[2], col[3] end
    end
    r, g, b = r or 0.93, g or 0.90, b or 0.83
    pcall(s.nameText.SetTextColor, s.nameText, r, g, b)

    local okc2, class = pcall(UnitClassification, "pettarget")
    if not okc2 or Azaath.IsSecret(class) then class = nil end
    if s.rare then
        local tex = class and RARE_TEX[class]
        if tex then
            s.rare:SetTexture(BDOTex(tex))
            s.rare:Show()
        else
            s.rare:Hide()
        end
    end

    local okL, lvl = pcall(UnitLevel, "pettarget")
    if not okL or lvl == nil or Azaath.IsSecret(lvl) then
        pcall(s.levelText.SetFormattedText, s.levelText, "%s", lvl)
    elseif lvl > 0 then
        local suffix = (class == "worldboss") and Azaath.L(" Chefe", " Boss") or (CLASSIFICATION_SUFFIX[class or ""] or "")
        pcall(s.levelText.SetText, s.levelText, lvl .. suffix)
        local dc = GetQuestDifficultyColor and GetQuestDifficultyColor(lvl)
        if dc then
            pcall(s.levelText.SetTextColor, s.levelText, dc.r, dc.g, dc.b)
        end
    else
        pcall(s.levelText.SetText, s.levelText, "??")
        pcall(s.levelText.SetTextColor, s.levelText, 1, 0.25, 0.20)
    end
end

local function UpdateHealth(s)
    if not s or not UnitExists("pettarget") then return end
    local cur, maxV = UnitHealth("pettarget"), UnitHealthMax("pettarget")
    pcall(s.health.SetMinMaxValues, s.health, 0, maxV)
    pcall(s.health.SetValue, s.health, cur)

    local col = HEALTH_COLOR[ReactionKey("pettarget")] or HEALTH_COLOR.friendly
    if s.skin == "bdo" then
        local own = (col == HEALTH_COLOR.neutral)
        local texName = own and "HPFillNeutral" or "HPFill"
        if s.hpTex ~= texName then
            s.hpTex = texName
            local fill = s.health:GetStatusBarTexture()
            if fill then
                fill:SetTexture(BDOTex(texName))
                fill:SetDesaturated(not own)
            end
        end
        local fill = s.health:GetStatusBarTexture()
        if fill then
            if own then
                fill:SetVertexColor(1, 1, 1)
            else
                fill:SetVertexColor(col[1], col[2], col[3])
            end
        end
    else
        pcall(s.health.SetStatusBarColor, s.health, col[1], col[2], col[3])
    end

    if UnitIsDeadOrGhost("pettarget") then
        pcall(s.healthText.SetText, s.healthText, Azaath.L("Morto", "Dead"))
    elseif not UnitIsConnected("pettarget") then
        pcall(s.healthText.SetText, s.healthText, "Offline")
    elseif Azaath.AnySecret(cur, maxV) then
        if not pcall(s.healthText.SetFormattedText, s.healthText, "%s / %s", cur, maxV) then
            pcall(s.healthText.SetText, s.healthText, cur)
        end
    else
        pcall(s.healthText.SetText, s.healthText, HealthPair(cur, maxV))
    end
end

local function UpdatePower(s)
    if not s or not UnitExists("pettarget") then return end
    local cur, maxV = UnitPower("pettarget"), UnitPowerMax("pettarget")
    local okT, ptype, token = pcall(UnitPowerType, "pettarget")
    if not okT or Azaath.IsSecret(ptype) then ptype = nil end
    if not okT or Azaath.IsSecret(token) then token = nil end

    local hasPower = (Azaath.IsSecret(maxV)) or (maxV and maxV > 0)
    if not hasPower then
        s.power:Hide()
        if s.powerBg then s.powerBg:Hide() end
        return
    end
    s.power:Show()
    if s.powerBg then s.powerBg:Show() end

    if s.skin == "bdo" then
        local texName = BDO_POWER_TEX[token or ""] or "ResGold"
        if s.powerTex ~= texName then
            s.powerTex = texName
            s.power:SetStatusBarTexture(BDOTex(texName))
        end
    else
        local col = POWER_COLORS[ptype] or POWER_FALLBACK
        pcall(s.power.SetStatusBarColor, s.power, col[1], col[2], col[3])
    end
    pcall(s.power.SetMinMaxValues, s.power, 0, maxV)
    pcall(s.power.SetValue, s.power, cur)
end

local function Refresh(instant)
    local s = ActiveSkinFrame()
    if not (s and frame and frame:IsShown()) then return end
    if not UnitExists("pettarget") then return end
    UpdateIdentity(s)
    UpdateHealth(s)
    UpdatePower(s)
    if s.skin == "blizzard" and s.portrait and SetPortraitTexture then
        pcall(SetPortraitTexture, s.portrait, "pettarget")
    end
end

--------------------------------------------------------------------------------
-- Construção, âncora e visibilidade
--------------------------------------------------------------------------------
local function EnsureSkin(name)
    skins = skins or {}
    if not skins[name] then
        if name == "bdo" then
            skins[name] = BuildBDO()
        elseif name == "blizzard" then
            skins[name] = BuildBlizzard()
        else
            skins[name] = BuildModern()
        end
    end
    for k, sf in pairs(skins) do
        sf:SetShown(k == name)
    end
    activeSkin = name
    return skins[name]
end

local function Attach()
    if not frame then return end
    frame:ClearAllPoints()
    local pet = _G.AzaathUIPet
    if not (pet and Azaath.PetFrameOn and Azaath.PetFrameOn()) then
        pet = _G.PetFrame
    end
    if pet then
        if Azaath.IsBDO and Azaath.IsBDO() then
            -- na skin Zerker o quadro do pet fica preso ao canto superior: o
            -- alvo do pet desce logo abaixo dele (acima colidiria com a bússola)
            frame:SetPoint("TOP", pet, "BOTTOM", 0, -6)
        else
            frame:SetPoint("BOTTOM", pet, "TOP", 0, 6)
        end
    else
        frame:SetPoint("BOTTOM", Azaath.root, "BOTTOM", 270, 270)
    end
    if Azaath.ClampToScreen then Azaath.ClampToScreen(frame) end
end

local function Build()
    if frame then return frame end
    local f = CreateFrame("Button", "AzaathUIPetTarget", Azaath.root, "SecureUnitButtonTemplate")
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(2)
    f:RegisterForClicks("AnyUp")
    f:SetAttribute("unit", "pettarget")
    f:SetAttribute("*type1", "target")
    if Azaath.IS_MODERN then
        f:SetAttribute("*type2", "togglemenu")
        if Azaath.RegisterAzMenuOwner then Azaath.RegisterAzMenuOwner(f) end
    else
        f:SetAttribute("*type2", "menu")
        f.menu = function()
            if _G.TargetFrameDropDown then
                ToggleDropDownMenu(1, nil, _G.TargetFrameDropDown, "cursor")
            end
        end
    end
    f:SetAttribute("*type3", "focus")
    f:SetScript("OnEnter", function(self)
        if UnitExists("pettarget") then
            GameTooltip_SetDefaultAnchor(GameTooltip, self)
            GameTooltip:SetUnit("pettarget")
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:HookScript("OnShow", function()
        -- mudar âncoras de quadro protegido só fora de combate
        if not InCombatLockdown() then Attach() end
        Refresh(true)
    end)
    f:Hide()
    frame = f
    return f
end

--------------------------------------------------------------------------------
-- Eventos
--------------------------------------------------------------------------------
local UNIT_EVENTS = {
    "UNIT_TARGET", "UNIT_PET", "PLAYER_ENTERING_WORLD",
    "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_HEALTH_FREQUENT",
    "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
    "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_FLAGS", "UNIT_CONNECTION",
    "UNIT_PORTRAIT_UPDATE",
}

local function EnsureEvents()
    if eventsRegistered then return end
    eventsRegistered = true
    events = CreateFrame("Frame")
    events:SetScript("OnEvent", function(_, event, arg1)
        if not (frame and frame:IsShown()) then return end
        if event == "PLAYER_ENTERING_WORLD" then
            if frame._azWatched == nil then M:ApplyLayout() end
            Refresh(true)
            return
        end
        if event == "UNIT_TARGET" then
            if arg1 == "pet" then Refresh(true) end
            return
        end
        if event == "UNIT_PET" then
            Refresh(true)
            return
        end
        if arg1 ~= "pettarget" then return end
        if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_HEALTH_FREQUENT" then
            UpdateHealth(ActiveSkinFrame())
        elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_LEVEL" or event == "UNIT_FACTION"
            or event == "UNIT_FLAGS" or event == "UNIT_CONNECTION" then
            UpdateIdentity(ActiveSkinFrame())
            UpdateHealth(ActiveSkinFrame())
        elseif event == "UNIT_PORTRAIT_UPDATE" then
            local s = ActiveSkinFrame()
            if s and s.portrait and SetPortraitTexture then
                pcall(SetPortraitTexture, s.portrait, "pettarget")
            end
        else
            UpdatePower(ActiveSkinFrame())
        end
    end)
    for i = 1, #UNIT_EVENTS do
        Azaath.SafeRegister(events, UNIT_EVENTS[i])
    end
end

--------------------------------------------------------------------------------
-- Ciclo de vida
--------------------------------------------------------------------------------
function M:ApplyLayout()
    local wanted
    if Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then
        wanted = true
    else
        wanted = Azaath.PetFrameOn and Azaath.PetFrameOn()
    end
    Azaath:RunOutOfCombat(function()
        if not wanted then
            if frame then
                if frame._azWatched then
                    UnregisterUnitWatch(frame)
                    frame._azWatched = false
                end
                frame:Hide()
            end
            return
        end
        local f = Build()
        EnsureEvents()
        local skin = CurrentSkin()
        EnsureSkin(skin)
        if skin == "bdo" then
            f:SetSize(B.hud.w * BS, B.hud.h * BS)
        else
            f:SetSize(MW, MH)
        end
        Attach()
        if not f._azWatched then
            RegisterUnitWatch(f)
            f._azWatched = true
        end
        if UnitExists("pettarget") then Refresh(true) end
    end)
end

function M:OnEnable()
    self:ApplyLayout()
end

function M:OnVisibilityChanged()
    self:ApplyLayout()
end

-- Chamado pelo PetFrame sempre que o quadro do pet é (re)construído ou
-- reposicionado: o quadro do alvo do pet continua logo acima dele.
function Azaath.ApplyPetTarget()
    M:ApplyLayout()
end
