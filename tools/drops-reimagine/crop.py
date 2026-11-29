from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot@2x.png")
im.crop((2820, 150, 3840, 2120)).resize((510, 985)).save(r"D:\ProjectAzaath\tools\drops-reimagine\crop_codex.png")
im.crop((380, 480, 1200, 1120)).save(r"D:\ProjectAzaath\tools\drops-reimagine\crop_card.png")
print("ok")
