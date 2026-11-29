// Empacota os TGA 2048x1024 em BLP2 (DXT1 + mipmaps) dentro do addon.
// Uso: node tools/map-extract/dungeon-art-hd-pack.js
const fs = require("fs");
const path = require("path");
const { readTGA, writeBLP } = require("./imagecodec.js");

const ROOT = path.resolve(__dirname, "../..");
const SRC = path.join(ROOT, "concept-dungeons", "artdump", "hd");
const DST = path.join(ROOT, "AzaathUI", "Media", "Sheet", "DungeonArt");
fs.mkdirSync(DST, { recursive: true });

const list = JSON.parse(fs.readFileSync(path.join(SRC, "pack.json"), "utf8"));
let total = 0;
for (const e of list) {
  const img = readTGA(path.join(SRC, e.slug + ".tga"));
  const file = path.join(DST, e.slug + ".blp");
  writeBLP(file, img, { alpha: false });
  const size = fs.statSync(file).size;
  total += size;
  console.log(e.slug, img.w + "x" + img.h, Math.round(size / 1024) + " KB");
}
console.log("total", (total / 1024 / 1024).toFixed(1), "MB em", list.length, "arquivos em", DST);
