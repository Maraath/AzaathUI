--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config.lua
    Módulo "Config": API (/azaath, /azaath edit) e o Modo de Edição Visual
    (arrastar, redimensionar pelo canto, roda = escala, Inspetor de Precisão).

    O painel de opções em si fica em Modules/Config/:
      Locale.lua  textos PT/EN       Options.lua  aplicação, migração e abas
      Widgets.lua estilo e controles Window.lua   janela, navegação e busca
    Símbolos comuns em Azaath.ConfigUI (U).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("Config")
local U = Azaath.ConfigUI

local _G = _G
local type, ipairs, pairs, format = type, ipairs, pairs, string.format
local floor, max, min = math.floor, math.max, math.min

-- estilo (Widgets.lua)
local CreateText, Panel, ShowTooltip = U.CreateText, U.Panel, U.ShowTooltip
local CreateStyledButton, GetBackdrop = U.CreateStyledButton, U.GetBackdrop
local Tr = U.Tr

-- aplicação ao vivo (Options.lua)
local A = U.Apply
local ApplyCompass, ApplyExperience, ApplyUnitFrames = A.Compass, A.Experience, A.UnitFrames
local ApplyPetFrame, ApplyAmmoFrame, ApplyBlizzPlayer, ApplyBlizzTarget = A.PetFrame, A.AmmoFrame, A.BlizzPlayer, A.BlizzTarget
local ApplyActionBars, ApplyStancePet, ApplyMicroMenu = A.ActionBars, A.StancePet, A.MicroMenu
local ApplyCastBar, ApplyAuras, ApplyParty = A.CastBar, A.Auras, A.Party
local ApplyQuestTracker, ApplyMinimap, ApplyDialog = A.QuestTracker, A.Minimap, A.Dialog
local ApplyLoot, ApplyLootFeed, ApplyBDOHUD = A.Loot, A.LootFeed, A.BDOHUD


--------------------------------------------------------------------------------
-- MODO DE EDIÇÃO VISUAL (Mover, Redimensionar ◢, Roda = Escala, Inspetor)
--------------------------------------------------------------------------------
local editorFrame, gridFrame, inspectorFrame, barPanel
local handles = {}
local selectedElem = nil

local function CopyTable(src, dst)
    if type(src) ~= "table" or type(dst) ~= "table" then return end
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyTable(v, dst[k])
        else
            dst[k] = v
        end
    end
end

local function ResetPath(path)
    local src, dst = Azaath.defaults, Azaath.db
    local lastKey = nil
    for key in path:gmatch("[^%.]+") do
        if lastKey then
            src = src and src[lastKey]
            dst = dst and dst[lastKey]
        end
        lastKey = key
    end
    if src and dst and lastKey and src[lastKey] ~= nil then
        if type(src[lastKey]) == "table" then
            if type(dst[lastKey]) == "table" then
                wipe(dst[lastKey])
            else
                dst[lastKey] = {}
            end
            CopyTable(src[lastKey], dst[lastKey])
        else
            dst[lastKey] = src[lastKey]
        end
    end
end

-- A barra Blizzard pode ser editada de dois jeitos: acoplada (uma peça só,
-- como sempre foi) ou com os módulos soltos (barra 1, 2, 3, 4, micromenu e
-- bolsas), cada um arrastável como nas outras skins.
local function BlizzDetached()
    local BB = Azaath.BlizzBar
    return (BB and BB.IsDetached and BB.IsDetached()) or false
end

local function BarGapFor(sz)
    return max(1, min(3, floor(sz / 16 + 0.5)))
end

-- Elemento de edição de uma barra de ação (1 a 4). O tamanho mostrado no
-- Modo de Edição respeita a orientação: horizontal conta botões por linha,
-- vertical conta botões por fileira (coluna).
local function BarElement(id)
    local isUtil = (id >= 5)
    local maxBtn = isUtil and 6 or 12
    local function Cfg() return Azaath.db.actionbars["bar" .. id] or {} end
    local function BtnCount() return Azaath.GetBarButtonCount(id) end
    local function DetachedBar()
        return isUtil or BlizzDetached()
    end
    local function PerLine(ab)
        local b = ab["bar" .. id] or {}
        local n = BtnCount()
        if isUtil then
            return math.min(n, (b.cols and b.cols > 0) and b.cols or n)
        end
        local fallback = 6
        if Azaath.IsBlizzBars and Azaath.IsBlizzBars() then
            fallback = (ab.blizzCols and ab.blizzCols > 0) and ab.blizzCols or 12
        end
        return math.min(n, (b.cols and b.cols > 0) and b.cols or fallback)
    end
    local function DefaultSize(ab)
        if Azaath.IsBlizzBars and Azaath.IsBlizzBars() then
            return (ab.blizzBtnSize and ab.blizzBtnSize > 0) and ab.blizzBtnSize or 36
        end
        return (id == 1) and (ab.buttonSize or 46) or (ab.smallSize or 36)
    end
    -- Medidas da barra solta no layout Blizzard (tamanho/colunas dela).
    local function BlizzSize()
        local ab = Azaath.db.actionbars
        local b = ab["bar" .. id] or {}
        local L = Azaath.BlizzBar and Azaath.BlizzBar.ComputeLayout
            and Azaath.BlizzBar.ComputeLayout(ab) or {}
        local sz = (b.buttonSize and b.buttonSize > 0) and b.buttonSize or ((L.btnSz) or 36)
        local n = BtnCount()
        local defCols = isUtil and maxBtn or ((L.cols) or 12)
        local cols = math.min(n, (b.cols and b.cols > 0) and math.min(maxBtn, b.cols) or defCols)
        local gap = BarGapFor(sz)
        local rows = math.ceil(n / cols)
        return cols * sz + (cols - 1) * gap, rows * sz + (rows - 1) * gap, sz, cols, gap
    end
    local barLabel = (id == 5 and "Utilidades (Esq.)") or (id == 6 and "Utilidades (Dir.)") or ("Barra de Ação " .. id)
    return {
        key = "actionBar" .. id,
        frameName = "AzaathUIBar" .. id,
        label = barLabel,
        point = "BOTTOM",
        getPos = function()
            local b = Cfg()
            if DetachedBar() and not b.customPos then
                local f = _G["AzaathUIBar" .. id]
                if f and Azaath.BlizzBar and Azaath.BlizzBar.GetRootOffset then
                    return Azaath.BlizzBar.GetRootOffset(f)
                end
            end
            return b.offsetX or 0, b.offsetY or 0
        end,
        setPos = function(x, y)
            local b = Azaath.db.actionbars["bar" .. id]
            b.offsetX, b.offsetY = x, y
            if DetachedBar() then b.customPos = true end
        end,
        getSize = function()
            if DetachedBar() then
                local w, h = BlizzSize()
                return w, h
            end
            local ab = Azaath.db.actionbars
            local b = ab["bar" .. id] or {}
            local sz = (b.buttonSize and b.buttonSize > 0) and b.buttonSize or DefaultSize(ab)
            local sp = ab.spacing or 6
            local per = PerLine(ab)
            local n = BtnCount()
            local vertical = ab.orientation == "vertical"
            local nCols = vertical and math.ceil(n / per) or per
            local nRows = vertical and per or math.ceil(n / per)
            return nCols * sz + (nCols - 1) * sp, nRows * (sz + sp + 21) - sp
        end,
        setSize = function(w)
            if DetachedBar() then
                local _, _, _, cols, gap = BlizzSize()
                local b = Azaath.db.actionbars["bar" .. id]
                b.buttonSize = max(24, min(64, floor((w - (cols - 1) * gap) / cols + 0.5)))
                return
            end
            local ab = Azaath.db.actionbars
            local b = ab["bar" .. id]
            local sp = ab.spacing or 6
            local per = PerLine(ab)
            local n = BtnCount()
            local vertical = ab.orientation == "vertical"
            local nCols = vertical and math.ceil(n / per) or per
            b.buttonSize = max(12, min(64, floor((w - (nCols - 1) * sp) / nCols + 0.5)))
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            if not (ab and ab.enabled and Azaath.HideBlizzOn("actionBars")) then
                return false
            end
            if isUtil then
                local utilCount = ab.blizzUtilBars or 0
                return (Azaath.IsBlizzBars and Azaath.IsBlizzBars()) and ((id - 4) <= utilCount)
            end
            if (ab.bars or 3) < id then return false end
            if Azaath.IsBlizzBars and Azaath.IsBlizzBars() then
                return BlizzDetached()
            end
            return true
        end,
        wSpec = { label = "Tamanho dos Botões", min = 12, max = 64, step = 1,
                  get = function()
                      local ab = Azaath.db.actionbars
                      local b = ab["bar" .. id] or {}
                      return (b.buttonSize and b.buttonSize > 0) and b.buttonSize or DefaultSize(ab)
                  end,
                  set = function(v) Azaath.db.actionbars["bar" .. id].buttonSize = v end },
        extraSpec = { label = "Botões por linha ou fileira", min = 1, max = maxBtn, step = 1,
                      get = function() return PerLine(Azaath.db.actionbars) end,
                      set = function(v) Azaath.db.actionbars["bar" .. id].cols = v end },
        extra2Spec = { label = "Botões na barra", min = 1, max = maxBtn, step = 1,
                       get = function() return BtnCount() end,
                       set = function(v) Azaath.db.actionbars["bar" .. id].numButtons = v end },
        dirSpec = isUtil and {
            label = "Direção",
            options = {
                { value = "horizontal", label = "Horizontal" },
                { value = "vertical", label = "Vertical" },
            },
            get = function()
                local cols = Cfg().cols or maxBtn
                return (cols <= 1) and "vertical" or "horizontal"
            end,
            set = function(v)
                Azaath.db.actionbars["bar" .. id].cols = (v == "vertical") and 1 or maxBtn
            end,
        } or nil,
        getScale = function()
            local ab = Azaath.db.actionbars
            local b = Cfg()
            if DetachedBar() and not b.scaleCustom then
                return (ab.scale and ab.scale > 0) and ab.scale or 1
            end
            local s = b.scale
            if not s or s <= 0 then s = ab.scale or 1 end
            return s
        end,
        setScale = function(s)
            local b = Azaath.db.actionbars["bar" .. id]
            b.scale = s
            if DetachedBar() then b.scaleCustom = true end
        end,
        apply = ApplyActionBars,
        reset = function() ResetPath("actionbars.bar" .. id); ApplyActionBars() end,
    }
end

-- Elementos dos módulos soltos da barra Blizzard (micromenu e bolsas). Cada
-- um se move como um bloco único, com escala própria.
local function BlizzUtilityElement(key, frameName, label, sizeKey)
    local function Cfg()
        local ab = Azaath.db.actionbars
        local c = ab[key]
        if type(c) ~= "table" then c = {}; ab[key] = c end
        return c
    end
    local baseW, baseH = 269, 33
    if Azaath.BlizzBar and Azaath.BlizzBar.GetUtilitySize then
        baseW, baseH = Azaath.BlizzBar.GetUtilitySize(sizeKey)
    end
    return {
        key = key,
        frameName = frameName,
        label = label,
        point = "BOTTOM",
        noResize = true,
        getPos = function()
            local c = Cfg()
            if c.customPos then return c.offsetX or 0, c.offsetY or 0 end
            local f = _G[frameName]
            if f and Azaath.BlizzBar and Azaath.BlizzBar.GetRootOffset then
                return Azaath.BlizzBar.GetRootOffset(f)
            end
            return 0, 0
        end,
        setPos = function(x, y)
            local c = Cfg()
            c.offsetX, c.offsetY = x, y
            c.customPos = true
        end,
        getSize = function() return baseW, baseH end,
        getScale = function()
            local c = Cfg()
            if c.scaleCustom and c.scale and c.scale > 0 then return c.scale end
            local ab = Azaath.db.actionbars
            return (ab.scale and ab.scale > 0) and ab.scale or 1
        end,
        setScale = function(s)
            local c = Cfg()
            c.scale = s
            c.scaleCustom = true
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return ab and ab.enabled and Azaath.HideBlizzOn("actionBars")
                and Azaath.IsBlizzBars and Azaath.IsBlizzBars() and BlizzDetached()
        end,
        apply = ApplyActionBars,
        reset = function()
            Azaath.db.actionbars[key] = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, customPos = false }
            ApplyActionBars()
        end,
    }
end

local function BlizzXPElement()
    local function Cfg()
        local ab = Azaath.db.actionbars
        local c = ab.blizzXP
        if type(c) ~= "table" then c = {}; ab.blizzXP = c end
        return c
    end
    return {
        key = "blizzXP",
        frameName = "AzaathUIBlizzXPBar",
        label = "Barra de Experiência (XP)",
        point = "BOTTOM",
        getPos = function()
            local c = Cfg()
            if c.customPos then return c.offsetX or 0, c.offsetY or 0 end
            local f = _G.AzaathUIBlizzXPBar
            if f and Azaath.BlizzBar and Azaath.BlizzBar.GetRootOffset then
                return Azaath.BlizzBar.GetRootOffset(f)
            end
            return 0, 0
        end,
        setPos = function(x, y)
            local c = Cfg()
            c.offsetX, c.offsetY = x, y
            c.customPos = true
        end,
        getSize = function()
            local BB = Azaath.BlizzBar
            if BB and BB.GetXPSize then return BB.GetXPSize(Azaath.db.actionbars) end
            return 560, 12
        end,
        setSize = function(w)
            local c = Cfg()
            c.width = max(200, min(1200, floor(w + 0.5)))
        end,
        wSpec = { label = "Largura", min = 200, max = 1200, step = 10,
                  get = function()
                      local BB = Azaath.BlizzBar
                      return (BB and BB.GetXPSize and BB.GetXPSize(Azaath.db.actionbars)) or 560
                  end,
                  set = function(v) Cfg().width = max(200, min(1200, floor(v + 0.5))) end },
        getScale = function()
            local c = Cfg()
            if c.scaleCustom and c.scale and c.scale > 0 then return c.scale end
            local ab = Azaath.db.actionbars
            return (ab.scale and ab.scale > 0) and ab.scale or 1
        end,
        setScale = function(s)
            local c = Cfg()
            c.scale = s
            c.scaleCustom = true
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return ab and ab.enabled and Azaath.HideBlizzOn("actionBars")
                and Azaath.IsBlizzBars and Azaath.IsBlizzBars() and BlizzDetached()
                and ab.blizzShowXP ~= false
        end,
        apply = ApplyActionBars,
        reset = function()
            Azaath.db.actionbars.blizzXP = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, width = 0, customPos = false }
            ApplyActionBars()
        end,
    }
end

local function BlizzCapElement(key, frameName, label)
    local function Cfg()
        local ab = Azaath.db.actionbars
        local c = ab[key]
        if type(c) ~= "table" then c = {}; ab[key] = c end
        return c
    end
    return {
        key = key,
        frameName = frameName,
        label = label,
        point = "BOTTOM",
        scaleOnResize = true,
        getPos = function()
            local c = Cfg()
            if c.customPos then return c.offsetX or 0, c.offsetY or 0 end
            local f = _G[frameName]
            if f and Azaath.BlizzBar and Azaath.BlizzBar.GetRootOffset then
                return Azaath.BlizzBar.GetRootOffset(f)
            end
            return 0, 0
        end,
        setPos = function(x, y)
            local c = Cfg()
            c.offsetX, c.offsetY = x, y
            c.customPos = true
        end,
        getSize = function()
            local BB = Azaath.BlizzBar
            if BB and BB.GetCapSize then return BB.GetCapSize(key, Azaath.db.actionbars) end
            return 104, 104
        end,
        getScale = function()
            local c = Cfg()
            if c.scaleCustom and c.scale and c.scale > 0 then return c.scale end
            local ab = Azaath.db.actionbars
            return (ab.scale and ab.scale > 0) and ab.scale or 1
        end,
        setScale = function(s)
            local c = Cfg()
            c.scale = s
            c.scaleCustom = true
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return ab and ab.enabled and Azaath.HideBlizzOn("actionBars")
                and Azaath.IsBlizzBars and Azaath.IsBlizzBars() and BlizzDetached()
                and ab.blizzEndCap ~= "none"
        end,
        apply = ApplyActionBars,
        reset = function()
            Azaath.db.actionbars[key] = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, size = 104, customPos = false }
            ApplyActionBars()
        end,
    }
end


