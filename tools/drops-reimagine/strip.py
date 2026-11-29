import io
p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()
s = s.replace('    U.stripPath:SetWidth(190)', '    U.stripPath:SetWidth(250)')
s = s.replace('    local x = 200\n    for i = 1, #U.stripChips do', '    local x = 260\n    for i = 1, #U.stripChips do')
old = '''        if ch then
            local lbl = ch.label or (Cats.Label(ch.node, pt) .. "  " .. (U.counts[ch.key] or 0))
            b.key = ch.key
            b.label:SetText(lbl)
            local w = max(70, b.label:GetStringWidth() + 22)
            b:SetWidth(w)
            b.label:SetWidth(w - 16)
            b:ClearAllPoints()
            b:SetPoint("LEFT", U.strip, x, 0)
            b:Show()
            b:SetActiveState(U.cat == ch.key, C.GOLD)
            x = x + w + 6
        else
            b:Hide()
        end'''
new = '''        if ch then
            local lbl = ch.label or (Cats.Label(ch.node, pt) .. "  " .. (U.counts[ch.key] or 0))
            b.key = ch.key
            b.label:SetText(lbl)
            local w = max(70, b.label:GetStringWidth() + 22)
            if x + w > 1128 then
                b:Hide()
            else
                b:SetWidth(w)
                b.label:SetWidth(w - 16)
                b:ClearAllPoints()
                b:SetPoint("LEFT", U.strip, x, 0)
                b:Show()
                b:SetActiveState(U.cat == ch.key, C.GOLD)
                x = x + w + 6
            end
        else
            b:Hide()
        end'''
if old not in s: print("BLOCO NAO ENCONTRADO")
s = s.replace(old, new)
io.open(p, "w", encoding="utf-8").write(s)
print("ok")
