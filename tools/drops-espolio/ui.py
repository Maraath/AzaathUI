# Desenho da arte da aba "Espólio" (drops) — molde 1920x1080 em 1x.
# As mesmas primitivas geram a prévia (preview.png) e as texturas do jogo (out/*.tga).
import os, math
from PIL import Image, ImageDraw, ImageFilter, ImageChops
import numpy as np

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "out")
FONTS = os.path.join(ROOT, "..", "..", "AzaathUI", "Media", "Fonts")
os.makedirs(OUT, exist_ok=True)

def F(name):
    return os.path.join(FONTS, name)

C = {
    "gold":   (232, 196, 120),
    "goldHi": (244, 230, 196),
    "goldDk": (214, 178, 110),
    "cream":  (242, 234, 219),
    "cyan":   (111, 227, 255),
    "cyanHi": (159, 236, 255),
    "text":   (223, 233, 242),
    "muted":  (147, 166, 184),
    "dim":    (159, 176, 191),
    "green":  (63, 220, 114),
    "red":    (224, 90, 78),
}

# ----------------------------------------------------------------------------- util
def rgba(c, a=255):
    return (c[0], c[1], c[2], a) if len(c) == 3 else c

def blank(w, h):
    return Image.new("RGBA", (int(w), int(h)), (0, 0, 0, 0))

def vgrad(w, h, stops):
    """stops: [(pos 0..1, (r,g,b,a)), ...]"""
    ys = np.linspace(0, 1, int(h))
    arr = np.zeros((int(h), int(w), 4), np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]; p1, c1 = stops[i + 1]
        m = (ys >= p0) & (ys <= p1)
        if not m.any():
            continue
        t = (ys[m] - p0) / max(1e-6, (p1 - p0))
        for k in range(4):
            arr[m, :, k] = (c0[k] + (c1[k] - c0[k]) * t)[:, None]
    arr[ys < stops[0][0], :] = stops[0][1]
    arr[ys > stops[-1][0], :] = stops[-1][1]
    return Image.fromarray(arr.astype(np.uint8), "RGBA")

def hgrad(w, h, stops):
    """stops: [(pos 0..1, (r,g,b,a)), ...] da esquerda (0) para a direita (1)."""
    xs = np.linspace(0, 1, int(w))
    arr = np.zeros((int(h), int(w), 4), np.float32)
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]; p1, c1 = stops[i + 1]
        m = (xs >= p0) & (xs <= p1)
        if not m.any():
            continue
        t = (xs[m] - p0) / max(1e-6, (p1 - p0))
        for k in range(4):
            arr[:, m, k] = (c0[k] + (c1[k] - c0[k]) * t)[None, :]
    arr[:, xs < stops[0][0], :] = stops[0][1]
    arr[:, xs > stops[-1][0], :] = stops[-1][1]
    return Image.fromarray(arr.astype(np.uint8), "RGBA")

def _sdf_rr(w, h, x0, y0, x1, y1, r):
    """Distância com sinal exata para retângulo arredondado (negativo dentro, positivo fora)."""
    cx = (x0 + x1) * 0.5
    cy = (y0 + y1) * 0.5
    hw = max(0.5, (x1 - x0) * 0.5)
    hh = max(0.5, (y1 - y0) * 0.5)
    r = max(0.0, min(float(r), hw, hh))
    ys = (np.arange(h, dtype=np.float32) + 0.5)[:, None]
    xs = (np.arange(w, dtype=np.float32) + 0.5)[None, :]
    dx = np.abs(xs - cx) - (hw - r)
    dy = np.abs(ys - cy) - (hh - r)
    d = np.hypot(np.maximum(dx, 0.0), np.maximum(dy, 0.0)) + np.minimum(np.maximum(dx, dy), 0.0) - r
    return d, xs, ys


def _blend_arr(dst_arr, src_rgba):
    """Alpha-over em float32 (0..255) com alfa reto."""
    sa = src_rgba[..., 3:4] / 255.0
    da = dst_arr[..., 3:4] / 255.0
    out_a = sa + da * (1.0 - sa)
    safe_a = np.maximum(out_a, 1e-6)
    out_rgb = (src_rgba[..., :3] * sa + dst_arr[..., :3] * da * (1.0 - sa)) / safe_a
    out = np.concatenate([out_rgb, out_a * 255.0], axis=-1)
    return out


def _add_arr(dst_arr, src_rgba):
    """Soma aditiva (ADD) limitada a 255."""
    sa = src_rgba[..., 3:4] / 255.0
    out_rgb = np.minimum(255.0, dst_arr[..., :3] + src_rgba[..., :3] * sa)
    out_a = np.minimum(255.0, dst_arr[..., 3:4] + src_rgba[..., 3:4])
    return np.concatenate([out_rgb, out_a], axis=-1)


def _stroke_sdf(d, offset, width):
    """Cobertura anti-aliased de uma faixa centrada em d = offset."""
    half = max(0.35, width * 0.5)
    inner = np.clip(0.5 + (d - (offset - half)), 0.0, 1.0)
    outer = np.clip(0.5 + ((offset + half) - d), 0.0, 1.0)
    return inner * outer


def mask_rr(size, radius, ss=3):
    w, h = int(size[0]), int(size[1])
    d, _, _ = _sdf_rr(w, h, 0.0, 0.0, float(w), float(h), radius)
    cov = np.clip(0.5 - d, 0.0, 1.0)
    return Image.fromarray((cov * 255.0).astype(np.uint8), "L")


def paste(dst, src, xy):
    dst.alpha_composite(src, (int(xy[0]), int(xy[1])))


def rr(dst, box, radius, fill=None, border=None, bw=1, mask=True):
    """Desenha um retângulo arredondado com borda anti-aliased por SDF."""
    x0, y0, x1, y1 = [float(v) for v in box]
    ix0, iy0 = int(round(x0)), int(round(y0))
    ix1, iy1 = int(round(x1)), int(round(y1))
    w, h = max(1, ix1 - ix0), max(1, iy1 - iy0)
    d, _, _ = _sdf_rr(w, h, 0.0, 0.0, float(w), float(h), radius)
    arr = np.zeros((h, w, 4), np.float32)

    if isinstance(fill, Image.Image):
        f = fill.resize((w, h), Image.LANCZOS) if fill.size != (w, h) else fill
        arr = np.asarray(f.convert("RGBA"), dtype=np.float32).copy()
        if mask:
            arr[..., 3] *= np.clip(0.5 - d, 0.0, 1.0)
    elif fill is not None:
        fc = rgba(fill)
        cov = np.clip(0.5 - d, 0.0, 1.0) if mask else np.ones((h, w), np.float32)
        arr[..., 0] = fc[0]
        arr[..., 1] = fc[1]
        arr[..., 2] = fc[2]
        arr[..., 3] = fc[3] * cov
    elif mask:
        # Chamada só para mascarar uma camada? Mantém transparente.
        pass

    if border is not None:
        bc = rgba(border)
        b_w = max(0.8, float(bw))
        # Faixa interna encostada na borda externa [d in -b_w .. 0]
        ring_cov = np.clip(0.5 - d, 0.0, 1.0) * np.clip(0.5 + d + b_w, 0.0, 1.0)
        b_arr = np.zeros((h, w, 4), np.float32)
        b_arr[..., 0] = bc[0]
        b_arr[..., 1] = bc[1]
        b_arr[..., 2] = bc[2]
        b_arr[..., 3] = bc[3] * ring_cov
        arr = _blend_arr(arr, b_arr)

    layer = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    paste(dst, layer, (ix0, iy0))

