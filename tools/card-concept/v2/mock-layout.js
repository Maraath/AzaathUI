// Prévia do layout que o Panel.lua monta sobre a arte real (TalentBG.tga),
// repetindo as mesmas regras: emblema encolhe primeiro, fonte depois.
// Uso: node tools/card-concept/v2/mock-layout.js
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const { readPNG } = require("../../grimoire-concept/png");

const FONTS = path.join(__dirname, "..", "..", "..", "AzaathUI", "Media", "Fonts");
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const f = (n) => "file:///" + path.join(FONTS, n).replace(/\\/g, "/");
const url = (n) => "file:///" + path.join(__dirname, n).replace(/\\/g, "/");

const CASES = {
  normal: {
    plaque: "PROTEÇÃO · CÍRCULO I", name: "INTELECTO DIVINO", state: "PRONTO PARA INFUNDIR",
    tone: "#8ce9ff", rank: 0, max: 5, staged: 0, base: 0,
    kind: "PASSIVA", cost: "1 ESSÊNCIA",
    effLab: "EFEITO ATUAL",
    effect: "Ao infundir: Aumenta em <b>2%</b> o seu <b>Intelecto</b> total.",
    nextLab: "PRÓXIMO GRAU", next: "Sobe para <b>4%</b> de Intelecto total.",
    hint: "CLIQUE ESQUERDO INFUNDE · DIREITO DEVOLVE 1 PONTO",
    btn: "INFUNDIR  +1", btnTone: "cyan", ghostSeal: "SELAR INFUSÃO",
  },
  longo: {
    plaque: "SAGRADO · CÍRCULO II", name: "ESCUDO DIVINO", state: "PRONTO PARA INFUNDIR   +1 NA PRÉVIA",
    tone: "#8ce9ff", rank: 3, max: 5, staged: 1, base: 2,
    kind: "ATIVA", cost: "1 ESSÊNCIA",
    effLab: "EFEITO · GRAU 3",
    effect: "Reduz em <b>6%</b> o dano recebido por <b>8 s</b>. Enquanto durar, cada golpe recebido devolve <b>2%</b> de mana e reduz em <b>1 s</b> o tempo de recarga das suas curas. Não acumula com outros efeitos de redução de dano de mesma fonte.",
    nextLab: "PRÓXIMO GRAU",
    next: "O dano reduzido sobe para <b>8%</b> e a devolução de mana para <b>3%</b> por golpe recebido.",
    hint: "CLIQUE ESQUERDO INFUNDE · DIREITO DEVOLVE 1 PONTO",
    btn: "INFUNDIR  +1", btnTone: "cyan", ghostSeal: "SELAR INFUSÃO (1)",
  },
  bloqueado: {
    plaque: "RETRIBUIÇÃO · CÍRCULO IV", name: "IRA DIVINA", state: "BLOQUEADO",
    tone: "#ff9d8d", rank: 0, max: 3, staged: 0, base: 0,
    kind: "ATIVA", cost: "1 ESSÊNCIA",
    effLab: "EFEITO",
    effect: "Cada acerto crítico acumula <b>1</b> de Fúria e dá <b>3%</b> de dano sagrado por <b>10 s</b>.",
    reqLab: "REQUISITOS",
    req: "Gaste mais <b>20 pontos</b> em Retribuição nos círculos anteriores (precisa de 20, tem 0).\nPrecisa de <b>Selo de Comando</b> no grau máximo (0/1).",
    hint: "CUMPRA OS REQUISITOS PARA LIBERAR ESTE TALENTE",
    btn: "BLOQUEADO", btnTone: "off", ghostSeal: "SELAR INFUSÃO",
  },
};

