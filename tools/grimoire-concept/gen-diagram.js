// Gera o selo arcano da página direita do Grimório (Media/Grimoire/GrimDiagram
// e GrimDiagramGlow) desenhado do zero, em 4x, para não ficar borrado.
//
// Geometria fixa (coordenadas da arte, 226x207): centro no ícone do feitiço
// (112,5 / 98) e anel externo 102x94 — o texto da descrição continua começando
// logo abaixo (DIAG_INK_H). A textura é 1024x1024 com o desenho no canto
// superior esquerdo (904x828); o Lua usa esse tamanho no SetTexCoord.
//
// Uso: node tools/grimoire-concept/gen-diagram.js [--tga]
//   sem --tga: só preview/tex/diagram-new.png e diaglow-new.png (proposta)
//   com --tga: grava também Media/Grimoire/GrimDiagram{,Glow}.tga
const fs = require("fs");
const path = require("path");
const I = require("../sheet-concept/img");

const S = 4;                       // px de textura por px de arte
const TW = 1024, TH = 1024;
const AR = { w: 226, h: 207 };
const CX = 112.5, CY = 98;         // centro do ícone (DIAG_ICON)
const RX = 102, RY = 94;           // anel externo
const INK = [41, 28, 20];
const CYAN = [0.60, 0.93, 1.0];

// PRNG determinístico (desenho sempre igual)
let seed = 20261127;
function rnd() { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }
const TAU = Math.PI * 2;

const mask = new Float32Array(TW * TH);   // alfa da tinta
function put(x, y, a) {
  if (x < 0 || y < 0 || x >= TW || y >= TH) return;
  const i = y * TW + x;
  if (a > mask[i]) mask[i] = a;
}
const clamp01 = (v) => v < 0 ? 0 : v > 1 ? 1 : v;

// cobertura de um traço de largura w (px de textura) a distância d do eixo
function stroke(d, w, a) { return clamp01(0.5 + w / 2 - Math.abs(d)) * a; }

// anel elíptico com tremor de mão (tudo em px de textura)
function ring(cx, cy, rx, ry, w, a, wob) {
  const x0 = Math.max(0, Math.floor(cx - rx - 2)), x1 = Math.min(TW - 1, Math.ceil(cx + rx + 2));
  const y0 = Math.max(0, Math.floor(cy - ry - 2)), y1 = Math.min(TH - 1, Math.ceil(cy + ry + 2));
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const dx = x + 0.5 - cx, dy = y + 0.5 - cy;
    const q = Math.hypot(dx / rx, dy / ry);
    let d = (q - 1) * Math.min(rx, ry);
    if (wob) {
      const th = Math.atan2(dy / ry, dx / rx);
      d += (Math.sin(th * 5 + 1.7) * 0.35 + Math.sin(th * 11 + 0.4) * 0.22) * wob;
    }
    put(x, y, stroke(d, w, a));
  }
}

// arco (a0..a1 em radianos, no sentido trigonométrico; y da arte é para baixo)
function arc(cx, cy, rx, ry, a0, a1, w, a) {
  const steps = Math.max(6, Math.ceil(((a1 - a0) * Math.max(rx, ry)) / 1.5));
  for (let k = 0; k <= steps; k++) {
    const t = a0 + (a1 - a0) * (k / steps);
    const x = cx + Math.cos(t) * rx, y = cy + Math.sin(t) * ry;
    dotT(x, y, w / 2, a);
  }
}
function dotT(cx, cy, r, a) {
  const x0 = Math.max(0, Math.floor(cx - r - 2)), x1 = Math.min(TW - 1, Math.ceil(cx + r + 2));
  const y0 = Math.max(0, Math.floor(cy - r - 2)), y1 = Math.min(TH - 1, Math.ceil(cy + r + 2));
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const d = Math.hypot(x + 0.5 - cx, y + 0.5 - cy);
    put(x, y, stroke(d - r, 1, a));
  }
}
function seg(x1, y1, x2, y2, w, a) {
  const dx = x2 - x1, dy = y2 - y1, len2 = dx * dx + dy * dy || 1;
  const x0 = Math.max(0, Math.floor(Math.min(x1, x2) - w)), xN = Math.min(TW - 1, Math.ceil(Math.max(x1, x2) + w));
  const y0 = Math.max(0, Math.floor(Math.min(y1, y2) - w)), yN = Math.min(TH - 1, Math.ceil(Math.max(y1, y2) + w));
  for (let y = y0; y <= yN; y++) for (let x = x0; x <= xN; x++) {
    const px = x + 0.5 - x1, py = y + 0.5 - y1;
    const t = clamp01((px * dx + py * dy) / len2);
    const d = Math.hypot(px - dx * t, py - dy * t);
    put(x, y, stroke(d, w, a));
  }
}