local EDITOR_ELEMENTS = {
    {
        key = "bdoHUD",
        frameName = "AzaathUIBDO",
        label = "HUD Black Desert (Jogador)",
        scaleOnResize = true,
        point = "TOPLEFT",
        getPos = function()
            local b = Azaath.db.bdo or {}
            return (b.offsetX ~= nil) and b.offsetX or 8, -((b.offsetY ~= nil) and b.offsetY or 6)
        end,
        setPos = function(x, y)
            Azaath.db.bdo = Azaath.db.bdo or {}
            Azaath.db.bdo.offsetX = x
            Azaath.db.bdo.offsetY = -y
        end,
        getSize = function()
            local B = Azaath.BDO
            local bw = (B and B.hud and B.hud.w) or 470
            local bh = (B and B.hud and B.hud.h) or 137
            local sc = (Azaath.db.bdo and Azaath.db.bdo.scale) or 1
            return bw * sc, bh * sc
        end,
        setSize = function(w, h)
            local B = Azaath.BDO
            local bw = (B and B.hud and B.hud.w) or 470
            local bh = (B and B.hud and B.hud.h) or 137
            local sc = max(0.5, min(2.0, floor(max(w / bw, h / bh) * 20 + 0.5) / 20))
            Azaath.db.bdo = Azaath.db.bdo or {}
            Azaath.db.bdo.scale = sc
        end,
        isEnabled = function() return Azaath.IsBDO and Azaath.IsBDO() end,
        minScale = 0.5,
        maxScale = 2.0,
        getScale = function() return (Azaath.db.bdo and Azaath.db.bdo.scale) or 1 end,
        setScale = function(s)
            Azaath.db.bdo = Azaath.db.bdo or {}
            Azaath.db.bdo.scale = max(0.5, min(2.0, s))
        end,
        apply = ApplyBDOHUD,
        reset = function()
            if Azaath.db.bdo then
                local d = Azaath.defaults.bdo or {}
                Azaath.db.bdo.scale = d.scale or 1
                Azaath.db.bdo.offsetX = d.offsetX or 8
                Azaath.db.bdo.offsetY = d.offsetY or 6
            end
            ApplyBDOHUD()
        end,
    },
    {
        key = "experienceBar",
        frameName = "AzaathUIExperienceBar",
        label = "Barra de Experiência (XP)",
        isEnabled = function()
            return Azaath.db.experience and Azaath.db.experience.enabled
                and not (Azaath.IsBDO and Azaath.IsBDO())
                and not (Azaath.IsBlizzBars and Azaath.IsBlizzBars())
        end,
        point = "BOTTOM",
        getPos = function() return Azaath.db.experience.offsetX or 0, Azaath.db.experience.offsetY or 6 end,
        setPos = function(x, y)
            Azaath.db.experience.offsetX = x
            Azaath.db.experience.offsetY = max(0, y)
        end,
        getSize = function()
            local db = Azaath.db.experience
            local w = db.width or 0
            if w <= 0 then
                local sc = (db.scale and db.scale > 0) and db.scale or 1
                local rootW = (Azaath.root:GetWidth() or UIParent:GetWidth() or 1280) / sc
                local leftPad = 8 + ((db.showBadge ~= false) and floor((db.badgeSize or 34) * (db.badgeScale or 1) * 0.62 + 0.5) or 0)
                w = floor(max(120, rootW - leftPad - 6))
            end
            return w, db.height or 5
        end,
        setSize = function(w, h)
            Azaath.db.experience.width = max(80, floor(w + 0.5))
            Azaath.db.experience.height = max(3, min(40, floor(h + 0.5)))
        end,
        wSpec = { label = "Largura (0 = Auto)", min = 0, max = 1920, step = 10,
                  get = function() return Azaath.db.experience.width or 0 end,
                  set = function(v) Azaath.db.experience.width = v end },
        hSpec = { label = "Altura da Barra", min = 3, max = 32, step = 1,
                  get = function() return Azaath.db.experience.height or 5 end,
                  set = function(v) Azaath.db.experience.height = v end },
        extraSpec = { label = "Divisões (Segmentos)", min = 1, max = 40, step = 1,
                      get = function() return Azaath.db.experience.segments or 10 end,
                      set = function(v) Azaath.db.experience.segments = v end },
        getScale = function() return Azaath.db.experience.scale or 1 end,
        setScale = function(s) Azaath.db.experience.scale = s end,
        apply = ApplyExperience,
        reset = function()
            local d, db = Azaath.defaults.experience, Azaath.db.experience
            db.width, db.height, db.segments = d.width, d.height, d.segments
            db.scale, db.offsetX, db.offsetY, db.showAtMax = d.scale, d.offsetX, d.offsetY, d.showAtMax
            db.badgeSize, db.badgeScale = d.badgeSize, d.badgeScale
            ApplyExperience()
        end,
    },
    {
        key = "compass",
        frameName = "AzaathUICompass",
        label = "Bússola",
        isEnabled = function() return Azaath.db.compass and Azaath.db.compass.enabled end,
        point = "TOP",
        getPos = function() return Azaath.db.compass.offsetX or 0, Azaath.db.compass.offsetY or -14 end,
        setPos = function(x, y)
            Azaath.db.compass.offsetX = x
            Azaath.db.compass.offsetY = y
        end,
        getSize = function() return Azaath.db.compass.width or 560, Azaath.db.compass.height or 28 end,
        setSize = function(w, h)
            Azaath.db.compass.width = max(200, min(1200, floor(w + 0.5)))
            Azaath.db.compass.height = max(18, min(64, floor(h + 0.5)))
        end,
        wSpec = { label = "Largura", min = 200, max = 1200, step = 10,
                  get = function() return Azaath.db.compass.width or 560 end,
                  set = function(v) Azaath.db.compass.width = v end },
        hSpec = { label = "Altura", min = 18, max = 64, step = 1,
                  get = function() return Azaath.db.compass.height or 28 end,
                  set = function(v) Azaath.db.compass.height = v end },
        extraSpec = { label = "Campo de Visão (°)", min = 90, max = 360, step = 15,
                      get = function() return Azaath.db.compass.fov or 180 end,
                      set = function(v) Azaath.db.compass.fov = v end },
        getScale = function() return Azaath.db.compass.scale or 1 end,
        setScale = function(s) Azaath.db.compass.scale = s end,
        apply = ApplyCompass,
        reset = function() ResetPath("compass"); ApplyCompass() end,
    },
    {
        key = "blizzPlayer",
        frameName = "AzaathUIBlizzPlayer",
        label = "Quadro Blizzard (Jogador)",
        scaleOnResize = true,
        point = "TOPLEFT",
        getPos = function()
            local bp = Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer or {}
            return bp.offsetX or 18, bp.offsetY or -12
        end,
        setPos = function(x, y)
            Azaath.db.unitframes.blizzPlayer = Azaath.db.unitframes.blizzPlayer or {}
            Azaath.db.unitframes.blizzPlayer.offsetX = x
            Azaath.db.unitframes.blizzPlayer.offsetY = y
        end,
        getSize = function()
            local bp = Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer or {}
            local sc = (bp.scale and bp.scale > 0) and bp.scale or 1
            local mode = bp.border or "paladin"
            local pal = mode == "paladin" or (mode == "auto" and select(2, UnitClass("player")) == "PALADIN")
            local w, h = pal and 297 or 232, pal and 148 or 100
            return w * sc, h * sc
        end,
        setSize = function(w, h)
            local bp = Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer or {}
            local mode = bp.border or "paladin"
            local pal = mode == "paladin" or (mode == "auto" and select(2, UnitClass("player")) == "PALADIN")
            local bw, bh = pal and 297 or 232, pal and 148 or 100
            local sc = max(0.5, min(2.0, floor(max(w / bw, h / bh) * 20 + 0.5) / 20))
            Azaath.db.unitframes.blizzPlayer = Azaath.db.unitframes.blizzPlayer or {}
            Azaath.db.unitframes.blizzPlayer.scale = sc
        end,
        isEnabled = function()
            local p = Azaath.db.unitframes and Azaath.db.unitframes.player
            return Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() and (not p or p.enabled ~= false)
        end,
        minScale = 0.5,
        maxScale = 2.0,
        getScale = function()
            local bp = Azaath.db.unitframes and Azaath.db.unitframes.blizzPlayer
            return (bp and bp.scale) or 1
        end,
        setScale = function(s)
            Azaath.db.unitframes.blizzPlayer = Azaath.db.unitframes.blizzPlayer or {}
            Azaath.db.unitframes.blizzPlayer.scale = max(0.5, min(2.0, s))
        end,
        apply = ApplyBlizzPlayer,
        reset = function()
            ResetPath("unitframes.blizzPlayer")
            ApplyBlizzPlayer()
        end,
    },
    {
        key = "blizzTarget",
        frameName = "AzaathUIBlizzTarget",
        label = "Quadro Blizzard (Alvo)",
        scaleOnResize = true,
        point = "TOPLEFT",
        getPos = function()
            local bt = Azaath.db.unitframes and Azaath.db.unitframes.blizzTarget or {}
            return bt.offsetX or 320, bt.offsetY or -12
        end,
        setPos = function(x, y)
            Azaath.db.unitframes.blizzTarget = Azaath.db.unitframes.blizzTarget or {}
            Azaath.db.unitframes.blizzTarget.offsetX = x
            Azaath.db.unitframes.blizzTarget.offsetY = y
        end,
        getSize = function()
            local bt = Azaath.db.unitframes and Azaath.db.unitframes.blizzTarget or {}
            local sc = (bt.scale and bt.scale > 0) and bt.scale or 1
            local tf = _G.TargetFrame
            local w = (tf and tf.GetWidth and tf:GetWidth()) or 0
            local h = (tf and tf.GetHeight and tf:GetHeight()) or 0
            if w < 10 then w = 232 end
            if h < 10 then h = 100 end
            return w * sc, h * sc
        end,
        setSize = function(w, h)
            local tf = _G.TargetFrame
            local bw = (tf and tf.GetWidth and tf:GetWidth()) or 0
            local bh = (tf and tf.GetHeight and tf:GetHeight()) or 0
            if bw < 10 then bw = 232 end
            if bh < 10 then bh = 100 end
            local sc = max(0.5, min(2.0, floor(max(w / bw, h / bh) * 20 + 0.5) / 20))
            Azaath.db.unitframes.blizzTarget = Azaath.db.unitframes.blizzTarget or {}
            Azaath.db.unitframes.blizzTarget.scale = sc
        end,
        isEnabled = function()
            local t = Azaath.db.unitframes and Azaath.db.unitframes.target
            return Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() and (not t or t.enabled ~= false)
        end,
        minScale = 0.5,
        maxScale = 2.0,
        getScale = function()
            local bt = Azaath.db.unitframes and Azaath.db.unitframes.blizzTarget
            return (bt and bt.scale) or 1
        end,
        setScale = function(s)
            Azaath.db.unitframes.blizzTarget = Azaath.db.unitframes.blizzTarget or {}
            Azaath.db.unitframes.blizzTarget.scale = max(0.5, min(2.0, s))
        end,
        apply = ApplyBlizzTarget,
        reset = function()
            ResetPath("unitframes.blizzTarget")
            ApplyBlizzTarget()
        end,
    },
    {
        key = "playerFrame",
        frameName = "AzaathUIPlayer",
        label = "Vida e Mana (Jogador)",
        isEnabled = function()
            local p = Azaath.db.unitframes and Azaath.db.unitframes.player
            return p and p.enabled and not Azaath.IsBlizzSkin()
                and not (Azaath.IsBDO and Azaath.IsBDO())
        end,
        point = "BOTTOM",
        getPos = function() return Azaath.db.unitframes.player.offsetX or 0, Azaath.db.unitframes.player.offsetY or 60 end,
        setPos = function(x, y)
            Azaath.db.unitframes.player.offsetX = x
            Azaath.db.unitframes.player.offsetY = y
        end,
        getSize = function()
            local p = Azaath.db.unitframes.player
            return p.width or 270, (p.healthHeight or 22) + (p.powerHeight or 9) + 3
        end,
        setSize = function(w, h)
            local p = Azaath.db.unitframes.player
            p.width = max(150, min(650, floor(w + 0.5)))
            p.healthHeight = max(8, min(45, floor(h - (p.powerHeight or 9) - 3 + 0.5)))
        end,
        wSpec = { label = "Largura", min = 150, max = 650, step = 5,
                  get = function() return Azaath.db.unitframes.player.width or 270 end,
                  set = function(v) Azaath.db.unitframes.player.width = v end },
        hSpec = { label = "Altura da Vida", min = 8, max = 45, step = 1,
                  get = function() return Azaath.db.unitframes.player.healthHeight or 22 end,
                  set = function(v) Azaath.db.unitframes.player.healthHeight = v end },
        extraSpec = { label = "Altura do Recurso (Mana)", min = 2, max = 20, step = 1,
                      get = function() return Azaath.db.unitframes.player.powerHeight or 9 end,
                      set = function(v) Azaath.db.unitframes.player.powerHeight = v end },
        getScale = function() return Azaath.db.unitframes.player.scale or 1 end,
        setScale = function(s) Azaath.db.unitframes.player.scale = s end,
        apply = ApplyUnitFrames,
        reset = function() ResetPath("unitframes.player"); ApplyUnitFrames() end,
    },
    {
        key = "targetFrame",
        frameName = "AzaathUITarget",
        getFrame = function()
            return (Azaath.IsBDO and Azaath.IsBDO() and _G.AzaathUIBDOTarget) or _G.AzaathUITarget
        end,
        label = "Quadro do Alvo",
        isEnabled = function()
            return Azaath.TargetFrameOn()
        end,
        scaleOnResize = function() return Azaath.IsBDO and Azaath.IsBDO() end,
        point = "TOP",
        getPos = function() return Azaath.db.unitframes.target.offsetX or 0, Azaath.db.unitframes.target.offsetY or -78 end,
        setPos = function(x, y)
            Azaath.db.unitframes.target.offsetX = x
            Azaath.db.unitframes.target.offsetY = y
        end,
        getSize = function()
            local t = Azaath.db.unitframes.target
            local bz = Azaath.IsBDO and Azaath.IsBDO() and Azaath.BDOTargetBox
            if bz then
                local sc = (t.scale and t.scale > 0) and t.scale or 1
                return bz.w * sc, bz.h * sc
            end
            return t.width or 300, (t.healthHeight or 14) + 26
        end,
        setSize = function(w, h)
            local t = Azaath.db.unitframes.target
            local bz = Azaath.IsBDO and Azaath.IsBDO() and Azaath.BDOTargetBox
            if bz then
                t.scale = max(0.5, min(2.5, floor(max(w / bz.w, h / bz.h) * 20 + 0.5) / 20))
                return
            end
            t.width = max(150, min(650, floor(w + 0.5)))
            t.healthHeight = max(6, min(40, floor(h - 26 + 0.5)))
        end,
        wSpec = { label = "Largura", min = 150, max = 650, step = 5,
                  isEnabled = function() return not (Azaath.IsBDO and Azaath.IsBDO()) end,
                  get = function() return Azaath.db.unitframes.target.width or 300 end,
                  set = function(v) Azaath.db.unitframes.target.width = v end },
        hSpec = { label = "Altura da Vida", min = 6, max = 40, step = 1,
                  isEnabled = function() return not (Azaath.IsBDO and Azaath.IsBDO()) end,
                  get = function() return Azaath.db.unitframes.target.healthHeight or 14 end,
                  set = function(v) Azaath.db.unitframes.target.healthHeight = v end },
        extraSpec = { label = "Tamanho da Fonte do Nome", min = 10, max = 28, step = 1,
                      isEnabled = function() return not (Azaath.IsBDO and Azaath.IsBDO()) end,
                      get = function() return Azaath.db.unitframes.target.nameFont or 14 end,
                      set = function(v) Azaath.db.unitframes.target.nameFont = v end },
        getScale = function() return Azaath.db.unitframes.target.scale or 1 end,
        setScale = function(s) Azaath.db.unitframes.target.scale = s end,
        apply = function()
            ApplyUnitFrames()
            if Azaath.ApplyBDOTarget then Azaath.ApplyBDOTarget() end
        end,
        reset = function()
            ResetPath("unitframes.target")
            ApplyUnitFrames()
            if Azaath.ApplyBDOTarget then Azaath.ApplyBDOTarget() end
        end,
    },
    {
        key = "petFrame",
        frameName = "AzaathUIPet",
        label = "Quadro do Pet",
        isEnabled = function()
            return Azaath.PetFrameOn and Azaath.PetFrameOn()
        end,
        scaleOnResize = function()
            return (Azaath.IsBDO and Azaath.IsBDO()) or (Azaath.IsBlizzSkin and Azaath.IsBlizzSkin())
        end,
        getPoint = function()
            if (Azaath.IsBDO and Azaath.IsBDO()) or (Azaath.IsBlizzSkin and Azaath.IsBlizzSkin()) then
                return "TOPLEFT"
            end
            return "BOTTOM"
        end,
        getPos = function()
            local p = Azaath.db.unitframes.pet or {}
            if Azaath.IsBDO and Azaath.IsBDO() then
                return (p.offsetX ~= nil) and p.offsetX or 122, (p.offsetY ~= nil) and p.offsetY or -100
            elseif Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then
                local useSaved = p.offsetY ~= nil and p.offsetY <= 0
                return useSaved and (p.offsetX ~= nil and p.offsetX or 74) or 74, useSaved and p.offsetY or -106
            end
            return (p.offsetX ~= nil) and p.offsetX or 270, (p.offsetY ~= nil) and p.offsetY or 226
        end,
        setPos = function(x, y)
            local p = Azaath.db.unitframes.pet
            p.offsetX = x
            p.offsetY = y
        end,
        getSize = function()
            local p = Azaath.db.unitframes.pet or {}
            if Azaath.IsBDO and Azaath.IsBDO() and Azaath.BDO then
                local sc = (p.scale and p.scale > 0) and p.scale or 1
                return Azaath.BDO.hud.w * 0.58 * sc, Azaath.BDO.hud.h * 0.58 * sc
            elseif Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then
                local sc = (p.scale and p.scale > 0) and p.scale or 1
                return 120 * sc, 49 * sc
            end
            local ph = p.powerHeight or 5
            local barsH = (p.healthHeight or 14) + (ph > 0 and (ph + 1) or 0)
            return (p.width or 180), 16 + barsH
        end,
        setSize = function(w, h)
            local p = Azaath.db.unitframes.pet
            if Azaath.IsBDO and Azaath.IsBDO() and Azaath.BDO then
                local bw, bh = Azaath.BDO.hud.w * 0.58, Azaath.BDO.hud.h * 0.58
                p.scale = max(0.5, min(2.5, floor(max(w / bw, h / bh) * 20 + 0.5) / 20))
                return
            elseif Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then
                p.scale = max(0.5, min(2.5, floor(max(w / 120, h / 49) * 20 + 0.5) / 20))
                return
            end
            local ph = p.powerHeight or 5
            p.width = max(120, min(400, floor(w + 0.5)))
            p.healthHeight = max(6, min(30, floor(h - 16 - (ph > 0 and (ph + 1) or 0) + 0.5)))
        end,
        wSpec = { label = "Largura", min = 120, max = 400, step = 5,
                  isEnabled = function() return not (Azaath.IsBDO and Azaath.IsBDO()) end,
                  get = function() return Azaath.db.unitframes.pet.width or 180 end,
                  set = function(v) Azaath.db.unitframes.pet.width = v end },
        hSpec = { label = "Altura da Vida", min = 6, max = 30, step = 1,
                  isEnabled = function() return not (Azaath.IsBDO and Azaath.IsBDO()) end,
                  get = function() return Azaath.db.unitframes.pet.healthHeight or 14 end,
                  set = function(v) Azaath.db.unitframes.pet.healthHeight = v end },
        extraSpec = { label = "Altura do Recurso (Pet)", min = 0, max = 16, step = 1,
                      isEnabled = function() return not (Azaath.IsBDO and Azaath.IsBDO()) end,
                      get = function() return Azaath.db.unitframes.pet.powerHeight or 5 end,
                      set = function(v) Azaath.db.unitframes.pet.powerHeight = v end },
        getScale = function() return Azaath.db.unitframes.pet.scale or 1 end,
        setScale = function(s) Azaath.db.unitframes.pet.scale = s end,
        apply = ApplyPetFrame,
        reset = function()
            ResetPath("unitframes.pet")
            if Azaath.IsBDO and Azaath.IsBDO() then
                Azaath.db.unitframes.pet.offsetX = 122
                Azaath.db.unitframes.pet.offsetY = -100
            elseif Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() then
                Azaath.db.unitframes.pet.offsetX = 74
                Azaath.db.unitframes.pet.offsetY = -106
            end
            ApplyPetFrame()
        end,
    },
    {
        key = "ammoFrame",
        frameName = "AzaathUIAmmo",
        label = "Contador de Munições",
        isEnabled = function()
            return Azaath.db.ammo and Azaath.db.ammo.enabled
        end,
        point = "BOTTOM",
        getPos = function()
            local am = Azaath.db.ammo or {}
            return (am.offsetX ~= nil) and am.offsetX or 136, (am.offsetY ~= nil) and am.offsetY or 226
        end,
        setPos = function(x, y)
            Azaath.db.ammo.offsetX = x
            Azaath.db.ammo.offsetY = y
        end,
        getSize = function()
            local sz = (Azaath.db.ammo and Azaath.db.ammo.size) or 44
            local fontSize = max(9, floor(sz * 0.25 + 0.5))
            local pillH = fontSize + 6
            return sz, sz + pillH - floor(sz * 0.16 + 0.5)
        end,
        setSize = function(w, h)
            local sz = max(28, min(72, floor(max(w, h * 0.85) + 0.5)))
            Azaath.db.ammo.size = sz
        end,
        wSpec = { label = "Tamanho do Ícone", min = 28, max = 72, step = 1,
                  get = function() return (Azaath.db.ammo and Azaath.db.ammo.size) or 44 end,
                  set = function(v) Azaath.db.ammo.size = v end },
        extraSpec = { label = "Alerta de Munição Baixa", min = 0, max = 200, step = 5,
                      get = function() return (Azaath.db.ammo and Azaath.db.ammo.lowThreshold) or 50 end,
                      set = function(v) Azaath.db.ammo.lowThreshold = v end },
        getScale = function() return (Azaath.db.ammo and Azaath.db.ammo.scale) or 1 end,
        setScale = function(s) Azaath.db.ammo.scale = s end,
        apply = ApplyAmmoFrame,
        reset = function()
            ResetPath("ammo")
            ApplyAmmoFrame()
        end,
    },
    {
        key = "playerCastBar",
        frameName = "AzaathUICastBarPlayer",
        label = "Conjuração (Jogador)",
        isEnabled = function() return Azaath.db.castbar and Azaath.db.castbar.player and Azaath.db.castbar.player.enabled end,
        point = "BOTTOM",
        getPos = function()
            local c = Azaath.db.castbar.player
            return c.offsetX or 0, c.offsetY or 18
        end,
        setPos = function(x, y)
            local c = Azaath.db.castbar.player
            c.customPos = false
            c.offsetX = x
            c.offsetY = y
        end,
        -- Estilo espiral: o tamanho é o diâmetro do anel (+16 px de texto embaixo)
        getSize = function()
            local c = Azaath.db.castbar.player
            if c.style ~= "bar" then
                local s = c.ringSize or 56
                return s, s + 16
            end
            return c.width or 300, c.height or 14
        end,
        setSize = function(w, h)
            local c = Azaath.db.castbar.player
            if c.style ~= "bar" then
                c.ringSize = max(32, min(200, floor(min(w, h - 16) + 0.5)))
                return
            end
            c.width = max(120, min(600, floor(w + 0.5)))
            c.height = max(6, min(36, floor(h + 0.5)))
        end,
        wSpec = { label = "Largura (barra) / Diâmetro (espiral)", min = 32, max = 600, step = 2,
                  get = function()
                      local c = Azaath.db.castbar.player
                      if c.style ~= "bar" then return c.ringSize or 56 end
                      return c.width or 300
                  end,
                  set = function(v)
                      local c = Azaath.db.castbar.player
                      if c.style ~= "bar" then c.ringSize = max(32, min(200, v)) else c.width = max(120, v) end
                  end },
        hSpec = { label = "Altura (barra)", min = 6, max = 36, step = 1,
                  get = function() return Azaath.db.castbar.player.height or 14 end,
                  set = function(v) Azaath.db.castbar.player.height = v end },
        getScale = function() return Azaath.db.castbar.player.scale or 1 end,
        setScale = function(s) Azaath.db.castbar.player.scale = s end,
        apply = ApplyCastBar,
        reset = function() ResetPath("castbar.player"); ApplyCastBar() end,
    },
    {
        key = "targetCastBar",
        frameName = "AzaathUICastBarTarget",
        label = "Conjuração (Alvo)",
        isEnabled = function() return Azaath.db.castbar and Azaath.db.castbar.target and Azaath.db.castbar.target.enabled and Azaath.HideBlizzOn("targetFrame") end,
        point = "TOP",
        getPos = function()
            local c = Azaath.db.castbar.target
            return c.offsetX or 0, c.offsetY or -8
        end,
        setPos = function(x, y)
            local c = Azaath.db.castbar.target
            c.customPos = false
            c.offsetX = x
            c.offsetY = y
        end,
        getSize = function() return (Azaath.db.castbar.target.width and Azaath.db.castbar.target.width > 0) and Azaath.db.castbar.target.width or 300, Azaath.db.castbar.target.height or 12 end,
        setSize = function(w, h)
            Azaath.db.castbar.target.width = max(120, min(600, floor(w + 0.5)))
            Azaath.db.castbar.target.height = max(6, min(32, floor(h + 0.5)))
        end,
        wSpec = { label = "Largura", min = 120, max = 600, step = 5,
                  get = function() return (Azaath.db.castbar.target.width and Azaath.db.castbar.target.width > 0) and Azaath.db.castbar.target.width or 300 end,
                  set = function(v) Azaath.db.castbar.target.width = v end },
        hSpec = { label = "Altura", min = 6, max = 32, step = 1,
                  get = function() return Azaath.db.castbar.target.height or 12 end,
                  set = function(v) Azaath.db.castbar.target.height = v end },
        getScale = function() return Azaath.db.castbar.target.scale or 1 end,
        setScale = function(s) Azaath.db.castbar.target.scale = s end,
        apply = ApplyCastBar,
        reset = function() ResetPath("castbar.target"); ApplyCastBar() end,
    },
    {
        key = "blizzMainBar",
        frameName = "AzaathUIBlizzMainBar",
        label = "Barra Blizzard (Completa)",
        getLabel = function()
            if BlizzDetached() then return "Barra 1 + Arte (Blizzard)" end
            return "Barra Blizzard (Completa)"
        end,
        point = "BOTTOM",
        getPos = function()
            local b1 = Azaath.db.actionbars and Azaath.db.actionbars.bar1 or {}
            return b1.offsetX or 0, b1.offsetY or 0
        end,
        setPos = function(x, y)
            Azaath.db.actionbars.bar1 = Azaath.db.actionbars.bar1 or {}
            Azaath.db.actionbars.bar1.customPos = false
            Azaath.db.actionbars.bar1.offsetX = x
            Azaath.db.actionbars.bar1.offsetY = y
        end,
        getSize = function()
            if Azaath.BlizzBar and Azaath.BlizzBar.GetSize then
                return Azaath.BlizzBar.GetSize(Azaath.db.actionbars)
            end
            return 1024, 53
        end,
        setSize = function(w, h)
            local ab = Azaath.db.actionbars
            local BB = Azaath.BlizzBar
            local L = BB and BB.ComputeLayout and BB.ComputeLayout(ab)
            local rows = (L and L.rows) or 1
            local gap = (L and L.btnGap) or 6
            local padBody = (h <= 55 and rows == 1) and 8 or 10
            local padV = 9 + padBody + (rows - 1) * gap
            ab.blizzBtnSize = max(24, min(64, floor((h - padV) / rows + 0.5)))
            local L2 = BB and BB.ComputeLayout and BB.ComputeLayout(ab)
            local minW = (L2 and L2.minW) or 480
            ab.blizzWidth = max(minW, min(1400, floor(w + 0.5)))
        end,
        wSpec = { label = "Largura", min = 480, max = 1400, step = 10,
                  get = function()
                      local BB = Azaath.BlizzBar
                      local L = BB and BB.ComputeLayout and BB.ComputeLayout(Azaath.db.actionbars)
                      return (L and L.mainW) or 1024
                  end,
                  set = function(v) Azaath.db.actionbars.blizzWidth = v end },
        hSpec = { label = "Tamanho dos Botões", min = 24, max = 64, step = 1,
                  get = function()
                      local s = Azaath.db.actionbars and Azaath.db.actionbars.blizzBtnSize
                      return (s and s > 0) and s or 36
                  end,
                  set = function(v) Azaath.db.actionbars.blizzBtnSize = v end },
        extraSpec = { label = "Colunas (Botões por linha)", min = 4, max = 12, step = 1,
                      get = function()
                          local c = Azaath.db.actionbars and Azaath.db.actionbars.blizzCols
                          return (c and c > 0) and c or 12
                      end,
                      set = function(v) Azaath.db.actionbars.blizzCols = v end },
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return Azaath.IsBlizzBars and Azaath.IsBlizzBars() and ab and ab.enabled and Azaath.HideBlizzOn("actionBars")
                and not BlizzDetached()
        end,
        minScale = 0.5,
        maxScale = 2.0,
        getScale = function() return (Azaath.db.actionbars and Azaath.db.actionbars.scale) or 1 end,
        setScale = function(s)
            Azaath.db.actionbars.scale = max(0.5, min(2.0, s))
        end,
        apply = ApplyActionBars,
        reset = function()
            local d = Azaath.defaults.actionbars or {}
            local ab = Azaath.db.actionbars
            ab.scale = d.scale or 1
            ab.blizzWidth = d.blizzWidth or 0
            ab.blizzBtnSize = d.blizzBtnSize or 0
            ab.blizzCols = d.blizzCols or 0
            ResetPath("actionbars.bar1")
            ApplyActionBars()
        end,
    },
    BarElement(1),
    BarElement(2),
    BarElement(3),
    BarElement(4),
    BarElement(5),
    BarElement(6),
    BlizzUtilityElement("blizzMicro", "AzaathUIBlizzMicroMenu", "Micromenu", "micro"),
    BlizzUtilityElement("blizzBags", "AzaathUIBlizzBags", "Bolsas & Chaveiro", "bags"),
    BlizzXPElement(),
    BlizzCapElement("blizzCapL", "AzaathUIBlizzCapL", "Grifo / Ornamento Esquerdo"),
    BlizzCapElement("blizzCapR", "AzaathUIBlizzCapR", "Grifo / Ornamento Direito"),
    {
        key = "bagButton",
        frameName = "AzaathUIBagButton",
        label = "Mochila",
        point = "BOTTOMRIGHT",
        getPos = function()
            local bag = Azaath.db.actionbars.bag
            return bag.offsetX or -24, bag.offsetY or 30
        end,
        setPos = function(x, y)
            local bag = Azaath.db.actionbars.bag
            bag.offsetX = x
            bag.offsetY = y
        end,
        getSize = function()
            local s = Azaath.db.actionbars.bag.size or 42
            return s, s
        end,
        setSize = function(w, h)
            Azaath.db.actionbars.bag.size = max(24, min(72, floor(max(w, h) + 0.5)))
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return ab and ab.enabled and Azaath.HideBlizzOn("actionBars") and ab.bagButton
                and not (Azaath.IsBlizzBars and Azaath.IsBlizzBars())
        end,
        wSpec = { label = "Tamanho do Botão", min = 24, max = 72, step = 1,
                  get = function() return Azaath.db.actionbars.bag.size or 42 end,
                  set = function(v) Azaath.db.actionbars.bag.size = v end },
        getScale = function() return Azaath.db.actionbars.bag.scale or 1 end,
        setScale = function(s) Azaath.db.actionbars.bag.scale = s end,
        apply = ApplyActionBars,
        reset = function() ResetPath("actionbars.bag"); ApplyActionBars() end,
    },
    {
        key = "stanceBar",
        frameName = "AzaathUIStanceBar",
        label = "Barra de Postura",
        point = "BOTTOM",
        getPos = function()
            local st = Azaath.db.actionbars.stance
            return st.offsetX or 0, st.offsetY or 0
        end,
        setPos = function(x, y)
            local st = Azaath.db.actionbars.stance
            st.customPos = false
            st.offsetX = x
            st.offsetY = y
        end,
        getSize = function()
            local st = Azaath.db.actionbars.stance
            local sz = st.buttonSize or 28
            local sp = st.spacing or 3
            local n = (GetNumShapeshiftForms and GetNumShapeshiftForms()) or 0
            if n <= 0 then n = 4 end
            return n * sz + (n - 1) * sp, sz
        end,
        setSize = function(w)
            local st = Azaath.db.actionbars.stance
            local sp = st.spacing or 3
            local n = (GetNumShapeshiftForms and GetNumShapeshiftForms()) or 0
            if n <= 0 then n = 4 end
            st.buttonSize = max(18, min(52, floor((w - (n - 1) * sp) / n + 0.5)))
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return ab and ab.stance and ab.stance.enabled and Azaath.HideBlizzOn("actionBars")
        end,
        wSpec = { label = "Tamanho dos Botões", min = 18, max = 52, step = 1,
                  get = function() return Azaath.db.actionbars.stance.buttonSize or 28 end,
                  set = function(v) Azaath.db.actionbars.stance.buttonSize = v end },
        getScale = function() return Azaath.db.actionbars.stance.scale or 1 end,
        setScale = function(s) Azaath.db.actionbars.stance.scale = s end,
        apply = ApplyStancePet,
        reset = function() ResetPath("actionbars.stance"); ApplyStancePet() end,
    },
    {
        key = "petBar",
        frameName = "AzaathUIPetBar",
        label = "Barra de Pet",
        point = "BOTTOM",
        getPos = function()
            local pt = Azaath.db.actionbars.pet
            return pt.offsetX or 0, pt.offsetY or 0
        end,
        setPos = function(x, y)
            local pt = Azaath.db.actionbars.pet
            pt.customPos = false
            pt.offsetX = x
            pt.offsetY = y
        end,
        getSize = function()
            local pt = Azaath.db.actionbars.pet
            local sz = pt.buttonSize or 28
            local sp = pt.spacing or 3
            return 10 * sz + 9 * sp, sz
        end,
        setSize = function(w)
            local pt = Azaath.db.actionbars.pet
            local sp = pt.spacing or 3
            pt.buttonSize = max(18, min(52, floor((w - 9 * sp) / 10 + 0.5)))
        end,
        isEnabled = function()
            local ab = Azaath.db.actionbars
            return ab and ab.pet and ab.pet.enabled and Azaath.HideBlizzOn("actionBars")
        end,
        wSpec = { label = "Tamanho dos Botões", min = 18, max = 52, step = 1,
                  get = function() return Azaath.db.actionbars.pet.buttonSize or 28 end,
                  set = function(v) Azaath.db.actionbars.pet.buttonSize = v end },
        getScale = function() return Azaath.db.actionbars.pet.scale or 1 end,
        setScale = function(s) Azaath.db.actionbars.pet.scale = s end,
        apply = ApplyStancePet,
        reset = function() ResetPath("actionbars.pet"); ApplyStancePet() end,
    },
    {
        key = "minimap",
        frameName = "AzaathUIMinimap",
        label = "Minimapa",
        isEnabled = function() return Azaath.db.minimap and Azaath.db.minimap.enabled and Azaath.db.hideBlizzard and Azaath.db.hideBlizzard.minimap end,
        point = "TOPRIGHT",
        getPos = function() return Azaath.db.minimap.offsetX or -18, Azaath.db.minimap.offsetY or -44 end,
        setPos = function(x, y)
            Azaath.db.minimap.offsetX = x
            Azaath.db.minimap.offsetY = y
        end,
        getSize = function()
            local s = Azaath.db.minimap.size or 160
            return s, s
        end,
        setSize = function(w, h)
            Azaath.db.minimap.size = max(100, min(320, floor(max(w, h) + 0.5)))
        end,
        wSpec = { label = "Tamanho", min = 100, max = 320, step = 2,
                  get = function() return Azaath.db.minimap.size or 160 end,
                  set = function(v) Azaath.db.minimap.size = v end },
        getScale = function() return Azaath.db.minimap.scale or 1 end,
        setScale = function(s) Azaath.db.minimap.scale = s end,
        apply = ApplyMinimap,
        reset = function() ResetPath("minimap"); ApplyMinimap() end,
    },
    (function()
        local function PlayerAuraElement(key, frameName, label, cfgKey, defSize, defSpacing, defPerRow, defPerCol, maxSize, maxPerRow, defDir)
            local function Cfg() return Azaath.db.auras[cfgKey] end
            return {
                key = key,
                frameName = frameName,
                label = label,
                isEnabled = function()
                    local au = Azaath.db.auras
                    return au and au[cfgKey] and au[cfgKey].enabled and Azaath.db.hideBlizzard.buffs
                end,
                point = "BOTTOM",
                getPos = function()
                    local c = Cfg()
                    if c.customPos then return c.offsetX or 0, c.offsetY or 0 end
                    local f = _G[frameName]
                    local root = Azaath.root
                    if f and root then
                        local fs, rs = f:GetEffectiveScale(), root:GetEffectiveScale()
                        local cx, cy = f:GetCenter()
                        local rl, rr, rb = root:GetLeft(), root:GetRight(), root:GetBottom()
                        if fs and fs > 0 and rs and rs > 0 and cx and cy and rl and rr and rb then
                            -- GetCenter devolve unidades do próprio quadro (escala 1.65x nos
                            -- buffs); o SetPoint do contêiner usa unidades do root, então
                            -- converte por fs/rs (antes a conta misturava os dois espaços)
                            local ratio = fs / rs
                            local rx = (rl + rr) / 2
                            local halfH = (f:GetHeight() or 0) / 2 * ratio
                            return floor(cx * ratio - rx + 0.5),
                                   floor((cy - halfH) * ratio - rb + 0.5)
                        end
                    end
                    return c.offsetX or 0, c.offsetY or 0
                end,
                setPos = function(x, y)
                    local c = Cfg()
                    c.customPos = true
                    c.offsetX = x
                    c.offsetY = y
                end,
                getSize = function()
                    local c = Cfg()
                    local sz, sp = c.size or defSize, c.spacing or defSpacing
                    local pr, pc = c.perRow or defPerRow, c.perCol or defPerCol
                    return pr * sz + (pr - 1) * sp, pc * (sz + sp + 11) - sp
                end,
                setSize = function(w)
                    local c = Cfg()
                    local pr, sp = c.perRow or defPerRow, c.spacing or defSpacing
                    c.size = max(18, min(maxSize, floor((w - (pr - 1) * sp) / pr + 0.5)))
                end,
                wSpec = { label = "Tamanho dos Ícones", min = 18, max = maxSize, step = 1,
                          get = function() return Cfg().size or defSize end,
                          set = function(v) Cfg().size = v end },
                hSpec = { label = "Espaçamento", min = 1, max = 14, step = 1,
                          get = function() return Cfg().spacing or defSpacing end,
                          set = function(v) Cfg().spacing = v end },
                extraSpec = { label = "Ícones por Linha", min = 1, max = maxPerRow, step = 1,
                              get = function() return Cfg().perRow or defPerRow end,
                              set = function(v) Cfg().perRow = v end },
                extra2Spec = { label = "Ícones por Coluna", min = 1, max = 20, step = 1,
                               get = function() return Cfg().perCol or defPerCol end,
                               set = function(v) Cfg().perCol = v end },
                dirSpec = {
                    label = "Crescimento",
                    options = {
                        { value = "ltr", label = "Esq > Dir" },
                        { value = "rtl", label = "Dir > Esq" },
                    },
                    get = function() return Cfg().growDir or defDir end,
                    set = function(v) Cfg().growDir = v end,
                },
                getScale = function() return Cfg().scale or 1 end,
                setScale = function(s) Cfg().scale = s end,
                apply = ApplyAuras,
                reset = function() ResetPath("auras." .. cfgKey); ApplyAuras() end,
            }
        end
        return PlayerAuraElement("playerBuffs", "AzaathUIPlayerBuffs", "Buffs do Jogador", "playerBuffs", 24, 6, 10, 4, 54, 20, "rtl"),
               PlayerAuraElement("playerDebuffs", "AzaathUIPlayerDebuffs", "Debuffs do Jogador", "playerDebuffs", 28, 4, 10, 2, 56, 16, "ltr")
    end)(),
    {
        key = "partyFrames",
        frameName = "AzaathUIPartyContainer",
        label = "Quadros de Grupo",
        isEnabled = function() return Azaath.db.party and Azaath.db.party.enabled and Azaath.db.hideBlizzard and Azaath.db.hideBlizzard.partyFrames end,
        point = "TOPLEFT",
        getPos = function() return Azaath.db.party.offsetX or 28, Azaath.db.party.offsetY or -130 end,
        setPos = function(x, y)
            Azaath.db.party.offsetX = x
            Azaath.db.party.offsetY = y
        end,
        getSize = function()
            local p = Azaath.db.party
            return p.width or 200, 4 * (p.spacing or 42)
        end,
        setSize = function(w, h)
            Azaath.db.party.width = max(100, min(360, floor(w + 0.5)))
            Azaath.db.party.spacing = max(24, min(80, floor(h / 4 + 0.5)))
        end,
        wSpec = { label = "Largura", min = 100, max = 360, step = 5,
                  get = function() return Azaath.db.party.width or 200 end,
                  set = function(v) Azaath.db.party.width = v end },
        hSpec = { label = "Altura da Barra de Vida", min = 3, max = 20, step = 1,
                  get = function() return Azaath.db.party.barHeight or 5 end,
                  set = function(v) Azaath.db.party.barHeight = v end },
        extraSpec = { label = "Espaçamento entre Membros", min = 24, max = 80, step = 1,
                      get = function() return Azaath.db.party.spacing or 42 end,
                      set = function(v) Azaath.db.party.spacing = v end },
        getScale = function() return Azaath.db.party.scale or 1 end,
        setScale = function(s) Azaath.db.party.scale = s end,
        apply = ApplyParty,
        reset = function() ResetPath("party"); ApplyParty() end,
    },
    {
        key = "questTracker",
        frameName = "AzaathUIQuestTracker",
        label = "Rastreador de Missões",
        isEnabled = function() return Azaath.db.questtracker and Azaath.db.questtracker.enabled and Azaath.db.hideBlizzard and Azaath.db.hideBlizzard.questTracker end,
        point = "TOPRIGHT",
        getPos = function()
            local qt = Azaath.db.questtracker
            if qt.customPos then return qt.offsetX or -8, qt.offsetY or -250 end
            local f = _G.AzaathUIQuestTracker
            if f and f:GetTop() and Azaath.root:GetTop() then
                local sc = f:GetEffectiveScale() / Azaath.root:GetEffectiveScale()
                return qt.offsetX or -8, floor((f:GetTop() - Azaath.root:GetTop() / sc) + 0.5)
            end
            return qt.offsetX or -8, -250
        end,
        setPos = function(x, y)
            local qt = Azaath.db.questtracker
            qt.customPos = true
            qt.offsetX = x
            qt.offsetY = y
        end,
        getSize = function()
            local qt = Azaath.db.questtracker
            local f = _G.AzaathUIQuestTracker
            local fh = (f and f:IsShown() and f:GetHeight()) or 0
            return qt.width or 270, (fh > 20) and floor(fh + 0.5) or (qt.maxHeight or 420)
        end,
        setSize = function(w, h)
            Azaath.db.questtracker.width = max(180, min(450, floor(w + 0.5)))
            Azaath.db.questtracker.maxHeight = max(120, min(700, floor(h + 0.5)))
        end,
        wSpec = { label = "Largura", min = 180, max = 450, step = 5,
                  get = function() return Azaath.db.questtracker.width or 270 end,
                  set = function(v) Azaath.db.questtracker.width = v end },
        hSpec = { label = "Altura Máxima", min = 120, max = 700, step = 10,
                  get = function() return Azaath.db.questtracker.maxHeight or 420 end,
                  set = function(v) Azaath.db.questtracker.maxHeight = v end },
        getScale = function() return Azaath.db.questtracker.scale or 1 end,
        setScale = function(s) Azaath.db.questtracker.scale = s end,
        apply = ApplyQuestTracker,
        reset = function() ResetPath("questtracker"); ApplyQuestTracker() end,
    },
    {
        key = "microMenu",
        frameName = "AzaathUIMicroMenu",
        label = "Micro Menu (Utilidades)",
        point = "BOTTOMRIGHT",
        getPos = function()
            local m = Azaath.db.micromenu
            return (m and m.offsetX ~= nil) and m.offsetX or -16,
                   (m and m.offsetY ~= nil) and m.offsetY or 14
        end,
        setPos = function(x, y)
            Azaath.db.micromenu.anchor = "BOTTOMRIGHT"
            Azaath.db.micromenu.offsetX = x
            Azaath.db.micromenu.offsetY = y
        end,
        getSize = function()
            local m = Azaath.db.micromenu
            local mm = Azaath:GetModule("MicroMenu")
            local n = (mm and mm.GetButtonCount and mm:GetButtonCount()) or 13
            local sz, sp = m.buttonSize or 26, m.spacing or 5
            return n * sz + (n - 1) * sp, sz
        end,
        setSize = function(w)
            local m = Azaath.db.micromenu
            local mm = Azaath:GetModule("MicroMenu")
            local n = (mm and mm.GetButtonCount and mm:GetButtonCount()) or 13
            local sp = m.spacing or 5
            m.buttonSize = max(14, min(44, floor((w - (n - 1) * sp) / n + 0.5)))
        end,
        isEnabled = function()
            return Azaath.db.micromenu and Azaath.db.micromenu.enabled and not Azaath.IsBlizzBars()
        end,
        wSpec = { label = "Tamanho dos Botões", min = 14, max = 44, step = 1,
                  get = function() return Azaath.db.micromenu.buttonSize or 26 end,
                  set = function(v) Azaath.db.micromenu.buttonSize = v end },
        extraSpec = { label = "Espaçamento", min = 1, max = 12, step = 1,
                      get = function() return Azaath.db.micromenu.spacing or 5 end,
                      set = function(v) Azaath.db.micromenu.spacing = v end },
        getScale = function() return Azaath.db.micromenu.scale or 1 end,
        setScale = function(s) Azaath.db.micromenu.scale = s end,
        apply = ApplyMicroMenu,
        reset = function() ResetPath("micromenu"); ApplyMicroMenu() end,
    },
    {
        key = "dialog",
        frameName = "AzaathUIDialog",
        label = "Janela de Diálogo NPC",
        point = "RIGHT",
        getPos = function() return Azaath.db.dialog.offsetX or -57, Azaath.db.dialog.offsetY or -12 end,
        setPos = function(x, y)
            Azaath.db.dialog.offsetX = x
            Azaath.db.dialog.offsetY = y
        end,
        getSize = function()
            local w = Azaath.db.dialog.width or 500
            return w, floor(w * 800 / 698 + 0.5) -- proporção do painel Azaath
        end,
        setSize = function(w)
            Azaath.db.dialog.width = max(400, min(800, floor(w + 0.5)))
        end,
        isEnabled = function()
            return Azaath.db.dialog and Azaath.db.dialog.enabled
        end,
        wSpec = { label = "Largura da Janela", min = 400, max = 800, step = 10,
                  get = function() return Azaath.db.dialog.width or 500 end,
                  set = function(v) Azaath.db.dialog.width = v end },
        getScale = function() return Azaath.db.dialog.scale or 1 end,
        setScale = function(s) Azaath.db.dialog.scale = s end,
        apply = ApplyDialog,
        reset = function() ResetPath("dialog"); ApplyDialog() end,
    },
    {
        key = "loot",
        frameName = "AzaathUILoot",
        label = "Janela de Saque (Loot)",
        point = "CENTER",
        getPos = function() return Azaath.db.loot.offsetX or 180, Azaath.db.loot.offsetY or 20 end,
        setPos = function(x, y)
            Azaath.db.loot.offsetX = x
            Azaath.db.loot.offsetY = y
        end,
        getSize = function() return Azaath.db.loot.width or 320, 140 end,
        setSize = function(w)
            Azaath.db.loot.width = max(240, min(500, floor(w + 0.5)))
        end,
        isEnabled = function()
            return Azaath.db.loot and Azaath.db.loot.enabled
        end,
        wSpec = { label = "Largura da Janela", min = 240, max = 500, step = 10,
                  get = function() return Azaath.db.loot.width or 320 end,
                  set = function(v) Azaath.db.loot.width = v end },
        getScale = function() return Azaath.db.loot.scale or 1 end,
        setScale = function(s) Azaath.db.loot.scale = s end,
        apply = ApplyLoot,
        reset = function() ResetPath("loot"); ApplyLoot() end,
    },
    {
        key = "lootFeed",
        frameName = "AzaathUILootFeed",
        label = "Notificações de Saque",
        noResize = true,
        point = "CENTER",
        getPos = function() return Azaath.db.loot.feedX or 330, Azaath.db.loot.feedY or -60 end,
        setPos = function(x, y)
            Azaath.db.loot.feedX = x
            Azaath.db.loot.feedY = y
        end,
        getSize = function() return 300, 200 end,
        setSize = function() end,
        isEnabled = function()
            return Azaath.db.loot and Azaath.db.loot.feed
        end,
        getScale = function() return Azaath.db.loot.feedScale or 1 end,
        setScale = function(s) Azaath.db.loot.feedScale = s end,
        apply = ApplyLootFeed,
        reset = function()
            local d = Azaath.defaults.loot
            Azaath.db.loot.feedX, Azaath.db.loot.feedY, Azaath.db.loot.feedScale = d.feedX, d.feedY, d.feedScale
            ApplyLootFeed()
        end,
    },
    {
        key = "lootCelebration",
        frameName = "AzaathUILootCelebrationAnchor",
        label = "Celebrações de Saque",
        noResize = true,
        point = "CENTER",
        getPos = function()
            local lc = Azaath.db.lootCelebration or {}
            return lc.offsetX or 0, lc.offsetY or 210
        end,
        setPos = function(x, y)
            Azaath.db.lootCelebration.offsetX = x
            Azaath.db.lootCelebration.offsetY = y
        end,
        getSize = function() return 580, 250 end,
        setSize = function() end,
        isEnabled = function()
            return Azaath.db.lootCelebration and Azaath.db.lootCelebration.enabled ~= false
        end,
        getScale = function() return (Azaath.db.lootCelebration and Azaath.db.lootCelebration.scale) or 1 end,
        setScale = function(s) Azaath.db.lootCelebration.scale = s end,
        apply = function()
            local lc = Azaath:GetModule("LootCelebration")
            if lc and lc.ApplyLayout then lc:ApplyLayout() end
        end,
        reset = function()
            local d = Azaath.defaults.lootCelebration
            local lc = Azaath.db.lootCelebration
            lc.offsetX, lc.offsetY, lc.scale = d.offsetX, d.offsetY, d.scale
            local mod = Azaath:GetModule("LootCelebration")
            if mod and mod.ApplyLayout then mod:ApplyLayout() end
        end,
    },
    {
        key = "chat",
        frameName = "AzaathChatContainer",
        label = "Chat Azaath",
        point = "BOTTOMLEFT",
        getPos = function()
            local db = Azaath.db.chat or {}
            return db.offsetX or 28, db.offsetY or 48
        end,
        setPos = function(x, y)
            Azaath.db.chat.offsetX = x
            Azaath.db.chat.offsetY = y
        end,
        getSize = function()
            local db = Azaath.db.chat or {}
            return db.width or 420, db.height or 290
        end,
        setSize = function(w, h)
            Azaath.db.chat.width = max(260, min(800, floor(w + 0.5)))
            Azaath.db.chat.height = max(160, min(600, floor(h + 0.5)))
        end,
        isEnabled = function()
            return Azaath.db.chat and Azaath.db.chat.enabled
        end,
        wSpec = { label = "Largura do Chat", min = 260, max = 800, step = 10,
                  get = function() return Azaath.db.chat.width or 420 end,
                  set = function(v) Azaath.db.chat.width = v end },
        hSpec = { label = "Altura do Chat", min = 160, max = 600, step = 10,
                  get = function() return Azaath.db.chat.height or 290 end,
                  set = function(v) Azaath.db.chat.height = v end },
        getScale = function() return Azaath.db.chat.scale or 1 end,
        setScale = function(s) Azaath.db.chat.scale = s end,
        apply = function()
            local m = Azaath:GetModule("Chat")
            if m and m.ApplyLayout then m:ApplyLayout() end
        end,
        reset = function()
            local d = Azaath.defaults.chat or {}
            local db = Azaath.db.chat
            db.width = d.width or 420
            db.height = d.height or 290
            db.offsetX = d.offsetX or 28
            db.offsetY = d.offsetY or 48
            db.scale = d.scale or 1
            local m = Azaath:GetModule("Chat")
            if m and m.ApplyLayout then m:ApplyLayout() end
        end,
    },
    {
        key = "auraWatch",
        frameName = "AzaathUIAuraWatch",
        label = "AuraWatch (Classe)",
        point = "BOTTOM",
        getPos = function()
            local db = Azaath.db.aurawatch or {}
            return db.offsetX or 0, db.offsetY or 190
        end,
        setPos = function(x, y)
            Azaath.db.aurawatch.offsetX = x
            Azaath.db.aurawatch.offsetY = y
        end,
        getSize = function()
            local db = Azaath.db.aurawatch or {}
            local sz = db.size or 28
            local sp = db.spacing or 4
            return max(88, 3 * sz + 2 * sp), sz
        end,
        setSize = function(_, h)
            Azaath.db.aurawatch.size = max(18, min(64, floor(h + 0.5)))
        end,
        isEnabled = function()
            return Azaath.db.aurawatch and Azaath.db.aurawatch.enabled
        end,
        wSpec = { label = "Tamanho do Ícone", min = 18, max = 64, step = 1,
                  get = function() return Azaath.db.aurawatch.size or 28 end,
                  set = function(v) Azaath.db.aurawatch.size = v end },
        extraSpec = { label = "Espaçamento", min = 1, max = 16, step = 1,
                      get = function() return Azaath.db.aurawatch.spacing or 4 end,
                      set = function(v) Azaath.db.aurawatch.spacing = v end },
        getScale = function() return Azaath.db.aurawatch.scale or 1 end,
        setScale = function(s) Azaath.db.aurawatch.scale = s end,
        apply = function() A.Call("AuraWatch") end,
        reset = function()
            local d = Azaath.defaults.aurawatch or {}
            local db = Azaath.db.aurawatch
            db.size = d.size or 28
            db.spacing = d.spacing or 4
            db.scale = d.scale or 1
            db.offsetX = d.offsetX or 0
            db.offsetY = d.offsetY or 190
            A.Call("AuraWatch")
        end,
    },
    {
        key = "dataTexts",
        frameName = "AzaathUIDataTextBar",
        label = "Faixa de Informações",
        point = "TOPLEFT",
        getPos = function()
            local db = Azaath.db.datatexts or {}
            return db.offsetX or 18, db.offsetY or -14
        end,
        setPos = function(x, y)
            Azaath.db.datatexts.offsetX = x
            Azaath.db.datatexts.offsetY = y
        end,
        getSize = function()
            local db = Azaath.db.datatexts or {}
            return db.width or 460, db.height or 22
        end,
        setSize = function(w, h)
            Azaath.db.datatexts.width = max(180, min(1200, floor(w + 0.5)))
            Azaath.db.datatexts.height = max(16, min(40, floor(h + 0.5)))
        end,
        isEnabled = function()
            return Azaath.db.datatexts and Azaath.db.datatexts.enabled
        end,
        wSpec = { label = "Largura da Faixa", min = 180, max = 1200, step = 10,
                  get = function() return Azaath.db.datatexts.width or 460 end,
                  set = function(v) Azaath.db.datatexts.width = v end },
        hSpec = { label = "Altura da Faixa", min = 16, max = 40, step = 1,
                  get = function() return Azaath.db.datatexts.height or 22 end,
                  set = function(v) Azaath.db.datatexts.height = v end },
        getScale = function() return Azaath.db.datatexts.scale or 1 end,
        setScale = function(s) Azaath.db.datatexts.scale = s end,
        apply = function() A.Call("DataTexts") end,
        reset = function()
            local d = Azaath.defaults.datatexts or {}
            local db = Azaath.db.datatexts
            db.width = d.width or 460
            db.height = d.height or 22
            db.scale = d.scale or 1
            db.offsetX = d.offsetX or 18
            db.offsetY = d.offsetY or -14
            A.Call("DataTexts")
        end,
    },
    {
        key = "tooltipAnchor",
        frameName = "AzaathUITooltipAnchor",
        label = "Âncora do Tooltip",
        noResize = true,
        point = "BOTTOMRIGHT",
        getPos = function()
            local db = Azaath.db.tooltip or {}
            return db.offsetX or -24, db.offsetY or 90
        end,
        setPos = function(x, y)
            Azaath.db.tooltip.offsetX = x
            Azaath.db.tooltip.offsetY = y
        end,
        getSize = function() return 220, 44 end,
        setSize = function() end,
        isEnabled = function()
            local db = Azaath.db.tooltip
            return db and db.enabled and db.anchorMode == "mover"
        end,
        getScale = function() return (Azaath.db.tooltip and Azaath.db.tooltip.scale) or 1 end,
        setScale = function(s) Azaath.db.tooltip.scale = s end,
        apply = function() A.Call("Tooltip") end,
        reset = function()
            local d = Azaath.defaults.tooltip or {}
            local db = Azaath.db.tooltip
            db.offsetX = d.offsetX or -24
            db.offsetY = d.offsetY or 90
            db.scale = d.scale or 1
            A.Call("Tooltip")
        end,
    },
}

