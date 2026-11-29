// Gera as texturas dedicadas da aba de Talentos em modo janela:
//   1. CrucibleMobileBG.tga   (1024x1024, área útil 1024x768) — fundo cósmico limpo do Crisol
//   2. TalentMobileCardBG.tga (512x1024,  área útil 512x740)  — fundo inédito do card de detalhes
// Uso: node tools/talents-concept/gen-mobile-bg.js
const path = require("path");
const I = require("../sheet-concept/img");

const clamp01 = (v) => Math.max(0, Math.min(1, v));
const smooth = (a, b, x) => { const t = clamp01((x - a) / (b - a)); return t * t * (3 - 2 * t); };

function hash(x, y) {
  let n = Math.sin(x * 127.1 + y * 311.7) * 43758.5453123;
  return n - Math.floor(n);
}

function vnoise(x, y) {
  const ix = Math.floor(x), iy = Math.floor(y);
  const fx = x - ix, fy = y - iy;
  const ux = fx * fx * (3 - 2 * fx), uy = fy * fy * (3 - 2 * fy);
  const a = hash(ix, iy), b = hash(ix + 1, iy);
  const c = hash(ix, iy + 1), d = hash(ix + 1, iy + 1);
  return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy;
}

function fbm(x, y, oct = 4) {
  let v = 0, amp = 0.5;
  for (let i = 0; i < oct; i++) { v += amp * vnoise(x, y); x *= 2.02; y *= 2.02; amp *= 0.5; }
  return v;
}

function setPx(im, x, y, r, g, b, a = 255) {
  const o = (y * im.w + x) * 4;
  im.px[o] = Math.max(0, Math.min(255, r));
  im.px[o + 1] = Math.max(0, Math.min(255, g));
  im.px[o + 2] = Math.max(0, Math.min(255, b));
  im.px[o + 3] = Math.max(0, Math.min(255, a));
}

function addPx(im, x, y, r, g, b) {
  const o = (y * im.w + x) * 4;
  im.px[o] = Math.min(255, im.px[o] + r);
  im.px[o + 1] = Math.min(255, im.px[o + 1] + g);
  im.px[o + 2] = Math.min(255, im.px[o + 2] + b);
}

// ---------------------------------------------------------------------------
// 1. CrucibleMobileBG.tga (1024x1024, útil 1024x768)
// ---------------------------------------------------------------------------
function makeCrucibleBG() {
  const W = 1024, H = 1024, UH = 768;
  const im = I.create(W, H, 3, 6, 13, 255);
  const cx = W * 0.5, cy = UH * 0.48;

  for (let y = 0; y < UH; y++) {
    const ny = (y - cy) / (UH * 0.5);
    for (let x = 0; x < W; x++) {
      const nx = (x - cx) / (W * 0.5);
      const dist = Math.hypot(nx * 0.92, ny);
      const vig = 1 - smooth(0.35, 1.18, dist) * 0.85;

      // Nebulosa orgânica profunda em ciano/azul arcano + sutis traços âmbar nas bordas
      const swirl = fbm(nx * 2.2 + 4.1, ny * 2.2 + 1.7, 4);
      const mist = fbm(nx * 4.5 - 2.3 + swirl * 0.8, ny * 4.5 + 3.4, 3);
      const coreGlow = Math.exp(-(dist * dist) / 0.24) * (0.65 + 0.35 * mist);

      let r = 4 + mist * 10 * vig + coreGlow * 14;
      let g = 9 + swirl * 22 * vig + mist * 18 * vig + coreGlow * 48;
      let b = 20 + swirl * 40 * vig + mist * 32 * vig + coreGlow * 76;

      // Sinais sutis de astrolábio cósmico (anéis concêntricos e 12 raios muito suaves)
      const pxDist = Math.hypot(x - cx, y - cy);
      let astro = 0;
      for (const rad of [132, 224, 316, 408]) {
        const dr = Math.abs(pxDist - rad);
        if (dr < 2.2) astro += Math.exp(-(dr * dr) / 1.1) * 0.35;
      }
      const th = Math.atan2(y - cy, x - cx);
      const spoke = Math.pow(Math.max(0, Math.cos(th * 6)), 90) * smooth(95, 160, pxDist) * (1 - smooth(320, 460, pxDist));
      astro += spoke * 0.22;

      r += astro * 90;
      g += astro * 165;
      b += astro * 215;

      setPx(im, x, y, r * vig + 3, g * vig + 6, b * vig + 12, 255);
    }
  }

  // Campo de estrelas nítidas determinísticas
  let seed = 1337;
  const rng = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
  for (let i = 0; i < 240; i++) {
    const sx = Math.floor(24 + rng() * (W - 48));
    const sy = Math.floor(24 + rng() * (UH - 48));
    const bright = 0.25 + rng() * 0.75;
    const warm = rng() < 0.22;
    const rad = rng() < 0.14 ? 2 : 1;
    for (let dy = -rad; dy <= rad; dy++) {
      for (let dx = -rad; dx <= rad; dx++) {
        const d = Math.hypot(dx, dy);
        if (d <= rad + 0.3) {
          const k = Math.exp(-d * d * 1.6) * bright;
          addPx(im, sx + dx, sy + dy, (warm ? 220 : 120) * k, (warm ? 190 : 210) * k, (warm ? 130 : 255) * k);
        }
      }
    }
  }

  const ws = path.join(__dirname, "..", "..", "AzaathUI", "Media", "Talents", "CrucibleMobileBG.tga");
  I.writeTGA(ws, im);
  console.log("gerado", ws);
}

