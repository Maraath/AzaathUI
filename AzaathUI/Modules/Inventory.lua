--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Inventory.lua
    Inventário unificado (bolsas 0-4) reproduzindo o painel de inventário do
    Azaath, com as texturas de Media/Inventory (geradas por
    tools/media/generate-inventory-media.js a partir da captura de referência):

      * cabeçalho azul escovado com borda rasgada, título "I N V E N T Á R I O",
        busca escura com "?" dourado e "Ordenar" com relógio / estrela / triângulo
      * corpo quase preto com estrias, moldura escura e filete claro
      * seções em duas colunas (encaixe tipo "alvenaria", como no Azaath): título
        com hachura diagonal, contador, botão de seta (recolhe) e filete duplo
      * espaços: equipamento com fundo "de estúdio" e barra de durabilidade,
        materiais redondos, demais quadrados; raridade tinge o fundo;
        losango amarelo nos itens de missão
      * rodapé: dinheiro com os ícones de ouro, prata e cobre

    Diferenças propositais em relação ao Azaath (não existem no WoW): sem peso no
    cabeçalho, sem peso por seção e sem moedas extras no rodapé.

    Por que os cliques continuam seguros:
      * Cada botão fica dentro de um "suporte" com SetID(bolsa) e tem
        SetID(espaço); pegar, arrastar e dividir pilhas usam as funções de
        contêiner da Blizzard, como nas bolsas padrão.
      * Usar/equipar (clique direito) é protegido no cliente moderno: passa
        por um botão seguro sobreposto ("/use bolsa espaço"), ver secureUse.
      * Suporta tanto o cliente 3.3.5a quanto o motor 12.x / Camelot
        (C_Container e valores secretos).

    Como substitui as bolsas da Blizzard sem trocar funções globais:
      * Quando a Blizzard abre a janela de uma bolsa 0-4 ou a janela combinada,
        ela fica invisível e sem mouse (alpha 0) — continua "aberta" por baixo,
        então B, vendedor, botão de inventário etc. seguem funcionando.
        A nossa janela espelha esse estado (Sync / AnyBagOpen).
      * Bolsas do banco (5-11) e o chaveiro continuam com a janela padrão.

    Com o personagem aberto (módulo Character), a janela se encaixa à direita
    dele com altura fixa (M:Reposition). Bolsas abertas pelo jogo num
    vendedor/banco/correio abrem só o inventário, sem girar a câmera.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("Inventory")

local _G = _G
local ipairs, pairs, format, floor, min, max = ipairs, pairs, string.format, math.floor, math.min, math.max
-- Bolsas via Compat (C_Container no cliente moderno; globais na 3.3.5)
local API = Azaath.API
local GetContainerNumSlots, GetContainerItemInfo, GetContainerItemLink =
      API.GetContainerNumSlots, API.GetContainerItemInfo, API.GetContainerItemLink
local GetContainerItemCooldown, UseContainerItem = API.GetContainerItemCooldown, API.UseContainerItem
local PickupContainerItem, SplitContainerItem = API.PickupContainerItem, API.SplitContainerItem
local ShowContainerSellCursor = API.ShowContainerSellCursor
local GetContainerItemDurability = (_G.C_Container and C_Container.GetContainerItemDurability)
                                   or _G.GetContainerItemDurability

--------------------------------------------------------------------------------
-- Medidas do painel (unidades de UI)
--------------------------------------------------------------------------------
local PAD          = 26   -- recuo do conteúdo (a moldura rasgada ocupa ~12)
local HEADER_H     = 104  -- faixa azul até o filete
local BODY_TOP     = 12   -- respiro entre o filete e a primeira seção
local FOOTER_H     = 56   -- do filete do rodapé até a base do painel
local SECTION_HEAD = 24   -- título + filete duplo
local SECTION_GAP  = 14
local COL_GAP      = 16   -- entre as duas colunas de seções
local SPACING      = 4
local THROTTLE     = 0.1
local FIRST_BAG, LAST_BAG = 0, 4

-- Build() fica no limite de 60 upvalues do Lua 5.1; expor estas medidas no
-- módulo evita que mais um local vire upvalue e derrube o arquivo inteiro.
M.PAD, M.FOOTER_H, M.COL_GAP = PAD, FOOTER_H, COL_GAP

local function GetInvStyle()
    local inv = M.db or (Azaath.db and Azaath.db.inventory)
    if inv and inv.style == ("elv" .. "ui") then return "elegancy" end
    local s = Azaath.ResolveModuleStyle and Azaath.ResolveModuleStyle(inv) or (inv and inv.style)
    if s == "elegancy" or s == "azaath" or s == "blizzard" then return s end
    return "classic"
end

local function IsElegancyInv()
    return GetInvStyle() == "elegancy"
end

local function IsBlizzInv()
    return GetInvStyle() == "blizzard"
end

local function InvPad() return IsBlizzInv() and 12 or PAD end
local function InvHeaderH() return IsBlizzInv() and 86 or HEADER_H end
local function InvFooterH() return IsBlizzInv() and 36 or FOOTER_H end
local function InvBodyTop() return IsBlizzInv() and 6 or BODY_TOP end

local function TryAtlas(tex, atlas)
    if not (tex and atlas and _G.C_Texture and _G.C_Texture.GetAtlasInfo) then return false end
    local ok = pcall(function() return _G.C_Texture.GetAtlasInfo(atlas) end)
    if ok then
        local okSet = pcall(tex.SetAtlas, tex, atlas, false)
        if okSet then return true end
    end
    return false
end

local function HasTemplate(name)
    if not (_G.C_XMLUtil and _G.C_XMLUtil.GetTemplateInfo) then return false end
    local ok, info = pcall(_G.C_XMLUtil.GetTemplateInfo, name)
    return ok and info ~= nil
end

local function BagSilTex(bag)
    if bag and bag >= 1 and bag <= 4 then
        local invID = (_G.C_Container and _G.C_Container.ContainerIDToInventoryID and _G.C_Container.ContainerIDToInventoryID(bag))
            or (_G.ContainerIDToInventoryID and _G.ContainerIDToInventoryID(bag))
        local tex = invID and _G.GetInventoryItemTexture and _G.GetInventoryItemTexture("player", invID)
        if tex then return tex end
    elseif bag == 0 then
        return "Interface\\Buttons\\Button-Backpack-Up"
    end
    return "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag"
end

-- Cores amostradas da referência
local COL = {
    title    = { 0.88, 0.85, 0.77 },
    section  = { 0.86, 0.84, 0.76 },
    number   = { 0.90, 0.88, 0.82 },
    sortText = { 0.78, 0.78, 0.76 },
    iconOff  = { 0.60, 0.60, 0.58 },
    iconHov  = { 0.85, 0.85, 0.83 },
    sepHead  = { 0.27, 0.285, 0.28 },
    sepFoot  = { 0.17, 0.157, 0.137 },
    line1    = { 0.27, 0.27, 0.26 },
    line2    = { 0.16, 0.16, 0.15 },
    btn      = { 0.25, 0.25, 0.245 },
    btnHov   = { 0.32, 0.32, 0.315 },
    btnOff   = { 0.16, 0.16, 0.155 },
    searchBg = { 0.02, 0.055, 0.09 },
    searchBd = { 0.17, 0.20, 0.24 },
    durab    = { 0.66, 0.65, 0.65 },
    tabOn    = { 0.95, 0.90, 0.78 },
    tabOff   = { 0.50, 0.50, 0.48 },
    gold     = { 0.89, 0.78, 0.55 },
    text     = { 0.90, 0.88, 0.82 },
}

-- Ordem e nomes das seções
local CATEGORIES = {
    { key = "weapons",    pt = "Armas",        en = "Weapons",     label = "Armas" },
    { key = "armor",      pt = "Equipamento",  en = "Gear",        label = "Equipamento" },
    { key = "consumable", pt = "Consumíveis",  en = "Consumables", label = "Consumíveis" },
    { key = "materials",  pt = "Materiais",    en = "Materials",   label = "Materiais" },
    { key = "quest",      pt = "Missão",       en = "Quest",       label = "Missão" },
    { key = "misc",       pt = "Diversos",     en = "Misc",        label = "Diversos" },
    { key = "junk",       pt = "Lixo",         en = "Junk",        label = "Lixo" },
    { key = "free",       pt = "Espaço livre", en = "Free space",  label = "Espaço livre" },
}

-- Forma do espaço por seção (como no Azaath: equipamento com fundo claro,
-- recursos redondos, o resto quadrado escuro)
local SLOT_KIND = { weapons = "gear", armor = "gear", materials = "round" }

-- Botões de ordenação: relógio / estrela / triângulo (o peso do Azaath foi retirado)
local SORTS = {
    { key = "recent", tex = "SortClock", tipPt = "Mais recentes", tipEn = "Most Recent", tip = "Mais recentes",
      descPt = "Itens novos primeiro, depois a ordem das bolsas.", descEn = "New items first, then bag order.",
      desc = "Itens novos primeiro, depois a ordem das bolsas." },
    { key = "rarity", tex = "SortStar",  tipPt = "Raridade",      tipEn = "Rarity",      tip = "Raridade",
      descPt = "Maior raridade primeiro, depois por nome.",        descEn = "Highest rarity first, then by name.",
      desc = "Maior raridade primeiro, depois por nome." },
    { key = "level",  tex = "SortTier",  tipPt = "Nível do item", tipEn = "Item Level",  tip = "Nível do item",
      descPt = "Maior nível de item primeiro.",                    descEn = "Highest item level first.",
      desc = "Maior nível de item primeiro." },
}

-- Índices de GetAuctionItemClasses() na 3.3.5a (nomes vêm localizados do cliente):
-- 1 Arma, 2 Armadura, 3 Recipiente, 4 Consumível, 5 Glifo, 6 Mercadorias,
-- 7 Projétil, 8 Aljava, 9 Receita, 10 Gema, 11 Diversos, 12 Missão
local CLASS_INDEX_TO_CAT = {
    "weapons", "armor", "misc", "consumable", "misc", "materials",
    "weapons", "weapons", "misc", "materials", "misc", "quest",
}
local classToCat = {}

-- Cliente moderno: classe do item por ID (Enum.ItemClass), independe do idioma.
-- 0 Consumível, 1 Recipiente, 2 Arma, 3 Gema, 4 Armadura, 5 Reagente,
-- 6 Projétil, 7 Mercadorias, 8 Aprimoramento, 9 Receita, 11 Aljava,
-- 12 Missão, 13 Chave, 15 Diversos, 16 Glifo
local CLASS_ID_TO_CAT = {
    [0] = "consumable", [1] = "misc", [2] = "weapons", [3] = "materials", [4] = "armor",
    [5] = "materials", [6] = "weapons", [7] = "materials", [8] = "consumable", [9] = "misc",
    [11] = "weapons", [12] = "quest", [13] = "misc", [15] = "misc", [16] = "misc",
}

local TEX                 -- caminho de Media\Inventory\ (definido no OnEnable)
local fontSection         -- Cinzel Regular (títulos), com fallback
local ROUND_OK = false    -- o cliente tem MaskTexture (ícones redondos)

local frame, scroll, child, searchBox, moneyBox
local headerTex, bodyTex, footerTex
local sortButtons = {}
local holders = {}     -- [bag] = frame com SetID(bag)
local buttons = {}     -- [bag][slot] = botão
local headers = {}     -- pool de títulos de seção
local filter = ""
local dirty = true
local docked, dockHeight = false, nil -- encaixado ao lado do personagem (ver M:Reposition)
local UpdateViewTabs, AnyBagOpen, ReattachHovered, Rebuild

-- Cliente moderno: usar/vender item da bolsa é ação PROTEGIDA (chamar
-- C_Container.UseContainerItem do addon gera "ação bloqueada"). Um único
-- botão seguro (secureUse) é posto por cima do item sob o mouse, fora de
-- combate, com a macro "/use bolsa espaço" no clique direito. Ele fica preso
-- ao UIParent com posição absoluta: a janela do inventário continua sem
-- proteção (Show/Hide/SetPoint livres). Na 3.3.5 a chamada direta funciona.
local USE_SECURE = false
local secureUse
local toggleButton, bindOwner, lastBindingSig, combatDirty

M.TOGGLE_SNIPPET = [[
    local f = self:GetFrameRef("inv")
    if not f or not PlayerInCombat() then return end
    if f:IsShown() then f:Hide() else f:Show() end
]]

local function SetEscCloses(enabled)
    for i = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[i] == "AzaathUIInventory" then table.remove(UISpecialFrames, i) end
    end
    if enabled then tinsert(UISpecialFrames, "AzaathUIInventory") end
end

