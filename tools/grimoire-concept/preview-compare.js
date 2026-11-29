// Compara um recorte entre o print do jogo (attachment) e a prévia gerada
// (preview/layout-<modo>.png), na mesma escala e posição da arte.
// Uso: node tools/grimoire-concept/preview-compare.js <antes|depois> <regiao> [zoom]
// Regiões: tabs | titulo | nav | cabeca | texto | mesa
const fs = require("fs");
const path = require("path");
const I = require("../sheet-concept/img");
const { readPNG } = require("./png");

const OUT = path.join(__dirname, "preview");
const shotPath = process.env.SHOT || "C:\\Users\\Novo Usuario\\.dsh\\attachments\\v1\\objects\\af\\af2ce4d3280285ed62d01600da8e18abca9722f2fbe1467eba36f5cef5a21437";
const shot = readPNG(shotPath);
const mode = (process.argv[2] || "antes").toLowerCase();
const prev = mode === "ab" ? null : readPNG(path.join(OUT, "layout-" + mode + ".png"));
const Z = parseFloat(process.argv[4] || 3);

const S = Math.max(shot.w / 1376, shot.h / 768);
const OX = (shot.w - 1376 * S) / 2, OY = (shot.h - 768 * S) / 2;
const PREV_K = 1.5;

const REGIONS = {
  tabs: [165, 225, 200, 310],
  titulo: [330, 165, 370, 245],
  nav: [400, 555, 195, 60],
  cabeca: [700, 165, 400, 300],
  texto: [712, 415, 344, 170],
  mesa: [1030, 560, 340, 195],
};
const name = (process.argv[3] || "tabs").toLowerCase();
const R = REGIONS[name] || REGIONS.tabs;

function cropScale(img, x, y, w, h, scale) {
  const out = I.create(Math.round(w * scale), Math.round(h * scale));
  for (let j = 0; j < out.h; j++) for (let i = 0; i < out.w; i++) {
    const sx = Math.min(img.w - 1, Math.max(0, Math.round(x + i / scale)));
    const sy = Math.min(img.h - 1, Math.max(0, Math.round(y + j / scale)));
    const s = (sy * img.w + sx) * 4, d = (j * out.w + i) * 4;
    for (let k = 0; k < 4; k++) out.px[d + k] = img.px[s + k];
  }
  return out;
}

const a = mode === "ab"
  ? cropScale(readPNG(path.join(OUT, "layout-antes.png")), R[0] * PREV_K, R[1] * PREV_K, R[2] * PREV_K, R[3] * PREV_K, Z / PREV_K)
  : cropScale(shot, R[0] * S + OX, R[1] * S + OY, R[2] * S, R[3] * S, Z / S);
const src = mode === "ab" ? readPNG(path.join(OUT, "layout-depois.png")) : prev;
const b = cropScale(src, R[0] * PREV_K, R[1] * PREV_K, R[2] * PREV_K, R[3] * PREV_K, Z / PREV_K);
const out = I.create(Math.max(a.w, b.w), a.h + b.h + 6);
I.blit(out, a, 0, 0);
I.blit(out, b, 0, a.h + 6);
const tag = mode === "ab" ? name + "-ab" : name + "-" + mode;
I.writePNG(path.join(OUT, "cmp-" + tag + ".png"), out);
console.log("cmp-" + tag, out.w + "x" + out.h, mode === "ab" ? "| antes em cima, depois embaixo" : "| jogo em cima, prévia embaixo (" + mode + ")");