def glow(dst, box, color, blur=18, alpha=90, shape="ellipse"):
    x0, y0, x1, y1 = [int(round(v)) for v in box]
    w, h = max(1, x1 - x0), max(1, y1 - y0)
    pad = int(blur * 2) + 2
    g = blank(w + pad * 2, h + pad * 2)
    d = ImageDraw.Draw(g)
    if shape == "ellipse":
        d.ellipse([pad, pad, pad + w - 1, pad + h - 1], fill=rgba(color, alpha))
    else:
        d.rounded_rectangle([pad, pad, pad + w - 1, pad + h - 1], radius=shape, fill=rgba(color, alpha))
    g = g.filter(ImageFilter.GaussianBlur(blur))
    paste(dst, g, (x0 - pad, y0 - pad))

def text(dst, xy, s, font, size, color, spacing=0, anchor="la", stroke=0, stroke_col=(0, 0, 0, 200)):
    from PIL import ImageFont
    f = ImageFont.truetype(font, int(size))
    if spacing == 0:
        d = ImageDraw.Draw(dst)
        d.text(xy, s, font=f, fill=rgba(color), anchor=anchor,
               stroke_width=stroke, stroke_fill=stroke_col)
        return
    d = ImageDraw.Draw(dst)
    x, y = xy
    for ch in s:
        d.text((x, y), ch, font=f, fill=rgba(color), anchor=anchor,
               stroke_width=stroke, stroke_fill=stroke_col)
        x += f.getlength(ch) + spacing

def text_w(s, font, size, spacing=0):
    from PIL import ImageFont
    f = ImageFont.truetype(font, int(size))
    return sum(f.getlength(ch) + spacing for ch in s) - (spacing if s else 0)

def ring(dst, box, pct, track=(120, 160, 190, 60), arc=(111, 227, 255, 255), w=4, start=-90):
    x0, y0, x1, y1 = [int(round(v)) for v in box]
    d = ImageDraw.Draw(dst)
    w = max(1, int(round(w)))
    d.ellipse([x0, y0, x1, y1], outline=track, width=w)
    if pct > 0:
        d.arc([x0, y0, x1, y1], start=start, end=start + 360 * min(1.0, pct), fill=arc, width=w)

def spaced_center(dst, cx, cy, s, font, size, spacing, color):
    """Texto com espaçamento de letras, centralizado; cy = centro da altura das maiúsculas."""
    from PIL import ImageFont
    f = ImageFont.truetype(font, int(size))
    widths = [f.getlength(ch) for ch in s]
    total = sum(widths) + spacing * max(0, len(s) - 1)
    x = cx - total / 2
    d = ImageDraw.Draw(dst)
    for ch, w in zip(s, widths):
        d.text((x, cy + size * 0.36), ch, font=f, fill=rgba(color), anchor="ls")
        x += w + spacing
    return total

def tga(img, name):
    """32 bits BGRA, origem embaixo (padrão WoW)."""
    im = img.convert("RGBA")
    a = np.asarray(im)[::-1]  # bottom-up
    b = np.dstack([a[..., 2], a[..., 1], a[..., 0], a[..., 3]]).astype(np.uint8)
    h, w = b.shape[:2]
    hdr = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, w & 255, w >> 8, h & 255, h >> 8, 32, 8])
    with open(os.path.join(OUT, name + ".tga"), "wb") as f:
        f.write(hdr); f.write(b.tobytes())
    im.save(os.path.join(OUT, name + ".png"))