local function UpdateCombatBinding()
    if not (bindOwner and USE_SECURE and M.db and M.db.combatUse) then return end
    local keys, sig = {}, ""
    for _, cmd in ipairs({ "TOGGLEBACKPACK", "OPENALLBAGS" }) do
        local k1, k2 = GetBindingKey(cmd)
        if k1 and k1 ~= "" then keys[#keys + 1] = k1; sig = sig .. k1 .. "," end
        if k2 and k2 ~= "" then keys[#keys + 1] = k2; sig = sig .. k2 .. "," end
    end
    if sig == lastBindingSig then return end
    Azaath:RunOutOfCombat(function()
        lastBindingSig = sig
        ClearOverrideBindings(bindOwner)
        for _, key in ipairs(keys) do
            SetOverrideBindingClick(bindOwner, false, key, "AzaathUIInventoryToggle", "LeftButton")
        end
    end)
end

local function IsAuctionOpen()
    return (_G.AuctionHouseFrame and _G.AuctionHouseFrame:IsShown())
        or (_G.AuctionFrame and _G.AuctionFrame:IsShown())
end
-- Igual à bolsa da Blizzard: clique direito com o leilão aberto põe o item no slot de venda.
local function SendToAuction(bag, slot)
    local ahf = _G.AuctionHouseFrame
    if ahf and ahf:IsShown() and ahf.SetPostItem and _G.ItemLocation then
        local loc = ItemLocation:CreateFromBagAndSlot(bag, slot)
        local AH = _G.C_AuctionHouse
        if not (AH and AH.IsSellItemValid) or AH.IsSellItemValid(loc, true) then
            ahf:SetPostItem(loc)
        end
        return
    end
    local af = _G.AuctionFrame
    if af and af:IsShown() then
        if _G.AuctionFrameAuctions and not AuctionFrameAuctions:IsVisible() and _G.AuctionFrameTab_OnClick
           and _G.AuctionFrameTab3 then
            AuctionFrameTab_OnClick(AuctionFrameTab3)
        end
        ClearCursor()
        if PickupContainerItem then PickupContainerItem(bag, slot) end
        if _G.ClickAuctionSellItemButton then
            pcall(ClickAuctionSellItemButton, _G.AuctionsItemButton, "LeftButton")
        end
        if _G.AuctionsFrameAuctions_ValidateAuction then pcall(AuctionsFrameAuctions_ValidateAuction) end
        ClearCursor()
    end
end
local function IsBankOpen()
    local bf = _G.BankFrame
    return bf and bf:IsShown()
end

local function SafeNumber(v, fallback)
    if v == nil or Azaath.IsSecret(v) then return fallback end
    return v
end

local function SetColor(obj, c, a)
    if obj.SetTextColor then
        obj:SetTextColor(c[1], c[2], c[3], a or 1)
    else
        obj:SetVertexColor(c[1], c[2], c[3], a or 1)
    end
end

local function Text(parent, font, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local ok = pcall(fs.SetFont, fs, font or Azaath.media.fontTitleB, size, flags or "")
    if not ok or not fs:GetFont() then
        fs:SetFont("Fonts\\FRIZQT__.TTF", size, flags or "")
    end
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    if color then SetColor(fs, color) end
    return fs
end

local function SlotSize() return M.db.slotSize or 44 end
local function PerColumn() return max(2, floor((M.db.columns or 8) / 2)) end
local function ColumnWidth()
    local size = SlotSize()
    return PerColumn() * (size + SPACING) - SPACING
end

--------------------------------------------------------------------------------
-- Classificação
--------------------------------------------------------------------------------
local function BuildClassMap()
    if not GetAuctionItemClasses then return end -- cliente moderno usa classID
    local classes = { GetAuctionItemClasses() }
    for i, name in ipairs(classes) do
        classToCat[name] = CLASS_INDEX_TO_CAT[i] or "misc"
    end
end

local function Categorize(quality, itemType, classID)
    local q = SafeNumber(quality, 1)
    if q == 0 then return "junk" end
    if classID then return CLASS_ID_TO_CAT[classID] or "misc" end
    return classToCat[itemType or ""] or "misc"
end

local function IsNewItem(bag, slot)
    local CN = _G.C_NewItems
    if CN and CN.IsNewItem then
        local ok, res = pcall(CN.IsNewItem, bag, slot)
        return ok and res == true
    end
    return false
end

-- Marca info de missão: questStart = item que inicia missão ainda não aceita
-- (o "!" da mochila da Blizzard); itens de missão vão para a seção Missão.
local function ApplyQuestInfo(info, bag, slot)
    local isQuest, questID, isActive = API.GetContainerItemQuestInfo(bag, slot)
    local hasQuest = type(questID) == "number" and questID > 0
    info.questStart = hasQuest and not isActive
    if (isQuest or hasQuest) and info.cat ~= "junk" then info.cat = "quest" end
end

--------------------------------------------------------------------------------
-- Botões de item
--------------------------------------------------------------------------------
local function GetHolder(bag)
    local h = holders[bag]
    if not h then
        h = CreateFrame("Frame", nil, child)
        h:SetID(bag)
        h.bagID = bag
        h.GetBagID = function() return bag end
        h:SetAllPoints(child)
        holders[bag] = h
    end
    return h
end

-- Aplica a forma do espaço: "slot" (quadrado escuro), "gear" ou "round"
local function SetSlotKind(b, kind)
    if IsBlizzInv() then
        if b.azKind == "blizzard" then return end
        b.azKind = "blizzard"
        b.azBg:SetTexture(Azaath.media.blank)
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        if b.azInnerBg then b.azInnerBg:Show() end
        if b.azMask and b.azMasked then
            b.icon:RemoveMaskTexture(b.azMask)
            b.azHL:RemoveMaskTexture(b.azMask)
            b.azMasked = false
        end
        b.azDur:Hide()
        return
    end
    if IsElegancyInv() then
        if b.azKind == "elegancy" then return end
        b.azKind = "elegancy"
        b.azBg:SetTexture(Azaath.media.blank)
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        if b.azInnerBg then b.azInnerBg:Show() end
        if b.azMask and b.azMasked then
            b.icon:RemoveMaskTexture(b.azMask)
            b.azHL:RemoveMaskTexture(b.azMask)
            b.azMasked = false
        end
        b.azDur:Hide()
        return
    end
    if kind == "round" and not ROUND_OK then kind = "slot" end
    if b.azKind == kind then return end
    b.azKind = kind

    -- a skin Azaath (InventorySkin.lua) troca textura e recuo do ícone
    local inset = (M.SlotInset and M.SlotInset(kind)) or (kind == "gear" and 4) or (kind == "round" and 5) or 3
    b.azBg:SetTexture((M.SlotTex and M.SlotTex(kind))
        or TEX .. ((kind == "gear" and "SlotGear") or (kind == "round" and "SlotRound") or "Slot"))
    b.icon:ClearAllPoints()
    b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
    b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)

    if b.azMask then
        if kind == "round" and not b.azMasked then
            b.icon:AddMaskTexture(b.azMask)
            b.azHL:AddMaskTexture(b.azMask)
            b.azMasked = true
        elseif kind ~= "round" and b.azMasked then
            b.icon:RemoveMaskTexture(b.azMask)
            b.azHL:RemoveMaskTexture(b.azMask)
            b.azMasked = false
        end
    end
    if kind ~= "gear" then b.azDur:Hide() end
end

local function StyleItemButton(b)
    local media, size = Azaath.media, SlotSize()
    local name = b:GetName()
    b:SetWidth(size)
    b:SetHeight(size)

    -- remove a moldura clássica do template (se houver)
    local nt = b:GetNormalTexture()
    if nt then nt:SetTexture(nil) end

    -- fundo do espaço (textura Azaath, tingida pela raridade)
    b.azBg = b:CreateTexture(nil, "BACKGROUND")
    b.azBg:SetAllPoints(b)

    local innerBg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    innerBg:SetTexture(media.blank)
    innerBg:SetVertexColor(0.08, 0.08, 0.10, 0.94)
    innerBg:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    innerBg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    if not IsElegancyInv() and not IsBlizzInv() then innerBg:Hide() end
    b.azInnerBg = innerBg

    if IsBlizzInv() then
        local sil = b:CreateTexture(nil, "BACKGROUND", nil, 2)
        sil:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        sil:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        sil:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        sil:SetDesaturated(true)
        sil:SetVertexColor(0.45, 0.43, 0.40, 0.72)
        sil:Hide()
        b.azEmptySil = sil
    end

    -- ícone
    local icon = b.icon or _G[name .. "IconTexture"]
    if not icon then
        icon = b:CreateTexture(name .. "IconTexture", "BORDER")
    end
    b.icon = icon
    _G[name .. "IconTexture"] = icon
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    -- realce ao passar o mouse (camada HIGHLIGHT aparece sozinha)
    b.azHL = b:CreateTexture(nil, "HIGHLIGHT")
    b.azHL:SetTexture(media.blank)
    b.azHL:SetVertexColor(1, 1, 1, 0.10)
    b.azHL:SetAllPoints(icon)

    -- máscara redonda (materiais)
    if ROUND_OK then
        b.azMask = b:CreateMaskTexture()
        b.azMask:SetTexture(TEX .. "RoundMask", "CLAMPTOBLACKADDITIONAL", "CLAMPTOBLACKADDITIONAL")
        b.azMask:SetAllPoints(icon)
    end

    -- recarga
    local cd = b.Cooldown or _G[name .. "Cooldown"]
    if not cd then
        cd = CreateFrame("Cooldown", name .. "Cooldown", b, "CooldownFrameTemplate")
    end
    b.Cooldown = cd
    _G[name .. "Cooldown"] = cd
    cd:ClearAllPoints()
    cd:SetAllPoints(icon)

    b:SetPushedTexture(media.blank)
    local pushed = b:GetPushedTexture()
    if pushed then
        pushed:SetVertexColor(0, 0, 0)
        pushed:SetAlpha(0.35)
        pushed:SetAllPoints(icon)
    end

    -- textos acima da recarga
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints(b)
    top:SetFrameLevel(cd:GetFrameLevel() + 1)

    -- quantidade: numerais serifados limpos estilo Azaath (Cinzel Bold) no canto inferior direito
    local count = top:CreateFontString(name .. "Count", "OVERLAY", "GameFontNormal")
    b.Count = count
    _G[name .. "Count"] = count
    count:SetFont(media.fontTitleB, floor(size * 0.38 + 0.5), "")
    if not count:GetFont() then
        count:SetFont("Fonts\\FRIZQT__.TTF", floor(size * 0.38 + 0.5), "")
    end
    count:SetTextColor(1, 1, 1)
    count:SetShadowColor(0, 0, 0, 1)
    count:SetShadowOffset(1, -1)
    count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 2)

    -- nível do item (canto superior esquerdo, onde o Azaath mostra o "tier")
    b.azLevel = Text(top, media.fontTitleB, 11, COL.number)
    b.azLevel:SetPoint("TOPLEFT", b, "TOPLEFT", 5, -4)

    -- barra de durabilidade (equipamento), na base do fundo claro
    b.azDur = top:CreateTexture(nil, "OVERLAY")
    b.azDur:SetTexture(media.blank)
    b.azDur:SetHeight(2)
    b.azDur:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 4, 4)
    b.azDur:Hide()

    -- losango amarelo (item de missão)
    b.azBadge = top:CreateTexture(nil, "OVERLAY")
    b.azBadge:SetTexture(TEX .. "Badge")
    b.azBadge:SetWidth(floor(size * 0.42))
    b.azBadge:SetHeight(floor(size * 0.42))
    b.azBadge:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
    b.azBadge:Hide()

    -- cadeado: item trancado (Modules/InventoryLock.lua)
    b.azLock = top:CreateTexture(nil, "OVERLAY", nil, 3)
    b.azLock:SetTexture(Azaath.media.path .. "Inventory\\Lock")
    b.azLock:SetSize(floor(size * 0.34), floor(size * 0.34))
    b.azLock:SetPoint("TOPRIGHT", b, "TOPRIGHT", -3, -3)
    b.azLock:Hide()

    -- seta de melhoria (iLvl maior que o equipado)
    b.azUpgrade = top:CreateTexture(nil, "OVERLAY", nil, 4)
    b.azUpgrade:SetTexture(Azaath.media.path .. "MapUI\\ChevronDown")
    b.azUpgrade:SetTexCoord(0, 1, 1, 0)
    b.azUpgrade:SetSize(10, 10)
    b.azUpgrade:SetPoint("TOPRIGHT", b, "TOPRIGHT", -4, -4)
    b.azUpgrade:SetVertexColor(0.28, 0.95, 0.45)
    b.azUpgrade:Hide()

    -- "!" sobre o ícone: item que inicia missão (igual à mochila da Blizzard)
    b.azQuestBang = top:CreateTexture(nil, "OVERLAY", nil, 2)
    b.azQuestBang:SetTexture("Interface\\ContainerFrame\\UI-Icon-QuestBang")
    b.azQuestBang:SetPoint("TOPLEFT", b.icon, "TOPLEFT", 0, 0)
    b.azQuestBang:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", 0, 0)
    b.azQuestBang:Hide()

    -- número do botão "espaço livre"
    b.azFree = Text(top, media.fontTitleB, 16, COL.iconOff)
    b.azFree:SetPoint("CENTER", b, "CENTER", 0, 0)

    SetSlotKind(b, "slot")
end

-- Tooltip do item (anchor = o botão ou o botão seguro por cima dele)
local function ShowItemTooltip(anchor, bag, slot)
    local link = GetContainerItemLink(bag, slot)
    if not link then return end
    GameTooltip:SetOwner(anchor, "ANCHOR_LEFT")
    GameTooltip:SetBagItem(bag, slot)
    if IsModifiedClick("COMPAREITEMS") or GetCVarBool("alwaysCompareItems") then
        GameTooltip_ShowCompareItem(GameTooltip)
    end
    if MerchantFrame and MerchantFrame:IsShown() then
        if ShowContainerSellCursor then
            pcall(ShowContainerSellCursor, bag, slot)
        elseif SetCursor then
            pcall(SetCursor, "BUY_CURSOR")
        end
    else
        if not (SpellIsTargeting and SpellIsTargeting()) then
            ResetCursor()
        end
    end
    GameTooltip:Show()
end

-- Clique esquerdo (nada protegido): link no chat, provador, dividir, pegar
local function ItemLeftClick(b)
    local IL = Azaath.InventoryLock
    if IL and IL.mode then -- modo "Trancar item": o clique tranca/destrava
        if GetContainerItemInfo(b.bag, b.slot) then
            IL.Toggle(b.bag, b.slot)
            dirty = true
        end
        return
    end
    local link = GetContainerItemLink(b.bag, b.slot)
    -- Shift serve para link no chat E para dividir (como na Blizzard): só vira
    -- link quando há uma caixa de chat aberta; senão, abre o divisor de pilha
    if IsModifiedClick("CHATLINK") and link and ChatEdit_InsertLink(link) then
        return
    elseif IsModifiedClick("DRESSUP") and link then
        DressUpItemLink(link)
    elseif IsModifiedClick("SPLITSTACK") then
        local _, count, locked = GetContainerItemInfo(b.bag, b.slot)
        local c = SafeNumber(count, 1)
        if locked or not c or c < 2 then return end
        local ssf = _G.StackSplitFrame
        if ssf and ssf.OpenStackSplitFrame then -- cliente moderno (método do quadro)
            ssf:OpenStackSplitFrame(c, b, "BOTTOMRIGHT", "TOPRIGHT")
        elseif _G.OpenStackSplitFrame then
            _G.OpenStackSplitFrame(c, b, "BOTTOMRIGHT", "TOPRIGHT")
        end
    elseif SpellIsTargeting and SpellIsTargeting() then
        if not USE_SECURE then
            if UseContainerItem then UseContainerItem(b.bag, b.slot) end
        elseif UIErrorsFrame then
            UIErrorsFrame:AddMessage(
                InCombatLockdown() and Azaath.L("Em combate, finalize a mira fora da mochila.", "In combat, finish targeting outside the bag.")
                    or "Mova o cursor sobre o item e tente novamente.",
                1, 0.3, 0.3)
        end
    elseif PickupContainerItem then
        PickupContainerItem(b.bag, b.slot)
    end
end

--------------------------------------------------------------------------------
-- Botão seguro sobreposto (cliente moderno)
--------------------------------------------------------------------------------
local function DetachSecure()
    if not secureUse or InCombatLockdown() then return end
    local owner = secureUse.owner
    secureUse.owner, secureUse.mode = nil, nil
    secureUse:Hide()
    secureUse:ClearAllPoints()
    secureUse:SetAttribute("type1", nil)
    secureUse:SetAttribute("type2", nil)
    secureUse:SetAttribute("macrotext", nil)
    secureUse:SetAttribute("macrotext1", nil)
    secureUse:SetAttribute("macrotext2", nil)
    if owner and owner.UnlockHighlight then owner:UnlockHighlight() end
end

-- mode "item": clique direito = /use bolsa espaço; clique esquerdo/arrastar
--              seguem o código normal (PostClick / OnDragStart)
local function AttachSecure(owner, mode)
    if not secureUse or InCombatLockdown() or not owner:IsVisible() then return end
    local l, t = owner:GetLeft(), owner:GetTop()
    if not (l and t) then return end
    local s = owner:GetEffectiveScale() / secureUse:GetEffectiveScale()
    secureUse:ClearAllPoints()
    secureUse:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, t * s)
    secureUse:SetWidth(owner:GetWidth() * s)
    secureUse:SetHeight(owner:GetHeight() * s)
    secureUse.owner, secureUse.mode = owner, mode
    local macro = format("/use %d %d", owner.bag, owner.slot)
    local IL = Azaath.InventoryLock
    local lockBlock = IL and (IL.mode or (IL.MerchantOpen() and IL.IsLocked(owner.bag, owner.slot)))
    if lockBlock then
        -- modo de trancar ou item trancado no vendedor: o direito não usa/vende
        secureUse:SetAttribute("type1", nil)
        secureUse:SetAttribute("type2", nil)
        secureUse:SetAttribute("macrotext1", nil)
        secureUse:SetAttribute("macrotext2", nil)
    elseif SpellIsTargeting and SpellIsTargeting() then
        -- Com feitiço/item aguardando alvo (kit de armadura, encantamento, alimentar ajudante etc.),
        -- o clique esquerdo aplica no item e o direito cancela a mira de forma segura.
        secureUse:SetAttribute("type1", "macro")
        secureUse:SetAttribute("macrotext1", macro)
        secureUse:SetAttribute("type2", "macro")
        secureUse:SetAttribute("macrotext2", "/stopspelltarget")
    elseif IsAuctionOpen() then
        -- Com leilão aberto, direito deve levantar o item (PostClick faz PickupContainerItem).
        secureUse:SetAttribute("type1", nil)
        secureUse:SetAttribute("type2", nil)
        secureUse:SetAttribute("macrotext1", nil)
        secureUse:SetAttribute("macrotext2", nil)
    else
        secureUse:SetAttribute("type1", nil)
        secureUse:SetAttribute("type2", "macro")
        secureUse:SetAttribute("macrotext1", nil)
        secureUse:SetAttribute("macrotext2", macro)
    end
    secureUse:SetAttribute("macrotext", macro)
    secureUse:Show()
end

local function CreateSecureUse()
    local o = CreateFrame("Button", "AzaathUIInventoryUse", UIParent, "SecureActionButtonTemplate")
    o:SetFrameStrata("DIALOG")
    o:RegisterForClicks("AnyUp", "AnyDown")
    o:SetAttribute("useOnKeyDown", false) -- age só ao soltar o botão
    o:RegisterForDrag("LeftButton")
    o:Hide()

    o:SetScript("OnEnter", function(self)
        local owner = self.owner
        if not owner then return end
        if owner.LockHighlight then owner:LockHighlight() end
        ShowItemTooltip(self, owner.bag, owner.slot)
    end)
    o:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not (SpellIsTargeting and SpellIsTargeting()) then
            ResetCursor()
        end
        DetachSecure()
    end)

    o:SetScript("PreClick", function(self, button, down)
        if down then return end
        self._hadType1 = (self:GetAttribute("type1") ~= nil)
        self._hadType2 = (self:GetAttribute("type2") ~= nil)
    end)

    o:SetScript("PostClick", function(self, button, down)
        if down then return end -- o RegisterForClicks também entrega o "apertar"
        local hadType1, hadType2 = self._hadType1, self._hadType2
        self._hadType1, self._hadType2 = nil, nil
        local owner = self.owner
        if not owner then return end
        if self.mode == "item" then
            if button == "LeftButton" and not hadType1 then
                ItemLeftClick(owner)
            elseif button == "RightButton" and not hadType2 then
                if IsAuctionOpen() then
                    SendToAuction(owner.bag, owner.slot)
                elseif not USE_SECURE and SpellIsTargeting and SpellIsTargeting() then
                    if SpellStopTargeting then pcall(SpellStopTargeting) end
                end
            end
            if self:IsShown() and self.owner and not InCombatLockdown() then
                AttachSecure(self.owner, self.mode)
            end
        end
    end)

    pcall(o.RegisterEvent, o, "CURRENT_SPELL_CAST_CHANGED")
    pcall(o.RegisterEvent, o, "CURSOR_CHANGED")
    pcall(o.RegisterEvent, o, "SPELL_UPDATE_USABLE")
    o:SetScript("OnEvent", function(self)
        if self:IsShown() and self.owner and not InCombatLockdown() then
            AttachSecure(self.owner, self.mode)
        else
            ReattachHovered()
        end
    end)

    o:SetScript("OnDragStart", function(self)
        local owner = self.owner
        if self.mode == "item" and owner and PickupContainerItem then
            PickupContainerItem(owner.bag, owner.slot)
        end
    end)
    o:SetScript("OnReceiveDrag", function(self)
        local owner = self.owner
        if self.mode == "item" and owner and PickupContainerItem then
            PickupContainerItem(owner.bag, owner.slot)
        end
    end)
    secureUse = o
