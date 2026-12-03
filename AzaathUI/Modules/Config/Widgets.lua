--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config/Widgets.lua
    Estilo Azoth do painel (paleta, fontes, painéis) e as linhas de opção:
    interruptor, slider (−/+ e valor digitável), escolha segmentada, botão e nota.

    Cada linha é um frame com:
      row:Localize()     textos no idioma atual
      row:Measure(w)     ajusta larguras e devolve a altura para a largura w
      row:Refresh()      valor atual + estado ativo/inativo
      row.search         texto (minúsculo) usado pela busca
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.ConfigUI

local type, ipairs, format, tostring, tonumber = type, ipairs, string.format, tostring, tonumber
local floor, max, min, abs = math.floor, math.max, math.min, math.abs

local MEDIA = "Interface\\AddOns\\AzaathUI\\Media\\"
U.MEDIA = MEDIA

--------------------------------------------------------------------------------
-- Estilo
--------------------------------------------------------------------------------
local S = {
    ctrlW   = 300,  -- coluna dos controles
    gap     = 24,   -- entre o texto e o controle
    rowPadY = 10,
    minRowH = 48,
    choiceH = 28,
    choiceGap = 6,
    choiceMinW = 118,
}
U.S = S

local C = {}
U.C = C
function U.InitColors()
    local c = Azaath.colors
    C.gold    = c.gold
    C.accent  = c.accent
    C.cream   = c.cream
    C.dim     = c.dim
    C.dark    = c.dark
    C.slate   = c.slate
    C.cyan    = { 0.28, 0.89, 0.94 }
    C.bronze  = { 0.72, 0.58, 0.36 }
    C.bg      = { 0.028, 0.042, 0.064 }
    C.panel   = { 0.045, 0.070, 0.102 }
    C.card    = { 0.058, 0.086, 0.124 }
    C.reload  = { 0.98, 0.58, 0.22 }
    C.danger  = { 0.88, 0.36, 0.28 }
    C.off     = { 0.42, 0.46, 0.52 }
end
U.InitColors() -- Azaath.colors já existe (Core.lua carrega antes)

local backdrop
function U.Backdrop()
    if not backdrop then
        local blank = Azaath.media.blank
        backdrop = { bgFile = blank, edgeFile = blank, edgeSize = 1,
                     insets = { left = 1, right = 1, top = 1, bottom = 1 } }
    end
    return backdrop
end

-- Painel com fundo e borda (cores em tabelas {r,g,b})
function U.Box(frame, bg, bgA, border, borderA)
    Azaath.SetBackdrop(frame, U.Backdrop())
    bg, border = bg or C.panel, border or C.gold
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bgA or 0.95)
    frame:SetBackdropBorderColor(border[1], border[2], border[3], borderA or 0.35)
end

-- Borda fina estilo "hairline sandwich" (1px preto interno + borda + sombra externa sutil)
function U.ApplyHairline(frame, bg, bgA, border, borderA)
    U.Box(frame, bg or C.bg, bgA or 0.96, border or C.accent, borderA or 0.65)
    if Azaath.RegisterFrame then
        Azaath:RegisterFrame(frame, { hairline = true })
    elseif not frame._azInnerBorder then
        local ib = CreateFrame("Frame", nil, frame)
        ib:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
        ib:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        ib:SetFrameLevel(frame:GetFrameLevel())
        Azaath.SetBackdrop(ib, { edgeFile = Azaath.media.blank, edgeSize = 1 })
        ib:SetBackdropBorderColor(0, 0, 0, 0.95)
        frame._azInnerBorder = ib
    end
end

-- Compatível com o Config.lua antigo (Modo de Edição)
function U.Panel(frame, alpha, borderAlpha)
    U.Box(frame, Azaath.colors.dark, alpha or 0.9, Azaath.colors.gold, borderAlpha or 0.4)
end
U.GetBackdrop = U.Backdrop

function U.Text(parent, size, color, font, layer)
    local c = color or C.cream or Azaath.colors.cream
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    if Azaath.RegisterText then
        local m = Azaath.media
        local isBold = m and font ~= nil and (font == m.fontBold or font == m.fontTitleB or font == m.fontTitle or font == m.fontCard or font == m.fontBDOB)
        local isThemeFont = (font == nil) or isBold or (m and (font == m.font or font == m.fontCinzel or font == m.fontCardR or font == m.fontBDO))
        Azaath:RegisterText(fs, {
            size = size,
            font = font,
            fixedFont = not isThemeFont,
            bold = isBold,
            outline = "NONE",
            shadow = true,
        })
    else
        fs:SetFont(font or Azaath.media.font, size, "")
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.85)
    end
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end
function U.CreateText(parent, size, color) return U.Text(parent, size, color) end

function U.Tex(parent, layer, path, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexture(path or Azaath.media.blank)
    if r then t:SetVertexColor(r, g, b, a or 1) end
    return t
end

--------------------------------------------------------------------------------
-- Arte do painel e do assistente (Media/ConfigUI, gerada por tools/configui-art/gen.js)
--------------------------------------------------------------------------------
local ART = MEDIA .. "ConfigUI\\"
U.ART = ART

-- coordenadas de textura para espelhar a peça do canto superior esquerdo
local FLIP = {
    TOPLEFT = { 0, 1, 0, 1 }, TOPRIGHT = { 1, 0, 0, 1 },
    BOTTOMLEFT = { 0, 1, 1, 0 }, BOTTOMRIGHT = { 1, 0, 1, 0 },
}
U.FLIP = FLIP

-- Fundo pintado, cantos com voluta e gema, brasão no topo (decoração acima do conteúdo, sem mouse)
function U.Chrome(win, cornerSize)
    local bg = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetTexture(ART .. "WindowBG")
    bg:SetPoint("TOPLEFT", 1, -1)
    bg:SetPoint("BOTTOMRIGHT", -1, 1)
    local deco = CreateFrame("Frame", nil, win)
    deco:SetAllPoints()
    deco:SetFrameLevel(win:GetFrameLevel() + 30)
    local cs = cornerSize or 104
    for point, tc in pairs(FLIP) do
        local t = deco:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ART .. "Corner")
        t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        t:SetSize(cs, cs)
        t:SetPoint(point, win, point, 0, 0)
    end
    local crest = deco:CreateTexture(nil, "OVERLAY")
    crest:SetTexture(ART .. "Crest")
    crest:SetSize(380, 64)
    crest:SetPoint("CENTER", win, "TOP", 0, 0)
    win.chromeDeco = deco
    return deco
end

-- Cantoneiras douradas num cartão
function U.CardCorners(card, alpha, size)
    card.corners = card.corners or {}
    for point, tc in pairs(FLIP) do
        local t = card:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ART .. "CardCorner")
        t:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
        t:SetSize(size or 14, size or 14)
        t:SetPoint(point, card, point, 0, 0)
        t:SetAlpha(alpha or 0.8)
        card.corners[#card.corners + 1] = t
    end
end

-- Divisor: linhas que se apagam nas pontas + peça central com gema
function U.Divider(parent, a)
    local l, r = parent:CreateTexture(nil, "ARTWORK"), parent:CreateTexture(nil, "ARTWORK")
    for _, t in ipairs({ l, r }) do t:SetTexture(Azaath.media.blank); t:SetHeight(1) end
    l:SetPoint("LEFT", parent, "LEFT")
    l:SetPoint("RIGHT", parent, "CENTER", -60, 0)
    r:SetPoint("LEFT", parent, "CENTER", 60, 0)
    r:SetPoint("RIGHT", parent, "RIGHT")
    Azaath.Gradient(l, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], 0, C.gold[1], C.gold[2], C.gold[3], a or 0.6)
    Azaath.Gradient(r, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], a or 0.6, C.gold[1], C.gold[2], C.gold[3], 0)
    local c = parent:CreateTexture(nil, "OVERLAY")
    c:SetTexture(ART .. "DividerCenter")
    c:SetSize(150, 22)
    c:SetPoint("CENTER", parent, "CENTER")
end

-- Rotação contínua de uma textura (anéis de runas)
function U.Spin(tex, secs)
    local ag = tex:CreateAnimationGroup()
    local rot = ag:CreateAnimation("Rotation")
    rot:SetDegrees(-360)
    rot:SetDuration(secs or 30)
    ag:SetLooping("REPEAT")
    ag:Play()
    return ag
end

-- Losango laranja inline: marca opções que pedem /reload
U.RELOAD_ICON = "|T" .. MEDIA .. "Diamond:10:10:0:0:64:64:0:64:0:64:250:148:56|t"

--------------------------------------------------------------------------------
-- Tooltip didático
--------------------------------------------------------------------------------
function U.Tooltip(owner, title, body, extra)
    if not title then return end
    if (owner:GetWidth() or 0) > 320 then
        -- linhas largas: a dica fica acima da linha, alinhada à coluna dos controles
        GameTooltip:SetOwner(owner, "ANCHOR_NONE")
        GameTooltip:ClearAllPoints()
        GameTooltip:SetPoint("BOTTOMRIGHT", owner, "TOPRIGHT", -6, 2)
    else
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT", 8, 0)
    end
    GameTooltip:SetText(title, C.accent[1], C.accent[2], C.accent[3], 1, true)
    if body and body ~= "" then GameTooltip:AddLine(body, 1, 1, 1, true) end
    if extra then
        for _, line in ipairs(extra) do
            GameTooltip:AddLine(line[1], line[2], line[3], line[4], true)
        end
    end
    GameTooltip:SetMinimumWidth(260)
    GameTooltip:Show()
