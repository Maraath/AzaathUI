// Arte do painel de configuração (/azaath) e do assistente Primeiros Passos (/azaath setup).
// Cada peça é desenhada em SVG, renderizada pelo Edge sem janela (fundo transparente, escala 2)
// e recortada para Media/ConfigUI/<nome>.tga (projeto e pasta do jogo) + preview.png.
//   node tools/configui-art/gen.js      (o Edge só grava fora do sandbox do Bash)
// Peças claras/cinzas (StepGem, StepRing, EmblemRing, NavSel) são tingidas no jogo com SetVertexColor.
"use strict";
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");
const I = require("../sheet-concept/img");
const { readPNG } = require("../grimoire-concept/png");

const DIR = __dirname;
const ROOT = path.resolve(DIR, "../..");
const EDGE = "C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe";
const OUTS = [path.join(ROOT, "AzaathUI/Media/ConfigUI"),
  "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/AzaathUI/Media/ConfigUI"];
const SCALE = 2;

// paleta Azaath (ouro velho, bronze oxidado, obsidiana-petróleo e cristal ciano)
const G = "#c9a86b", GL = "#f3dca6", GD = "#6e5630", AM = "#f5c761", AMD = "#a8741e", INK = "#06090f";
const CY = "#4de8f0", CYL = "#c2fbff", CYD = "#166878";

const P = [];
// half = grava com metade da resolução (fundos grandes, sem detalhe fino)
const piece = (name, w, h, body, half) => P.push({ name, w, h, half, html: svg(w, h, body) });
const svg = (w, h, body) => `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" xmlns="http://www.w3.org/2000/svg">
<defs>
 <filter id="g1" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="1" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
 <filter id="g3" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="3" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
 <filter id="soft" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="14"/></filter>
 <linearGradient id="gold" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${GL}"/><stop offset=".5" stop-color="${G}"/><stop offset="1" stop-color="${GD}"/></linearGradient>
 <linearGradient id="goldH" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${G}" stop-opacity="0"/><stop offset=".5" stop-color="${GL}"/><stop offset="1" stop-color="${G}" stop-opacity="0"/></linearGradient>
 <linearGradient id="gem" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff3c8"/><stop offset=".45" stop-color="${AM}"/><stop offset="1" stop-color="${AMD}"/></linearGradient>
 <radialGradient id="haze" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="${AM}" stop-opacity=".55"/><stop offset="1" stop-color="${AM}" stop-opacity="0"/></radialGradient>
 <radialGradient id="cyHaze" cx=".5" cy=".5" r=".5"><stop offset="0" stop-color="${CY}" stop-opacity=".50"/><stop offset="1" stop-color="${CY}" stop-opacity="0"/></radialGradient>
</defs>${body}</svg>`;

const rad = (d) => d * Math.PI / 180;
const at = (cx, cy, r, d) => [cx + r * Math.cos(rad(d)), cy + r * Math.sin(rad(d))];
const f = (n) => n.toFixed(2);
// losango facetado (4 faces com luz vinda de cima à esquerda)
const facet = (cx, cy, rx, ry, cols) => {
  const T = [cx, cy - ry], R = [cx + rx, cy], B = [cx, cy + ry], L = [cx - rx, cy], C = [cx, cy];
  const tri = (a, b, c, col) => `<polygon points="${a.map(f)} ${b.map(f)} ${c.map(f)}" fill="${col}"/>`;
  return tri(L, T, C, cols[0]) + tri(T, R, C, cols[1]) + tri(R, B, C, cols[2]) + tri(B, L, C, cols[3]);
};
const diamond = (cx, cy, r, attrs) => `<polygon points="${f(cx)},${f(cy - r)} ${f(cx + r)},${f(cy)} ${f(cx)},${f(cy + r)} ${f(cx - r)},${f(cy)}" ${attrs}/>`;
// runa geométrica (traços curtos dentro de uma caixa s x s, centrada em cx,cy, girada deg)
const RUNES = [
  "M0 -5 V5 M0 -5 L3 -2 M0 0 L-3 3", "M-3 -5 V5 M-3 -1 L3 -5 M-3 -1 L3 5", "M0 -5 L3 0 L0 5 L-3 0 Z",
  "M-3 -5 L3 5 M3 -5 L-3 5 M-3 0 H3", "M0 -5 V5 M-3 -2 L0 -5 L3 -2", "M-3 5 V-5 L3 -1 L-3 2",
  "M-3 -4 H3 M0 -4 V5 M-3 5 H3", "M-3 -5 L0 0 L3 -5 M0 0 V5",
];
const rune = (cx, cy, i, deg, col, op) =>
  `<path d="${RUNES[i % RUNES.length]}" transform="translate(${f(cx)} ${f(cy)}) rotate(${f(deg)})" fill="none" stroke="${col}" stroke-width="1" stroke-linecap="round" opacity="${op}"/>`;

