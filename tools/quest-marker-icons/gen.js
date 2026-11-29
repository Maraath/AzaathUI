// Ícones de mob de missão nas placas (matar x drop), 64x64, mostrados a ~16 px.
// Ideia A "Selo dourado": glifo dourado com contorno escuro (espadas cruzadas / bolsa amarrada)
// Ideia B "Losango Zerker": losango âmbar como o do nível, glifo dentro (caveira / baú)
// Uso: node tools/quest-marker-icons/gen.js [A|B]
//   sem argumento: só gera a prévia (preview.png nesta pasta)
//   com A ou B:    grava quest-kill-s.png / quest-loot-s.png em AzaathUI/Media/Nameplates
"use strict";
const path = require("path");
const { makeImage, writePNG } = require("../map-extract/imagecodec.js");

const N = 64, SS = 4;
const OUT = path.join(__dirname, "../../AzaathUI/Media/Nameplates");

// --- SDF (negativo = dentro) ---
const len = (x, y) => Math.hypot(x, y);
const circle = (cx, cy, r) => (x, y) => len(x - cx, y - cy) - r;
const seg = (ax, ay, bx, by, w) => (x, y) => {
  const px = x - ax, py = y - ay, dx = bx - ax, dy = by - ay;
  const t = Math.max(0, Math.min(1, (px * dx + py * dy) / (dx * dx + dy * dy)));
  return len(px - dx * t, py - dy * t) - w;
};
const box = (cx, cy, hw, hh, r = 0) => (x, y) => {
  const qx = Math.abs(x - cx) - hw + r, qy = Math.abs(y - cy) - hh + r;
  return len(Math.max(qx, 0), Math.max(qy, 0)) + Math.min(Math.max(qx, qy), 0) - r;
};
const diamond = (cx, cy, r) => (x, y) => (Math.abs(x - cx) + Math.abs(y - cy) - r) / Math.SQRT2;
const tri = (cx, cy, hw, h) => (x, y) => { // triângulo apontando para baixo, topo em cy
  const k = hw / h; const yy = y - cy;
  return Math.max(-yy, yy - h, (Math.abs(x - cx) - hw + k * yy) / Math.hypot(1, k));
};
const U = (...f) => (x, y) => Math.min(...f.map((g) => g(x, y)));
const S = (a, ...b) => (x, y) => Math.max(a(x, y), ...b.map((g) => -g(x, y)));

// --- paleta (dourado das placas Zerker) ---
const GOLD_T = [255, 226, 140], GOLD_B = [214, 128, 26], INK = [26, 12, 4];
const AMBER_T = [250, 196, 82], AMBER_B = [176, 92, 14], DARK_T = [52, 28, 10], DARK_B = [20, 10, 4];
const RED_T = [255, 120, 80], RED_B = [170, 30, 16];
const mix = (a, b, t) => a.map((v, i) => v + (b[i] - v) * t);

// camadas: [{ sdf, top, bot }] da de baixo para a de cima; contorno escuro em volta da união
function render(layers, outline = 2.6, glow = 0) {
  const img = makeImage(N, N);
  const all = U(...layers.map((l) => l.sdf));
  for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
    let acc = [0, 0, 0, 0];
    for (let sy = 0; sy < SS; sy++) for (let sx = 0; sx < SS; sx++) {
      const px = x + (sx + 0.5) / SS, py = y + (sy + 0.5) / SS;
      let c = null, a = 0;
      const d = all(px, py);
      if (d < outline) { c = INK; a = 1; }
      else if (glow && d < outline + glow) { c = INK; a = 0.35 * (1 - (d - outline) / glow); }
      for (const l of layers) {
        if (l.sdf(px, py) < 0) {
          const t = py / N;
          c = mix(l.top, l.bot, t);
          // brilho de borda interna (bisel) só no alto
          const e = -l.sdf(px, py);
          if (l.bevel && e < 1.6 && py < 34) c = mix(c, [255, 248, 220], 0.45);
          a = 1;
        }
      }
      if (c) { acc[0] += c[0] * a; acc[1] += c[1] * a; acc[2] += c[2] * a; acc[3] += a; }
    }
    const i = (y * N + x) * 4, n = SS * SS;
    if (acc[3] > 0) { img.data[i] = acc[0] / acc[3]; img.data[i + 1] = acc[1] / acc[3]; img.data[i + 2] = acc[2] / acc[3]; }
    img.data[i + 3] = Math.round(255 * acc[3] / n);
  }
  return img;
}