end
function U.ShowTooltip(owner, text)
    if not text then return end
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(text, 1, 1, 1, 1, true)
    GameTooltip:Show()
end
local function HideTip() GameTooltip:Hide() end
U.HideTip = HideTip

--------------------------------------------------------------------------------
-- Botão estilizado
--   kind: nil (normal), "primary", "danger", "ghost"
--------------------------------------------------------------------------------
function U.Button(parent, label, width, onClick, kind, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 28)
    b.kind = kind
    local function Paint(hover)
        local border = (kind == "danger" and C.danger) or C.accent
        if kind == "ghost" then
            b:SetBackdropColor(0, 0, 0, 0)
            b:SetBackdropBorderColor(0, 0, 0, 0)
            local t = hover and C.accent or C.dim
            b.text:SetTextColor(t[1], t[2], t[3])
            if b.icon then b.icon:SetVertexColor(t[1], t[2], t[3]) end
            return
        end
        if kind == "primary" then
            b:SetBackdropColor(C.accent[1] * 0.30, C.accent[2] * 0.24, C.accent[3] * 0.12, hover and 1 or 0.92)
            b:SetBackdropBorderColor(border[1], border[2], border[3], hover and 1 or 0.75)
            b.text:SetTextColor(hover and 1 or C.accent[1], hover and 1 or C.accent[2], hover and 1 or C.accent[3])
        else
            b:SetBackdropColor(C.panel[1] * 1.3, C.panel[2] * 1.3, C.panel[3] * 1.3, hover and 1 or 0.9)
            local bc = hover and border or (kind == "danger" and C.danger or C.gold)
            b:SetBackdropBorderColor(bc[1], bc[2], bc[3], hover and 0.95 or 0.45)
            local t = hover and { 1, 1, 1 } or (kind == "danger" and C.danger or C.cream)
            b.text:SetTextColor(t[1], t[2], t[3])
        end
        if b.icon then
            local t = hover and { 1, 1, 1 } or C.accent
            b.icon:SetVertexColor(t[1], t[2], t[3])
        end
    end
    Azaath.SetBackdrop(b, U.Backdrop())
    b.text = U.Text(b, 12, C.cream, Azaath.media.fontBold)
    b.text:SetWordWrap(false)
    b.text:SetJustifyH("CENTER")
    if icon then
        b.icon = U.Tex(b, "ARTWORK", icon)
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("LEFT", b, "LEFT", 10, 0)
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        b.text:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    else
        b.text:SetPoint("LEFT", b, "LEFT", 6, 0)
        b.text:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    end
    b.text:SetText(label or "")
    b.Paint = Paint
    b:SetScript("OnEnter", function(self)
        Paint(true)
        if self.tipTitle then U.Tooltip(self, self.tipTitle, self.tipBody) end
    end)
    b:SetScript("OnLeave", function() Paint(false); HideTip() end)
    b:SetScript("OnClick", function(self, ...)
        if self.disabled then return end
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        if onClick then onClick(self, ...) end
    end)
    Paint(false)
    return b
end

-- Usado pelo Modo de Edição (assinatura antiga)
function U.CreateStyledButton(parent, label, width, onClick)
    local b = U.Button(parent, label, width, onClick)
    b:SetHeight(24)
    return b
end

-- Botão só com ícone (fechar, limpar busca)
function U.IconButton(parent, size, path, onClick, tipTitle)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.tex = U.Tex(b, "ARTWORK", path, C.dim[1], C.dim[2], C.dim[3])
    b.tex:SetPoint("CENTER")
    b.tex:SetSize(size * 0.6, size * 0.6)
    b.tipTitle = tipTitle
    b:SetScript("OnEnter", function(self)
        self.tex:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
        if self.tipTitle then U.Tooltip(self, self.tipTitle) end
    end)
    b:SetScript("OnLeave", function(self)
        self.tex:SetVertexColor(C.dim[1], C.dim[2], C.dim[3])
        HideTip()
    end)
    b:SetScript("OnClick", function(self, ...) if onClick then onClick(self, ...) end end)
    return b
end

--------------------------------------------------------------------------------
-- Valor das opções
--------------------------------------------------------------------------------
function U.GetValue(def)
    if def.get then return def.get() end
    if not def.path then return nil end
    local t, k = U.Resolve(def.path)
    local v = t and t[k]
    if def.neg and type(v) == "number" then v = -v end
    return v
end

function U.SetValue(def, v)
    if def.set then
        def.set(v)
    elseif def.path then
        local t, k = U.Resolve(def.path)
        if t then t[k] = (def.neg and type(v) == "number") and -v or v end
    end
    if def.reload then U.MarkReload() end
    if def.apply then
        local ok, err = pcall(def.apply, v)
        if not ok and Azaath.LogError then Azaath.LogError("AzaathUI config " .. tostring(err)) end
    end
    if def.onChange then def.onChange(v) end
    if U.RefreshVisible then U.RefreshVisible() end
end

local function PathOn(path)
    local t, k = U.Resolve(path)
    return t and t[k] and true or false
end

-- Ativo? (e por que não)
function U.IsActive(def, sec)
    local needs = def.needs or (sec and sec.needs)
    if needs and not PathOn(needs) then
        return false, format(U.L("ui.needs"), U.L(needs))
    end
    local when, why = def.when, def.why
    if not when and sec then when, why = sec.when, sec.why end
    if when and not when() then return false, why and U.L(why) end
    return true
end

local function FormatKeyName(k)
    if not k or k == "" then return nil end
    if _G.GetBindingText then
        local ok, txt = pcall(_G.GetBindingText, k, "KEY_")
        if ok and type(txt) == "string" and txt ~= "" and not txt:match("^KEY_") then
            return txt
        end
        local ok2, txt2 = pcall(_G.GetBindingText, k)
        if ok2 and type(txt2) == "string" and txt2 ~= "" then
            return txt2
        end
    end
    return k
end

function U.SetBindingKey(bindingCmd, newKey, applyFn)
    if InCombatLockdown and InCombatLockdown() then return end
    if _G.GetBindingKey and _G.SetBinding then
        while true do
            local old = _G.GetBindingKey(bindingCmd)
            if not old then break end
            _G.SetBinding(old, nil)
        end
        if newKey and newKey ~= "" then
            _G.SetBinding(newKey, bindingCmd)
        end
        if _G.SaveBindings then
            local set = _G.GetCurrentBindingSet and _G.GetCurrentBindingSet() or 2
            pcall(_G.SaveBindings, set)
        end
    end
    if applyFn then pcall(applyFn, newKey) end
    if U.RefreshVisible then U.RefreshVisible() end
end

