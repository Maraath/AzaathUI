# -*- coding: utf-8 -*-
"""Prepara os prints do tutorial: limpa o aviso "Tela capturada", redimensiona
para medidas multiplas de 4 e grava TGA (para pack.js virar BLP2 DXT1).

Uso: python tools/tutorial-media/build.py
Saida: tools/tutorial-media/out/*.tga  e  tools/tutorial-media/preview/*.png
"""
import json
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "src")
OUT = os.path.join(HERE, "out")
PREVIEW = os.path.join(HERE, "preview")

# imagem -> (tamanho final, caixa do aviso "Tela capturada", recorte opcional)
JOBS = {
    "sanctuary":    ((1024, 576), None),
    "grimoire":     ((1024, 576), None),
    "talents":      ((1024, 576), (694, 412, 852, 452)),
    "professions":  ((1024, 576), (700, 418, 910, 448)),
    "reliquary":    ((1024, 576), None),
    "dungeons":     ((1024, 576), (694, 410, 852, 452)),
    "bars_modern":  ((644, 184), None),
    "bars_minimal": ((616, 176), None),
    "bars_blizzard": ((1216, 136), None),
    "plates_azaath": ((304, 164), None),
    "plates_modern": ((480, 196), (368, 68, 482, 92)),
    "plates_zerker": ((300, 192), None),
    "plates_minimal": ((320, 156), None),
    "frames_azaath": ((416, 84), None),
    "frames_zerker": ((472, 96), None),
    "frames_blizzard": ((336, 172), None),
    "bag_azaath":   ((496, 764), None),
    "bag_classic":  ((416, 700), None),
    "inv_panel":    ((208, 496), None),
    "inv_camera":   ((1024, 680), None),
    "inv_bags":     ((436, 696), None),
}


def next_pot(n):
    p = 1
    while p < n:
        p *= 2
    return p

# recortes que removem o aviso por completo (mais limpo que apagar pixel a pixel)
CROPS = {
    "plates_zerker": (0, 0, 300, 192),
    "plates_minimal": (0, 0, 320, 158),
}


def dilate(mask, n=1):
    out = mask.copy()
    for _ in range(n):
        m = out
        p = np.pad(m, 1, mode="constant", constant_values=False)
        out = (p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
               | p[:-2, :-2] | p[:-2, 2:] | p[2:, :-2] | p[2:, 2:])
    return out


def remove_toast(img, box):
    """Apaga o texto dourado do aviso por difusao a partir da borda da mascara."""
    a = np.array(img.convert("RGBA")).astype(np.float32)
    rgb = a[:, :, :3]
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    yellow = (r > 170) & (g > 130) & (b < 140) & ((r - b) > 45)
    x0, y0, x1, y1 = box
    mask = np.zeros(yellow.shape, dtype=bool)
    mask[y0:y1, x0:x1] = yellow[y0:y1, x0:x1]
    if not mask.any():
        return img
    mask = dilate(mask, 3)
    # difusao: cada passo preenche a mascara com a media dos vizinhos ja validos
    known = ~mask
    work = rgb.copy()
    for _ in range(240):
        if not mask.any():
            break
        acc = np.zeros_like(work)
        cnt = np.zeros(mask.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
            acc += np.roll(np.roll(work, dy, axis=0), dx, axis=1) * np.roll(np.roll(known, dy, axis=0), dx, axis=1)[..., None]
            cnt += np.roll(np.roll(known, dy, axis=0), dx, axis=1)
        todo = mask & (cnt > 0)
        if not todo.any():
            break
        work[todo] = acc[todo] / cnt[todo][:, None]
        known = known | todo
        mask = mask & ~todo
    a[:, :, :3] = np.clip(work, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PREVIEW, exist_ok=True)
    manifest = []
    for name, (size, toast) in JOBS.items():
        path = os.path.join(SRC, name + ".png")
        img = Image.open(path).convert("RGBA")
        if toast:
            img = remove_toast(img, toast)
        if name in CROPS:
            img = img.crop(CROPS[name])
        img = img.resize(size, Image.LANCZOS)
        # o cliente sempre carrega bem texturas POT: o print vai no canto
        # superior esquerdo de uma tela POT e o Lua mostra só essa área.
        cw, ch = next_pot(size[0]), next_pot(size[1])
        canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 255))
        canvas.paste(img, (0, 0))
        canvas.save(os.path.join(OUT, name + ".tga"))
        # previa na largura em que o tutorial desenha (para conferir a qualidade)
        pw = min(size[0], 700)
        img.resize((pw, round(size[1] * pw / size[0])), Image.LANCZOS).save(
            os.path.join(PREVIEW, name + ".png"))
        manifest.append({"name": name, "w": size[0], "h": size[1], "cw": cw, "ch": ch})
        print("%-16s %4dx%-4d -> %dx%d" % (name, size[0], size[1], cw, ch))
    with open(os.path.join(OUT, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, indent=1)


if __name__ == "__main__":
    main()
