from PIL import Image
import os
names = ["inv_staff_12","inv_belt_31","inv_jewelry_necklace_12","inv_trinket_naxxramas06","inv_helmet_69","inv_sword_11"]
sheet = Image.new("RGB",(6*300,320),(8,14,22))
for i,n in enumerate(names):
    im = Image.open(rf"D:\ProjectAzaath\tools\drops-reimagine\icons\{n}.jpg").resize((280,280), Image.LANCZOS)
    sheet.paste(im,(i*300+10,10))
sheet.save(r"D:\ProjectAzaath\tools\drops-reimagine\hero_candidates.png")
print("ok")
