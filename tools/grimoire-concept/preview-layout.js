// Prévia do layout da aba Grimório (antes/depois) para conferir tamanhos de
// texto e encaixe sobre a arte real. Gera preview/layout-<modo>.html e os PNGs
// das texturas (TGA) usadas na cena; o print sai do Edge headless.
// Uso: node tools/grimoire-concept/preview-layout.js [antes|depois]
// (strings acentuadas em \uXXXX: o arquivo fica ASCII puro)
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const I = require("../sheet-concept/img");

const ROOT = path.join(__dirname, "..", "..");
const OUT = path.join(__dirname, "preview");
const TEX = path.join(OUT, "tex");
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
const M = path.join(ROOT, "AzaathUI", "Media");

function readTGA(f) {
  const b = fs.readFileSync(f), idl = b[0], type = b[2], w = b.readUInt16LE(12), h = b.readUInt16LE(14), Bp = b[16] / 8, top = (b[17] & 0x20) !== 0;
  let p = 18 + idl; const raw = [];
  if (type === 10) { while (raw.length < w * h) { const c = b[p++], n = (c & 0x7f) + 1; if (c & 0x80) { const v = b.slice(p, p + Bp); p += Bp; for (let k = 0; k < n; k++) raw.push(v); } else for (let k = 0; k < n; k++) { raw.push(b.slice(p, p + Bp)); p += Bp; } } }
  else for (let i = 0; i < w * h; i++) { raw.push(b.slice(p, p + Bp)); p += Bp; }
  const px = new Float32Array(w * h * 4);
  for (let i = 0; i < w * h; i++) { const x = i % w, y = Math.floor(i / w), yy = top ? y : h - 1 - y, o = (yy * w + x) * 4, v = raw[i]; px[o] = v[2]; px[o + 1] = v[1]; px[o + 2] = v[0]; px[o + 3] = Bp === 4 ? v[3] : 255; }
  return { w, h, px };
}

fs.mkdirSync(TEX, { recursive: true });
const g = (n) => readTGA(path.join(M, "Grimoire", n + ".tga"));
const sizes = {};
function out(name, img) { I.writePNG(path.join(TEX, name + ".png"), img); sizes[name] = img.w + "x" + img.h; }

out("medal", g("GrimMedal"));
out("seal", g("GrimSeal"));
// o selo é desenhado em 4x: o Lua mostra só o canto superior esquerdo (226x207 de arte)
out("diagram", I.crop(g("GrimDiagram"), 0, 0, 904, 828));
out("diagglow", I.crop(g("GrimDiagramGlow"), 0, 0, 904, 828));
out("iconring", g("GrimIconRing"));
out("tabs", g("GrimTabsCut"));
out("tab", g("GrimTab"));
const mg = g("GrimMesa"); out("mesa", I.crop(mg, 0, 0, 640, 348));
const hg = g("GrimHint"); out("hint", I.crop(hg, 0, 0, 1200, hg.h));
const bg = g("GrimBG");
out("bg", I.crop(bg, 0, 0, 2752, 1536));
console.log(sizes);

const T = (f) => path.join(TEX, f + ".png").replace(/\\/g, "/");
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
const FONTS = {
  cinzelB: path.join(ROOT, "AzaathUI", "Media", "Fonts", "Cinzel-Bold.ttf").replace(/\\/g, "/"),
  cinzelR: path.join(ROOT, "AzaathUI", "Media", "Fonts", "Cinzel-Regular.ttf").replace(/\\/g, "/"),
  card: path.join(ROOT, "AzaathUI", "Media", "Fonts", "SegoeUI-Semibold.ttf").replace(/\\/g, "/"),
  imfell: path.join(ROOT, "AzaathUI", "Media", "Fonts", "IMFell-Regular.ttf").replace(/\\/g, "/"),
};

// --- cena -------------------------------------------------------------------
const ART = { w: 1376, h: 768 };
const K = 1.5;

