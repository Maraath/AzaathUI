# Recortes de atlas para o mock (ícones de categoria, anéis, gemas).
import os
from PIL import Image

A = r"D:\ProjectAzaath\tools\drops-reimagine\assets"
OUT = r"D:\ProjectAzaath\tools\drops-museum\art"
os.makedirs(OUT, exist_ok=True)


def trim(im, pad=4):
    bbox = im.split()[3].getbbox()
    if not bbox:
        return im
    x0, y0, x1, y1 = bbox
    x0 = max(0, x0 - pad); y0 = max(0, y0 - pad)
    x1 = min(im.size[0], x1 + pad); y1 = min(im.size[1], y1 + pad)
    return im.crop((x0, y0, x1, y1))


# ---- ícones de categoria (atlas 512, 4 colunas irregulares)
cats = Image.open(os.path.join(A, "DropCategoryIcons.png")).convert("RGBA")
RECTS = [
    (0, 0, 150, 150),      # estrela / todos
    (146, 0, 282, 150),    # elmo
    (278, 0, 406, 150),    # armadura
    (400, 0, 512, 150),    # capuz de couro
    (0, 150, 146, 270),    # capuz azul (tecido)
    (144, 150, 284, 270),  # espada + machado
    (278, 150, 414, 270),  # anéis + colar
    (408, 150, 512, 270),  # cristais
    (0, 268, 132, 402),    # pergaminho
]
names = ["all", "helmet", "armor", "leather", "cloth", "weapons", "jewelry", "materials", "scroll"]
for name, r in zip(names, RECTS):
    ic = trim(cats.crop(r))
    ic.save(os.path.join(OUT, f"cat_{name}.png"))
    print("cat_" + name, ic.size)

# ---- anéis e gemas (CraftRings 1024)
rings = Image.open(os.path.join(A, "CraftRings.png")).convert("RGBA")
PIECES = {
    "rune_ring": (0, 0, 512, 512),
    "ring_gold": (648, 6, 998, 322),
    "ring_cyan": (648, 366, 902, 618),
    "gem_orange": (768, 634, 834, 706),
    "gem_blue": (832, 634, 886, 702),
    "gem_grey": (922, 634, 1002, 706),
    "star_gold": (920, 350, 1002, 434),
}
for name, r in PIECES.items():
    ic = trim(rings.crop(r), 2)
    ic.save(os.path.join(OUT, name + ".png"))
    print(name, ic.size)
