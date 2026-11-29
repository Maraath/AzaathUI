# Extrai grupos reais (chefe -> itens) do ItemDrops do addon para o mock do conceito.
import io, re, json, collections

P = r"D:\ProjectAzaath\AzaathUI\Data\Quests\ItemDrops.lua"
s = io.open(P, encoding="utf-8").read()


def block(name):
    m = re.search(r"Azaath\." + name + r" = \[\[(.*?)\]\]", s, re.S)
    return m.group(1) if m else ""


src = block("ItemDropsSrcRaw")
raw = block("ItemDropsRaw")
sources = {}
for line in src.split("\n"):
    f = line.split("\t")
    if len(f) >= 6 and f[0]:
        sources[f[0]] = {"name": f[1], "map": f[5]}

items = []
for line in raw.split("\n"):
    f = line.split("\t")
    if len(f) < 11 or not re.match(r"^\d+$", f[0]):
        continue
    try:
        iid = int(f[0]); q = int(f[1]); il = int(f[3]); name = f[8]; srcs = f[10]
    except Exception:
        continue
    if q < 3:
        continue
    best = None
    for tok in srcs.split(","):
        mm = re.match(r"^([^:]+):([\d.]+)$", tok)
        if not mm:
            continue
        key, ch = mm.group(1), float(mm.group(2))
        sm = sources.get(key)
        if sm and key.startswith("n"):
            if best is None or ch > best[1]:
                best = (sm["name"], ch, sm["map"])
    if best:
        items.append(dict(id=iid, q=q, ilvl=il, name=name,
                          boss=best[0], chance=best[1], map=best[2]))

by = collections.defaultdict(list)
for it in items:
    by[it["boss"]].append(it)

# chefes de raid/dungeon com bastante loot épico
want = ["Onyxia", "Hakkar", "Ragnaros", "Nefarian", "C'Thun", "Sapphiron",
        "Kel'Thuzad", "Illidan", "Arthas", "Anub'Rekhan", "Patchwerk", "Loatheb",
        "Instructor Razuvious", "Grobbulus", "Gluth", "Thaddius", "Gothik",
        "Four Horsemen", "Maexxna", "Heigan", "Noth", "Faerlina"]
out = {}
for b, lst in by.items():
    if any(w.lower() in b.lower() for w in want):
        lst = [x for x in lst if x["q"] >= 4]
        if len(lst) < 3:
            continue
        lst.sort(key=lambda x: -x["chance"])
        out[b] = lst[:6]

rank = sorted(out.items(), key=lambda kv: -len(kv[1]))
with io.open(r"D:\ProjectAzaath\tools\drops-museum\bosses.json", "w", encoding="utf-8") as fh:
    json.dump(dict(rank), fh, ensure_ascii=False, indent=1)

for b, lst in rank[:16]:
    print("==", b)
    for x in lst:
        print(f'   {x["id"]:6d} q{x["q"]} il{x["ilvl"]:3d} {x["chance"]:6.2f}%  {x["name"]}')
