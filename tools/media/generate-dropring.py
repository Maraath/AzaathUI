# Gera Media/Sheet/DropRing.tga: 101 quadros de 40x40 (0% a 100%) lado a lado.
# O Lua escolhe o quadro por SetTexCoord (u = i/101 .. (i+1)/101).
from PIL import Image, ImageDraw, ImageFilter

W = 40
N = 101
SS = 4


def frame(pct, size):
    w = size * SS
    im = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pad = 4 * SS
    box = (pad, pad, w - pad, w - pad)
    d.ellipse(box, outline=(70, 120, 140, 70), width=3 * SS)
    if pct > 0:
        ang = -90 + 360 * pct / 100.0
        d.arc(box, -90, ang, fill=(90, 220, 240, 80), width=7 * SS)
    im = im.filter(ImageFilter.GaussianBlur(0.55 * SS))
    d = ImageDraw.Draw(im)
    if pct > 0:
        ang = -90 + 360 * pct / 100.0
        d.arc(box, -90, ang, fill=(150, 240, 255, 255), width=int(2.6 * SS))
    return im.resize((size, size), Image.LANCZOS)


sheet = Image.new("RGBA", (W * N, W), (0, 0, 0, 0))
for i in range(N):
    sheet.paste(frame(i, W), (i * W, 0))
out = r"D:\ProjectAzaath\concept-dungeons\artdump\DropRing.tga"
sheet.save(out)
print(out, sheet.size)
