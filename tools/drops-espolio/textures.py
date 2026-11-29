# Exporta as texturas da aba Espólio (2x) para AzaathUI/Media/Drops.
import os, math, shutil
import numpy as np
from PIL import Image, ImageDraw
import ui
from ui import blank, rr, vgrad, hgrad, glow, glyph, ring, F, C, rgba, tga as _tga_unused

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "out")
DEST = os.path.join(ROOT, "..", "..", "AzaathUI", "Media", "Drops")
os.makedirs(DEST, exist_ok=True)
SS = 2
NF = F("NotoSans-Medium.ttf")
CZ = F("Cinzel-Regular.ttf")

def sx(v): return int(round(v * SS))

def pow2(v):
    p = 1
    while p < v:
        p *= 2
    return p

def to_pow2_canvas(img, cw, ch):
    out = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    out.alpha_composite(img, (0, 0))
    return out

def save_tga(img, name, cw=None, ch=None):
    cw = cw or pow2(img.width)
    ch = ch or pow2(img.height)
    img = to_pow2_canvas(img, cw, ch)
    print("  uv %-16s %.4f %.4f" % (name, cw, ch))
    im = img.convert("RGBA")
    a = np.asarray(im)[::-1]
    b = np.dstack([a[..., 2], a[..., 1], a[..., 0], a[..., 3]]).astype(np.uint8)
    h, w = b.shape[:2]
    hdr = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, w & 255, w >> 8, h & 255, h >> 8, 32, 8])
    with open(os.path.join(DEST, name + ".tga"), "wb") as f:
        f.write(hdr); f.write(b.tobytes())
    im.save(os.path.join(OUT, name + ".png"))
    print("%-18s %dx%d" % (name, w, h))

