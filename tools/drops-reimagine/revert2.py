import io, sys

p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()
fails = []

def rep(old, new, n=1):
    global s
    if s.count(old) < n:
        fails.append(old[:90].replace("\n", "\\n"))
        return
    s = s.replace(old, new, n)

# codex texture back
rep('"DropCodexClean"', '"DropCodexOuro"', 4)

# remove codex shadow
rep('''    local cshadow = codex:CreateTexture(nil, "BACKGROUND", nil, -1)
    cshadow:SetPoint("TOPLEFT", -10, 10)
    cshadow:SetPoint("BOTTOMRIGHT", 10, -10)
    cshadow:SetTexture(SHEET_MEDIA .. "CardShadow")
    cshadow:SetAlpha(0.9)

''', '')

# name + plaque
rep('''    d.name = H.Txt(body, F.CB, 20, C.CREAM, "CENTER")
    d.name:SetPoint("TOP", codex, "TOP", 0, -252)
    d.name:SetWidth(AW - 64)''', '''    local plaqueBox = CreateFrame("Frame", nil, body)
    plaqueBox:SetSize(306, 26)
    plaqueBox:SetPoint("TOP", codex, "TOP", 0, -246)
    d.plaque = H.Txt(plaqueBox, F.CB, 11.5, C.GOLD_HI, "CENTER")
    d.plaque:SetPoint("CENTER")
    d.plaque:SetWidth(284)

    d.name = H.Txt(body, F.CB, 18, C.CREAM, "CENTER")
    d.name:SetPoint("TOP", codex, "TOP", 0, -290)
    d.name:SetWidth(AW - 72)''')

rep('    local rcy = -372', '    local rcy = -362')
rep('    d.favBtn = H.Pill(body, 104, 30, "SALVAR", 12, C.GOLD_HI, "PillN")',
    '    d.favBtn = H.Pill(body, 96, 28, "SALVAR", 11, C.GOLD_HI, "PillN")')

rep('''    local tagY = -430
    d.tagQual = H.Pill(body, 100, 28, "", 12, C.CREAM, "PillN"); d.tagQual:EnableMouse(false)
    d.tagIlvl = H.Pill(body, 96, 28, "", 12, C.GOLD_HI, "PillN"); d.tagIlvl:EnableMouse(false)
    d.tagReq  = H.Pill(body, 128, 28, "", 12, C.CYAN, "PillA"); d.tagReq:EnableMouse(false)''',
'''    local tagY = -420
    d.tagQual = H.Pill(body, 96, 25, "", 11, C.CREAM, "PillN"); d.tagQual:EnableMouse(false)
    d.tagIlvl = H.Pill(body, 90, 25, "", 11, C.GOLD_HI, "PillN"); d.tagIlvl:EnableMouse(false)
    d.tagReq  = H.Pill(body, 118, 25, "", 11, C.CYAN, "PillA"); d.tagReq:EnableMouse(false)''')

rep('    local stY = -472', '    local stY = -462')
rep('    local stHdr = H.Txt(body, F.CB, 13, C.GOLD_HI)', '    local stHdr = H.Txt(body, F.CB, 12, C.GOLD_HI)')
rep('    d.cmpDelta = H.Txt(body, F.CB, 12.5, C.GREEN, "RIGHT")', '    d.cmpDelta = H.Txt(body, F.CB, 11.5, C.GREEN, "RIGHT")')
rep('    statBox:SetSize(W0, 140)', '    statBox:SetSize(W0, 148)')
rep('    d.statsText = H.Txt(statBox, F.B, 13.5, C.CREAM)', '    d.statsText = H.Txt(statBox, F.B, 12, C.CREAM)')

rep('    local srY = -646', '    local srY = -636')
rep('    local srHdr = H.Txt(body, F.CB, 13, C.CYAN)', '    local srHdr = H.Txt(body, F.CB, 12, C.CYAN)')
rep('    d.srcCount = H.Txt(body, F.CB, 12.5, C.MUTED, "RIGHT")', '    d.srcCount = H.Txt(body, F.CB, 11.5, C.MUTED, "RIGHT")')

# source row
rep('''    sr.name = H.Txt(sr, F.CB, 14, C.CREAM)
    sr.name:SetPoint("TOPLEFT", 58, -13)
    sr.name:SetWidth(W0 - 134)

    sr.loc = H.Txt(sr, F.B, 12.5, C.TEXT_HI)
    sr.loc:SetPoint("BOTTOMLEFT", 58, 11)''', '''    sr.name = H.Txt(sr, F.CB, 13, C.CREAM)
    sr.name:SetPoint("TOPLEFT", 58, -14)
    sr.name:SetWidth(W0 - 134)

    sr.loc = H.Txt(sr, F.B, 11.5, C.TEXT_HI)
    sr.loc:SetPoint("BOTTOMLEFT", 58, 13)''')