// ---------------------------------------------------------------- fundo da janela (opaco: obsidiana-petróleo, constelações, astrolábio e colunas rúnicas)
{
  const W = 1180, H = 740;
  let rings = "";
  const astro = (cx, cy, R, op, col) => {
    let s = `<g opacity="${op}" fill="none" stroke="${col}">`;
    for (const [r, w] of [[R, 1.3], [R * 0.86, 0.7], [R * 0.62, 0.9], [R * 0.4, 0.5]]) s += `<circle cx="${cx}" cy="${cy}" r="${f(r)}" stroke-width="${w}"/>`;
    for (let d = 0; d < 360; d += 5) {
      const l = d % 30 === 0 ? 15 : 6;
      const [x1, y1] = at(cx, cy, R, d), [x2, y2] = at(cx, cy, R - l, d);
      s += `<line x1="${f(x1)}" y1="${f(y1)}" x2="${f(x2)}" y2="${f(y2)}" stroke-width=".7"/>`;
    }
    for (let d = 0; d < 360; d += 45) {
      const [x1, y1] = at(cx, cy, R * 0.4, d), [x2, y2] = at(cx, cy, R * 0.86, d);
      s += `<line x1="${f(x1)}" y1="${f(y1)}" x2="${f(x2)}" y2="${f(y2)}" stroke-width=".5" stroke-dasharray="2 5"/>`;
    }
    for (let i = 0; i < 12; i++) { const [x, y] = at(cx, cy, R * 0.74, i * 30 + 15); s += rune(x, y, i, i * 30 + 105, col, 1); }
    return s + "</g>";
  };
  rings += astro(990, 140, 320, 0.085, G) + astro(240, 620, 250, 0.06, CY);

  // constelações sutis (estrelas e traços finos)
  const stars = [
    [[420, 140], [490, 118], [560, 148], [620, 108], [685, 134]],
    [[740, 520], [810, 480], [875, 515], [935, 455], [1010, 490]],
    [[340, 360], [385, 315], [440, 345], [495, 295]],
  ];
  let constel = `<g opacity=".22">`;
  for (const chain of stars) {
    for (let i = 0; i < chain.length - 1; i++) {
      const [x1, y1] = chain[i], [x2, y2] = chain[i + 1];
      constel += `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${CY}" stroke-width=".6" stroke-dasharray="2 4" opacity=".5"/>`;
    }
    for (let i = 0; i < chain.length; i++) {
      const [sx, sy] = chain[i];
      constel += diamond(sx, sy, i % 2 === 0 ? 2.4 : 1.7, `fill="${i % 2 === 0 ? CYL : GL}"`);
    }
  }
  constel += `</g>`;

  // colunas laterais finas gravadas com runas ciano
  let pillars = `<rect x="4" y="54" width="12" height="${H - 108}" fill="#070c14" stroke="${GD}" stroke-width=".6" opacity=".65"/>
   <rect x="${W - 16}" y="54" width="12" height="${H - 108}" fill="#070c14" stroke="${GD}" stroke-width=".6" opacity=".65"/>`;
  for (let i = 0; i < 14; i++) {
    const ry = 82 + i * 44;
    pillars += rune(10, ry, i, 0, CY, 0.42) + rune(W - 10, ry, i + 4, 0, CY, 0.42);
  }

  piece("WindowBG", W, H, `
   <linearGradient id="bgv" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0b1523"/><stop offset=".28" stop-color="#08101a"/><stop offset="1" stop-color="#04070c"/></linearGradient>
   <filter id="noise"><feTurbulence type="fractalNoise" baseFrequency=".85" numOctaves="2" seed="7"/><feColorMatrix values="0 0 0 0 .7  0 0 0 0 .75  0 0 0 0 .8  0 0 0 .055 0"/></filter>
   <filter id="cloud"><feTurbulence type="fractalNoise" baseFrequency=".005 .010" numOctaves="4" seed="3"/><feColorMatrix values="0 0 0 0 .22  0 0 0 0 .45  0 0 0 0 .55  0 0 0 .18 -.03"/></filter>
   <radialGradient id="vig" cx=".5" cy=".45" r=".75"><stop offset=".52" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".72"/></radialGradient>
   <rect width="${W}" height="${H}" fill="url(#bgv)"/>
   <rect width="${W}" height="${H}" filter="url(#cloud)"/>
   <ellipse cx="${W / 2}" cy="10" rx="${W * 0.58}" ry="160" fill="url(#cyHaze)" opacity=".16"/>
   <ellipse cx="${W / 2}" cy="-20" rx="${W * 0.42}" ry="140" fill="url(#haze)" opacity=".18"/>
   ${rings}${constel}${pillars}
   <rect width="${W}" height="${H}" filter="url(#noise)"/>
   <rect width="${W}" height="${H}" fill="url(#vig)"/>`, true);
}

