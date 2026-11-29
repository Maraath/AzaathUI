from PIL import Image
tex = Image.open(r"D:\ProjectAzaath\tools\drops-reimagine\assets\DropCodexOuro.png").convert("RGBA")
W, H = 448, 928
topH = round(324/1024*H)      # 294
botH = round(48/1024*H)       # 44
midH = H - topH - botH
def slicey(y0,y1,h):
    return tex.crop((0,y0,512,y1)).resize((W,h), Image.LANCZOS)
top = slicey(0,324,topH)
mid = slicey(324,843,midH)
bot = slicey(976,1024,botH)
out = Image.new("RGBA",(W,H),(7,17,32,255))
out.alpha_composite(top,(0,0))
out.alpha_composite(mid,(0,topH))
out.alpha_composite(bot,(0,H-botH))
out.convert("RGB").save(r"D:\ProjectAzaath\tools\drops-reimagine\assets\codex_card.png")
print(topH, midH, botH)
