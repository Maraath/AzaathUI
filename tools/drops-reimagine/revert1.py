import io, sys

p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()
fails = []

def rep(old, new, n=1):
    global s
    c = s.count(old)
    if c < n:
        fails.append(old[:80].replace("\n", "\\n"))
        return
    s = s.replace(old, new, n)

def repl_func(start, end, new):
    global s
    a = s.find(start); b = s.find(end, a)
    if a < 0 or b < 0:
        fails.append("FUNC " + start)
        return
    s = s[:a] + new + s[b:]

RELAYOUT = r'''local function RelayoutCatalog()
    local cat = U.catPanel
    if not cat then return end

    local tryOn = U.showTryOn
    local W_CAT = tryOn and 946 or 1346
    local W0    = W_CAT - 52
    local X0    = 26

    cat:SetSize(W_CAT, 950)
    if U.breadcrumb then U.breadcrumb:SetWidth(max(120, W_CAT - 540)) end
    if U.tryOnStage then U.tryOnStage:SetShown(tryOn) end

    -- Nível 1: Busca + Zona + 5 Origens
    local searchW = tryOn and 262 or 458
    local zoneW   = tryOn and 130 or 168
    local origWs  = tryOn and { 94, 92, 114, 76, 68 } or { 114, 112, 134, 96, 86 }
    U.searchBox:SetSize(searchW, 34)
    U.zoneBtn:SetSize(zoneW, 32)
    U.zoneBtn.label:SetWidth(zoneW - 14)

    local ox = X0 + searchW + 10 + zoneW + 12
    local availO = X0 + W0 - ox
    local sumO = 0
    for _, w in ipairs(origWs) do sumO = sumO + w end
    local gapO = floor((availO - sumO) / (#origWs - 1))
    for i, b in ipairs(U.btns.origin) do
        b:SetSize(origWs[i], 30)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cat, "TOPLEFT", ox, -63)
        ox = ox + origWs[i] + gapO
    end

    -- Nível 2: Nível (esquerda) + Raridade (direita)
    local lx = X0 + 54
    for _, b in ipairs(U.btns.level) do
        local bw = b.baseW + (tryOn and 0 or 10)
        b:SetSize(bw, 26)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cat, "TOPLEFT", lx, -106)
        lx = lx + bw + (tryOn and 5 or 8)
    end

    local qx = X0 + W0
    for i = #U.btns.qual, 1, -1 do
        local b = U.btns.qual[i]
        local bw = b.baseW + (tryOn and 0 or 10)
        qx = qx - bw
        b:SetSize(bw, 26)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", cat, "TOPLEFT", qx, -106)
        qx = qx - (tryOn and 6 or 8)
    end
    U.qualLabel:ClearAllPoints()
    U.qualLabel:SetPoint("RIGHT", U.btns.qual[1], "LEFT", -8, 0)

    -- Árvore de categorias (esquerda) + grade de cartas (direita)
    local gy = -160
    U.tree:ClearAllPoints()
    U.tree:SetPoint("TOPLEFT", cat, "TOPLEFT", X0, gy)
    local GX = X0 + TREE_W + 16
    local cols = tryOn and 2 or 3
    U.cols = cols
    U.visibleCards = cols * 4
    local gridW = X0 + W0 - GX - 14
    local gapX, gapY = 12, 12
    local cardW = floor((gridW - (cols - 1) * gapX) / cols)
    local cardH = 166

    for i = 1, MAX_CARDS do
        local c = U.cards[i]
        if i <= U.visibleCards then
            local col, row = (i - 1) % cols, floor((i - 1) / cols)
            c:SetSize(cardW, cardH)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", cat, "TOPLEFT", GX + col * (cardW + gapX), gy - row * (cardH + gapY))
            c.title:SetWidth(cardW - 100)
            c.sub:SetWidth(cardW - 100)
            c.stats:SetWidth(cardW - 100)
            c.forceAnimDirty = true
        else
            c:Hide()
        end
    end

    U.scrollTrack:ClearAllPoints()
    U.scrollTrack:SetPoint("TOPLEFT", cat, "TOPLEFT", X0 + W0 - 6, gy)
    U.scrollTrack:SetSize(5, 4 * cardH + 3 * gapY)
end

'''
repl_func("local function RelayoutCatalog()", "local function PaintCards()", RELAYOUT)