local RefreshAllHandles
local UpdateInspector
local activeFilterCat = "all"
local snapEnabled = true

-- Mapeia cada elemento do Modo de Edição para { pagina, secao } no painel /azaath (QW7)
local ELEM_CONFIG_TARGET = {
    actionBar1      = { "actionbars", "sec.barLayout" },
    actionBar2      = { "actionbars", "sec.barLayout" },
    actionBar3      = { "actionbars", "sec.barLayout" },
    actionBar4      = { "actionbars", "sec.barLayout" },
    actionBar5      = { "actionbars", "sec.barLayout" },
    actionBar6      = { "actionbars", "sec.barLayout" },
    blizzMainBar    = { "actionbars", "sec.barLayout" },
    blizzMicro      = { "actionbars", "sec.barLayout" },
    blizzBags       = { "actionbars", "sec.barLayout" },
    blizzXP         = { "actionbars", "sec.barLayout" },
    blizzCapL       = { "actionbars", "sec.barLayout" },
    blizzCapR       = { "actionbars", "sec.barLayout" },
    bagButton       = { "actionbars", "sec.barLayout" },
    stanceBar       = { "actionbars", "sec.barLayout" },
    petBar          = { "actionbars", "sec.barLayout" },
    microMenu       = { "actionbars", "sec.micromenu" },
    bdoHUD          = { "appearance", "sec.skin" },
    experienceBar   = { "appearance", "sec.skin" },
    blizzPlayer     = { "appearance", "sec.skin" },
    blizzTarget     = { "appearance", "sec.skin" },
    playerFrame     = { "appearance", "sec.skin" },
    compass         = { "map", "sec.compassMinimap" },
    minimap         = { "map", "sec.compassMinimap" },
    questTracker    = { "map", "sec.questTrackerNav" },
    targetFrame     = { "unitframes", "sec.targetFrame" },
    playerBuffs     = { "unitframes", "sec.playerAuras" },
    playerDebuffs   = { "unitframes", "sec.playerAuras" },
    petFrame        = { "unitframes", "sec.petAmmo" },
    ammoFrame       = { "unitframes", "sec.petAmmo" },
    partyFrames     = { "unitframes", "sec.party" },
    playerCastBar   = { "combat", "sec.castBars" },
    targetCastBar   = { "combat", "sec.castBars" },
    dialog          = { "npc", "sec.dialog" },
    loot            = { "loot", "sec.lootWindow" },
    lootFeed        = { "loot", "sec.lootWindow" },
    lootCelebration = { "loot", "sec.lootCelebration" },
    chat            = { "inventory", "sec.chat" },
    auraWatch       = { "unitframes", "sec.playerAuras" },
    dataTexts       = { "appearance", "sec.datatexts" },
    tooltipAnchor   = { "appearance", "sec.tooltip" },
}