const CONTENT = {
  tabs: ["GERAL", "RETRIBUI\u00c7\u00c3O", "PROTE\u00c7\u00c3O", "SAGRADO"],
  sel: 3,
  title: "CAP\u00cdTULO III \u00b7 PROTE\u00c7\u00c3O",
  sub: "6 Feiti\u00e7os  \u00b7  T\u00e9cnicas de Prote\u00e7\u00e3o",
  medals: [
    { label: "Aura de Devo\u00e7\u00e3o", rank: "(Grau 2)", cx: 432, cy: 266 },
    { label: "Auras", rank: "", cx: 587, cy: 284 },
    { label: "B\u00ean\u00e7\u00e3o de Prote\u00e7\u00e3o", rank: "", cx: 408, cy: 402 },
    { label: "B\u00ean\u00e7\u00e3os Utilit\u00e1rias", rank: "", cx: 590, cy: 400 },
    { label: "Martelo da Justi\u00e7a", rank: "", cx: 492, cy: 510 },
  ],
  seals: [{ cx: 379, cy: 522 }, { cx: 595, cy: 518 }],
  kind: "PROTE\u00c7\u00c3O \u00b7 T\u00c9CNICA",
  name: "AURA DE DEVO\u00c7\u00c3O",
  grau: "GRAU 2",
  stats: "Instant\u00e2neo",
  desc: "Concede 160 de Armadura aos integrantes do grupo em um raio de 30 m. Jogadores s\u00f3 podem ter uma Aura de cada Paladino por vez.",
  mesa: ["BARRA 1", "BARRA 2", "BARRA 3", "LATERAL"],
  totals: "FEITI\u00c7OS 18        PASSIVAS 7        SEM ATALHO 4",
};

const INK = [0.16, 0.11, 0.08], INK_SOFT = [0.26, 0.19, 0.13], CREAM = [0.93, 0.88, 0.78];
const col = (c, a) => `rgba(${Math.round(c[0] * 255)},${Math.round(c[1] * 255)},${Math.round(c[2] * 255)},${a == null ? 1 : a})`;

const TABS = [
  { y: 263, box: [218, 243, 316, 292], cut: [215, 238, 103, 53], gem: [230, 266] },
  { y: 337, box: [207, 312, 308, 362], cut: [204, 309, 107, 57], gem: [219, 339] },
  { y: 410, box: [195, 383, 298, 433], cut: [193, 381, 108, 56], gem: [207, 410] },
  { y: 485, box: [183, 458, 298, 510], cut: [181, 456, 121, 58], gem: [196, 486] },
];
const SLOTS = [[432, 266, 423, 316], [587, 284, 587, 324], [408, 402, 405, 445], [590, 400, 588, 446], [492, 510, 491, 560]];

// ANTES = números atuais do Lua; DEPOIS = proposta.
const BASE = {
  tabFont: "cinzelB", tabSize: 13, tabMin: 9, tabTracked: true,
  tabPadL: 12, tabPadR: 5,
  label: 13.5, rank: 13, rankDy: 14, labelMaxW: 999,
  pageSize: 10, pageY: 590, pageX: 492, prevX: 452, nextX: 532,
  arrowSize: 16, arrowKind: "glyph",
  title: 18, sub: 11,
  kind: 12.5, name: 24, nameMaxW: 268, grau: 11,
  stats: 15, statsW: 330, req: 12.5, reqW: 320, desc: 13, descW: 310, descSizes: [13, 12.5, 12, 11.5],
  gap: 6, textX: 884, capBottom: 543, diagMin: 0.55,
  mesaTitle: 11.5, mesaTab: 9, mesaKey: 8.5, mesaTotals: 9,
};
const AFTER = {
  tabFont: "cinzelR", tabSize: 13.5, tabMin: 10.5, tabTracked: false,
  tabPadL: 10, tabPadR: 3,
  label: 15, rank: 13.5, rankDy: 16, labelMaxW: 150,
  pageSize: 15, pageY: 590, pageX: 492, prevX: 450, nextX: 534,
  arrowSize: 16, arrowKind: "line",
  title: 18, sub: 12.5,
  kind: 14, name: 26, nameMaxW: 310, grau: 13,
  stats: 17.5, statsW: 330, req: 14.5, reqW: 320, desc: 15.5, descW: 330, descSizes: [15.5, 15, 14.5, 14],
  gap: 5, textX: 884, capBottom: 548, diagMin: 0.5,
  mesaTitle: 12, mesaTab: 10, mesaKey: 10, mesaTotals: 10,
};

