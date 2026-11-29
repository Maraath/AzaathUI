from PIL import Image, ImageDraw
import os
d = r"D:\ProjectAzaath\tools\drops-reimagine\icons"
files = [f for f in os.listdir(d) if f.endswith(".jpg")]
cols=5; cell=128
rows=(len(files)+cols-1)//cols
sheet=Image.new("RGB",(cols*cell,rows*(cell+20)),(10,14,20))
dr=ImageDraw.Draw(sheet)
for i,f in enumerate(files):
    im=Image.open(os.path.join(d,f)).resize((cell,cell))
    x=(i%cols)*cell; y=(i//cols)*(cell+20)
    sheet.paste(im,(x,y))
    dr.text((x+2,y+cell+2),f[:20],fill=(200,200,200))
sheet.save(r"D:\ProjectAzaath\tools\drops-reimagine\icons_sheet.png")
print(len(files))
