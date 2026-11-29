# -*- coding: utf-8 -*-
"""Renderiza uma prévia do Tutorial.lua montado no stub (sem abrir o jogo)."""
import os
import sys

import lupa
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(ROOT))
AZAATH = os.path.join(REPO, "AzaathUI")
MEDIA = os.path.join(AZAATH, "Media")
FONTS = os.path.join(MEDIA, "Fonts")
OUT = os.path.join(ROOT, "out")
W, H = 1920, 1080

L = lupa.LuaRuntime(unpack_returned_tuples=True)
L.globals().STUB_PATH = os.path.join(REPO, "tools", "drops-espolio", "stub.lua")
L.globals().LOCALE_PATH = os.path.join(AZAATH, "Modules", "Config", "Locale.lua")
L.globals().TUT_PATH = os.path.join(AZAATH, "Modules", "Config", "Tutorial.lua")
with open(os.path.join(ROOT, "harness.lua"), encoding="utf-8") as f:
    L.execute(f.read())
with open(os.path.join(REPO, "tools", "drops-espolio", "dump.lua"), encoding="utf-8") as f:
    L.execute(f.read())

T = L.eval("_G.Azaath.ConfigUI.TUT")
win = L.eval("_G.Azaath.ConfigUI.TUT.win")
page = int(sys.argv[1]) if len(sys.argv) > 1 else 1
lang = sys.argv[2] if len(sys.argv) > 2 else "ptBR"
L.execute("_G.Azaath.db.config.lang='%s'" % lang)
T.Localize()
T.Show(page, True)
dump = L.globals().DumpLayout(win)

_tex_cache = {}


def load_tex(path):
    if not path:
        return None
    key = path
    if key in _tex_cache:
        return _tex_cache[key]
    img = None
    p = path.replace("\\", "/")
    low = p.lower()
    if "white8x8" in low:
        img = Image.new("RGBA", (8, 8), (255, 255, 255, 255))
    elif "/media/tutorial/" in low:
        name = p.split("/")[-1].rsplit(".", 1)[0]
        f = os.path.join(ROOT, "..", "tutorial-media", "out", name + ".tga")
        if os.path.exists(f):
            img = Image.open(f).convert("RGBA")
    elif "/media/configui/" in low:
        name = p.split("/")[-1].rsplit(".", 1)[0]
        f = os.path.join(MEDIA, "ConfigUI", name + ".tga")
        if os.path.exists(f):
            img = Image.open(f).convert("RGBA")
    elif "/media/" in low:
        name = p[low.index("/media/") + 7:]
        for ext in (".tga", ".png", ".blp"):
            f = os.path.join(MEDIA, name.replace("/", os.sep) + ext)
            if os.path.exists(f) and ext != ".blp":
                img = Image.open(f).convert("RGBA")
                break
    elif "/icons/" in low or "interface\\icons" in low:
        img = Image.new("RGBA", (64, 64), (34, 48, 66, 255))
        d = ImageDraw.Draw(img)
        d.rectangle([4, 4, 59, 59], outline=(120, 140, 160, 255), width=2)
    _tex_cache[key] = img
    return img


def tint(img, color):
    if not color:
        return img
    a = np.array(img, dtype=np.float32) / 255.0
    a[..., 0] *= color[1 - 1] if False else color[1]
    a[..., 1] *= color[2]
    a[..., 2] *= color[3]
    a[..., 3] *= color[4] if len(color) >= 4 else 1
    return Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8), "RGBA")


def gradient(w, h, c1, c2, direction):
    w, h = max(1, int(w)), max(1, int(h))
    t = np.linspace(0, 1, w if direction == "HORIZONTAL" else h)[:, None]
    if direction != "HORIZONTAL":
        pass
    arr = np.zeros((h, w, 4), dtype=np.float32)
    if direction == "HORIZONTAL":
        for i in range(4):
            arr[:, :, i] = (c1[i] + (c2[i] - c1[i]) * t.T)
    else:
        for i in range(4):
            arr[:, :, i] = (c1[i] + (c2[i] - c1[i]) * t)
    return Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8), "RGBA")


