# -*- coding: utf-8 -*-
"""Conceito NOVO do card do Espolio: tabuleta de obsidiana com bisel prateado.

Nada da moldura antiga (coroa gotica) e reaproveitado. Linguagem propria:
  - silhueta chanfrada (cantos cortados a 45 graus), sem arco
  - bisel metalico frio (aco/prata) em vez de ouro gotico
  - gema-sigilo hexagonal no topo, com veus de sombra
  - secoes numeradas (01 / 02) e fichas chanfradas
  - medidor de chance com ticks no lugar do anel

Conteudo aninhado: ficha do item, onde obter, chance de drop, provador 3D.
Saidas: out/conceito-card-v2.png e out/conceito-card-v2-estrutura.png
"""
import os, math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "out")
FONTS = os.path.join(ROOT, "..", "..", "AzaathUI", "Media", "Fonts")
S = 2

X0, Y0, X1, Y1 = 20, 20, 540, 940
CARD_W, CARD_H = X1 - X0, Y1 - Y0
CH = 26                      # chanfro externo
BX0, BX1 = 48, 512           # blocos internos

CIN, CINB = "Cinzel-Regular.ttf", "Cinzel-Bold.ttf"
BODY, SEMI = "SegoeUI-Regular.ttf", "SegoeUI-Semibold.ttf"

SILVER = (196, 212, 230)
SILVER_HI = (232, 241, 250)
STEEL = (58, 74, 94)
INK = (6, 10, 17)
TEXT = (211, 224, 238)
MUTED = (139, 158, 178)
DIM = (104, 122, 140)
VIOLET = (178, 107, 255)
VIOLET_HI = (226, 196, 255)
CYAN = (111, 227, 255)
GOLD = (232, 196, 120)
GREEN = (72, 214, 130)
RED = (228, 96, 84)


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


def cpoly(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c),
            (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def poly_mask(pts, size, ss=4):
    w, h = size
    m = Image.new("L", (w * ss, h * ss), 0)
    ImageDraw.Draw(m).polygon([(x * S * ss, y * S * ss) for x, y in pts], fill=255)
    return m.resize((w, h), Image.LANCZOS)


def shape(size, pts, stops, border=None, bw=1.2, inset_poly=None):
    """pts em 1x, relativos a 0,0 do bloco; size em 1x."""
    w, h = sc(size[0]), sc(size[1])
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.paste(vgrad(w, h, stops), (0, 0), poly_mask(pts, (w, h)))
    if border is not None:
        d = ImageDraw.Draw(img)
        pp = inset_poly or pts
        d.polygon([(x * S, y * S) for x, y in pp], outline=rgba(border), width=max(1, sc(bw)))
    return img


def put(dst, src, x, y):
    dst.alpha_composite(src, (sc(x), sc(y)))


def glow(dst, box, color, blur=16, alpha=90, shape="ellipse"):
    x0, y0, x1, y1 = box
    w, h = max(1, sc(x1 - x0)), max(1, sc(y1 - y0))
    pad = int(blur * S * 2) + 4
    g = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(g)
    if shape == "ellipse":
        d.ellipse([pad, pad, pad + w - 1, pad + h - 1], fill=rgba(color, alpha))
    else:
        d.polygon([(pad, pad + h - 1), (pad + w - 1, pad), (pad + w - 1, pad + h - 1)],
                  fill=rgba(color, alpha))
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
         sh_col=(0, 0, 0, 160)):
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


def hexagon(cx, cy, r, fill=None, outline=None, ow=1.0):
    pts = [(cx + math.cos(-math.pi / 2 + i * math.tau / 6) * r,
            cy + math.sin(-math.pi / 2 + i * math.tau / 6) * r) for i in range(6)]
    return pts


def diamond(d, cx, cy, r, color):
    if isinstance(d, Image.Image):
        d = ImageDraw.Draw(d)
    d.polygon([(cx * S, (cy - r) * S), ((cx + r) * S, cy * S),
               (cx * S, (cy + r) * S), ((cx - r) * S, cy * S)], fill=rgba(color))


def hline(dst, x0, x1, y, color, a=70, w=1):
    ImageDraw.Draw(dst).line([(x0 * S, y * S), (x1 * S, y * S)], fill=rgba(color, a),
                             width=max(1, sc(w)))


def cbox(w, h, c, stops, border=None, bw=1.0):
    return shape((w, h), cpoly(0, 0, w, h, c), stops, border, bw)


