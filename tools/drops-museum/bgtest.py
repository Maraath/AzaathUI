# Teste de veios do mármore: gera 4 variantes em meia escala lado a lado.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = r"D:\ProjectAzaath\tools\drops-museum\art"
rng = np.random.default_rng(3)
W, H = 960, 540


def fbm(w, h, octaves=6, base=4, gain=0.5, seed=0):
    r = np.random.default_rng(seed)
    acc = np.zeros((h, w), np.float32); amp = 1.0; tot = 0.0
    for o in range(octaves):
        res = base * (2 ** o)
        g = (r.random((res + 1, res + 1)) * 255).astype(np.uint8)
        acc += np.asarray(Image.fromarray(g, "L").resize((w, h), Image.BICUBIC), np.float32) / 255 * amp
        tot += amp; amp *= gain
    return acc / tot


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
nx, ny = xx / W, yy / H


def base_stone(seed=1, bright=1.0):
    mott = fbm(W, H, 6, 2, 0.6, seed)
    c = np.zeros((H, W, 3), np.float32)
    c[..., 0] = (16 + mott * 20) * bright
    c[..., 1] = (24 + mott * 28) * bright
    c[..., 2] = (29 + mott * 32) * bright
    return c


def add_veins(c, seed, amp, thresh, gain_col, thick=1):
    turb = fbm(W, H, 6, 2, 0.58, seed)
    ph = (nx * 1.15 + ny * 0.75 + turb * amp) * np.pi * 2
    v = sstep(thresh, 1.0, np.abs(np.sin(ph)))
    c = c + v[..., None] * np.array(gain_col, np.float32)
    turb2 = fbm(W, H, 5, 3, 0.55, seed + 5)
    ph2 = (nx * 0.55 - ny * 1.35 + turb2 * amp * 0.8) * np.pi * 2
    v2 = sstep(min(0.999, thresh + 0.004), 1.0, np.abs(np.sin(ph2)))
    c = c + v2[..., None] * np.array(gain_col, np.float32) * 0.5
    return c


def light(c, sx=1.0):
    d = np.sqrt(((xx - W * 0.82) / (W * 0.5)) ** 2 + ((yy - H * 0.55) / (H * 0.85)) ** 2)
    c = c + np.clip(1 - d, 0, 1)[..., None] ** 2.2 * np.array([95, 62, 30], np.float32) * sx
    d2 = np.sqrt(((xx - W * 0.30) / (W * 0.55)) ** 2 + ((yy + H * 0.2) / (H * 0.7)) ** 2)
    c = c + np.clip(1 - d2, 0, 1)[..., None] ** 2.0 * np.array([26, 52, 62], np.float32) * sx
    r = np.sqrt(((nx - 0.5) * 1.05) ** 2 + ((ny - 0.5) * 0.95) ** 2)
    c = c * (np.clip(1.06 - r * 1.0, 0, 1) ** 1.3)[..., None]
    return c


def tiles(c, cols=5, rows=3):
    # juntas de laje (deitadas) para parecer parede de pedra
    sx = (xx % (W / cols)) / (W / cols)
    sy = (yy % (H / rows)) / (H / rows)
    jx = sstep(0.4985, 0.5, np.abs(sx - 0.5)) * 0.6
    jy = sstep(0.494, 0.5, np.abs(sy - 0.5)) * 0.75
    j = np.maximum(jx, jy)
    c = c * (1 - j[..., None])
    # luz de topo em cada laje
    c = c + (sstep(0.42, 0.5, np.abs(sy - 0.5)) * 0)[..., None]
    return c


variants = []

# A: veios finos e escassos
c = base_stone(11, 1.0)
c = add_veins(c, 21, 2.6, 0.995, (34, 58, 68))
c = tiles(c)
variants.append(("A veios finos", light(c)))

# B: laje lisa com bandas diagonais
c = base_stone(12, 1.15)
m = fbm(W, H, 4, 2, 0.6, 33)
band = sstep(0.5, 0.95, np.abs(np.sin((nx * 2.0 + ny * 1.0 + m * 1.8) * np.pi)))
c = c + band[..., None] * np.array([10, 18, 22], np.float32)
c = tiles(c, 4, 2)
variants.append(("B bandas", light(c)))

# C: pedra lavrada (blocos pequenos, mais textura)
c = base_stone(13, 1.25)
c = add_veins(c, 24, 4.0, 0.99, (20, 34, 40))
c = tiles(c, 7, 5)
variants.append(("C blocos", light(c, 0.85)))

# D: ardosia escura, quase sem veio
c = base_stone(14, 0.9)
c = add_veins(c, 26, 1.6, 0.998, (26, 44, 52))
c = tiles(c, 3, 2)
variants.append(("D ardosia", light(c, 1.1)))

sheet = Image.new("RGB", (W * 2, H * 2))
for i, (name, arr) in enumerate(variants):
    im = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")
    d = ImageDraw.Draw(im)
    d.text((14, 12), name, fill=(240, 220, 170))
    sheet.paste(im, ((i % 2) * W, (i // 2) * H))
sheet.save(os.path.join(OUT, "_bg_variants.png"))
print("ok")
