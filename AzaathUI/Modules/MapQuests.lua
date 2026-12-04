--[[----------------------------------------------------------------------------
    AzaathUI - Modules/MapQuests.lua
    Aba "Missões ativas" do mapa-múndi (todas as skins):
      * Lista compacta em ScrollFrame real (UIPanelScrollFrameTemplate no Blizzard)
      * Cabeçalhos por zona recolhíveis + busca rápida + contador Missões: X/Y
      * Cada linha traz ícone (? / ... / !), [Nível] Título, resumo do objetivo,
        e botões diretos à direita: [▶] focar no mapa e [✓] acompanhar no rastreador
      * Detalhes da missão:
          - Na skin Blizzard: réplica fiel do Registro de Missões original
            (botão Voltar, pergaminho QuestBG/QuestLog-Parchment, tinta sépia,
             títulos MORPHEUS/QuestTitleFont, seção escura RECOMPENSAS com
             cartões em 2 colunas, selo EXP e barra inferior Abandonar /
             Compartilhar / Rastrear com UIPanelButtonTemplate)
          - Nas skins Azaath e Elegancy: visual escuro coordenado com o mapa
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("MapQuests")

local TEX   = Azaath.media.path .. "MapFrame\\"
local UITEX = Azaath.media.path .. "MapUI\\"
local min, max, floor = math.min, math.max, math.floor
local ipairs, pairs, type, pcall = ipairs, pairs, type, pcall
local format = string.format

local PANEL_W, DETAIL_W = 300, 380

local PALETTES = {
    azaath = {
        accent    = { 0.37, 0.89, 0.90 },
        gold      = { 0.85, 0.71, 0.42 },
        cream     = { 0.95, 0.92, 0.82 },
        muted     = { 0.62, 0.66, 0.68 },
        ready     = { 0.37, 0.89, 0.90 },
        headBg1   = { 0.07, 0.20, 0.23, 0.88 },
        headBg2   = { 0.05, 0.10, 0.12, 0.35 },
        headEdge  = { 0.37, 0.89, 0.90, 0.65 },
        rowBg     = { 0.075, 0.105, 0.125, 0.92 },
        rowHov    = { 0.11, 0.16, 0.19, 0.96 },
        rowSel    = { 0.09, 0.19, 0.22, 0.98 },
        rowBorder = { 0.26, 0.36, 0.38, 0.75 },
        selBorder = { 0.37, 0.89, 0.90, 1.00 },
        barFill1  = { 0.09, 0.50, 0.58, 1.00 },
        barFill2  = { 0.55, 0.95, 1.00, 1.00 },
        boxBg     = { 0.04, 0.06, 0.075, 0.94 },
        boxBorder = { 0.27, 0.40, 0.43, 0.90 },
        showBar   = true,
    },
    elegancy = {
        accent    = { 0.90, 0.78, 0.45 },
        gold      = { 0.96, 0.96, 0.98 },
        cream     = { 0.94, 0.94, 0.96 },
        muted     = { 0.62, 0.62, 0.68 },
        ready     = { 0.35, 0.90, 0.55 },
        headBg1   = { 0.11, 0.11, 0.135, 0.96 },
        headBg2   = { 0.08, 0.08, 0.10, 0.90 },
        headEdge  = { 0.22, 0.22, 0.26, 0.95 },
        rowBg     = { 0.075, 0.075, 0.095, 0.95 },
        rowHov    = { 0.12, 0.12, 0.15, 0.98 },
        rowSel    = { 0.14, 0.14, 0.18, 1.00 },
        rowBorder = { 0.00, 0.00, 0.00, 1.00 },
        selBorder = { 0.90, 0.78, 0.45, 1.00 },
        barFill1  = { 0.35, 0.70, 0.95, 1.00 },
        barFill2  = { 0.55, 0.85, 1.00, 1.00 },
        boxBg     = { 0.045, 0.045, 0.06, 0.96 },
        boxBorder = { 0.00, 0.00, 0.00, 1.00 },
        showBar   = true,
    },
    blizzard = {
        accent    = { 1.00, 0.82, 0.00 },
        gold      = { 1.00, 0.82, 0.00 },
        cream     = { 0.96, 0.92, 0.82 },
        muted     = { 0.78, 0.76, 0.72 },
        ready     = { 0.35, 0.92, 0.42 },
        headBg1   = { 0.16, 0.14, 0.12, 0.95 },
        headBg2   = { 0.10, 0.09, 0.08, 0.92 },
        headEdge  = { 0.42, 0.34, 0.20, 0.90 },
        rowBg     = { 0.05, 0.045, 0.04, 0.35 },
        rowHov    = { 0.16, 0.13, 0.10, 0.80 },
        rowSel    = { 0.22, 0.17, 0.11, 0.90 },
        rowBorder = { 0.28, 0.22, 0.14, 0.35 },
        selBorder = { 1.00, 0.82, 0.00, 0.95 },
        barFill1  = { 0.78, 0.58, 0.12, 1.00 },
        barFill2  = { 1.00, 0.82, 0.20, 1.00 },
        boxBg     = { 0.045, 0.04, 0.035, 0.96 },
        boxBorder = { 0.42, 0.34, 0.20, 0.95 },
        showBar   = false,
    },
}

local ICON_TEX = { turnin = "QTurnIn", progress = "QProgress", new = "QNew" }
local BLIZZ_QICON_ATLAS = { turnin = "QuestTurnin", progress = "QuestInProgress", new = "QuestNormal" }
local BLIZZ_QICON_FILE  = {
    turnin   = "Interface\\GossipFrame\\ActiveQuestIcon",
    progress = "Interface\\GossipFrame\\IncompleteQuestIcon",
    new      = "Interface\\GossipFrame\\AvailableQuestIcon",
}

local api, C
local U = { rows = {}, heads = {}, cards = {}, scroll = 0 }
local QL = _G.C_QuestLog

local function Safe(fn, ...)
    if not fn then return end
    local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
    if ok then return a, b, c, d, e, f, g, h end
end

local function DB() return Azaath.db.worldmap end

local function StyleKey()
    if C and C.GetStyle then return C.GetStyle() end
    return (Azaath.IsElegancy and Azaath.IsElegancy()) and "elegancy" or "azaath"
end

local function HasTpl(name) return C and C.HasTemplate and C.HasTemplate(name) end
local function TryAtlas(tex, atlas, useSize) return C and C.TryAtlas and C.TryAtlas(tex, atlas, useSize) end

local function Pal()
    local st = StyleKey()
    local p = PALETTES[st] or PALETTES.azaath
    if st == "elegancy" and Azaath.GetAccentColor then
        local r, g, b = Azaath:GetAccentColor()
        p.accent = { r, g, b }
        p.selBorder = { r, g, b, 1.0 }
        p.barFill1 = { r * 0.75, g * 0.75, b * 0.75, 1 }
        p.barFill2 = { r, g, b, 1 }
    end
    return p, st
end

local function Pixel(frame)
    local f = (PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()) or 1
    local s = frame and frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    return f / (s > 0 and s or 1)
end

local function Grad(t, orient, r1, g1, b1, a1, r2, g2, b2, a2)
    t:SetColorTexture(1, 1, 1, 1)
    if _G.CreateColor and pcall(t.SetGradient, t, orient, CreateColor(r1, g1, b1, a1), CreateColor(r2, g2, b2, a2)) then return end
    if t.SetGradientAlpha and pcall(t.SetGradientAlpha, t, orient, r1, g1, b1, a1, r2, g2, b2, a2) then return end
    t:SetColorTexture((r1 + r2) / 2, (g1 + g2) / 2, (b1 + b2) / 2, (a1 + a2) / 2)
end

local function SetFont(fs, size, bold, serif, noShadow)
    local st = StyleKey()
    if st == "blizzard" then
        local file = serif and "Fonts\\MORPHEUS.TTF" or "Fonts\\FRIZQT__.TTF"
        if not pcall(fs.SetFont, fs, file, size, "") or not fs:GetFont() then
            fs:SetFontObject(serif and GameFontNormalLarge or GameFontNormal)
        end
        if noShadow then
            fs:SetShadowOffset(0, 0)
        else
            fs:SetShadowOffset(1, -1)
            fs:SetShadowColor(0, 0, 0, 0.85)
        end
        return
    end
    if C and C.Font then C.Font(fs, size, bold); return end
    local m = Azaath.media or {}
    local file = bold and (m.fontCard or m.fontBold) or (m.fontCardR or m.font)
    if not (file and pcall(fs.SetFont, fs, file, size, "")) then fs:SetFontObject(GameFontHighlight) end
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.85)
end

---------------------------------------------------------------------------
-- Diário de missões (leitura + ações)
---------------------------------------------------------------------------
local function NumEntries()
    if QL and QL.GetNumQuestLogEntries then return (QL.GetNumQuestLogEntries()) or 0 end
    return GetNumQuestLogEntries and (GetNumQuestLogEntries()) or 0
end

local function EntryInfo(i)
    if QL and QL.GetInfo then
        local d = Safe(QL.GetInfo, i)
        if d then
            return d.title, d.level, d.isHeader, d.questID, d.isComplete, d.suggestedGroup, d.frequency
        end
    end
    if GetQuestLogTitle then
        local title, level, questTag, isHeader, _, isComplete, isDaily, questID = GetQuestLogTitle(i)
        return title, level, isHeader, questID, isComplete, questTag, isDaily
    end
end

local function Objectives(questID, index)
    local list = {}
    local objs = QL and QL.GetQuestObjectives and Safe(QL.GetQuestObjectives, questID)
    if type(objs) == "table" and #objs > 0 then
        for _, o in ipairs(objs) do
            list[#list + 1] = { text = o.text or "", done = o.finished, have = o.numFulfilled, need = o.numRequired }
        end
        return list
    end
    if index and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        for j = 1, (GetNumQuestLeaderBoards(index) or 0) do
            local text, _, finished = GetQuestLogLeaderBoard(j, index)
            local have, need = (text or ""):match("(%d+)%s*/%s*(%d+)")
            list[#list + 1] = { text = text or "", done = finished, have = tonumber(have), need = tonumber(need) }
        end
    end
    return list
end

function M:List()
    local out, zone = {}, nil
    for i = 1, NumEntries() do
        local title, level, isHeader, questID, isComplete, tagOrGrp = EntryInfo(i)
        if isHeader then
            zone = title
        elseif title and questID then
            local done = (isComplete == 1 or isComplete == true) or (QL and QL.IsComplete and Safe(QL.IsComplete, questID)) or false
            local objs = Objectives(questID, i)
            local have, need, sub = 0, 0, nil
            for _, o in ipairs(objs) do
                if not sub and not o.done and o.text and o.text ~= "" then
                    sub = o.text
                end
                if o.need and o.need > 0 then
                    have = have + min(o.have or 0, o.need)
                    need = need + o.need
                end
            end
            if not sub and not done and #objs > 0 then sub = objs[1].text end
            if not sub and not done then
                if QL and QL.SetSelectedQuest then Safe(QL.SetSelectedQuest, questID) end
                if SelectQuestLogEntry and i then Safe(SelectQuestLogEntry, i) end
                local _, objText = Safe(GetQuestLogQuestText, i)
                if (not objText or objText == "") then _, objText = Safe(GetQuestLogQuestText) end
                if type(objText) == "string" and objText ~= "" then sub = objText end
            end
            local tagLabel
            if type(tagOrGrp) == "number" and tagOrGrp >= 2 then tagLabel = Azaath.L("Grupo", "Group")
            elseif type(tagOrGrp) == "string" and tagOrGrp ~= "" then tagLabel = tagOrGrp end
            out[#out + 1] = {
                questID = questID, index = i, title = title, level = level,
                zone = zone or "", done = done, objectives = objs, tag = tagLabel,
                kind = done and "turnin" or (need > 0 and "progress" or "new"),
                pct = need > 0 and (have / need) or nil,
                sub = done and Azaath.L("Pronta para entregar", "Ready to turn in") or sub,
            }
        end
    end
    return out
end

local function FindEntry(questID)
    for _, q in ipairs(M:List()) do if q.questID == questID then return q end end
end

local function IsWatched(q)
    if not q then return false end
    if QL and QL.GetQuestWatchType then return Safe(QL.GetQuestWatchType, q.questID) ~= nil end
    if IsQuestWatched and q.index then return Safe(IsQuestWatched, q.index) and true or false end
    return false
end

local function SetWatched(q, on)
    if not q then return end
    if QL and QL.AddQuestWatch and QL.RemoveQuestWatch then
        if on then Safe(QL.AddQuestWatch, q.questID) else Safe(QL.RemoveQuestWatch, q.questID) end
    elseif on and AddQuestWatch then Safe(AddQuestWatch, q.index)
    elseif RemoveQuestWatch then Safe(RemoveQuestWatch, q.index) end
    local qt = Azaath:GetModule("QuestTracker")
    if qt and qt.Refresh then qt:Refresh() end
end

local function CanAbandon(q)
    if not q then return false end
    if QL and QL.SetSelectedQuest then Safe(QL.SetSelectedQuest, q.questID) end
    if SelectQuestLogEntry and q.index then Safe(SelectQuestLogEntry, q.index) end
    if QL and QL.CanAbandonQuest then
        local ok, res = pcall(QL.CanAbandonQuest, q.questID)
        if ok then return res and true or false end
    end
    if CanAbandonQuest then
        local ok, res = pcall(CanAbandonQuest)
        if ok then return res and true or false end
    end
    return true
end

if StaticPopupDialogs and not StaticPopupDialogs["AZAATH_ABANDON_QUEST"] then
    StaticPopupDialogs["AZAATH_ABANDON_QUEST"] = {
        text = ABANDON_QUEST_CONFIRM or Azaath.L("Abandonar \"%s\"?", "Abandon \"%s\"?"),
        button1 = ACCEPT or Azaath.L("Sim", "Yes"),
        button2 = CANCEL or Azaath.L("Não", "No"),
        OnAccept = function(_, data)
            if not data then return end
            if QL and QL.SetSelectedQuest then Safe(QL.SetSelectedQuest, data.questID) end
            if SelectQuestLogEntry and data.index then Safe(SelectQuestLogEntry, data.index) end
            if QL and QL.AbandonQuest then
                if QL.SetAbandonQuest then Safe(QL.SetAbandonQuest) end
                Safe(QL.AbandonQuest)
            elseif SetAbandonQuest and AbandonQuest then
                Safe(SetAbandonQuest); Safe(AbandonQuest)
            elseif AbandonQuest then
                Safe(AbandonQuest)
            end
            if U.sel == data.questID then
                U.sel = nil
                U.detailInView = false
                if U.detail then U.detail:Hide() end
                if U.panel then U.panel:Show() end
            end
            U.refAt = 0
            M:Refresh()
        end,
        timeout = 0, whileDead = 1, hideOnEscape = 1, preferredIndex = 3,
    }
end

local function Abandon(q)
    if not (q and CanAbandon(q) and StaticPopup_Show) then return end
    local dialog = StaticPopup_Show("AZAATH_ABANDON_QUEST", q.title or "")
    if dialog then dialog.data = { questID = q.questID, index = q.index } end
end

local function QuestLink(q)
    if not q then return nil end
    if _G.GetQuestLink then
        local l = Safe(_G.GetQuestLink, q.questID)
        if type(l) == "string" and l:find("|Hquest:", 1, true) then return l end
        if q.index then
            l = Safe(_G.GetQuestLink, q.index)
            if type(l) == "string" and l:find("|Hquest:", 1, true) then return l end
        end
    end
    return format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", q.questID, q.level or -1, q.title or ("Quest " .. q.questID))
end

local function ShareQuest(q)
    if not q then return end
    if QL and QL.SetSelectedQuest then Safe(QL.SetSelectedQuest, q.questID) end
    if SelectQuestLogEntry and q.index then Safe(SelectQuestLogEntry, q.index) end
    if QuestLogPushQuest then Safe(QuestLogPushQuest) end
end

function M:ShareOrLink(qOrId)
    local q = type(qOrId) == "table" and qOrId or FindEntry(qOrId)
    if not q then return false end
    local link = QuestLink(q)
    local active = _G.ChatEdit_GetActiveWindow and _G.ChatEdit_GetActiveWindow()
    if active and _G.ChatEdit_InsertLink and link and _G.ChatEdit_InsertLink(link) then
        return true
    end
    if (_G.IsInGroup and _G.IsInGroup()) or (_G.IsInRaid and _G.IsInRaid()) then
        ShareQuest(q)
        return true
    elseif link then
        if _G.ChatFrame_OpenChat then _G.ChatFrame_OpenChat(link); return true
        elseif _G.ChatFrameUtil and _G.ChatFrameUtil.OpenChat then _G.ChatFrameUtil.OpenChat(link); return true
        elseif _G.ChatEdit_InsertLink then _G.ChatEdit_InsertLink(link); return true end
    end
    return false
end

---------------------------------------------------------------------------
-- Caixas e widgets da lista
---------------------------------------------------------------------------
function M.Box(parent)
    local pal = Pal()
    local b = C.RoundBox(parent, 6, pal.rowBg, pal.rowBorder)
    local p = b.p or Pixel(parent)
    b.glow = parent:CreateTexture(nil, "BACKGROUND", nil, -2)
    b.glow:SetPoint("TOPLEFT", p, -p); b.glow:SetPoint("BOTTOMRIGHT", -p, p)
    Grad(b.glow, "VERTICAL", pal.accent[1], pal.accent[2], pal.accent[3], 0.0, pal.accent[1], pal.accent[2], pal.accent[3], 0.14)
    b.glow:SetBlendMode("ADD")
    b.glow:Hide()
    function b:SetState(st)
        local cur = Pal()
        local col = (st == "sel") and cur.selBorder or (st == "hover" and cur.gold or cur.rowBorder)
        self:SetEdgeColor(col[1], col[2], col[3], col[4] or 1)
        if self.fill and self.fill.SetVertexColor then
            local bg = (st == "sel") and cur.rowSel or (st == "hover" and cur.rowHov or cur.rowBg)
            self.fill:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 0.92)
        elseif self.fill and self.fill.SetColorTexture then
            local bg = (st == "sel") and cur.rowSel or (st == "hover" and cur.rowHov or cur.rowBg)
            self.fill:SetColorTexture(bg[1], bg[2], bg[3], bg[4] or 0.92)
        end
        self.glow:SetShown(st == "sel")
        self.state = st
    end
    function b:SetPulse(a)
        self:SetEdgeAlpha(a)
        self.glow:SetAlpha(a)
    end
    b:SetState("normal")
    return b
end

local function QuestTitleText(q)
    local lvl = (q.level and q.level > 0) and format("[%d] ", q.level) or ""
    local tag = q.tag and format(" (%s)", q.tag) or ""
    return lvl .. (q.title or "") .. tag
end

local function ZoneHead(i)
    local h = U.heads[i]
    if h then return h end
    local pal, st = Pal()
    h = CreateFrame("Button", nil, U.content)
    h:SetHeight(st == "blizzard" and 28 or 24)
    local p = Pixel(h)
    h.bg = h:CreateTexture(nil, "BACKGROUND")
    h.bg:SetAllPoints()
    if st == "blizzard" then
        if not TryAtlas(h.bg, "QuestLog-tab", false) then
            Grad(h.bg, "HORIZONTAL", pal.headBg1[1], pal.headBg1[2], pal.headBg1[3], pal.headBg1[4],
                pal.headBg2[1], pal.headBg2[2], pal.headBg2[3], pal.headBg2[4])
        end
        h.topLine = h:CreateTexture(nil, "BORDER")
        h.topLine:SetPoint("TOPLEFT"); h.topLine:SetPoint("TOPRIGHT"); h.topLine:SetHeight(p)
        h.topLine:SetColorTexture(pal.headEdge[1], pal.headEdge[2], pal.headEdge[3], 0.85)
        h.botLine = h:CreateTexture(nil, "BORDER")
        h.botLine:SetPoint("BOTTOMLEFT"); h.botLine:SetPoint("BOTTOMRIGHT"); h.botLine:SetHeight(p)
        h.botLine:SetColorTexture(pal.headEdge[1], pal.headEdge[2], pal.headEdge[3], 0.85)
    else
        Grad(h.bg, "HORIZONTAL", pal.headBg1[1], pal.headBg1[2], pal.headBg1[3], pal.headBg1[4],
            pal.headBg2[1], pal.headBg2[2], pal.headBg2[3], pal.headBg2[4])
        h.topLine = h:CreateTexture(nil, "BORDER")
        h.topLine:SetPoint("TOPLEFT"); h.topLine:SetPoint("TOPRIGHT"); h.topLine:SetHeight(p)
        h.topLine:SetColorTexture(pal.headEdge[1], pal.headEdge[2], pal.headEdge[3], (st == "azaath") and 0.25 or 0.75)
        h.botLine = h:CreateTexture(nil, "BORDER")
        h.botLine:SetPoint("BOTTOMLEFT"); h.botLine:SetPoint("BOTTOMRIGHT"); h.botLine:SetHeight(p)
        h.botLine:SetColorTexture(pal.headEdge[1], pal.headEdge[2], pal.headEdge[3], 0.85)
        if st == "azaath" then
            h.accent = h:CreateTexture(nil, "BORDER")
            h.accent:SetPoint("TOPLEFT"); h.accent:SetPoint("BOTTOMLEFT"); h.accent:SetWidth(3)
            h.accent:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], 0.95)
        end
    end

    h.fs = h:CreateFontString(nil, "OVERLAY")
    SetFont(h.fs, st == "blizzard" and 13 or 12, true)
    h.fs:SetPoint("LEFT", st == "azaath" and 10 or 10, 0)
    h.fs:SetPoint("RIGHT", -44, 0)
    h.fs:SetJustifyH("LEFT"); h.fs:SetWordWrap(false)
    h.fs:SetTextColor(st == "blizzard" and 0.78 or pal.gold[1], st == "blizzard" and 0.78 or pal.gold[2], st == "blizzard" and 0.78 or pal.gold[3])

    if st == "blizzard" then
        h.toggleTex = h:CreateTexture(nil, "OVERLAY")
        h.toggleTex:SetSize(14, 14)
        h.toggleTex:SetPoint("RIGHT", -8, 0)
        h.toggleTex:SetTexture("Interface\\Buttons\\UI-MinusButton-Up")
    else
        h.toggle = h:CreateFontString(nil, "OVERLAY")
        SetFont(h.toggle, 13, true)
        h.toggle:SetPoint("RIGHT", -8, 0)
        h.toggle:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])
    end

    h.count = h:CreateFontString(nil, "OVERLAY")
    SetFont(h.count, 11, false)
    h.count:SetPoint("RIGHT", h.toggleTex or h.toggle, "LEFT", -6, 0)
    h.count:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])

    local hl = h:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints()
    hl:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], 0.08)

    h:SetScript("OnClick", function(self)
        local c = DB().questCollapsed
        c[self.zone] = not c[self.zone] or nil
        M:Refresh()
    end)
    U.heads[i] = h
    return h