end

ReattachHovered = function()
    if not (USE_SECURE and secureUse and frame and frame:IsVisible() and scroll and scroll:IsMouseOver()) then return end
    if InCombatLockdown() then return end
    for _, list in pairs(buttons) do
        for _, b in pairs(list) do
            if b:IsVisible() and b:IsMouseOver() then
                AttachSecure(b, "item")
                if secureUse:IsShown() and b.LockHighlight then b:LockHighlight() end
                return
            end
        end
    end
end

-------------------------------------------------------------------------------
-- "Usar itens da mochila em combate" (inventory.combatUse)
-------------------------------------------------------------------------------
-- O secureUse é um botão só, preso ao UIParent por posição absoluta: em combate
-- ele não pode ser reposicionado e por isso o clique direito na mochila avisava
-- "use o item pela barra de ações". Com a opção ligada, cada espaço ganha um
-- botão seguro FIXO (filho do próprio espaço, com a macro "/use bolsa espaço"
-- já gravada) que o gerenciador de estado seguro do cliente mostra só em
-- combate. Fora de combate ele fica oculto e tudo continua como antes.
function M.CreateCombatUse(b)
    local inv = Azaath.db and Azaath.db.inventory
    if not (USE_SECURE and inv and inv.combatUse) then return end
    if b.azCombatUse or not _G.RegisterStateDriver then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then return end
    local o = CreateFrame("Button", nil, b, "SecureActionButtonTemplate")
    o:SetAllPoints(b)
    o:SetFrameLevel(b:GetFrameLevel() + 6)
    o:SetAttribute("useOnKeyDown", false)
    o:SetAttribute("type2", "macro")
    o:SetAttribute("macrotext2", format("/use %d %d", b.bag, b.slot))
    o:RegisterForClicks("AnyUp")
    o:RegisterForDrag("LeftButton")
    o:SetScript("OnEnter", function(self)
        if b.LockHighlight then b:LockHighlight() end
        ShowItemTooltip(self, b.bag, b.slot)
    end)
    o:SetScript("OnLeave", function()
        GameTooltip:Hide()
        if b.UnlockHighlight then b:UnlockHighlight() end
        if not (SpellIsTargeting and SpellIsTargeting()) then ResetCursor() end
    end)
    o:SetScript("PostClick", function(self, button, down)
        if down or button ~= "LeftButton" then return end
        ItemLeftClick(b) -- esquerdo (link, dividir, arrastar) segue o botão normal
    end)
    o:SetScript("OnDragStart", function()
        if PickupContainerItem then PickupContainerItem(b.bag, b.slot) end
    end)
    o:SetScript("OnReceiveDrag", function()
        if PickupContainerItem then PickupContainerItem(b.bag, b.slot) end
    end)
    o:Hide()
    if pcall(_G.RegisterStateDriver, o, "visibility", "[combat] show; hide") then
        b.azCombatUse = o
    end
end

local function GetButton(bag, slot)
    buttons[bag] = buttons[bag] or {}
    local b = buttons[bag][slot]
    if not b then
        b = CreateFrame("Button", format("AzaathUIInvBag%dSlot%d", bag, slot), GetHolder(bag))
        b:SetID(slot)
        b.bag = bag
        b.bagID = bag
        b.slot = slot
        b.slotID = slot
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnEnter", function(self)
            ShowItemTooltip(self, self.bag, self.slot)
            -- cliente moderno: o botão seguro assume este espaço (usar/vender)
            if USE_SECURE then AttachSecure(self, "item") end
            -- espaço criado em combate ganha o botão fixo na próxima vez que o
            -- mouse passar por ele fora de combate
            if not self.azCombatUse then M.CreateCombatUse(self) end
        end)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
            if not (SpellIsTargeting and SpellIsTargeting()) then
                ResetCursor()
            end
        end)
        b:SetScript("OnClick", function(self, mouseButton)
            if mouseButton ~= "RightButton" then
                ItemLeftClick(self)
            elseif Azaath.InventoryLock and (Azaath.InventoryLock.mode
                    or Azaath.InventoryLock.BlockSell(self.bag, self.slot)) then
                return
            elseif not USE_SECURE then
                if UseContainerItem then UseContainerItem(self.bag, self.slot) end
            elseif IsAuctionOpen() then
                SendToAuction(self.bag, self.slot)
            elseif IsBankOpen() then
                if PickupContainerItem then PickupContainerItem(self.bag, self.slot) end
            elseif InCombatLockdown() and UIErrorsFrame then
                -- em combate o botão seguro não pode ser reposicionado
                UIErrorsFrame:AddMessage(Azaath.L("Em combate, use o item pela barra de ações.", "In combat, use the item from your action bar."), 1, 0.3, 0.3)
            end
        end)
        b:SetScript("OnDragStart", function(self)
            if PickupContainerItem then
                PickupContainerItem(self.bag, self.slot)
            end
        end)
        b:SetScript("OnReceiveDrag", function(self)
            if PickupContainerItem then
                PickupContainerItem(self.bag, self.slot)
            end
        end)
        b.SplitStack = function(button, split)
            if SplitContainerItem then
                SplitContainerItem(button.bag, button.slot, split)
            end
        end
        StyleItemButton(b)
        M.CreateCombatUse(b)
        buttons[bag][slot] = b
    end
    return b
end

-- Pré-cria os botões de uso em combate fora de combate para que todos os espaços
-- já estejam prontos mesmo se o jogador nunca tiver aberto a mochila antes.
local function EnsureCombatUseButtons()
    if not (USE_SECURE and M.db and M.db.combatUse) then return end
    if _G.InCombatLockdown and _G.InCombatLockdown() then return end
    for bag = FIRST_BAG, LAST_BAG do
        local n = GetContainerNumSlots(bag) or 0
        for slot = 1, n do
            local b = GetButton(bag, slot)
            if b and not b.azCombatUse then
                M.CreateCombatUse(b)
            end
        end
    end
    if frame and not frame.azInitialLayout then
        frame.azInitialLayout = true
        M:Reposition()
        Rebuild()
    end
end

local function UpdateCooldown(b, bag, slot)
    local cd = b.Cooldown or _G[b:GetName() .. "Cooldown"]
    if not cd then return end
    local start, duration, enable = GetContainerItemCooldown(bag, slot)
    if Azaath.AnySecret(start, duration, enable) then
        cd:Hide()
        return
    end
    if Azaath.IsOn(enable) and start and start > 0 and duration > 0 then
        cd:SetCooldown(start, duration)
        cd:Show()
    else
        cd:Hide()
    end
end

-- Em combate, atualiza apenas ícones/quantidades/recargas sem mover nem ocultar botões.
local function UpdateCombatSlots()
    for bag = FIRST_BAG, LAST_BAG do
        local list = buttons[bag]
        if list then
            for slot, b in pairs(list) do
                if b:IsShown() then
                    local tex, count, locked = GetContainerItemInfo(bag, slot)
                    if tex then
                        if b.icon then
                            b.icon:SetTexture(tex)
                            b.icon:SetDesaturated(locked and true or false)
                            b.icon:Show()
                        end
                        if b.Count then
                            local cnt = SafeNumber(count, 0)
                            if cnt > 1 then
                                b.Count:SetText(cnt)
                                b.Count:Show()
                            else
                                b.Count:Hide()
                            end
                        end
                        UpdateCooldown(b, bag, slot)
                    else
                        if b.icon then b.icon:SetTexture(nil); b.icon:Hide() end
                        if b.Count then b.Count:Hide() end
                        local cd = b.Cooldown or _G[b:GetName() .. "Cooldown"]
                        if cd then cd:Hide() end
                        b.azDur:Hide()
                        b.azBadge:Hide()
                        b.azQuestBang:Hide()
                        b.azLevel:SetText("")
                        if b.azUpgrade then b.azUpgrade:Hide() end
                    end
                end
            end
        end
    end
end

-- Raridade: tinge o fundo (forte no equipamento, suave no resto)
local function SetQualityLook(b, quality, isQuest)
    local q = SafeNumber(quality, nil)
    if IsBlizzInv() then
        if isQuest then
            b.azBg:SetVertexColor(0.95, 0.78, 0.16, 1)
        elseif q and q >= 2 then
            local r, g, bl = Azaath.API.GetItemQualityColor(q)
            b.azBg:SetVertexColor(r or 1, g or 1, bl or 1, 1)
        elseif q == 1 then
            b.azBg:SetVertexColor(0.66, 0.66, 0.70, 0.95)
        elseif q == 0 then
            b.azBg:SetVertexColor(0.40, 0.40, 0.42, 0.95)
        else
            b.azBg:SetVertexColor(0.28, 0.28, 0.30, 0.95)
        end
        return
    end
    if IsElegancyInv() then
        if q and q >= 2 then
            local r, g, bl = Azaath.API.GetItemQualityColor(q)
            b.azBg:SetVertexColor(r or 1, g or 1, bl or 1, 1)
        elseif q == 0 then
            b.azBg:SetVertexColor(0.35, 0.35, 0.35, 1)
        else
            b.azBg:SetVertexColor(0.02, 0.02, 0.03, 1)
        end
        return
    end
    if q and q >= 2 then
        local r, g, bl = Azaath.API.GetItemQualityColor(q)
        r, g, bl = r or 1, g or 1, bl or 1
        local k = (M.QualityK and M.QualityK(b.azKind)) or ((b.azKind == "gear") and 0.7 or 0.45)
        b.azBg:SetVertexColor(1 + (r - 1) * k, 1 + (g - 1) * k, 1 + (bl - 1) * k)
    elseif q == 0 then
        b.azBg:SetVertexColor(0.72, 0.72, 0.72)
    else
        b.azBg:SetVertexColor(1, 1, 1)
    end
end

local function UpdateDurability(b, bag, slot)
    if b.azKind ~= "gear" or not GetContainerItemDurability then
        b.azDur:Hide()
        return
    end
    local cur, maxDur = GetContainerItemDurability(bag, slot)
    cur, maxDur = SafeNumber(cur, nil), SafeNumber(maxDur, nil)
    if not (cur and maxDur and maxDur > 0) then
        b.azDur:Hide()
        return
    end
    local ratio = max(0, min(1, cur / maxDur))
    b.azDur:SetWidth(max(1, (SlotSize() - 8) * ratio))
    if ratio <= 0.25 then
        b.azDur:SetVertexColor(0.85, 0.22, 0.18)
    else
        SetColor(b.azDur, COL.durab)
    end
    b.azDur:Show()
end

local EQUIP_SLOTS_MAP = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_BODY = { 4 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 },
    INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}

local function IsBagItemUpgrade(equipLoc, itemLvl)
    if not (equipLoc and itemLvl and itemLvl > 1) then return false end
    local slots = EQUIP_SLOTS_MAP[equipLoc]
    if not slots then return false end
    local minEquipped = 999999
    for _, s in ipairs(slots) do
        local eqLink = GetInventoryItemLink and GetInventoryItemLink("player", s)
        if eqLink then
            local _, _, _, eqLvl = Azaath.API.GetItemInfo(eqLink)
            eqLvl = SafeNumber(eqLvl, 0)
            if eqLvl < minEquipped then minEquipped = eqLvl end
        else
            minEquipped = 0
        end
    end
    return itemLvl > minEquipped
end

-- Preenche um botão com o item do espaço (bag, slot) de forma segura contra
-- nil child regions e secret values.
local function FillButton(b, bag, slot, info)
    SetSlotKind(b, SLOT_KIND[info.cat] or "slot")

    if b.icon then
        if info.texture then
            b.icon:SetTexture(info.texture)
            b.icon:Show()
        else
            b.icon:SetTexture(nil)
        end
        b.icon:SetDesaturated(info.locked and true or false)
    end

    local count = info.count
    if count and (Azaath.IsSecret(count) or count > 1) then
        b.Count:SetText(count)
        b.Count:Show()
    else
        b.Count:Hide()
    end

    if b.azEmptySil then b.azEmptySil:Hide() end
    SetQualityLook(b, info.quality, info.cat == "quest" or info.questStart)
    UpdateDurability(b, bag, slot)

    local lvl = SafeNumber(info.level, 0)
    local isGear = (info.cat == "weapons" or info.cat == "armor")
    local showLevel = M.db.showItemLevel and lvl > 1 and isGear
    b.azLevel:SetText(showLevel and lvl or "")
    if b.azUpgrade then
        local up = M.db.showUpgrade and isGear and IsBagItemUpgrade(info.equipLoc, lvl)
        b.azUpgrade:SetShown(up and true or false)
    end
    b.azFree:SetText("")
    if info.questStart then
        b.azQuestBang:Show(); b.azBadge:Hide()
    else
        b.azQuestBang:Hide()
        if info.cat == "quest" then b.azBadge:Show() else b.azBadge:Hide() end
    end
    local IL = Azaath.InventoryLock
    b.azLock:SetShown(IL and IL.IsLocked(bag, slot) or false)
    UpdateCooldown(b, bag, slot)
    b.azName = info.name and info.name:lower() or ""
    b.azCat = info.cat
end

--------------------------------------------------------------------------------
-- Títulos de seção: NOME ////////  12 [>]  + filete duplo
--------------------------------------------------------------------------------
local function SetArrow(h, collapsed)
    if collapsed then
        -- gira a seta 90° (aponta para baixo) e apaga: seção recolhida
        h.arrow:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
        h.arrow:SetVertexColor(0.6, 0.6, 0.6)
    else
        h.arrow:SetTexCoord(0, 1, 0, 1)
        h.arrow:SetVertexColor(0.85, 0.85, 0.85)
    end
end

--------------------------------------------------------------------------------
-- Desequipar Bolsa (Modo Bolsas)
--------------------------------------------------------------------------------
local function GetBagInventorySlot(bag)
    if not bag or bag < 1 or bag > 4 then return nil end
    local toInv = (_G.C_Container and C_Container.ContainerIDToInventoryID) or _G.ContainerIDToInventoryID
    if toInv then
        local id = toInv(bag)
        if id then return id end
    end
    return 19 + bag
end

local function PickupBagSlot(invID)
    if _G.PickupBagFromSlot then
        _G.PickupBagFromSlot(invID)
    elseif _G.PickupInventoryItem then
        _G.PickupInventoryItem(invID)
    end
end

local function FindFreeSlot(excludeBag)
    local searchBags = { 0 }
    for b = 1, 4 do
        if b ~= excludeBag then
            searchBags[#searchBags + 1] = b
        end
    end
    for _, b in ipairs(searchBags) do
        local numSlots = GetContainerNumSlots(b) or 0
        for s = 1, numSlots do
            local texture = GetContainerItemInfo(b, s)
            if not texture then
                return b, s
            end
        end
    end
    return nil, nil
end

local function CountFreeSlotsExcept(excludeBag)
    local count = 0
    local searchBags = { 0 }
    for b = 1, 4 do
        if b ~= excludeBag then
            searchBags[#searchBags + 1] = b
        end
    end
    for _, b in ipairs(searchBags) do
        local numSlots = GetContainerNumSlots(b) or 0
        for s = 1, numSlots do
            local texture = GetContainerItemInfo(b, s)
            if not texture then
                count = count + 1
            end
        end
    end
    return count
end

local function UnequipBagNow(bag)
    local invID = GetBagInventorySlot(bag)
    if not invID then return false end
    local destBag, destSlot = FindFreeSlot(bag)
    if not destBag or not destSlot then
        if UIErrorsFrame then
            UIErrorsFrame:AddMessage(Azaath.L("Não há espaço livre em outra bolsa para desequipar.", "No free space in another bag to unequip."), 1.0, 0.25, 0.25)
        end
        return false
    end

    ClearCursor()
    PickupBagSlot(invID)

    if CursorHasItem() then
        if PickupContainerItem then
            PickupContainerItem(destBag, destSlot)
        end
    end
    if CursorHasItem() and _G.PutItemInBackpack then
        _G.PutItemInBackpack()
    end
    if CursorHasItem() then
        PickupBagSlot(invID)
        return false
    end

    if PlaySound then
        pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN or 846)
    end
    dirty = true
    return true
end

local unequipWorker = CreateFrame("Frame")
unequipWorker:Hide()
local unequipTask = nil

unequipWorker:SetScript("OnUpdate", function(self, elapsed)
    self.elapsed = (self.elapsed or 0) + elapsed
    if self.elapsed < 0.08 then return end
    self.elapsed = 0

    if not unequipTask then
        self:Hide()
        return
    end

    if InCombatLockdown and InCombatLockdown() then
        self:Hide()
        unequipTask = nil
        return
    end

    if CursorHasItem() then return end

    local bag = unequipTask.bag
    local slots = GetContainerNumSlots(bag) or 0
    if slots == 0 then
        self:Hide()
        unequipTask = nil
        return
    end

    local itemSlot = nil
    for s = 1, slots do
        local _, _, locked = GetContainerItemInfo(bag, s)
        if locked then
            return
        end
        local tex = GetContainerItemInfo(bag, s)
        if tex and not itemSlot then
            itemSlot = s
        end
    end

    if itemSlot then
        if unequipTask.lastSlot == itemSlot then
            unequipTask.retries = unequipTask.retries + 1
            if unequipTask.retries > 25 then
                if UIErrorsFrame then
                    UIErrorsFrame:AddMessage(Azaath.L("Não foi possível transferir todos os itens da bolsa.", "Could not transfer all items from the bag."), 1.0, 0.25, 0.25)
                end
                self:Hide()
                unequipTask = nil
                return
            end
        else
            unequipTask.lastSlot = itemSlot
            unequipTask.retries = 0
        end

        local destB, destS = FindFreeSlot(bag)
        if destB and destS and PickupContainerItem then
            PickupContainerItem(bag, itemSlot)
            PickupContainerItem(destB, destS)
        else
            if UIErrorsFrame then
                UIErrorsFrame:AddMessage(Azaath.L("Bolsas cheias durante a transferência.", "Bags became full during transfer."), 1.0, 0.25, 0.25)
            end
            self:Hide()
            unequipTask = nil
        end
        return
    end

    UnequipBagNow(bag)
    self:Hide()
    unequipTask = nil
end)

local function StartUnequipBag(bag)
    if InCombatLockdown and InCombatLockdown() then
        if UIErrorsFrame then
            UIErrorsFrame:AddMessage(Azaath.L("Não é possível desequipar bolsas em combate.", "Cannot unequip bags in combat."), 1.0, 0.25, 0.25)
        end
        return
    end

    local slots = GetContainerNumSlots(bag) or 0
    if slots == 0 then return end

    local occupied = 0
    for s = 1, slots do
        if GetContainerItemInfo(bag, s) then occupied = occupied + 1 end
    end

    local freeOther = CountFreeSlotsExcept(bag)
    if freeOther < (occupied + 1) then
        if UIErrorsFrame then
            UIErrorsFrame:AddMessage(format(Azaath.L("Espaço insuficiente nas outras bolsas (precisa de %d espaços).", "Not enough space in other bags (need %d slots)."), occupied + 1), 1.0, 0.25, 0.25)
        end
        if PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE or 847) end
        return
    end

    if occupied == 0 then
        UnequipBagNow(bag)
        return
    end

    unequipTask = {
        bag = bag,
        retries = 0,
        lastSlot = nil,
    }
    unequipWorker.elapsed = 0
    unequipWorker:Show()
