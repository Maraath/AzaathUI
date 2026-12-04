--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config/Window.lua
    Códice de Configuração (/azaath):
      * Cabeçalho com emblema animado, busca global, idioma, Assistente e
        Modo de Edição Visual;
      * Barra superior de Macro-Domínios (5 domínios) + coluna lateral limpa
        mostrando apenas os 2 a 4 módulos amplos do domínio ativo;
      * Cartões de seção com ocultação dinâmica de opções inativas, grade em
        2 colunas para interruptores e gaveta recolhível "Medidas & Posição".
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.ConfigUI

local ipairs, pairs, format, type = ipairs, pairs, string.format, type
local floor, max, min, abs = math.floor, math.max, math.min, math.abs
local C, MEDIA, L = U.C, U.MEDIA, U.L

local G = {
    W = 1180, H = 740,
    pad = 18,
    navW = 252,
    headerH = 110,
    topBarH = 54,
    domBarH = 40,
    footerH = 48,
    modBtnH = 56,
    modGap = 8,
    pageHeadH = 58,
    cardGap = 14,
    cardPad = 16,
    wheelStep = 70,
}

local window, nav, navScroll, navChild, content, scroll, scrollTrack, scrollThumb
local pageTitle, pageSub, pageGroup, noResults, domainFlare
local searchBox, searchPopup, footerLegend, pendingText, pendingBtn
local langButtons, header = {}, {}
U.pages, U.navButtons, U.domainButtons = {}, {}, {}
U.filter = ""
U.pendingReload = false
U.currentDomain = nil

--------------------------------------------------------------------------------
-- Recarga pendente
--------------------------------------------------------------------------------
function U.MarkReload()
    U.pendingReload = true
    if pendingBtn then pendingBtn:Show(); pendingText:Show() end
end

