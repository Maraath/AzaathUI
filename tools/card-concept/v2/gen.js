// Proposta v2 do card de detalhes do talento (painel à direita do Crisol).
// Renderiza em HTML no Edge headless, em 2x, com fundo transparente.
// Uso: node tools/card-concept/v2/gen.js
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");

const ROOT = path.join(__dirname, "..", "..", "..");
const FONTS = path.join(ROOT, "AzaathUI", "Media", "Fonts");
const OUT = __dirname;
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";

const CARD_W = 300, CARD_H = 577;
const SCALE = 2;

const fontURL = (f) => "file:///" + path.join(FONTS, f).replace(/\\/g, "/");
const dataURL = (f) => "data:image/png;base64," + fs.readFileSync(f).toString("base64");

// ------------------------------------------------------------------ paleta
const GOLD = "#dcbb7c", GOLD_HI = "#f4dfae", CYAN = "#8ce9ff", CYAN_HI = "#d8f8ff";
const TEXT = "#dde8f4", MUTED = "#94a8bb", RED = "#ff9d8d";

// ------------------------------------------------------------------ runas
// glifos angulares curtos, desenhados em caixa 100x100
const RUNES = [
  "M50 8 L50 92 M28 34 L50 8 L72 34",
  "M22 14 L78 14 L22 86 L78 86",
  "M50 10 L50 90 M24 50 L76 50",
  "M26 88 L50 12 L74 88 M36 60 L64 60",
  "M50 12 L74 50 L50 88 L26 50 Z",
  "M26 20 L74 20 M26 20 L74 80 M26 80 L74 80",
  "M32 14 L32 86 M68 14 L68 86 M32 50 L68 50",
  "M50 14 L50 50 L80 50 M50 50 L20 50",
];

function runeRing(cx, cy, r, n, size, cls) {
  let s = "";
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2 - Math.PI / 2;
    const x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r;
    const rot = (a * 180) / Math.PI + 90;
    s += `<g transform="translate(${x.toFixed(2)} ${y.toFixed(2)}) rotate(${rot.toFixed(1)}) scale(${(size / 100).toFixed(4)}) translate(-50 -50)" class="rune ${cls || ""}">${pathFrom(RUNES[i % RUNES.length])}</g>`;
  }
  return s;
}
function pathFrom(d) {
  return `<path d="${d}" fill="none" stroke="currentColor" stroke-width="9" stroke-linecap="square"/>`;
}
function ticks(cx, cy, r0, r1, n, w = 1, cls = "") {
  let s = "";
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    const x0 = cx + Math.cos(a) * r0, y0 = cy + Math.sin(a) * r0;
    const x1 = cx + Math.cos(a) * r1, y1 = cy + Math.sin(a) * r1;
    s += `<line x1="${x0.toFixed(2)}" y1="${y0.toFixed(2)}" x2="${x1.toFixed(2)}" y2="${y1.toFixed(2)}" class="${cls}" stroke-width="${w}"/>`;
  }
  return s;
}