local function ApplyHandleFocusFade(focused)
    for _, h in ipairs(handles) do
        if h:IsShown() then
            if focused and h ~= focused then
                h:SetAlpha(0.38)
            else
                h:SetAlpha(1)
            end
        end
    end
end

local function OpenElementConfig(elem)
    local target = elem and ELEM_CONFIG_TARGET[elem.key]
    M:ToggleEditMode(false)
    if target and U.OpenSection then
        U.OpenSection(target[1], target[2])
    else
        U.Open()
    end
end

local function GetElemPoint(elem)
    if elem.getPoint then return elem.getPoint() end
    return elem.point or "CENTER"
end

local function ElemFrame(elem)
    return (elem.getFrame and elem.getFrame()) or (elem.frameName and _G[elem.frameName])
end

local function SyncHandle(h)
    local elem = h.elem
    local catOk = (activeFilterCat == "all") or (not Azaath.Movers) or (Azaath.Movers.GetCategory(elem.key) == activeFilterCat)
    if h.sessionHidden or not catOk or (elem.isEnabled and not elem.isEnabled()) then
        h:Hide()
        return
    end
    h:Show()

    local w, ht = elem.getSize()
    local sc = elem.getScale() or 1
    local f = ElemFrame(elem)
    local cx, cy
    if f then
        cx, cy = f:GetCenter()
    end

    local c = Azaath.colors
    local active = (selectedElem == elem) or h.isHovered or h.isDragging

    h:ClearAllPoints()
    local ew = editorFrame and editorFrame:GetWidth()
    if not ew or ew <= 0 then ew = UIParent:GetWidth() or 1920 end
    local eh = editorFrame and editorFrame:GetHeight()
    if not eh or eh <= 0 then eh = UIParent:GetHeight() or 1080 end
    local isOverlay = (elem.key == "dialog" or elem.key == "loot" or elem.key == "lootFeed" or elem.key == "lootCelebration")
    if f and cx and cy and editorFrame then
        local ratio = f:GetEffectiveScale() / editorFrame:GetEffectiveScale()
        local fw = (f:GetWidth() or w) * ratio
        local fh = (f:GetHeight() or ht) * ratio
        if ((elem.key == "dialog" or elem.key == "loot") and not f:IsShown()) or elem.key == "lootCelebration" then
            -- Janelas modais fechadas e âncora de celebração ficam como barra compacta até passar o mouse/selecionar
            fh = active and (ht * ratio) or 22
        end
        local hw, hh = max(28, fw), max(18, fh)
        h:SetWidth(hw)
        h:SetHeight(hh)
        local hx = (hw <= ew) and max(hw / 2, min(ew - hw / 2, cx * ratio)) or (ew / 2)
        local hy = (hh <= eh) and max(hh / 2, min(eh - hh / 2, cy * ratio)) or (eh / 2)
        h:SetPoint("CENTER", editorFrame, "BOTTOMLEFT", hx, hy)
    else
        local pt = GetElemPoint(elem)
        local ox, oy = elem.getPos()
        h:SetWidth(max(28, w * sc))
        h:SetHeight(max(18, ht * sc))
        h:SetPoint(pt, Azaath.root, pt, ox * sc, oy * sc)
        if Azaath.ClampToScreen then Azaath.ClampToScreen(h) end
    end

    local lvl = h.isDragging and 55 or ((selectedElem == elem) and 45 or (h.isHovered and 35 or (isOverlay and 12 or 20)))
    h:SetFrameLevel(lvl)
    if h.pill then h.pill:SetFrameLevel(lvl + 6) end
    if h.grip then h.grip:SetFrameLevel(lvl + 7) end
    local label = (elem.getLabel and elem.getLabel()) or elem.label
    if active then
        h.pillTxt:SetText(format("%s  |cffe0b159%dx%d|r · |cff8ec4ff%.2fx|r", Tr(label), floor(w + 0.5), floor(ht + 0.5), sc))
    else
        h.pillTxt:SetText(Tr(label))
    end
    local pw = (h.pillTxt:GetStringWidth() or 80) + 14
    h.pill:SetWidth(max(44, pw))

    -- Para elementos pequenos (ex.: Selo de Nível, Mochila), centraliza o botão compacto fora da caixa;
    -- nos demais, o rótulo fica dentro da caixa sem interceptar o mouse (evita perda de foco ao arrastar).
    h.pill:ClearAllPoints()
    if h:GetWidth() < 80 then
        h.pill:EnableMouse(true)
        local topY = h:GetTop()
        if topY and eh and (eh - topY) < 18 then
            h.pill:SetPoint("TOP", h, "BOTTOM", 0, -1)
        else
            h.pill:SetPoint("BOTTOM", h, "TOP", 0, 1)
        end
    else
        h.pill:EnableMouse(false)
        h.pill:SetPoint("TOPLEFT", h, "TOPLEFT", 1, -1)
    end

    if selectedElem == elem then
        h:SetBackdropColor(c.accent[1], c.accent[2], c.accent[3], 0.18)
        h:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 1)
        h.pill:SetBackdropColor(0.10, 0.09, 0.05, 0.96)
        h.pill:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 1)
    elseif h.isHovered or h.isDragging then
        h:SetBackdropColor(0.10, 0.16, 0.24, 0.16)
        h:SetBackdropBorderColor(1, 0.95, 0.75, 0.95)
        h.pill:SetBackdropColor(0.10, 0.13, 0.18, 0.96)
        h.pill:SetBackdropBorderColor(1, 0.95, 0.75, 0.95)
    else
        h:SetBackdropColor(0.05, 0.08, 0.12, 0.08)
        h:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.55)
        h.pill:SetBackdropColor(0.05, 0.06, 0.08, 0.88)
        h.pill:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.65)
    end
