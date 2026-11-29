import io

p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()

def repl(start, end, new):
    global s
    a = s.index(start)
    b = s.index(end, a)
    s = s[:a] + new + s[b:]

# ---------------- Relayout ----------------
RELAYOUT = r'''local function RelayoutCatalog()
    local cat = U.catPanel
    if not cat then return end
    cat:SetSize(1346, 950)

    local X0 = 26
    local searchW, zoneW = 458, 168
    local origWs = { 114, 112, 134, 96, 86 }
    U.searchBox:SetSize(searchW, 34)
    U.zoneBtn:SetSize(zoneW, 32)
    U.zoneBtn.label:SetWidth(zoneW - 14)
    local ox = X0 + searchW + 10 + zoneW + 12
    local availO = X0 + (1346 - 52) - ox
    local sumO = 0
    for _, w in ipairs(origWs) do sumO = sumO + w end
    local gapO = floor((availO - sumO) / (#origWs - 1))
    for i, b in ipairs(U.btns.origin) do
        b:SetSize(origWs[i], 30)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cat, "TOPLEFT", ox, -63)
        ox = ox + origWs[i] + gapO
    end

    local lx = X0 + 54
    for _, b in ipairs(U.btns.level) do
        local bw = b.baseW + 10
        b:SetSize(bw, 26)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cat, "TOPLEFT", lx, -106)
        lx = lx + bw + 8
    end

    local qx = X0 + (1346 - 52)
    for i = #U.btns.qual, 1, -1 do
        local b = U.btns.qual[i]
        local bw = b.baseW + 10
        qx = qx - bw
        b:SetSize(bw, 26)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cat, "TOPLEFT", qx, -106)
        qx = qx - 8
    end
    U.qualLabel:ClearAllPoints()
    U.qualLabel:SetPoint("RIGHT", U.btns.qual[1], "LEFT", -8, 0)

    if U.rail then
        U.rail:ClearAllPoints()
        U.rail:SetPoint("TOPLEFT", cat, "TOPLEFT", 26, -152)
    end
    if U.strip then
        U.strip:ClearAllPoints()
        U.strip:SetPoint("TOPLEFT", cat, "TOPLEFT", 174, -150)
    end

    local gy, gx = -192, 174
    local cols = 4
    local gapX, gapY = 12, 12
    local cardW, cardH = 277, 224
    U.cols = cols
    U.visibleCards = cols * 3

    for i = 1, MAX_CARDS do
        local c = U.cards[i]
        if i <= U.visibleCards then
            local col, row = (i - 1) % cols, floor((i - 1) / cols)
            c:SetSize(cardW, cardH)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", cat, "TOPLEFT", gx + col * (cardW + gapX), gy - row * (cardH + gapY))
            c.title:SetWidth(cardW - 30)
            if c.sub then c.sub:SetWidth(cardW - 36) end
            if c.stats then c.stats:SetWidth(cardW - 36) end
            c.forceAnimDirty = true
        else
            c:Hide()
        end
    end

    U.scrollTrack:ClearAllPoints()
    U.scrollTrack:SetPoint("TOPLEFT", cat, "TOPLEFT", gx + cols * (cardW + gapX) - gapX + 8, gy)
    U.scrollTrack:SetSize(5, 3 * cardH + 2 * gapY)
end

'''
repl("local function RelayoutCatalog()", "local function PaintCards()", RELAYOUT)