def chip(dst, x, y, label, h=20, size=8.6, color=MUTED, fill=(255, 255, 255, 10),
         border=(150, 172, 194, 60), pad=10, tr=0.7):
    w = tw(label, SEMI, size, tr) + pad * 2
    img = cbox(w, h, 4, [(0, fill if len(fill) == 4 else rgba(fill, 255)),
                         (1, (fill[0], fill[1], fill[2], max(0, fill[3] - 14))
                          if len(fill) == 4 else rgba(fill, 200))],
               border=border, bw=0.9)
    put(dst, img, x, y)
    text(dst, x + w / 2, y + (h - size) / 2 - 0.6, label, SEMI, size, color, tr=tr, align="c")
    return w


def eyebrow(dst, n, label, y, x0=BX0, x1=BX1):
    s = 15
    img = cbox(s, s, 4, [(0, (32, 24, 48, 235)), (1, (20, 16, 32, 235))],
               border=(178, 107, 255, 150), bw=0.9)
    put(dst, img, x0, y)
    text(dst, x0 + s / 2, y + 3.6, str(n), CIN, 8, VIOLET_HI, align="c")
    wt = text(dst, x0 + s + 9, y + 2.2, label, CIN, 10, SILVER, tr=2.6)
    lx = x0 + s + 9 + wt + 12
    hline(dst, lx, x1, y + 8, STEEL, 190)
    hline(dst, lx, x1, y + 8.6, SILVER, 30)


def blade_rule(dst, x0, x1, y, a=90):
    """Filete que afina nas pontas, com gume no centro."""
    cx = (x0 + x1) / 2
    for sign in (-1, 1):
        for i in range(18):
            t0 = i / 18
            xa = cx + sign * (x1 - cx) * t0
            xb = cx + sign * (x1 - cx) * (i + 1) / 18
            aa = int(a * (1 - t0) + 8)
            hline(dst, min(xa, xb), max(xa, xb), y, SILVER, aa)
    ImageDraw.Draw(dst).polygon([(cx * S, (y - 4.2) * S), ((cx + 26) * S, y * S),
                                 (cx * S, (y + 4.2) * S), ((cx - 26) * S, y * S)],
                                outline=rgba(SILVER, 120), width=max(1, sc(0.9)))
    diamond(dst, cx, y, 2.4, rgba(VIOLET_HI, 230))


# --------------------------------------------------------------------------- assets
def prep_icon():
    src = Image.open(os.path.join(ROOT, "concept.png")).convert("RGB")
    ic = src.crop((2104, 316, 2200, 412))
    h, s, v = ic.convert("HSV").split()
    h = h.point(lambda x: (x - 34) % 256)
    return Image.merge("HSV", (h, s, v)).convert("RGB")


def prep_face():
    src = Image.open(os.path.join(ROOT, "concept.png")).convert("RGB")
    return src.crop((2116, 1056, 2212, 1152))