end
M.StartUnequipBag = StartUnequipBag -- clique direito na faixa Mochilas (InventoryBags.lua)

local function GetHeader(i)
    local h = headers[i]
    if h then return h end
    local media = Azaath.media

    h = CreateFrame("Frame", nil, child)
    h:SetHeight(SECTION_HEAD)

    h.text = Text(h, fontSection, 12, COL.section)
    h.text:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -1)

    -- botão para desequipar bolsa (modo bolsas, bolsas 1..4)
    h.unequipBtn = CreateFrame("Button", nil, h)
    h.unequipBtn:SetWidth(15)
    h.unequipBtn:SetHeight(15)
    h.unequipBtn:SetPoint("LEFT", h.text, "RIGHT", 6, 0)

    h.unequipBtnBg = h.unequipBtn:CreateTexture(nil, "BACKGROUND")
    h.unequipBtnBg:SetTexture(TEX .. "RoundRect")
    h.unequipBtnBg:SetAllPoints(h.unequipBtn)
    SetColor(h.unequipBtnBg, COL.btn, 0.95)

    h.unequipIcon = h.unequipBtn:CreateTexture(nil, "ARTWORK")
    h.unequipIcon:SetTexture(media.path .. "MapUI\\Minus")
    h.unequipIcon:SetSize(11, 11)
    h.unequipIcon:SetPoint("CENTER", h.unequipBtn, "CENTER", 0, 0)
    h.unequipIcon:SetVertexColor(COL.iconOff[1], COL.iconOff[2], COL.iconOff[3])

    h.unequipBtn:SetScript("OnEnter", function(self)
        SetColor(h.unequipBtnBg, COL.btnHov, 0.95)
        h.unequipIcon:SetVertexColor(COL.gold[1], COL.gold[2], COL.gold[3])
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Azaath.L("Desequipar Bolsa", "Unequip Bag"))
        if (self.occupied or 0) == 0 then
            GameTooltip:AddLine(Azaath.L("Clique para desequipar esta bolsa e guardá-la no inventário.", "Click to unequip this bag and place it in your inventory."), 0.85, 0.85, 0.85, true)
        else
            GameTooltip:AddLine(format(Azaath.L("A bolsa contém %d %s.", "This bag contains %d %s."), self.occupied, self.occupied == 1 and Azaath.L("item", "item") or Azaath.L("itens", "items")), 1.0, 0.82, 0.40, true)
            GameTooltip:AddLine(Azaath.L("Clique para transferir os itens automaticamente e desequipá-la.", "Click to transfer items automatically and unequip it."), 0.70, 0.70, 0.70, true)
        end
        GameTooltip:Show()
    end)
    h.unequipBtn:SetScript("OnLeave", function(self)
        SetColor(h.unequipBtnBg, COL.btn, 0.95)
        local c = ((self.occupied or 0) == 0) and COL.iconOff or { 0.45, 0.45, 0.45 }
        h.unequipIcon:SetVertexColor(c[1], c[2], c[3])
        GameTooltip:Hide()
    end)
    h.unequipBtn:SetScript("OnClick", function(self)
        if self.bagID then
            StartUnequipBag(self.bagID)
        end
    end)
    h.unequipBtn:Hide()

    h.hatch = h:CreateTexture(nil, "ARTWORK")
    h.hatch:SetTexture(TEX .. "Hatch")
    h.hatch:SetHeight(12)
    h.hatch:SetVertexColor(COL.title[1], COL.title[2], COL.title[3], 0.17)
    h.hatch:SetPoint("LEFT", h.text, "RIGHT", 6, 0)

    -- botão de seta (recolhe/expande a seção)
    h.btn = CreateFrame("Button", nil, h)
    h.btn:SetWidth(15)
    h.btn:SetHeight(15)
    h.btn:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, 0)
    h.btnBg = h.btn:CreateTexture(nil, "BACKGROUND")
    h.btnBg:SetTexture(TEX .. "RoundRect")
    h.btnBg:SetAllPoints(h.btn)
    SetColor(h.btnBg, COL.btn, 0.95)
    h.arrow = h.btn:CreateTexture(nil, "ARTWORK")
    h.arrow:SetTexture(TEX .. "Arrow")
    h.arrow:SetAllPoints(h.btn)
    h.btn:SetScript("OnEnter", function(self)
        SetColor(h.btnBg, COL.btnHov, 0.95)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(M.db.collapsed[h.key] and Azaath.L("Expandir seção", "Expand section") or Azaath.L("Recolher seção", "Collapse section"))
        GameTooltip:Show()
    end)
    h.btn:SetScript("OnLeave", function()
        SetColor(h.btnBg, COL.btn, 0.95)
        GameTooltip:Hide()
    end)
    h.btn:SetScript("OnClick", function()
        if not h.key then return end
        M.db.collapsed[h.key] = not M.db.collapsed[h.key] or nil
        dirty = true
    end)

    h.count = Text(h, media.fontTitleB, 14, COL.number)
    h.count:SetPoint("RIGHT", h.btn, "LEFT", -8, 0)

    h.line1 = h:CreateTexture(nil, "ARTWORK")
    h.line1:SetTexture(media.blank)
    SetColor(h.line1, COL.line1)
    h.line1:SetHeight(1)
    h.line1:SetPoint("TOPLEFT", h, "TOPLEFT", 0, -18)
    h.line1:SetPoint("TOPRIGHT", h, "TOPRIGHT", 0, -18)
    h.line2 = h:CreateTexture(nil, "ARTWORK")
    h.line2:SetTexture(media.blank)
    SetColor(h.line2, COL.line2)
    h.line2:SetHeight(1)
    h.line2:SetPoint("TOPLEFT", h.line1, "BOTTOMLEFT", 0, 0)
    h.line2:SetPoint("TOPRIGHT", h.line1, "BOTTOMRIGHT", 0, 0)

    if M.StyleHeader then M.StyleHeader(h) end -- skin Azaath
    headers[i] = h
    return h
end

local function ApplyFilter()
    for _, list in pairs(buttons) do
        for _, b in pairs(list) do
            if b:IsShown() then
                local match = filter == "" or (b.azName and b.azName:find(filter, 1, true))
                    and (not M.catFilter or not b.azCat or M.catFilter[b.azCat] or false)
                b:SetAlpha(match and 1 or 0.2)
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Dinheiro: [ouro] 12  [prata] 34  [cobre] 56
--------------------------------------------------------------------------------
M.COIN_TEX = {
    "Interface\\MoneyFrame\\UI-GoldIcon",
    "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon",
}

local function UpdateMoney()
    if not moneyBox then return end
    local copper = GetMoney() or 0
    local g, s, c = floor(copper / 10000), floor(copper % 10000 / 100), copper % 100
    local values = {
        g > 0 and Azaath.Thousands(g) or nil,
        (g > 0 or s > 0) and tostring(s) or nil,
        tostring(c),
    }
    if IsBlizzInv() then
        local prevText
        for i = 3, 1, -1 do
            local coin = moneyBox.coins[i]
            if values[i] then
                coin.icon:ClearAllPoints()
                coin.text:ClearAllPoints()
                if prevText then
                    coin.icon:SetPoint("RIGHT", prevText, "LEFT", -8, 0)
                else
                    coin.icon:SetPoint("RIGHT", moneyBox, "RIGHT", -6, 0)
                end
                coin.text:SetPoint("RIGHT", coin.icon, "LEFT", -3, 0)
                coin.text:SetText(values[i])
                coin.icon:Show()
                coin.text:Show()
                prevText = coin.text
            else
                coin.icon:Hide()
                coin.text:Hide()
            end
        end
        return
    end
    local prev
    for i = 1, 3 do
        local coin = moneyBox.coins[i]
        if values[i] then
            coin.icon:ClearAllPoints()
            if prev then
                coin.icon:SetPoint("LEFT", prev, "RIGHT", 10, 0)
            else
                coin.icon:SetPoint("LEFT", moneyBox, "LEFT", 0, 0)
            end
            coin.text:SetText(values[i])
            coin.icon:Show()
            coin.text:Show()
            prev = coin.text
        else
            coin.icon:Hide()
            coin.text:Hide()
        end
    end
end

--------------------------------------------------------------------------------
-- Montagem
--------------------------------------------------------------------------------
local SORTERS = {
    recent = function(a, b)
        if a.new ~= b.new then return a.new end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end,
    rarity = function(a, b)
        local qa, qb = SafeNumber(a.quality, 0), SafeNumber(b.quality, 0)
        if qa ~= qb then return qa > qb end
        return (a.name or "") < (b.name or "")
    end,
    level = function(a, b)
        local la, lb = SafeNumber(a.level, 0), SafeNumber(b.level, 0)
        if la ~= lb then return la > lb end
        local qa, qb = SafeNumber(a.quality, 0), SafeNumber(b.quality, 0)
        if qa ~= qb then return qa > qb end
        return (a.name or "") < (b.name or "")
    end,
}

local function UpdateSortButtons()
    for _, sb in ipairs(sortButtons) do
        local active = M.db.sort == sb.key
        if active then
            sb.icon:SetVertexColor(1, 1, 1)
            sb.under:Show()
        else
            SetColor(sb.icon, sb.hover and COL.iconHov or COL.iconOff)
            sb.under:Hide()
        end
    end
end

local function GetBagDisplayName(bag)
    if bag == 0 then return Azaath.L("Mochila", "Backpack") end
    local invID = (ContainerIDToInventoryID and ContainerIDToInventoryID(bag)) or (19 + bag)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", invID)
    if link then
        local name = Azaath.API.GetItemInfo(link)
        if name and name ~= "" then
            return format("[%d] %s", bag, name)
        end
    end
    return format(Azaath.L("Bolsa %d", "Bag %d"), bag)
end

