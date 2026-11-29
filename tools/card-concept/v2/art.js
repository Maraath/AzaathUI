// Texturas do card de detalhes v2 (Crisol de Talentos) — só a decoração fixa;
// textos, ícone, pips e barra de estado são desenhados pelo jogo em Panel.lua.
//
//   TalentBG.tga         card inteiro SEM conteúdo (coroa, corpo, molduras, cantos)
//   TalentArtIcons.tga   só o brilho ciano das runas da coroa (pulsa no jogo)
//   TalentBtn.tga        3 pratos do botão principal (ciano / ouro / apagado)
//   TalentPips.tga       3 losangos de grau (aceso / apagado / prévia)
//   TalentEmbRing.tga    aro dourado do emblema
//   TalentEmbRunes.tga   ticks + runas do emblema (gira no jogo)
//   TalentFlank.tga      filete com losango (placa e linha de estado)
//   TalentRule.tga       régua com losango no meio
//   TalentBar.tga        barra vertical com pontas esmaecidas
//
// Uso: node tools/card-concept/v2/art.js
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const I = require("../../sheet-concept/img");
const { readPNG } = require("../../grimoire-concept/png");

const ROOT = path.join(__dirname, "..", "..", "..");
const FONTS = path.join(ROOT, "AzaathUI", "Media", "Fonts");
const WS = path.join(ROOT, "AzaathUI", "Media", "Talents");
const GAME = "C:\\Program Files (x86)\\World of Warcraft\\_forever_\\Interface\\AddOns\\AzaathUI\\Media\\Talents";
const PREV = path.join(__dirname, "preview");
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";
fs.mkdirSync(PREV, { recursive: true });

const f = (n) => "file:///" + path.join(FONTS, n).replace(/\\/g, "/");
const img = (n) => "file:///" + path.join(__dirname, n).replace(/\\/g, "/");

function shoot(html, file, w, h, dsf = 1) {
  const hf = file.replace(/\.png$/, ".html");
  fs.writeFileSync(hf, html, "utf8");
  spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=" + dsf,
    "--default-background-color=00000000", "--allow-file-access-from-files",
    "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge-v2"),
    "--window-size=" + w + "," + h, "--virtual-time-budget=5000",
    "--screenshot=" + file, "file:///" + hf.replace(/\\/g, "/")], { stdio: "ignore" });
  return readPNG(file);
}

const page = (inner, w, h) => `<!doctype html><html><head><meta charset="utf-8"><style>
*{margin:0;padding:0;box-sizing:border-box}
html,body{width:${w}px;height:${h}px;overflow:hidden;background:transparent}
</style></head><body>${inner}</body></html>`;

function save(name, im, x = 0, y = 0) {
  const out = path.join(WS, name + ".tga");
  I.writeTGA(out, im);
  try { I.writeTGA(path.join(GAME, name + ".tga"), im); } catch (e) { /* jogo fechado */ }
  I.writePNG(path.join(PREV, name + ".png"), im);
  console.log(name, im.w + "x" + im.h);
}
function blit(dst, src, x, y) {
  for (let j = 0; j < src.h; j++) for (let i = 0; i < src.w; i++) {
    const dx = x + i, dy = y + j;
    if (dx < 0 || dy < 0 || dx >= dst.w || dy >= dst.h) continue;
    const s = (j * src.w + i) * 4, d = (dy * dst.w + dx) * 4;
    for (let k = 0; k < 4; k++) dst.px[d + k] = src.px[s + k];
  }
}