# ---------------- CreateItemCard ----------------
CARD = r'''local function CreateItemCard(cat, F)
    local c = CreateFrame("Button", nil, cat)
    c:SetSize(277, 224)

    c.shadow = c:CreateTexture(nil, "BACKGROUND", nil, -2)
    c.shadow:SetPoint("TOPLEFT", -8, 8)
    c.shadow:SetPoint("BOTTOMRIGHT", 8, -8)
    c.shadow:SetTexture(SHEET_MEDIA .. "CardShadow")
    c.shadow:SetAlpha(0.9)

    c.fill = c:CreateTexture(nil, "BACKGROUND", nil, 0)
    c.fill:SetAllPoints()
    c.fill:SetTexture(SHEET_MEDIA .. "CardFill")

    c.fillSel = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.fillSel:SetAllPoints()
    c.fillSel:SetTexture(SHEET_MEDIA .. "CardFill")
    c.fillSel:SetVertexColor(0.45, 0.90, 1.0, 1)
    c.fillSel:SetAlpha(0)

    c.rim = c:CreateTexture(nil, "BORDER", nil, 1)
    c.rim:SetAllPoints()
    c.rim:SetTexture(SHEET_MEDIA .. "CardRim")
    c.rim:SetVertexColor(0.75, 0.82, 0.88, 0.85)

    c.gloss = c:CreateTexture(nil, "ARTWORK", nil, 1)
    c.gloss:SetPoint("TOPLEFT", 2, -2)
    c.gloss:SetPoint("TOPRIGHT", -2, -2)
    c.gloss:SetHeight(86)
    c.gloss:SetTexture(SHEET_MEDIA .. "CardGloss")
    c.gloss:SetAlpha(0.55)

    c.footBg = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.footBg:SetPoint("BOTTOMLEFT", 8, 8)
    c.footBg:SetPoint("BOTTOMRIGHT", -8, 8)
    c.footBg:SetHeight(46)
    c.footBg:SetColorTexture(0.012, 0.028, 0.06, 0.72)

    c.sheen = c:CreateTexture(nil, "BACKGROUND", nil, 2)
    c.sheen:SetTexture(UF_MEDIA .. "ClassicGlassH")
    c.sheen:SetBlendMode("ADD")
    c.sheen:SetPoint("TOPLEFT", 10, -5)
    c.sheen:SetPoint("TOPRIGHT", -10, -5)
    c.sheen:SetHeight(22)
    c.sheen:SetVertexColor(0.55, 0.90, 1.0, 0.14)

    c.rarityGlow = c:CreateTexture(nil, "BACKGROUND", nil, 2)
    c.rarityGlow:SetTexture(MEDIA_ROOT .. "Glow")
    c.rarityGlow:SetBlendMode("ADD")
    c.rarityGlow:SetSize(150, 150)
    c.rarityGlow:SetPoint("TOP", 0, 2)

    c.hoverGlow = c:CreateTexture(nil, "BORDER", nil, 0)
    c.hoverGlow:SetPoint("TOPLEFT", 4, -4)
    c.hoverGlow:SetPoint("BOTTOMRIGHT", -4, 4)
    c.hoverGlow:SetTexture(MEDIA_ROOT .. "Glow")
    c.hoverGlow:SetBlendMode("ADD")
    c.hoverGlow:SetVertexColor(C.CYAN[1], C.CYAN[2], C.CYAN[3], 1)
    c.hoverGlow:SetAlpha(0)

    c.selRim = c:CreateTexture(nil, "BORDER", nil, 2)
    c.selRim:SetAllPoints()
    c.selRim:SetTexture(SHEET_MEDIA .. "CardRim")
    c.selRim:SetVertexColor(C.CYAN[1], C.CYAN[2], C.CYAN[3], 1)
    c.selRim:SetAlpha(0)
    c.activeSkin = { SetAlpha = function(_, a) c.selRim:SetAlpha(a) end }

    c.rarityBar = c:CreateTexture(nil, "ARTWORK", nil, 0)
    c.rarityBar:SetWidth(3.5)
    c.rarityBar:SetPoint("TOPLEFT", 7, -14)
    c.rarityBar:SetPoint("BOTTOMLEFT", 7, 50)
    c.rarityBar:SetTexture(UF_MEDIA .. "HealthFill")

    c.med = H.CircleIcon(c, 58, 76, "bezel", true)
    c.med:SetPoint("TOP", 0, -10)

    c.badgePill = CreateFrame("Frame", nil, c)
    c.badgePill:SetSize(84, 20)
    c.badgePill:Hide()

    c.title = H.Txt(c, F.CB, 14.5, C.CREAM, "CENTER")
    c.title:SetPoint("TOP", 0, -92)
    c.title:SetWidth(245)
    c.title:SetWordWrap(true)
    if c.title.SetMaxLines then c.title:SetMaxLines(2) end

    c.sub = H.Txt(c, F.B, 10, { 0.80, 0.78, 0.70 }, "CENTER")
    c.sub:SetPoint("TOP", 0, -132)
    c.sub:SetWidth(240)

    c.stats = H.Txt(c, F.CB, 10, C.GOLD_HI, "CENTER")
    c.stats:SetPoint("TOP", 0, -148)
    c.stats:SetWidth(240)

    local sep = c:CreateTexture(nil, "ARTWORK", nil, 1)
    sep:SetPoint("BOTTOMLEFT", 16, 48)
    sep:SetPoint("BOTTOMRIGHT", -16, 48)
    sep:SetHeight(1.5)
    sep:SetTexture(UF_MEDIA .. "ClassicGlassH")
    sep:SetBlendMode("ADD")
    sep:SetVertexColor(0.45, 0.82, 0.96, 0.25)

    c.pctFrame = CreateFrame("Frame", nil, c)
    c.pctFrame:SetSize(56, 22)
    c.pctFrame:SetPoint("BOTTOMRIGHT", -12, 16)
    c.pctPill = H.Skin(c.pctFrame, "PillA", 22 / 46, "BACKGROUND", 2)
    c.pctText = H.Txt(c.pctFrame, F.CB, 11.5, { 0.62, 0.98, 0.95 }, "CENTER")
    c.pctText:SetPoint("CENTER")

    c.tag = H.Txt(c, F.CB, 10.5, C.CYAN)
    c.tag:SetPoint("BOTTOMLEFT", 14, 28)

    c.src = H.Txt(c, F.B, 10.5, C.TEXT_HI)
    c.src:SetPoint("BOTTOMLEFT", 14, 12)
    c.src:SetPoint("RIGHT", c.pctFrame, "LEFT", -6, 0)

    c.favBtn = CreateFrame("Button", nil, c)
    c.favBtn:SetSize(24, 24)
    c.favBtn:SetPoint("TOPRIGHT", -8, -8)
    c.favBtn:SetFrameLevel(c:GetFrameLevel() + 3)
    c.favBtn.icon = c.favBtn:CreateTexture(nil, "OVERLAY", nil, 4)
    c.favBtn.icon:SetAllPoints()
    H.SkillIconTex(c.favBtn.icon, "star", 10)
    c.favBtn:SetScript("OnClick", function(self)
        local rec = self:GetParent().rec
        local idr = Azaath:GetModule("ItemDrops")
        if not (rec and idr) then return end
        PlayClick()
        idr:ToggleFavorite(rec.entry.id)
        M:Refresh()
    end)
    c.favBtn:SetScript("OnEnter", function(self)
        local rec = self:GetParent().rec
        local idr = Azaath:GetModule("ItemDrops")
        local on = rec and idr and idr:IsFavorite(rec.entry.id)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(on and "Remover dos itens salvos" or "Salvar item", 1, 0.86, 0.5)
        GameTooltip:AddLine("Os itens salvos ficam em \"Itens salvos\", no topo das categorias.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
        self.icon:SetAlpha(1)
    end)
    c.favBtn:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        local rec = self:GetParent().rec
        local idr = Azaath:GetModule("ItemDrops")
        self.icon:SetAlpha(rec and idr and idr:IsFavorite(rec.entry.id) and 1 or 0.35)
    end)

    c.bottomBeam = c:CreateTexture(nil, "OVERLAY", nil, 2)
    c.bottomBeam:SetTexture(UF_MEDIA .. "ClassicGlassH")
    c.bottomBeam:SetBlendMode("ADD")
    c.bottomBeam:SetHeight(3)
    c.bottomBeam:SetWidth(120)
    c.bottomBeam:SetPoint("CENTER", c, "BOTTOM", 0, 3)
    c.bottomBeam:SetVertexColor(C.CYAN[1], C.CYAN[2], C.CYAN[3], 1)
    c.bottomBeam:SetAlpha(0)

    c.bottomStar = c:CreateTexture(nil, "OVERLAY", nil, 3)
    c.bottomStar:SetTexture(MEDIA_ROOT .. "Star")
    c.bottomStar:SetBlendMode("ADD")
    c.bottomStar:SetSize(16, 16)
    c.bottomStar:SetPoint("CENTER", c.bottomBeam, "CENTER", 0, 0)
    c.bottomStar:SetVertexColor(0.75, 0.98, 1.0, 1)
    c.bottomStar:SetAlpha(0)

    RegHover(c, "item")
    c:SetScript("OnEnter", function(self)
        self.isHovered = true
        if self.rec then ShowItemTooltip(self, self.rec.entry) end
    end)
    c:SetScript("OnLeave", function(self)
        self.isHovered = false
        GameTooltip:Hide()
    end)
    c:SetScript("OnClick", function(self)
        if not self.rec then return end
        PlayClick()
        if _G.IsModifiedClick and _G.IsModifiedClick("CHATLINK") then
            LinkItemToChat(self.rec.entry)
            return
        end
        U.selectedID = self.rec.entry.id
        U.srcOffset = 0
        PaintCards()
    end)
    c:Hide()
    return c
end

'''
repl("local function CreateItemCard(cat, F)", "local function BuildCatalogPanel(art)", CARD)