function U.CopyDeep(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = U.CopyDeep(x) end
    return t
end

function U.ResetPath(path)
    if not path then return end
    local d = U.DefaultOf(path)
    local t, k = U.Resolve(path)
    if t and k then t[k] = U.CopyDeep(d) end
end

local function ColorsEqual(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    return abs((a[1] or 0) - (b[1] or 0)) <= 0.004
       and abs((a[2] or 0) - (b[2] or 0)) <= 0.004
       and abs((a[3] or 0) - (b[3] or 0)) <= 0.004
end

local function IsResettable(def)
    if not def or def.noReset then return false end
    if not (def.path or def.resetPaths) then return false end
    return def.t == "toggle" or def.t == "slider" or def.t == "choice" or def.t == "color" or def.t == "input" or def.t == "select" or def.t == "keybind"
end

local function DefaultValueOf(def)
    if def.get then
        local path = def.resetPaths and def.resetPaths[1]
        if def.key == "minimap.square" then return U.DefaultOf("minimap.shape") == "square"
        elseif def.key == "chat.bold" then return U.DefaultOf("chat.fontStyle") == "bold"
        elseif def.key == "experience.autoWidth" then return (U.DefaultOf("experience.width") or 0) <= 0
        elseif path then return U.DefaultOf(path) end
        return nil
    end
    if not def.path then return nil end
    local d = U.DefaultOf(def.path)
    if def.neg and type(d) == "number" then d = -d end
    return d
end

function U.IsDefModified(def)
    if not IsResettable(def) then return false end
    local d = DefaultValueOf(def)
    if d == nil then return false end
    local cur = U.GetValue(def)
    if def.t == "color" then return not ColorsEqual(cur, d) end
    if type(d) == "number" and type(cur) == "number" then return abs(cur - d) > 0.0001 end
    return cur ~= d
end

function U.ResetRow(row)
    local def = row and row.def
    if not IsResettable(def) then return end
    local old = U.GetValue(def)
    for _, p in ipairs(def.resetPaths or { def.path }) do U.ResetPath(p) end
    local new = U.GetValue(def)
    local changed = (def.t == "color") and (not ColorsEqual(old, new)) or (old ~= new)
    if changed then
        if def.reload then U.MarkReload() end
        if def.apply then
            local ok, err = pcall(def.apply, new)
            if not ok and Azaath.LogError then Azaath.LogError("AzaathUI config " .. tostring(err)) end
        end
        if def.onChange then def.onChange(new) end
    end
    Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
    if row.resetBtn then row.resetBtn:Hide() end
    if U.RefreshVisible then U.RefreshVisible() end
end

local function FormatDefault(def)
    if def.t == "keybind" and def.defaultKey then
        return FormatKeyName(def.defaultKey)
    end
    if not def.path and not def.resetPaths then return nil end
    local d = DefaultValueOf(def)
    if d == nil then return nil end
    if def.t == "toggle" then
        return U.L(d and "ui.on" or "ui.off")
    elseif def.t == "slider" then
        return format(def.fmt or "%d", d)
    elseif def.t == "choice" then
        return U.L("o." .. def.path .. "=" .. tostring(d))
    elseif def.t == "color" and type(d) == "table" then
        return format("#%02X%02X%02X", floor((d[1] or 0) * 255 + 0.5), floor((d[2] or 0) * 255 + 0.5), floor((d[3] or 0) * 255 + 0.5))
    elseif def.t == "keybind" then
        return d == "" and U.L("ui.keyNone") or FormatKeyName(d)
    end
    return tostring(d)
end

local function RowTooltip(row)
    local def = row.def
    local key = def.key or def.path
    local extra = {}
    if def.t == "slider" then
        local fmt = def.fmt or "%d"
        extra[#extra + 1] = { format(U.L("ui.rangeTip"), format(fmt, def.min), format(fmt, def.max), tostring(def.step)), C.dim[1], C.dim[2], C.dim[3] }
    end
    local d = FormatDefault(def)
    if d then extra[#extra + 1] = { format(U.L("ui.default"), d), C.dim[1], C.dim[2], C.dim[3] } end
    if def.reload then extra[#extra + 1] = { U.L("ui.reloadTip"), C.reload[1], C.reload[2], C.reload[3] } end
    if def.t == "slider" then extra[#extra + 1] = { U.L("ui.wheelTip"), C.dim[1], C.dim[2], C.dim[3] } end
    if not row.active and row.reason then
        extra[#extra + 1] = { row.reason, C.danger[1], C.danger[2], C.danger[3] }
    end
    U.Tooltip(row, U.L(key), U.L(key, 2), extra)
end

--------------------------------------------------------------------------------
-- Base das linhas
--------------------------------------------------------------------------------
local function NewRow(parent, def, sec, frameType)
    local row = CreateFrame(frameType or "Frame", nil, parent)
    row.def, row.sec = def, sec
    row.active = true

    row.hl = U.Tex(row, "BACKGROUND")
    row.hl:SetAllPoints()
    Azaath.Gradient(row.hl, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.07, C.accent[1], C.accent[2], C.accent[3], 0)
    row.hl:Hide()

    row.flash = U.Tex(row, "BACKGROUND", nil, C.accent[1], C.accent[2], C.accent[3], 0)
    row.flash:SetAllPoints()
    row.flash:Hide()

    row.sep = U.Tex(row, "BORDER", nil, C.gold[1], C.gold[2], C.gold[3], 0.08)
    row.sep:SetHeight(1)
    row.sep:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.sep:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 0)

    row.label = U.Text(row, 13, C.cream, Azaath.media.fontBold)
    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 10, -S.rowPadY)
    row.desc = U.Text(row, 11, C.dim)
    row.desc:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -3)
    row.desc:SetSpacing(1)

    if IsResettable(def) then
        local rb = U.IconButton(row, 18, MEDIA .. "MapUI\\Restore", function() U.ResetRow(row) end, U.L("ui.resetRowTip"))
        rb:SetFrameLevel(row:GetFrameLevel() + 4)
        rb:Hide()
        rb:HookScript("OnEnter", function() row.hl:Show() end)
        rb:HookScript("OnLeave", function()
            if not row:IsMouseOver() then
                row.hl:Hide()
                rb:Hide()
            end
        end)
        row.resetBtn = rb
    end

    local function UpdateResetVis(show)
        if not row.resetBtn then return end
        if show and row.active and U.IsDefModified(row.def) then
            if row.ctrl and row.def.t ~= "choice" then
                row.resetBtn:ClearAllPoints()
                row.resetBtn:SetPoint("RIGHT", row.ctrl, "LEFT", -6, 0)
            else
                row.resetBtn:ClearAllPoints()
                row.resetBtn:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY)
            end
            row.resetBtn:Show()
        else
            row.resetBtn:Hide()
        end
    end

    row:EnableMouse(true)
    row:SetScript("OnEnter", function(self)
        self.hl:Show()
        UpdateResetVis(true)
        RowTooltip(self)
    end)
    row:SetScript("OnLeave", function(self)
        if not self:IsMouseOver() then
            self.hl:Hide()
            UpdateResetVis(false)
        end
        HideTip()
    end)

    function row:FlashHighlight()
        local f = self.flash
        if not f then return end
        f:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.30)
        f:Show()
        local elapsed = 0
        self:SetScript("OnUpdate", function(me, dt)
            elapsed = elapsed + (dt or 0)
            local dur = 1.25
            if elapsed >= dur then
                f:Hide()
                me:SetScript("OnUpdate", nil)
                return
            end
            local alpha = 0.30 * (1 - elapsed / dur)
            f:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], alpha)
        end)
    end

    function row:Localize()
        local key = self.def.key or self.def.path
        local label = U.L(key)
        if self.def.reload then label = label .. "  " .. U.RELOAD_ICON end
        self.label:SetText(label)
        self.desc:SetText(U.L(key, 2) or "")
        self.search = ((U.L(key) or "") .. " " .. (U.L(key, 2) or "")):lower()
        if self.resetBtn then self.resetBtn.tipTitle = U.L("ui.resetRowTip") end
        if self.LocalizeExtra then self:LocalizeExtra() end
    end

    -- texto à esquerda, controle à direita
    function row:MeasureText(textW)
        textW = max(120, textW)
        self.label:SetWidth(textW)
        self.desc:SetWidth(textW)
        local h = self.label:GetStringHeight()
        local d = self.desc:GetText()
        if d and d ~= "" then h = h + 3 + self.desc:GetStringHeight() end
        return floor(h + 0.5)
    end

    function row:Measure(w)
        local th = self:MeasureText(w - S.ctrlW - S.gap - 10)
        return max(S.minRowH, th + S.rowPadY * 2)
    end

    function row:SetActiveState(on, reason)
        self.active, self.reason = on, reason
        local a = on and 1 or 0.4
        self.label:SetAlpha(a)
        self.desc:SetAlpha(on and 1 or 0.55)
        if self.ctrl then self.ctrl:SetAlpha(on and 1 or 0.35) end
    end

    function row:RefreshActive()
        if self.hl then
            Azaath.Gradient(self.hl, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.07, C.accent[1], C.accent[2], C.accent[3], 0)
        end
        local on, reason = U.IsActive(self.def, self.sec)
        self:SetActiveState(on, reason)
        return on
    end
    return row
end

--------------------------------------------------------------------------------
-- Interruptor
--------------------------------------------------------------------------------
local function KnobUpdate(sw, elapsed)
    local cur, target = sw.pos, sw.target
    if abs(cur - target) < 0.01 then
        sw.pos = target
        sw:SetScript("OnUpdate", nil)
    else
        sw.pos = cur + (target - cur) * min(1, elapsed * 16)
    end
    sw.knob:SetPoint("CENTER", sw, "LEFT", 11 + sw.pos * 24, 0)
end

