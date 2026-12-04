--[[----------------------------------------------------------------------------
    AzaathUI - Modules/SheetDrops.lua
    Quinta aba do Santuário ("Drops"): ESPÓLIO
      * Arte nova (1920x1080): busca, escopo e origens na primeira linha;
        nível e raridade na segunda; árvore de categorias à esquerda;
        grade 3x4 de cartas no centro; à direita, direto sobre o fundo,
        o card do item + ONDE OBTER + CHANCE DE DROP (sem moldura).
      * O card do item lê o tooltip do cliente (dano/armadura, atributos,
        efeitos, vínculo, requisito e preço de venda).
      * O Provador 3D continua disponível: o botão no rodapé do card abre o
        palco do modelo entre a lista reduzida (1 coluna) e o card de detalhes.
------------------------------------------------------------------------------]]

local ADDON_NAME, Azaath = ...
local M = Azaath:NewModule("SheetDrops")

local _G = _G
local ipairs, pairs, pcall, tonumber, tostring = ipairs, pairs, pcall, tonumber, tostring
local min, max, floor, ceil, abs, format = math.min, math.max, math.floor, math.ceil, math.abs, string.format

local ART_W, ART_H = 1920, 1080
local MEDIA_ROOT   = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"
local SHEET_MEDIA  = MEDIA_ROOT .. "Sheet\\"
local INV_MEDIA    = MEDIA_ROOT .. "Inventory\\"
local UF_MEDIA     = MEDIA_ROOT .. "UnitFrames\\"

local C = {
    CYAN    = { 0.38, 0.90, 0.98 },
    AZAATH   = { 0.30, 0.85, 1.00 },
    GOLD    = { 0.94, 0.78, 0.38 },
    GOLD_HI = { 1.00, 0.88, 0.56 },
    CREAM   = { 0.95, 0.93, 0.85 },
    TEXT_HI = { 0.82, 0.89, 0.94 },
    MUTED   = { 0.68, 0.76, 0.82 },
    DIM     = { 0.50, 0.58, 0.64 },
    GREEN   = { 0.32, 0.92, 0.48 },
}

C.cyan, C.cyanHi = C.CYAN, { 0.86, 0.96, 1.00 }
C.gold, C.goldHi, C.cream = C.GOLD, C.GOLD_HI, C.CREAM

local QUALITY_COLORS = {
    [0] = { 0.62, 0.62, 0.62 },
    [1] = { 0.95, 0.95, 0.95 },
    [2] = { 0.18, 0.96, 0.34 },
    [3] = { 0.22, 0.66, 1.00 },
    [4] = { 0.78, 0.44, 1.00 },
    [5] = { 1.00, 0.58, 0.12 },
}

local QUALITY_NAMES = {
    [0] = "Comum",
    [1] = "Comum",
    [2] = "Incomum",
    [3] = "Raro",
    [4] = "Épico",
    [5] = "Lendário",
}

local ORIGIN_FILTERS = {
    { key = 0, text = "Todas Origens",  pt = "Todas Origens",  en = "All Sources",  w = 152 },
    { key = 1, text = "Mundo Aberto",   pt = "Mundo Aberto",   en = "Open World",   w = 150 },
    { key = 2, text = "Masmorra/Raide", pt = "Masmorra/Raide", en = "Dungeon/Raid", w = 172 },
    { key = 4, text = "Craftável",      pt = "Craftável",      en = "Craftable",    w = 126 },
    { key = 8, text = "Quests",         pt = "Quests",         en = "Quests",       w = 70 },
}

local LEVEL_FILTERS = {
    { key = "all",   text = "Nv: Todos", pt = "Nv: Todos", en = "Lv: All", w = 142 },
    { key = "1-20",  text = "1–20",      w = 86 },
    { key = "21-40", text = "21–40",     w = 96 },
    { key = "41-59", text = "41–59",     w = 96 },
    { key = "60",    text = "60",        w = 66 },
}

local QUALITY_FILTERS = {
    { q = 0, text = "Todas",    pt = "Todas",    en = "All",       gem = "GemTrivial", col = { 0.78, 0.84, 0.88 }, w = 106 },
    { q = 2, text = "Incomum+", pt = "Incomum+", en = "Uncommon+", gem = "GemEasy",    col = { 0.28, 0.94, 0.44 }, w = 132 },
    { q = 3, text = "Raro+",    pt = "Raro+",    en = "Rare+",     gem = "GemTrivial", col = { 0.28, 0.68, 1.00 }, tint = { 0.25, 0.68, 1.00 }, w = 106 },
    { q = 4, text = "Épico",    pt = "Épico",    en = "Epic",      gem = "GemTrivial", col = { 0.80, 0.48, 1.00 }, tint = { 0.80, 0.42, 1.00 }, w = 104 },
}

-- Atlas de CraftFrames / CraftRings (idêntico a Professions.lua)
local ATLAS = {
    CardN      = { file = "CraftFrames", x = 290, y = 1,   w = 286, h = 366, pad = 10, m = { 40, 40, 40, 40 } },
    CardA      = { file = "CraftFrames", x = 1,   y = 1,   w = 287, h = 367, pad = 10, m = { 40, 40, 40, 40 } },
    CardAFlare = { file = "CraftFrames", x = 893, y = 1,   w = 123, h = 101, add = true, cy = 40 },
    WideN      = { file = "CraftFrames", x = 578, y = 1,   w = 312, h = 121, pad = 10, m = { 30, 26, 30, 26 } },
    WideA      = { file = "CraftFrames", x = 578, y = 124, w = 313, h = 121, pad = 10, m = { 30, 26, 30, 26 } },
    WideAFlare = { file = "CraftFrames", x = 1,   y = 370, w = 115, h = 83,  add = true, cy = 39 },
    Search     = { file = "CraftFrames", x = 533, y = 469, w = 432, h = 87,  pad = 6,  m = { 38, 0, 38, 0 } },
    PillN      = { file = "CraftFrames", x = 187, y = 470, w = 180, h = 54,  pad = 5,  m = { 22, 0, 22, 0 } },
    PillA      = { file = "CraftFrames", x = 1,   y = 455, w = 184, h = 60,  pad = 7,  m = { 24, 0, 24, 0 } },
    BtnGold    = { file = "CraftFrames", x = 578, y = 247, w = 301, h = 118, pad = 10, m = { 56, 0, 56, 0 } },
    BtnDark    = { file = "CraftFrames",   x = 578, y = 367, w = 240, h = 100, pad = 4,  m = { 24, 24, 24, 24 } },
    BtnSquare  = { file = "CraftFrames",   x = 893, y = 104, w = 100, h = 100, pad = 4,  m = { 24, 24, 24, 24 } },
    DropPanel  = { file = "DropAtlasOuro", x = 10,  y = 10,  w = 595, h = 205, pad = 4,  m = { 64, 44, 64, 44 } },
    DropWide   = { file = "DropAtlasOuro", x = 10,  y = 235, w = 595, h = 233, pad = 4,  m = { 62, 46, 62, 46 } },
    DropSquare = { file = "DropAtlasOuro", x = 10,  y = 490, w = 251, h = 251, pad = 4,  m = { 38, 38, 38, 38 } },
    DropBtn    = { file = "DropAtlasOuro", x = 285, y = 490, w = 305, h = 87,  pad = 4,  m = { 82, 0,  82, 0  } },
    Diamond    = { file = "CraftFrames", x = 995, y = 104, w = 25,  h = 26 },
    RingBronze = { file = "CraftRings",  x = 643, y = 1,   w = 350, h = 351 },
    RingDark   = { file = "CraftRings",  x = 643, y = 354, w = 280, h = 279 },
    RingSmall  = { file = "CraftRings",  x = 643, y = 635, w = 127, h = 130 },
    StarGold   = { file = "CraftRings",  x = 925, y = 354, w = 95,  h = 94 },
    GemEasy    = { file = "CraftRings",  x = 61,  y = 643, w = 57,  h = 67 },
    GemTrivial = { file = "CraftRings",  x = 831, y = 635, w = 56,  h = 68 },
}

-- Ordem das células em SkillsIcons.tga (8 por linha, 128 px)
local SKL_ICON = {}
for i, k in ipairs({
    "sword", "great", "dagger", "axe", "axe2", "mace", "mace2", "bow",
    "gun", "thrown", "fist", "shield", "spear", "staff", "crossbow", "wand",
    "claw", "pick", "pan", "hook", "cross", "flask", "hammer", "leaf",
    "needle", "gear", "crystal", "hide", "key", "horseshoe", "book", "armor", "star",
}) do
    SKL_ICON[k] = i - 1
end

local MAX_CARDS = 12 -- 3 cols x 4 rows (expandido) ou 1 col x 4 rows (com Provador 3D)
local TREE_W, TREE_ROW_H, TREE_ROWS = 290, 30, 25 -- árvore de categorias (Azaath.ItemCats)
local MAX_SRCS  = 3  -- cartões de fonte visíveis por página no Códice (com rolagem)

local U = {
    offset      = 0,
    srcOffset   = 0,
    query       = "",
    zoneOnly    = false,
    armor       = "all",
    slot        = "all",
    cat         = "weapon.1h", -- ramo escolhido na árvore de categorias
    expanded    = { weapon = true, ["weapon.1h"] = true }, -- ramos abertos
    treeOff     = 0,
    counts      = {},      -- itens por ramo, com os outros filtros aplicados
    origin      = 0,
    level       = "all",
    minQuality  = 0,
    selectedID  = nil,
    showTryOn   = false,
    sortMode    = "chance",
    detailOff   = 0,
    onlyPiece   = false,
    modelFacing = 0,
    lastList    = {},
    lastTotal   = 0,
    cards       = {},
    srcs        = {},
    btns        = {},
    fonts       = {},
    animWidgets = {},
}

local H = {}
local scanTip
local requestedIDs = {}

--------------------------------------------------------------------------------
-- Utilitários de Dados, Áudio & Interpolação
--------------------------------------------------------------------------------
local function Safe(fn, ...)
    if not fn then return end
    local ok, a, b, c, d, e, f, g, h, i, j = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h, i, j end
end

local function Damp(a, b, k, dt)
    return a + (b - a) * (1 - k ^ dt)
end

local function PlayClick()
    if Azaath.PlaySound then Safe(Azaath.PlaySound, "igMainMenuOptionCheckBoxOn") end
end

