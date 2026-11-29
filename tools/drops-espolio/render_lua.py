# -*- coding: utf-8 -*-
"""Renderiza o layout real construído pelo SheetDrops.lua (via stub) em PNG."""
import os, sys, re
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import lupa

ROOT = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(ROOT, "..", "..", "AzaathUI", "Media")
FONTS = os.path.join(MEDIA, "Fonts")
OUT = os.path.join(ROOT, "out")


def read_tga(path):
    b = open(path, "rb").read()
    idlen, ctype = b[0], b[2]
    w = b[12] | (b[13] << 8)
    h = b[14] | (b[15] << 8)
    bpp = b[16]
    desc = b[17]
    off = 18 + idlen
    if ctype != 2 or bpp != 32:
        return None
    arr = np.frombuffer(b[off:off + w * h * 4], dtype=np.uint8).reshape((h, w, 4))
    if not (desc & 0x20):
        arr = arr[::-1]
    bgra = arr
    rgba = np.dstack([bgra[..., 2], bgra[..., 1], bgra[..., 0], bgra[..., 3]])
    return Image.fromarray(rgba, "RGBA")


_cache = {}
def load_tex(path):
    if path in _cache:
        return _cache[path]
    img = None
    p = path.replace("\\", "/")
    low = p.lower()
    if "white8x8" in low:
        img = Image.new("RGBA", (8, 8), (255, 255, 255, 255))
    elif "/media/drops/" in low:
        name = p.split("/")[-1]
        f = os.path.join(OUT, name + ".png")
        if os.path.exists(f):
            img = Image.open(f).convert("RGBA")
    elif "/media/" in low:
        idx = low.index("/media/") + len("/media/")
        name = p[idx:]
        for ext in (".tga", ".png"):
            f = os.path.join(MEDIA, name.replace("/", os.sep) + ext)
            if os.path.exists(f):
                img = read_tga(f) if ext == ".tga" else Image.open(f).convert("RGBA")
                break
    if img is None and "/icons/" in low:
        # ícone do cliente fora do addon: desenha um marcador para a prévia
        import ui
        img = Image.new("RGBA", (128, 128), (18, 26, 36, 255))
        g = ui.glyph("shield", 88, (198, 214, 226, 235))
        img.alpha_composite(g, (20, 20))
    _cache[path] = img
    return img


def font_path(lua_font):
    if not lua_font:
        return os.path.join(FONTS, "PTSans-Regular.ttf")
    name = lua_font.replace("\\", "/").split("/")[-1]
    f = os.path.join(FONTS, name)
    return f if os.path.exists(f) else os.path.join(FONTS, "PTSans-Regular.ttf")


def arr(t):
    if t is None:
        return None
    if isinstance(t, (list, tuple)):
        return list(t)
    try:
        n = len(t)
    except Exception:
        return None
    return [t[i] for i in range(1, n + 1)]


def col(c, a=1.0):
    if c is None: c = [1, 1, 1, 1]
    c = arr(c) or [1, 1, 1, 1]
    r, g, b = c[0], c[1], c[2]
    al = (c[3] if len(c) > 3 else 1) * a
    return (max(0, min(255, int(r * 255))), max(0, min(255, int(g * 255))),
            max(0, min(255, int(b * 255))), max(0, min(255, int(al * 255))))