Rebuild = function()
    dirty = false
    local IBar = Azaath.InventoryBags
    local function BagVisible(bag) return not IBar or IBar.Visible(bag) end
    local db = M.db
    local size, perCol = SlotSize(), PerColumn()
    local step = size + SPACING
    local colW = ColumnWidth()
    local innerW = colW * 2 + COL_GAP
    local collapsed = db.collapsed
    local viewMode = db.viewMode or "az"

    -- Layout: cada seção vai para a coluna mais curta (como no Azaath)
    local colY, hIndex = { 0, 0 }, 0
    local function Section(cat, n, bagID, occupied)
        local col = (colY[1] <= colY[2]) and 1 or 2
        local x, y = (col - 1) * (colW + COL_GAP), colY[col]
        hIndex = hIndex + 1
        local h = GetHeader(hIndex)
        h.key = cat.key
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", child, "TOPLEFT", x, -y)
        h:SetWidth(colW)
        h.text:SetText(Azaath.Tracked(cat.label))
        h.count:SetText(n)
        SetArrow(h, collapsed[cat.key])

        if viewMode == "bags" and bagID and bagID >= 1 and bagID <= 4 then
            h.unequipBtn.bagID = bagID
            h.unequipBtn.occupied = occupied or 0
            local c = ((occupied or 0) == 0) and COL.iconOff or { 0.45, 0.45, 0.45 }
            h.unequipIcon:SetVertexColor(c[1], c[2], c[3])
            h.unequipBtn:Show()
            h.hatch:ClearAllPoints()
            h.hatch:SetPoint("LEFT", h.unequipBtn, "RIGHT", 6, 0)
        else
            h.unequipBtn.bagID = nil
            h.unequipBtn:Hide()
            h.hatch:ClearAllPoints()
            h.hatch:SetPoint("LEFT", h.text, "RIGHT", 6, 0)
        end

        -- hachura entre o título/botão e o contador (some se não couber)
        local extraBtn = h.unequipBtn:IsShown() and 21 or 0
        local room = colW - h.text:GetStringWidth() - 6 - extraBtn - (h.count:GetStringWidth() + 8 + 15) - 6
        if room >= 16 then
            h.hatch:SetWidth(min(110, room))
            h.hatch:Show()
        else
            h.hatch:Hide()
        end
        h:Show()
        return col, x, y + SECTION_HEAD
    end

    local function Finish(col, top, rows)
        colY[col] = top + max(0, rows * step - SPACING) + SECTION_GAP
    end

    local function Place(b, x, top, i, cols)
        local n = cols or perCol
        local c, r = (i - 1) % n, floor((i - 1) / n)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", child, "TOPLEFT", x + c * step, -(top + r * step))
        b:Show()
    end

    local function ClearEmptyButton(b)
        SetSlotKind(b, "slot")
        if IsBlizzInv() then
            b.azBg:SetVertexColor(0.26, 0.25, 0.24, 0.95)
            if b.azEmptySil then
                b.azEmptySil:SetTexture(BagSilTex(b.bag))
                b.azEmptySil:Show()
            end
        elseif IsElegancyInv() then
            b.azBg:SetVertexColor(0.02, 0.02, 0.03, 1)
            if b.azEmptySil then b.azEmptySil:Hide() end
        else
            b.azBg:SetVertexColor(1, 1, 1)
            if b.azEmptySil then b.azEmptySil:Hide() end
        end
        b.azLevel:SetText("")
        b.azBadge:Hide()
        b.azLock:Hide()
        b.azCat = nil
        b.azQuestBang:Hide()
        b.azDur:Hide()
        if b.azUpgrade then b.azUpgrade:Hide() end
        b.azFree:SetText("")
        b.azName = ""
        if b.icon then
            b.icon:SetTexture(nil)
            b.icon:Hide()
        end
        if b.Count then b.Count:Hide() end
        if b.Cooldown then b.Cooldown:Hide() end
    end

    local function ReadSlotInfo(bag, slot, b)
        local texture, count, locked, quality = GetContainerItemInfo(bag, slot)
        if not texture then return nil end
        local link = GetContainerItemLink(bag, slot)
        local name, _, q, level, _, itemType, _, _, equipLoc = Azaath.API.GetItemInfo(link or "")
        if Azaath.IsSecret(quality) or not quality or quality < 0 then
            quality = q
        end
        local classID = API.GetItemInfoInstant and link and select(6, API.GetItemInfoInstant(link))
        local info = {
            bag = bag, slot = slot, button = b, texture = texture, count = count,
            locked = locked, quality = quality, level = level, name = name,
            equipLoc = equipLoc,
            new = IsNewItem(bag, slot),
            cat = Categorize(quality, itemType, classID),
        }
        ApplyQuestInfo(info, bag, slot)
        return info
    end

    local sorter = SORTERS[db.sort] or SORTERS.recent

    if viewMode == "bags" then
        ------------------------------------------------------------------------
        -- Modo Bolsas Separadas: cada bolsa tem sua própria seção
        ------------------------------------------------------------------------
        for bag = FIRST_BAG, LAST_BAG do
            local slots = BagVisible(bag) and GetContainerNumSlots(bag) or 0
            if (bag == 0 and BagVisible(0)) or slots > 0 then
                local bagItems = {}
                local occupied = 0
                for slot = 1, slots do
                    local b = GetButton(bag, slot)
                    local info = ReadSlotInfo(bag, slot, b)
                    if info then
                        occupied = occupied + 1
                        bagItems[slot] = info
                    else
                        bagItems[slot] = false
                    end
                end

                local cat = {
                    key = "bag_" .. bag,
                    label = GetBagDisplayName(bag),
                }
                local isCollapsed = collapsed[cat.key]
                local countText = format("%d/%d", occupied, slots)
                local col, x, top = Section(cat, countText, bag, occupied)
                if isCollapsed then
                    for slot = 1, slots do
                        local b = GetButton(bag, slot)
                        b:Hide()
                    end
                    Finish(col, top - 6, 0)
                else
                    local order = {}
                    if db.sort == "recent" then
                        for slot = 1, slots do order[slot] = slot end
                    else
                        local occupiedList, emptyList = {}, {}
                        for slot = 1, slots do
                            if bagItems[slot] then
                                occupiedList[#occupiedList + 1] = bagItems[slot]
                            else
                                emptyList[#emptyList + 1] = slot
                            end
                        end
                        table.sort(occupiedList, sorter)
                        for _, info in ipairs(occupiedList) do
                            order[#order + 1] = info.slot
                        end
                        for _, slot in ipairs(emptyList) do
                            order[#order + 1] = slot
                        end
                    end

                    for i, slot in ipairs(order) do
                        local b = GetButton(bag, slot)
                        local info = bagItems[slot]
                        if info then
                            FillButton(b, bag, slot, info)
                        else
                            ClearEmptyButton(b)
                        end
                        Place(b, x, top, i)
                        b:Show()
                    end
                    Finish(col, top, math.ceil(slots / perCol))
                end

                local list = buttons[bag]
                if list then
                    for slot = slots + 1, #list do list[slot]:Hide() end
                end
            else
                local list = buttons[bag]
                if list then
                    for slot = 1, #list do list[slot]:Hide() end
                end
            end
        end
    elseif viewMode == "unified" then
        ------------------------------------------------------------------------
        -- Modo Unificado: todas as bolsas juntas em uma única grade contínua
        ------------------------------------------------------------------------
        local entries = {}
        for bag = FIRST_BAG, LAST_BAG do
            local slots = BagVisible(bag) and GetContainerNumSlots(bag) or 0
            for slot = 1, slots do
                local b = GetButton(bag, slot)
                local info = ReadSlotInfo(bag, slot, b)
                entries[#entries + 1] = { bag = bag, slot = slot, button = b, info = info }
            end
            local list = buttons[bag]
            if list then
                for slot = slots + 1, #list do list[slot]:Hide() end
            end
        end

        if db.sort ~= "recent" then
            local occupiedList, emptyList = {}, {}
            for _, entry in ipairs(entries) do
                if entry.info then
                    occupiedList[#occupiedList + 1] = entry.info
                else
                    emptyList[#emptyList + 1] = entry
                end
            end
            table.sort(occupiedList, sorter)
            local sorted = {}
            for _, info in ipairs(occupiedList) do
                sorted[#sorted + 1] = { bag = info.bag, slot = info.slot, button = info.button, info = info }
            end
            for _, entry in ipairs(emptyList) do
                sorted[#sorted + 1] = entry
            end
            entries = sorted
        end

        local totalCols = perCol * 2
        local startX = floor((COL_GAP - SPACING) / 2)
        for i, entry in ipairs(entries) do
            local b = entry.button
            if entry.info then
                FillButton(b, entry.bag, entry.slot, entry.info)
            else
                ClearEmptyButton(b)
            end
            Place(b, startX, 0, i, totalCols)
            b:Show()
        end
        local rows = math.ceil(#entries / totalCols)
        colY[1] = max(0, rows * step - SPACING) + SECTION_GAP
        colY[2] = colY[1]
    else
        ------------------------------------------------------------------------
        -- Modo Estilo Azaath: agrupamento por categorias
        ------------------------------------------------------------------------
        local groups = {}
        for _, cat in ipairs(CATEGORIES) do groups[cat.key] = {} end
        local firstFree, freeCount = nil, 0

        for bag = FIRST_BAG, LAST_BAG do
            local slots = BagVisible(bag) and GetContainerNumSlots(bag) or 0
            for slot = 1, slots do
                local b = GetButton(bag, slot)
                local info = ReadSlotInfo(bag, slot, b)
                if info then
                    local g = groups[info.cat]
                    g[#g + 1] = info
                else
                    freeCount = freeCount + 1
                    if not firstFree then firstFree = b end
                    b:Hide()
                end
            end
            local list = buttons[bag]
            if list then
                for slot = slots + 1, #list do list[slot]:Hide() end
            end
        end

        local catF = M.catFilter -- chips de categoria (skin Azaath)
        for _, cat in ipairs(CATEGORIES) do
            local g = groups[cat.key]
            local isCollapsed = collapsed[cat.key]
            if catF and not catF[cat.key] then
                for _, info in ipairs(g) do info.button:Hide() end
                if cat.key == "free" and firstFree then firstFree:Hide() end
            elseif cat.key == "free" then
                if firstFree then
                    local col, x, top = Section(cat, freeCount)
                    if isCollapsed then
                        firstFree:Hide()
                        Finish(col, top - 6, 0)
                    else
                        SetSlotKind(firstFree, "slot")
                        if IsElegancyInv() then
                            firstFree.azBg:SetVertexColor(0.02, 0.02, 0.03, 1)
                        else
                            firstFree.azBg:SetVertexColor(1, 1, 1)
                        end
                        firstFree.azLevel:SetText("")
                        firstFree.azBadge:Hide()
                        firstFree.azLock:Hide()
                        firstFree.azCat = nil
                        firstFree.azQuestBang:Hide()
                        firstFree.azDur:Hide()
                        if firstFree.azUpgrade then firstFree.azUpgrade:Hide() end
                        firstFree.azFree:SetText(freeCount)
                        firstFree.azName = nil
                        if firstFree.icon then firstFree.icon:SetTexture(nil) end
                        if firstFree.Count then firstFree.Count:Hide() end
                        if firstFree.Cooldown then firstFree.Cooldown:Hide() end
                        Place(firstFree, x, top, 1)
                        firstFree:SetAlpha(1)
                        Finish(col, top, 1)
                    end
                end
            elseif #g > 0 then
                local col, x, top = Section(cat, #g)
                if isCollapsed then
                    for _, info in ipairs(g) do info.button:Hide() end
                    Finish(col, top - 6, 0)
                else
                    table.sort(g, sorter)
                    for i, info in ipairs(g) do
                        FillButton(info.button, info.bag, info.slot, info)
                        Place(info.button, x, top, i)
                    end
                    Finish(col, top, math.ceil(#g / perCol))
                end
            end
        end
    end

    for i = hIndex + 1, #headers do headers[i]:Hide() end
    if IBar then IBar.SetWidth(innerW); IBar.Update() end
    if UpdateViewTabs then UpdateViewTabs() end

    -- 3) tamanhos
    local contentH = max(1, max(colY[1], colY[2]) - SECTION_GAP)
    child:SetWidth(innerW)
    child:SetHeight(contentH)
    local pad, footH, bodyTop = InvPad(), InvFooterH(), InvBodyTop()
    local bodyH = min(contentH, db.maxHeight)
    local chrome = (M.bodyTop or (InvHeaderH() + (M.bagBarH or 0))) + bodyTop + 10 + footH
    if docked and dockHeight then
        -- encaixado ao personagem: painel de altura fixa, como no Azaath
        bodyH = max(160, dockHeight - chrome, bodyH)
    else
        bodyH = max(160, bodyH)
    end
    scroll:SetWidth(innerW)
    scroll:SetHeight(bodyH)
    scroll:UpdateScrollChildRect()
    if scroll:GetVerticalScroll() > scroll:GetVerticalScrollRange() then
        scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
    end

    local width = innerW + pad * 2
    frame:SetWidth(width)
    frame:SetHeight(chrome + bodyH)
    if footerTex and footerTex:IsShown() then
        footerTex:SetHeight(floor(width / 8 + 0.5))
    end

    if M.SkinUpdate then M.SkinUpdate() end
    UpdateMoney()
    ApplyFilter()
    -- os botões mudaram de lugar: solta o botão seguro e reacopla se o cursor
    -- ainda estiver sobre um espaço visível (sem depender de novo OnEnter)
    DetachSecure()
    ReattachHovered()
end

--------------------------------------------------------------------------------
-- Encaixe ao lado do personagem (a câmera fica a cargo do módulo Character)
--------------------------------------------------------------------------------
local DOCK_GAP = 50

local function GetCharacter()
    local charMod = Azaath:GetModule("Character")
    if charMod and Azaath.db.character.enabled and charMod.frame then return charMod end
end

-- Bolsas abertas pelo jogo (vendedor, banco, correio, troca, leilão): o
-- inventário abre sozinho, sem girar a câmera para o personagem.
local INTERACTION_FRAMES = { "AzaathUIMerchant", "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame",
                             "AuctionFrame", "AuctionHouseFrame", "GuildBankFrame" }
local function IsInteracting()
    for _, name in ipairs(INTERACTION_FRAMES) do
        local f = _G[name]
        if f and f:IsShown() then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- Janela
--------------------------------------------------------------------------------
local function IsMerchantActive()
    local mf = _G.MerchantFrame
    local nm = _G.AzaathUIMerchant
    return (nm and nm:IsShown()) or (mf and mf:IsShown())
end

local function SavePosition()
    if IsMerchantActive() then return end
    local right, top = frame:GetRight(), frame:GetTop()
    if not (right and top) then return end
    M.db.pos = { x = right - UIParent:GetRight(), y = top - UIParent:GetTop() }
end
M.SavePosition = SavePosition

local function LoadFonts()
    local media = Azaath.media
    local probe = UIParent:CreateFontString(nil, "BACKGROUND")
    local path = media.path .. "Fonts\\Cinzel-Regular.ttf"
    local ok = pcall(probe.SetFont, probe, path, 12, "")
    fontSection = (ok and probe:GetFont()) and path or media.fontTitleB
    probe:Hide()
end

local function BuildPanelTextures()
    if IsBlizzInv() then
        headerTex = frame:CreateTexture(nil, "BACKGROUND"); headerTex:Hide()
        footerTex = frame:CreateTexture(nil, "BACKGROUND"); footerTex:Hide()
        bodyTex   = frame:CreateTexture(nil, "BACKGROUND"); bodyTex:Hide()

        local pf
        if HasTemplate("PortraitFrameTemplate") then
            pf = CreateFrame("Frame", "AzaathUIBlizzBagChrome", frame, "PortraitFrameTemplate")
            pf:SetAllPoints(frame)
            pf:SetFrameLevel(max(1, frame:GetFrameLevel()))
            pf:EnableMouse(false)
            local port = (pf.PortraitContainer and pf.PortraitContainer.portrait) or pf.portrait
            if port then
                if _G.SetPortraitToTexture then
                    pcall(_G.SetPortraitToTexture, port, "Interface\\Icons\\INV_Misc_Bag_08")
                else
                    port:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
                end
            end
            local ttl = (pf.TitleContainer and pf.TitleContainer.TitleText) or pf.TitleText
            if ttl then
                ttl:SetText(Azaath.L("Mochila combinada", "Combined Backpack"))
                ttl:SetTextColor(1.0, 0.82, 0.0)
                M.blizzTitle = ttl
            end
            local cb = pf.CloseButton or _G.AzaathUIBlizzBagChromeCloseButton
            if cb then
                cb:EnableMouse(true)
                cb:SetScript("OnClick", function() M:Close() end)
            end
        else
            pf = CreateFrame("Frame", nil, frame)
            pf:SetAllPoints(frame)
            pf:SetFrameLevel(max(1, frame:GetFrameLevel()))
            Azaath.SetBackdrop(pf, {
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 24,
                insets = { left = 6, right = 6, top = 6, bottom = 6 },
            })
            local ttl = pf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            ttl:SetPoint("TOP", 0, -10)
            ttl:SetText(Azaath.L("Mochila combinada", "Combined Backpack"))
            M.blizzTitle = ttl
            local cb = CreateFrame("Button", nil, pf, "UIPanelCloseButton")
            cb:SetPoint("TOPRIGHT", -2, -2)
            cb:SetScript("OnClick", function() M:Close() end)
        end

        -- Fundo recuado translúcido (deixa a textura do PortraitFrameTemplate aparecer) e faixa inferior para moedas
        local gridBg = CreateFrame("Frame", nil, frame)
        gridBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -58)
        gridBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 34)
        gridBg:SetFrameLevel(frame:GetFrameLevel() + 1)
        Azaath.SetBackdrop(gridBg, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        gridBg:SetBackdropColor(0.02, 0.02, 0.02, 0.40)
        gridBg:SetBackdropBorderColor(0.38, 0.30, 0.20, 0.82)

        local moneyBg = CreateFrame("Frame", nil, frame)
        moneyBg:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 10, 8)
        moneyBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 8)
        moneyBg:SetHeight(22)
        moneyBg:SetFrameLevel(frame:GetFrameLevel() + 1)
        Azaath.SetBackdrop(moneyBg, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        moneyBg:SetBackdropColor(0.04, 0.035, 0.03, 0.68)
        moneyBg:SetBackdropBorderColor(0.42, 0.34, 0.22, 0.88)
        M.blizzChrome = pf
        M.blizzGridBg = gridBg
        M.chromeExtra = { gridBg, moneyBg }
        return
    end
    if IsElegancyInv() then
        COL.sepHead  = { 0.22, 0.22, 0.26 }
        COL.sepFoot  = { 0.22, 0.22, 0.26 }
        COL.line1    = { 0.26, 0.26, 0.30 }
        COL.line2    = { 0.12, 0.12, 0.14 }
        COL.searchBg = { 0.04, 0.04, 0.055 }
        COL.searchBd = { 0.22, 0.22, 0.26 }
        COL.btn      = { 0.14, 0.14, 0.17 }
        COL.btnHov   = { 0.24, 0.24, 0.28 }
        if Azaath.SkinElegancyBox then
            Azaath.SkinElegancyBox(frame, 0.92, 0, 0, 0, 1, true)
        end
        headerTex = frame:CreateTexture(nil, "BACKGROUND")
        headerTex:Hide()
        footerTex = frame:CreateTexture(nil, "BACKGROUND")
        footerTex:Hide()
        bodyTex = frame:CreateTexture(nil, "BACKGROUND")
        bodyTex:Hide()

        local sep = frame:CreateTexture(nil, "BORDER")
        sep:SetTexture(Azaath.media.blank)
        SetColor(sep, COL.sepHead)
        sep:SetHeight(1)
        sep:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -HEADER_H)
        sep:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -10, -HEADER_H)
        M.chromeExtra = { sep }

        local foot = frame:CreateTexture(nil, "BORDER")
        foot:SetTexture(Azaath.media.blank)
        SetColor(foot, COL.sepFoot)
        foot:SetHeight(1)
        foot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD - 10, FOOTER_H)
        foot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(PAD - 10), FOOTER_H)
        M.chromeExtra[2] = foot
        return
    end
    -- cabeçalho azul (borda rasgada no topo e nas laterais)
    headerTex = frame:CreateTexture(nil, "BACKGROUND")
    headerTex:SetTexture(TEX .. "Header")
    headerTex:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    headerTex:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    headerTex:SetHeight(HEADER_H)

    -- rodapé (borda rasgada embaixo); altura definida no Rebuild
    footerTex = frame:CreateTexture(nil, "BACKGROUND")
    footerTex:SetTexture(TEX .. "Footer")
    footerTex:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    footerTex:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    footerTex:SetHeight(56)

    -- corpo entre os dois
    bodyTex = frame:CreateTexture(nil, "BACKGROUND")
    bodyTex:SetTexture(TEX .. "Body")
    bodyTex:SetPoint("TOPLEFT", headerTex, "BOTTOMLEFT", 0, 0)
    bodyTex:SetPoint("TOPRIGHT", headerTex, "BOTTOMRIGHT", 0, 0)
    bodyTex:SetPoint("BOTTOMLEFT", footerTex, "TOPLEFT", 0, 0)
    bodyTex:SetPoint("BOTTOMRIGHT", footerTex, "TOPRIGHT", 0, 0)

    -- filete claro sob o cabeçalho
    local sep = frame:CreateTexture(nil, "BORDER")
    sep:SetTexture(Azaath.media.blank)
    SetColor(sep, COL.sepHead)
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -HEADER_H)
    sep:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -12, -HEADER_H)
    M.chromeExtra = { sep }

    -- filete do rodapé
    local foot = frame:CreateTexture(nil, "BORDER")
    foot:SetTexture(Azaath.media.blank)
    SetColor(foot, COL.sepFoot)
    foot:SetHeight(1)
    foot:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD - 10, FOOTER_H)
    foot:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(PAD - 10), FOOTER_H)
    M.chromeExtra[2] = foot
end

local function BuildSort(header)
    local media = Azaath.media
    local ICON, GAP = 15, 10
    local prev
    for i = #SORTS, 1, -1 do
        local s = SORTS[i]
        local sb = CreateFrame("Button", nil, header)
        sb.key = s.key
        sb:SetWidth(ICON)
        sb:SetHeight(ICON)
        if prev then
            sb:SetPoint("RIGHT", prev, "LEFT", -GAP, 0)
        else
            -- alinhado verticalmente com a busca (ou linha de abas na skin Blizzard)
            sb:SetPoint("TOPRIGHT", header, "TOPRIGHT", -(IsBlizzInv() and 14 or (PAD + 2)), IsBlizzInv() and -62.5 or -70.5)
        end
        sb.icon = sb:CreateTexture(nil, "ARTWORK")
        sb.icon:SetTexture(TEX .. s.tex)
        sb.icon:SetAllPoints(sb)
        -- sublinhado branco do modo ativo
        sb.under = sb:CreateTexture(nil, "ARTWORK")
        sb.under:SetTexture(media.blank)
        sb.under:SetVertexColor(1, 1, 1, 0.95)
        sb.under:SetHeight(2)
        sb.under:SetPoint("TOPLEFT", sb, "BOTTOMLEFT", -2, -3)
        sb.under:SetPoint("TOPRIGHT", sb, "BOTTOMRIGHT", 2, -3)
        sb:SetScript("OnClick", function(self)
            M.db.sort = self.key
            UpdateSortButtons()
            dirty = true
        end)
        sb:SetScript("OnEnter", function(self)
            self.hover = true
            UpdateSortButtons()
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(s.tip)
            GameTooltip:AddLine(s.desc, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        sb:SetScript("OnLeave", function(self)
            self.hover = nil
            UpdateSortButtons()
            GameTooltip:Hide()
        end)
        sortButtons[i] = sb
        prev = sb
    end

    local label = Text(header, media.font, 13, COL.sortText)
    label:SetShadowOffset(0, 0)
    label:SetPoint("RIGHT", prev, "LEFT", -9, 0)
    label:SetText(Azaath.L("Ordenar", "Sort"))
    UpdateSortButtons()
    return label
end

local viewTabs = {}
function UpdateViewTabs()
    local mode = M.db and (M.db.viewMode or "az") or "az"
    for _, t in ipairs(viewTabs) do
        local on = (t.key == mode)
        if on then
            t.text:SetTextColor(COL.tabOn[1], COL.tabOn[2], COL.tabOn[3])
            t.under:Show()
        else
            t.under:Hide()
            local c = t.hover and COL.text or COL.tabOff
            t.text:SetTextColor(c[1], c[2], c[3])
        end
    end
end

local VIEW_MODES = {
    { key = "az",      pt = "Categorias", en = "Categories", label = "Categorias", tipPt = "Estilo Azaath", tipEn = "Azaath Style", tip = "Estilo Azaath",
      descPt = "Agrupa os itens por categorias (armas, consumíveis, materiais...).",
      descEn = "Groups items by category (weapons, consumables, materials...).",
      desc = "Agrupa os itens por categorias (armas, consumíveis, materiais...)." },
    { key = "bags",    pt = "Bolsas",     en = "Bags",       label = "Bolsas",     tipPt = "Bolsas separadas", tipEn = "Separate Bags", tip = "Bolsas separadas",
      descPt = "Exibe cada bolsa em uma seção individual.",
      descEn = "Displays each bag in its own section.",
      desc = "Exibe cada bolsa em uma seção individual." },
    { key = "unified", pt = "Unificado",  en = "Unified",    label = "Unificado",  tipPt = "Inventário único", tipEn = "Single Inventory", tip = "Inventário único",
      descPt = "Exibe todas as bolsas juntas em uma única grade contínua.",
      descEn = "Displays all bags together in a single continuous grid.",
      desc = "Exibe todas as bolsas juntas em uma única grade contínua." },
}

local function BuildViewTabs(header)
    local media = Azaath.media
    local prev
    for i = 1, #VIEW_MODES do
        local def = VIEW_MODES[i]
        local t = CreateFrame("Button", nil, header)
        t.key = def.key
        t.def = def
        t:SetHeight(20)
        t.text = Text(t, IsBlizzInv() and media.fontBold or fontSection, 11, COL.tabOff)
        t.text:SetPoint("CENTER", t, "CENTER", 0, 1)
        t.text:SetText(IsBlizzInv() and def.label or Azaath.Tracked(def.label))
        local tw = t.text:GetStringWidth() or 50
        t:SetWidth(tw + (IsBlizzInv() and 10 or 12))

        t.under = t:CreateTexture(nil, "ARTWORK")
        t.under:SetTexture(media.blank)
        SetColor(t.under, COL.gold)
        t.under:SetHeight(2)
        t.under:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 2, -1)
        t.under:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -2, -1)

        if prev then
            t:SetPoint("LEFT", prev, "RIGHT", IsBlizzInv() and 8 or 10, 0)
        else
            t:SetPoint("TOPLEFT", header, "TOPLEFT", IsBlizzInv() and 54 or PAD, IsBlizzInv() and -60 or -40)
        end

        t:SetScript("OnClick", function(self)
            if M.db.viewMode ~= self.key then
                M.db.viewMode = self.key
                UpdateViewTabs()
                dirty = true
            end
        end)
        t:SetScript("OnEnter", function(self)
            self.hover = true
            UpdateViewTabs()
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(def.tip)
            GameTooltip:AddLine(def.desc, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        t:SetScript("OnLeave", function(self)
            self.hover = nil
            UpdateViewTabs()
            GameTooltip:Hide()
        end)
        viewTabs[#viewTabs + 1] = t
        prev = t
    end
    UpdateViewTabs()
    return prev
end

local function Build()
    local media = Azaath.media

    frame = CreateFrame("Frame", "AzaathUIInventory", UIParent)
    M.frame = frame
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    local blizzInv = IsBlizzInv()
    local pad, headH, footH, bodyTop = InvPad(), InvHeaderH(), InvFooterH(), InvBodyTop()

    frame:SetWidth(ColumnWidth() * 2 + M.COL_GAP + pad * 2)
    frame:SetHeight(400)
    frame:Hide()
    SetEscCloses(true)

    BuildPanelTextures()

    -- Cabeçalho (arrastável fora do personagem)
    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    header:SetHeight(headH)
    header:EnableMouse(true)
    -- arrastar pelo cabeçalho ou por qualquer parte vazia da janela (os botões de item têm o próprio arrasto).
    -- Junto do personagem (encaixada) também move: a posição fica salva à parte (db.dockPos), mantendo a
    -- altura do personagem; sozinha, vale db.pos. Se o personagem já fechou e ficou o estado velho, solta antes.
    local function DragStart()
        if docked then
            local charMod = GetCharacter()
            if not (charMod and charMod.frame and charMod.frame:IsShown()) then docked, dockHeight = false, nil end
        end
        if InCombatLockdown() and frame:IsProtected() then return end
        frame.azMoving = true
        frame:StartMoving()
    end
    local function DragStop()
        if not frame.azMoving then return end
        frame.azMoving = nil
        frame:StopMovingOrSizing()
        if docked then
            local right, top = frame:GetRight(), frame:GetTop()
            if right and top then M.db.dockPos = { x = right - UIParent:GetRight(), y = top - UIParent:GetTop() } end
        else
            SavePosition()
        end
    end
    for _, w in ipairs({ header, frame }) do
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", DragStart)
        w:SetScript("OnDragStop", DragStop)
    end

    local title = Text(header, fontSection, 19, COL.title)
    title:SetPoint("TOPLEFT", header, "TOPLEFT", pad + 2, -15)
    title:SetText(Azaath.Tracked(Azaath.L("Inventário", "Inventory")))
    if blizzInv then title:Hide() end

    -- Botão "Organizar tudo"
    local sortBagsBtn = CreateFrame("Button", nil, header)
    if blizzInv then
        sortBagsBtn:SetSize(22, 22)
        sortBagsBtn:SetPoint("TOPRIGHT", header, "TOPRIGHT", -pad, -32)
        Azaath.SetBackdrop(sortBagsBtn, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1 })
        sortBagsBtn:SetBackdropColor(0.14, 0.12, 0.09, 0.95)
        sortBagsBtn:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.95)
    else
        sortBagsBtn:SetSize(108, 22)
        sortBagsBtn:SetPoint("TOPRIGHT", header, "TOPRIGHT", -M.PAD, -14)
        Azaath.SetBackdrop(sortBagsBtn, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1 })
        sortBagsBtn:SetBackdropColor(COL.searchBg[1], COL.searchBg[2], COL.searchBg[3], 0.92)
        sortBagsBtn:SetBackdropBorderColor(COL.sepHead[1], COL.sepHead[2], COL.sepHead[3], 0.9)
    end
    local sbIcon = sortBagsBtn:CreateTexture(nil, "ARTWORK")
    if blizzInv then
        sbIcon:SetPoint("TOPLEFT", 2, -2); sbIcon:SetPoint("BOTTOMRIGHT", -2, 2)
        if not TryAtlas(sbIcon, "bags-button-autosort-up") then
            sbIcon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
            sbIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    else
        sbIcon:SetSize(13, 13)
        sbIcon:SetPoint("LEFT", 7, 0)
        sbIcon:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
        sbIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local sbText = Text(sortBagsBtn, media.fontBold, 11, COL.title)
    sbText:SetPoint("LEFT", sbIcon, "RIGHT", 5, 0)
    sbText:SetText(Azaath.L("Organizar tudo", "Sort All"))
    if blizzInv then sbText:Hide() end
    sortBagsBtn:SetScript("OnClick", function()
        if InCombatLockdown() then
            UIErrorsFrame:AddMessage(Azaath.L("Não é possível organizar as bolsas em combate.", "Cannot sort bags in combat."), 1.0, 0.2, 0.2)
            return
        end
        if API.SortBags then
            API.SortBags()
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        end
    end)
    sortBagsBtn:SetScript("OnEnter", function(self)
        sortBagsBtn:SetBackdropBorderColor(COL.gold[1], COL.gold[2], COL.gold[3], 1)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Azaath.L("Organizar tudo", "Sort All"))
        GameTooltip:AddLine(Azaath.L("Organiza automaticamente todos os itens nas suas bolsas.", "Automatically sorts all items in your bags."), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    sortBagsBtn:SetScript("OnLeave", function()
        if blizzInv then
            sortBagsBtn:SetBackdropBorderColor(0.55, 0.45, 0.25, 0.95)
        else
            sortBagsBtn:SetBackdropBorderColor(COL.sepHead[1], COL.sepHead[2], COL.sepHead[3], 0.9)
        end
        GameTooltip:Hide()
    end)

    BuildViewTabs(header)

    -- Busca
    searchBox = CreateFrame("EditBox", "AzaathUIInventorySearch", header)
    searchBox:SetHeight(20)
    searchBox:SetAutoFocus(false)
    searchBox:SetFont(media.font, 12.5, "")
    searchBox:SetTextColor(0.92, 0.92, 0.90)
    searchBox:SetTextInsets(blizzInv and 22 or 8, 22, 0, 0)
    Azaath.SetBackdrop(searchBox, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    if blizzInv then
        searchBox:SetBackdropColor(0.03, 0.03, 0.04, 0.95)
        searchBox:SetBackdropBorderColor(0.40, 0.36, 0.28, 0.95)
        local mag = searchBox:CreateTexture(nil, "OVERLAY")
        mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
        mag:SetSize(13, 13)
        mag:SetPoint("LEFT", searchBox, "LEFT", 6, -1)
        mag:SetVertexColor(0.70, 0.70, 0.68)
    else
        searchBox:SetBackdropColor(COL.searchBg[1], COL.searchBg[2], COL.searchBg[3], 0.96)
        searchBox:SetBackdropBorderColor(COL.searchBd[1], COL.searchBd[2], COL.searchBd[3], 1)
    end

    local sortLabel = BuildSort(header)
    if blizzInv then
        sortLabel:Hide()
        searchBox:SetPoint("TOPLEFT", header, "TOPLEFT", 54, -32)
        searchBox:SetPoint("RIGHT", sortBagsBtn, "LEFT", -8, 0)
    else
        searchBox:SetPoint("TOPLEFT", header, "TOPLEFT", M.PAD, -68)
        searchBox:SetPoint("RIGHT", sortLabel, "LEFT", -22, 0)
    end

    local placeholder = searchBox:CreateFontString(nil, "OVERLAY")
    placeholder:SetFont(media.font, blizzInv and 12 or 13, "")
    placeholder:SetTextColor(0.55, 0.56, 0.58)
    placeholder:SetPoint("LEFT", searchBox, "LEFT", blizzInv and 22 or 9, 0)
    placeholder:SetText(blizzInv and Azaath.L("Procurar", "Search") or Azaath.L("Buscar", "Search"))

    -- "?" dourado
    local help = CreateFrame("Frame", nil, searchBox)
    help:SetWidth(14)
    help:SetHeight(14)
    help:SetPoint("RIGHT", searchBox, "RIGHT", -5, 0)
    help:EnableMouse(true)
    local helpTex = help:CreateTexture(nil, "ARTWORK")
    helpTex:SetTexture(TEX .. "Help")
    helpTex:SetAllPoints(help)
    local helpQ = help:CreateFontString(nil, "OVERLAY")
    helpQ:SetFont(media.fontBold, 11, "")
    helpQ:SetTextColor(0.10, 0.07, 0.02)
    helpQ:SetPoint("CENTER", help, "CENTER", 0.5, 0)
    helpQ:SetText("?")
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(Azaath.L("Busca", "Search"))
        GameTooltip:AddLine(Azaath.L("Digite parte do nome do item: os demais ficam apagados. Esc limpa a busca.",
            "Type part of an item's name: other items dim out. Esc clears the search."),
            0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", function() GameTooltip:Hide() end)

    searchBox:SetScript("OnTextChanged", function(self)
        local text = self:GetText() or ""
        if text == "" then placeholder:Show() else placeholder:Hide() end
        filter = text:lower()
        ApplyFilter()
    end)
    searchBox:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    searchBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    -- Faixa "Mochilas" (Modules/InventoryBags.lua): bolsas equipadas, card ao passar
    -- o mouse, clique mostra só aquela bolsa; espaço livre à direita
    local IB = Azaath.InventoryBags
    if IB then
        M.bagBarH = IB.HEIGHT
        IB.Build(frame, pad, headH + (blizzInv and 4 or 8), ColumnWidth() * 2 + M.COL_GAP, FIRST_BAG, LAST_BAG, function()
            DetachSecure()
            scroll:SetVerticalScroll(0)
            dirty = true
        end)
    else
        M.bagBarH = 0
    end
    if blizzInv and M.blizzGridBg then
        M.blizzGridBg:ClearAllPoints()
        M.blizzGridBg:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -(headH + (M.bagBarH or 0) + 4))
        M.blizzGridBg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 34)
    end

    -- Corpo rolável
    scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetFrameLevel(frame:GetFrameLevel() + 4)
    scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", pad, -((M.bodyTop or (headH + (M.bagBarH or 0))) + bodyTop))
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        DetachSecure() -- o item sob o mouse muda ao rolar
        local v = self:GetVerticalScroll() - delta * (SlotSize() + SPACING) * 2
        self:SetVerticalScroll(max(0, min(v, self:GetVerticalScrollRange())))
        ReattachHovered()
    end)
    child = CreateFrame("Frame", nil, scroll)
    child:SetWidth(1)
    child:SetHeight(1)
    scroll:SetScrollChild(child)

    -- Rodapé: dinheiro
    local footY = blizzInv and 19 or floor(M.FOOTER_H / 2 + 5)

    moneyBox = CreateFrame("Frame", nil, frame)
    moneyBox:SetFrameLevel(frame:GetFrameLevel() + 5)
    moneyBox:SetWidth(200)
    moneyBox:SetHeight(20)
    if blizzInv then
        moneyBox:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -12, footY)
    else
        moneyBox:SetPoint("LEFT", frame, "BOTTOMLEFT", M.PAD + 2, footY)
    end
    moneyBox.coins = {}
    for i = 1, 3 do
        local icon = moneyBox:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(M.COIN_TEX[i])
        icon:SetWidth(blizzInv and 12 or 14)
        icon:SetHeight(blizzInv and 12 or 14)
        local text = Text(moneyBox, blizzInv and media.fontBold or media.fontTitleB, blizzInv and 13 or 17, blizzInv and { 1, 1, 1 } or COL.number)
        text:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        moneyBox.coins[i] = { icon = icon, text = text }
    end
    moneyBox:EnableMouse(true)
    moneyBox:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(Azaath.L("Dinheiro", "Money"))
        GameTooltip:AddLine(Azaath.FormatMoney(GetMoney()), 1, 1, 1)
        GameTooltip:Show()
    end)
    moneyBox:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- Mini Menu Radial de Consumíveis
    local miniRadialBtn = CreateFrame("Button", nil, frame)
    miniRadialBtn:SetFrameLevel(frame:GetFrameLevel() + 5)
    if blizzInv then
        miniRadialBtn:SetSize(20, 20)
        miniRadialBtn:SetPoint("LEFT", frame, "BOTTOMLEFT", 14, footY)
    else
        miniRadialBtn:SetSize(96, 22)
        miniRadialBtn:SetPoint("RIGHT", frame, "BOTTOMRIGHT", -M.PAD, footY)
    end
    Azaath.SetBackdrop(miniRadialBtn, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1 })
    if blizzInv then
        miniRadialBtn:SetBackdropColor(0.10, 0.08, 0.06, 0.92)
        miniRadialBtn:SetBackdropBorderColor(0.50, 0.40, 0.24, 0.90)
    else
        miniRadialBtn:SetBackdropColor(COL.searchBg[1], COL.searchBg[2], COL.searchBg[3], 0.92)
        miniRadialBtn:SetBackdropBorderColor(COL.sepHead[1], COL.sepHead[2], COL.sepHead[3], 0.9)
    end

    local mrBtnIcon = miniRadialBtn:CreateTexture(nil, "ARTWORK")
    mrBtnIcon:SetSize(13, 13)
    if blizzInv then mrBtnIcon:SetPoint("CENTER", 0, 0) else mrBtnIcon:SetPoint("LEFT", 7, 0) end
    mrBtnIcon:SetTexture(media.path .. "Ring.tga")
    mrBtnIcon:SetVertexColor(COL.gold[1], COL.gold[2], COL.gold[3], 0.9)

    local mrBtnText = Text(miniRadialBtn, media.fontBold, 11, COL.title)
    mrBtnText:SetPoint("LEFT", mrBtnIcon, "RIGHT", 5, 0)
    mrBtnText:SetText("Radial (G)")
    M.lockText = nil
    if blizzInv then mrBtnText:Hide() end

    -- "Trancar item"
    local IL = Azaath.InventoryLock
    if IL then
        local lockBtn = CreateFrame("Button", nil, frame)
        lockBtn:SetFrameLevel(frame:GetFrameLevel() + 5)
        if blizzInv then
            lockBtn:SetSize(20, 20)
            lockBtn:SetPoint("LEFT", miniRadialBtn, "RIGHT", 4, 0)
        else
            lockBtn:SetSize(104, 22)
            lockBtn:SetPoint("RIGHT", miniRadialBtn, "LEFT", -8, 0)
        end
        Azaath.SetBackdrop(lockBtn, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1 })
        local lkIcon = lockBtn:CreateTexture(nil, "ARTWORK")
        lkIcon:SetSize(12, 12)
        if blizzInv then lkIcon:SetPoint("CENTER", 0, 0) else lkIcon:SetPoint("LEFT", 7, 0) end
        lkIcon:SetTexture(media.path .. IL.ICON)
        local lkText = Text(lockBtn, media.fontBold, 11, COL.title)
        lkText:SetPoint("LEFT", lkIcon, "RIGHT", 5, 0)
        lkText:SetText(Azaath.L("Trancar item", "Lock item"))
        M.lockText = lkText
        if blizzInv then lkText:Hide() end
        local function Paint(on)
            local bd = on and COL.gold or (blizzInv and { 0.50, 0.40, 0.24 } or COL.sepHead)
            local bg = blizzInv and { 0.10, 0.08, 0.06 } or COL.searchBg
            lockBtn:SetBackdropColor(bg[1], bg[2], bg[3], 0.92)
            lockBtn:SetBackdropBorderColor(bd[1], bd[2], bd[3], on and 1 or 0.9)
            lkIcon:SetVertexColor(on and 1 or 0.8, on and 0.92 or 0.8, on and 0.7 or 0.8)
            lkText:SetTextColor((on and COL.gold or COL.title)[1], (on and COL.gold or COL.title)[2],
                (on and COL.gold or COL.title)[3])
        end
        Paint(false)
        IL.onModeChanged = function(on)
            Paint(on)
            DetachSecure() -- o botão seguro sob o mouse refaz o clique direito
            ReattachHovered()
        end
        lockBtn:SetScript("OnClick", function() IL.SetMode(not IL.mode) end)
        lockBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(Azaath.L("Trancar item", "Lock item"))
            GameTooltip:AddLine(Azaath.L("Ligado, clicar num item tranca ou destrava. Item trancado não é vendido ",
                "When enabled, clicking an item locks or unlocks it. Locked items cannot be sold ")
                .. Azaath.L("nem destruído (cadeado no canto). Clique de novo ou feche a mochila para sair.",
                "or destroyed (corner padlock). Click again or close bags to exit."), 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        lockBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        frame:HookScript("OnHide", function() if IL.mode then IL.SetMode(false) end end)
        M.lockBtn, M.lockText, M.lockIcon = lockBtn, lkText, lkIcon
    end

    local miniRadial = CreateFrame("Frame", "AzaathUIInventoryMiniRadial", frame)
    miniRadial:SetSize(120, 120)
    miniRadial:SetPoint("RIGHT", frame, "LEFT", -14, -64)
    miniRadial:SetFrameStrata("HIGH")
    miniRadial:EnableMouse(false)
    miniRadial:Hide()
    M.miniRadial = miniRadial -- no modo "painel" fica preso embaixo do painel Equipado (M:SyncEquipPanel)

    local wheelHost = CreateFrame("Frame", nil, miniRadial)
    wheelHost:SetAllPoints(miniRadial)

    local wheelDisc = wheelHost:CreateTexture(nil, "BACKGROUND")
    wheelDisc:SetSize(116, 116)
    wheelDisc:SetPoint("CENTER")
    wheelDisc:SetTexture(media.path .. "Disc.tga")
    wheelDisc:SetVertexColor(0.03, 0.04, 0.05, 0.85)

    local wheelRing = wheelHost:CreateTexture(nil, "BORDER")
    wheelRing:SetSize(118, 118)
    wheelRing:SetPoint("CENTER")
    wheelRing:SetTexture(media.path .. "Ring.tga")
    wheelRing:SetVertexColor(COL.gold[1], COL.gold[2], COL.gold[3], 0.45)

    local wheelCenterKey = Text(wheelHost, fontSection, 13, COL.gold)
    wheelCenterKey:SetPoint("CENTER", 0, 0)
    wheelCenterKey:SetAlpha(0.70)
    wheelCenterKey:SetText("G")

    local mrSlots = {}
    local draggingSlot, draggingItemID
    local dragGhost = CreateFrame("Frame", nil, UIParent)
    dragGhost:SetSize(24, 24)
    dragGhost:SetFrameStrata("TOOLTIP")
    dragGhost:EnableMouse(false)
    dragGhost:Hide()
    dragGhost.tex = dragGhost:CreateTexture(nil, "OVERLAY")
    dragGhost.tex:SetAllPoints()
    dragGhost.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    dragGhost:SetScript("OnUpdate", function(self)
        local x, y = _G.GetCursorPosition()
        local s = UIParent:GetEffectiveScale() or 1
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
    end)

    local function GetRadialSaved()
        local AC = Azaath.ActionCam
        return (AC and AC.GetRadialConsumables and AC.GetRadialConsumables())
            or (Azaath.db and Azaath.db.actioncam and Azaath.db.actioncam.radialConsumables)
            or {}
    end

    local function SetRadialSlot(slotIdx, itemID)
        if Azaath.ActionCam and Azaath.ActionCam.SetRadialConsumableSlot then
            Azaath.ActionCam.SetRadialConsumableSlot(slotIdx, itemID)
        elseif Azaath.db and Azaath.db.actioncam then
            Azaath.db.actioncam.radialConsumables = Azaath.db.actioncam.radialConsumables or {}
            Azaath.db.actioncam.radialConsumables[slotIdx] = itemID
        end
    end

    local function RefreshMiniRadial()
        local saved = GetRadialSaved()
        for i = 1, 8 do
            local btn = mrSlots[i]
            local id = tonumber(saved[i])
            if id and id > 0 then
                local icon = (_G.C_Item and _G.C_Item.GetItemIconByID and _G.C_Item.GetItemIconByID(id))
                    or (_G.GetItemIcon and _G.GetItemIcon(id))
                    or 134400
                btn.icon:SetTexture(icon)
                btn.icon:Show()
                btn.plus:Hide()
                local count = (_G.C_Item and _G.C_Item.GetItemCount and _G.C_Item.GetItemCount(id, false, true))
                    or (_G.GetItemCount and _G.GetItemCount(id, false, true))
                    or 0
                btn.count:SetText(count > 0 and tostring(count) or "0")
                btn.count:SetTextColor(count > 0 and COL.number[1] or 0.85, count > 0 and COL.number[2] or 0.30, count > 0 and COL.number[3] or 0.28)
                btn.rim:SetVertexColor(COL.gold[1], COL.gold[2], COL.gold[3], 0.80)
            else
                btn.icon:Hide()
                btn.plus:Show()
                btn.count:SetText("")
                btn.rim:SetVertexColor(COL.line1[1], COL.line1[2], COL.line1[3], 0.85)
            end
        end
    end

    local function PlaceRadialItem(slotIdx)
        local kind, itemID = _G.GetCursorInfo()
        if kind == "item" and itemID then
            _G.ClearCursor()
            SetRadialSlot(slotIdx, itemID)
            RefreshMiniRadial()
            return true
        end
        return false
    end

    for i = 1, 8 do
        local angle = 2 * math.pi * (i - 1) / 8
        local rx = 39 * math.sin(angle)
        local ry = 39 * math.cos(angle)

        local btn = CreateFrame("Button", nil, wheelHost)
        btn:SetSize(26, 26)
        btn:SetPoint("CENTER", wheelHost, "CENTER", rx, ry)
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:RegisterForDrag("LeftButton")

        local bg = btn:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetTexture(media.path .. "Inventory\\SlotRound.tga")
        bg:SetVertexColor(0.14, 0.14, 0.16, 0.95)

        local mask = btn:CreateMaskTexture()
        mask:SetSize(22, 22)
        mask:SetPoint("CENTER")
        mask:SetTexture(media.path .. "Inventory\\RoundMask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")

        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetSize(22, 22)
        btn.icon:SetPoint("CENTER")
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.icon:AddMaskTexture(mask)
        btn.icon:Hide()

        btn.rim = btn:CreateTexture(nil, "OVERLAY")
        btn.rim:SetSize(28, 28)
        btn.rim:SetPoint("CENTER")
        btn.rim:SetTexture(media.path .. "MapUI\\Rim.tga")

        btn.plus = Text(btn, media.fontBold, 11, COL.dim)
        btn.plus:SetPoint("CENTER", 0, 0)
        btn.plus:SetText("+")

        btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        btn.count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 2, -2)

        btn:SetScript("OnClick", function(_, mouseBtn)
            if PlaceRadialItem(i) then return end
            if mouseBtn == "RightButton" then
                SetRadialSlot(i, nil)
                RefreshMiniRadial()
            end
        end)
        btn:SetScript("OnReceiveDrag", function()
            PlaceRadialItem(i)
        end)
        btn:SetScript("OnDragStart", function()
            local saved = GetRadialSaved()
            local id = tonumber(saved[i])
            if not id or id <= 0 then return end
            draggingSlot = i
            draggingItemID = id
            local icon = (_G.C_Item and _G.C_Item.GetItemIconByID and _G.C_Item.GetItemIconByID(id))
                or (_G.GetItemIcon and _G.GetItemIcon(id))
                or 134400
            dragGhost.tex:SetTexture(icon)
            dragGhost:Show()
            btn.icon:SetAlpha(0.35)
        end)
        btn:SetScript("OnDragStop", function()
            btn.icon:SetAlpha(1)
            dragGhost:Hide()
            if not draggingSlot then return end
            local srcSlot, srcID = draggingSlot, draggingItemID
            draggingSlot, draggingItemID = nil, nil

            local targetSlot = nil
            for j = 1, 8 do
                if mrSlots[j]:IsMouseOver() then
                    targetSlot = j
                    break
                end
            end
            if targetSlot == srcSlot then
                return
            elseif targetSlot then
                local saved = GetRadialSaved()
                local dstID = tonumber(saved[targetSlot])
                SetRadialSlot(targetSlot, srcID)
                SetRadialSlot(srcSlot, (dstID and dstID > 0) and dstID or nil)
            else
                -- Arrastado para fora: remove o item (inclusive itens zerados)
                SetRadialSlot(srcSlot, nil)
            end
            RefreshMiniRadial()
        end)
        btn:SetScript("OnEnter", function(self)
            local saved = GetRadialSaved()
            local id = tonumber(saved[i])
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if id and id > 0 then
                GameTooltip:SetItemByID(id)
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(Azaath.L("Arraste outro item para substituir", "Drag another item to replace"), 0.7, 0.85, 0.7)
                GameTooltip:AddLine(Azaath.L("Arraste para fora ou clique direito para remover", "Drag outside or right-click to remove"), 0.9, 0.45, 0.45)
            else
                GameTooltip:SetText(format(Azaath.L("Slot Radial %d (Vazio)", "Radial Slot %d (Empty)"), i))
                GameTooltip:AddLine(Azaath.L("Arraste um consumível da mochila para cá", "Drag a consumable from your bag here"), 0.8, 0.8, 0.8, true)
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

        btn.idx, btn.bg, btn.mask = i, bg, mask
        mrSlots[i] = btn
    end
    -- a skin Azaath (InventorySkin.lua) veste o mini radial com a arte do menu G
    M.mini = { frame = miniRadial, host = wheelHost, disc = wheelDisc, ring = wheelRing, key = wheelCenterKey,
               slots = mrSlots, refresh = function() RefreshMiniRadial() end }

    miniRadialBtn:SetScript("OnClick", function()
        local EP = Azaath.InventoryEquip
        if M:OpenMode() == "panel" and not (EP and EP.IsShown()) then
            miniRadial:Hide()
            return
        end
        if miniRadial:IsShown() then
            miniRadial:Hide()
        else
            RefreshMiniRadial()
            miniRadial:Show()
        end
    end)
    miniRadialBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(COL.gold[1], COL.gold[2], COL.gold[3], 0.95)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(Azaath.L("Mini Menu Radial (G)", "Mini Radial Menu (G)"))
        GameTooltip:AddLine(Azaath.L("Clique para mostrar/ocultar os 8 slots de consumíveis.", "Click to show/hide the 8 consumable slots."), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    miniRadialBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(COL.sepHead[1], COL.sepHead[2], COL.sepHead[3], 0.9)
        GameTooltip:Hide()
    end)

    -- peças que a skin Azaath (Modules/InventorySkin.lua) reveste e reposiciona
    M.ui = { header = header, title = title, search = searchBox, placeholder = placeholder, sortLabel = sortLabel,
             sortButtons = sortButtons, sortBagsBtn = sortBagsBtn, sortBagsText = sbText,
             viewTabs = viewTabs, scroll = scroll, money = moneyBox,
             radialBtn = miniRadialBtn, radialText = mrBtnText, radialIcon = mrBtnIcon,
             headerTex = headerTex, bodyTex = bodyTex, footerTex = footerTex, pad = M.PAD, footerH = M.FOOTER_H }
    local skin = Azaath.InventorySkin
    if skin and skin.Active() then skin.Apply(M) end

    if Azaath.ActionCam and Azaath.ActionCam.OnRadialConsumablesChanged then
        Azaath.ActionCam.OnRadialConsumablesChanged(RefreshMiniRadial)
    end
    RefreshMiniRadial()

    frame:SetScript("OnShow", function()
        RefreshMiniRadial()
        if InCombatLockdown() and USE_SECURE and M.db.combatUse then
            if dirty then
                dirty = false
                combatDirty = true
                UpdateCombatSlots()
            end
            return
        end
        -- abre o personagem junto (exceto quando o jogo abriu as bolsas num vendedor etc.)
        local charMod = GetCharacter()
        if M.db.unified ~= false and charMod and not charMod.frame:IsShown()
            and not IsInteracting() and not InCombatLockdown() then
            charMod:Open(true) -- o OnShow do personagem chama M:Reposition()
        else
            M:Reposition()
        end
    end)
    -- fechar a nossa janela fecha as bolsas da Blizzard e o personagem
    frame:SetScript("OnHide", function()
        searchBox:ClearFocus()
        -- a escolha de uma bolsa só vale enquanto a mochila está aberta
        if Azaath.InventoryBags and Azaath.InventoryBags.selected then
            Azaath.InventoryBags.selected = nil
            dirty = true
        end
        DetachSecure()
        if InCombatLockdown() and USE_SECURE and M.db.combatUse then return end
        if M.db.unified ~= false then
            local charMod = GetCharacter()
            if charMod and charMod.frame:IsShown() then
                charMod:Close(true)
            end
        end
        if not frame.azClosing then
            frame.azClosing = true
            local ok, err = pcall(function()
                if _G.CloseAllBags then
                    _G.CloseAllBags()
                elseif _G.CloseBackpack then
                    _G.CloseBackpack()
                end
                if AnyBagOpen() then
                    if _G.CloseBackpack then _G.CloseBackpack() end
                    if _G.CloseBag then
                        for bag = FIRST_BAG, LAST_BAG do
                            _G.CloseBag(bag)
                        end
                    end
                    local combined = _G.ContainerFrameCombinedBags
                    if combined and combined:IsShown()
                        and not (combined.IsProtected and combined:IsProtected() and InCombatLockdown()) then
                        combined:Hide()
                    end
                end
            end)
            frame.azClosing = nil
            if not ok and _G.geterrorhandler then _G.geterrorhandler()(err) end
        end
    end)
    frame:SetScript("OnUpdate", function(self, elapsed)
        if not dirty then return end
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < THROTTLE then return end
        self.elapsed = 0
        if InCombatLockdown() and USE_SECURE and M.db.combatUse then
            dirty = false
            combatDirty = true
            UpdateCombatSlots()
            return
        end
        Rebuild()
    end)

    if USE_SECURE and M.db and M.db.combatUse and not toggleButton then
        toggleButton = CreateFrame("Button", "AzaathUIInventoryToggle", UIParent, "SecureHandlerClickTemplate")
        toggleButton:SetFrameRef("inv", frame)
        toggleButton:SetAttribute("_onclick", M.TOGGLE_SNIPPET)
        toggleButton:RegisterForClicks("AnyUp")
        toggleButton:SetScript("PostClick", function()
            if not InCombatLockdown() then M:Toggle() end
        end)
        bindOwner = CreateFrame("Frame")
    end
end

-- Encaixa à direita do personagem (tela de personagem aberta) ou volta para a
-- posição salva/padrão. Também refaz o layout, pois a altura muda.
function M:Reposition()
    if not frame or (InCombatLockdown() and USE_SECURE and M.db.combatUse) then return end
    frame:ClearAllPoints()
    if IsMerchantActive() then
        docked, dockHeight = false, nil
        frame:SetScale(0.80)
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -28, 20)
        if frame:IsShown() then Rebuild() else dirty = true end
        return
    end
    frame:SetScale(1)
    local charMod = GetCharacter()
    local doll = charMod and charMod.frame:IsShown() and charMod.doll
    if doll then
        docked = true
        local scale = doll:GetEffectiveScale() / frame:GetEffectiveScale()
        dockHeight = doll:GetHeight() * scale
        local dp = M.db.dockPos
        if dp then
            frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", dp.x, dp.y)
        else
            frame:SetPoint("TOPLEFT", doll, "TOPRIGHT", DOCK_GAP * scale, 0)
        end
    else
        docked, dockHeight = false, nil
        local pos = M.db.pos
        if pos then
            frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", pos.x, pos.y)
        elseif M:OpenMode() == "panel" then
            frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -60) -- painel + radial cabem na altura
        else
            frame:SetPoint("RIGHT", UIParent, "RIGHT", -40, 20)
        end
    end
    if frame:IsShown() then Rebuild() else dirty = true end
    M:SyncEquipPanel()