# ----------------------------------------------------------------------------- peças
def _draw_sculpted_button(w, h, radius, pad, theme):
    """Botão esculpido com sombra externa, bisel iluminado no topo, brilho especular e zero serrilhado.
    Nota: quando radius == h/2 e theme['uniform_x'] é True, é 100% uniforme em X no trecho reto (3-slice)."""
    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 88.0)  # escala normalizada para 2x (h=88)
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, xs, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, radius)

    # Coordenada vertical normalizada dentro do botão [0..1]
    t = np.clip((ys - y0) / max(1.0, float(h)), 0.0, 1.0)
    # Normal vertical de iluminação (-1 topo, +1 base)
    ny = (t - 0.5) * 2.0

    canvas = np.zeros((ch, cw, 4), np.float32)

    # 1. Sombra projetada suave (deslocada para baixo, contida dentro do pad)
    sh_dy = theme.get("shadow_dy", 3.5 * u)
    sh_sig = theme.get("shadow_sigma", 4.5 * u)
    sh_alpha = theme.get("shadow_alpha", 160.0)
    d_sh, _, _ = _sdf_rr(cw, ch, x0, y0 + sh_dy, x1, y1 + sh_dy, radius)
    sh_mask = np.where(d_sh <= 0.0, 1.0, np.exp(-0.5 * (d_sh / max(0.5, sh_sig)) ** 2))
    # Atenua a sombra perto da borda do canvas para nunca cortar seco
    edge_fade = (
        np.clip(xs / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((cw - xs) / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip(ys / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((ch - ys) / max(1.0, pad * 0.65), 0.0, 1.0)
    ) if pad > 2 else 1.0
    sh_arr = np.zeros((ch, cw, 4), np.float32)
    sh_arr[..., 0], sh_arr[..., 1], sh_arr[..., 2] = 2.0, 5.0, 11.0
    sh_arr[..., 3] = sh_alpha * sh_mask * edge_fade
    canvas = _blend_arr(canvas, sh_arr)

    # 2. Aura externa (ex.: estado ativo ciano/dourado) — suave e sem cortes
    if theme.get("aura_col") and pad > 2:
        ac = theme["aura_col"]
        sig1 = theme.get("aura_sig1", 8.5 * u)
        sig2 = theme.get("aura_sig2", 3.0 * u)
        a1 = theme.get("aura_a1", 88.0)
        a2 = theme.get("aura_a2", 115.0)
        g1 = np.where(d <= 0.0, 1.0, np.exp(-0.5 * (d / max(0.5, sig1)) ** 2))
        g2 = np.where(d <= 0.0, 1.0, np.exp(-0.5 * (d / max(0.5, sig2)) ** 2))
        aura = np.zeros((ch, cw, 4), np.float32)
        aura[..., 0], aura[..., 1], aura[..., 2] = ac[0], ac[1], ac[2]
        aura[..., 3] = np.clip((a1 * g1 + a2 * g2) * edge_fade, 0.0, 255.0)
        canvas = _blend_arr(canvas, aura)

    # 3. Sulco escuro externo (separa o bisel do fundo/aura com nitidez)
    groove_w = theme.get("groove_w", 1.8 * u)
    groove_cov = _stroke_sdf(d, 0.3 * u, groove_w)
    groove_arr = np.zeros((ch, cw, 4), np.float32)
    gc = theme.get("groove_col", (4, 9, 16, 232))
    groove_arr[..., 0], groove_arr[..., 1], groove_arr[..., 2] = gc[0], gc[1], gc[2]
    groove_arr[..., 3] = gc[3] * groove_cov
    canvas = _blend_arr(canvas, groove_arr)

    # 4. Corpo principal com volume convexo + profundidade interna
    inside = np.clip(0.5 - d, 0.0, 1.0)
    stops = theme["body_stops"]
    body = np.zeros((ch, cw, 4), np.float32)
    t_flat = t[:, 0]
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]
        p1, c1 = stops[i + 1]
        m = (t_flat >= p0) & (t_flat <= p1)
        if not m.any():
            continue
        k = (t_flat[m] - p0) / max(1e-6, (p1 - p0))
        for c_idx in range(4):
            body[m, :, c_idx] = (c0[c_idx] + (c1[c_idx] - c0[c_idx]) * k)[:, None]

    # Volume de cúpula (realce suave na metade superior + sombra de curvatura embaixo)
    dome = np.exp(-((t - 0.24) / 0.28) ** 2)
    dome_col = theme.get("dome_col", (120, 190, 240, 20))
    for c_idx in range(3):
        body[..., c_idx] = np.clip(body[..., c_idx] + dome_col[c_idx] * (dome_col[3] / 255.0) * dome, 0.0, 255.0)

    # Brilho horizontal opcional no centro (para botões de largura fixa, nunca 3-slice)
    if theme.get("center_lift"):
        cl_col, cl_amt = theme["center_lift"]
        hx = np.exp(-(((xs - (x0 + x1) * 0.5) / max(1.0, w * 0.38)) ** 2))
        hy = np.exp(-(((t - 0.35) / 0.45) ** 2))
        hl = hx * hy * (cl_amt / 255.0)
        for c_idx in range(3):
            body[..., c_idx] = np.clip(body[..., c_idx] + cl_col[c_idx] * hl, 0.0, 255.0)

    # Oclusão ambiental na borda interna inferior (dá sensação de chanfro encaixado)
    inner_ao = np.exp(-np.maximum(0.0, -d) / max(0.8, 5.5 * u)) * np.clip((t - 0.35) / 0.65, 0.0, 1.0)
    ao_str = theme.get("inner_ao", 0.32)
    body[..., :3] *= (1.0 - ao_str * inner_ao[..., None])

    # Reflexo vítreo suave na parte superior (contido bem acima do meio)
    gloss_a = theme.get("gloss_alpha", 22.0)
    if gloss_a > 0:
        gloss_t = np.clip(1.0 - t / 0.46, 0.0, 1.0) ** 1.6
        gc_rgb = theme.get("gloss_col", (215, 242, 255))
        for c_idx in range(3):
            body[..., c_idx] += (gc_rgb[c_idx] - body[..., c_idx]) * (gloss_a / 255.0) * gloss_t

    body[..., 3] *= inside
    canvas = _blend_arr(canvas, body)

    # 5. Bisel metálico direcional (borda externa iluminada no topo, escura na base)
    bw = theme.get("rim_w", 2.4 * u)
    rim_cov = np.clip(0.5 - d, 0.0, 1.0) * np.clip(0.5 + d + bw, 0.0, 1.0)
    rim_top = theme["rim_top"]
    rim_mid = theme["rim_mid"]
    rim_bot = theme["rim_bot"]
    # Interpola topo -> meio (t 0..0.5) e meio -> base (t 0.5..1)
    rim_arr = np.zeros((ch, cw, 4), np.float32)
    u1 = np.clip(t / 0.5, 0.0, 1.0)
    u2 = np.clip((t - 0.5) / 0.5, 0.0, 1.0)
    top_half = t <= 0.5
    for c_idx in range(4):
        c_top_mid = rim_top[c_idx] + (rim_mid[c_idx] - rim_top[c_idx]) * u1
        c_mid_bot = rim_mid[c_idx] + (rim_bot[c_idx] - rim_mid[c_idx]) * u2
        rim_arr[..., c_idx] = np.where(top_half, c_top_mid, c_mid_bot)
    rim_arr[..., 3] *= rim_cov
    canvas = _blend_arr(canvas, rim_arr)

    # 6. Filete especular interno no topo (catchlight nítido de 1px real)
    spec_cov = _stroke_sdf(d, -(bw + 0.9 * u), 1.6 * u)
    spec_w = np.clip(1.0 - t / 0.55, 0.0, 1.0) ** 1.35
    sc = theme.get("spec_col", (215, 242, 255, 84))
    spec_arr = np.zeros((ch, cw, 4), np.float32)
    spec_arr[..., 0], spec_arr[..., 1], spec_arr[..., 2] = sc[0], sc[1], sc[2]
    spec_arr[..., 3] = sc[3] * spec_cov * spec_w
    canvas = _blend_arr(canvas, spec_arr)

    # 7. Rebote de luz sutil na borda interna inferior (dá espessura ao vidro)
    if theme.get("bot_bounce"):
        bc = theme["bot_bounce"]
        bot_cov = _stroke_sdf(d, -(bw + 0.9 * u), 1.5 * u)
        bot_w = np.clip((t - 0.58) / 0.42, 0.0, 1.0) ** 1.4
        bot_arr = np.zeros((ch, cw, 4), np.float32)
        bot_arr[..., 0], bot_arr[..., 1], bot_arr[..., 2] = bc[0], bc[1], bc[2]
        bot_arr[..., 3] = bc[3] * bot_cov * bot_w
        canvas = _blend_arr(canvas, bot_arr)

    # 8. Filete interno recuado opcional (ex.: botão de ação principal)
    if theme.get("inner_frame"):
        ifc, off, fw = theme["inner_frame"]
        fcov = _stroke_sdf(d, -off, fw)
        farr = np.zeros((ch, cw, 4), np.float32)
        farr[..., 0], farr[..., 1], farr[..., 2] = ifc[0], ifc[1], ifc[2]
        farr[..., 3] = ifc[3] * fcov
        canvas = _blend_arr(canvas, farr)

    return Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8), "RGBA")


def draw_pill(w, h, on=False, radius=None, pad=0):
    """Pílula de filtro esculpida (w x h + 2*pad)."""
    r = radius if radius is not None else h / 2.0
    u = max(0.5, h / 88.0)
    if on:
        theme = {
            "shadow_dy": 3.0 * u,
            "shadow_sigma": 4.5 * u,
            "shadow_alpha": 135.0,
            "aura_col": (55, 212, 255),
            "aura_sig1": 8.0 * u,
            "aura_sig2": 2.6 * u,
            "aura_a1": 74.0,
            "aura_a2": 108.0,
            "groove_w": 1.8 * u,
            "groove_col": (3, 12, 20, 225),
            "body_stops": [
                (0.00, (38, 108, 142, 250)),
                (0.42, (22, 72, 102, 252)),
                (0.82, (13, 44, 68, 254)),
                (1.00, (9, 31, 50, 254)),
            ],
            "dome_col": (110, 228, 255, 36),
            "inner_ao": 0.24,
            "gloss_alpha": 38.0,
            "gloss_col": (220, 252, 255),
            "rim_w": 2.6 * u,
            "rim_top": (210, 250, 255, 250),
            "rim_mid": (100, 226, 255, 236),
            "rim_bot": (42, 154, 196, 210),
            "spec_col": (235, 254, 255, 132),
            "bot_bounce": (78, 220, 255, 42),
        }
    else:
        theme = {
            "shadow_dy": 3.5 * u,
            "shadow_sigma": 4.2 * u,
            "shadow_alpha": 165.0,
            "groove_w": 1.8 * u,
            "groove_col": (3, 7, 14, 230),
            "body_stops": [
                (0.00, (32, 50, 74, 248)),
                (0.38, (21, 35, 53, 250)),
                (0.78, (13, 23, 37, 252)),
                (1.00, (9, 17, 28, 254)),
            ],
            "dome_col": (140, 198, 245, 22),
            "inner_ao": 0.34,
            "gloss_alpha": 22.0,
            "gloss_col": (205, 235, 255),
            "rim_w": 2.4 * u,
            "rim_top": (152, 188, 224, 190),
            "rim_mid": (92, 124, 158, 135),
            "rim_bot": (48, 68, 92, 150),
            "spec_col": (208, 236, 255, 78),
            "bot_bounce": (110, 165, 210, 20),
        }
    return _draw_sculpted_button(w, h, r, pad, theme)


