// Compõe o card v2 no print do jogo usando o próprio fundo do Crisol
// (Media/Talents/CrucibleBG.tga) para limpar o card antigo sem deixar rastro.
// Uso: node tools/card-concept/v2/compose.js
const path = require("path");
const I = require("../../sheet-concept/img");
const { readPNG } = require("../../grimoire-concept/png");
const { readTGA } = require("../../map-extract/imagecodec");

const ROOT = path.join(__dirname, "..", "..", "..");
const OUT = __dirname;
const ref = readPNG(path.join(OUT, "ref.png"));
const cardFile = process.argv[2] || "card-pronto.png";
const outName = process.argv[3] || "v2-em-jogo.png";
const card = readPNG(path.join(OUT, cardFile)); // 600x1154 = 2x de 300x577
const bg = readTGA(path.join(ROOT, "AzaathUI", "Media", "Talents", "CrucibleBG.tga"));

// arte do Crisol: 1376x768 -> textura 2048x1143 -> print 1535x862 (K = 1.115)
const K = 1.115;
const TX = 2048 / 1376, TY = 1143 / 768;
const bgAt = (px, py) => {
  const tx = (px / K) * TX, ty = (py / K) * TY;
  const x0 = Math.max(0, Math.min(bg.w - 1, Math.floor(tx)));
  const y0 = Math.max(0, Math.min(bg.h - 1, Math.floor(ty)));
  const x1 = Math.min(bg.w - 1, x0 + 1), y1 = Math.min(bg.h - 1, y0 + 1);
  const fx = tx - x0, fy = ty - y0;
  const p = (x, y) => {
    const o = (y * bg.w + x) * 4;
    return [bg.data[o], bg.data[o + 1], bg.data[o + 2]];
  };
  const a = p(x0, y0), b = p(x1, y0), c = p(x0, y1), d = p(x1, y1);
  return [0, 1, 2].map((k) => (a[k] * (1 - fx) + b[k] * fx) * (1 - fy) + (c[k] * (1 - fx) + d[k] * fx) * fy);
};

const out = { w: ref.w, h: ref.h, px: Float32Array.from(ref.px) };
const getOut = (x, y) => {
  const o = (y * out.w + x) * 4;
  return [out.px[o], out.px[o + 1], out.px[o + 2]];
};
const set = (x, y, c) => {
  if (x < 0 || y < 0 || x >= out.w || y >= out.h) return;
  const o = (y * out.w + x) * 4;
  out.px[o] = c[0]; out.px[o + 1] = c[1]; out.px[o + 2] = c[2];
};

// posição do card novo (mesma do antigo)
const PX = Math.round(1040 * K), PY = Math.round(123 * K);
const PW = Math.round(300 * K), PH = Math.round(577 * K);

// 1. restaura o fundo onde ficava o card antigo (e as marcas vermelhas),
//    com transição suave na borda do recorte
const BX0 = 1104, BY0 = 94, BX1 = 1534, BY1 = 832, FEATHER = 10;
for (let y = BY0; y <= BY1; y++) for (let x = BX0; x <= BX1; x++) {
  const e = Math.min(x - BX0, y - BY0);
  const a = Math.max(0, Math.min(1, e / FEATHER));
  if (a <= 0) continue;
  const s = bgAt(x, y), d = getOut(x, y);
  set(x, y, [0, 1, 2].map((k) => d[k] * (1 - a) + s[k] * a));
}

// 1b. ponta da marca vermelha que desce abaixo do card (perto do FECHAR)
for (let y = 828; y <= 858; y++) for (let x = 1126; x <= 1174; x++) {
  const s = bgAt(x, y), d = getOut(x, y);
  const a = Math.max(0, Math.min(1, Math.min(x - 1126, 1174 - x, y - 828, 858 - y) / 8));
  set(x, y, [0, 1, 2].map((k) => d[k] * (1 - a) + s[k] * a));
}

// 2. "antes" limpo: o card antigo, sem as marcas vermelhas em volta
const before = { w: out.w, h: out.h, px: Float32Array.from(out.px) };
for (let j = 0; j < PH; j++) for (let i = 0; i < PW; i++) {
  const so = ((j + PY) * ref.w + (i + PX)) * 4, d = ((j + PY) * before.w + i + PX) * 4;
  const r = ref.px[so], g = ref.px[so + 1], b = ref.px[so + 2];
  const c = (r > 130 && r > g * 2 && r > b * 2) ? bgAt(i + PX, j + PY) : [r, g, b]; // tira a caneta vermelha
  for (let k = 0; k < 3; k++) before.px[d + k] = c[k];
}
I.writePNG(path.join(OUT, "crop-antes-limpo.png"), I.crop(before, PX, PY, PW, PH));

// 3. cola o card novo
const scaled = I.resize(card, PW, PH);
for (let j = 0; j < PH; j++) for (let i = 0; i < PW; i++) {
  const s = (j * PW + i) * 4, al = scaled.px[s + 3] / 255;
  if (al <= 0.004) continue;
  const d = getOut(PX + i, PY + j);
  set(PX + i, PY + j, [0, 1, 2].map((k) => d[k] * (1 - al) + scaled.px[s + k] * al));
}

I.writePNG(path.join(OUT, outName), out);
I.writePNG(path.join(OUT, "crop-antes.png"), I.crop(ref, PX, PY, PW, PH));
I.writePNG(path.join(OUT, "crop-depois.png"), I.crop(out, PX, PY, PW, PH));
console.log("card:", PX, PY, PW, PH);