// ------------------------------------------------------------------ estados
const STATES = {
  pronto: {
    plaque: "PROTEÇÃO · CÍRCULO I",
    name: "INTELECTO DIVINO",
    state: "PRONTO PARA INFUNDIR",
    tone: "cyan",
    rank: 0, max: 5, staged: 0,
    kind: "PASSIVA",
    cost: "1 ESSÊNCIA",
    effectLab: "EFEITO ATUAL",
    effect: "Ao infundir, aumenta em <b>2%</b> o seu <b>Intelecto</b> total.",
    nextLab: "PRÓXIMO GRAU",
    next: "Sobe para <b>4%</b> de Intelecto total.",
    btn: "INFUNDIR  +1",
    btnTone: "cyan",
    ghost: ["PURIFICAR FLUXO", "SELAR INFUSÃO"],
  },
  progresso: {
    plaque: "SAGRADO · CÍRCULO II",
    name: "ESCUDO DIVINO",
    state: "PRONTO PARA INFUNDIR",
    tone: "cyan",
    rank: 3, max: 5, staged: 1,
    kind: "ATIVA",
    cost: "1 ESSÊNCIA",
    effectLab: "EFEITO · GRAU 3",
    effect: "Reduz em <b>6%</b> o dano recebido por <b>8&nbsp;s</b>. Enquanto durar, cada golpe recebido devolve <b>2%</b> de mana.",
    nextLab: "PRÓXIMO GRAU",
    next: "O dano reduzido sobe para <b>8%</b>.",
    btn: "INFUNDIR  +1",
    btnTone: "cyan",
    ghost: ["PURIFICAR FLUXO", "SELAR INFUSÃO (1)"],
  },
  bloqueado: {
    plaque: "RETRIBUIÇÃO · CÍRCULO IV",
    name: "IRA DIVINA",
    state: "BLOQUEADO",
    tone: "red",
    rank: 0, max: 3, staged: 0,
    kind: "ATIVA",
    cost: "1 ESSÊNCIA",
    effectLab: "EFEITO",
    effect: "Cada acerto crítico acumula <b>1</b> de Fúria e dá <b>3%</b> de dano sagrado por <b>10 s</b>.",
    reqLab: "REQUISITOS",
    req: ["Gaste mais <b>8 pontos</b> em Retribuição (tem 6).", "Precisa de <b>Cruzado</b> no grau máximo."],
    btn: "BLOQUEADO",
    btnTone: "off",
    hint: "cumpra os requisitos para liberar este talento",
    ghost: ["PURIFICAR FLUXO", "SELAR INFUSÃO"],
  },
  maximo: {
    plaque: "PROTEÇÃO · CÍRCULO III",
    name: "MARTELO DA JUSTIÇA",
    state: "GRAU MÁXIMO",
    tone: "gold",
    rank: 5, max: 5, staged: 0,
    kind: "PASSIVA",
    cost: "1 ESSÊNCIA",
    effectLab: "EFEITO · GRAU 5",
    effect: "Aumenta em <b>10%</b> o dano do seu <b>Martelo da Justiça</b> e faz o alvo queimar por <b>4 s</b>.",
    nextLab: "COMPLETO",
    next: "Todos os graus deste talento já foram infundidos.",
    btn: "GRAU MÁXIMO",
    btnTone: "gold",
    hint: "clique direito devolve 1 ponto",
    ghost: ["PURIFICAR FLUXO", "SELAR INFUSÃO"],
  },
};