// ---------------------------------------------------------------- canto da moldura (bronze esculpido + gema ciano-dourada)
{
  const S = 128;
  const curl = (sx, sy) => {
    const T = (x, y) => sx ? `${f(y)} ${f(x)}` : `${f(x)} ${f(y)}`;
    return `<path d="M${T(40, 14)} C${T(58, 14)} ${T(70, 22)} ${T(66, 31)} C${T(62, 39)} ${T(50, 36)} ${T(53, 29)} C${T(55, 25)} ${T(61, 26)} ${T(60, 30)}" fill="none" stroke="url(#gold)" stroke-width="1.4" stroke-linecap="round"/>
     <path d="M${T(66, 31)} C${T(74, 40)} ${T(90, 20)} ${T(106, 14)}" fill="none" stroke="${G}" stroke-width=".85" opacity=".82"/>
     ${(() => { const [a, b] = sx ? [98, 7] : [7, 98]; return diamond(a, b, 2.5, `fill="${CYL}" opacity=".85"`); })()}`;
  };
  piece("Corner", S, S, `
   <path d="M1.5 ${S} V30 L30 1.5 H${S}" fill="none" stroke="url(#gold)" stroke-width="2.2"/>
   <path d="M6.5 ${S} V36 L36 6.5 H${S}" fill="none" stroke="${G}" stroke-width=".9" opacity=".68"/>
   <path d="M12 ${S - 10} V42 L42 12 H${S - 10}" fill="none" stroke="${CY}" stroke-width=".6" opacity=".32" stroke-dasharray="1 4"/>
   ${curl(0, 1)}${curl(1, 0)}
   <circle cx="19" cy="19" r="16" fill="url(#cyHaze)" opacity=".65"/>
   <g filter="url(#g3)">${diamond(19, 19, 11.5, `fill="${INK}" stroke="${GL}" stroke-width="1.3"`)}</g>
   ${facet(19, 19, 7.6, 7.6, [CYL, CY, CYD, "#2598aa"])}
   ${diamond(19, 19, 11.5, `fill="none" stroke="${GL}" stroke-width="1.1"`)}`);
}