function html(c) {
  return `<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><style>
@font-face{font-family:cinzel;src:url("${f("Cinzel-Regular.ttf")}")}
@font-face{font-family:cinzelB;src:url("${f("Cinzel-Bold.ttf")}")}
@font-face{font-family:seg;src:url("${f("SegoeUI-Regular.ttf")}")}
*{margin:0;padding:0;box-sizing:border-box}
body{width:300px;height:577px;background:transparent;font-family:seg;-webkit-font-smoothing:antialiased}
.card{position:relative;width:300px;height:577px}
.bg{position:absolute;left:0;top:0;width:300px;height:599px}
.k{position:absolute;left:0;right:0;text-align:center;font-family:cinzel;color:#e6cf9a;font-size:9.5px;
  letter-spacing:2.1px;white-space:nowrap}
.n{position:absolute;left:14px;right:14px;text-align:center;font-family:cinzelB;color:#f2f6fb;font-size:19px;
  letter-spacing:.4px;text-shadow:0 1px 1px #000,0 0 14px rgba(150,220,255,.3)}
.s{position:absolute;left:0;right:0;text-align:center;font-family:cinzel;font-size:8.6px;letter-spacing:2.1px;white-space:nowrap}
.emb{position:absolute;border-radius:50%}
.rlab{position:absolute;left:124px;font-family:cinzel;font-size:8px;letter-spacing:2px;color:#94a6b8}
.rnum{position:absolute;left:124px;font-family:cinzelB;font-size:23px;color:#f4dfae;line-height:26px}
.pips{position:absolute;left:124px;top:222px;display:flex;gap:7px;height:12px;align-items:center}
.pip{width:10px;height:10px;transform:rotate(45deg)}
.kind{position:absolute;left:124px;font-family:cinzel;font-size:8px;letter-spacing:1.6px;color:#f4dfae}
.cost{position:absolute;font-family:cinzel;font-size:7.4px;letter-spacing:1.2px;color:#94a6b8}
.eff{position:absolute;left:16px;right:18px;padding-left:13px}
.bar{position:absolute;left:0;width:2px;border-radius:1px}
.lab{font-family:cinzel;font-size:8px;letter-spacing:2px;margin-bottom:4px}
.body{font-size:14px;line-height:20px;color:#dde8f4;letter-spacing:.1px}
.body b{color:#f4dfae}
.rule{height:8px;margin:9px 0 2px;background:
  linear-gradient(90deg,transparent,rgba(150,200,230,.5) 15%,rgba(150,200,230,.5) 85%,transparent) center/100% 1px no-repeat}
.hint{position:absolute;left:16px;right:18px;top:470px;text-align:center;font-family:cinzel;font-size:8px;letter-spacing:.2px;color:#8c9eb0}
.btn{position:absolute;left:16px;top:486px;width:268px;height:47px;background-size:100% 100%;
  display:flex;align-items:center;justify-content:center;font-family:cinzelB;font-size:12.5px;letter-spacing:1.9px;color:#eafcff}
.ghosts{position:absolute;left:16px;right:16px;top:543px;display:flex;border-top:1px solid rgba(150,200,230,.2)}
.ghost{flex:1;text-align:center;padding:6px 0;font-family:cinzel;font-size:8.8px;letter-spacing:1.7px;color:#9aacbd}
.ghost.seal{color:#bcd6e4}
.req{width:271px;margin:9px 0 8px -9px;padding:8px 10px 9px;box-sizing:border-box;border-radius:3px;
  background:rgba(51,14,17,.86);border:1px solid rgba(242,128,107,.32)}
.reqLab{font-family:cinzel;font-size:8px;letter-spacing:2px;color:#ff9d8d;margin-bottom:4px}
.reqBody{font-size:12.5px;line-height:16.5px;color:#ffd0c6;white-space:pre-line}
</style></head><body>
<div class="card" id="card">
  <img class="bg" src="${url("preview/TalentBG.png")}">
  <div class="k" id="plaque" style="top:103px">${c.plaque}</div>
  <div class="n" id="name" style="top:120px">${c.name}</div>
  <div class="s" id="state" style="top:158px;color:${c.tone};text-shadow:0 0 10px currentColor">${c.state}</div>
  <div class="emb" id="emb"></div>
  <div class="rlab" id="rlab" style="top:180px">G R A U</div>
  <div class="rnum" id="rnum" style="top:192px">${c.rank}<span id="rmax" style="font-family:cinzel;font-size:12px;color:#94a6b8"></span></div>
  <div class="pips" id="pips"></div>
  <div class="kind" id="kind" style="top:236px">${c.kind}</div>
  <div class="cost" id="cost" style="top:238px">CUSTO ${c.cost}</div>
  <div class="eff" id="eff">
    <div class="lab" id="effLab" style="color:${c.tone}"></div>
    <div class="body" id="desc"></div>
    <div id="nextWrap" style="display:none">
      <div class="rule"></div>
      <div class="lab" id="nextLab" style="color:#8ce9ff"></div>
      <div class="body" id="next"></div>
    </div>
    <div id="reqWrap" style="display:none" class="req">
      <div class="reqLab">REQUISITOS</div>
      <div class="reqBody" id="reqBody"></div>
    </div>
  </div>
  <div class="hint" id="hint"></div>
  <div class="btn" id="btn">${c.btn}</div>
  <div class="ghosts"><div class="ghost">PURIFICAR FLUXO</div><div class="ghost seal" id="seal">${c.ghostSeal}</div></div>
</div>
<script>
const c = ${JSON.stringify(c)};
const $ = (id) => document.getElementById(id);
// espelho do LayoutCard do Panel.lua
const HERO_TOP = 177, FLOOR = 73, HINT_Y = 470, EFF_W = 258;
function pips() {
  const box = $("pips"); box.innerHTML = "";
  for (let i = 1; i <= c.max; i++) {
    const p = document.createElement("i"); p.className = "pip";
    const lit = i <= c.rank, staged = lit && i > c.base;
    p.style.border = "1px solid " + (lit ? (staged ? "#a8f0ff" : "#f3d79c") : (i === c.rank + 1 ? "rgba(140,232,255,.6)" : "rgba(214,184,120,.45)"));
    p.style.borderStyle = (!lit && i === c.rank + 1) ? "dashed" : "solid";
    p.style.transform = "rotate(45deg)";
    p.style.background = lit ? (staged ? "linear-gradient(135deg,#d8faff,#5ec9f0)" : "linear-gradient(135deg,#ffeec4,#d8ab5f)")
      : (i === c.rank + 1 ? "rgba(30,70,92,.35)" : "rgba(20,32,46,.75)");
    p.style.boxShadow = lit ? "0 0 8px " + (staged ? "rgba(120,230,255,.85)" : "rgba(255,205,120,.8)") : "none";
    box.appendChild(p);
  }
}
$("rmax").textContent = "/" + c.max;
$("effLab").textContent = c.effLab.toUpperCase();
$("desc").innerHTML = c.effect;
if (c.next) { $("nextWrap").style.display = "block"; $("nextLab").textContent = c.nextLab; $("next").innerHTML = c.next; }
$("hint").textContent = c.hint;
$("cost").style.left = (124 + 13 + $("kind").getBoundingClientRect().width) + "px";
if (c.req) {
  $("reqWrap").style.display = "block";
  $("reqBody").innerHTML = c.req;
}
pips();
// espera as fontes carregarem antes de medir (no jogo a métrica já está pronta)
document.fonts.ready.then(function () {
const steps = [1, .93, .86, .79, .72, .66];
let size = 14, effTop = 0, avail = 0, iconS = 1, fit = false;
const eff = $("eff");
function measure() {
  eff.style.top = effTop + "px";
  document.querySelectorAll("#eff .body").forEach(function (el) {
    el.style.fontSize = size + "px";
    el.style.lineHeight = Math.round(size * 1.43) + "px";
  });
  const rb = document.querySelector("#eff .reqBody");
  if (rb) {
    const rs = Math.max(11.5, size - 1.5);
    rb.style.fontSize = rs + "px";
    rb.style.lineHeight = Math.round(rs * 1.34) + "px";
  }
  document.querySelectorAll("#eff .lab").forEach(function (el) {
    el.style.fontSize = Math.max(7, size - 6) + "px";
  });
  return eff.getBoundingClientRect().height;
}
for (const s of steps) {
  iconS = s;
  const box = Math.max(52 * s * 1.885, FLOOR);
  effTop = HERO_TOP + box + 8;
  avail = HINT_Y - 14 - effTop;
  if (measure() <= avail) { fit = true; break; }
}
while (size > 11.5 && !fit) {
  size -= 0.5;
  if (measure() <= avail) fit = true;
}
const d = 52 * iconS, box = Math.max(d * 1.885, FLOOR);
const emb = $("emb");
emb.style.width = box + "px"; emb.style.height = box + "px";
emb.style.left = (63 - box / 2) + "px";
emb.style.top = (HERO_TOP + Math.max(box, FLOOR) / 2 - box / 2) + "px";
emb.style.background = "radial-gradient(circle,rgba(255,190,110,.35),rgba(150,210,255,.10) 55%,transparent 72%)";
emb.innerHTML = '<div style="position:absolute;left:50%;top:50%;width:' + d + 'px;height:' + d + 'px;margin:' +
  (-d / 2) + 'px 0 0 ' + (-d / 2) + 'px;border-radius:50%;background:radial-gradient(circle at 40% 35%,#ffd8a8,#c98a4a 60%,#5a3418);' +
  'box-shadow:0 0 0 1px rgba(240,210,160,.85),0 0 14px rgba(255,190,110,.45)"></div>';
const effH = measure();
const bar = document.createElement("i");
bar.style.cssText = "position:absolute;left:16px;top:" + (effTop + 6) + "px;width:2px;height:" + Math.max(30, effH - 4) +
  "px;background:linear-gradient(180deg,transparent," + c.tone + " 18%," + c.tone + " 82%,transparent);box-shadow:0 0 8px " + c.tone + ";opacity:.7";
$("card").appendChild(bar);
const cyEnd = effTop + effH;
const tailTop = cyEnd + 12, tailBottom = HINT_Y - 18;
if (tailBottom - tailTop > 18) {
  const t = document.createElement("i");
  t.style.cssText = "position:absolute;left:150px;width:1px;top:" + tailTop + "px;height:" + (tailBottom - tailTop) +
    "px;background:linear-gradient(180deg,rgba(150,205,235,.55),rgba(150,205,235,.10) 60%,transparent);opacity:.75";
  $("card").appendChild(t);
  const dia = document.createElement("i");
  dia.style.cssText = "position:absolute;left:147.5px;top:" + (tailTop - 4.5) + "px;width:6px;height:6px;transform:rotate(45deg);" +
    "border:1px solid rgba(216,184,120,.6);background:#0a1522";
  $("card").appendChild(dia);
}
$("btn").style.background = "url('" + ${JSON.stringify(url("preview/TalentBtn.png"))} + "') no-repeat 0 0";
$("btn").style.backgroundSize = "268px 268px";
$("btn").style.backgroundPosition = c.btnTone === "cyan" ? "0 0" : (c.btnTone === "gold" ? "0 -66.5px" : "0 -133px");
document.title = JSON.stringify({ iconS, size, effH, avail, fit });
});
</script></body></html>`;
}

for (const [k, c] of Object.entries(CASES)) {
  const hf = path.join(__dirname, "preview", "mock-" + k + ".html");
  fs.writeFileSync(hf, html(c), "utf8");
  const out = path.join(__dirname, "preview", "mock-" + k + ".png");
  spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=2",
    "--default-background-color=00000000", "--allow-file-access-from-files",
    "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge-v2"),
    "--window-size=300,577", "--virtual-time-budget=5000", "--screenshot=" + out,
    "file:///" + hf.replace(/\\/g, "/")], { stdio: "ignore" });
  console.log(k, fs.existsSync(out));
}