--------------------------------------------------------------------------------
-- Restaurar seção
--------------------------------------------------------------------------------
local function ValuesDiffer(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a ~= b end
    return (a[1] or 0) ~= (b[1] or 0) or (a[2] or 0) ~= (b[2] or 0) or (a[3] or 0) ~= (b[3] or 0)
end

local function ResetSection(card)
    local name = L(card.sec.key)
    U.ShowPopup("AZAATHUI_SECTION_RESET", { run = function()
        for _, row in ipairs(card.rows) do
            local def = row.def
            if def.t == "toggle" or def.t == "slider" or def.t == "choice" or def.t == "color" or def.t == "input" or def.t == "select" or (def.t == "keybind" and def.path) then
                local old = U.CopyDeep(U.GetValue(def))
                for _, p in ipairs(def.resetPaths or { def.path }) do U.ResetPath(p) end
                local new = U.GetValue(def)
                if ValuesDiffer(old, new) then
                    if def.reload then U.MarkReload() end
                    if def.apply then pcall(def.apply, new) end
                    if def.onChange then def.onChange(new) end
                end
            elseif def.t == "keybind" and def.binding and def.defaultKey and U.SetBindingKey then
                U.SetBindingKey(def.binding, def.defaultKey, def.apply)
            end
        end
        U.RefreshVisible()
        Azaath:Print(format(L("msg.sectionReset"), name))
    end }, name)
end

--------------------------------------------------------------------------------
-- Rolagem suave + barra arrastável (declaradas antes de Layout/Drawer)
--------------------------------------------------------------------------------
local function MaxScroll()
    local child = scroll and scroll:GetScrollChild()
    if not child then return 0 end
    return max(0, child:GetHeight() - scroll:GetHeight())
end

local function UpdateThumb()
    if not (scroll and scrollTrack and scrollThumb) then return end
    local maxS = MaxScroll()
    if maxS <= 1 then scrollTrack:Hide(); return end
    scrollTrack:Show()
    local trackH = scrollTrack:GetHeight()
    local child = scroll:GetScrollChild()
    local ratio = min(1, scroll:GetHeight() / child:GetHeight())
    local th = max(36, floor(trackH * ratio))
    local off = floor((trackH - th) * (scroll:GetVerticalScroll() / maxS))
    scrollThumb:SetHeight(th)
    scrollThumb:ClearAllPoints()
    scrollThumb:SetPoint("TOP", scrollTrack, "TOP", 0, -off)
end

local function ScrollStep(self, elapsed)
    local cur = scroll:GetVerticalScroll()
    local target = min(MaxScroll(), max(0, scroll.target or 0))
    scroll.target = target
    if abs(target - cur) < 0.5 then
        scroll:SetVerticalScroll(target)
        self:SetScript("OnUpdate", nil)
    else
        scroll:SetVerticalScroll(cur + (target - cur) * min(1, elapsed * 14))
    end
    UpdateThumb()
end

local function ScrollTo(v, instant)
    if not scroll then return end
    scroll.target = min(MaxScroll(), max(0, v))
    if instant then
        scroll:SetVerticalScroll(scroll.target)
        UpdateThumb()
    else
        scroll:SetScript("OnUpdate", ScrollStep)
    end
end

--------------------------------------------------------------------------------
-- Cartão de seção + gaveta recolhível de Medidas & Posição
--------------------------------------------------------------------------------
local LayoutPage

local function BuildDrawerBar(card, page)
    local bar = CreateFrame("Button", nil, card)
    bar:SetHeight(32)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetTexture(U.ART .. "DrawerBar")
    bar.bg:SetAllPoints()

    bar.arrow = U.Tex(bar, "ARTWORK", MEDIA .. "MapUI\\ChevronRight", C.cyan[1], C.cyan[2], C.cyan[3], 0.9)
    bar.arrow:SetSize(12, 12)
    bar.arrow:SetPoint("LEFT", bar, "LEFT", 12, 0)

    bar.text = U.Text(bar, 11.5, C.cream, Azaath.media.fontBold)
    bar.text:SetWordWrap(false)
    bar.text:SetPoint("LEFT", bar.arrow, "RIGHT", 8, 0)

    bar.moveBtn = U.Button(bar, "", 126, function()
        Azaath:GetModule("Config"):ToggleEditMode(true)
    end, nil, MEDIA .. "MapUI\\Layers")
    bar.moveBtn:SetHeight(24)
    bar.moveBtn:SetPoint("RIGHT", bar, "RIGHT", -8, 0)

    bar:SetScript("OnClick", function()
        card.geoOpen = not card.geoOpen
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        LayoutPage(page)
        UpdateThumb()
    end)
    bar:SetScript("OnEnter", function(self)
        self.bg:SetVertexColor(1.15, 1.15, 1.15)
        U.Tooltip(self, L("ui.geoDrawerTitle"), L("ui.geoDrawerTip"))
    end)
    bar:SetScript("OnLeave", function(self)
        self.bg:SetVertexColor(1, 1, 1)
        U.HideTip()
    end)
    return bar
end

local function BuildCard(page, sec)
    local card = CreateFrame("Frame", nil, page.child)
    card.sec, card.rows, card.mainRows, card.geoRows = sec, {}, {}, {}
    card.geoOpen = false
    U.Box(card, C.card, sec.heroBanner and 0.95 or 0.86, C.gold, sec.heroBanner and 0.34 or 0.18)
    U.CardCorners(card, sec.heroBanner and 0.92 or 0.72)

    if not sec.heroBanner then
        local band = card:CreateTexture(nil, "BACKGROUND", nil, 2)
        band:SetTexture(U.ART .. "CardBand")
        band:SetHeight(44)
        band:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        band:SetPoint("TOPRIGHT", card, "TOPRIGHT", -1, -1)

        local glow = U.Tex(card, "BORDER")
        glow:SetHeight(1)
        glow:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
        glow:SetPoint("TOPRIGHT", card, "TOP", 0, -1)
        Azaath.Gradient(glow, "HORIZONTAL", C.cyan[1], C.cyan[2], C.cyan[3], 0.65, C.gold[1], C.gold[2], C.gold[3], 0)

        local mark = U.Tex(card, "ARTWORK", MEDIA .. "Diamond", C.cyan[1], C.cyan[2], C.cyan[3])
        mark:SetSize(9, 9)
        mark:SetPoint("TOPLEFT", card, "TOPLEFT", G.cardPad, -G.cardPad - 3)

        card.title = U.Text(card, 13, C.accent, Azaath.media.fontTitleB)
        card.title:SetWordWrap(false)
        card.title:SetPoint("TOPLEFT", mark, "TOPRIGHT", 8, 3)
        card.desc = U.Text(card, 11, C.dim)
        card.desc:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)

        if not sec.noReset then
            card.reset = U.Button(card, "", 150, function() ResetSection(card) end, "ghost", MEDIA .. "MapUI\\Restore")
            card.reset:SetHeight(22)
            card.reset:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -10)
        end
    end

    for _, def in ipairs(sec.rows) do
        local build = U.BUILDERS[def.t]
        if build then
            local row = build(card, def, sec)
            row:Localize()
            card.rows[#card.rows + 1] = row
            if def.geo then
                card.geoRows[#card.geoRows + 1] = row
            else
                card.mainRows[#card.mainRows + 1] = row
            end
        end
    end

    if #card.geoRows > 0 and not sec.heroBanner then
        card.drawer = BuildDrawerBar(card, page)
    end

    function card:Localize()
        if self.sec.heroBanner then
            self.search = ""
        else
            self.title:SetText(Azaath.Upper and Azaath.Upper(L(sec.key)) or L(sec.key))
            self.desc:SetText(L(sec.key, 2) or "")
            self.search = ((L(sec.key) or "") .. " " .. (L(sec.key, 2) or "")):lower()
            if self.reset then
                self.reset.text:SetText(L("ui.resetSection"))
                self.reset:SetWidth(self.reset.text:GetStringWidth() + 42)
                local tip = U.STR[U.LangCode()]["ui.resetSectionTip"]
                self.reset.tipTitle, self.reset.tipBody = tip[1], tip[2]
            end
            if self.drawer then
                self.drawer.moveBtn.text:SetText(L("ui.moveOnScreen"))
                self.drawer.moveBtn:SetWidth(max(118, self.drawer.moveBtn.text:GetStringWidth() + 40))
            end
        end
        for _, row in ipairs(self.rows) do row:Localize() end
    end
    card:Localize()
    page.cards[#page.cards + 1] = card
    return card
end

--------------------------------------------------------------------------------
-- Layout de página (ocultação dinâmica, 2 colunas de toggles e gaveta geo)
--------------------------------------------------------------------------------
local function Matches(text, filter)
    return filter == "" or (text and text:find(filter, 1, true) ~= nil)
end

local function IsSecActive(sec)
    return not sec.when or sec.when()
end

local function IsRowApplicable(def)
    return not def.when or def.when()
end

local function CountMatches(page, filter)
    local n = 0
    for _, card in ipairs(page.cards) do
        if IsSecActive(card.sec) then
            local all = Matches(card.search, filter)
            for _, row in ipairs(card.rows) do
                if not row.isNote and IsRowApplicable(row.def) and (all or Matches(row.search, filter)) then
                    n = n + 1
                end
            end
        end
    end
    return n
end

local function PlaceRows(card, rows, padX, innerW, iy, showAll)
    local shown = 0
    local i = 1
    while i <= #rows do
        local row = rows[i]
        if row.visible and showAll then
            -- Emparelha dois toggles com half = true lado a lado
            local nxt
            if row.isHalf then
                for j = i + 1, #rows do
                    if rows[j].visible then
                        if rows[j].isHalf then nxt = rows[j] end
                        break
                    end
                end
            end
            if nxt and nxt == rows[i + 1] then
                local halfW = floor((innerW - 8) / 2)
                row:Show()
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", card, "TOPLEFT", padX, -iy)
                row:SetWidth(halfW)
                local h1 = row:Measure(halfW)

                nxt:Show()
                nxt:ClearAllPoints()
                nxt:SetPoint("TOPLEFT", card, "TOPLEFT", padX + halfW + 8, -iy)
                nxt:SetWidth(halfW)
                local h2 = nxt:Measure(halfW)

                local h = max(h1, h2)
                row._topY, nxt._topY = iy, iy
                row:SetHeight(h)
                nxt:SetHeight(h)
                if row.sep then row.sep:SetShown(not row.isNote) end
                if nxt.sep then nxt.sep:SetShown(not nxt.isNote) end
                iy = iy + h
                shown = shown + 2
                i = i + 2
            else
                row:Show()
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", card, "TOPLEFT", padX, -iy)
                row:SetPoint("TOPRIGHT", card, "TOPRIGHT", -padX, -iy)
                local h = row:Measure(innerW)
                row._topY = iy
                row:SetHeight(h)
                if row.sep then row.sep:SetShown(not row.isNote) end
                iy = iy + h
                shown = shown + 1
                i = i + 1
            end
        else
            row:Hide()
            i = i + 1
        end
    end
    return iy, shown
end

LayoutPage = function(page)
    local filter = U.filter
    local w = page.child:GetWidth()
    local y = 0
    local shown = 0

    for _, card in ipairs(page.cards) do
        if not IsSecActive(card.sec) then
            card:Hide()
        else
            local all = Matches(card.search, filter)
            local anyMain, anyGeo = false, false

            for _, row in ipairs(card.mainRows) do
                if not IsRowApplicable(row.def) then
                    row.visible = false
                elseif filter == "" then
                    row.visible = true
                    if not row.isNote then anyMain = true end
                else
                    row.visible = all or Matches(row.search, filter)
                    if row.visible and not row.isNote then anyMain = true end
                end
            end
            for _, row in ipairs(card.geoRows) do
                if not IsRowApplicable(row.def) then
                    row.visible = false
                elseif filter == "" then
                    row.visible = true
                    anyGeo = true
                else
                    row.visible = all or Matches(row.search, filter)
                    if row.visible then
                        anyGeo = true
                        if not all then card.geoOpen = true end
                    end
                end
            end

            if anyMain or anyGeo then
                card:Show()
                card._topY = y
                card:ClearAllPoints()
                card:SetPoint("TOPLEFT", page.child, "TOPLEFT", 0, -y)
                card:SetPoint("TOPRIGHT", page.child, "TOPRIGHT", 0, -y)

                local iy
                if card.sec.heroBanner then
                    iy = 2
                else
                    local textW = w - G.cardPad * 2 - 20 - (card.reset and (card.reset:GetWidth() + 10) or 0)
                    card.title:SetWidth(textW)
                    card.desc:SetWidth(textW)
                    iy = G.cardPad + card.title:GetStringHeight() + 4
                    if (card.desc:GetText() or "") ~= "" then iy = iy + card.desc:GetStringHeight() end
                    iy = floor(iy + 14)
                end

                local padX = card.sec.heroBanner and 2 or 6
                local innerW = w - padX * 2
                local mainShown, geoShown
                iy, mainShown = PlaceRows(card, card.mainRows, padX, innerW, iy, true)
                shown = shown + mainShown

                if card.drawer then
                    local visGeo = 0
                    for _, gr in ipairs(card.geoRows) do if gr.visible then visGeo = visGeo + 1 end end
                    if visGeo > 0 then
                        card.drawer:Show()
                        iy = iy + 6
                        card.drawer:ClearAllPoints()
                        card.drawer:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -iy)
                        card.drawer:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -iy)
                        card.drawer.arrow:SetTexture(MEDIA .. (card.geoOpen and "MapUI\\ChevronDown" or "MapUI\\ChevronRight"))
                        local stateLbl = card.geoOpen and L("ui.geoDrawerOpen") or L("ui.geoDrawerClosed")
                        card.drawer.text:SetText(format("%s  |cff7a9eb0(%d · %s)|r", L("ui.geoDrawerTitle"), visGeo, stateLbl))
                        iy = iy + 36
                        iy, geoShown = PlaceRows(card, card.geoRows, padX, innerW, iy, card.geoOpen)
                        shown = shown + geoShown
                    else
                        card.drawer:Hide()
                        PlaceRows(card, card.geoRows, padX, innerW, iy, false)
                    end
                end

                local ch = iy + (card.sec.heroBanner and 2 or 8)
                card:SetHeight(ch)
                y = y + ch + G.cardGap
            else
                card:Hide()
            end
        end
    end

    page.child:SetHeight(max(1, y))
    page.shown = shown
end

--------------------------------------------------------------------------------
-- Páginas e Navegação em 2 Níveis (Domínios no topo + Módulos à esquerda)
--------------------------------------------------------------------------------
local function BuildPage(i)
    if U.pages[i] then return U.pages[i] end
    local def = U.PAGES[i]
    local page = { def = def, cards = {} }
    page.child = CreateFrame("Frame", nil, scroll)
    local sw = scroll:GetWidth() or 0
    if sw < 200 then sw = G.W - G.pad * 2 - G.navW - 18 - 16 end
    page.child:SetWidth(sw)
    page.child:Hide()
    for _, sec in ipairs(def.sections) do BuildCard(page, sec) end
    U.pages[i] = page
    LayoutPage(page)
    return page
end

local function PaintDomains()
    local curDom = U.currentDomain
    for _, db in ipairs(U.domainButtons) do
        local sel = (db.key == curDom) and (U.filter == "")
        db.icon:SetDesaturated(not sel)
        db.icon:SetAlpha(sel and 1 or 0.68)
        local t = sel and { 1, 0.96, 0.86 } or C.dim
        db.text:SetTextColor(t[1], t[2], t[3])
        if sel and domainFlare then
            domainFlare:Show()
            domainFlare:ClearAllPoints()
            domainFlare:SetPoint("BOTTOM", db, "BOTTOM", 0, -5)
        end
        if U.filter ~= "" then
            local hits = 0
            for _, idx in ipairs(db.indices) do
                hits = hits + (U.navButtons[idx] and U.navButtons[idx].count or 0)
            end
            db:SetAlpha(hits > 0 and 1 or 0.35)
            if hits > 0 then
                db.badge:SetText(hits)
                db.badge:Show()
            else
                db.badge:Hide()
            end
        else
            db:SetAlpha(1)
            db.badge:Hide()
        end
    end
    if U.filter ~= "" and domainFlare then domainFlare:Hide() end
end

local function LayoutSidebar()
    if not (navScroll and navChild) then return end
    local y = 4
    local searching = U.filter ~= ""
    for i, b in ipairs(U.navButtons) do
        local show = searching and ((b.count or 0) > 0) or (not searching and b.domain == U.currentDomain)
        if show then
            b:Show()
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", navChild, "TOPLEFT", 6, -y)
            b:SetPoint("TOPRIGHT", navChild, "TOPRIGHT", -6, -y)
            b.topY = y
            b.botY = y + G.modBtnH
            y = y + G.modBtnH + G.modGap
        else
            b:Hide()
        end
    end
    navChild:SetHeight(max(1, y + 6))
    navScroll:SetVerticalScroll(0)
end

local function PaintNav()
    for i, b in ipairs(U.navButtons) do
        local sel = (i == U.current)
        b.bg:SetTexture(U.ART .. (sel and "ModuleTabSel" or "ModuleTab"))
        b.icon:SetDesaturated(not sel)
        b.icon:SetAlpha(sel and 1 or 0.78)
        b.iconFrame:SetBackdropBorderColor(sel and C.cyan[1] or C.gold[1], sel and C.cyan[2] or C.gold[2], sel and C.cyan[3] or C.gold[3], sel and 0.9 or 0.40)
        local t = sel and { 1, 0.96, 0.86 } or C.cream
        b.text:SetTextColor(t[1], t[2], t[3])
        b.sub:SetTextColor(sel and C.cyan[1] or C.dim[1], sel and C.cyan[2] or C.dim[2], sel and C.cyan[3] or C.dim[3])
        b.sub:SetAlpha(sel and 0.92 or 0.85)
        if U.filter ~= "" and (b.count or 0) > 0 then
            b.badge:SetText(b.count)
            b.badge:Show()
        else
            b.badge:Hide()
        end
    end
    PaintDomains()
end

local function EnsureNavVisible(b)
    if not (b and b:IsShown() and navScroll and navChild) then return end
    local vh = navScroll:GetHeight() or 0
    local maxS = max(0, (navChild:GetHeight() or 0) - vh)
    if vh <= 0 or maxS <= 0 then return end
    local cur = navScroll:GetVerticalScroll() or 0
    if b.topY < cur then
        navScroll:SetVerticalScroll(max(0, b.topY - 4))
    elseif b.botY > cur + vh then
        navScroll:SetVerticalScroll(min(maxS, b.botY - vh + 4))
    end
end

function U.SelectPage(i)
    if not U.PAGES[i] then i = 1 end
    local old = U.current and U.pages[U.current]
    if old then old.child:Hide() end
    local page = BuildPage(i)
    U.current = i
    U.currentDomain = page.def.domain
    page.child:Show()
    scroll:SetScrollChild(page.child)
    local sw = scroll:GetWidth() or 0
    if sw >= 200 and abs(sw - page.child:GetWidth()) > 1 then page.child:SetWidth(sw) end
    LayoutPage(page)
    if pageGroup then
        pageGroup:SetText(Azaath.Upper and Azaath.Upper(L(page.def.domain)) or L(page.def.domain))
    end
    pageTitle:SetText(Azaath.Upper and Azaath.Upper(L("page." .. page.def.key)) or L("page." .. page.def.key))
    pageSub:SetText(L("page." .. page.def.key, 2) or "")
    for _, card in ipairs(page.cards) do
        for _, row in ipairs(card.rows) do row:Refresh() end
    end
    noResults:SetShown(U.filter ~= "" and (page.shown or 0) == 0)
    ScrollTo(0, true)
    if Azaath.db and Azaath.db.config then Azaath.db.config.page = page.def.key end
    LayoutSidebar()
    PaintNav()
    EnsureNavVisible(U.navButtons[i])
end

function U.SelectDomain(domKey)
    for _, db in ipairs(U.domainButtons) do
        if db.key == domKey and db.indices[1] then
            if U.filter ~= "" and searchBox then
                searchBox:SetText("")
                searchBox:ClearFocus()
            end
            U.SelectPage(db.indices[1])
            return
        end
    end
end

function U.RefreshVisible()
    local page = U.current and U.pages[U.current]
    if not (page and window and window:IsShown()) then return end
    LayoutPage(page)
    for _, card in ipairs(page.cards) do
        if card:IsShown() then
            if card.title then card.title:SetTextColor(C.accent[1], C.accent[2], C.accent[3]) end
            for _, row in ipairs(card.rows) do
                if row:IsShown() and row.Refresh then row:Refresh() end
            end
        end
    end
    UpdateThumb()
end

function U.RefreshAccent()
    if header and header.edit and header.edit.Paint then
        header.edit.Paint(header.edit:IsMouseOver())
    end
    if pendingBtn and pendingBtn.Paint then
        pendingBtn.Paint(pendingBtn:IsMouseOver())
    end
    for _, page in pairs(U.pages) do
        for _, card in ipairs(page.cards) do
            if card.title then card.title:SetTextColor(C.accent[1], C.accent[2], C.accent[3]) end
        end
    end
    U.RefreshVisible()
end

Azaath:RegisterAccent(function()
    if U.RefreshAccent then U.RefreshAccent() end
end)

function U.JumpToRow(pageIdx, card, row)
    if searchPopup then searchPopup:Hide() end
    if searchBox and (searchBox:GetText() or "") ~= "" then
        U.filter = ""
        searchBox._skipApply = true
        searchBox:SetText("")
        searchBox._skipApply = false
        searchBox:ClearFocus()
        if searchBox.placeholder then searchBox.placeholder:Show() end
        if searchBox.clearBtn then searchBox.clearBtn:Hide() end
        for i = 1, #U.PAGES do
            if U.navButtons[i] then U.navButtons[i].count = nil end
        end
    end
    U.SelectPage(pageIdx)
    local page = U.pages[pageIdx]
    if page and card then
        if row and row.def and row.def.geo and not card.geoOpen then
            card.geoOpen = true
        end
        LayoutPage(page)
        UpdateThumb()
        local targetY = max(0, (card._topY or 0) + (row and row._topY or 0) - 48)
        ScrollTo(targetY)
        if row and row.FlashHighlight then
            row:FlashHighlight()
        end
    end
end

function U.OpenSection(pageKey, secKey)
    U.Open()
    local idx
    for i, p in ipairs(U.PAGES) do
        if p.key == pageKey then idx = i; break end
    end
    if not idx then return end
    U.SelectPage(idx)
    local page = U.pages[idx]
    if page and secKey then
        for _, card in ipairs(page.cards) do
            if card.sec and card.sec.key == secKey and card:IsShown() then
                ScrollTo(max(0, (card._topY or 0) - 12))
                for _, row in ipairs(card.rows) do
                    if row:IsShown() and not row.isNote and row.FlashHighlight then
                        row:FlashHighlight()
                        break
                    end
                end
                break
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Busca (filtro + popover com salto direto para a linha)
--------------------------------------------------------------------------------
local SEARCH_MAX_HITS = 10
local searchHits = {}

local function BuildSearchPopup()
    if searchPopup or not window then return end
    local pop = CreateFrame("Frame", nil, window)
    pop:SetWidth(420)
    pop:SetPoint("TOPRIGHT", searchBox, "BOTTOMRIGHT", 0, -6)
    pop:SetFrameStrata("FULLSCREEN_DIALOG")
    pop:SetFrameLevel(window:GetFrameLevel() + 45)
    pop:EnableMouse(true)
    U.ApplyHairline(pop, C.bg, 0.98, C.accent, 0.72)
    pop:Hide()
    pop.items = {}

    for i = 1, SEARCH_MAX_HITS do
        local b = CreateFrame("Button", nil, pop)
        b:SetHeight(40)
        b:SetPoint("TOPLEFT", pop, "TOPLEFT", 6, -6 - (i - 1) * 42)
        b:SetPoint("TOPRIGHT", pop, "TOPRIGHT", -6, -6 - (i - 1) * 42)

        b.hl = U.Tex(b, "BACKGROUND")
        b.hl:SetAllPoints()
        Azaath.Gradient(b.hl, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.14, C.accent[1], C.accent[2], C.accent[3], 0.02)
        b.hl:Hide()

        b.title = U.Text(b, 12, C.cream, Azaath.media.fontBold)
        b.title:SetWordWrap(false)
        b.title:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -5)
        b.title:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -5)

        b.path = U.Text(b, 10, C.dim)
        b.path:SetWordWrap(false)
        b.path:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -2)
        b.path:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -22)

        b:SetScript("OnEnter", function(self)
            Azaath.Gradient(self.hl, "HORIZONTAL", C.accent[1], C.accent[2], C.accent[3], 0.14, C.accent[1], C.accent[2], C.accent[3], 0.02)
            self.hl:Show()
        end)
        b:SetScript("OnLeave", function(self) self.hl:Hide() end)
        b:SetScript("OnClick", function(self)
            local h = self.hit
            if not h then return end
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            U.JumpToRow(h.pageIdx, h.card, h.row)
        end)
        pop.items[i] = b
    end

    pop.empty = U.Text(pop, 12, C.dim, Azaath.media.fontItalic or Azaath.media.font)
    pop.empty:SetPoint("CENTER", pop, "CENTER", 0, 0)
    pop.empty:SetJustifyH("CENTER")
    pop.empty:Hide()

    searchPopup = pop