// ---------------------------------------------------------------- brasão do topo (cristal ciano + asas douradas)
{
  const W = 380, H = 64, cx = W / 2, cy = 32;
  piece("Crest", W, H, `
   <ellipse cx="${cx}" cy="${cy}" rx="140" ry="24" fill="url(#cyHaze)" opacity=".35"/>
   <ellipse cx="${cx}" cy="${cy}" rx="95" ry="18" fill="url(#haze)" opacity=".38"/>
   <path d="M12 ${cy} H${cx - 38}" stroke="${G}" stroke-width="1.4" opacity=".9"/>
   <path d="M${cx + 38} ${cy} H${W - 12}" stroke="${G}" stroke-width="1.4" opacity=".9"/>
   <path d="M${cx - 38} ${cy} C${cx - 66} ${cy - 15} ${cx - 102} ${cy - 11} ${cx - 134} ${cy - 3}" fill="none" stroke="url(#gold)" stroke-width="1.5"/>
   <path d="M${cx + 38} ${cy} C${cx + 66} ${cy - 15} ${cx + 102} ${cy - 11} ${cx + 134} ${cy - 3}" fill="none" stroke="url(#gold)" stroke-width="1.5"/>
   <path d="M${cx - 38} ${cy} C${cx - 64} ${cy + 13} ${cx - 94} ${cy + 10} ${cx - 118} ${cy + 3}" fill="none" stroke="${G}" stroke-width=".9" opacity=".8"/>
   <path d="M${cx + 38} ${cy} C${cx + 64} ${cy + 13} ${cx + 94} ${cy + 10} ${cx + 118} ${cy + 3}" fill="none" stroke="${G}" stroke-width=".9" opacity=".8"/>
   ${diamond(cx - 142, cy - 2, 3, `fill="${GL}"`)}${diamond(cx + 142, cy - 2, 3, `fill="${GL}"`)}
   ${diamond(12, cy, 2.5, `fill="${G}"`)}${diamond(W - 12, cy, 2.5, `fill="${G}"`)}
   <g filter="url(#g3)">${diamond(cx, cy, 26, `fill="${INK}" stroke="${GL}" stroke-width="1.6"`)}</g>
   ${diamond(cx, cy, 21, `fill="none" stroke="${CY}" stroke-width=".9" opacity=".75"`)}
   ${facet(cx, cy, 13, 16, [CYL, CY, CYD, "#2598aa"])}
   ${diamond(cx - 31, cy, 4, `fill="${GL}"`)}${diamond(cx + 31, cy, 4, `fill="${GL}"`)}`);
}

// ---------------------------------------------------------------- centro do divisor (as linhas saem do código)
{
  const W = 150, H = 22, cx = W / 2, cy = H / 2;
  piece("DividerCenter", W, H, `
   <path d="M0 ${cy} H${cx - 18}" stroke="url(#goldH)" stroke-width="1"/>
   <path d="M${cx + 18} ${cy} H${W}" stroke="url(#goldH)" stroke-width="1"/>
   ${diamond(cx - 26, cy, 2.5, `fill="${G}"`)}${diamond(cx + 26, cy, 2.5, `fill="${G}"`)}
   <circle cx="${cx - 38}" cy="${cy}" r="1.2" fill="${G}"/><circle cx="${cx + 38}" cy="${cy}" r="1.2" fill="${G}"/>
   ${diamond(cx, cy, 9.5, `fill="${INK}" stroke="${GL}" stroke-width="1.2"`)}
   <g filter="url(#g1)">${facet(cx, cy, 5, 5, ["#fff1c2", AM, AMD, "#d39a3a"])}</g>`);
}

// ---------------------------------------------------------------- emblema de boas-vindas + anel de runas (gira)
{
  const S = 220, c = S / 2;
  let s = `<circle cx="${c}" cy="${c}" r="104" fill="url(#haze)" opacity=".35"/>
   <circle cx="${c}" cy="${c}" r="98" fill="none" stroke="url(#gold)" stroke-width="1.6"/>
   <circle cx="${c}" cy="${c}" r="92" fill="none" stroke="${G}" stroke-width=".7" opacity=".7"/>`;
  for (let d = 0; d < 360; d += 7.5) {
    const l = d % 45 === 0 ? 9 : 4;
    const [x1, y1] = at(c, c, 92, d), [x2, y2] = at(c, c, 92 - l, d);
    s += `<line x1="${f(x1)}" y1="${f(y1)}" x2="${f(x2)}" y2="${f(y2)}" stroke="${G}" stroke-width=".8"/>`;
  }
  s += `<circle cx="${c}" cy="${c}" r="66" fill="${INK}" fill-opacity=".55" stroke="${G}" stroke-width=".9"/>`;
  // estrela de 8 pontas: faces clara/escura
  const ray = (d, len, w) => {
    const tip = at(c, c, len, d), l = at(c, c, w, d - 90), r = at(c, c, w, d + 90);
    return `<polygon points="${f(c)},${f(c)} ${tip.map(f)} ${l.map(f)}" fill="${GL}"/><polygon points="${f(c)},${f(c)} ${tip.map(f)} ${r.map(f)}" fill="${GD}"/>`;
  };
  for (let d = 45; d < 360; d += 90) s += ray(d - 90, 62, 9);
  for (let d = 0; d < 360; d += 90) s += ray(d - 90, 90, 13);
  s += `<circle cx="${c}" cy="${c}" r="22" fill="${INK}" stroke="${GL}" stroke-width="1.4"/>
   <g filter="url(#g3)">${facet(c, c, 12, 15, ["#fff1c2", AM, AMD, "#d39a3a"])}</g>`;
  piece("Emblem", S, S, s);

  const R = 256, rc = R / 2;
  let r = `<circle cx="${rc}" cy="${rc}" r="122" fill="none" stroke="#fff" stroke-width="1" opacity=".55"/>
   <circle cx="${rc}" cy="${rc}" r="108" fill="none" stroke="#fff" stroke-width=".6" opacity=".35" stroke-dasharray="1 6"/>`;
  for (let i = 0; i < 16; i++) { const [x, y] = at(rc, rc, 115, i * 22.5); r += rune(x, y, i, i * 22.5 + 90, "#fff", 0.8); }
  for (let i = 0; i < 4; i++) { const [x, y] = at(rc, rc, 122, i * 90 + 45); r += diamond(x, y, 4, `fill="#fff"`); }
  piece("EmblemRing", R, R, r);
}

