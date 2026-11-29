from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\card_v3.png")
print(im.size)
im.crop((80, 80, 1040, 2000)).resize((480, 960), Image.LANCZOS).save(r"D:\ProjectAzaath\tools\drops-reimagine\card_v3_view.png")
