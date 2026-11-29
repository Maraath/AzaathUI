// Monta a textura animada da chama que marca a aba ativa da ficha (tecla C),
// substituindo o cristal azul (Diamond + Glow).
//
// Entrada: flame-frames/f001..f054.png (48x64), gerados por prep-flame.js a
// partir do vídeo enviado pelo usuário (só a chama, sem a vareta).
// Saída:   AzaathUI/Media/Sheet/NavFlame.tga — sprite 8x6 = 48 quadros a 24 fps
//          numa folha 512x512 (potência de dois; os quadros ocupam 384x384 no
//          canto superior esquerdo). O fim é um crossfade com o começo, então o
//          loop emenda sem voltar (nada de ping-pong), como no AzaathMarkAnim.
//          UVs no jogo: u0 = coluna*48/512, v0 = linha*64/512 (ver Window.lua).
// Uso: node tools/sheet-nav-concept/gen-nav-flame.js
const fs = require("fs");
const path = require("path");
const I = require("../sheet-concept/img");
const { readPNG } = require("../grimoire-concept/png");

const SRC = process.env.AZAATH_FLAME_OUT ? path.resolve(process.env.AZAATH_FLAME_OUT) : path.join(__dirname, "flame-frames");
const OUT = process.env.AZAATH_FLAME_TEX ? path.resolve(process.env.AZAATH_FLAME_TEX) : path.join(__dirname, "..", "..", "AzaathUI", "Media", "Sheet");
const PREV = OUT === path.join(__dirname, "..", "..", "AzaathUI", "Media", "Sheet")
  ? path.join(__dirname, "preview")
  : OUT;
fs.mkdirSync(PREV, { recursive: true });

const FW = 48, FH = 64;
const COLS = 8, ROWS = 6, N = COLS * ROWS, C = 6, SRC_N = N + C; // 48 quadros, 6 de crossfade, 54 de origem
const SHEET_W = 512, SHEET_H = 512;                              // potência de dois (o miolo fica em 384x384)

const frames = [];
for (let i = 1; i <= SRC_N; i++) {
  const im = readPNG(path.join(SRC, "f" + String(i).padStart(3, "0") + ".png"));
  if (im.w !== FW || im.h !== FH) throw new Error("quadro fora de " + FW + "x" + FH + ": " + i);
  frames.push(im);
}

const out = [];
for (let j = 0; j < N - C; j++) out.push(frames[C + j]);
for (let k = 0; k < C; k++) {
  const a = frames[N + k], b = frames[k], t = (k + 1) / C;
  const im = I.create(FW, FH);
  for (let i = 0; i < FW * FH * 4; i++) {
    if (i % 4 === 3) { im.px[i] = 255; continue; }
    im.px[i] = a.px[i] * (1 - t) + b.px[i] * t;
  }
  out.push(im);
}

const sheet = I.create(SHEET_W, SHEET_H);
for (let i = 0; i < N; i++) {
  I.blit(sheet, out[i], (i % COLS) * FW, Math.floor(i / COLS) * FH);
}
I.writeTGA(path.join(OUT, "NavFlame.tga"), sheet);

// ---------------------------------------------------------------------------
// Prévia: a chama no lugar do cristal, sobre um fundo parecido com o da ficha.
// Três larguras lado a lado (17, 24 e 34 px) para escolher a escala da aba.
// ---------------------------------------------------------------------------
const PVW = 420, PVH = 150, LINE = 124;
const prev = I.create(PVW, PVH, 3, 5, 10, 255);
const G = (d, s) => Math.exp(-(d * d) / (2 * s * s));
const add = (im, x, y, r, g, b, a) => {
  if (x < 0 || y < 0 || x >= im.w || y >= im.h) return;
  const o = (y * im.w + x) * 4;
  im.px[o] = Math.min(255, im.px[o] + r * a); im.px[o + 1] = Math.min(255, im.px[o + 1] + g * a); im.px[o + 2] = Math.min(255, im.px[o + 2] + b * a);
};
// linha dourada fina
for (let x = 0; x < PVW; x++) for (let y = LINE - 2; y <= LINE; y++) add(prev, x, y, 214, 186, 130, 0.10 * G(y - LINE, 1.2));
const sample = (im, u, v) => {
  const x = Math.max(0, Math.min(im.w - 1.001, u * im.w - 0.5)), y = Math.max(0, Math.min(im.h - 1.001, v * im.h - 0.5));
  const x0 = Math.floor(x), y0 = Math.floor(y), fx = x - x0, fy = y - y0, o = [];
  for (let k = 0; k < 3; k++) {
    const p = (xx, yy) => im.px[(yy * im.w + xx) * 4 + k];
    o[k] = (p(x0, y0) * (1 - fx) + p(x0 + 1, y0) * fx) * (1 - fy) + (p(x0, y0 + 1) * (1 - fx) + p(x0 + 1, y0 + 1) * fx) * fy;
  }
  return o;
};
const sizes = [[17, 23], [24, 32], [34, 46]];
const xs = [80, 205, 330];
sizes.forEach(([fw, fh], i) => {
  const cx = xs[i], frame = out[2];
  const x0 = cx - fw / 2, y0 = LINE - 1 - fh;
  for (let y = 0; y < fh; y++) for (let x = 0; x < fw; x++) {
    const c = sample(frame, (x + 0.5) / fw, (y + 0.5) / fh);
    add(prev, Math.round(x0 + x), Math.round(y0 + y), c[0], c[1], c[2], 1);
  }
});
I.writePNG(path.join(PREV, "navflame-preview.png"), prev);
console.log("ok: NavFlame.tga (512x512, " + N + " quadros " + FW + "x" + FH + ") + preview/navflame-preview.png");