// ---------------------------------------------------------------- etapas: engaste bronze/ouro, gema (tingida) e anel (gira)
{
  const S = 64, c = S / 2;
  piece("StepMount", S, S, `
   <g filter="url(#g1)">${diamond(c, c, 27, `fill="none" stroke="url(#gold)" stroke-width="2.1"`)}</g>
   ${diamond(c, c, 22, `fill="#050a11" fill-opacity=".92" stroke="${G}" stroke-width="1"`)}
   ${diamond(c, c, 18, `fill="none" stroke="${CY}" stroke-width=".6" opacity=".38"`)}
   ${diamond(c, c - 29, 2.7, `fill="${CYL}"`)}${diamond(c, c + 29, 2.7, `fill="${CYL}"`)}
   ${diamond(c - 29, c, 2.7, `fill="${GL}"`)}${diamond(c + 29, c, 2.7, `fill="${GL}"`)}`);
  piece("StepGem", 40, 40, facet(20, 20, 17, 17, ["#ffffff", "#d8e0e6", "#7a8592", "#b2bec8"]) +
    `<polygon points="20,6 32,20 20,34 8,20" fill="none" stroke="#fff" stroke-width=".95" opacity=".75"/>` +
    `<polygon points="20,12 27,20 20,28 13,20" fill="none" stroke="#fff" stroke-width=".6" opacity=".45"/>`);
  const R = 110, rc = R / 2;
  let r = `<circle cx="${rc}" cy="${rc}" r="43" fill="none" stroke="#fff" stroke-width="1.15" opacity=".78" stroke-dasharray="11 4 2 4"/>
   <circle cx="${rc}" cy="${rc}" r="50" fill="none" stroke="#fff" stroke-width=".7" opacity=".42"/>`;
  for (let i = 0; i < 8; i++) { const [x, y] = at(rc, rc, 50, i * 45); r += diamond(x, y, i % 2 ? 2.0 : 3.4, `fill="#fff"`); }
  piece("StepRing", R, R, r);
}

// ---------------------------------------------------------------- cantoneira dos cartões (superior esquerdo)
piece("CardCorner", 18, 18, `
  <path d="M1.5 17 V5 L5 1.5 H17" fill="none" stroke="${GL}" stroke-width="1.4"/>
  ${diamond(4.5, 4.5, 1.8, `fill="${AM}"`)}`);

// ---------------------------------------------------------------- seleção da navegação do painel (tingida)
{
  const W = 256, H = 38;
  piece("NavSel", W, H, `
   <linearGradient id="nf" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity=".34"/><stop offset=".50" stop-color="#fff" stop-opacity=".10"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
   <linearGradient id="nl" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#fff" stop-opacity=".95"/><stop offset=".85" stop-color="#fff" stop-opacity=".20"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></linearGradient>
   <rect x="0" y="1" width="${W}" height="${H - 2}" fill="url(#nf)"/>
   <rect x="0" y="0.5" width="${W * 0.88}" height=".9" fill="url(#nl)" opacity=".7"/>
   <rect x="0" y="${H - 1.4}" width="${W * 0.88}" height=".9" fill="url(#nl)" opacity=".7"/>
   <g filter="url(#g1)"><rect x="0" y="4" width="3.5" height="${H - 8}" fill="#fff"/></g>
   ${diamond(3.5, H / 2, 5.2, `fill="#fff"`)}`);
}

