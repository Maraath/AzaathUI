# Gera Media/Sheet/DStar.tga: estrela de 5 pontas branca (alfa), 32x32.
from PIL import Image, ImageDraw
import math

SS = 8
S = 32
W = S * SS
m = Image.new("L", (W, W), 0)
d = ImageDraw.Draw(m)
cx = cy = W / 2
outer = 15.0 * SS
inner = 6.2 * SS
pts = []
for i in range(10):
    a = -math.pi / 2 + i * math.pi / 5
    r = outer if i % 2 == 0 else inner
    pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
d.polygon(pts, fill=255)
m = m.resize((S, S), Image.LANCZOS)
im = Image.new("RGBA", (S, S), (255, 255, 255, 255))
im.putalpha(m)
path = r"D:\ProjectAzaath\AzaathUI\Media\Sheet\DStar.tga"
im.save(path)
print(path, im.size)
