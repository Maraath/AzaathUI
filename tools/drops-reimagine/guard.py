import io
p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()
s = s.replace("    PaintRail()\n    PaintStrip()\n    U.lastList = list or {}", "    if PaintRail then PaintRail() end\n    if PaintStrip then PaintStrip() end\n    U.lastList = list or {}", 1)
io.open(p, "w", encoding="utf-8").write(s)
print("ok")
