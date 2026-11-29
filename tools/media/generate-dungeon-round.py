# Texturas arredondadas (9-slice) e máscaras usadas pelos elementos da aba Masmorras.
# RoundFill/RoundRim: atlas 256x256 com margem de 48 px e raio 32 (o Lua faz o 9-slice).
from PIL import Image, ImageDraw, ImageFilter

OUT = r"D:\ProjectAzaath\AzaathUI\Media\Sheet"
SS = 4
S = 256
C = 48
R = 32


def rounded_mask(size, radius):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return m


# ---------- preenchimento ----------
w = h = S * SS
fill = Image.new("RGBA", (w, h), (0, 0, 0, 0))
d = ImageDraw.Draw(fill)
d.rounded_rectangle((0, 0, w - 1, h - 1), radius=R * SS, fill=(236, 236, 236, 255))
# gradiente vertical suave (o topo fica mais claro)
grad = Image.new("L", (w, h), 0)
gd = ImageDraw.Draw(grad)
for y in range(h):
    gd.line((0, y, w, y), fill=int(255 - 55 * (y / (h - 1))))
fill.putalpha(Image.composite(fill.getchannel("A"), Image.new("L", (w, h), 0), grad))
# brilho no topo
hl = Image.new("RGBA", (w, h), (0, 0, 0, 0))
hd = ImageDraw.Draw(hl)
hd.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=(R - 2) * SS,
                     outline=(255, 255, 255, 46), width=SS)
hd.line((14 * SS, 3 * SS, (S - 14) * SS, 3 * SS), fill=(255, 255, 255, 70), width=SS)
fill = Image.alpha_composite(fill, hl)
# sombra interna
edge = Image.new("RGBA", (w, h), (0, 0, 0, 0))
ed = ImageDraw.Draw(edge)
ed.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=(R - 2) * SS,
                     outline=(0, 0, 0, 115), width=7 * SS)
edge = edge.filter(ImageFilter.GaussianBlur(4 * SS))
fill = Image.alpha_composite(fill, edge)
# vinheta inferior
vin = Image.new("RGBA", (w, h), (0, 0, 0, 0))
vd = ImageDraw.Draw(vin)
vd.rectangle((0, int(h * 0.64), w, h), fill=(0, 0, 0, 65))
vin = vin.filter(ImageFilter.GaussianBlur(12 * SS))
fill = Image.alpha_composite(fill, vin)
fill.putalpha(rounded_mask((w, h), R * SS))
fill.resize((S, S), Image.LANCZOS).save(OUT + r"\RoundFill.tga")

# ---------- borda / chanfro ----------
rim = Image.new("RGBA", (w, h), (0, 0, 0, 0))
rd = ImageDraw.Draw(rim)
rd.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=(R - 2) * SS,
                     outline=(255, 255, 255, 230), width=int(4.2 * SS))
rd.rounded_rectangle((7 * SS, 7 * SS, w - 7 * SS, h - 7 * SS), radius=(R - 5) * SS,
                     outline=(255, 255, 255, 75), width=SS)
a = rim.getchannel("A")
grad = Image.new("L", (w, h), 0)
gd = ImageDraw.Draw(grad)
for y in range(h):
    gd.line((0, y, w, y), fill=int(255 * (1 - (y / (h - 1)) * 0.6)))
rim.putalpha(Image.composite(a, Image.new("L", (w, h), 0), grad))
rim.resize((S, S), Image.LANCZOS).save(OUT + r"\RoundRim.tga")

# ---------- máscaras ----------
def mask(name, W, H, radius, ss=4):
    ww, hh = W * ss, H * ss
    m = Image.new("L", (ww, hh), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((0, 0, ww - 1, hh - 1), radius=radius * ss, fill=255)
    m = m.resize((W, H), Image.LANCZOS)
    im = Image.new("RGBA", (W, H), (255, 255, 255, 255))
    im.putalpha(m)
    im.save(OUT + "\\" + name)
    print(name, im.size)


mask("HeroMask.tga", 719, 250, 5)
mask("RowMask.tga", 380, 64, 5)
mask("QuestMask.tga", 693, 20, 3)
mask("IconMask.tga", 78, 78, 6)
print("ok")
