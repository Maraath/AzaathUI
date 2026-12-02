// Gera as texturas dos quadros de grupo (Media/Party/*.tga, TGA 32 bits).
// Visual AzaathUI: barras com textura escovada e brilho superior, trilho vazio
// em obsidiana hachurada, losango de nível metálico facetado (tingido pela
// classe) com miolo escuro, coroa de líder em ouro envelhecido e pip de debuff.
// Uso: node tools/media/generate-party-media.js
const fs = require("fs");
const path = require("path");

const OUT = path.join(__dirname, "..", "..", "AzaathUI", "Media", "Party");
fs.mkdirSync(OUT, { recursive: true });

const clamp01 = (v) => Math.max(0, Math.min(1, v));
const lerp = (a, b, t) => a + (b - a) * t;
const smooth = (e0, e1, x) => {
  const t = clamp01((x - e0) / (e1 - e0));
  return t * t * (3 - 2 * t);
};

function hash(x, y, seed) {
  let h = (x * 374761393 + y * 668265263 + seed * 2147483647) | 0;
  h = Math.imul(h ^ (h >>> 13), 1274126177);
  h ^= h >>> 16;
  return (h >>> 0) / 4294967295;
}

function vnoise(x, y, seed) {
  const xi = Math.floor(x), yi = Math.floor(y);
  const xf = x - xi, yf = y - yi;
  const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf);
  const a = hash(xi, yi, seed), b = hash(xi + 1, yi, seed);
  const c = hash(xi, yi + 1, seed), d = hash(xi + 1, yi + 1, seed);
  return lerp(lerp(a, b, u), lerp(c, d, u), v);
}

function fbm(x, y, seed, oct = 3) {
  let sum = 0, amp = 0.5, norm = 0, f = 1;
  for (let i = 0; i < oct; i++) {
    sum += amp * vnoise(x * f, y * f, seed + i * 17);
    norm += amp;
    amp *= 0.5;
    f *= 2;
  }
  return sum / norm;
}

function segDist(px, py, ax, ay, bx, by) {
  const dx = bx - ax, dy = by - ay;
  const len2 = dx * dx + dy * dy;
  const t = len2 > 0 ? clamp01(((px - ax) * dx + (py - ay) * dy) / len2) : 0;
  return Math.hypot(px - (ax + dx * t), py - (ay + dy * t));
}

function polySigned(px, py, pts) {
  let inside = false, d = Infinity;
  for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) {
    const [xi, yi] = pts[i], [xj, yj] = pts[j];
    if ((yi > py) !== (yj > py) && px < ((xj - xi) * (py - yi)) / (yj - yi) + xi) inside = !inside;
    d = Math.min(d, segDist(px, py, xi, yi, xj, yj));
  }
  return inside ? -d : d;
}

function writeTGA(file, w, h, fn, ss = 1) {
  const header = Buffer.alloc(18);
  header[2] = 2;
  header.writeUInt16LE(w, 12);
  header.writeUInt16LE(h, 14);
  header[16] = 32;
  header[17] = 8;
  const data = Buffer.alloc(w * h * 4);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      let r = 0, g = 0, b = 0, a = 0;
      for (let j = 0; j < ss; j++) {
        for (let i = 0; i < ss; i++) {
          const [sr, sg, sb, sa] = fn(x + (i + 0.5) / ss, y + (j + 0.5) / ss);
          r += sr * sa;
          g += sg * sa;
          b += sb * sa;
          a += sa;
        }
      }
      if (a > 0) {
        r /= a;
        g /= a;
        b /= a;
      }
      a /= ss * ss;
      const o = ((h - 1 - y) * w + x) * 4;
      data[o] = Math.round(Math.max(0, Math.min(255, b)));
      data[o + 1] = Math.round(Math.max(0, Math.min(255, g)));
      data[o + 2] = Math.round(Math.max(0, Math.min(255, r)));
      data[o + 3] = Math.round(clamp01(a) * 255);
    }
  }
  fs.writeFileSync(path.join(OUT, file), Buffer.concat([header, data]));
  console.log("gerado Party/" + file);
}