local function BuildToggle(parent, def, sec)
    local row = NewRow(parent, def, sec, "Button")
    row.isHalf = def.half and true or false

    local ctrlW = row.isHalf and 62 or S.ctrlW
    local ctrl = CreateFrame("Frame", nil, row)
    ctrl:SetSize(ctrlW, 24)
    ctrl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY + 2)
    row.ctrl = ctrl

    local sw = CreateFrame("Frame", nil, ctrl)
    sw:SetSize(46, 22)
    sw:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)
    Azaath.SetBackdrop(sw, U.Backdrop())
    sw.knob = U.Tex(sw, "OVERLAY", MEDIA .. "Diamond")
    sw.knob:SetSize(18, 18)
    sw.pos, sw.target = 0, 0
    sw.knob:SetPoint("CENTER", sw, "LEFT", 11, 0)

    local state = U.Text(ctrl, 11, C.dim, Azaath.media.fontBold)
    state:SetPoint("RIGHT", sw, "LEFT", -10, 0)
    state:SetWordWrap(false)
    if row.isHalf then state:Hide() end

    if row.isHalf then
        function row:Measure(w)
            local th = self:MeasureText(w - 66 - 24)
            return max(44, th + S.rowPadY * 2)
        end
    end

    local function Paint(on, animate, hover)
        sw.target = on and 1 or 0
        if animate then sw:SetScript("OnUpdate", KnobUpdate) else sw.pos = sw.target; KnobUpdate(sw, 0) end
        if on then
            sw:SetBackdropColor(C.accent[1] * 0.32, C.accent[2] * 0.25, C.accent[3] * 0.10, 1)
            sw:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], hover and 1 or 0.8)
            sw.knob:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
            state:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
            state:SetText(U.L("ui.on"))
        else
            sw:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 1)
            local b = hover and C.gold or C.slate
            sw:SetBackdropBorderColor(b[1], b[2], b[3], hover and 0.9 or 0.8)
            sw.knob:SetVertexColor(C.off[1], C.off[2], C.off[3])
            state:SetTextColor(C.off[1], C.off[2], C.off[3])
            state:SetText(U.L("ui.off"))
        end
    end

    function row:Refresh(animate)
        self:RefreshActive()
        Paint(U.GetValue(def) and true or false, animate, self.hl:IsShown())
    end
    row:SetScript("OnClick", function(self)
        if not self.active then return end
        local v = not U.GetValue(def)
        U.SetValue(def, v)
        Azaath.PlaySound(v and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
        self:Refresh(true)
    end)
    row:HookScript("OnEnter", function(self) Paint(U.GetValue(def) and true or false, false, true) end)
    row:HookScript("OnLeave", function(self) Paint(U.GetValue(def) and true or false, false, false) end)
    return row
end

--------------------------------------------------------------------------------
-- Slider
--------------------------------------------------------------------------------
local function BuildSlider(parent, def, sec)
    local row = NewRow(parent, def, sec)
    local fmt = def.fmt or "%d"

    local ctrl = CreateFrame("Frame", nil, row)
    ctrl:SetSize(S.ctrlW, 26)
    ctrl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY + 2)
    row.ctrl = ctrl

    local function Snap(v)
        v = floor((v - def.min) / def.step + 0.5) * def.step + def.min
        if v < def.min then v = def.min elseif v > def.max then v = def.max end
        -- tira lixo de ponto flutuante (0.1 + 0.2)
        return tonumber(format("%.4f", v))
    end

    -- caixa do valor (clicar permite digitar)
    local box = CreateFrame("EditBox", nil, ctrl)
    box:SetSize(76, 24)
    box:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)
    box:SetAutoFocus(false)
    box:SetFont(Azaath.media.fontBold, 12, "")
    box:SetJustifyH("CENTER")
    box:SetTextInsets(4, 4, 0, 0)
    box:SetMaxLetters(10)
    U.Box(box, C.bg, 1, C.gold, 0.35)
    box:SetTextColor(C.accent[1], C.accent[2], C.accent[3])

    local plus = U.IconButton(ctrl, 22, MEDIA .. "MapUI\\Plus")
    plus:SetPoint("RIGHT", box, "LEFT", -6, 0)
    local minus = U.IconButton(ctrl, 22, MEDIA .. "MapUI\\Minus")
    minus:SetPoint("LEFT", ctrl, "LEFT", 0, 0)

    local track = CreateFrame("Frame", nil, ctrl)
    track:SetHeight(6)
    track:SetPoint("LEFT", minus, "RIGHT", 8, 0)
    track:SetPoint("RIGHT", plus, "LEFT", -8, 0)
    U.Box(track, C.bg, 1, C.slate, 0.7)
    local fill = U.Tex(track, "ARTWORK")
    fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
    Azaath.Gradient(fill, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], 0.55, C.accent[1], C.accent[2], C.accent[3], 1)

    local slider = CreateFrame("Slider", nil, ctrl)
    slider:SetOrientation("HORIZONTAL")
    slider:SetHeight(20)
    slider:SetPoint("LEFT", track, "LEFT", -1, 0)
    slider:SetPoint("RIGHT", track, "RIGHT", 1, 0)
    slider:SetThumbTexture(MEDIA .. "Diamond")
    local thumb = slider:GetThumbTexture()
    thumb:SetSize(16, 16)
    thumb:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
    slider:SetMinMaxValues(def.min, def.max)
    slider:SetValueStep(def.step)
    if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
    slider:EnableMouseWheel(false)

    local function PaintFill(v)
        local w = slider:GetWidth()
        if not w or w <= 0 then return end
        local frac = (v - def.min) / (def.max - def.min)
        fill:SetWidth(max(1, 8 + frac * (w - 16) - 1))
    end

    local function Show(v)
        if not box:HasFocus() then box:SetText(format(fmt, v)) end
        PaintFill(v)
    end

    local function Commit(v)
        if not row.active then return end
        v = Snap(v)
        Show(v)
        if v ~= U.GetValue(def) then U.SetValue(def, v) end
    end

    slider:SetScript("OnValueChanged", function(_, v)
        if row.updating then return end
        Commit(v)
    end)
    slider:SetScript("OnSizeChanged", function(self) PaintFill(Snap(self:GetValue())) end)
    slider:SetScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    slider:SetScript("OnLeave", function() row:GetScript("OnLeave")(row) end)
    thumb:SetDrawLayer("OVERLAY")

    local function Nudge(dir)
        if not row.active then return end
        local v = Snap((U.GetValue(def) or def.min) + dir * def.step)
        row.updating = true
        slider:SetValue(v)
        row.updating = false
        Commit(v)
    end
    plus:SetScript("OnClick", function() Nudge(1) end)
    minus:SetScript("OnClick", function() Nudge(-1) end)
    plus:HookScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    plus:HookScript("OnLeave", function() row:GetScript("OnLeave")(row) end)
    minus:HookScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    minus:HookScript("OnLeave", function() row:GetScript("OnLeave")(row) end)

    box:SetScript("OnEditFocusGained", function(self)
        if not row.active then self:ClearFocus(); return end
        self:SetText(tostring(U.GetValue(def) or def.min))
        self:HighlightText()
        self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.35)
        self:SetText(format(fmt, Snap(U.GetValue(def) or def.min)))
    end)
    box:SetScript("OnEnterPressed", function(self)
        local n = tonumber((self:GetText() or ""):gsub(",", "."):match("%-?[%d%.]+") or "")
        if n then
            n = Snap(n)
            row.updating = true
            slider:SetValue(n)
            row.updating = false
            self:ClearFocus()
            Commit(n)
        else
            self:ClearFocus()
        end
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    box:SetScript("OnLeave", function() row:GetScript("OnLeave")(row) end)

    function row:Refresh()
        local on = self:RefreshActive()
        slider:EnableMouse(on)
        box:EnableMouse(on)
        box:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        thumb:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
        Azaath.Gradient(fill, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], 0.55, C.accent[1], C.accent[2], C.accent[3], 1)
        Azaath.Gradient(self.hl, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.07, C.accent[1], C.accent[2], C.accent[3], 0)
        local v = U.GetValue(def)
        if type(v) ~= "number" then v = def.min end
        v = Snap(v)
        self.updating = true
        slider:SetValue(v)
        self.updating = false
        Show(v)
    end
    return row
end

--------------------------------------------------------------------------------
-- Seletor de cor (swatch + hex + ColorPickerFrame nativo)
--------------------------------------------------------------------------------
local function BuildColor(parent, def, sec)
    local row = NewRow(parent, def, sec, "Button")
    local ctrl = CreateFrame("Frame", nil, row)
    ctrl:SetSize(S.ctrlW, 24)
    ctrl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY + 2)
    row.ctrl = ctrl

    local swatch = CreateFrame("Frame", nil, ctrl)
    swatch:SetSize(48, 22)
    swatch:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)
    U.ApplyHairline(swatch, { 0, 0, 0 }, 1, C.gold, 0.55)

    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", swatch, "TOPLEFT", 2, -2)
    fill:SetPoint("BOTTOMRIGHT", swatch, "BOTTOMRIGHT", -2, 2)

    local hex = U.Text(ctrl, 11, C.dim, Azaath.media.fontBold)
    hex:SetPoint("RIGHT", swatch, "LEFT", -10, 0)
    hex:SetWordWrap(false)

    local function ClampRGB(c)
        if type(c) ~= "table" then return 1, 1, 1 end
        return max(0, min(1, tonumber(c[1]) or 1)),
               max(0, min(1, tonumber(c[2]) or 1)),
               max(0, min(1, tonumber(c[3]) or 1))
    end

    local function PaintColor(hover)
        local r, g, b = ClampRGB(U.GetValue(def))
        fill:SetColorTexture(r, g, b, 1)
        hex:SetText(format("#%02X%02X%02X", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5)))
        local bc = hover and C.accent or C.gold
        swatch:SetBackdropBorderColor(bc[1], bc[2], bc[3], hover and 0.95 or 0.55)
        hex:SetTextColor(hover and C.cream[1] or C.dim[1], hover and C.cream[2] or C.dim[2], hover and C.cream[3] or C.dim[3])
    end

    local function OpenPicker()
        if not row.active then return end
        local cp = _G.ColorPickerFrame
        if not cp then return end
        local r, g, b = ClampRGB(U.GetValue(def))
        local function ApplyRGB()
            local nr, ng, nb = cp:GetColorRGB()
            U.SetValue(def, { nr, ng, nb })
            PaintColor(row:IsMouseOver())
        end
        local function RevertRGB(prev)
            local pr, pg, pb = r, g, b
            if type(prev) == "table" then
                pr, pg, pb = prev.r or prev[1] or r, prev.g or prev[2] or g, prev.b or prev[3] or b
            end
            U.SetValue(def, { pr, pg, pb })
            PaintColor(row:IsMouseOver())
        end
        if cp.SetupColorPickerAndShow then
            cp:SetupColorPickerAndShow({
                r = r, g = g, b = b,
                hasOpacity = false,
                swatchFunc = ApplyRGB,
                cancelFunc = RevertRGB,
            })
        else
            cp.hasOpacity = false
            cp.previousValues = { r, g, b }
            cp.func = ApplyRGB
            cp.cancelFunc = RevertRGB
            cp:SetColorRGB(r, g, b)
            cp:Show()
        end
    end

    row:SetScript("OnClick", OpenPicker)
    row:HookScript("OnEnter", function(self) PaintColor(true) end)
    row:HookScript("OnLeave", function(self) PaintColor(false) end)

    function row:Refresh()
        self:RefreshActive()
        PaintColor(self:IsMouseOver())
    end
    return row