// traço levemente curvado (arco de mão), bow = flecha em px
function curve(x1, y1, x2, y2, bow, w, a) {
  const mx = (x1 + x2) / 2, my = (y1 + y2) / 2;
  const dx = x2 - x1, dy = y2 - y1, len = Math.hypot(dx, dy) || 1;
  const px = -dy / len * bow, py = dx / len * bow;
  const qx = mx + px, qy = my + py;
  let lx = x1, ly = y1;
  for (let i = 1; i <= 18; i++) {
    const t = i / 18, u = 1 - t;
    const x = u * u * x1 + 2 * u * t * qx + t * t * x2;
    const y = u * u * y1 + 2 * u * t * qy + t * t * y2;
    seg(lx, ly, x, y, w, a);
    lx = x; ly = y;
  }
}

// ---- desenho ----------------------------------------------------------------
const cx = CX * S, cy = CY * S, rx = RX * S, ry = RY * S;

// 1) anel externo duplo, escala de astrolábio e faixa de "escrita"
ring(cx, cy, rx, ry, 1.7 * S, 0.9, 1.2);
ring(cx, cy, rx * 0.965, ry * 0.965, 0.85 * S, 0.42, 1);
ring(cx, cy, rx * 0.90, ry * 0.90, 1.0 * S, 0.55, 1);
{
  const ticks = 60;                                   // graduação entre os aros
  for (let i = 0; i < ticks; i++) {
    const t = (i / ticks) * TAU;
    const long = i % 5 === 0;
    const r0 = 0.965, r1 = 0.965 + (long ? 0.03 : 0.016);
    seg(cx + Math.cos(t) * rx * r0, cy + Math.sin(t) * ry * r0,
        cx + Math.cos(t) * rx * r1, cy + Math.sin(t) * ry * r1, 0.7 * S, long ? 0.48 : 0.3);
  }
  const n = 70;                                       // "manuscrito" na faixa
  for (let i = 0; i < n; i++) {
    const t = (i / n) * TAU + (rnd() - 0.5) * 0.03;
    const rr = 0.928 + (rnd() - 0.5) * 0.022;
    const x = cx + Math.cos(t) * rx * rr, y = cy + Math.sin(t) * ry * rr;
    const tang = Math.atan2(Math.cos(t) * ry, -Math.sin(t) * rx);   // tangente da elipse
    const strokes = 2 + (rnd() < 0.5 ? 1 : 0);
    for (let k = 0; k < strokes; k++) {
      const off = (k - (strokes - 1) / 2) * 0.95 * S;
      const len = (1.1 + rnd() * 2.0) * S, w = 0.8 * S, a = 0.3 + rnd() * 0.36;
      const ox = Math.cos(t) * off, oy = Math.sin(t) * off;
      const nx = Math.cos(tang) * len / 2, ny = Math.sin(tang) * len / 2;
      const bow = (rnd() - 0.5) * 0.5 * S;
      curve(x - nx + ox, y - ny + oy, x + nx + ox, y + ny + oy, bow, w, a);
    }
    if (rnd() < 0.35) dotT(x + Math.cos(t) * 1.5 * S, y + Math.sin(t) * 1.5 * S, 0.55 * S, 0.5);
  }
}

// 2) seis nós (signos) e a estrela de seis pontas
const NODES = [];
for (let i = 0; i < 6; i++) {
  const t = -Math.PI / 2 + (i / 6) * TAU;            // começa no topo
  NODES.push([cx + Math.cos(t) * rx * 0.76, cy + Math.sin(t) * ry * 0.76]);
}
ring(cx, cy, rx * 0.76, ry * 0.76, 0.85 * S, 0.45, 1);  // círculo que passa nos nós
for (let i = 0; i < 3; i++) {                            // hexagrama (dois triângulos)
  const a = NODES[i], b = NODES[(i + 2) % 6], c = NODES[(i + 4) % 6];
  curve(a[0], a[1], b[0], b[1], (i - 1) * 1.6 * S, 1.25 * S, 0.78);
  curve(b[0], b[1], c[0], c[1], (i - 1) * 1.6 * S, 1.25 * S, 0.78);
  curve(c[0], c[1], a[0], a[1], (i - 1) * 1.6 * S, 1.25 * S, 0.78);
}
// glifos: traços abstratos, um por nó (variedade determinística)
const GLYPH = [
  [[-0.45, -0.55, 0, 0.55], [0, 0.55, 0.45, -0.2], [0.1, 0.15, 0.45, -0.2]],
  [[-0.4, 0.45, 0, -0.5], [0, -0.5, 0.4, 0.45], [-0.3, 0.1, 0.3, 0.1]],
  [[0, -0.55, 0, 0.5], [-0.4, 0.1, 0.4, 0.1], [-0.4, -0.25, 0.4, -0.25]],
  [[-0.4, -0.45, 0.35, 0.5], [0.4, -0.45, -0.35, 0.5]],
  [[-0.35, -0.5, 0.35, 0.5], [-0.35, 0.5, 0.35, -0.5], [-0.15, 0, 0.15, 0]],
  [[-0.42, 0.35, -0.42, -0.4], [-0.42, -0.4, 0.1, -0.4], [0.1, -0.4, 0.42, 0.1], [0.42, 0.1, 0.42, 0.5]],
];
NODES.forEach(([nx, ny], i) => {
  const nr = 12 * S;
  ring(nx, ny, nr, nr * 0.94, 1.3 * S, 0.88, 0.8);
  ring(nx, ny, nr * 0.78, nr * 0.73, 0.6 * S, 0.4, 0);
  const g = GLYPH[i % GLYPH.length];
  for (const [x1, y1, x2, y2] of g) {
    seg(nx + x1 * nr * 0.62, ny + y1 * nr * 0.62, nx + x2 * nr * 0.62, ny + y2 * nr * 0.62, 1.0 * S, 0.82);
  }
  dotT(nx, ny, 0.8 * S, 0.5);
});

