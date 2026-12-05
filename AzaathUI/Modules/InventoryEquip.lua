--[[----------------------------------------------------------------------------
    AzaathUI - Modules/InventoryEquip.lua
    Painel "Equipado" ao lado da mochila (3ª forma de abrir o inventário,
    inventory.openMode = "panel"): sem girar a câmera, os espaços de equipamento
    ficam num anel em volta de um astrolábio, com as armas ("Arsenal ativo"),
    poder de ataque / armadura / crítico e integridade (durabilidade).
    Mesma moldura do inventário (Media/Inventory: cabeçalho, corpo e rodapé);
    os espaços são os da tela do personagem (Character.CreateEquipSlot).
    O mini menu radial (G) do inventário fica preso logo abaixo do painel.
    Chamado por Inventory.lua: Azaath.InventoryEquip.Show(invFrame) / Hide().
------------------------------------------------------------------------------]]

local _, Azaath = ...
local EP = {}
Azaath.InventoryEquip = EP

local _G = _G
local floor, cos, sin, rad, max, min = math.floor, math.cos, math.sin, math.rad, math.max, math.min

local S = {
    scale = 0.8, -- painel menor que a mochila (outras skins)
    blizzScale = 1.0, -- escala cheia 1:1 na skin Blizzard para maior legibilidade
    w = 300, h = 566, blizzW = 352, header = 72, slot = 34, small = 24, weapon = 38,
    rx = 112, ry = 118, astro = 196, cy = -227, label = -382, weapons = -396,
    stats = -446, statH = 42, integ = -498, integH = 30,
}

local function IsBlizzInv()
    -- Mesmo critério de Inventory.lua/InventoryBags.lua: o visual da mochila
    -- (inventory.style) decide, e "auto" segue a skin principal.
    local inv = Azaath.db and Azaath.db.inventory
    local s = (Azaath.ResolveModuleStyle and Azaath.ResolveModuleStyle(inv)) or (inv and inv.style)
    return s == "blizzard"
end

local function PanelScale()
    return IsBlizzInv() and S.blizzScale or S.scale
end

local function BlizzFont()
    return (_G.GameFontNormal and select(1, _G.GameFontNormal:GetFont())) or "Fonts\\FRIZQT__.TTF"
end
local COL = {
    title = { 0.88, 0.85, 0.77 }, gold = { 0.89, 0.78, 0.55 }, text = { 0.90, 0.88, 0.82 },
    dim = { 0.58, 0.60, 0.60 }, sep = { 0.27, 0.285, 0.28 }, box = { 0.02, 0.055, 0.09 },
    boxBd = { 0.17, 0.20, 0.24 }, teal = { 0.36, 0.78, 0.74 }, green = { 0.45, 0.85, 0.45 },
}
-- Anel: 14 pontos (cabeça no topo; esquerda de cima para baixo; fundo; direita de baixo para cima)
local RING = { "HeadSlot", "NeckSlot", "BackSlot", "ChestSlot", "WristSlot", "HandsSlot", "Finger0Slot",
               "Trinket0Slot", "Trinket1Slot", "Finger1Slot", "FeetSlot", "LegsSlot", "WaistSlot", "ShoulderSlot" }
local WEAPONS = { "MainHandSlot", "SecondaryHandSlot", "RangedSlot" }

local panel, slots, ui = nil, {}, {}
local dirty = true

local function Text(parent, font, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if not pcall(fs.SetFont, fs, font or Azaath.media.fontTitleB, size, flags or "") or not fs:GetFont() then
        fs:SetFont("Fonts\\FRIZQT__.TTF", size, flags or "")
    end
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    if color then fs:SetTextColor(color[1], color[2], color[3]) end
    return fs
end

local function Num(v)
    if v == nil or Azaath.IsSecret(v) or type(v) ~= "number" then return nil end
    return v
end

local function Call(fn, ...)
    if not fn then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
end

local function Box(f, alpha)
    local media = Azaath.media
    Azaath.SetBackdrop(f, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1 })
    if IsBlizzInv() then
        f:SetBackdropColor(0.04, 0.035, 0.03, alpha or 0.72)
        f:SetBackdropBorderColor(0.46, 0.36, 0.22, 0.90)
    else
        f:SetBackdropColor(COL.box[1], COL.box[2], COL.box[3], alpha or 0.85)
        f:SetBackdropBorderColor(COL.boxBd[1], COL.boxBd[2], COL.boxBd[3], 0.9)
    end
