from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot_tall.png")
print(im.size)
im = im.crop((0,0,3840,2160)).resize((1920,1080), Image.LANCZOS)
im.save(r"D:\ProjectAzaath\tools\drops-reimagine\preview2.png")
im.crop((0,1000,1920,1080)).save(r"D:\ProjectAzaath\tools\drops-reimagine\crop_b2.png")