// ------------------------------------------------------------------ HTML
function cardHTML(s, opts = {}) {
  const pips = [];
  for (let i = 1; i <= s.max; i++) {
    let cls = "pip";
    if (i <= s.rank) cls += " on" + (i > s.rank - s.staged ? " staged" : "");
    else if (i === s.rank + 1 && s.staged === 0 && s.tone !== "gold" && s.rank < s.max) cls += " next";
    if (s.tone === "gold" && i <= s.rank) cls += " gold";
    pips.push(`<i class="${cls}"></i>`);
  }

  const ghost = s.ghost.map((g, i) => {
    const on = (opts.ghostOn || 1) > i;
    return `<div class="ghost ${on ? "on" : ""} ${i === s.ghost.length - 1 ? "seal" : ""}">${g}</div>`;
  }).join("");

  const req = s.req
    ? `<div class="req"><div class="lab red">${s.reqLab}</div>${s.req.map((r) => `<p class="reqLine">${r}</p>`).join("")}</div>`
    : "";

  const next = s.next
    ? `<div class="rule"></div><div class="sec next"><div class="lab cyan">${s.nextLab}</div><p>${s.next}</p></div>`
    : "";

  const stateCls = s.tone === "red" ? "red" : s.tone === "gold" ? "gold" : "cyan";
  const staged = s.staged > 0 ? `<span class="staged">+${s.staged} na prévia</span>` : "";

  return `<div class="card ${opts.cls || ""}" data-state="${stateCls}">
  <div class="body">
    <div class="sheen"></div>
    <div class="rim"></div>
    <div class="rimIn"></div>
    <i class="cb tl"></i><i class="cb tr"></i><i class="cb bl"></i><i class="cb br"></i>
  </div>
  <img class="crown" src="${dataURL(path.join(OUT, "crown-src.png"))}">
  <div class="crownGlow"></div>

  <div class="plaque"><i class="ln l"></i><i class="d"></i>${s.plaque}<i class="d"></i><i class="ln r"></i></div>

  <div class="title"><span>${s.name}</span></div>

  <div class="state ${stateCls}">${s.state}${staged}</div>

  <div class="hero">
    <div class="emblem">
      <div class="rays"></div>
      <svg class="ring" viewBox="0 0 130 130">
        <circle cx="65" cy="65" r="60" class="c1"/>
        <circle cx="65" cy="65" r="43" class="c2"/>
        ${ticks(65, 65, 52, 59, 40, 0.7, "t")}
        ${runeRing(65, 65, 49.5, 10, 9, "rn")}
        <path d="M65 3 L74 14 L65 25 L56 14 Z" class="mk"/>
        <path d="M65 105 L74 116 L65 127 L56 116 Z" class="mk"/>
      </svg>
      <div class="glow"></div>
      <img class="icon" src="${dataURL(path.join(OUT, "icon-only.png"))}">
      <div class="sheenIcon"></div>
    </div>
    <div class="meta">
      <div class="rankLab">GRAU</div>
      <div class="rankNum">${s.rank}<em>/${s.max}</em></div>
      <div class="pips">${pips.join("")}</div>
      <div class="kindRow"><span class="tag">${s.kind}</span><span class="cost"><i class="ess"></i>CUSTO ${s.cost}</span></div>
    </div>
  </div>

  <div class="eff">
    <div class="sec">
      <div class="lab gold">${s.effectLab}</div>
      <p>${s.effect}</p>
    </div>
    ${req}
    ${next}
    ${s.req ? "" : '<div class="tail"><i class="t1"></i><i class="t2"></i></div>'}
  </div>

  <div class="hint">${s.hint || "clique esquerdo infunde · direito devolve 1 ponto"}</div>
  <div class="btnPrimary ${s.btnTone}">
    <i class="cr l"></i><i class="cr r"></i>
    <span>${s.btn}</span>
  </div>

  <div class="ghosts">${ghost}</div>
</div>`;
}

