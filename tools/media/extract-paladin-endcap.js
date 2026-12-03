"use strict";
const fs = require("fs");
const path = require("path");
const { makeImage, writeTGA, writePNG } = require("../map-extract/imagecodec.js");

const RAW_PATH = "C:/Users/Novo Usuario/.gemini/antigravity/brain/23a1d6dc-2f4a-400a-9111-d63a22b3b566/scratch/paladin_raw.bgra";
const OUT_TGA  = path.resolve(__dirname, "../../AzaathUI/Media/ActionBar/PaladinEndCap.tga");
const OUT_PNG  = "C:/Users/Novo Usuario/.gemini/antigravity/brain/23a1d6dc-2f4a-400a-9111-d63a22b3b566/scratch/PaladinEndCap_preview.png";

const W = 1024, H = 1024;
const raw = fs.readFileSync(RAW_PATH);

// Amostra cor média do fundo nos 4 cantos
let bgR = 0, bgG = 0, bgB = 0, bgN = 0;
for (let y = 0; y < 16; y++) {
  for (let x = 0; x < 16; x++) {
    for (const [cx, cy] of [[x, y], [W - 1 - x, y], [x, H - 1 - y], [W - 1 - x, H - 1 - y]]) {
      const i = (cy * W + cx) * 4;
      bgB += raw[i]; bgG += raw[i + 1]; bgR += raw[i + 2]; bgN++;
    }
  }
}
bgR /= bgN; bgG /= bgN; bgB /= bgN;

function colorDist(idx) {
  const b = raw[idx], g = raw[idx + 1], r = raw[idx + 2];
  return Math.hypot(r - bgR, g - bgG, b - bgB);
}

function isOuterBg(idx) {
  const b = raw[idx], g = raw[idx + 1], r = raw[idx + 2];
  const d = Math.hypot(r - bgR, g - bgG, b - bgB);
  const sat = Math.max(r, g, b) - Math.min(r, g, b);
  return d < 12 && sat < 6;
}

// Flood-fill BFS a partir das bordas externas (preserva sombras internas dentro do brasão/asa)
const visited = new Uint8Array(W * H);
const alpha = new Uint8Array(W * H);
alpha.fill(255);

const queue = new Int32Array(W * H);
let qh = 0, qt = 0;
function push(x, y) {
  const p = y * W + x;
  if (visited[p]) return;
  if (isOuterBg(p * 4)) {
    visited[p] = 1;
    alpha[p] = 0;
    queue[qt++] = p;
  }
}

for (let x = 0; x < W; x++) { push(x, 0); push(x, H - 1); }
for (let y = 0; y < H; y++) { push(0, y); push(W - 1, y); }

while (qh < qt) {
  const p = queue[qh++];
  const x = p % W, y = (p - x) / W;
  if (x > 0) push(x - 1, y);
  if (x < W - 1) push(x + 1, y);
  if (y > 0) push(x, y - 1);
  if (y < H - 1) push(x, y + 1);
}

// Suaviza 1px da borda em contato com o fundo removido (anti-aliasing limpo sem halo)
const next = new Uint8Array(alpha);
for (let y = 1; y < H - 1; y++) {
  for (let x = 1; x < W - 1; x++) {
    const p = y * W + x;
    if (alpha[p] === 0) continue;
    const hasBg = alpha[p - 1] === 0 || alpha[p + 1] === 0 || alpha[p - W] === 0 || alpha[p + W] === 0;
    if (hasBg) {
      const d = colorDist(p * 4);
      if (d < 22) {
        next[p] = Math.round(Math.max(0, Math.min(255, ((d - 10) / 12) * 255)));
      }
    }
  }
}
alpha.set(next);

// Bounding box (ignora pixels espúrios isolados de compressão JPEG nas bordas)
let minX = W, minY = H, maxX = -1, maxY = -1;
for (let y = 16; y < H - 16; y++) {
  for (let x = 16; x < W - 16; x++) {
    if (alpha[y * W + x] > 16) {
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
}
const cw = maxX - minX + 1, ch = maxY - minY + 1;
console.log("Crop box:", minX, minY, cw + "x" + ch);

// Redimensiona por média de área para 256x256 (alinhado na base direita, como o grifo esquerdo)
const OUT = 256;
const pad = 2;
const avail = OUT - pad * 2;
const scale = Math.min(avail / cw, avail / ch);
const dw = Math.round(cw * scale);
const dh = Math.round(ch * scale);
const ox = OUT - dw;      // encostado na borda direita
const oy = OUT - dh;      // encostado na base inferior

const out = makeImage(OUT, OUT);
for (let dy = 0; dy < dh; dy++) {
  const sy0 = minY + (dy / dh) * ch;
  const sy1 = minY + ((dy + 1) / dh) * ch;
  const iy0 = Math.floor(sy0), iy1 = Math.min(H - 1, Math.floor(sy1));
  for (let dx = 0; dx < dw; dx++) {
    const sx0 = minX + (dx / dw) * cw;
    const sx1 = minX + ((dx + 1) / dw) * cw;
    const ix0 = Math.floor(sx0), ix1 = Math.min(W - 1, Math.floor(sx1));
    let r = 0, g = 0, b = 0, a = 0, wSum = 0;
    for (let sy = iy0; sy <= iy1; sy++) {
      for (let sx = ix0; sx <= ix1; sx++) {
        const p = sy * W + sx;
        const pa = alpha[p] / 255;
        const idx = p * 4;
        r += raw[idx + 2] * pa;
        g += raw[idx + 1] * pa;
        b += raw[idx]     * pa;
        a += pa;
        wSum += 1;
      }
    }
    const oi = ((oy + dy) * OUT + (ox + dx)) * 4;
    const avgA = a / wSum;
    if (avgA > 0.002) {
      out.data[oi]     = Math.min(255, Math.round(r / a));
      out.data[oi + 1] = Math.min(255, Math.round(g / a));
      out.data[oi + 2] = Math.min(255, Math.round(b / a));
      out.data[oi + 3] = Math.min(255, Math.round(avgA * 255));
    }
  }
}

writeTGA(OUT_TGA, out);
writePNG(OUT_PNG, out);
console.log("Wrote", OUT_TGA, "and preview", OUT_PNG);