function build(cfg) {
  const el = [];
  const px = (v) => (v * K).toFixed(2) + "px";
  const pos = (x, y) => `left:${px(x)};top:${px(y)};`;
  const add = (html) => el.push(html);
  const tex = (file, x, y, w, h) => add(`<img src="${T(file)}" style="position:absolute;${pos(x, y)}width:${px(w)};height:${px(h)}">`);

  add(`<img src="${T("bg")}" style="position:absolute;left:0;top:0;width:${px(ART.w)};height:${px(ART.h)}">`);

  // marcadores (capítulos)
  TABS.forEach((b, i) => {
    const sel = (i + 1) === CONTENT.sel;
    const pull = sel ? 9 : 0;
    const cut = b.cut;
    add(`<div style="position:absolute;left:${px(cut[0] - pull)};top:${px(cut[1])};width:${px(cut[2])};height:${px(cut[3])};background:url('${T("tabs")}') no-repeat;background-size:${px(512)} ${px(64)};background-position:${px(-i * 128)} 0"></div>`);
    const badge = sel ? `<div style="position:absolute;left:${px(b.gem[0] - pull - 5)};top:${px(b.gem[1] - 5)};width:${px(10)};height:${px(10)};border-radius:50%;background:#6fe3ff;box-shadow:0 0 8px 3px rgba(95,226,255,.8)"></div>` : "";
    const x0 = b.gem[0] + cfg.tabPadL, x1 = b.box[2] - cfg.tabPadR;
    const label = cfg.tabTracked ? CONTENT.tabs[i].split("").join(" ") : CONTENT.tabs[i];
    add(`<div class="txt" data-font="${cfg.tabFont}" data-size="${cfg.tabSize}" data-min="${cfg.tabMin}" data-max="${x1 - x0}" style="position:absolute;left:${px((x0 + x1) / 2 - pull)};top:${px(b.y)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(CREAM)};text-shadow:${px(1)} ${px(-1)} 0 rgba(0,0,0,.85)">${esc(label)}</div>${badge}`);
  });

  // página esquerda
  add(`<div class="txt" data-font="cinzelB" data-size="${cfg.title}" style="position:absolute;left:${px(507)};top:${px(190)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK)}">${esc(CONTENT.title)}</div>`);
  add(`<div class="txt" data-font="card" data-size="${cfg.sub}" style="position:absolute;left:${px(506)};top:${px(210)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK_SOFT)}">${esc(CONTENT.sub)}</div>`);

  const icon = (cx, cy, size, file) => {
    add(`<div style="position:absolute;left:${px(cx - size / 2)};top:${px(cy - size / 2)};width:${px(size)};height:${px(size)};border-radius:50%;background:radial-gradient(circle at 40% 35%,#5d4a63,#221a2c 70%)"></div>`);
    add(`<img src="${T(file)}" style="position:absolute;left:${px(cx - size / 2)};top:${px(cy - size / 2)};width:${px(size)};height:${px(size)}">`);
  };
  const medal = (cx, cy, size, file, label, rank, lx, ly, rankDy) => {
    icon(cx, cy, size, file);
    if (label) add(`<div class="txt" data-font="card" data-size="${cfg.label}" data-min="10" data-max="${cfg.labelMaxW}" style="position:absolute;left:${px(lx)};top:${px(ly)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK)}">${esc(label)}</div>`);
    if (rank) add(`<div class="txt" data-font="card" data-size="${cfg.rank}" style="position:absolute;left:${px(lx)};top:${px(ly + rankDy)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK)}">${esc(rank)}</div>`);
  };
  CONTENT.medals.forEach((m, i) => { const s = SLOTS[i]; medal(m.cx, m.cy, 80, "medal", m.label, m.rank, s[2], s[3], cfg.rankDy); });
  CONTENT.seals.forEach((s) => icon(s.cx, s.cy, 63, "seal"));

  // navegação de páginas
  add(`<div class="txt" data-font="cinzelB" data-size="${cfg.pageSize}" style="position:absolute;left:${px(cfg.pageX)};top:${px(cfg.pageY)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK)}">I / II</div>`);
  const chev = (cx, dir, alpha) => {
    if (cfg.arrowKind === "glyph") {
      add(`<div class="txt" data-font="cinzelB" data-size="${cfg.arrowSize}" style="position:absolute;left:${px(cx)};top:${px(cfg.pageY)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK, alpha)}">${dir > 0 ? "&rsaquo;" : "&lsaquo;"}</div>`);
    } else {
      const w = 9, h = 12, cy2 = cfg.pageY - h / 2, cx2 = cx - w / 2;
      const pts = dir > 0 ? `2,1 8,6 2,11` : `8,1 2,6 8,11`;
      add(`<svg viewBox="0 0 10 12" style="position:absolute;left:${px(cx2)};top:${px(cy2)};width:${px(w)};height:${px(h)};opacity:${alpha}"><polyline points="${pts}" fill="none" stroke="${col(INK)}" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>`);
    }
  };
  chev(cfg.prevX, -1, 1);
  chev(cfg.nextX, 1, 0.35);

  // página direita: cabeçalho
  add(`<div class="txt" data-font="cinzelR" data-size="${cfg.kind}" style="position:absolute;left:${px(858)};top:${px(184)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK_SOFT)}">${esc(CONTENT.kind)}</div>`);
  add(`<div class="txt" data-font="cinzelB" data-size="${cfg.name}" data-min="14" data-max="${cfg.nameMaxW}" style="position:absolute;left:${px(860)};top:${px(207)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK)}">${esc(CONTENT.name)}</div>`);
  add(`<div class="txt" data-font="cinzelR" data-size="${cfg.grau}" style="position:absolute;left:${px(868)};top:${px(226)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK_SOFT)}">${esc(CONTENT.grau)}</div>`);

  // diagrama + bloco de texto (escala calculada como no FitRight)
  add(`<img id="diag" src="${T("diagram")}" style="position:absolute;">`);
  add(`<img id="diagglow" src="${T("diagglow")}" style="position:absolute;opacity:.95">`);
  add(`<div id="iconholder" style="position:absolute;"><img src="${T("iconring")}" style="position:absolute;inset:0;width:100%;height:100%"><div style="position:absolute;left:50%;top:50%;width:62%;height:62%;transform:translate(-50%,-50%);border-radius:50%;background:radial-gradient(circle at 40% 35%,#63496b,#1d1526 70%)"></div></div>`);
  add(`<div id="texts"></div>`);
  add(`<div id="fit" data-cfg='${JSON.stringify({
    textX: cfg.textX, gap: cfg.gap, capBottom: cfg.capBottom, diagMin: cfg.diagMin, descSizes: cfg.descSizes,
    blocks: [
      { key: "stats", w: cfg.statsW, text: CONTENT.stats, font: "imfell", size: cfg.stats, color: INK },
      { key: "req", w: cfg.reqW, text: "", font: "card", size: cfg.req, color: INK_SOFT },
      { key: "desc", w: cfg.descW, text: CONTENT.desc, font: "card", size: cfg.desc, color: INK },
    ],
  })}'></div>`);
  add(`<img src="${T("hint")}" style="position:absolute;left:${px(735)};top:${px(553)};width:${px(300)};height:${px(32)}">`);

  // mesa de runas
  tex("mesa", 1040, 574, 320, 174);
  add(`<div class="txt" data-font="cinzelB" data-size="${cfg.mesaTitle}" style="position:absolute;left:${px(1200)};top:${px(594)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(INK)}">MESA DE RUNAS</div>`);
  [1093, 1161, 1229, 1297].forEach((x, i) => {
    add(`<img src="${T("tab")}" style="position:absolute;left:${px(x)};top:${px(616)};width:${px(66)};height:${px(26)}">`);
    add(`<div class="txt" data-font="cinzelR" data-size="${cfg.mesaTab}" data-max="${i < 3 ? 50 : 56}" data-min="${cfg.mesaTab}" style="position:absolute;left:${px(x + 33 + 6)};top:${px(629)};white-space:nowrap;transform:translate(-50%,-50%);color:${col(CREAM)};text-shadow:${px(1)} ${px(-1)} 0 rgba(0,0,0,.85)">${esc(CONTENT.mesa[i])}</div>`);
  });
  [657, 709].forEach((y) => [1080, 1128, 1176, 1224, 1272, 1320].forEach((x, i) => {
    add(`<img src="${T("medal")}" style="position:absolute;left:${px(x - 23)};top:${px(y - 23)};width:${px(46)};height:${px(46)}">`);
    add(`<div style="position:absolute;left:${px(x - 14)};top:${px(y - 14)};width:${px(28)};height:${px(28)};border-radius:50%;background:#2c2029"></div>`);
    add(`<div class="txt" data-font="card" data-size="${cfg.mesaKey}" style="position:absolute;left:${px(x + 17)};top:${px(y + 15)};transform:translate(-50%,-50%);width:${px(16)};height:${px(16)};line-height:${px(16)};text-align:center;border-radius:50%;background:rgba(219,196,153,.95);color:${col(INK)}">${i + 1}</div>`);
  }));
  add(`<div class="txt" data-font="cinzelB" data-size="${cfg.mesaTotals}" style="position:absolute;left:${px(617)};top:${px(727)};white-space:nowrap;transform:translate(-50%,-50%);color:rgba(158,161,168,1)">${esc(CONTENT.totals)}</div>`);

  return el.join("\n");
}

