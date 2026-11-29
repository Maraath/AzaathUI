# (Histórico) Amplia a arte do LFG para 1024x512 e grava TGA para o empacotador.
# A arte atual vem das concept arts do usuário: use dungeon-art-import.py.
# Uso: python tools/map-extract/dungeon-art-hd.py
from PIL import Image, ImageFilter, ImageEnhance
import json, os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "concept-dungeons", "artdump")
OUT = os.path.join(SRC, "hd")
os.makedirs(OUT, exist_ok=True)

manifest = json.load(open(os.path.join(SRC, "manifest.json"), encoding="utf-8"))
packed = []
for e in manifest:
    kind = e["kind"]
    if kind == "default" and e["slug"] != "default":
        continue
    im = Image.open(os.path.join(SRC, e["slug"] + ".png")).convert("RGB")
    u0, v0, u1, v1 = e["crop"]
    if (u0, v0, u1, v1) != (0, 0, 1, 1):
        box = (round(u0 * im.width), round(v0 * im.height), round(u1 * im.width), round(v1 * im.height))
        im = im.crop(box)
        want_h = round(im.width / 2)
        if im.height > want_h:
            top = (im.height - want_h) // 2
            im = im.crop((0, top, im.width, top + want_h))
    im = im.resize((1024, 512), Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(radius=2.2, percent=85, threshold=2))
    im = ImageEnhance.Contrast(im).enhance(1.05)
    im.convert("RGBA").save(os.path.join(OUT, e["slug"] + ".tga"))
    packed.append({"slug": e["slug"]})
    print("hd", e["slug"], im.size)

json.dump(packed, open(os.path.join(OUT, "pack.json"), "w", encoding="utf-8"), indent=1)
print("total", len(packed))
