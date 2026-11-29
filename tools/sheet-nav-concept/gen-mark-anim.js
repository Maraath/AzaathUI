// Sprite sheet animado do emblema Azaath: 132 quadros a 24 fps (5,5 s) em 12x11.
// Fonte: video-frames/anim/f001..f240.png (240 quadros de 96 px, 24 fps, 10 s).
// O loop é sempre para frente:
//   * 4,5 s a 9,0 s (108 quadros) é a chama acesa em regime, com o A legível;
//   * os 24 quadros seguintes (9,0 s a 10,0 s) são um crossfade de 1 s com os
//     quadros de 3,5 s a 4,5 s. O último quadro emenda exatamente no primeiro,
//     então o fim volta ao início sem ping-pong.
// A abertura do vídeo (pedra apagada no salão, com a câmera se aproximando) fica
// de fora: num emblema de 52 px ela viraria um quadradinho escuro por 2 s a cada
// volta do loop.
// Um retângulo de cantos arredondados com borda esfumada faz o emblema
// desaparecer no fundo do menu, em vez de mostrar o quadrado da textura.
// Uso: node tools/sheet-nav-concept/gen-mark-anim.js
const fs = require("fs");
const path = require("path");
const I = require("../sheet-concept/img");
const { readPNG } = require("../grimoire-concept/png");

const OUT = path.join(__dirname, "..", "..", "AzaathUI", "Media", "Sheet");
const SRC = path.join(__dirname, "video-frames", "anim");
const PREV = path.join(__dirname, "preview", "anim");
fs.mkdirSync(OUT, { recursive: true });
fs.mkdirSync(PREV, { recursive: true });

const S = 96;                     // quadro final
const START = 108;                // 4,5 s: chama acesa e o A legível
const LOOP = 108;                 // 4,5 s -> 9,0 s
const C = 24;                     // crossfade de 1 s (9,0 s -> 10,0 s)
const N = LOOP + C;               // 132 quadros
const COLS = 12, ROWS = 11;       // 132 quadros
const INSET = 2, RADIUS = 12, FEATHER = 4;
const half = S / 2 - INSET;
const clamp01 = (v) => Math.max(0, Math.min(1, v));
const smooth = (t) => { t = clamp01(t); return t * t * (3 - 2 * t); };

function mask(x, y) {
  const dx = Math.max(0, Math.abs(x + 0.5 - S / 2) - (half - RADIUS));
  const dy = Math.max(0, Math.abs(y + 0.5 - S / 2) - (half - RADIUS));
  const d = Math.hypot(dx, dy) - RADIUS;
  return 1 - smooth(d / FEATHER);
}

const total = START + LOOP + C;   // 240 quadros de origem
const frames = [];
for (let i = 1; i <= total; i++) {
  const im = readPNG(path.join(SRC, "f" + String(i).padStart(3, "0") + ".png"));
  if (im.w !== S || im.h !== S) throw new Error("quadro fora de " + S + "x" + S + ": " + i);
  frames.push(im);
}

const out = [];
for (let j = 0; j < LOOP; j++) out.push(frames[START + j]);
for (let k = 0; k < C; k++) {
  const a = frames[START + LOOP + k], b = frames[START - C + k], t = (k + 1) / C;
  const im = I.create(S, S, 0, 0, 0, 0);
  for (let i = 0; i < S * S * 4; i++) {
    if (i % 4 === 3) continue;
    im.px[i] = a.px[i] * (1 - t) + b.px[i] * t;
  }
  out.push(im);
}

const sheet = I.create(S * COLS, S * ROWS, 0, 0, 0, 0);
for (let i = 0; i < N; i++) {
  const im = out[i];
  for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
    const o = (y * S + x) * 4;
    im.px[o + 3] = mask(x, y) * 255;
  }
  const col = i % COLS, row = Math.floor(i / COLS);
  I.blit(sheet, im, col * S, row * S);
  I.writePNG(path.join(PREV, "f" + String(i + 1).padStart(3, "0") + ".png"), im);
}
I.writeTGA(path.join(OUT, "AzaathMarkAnim.tga"), sheet);
console.log("ok: AzaathMarkAnim.tga (" + sheet.w + "x" + sheet.h + ", " + N + " quadros) + preview/anim/f001..f" + String(N).padStart(3, "0") + ".png");
