// Arte conceitual da aba de Talentos repensada: "O Crisol de Azaath v2".
// Do Núcleo Primordial descem três rios de poder (Sagrado, Proteção,
// Retribuição). Cada rio é uma trança de luz que atravessa os medalhões das
// habilidades; nomes legíveis embaixo de cada nó e um painel de detalhe grande.
//
// Gera out-conceito/talentos.html e o print 2560x1440 no Edge headless.
// Uso: node tools/talents-concept/reimagine.js
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const I = require("../sheet-concept/img");
const { readPNG } = require("../grimoire-concept/png");

const ROOT = path.join(__dirname, "..", "..");
const OUT = path.join(__dirname, "preview", "reimagined");
const FONTS = path.join(ROOT, "AzaathUI", "Media", "Fonts");
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const W = 2560, H = 1440;

// ---------------------------------------------------------------- utilidades
let seed = 20261128;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const f = (v) => Math.round(v * 100) / 100;

function catmull(pts, perSeg = 26) {
  const out = [];
  const P = [pts[0], ...pts, pts[pts.length - 1]];
  for (let i = 1; i < P.length - 2; i++) {
    const [p0, p1, p2, p3] = [P[i - 1], P[i], P[i + 1], P[i + 2]];
    for (let s = 0; s < perSeg; s++) {
      const t = s / perSeg, t2 = t * t, t3 = t2 * t;
      out.push({
        x: 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3),
        y: 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3),
      });
    }
  }
  out.push(pts[pts.length - 1]);
  return out;
}
function arcTable(pts) {
  const a = [0];
  for (let i = 1; i < pts.length; i++) a.push(a[i - 1] + Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y));
  return a;
}
function at(spine, A, s) {
  const total = A[A.length - 1];
  s = Math.max(0, Math.min(total, s));
  let i = 1;
  while (i < A.length - 1 && A[i] < s) i++;
  const l = A[i] - A[i - 1] || 1, t = (s - A[i - 1]) / l;
  const p = spine[i - 1], q = spine[i];
  const dx = q.x - p.x, dy = q.y - p.y, d = Math.hypot(dx, dy) || 1;
  return { x: p.x + dx * t, y: p.y + dy * t, nx: -dy / d, ny: dx / d };
}
function slice(spine, A, s0, s1) {
  const steps = Math.max(6, Math.ceil((s1 - s0) / 3)), out = [];
  for (let k = 0; k <= steps; k++) out.push(at(spine, A, s0 + ((s1 - s0) * k) / steps));
  return out;
}
const poly = (arr) => arr.map((p, i) => (i ? "L" : "M") + f(p.x) + " " + f(p.y)).join(" ");

// --------------------------------------------------------------- glifos SVG
const rays = (n, r0, r1, cx = 50, cy = 50, w = 4) => {
  let s = "";
  for (let k = 0; k < n; k++) {
    const a = (k / n) * Math.PI * 2;
    s += `<line x1="${f(cx + Math.cos(a) * r0)}" y1="${f(cy + Math.sin(a) * r0)}" x2="${f(cx + Math.cos(a) * r1)}" y2="${f(cy + Math.sin(a) * r1)}" stroke-width="${w}"/>`;
  }
  return s;
};
const G = {
  sun: `<circle cx="50" cy="50" r="14"/>${rays(8, 22, 33)}`,
  star: `<path d="M50 12 L57 43 L88 50 L57 57 L50 88 L43 57 L12 50 L43 43 Z"/>`,
  orb: `<circle cx="50" cy="50" r="19"/><path d="M31 47 C40 36 60 36 69 47"/><path d="M31 55 C40 66 60 66 69 55"/><circle cx="50" cy="50" r="2.6"/>`,
  eye: `<path d="M16 50 C29 32 71 32 84 50 C71 68 29 68 16 50 Z"/><circle cx="50" cy="50" r="10"/><circle cx="50" cy="50" r="3"/>`,
  chalice: `<path d="M30 22 H70 C70 44 62 55 50 57 C38 55 30 44 30 22 Z"/><path d="M50 57 V74"/><path d="M35 80 H65"/><path d="M50 82 V88"/>`,
  bell: `<path d="M50 20 C63 20 67 35 67 47 C67 58 73 62 73 67 H27 C27 62 33 58 33 47 C33 35 37 20 50 20 Z"/><circle cx="50" cy="75" r="5"/><path d="M50 14 V20"/>`,
  sword: `<path d="M50 12 L57 38 L52 78 L48 78 L43 38 Z"/><path d="M30 46 H70"/><path d="M50 78 V88"/><circle cx="50" cy="88" r="3.4"/>`,
  cross: `<path d="M44 14 H56 V38 H78 V50 H56 V86 H44 V50 H22 V38 H44 Z"/>`,
  hammer: `<path d="M32 22 H68 V40 H32 Z"/><path d="M50 40 V86"/><path d="M38 86 H62"/>`,
  flame: `<path d="M50 12 C56 30 70 38 70 54 C70 68 61 76 50 76 C39 76 30 68 30 54 C30 44 36 38 42 30 C43 40 46 44 50 44 C54 40 52 26 50 12 Z"/>`,
  crown: `<path d="M22 70 V38 L38 52 L50 30 L62 52 L78 38 V70 Z"/><path d="M22 78 H78"/>`,
  shield: `<path d="M50 12 L80 24 V50 C80 70 66 82 50 88 C34 82 20 70 20 50 V24 Z"/><path d="M50 30 V70 M34 44 H66"/>`,
  anvil: `<path d="M20 34 H80 C80 48 66 52 52 52 V62 H66 V72 H34 V62 H48 V52 C34 52 20 48 20 34 Z"/>`,
  helm: `<path d="M50 16 C68 16 78 32 78 50 V66 H22 V50 C22 32 32 16 50 16 Z"/><path d="M32 44 H68"/><path d="M50 44 V66"/>`,
  banner: `<path d="M34 14 V88"/><path d="M34 22 H76 L64 38 L76 54 H34 Z"/>`,
  gem: `<path d="M50 12 L76 38 L50 88 L24 38 Z"/><path d="M24 38 H76 M50 12 L38 38 L50 88 L62 38 L50 12"/>`,
  laurel: `<path d="M50 86 C28 80 18 60 24 36"/><path d="M50 86 C72 80 82 60 76 36"/><path d="M30 70 C36 66 38 60 38 54 M24 52 C30 50 34 46 36 40 M26 36 C32 36 38 34 42 28"/><path d="M70 70 C64 66 62 60 62 54 M76 52 C70 50 66 46 64 40 M74 36 C68 36 62 34 58 28"/>`,
};