rep('''    pf:SetSize(56, 22)
    pf:SetPoint("TOPRIGHT", -12, -7)
    sr.pctPill = H.Skin(pf, "PillN", 22 / 44, "BACKGROUND", 2)
    sr.pctText = H.Txt(pf, F.CB, 11.5, C.GOLD_HI, "CENTER")''', '''    pf:SetSize(52, 20)
    pf:SetPoint("TOPRIGHT", -12, -8)
    sr.pctPill = H.Skin(pf, "PillN", 20 / 44, "BACKGROUND", 2)
    sr.pctText = H.Txt(pf, F.CB, 10.5, C.GOLD_HI, "CENTER")''')
rep('    local mapBtn = H.Pill(sr, 128, 24, "MARCAR NO MAPA", 10.5, { 1, 1, 1 }, "PillA")',
    '    local mapBtn = H.Pill(sr, 122, 22, "MARCAR NO MAPA", 9.5, { 1, 1, 1 }, "PillA")')
rep('        b.label = H.Txt(b, F.CB, 12.5, txtCol, "CENTER")', '        b.label = H.Txt(b, F.CB, 11.5, txtCol, "CENTER")')

# UpdateDetail plaque
rep('''    local dispName = ItemName(entry, meta)''', '''    local plaque = (meta.subType and meta.subType ~= "" and meta.slot and meta.slot ~= "")
        and (Azaath.Upper(meta.subType) .. "  ·  " .. Azaath.Upper(meta.slot))
        or (meta.slot and Azaath.Upper(meta.slot))
        or (meta.type and Azaath.Upper(meta.type))
        or ("RELÍQUIA #" .. entry.id)
    d.plaque:SetText(plaque)

    local dispName = ItemName(entry, meta)''')

# filters/fonts
rep('    local title = H.Txt(cat, F.C, 26, C.GOLD_HI)', '    local title = H.Txt(cat, F.C, 24, C.GOLD_HI)')
rep('    U.breadcrumb = H.Txt(cat, F.CB, 15, C.CYAN)', '    U.breadcrumb = H.Txt(cat, F.CB, 14, C.CYAN)')
rep('    U.countText = H.Txt(cat, F.CB, 14, C.GOLD, "RIGHT")', '    U.countText = H.Txt(cat, F.CB, 13, C.GOLD, "RIGHT")')
rep('    sb:SetFont(F.B, 14, "")', '    sb:SetFont(F.B, 13, "")')
rep('    local ph = H.Txt(sb, F.B, 13, C.MUTED)', '    local ph = H.Txt(sb, F.B, 12, C.MUTED)')
rep('    local zBtn = H.Pill(cat, 168, 32, "Todo o Mundo", 13, C.CREAM, "PillN")', '    local zBtn = H.Pill(cat, 168, 32, "Todo o Mundo", 12, C.CREAM, "PillN")')
rep('        local b = H.Pill(cat, 90, 30, d.text, 12.5, C.TEXT_HI, "PillN")', '        local b = H.Pill(cat, 90, 30, d.text, 11.5, C.TEXT_HI, "PillN")')
rep('    local lvlLbl = H.Txt(cat, F.CB, 12.5, C.GOLD_HI)', '    local lvlLbl = H.Txt(cat, F.CB, 11.5, C.GOLD_HI)')
rep('        local b = H.Pill(cat, 64, 26, d.text, 12.5, C.TEXT_HI, "PillN")', '        local b = H.Pill(cat, 64, 26, d.text, 11.5, C.TEXT_HI, "PillN")')
rep('    U.qualLabel = H.Txt(cat, F.CB, 12.5, C.GOLD_HI, "RIGHT")', '    U.qualLabel = H.Txt(cat, F.CB, 11.5, C.GOLD_HI, "RIGHT")')
rep('        local b = H.Pill(cat, 84, 26, d.text, 12.5, d.col, "PillN")', '        local b = H.Pill(cat, 84, 26, d.text, 11.5, d.col, "PillN")')
rep('            r.label:SetFont(top and U.fonts.CB or U.fonts.B, top and 14.5 or 13.5, "")',
    '            r.label:SetFont(top and U.fonts.CB or U.fonts.B, top and 13.5 or 12.5, "")')

# v3 markers
rep('    title:SetText("RELICÁRIO DE AZAATH · v3")', '    title:SetText("RELICÁRIO DE AZAATH")')
rep('''    if _G.DEFAULT_CHAT_FRAME then
        _G.DEFAULT_CHAT_FRAME:AddMessage("|cff6fe3ff[AzaathUI]|r Drops: camada visual v3 carregada.")
    end
    if _G.AzaathUIDB then _G.AzaathUIDB.__dropsV3 = true end
''', '')

if fails:
    print("FALHAS:")
    for f in fails: print(" -", f)
    sys.exit(1)
io.open(p, "w", encoding="utf-8").write(s)
print("ok")