const CSS = `
*{box-sizing:border-box}
@font-face{font-family:cinzel;src:url("${fontURL("Cinzel-Regular.ttf")}")}
@font-face{font-family:cinzelB;src:url("${fontURL("Cinzel-Bold.ttf")}")}
@font-face{font-family:body;src:url("${fontURL("NotoSans-Medium.ttf")}")}
body{margin:0;background:transparent;font-family:body;-webkit-font-smoothing:antialiased}

.card{position:relative;width:${CARD_W}px;height:${CARD_H}px;overflow:visible}
.card[data-state="cyan"]{--tone:#7fe6ff}
.card[data-state="gold"]{--tone:#f0d9a4}
.card[data-state="red"]{--tone:#ff9d8d}
.crown{position:absolute;left:0;top:0;width:${CARD_W}px;height:auto;z-index:3;
  filter:drop-shadow(0 0 7px rgba(120,210,255,.20))}
.crownGlow{position:absolute;left:50%;top:44px;width:250px;height:150px;margin-left:-125px;z-index:2;
  border-radius:50%;background:radial-gradient(closest-side,rgba(120,220,255,.16),rgba(90,180,240,.05) 55%,transparent 72%);
  mix-blend-mode:screen;filter:blur(4px);pointer-events:none}

.body{position:absolute;left:0;top:81px;width:${CARD_W}px;height:496px;border-radius:9px;
  background:
    radial-gradient(120% 55% at 50% -6%,rgba(96,168,214,.20),transparent 62%),
    radial-gradient(95% 40% at 50% 104%,rgba(52,128,180,.14),transparent 72%),
    linear-gradient(180deg,#0d1b29 0%,#0a1622 42%,#060d16 100%);
  box-shadow:
    inset 0 0 26px rgba(0,0,0,.72),
    inset 0 1px 0 rgba(190,225,255,.10),
    0 6px 26px rgba(0,0,0,.55),
    0 0 34px rgba(64,150,210,.16);
}
.body:before{content:"";position:absolute;inset:0;border-radius:9px;
  background:radial-gradient(140% 90% at 50% 0%,rgba(255,255,255,.06),transparent 55%);pointer-events:none}
.sheen{position:absolute;inset:0;border-radius:9px;overflow:hidden;opacity:.55}
.sheen:before{content:"";position:absolute;left:-60%;top:-40%;width:150%;height:190%;
  background:linear-gradient(105deg,transparent 38%,rgba(196,236,255,.10) 47%,rgba(255,255,255,.14) 50%,rgba(196,236,255,.08) 53%,transparent 62%);
  transform:rotate(0deg)}
.rim{position:absolute;inset:0;border-radius:9px;border:1px solid rgba(216,184,118,.62);
  box-shadow:inset 0 0 0 1px rgba(120,215,255,.14),0 0 12px rgba(150,205,255,.10)}
.rimIn{position:absolute;inset:4px;border-radius:6px;border:1px solid rgba(126,220,255,.20)}
.cb{position:absolute;width:13px;height:13px;border:1px solid rgba(240,214,158,.85);filter:drop-shadow(0 0 3px rgba(255,214,140,.5))}
.cb.tl{left:-1px;top:-1px;border-right:0;border-bottom:0;border-top-left-radius:7px}
.cb.tr{right:-1px;top:-1px;border-left:0;border-bottom:0;border-top-right-radius:7px}
.cb.bl{left:-1px;bottom:-1px;border-right:0;border-top:0;border-bottom-left-radius:7px}
.cb.br{right:-1px;bottom:-1px;border-left:0;border-top:0;border-bottom-right-radius:7px}

.plaque{position:absolute;left:0;right:0;top:103px;height:14px;display:flex;align-items:center;justify-content:center;gap:8px;
  font-family:cinzel;font-size:9.5px;letter-spacing:2.1px;color:#e6cf9a;text-shadow:0 1px 2px #000}
.plaque .ln{height:1px;flex:0 0 38px;background:linear-gradient(90deg,transparent,rgba(226,196,132,.55))}
.plaque .ln.r{transform:scaleX(-1)}
.plaque .d{width:3.5px;height:3.5px;background:#e6cf9a;transform:rotate(45deg);box-shadow:0 0 4px rgba(255,215,150,.7);flex:0 0 auto}

.title{position:absolute;left:14px;right:14px;top:120px;display:flex;align-items:center;justify-content:center;
  font-family:cinzelB;font-size:19px;line-height:24px;letter-spacing:.9px;color:#f4f8fd;text-align:center;
  text-shadow:0 1px 1px #000,0 0 14px rgba(150,220,255,.30),0 0 34px rgba(110,190,255,.14)}
.title span{display:block;max-width:272px}

.state{position:absolute;left:0;right:0;top:158px;height:15px;display:flex;align-items:center;justify-content:center;gap:6px;
  font-family:cinzel;font-size:8.6px;letter-spacing:2.2px;
  text-shadow:0 0 10px currentColor,0 1px 2px #000}
.state:before,.state:after{content:"";width:26px;height:1px;background:linear-gradient(90deg,transparent,currentColor)}
.state:after{transform:scaleX(-1)}
.state.cyan{color:${CYAN}}
.state.gold{color:${GOLD_HI}}
.state.red{color:${RED}}
.state .staged{font-size:7.6px;letter-spacing:1px;color:#9fe9ff;opacity:.9;padding-left:2px}

.hero{position:absolute;left:14px;right:14px;top:177px;height:98px;display:flex;gap:12px;align-items:center}
.emblem{position:relative;width:98px;height:98px;flex:0 0 98px}
.emblem .rays{position:absolute;inset:-16px;border-radius:50%;
  background:repeating-conic-gradient(from 0deg,rgba(150,225,255,.22) 0deg .9deg,transparent .9deg 9deg);
  -webkit-mask:radial-gradient(circle,transparent 40%,#000 58%,transparent 88%);
          mask:radial-gradient(circle,transparent 40%,#000 58%,transparent 88%);
  opacity:.75;filter:blur(.3px)}
.emblem .ring{position:absolute;inset:0;width:98px;height:98px;overflow:visible}
.emblem .ring .c1{fill:none;stroke:rgba(232,202,140,.75);stroke-width:1.1}
.emblem .ring .c2{fill:none;stroke:rgba(126,220,255,.42);stroke-width:.7}
.emblem .ring .t{stroke:rgba(150,225,255,.55)}
.emblem .ring .rn{color:rgba(140,232,255,.9);filter:drop-shadow(0 0 2px rgba(110,220,255,.9))}
.emblem .ring .mk{fill:rgba(240,214,158,.9);stroke:none}
.emblem .glow{position:absolute;inset:10px;border-radius:50%;
  background:radial-gradient(circle,rgba(255,196,120,.35) 0%,rgba(255,170,80,.16) 42%,transparent 70%)}
.emblem .icon{position:absolute;left:23px;top:23px;width:52px;height:52px;border-radius:50%;object-fit:cover;
  box-shadow:0 0 0 1px rgba(240,210,160,.85),0 0 0 3px rgba(10,18,28,.9),0 0 14px rgba(255,190,110,.45),inset 0 0 10px #000}
.emblem .sheenIcon{position:absolute;left:23px;top:23px;width:52px;height:52px;border-radius:50%;
  background:linear-gradient(150deg,rgba(255,255,255,.45) 0%,rgba(255,240,210,.10) 34%,transparent 52%)}

.meta{flex:1;min-width:0;padding-top:2px}
.rankLab{font-family:cinzel;font-size:8px;letter-spacing:2.4px;color:#9fb2c4}
.rankNum{font-family:cinzelB;font-size:23px;line-height:26px;color:${GOLD_HI};text-shadow:0 0 12px rgba(255,214,140,.45),0 1px 2px #000}
.rankNum em{font-family:cinzel;font-style:normal;font-size:12px;color:#9fb2c4;letter-spacing:.5px}
.pips{display:flex;gap:7px;align-items:center;margin:5px 0 6px}
.pip{position:relative;width:10px;height:10px;transform:rotate(45deg);border:1px solid rgba(214,184,120,.45);
  background:rgba(20,32,46,.7);box-shadow:inset 0 0 3px #000}
.pip.on{border-color:#f3d79c;background:linear-gradient(135deg,#ffeec4,#d8ab5f);
  box-shadow:0 0 8px rgba(255,205,120,.75),inset 0 0 2px #fff}
.pip.on.gold{border-color:#fff0c8;box-shadow:0 0 10px rgba(255,220,150,.9)}
.pip.on.staged{border-color:#a8f0ff;background:linear-gradient(135deg,#d8faff,#5ec9f0);box-shadow:0 0 9px rgba(120,230,255,.85)}
.pip.next{border-style:dashed;border-color:rgba(140,232,255,.55);background:rgba(30,70,92,.35)}
.kindRow{display:flex;align-items:center;gap:8px;margin-top:1px}
.tag{font-family:cinzel;font-size:7.6px;letter-spacing:1.5px;color:#f0d9a4;padding:2.5px 7px 2px;
  border:1px solid rgba(214,184,120,.45);border-radius:2px;background:rgba(60,44,18,.35)}
.cost{font-family:cinzel;font-size:7.2px;letter-spacing:1.2px;color:#93a7ba;display:flex;align-items:center;gap:4px}
.ess{width:5px;height:5px;transform:rotate(45deg);background:linear-gradient(135deg,#c8f6ff,#4fc8ee);box-shadow:0 0 5px rgba(120,225,255,.8)}

.eff{position:absolute;left:16px;right:18px;top:276px;height:182px;padding-left:13px;
  display:flex;flex-direction:column;align-items:stretch}
.eff:before{content:"";position:absolute;left:0;top:8px;bottom:8px;width:2px;border-radius:1px;
  background:linear-gradient(180deg,transparent,var(--tone) 18%,var(--tone) 82%,transparent);
  box-shadow:0 0 8px var(--tone);opacity:.7}
.tail{position:relative;flex:1;min-height:6px}
.tail .t1{position:absolute;left:50%;top:6px;bottom:2px;width:1px;margin-left:-.5px;
  background:linear-gradient(180deg,rgba(150,205,235,.22),rgba(150,205,235,.05) 60%,transparent)}
.tail .t2{position:absolute;left:50%;top:4px;width:5px;height:5px;margin-left:-2.5px;transform:rotate(45deg);
  border:1px solid rgba(216,184,120,.42);background:#0a1522}
.hint{position:absolute;left:16px;right:18px;top:459px;text-align:center;font-family:cinzel;
  font-size:7.6px;letter-spacing:1.2px;color:#7b8fa2}
.hint b{color:#a8bccd;font-weight:400}
.lab{font-family:cinzel;font-size:8.2px;letter-spacing:2px;color:${GOLD};margin-bottom:4px;display:flex;align-items:center;gap:6px}
.lab:before{content:"";width:3px;height:3px;background:currentColor;transform:rotate(45deg);box-shadow:0 0 5px currentColor;flex:0 0 auto}
.lab.cyan{color:${CYAN}}
.lab.red{color:${RED}}
.sec p{margin:0;font-family:body;font-size:14px;line-height:20px;color:${TEXT};letter-spacing:.1px;text-align:left}
.sec p b{color:${GOLD_HI};font-weight:700}
.rule{height:1px;margin:10px 0 9px;position:relative;
  background:linear-gradient(90deg,transparent,rgba(150,200,230,.28) 18%,rgba(150,200,230,.28) 82%,transparent)}
.rule:after{content:"";position:absolute;left:50%;top:-2.5px;width:5px;height:5px;margin-left:-2.5px;background:#0b1725;
  border:1px solid rgba(216,184,118,.65);transform:rotate(45deg)}
.req{margin:9px 0 8px -9px;width:271px;box-sizing:border-box;padding:8px 10px 9px;border-radius:3px;
  background:linear-gradient(180deg,rgba(58,16,19,.92),rgba(42,12,14,.94));
  border:1px solid rgba(240,124,104,.34);box-shadow:inset 0 0 14px rgba(150,30,24,.20)}
.req .lab{margin-bottom:4px}
.reqLine{margin:0 0 3px;font-family:body;font-size:12.5px;line-height:16.5px;color:#ffd0c6}
.reqLine:last-child{margin-bottom:0}
.reqLine b{color:#ffe2d9;font-weight:700}

.btnPrimary{position:absolute;left:16px;right:16px;top:486px;height:47px;border-radius:5px;
  display:flex;align-items:center;justify-content:center;
  font-family:cinzelB;font-size:12.4px;letter-spacing:1.9px;color:#eafcff;
  background:linear-gradient(180deg,rgba(30,88,116,.92),rgba(10,34,50,.96));
  border:1px solid rgba(124,228,255,.72);
  box-shadow:inset 0 1px 0 rgba(210,250,255,.35),inset 0 0 20px rgba(80,210,255,.22),
    0 0 14px rgba(70,190,255,.35),0 0 34px rgba(50,150,220,.20);
  text-shadow:0 0 10px rgba(180,244,255,.85),0 1px 2px #000}
.btnPrimary:before{content:"";position:absolute;inset:3px;border-radius:3px;border:1px solid rgba(160,240,255,.18)}
.btnPrimary span{position:relative;z-index:2}
.btnPrimary .cr{position:absolute;top:50%;width:8px;height:8px;margin-top:-4px;transform:rotate(45deg);
  background:linear-gradient(135deg,#e8fdff,#63d8ff);box-shadow:0 0 10px rgba(110,225,255,.95),0 0 22px rgba(90,200,255,.6)}
.btnPrimary .cr.l{left:7px}
.btnPrimary .cr.r{right:7px}
.btnPrimary.gold{color:#fff6e2;border-color:rgba(240,214,158,.75);
  background:linear-gradient(180deg,rgba(96,74,36,.92),rgba(38,28,14,.96));
  box-shadow:inset 0 1px 0 rgba(255,244,214,.35),inset 0 0 20px rgba(255,214,140,.18),0 0 14px rgba(255,205,120,.28),0 0 34px rgba(180,130,60,.18);
  text-shadow:0 0 10px rgba(255,232,190,.8),0 1px 2px #000}
.btnPrimary.gold .cr{background:linear-gradient(135deg,#fff4d8,#e0b970);box-shadow:0 0 10px rgba(255,220,150,.9)}
.btnPrimary.off{color:#8fa2b3;border-color:rgba(140,160,180,.35);
  background:linear-gradient(180deg,rgba(28,40,54,.9),rgba(10,18,26,.96));
  box-shadow:inset 0 0 18px rgba(0,0,0,.6);text-shadow:none}
.btnPrimary.off .cr{background:#55687a;box-shadow:none}

.ghosts{position:absolute;left:16px;right:16px;top:541px;height:26px;display:flex;align-items:center}
.ghost{flex:1;text-align:center;font-family:cinzel;font-size:8.8px;letter-spacing:1.7px;color:#8ea2b5;padding:4px 0}
.ghost.seal{color:#a9d8e8}
.ghost.on{color:#c7d6e4}
.ghost.seal.on{color:#d8f6ff;text-shadow:0 0 10px rgba(120,225,255,.55)}
.ghosts:before{content:"";position:absolute;left:0;right:0;top:0;height:1px;
  background:linear-gradient(90deg,transparent,rgba(150,200,230,.22) 20%,rgba(150,200,230,.22) 80%,transparent)}
.ghost+.ghost{border-left:1px solid rgba(150,200,230,.18)}

/* variante de hover (mostra os efeitos de realce) */
.card.hover .btnPrimary{filter:brightness(1.16)}
.card.hover .btnPrimary{box-shadow:inset 0 1px 0 rgba(220,252,255,.5),inset 0 0 26px rgba(110,225,255,.36),
  0 0 22px rgba(80,210,255,.55),0 0 48px rgba(60,170,240,.30)}
.card.hover .sheen:before{left:-18%}
.card.hover .rim{border-color:rgba(240,208,144,.95);box-shadow:inset 0 0 0 1px rgba(140,230,255,.24),0 0 18px rgba(160,215,255,.20)}
.card.hover .pip.on{box-shadow:0 0 12px rgba(255,215,140,.95),inset 0 0 2px #fff}
.card.hover .emblem .rays{opacity:1}
`;