end

local function CharMod() return Azaath:GetModule("Character") end

local function AddSlot(parent, name, size, x, y, side)
    local cm = CharMod()
    local b = cm and cm.CreateEquipSlot and cm.CreateEquipSlot(parent, name, size, side, "AzaathUIEquip")
    if not b then return nil end
    b:SetFrameLevel(parent:GetFrameLevel() + 5)
    b:ClearAllPoints()
    b:SetPoint("CENTER", parent, "TOPLEFT", x, y)
    slots[#slots + 1] = b
    return b
end

--------------------------------------------------------------------------------
-- Construção
--------------------------------------------------------------------------------
local function BuildChrome(f)
    if IsBlizzInv() then
        local hasTpl = _G.C_XMLUtil and _G.C_XMLUtil.GetTemplateInfo and pcall(_G.C_XMLUtil.GetTemplateInfo, "PortraitFrameTemplate")
        local pf
        if hasTpl then
            pf = CreateFrame("Frame", "AzaathUIBlizzEquipChrome", f, "PortraitFrameTemplate")
            pf:SetAllPoints(f)
            pf:SetFrameLevel(max(1, f:GetFrameLevel()))
            pf:EnableMouse(false)
            local port = (pf.PortraitContainer and pf.PortraitContainer.portrait) or pf.portrait
            if port then
                ui.portrait = port
                SetPortraitTexture(port, "player")
            end
            local ttl = (pf.TitleContainer and pf.TitleContainer.TitleText) or pf.TitleText
            if ttl then
                ttl:SetText(Azaath.L("Equipado", "Equipped"))
                ttl:SetTextColor(1.0, 0.82, 0.0)
            end
            local cb = pf.CloseButton or _G.AzaathUIBlizzEquipChromeCloseButton
            if cb then
                cb:EnableMouse(true)
                cb:SetScript("OnClick", function()
                    Azaath.db.inventory.equipHidden = true
                    local inv = Azaath:GetModule("Inventory")
                    if inv and inv.SyncEquipPanel then inv:SyncEquipPanel() end
                    Azaath.PlaySound("igCharacterInfoClose")
                end)
            end
        else
            pf = CreateFrame("Frame", nil, f)
            pf:SetAllPoints(f)
            pf:SetFrameLevel(max(1, f:GetFrameLevel()))
            Azaath.SetBackdrop(pf, {
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 24,
                insets = { left = 6, right = 6, top = 6, bottom = 6 },
            })
            local ttl = pf:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            ttl:SetPoint("TOP", 0, -10)
            ttl:SetText(Azaath.L("Equipado", "Equipped"))
            local cb = CreateFrame("Button", nil, pf, "UIPanelCloseButton")
            cb:SetPoint("TOPRIGHT", -2, -2)
            cb:SetScript("OnClick", function()
                Azaath.db.inventory.equipHidden = true
                local inv = Azaath:GetModule("Inventory")
                if inv and inv.SyncEquipPanel then inv:SyncEquipPanel() end
            end)
        end

        local inner = CreateFrame("Frame", nil, f)
        inner:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -58)
        inner:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 10)
        inner:SetFrameLevel(f:GetFrameLevel() + 1)
        Azaath.SetBackdrop(inner, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        inner:SetBackdropColor(0.02, 0.02, 0.02, 0.40)
        inner:SetBackdropBorderColor(0.38, 0.30, 0.20, 0.82)
        return
    end
    local skin = Azaath.InventorySkin
    if skin and skin.Active() then -- mesma moldura da mochila na skin Azaath
        skin.Chrome(f, S.header)
        return
    end
    local tex = Azaath.media.path .. "Inventory\\"
    local head = f:CreateTexture(nil, "BACKGROUND")
    head:SetTexture(tex .. "Header")
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(S.header)
    local foot = f:CreateTexture(nil, "BACKGROUND")
    foot:SetTexture(tex .. "Footer")
    foot:SetPoint("BOTTOMLEFT")
    foot:SetPoint("BOTTOMRIGHT")
    foot:SetHeight(floor(S.w / 8 + 0.5))
    local body = f:CreateTexture(nil, "BACKGROUND")
    body:SetTexture(tex .. "Body")
    body:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
    body:SetPoint("TOPRIGHT", head, "BOTTOMRIGHT")
    body:SetPoint("BOTTOMLEFT", foot, "TOPLEFT")
    body:SetPoint("BOTTOMRIGHT", foot, "TOPRIGHT")
    local sep = f:CreateTexture(nil, "BORDER")
    sep:SetTexture(Azaath.media.blank)
    sep:SetVertexColor(COL.sep[1], COL.sep[2], COL.sep[3])
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", 12, -S.header)
    sep:SetPoint("TOPRIGHT", -12, -S.header)
end

local function BuildHeader(f)
    local media = Azaath.media
    local blizz = IsBlizzInv()
    local bf = blizz and BlizzFont() or nil
    if blizz then
        local ring = f:CreateTexture(nil, "OVERLAY")
        ring:SetTexture(media.path .. "Ring.tga")
        ring:SetSize(26, 26)
        ring:SetPoint("TOPLEFT", 58, -28)
        ring:SetVertexColor(0.86, 0.66, 0.24, 0.95)
        local disc = f:CreateTexture(nil, "ARTWORK")
        disc:SetTexture(media.path .. "Disc.tga")
        disc:SetSize(22, 22)
        disc:SetPoint("CENTER", ring)
        disc:SetVertexColor(0.14, 0.09, 0.04, 0.95)
        ui.level = Text(f, bf, 11, { 1.0, 0.85, 0.25 })
        ui.level:SetPoint("CENTER", ring, "CENTER", 0, 0)

        ui.subTop = Text(f, bf, 11, { 1.0, 0.85, 0.25 })
        ui.subTop:SetPoint("TOPLEFT", ring, "TOPRIGHT", 8, -1)
        ui.sub = Text(f, bf, 10, { 0.90, 0.86, 0.76 })
        ui.sub:SetPoint("TOPLEFT", ui.subTop, "BOTTOMLEFT", 0, -2)

        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(68, 20)
        btn:SetPoint("TOPRIGHT", -14, -31)
        btn:SetFrameLevel(f:GetFrameLevel() + 4)
        Azaath.SetBackdrop(btn, { bgFile = media.blank, edgeFile = media.blank, edgeSize = 1 })
        btn:SetBackdropColor(0.42, 0.08, 0.06, 0.95)
        btn:SetBackdropBorderColor(0.76, 0.58, 0.22, 0.95)
        local bt = Text(btn, bf, 10.5, { 1.0, 0.84, 0.12 })
        bt:SetPoint("CENTER")
        bt:SetText(Azaath.L("Ficha (C)", "Sheet (C)"))
        btn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(1.0, 0.86, 0.30, 1) end)
        btn:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(0.76, 0.58, 0.22, 0.95) end)
        btn:SetScript("OnClick", function()
            local sheet = Azaath:GetModule("Sheet")
            if sheet and sheet.Toggle and Azaath.db.sheet and Azaath.db.sheet.enabled then
                sheet:Toggle()
            elseif _G.ToggleCharacter then
                pcall(_G.ToggleCharacter, "PaperDollFrame")
            end
        end)
        return
    end
    local ring = f:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(media.path .. "Ring.tga")
    ring:SetSize(44, 44)
    ring:SetPoint("TOPLEFT", 22, -14)
    ring:SetVertexColor(COL.teal[1], COL.teal[2], COL.teal[3], 0.95)
    local disc = f:CreateTexture(nil, "BORDER")
    disc:SetTexture(media.path .. "Disc.tga")
    disc:SetSize(38, 38)
    disc:SetPoint("CENTER", ring)
    disc:SetVertexColor(0.02, 0.05, 0.08, 0.9)
    ui.level = Text(f, media.fontBold, 15, COL.text)
    ui.level:SetPoint("CENTER", ring, "CENTER", 0, 0)

    local title = Text(f, media.fontTitleB, 14, COL.title)
    title:SetPoint("TOPLEFT", ring, "TOPRIGHT", 10, -6)
    title:SetText(Azaath.L("EQUIPADO", "EQUIPPED"))
    ui.sub = Text(f, media.fontBold, 10, COL.green)
    ui.sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)

    local btn = CreateFrame("Button", nil, f)
    btn:SetSize(72, 22)
    btn:SetPoint("TOPRIGHT", -22, -24)
    Box(btn, 0.92)
    local bt = Text(btn, media.fontTitleB, 10, COL.title)
    bt:SetPoint("CENTER")
    bt:SetText(Azaath.L("FICHA (C)", "SHEET (C)"))
    if Azaath.InventorySkin and Azaath.InventorySkin.Active() then Azaath.InventorySkin.Button(btn, bt) end
    btn:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(COL.gold[1], COL.gold[2], COL.gold[3], 0.9) end)
    btn:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(COL.boxBd[1], COL.boxBd[2], COL.boxBd[3], 0.9) end)
    btn:SetScript("OnClick", function()
        local sheet = Azaath:GetModule("Sheet")
        if sheet and sheet.Toggle and Azaath.db.sheet and Azaath.db.sheet.enabled then
            sheet:Toggle()
        elseif _G.ToggleCharacter then
            pcall(_G.ToggleCharacter, "PaperDollFrame")
        end
    end)