end

RefreshAllHandles = function()
    for _, h in ipairs(handles) do
        SyncHandle(h)
    end
    if UpdateInspector then UpdateInspector() end
end

-- Elementos ancorados uns nos outros (buffs/debuffs/conjuração na vida, selo
-- na XP, rastreador no minimapa...) não podem ir junto quando um deles é
-- movido ou redimensionado: tira-se uma "foto" da posição de tela dos outros
-- e, depois da mudança, cada um que saiu do lugar tem o deslocamento desfeito.
local function ElemCenter(e)
    local f = ElemFrame(e)
    if not (f and f.GetCenter and f:IsVisible()) then return nil end
    local x, y = f:GetCenter()
    if not x then return nil end
    local s = f:GetEffectiveScale()
    if not s or s <= 0 then return nil end
    return x * s, y * s, s
end

local function SnapshotOthers(moved)
    local snap = {}
    local isTarget = moved and moved.key == "targetFrame"
    local isBlizzBar = moved and moved.key == "blizzMainBar"
    for _, e in ipairs(EDITOR_ELEMENTS) do
        local blizzModule = (e.key == "blizzMicro" or e.key == "blizzBags")
            or (e.key:sub(1, 9) == "actionBar" and e.key ~= "actionBar1")
        -- buffs/debuffs do jogador são ancorados pelo layout (quadro do jogador ou
        -- minimapa) e devem seguir quem os move: "restaurar" a posição deles vira
        -- uma posição absoluta (customPos) e prende a barra fora do lugar.
        local auraElement = (e.key == "playerBuffs" or e.key == "playerDebuffs")
        if e ~= moved and e.getPos and e.setPos and e.apply and not auraElement
            and (not e.isEnabled or e.isEnabled())
            and not (isTarget and e.key == "targetCastBar")
            and not (isBlizzBar and (e.key == "stanceBar" or e.key == "petBar" or blizzModule)) then
            local x, y = ElemCenter(e)
            if x then snap[e] = { x = x, y = y } end
        end
    end
    return snap
