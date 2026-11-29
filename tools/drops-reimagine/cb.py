from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\assets\DropCodexOuro.png").convert("RGBA")
bg = Image.new("RGBA",(448,928),(8,16,28,255))
t = im.resize((448,928), Image.LANCZOS)
bg.alpha_composite(t)
bg.crop((0,600,448,928)).resize((896,656)).save(r"D:\ProjectAzaath\tools\drops-reimagine\codex_bottom.png")