end

local BLIZZ_LEFT  = { "HeadSlot", "NeckSlot", "ShoulderSlot", "BackSlot", "ChestSlot", "ShirtSlot", "TabardSlot", "WristSlot" }
local BLIZZ_RIGHT = { "HandsSlot", "WaistSlot", "LegsSlot", "FeetSlot", "Finger0Slot", "Finger1Slot", "Trinket0Slot", "Trinket1Slot" }

local function BuildBlizzPaperDoll(f)
    local media, w = Azaath.media, S.blizzW
    -- Palco 3D central do personagem com moldura discreta Blizzard
    local stage = CreateFrame("Frame", nil, f)
    stage:SetSize(w - 132, 286)
    stage:SetPoint("TOP", f, "TOP", 0, -68)
    stage:SetFrameLevel(f:GetFrameLevel() + 2)
    Box(stage, 0.52)

    local vig = stage:CreateTexture(nil, "ARTWORK")
    vig:SetTexture(media.path .. "Disc.tga")
    vig:SetSize(200, 200)
    vig:SetPoint("CENTER", stage, "CENTER", 0, -6)
    vig:SetVertexColor(0.32, 0.24, 0.12, 0.28)

    local m = CreateFrame("PlayerModel", nil, stage)
    m:SetPoint("TOPLEFT", 3, -3)
    m:SetPoint("BOTTOMRIGHT", -3, 3)
    m:SetFrameLevel(stage:GetFrameLevel() + 1)
    m.facing = 0.22
    m:EnableMouse(true)
    m:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" then return end
        local cx = GetCursorPosition()
        self.dragging = true
        self.dragX = cx
        self.startFacing = self.facing or 0.22
    end)
    m:SetScript("OnMouseUp", function(self) self.dragging = nil end)
    m:SetScript("OnHide", function(self) self.dragging = nil end)
    m:SetScript("OnUpdate", function(self)
        if not self.dragging then return end
        local cx = GetCursorPosition()
        self.facing = (self.startFacing or 0) + (cx - (self.dragX or cx)) * 0.012
        pcall(self.SetFacing, self, self.facing)
    end)
    ui.model = m

    -- 8 slots à esquerda e 8 à direita (36x36 px)
    local startY, pitch = -88, 42
    for i, name in ipairs(BLIZZ_LEFT) do
        AddSlot(f, name, 36, 36, startY - (i - 1) * pitch, "LEFT")
    end
    for i, name in ipairs(BLIZZ_RIGHT) do
        AddSlot(f, name, 36, w - 36, startY - (i - 1) * pitch, "RIGHT")
    end