end

local function RestoreOthers(snap)
    if not snap then return end
    for _ = 1, 3 do -- cadeias (ex.: vida -> conjuração -> debuffs)
        local changed = false
        for e, p in pairs(snap) do
            local x, y, s = ElemCenter(e)
            if x then
                local dx, dy = (x - p.x) / s, (y - p.y) / s
                local before = math.abs(dx) + math.abs(dy)
                if math.abs(dx) > 0.5 or math.abs(dy) > 0.5 then
                    local ox, oy = e.getPos()
                    e.setPos(floor((ox or 0) - dx + 0.5), floor((oy or 0) - dy + 0.5))
                    pcall(e.apply)
                    -- elemento que não responde ao próprio deslocamento (preso
                    -- por outra regra): desfaz e não mexe mais nele nesta ação
                    local nx, ny = ElemCenter(e)
                    local after = nx and (math.abs((nx - p.x) / s) + math.abs((ny - p.y) / s)) or 0
                    if after > before * 0.5 + 1 then
                        e.setPos(ox, oy)
                        pcall(e.apply)
                        snap[e] = nil
                    else
                        changed = true
                    end
                end
            end
        end
        if not changed then break end
    end
end

-- Executa uma mudança no elemento sem arrastar os vizinhos
local function WithOthersPinned(elem, fn)
    local snap = SnapshotOthers(elem)
    fn()
    RestoreOthers(snap)
end

local function BarPanelButton(parent, label, width, onClick)
    local b = CreateStyledButton(parent, label, width, onClick)
    b:SetHeight(21)
    local basePaint = b.Paint
    b.Paint = function(hover)
        basePaint(hover)
        if b.selected and not hover then
            local c = Azaath.colors
            b:SetBackdropColor(c.accent[1] * 0.28, c.accent[2] * 0.22, c.accent[3] * 0.12, 0.95)
            b:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 1)
            b.text:SetTextColor(c.accent[1], c.accent[2], c.accent[3])
        end
    end
    b:HookScript("OnLeave", function(self) self.Paint(false) end)
    return b
end

local function BuildInspector()
    if inspectorFrame then return end
    local c = Azaath.colors

    inspectorFrame = CreateFrame("Frame", "AzaathUIEditorInspector", UIParent)
    inspectorFrame:SetWidth(330)
    inspectorFrame:SetHeight(350)
    inspectorFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -170)
    inspectorFrame:SetFrameStrata("FULLSCREEN_DIALOG")
    inspectorFrame:SetToplevel(true)
    inspectorFrame:EnableMouse(true)
    inspectorFrame:SetMovable(true)
    inspectorFrame:SetClampedToScreen(true)
    inspectorFrame:RegisterForDrag("LeftButton")
    inspectorFrame:SetScript("OnDragStart", inspectorFrame.StartMoving)
    inspectorFrame:SetScript("OnDragStop", inspectorFrame.StopMovingOrSizing)
    Panel(inspectorFrame, 0.96, 0.75)
    inspectorFrame:Hide()

    local title = CreateText(inspectorFrame, 14, c.gold)
    title:SetPoint("TOPLEFT", inspectorFrame, "TOPLEFT", 14, -12)
    title:SetText(Tr("Inspetor de Elemento"))
    inspectorFrame.title = title

    local close = CreateStyledButton(inspectorFrame, "X", 22, function()
        selectedElem = nil
        inspectorFrame:Hide()
        RefreshAllHandles()
    end)
    close:SetPoint("TOPRIGHT", inspectorFrame, "TOPRIGHT", -8, -8)

    local function MakeInspSlider(yOffset)
        local row = CreateFrame("Frame", nil, inspectorFrame)
        row:SetHeight(36)
        row:SetPoint("TOPLEFT", inspectorFrame, "TOPLEFT", 14, yOffset)
        row:SetPoint("TOPRIGHT", inspectorFrame, "TOPRIGHT", -14, yOffset)

        row.label = CreateText(row, 11)
        row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
        row.val = CreateText(row, 11, c.gold)
        row.val:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)

        local s = CreateFrame("Slider", nil, row)
        s:SetOrientation("HORIZONTAL")
        s:SetHeight(10)
        s:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -18)
        s:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -18)
        Panel(s, 0.9, 0.35)
        s:SetThumbTexture(Azaath.media.blank)
        local th = s:GetThumbTexture()
        th:SetWidth(8)
        th:SetHeight(15)
        th:SetVertexColor(c.accent[1], c.accent[2], c.accent[3])
        s:EnableMouseWheel(true)
        row.slider = s
        row.thumb = th
        return row
    end

    local sScale  = MakeInspSlider(-42)
    local sW      = MakeInspSlider(-82)
    local sH      = MakeInspSlider(-122)
    local sExtra  = MakeInspSlider(-162)
    local sExtra2 = MakeInspSlider(-202)
    local sX      = MakeInspSlider(-202)
    local sY      = MakeInspSlider(-242)

    local function MakeChoiceRow(yOffset)
        local row = CreateFrame("Frame", nil, inspectorFrame)
        row:SetHeight(26)
        row:SetPoint("TOPLEFT", inspectorFrame, "TOPLEFT", 14, yOffset)
        row:SetPoint("TOPRIGHT", inspectorFrame, "TOPRIGHT", -14, yOffset)
        row.label = CreateText(row, 11)
        row.label:SetPoint("LEFT", row, "LEFT", 0, 0)
        row.btns = {}
        for idx = 1, 2 do
            local b = BarPanelButton(row, "", 92, function(self)
                if not selectedElem or not row.spec then return end
                local elem = selectedElem
                WithOthersPinned(elem, function()
                    row.spec.set(self.optValue)
                    elem.apply()
                end)
                RefreshAllHandles()
            end)
            b:SetPoint("RIGHT", row, "RIGHT", idx == 1 and -98 or 0, 0)
            row.btns[idx] = b
        end
        row:Hide()
        return row
    end

    local dirRow = MakeChoiceRow(-282)

    local function NudgeElem(dx, dy)
        if not selectedElem or selectedElem.lockedPos then return end
        if InCombatLockdown and InCombatLockdown() then return end
        local elem = selectedElem
        local ox, oy = elem.getPos()
        WithOthersPinned(elem, function()
            elem.setPos((ox or 0) + dx, (oy or 0) + dy)
            elem.apply()
        end)
        RefreshAllHandles()
    end
    inspectorFrame.Nudge = NudgeElem

    local function AddNudgeButtons(row, axis)
        row.val:ClearAllPoints()
        row.val:SetPoint("TOPRIGHT", row, "TOPRIGHT", -44, 0)
        local plus = CreateStyledButton(row, "+", 18, function()
            local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
            if axis == "X" then NudgeElem(step, 0) else NudgeElem(0, step) end
        end)
        plus:SetHeight(15)
        plus:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 1)
        local minus = CreateStyledButton(row, "-", 18, function()
            local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
            if axis == "X" then NudgeElem(-step, 0) else NudgeElem(0, -step) end
        end)
        minus:SetHeight(15)
        minus:SetPoint("RIGHT", plus, "LEFT", -3, 0)
    end
    AddNudgeButtons(sX, "X")
    AddNudgeButtons(sY, "Y")

    local function BindRow(row, labelText, minV, maxV, stepV, fmtStr, getter, setter)
        if not getter or not setter then
            row:Hide()
            return
        end
        row:Show()
        row.updating = true
        row.label:SetText(Tr(labelText))
        row.slider:SetMinMaxValues(minV, maxV)
        row.slider:SetValueStep(stepV)
        local cur = getter() or minV
        local snapped = floor((cur - minV) / stepV + 0.5) * stepV + minV
        snapped = max(minV, min(maxV, snapped))
        row.slider:SetValue(snapped)
        row.val:SetText(format(fmtStr, snapped))
        row.updating = false

        row.slider:SetScript("OnValueChanged", function(_, v)
            if row.updating or not selectedElem then return end
            v = floor((v - minV) / stepV + 0.5) * stepV + minV
            v = max(minV, min(maxV, v))
            row.val:SetText(format(fmtStr, v))
            local elem = selectedElem
            WithOthersPinned(elem, function()
                setter(v)
                elem.apply()
            end)
            for _, h in ipairs(handles) do SyncHandle(h) end
        end)
        row.slider:SetScript("OnMouseWheel", function(self, delta)
            self:SetValue(max(minV, min(maxV, self:GetValue() + delta * stepV)))
        end)
    end

    local centerBtn = CreateStyledButton(inspectorFrame, Tr("Centralizar X"), 142, function()
        if not selectedElem then return end
        local elem = selectedElem
        local _, y = elem.getPos()
        WithOthersPinned(elem, function()
            elem.setPos(0, y)
            elem.apply()
        end)
        RefreshAllHandles()
    end)
    centerBtn:SetPoint("BOTTOMLEFT", inspectorFrame, "BOTTOMLEFT", 14, 14)

    local resetBtn = CreateStyledButton(inspectorFrame, Tr("Resetar Elemento"), 148, function()
        if not selectedElem then return end
        WithOthersPinned(selectedElem, selectedElem.reset)
        if Azaath.Movers and Azaath.Movers.ClearElement then Azaath.Movers.ClearElement(selectedElem.key) end
        RefreshAllHandles()
    end)
    resetBtn:SetPoint("BOTTOMRIGHT", inspectorFrame, "BOTTOMRIGHT", -14, 14)

    UpdateInspector = function()
        if not inspectorFrame then return end
        if not selectedElem then
            inspectorFrame:Hide()
            return
        end
        local elem = selectedElem
        title:SetText(Tr((elem.getLabel and elem.getLabel()) or elem.label))
        centerBtn.text:SetText(Tr("Centralizar X"))
        resetBtn.text:SetText(Tr("Resetar Elemento"))

        BindRow(sScale, "Escala", elem.minScale or 0.5, elem.maxScale or 2.5, 0.05, "%.2fx", elem.getScale, elem.setScale)
        if elem.wSpec and (not elem.wSpec.isEnabled or elem.wSpec.isEnabled()) then
            BindRow(sW, elem.wSpec.label, elem.wSpec.min, elem.wSpec.max, elem.wSpec.step, "%d px", elem.wSpec.get, elem.wSpec.set)
        else
            BindRow(sW, nil, 0, 1, 1, "%d", nil, nil)
        end
        if elem.hSpec and (not elem.hSpec.isEnabled or elem.hSpec.isEnabled()) then
            BindRow(sH, elem.hSpec.label, elem.hSpec.min, elem.hSpec.max, elem.hSpec.step, "%d px", elem.hSpec.get, elem.hSpec.set)
        else
            BindRow(sH, nil, 0, 1, 1, "%d", nil, nil)
        end
        if elem.extraSpec and (not elem.extraSpec.isEnabled or elem.extraSpec.isEnabled()) then
            BindRow(sExtra, elem.extraSpec.label, elem.extraSpec.min, elem.extraSpec.max, elem.extraSpec.step, "%d", elem.extraSpec.get, elem.extraSpec.set)
        else
            BindRow(sExtra, nil, 0, 1, 1, "%d", nil, nil)
        end
        local hasExtra2 = elem.extra2Spec and (not elem.extra2Spec.isEnabled or elem.extra2Spec.isEnabled())
        if hasExtra2 then
            BindRow(sExtra2, elem.extra2Spec.label, elem.extra2Spec.min, elem.extra2Spec.max, elem.extra2Spec.step, "%d", elem.extra2Spec.get, elem.extra2Spec.set)
        else
            BindRow(sExtra2, nil, 0, 1, 1, "%d", nil, nil)
        end
        local yShift = hasExtra2 and -40 or 0
        sX:ClearAllPoints()
        sX:SetPoint("TOPLEFT", inspectorFrame, "TOPLEFT", 14, -202 + yShift)
        sX:SetPoint("TOPRIGHT", inspectorFrame, "TOPRIGHT", -14, -202 + yShift)
        sY:ClearAllPoints()
        sY:SetPoint("TOPLEFT", inspectorFrame, "TOPLEFT", 14, -242 + yShift)
        sY:SetPoint("TOPRIGHT", inspectorFrame, "TOPRIGHT", -14, -242 + yShift)
        dirRow:ClearAllPoints()
        dirRow:SetPoint("TOPLEFT", inspectorFrame, "TOPLEFT", 14, -282 + yShift)
        dirRow:SetPoint("TOPRIGHT", inspectorFrame, "TOPRIGHT", -14, -282 + yShift)

        BindRow(sX, "Posição Horizontal (X)", -1600, 1600, 1, "%d px",
            function() local x = elem.getPos(); return x end,
            function(v) local _, y = elem.getPos(); elem.setPos(v, y) end)
        BindRow(sY, "Posição Vertical (Y)", -1600, 1600, 1, "%d px",
            function() local _, y = elem.getPos(); return y end,
            function(v) local x = elem.getPos(); elem.setPos(x, v) end)

        local function BindChoiceRow(row, spec)
            if spec and (not spec.isEnabled or spec.isEnabled()) then
                row.spec = spec
                row.label:SetText(Tr(spec.label))
                local cur = spec.get()
                for idx = 1, 2 do
                    local opt = spec.options[idx]
                    local b = row.btns[idx]
                    b.optValue = opt.value
                    b.text:SetText(Tr(opt.label))
                    b.selected = (cur == opt.value)
                    b.Paint(false)
                end
                row:Show()
                return true
            end
            row.spec = nil
            row:Hide()
            return false
        end

        local hasDir = BindChoiceRow(dirRow, elem.dirSpec)
        inspectorFrame:SetHeight(350 + (hasExtra2 and 40 or 0) + (hasDir and 32 or 0))

        inspectorFrame:Show()
    end
end

--------------------------------------------------------------------------------
-- Painel de barras do Modo de Edição: quantidade (1 a 4) e orientação.
-- Fica preso ao editor para você ver o efeito na hora — o menu /azaath cobre
-- a tela e não deixa acompanhar a mudança. Os botões por linha de cada barra
-- ficam no Inspetor, ao clicar na barra.
--------------------------------------------------------------------------------
local function SyncBarPanel()
    if not barPanel then return end
    if not editorFrame or not editorFrame:IsShown() then barPanel:Hide(); return end
    local ab = Azaath.db and Azaath.db.actionbars
    if not ab then barPanel:Hide(); return end
    barPanel:Show()
    -- repinta só quando a escolha muda (não atropela o realce do mouse)
    for i = 1, 4 do
        local b = barPanel.countBtns[i]
        local sel = ((ab.bars or 3) == i)
        if b.selected ~= sel then
            b.selected = sel
            b.Paint(false)
        end
    end

    if Azaath.IsBlizzBars and Azaath.IsBlizzBars() then
        -- A réplica Blizzard só tem uma direção; a opção útil aqui é acoplar
        -- ou separar os módulos (barras 1-4, micromenu e bolsas) e escolher 0-2 barras de utilidades.
        barPanel.dirLabel:Hide()
        barPanel.hBtn:Hide()
        barPanel.vBtn:Hide()
        barPanel.attachLabel:Show()
        barPanel.attachOn:Show()
        barPanel.attachOff:Show()
        barPanel.utilLabel:Show()
        local utilCount = math.max(0, math.min(2, ab.blizzUtilBars or 0))
        for i, b in ipairs(barPanel.utilBtns or {}) do
            b:Show()
            local sel = ((i - 1) == utilCount)
            if b.selected ~= sel then
                b.selected = sel
                b.Paint(false)
            end
        end
        barPanel:SetHeight(136)
        barPanel.hint:ClearAllPoints()
        barPanel.hint:SetPoint("TOPLEFT", barPanel, "TOPLEFT", 12, -116)
        local attached = (ab.blizzAttached ~= false)
        if barPanel.attachOn.selected ~= attached then
            barPanel.attachOn.selected = attached
            barPanel.attachOn.Paint(false)
        end
        if barPanel.attachOff.selected ~= (not attached) then
            barPanel.attachOff.selected = not attached
            barPanel.attachOff.Paint(false)
        end
        barPanel.hint:SetText(Tr(attached
            and "Acoplado: a barra inteira se move junto."
            or "Separado: arraste cada módulo no editor."))
    else
        barPanel.attachLabel:Hide()
        barPanel.attachOn:Hide()
        barPanel.attachOff:Hide()
        barPanel.utilLabel:Hide()
        for _, b in ipairs(barPanel.utilBtns or {}) do b:Hide() end
        barPanel:SetHeight(108)
        barPanel.hint:ClearAllPoints()
        barPanel.hint:SetPoint("TOPLEFT", barPanel, "TOPLEFT", 12, -88)
        barPanel.dirLabel:Show()
        barPanel.hBtn:Show()
        barPanel.vBtn:Show()
        local vert = (ab.orientation == "vertical")
        if barPanel.hBtn.selected ~= (not vert) then
            barPanel.hBtn.selected = not vert
            barPanel.hBtn.Paint(false)
        end
        if barPanel.vBtn.selected ~= vert then
            barPanel.vBtn.selected = vert
            barPanel.vBtn.Paint(false)
        end
        barPanel.hint:SetText(Tr("Botões por linha e total de botões: use o Inspetor."))
    end

    -- barra selecionada que deixou de existir: fecha o Inspetor
    if selectedElem and selectedElem.isEnabled and not selectedElem.isEnabled() then
        selectedElem = nil
        if inspectorFrame then inspectorFrame:Hide() end
    end