// ------------------------------------------------------------------ núcleo
const shotPNG = readPNG(path.join(OUT, "shot.png"));
// apaga o rótulo "Tela capturada" do print antes de recortar o núcleo
(function eraseCapture(im) {
  const x0 = 694, x1 = 812, y0 = 408, y1 = 452;
  const g = (x, y) => { const o = (y * im.w + x) * 4; return [im.px[o], im.px[o + 1], im.px[o + 2]]; };
  const st = (x, y, c) => { const o = (y * im.w + x) * 4; im.px[o] = c[0]; im.px[o + 1] = c[1]; im.px[o + 2] = c[2]; };
  for (let x = x0; x <= x1; x++) {
    const a = g(x, y0 - 4), b = g(x, y1 + 4);
    for (let y = y0; y <= y1; y++) {
      const t = (y - y0) / (y1 - y0);
      st(x, y, [0, 1, 2].map((k) => a[k] + (b[k] - a[k]) * t));
    }
  }
})(shotPNG);
const coreCrop = I.resize(I.crop(shotPNG, 462, 252, 290, 290), 580, 580);
I.writePNG(path.join(OUT, "core.png"), coreCrop);
const coreURI = "data:image/png;base64," + fs.readFileSync(path.join(OUT, "core.png")).toString("base64");

// ------------------------------------------------------------------ paleta
const CCD = {
  sagrado: { lit: "#FFD98A", hot: "#FFF6DC", glow: "#FFAE3C", dim: "#8A6E44" },
  protecao: { lit: "#FFB27A", hot: "#FFE9DA", glow: "#FF6A2A", dim: "#8A5C42" },
  retrib: { lit: "#A9CFFF", hot: "#EAF5FF", glow: "#3F86E8", dim: "#54647E" },
};

// ------------------------------------------------------------------ cena
const CORE = { x: 1050, y: 440 };
const LANES = {
  sagrado: { x: 690, ys: [660, 830, 1000, 1170, 1330], exit: { x: 972, y: 592 }, tail: { x: 660, y: 1410 } },
  protecao: { x: 1045, ys: [742, 895, 1048, 1200, 1348], exit: { x: 1050, y: 650 }, tail: { x: 1045, y: 1425 } },
  retrib: { x: 1425, ys: [660, 830, 1000, 1170, 1330], exit: { x: 1128, y: 592 }, tail: { x: 1460, y: 1410 } },
};
const NODES = [
  { p: "sagrado", i: 0, n: "Claro de Luz", g: "sun", st: "learned", pts: 3, max: 3 },
  { p: "sagrado", i: 1, n: "Choque Sagrado", g: "star", st: "learned", pts: 2, max: 3 },
  { p: "sagrado", i: 2, n: "Luz Sagrada", g: "orb", st: "learned", pts: 1, max: 1 },
  { p: "sagrado", i: 3, n: "Juramento de Luz", g: "chalice", st: "avail", pts: 0, max: 1, sel: true },
  { p: "sagrado", i: 4, n: "Bênção de Luz", g: "bell", st: "locked", pts: 0, max: 3 },
  { p: "protecao", i: 0, n: "Escudo Divino", g: "shield", st: "locked", pts: 0, max: 3 },
  { p: "protecao", i: 1, n: "Aura de Devoção", g: "gem", st: "locked", pts: 0, max: 1 },
  { p: "protecao", i: 2, n: "Martelo da Justiça", g: "anvil", st: "locked", pts: 0, max: 3 },
  { p: "protecao", i: 3, n: "Guardião", g: "helm", st: "locked", pts: 0, max: 1 },
  { p: "protecao", i: 4, n: "Fortaleza", g: "banner", st: "locked", pts: 0, max: 1, big: true },
  { p: "retrib", i: 0, n: "Veredito", g: "sword", st: "learned", pts: 2, max: 3 },
  { p: "retrib", i: 1, n: "Cruzado", g: "cross", st: "learned", pts: 1, max: 1 },
  { p: "retrib", i: 2, n: "Julgamento", g: "hammer", st: "avail", pts: 0, max: 3 },
  { p: "retrib", i: 3, n: "Fúria Sagrada", g: "flame", st: "locked", pts: 0, max: 3 },
  { p: "retrib", i: 4, n: "Ira Divina", g: "crown", st: "locked", pts: 0, max: 1, big: true },
];
const PHASE = { sagrado: 0.7, protecao: 2.4, retrib: 4.1 };
for (const nd of NODES) {
  const L = LANES[nd.p];
  nd.x = Math.round(L.x + Math.sin(nd.i * 1.55 + PHASE[nd.p]) * 42);
  nd.y = L.ys[nd.i];
}
// espinha: sai do núcleo, atravessa cada nó e segue até embaixo
const SP = {}, ARC = {};
for (const key of Object.keys(LANES)) {
  const L = LANES[key];
  const own = NODES.filter((n) => n.p === key).sort((a, b) => a.i - b.i);
  const pts = [L.exit, ...own.map((n) => ({ x: n.x, y: n.y })), { x: (own[4].x + L.tail.x) / 2, y: (own[4].y + L.tail.y) / 2 }, L.tail];
  SP[key] = catmull(pts, 30);
  ARC[key] = arcTable(SP[key]);
}
for (const nd of NODES) {
  const A = ARC[nd.p], S = SP[nd.p];
  let best = 0, bd = 1e9;
  for (let i = 0; i < S.length; i++) {
    const d = (S[i].x - nd.x) ** 2 + (S[i].y - nd.y) ** 2;
    if (d < bd) { bd = d; best = i; }
  }
  nd.s = A[best];
}
// nós pequenos (passivas) pendurados nos rios
const TWIGS = [];
for (const key of Object.keys(LANES)) {
  const own = NODES.filter((n) => n.p === key).sort((a, b) => a.i - b.i);
  for (let i = 0; i < own.length - 1; i++) {
    const a = own[i], b = own[i + 1];
    const mx = (a.x + b.x) / 2, my = (a.y + b.y) / 2;
    TWIGS.push({ p: key, x: mx + (i % 2 ? 100 : -100), y: my, ax: mx, ay: my });
  }
}