local function RegHover(w, kind)
    w.hoverKind = kind
    w.hoverT = 0
    w.isHovered = false
    w.forceAnimDirty = true
    U.animWidgets[#U.animWidgets + 1] = w
    return w
end

local function GetItemMeta(itemID, fallbackQuality)
    local name, link, quality, iLevel, reqLevel, itemType, itemSubType, _, equipLoc, icon
    if _G.C_Item and _G.C_Item.GetItemInfo then
        name, link, quality, iLevel, reqLevel, itemType, itemSubType, _, equipLoc, icon = Safe(_G.C_Item.GetItemInfo, itemID)
    elseif _G.GetItemInfo then
        name, link, quality, iLevel, reqLevel, itemType, itemSubType, _, equipLoc, icon = Safe(_G.GetItemInfo, itemID)
    end
    if not icon then
        if _G.C_Item and _G.C_Item.GetItemIconByID then
            icon = Safe(_G.C_Item.GetItemIconByID, itemID)
        elseif _G.GetItemIcon then
            icon = Safe(_G.GetItemIcon, itemID)
        end
    end
    if not name and not requestedIDs[itemID] and _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
        requestedIDs[itemID] = true
        Safe(_G.C_Item.RequestLoadItemDataByID, itemID)
    end
    return {
        name     = name,
        link     = link,
        quality  = quality or fallbackQuality or 1,
        iLevel   = iLevel,
        reqLevel = reqLevel,
        type     = itemType,
        subType  = itemSubType,
        slot     = equipLoc and _G[equipLoc] or nil,
        equipLoc = equipLoc,
        icon     = icon or "Interface\\Icons\\INV_Misc_QuestionMark",
    }
end

-- Shift+clique: põe o link do item no chat. Sem item em cache monta o link
-- pelo ID; com a caixa do chat fechada, abre a caixa já com o link.
local function LinkItemToChat(entry)
    if not entry or not entry.id then return end
    local meta = GetItemMeta(entry.id, entry.quality)
    local link = meta.link
    if not link then
        local q = QUALITY_COLORS[meta.quality] or QUALITY_COLORS[1]
        local hex = q and format("%02x%02x%02x", floor(q[1] * 255), floor(q[2] * 255), floor(q[3] * 255)) or "ffffff"
        link = format("|cff%s|Hitem:%d::::::::|h[%s]|h|r", hex, entry.id, meta.name or entry.name or ("item " .. entry.id))
    end
    local active = _G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow()
    if active and _G.ChatEdit_InsertLink and _G.ChatEdit_InsertLink(link) then return end
    if _G.ChatFrame_OpenChat then
        _G.ChatFrame_OpenChat(link)
    elseif _G.ChatFrameUtil and _G.ChatFrameUtil.OpenChat then
        _G.ChatFrameUtil.OpenChat(link)
    elseif _G.ChatEdit_InsertLink then
        _G.ChatEdit_InsertLink(link)
    end
end

-- Nome do item no idioma do Azaath: o nome do próprio cliente quando o cliente está nesse idioma
-- (sempre o mais atual); senão o do banco (pt-BR ou inglês, escolhido pelo ItemDrops).
local function ItemName(entry, meta)
    local idr = Azaath:GetModule("ItemDrops")
    local pt = idr and idr.IsPt and idr.IsPt()
    local loc = GetLocale and GetLocale() or ""
    if meta and meta.name and ((pt and loc == "ptBR") or (not pt and loc == "enUS")) then return meta.name end
    if entry and idr and idr.DisplayName then return idr:DisplayName(entry) end
    return (entry and entry.name) or (meta and meta.name) or ""
end

local function ScanItemStats(itemID)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "AzaathUIDropsScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanTip:ClearLines()
    if scanTip.SetItemByID then
        Safe(scanTip.SetItemByID, scanTip, itemID)
    else
        Safe(scanTip.SetHyperlink, scanTip, "item:" .. itemID)
    end
    local lines = {}
    local n = scanTip:NumLines() or 0
    for i = 2, min(n, 22) do
        local fs = _G["AzaathUIDropsScanTipTextLeft" .. i]
        local txt = fs and fs:GetText()
        if txt and txt ~= "" then
            local r, g, b = fs:GetTextColor()
            lines[#lines + 1] = { text = txt, r = r or 0.9, g = g or 0.9, b = b or 0.9 }
        end
    end
    return lines
end

-- fonte sem posição: nome da masmorra/raide (zona do AreaTable, traduzida pelo cliente) quando conhecido
local function SourcePlace(src)
    if src.area and _G.C_Map and _G.C_Map.GetAreaInfo then
        local name = Safe(_G.C_Map.GetAreaInfo, src.area)
        if type(name) == "string" and name ~= "" then return Azaath.L("Masmorra / Raide  ·  ", "Dungeon / Raid  ·  ") .. name end
    end
    return Azaath.L("Masmorra / Raide", "Dungeon / Raid")
end

local function MapName(mapID)
    if not mapID or mapID == 0 then return Azaath.L("Masmorra / Raide", "Dungeon / Raid") end
    if _G.C_Map and _G.C_Map.GetMapInfo then
        local info = Safe(_G.C_Map.GetMapInfo, mapID)
        if info and info.name then return info.name end
    end
    return Azaath.L("Mapa ", "Map ") .. mapID
end

local STAT_NAMES = {
    armor = "Armadura", str = "Força", agi = "Agilidade", sta = "Vigor",
    int = "Intelecto", spi = "Espírito", ap = "Poder de Ataque", rap = "Atq. Distância",
    sp = "Poder Mágico", heal = "Cura", crit = "% Crítico", scrit = "% Crít. Mágico",
    hit = "% Acerto", shit = "% Ac. Mágico", dodge = "% Esquiva", parry = "% Aparo",
    block = "% Bloqueio", def = "Defesa", mpr = "Mana/5s", hpr = "Vida/5s",
}

local function FormatFallbackStats(statsStr, inline)
    if not statsStr or statsStr == "" then return nil end
    local pt = Azaath.IsPT()
    local names = pt and STAT_NAMES or {
        armor = "Armor", str = "Strength", agi = "Agility", sta = "Stamina",
        int = "Intellect", spi = "Spirit", ap = "Attack Power", rap = "Ranged AP",
        sp = "Spell Power", heal = "Healing", crit = "% Crit", scrit = "% Spell Crit",
        hit = "% Hit", shit = "% Spell Hit", dodge = "% Dodge", parry = "% Parry",
        block = "% Block", def = "Defense", mpr = "MP5", hpr = "HP5",
    }
    local out = {}
    local dmin, dmax, spd
    for tok in statsStr:gmatch("%S+") do
        local k, v = tok:match("^([a-z]+)(%d+)$")
        if k == "dmin" then dmin = tonumber(v)
        elseif k == "dmax" then dmax = tonumber(v)
        elseif k == "speed" then spd = tonumber(v)
        elseif k == "armor" then
            local aStr = pt and (v .. " Armadura") or (v .. " Armor")
            out[#out + 1] = inline and aStr or ("|cffffffff" .. (pt and (v .. " de Armadura") or aStr) .. "|r")
        elseif k and names[k] then
            local txt = "+" .. v .. " " .. names[k]
            out[#out + 1] = inline and txt or ("|cff32e66a" .. txt .. "|r")
        end
    end
    if dmin and dmax then
        local sStr = spd and format(pt and " (Vel. %.2fs)" or " (Spd %.2fs)", spd / 1000) or ""
        local dmg = (inline and "" or "|cffffffff") .. (pt and "Dano: " or "Damage: ") .. dmin .. "–" .. dmax .. sStr .. (inline and "" or "|r")
        table.insert(out, 1, dmg)
    end
    if #out == 0 then return nil end
    return table.concat(out, inline and " · " or "\n")
end

local INV_TO_SLOT = {
    [1] = 1, [2] = 2, [3] = 3, [5] = 5, [20] = 5, [6] = 6, [7] = 7, [8] = 8,
    [9] = 9, [10] = 10, [11] = 11, [12] = 13, [14] = 17, [16] = 15,
    [13] = 16, [17] = 16, [21] = 16, [22] = 17, [23] = 17, [15] = 18, [25] = 18, [26] = 18,
}

local function GetEquippedInSlot(entry)
    local slotID = entry and INV_TO_SLOT[entry.invType or 0]
    if not slotID or not _G.GetInventoryItemLink then return nil end
    local link = Safe(_G.GetInventoryItemLink, "player", slotID)
    if not link then return nil, slotID end
    local eqName, _, _, eqIlvl = Safe((_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo, link)
    return { link = link, name = eqName, iLvl = eqIlvl or 0 }, slotID
end

local function IsEquippable(entry)
    if not entry then return false end
    return (entry.classID == 2 or entry.classID == 4) and (entry.invType or 0) > 0
end

local function ShowItemTooltip(owner, entry)
    if not entry then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local meta = GetItemMeta(entry.id, entry.quality)
    if meta.link then
        Safe(GameTooltip.SetHyperlink, GameTooltip, meta.link)
    else
        local qc = QUALITY_COLORS[meta.quality] or QUALITY_COLORS[1]
        GameTooltip:AddLine(ItemName(entry, meta), qc[1], qc[2], qc[3])
        if (entry.iLvl or 0) > 0 or (entry.reqLevel or 0) > 0 then
            GameTooltip:AddLine(format(Azaath.L("iLvl %d · Req. Nível %d", "iLvl %d · Req. Level %d"), entry.iLvl or 0, entry.reqLevel or 0), 0.94, 0.78, 0.38)
        end
        local fb = FormatFallbackStats(entry.stats, false)
        if fb then
            for line in fb:gmatch("[^\n]+") do
                GameTooltip:AddLine(line, 1, 1, 1, true)
            end
        end
        for k, s in ipairs(entry.list or {}) do
            if k > 3 then break end
            local ch = s.vendor and Azaath.L("Loja", "Vendor") or (s.kind == "world_boe" and "BoE") or (s.chance and s.chance > 0 and format("%.1f%%", s.chance) or "?")
            GameTooltip:AddLine(format("%s (%s)", s.name, ch), 0.68, 0.74, 0.80)
        end
    end
    GameTooltip:Show()
end

--------------------------------------------------------------------------------
-- Helpers Visuais Azaath (9-Slice Esculpido, Medalhões SlotBezel & Pílulas)
--------------------------------------------------------------------------------
function H.Txt(parent, font, size, col, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font or U.fonts.B, size or 12, "")
    fs:SetShadowOffset(1.5, -1.5)
    fs:SetShadowColor(0, 0, 0, 0.94)
    fs:SetTextColor(col[1], col[2], col[3], col[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end

function H.AtlasTex(tex, key)
    local a = ATLAS[key]
    if not a then return end
    tex:SetTexture(SHEET_MEDIA .. a.file)
    tex:SetTexCoord(a.x / 1024, (a.x + a.w) / 1024, a.y / 1024, (a.y + a.h) / 1024)
    tex:SetBlendMode(a.add and "ADD" or "BLEND")
end

function H.SkillIconTex(tex, key, padPx)
    local idx = SKL_ICON[key] or SKL_ICON.star
    local u = (idx % 8) * 128 / 1024
    local v = floor(idx / 8) * 128 / 1024
    local p = (padPx or 2) / 1024
    tex:SetTexture(SHEET_MEDIA .. "SkillsIcons")
    tex:SetTexCoord(u + p, u + 128 / 1024 - p, v + p, v + 128 / 1024 - p)
end

function H.DropCatIconTex(tex, idx)
    local i = (idx or 1) - 1
    local col = i % 4
    local row = floor(i / 4)
    local p = 2 / 512
    tex:SetTexture(SHEET_MEDIA .. "DropCategoryIcons")
    tex:SetTexCoord(col * 0.25 + p, (col + 1) * 0.25 - p, row * 0.25 + p, (row + 1) * 0.25 - p)
end

local SKIN_DIAMONDS = { CardN = true, WideN = true }
function H.Skin(f, key, s, layer, sub)
    local L, SL = layer or "BACKGROUND", sub or 1
    local sk = { f = f, s = s or 1, t = {}, centerAlpha = 1 }
    for i = 1, 9 do sk.t[i] = f:CreateTexture(nil, L, nil, SL) end
    sk.dTop = f:CreateTexture(nil, "BORDER", nil, SL + 1)
    sk.dBot = f:CreateTexture(nil, "BORDER", nil, SL + 1)
    sk.flare = f:CreateTexture(nil, "OVERLAY", nil, 3)
    H.AtlasTex(sk.dTop, "Diamond"); H.AtlasTex(sk.dBot, "Diamond")

    function sk:Apply(k, noDiamonds, noFlare)
        if self.key == k and self.noDiamonds == noDiamonds and self.noFlare == noFlare then return end
        self.key, self.noDiamonds, self.noFlare = k, noDiamonds, noFlare
        local a = ATLAS[k]
        if not a then return end
        local sc, t, F = self.s, self.t, self.f
        local pad = a.pad * sc
        local ml, mt, mr, mb = a.m[1] + a.pad, a.m[2] + a.pad, a.m[3] + a.pad, a.m[4] + a.pad
        local file = SHEET_MEDIA .. a.file
        local u = { a.x, a.x + ml, a.x + a.w - mr, a.x + a.w }
        local v = { a.y, a.y + mt, a.y + a.h - mb, a.y + a.h }
        for i = 1, 9 do
            local cx, cy = (i - 1) % 3 + 1, floor((i - 1) / 3) + 1
            t[i]:SetTexture(file)
            t[i]:SetTexCoord(u[cx] / 1024, u[cx + 1] / 1024, v[cy] / 1024, v[cy + 1] / 1024)
            t[i]:ClearAllPoints()
        end
        local dl, dt, dr, db = ml * sc, mt * sc, mr * sc, mb * sc
        t[1]:SetPoint("TOPLEFT", F, "TOPLEFT", -pad, pad); t[1]:SetSize(dl, dt)
        t[3]:SetPoint("TOPRIGHT", F, "TOPRIGHT", pad, pad); t[3]:SetSize(dr, dt)
        t[7]:SetPoint("BOTTOMLEFT", F, "BOTTOMLEFT", -pad, -pad); t[7]:SetSize(dl, db)
        t[9]:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", pad, -pad); t[9]:SetSize(dr, db)
        t[2]:SetPoint("TOPLEFT", t[1], "TOPRIGHT"); t[2]:SetPoint("BOTTOMRIGHT", t[3], "BOTTOMLEFT")
        t[8]:SetPoint("TOPLEFT", t[7], "TOPRIGHT"); t[8]:SetPoint("BOTTOMRIGHT", t[9], "BOTTOMLEFT")
        t[4]:SetPoint("TOPLEFT", t[1], "BOTTOMLEFT"); t[4]:SetPoint("BOTTOMRIGHT", t[7], "TOPRIGHT")
        t[6]:SetPoint("TOPLEFT", t[3], "BOTTOMLEFT"); t[6]:SetPoint("BOTTOMRIGHT", t[9], "TOPRIGHT")
        t[5]:SetPoint("TOPLEFT", t[1], "BOTTOMRIGHT"); t[5]:SetPoint("BOTTOMRIGHT", t[9], "TOPLEFT")
        if self.alpha then
            for i = 1, 9 do t[i]:SetAlpha(i == 5 and (self.alpha * self.centerAlpha) or self.alpha) end
        elseif self.centerAlpha < 1 then
            t[5]:SetAlpha(self.centerAlpha)
        end

        local dia = (not noDiamonds) and SKIN_DIAMONDS[k] and ATLAS.Diamond
        self.dTop:SetShown(dia and true or false)
        self.dBot:SetShown(dia and true or false)
        if dia then
            local ds = max(0.55, sc)
            self.dTop:SetSize(dia.w * ds, dia.h * ds); self.dTop:ClearAllPoints(); self.dTop:SetPoint("CENTER", F, "TOP", 0, 0)
            self.dBot:SetSize(dia.w * ds, dia.h * ds); self.dBot:ClearAllPoints(); self.dBot:SetPoint("CENTER", F, "BOTTOM", 0, 0)
        end
        local fl = (not noFlare) and ATLAS[k .. "Flare"]
        self.flare:SetShown(fl and true or false)
        if fl then
            H.AtlasTex(self.flare, k .. "Flare")
            local fs = max(0.60, sc)
            self.flare:SetSize(fl.w * fs, fl.h * fs)
            self.flare:ClearAllPoints()
            self.flare:SetPoint("CENTER", F, "TOP", 0, -(fl.h / 2 - fl.cy) * fs)
        end
    end

    function sk:SetCenterAlpha(ca)
        self.centerAlpha = ca
        local baseA = self.alpha or 1
        self.t[5]:SetAlpha(baseA * ca)
    end

    function sk:SetAlpha(al)
        self.alpha = al
        for i = 1, 9 do
            self.t[i]:SetAlpha(i == 5 and (al * self.centerAlpha) or al)
        end
        if self.dTop:IsShown() then self.dTop:SetAlpha(al); self.dBot:SetAlpha(al) end
        if self.flare:IsShown() then self.flare:SetAlpha(al) end
    end

    function sk:SetColor(r, g, b, a)
        for i = 1, 9 do self.t[i]:SetVertexColor(r, g, b, a or 1) end
    end

    sk:Apply(key)
    return sk
end

function H.CircleIcon(parent, size, frameSize, ringMode, withAura)
    local fs = frameSize or size
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(fs, fs)
    holder.baseIconSize = size

    if withAura then
        holder.aura = holder:CreateTexture(nil, "BACKGROUND", nil, -1)
        holder.aura:SetTexture(SHEET_MEDIA .. "SlotAura")
        holder.aura:SetBlendMode("ADD")
        holder.aura:SetSize(fs * 1.65, fs * 1.65)
        holder.aura:SetPoint("CENTER")
        holder.aura:Hide()

        holder.wisps = holder:CreateTexture(nil, "BACKGROUND", nil, 0)
        holder.wisps:SetTexture(SHEET_MEDIA .. "SlotAuraWisps")
        holder.wisps:SetBlendMode("ADD")
        holder.wisps:SetSize(fs * 1.55, fs * 1.55)
        holder.wisps:SetPoint("CENTER")
        holder.wisps:Hide()
    end

    local sphere = holder:CreateTexture(nil, "BACKGROUND", nil, 1)
    sphere:SetTexture(INV_MEDIA .. "SlotRound")
    sphere:SetSize(size + 2, size + 2)
    sphere:SetPoint("CENTER")
    sphere:SetVertexColor(0.24, 0.30, 0.38, 1)

    local icon = holder:CreateTexture(nil, "ARTWORK", nil, 0)
    icon:SetSize(size, size)
    icon:SetPoint("CENTER")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mask = holder:CreateMaskTexture()
    local ok = pcall(mask.SetTexture, mask, INV_MEDIA .. "RoundMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    if not ok then mask:SetTexture(INV_MEDIA .. "RoundMask") end
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)

    local vig = holder:CreateTexture(nil, "ARTWORK", nil, 1)
    vig:SetTexture(SHEET_MEDIA .. "SlotVignette")
    vig:SetAllPoints(icon)

    if ringMode == "bezel" then
        local bezelSz = floor(size * 1.26)
        holder.rim = holder:CreateTexture(nil, "OVERLAY", nil, 1)
        holder.rim:SetTexture(SHEET_MEDIA .. "SlotRimLine")
        holder.rim:SetBlendMode("ADD")
        holder.rim:SetSize(bezelSz, bezelSz)
        holder.rim:SetPoint("CENTER")
        holder.rim:SetVertexColor(0.45, 0.72, 0.92, 0.65)
        holder.baseRimSize = bezelSz

        local ring = holder:CreateTexture(nil, "OVERLAY", nil, 0)
        ring:SetTexture(SHEET_MEDIA .. "SlotBezel")
        ring:SetSize(bezelSz, bezelSz)
        ring:SetPoint("CENTER")
        holder.ring = ring
    else
        holder.rim = holder:CreateTexture(nil, "OVERLAY", nil, 0)
        holder.rim:SetTexture(MEDIA_ROOT .. "CastRingThin")
        holder.rim:SetSize(size + 8, size + 8)
        holder.rim:SetPoint("CENTER")
        holder.baseRimSize = size + 8
        holder.rim:Hide()

        local ring = holder:CreateTexture(nil, "OVERLAY", nil, 1)
        if ringMode then H.AtlasTex(ring, ringMode) else ring:SetTexture(SHEET_MEDIA .. "RoundSlotFrame") end
        ring:SetAllPoints(holder)
        holder.ring = ring
    end

    holder.icon = icon
    return holder
end

function H.Pill(parent, w, h, text, size, col, skinKey, scale, hoverKind)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.baseCol = col or C.TEXT_HI

    b.skin = H.Skin(b, skinKey or "PillN", scale or (h / 44), "BACKGROUND", 1)
    if not skinKey or skinKey == "PillN" then
        b.skin:SetColor(0.70, 0.88, 1.0, 0.95)
    end

    b.hoverAura = b:CreateTexture(nil, "BORDER", nil, 1)
    b.hoverAura:SetTexture(UF_MEDIA .. "ClassicGlassH")
    b.hoverAura:SetBlendMode("ADD")
    b.hoverAura:SetPoint("TOPLEFT", 6, -3)
    b.hoverAura:SetPoint("BOTTOMRIGHT", -6, 3)
    b.hoverAura:SetVertexColor(0.35, 0.88, 1.0, 1)
    b.hoverAura:SetAlpha(0)

    b.bottomBeam = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.bottomBeam:SetTexture(UF_MEDIA .. "ClassicGlassH")
    b.bottomBeam:SetBlendMode("ADD")
    b.bottomBeam:SetHeight(2)
    b.bottomBeam:SetWidth(max(12, w * 0.25))
    b.bottomBeam:SetPoint("CENTER", b, "BOTTOM", 0, 1)
    b.bottomBeam:SetVertexColor(0.50, 0.95, 1.0, 1)
    b.bottomBeam:SetAlpha(0)

    b.star = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.star:SetTexture(MEDIA_ROOT .. "Star")
    b.star:SetBlendMode("ADD")
    b.star:SetSize(12, 12)
    b.star:SetPoint("CENTER", b.bottomBeam, "CENTER", 0, 0)
    b.star:SetVertexColor(0.65, 0.96, 1.0, 1)
    b.star:SetAlpha(0)

    b.label = H.Txt(b, U.fonts.B, size or 12, b.baseCol, "CENTER")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(text or "")

    function b:SetSkin(k, nd, nf)
        self.skin:Apply(k, nd, nf)
        if k == "PillN" then
            self.skin:SetColor(0.70, 0.88, 1.0, 0.95)
        else
            self.skin:SetColor(1, 1, 1, 1)
        end
    end

    function b:SetActiveState(on, tint)
        self.isActive = on and true or false
        self.accent = tint
        self:SetSkin(self.isActive and "PillA" or "PillN")
        if not self.isActive and tint then
            self.skin:SetColor(0.55 + 0.45 * tint[1], 0.55 + 0.45 * tint[2], 0.55 + 0.45 * tint[3], 0.95)
        end
        local bc = tint or C.CYAN
        self.hoverAura:SetVertexColor(bc[1], bc[2], bc[3], 1)
        self.hoverAura:SetAlpha(self.isActive and 0.22 or 0)
        self.bottomBeam:SetVertexColor(bc[1], bc[2], bc[3], 1)
        self.bottomBeam:SetAlpha(self.isActive and 0.85 or 0)
        self.star:SetVertexColor(min(1, bc[1] + 0.25), min(1, bc[2] + 0.25), min(1, bc[3] + 0.25), 1)
        self.star:SetAlpha(0)
        self.forceAnimDirty = true
    end

    RegHover(b, hoverKind or "pill")
    b:SetScript("OnEnter", function(self) self.isHovered = true end)
    b:SetScript("OnLeave", function(self) self.isHovered = false end)
    return b
end

--------------------------------------------------------------------------------
-- Página "Espólio" — arte conceitual nova da aba Drops
-- Layout 1920x1080: busca/origens/nível/raridade no topo, árvore à esquerda,
-- grade de 3x4 no centro e, à direita, card + onde obter + chance de drop.
--------------------------------------------------------------------------------
local DM = MEDIA_ROOT .. "Drops\\"
local TEX = {
    bg          = DM .. "DropBG",
    search      = DM .. "DropSearch",
    pill        = DM .. "DropPill",
    pillOn      = DM .. "DropPillOn",
    pillHover   = DM .. "DropPillHover",
    panel       = DM .. "DropPanel",
    row         = DM .. "DropRow",
    rowSel      = DM .. "DropRowSel",
    rowHover    = DM .. "DropRowHover",
    card        = DM .. "DropCard",
    cardOn      = DM .. "DropCardOn",
    cardHover   = DM .. "DropCardHover",
    cardAura    = DM .. "DropCardAura",
    cardRarity  = DM .. "DropCardRarity",
    head        = DM .. "DropHead",
    body        = DM .. "DropBody",
    box         = DM .. "DropBox",
    slot        = DM .. "DropSlot",
    slotFrame   = DM .. "DropSlotFrame",
    slotRim     = DM .. "DropSlotRim",
    saved       = DM .. "DropSaved",
    savedOn     = DM .. "DropSavedOn",
    actionBtn   = DM .. "DropActionBtn",
    actionBtnOn = DM .. "DropActionBtnOn",
    rings       = DM .. "DropRings",
    icons       = DM .. "DropIcons",
}

-- parte útil de cada canvas (potência de 2) usada por SetTexCoord
local UV = {
    search    = { 940 / 1024, 88 / 128 },
    pill      = { 448 / 512, 136 / 256 },
    row       = { 568 / 1024, 56 / 64 },
    rowSel    = { 584 / 1024, 72 / 128 },
    card      = { 748 / 1024, 432 / 512 },
    cardOn    = { 748 / 1024, 432 / 512 },
    slotFrame = { 116 / 128, 116 / 128 },
    slotRim   = { 124 / 128, 124 / 128 },
    head      = { 804 / 1024, 172 / 256 },
    body      = { 804 / 1024, 1268 / 2048 },
    box       = { 192 / 256, 192 / 256 },
    saved     = { 608 / 1024, 108 / 128 },
    actionBtn = { 788 / 1024, 116 / 128 },
    panel     = { 1, 1 },
}

local G = {
    top = 92, row2 = 148, row2h = 34,
    sideX = 36, sideY = 204, sideW = 300, sideH = 834,
    treeY = 288, treeRow = 29, treeRows = 25,
    centerX = 352, centerW = 1044, headY = 204,
    cardY = 252, cardW = 338, cardH = 180, gapX = 15, gapY = 10,
    panelX = 1414, panelW = 478,
    detailX = 1452, detailW = 402, detailTopY = 92, detailY = 252, headH = 86, detailH = 740, cardViewH = 426,
    srcY = 710, srcH = 88,
    chanceY = 828, chanceH = 94,
    tryY = 944, tryH = 46,
    tryX = 712, tryYStage = 252, tryW = 684, tryHStage = 750,
}

local PaintTree, PaintCards, PaintDetail, PaintDetailLines, PaintSources, UpdateChance
local BuildDetailData, UpdateFilterVisuals, UpdateTryOn, DoDivider, TreeRowsVisible

local ICON = {
    search = 0, globe = 1, chevron = 2, star = 3, diamond = 4, shield = 5, box = 6, coin = 7,
    skull = 8, pin = 9, close = 10, sword = 11, coinGold = 8, coinSilver = 9, coinCopper = 10,
}

--------------------------------------------------------------------------------
-- Helpers de textura / texto
--------------------------------------------------------------------------------
local function AddTex(parent, layer, sub, path, uv)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetTexture(path)
    if uv then t:SetTexCoord(0, uv[1], 0, uv[2]) end
    return t
end

local function SetIcon(tex, idx)
    local col, row = idx % 8, floor(idx / 8)
    tex:SetTexture(TEX.icons)
    tex:SetTexCoord(col / 8, (col + 1) / 8, row / 8, (row + 1) / 8)
end

local function SetRing(tex, pct)
    local i = max(0, min(25, floor((pct or 0) * 25 + 0.5)))
    local col, row = i % 8, floor(i / 8)
    tex:SetTexture(TEX.rings)
    tex:SetTexCoord(col / 8, (col + 1) / 8, row / 8, (row + 1) / 8)
    return i
end

local function Lbl(parent, text, font, size, color, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(font or U.fonts.B, size or 14, "")
    fs:SetJustifyH(justify or "LEFT")
    fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.92)
    if text then fs:SetText(text) end
    return fs
end

local function GradientTex(parent, x, y, w, h, stops, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    t:SetPoint("TOPLEFT", x, y)
    t:SetSize(w, h)
    if #stops == 2 then
        Azaath.Gradient(t, "VERTICAL", stops[1][1], stops[1][2], stops[1][3], stops[1][4],
            stops[2][1], stops[2][2], stops[2][3], stops[2][4])
    else
        Azaath.Gradient(t, "HORIZONTAL", stops[1][1], stops[1][2], stops[1][3], stops[1][4],
            stops[2][1], stops[2][2], stops[2][3], stops[2][4])
    end
    return t
end

-- 9 fatias a partir das texturas novas (canvas POT informado em px)
local function NineSlice(f, path, cw, ch, u1, v1, m, layer, sub)
    local L, SL = layer or "BACKGROUND", sub or 1
    local sk = { t = {}, s = 1 }
    for i = 1, 9 do sk.t[i] = f:CreateTexture(nil, L, nil, SL) end
    local ml, mt, mr, mb = m, m, m, m
    local u0, uEnd = 0, u1
    local v0, vEnd = 0, v1
    local u = { u0, u0 + ml * 2 / cw, uEnd - mr * 2 / cw, uEnd }
    local v = { v0, v0 + mt * 2 / ch, vEnd - mb * 2 / ch, vEnd }
    for i = 1, 9 do
        local cx, cy = (i - 1) % 3 + 1, floor((i - 1) / 3) + 1
        sk.t[i]:SetTexture(path)
        sk.t[i]:SetTexCoord(u[cx], u[cx + 1], v[cy], v[cy + 1])
    end
    local dl, dt, dr, db = ml, mt, mr, mb
    sk.t[1]:SetPoint("TOPLEFT", 0, 0); sk.t[1]:SetSize(dl, dt)
    sk.t[3]:SetPoint("TOPRIGHT", 0, 0); sk.t[3]:SetSize(dr, dt)
    sk.t[7]:SetPoint("BOTTOMLEFT", 0, 0); sk.t[7]:SetSize(dl, db)
    sk.t[9]:SetPoint("BOTTOMRIGHT", 0, 0); sk.t[9]:SetSize(dr, db)
    sk.t[2]:SetPoint("TOPLEFT", sk.t[1], "TOPRIGHT"); sk.t[2]:SetPoint("BOTTOMRIGHT", sk.t[3], "BOTTOMLEFT")
    sk.t[8]:SetPoint("TOPLEFT", sk.t[7], "TOPRIGHT"); sk.t[8]:SetPoint("BOTTOMRIGHT", sk.t[9], "BOTTOMLEFT")
    sk.t[4]:SetPoint("TOPLEFT", sk.t[1], "BOTTOMLEFT"); sk.t[4]:SetPoint("BOTTOMRIGHT", sk.t[7], "TOPRIGHT")
    sk.t[6]:SetPoint("TOPLEFT", sk.t[3], "BOTTOMLEFT"); sk.t[6]:SetPoint("BOTTOMRIGHT", sk.t[9], "TOPRIGHT")
    sk.t[5]:SetPoint("TOPLEFT", sk.t[1], "BOTTOMRIGHT"); sk.t[5]:SetPoint("BOTTOMRIGHT", sk.t[9], "TOPLEFT")
    return sk
end

-- pílula de vidro com pontas fixas (3 fatias) e folga externa para sombra/brilho
local function GlassPill(parent, w, h, text, size, on, font)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local sc = h / 44
    local pad = 12 * sc
    local cap = min(36 * sc, (w + 2 * pad) * 0.5 - 0.5)
    local uEnd, vEnd = UV.pill[1], UV.pill[2]
    local uCap = 72 / 512
    local uMid0, uMid1 = 220 / 512, 228 / 512

    local function make3(layer, sub, blend)
        local t = {
            b:CreateTexture(nil, layer, nil, sub),
            b:CreateTexture(nil, layer, nil, sub),
            b:CreateTexture(nil, layer, nil, sub),
        }
        if blend then for i = 1, 3 do t[i]:SetBlendMode(blend) end end
        t[1]:SetPoint("TOPLEFT", b, "TOPLEFT", -pad, pad)
        t[1]:SetSize(cap, h + 2 * pad)
        t[3]:SetPoint("TOPRIGHT", b, "TOPRIGHT", pad, pad)
        t[3]:SetSize(cap, h + 2 * pad)
        t[2]:SetPoint("TOPLEFT", t[1], "TOPRIGHT")
        t[2]:SetPoint("BOTTOMRIGHT", t[3], "BOTTOMLEFT")
        return t
    end

    local function apply3(t, path)
        t[1]:SetTexture(path); t[1]:SetTexCoord(0, uCap, 0, vEnd)
        t[2]:SetTexture(path); t[2]:SetTexCoord(uMid0, uMid1, 0, vEnd)
        t[3]:SetTexture(path); t[3]:SetTexCoord(uEnd - uCap, uEnd, 0, vEnd)
    end

    b.tex = make3("BACKGROUND", 1)
    b.hl = make3("BORDER", 2, "ADD")
    apply3(b.hl, TEX.pillHover)
    for i = 1, 3 do b.hl[i]:Hide() end

    b.label = Lbl(b, text or "", font or U.fonts.B, size or 14, C.CREAM, "CENTER")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetWidth(max(12, w - 12))
    b.label:SetWordWrap(false)

    function b:SetOn(state)
        self.on = state and true or false
        apply3(self.tex, self.on and TEX.pillOn or TEX.pill)
        if self.hovered then
            self.label:SetTextColor(1, 1, 1)
            for i = 1, 3 do self.hl[i]:SetAlpha(self.on and 0.45 or 0.85); self.hl[i]:Show() end
        else
            local col = self.on and C.cyanHi or C.CREAM
            self.label:SetTextColor(col[1], col[2], col[3])
        end
    end
    b:SetOn(on)
    b:SetScript("OnEnter", function(self)
        self.hovered = true
        self.label:SetTextColor(1, 1, 1)
        for i = 1, 3 do self.hl[i]:SetAlpha(self.on and 0.45 or 0.85); self.hl[i]:Show() end
    end)
    b:SetScript("OnLeave", function(self)
        self.hovered = false
        local col = self.on and C.cyanHi or C.CREAM
        self.label:SetTextColor(col[1], col[2], col[3])
        for i = 1, 3 do self.tex[i]:SetAlpha(1); self.hl[i]:Hide() end
    end)
    b:SetScript("OnMouseDown", function(self)
        for i = 1, 3 do
            self.tex[i]:SetAlpha(0.84)
            if self.hovered then self.hl[i]:SetAlpha(0.25) end
        end
    end)
    b:SetScript("OnMouseUp", function(self)
        for i = 1, 3 do
            self.tex[i]:SetAlpha(1)
            if self.hovered then self.hl[i]:SetAlpha(self.on and 0.45 or 0.85) end
        end
    end)
    return b
end

local function GlassBox(parent, w, h, layer, sub)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    NineSlice(f, TEX.box, 256, 256, UV.box[1], UV.box[2], 7, layer or "BACKGROUND", sub or 1)
    return f
end

local function GoldRule(parent, w, y)
    local t = parent:CreateTexture(nil, "ARTWORK", nil, 2)
    t:SetTexture(MEDIA_ROOT .. "Talents\\TalentRule")
    t:SetTexCoord(0, 1, 0.15, 0.85)
    t:SetSize(w, 12)
    t:SetPoint("TOPLEFT", 14, -y)
    t:SetVertexColor(0.62, 0.76, 0.86, 0.55)
    return t
end

local function ScrollTree(delta)
    U.treeOff = max(0, (U.treeOff or 0) - delta * 2)
    PaintTree()
end

local function ScrollCatalog(delta)
    local vis = (U.cols and U.cols * 4) or 12
    local maxOff = max(0, #(U.lastList or {}) - vis)
    U.offset = min(maxOff, max(0, (U.offset or 0) - delta * (U.cols or 3)))
    PaintCards()
end

--------------------------------------------------------------------------------
-- Barra superior (busca, escopo, origens, nível, raridade)
--------------------------------------------------------------------------------
local function BuildTopBar(art)
    -- busca
    local sb = CreateFrame("EditBox", nil, art)
    sb:SetSize(470, 44)
    sb:SetPoint("TOPLEFT", G.sideX, -G.top)
    sb:SetAutoFocus(false)
    sb:SetFont(U.fonts.B, 15, "")
    sb:SetTextColor(0.96, 0.98, 1)
    sb:SetTextInsets(38, 14, 0, 0)
    sb:SetMaxLetters(60)
    AddTex(sb, "BACKGROUND", 1, TEX.search, UV.search):SetAllPoints()
    local glass = sb:CreateTexture(nil, "ARTWORK")
    SetIcon(glass, ICON.search)
    glass:SetSize(18, 18)
    glass:SetPoint("LEFT", 14, 0)
    glass:SetVertexColor(0.66, 0.74, 0.80)
    local ph = Lbl(sb, Azaath.L("Buscar equipamento, chefe, zona ou receita...", "Search gear, boss, zone, or recipe..."), U.fonts.B, 15, C.MUTED)
    ph:SetPoint("LEFT", 38, 0)
    sb.placeholder = ph
    sb:SetScript("OnTextChanged", function(self)
        local txt = self:GetText() or ""
        ph:SetShown(txt == "")
        U.query = txt
        U.offset = 0
        U.searchDirty = true
    end)
    sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnEditFocusGained", function() U.searchFocus = true end)
    sb:SetScript("OnEditFocusLost", function() U.searchFocus = false end)
    U.searchBox = sb

    -- escopo
    local zone = GlassPill(art, 152, 44, Azaath.L("Todo o Mundo", "All World"), 15, false)
    zone:SetPoint("TOPLEFT", 518, -G.top)
    local globe = zone:CreateTexture(nil, "ARTWORK")
    SetIcon(globe, ICON.globe)
    globe:SetSize(17, 17)
    globe:SetPoint("LEFT", 18, 0)
    globe:SetVertexColor(0.50, 0.83, 0.94)
    zone.label:ClearAllPoints()
    zone.label:SetPoint("LEFT", globe, "RIGHT", 9, 0)
    zone.label:SetWidth(110)
    zone.label:SetJustifyH("LEFT")
    zone:SetScript("OnClick", function()
        PlayClick()
        U.zoneOnly = not U.zoneOnly
        U.offset = 0
        M:Refresh()
    end)
    U.zoneBtn = zone

    -- origens
    U.btns.origin = {}
    local ox = 686
    for i, d in ipairs(ORIGIN_FILTERS) do
        local b = GlassPill(art, d.w or 150, 44, Azaath.L(d.pt, d.en), 15, false)
        b:SetPoint("TOPLEFT", ox, -G.top)
        b.val, b.def = d.key, d
        b:SetScript("OnClick", function(self)
            PlayClick()
            U.origin = self.val
            U.offset = 0
            M:Refresh()
        end)
        U.btns.origin[i] = b
        ox = ox + (d.w or 150) + 10
    end

    -- nível
    local lvl = Lbl(art, Azaath.L("NÍVEL:", "LEVEL:"), U.fonts.C, 15, C.goldHi)
    U.lvlLabel = lvl
    lvl:SetPoint("TOPLEFT", G.sideX, -(G.row2 + 6))
    U.btns.level = {}
    local lx = 108
    for i, d in ipairs(LEVEL_FILTERS) do
        local b = GlassPill(art, d.w, G.row2h, d.pt and Azaath.L(d.pt, d.en) or d.text, 14, false)
        b:SetPoint("TOPLEFT", lx, -G.row2)
        b.val, b.def = d.key, d
        b:SetScript("OnClick", function(self)
            PlayClick()
            U.level = self.val
            U.offset = 0
            M:Refresh()
        end)
        U.btns.level[i] = b
        lx = lx + d.w + 10
    end

    -- raridade
    local rar = Lbl(art, Azaath.L("RARIDADE:", "RARITY:"), U.fonts.C, 15, C.goldHi)
    U.rarLabel = rar
    rar:SetPoint("TOPLEFT", 660, -(G.row2 + 6))
    U.btns.qual = {}
    local qx = 790
    for i, d in ipairs(QUALITY_FILTERS) do
        local b = GlassPill(art, d.w, G.row2h, Azaath.L(d.pt, d.en), 14, false)
        b:SetPoint("TOPLEFT", qx, -G.row2)
        b.val, b.def = d.q, d
        b.col = d.col
        local gem = b:CreateTexture(nil, "ARTWORK")
        H.AtlasTex(gem, d.gem)
        gem:SetSize(13, 15)
        gem:SetPoint("LEFT", 14, 0)
        if d.tint then gem:SetVertexColor(d.tint[1], d.tint[2], d.tint[3]) end
        b.label:ClearAllPoints()
        b.label:SetPoint("LEFT", gem, "RIGHT", 6, 0)
        b.label:SetWidth(d.w - 40)
        b.label:SetJustifyH("LEFT")
        b:SetScript("OnClick", function(self)
            PlayClick()
            U.minQuality = self.val
            U.offset = 0
            M:Refresh()
        end)
        U.btns.qual[i] = b
        qx = qx + d.w + 10
    end

    local sep = art:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(1, 1, 1, 1)
    sep:SetPoint("TOPLEFT", G.sideX, -196)
    sep:SetSize(1360, 1)
    Azaath.Gradient(sep, "HORIZONTAL", 0.58, 0.74, 0.86, 0.22, 0.58, 0.74, 0.86, 0.02)
end

--------------------------------------------------------------------------------
-- Árvore de categorias
--------------------------------------------------------------------------------
local function BuildSidebar(art)
    local p = CreateFrame("Frame", nil, art)
    p:SetPoint("TOPLEFT", G.sideX, -G.sideY)
    p:SetSize(G.sideW, G.sideH)
    U.sidePanel = p

    NineSlice(p, TEX.panel, 128, 128, 1, 1, 6, "BACKGROUND", 0)

    -- itens salvos
    local saved = CreateFrame("Button", nil, p)
    saved:SetSize(G.sideW - 12, 38)
    saved:SetPoint("TOPLEFT", 6, -6)
    saved.bg = AddTex(saved, "BACKGROUND", 1, TEX.saved, UV.saved)
    saved.bg:SetPoint("TOPLEFT", -8, 8)
    saved.bg:SetPoint("BOTTOMRIGHT", 8, -8)
    saved.on = AddTex(saved, "BACKGROUND", 2, TEX.savedOn, UV.saved)
    saved.on:SetPoint("TOPLEFT", -8, 8)
    saved.on:SetPoint("BOTTOMRIGHT", 8, -8)
    saved.on:Hide()
    saved.hl = AddTex(saved, "BORDER", 3, TEX.savedOn, UV.saved)
    saved.hl:SetBlendMode("ADD")
    saved.hl:SetPoint("TOPLEFT", -8, 8)
    saved.hl:SetPoint("BOTTOMRIGHT", 8, -8)
    saved.hl:SetAlpha(0.28)
    saved.hl:Hide()
    local st = saved:CreateTexture(nil, "ARTWORK")
    SetIcon(st, ICON.star)
    st:SetSize(16, 16)
    st:SetPoint("LEFT", 14, 0)
    st:SetVertexColor(0.98, 0.88, 0.64)
    local stTxt = Lbl(saved, Azaath.L("Itens salvos", "Saved items"), U.fonts.B, 16, C.cream)
    U.savedTxt = stTxt
    stTxt:SetPoint("LEFT", st, "RIGHT", 8, 0)
    saved:SetScript("OnClick", function()
        PlayClick()
        U.cat = "fav"
        U.offset = 0
        M:Refresh()
    end)
    saved:SetScript("OnEnter", function(self)
        stTxt:SetTextColor(1, 1, 1)
        self.hl:Show()
    end)
    saved:SetScript("OnLeave", function(self)
        stTxt:SetTextColor(C.cream[1], C.cream[2], C.cream[3])
        self.hl:Hide()
        self.bg:SetAlpha(1); self.on:SetAlpha(1)
    end)
    saved:SetScript("OnMouseDown", function(self) self.bg:SetAlpha(0.84); self.on:SetAlpha(0.84) end)
    saved:SetScript("OnMouseUp", function(self) self.bg:SetAlpha(1); self.on:SetAlpha(1) end)
    U.savedBtn = saved

    -- todas as categorias
    local allRow = CreateFrame("Button", nil, p)
    allRow:SetSize(G.sideW - 16, 32)
    allRow:SetPoint("TOPLEFT", 8, -48)
    allRow.selBg = allRow:CreateTexture(nil, "BACKGROUND", nil, 1)
    allRow.selBg:SetTexture(TEX.rowSel)
    allRow.selBg:SetTexCoord(0, UV.rowSel[1], 0, UV.rowSel[2])
    allRow.selBg:SetPoint("TOPLEFT", -4, 4)
    allRow.selBg:SetPoint("BOTTOMRIGHT", 4, -4)
    allRow.selBg:Hide()
    allRow.hl = allRow:CreateTexture(nil, "BACKGROUND", nil, 2)
    allRow.hl:SetTexture(TEX.rowHover)
    allRow.hl:SetTexCoord(0, UV.row[1], 0, UV.row[2])
    allRow.hl:SetAllPoints()
    allRow.hl:Hide()
    local allLbl = Lbl(allRow, Azaath.L("Todas as categorias", "All categories"), U.fonts.B, 16, { 0.90, 0.93, 0.96 })
    U.allLbl = allLbl
    allLbl:SetPoint("LEFT", 18, 0)
    local allN = Lbl(allRow, "", U.fonts.B, 15, C.MUTED, "RIGHT")
    allN:SetPoint("RIGHT", -11, 0)
    allRow.count = allN
    allRow:SetScript("OnClick", function()
        PlayClick()
        U.cat = "all"
        U.offset = 0
        M:Refresh()
    end)
    allRow:SetScript("OnEnter", function(self)
        allLbl:SetTextColor(1, 1, 1)
        if U.cat ~= "all" then self.hl:Show() end
    end)
    allRow:SetScript("OnLeave", function(self)
        allLbl:SetTextColor(U.cat == "all" and 1 or 0.90, U.cat == "all" and 1 or 0.93, U.cat == "all" and 1 or 0.96)
        self.hl:Hide()
    end)
    U.allRow = allRow

    -- linhas da árvore
    U.treeBtns = {}
    for i = 1, G.treeRows do
        local r = CreateFrame("Button", nil, p)
        r:SetSize(G.sideW - 16, G.treeRow - 1)
        r:SetPoint("TOPLEFT", 8, -(84 + (i - 1) * G.treeRow))
        r.bg = AddTex(r, "BACKGROUND", 1, TEX.row, UV.row)
        r.bg:SetAllPoints()
        r.hl = AddTex(r, "BACKGROUND", 2, TEX.rowHover, UV.row)
        r.hl:SetAllPoints()
        r.hl:Hide()
        r.selBg = AddTex(r, "BACKGROUND", 3, TEX.rowSel, UV.rowSel)
        r.selBg:SetPoint("TOPLEFT", -4, 4)
        r.selBg:SetPoint("BOTTOMRIGHT", 4, -4)
        r.sign = Lbl(r, "", U.fonts.B, 15, { 0.81, 0.85, 0.89 })
        r.sign:SetPoint("LEFT", 12, 0)
        r.sign:SetWidth(16)
        r.sign:SetJustifyH("CENTER")
        r.label = Lbl(r, "", U.fonts.B, 15, { 0.86, 0.90, 0.94 })
        r.label:SetPoint("LEFT", 34, 0)
        r.label:SetWidth(190)
        r.label:SetWordWrap(false)
        r.count = Lbl(r, "", U.fonts.B, 15, C.MUTED, "RIGHT")
        r.count:SetPoint("RIGHT", -11, 0)
        r:SetScript("OnClick", function(self)
            local n = self.node
            if not n then return end
            PlayClick()
            if n.kids then
                if U.cat == n.key then U.expanded[n.key] = not U.expanded[n.key] else U.expanded[n.key] = true end
            end
            U.cat = n.key
            U.offset = 0
            M:Refresh()
        end)
        r:EnableMouseWheel(true)
        r:SetScript("OnMouseWheel", function(_, delta) ScrollTree(delta) end)
        r:SetScript("OnEnter", function(self)
            self.hovered = true
            if self.label then self.label:SetTextColor(1, 1, 1) end
            if self.hl and not (self.node and U.cat == self.node.key) then self.hl:Show() end
        end)
        r:SetScript("OnLeave", function(self)
            self.hovered = false
            if self.hl then self.hl:Hide() end
            PaintTree()
        end)
        U.treeBtns[i] = r
    end

    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintTree()
    end)
end

--------------------------------------------------------------------------------
-- Cartões do catálogo
--------------------------------------------------------------------------------
local function CreateCard(art)
    local c = CreateFrame("Button", nil, art)
    c:SetSize(G.cardW, G.cardH)
    c.bg = AddTex(c, "BACKGROUND", 0, TEX.card, UV.card)
    c.bg:SetPoint("TOPLEFT", -18, 18)
    c.bg:SetPoint("BOTTOMRIGHT", 18, -18)
    c.on = AddTex(c, "BACKGROUND", 0, TEX.cardOn, UV.cardOn)
    c.on:SetPoint("TOPLEFT", -18, 18)
    c.on:SetPoint("BOTTOMRIGHT", 18, -18)
    c.on:Hide()

    c.rarWash = AddTex(c, "BACKGROUND", 2, TEX.cardRarity, UV.card)
    c.rarWash:SetBlendMode("ADD")
    c.rarWash:SetPoint("TOPLEFT", -18, 18)
    c.rarWash:SetPoint("BOTTOMRIGHT", 18, -18)
    c.rarWash:SetAlpha(0.22)

    c.selAura = AddTex(c, "BORDER", 1, TEX.cardAura, UV.card)
    c.selAura:SetBlendMode("ADD")
    c.selAura:SetPoint("TOPLEFT", -18, 18)
    c.selAura:SetPoint("BOTTOMRIGHT", 18, -18)
    c.selAura:SetAlpha(0.55)
    c.selAura:Hide()

    c.selGlint = c:CreateTexture(nil, "OVERLAY", nil, 3)
    c.selGlint:SetTexture(UF_MEDIA .. "ClassicGlassH")
    c.selGlint:SetBlendMode("ADD")
    c.selGlint:SetSize(96, 5)
    c.selGlint:SetVertexColor(0.72, 0.96, 1.0, 0.70)
    c.selGlint:SetPoint("TOP", c, "TOP", 0, 1)
    c.selGlint:Hide()

    c.hl = AddTex(c, "BORDER", 2, TEX.cardHover, UV.card)
    c.hl:SetBlendMode("ADD")
    c.hl:SetPoint("TOPLEFT", -18, 18)
    c.hl:SetPoint("BOTTOMRIGHT", 18, -18)
    c.hl:Hide()

    c.slot = AddTex(c, "ARTWORK", 1, TEX.slot)
    c.slot:SetSize(62, 62)
    c.slot:SetPoint("TOPLEFT", 14, -15)
    c.icon = c:CreateTexture(nil, "ARTWORK", nil, 2)
    c.icon:SetSize(58, 58)
    c.icon:SetPoint("TOPLEFT", c.slot, "TOPLEFT", 2, -2)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.slotFrame = AddTex(c, "ARTWORK", 3, TEX.slotFrame, UV.slotFrame)
    c.slotFrame:SetAllPoints(c.icon)
    c.slotRim = AddTex(c, "OVERLAY", 1, TEX.slotRim, UV.slotRim)
    c.slotRim:SetAllPoints(c.slot)

    c.name = Lbl(c, "", U.fonts.SB, 17, C.cream)
    c.name:SetPoint("TOPLEFT", 90, -14)
    c.name:SetWidth(G.cardW - 168)
    c.name:SetWordWrap(false)
    c.sub = Lbl(c, "", U.fonts.B, 14, { 0.85, 0.89, 0.93 })
    c.sub:SetPoint("TOPLEFT", 90, -43)
    c.sub:SetWidth(G.cardW - 168)
    c.sub:SetWordWrap(false)

    local il = GlassBox(c, 68, 24, "BACKGROUND", 3)
    il:SetPoint("TOPLEFT", 90, -70)
    c.ilvl = Lbl(il, "", U.fonts.B, 12.5, { 0.91, 0.86, 0.74 }, "CENTER")
    c.ilvl:SetPoint("CENTER", 0, 0)

    c.ring = c:CreateTexture(nil, "ARTWORK", nil, 3)
    c.ring:SetSize(54, 54)
    c.ring:SetPoint("TOPRIGHT", -12, -12)
    c.ring:SetVertexColor(1, 1, 1, 0.95)
    c.pct = Lbl(c, "", U.fonts.SB, 13.5, C.cyanHi, "CENTER")
    c.pct:SetPoint("CENTER", c.ring, "CENTER", 0, 5)
    c.cap = Lbl(c, "", U.fonts.B, 8.5, { 0.56, 0.85, 0.93 }, "CENTER")
    c.cap:SetPoint("CENTER", c.ring, "CENTER", 0, -9)

    c.favStar = c:CreateTexture(nil, "ARTWORK", nil, 2)
    SetIcon(c.favStar, ICON.star)
    c.favStar:SetSize(12, 12)
    c.favStar:SetPoint("BOTTOMLEFT", 13, 12)
    c.favStar:SetVertexColor(0.59, 0.66, 0.73)
    c.favTxt = Lbl(c, Azaath.L("Favoritar", "Favorite"), U.fonts.B, 13, { 0.81, 0.85, 0.89 })
    c.favTxt:SetPoint("LEFT", c.favStar, "RIGHT", 6, 0)

    c.tag = GlassBox(c, 80, 23, "BACKGROUND", 3)
    c.tag:SetPoint("BOTTOMRIGHT", -12, 7)
    c.tagTxt = Lbl(c.tag, "", U.fonts.B, 11.5, C.cyanHi, "CENTER")
    c.tagTxt:SetPoint("CENTER", 0, 0)
    c.tagTxt:SetWidth(74)

    c:EnableMouseWheel(true)
    c:SetScript("OnMouseWheel", function(_, delta) ScrollCatalog(delta) end)
    c:SetScript("OnEnter", function(self)
        self.hovered = true
        if self.rec then ShowItemTooltip(self, self.rec.entry) end
        if self.qc then
            self.name:SetTextColor(min(1, self.qc[1] + 0.18), min(1, self.qc[2] + 0.18), min(1, self.qc[3] + 0.18))
        end
        self.hl:SetAlpha(self.isSelected and 0.45 or 0.85)
        self.hl:Show()
        self.rarWash:SetAlpha(0.32)
        self.slotRim:SetAlpha(0.92)
    end)
    c:SetScript("OnLeave", function(self)
        self.hovered = false
        GameTooltip:Hide()
        if self.qc then self.name:SetTextColor(self.qc[1], self.qc[2], self.qc[3]) end
        self.hl:Hide()
        self.rarWash:SetAlpha(self.isSelected and 0.28 or 0.20)
        self.slotRim:SetAlpha(self.isSelected and 0.85 or 0.62)
        self.bg:SetAlpha(1); self.on:SetAlpha(1)
    end)
    c:SetScript("OnMouseDown", function(self) self.bg:SetAlpha(0.86); self.on:SetAlpha(0.86) end)
    c:SetScript("OnMouseUp", function(self) self.bg:SetAlpha(1); self.on:SetAlpha(1) end)
    c:SetScript("OnClick", function(self)
        if not self.rec then return end
        PlayClick()
        if _G.IsModifiedClick and _G.IsModifiedClick("CHATLINK") then
            LinkItemToChat(self.rec.entry)
            return
        end
        U.selectedID = self.rec.entry.id
        U.detailOff = 0
        PaintCards()
    end)
    c:Hide()
    return c
end

local function BuildCatalog(art)
    local t = Lbl(art, Azaath.L("ESPÓLIO", "RELIQUARY"), U.fonts.CB, 21, C.cream)
    t:SetPoint("TOPLEFT", G.centerX, -G.headY)
    U.title = t
    U.titleCount = Lbl(art, "", U.fonts.B, 15, { 0.50, 0.83, 0.94 })
    U.titleCount:SetPoint("LEFT", t, "RIGHT", 13, -2)

    U.sortBtn = GlassPill(art, 156, 34, Azaath.L("MAIOR %", "HIGHEST %"), 14, false)
    U.sortBtn:SetPoint("TOPLEFT", 1240, -(G.headY + 2))
    local chev = U.sortBtn:CreateTexture(nil, "ARTWORK")
    SetIcon(chev, ICON.chevron)
    chev:SetSize(11, 11)
    chev:SetPoint("RIGHT", -14, 0)
    chev:SetVertexColor(0.81, 0.86, 0.90)
    U.sortBtn.label:ClearAllPoints()
    U.sortBtn.label:SetPoint("LEFT", 18, 0)
    U.sortBtn.label:SetWidth(106)
    U.sortBtn.label:SetJustifyH("LEFT")
    U.sortBtn:SetScript("OnClick", function()
        PlayClick()
        if U.sortMode == "chance" then U.sortMode = "chanceAsc"
        elseif U.sortMode == "chanceAsc" then U.sortMode = "name"
        else U.sortMode = "chance" end
        U.offset = 0
        M:Refresh()
    end)

    -- rolagem do catálogo (fica abaixo dos cards; o clique continua neles)
    local wheel = CreateFrame("Frame", nil, art)
    wheel:SetPoint("TOPLEFT", G.centerX, -G.cardY)
    wheel:SetSize(G.centerW, 4 * (G.cardH + G.gapY) - G.gapY)
    wheel:EnableMouseWheel(true)
    wheel:SetScript("OnMouseWheel", function(_, delta) ScrollCatalog(delta) end)
    wheel:SetFrameLevel(max(0, art:GetFrameLevel() - 1))
    U.wheel = wheel


    U.cards = {}
    for i = 1, MAX_CARDS do
        U.cards[i] = CreateCard(art)
    end

    U.emptyList = Lbl(art, Azaath.L("Nenhuma relíquia encontrada com estes filtros.", "No items found matching these filters."), U.fonts.C, 18, C.MUTED, "CENTER")
    U.emptyList:SetPoint("TOPLEFT", G.centerX + 20, -520)
    U.emptyList:SetWidth(600)
    U.emptyList:SetWordWrap(true)
    U.emptyList:Hide()


    U.scrollTrack = art:CreateTexture(nil, "ARTWORK")
    U.scrollTrack:SetColorTexture(1, 1, 1, 0.06)
    U.scrollThumb = art:CreateTexture(nil, "ARTWORK")
    U.scrollThumb:SetColorTexture(C.cyan[1], C.cyan[2], C.cyan[3], 0.85)
    U.scrollThumb:SetWidth(4)
end

--------------------------------------------------------------------------------
-- Painel direito: card de detalhes, onde obter e chance (sem moldura)
--------------------------------------------------------------------------------
local function BuildDetail(art)
    local f = CreateFrame("Frame", nil, art)
    f:SetPoint("TOPLEFT", G.panelX, 0)
    f:SetSize(G.panelW, 1080)
    U.panel = f

    -- O card do item é o MESMO card do addon (Modules/ItemCard.lua).
    -- Um recorte de 402x440 acomoda o card (o miolo rola quando o item tem muitas linhas).
    local view = CreateFrame("Frame", nil, f)
    view:SetPoint("TOPLEFT", G.detailX - G.panelX, -G.detailY)
    view:SetSize(G.detailW, G.cardViewH)
    if view.SetClipsChildren then view:SetClipsChildren(true) end
    U.cardView = view

    local function ScrollCard(delta)
        local maxOff = max(0, (U.cardH or 0) - (U.cardViewH or G.cardViewH))
        U.cardOff = min(maxOff, max(0, (U.cardOff or 0) - delta * 28))
        if U.itemCard then
            U.itemCard:ClearAllPoints()
            U.itemCard:SetPoint("TOPLEFT", view, "TOPLEFT", U.cardX or 0, U.cardOff or 0)
        end
    end
    view:EnableMouseWheel(true)
    view:SetScript("OnMouseWheel", function(_, delta) ScrollCard(delta) end)

    local IC = Azaath:GetModule("ItemCard")
    if IC and IC.NewPanelCard then
        U.itemCard = IC:NewPanelCard(view)
        U.itemCard:EnableMouseWheel(true)
        U.itemCard:SetScript("OnMouseWheel", function(_, delta) ScrollCard(delta) end)
    end
    U.cardMsg = Lbl(view, "", U.fonts.B, 13, C.MUTED, "CENTER")
    U.cardMsg:SetPoint("TOP", view, "TOP", 0, -46)
    U.cardMsg:SetWidth(G.detailW - 40)
    U.cardMsg:Hide()

    -- ONDE OBTER
    U.srcDiv = DoDivider(f, Azaath.L("ONDE OBTER", "WHERE TO OBTAIN"), G.srcY - 14)
    local srcBox = GlassBox(f, G.detailW - 28, G.srcH, "ARTWORK", 3)
    U.srcBox = srcBox
    srcBox:SetPoint("TOPLEFT", G.detailX - G.panelX + 14, -G.srcY)
    U.srcSlot = AddTex(srcBox, "ARTWORK", 4, TEX.slot)
    U.srcSlot:SetSize(56, 56)
    U.srcSlot:SetPoint("TOPLEFT", 12, -16)
    U.srcIcon = srcBox:CreateTexture(nil, "ARTWORK", nil, 5)
    U.srcIcon:SetSize(32, 32)
    U.srcIcon:SetPoint("CENTER", U.srcSlot, "CENTER", 0, 0)
    U.srcTag = GlassBox(srcBox, 108, 26, "BACKGROUND", 2)
    U.srcTag:SetPoint("TOPRIGHT", -12, -12)
    U.srcTagTxt = Lbl(U.srcTag, "", U.fonts.B, 13.5, { 0.96, 0.88, 0.68 }, "CENTER")
    U.srcTagTxt:SetPoint("CENTER", 0, 0)
    U.srcTagTxt:SetWidth(98)
    U.srcName = Lbl(srcBox, "", U.fonts.SB, 19, { 0.96, 0.98, 1.00 })
    U.srcName:SetPoint("TOPLEFT", 80, -10)
    U.srcName:SetWidth(G.detailW - 216)
    U.srcName:SetWordWrap(false)
    U.srcL1 = Lbl(srcBox, "", U.fonts.B, 15.5, { 0.82, 0.88, 0.94 })
    U.srcL1:SetPoint("TOPLEFT", U.srcName, "BOTTOMLEFT", 0, -4)
    U.srcL1:SetWidth(G.detailW - 120)
    U.srcL1:SetWordWrap(false)
    U.srcL2 = Lbl(srcBox, "", U.fonts.B, 14, { 0.70, 0.78, 0.86 })
    U.srcL2:SetPoint("TOPLEFT", U.srcL1, "BOTTOMLEFT", 0, -2)
    U.srcL2:SetWidth(G.detailW - 120)
    U.srcL2:SetWordWrap(false)

    -- CHANCE DE DROP
    U.chanceDiv = DoDivider(f, Azaath.L("CHANCE DE DROP", "DROP CHANCE"), G.chanceY - 14)
    local chanceBox = GlassBox(f, G.detailW - 28, G.chanceH, "ARTWORK", 3)
    chanceBox:SetPoint("TOPLEFT", G.detailX - G.panelX + 14, -G.chanceY)
    U.chanceRing = chanceBox:CreateTexture(nil, "ARTWORK", nil, 4)
    U.chanceRing:SetSize(68, 68)
    U.chanceRing:SetPoint("TOPLEFT", 12, -13)
    U.chancePct = Lbl(chanceBox, "", U.fonts.SB, 17, { 0.96, 0.98, 1.00 }, "CENTER")
    U.chancePct:SetPoint("CENTER", U.chanceRing, "CENTER", 0, 0)
    U.chanceLabel = Lbl(chanceBox, "", U.fonts.SB, 19, { 0.96, 0.98, 1.00 })
    U.chanceLabel:SetPoint("TOPLEFT", 92, -13)
    U.chanceLabel:SetWidth(G.detailW - 134)
    U.chanceLabel:SetWordWrap(false)
    U.chanceSub = Lbl(chanceBox, "", U.fonts.B, 15.5, { 0.80, 0.86, 0.92 })
    U.chanceSub:SetPoint("TOPLEFT", U.chanceLabel, "BOTTOMLEFT", 0, -4)
    U.chanceSub:SetWidth(G.detailW - 134)
    U.chanceSub:SetWordWrap(false)
    local barBg = chanceBox:CreateTexture(nil, "ARTWORK", nil, 2)
    barBg:SetColorTexture(0.06, 0.12, 0.18, 0.95)
    barBg:SetPoint("TOPLEFT", 92, -68)
    barBg:SetSize(G.detailW - 28 - 104, 9)
    U.chanceBarBg = barBg
    U.chanceBar = chanceBox:CreateTexture(nil, "ARTWORK", nil, 3)
    U.chanceBar:SetColorTexture(1, 1, 1, 1)
    U.chanceBar:SetPoint("TOPLEFT", barBg, "TOPLEFT", 0, 0)
    U.chanceBar:SetHeight(9)
    Azaath.Gradient(U.chanceBar, "HORIZONTAL", 0.56, 0.91, 1.0, 1, 0.31, 0.78, 0.91, 1)

    -- botão do provador 3D
    local tb = CreateFrame("Button", nil, f)
    tb:SetSize(G.detailW - 28, G.tryH)
    tb:SetPoint("TOPLEFT", G.detailX - G.panelX + 14, -G.tryY)
    tb.bg = AddTex(tb, "BACKGROUND", 1, TEX.actionBtn, UV.actionBtn)
    tb.bg:SetPoint("TOPLEFT", -10, 10)
    tb.bg:SetPoint("BOTTOMRIGHT", 10, -10)
    tb.on = AddTex(tb, "BACKGROUND", 2, TEX.actionBtnOn, UV.actionBtn)
    tb.on:SetPoint("TOPLEFT", -10, 10)
    tb.on:SetPoint("BOTTOMRIGHT", 10, -10)
    tb.on:Hide()
    tb.hl = AddTex(tb, "BORDER", 3, TEX.actionBtnOn, UV.actionBtn)
    tb.hl:SetBlendMode("ADD")
    tb.hl:SetPoint("TOPLEFT", -10, 10)
    tb.hl:SetPoint("BOTTOMRIGHT", 10, -10)
    tb.hl:SetAlpha(0.30)
    tb.hl:Hide()
    tb.txt = Lbl(tb, Azaath.L("PROVADOR 3D", "3D DRESSING ROOM"), U.fonts.C, 16, { 0.96, 0.90, 0.75 }, "CENTER")
    tb.txt:SetPoint("CENTER", tb, "CENTER", 13, 0)
    local ti = tb:CreateTexture(nil, "ARTWORK", nil, 2)
    SetIcon(ti, ICON.box)
    ti:SetSize(20, 20)
    ti:SetPoint("RIGHT", tb.txt, "LEFT", -10, 0)
    ti:SetVertexColor(0.95, 0.87, 0.66)
    tb:SetScript("OnEnter", function(self)
        self.txt:SetTextColor(1, 1, 1)
        self.hl:Show()
    end)
    tb:SetScript("OnLeave", function(self)
        local col = U.showTryOn and C.cyanHi or { 0.95, 0.89, 0.74 }
        self.txt:SetTextColor(col[1], col[2], col[3])
        self.hl:Hide()
        self.bg:SetAlpha(1); self.on:SetAlpha(1)
    end)
    tb:SetScript("OnMouseDown", function(self) self.bg:SetAlpha(0.84); self.on:SetAlpha(0.84) end)
    tb:SetScript("OnMouseUp", function(self) self.bg:SetAlpha(1); self.on:SetAlpha(1) end)
    tb:SetScript("OnClick", function()
        PlayClick()
        U.showTryOn = not U.showTryOn
        if U.showTryOn and U.selectedID and U.lastList then
            for idx = 1, #U.lastList do
                if U.lastList[idx].entry.id == U.selectedID then
                    if idx < (U.offset or 0) + 1 or idx > (U.offset or 0) + 4 then
                        U.offset = max(0, min(max(0, #U.lastList - 4), idx - 1))
                    end
                    break
                end
            end
        end
        M:Refresh()
    end)
    U.tryBtn = tb
end

local function DoDividerImpl(f, text, y)
    local px = G.detailX - G.panelX
    local lbl = Lbl(f, text, U.fonts.C, 15, C.cream, "CENTER")
    lbl:SetPoint("TOPLEFT", px, -(y - 10))
    lbl:SetWidth(G.detailW)
    local half = lbl:GetStringWidth() / 2 + 14
    local lineW = max(16, G.detailW / 2 - half - 16)
    local l = f:CreateTexture(nil, "ARTWORK", nil, 1)
    l:SetPoint("TOPLEFT", px + 16, -y)
    l:SetSize(lineW, 1)
    l:SetColorTexture(0.59, 0.74, 0.86, 0.22)
    local r = f:CreateTexture(nil, "ARTWORK", nil, 1)
    r:SetPoint("TOPRIGHT", f, "TOPLEFT", px + G.detailW - 16, -y)
    r:SetSize(lineW, 1)
    r:SetColorTexture(0.59, 0.74, 0.86, 0.22)
    return lbl
end
DoDivider = DoDividerImpl

--------------------------------------------------------------------------------
-- Provador 3D (entre a lista reduzida e o card de detalhes)
--------------------------------------------------------------------------------
local function BuildTryOn(art)
    local st = CreateFrame("Frame", nil, art)
    st:SetPoint("TOPLEFT", G.tryX, -G.tryYStage)
    st:SetSize(G.tryW, G.tryHStage)
    st:SetFrameLevel(art:GetFrameLevel() + 3)
    st:EnableMouse(true)
    st:Hide()
    U.tryOnStage = st

    local bg = st:CreateTexture(nil, "BACKGROUND", nil, 0)
    bg:SetColorTexture(1, 1, 1, 1)
    bg:SetAllPoints()
    Azaath.Gradient(bg, "VERTICAL", 0.031, 0.067, 0.110, 0.985, 0.024, 0.051, 0.086, 0.99)
    NineSlice(st, TEX.panel, 128, 128, 1, 1, 6, "BORDER", 1)

    local hdr = Lbl(st, Azaath.L("PROVADOR 3D", "3D DRESSING ROOM"), U.fonts.C, 18, C.goldHi, "CENTER")
    st.hdr = hdr
    hdr:SetPoint("TOP", 0, -16)
    st.itemSub = Lbl(st, "", U.fonts.SB, 15, C.goldHi, "CENTER")
    st.itemSub:SetPoint("TOP", hdr, "BOTTOM", 0, -6)
    st.itemSub:SetWidth(G.tryW - 60)
    st.itemSub:SetWordWrap(false)

    local aura = st:CreateTexture(nil, "BACKGROUND", nil, 1)
    aura:SetTexture(MEDIA_ROOT .. "Glow")
    aura:SetBlendMode("ADD")
    aura:SetSize(480, 480)
    aura:SetPoint("CENTER", 0, 10)
    aura:SetVertexColor(0.30, 0.85, 1.0, 0.22)
    st.aura = aura

    local okM, model = pcall(CreateFrame, "DressUpModel", nil, st)
    if not okM or not model or not model.TryOn then
        if model and model.Hide then pcall(model.Hide, model) end
        okM, model = pcall(CreateFrame, "PlayerModel", nil, st)
    end
    local isGlobalModel = okM and (model == _G.DressUpModel)
    if okM and model then
        model:EnableMouse(true)
        model:EnableMouseWheel(true)
        local origScripts = {}
        if isGlobalModel and model.GetScript then
            for _, ev in ipairs({ "OnMouseDown", "OnMouseUp", "OnUpdate", "OnMouseWheel" }) do
                origScripts[ev] = model:GetScript(ev)
            end
        end
        model:SetScript("OnMouseDown", function(self)
            self.dragX = _G.GetCursorPosition and _G.GetCursorPosition() or nil
        end)
        model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
        model:SetScript("OnUpdate", function(self)
            if not (self.dragX and _G.GetCursorPosition) then return end
            local x = _G.GetCursorPosition()
            U.modelFacing = U.modelFacing + (x - self.dragX) * 0.018
            self.dragX = x
            if self.SetFacing then pcall(self.SetFacing, self, U.modelFacing) end
        end)
        model:SetScript("OnMouseWheel", function(self, delta)
            U.modelZoom = max(0.6, min(1.6, (U.modelZoom or 1.0) - delta * 0.08))
            if self.SetCamDistanceScale then pcall(self.SetCamDistanceScale, self, U.modelZoom) end
        end)
        st.model = model
        st.unitDirty = true
        if isGlobalModel then
            local savedParent = model:GetParent()
            st:HookScript("OnShow", function()
                model:SetParent(st)
                model:ClearAllPoints()
                model:SetSize(520, 580)
                model:SetPoint("TOP", st, "TOP", 0, -88)
                model:SetFrameLevel(st:GetFrameLevel() + 2)
                model:Show()
                st.unitDirty = true
                UpdateTryOn(U.selEntry, U.selMeta)
            end)
            st:HookScript("OnHide", function()
                if model:GetParent() == st then
                    for ev, fn in pairs(origScripts) do model:SetScript(ev, fn) end
                    model:SetParent(savedParent or UIParent)
                    model:ClearAllPoints()
                    model:SetAllPoints()
                end
            end)
        else
            model:SetSize(520, 580)
            model:SetPoint("TOP", st, "TOP", 0, -88)
            model:SetFrameLevel(st:GetFrameLevel() + 2)
            model:Show()
            st:HookScript("OnShow", function()
                model:Show()
                st.unitDirty = true
                UpdateTryOn(U.selEntry, U.selMeta)
            end)
            st:HookScript("OnHide", function() model:Hide() end)
        end
    end

    st.noEquip = Lbl(st, Azaath.L("Visualização disponível apenas para armas e armaduras", "Preview only available for weapons and armor"), U.fonts.B, 12, C.MUTED, "CENTER")
    st.noEquip:SetPoint("TOP", st.itemSub, "BOTTOM", 0, -6)
    st.noEquip:Hide()

    st.cmpText = Lbl(st, "", U.fonts.B, 12, C.TEXT_HI, "CENTER")
    st.cmpText:SetPoint("BOTTOM", st, "BOTTOM", 0, 58)
    st.cmpText:SetWidth(G.tryW - 48)
    st.cmpText:SetWordWrap(false)

    local bar = CreateFrame("Frame", nil, st)
    bar:SetPoint("BOTTOM", st, "BOTTOM", 0, 16)
    bar:SetSize(412, 36)

    local rotL = GlassPill(bar, 44, 34, "<", 14, false); rotL:SetPoint("LEFT", 0, 0)
    local spin = GlassPill(bar, 90, 34, Azaath.L("GIRAR", "SPIN"), 11, false); spin:SetPoint("LEFT", rotL, "RIGHT", 8, 0)
    local rotR = GlassPill(bar, 44, 34, ">", 14, false); rotR:SetPoint("LEFT", spin, "RIGHT", 8, 0)
    local only = GlassPill(bar, 104, 34, Azaath.L("SÓ A PEÇA", "ITEM ONLY"), 11, false); only:SetPoint("LEFT", rotR, "RIGHT", 10, 0)
    local close = GlassPill(bar, 96, 34, Azaath.L("FECHAR", "CLOSE"), 11, false); close:SetPoint("LEFT", only, "RIGHT", 8, 0)
    st.spinBtn, st.closeBtn = spin, close
    U.tryOnly = only

    rotL:SetScript("OnClick", function()
        PlayClick()
        U.modelFacing = U.modelFacing - 0.55
        if st.model and st.model.SetFacing then pcall(st.model.SetFacing, st.model, U.modelFacing) end
    end)
    rotR:SetScript("OnClick", function()
        PlayClick()
        U.modelFacing = U.modelFacing + 0.55
        if st.model and st.model.SetFacing then pcall(st.model.SetFacing, st.model, U.modelFacing) end
    end)
    spin:SetScript("OnClick", function()
        PlayClick()
        U.modelFacing = U.modelFacing + math.pi
        if st.model and st.model.SetFacing then pcall(st.model.SetFacing, st.model, U.modelFacing) end
    end)
    st.onlyBtn = only
    only:SetScript("OnClick", function()
        PlayClick()
        U.onlyPiece = not U.onlyPiece
        only:SetOn(U.onlyPiece)
        st.unitDirty = true
        UpdateTryOn(U.selEntry, U.selMeta)
    end)
    close:SetScript("OnClick", function()
        PlayClick()
        U.showTryOn = false
        M:Refresh()
    end)
end

--------------------------------------------------------------------------------
-- Pintura (filtros, árvore, cards, detalhe)
--------------------------------------------------------------------------------
local function TranslateQuality(q)
    if Azaath.IsPT() then
        local n = QUALITY_NAMES[q] or ""
        if n == "Épico" then return "ÉPICO" end
        if n == "Raro" then return "RARO" end
        if n == "Incomum" then return "INCOMUM" end
        if n == "Comum" then return "COMUM" end
        if n == "Lendário" then return "LENDÁRIO" end
        return Azaath.Upper(n)
    else
        if q == 5 then return "LEGENDARY"
        elseif q == 4 then return "EPIC"
        elseif q == 3 then return "RARE"
        elseif q == 2 then return "UNCOMMON"
        else return "COMMON" end
    end
end

function PaintTree()
    local Cats = Azaath.ItemCats
    local idr = Azaath:GetModule("ItemDrops")
    local pt = not (idr and idr.IsPt) or idr.IsPt()
    local rows = TreeRowsVisible()
    U.treeRows = rows
    U.treeOff = min(max(0, #rows - G.treeRows), max(0, U.treeOff or 0))
    for i = 1, G.treeRows do
        local r, n = U.treeBtns[i], rows[i + U.treeOff]
        r.node = n
        if n then
            local special = n.key == "all" or n.key == "fav"
            local d = special and 0 or (n.depth + 1)
            local label = n.key == "fav" and (pt and "Itens salvos" or "Saved items")
                or n.key == "all" and (pt and "Todas as categorias" or "All categories")
                or Cats.Label(n, pt)
            r.label:SetText(label)
            local cnt = U.counts and U.counts[n.key] or 0
            r.count:SetText(cnt > 0 and tostring(cnt) or "")
            local sel = U.cat == n.key
            local top = special or n.depth == 0
            r.bg:SetShown(top and not sel)
            r.selBg:SetShown(sel)
            if r.hl then r.hl:SetShown(r.hovered and not sel) end
            if n.kids then
                r.sign:SetText(U.expanded[n.key] and "−" or "+")
            else
                r.sign:SetText("−")
            end
            local indent = (d - 1) * 14
            r.sign:ClearAllPoints(); r.sign:SetPoint("LEFT", 12 + indent, 0)
            r.label:ClearAllPoints(); r.label:SetPoint("LEFT", 34 + indent, 0)
            if sel then
                r.label:SetTextColor(1, 1, 1)
            elseif r.hovered then
                r.label:SetTextColor(1, 1, 1)
            else
                r.label:SetTextColor(0.86, 0.90, 0.94)
            end
            r.count:SetTextColor(sel and 0.92 or 0.58, sel and 0.96 or 0.65, sel and 1 or 0.73)
            r:Show()
        else
            r:Hide()
        end
    end
    if U.allRow then
        local n = U.counts and U.counts["all"] or 0
        local onAll = U.cat == "all"
        U.allRow.count:SetText(n > 0 and tostring(n) or "")
        U.allRow.selBg:SetShown(onAll)
        if U.allRow.hl and onAll then U.allRow.hl:Hide() end
        U.allRow.count:SetTextColor(onAll and 0.92 or 0.58, onAll and 0.96 or 0.65, onAll and 1 or 0.73)
    end
    if U.savedBtn then
        local on = U.cat == "fav"
        if U.savedBtn.on then U.savedBtn.on:SetShown(on) end
        if U.savedBtn.bg then U.savedBtn.bg:SetShown(not on) end
    end
end

function PaintCards()
    local list = U.lastList or {}
    local cols = U.showTryOn and 1 or 3
    U.cols = cols
    local vis = cols * 4
    U.visibleCards = vis
    local maxOff = max(0, #list - vis)
    U.offset = min(maxOff, max(0, U.offset or 0))

    local selectedEntry
    if #list > 0 then
        for i = 1, #list do
            if list[i].entry.id == U.selectedID then selectedEntry = list[i].entry break end
        end
        if not selectedEntry then
            selectedEntry = list[1].entry
            U.selectedID = selectedEntry.id
            U.detailOff = 0
        end
    end
    U.selEntry = selectedEntry

    local visibleIDs = {}
    for i = 1, MAX_CARDS do
        local c = U.cards[i]
        local rec = (vis > 0 and i <= vis) and list[U.offset + i] or nil
        if rec then
            local it, src = rec.entry, rec.best
            visibleIDs[it.id] = true
            local meta = GetItemMeta(it.id, it.quality)
            local qc = QUALITY_COLORS[meta.quality] or QUALITY_COLORS[1]
            local col, row = (i - 1) % cols, floor((i - 1) / cols)
            c.rec = rec
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", G.centerX + col * (G.cardW + G.gapX), -(G.cardY + row * (G.cardH + G.gapY)))
            c.icon:SetTexture(meta.icon)
            c.qc = qc
            c.name:SetText(ItemName(it, meta))
            c.name:SetTextColor(qc[1], qc[2], qc[3])
            local slotStr = (meta.slot and meta.slot ~= "" and meta.slot) or meta.subType or meta.type or ""
            local subStr = (meta.subType and meta.subType ~= "" and meta.subType) or meta.type or ""
            c.sub:SetText(subStr .. (slotStr ~= "" and (" · " .. slotStr) or ""))
            local ilvl = meta.iLevel or it.iLvl or 0
            c.ilvl:SetText("iLvl " .. ilvl)
            local ch = (src and src.kind == "craft" and 100) or (src and src.vendor and 0) or (src and src.chance) or 0
            local pct = (ch or 0) / 100
            SetRing(c.ring, pct)
            if src and src.vendor and not src.chance then
                c.pct:SetText(Azaath.L("LOJA", "VENDOR"))
                c.cap:SetText("")
            elseif src and src.kind == "craft" and not src.chance then
                c.pct:SetText("100%")
                c.cap:SetText(Azaath.L("OFÍCIO", "CRAFT"))
            else
                c.pct:SetText(format("%.1f%%", (src and src.chance) or 0))
                c.cap:SetText(TranslateQuality(meta.quality))
            end
            c.pct:SetTextColor(0.90, 0.96, 1)
            -- local da fonte
            local tag, tagCol = Azaath.L("MUNDO", "WORLD"), C.cyanHi
            if src then
                if src.kind == "craft" then tag, tagCol = Azaath.L("OFÍCIO", "CRAFT"), C.goldHi
                elseif src.kind == "quest" then tag, tagCol = Azaath.L("MISSÃO", "QUEST"), { 0.40, 0.90, 0.55 }
                elseif src.vendor then tag, tagCol = Azaath.L("LOJA", "VENDOR"), C.cyanHi
                elseif src.kind == "instance" then tag, tagCol = Azaath.L("MASMORRA", "DUNGEON"), { 0.62, 0.72, 0.80 }
                elseif src.kind == "recipe" then tag, tagCol = Azaath.L("RECEITA", "RECIPE"), C.goldHi end
            end
            local locName = (src and src.name) or ""
            if src and src.kind == "instance" and src.map then locName = MapName(src.map) end
            if #locName > 18 then locName = locName:sub(1, 17) .. "…" end
            c.tagTxt:SetText(locName ~= "" and locName or tag)
            c.tagTxt:SetTextColor(tagCol[1], tagCol[2], tagCol[3])
            c.tag:SetWidth(max(64, c.tagTxt:GetStringWidth() + 18))
            c.tagTxt:SetWidth(max(58, c.tag:GetWidth() - 6))

            local idr = Azaath:GetModule("ItemDrops")
            local fav = idr and idr:IsFavorite(it.id)
            c.favTxt:SetText(Azaath.L("Favoritar", "Favorite"))
            c.favStar:SetVertexColor(fav and 0.97 or 0.55, fav and 0.87 or 0.62, fav and 0.64 or 0.69)
            local sel = U.selectedID == it.id
            c.isSelected = sel
            c.rarWash:SetVertexColor(qc[1], qc[2], qc[3])
            c.rarWash:SetAlpha(c.hovered and 0.32 or (sel and 0.28 or 0.20))
            c.slotRim:SetVertexColor(qc[1], qc[2], qc[3])
            c.slotRim:SetAlpha(c.hovered and 0.92 or (sel and 0.85 or 0.62))
            c.on:SetShown(sel)
            c.bg:SetShown(not sel)
            c.selAura:SetShown(sel)
            c.selGlint:SetShown(sel)
            if U.art then c:SetFrameLevel(U.art:GetFrameLevel() + (sel and 2 or 1)) end
            c:Show()
        else
            c.rec = nil
            c:Hide()
        end
    end

    U.visibleIDs = visibleIDs
    U.emptyList:ClearAllPoints()
    if U.showTryOn then
        U.emptyList:SetPoint("TOPLEFT", G.centerX + 14, -520)
        U.emptyList:SetWidth(G.cardW - 28)
    else
        U.emptyList:SetPoint("TOPLEFT", G.centerX + 20, -520)
        U.emptyList:SetWidth(G.centerW - 40)
    end
    U.emptyList:SetShown(#list == 0)
    local totTxt = (U.lastTotal and U.lastTotal > #list) and format(Azaath.L("%d+ de %d itens", "%d+ of %d items"), #list, U.lastTotal)
        or format("%d %s", #list, #list == 1 and "item" or Azaath.L("itens", "items"))
    U.titleCount:SetText("· " .. totTxt)

    if U.wheel then
        U.wheel:SetWidth(U.showTryOn and (G.cardW + 14) or G.centerW)
    end

    -- rolagem do catálogo
    if U.scrollTrack then
        local trackH = 4 * (G.cardH + G.gapY) - G.gapY
        local trackX = U.showTryOn and (G.centerX + G.cardW + 6) or (G.centerX + G.centerW - 2)
        U.scrollTrack:ClearAllPoints()
        U.scrollTrack:SetPoint("TOPLEFT", trackX, -G.cardY)
        U.scrollTrack:SetSize(4, trackH)
        if vis > 0 and #list > vis then
            local th = max(30, floor(trackH * vis / #list))
            local prog = maxOff > 0 and (U.offset / maxOff) or 0
            U.scrollThumb:SetHeight(th)
            U.scrollThumb:ClearAllPoints()
            U.scrollThumb:SetPoint("TOPLEFT", U.scrollTrack, "TOPLEFT", 0, -floor((trackH - th) * prog))
            U.scrollTrack:Show(); U.scrollThumb:Show()
        else
            U.scrollTrack:Hide(); U.scrollThumb:Hide()
        end
    end

    PaintDetail(selectedEntry)
end

local function FormatNum(n)
    n = tonumber(n) or 0
    return tostring(n)
end

function PaintDetail(entry)
    local card = U.itemCard
    if not entry then
        if card then card:Hide() end
        if U.cardMsg then U.cardMsg:Hide() end
        U.selEntry, U.selMeta, U.lastDetailID = nil, nil, nil
        return
    end

    if U.lastDetailID ~= entry.id then
        U.lastDetailID = entry.id
        U.cardOff = 0
    end

    local meta = GetItemMeta(entry.id, entry.quality)
    U.selEntry, U.selMeta = entry, meta
    U.codex = { entry = entry, meta = meta }

    local link = meta.link or ("item:" .. entry.id)
    local IC = Azaath:GetModule("ItemCard")
    local h = (card and IC and IC.FillPanelCard) and IC:FillPanelCard(card, link) or nil
    if not h then
        if card then card:Hide() end
        if U.cardView then
            U.cardViewH = G.cardViewH
            U.cardView:ClearAllPoints()
            U.cardView:SetPoint("TOPLEFT", G.detailX - G.panelX, -G.detailY)
            U.cardView:SetSize(G.detailW, G.cardViewH)
        end
        if _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
            Safe(_G.C_Item.RequestLoadItemDataByID, entry.id)
        end
        U.cardMsg:SetText(Azaath.L("Carregando o item…", "Loading item…"))
        U.cardMsg:Show()
    else
        U.cardMsg:Hide()
        -- Mantém em detailY quando cabe; se tiver mais linhas, expande para cima até detailTopY.
        local fullScale = G.detailW / 300
        local fullH = h * fullScale
        local bottomY = G.detailY + G.cardViewH
        local maxViewH = bottomY - G.detailTopY
        local viewTop, viewH
        if fullH <= G.cardViewH then
            viewTop, viewH = G.detailY, G.cardViewH
        elseif fullH <= maxViewH then
            viewH = fullH
            viewTop = bottomY - viewH
        else
            viewTop, viewH = G.detailTopY, maxViewH
        end
        U.cardViewH = viewH
        U.cardView:ClearAllPoints()
        U.cardView:SetPoint("TOPLEFT", G.detailX - G.panelX, -viewTop)
        U.cardView:SetSize(G.detailW, viewH)

        local s = min(fullScale, viewH / max(1, h))
        if s < 0.94 then s = 0.94 end
        card:SetScale(s)
        U.cardH = h * s
        U.cardX = (G.detailW - 300 * s) / 2
        U.cardOff = min(U.cardOff or 0, max(0, U.cardH - viewH))
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", U.cardView, "TOPLEFT", U.cardX, U.cardOff)
        card:SetFrameLevel(U.panel:GetFrameLevel() + 6)
        card:Show()
    end

    PaintSources(entry)
    UpdateChance(entry)
    UpdateTryOn(entry, meta)
end

function PaintSources(entry)
    local src = entry and entry.list and entry.list[1]
    if not src then
        U.srcName:SetText(Azaath.L("Fonte não registrada", "Unknown source"))
        U.srcL1:SetText(Azaath.L("O banco ainda não conhece a origem deste item.", "Database has no recorded source for this item."))
        U.srcL2:SetText("")
        U.srcTag:Hide()
        U.srcIcon:SetTexture(nil)
        return
    end
    U.srcTag:Show()
    U.srcName:SetText(src.name or Azaath.L("Fonte desconhecida", "Unknown source"))
    local dent = (src.map and src.map > 0) and MapName(src.map) or nil
    local areaName = (src.area and src.area > 0) and Safe(_G.C_Map.GetAreaInfo, src.area) or nil
    if src.kind == "craft" then
        U.srcL1:SetText(Azaath.L("Ofício", "Profession") .. (src.sub and (": " .. src.sub) or ""))
        U.srcL2:SetText(src.name or "")
    elseif src.vendor then
        U.srcL1:SetText(Azaath.L("Vendedor", "Vendor") .. (dent and (": " .. dent) or ""))
        U.srcL2:SetText(areaName or "")
    elseif src.kind == "quest" then
        U.srcL1:SetText(Azaath.L("Missão", "Quest") .. (dent and (": " .. dent) or ""))
        U.srcL2:SetText(areaName or "")
    elseif src.kind == "instance" then
        U.srcL1:SetText(Azaath.L("Masmorra: ", "Dungeon: ") .. (dent or Azaath.L("local não registrado", "unrecorded location")) .. (areaName and (" — " .. areaName) or ""))
        local info = dent and src.map and Safe(_G.C_Map.GetMapInfo, src.map) or nil
        local parentID = info and info.parentMapID
        U.srcL2:SetText((parentID and parentID > 0 and MapName(parentID)) or areaName or "")
    else
        U.srcL1:SetText(Azaath.L("Mundo Aberto", "Open World") .. (dent and (": " .. dent) or ""))
        U.srcL2:SetText(areaName or "")
    end
    local tag = Azaath.L("Chance ", "Chance ") .. format("%.1f%%", src.chance or 0)
    if src.vendor then tag = Azaath.L("À venda", "For sale")
    elseif src.kind == "craft" then tag = Azaath.L("Craftável", "Craftable")
    elseif src.kind == "quest" then tag = Azaath.L("Recompensa", "Reward") end
    U.srcTagTxt:SetText(tag)
    local tagW = max(76, U.srcTagTxt:GetStringWidth() + 24)
    U.srcTag:SetWidth(tagW)
    U.srcTagTxt:SetWidth(tagW - 8)
    U.srcName:SetWidth(max(120, (G.detailW - 28) - 80 - tagW - 22))

    local idx = ICON.pin
    local colr = { 0.62, 0.86, 0.96 }
    if src.kind == "craft" then idx, colr = ICON.box, { 0.93, 0.85, 0.66 }
    elseif src.vendor then idx, colr = ICON.coin, { 0.93, 0.85, 0.66 }
    elseif src.kind == "quest" then idx, colr = ICON.skull, { 0.40, 0.90, 0.55 }
    elseif src.kind == "instance" then idx, colr = ICON.skull, { 0.80, 0.86, 0.92 } end
    U.srcIcon:SetTexture(TEX.icons)
    U.srcIcon:SetTexCoord((idx % 8) / 8, ((idx % 8) + 1) / 8, floor(idx / 8) / 8, (floor(idx / 8) + 1) / 8)
    U.srcIcon:SetVertexColor(colr[1], colr[2], colr[3])
end

local function ChanceLabel(pct)
    if not pct or pct <= 0 then return Azaath.L("Chance não registrada", "Unrecorded drop rate"), Azaath.L("Sem amostra no banco", "No sample data available") end
    if pct >= 80 then return Azaath.L("Queda Garantida", "Guaranteed Drop"), Azaath.L("Praticamente sempre", "Almost always")
    elseif pct >= 40 then return Azaath.L("Queda Comum", "Common Drop"), format(Azaath.L("1 em ~%d abates", "1 in ~%d kills"), max(1, math.floor(100 / pct)))
    elseif pct >= 15 then return Azaath.L("Queda Incomum", "Uncommon Drop"), format(Azaath.L("1 em ~%d abates", "1 in ~%d kills"), max(1, math.floor(100 / pct)))
    elseif pct >= 5 then return Azaath.L("Queda Rara", "Rare Drop"), format(Azaath.L("1 em ~%d abates", "1 in ~%d kills"), max(1, math.floor(100 / pct)))
    else return Azaath.L("Queda Muito Rara", "Very Rare Drop"), format(Azaath.L("1 em ~%d abates", "1 in ~%d kills"), max(2, math.floor(100 / max(0.1, pct)))) end
end

function UpdateChance(entry)
    local src = entry and entry.list and entry.list[1]
    local pct = (src and src.chance) or 0
    if src and src.vendor then
        U.chancePct:SetText(Azaath.L("LOJA", "VENDOR"))
        U.chanceLabel:SetText(Azaath.L("À venda", "For sale"))
        U.chanceSub:SetText(src.name or "")
        U.chanceBar:SetWidth(0)
        U.chanceBar:Hide()
        if U.chanceBarBg then U.chanceBarBg:Hide() end
        SetRing(U.chanceRing, 0)
        U.chanceRing:SetVertexColor(0.94, 0.78, 0.38, 0.75)
        return
    end
    U.chanceBar:Show()
    if U.chanceBarBg then U.chanceBarBg:Show() end
    U.chanceRing:SetVertexColor(1, 1, 1, 1)
    local pctFrac = (pct or 0) / 100
    if src and src.kind == "craft" and not src.chance then
        U.chancePct:SetText("100%")
        U.chanceLabel:SetText(Azaath.L("Craftável", "Craftable"))
        U.chanceSub:SetText(Azaath.L("Receita de ofício", "Profession recipe"))
        SetRing(U.chanceRing, 1)
        U.chanceBar:SetWidth(U.chanceBar.maxW or 100)
        return
    end
    SetRing(U.chanceRing, pctFrac)
    U.chancePct:SetText(format("%.1f%%", pct))
    local lab, sub = ChanceLabel(pct)
    U.chanceLabel:SetText(lab)
    U.chanceSub:SetText(sub)
    local trackW = U.chanceBar.maxW or 200
    U.chanceBar:SetWidth(max(0, trackW * min(1, pctFrac)))
end

UpdateTryOn = function(entry, meta)
    local st = U.tryOnStage
    if not st then return end
    if not U.showTryOn then return end
    if not entry then
        st.itemSub:SetText("")
        st.cmpText:SetText("")
        st.noEquip:Hide()
        if st.model and st.model.Undress then pcall(st.model.Undress, st.model) end
        return
    end
    local qc = QUALITY_COLORS[(meta and meta.quality) or entry.quality] or QUALITY_COLORS[1]
    st.itemSub:SetText(ItemName(entry, meta))
    st.itemSub:SetTextColor(qc[1], qc[2], qc[3])
    if st.aura then st.aura:SetVertexColor(qc[1], qc[2], qc[3], 0.24) end
    local eq = GetEquippedInSlot(entry)
    if eq and eq.name then
        st.cmpText:SetText(Azaath.L("Equipado no slot: ", "Equipped in slot: ") .. eq.name .. ((eq.iLvl and eq.iLvl > 0) and (" (iLvl " .. eq.iLvl .. ")") or ""))
    elseif IsEquippable(entry) then
        st.cmpText:SetText(Azaath.L("Equipado no slot: nenhum item equipado", "Equipped in slot: empty"))
    else
        st.cmpText:SetText(Azaath.L("Item não equipável no modelo 3D", "Item cannot be previewed on 3D model"))
    end
    if U.tryOnly then U.tryOnly:SetOn(U.onlyPiece) end
    local m = st.model
    if not m then return end
    local equippable = IsEquippable(entry)
    st.noEquip:SetShown(not equippable)
    local id = entry.id
    local key = tostring(id) .. (U.onlyPiece and ":o" or ":f")
    if st.unitDirty then
        st.unitDirty = false
        st._dressKey, st._appliedKey = nil, nil
        pcall(m.SetUnit, m, "player")
    end
    if st._dressKey ~= key then
        st._dressKey, st._appliedKey = key, nil
        if U.onlyPiece then
            if m.Undress then pcall(m.Undress, m) end
        else
            if m.Dress then pcall(m.Dress, m) elseif m.SetUnit then pcall(m.SetUnit, m, "player") end
        end
    end
    if equippable and id and m.TryOn and st._appliedKey ~= key then
        local function Request()
            if _G.C_Item and _G.C_Item.RequestLoadItemDataByID then
                pcall(_G.C_Item.RequestLoadItemDataByID, id)
            end
        end
        local function Apply()
            local lk = GetItemMeta(id).link
            local okT, r = pcall(m.TryOn, m, lk or ("item:" .. id))
            if okT and r and r ~= 0 then
                st._appliedKey = key
                return true
            end
            return false
        end
        if not Apply() then
            Request()
            local rf = st._retryFrame
            if not rf then rf = CreateFrame("Frame"); st._retryFrame = rf end
            local acc, tries = 0, 0
            rf:SetScript("OnUpdate", function(self, dt)
                acc = acc + dt
                if acc < 2 then return end
                acc = 0
                tries = tries + 1
                local cur = U.selEntry
                if st._dressKey ~= key or st._appliedKey == key or not (cur and cur.id == id) or not st:IsShown() then
                    self:SetScript("OnUpdate", nil)
                    return
                end
                if Apply() then
                    self:SetScript("OnUpdate", nil)
                elseif tries >= 10 then
                    self:SetScript("OnUpdate", nil)
                    st.cmpText:SetText(Azaath.L("O jogo não consegue vestir este item no modelo 3D", "Game cannot display this item on the 3D model"))
                else
                    Request()
                end
            end)
        end
    end
    if m.SetFacing then pcall(m.SetFacing, m, U.modelFacing) end
end

TreeRowsVisible = function()
    local Cats = Azaath.ItemCats
    local onPath = {}
    local s = Cats and Cats.byKey[U.cat]
    while s do onPath[s.key] = true; s = s.parent end
    local rows = {}
    local function add(list)
        for _, n in ipairs(list) do
            if (U.counts and (U.counts[n.key] or 0) > 0) or onPath[n.key] or n.key == "weapon" then
                rows[#rows + 1] = n
                if n.kids and U.expanded[n.key] then add(n.kids) end
            end
        end
    end
    if Cats then add(Cats.TREE) end
    return rows
end

function UpdateFilterVisuals()
    local mapID = 0
    if U.zoneOnly and _G.C_Map and _G.C_Map.GetBestMapForUnit then
        mapID = Safe(_G.C_Map.GetBestMapForUnit, "player") or 0
    end
    U.zoneBtn:SetOn(U.zoneOnly)
    U.zoneBtn.label:SetText(U.zoneOnly and (Azaath.L("Zona: ", "Zone: ") .. MapName(mapID)) or Azaath.L("Todo o Mundo", "All World"))
    for _, b in ipairs(U.btns.origin) do b:SetOn(b.val == U.origin) end
    for _, b in ipairs(U.btns.level) do b:SetOn(b.val == U.level) end
    for _, b in ipairs(U.btns.qual) do b:SetOn(b.val == U.minQuality) end
    local label = U.sortMode == "chanceAsc" and Azaath.L("MENOR %", "LOWEST %") or (U.sortMode == "name" and Azaath.L("NOME (A–Z)", "NAME (A–Z)") or Azaath.L("MAIOR %", "HIGHEST %"))
    U.sortBtn.label:SetText(label)
    return mapID
end

--------------------------------------------------------------------------------
-- Refresh + entrada da página
--------------------------------------------------------------------------------
function M:Refresh()
    if not (U.page and U.page:IsShown()) then return end
    local idrops = Azaath:GetModule("ItemDrops")
    if not idrops then return end

    local mapID = UpdateFilterVisuals()
    U.counts = {}
    local list, total = idrops:Query({
        mapID      = mapID,
        query      = U.query,
        cat        = U.cat ~= "fav" and U.cat or nil,
        favOnly    = U.cat == "fav",
        counts     = U.counts,
        origin     = U.origin,
        level      = U.level,
        minQuality = U.minQuality,
        limit      = 0,
    })
    list = list or {}
    if U.sortMode == "chanceAsc" then
        table.sort(list, function(a, b)
            return (a.best and a.best.chance or 0) < (b.best and b.best.chance or 0)
        end)
    elseif U.sortMode == "name" then
        table.sort(list, function(a, b) return (a.entry.name or "") < (b.entry.name or "") end)
    end
    U.lastList = list
    U.lastTotal = total or #list

    if U.tryBtn then
        if U.tryBtn.on then U.tryBtn.on:SetShown(U.showTryOn) end
        if U.tryBtn.bg then U.tryBtn.bg:SetShown(not U.showTryOn) end
        local col = U.showTryOn and C.cyanHi or { 0.95, 0.89, 0.74 }
        U.tryBtn.txt:SetTextColor(col[1], col[2], col[3])
    end

    if U.tryOnStage then
        U.tryOnStage:SetShown(U.showTryOn)
    end
    PaintTree()
    PaintCards()
end

function M:GetFonts() return U.fonts end

function M:BuildPage(parent, cw, ch)
    if not parent or parent.drops then return end
    parent.drops = true
    U.page = parent

    local md = Azaath.media or {}
    U.fonts = {
        C  = md.fontCinzel or md.fontTitleB or GameFontNormal:GetFont(),
        CB = md.fontTitleB or GameFontNormal:GetFont(),
        SB = md.fontBDOB or md.fontBold or md.fontBDO or md.font or GameFontNormal:GetFont(),
        B  = md.fontBDO or md.fontBody or md.font or GameFontNormal:GetFont(),
    }

    local root = (parent:GetParent() and parent:GetParent():GetParent()) or UIParent
    local art = CreateFrame("Frame", nil, parent)
    art:SetSize(ART_W, ART_H)
    art:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    art:SetFrameLevel(parent:GetFrameLevel())
    U.art = art

    local function Fit()
        local w, h = root:GetWidth(), root:GetHeight()
        if not (w and h and w > 0 and h > 0) then w, h = UIParent:GetWidth(), UIParent:GetHeight() end
        art:SetScale(max(w / ART_W, h / ART_H))
    end
    Fit()
    parent:HookScript("OnShow", function()
        Fit()
        if U.showTryOn then U.tryOnStage.unitDirty = true end
    end)

    local bg = AddTex(art, "BACKGROUND", -2, TEX.bg)
    bg:SetAllPoints(art)
    local veil = art:CreateTexture(nil, "BACKGROUND", nil, -1)
    veil:SetAllPoints(art)
    veil:SetColorTexture(0.02, 0.05, 0.08, 0.18)

    U.btns = { origin = {}, level = {}, qual = {} }
    BuildTopBar(art)
    BuildSidebar(art)
    BuildCatalog(art)
    BuildDetail(art)
    BuildTryOn(art)

    -- largura disponível da barra de chance (mesma da barra de trás)
    U.chanceBar.maxW = G.detailW - 28 - 104

    Azaath:RegisterRelocalize(function()
        if U.searchBox and U.searchBox.placeholder then
            U.searchBox.placeholder:SetText(Azaath.L("Buscar equipamento, chefe, zona ou receita...", "Search gear, boss, zone, or recipe..."))
        end
        if U.lvlLabel then U.lvlLabel:SetText(Azaath.L("NÍVEL:", "LEVEL:")) end
        if U.rarLabel then U.rarLabel:SetText(Azaath.L("RARIDADE:", "RARITY:")) end
        for _, grp in ipairs({ U.btns.origin, U.btns.level, U.btns.qual }) do
            for _, b in ipairs(grp or {}) do
                if b.def and b.def.pt then b.label:SetText(Azaath.L(b.def.pt, b.def.en)) end
            end
        end
        if U.savedTxt then U.savedTxt:SetText(Azaath.L("Itens salvos", "Saved items")) end
        if U.allLbl then U.allLbl:SetText(Azaath.L("Todas as categorias", "All categories")) end
        if U.title then U.title:SetText(Azaath.L("ESPÓLIO", "RELIQUARY")) end
        if U.emptyList then U.emptyList:SetText(Azaath.L("Nenhuma relíquia encontrada com estes filtros.", "No items found matching these filters.")) end
        if U.srcDiv then U.srcDiv:SetText(Azaath.L("ONDE OBTER", "WHERE TO OBTAIN")) end
        if U.chanceDiv then U.chanceDiv:SetText(Azaath.L("CHANCE DE DROP", "DROP CHANCE")) end
        if U.tryBtn and U.tryBtn.txt then U.tryBtn.txt:SetText(Azaath.L("PROVADOR 3D", "3D DRESSING ROOM")) end
        if U.tryOnStage then
            if U.tryOnStage.hdr then U.tryOnStage.hdr:SetText(Azaath.L("PROVADOR 3D", "3D DRESSING ROOM")) end
            if U.tryOnStage.noEquip then U.tryOnStage.noEquip:SetText(Azaath.L("Visualização disponível apenas para armas e armaduras", "Preview only available for weapons and armor")) end
            if U.tryOnStage.spinBtn then U.tryOnStage.spinBtn.label:SetText(Azaath.L("GIRAR", "SPIN")) end
            if U.tryOnStage.onlyBtn then U.tryOnStage.onlyBtn.label:SetText(Azaath.L("SÓ A PEÇA", "ITEM ONLY")) end
            if U.tryOnStage.closeBtn then U.tryOnStage.closeBtn.label:SetText(Azaath.L("FECHAR", "CLOSE")) end
        end
        M:Refresh()
    end)

    local ev = CreateFrame("Frame", nil, parent)
    local pendingPaint, wait, searchWait = false, 0, 0
    pcall(ev.RegisterEvent, ev, "GET_ITEM_INFO_RECEIVED")
    pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
    ev:SetScript("OnEvent", function(_, _, itemID, success)
        if not parent:IsShown() then return end
        if itemID and success == false and U.visibleIDs and U.visibleIDs[itemID] then return end
        pendingPaint = true
    end)
    ev:SetScript("OnUpdate", function(_, elapsed)
        if not parent:IsShown() then return end
        elapsed = min(elapsed or 0, 0.05)
        U.animClock = (U.animClock or 0) + elapsed
        local pulse = 0.32 + 0.30 * (0.5 + 0.5 * math.sin(U.animClock * 2.2))
        local prog = (U.animClock * 0.28) % 1.0
        local glintAlpha = math.sin(math.pi * prog) * 0.62
        local glintX = (prog - 0.5) * (G.cardW - 88)
        for i = 1, MAX_CARDS do
            local c = U.cards[i]
            if c and c:IsShown() and c.isSelected then
                if c.selAura then c.selAura:SetAlpha(pulse) end
                if c.selGlint then
                    c.selGlint:ClearAllPoints()
                    c.selGlint:SetPoint("CENTER", c, "TOP", glintX, -1)
                    c.selGlint:SetAlpha(glintAlpha)
                end
            end
        end
        if U.searchDirty then
            searchWait = searchWait + elapsed
            if searchWait >= 0.14 then
                searchWait = 0
                U.searchDirty = false
                M:Refresh()
            end
        end
        if pendingPaint then
            wait = wait + elapsed
            if wait >= 0.30 then
                wait, pendingPaint = 0, false
                PaintCards()
            end
        end
    end)
end

M.H, M.C, M.QUALITY_COLORS = H, C, QUALITY_COLORS
M.GetItemMeta, M.PlayClick, M.ItemName, M.LinkItemToChat = GetItemMeta, PlayClick, ItemName, LinkItemToChat


