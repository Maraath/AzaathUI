// Gera as texturas clássicas quentes (bronze/ouro e grifos castanhos) da barra Blizzard
// a partir dos esculpidos originais do CASC local (Interface\MainMenuBar e Buttons).
// Saída em AzaathUI\Media\ActionBar\Blizz*.tga (32-bit BGRA sem perda por compressão DXT).
"use strict";
const fs = require("fs");
const path = require("path");
const { openCasc } = require("../map-extract/casc.js");
const { readBLP, writeTGA, writePNG, makeImage } = require("../map-extract/imagecodec.js");

const OUT_DIR = path.resolve(__dirname, "../../AzaathUI/Media/ActionBar");
const TMP_BLP = path.join(OUT_DIR, "_tmp_blizz.blp");
const PREVIEW_DIR = process.env.PREVIEW_DIR || null;

function readCascImage(casc, relPath) {
  const fid = casc.fidOf(relPath);
  if (!fid) throw new Error("Missing CASC path: " + relPath);
  const buf = casc.readFid(fid);
  if (!buf) throw new Error("Unreadable CASC fid: " + fid);
  fs.writeFileSync(TMP_BLP, buf);
  const img = readBLP(TMP_BLP);
  fs.unlinkSync(TMP_BLP);
  return img;
}

function clamp(v) { return v < 0 ? 0 : (v > 255 ? 255 : Math.round(v)); }

// Grifo clássico marrom/bronze quente mantendo olhos dourados e sombras ricas
function gradeGryphon(src) {
  const out = makeImage(src.w, src.h);
  for (let i = 0; i < src.data.length; i += 4) {
    const r = src.data[i], g = src.data[i + 1], b = src.data[i + 2], a = src.data[i + 3];
    if (a === 0) continue;
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    const chroma = Math.max(r, g, b) - Math.min(r, g, b);
    // Preserva os olhos alaranjados/âmbar
    if (chroma > 28 && r > b) {
      out.data[i] = clamp(r * 1.15);
      out.data[i + 1] = clamp(g * 1.05);
      out.data[i + 2] = clamp(b * 0.70);
    } else {
      const t = Math.pow(lum, 0.88);
      // Tom castanho-dourado quente idêntico ao grifo clássico da imagem 2
      out.data[i]     = clamp(255 * Math.min(1, t * 1.24 + 0.04));
      out.data[i + 1] = clamp(255 * Math.min(1, t * 0.74 + 0.015));
      out.data[i + 2] = clamp(255 * Math.min(1, t * 0.36));
    }
    out.data[i + 3] = a;
  }
  return out;
}

// Pedra e bronze antigos para molduras da barra e bordas dos slots
function gradeBronzeFrame(src, boostMid) {
  const out = makeImage(src.w, src.h);
  for (let i = 0; i < src.data.length; i += 4) {
    const r = src.data[i], g = src.data[i + 1], b = src.data[i + 2], a = src.data[i + 3];
    if (a === 0) continue;
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    const t = Math.pow(lum, boostMid ? 0.82 : 0.90);
    out.data[i]     = clamp(255 * Math.min(1, t * 1.18 + 0.02));
    out.data[i + 1] = clamp(255 * Math.min(1, t * 0.93 + 0.01));
    out.data[i + 2] = clamp(255 * Math.min(1, t * 0.54));
    out.data[i + 3] = a;
  }
  return out;
}

// Extrai o quadrado de um slot vazio (asa esculpida) de UI-MainMenuBar-Dwarf (row 3 slot 0)
function extractWingSlot(barImg) {
  // Em ui-mainmenubar-dwarf (256x256): row 4 tem slots 36x36 com miolo da asa em x=[9..40], y=[218..249]
  const out = makeImage(64, 64);
  const sx0 = 9, sy0 = 218, sw = 31, sh = 31;
  for (let y = 0; y < 64; y++) {
    const sy = Math.min(barImg.h - 1, sy0 + Math.floor((y / 64) * sh));
    for (let x = 0; x < 64; x++) {
      const sx = Math.min(barImg.w - 1, sx0 + Math.floor((x / 64) * sw));
      const si = (sy * barImg.w + sx) * 4;
      const di = (y * 64 + x) * 4;
      const lum = (0.299 * barImg.data[si] + 0.587 * barImg.data[si + 1] + 0.114 * barImg.data[si + 2]) / 255;
      const t = Math.pow(lum, 0.72);
      out.data[di]     = clamp(255 * Math.min(1, t * 1.15 + 0.03));
      out.data[di + 1] = clamp(255 * Math.min(1, t * 0.90 + 0.02));
      out.data[di + 2] = clamp(255 * Math.min(1, t * 0.56 + 0.01));
      out.data[di + 3] = 245;
    }
  }
  return out;
}

// Slot vazio translúcido para barras 2..4 (preserva transparência para enxergar o fundo)
function makeTranslucentEmptySlot(qsImg) {
  const out = makeImage(qsImg.w, qsImg.h);
  for (let i = 0; i < qsImg.data.length; i += 4) {
    const r = qsImg.data[i], g = qsImg.data[i + 1], b = qsImg.data[i + 2], a = qsImg.data[i + 3];
    if (a === 0) continue;
    const lum = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    out.data[i]     = clamp(r * 0.90);
    out.data[i + 1] = clamp(g * 0.84);
    out.data[i + 2] = clamp(b * 0.74);
    // Miolo mais translúcido (~38% opaco) para combinar com a Barra 2 oficial da Blizzard
    out.data[i + 3] = lum < 0.22 ? Math.min(a, 96) : a;
  }
  return out;
}

(async () => {
  const casc = await openCasc("C:/Program Files (x86)/World of Warcraft");
  const dwarfBar    = readCascImage(casc, "interface/mainmenubar/ui-mainmenubar-dwarf.blp");
  const dwarfGryph  = readCascImage(casc, "interface/mainmenubar/ui-mainmenubar-endcap-dwarf.blp");
  const quickslot   = readCascImage(casc, "interface/buttons/ui-quickslot.blp");
  const quickslot2  = readCascImage(casc, "interface/buttons/ui-quickslot2.blp");

  const assets = {
    "BlizzGryphon.tga":    gradeGryphon(dwarfGryph),
    "BlizzBarFrame.tga":   gradeBronzeFrame(dwarfBar, true),
    "BlizzWingSlot.tga":   extractWingSlot(dwarfBar),
    "BlizzEmptySlot.tga":  makeTranslucentEmptySlot(quickslot),
    "BlizzSlotBorder.tga": gradeBronzeFrame(quickslot2, true),
  };

  for (const [name, img] of Object.entries(assets)) {
    writeTGA(path.join(OUT_DIR, name), img);
    if (PREVIEW_DIR) {
      writePNG(path.join(PREVIEW_DIR, name.replace(".tga", ".png")), img);
    }
    console.log("Generated", name, img.w + "x" + img.h);
  }
})().catch((e) => { console.error(e); process.exit(1); });