def font_for(name, size):
    low = (name or "").lower()
    if "cinzel" in low:
        f = "Cinzel-Bold.ttf"
    elif "imfell" in low or "impfell" in low or "imfe" in low:
        f = "IMFell-Italic.ttf" if ("italic" in low or "it28" in low) else "IMFell-Regular.ttf"
    else:
        f = "PTSans-Regular.ttf"
    try:
        return ImageFont.truetype(os.path.join(FONTS, f), max(8, int(round(size))))
    except Exception:
        return ImageFont.load_default()


canvas = Image.new("RGBA", (W, H), (16, 22, 30, 255))
# fundo de "mundo" suave
yy = np.linspace(0, 1, H)[:, None]
bg = np.zeros((H, W, 4), dtype=np.uint8)
bg[..., 0] = (24 + 16 * yy).astype(np.uint8)
bg[..., 1] = (34 + 18 * yy).astype(np.uint8)
bg[..., 2] = (44 + 22 * yy).astype(np.uint8)
bg[..., 3] = 255
canvas = Image.fromarray(bg, "RGBA")

shade = Image.new("RGBA", (W, H), (0, 0, 0, 170))
canvas = Image.alpha_composite(canvas, shade)


def draw_list(items, target):
    for idx in range(1, len(items) + 1):
        it = items[idx]
        kind = it["kind"]
        x = float(it["x"])
        y = float(it["y"])
        w = max(1.0, float(it["w"]))
        h = max(1.0, float(it["h"]))
        if kind == "tex":
            solid = it["solid"]
            if solid:
                layer = Image.new("RGBA", (int(w), int(h)),
                                  (int(solid[1] * 255), int(solid[2] * 255),
                                   int(solid[3] * 255), int((solid[4] if len(solid) > 3 else 1) * 255)))
            else:
                img = load_tex(it["texture"])
                if img is None:
                    continue
                uv = it["uv"]
                if uv:
                    u0, u1 = float(uv[1]), float(uv[2])
                    v0, v1 = float(uv[3]), float(uv[4])
                    iw, ih = img.size
                    box = (int(min(u0, u1) * iw), int(min(v0, v1) * ih),
                           int(max(u0, u1) * iw), int(max(v0, v1) * ih))
                    if box[2] - box[0] > 0 and box[3] - box[1] > 0:
                        img = img.crop(box)
                        if u0 > u1:
                            img = img.transpose(Image.FLIP_LEFT_RIGHT)
                        if v0 > v1:
                            img = img.transpose(Image.FLIP_TOP_BOTTOM)
                img = img.resize((max(1, int(w)), max(1, int(h))), Image.LANCZOS)
                img = tint(img, it["color"])
                target.alpha_composite(img, (int(x), int(y)))
                continue
            layer = tint(layer, it["color"])
            target.alpha_composite(layer, (int(x), int(y)))
        else:
            text = it["text"] or ""
            import re
            text = re.sub(r"\|c[0-9a-fA-F]{8}", "", text)
            text = text.replace("|r", "").replace("|T", "").replace("|t", "")
            color = it["color"]
            rgba = (int(color[1] * 255), int(color[2] * 255), int(color[3] * 255),
                    int((color[4] if len(color) > 3 else 1) * 255))
            fnt = font_for(it["font"], float(it["size"]))
            d = ImageDraw.Draw(target)
            def wrap(s, maxw):
                out = []
                for para in s.split("\n"):
                    cur = ""
                    for word in para.split(" "):
                        test = word if not cur else cur + " " + word
                        if d.textlength(test, font=fnt) <= maxw or not cur:
                            cur = test
                        else:
                            out.append(cur)
                            cur = word
                    out.append(cur)
                return out
            lines = wrap(text, w) if it["sizedW"] else text.split("\n")
            ty = y
            for line in lines:
                tw = d.textlength(line, font=fnt)
                tx = x
                j = it["justify"]
                if j == "CENTER":
                    tx = x + (w - tw) / 2
                elif j == "RIGHT":
                    tx = x + w - tw
                d.text((tx, ty), line, font=fnt, fill=rgba)
                ty += fnt.size * 1.2


draw_list(dump, canvas)

os.makedirs(OUT, exist_ok=True)
out = os.path.join(OUT, "page%02d.png" % page)
canvas.convert("RGB").save(out)
print("salvo", out)