// ===== Ideia A: Selo dourado =====
function swordsA() {
  const blade = (s) => { // s = 1 lâmina "\", s = -1 lâmina "/"
    const X = (v) => 32 + (v - 32) * s;
    return U(
      seg(X(14), 12, X(46), 44, 3.6),            // lâmina
      seg(X(14), 12, X(11), 9, 1.2),             // ponta
      seg(X(40), 50, X(52), 38, 2.6),            // guarda
      seg(X(46), 44, X(53), 51, 2.4),            // cabo
      circle(X(55), 53, 3.6)                     // pomo
    );
  };
  return render([{ sdf: U(blade(1), blade(-1)), top: GOLD_T, bot: GOLD_B, bevel: true }]);
}
function pouchA() {
  const bag = U(circle(32, 41, 17), box(32, 25, 7, 5), circle(25, 17, 5.5), circle(39, 17, 5.5), circle(32, 15, 5));
  const tie = box(32, 25, 10, 2.4, 1.2);
  const body = S(bag, box(32, 25, 11, 3.2));
  const coin = circle(32, 43, 6.5), coinIn = circle(32, 43, 3.8);
  return render([
    { sdf: body, top: GOLD_T, bot: GOLD_B, bevel: true },
    { sdf: tie, top: RED_T, bot: RED_B },
    { sdf: S(coin, coinIn), top: [120, 60, 12], bot: [90, 40, 8] },
  ]);
}

// ===== Ideia B: Losango Zerker =====
const frameB = () => [
  { sdf: diamond(32, 32, 30), top: AMBER_T, bot: AMBER_B, bevel: true },
  { sdf: diamond(32, 32, 24.5), top: DARK_T, bot: DARK_B },
];
function skullB() {
  const head = U(circle(32, 28, 11), box(32, 38, 6.5, 4, 1.5));
  const holes = U(circle(27.5, 29, 3.4), circle(36.5, 29, 3.4), tri(32, 33.5, 2, 3.5),
    box(29.5, 41.5, 0.7, 2.2), box(34.5, 41.5, 0.7, 2.2));
  return render([...frameB(), { sdf: S(head, holes), top: [255, 236, 190], bot: GOLD_B }], 1.6);
}
function chestB() {
  const lid = box(32, 26, 12, 5, 3), base = box(32, 38, 12, 6.5, 1);
  const body = S(U(lid, base), box(32, 31.5, 13, 0.9));
  const lock = box(32, 32, 2.6, 3.2, 0.8);
  return render([...frameB(), { sdf: body, top: [255, 236, 190], bot: GOLD_B }, { sdf: lock, top: RED_T, bot: RED_B }], 1.6);
}

// ===== Ideia C (escolhida): glifos da B sem o losango, ampliados e com contorno escuro =====
const sc = (f, k, cy = 32) => (x, y) => f(32 + (x - 32) / k, cy + (y - 32) / k) * k;
function skullC() {
  const head = U(circle(32, 28, 11), box(32, 38, 6.5, 4, 1.5));
  const holes = U(circle(27.5, 29, 3.4), circle(36.5, 29, 3.4), tri(32, 33.5, 2, 3.5),
    box(29.5, 41.5, 0.7, 2.2), box(34.5, 41.5, 0.7, 2.2));
  return render([{ sdf: sc(S(head, holes), 1.95, 32), top: [255, 236, 190], bot: GOLD_B, bevel: true }], 2.8);
}
function chestC() {
  const lid = box(32, 26, 12, 5, 3), base = box(32, 38, 12, 6.5, 1);
  const body = S(U(lid, base), box(32, 31.5, 13, 0.9));
  const lock = box(32, 32, 2.6, 3.2, 0.8);
  return render([{ sdf: sc(body, 2.05, 32), top: [255, 236, 190], bot: GOLD_B, bevel: true },
    { sdf: sc(lock, 2.05, 32), top: RED_T, bot: RED_B }], 2.8);
}

