/*
 * Gera texturas nítidas (4x supersampled -> 64x64 por célula) dos medalhões do
 * Rastreador de Missões estilo Blizzard:
 *   - BlizzQuestBadges.tga (128x128, grade 2x2):
 *       (0,0) '?' dourado em medalhão marrom-escuro com aro dourado (pronta)
 *       (1,0) '...' branco/creme em medalhão marrom-escuro com aro dourado (em andamento)
 *       (0,1) '?' em medalhão dourado iluminado (missão focada/rastreada)
 *       (1,1) '...' em medalhão dourado iluminado (missão focada/rastreada)
 *   - BlizzQuestGlow.tga (64x64): brilho radial amarelo suave atrás do medalhão focado
 */
const fs = require("fs");
const path = require("path");
const { makeImage, writeTGA } = require("../map-extract/imagecodec.js");
function clamp(v) { return v < 0 ? 0 : (v > 255 ? 255 : Math.round(v)); }

const OUT_DIR = path.resolve(__dirname, "../../AzaathUI/Media/QuestTracker");
fs.mkdirSync(OUT_DIR, { recursive: true });

function smoothstep(edge0, edge1, x) {
  const t = Math.max(0, Math.min(1, (x - edge0) / (edge1 - edge0)));
  return t * t * (3 - 2 * t);
}

function mix(a, b, t) { return a + (b - a) * t; }

function distSegment(px, py, ax, ay, bx, by) {
  const dx = bx - ax, dy = by - ay;
  const len2 = dx * dx + dy * dy;
  let t = len2 > 0 ? ((px - ax) * dx + (py - ay) * dy) / len2 : 0;
  t = Math.max(0, Math.min(1, t));
  const cx = ax + dx * t, cy = ay + dy * t;
  return Math.hypot(px - cx, py - cy);
}

// Distância assinada aproximada para um '?' clássico estilizado no espaço [-1, 1]
function sdQuestionMark(x, y) {
  // Ponto inferior
  let d = Math.hypot(x, y - 0.37) - 0.085;
  // Haste vertical inferior
  d = Math.min(d, distSegment(x, y, 0.0, 0.06, 0.0, 0.19) - 0.072);
  // Arco superior em C voltado para baixo/esquerda
  const steps = 28;
  let prevX = -0.20, prevY = -0.22;
  for (let i = 1; i <= steps; i++) {
    const t = i / steps;
    // Vai de (-0.20, -0.22) passando por (0, -0.43) -> (0.24, -0.22) -> (0.0, 0.06)
    let px, py;
    if (t < 0.65) {
      const a = mix(-Math.PI * 0.92, Math.PI * 0.18, t / 0.65);
      px = Math.cos(a) * 0.225;
      py = -0.21 + Math.sin(a) * 0.225;
    } else {
      const u = (t - 0.65) / 0.35;
      px = mix(Math.cos(Math.PI * 0.18) * 0.225, 0.0, u);
      py = mix(-0.21 + Math.sin(Math.PI * 0.18) * 0.225, 0.06, u);
    }
    const r = mix(0.070, 0.076, Math.sin(t * Math.PI));
    d = Math.min(d, distSegment(x, y, prevX, prevY, px, py) - r);
    prevX = px; prevY = py;
  }
  return d;
}

function sdThreeDots(x, y) {
  let d = 99;
  for (const cx of [-0.28, 0.0, 0.28]) {
    d = Math.min(d, Math.hypot(x - cx, y) - 0.076);
  }
  return d;
}

