from PIL import Image
im=Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\codex_impl.png"); print(im.size)
im.resize((566,1080)).save(r"D:\ProjectAzaath\tools\drops-reimagine\codex_impl_view.png")