// ------------------------------------------------------------------ rios
function braid(pts, col, amp, period, width) {
  const A = arcTable(pts);
  let out = "";
  for (const ph of [0, (2 * Math.PI) / 3, (4 * Math.PI) / 3]) {
    const line = pts.map((p, i) => {
      const o = amp * Math.sin((A[i] / period) * Math.PI * 2 + ph);
      return { x: p.x + p.nx * o, y: p.y + p.ny * o };
    });
    out += `<path d="${poly(line)}" stroke="${ph === 0 ? col.hot : col.lit}" stroke-width="${width}" fill="none" stroke-linecap="round" opacity=".95"/>`;
  }
  return out;
}
function streamSVG() {
  let out = "";
  for (const key of Object.keys(LANES)) {
    const col = CCD[key];
    const own = NODES.filter((n) => n.p === key).sort((a, b) => a.i - b.i);
    const lastLit = own.filter((n) => n.st === "learned").pop();
    const split = (lastLit ? lastLit.s : 0) + 130;
    const litPts = slice(SP[key], ARC[key], 0, split);
    const coldPts = slice(SP[key], ARC[key], split, ARC[key][ARC[key].length - 1]);
    // canal escuro + halo largo
    out += `<path d="${poly(litPts)}" stroke="#02060c" stroke-width="30" fill="none" opacity=".6"/>`;
    out += `<g filter="url(#soft)"><path d="${poly(litPts)}" stroke="${col.glow}" stroke-width="52" fill="none" opacity=".26"/></g>`;
    out += `<g filter="url(#soft4)"><path d="${poly(litPts)}" stroke="${col.glow}" stroke-width="20" fill="none" opacity=".5"/></g>`;
    out += braid(litPts, col, 6.2, 32, 4.4);
    out += `<path d="${poly(litPts)}" stroke="${col.hot}" stroke-width="1.4" fill="none" opacity=".55"/>`;
    // trecho frio: corrente apagada mas presente
    out += `<path d="${poly(coldPts)}" stroke="#02060c" stroke-width="20" fill="none" opacity=".45"/>`;
    out += `<g filter="url(#soft4)"><path d="${poly(coldPts)}" stroke="${col.dim}" stroke-width="18" fill="none" opacity=".32"/></g>`;
    out += `<path d="${poly(coldPts)}" stroke="${col.dim}" stroke-width="3" fill="none" stroke-dasharray="11 8" opacity=".95"/>`;
    for (let k = 0; k < 40; k++) {
      const q = at(SP[key], ARC[key], rnd() * split);
      out += `<circle cx="${f(q.x + (rnd() - 0.5) * 34)}" cy="${f(q.y + (rnd() - 0.5) * 34)}" r="${f(0.8 + rnd() * 1.9)}" fill="${col.hot}" opacity="${f(0.2 + rnd() * 0.65)}"/>`;
    }
    const q = at(SP[key], ARC[key], split);
    out += `<circle cx="${f(q.x)}" cy="${f(q.y)}" r="30" fill="${col.glow}" opacity=".2" filter="url(#soft)"/>`;
  }
  return out;
}
function twigSVG() {
  let out = "";
  for (const t of TWIGS) {
    const col = CCD[t.p];
    out += `<path d="M${f(t.ax)} ${f(t.ay)} Q ${f((t.ax + t.x) / 2)} ${f(t.ay + (t.x > t.ax ? 8 : -8))} ${f(t.x)} ${f(t.y)}"
      stroke="${col.dim}" stroke-width="1.6" fill="none" stroke-dasharray="6 6" opacity=".55"/>`;
  }
  return out;
}

// ------------------------------------------------------------------ fundo
function bgSVG() {
  let s = `<defs>
    <radialGradient id="nebw" cx="24%" cy="48%" r="58%">
      <stop offset="0" stop-color="#7a3a12" stop-opacity=".26"/>
      <stop offset=".55" stop-color="#3a1a08" stop-opacity=".09"/>
      <stop offset="1" stop-color="#000" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="nebc" cx="76%" cy="22%" r="64%">
      <stop offset="0" stop-color="#17508a" stop-opacity=".3"/>
      <stop offset=".6" stop-color="#0b2a4c" stop-opacity=".08"/>
      <stop offset="1" stop-color="#000" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="coreglow" cx="50%" cy="50%" r="50%">
      <stop offset="0" stop-color="#8FE6FF" stop-opacity=".5"/>
      <stop offset=".42" stop-color="#3AA8D8" stop-opacity=".14"/>
      <stop offset="1" stop-color="#000" stop-opacity="0"/>
    </radialGradient>
    <filter id="soft" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="18"/></filter>
    <filter id="soft4" x="-40%" y="-40%" width="180%" height="180%"><feGaussianBlur stdDeviation="5"/></filter>
  </defs>`;
  s += `<rect width="${W}" height="${H}" fill="#03060b"/>`;
  s += `<rect width="${W}" height="${H}" fill="url(#nebw)"/>`;
  s += `<rect width="${W}" height="${H}" fill="url(#nebc)"/>`;
  for (let k = 0; k < 1000; k++) {
    const x = rnd() * W, y = rnd() * H;
    const r = rnd() < 0.93 ? 0.5 + rnd() * 1.1 : 1.3 + rnd() * 1.6;
    const o = 0.07 + rnd() * 0.45;
    const c = rnd() < 0.12 ? "#BFE4FF" : rnd() < 0.1 ? "#FFD9A8" : "#EAF4FF";
    s += `<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${c}" opacity="${f(o)}"/>`;
  }
  for (let g = 0; g < 9; g++) {
    const bx = 380 + rnd() * 1300, by = 200 + rnd() * 1120, n = 3 + Math.floor(rnd() * 3);
    const pts = [];
    for (let k = 0; k < n; k++) pts.push({ x: bx + (rnd() - 0.5) * 300, y: by + (rnd() - 0.5) * 240 });
    s += `<path d="${poly(pts)}" stroke="#8FD8FF" stroke-width="1" fill="none" opacity=".06"/>`;
    for (const p of pts) s += `<circle cx="${f(p.x)}" cy="${f(p.y)}" r="1.5" fill="#CFEFFF" opacity=".2"/>`;
  }
  s += `<ellipse cx="${CORE.x}" cy="${CORE.y}" rx="720" ry="540" fill="url(#coreglow)" opacity=".4"/>`;
  return s;
}

