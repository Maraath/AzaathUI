-- Stub mínimo do ambiente WoW para carregar e exercitar SheetDrops.lua fora do jogo.
local log = {}
local function warn(msg) log[#log + 1] = msg end

---------------------------------------------------------------- widgets
local Frame = {}
Frame.__index = Frame
local function newFrame(kind, name, parent)
    local f = setmetatable({
        kind = kind, name = name, parent = parent, shown = true, w = 100, h = 100,
        level = 1, scripts = {}, children = {}, points = {}, texList = {}, fsList = {},
        vertex = { 1, 1, 1, 1 }, textColor = { 1, 1, 1, 1 }, justify = "LEFT",
    }, Frame)
    if parent and parent.children then parent.children[#parent.children + 1] = f end
    return f
end
function Frame:SetSize(w, h) self.w, self.h = w, h; self.sized = true end
function Frame:SetWidth(w) self.w = w; self.sized = true; self.sizedW = true end
function Frame:SetHeight(h) self.h = h; self.sizedH = true end
function Frame:GetWidth() return self.w end
function Frame:GetHeight() return self.h end
function Frame:SetPoint(p, a, b, c, d)
    local pt = { point = p }
    if type(a) == "number" then
        pt.x, pt.y = a, b
    else
        pt.rel, pt.relPoint, pt.x, pt.y = a, b, c or 0, d or 0
    end
    self.points[#self.points + 1] = pt
    self.point = pt
end
function Frame:SetAllPoints() self.allPoints = true end
function Frame:ClearAllPoints() self.points = {}; self.point = nil; self.allPoints = false end
function Frame:SetScript(ev, fn) self.scripts[ev] = fn end
function Frame:GetScript(ev) return self.scripts[ev] end
function Frame:GetName() return self.name end
function Frame:HookScript(ev, fn) self.scripts[ev .. "_hook"] = fn end
function Frame:RegisterEvent() end
function Frame:UnregisterEvent() end
function Frame:EnableMouse() end
function Frame:EnableMouseWheel() end
function Frame:SetFrameLevel(l) self.level = l end
function Frame:GetFrameLevel() return self.level end
function Frame:SetParent(p)
    if self.parent and self.parent.children then
        for i = #self.parent.children, 1, -1 do
            if self.parent.children[i] == self then table.remove(self.parent.children, i) end
        end
    end
    self.parent = p
    if p and p.children then p.children[#p.children + 1] = self end
end
function Frame:GetParent() return self.parent end
function Frame:Show() self.shown = true; local h = self.scripts.OnShow_hook or self.scripts.OnShow; if h then h(self) end end
function Frame:Hide() self.shown = false end
function Frame:IsShown() return self.shown end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:SetAlpha(v) self.alpha = v end
function Frame:GetAlpha() return self.alpha or 1 end
function Frame:SetToplevel() end
function Frame:SetClampedToScreen() end
function Frame:SetClipsChildren() end
function Frame:SetFrameStrata() end
function Frame:GetFrameStrata() return self.strata or "MEDIUM" end
function Frame:SetHitRectInsets() end
function Frame:SetMouseClickEnabled() end
function Frame:SetPropagateMouseClicks() end
function Frame:SetPropagateMouseMotion() end
function Frame:SetID() end
function Frame:GetID() return 0 end
function Frame:IsObjectType(t) return t == self.kind end
function Frame:GetObjectType() return self.kind end
function Frame:CreateTexture(name, layer, template, sub)
    local t = setmetatable({ kind = "Texture", parent = self, layer = layer or "ARTWORK",
        sub = sub or 0, shown = true, w = 1, h = 1, scripts = {}, points = {},
        vertex = { 1, 1, 1, 1 } }, Frame)
    self.texList[#self.texList + 1] = t
    return t
end
function Frame:CreateFontString(name, layer, template)
    local s = setmetatable({ kind = "FontString", parent = self, layer = layer or "OVERLAY",
        text = "", fw = nil, shown = true, w = 1, h = 12, scripts = {}, points = {},
        vertex = { 1, 1, 1, 1 }, textColor = { 1, 1, 1, 1 }, justify = "LEFT" }, Frame)
    self.fsList[#self.fsList + 1] = s
    return s
end
function Frame:SetVertexColor(r, g, b, a) self.vertex = { r or 1, g or 1, b or 1, a or 1 } end
function Frame:SetColorTexture(r, g, b, a) self.solid = { r or 1, g or 1, b or 1, a or 1 } end
function Frame:SetTexture(v) self.texture = v end
function Frame:SetTexCoord(...) self.uv = { ... } end
function Frame:SetGradientAlpha(dir, r1, g1, b1, a1, r2, g2, b2, a2)
    self.grad = { dir = dir, c1 = { r1, g1, b1, a1 }, c2 = { r2, g2, b2, a2 } }
end
function Frame:SetGradient(dir, c1, c2)
    local function cc(c) return { c and c.r or 1, c and c.g or 1, c and c.b or 1, c and c.a or 1 } end
    self.grad = { dir = dir, c1 = cc(c1), c2 = cc(c2) }
end
function Frame:SetBlendMode() end
function Frame:SetFont(font, size) self.font, self.size = font, size end
function Frame:GetFont() return self.font, self.size end
function Frame:SetText(t) self.text = (t ~= nil) and tostring(t) or nil end
function Frame:GetText() return self.text end
function Frame:SetTextColor(r, g, b, a) self.textColor = { r or 1, g or 1, b or 1, a or 1 } end
function Frame:GetTextColor() return self.textColor[1], self.textColor[2], self.textColor[3] end
function Frame:SetJustifyH(j) self.justify = j end
function Frame:SetJustifyV() end
function Frame:SetWordWrap() end
function Frame:SetMaxLines() end
function Frame:GetStringWidth()
    if not self.text then return 0 end
    local n = #tostring(self.text)
    return n * ((self.size or 12) * 0.52)
end
function Frame:GetStringHeight() return (self.size or 12) * 1.2 end
function Frame:SetShadowOffset() end
function Frame:SetShadowColor() end
function Frame:SetAutoFocus() end
function Frame:SetFontObject() end
function Frame:SetTextInsets() end
function Frame:SetMaxLetters() end
function Frame:ClearFocus() end
function Frame:SetFocus() end
function Frame:SetTextScale() end
function Frame:SetNonSpaceWrap() end
function Frame:SetHyperlink() end
function Frame:AddLine() end
function Frame:ClearLines() end
function Frame:NumLines() return 12 end
function Frame:SetOwner() end
function Frame:SetFrameStrataEx() end
function Frame:SetMinResize() end
function Frame:SetResizable() end
function Frame:StartMoving() end
function Frame:StopMovingOrSizing() end
function Frame:SetBackdrop() end


function Frame:SetScale(v) self.scale = v end
function Frame:GetScale() return self.scale or 1 end
function Frame:SetDrawLayer() end
function Frame:SetHorizTile() end
function Frame:SetVertTile() end
function Frame:SetRotation() end
function Frame:SetDesaturated() end
function Frame:SetMask() end
function Frame:SetIgnoreParentAlpha() end
function Frame:SetIgnoreParentScale() end
function Frame:SetMouseMotionEnabled() end
function Frame:SetHighlightTexture() end
function Frame:SetPushedTexture() end
function Frame:SetNormalTexture() end
function Frame:SetDisabledTexture() end
function Frame:SetChecked() end
function Frame:GetChecked() return false end
function Frame:SetButtonState() end
function Frame:RegisterForClicks() end
function Frame:SetEnabled() end
function Frame:IsEnabled() return true end
function Frame:LockHighlight() end
function Frame:UnlockHighlight() end
function Frame:SetMotionScriptsWhileDisabled() end
function Frame:SetJustifyH(j) self.justify = j end
function Frame:SetTextHeight() end
function Frame:SetSpacing() end
function Frame:SetIndentedWordWrap() end
function Frame:GetStringWidth() if not self.text then return 0 end return #tostring(self.text) * ((self.size or 12) * 0.52) end

local function CreateFrame(kind, name, parent, template)
    return newFrame(kind, name, parent)
end

local UIParent = newFrame("Frame", "UIParent", nil)
UIParent.w, UIParent.h = 1920, 1080

local GameTooltip = newFrame("GameTooltip", "GameTooltip", UIParent)
local WorldFrame = newFrame("Frame", "WorldFrame", nil)

local GameFontNormal = {
    GetFont = function() return "Fonts\\FRIZQT__.TTF", 12 end,
}

---------------------------------------------------------------- Azaath
local Azaath = {}
Azaath.media = {
    font = "Fonts\\ARIALN.TTF", fontBody = "Fonts\\ARIALN.TTF",
    fontTitleB = "Fonts\\FRIZQT__.TTF", fontCinzel = "Fonts\\FRIZQT__.TTF",
    fontCard = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\NotoSans-SemiBold.ttf",
    fontCardR = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\NotoSans-Medium.ttf",
    fontBDO = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\NotoSans-Medium.ttf",
    fontBDOB = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\NotoSans-SemiBold.ttf",
    fontBold = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\PTSans-Bold.ttf",
    blank = "Interface\\Buttons\\WHITE8X8",
}
function Azaath:NewModule(name)
    local m = { name = name }
    self.modules = self.modules or {}
    self.modules[name] = m
    return m
end
function Azaath:GetModule(name)
    return self.modules and self.modules[name] or nil
end
Azaath.API = {
    GetItemInfo = function(link) return C_Item.GetItemInfo(link) end,
    GetItemInfoInstant = function(link) return nil, nil, nil, nil, 'Interface\\Icons\\INV_Chest_Plate06' end,
}
Azaath.db = { skins = { itemCard = true, itemCardScale = 1 }, auction = {} }

function Azaath.Gradient(tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    if tex and tex.SetGradientAlpha then tex:SetGradientAlpha(orientation, r1, g1, b1, a1, r2, g2, b2, a2) end
end
function Azaath.PlaySound() end
function Azaath.Upper(s) return string.upper(s or "") end
function Azaath.IsSecret(v) return false end
function Azaath.LogError(e) warn("ERROR " .. tostring(e)) end

local QUAL = { [0] = { .62, .62, .62 }, [1] = { .95, .95, .95 }, [2] = { .18, .96, .34 },
    [3] = { .22, .66, 1 }, [4] = { .78, .44, 1 }, [5] = { 1, .58, .12 } }

-- ItemCats
local Cats = { TREE = {}, byKey = {} }
local function node(key, pt, en, kids, parent, depth)
    local n = { key = key, pt = pt, en = en, kids = kids, parent = parent, depth = depth or 0 }
    Cats.byKey[key] = n
    for _, k in ipairs(kids or {}) do k.parent = n; k.depth = n.depth + 1 end
    return n
end
local swords = node("weapon.1h.sword", "Espadas", "Swords")
local daggers = node("weapon.1h.dagger", "Adagas", "Daggers")
local axes = node("weapon.1h.axe", "Machados", "Axes")
local oneh = node("weapon.1h", "Uma mão", "One-Handed", { swords, daggers, axes })
local twoh = node("weapon.2h", "Duas mãos", "Two-Handed")
local weapon = node("weapon", "Armas", "Weapons", { oneh, twoh })
local armor = node("armor", "Armaduras", "Armor")
Cats.TREE = { weapon, armor }
function Cats.Label(n, pt) return pt and n.pt or n.en end
function Cats.Classify(e) return { "weapon.1h.dagger" } end
Azaath.ItemCats = Cats
for i, n in ipairs(Cats.TREE) do n.depth = 0 end

-- ItemDrops
local IDR = { pt = true, favs = {} }
IDR.items = {}
local names = { "Acerta-peito", "Lâmina Sombria", "Presa da Víbora", "Fúria Espectral", "Estilhaço Rúnico",
    "Punhal da Névoa", "Talho do Carrasco", "Espada de Stratholme", "Gume Crepuscular", "Ferroada Óssea",
    "Saqueador Arcano", "Dente Rubro", "Anel de Acuidade", "Manto Envolto" }
for i = 1, #names do
    local rec = {
        entry = { id = 1000 + i, name = names[i], quality = (i % 3 == 0) and 3 or 4,
            iLvl = 55 + i, reqLevel = 50 + i, classID = 2, invType = 13,
            list = { {
                name = "Barão Rivendare", kind = "instance", chance = (i * 3.1) % 40,
                map = 2017, area = 0, key = "stratholme",
            } },
            stats = "dmin10dmax20speed1900agi4",
        },
        best = { name = "Barão Rivendare", kind = "instance", chance = (i * 3.1) % 40, map = 2017 },
    }
    IDR.items[i] = rec
end
function IDR:IsPt() return true end
function IDR:IsFavorite() return false end
function IDR:ToggleFavorite() end
function IDR:DisplayName(e) return e.name end
function IDR:MarkMissing() return false end
function IDR:Query(opts)
    local list = {}
    for _, r in ipairs(self.items) do
        if not opts.cat or true then list[#list + 1] = r end
    end
    if opts.counts then
        opts.counts["weapon"] = 1949
        opts.counts["weapon.1h"] = 879
        opts.counts["weapon.1h.sword"] = 221
        opts.counts["weapon.1h.dagger"] = 249
        opts.counts["weapon.1h.axe"] = 140
        opts.counts["weapon.2h"] = 676
        opts.counts["armor"] = 6142
        opts.counts["acc"] = 2069
        opts.counts["cons"] = 937
        opts.counts["recipe"] = 1398
        opts.counts["mats"] = 348
        opts.counts["container"] = 109
        opts.counts["quest"] = 2160
        opts.counts["key"] = 55
        opts.counts["misc"] = 915
        opts.counts["all"] = 16081
    end
    return list, #list
end
Azaath.modules = { ItemDrops = IDR }

---------------------------------------------------------------- globais restantes
SlashCmdList = SlashCmdList or {}
UISpecialFrames = {}
function GetLocale() return "ptBR" end
function IsModifiedClick() return false end
function GetCursorPosition() return 0 end
function C_Map_GetBestMapForUnit() return 0 end
function C_Map_GetMapInfo(id) return { name = "Stratholme", mapID = id } end
C_Map = {
    GetBestMapForUnit = C_Map_GetBestMapForUnit,
    GetMapInfo = C_Map_GetMapInfo,
    GetAreaInfo = function() return "Ala Morta" end,
}
C_Item = {
    GetItemInfo = function(x)
        local id = type(x) == "number" and x or tonumber(tostring(x):match("item:(%d+)")) or 1001
        local link = "item:" .. id
        local q = (id % 3 == 0) and 3 or 2
        return "Abraço do Ursino", link, q, 58, 55, "Armadura", "Placas", 1, "INVTYPE_CHEST", "Interface\\Icons\\INV_Chest_Plate06",
            15108, 4, 4, 1, 0, 0, false
    end,
    GetItemIconByID = function() return "Interface\\Icons\\INV_Sword_39" end,
    RequestLoadItemDataByID = function() end,
}
function GetItemInfo(id)
    return C_Item.GetItemInfo(id)
end
function GetInventoryItemLink() return nil end
function CreateColor(r, g, b, a)
    return { r = r, g = g, b = b, a = a }
end
CreateFrame = CreateFrame
BackdropTemplateMixin = {}
Mixin = function() end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SLASH_AZTRY1 = nil


-- linhas de tooltip falsas para exercitar o card de detalhes
local TIP_LINES = {
    [1] = { 'Abraço do Ursino', 0.38, 0.95, 0.30 },
    [2] = { 'Nível do item: 58', 0.90, 0.78, 0.52 },
    [3] = { 'Torso', 1, 1, 1 },
    [4] = { '552 Armadura', 1, 1, 1 },
    [5] = { '+17 Agilidade', 0, 1, 0 },
    [6] = { 'Equipar: Defesa aumentada em +10.', 0.10, 0.80, 1.00 },
    [7] = { 'Vincula-se ao ser recolhido', 0, 1, 0 },
    [8] = { 'Você não coletou esta aparência', 1, 1, 1 },
    [9] = { 'Preço de Venda: 1g 51s 8c', 1, 1, 1 },
}
local TIP_RIGHT = { [3] = 'Placas' }
for i = 1, 12 do
    local L = TIP_LINES[i] or { '', 1, 1, 1 }
    _G['AzaathUIDropsScanTipTextLeft' .. i] = {
        GetText = function() return L[1] end,
        GetTextColor = function() return L[2], L[3], L[4] end,
        IsShown = function() return true end,
    }
end

-- cada GameTooltip nomeado ganha as suas fontstrings TextLeft/Right
local baseCreateFrame = CreateFrame
CreateFrame = function(kind, name, parent, template)
    local f = baseCreateFrame(kind, name, parent, template)
    if kind == "GameTooltip" and name then
        for i2 = 1, 12 do
            local L = TIP_LINES[i2] or { '', 1, 1, 1 }
            _G[name .. 'TextLeft' .. i2] = {
                GetText = function() return L[1] end,
                GetTextColor = function() return L[2], L[3], L[4] end,
                IsShown = function() return true end,
            }
            local RT = TIP_RIGHT[i2]
            _G[name .. 'TextRight' .. i2] = {
                GetText = function() return RT end,
                GetTextColor = function() return 1, 1, 1 end,
                IsShown = function() return RT ~= nil end,
            }
        end
        _G[name .. 'MoneyFrame1'] = { IsShown = function() return false end, staticMoney = nil }
    end
    return f
end

-- strings do cliente usadas pelo ItemCard para classificar as linhas
_G.ITEM_QUALITY0_DESC = "Pobre"
_G.ITEM_QUALITY1_DESC = "Comum"
_G.ITEM_QUALITY2_DESC = "Incomum"
_G.ITEM_QUALITY3_DESC = "Raro"
_G.ITEM_QUALITY4_DESC = "Épico"
_G.ITEM_LEVEL = "Nível do item: %d"
_G.ITEM_LEVEL_ALT = "Nível %d"
_G.ARMOR_TEMPLATE = "%d Armadura"
_G.SELL_PRICE = "Preço de Venda:"
_G.ITEM_UNSELLABLE = "Não pode ser vendido"
_G.ITEM_SPELL_TRIGGER_ONEQUIP = "Equipar: "
_G.ITEM_SPELL_TRIGGER_ONUSE = "Usar: "
_G.ITEM_SPELL_TRIGGER_ONPROC = "Chance ao acertar: "
_G.ITEM_BIND_ON_PICKUP = "Vincula-se ao ser recolhido"
_G.ITEM_BIND_ON_EQUIP = "Vincula-se quando equipado"
_G.ITEM_BIND_QUEST = "Vincula-se à missão"
_G.ITEM_UNIQUE = "Único"
_G.ITEM_UNIQUE_EQUIPPABLE = "Único-equipado"
_G.ITEM_MIN_LEVEL = "Requer Nível %d"
_G.DURABILITY_TEMPLATE = "Durabilidade %d / %d"
_G.CURRENTLY_EQUIPPED = "Equipado no momento"
_G.INVTYPE_CHEST = "Torso"
_G.INVTYPE_WEAPON = "Arma de uma mão"
_G.INVTYPE_HEAD = "Cabeça"
_G.SKILL = "Habilidade"

-- expõe os globais usados pelo addon
_G.CreateFrame = CreateFrame
_G.UIParent = UIParent
_G.WorldFrame = WorldFrame
_G.GameTooltip = GameTooltip
_G.GameFontNormal = GameFontNormal
_G.C_Map = C_Map
_G.C_Item = C_Item
_G.GetLocale = GetLocale
_G.IsModifiedClick = IsModifiedClick
_G.GetCursorPosition = GetCursorPosition
_G.CreateColor = CreateColor
_G.Mixin = Mixin
_G.DEFAULT_CHAT_FRAME = DEFAULT_CHAT_FRAME
_G.UISpecialFrames = UISpecialFrames
_G.SlashCmdList = SlashCmdList
_G.GetItemInfo = GetItemInfo
_G.GetInventoryItemLink = GetInventoryItemLink
_G.BackdropTemplateMixin = BackdropTemplateMixin
_G.Azaath = Azaath

return { Azaath = Azaath, UIParent = UIParent, GameTooltip = GameTooltip, log = log, warn = warn }
