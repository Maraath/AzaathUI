# Card de arte da masmorra no herói: 420x190.
# BannerRim (borda/chanfro), BannerVignette (sombra interna), BannerGloss, BannerShadow, BannerMask.
from PIL import Image, ImageDraw, ImageFilter

W, H = 420, 190
R = 12
PAD = 7
SS = 4

OUT = r"D:\ProjectAzaath\AzaathUI\Media\Sheet"


def mask(size, radius):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius=radius, fill=255)
    return m


# ---------- borda / chanfro ----------
w, h = W * SS, H * SS
rim = Image.new("RGBA", (w, h), (0, 0, 0, 0))
d = ImageDraw.Draw(rim)
d.rounded_rectangle((1 * SS, 1 * SS, w - 1 * SS, h - 1 * SS), radius=R * SS,
                    outline=(255, 255, 255, 225), width=int(1.5 * SS))
d.rounded_rectangle((4 * SS, 4 * SS, w - 4 * SS, h - 4 * SS), radius=(R - 2) * SS,
                    outline=(255, 255, 255, 70), width=SS)
a = rim.getchannel("A")
grad = Image.new("L", (w, h), 0)
gd = ImageDraw.Draw(grad)
for y in range(h):
    gd.line((0, y, w, y), fill=int(255 * (1 - (y / (h - 1)) * 0.55)))
rim.putalpha(Image.composite(a, Image.new("L", (w, h), 0), grad))
rim.resize((W, H), Image.LANCZOS).save(OUT + r"\BannerRim.tga")

# ---------- vignette interna ----------
vig = Image.new("RGBA", (w, h), (0, 0, 0, 0))
vd = ImageDraw.Draw(vig)
vd.rounded_rectangle((2 * SS, 2 * SS, w - 2 * SS, h - 2 * SS), radius=(R - 2) * SS,
                     outline=(0, 0, 0, 150), width=8 * SS)
vig = vig.filter(ImageFilter.GaussianBlur(5 * SS))
vig.putalpha(Image.composite(vig.getchannel("A"), Image.new("L", (w, h), 0), mask((w, h), R * SS)))
vig.resize((W, H), Image.LANCZOS).save(OUT + r"\BannerVignette.tga")

# ---------- brilho / gloss ----------
gloss = Image.new("RGBA", (w, h), (0, 0, 0, 0))
gd = ImageDraw.Draw(gloss)
for y in range(h):
    gd.line((0, y, w, y), fill=(210, 240, 255, int(30 * (1 - (y / (h - 1))) ** 2)))
gloss.putalpha(Image.composite(gloss.getchannel("A"), Image.new("L", (w, h), 0), mask((w, h), R * SS)))
gloss.resize((W, H), Image.LANCZOS).save(OUT + r"\BannerGloss.tga")

# ---------- sombra ----------
sw, sh = (W + PAD * 2) * SS, (H + PAD * 2) * SS
shadow = Image.new("RGBA", (sw, sh), (0, 0, 0, 0))
sd = ImageDraw.Draw(shadow)
sd.rounded_rectangle((PAD * SS, PAD * SS + 2 * SS, sw - PAD * SS, sh - PAD * SS + 3 * SS),
                     radius=(R + 1) * SS, fill=(0, 0, 0, 190))
shadow = shadow.filter(ImageFilter.GaussianBlur(5 * SS))
shadow.resize((W + PAD * 2, H + PAD * 2), Image.LANCZOS).save(OUT + r"\BannerShadow.tga")

# ---------- máscara ----------
m = mask((w, h), R * SS).resize((W, H), Image.LANCZOS)
im = Image.new("RGBA", (W, H), (255, 255, 255, 255))
im.putalpha(m)
im.save(OUT + r"\BannerMask.tga")
print("ok", (W, H))
