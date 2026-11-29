import io
p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()
s = s.replace('            b:SetWidth(w)\n            b:ClearAllPoints()', '            b:SetWidth(w)\n            b.label:SetWidth(w - 16)\n            b:ClearAllPoints()')
s = s.replace('    c.src = H.Txt(c, F.B, 11, C.TEXT_HI)\n', '    c.src = H.Txt(c, F.B, 11, C.TEXT_HI)\n    c.src:SetWordWrap(false)\n')
io.open(p, "w", encoding="utf-8").write(s)
print("ok")