# ---- CreateItemCard visuals back to pre-V3 ----
rep('    c:SetSize(277, 224)', '    c:SetSize(416, 152)')
rep('''    c.shadow = c:CreateTexture(nil, "BACKGROUND", nil, -2)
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
''', '''    c.bg = c:CreateTexture(nil, "BACKGROUND", nil, 0)
    c.bg:SetPoint("TOPLEFT", 4, -4)
    c.bg:SetPoint("BOTTOMRIGHT", -4, 4)
    Azaath.Gradient(c.bg, "VERTICAL", 0.024, 0.054, 0.118, 0.96, 0.048, 0.104, 0.205, 0.96)
''')
rep('    c.footBg:SetPoint("BOTTOMLEFT", 8, 8)\n    c.footBg:SetPoint("BOTTOMRIGHT", -8, 8)\n    c.footBg:SetHeight(46)',
    '    c.footBg:SetPoint("BOTTOMLEFT", 6, 5)\n    c.footBg:SetPoint("BOTTOMRIGHT", -6, 5)\n    c.footBg:SetHeight(38)')
rep('    c.sheen:SetHeight(22)', '    c.sheen:SetHeight(24)')
rep('    c.rarityGlow:SetSize(150, 150)\n    c.rarityGlow:SetPoint("TOP", 0, 2)',
    '    c.rarityGlow:SetSize(130, 130)\n    c.rarityGlow:SetPoint("TOPLEFT", -18, 12)')
rep('''    c.selRim = c:CreateTexture(nil, "BORDER", nil, 2)
    c.selRim:SetAllPoints()
    c.selRim:SetTexture(SHEET_MEDIA .. "CardRim")
    c.selRim:SetVertexColor(C.CYAN[1], C.CYAN[2], C.CYAN[3], 1)
    c.selRim:SetAlpha(0)
    c.activeSkin = { SetAlpha = function(_, a) c.selRim:SetAlpha(a) end }
''', '''    c.skin = H.Skin(c, "DropWide", 0.48, "BORDER", 1)
    c.skin:SetCenterAlpha(0)
    c.skin:SetColor(1, 1, 1, 0.96)

    c.activeSkin = H.Skin(c, "WideA", 0.56, "BORDER", 2)
    c.activeSkin:SetCenterAlpha(0.10)
    c.activeSkin:SetAlpha(0)
''')
rep('    c.rarityBar:SetPoint("TOPLEFT", 7, -14)\n    c.rarityBar:SetPoint("BOTTOMLEFT", 7, 54)',
    '    c.rarityBar:SetPoint("TOPLEFT", 6, -12)\n    c.rarityBar:SetPoint("BOTTOMLEFT", 6, 12)')
rep('    c.med = H.CircleIcon(c, 58, 76, "bezel", true)\n    c.med:SetPoint("TOP", 0, -10)',
    '    c.med = H.CircleIcon(c, 46, 62, "bezel", true)\n    c.med:SetPoint("TOPLEFT", 16, -18)')
rep('''    c.badgePill = CreateFrame("Frame", nil, c)
    c.badgePill:SetSize(84, 20)
    c.badgePill:Hide()
''', '''    c.badgePill = CreateFrame("Frame", nil, c)
    c.badgePill:SetSize(84, 20)
    c.badgePill:SetPoint("TOPRIGHT", -14, -17)
    H.Skin(c.badgePill, "PillN", 20 / 44, "BACKGROUND", 1):SetColor(0.88, 0.76, 0.48, 0.90)
    c.badge = H.Txt(c.badgePill, F.CB, 11.5, C.GOLD_HI, "CENTER")
    c.badge:SetPoint("CENTER")
''')
rep('''    c.title = H.Txt(c, F.CB, 15.5, C.CREAM, "CENTER")
    c.title:SetPoint("TOP", 0, -92)
    c.title:SetWidth(245)
    c.title:SetWordWrap(true)''', '''    c.title = H.Txt(c, F.CB, 16, C.CREAM)
    c.title:SetPoint("TOPLEFT", 86, -16)
    c.title:SetWordWrap(true)''')
