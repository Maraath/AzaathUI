from PIL import Image, ImageFilter
import random
src = r"D:\ProjectAzaath\AzaathUI\Media\Sheet\DropCodexOuro.tga"
im = Image.open(src).convert("RGBA")
W,H = im.size
px = im.load()
x0,x1 = 70,444
y0,y1 = 232,314
# reference rows above and below
ya, yb = 224, 322
random.seed(3)
out = im.copy()
op = out.load()
for y in range(y0,y1):
    t = (y-y0)/max(1,(y1-1-y0))
    for x in range(x0,x1):
        ra = px[x,ya]; rb = px[x,yb]
        r = ra[0]*(1-t)+rb[0]*t
        g = ra[1]*(1-t)+rb[1]*t
        b = ra[2]*(1-t)+rb[2]*t
        n = random.randint(-2,2)
        op[x,y] = (max(0,min(255,int(r+n))), max(0,min(255,int(g+n))), max(0,min(255,int(b+n))), 255)
# feather edges: blend a 6px border with surrounding
mask = Image.new("L",(W,H),0)
from PIL import ImageDraw
d = ImageDraw.Draw(mask)
d.rectangle([x0,y0,x1-1,y1-1], fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(3))
out = Image.composite(out, im, mask)
out.save(r"D:\ProjectAzaath\AzaathUI\Media\Sheet\DropCodexClean.tga")
out.save(r"D:\ProjectAzaath\tools\drops-reimagine\assets\DropCodexClean.png")
print("ok")
