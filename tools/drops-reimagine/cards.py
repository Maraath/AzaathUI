from PIL import Image
import os
src = r"D:\ProjectAzaath\AzaathUI\Media\Sheet"
out = r"D:\ProjectAzaath\tools\drops-reimagine\assets"
for n in ["CardFill","CardRim","CardShadow","CardGloss","SlotFrame","SlotBezel","SlotRimLine"]:
    p = os.path.join(src, n+".tga")
    im = Image.open(p).convert("RGBA")
    print(n, im.size)
    im.save(os.path.join(out, n+".png"))
