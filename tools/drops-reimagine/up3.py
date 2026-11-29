import io, re
p = r"D:\ProjectAzaath\tools\drops-reimagine\card_v3.html"
s = io.open(p, encoding="utf-8").read()
s = s.replace('background:url(assets/DropCodexOuro.png) 0 0/448px 928px no-repeat;z-index:1', 'background:url(assets/codex_card.png) 0 0/448px 928px no-repeat;z-index:1')
# remove veil div
s = s.replace('  <div class="veil"></div>\n', '')
# name plate bigger
s = s.replace('font-family:Cinzel;font-size:15px;line-height:17px;color:#2a1a08;text-shadow:0 1px 0 rgba(255,235,185,.35)', 'font-family:Cinzel;font-size:16px;line-height:18px;color:#2b1a06;text-shadow:0 1px 0 rgba(255,240,200,.45),0 -1px 0 rgba(0,0,0,.30)')
# positions
for a,b in [
 ('.itype{position:absolute;left:30px;right:30px;top:306px', '.itype{position:absolute;left:30px;right:30px;top:308px'),
 ('.tags{position:absolute;left:0;right:0;top:330px', '.tags{position:absolute;left:0;right:0;top:332px'),
 ('.stats{top:374px}', '.stats{top:386px}'),
 ('.sources{top:540px}', '.sources{top:552px}'),
 ('.lore{position:absolute;left:38px;right:38px;top:738px', '.lore{position:absolute;left:38px;right:38px;top:740px'),
 ('.meta{position:absolute;left:34px;right:34px;top:792px', '.meta{position:absolute;left:34px;right:34px;top:794px'),
 ('.actions{position:absolute;left:26px;right:26px;bottom:24px', '.actions{position:absolute;left:26px;right:26px;bottom:52px'),
]:
    s = s.replace(a,b)
io.open(p,"w",encoding="utf-8").write(s)
print("ok")