const SCRIPT = `
const K = ${K};
function px(v){return (v*K)+"px";}
(async () => {
await Promise.all(["cinzelB", "cinzelR", "card", "imfell"].map((f) => document.fonts.load("20px " + f)));
document.querySelectorAll('.txt').forEach(el=>{ if(el.dataset.font) el.style.fontFamily = el.dataset.font; });
function fitOne(el){
  const size0 = parseFloat(el.dataset.size), min = parseFloat(el.dataset.min||size0), max = parseFloat(el.dataset.max||0);
  let size = size0;
  el.style.fontSize = px(size);
  if(!max) return;
  while(size > min && el.getBoundingClientRect().width/K > max){ size -= 0.5; el.style.fontSize = px(size); }
}
document.querySelectorAll('.txt').forEach(fitOne);
const fit = JSON.parse(document.getElementById('fit').dataset.cfg);
const texts = document.getElementById('texts');
const made = [];
fit.blocks.forEach(b=>{
  const d = document.createElement('div');
  d.className = 'txt';
  d.style.cssText = 'position:absolute;white-space:normal;text-align:center;width:'+px(b.w)+';left:'+px(fit.textX)+';transform:translateX(-50%);font-size:'+px(b.size)+';font-family:'+b.font+';color:rgb('+b.color.map(c=>Math.round(c*255)).join(',')+')';
  d.textContent = b.text;
  texts.appendChild(d);
  made.push({el:d, key:b.key});
});
const measure = ()=>{ const hs={}; made.forEach(m=>{ hs[m.key] = m.el.textContent ? m.el.getBoundingClientRect().height/K : 0; }); return hs; };
const DIAG=[755,230,226,207], INK_H=197;
const textTop = s => DIAG[1] + 6*(1-s) + INK_H*s + 8;
const room = s => fit.capBottom - textTop(s);
let s = 1;
const desc = made.find(m=>m.key==='desc');
for(let i=0;i<fit.descSizes.length;i++){
  desc.el.style.fontSize = px(fit.descSizes[i]);
  const hs = measure();
  let total = 0;
  made.forEach(m=>{ if(hs[m.key] > 0) total += hs[m.key] + fit.gap; });
  s = Math.min(1, Math.max(fit.diagMin, (room(0)-total)/(room(0)-room(1))));
  if(room(s) >= total) break;
}
const dw = DIAG[2]*s, dh = DIAG[3]*s, dleft = DIAG[0]+DIAG[2]/2-dw/2, dtop = DIAG[1]+6*(1-s);
const dg = document.getElementById('diag');
dg.style.cssText = 'position:absolute;left:'+px(dleft)+';top:'+px(dtop)+';width:'+px(dw)+';height:'+px(dh);
const gl = document.getElementById('diagglow');
gl.style.cssText = 'position:absolute;left:'+px(dleft)+';top:'+px(dtop)+';width:'+px(dw)+';height:'+px(dh)+';opacity:.95';
const ih = document.getElementById('iconholder');
ih.style.cssText = 'position:absolute;left:'+px(dleft+112.5*s-31*s)+';top:'+px(dtop+98*s-31*s)+';width:'+px(62*s)+';height:'+px(62*s);
let y = textTop(s);
made.forEach(m=>{ if(!m.el.textContent){ m.el.style.display='none'; return; } m.el.style.top = px(y); y += m.el.getBoundingClientRect().height/K + fit.gap; });
document.documentElement.dataset.diagScale = s.toFixed(2);
document.documentElement.dataset.descSize = desc.el.style.fontSize;
document.title = [...document.querySelectorAll('.txt')].map(t => t.textContent.slice(0, 10) + ':' + Math.round(t.getBoundingClientRect().width / K) + '/' + t.style.fontSize).join(' | ');
})();
`;

