from PIL import Image
for n in ["CardRim","CardShadow","CardGloss"]:
    im = Image.open(rf"D:\ProjectAzaath\tools\drops-reimagine\assets\{n}.png").convert("RGBA")
    bg = Image.new("RGBA", im.size, (20,30,45,255))
    bg.alpha_composite(im)
    bg.convert("RGB").save(rf"D:\ProjectAzaath\tools\drops-reimagine\assets\{n}_dark.png")
    print(n, im.getbbox())
