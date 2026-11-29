from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot1x.png")
print(im.size)
im.crop((0, 900, 1920, 1080)).save(r"D:\ProjectAzaath\tools\drops-reimagine\crop_bottom1x.png")
