from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\compare@2x.png")
print(im.size)
im.crop((0,0,3840,2160)).resize((1920,1080), Image.LANCZOS).save(r"D:\ProjectAzaath\Drops_Reimaginado_Comparativo.png")
