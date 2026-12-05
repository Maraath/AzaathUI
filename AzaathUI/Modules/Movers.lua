--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Movers.lua
    Sistema de Movers Universais, Snap e Contextos de Layout (F4):
      * Categorias para filtrar o Modo de Edição (HUD, Barras, Unidades, Mundo, Janelas)
      * Contextos de layout (Auto, Solo, Grupo, Raide, PvP) com overrides por contexto
      * Cálculo de quadrante de tela (estilo Elegancy)
      * Snap magnético entre elementos e centro da tela com linhas-guia de 1px
------------------------------------------------------------------------------]]

local _, Azaath = ...

local _G = _G
local pairs, ipairs, tonumber, tostring = pairs, ipairs, tonumber, tostring
local floor, abs, format = math.floor, math.abs, string.format
local InCombatLockdown = InCombatLockdown
local IsInRaid, IsInGroup, IsInInstance = IsInRaid, IsInGroup, IsInInstance

local SNAP_DIST = 5

local Movers = {
    CATEGORIES = { "all", "hud", "bars", "units", "world", "windows" },
    CONTEXTS   = { "auto", "solo", "party", "raid", "pvp" },
    elements   = {},
}
Azaath.Movers = Movers

local ELEM_CATEGORY = {
    actionBar1      = "bars",
    actionBar2      = "bars",
    actionBar3      = "bars",
    actionBar4      = "bars",
    actionBar5      = "bars",
    actionBar6      = "bars",
    blizzMainBar    = "bars",
    blizzMicro      = "bars",
    blizzBags       = "bars",
    blizzXP         = "bars",
    blizzCapL       = "bars",
    blizzCapR       = "bars",
    bagButton       = "bars",
    stanceBar       = "bars",
    petBar          = "bars",
    microMenu       = "bars",

    playerFrame     = "units",
    blizzPlayer     = "units",
    blizzTarget     = "units",
    bdoHUD          = "units",
    targetFrame     = "units",
    petFrame        = "units",
    partyFrames     = "units",
    playerBuffs     = "units",
    playerDebuffs   = "units",

    experienceBar   = "hud",
    ammoFrame       = "hud",
    playerCastBar   = "hud",
    targetCastBar   = "hud",
    auraWatch       = "hud",
    dataTexts       = "hud",

    compass         = "world",
    minimap         = "world",
    questTracker    = "world",

    dialog          = "windows",
    loot            = "windows",
    lootFeed        = "windows",
    lootCelebration = "windows",
    chat            = "windows",
    tooltipAnchor   = "windows",
}

function Movers.GetCategory(key)
    return ELEM_CATEGORY[key] or "hud"
end

function Movers.ResolveContext()
    if IsInInstance then
        local inInst, instType = IsInInstance()
        if inInst and (instType == "pvp" or instType == "arena") then
            return "pvp"
        end
    end
    if IsInRaid and IsInRaid() then return "raid" end
    if IsInGroup and IsInGroup() then return "party" end
    return "solo"
end

function Movers.ActiveContext()
    local pref = Azaath.db and Azaath.db.layoutContext or "auto"
    if pref == "auto" then return Movers.ResolveContext() end
    return pref
end

local function MoversDB()
    if not Azaath.db then return nil end
    if type(Azaath.db.movers) ~= "table" then Azaath.db.movers = {} end
    return Azaath.db.movers
end

-- Elementos cuja posição nasce do layout (âncora do quadro do jogador/minimapa).
-- Guardá-los por contexto prendia a barra de buffs num ponto absoluto e, a cada
-- troca de contexto (entrar/sair de grupo), ela ia parar atrás das barras de ação.
local DERIVED = { playerBuffs = true, playerDebuffs = true }

-- Remove as posições por contexto desses elementos (usado na correção de perfis
-- já presos). Devolve a lista de chaves que tinham posição salva.
function Movers.PurgeDerived()
    local m = MoversDB()
    local touched
    if not m then return touched end
    for _, tbl in pairs(m) do
        if type(tbl) == "table" then
            for key in pairs(DERIVED) do
                if tbl[key] ~= nil then
                    tbl[key] = nil
                    touched = touched or {}
                    touched[key] = true
                end
            end
        end
    end
    return touched
