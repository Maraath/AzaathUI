import re, random
p = r"D:\ProjectAzaath\AzaathUI\Data\Quests\ItemDrops.lua"
txt = open(p, encoding="utf-8", errors="replace").read()
lines = txt.splitlines()
out=[]
for ln in lines:
    f = ln.split("\t")
    if len(f) < 12: continue
    if not re.fullmatch(r"\d+", f[0]): continue
    if f[1] != "4": continue
    try: lvl = int(f[3])
    except: lvl = 0
    if lvl < 58: continue
    src = f[10]
    if not src.startswith("n"): continue
    out.append((f[0], f[8], f[3], src[:40]))
print(len(out))
random.seed(7)
for row in random.sample(out, 30):
    print(" | ".join(row))
