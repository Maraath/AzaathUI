// Empacota os TGA de tools/tutorial-media/out em BLP2 (DXT1 + mipmaps) no addon.
// Uso: node tools/tutorial-media/pack.js
const fs = require("fs");
const path = require("path");
const { readTGA, writeBLP, readBLP, writePNG } = require("../map-extract/imagecodec.js");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.join(__dirname, "out");
const DST = path.join(ROOT, "AzaathUI", "Media", "Tutorial");
const PREVIEW = path.join(__dirname, "blp-preview");
fs.mkdirSync(DST, { recursive: true });
fs.mkdirSync(PREVIEW, { recursive: true });

let total = 0;
for (const file of fs.readdirSync(SRC).filter((f) => f.endsWith(".tga")).sort()) {
  const img = readTGA(path.join(SRC, file));
  const out = path.join(DST, file.replace(/\.tga$/, ".blp"));
  writeBLP(out, img, { alpha: false });
  const size = fs.statSync(out).size;
  total += size;
  // previa do BLP real (comprime/descomprime) para conferir a qualidade
  writePNG(path.join(PREVIEW, file.replace(/\.tga$/, ".png")), readBLP(out));
  console.log(file.replace(/\.tga$/, ""), img.w + "x" + img.h, Math.round(size / 1024) + " KB");
}
console.log("total", (total / 1024 / 1024).toFixed(2), "MB em", DST);
