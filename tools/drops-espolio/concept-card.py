# -*- coding: utf-8 -*-
"""Arte conceitual do card unificado do Espolio.

Um unico card (moldura gotica + placa) que contem, aninhados:
  1. ficha do item (icone, nome, raridade, dano, atributos, efeito, conjunto, vinculo)
  2. onde obter
  3. chance de drop
  4. provador 3D

Saidas: out/conceito-card.png e out/conceito-card-estrutura.png
"""
import os, math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "out")
FONTS = os.path.join(ROOT, "..", "..", "AzaathUI", "Media", "Fonts")
S = 2                      # desenha em 2x
W, H = 540, 1080           # area interna do card em 1x
PADX = 26                  # folga lateral para a moldura nao ser cortada
PADY = 22                  # folga superior/inferior

CIN, CINB = "Cinzel-Regular.ttf", "Cinzel-Bold.ttf"
BODY, SEMI = "SegoeUI-Regular.ttf", "SegoeUI-Semibold.ttf"

GOLD = (232, 196, 120)
GOLDHI = (246, 233, 203)
CREAM = (243, 234, 216)
LAV = (231, 217, 252)
TEXT = (216, 228, 240)
MUTED = (152, 170, 188)
DIM = (118, 135, 152)
EPIC = (186, 108, 255)
CYAN = (111, 227, 255)
GREEN = (63, 220, 114)
RED = (224, 90, 78)

PX0, PX1 = 58, 482         # blocos aninhados
CX = (PX0 + PX1) / 2


def sc(v):
    return int(round(v * S))


def F(n):
    return os.path.join(FONTS, n)


def rgba(c, a=255):
    return (c[0], c[1], c[2], a) if len(c) == 3 else c