const IDEAS = { A: { kill: swordsA(), item: pouchA() }, B: { kill: skullB(), item: chestB() }, C: { kill: skullC(), item: chestC() } };

// ===== prévia: tamanho real (16 px) ao lado de uma barra falsa + ampliado 2x =====
function down(img, n) { // 64 -> n por média de caixa
  const o = makeImage(n, n), f = N / n;
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    let r = 0, g = 0, b = 0, a = 0;
    for (let j = 0; j < f; j++) for (let i = 0; i < f; i++) {
      const k = ((y * f + j) * N + x * f + i) * 4, al = img.data[k + 3] / 255;
      r += img.data[k] * al; g += img.data[k + 1] * al; b += img.data[k + 2] * al; a += al;
    }
    const k = (y * n + x) * 4;
    if (a) { o.data[k] = r / a; o.data[k + 1] = g / a; o.data[k + 2] = b / a; }
    o.data[k + 3] = 255 * a / (f * f);
  }
  return o;
}
function blit(dst, src, ox, oy, scale = 1) {
  for (let y = 0; y < src.h * scale; y++) for (let x = 0; x < src.w * scale; x++) {
    const s = ((Math.floor(y / scale)) * src.w + Math.floor(x / scale)) * 4, d = ((oy + y) * dst.w + ox + x) * 4;
    const a = src.data[s + 3] / 255;
    for (let c = 0; c < 3; c++) dst.data[d + c] = dst.data[d + c] * (1 - a) + src.data[s + c] * a;
  }
}
function fill(dst, x0, y0, w, h, c) {
  for (let y = y0; y < y0 + h; y++) for (let x = x0; x < x0 + w; x++) {
    const d = (y * dst.w + x) * 4; dst.data[d] = c[0]; dst.data[d + 1] = c[1]; dst.data[d + 2] = c[2]; dst.data[d + 3] = 255;
  }
}
function preview() {
  const W = 560, H = 360, img = makeImage(W, H);
  fill(img, 0, 0, W, H, [38, 30, 44]);
  let row = 0;
  for (const key of ["B", "C"]) {
    const y0 = 20 + row * 170;
    fill(img, 10, y0 - 10, 540, 160, key === "A" ? [44, 34, 52] : [50, 38, 46]);
    // tamanho real: ícone 16 px + barra 110x6 (como na placa)
    [["kill", 0], ["item", 1]].forEach(([k, j]) => {
      const yy = y0 + 10 + j * 34;
      blit(img, down(IDEAS[key][k], 16), 24, yy);
      fill(img, 44, yy + 5, 110, 6, [20, 14, 10]); fill(img, 45, yy + 6, 60, 4, [226, 106, 24]);
      // 2x da cena real (como em tela 4K / escala maior)
      blit(img, down(IDEAS[key][k], 16), 24, yy + 70 - j * 34 + j * 40, 2);
    });
    // ampliado: 64 px nativo x2
    blit(img, IDEAS[key].kill, 200, y0, 2);
    blit(img, IDEAS[key].item, 350, y0, 2);
    row++;
  }
  writePNG(path.join(__dirname, "preview.png"), img);
}

const pick = process.argv[2];
if (pick && IDEAS[pick]) {
  writePNG(path.join(OUT, "quest-kill-s.png"), IDEAS[pick].kill);
  writePNG(path.join(OUT, "quest-loot-s.png"), IDEAS[pick].item);
  console.log("gravado ideia", pick, "em", OUT);
} else preview();
