--[[----------------------------------------------------------------------------
    AzaathUI - Modules/AmmoFrame.lua
    Contador compacto e editável de munições (Opção 2: Losango + Pílula).

      * Exibe o ícone da munição equipada (flecha, bala ou arma arremessável)
        recortado no losango estilo Azaath/BDO e a quantidade total restante no
        inventário + slot de munição na pílula logo abaixo.
      * Oculta-se automaticamente quando o personagem não utiliza munição
        (a menos que "Mostrar sempre" ou o Modo de Edição estejam ativos).
      * Alerta visual quando a contagem cai até o limite configurado.
      * Editável pelo Modo de Edição (/azaath edit) e pelo painel /azaath.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("AmmoFrame")

local _G = _G
local ipairs, pcall, tostring, type = ipairs, pcall, tostring, type
local floor, max, min, format = math.floor, math.max, math.min, string.format
local GetInventorySlotInfo = _G.GetInventorySlotInfo
local GetInventoryItemTexture = _G.GetInventoryItemTexture
local GetInventoryItemLink = _G.GetInventoryItemLink
local GetInventoryItemCount = _G.GetInventoryItemCount
local GetItemCount = (_G.C_Item and _G.C_Item.GetItemCount) or _G.GetItemCount
local GetItemInfoInstant = (_G.C_Item and _G.C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant

local DEFAULT_ARROW_TEX  = "Interface\\Icons\\INV_Ammo_Arrow_02"
local DEFAULT_BULLET_TEX = "Interface\\Icons\\INV_Ammo_Bullet_02"

-- Subclasses de arma à distância que consomem munição (classID == 2)
local RANGED_AMMO_SUBCLASS = {
    [2]  = 2, -- Arco -> Flecha (projectile subclass 2)
    [18] = 2, -- Besta -> Flecha (projectile subclass 2)
    [3]  = 3, -- Arma de Fogo -> Bala (projectile subclass 3)
}

local frame
local eventsRegistered = false

local function BDOTex(n) return Azaath.media.path .. "BDO\\Bar\\" .. n end

local function SafeSlotID(slotName)
    if not GetInventorySlotInfo then return nil end
    local ok, id = pcall(GetInventorySlotInfo, slotName)
    if ok and type(id) == "number" then return id end
    return nil
end

local function SafeItemCount(item)
    if not (item and GetItemCount) then return nil end
    local ok, n = pcall(GetItemCount, item, false)
    if ok and type(n) == "number" and not Azaath.IsSecret(n) then return n end
    return nil
end

local function SafeItemClass(item)
    if not (item and GetItemInfoInstant) then return nil, nil, nil, nil end
    local ok, id, _, _, equipLoc, icon, classID, subClassID = pcall(GetItemInfoInstant, item)
    if not ok then return nil, nil, nil, nil end
    return classID, subClassID, equipLoc, icon, id
end

-- Procura projéteis nas bolsas caso o slot de munição esteja vazio/ausente
local function ScanBagsForAmmo(wantSubClass)
    local total = 0
    local foundTex, foundLink
    local numSlotsFn = Azaath.API and Azaath.API.GetContainerNumSlots
    local itemLinkFn = Azaath.API and Azaath.API.GetContainerItemLink
    local itemInfoFn = Azaath.API and Azaath.API.GetContainerItemInfo
    if not (numSlotsFn and itemLinkFn) then return 0, nil, nil end

    for bag = 0, 4 do
        local slots = numSlotsFn(bag) or 0
        for slot = 1, slots do
            local link = itemLinkFn(bag, slot)
            if link then
                local classID, subClassID, _, icon = SafeItemClass(link)
                if classID == 6 and (not wantSubClass or subClassID == wantSubClass) then
                    local tex, stackCount = nil, 1
                    if itemInfoFn then
                        local t, c = itemInfoFn(bag, slot)
                        tex = t
                        if type(c) == "number" and not Azaath.IsSecret(c) then stackCount = c end
                    end
                    total = total + stackCount
                    if not foundLink then
                        foundLink = link
                        foundTex = tex or icon
                    end
                end
            end
        end
    end
    return total, foundTex, foundLink
end

-- Devolve: hasAmmo, count, iconTex, itemLink
local function QueryAmmoState()
    local ammoSlot = SafeSlotID("AmmoSlot")
    local rangedSlot = SafeSlotID("RangedSlot")

    -- 1. Verifica o slot dedicado de munição (3.3.5 / Classic)
    if ammoSlot then
        local tex = GetInventoryItemTexture and GetInventoryItemTexture("player", ammoSlot)
        local link = GetInventoryItemLink and GetInventoryItemLink("player", ammoSlot)
        if tex or link then
            local n = GetInventoryItemCount and GetInventoryItemCount("player", ammoSlot)
            if Azaath.IsSecret(n) then n = nil end
            if link then
                local bagTotal = SafeItemCount(link)
                if bagTotal and (not n or bagTotal > n) then
                    n = bagTotal
                end
            end
            return true, n or 0, tex or DEFAULT_ARROW_TEX, link
        end
    end

    -- 2. Verifica a arma à distância equipada (arremesso ou arco/besta/arma de fogo)
    if rangedSlot then
        local rLink = GetInventoryItemLink and GetInventoryItemLink("player", rangedSlot)
        if rLink then
            local classID, subClassID, equipLoc, rIcon = SafeItemClass(rLink)
            if equipLoc == "INVTYPE_THROWN" or (classID == 2 and subClassID == 16) then
                local n = GetInventoryItemCount and GetInventoryItemCount("player", rangedSlot)
                if Azaath.IsSecret(n) then n = nil end
                local bagTotal = SafeItemCount(rLink)
                if bagTotal and (not n or bagTotal > n) then n = bagTotal end
                local tex = (GetInventoryItemTexture and GetInventoryItemTexture("player", rangedSlot)) or rIcon
                return true, n or 0, tex or DEFAULT_ARROW_TEX, rLink
            end
            local wantSub = (classID == 2) and RANGED_AMMO_SUBCLASS[subClassID]
            if wantSub then
                local bagCount, bagTex, bagLink = ScanBagsForAmmo(wantSub)
                local fallbackTex = (wantSub == 3) and DEFAULT_BULLET_TEX or DEFAULT_ARROW_TEX
                return true, bagCount or 0, bagTex or fallbackTex, bagLink
            end
        end
    end

    -- 3. Se não houver arma equipada, verifica se há munição avulsa nas bolsas quando "Mostrar sempre"
    local bagCount, bagTex, bagLink = ScanBagsForAmmo(nil)
    if bagCount > 0 then
        return true, bagCount, bagTex or DEFAULT_ARROW_TEX, bagLink
    end

    return false, 0, DEFAULT_ARROW_TEX, nil
end

local function FormatCount(n)
    if n >= 10000 then
        return format("%.1fk", n / 1000)
    end
    return tostring(n)
end

local function ApplyVisualState(f, count, tex, link, isPreview)
    local db = M.db or {}
    local lowLimit = db.lowThreshold or 50
    local isLow = (count <= lowLimit)

    f.currentLink = link
    f.currentCount = count
    f.isPreview = isPreview

    f.icon:SetTexture(tex or DEFAULT_ARROW_TEX)
    if count <= 0 and not isPreview then
        f.icon:SetDesaturated(true)
        f.icon:SetAlpha(0.65)
    else
        f.icon:SetDesaturated(false)
        f.icon:SetAlpha(1)
    end

    f.count:SetText(FormatCount(count))

    if isLow and not isPreview then
        f.count:SetTextColor(1.00, 0.42, 0.36)
        if f.diamondFrame then f.diamondFrame:SetVertexColor(0.95, 0.30, 0.24) end
        f.pill:SetBackdropBorderColor(0.88, 0.31, 0.24, 1)
    else
        f.count:SetTextColor(0.95, 0.93, 0.88)
        if f.diamondFrame then f.diamondFrame:SetVertexColor(1, 1, 1) end
        f.pill:SetBackdropBorderColor(0.54, 0.45, 0.28, 0.95)
    end

    local sz = db.size or 44
    local pw = max(floor(sz * 0.68 + 0.5), floor((f.count:GetStringWidth() or 20) + 12 + 0.5))
    f.pill:SetWidth(pw)
end

local function UpdateAmmo()
    if not frame then return end
    local db = M.db
    if not (db and db.enabled) then
        frame:Hide()
        return
    end

    local hasAmmo, count, tex, link = QueryAmmoState()
    if hasAmmo then
        ApplyVisualState(frame, count, tex, link, false)
        frame:Show()
    elseif M.editing or db.alwaysShow then
        local previewCount = M.editing and 840 or 0
        ApplyVisualState(frame, previewCount, DEFAULT_ARROW_TEX, nil, M.editing)
        frame:Show()
    else
        frame:Hide()
    end
end

--------------------------------------------------------------------------------
-- Construção (Opção 2: Losango + Pílula)
--------------------------------------------------------------------------------
local function ApplyDiamondSize(f, size)
    local r = size / 2
    f.diamond:SetSize(size, size)

    if f.hasMask and Azaath.BDOPlaceIcon then
        Azaath.BDOPlaceIcon(f.diamond, f.icon, r)
    else
        local iconSize = floor(size * 0.56 + 0.5)
        f.icon:ClearAllPoints()
        f.icon:SetPoint("CENTER", f.diamond, "CENTER", 0, 0)
        f.icon:SetSize(iconSize, iconSize)
        f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end

    local fontSize = max(9, floor(size * 0.25 + 0.5))
    f.count:SetFont(Azaath.media.fontBold, fontSize, "OUTLINE")
    local pillH = fontSize + 6
    f.pill:SetHeight(pillH)
    f.pill:ClearAllPoints()
    f.pill:SetPoint("TOP", f.diamond, "BOTTOM", 0, floor(size * 0.16 + 0.5))

    f:SetSize(size, size + pillH - floor(size * 0.16 + 0.5))
end

local function BuildFrame()
    if frame then return frame end

    local f = CreateFrame("Button", "AzaathUIAmmo", Azaath.root)
    f:SetFrameStrata("LOW")
    f:SetFrameLevel(5)
    f:RegisterForClicks("LeftButtonUp")

    -- Losango superior (estilo BDO / emblema Azaath)
    local dia = CreateFrame("Frame", nil, f)
    dia:SetPoint("TOP", f, "TOP", 0, 0)
    f.diamond = dia

    local bg = dia:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetTexture(BDOTex("WingBG"))
    bg:SetAllPoints(dia)

    local icon = dia:CreateTexture(nil, "ARTWORK", nil, 1)
    icon:SetTexture(DEFAULT_ARROW_TEX)
    f.icon = icon

    if dia.CreateMaskTexture and icon.AddMaskTexture and Azaath.BDOIconLayers then
        Azaath.BDOIconLayers(dia, icon)
        f.hasMask = true
    end

    local gloss = dia:CreateTexture(nil, "OVERLAY", nil, 5)
    gloss:SetTexture(BDOTex("WingGloss"))
    gloss:SetAllPoints(dia)

    local dframe = dia:CreateTexture(nil, "OVERLAY", nil, 6)
    dframe:SetTexture(BDOTex("WingFrame"))
    dframe:SetAllPoints(dia)
    f.diamondFrame = dframe

    -- Pílula escura abaixo do losango com a quantidade
    local pill = CreateFrame("Frame", nil, f)
    pill:SetFrameLevel(dia:GetFrameLevel() + 3)
    Azaath.SetBackdrop(pill, {
        bgFile = Azaath.media.blank,
        edgeFile = Azaath.media.blank,
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    pill:SetBackdropColor(0.05, 0.06, 0.08, 0.94)
    pill:SetBackdropBorderColor(0.54, 0.45, 0.28, 0.95)
    f.pill = pill

    local count = pill:CreateFontString(nil, "OVERLAY")
    count:SetFont(Azaath.media.fontBold, 11, "OUTLINE")
    count:SetShadowOffset(1, -1)
    count:SetShadowColor(0, 0, 0, 0.95)
    count:SetPoint("CENTER", pill, "CENTER", 0, 0)
    count:SetTextColor(0.95, 0.93, 0.88)
    f.count = count

    f:SetScript("OnClick", function()
        local inv = Azaath:GetModule("Inventory")
        if inv and inv.Toggle and Azaath.db and Azaath.db.inventory and Azaath.db.inventory.enabled then
            inv:Toggle()
        elseif _G.ToggleAllBags then
            _G.ToggleAllBags()
        end
    end)

    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.currentLink then
            pcall(GameTooltip.SetHyperlink, GameTooltip, self.currentLink)
            GameTooltip:AddLine(" ")
        else
            GameTooltip:SetText(Azaath.L("Munição", "Ammo"))
        end
        local n = self.currentCount or 0
        local low = M.db and M.db.lowThreshold or 50
        if n <= low then
            GameTooltip:AddLine(format(Azaath.L("Restantes: |cffff6b5b%d|r (estoque baixo)", "Remaining: |cffff6b5b%d|r (low stock)"), n), 1, 1, 1)
        else
            GameTooltip:AddLine(format(Azaath.L("Restantes: |cffe3c78b%d|r", "Remaining: |cffe3c78b%d|r"), n), 1, 1, 1)
        end
        GameTooltip:AddLine(Azaath.L("Clique para abrir as bolsas", "Click to open bags"), 0.65, 0.68, 0.72)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    f:Hide()
    frame = f
    return f
end

--------------------------------------------------------------------------------
-- Eventos e ciclo de vida
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player" then return end
    UpdateAmmo()
end)

local function EnsureEvents()
    if eventsRegistered then return end
    eventsRegistered = true
    for _, ev in ipairs({
        "BAG_UPDATE", "BAG_UPDATE_DELAYED",
        "UNIT_INVENTORY_CHANGED", "PLAYER_EQUIPMENT_CHANGED",
        "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
    }) do
        Azaath.SafeRegister(events, ev)
    end
end

function M:ApplyLayout()
    local db = (Azaath.db and Azaath.db.ammo) or self.db
    self.db = db
    if not db then return end

    if not db.enabled then
        if frame then frame:Hide() end
        return
    end

    BuildFrame()
    EnsureEvents()

    local size = max(28, min(72, db.size or 44))
    ApplyDiamondSize(frame, size)
    frame:SetScale((db.scale and db.scale > 0) and db.scale or 1)
    frame:ClearAllPoints()
    local ox = (db.offsetX ~= nil) and db.offsetX or 136
    local oy = (db.offsetY ~= nil) and db.offsetY or 226
    frame:SetPoint("BOTTOM", Azaath.root, "BOTTOM", ox, oy)
    if Azaath.ClampToScreen then Azaath.ClampToScreen(frame) end

    UpdateAmmo()
end

function M:SetEditing(editing)
    self.editing = editing and true or false
    self:ApplyLayout()
end

function M:OnInitialize()
    self.db = Azaath.db and Azaath.db.ammo
end

function M:OnEnable()
    if not (self.db and self.db.enabled) then return end
    self:ApplyLayout()
end

function M:OnVisibilityChanged(shown)
    if shown and self.db and self.db.enabled then
        UpdateAmmo()
    end
end