end

local function UpdateSearchPopup()
    if not searchBox then return end
    BuildSearchPopup()
    if not searchPopup then return end
    local f = U.filter
    if not f or f == "" or not searchBox:HasFocus() then
        searchPopup:Hide()
        return
    end
    wipe(searchHits)
    local unavail = {}
    for i = 1, #U.PAGES do
        local page = BuildPage(i)
        if page then
            local pTitle = L("page." .. page.def.key) or ""
            for _, card in ipairs(page.cards) do
                local secOk = IsSecActive(card.sec)
                local sTitle = L(card.sec.key) or ""
                local secMatch = Matches(card.search, f)
                for _, row in ipairs(card.rows) do
                    if not row.isNote and (secMatch or Matches(row.search, f)) then
                        local ok = secOk and IsRowApplicable(row.def)
                        local entry = {
                            pageIdx = i,
                            card = card,
                            row = row,
                            pageTitle = pTitle,
                            secTitle = sTitle,
                            label = L(row.def.key or row.def.path) or "",
                            available = ok,
                        }
                        if ok then
                            searchHits[#searchHits + 1] = entry
                        elseif #unavail < SEARCH_MAX_HITS then
                            unavail[#unavail + 1] = entry
                        end
                    end
                end
            end
        end
    end
    for _, u in ipairs(unavail) do
        if #searchHits >= SEARCH_MAX_HITS then break end
        searchHits[#searchHits + 1] = u
    end

    searchPopup:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 0.72)
    local shownCount = min(SEARCH_MAX_HITS, #searchHits)
    if shownCount == 0 then
        for _, b in ipairs(searchPopup.items) do b:Hide() end
        searchPopup.empty:SetText(format(L("ui.noResults"), searchBox:GetText() or ""))
        searchPopup.empty:Show()
        searchPopup:SetHeight(56)
        searchPopup:Show()
        return
    end

    searchPopup.empty:Hide()
    for i = 1, SEARCH_MAX_HITS do
        local b = searchPopup.items[i]
        local h = searchHits[i]
        if h and i <= shownCount then
            b.hit = h
            b.title:SetText(h.label)
            b.title:SetTextColor(h.available and C.cream[1] or C.dim[1], h.available and C.cream[2] or C.dim[2], h.available and C.cream[3] or C.dim[3])
            local suffix = h.available and "" or ("  |cffc95240(" .. L("ui.searchUnavailable") .. ")|r")
            b.path:SetText(format("%s  >  %s%s", h.pageTitle, h.secTitle, suffix))
            b:SetAlpha(h.available and 1 or 0.65)
            b:Show()
        else
            b.hit = nil
            b:Hide()
        end
    end
    searchPopup:SetHeight(10 + shownCount * 42)
    searchPopup:Show()
end

local function ApplySearch(text)
    U.filter = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local firstHit
    for i = 1, #U.PAGES do
        local page = (U.filter ~= "") and BuildPage(i) or U.pages[i]
        if page then
            LayoutPage(page)
            U.navButtons[i].count = (U.filter ~= "") and CountMatches(page, U.filter) or nil
            if not firstHit and (U.navButtons[i].count or 0) > 0 then firstHit = i end
        end
    end
    local cur = U.navButtons[U.current]
    if U.filter ~= "" and firstHit and (cur.count or 0) == 0 then
        U.SelectPage(firstHit)
    else
        local page = U.pages[U.current]
        noResults:SetText(format(L("ui.noResults"), text or ""))
        noResults:SetShown(U.filter ~= "" and (page.shown or 0) == 0)
        ScrollTo(0, true)
        LayoutSidebar()
        PaintNav()
    end
    noResults:SetText(format(L("ui.noResults"), text or ""))
    UpdateSearchPopup()
end

--------------------------------------------------------------------------------
-- Idioma
--------------------------------------------------------------------------------
local function PaintLang()
    local code = U.LangCode()
    for lang, b in pairs(langButtons) do
        local on = (lang == code)
        b:SetBackdropColor(on and C.cyan[1] * 0.24 or 0, on and C.cyan[2] * 0.24 or 0, on and C.cyan[3] * 0.28 or 0, on and 1 or 0.4)
        b:SetBackdropBorderColor(on and C.cyan[1] or C.gold[1], on and C.cyan[2] or C.gold[2], on and C.cyan[3] or C.gold[3], on and 0.9 or 0.25)
        local t = on and C.cyan or C.dim
        b.text:SetTextColor(t[1], t[2], t[3])
    end
end

function U.Relocalize()
    if Azaath.RelocalizeAll then Azaath.RelocalizeAll() end
    if not window then return end
    header.title:SetText(Azaath.Upper and Azaath.Upper(L("ui.title")) or L("ui.title"))
    header.sub:SetText(L("ui.subtitle") .. "   |cff5c7388·|r   v" .. tostring(Azaath.version))
    header.edit.text:SetText(L("ui.editMode"))
    local tip = U.STR[U.LangCode()]["ui.editModeTip"]
    header.edit.tipTitle, header.edit.tipBody = tip[1], tip[2]
    if header.setup then
        header.setup.text:SetText(L("ui.wizardBtn"))
        header.setup:SetWidth(max(110, header.setup.text:GetStringWidth() + 40))
        local stip = U.STR[U.LangCode()]["ui.wizardTip"]
        header.setup.tipTitle, header.setup.tipBody = stip[1], stip[2]
    end
    header.close.tipTitle = L("ui.close")
    local lt = U.STR[U.LangCode()]["ui.langTip"]
    for _, b in pairs(langButtons) do b.tipTitle, b.tipBody = lt[1], lt[2] end
    searchBox.placeholder:SetText(L("ui.search"))
    footerLegend:SetText(U.RELOAD_ICON .. "  " .. L("ui.legendReload") .. "     |cff5c7388·|r     " .. L("ui.legendHelp"))
    pendingText:SetText(L("ui.pending"))
    pendingBtn.text:SetText(L("ui.reloadNow"))
    for _, db in ipairs(U.domainButtons) do
        db.text:SetText(Azaath.Upper and Azaath.Upper(L(db.key)) or L(db.key))
        db:SetWidth(max(136, db.text:GetStringWidth() + 44))
    end
    for i, b in ipairs(U.navButtons) do
        local k = U.PAGES[i].key
        b.text:SetText(L("page." .. k))
        b.sub:SetText(L("page." .. k, 3) or L("page." .. k, 2) or "")
    end
    for _, page in pairs(U.pages) do
        for _, card in ipairs(page.cards) do card:Localize() end
        LayoutPage(page)
    end
    PaintLang()
    if U.stub and U.stub.Localize then U.stub:Localize() end
    if U.current then
        local keep = scroll:GetVerticalScroll()
        U.SelectPage(U.current)
        ScrollTo(keep, true)
    end
    if U.filter ~= "" then ApplySearch(searchBox:GetText()) end
end

function U.ApplyWindowScale()
    if not (window and Azaath.db and Azaath.db.config) then return end
    local want = Azaath.db.config.scale or 1
    local pw, ph = UIParent:GetWidth() or G.W, UIParent:GetHeight() or G.H
    local fit = min((pw - 40) / G.W, (ph - 60) / G.H)
    window:SetScale(max(0.5, min(want, fit)))
    if Azaath.ClampToScreen then Azaath.ClampToScreen(window) end
end

--------------------------------------------------------------------------------
-- Construção da janela
--------------------------------------------------------------------------------
local function BuildHeader()
    local hGlow = window:CreateTexture(nil, "BACKGROUND", nil, 2)
    hGlow:SetTexture(U.ART .. "HeaderGlow")
    hGlow:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -1)
    hGlow:SetPoint("TOPRIGHT", window, "TOPRIGHT", -1, -1)
    hGlow:SetHeight(G.headerH)

    local h = CreateFrame("Frame", nil, window)
    h:SetPoint("TOPLEFT", window, "TOPLEFT", G.pad, -12)
    h:SetPoint("TOPRIGHT", window, "TOPRIGHT", -G.pad, -12)
    h:SetHeight(G.topBarH)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() window:StartMoving() end)
    h:SetScript("OnDragStop", function() window:StopMovingOrSizing() end)

    local halo = U.Tex(h, "BACKGROUND", MEDIA .. "Glow", C.cyan[1], C.cyan[2], C.cyan[3], 0.34)
    halo:SetSize(84, 84)
    halo:SetBlendMode("ADD")
    halo:SetPoint("LEFT", h, "LEFT", -16, 0)

    local ring = U.Tex(h, "ARTWORK", U.ART .. "EmblemRing", C.cyan[1], C.cyan[2], C.cyan[3], 0.55)
    ring:SetSize(54, 54)
    ring:SetPoint("LEFT", h, "LEFT", 1, 0)
    U.Spin(ring, 38)

    local gem = U.Tex(h, "ARTWORK", U.ART .. "Emblem")
    gem:SetSize(42, 42)
    gem:SetPoint("CENTER", ring, "CENTER", 0, 0)

    header.title = U.Text(h, 21, C.gold, Azaath.media.fontTitleB)
    header.title:SetWordWrap(false)
    header.title:SetPoint("TOPLEFT", ring, "TOPRIGHT", 12, -4)
    header.sub = U.Text(h, 12, C.dim, Azaath.media.fontItalic or Azaath.media.font)
    header.sub:SetWordWrap(false)
    header.sub:SetPoint("TOPLEFT", header.title, "BOTTOMLEFT", 1, -3)

    header.close = U.IconButton(h, 30, MEDIA .. "MapUI\\Close", function() window:Hide() end)
    header.close:SetPoint("RIGHT", h, "RIGHT", 4, 0)

    header.edit = U.Button(h, "", 160, function()
        Azaath:GetModule("Config"):ToggleEditMode(true)
    end, "primary", MEDIA .. "MapUI\\Layers")
    header.edit:SetHeight(30)
    header.edit:SetPoint("RIGHT", header.close, "LEFT", -10, 0)

    header.setup = U.Button(h, "", 118, function()
        if U.OpenTutorial then U.OpenTutorial() elseif U.OpenSetup then U.OpenSetup() end
    end, nil, MEDIA .. "MapUI\\Book")
    header.setup:SetHeight(28)
    header.setup:SetPoint("RIGHT", header.edit, "LEFT", -8, 0)

    local prev
    for _, lang in ipairs({ "enUS", "ptBR" }) do
        local b = U.Button(h, L("ui.langShort." .. lang), 36, function()
            Azaath.db.config.lang = lang
            U.Relocalize()
        end)
        b:SetHeight(26)
        b:SetScript("OnLeave", function() PaintLang(); U.HideTip() end)
        b:HookScript("OnEnter", function() end)
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0)
        else b:SetPoint("RIGHT", header.setup, "LEFT", -12, 0) end
        langButtons[lang] = b
        prev = b
    end

    -- Busca global integrada no cabeçalho
    searchBox = CreateFrame("EditBox", nil, h)
    searchBox:SetSize(224, 28)
    searchBox:SetPoint("RIGHT", prev, "LEFT", -14, 0)
    searchBox:SetAutoFocus(false)
    searchBox:SetFont(Azaath.media.font, 12, "")
    searchBox:SetTextInsets(28, 24, 0, 0)
    searchBox:SetTextColor(C.cream[1], C.cream[2], C.cream[3])
    U.Box(searchBox, C.bg, 0.95, C.gold, 0.30)
    local sIcon = U.Tex(searchBox, "ARTWORK", MEDIA .. "MapUI\\Search", C.cyan[1], C.cyan[2], C.cyan[3], 0.85)
    sIcon:SetSize(14, 14)
    sIcon:SetPoint("LEFT", searchBox, "LEFT", 9, 0)
    searchBox.placeholder = U.Text(searchBox, 12, C.off)
    searchBox.placeholder:SetPoint("LEFT", searchBox, "LEFT", 28, 0)
    local clear = U.IconButton(searchBox, 20, MEDIA .. "MapUI\\Close", function()
        searchBox:SetText("")
        searchBox:ClearFocus()
        if searchPopup then searchPopup:Hide() end
    end)
    clear:SetPoint("RIGHT", searchBox, "RIGHT", -4, 0)
    clear:Hide()
    searchBox.clearBtn = clear
    searchBox:SetScript("OnTextChanged", function(self)
        local t = self:GetText() or ""
        self.placeholder:SetShown(t == "")
        clear:SetShown(t ~= "")
        if self._skipApply then return end
        ApplySearch(t)
    end)
    searchBox:SetScript("OnEditFocusGained", function(self)
        self:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.85)
        UpdateSearchPopup()
    end)
    searchBox:SetScript("OnEditFocusLost", function(self)
        self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.30)
        if C_Timer and C_Timer.After then
            C_Timer.After(0.12, function()
                if searchPopup and not self:HasFocus() and not searchPopup:IsMouseOver() then
                    searchPopup:Hide()
                end
            end)
        end
    end)
    searchBox:SetScript("OnEscapePressed", function(self)
        if searchPopup then searchPopup:Hide() end
        if (self:GetText() or "") ~= "" then self:SetText("") end
        self:ClearFocus()
    end)
    searchBox:SetScript("OnEnterPressed", function(self)
        local first = searchHits[1]
        if first and first.available then
            U.JumpToRow(first.pageIdx, first.card, first.row)
            return
        end
        if searchPopup then searchPopup:Hide() end
        self:ClearFocus()
    end)

    -- Barra horizontal dos 5 Macro-Domínios (estilo Santuário)
    local domBar = CreateFrame("Frame", nil, window)
    domBar:SetHeight(G.domBarH)
    domBar:SetPoint("TOPLEFT", window, "TOPLEFT", G.pad, -G.topBarH - 12)
    domBar:SetPoint("TOPRIGHT", window, "TOPRIGHT", -G.pad, -G.topBarH - 12)

    local horizon = U.Tex(domBar, "BORDER")
    horizon:SetHeight(1)
    horizon:SetPoint("BOTTOMLEFT", domBar, "BOTTOMLEFT", 0, 2)
    horizon:SetPoint("BOTTOMRIGHT", domBar, "BOTTOMRIGHT", 0, 2)
    Azaath.Gradient(horizon, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], 0.12, C.cyan[1], C.cyan[2], C.cyan[3], 0.45)

    domainFlare = domBar:CreateTexture(nil, "ARTWORK")
    domainFlare:SetTexture(U.ART .. "TopDomainFlare")
    domainFlare:SetSize(220, 36)
    domainFlare:SetBlendMode("ADD")
    domainFlare:Hide()

    local domMap = {}
    for i, def in ipairs(U.PAGES) do
        local dk = def.domain
        if not domMap[dk] then
            domMap[dk] = { key = dk, icon = def.icon, indices = {} }
            U.domainButtons[#U.domainButtons + 1] = domMap[dk]
        end
        domMap[dk].indices[#domMap[dk].indices + 1] = i
    end

    local nDom = #U.domainButtons
    local slotW = floor((G.W - G.pad * 2) / max(1, nDom))
    for i, dinfo in ipairs(U.domainButtons) do
        local db = CreateFrame("Button", nil, domBar)
        db:SetHeight(G.domBarH - 4)
        db:SetWidth(slotW - 6)
        db:SetPoint("LEFT", domBar, "LEFT", (i - 1) * slotW + 3, 2)
        db.key = dinfo.key
        db.indices = dinfo.indices

        db.hov = U.Tex(db, "BACKGROUND")
        db.hov:SetAllPoints()
        Azaath.Gradient(db.hov, "VERTICAL", C.cyan[1], C.cyan[2], C.cyan[3], 0.12, C.cyan[1], C.cyan[2], C.cyan[3], 0)
        db.hov:Hide()

        local ib = CreateFrame("Frame", nil, db)
        ib:SetSize(20, 20)
        ib:SetPoint("LEFT", db, "LEFT", 16, 0)
        U.Box(ib, C.bg, 1, C.gold, 0.4)
        db.icon = U.Tex(ib, "ARTWORK", dinfo.icon)
        db.icon:SetPoint("TOPLEFT", 1, -1)
        db.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        db.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        db.text = U.Text(db, 12, C.dim, Azaath.media.fontTitleB)
        db.text:SetWordWrap(false)
        db.text:SetPoint("LEFT", ib, "RIGHT", 8, 0)

        db.badge = U.Text(db, 10, C.cyan, Azaath.media.fontBold)
        db.badge:SetPoint("LEFT", db.text, "RIGHT", 6, 0)
        db.badge:Hide()

        db:SetScript("OnClick", function()
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            U.SelectDomain(db.key)
        end)
        db:SetScript("OnEnter", function(self)
            self.hov:Show()
            if U.currentDomain ~= self.key then
                self.text:SetTextColor(C.cream[1], C.cream[2], C.cream[3])
            end
            U.Tooltip(self, L(self.key), L(self.key, 2))
        end)
        db:SetScript("OnLeave", function(self)
            self.hov:Hide()
            PaintDomains()
            U.HideTip()
        end)
        U.domainButtons[i] = db
    end
end

local function BuildNav()
    nav = CreateFrame("Frame", nil, window)
    nav:SetWidth(G.navW)
    nav:SetPoint("TOPLEFT", window, "TOPLEFT", G.pad, -G.headerH - 4)
    nav:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", G.pad, G.footerH)
    U.Box(nav, C.panel, 0.56, C.gold, 0.16)
    U.CardCorners(nav, 0.65)

    navScroll = CreateFrame("ScrollFrame", nil, nav)
    navScroll:SetPoint("TOPLEFT", nav, "TOPLEFT", 2, -6)
    navScroll:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", -2, 6)
    navScroll:EnableMouseWheel(true)
    navChild = CreateFrame("Frame", nil, navScroll)
    navChild:SetWidth(G.navW - 4)
    navScroll:SetScrollChild(navChild)
    navScroll:SetScript("OnMouseWheel", function(self, delta)
        local vh = self:GetHeight() or 0
        local maxS = max(0, (navChild:GetHeight() or 0) - vh)
        local cur = self:GetVerticalScroll() or 0
        self:SetVerticalScroll(min(maxS, max(0, cur - delta * 46)))
    end)

    for i, def in ipairs(U.PAGES) do
        local b = CreateFrame("Button", nil, navChild)
        b:SetHeight(G.modBtnH)
        b.domain = def.domain

        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetTexture(U.ART .. "ModuleTab")
        b.bg:SetAllPoints()

        b.hov = U.Tex(b, "BACKGROUND", nil, C.cyan[1], C.cyan[2], C.cyan[3], 0.08)
        b.hov:SetAllPoints()
        b.hov:Hide()

        local frame = CreateFrame("Frame", nil, b)
        frame:SetSize(32, 32)
        frame:SetPoint("LEFT", b, "LEFT", 12, 0)
        U.Box(frame, C.bg, 1, C.gold, 0.45)
        b.iconFrame = frame
        b.icon = U.Tex(frame, "ARTWORK", def.icon)
        b.icon:SetPoint("TOPLEFT", 1, -1)
        b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

        b.badge = U.Text(b, 10, C.cyan, Azaath.media.fontBold)
        b.badge:SetPoint("TOPRIGHT", b, "TOPRIGHT", -10, -8)
        b.badge:Hide()

        b.text = U.Text(b, 12.5, C.cream, Azaath.media.fontTitleB)
        b.text:SetWordWrap(false)
        b.text:SetPoint("TOPLEFT", frame, "TOPRIGHT", 10, -1)
        b.text:SetPoint("RIGHT", b, "RIGHT", -24, 0)

        b.sub = U.Text(b, 10.5, C.dim)
        b.sub:SetWordWrap(false)
        b.sub:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -3)
        b.sub:SetPoint("RIGHT", b, "RIGHT", -10, 0)

        b:SetScript("OnClick", function()
            if U.current == i then return end
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            U.SelectPage(i)
        end)
        b:SetScript("OnEnter", function(self)
            if U.current ~= i then self.hov:Show() end
            U.Tooltip(self, L("page." .. def.key), L("page." .. def.key, 2))
        end)
        b:SetScript("OnLeave", function(self) self.hov:Hide(); U.HideTip() end)
        U.navButtons[i] = b
    end
end

local function BuildContent()
    content = CreateFrame("Frame", nil, window)
    content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 18, 0)
    content:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -G.pad, G.footerH)

    pageGroup = U.Text(content, 10, C.cyan, Azaath.media.fontBold)
    pageGroup:SetWordWrap(false)
    pageGroup:SetPoint("TOPLEFT", content, "TOPLEFT", 2, 0)
    pageGroup:SetAlpha(0.85)

    pageTitle = U.Text(content, 19, C.cream, Azaath.media.fontTitleB)
    pageTitle:SetWordWrap(false)
    pageTitle:SetPoint("TOPLEFT", pageGroup, "BOTTOMLEFT", 0, -2)
    pageSub = U.Text(content, 12, C.dim)
    pageSub:SetWordWrap(false)
    pageSub:SetPoint("TOPLEFT", pageTitle, "BOTTOMLEFT", 0, -3)
    pageSub:SetPoint("RIGHT", content, "RIGHT", -10, 0)

    local line = U.Tex(content, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -G.pageHeadH + 4)
    line:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -G.pageHeadH + 4)
    Azaath.Gradient(line, "HORIZONTAL", C.cyan[1], C.cyan[2], C.cyan[3], 0.50, C.gold[1], C.gold[2], C.gold[3], 0)

    scroll = CreateFrame("ScrollFrame", nil, content)
    scroll:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -G.pageHeadH)
    scroll:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -16, 6)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        ScrollTo((scroll.target or scroll:GetVerticalScroll()) - delta * G.wheelStep)
    end)
    scroll:SetScript("OnSizeChanged", function(self, w)
        if not w or w < 200 then return end
        for _, page in pairs(U.pages) do
            page.child:SetWidth(w)
            LayoutPage(page)
        end
        UpdateThumb()
    end)

    local fadeTop = U.Tex(content, "OVERLAY")
    fadeTop:SetHeight(10)
    fadeTop:SetPoint("TOPLEFT", scroll, "TOPLEFT")
    fadeTop:SetPoint("TOPRIGHT", scroll, "TOPRIGHT")
    Azaath.Gradient(fadeTop, "VERTICAL", C.bg[1], C.bg[2], C.bg[3], 0, C.bg[1], C.bg[2], C.bg[3], 0.85)
    local fadeBot = U.Tex(content, "OVERLAY")
    fadeBot:SetHeight(14)
    fadeBot:SetPoint("BOTTOMLEFT", scroll, "BOTTOMLEFT")
    fadeBot:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT")
    Azaath.Gradient(fadeBot, "VERTICAL", C.bg[1], C.bg[2], C.bg[3], 0.9, C.bg[1], C.bg[2], C.bg[3], 0)

    scrollTrack = CreateFrame("Button", nil, content)
    scrollTrack:SetWidth(6)
    scrollTrack:SetPoint("TOPRIGHT", content, "TOPRIGHT", -2, -G.pageHeadH)
    scrollTrack:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -2, 6)
    U.Box(scrollTrack, C.bg, 1, C.gold, 0.14)
    scrollTrack:SetScript("OnClick", function(self)
        local _, cy = GetCursorPosition()
        cy = cy / self:GetEffectiveScale()
        local frac = (self:GetTop() - cy) / self:GetHeight()
        ScrollTo(frac * MaxScroll())
    end)

    scrollThumb = CreateFrame("Button", nil, scrollTrack)
    scrollThumb:SetWidth(6)
    scrollThumb.tex = U.Tex(scrollThumb, "ARTWORK", nil, C.cyan[1], C.cyan[2], C.cyan[3], 0.72)
    scrollThumb.tex:SetAllPoints()
    scrollThumb:SetScript("OnEnter", function(self) self.tex:SetVertexColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    scrollThumb:SetScript("OnLeave", function(self)
        if not self.drag then self.tex:SetVertexColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.72) end
    end)
    scrollThumb:SetScript("OnMouseDown", function(self)
        local _, cy = GetCursorPosition()
        self.drag = { y = cy / self:GetEffectiveScale(), s = scroll:GetVerticalScroll() }
        self:SetScript("OnUpdate", function(me)
            local _, y = GetCursorPosition()
            y = y / me:GetEffectiveScale()
            local free = scrollTrack:GetHeight() - me:GetHeight()
            if free > 0 then ScrollTo(me.drag.s + (me.drag.y - y) / free * MaxScroll(), true) end
        end)
    end)
    scrollThumb:SetScript("OnMouseUp", function(self)
        self.drag = nil
        self:SetScript("OnUpdate", nil)
        if not self:IsMouseOver() then self.tex:SetVertexColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.72) end
    end)

    noResults = U.Text(content, 13, C.dim, Azaath.media.fontItalic or Azaath.media.font)
    noResults:SetJustifyH("CENTER")
    noResults:SetPoint("TOP", scroll, "TOP", 0, -60)
    noResults:SetWidth(500)
    noResults:Hide()
