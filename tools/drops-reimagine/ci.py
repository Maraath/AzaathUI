from PIL import Image
im=Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\card_impl.png"); print(im.size)
im.resize((780,390)).save(r"D:\ProjectAzaath\tools\drops-reimagine\card_impl_view.png")