// 3) selo interno em volta do ícone: aros, ponteiros e losangos
ring(cx, cy, 46 * S, 42 * S, 1.35 * S, 0.85, 1);
ring(cx, cy, 39 * S, 35.5 * S, 0.75 * S, 0.5, 1);
{
  const n = 24;
  for (let i = 0; i < n; i++) {
    const t = (i / n) * TAU;
    const long = i % 2 === 0;
    const r0 = 39.5, r1 = 39.5 + (long ? 6 : 3.2);
    seg(cx + Math.cos(t) * r0 * S, cy + Math.sin(t) * r0 * 0.905 * S,
        cx + Math.cos(t) * r1 * S, cy + Math.sin(t) * r1 * 0.905 * S, 0.9 * S, long ? 0.56 : 0.36);
  }
  for (let i = 0; i < 4; i++) {   // losangos nos pontos cardeais
    const t = (i / 4) * TAU, dx = Math.cos(t) * 46 * S, dy = Math.sin(t) * 42 * S;
    const lx = 3.1 * S;
    seg(cx + dx, cy + dy - lx, cx + dx + lx, cy + dy, 1.0 * S, 0.7);
    seg(cx + dx + lx, cy + dy, cx + dx, cy + dy + lx, 1.0 * S, 0.7);
    seg(cx + dx, cy + dy + lx, cx + dx - lx, cy + dy, 1.0 * S, 0.7);
    seg(cx + dx - lx, cy + dy, cx + dx, cy + dy - lx, 1.0 * S, 0.7);
  }
}

// 4) leve sangramento da tinta (borrão de 1 px de textura)
function bleed(src, k) {
  const out = new Float32Array(src.length);
  for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) {
    let acc = src[y * TW + x] * (1 - k), cnt = 1 - k;
    for (const [ox, oy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = x + ox, ny = y + oy;
      if (nx < 0 || ny < 0 || nx >= TW || ny >= TH) continue;
      acc += src[ny * TW + nx] * 0.25; cnt += 0.25;
    }
    out[y * TW + x] = Math.min(1, acc / cnt * 1.15);
  }
  return out;
}
const inkMask = bleed(mask, 0.72);
// tinta desigual (variação suave de opacidade) e um pouco mais encorpada
for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) {
  const i = y * TW + x;
  if (inkMask[i] <= 0) continue;
  const n = 0.5 + 0.5 * Math.sin(x * 0.031 + y * 0.047 + Math.sin(x * 0.007 + y * 0.013) * 2.5);
  inkMask[i] = Math.min(1, inkMask[i] * 1.08 * (0.93 + 0.07 * n));
}

function outImage(m, rgb) {
  const img = I.create(TW, TH, rgb[0], rgb[1], rgb[2], 0);
  for (let i = 0; i < TW * TH; i++) img.px[i * 4 + 3] = Math.round(m[i] * 255);
  return img;
}
const inkImg = outImage(inkMask, INK);

// ---- glow (luz para o blend ADD) --------------------------------------------
const glow = new Float32Array(TW * TH);
function addMask(src, k) { for (let i = 0; i < src.length; i++) glow[i] = Math.min(1, glow[i] + src[i] * k); }