// ---------------------------------------------------------------- brilho do cartão escolhido (tingido; esticado)
piece("CardGlow", 256, 128, `
  <radialGradient id="cg" cx=".5" cy="0" r=".9"><stop offset="0" stop-color="#fff" stop-opacity=".35"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
  <rect width="256" height="128" fill="url(#cg)"/>`);

// ---------------------------------------------------------------- faixa de cabeçalho dos cartões de seção
{
  const W = 512, H = 44;
  piece("CardBand", W, H, `
   <linearGradient id="cb" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${AM}" stop-opacity=".13"/><stop offset=".55" stop-color="${G}" stop-opacity=".04"/><stop offset="1" stop-color="${G}" stop-opacity="0"/></linearGradient>
   <linearGradient id="cbl" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${GL}" stop-opacity=".32"/><stop offset=".65" stop-color="${G}" stop-opacity=".08"/><stop offset="1" stop-color="${G}" stop-opacity="0"/></linearGradient>
   <rect x="0" y="0" width="${W}" height="${H}" fill="url(#cb)"/>
   <rect x="0" y="${H - 1}" width="${W}" height="1" fill="url(#cbl)"/>`, true);
}

// ---------------------------------------------------------------- aura dourada do cabeçalho principal
{
  const W = 512, H = 72;
  piece("HeaderGlow", W, H, `
   <radialGradient id="hg1" cx=".12" cy=".5" r=".42"><stop offset="0" stop-color="${AM}" stop-opacity=".22"/><stop offset="1" stop-color="${AM}" stop-opacity="0"/></radialGradient>
   <radialGradient id="hg2" cx=".5" cy="0" r=".55"><stop offset="0" stop-color="${GL}" stop-opacity=".14"/><stop offset="1" stop-color="${G}" stop-opacity="0"/></radialGradient>
   <rect width="${W}" height="${H}" fill="url(#hg1)"/>
   <rect width="${W}" height="${H}" fill="url(#hg2)"/>`, true);
}

// ---------------------------------------------------------------- linha dos grupos da barra lateral
{
  const W = 224, H = 14, cy = H / 2;
  piece("NavGroupRule", W, H, `
   <linearGradient id="ngr" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${G}" stop-opacity=".55"/><stop offset=".6" stop-color="${G}" stop-opacity=".22"/><stop offset="1" stop-color="${G}" stop-opacity="0"/></linearGradient>
   <rect x="14" y="${cy - 0.5}" width="${W - 18}" height="1" fill="url(#ngr)"/>
   ${diamond(6, cy, 3.2, `fill="${AM}" opacity=".9"`)}`);
}

// ---------------------------------------------------------------- banner destaque (Designer de Placas, Estúdio Olho, Presets etc.)
{
  const W = 820, H = 124;
  const cx = 730, cy = 62, R = 104;
  let astro = `<g opacity=".18" fill="none" stroke="${CY}">`;
  for (const [r, w] of [[R, 1.1], [R * 0.78, 0.7], [R * 0.52, 0.7]]) astro += `<circle cx="${cx}" cy="${cy}" r="${f(r)}" stroke-width="${w}"/>`;
  for (let d = 0; d < 360; d += 15) {
    const l = d % 45 === 0 ? 10 : 5;
    const [x1, y1] = at(cx, cy, R, d), [x2, y2] = at(cx, cy, R - l, d);
    astro += `<line x1="${f(x1)}" y1="${f(y1)}" x2="${f(x2)}" y2="${f(y2)}" stroke-width=".7"/>`;
  }
  for (let i = 0; i < 8; i++) { const [x, y] = at(cx, cy, R * 0.65, i * 45 + 22.5); astro += rune(x, y, i, i * 45 + 112.5, G, 0.95); }
  astro += `</g>`;
  piece("HeroBanner", W, H, `
   <linearGradient id="hbg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#101c2c"/><stop offset=".5" stop-color="#0b1320"/><stop offset="1" stop-color="#060a11"/></linearGradient>
   <radialGradient id="hgl" cx=".12" cy=".45" r=".48"><stop offset="0" stop-color="${CY}" stop-opacity=".18"/><stop offset=".5" stop-color="${AM}" stop-opacity=".09"/><stop offset="1" stop-color="${G}" stop-opacity="0"/></radialGradient>
   <linearGradient id="hborder" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${GL}" stop-opacity=".85"/><stop offset=".5" stop-color="${CY}" stop-opacity=".42"/><stop offset="1" stop-color="${G}" stop-opacity=".20"/></linearGradient>
   <rect x="0.5" y="0.5" width="${W - 1}" height="${H - 1}" fill="url(#hbg)"/>
   <rect x="0.5" y="0.5" width="${W - 1}" height="${H - 1}" fill="url(#hgl)"/>
   ${astro}
   <rect x="0.5" y="0.5" width="${W - 1}" height="${H - 1}" fill="none" stroke="url(#hborder)" stroke-width="1"/>
   <rect x="4" y="4" width="${W - 8}" height="${H - 8}" fill="none" stroke="${G}" stroke-width=".6" opacity=".22"/>
   <rect x="1" y="10" width="3" height="${H - 20}" fill="${CY}" opacity=".85"/>`, true);
}

