# Recorta os glifos de SkillsIcons (silhuetas brancas) para as categorias.
import os
from PIL import Image

A = r"D:\ProjectAzaath\tools\drops-reimagine\assets"
OUT = r"D:\ProjectAzaath\tools\drops-museum\art"
im = Image.open(os.path.join(A, "SkillsIcons.png")).convert("RGBA")
CELL = 128
ORDER = ["sword", "great", "dagger", "axe", "axe2", "mace", "mace2", "bow",
         "gun", "thrown", "fist", "shield", "spear", "staff", "crossbow", "wand",
         "claw", "pick", "pan", "hook", "cross", "flask", "hammer", "leaf",
         "needle", "gear", "crystal", "hide", "key", "horseshoe", "book", "armor", "star"]
WANT = {"todos": "star", "armas": "sword", "armaduras": "armor", "acessorios": "horseshoe",
        "consumiveis": "flask", "receitas": "book", "materiais": "crystal", "bolsas": "hide",
        "missoes": "hook", "chaves": "key", "diversos": "gear"}
for name, glyph in WANT.items():
    i = ORDER.index(glyph)
    col, row = i % 8, i // 8
    cell = im.crop((col * CELL, row * CELL, col * CELL + CELL, row * CELL + CELL))
    bbox = cell.split()[3].getbbox()
    cell = cell.crop(bbox)
    cell.save(os.path.join(OUT, f"g_{name}.png"))
    print(f"g_{name} <- {glyph}", cell.size)