//------------------------------------------------------------------------------
// 1. BarFill.tga (256 x 32)
// Preenchimento em tons claros neutros (tingido pela classe/recurso no jogo):
// - Fios horizontais escovados + micro-grão sutil
// - Realce suave no topo, corpo luminoso no terço superior, base mais funda
// - Leve degradê horizontal (esquerda um pouco mais rica -> direita luminosa)
//------------------------------------------------------------------------------
writeTGA("BarFill.tga", 256, 32, (x, y) => {
  const tx = x / 256, ty = y / 32;
  let v = lerp(0.84, 1.0, Math.pow(tx, 0.85));

  // Perfil vertical: brilho suave no topo + sombra na base
  const topHighlight = (1 - smooth(0.0, 0.16, ty)) * 0.14;
  const bodyShade = 1.0 - 0.24 * Math.pow(clamp01((ty - 0.22) / 0.78), 1.35);
  v = v * bodyShade + topHighlight;

  // Textura escovada horizontal + grão fino
  const brush = fbm(x / 24, y / 1.15, 11, 3);
  const micro = vnoise(x / 3.5, y / 1.5, 23);
  v *= lerp(0.90, 1.08, brush * 0.72 + micro * 0.28);

  // Sombra sutil nas extremidades esquerda/direita
  const edgeL = smooth(0.0, 0.025, tx);
  const edgeR = smooth(0.0, 0.025, 1 - tx);
  v *= lerp(0.84, 1.0, Math.min(edgeL, edgeR));

  const c = Math.min(255, Math.max(0, 255 * v));
  return [c, c * 0.995, c * 0.985, 1];
}, 2);

//------------------------------------------------------------------------------
// 2. BarEmpty.tga (32 x 32, ladrilho sem costura)
// Trilho escuro em obsidiana com hachura "/" nítida (período de 16 px)
//------------------------------------------------------------------------------
writeTGA("BarEmpty.tga", 32, 32, (x, y) => {
  const p = (((x + (32 - y)) % 8) + 8) % 8 / 8;
  const stripe = 0.5 + 0.5 * Math.sin(p * Math.PI * 2);
  const hatch = smooth(0.35, 0.85, stripe);
  const grain = vnoise(x / 3, y / 3, 41) * 2.5;
  const r = lerp(11, 22, hatch) + grain;
  const g = lerp(12, 24, hatch) + grain;
  const b = lerp(15, 29, hatch) + grain;
  return [r, g, b, 0.94];
}, 4);

//------------------------------------------------------------------------------
// 3. GemRim.tga (64 x 64)
// Aro metálico chanfrado em losango (tons de cinza -> tingido pela cor da classe),
// com sombra projetada externa, contorno escuro, facetas iluminadas em cima à
// esquerda e fenda interna escura separando do núcleo.
//------------------------------------------------------------------------------
{
  const S = 64, c = S / 2;
  const R_OUT = 19.8; // vértice em 19.8 * sqrt(2) = 28.0 px (margem de 4 px p/ sombra)
  const R_IN  = 14.4;
  writeTGA("GemRim.tga", S, S, (x, y) => {
    const dx = x - c, dy = y - c;
    const d = (Math.abs(dx) + Math.abs(dy)) / Math.SQRT2;
    const dShadow = (Math.abs(dx - 0.5) + Math.abs(dy - 1.1)) / Math.SQRT2;

    if (d > R_OUT + 1.0) {
      const sa = 0.62 * (1 - smooth(R_OUT - 0.5, R_OUT + 2.6, dShadow));
      return [0, 0, 0, sa];
    }

    // Contorno escuro externo
    if (d > R_OUT - 1.1) {
      const a = 1 - smooth(R_OUT + 0.1, R_OUT + 1.0, d);
      return [12, 11, 13, a * 0.98];
    }

    // Fenda escura interna (separa aro do núcleo)
    if (d < R_IN + 1.1 && d > R_IN - 0.7) {
      const a = smooth(R_IN - 0.7, R_IN - 0.1, d);
      return [10, 10, 12, a * 0.96];
    }

    if (d <= R_IN - 0.7) return [0, 0, 0, 0];

    // Anel metálico chanfrado
    const t = clamp01((d - (R_IN + 1.1)) / ((R_OUT - 1.1) - (R_IN + 1.1)));
    // Pico de crista chanfrada no meio do aro
    const ridge = 1 - Math.abs(t * 2 - 1);
    // Iluminação direcional (topo-esquerda claro, base-direita mais sombreado)
    const dir = clamp01(0.5 - (dx + dy) / (2 * R_OUT) * 0.65);
    const tex = 0.92 + 0.12 * fbm(x / 5, y / 5, 53, 2);

    let lum = lerp(138, 242, dir * 0.62 + ridge * 0.38) * tex;
    // Filete sutil de brilho na aresta externa do chanfro
    if (t > 0.72 && t < 0.90) lum += 16 * dir;
    lum = Math.min(255, lum);
    return [lum, lum * 0.99, lum * 0.97, 1];
  }, 4);
}