end

-- Forma de abrir: "camera" (personagem no mundo), "panel" (painel Equipado ao
-- lado) ou "bags" (só a mochila). "unified" continua valendo para a câmera.
function M:OpenMode()
    -- "panel"/"bags" são escolhas explícitas: valem mesmo que o antigo
    -- "unified" (abrir com o personagem) tenha ficado ligado de outra versão.
    local m = self.db.openMode
    if m == "panel" or m == "bags" then return m end
    return self.db.unified ~= false and "camera" or "bags"
end

function M:SyncEquipPanel()
    local EP, radial = Azaath.InventoryEquip, M.miniRadial
    if not (EP and frame) then return end
    local panelMode = frame:IsShown() and M:OpenMode() == "panel" and not IsMerchantActive()
    EP.SetToggle(frame, panelMode, not M.db.equipHidden)
    if panelMode and not M.db.equipHidden then
        EP.Show(frame, radial)
        M.radialOnPanel = true
    else
        EP.Hide()
        if radial and (M:OpenMode() == "panel" or M.radialOnPanel) then
            M.radialOnPanel = nil
            radial:ClearAllPoints()
            radial:SetPoint("RIGHT", frame, "LEFT", -14, -64)
            radial:Hide()
        end
    end
end

--------------------------------------------------------------------------------
-- Espelho das bolsas da Blizzard
--------------------------------------------------------------------------------
AnyBagOpen = function()
    local combined = _G.ContainerFrameCombinedBags
    if combined and combined:IsShown() then return true end

    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then
            local id = f.GetBagID and f:GetBagID() or f:GetID()
            if id and id >= FIRST_BAG and id <= LAST_BAG then
                return true
            end
        end
    end

    local CC = _G.C_Container
    for bag = FIRST_BAG, LAST_BAG do
        if CC and CC.IsBagOpen and CC.IsBagOpen(bag) then return true end
        if _G.IsBagOpen and _G.IsBagOpen(bag) then return true end
    end
    return false