end

local function PaintRowState(r, hover)
    local pal, st = Pal()
    local isSel = (U.sel == r.questID)
    if st == "blizzard" then
        local bg = isSel and pal.rowSel or (hover and pal.rowHov or pal.rowBg)
        r.bg:SetColorTexture(bg[1], bg[2], bg[3], bg[4])
        local ed = isSel and pal.selBorder or (hover and pal.gold or pal.rowBorder)
        for _, ln in ipairs(r.edges) do ln:SetColorTexture(ed[1], ed[2], ed[3], isSel and 0.85 or (hover and 0.55 or 0.20)) end
    else
        r.box:SetState(isSel and "sel" or (hover and "hover" or "normal"))
    end
end

local function SetBlizzQuestIcon(tex, kind, focused)
    tex:SetTexture(Azaath.media.path .. "QuestTracker\\BlizzQuestBadges")
    local u0 = (kind == "turnin") and 0 or 0.5
    local v0 = focused and 0.5 or 0
    tex:SetTexCoord(u0, u0 + 0.5, v0, v0 + 0.5)
end

local function QuestRow(i)
    local r = U.cards[i]
    if r then return r end
    local pal, st = Pal()
    local p = Pixel(U.content)

    r = CreateFrame("Button", nil, U.content)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    if st == "blizzard" then
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.edges = {}
        for _, side in ipairs({ "TOP", "BOTTOM" }) do
            local ln = r:CreateTexture(nil, "BORDER")
            ln:SetPoint(side .. "LEFT"); ln:SetPoint(side .. "RIGHT"); ln:SetHeight(p)
            r.edges[#r.edges + 1] = ln
        end
        r.icon = r:CreateTexture(nil, "ARTWORK", nil, 1)
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("TOPLEFT", 6, -6)
    else
        r.box = M.Box(r)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("TOPLEFT", 7, -7)
    end

    -- Botão [✓] acompanhar no rastreador (extrema direita)
    local watch = CreateFrame("Button", nil, r)
    watch:SetSize(18, 18)
    watch:SetPoint("TOPRIGHT", -6, -7)
    if st == "blizzard" then
        watch:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
        watch:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
        watch:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
        watch.mark = watch:CreateTexture(nil, "OVERLAY")
        watch.mark:SetAllPoints(watch)
        watch.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    else
        Azaath.SetBackdrop(watch, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        watch:SetBackdropColor(0.04, 0.04, 0.05, 0.90)
        watch:SetBackdropBorderColor(pal.gold[1], pal.gold[2], pal.gold[3], 0.65)
        watch.mark = watch:CreateTexture(nil, "OVERLAY")
        watch.mark:SetSize(14, 14); watch.mark:SetPoint("CENTER")
        watch.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        watch.mark:SetVertexColor(pal.accent[1], pal.accent[2], pal.accent[3])
    end
    watch:SetScript("OnClick", function()
        local q = FindEntry(r.questID)
        if q then
            SetWatched(q, not IsWatched(q))
            M:Refresh()
        end
    end)
    watch:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(IsWatched(FindEntry(r.questID)) and Azaath.L("Parar de acompanhar", "Untrack quest") or Azaath.L("Acompanhar no rastreador", "Track quest"))
        GameTooltip:Show()
    end)
    watch:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.watch = watch

    -- Botão [▶] focar no mapa e na rota
    local focus = CreateFrame("Button", nil, r)
    focus:SetSize(18, 18)
    focus:SetPoint("RIGHT", watch, "LEFT", -3, 0)
    Azaath.SetBackdrop(focus, {
        bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    focus:SetBackdropColor(0.05, 0.045, 0.04, 0.92)
    focus:SetBackdropBorderColor(pal.gold[1], pal.gold[2], pal.gold[3], 0.65)
    focus.ico = focus:CreateTexture(nil, "OVERLAY")
    focus.ico:SetSize(10, 10); focus.ico:SetPoint("CENTER", 1, 0)
    focus.ico:SetTexture(UITEX .. "ChevronRight.tga")
    focus.ico:SetVertexColor(pal.gold[1], pal.gold[2], pal.gold[3])
    focus:SetScript("OnClick", function()
        U.sel = r.questID
        M:Locate(r.questID)
        M:Refresh()
    end)
    focus:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(Azaath.L("Mostrar e focar no mapa", "Show & focus on map"))
        GameTooltip:Show()
    end)
    focus:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.focus = focus

    -- Título e resumo
    r.title = r:CreateFontString(nil, "OVERLAY")
    SetFont(r.title, 12, st ~= "blizzard")
    r.title:SetPoint("TOPLEFT", 31, -6)
    r.title:SetPoint("RIGHT", focus, "LEFT", -6, 0)
    r.title:SetJustifyH("LEFT"); r.title:SetWordWrap(true); r.title:SetMaxLines(2)

    r.sub = r:CreateFontString(nil, "OVERLAY")
    SetFont(r.sub, 11, false)
    r.sub:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3)
    r.sub:SetPoint("RIGHT", -8, 0)
    r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(true); r.sub:SetMaxLines(2)

    -- Barra de progresso sutil (nas skins Azaath / Elegancy)
    r.bar = CreateFrame("Frame", nil, r)
    r.bar:SetHeight(3)
    r.bar:SetPoint("TOPLEFT", r.sub, "BOTTOMLEFT", 0, -4)
    r.bar:SetPoint("RIGHT", -8, 0)
    r.bar.bg = r.bar:CreateTexture(nil, "BACKGROUND"); r.bar.bg:SetAllPoints()
    r.bar.bg:SetColorTexture(0.02, 0.03, 0.04, 0.90)
    r.bar.fill = r.bar:CreateTexture(nil, "ARTWORK")
    r.bar.fill:SetPoint("TOPLEFT"); r.bar.fill:SetPoint("BOTTOMLEFT")
    Grad(r.bar.fill, "HORIZONTAL", pal.barFill1[1], pal.barFill1[2], pal.barFill1[3], 1,
        pal.barFill2[1], pal.barFill2[2], pal.barFill2[3], 1)

    r:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            Abandon(FindEntry(self.questID))
        elseif (_G.IsModifiedClick and _G.IsModifiedClick("CHATLINK")) or (_G.IsShiftKeyDown and _G.IsShiftKeyDown()) then
            M:ShareOrLink(self.questID)
        else
            M:Open(self.questID, true)
        end
    end)
    r:SetScript("OnEnter", function(self) self.hover = true; PaintRowState(self, true) end)
    r:SetScript("OnLeave", function(self) self.hover = false; PaintRowState(self, false) end)

    U.cards[i] = r
    return r