end

local function BuildFooter()
    local f = CreateFrame("Frame", nil, window)
    f:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", G.pad, 8)
    f:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -G.pad, 8)
    f:SetHeight(G.footerH - 12)
    local line = CreateFrame("Frame", nil, f)
    line:SetHeight(10)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 6)
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 6)
    local l = U.Tex(line, "ARTWORK")
    l:SetHeight(1)
    l:SetPoint("LEFT")
    l:SetPoint("RIGHT")
    Azaath.Gradient(l, "HORIZONTAL", C.gold[1], C.gold[2], C.gold[3], 0.08, C.cyan[1], C.cyan[2], C.cyan[3], 0.32)

    footerLegend = U.Text(f, 11, C.dim)
    footerLegend:SetWordWrap(false)
    footerLegend:SetPoint("LEFT", f, "LEFT", 4, -2)

    pendingBtn = U.Button(f, "", 160, function() ReloadUI() end, "primary")
    pendingBtn:SetPoint("RIGHT", f, "RIGHT", 0, -2)
    pendingText = U.Text(f, 12, C.reload, Azaath.media.fontBold)
    pendingText:SetWordWrap(false)
    pendingText:SetPoint("RIGHT", pendingBtn, "LEFT", -12, 0)
    if not U.pendingReload then pendingBtn:Hide(); pendingText:Hide() end