end

--------------------------------------------------------------------------------
-- Escolha segmentada (os botões ficam abaixo do texto, em quantas linhas couber)
--------------------------------------------------------------------------------
local function OptKey(def, v) return "o." .. def.path .. "=" .. tostring(v) end

local function BuildChoice(parent, def, sec)
    local row = NewRow(parent, def, sec)
    local buttons = {}
    local ctrl = CreateFrame("Frame", nil, row)
    row.ctrl = ctrl

    local function PaintButton(b, hover)
        local cur = U.GetValue(def)
        local active = (b.value == cur)
        local enabled = not (b.opt.enabled and not b.opt.enabled())
        if active then
            b:SetBackdropColor(C.accent[1] * 0.28, C.accent[2] * 0.22, C.accent[3] * 0.10, 1)
            b:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
            b.text:SetTextColor(1, 0.92, 0.72)
            b.mark:SetVertexColor(C.accent[1], C.accent[2], C.accent[3])
            b.mark:Show()
        else
            b:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.95)
            local bc = hover and C.accent or C.gold
            b:SetBackdropBorderColor(bc[1], bc[2], bc[3], hover and 0.8 or 0.28)
            local t = hover and C.cream or C.dim
            b.text:SetTextColor(t[1], t[2], t[3])
            b.mark:Hide()
        end
        b:SetAlpha(enabled and 1 or 0.35)
    end

    for i, opt in ipairs(def.options) do
        local b = CreateFrame("Button", nil, ctrl)
        b:SetHeight(S.choiceH)
        Azaath.SetBackdrop(b, U.Backdrop())
        b.opt, b.value = opt, opt.v
        b.mark = U.Tex(b, "OVERLAY", MEDIA .. "Diamond", C.accent[1], C.accent[2], C.accent[3])
        b.mark:SetSize(9, 9)
        b.mark:SetPoint("LEFT", b, "LEFT", 9, 0)
        b.text = U.Text(b, 12, C.dim, Azaath.media.fontBold)
        b.text:SetWordWrap(false)
        b.text:SetJustifyH("CENTER")
        b.text:SetPoint("LEFT", b, "LEFT", 20, 0)
        b.text:SetPoint("RIGHT", b, "RIGHT", -8, 0)
        b:SetScript("OnClick", function(self)
            if not row.active then return end
            if self.opt.enabled and not self.opt.enabled() then return end
            if U.GetValue(def) == self.value then return end
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            U.SetValue(def, self.value)
            row:Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            row.hl:Show()
            PaintButton(self, true)
            local k = OptKey(def, self.value)
            local extra
            if self.opt.enabled and not self.opt.enabled() and def.why then
                extra = { { U.L(def.why), C.danger[1], C.danger[2], C.danger[3] } }
            end
            U.Tooltip(self, U.L(k), U.L(k, 2), extra)
        end)
        b:SetScript("OnLeave", function(self)
            row.hl:Hide()
            PaintButton(self, false)
            HideTip()
        end)
        buttons[i] = b
    end

    function row:LocalizeExtra()
        local words = {}
        for _, b in ipairs(buttons) do
            local t = U.L(OptKey(def, b.value))
            b.text:SetText(t)
            words[#words + 1] = t
        end
        self.search = self.search .. " " .. table.concat(words, " "):lower()
    end

    function row:Measure(w)
        local th = self:MeasureText(w - 20)
        local n = #buttons
        local inner = w - 20
        local perLine = max(1, min(n, floor((inner + S.choiceGap) / (S.choiceMinW + S.choiceGap))))
        -- botões com texto longo pedem mais espaço
        local need = 0
        for _, b in ipairs(buttons) do need = max(need, b.text:GetStringWidth() + 40) end
        while perLine > 1 and (inner - (perLine - 1) * S.choiceGap) / perLine < need do perLine = perLine - 1 end
        local bw = floor((inner - (perLine - 1) * S.choiceGap) / perLine)
        if perLine == n then bw = min(bw, max(160, need)) end
        local lines = math.ceil(n / perLine)
        local top = S.rowPadY + th + 10
        ctrl:ClearAllPoints()
        ctrl:SetPoint("TOPLEFT", self, "TOPLEFT", 10, -top)
        ctrl:SetSize(inner, lines * S.choiceH + (lines - 1) * S.choiceGap)
        for i, b in ipairs(buttons) do
            local li = floor((i - 1) / perLine)
            local ci = (i - 1) % perLine
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", ctrl, "TOPLEFT", ci * (bw + S.choiceGap), -li * (S.choiceH + S.choiceGap))
        end
        return top + ctrl:GetHeight() + S.rowPadY + 2
    end

    function row:Refresh()
        self:RefreshActive()
        for _, b in ipairs(buttons) do PaintButton(b, false) end
    end
    return row
end

--------------------------------------------------------------------------------
-- Botão de ação
--------------------------------------------------------------------------------
local function BuildAction(parent, def, sec)
    local row = NewRow(parent, def, sec)
    local kind = def.danger and "danger" or (def.primary and "primary") or nil
    local btn = U.Button(row, "", 170, function()
        if row.active and def.run then def.run() end
    end, kind)
    btn:SetHeight(30)
    btn:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY + 1)
    btn:HookScript("OnEnter", function() row.hl:Show(); RowTooltip(row) end)
    btn:HookScript("OnLeave", function() row.hl:Hide() end)
    row.ctrl = btn

    function row:LocalizeExtra()
        btn.text:SetText(U.L(def.key, 3) or U.L(def.key))
        btn:SetWidth(max(150, min(S.ctrlW, btn.text:GetStringWidth() + 44)))
    end
    function row:Refresh()
        local on = self:RefreshActive()
        btn.disabled = not on
        if btn.Paint then btn.Paint(btn:IsMouseOver()) end
    end
    return row
end

--------------------------------------------------------------------------------
-- Nota explicativa
--------------------------------------------------------------------------------
local function BuildNote(parent, def, sec)
    local row = CreateFrame("Frame", nil, parent)
    row.def, row.sec, row.isNote = def, sec, true
    local bg = U.Tex(row, "BACKGROUND")
    bg:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -8)
    bg:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 8)
    Azaath.Gradient(bg, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.09, C.accent[1], C.accent[2], C.accent[3], 0.01)
    local bar = U.Tex(row, "BORDER", nil, C.accent[1], C.accent[2], C.accent[3], 0.85)
    bar:SetWidth(2)
    bar:SetPoint("TOPLEFT", bg, "TOPLEFT")
    bar:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT")
    local icon = U.Tex(row, "ARTWORK", MEDIA .. "MapUI\\Quill", C.accent[1], C.accent[2], C.accent[3], 0.9)
    icon:SetSize(16, 16)
    icon:SetPoint("TOPLEFT", bg, "TOPLEFT", 12, -9)
    local text = U.Text(row, 12, C.cream)
    text:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 1)
    text:SetSpacing(2)
    text:SetAlpha(0.88)

    function row:Localize()
        text:SetText(U.L(def.key))
        self.search = (U.L(def.key) or ""):lower()
    end
    function row:Measure(w)
        text:SetWidth(w - 50)
        return floor(text:GetStringHeight() + 0.5) + 18 + 16
    end
    function row:Refresh()
        Azaath.Gradient(bg, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.09, C.accent[1], C.accent[2], C.accent[3], 0.01)
        bar:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.85)
        icon:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
    end
    function row:RefreshActive() return true end
    return row
end

--------------------------------------------------------------------------------
-- Captura de tecla de atalho
--------------------------------------------------------------------------------
local IGNORED_BIND_KEYS = {
    LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true,
}
local MOUSE_BIND_MAP = {
    RightButton  = "BUTTON2",
    MiddleButton = "BUTTON3",
    Button4      = "BUTTON4",
    Button5      = "BUTTON5",
}