// ------------------------------------------------------------------ nós
function glyphSVG(g) {
  return `<svg viewBox="0 0 100 100"><g fill="none" stroke="currentColor" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round">${G[g]}</g></svg>`;
}
function nodeHTML(nd) {
  const col = CCD[nd.p];
  const d = nd.big ? 110 : 92;
  const pips = [0, 1, 2].map((i) => `<i class="${i < nd.pts ? "on" : ""}"></i>`).join("");
  return `<div class="node ${nd.st} ${nd.sel ? "sel" : ""} ${nd.big ? "big" : ""}" style="left:${f(nd.x)}px;top:${f(nd.y)}px;--c:${col.lit};--g:${col.glow};--d:${d}px">
    <div class="halo"></div>
    <div class="ring"><div class="ticks"></div></div>
    <div class="pierce tp"></div><div class="pierce bt"></div>
    <div class="plate"><div class="glyph">${glyphSVG(nd.g)}</div></div>
    ${nd.sel ? '<div class="selring"></div>' : ""}
    ${nd.st === "avail" ? '<div class="plus"></div>' : ""}
    <div class="pips">${pips}</div>
    <div class="label">${nd.n}</div>
  </div>`;
}
function twigHTML(t) {
  const col = CCD[t.p];
  return `<div class="twig" style="left:${f(t.x)}px;top:${f(t.y)}px;--c:${col.lit};--g:${col.glow}"><i></i></div>`;
}

// ------------------------------------------------------------------ core
function coreHTML() {
  return `<div class="core">
    <div class="coreGlow"></div>
    <div class="coreOrbit o1"></div>
    <div class="coreOrbit o2"></div>
    <div class="coreImg" style="background-image:url('${coreURI}')"></div>
    <div class="coreTicks"></div>
  </div>`;
}

