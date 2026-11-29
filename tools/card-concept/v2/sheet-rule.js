// Folha da regra do emblema: texto curto mantém o ícone cheio; texto longo
// encolhe o ícone para o corpo continuar legível.
// Uso: node tools/card-concept/v2/sheet-rule.js
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");

const FONTS = path.join(__dirname, "..", "..", "..", "AzaathUI", "Media", "Fonts");
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const f = (n) => "file:///" + path.join(FONTS, n).replace(/\\/g, "/");
const img = (n) => "file:///" + path.join(__dirname, "preview", n).replace(/\\/g, "/");

const CW = 300, CH = 577, GAP = 46;
const W = 40 * 2 + CW * 2 + GAP, H = 190 + CH + 140;
const html = `<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><style>
@font-face{font-family:cinzel;src:url("${f("Cinzel-Regular.ttf")}")}
@font-face{font-family:cinzelB;src:url("${f("Cinzel-Bold.ttf")}")}
@font-face{font-family:seg;src:url("${f("SegoeUI-Regular.ttf")}")}
*{margin:0;padding:0;box-sizing:border-box}
body{width:${W}px;height:${H}px;background:
  radial-gradient(80% 60% at 50% -10%,rgba(56,110,150,.16),transparent 60%),linear-gradient(180deg,#070d15,#04080d);
  color:#dbe6f2;font-family:seg}
.kick{font-family:cinzel;font-size:11px;letter-spacing:3.4px;color:#c9a86a}
.h1{font-family:cinzelB;font-size:25px;letter-spacing:1.4px;color:#f3f8fe;margin-top:4px}
.sub{font-size:12.5px;color:#8ea3b6;margin-top:6px;line-height:18px}
.cap{font-family:cinzel;font-size:10px;letter-spacing:2px;color:#d9c08a;text-align:center;margin-top:14px}
.cap2{font-size:11px;color:#8ea3b6;text-align:center;line-height:15px;margin-top:5px}
</style></head><body>
<div style="padding:32px 40px 0">
  <div class="kick">CARD DE DETALHES · REGRA DO EMBLEMA</div>
  <div class="h1">TEXTO LONGO ENCOLHE O ÍCONE, NUNCA A LEITURA</div>
  <div class="sub">O corpo começa em 14 px. Se a descrição não couber, o emblema desce em degraus (52 → 34 px) e libera até 25 px de altura. Só depois de esgotar isso a fonte cede, e no máximo até 11,5 px.</div>
</div>
<div style="position:absolute;left:40px;top:190px;width:${CW}px">
  <img src="${img("mock-normal.png")}" style="display:block;width:${CW}px;height:${CH}px">
  <div class="cap" style="color:#a9dcd8">DESCRIÇÃO CURTA</div>
  <div class="cap2">Emblema cheio (52 px) e corpo em 14 px,<br>como na arte conceitual</div>
</div>
<div style="position:absolute;left:${40 + CW + GAP}px;top:190px;width:${CW}px">
  <img src="${img("mock-longo.png")}" style="display:block;width:${CW}px;height:${CH}px">
  <div class="cap" style="color:#ffcf8a">DESCRIÇÃO LONGA</div>
  <div class="cap2">Emblema em 34 px, bloco do efeito sobe 25 px<br>e o texto só desce para 12 px no fim</div>
</div>
</body></html>`;

const hf = path.join(__dirname, "preview", "regra.html");
fs.writeFileSync(hf, html, "utf8");
const out = path.join(__dirname, "v2-regra.png");
spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=2",
  "--allow-file-access-from-files", "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge-v2"),
  "--window-size=" + W + "," + H, "--virtual-time-budget=5000", "--screenshot=" + out,
  "file:///" + hf.replace(/\\/g, "/")], { stdio: "ignore" });
console.log(out, fs.existsSync(out));
