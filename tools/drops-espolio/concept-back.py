# -*- coding: utf-8 -*-
"""Arte do CARD DE FUNDO do Espolio (o que fica atras).

O card do item, "Onde obter", "Chance de drop" e "Provador 3D" NAO sao
redesenhados: aparecem aqui reproduzidos como estao hoje, so para mostrar
o encaixe. A arte nova e a placa de tras (moldura, capitel, base, laterais).

Saidas:
  out/conceito-fundo.png        -> so a arte do card de fundo
  out/conceito-montado.png      -> fundo + conteudo atual por cima
"""
import os, math, random
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "out")
FONTS = os.path.join(ROOT, "..", "..", "AzaathUI", "Media", "Fonts")
S = 2

W, H = 420, 880
CH = 22
FR = 12                 # espessura da moldura
CREST = 46              # altura do capitel
BASE = 46               # altura da base

CIN = "Cinzel-Regular.ttf"
CINB = "Cinzel-Bold.ttf"
BODY = "SegoeUI-Regular.ttf"
SEMI = "SegoeUI-Semibold.ttf"

SILVER = (198, 214, 232)
SILVER_HI = (236, 244, 252)
STEEL = (62, 78, 98)
TEXT = (214, 226, 238)
MUTED = (146, 164, 182)
DIM = (112, 129, 146)
CYAN = (111, 227, 255)
VIOLET = (178, 107, 255)
LAV = (226, 205, 255)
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


def shape(size, pts, stops, border=None, bw=1.0, inset=None):
    w, h = sc(size[0]), sc(size[1])
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.paste(vgrad(w, h, stops), (0, 0), poly_mask(pts, (w, h)))
    if border is not None:
        ImageDraw.Draw(img).polygon([(x * S, y * S) for x, y in (inset or pts)],
                                    outline=rgba(border), width=max(1, sc(bw)))
    return img


def put(dst, src, x, y):
    dst.alpha_composite(src, (sc(x), sc(y)))


def glow(dst, box, color, blur=14, alpha=90):
    x0, y0, x1, y1 = box
    w, h = max(1, sc(x1 - x0)), max(1, sc(y1 - y0))
    pad = int(blur * S * 2) + 4
    g = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))
    ImageDraw.Draw(g).ellipse([pad, pad, pad + w - 1, pad + h - 1], fill=rgba(color, alpha))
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


RUNE = {
    "a": [(0.5, 0), (0.5, 1), (0.5, 0.4), (0.1, 0.15)],
    "r": [(0.2, 0), (0.2, 1), (0.2, 0.1), (0.75, 0.25), (0.2, 0.5), (0.8, 0.95)],
    "k": [(0.8, 0), (0.2, 0.5), (0.8, 1)],
    "x": [(0.5, 0), (0.5, 1), (0.2, 0.2), (0.8, 0.5), (0.2, 0.8)],
    "t": [(0.5, 0), (0.5, 1), (0.15, 0.25), (0.85, 0.25)],
    "d": [(0.2, 0), (0.2, 1), (0.8, 0), (0.8, 1), (0.2, 0.5), (0.8, 0.5)],
}