function page(inner, w, h, bg = "transparent") {
  return `<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><style>
html,body{width:${w}px;height:${h}px;overflow:hidden;background:${bg}}
${CSS}</style></head><body>${inner}</body></html>`;
}

function shot(html, file, w, h) {
  const htmlFile = file.replace(/\.png$/, ".html");
  fs.writeFileSync(htmlFile, html, "utf8");
  spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=" + SCALE,
    "--default-background-color=00000000",
    "--allow-file-access-from-files", "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge-v2"),
    "--window-size=" + w + "," + h, "--virtual-time-budget=6000",
    "--screenshot=" + file, "file:///" + htmlFile.replace(/\\/g, "/")], { stdio: "ignore" });
  console.log(file, fs.existsSync(file));
}

// cada estado, isolado, 2x com fundo transparente
for (const [k, s] of Object.entries(STATES)) {
  shot(page(cardHTML(s), CARD_W, CARD_H), path.join(OUT, "card-" + k + ".png"), CARD_W, CARD_H);
}
// variante com o botão sob o mouse, para mostrar o realce
shot(page(cardHTML(STATES.progresso, { cls: "hover", ghostOn: 2 }), CARD_W, CARD_H),
  path.join(OUT, "card-hover.png"), CARD_W, CARD_H);