// ---------------------------------------------------------------------------
// 1. Card (300x577 de arte -> textura 512x985 dentro de 512x1024)
// ---------------------------------------------------------------------------
const CARD_CSS = `
.body{position:absolute;left:0;top:81px;width:300px;height:496px;border-radius:9px;
  background:
    radial-gradient(120% 55% at 50% -6%,rgba(96,168,214,.20),transparent 62%),
    radial-gradient(95% 40% at 50% 104%,rgba(52,128,180,.14),transparent 72%),
    linear-gradient(180deg,#0d1b29 0%,#0a1622 42%,#060d16 100%);
  box-shadow:
    inset 0 0 26px rgba(0,0,0,.72),
    inset 0 1px 0 rgba(190,225,255,.10),
    0 6px 26px rgba(0,0,0,.55),
    0 0 34px rgba(64,150,210,.16);}
.body:before{content:"";position:absolute;inset:0;border-radius:9px;
  background:radial-gradient(140% 90% at 50% 0%,rgba(255,255,255,.06),transparent 55%)}
.sheen{position:absolute;inset:0;border-radius:9px;overflow:hidden}
.sheen:before{content:"";position:absolute;left:-60%;top:-40%;width:150%;height:190%;
  background:linear-gradient(105deg,transparent 38%,rgba(196,236,255,.10) 47%,rgba(255,255,255,.14) 50%,rgba(196,236,255,.08) 53%,transparent 62%)}
.rim{position:absolute;inset:0;border-radius:9px;border:1px solid rgba(216,184,118,.62);
  box-shadow:inset 0 0 0 1px rgba(120,215,255,.14),0 0 12px rgba(150,205,255,.10)}
.rimIn{position:absolute;inset:4px;border-radius:6px;border:1px solid rgba(126,220,255,.20)}
.cb{position:absolute;width:13px;height:13px;border:1px solid rgba(240,214,158,.85);filter:drop-shadow(0 0 3px rgba(255,214,140,.5))}
.cb.tl{left:-1px;top:-1px;border-right:0;border-bottom:0;border-top-left-radius:7px}
.cb.tr{right:-1px;top:-1px;border-left:0;border-bottom:0;border-top-right-radius:7px}
.cb.bl{left:-1px;bottom:-1px;border-right:0;border-top:0;border-bottom-left-radius:7px}
.cb.br{right:-1px;bottom:-1px;border-left:0;border-top:0;border-bottom-right-radius:7px}
.ghostLine{position:absolute;left:16px;right:16px;top:524px;height:1px;
  background:linear-gradient(90deg,transparent,rgba(150,200,230,.22) 20%,rgba(150,200,230,.22) 80%,transparent)}
.crown{position:absolute;left:0;top:0;width:300px;height:auto;z-index:3;filter:drop-shadow(0 0 7px rgba(120,210,255,.20))}
.crownGlow{position:absolute;left:50%;top:44px;width:250px;height:150px;margin-left:-125px;z-index:2;
  border-radius:50%;background:radial-gradient(closest-side,rgba(120,220,255,.16),rgba(90,180,240,.05) 55%,transparent 72%);
  mix-blend-mode:screen;filter:blur(4px)}
`;
const cardHTML = page(`<div style="position:relative;width:300px;height:577px">
  <div class="body"><div class="sheen"></div><div class="rim"></div><div class="rimIn"></div>
    <i class="cb tl"></i><i class="cb tr"></i><i class="cb bl"></i><i class="cb br"></i></div>
  <div class="ghostLine"></div>
  <img class="crown" src="${img("crown-src.png")}">
  <div class="crownGlow"></div>
</div>`, 300, 577).replace("</style>", CARD_CSS + "</style>");

const cardBig = shoot(cardHTML, path.join(PREV, "card-art-2x.png"), 300, 577, 2);

// brilho das runas: só o ciano da coroa (y < 200 em 2x)
const glowBig = I.create(cardBig.w, cardBig.h);
for (let y = 0; y < 200; y++) for (let x = 0; x < cardBig.w; x++) {
  const o = (y * cardBig.w + x) * 4;
  const r = cardBig.px[o], g = cardBig.px[o + 1], b = cardBig.px[o + 2], a = cardBig.px[o + 3];
  if (a < 8) continue;
  const ex = Math.max(0, Math.min(g, b) - r - 20);
  const k = Math.max(0, Math.min(1, ex / 70)) * (a / 255);
  if (k < 0.04) continue;
  glowBig.px[o] = Math.min(255, r * 1.1);
  glowBig.px[o + 1] = Math.min(255, g * 1.15);
  glowBig.px[o + 2] = Math.min(255, b * 1.2);
  glowBig.px[o + 3] = 255 * k;
}

const TW = 512, TH = 985;
function cardTex(im) {
  const out = I.create(TW, 1024);
  blit(out, I.resize(im, TW, TH), 0, 0);
  return out;
}
save("TalentBG", cardTex(cardBig));
save("TalentArtIcons", cardTex(glowBig));

