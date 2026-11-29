// Monta a proposta do novo selo no contexto da página: pergaminho (GrimBG) +
// tinta nova + ícone real do feitiço (recortado do print do jogo) + brilho,
// ao lado do recorte equivalente do jogo atual. Uso:
//   node tools/grimoire-concept/preview-diagram.js
const path = require("path");
const I = require("../sheet-concept/img");
const { readPNG } = require("./png");

const OUT = path.join(__dirname, "preview");
const SHOT = process.env.SHOT || "C:\\Users\\Novo Usuario\\.dsh\\attachments\\v1\\objects\\af\\af2ce4d3280285ed62d01600da8e18abca9722f2fbe1467eba36f5cef5a21437";
const shot = readPNG(SHOT);
const bg = readPNG(path.join(OUT, "tex", "bg.png"));          // 2752x1536 = 2x arte
const ink = readPNG(path.join(OUT, "tex", "diagram-new.png"));
const glow = readPNG(path.join(OUT, "tex", "diaglow-new.png"));

// região em coordenadas da arte
const R = { x: 735, y: 212, w: 272, h: 238 };
const K = 2;                                   // escala do painel (px de arte -> px)
const W = R.w * K, H = R.h * K;

// print do jogo -> arte
const GS = Math.max(shot.w / 1376, shot.h / 768);
const GOX = (shot.w - 1376 * GS) / 2, GOY = (shot.h - 768 * GS) / 2;

function sample(img, x, y, ch) {
  const x0 = Math.max(0, Math.min(img.w - 1, Math.floor(x))), y0 = Math.max(0, Math.min(img.h - 1, Math.floor(y)));
  const x1 = Math.min(img.w - 1, x0 + 1), y1 = Math.min(img.h - 1, y0 + 1);
  const tx = x - x0, ty = y - y0;
  const p = (xx, yy) => img.px[(yy * img.w + xx) * 4 + ch];
  return (p(x0, y0) * (1 - tx) + p(x1, y0) * tx) * (1 - ty) + (p(x0, y1) * (1 - tx) + p(x1, y1) * tx) * ty;
}

// painel do jogo atual (recorte direto do print, na escala do painel)
const panelA = I.create(W, H);
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
  const ax = R.x + i / K, ay = R.y + j / K;
  const sx = ax * GS + GOX, sy = ay * GS + GOY;
  const o = (j * W + i) * 4;
  for (let k = 0; k < 4; k++) panelA.px[o + k] = sample(shot, sx, sy, k);
}

// painel proposto: pergaminho + tinta + ícone + brilho
const panelB = I.create(W, H);
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
  const o = (j * W + i) * 4;
  const sx = (R.x + i / K) * 2, sy = (R.y + j / K) * 2;      // bg é 2x
  for (let k = 0; k < 4; k++) panelB.px[o + k] = sample(bg, sx, sy, k);
}
// tinta: textura 4x arte dentro da caixa DIAG_BOX (755,230)
function overlayTex(panel, tex, boxX, boxY, artW) {
  const texScale = tex.w / artW;                              // 1024 / 226
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const ax = R.x + i / K - boxX, ay = R.y + j / K - boxY;
    if (ax < 0 || ay < 0) continue;
    const tx = ax * texScale, ty = ay * texScale;
    if (tx >= tex.w || ty >= tex.h) continue;
    const a = sample(tex, tx, ty, 3) / 255;
    if (a <= 0.004) continue;
    const o = (j * W + i) * 4;
    for (let k = 0; k < 3; k++) {
      const src = sample(tex, tx, ty, k);
      panel.px[o + k] = panel.px[o + k] * (1 - a) + src * a;
    }
  }
}
function addTex(panel, tex, boxX, boxY, artW) {
  const texScale = tex.w / artW;
  for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
    const ax = R.x + i / K - boxX, ay = R.y + j / K - boxY;
    if (ax < 0 || ay < 0) continue;
    const tx = ax * texScale, ty = ay * texScale;
    if (tx >= tex.w || ty >= tex.h) continue;
    const a = sample(tex, tx, ty, 3) / 255;
    if (a <= 0.004) continue;
    const o = (j * W + i) * 4;
    for (let k = 0; k < 3; k++) panel.px[o + k] = Math.min(255, panel.px[o + k] + sample(tex, tx, ty, k) * a);
  }
}
overlayTex(panelB, ink, 755, 230, 226);
overlayTex(panelB, glow, 755, 230, 226);      // o Lua desenha o brilho com BLEND, sob o ícone

// ícone real do feitiço, recortado do print (centro 868,328 na arte; raio 31)
const ICON = { x: 868, y: 328, r: 29 };
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
  const ax = R.x + i / K, ay = R.y + j / K;
  const d = Math.hypot(ax - ICON.x, ay - ICON.y);
  const cov = Math.max(0, Math.min(1, (ICON.r - d) * 4));     // borda suavizada
  if (cov <= 0) continue;
  const o = (j * W + i) * 4;
  for (let k = 0; k < 3; k++) {
    const src = sample(shot, ax * GS + GOX, ay * GS + GOY, k);
    panelB.px[o + k] = panelB.px[o + k] * (1 - cov) + src * cov;
  }
}

// lado a lado, com 8 px de respiro
const gap = 8;
const out = I.create(W * 2 + gap, H, 0, 0, 0, 255);
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
  const s = (j * W + i) * 4;
  let d = (j * out.w + i) * 4;
  for (let k = 0; k < 4; k++) out.px[d + k] = panelA.px[s + k];
  d = (j * out.w + i + W + gap) * 4;
  for (let k = 0; k < 4; k++) out.px[d + k] = panelB.px[s + k];
}
I.writePNG(path.join(OUT, "diagram-proposta.png"), out);
console.log("preview/diagram-proposta.png", out.w + "x" + out.h, "| esquerda = jogo atual, direita = proposta");

// recorte só da arte nova (sem o painel do jogo), em 2x, para aprovar o desenho
const solo = I.create(W, H);
for (let j = 0; j < H; j++) for (let i = 0; i < W; i++) {
  const s = (j * W + i) * 4, d = (j * W + i) * 4;
  for (let k = 0; k < 4; k++) solo.px[d + k] = panelB.px[s + k];
}
I.writePNG(path.join(OUT, "diagram-novo-inpage.png"), solo);
console.log("preview/diagram-novo-inpage.png (só a proposta)");
