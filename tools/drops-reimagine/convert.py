from PIL import Image
import os
src = r"D:\ProjectAzaath\AzaathUI\Media"
out = r"D:\ProjectAzaath\tools\drops-reimagine\assets"
files = [
 ("Sheet/SanctuaryBG.tga","SanctuaryBG"),
 ("Sheet/SanctuaryFlow.tga","SanctuaryFlow"),
 ("Sheet/DropCodexOuro.tga","DropCodexOuro"),
 ("Sheet/DropAtlasOuro.tga","DropAtlasOuro"),
 ("Sheet/CraftFrames.tga","CraftFrames"),
 ("Sheet/CraftRings.tga","CraftRings"),
 ("Sheet/SkillsIcons.tga","SkillsIcons"),
 ("Sheet/DropRing.tga","DropRing"),
 ("Sheet/SlotBezel.tga","SlotBezel"),
 ("Sheet/StageBackdrop.tga","StageBackdrop"),
 ("Sheet/ProfessionsBG.tga","ProfessionsBG"),
 ("Sheet/ItemPowerOrb.tga","ItemPowerOrb"),
]
for rel,name in files:
    p = os.path.join(src, rel.replace("/", os.sep))
    if not os.path.exists(p):
        print("MISS", p); continue
    im = Image.open(p)
    print(name, im.size, im.mode)
    im = im.convert("RGBA")
    im.save(os.path.join(out, name + ".png"))