// ---------------------------------------------------------------------------
// 2. Prato do botão: 3 variações principais (ciano / ouro / apagado) +
//    2 botões do rodapé (vermelho = Purificar, azul = Selar) em 512x512
// ---------------------------------------------------------------------------
const btnCSS = (inner, tone) => {
  const T = {
    cyan: ["rgba(30,88,116,.92)", "rgba(10,34,50,.96)", "rgba(124,228,255,.72)",
      "rgba(210,250,255,.35)", "rgba(80,210,255,.22)", "linear-gradient(135deg,#e8fdff,#63d8ff)"],
    gold: ["rgba(96,74,36,.92)", "rgba(38,28,14,.96)", "rgba(240,214,158,.75)",
      "rgba(255,244,214,.35)", "rgba(255,214,140,.18)", "linear-gradient(135deg,#fff4d8,#e0b970)"],
    off: ["rgba(28,40,54,.90)", "rgba(10,18,26,.96)", "rgba(140,160,180,.35)",
      "rgba(255,255,255,.12)", "rgba(255,255,255,.05)", "linear-gradient(135deg,#8fa2b3,#55687a)"],
  }[tone];
  return page(`<div style="position:relative;width:268px;height:47px;border-radius:5px;
    background:linear-gradient(180deg,${T[0]},${T[1]});
    border:1px solid ${T[2]};
    box-shadow:inset 0 1px 0 ${T[3]},inset 0 0 20px ${T[4]};">
    <div style="position:absolute;inset:3px;border-radius:3px;border:1px solid rgba(160,240,255,.18)"></div>
    <i style="position:absolute;top:50%;margin-top:-4px;left:7px;width:8px;height:8px;transform:rotate(45deg);background:${T[5]};box-shadow:0 0 10px rgba(110,225,255,.8)"></i>
    <i style="position:absolute;top:50%;margin-top:-4px;right:7px;width:8px;height:8px;transform:rotate(45deg);background:${T[5]};box-shadow:0 0 10px rgba(110,225,255,.8)"></i>
  </div>`, 268, 47);
};
const subBtnCSS = (tone) => {
  const T = {
    red: ["rgba(112,28,32,.94)", "rgba(42,9,12,.97)", "rgba(255,108,98,.78)",
      "rgba(255,205,198,.32)", "rgba(225,55,48,.24)", "rgba(255,155,145,.20)"],
    blue: ["rgba(24,74,132,.94)", "rgba(8,26,54,.97)", "rgba(92,182,255,.80)",
      "rgba(198,234,255,.34)", "rgba(52,148,255,.26)", "rgba(140,210,255,.22)"],
  }[tone];
  return page(`<div style="position:relative;width:130px;height:28px;border-radius:4px;
    background:linear-gradient(180deg,${T[0]},${T[1]});
    border:1px solid ${T[2]};
    box-shadow:inset 0 1px 0 ${T[3]},inset 0 0 14px ${T[4]};">
    <div style="position:absolute;inset:2px;border-radius:2px;border:1px solid ${T[5]}"></div>
  </div>`, 130, 28);
};
const BTN = I.create(512, 512);
[["cyan", 0], ["gold", 128], ["off", 256]].forEach(([tone, row]) => {
  const im = shoot(btnCSS(null, tone), path.join(PREV, "btn-" + tone + ".png"), 268, 47, 2);
  blit(BTN, I.resize(im, 512, 90), 0, row);
});
[["red", 0], ["blue", 256]].forEach(([tone, col]) => {
  const im = shoot(subBtnCSS(tone), path.join(PREV, "btn-" + tone + ".png"), 130, 28, 2);
  blit(BTN, I.resize(im, 248, 56), col, 384);
});
save("TalentBtn", BTN);

// ---------------------------------------------------------------------------
// 3. Losangos de grau: aceso / apagado / prévia em 256x64
// ---------------------------------------------------------------------------
const pipSVG = (i, kind) => {
  const x = i * 64 + 32;
  if (kind === "on") return `<g><path d="M${x} 4 L60 32 L${x} 60 L4 32 Z" fill="url(#g1)" stroke="#f7e2b4" stroke-width="2"/>
    <path d="M${x} 12 L52 32 L${x} 52 L12 32 Z" fill="none" stroke="rgba(255,255,255,.55)" stroke-width="1"/></g>`;
  if (kind === "next") return `<path d="M${x} 5 L59 32 L${x} 59 L5 32 Z" fill="rgba(34,80,102,.35)" stroke="rgba(140,232,255,.55)" stroke-width="2" stroke-dasharray="6 4"/>`;
  return `<path d="M${x} 6 L58 32 L${x} 58 L6 32 Z" fill="rgba(18,30,44,.78)" stroke="rgba(214,184,120,.45)" stroke-width="2"/>`;
};
const pipHTML = page(`<svg width="256" height="64" xmlns="http://www.w3.org/2000/svg">
  <defs><linearGradient id="g1" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#fff3cf"/><stop offset="1" stop-color="#d4a457"/></linearGradient></defs>
  ${pipSVG(0, "on")}${pipSVG(1, "off")}${pipSVG(2, "next")}
</svg>`, 256, 64);
save("TalentPips", I.resize(shoot(pipHTML, path.join(PREV, "pips-2x.png"), 256, 64, 2), 256, 64));