def clip_octagon(img, size, cut=14):
    w, h = sc(size), sc(size)
    img = img.resize((w, h), Image.LANCZOS).convert("RGBA")
    m = poly_mask(cpoly(0, 0, size, size, cut), (w, h))
    img.putalpha(Image.composite(img.split()[3], Image.new("L", (w, h), 0), m))
    return img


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
    img = vgrad(w, h, [(0, (3, 6, 12, 255)), (0.30, (7, 12, 22, 255)),
                       (0.70, (5, 9, 17, 255)), (1, (2, 4, 9, 255))])
    add_radial(img, (w * 0.26, h * 0.08), w * 0.80, (44, 96, 148), 58, 2.2)
    add_radial(img, (w * 0.78, h * 0.34), w * 0.46, (96, 42, 150), 58, 2.4)
    add_radial(img, (w * 0.50, h * 0.60), w * 0.55, (18, 34, 58), 46, 2.4)

    # veus de fumaça
    sm = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sm)
    for i, (x, y, rx, ry, col, a) in enumerate((
            (w * 0.50, h * 0.14, 300, 130, (128, 74, 200), 34),
            (w * 0.24, h * 0.22, 240, 150, (44, 118, 160), 30),
            (w * 0.76, h * 0.20, 260, 150, (120, 60, 180), 26),
            (w * 0.50, h * 0.86, 280, 120, (40, 90, 130), 20))):
        ds.ellipse([x - rx * S, y - ry * S, x + rx * S, y + ry * S], fill=rgba(col, a))
    sm = sm.filter(ImageFilter.GaussianBlur(S * 46))
    img.alpha_composite(sm)

    # circulo runico
    lay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    cx, cy, r = w / 2, h * 0.50, h * 0.42
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(170, 190, 215, 14), width=max(1, S))
    d.ellipse([cx - r * 0.83, cy - r * 0.83, cx + r * 0.83, cy + r * 0.83],
              outline=(170, 190, 215, 8), width=max(1, int(S * 0.7)))
    for i in range(64):
        a = i * math.tau / 64
        r0, r1 = r * 0.965, r * (1.035 if i % 8 == 0 else 1.012)
        d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0),
                (cx + math.cos(a) * r1, cy + math.sin(a) * r1)],
               fill=(180, 200, 225, 26 if i % 8 == 0 else 10), width=max(1, int(S * 0.5)))
    lay = lay.filter(ImageFilter.GaussianBlur(S * 0.6))
    img.alpha_composite(lay)

    # runas soltas
    rnd = random.Random(21)
    gl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dg = ImageDraw.Draw(gl)
    for _ in range(10):
        x, y = rnd.uniform(0.06, 0.94) * w, rnd.uniform(0.05, 0.95) * h
        g = rnd.choice("ᚨᚱᚲᛉᛊᛏᛚᛞᚦ")
        dg.text((x, y), g, font=ImageFont.truetype(F(CIN), sc(14)),
                fill=(198, 216, 240, rnd.randint(14, 34)))
    gl = gl.filter(ImageFilter.GaussianBlur(S * 0.4))
    img.alpha_composite(gl)

    # poeira
    dust = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dust)
    for _ in range(200):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        rr = rnd.uniform(0.3, 1.4) * S
        dd.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(206, 226, 250, rnd.randint(6, 26)))
    img.alpha_composite(dust.filter(ImageFilter.GaussianBlur(S * 0.6)))

    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx - w / 2) / (w / 2)
    ny = (yy - h / 2) / (h / 2)
    v = np.clip(np.sqrt(nx ** 2 * 0.55 + ny ** 2 * 0.8) - 0.30, 0, 1) ** 1.6
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= (1 - 0.66 * v)[..., None]
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")

    arr = np.asarray(img).astype(np.float32)
    n = np.random.default_rng(5).normal(0, 2.2, arr[..., :3].shape)
    arr[..., :3] = np.clip(arr[..., :3] + n, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


# --------------------------------------------------------------------------- card
def build_card():
    CW, CHh = CARD_W + 60, CARD_H + 100
    card = Image.new("RGBA", (sc(CW), sc(CHh)), (0, 0, 0, 0))
    ox, oy = 30, 64          # origem do card dentro da tela
    w, h = CARD_W, CARD_H

    # ---- sombra
    sh = Image.new("RGBA", (sc(CW), sc(CHh)), (0, 0, 0, 0))
    ImageDraw.Draw(sh).polygon([(sc(x + ox), sc(y + oy + 6)) for x, y in cpoly(0, 0, w, h, CH)],
                               fill=(0, 0, 0, 210))
    sh = sh.filter(ImageFilter.GaussianBlur(sc(16)))
    card.alpha_composite(sh)

    # ---- veus atras do card
    veil = Image.new("RGBA", card.size, (0, 0, 0, 0))
    dv = ImageDraw.Draw(veil)
    dv.ellipse([sc(ox - 30), sc(oy - 40), sc(ox + w + 30), sc(oy + 120)], fill=(120, 70, 190, 34))
    dv.ellipse([sc(ox + 60), sc(oy - 60), sc(ox + w - 30), sc(oy + 60)], fill=(60, 150, 190, 26))
    veil = veil.filter(ImageFilter.GaussianBlur(sc(30)))
    card.alpha_composite(veil)

    # halo violeta no contorno
    rim = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(rim).polygon([(sc(ox + x), sc(oy + y)) for x, y in cpoly(0, 0, w, h, CH)],
                                fill=(130, 84, 210, 120))
    rim = rim.filter(ImageFilter.GaussianBlur(sc(15)))
    card.alpha_composite(rim)

    # ---- borda metalica (bisel)
    outer = cpoly(0, 0, w, h, CH)
    inner = cpoly(9, 9, w - 9, h - 9, CH - 6)
    metal = shape((w, h), outer,
                  [(0, (92, 112, 138, 255)), (0.16, (46, 60, 80, 255)),
                   (0.52, (22, 30, 43, 255)), (0.86, (34, 45, 62, 255)),
                   (1, (64, 82, 108, 255))],
                  border=(170, 190, 214, 150), bw=0.9)
    put(card, metal, ox, oy)
    dc = ImageDraw.Draw(card)
    dc.line([(sc(ox + CH), sc(oy + 1.1)), (sc(ox + w - CH), sc(oy + 1.1))],
            fill=(226, 238, 252, 80), width=max(1, sc(1.3)))
    dc.line([(sc(ox + 1.1), sc(oy + CH)), (sc(ox + 1.1), sc(oy + h - CH))],
            fill=(204, 224, 244, 60), width=max(1, sc(1.1)))
    # bisel interno escuro + fio claro
    bevel = shape((w, h), outer,
                  [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
                  border=(10, 14, 21, 255), bw=3.0,
                  inset_poly=cpoly(3, 3, w - 3, h - 3, CH - 1))
    put(card, bevel, ox, oy)
    hl = shape((w, h), outer, [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
               border=(206, 224, 244, 90), bw=0.8,
               inset_poly=cpoly(1.2, 1.2, w - 1.2, h - 1.2, CH - 0.4))
    put(card, hl, ox, oy)

    # ---- placa interna
    plate = shape((w - 24, h - 24), cpoly(0, 0, w - 24, h - 24, CH - 8),
                  [(0, (24, 34, 50, 255)), (0.32, (15, 22, 34, 255)),
                   (0.75, (10, 15, 23, 255)), (1, (7, 10, 16, 255))])
    put(card, plate, ox + 12, oy + 12)
    # fio violeta interno
    vio = shape((w - 24, h - 24), cpoly(0, 0, w - 24, h - 24, CH - 8),
                [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
                border=(178, 107, 255, 80), bw=0.8,
                inset_poly=cpoly(1, 1, w - 25, h - 25, CH - 8))
    put(card, vio, ox + 12, oy + 12)
    # degrau escuro
    step = shape((w - 24, h - 24), cpoly(0, 0, w - 24, h - 24, CH - 8),
                 [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
                 border=(0, 0, 0, 170), bw=1.6,
                 inset_poly=cpoly(2.4, 2.4, w - 26.4, h - 26.4, CH - 8))
    put(card, step, ox + 12, oy + 12)
    # fio gravado interno
    etch = shape((w - 24, h - 24), cpoly(0, 0, w - 24, h - 24, CH - 8),
                 [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
                 border=(196, 214, 238, 40), bw=0.8,
                 inset_poly=cpoly(11, 11, w - 35, h - 35, CH - 7))
    put(card, etch, ox + 12, oy + 12)

    # estrias finas + brilho diagonal na placa
    tex = Image.new("RGBA", (sc(w - 24), sc(h - 24)), (0, 0, 0, 0))
    dt = ImageDraw.Draw(tex)
    for i in range(-40, 160):
        x = i * 9
        dt.line([(x * S, 0), ((x + 260) * S, (h - 24) * S)], fill=(190, 214, 240, 5), width=max(1, sc(0.6)))
    dt.polygon([(sc(20), sc(-60)), (sc(w - 60), sc(-60)), (sc(30), sc(300)), (sc(-40), sc(300))],
               fill=(200, 224, 250, 8))
    tex = tex.filter(ImageFilter.GaussianBlur(sc(6)))
    tex.putalpha(Image.composite(tex.split()[3], Image.new("L", tex.size, 0),
                                 poly_mask(cpoly(0, 0, w - 24, h - 24, CH - 8), tex.size)))
    put(card, tex, ox + 12, oy + 12)

    # painel do cabecalho
    hp = shape((496, 146), cpoly(0, 0, 496, 146, 10),
               [(0, (30, 41, 60, 155)), (0.55, (19, 27, 42, 130)), (1, (13, 19, 30, 110))],
               border=(172, 194, 218, 55), bw=0.9)
    put(card, hp, ox + 12, oy + 22)

    # brilho superior da placa
    gg = Image.new("RGBA", (sc(w - 24), sc(240)), (0, 0, 0, 0))
    ImageDraw.Draw(gg).ellipse([sc(-40), sc(-190), sc(w), sc(90)], fill=(120, 170, 220, 34))
    gg = gg.filter(ImageFilter.GaussianBlur(sc(30)))
    gg.putalpha(Image.composite(gg.split()[3], Image.new("L", gg.size, 0),
                                poly_mask(cpoly(0, 0, w - 24, 240, CH - 8), gg.size)))
    put(card, gg, ox + 12, oy + 12)

    # luz da gema derramando na placa
    spill = Image.new("RGBA", (sc(w - 24), sc(230)), (0, 0, 0, 0))
    ds = ImageDraw.Draw(spill)
    ds.ellipse([sc(w / 2 - 12 - 90), sc(-120), sc(w / 2 - 12 + 90), sc(150)],
               fill=(150, 90, 230, 40))
    spill = spill.filter(ImageFilter.GaussianBlur(sc(34)))
    spill.putalpha(Image.composite(spill.split()[3], Image.new("L", spill.size, 0),
                                   poly_mask(cpoly(0, 0, w - 24, 230, CH - 8), spill.size)))
    put(card, spill, ox + 12, oy + 12)

    # rebites nos chanfros
    for cx, cy in ((CH + 2, 2), (w - CH - 2, 2), (CH + 2, h - 2), (w - CH - 2, h - 2)):
        pts = hexagon(cx, cy, 3.4)
        ImageDraw.Draw(card).polygon([((ox + x) * S, (oy + y) * S) for x, y in pts],
                                     fill=(10, 14, 20, 255), outline=rgba(SILVER, 110),
                                     width=max(1, sc(0.8)))

    # ---- gema-sigilo no topo
    gx, gy, gr = ox + w / 2, oy + 4, 31
    glow(card, (gx - gr, gy - gr, gx + gr, gy + gr), VIOLET, 22, 110)
    # colar metalico
    ImageDraw.Draw(card).polygon(
        [(sc(gx - 26), sc(gy - 2)), (sc(gx + 26), sc(gy - 2)),
         (sc(gx + 20), sc(gy + 13)), (sc(gx - 20), sc(gy + 13))],
        fill=(22, 30, 44, 255), outline=rgba(SILVER, 120), width=max(1, sc(0.8)))
    gem = Image.new("RGBA", (sc(gr * 2 + 8), sc(gr * 2 + 8)), (0, 0, 0, 0))
    dg = ImageDraw.Draw(gem)
    c = gr + 4
    outer6 = hexagon(c, c, gr)
    dg.polygon([(x * S, y * S) for x, y in outer6], fill=(18, 13, 28, 255),
               outline=rgba(VIOLET_HI, 170), width=max(1, sc(1.2)))
    inner6 = hexagon(c, c, gr - 5)
    dg.polygon([(x * S, y * S) for x, y in inner6], fill=(38, 22, 58, 255))
    for i in range(6):
        a = -math.pi / 2 + i * math.tau / 6
        dg.line([(c * S, c * S), ((c + math.cos(a) * (gr - 5)) * S,
                                  (c + math.sin(a) * (gr - 5)) * S)],
                fill=rgba(VIOLET, 80), width=max(1, sc(0.8)))
    glow(gem, (gr - 14, gr - 14, gr + 14, gr + 14), VIOLET, 7, 90)
    put(card, gem, gx - c, gy - c)

    # ---- conteudo
    pos = Image.new("RGBA", (sc(w), sc(h)), (0, 0, 0, 0))
    layer = Image.new("RGBA", (sc(w), sc(h)), (0, 0, 0, 0))

    # cabecalho
    icon = prep_icon()
    face = prep_face()
    ix, iy, isz = 28, 38, 92
    glow(layer, (ix - 4, iy - 4, ix + isz + 4, iy + isz + 4), VIOLET, 16, 70)
    put(layer, clip_octagon(icon, isz, 15), ix, iy)
    ImageDraw.Draw(layer).polygon([(sc(ix + x), sc(iy + y)) for x, y in cpoly(0, 0, isz, isz, 15)],
                                  outline=rgba(SILVER, 170), width=max(1, sc(1.2)))
    ImageDraw.Draw(layer).polygon(
        [(sc(ix + x), sc(iy + y)) for x, y in cpoly(2.5, 2.5, isz - 2.5, isz - 2.5, 13)],
        outline=rgba(VIOLET, 90), width=max(1, sc(0.8)))

    tx = ix + isz + 18
    text(layer, tx, 36, "Adaga das Sombras", CINB, 19.5, (238, 230, 250), tr=0.2,
         shadow=1.1, sh_col=(0, 0, 0, 200))
    text(layer, tx, 62, "Veladas", CINB, 19.5, (238, 230, 250), tr=0.2,
         shadow=1.1, sh_col=(0, 0, 0, 200))
    # chip de raridade
    qw = chip(layer, tx, 96, "ÉPICO", h=17, size=8, color=VIOLET_HI,
              fill=(120, 60, 190, 46), border=(178, 107, 255, 150), pad=9, tr=1.6)
    text(layer, tx + qw + 8, 98, "Único-equipado", BODY, 10.2, MUTED, tr=0.3)
    text(layer, tx, 119, "Adaga", BODY, 10.8, TEXT, tr=0.3)
    text(layer, BX1, 119, "Uma Mão", BODY, 10.8, MUTED, tr=0.3, align="r")

    blade_rule(layer, BX0, BX1, 150, 120)

    # nivel + dano
    badge = cbox(54, 54, 7, [(0, (26, 34, 48, 250)), (1, (14, 20, 30, 250))],
                 border=(160, 182, 206, 140), bw=0.9)
    put(layer, badge, 28, 176)
    ImageDraw.Draw(layer).polygon([(sc(28 + x), sc(176 + y)) for x, y in cpoly(3, 3, 51, 51, 6)],
                                  outline=rgba(VIOLET, 70), width=max(1, sc(0.7)))
    text(layer, 55, 186, "70", CINB, 20, SILVER_HI, align="c", shadow=0.7)

    sx = 100
    w1 = text(layer, sx, 172, "65 - 121", SEMI, 16, (232, 240, 250))
    text(layer, sx + w1 + 6, 175, "Dano", BODY, 10.4, MUTED)
    w2 = text(layer, sx, 199, "1.80", BODY, 10.6, TEXT)
    text(layer, sx + w2 + 5, 199, "Velocidade", BODY, 10.6, MUTED)
    w3 = text(layer, sx, 216, "51.7", BODY, 10.6, TEXT)
    text(layer, sx + w3 + 5, 216, "Dano por segundo", BODY, 10.6, MUTED)

    # atributos em fichas
    ax = BX0
    for k, v in (("+7", "Força"), ("+15", "Agilidade")):
        label = k + "  " + v
        cw = tw(label, SEMI, 10.2, 0.5) + 34
        img = cbox(cw, 28, 5, [(0, (30, 40, 56, 220)), (1, (16, 23, 34, 220))],
                   border=(146, 168, 192, 70), bw=0.8)
        put(layer, img, ax, 244)
        diamond(ImageDraw.Draw(layer), ax + 13, 258, 3, rgba(VIOLET_HI, 220))
        text(layer, ax + 23, 251, label, SEMI, 10.2, TEXT, tr=0.5)
        ax += cw + 8

    # efeito de equipar
    eqy = 292
    ImageDraw.Draw(layer).rectangle([sc(BX0), sc(eqy), sc(BX0 + 3), sc(eqy + 46)],
                                   fill=rgba(VIOLET, 190))
    glow(layer, (BX0 - 2, eqy, BX0 + 5, eqy + 46), VIOLET, 8, 60)
    gy = eqy + 14
    ImageDraw.Draw(layer).polygon([(sc(BX0 + 18), sc(gy - 7)), (sc(BX0 + 25), sc(gy)),
                                   (sc(BX0 + 18), sc(gy + 7)), (sc(BX0 + 11), sc(gy))],
                                  fill=(20, 26, 38, 255), outline=rgba(SILVER, 170),
                                  width=max(1, sc(0.9)))
    text(layer, BX0 + 36, eqy + 8, "Equipar: aumenta em 1,0% a chance de", BODY, 10.2, TEXT)
    text(layer, BX0 + 36, eqy + 24, "acerto crítico.", BODY, 10.2, MUTED)

    blade_rule(layer, BX0, BX1, 356, 70)

    # conjunto
    wt = text(layer, BX0, 366, "Emblemas das Sombras Veladas", BODY, 10.6, SILVER_HI)
    text(layer, BX0 + wt + 6, 366, "0/3", SEMI, 10.6, VIOLET)
    for i in range(3):
        cx = BX1 - 8 - (2 - i) * 13
        pts = hexagon(cx, 373, 4.2)
        ImageDraw.Draw(layer).polygon([(sc(x), sc(y)) for x, y in pts],
                                      outline=rgba(SILVER, 110), width=max(1, sc(0.8)))
    for i, s in enumerate(("Anel das Sombras Veladas", "Manto das Sombras Veladas",
                           "Adaga das Sombras Veladas")):
        y = 388 + i * 18
        diamond(ImageDraw.Draw(layer), BX0 + 4, y + 6, 1.7, rgba(MUTED, 140))
        text(layer, BX0 + 14, y, s, BODY, 10, MUTED)

    b1 = text(layer, BX0, 446, "(3)", SEMI, 10.2, VIOLET)
    text(layer, BX0 + b1 + 4, 446, "Conjunto:", SEMI, 10.2, SILVER_HI)
    text(layer, BX0, 461, "Reduz em 10 o custo da sua habilidade", BODY, 10, MUTED)
    text(layer, BX0, 476, "Relâmpago.", BODY, 10, MUTED)

    # vinculo em fichas
    bx = BX0
    bx += chip(layer, bx, 500, "VINCULA AO RECOLHER", h=19, size=7.6, color=GREEN,
               fill=(24, 70, 46, 90), border=(72, 214, 130, 110), tr=1.1) + 6
    bx += chip(layer, bx, 500, "ÚNICO-EQUIPADO", h=19, size=7.6, color=TEXT,
               fill=(255, 255, 255, 10), border=(150, 172, 194, 70), tr=1.1) + 6
    chip(layer, bx, 500, "NV 60", h=19, size=7.6, color=RED,
         fill=(80, 30, 30, 90), border=(228, 96, 84, 110), tr=1.1)
    text(layer, BX0, 526, "Você não coletou esta aparência", BODY, 9.4, DIM)
    text(layer, BX0, 540, "Sem preço de venda", BODY, 9.4, DIM)

    # ---------------- 01 onde obter
    eyebrow(layer, 1, "ONDE OBTER", 578)
    ob = cbox(464, 56, 8, [(0, (20, 28, 41, 235)), (1, (11, 17, 27, 235))],
              border=(150, 172, 196, 70), bw=0.9)
    put(layer, ob, BX0, 602)
    face_img = clip_octagon(face, 40, 8)
    put(layer, face_img, BX0 + 10, 610)
    ImageDraw.Draw(layer).polygon([(sc(BX0 + 10 + x), sc(610 + y)) for x, y in cpoly(0, 0, 40, 40, 8)],
                                  outline=rgba(SILVER, 130), width=max(1, sc(0.9)))
    text(layer, BX0 + 60, 609, "MISSÃO", BODY, 7.6, MUTED, tr=1.2)
    text(layer, BX0 + 60, 623, "Adagas das Sombras Veladas", SEMI, 11, (236, 244, 252))
    cw = tw("Recompensas ›", BODY, 9, 0.5) + 24
    put(layer, cbox(cw, 24, 5, [(0, (32, 38, 52, 220)), (1, (18, 23, 34, 220))],
                    border=(196, 214, 236, 110), bw=0.8), BX1 - 12 - cw, 618)
    text(layer, BX1 - 12 - cw / 2, 623, "Recompensas ›", BODY, 9, SILVER, tr=0.5, align="c")

    # ---------------- 02 chance de drop
    eyebrow(layer, 2, "CHANCE DE DROP", 680)
    db = cbox(464, 88, 8, [(0, (20, 28, 41, 235)), (1, (11, 17, 27, 235))],
              border=(150, 172, 196, 70), bw=0.9)
    put(layer, db, BX0, 702)
    text(layer, BX0 + 14, 714, "100", CINB, 26, CYAN)
    text(layer, BX0 + 14 + tw("100", CINB, 26) + 1, 720, "%", SEMI, 11, CYAN)
    text(layer, BX0 + 86, 714, "Queda Garantida", SEMI, 12, (236, 244, 252))
    text(layer, BX0 + 86, 731, "Praticamente sempre", BODY, 9.6, MUTED)

    # medidor com ticks
    mx0, mx1, my = BX0 + 86, BX1 - 14, 754
    put(layer, cbox(mx1 - mx0, 6, 2, [(0, (120, 170, 200, 42)), (1, (120, 170, 200, 42))]),
        mx0, my)
    put(layer, cbox(mx1 - mx0, 6, 2, [(0, (111, 227, 255, 255)), (1, (70, 180, 225, 255))]),
        mx0, my)
    glow(layer, (mx0, my - 2, mx1, my + 8), CYAN, 6, 55)
    for i in range(21):
        x = mx0 + (mx1 - mx0) * i / 20
        hline(layer, x, x, my + 9, CYAN if i % 5 == 0 else SILVER, 120 if i % 5 == 0 else 55,
              w=0.7)

    # ---------------- provador 3d
    btn = cbox(464, 44, 7, [(0, (40, 50, 66, 245)), (0.5, (22, 29, 42, 248)),
                            (1, (14, 19, 28, 248))],
               border=(186, 204, 226, 130), bw=1.0)
    put(layer, btn, BX0, 812)
    hline(layer, BX0 + 10, BX1 - 10, 813, SILVER_HI, 26)
    bw_ = tw("PROVADOR 3D", CIN, 10.2, 2.4)
    total = 14 + 9 + bw_
    gx2 = (BX0 + BX1) / 2 - total / 2
    # cubo wireframe
    ccx, ccy, cs = gx2 + 7, 834, 7.4
    d = ImageDraw.Draw(layer)
    d.polygon([(sc(ccx), sc(ccy - cs)), (sc(ccx + cs * 0.9), sc(ccy - cs * 0.5)),
               (sc(ccx), sc(ccy)), (sc(ccx - cs * 0.9), sc(ccy - cs * 0.5))],
              outline=rgba(SILVER_HI), width=max(1, sc(1.0)))
    d.line([(sc(ccx), sc(ccy)), (sc(ccx), sc(ccy + cs))], fill=rgba(SILVER_HI), width=max(1, sc(1.0)))
    d.line([(sc(ccx - cs * 0.9), sc(ccy - cs * 0.5)), (sc(ccx - cs * 0.9), sc(ccy + cs * 0.5)),
            (sc(ccx), sc(ccy + cs)), (sc(ccx + cs * 0.9), sc(ccy + cs * 0.5)),
            (sc(ccx + cs * 0.9), sc(ccy - cs * 0.5))],
           fill=rgba(SILVER_HI), width=max(1, sc(1.0)))
    text(layer, gx2 + 22, 824, "PROVADOR 3D", CIN, 10.2, SILVER_HI, tr=2.4)
    text(layer, (BX0 + BX1) / 2, 862, "arraste para girar   ·   scroll para aproximar",
         BODY, 8.4, (120, 138, 156, 255), tr=0.5, align="c")

    # rodape
    hline(layer, BX0, BX1, 876, STEEL, 160)
    diamond(ImageDraw.Draw(layer), (BX0 + BX1) / 2, 876, 2.2, rgba(SILVER, 150))
    text(layer, (BX0 + BX1) / 2, 884, "AZAATH  ·  ESPÓLIO", CIN, 7, (170, 186, 205, 150),
         tr=2.6, align="c")

    put(card, layer, ox, oy)

    return card


def compose(annot=False):
    CW, CHh = CARD_W + 60, CARD_H + 100
    padx, pady = (110, 90) if not annot else (230, 110)
    bw, bh = CW + padx * 2, CHh + pady * 2
    bg = make_bg(sc(bw), sc(bh))
    card = build_card()
    bg.alpha_composite(card, (sc(padx), sc(pady)))
    if not annot:
        return bg

    ox, oy = 30, 64
    zones = [
        (1, "CABEÇALHO", "ícone, nome, raridade, tipo", 40, 140, "l"),
        (2, "FICHA", "dano, atributos, efeito, conjunto", 240, 380, "l"),
        (3, "VÍNCULO", "restrições em fichas", 500, 545, "l"),
        (4, "ONDE OBTER", "missão e recompensa", 566, 646, "r"),
        (5, "CHANCE DE DROP", "número, medidor e ticks", 664, 776, "r"),
        (6, "PROVADOR 3D", "ação principal", 800, 844, "r"),
    ]
    for n, title, desc, y0, y1, side in zones:
        cy = pady + oy + (y0 + y1) / 2
        if side == "l":
            lx = padx + 10
            ImageDraw.Draw(bg).line([(sc(padx + ox - 4), sc(cy)), (sc(lx), sc(cy))],
                                    fill=rgba(SILVER, 110), width=max(1, sc(0.9)))
            _dot(bg, lx, cy, n)
            text(bg, 12, cy - 21, title, CIN, 9.6, SILVER, tr=1.6)
            text(bg, 12, cy - 7, desc, BODY, 9, MUTED)
        else:
            lx = padx + ox + CARD_W + 10
            ImageDraw.Draw(bg).line([(sc(padx + ox + CARD_W + 4), sc(cy)), (sc(lx), sc(cy))],
                                    fill=rgba(SILVER, 110), width=max(1, sc(0.9)))
            _dot(bg, lx, cy, n)
            text(bg, lx + 16, cy - 21, title, CIN, 9.6, SILVER, tr=1.6)
            text(bg, lx + 16, cy - 7, desc, BODY, 9, MUTED)

    text(bg, padx + CW / 2, pady + 28, "CARD DO ESPÓLIO  ·  CONCEITO 02", CIN, 12, SILVER,
         tr=4.2, align="c")
    text(bg, padx + CW / 2, pady + CHh + 34,
         "obsidiana  ·  bisel frio  ·  gema-sigilo  ·  seções numeradas", BODY, 9.4, MUTED,
         tr=0.6, align="c")
    return bg


def _dot(img, x, y, n):
    d = ImageDraw.Draw(img)
    d.ellipse([sc(x - 8.5), sc(y - 8.5), sc(x + 8.5), sc(y + 8.5)], fill=(8, 12, 20, 255),
              outline=rgba(SILVER, 190), width=max(1, sc(0.9)))
    text(img, x, y - 5, str(n), CIN, 8.6, SILVER_HI, align="c")


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    a = compose(False)
    a.save(os.path.join(OUT, "conceito-card-v2.png"))
    print("v2", a.size)
    b = compose(True)
    b.save(os.path.join(OUT, "conceito-card-v2-estrutura.png"))
    print("v2 estrutura", b.size)
