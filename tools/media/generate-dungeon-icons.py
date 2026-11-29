# Gera os ícones da aba Masmorras (search, pin, queue) como TGA 32x32 com alfa.
# Desenhados em 4x e reduzidos para ficarem suaves no tamanho pequeno da UI.
from PIL import Image, ImageDraw

SS = 4
S = 32
W = S * SS
OUT = r"D:\ProjectAzaath\AzaathUI\Media\Sheet"
K = lambda v: v * SS


def save(mask, name):
    mask = mask.resize((S, S), Image.LANCZOS)
    im = Image.new("RGBA", (S, S), (255, 255, 255, 255))
    im.putalpha(mask)
    path = OUT + "\\" + name
    im.save(path)
    print(path, im.size, mask.getbbox())


# lupa: aro + cabo
m = Image.new("L", (W, W), 0)
d = ImageDraw.Draw(m)
d.ellipse((K(5), K(4), K(23), K(22)), outline=255, width=10)
d.line((K(20), K(19), K(28), K(27)), fill=255, width=12)
d.ellipse((K(18.5), K(17.5), K(21.5), K(20.5)), fill=255)
d.ellipse((K(26.5), K(25.5), K(29.5), K(28.5)), fill=255)
save(m, "DIconSearch.tga")

# pino de mapa: gota com furo
m = Image.new("L", (W, W), 0)
d = ImageDraw.Draw(m)
d.ellipse((K(5), K(2), K(27), K(24)), fill=255)
d.polygon([(K(8.5), K(18)), (K(23.5), K(18)), (K(16), K(30.5))], fill=255)
d.ellipse((K(11.5), K(8.5), K(20.5), K(17.5)), fill=0)
save(m, "DIconPin.tga")

# fila: duas setas horizontais opostas
m = Image.new("L", (W, W), 0)
d = ImageDraw.Draw(m)
d.line((K(5), K(12), K(26), K(12)), fill=255, width=10)
d.polygon([(K(25), K(7.5)), (K(25), K(16.5)), (K(31), K(12))], fill=255)
d.line((K(31), K(20.5), K(10), K(20.5)), fill=255, width=10)
d.polygon([(K(11), K(16)), (K(11), K(25)), (K(5), K(20.5))], fill=255)
save(m, "DIconQueue.tga")

# check (caixa de marcar)
m = Image.new("L", (W, W), 0)
d = ImageDraw.Draw(m)
d.line((K(6), K(16), K(13), K(24), K(27), K(8)), fill=255, width=K(4), joint="curve")
save(m, "DIconCheck.tga")