// ---------------------------------------------------------------------------
// 2. TalentMobileCardBG.tga (512x1024, útil 512x740)
// ---------------------------------------------------------------------------
function makeDetailCardBG() {
  const W = 512, H = 1024, UH = 740;
  const im = I.create(W, H, 6, 11, 21, 255);
  const cx = W * 0.5, wellY = 174;

  for (let y = 0; y < UH; y++) {
    for (let x = 0; x < W; x++) {
      const u = x / W, v = y / UH;
      const grain = fbm(u * 6.0 + 1.2, v * 8.5 + 3.7, 3);
      const sheen = Math.exp(-((u - 0.5) ** 2) / 0.18) * (1 - smooth(0.05, 0.75, v));

      // Ardósia escura cristalina com halo sutil atrás do poço do emblema
      const dw = Math.hypot((x - cx) / 145, (y - wellY) / 145);
      const wellGlow = Math.exp(-dw * dw * 1.35);

      let r = 8 + grain * 8 + sheen * 8 + wellGlow * 18;
      let g = 14 + grain * 12 + sheen * 16 + wellGlow * 42;
      let b = 26 + grain * 18 + sheen * 28 + wellGlow * 66;

      // Anéis finos geométricos em torno do poço do ícone (cy = 174)
      const rWell = Math.hypot(x - cx, y - wellY);
      const ringA = Math.exp(-((rWell - 84) ** 2) / 2.2) * 0.55;
      const ringB = Math.exp(-((rWell - 102) ** 2) / 1.4) * 0.35;
      r += ringA * 185 + ringB * 75;
      g += ringA * 155 + ringB * 175;
      b += ringA * 85 + ringB * 215;

      // Moldura interna fina ouro/aço e divisória elegante antes da descrição
      const edge = Math.min(x, W - 1 - x, y, UH - 1 - y);
      const trimOut = Math.exp(-((edge - 5) ** 2) / 1.1) * 0.75;
      const trimIn = Math.exp(-((edge - 11) ** 2) / 0.8) * 0.35;
      r += trimOut * 195 + trimIn * 85;
      g += trimOut * 162 + trimIn * 175;
      b += trimOut * 95 + trimIn * 215;

      // Filete sutil de coroa no topo (y = 26) e antes da área de descrição (y = 330)
      if (x > 34 && x < W - 34) {
        const fadeX = 1 - smooth(0.35, 1.0, Math.abs(x - cx) / (cx - 34));
        const topLine = Math.exp(-((y - 24) ** 2) / 1.2) * 0.45 * fadeX;
        const midLine = Math.exp(-((y - 322) ** 2) / 1.2) * 0.40 * fadeX;
        const line = topLine + midLine;
        r += line * 190; g += line * 165; b += line * 110;
      }

      // Escurecimento suave nas bordas extremas para profundidade
      const borderShade = smooth(0, 18, edge) * 0.25 + 0.75;
      setPx(im, x, y, r * borderShade, g * borderShade, b * borderShade, 255);
    }
  }

  const ws = path.join(__dirname, "..", "..", "AzaathUI", "Media", "Talents", "TalentMobileCardBG.tga");
  I.writeTGA(ws, im);
  console.log("gerado", ws);
}

makeCrucibleBG();
makeDetailCardBG();
