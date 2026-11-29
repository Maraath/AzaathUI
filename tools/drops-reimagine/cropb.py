from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot@2x.png")
im.crop((0, 1800, 3840, 2160)).save(r"D:\ProjectAzaath\tools\drops-reimagine\crop_bottom.png")
print("ok")
