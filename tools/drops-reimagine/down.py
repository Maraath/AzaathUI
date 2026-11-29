from PIL import Image
src = r"D:\ProjectAzaath\tools\drops-reimagine\shot@2x.png"
im = Image.open(src)
print(im.size)
im = im.resize((1920,1080), Image.LANCZOS)
im.save(r"D:\ProjectAzaath\tools\drops-reimagine\preview.png")
print("ok")
