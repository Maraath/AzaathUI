# Importa as artes de masmorra (concept art com a barra de nome + logo no rodapé):
#  1. remove a barra inferior (nome + logo World of Warcraft);
#  2. recorta para 2:1 e reduz para 2048x1024 (a proporção que o addon usa);
#  3. aplica Lanczos + nitidez e grava TGA em concept-dungeons/artdump/hd.
# Depois, node tools/map-extract/dungeon-art-hd-pack.js empacota em BLP2 (DXT1).
# Uso: python tools/map-extract/dungeon-art-import.py
from PIL import Image, ImageFilter, ImageEnhance
import json, os, sys

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = sys.argv[1] if len(sys.argv) > 1 else r"C:\Users\Novo Usuario\Downloads\Artes masmorras"
OUT = os.path.join(ROOT, "concept-dungeons", "artdump", "hd")
PREV = os.path.join(ROOT, "concept-dungeons", "insp")
os.makedirs(OUT, exist_ok=True)
os.makedirs(PREV, exist_ok=True)

# arquivo de origem -> slug da textura no addon (Media/Sheet/DungeonArt)
FILES = {
    "Abismo rocha negra.jpg": "blackrockdepths",
    "a_cidade_afogada_concept_art_.jpg": "drownedcity",
    "Bastilha da presa negra.jpg": "shadowfangkeep",
    "carcere_de_ventobravo_.jpg": "thestockade",
    "Caverna Uluante.jpg": "wailingcaverns",
    "Cavernas Igneas.jpg": "ragefirechasm",
    "cidade_de_dalaran_concept_art.jpg": "cityofdalaran",
    "fortaleza_de_kroldok_.jpg": "kroldokstronghold",
    "Gládio Cruel.jpg": "diremaul",
    "gnomeregan_concept_art.jpg": "gnomeregan",
    "Gruta Bocanera.jpg": "blackmawhold",
    "Maraudon.jpg": "maraudon",
    "Minas Mortas.jpg": "deadmines",
    "monasterio_escarlate.jpg": "scarletmonastery",
    "O covil de onyxia.jpg": "onyxia",
    "O pico de Hyjal.jpg": "hyjalpast",
    "O Salão dos Thanes.jpg": "hallofthanes",
    "O terraço do moldador.jpg": "shapersterrace",
    "Pico rocha negra.jpg": "blackrockspire",
    "prisao de alcaz.jpg": "alcazprison",
    "Profundezas do tumulo.jpg": "barrowdeeps",
    "profundezas negras.jpg": "blackfathomdeeps",
    "Ruínas de Lordaeron.jpg": "ruinsoflordaeron",
    "Scolomântia.jpg": "scholomance",
    "sitio_escavacao_pantanal_.jpg": "excavationsitewetlands",
    "Stratholme.jpg": "stratholme",
    "Templo submerso.jpg": "sunkentemple",
    "ULDAMAN.jpg": "uldaman",
    "urzal_dos_mortos_razorfen_dow.jpg": "razorfendowns",
    "urzal_dos_tuscos_razorfen_kraul.jpg": "razorfenkraul",
    "Zul farrak.jpg": "zulfarrak",
}

TARGET_W, TARGET_H = 2048, 1024
ANCHOR_Y = 0.5          # recorte vertical para 2:1 (0 = topo, 1 = base)
ANCHOR_X = 0.5          # recorte horizontal para 2:1
LOGO_BAND = 0.032       # o logo WARCRAFT sobe ~3% da largura acima da barra


def bar_top(im):
    """Primeira linha da barra inferior (nome + logo). Sobe a partir do rodapé
    enquanto a mediana da linha for quase preta; a barra é bem escura e uniforme."""
    a = np.asarray(im.convert("RGB"), dtype=np.float32)
    med = np.median(a.mean(axis=2), axis=1)
    h = a.shape[0]
    y = h - 1
    while y > int(h * 0.55) and med[y] < 35:
        y -= 1
    return y


def crop_two_one(im):
    w, h = im.size
    ratio = w / h
    if 1.88 <= ratio <= 2.12:          # perto de 2:1: o ajuste fino fica no resize
        return im
    if ratio > 2:
        nw = int(round(h * 2))
        x = int(round((w - nw) * ANCHOR_X))
        im = im.crop((x, 0, x + nw, h))
    else:
        nh = int(round(w / 2))
        y = int(round((h - nh) * ANCHOR_Y))
        im = im.crop((0, y, w, y + nh))
    return im


def main():
    packed, missing = [], []
    for name, slug in FILES.items():
        fp = os.path.join(SRC, name)
        if not os.path.exists(fp):
            missing.append(name)
            continue
        im = Image.open(fp).convert("RGB")
        top = bar_top(im)
        # a barra tem o nome e o logo; o logo WARCRAFT sobe um pouco acima dela
        top = max(int(im.height * 0.60), top - int(round(im.width * LOGO_BAND)))
        im = im.crop((0, 0, im.width, top))
        im = crop_two_one(im)
        im = im.resize((TARGET_W, TARGET_H), Image.LANCZOS)
        im = im.filter(ImageFilter.UnsharpMask(radius=1.6, percent=65, threshold=2))
        im = ImageEnhance.Contrast(im).enhance(1.04)
        im.convert("RGB").save(os.path.join(OUT, slug + ".tga"))
        im.resize((1024, 512), Image.LANCZOS).save(os.path.join(PREV, "new_" + slug + ".png"))
        packed.append({"slug": slug})
        print(f"{slug:24s} barra={top:4d}px  {TARGET_W}x{TARGET_H}")
    json.dump(packed, open(os.path.join(OUT, "pack.json"), "w", encoding="utf-8"), indent=1)
    print(f"total {len(packed)} artes em {OUT}")
    if missing:
        print("FALTANDO: " + ", ".join(missing))
        sys.exit(1)


if __name__ == "__main__":
    main()