def draw_pill_hover(w, h, radius=None, pad=0):
    """Camada aditiva de brilho ao passar o mouse sobre uma pílula (uniforme em X)."""
    r = radius if radius is not None else h / 2.0
    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 88.0)
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, _, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, r)
    t = np.clip((ys - y0) / max(1.0, float(h)), 0.0, 1.0)
    inside = np.clip(0.5 - d, 0.0, 1.0)

    arr = np.zeros((ch, cw, 4), np.float32)
    # Brilho sutil na superfície superior
    sheen = inside * (np.clip(1.0 - t / 0.65, 0.0, 1.0) ** 1.4)
    arr[..., 0], arr[..., 1], arr[..., 2] = 125.0, 225.0, 255.0
    arr[..., 3] = 44.0 * sheen

    # Realce no bisel superior
    rim = _stroke_sdf(d, -1.2 * u, 2.8 * u) * (np.clip(1.0 - t / 0.72, 0.0, 1.0) ** 1.1)
    rim_arr = np.zeros((ch, cw, 4), np.float32)
    rim_arr[..., 0], rim_arr[..., 1], rim_arr[..., 2] = 190.0, 245.0, 255.0
    rim_arr[..., 3] = 135.0 * rim
    arr = _add_arr(arr, rim_arr)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def draw_saved_btn(w, h, on=False, pad=16):
    """Botão bronze/ouro escovado 'Itens salvos' da barra lateral."""
    u = max(0.5, h / 76.0)
    r = 12.0 * u
    if on:
        theme = {
            "shadow_dy": 3.0 * u,
            "shadow_sigma": 4.2 * u,
            "shadow_alpha": 165.0,
            "aura_col": (110, 225, 255),
            "aura_sig1": 6.5 * u,
            "aura_sig2": 2.4 * u,
            "aura_a1": 58.0,
            "aura_a2": 90.0,
            "groove_w": 1.8 * u,
            "groove_col": (10, 14, 18, 232),
            "body_stops": [
                (0.00, (132, 102, 52, 250)),
                (0.45, (96, 72, 34, 252)),
                (1.00, (62, 46, 22, 254)),
            ],
            "dome_col": (255, 232, 170, 34),
            "center_lift": ((255, 238, 195), 34),
            "inner_ao": 0.26,
            "gloss_alpha": 34.0,
            "gloss_col": (255, 246, 218),
            "rim_w": 2.5 * u,
            "rim_top": (185, 244, 255, 242),
            "rim_mid": (236, 200, 128, 222),
            "rim_bot": (132, 100, 48, 210),
            "spec_col": (255, 250, 228, 125),
            "bot_bounce": (110, 225, 255, 38),
            "inner_frame": ((255, 236, 186, 48), 5.0 * u, 1.2 * u),
        }
    else:
        theme = {
            "shadow_dy": 3.2 * u,
            "shadow_sigma": 4.0 * u,
            "shadow_alpha": 175.0,
            "groove_w": 1.8 * u,
            "groove_col": (10, 8, 4, 232),
            "body_stops": [
                (0.00, (118, 89, 44, 248)),
                (0.45, (84, 62, 29, 250)),
                (1.00, (54, 39, 18, 252)),
            ],
            "dome_col": (255, 224, 155, 28),
            "center_lift": ((255, 232, 178), 26),
            "inner_ao": 0.34,
            "gloss_alpha": 26.0,
            "gloss_col": (255, 242, 204),
            "rim_w": 2.4 * u,
            "rim_top": (252, 224, 158, 232),
            "rim_mid": (200, 162, 92, 195),
            "rim_bot": (118, 88, 42, 205),
            "spec_col": (255, 246, 212, 105),
            "bot_bounce": (235, 195, 118, 26),
            "inner_frame": ((255, 228, 165, 32), 5.0 * u, 1.2 * u),
        }
    return _draw_sculpted_button(w, h, r, pad, theme)


def draw_action_btn(w, h, on=False, pad=20):
    """Botão de ação principal (ex.: PROVADOR 3D) em aço-obsidiana com bisel esculpido."""
    u = max(0.5, h / 76.0)
    r = 14.0 * u
    if on:
        theme = {
            "shadow_dy": 3.2 * u,
            "shadow_sigma": 4.4 * u,
            "shadow_alpha": 150.0,
            "aura_col": (60, 212, 255),
            "aura_sig1": 7.5 * u,
            "aura_sig2": 2.6 * u,
            "aura_a1": 66.0,
            "aura_a2": 98.0,
            "groove_w": 1.8 * u,
            "groove_col": (4, 12, 20, 232),
            "body_stops": [
                (0.00, (36, 98, 130, 250)),
                (0.45, (21, 64, 92, 252)),
                (1.00, (11, 36, 56, 254)),
            ],
            "dome_col": (125, 232, 255, 36),
            "center_lift": ((150, 238, 255), 32),
            "inner_ao": 0.24,
            "gloss_alpha": 34.0,
            "gloss_col": (222, 250, 255),
            "rim_w": 2.6 * u,
            "rim_top": (205, 248, 255, 245),
            "rim_mid": (106, 224, 252, 228),
            "rim_bot": (48, 148, 188, 210),
            "spec_col": (235, 254, 255, 128),
            "bot_bounce": (85, 220, 255, 40),
            "inner_frame": ((185, 242, 255, 42), 5.5 * u, 1.2 * u),
        }
    else:
        theme = {
            "shadow_dy": 3.5 * u,
            "shadow_sigma": 4.2 * u,
            "shadow_alpha": 175.0,
            "groove_w": 1.8 * u,
            "groove_col": (3, 7, 14, 235),
            "body_stops": [
                (0.00, (34, 52, 74, 250)),
                (0.42, (20, 34, 52, 252)),
                (0.82, (13, 23, 37, 253)),
                (1.00, (9, 17, 29, 254)),
            ],
            "dome_col": (165, 205, 242, 24),
            "center_lift": ((235, 218, 176), 18),
            "inner_ao": 0.34,
            "gloss_alpha": 24.0,
            "gloss_col": (215, 238, 255),
            "rim_w": 2.5 * u,
            "rim_top": (214, 206, 182, 215),
            "rim_mid": (114, 144, 174, 165),
            "rim_bot": (54, 74, 98, 180),
            "spec_col": (230, 242, 255, 92),
            "bot_bounce": (120, 175, 215, 24),
            "inner_frame": ((232, 202, 138, 42), 5.5 * u, 1.2 * u),
        }
    return _draw_sculpted_button(w, h, r, pad, theme)


def draw_search(w, h):
    img = blank(w, h)
    r = h / 2.0
    u = max(0.5, h / 88.0)
    rr(img, (0, 0, w, h), r,
       fill=vgrad(w, h, [(0, (10, 19, 32, 242)), (0.5, (8, 15, 26, 244)), (1, (11, 20, 34, 246))]),
       border=rgba((102, 134, 166, 115)), bw=2.2 * u)
    # sombra interna funda no topo (campo rebaixado contrasta com os botões em relevo)
    sh = vgrad(w, h, [(0, (0, 0, 0, 145)), (0.38, (0, 0, 0, 36)), (1, (0, 0, 0, 0))])
    rr(img, (2 * u, 2 * u, w - 2 * u, h - 2 * u), max(1, r - 2 * u), fill=sh)
    # filete sutil de luz na borda inferior interna (reflexo de chanfro rebaixado)
    lip = vgrad(w, h, [(0, (0, 0, 0, 0)), (0.86, (0, 0, 0, 0)), (1, (145, 190, 228, 34))])
    rr(img, (2 * u, 2 * u, w - 2 * u, h - 2 * u), max(1, r - 2 * u), fill=lip)
    return img