// ------------------------------------------------------------------ css
const CSS = `
*{margin:0;padding:0;box-sizing:border-box}
html,body{width:${W}px;height:${H}px;overflow:hidden;background:#03060b;
  -webkit-font-smoothing:antialiased;text-rendering:geometricPrecision;font-synthesis:none}
#stage{position:absolute;left:0;top:0;width:${W}px;height:${H}px}
#bg{position:absolute;left:0;top:0}
.streams{position:absolute;left:0;top:0;pointer-events:none}
.grain{position:absolute;inset:0;opacity:.045;mix-blend-mode:overlay;
  background-image:url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='180' height='180'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.85' numOctaves='3'/></filter><rect width='180' height='180' filter='url(%23n)' opacity='.6'/></svg>")}
.vig{position:absolute;inset:0;pointer-events:none;
  background:radial-gradient(ellipse at 50% 42%, rgba(0,0,0,0) 46%, rgba(0,0,0,.5) 100%)}

/* ---------- topo ---------- */
.nav{position:absolute;left:0;top:0;width:${W}px;height:96px;display:flex;align-items:center;
  padding:0 44px;gap:8px;background:linear-gradient(180deg, rgba(4,9,16,.94), rgba(4,9,16,0));
  border-bottom:1px solid rgba(120,190,255,.10)}
.brand{display:flex;align-items:center;gap:12px;width:250px}
.brand .mark{width:38px;height:38px;color:#8FD8FF;filter:drop-shadow(0 0 10px rgba(90,190,255,.5))}
.brand .nm{font-family:cinzelB;font-size:17px;letter-spacing:5px;color:#C9D8E8}
.tabs{flex:1;display:flex;justify-content:center;gap:32px}
.tab{font-family:cinzelR;font-size:21px;letter-spacing:2.4px;color:#8DA1B7;position:relative;padding:10px 2px 16px}
.tab.on{color:#F7EBCE;text-shadow:0 0 18px rgba(255,205,110,.4)}
.tab.on:after{content:"";position:absolute;left:-10px;right:-10px;bottom:6px;height:2px;
  background:linear-gradient(90deg,transparent,#F0D08A,transparent)}
.tab.on:before{content:"";position:absolute;left:50%;bottom:1px;width:5px;height:5px;margin-left:-2.5px;
  background:#FFD98A;transform:rotate(45deg);box-shadow:0 0 10px #FFB24A}
.navR{display:flex;align-items:center;gap:14px;width:250px;justify-content:flex-end}
.icoBtn{width:44px;height:44px;border-radius:50%;border:1px solid rgba(140,190,240,.25);
  display:flex;align-items:center;justify-content:center;color:#A9C0D8;font-size:19px;background:rgba(10,22,38,.5)}

/* ---------- abas dos caminhos ---------- */
.pathTabs{position:absolute;left:0;top:106px;width:${W}px;height:84px}
.pathTab{position:absolute;width:330px;padding:10px 18px;border-radius:4px;border:1px solid rgba(255,255,255,.07);
  background:linear-gradient(180deg, rgba(10,22,38,.6), rgba(6,14,24,.25));transform:translateX(-50%)}
.pathTab.on{border-color:rgba(143,230,255,.28);box-shadow:0 0 26px rgba(60,150,220,.12)}
.pathTab .row{display:flex;justify-content:space-between;align-items:baseline}
.pathTab .nm{font-family:cinzelB;font-size:18px;letter-spacing:3.4px;color:var(--c);text-shadow:0 0 16px var(--g)}
.pathTab .ct{font-family:cinzelB;font-size:17px;color:#C9D8E8}
.pathTab .bar{height:3px;border-radius:2px;background:rgba(255,255,255,.08);margin-top:8px;overflow:hidden}
.pathTab .bar>span{display:block;height:100%;background:linear-gradient(90deg,var(--g),var(--c));box-shadow:0 0 10px var(--g)}
.pathTab .sub{margin-top:7px;font-family:segoe;font-size:13px;letter-spacing:.4px;color:#7E93AA}

/* ---------- trilha lateral ---------- */
.rail{position:absolute;left:40px;top:150px;width:300px;bottom:50px;
  background:linear-gradient(180deg, rgba(8,17,29,.7), rgba(5,11,20,.5));
  border:1px solid rgba(110,170,225,.16);border-radius:6px;padding:26px 22px;
  box-shadow:0 0 40px rgba(0,0,0,.5), inset 0 0 60px rgba(30,80,140,.12)}
.rail:before,.rail:after{content:"";position:absolute;width:14px;height:14px;border:1px solid rgba(200,170,110,.45)}
.rail:before{left:-1px;top:-1px;border-right:0;border-bottom:0}
.rail:after{right:-1px;bottom:-1px;border-left:0;border-top:0}
.kicker{font-family:cinzelR;font-size:13px;letter-spacing:3.4px;color:#7E93AA}
.ptsRow{display:flex;align-items:flex-end;gap:12px;margin-top:6px}
.ptsBig{font-family:cinzelB;font-size:66px;line-height:1;color:#F3E4BE;text-shadow:0 0 30px rgba(255,200,110,.4)}
.ptsLbl{font-family:cinzelR;font-size:14px;letter-spacing:2px;color:#C6B183;padding-bottom:10px}
.ptsSub{margin-top:8px;font-family:segoe;font-size:15px;color:#8DA3B9}
.hr{height:1px;margin:22px 0;background:linear-gradient(90deg,rgba(120,180,235,.28),rgba(120,180,235,0))}
.pathCard{position:relative;padding:12px 12px 12px 16px;margin-bottom:10px;border-radius:4px;
  background:linear-gradient(90deg, rgba(255,255,255,.045), rgba(255,255,255,.01));
  border:1px solid rgba(255,255,255,.06)}
.pathCard i{position:absolute;left:0;top:10px;bottom:10px;width:3px;border-radius:2px;background:var(--c);box-shadow:0 0 12px var(--g)}
.pathTop{display:flex;justify-content:space-between;align-items:baseline}
.pathName{font-family:cinzelB;font-size:16px;letter-spacing:2px;color:#E6EEF8}
.pathNum{font-family:cinzelB;font-size:16px;color:var(--c);letter-spacing:1px}
.pathSub{font-family:segoe;font-size:13px;color:#8296AC;margin-top:3px}
.bar{height:4px;border-radius:2px;background:rgba(255,255,255,.08);margin-top:9px;overflow:hidden}
.bar>span{display:block;height:100%;background:linear-gradient(90deg,var(--g),var(--c));box-shadow:0 0 10px var(--g)}
.legend{display:flex;flex-direction:column;gap:11px;margin-top:4px}
.lg{display:flex;align-items:center;gap:11px;font-family:segoe;font-size:14.5px;color:#9FB2C6}
.dot{width:11px;height:11px;border-radius:50%;background:var(--c);box-shadow:0 0 12px var(--g)}
.keys{display:flex;flex-direction:column;gap:9px}
.key{font-family:segoe;font-size:14px;color:#8296AC}
.key b{font-family:cinzelB;font-size:12px;letter-spacing:1.4px;color:#C6B183;margin-right:6px}
.zoom{position:absolute;left:22px;right:22px;bottom:22px;display:flex;align-items:center;gap:12px;
  font-family:segoe;font-size:15px;color:#93A8BE}
.zBtn{width:34px;height:34px;border:1px solid rgba(140,190,240,.25);border-radius:3px;
  display:flex;align-items:center;justify-content:center;font-size:18px;color:#B9CCE0;background:rgba(10,22,38,.45)}

/* ---------- nós ---------- */
.node{position:absolute;width:var(--d);height:var(--d);transform:translate(-50%,-50%)}
.node .halo{position:absolute;left:-50%;top:-50%;width:200%;height:200%;border-radius:50%;
  background:radial-gradient(circle, var(--g) 0%, rgba(0,0,0,0) 62%);opacity:0}
.node.learned .halo{opacity:.28}
.node.avail .halo{opacity:.2}
.node .ring{position:absolute;inset:0;border-radius:50%;border:2px solid rgba(150,170,190,.35)}
.node .ticks{position:absolute;inset:-7px;border-radius:50%;
  background:repeating-conic-gradient(from 0deg, currentColor 0deg 1.1deg, transparent 1.1deg 7.5deg);
  -webkit-mask:radial-gradient(circle, transparent 0 84%, #000 85% 100%);
          mask:radial-gradient(circle, transparent 0 84%, #000 85% 100%);color:#9FB0C2;opacity:.45}
.node .plate{position:absolute;inset:9%;border-radius:50%;overflow:hidden;
  background:radial-gradient(circle at 34% 26%, #22303f 0%, #101a26 48%, #070c13 100%);
  box-shadow:inset 0 0 26px rgba(0,0,0,.95), inset 0 2px 2px rgba(255,255,255,.07), 0 6px 18px rgba(0,0,0,.55)}
.node .glyph{position:absolute;inset:17%;color:#8C9AAB}
.node .glyph svg{width:100%;height:100%;display:block}
.node .label{position:absolute;left:50%;top:calc(100% + 14px);transform:translateX(-50%);
  width:340px;text-align:center;font-family:cinzelB;font-size:16px;letter-spacing:1.4px;line-height:1.2;
  color:#93A3B5;text-shadow:0 2px 8px #000, 0 0 16px #000}
.node .pips{position:absolute;left:50%;top:calc(100% + 2px);transform:translateX(-50%);display:flex;gap:4px}
.node .pips i{width:6px;height:6px;background:#3E4A5A;transform:rotate(45deg);display:block;opacity:.5}
.node .pips i.on{background:var(--c);box-shadow:0 0 8px var(--g);opacity:1}
.pierce{position:absolute;left:50%;width:34px;height:9px;margin-left:-17px;border-radius:50%;
  background:var(--c);filter:blur(2px);opacity:.55}
.pierce.tp{top:-4px}
.pierce.bt{bottom:-4px}
.node.locked .pierce{background:var(--c);opacity:.14;filter:blur(3px)}
.node.learned .ring{border-color:var(--c);box-shadow:0 0 16px var(--g), inset 0 0 14px rgba(0,0,0,.7)}
.node.learned .ticks{color:var(--c)}
.node.learned .plate{background:radial-gradient(circle at 34% 26%, #3a3222 0%, #1b1710 50%, #0a0806 100%)}
.node.learned .glyph{color:#FFD98A;filter:drop-shadow(0 0 8px rgba(255,180,70,.75))}
.node.learned .label{color:#F2E4C4}
.node.avail .ring{border-color:var(--c);box-shadow:0 0 18px var(--g)}
.node.avail .ticks{color:var(--c)}
.node.avail .glyph{color:#E7D6AE;filter:drop-shadow(0 0 8px rgba(255,190,90,.5))}
.node.avail .label{color:#EADFC6}
.node.locked .ring{border-color:rgba(120,132,148,.38)}
.node.locked .ticks{color:#5A6574}
.node.locked .glyph{color:#66748A}
.node.locked .plate{background:radial-gradient(circle at 34% 26%, #1b2430 0%, #0d131c 55%, #06090e 100%)}
.node .plus{position:absolute;right:-2px;top:-2px;width:20px;height:20px;transform:rotate(45deg);
  background:#0d1b2a;border:1px solid #7FE0FF;box-shadow:0 0 14px rgba(90,220,255,.8)}
.node.big .glyph{inset:20%}
.node.sel .ring{border-color:#8FE6FF;box-shadow:0 0 26px rgba(90,220,255,.7), 0 0 60px rgba(60,200,255,.35)}
.node.sel .ticks{color:#8FE6FF}
.node.sel .plate{background:radial-gradient(circle at 34% 26%, #24404f 0%, #12242f 50%, #060d12 100%)}
.node.sel .glyph{color:#EAFBFF;filter:drop-shadow(0 0 12px rgba(120,230,255,.9))}
.node.sel .label{color:#DAF6FF;font-size:17px;text-shadow:0 0 18px rgba(80,200,255,.7), 0 2px 8px #000}
.node.sel .pierce{background:#8FE6FF;opacity:.9}
.node .selring{position:absolute;inset:-15px;border-radius:50%;border:1.5px solid rgba(143,230,255,.5);
  box-shadow:0 0 24px rgba(80,210,255,.45), inset 0 0 24px rgba(80,210,255,.22)}
.twig{position:absolute;width:30px;height:30px;transform:translate(-50%,-50%);border-radius:50%;
  border:1px dashed rgba(150,170,190,.3);background:radial-gradient(circle,#0d1622,#060b12);
  box-shadow:0 0 14px rgba(0,0,0,.6)}
.twig i{position:absolute;inset:11px;border-radius:50%;background:var(--c);opacity:.35;box-shadow:0 0 8px var(--g)}

/* ---------- núcleo ---------- */
.core{position:absolute;left:${CORE.x}px;top:${CORE.y}px;width:470px;height:470px;transform:translate(-50%,-50%)}
.coreGlow{position:absolute;inset:-42%;border-radius:50%;
  background:radial-gradient(circle, rgba(120,225,255,.3) 0%, rgba(40,140,210,.1) 45%, rgba(0,0,0,0) 70%)}
.coreImg{position:absolute;inset:0;border-radius:50%;overflow:hidden;
  background-size:cover;background-repeat:no-repeat;background-position:center;
  filter:saturate(1.08) brightness(.92) contrast(1.06);
  -webkit-mask:radial-gradient(circle, #000 58%, rgba(0,0,0,.92) 74%, rgba(0,0,0,.35) 86%, transparent 95%)}
.coreOrbit{position:absolute;left:50%;top:50%;border-radius:50%;border:1px solid rgba(150,235,255,.3);
  box-shadow:0 0 18px rgba(110,220,255,.2)}
.coreOrbit.o1{width:680px;height:280px;margin:-140px 0 0 -340px;transform:rotate(-15deg)}
.coreOrbit.o2{width:630px;height:240px;margin:-120px 0 0 -315px;transform:rotate(19deg)}
.coreTicks{position:absolute;left:-24px;top:-24px;right:-24px;bottom:-24px;border-radius:50%;
  background:repeating-conic-gradient(from 0deg, rgba(160,240,255,.7) 0deg .6deg, transparent .6deg 4.6deg);
  -webkit-mask:radial-gradient(circle, transparent 0 89%, #000 90% 100%);
          mask:radial-gradient(circle, transparent 0 89%, #000 90% 100%);opacity:.35}

/* ---------- painel ---------- */
.panel{position:absolute;left:1776px;top:150px;width:744px;height:1260px;padding:32px 40px 30px;
  background:linear-gradient(180deg, rgba(9,20,34,.95), rgba(4,9,16,.97));
  border:1px solid rgba(120,190,250,.26);border-radius:6px;
  box-shadow:0 0 70px rgba(0,0,0,.75), 0 0 50px rgba(40,120,200,.14), inset 0 0 80px rgba(30,90,160,.14)}
.panel .corner{position:absolute;width:26px;height:26px;border:1px solid rgba(214,180,116,.7)}
.panel .c1{left:-1px;top:-1px;border-right:0;border-bottom:0}
.panel .c2{right:-1px;top:-1px;border-left:0;border-bottom:0}
.panel .c3{left:-1px;bottom:-1px;border-right:0;border-top:0}
.panel .c4{right:-1px;bottom:-1px;border-left:0;border-top:0}
.plaque{text-align:center;font-family:cinzelB;font-size:17px;letter-spacing:4.5px;color:#E8CE96;
  padding:9px 0;border-top:1px solid rgba(214,180,116,.28);border-bottom:1px solid rgba(214,180,116,.28);
  background:linear-gradient(90deg,transparent,rgba(214,180,116,.10),transparent)}
.title{margin-top:20px;text-align:center;font-family:cinzelB;font-size:45px;line-height:1.12;
  letter-spacing:1.4px;color:#EFF6FF;text-shadow:0 0 34px rgba(120,200,255,.35)}
.medal{position:relative;width:224px;height:224px;margin:22px auto 18px}
.medal .rays{position:absolute;inset:-26px;border-radius:50%;
  background:repeating-conic-gradient(from 0deg, rgba(143,230,255,.32) 0deg 1.2deg, transparent 1.2deg 15deg);
  -webkit-mask:radial-gradient(circle, transparent 0 52%, #000 54% 78%, transparent 80%);
          mask:radial-gradient(circle, transparent 0 52%, #000 54% 78%, transparent 80%);opacity:.5}
.medal .glow{position:absolute;inset:-6%;border-radius:50%;
  background:radial-gradient(circle, rgba(120,230,255,.3) 0%, rgba(0,0,0,0) 60%)}
.medal .ring{position:absolute;inset:0;border-radius:50%;
  background:conic-gradient(from 210deg,#7a5a24,#EBCE8E,#8a6a2c,#F5E6BA,#6f5020,#EBCE8E,#7a5a24);
  box-shadow:0 0 34px rgba(255,200,110,.25), inset 0 0 20px rgba(0,0,0,.6)}
.medal .ring:after{content:"";position:absolute;inset:9px;border-radius:50%;background:#040a12;
  box-shadow:inset 0 0 40px rgba(0,0,0,.9)}
.medal .ticks{position:absolute;inset:14px;border-radius:50%;
  background:repeating-conic-gradient(from 0deg, rgba(255,235,190,.5) 0deg .8deg, transparent .8deg 6deg);
  -webkit-mask:radial-gradient(circle, transparent 0 90%, #000 91% 100%);
          mask:radial-gradient(circle, transparent 0 90%, #000 91% 100%);opacity:.45}
.medal .disc{position:absolute;inset:30px;border-radius:50%;
  background:radial-gradient(circle at 50% 42%, rgba(70,190,235,.22) 0%, rgba(10,26,36,.9) 55%, #040a0f 100%);
  box-shadow:inset 0 0 40px rgba(0,0,0,.9), 0 0 34px rgba(80,200,255,.22)}
.medal .glyph{position:absolute;inset:24%;color:#E4FAFF;
  filter:drop-shadow(0 0 20px rgba(120,230,255,.95)) drop-shadow(0 0 6px rgba(180,245,255,.8))}
.medal .glyph svg{width:100%;height:100%}
.rankRow{display:flex;align-items:center;justify-content:center;gap:16px}
.rank{font-family:cinzelB;font-size:21px;letter-spacing:3px;color:#B8CBE0}
.rankBars{display:flex;gap:6px}
.rankBars i{width:9px;height:9px;background:#41505f;transform:rotate(45deg)}
.rankBars i.on{background:#8FE6FF;box-shadow:0 0 10px #59D6FF}
.stateRow{display:flex;align-items:center;justify-content:center;gap:12px;margin-top:18px}
.pill{font-family:cinzelB;font-size:19px;letter-spacing:3px;padding:10px 26px;border-radius:3px}
.pill.on{color:#04161f;background:linear-gradient(180deg,#A9EEFF,#63CFEA);box-shadow:0 0 26px rgba(90,220,255,.4)}
.meta{display:flex;justify-content:center;gap:10px;margin-top:16px}
.chip{font-family:segoe;font-size:15px;letter-spacing:2.2px;color:#9CB1C6;
  padding:6px 13px;border:1px solid rgba(130,170,210,.22);border-radius:2px;background:rgba(12,24,38,.5)}
.req{margin-top:18px;text-align:center;font-family:segoe;font-size:19px;letter-spacing:.3px;color:#7BE3A8}
.req b{font-family:segoeB;letter-spacing:.6px}
.desc{margin-top:15px;font-family:segoe;font-size:26px;line-height:1.5;color:#D6E0EC;text-align:left;padding:0 2px}
.desc b{font-family:segoeB;color:#FFE9BE;font-weight:600}
.flavor{margin-top:14px;padding:0 2px;font-family:imfell;font-style:italic;font-size:22px;line-height:1.35;color:#93A7BD}
.btnPrimary{margin-top:22px;width:100%;height:76px;display:flex;align-items:center;justify-content:center;
  font-family:cinzelB;font-size:27px;letter-spacing:4px;color:#20160a;border-radius:4px;
  background:linear-gradient(180deg,#F0D9A0,#D2AC60 45%,#A9863E);border:1px solid #F6E7BE;
  box-shadow:0 0 34px rgba(240,205,130,.35), inset 0 1px 0 rgba(255,255,255,.6)}
.btnGhost{margin-top:12px;width:100%;height:60px;display:flex;align-items:center;justify-content:center;
  font-family:cinzelB;font-size:20px;letter-spacing:3px;color:#A9BFD6;border-radius:4px;
  border:1px solid rgba(120,170,215,.3);background:rgba(10,22,36,.55)}
.hint{margin-top:16px;text-align:center;font-family:segoe;font-size:15px;letter-spacing:1.6px;color:#6E8299}
`;

