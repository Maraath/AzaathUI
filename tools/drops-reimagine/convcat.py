from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\assets\DropCategoryIcons.tga").convert("RGBA")
print(im.size)
im.save(r"D:\ProjectAzaath\tools\drops-reimagine\assets\DropCategoryIcons.png")