// ---------------------------------------------------------------- clarão do domínio ativo na barra superior (ciano + ouro + chevron)
{
  const W = 260, H = 44, cx = W / 2, ly = H - 10;
  piece("TopDomainFlare", W, H, `
   <radialGradient id="tdf" cx=".5" cy=".82" r=".55"><stop offset="0" stop-color="${CYL}" stop-opacity=".55"/><stop offset=".35" stop-color="${CY}" stop-opacity=".28"/><stop offset="1" stop-color="${CY}" stop-opacity="0"/></radialGradient>
   <linearGradient id="tdl" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${CY}" stop-opacity="0"/><stop offset=".5" stop-color="${CYL}" stop-opacity=".95"/><stop offset="1" stop-color="${CY}" stop-opacity="0"/></linearGradient>
   <ellipse cx="${cx}" cy="${ly}" rx="${W * 0.46}" ry="18" fill="url(#tdf)"/>
   <rect x="8" y="${ly - 0.8}" width="${W - 16}" height="1.6" fill="url(#tdl)"/>
   <g filter="url(#g3)">${diamond(cx, ly, 4.5, `fill="${CYL}"`)}</g>
   <polygon points="${cx - 6},${H - 2} ${cx},${ly + 3} ${cx + 6},${H - 2}" fill="${GL}"/>`);
}

// ---------------------------------------------------------------- cartão de módulo na coluna esquerda (normal e ativo)
{
  const W = 260, H = 58;
  piece("ModuleTab", W, H, `
   <linearGradient id="mtb" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#0d1724" stop-opacity=".85"/><stop offset="1" stop-color="#070d16" stop-opacity=".60"/></linearGradient>
   <rect x="0.5" y="0.5" width="${W - 1}" height="${H - 1}" rx="3" fill="url(#mtb)" stroke="${GD}" stroke-opacity=".42" stroke-width="1"/>
   <path d="M12 10 L20 2 H${W - 8}" fill="none" stroke="${G}" stroke-opacity=".18" stroke-width=".7"/>`);
  piece("ModuleTabSel", W, H, `
   <linearGradient id="mtsb" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#14293d" stop-opacity=".95"/><stop offset=".6" stop-color="#0d1a29" stop-opacity=".88"/><stop offset="1" stop-color="#08101a" stop-opacity=".65"/></linearGradient>
   <linearGradient id="mtsl" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${GL}" stop-opacity=".95"/><stop offset=".6" stop-color="${CY}" stop-opacity=".55"/><stop offset="1" stop-color="${G}" stop-opacity=".15"/></linearGradient>
   <rect x="0.5" y="0.5" width="${W - 1}" height="${H - 1}" rx="3" fill="url(#mtsb)" stroke="url(#mtsl)" stroke-width="1.2"/>
   <rect x="3" y="3" width="${W - 6}" height="${H - 6}" rx="2" fill="none" stroke="${G}" stroke-opacity=".22" stroke-width=".6"/>
   <g filter="url(#g1)"><rect x="1" y="7" width="3.5" height="${H - 14}" fill="${CY}"/></g>
   ${diamond(4.5, H / 2, 4.8, `fill="${CYL}" stroke="${GL}" stroke-width=".7"`)}`);
}

