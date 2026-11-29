import io
p=r"D:\ProjectAzaath\tools\drops-reimagine\codex_impl.html"
s=io.open(p,encoding="utf-8").read().replace(".name{position:absolute;left:32px;right:32px;top:290px", ".name{position:absolute;left:32px;right:32px;top:250px")
io.open(p,"w",encoding="utf-8").write(s)