function html(cfg) {
  return `<!doctype html><html><head><meta charset="utf-8"><style>
@font-face{font-family:cinzelB;src:url("file:///${FONTS.cinzelB}")}
@font-face{font-family:cinzelR;src:url("file:///${FONTS.cinzelR}")}
@font-face{font-family:card;src:url("file:///${FONTS.card}")}
@font-face{font-family:imfell;src:url("file:///${FONTS.imfell}")}
*{margin:0;padding:0;box-sizing:border-box}
body{width:${ART.w * K}px;height:${ART.h * K}px;overflow:hidden;background:#000}
#stage{position:relative;width:${ART.w * K}px;height:${ART.h * K}px}
.txt{font-family:cinzelB;line-height:1.25;font-synthesis:none}
</style></head><body><div id="stage">
${build(cfg)}
</div><script>${SCRIPT}</script></body></html>`;
}

const which = (process.argv[2] || "depois").toLowerCase();
const variant = (process.argv[3] || "").toLowerCase();
if (variant === "longo") {
  CONTENT.kind = "PROTE\u00c7\u00c3O \u00b7 T\u00c9CNICA";
  CONTENT.name = "B\u00caN\u00c7\u00c3O DE PROTE\u00c7\u00c3O SUPERIOR";
  CONTENT.stats = "315 de Mana   \u00b7   30 m   \u00b7   1,5 s de conjura\u00e7\u00e3o   \u00b7   Instant\u00e2neo";
  CONTENT.desc = "Concede 160 de Armadura aos integrantes do grupo em um raio de 30 m por 30 min. Jogadores s\u00f3 podem ter uma Aura de cada Paladino por vez. Enquanto ativa, a aura tamb\u00e9m reduz o dano recebido em 3% e aumenta a cura recebida por todos os membros do grupo.";
  CONTENT.medals[1].label = "B\u00ean\u00e7\u00e3os Utilit\u00e1rias Avan\u00e7adas";
  CONTENT.medals[1].rank = "(Grau 3)";
}
const tag = variant ? "-" + variant : "";
let cfg = ({ antes: BASE, depois: AFTER })[which] || AFTER;
if (variant === "semtrack") cfg = Object.assign({}, cfg, { tabTracked: false, tabSize: 13.5 });
fs.writeFileSync(path.join(OUT, "layout-" + which + tag + ".html"), html(cfg));
console.log("html ok", which + tag);
if (!process.argv.includes("--no-shot")) {
  const shot = path.join(OUT, "layout-" + which + tag + ".png");
  spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
    "--allow-file-access-from-files", "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge"),
    "--window-size=" + Math.round(ART.w * K) + "," + Math.round(ART.h * K), "--virtual-time-budget=6000",
    "--screenshot=" + shot, "file:///" + path.join(OUT, "layout-" + which + tag + ".html").replace(/\\/g, "/")], { stdio: "ignore" });
  console.log("print", shot);
}