end

function Movers.SavePosition(key, x, y, point, ctx)
    if DERIVED[key] then return end
    local m = MoversDB()
    if not (m and key) then return end
    ctx = ctx or Movers.ActiveContext()
    if type(m[ctx]) ~= "table" then m[ctx] = {} end
    point = point or "CENTER"
    m[ctx][key] = format("%s,AzaathUIRoot,%s,%d,%d", point, point, floor((x or 0) + 0.5), floor((y or 0) + 0.5))
end

function Movers.ParsePosition(str)
    if type(str) ~= "string" then return nil end
    local pt, _, _, x, y = strsplit(",", str)
    x, y = tonumber(x), tonumber(y)
    if not (pt and x and y) then return nil end
    return x, y, pt
end

function Movers.LoadPosition(key, ctx)
    local m = MoversDB()
    if not (m and key) then return nil end
    ctx = ctx or Movers.ActiveContext()
    local tbl = m[ctx]
    if type(tbl) == "table" and tbl[key] then
        return Movers.ParsePosition(tbl[key])
    end
    return nil
end

function Movers.ClearContext(ctx)
    local m = MoversDB()
    if not m then return end
    if ctx then m[ctx] = nil else wipe(m) end
end

function Movers.ClearElement(key, ctx)
    local m = MoversDB()
    if not (m and key) then return end
    ctx = ctx or Movers.ActiveContext()
    if type(m[ctx]) == "table" then m[ctx][key] = nil end
end

function Movers.RegisterElements(list)
    Movers.elements = list or {}
end

function Movers.ApplyContext(ctx)
    if InCombatLockdown and InCombatLockdown() then
        Azaath:RunOutOfCombat(function() Movers.ApplyContext(ctx) end)
        return
    end
    ctx = ctx or Movers.ActiveContext()
    local m = MoversDB()
    local tbl = m and m[ctx]
    if type(tbl) ~= "table" then return end
    for _, elem in ipairs(Movers.elements) do
        local str = tbl[elem.key]
        if str and elem.setPos and elem.apply and not elem.lockedPos and not DERIVED[elem.key] then
            local x, y = Movers.ParsePosition(str)
            if x and y then
                elem.setPos(x, y)
                pcall(elem.apply)
            end
        end
    end
end
Movers.ApplyAll = Movers.ApplyContext

-- Quadrante inteligente da tela (estilo Elegancy): garante âncora coerente
function Movers.QuadrantPoint(frame)
    if not (frame and UIParent) then return "CENTER" end
    local cx, cy = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local uw = UIParent:GetRight() or 1920
    if not (cx and cy and ux and uy) then return "CENTER" end
    local v = (cy >= uy) and "TOP" or "BOTTOM"
    local h = (cx >= uw * 2 / 3) and "RIGHT" or ((cx <= uw / 3) and "LEFT" or "")
    return v .. h
end

-- Guias de snap magnético no editor (em coordenadas do editorFrame)
local vGuide, hGuide
local function EnsureGuides(editorFrame)
    if not editorFrame then return end
    local c = Azaath.colors and Azaath.colors.accent or { 0.96, 0.78, 0.38 }
    if not vGuide then
        vGuide = editorFrame:CreateTexture(nil, "OVERLAY")
        vGuide:SetTexture(Azaath.media.blank)
        vGuide:SetWidth(1)
        vGuide:Hide()
    end
    if not hGuide then
        hGuide = editorFrame:CreateTexture(nil, "OVERLAY")
        hGuide:SetTexture(Azaath.media.blank)
        hGuide:SetHeight(1)
        hGuide:Hide()
    end
    vGuide:SetVertexColor(c[1], c[2], c[3], 0.9)
    hGuide:SetVertexColor(c[1], c[2], c[3], 0.9)
end

function Movers.HideGuides()
    if vGuide then vGuide:Hide() end
    if hGuide then hGuide:Hide() end
end

