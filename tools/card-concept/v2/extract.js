// Extrai o topo (coroa/filigrana) do card atual em PNG transparente para a
// prévia da v2 do card de detalhes.
const path = require("path");
const I = require("../../sheet-concept/img");
const { readTGA, writePNG: writeTgaPng } = require("../../map-extract/imagecodec");
const { readPNG } = require("../../grimoire-concept/png");

const SRC = path.join(__dirname, "..", "..", "..", "AzaathUI", "Media", "Talents", "TalentBG.tga");
const tga = readTGA(SRC);
console.log("TalentBG", tga.w, tga.h);

function toF(img) {
  const out = I.create(img.w, img.h);
  for (let p = 0; p < img.w * img.h; p++) for (let k = 0; k < 4; k++) out.px[p * 4 + k] = img.data[p * 4 + k];
  return out;
}
function crop(img, x, y, w, h) {
  const out = I.create(w, h);
  for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) {
    const sx = Math.min(img.w - 1, Math.max(0, x + i)), sy = Math.min(img.h - 1, Math.max(0, y + j));
    const s = (sy * img.w + sx) * 4, d = (j * w + i) * 4;
    for (let k = 0; k < 4; k++) out.px[d + k] = img.px[s + k];
  }
  return out;
}
const im = toF(tga);
const crown = crop(im, 0, 0, im.w, 150);
I.writePNG(path.join(__dirname, "crown-src.png"), crown);
const pv = I.create(im.w, 150, 10, 16, 28, 255);
for (let p = 0; p < im.w * 150; p++) {
  const a = crown.px[p * 4 + 3] / 255;
  for (let k = 0; k < 3; k++) pv.px[p * 4 + k] = pv.px[p * 4 + k] * (1 - a) + crown.px[p * 4 + k] * a;
}
I.writePNG(path.join(__dirname, "crown-preview.png"), pv);

const icon = readPNG(path.join(__dirname, "crop-icon.png"));
I.writePNG(path.join(__dirname, "icon-big.png"), I.resize(icon, 240, 240));
