from PIL import Image, ImageDraw
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\assets\DropCodexOuro.png").convert("RGBA")
# composite on dark to see alpha
bg = Image.new("RGBA", im.size, (10,18,30,255))
bg.alpha_composite(im)
crop = bg.crop((0,0,512,420)).resize((768,630))
d = ImageDraw.Draw(crop)
for y in range(0,420,20):
    d.line([(0,y*1.5),(768,y*1.5)], fill=(255,80,80,90), width=1)
    d.text((4,y*1.5+1), str(y), fill=(255,200,200))
crop.save(r"D:\ProjectAzaath\tools\drops-reimagine\codex_map.png")
print(im.size)