function Movers.Snap(h, handles, editorFrame)
    if not (h and editorFrame) then return 0, 0 end
    EnsureGuides(editorFrame)
    local ew, eh = editorFrame:GetWidth() or 1920, editorFrame:GetHeight() or 1080
    local l, r, b, t = h:GetLeft(), h:GetRight(), h:GetBottom(), h:GetTop()
    local el, eb = editorFrame:GetLeft() or 0, editorFrame:GetBottom() or 0
    if not (l and r and b and t) then
        Movers.HideGuides()
        return 0, 0
    end
    l, r, b, t = l - el, r - el, b - eb, t - eb
    local cx, cy = (l + r) * 0.5, (b + t) * 0.5

    local bestDX, bestDistX, snapLineX = 0, SNAP_DIST + 1, nil
    local bestDY, bestDistY, snapLineY = 0, SNAP_DIST + 1, nil

    local function CheckX(myVal, targetVal)
        local d = abs(targetVal - myVal)
        if d < bestDistX then
            bestDistX = d
            bestDX = targetVal - myVal
            snapLineX = targetVal
        end
    end
    local function CheckY(myVal, targetVal)
        local d = abs(targetVal - myVal)
        if d < bestDistY then
            bestDistY = d
            bestDY = targetVal - myVal
            snapLineY = targetVal
        end
    end

    -- Centro da tela
    CheckX(cx, ew * 0.5)
    CheckY(cy, eh * 0.5)

    local myKey = h.elem and h.elem.key
    local myIsOverlay = (myKey == "dialog" or myKey == "loot" or myKey == "lootFeed" or myKey == "lootCelebration")

    -- Outras alças visíveis
    for _, oh in ipairs(handles or {}) do
        local oKey = oh.elem and oh.elem.key
        local oIsOverlay = (oKey == "dialog" or oKey == "loot" or oKey == "lootFeed" or oKey == "lootCelebration")
        local skipExpX = (oKey == "experienceBar") and Azaath.db and Azaath.db.experience and (Azaath.db.experience.width or 0) <= 0
        if oh ~= h and oh:IsShown() and (myIsOverlay or not oIsOverlay) then
            local ol, orr, ob, ot = oh:GetLeft(), oh:GetRight(), oh:GetBottom(), oh:GetTop()
            if ol and orr and ob and ot then
                ol, orr, ob, ot = ol - el, orr - el, ob - eb, ot - eb
                local ocx, ocy = (ol + orr) * 0.5, (ob + ot) * 0.5
                if not skipExpX then
                    CheckX(l, ol); CheckX(l, orr); CheckX(r, ol); CheckX(r, orr); CheckX(cx, ocx)
                end
                CheckY(b, ob); CheckY(b, ot);  CheckY(t, ob); CheckY(t, ot);  CheckY(cy, ocy)
            end
        end
    end

    if snapLineX and vGuide then
        vGuide:ClearAllPoints()
        vGuide:SetPoint("TOPLEFT", editorFrame, "TOPLEFT", snapLineX, 0)
        vGuide:SetPoint("BOTTOMLEFT", editorFrame, "BOTTOMLEFT", snapLineX, 0)
        vGuide:Show()
    elseif vGuide then
        vGuide:Hide()
    end

    if snapLineY and hGuide then
        hGuide:ClearAllPoints()
        hGuide:SetPoint("BOTTOMLEFT", editorFrame, "BOTTOMLEFT", 0, snapLineY)
        hGuide:SetPoint("BOTTOMRIGHT", editorFrame, "BOTTOMRIGHT", 0, snapLineY)
        hGuide:Show()
    elseif hGuide then
        hGuide:Hide()
    end

    return bestDX, bestDY
end

-- Watcher automático de troca de contexto (auto)
local lastCtx
local ctxWatch = CreateFrame("Frame")
Azaath.SafeRegister(ctxWatch, "PLAYER_ENTERING_WORLD")
Azaath.SafeRegister(ctxWatch, "GROUP_ROSTER_UPDATE")
Azaath.SafeRegister(ctxWatch, "ZONE_CHANGED_NEW_AREA")
ctxWatch:SetScript("OnEvent", function()
    if not (Azaath.db and Azaath.db.layoutContext == "auto") then return end
    local cur = Movers.ResolveContext()
    if cur ~= lastCtx then
        local prev = lastCtx
        lastCtx = cur
        if prev ~= nil then
            Movers.ApplyContext(cur)
        end
    end
end)
