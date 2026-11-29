# Texturas do conceito "Relicário - Câmara das Presas".
# Gera: fundo de cripta em mármore, placa de bronze, veludo, mármore de card, grão.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = r"D:\ProjectAzaath\tools\drops-museum\art"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def fbm(w, h, octaves=6, base=4, gain=0.5, seed=None):
    r = np.random.default_rng(seed) if seed is not None else rng
    acc = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    tot = 0.0
    for o in range(octaves):
        res = base * (2 ** o)
        g = (r.random((res + 1, res + 1)) * 255).astype(np.uint8)
        img = Image.fromarray(g, "L").resize((w, h), Image.BICUBIC)
        acc += (np.asarray(img, dtype=np.float32) / 255.0) * amp
        tot += amp
        amp *= gain
    return acc / tot


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = t[..., None] if (np.ndim(t) == 2 and np.ndim(a) == 3) else t
    return a * (1 - t) + b * t


def to_img(arr):
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB")


# ---------------------------------------------------------------- fundo 1920x1080
W, H = 1920, 1080
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
nx, ny = xx / W, yy / H

# mármore: veios finos, puxados na diagonal
turb = fbm(W, H, octaves=6, base=2, gain=0.58, seed=11)
turb2 = fbm(W, H, octaves=5, base=5, gain=0.5, seed=17)
phase = (nx * 2.4 + ny * 1.1 + turb * 10.0) * np.pi
vein = smoothstep(0.93, 0.998, np.abs(np.sin(phase)))  # veio fino
phase2 = (nx * 0.9 - ny * 2.6 + turb2 * 7.0) * np.pi
vein2 = smoothstep(0.965, 1.0, np.abs(np.sin(phase2)))
phase3 = (nx * 3.6 - ny * 0.8 + turb * 6.0) * np.pi
vein3 = smoothstep(0.985, 1.0, np.abs(np.sin(phase3)))

# lajes verticais com juntas
slab_w = W / 5.0
sidx = np.floor(xx / slab_w)
joint = np.abs(((xx % slab_w) / slab_w) - 0.5)
joint_line = smoothstep(0.497, 0.5, joint)  # 1 perto da junta
slab_tone = (sidx * 0.017) % 0.06

# paleta fria de cripta
base = np.zeros((H, W, 3), np.float32)
base[..., 0] = 17.0
base[..., 1] = 26.0
base[..., 2] = 31.0
slab_col = np.stack([
    15.0 + slab_tone * 150, 24.0 + slab_tone * 180, 30.0 + slab_tone * 200
], -1)
col = mix(np.broadcast_to(base, (H, W, 3)), slab_col, 0.7)
# manchas do mármore
mott = fbm(W, H, octaves=5, base=2, gain=0.6, seed=23)
col += (mott[..., None] - 0.5) * np.array([16, 22, 25], np.float32)
# veios
col += vein[..., None] * np.array([54, 92, 104], np.float32) * 0.75
col += vein2[..., None] * np.array([30, 52, 62], np.float32) * 0.55
col += vein3[..., None] * np.array([18, 32, 40], np.float32) * 0.4
# juntas escuras
col *= (1.0 - joint_line[..., None] * 0.65)

# luz: poço quente atrás do nicho + fresta fria à esquerda
def radial(cx, cy, rx, ry, color, strength, power=2.0):
    d = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)
    f = np.clip(1 - d, 0, 1) ** power
    return f[..., None] * np.array(color, np.float32) * strength

col += radial(1650, 600, 860, 780, (255, 186, 104), 0.46, 2.2)
col += radial(1760, 210, 460, 420, (255, 216, 156), 0.26, 2.0)
col += radial(680, 40, 980, 700, (120, 200, 220), 0.17, 2.0)
col += radial(240, 940, 700, 560, (90, 170, 190), 0.09, 2.2)
col += radial(980, 1080, 1100, 320, (140, 190, 200), 0.06, 2.0)

# volume do arco atrás da galeria: sombra de abóbada
dome = np.clip(1 - (((xx - 760) / 900) ** 2 + ((yy - 1080) / 900) ** 2), 0, 1) ** 1.6
col *= (0.82 + dome[..., None] * 0.3)

