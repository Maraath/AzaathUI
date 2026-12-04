--[[----------------------------------------------------------------------------
    AzaathUI - Modules/MapChrome.lua
    A moldura do mapa-múndi "Expedição" (arte tools/map-ui-concept/expedicao/concept.png):
      · moldura de pedra com colunas de runas azaath, estandarte gasto no alto com o nome do lugar
        (clique sobe um nível) e o estandarte pendurado à esquerda
      · 8 botões nos encaixes de pedra dos cantos de baixo: Missões, Loremaster, Coleta, Filtros |
        Centralizar, Configurações, Tela cheia, Fechar
      · Filtros = lugares no mapa + Nomes/Terreno/Inexploradas (a antiga barra de status)
    Texturas: Media/MapFrame/Exp* (tools/map-ui-concept/expedicao/gen.js); painéis ainda usam as de gen.js.
    O mapa em si (Modules/WorldMap.lua) chama: SetBreadcrumb, SetHover, OnWindowMode.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("MapChrome")

local TEX = Azaath.media.path .. "MapFrame\\"
local floor, min, max, sin = math.floor, math.min, math.max, math.sin
local ipairs, pairs = ipairs, pairs

local CYAN = { 0.37, 0.89, 0.90 }

local api                 -- funções do mapa (WorldMap: M.api)
local U = {}              -- peças da moldura

local function Font(fs, size, bold)
    local m = Azaath.media or {}
    local file = bold and (m.fontCard or m.fontCardR) or (m.fontCardR or m.fontCard)
    if not (file and pcall(fs.SetFont, fs, file, size, "")) then fs:SetFontObject(GameFontHighlight) end
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
end

local function Upper(t) return Azaath.Upper and Azaath.Upper(t) or (t or ""):upper() end

-- textura em 9 partes (mx, my: margens em pixels de interface; my = altura/2 vira 3 partes)
local function Nine(parent, name, mx, my, layer, sub)
    local sz = Azaath.MapFrameTex and Azaath.MapFrameTex[name] or { 64, 64 }
    local u, v = mx / sz[1], my / sz[2]
    local cells = {
        { 0, u, 0, v }, { u, 1 - u, 0, v }, { 1 - u, 1, 0, v },
        { 0, u, v, 1 - v }, { u, 1 - u, v, 1 - v }, { 1 - u, 1, v, 1 - v },
        { 0, u, 1 - v, 1 }, { u, 1 - u, 1 - v, 1 }, { 1 - u, 1, 1 - v, 1 },
    }
    local t = {}
    for i, c in ipairs(cells) do
        local x = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
        x:SetTexture(TEX .. name)
        x:SetTexCoord(c[1], c[2], c[3], c[4])
        t[i] = x
    end
    t[1]:SetPoint("TOPLEFT"); t[1]:SetSize(mx, my)
    t[3]:SetPoint("TOPRIGHT"); t[3]:SetSize(mx, my)
    t[7]:SetPoint("BOTTOMLEFT"); t[7]:SetSize(mx, my)
    t[9]:SetPoint("BOTTOMRIGHT"); t[9]:SetSize(mx, my)
    t[2]:SetPoint("TOPLEFT", t[1], "TOPRIGHT"); t[2]:SetPoint("BOTTOMRIGHT", t[3], "BOTTOMLEFT")
    t[8]:SetPoint("TOPLEFT", t[7], "TOPRIGHT"); t[8]:SetPoint("BOTTOMRIGHT", t[9], "BOTTOMLEFT")
    t[4]:SetPoint("TOPLEFT", t[1], "BOTTOMLEFT"); t[4]:SetPoint("BOTTOMRIGHT", t[7], "TOPRIGHT")
    t[6]:SetPoint("TOPLEFT", t[3], "BOTTOMLEFT"); t[6]:SetPoint("BOTTOMRIGHT", t[9], "TOPRIGHT")
    t[5]:SetPoint("TOPLEFT", t[1], "BOTTOMRIGHT"); t[5]:SetPoint("BOTTOMRIGHT", t[9], "TOPLEFT")
    local obj = { tex = t }
    function obj:SetTexture(n) for _, x in ipairs(self.tex) do x:SetTexture(TEX .. n) end end
    function obj:SetVertexColor(r, g, b, a) for _, x in ipairs(self.tex) do x:SetVertexColor(r, g, b, a or 1) end end
    function obj:SetShown(on) for _, x in ipairs(self.tex) do x:SetShown(on) end end
    return obj
end
M.Nine = Nine
M.Font = Font

local function DB() return Azaath.db.worldmap end

local function GetStyle()
    local s = Azaath.ResolveModuleStyle and Azaath.ResolveModuleStyle(DB()) or "azaath"
    if s == "bdo" then return "azaath" end
    return s
end
M.GetStyle = GetStyle

-- um pixel da tela em unidades de interface do quadro (linhas nítidas em qualquer escala)
local function Pixel(frame)
    local f = (PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()) or 1
    local s = frame:GetEffectiveScale() or 1
    return f / (s > 0 and s or 1)
end
M.Pixel = Pixel

-- caixa arredondada da arte: fundo de cantos redondos e UM filete com arcos lisos nos cantos.
-- As retas são linhas de exatamente 1 pixel da tela; os arcos têm a mesma espessura.
-- radius (em pixels da tela): 6 = cartões (CardFill/CardArc), 9 = janelas (PanelFill/PanelArc).
-- fill, edge: { r, g, b, a }
function M.RoundBox(parent, radius, fill, edge, layer)
    local p = Pixel(parent)
    local st = GetStyle()
    if st == "elegancy" or st == "blizzard" then
        local box = { edge = {} }
        local bgCol = fill or (st == "blizzard" and { 0.085, 0.078, 0.070, 0.96 } or { 0.06, 0.06, 0.075, 0.94 })
        local edCol = st == "blizzard" and (edge or { 0.42, 0.34, 0.22, 1 }) or { 0, 0, 0, 1 }
        box.fill = parent:CreateTexture(nil, layer or "BACKGROUND", nil, -4)
        box.fill:SetAllPoints(parent)
        box.fill:SetColorTexture(bgCol[1], bgCol[2], bgCol[3], bgCol[4] or 0.94)
        local function Edge(a1, a2, w, h)
            local t = parent:CreateTexture(nil, "BORDER", nil, 1)
            t:SetColorTexture(1, 1, 1, 1)
            t:SetPoint(a1); t:SetPoint(a2)
            if w then t:SetWidth(w) else t:SetHeight(h) end
            box.edge[#box.edge + 1] = t
        end
        Edge("TOPLEFT", "TOPRIGHT", nil, p)
        Edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, p)
        Edge("TOPLEFT", "BOTTOMLEFT", p, nil)
        Edge("TOPRIGHT", "BOTTOMRIGHT", p, nil)
        function box:SetEdgeColor(r, g, b, a) for _, t in ipairs(self.edge) do t:SetVertexColor(r, g, b, a or 1) end end
        function box:SetEdgeAlpha(a) for _, t in ipairs(self.edge) do t:SetAlpha(a) end end
        box:SetEdgeColor(edCol[1], edCol[2], edCol[3], edCol[4] or 1)
        box.R, box.p = 0, p
        return box
    end
    local R = radius * p
    local big = radius >= 9
    local box = { edge = {} }
    box.fill = Nine(parent, big and "PanelFill" or "CardFill", R, R, layer or "BACKGROUND", -4)
    box.fill:SetVertexColor(fill[1], fill[2], fill[3], fill[4] or 1)
    local function Edge(a1, x1, y1, a2, x2, y2, w, h)
        local t = parent:CreateTexture(nil, "BORDER", nil, 1)
        t:SetColorTexture(1, 1, 1, 1)
        t:SetPoint(a1, x1, y1); t:SetPoint(a2, x2, y2)
        if w then t:SetWidth(w) else t:SetHeight(h) end
        box.edge[#box.edge + 1] = t
    end
    Edge("TOPLEFT", R, 0, "TOPRIGHT", -R, 0, nil, p)
    Edge("BOTTOMLEFT", R, 0, "BOTTOMRIGHT", -R, 0, nil, p)
    Edge("TOPLEFT", 0, -R, "BOTTOMLEFT", 0, R, p, nil)
    Edge("TOPRIGHT", 0, -R, "BOTTOMRIGHT", 0, R, p, nil)
    for _, c in ipairs({ { "TOPLEFT", 0, 1, 0, 1 }, { "TOPRIGHT", 1, 0, 0, 1 },
                         { "BOTTOMLEFT", 0, 1, 1, 0 }, { "BOTTOMRIGHT", 1, 0, 1, 0 } }) do
        local t = parent:CreateTexture(nil, "BORDER", nil, 1)
        t:SetTexture(TEX .. (big and "PanelArc" or "CardArc"))
        t:SetTexCoord(c[2], c[3], c[4], c[5])
        t:SetSize(R, R)
        t:SetPoint(c[1])
        box.edge[#box.edge + 1] = t
    end
    function box:SetEdgeColor(r, g, b, a) for _, t in ipairs(self.edge) do t:SetVertexColor(r, g, b, a or 1) end end
    function box:SetEdgeAlpha(a) for _, t in ipairs(self.edge) do t:SetAlpha(a) end end
    box:SetEdgeColor(edge[1], edge[2], edge[3], edge[4] or 1)
    box.R, box.p = R, p
    return box
end

-- as janelas (missões, detalhes, menus, busca): ardósia translúcida e filete verde-acinzentado
local function HasTemplate(name)
    return _G.C_XMLUtil and _G.C_XMLUtil.GetTemplateInfo and _G.C_XMLUtil.GetTemplateInfo(name) ~= nil
end
M.HasTemplate = HasTemplate

local function TryAtlas(tex, atlas, useSize)
    if tex and tex.SetAtlas and atlas then
        local ok = pcall(tex.SetAtlas, tex, atlas, useSize and true or false)
        if ok and tex:GetAtlas() then return true end
    end
    return false
end
M.TryAtlas = TryAtlas

local function ReadTexInfo(tex)
    if not tex then return nil end
    local info = {}
    if tex.GetAtlas then
        local ok, atlas = pcall(tex.GetAtlas, tex)
        if ok and atlas and atlas ~= "" then info.atlas = atlas end
    end
    if not info.atlas and tex.GetTexture then
        local ok, path = pcall(tex.GetTexture, tex)
        if ok and path and path ~= "" then
            info.texture = path
            if tex.GetTexCoord then
                local cok, l, r, t, b = pcall(tex.GetTexCoord, tex)
                if cok and l then info.coords = { l, r, t, b } end
            end
        end
    end
    if not info.atlas and not info.texture then return nil end
    return info
end

local function ApplyTexInfo(dst, info, useSize)
    if not (dst and info) then return false end
    if info.atlas and TryAtlas(dst, info.atlas, useSize) then return true end
    if info.texture then
        dst:SetTexture(info.texture)
        if info.coords then
            dst:SetTexCoord(info.coords[1], info.coords[2], info.coords[3], info.coords[4])
        else
            dst:SetTexCoord(0, 1, 0, 1)
        end
        return true
    end
    return false
end

local blizzMapAssets
function M.GetBlizzAssets()
    if blizzMapAssets then return blizzMapAssets end
    local a = {}
    local qmf = _G.QuestMapFrame
    if qmf then
        if qmf.QuestsFrame and qmf.QuestsFrame.Background then
            a.questBg = ReadTexInfo(qmf.QuestsFrame.Background)
        end
        local df = qmf.DetailsFrame
        if df then
            if df.ScrollFrame and df.ScrollFrame.GetRegions then
                for _, reg in ipairs({ df.ScrollFrame:GetRegions() }) do
                    if reg and reg.IsObjectType and reg:IsObjectType("Texture") then
                        local info = ReadTexInfo(reg)
                        if info then a.parchment = a.parchment or info end
                    end
                end
            end
            if df.Bg then a.parchment = a.parchment or ReadTexInfo(df.Bg) end
            if df.RewardsFrame then
                if df.RewardsFrame.Background then a.rewardsBg = ReadTexInfo(df.RewardsFrame.Background) end
                if df.RewardsFrame.Header and df.RewardsFrame.Header.GetRegions then
                    for _, reg in ipairs({ df.RewardsFrame.Header:GetRegions() }) do
                        if reg and reg.IsObjectType and reg:IsObjectType("Texture") then
                            a.rewardsDiv = a.rewardsDiv or ReadTexInfo(reg)
                        end
                    end
                end
            end
        end
    end
    local wmf = _G.WorldMapFrame
    if wmf and wmf.NavBar then
        if wmf.NavBar.overlay and wmf.NavBar.overlay.GetRegions then
            for _, reg in ipairs({ wmf.NavBar.overlay:GetRegions() }) do
                if reg and reg.IsObjectType and reg:IsObjectType("Texture") then
                    a.navBg = a.navBg or ReadTexInfo(reg)
                end
            end
        end
    end
    blizzMapAssets = a
    return a
end
M.ReadTexInfo = ReadTexInfo
M.ApplyTexInfo = ApplyTexInfo

local PANEL_FILL, PANEL_EDGE = { 0.055, 0.078, 0.092, 0.95 }, { 0.27, 0.40, 0.43, 1 }
function M.PanelBox(parent)
    local st = GetStyle()
    if st == "blizzard" then
        local a = M.GetBlizzAssets()
        local bg = parent:CreateTexture(nil, "BACKGROUND", nil, -4)
        bg:SetAllPoints(parent)
        if not (a.questBg and ApplyTexInfo(bg, a.questBg, false))
            and not TryAtlas(bg, "QuestLog-main-background", false)
            and not TryAtlas(bg, "UI-Background-Rock", false) then
            bg:SetColorTexture(0.08, 0.072, 0.065, 0.97)
        end
        if HasTemplate("InsetFrameTemplate") then
            local inset = CreateFrame("Frame", nil, parent, "InsetFrameTemplate")
            inset:SetAllPoints(parent)
            inset:SetFrameLevel(parent:GetFrameLevel() + 1)
            if inset.Bg then inset.Bg:Hide() end
            return { fill = bg, inset = inset, R = 0, p = Pixel(parent), SetEdgeColor = function() end, SetEdgeAlpha = function() end }
        end
    end
    local fill = st == "elegancy" and { 0.06, 0.06, 0.075, 0.95 }
        or (st == "blizzard" and { 0.08, 0.072, 0.065, 0.96 } or PANEL_FILL)
    local edge = st == "elegancy" and { 0, 0, 0, 1 }
        or (st == "blizzard" and { 0.42, 0.34, 0.22, 1 } or PANEL_EDGE)
    local box = M.RoundBox(parent, 9, fill, edge)
    -- luz fina no alto, por dentro
    local hi = parent:CreateTexture(nil, "BORDER", nil, 0)
    if st == "elegancy" then
        hi:SetColorTexture(0.22, 0.22, 0.26, 0.75)
    elseif st == "blizzard" then
        hi:SetColorTexture(0.75, 0.62, 0.36, 0.22)
    else
        hi:SetColorTexture(1, 1, 1, 0.04)
    end
    hi:SetPoint("TOPLEFT", box.R, -2 * box.p); hi:SetPoint("TOPRIGHT", -box.R, -2 * box.p); hi:SetHeight(box.p)
    return box
end

local function Tex(parent, name, w, h, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(TEX .. name)
    if w then t:SetSize(w, h or w) end
    return t
end
M.Tex = Tex

-- X no canto superior direito de um painel do estandarte: fecha pelo menu lateral (o ícone apaga junto)
function M.PanelClose(panel)
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(24, 24)
    b:SetPoint("TOPRIGHT", -8, -8)
    b:SetFrameLevel(panel:GetFrameLevel() + 5)
    local i = Tex(b, "IcoClose", 14, 14)
    i:SetPoint("CENTER")
    b:SetScript("OnEnter", function() i:SetVertexColor(CYAN[1], CYAN[2], CYAN[3]) end)
    b:SetScript("OnLeave", function() i:SetVertexColor(1, 1, 1) end)
    b:SetScript("OnClick", function() M:SetActive(nil) end)
    return b
end

-- local DB já definido acima

-- faixa de nível de um mapa: tenta a do jogo (C_Map.GetMapLevels; no Forever devolve 0)
-- e, senão, a das missões que começam na zona (QuestDB:ZoneLevelRange).
function M.MapLevels(mapID)
    if C_Map and C_Map.GetMapLevels then
        local ok, lo, hi = pcall(C_Map.GetMapLevels, mapID)
        if ok and lo and hi and lo > 0 and hi > 0 then return lo, hi end
    end
    local Q = Azaath:GetModule("QuestDB")
    if Q and Q.ZoneLevelRange then
        local lo, hi = Q:ZoneLevelRange(mapID)
        if lo and hi then return lo, hi end
    end
end

-- cor da dificuldade da faixa para o nível do jogador (vermelho > laranja > amarelo > verde > cinza)
function M.LevelColor(lo, hi)
    local me = UnitLevel and UnitLevel("player") or 0
    if me < lo - 2 then return { 0.95, 0.38, 0.28 }
    elseif me < lo then return { 1, 0.62, 0.25 }
    elseif me <= hi then return { 1, 0.84, 0.3 }
    elseif me <= hi + 5 then return { 0.5, 0.86, 0.42 } end
    return { 0.62, 0.62, 0.62 }
end

---------------------------------------------------------------------------
-- Moldura "Expedição": peças recortadas da arte 2000x1116 (tools/map-ui-concept/expedicao/gen.js),
-- escaladas pela largura da janela (k = largura / 2000). As vigas e as colunas de runas esticam;
-- cantos, estandarte de cima (com as cordas) e estandarte pendurado ficam no tamanho da arte.
---------------------------------------------------------------------------
local ART_W = 2000
local PAPER_L, PAPER_T, PAPER_R, PAPER_B = 76, 65, 76, 68     -- o papel do mapa dentro da moldura
local SIDE_W_WIN, SIDE_W_MAX, SIDE_GAP = 340, 360, 6          -- gaveta lateral direita (fora do mapa)
-- botões (pixels da arte): o menu desce pelo pano do estandarte à direita do mapa; fechar e tela cheia no alto à direita
local MENU_STEP, MENU_SIZE = 60, 60
-- tela cheia e fechar: medalhões na pedra do canto superior direito (50 px da borda direita em 2000 px)
local WIN_Y, WIN_RIGHT, WIN_STEP, WIN_SIZE = 34, 50, 56, 48
local TITLE_Y, TITLE_SIZE, TITLE_W = 93, 52, 330               -- nome do lugar no estandarte

local function SideOpen() return U.active == "quests" or U.active == "loremaster" end
function M:GetSideWidth(h)
    if not SideOpen() then return 0 end
    if api and api.IsMaximized and api.IsMaximized() then return SIDE_W_MAX end
    h = h or (U.f and U.f:GetHeight()) or 692
    return max(280, min(380, floor(h * 0.5)))
end
function M.GetSideDock() return U.sideDock end

local function Piece(parent, name, sub)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, sub or 0)
    t:SetTexture(TEX .. name)
    return t
end

local function TitleFit()
    local fs, k = U.title, U.k or 0.6
    local st = GetStyle()
    if st == "blizzard" then
        U.titleBtn:Hide()
        return
    end
    U.titleBtn:Show()
    if st == "elegancy" then
        local file = Azaath.media and Azaath.media.fontBold or Azaath.media and Azaath.media.font or STANDARD_TEXT_FONT
        local size = 14
        repeat
            fs:SetFont(file, size, "OUTLINE")
            fs:SetText(U.titleText or "")
            if fs:GetStringWidth() <= 260 or size <= 10 then break end
            size = size - 1
        until false
        fs:SetShadowOffset(1, -1)
        fs:SetTextColor(1, 1, 1)
        local lv = U.titleLv
        if lv then
            local lf = Azaath.media and Azaath.media.font or STANDARD_TEXT_FONT
            if not pcall(lv.SetFont, lv, lf, 11, "OUTLINE") then lv:SetFontObject(GameFontNormal) end
            lv:SetShadowOffset(1, -1)
            lv:ClearAllPoints()
            lv:SetPoint("LEFT", fs, "RIGHT", 10, 0)
            lv:SetText(U.titleLvText or "")
            local c = U.titleLvColor
            if c then lv:SetTextColor(c[1], c[2], c[3]) end
        end
        U.titleBtn:SetSize(max(fs:GetStringWidth() + (U.titleLvText and 80 or 0), 60) + 16, 28)
        return
    end
    local file = Azaath.media and Azaath.media.fontTitleB or STANDARD_TEXT_FONT
    local size = floor(TITLE_SIZE * k + 0.5)
    repeat
        fs:SetFont(file, size, "")
        fs:SetText(U.titleText or "")
        if fs:GetStringWidth() <= TITLE_W * k or size <= 11 then break end
        size = size - 1
    until false
    fs:SetShadowOffset(2 * k, -2 * k)
    local lv = U.titleLv
    if lv then
        local lf = Azaath.media and (Azaath.media.fontCinzel or Azaath.media.fontTitleB) or STANDARD_TEXT_FONT
        if not pcall(lv.SetFont, lv, lf, max(9, floor(24 * k + 0.5)), "") then lv:SetFontObject(GameFontNormal) end
        lv:SetShadowOffset(1.5 * k, -1.5 * k)
        lv:ClearAllPoints()
        lv:SetPoint("TOP", fs, "BOTTOM", 0, -3 * k)
        lv:SetText(U.titleLvText or "")
        local c = U.titleLvColor
        if c then lv:SetTextColor(c[1], c[2], c[3]) end
    end
    U.titleBtn:SetSize(max(fs:GetStringWidth(), 60 * k) + 24 * k, 64 * k)
end

local function BuildFrame(f)
    local fr = CreateFrame("Frame", nil, f)
    fr:SetAllPoints()
    fr:SetFrameLevel(f:GetFrameLevel() + 28)
    U.fr = fr
    local P = {}
    for _, n in ipairs({ "ExpTopL", "ExpTopMidL", "ExpTopMidR", "ExpTopR", "ExpLeft", "ExpRight", "ExpBotL", "ExpBotMid", "ExpBotR" }) do
        P[n] = Piece(fr, n, 0)
    end
    P.ExpBanner = Piece(fr, "ExpBanner", 2)     -- estandarte e cordas por cima das vigas
    P.ExpFlag = Piece(fr, "ExpFlag", 3)         -- o estandarte do menu, à direita do mapa
    P.ExpFlag:SetTexCoord(1, 0, 0, 1)
    U.P = P

    local st = GetStyle()
    if st == "elegancy" then
        if Azaath.SkinElegancyBox then
            Azaath.SkinElegancyBox(f, 0.94, 0, 0, 0, 1, false)
        end
        local eh = CreateFrame("Frame", nil, fr)
        eh:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
        eh:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
        eh:SetHeight(32)
        eh:SetFrameLevel(fr:GetFrameLevel())
        local ehBg = eh:CreateTexture(nil, "BACKGROUND")
        ehBg:SetAllPoints(eh)
        ehBg:SetColorTexture(0.09, 0.09, 0.11, 0.97)
        local ehLine = eh:CreateTexture(nil, "BORDER")
        ehLine:SetPoint("BOTTOMLEFT", eh, "BOTTOMLEFT", 0, 0)
        ehLine:SetPoint("BOTTOMRIGHT", eh, "BOTTOMRIGHT", 0, 0)
        ehLine:SetHeight(Pixel(eh))
        ehLine:SetColorTexture(0.22, 0.22, 0.26, 0.95)
        U.elegHeader = eh
    elseif st == "blizzard" then
        local p = Pixel(f)
        local a = M.GetBlizzAssets()

        -- Fundo escuro sob toda a janela (evita vazamento nas bordas)
        local winBg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        winBg:SetAllPoints(f)
        if not TryAtlas(winBg, "UI-Background-Rock", false) then
            winBg:SetColorTexture(0.075, 0.068, 0.060, 0.98)
        end
        U.blizzBg = winBg

        if HasTemplate("PortraitFrameTemplate") then
            local bf = CreateFrame("Frame", nil, fr, "PortraitFrameTemplate")
            bf:SetAllPoints(f)
            bf:SetFrameLevel(fr:GetFrameLevel() + 1)
            if bf.Bg then bf.Bg:Hide() end
            local portTex = (bf.PortraitContainer and bf.PortraitContainer.portrait) or bf.portrait
            if portTex then
                if _G.SetPortraitToTexture then
                    pcall(_G.SetPortraitToTexture, portTex, "Interface\\Icons\\INV_Misc_Book_09")
                else
                    portTex:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
                end
            end
            local titleTxt = (bf.TitleContainer and bf.TitleContainer.TitleText) or bf.TitleText
            if titleTxt then
                titleTxt:SetText(Azaath.L("Mapa e Registro de Missões", "Map & Quest Log"))
                U.blizzTitleTxt = titleTxt
            end
            if bf.CloseButton then
                bf.CloseButton:SetScript("OnClick", function() if api and api.Close then api.Close() end end)
            end
            if HasTemplate("MaximizeMinimizeButtonFrameTemplate") and bf.CloseButton then
                local mm = CreateFrame("Frame", nil, bf, "MaximizeMinimizeButtonFrameTemplate")
                mm:SetSize(22, 22)
                mm:SetPoint("RIGHT", bf.CloseButton, "LEFT", -1, 0)
                if mm.MaximizeButton then
                    mm.MaximizeButton:SetScript("OnClick", function() if api and api.SetMaximized then api.SetMaximized(true) end end)
                end
                if mm.MinimizeButton then
                    mm.MinimizeButton:SetScript("OnClick", function() if api and api.SetMaximized then api.SetMaximized(false) end end)
                end
                U.blizzMaxMin = mm
            end
            U.blizzPortraitFrame = bf
        else
            Azaath.SetBackdrop(f, {
                bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            f:SetBackdropColor(0.085, 0.075, 0.068, 0.97)
            f:SetBackdropBorderColor(0, 0, 0, 1)
        end

        -- Barra de navegação (Mundo | Continente ▼ | Zona ▼ | Nível | ⌖ | X)
        local nav = CreateFrame("Frame", nil, fr, HasTemplate("InsetFrameTemplate") and "InsetFrameTemplate" or nil)
        nav:SetHeight(28)
        nav:SetFrameLevel(fr:GetFrameLevel() + 3)
        if nav.Bg then
            if not (a.navBg and ApplyTexInfo(nav.Bg, a.navBg, false))
                and not TryAtlas(nav.Bg, "UI-Frame-InnerTop", false) then
                nav.Bg:SetColorTexture(0.07, 0.062, 0.055, 0.96)
            end
        else
            local navBg = nav:CreateTexture(nil, "BACKGROUND")
            navBg:SetAllPoints(nav)
            navBg:SetColorTexture(0.07, 0.062, 0.055, 0.96)
        end

        local drop = CreateFrame("Frame", nil, fr, HasTemplate("InsetFrameTemplate") and "InsetFrameTemplate" or nil)
        drop:SetFrameLevel(fr:GetFrameLevel() + 30)
        drop:EnableMouse(true)
        if drop.Bg then drop.Bg:SetColorTexture(0.07, 0.065, 0.058, 0.98) end
        drop.rows = {}
        drop:Hide()
        U.blizzDrop = drop

        local function ShowDrop(anchor, list, curID)
            if drop:IsShown() and drop.owner == anchor then drop:Hide(); return end
            drop.owner = anchor
            for _, r in ipairs(drop.rows) do r:Hide() end
            local maxW, y = 155, 6
            for idx, item in ipairs(list) do
                local r = drop.rows[idx]
                if not r then
                    r = CreateFrame("Button", nil, drop)
                    r:SetHeight(20)
                    local hl = r:CreateTexture(nil, "HIGHLIGHT")
                    hl:SetAllPoints()
                    hl:SetColorTexture(0.85, 0.70, 0.30, 0.25)
                    r.fs = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    r.fs:SetPoint("LEFT", 8, 0)
                    r.fs:SetJustifyH("LEFT")
                    drop.rows[idx] = r
                end
                r.fs:SetText(item.name or "")
                r.fs:SetTextColor(item.id == curID and 1.0 or 0.95, item.id == curID and 0.82 or 0.92, item.id == curID and 0.0 or 0.84)
                maxW = max(maxW, (r.fs:GetStringWidth() or 120) + 22)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", drop, "TOPLEFT", 5, -y)
                r:SetPoint("TOPRIGHT", drop, "TOPRIGHT", -5, -y)
                r:SetScript("OnClick", function()
                    drop:Hide()
                    if api and api.ShowMap then api.ShowMap(item.id) end
                end)
                r:Show()
                y = y + 20
            end
            drop:SetSize(maxW, max(28, y + 6))
            drop:ClearAllPoints()
            drop:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
            drop:Show()
        end

        local function MakeNavPill(parent, withArrow, isHome)
            local b = CreateFrame("Button", nil, parent)
            b:SetHeight(22)
            local bg = b:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            if isHome then
                if not TryAtlas(bg, "NavBar-HomeButton", false) then
                    bg:SetColorTexture(0.28, 0.06, 0.05, 0.90)
                end
            else
                if not TryAtlas(bg, "NavBar-Button-Background", false) then
                    bg:SetColorTexture(0.11, 0.095, 0.08, 0.92)
                end
            end
            local edge = b:CreateTexture(nil, "BORDER")
            edge:SetPoint("TOPRIGHT"); edge:SetPoint("BOTTOMRIGHT"); edge:SetWidth(p)
            edge:SetColorTexture(0.45, 0.35, 0.18, 0.85)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            if not TryAtlas(hl, "NavBar-Button-Highlight", false) then
                hl:SetColorTexture(1, 0.82, 0.2, 0.18)
            end
            b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            b.fs:SetPoint("LEFT", 10, 0)
            b.fs:SetTextColor(1.0, isHome and 0.92 or 0.82, isHome and 0.72 or 0.0)
            if withArrow then
                b.arr = b:CreateTexture(nil, "ARTWORK")
                b.arr:SetSize(12, 12)
                b.arr:SetPoint("RIGHT", -6, 0)
                b.arr:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
                b.arr:SetVertexColor(1.0, 0.84, 0.18)
            end
            return b
        end

        local bWorld = MakeNavPill(nav, false, true)
        bWorld:SetPoint("LEFT", nav, "LEFT", 6, 0)
        bWorld.fs:SetText(Azaath.L("Mundo", "World"))
        bWorld:SetWidth(66)
        bWorld:SetScript("OnClick", function() drop:Hide(); if api and api.ShowMap then api.ShowMap(api.WORLD) end end)

        local bCont = MakeNavPill(nav, true, false)
        bCont:SetPoint("LEFT", bWorld, "RIGHT", 2, 0)
        bCont:SetWidth(152)
        bCont:SetScript("OnClick", function(self)
            local conts = api and api.Conts and api.Conts() or {}
            local list = {}
            for _, c in ipairs(conts) do list[#list + 1] = { id = c.id, name = c.name } end
            table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
            ShowDrop(self, list, nav.contID)
        end)

        local bZone = MakeNavPill(nav, true, false)
        bZone:SetPoint("LEFT", bCont, "RIGHT", 2, 0)
        bZone:SetWidth(180)
        bZone:SetScript("OnClick", function(self)
            local zones = api and api.Zones and api.Zones() or {}
            local list = {}
            for _, z in ipairs(zones) do
                if not nav.contID or (z.cont and z.cont.id == nav.contID) then
                    list[#list + 1] = { id = z.id, name = z.name }
                end
            end
            table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
            ShowDrop(self, list, nav.zoneID)
        end)

        local bUp = CreateFrame("Button", nil, nav)
        bUp:SetSize(18, 18)
        bUp:SetPoint("RIGHT", nav, "RIGHT", -6, 0)
        bUp:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
        bUp:SetPushedTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Down")
        bUp:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Highlight", "ADD")
        bUp:SetScript("OnClick", function() drop:Hide(); if api and api.GoUp then api.GoUp() end end)
        bUp:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(Azaath.L("Subir um nível", "Go up one level")); GameTooltip:Show()
        end)
        bUp:SetScript("OnLeave", function() GameTooltip:Hide() end)

        local bMe = CreateFrame("Button", nil, nav)
        bMe:SetSize(20, 20)
        bMe:SetPoint("RIGHT", bUp, "LEFT", -3, 0)
        bMe:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
        bMe:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Down")
        bMe:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        bMe:SetScript("OnClick", function() drop:Hide(); if api and api.FocusPlayer then api.FocusPlayer() end end)
        bMe:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(Azaath.L("Centralizar em mim", "Center on me")); GameTooltip:Show()
        end)
        bMe:SetScript("OnLeave", function() GameTooltip:Hide() end)

        local lvTxt = nav:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lvTxt:SetPoint("RIGHT", bMe, "LEFT", -8, 0)

        nav.bWorld, nav.bCont, nav.bZone, nav.lvTxt = bWorld, bCont, bZone, lvTxt
        U.blizzNav = nav
    end

    -- gaveta lateral direita (Missões / Loremaster), lado a lado com o mapa
    local dock = CreateFrame("Frame", nil, f)
    dock:SetFrameLevel(f:GetFrameLevel() + 25)
    dock:EnableMouse(true)
    M.PanelBox(dock)
    dock:Hide()
    U.sideDock = dock

    -- botão de recolher/expandir no canto inferior direito do mapa (estilo Blizzard: [◀ ?])
    local db = CreateFrame("Button", nil, fr)
    db:SetSize(st == "blizzard" and 34 or 32, st == "blizzard" and 26 or 32)
    db:SetFrameLevel(fr:GetFrameLevel() + 6)
    if st == "blizzard" then
        local dbg = db:CreateTexture(nil, "BACKGROUND")
        dbg:SetAllPoints()
        if not TryAtlas(dbg, "QuestLog-tab", false) then
            dbg:SetColorTexture(0.14, 0.11, 0.08, 0.96)
        end
        if HasTemplate("InsetFrameTemplate") then
            local ins = CreateFrame("Frame", nil, db, "InsetFrameTemplate")
            ins:SetAllPoints(); ins:SetFrameLevel(db:GetFrameLevel())
            if ins.Bg then ins.Bg:Hide() end
        else
            M.RoundBox(db, 4, { 0.14, 0.11, 0.08, 0.96 }, { 0.65, 0.52, 0.24 })
        end
        local dhl = db:CreateTexture(nil, "HIGHLIGHT")
        dhl:SetAllPoints()
        dhl:SetColorTexture(1, 0.82, 0.25, 0.18)
        db.ico = db:CreateTexture(nil, "OVERLAY")
        db.ico:SetSize(11, 11)
        db.ico:SetPoint("LEFT", 4, 0)
        db.ico:SetTexture((Azaath.media.path .. "MapUI\\") .. "ChevronRight.tga")
        db.ico:SetVertexColor(1, 0.82, 0.15)
        db.qico = db:CreateTexture(nil, "OVERLAY")
        db.qico:SetSize(15, 15)
        db.qico:SetPoint("RIGHT", -3, 0)
        if not TryAtlas(db.qico, "QuestTurnin", false) then
            db.qico:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
        end
    else
        M.RoundBox(db, 6, { 0.08, 0.11, 0.13, 0.96 }, { 0.72, 0.60, 0.36 })
        local dhl = db:CreateTexture(nil, "HIGHLIGHT")
        dhl:SetAllPoints()
        dhl:SetColorTexture(0.95, 0.82, 0.45, 0.18)
        db.ico = db:CreateTexture(nil, "OVERLAY")
        db.ico:SetSize(16, 16)
        db.ico:SetPoint("CENTER")
        db.ico:SetTexture((Azaath.media.path .. "MapUI\\") .. "ChevronRight.tga")
        db.ico:SetVertexColor(0.95, 0.82, 0.42)
    end
    db:SetScript("OnClick", function()
        M:SetActive(SideOpen() and nil or "quests")
    end)
    db:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(SideOpen() and Azaath.L("Recolher painel", "Collapse panel") or Azaath.L("Abrir Registro de Missões", "Open Quest Log"))
        GameTooltip:Show()
    end)
    db:SetScript("OnLeave", function() GameTooltip:Hide() end)
    U.dockBtn = db

    -- controle discreto de zoom (+ / -) no canto inferior direito do mapa, acima do botão da gaveta
    local zb = CreateFrame("Frame", nil, fr)
    zb:SetSize(28, 54)
    zb:SetFrameLevel(fr:GetFrameLevel() + 6)
    M.RoundBox(zb, 6, { 0.08, 0.11, 0.13, 0.90 }, { 0.72, 0.60, 0.36, 0.78 })
    zb:SetAlpha(0.75)
    local zdiv = zb:CreateTexture(nil, "BORDER", nil, 2)
    zdiv:SetColorTexture(0.72, 0.60, 0.36, 0.30)
    zdiv:SetPoint("LEFT", 5, 0)
    zdiv:SetPoint("RIGHT", -5, 0)
    zdiv:SetHeight(Pixel(zb))

    local function MakeZoomBtn(anchor, iconName, tip, onClick)
        local b = CreateFrame("Button", nil, zb)
        b:SetSize(28, 27)
        b:SetPoint(anchor, zb, anchor)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 2, -2)
        hl:SetPoint("BOTTOMRIGHT", -2, 2)
        hl:SetColorTexture(0.95, 0.82, 0.45, 0.18)
        b.ico = b:CreateTexture(nil, "OVERLAY")
        b.ico:SetSize(13, 13)
        b.ico:SetPoint("CENTER")
        b.ico:SetTexture((Azaath.media.path .. "MapUI\\") .. iconName)
        b.ico:SetVertexColor(0.95, 0.82, 0.42)
        b:SetScript("OnClick", onClick)
        b:SetScript("OnMouseDown", function(self) if self._canZoom ~= false then self.ico:SetAlpha(0.65) end end)
        b:SetScript("OnMouseUp", function(self) self.ico:SetAlpha(self._canZoom == false and 0.28 or 1) end)
        b:SetScript("OnEnter", function(self)
            zb:SetAlpha(1)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(type(tip) == "function" and tip() or tip)
            GameTooltip:AddLine(Azaath.L("A roda do mouse também ajusta o zoom", "Mouse wheel also adjusts zoom"), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function()
            if not zb:IsMouseOver() then zb:SetAlpha(0.75) end
            GameTooltip:Hide()
        end)
        return b
    end

    U.zoomIn = MakeZoomBtn("TOP", "Plus.tga", function() return Azaath.L("Aproximar", "Zoom in") end, function()
        if api and api.ZoomIn then api.ZoomIn() end
    end)
    U.zoomOut = MakeZoomBtn("BOTTOM", "Minus.tga", function() return Azaath.L("Afastar", "Zoom out") end, function()
        if api and api.ZoomOut then api.ZoomOut() end
    end)
    U.zoomBox = zb

    -- alça de redimensionar a janela inteira do mapa (canto inferior direito, modo janela)
    local rg = CreateFrame("Button", nil, fr)
    rg:SetSize(20, 20)
    rg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
    rg:SetFrameLevel(fr:GetFrameLevel() + 10)
    rg:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    rg:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    rg:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    rg:RegisterForClicks("RightButtonUp")
    rg:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
        GameTooltip:SetText(Azaath.L("Arraste para redimensionar o mapa", "Drag to resize map"))
        GameTooltip:AddLine(Azaath.L("Clique direito: tamanho padrão", "Right-click: default size"), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    rg:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rg:SetScript("OnClick", function()
        if api and api.SetWindowHeight then api.SetWindowHeight(nil) end
    end)
    rg:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "LeftButton" or (api and api.IsMaximized and api.IsMaximized()) then return end
        local left, top = f:GetLeft(), f:GetTop()
        local uiTop = UIParent:GetTop()
        if left and top and uiTop and api and api.SaveWindowPos then
            api.SaveWindowPos("TOPLEFT", left, top - uiTop)
        end
        local ui = UIParent:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        self.drag = { x = cx / ui, y = cy / ui, w = f:GetWidth(), h = f:GetHeight() }
        self:SetScript("OnUpdate", function(me)
            local st = me.drag
            if not st then return end
            local x, y = GetCursorPosition()
            x, y = x / ui, y / ui
            local dx, dy = x - st.x, st.y - y
            local nh = math.abs(dx) > math.abs(dy) and (st.h + dx * 1116 / 2000) or (st.h + dy)
            if math.abs(nh - f:GetHeight()) > 2 and api and api.SetWindowHeight then
                api.SetWindowHeight(nh)
            end
        end)
    end)
    rg:SetScript("OnMouseUp", function(self)
        self.drag = nil
        self:SetScript("OnUpdate", nil)
    end)
    rg:SetScript("OnHide", function(self)
        self.drag = nil
        self:SetScript("OnUpdate", nil)
    end)
    U.resizeGrip = rg

    -- faixa de cima: arrasta a janela; dois cliques alternam janela/tela cheia
    local drag = CreateFrame("Frame", nil, fr)
    drag:SetPoint("TOPLEFT"); drag:SetPoint("TOPRIGHT")
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() api.StartMoving() end)
    drag:SetScript("OnDragStop", function() api.StopMoving() end)
    drag:SetScript("OnMouseUp", function(_, b)
        local now = GetTime()
        if b == "LeftButton" and U.lastBarClick and now - U.lastBarClick < 0.35 then
            api.SetMaximized(not api.IsMaximized())
            U.lastBarClick = nil
        else
            U.lastBarClick = now
        end
    end)
    U.drag = drag

    -- nome do lugar bordado no estandarte; clique sobe um nível (zona -> continente -> Azeroth)
    local tb = CreateFrame("Button", nil, fr)
    tb:SetFrameLevel(fr:GetFrameLevel() + 4)
    local title = tb:CreateFontString(nil, "OVERLAY")
    title:SetPoint("CENTER")
    title:SetShadowColor(0, 0, 0, 0.85)
    U.title, U.titleBtn = title, tb
    local lv = tb:CreateFontString(nil, "OVERLAY")       -- faixa de nível embaixo do nome
    lv:SetShadowColor(0, 0, 0, 0.85)
    U.titleLv = lv
    local function Color(hover)
        if hover and U.parentMap then title:SetTextColor(1, 0.95, 0.82) else title:SetTextColor(0.93, 0.87, 0.73) end
    end
    Color(false)
    tb:SetScript("OnClick", function() if U.parentMap then api.ShowMap(U.parentMap) end end)
    tb:SetScript("OnEnter", function(self)
        Color(true)
        local chain = U.chain
        if not chain or #chain == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local names = {}
        for i, item in ipairs(chain) do names[i] = item.name or "" end
        GameTooltip:SetText(table.concat(names, "  •  "), 0.95, 0.9, 0.78)
        local last = chain[#chain]
        local lo, hi
        if last and last.mapID then lo, hi = M.MapLevels(last.mapID) end
        if lo then GameTooltip:AddLine(Azaath.L("Nível ", "Level ") .. (lo == hi and lo or (lo .. " - " .. hi)), 0.85, 0.71, 0.42) end
        if U.parentMap then GameTooltip:AddLine(Azaath.L("Clique para voltar a ", "Click to return to ") .. (chain[#chain - 1].name or ""), 0.7, 0.72, 0.72) end
        GameTooltip:Show()
    end)
    tb:SetScript("OnLeave", function() Color(false); GameTooltip:Hide() end)
    U.titleText = "AZEROTH"
end

function M:SetBreadcrumb(chain)
    if not U.title then return end
    U.chain = chain or {}
    local last = U.chain[#U.chain]
    U.titleText = Upper(last and last.name or "")
    local parent = U.chain[#U.chain - 1]
    U.parentMap = parent and parent.mapID or nil
    -- só zonas (e abaixo): continentes e Azeroth ficam sem faixa
    local lo, hi
    local info = last and last.mapID and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(last.mapID)
    local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    if info and info.mapType and info.mapType >= ZONE then lo, hi = M.MapLevels(last.mapID) end
    if lo then
        U.titleLvText = Azaath.L("NÍVEL ", "LEVEL ") .. (lo == hi and lo or (lo .. " - " .. hi))
        U.titleLvColor = M.LevelColor(lo, hi)
    else
        U.titleLvText, U.titleLvColor = nil, nil
    end
    if U.blizzNav then
        local nav = U.blizzNav
        local cont = U.chain[2]
        local zone = U.chain[3]
        nav.contID = cont and cont.mapID or nil
        nav.zoneID = zone and zone.mapID or nil
        nav.bCont.fs:SetText(cont and cont.name or Azaath.L("Continente", "Continent"))
        nav.bCont:SetWidth(max(120, min(190, (nav.bCont.fs:GetStringWidth() or 80) + 32)))
        if cont then
            nav.bZone:Show()
            nav.bZone.fs:SetText(zone and zone.name or Azaath.L("Todas as zonas", "All zones"))
            nav.bZone:SetWidth(max(130, min(220, (nav.bZone.fs:GetStringWidth() or 90) + 32)))
        else
            nav.bZone:Hide()
        end
        if lo then
            local c = U.titleLvColor
            nav.lvTxt:SetText(Azaath.L("Nível ", "Level ") .. (lo == hi and lo or (lo .. " - " .. hi)))
            if c then nav.lvTxt:SetTextColor(c[1], c[2], c[3]) end
            nav.lvTxt:Show()
        else
            nav.lvTxt:Hide()
        end
        if U.blizzDrop then U.blizzDrop:Hide() end
    end
    TitleFit()
end

-- a barra de status saiu (arte): o lugar sob o cursor fica guardado para quem quiser usar
function M:SetHover(text, cx, cy)
    U.hoverText = text
    U.hoverCoords = cx and cy and string.format("%.1f, %.1f", cx, cy) or nil
end

---------------------------------------------------------------------------
-- Menus: Filtros (lugares + o que era a barra de status), Coleta e Configurações
---------------------------------------------------------------------------
local function UnexploredState()
    local db = DB()
    if db.revealAll then return Azaath.L("Coloridas", "Colored") end
    return db.showUnexplored and Azaath.L("Escuras", "Darkened") or Azaath.L("Ocultas", "Hidden")
end

local function CheckRow(panel, i)
    local r = panel.rows[i]
    if not r then
        r = CreateFrame("Button", nil, panel)
        r:SetHeight(22)
        r.box = Tex(r, "Box", 16, 16)
        r.box:SetPoint("LEFT", 0, 0)
        r.mark = Tex(r, "CheckCyan", 16, 16, "OVERLAY")
        r.mark:SetPoint("CENTER", r.box)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(15, 15)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.fs = r:CreateFontString(nil, "OVERLAY"); Font(r.fs, 14)
        local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(CYAN[1], CYAN[2], CYAN[3], 0.08)
        panel.rows[i] = r
    end
    r:Show()
    return r
end

-- items: { label, get, set, icon?, gap?, cycle? (get devolve o texto) }
local function FillMenu(panel, title, items)
    for _, r in ipairs(panel.rows) do r:Hide() end
    panel.title:SetText(Upper(title))
    local n, line, col = 0, 0, 0
    local perCol = 16
    for _, it in ipairs(items) do
        if it.gap then
            line = line + 0.45
        else
            if line >= perCol then col, line = col + 1, 0 end
            n = n + 1
            local r = CheckRow(panel, n)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", panel, "TOPLEFT", 16 + col * 210, -48 - line * 24)
            r:SetWidth(196)
            r.fs:ClearAllPoints()
            if it.action then
                r.box:Hide(); r.mark:Hide(); r.icon:Hide()
                r.fs:SetPoint("LEFT", 0, 0)
                r.fs:SetText("|cff5edee6" .. it.label .. "|r")
            elseif it.cycle then
                r.box:Hide(); r.mark:Hide(); r.icon:Hide()
                r.fs:SetPoint("LEFT", 0, 0)
                r.fs:SetText(it.label .. ": |cffd9b46a" .. it.get() .. "|r")
            else
                r.box:Show()
                r.mark:SetShown(it.get() and true or false)
                if it.icon then
                    r.icon:SetTexture(it.icon); r.icon:Show()
                    r.icon:ClearAllPoints(); r.icon:SetPoint("LEFT", r.box, "RIGHT", 6, 0)
                    r.fs:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
                else
                    r.icon:Hide()
                    r.fs:SetPoint("LEFT", r.box, "RIGHT", 8, 0)
                end
                r.fs:SetText(it.label)
            end
            r.fs:SetTextColor(0.86, 0.86, 0.84)
            r:SetScript("OnClick", function()
                if it.action then it.set()
                elseif it.cycle then it.set()
                else it.set(not it.get()) end
                FillMenu(panel, title, items)
                api.Redraw()
            end)
            line = line + 1
        end
    end
    local cols = col + 1
    panel:SetSize(32 + cols * 210 - 14, 62 + (cols > 1 and perCol or line) * 24)
end

local function MenuItems(which)
    local db = DB()
    if which == "filters" then
        return {
            { label = Azaath.L("Mestres de voo", "Flight Masters"), get = function() return db.poiTaxi ~= false end, set = function(on) db.poiTaxi = on end },
            { label = Azaath.L("Masmorras e raides", "Dungeons & Raids"), get = function() return db.poiDungeons ~= false end, set = function(on) db.poiDungeons = on end },
            { label = Azaath.L("Missões", "Quests"), get = function() return db.poiQuests ~= false end, set = function(on) db.poiQuests = on end },
            { label = Azaath.L("Pins de quest", "Quest pins"), get = function() return db.blizzQuestPins and true or false end, set = function(on) db.blizzQuestPins = on end },
            { label = Azaath.L("Áreas das missões", "Quest areas"), get = function() return db.questAreas ~= false end, set = function(on) db.questAreas = on end },
            { label = Azaath.L("Caminho mágico", "Magic Path"),
              get = function()
                  local qn = Azaath:GetModule("QuestNav")
                  return not (qn and qn.db and qn.db.magicPath == false)
              end,
              set = function(on)
                  local qn = Azaath:GetModule("QuestNav")
                  if qn and qn.SetMagicPathEnabled then qn:SetMagicPathEnabled(on) end
              end },
            { label = Azaath.L("Estilo da rota", "Route style"), cycle = true,
              get = function()
                  local qn = Azaath:GetModule("QuestNav")
                  local st = qn and qn.db and qn.db.routeStyle or "balanced"
                  return st == "roads" and Azaath.L("Estradas", "Roads") or st == "fastest" and Azaath.L("Mais curta", "Fastest") or Azaath.L("Equilibrada", "Balanced")
              end,
              set = function()
                  local qn = Azaath:GetModule("QuestNav")
                  if not (qn and qn.SetRouteStyle) then return end
                  local st = qn.db and qn.db.routeStyle or "balanced"
                  qn:SetRouteStyle(st == "balanced" and "roads" or st == "roads" and "fastest" or "balanced")
              end },
            { label = Azaath.L("Usar voos na rota", "Use flights in route"),
              get = function()
                  local qn = Azaath:GetModule("QuestNav")
                  return not (qn and qn.db and qn.db.useTaxi == false)
              end,
              set = function(on)
                  local qn = Azaath:GetModule("QuestNav")
                  if qn and qn.db then qn.db.useTaxi = on; if qn.SetRouteStyle then qn:SetRouteStyle(qn.db.routeStyle) end end
              end },
            { label = Azaath.L("Evitar trecho à frente", "Avoid segment ahead"), action = true,
              set = function()
                  local qn = Azaath:GetModule("QuestNav")
                  if qn and qn.AvoidAhead then qn:AvoidAhead() end
              end },
            { label = Azaath.L("Limpar trechos evitados", "Clear avoided spots"), action = true,
              set = function()
                  local qn = Azaath:GetModule("QuestNav")
                  if qn and qn.ClearAvoidSpots then qn:ClearAvoidSpots() end
              end },
            { label = Azaath.L("Grupo", "Group"), get = function() return db.poiGroup ~= false end, set = function(on) db.poiGroup = on end },
            { label = Azaath.L("Raros", "Rares"), get = function() return db.poiRares ~= false end, set = function(on) db.poiRares = on end },
            { label = Azaath.L("Aviso de raros", "Rare alerts"), get = function() return db.rareAlert ~= false end, set = function(on) db.rareAlert = on end },
            { label = Azaath.L("Mostrar raros escondidos", "Show hidden rares"), get = function()
                local h = db.rares and db.rares.hide
                return not (h and next(h))
            end, set = function() if db.rares then db.rares.hide = {} end end },
            { gap = true },
            { label = Azaath.L("Nomes", "Names"), get = function() return db.showNames ~= false end, set = function(on) db.showNames = on; api.Labels() end },
            { label = Azaath.L("Terreno", "Terrain"), get = function() return db.terrain and true or false end,
              set = function(on) db.terrain = on; api.ShowMap(api.PlayerMap() or api.WORLD) end },
            { label = Azaath.L("Inexploradas", "Unexplored"), cycle = true, get = UnexploredState, set = function()
                if db.revealAll then db.showUnexplored, db.revealAll = true, false
                elseif db.showUnexplored then db.showUnexplored, db.revealAll = false, false
                else db.showUnexplored, db.revealAll = true, true end
            end },
        }, Azaath.L("Filtros do mapa", "Map Filters")
    elseif which == "gather" then
        local G = Azaath:GetModule("MapGather")
        local items = {
            { label = Azaath.L("Ervas", "Herbs"), get = function() return db.gatherHerb ~= false end, set = function(on) db.gatherHerb = on end },
            { label = Azaath.L("Minérios", "Ore"), get = function() return db.gatherOre ~= false end, set = function(on) db.gatherOre = on end },
            { label = Azaath.L("Só o que sei colher", "Only gatherable skills"), get = function() return db.gatherOnlyKnown and true end, set = function(on) db.gatherOnlyKnown = on end },
            { label = Azaath.L("Usar dados do GatherLite", "Use GatherLite data"), get = function() return db.gatherLite ~= false end,
              set = function(on) db.gatherLite = on; if G then G:Invalidate() end end },
            { gap = true },
        }
        if G then
            for _, t in ipairs(G:Types()) do
                items[#items + 1] = { label = t.name, icon = t.icon,
                    get = function() return not db.gatherHide[t.name] end,
                    set = function(on) db.gatherHide[t.name] = (not on) or nil end }
            end
        end
        return items, Azaath.L("Coleta", "Gathering")
    else
        return {
            -- interiores: automático = subterrâneos (cidades, cavernas, minas) + a construção onde você está
            { label = Azaath.L("Interiores", "Interiors"), cycle = true,
              get = function()
                  local m = db.interiors or "auto"
                  return m == "all" and Azaath.L("Todos", "All") or m == "off" and Azaath.L("Nenhum", "None") or Azaath.L("Automático", "Auto")
              end,
              set = function()
                  local m = db.interiors or "auto"
                  db.interiors = m == "auto" and "all" or m == "all" and "off" or "auto"
              end },
            { label = Azaath.L("Rota entre as missões", "Multi-quest route"), get = function() return db.multiRoute ~= false end, set = function(on) db.multiRoute = on end },
            { label = Azaath.L("Lembrar último zoom", "Remember last zoom"), get = function() return db.rememberZoom ~= false end, set = function(on) db.rememberZoom = on end },
        }, Azaath.L("Configurações do mapa", "Map Settings")
    end
end

-- qual botão está ativo: "quests", "loremaster", "gather", "filters", "settings" ou nil
function M:SetActive(key)
    local wasOpen = SideOpen()
    U.active = key
    if key == "quests" or key == "loremaster" or key == nil then
        DB().sidePanel = key or false
    end
    for k, b in pairs(U.btnByKey or {}) do b.glow:SetShown(k == key) end
    local Q = Azaath:GetModule("MapQuests")
    if Q and Q.SetShown then Q:SetShown(key == "quests") end
    local LM = Azaath:GetModule("MapLoremaster")
    if LM and LM.SetShown then LM:SetShown(key == "loremaster") end
    local menu = U.menu
    if key == "gather" or key == "filters" or key == "settings" then
        local items, title = MenuItems(key)
        menu.key = key
        FillMenu(menu, title, items)
        M.PanelAnchor(menu)
        menu:Show()
    else
        menu:Hide()
    end
    if U.dockBtn and U.dockBtn.ico then
        if SideOpen() then
            U.dockBtn.ico:SetTexCoord(0, 1, 0, 1)
        else
            U.dockBtn.ico:SetTexCoord(1, 0, 0, 1)
        end
    end
    if SideOpen() ~= wasOpen and U.f and U.f:IsShown() then
        if api and api.ApplyWindowMode and not (api.IsMaximized and api.IsMaximized()) then
            api.ApplyWindowMode()
        elseif U.Layout then
            U.Layout()
        end
    end
end

-- menus compactos (Coleta, Filtros, Config): abrem à esquerda do estandarte da direita
function M.PanelAnchor(p)
    p:ClearAllPoints()
    local s = p:GetScale() or 1
    local st = GetStyle()
    if st == "blizzard" then
        p:SetPoint("TOPLEFT", U.v, "TOPLEFT", 48 / s, -10 / s)
    elseif st == "elegancy" then
        p:SetPoint("TOPRIGHT", U.v, "TOPRIGHT", -6 / s, -6 / s)
    elseif U.flagEdge then
        p:SetPoint("TOPRIGHT", U.flagEdge, "TOPLEFT", -4 / s, -10 / s)
    else
        p:SetPoint("TOPRIGHT", U.P.ExpFlag, "TOPLEFT", 0, -10 / s)
    end
end

---------------------------------------------------------------------------
-- Botões (só o ícone): menu no pano do estandarte da esquerda; janela no canto de cima à direita
---------------------------------------------------------------------------
local BLIZZ_TOOL_ICONS = {
    filters  = "Interface\\Icons\\INV_Misc_Spyglass_03",
    gather   = "Interface\\Icons\\Trade_Herbalism",
    loremaster = "Interface\\Icons\\INV_Misc_Book_08",
    settings = "Interface\\Icons\\INV_Misc_Gear_01",
    center   = "Interface\\Icons\\Ability_Spy",
}

local function BuildButtons(f)
    local st = GetStyle()
    local function Toggle(key) M:SetActive(U.active == key and nil or key) end
    local list = {
        { key = "quests", icon = "ExpBtnQuests", tip = function() return Azaath.L("Missões ativas", "Active Quests") end },
        { key = "loremaster", icon = "ExpBtnLore", tip = function() return Azaath.L("Loremaster da zona (todas as missões)", "Zone Loremaster (all quests)") end },
        { key = "gather", icon = "ExpBtnGather", tip = function() return Azaath.L("Coleta: ervas e minérios", "Gathering: herbs & ore") end },
        { key = "filters", icon = "ExpBtnFilter", tip = function() return Azaath.L("Filtros do mapa", "Map Filters") end },
        { key = "settings", icon = "ExpBtnSettings", tip = function() return Azaath.L("Configurações do mapa", "Map Settings") end },
        { key = "center", icon = "ExpBtnCenter", tip = function() return Azaath.L("Centralizar em mim", "Center on me") end, click = function() api.FocusPlayer() end },
        { win = true, icon = "ExpWinMax", tip = function() return api.IsMaximized() and Azaath.L("Janela", "Windowed") or Azaath.L("Tela cheia", "Fullscreen") end,
          click = function() api.SetMaximized(not api.IsMaximized()) end },
        { win = true, icon = "ExpWinClose", tip = function() return Azaath.L("Fechar", "Close") end, click = function() api.Close() end },
    }
    U.buttons, U.btnByKey = {}, {}
    for i, it in ipairs(list) do
        local b = CreateFrame("Button", nil, U.fr)
        b:SetFrameLevel(U.fr:GetFrameLevel() + 6)
        b.win = it.win
        b.key = it.key
        b.iconName = it.icon

        if st == "blizzard" and it.win then
            if it.icon == "ExpWinClose" then
                b:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
                b:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
                b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
                b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:Hide()
            else
                b:SetNormalTexture("Interface\\Buttons\\UI-Panel-BiggerButton-Up")
                b:SetPushedTexture("Interface\\Buttons\\UI-Panel-BiggerButton-Down")
                b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
                b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:Hide()
            end
            b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:Hide()
            b.glow = b:CreateTexture(nil, "OVERLAY"); b.glow:Hide()
        elseif st == "blizzard" and not it.win then
            b.icon = b:CreateTexture(nil, "ARTWORK")
            local icoPath = BLIZZ_TOOL_ICONS[it.key] or (TEX .. it.icon)
            if _G.SetPortraitToTexture then
                pcall(_G.SetPortraitToTexture, b.icon, icoPath)
            else
                b.icon:SetTexture(icoPath)
                b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            b.icon:SetPoint("TOPLEFT", 3, -3)
            b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
            if b.CreateMaskTexture and b.icon.AddMaskTexture then
                local msk = b:CreateMaskTexture()
                msk:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
                msk:SetAllPoints(b.icon)
                b.icon:AddMaskTexture(msk)
            end
            local ring = b:CreateTexture(nil, "OVERLAY")
            ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
            ring:SetTexCoord(0, 0.5625, 0, 0.5625)
            ring:SetPoint("TOPLEFT", -4, 4)
            ring:SetPoint("BOTTOMRIGHT", 4, -4)
            b.blizzRing = ring

            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
            b.hl:SetBlendMode("ADD")
            b.hl:SetAllPoints(b)

            b.glow = b:CreateTexture(nil, "OVERLAY", nil, 2)
            b.glow:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
            b.glow:SetAllPoints(b)
            b.glow:SetBlendMode("ADD")
            b.glow:SetVertexColor(1, 0.82, 0.25)
            b.glow:Hide()
        else
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetTexture(TEX .. it.icon)
            b.icon:SetAllPoints()
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetTexture(TEX .. it.icon)
            b.hl:SetAllPoints()
            b.hl:SetBlendMode("ADD")
            b.hl:SetAlpha(0.35)
            -- ativo: o próprio ícone somado em azul azaath, respirando
            b.glow = b:CreateTexture(nil, "OVERLAY")
            b.glow:SetTexture(TEX .. it.icon)
            b.glow:SetAllPoints()
            b.glow:SetBlendMode("ADD")
            b.glow:SetVertexColor(CYAN[1], CYAN[2], CYAN[3])
            b.glow:Hide()
        end

        b:SetScript("OnClick", it.click or function() Toggle(it.key) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, it.win and "ANCHOR_BOTTOMLEFT" or (st == "blizzard" and "ANCHOR_RIGHT" or "ANCHOR_LEFT"))
            GameTooltip:SetText(type(it.tip) == "function" and it.tip() or it.tip)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnMouseDown", function(self) if self.icon then self.icon:SetAlpha(0.8) end end)
        b:SetScript("OnMouseUp", function(self) if self.icon then self.icon:SetAlpha(1) end end)
        U.buttons[i] = b
        if it.key and it.key ~= "center" then U.btnByKey[it.key] = b end
        if it.icon == "ExpWinMax" then U.maxBtn = b end
    end

    -- o painel dos menus (abre ao lado do estandarte ou dos botões circulares)
    local menu = CreateFrame("Frame", nil, f)
    menu:SetFrameLevel(f:GetFrameLevel() + 32)
    menu:EnableMouse(true)
    M.PanelBox(menu)
    local gem = Tex(menu, "PanelGem", 20, 12, "OVERLAY")
    gem:SetPoint("CENTER", menu, "TOP", 0, 0)
    if st ~= "azaath" then gem:Hide() end
    menu.title = menu:CreateFontString(nil, "OVERLAY"); Font(menu.title, 16)
    menu.title:SetPoint("TOPLEFT", 16, -14)
    if st == "blizzard" then
        menu.title:SetTextColor(1.0, 0.82, 0.0)
    else
        menu.title:SetTextColor(st == "elegancy" and 1 or 0.88, st == "elegancy" and 1 or 0.9, st == "elegancy" and 1 or 0.9)
    end
    local rule = Tex(menu, "Rule", nil, 10, "OVERLAY")
    if st == "elegancy" or st == "blizzard" then
        rule:SetTexture(Azaath.media and Azaath.media.blank or "Interface\\Buttons\\WHITE8X8")
        rule:SetHeight(1)
        if st == "blizzard" then
            rule:SetVertexColor(0.45, 0.36, 0.22, 0.85)
        else
            rule:SetVertexColor(0.22, 0.22, 0.26, 0.90)
        end
        rule:SetBlendMode("BLEND")
    else
        rule:SetBlendMode("ADD")
    end
    rule:SetPoint("TOPLEFT", 10, -36); rule:SetPoint("TOPRIGHT", -10, -36)
    menu.rows = {}
    M.PanelClose(menu)
    menu:Hide()
    U.menu = menu
end

---------------------------------------------------------------------------
-- Disposição: tudo em função da largura da janela
---------------------------------------------------------------------------
local function Layout()
    local f, v, P = U.f, U.v, U.P
    local w = f:GetWidth()
    if not w or w < 200 then return end
    local sideW = M:GetSideWidth(f:GetHeight())
    local maxed = api and api.IsMaximized and api.IsMaximized()
    if U.resizeGrip then U.resizeGrip:SetShown(not maxed) end
    local st = GetStyle()
    local k = maxed and (w / ART_W) or ((w - sideW) / ART_W)
    U.k = k
    local rightPad = sideW > 0 and (sideW + SIDE_GAP) or 0

    if st == "blizzard" then
        for _, t in pairs(P) do t:Hide() end
        if U.elegHeader then U.elegHeader:Hide() end
        if U.blizzBg then U.blizzBg:Show() end
        if U.blizzPortraitFrame then U.blizzPortraitFrame:Show() end
        if U.blizzMaxMin then
            if U.blizzMaxMin.MaximizeButton then U.blizzMaxMin.MaximizeButton:SetShown(not maxed) end
            if U.blizzMaxMin.MinimizeButton then U.blizzMaxMin.MinimizeButton:SetShown(maxed) end
        end
        if U.blizzNav then
            U.blizzNav:ClearAllPoints()
            U.blizzNav:SetPoint("TOPLEFT", f, "TOPLEFT", 58, -25)
            U.blizzNav:SetPoint("TOPRIGHT", f, "TOPRIGHT", -(6 + rightPad), -25)
            U.blizzNav:Show()
        end
        if U.dockBtn and U.dockBtn.ico then U.dockBtn.ico:SetVertexColor(1.0, 0.82, 0.15) end
        if U.zoomIn and U.zoomIn.ico then U.zoomIn.ico:SetVertexColor(1.0, 0.82, 0.15) end
        if U.zoomOut and U.zoomOut.ico then U.zoomOut.ico:SetVertexColor(1.0, 0.82, 0.15) end

        v:ClearAllPoints()
        v:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -55)
        v:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(6 + rightPad), 6)
        U.drag:SetHeight(24)

        if U.sideDock then
            if sideW > 0 then
                U.sideDock:ClearAllPoints()
                U.sideDock:SetPoint("TOPLEFT", f, "TOPRIGHT", -(sideW + 6), -25)
                U.sideDock:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
                U.sideDock:Show()
            else
                U.sideDock:Hide()
            end
        end

        if U.dockBtn then
            U.dockBtn:ClearAllPoints()
            U.dockBtn:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -10, 10)
        end
        if U.zoomBox then U.zoomBox:Hide() end

        TitleFit()

        local yTool = -10
        for _, b in ipairs(U.buttons) do
            b:ClearAllPoints()
            if b.win then
                if U.blizzPortraitFrame then
                    b:Hide()
                else
                    b:Show()
                    b:SetSize(22, 22)
                    b:SetPoint("RIGHT", f, "TOPRIGHT", b.iconName == "ExpWinClose" and -5 or -29, -14)
                    if b == U.maxBtn then
                        b:SetNormalTexture(maxed and "Interface\\Buttons\\UI-Panel-SmallerButton-Up" or "Interface\\Buttons\\UI-Panel-BiggerButton-Up")
                        b:SetPushedTexture(maxed and "Interface\\Buttons\\UI-Panel-SmallerButton-Down" or "Interface\\Buttons\\UI-Panel-BiggerButton-Down")
                    end
                end
            elseif b.key == "quests" or b.key == "center" then
                b:Hide()
            else
                b:Show()
                b:SetSize(26, 26)
                b:SetPoint("TOPLEFT", v, "TOPLEFT", 10, yTool)
                yTool = yTool - 32
            end
        end
        return
    end

    if U.blizzBg then U.blizzBg:Hide() end
    if U.blizzPortraitFrame then U.blizzPortraitFrame:Hide() end
    if U.blizzNav then U.blizzNav:Hide() end
    if U.blizzDrop then U.blizzDrop:Hide() end

    if st == "elegancy" then
        for _, t in pairs(P) do t:Hide() end
        if U.elegHeader then U.elegHeader:Show() end
        if U.dockBtn and U.dockBtn.ico then U.dockBtn.ico:SetVertexColor(0.92, 0.92, 0.96) end
        if U.zoomIn and U.zoomIn.ico then U.zoomIn.ico:SetVertexColor(0.92, 0.92, 0.96) end
        if U.zoomOut and U.zoomOut.ico then U.zoomOut.ico:SetVertexColor(0.92, 0.92, 0.96) end

        v:ClearAllPoints()
        v:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -38)
        v:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(6 + rightPad), 6)
        U.drag:SetHeight(34)

        if U.sideDock then
            if sideW > 0 then
                U.sideDock:ClearAllPoints()
                U.sideDock:SetPoint("TOPLEFT", v, "TOPRIGHT", SIDE_GAP, 0)
                U.sideDock:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 6)
                U.sideDock:Show()
            else
                U.sideDock:Hide()
            end
        end

        if U.dockBtn then
            U.dockBtn:ClearAllPoints()
            U.dockBtn:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -10, 10)
        end
        if U.zoomBox then U.zoomBox:Hide() end

        U.titleBtn:ClearAllPoints()
        U.titleBtn:SetPoint("LEFT", f, "TOPLEFT", 10, -17)
        TitleFit()

        if U.maxBtn then
            local ico = TEX .. (maxed and "ExpWinRestore" or "ExpWinMax")
            U.maxBtn.icon:SetTexture(ico); U.maxBtn.hl:SetTexture(ico); U.maxBtn.glow:SetTexture(ico)
        end
        local tools, wins = {}, {}
        for _, b in ipairs(U.buttons) do
            if b.win then wins[#wins + 1] = b else tools[#tools + 1] = b end
        end
        local xCursor = -8
        for idx = #wins, 1, -1 do
            local b = wins[idx]
            b:ClearAllPoints()
            b:SetSize(24, 24)
            b:SetPoint("RIGHT", f, "TOPRIGHT", xCursor, -17)
            xCursor = xCursor - 28
        end
        xCursor = xCursor - 6
        for idx = #tools, 1, -1 do
            local b = tools[idx]
            b:ClearAllPoints()
            b:SetSize(24, 24)
            b:SetPoint("RIGHT", f, "TOPRIGHT", xCursor, -17)
            xCursor = xCursor - 28
        end
        return
    end
    for _, t in pairs(P) do t:Show() end
    if U.elegHeader then U.elegHeader:Hide() end
    local function Size(t, pw, ph) t:SetSize(pw * k, ph * k) end
    for _, t in pairs(P) do t:ClearAllPoints() end

    local mapW = max(200, w - PAPER_L * k - PAPER_R * k - rightPad)
    local mapCenterX = PAPER_L * k + mapW / 2

    P.ExpTopL:SetPoint("TOPLEFT"); Size(P.ExpTopL, 340, 180)
    P.ExpTopR:SetPoint("TOPRIGHT"); Size(P.ExpTopR, 340, 180)
    P.ExpBanner:SetPoint("TOP", f, "TOPLEFT", mapCenterX, 0); Size(P.ExpBanner, 880, 180)
    P.ExpTopMidL:SetPoint("TOPLEFT", P.ExpTopL, "TOPRIGHT"); P.ExpTopMidL:SetPoint("BOTTOMRIGHT", P.ExpBanner, "BOTTOMLEFT")
    P.ExpTopMidR:SetPoint("TOPLEFT", P.ExpBanner, "TOPRIGHT"); P.ExpTopMidR:SetPoint("BOTTOMRIGHT", P.ExpTopR, "BOTTOMLEFT")
    P.ExpBotL:SetPoint("BOTTOMLEFT"); Size(P.ExpBotL, 340, 186)
    P.ExpBotR:SetPoint("BOTTOMRIGHT"); Size(P.ExpBotR, 340, 186)
    P.ExpBotMid:SetPoint("TOPLEFT", P.ExpBotL, "TOPRIGHT"); P.ExpBotMid:SetPoint("BOTTOMRIGHT", P.ExpBotR, "BOTTOMLEFT")
    P.ExpLeft:SetPoint("TOPLEFT", P.ExpTopL, "BOTTOMLEFT"); P.ExpLeft:SetPoint("BOTTOMLEFT", P.ExpBotL, "TOPLEFT")
    P.ExpLeft:SetWidth(150 * k)
    P.ExpRight:SetPoint("TOPRIGHT", P.ExpTopR, "BOTTOMRIGHT"); P.ExpRight:SetPoint("BOTTOMRIGHT", P.ExpBotR, "TOPRIGHT")
    P.ExpRight:SetWidth(150 * k)

    v:ClearAllPoints()
    v:SetPoint("TOPLEFT", f, "TOPLEFT", PAPER_L * k, -PAPER_T * k)
    v:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(PAPER_R * k + rightPad), PAPER_B * k)
    U.drag:SetHeight(PAPER_T * k)

    if U.sideDock then
        if sideW > 0 then
            U.sideDock:ClearAllPoints()
            U.sideDock:SetPoint("TOPLEFT", v, "TOPRIGHT", SIDE_GAP, 0)
            U.sideDock:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAPER_R * k, PAPER_B * k)
            U.sideDock:Show()
        else
            U.sideDock:Hide()
        end
    end

    if U.dockBtn then
        U.dockBtn:ClearAllPoints()
        U.dockBtn:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", -10, 10)
    end
    if U.zoomBox and U.dockBtn then
        U.zoomBox:ClearAllPoints()
        U.zoomBox:SetPoint("BOTTOM", U.dockBtn, "TOP", 0, 6)
    end

    -- estandarte do menu à direita do mapa (acompanha a borda direita de v)
    P.ExpFlag:SetPoint("TOPRIGHT", v, "TOPRIGHT", -6 * k, -15 * k); Size(P.ExpFlag, 260, 580)
    if not U.flagEdge then U.flagEdge = U.fr:CreateTexture(nil, "BACKGROUND"); U.flagEdge:SetSize(1, 1) end
    U.flagEdge:ClearAllPoints()
    U.flagEdge:SetPoint("TOPRIGHT", P.ExpFlag, "TOPRIGHT", -232 * k, 0)

    U.titleBtn:ClearAllPoints()
    U.titleBtn:SetPoint("CENTER", f, "TOPLEFT", mapCenterX, -TITLE_Y * k)
    TitleFit()

    -- tela cheia: cantos para fora; já maximizado: cantos para dentro (voltar à janela)
    if U.maxBtn then
        local ico = TEX .. (maxed and "ExpWinRestore" or "ExpWinMax")
        U.maxBtn.icon:SetTexture(ico); U.maxBtn.hl:SetTexture(ico); U.maxBtn.glow:SetTexture(ico)
    end
    local m, winIdx = 0, 0
    for _, b in ipairs(U.buttons) do
        b:ClearAllPoints()
        if b.win then
            -- tela cheia e fechar, da direita para a esquerda a partir da borda direita
            b:SetSize(WIN_SIZE * k, WIN_SIZE * k)
            b:SetPoint("CENTER", f, "TOPRIGHT", -(WIN_RIGHT + (1 - winIdx) * WIN_STEP) * k, -WIN_Y * k)
            winIdx = winIdx + 1
        else
            b:SetSize(MENU_SIZE * k, MENU_SIZE * k)
            b:SetPoint("CENTER", P.ExpFlag, "TOPRIGHT", -118 * k, -(118 + m * MENU_STEP) * k)
            m = m + 1
        end
    end
end
U.Layout = Layout

-- o botão ativo respira em azul azaath e os botões de zoom refletem os limites atuais
local function Effects()
    if U.active then
        local b = U.btnByKey and U.btnByKey[U.active]
        if b then b.glow:SetAlpha(0.35 + 0.35 * (0.5 + 0.5 * sin(GetTime() * 2.2))) end
    end
    if U.zoomIn and U.zoomOut and api and api.S then
        local s = api.S
        local canIn = (s.zoom or 1) < (s.maxZoom or 8) - 1e-4
        local canOut = (s.zoom or 1) > (s.zmin or 1) + 1e-4 or s.mode == "art"
        if U.zoomIn._canZoom ~= canIn then
            U.zoomIn._canZoom = canIn
            U.zoomIn.ico:SetAlpha(canIn and 1 or 0.28)
        end
        if U.zoomOut._canZoom ~= canOut then
            U.zoomOut._canZoom = canOut
            U.zoomOut.ico:SetAlpha(canOut and 1 or 0.28)
        end
    end
end

---------------------------------------------------------------------------
function M:Build(f, v, mapApi)
    api = mapApi
    U.f, U.v = f, v
    local saved = DB().sidePanel
    if saved == nil then saved = "quests" end
    U.active = saved or nil
    BuildFrame(f)
    BuildButtons(f)
    f:HookScript("OnSizeChanged", Layout)
    Layout()
    U.fx = CreateFrame("Frame", nil, f)
    U.fx:SetScript("OnUpdate", Effects)
    f:HookScript("OnShow", function()
        local sp = DB().sidePanel
        if sp == nil then sp = "quests" end
        M:SetActive(sp or nil)
        Layout()
    end)
    Azaath:RegisterRelocalize(function()
        if U.blizzTitleTxt then U.blizzTitleTxt:SetText(Azaath.L("Mapa e Registro de Missões", "Map & Quest Log")) end
        if U.blizzNav and U.blizzNav.bWorld and U.blizzNav.bWorld.fs then U.blizzNav.bWorld.fs:SetText(Azaath.L("Mundo", "World")) end
        if U.chain then M:SetBreadcrumb(U.chain) end
        if U.active and (U.active == "filters" or U.active == "gather" or U.active == "settings") and U.menu and U.menu:IsShown() then
            local items, title = MenuItems(U.active)
            FillMenu(U.menu, title, items)
        end
    end)
end

function M:OnWindowMode()
    Layout()
end
