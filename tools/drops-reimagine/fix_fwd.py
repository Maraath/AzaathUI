import io
p = r"D:\ProjectAzaath\AzaathUI\Modules\SheetDrops.lua"
s = io.open(p, encoding="utf-8").read()
s = s.replace("function M:Refresh()", "local PaintRail, PaintStrip\n\nfunction M:Refresh()", 1)
s = s.replace("local function PaintRail()", "PaintRail = function()", 1)
s = s.replace("local function PaintStrip()", "PaintStrip = function()", 1)
s = s.replace('    sep:SetPoint("BOTTOMLEFT", 16, 48)\n    sep:SetPoint("BOTTOMRIGHT", -16, 48)', '    sep:SetPoint("BOTTOMLEFT", 16, 54)\n    sep:SetPoint("BOTTOMRIGHT", -16, 54)')
s = s.replace('    c.rarityBar:SetPoint("BOTTOMLEFT", 7, 50)', '    c.rarityBar:SetPoint("BOTTOMLEFT", 7, 54)')
io.open(p, "w", encoding="utf-8").write(s)
print("ok")