end

local function BuildBarPanel()
    if barPanel or not editorFrame then return end
    local c = Azaath.colors

    local p = CreateFrame("Frame", "AzaathUIBarEditor", editorFrame)
    p:SetSize(278, 108)
    p:SetPoint("TOPLEFT", editorFrame, "TOPLEFT", 18, -18)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", p.StopMovingOrSizing)
    Panel(p, 0.96, 0.7)
    barPanel = p

    local title = CreateText(p, 13, c.gold)
    title:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -8)
    p.title = title

    local function Label(text, y)
        local fs = CreateText(p, 11, c.cream)
        fs:SetPoint("TOPLEFT", p, "TOPLEFT", 12, y)
        fs:SetText(text)
        return fs
    end

    p.barsLabel = Label("Barras", -32)
    p.countBtns = {}
    for i = 1, 4 do
        local b = BarPanelButton(p, tostring(i), 38, function()
            local ab = Azaath.db.actionbars
            if (ab.bars or 3) ~= i then
                ab.bars = i
                ApplyActionBars()
                SyncBarPanel()
            end
        end)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", 76 + (i - 1) * 42, -28)
        p.countBtns[i] = b
    end

    p.dirLabel = Label("Direção", -62)
    local hBtn = BarPanelButton(p, "Horizontal", 86, function()
        local ab = Azaath.db.actionbars
        if ab.orientation ~= "horizontal" then
            ab.orientation = "horizontal"
            ApplyActionBars()
            SyncBarPanel()
        end
    end)
    hBtn:SetPoint("TOPLEFT", p, "TOPLEFT", 76, -58)
    local vBtn = BarPanelButton(p, "Vertical", 74, function()
        local ab = Azaath.db.actionbars
        if ab.orientation ~= "vertical" then
            ab.orientation = "vertical"
            ApplyActionBars()
            SyncBarPanel()
        end
    end)
    vBtn:SetPoint("TOPLEFT", p, "TOPLEFT", 166, -58)
    p.hBtn, p.vBtn = hBtn, vBtn

    -- Barra Blizzard: acoplar tudo (como sempre) ou soltar os módulos.
    p.attachLabel = Label("Acoplar", -62)
    local function SetAttached(value)
        local ab = Azaath.db.actionbars
        if (ab.blizzAttached ~= false) == value then return end
        ab.blizzAttached = value
        if Azaath.BlizzBar then
            local fn = value and Azaath.BlizzBar.AttachModules or Azaath.BlizzBar.DetachModules
            if fn then fn() end
        end
        ApplyActionBars()
        SyncBarPanel()
        RefreshAllHandles()
    end
    local attachOn = BarPanelButton(p, "Ativado", 86, function() SetAttached(true) end)
    attachOn:SetPoint("TOPLEFT", p, "TOPLEFT", 76, -58)
    local attachOff = BarPanelButton(p, "Desativado", 86, function() SetAttached(false) end)
    attachOff:SetPoint("TOPLEFT", p, "TOPLEFT", 166, -58)
    p.attachOn, p.attachOff = attachOn, attachOff

    p.utilLabel = Label("Utilidades", -92)
    p.utilBtns = {}
    for idx = 0, 2 do
        local b = BarPanelButton(p, tostring(idx), 38, function()
            local ab = Azaath.db.actionbars
            if (ab.blizzUtilBars or 0) ~= idx then
                ab.blizzUtilBars = idx
                ApplyActionBars()
                SyncBarPanel()
                RefreshAllHandles()
            end
        end)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", 76 + idx * 42, -88)
        p.utilBtns[#p.utilBtns + 1] = b
    end

    p.hint = CreateText(p, 9, c.dim)
    p.hint:SetPoint("TOPLEFT", p, "TOPLEFT", 12, -88)
    p.Localize = function()
        p.title:SetText(Tr("Barras de Ação"))
        p.barsLabel:SetText(Tr("Barras"))
        p.dirLabel:SetText(Tr("Direção"))
        p.attachLabel:SetText(Tr("Acoplar"))
        p.utilLabel:SetText(Tr("Utilidades"))
        hBtn.text:SetText(Tr("Horizontal"))
        vBtn.text:SetText(Tr("Vertical"))
        attachOn.text:SetText(Tr("Ativado"))
        attachOff.text:SetText(Tr("Desativado"))
        p.hint:SetText(Tr("Botões por linha: use o Inspetor."))
    end
    p.Localize()
end

local function CreateElementHandle(elem)
    local c = Azaath.colors
    local h = CreateFrame("Button", nil, editorFrame)
    h:SetFrameStrata("DIALOG")
    h:SetFrameLevel(20)
    h:EnableMouse(true)
    h:EnableMouseWheel(true)
    h:RegisterForDrag("LeftButton")
    Azaath.SetBackdrop(h, GetBackdrop())
    h.elem = elem

    -- Botão compacto de arrastar e editar acoplado diretamente ao elemento
    local pill = CreateFrame("Button", nil, h)
    pill:SetHeight(16)
    pill:SetWidth(90)
    pill:SetPoint("TOPLEFT", h, "TOPLEFT", 1, -1)
    pill:SetFrameLevel(h:GetFrameLevel() + 6)
    pill:EnableMouse(true)
    pill:EnableMouseWheel(true)
    pill:RegisterForDrag("LeftButton")
    pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Azaath.SetBackdrop(pill, GetBackdrop())
    h.pill = pill

    local pillTxt = CreateText(pill, 10, c.cream)
    pillTxt:SetPoint("CENTER", pill, "CENTER", 0, 0)
    pillTxt:SetJustifyH("CENTER")
    h.pillTxt = pillTxt

    -- Alça de redimensionamento no canto inferior direito (◢)
    local grip = CreateFrame("Button", nil, h)
    grip:SetWidth(16)
    grip:SetHeight(16)
    grip:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -1, 1)
    grip:SetFrameLevel(h:GetFrameLevel() + 7)
    grip:EnableMouse(not elem.noResize)
    grip:RegisterForDrag("LeftButton")
    if elem.noResize then grip:Hide() end
    h.grip = grip

    -- textura do próprio jogo (o caractere "◢" virava quadrado na fonte)
    local gripTxt = grip:CreateTexture(nil, "OVERLAY")
    gripTxt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    gripTxt:SetSize(14, 14)
    gripTxt:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -1, 1)
    gripTxt:SetVertexColor(c.gold[1], c.gold[2], c.gold[3])
    gripTxt.SetTextColor = gripTxt.SetVertexColor

    local function StopMoveDrag()
        if not h.isDragging and not h.mouseArmed then return end
        h.isDragging = false
        h.mouseArmed = false
        h:SetScript("OnUpdate", nil)
        h.pinSnap = nil
        if Azaath.Movers then
            Azaath.Movers.HideGuides()
            local ox, oy = elem.getPos()
            local pt = Azaath.Movers.QuadrantPoint(ElemFrame(elem) or h)
            Azaath.Movers.SavePosition(elem.key, ox, oy, pt)
        end
        if gridFrame then gridFrame:SetAlpha(0.55) end
        ApplyHandleFocusFade(h:IsMouseOver() and h or nil)
        RefreshAllHandles()
    end

    local function BeginMove(requireThreshold)
        selectedElem = elem
        if elem.lockedPos then
            RefreshAllHandles()
            return
        end
        if h.isDragging or h.mouseArmed then
            if not requireThreshold then h.mouseArmed = false end
            return
        end
        if gridFrame then gridFrame:SetAlpha(0.95) end
        local cx, cy = GetCursorPosition()
        h.rawStartX = cx
        h.rawStartY = cy
        local ox, oy = elem.getPos()
        local f0 = ElemFrame(elem)
        local altF0 = elem.frameName and _G[elem.frameName]
        local cdx0 = (f0 and f0._azClampDX and f0._azClampDX ~= 0 and f0._azClampDX) or (altF0 and altF0._azClampDX) or 0
        local cdy0 = (f0 and f0._azClampDY and f0._azClampDY ~= 0 and f0._azClampDY) or (altF0 and altF0._azClampDY) or 0
        h.origX = ox + cdx0
        h.origY = oy + cdy0
        h.pinSnap = SnapshotOthers(elem)
        h.mouseArmed = requireThreshold and true or false
        h.isDragging = true
        h:SetScript("OnUpdate", function(s)
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                StopMoveDrag()
                return
            end
            local nx, ny = GetCursorPosition()
            if s.mouseArmed then
                if math.abs(nx - s.rawStartX) < 2 and math.abs(ny - s.rawStartY) < 2 then
                    return
                end
                s.mouseArmed = false
            end
            local f = ElemFrame(elem)
            local altF = elem.frameName and _G[elem.frameName]
            local eff = (f and f:GetEffectiveScale()) or (Azaath.root:GetEffectiveScale() * (elem.getScale() or 1))
            if not eff or eff <= 0 then eff = 1 end
            local dx = (nx - s.rawStartX) / eff
            local dy = (ny - s.rawStartY) / eff
            local tx = floor(s.origX + dx + 0.5)
            local ty = floor(s.origY + dy + 0.5)
            elem.setPos(tx, ty)
            elem.apply()
            local cdx = (f and f._azClampDX and f._azClampDX ~= 0 and f._azClampDX) or (altF and altF._azClampDX) or 0
            local cdy = (f and f._azClampDY and f._azClampDY ~= 0 and f._azClampDY) or (altF and altF._azClampDY) or 0
            if cdx ~= 0 or cdy ~= 0 then
                local tx2 = floor(tx + cdx + 0.5)
                local ty2 = floor(ty + cdy + 0.5)
                if tx2 ~= tx or ty2 ~= ty then
                    tx, ty = tx2, ty2
                    elem.setPos(tx, ty)
                    elem.apply()
                end
            end
            RestoreOthers(s.pinSnap)
            for _, oh in ipairs(handles) do SyncHandle(oh) end
            if snapEnabled and Azaath.Movers and not (IsShiftKeyDown and IsShiftKeyDown()) then
                local sdx, sdy = Azaath.Movers.Snap(s, handles, editorFrame)
                if sdx ~= 0 or sdy ~= 0 then
                    local ratio = (editorFrame and editorFrame:GetEffectiveScale() or 1) / eff
                    tx = floor(tx + sdx * ratio + 0.5)
                    ty = floor(ty + sdy * ratio + 0.5)
                    elem.setPos(tx, ty)
                    elem.apply()
                    RestoreOthers(s.pinSnap)
                    for _, oh in ipairs(handles) do SyncHandle(oh) end
                end
            elseif Azaath.Movers then
                Azaath.Movers.HideGuides()
            end
            if UpdateInspector then UpdateInspector() end
        end)
    end

    local function StartMoveDrag()
        BeginMove(false)
    end

    local function HandleMouseDown(_, btn)
        if btn == "LeftButton" then
            BeginMove(true)
        end
    end

    local function HandleMouseUp(_, btn)
        if btn == "LeftButton" then
            StopMoveDrag()
        end
    end

    local function HandleClick(_, btn)
        if btn == "RightButton" then
            if IsControlKeyDown and IsControlKeyDown() then
                WithOthersPinned(elem, elem.reset)
                if Azaath.Movers and Azaath.Movers.ClearElement then Azaath.Movers.ClearElement(elem.key) end
                RefreshAllHandles()
            elseif IsShiftKeyDown and IsShiftKeyDown() then
                h.sessionHidden = true
                if selectedElem == elem then selectedElem = nil end
                h:Hide()
                ApplyHandleFocusFade(nil)
                RefreshAllHandles()
            else
                OpenElementConfig(elem)
            end
            return
        end
        selectedElem = elem
        RefreshAllHandles()
    end

    local function HandleWheel(_, delta)
        selectedElem = elem
        local cur = elem.getScale() or 1
        local nextScale = max(elem.minScale or 0.5, min(elem.maxScale or 2.5, floor((cur + delta * 0.05) * 20 + 0.5) / 20))
        WithOthersPinned(elem, function()
            elem.setScale(nextScale)
            elem.apply()
        end)
        RefreshAllHandles()
    end

    local function HandleEnter(owner)
        h.isHovered = true
        SyncHandle(h)
        if not h.isDragging then ApplyHandleFocusFade(h) end
        if elem.lockedPos then
            ShowTooltip(owner, Tr(elem.label) .. Tr("\n• Posição fixa nesta skin\n• Canto ou Roda: Dimensionar HUD\n• Clique esquerdo: Inspetor (setas movem 1 px)\n• Clique direito: Opções · Ctrl+Direito: Resetar\n• Shift+Direito: Ocultar alça"))
        else
            ShowTooltip(owner, Tr(elem.label) .. Tr("\n• Arraste: Mover · Canto: Redimensionar\n• Roda do mouse: Escala\n• Clique esquerdo: Inspetor (setas movem 1 px)\n• Clique direito: Opções · Ctrl+Direito: Resetar\n• Shift+Direito: Ocultar alça"))
        end
    end

    local function HandleLeave()
        h.isHovered = false
        GameTooltip:Hide()
        SyncHandle(h)
        if not h.isDragging then ApplyHandleFocusFade(nil) end
    end

    -- Arrastar / clicar tanto no quadro quanto no botão acoplado move e edita o conjunto
    h:SetScript("OnDragStart", StartMoveDrag)
    h:SetScript("OnDragStop", StopMoveDrag)
    h:SetScript("OnMouseDown", HandleMouseDown)
    h:SetScript("OnMouseUp", HandleMouseUp)
    h:SetScript("OnHide", function()
        if h.isDragging or h.mouseArmed then
            h.isDragging = false
            h.mouseArmed = false
            h:SetScript("OnUpdate", nil)
            h.pinSnap = nil
        end
    end)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h:SetScript("OnClick", HandleClick)
    h:SetScript("OnMouseWheel", HandleWheel)
    h:SetScript("OnEnter", HandleEnter)
    h:SetScript("OnLeave", HandleLeave)

    pill:SetScript("OnDragStart", StartMoveDrag)
    pill:SetScript("OnDragStop", StopMoveDrag)
    pill:SetScript("OnMouseDown", HandleMouseDown)
    pill:SetScript("OnMouseUp", HandleMouseUp)
    pill:SetScript("OnClick", HandleClick)
    pill:SetScript("OnMouseWheel", HandleWheel)
    pill:SetScript("OnEnter", HandleEnter)
    pill:SetScript("OnLeave", HandleLeave)

    -- Arrastar o canto inferior direito (◢) para redimensionar
    local function StopResize(self)
        if not self.isResizing then return end
        self.isResizing = false
        h.isDragging = false
        self:SetScript("OnUpdate", nil)
        self.pinSnap = nil
        if gridFrame then gridFrame:SetAlpha(0.55) end
        ApplyHandleFocusFade(h:IsMouseOver() and h or nil)
        RefreshAllHandles()
    end

    local function StartResize(self)
        if self.isResizing then return end
        selectedElem = elem
        self.isResizing = true
        h.isDragging = true
        if gridFrame then gridFrame:SetAlpha(0.95) end
        local cx, cy = GetCursorPosition()
        self.rawStartX = cx
        self.rawStartY = cy
        self.origW, self.origH = elem.getSize()
        self.pinSnap = SnapshotOthers(elem)
        self:SetScript("OnUpdate", function(s)
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                StopResize(s)
                return
            end
            local nx, ny = GetCursorPosition()
            local f = ElemFrame(elem)
            local isScaleResize = (elem.scaleOnResize == true) or (type(elem.scaleOnResize) == "function" and elem.scaleOnResize())
            local eff = isScaleResize
                and (Azaath.root:GetEffectiveScale() or 1)
                or ((f and f:GetEffectiveScale()) or (Azaath.root:GetEffectiveScale() * (elem.getScale() or 1)))
            if not eff or eff <= 0 then eff = 1 end
            local dw = (nx - s.rawStartX) / eff
            local dh = (s.rawStartY - ny) / eff
            elem.setSize(max(16, s.origW + dw), max(6, s.origH + dh))
            elem.apply()
            RestoreOthers(s.pinSnap)
            for _, oh in ipairs(handles) do SyncHandle(oh) end
            if UpdateInspector then UpdateInspector() end
        end)
    end

    grip:SetScript("OnDragStart", StartResize)
    grip:SetScript("OnDragStop", StopResize)
    grip:SetScript("OnMouseDown", function(self, btn)
        if btn == "LeftButton" then StartResize(self) end
    end)
    grip:SetScript("OnMouseUp", function(self, btn)
        if btn == "LeftButton" then StopResize(self) end
    end)
    grip:SetScript("OnHide", function(self)
        if self.isResizing or h.isDragging then
            self.isResizing = false
            h.isDragging = false
            self:SetScript("OnUpdate", nil)
            self.pinSnap = nil
        end
    end)
    grip:SetScript("OnEnter", function(self)
        h.isHovered = true
        gripTxt:SetTextColor(1, 1, 1)
        SyncHandle(h)
        ShowTooltip(self, Tr("Arraste para redimensionar ") .. Tr(elem.label))
    end)
    grip:SetScript("OnLeave", function()
        h.isHovered = false
        gripTxt:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
        GameTooltip:Hide()
        SyncHandle(h)
    end)

    return h
