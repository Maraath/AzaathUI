// Linha do horizonte do Fio: 512x8, núcleo fino + halo curto, pontas com fade
// de ~2,5% (na largura real de ~1790 px vira ~45 px). Branca para tint dourado.
// Uso: node tools/sheet-nav-concept/gen-fio.js
const fs = require("fs");
const path = require("path");
const I = require("../sheet-concept/img");

const OUT = path.join(__dirname, "..", "..", "AzaathUI", "Media", "Sheet");
const PREV = path.join(__dirname, "preview");
fs.mkdirSync(PREV, { recursive: true });

const W = 512, H = 8;
const smooth = (t) => { t = Math.max(0, Math.min(1, t)); return t * t * (3 - 2 * t); };
const im = I.create(W, H, 0, 0, 0, 0);
for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
  const t = (x + 0.5) / W;
  const fade = smooth(t / 0.025) * smooth((1 - t) / 0.025);
  const core = Math.exp(-Math.pow((y + 0.5 - H / 2) / 0.62, 2));
  const glow = Math.exp(-Math.pow((y + 0.5 - H / 2) / 1.8, 2)) * 0.30;
  const a = Math.min(1, fade * (core + glow));
  const o = (y * W + x) * 4;
  im.px[o] = 255; im.px[o + 1] = 255; im.px[o + 2] = 255; im.px[o + 3] = a * 255;
}
I.writeTGA(path.join(OUT, "FioLine.tga"), im);

// preview em 3x, tint dourado, fundo escuro
const out = I.create(W * 3, 60, 6, 9, 13, 255);
for (let y = 0; y < H * 3; y++) for (let x = 0; x < W * 3; x++) {
  const sx = Math.floor(x / 3), sy = Math.floor(y / 3);
  const s = (sy * W + sx) * 4, d = ((y + 18) * out.w + x) * 4;
  const a = im.px[s + 3] / 255;
  if (a <= 0) continue;
  for (let k = 0; k < 3; k++) {
    const tint = [0.82, 0.70, 0.48][k];
    out.px[d + k] = Math.min(255, out.px[d + k] + 255 * tint * a);
  }
}
I.writePNG(path.join(PREV, "fio-line.png"), out);
console.log("ok: FioLine.tga + preview/fio-line.png");