local function BuildKeybind(parent, def, sec)
    local row = NewRow(parent, def, sec)
    local ctrl = CreateFrame("Frame", nil, row)
    ctrl:SetSize(S.ctrlW, 28)
    ctrl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY)
    row.ctrl = ctrl

    local clear = U.IconButton(ctrl, 24, MEDIA .. "MapUI\\Close", nil, U.L("ui.keyClearTip"))
    clear:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)

    local btn = CreateFrame("Button", nil, ctrl)
    btn:SetHeight(28)
    btn:SetPoint("LEFT", ctrl, "LEFT", 0, 0)
    btn:SetPoint("RIGHT", clear, "LEFT", -6, 0)
    Azaath.SetBackdrop(btn, U.Backdrop())
    btn.text = U.Text(btn, 12, C.cream, Azaath.media.fontBold)
    btn.text:SetWordWrap(false)
    btn.text:SetJustifyH("CENTER")
    btn.text:SetPoint("LEFT", 8, 0)
    btn.text:SetPoint("RIGHT", -8, 0)

    local listening = false
    local suppressClick = false

    local function GetKey()
        if def.binding then
            return _G.GetBindingKey and _G.GetBindingKey(def.binding) or nil
        end
        local v = U.GetValue(def)
        return (type(v) == "string" and v ~= "") and v or nil
    end

    local function SaveKey(newKey)
        if def.binding then
            U.SetBindingKey(def.binding, newKey, def.apply)
        else
            U.SetValue(def, newKey or "")
        end
    end

    local function PaintKey(hover)
        if listening then
            btn:SetBackdropColor(C.accent[1] * 0.30, C.accent[2] * 0.22, C.accent[3] * 0.08, 1)
            btn:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1)
            btn.text:SetTextColor(1, 0.94, 0.76)
            btn.text:SetText(U.L("ui.keyPress"))
            return
        end
        local k = GetKey()
        local label = FormatKeyName(k)
        btn:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.95)
        local bc = hover and C.accent or C.gold
        btn:SetBackdropBorderColor(bc[1], bc[2], bc[3], hover and 0.9 or 0.35)
        if label then
            btn.text:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
            btn.text:SetText(label)
        else
            btn.text:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
            btn.text:SetText(U.L("ui.keyNone"))
        end
        clear:SetAlpha(k and 1 or 0.25)
    end

    local function StopListening()
        if not listening then return end
        listening = false
        btn:EnableKeyboard(false)
        if btn.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
            pcall(btn.SetPropagateKeyboardInput, btn, true)
        end
        btn:EnableMouseWheel(false)
        PaintKey(btn:IsMouseOver())
    end

    local function StartListening()
        if not row.active then return end
        if InCombatLockdown and InCombatLockdown() then return end
        listening = true
        btn:EnableKeyboard(true)
        if btn.SetPropagateKeyboardInput then pcall(btn.SetPropagateKeyboardInput, btn, false) end
        btn:EnableMouseWheel(true)
        PaintKey(true)
    end

    local function WithMods(baseKey)
        local p = ""
        if IsAltKeyDown and IsAltKeyDown() then p = p .. "ALT-" end
        if IsControlKeyDown and IsControlKeyDown() then p = p .. "CTRL-" end
        if IsShiftKeyDown and IsShiftKeyDown() then p = p .. "SHIFT-" end
        return p .. baseKey
    end

    btn:SetScript("OnMouseDown", function(_, mouseBtn)
        if not listening then return end
        if mouseBtn == "LeftButton" then
            suppressClick = true
            StopListening()
            return
        end
        local mapped = MOUSE_BIND_MAP[mouseBtn]
        if mapped then
            SaveKey(WithMods(mapped))
            StopListening()
            row:Refresh()
        end
    end)

    btn:SetScript("OnClick", function()
        if suppressClick then
            suppressClick = false
            return
        end
        if not listening then StartListening() end
    end)

    btn:SetScript("OnKeyDown", function(self, key)
        if not listening then
            if self.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
                pcall(self.SetPropagateKeyboardInput, self, true)
            end
            self:EnableKeyboard(false)
            return
        end
        if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, false) end
        if IGNORED_BIND_KEYS[key] then return end
        if key == "ESCAPE" then
            StopListening()
            return
        end
        if key == "BACKSPACE" or key == "DELETE" then
            SaveKey(nil)
        else
            SaveKey(WithMods(key))
        end
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        StopListening()
        row:Refresh()
    end)
    -- SetScript("OnKeyDown") ativa o teclado implicitamente no WoW; desliga até clicar para capturar.
    btn:EnableKeyboard(false)
    if btn.SetPropagateKeyboardInput and not (InCombatLockdown and InCombatLockdown()) then
        pcall(btn.SetPropagateKeyboardInput, btn, true)
    end

    btn:SetScript("OnMouseWheel", function(_, delta)
        if not listening then return end
        local key = delta > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN"
        SaveKey(WithMods(key))
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        StopListening()
        row:Refresh()
    end)

    btn:SetScript("OnHide", StopListening)
    btn:SetScript("OnEnter", function() row:GetScript("OnEnter")(row); PaintKey(true) end)
    btn:SetScript("OnLeave", function() row:GetScript("OnLeave")(row); PaintKey(false) end)
    clear:HookScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    clear:HookScript("OnLeave", function() row:GetScript("OnLeave")(row) end)

    clear:SetScript("OnClick", function()
        if not row.active then return end
        if InCombatLockdown and InCombatLockdown() then return end
        StopListening()
        SaveKey(nil)
        Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
        row:Refresh()
    end)

    function row:LocalizeExtra()
        clear.tipTitle = U.L("ui.keyClearTip")
    end

    function row:Refresh()
        local on = self:RefreshActive()
        btn:EnableMouse(on)
        clear:EnableMouse(on)
        PaintKey(btn:IsMouseOver())
    end
    return row
end

--------------------------------------------------------------------------------
-- Banner destaque (cards principais como Designer de Placas, Estúdio, Presets)
--------------------------------------------------------------------------------
local function BuildHero(parent, def, sec)
    local row = CreateFrame("Frame", nil, parent)
    row.def, row.sec, row.active = def, sec, true

    local bg = row:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(ART .. "HeroBanner")
    bg:SetPoint("TOPLEFT", row, "TOPLEFT", 2, -2)
    bg:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -2, 2)

    local halo = U.Tex(row, "BACKGROUND", MEDIA .. "Glow", C.accent[1], C.accent[2], C.accent[3], 0.28)
    halo:SetSize(84, 84)
    halo:SetBlendMode("ADD")
    halo:SetPoint("LEFT", row, "LEFT", -2, 0)

    local iconBox = CreateFrame("Frame", nil, row)
    iconBox:SetSize(46, 46)
    iconBox:SetPoint("TOPLEFT", row, "TOPLEFT", 18, -18)
    U.Box(iconBox, C.bg, 1, C.accent, 0.75)
    local icon = U.Tex(iconBox, "ARTWORK", def.icon or "Interface\\Icons\\INV_Misc_Gear_01")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    local title = U.Text(row, 15, C.accent, Azaath.media.fontTitleB)
    title:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 14, 1)

    local cmdPill = CreateFrame("Frame", nil, row)
    cmdPill:SetHeight(20)
    cmdPill:SetPoint("TOPRIGHT", row, "TOPRIGHT", -16, -16)
    U.Box(cmdPill, C.bg, 0.85, C.gold, 0.35)
    local cmd = U.Text(cmdPill, 10, C.gold, Azaath.media.fontBold)
    cmd:SetWordWrap(false)
    cmd:SetPoint("CENTER", cmdPill, "CENTER", 0, 0)

    local desc = U.Text(row, 12, C.cream)
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    desc:SetAlpha(0.86)
    desc:SetSpacing(2)

    local btns = {}
    local btnDefs = def.buttons or (def.run and { { key = def.btnKey or def.key, primary = true, run = def.run, needs = def.needs } }) or {}
    for i, bd in ipairs(btnDefs) do
        local kind = bd.danger and "danger" or (bd.primary and "primary") or nil
        local b = U.Button(row, "", 160, function(self)
            if bd.run and not self.disabled then bd.run() end
        end, kind, bd.icon)
        b:SetHeight(30)
        b.bdef = bd
        btns[i] = b
    end

    function row:Localize()
        local t = U.L(def.key) or ""
        local d = U.L(def.key, 2) or ""
        title:SetText(Azaath.Upper and Azaath.Upper(t) or t)
        desc:SetText(d)
        if def.cmd and def.cmd ~= "" then
            cmd:SetText(def.cmd)
            cmdPill:SetWidth(max(56, cmd:GetStringWidth() + 18))
            cmdPill:Show()
        else
            cmdPill:Hide()
        end
        local words = { t, d, def.cmd or "" }
        for _, b in ipairs(btns) do
            local bk = b.bdef.key
            local bt = U.L(bk, 3) or U.L(bk) or ""
            b.text:SetText(bt)
            b:SetWidth(max(132, b.text:GetStringWidth() + (b.icon and 48 or 30)))
            local tipBody = U.L(bk, 2)
            if tipBody and tipBody ~= "" then
                b.tipTitle, b.tipBody = U.L(bk), tipBody
            end
            words[#words + 1] = bt
            words[#words + 1] = tipBody or ""
        end
        self.search = table.concat(words, " "):lower()
    end

    function row:Measure(w)
        local cmdReserve = (def.cmd and def.cmd ~= "" and cmdPill:IsShown()) and (cmdPill:GetWidth() + 14) or 0
        local textW = max(240, w - 18 - 46 - 14 - 18)
        title:SetWidth(max(180, textW - cmdReserve))
        desc:SetWidth(textW)
        local th = title:GetStringHeight() + 5 + desc:GetStringHeight()
        local topH = max(46, floor(th + 0.5))
        local curY = -18 - topH - 12
        local cx = 18 + 46 + 14
        local maxX = w - 16
        local rowTop = curY
        for _, b in ipairs(btns) do
            local bw = b:GetWidth()
            if cx + bw > maxX and cx > (18 + 46 + 14) then
                cx = 18 + 46 + 14
                rowTop = rowTop - 36
            end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", self, "TOPLEFT", cx, rowTop)
            cx = cx + bw + 8
        end
        if #btns == 0 then
            return max(84, 18 + topH + 18)
        end
        return max(108, (-rowTop) + 30 + 16)
    end

    function row:Refresh()
        local on = U.IsActive(def, sec)
        self.active = on
        halo:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.28)
        iconBox:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.75)
        title:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        for _, b in ipairs(btns) do
            local bon = on
            if bon and b.bdef.needs then bon = PathOn(b.bdef.needs) end
            b.disabled = not bon
            b:SetAlpha(bon and 1 or 0.4)
            if b.Paint then b.Paint(b:IsMouseOver()) end
        end
    end
    function row:RefreshActive() return self.active end
    return row