//------------------------------------------------------------------------------
// 4. GemCore.tga (64 x 64)
// Núcleo em obsidiana escura facetada para máximo contraste do número do nível
//------------------------------------------------------------------------------
{
  const S = 64, c = S / 2;
  const R = 14.8;
  writeTGA("GemCore.tga", S, S, (x, y) => {
    const dx = x - c, dy = y - c;
    const d = (Math.abs(dx) + Math.abs(dy)) / Math.SQRT2;
    if (d > R + 0.6) return [0, 0, 0, 0];
    const a = 1 - smooth(R - 0.2, R + 0.6, d);

    // Facetas sutis (quadrante superior esquerdo levemente mais claro)
    const facet = clamp01(0.5 - (dx * 0.55 + dy * 0.85) / (R * 2));
    const centerGlow = 1 - smooth(0, R, d);
    const grain = vnoise(x / 4, y / 4, 67) * 3;
    const r = lerp(10, 26, facet * 0.65 + centerGlow * 0.25) + grain;
    const g = lerp(11, 28, facet * 0.65 + centerGlow * 0.25) + grain;
    const b = lerp(15, 35, facet * 0.65 + centerGlow * 0.25) + grain;
    return [r, g, b, a * 0.97];
  }, 4);
}

//------------------------------------------------------------------------------
// 5. LeaderCrown.tga (32 x 32)
// Coroa de líder refinada em ouro envelhecido com contorno escuro
//------------------------------------------------------------------------------
{
  const S = 32;
  // Polígono da coroa em coordenadas normalizadas [-1..1]
  const crownPts = [
    [-0.68,  0.44],
    [-0.76, -0.32],
    [-0.33,  0.04],
    [ 0.00, -0.54],
    [ 0.33,  0.04],
    [ 0.76, -0.32],
    [ 0.68,  0.44],
  ];
  writeTGA("LeaderCrown.tga", S, S, (px, py) => {
    const u = (px / S) * 2 - 1, v = (py / S) * 2 - 1;
    const sd = polySigned(u, v, crownPts);
    const sdBand = polySigned(u, v, [
      [-0.66, 0.48], [-0.68, 0.62], [0.68, 0.62], [0.66, 0.48],
    ]);
    const d = Math.min(sd, sdBand);

    if (d > 0.12) {
      const sa = 0.45 * (1 - smooth(0.12, 0.22, d));
      return [0, 0, 0, sa];
    }
    if (d > 0.0) {
      const a = 1 - smooth(0.03, 0.12, d);
      return [24, 17, 7, a];
    }

    // Ouro metálico: topo luminoso, base mais rica, centro com leve realce
    const ty = clamp01((v + 0.58) / 1.26);
    const sheen = 1 - Math.abs(u) * 0.35;
    let r = lerp(255, 188, ty) * lerp(0.90, 1.06, sheen);
    let g = lerp(224, 138, ty) * lerp(0.90, 1.04, sheen);
    let b = lerp(124,  54, ty);

    // Friso escuro separando a base da coroa
    if (v > 0.44 && v < 0.53) {
      r *= 0.55; g *= 0.52; b *= 0.45;
    }
    return [r, g, b, 1];
  }, 4);
}

//------------------------------------------------------------------------------
// 6. DebuffFrame.tga (32 x 32) e DebuffGem.tga (32 x 32)
// Marcador pequeno e emoldurado para debuffs dissipáveis acima da barra
//------------------------------------------------------------------------------
writeTGA("DebuffFrame.tga", 32, 32, (px, py) => {
  const u = Math.abs((px / 32) * 2 - 1);
  const v = Math.abs((py / 32) * 2 - 1);
  const m = Math.max(u, v);
  if (m > 0.96) return [0, 0, 0, 0];
  if (m > 0.84) return [12, 12, 14, 0.98];
  if (m > 0.66) {
    const dir = clamp01(0.5 - ((px / 32 - 0.5) + (py / 32 - 0.5)) * 0.8);
    const c = lerp(66, 132, dir);
    return [c, c * 0.94, c * 0.82, 0.98];
  }
  return [10, 11, 14, 0.96];
}, 4);

writeTGA("DebuffGem.tga", 32, 32, (px, py) => {
  const ux = (px / 32) * 2 - 1, vy = (py / 32) * 2 - 1;
  const m = Math.max(Math.abs(ux), Math.abs(vy));
  if (m > 0.68) return [0, 0, 0, 0];
  const r = Math.hypot(ux, vy);
  const glow = clamp01(1 - r / 0.85);
  const spec = Math.exp(-Math.pow(Math.hypot(ux + 0.18, vy + 0.18) / 0.24, 2));
  const c = Math.min(255, lerp(145, 255, glow * 0.72 + spec * 0.55));
  return [c, c, c, 1 - smooth(0.60, 0.68, m)];
}, 4);