// ---------------------------------------------------------------- barra da gaveta recolhível de medidas & posição
{
  const W = 512, H = 34;
  piece("DrawerBar", W, H, `
   <linearGradient id="drb" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#101d2e" stop-opacity=".9"/><stop offset=".65" stop-color="#0b131e" stop-opacity=".75"/><stop offset="1" stop-color="#090f18" stop-opacity=".45"/></linearGradient>
   <linearGradient id="drl" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="${CY}" stop-opacity=".45"/><stop offset=".5" stop-color="${G}" stop-opacity=".28"/><stop offset="1" stop-color="${G}" stop-opacity=".06"/></linearGradient>
   <rect x="0.5" y="0.5" width="${W - 1}" height="${H - 1}" fill="url(#drb)" stroke="url(#drl)" stroke-width="1"/>
   <rect x="1" y="5" width="2" height="${H - 10}" fill="${CY}" opacity=".75"/>`, true);
}

// ================================================================ página -> TGA
const GAP = 8, PAGE_W = 1220;
let x = GAP, y = GAP, rowH = 0;
for (const p of P) {
  if (x + p.w + GAP > PAGE_W) { x = GAP; y += rowH + GAP; rowH = 0; }
  p.x = x; p.y = y; x += p.w + GAP; rowH = Math.max(rowH, p.h);
}
const PAGE_H = y + rowH + GAP;
const html = `<!doctype html><html><head><meta charset="utf-8"><style>
html,body{margin:0;background:transparent;overflow:hidden}.p{position:absolute;overflow:hidden}
</style></head><body>${P.map((p) => `<div class="p" style="left:${p.x}px;top:${p.y}px;width:${p.w}px;height:${p.h}px">${p.html}</div>`).join("\n")}</body></html>`;
const htmlFile = path.join(DIR, "pieces.html"), pngFile = path.join(DIR, "pieces.png");
fs.writeFileSync(htmlFile, html);
if (fs.existsSync(pngFile)) fs.unlinkSync(pngFile);
const profile = path.join(require("os").tmpdir(), "azaath_edge_" + Date.now());
spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--user-data-dir=" + profile, "--no-first-run", "--hide-scrollbars", "--default-background-color=00000000",
  "--force-device-scale-factor=" + SCALE, "--window-size=" + PAGE_W + "," + PAGE_H, "--virtual-time-budget=2000",
  "--allow-file-access-from-files", "--screenshot=" + pngFile, "file:///" + htmlFile.replace(/\\/g, "/")], { stdio: "ignore" });
{
  const t0 = Date.now();
  let last = -1;
  while (Date.now() - t0 < 30000) {
    const sz = fs.existsSync(pngFile) ? fs.statSync(pngFile).size : 0;
    if (sz > 0 && sz === last) break;
    last = sz;
    Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, 400);
  }
}
if (!fs.existsSync(pngFile)) { console.log("o Edge não gravou o print (rodar fora do sandbox)"); process.exit(1); }
const page = readPNG(pngFile);
console.log("página", page.w + "x" + page.h, "(esperado", PAGE_W * SCALE + "x" + PAGE_H * SCALE + ")");
for (const d of OUTS) { try { fs.mkdirSync(d, { recursive: true }); } catch (e) { /* pasta do jogo ausente */ } }
for (const p of P) {
  let im = I.crop(page, p.x * SCALE, p.y * SCALE, p.w * SCALE, p.h * SCALE);
  if (p.half) im = I.resize(im, p.w, p.h);
  for (const d of OUTS) { try { I.writeTGA(path.join(d, p.name + ".tga"), im); } catch (e) { console.log("falhou", d, e.message); } }
}
// prévia: peças sobre o fundo escuro do painel
const prev = I.create(page.w, page.h, 9, 12, 16, 255);
for (let i = 0; i < page.w * page.h; i++) {
  const a = page.px[i * 4 + 3] / 255;
  for (let k = 0; k < 3; k++) prev.px[i * 4 + k] = prev.px[i * 4 + k] * (1 - a) + page.px[i * 4 + k] * a;
}
I.writePNG(path.join(DIR, "preview.png"), prev);
console.log(P.length, "texturas gravadas em Media/ConfigUI");