end

--------------------------------------------------------------------------------
-- Grade de Módulos (AzaathUI vs Blizzard em 1 clique)
--------------------------------------------------------------------------------
local function BuildModuleGrid(parent, def, sec)
    local row = CreateFrame("Frame", nil, parent)
    row.def, row.sec, row.active = def, sec, true
    local cells = {}
    local CELL_H, GAP = 52, 8

    local function IsModOn(m)
        if m.get then return m.get() and true or false end
        local p = m.paths and m.paths[1]
        return p and PathOn(p) or false
    end

    local function ToggleMod(m)
        local v = not IsModOn(m)
        if m.set then
            m.set(v)
        else
            for _, p in ipairs(m.paths or {}) do
                local t, k = U.Resolve(p)
                if t then t[k] = v end
            end
            if m.hb and Azaath.db and Azaath.db.hideBlizzard then
                Azaath.db.hideBlizzard[m.hb] = v
            end
        end
        if m.onToggle then pcall(m.onToggle, v) end
        U.MarkReload()
        Azaath.PlaySound(v and "igMainMenuOptionCheckBoxOn" or "igMainMenuOptionCheckBoxOff")
        row:Refresh()
    end

    local function PaintCell(c, hover)
        local on = IsModOn(c.mod)
        if on then
            c:SetBackdropColor(0.06, 0.13, 0.19, hover and 0.98 or 0.90)
            c:SetBackdropBorderColor(hover and C.cyan[1] or C.gold[1], hover and C.cyan[2] or C.gold[2], hover and C.cyan[3] or C.gold[3], hover and 0.9 or 0.45)
            c.pill:SetBackdropColor(C.cyan[1] * 0.22, C.cyan[2] * 0.22, C.cyan[3] * 0.25, 0.95)
            c.pill:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.75)
            c.pillText:SetTextColor(C.cyan[1], C.cyan[2], C.cyan[3])
            c.pillText:SetText("AZAATH")
            c.title:SetTextColor(C.cream[1], C.cream[2], C.cream[3])
            c.icon:SetDesaturated(false)
            c.icon:SetAlpha(1)
        else
            c:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], hover and 0.95 or 0.78)
            c:SetBackdropBorderColor(C.slate[1], C.slate[2], C.slate[3], hover and 0.75 or 0.35)
            c.pill:SetBackdropColor(0.10, 0.12, 0.16, 0.9)
            c.pill:SetBackdropBorderColor(C.slate[1], C.slate[2], C.slate[3], 0.5)
            c.pillText:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
            c.pillText:SetText("BLIZZARD")
            c.title:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
            c.icon:SetDesaturated(true)
            c.icon:SetAlpha(0.55)
        end
    end

    for i, m in ipairs(def.modules or {}) do
        local c = CreateFrame("Button", nil, row)
        c:SetHeight(CELL_H)
        c.mod = m
        Azaath.SetBackdrop(c, U.Backdrop())

        local ib = CreateFrame("Frame", nil, c)
        ib:SetSize(30, 30)
        ib:SetPoint("LEFT", c, "LEFT", 10, 0)
        U.Box(ib, C.bg, 1, C.gold, 0.45)
        c.icon = U.Tex(ib, "ARTWORK", m.icon)
        c.icon:SetPoint("TOPLEFT", 1, -1)
        c.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        c.pill = CreateFrame("Frame", nil, c)
        c.pill:SetSize(64, 18)
        c.pill:SetPoint("RIGHT", c, "RIGHT", -8, 0)
        Azaath.SetBackdrop(c.pill, U.Backdrop())
        c.pillText = U.Text(c.pill, 9, C.cyan, Azaath.media.fontBold)
        c.pillText:SetWordWrap(false)
        c.pillText:SetPoint("CENTER", c.pill, "CENTER", 0, 0)

        c.title = U.Text(c, 12, C.cream, Azaath.media.fontBold)
        c.title:SetWordWrap(false)
        c.title:SetPoint("LEFT", ib, "RIGHT", 10, 0)
        c.title:SetPoint("RIGHT", c.pill, "LEFT", -6, 0)

        c:SetScript("OnClick", function() ToggleMod(m) end)
        c:SetScript("OnEnter", function(self)
            PaintCell(self, true)
            local on = IsModOn(m)
            local stateStr = on and U.L("mod.state.azaath") or U.L("mod.state.blizz")
            U.Tooltip(self, U.L("mod." .. m.key), U.L("mod." .. m.key, 2), {
                { stateStr, on and C.cyan[1] or C.dim[1], on and C.cyan[2] or C.dim[2], on and C.cyan[3] or C.dim[3] },
                { U.L("ui.reloadTip"), C.reload[1], C.reload[2], C.reload[3] },
            })
        end)
        c:SetScript("OnLeave", function(self)
            PaintCell(self, false)
            HideTip()
        end)
        cells[i] = c
    end

    function row:Localize()
        local words = {}
        for _, c in ipairs(cells) do
            local t = U.L("mod." .. c.mod.key) or ""
            local d = U.L("mod." .. c.mod.key, 2) or ""
            c.title:SetText(t)
            words[#words + 1] = t
            words[#words + 1] = d
            PaintCell(c, c:IsMouseOver())
        end
        self.search = table.concat(words, " "):lower()
    end

    function row:Measure(w)
        local cols = w >= 660 and 3 or 2
        local inner = w - 16
        local cw = floor((inner - (cols - 1) * GAP) / cols)
        for i, c in ipairs(cells) do
            local ci = (i - 1) % cols
            local ri = floor((i - 1) / cols)
            c:SetWidth(cw)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", self, "TOPLEFT", 8 + ci * (cw + GAP), -8 - ri * (CELL_H + GAP))
        end
        local rowsN = math.ceil(#cells / cols)
        return 16 + rowsN * CELL_H + max(0, rowsN - 1) * GAP
    end

    function row:Refresh()
        for _, c in ipairs(cells) do PaintCell(c, c:IsMouseOver()) end
    end
    function row:RefreshActive() return true end
    return row
end

--------------------------------------------------------------------------------
-- Campo de texto (input)
--------------------------------------------------------------------------------
local function BuildInput(parent, def, sec)
    local row = NewRow(parent, def, sec)
    local ctrl = CreateFrame("Frame", nil, row)
    ctrl:SetSize(S.ctrlW, 26)
    ctrl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY + 2)
    row.ctrl = ctrl

    local okBtn
    if not def.readonly then
        okBtn = U.Button(ctrl, def.btnLabel or "OK", 54, nil)
        okBtn:SetHeight(24)
        okBtn:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)
    end

    local box = CreateFrame("EditBox", nil, ctrl)
    box:SetHeight(24)
    box:SetPoint("LEFT", ctrl, "LEFT", 0, 0)
    if okBtn then
        box:SetPoint("RIGHT", okBtn, "LEFT", -6, 0)
    else
        box:SetPoint("RIGHT", ctrl, "RIGHT", 0, 0)
    end
    box:SetAutoFocus(false)
    box:SetFont(Azaath.media.font, 11.5, "")
    box:SetTextInsets(7, 7, 0, 0)
    box:SetMaxLetters(def.maxLetters or 128)
    U.ApplyHairline(box, C.bg, 0.96, C.gold, 0.35)
    box:SetTextColor(C.cream[1], C.cream[2], C.cream[3])

    local ph = U.Text(box, 11, C.off)
    ph:SetWordWrap(false)
    ph:SetPoint("LEFT", box, "LEFT", 7, 0)
    ph:SetPoint("RIGHT", box, "RIGHT", -7, 0)
    ph:SetText(def.placeholder or "")

    local function Commit()
        if not row.active then return end
        local txt = box:GetText() or ""
        if def.run then
            local ok = def.run(txt)
            if ok ~= false and def.clearOnRun then
                box:SetText("")
                ph:Show()
            end
        else
            U.SetValue(def, txt)
        end
        box:ClearFocus()
        if U.RefreshVisible then U.RefreshVisible() end
    end

    if okBtn then
        okBtn:SetScript("OnClick", function()
            if row.active then
                Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
                Commit()
            end
        end)
        okBtn:HookScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
        okBtn:HookScript("OnLeave", function() row:GetScript("OnLeave")(row) end)
    end

    box:SetScript("OnTextChanged", function(self)
        ph:SetShown((self:GetText() or "") == "" and (def.placeholder or "") ~= "")
    end)
    box:SetScript("OnEditFocusGained", function(self)
        if not row.active then self:ClearFocus(); return end
        self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.95)
        if def.readonly then self:HighlightText() end
    end)
    box:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.35)
        if def.readonly then
            local v = U.GetValue(def)
            if type(v) == "string" then self:SetText(v) end
        end
    end)
    box:SetScript("OnEnterPressed", function()
        if def.readonly then box:ClearFocus() else Commit() end
    end)
    box:SetScript("OnEscapePressed", function(self)
        local v = U.GetValue(def)
        if v ~= nil then self:SetText(tostring(v)) end
        self:ClearFocus()
    end)
    box:SetScript("OnEnter", function() row:GetScript("OnEnter")(row) end)
    box:SetScript("OnLeave", function() row:GetScript("OnLeave")(row) end)

    function row:LocalizeExtra()
        if okBtn and def.btnKey then
            okBtn.text:SetText(U.L(def.btnKey))
            okBtn:SetWidth(max(46, okBtn.text:GetStringWidth() + 18))
        end
    end

    function row:Refresh()
        local on = self:RefreshActive()
        box:EnableMouse(on)
        if okBtn then okBtn.disabled = not on; okBtn:SetAlpha(on and 1 or 0.4) end
        if not box:HasFocus() then
            local v = U.GetValue(def)
            local s = v ~= nil and tostring(v) or ""
            box:SetText(s)
            ph:SetShown(s == "" and (def.placeholder or "") ~= "")
        end
    end
    return row
