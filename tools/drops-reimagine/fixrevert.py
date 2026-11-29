import io
p=r"D:\ProjectAzaath\tools\drops-reimagine\revert1.py"
s=io.open(p,encoding="utf-8").read()
s=s.replace('''        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintRail()
        PaintStrip()''','''        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintRail()
    PaintStrip()''')
s=s.replace('''        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintTree()''','''        U.treeOff = max(0, U.treeOff - delta * 2)
        PaintTree()''')
io.open(p,"w",encoding="utf-8").write(s)
print("ok")
