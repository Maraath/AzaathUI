from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot_tall.png")
im = im.crop((0,0,3840,2160)).resize((1920,1080), Image.LANCZOS)
im.save(r"D:\ProjectAzaath\Drops_Reimaginado.png")
im.save(r"D:\ProjectAzaath\tools\drops-reimagine\final.png")
print(im.size)