end

--------------------------------------------------------------------------------
-- Lista suspensa dinâmica (select)
--------------------------------------------------------------------------------
local selectMenu
local function GetSelectMenu()
    if selectMenu then return selectMenu end
    local m = CreateFrame("Frame", "AzaathUISelectMenu", UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetFrameLevel(120)
    m:EnableMouse(true)
    m:SetClampedToScreen(true)
    U.ApplyHairline(m, C.bg, 0.98, C.accent, 0.78)
    m:Hide()

    local sc = CreateFrame("ScrollFrame", nil, m)
    sc:SetPoint("TOPLEFT", m, "TOPLEFT", 4, -4)
    sc:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -4, 4)
    sc:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, sc)
    sc:SetScrollChild(child)
    sc:SetScript("OnMouseWheel", function(self, delta)
        local maxS = max(0, child:GetHeight() - self:GetHeight())
        local cur = self:GetVerticalScroll() or 0
        self:SetVerticalScroll(max(0, min(maxS, cur - delta * 24)))
    end)
    m.scroll = sc
    m.child = child
    m.rows = {}
    selectMenu = m
    return m
end

local function BuildSelect(parent, def, sec)
    local row = NewRow(parent, def, sec)
    local ctrl = CreateFrame("Frame", nil, row)
    ctrl:SetSize(S.ctrlW, 26)
    ctrl:SetPoint("TOPRIGHT", row, "TOPRIGHT", -10, -S.rowPadY + 2)
    row.ctrl = ctrl

    local btn = CreateFrame("Button", nil, ctrl)
    btn:SetAllPoints()
    U.ApplyHairline(btn, C.bg, 0.96, C.gold, 0.40)

    local arrow = U.Tex(btn, "ARTWORK", MEDIA .. "MapUI\\ChevronDown", C.accent[1], C.accent[2], C.accent[3], 0.9)
    arrow:SetSize(11, 11)
    arrow:SetPoint("RIGHT", btn, "RIGHT", -9, 0)

    local lbl = U.Text(btn, 12, C.cream, Azaath.media.fontBold)
    lbl:SetWordWrap(false)
    lbl:SetPoint("LEFT", btn, "LEFT", 10, 0)
    lbl:SetPoint("RIGHT", arrow, "LEFT", -6, 0)

    local function ResolveOpts()
        local raw, ord
        if type(def.options) == "function" then
            raw, ord = def.options()
        else
            raw = def.options or {}
        end
        if type(def.order) == "function" then
            ord = def.order()
        elseif type(def.order) == "table" then
            ord = def.order
        end
        if not ord then
            ord = {}
            if #raw > 0 then
                local map = {}
                for _, item in ipairs(raw) do
                    if type(item) == "table" then
                        map[item.v] = item.label or tostring(item.v)
                        ord[#ord + 1] = item.v
                    else
                        map[item] = tostring(item)
                        ord[#ord + 1] = item
                    end
                end
                return map, ord
            end
            for k in pairs(raw) do ord[#ord + 1] = k end
            table.sort(ord, function(a, b) return tostring(a) < tostring(b) end)
        end
        return raw, ord
    end

    btn:SetScript("OnClick", function(self)
        if not row.active then return end
        local m = GetSelectMenu()
        if m:IsShown() and m.owner == self then
            m:Hide()
            return
        end
        m.owner = self
        m:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.78)
        local map, ord = ResolveOpts()
        local cur = U.GetValue(def)
        local w = self:GetWidth() or S.ctrlW
        local ITEM_H = 24
        for _, r in ipairs(m.rows) do r:Hide() end
        for i, key in ipairs(ord) do
            local item = m.rows[i]
            if not item then
                item = CreateFrame("Button", nil, m.child)
                item:SetHeight(ITEM_H)
                item.hl = U.Tex(item, "BACKGROUND", nil, C.accent[1], C.accent[2], C.accent[3], 0.16)
                item.hl:SetAllPoints()
                item.hl:Hide()
                item.txt = U.Text(item, 11.5, C.cream, Azaath.media.fontBold)
                item.txt:SetWordWrap(false)
                item.txt:SetPoint("LEFT", item, "LEFT", 8, 0)
                item.txt:SetPoint("RIGHT", item, "RIGHT", -8, 0)
                item:SetScript("OnEnter", function(s) s.hl:Show() end)
                item:SetScript("OnLeave", function(s) s.hl:Hide() end)
                m.rows[i] = item
            end
            item:SetWidth(w - 8)
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", m.child, "TOPLEFT", 0, -(i - 1) * ITEM_H)
            if def.path == "theme.font" and Azaath.GetFont then
                local previewFont = Azaath:GetFont(key)
                local okP, appP = pcall(item.txt.SetFont, item.txt, previewFont, 12, "")
                if not okP or appP == false then
                    pcall(item.txt.SetFont, item.txt, Azaath.media.fontBold, 11.5, "")
                end
            else
                pcall(item.txt.SetFont, item.txt, Azaath.media.fontBold, 11.5, "")
            end
            item.txt:SetText(tostring(map[key] or key))
            local isCur = (key == cur)
            item.txt:SetTextColor(isCur and C.accent[1] or C.cream[1], isCur and C.accent[2] or C.cream[2], isCur and C.accent[3] or C.cream[3])
            item:SetScript("OnClick", function()
                m:Hide()
                Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
                U.SetValue(def, key)
                row:Refresh()
            end)
            item:Show()
        end
        local visN = min(#ord, 10)
        local totalH = max(ITEM_H, #ord * ITEM_H)
        m.child:SetSize(w - 8, totalH)
        m:SetSize(w, visN * ITEM_H + 8)
        m.scroll:SetVerticalScroll(0)
        m:ClearAllPoints()
        m:SetPoint("TOPRIGHT", self, "BOTTOMRIGHT", 0, -4)
        m:Show()
    end)

    btn:SetScript("OnEnter", function(self)
        row:GetScript("OnEnter")(row)
        self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
    end)
    btn:SetScript("OnLeave", function(self)
        row:GetScript("OnLeave")(row)
        self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.40)
    end)
    row:HookScript("OnHide", function()
        if selectMenu and selectMenu.owner == btn then selectMenu:Hide() end
    end)

    function row:Refresh()
        local on = self:RefreshActive()
        btn:EnableMouse(on)
        arrow:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 0.9)
        local map = ResolveOpts()
        local cur = U.GetValue(def)
        local txt = (cur ~= nil and (map[cur] or tostring(cur))) or (def.placeholder or "-")
        lbl:SetText(txt)
        lbl:SetTextColor(cur ~= nil and C.cream[1] or C.dim[1], cur ~= nil and C.cream[2] or C.dim[2], cur ~= nil and C.cream[3] or C.dim[3])
    end
    return row
end

U.BUILDERS = {
    toggle     = BuildToggle,
    slider     = BuildSlider,
    choice     = BuildChoice,
    color      = BuildColor,
    input      = BuildInput,
    select     = BuildSelect,
    keybind    = BuildKeybind,
    button     = BuildAction,
    note       = BuildNote,
    hero       = BuildHero,
    modulegrid = BuildModuleGrid,
}