end

local function Rows(list)
    local rows, idx = {}, {}
    local collapsed = DB().questCollapsed
    local qstr = (U.search or ""):match("^%s*(.-)%s*$"):lower()
    for _, q in ipairs(list) do
        local ok = qstr == ""
            or (q.title and q.title:lower():find(qstr, 1, true))
            or (q.zone and q.zone:lower():find(qstr, 1, true))
            or (q.sub and q.sub:lower():find(qstr, 1, true))
        if ok then
            if not idx[q.zone] then
                idx[q.zone] = { head = q.zone, n = 0 }
                rows[#rows + 1] = idx[q.zone]
            end
            local h = idx[q.zone]
            h.n = h.n + 1
            if not collapsed[q.zone] or qstr ~= "" then rows[#rows + 1] = { quest = q } end
        end
    end
    return rows
end

local function UpdateThumb()
    local sf = U.scrollFrame
    local tb = U.thumb
    if not (sf and tb) then return end
    local maxS = sf.max or 0
    local viewH = sf:GetHeight() or 1
    local totH = max(viewH, U.contentH or viewH)
    if maxS <= 1 then tb:Hide(); return end
    tb:Show()
    local trackH = U.track:GetHeight() or viewH
    local th = max(24, floor(trackH * (viewH / totH)))
    local frac = (sf:GetVerticalScroll() or 0) / maxS
    tb:SetHeight(th)
    tb:ClearAllPoints()
    tb:SetPoint("TOP", U.track, "TOP", 0, -floor((trackH - th) * frac))
end

function M:Refresh()
    if not U.panel then return end
    local pal, st = Pal()
    local list = self:List()
    U.data = list
    local maxCap = _G.MAX_QUESTLOG_QUESTS or (Azaath.IS_MODERN and 40 or 25)
    if U.counter then
        U.counter:SetText(format(Azaath.L("Missões: %d/%d", "Quests: %d/%d"), #list, maxCap))
    end
    local rows = Rows(list)
    U.rows = rows

    for _, c in ipairs(U.cards) do c:Hide() end
    for _, h in ipairs(U.heads) do h:Hide() end

    local width = max(180, (U.scrollFrame and U.scrollFrame:GetWidth() or PANEL_W) - (U.scrollTpl and 6 or 4))
    U.content:SetWidth(width)

    local qn = Azaath:GetModule("QuestNav")
    local focusedID = qn and qn.GetNavInfo and (qn:GetNavInfo() or {}).questID

    local y, nc, nh = 0, 0, 0
    for _, item in ipairs(rows) do
        if item.head then
            nh = nh + 1
            if nh > 1 then y = y + 6 end
            local hd = ZoneHead(nh)
            hd.zone = item.head
            hd:ClearAllPoints()
            hd:SetPoint("TOPLEFT", U.content, "TOPLEFT", 0, -y)
            hd:SetPoint("TOPRIGHT", U.content, "TOPRIGHT", 0, -y)
            local zName = item.head ~= "" and item.head or Azaath.L("Outras", "Other")
            hd.fs:SetText(st == "azaath" and (Azaath.Upper and Azaath.Upper(zName) or zName) or zName)
            local isCol = DB().questCollapsed[item.head]
            if st == "blizzard" then
                hd.count:SetText("")
                if hd.toggleTex then
                    hd.toggleTex:SetTexture(isCol and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
                end
            else
                hd.count:SetText(item.n)
                if hd.toggle then hd.toggle:SetText(isCol and "+" or "−") end
            end
            hd:Show()
            y = y + (st == "blizzard" and 30 or 26)
        else
            local q = item.quest
            nc = nc + 1
            local r = QuestRow(nc)
            r.questID = q.questID
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", U.content, "TOPLEFT", 0, -y)
            r:SetPoint("TOPRIGHT", U.content, "TOPRIGHT", 0, -y)

            if st == "blizzard" then
                local foc = api and api.FocusedQuestID and api.FocusedQuestID() == q.questID
                SetBlizzQuestIcon(r.icon, q.kind, foc)
            else
                r.icon:SetTexture(TEX .. ICON_TEX[q.kind])
            end
            local tc = (st == "blizzard") and pal.gold or (q.done and pal.ready or pal.cream)
            if st == "blizzard" and q.level and _G.GetQuestDifficultyColor then
                local dc = _G.GetQuestDifficultyColor(q.level)
                if dc then tc = { dc.r, dc.g, dc.b } end
            end
            r.title:SetTextColor(tc[1], tc[2], tc[3])
            r.title:SetWidth(max(100, width - 82))
            r.title:SetText(QuestTitleText(q))
            local titleH = max(14, r.title:GetStringHeight() or 14)

            local subH = 0
            if q.sub and q.sub ~= "" then
                r.sub:SetWidth(max(100, width - 38))
                r.sub:SetText(q.kind == "progress" and ("- " .. q.sub) or ("- " .. q.sub))
                local sc = (st == "blizzard") and pal.muted or (q.done and pal.ready or pal.muted)
                r.sub:SetTextColor(sc[1], sc[2], sc[3])
                r.sub:Show()
                subH = max(12, r.sub:GetStringHeight() or 12) + 3
            else
                r.sub:Hide()
            end

            local barH = 0
            if pal.showBar and q.kind == "progress" and q.pct then
                local bw = max(40, width - 38)
                r.bar:SetWidth(bw)
                r.bar.fill:SetWidth(max(1, floor(bw * max(0, min(1, q.pct)))))
                r.bar:Show()
                barH = 7
            else
                r.bar:Hide()
            end

            local watched = IsWatched(q)
            r.watch.mark:SetShown(watched)
            if st ~= "blizzard" then
                r.watch:SetBackdropBorderColor(
                    watched and pal.accent[1] or pal.gold[1],
                    watched and pal.accent[2] or pal.gold[2],
                    watched and pal.accent[3] or pal.gold[3],
                    watched and 0.95 or 0.45
                )
            end
            local isFoc = (focusedID == q.questID)
            r.focus:SetBackdropBorderColor(
                isFoc and pal.accent[1] or pal.gold[1],
                isFoc and pal.accent[2] or pal.gold[2],
                isFoc and pal.accent[3] or pal.gold[3],
                isFoc and 1.0 or 0.45
            )
            r.focus.ico:SetVertexColor(
                isFoc and pal.accent[1] or pal.gold[1],
                isFoc and pal.accent[2] or pal.gold[2],
                isFoc and pal.accent[3] or pal.gold[3]
            )

            local rowH = max(32, 6 + titleH + subH + barH + 6)
            r:SetHeight(rowH)
            PaintRowState(r, r.hover)
            r:Show()
            y = y + rowH + (st == "blizzard" and 2 or 4)
        end
    end

    U.contentH = max(1, y + 6)
    U.content:SetHeight(U.contentH)
    local viewH = U.scrollFrame and U.scrollFrame:GetHeight() or 300
    U.scrollFrame.max = max(0, U.contentH - viewH)
    if (U.scrollFrame:GetVerticalScroll() or 0) > U.scrollFrame.max then
        U.scrollFrame:SetVerticalScroll(U.scrollFrame.max)
    end
    if U.scrollFrame.UpdateScrollChildRect then U.scrollFrame:UpdateScrollChildRect() end
    UpdateThumb()

    if U.empty then
        U.empty:SetShown(#rows == 0)
        U.empty:SetText(#list == 0 and Azaath.L("Nenhuma missão no diário.", "No quests in log.") or Azaath.L("Nenhuma missão encontrada.", "No matching quests found."))
    end
    if U.detail and U.detail:IsShown() and U.sel then self:ShowDetail(U.sel) end
end

---------------------------------------------------------------------------
-- Detalhes da missão (Pergaminho Blizzard ou Card escuro nas demais skins)
---------------------------------------------------------------------------
local function Btn(parent, label, w)
    local pal, st = Pal()
    if st == "blizzard" and HasTpl("UIPanelButtonTemplate") then
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetSize(w or 110, 22)
        b:SetText(label)
        b.fs = b:GetFontString()
        return b
    end
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 120, 26)
    Azaath.SetBackdrop(b, {
        bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    b:SetBackdropColor(pal.headBg1[1], pal.headBg1[2], pal.headBg1[3], 0.92)
    b:SetBackdropBorderColor(pal.gold[1], pal.gold[2], pal.gold[3], 0.65)
    b.fs = b:CreateFontString(nil, "OVERLAY"); SetFont(b.fs, 12, true)
    b.fs:SetPoint("CENTER")
    b.fs:SetText(label)
    b.fs:SetTextColor(pal.cream[1], pal.cream[2], pal.cream[3])
    local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints()
    hl:SetColorTexture(pal.accent[1], pal.accent[2], pal.accent[3], 0.16)
    return b
end

local function SetBtnLabel(b, text)
    if b.SetText and StyleKey() == "blizzard" and HasTpl("UIPanelButtonTemplate") then
        b:SetText(text)
    elseif b.fs then
        b.fs:SetText(text)
    end
end

local function DText(i)
    local d = U.detail
    local fs = d.texts[i]
    if not fs then
        fs = d.content:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
        d.texts[i] = fs
    end
    fs:Show()
    return fs
end

local function RText(i)
    local d = U.detail
    local fs = d.rewTexts[i]
    if not fs then
        fs = d.rewContent:CreateFontString(nil, "OVERLAY")
        fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
        d.rewTexts[i] = fs
    end
    fs:Show()
    return fs
end

local function DItem(i)
    local d = U.detail
    local st = StyleKey()
    local it = d.items[i]
    if not it then
        it = CreateFrame("Button", nil, d.rewContent)
        it:SetSize(134, 38)
        if st == "blizzard" then
            it.nameFrame = it:CreateTexture(nil, "BACKGROUND")
            it.nameFrame:SetPoint("TOPLEFT", 36, -1)
            it.nameFrame:SetPoint("BOTTOMRIGHT", 0, 1)
            if not TryAtlas(it.nameFrame, "QuestLog-ItemName", false) then
                it.nameFrame:SetTexture("Interface\\QuestFrame\\UI-QuestItemNameFrame")
                it.nameFrame:SetTexCoord(0.07, 0.93, 0.15, 0.85)
            end
            it.icon = it:CreateTexture(nil, "ARTWORK")
            it.icon:SetSize(36, 36); it.icon:SetPoint("LEFT", 0, 0)
            it.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
            it.slotBorder = it:CreateTexture(nil, "OVERLAY")
            it.slotBorder:SetTexture("Interface\\Buttons\\UI-Quickslot2")
            it.slotBorder:SetSize(56, 56)
            it.slotBorder:SetPoint("CENTER", it.icon, "CENTER", 0, -1)
        else
            it.box = M.Box(it)
            it.icon = it:CreateTexture(nil, "ARTWORK")
            it.icon:SetSize(28, 28); it.icon:SetPoint("LEFT", 4, 0)
            it.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        end
        it.count = it:CreateFontString(nil, "OVERLAY"); SetFont(it.count, 10.5, true)
        it.count:SetPoint("BOTTOMRIGHT", it.icon, "BOTTOMRIGHT", 0, 1)
        it.fs = it:CreateFontString(nil, "OVERLAY"); SetFont(it.fs, 11, false)
        it.fs:SetPoint("LEFT", it.icon, "RIGHT", 6, 0); it.fs:SetPoint("RIGHT", -4, 0)
        it.fs:SetJustifyH("LEFT"); it.fs:SetWordWrap(true); it.fs:SetMaxLines(2)
        it:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetQuestLogItem then pcall(GameTooltip.SetQuestLogItem, GameTooltip, self.kind, self.slot) end
            GameTooltip:Show()
        end)
        it:SetScript("OnLeave", function() GameTooltip:Hide() end)
        d.items[i] = it
    end
    it:Show()
    return it
end

local function QualityColor(q)
    local c = _G.ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

function M:ShowDetail(questID)
    local pal, st = Pal()
    local q = FindEntry(questID)
    local d = U.detail
    if not q then
        U.sel = nil
        U.detailInView = false
        d:Hide()
        if U.panelShown and U.panel then U.panel:Show() end
        return
    end
    U.detailInView = true
    if U.panel then U.panel:Hide() end

    if QL and QL.SetSelectedQuest then Safe(QL.SetSelectedQuest, questID) end
    if SelectQuestLogEntry and q.index then Safe(SelectQuestLogEntry, q.index) end
    local desc, objText = Safe(GetQuestLogQuestText, q.index)
    if (not desc or desc == "") then desc, objText = Safe(GetQuestLogQuestText) end

    for _, fs in ipairs(d.texts) do fs:Hide() end
    for _, fs in ipairs(d.rewTexts) do fs:Hide() end
    for _, it in ipairs(d.items) do it:Hide() end
    if d.xpBadge then d.xpBadge:Hide() end

    local W = max(190, (d.scroll:GetWidth() or DETAIL_W) - 24)
    d.content:SetWidth(W)

    local inkTitle = (st == "blizzard") and { 0.14, 0.08, 0.03 } or pal.gold
    local inkBody  = (st == "blizzard") and { 0.22, 0.14, 0.06 } or pal.cream
    local inkMute  = (st == "blizzard") and { 0.30, 0.20, 0.10 } or pal.muted
    local noShad   = (st == "blizzard")

    local y, nt = 4, 0
    local function Text(str, size, color, bold, gap, serif)
        if not str or str == "" then return end
        nt = nt + 1
        local fs = DText(nt)
        SetFont(fs, size, bold, serif, noShad)
        fs:SetWidth(W)
        fs:SetTextColor(color[1], color[2], color[3])
        fs:SetText(str)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 0, -y)
        y = y + fs:GetStringHeight() + (gap or 8)
    end

    Text(Azaath.Upper and Azaath.Upper(q.title) or q.title, st == "blizzard" and 16 or 15, inkTitle, true, 6, true)
    if st ~= "blizzard" then
        local meta = ((q.level and q.level > 0) and (Azaath.L("Nível ", "Level ") .. q.level) or "") .. (q.zone ~= "" and ("  ·  " .. q.zone) or "")
        Text(meta, 11.5, pal.accent, false, 8)
    end
    if q.done then
        Text(Azaath.L("Pronta para entregar.", "Ready to turn in."), 12.5, (st == "blizzard") and { 0.10, 0.42, 0.12 } or pal.ready, true, 6)
    end
    Text(objText, 12.5, inkBody, false, 8)
    if #q.objectives > 0 then
        for _, o in ipairs(q.objectives) do
            local col = o.done and ((st == "blizzard") and { 0.15, 0.45, 0.18 } or { 0.5, 0.85, 0.55 }) or inkMute
            Text((o.done and "✓  " or "•  ") .. (o.text or ""), 12, col, false, 4)
        end
        y = y + 4
    end
    if desc and desc ~= "" then
        y = y + 4
        Text(st == "blizzard" and Azaath.L("DESCRIÇÃO", "DESCRIPTION") or Azaath.L("Descrição", "Description"), st == "blizzard" and 15 or 13, inkTitle, true, 6, true)
        Text(desc, 12.5, inkBody, false, 10)
    end

    d.content:SetHeight(max(1, y))
    d.scroll:SetVerticalScroll(0)
    d.scroll.max = max(0, y - d.scroll:GetHeight())
    if d.scroll.UpdateScrollChildRect then d.scroll:UpdateScrollChildRect() end

    -- Seção RECOMPENSAS na base (acima dos 3 botões)
    local nRew = Safe(GetNumQuestLogRewards, questID) or Safe(GetNumQuestLogRewards) or 0
    local nCho = Safe(GetNumQuestLogChoices, questID) or Safe(GetNumQuestLogChoices) or 0
    local money = Safe(GetQuestLogRewardMoney, questID) or Safe(GetQuestLogRewardMoney) or 0
    local xp = Safe(GetQuestLogRewardXP, questID) or Safe(GetQuestLogRewardXP) or 0

    local hasRew = (nRew or 0) > 0 or (nCho or 0) > 0 or (money or 0) > 0 or (xp or 0) > 0
    local ry, rnt, rni = 8, 0, 0
    local RW = max(180, (d:GetWidth() or DETAIL_W) - 24)
    d.rewContent:SetWidth(RW)

    if hasRew then
        local function RLine(str, size, color, bold)
            rnt = rnt + 1
            local fs = RText(rnt)
            SetFont(fs, size, bold)
            fs:SetWidth(RW)
            fs:SetTextColor(color[1], color[2], color[3])
            fs:SetText(str)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", 0, -ry)
            ry = ry + fs:GetStringHeight() + 5
        end
        local function DrawItemGrid(kind, count, getter)
            local colW = floor((RW - 6) / 2)
            for idx = 1, count do
                local name, tex, qty, quality = Safe(getter, idx, questID)
                rni = rni + 1
                local it = DItem(rni)
                it.kind, it.slot = kind, idx
                it.icon:SetTexture(tex)
                it.count:SetText((qty and qty > 1) and qty or "")
                it.fs:SetText(name or "")
                it.fs:SetTextColor(QualityColor(quality))
                it:SetWidth(colW)
                local col = (idx - 1) % 2
                local row = floor((idx - 1) / 2)
                it:ClearAllPoints()
                it:SetPoint("TOPLEFT", col * (colW + 6), -(ry + row * 42))
            end
            ry = ry + math.ceil(count / 2) * 42 + 4
        end

        if (nCho or 0) > 0 then
            RLine(Azaath.L("Você poderá escolher uma destas recompensas:", "You will be able to choose one of these rewards:"), 11.5, pal.cream, false)
            DrawItemGrid("choice", nCho, GetQuestLogChoiceInfo)
        end
        if (nRew or 0) > 0 then
            RLine(Azaath.L("Você receberá:", "You will receive:"), 11.5, pal.cream, false)
            DrawItemGrid("reward", nRew, GetQuestLogRewardInfo)
        end
        if (xp or 0) > 0 or (money or 0) > 0 then
            RLine(Azaath.L("Você também receberá:", "You will also receive:"), 11.5, pal.cream, false)
            if (xp or 0) > 0 then
                d.xpBadge:ClearAllPoints()
                d.xpBadge:SetPoint("TOPLEFT", 0, -ry)
                d.xpText:SetText(xp)
                d.xpBadge:Show()
            end
            if (money or 0) > 0 and GetCoinTextureString then
                local fs = RText(rnt + 1); rnt = rnt + 1
                SetFont(fs, 12, false)
                fs:SetWidth(RW - ((xp or 0) > 0 and 90 or 0))
                fs:SetTextColor(pal.cream[1], pal.cream[2], pal.cream[3])
                fs:SetText(GetCoinTextureString(money))
                fs:ClearAllPoints()
                fs:SetPoint("TOPLEFT", (xp or 0) > 0 and 92 or 0, -(ry + 4))
            end
            ry = ry + 26
        end
        d.rewBox:SetHeight(min(190, ry + 32))
        d.rewBox:Show()
        d.scroll:SetPoint("BOTTOMRIGHT", d.rewBox, "TOPRIGHT", st == "blizzard" and -26 or -14, 2)
    else
        d.rewBox:Hide()
        d.scroll:SetPoint("BOTTOMRIGHT", d.footer, "TOPRIGHT", st == "blizzard" and -26 or -14, 4)
    end

    SetBtnLabel(d.track, IsWatched(q) and Azaath.L("Não rastrear", "Untrack") or Azaath.L("Rastrear", "Track"))
    d.track:SetScript("OnClick", function() SetWatched(q, not IsWatched(q)); M:ShowDetail(questID) end)
    d.share:SetScript("OnClick", function() ShareQuest(q) end)
    d.show:SetScript("OnClick", function() M:Locate(questID) end)
    if d.topTrack then
        d.topTrack:SetScript("OnClick", function() SetWatched(q, not IsWatched(q)); M:ShowDetail(questID) end)
    end
    if d.topShare then
        d.topShare:SetScript("OnClick", function() ShareQuest(q) end)
    end
    local canAb = CanAbandon(q)
    d.abandon:SetEnabled(canAb)
    if d.abandon.fs then
        d.abandon.fs:SetTextColor(canAb and 0.95 or pal.muted[1], canAb and 0.85 or pal.muted[2], canAb and 0.80 or pal.muted[3])
    end
    d.abandon:SetAlpha(canAb and 1 or 0.5)
    d.abandon:SetScript("OnClick", function() Abandon(q) end)
    d:Show()
end

function M:Locate(questID)
    return api.FocusQuest(questID)
end

function M:Open(questID, focus)
    U.detailInView = true
    local chrome = Azaath:GetModule("MapChrome")
    if chrome and chrome.SetActive and not U.panelShown then chrome:SetActive("quests") end
    U.sel = questID
    local q = FindEntry(questID)
    if q and DB().questCollapsed[q.zone] then DB().questCollapsed[q.zone] = nil end
    self:Refresh()
    if focus then self:Locate(questID) else api.SelectQuest(questID) end
    self:ShowDetail(questID)
end

function M:SetShown(on)
    if not U.panel then return end
    U.panelShown = on and true or false
    if not on then
        U.panel:Hide()
        U.detail:Hide()
        return
    end
    if U.layout then U.layout() end
    if U.detailInView and U.sel then
        U.panel:Hide()
        self:ShowDetail(U.sel)
    else
        U.detail:Hide()
        U.panel:Show()
        self:Refresh()
    end
end

---------------------------------------------------------------------------
function M:Build(f, v, mapApi)
    api = mapApi
    C = Azaath:GetModule("MapChrome")
    if not C then return end
    if type(DB().questCollapsed) ~= "table" then DB().questCollapsed = {} end
    local side = (C.GetSideDock and C.GetSideDock()) or f
    local pal, st = Pal()
    local assets = (C.GetBlizzAssets and C.GetBlizzAssets()) or {}

    local p = CreateFrame("Frame", nil, side)
    p:SetAllPoints(side)
    p:SetFrameLevel(side:GetFrameLevel() + 2)
    p:EnableMouse(true)

    -- Busca + contador no topo
    local eb
    if st == "blizzard" and HasTpl("SearchBoxTemplate") then
        eb = CreateFrame("EditBox", "AzaathMapQuestSearch", p, "SearchBoxTemplate")
        eb:SetPoint("TOPLEFT", 12, -8)
        eb:SetHeight(22)
        if eb.Instructions then eb.Instructions:SetText(Azaath.L("Buscar Registro de Missões", "Search Quest Log")) end
        U.sb = eb
        U.searchEb = eb
    else
        local sb = CreateFrame("Frame", nil, p)
        sb:SetPoint("TOPLEFT", 10, -10)
        sb:SetHeight(24)
        U.sb = sb
        C.RoundBox(sb, 5, pal.boxBg, pal.boxBorder)

        local mag = sb:CreateTexture(nil, "ARTWORK")
        mag:SetSize(13, 13); mag:SetPoint("LEFT", 7, 0)
        mag:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
        mag:SetTexCoord(0.10, 0.90, 0.10, 0.90)
        mag:SetAlpha(0.75)

        eb = CreateFrame("EditBox", nil, sb)
        eb:SetPoint("TOPLEFT", 24, -2); eb:SetPoint("BOTTOMRIGHT", -20, 2)
        eb:SetAutoFocus(false)
        SetFont(eb, 12)
        eb:SetTextColor(pal.cream[1], pal.cream[2], pal.cream[3])
        local ph = sb:CreateFontString(nil, "OVERLAY"); SetFont(ph, 11.5)
        ph:SetPoint("LEFT", 24, 0)
        ph:SetText(Azaath.L("Buscar Registro de Missões", "Search Quest Log"))
        U.searchPh = ph
        ph:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])
        local clr = CreateFrame("Button", nil, sb)
        clr:SetSize(16, 16); clr:SetPoint("RIGHT", -4, 0)
        local clri = C.Tex(clr, "IcoClose", 10, 10); clri:SetPoint("CENTER")
        clri:SetVertexColor(pal.muted[1], pal.muted[2], pal.muted[3])
        clr:Hide()
        clr:SetScript("OnClick", function() eb:SetText(""); eb:ClearFocus() end)
        eb:HookScript("OnTextChanged", function(self)
            local txt = self:GetText() or ""
            ph:SetShown(txt == "")
            clr:SetShown(txt ~= "")
        end)
    end
    eb:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:HookScript("OnTextChanged", function(self)
        U.search = self:GetText() or ""
        if U.scrollFrame then U.scrollFrame:SetVerticalScroll(0) end
        M:Refresh()
    end)

    U.counter = p:CreateFontString(nil, "OVERLAY", st == "blizzard" and "GameFontNormalSmall" or nil)
    if st ~= "blizzard" then SetFont(U.counter, 11.5, true) end
    U.counter:SetTextColor(pal.gold[1], pal.gold[2], pal.gold[3])

    local px = CreateFrame("Button", nil, p)
    px:SetSize(20, 20); px:SetPoint("TOPRIGHT", -8, -10)
    local pxi = C.Tex(px, "IcoClose", 12, 12); pxi:SetPoint("CENTER")
    px:SetScript("OnEnter", function() pxi:SetVertexColor(pal.accent[1], pal.accent[2], pal.accent[3]) end)
    px:SetScript("OnLeave", function() pxi:SetVertexColor(1, 1, 1) end)
    px:SetScript("OnClick", function()
        if C.SetActive then C:SetActive(nil) else M:SetShown(false) end
    end)
    U.px = px

    local rule = p:CreateTexture(nil, "BORDER")
    rule:SetHeight(Pixel(p))
    rule:SetPoint("TOPLEFT", 10, -36); rule:SetPoint("TOPRIGHT", -10, -36)
    rule:SetColorTexture(pal.boxBorder[1], pal.boxBorder[2], pal.boxBorder[3], 0.75)

    -- ScrollFrame da lista
    local useTpl = (st == "blizzard") and HasTpl("UIPanelScrollFrameTemplate")
    U.scrollTpl = useTpl
    local sf = CreateFrame("ScrollFrame", "AzaathMapQuestListScroll", p, useTpl and "UIPanelScrollFrameTemplate" or nil)
    sf:SetPoint("TOPLEFT", 8, -42)
    sf:SetPoint("BOTTOMRIGHT", useTpl and -28 or -18, 8)
    sf:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(PANEL_W - 36, 10)
    sf:SetScrollChild(content)
    U.scrollFrame, U.content = sf, content

    if not useTpl then
        local track = CreateFrame("Frame", nil, p)
        track:SetWidth(6)
        track:SetPoint("TOPRIGHT", -8, -42)
        track:SetPoint("BOTTOMRIGHT", -8, 8)
        local trkBg = track:CreateTexture(nil, "BACKGROUND"); trkBg:SetAllPoints()
        trkBg:SetColorTexture(0.02, 0.02, 0.03, 0.65)
        local thumb = track:CreateTexture(nil, "OVERLAY")
        thumb:SetWidth(6)
        thumb:SetColorTexture(pal.gold[1], pal.gold[2], pal.gold[3], 0.72)
        thumb:Hide()
        U.track, U.thumb = track, thumb
        sf:SetScript("OnMouseWheel", function(self, delta)
            local nv = max(0, min(self.max or 0, (self:GetVerticalScroll() or 0) - delta * 42))
            self:SetVerticalScroll(nv)
            UpdateThumb()
        end)
    end

    U.empty = p:CreateFontString(nil, "OVERLAY"); SetFont(U.empty, 13)
    U.empty:SetPoint("TOP", sf, "TOP", 0, -18)
    U.empty:SetText(Azaath.L("Nenhuma missão no diário.", "No quests in log."))
    U.empty:SetTextColor(pal.muted[1], pal.muted[2], pal.muted[3])

    p:Hide()
    U.panel = p

    -- Painel de detalhes (Pergaminho + Recompensas + 3 botões)
    local d = CreateFrame("Frame", nil, side)
    d:SetAllPoints(side)
    d:SetFrameLevel(side:GetFrameLevel() + 2)
    d:EnableMouse(true)

    local dTop = CreateFrame("Frame", nil, d)
    dTop:SetHeight(34)
    dTop:SetPoint("TOPLEFT", 4, -4); dTop:SetPoint("TOPRIGHT", -4, -4)
    local dTopBg = dTop:CreateTexture(nil, "BACKGROUND"); dTopBg:SetAllPoints()
    dTopBg:SetColorTexture(st == "blizzard" and 0.12 or pal.headBg1[1], st == "blizzard" and 0.10 or pal.headBg1[2], st == "blizzard" and 0.08 or pal.headBg1[3], 0.95)
    local dTopLine = dTop:CreateTexture(nil, "BORDER")
    dTopLine:SetPoint("BOTTOMLEFT"); dTopLine:SetPoint("BOTTOMRIGHT"); dTopLine:SetHeight(Pixel(dTop))
    dTopLine:SetColorTexture(pal.boxBorder[1], pal.boxBorder[2], pal.boxBorder[3], 0.9)

    d.back = Btn(dTop, "Voltar", 84)
    d.back:SetPoint("LEFT", 8, 0)
    d.back:SetScript("OnClick", function()
        U.detailInView = false
        d:Hide()
        p:Show()
        M:Refresh()
    end)

    local function SmallIconBtn(iconPath, tip, anchorTo, xOff)
        local b = CreateFrame("Button", nil, dTop)
        b:SetSize(22, 22)
        b:SetPoint("RIGHT", anchorTo or dTop, anchorTo and "LEFT" or "RIGHT", xOff or -8, 0)
        Azaath.SetBackdrop(b, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        b:SetBackdropColor(0.08, 0.07, 0.06, 0.95)
        b:SetBackdropBorderColor(pal.gold[1], pal.gold[2], pal.gold[3], 0.75)
        local ico = b:CreateTexture(nil, "ARTWORK"); ico:SetSize(14, 14); ico:SetPoint("CENTER")
        ico:SetTexture(iconPath); ico:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local hl = b:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 0.82, 0.25, 0.2)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(type(tip) == "function" and tip() or tip); GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    local x = CreateFrame("Button", nil, dTop)
    x:SetSize(20, 20); x:SetPoint("RIGHT", -6, 0)
    local xi = C.Tex(x, "IcoClose", 12, 12); xi:SetPoint("CENTER")
    x:SetScript("OnEnter", function() xi:SetVertexColor(pal.accent[1], pal.accent[2], pal.accent[3]) end)
    x:SetScript("OnLeave", function() xi:SetVertexColor(1, 1, 1) end)
    x:SetScript("OnClick", function()
        if C.SetActive then C:SetActive(nil) else M:SetShown(false) end
    end)
    U.dx = x
    d.topShare = SmallIconBtn("Interface\\Icons\\INV_Letter_15", function() return Azaath.L("Compartilhar missão", "Share quest") end, x, -6)
    d.topTrack = SmallIconBtn("Interface\\Icons\\INV_Misc_Note_02", function() return Azaath.L("Acompanhar / Remover", "Track / Untrack") end, d.topShare, -4)
    d.show = SmallIconBtn("Interface\\Icons\\INV_Misc_Spyglass_03", function() return Azaath.L("Ver no mapa", "View on map") end, d.topTrack, -4)

    -- Rodapé com 3 botões (Abandonar | Compartilhar | Não rastrear)
    local footer = CreateFrame("Frame", nil, d)
    footer:SetHeight(34)
    footer:SetPoint("BOTTOMLEFT", 4, 4); footer:SetPoint("BOTTOMRIGHT", -4, 4)
    local fBg = footer:CreateTexture(nil, "BACKGROUND"); fBg:SetAllPoints()
    fBg:SetColorTexture(st == "blizzard" and 0.11 or pal.headBg1[1], st == "blizzard" and 0.095 or pal.headBg1[2], st == "blizzard" and 0.08 or pal.headBg1[3], 0.96)
    d.footer = footer

    d.abandon = Btn(footer, Azaath.L("Abandonar", "Abandon"), 92)
    d.share   = Btn(footer, Azaath.L("Compartilhar", "Share"), 96)
    d.track   = Btn(footer, Azaath.L("Não rastrear", "Untrack"), 96)

    -- Seção RECOMPENSAS acima do rodapé
    local rewBox = CreateFrame("Frame", nil, d)
    rewBox:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, 2)
    rewBox:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, 2)
    rewBox:SetHeight(120)
    local rewBg = rewBox:CreateTexture(nil, "BACKGROUND"); rewBg:SetAllPoints()
    if st == "blizzard" then
        if not (assets.rewardsBg and C.ApplyTexInfo(rewBg, assets.rewardsBg, false))
            and not TryAtlas(rewBg, "QuestLog-main-background", false) then
            rewBg:SetColorTexture(0.11, 0.09, 0.075, 0.97)
        end
    else
        rewBg:SetColorTexture(pal.boxBg[1], pal.boxBg[2], pal.boxBg[3], 0.95)
    end
    local rewHead = CreateFrame("Frame", nil, rewBox)
    rewHead:SetHeight(24)
    rewHead:SetPoint("TOPLEFT"); rewHead:SetPoint("TOPRIGHT")
    local rewDiv = rewHead:CreateTexture(nil, "ARTWORK")
    rewDiv:SetAllPoints()
    if st == "blizzard" then
        if not (assets.rewardsDiv and C.ApplyTexInfo(rewDiv, assets.rewardsDiv, false))
            and not TryAtlas(rewDiv, "QuestLog-Divider", false) then
            rewDiv:SetColorTexture(0.24, 0.19, 0.13, 0.95)
        end
    else
        rewDiv:SetColorTexture(pal.headBg1[1], pal.headBg1[2], pal.headBg1[3], 0.95)
    end
    local rewTitle = rewHead:CreateFontString(nil, "OVERLAY")
    SetFont(rewTitle, st == "blizzard" and 14 or 12.5, true, true)
    rewTitle:SetPoint("CENTER", 0, 0)
    rewTitle:SetText(Azaath.Upper and Azaath.Upper(Azaath.L("Recompensas", "Rewards")) or Azaath.L("RECOMPENSAS", "REWARDS"))
    d.rewTitle = rewTitle
    rewTitle:SetTextColor(st == "blizzard" and 0.90 or pal.gold[1], st == "blizzard" and 0.84 or pal.gold[2], st == "blizzard" and 0.72 or pal.gold[3])

    local rewContent = CreateFrame("Frame", nil, rewBox)
    rewContent:SetPoint("TOPLEFT", 12, -26)
    rewContent:SetPoint("BOTTOMRIGHT", -12, 4)

    -- Selo EXP (roxo clássico)
    local xpBadge = CreateFrame("Frame", nil, rewContent)
    xpBadge:SetSize(84, 22)
    local xpIco = xpBadge:CreateTexture(nil, "ARTWORK")
    xpIco:SetSize(20, 20); xpIco:SetPoint("LEFT", 0, 0)
    if not TryAtlas(xpIco, "XP", false) then
        xpIco:SetTexture("Interface\\Icons\\XP_Icon")
        if not xpIco:GetTexture() then xpIco:SetTexture("Interface\\Icons\\Spell_Holy_GreaterHeal") end
    end
    xpIco:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local xpText = xpBadge:CreateFontString(nil, "OVERLAY"); SetFont(xpText, 12.5, true)
    xpText:SetPoint("LEFT", xpIco, "RIGHT", 6, 0)
    xpText:SetTextColor(1, 1, 1)
    xpBadge:Hide()
    d.rewBox, d.rewContent, d.xpBadge, d.xpText = rewBox, rewContent, xpBadge, xpText

    -- Área de pergaminho rolável
    local parchWrap = CreateFrame("Frame", nil, d)
    parchWrap:SetPoint("TOPLEFT", dTop, "BOTTOMLEFT", 0, -1)
    parchWrap:SetPoint("BOTTOMRIGHT", rewBox, "TOPRIGHT", 0, 2)
    local parchBg = parchWrap:CreateTexture(nil, "BACKGROUND")
    parchBg:SetAllPoints()
    if st == "blizzard" then
        if not (assets.parchment and C.ApplyTexInfo(parchBg, assets.parchment, false))
            and not TryAtlas(parchBg, "QuestLog-Parchment", false)
            and not TryAtlas(parchBg, "QuestFrame-Parchment", false) then
            parchBg:SetTexture("Interface\\QuestFrame\\QuestBG")
            if not parchBg:GetTexture() then
                parchBg:SetColorTexture(0.86, 0.76, 0.56, 1)
            end
        end
    else
        parchBg:SetColorTexture(pal.boxBg[1], pal.boxBg[2], pal.boxBg[3], 0.55)
    end

    local dUseTpl = (st == "blizzard") and HasTpl("UIPanelScrollFrameTemplate")
    local dsf = CreateFrame("ScrollFrame", "AzaathMapQuestDetailScroll", d, dUseTpl and "UIPanelScrollFrameTemplate" or nil)
    dsf:SetPoint("TOPLEFT", dTop, "BOTTOMLEFT", 12, -10)
    dsf:SetPoint("BOTTOMRIGHT", rewBox, "TOPRIGHT", dUseTpl and -26 or -14, 6)
    dsf:EnableMouseWheel(true)
    local dcontent = CreateFrame("Frame", nil, dsf)
    dcontent:SetSize(DETAIL_W - 40, 10)
    dsf:SetScrollChild(dcontent)
    if not dUseTpl then
        dsf:SetScript("OnMouseWheel", function(self, delta)
            local nv = max(0, min(self.max or 0, self:GetVerticalScroll() - delta * 40))
            self:SetVerticalScroll(nv)
        end)
    end
    d.scroll, d.content, d.texts, d.rewTexts, d.items = dsf, dcontent, {}, {}, {}

    local function LayoutButtons()
        local margin, gap = 6, 4
        local bw = floor(((U.dw or DETAIL_W) - 8 - 2 * margin - 2 * gap) / 3)
        d.abandon:ClearAllPoints(); d.abandon:SetPoint("LEFT", footer, "LEFT", margin, 0); d.abandon:SetWidth(bw)
        d.share:ClearAllPoints();   d.share:SetPoint("LEFT", d.abandon, "RIGHT", gap, 0); d.share:SetWidth(bw)
        d.track:ClearAllPoints();   d.track:SetPoint("LEFT", d.share, "RIGHT", gap, 0); d.track:SetWidth(bw)
    end
    U.layoutButtons = LayoutButtons
    d:Hide()
    U.detail = d

    local function Layout()
        local w = side:GetWidth()
        if not w or w < 100 then return end
        local maxed = api and api.IsMaximized and api.IsMaximized()
        local showClose = (st ~= "blizzard") or maxed
        U.px:SetShown(showClose)
        if showClose then
            U.px:ClearAllPoints(); U.px:SetPoint("TOPRIGHT", maxed and -64 or -8, -10)
        end
        U.dx:SetShown(showClose)
        if showClose then
            U.dx:ClearAllPoints(); U.dx:SetPoint("RIGHT", maxed and -58 or -6, 0)
        end
        if d.topShare then
            d.topShare:ClearAllPoints()
            if showClose then
                d.topShare:SetPoint("RIGHT", U.dx, "LEFT", -6, 0)
            else
                d.topShare:SetPoint("RIGHT", dTop, "RIGHT", -8, 0)
            end
        end

        U.counter:ClearAllPoints()
        if showClose then
            U.counter:SetPoint("RIGHT", U.px, "LEFT", -6, 0)
        else
            U.counter:SetPoint("RIGHT", p, "TOPRIGHT", -10, -19)
        end
        U.sb:ClearAllPoints()
        U.sb:SetPoint("TOPLEFT", 12, -8)
        U.sb:SetPoint("RIGHT", U.counter, "LEFT", -8, 0)
        U.sb:SetHeight(22)

        U.pw, U.dw = w, w
        d.content:SetWidth(max(190, w - 42))
        if U.layoutButtons then U.layoutButtons() end
        if d:IsShown() and U.sel then M:ShowDetail(U.sel) end
        if p:IsShown() then M:Refresh() end
    end
    U.layout = Layout
    side:HookScript("OnSizeChanged", Layout)
    Layout()

    local WM = Azaath:GetModule("WorldMap")
    if WM then WM.onQuestClick = function(questID) M:Open(questID, false) end end

    Azaath:RegisterRelocalize(function()
        if U.searchEb and U.searchEb.Instructions then U.searchEb.Instructions:SetText(Azaath.L("Buscar Registro de Missões", "Search Quest Log")) end
        if U.searchPh then U.searchPh:SetText(Azaath.L("Buscar Registro de Missões", "Search Quest Log")) end
        if U.detail then
            if U.detail.abandon then SetBtnLabel(U.detail.abandon, Azaath.L("Abandonar", "Abandon")) end
            if U.detail.share then SetBtnLabel(U.detail.share, Azaath.L("Compartilhar", "Share")) end
            if U.detail.rewTitle then U.detail.rewTitle:SetText(Azaath.Upper and Azaath.Upper(Azaath.L("Recompensas", "Rewards")) or Azaath.L("RECOMPENSAS", "REWARDS")) end
        end
        if U.panelShown then
            M:Refresh()
            if U.sel then M:ShowDetail(U.sel) end
        end
    end)

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("QUEST_LOG_UPDATE")
    ev:RegisterEvent("QUEST_WATCH_UPDATE")
    ev:SetScript("OnEvent", function()
        if not U.panelShown then return end
        local now = GetTime()
        if now - (U.refAt or 0) > 0.35 then
            U.refAt = now
            M:Refresh()
        elseif not U.refPending and C_Timer and C_Timer.After then
            U.refPending = true
            C_Timer.After(0.4, function()
                U.refPending = false
                if U.panelShown then
                    U.refAt = GetTime()
                    M:Refresh()
                end
            end)
        end
    end)
end