end

local function BuildAstrolabe(f)
    if IsBlizzInv() then
        BuildBlizzPaperDoll(f)
        return
    end
    local media, cx, cy = Azaath.media, S.w / 2, S.cy
    local g = COL.gold
    local function Circle(size, a, layer, file)
        local t = f:CreateTexture(nil, layer or "BORDER")
        t:SetTexture(media.path .. (file or "Ring.tga"))
        t:SetSize(size, size)
        t:SetPoint("CENTER", f, "TOPLEFT", cx, cy)
        t:SetVertexColor(g[1], g[2], g[3], a)
        return t
    end
    -- Astrolábio (tools/equip-astrolabe/gen.js): camadas que giram em sentidos
    -- opostos + brilho pulsando; animado no OnUpdate do painel (EP.Animate)
    local inv = "Inventory\\"
    local function Layer(file, sub, a, size)
        local t = Circle(size or S.astro, a, "BORDER", inv .. file)
        t:SetDrawLayer("BORDER", sub)
        t:SetVertexColor(1, 1, 1, a)
        return t
    end
    local blizz = IsBlizzInv()
    ui.astroBase = Layer("AstroBase", 0, 0.95)
    ui.astroGlow = Layer("AstroGlow", 1, 0.16)
    if blizz then
        ui.astroGlow:SetVertexColor(0.95, 0.75, 0.25, 1)
    else
        ui.astroGlow:SetVertexColor(COL.teal[1], COL.teal[2], COL.teal[3], 1)
    end
    ui.astroGlow:SetBlendMode("ADD")
    ui.astroRete = Layer("AstroRete", 2, 0.85)
    ui.astroInner = Layer("AstroInner", 3, 0.9)
    ui.astroRunes = Layer("AstroRunes", 4, 0.95)
    local disc = Circle(50, 0.95, "ARTWORK", "Disc.tga")
    if blizz then
        disc:SetVertexColor(0.08, 0.05, 0.03, 0.95)
    else
        disc:SetVertexColor(0.02, 0.05, 0.08, 0.95)
    end
    Circle(52, 0.8, "ARTWORK")
    local gem = Circle(14, 0.95, "OVERLAY", "Diamond.tga")
    if blizz then
        gem:SetVertexColor(0.96, 0.78, 0.24, 1)
    else
        gem:SetVertexColor(COL.teal[1], COL.teal[2], COL.teal[3], 1)
    end
    ui.astroGem = gem

    -- filetes curtos: da faixa de runas até cada espaço
    local r0 = S.astro / 2 - 4
    local n = #RING
    for k = 0, n - 1 do
        local a = rad(90 + k * 360 / n)
        local x, y = cos(a), sin(a)
        if f.CreateLine then
            local l = f:CreateLine(nil, "BORDER", nil, 6)
            l:SetThickness(1)
            l:SetColorTexture(g[1], g[2], g[3], 0.3)
            l:SetStartPoint("TOPLEFT", f, cx + x * r0, cy + y * r0)
            l:SetEndPoint("TOPLEFT", f, cx + x * (S.rx - 18), cy + y * (S.ry - 18))
        end
        AddSlot(f, RING[k + 1], S.slot, cx + x * S.rx, cy + y * S.ry, (k >= 1 and k <= 7) and "LEFT" or "RIGHT")
    end
    AddSlot(f, "ShirtSlot", S.small, cx - 15, cy + 50, "LEFT")
    AddSlot(f, "TabardSlot", S.small, cx + 15, cy + 50, "RIGHT")
