// Comparativo "antes x depois" da aba de Talentos: o print do jogo e a arte
// conceitual lado a lado, mais os tamanhos de texto que mudaram.
// Uso: node tools/talents-concept/compare.js   (precisa do reimagine.js antes)
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const I = require("../sheet-concept/img");
const { readPNG } = require("../grimoire-concept/png");

const ROOT = path.join(__dirname, "..", "..");
const OUT = path.join(__dirname, "preview", "reimagined");
const FONTS = path.join(ROOT, "AzaathUI", "Media", "Fonts");
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const W = 2560, H = 1100;

const before = readPNG(path.join(OUT, "shot.png"));
const after = readPNG(path.join(OUT, "talentos-reimaginado.png"));
I.writePNG(path.join(OUT, "cmp-antes.png"), I.resize(before, 1180, 660));
I.writePNG(path.join(OUT, "cmp-depois.png"), I.resize(after, 1180, 664));

const f = (p) => "file:///" + path.join(OUT, p).replace(/\\/g, "/");
const font = (n) => "file:///" + path.join(FONTS, n).replace(/\\/g, "/");

const card = (k, v0, v1, txt) => `<div class="card">
  <div class="k">${k}</div>
  <div class="v"><span class="a">${v0}</span><span class="ar">→</span><span class="b">${v1}</span></div>
  <div class="t">${txt}</div>
</div>`;

const html = `<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><style>
@font-face{font-family:cinzelB;src:url("${font("Cinzel-Bold.ttf")}")}
@font-face{font-family:cinzelR;src:url("${font("Cinzel-Regular.ttf")}")}
@font-face{font-family:segoe;src:url("${font("SegoeUI-Regular.ttf")}")}
*{margin:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#05080d;font-synthesis:none;
  -webkit-font-smoothing:antialiased}
body{background:
  radial-gradient(ellipse at 50% 0%, rgba(30,90,160,.18), rgba(0,0,0,0) 55%),
  radial-gradient(ellipse at 12% 90%, rgba(255,150,60,.08), rgba(0,0,0,0) 50%), #05080d}
.wrap{position:absolute;inset:0;padding:44px 60px}
.head{display:flex;justify-content:space-between;align-items:flex-end;border-bottom:1px solid rgba(120,190,255,.16);padding-bottom:18px}
h1{font-family:cinzelB;font-size:34px;letter-spacing:3px;color:#EEF4FF;font-weight:400}
h1 span{color:#F0D08A}
.sub{font-family:segoe;font-size:17px;color:#8FA4BA;margin-top:6px;letter-spacing:.4px}
.tag{font-family:cinzelR;font-size:15px;letter-spacing:3.4px;color:#7E93AA}
.row{display:flex;gap:40px;margin-top:34px}
.col{width:1180px}
.cap{display:flex;align-items:center;gap:14px;margin-bottom:12px}
.cap b{font-family:cinzelB;font-size:20px;letter-spacing:3px;color:#DCE8F6;font-weight:400}
.cap i{font-family:segoe;font-size:15px;color:#8298AE;font-style:normal}
.pill{font-family:cinzelB;font-size:12px;letter-spacing:2px;padding:5px 12px;border-radius:2px}
.pill.a{color:#E8A08A;border:1px solid rgba(220,120,90,.4);background:rgba(120,40,30,.18)}
.pill.b{color:#8FE6C0;border:1px solid rgba(90,220,170,.4);background:rgba(20,90,70,.18)}
.shot{width:1180px;border:1px solid rgba(120,190,255,.18);border-radius:4px;display:block;
  box-shadow:0 20px 60px rgba(0,0,0,.6)}
.cards{display:flex;gap:26px;margin-top:30px}
.card{flex:1;padding:20px 24px;border:1px solid rgba(120,190,255,.14);border-radius:5px;
  background:linear-gradient(180deg, rgba(12,24,40,.6), rgba(6,12,22,.35))}
.card .k{font-family:cinzelR;font-size:13px;letter-spacing:3px;color:#7E93AA}
.card .v{margin-top:10px;font-family:cinzelB;font-size:38px;color:#EEF4FF;display:flex;align-items:baseline;gap:14px}
.card .v .a{color:#8A6A5A;font-size:28px}
.card .v .ar{color:#5C6E82;font-size:22px}
.card .v .b{color:#F0D08A}
.card .t{margin-top:8px;font-family:segoe;font-size:15px;color:#8298AE;line-height:1.35}
</style></head><body><div class="wrap">
  <div class="head">
    <div>
      <h1>CRISOL DE AZAATH <span>· ANTES E DEPOIS</span></h1>
      <div class="sub">Aba de Talentos — legibilidade, hierarquia e os três caminhos de poder</div>
    </div>
    <div class="tag">CONCEITO · 2560 × 1440</div>
  </div>
  <div class="row">
    <div class="col">
      <div class="cap"><span class="pill a">ANTES</span><b>COMO ESTÁ HOJE</b><i>1535 × 858 (print do jogo)</i></div>
      <img class="shot" src="${f("cmp-antes.png")}">
    </div>
    <div class="col">
      <div class="cap"><span class="pill b">DEPOIS</span><b>PROPOSTA</b><i>2560 × 1440 (arte conceitual)</i></div>
      <img class="shot" src="${f("cmp-depois.png")}">
    </div>
  </div>
  <div class="cards">
    ${card("DESCRIÇÃO DO TALENTO", "11 px", "26 px", "Texto à esquerda, entrelinha 1,5 e até 42 caracteres por linha.")}
    ${card("NOME DO TALENTO NO NÓ", "—", "16 px", "Todo medalhão passa a ter nome, grau e estado legíveis.")}
    ${card("PONTOS E REQUISITO", "9 px", "19 px", "Requisito em verde/âmbar e custo em etiqueta própria.")}
  </div>
</div></body></html>`;

fs.writeFileSync(path.join(OUT, "comparativo.html"), html, "utf8");
const shot = path.join(OUT, "comparativo-antes-depois.png");
spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
  "--allow-file-access-from-files", "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge"),
  "--window-size=" + W + "," + H, "--virtual-time-budget=9000",
  "--screenshot=" + shot, "file:///" + path.join(OUT, "comparativo.html").replace(/\\/g, "/")], { stdio: "ignore" });
console.log(shot, fs.existsSync(shot));
