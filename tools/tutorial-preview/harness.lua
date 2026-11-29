-- Carrega o Tutorial.lua no stub do cliente (tools/drops-espolio/stub.lua)
-- e monta a janela, para testes e prévia. Uso: python tools/tutorial-preview/run.py
local STUB = _G.STUB_PATH
local LOCALE = _G.LOCALE_PATH
local TUT = _G.TUT_PATH

local stub = assert(loadfile(STUB))()
local Azaath = stub.Azaath
local UIParent = stub.UIParent

local mt = getmetatable(CreateFrame("Frame"))
function mt:SetBackdropColor(r, g, b, a) self.bgColor = { r, g, b, a } end
function mt:SetBackdropBorderColor(r, g, b, a) self.bdColor = { r, g, b, a } end
function mt:GetBackdropColor() local c = self.bgColor or { 0, 0, 0, 0 }; return c[1], c[2], c[3], c[4] end
function mt:SetShadowColor() end
function mt:SetMinimumWidth() end
function mt:SetShown(v) self.shown = v and true or false end
function mt:IsMouseOver() return false end
function mt:SetToplevel() end
function mt:SetWidth(w) self.w = w; self.sizedW = true; self.wrapWidth = w end
function mt:GetStringHeight()
    local size = self.size or 12
    if self.text and self.wrapWidth and self.wrapWidth > 0 then
        local per = math.max(1, math.floor(self.wrapWidth / (size * 0.52)))
        local lines = math.max(1, math.ceil(#tostring(self.text) / per))
        return lines * size * 1.2
    end
    return size * 1.2
end
function mt:RegisterForDrag() end
function mt:SetMovable() end
function mt:StartMoving() end
function mt:StopMovingOrSizing() end
function mt:SetClampedToScreen() end
function mt:SetFrameStrata() end
function mt:SetBackdrop(bd) self.backdrop = bd end
function mt:EnableKeyboard() end
function mt:SetPropagateKeyboardInput() end

Azaath.media.font = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\PTSans-Regular.ttf"
Azaath.media.fontBold = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\PTSans-Bold.ttf"
Azaath.media.fontTitle = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\IMFePIit28P.ttf"
Azaath.media.fontTitleB = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\Cinzel-Bold.ttf"
Azaath.media.fontItalic = "Interface\\AddOns\\AzaathUI\\Media\\Fonts\\IMFePIit28P.ttf"
Azaath.colors = {
    gold = { 0.79, 0.66, 0.42 }, cream = { 0.93, 0.90, 0.83 },
    accent = { 0.96, 0.78, 0.38 }, dark = { 0.07, 0.085, 0.10 },
    dim = { 0.58, 0.60, 0.60 }, parchment = { 0.87, 0.85, 0.80 },
    slate = { 0.34, 0.38, 0.42 },
}
Azaath.db = {
    config = { lang = "ptBR", scale = 1 },
    skin = "modern",
    actionbars = { layout = "az", bars = 3, enabled = true, stance = { enabled = true }, pet = { enabled = true } },
    inventory = { style = "azaath", openMode = "camera", enabled = true },
    nameplates = { enabled = true, style = "auto", castBar = true, comboPoints = true },
    unitframes = { player = { enabled = true }, target = { enabled = true } },
    hideBlizzard = { actionBars = true, playerFrame = true, targetFrame = true, minimap = true },
    minimap = { enabled = true }, worldmap = { enabled = true }, questtracker = { enabled = true },
    sheet = { enabled = true }, questnav = { magicPath = true }, olho = { enabled = true },
    compass = { enabled = true },
    actioncam = { enabled = true },
    castbar = { player = { enabled = true } }, auras = { playerBuffs = { enabled = true } },
    combattext = { enabled = true }, lootBeam = { enabled = true }, lootCelebration = { enabled = true },
    rotation = { enabled = true },
    setup = { seen = true, done = false },
    tutorial = { seen = false, done = false, step = 1 },
    modules = {}, skins = {},
}
Azaath.freshDB = true
function Azaath:Print() end
function Azaath.LogError(e) stub.warn(tostring(e)) end
function Azaath.SetBackdrop(f, bd) if f and f.SetBackdrop then f:SetBackdrop(bd) end end
function Azaath.Upper(s) return string.upper(s or "") end
function Azaath.PlaySound() end
Azaath.commands = {}
for _, k in ipairs({ "char", "bag", "map", "config", "edit", "plates", "olho", "saques" }) do
    Azaath.commands[k] = function() end
end

C_Timer = { After = function(_, fn) if fn then fn() end end }
function InCombatLockdown() return false end
function ReloadUI() _G.RELOADED = true end
UISpecialFrames = {}

-- bindings falsas para testar a escolha da tecla do mouse look
local BINDINGS = {}
function GetBindingKey(cmd) return BINDINGS[cmd] end
function SetBinding(key, cmd)
    if not cmd then
        for c, k in pairs(BINDINGS) do if k == key then BINDINGS[c] = nil end end
        return true
    end
    BINDINGS[cmd] = key
    return true
end
function GetBindingText(key) return key end
function SaveBindings() end
function GetCurrentBindingSet() return 1 end
function IsAltKeyDown() return false end
function IsControlKeyDown() return false end
function IsShiftKeyDown() return false end

-- Locale.lua define U.L (textos reais) e U.STR
assert(loadfile(LOCALE))("AzaathUI", Azaath)
local U = Azaath.ConfigUI

U.C = {
    gold = Azaath.colors.gold, accent = Azaath.colors.accent, cream = Azaath.colors.cream,
    dim = Azaath.colors.dim, dark = Azaath.colors.dark, slate = Azaath.colors.slate,
    cyan = { 0.28, 0.89, 0.94 }, bronze = { 0.72, 0.58, 0.36 },
    bg = { 0.028, 0.042, 0.064 }, panel = { 0.045, 0.070, 0.102 },
    card = { 0.058, 0.086, 0.124 }, reload = { 0.98, 0.58, 0.22 },
    danger = { 0.88, 0.36, 0.28 }, off = { 0.42, 0.46, 0.52 },
}
U.MEDIA = "Interface\\AddOns\\AzaathUI\\Media\\"
U.ART = U.MEDIA .. "ConfigUI\\"
U.RELOAD_ICON = "[/reload]"
U.Backdrop = function() return { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 } end
function U.Resolve(path, root)
    local t, last = root or Azaath.db, nil
    for key in path:gmatch("[^%.]+") do
        if last then
            if type(t[last]) ~= "table" then
                if root then return nil end
                t[last] = {}
            end
            t = t[last]
        end
        last = key
    end
    return t, last
end
function U.Text(parent, size, color, font, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(font or Azaath.media.font, size or 12, "")
    local c = color or U.C.cream
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH("LEFT")
    return fs
end
function U.Tex(parent, layer, path, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(path or Azaath.media.blank)
    if r then t:SetVertexColor(r, g, b, a or 1) end
    return t
end
function U.Box(f, bg, bgA, border, borderA)
    Azaath.SetBackdrop(f, U.Backdrop())
    bg = bg or U.C.panel
    f:SetBackdropColor(bg[1], bg[2], bg[3], bgA or 0.95)
    border = border or U.C.gold
    f:SetBackdropBorderColor(border[1], border[2], border[3], borderA or 0.35)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    t:SetAllPoints()
    t:SetColorTexture(bg[1], bg[2], bg[3], bgA or 0.95)
    local edges = {
        { "TOPLEFT", "TOPRIGHT", "TOP" }, { "BOTTOMLEFT", "BOTTOMRIGHT", "BOTTOM" },
        { "TOPLEFT", "BOTTOMLEFT", "LEFT" }, { "TOPRIGHT", "BOTTOMRIGHT", "RIGHT" },
    }
    for _, e in ipairs(edges) do
        local l = f:CreateTexture(nil, "OVERLAY", nil, 7)
        l:SetColorTexture(border[1], border[2], border[3], borderA or 0.35)
        if e[3] == "TOP" or e[3] == "BOTTOM" then l:SetHeight(1) else l:SetWidth(1) end
        l:SetPoint(e[1], 0, 0)
        l:SetPoint(e[2], 0, 0)
    end
end
function U.CardCorners(card, alpha, size)
    card.corners = card.corners or {}
    local FLIP = { { 0, 1, 0, 1 }, { 1, 0, 0, 1 }, { 0, 1, 1, 0 }, { 1, 0, 1, 0 } }
    for i, tc in ipairs(FLIP) do
        local t = card:CreateTexture(nil, "OVERLAY")
        t:SetTexture(U.ART .. "CardCorner")
        t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        t:SetSize(size or 14, size or 14)
        t:SetAlpha(alpha or 0.8)
        card.corners[i] = t
    end
end
function U.Chrome(win, cornerSize)
    local bg = win:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(U.ART .. "WindowBG"); bg:SetAllPoints()
    win.chromeDeco = CreateFrame("Frame", nil, win)
end
function U.Divider(parent, a)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(Azaath.media.blank); t:SetHeight(1); t:SetAllPoints()
end
function U.Spin() end
function U.Tooltip() end
function U.HideTip() end
function U.Button(parent, label, width, onClick, kind, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 100, 28)
    U.Box(b, { 0.05, 0.07, 0.10 }, 0.9, U.C.gold, 0.45)
    b.text = U.Text(b, 12, U.C.cream, Azaath.media.fontBold)
    b.text:SetPoint("CENTER")
    b.text:SetText(label or "")
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    return b
end
function U.IconButton(parent, size, path, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.tex = U.Tex(b, "ARTWORK", path)
    b.tex:SetAllPoints()
    b:SetScript("OnClick", function(self) if onClick then onClick(self) end end)
    return b
end
function U.IsShown() return false end
function U.Hide() end
function U.Relocalize() end
function U.MarkReload() end
function U.OpenSetup() end
function U.SetBindingKey(bindingCmd, newKey, applyFn)
    while true do
        local old = GetBindingKey(bindingCmd)
        if not old then break end
        SetBinding(old, nil)
    end
    if newKey and newKey ~= "" then SetBinding(newKey, bindingCmd) end
    if applyFn then pcall(applyFn, newKey) end
end
U.Apply = {
    Layout = function() end,
    SyncPlateStyle = function() end,
    SyncPlateSetting = function() end,
    InventoryUnified = function() end,
    TestPlates = function() end,
}

assert(loadfile(TUT))("AzaathUI", Azaath)
local M = Azaath:GetModule("Tutorial")
assert(M and M.Open, "Tutorial nao carregou")
M:OnInitialize()
M.Open()

_G.TUTORIAL = { Azaath = Azaath, U = U, M = M, win = _G.AzaathUITutorial, stub = stub }
return _G.TUTORIAL