end

local function BuildArsenal(f)
    local media = Azaath.media
    local blizz = IsBlizzInv()
    local cx = (blizz and S.blizzW or S.w) / 2
    local lblY = blizz and -368 or S.label
    local weapY = blizz and -382 or S.weapons
    local weapSz = blizz and 40 or S.weapon
    local lbl = Text(f, blizz and BlizzFont() or media.fontTitleB, blizz and 11 or 10, blizz and { 1.0, 0.82, 0.0 } or COL.dim)
    lbl:SetPoint("CENTER", f, "TOPLEFT", cx, lblY)
    lbl:SetText(blizz and Azaath.L("Arsenal ativo", "Active Gear") or Azaath.L("ARSENAL ATIVO", "ACTIVE GEAR"))
    for side = -1, 1, 2 do
        local l = f:CreateTexture(nil, "BORDER")
        l:SetTexture(media.blank)
        if blizz then
            l:SetVertexColor(0.55, 0.44, 0.22, 0.75)
        else
            l:SetVertexColor(COL.sep[1], COL.sep[2], COL.sep[3], 0.9)
        end
        l:SetSize(60, 1)
        l:SetPoint(side < 0 and "RIGHT" or "LEFT", lbl, side < 0 and "LEFT" or "RIGHT", side * 10, 0)
    end
    local step = weapSz + 10
    for i, name in ipairs(WEAPONS) do
        AddSlot(f, name, weapSz, cx + (i - 2) * step, weapY - weapSz / 2, i == 1 and "LEFT" or "RIGHT")
    end
