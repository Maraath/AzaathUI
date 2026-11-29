# Extrai a moldura dourada (coroa rúnica + corpo) da arte conceitual.
# Saída: out/EspolioCrown.png e out/EspolioBody.png (RGBA, fundo removido)
from PIL import Image, ImageFilter
import numpy as np, os

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "concept.png")
OUT = os.path.join(ROOT, "out")
os.makedirs(OUT, exist_ok=True)

im = Image.open(SRC).convert("RGB")
S = im.width / 1920.0

def crop(x, y, w, h):
    return im.crop((int(round(x * S)), int(round(y * S)), int(round((x + w) * S)), int(round((y + h) * S))))

def key(c):
    a = np.asarray(c).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    warm = np.clip((r - b - 10) * 4.2, 0, 255)
    cyan = np.clip((np.minimum(g, b) - r - 22) * 3.2, 0, 255)
    alpha = np.maximum(warm, cyan)
    # mantém um pouco do brilho neutro das luzes altas (reflexos do ouro)
    hi = np.clip((np.maximum(np.maximum(r, g), b) - 92) * 2.0, 0, 255)
    alpha = np.maximum(alpha, hi * 0.85)
    return np.dstack([a, alpha]).astype(np.uint8), alpha

def finish(rgba, w, h):
    img = Image.fromarray(rgba, "RGBA").resize((w, h), Image.LANCZOS)
    # suaviza só o alfa para tirar serrilhado do recorte
    r, g, b, al = img.split()
    al = al.filter(ImageFilter.GaussianBlur(0.6))
    return Image.merge("RGBA", (r, g, b, al))

# --- coroa: arco gótico com a faixa de runas + faixa externa e interna do topo
crown = crop(1429, 14, 466, 188)
rgba, al = key(crown)
# tira o texto "Quests" que encostou no canto superior esquerdo do recorte
al = rgba[..., 3]
al[: int(120 * S), : int(64 * S)] = 0
rgba[..., 3] = al
out = finish(rgba, 640, 240)
out.save(os.path.join(OUT, "EspolioCrown.png"))
print("crown", crown.size, "->", out.size)

# --- corpo: trilhos laterais + trilho inferior com cantos ornamentados
body = crop(1429, 200, 466, 860)
rgba, al = key(body)
h, w = al.shape
# zera o miolo (conteúdo do card que veio no print), mantendo a moldura
inner_x0, inner_x1 = int(28 * S), int((466 - 28) * S)
al2 = rgba[..., 3].copy()
al2[6:h - 6, inner_x0:inner_x1] = 0
rgba[..., 3] = al2
out = finish(rgba, 512, 1024)
out.save(os.path.join(OUT, "EspolioBody.png"))
print("body", body.size, "->", out.size)

# prévia sobre fundo escuro
bg = Image.new("RGBA", (560, 1240), (7, 16, 28, 255))
c = Image.open(os.path.join(OUT, "EspolioCrown.png"))
b = Image.open(os.path.join(OUT, "EspolioBody.png"))
bg.alpha_composite(c, (int((560 - c.width) / 2), 8))
bg.alpha_composite(b, (int((560 - b.width) / 2), 8 + c.height - 18))
bg.convert("RGB").save(os.path.join(OUT, "_frame_preview.png"))
print("ok")