// ------------------------------------------------------------------ html
const TABS = [
  { k: "sagrado", n: "SAGRADO", ct: "8 / 15", sub: "Círculo 3 · 3 talentos", pct: 53 },
  { k: "protecao", n: "PROTEÇÃO", ct: "0 / 15", sub: "Nenhum ponto investido", pct: 1 },
  { k: "retrib", n: "RETRIBUIÇÃO", ct: "3 / 15", sub: "Círculo 2 · 2 talentos", pct: 20 },
];
function html() {
  const nodes = NODES.map(nodeHTML).join("");
  const twigs = TWIGS.map(twigHTML).join("");
  const tabs = TABS.map((t) => `<div class="pathTab ${t.k === "sagrado" ? "on" : ""}" style="left:${LANES[t.k].x}px;--c:${CCD[t.k].lit};--g:${CCD[t.k].glow}">
    <div class="row"><div class="nm">${t.n}</div><div class="ct">${t.ct}</div></div>
    <div class="bar"><span style="width:${t.pct}%"></span></div>
    <div class="sub">${t.sub}</div>
  </div>`).join("");
  return `<!doctype html><html lang="pt-BR"><head><meta charset="utf-8">
<style>
@font-face{font-family:cinzelB;src:url("file:///${path.join(FONTS, "Cinzel-Bold.ttf").replace(/\\/g, "/")}")}
@font-face{font-family:cinzelR;src:url("file:///${path.join(FONTS, "Cinzel-Regular.ttf").replace(/\\/g, "/")}")}
@font-face{font-family:segoe;src:url("file:///${path.join(FONTS, "SegoeUI-Regular.ttf").replace(/\\/g, "/")}")}
@font-face{font-family:segoeB;src:url("file:///${path.join(FONTS, "SegoeUI-Semibold.ttf").replace(/\\/g, "/")}")}
@font-face{font-family:imfell;src:url("file:///${path.join(FONTS, "IMFell-Regular.ttf").replace(/\\/g, "/")}")}
${CSS}</style></head><body><div id="stage">
<svg id="bg" width="${W}" height="${H}">${bgSVG()}</svg>
<svg class="streams" width="${W}" height="${H}">${streamSVG()}${twigSVG()}</svg>
<div class="pathTabs">${tabs}</div>
${coreHTML()}
${twigs}
${nodes}

<div class="nav">
  <div class="brand"><svg class="mark" viewBox="0 0 100 100"><g fill="none" stroke="currentColor" stroke-width="5"><path d="M50 8 L86 26 V54 C86 74 68 86 50 92 C32 86 14 74 14 54 V26 Z"/><path d="M50 26 L70 36 V54 C70 66 60 74 50 78 C40 74 30 66 30 54 V36 Z"/><path d="M50 44 V62 M41 53 H59"/></g></svg>
    <div class="nm">AZAATH</div></div>
  <div class="tabs">
    <div class="tab">SANTUÁRIO</div><div class="tab">GRIMÓRIO</div><div class="tab on">TALENTOS</div>
    <div class="tab">OFÍCIOS</div><div class="tab">DROPS</div><div class="tab">MASMORRAS</div>
    <div class="tab">REPUTAÇÃO</div><div class="tab">PERÍCIAS</div><div class="tab">GLADIADOR</div>
    <div class="tab">TESOURO</div><div class="tab">CRÔNICAS</div>
  </div>
  <div class="navR"><div class="icoBtn">?</div><div class="icoBtn">✕</div></div>
</div>

<div class="rail">
  <div class="kicker">PONTOS DE PODER</div>
  <div class="ptsRow"><div class="ptsBig">7</div><div class="ptsLbl">DISPONÍVEIS</div></div>
  <div class="ptsSub">11 de 18 pontos investidos</div>
  <div class="hr"></div>
  <div class="kicker">LEGENDA</div>
  <div style="height:14px"></div>
  <div class="legend">
    <div class="lg" style="--c:#FFD98A;--g:#FFAE3C"><span class="dot"></span>Corrente ativa</div>
    <div class="lg" style="--c:#8A6E44;--g:#000"><span class="dot"></span>Corrente fria</div>
    <div class="lg" style="--c:#8FE6FF;--g:#59D6FF"><span class="dot"></span>Nó selecionado</div>
    <div class="lg" style="--c:#5A6574;--g:#000"><span class="dot"></span>Nó bloqueado</div>
  </div>
  <div class="hr"></div>
  <div class="kicker">ATALHOS</div>
  <div style="height:12px"></div>
  <div class="keys">
    <div class="key"><b>CLIQUE</b> investe 1 ponto</div>
    <div class="key"><b>DIREITO</b> devolve o ponto</div>
    <div class="key"><b>ESC</b> fecha a aba</div>
  </div>
  <div class="zoom"><div class="zBtn">−</div><div style="flex:1">100%</div><div class="zBtn">+</div></div>
</div>

<div class="panel">
  <div class="corner c1"></div><div class="corner c2"></div><div class="corner c3"></div><div class="corner c4"></div>
  <div class="plaque">SAGRADO · CÍRCULO 4</div>
  <div class="title">JURAMENTO DE LUZ</div>
  <div class="medal">
    <div class="rays"></div><div class="glow"></div>
    <div class="ring"><div class="ticks"></div></div>
    <div class="disc"><div class="glyph">${glyphSVG("chalice")}</div></div>
  </div>
  <div class="rankRow"><div class="rank">GRAU 0 / 1</div><div class="rankBars"><i class="on"></i></div></div>
  <div class="stateRow"><div class="pill on">DISPONÍVEL</div></div>
  <div class="meta"><div class="chip">INSTANTÂNEO</div><div class="chip">1 HORA</div><div class="chip">40 METROS</div><div class="chip">CUSTO 1 PONTO</div></div>
  <div class="req">✓ Requer <b>8 pontos</b> em Sagrado — você tem 8</div>
  <div class="desc">Protege o aliado escolhido por <b>1 hora</b>. Enquanto durar, <b>3%</b> do dano que ele recebe é transferido para você — até <b>21</b> do seu Claro de Luz e <b>42</b> do seu Choque Sagrado. Apenas um Juramento de Luz por vez.</div>
  <div class="flavor">“O juramento não é um pedido. É uma dívida de luz.”</div>
  <div class="btnPrimary">SELAR INFUSÃO</div>
  <div class="btnGhost">PURIFICAR FLUXO</div>
  <div class="hint">ESC FECHA · CLIQUE DIREITO DESFAZ</div>
</div>

<div class="vig"></div><div class="grain"></div>
</div></body></html>`;
}

fs.writeFileSync(path.join(OUT, "talentos.html"), html(), "utf8");
const shot = path.join(OUT, "talentos-reimaginado.png");
spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
  "--allow-file-access-from-files", "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge"),
  "--window-size=" + W + "," + H, "--virtual-time-budget=9000",
  "--screenshot=" + shot, "file:///" + path.join(OUT, "talentos.html").replace(/\\/g, "/")], { stdio: "ignore" });
console.log(shot, fs.existsSync(shot));