end

local function BuildStats(f)
    local media = Azaath.media
    local blizz = IsBlizzInv()
    local bf = blizz and BlizzFont() or nil
    local pw = blizz and S.blizzW or S.w
    local gap, inner = 6, pw - 44
    local bw = floor((inner - gap * 2) / 3)
    local statsY = blizz and -442 or S.stats
    local statH  = blizz and 46 or S.statH
    local integY = blizz and -498 or S.integ
    local integH = blizz and 34 or S.integH
    ui.stats = {}
    for i, label in ipairs({ Azaath.L("PODER ATQ", "ATK POWER"), Azaath.L("ARMADURA", "ARMOR"), Azaath.L("CRÍTICO", "CRIT") }) do
        local b = CreateFrame("Frame", nil, f)
        b:SetSize(bw, statH)
        b:SetPoint("TOPLEFT", 22 + (i - 1) * (bw + gap), statsY)
        b:SetFrameLevel(f:GetFrameLevel() + 3)
        Box(b, blizz and 0.72 or 0.8)
        local t = Text(b, bf or media.fontTitleB, blizz and 9.5 or 8, blizz and { 0.88, 0.74, 0.36 } or COL.dim)
        t:SetPoint("TOP", 0, -6)
        t:SetText(label)
        local v = Text(b, bf or media.fontBold, blizz and 15 or 14, blizz and { 1, 1, 1 } or COL.text)
        v:SetPoint("BOTTOM", 0, 6)
        ui.stats[i] = v
    end

    -- Integridade (durabilidade média), largura toda
    local row = CreateFrame("Frame", nil, f)
    row:SetSize(inner, integH)
    row:SetPoint("TOPLEFT", 22, integY)
    row:SetFrameLevel(f:GetFrameLevel() + 3)
    Box(row, blizz and 0.72 or 0.8)
    local t = Text(row, bf or media.fontTitleB, blizz and 9 or 8, blizz and { 0.88, 0.74, 0.36 } or COL.dim)
    t:SetPoint("TOPLEFT", 8, -5)
    t:SetText(blizz and Azaath.L("Integridade", "Integrity") or Azaath.L("INTEGRIDADE", "INTEGRITY"))
    ui.integPct = Text(row, bf or media.fontBold, 10, blizz and { 1.0, 0.84, 0.25 } or COL.teal)
    ui.integPct:SetPoint("TOPRIGHT", -8, -4)
    local bg = row:CreateTexture(nil, "ARTWORK")
    bg:SetTexture(media.blank)
    bg:SetVertexColor(0, 0, 0, 0.6)
    bg:SetHeight(4)
    bg:SetPoint("BOTTOMLEFT", 8, 6)
    bg:SetPoint("BOTTOMRIGHT", -8, 6)
    ui.integBar = row:CreateTexture(nil, "OVERLAY")
    ui.integBar:SetTexture(media.blank)
    ui.integBar:SetHeight(4)
    ui.integBar:SetPoint("LEFT", bg, "LEFT")
    ui.integW = row:GetWidth() - 16
end