def draw_panel(w, h, radius=6):
    img = blank(w, h)
    rr(img, (0, 0, w, h), radius,
       fill=vgrad(w, h, [(0, (11, 21, 34, 238)), (1, (7, 14, 24, 235))]),
       border=rgba((95, 125, 155, 82)), bw=1.8)
    sh = vgrad(w, h, [(0, (0, 0, 0, 90)), (0.5, (0, 0, 0, 0)), (1, (0, 0, 0, 80))])
    rr(img, (1, 1, w - 1, h - 1), max(1, radius - 1), fill=sh)
    return img


def draw_row(w, h, sel=False, pad=8):
    """Linha da árvore de categorias (normal ou selecionada com filete luminoso integrado)."""
    if not sel:
        img = blank(w, h)
        u = max(0.5, h / 56.0)
        rr(img, (0, 0, w, h), 10 * u,
           fill=vgrad(w, h, [(0, (28, 43, 62, 164)), (1, (17, 28, 42, 170))]),
           border=rgba((92, 124, 156, 76)), bw=1.5 * u)
        lip = vgrad(w, h, [(0, (185, 222, 255, 28)), (0.28, (0, 0, 0, 0)), (1, (0, 0, 0, 0))])
        rr(img, (2 * u, 2 * u, w - 2 * u, h - 2 * u), 8 * u, fill=lip)
        return img

    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 56.0)
    r = 10.0 * u
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, xs, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, r)
    tx = np.clip((xs - x0) / max(1.0, float(w)), 0.0, 1.0)
    ty = np.clip((ys - y0) / max(1.0, float(h)), 0.0, 1.0)
    inside = np.clip(0.5 - d, 0.0, 1.0)

    canvas = np.zeros((ch, cw, 4), np.float32)
    edge_fade = (
        np.clip(xs / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((cw - xs) / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip(ys / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((ch - ys) / max(1.0, pad * 0.65), 0.0, 1.0)
    ) if pad > 2 else 1.0

    # 1. Aura externa suave concentrada no lado esquerdo (sem círculo duro)
    left_bias = np.exp(-tx / 0.38)
    g_out = np.where(d <= 0.0, 1.0, np.exp(-0.5 * (d / max(0.5, 3.2 * u)) ** 2))
    aura = np.zeros((ch, cw, 4), np.float32)
    aura[..., 0], aura[..., 1], aura[..., 2] = 62.0, 205.0, 250.0
    aura[..., 3] = 85.0 * g_out * (0.25 + 0.75 * left_bias) * edge_fade
    canvas = _blend_arr(canvas, aura)

    # 2. Corpo vítreo ciano (forte à esquerda, dissipa com elegância para a direita)
    body = np.zeros((ch, cw, 4), np.float32)
    stops_x = [(0.0, (28, 96, 128, 232)), (0.38, (18, 66, 94, 208)), (0.78, (11, 38, 58, 168)), (1.0, (9, 25, 42, 130))]
    tx_flat = tx[0, :]
    for i in range(len(stops_x) - 1):
        p0, c0 = stops_x[i]; p1, c1 = stops_x[i + 1]
        m = (tx_flat >= p0) & (tx_flat <= p1)
        if not m.any():
            continue
        k = (tx_flat[m] - p0) / max(1e-6, (p1 - p0))
        for ci in range(4):
            body[:, m, ci] = (c0[ci] + (c1[ci] - c0[ci]) * k)[None, :]

    # Curvatura vertical sutil (topo levemente mais claro, base mais funda)
    top_lift = (np.clip(1.0 - ty / 0.50, 0.0, 1.0) ** 1.6) * (0.35 + 0.65 * left_bias)
    for ci, lv in enumerate((135.0, 225.0, 255.0)):
        body[..., ci] = np.clip(body[..., ci] + lv * 0.14 * top_lift, 0.0, 255.0)
    bot_shade = 1.0 - 0.18 * np.clip((ty - 0.55) / 0.45, 0.0, 1.0)
    body[..., :3] *= bot_shade[..., None]
    body[..., 3] *= inside
    canvas = _blend_arr(canvas, body)

    # 3. Bisel fino direcional (brilhante à esquerda/topo, suave à direita)
    rim_cov = np.clip(0.5 - d, 0.0, 1.0) * np.clip(0.5 + d + 1.8 * u, 0.0, 1.0)
    rim_w = (0.35 + 0.65 * np.exp(-tx / 0.55)) * (1.0 - 0.35 * ty)
    rim = np.zeros((ch, cw, 4), np.float32)
    rim[..., 0] = 90.0 + 95.0 * rim_w
    rim[..., 1] = 170.0 + 75.0 * rim_w
    rim[..., 2] = 210.0 + 45.0 * rim_w
    rim[..., 3] = (85.0 + 135.0 * rim_w) * rim_cov
    canvas = _blend_arr(canvas, rim)

    # 4. Filete luminoso encapsulado na borda esquerda (substitui o retângulo e o círculo feio)
    bx0 = x0 + 6.0 * u
    bx1 = bx0 + 5.0 * u
    by0 = y0 + 11.0 * u
    by1 = y1 - 11.0 * u
    d_bar, _, _ = _sdf_rr(cw, ch, bx0, by0, bx1, by1, 2.5 * u)
    bar_glow = np.exp(-0.5 * (np.maximum(0.0, d_bar) / (7.0 * u)) ** 2) * inside
    bglow_arr = np.zeros((ch, cw, 4), np.float32)
    bglow_arr[..., 0], bglow_arr[..., 1], bglow_arr[..., 2] = 95.0, 230.0, 255.0
    bglow_arr[..., 3] = 88.0 * bar_glow
    canvas = _add_arr(canvas, bglow_arr)

    bar_cov = np.clip(0.5 - d_bar, 0.0, 1.0)
    bar_core = np.clip(0.5 - (d_bar + 1.0 * u), 0.0, 1.0)
    bar_arr = np.zeros((ch, cw, 4), np.float32)
    bar_arr[..., 0] = 115.0 + 125.0 * bar_core
    bar_arr[..., 1] = 232.0 + 23.0 * bar_core
    bar_arr[..., 2] = 255.0
    bar_arr[..., 3] = 245.0 * bar_cov
    canvas = _blend_arr(canvas, bar_arr)

    return Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8), "RGBA")


def draw_row_hover(w, h):
    """Realce suave ao passar o mouse sobre uma linha de categoria."""
    u = max(0.5, h / 56.0)
    img = blank(w, h)
    rr(img, (0, 0, w, h), 10 * u,
       fill=hgrad(w, h, [(0, (44, 88, 120, 118)), (0.65, (24, 48, 72, 72)), (1, (14, 28, 44, 28))]),
       border=rgba((135, 200, 240, 105)), bw=1.4 * u)
    return img

def draw_card(w, h, on=False, pad=36):
    """Card do catálogo esculpido (w x h em 2x + pad em cada lado para sombra/aura)."""
    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 360.0)
    r = 22.0 * u
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, xs, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, r)
    t = np.clip((ys - y0) / max(1.0, float(h)), 0.0, 1.0)
    tx = np.clip((xs - x0) / max(1.0, float(w)), 0.0, 1.0)

    canvas = np.zeros((ch, cw, 4), np.float32)
    edge_fade = (
        np.clip(xs / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((cw - xs) / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip(ys / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((ch - ys) / max(1.0, pad * 0.65), 0.0, 1.0)
    ) if pad > 2 else 1.0

    # 1. Sombra projetada suave (eleva o card sobre o fundo)
    sh_dy = 5.0 * u
    sh_sig = 9.0 * u if not on else 8.0 * u
    d_sh, _, _ = _sdf_rr(cw, ch, x0, y0 + sh_dy, x1, y1 + sh_dy, r)
    sh_mask = np.where(d_sh <= 0.0, 1.0, np.exp(-0.5 * (d_sh / max(0.5, sh_sig)) ** 2))
    sh_arr = np.zeros((ch, cw, 4), np.float32)
    sh_arr[..., 0], sh_arr[..., 1], sh_arr[..., 2] = 2.0, 5.0, 10.0
    sh_arr[..., 3] = (175.0 if not on else 155.0) * sh_mask * edge_fade
    canvas = _blend_arr(canvas, sh_arr)

    # 2. Aura externa ciano quando selecionado
    if on and pad > 2:
        g1 = np.where(d <= 0.0, 1.0, np.exp(-0.5 * (d / max(0.5, 13.0 * u)) ** 2))
        g2 = np.where(d <= 0.0, 1.0, np.exp(-0.5 * (d / max(0.5, 4.2 * u)) ** 2))
        aura = np.zeros((ch, cw, 4), np.float32)
        aura[..., 0], aura[..., 1], aura[..., 2] = 72.0, 218.0, 255.0
        aura[..., 3] = np.clip((92.0 * g1 + 132.0 * g2) * edge_fade, 0.0, 255.0)
        canvas = _blend_arr(canvas, aura)

    # 3. Sulco escuro externo
    groove_cov = _stroke_sdf(d, 0.4 * u, 2.0 * u)
    groove = np.zeros((ch, cw, 4), np.float32)
    groove[..., 0], groove[..., 1], groove[..., 2] = 3.0, 7.0, 13.0
    groove[..., 3] = 235.0 * groove_cov
    canvas = _blend_arr(canvas, groove)

    # 4. Corpo arquitetônico em 2 níveis: placa superior + doca inferior recuada
    inside = np.clip(0.5 - d, 0.0, 1.0)
    footer_t = 142.0 / 180.0  # y=142 em 180 (rodapé de 38px)
    body = np.zeros((ch, cw, 4), np.float32)
    if on:
        stops = [(0.0, (25, 62, 90, 252)), (0.42, (15, 39, 61, 253)), (footer_t, (10, 25, 42, 254)), (1.0, (7, 17, 30, 254))]
    else:
        stops = [(0.0, (22, 36, 56, 250)), (0.45, (14, 24, 39, 251)), (footer_t, (10, 18, 30, 252)), (1.0, (7, 13, 23, 253))]
    t_flat = t[:, 0]
    for i in range(len(stops) - 1):
        p0, c0 = stops[i]; p1, c1 = stops[i + 1]
        m = (t_flat >= p0) & (t_flat <= p1)
        if not m.any():
            continue
        k = (t_flat[m] - p0) / max(1e-6, (p1 - p0))
        for ci in range(4):
            body[m, :, ci] = (c0[ci] + (c1[ci] - c0[ci]) * k)[:, None]

    # Iluminação arquitetônica limpa (vinheta sutil nas bordas laterais/base, sem mancha oval)
    vign_x = 1.0 - 0.16 * ((tx - 0.38) ** 2) / (0.62 ** 2)
    top_lift = np.clip(1.0 - t / 0.55, 0.0, 1.0) ** 1.7
    lift_rgb = (78, 195, 245) if on else (90, 145, 200)
    lift_amt = (0.14 if on else 0.07) * top_lift * vign_x
    for ci in range(3):
        body[..., ci] = np.clip(body[..., ci] * vign_x + lift_rgb[ci] * lift_amt, 0.0, 255.0)

    # Doca inferior recuada (fundo mais escuro + sombra projetada logo abaixo da divisória)
    in_footer = t >= footer_t
    ft_dist = np.maximum(0.0, (t - footer_t) * h)
    cast_sh = np.exp(-ft_dist / max(1.0, 7.0 * u)) * 0.42
    foot_dark = np.where(in_footer, 0.72 - cast_sh * 0.35, 1.0)
    body[..., :3] *= foot_dark[..., None]

    # Divisória gravada em y = footer_t (fade suave nas pontas)
    div_y = y0 + footer_t * h
    div_fade = np.clip(np.sin(np.pi * tx) * 1.4, 0.0, 1.0)
    div_dark = np.exp(-((ys - (div_y - 1.0 * u)) / (0.9 * u)) ** 2) * div_fade
    div_lit = np.exp(-((ys - (div_y + 1.0 * u)) / (0.9 * u)) ** 2) * div_fade
    body[..., :3] *= (1.0 - 0.65 * div_dark[..., None])
    lit_c = (115, 220, 255) if on else (130, 168, 205)
    lit_a = (0.28 if on else 0.18) * div_lit
    for ci in range(3):
        body[..., ci] = np.clip(body[..., ci] + lit_c[ci] * lit_a, 0.0, 255.0)

    # Brilho interno perimetral no estado selecionado (energia ciano entrando da borda)
    if on:
        in_edge = np.exp(-np.maximum(0.0, -d) / max(1.0, 14.0 * u))
        edge_c = (70, 215, 255)
        for ci in range(3):
            body[..., ci] = np.clip(body[..., ci] + edge_c[ci] * 0.22 * in_edge, 0.0, 255.0)

    # Oclusão ambiental suave perto da borda interna inferior
    inner_ao = np.exp(-np.maximum(0.0, -d) / max(1.0, 6.0 * u)) * np.clip((t - 0.5) / 0.5, 0.0, 1.0)
    body[..., :3] *= (1.0 - 0.28 * inner_ao[..., None])

    body[..., 3] *= inside
    canvas = _blend_arr(canvas, body)

    # 5. Bisel metálico direcional na borda externa
    bw = (3.4 if on else 2.6) * u
    rim_cov = np.clip(0.5 - d, 0.0, 1.0) * np.clip(0.5 + d + bw, 0.0, 1.0)
    if on:
        rt, rm, rb = (218, 252, 255, 255), (96, 226, 255, 245), (48, 168, 212, 228)
    else:
        rt, rm, rb = (150, 184, 218, 190), (84, 114, 146, 132), (46, 66, 90, 155)
    rim_arr = np.zeros((ch, cw, 4), np.float32)
    u1 = np.clip(t / 0.5, 0.0, 1.0)
    u2 = np.clip((t - 0.5) / 0.5, 0.0, 1.0)
    top_half = t <= 0.5
    for ci in range(4):
        c1 = rt[ci] + (rm[ci] - rt[ci]) * u1
        c2 = rm[ci] + (rb[ci] - rm[ci]) * u2
        rim_arr[..., ci] = np.where(top_half, c1, c2)
    rim_arr[..., 3] *= rim_cov
    canvas = _blend_arr(canvas, rim_arr)

    # 6. Filete especular interno no topo + moldura interna recuada
    spec_cov = _stroke_sdf(d, -(bw + 0.9 * u), 1.6 * u)
    spec_w = np.clip(1.0 - t / 0.45, 0.0, 1.0) ** 1.3
    sc = (232, 254, 255, 145) if on else (210, 236, 255, 78)
    spec = np.zeros((ch, cw, 4), np.float32)
    spec[..., 0], spec[..., 1], spec[..., 2] = sc[0], sc[1], sc[2]
    spec[..., 3] = sc[3] * spec_cov * spec_w
    canvas = _blend_arr(canvas, spec)

    # Moldura fina interna recuada (d = -8*u)
    in_cov = _stroke_sdf(d, -7.5 * u, 1.2 * u)
    in_col = (150, 242, 255, 72) if on else (140, 178, 215, 24)
    inf = np.zeros((ch, cw, 4), np.float32)
    inf[..., 0], inf[..., 1], inf[..., 2] = in_col[0], in_col[1], in_col[2]
    inf[..., 3] = in_col[3] * in_cov
    canvas = _blend_arr(canvas, inf)

    # 7. Realces sutis nos 4 cantos (acentua a lapidação quando selecionado)
    if on:
        for cx_c, cy_c in [(x0 + 6 * u, y0 + 6 * u), (x1 - 6 * u, y0 + 6 * u),
                           (x0 + 6 * u, y1 - 6 * u), (x1 - 6 * u, y1 - 6 * u)]:
            dist_c = np.hypot(xs - cx_c, ys - cy_c)
            flare_c = np.exp(-0.5 * (dist_c / (12.0 * u)) ** 2) * np.clip(0.5 - d + 2.0 * u, 0.0, 1.0)
            fl = np.zeros((ch, cw, 4), np.float32)
            fl[..., 0], fl[..., 1], fl[..., 2] = 195.0, 248.0, 255.0
            fl[..., 3] = 95.0 * flare_c
            canvas = _add_arr(canvas, fl)

    return Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8), "RGBA")


def draw_card_on(w, h, pad=36):
    return draw_card(w, h, on=True, pad=pad)


def draw_card_hover(w, h, pad=36):
    """Camada aditiva limpa ao passar o mouse sobre um card."""
    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 360.0)
    r = 22.0 * u
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, _, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, r)
    t = np.clip((ys - y0) / max(1.0, float(h)), 0.0, 1.0)
    inside = np.clip(0.5 - d, 0.0, 1.0)

    arr = np.zeros((ch, cw, 4), np.float32)
    sheen = inside * (np.clip(1.0 - t / 0.55, 0.0, 1.0) ** 1.5)
    arr[..., 0], arr[..., 1], arr[..., 2] = 115.0, 215.0, 255.0
    arr[..., 3] = 28.0 * sheen

    rim = _stroke_sdf(d, -1.4 * u, 3.0 * u) * (0.45 + 0.55 * np.clip(1.0 - t / 0.75, 0.0, 1.0))
    rim_arr = np.zeros((ch, cw, 4), np.float32)
    rim_arr[..., 0], rim_arr[..., 1], rim_arr[..., 2] = 175.0, 238.0, 255.0
    rim_arr[..., 3] = 120.0 * rim
    arr = _add_arr(arr, rim_arr)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def draw_card_aura(w, h, pad=36):
    """Aura pulsante perimetral + brilhos de borda (ADD) para o card selecionado."""
    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 360.0)
    r = 22.0 * u
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, xs, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, r)
    edge_fade = (
        np.clip(xs / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((cw - xs) / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip(ys / max(1.0, pad * 0.65), 0.0, 1.0)
        * np.clip((ch - ys) / max(1.0, pad * 0.65), 0.0, 1.0)
    )
    # Brilho concentrado na própria borda + halo externo suave
    rim_band = np.exp(-0.5 * (d / (2.8 * u)) ** 2)
    outer_bloom = np.where(d <= 0.0, np.exp(d / (8.0 * u)), np.exp(-0.5 * (d / (11.0 * u)) ** 2))
    # Pontos luminosos no topo-centro e base-centro para dar profundidade viva
    tx = (xs - (x0 + x1) * 0.5) / max(1.0, w * 0.35)
    top_crest = np.exp(-0.5 * (tx ** 2)) * np.exp(-0.5 * ((ys - y0) / (7.0 * u)) ** 2)
    bot_crest = np.exp(-0.5 * (tx ** 2)) * np.exp(-0.5 * ((ys - y1) / (7.0 * u)) ** 2)

    arr = np.zeros((ch, cw, 4), np.float32)
    arr[..., 0], arr[..., 1], arr[..., 2] = 105.0, 232.0, 255.0
    arr[..., 3] = np.clip((95.0 * outer_bloom + 135.0 * rim_band + 90.0 * (top_crest + bot_crest)) * edge_fade, 0.0, 255.0)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def draw_card_rarity(w, h, pad=36):
    """Lavagem radial branca no canto superior esquerdo (tingida por raridade no jogo)."""
    cw, ch = int(w + pad * 2), int(h + pad * 2)
    u = max(0.5, h / 360.0)
    r = 22.0 * u
    x0, y0, x1, y1 = float(pad), float(pad), float(pad + w), float(pad + h)
    d, xs, ys = _sdf_rr(cw, ch, x0, y0, x1, y1, r)
    inside = np.clip(0.5 - d, 0.0, 1.0)
    # Foco atrás do ícone (x = pad + 45*2*u, y = pad + 46*2*u)
    cx = x0 + 90.0 * u
    cy = y0 + 92.0 * u
    dist = np.hypot((xs - cx) / 1.35, ys - cy)
    wash = np.exp(-0.5 * (dist / (135.0 * u)) ** 2)
    # Acento sutil na quina superior esquerda
    rim_tl = _stroke_sdf(d, -1.5 * u, 3.0 * u) * np.exp(-0.5 * (dist / (180.0 * u)) ** 2)
    arr = np.zeros((ch, cw, 4), np.float32)
    arr[..., 0], arr[..., 1], arr[..., 2] = 255.0, 255.0, 255.0
    arr[..., 3] = np.clip((185.0 * wash + 220.0 * rim_tl) * inside, 0.0, 255.0)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def draw_slot(w, h, radius=8):
    """Soquete recuado e esculpido para o ícone do item."""
    img = blank(w, h)
    u = max(0.5, h / 128.0)
    rr(img, (0, 0, w, h), radius,
       fill=vgrad(w, h, [(0, (5, 10, 17, 255)), (1, (9, 17, 28, 255))]),
       border=rgba((118, 165, 206, 155)), bw=2.4 * u)
    sh = vgrad(w, h, [(0, (0, 0, 0, 160)), (0.45, (0, 0, 0, 40)), (1, (0, 0, 0, 0))])
    rr(img, (2 * u, 2 * u, w - 2 * u, h - 2 * u), max(1, radius - 2 * u), fill=sh)
    return img


def draw_slot_frame(w, h, radius=12):
    """Sobreposição interna para o ícone: arredonda cantos, projeta sombra interna e dá bisel de vidro."""
    d, _, ys = _sdf_rr(w, h, 0.0, 0.0, float(w), float(h), radius)
    u = max(0.5, h / 116.0)
    t = np.clip(ys / max(1.0, float(h)), 0.0, 1.0)
    arr = np.zeros((h, w, 4), np.float32)
    # Máscara suave nos cantos (cobre os pixels quadrados do ícone fora do raio)
    outside = np.clip(d + 0.5, 0.0, 1.0)
    # Sombra interna nas bordas (profundidade de encaixe)
    in_sh = np.exp(-np.maximum(0.0, -d) / max(1.0, 7.5 * u))
    sh_top = in_sh * (0.65 + 0.35 * np.clip(1.0 - t / 0.5, 0.0, 1.0))
    arr[..., 0], arr[..., 1], arr[..., 2] = 4.0, 9.0, 16.0
    arr[..., 3] = np.clip(255.0 * outside + 150.0 * sh_top * (1.0 - outside), 0.0, 255.0)
    # Filete metálico interno fino + reflexo no topo esquerdo
    rim = _stroke_sdf(d, -1.2 * u, 1.8 * u)
    rim_col = np.zeros((h, w, 4), np.float32)
    rim_col[..., 0] = 165.0 - 70.0 * t
    rim_col[..., 1] = 205.0 - 65.0 * t
    rim_col[..., 2] = 235.0 - 55.0 * t
    rim_col[..., 3] = (155.0 - 65.0 * t) * rim
    arr = _blend_arr(arr, rim_col)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")


def draw_slot_rim(w, h, radius=14):
    """Aro branco neutro ao redor do soquete para tingir com a cor da raridade."""
    d, _, ys = _sdf_rr(w, h, 0.0, 0.0, float(w), float(h), radius)
    u = max(0.5, h / 124.0)
    t = np.clip(ys / max(1.0, float(h)), 0.0, 1.0)
    rim = _stroke_sdf(d, -1.4 * u, 2.8 * u)
    glow_out = np.exp(-0.5 * (d / (3.2 * u)) ** 2)
    arr = np.zeros((h, w, 4), np.float32)
    arr[..., 0], arr[..., 1], arr[..., 2] = 255.0, 255.0, 255.0
    arr[..., 3] = np.clip((215.0 * rim + 95.0 * glow_out) * (1.0 - 0.30 * t), 0.0, 255.0)
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")

def draw_head(w, h, radius=8):
    """Cabeçalho azul do card de detalhes (largura fixa)."""
    img = blank(w, h)
    base = hgrad(w, h, [(0, (26, 74, 104, 252)), (0.42, (22, 62, 92, 250)), (1, (14, 38, 60, 252))])
    rr(img, (0, 0, w, h), radius, fill=base, mask=True)
    g = blank(w, h)
    d = ImageDraw.Draw(g)
    d.ellipse([w * 0.42, -h * 0.7, w * 1.15, h * 0.95], fill=(120, 228, 255, 120))
    g = g.filter(ImageFilter.GaussianBlur(28))
    rr(g, (0, 0, w, h), radius, fill=None, mask=True)
    paste(img, g, (0, 0))
    # riscos diagonais suaves (compostos com blend, não buracos)
    st = blank(w, h)
    d = ImageDraw.Draw(st)
    for i in range(3):
        x = w * (0.46 + i * 0.16)
        d.polygon([(x, 0), (x + 14, 0), (x - 54, h), (x - 68, h)], fill=(180, 230, 255, 16))
    img.alpha_composite(st)
    # borda inferior
    d = ImageDraw.Draw(img)
    d.rectangle([0, h - 1.4, w, h], fill=(120, 215, 240, 90))
    # moldura
    rr(img, (0, 0, w, h), radius, fill=None, border=rgba((130, 190, 215, 120)), bw=1.2, mask=False)
    return img

def draw_box(w, h, radius=7):
    img = blank(w, h)
    rr(img, (0, 0, w, h), radius,
       fill=vgrad(w, h, [(0, (14, 24, 38, 228)), (1, (8, 15, 25, 232))]),
       border=rgba((96, 128, 160, 82)), bw=1.6)
    lip = vgrad(w, h, [(0, (185, 225, 255, 22)), (0.24, (0, 0, 0, 0)), (1, (0, 0, 0, 0))])
    rr(img, (2, 2, w - 2, h - 2), max(1, radius - 2), fill=lip)
    return img

def glyph(name, size, col=(255, 255, 255, 255)):
    """Ícones vetoriais simples em branco (tingidos no jogo)."""
    s = size
    img = blank(s, s)
    d = ImageDraw.Draw(img)
    if name == "search":
        d.ellipse([s * 0.14, s * 0.14, s * 0.68, s * 0.68], outline=col, width=int(s * 0.10))
        d.line([s * 0.58, s * 0.58, s * 0.88, s * 0.88], fill=col, width=int(s * 0.12))
    elif name == "globe":
        d.ellipse([s * 0.08, s * 0.08, s * 0.92, s * 0.92], outline=col, width=int(s * 0.07))
        d.line([s * 0.08, s * 0.5, s * 0.92, s * 0.5], fill=col, width=int(s * 0.05))
        d.arc([s * 0.28, s * 0.08, s * 0.72, s * 0.92], 0, 360, fill=col, width=int(s * 0.05))
    elif name == "chevron":
        d.line([s * 0.18, s * 0.36, s * 0.5, s * 0.66, s * 0.82, s * 0.36], fill=col, width=int(s * 0.11), joint="curve")
    elif name == "star":
        pts = []
        for i in range(10):
            a = -math.pi / 2 + i * math.pi / 5
            r = s * (0.46 if i % 2 == 0 else 0.19)
            pts.append((s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r))
        d.polygon(pts, fill=col)
    elif name == "diamond":
        d.polygon([(s / 2, s * 0.08), (s * 0.92, s / 2), (s / 2, s * 0.92), (s * 0.08, s / 2)], fill=col)
    elif name == "shield":
        d.polygon([(s / 2, s * 0.06), (s * 0.9, s * 0.2), (s * 0.9, s * 0.52),
                   (s / 2, s * 0.94), (s * 0.1, s * 0.52), (s * 0.1, s * 0.2)], fill=col)
    elif name == "coin":
        d.ellipse([s * 0.1, s * 0.1, s * 0.9, s * 0.9], fill=col)
        d.ellipse([s * 0.26, s * 0.26, s * 0.74, s * 0.74], fill=(0, 0, 0, 0))
    elif name == "skull":
        d.ellipse([s * 0.16, s * 0.1, s * 0.84, s * 0.68], fill=col)
        d.rectangle([s * 0.34, s * 0.6, s * 0.66, s * 0.86], fill=col)
        d.ellipse([s * 0.28, s * 0.3, s * 0.44, s * 0.5], fill=(0, 0, 0, 0))
        d.ellipse([s * 0.56, s * 0.3, s * 0.72, s * 0.5], fill=(0, 0, 0, 0))
    elif name == "pin":
        d.ellipse([s * 0.16, s * 0.08, s * 0.84, s * 0.62], fill=col)
        d.polygon([(s * 0.28, s * 0.5), (s * 0.72, s * 0.5), (s / 2, s * 0.94)], fill=col)
        d.ellipse([s * 0.38, s * 0.22, s * 0.62, s * 0.46], fill=(0, 0, 0, 0))
    elif name == "close":
        d.line([s * 0.22, s * 0.22, s * 0.78, s * 0.78], fill=col, width=int(s * 0.11))
        d.line([s * 0.78, s * 0.22, s * 0.22, s * 0.78], fill=col, width=int(s * 0.11))
    elif name == "box":
        d.rounded_rectangle([s * 0.14, s * 0.28, s * 0.86, s * 0.86], radius=s * 0.08, outline=col, width=int(s * 0.07))
        d.line([s * 0.14, s * 0.44, s * 0.86, s * 0.44], fill=col, width=int(s * 0.07))
        d.rectangle([s * 0.4, s * 0.2, s * 0.6, s * 0.34], fill=col)
    elif name == "sword":
        d.line([s * 0.24, s * 0.78, s * 0.74, s * 0.18], fill=col, width=int(s * 0.09))
        d.line([s * 0.18, s * 0.58, s * 0.42, s * 0.82], fill=col, width=int(s * 0.10))
        d.line([s * 0.30, s * 0.90, s * 0.46, s * 0.74], fill=col, width=int(s * 0.08))
    return img
