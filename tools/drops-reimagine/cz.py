from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot_tall.png")
im.crop((380, 500, 1200, 1160)).save(r"D:\ProjectAzaath\tools\drops-reimagine\card_zoom.png")
print("ok")