// halo do ícone: aro aceso + queda suave
for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) {
  const dx = (x + 0.5 - cx) / S, dy = (y + 0.5 - cy) / S;
  const r = Math.hypot(dx, dy);
  const core = Math.exp(-Math.pow((r - 33) / 2.6, 2)) * 0.85;     // aro aceso
  const halo = Math.exp(-Math.pow((r - 33) / 12, 2)) * 0.34;     // bruma
  const outer = r > 40 ? Math.exp(-Math.pow((r - 58) / 22, 2)) * 0.10 : 0;
  glow[y * TW + x] = Math.min(1, core + halo + outer);
}
// a estrela, os nós e os aros reacendem em ciano (máscaras à parte)
const glowParts = new Float32Array(TW * TH);
function part(x, y, a) { const i = y * TW + x; if (a > glowParts[i]) glowParts[i] = a; }
// replica contornos com cobertura cheia para o brilho
function ringG(cx2, cy2, rx2, ry2, w, a) {
  const x0 = Math.max(0, Math.floor(cx2 - rx2 - 2)), x1 = Math.min(TW - 1, Math.ceil(cx2 + rx2 + 2));
  const y0 = Math.max(0, Math.floor(cy2 - ry2 - 2)), y1 = Math.min(TH - 1, Math.ceil(cy2 + ry2 + 2));
  for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
    const dx = x + 0.5 - cx2, dy = y + 0.5 - cy2;
    const d = (Math.hypot(dx / rx2, dy / ry2) - 1) * Math.min(rx2, ry2);
    part(x, y, stroke(d, w, a));
  }
}
function segG(x1, y1, x2, y2, w, a) {
  const dx = x2 - x1, dy = y2 - y1, len2 = dx * dx + dy * dy || 1;
  const x0 = Math.max(0, Math.floor(Math.min(x1, x2) - w)), xN = Math.min(TW - 1, Math.ceil(Math.max(x1, x2) + w));
  const y0 = Math.max(0, Math.floor(Math.min(y1, y2) - w)), yN = Math.min(TH - 1, Math.ceil(Math.max(y1, y2) + w));
  for (let y = y0; y <= yN; y++) for (let x = x0; x <= xN; x++) {
    const px = x + 0.5 - x1, py = y + 0.5 - y1;
    const t = clamp01((px * dx + py * dy) / len2);
    const d = Math.hypot(px - dx * t, py - dy * t);
    part(x, y, stroke(d, w, a));
  }
}
ringG(cx, cy, rx, ry, 1.6 * S, 0.24);
ringG(cx, cy, rx * 0.76, ry * 0.76, 1.4 * S, 0.22);
ringG(cx, cy, 46 * S, 42 * S, 1.6 * S, 0.40);
for (let i = 0; i < 3; i++) {
  const a = NODES[i], b = NODES[(i + 2) % 6], c = NODES[(i + 4) % 6];
  segG(a[0], a[1], b[0], b[1], 1.7 * S, 0.42);
  segG(b[0], b[1], c[0], c[1], 1.7 * S, 0.42);
  segG(c[0], c[1], a[0], a[1], 1.7 * S, 0.42);
}
NODES.forEach(([nx, ny]) => {
  for (let y = 0; y < TH; y++) for (let x = 0; x < TW; x++) {
    const d = Math.hypot(x + 0.5 - nx, y + 0.5 - ny) / S;
    const g = Math.exp(-Math.pow((d - 5) / 4.5, 2)) * 0.42;
    if (g > 0) { const i = y * TW + x; if (g > glowParts[i]) glowParts[i] = g; }
  }
});
addMask(glowParts, 0.9);
// luz: centro branco-quente, bordas em ciano (funciona com o blend normal do Lua)
const glowImg = I.create(TW, TH, 0, 0, 0, 0);
for (let i = 0; i < TW * TH; i++) {
  const a = glow[i];
  if (a <= 0.003) continue;
  const hot = clamp01((a - 0.45) / 0.5);
  glowImg.px[i * 4] = Math.round((CYAN[0] + (1 - CYAN[0]) * hot) * 255);
  glowImg.px[i * 4 + 1] = Math.round((CYAN[1] + (1 - CYAN[1]) * hot) * 255);
  glowImg.px[i * 4 + 2] = Math.round((CYAN[2] + (1 - CYAN[2]) * hot) * 255);
  glowImg.px[i * 4 + 3] = Math.round(a * 255);
}

fs.mkdirSync(path.join(__dirname, "preview", "tex"), { recursive: true });
const outDir = path.join(__dirname, "preview", "tex");
I.writePNG(path.join(outDir, "diagram-new.png"), inkImg);
I.writePNG(path.join(outDir, "diaglow-new.png"), glowImg);
console.log("PNG:", path.join("preview", "tex", "diagram-new.png"), "e diaglow-new.png (1024x1024, desenho no canto 904x828)");

if (process.argv.includes("--tga")) {
  const media = path.join(__dirname, "..", "..", "AzaathUI", "Media", "Grimoire");
  I.writeTGA(path.join(media, "GrimDiagram.tga"), inkImg);
  I.writeTGA(path.join(media, "GrimDiagramGlow.tga"), glowImg);
  console.log("TGA gravados em", media);
}