rep('''    c.sub = H.Txt(c, F.B, 11.5, { 0.80, 0.78, 0.70 }, "CENTER")
    c.sub:SetPoint("TOP", 0, -132)
    c.sub:SetWidth(240)

    c.stats = H.Txt(c, F.CB, 11.5, C.GOLD_HI, "CENTER")
    c.stats:SetPoint("TOP", 0, -148)
    c.stats:SetWidth(240)
''', '''    c.sub = H.Txt(c, F.B, 12.5, { 0.80, 0.78, 0.70 })
    c.sub:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -5)

    c.stats = H.Txt(c, F.B, 13, C.GREEN)
    c.stats:SetPoint("TOPLEFT", c.sub, "BOTTOMLEFT", 0, -6)
    c.stats:SetWordWrap(true)
    if c.stats.SetMaxLines then c.stats:SetMaxLines(2) end
''')
rep('    sep:SetPoint("BOTTOMLEFT", 16, 54)\n    sep:SetPoint("BOTTOMRIGHT", -16, 54)', '    sep:SetPoint("BOTTOMLEFT", 14, 43)\n    sep:SetPoint("BOTTOMRIGHT", -14, 43)')
rep('    c.pctFrame:SetPoint("BOTTOMRIGHT", -12, 16)', '    c.pctFrame:SetPoint("BOTTOMRIGHT", -14, 11)')
rep('    c.tag = H.Txt(c, F.CB, 11, C.CYAN)\n    c.tag:SetPoint("BOTTOMLEFT", 14, 28)', '    c.tag = H.Txt(c, F.CB, 11.5, C.CYAN)\n    c.tag:SetPoint("BOTTOMLEFT", 18, 16)')
rep('''    c.src = H.Txt(c, F.B, 11, C.TEXT_HI)
    c.src:SetWordWrap(false)
    c.src:SetPoint("BOTTOMLEFT", 14, 12)
    c.src:SetPoint("RIGHT", c.pctFrame, "LEFT", -6, 0)
''', '''    c.src = H.Txt(c, F.B, 12.5, C.TEXT_HI)
    c.src:SetPoint("LEFT", c.tag, "RIGHT", 6, 0)
    c.src:SetPoint("RIGHT", c.pctFrame, "LEFT", -8, 0)
''')
rep('    c.favBtn:SetPoint("TOPRIGHT", -8, -8)', '    c.favBtn:SetPoint("TOPRIGHT", -10, -10)')

# ---- PaintCards back ----
rep('''            c.sub:SetText(slotStr)
            c.stats:SetText(ilvl > 0 and ("iLvl " .. ilvl .. (req > 1 and ("  ·  Nv. " .. req) or "")) or "")
''', '''            local parts = {}
            if slotStr ~= "" then parts[#parts + 1] = slotStr end
            if ilvl > 0 then parts[#parts + 1] = "|cffe6c785iLvl " .. ilvl .. "|r" end
            if req > 1 then parts[#parts + 1] = "|cffe6c785Nível " .. req .. "|r" end
            c.sub:SetText(table.concat(parts, "  ·  "))

            local fb = FormatFallbackStats(it.stats, true)
            if not fb and it.craft then
                fb = format("Ofício: %s (%d)", it.craft.prof or "Ofício", it.craft.skill or 0)
            end
            c.stats:SetText(fb or "Passe o mouse para ver atributos")
''')
rep('            c.src:SetText((src and src.name) or "")', '            c.src:SetText("· " .. srcLoc)')
rep('''            if sel then
                c.fillSel:SetAlpha(0.24)
                c.rim:SetVertexColor(C.CYAN[1], C.CYAN[2], C.CYAN[3], 1)
            else
                c.fillSel:SetAlpha(0)
                c.rim:SetVertexColor(0.75, 0.82, 0.88, 0.85)
            end''', '''            if sel then
                Azaath.Gradient(c.bg, "VERTICAL", 0.024, 0.068, 0.112, 0.98, 0.072, 0.184, 0.258, 0.98)
            else
                Azaath.Gradient(c.bg, "VERTICAL", 0.015, 0.036, 0.062, 0.96, 0.044, 0.102, 0.158, 0.96)
            end''')

# ---- BuildCatalogPanel / Refresh / rail removal ----
rep('    BuildCategoryRail(cat, F)\n    BuildSubStrip(cat, F)\n', '    BuildCategoryTree(cat, F)\n')
rep('''    if PaintRail then PaintRail() end
    if PaintStrip then PaintStrip() end
    U.lastList = list or {}''', '''    PaintTree()
    U.lastList = list or {}''')
rep('local PaintRail, PaintStrip\n\n', '')
rep('''        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintRail()
    PaintStrip()''', '''        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintTree()''')
# remove the rail/strip block
a = s.find("local RAIL_ICONS = {")
b = s.find("local function BuildCatalogPanel(art)", a)
if a >= 0 and b >= 0:
    s = s[:a] + s[b:]
else:
    fails.append("RAIL BLOCK")

if fails:
    print("FALHAS:")
    for f in fails: print(" -", f)
    sys.exit(1)
io.open(p, "w", encoding="utf-8").write(s)
print("ok")