--------------------------------------------------------------------------------
-- Atualização
--------------------------------------------------------------------------------
local function Refresh()
    dirty = false
    local cm = CharMod()
    if cm and cm.UpdateSlot then
        for _, b in ipairs(slots) do pcall(cm.UpdateSlot, b) end
    end
    local lvl = Num(UnitLevel("player")) or 0
    ui.level:SetText(lvl > 0 and lvl or "")

    local ilvl = cm and cm.AverageItemLevel and Call(cm.AverageItemLevel) or 0
    local dura = cm and cm.Durability and Call(cm.Durability) or 1
    local pct = floor((Num(dura) or 1) * 100 + 0.5)
    if IsBlizzInv() and ui.subTop then
        local clsName, clsToken = UnitClass("player")
        local cc = clsToken and (_G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS) and (_G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS)[clsToken]
        if cc then
            ui.subTop:SetTextColor(cc.r, cc.g, cc.b)
        else
            ui.subTop:SetTextColor(1.0, 0.85, 0.25)
        end
        ui.subTop:SetText(string.format(Azaath.L("%s · Nível %d", "%s · Level %d"), clsName or "", lvl))
        ui.sub:SetText(string.format(Azaath.L("Nível de item %d", "Item level %d"), Num(ilvl) or 0))
    else
        ui.sub:SetText(string.format(Azaath.L("Nível de item %d  -  %d%% íntegro", "Item level %d  -  %d%% intact"), Num(ilvl) or 0, pct))
    end

    local base, pos, neg = Call(UnitAttackPower, "player")
    base, pos, neg = Num(base), Num(pos), Num(neg)
    ui.stats[1]:SetText(base and tostring(max(0, base + (pos or 0) + (neg or 0))) or "-")
    local _, armor = Call(UnitArmor, "player")
    armor = Num(armor)
    ui.stats[2]:SetText(armor and (_G.BreakUpLargeNumbers and BreakUpLargeNumbers(armor) or armor) or "-")
    local crit = Num(Call(_G.GetCritChance)) or 0
    crit = max(crit, Num(Call(_G.GetRangedCritChance)) or 0)
    if _G.GetSpellCritChance then
        for school = 2, 7 do crit = max(crit, Num(Call(GetSpellCritChance, school)) or 0) end
    end
    ui.stats[3]:SetText(string.format("%.1f%%", crit))

    ui.integPct:SetText(pct .. "%")
    local r = min(1, max(0, pct / 100))
    ui.integBar:SetWidth(max(1, ui.integW * r))
    if r <= 0.25 then
        ui.integBar:SetVertexColor(0.85, 0.22, 0.18)
    elseif r <= 0.6 then
        ui.integBar:SetVertexColor(0.95, 0.75, 0.2)
    elseif IsBlizzInv() then
        ui.integBar:SetVertexColor(0.25, 0.82, 0.25)
    else
        ui.integBar:SetVertexColor(COL.teal[1], COL.teal[2], COL.teal[3])
    end
    if ui.portrait then SetPortraitTexture(ui.portrait, "player") end
    if ui.model and ui.model:IsVisible() then
        pcall(ui.model.SetUnit, ui.model, "player")
        pcall(ui.model.SetFacing, ui.model, ui.model.facing or 0.22)
    end

end