end

local function Sync()
    if frame and frame.azClosing then return end
    if InCombatLockdown() and USE_SECURE and M.db.combatUse then return end
    if AnyBagOpen() then
        if not frame:IsShown() then
            frame:Show()
            if frame.Raise then frame:Raise() end -- acima da janela combinada da Blizzard
        end
    elseif frame:IsShown() then
        frame:Hide()
    end
end

-- Liga/desliga o mouse da árvore inteira: além dos itens, a janela tem
-- retrato, botão de fechar e o quadro de dinheiro (com botões filhos), que
-- invisíveis ainda capturariam cliques.
local function SetMouseTree(f, enabled)
    if f.EnableMouse then
        if not (f.IsProtected and f:IsProtected() and InCombatLockdown()) then
            pcall(f.EnableMouse, f, enabled)
        end
    end
    for _, kid in ipairs({ f:GetChildren() }) do
        SetMouseTree(kid, enabled)
    end
end

-- Janela da Blizzard para uma bolsa 0-4: invisível e sem mouse (continua aberta
-- por baixo). Reutilizada para o banco (5-11): volta ao normal.
local function OnGenerateFrame(containerFrame, size, id)
    local hide = id and id >= FIRST_BAG and id <= LAST_BAG
    containerFrame:SetAlpha(hide and 0 or 1)
    SetMouseTree(containerFrame, not hide)
    Sync()