# ---------------- Rail + Strip (inserted before BuildCatalogPanel) ----------------
RAIL = r'''local RAIL_ICONS = {
    all = 1, fav = 1, weapon = 6, armor = 2, acc = 7, cons = 8,
    recipe = 9, mats = 8, container = 4, quest = 9, key = 8, misc = 1,
}

local function BuildCategoryRail(cat, F)
    local r = CreateFrame("Frame", nil, cat)
    r:SetSize(134, 548)
    U.rail = r
    local hdr = H.Txt(r, F.CB, 9, C.GOLD_HI)
    hdr:SetPoint("TOPLEFT", 6, 0)
    hdr:SetText("CATEGORIAS")

    U.railRows = {
        { key = "fav", label = "Salvos", special = true },
        { key = "all", label = "Todas", special = true },
    }
    local Cats = Azaath.ItemCats
    if Cats then
        for _, n in ipairs(Cats.TREE) do
            U.railRows[#U.railRows + 1] = { key = n.key, node = n }
        end
    end

    for i, row in ipairs(U.railRows) do
        local b = CreateFrame("Button", nil, r)
        b:SetSize(126, 40)
        b:SetPoint("TOPLEFT", 4, -16 - (i - 1) * 42)
        b.selBg = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        b.selBg:SetAllPoints()
        b.selBg:SetColorTexture(0.90, 0.76, 0.48, 0.13)
        b.selBg:Hide()
        b.bar = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.bar:SetPoint("TOPLEFT", 0, 0)
        b.bar:SetPoint("BOTTOMLEFT", 0, 0)
        b.bar:SetWidth(2)
        b.bar:SetColorTexture(0.90, 0.76, 0.48, 0.95)
        b.bar:Hide()
        b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
        b.icon:SetSize(26, 26)
        b.icon:SetPoint("LEFT", 8, 0)
        if row.key == "fav" then
            H.SkillIconTex(b.icon, "star", 6)
        else
            H.DropCatIconTex(b.icon, RAIL_ICONS[row.key] or 1)
        end
        b.label = H.Txt(b, F.B, 9, C.TEXT_HI)
        b.label:SetPoint("LEFT", 42, 0)
        b.label:SetWidth(60)
        b.count = H.Txt(b, F.CB, 8.5, C.MUTED, "RIGHT")
        b.count:SetPoint("RIGHT", -6, 0)
        b.key = row.key
        b:SetScript("OnClick", function(self)
            PlayClick()
            U.cat = self.key
            U.offset = 0
            M:Refresh()
        end)
        row.btn = b
    end
end

local function BuildSubStrip(cat, F)
    local st = CreateFrame("Frame", nil, cat)
    st:SetSize(1144, 32)
    U.strip = st
    U.stripPath = H.Txt(st, F.CB, 12, C.CYAN)
    U.stripPath:SetPoint("LEFT", 0, 0)
    U.stripPath:SetWidth(190)
    U.stripChips = {}
    for i = 1, 12 do
        local b = H.Pill(st, 80, 26, "", 10.5, C.TEXT_HI, "PillN")
        b:SetScript("OnClick", function(self)
            if not self.key then return end
            PlayClick()
            U.cat = self.key
            U.offset = 0
            M:Refresh()
        end)
        b:Hide()
        U.stripChips[i] = b
    end
end

local function PaintRail()
    if not U.railRows then return end
    local Cats = Azaath.ItemCats
    local idr = Azaath:GetModule("ItemDrops")
    local pt = not (idr and idr.IsPt) or idr:IsPt()
    for _, row in ipairs(U.railRows) do
        local b = row.btn
        local label = row.special and row.label or (row.node and Cats.Label(row.node, pt)) or row.label
        b.label:SetText(Azaath.Upper(label))
        local n = (U.counts and U.counts[row.key]) or 0
        b.count:SetText(n > 0 and tostring(n) or "")
        local on = U.cat == row.key
        if not on and row.node and Cats then
            local s = Cats.byKey[U.cat]
            while s do
                if s == row.node then on = true break end
                s = s.parent
            end
        end
        b.selBg:SetShown(on)
        b.bar:SetShown(on)
        local col = on and C.GOLD_HI or C.TEXT_HI
        b.label:SetTextColor(col[1], col[2], col[3])
        b.icon:SetVertexColor(on and 1 or 0.82, on and 1 or 0.82, on and 1 or 0.82, 1)
    end
end

local function PaintStrip()
    if not U.strip then return end
    local Cats = Azaath.ItemCats
    local idr = Azaath:GetModule("ItemDrops")
    local pt = not (idr and idr.IsPt) or idr:IsPt()
    local node = Cats and Cats.byKey[U.cat]
    local path = {}
    local s = node
    while s do
        table.insert(path, 1, Cats.Label(s, pt))
        s = s.parent
    end
    U.stripPath:SetText(U.cat == "fav" and "Itens salvos"
        or (#path > 0 and table.concat(path, "  ›  ") or "Todas as categorias"))

    local chips = {}
    if node and U.cat ~= "all" and U.cat ~= "fav" then
        if node.parent then chips[#chips + 1] = { key = node.parent.key, label = "‹ Voltar" } end
        local list = (node.kids and #node.kids > 0 and node.kids) or (node.parent and node.parent.kids) or nil
        if list then
            for _, k in ipairs(list) do
                if (U.counts[k.key] or 0) > 0 or k == node then
                    chips[#chips + 1] = { key = k.key, node = k }
                end
            end
        end
    end

    local x = 200
    for i = 1, #U.stripChips do
        local b = U.stripChips[i]
        local ch = chips[i]
        if ch then
            local lbl = ch.label or (Cats.Label(ch.node, pt) .. "  " .. (U.counts[ch.key] or 0))
            b.key = ch.key
            b.label:SetText(lbl)
            local w = max(70, b.label:GetStringWidth() + 22)
            b:SetWidth(w)
            b:ClearAllPoints()
            b:SetPoint("LEFT", U.strip, x, 0)
            b:Show()
            b:SetActiveState(U.cat == ch.key, C.GOLD)
            x = x + w + 6
        else
            b:Hide()
        end
    end
end

'''
a = s.index("local function BuildCatalogPanel(art)")
s = s[:a] + RAIL + s[a:]

