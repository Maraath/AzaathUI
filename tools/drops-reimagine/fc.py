from PIL import Image
im = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\shot_tall.png")
# codex at 2x: x 1420*2..(1868*2), y 94*2..1022*2
im.crop((2840, 188, 3736, 2044)).save(r"D:\ProjectAzaath\tools\drops-reimagine\final_codex.png")
# header + bar
im.crop((72, 152, 2840, 500)).resize((1384, 174)).save(r"D:\ProjectAzaath\tools\drops-reimagine\final_head.png")
print("ok")
