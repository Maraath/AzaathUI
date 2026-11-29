// Mede o disco dourado do emblema por limiar de cor e recorta só ele.
const path = require("path");
const I = require("../../sheet-concept/img");
const { readPNG } = require("../../grimoire-concept/png");

const im = readPNG(path.join(__dirname, "ref.png"));
let sx = 0, sy = 0, n = 0;
let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
for (let y = 340; y < 490; y++) for (let x = 1250; x < 1410; x++) {
  const o = (y * im.w + x) * 4;
  const r = im.px[o], g = im.px[o + 1], b = im.px[o + 2];
  if (r > 205 && g > 110 && b < 170 && r - b > 60) {
    sx += x; sy += y; n++;
    x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y);
  }
}
console.log("n", n, "centro", (sx / n).toFixed(1), (sy / n).toFixed(1), "caixa", x0, y0, x1, y1);
const cx = Math.round(sx / n), cy = Math.round(sy / n), R = Math.round(Math.max(x1 - x0, y1 - y0) / 2);
console.log("cx cy R", cx, cy, R);
const RI = Math.round(R * 0.74); // só o miolo: o aro escuro fica de fora
const c = I.crop(im, cx - RI, cy - RI, RI * 2, RI * 2);
I.writePNG(path.join(__dirname, "icon-only.png"), I.resize(c, 240, 240));
