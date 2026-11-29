# Gera os cartões de espólio arredondados e com profundidade:
#   CardFill.tga   - preenchimento (gradiente, brilho interno, sombra interna)
#   CardRim.tga    - borda/chanfro branco (tingido pela qualidade no Lua)
#   CardShadow.tga - sombra externa suave
#   CardGloss.tga  - brilho diagonal para o hover
from PIL import Image, ImageDraw, ImageFilter

W, H = 451, 170
R = 12
PAD = 7
SS = 4


def mask(size, radius):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return m


# ---------- preenchimento ----------
w, h = W * SS, H * SS
fill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
d = ImageDraw.Draw(fill)
top, bot = (19, 36, 60), (7, 14, 26)
for y in range(h):
    t = (y / (h - 1)) ** 1.25
    d.line((0, y, w, y), fill=(
        int(top[0] + (bot[0] - top[0]) * t),
        int(top[1] + (bot[1] - top[1]) * t),
        int(top[2] + (bot[2] - top[2]) * t),
        255,
    ))

# brilho difuso no canto superior esquerdo
glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse((-160 * SS, -220 * SS, 320 * SS, 240 * SS), fill=(80, 155, 215, 26))
glow = glow.filter(ImageFilter.GaussianBlur(26 * SS))
fill = Image.alpha_composite(fill, glow)

# sombra interna nas bordas
edge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
ed = ImageDraw.Draw(edge)
ed.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=(R - 2) * SS, outline=(0, 0, 0, 155), width=5 * SS)
edge = edge.filter(ImageFilter.GaussianBlur(3 * SS))
fill = Image.alpha_composite(fill, edge)

# realce superior e vinheta inferior
hl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
hd = ImageDraw.Draw(hl)
hd.rounded_rectangle((1 * SS, 1 * SS, w - 1 * SS, h - 1 * SS), radius=(R - 1) * SS, outline=(255, 255, 255, 34), width=SS)
hd.line((12 * SS, 2 * SS, (W - 12) * SS, 2 * SS), fill=(255, 255, 255, 55), width=SS)
fill = Image.alpha_composite(fill, hl)

vin = Image.new("RGBA", (w, h), (0, 0, 0, 0))
vd = ImageDraw.Draw(vin)
vd.rectangle((0, int(h * 0.68), w, h), fill=(0, 0, 0, 70))
vin = vin.filter(ImageFilter.GaussianBlur(10 * SS))
fill = Image.alpha_composite(fill, vin)

fill.putalpha(mask((w, h), R * SS))
fill.resize((W, H), Image.LANCZOS).save(r"D:\ProjectAzaath\AzaathUI\Media\Sheet\CardFill.tga")

# ---------- borda / chanfro ----------
rim = Image.new("RGBA", (w, h), (0, 0, 0, 0))
rd = ImageDraw.Draw(rim)
rd.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=R * SS, outline=(255, 255, 255, 215), width=int(1.6 * SS))
rd.rounded_rectangle((5 * SS, 5 * SS, w - 5 * SS, h - 5 * SS), radius=(R - 2) * SS, outline=(255, 255, 255, 55), width=SS)
a = rim.getchannel("A")
grad = Image.new("L", (w, h), 0)
gd = ImageDraw.Draw(grad)
for y in range(h):
    gd.line((0, y, w, y), fill=int(255 * (1 - (y / (h - 1)) * 0.55)))
rim.putalpha(Image.composite(a, Image.new("L", (w, h), 0), grad))
rim.resize((W, H), Image.LANCZOS).save(r"D:\ProjectAzaath\AzaathUI\Media\Sheet\CardRim.tga")

# ---------- sombra externa ----------
sw, sh2 = (W + PAD * 2) * SS, (H + PAD * 2) * SS
shadow = Image.new("RGBA", (sw, sh2), (0, 0, 0, 0))
sd = ImageDraw.Draw(shadow)
sd.rounded_rectangle((PAD * SS, PAD * SS + 2 * SS, sw - PAD * SS, sh2 - PAD * SS + 3 * SS),
                     radius=(R + 1) * SS, fill=(0, 0, 0, 190))
shadow = shadow.filter(ImageFilter.GaussianBlur(5 * SS))
shadow.resize((W + PAD * 2, H + PAD * 2), Image.LANCZOS).save(r"D:\ProjectAzaath\AzaathUI\Media\Sheet\CardShadow.tga")

# ---------- brilho diagonal (hover) ----------
gloss = Image.new("RGBA", (w, h), (0, 0, 0, 0))
gd = ImageDraw.Draw(gloss)
for y in range(h):
    gd.line((0, y, w, y), fill=(190, 235, 255, int(24 * (1 - (y / (h - 1))) ** 2)))
gloss.putalpha(Image.composite(gloss.getchannel("A"), Image.new("L", (w, h), 0), mask((w, h), R * SS)))
gloss.resize((W, H), Image.LANCZOS).save(r"D:\ProjectAzaath\AzaathUI\Media\Sheet\CardGloss.tga")

print("ok", (W, H))