end

-- Varredura genérica (cliente moderno, onde ContainerFrame_GenerateFrame pode
-- não existir): depois de qualquer abrir/fechar de bolsa, aplica a mesma regra
-- às janelas de bolsa visíveis e à janela combinada (se houver).
local function ScanBagFrames()
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then
            local id = f.GetBagID and f:GetBagID() or f:GetID()
            OnGenerateFrame(f, 0, id)
        end
    end
    local combined = _G.ContainerFrameCombinedBags
    if combined and combined:IsShown() then
        combined:SetAlpha(0)
        SetMouseTree(combined, false)
    end
    Sync()
end

local BAG_FUNCTIONS = {
    "ToggleBackpack", "OpenBackpack", "CloseBackpack", "ToggleBag", "OpenBag", "CloseBag",
    "OpenAllBags", "CloseAllBags", "ToggleAllBags",
}

--------------------------------------------------------------------------------
-- Métodos públicos de abertura/fechamento
--------------------------------------------------------------------------------
-- refaz o layout no próximo quadro (chips da skin Azaath etc.)
function M:Refresh()
    dirty = true
end

function M:IsOpen()
    return frame and frame:IsShown()
end

function M:Toggle()
    if InCombatLockdown() and USE_SECURE and M.db.combatUse then return end
    local charMod = (M.db.unified ~= false) and GetCharacter()
    local charShown = charMod and charMod.frame:IsShown()
    local invShown = frame and frame:IsShown()

    if invShown or charShown then
        self:Close()
    else
        self:Open()
    end
end

function M:Open(fromChar)
    if not frame or (InCombatLockdown() and USE_SECURE and M.db.combatUse) then return end
    if not frame:IsShown() then
        if not AnyBagOpen() then
            if _G.OpenAllBags then
                _G.OpenAllBags()
            elseif _G.ToggleBackpack then
                _G.ToggleBackpack()
            end
        end
        frame:Show() -- o OnShow abre o personagem (modo unificado)
    end
    -- aberto pelo jogador (botão/atalho): fora de mercador, mostra o personagem
    if not fromChar and M.db.unified ~= false and not IsMerchantActive() then
        local charMod = GetCharacter()
        if charMod and not charMod.frame:IsShown() then
            charMod:Open(true)
        end
    end
end

function M:Close(fromChar)
    if not frame or (InCombatLockdown() and USE_SECURE and M.db.combatUse) then return end
    if frame:IsShown() then
        frame:Hide() -- o OnHide fecha as bolsas da Blizzard e o personagem
    end
    if not fromChar and M.db.unified ~= false then
        local charMod = GetCharacter()
        if charMod and charMod.frame:IsShown() then
            charMod:Close(true)
        end
    end
end

--------------------------------------------------------------------------------
-- Eventos
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "ITEM_LOCK_CHANGED" then
        -- só o estado de "travado" (arrastando): atualiza o botão direto
        local list = arg1 and buttons[arg1]
        local b = list and arg2 and list[arg2]
        if b and b:IsShown() then
            local _, _, locked = GetContainerItemInfo(arg1, arg2)
            if b.icon then
                b.icon:SetDesaturated(locked and true or false)
            end
        end
    elseif event == "BAG_UPDATE_COOLDOWN" then
        for bag, list in pairs(buttons) do
            for slot, b in pairs(list) do
                if b:IsShown() then UpdateCooldown(b, bag, slot) end
            end
        end
    elseif event == "PLAYER_MONEY" then
        UpdateMoney()
    elseif event == "PLAYER_STARTED_MOVING" and M.db.keepOnMove ~= false then
        -- andar com as bolsas abertas: só o personagem fecha (Character.lua),
        -- e o OnHide dele devolve o inventário para a posição solta
        return
    elseif event == "PLAYER_STARTED_MOVING" or event == "PLAYER_REGEN_DISABLED" then
        -- PLAYER_REGEN_DISABLED chega antes do bloqueio de combate: última
        -- chance de esconder o botão seguro
        DetachSecure()
        if event == "PLAYER_REGEN_DISABLED" and USE_SECURE and M.db.combatUse then
            SetEscCloses(false)
        elseif frame and frame:IsShown() then
            M:Close()
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        SetEscCloses(true)
        EnsureCombatUseButtons()
        if combatDirty then
            combatDirty = false
            dirty = true
            if frame and frame:IsShown() then Rebuild() end
        end
        if frame and not frame:IsShown() and AnyBagOpen() then
            if _G.CloseAllBags then _G.CloseAllBags() end
        end
    elseif event == "UPDATE_BINDINGS" then
        UpdateCombatBinding()
    elseif event == "MERCHANT_SHOW" or event == "BANKFRAME_OPENED" or event == "MAIL_SHOW" or event == "AUCTION_HOUSE_SHOW" then
        if M.db and M.db.autoOpen and not (InCombatLockdown and InCombatLockdown()) and not M:IsOpen() then
            M:Open()
        end
    elseif event == "MERCHANT_CLOSED" or event == "BANKFRAME_CLOSED" or event == "MAIL_CLOSED" or event == "AUCTION_HOUSE_CLOSED" then
        if M.db and M.db.autoOpen and M:IsOpen() and not (InCombatLockdown and InCombatLockdown()) then
            M:Close()
        end
    else
        dirty = true -- BAG_UPDATE, PLAYER_ENTERING_WORLD, UPDATE_INVENTORY_DURABILITY
        if event == "PLAYER_ENTERING_WORLD" then
            UpdateCombatBinding()
            EnsureCombatUseButtons()
        elseif event == "BAG_UPDATE" then
            EnsureCombatUseButtons()
        end
    end
end)

--------------------------------------------------------------------------------
-- Ciclo de vida
--------------------------------------------------------------------------------
function M:OnInitialize()
    self.db = Azaath.db.inventory
    if type(self.db.collapsed) ~= "table" then self.db.collapsed = {} end
    if not SORTERS[self.db.sort or ""] then self.db.sort = "recent" end
    if not self.db.viewMode then self.db.viewMode = "az" end
    self.db.openMode = self:OpenMode() -- "unified" manda (assistente e bancos antigos só conhecem ele)
end

function M:OnEnable()
    if not self.db.enabled then return end
    -- Reagent bag é slot 5 no cliente moderno; banco começa em 6+, então é seguro.
    if Azaath.IS_MODERN then LAST_BAG = 5 end
    TEX = Azaath.media.path .. "Inventory\\"
    local function SyncInvLocale()
        for _, c in ipairs(CATEGORIES) do c.label = Azaath.L(c.pt, c.en) end
        for _, s in ipairs(SORTS) do
            s.tip = Azaath.L(s.tipPt, s.tipEn)
            s.desc = Azaath.L(s.descPt, s.descEn)
        end
        for _, v in ipairs(VIEW_MODES) do
            v.label = Azaath.L(v.pt, v.en)
            v.tip = Azaath.L(v.tipPt, v.tipEn)
            v.desc = Azaath.L(v.descPt, v.descEn)
        end
        if M.ui then
            if M.ui.title then M.ui.title:SetText(Azaath.Tracked(Azaath.L("Inventário", "Inventory"))) end
            if M.ui.sortLabel then M.ui.sortLabel:SetText(Azaath.L("Ordenar", "Sort")) end
            if M.ui.sortBagsText then M.ui.sortBagsText:SetText(Azaath.L("Organizar tudo", "Sort All")) end
            if M.ui.placeholder and not (Azaath.InventorySkin and Azaath.InventorySkin.Active()) then
                M.ui.placeholder:SetText(IsBlizzInv() and Azaath.L("Procurar", "Search") or Azaath.L("Buscar", "Search"))
            end
            if M.ui.viewTabs then
                for _, t in ipairs(M.ui.viewTabs) do
                    if t.def and t.text then
                        t.text:SetText(IsBlizzInv() and t.def.label or Azaath.Tracked(t.def.label))
                        t:SetWidth((t.text:GetStringWidth() or 50) + (IsBlizzInv() and 10 or 12))
                    end
                end
            end
        end
        if M.blizzTitle then M.blizzTitle:SetText(Azaath.L("Mochila combinada", "Combined Backpack")) end
        if M.lockText then M.lockText:SetText(Azaath.L("Trancar item", "Lock item")) end
        if M.Refresh then M:Refresh() end
    end
    SyncInvLocale()
    Azaath:RegisterRelocalize(SyncInvLocale)

    ROUND_OK = UIParent.CreateMaskTexture ~= nil
    USE_SECURE = Azaath.IS_MODERN and true or false
    LoadFonts()
    BuildClassMap()
    if USE_SECURE then CreateSecureUse() end
    Build()
    UpdateCombatBinding()

    if ContainerFrame_GenerateFrame then
        hooksecurefunc("ContainerFrame_GenerateFrame", OnGenerateFrame)
    end
    if ContainerFrame_OnHide then
        hooksecurefunc("ContainerFrame_OnHide", Sync)
    end
    -- No cliente moderno (ContainerFrameMixin), as funções globais acima não existem:
    -- monitoramos diretamente OnShow/OnHide das janelas de bolsa para evitar dessincronia.
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local cf = _G["ContainerFrame" .. i]
        if cf and cf.HookScript then
            cf:HookScript("OnShow", function(self)
                local id = self.GetBagID and self:GetBagID() or self:GetID()
                OnGenerateFrame(self, 0, id)
            end)
            cf:HookScript("OnHide", Sync)
        end
    end
    local combined = _G.ContainerFrameCombinedBags
    if combined and combined.HookScript then
        combined:HookScript("OnShow", function(self)
            self:SetAlpha(0)
            SetMouseTree(self, false)
            Sync()
        end)
        combined:HookScript("OnHide", Sync)
    end
    for _, fn in ipairs(BAG_FUNCTIONS) do
        if _G[fn] then hooksecurefunc(fn, ScanBagFrames) end
    end

    -- Diagnóstico rápido: /azaath bagdiag (também fica em AzaathUIDB.bagDiag)
    if Azaath.commands and not Azaath.commands.bagdiag then
        Azaath.commands.bagdiag = function()
            local f = frame
            local cb = _G.ContainerFrameCombinedBags
            local d = {
                skin = tostring(Azaath.db and Azaath.db.skin),
                style = tostring(GetInvStyle()),
                enabled = tostring(M.db and M.db.enabled),
                viewMode = tostring(M.db and M.db.viewMode),
                openMode = tostring(M.db and M.db.openMode),
                unified = tostring(M.db and M.db.unified),
                frame = tostring(f ~= nil),
                shown = tostring(f and f:IsShown() or false),
                blizzShown = tostring(cb and cb:IsShown() or false),
                blizzAlpha = tostring(cb and cb:GetAlpha() or -1),
            }
            if Azaath.db then Azaath.db.bagDiag = d end
            for _, k in ipairs({ "skin", "style", "enabled", "viewMode", "openMode", "unified",
                                 "frame", "shown", "blizzShown", "blizzAlpha" }) do
                Azaath:Print("bagdiag " .. k .. " = " .. tostring(d[k]))
            end
        end
    end

    for _, e in ipairs({ "BAG_UPDATE", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN", "PLAYER_MONEY",
                         "PLAYER_ENTERING_WORLD", "UPDATE_INVENTORY_DURABILITY", "QUEST_ACCEPTED", "QUEST_REMOVED",
                         "PLAYER_STARTED_MOVING", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_BINDINGS",
                         "MERCHANT_SHOW", "MERCHANT_CLOSED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
                         "MAIL_SHOW", "MAIL_CLOSED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
        Azaath.SafeRegister(events, e)
    end
end