local function Build(invFrame)
    panel = CreateFrame("Frame", "AzaathUIInventoryEquip", invFrame)
    panel:SetSize(IsBlizzInv() and S.blizzW or S.w, S.h)
    panel:SetScale(PanelScale())
    panel:EnableMouse(true)
    panel:Hide()
    BuildChrome(panel)
    BuildHeader(panel)
    BuildAstrolabe(panel)
    BuildArsenal(panel)
    BuildStats(panel)

    -- Giro e pulso por AnimationGroup (roda no motor, liso a qualquer FPS; o
    -- SetRotation por quadro no Lua engasgava). Runas 1 volta/40 s (horário),
    -- rete 1/60 s (anti-horário), anel interno 1/24 s (horário).
    ui.anims = {}
    local function Spin(tex, degrees, seconds)
        local ag = tex:CreateAnimationGroup()
        local r = ag:CreateAnimation("Rotation")
        r:SetDegrees(degrees)
        r:SetDuration(seconds)
        if r.SetOrigin then r:SetOrigin("CENTER", 0, 0) end
        ag:SetLooping("REPEAT")
        ag:Play()
        ui.anims[#ui.anims + 1] = ag
    end
    local function Pulse(tex, from, to, seconds)
        tex:SetAlpha(from)
        local ag = tex:CreateAnimationGroup()
        local a = ag:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(from); a:SetToAlpha(to) else a:SetChange(to - from) end
        a:SetDuration(seconds)
        if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
        ag:SetLooping("BOUNCE")
        ag:Play()
        ui.anims[#ui.anims + 1] = ag
    end
    if ui.astroRunes then
        Spin(ui.astroRunes, -360, 40)
        Spin(ui.astroRete, 360, 60)
        Spin(ui.astroInner, -360, 24)
        Pulse(ui.astroGlow, 0.10, 0.30, 2)
        Pulse(ui.astroGem, 0.65, 1, 2)
    end

    -- atualização dos dados fora do quadro a quadro: no máximo 5x por segundo
    local wait = 0
    panel:SetScript("OnUpdate", function(_, elapsed)
        if not dirty then return end
        wait = wait + elapsed
        if wait < 0.2 then return end
        wait = 0
        Refresh()
    end)
    -- esconder para as animações: recomeça ao abrir e já mostra os dados
    panel:HookScript("OnShow", function()
        for _, ag in ipairs(ui.anims) do if not ag:IsPlaying() then ag:Play() end end
        Refresh()
    end)
    panel:SetScript("OnEvent", function(_, event, unit)
        if event:sub(1, 5) == "UNIT_" and unit ~= "player" then return end
        dirty = true
    end)
    for _, e in ipairs({ "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "UPDATE_INVENTORY_DURABILITY",
                         "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER", "UNIT_RESISTANCES", "UNIT_STATS",
                         "COMBAT_RATING_UPDATE", "PLAYER_LEVEL_UP" }) do
        Azaath.SafeRegister(panel, e)
    end
end

--------------------------------------------------------------------------------
-- API para Inventory.lua
--------------------------------------------------------------------------------
-- Mostra o painel à esquerda da mochila e prende o radial (G) embaixo dele.
function EP.Show(invFrame, radial)
    if not invFrame then return end
    if not panel then Build(invFrame) end
    local sc = PanelScale()
    panel:SetScale(sc)
    panel:ClearAllPoints()
    panel:SetPoint("TOPRIGHT", invFrame, "TOPLEFT", -18 / sc, 0) -- a aba de esconder fica no vão
    dirty = true
    panel:Show()
    if radial then
        radial:ClearAllPoints()
        radial:SetPoint("TOP", panel, "BOTTOM", 0, -6)
        radial:Show()
    end
end

-- Aba presa à borda esquerda da mochila: esconde/mostra o painel. A escolha
-- fica salva (inventory.equipHidden) e vale nas próximas aberturas.
local toggle
function EP.SetToggle(invFrame, visible, panelOn)
    if not toggle then
        if not visible then return end
        toggle = CreateFrame("Button", nil, invFrame)
        toggle:SetSize(16, 46)
        toggle:SetPoint("TOPRIGHT", invFrame, "TOPLEFT", 0, -96)
        toggle:SetFrameLevel(invFrame:GetFrameLevel() + 20)
        Box(toggle, 0.92)
        toggle.arrow = toggle:CreateTexture(nil, "ARTWORK")
        toggle.arrow:SetTexture(Azaath.media.path .. "Inventory\\Arrow")
        toggle.arrow:SetSize(10, 10)
        toggle.arrow:SetPoint("CENTER")
        toggle:SetScript("OnClick", function()
            local db = Azaath.db.inventory
            db.equipHidden = not db.equipHidden
            local inv = Azaath:GetModule("Inventory")
            if inv and inv.SyncEquipPanel then inv:SyncEquipPanel() end
            Azaath.PlaySound(db.equipHidden and "igCharacterInfoClose" or "igCharacterInfoOpen")
        end)
        toggle:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(COL.gold[1], COL.gold[2], COL.gold[3], 0.9)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(Azaath.db.inventory.equipHidden and Azaath.L("Mostrar equipamento", "Show equipment") or Azaath.L("Esconder equipamento", "Hide equipment"))
            GameTooltip:Show()
        end)
        toggle:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(COL.boxBd[1], COL.boxBd[2], COL.boxBd[3], 0.9)
            GameTooltip:Hide()
        end)
    end
    toggle:SetShown(visible and true or false)
    -- seta para a direita = recolher na mochila; para a esquerda = abrir o painel
    if panelOn then
        toggle.arrow:SetTexCoord(0, 1, 0, 1)
    else
        toggle.arrow:SetTexCoord(1, 0, 0, 1)
    end
end

function EP.Hide()
    if panel then panel:Hide() end
end

function EP.IsShown()
    return panel and panel:IsShown() or false
end