end

local function BuildWindow()
    window = CreateFrame("Frame", "AzaathUIConfig", UIParent)
    U.window = window
    window:SetSize(G.W, G.H)
    window:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    U.Box(window, C.bg, 0.98, C.gold, 0.55)
    window:Hide()
    tinsert(UISpecialFrames, "AzaathUIConfig")

    local inner = CreateFrame("Frame", nil, window)
    inner:SetPoint("TOPLEFT", 5, -5)
    inner:SetPoint("BOTTOMRIGHT", -5, 5)
    Azaath.SetBackdrop(inner, { edgeFile = Azaath.media.blank, edgeSize = 1 })
    inner:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.16)
    U.Chrome(window, 114)

    BuildHeader()
    BuildNav()
    BuildContent()
    BuildFooter()

    window:SetScript("OnShow", function()
        Azaath.PlaySound("igCharacterInfoOpen")
        U.ApplyWindowScale()
        PaintLang()
        U.RefreshVisible()
    end)
    window:SetScript("OnHide", function()
        Azaath.PlaySound("igCharacterInfoClose")
        if searchBox:HasFocus() then searchBox:ClearFocus() end
        if searchPopup then searchPopup:Hide() end
        U.HideTip()
    end)
    Azaath.SafeRegister(window, "UPDATE_BINDINGS")
    window:SetScript("OnEvent", function(self, event)
        if event == "UPDATE_BINDINGS" and self:IsShown() then
            U.RefreshVisible()
        end
    end)

    U.Relocalize()
    local saved = Azaath.db and Azaath.db.config and Azaath.db.config.page
    local start = 1
    for i, p in ipairs(U.PAGES) do if p.key == saved then start = i end end
    U.SelectPage(start)
