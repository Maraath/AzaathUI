// Gera a arte HD das masmorras: le a arte do cliente (CASC), recorta a area util quando e o
// botao do Diario (que tem moldura) e grava PNG 256x128 + manifesto. A ampliacao para 512x256
// e feita por dungeon-art-hd.py e a embalagem em BLP por dungeon-art-hd-pack.js.
const fs = require("fs");
const path = require("path");
const { openCasc } = require("./casc.js");
const { readBLP, writePNG } = require("./imagecodec.js");

const ROOT = path.resolve(__dirname, "../..");
const OUT = path.join(ROOT, "concept-dungeons", "artdump");
const ART = JSON.parse(fs.readFileSync(path.join(__dirname, "dungeon-art.json"), "utf8"));
const ALIAS = [
  [/^scarletmonastery/, "scarletmonastery"], [/^diremaul/, "diremaul"], [/blackrockspire$/, "blackrockspire"],
  [/^templeofatalhakkar$/, "sunkentemple"], [/^stockade$/, "thestockade"], [/^onyxiaslair$/, "onyxia"],
  [/^hyjalsummit$/, "hyjalpast"],
];
function slugOf(name) {
  let k = String(name).toLowerCase().replace(/^the /, "").replace(/[^a-z0-9]/g, "");
  for (const [re, to] of ALIAS) if (re.test(k)) { k = to; break; }
  return k;
}
function artFor(name) {
  const k = slugOf(name);
  const find = (tab) => (tab[k] ? k : Object.keys(tab).find((x) => k.length > 5 && x.startsWith(k)));
  const lfg = find(ART.lfg), ej = find(ART.ej);
  return { slug: k, lfg: lfg && ART.lfg[lfg], ej: ej && ART.ej[ej] };
}

(async () => {
  const casc = await openCasc("C:/Program Files (x86)/World of Warcraft", "wowf");
  fs.mkdirSync(OUT, { recursive: true });
  const raw = fs.readFileSync(path.join(ROOT, "AzaathUI/Data/Quests/Dungeons.lua"), "utf8");
  const body = raw.slice(raw.indexOf("[[") + 2, raw.lastIndexOf("]]"));
  const seen = new Map();
  const manifest = [];
  const tmp = path.join(OUT, "_tmp.blp");
  for (const line of body.split("\n")) {
    if (!line.startsWith("D\t")) continue;
    const name = line.split("\t")[1];
    const a = artFor(name);
    if (seen.has(a.slug)) continue;
    const kind = a.lfg ? "lfg" : (a.ej ? "ej" : "default");
    const fid = kind === "lfg" ? a.lfg : (kind === "ej" ? a.ej : ART.ej.default);
    const buf = casc.readFid(fid);
    if (!buf) { console.log("sem bytes:", name); continue; }
    fs.writeFileSync(tmp, buf);
    const img = readBLP(tmp);
    writePNG(path.join(OUT, a.slug + ".png"), img);
    seen.set(a.slug, true);
    manifest.push({
      slug: a.slug, name, kind, fid,
      crop: kind === "lfg" ? [0, 0, 1, 1] : [0, 0, 0.68359375, 0.7421875],
    });
  }
  fs.unlinkSync(tmp);
  // default
  const d = casc.readFid(ART.ej.default);
  fs.writeFileSync(tmp, d);
  const di = readBLP(tmp);
  writePNG(path.join(OUT, "default.png"), di);
  fs.unlinkSync(tmp);
  manifest.push({ slug: "default", name: "(padrao)", kind: "default", fid: ART.ej.default, crop: [0, 0, 0.68359375, 0.7421875] });
  fs.writeFileSync(path.join(OUT, "manifest.json"), JSON.stringify(manifest, null, 1));
  console.log("artes:", manifest.length);
})();