# ---------------- call rail/strip instead of old tree ----------------
s = s.replace("    BuildCategoryTree(cat, F)\n", "    BuildCategoryRail(cat, F)\n    BuildSubStrip(cat, F)\n")

# ---------------- Refresh: paint rail/strip ----------------
s = s.replace("    PaintTree()\n", "    PaintRail()\n    PaintStrip()\n")

# ---------------- PaintCards text for vertical card ----------------
s = s.replace(
    '''            local parts = {}
            if slotStr ~= "" then parts[#parts + 1] = slotStr end
            if ilvl > 0 then parts[#parts + 1] = "|cffe6c785iLvl " .. ilvl .. "|r" end
            if req > 1 then parts[#parts + 1] = "|cffe6c785Nível " .. req .. "|r" end
            c.sub:SetText(table.concat(parts, "  ·  "))''',
    '''            c.sub:SetText(slotStr)
            c.stats:SetText(ilvl > 0 and ("iLvl " .. ilvl .. (req > 1 and ("  ·  Nv. " .. req) or "")) or "")''')

s = s.replace(
    '''            local fb = FormatFallbackStats(it.stats, true)
            if not fb and it.craft then
                fb = format("Ofício: %s (%d)", it.craft.prof or "Ofício", it.craft.skill or 0)
            end
            c.stats:SetText(fb or "Passe o mouse para ver atributos")
''', "")

s = s.replace('            c.src:SetText("· " .. srcLoc)', '            c.src:SetText((src and src.name) or "")')

io.open(p, "w", encoding="utf-8").write(s)
print("ok", len(s))
