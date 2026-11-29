--[[----------------------------------------------------------------------------
    AzaathUI - Modules/BlizzBar.lua
    Cópia fiel da barra clássica da Blizzard (MainMenuBar: grifos, XP de 20
    segmentos, setas de página, 11 microbotões e 5 bolsas + chaveiro), criada
    100% pelo Azaath para manter todas as funcionalidades do addon:
      * Botões de ação são os da própria ActionBars.lua (cooldowns, alcance,
        procs, assistente de rotação, keybinds e paginação segura).
      * Micromenu embutido segue a regra global: clique esquerdo abre os painéis
        do Azaath (Santuário, Grimório, Crisol, Mapa, /azaath); clique direito
        abre as janelas da Blizzard.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local BlizzBar = {}
Azaath.BlizzBar = BlizzBar

local _G = _G
local floor, max, min, format = math.floor, math.max, math.min, string.format
local UnitXP, UnitXPMax, UnitLevel, GetXPExhaustion = UnitXP, UnitXPMax, UnitLevel, GetXPExhaustion

local BAR_W = 1024
local BAR_H = 53 -- 43 px corpo + 10 px barra de XP no topo
local XP_H  = 9
local BTN_SIZE = 36
local BTN_GAP  = 6
local BAG_SIZE = 32
local BAG_GAP  = 6
local KR_W, KR_H = BAG_SIZE, BAG_SIZE -- chaveiro: mesmo slot das bolsas (a textura da Blizzard não é legível)

local frame, bgFill, gryphonL, gryphonR
local artSlices = {}
local xpBg, xpRested, xpBar, xpTick, xpHover
local xpDivs = {}
local pageHolder, pageUp, pageDown, pageText
local microFrame -- módulo do micromenu (11 botões)
local microButtons = {}
local bagFrame   -- módulo das bolsas (chaveiro + 5 bolsas)
local keyRing
local bagButtons = {}
local bagSlots = {}
local backpackCount
local latencyBar
local eventsRegistered = false
local lastLayout

local MICRO_W, MICRO_H, MICRO_GAP = 24, 33, 0.5
local function UtilityBagWidth(sz, gap, krW, krGap)
    return krW + (krGap or 8) + 5 * sz + 4 * gap
end
local BAG_W_ONE = UtilityBagWidth(BAG_SIZE, BAG_GAP, KR_W, 8)

local skinnedButtons = setmetatable({}, { __mode = "k" })

-- Modo de edição da barra Blizzard: com "blizzAttached" falso, cada módulo
-- (barras 1-4, micromenu e bolsas) é posicionado e editado separadamente.
function BlizzBar.IsDetached()
    local ab = Azaath.db and Azaath.db.actionbars
    return ab ~= nil and ab.blizzAttached == false
end

--------------------------------------------------------------------------------
-- Skin clássico dos botões de ação / postura
--------------------------------------------------------------------------------
function BlizzBar.SkinButton(b, size)
    if not b then return end
    size = size or b:GetWidth() or BTN_SIZE
    local texScale = size / 36

    if b.keyBox then b.keyBox:Hide() end
    if b.hatch then b.hatch:Hide(); b.hatch:SetAlpha(0) end
    if Azaath.HideSlotBorder then Azaath.HideSlotBorder(b) end
    b:SetBackdropColor(0.05, 0.05, 0.05, 0.72)
    if b.SetBackdropBorderColor then b:SetBackdropBorderColor(0, 0, 0, 0) end

    if b.icon then
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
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
        local border = b:CreateTexture(nil, "OVERLAY", nil, 4)
        border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        border:SetPoint("CENTER", b, "CENTER", 0, -1)
        skinnedButtons[b] = border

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

    local border = skinnedButtons[b]
    border:SetSize(floor(56 * texScale + 0.5), floor(56 * texScale + 0.5))
    border:Show()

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
-- Barra de XP (20 segmentos no topo da barra)
--------------------------------------------------------------------------------
local function UpdateXP()
    if not xpBar then return end
    local level = UnitLevel("player") or 1
    local maxLvl = (Azaath.API and Azaath.API.MaxLevel and Azaath.API.MaxLevel()) or 60
    local isMax = level >= maxLvl
    local cur = UnitXP("player") or 0
    local maxXP = UnitXPMax("player") or 1
    if isMax or maxXP <= 0 then
        cur, maxXP = 1, 1
    end

    xpBar:SetMinMaxValues(0, maxXP)
    xpBar:SetValue(cur)
    xpRested:SetMinMaxValues(0, maxXP)

    local ex = (not isMax and GetXPExhaustion and GetXPExhaustion()) or 0
    if ex > 0 then
        xpBar:SetStatusBarColor(0.0, 0.39, 0.88, 1)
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

local function BuildXPBar(parent)
    xpBg = CreateFrame("Frame", nil, parent)
    xpBg:SetPoint("TOPLEFT", parent, "TOPLEFT", 4, -1)
    xpBg:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -1)
    xpBg:SetHeight(XP_H)
    xpBg:SetFrameLevel(parent:GetFrameLevel() + 2)

    local bgTex = xpBg:CreateTexture(nil, "BACKGROUND")
    bgTex:SetAllPoints(xpBg)
    bgTex:SetTexture(Azaath.media.blank)
    bgTex:SetVertexColor(0.02, 0.02, 0.03, 0.88)

    xpRested = CreateFrame("StatusBar", nil, xpBg)
    xpRested:SetAllPoints(xpBg)
    xpRested:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    xpRested:SetStatusBarColor(0.15, 0.55, 0.95, 0.55)
    xpRested:SetFrameLevel(xpBg:GetFrameLevel() + 1)

    xpBar = CreateFrame("StatusBar", nil, xpBg)
    xpBar:SetAllPoints(xpBg)
    xpBar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    xpBar:SetStatusBarColor(0.0, 0.39, 0.88, 1)
    xpBar:SetFrameLevel(xpBg:GetFrameLevel() + 2)

    local overlay = CreateFrame("Frame", nil, xpBg)
    overlay:SetAllPoints(xpBg)
    overlay:SetFrameLevel(xpBg:GetFrameLevel() + 4)

    -- 20 segmentos exatos
    local segW = (BAR_W - 8) / 20
    for i = 1, 19 do
        local div = overlay:CreateTexture(nil, "OVERLAY")
        div:SetTexture(Azaath.media.blank)
        div:SetVertexColor(0.05, 0.05, 0.05, 0.9)
        div:SetSize(1, XP_H)
        div:SetPoint("LEFT", overlay, "LEFT", floor(i * segW + 0.5), 0)
        xpDivs[i] = div
    end
    for _, edge in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
        local line = overlay:CreateTexture(nil, "OVERLAY")
        line:SetTexture(Azaath.media.blank)
        line:SetVertexColor(0.45, 0.42, 0.36, 0.85)
        line:SetHeight(1)
        line:SetPoint(edge[1], overlay, edge[1], 0, 0)
        line:SetPoint(edge[2], overlay, edge[2], 0, 0)
    end

    xpTick = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
    xpTick:SetTexture("Interface\\MainMenuBar\\UI-ExhaustionTickNormal")
    xpTick:SetSize(14, 14)
    xpTick:Hide()

    xpHover = CreateFrame("Frame", nil, xpBg)
    xpHover:SetAllPoints(xpBg)
    xpHover:SetFrameLevel(xpBg:GetFrameLevel() + 6)
    xpHover:EnableMouse(true)
    xpHover:SetScript("OnEnter", function(self)
        local level = UnitLevel("player") or 1
        local cur = UnitXP("player") or 0
        local maxXP = UnitXPMax("player") or 1
        local ex = (GetXPExhaustion and GetXPExhaustion()) or 0
        local pct = (maxXP > 0) and (cur / maxXP * 100) or 0
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(format("Nível %d", level), 1, 0.82, 0)
        GameTooltip:AddLine(format("XP: %s / %s (%.1f%%)", BreakUpLargeNumbers(cur), BreakUpLargeNumbers(maxXP), pct), 1, 1, 1)
        if maxXP > cur then
            GameTooltip:AddLine(format("Faltam: %s", BreakUpLargeNumbers(maxXP - cur)), 0.75, 0.75, 0.75)
        end
        if ex > 0 then
            GameTooltip:AddLine(format("Descansado: %s (%.0f%%)", BreakUpLargeNumbers(ex), ex / maxXP * 100), 0.35, 0.75, 1)
        end
        GameTooltip:Show()
    end)
    xpHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

--------------------------------------------------------------------------------
-- Setas de paginação (^ 1 v) à esquerda do slot 1
--------------------------------------------------------------------------------
local function UpdatePageNumber()
    if not pageText then return end
    local page = (GetActionBarPage and GetActionBarPage()) or 1
    pageText:SetText(page)
end

local function BuildPageButtons(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(18, 40)
    holder:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", -15, 3)
    holder:SetFrameLevel(parent:GetFrameLevel() + 8)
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
-- 11 Microbotões embutidos (Clique esquerdo = Azaath | Clique direito = Blizzard)
--------------------------------------------------------------------------------
local MICRO_DEFS = {
    { key = "character", label = "Ficha / Santuário", tex = "Interface\\Buttons\\UI-MicroButtonCharacter-Up", portrait = true,
      hint = "Clique esquerdo: Santuário (Azaath) · Clique direito: Ficha da Blizzard",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleCharacter(btn) end },
    { key = "professions", label = "Ofícios & Profissões", tex = "Interface\\Buttons\\UI-MicroButton-Professions-Up", fallbackTex = "Interface\\Buttons\\UI-MicroButton-Spellbook-Up",
      hint = "Clique esquerdo: Ofícios (Azaath) · Clique direito: Profissões da Blizzard",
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
    { key = "spellbook", label = "Grimório / Feitiços", tex = "Interface\\Buttons\\UI-MicroButton-Spellbook-Up",
      hint = "Clique esquerdo: Grimório (Azaath) · Clique direito: Livro da Blizzard",
      secureBook = true,
      onClick = function(btn)
          if btn == "RightButton" then
              if not InCombatLockdown() then Azaath.API.OpenDefaultSpellbook() end
              return
          end
          local g = Azaath:GetModule("Grimoire")
          if g and g.Toggle then g:Toggle() end
      end },
    { key = "talents", label = "Talentos / Crisol", tex = "Interface\\Buttons\\UI-MicroButton-Talents-Up",
      hint = "Clique esquerdo: Crisol de Talentos (Azaath) · Clique direito: Talentos da Blizzard",
      badge = function() return Azaath.MicroMenuAPI.GetUnspentTalents() end,
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleTalents(btn) end },
    { key = "achievements", label = "Conquistas", tex = "Interface\\Buttons\\UI-MicroButton-Achievement-Up",
      hint = "Abre as Conquistas.",
      onClick = function() Azaath.MicroMenuAPI.ToggleAchievements() end },
    { key = "quests", label = "Missões / Mapa", tex = "Interface\\Buttons\\UI-MicroButton-Quest-Up",
      hint = "Clique esquerdo: Mapa-Múndi (Azaath) · Clique direito: Registro da Blizzard",
      badge = function() return Azaath.MicroMenuAPI.GetActiveQuests() end,
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleQuests(btn) end },
    { key = "social", label = "Social & Guilda", tex = "Interface\\Buttons\\UI-MicroButton-Socials-Up",
      hint = "Clique esquerdo: Amigos · Clique direito: Guilda",
      onClick = function(btn)
          if btn == "RightButton" then Azaath.MicroMenuAPI.ToggleGuild() else Azaath.MicroMenuAPI.ToggleSocial() end
      end },
    { key = "lfd", label = "Localizador de Grupos", tex = "Interface\\Buttons\\UI-MicroButton-LFG-Up",
      hint = "Clique esquerdo: Localizador · Clique direito: JxJ",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleGroupFinder(btn) end },
    { key = "collections", label = "Coleções & Guia", tex = "Interface\\Buttons\\UI-MicroButton-EJ-Up", fallbackTex = "Interface\\Buttons\\UI-MicroButton-Raid-Up",
      hint = "Abre Montarias, Mascotes e Coleções.",
      onClick = function() Azaath.MicroMenuAPI.ToggleCollections() end },
    { key = "map", label = "Mapa-Múndi", tex = "Interface\\Buttons\\UI-MicroButton-World-Up",
      hint = "Clique esquerdo: Mapa-Múndi (Azaath) · Clique direito: Mapa da Blizzard",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleWorldMap(btn) end },
    { key = "menu", label = "AzaathUI / Menu do Jogo", tex = "Interface\\Buttons\\UI-MicroButton-MainMenu-Up", isMenu = true,
      hint = "Clique esquerdo: Opções AzaathUI (/azaath) · Clique direito: Menu do Jogo (Blizzard)",
      onClick = function(btn) Azaath.MicroMenuAPI.ToggleMainMenu(btn) end },
}

local function UpdateMicroExtras()
    for _, b in ipairs(microButtons) do
        if b.portraitTex then
            SetPortraitTexture(b.portraitTex, "player")
        end
        if b.dot and b.def and b.def.badge then
            local n = b.def.badge() or 0
            b.dot:SetShown(n > 0)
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
        bg:SetAllPoints(b)
        bg:SetTexture(def.tex)
        bg:SetTexCoord(0.06, 0.94, 0.38, 0.98)
        if not bg:GetTexture() and def.fallbackTex then
            bg:SetTexture(def.fallbackTex)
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
            GameTooltip:AddLine(def.label, 1, 0.82, 0)
            if def.hint then GameTooltip:AddLine(def.hint, 0.78, 0.78, 0.78, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)

        microButtons[#microButtons + 1] = b
    end
end

--------------------------------------------------------------------------------
-- Chaveiro + 5 Bolsas (lado direito, com contador [23] na mochila)
--------------------------------------------------------------------------------
local function UpdateBags()
    local free = 0
    for bag = 0, 4 do
        free = free + ((Azaath.API and Azaath.API.GetContainerNumFreeSlots and Azaath.API.GetContainerNumFreeSlots(bag)) or 0)
    end
    if backpackCount then
        backpackCount:SetText(format("[%d]", free))
    end
    for i = 1, 4 do
        local slot = bagSlots[i]
        if slot and slot.icon then
            local invID = C_Container and C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(i)
                or (_G.ContainerIDToInventoryID and _G.ContainerIDToInventoryID(i))
            local tex = invID and GetInventoryItemTexture("player", invID)
            if tex then
                slot.icon:SetTexture(tex)
                slot.icon:SetDesaturated(false)
                slot.icon:Show()
            else
                slot.icon:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag")
                slot.icon:SetDesaturated(true)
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

    -- Chaveiro (slot estreito entre micromenu e as 5 bolsas)
    local kr = CreateFrame("Button", "AzaathUIBlizzKeyRing", bf)
    kr:SetSize(KR_W, KR_H)
    kr:SetPoint("BOTTOMLEFT", bf, "BOTTOMLEFT", 0, 0)
    kr:SetFrameLevel(bf:GetFrameLevel() + 6)
    kr:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    -- Ícone de chave de verdade: a textura Interface\Buttons\UI-Button-KeyRing
    -- não rende legível (o desenho ocupa um canto do arquivo e sobra um risco
    -- escuro), então o slot usa um ícone de chave, do tamanho das bolsas.
    local slotBg = kr:CreateTexture(nil, "BACKGROUND")
    slotBg:SetPoint("TOPLEFT", kr, "TOPLEFT", 0, 0)
    slotBg:SetPoint("BOTTOMRIGHT", kr, "BOTTOMRIGHT", 0, 0)
    slotBg:SetTexture(Azaath.media.blank)
    slotBg:SetVertexColor(0.05, 0.05, 0.06, 0.90)

    local krIcon = kr:CreateTexture(nil, "ARTWORK")
    krIcon:SetPoint("TOPLEFT", kr, "TOPLEFT", 1, -1)
    krIcon:SetPoint("BOTTOMRIGHT", kr, "BOTTOMRIGHT", -1, 1)
    krIcon:SetTexture("Interface\\Icons\\INV_Misc_Key_01")
    krIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    kr.icon = krIcon

    local krBorder = kr:CreateTexture(nil, "OVERLAY")
    krBorder:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    krBorder:SetSize(52, 52)
    krBorder:SetPoint("CENTER", kr, "CENTER", 0, -1)
    kr.border = krBorder
    kr:SetScript("OnClick", function(_, btn)
        if _G.ToggleKeyRing and btn == "RightButton" then
            _G.ToggleKeyRing()
        else
            OpenAzaathOrBlizzBags(btn)
        end
    end)
    kr:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Chaveiro / Bolsas", 1, 0.82, 0)
        GameTooltip:AddLine("Clique esquerdo: Inventário Azaath · Clique direito: Chaveiro/Bolsas Blizzard", 0.78, 0.78, 0.78, true)
        GameTooltip:Show()
    end)
    kr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    keyRing = kr

    -- 4 Bolsas equipadas (4..1) + Mochila principal (0) na direita
    local startX = KR_W + 8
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
        border:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        border:SetSize(54, 54)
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

        b:SetScript("OnClick", function(_, mouseButton)
            OpenAzaathOrBlizzBags(mouseButton, bagID)
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(bagID == 0 and "Mochila" or ("Bolsa " .. bagID), 1, 0.82, 0)
            GameTooltip:AddLine("Clique esquerdo: Inventário (Azaath) · Clique direito: Bolsa da Blizzard", 0.78, 0.78, 0.78, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        bagButtons[#bagButtons + 1] = b
    end
    UpdateBags()
end

--------------------------------------------------------------------------------
-- Construção & Atualização da Barra Clássica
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
    bgFill:SetVertexColor(0.05, 0.05, 0.06, 0.90)
    bgFill:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -XP_H)
    bgFill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 0)

    local artH = BAR_H - XP_H
    local slices = {
        { x = 0,   w = 256, u0 = 0.00, u1 = 1.0, v0 = 0.75 + 10/256, v1 = 1.00 },
        { x = 256, w = 256, u0 = 0.00, u1 = 1.0, v0 = 0.50 + 10/256, v1 = 0.75 },
        { x = 512, w = 256, u0 = 0.15, u1 = 1.0, v0 = 0.25 + 10/256, v1 = 0.50 },
        { x = 768, w = 256, u0 = 0.00, u1 = 1.0, v0 = 10/256,        v1 = 0.25 },
    }
    for i, s in ipairs(slices) do
        local t = frame:CreateTexture(nil, "BACKGROUND")
        t:SetTexture("Interface\\MainMenuBar\\UI-MainMenuBar-Dwarf")
        t:SetTexCoord(s.u0, s.u1, s.v0, s.v1)
        t:SetSize(s.w, artH)
        t:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", s.x, 0)
        artSlices[i] = { tex = t, u0 = s.u0, u1 = s.u1, v0 = s.v0, v1 = s.v1 }
    end

    -- Ornamentos nas extremidades (Paladino ou Grifos). Ficam acima da pedra da
    -- barra e abaixo dos botões: assim a peça se encaixa na ponta da barra (o
    -- começo dela some atrás do primeiro/último botão) em vez de flutuar ao lado.
    local capHolder = CreateFrame("Frame", nil, frame)
    capHolder:SetAllPoints(frame)
    capHolder:SetFrameLevel(frame:GetFrameLevel() + 1)

    gryphonL = capHolder:CreateTexture(nil, "OVERLAY")
    gryphonR = capHolder:CreateTexture(nil, "OVERLAY")

    BuildXPBar(frame)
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

local function ApplyEndCaps(db, L)
    if not (frame and gryphonL and gryphonR) then return end
    -- Módulos separados: as asas laterais (pontas da barra) somem; sobram os
    -- botões e a pedra da barra para posicionar cada módulo livremente.
    if BlizzBar.IsDetached() then
        gryphonL:Hide()
        gryphonR:Hide()
        return
    end
    gryphonL:Show()
    gryphonR:Show()
    local mode = (db and db.blizzEndCap) or "paladin"
    local usePaladin = (mode == "paladin")
    if mode == "auto" then
        local _, cls = UnitClass("player")
        usePaladin = (cls == "PALADIN")
    end

    local bodyH = (L and L.artH) or (BAR_H - XP_H)
    local capH, capW, tex, u0, u1, v0, v1
    if usePaladin then
        -- A arte do Paladino ocupa só 236x172 de um arquivo 256x256 (31% de
        -- vazio em cima). Desenhar o arquivo inteiro deixava a peça menor e
        -- "flutuando"; o recorte faz o desenho encostar na barra.
        capH = floor(min(112, max(64, bodyH * 1.7)) + 0.5)
        capW = floor(capH * (236 / 172) + 0.5)
        tex  = Azaath.media.path .. "ActionBar\\PaladinEndCap"
        u0, u1, v0, v1 = 10 / 256, 246 / 256, 80 / 256, 252 / 256
    else
        local mainH = (L and L.mainH) or BAR_H
        local capScale = min(1.25, max(0.85, mainH / BAR_H))
        capH = floor(112 * capScale + 0.5)
        capW = capH
        tex  = "Interface\\MainMenuBar\\UI-MainMenuBar-EndCap-Dwarf"
        u0, u1, v0, v1 = 0, 1, 0, 1
    end

    -- Sobrepõe a moldura (a barra cobre a parte de dentro da peça) e alinha a
    -- base do ornamento com a base da barra.
    local overlap = floor(bodyH * 0.65 + 0.5)

    gryphonL:SetTexture(tex)
    gryphonL:SetTexCoord(u0, u1, v0, v1)
    gryphonL:SetSize(capW, capH)
    gryphonL:ClearAllPoints()
    gryphonL:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", overlap, -4)

    gryphonR:SetTexture(tex)
    gryphonR:SetTexCoord(u1, u0, v0, v1)
    gryphonR:SetSize(capW, capH)
    gryphonR:ClearAllPoints()
    gryphonR:SetPoint("BOTTOMLEFT", frame, "BOTTOMRIGHT", -overlap, -4)
end

local function ComputeLayout(db)
    db = db or (Azaath.db and Azaath.db.actionbars) or {}
    local detached = (db.blizzAttached == false)
    local btnSz = (db.blizzBtnSize and db.blizzBtnSize > 0) and db.blizzBtnSize or BTN_SIZE
    btnSz = max(24, min(64, floor(btnSz + 0.5)))
    local btnGap = (btnSz <= 36) and max(3, floor(btnSz / 6 + 0.5)) or 6

    local cols = (db.blizzCols and db.blizzCols > 0) and db.blizzCols or 12
    cols = max(4, min(12, floor(cols + 0.5)))
    local rows = math.ceil(12 / cols)

    local bar1W = cols * btnSz + (cols - 1) * btnGap
    local bar1H = rows * btnSz + (rows - 1) * btnGap

    -- Utilidades: micromenu + chaveiro + bolsas numa fileira só, logo depois dos
    -- 12 botões (disposição original). A barra cresce para caber; empilhar em
    -- duas fileiras só quando a barra 1 está quebrada em colunas (cols < 12).
    local padL = (btnSz == BTN_SIZE and cols == 12) and 8 or 22
    local padMid, padR = 12, 16
    local oneRowUtilW = (11 * MICRO_W + 10 * MICRO_GAP) + 7 + BAG_W_ONE
    local oneRowMinW = padL + bar1W + padMid + oneRowUtilW + padR

    local stackMicroW, stackMicroH, stackMicroGap = 19, 20, 0.5
    local stackBagSz, stackBagGap, stackKrW = 20, 3, 20
    local stackPadV = 4
    if bar1H >= 46 then
        stackMicroW, stackMicroH, stackMicroGap = 21, 25, 1
        stackBagSz, stackBagGap, stackKrW = 24, 4, 24
        stackPadV = 8
    end
    if bar1H >= 64 then
        stackMicroW, stackMicroH, stackMicroGap = 22, 28, 1
        stackBagSz, stackBagGap, stackKrW = 28, 4, 28
        stackPadV = 10
    end
    local stackUtilW = max(11 * stackMicroW + 10 * stackMicroGap, stackKrW + 4 + 5 * stackBagSz + 4 * stackBagGap)
    local stackUtilH = stackBagSz + 2 + stackMicroH
    local stackMinW = padL + bar1W + 12 + stackUtilW + padR

    local customW = (db.blizzWidth and db.blizzWidth > 0) and db.blizzWidth or nil
    -- Separado: micromenu e bolsas saem da arte da barra, então ela pode
    -- encolher até caber só a barra 1 (o padrão de 1024 continua igual).
    local utilStacked = (not detached) and (cols < 12)
    local neededW = detached and (padL + bar1W + padR)
        or (utilStacked and stackMinW or oneRowMinW)
    -- Sem largura escolhida, separar não muda a arte de tamanho (só some as asas).
    local baseW = (detached and max(BAR_W, oneRowMinW)) or BAR_W
    local reqW = max(customW or baseW, neededW)
    reqW = max(neededW, min(1400, floor(reqW + 0.5)))

    local padBody = (btnSz == BTN_SIZE and rows == 1 and not utilStacked) and 8 or 10
    local artH = utilStacked and max(bar1H + padBody, stackUtilH + stackPadV, 44) or max(bar1H + padBody, 44)
    local mainW = reqW
    local mainH = artH + XP_H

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

-- Tamanhos de fábrica dos módulos soltos (usados pelas alças do editor).
function BlizzBar.GetUtilitySize(key)
    if key == "micro" then
        return 11 * MICRO_W + 10 * MICRO_GAP, MICRO_H
    end
    return BAG_W_ONE, BAG_SIZE
end

-- Deslocamento equivalente (relativo à base do AzaathUIRoot) que reproduz a
-- posição atual do frame: a alça começa exatamente onde o módulo está.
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

-- Ao separar os módulos, congela cada um na posição em que está: a partir
-- daí são livres (arrastar a barra 1 não leva mais micromenu/bolsas junto).
-- Só captura quem ainda não tem posição própria; quem já foi arrastado mantém
-- a posição salva.
function BlizzBar.DetachModules()
    local ab = Azaath.db and Azaath.db.actionbars
    if not ab then return end
    -- Guarda as medidas acopladas: enquanto separado, mexer na barra 1 altera
    -- blizzWidth/blizzBtnSize/blizzCols/scale no banco, e ao acoplar de novo
    -- tudo precisa voltar exatamente ao tamanho que estava antes.
    ab.blizzAttachedSize = {
        width = ab.blizzWidth or 0,
        btn = ab.blizzBtnSize or 0,
        cols = ab.blizzCols or 0,
        scale = (ab.scale and ab.scale > 0) and ab.scale or 1,
    }
    local function Capture(cfg, f)
        if not (cfg and f) or not f:IsShown() then return end
        if not cfg.customPos then
            cfg.offsetX, cfg.offsetY = BlizzBar.GetRootOffset(f)
            cfg.customPos = true
        end
        -- Congela também a escala: mexer na escala da barra 1 depois não
        -- redimensiona mais os módulos que já foram separados.
        if not cfg.scaleCustom then
            local sc = ab.scale
            cfg.scale = (sc and sc > 0) and sc or 1
            cfg.scaleCustom = true
        end
    end
    local L = BlizzBar.ComputeLayout(ab)
    -- Colunas que as barras 2-4 realmente usam acopladas (12 quando cabe).
    local utilCols = (12 * L.btnSz + 11 * L.btnGap + 16 <= L.mainW) and 12 or L.cols
    for id = 2, 4 do
        local cfg = ab["bar" .. id]
        local f = _G["AzaathUIBar" .. id]
        if cfg and f and f:IsShown() then
            Capture(cfg, f)
            -- Tamanho e colunas atuais ficam próprios de cada barra solta:
            -- mexer na barra 1 depois não redimensiona as outras.
            if not (cfg.buttonSize and cfg.buttonSize > 0) then cfg.buttonSize = L.btnSz end
            if not (cfg.cols and cfg.cols > 0) then cfg.cols = utilCols end
        end
    end
    Capture(ab.blizzMicro, microFrame)
    Capture(ab.blizzBags, bagFrame)
end

-- Ao voltar a acoplar, restaura as medidas que a barra tinha antes de separar
-- e descarta os tamanhos/escalas próprios dos módulos soltos. As posições
-- (`customPos`) ficam guardadas para a próxima vez que separar.
function BlizzBar.AttachModules()
    local ab = Azaath.db and Azaath.db.actionbars
    if not ab then return end
    local s = ab.blizzAttachedSize
    if type(s) == "table" then
        ab.blizzWidth = s.width or 0
        ab.blizzBtnSize = s.btn or 0
        ab.blizzCols = s.cols or 0
        ab.scale = (s.scale and s.scale > 0) and s.scale or 1
    else
        -- Estado separado antigo, sem a foto do tamanho acoplado: volta ao
        -- tamanho de fábrica (é o que corrige medidas erradas já salvas).
        ab.blizzWidth, ab.blizzBtnSize, ab.blizzCols, ab.scale = 0, 0, 0, 1
    end
    for id = 2, 4 do
        local b = ab["bar" .. id]
        if b then
            b.buttonSize = 0
            b.cols = 0
            b.scale = 1
            b.scaleCustom = false
        end
    end
    for _, key in ipairs({ "blizzMicro", "blizzBags" }) do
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
        keyRing:SetSize(krW, sz)
        keyRing:ClearAllPoints()
        keyRing:SetPoint("BOTTOMLEFT", bagFrame, "BOTTOMLEFT", 0, 0)
        if keyRing.border then keyRing.border:SetSize(bd, bd) end
    end
    local bagsX = krW + (krGap or 8)
    for idx, b in ipairs(bagButtons) do
        b:SetSize(sz, sz)
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", bagFrame, "BOTTOMLEFT", bagsX + (idx - 1) * (sz + gap), 0)
        if b.border then b.border:SetSize(bd, bd) end
    end
end

local function PlaceUtilityModule(f, cfg, main, defX, defY, L)
    if not f then return end
    -- Sem escala própria, o módulo acompanha a escala da barra (como quando
    -- está acoplado); a roda do mouse no editor marca scaleCustom.
    local detached = BlizzBar.IsDetached()
    local sc = 1
    if detached then
        sc = (cfg and cfg.scaleCustom and cfg.scale and cfg.scale > 0) and cfg.scale or (L.ms or 1)
    end
    if detached then
        SetFrameParent(f, Azaath.root)
        f:SetScale(sc)
        f:ClearAllPoints()
        if cfg and cfg.customPos then
            f:SetPoint("BOTTOM", Azaath.root, "BOTTOM", cfg.offsetX or 0, cfg.offsetY or 0)
            if Azaath.ClampToScreen then Azaath.ClampToScreen(f) end
        else
            -- Solto, mas ainda preso à arte até ser arrastado.
            local k = (L.ms or 1) / sc
            f:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", defX * k, defY * k)
        end
        f:SetFrameLevel(30)
    else
        SetFrameParent(f, main)
        f:SetScale(1)
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", defX, defY)
        f:SetFrameLevel(main:GetFrameLevel() + 6)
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

-- Micromenu e bolsas: acoplados à arte (como sempre) ou soltos, com posição
-- própria guardada em actionbars.blizzMicro / actionbars.blizzBags.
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
        local bagTotalW = UtilityBagWidth(bSz, bGap, krW, 4)
        local stackH = bSz + 2 + mH
        local baseY = max(3, floor((L.artH - stackH) * 0.5))
        local utilRight = L.mainW - L.padR
        LayoutMicroButtons(mW, mH, mGap)
        LayoutBagButtons(bSz, bGap, krW, 4)
        PlaceUtilityModule(microFrame, { scale = 1 }, main, utilRight - microTotalW, baseY + bSz + 2, L)
        PlaceUtilityModule(bagFrame, { scale = 1 }, main, utilRight - bagTotalW, baseY, L)
        return
    end

    LayoutMicroButtons(MICRO_W, MICRO_H, MICRO_GAP)
    LayoutBagButtons(BAG_SIZE, BAG_GAP, KR_W, 8)
    local utilRight = L.mainW - 16
    local bagsX = utilRight - BAG_W_ONE
    local microX = bagsX - 7 - microW
    local utilY = max(5, floor((L.artH - MICRO_H) * 0.5))
    PlaceUtilityModule(microFrame, microCfg, main, microX, utilY, L)
    PlaceUtilityModule(bagFrame, bagCfg, main, bagsX, utilY, L)
end

local function LayoutMainFrame(db)
    local main = BuildMainFrame()
    local L = ComputeLayout(db)
    lastLayout = L

    main:SetSize(L.mainW, L.mainH)
    ApplyEndCaps(db, L)

    -- Arte de pedra: só usa os divisores embutidos no formato clássico 1024x53 (12 cols, 36px, 1 linha);
    -- ao redimensionar usa o trecho limpo de pedra para não criar linhas desalinhadas atrás dos botões.
    if L.cols == 12 and L.btnSz == BTN_SIZE and not L.utilStacked and L.mainW >= 900 then
        local leftW = min(L.mainW - 498, max(L.bar1W + 14, floor(L.mainW * 0.5)))
        local rightW = L.mainW - leftW
        local widths = { leftW * 0.5, leftW * 0.5, rightW * 0.5, rightW * 0.5 }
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
            s.tex:SetTexCoord(0.18, 0.85, 0.25 + 10 / 256, 0.50)
            s.tex:SetSize(max(1, sliceW), L.artH)
            s.tex:ClearAllPoints()
            s.tex:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", (i - 1) * sliceW, 0)
        end
    end

    -- 20 divisões da barra de XP acompanham a largura atual
    local segW = (L.mainW - 8) / 20
    for i = 1, 19 do
        local div = xpDivs[i]
        if div then
            div:ClearAllPoints()
            div:SetPoint("LEFT", xpBg, "LEFT", floor(i * segW + 0.5), 0)
        end
    end

    if pageHolder then
        pageHolder:SetFrameLevel(main:GetFrameLevel() + 14)
        pageHolder:ClearAllPoints()
        local px = (L.padL >= 20) and 3 or -15
        pageHolder:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", px, max(3, floor((L.artH - 40) * 0.5) + 1))
    end

    LayoutUtilityModules(main, L)

    return main, L
end

function BlizzBar.Hide()
    if frame then frame:Hide() end
    if microFrame then microFrame:Hide() end
    if bagFrame then bagFrame:Hide() end
end

function BlizzBar.GetAnchorFrames(count, bars)
    local main = frame or BuildMainFrame()
    local L2 = lastLayout or ComputeLayout()
    if count <= 1 or not (bars and bars[2]) then
        return {
            stance = { frame = main, point = "BOTTOMLEFT",  relPoint = "TOPLEFT",  x = L2.padL or 8, y = 6 },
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
        -- Com a barra 4, a postura vai acima dela (que fica acima da 2); o pet
        -- continua acima da 3 quando ela está à direita.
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

-- Posiciona as 3 barras de ação do Azaath dentro/acima da arte clássica.
function BlizzBar.PlaceBar(bar, id, db)
    local main, L
    if id == 1 or not lastLayout or not frame then
        main, L = LayoutMainFrame(db)
        local sc = (db.scale and db.scale > 0) and db.scale or 1
        local b1cfg = db.bar1 or {}
        local ox = b1cfg.offsetX or 0
        local oy = b1cfg.offsetY or 0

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
    if id == 1 then
        useCols, useRows = L.cols, L.rows
    elseif detached then
        -- Barra solta: cada uma tem o próprio tamanho de botão e colunas.
        btnSz = (bcfg.buttonSize and bcfg.buttonSize > 0) and max(24, min(64, floor(bcfg.buttonSize + 0.5))) or btnSz
        btnGap = (btnSz <= 36) and max(3, floor(btnSz / 6 + 0.5)) or 6
        useCols = (bcfg.cols and bcfg.cols > 0) and max(1, min(12, floor(bcfg.cols + 0.5))) or L.cols
        useRows = math.ceil(12 / useCols)
    else
        if 12 * btnSz + 11 * btnGap + 16 <= L.mainW then
            useCols, useRows = 12, 1
        else
            useCols, useRows = L.cols, L.rows
        end
    end

    local barW = useCols * btnSz + (useCols - 1) * btnGap
    local barH = useRows * btnSz + (useRows - 1) * btnGap

    if detached and id >= 2 then
        local bsc = (bcfg.scaleCustom and bcfg.scale and bcfg.scale > 0) and bcfg.scale or sc
        local k = (L.ms or 1) / bsc
        bar:SetScale(bsc)
        bar:SetWidth(barW)
        bar:SetHeight(barH)
        bar:ClearAllPoints()
        if bcfg.customPos then
            bar:SetPoint("BOTTOM", Azaath.root, "BOTTOM", bcfg.offsetX or 0, bcfg.offsetY or 0)
        else
            -- Separada, mas na posição acoplada até o usuário arrastar.
            local sideBySide = (L.padL + 2 * L.bar1W + btnGap <= L.mainW)
            local x, y = L.padL, 5
            if id == 3 and sideBySide then
                x = L.padL + L.bar1W + btnGap
            elseif id == 3 then
                y = 5 + L.bar1H + btnGap
            elseif id == 4 then
                y = sideBySide and (5 + L.bar1H + btnGap) or (5 + 2 * (L.bar1H + btnGap))
            end
            bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", x * k, y * k)
        end
        bar:SetFrameLevel(main:GetFrameLevel() + 5)
        if bcfg.customPos and Azaath.ClampToScreen then Azaath.ClampToScreen(bar) end
    else
        bar:SetScale(sc)
        bar:SetWidth(barW)
        bar:SetHeight(barH)
        bar:ClearAllPoints()
        if id == 1 then
            local b1y = max(4, floor((L.artH - barH) * 0.5))
            bar:SetPoint("BOTTOMLEFT", main, "BOTTOMLEFT", L.padL, b1y)
        elseif id == 2 then
            L.bar2W = barW
            L.bar2H = barH
            bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL, 5)
        elseif id == 3 then
            local sideBySide = (L.padL + 2 * barW + btnGap <= L.mainW)
            L.bar3Stacked = not sideBySide
            L.bar3H = barH
            if sideBySide then
                bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL + barW + btnGap, 5)
            else
                local b2h = L.bar2H or barH
                bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL, 5 + b2h + btnGap)
            end
        else
            -- barra 4: acima da barra 2 (3 está à direita dela); se a 3
            -- precisou empilhar, fica acima da 3.
            local y
            if L.bar3Stacked then
                y = 5 + (L.bar2H or barH) + btnGap + (L.bar3H or barH) + btnGap
            else
                y = 5 + (L.bar2H or barH) + btnGap
            end
            bar:SetPoint("BOTTOMLEFT", main, "TOPLEFT", L.padL, y)
        end
        bar:SetFrameLevel(main:GetFrameLevel() + 5)
    end

    if bar.buttons then
        for i, b in ipairs(bar.buttons) do
            local r, c = floor((i - 1) / useCols), (i - 1) % useCols
            b:SetSize(btnSz, btnSz)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", bar, "TOPLEFT", c * (btnSz + btnGap), -r * (btnSz + btnGap))
            BlizzBar.SkinButton(b, btnSz)
            b:Show()
        end
    end

    UpdateXP()
    UpdateBags()
    UpdatePageNumber()
    UpdateMicroExtras()
end