def rune(dst, kind, x, y, size, color):
    d = ImageDraw.Draw(dst)
    pts = RUNE[kind]
    d.line([((x + px * size) * S, (y + py * size) * S) for px, py in pts],
           fill=rgba(color), width=max(1, sc(0.8)), joint="curve")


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
    img = vgrad(w, h, [(0, (3, 6, 11, 255)), (0.34, (6, 11, 20, 255)),
                       (0.72, (5, 9, 16, 255)), (1, (2, 4, 8, 255))])
    add_radial(img, (w * 0.28, h * 0.08), w * 0.80, (40, 92, 132), 50, 2.3)
    add_radial(img, (w * 0.78, h * 0.30), w * 0.44, (70, 40, 120), 44, 2.5)
    lay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(lay)
    cx, cy, r = w / 2, h * 0.52, h * 0.40
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(180, 200, 222, 12), width=max(1, S))
    for i in range(48):
        a = i * math.tau / 48
        r0, r1 = r * 0.97, r * (1.03 if i % 4 == 0 else 1.012)
        d.line([(cx + math.cos(a) * r0, cy + math.sin(a) * r0),
                (cx + math.cos(a) * r1, cy + math.sin(a) * r1)],
               fill=(180, 200, 222, 20 if i % 4 == 0 else 8), width=max(1, int(S * 0.5)))
    lay = lay.filter(ImageFilter.GaussianBlur(S * 0.6))
    img.alpha_composite(lay)
    rnd = random.Random(9)
    dust = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dust)
    for _ in range(170):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        rr = rnd.uniform(0.3, 1.4) * S
        dd.ellipse([x - rr, y - rr, x + rr, y + rr], fill=(208, 228, 250, rnd.randint(6, 24)))
    img.alpha_composite(dust.filter(ImageFilter.GaussianBlur(S * 0.6)))
    yy, xx = np.mgrid[0:h, 0:w]
    nx = (xx - w / 2) / (w / 2)
    ny = (yy - h / 2) / (h / 2)
    v = np.clip(np.sqrt(nx ** 2 * 0.55 + ny ** 2 * 0.8) - 0.30, 0, 1) ** 1.6
    a = np.asarray(img).astype(np.float32)
    a[..., :3] *= (1 - 0.64 * v)[..., None]
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")
    arr = np.asarray(img).astype(np.float32)
    arr[..., :3] = np.clip(arr[..., :3] + np.random.default_rng(4).normal(0, 2.1, arr[..., :3].shape), 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


# --------------------------------------------------------------------------- card de tras
def build_back():
    CW, CHh = W + 56, H + 96
    card = Image.new("RGBA", (sc(CW), sc(CHh)), (0, 0, 0, 0))
    ox, oy = 28, 48

    # sombra + halo
    sh = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).polygon([(sc(ox + x), sc(oy + y + 8)) for x, y in cpoly(0, 0, W, H, CH)],
                               fill=(0, 0, 0, 215))
    card.alpha_composite(sh.filter(ImageFilter.GaussianBlur(sc(16))))
    halo = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(halo).polygon([(sc(ox + x), sc(oy + y)) for x, y in cpoly(0, 0, W, H, CH)],
                                 fill=(70, 120, 170, 80))
    card.alpha_composite(halo.filter(ImageFilter.GaussianBlur(sc(18))))

    outer = cpoly(0, 0, W, H, CH)

    # moldura metalica
    metal = shape((W, H), outer,
                  [(0, (86, 104, 128, 255)), (0.14, (44, 56, 74, 255)),
                   (0.5, (23, 30, 42, 255)), (0.86, (34, 44, 60, 255)),
                   (1, (74, 92, 118, 255))],
                  border=(176, 196, 218, 150), bw=0.9)
    put(card, metal, ox, oy)
    d = ImageDraw.Draw(card)
    d.line([(sc(ox + CH), sc(oy + 1.1)), (sc(ox + W - CH), sc(oy + 1.1))],
           fill=(230, 240, 252, 90), width=max(1, sc(1.2)))
    d.line([(sc(ox + 1.1), sc(oy + CH)), (sc(ox + 1.1), sc(oy + H - CH))],
           fill=(206, 226, 246, 55), width=max(1, sc(1.0)))

    # sulco escuro + fio interno
    groove = shape((W, H), outer, [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
                   border=(4, 6, 10, 235), bw=2.2,
                   inset=cpoly(FR - 3, FR - 3, W - FR + 3, H - FR + 3, CH - 2))
    put(card, groove, ox, oy)

    # placa
    px0, py0 = FR, FR
    pw, ph = W - FR * 2, H - FR * 2
    plate = shape((pw, ph), cpoly(0, 0, pw, ph, CH - 6),
                  [(0, (19, 26, 38, 255)), (0.28, (12, 17, 26, 255)),
                   (0.72, (9, 13, 20, 255)), (1, (6, 9, 14, 255))])
    put(card, plate, ox + px0, oy + py0)
    # fio claro interno
    edge = shape((pw, ph), cpoly(0, 0, pw, ph, CH - 6), [(0, (0, 0, 0, 0)), (1, (0, 0, 0, 0))],
                 border=(178, 198, 220, 55), bw=0.8,
                 inset=cpoly(1, 1, pw - 1, ph - 1, CH - 6))
    put(card, edge, ox + px0, oy + py0)

    # textura: estrias + brilho superior
    tex = Image.new("RGBA", (sc(pw), sc(ph)), (0, 0, 0, 0))
    dt = ImageDraw.Draw(tex)
    for i in range(-30, 120):
        x = i * 10
        dt.line([(x * S, 0), ((x + 300) * S, ph * S)], fill=(198, 220, 246, 5), width=max(1, sc(0.6)))
    dt.ellipse([sc(-60), sc(-160), sc(pw * 0.9), sc(150)], fill=(120, 170, 210, 26))
    tex = tex.filter(ImageFilter.GaussianBlur(sc(10)))
    tex.putalpha(Image.composite(tex.split()[3], Image.new("L", tex.size, 0),
                                 poly_mask(cpoly(0, 0, pw, ph, CH - 6), tex.size)))
    put(card, tex, ox + px0, oy + py0)

    # sigilo grande apagado no centro da placa
    sg = Image.new("RGBA", (sc(pw), sc(ph)), (0, 0, 0, 0))
    ds = ImageDraw.Draw(sg)
    ccx, ccy, rr = pw / 2, ph * 0.47, 104
    pts = [(ccx + math.cos(-math.pi / 2 + i * math.tau / 6) * rr,
            ccy + math.sin(-math.pi / 2 + i * math.tau / 6) * rr) for i in range(6)]
    ds.polygon([(x * S, y * S) for x, y in pts], outline=(184, 208, 238, 40), width=max(1, sc(1.0)))
    pts2 = [(ccx + (x / S - ccx) * 0.78, ccy + (y / S - ccy) * 0.78) for x, y in
            [(x * S, y * S) for x, y in pts]]
    ds.polygon([(x * S, y * S) for x, y in pts2], outline=(184, 208, 238, 22), width=max(1, sc(0.8)))
    for i in range(6):
        a = -math.pi / 2 + i * math.tau / 6
        ds.line([(ccx * S, ccy * S), ((ccx + math.cos(a) * rr * 0.78) * S,
                                      (ccy + math.sin(a) * rr * 0.78) * S)],
                fill=(184, 208, 238, 20), width=max(1, sc(0.7)))
    # anel externo tracejado + runas do selo
    for i in range(24):
        a0 = i * math.tau / 24
        ds.arc([(ccx - rr * 1.18) * S, (ccy - rr * 1.18) * S, (ccx + rr * 1.18) * S,
                (ccy + rr * 1.18) * S], math.degrees(a0), math.degrees(a0) + 8,
               fill=(184, 208, 238, 26), width=max(1, sc(1.0)))
    sg = sg.filter(ImageFilter.GaussianBlur(sc(0.6)))
    put(card, sg, ox + px0, oy + py0)

    # fios verticais nas sarjetas
    for gx2 in (px0 + 9, W - px0 - 9):
        hline(card, gx2, gx2, 0, (0, 0, 0, 0), 0)
        ImageDraw.Draw(card).line([(sc(ox + gx2), sc(oy + FR + CREST + 8)),
                                   (sc(ox + gx2), sc(oy + H - FR - BASE - 8))],
                                  fill=(176, 198, 222, 34), width=max(1, sc(0.7)))

    # capitel (topo)
    cap_pts = cpoly(FR + 10, FR + 4, W - FR - 10, FR + CREST, 10)
    cap = shape((pw - 20, CREST - 2), cpoly(0, 0, pw - 20, CREST - 2, 10),
                [(0, (44, 56, 74, 255)), (0.5, (24, 32, 44, 255)), (1, (16, 22, 32, 255))],
                border=(150, 172, 196, 90), bw=0.8)
    put(card, cap, ox + FR + 10, oy + FR + 2)
    cy0 = oy + FR + 2
    d.line([(sc(ox + FR + 16), sc(cy0 + 9)), (sc(ox + W - FR - 16), sc(cy0 + 9))],
           fill=(196, 216, 238, 45), width=max(1, sc(0.7)))
    d.line([(sc(ox + FR + 16), sc(cy0 + CREST - 11)), (sc(ox + W - FR - 16), sc(cy0 + CREST - 11))],
           fill=(12, 16, 24, 200), width=max(1, sc(0.9)))
    # gema central
    gx, gy = ox + W / 2, cy0 + CREST / 2 + 1
    glow(card, (gx - 16, gy - 16, gx + 16, gy + 16), CYAN, 12, 90)
    d.polygon([(sc(gx), sc(gy - 11)), (sc(gx + 9), sc(gy)), (sc(gx), sc(gy + 11)), (sc(gx - 9), sc(gy))],
              fill=(18, 30, 40, 255), outline=rgba(SILVER_HI, 200), width=max(1, sc(1.0)))
    d.polygon([(sc(gx), sc(gy - 6)), (sc(gx + 5), sc(gy)), (sc(gx), sc(gy + 6)), (sc(gx - 5), sc(gy))],
              fill=(120, 226, 250, 235))
    diamond(d, gx, gy, 2, (250, 255, 255, 255))
    # brackets do capitel
    for bx in (ox + FR + 18, ox + W - FR - 18):
        d.line([(sc(bx), sc(cy0 + 12)), (sc(bx), sc(cy0 + CREST - 14))],
               fill=(170, 190, 214, 120), width=max(1, sc(1.4)))
    # asas gravadas ladeando a gema
    for sgn in (-1, 1):
        x0 = gx + sgn * 26
        for k in range(3):
            d.line([(sc(x0 + sgn * k * 9), sc(cy0 + 14)), (sc(x0 + sgn * k * 9 + sgn * 5), sc(cy0 + 22)),
                    (sc(x0 + sgn * k * 9), sc(cy0 + 30))],
                   fill=(180, 200, 222, 60 - k * 12), width=max(1, sc(0.8)))
    # sombra sob o capitel
    shc = Image.new("RGBA", card.size, (0, 0, 0, 0))
    ImageDraw.Draw(shc).rectangle([sc(ox + FR + 12), sc(cy0 + CREST + 1),
                                   sc(ox + W - FR - 12), sc(cy0 + CREST + 12)],
                                  fill=(0, 0, 0, 140))
    card.alpha_composite(shc.filter(ImageFilter.GaussianBlur(sc(4))))

    # base
    by = oy + H - FR - BASE + 2
    base = shape((pw - 20, BASE - 2), cpoly(0, 0, pw - 20, BASE - 2, 10),
                 [(0, (16, 22, 32, 255)), (0.55, (25, 33, 45, 255)), (1, (14, 19, 28, 255))],
                 border=(150, 172, 196, 80), bw=0.8)
    put(card, base, ox + FR + 10, by)
    d.line([(sc(ox + FR + 16), sc(by + 10)), (sc(ox + W - FR - 16), sc(by + 10))],
           fill=(196, 216, 238, 40), width=max(1, sc(0.7)))
    d.line([(sc(ox + FR + 16), sc(by + BASE - 12)), (sc(ox + W - FR - 16), sc(by + BASE - 12))],
           fill=(10, 14, 20, 200), width=max(1, sc(0.9)))
    text(card, ox + W / 2, by + 16, "AZAATH  ·  ESPÓLIO", CIN, 6.8, (168, 186, 206, 150),
         tr=2.6, align="c")

    # cantoneiras + rebites
    for cx, cy, sx, sy in ((FR + 6, FR + 6, 1, 1), (W - FR - 6, FR + 6, -1, 1),
                           (FR + 6, H - FR - 6, 1, -1), (W - FR - 6, H - FR - 6, -1, -1)):
        d.line([((ox + cx) * S, (oy + cy + sy * 15) * S), ((ox + cx) * S, (oy + cy) * S),
                ((ox + cx + sx * 15) * S, (oy + cy) * S)],
               fill=rgba(SILVER, 80), width=max(1, sc(1.0)))
        d.ellipse([(ox + cx + sx * 5 - 1.4) * S, (oy + cy + sy * 5 - 1.4) * S,
                   (ox + cx + sx * 5 + 1.4) * S, (oy + cy + sy * 5 + 1.4) * S],
                  fill=rgba(SILVER_HI, 150))

    # runas nas laterais
    for i, k in enumerate("arkxtd"):
        rune(card, k, ox + FR + 3, oy + 120 + i * 92, 8, (170, 194, 220, 45))
        rune(card, "arkxtd"[::-1][i], ox + W - FR - 11, oy + 120 + i * 92, 8, (170, 194, 220, 45))

    return card, ox, oy


# --------------------------------------------------------------------------- conteudo atual (reproducao)
def build_item_card(w=368, h=444):
    img = Image.new("RGBA", (sc(w), sc(h)), (0, 0, 0, 0))
    glow(img, (0, 0, w, h), (150, 80, 230), 10, 60)
    body = cbox(w, h, 8, [(0, (13, 18, 28, 244)), (0.5, (9, 13, 21, 244)), (1, (7, 10, 17, 246))],
                border=(168, 110, 240, 190), bw=1.2)
    put(img, body, 0, 0)
    d = ImageDraw.Draw(img)

    # cabecalho
    icon = Image.open(os.path.join(ROOT, "concept.png")).convert("RGB").crop((2104, 316, 2200, 412))
    hh, ss, vv = icon.convert("HSV").split()
    hh = hh.point(lambda x: (x - 34) % 256)
    icon = Image.merge("HSV", (hh, ss, vv)).convert("RGB").resize((sc(50), sc(50)), Image.LANCZOS).convert("RGBA")
    put(img, icon, 12, 12)
    d.rectangle([sc(12), sc(12), sc(62), sc(62)], outline=rgba((176, 132, 240, 190)), width=max(1, sc(1.0)))
    tx = 74
    text(img, tx, 12, "Adaga das Sombras", BODY, 13.4, LAV, shadow=0.8)
    text(img, tx, 29, "Veladas", BODY, 13.4, LAV, shadow=0.8)
    text(img, tx, 48, "Épico", BODY, 9.6, VIOLET)
    text(img, tx + 30, 48, "·  Único-equipado", BODY, 9.6, MUTED)
    text(img, tx, 63, "Adaga", BODY, 9.8, TEXT)
    text(img, w - 14, 63, "Uma Mão", BODY, 9.8, MUTED, align="r")
    hline(img, 12, w - 12, 80, VIOLET, 60, 0.8)

    # nivel / dano
    d.polygon([(sc(12 + 22), sc(88)), (sc(12 + 40), sc(98)), (sc(12 + 40), sc(120)),
               (sc(12 + 22), sc(130)), (sc(12 + 4), sc(120)), (sc(12 + 4), sc(98))],
              fill=(12, 17, 26, 255), outline=rgba((176, 132, 240, 150)), width=max(1, sc(0.9)))
    text(img, 34, 96, "70", CINB, 14, (238, 230, 250), align="c")
    sx = 62
    w1 = text(img, sx, 86, "65 - 121", SEMI, 11.6, (232, 240, 250))
    text(img, sx + w1 + 4, 87, "Dano", BODY, 9.2, MUTED)
    text(img, sx, 104, "1.80 Velocidade", BODY, 9.2, MUTED)
    text(img, sx, 119, "51.7 Dano por segundo", BODY, 9.2, MUTED)
    hline(img, 12, w - 12, 140, (120, 140, 165), 45, 0.8)

    # atributos
    text(img, 14, 149, "+7 Força", BODY, 9.8, TEXT)
    text(img, 14, 165, "+15 Agilidade", BODY, 9.8, TEXT)

    # equipar
    eqy = 186
    d.rectangle([sc(14), sc(eqy), sc(w - 14), sc(eqy + 42)], fill=(255, 255, 255, 8),
                outline=rgba((120, 150, 180, 50)), width=max(1, sc(0.7)))
    d.ellipse([sc(22), sc(eqy + 12), sc(34), sc(eqy + 24)], fill=(22, 28, 40, 255),
              outline=rgba(GOLD, 150), width=max(1, sc(0.7)))
    diamond(d, 28, eqy + 18, 3.4, GOLD)
    text(img, 40, eqy + 7, "Equipar: aumenta em 1,0% a chance de", BODY, 9.2, TEXT)
    text(img, 40, eqy + 21, "acerto crítico.", BODY, 9.2, MUTED)
    hline(img, 12, w - 12, 240, (120, 140, 165), 45, 0.8)

    # conjunto
    wt = text(img, 14, 248, "Emblemas das Sombras Veladas", BODY, 9.6, GOLD)
    text(img, 14 + wt + 4, 248, "(0/3)", SEMI, 9.6, GOLD)
    for i, s in enumerate(("Anel das Sombras Veladas", "Manto das Sombras Veladas",
                           "Adaga das Sombras Veladas")):
        y = 266 + i * 16
        text(img, 18, y, "· " + s, BODY, 9.0, MUTED)
    b1 = text(img, 14, 316, "(3)", SEMI, 9.2, GOLD)
    text(img, 14 + b1 + 3, 316, "Conjunto:", SEMI, 9.2, GOLD)
    text(img, 14, 330, "Reduz em 10 o custo da sua habilidade", BODY, 9.0, MUTED)
    text(img, 14, 344, "Relâmpago.", BODY, 9.0, MUTED)
    hline(img, 12, w - 12, 360, (120, 140, 165), 45, 0.8)

    # vinculo
    text(img, 14, 368, "Vincular-se ao ser recolhido", BODY, 9.0, GREEN)
    text(img, 14, 382, "Único-equipado", BODY, 9.0, TEXT)
    text(img, 14, 396, "Requer Nível 60", BODY, 9.0, RED)
    text(img, 14, 412, "Você não coletou esta aparência", BODY, 9.0, DIM)
    text(img, 14, 427, "Sem preço de venda", BODY, 9.0, DIM)
    return img


def build_sections(w=368):
    h = 300
    img = Image.new("RGBA", (sc(w), sc(h)), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # ONDE OBTER
    label(img, "ONDE OBTER", 0, w)
    box = cbox(w, 54, 7, [(0, (17, 25, 37, 235)), (1, (10, 16, 25, 235))],
               border=(130, 152, 176, 70), bw=0.8)
    put(img, box, 0, 20)
    face = Image.open(os.path.join(ROOT, "concept.png")).convert("RGB").crop((2116, 1056, 2212, 1152))
    face = face.resize((sc(36), sc(36)), Image.LANCZOS).convert("RGBA")
    put(img, face, 10, 29)
    d.rectangle([sc(10), sc(29), sc(46), sc(65)], outline=rgba((160, 180, 205, 110)), width=max(1, sc(0.8)))
    text(img, 54, 27, "Missão", BODY, 8.2, MUTED, tr=0.6)
    text(img, 54, 41, "Adagas das Sombras Veladas", SEMI, 9.8, (236, 244, 252))
    cw = tw("Recompensas", BODY, 8.2, 0.4) + 18
    put(img, cbox(cw, 20, 4, [(0, (28, 24, 15, 225)), (1, (18, 15, 9, 225))],
                  border=(180, 150, 90, 120), bw=0.8), w - 10 - cw, 37)
    text(img, w - 10 - cw / 2, 41, "Recompensas", BODY, 8.2, GOLD, tr=0.4, align="c")

    # CHANCE DE DROP
    label(img, "CHANCE DE DROP", 92, w)
    box2 = cbox(w, 64, 7, [(0, (17, 25, 37, 235)), (1, (10, 16, 25, 235))],
                border=(130, 152, 176, 70), bw=0.8)
    put(img, box2, 0, 112)
    rc = (46, 144)
    d.ellipse([sc(rc[0] - 21), sc(rc[1] - 21), sc(rc[0] + 21), sc(rc[1] + 21)],
              outline=(110, 150, 180, 60), width=max(1, sc(2.6)))
    d.arc([sc(rc[0] - 21), sc(rc[1] - 21), sc(rc[0] + 21), sc(rc[1] + 21)], -90, 270,
          fill=rgba(CYAN, 255), width=max(1, sc(2.6)))
    text(img, rc[0], rc[1] - 6, "100%", CIN, 8.6, CYAN, align="c")
    text(img, 80, 122, "Queda Garantida", SEMI, 10.4, (236, 244, 252))
    text(img, 80, 138, "Praticamente sempre", BODY, 8.6, MUTED)
    put(img, cbox(w - 96, 4, 2, [(0, (110, 160, 190, 45)), (1, (110, 160, 190, 45))]), 80, 158)
    put(img, cbox(w - 96, 4, 2, [(0, (111, 227, 255, 255)), (1, (80, 190, 235, 255))]), 80, 158)

    # PROVADOR 3D
    btn = cbox(w, 38, 6, [(0, (32, 42, 58, 240)), (0.5, (20, 27, 39, 243)), (1, (13, 18, 27, 243))],
               border=(150, 172, 196, 120), bw=0.9)
    put(img, btn, 0, 196)
    bw_ = tw("PROVADOR 3D", CIN, 9.0, 2.4)
    total = 11 + 8 + bw_
    gx = w / 2 - total / 2
    cx, cy, cs = gx + 5.5, 215, 6.2
    d.polygon([(sc(cx), sc(cy - cs)), (sc(cx + cs * 0.9), sc(cy - cs * 0.5)), (sc(cx), sc(cy)),
               (sc(cx - cs * 0.9), sc(cy - cs * 0.5))],
              outline=rgba(SILVER_HI), width=max(1, sc(0.9)))
    d.line([(sc(cx), sc(cy)), (sc(cx), sc(cy + cs))], fill=rgba(SILVER_HI), width=max(1, sc(0.9)))
    d.line([(sc(cx - cs * 0.9), sc(cy - cs * 0.5)), (sc(cx - cs * 0.9), sc(cy + cs * 0.5)),
            (sc(cx), sc(cy + cs)), (sc(cx + cs * 0.9), sc(cy + cs * 0.5)),
            (sc(cx + cs * 0.9), sc(cy - cs * 0.5))], fill=rgba(SILVER_HI), width=max(1, sc(0.9)))
    text(img, gx + 19, 205, "PROVADOR 3D", CIN, 9.0, SILVER_HI, tr=2.4)
    return img


def label(dst, s, y, w):
    total = tw(s, CIN, 9.4, 3.0)
    cx = w / 2
    hline(dst, 4, cx - total / 2 - 8, y + 5, (190, 160, 100), 70, 0.8)
    hline(dst, cx + total / 2 + 8, w - 4, y + 5, (190, 160, 100), 70, 0.8)
    diamond(dst, cx - total / 2 - 10, y + 5, 1.6, (232, 196, 120, 190))
    diamond(dst, cx + total / 2 + 10, y + 5, 1.6, (232, 196, 120, 190))
    text(dst, cx, y, s, CIN, 9.4, GOLD, tr=3.0, align="c")


# --------------------------------------------------------------------------- composicoes
def compose(mounted=False):
    padx, pady = 110, 80
    bw, bh = W + 56 + padx * 2, H + 96 + pady * 2
    bg = make_bg(sc(bw), sc(bh))
    back, ox, oy = build_back()
    if mounted:
        cont = Image.new("RGBA", back.size, (0, 0, 0, 0))
        cx0, cy0 = ox + FR + 16, oy + FR + CREST + 30
        cw = 368
        item = build_item_card(cw, 444)
        put(cont, item, cx0, cy0)
        sec = build_sections(cw)
        put(cont, sec, cx0, cy0 + 444 + 16)
        back.alpha_composite(cont)
    bg.alpha_composite(back, (sc(padx), sc(pady)))
    return bg


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    a = compose(False)
    a.save(os.path.join(OUT, "conceito-fundo.png"))
    print("fundo", a.size)
    b = compose(True)
    b.save(os.path.join(OUT, "conceito-montado.png"))
    print("montado", b.size)