# vinheta
r = np.sqrt(((nx - 0.5) * 1.12) ** 2 + ((ny - 0.5) * 0.98) ** 2)
vig = np.clip(1.1 - r * 1.25, 0, 1) ** 1.35
col *= vig[..., None]

img = to_img(col).filter(ImageFilter.GaussianBlur(0.4))

# poeira suspensa
d = ImageDraw.Draw(img, "RGBA")
for _ in range(520):
    x = rng.integers(0, W); y = rng.integers(0, H)
    light = 1.0 - min(1.0, ((x - 1650) ** 2 + (y - 600) ** 2) ** 0.5 / 900)
    a = int(rng.integers(8, 40) * (0.25 + light))
    rr = rng.integers(0, 2)
    d.ellipse([x, y, x + rr, y + rr], fill=(255, 236, 200, a))
img.save(os.path.join(OUT, "bg.png"))
print("bg.png")

# ---------------------------------------------------------------- bronze (tile)
S = 512
t2 = fbm(S, S, octaves=6, base=4, gain=0.55, seed=5)
pat = fbm(S, S, octaves=4, base=2, gain=0.6, seed=9)
scr = fbm(S, S, octaves=7, base=2, gain=0.5, seed=13)
b = np.zeros((S, S, 3), np.float32)
b[..., 0] = 96 + t2 * 70
b[..., 1] = 74 + t2 * 55
b[..., 2] = 38 + t2 * 30
# pátina esverdeada
b = mix(b, np.array([60, 92, 78], np.float32), smoothstep(0.55, 0.85, pat) * 0.55)
# brilho de polimento
b += (scr[..., None] - 0.5) * 34
b = np.clip(b, 0, 255)
Image.fromarray(b.astype(np.uint8), "RGB").save(os.path.join(OUT, "brass.png"))
print("brass.png")

# ---------------------------------------------------------------- veludo (tile)
S = 256
n1 = fbm(S, S, octaves=4, base=8, gain=0.55, seed=31)
v = np.zeros((S, S, 3), np.float32)
v[..., 0] = 12 + n1 * 10
v[..., 1] = 26 + n1 * 16
v[..., 2] = 31 + n1 * 18
# fios verticais
fx = (np.sin(xx[:S, :S] * 2.6) * 0.5 + 0.5) * 4
v += fx[..., None] * np.array([1, 1, 1], np.float32)
Image.fromarray(np.clip(v, 0, 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "velvet.png"))
print("velvet.png")

# ---------------------------------------------------------------- mármore escuro (card)
S = 256
m = fbm(S, S, octaves=6, base=3, gain=0.55, seed=41)
vm = np.sin((np.mgrid[0:S, 0:S][1] / S * 2.0 + m * 6.0) * np.pi)
vm = smoothstep(0.9, 1.0, np.abs(vm))
c = np.zeros((S, S, 3), np.float32)
c[..., 0] = 13 + m * 26
c[..., 1] = 20 + m * 34
c[..., 2] = 24 + m * 38
c += vm[..., None] * np.array([14, 24, 28], np.float32)
Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "marble.png"))
print("marble.png")

# ---------------------------------------------------------------- grão (overlay transparente)
S = 256
g = (rng.random((S, S)) * 255).astype(np.uint8)
gi = Image.fromarray(g, "L")
rgba = Image.merge("RGBA", (gi, gi, gi, Image.new("L", (S, S), 26)))
rgba.save(os.path.join(OUT, "grain.png"))
print("grain.png")

# ---------------------------------------------------------------- halo radial (sprite)
S = 512
yy2, xx2 = np.mgrid[0:S, 0:S].astype(np.float32)
d = np.sqrt((xx2 - S / 2) ** 2 + (yy2 - S / 2) ** 2) / (S / 2)
a = np.clip(1 - d, 0, 1) ** 2.6
glow = np.zeros((S, S, 4), np.uint8)
glow[..., 0] = 255; glow[..., 1] = 226; glow[..., 2] = 178
glow[..., 3] = (a * 255).astype(np.uint8)
Image.fromarray(glow, "RGBA").save(os.path.join(OUT, "glow.png"))
print("glow.png")