end

--------------------------------------------------------------------------------
-- API
--------------------------------------------------------------------------------
function U.Open()
    if not window then BuildWindow() end
    window:Show()
    if U.current then U.SelectPage(U.current) end
end

function U.Toggle()
    if window and window:IsShown() then window:Hide() else U.Open() end
end

function U.IsShown() return window and window:IsShown() end
function U.Hide() if window then window:Hide() end end

--------------------------------------------------------------------------------
-- Atalho nas Opções da Blizzard (Esc > Opções > AddOns)
--------------------------------------------------------------------------------
function U.CreateOptionsStub()
    local hasSettings = Settings and Settings.RegisterCanvasLayoutCategory
    if not (hasSettings or InterfaceOptions_AddCategory) or U.stub then return end
    local stub = CreateFrame("Frame", "AzaathUIOptionsStub", UIParent)
    U.stub = stub
    stub.name = "AzaathUI"
    stub:Hide()

    local title = U.Text(stub, 20, C.gold, Azaath.media.fontTitleB)
    title:SetPoint("TOPLEFT", stub, "TOPLEFT", 16, -16)
    title:SetText("AZAATHUI")
    local info = U.Text(stub, 13, C.cream)
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)

    local function Leave()
        Azaath.HidePanel(_G.SettingsPanel)
        Azaath.HidePanel(_G.InterfaceOptionsFrame)
        Azaath.HidePanel(_G.GameMenuFrame)
    end
    local open = U.Button(stub, "", 200, function() Leave(); U.Open() end, "primary")
    open:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -14)
    local edit = U.Button(stub, "", 200, function() Leave(); Azaath:GetModule("Config"):ToggleEditMode(true) end)
    edit:SetPoint("LEFT", open, "RIGHT", 10, 0)

    function stub:Localize()
        info:SetText(L("ui.stubInfo"))
        open.text:SetText(L("ui.stubOpen"))
        edit.text:SetText(L("ui.stubEdit"))
    end
    stub:Localize()

    if hasSettings then
        local category = Settings.RegisterCanvasLayoutCategory(stub, stub.name)
        Settings.RegisterAddOnCategory(category)
    else
        InterfaceOptions_AddCategory(stub)
    end
end