end

local function BuildEditor()
    if editorFrame then return end
    local c = Azaath.colors

    editorFrame = CreateFrame("Frame", "AzaathUIEditor", UIParent)
    editorFrame:SetAllPoints(UIParent)
    editorFrame:SetFrameStrata("DIALOG")
    editorFrame:Hide()
    tinsert(UISpecialFrames, "AzaathUIEditor")

    -- Grade de alinhamento opcional
    gridFrame = CreateFrame("Frame", nil, editorFrame)
    gridFrame:SetAllPoints(editorFrame)
    gridFrame:SetFrameLevel(1)
    gridFrame:SetAlpha(0.55)
    local cols, rows = 32, 18
    gridFrame.vLines, gridFrame.hLines = {}, {}
    for i = 1, cols - 1 do
        local line = gridFrame:CreateTexture(nil, "BACKGROUND")
        line:SetTexture(Azaath.media.blank)
        local isCenter = (i == cols / 2)
        line:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], isCenter and 0.45 or 0.10)
        line:SetWidth(isCenter and 2 or 1)
        gridFrame.vLines[i] = line
    end
    for j = 1, rows - 1 do
        local line = gridFrame:CreateTexture(nil, "BACKGROUND")
        line:SetTexture(Azaath.media.blank)
        local isCenter = (j == rows / 2)
        line:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], isCenter and 0.45 or 0.10)
        line:SetHeight(isCenter and 2 or 1)
        gridFrame.hLines[j] = line
    end

    -- Barra de controle móvel (inicia no centro para não cobrir Bússola/Alvo no topo)
    local banner = CreateFrame("Frame", nil, editorFrame)
    banner:SetWidth(760)
    banner:SetHeight(86)
    banner:SetPoint("CENTER", editorFrame, "CENTER", 0, 50)
    banner:SetFrameStrata("FULLSCREEN_DIALOG")
    banner:SetClampedToScreen(true)
    banner:EnableMouse(true)
    banner:SetMovable(true)
    banner:RegisterForDrag("LeftButton")
    banner:SetScript("OnDragStart", banner.StartMoving)
    banner:SetScript("OnDragStop", banner.StopMovingOrSizing)
    Panel(banner, 0.96, 0.8)

    local function LayoutGrid()
        local sw = (editorFrame and editorFrame:GetWidth()) or UIParent:GetWidth() or 1920
        local sh = (editorFrame and editorFrame:GetHeight()) or UIParent:GetHeight() or 1080
        for i, line in ipairs(gridFrame.vLines) do
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", gridFrame, "TOPLEFT", (sw / cols) * i, 0)
            line:SetPoint("BOTTOMLEFT", gridFrame, "BOTTOMLEFT", (sw / cols) * i, 0)
        end
        for j, line in ipairs(gridFrame.hLines) do
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", gridFrame, "TOPLEFT", 0, -(sh / rows) * j)
            line:SetPoint("TOPRIGHT", gridFrame, "TOPRIGHT", 0, -(sh / rows) * j)
        end
        banner:SetScale(min(1, max(0.5, (sw - 20) / 760)))
    end
    editorFrame.LayoutGrid = LayoutGrid
    LayoutGrid()

    local bTitle = CreateText(banner, 14, c.gold)
    bTitle:SetPoint("TOPLEFT", banner, "TOPLEFT", 14, -10)

    local bSub = CreateText(banner, 10, c.dim)
    bSub:SetPoint("TOPLEFT", bTitle, "BOTTOMLEFT", 0, -2)

    local doneBtn = CreateStyledButton(banner, "Concluir", 92, function()
        M:ToggleEditMode(false)
    end)
    doneBtn:SetPoint("TOPRIGHT", banner, "TOPRIGHT", -12, -12)

    local cfgBtn = CreateStyledButton(banner, "Menu /azaath", 94, function()
        M:ToggleEditMode(false)
        M:Open()
    end)
    cfgBtn:SetPoint("RIGHT", doneBtn, "LEFT", -6, 0)

    local resetAllBtn = CreateStyledButton(banner, "Resetar Tudo", 100, function()
        M:ResetAllElements()
    end)
    resetAllBtn:SetPoint("RIGHT", cfgBtn, "LEFT", -6, 0)

    local gridBtn = CreateStyledButton(banner, "Grade", 64, function()
        if gridFrame:IsShown() then gridFrame:Hide() else gridFrame:Show() end
    end)
    gridBtn:SetPoint("RIGHT", resetAllBtn, "LEFT", -6, 0)

    local snapBtn = BarPanelButton(banner, "Imã", 62, function(self)
        snapEnabled = not snapEnabled
        self.selected = snapEnabled
        self.Paint(self:IsMouseOver())
        if not snapEnabled and Azaath.Movers then Azaath.Movers.HideGuides() end
    end)
    snapBtn:SetHeight(24)
    snapBtn.selected = snapEnabled
    snapBtn.Paint(false)
    snapBtn:SetPoint("RIGHT", gridBtn, "LEFT", -6, 0)

    -- Faixa inferior do banner: filtro por categoria + seletor de contexto
    local CAT_LABELS = {
        all = "Tudo", hud = "HUD", bars = "Barras",
        units = "Unidades", world = "Mundo", windows = "Janelas",
    }
    local catBtns = {}
    local catOrder = (Azaath.Movers and Azaath.Movers.CATEGORIES) or { "all" }
    local prevCat
    for _, cat in ipairs(catOrder) do
        local cb = BarPanelButton(banner, Tr(CAT_LABELS[cat] or cat), 68, function()
            activeFilterCat = cat
            for _, b in ipairs(catBtns) do
                b.selected = (b.cat == activeFilterCat)
                b.Paint(b:IsMouseOver())
            end
            ApplyHandleFocusFade(nil)
            RefreshAllHandles()
        end)
        cb.cat = cat
        cb.selected = (cat == activeFilterCat)
        cb.Paint(false)
        if prevCat then
            cb:SetPoint("LEFT", prevCat, "RIGHT", 4, 0)
        else
            cb:SetPoint("BOTTOMLEFT", banner, "BOTTOMLEFT", 12, 10)
        end
        catBtns[#catBtns + 1] = cb
        prevCat = cb
    end

    local CTX_LABELS = {
        auto = "Contexto: Auto", solo = "Contexto: Solo",
        party = "Contexto: Grupo", raid = "Contexto: Raide", pvp = "Contexto: PvP",
    }
    local ctxBtn = CreateStyledButton(banner, "Contexto: Auto", 148, function(self)
        local list = (Azaath.Movers and Azaath.Movers.CONTEXTS) or { "auto" }
        local cur = (Azaath.db and Azaath.db.layoutContext) or "auto"
        local nxt = list[1]
        for i, v in ipairs(list) do
            if v == cur then nxt = list[(i % #list) + 1]; break end
        end
        if Azaath.db then Azaath.db.layoutContext = nxt end
        if Azaath.Movers then Azaath.Movers.ApplyContext() end
        self.text:SetText(Tr(CTX_LABELS[nxt] or nxt))
        RefreshAllHandles()
    end)
    ctxBtn:SetHeight(21)
    ctxBtn:SetPoint("BOTTOMRIGHT", banner, "BOTTOMRIGHT", -12, 10)

    -- textos no idioma do painel (refeitos a cada abertura)
    local function LocalizeBanner()
        bTitle:SetText(Tr("MODO DE EDIÇÃO AZAATHUI"))
        bSub:SetText(Tr("Arraste = Mover · Canto = Redimensionar · Roda = Escala · Clique = Ajuste Fino"))
        doneBtn.text:SetText(Tr("Concluir"))
        cfgBtn.text:SetText(Tr("Menu /azaath"))
        resetAllBtn.text:SetText(Tr("Resetar Tudo"))
        gridBtn.text:SetText(Tr("Grade"))
        snapBtn.text:SetText(Tr("Imã"))
        for _, cb in ipairs(catBtns) do
            cb.text:SetText(Tr(CAT_LABELS[cb.cat] or cb.cat))
        end
        local curCtx = (Azaath.db and Azaath.db.layoutContext) or "auto"
        ctxBtn.text:SetText(Tr(CTX_LABELS[curCtx] or curCtx))
    end

    BuildInspector()
    BuildBarPanel()

    for i, elem in ipairs(EDITOR_ELEMENTS) do
        handles[i] = CreateElementHandle(elem)
    end

    local EDITABLE_MODULES = {
        "Experience", "UnitFrames", "PetFrame", "AmmoFrame", "BDOHUD", "CastBar", "Auras", "AuraWatch", "StancePetBars", "PartyFrames", "MicroMenu", "Chat",
    }

    local syncAcc = 0
    editorFrame:SetScript("OnUpdate", function(_, elapsed)
        syncAcc = syncAcc + (elapsed or 0)
        if syncAcc >= 0.15 then
            syncAcc = 0
            for _, h in ipairs(handles) do
                if not h.isDragging then
                    SyncHandle(h)
                end
            end
            SyncBarPanel()
        end
    end)

    editorFrame:SetScript("OnSizeChanged", function()
        LayoutGrid()
        if editorFrame:IsShown() then RefreshAllHandles() end
    end)

    editorFrame:SetScript("OnShow", function()
        LocalizeBanner()
        if barPanel and barPanel.Localize then barPanel.Localize() end
        LayoutGrid()
        if gridFrame then gridFrame:SetAlpha(0.55) end
        for _, h in ipairs(handles) do
            h.sessionHidden = nil
            h:SetAlpha(1)
        end
        for _, mName in ipairs(EDITABLE_MODULES) do
            local mod = Azaath:GetModule(mName)
            if mod and mod.SetEditing then mod:SetEditing(true) end
        end
        RefreshAllHandles()
        SyncBarPanel()
    end)
    editorFrame:SetScript("OnHide", function()
        for _, mName in ipairs(EDITABLE_MODULES) do
            local mod = Azaath:GetModule(mName)
            if mod and mod.SetEditing then mod:SetEditing(false) end
        end
        if inspectorFrame then inspectorFrame:Hide() end
        if barPanel then barPanel:Hide() end
        selectedElem = nil
        -- o que foi mexido vira o preset da skin atual
        if Azaath.SaveLayoutProfile then pcall(Azaath.SaveLayoutProfile) end
    end)

    -- Nudge por setas do teclado (±1 px, Shift ±10 px) quando há elemento selecionado
    editorFrame:EnableKeyboard(true)
    if editorFrame.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
        pcall(editorFrame.SetPropagateKeyboardInput, editorFrame, true)
    end
    editorFrame:SetScript("OnKeyDown", function(self, key)
        if not self:IsShown() then return end
        if InCombatLockdown and InCombatLockdown() then return end
        if self.SetPropagateKeyboardInput then
            pcall(self.SetPropagateKeyboardInput, self, true)
        end
        if _G.GetCurrentKeyBoardFocus and _G.GetCurrentKeyBoardFocus() then return end
        if selectedElem and inspectorFrame and inspectorFrame.Nudge then
            local step = (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1
            if key == "LEFT" then inspectorFrame.Nudge(-step, 0)
            elseif key == "RIGHT" then inspectorFrame.Nudge(step, 0)
            elseif key == "UP" then inspectorFrame.Nudge(0, step)
            elseif key == "DOWN" then inspectorFrame.Nudge(0, -step)
            end
        end
    end)

    -- Fecha automaticamente ao entrar em combate para não manipular frames seguros
    Azaath.SafeRegister(editorFrame, "PLAYER_REGEN_DISABLED")
    editorFrame:SetScript("OnEvent", function(self, ev)
        if ev == "PLAYER_REGEN_DISABLED" and self:IsShown() then
            M:ToggleEditMode(false)
        end
    end)
end

Azaath:RegisterAccent(function(r, g, b)
    if inspectorFrame then
        for _, child in ipairs({ inspectorFrame:GetChildren() }) do
            if child.thumb then child.thumb:SetVertexColor(r, g, b) end
        end
    end
    if barPanel and barPanel:IsShown() then
        for _, b in ipairs(barPanel.countBtns or {}) do
            if b.selected and b.Paint then b.Paint(false) end
        end
        for _, b in ipairs(barPanel.utilBtns or {}) do
            if b.selected and b.Paint then b.Paint(false) end
        end
        for _, b in ipairs({ barPanel.hBtn, barPanel.vBtn, barPanel.attachOn, barPanel.attachOff }) do
            if b and b.selected and b.Paint then b.Paint(false) end
        end
    end
    if editorFrame and editorFrame:IsShown() and RefreshAllHandles then
        RefreshAllHandles()
    end
end)

function M:ResetAllElements()
    for _, elem in ipairs(EDITOR_ELEMENTS) do
        if elem.reset then elem.reset() end
    end
    if Azaath.Movers and Azaath.Movers.ClearContext then
        Azaath.Movers.ClearContext(Azaath.Movers.ActiveContext())
    end
    RefreshAllHandles()
    if U.RefreshVisible then U.RefreshVisible() end
end

function M:ToggleEditMode(forceState)
    BuildEditor()
    local show = forceState
    if show == nil then show = not editorFrame:IsShown() end
    if show then
        U.Hide()
        editorFrame:Show()
    else
        editorFrame:Hide()
    end
end

--------------------------------------------------------------------------------
-- API do módulo
--------------------------------------------------------------------------------
function M:Open()
    if editorFrame and editorFrame:IsShown() then editorFrame:Hide() end
    U.Open()
end

function M:OnScaleChanged()
    if U.ApplyWindowScale then U.ApplyWindowScale() end
    if editorFrame then
        if editorFrame.LayoutGrid then editorFrame.LayoutGrid() end
        if editorFrame:IsShown() then RefreshAllHandles() end
    end
end

function M:Toggle()
    if U.IsShown() then U.Hide() else self:Open() end
end

function M:OnEnable()
    U.Migrate()
    local ab = Azaath.db and Azaath.db.actionbars
    local cleaned = false
    -- Limpeza única dos elementos que haviam ficado empilhados no centro na versão anterior do editor
    if Azaath.db and not Azaath.db.editorFixedV3 then
        Azaath.db.editorFixedV3 = true
        if ab then
            for _, k in ipairs({ "bar1", "bar2", "bar3", "bar4", "stance", "pet" }) do
                if ab[k] then
                    ab[k].customPos = false
                    ab[k].offsetX = 0
                    ab[k].offsetY = 0
                end
            end
            cleaned = true
        end
        if Azaath.db.castbar and Azaath.db.castbar.player then
            Azaath.db.castbar.player.offsetX = 0
            Azaath.db.castbar.player.offsetY = 18
            ApplyCastBar()
        end
        if Azaath.db.auras and Azaath.db.auras.playerDebuffs then
            Azaath.db.auras.playerDebuffs.offsetX = 0
            Azaath.db.auras.playerDebuffs.offsetY = 18
            ApplyAuras()
        end
    end
    if Azaath.db and not Azaath.db.blizzBarFixedV1 then
        Azaath.db.blizzBarFixedV1 = true
        if Azaath.IsBlizzBars and Azaath.IsBlizzBars() and ab then
            for _, k in ipairs({ "stance", "pet" }) do
                if ab[k] and type(ab[k].offsetY) == "number" and ab[k].offsetY < -10 then
                    ab[k].offsetX = 0
                    ab[k].offsetY = 0
                    cleaned = true
                end
            end
        end
    end
    if cleaned then
        ApplyActionBars()
        ApplyStancePet()
    end
    U.CreateOptionsStub()
    if Azaath.Movers and Azaath.Movers.RegisterElements then
        Azaath.Movers.RegisterElements(EDITOR_ELEMENTS)
    end
end