// ---------------------------------------------------------------------------
// 4. Aro do emblema: aro dourado + ticks/runas
// ---------------------------------------------------------------------------
const RUNES = [
  "M50 8 L50 92 M28 34 L50 8 L72 34", "M22 14 L78 14 L22 86 L78 86",
  "M50 10 L50 90 M24 50 L76 50", "M26 88 L50 12 L74 88 M36 60 L64 60",
  "M50 12 L74 50 L50 88 L26 50 Z", "M26 20 L74 20 M26 20 L74 80 M26 80 L74 80",
  "M32 14 L32 86 M68 14 L68 86 M32 50 L68 50", "M50 14 L50 50 L80 50 M50 50 L20 50",
];
function runeRing(cx, cy, r, n, size) {
  let s = "";
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2 - Math.PI / 2;
    const x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r, rot = (a * 180) / Math.PI + 90;
    s += `<g transform="translate(${x.toFixed(2)} ${y.toFixed(2)}) rotate(${rot.toFixed(1)}) scale(${(size / 100).toFixed(4)}) translate(-50 -50)">
      <path d="${RUNES[i % RUNES.length]}" fill="none" stroke="#fff" stroke-width="9" stroke-linecap="square"/></g>`;
  }
  return s;
}
function ticksSVG(cx, cy, r0, r1, n, w) {
  let s = "";
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    s += `<line x1="${(cx + Math.cos(a) * r0).toFixed(2)}" y1="${(cy + Math.sin(a) * r0).toFixed(2)}"
      x2="${(cx + Math.cos(a) * r1).toFixed(2)}" y2="${(cy + Math.sin(a) * r1).toFixed(2)}" stroke="#fff" stroke-width="${w}"/>`;
  }
  return s;
}
save("TalentEmbRing", shoot(page(`<svg width="256" height="256">
  <circle cx="128" cy="128" r="118" fill="none" stroke="#fff" stroke-width="2.4"/>
  <circle cx="128" cy="128" r="112" fill="none" stroke="#fff" stroke-width="0.9" opacity=".55"/>
  <path d="M128 3 L139 17 L128 31 L117 17 Z" fill="#fff"/>
  <path d="M128 225 L139 239 L128 253 L117 239 Z" fill="#fff"/>
</svg>`, 256, 256), path.join(PREV, "ring.png"), 256, 256, 2));

save("TalentEmbRunes", shoot(page(`<svg width="256" height="256">
  <circle cx="128" cy="128" r="85" fill="none" stroke="#fff" stroke-width="1"/>
  ${ticksSVG(128, 128, 101, 115, 40, 1.7)}
  ${runeRing(128, 128, 96, 10, 18)}
</svg>`, 256, 256), path.join(PREV, "runes.png"), 256, 256, 2));

// ---------------------------------------------------------------------------
// 5. Filetes, régua e barra
// ---------------------------------------------------------------------------
save("TalentFlank", shoot(page(`<div style="position:relative;width:128px;height:32px">
  <div style="position:absolute;left:0;top:15.5px;width:104px;height:1px;background:
    linear-gradient(90deg,rgba(255,255,255,0),rgba(255,255,255,.85))"></div>
  <div style="position:absolute;left:109px;top:11px;width:10px;height:10px;transform:rotate(45deg);
    background:rgba(255,255,255,.92)"></div>
</div>`, 128, 32), path.join(PREV, "flank.png"), 128, 32, 1));

save("TalentRule", shoot(page(`<div style="position:relative;width:256px;height:16px">
  <div style="position:absolute;left:0;right:0;top:7.5px;height:1px;background:
    linear-gradient(90deg,rgba(255,255,255,0),rgba(255,255,255,.55) 18%,rgba(255,255,255,.55) 82%,rgba(255,255,255,0))"></div>
  <div style="position:absolute;left:125px;top:3px;width:10px;height:10px;transform:rotate(45deg);
    border:1px solid rgba(255,255,255,.9);background:#0a1522"></div>
</div>`, 256, 16), path.join(PREV, "rule.png"), 256, 16, 1));

save("TalentBar", shoot(page(`<div style="width:8px;height:256px;background:
  linear-gradient(180deg,rgba(255,255,255,0) 0%,rgba(255,255,255,.9) 18%,rgba(255,255,255,.9) 82%,rgba(255,255,255,0) 100%)"></div>`, 8, 256),
  path.join(PREV, "bar.png"), 8, 256, 1));