# --------------------------------------------------------------------------- util
def vgrad(w, h, stops):
    ys = np.linspace(0, 1, int(h))
    arr = np.zeros((int(h), int(w), 4), np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (ys >= p0) & (ys <= p1)
        if not m.any():
            continue
        t = (ys[m] - p0) / max(1e-6, (p1 - p0))
        for k in range(4):
            arr[m, :, k] = (c0[k] + (c1[k] - c0[k]) * t)[:, None]
    arr[ys < stops[0][0], :] = stops[0][1]
    arr[ys > stops[-1][0], :] = stops[-1][1]
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def rmask(size, radius, ss=4):
    w, h = size
    m = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=max(0, radius) * ss, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def rrect(w, h, radius, stops, border=None, bw=1.2):
    w, h = sc(w), sc(h)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    g = vgrad(w, h, stops)
    img.paste(g, (0, 0), rmask((w, h), sc(radius)))
    if border is not None:
        d = ImageDraw.Draw(img)
        b = max(1, sc(bw))
        d.rounded_rectangle([b / 2, b / 2, w - 1 - b / 2, h - 1 - b / 2],
                            radius=sc(max(0, radius - bw / 2)), outline=rgba(border),
                            width=b)
    return img


def put(dst, src, x, y):
    dst.alpha_composite(src, (sc(x), sc(y)))


def glow(dst, box, color, blur=18, alpha=90, shape="ellipse"):
    x0, y0, x1, y1 = box
    w, h = max(1, sc(x1 - x0)), max(1, sc(y1 - y0))
    pad = int(blur * S * 2) + 4
    g = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    if shape == "ellipse":
        d.ellipse([pad, pad, pad + w - 1, pad + h - 1], fill=rgba(color, alpha))
    else:
        d.rounded_rectangle([pad, pad, pad + w - 1, pad + h - 1], radius=shape, fill=rgba(color, alpha))
    g = g.filter(ImageFilter.GaussianBlur(blur * S))
    dst.alpha_composite(g, (sc(x0) - pad, sc(y0) - pad))


_fc = {}


def _f(name, size):
    k = (name, size)
    if k not in _fc:
        _fc[k] = ImageFont.truetype(F(name), sc(size))
    return _fc[k]


def tw(s, name=BODY, size=12, tr=0):
    f = _f(name, size)
    return (sum(f.getlength(c) for c in s) + tr * S * max(0, len(s) - 1)) / S


def text(dst, x, y, s, name=BODY, size=12, color=TEXT, tr=0, align="l", shadow=0.0,
         sh_col=(0, 0, 0, 150)):
    """y = topo da caixa da linha (baseline fixo em 0.80em)."""
    d = ImageDraw.Draw(dst)
    f = _f(name, size)
    trp = tr * S
    total = sum(f.getlength(c) for c in s) + trp * max(0, len(s) - 1)
    xp = x * S
    if align == "c":
        xp -= total / 2
    elif align == "r":
        xp -= total
    yp = (y + size * 0.80) * S
    if shadow:
        xx = xp
        for c in s:
            d.text((xx + 0.8 * S, yp + shadow * S), c, font=f, fill=rgba(sh_col), anchor="ls")
            xx += f.getlength(c) + trp
    for c in s:
        d.text((xp, yp), c, font=f, fill=rgba(color), anchor="ls")
        xp += f.getlength(c) + trp
    return total / S


def diamond(d, cx, cy, r, color):
    if isinstance(d, Image.Image):
        d = ImageDraw.Draw(d)
    d.polygon([(cx * S, (cy - r) * S), ((cx + r) * S, cy * S),
               (cx * S, (cy + r) * S), ((cx - r) * S, cy * S)], fill=rgba(color))


def hline(dst, x0, x1, y, color, a=70):
    d = ImageDraw.Draw(dst)
    d.line([(x0 * S, y * S), (x1 * S, y * S)], fill=rgba(color, a), width=max(1, S // 2))


def section(dst, s, y, x0=PX0, x1=PX1, color=GOLD):
    total = tw(s, CIN, 11, 3.0)
    cx = (x0 + x1) / 2
    gap = 11
    lx1 = cx - total / 2 - gap
    rx0 = cx + total / 2 + gap
    for a, b in ((x0 + 8, lx1), (rx0, x1 - 8)):
        hline(dst, a, b, y + 6, GOLD, 55)
        hline(dst, a, b, y + 6.6, GOLDHI, 22)
        diamond(dst, b if a < cx else a, y + 6.3, 2.2, rgba(GOLD, 190))
    text(dst, cx, y, s, CIN, 11, color, tr=3.0, align="c", shadow=1.0)


def rule(dst, x0, x1, y, a=46):
    hline(dst, x0, x1, y, GOLD, a)
    diamond(dst, (x0 + x1) / 2, y, 2.4, rgba(GOLD, 150))


# --------------------------------------------------------------------------- assets
def prep_icon():
    src = Image.open(os.path.join(ROOT, "concept.png")).convert("RGB")
    ic = src.crop((2104, 316, 2200, 412))
    h, s, v = ic.convert("HSV").split()
    h = h.point(lambda x: (x - 34) % 256)
    ic = Image.merge("HSV", (h, s, v)).convert("RGB")
    return ic


def prep_face():
    src = Image.open(os.path.join(ROOT, "concept.png")).convert("RGB")
    return src.crop((2116, 1056, 2212, 1152))


def icon_box(size, img):
    img = img.resize((sc(size), sc(size)), Image.LANCZOS).convert("RGBA")
    img.putalpha(rmask(img.size, sc(7)))
    return img


def boost(im, b=1.0, c=1.0, col=1.0):
    im = ImageEnhance.Brightness(im).enhance(b)
    im = ImageEnhance.Contrast(im).enhance(c)
    im = ImageEnhance.Color(im).enhance(col)
    return im


def solidify(im, gamma=0.75):
    """Fecha o alfa do recorte (o pe da coroa estava translucido)."""
    arr = np.asarray(im).astype(np.float32)
    arr[..., 3] = 255 * np.clip(arr[..., 3] / 255.0, 0, 1) ** gamma
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


# --------------------------------------------------------------------------- fundo
def add_radial(dst, center, radius, color, alpha, power=2.0):
    w, h = dst.size
    yy, xx = np.mgrid[0:h, 0:w]
    d = np.sqrt((xx - center[0]) ** 2 + (yy - center[1]) ** 2) / radius
    a = np.clip(1 - d, 0, 1) ** power * alpha
    layer = np.zeros((h, w, 4), np.uint8)
    layer[..., 0], layer[..., 1], layer[..., 2] = color
    layer[..., 3] = a.astype(np.uint8)
    dst.alpha_composite(Image.fromarray(layer, "RGBA"))


def make_bg(w, h):
    img = vgrad(w, h, [(0, (4, 8, 15, 255)), (0.32, (6, 15, 27, 255)),
                       (0.72, (5, 11, 21, 255)), (1, (3, 6, 12, 255))])
    add_radial(img, (w * 0.24, h * 0.10), w * 0.78, (36, 118, 158), 62, 2.2)
    add_radial(img, (w * 0.80, h * 0.30), w * 0.42, (86, 44, 136), 46, 2.6)
    add_radial(img, (w * 0.50, h * 0.55), w * 0.55, (16, 46, 70), 50, 2.4)

    lay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    cx, cy, r = w / 2, h * 0.52, h * 0.40
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(214, 178, 110, 16), width=max(1, int(S * 0.8)))
    d.ellipse([cx - r * 0.86, cy - r * 0.86, cx + r * 0.86, cy + r * 0.86],
              outline=(214, 178, 110, 9), width=max(1, int(S * 0.6)))
    for i in range(48):
        a = i * math.tau / 48
        r0, r1 = r * 0.975, r * (1.03 if i % 4 == 0 else 1.012)
        d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0),
                (cx + math.cos(a) * r1, cy + math.sin(a) * r1)],
               fill=(214, 178, 110, 26 if i % 4 == 0 else 14), width=max(1, int(S * 0.55)))
    lay = lay.filter(ImageFilter.GaussianBlur(S * 0.5))
    img.alpha_composite(lay)

    rnd = random.Random(7)
    dust = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dust)
    for _ in range(160):
        x = rnd.uniform(0, w)
        y = rnd.uniform(0, h)
        rr = rnd.uniform(0.4, 1.5) * S
        a = int(rnd.uniform(6, 30))
        dd.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(198, 224, 245, a))
    img.alpha_composite(dust.filter(ImageFilter.GaussianBlur(S * 0.6)))

    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx - w / 2) / (w / 2)
    ny = (yy - h / 2) / (h / 2)
    v = np.clip(np.sqrt(nx ** 2 * 0.55 + ny ** 2 * 0.75) - 0.35, 0, 1) ** 1.7
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= (1 - 0.62 * v)[..., None]
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")

    arr = np.asarray(img).astype(np.float32)
    n = np.random.default_rng(3).normal(0, 2.3, arr[..., :3].shape)
    arr[..., :3] = np.clip(arr[..., :3] + n, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


# --------------------------------------------------------------------------- pecas
def glyph_cube(d, cx, cy, s, color, w=None):
    w = w or max(1, int(S * 1.1))
    r = s / 2
    d.polygon([(cx * S, (cy - r) * S), ((cx + r * 0.9) * S, (cy - r * 0.5) * S),
               (cx * S, cy * S), ((cx - r * 0.9) * S, (cy - r * 0.5) * S)],
              outline=rgba(color), width=w)
    d.line([(cx * S, cy * S), (cx * S, (cy + r) * S)], fill=rgba(color), width=w)
    d.line([(cx * S, (cy + r) * S), ((cx - r * 0.9) * S, (cy + r * 0.5) * S)],
           fill=rgba(color), width=w)
    d.line([(cx * S, (cy + r) * S), ((cx + r * 0.9) * S, (cy + r * 0.5) * S)],
           fill=rgba(color), width=w)
    d.line([((cx - r * 0.9) * S, (cy - r * 0.5) * S), ((cx - r * 0.9) * S, (cy + r * 0.5) * S)],
           fill=rgba(color), width=w)
    d.line([((cx + r * 0.9) * S, (cy - r * 0.5) * S), ((cx + r * 0.9) * S, (cy + r * 0.5) * S)],
           fill=rgba(color), width=w)


def glyph_star(d, cx, cy, r, color):
    pts = []
    for i in range(8):
        a = -math.pi / 2 + i * math.tau / 8
        rr = r if i % 2 == 0 else r * 0.28
        pts.append(((cx + math.cos(a) * rr) * S, (cy + math.sin(a) * rr) * S))
    d.polygon(pts, fill=rgba(color))


def medallion(dst, cx, cy, r):
    d = ImageDraw.Draw(dst)
    glow(dst, (cx - r, cy - r, cx + r, cy + r), (60, 150, 190), 12, 55)
    pts = []
    for i in range(6):
        a = -math.pi / 2 + i * math.tau / 6
        pts.append(((cx + math.cos(a) * r) * S, (cy + math.sin(a) * r) * S))
    d.polygon(pts, fill=(9, 20, 32, 255), outline=rgba(GOLD, 200), width=max(1, sc(1.4)))
    pts2 = [(cx + (x / S - cx) * 0.84, cy + (y / S - cy) * 0.84) for x, y in pts]
    d.polygon([(x * S, y * S) for x, y in pts2], outline=rgba(GOLD, 55), width=max(1, sc(0.8)))


# --------------------------------------------------------------------------- card
def build_card():
    card = Image.new("RGBA", (sc(W + PADX * 2), sc(H + PADY * 2)), (0, 0, 0, 0))
    inner = Image.new("RGBA", (sc(W), sc(H)), (0, 0, 0, 0))

    # placa
    plate = rrect(452, 890, 16,
                  [(0, (15, 27, 44, 253)), (0.42, (10, 19, 33, 253)), (1, (6, 12, 22, 254))],
                  border=(196, 164, 106, 52), bw=1.1)
    put(inner, plate, 44, 176)

    # brilho interno do topo
    g = Image.new("RGBA", (sc(452), sc(200)), (0, 0, 0, 0))
    dg = ImageDraw.Draw(g)
    dg.ellipse([sc(30), sc(-170), sc(420), sc(80)], fill=(120, 200, 240, 32))
    g = g.filter(ImageFilter.GaussianBlur(sc(28)))
    mask = rmask(g.size, sc(16))
    g.putalpha(Image.composite(g.split()[3], Image.new("L", g.size, 0), mask))
    put(inner, g, 44, 176)

    arr = np.asarray(inner).astype(np.float32)
    n = np.random.default_rng(11).normal(0, 2.0, arr[..., :3].shape)
    arr[..., :3] = np.clip(arr[..., :3] + n, 0, 255)
    inner = Image.fromarray(arr.astype(np.uint8), "RGBA")

    item = prep_icon()
    face = prep_face()

    # ---------------- bloco 1: ficha do item
    panel = rrect(424, 534, 10,
                  [(0, (19, 33, 52, 240)), (0.5, (13, 24, 40, 240)), (1, (9, 18, 31, 244))],
                  border=(196, 166, 112, 58), bw=1.0)
    put(inner, panel, PX0, 210)
    # lavagem epica no topo do bloco
    wash = vgrad(sc(424), sc(170), [(0, (186, 108, 255, 34)), (0.5, (150, 90, 220, 12)),
                                    (1, (150, 90, 220, 0))])
    wash.putalpha(Image.composite(wash.split()[3], Image.new("L", wash.size, 0),
                                  rmask(wash.size, sc(10))))
    put(inner, wash, PX0, 210)
    # fio epico
    top = vgrad(sc(424), sc(2), [(0, (186, 108, 255, 0)), (0.16, (186, 108, 255, 140)),
                                 (0.5, (228, 178, 255, 230)), (0.84, (186, 108, 255, 140)),
                                 (1, (186, 108, 255, 0))])
    put(inner, top, PX0 + 6, 227)
    glow(inner, (PX0 + 110, 222, PX1 - 110, 233), EPIC, 13, 46)
    hline(inner, PX0 + 1, PX1 - 1, 225, GOLDHI, 55)

    d = ImageDraw.Draw(inner)
    for ax, ay, dx, dy in ((PX0, 210, 1, 1), (PX1, 210, -1, 1),
                           (PX0, 744, 1, -1), (PX1, 744, -1, -1)):
        d.line([(ax * S, (ay + dy * 9) * S), (ax * S, ay * S), ((ax + dx * 9) * S, ay * S)],
               fill=rgba(GOLD, 105), width=max(1, sc(1.0)))

    # cabecalho
    ix, iy, isz = 76, 230, 68
    glow(inner, (ix - 3, iy - 3, ix + isz + 3, iy + isz + 3), EPIC, 14, 65)
    put(inner, icon_box(isz, item), ix, iy)
    d.rounded_rectangle([sc(ix), sc(iy), sc(ix + isz), sc(iy + isz)], radius=sc(7),
                        outline=rgba((200, 172, 118, 160)), width=max(1, sc(1.1)))
    gem = Image.new("RGBA", (sc(24), sc(24)), (0, 0, 0, 0))
    dg = ImageDraw.Draw(gem)
    diamond(dg, 12, 12, 5.3, rgba(EPIC, 255))
    diamond(dg, 12, 12, 2.3, rgba((244, 226, 255), 255))
    glow(gem, (4, 4, 20, 20), EPIC, 6, 120)
    put(inner, gem, ix + isz - 13, iy + isz - 13)

    tx = ix + isz + 15
    text(inner, tx, 226, "Adaga das Sombras", CINB, 17.5, LAV, tr=0.3, shadow=1.1, sh_col=(0, 0, 0, 200))
    text(inner, tx, 249, "Veladas", CINB, 17.5, LAV, tr=0.3, shadow=1.1, sh_col=(0, 0, 0, 200))
    text(inner, tx, 278, "Épico", BODY, 11, EPIC, tr=0.6)
    text(inner, tx + 36, 278, "·  Único-equipado", BODY, 11, MUTED, tr=0.2)
    text(inner, tx, 297, "Adaga", BODY, 11.5, TEXT, tr=0.3)
    text(inner, PX1 - 18, 297, "Uma Mão", BODY, 11.5, MUTED, tr=0.2, align="r")
    rule(inner, PX0 + 18, PX1 - 18, 318, 44)

    # status principal
    medallion(inner, 106, 361, 25)
    text(inner, 106, 348, "70", CINB, 20, GOLDHI, align="c", shadow=0.8)
    sx = 144
    w1 = text(inner, sx, 337, "65 - 121", SEMI, 14, CREAM)
    text(inner, sx + w1 + 5, 338, "Dano", BODY, 10.6, MUTED)
    w2 = text(inner, sx, 360, "1.80", BODY, 10.6, TEXT)
    text(inner, sx + w2 + 4, 360, "Velocidade", BODY, 10.6, MUTED)
    w3 = text(inner, sx, 378, "51.7", BODY, 10.6, TEXT)
    text(inner, sx + w3 + 4, 378, "Dano por segundo", BODY, 10.6, MUTED)
    rule(inner, PX0 + 18, PX1 - 18, 401, 44)

    # atributos
    for i, (k, v) in enumerate((("+7", "Força"), ("+15", "Agilidade"))):
        y = 412 + i * 21
        diamond(d, PX0 + 22, y + 7, 2.6, rgba(GOLD, 210))
        wk = text(inner, PX0 + 32, y, k, SEMI, 11.6, CREAM)
        text(inner, PX0 + 32 + wk + 4, y, v, BODY, 11.6, TEXT)

    # efeito de equipar
    eq = rrect(388, 52, 6, [(0, (23, 39, 59, 205)), (1, (13, 24, 39, 205))],
               border=(196, 166, 112, 46), bw=0.9)
    put(inner, eq, 76, 458)
    glow(inner, (88, 470, 108, 490), (232, 196, 120), 7, 55)
    d.ellipse([sc(89), sc(471), sc(107), sc(489)], fill=(24, 38, 56, 255),
              outline=rgba(GOLD, 180), width=max(1, sc(1.0)))
    glyph_star(d, 98, 480, 6.2, GOLDHI)
    text(inner, 116, 465, "Equipar: aumenta em 1,0% a chance de", BODY, 10.4, TEXT)
    text(inner, 116, 481, "acerto crítico.", BODY, 10.4, MUTED)
    rule(inner, PX0 + 18, PX1 - 18, 523, 44)

    # conjunto
    wt = text(inner, PX0 + 18, 532, "Emblemas das Sombras Veladas", BODY, 11, GOLDHI)
    text(inner, PX0 + 18 + wt + 5, 532, "(0/3)", SEMI, 11, GOLD)
    for i, s in enumerate(("Anel das Sombras Veladas", "Manto das Sombras Veladas",
                           "Adaga das Sombras Veladas")):
        y = 554 + i * 18
        diamond(d, PX0 + 22, y + 7, 1.8, rgba(MUTED, 150))
        text(inner, PX0 + 32, y, s, BODY, 10.4, MUTED)
    yb = 611
    b1 = text(inner, PX0 + 18, yb, "(3)", SEMI, 10.6, GOLD)
    text(inner, PX0 + 18 + b1 + 4, yb, "Conjunto:", SEMI, 10.6, GOLDHI)
    text(inner, PX0 + 18, yb + 16, "Reduz em 10 o custo da sua habilidade", BODY, 10.4, MUTED)
    text(inner, PX0 + 18, yb + 32, "Relâmpago.", BODY, 10.4, MUTED)

    # vinculo
    rule(inner, PX0 + 18, PX1 - 18, 651, 34)
    text(inner, PX0 + 18, 659, "Vincular-se ao ser recolhido", BODY, 10.4, GREEN)
    text(inner, PX0 + 18, 675, "Único-equipado", BODY, 10.4, TEXT)
    text(inner, PX0 + 18, 691, "Requer Nível 60", BODY, 10.4, RED)
    text(inner, PX0 + 18, 709, "Você não coletou esta aparência", BODY, 10.4, DIM)
    text(inner, PX0 + 18, 725, "Sem preço de venda", BODY, 10.4, DIM)

    # ---------------- 2. onde obter
    section(inner, "ONDE OBTER", 772)
    box2 = rrect(424, 58, 8, [(0, (19, 33, 51, 232)), (1, (11, 21, 35, 232))],
                 border=(196, 166, 112, 50), bw=0.9)
    put(inner, box2, PX0, 790)
    face_img = face.resize((sc(42), sc(42)), Image.LANCZOS).convert("RGBA")
    put(inner, face_img, PX0 + 12, 798)
    d.rounded_rectangle([sc(PX0 + 12), sc(798), sc(PX0 + 54), sc(840)], radius=sc(6),
                        outline=rgba((196, 166, 112, 120)), width=max(1, sc(1.0)))
    text(inner, PX0 + 64, 797, "MISSÃO", BODY, 8.6, MUTED, tr=0.9)
    text(inner, PX0 + 64, 812, "Adagas das Sombras Veladas", SEMI, 11.4, CREAM)
    cw = tw("Recompensas", BODY, 9.4, 0.4) + 26
    chip = rrect(cw, 22, 11, [(0, (34, 29, 17, 225)), (1, (21, 18, 11, 225))],
                 border=(196, 166, 112, 130), bw=0.9)
    put(inner, chip, PX1 - 14 - cw, 808)
    text(inner, PX1 - 14 - cw / 2, 810, "Recompensas", BODY, 9.4, GOLD, tr=0.4, align="c")

    # ---------------- 3. chance de drop
    section(inner, "CHANCE DE DROP", 872)
    box3 = rrect(424, 66, 8, [(0, (19, 33, 51, 232)), (1, (11, 21, 35, 232))],
                 border=(196, 166, 112, 50), bw=0.9)
    put(inner, box3, PX0, 890)
    rc = (104, 923)
    d.ellipse([sc(rc[0] - 25), sc(rc[1] - 25), sc(rc[0] + 25), sc(rc[1] + 25)],
              outline=(120, 160, 190, 55), width=max(1, sc(3.4)))
    d.arc([sc(rc[0] - 25), sc(rc[1] - 25), sc(rc[0] + 25), sc(rc[1] + 25)], -90, 270,
          fill=rgba(CYAN, 255), width=max(1, sc(3.4)))
    glow(inner, (rc[0] - 22, rc[1] - 22, rc[0] + 22, rc[1] + 22), CYAN, 10, 40)
    text(inner, rc[0], rc[1] - 8.2, "100%", CIN, 10.4, CYAN, align="c")
    text(inner, 142, 901, "Queda Garantida", SEMI, 12.2, CREAM)
    text(inner, 142, 920, "Praticamente sempre", BODY, 10, MUTED)
    put(inner, rrect(320, 4, 2, [(0, (120, 170, 200, 45)), (1, (120, 170, 200, 45))]), 142, 936)
    put(inner, rrect(320, 4, 2, [(0, (111, 227, 255, 255)), (1, (80, 190, 235, 255))]), 142, 936)
    glow(inner, (142, 934, 462, 942), CYAN, 5, 50)

    # ---------------- 4. provador 3d
    btn = rrect(424, 42, 7, [(0, (34, 49, 68, 238)), (0.5, (21, 34, 51, 243)), (1, (14, 25, 40, 243))],
                border=(208, 176, 118, 135), bw=1.0)
    put(inner, btn, PX0, 974)
    hline(inner, PX0 + 2, PX1 - 2, 975, GOLDHI, 22)
    bw_ = tw("PROVADOR 3D", CIN, 10.5, 2.2)
    total = 13 + 9 + bw_
    gx = CX - total / 2
    glyph_cube(ImageDraw.Draw(inner), gx + 6.5, 995, 13, GOLD)
    text(inner, gx + 22, 986, "PROVADOR 3D", CIN, 10.5, GOLDHI, tr=2.2)

    text(inner, CX, 1031, "AZAATH  ·  ESPÓLIO", CIN, 7.2, rgba(GOLD, 130), tr=2.6, align="c")

    put(card, inner, PADX, PADY)

    # nevoa fria dentro do arco (aparece pelo vao da coroa)
    mist = Image.new("RGBA", card.size, (0, 0, 0, 0))
    dm = ImageDraw.Draw(mist)
    dm.ellipse([sc(PADX + 90), sc(PADY + 30), sc(PADX + 450), sc(PADY + 220)],
               fill=(70, 150, 190, 34))
    dm.ellipse([sc(PADX + 170), sc(PADY + 40), sc(PADX + 370), sc(PADY + 190)],
               fill=(120, 90, 190, 26))
    mist = mist.filter(ImageFilter.GaussianBlur(sc(34)))
    card.alpha_composite(mist)

    # ---------------- moldura gotica
    crown = Image.open(os.path.join(OUT, "EspolioCrown.png")).convert("RGBA")
    crown = crown.resize((sc(W), int(sc(W) * crown.height / crown.width)), Image.LANCZOS)
    crown = boost(solidify(crown, 0.72), b=1.28, c=1.05, col=1.12)
    body = Image.open(os.path.join(OUT, "EspolioBody.png")).convert("RGBA")
    body = boost(body.resize((sc(W), sc(900)), Image.LANCZOS), b=1.02, c=1.02, col=1.02)
    put(card, body, PADX, PADY + 180)
    put(card, crown, PADX, PADY)

    return card


def compose(annot=False):
    CW = W + PADX * 2
    CH = H + PADY * 2
    padx, pady = (110, 78) if not annot else (215, 110)
    bw, bh = CW + padx * 2, CH + pady * 2
    bg = make_bg(sc(bw), sc(bh))
    card = build_card()

    sh = Image.new("RGBA", (sc(CW) + sc(70), sc(CH) + sc(70)), (0, 0, 0, 0))
    ImageDraw.Draw(sh).rounded_rectangle([sc(35), sc(35), sc(CW + 35), sc(CH + 35)],
                                         radius=sc(20), fill=(0, 0, 0, 195))
    sh = sh.filter(ImageFilter.GaussianBlur(sc(26)))
    bg.alpha_composite(sh, (sc(padx - 35), sc(pady - 20)))
    bg.alpha_composite(card, (sc(padx), sc(pady)))

    if not annot:
        return bg

    zones = [
        (1, "CABEÇALHO", "ícone, nome, raridade e tipo", 210, 250, "l"),
        (2, "FICHA", "dano, atributos e efeito de equipar", 318, 380, "l"),
        (3, "CONJUNTO + VÍNCULO", "peças, bônus e restrições", 523, 700, "l"),
        (4, "ONDE OBTER", "missão e recompensa", 772, 830, "r"),
        (5, "CHANCE DE DROP", "anel, rótulo e barra", 872, 940, "r"),
        (6, "PROVADOR 3D", "ação principal", 974, 1000, "r"),
    ]
    for n, title, desc, y0, y1, side in zones:
        zx0, zx1 = (padx - 6, padx + CW + 6)
        cy = pady + PADY + (y0 + y1) / 2
        if side == "l":
            lx = padx + 12
            ImageDraw.Draw(bg).line([(sc(zx0), sc(cy)), (sc(lx), sc(cy))],
                                    fill=rgba(GOLD, 130), width=max(1, sc(0.9)))
            _dot(bg, lx, cy, n)
            text(bg, 14, cy - 22, title, CIN, 10, GOLD, tr=1.6)
            text(bg, 14, cy - 7, desc, BODY, 9.4, MUTED)
        else:
            lx = padx + CW - 12
            ImageDraw.Draw(bg).line([(sc(zx1), sc(cy)), (sc(lx), sc(cy))],
                                    fill=rgba(GOLD, 130), width=max(1, sc(0.9)))
            _dot(bg, lx, cy, n)
            text(bg, lx + 16, cy - 22, title, CIN, 10, GOLD, tr=1.6)
            text(bg, lx + 16, cy - 7, desc, BODY, 9.4, MUTED)

    text(bg, padx + CW / 2, pady - 54, "CARD DO ESPÓLIO  ·  CONCEITO", CIN, 13, GOLD, tr=4.0, align="c")
    text(bg, padx + CW / 2, pady + CH + 30,
         "moldura gótica existente  +  placa única  +  blocos aninhados", BODY, 9.6, MUTED,
         tr=0.6, align="c")
    return bg


def _dot(img, x, y, n):
    d = ImageDraw.Draw(img)
    d.ellipse([sc(x - 9), sc(y - 9), sc(x + 9), sc(y + 9)], fill=(10, 18, 30, 255),
              outline=rgba(GOLD, 205), width=max(1, sc(1.0)))
    text(img, x, y - 5.4, str(n), CIN, 9, GOLDHI, align="c")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    a = compose(False)
    a.save(os.path.join(OUT, "conceito-card.png"))
    print("card", a.size)
    b = compose(True)
    b.save(os.path.join(OUT, "conceito-card-estrutura.png"))
    print("estrutura", b.size)