# 1. busca (470x44)
save_tga(ui.draw_search(sx(470), sx(44)), "DropSearch")
# 2. pílulas com folga de sombra/halo (448x136 -> 512x256; fatia tripla: cap=72, mid=8)
def slice3(img, cap, mid, h):
    w = img.width
    out = blank(w, h)
    out.alpha_composite(img.crop((0, 0, cap, h)), (0, 0))
    out.alpha_composite(img.crop((w - cap, 0, w, h)), (w - cap, 0))
    m = img.crop((w // 2 - mid // 2, 0, w // 2 + mid // 2, h))
    out.alpha_composite(m.resize((w - 2 * cap, h), Image.LANCZOS), (cap, 0))
    return out
PILL_PAD = sx(12)
save_tga(slice3(ui.draw_pill(sx(200), sx(44), False, pad=PILL_PAD), sx(36), sx(8), sx(44) + 2 * PILL_PAD), "DropPill", 512, 256)
save_tga(slice3(ui.draw_pill(sx(200), sx(44), True, pad=PILL_PAD), sx(36), sx(8), sx(44) + 2 * PILL_PAD), "DropPillOn", 512, 256)
save_tga(slice3(ui.draw_pill_hover(sx(200), sx(44), pad=PILL_PAD), sx(36), sx(8), sx(44) + 2 * PILL_PAD), "DropPillHover", 512, 256)
# 3. painel 9-fatias (372x834 -> cantos 8)
save_tga(ui.draw_panel(sx(64), sx(64), sx(6)), "DropPanel")
# 4. linhas da árvore (284x28 -> 568x56; selecionada com pad=8 -> 584x72 em 1024x128)
save_tga(ui.draw_row(sx(284), sx(28), False), "DropRow")
save_tga(ui.draw_row(sx(284), sx(28), True, pad=sx(4)), "DropRowSel", 1024, 128)
save_tga(ui.draw_row_hover(sx(284), sx(28)), "DropRowHover")
# 5. cards em proporção real 338x180 + folga 18px (748x432 -> 1024x512)
CARD_PAD = sx(18)
save_tga(ui.draw_card(sx(338), sx(180), False, pad=CARD_PAD), "DropCard", 1024, 512)
save_tga(ui.draw_card_on(sx(338), sx(180), pad=CARD_PAD), "DropCardOn", 1024, 512)
save_tga(ui.draw_card_hover(sx(338), sx(180), pad=CARD_PAD), "DropCardHover", 1024, 512)
save_tga(ui.draw_card_aura(sx(338), sx(180), pad=CARD_PAD), "DropCardAura", 1024, 512)
save_tga(ui.draw_card_rarity(sx(338), sx(180), pad=CARD_PAD), "DropCardRarity", 1024, 512)
# 6. cabeçalho do card de detalhes (402x86)
save_tga(ui.draw_head(sx(402), sx(86), sx(8)), "DropHead")
# 7. corpo do card de detalhes (402x634)
body = blank(sx(402), sx(634))
rr(body, (0, 0, sx(402), sx(634)), sx(8),
   fill=vgrad(sx(402), sx(634), [(0, (10, 20, 33, 252)), (1, (6, 13, 22, 252))]),
   border=rgba((120, 150, 180, 105)), bw=sx(1.1))
rr(body, (0, 0, sx(402), sx(9)), sx(8), fill=(10, 20, 33, 252))
save_tga(body, "DropBody")
# 8. caixas (9-fatias, raio 7)
save_tga(ui.draw_box(sx(96), sx(96), sx(7)), "DropBox")
# 9. slot de ícone (64x64) + moldura interna do ícone + aro de raridade
save_tga(ui.draw_slot(sx(64), sx(64), sx(8)), "DropSlot")
save_tga(ui.draw_slot_frame(sx(58), sx(58), sx(6)), "DropSlotFrame")
save_tga(ui.draw_slot_rim(sx(62), sx(62), sx(8)), "DropSlotRim")
# 10. faixa dourada "Itens salvos" (288x38 + pad 8 -> 608x108 em 1024x128)
save_tga(ui.draw_saved_btn(sx(288), sx(38), on=False, pad=sx(8)), "DropSaved", 1024, 128)
save_tga(ui.draw_saved_btn(sx(288), sx(38), on=True, pad=sx(8)), "DropSavedOn", 1024, 128)
# 10b. botão de ação principal "PROVADOR 3D" (374x38 + pad 10 -> 788x116 em 1024x128)
save_tga(ui.draw_action_btn(sx(374), sx(38), on=False, pad=sx(10)), "DropActionBtn", 1024, 128)
save_tga(ui.draw_action_btn(sx(374), sx(38), on=True, pad=sx(10)), "DropActionBtnOn", 1024, 128)
# 11. fundo da página (1024x1024, esticado)
W, H = 1024, 1024
bgi = vgrad(W, H, [(0, (12, 26, 44, 255)), (0.55, (8, 20, 34, 255)), (1, (5, 14, 26, 255))])
glow(bgi, (-80, -260, 760, 460), (46, 128, 170), 120, 60)
glow(bgi, (600, 100, 1220, 920), (62, 96, 180), 150, 30)
save_tga(bgi, "DropBG")
# 12. anéis de progresso (8x8 de 128) — 0..100% em passos de 4%
RING = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
for i in range(26):
    cell = blank(128, 128)
    ring(cell, [6, 6, 121, 121], i / 25.0, track=(120, 160, 190, 60), w=8)
    RING.alpha_composite(cell, ((i % 8) * 128, (i // 8) * 128))
save_tga(RING, "DropRings")
# 13. ícones (8x8 de 128)
ICONS = ["search", "globe", "chevron", "star", "diamond", "shield", "box", "coin",
         "skull", "pin", "close", "sword"]
ATLAS = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
for i, name in enumerate(ICONS):
    ATLAS.alpha_composite(glyph(name, 128, (255, 255, 255, 255)), ((i % 8) * 128, (i // 8) * 128))
# moedas coloridas
for i, col in enumerate([(255, 209, 100, 255), (205, 213, 222, 255), (205, 128, 74, 255)]):
    ATLAS.alpha_composite(glyph("coin", 128, col), (((12 + i) % 8) * 128, ((12 + i) // 8) * 128))
save_tga(ATLAS, "DropIcons")
# 14. coroa e corpo da moldura
shutil.copyfile(os.path.join(OUT, "EspolioCrown.png"), os.path.join(OUT, "DropCrown.png"))
shutil.copyfile(os.path.join(OUT, "EspolioBody.png"), os.path.join(OUT, "DropFrameBody.png"))
for name in ("DropCrown", "DropFrameBody"):
    img = Image.open(os.path.join(OUT, name + ".png")).convert("RGBA")
    a = np.asarray(img)[::-1]
    b = np.dstack([a[..., 2], a[..., 1], a[..., 0], a[..., 3]]).astype(np.uint8)
    h, w = b.shape[:2]
    hdr = bytes([0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, w & 255, w >> 8, h & 255, h >> 8, 32, 8])
    with open(os.path.join(DEST, name + ".tga"), "wb") as f:
        f.write(hdr); f.write(b.tobytes())
    print("%-18s %dx%d" % (name, w, h))
print("destino:", os.path.abspath(DEST))