function renderCell(img, ox, oy, cellSize, isProgress, isFocused) {
  const SS = 4; // 4x4 supersampling
  for (let py = 0; py < cellSize; py++) {
    for (let px = 0; px < cellSize; px++) {
      let rAcc = 0, gAcc = 0, bAcc = 0, aAcc = 0;
      for (let sy = 0; sy < SS; sy++) {
        for (let sx = 0; sx < SS; sx++) {
          const u = ((px + (sx + 0.5) / SS) / cellSize) * 2 - 1;
          const v = ((py + (sy + 0.5) / SS) / cellSize) * 2 - 1;
          const dist = Math.hypot(u, v);

          // Borda externa escura sutil até 0.92
          const outerAlpha = 1 - smoothstep(0.88, 0.94, dist);
          if (outerAlpha <= 0.001) continue;

          // Aro metálico dourado entre 0.72 e 0.89
          const rimMask = smoothstep(0.70, 0.74, dist) * (1 - smoothstep(0.86, 0.90, dist));
          const rimShade = 0.55 + 0.45 * (-v * 0.7 - u * 0.3);

          // Miolo (marrom-escuro ou dourado brilhante se focado)
          let cr, cg, cb;
          if (isFocused) {
            const gShade = Math.max(0, 1 - dist * 0.55);
            cr = mix(195, 255, gShade);
            cg = mix(132, 224, gShade);
            cb = mix(24, 92, gShade);
          } else {
            const bShade = Math.max(0, 1 - dist * 0.7) * (1 - v * 0.25);
            cr = mix(34, 72, bShade);
            cg = mix(18, 40, bShade);
            cb = mix(8, 16, bShade);
          }

          // Aplica aro dourado
          const rimR = clamp(248 * rimShade + 28);
          const rimG = clamp(194 * rimShade + 18);
          const rimB = clamp(68 * rimShade + 4);
          cr = mix(cr, rimR, rimMask);
          cg = mix(cg, rimG, rimMask);
          cb = mix(cb, rimB, rimMask);

          // Escurece extremidade externa para recorte limpo
          const edgeDark = smoothstep(0.85, 0.92, dist);
          cr = mix(cr, 18, edgeDark * 0.85);
          cg = mix(cg, 10, edgeDark * 0.85);
          cb = mix(cb, 4, edgeDark * 0.85);

          // Símbolo ('?' ou '...')
          const sd = isProgress ? sdThreeDots(u, v) : sdQuestionMark(u, v);
          const sdShadow = isProgress
            ? sdThreeDots(u - 0.03, v - 0.04)
            : sdQuestionMark(u - 0.03, v - 0.04);

          const shMask = 1 - smoothstep(-0.02, 0.04, sdShadow);
          const symMask = 1 - smoothstep(-0.02, 0.025, sd);

          if (shMask > 0) {
            cr = mix(cr, 16, shMask * 0.78);
            cg = mix(cg, 10, shMask * 0.78);
            cb = mix(cb, 4, shMask * 0.78);
          }
          if (symMask > 0) {
            let sr, sg, sb;
            if (isFocused) {
              // Alto contraste escuro com contorno/brilho quente no medalhão dourado
              sr = 36; sg = 22; sb = 6;
            } else if (isProgress) {
              sr = 244; sg = 238; sb = 222;
            } else {
              sr = 255; sg = 216; sb = 46;
            }
            cr = mix(cr, sr, symMask);
            cg = mix(cg, sg, symMask);
            cb = mix(cb, sb, symMask);
          }

          rAcc += cr * outerAlpha;
          gAcc += cg * outerAlpha;
          bAcc += cb * outerAlpha;
          aAcc += outerAlpha;
        }
      }
      const n = SS * SS;
      const a = aAcc / n;
      const idx = ((oy + py) * img.w + (ox + px)) * 4;
      if (a > 0.001) {
        img.data[idx]     = clamp(rAcc / aAcc);
        img.data[idx + 1] = clamp(gAcc / aAcc);
        img.data[idx + 2] = clamp(bAcc / aAcc);
        img.data[idx + 3] = clamp(a * 255);
      }
    }
  }
}

const badges = makeImage(128, 128);
renderCell(badges, 0,  0,  64, false, false); // '?' marrom
renderCell(badges, 64, 0,  64, true,  false); // '...' marrom
renderCell(badges, 0,  64, 64, false, true);  // '?' focado (dourado)
renderCell(badges, 64, 64, 64, true,  true);  // '...' focado (dourado)
writeTGA(path.join(OUT_DIR, "BlizzQuestBadges.tga"), badges);

// Brilho radial amarelo suave atrás do medalhão focado
const glow = makeImage(64, 64);
for (let y = 0; y < 64; y++) {
  for (let x = 0; x < 64; x++) {
    const u = (x + 0.5) / 32 - 1;
    const v = (y + 0.5) / 32 - 1;
    const d = Math.hypot(u, v);
    const a = Math.pow(Math.max(0, 1 - d), 1.9) * 0.92;
    const idx = (y * 64 + x) * 4;
    glow.data[idx]     = 255;
    glow.data[idx + 1] = 212;
    glow.data[idx + 2] = 68;
    glow.data[idx + 3] = clamp(a * 255);
  }
}
writeTGA(path.join(OUT_DIR, "BlizzQuestGlow.tga"), glow);
console.log("Generated BlizzQuestBadges.tga & BlizzQuestGlow.tga");