def run():
    L = lupa.LuaRuntime(unpack_returned_tuples=True)
    env = L.execute(open(os.path.join(ROOT, "stub.lua"), encoding="utf-8").read())
    for k, v in env.items():
        L.globals()[k] = v
    Azaath = env["Azaath"]
    MODULES = os.path.join(ROOT, "..", "..", "AzaathUI", "Modules")
    for mod in ("ItemCategories", "ItemCard", "SheetDrops"):
        src = open(os.path.join(MODULES, mod + ".lua"), encoding="utf-8").read()
        chunk = L.eval('function(src) return assert(load(src, "x")) end')(src)
        chunk("AzaathUI", Azaath)
    M = Azaath.GetModule(Azaath, "SheetDrops")
    L.execute('''
function boot2(Azaath, M)
    local page = CreateFrame("Frame", "AzaathUISheet", UIParent)
    M:BuildPage(page, 1840, 930)
    M:Refresh()
    return page, page.children[1]
end
''')
    page, art = L.globals().boot2(Azaath, M)
    L.execute(open(os.path.join(ROOT, "dump.lua"), encoding="utf-8").read())
    dump = L.globals().DumpLayout(art)
    items = []
    for i in range(1, len(dump) + 1):
        d = dump[i]
        if d is None:
            continue
        items.append(d)
    print("primitivas:", len(items))

    W, H = 1920, 1080
    canvas = Image.new("RGBA", (W, H), (6, 14, 24, 255))
    for d in items:
        kind = d["kind"]
        x, y = float(d["x"]), float(d["y"])
        w, h = float(d["w"]), float(d["h"])
        if kind == "tex":
            grad = d["grad"]
            tex = d["texture"]
            # gradiente com textura branca (ou sem textura): desenha o degradê puro
            if grad is not None and (not tex or "white8x8" in str(tex).lower()):
                c1, c2 = arr(grad["c1"]), arr(grad["c2"])
                gw, gh = max(1, int(w)), max(1, int(h))
                gimg = Image.new("RGBA", (gw, gh))
                gp = gimg.load()
                col1, col2 = col(c1), col(c2)
                vertical = (grad["dir"] == "VERTICAL") or (grad["dir"] == "VERTICAL_GRADIENT")
                for yy in range(gh):
                    for xx in range(gw):
                        t = (yy / max(1, gh - 1)) if vertical else (xx / max(1, gw - 1))
                        gp[xx, yy] = tuple(int(col1[k] + (col2[k] - col1[k]) * t) for k in range(4))
                canvas.alpha_composite(gimg, (int(x), int(y)))
                continue
            solid = d["solid"]
            if solid is not None:
                layer = Image.new("RGBA", (max(1, int(w)), max(1, int(h))), col(solid))
                canvas.alpha_composite(layer, (int(x), int(y)))
                continue
            if not tex:
                continue
            img = load_tex(tex)
            if img is None:
                continue
            uv = arr(d["uv"])
            if uv is not None and len(uv) >= 4:
                iw, ih = img.size
                img = img.crop((int(uv[0] * iw), int(uv[2] * ih),
                                max(1, int(uv[1] * iw)), max(1, int(uv[3] * ih))))
            img = img.resize((max(1, int(w)), max(1, int(h))), Image.LANCZOS)
            c = arr(d["color"])
            if grad is not None:
                g1, g2 = arr(grad["c1"]), arr(grad["c2"])
                ga = [(g1[k] + g2[k]) / 2 for k in range(4)]
                c = [c[k] * ga[k] for k in range(4)] if c else ga
            if c and (abs(c[0] - 1) > 0.01 or abs(c[1] - 1) > 0.01 or abs(c[2] - 1) > 0.01 or (c[3] if len(c) > 3 else 1) < 0.99):
                r, g, b, a = col(c)
                tint = Image.new("RGBA", img.size, (r, g, b, 255))
                alpha = img.split()[3].point(lambda v: int(v * (a / 255)))
                base = img.copy()
                base.putalpha(alpha)
                tint.putalpha(alpha)
                # multiplica cor
                arrp = np.asarray(base).astype(np.uint16)
                arrp[..., 0] = arrp[..., 0] * r // 255
                arrp[..., 1] = arrp[..., 1] * g // 255
                arrp[..., 2] = arrp[..., 2] * b // 255
                img = Image.fromarray(arrp.astype(np.uint8), "RGBA")
            canvas.alpha_composite(img, (int(x), int(y)))
        elif kind == "text":
            txt = d["text"]
            txt = re.sub(r"\|T.*?\|t", "", txt)
            txt = re.sub(r"\|c[0-9a-fA-F]{8}", "", txt)
            txt = txt.replace("|r", "")
            size = max(7, int(round(float(d["size"]))))
            try:
                f = ImageFont.truetype(font_path(d["font"]), size)
            except Exception:
                f = ImageFont.truetype(os.path.join(FONTS, "PTSans-Regular.ttf"), size)
            draw = ImageDraw.Draw(canvas)
            just = d["justify"] or "LEFT"
            tx = x
            if just == "CENTER":
                tx = x + w / 2
            elif just == "RIGHT":
                tx = x + w
            draw.text((tx, y), txt, font=f, fill=col(d["color"]), anchor={"LEFT": "la", "CENTER": "ma", "RIGHT": "ra"}.get(just, "la"))
    canvas.resize((1920, 1080), Image.LANCZOS).save(os.path.join(OUT, "preview_lua.png"))
    print("preview_lua.png ok")


if __name__ == "__main__":
    run()
