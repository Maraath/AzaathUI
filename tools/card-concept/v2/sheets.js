// Folhas de apresentacao da proposta do card v2 (antes/depois, estados, guia).
// Uso: node tools/card-concept/v2/sheets.js
const fs = require("fs");
const path = require("path");
const { spawnSync } = require("child_process");

const ROOT = path.join(__dirname, "..", "..", "..");
const FONTS = path.join(ROOT, "AzaathUI", "Media", "Fonts");
const OUT = __dirname;
const EDGE = "C:\\Program Files (x86)\\Microsoft\\Edge\\Application\\msedge.exe";

const f = (n) => "file:///" + path.join(FONTS, n).replace(/\\/g, "/");
const img = (n) => "file:///" + path.join(OUT, n).replace(/\\/g, "/");

const BASE = `
*{box-sizing:border-box;margin:0;padding:0}
@font-face{font-family:cinzel;src:url("${f("Cinzel-Regular.ttf")}")}
@font-face{font-family:cinzelB;src:url("${f("Cinzel-Bold.ttf")}")}
@font-face{font-family:body;src:url("${f("NotoSans-Medium.ttf")}")}
@font-face{font-family:seg;src:url("${f("SegoeUI-Regular.ttf")}")}
body{background:#05090f;color:#dbe6f2;font-family:body;-webkit-font-smoothing:antialiased}
.stage{position:relative;overflow:hidden;
  background:
    radial-gradient(90% 70% at 50% -10%,rgba(56,110,150,.16),transparent 60%),
    radial-gradient(70% 60% at 50% 110%,rgba(30,70,110,.14),transparent 60%),
    linear-gradient(180deg,#070d15,#04080d);
}
.kick{font-family:cinzel;font-size:11px;letter-spacing:3.4px;color:#c9a86a}
.h1{font-family:cinzelB;font-size:26px;letter-spacing:1.4px;color:#f3f8fe;margin-top:4px}
.sub{font-family:seg;font-size:12.5px;color:#8ea3b6;margin-top:6px;line-height:18px}
.hr{height:1px;background:linear-gradient(90deg,transparent,rgba(190,215,235,.28),transparent)}
.cap{font-family:cinzel;font-size:10.5px;letter-spacing:2.2px;color:#d9c08a;text-align:center}
.cap2{font-family:seg;font-size:11.5px;color:#8ea3b6;text-align:center;line-height:16px;margin-top:4px}
.num{position:absolute;width:19px;height:19px;border-radius:50%;border:1px solid rgba(150,225,255,.85);
  background:#06121c;color:#cdf3ff;font-family:cinzelB;font-size:10px;display:flex;align-items:center;justify-content:center;
  box-shadow:0 0 10px rgba(90,200,255,.5),0 0 2px #000;z-index:5}
.leg{display:flex;gap:9px;align-items:flex-start;margin-bottom:11px}
.leg .n{flex:0 0 19px;width:19px;height:19px;border-radius:50%;border:1px solid rgba(150,225,255,.7);
  color:#cdf3ff;font-family:cinzelB;font-size:10px;display:flex;align-items:center;justify-content:center;margin-top:1px}
.leg .t{font-family:seg;font-size:11.8px;line-height:17px;color:#b9c9d8}
.leg .t b{color:#f2f8fe;font-weight:600}
.fx{display:flex;gap:8px;align-items:flex-start;margin-bottom:8px}
.fx .d{flex:0 0 5px;width:5px;height:5px;margin-top:6px;transform:rotate(45deg);background:#7fe6ff;box-shadow:0 0 6px #7fe6ff}
.fx .t{font-family:seg;font-size:11.6px;line-height:17px;color:#a9bccd}
.fx .t b{color:#e8f4fc;font-weight:600}
`;

function page(inner, w, h, css = "") {
  return `<!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><style>${BASE}
html,body{width:${w}px;height:${h}px;overflow:hidden}${css}</style></head>
<body><div class="stage" style="width:${w}px;height:${h}px">${inner}</div></body></html>`;
}
function shot(html, file, w, h, dsf = 2) {
  const hf = file.replace(/\.png$/, ".html");
  fs.writeFileSync(hf, html, "utf8");
  spawnSync(EDGE, ["--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=" + dsf,
    "--allow-file-access-from-files", "--user-data-dir=" + path.join(process.env.TEMP || ".", "azaath-edge-v2"),
    "--window-size=" + w + "," + h, "--virtual-time-budget=6000",
    "--screenshot=" + file, "file:///" + hf.replace(/\\/g, "/")], { stdio: "ignore" });
  console.log(path.basename(file), fs.existsSync(file));
}

// ------------------------------------------------------------------ antes/depois
const S = 1.3, CW = 335, CH = 643;
const W1 = Math.round(CW * S), H1 = Math.round(CH * S);
const W = 44 * 2 + W1 * 2 + 56, H = 150 + H1 + 150;
const sh1 = `<div style="padding:34px 44px 0">
  <div class="kick">CRISOL DE AZAATH &middot; CARD DE DETALHES</div>
  <div class="h1">PROPOSTA V2 &mdash; ANTES E DEPOIS</div>
  <div class="sub">Mesmo lugar, mesma largura: só o conteúdo do card mudou. O texto do efeito foi de 11 para 14 px, alinhado à esquerda, e ganhou uma seção própria para o próximo grau.</div>
</div>
<div style="position:absolute;left:44px;top:150px">
  <img src="${img("crop-antes-limpo.png")}" style="display:block;width:${W1}px;height:${H1}px;border:1px solid rgba(255,120,100,.35)">
  <div class="cap" style="margin-top:12px;color:#ff9d8d">ANTES &middot; PRINT DO JOGO</div>
  <div class="cap2" style="width:${W1}px">Texto 11 px centralizado, tudo empilhado no centro,<br>botão pequeno e sem leitura de grau</div>
</div>
<div style="position:absolute;left:${44 + W1 + 56}px;top:150px">
  <img src="${img("card-pronto.png")}" style="display:block;width:${W1}px;height:${H1}px;filter:drop-shadow(0 6px 24px rgba(0,0,0,.6))">
  <div class="cap" style="margin-top:12px">DEPOIS &middot; CARD NOVO</div>
  <div class="cap2" style="width:${W1}px">Hierarquia em blocos: nome, estado, grau + pips,<br>efeito, próximo grau e uma ação principal</div>
</div>
<div class="hr" style="position:absolute;left:44px;right:44px;bottom:104px"></div>
<div style="position:absolute;left:44px;right:44px;bottom:36px;display:flex;justify-content:space-between">
  <div class="sub" style="margin:0">+27% de corpo de texto &middot; o dobro de linhas úteis &middot; leitura em F</div>
  <div class="sub" style="margin:0;color:#c9a86a">MEDIDAS REAIS DO JOGO (1535 &times; 862)</div>
</div>`;
shot(page(sh1, W, H), path.join(OUT, "v2-antes-depois.png"), W, H);

// ------------------------------------------------------------------ estados
const CS2 = 300, CH2 = 577;
const STATES = [
  ["card-pronto.png", "PRONTO PARA INFUNDIR", "Grau 0/5, passiva. O primeiro losango tracejado<br>mostra para onde o ponto vai."],
  ["card-progresso.png", "PRÉVIA (+1)", "Grau 3/5 com 1 ponto na prévia: o losango novo<br>acende em ciano e o estado avisa (+1)."],
  ["card-bloqueado.png", "BLOQUEADO", "O card vira vermelho: requisitos em bloco próprio<br>e botão apagado no lugar da ação."],
  ["card-maximo.png", "GRAU MÁXIMO", "Tudo dourado, seção “Completo” e ação<br>transformada em leitura, sem clique perdido."],
  ["card-hover.png", "HOVER NO BOTÃO", "Realce do botão, brilho da moldura, varredura<br>de luz e pips mais vivos."],
];
const gap = 26;
const sh2w = 60 + STATES.length * CS2 + (STATES.length - 1) * gap;
const sh2h = 132 + CH2 + 116;
const sh2 = `<div style="padding:34px 30px 0">
  <div class="kick">ESTADOS DO CARD</div>
  <div class="h1" style="font-size:23px">O MESMO CARD, CINCO SITUAÇÕES</div>
</div>
<div style="position:absolute;left:30px;top:132px;display:flex;gap:${gap}px">
  ${STATES.map(([file, cap, sub]) => `<div style="width:${CS2}px">
    <img src="${img(file)}" style="display:block;width:${CS2}px;height:${CH2}px;filter:drop-shadow(0 4px 18px rgba(0,0,0,.55))">
    <div class="cap" style="margin-top:14px;font-size:9.6px;letter-spacing:1.6px">${cap}</div>
    <div class="cap2" style="font-size:10.6px;line-height:15px;margin-top:5px">${sub}</div>
  </div>`).join("")}
</div>`;
shot(page(sh2, sh2w, sh2h), path.join(OUT, "v2-estados.png"), sh2w, sh2h);

// ------------------------------------------------------------------ guia (detalhe + legenda)
const GW = 1150, GH = 930;
const cardW = 400, cardH = Math.round(577 * (400 / 300)); // 400x769
const marks = [
  [30, 141], [372, 174], [372, 222], [25, 300], [374, 306],
  [10, 420], [374, 505], [150, 583], [374, 645], [10, 719],
];
const sh3 = `
<div style="padding:30px 40px 0">
  <div class="kick">CARD DE DETALHES &middot; V2</div>
  <div class="h1" style="font-size:24px">O QUE MUDOU, PONTO A PONTO</div>
</div>
<div style="position:absolute;left:40px;top:112px;width:${cardW}px;height:${cardH}px">
  <img src="${img("card-progresso.png")}" style="display:block;width:${cardW}px;height:${cardH}px;filter:drop-shadow(0 8px 30px rgba(0,0,0,.6))">
  ${marks.map(([x, y], i) => `<div class="num" style="left:${x}px;top:${y}px">${i + 1}</div>`).join("")}
</div>
<div style="position:absolute;left:${40 + cardW + 46}px;top:112px;right:40px">
  <div class="leg"><div class="n">1</div><div class="t"><b>Placa de contexto</b> &mdash; senda e círculo numa linha só, com filete dourado dos dois lados.</div></div>
  <div class="leg"><div class="n">2</div><div class="t"><b>Nome em 19 px</b> (antes 14 px), Cinzel, com brilho ciano suave: é o primeiro ponto de leitura.</div></div>
  <div class="leg"><div class="n">3</div><div class="t"><b>Estado em uma linha</b> &mdash; a cor já diz a ação: ciano = pode infundir, ouro = máximo, vermelho = bloqueado (aí os requisitos entram em bloco próprio).</div></div>
  <div class="leg"><div class="n">4</div><div class="t"><b>Emblema + grau lado a lado</b> &mdash; recupera ~90 px de altura que antes viravam espaço vazio.</div></div>
  <div class="leg"><div class="n">5</div><div class="t"><b>Pips maiores</b> (10 px) com prévia: dourado = grau atual, ciano = ponto da prévia, tracejado = próximo grau; ao lado, “Grau 3/5”, o tipo e o custo.</div></div>
  <div class="leg"><div class="n">6</div><div class="t"><b>Corpo em 14 px</b>, alinhado à esquerda, com números em destaque &mdash; o motivo principal da mudança.</div></div>
  <div class="leg"><div class="n">7</div><div class="t"><b>“Próximo grau” em seção própria</b>, separada por régua com losango: comparar agora &times; depois sem reler o texto.</div></div>
  <div class="leg"><div class="n">8</div><div class="t"><b>Atalho discreto</b> acima do botão: clique esquerdo infunde, direito devolve o ponto.</div></div>
  <div class="leg"><div class="n">9</div><div class="t"><b>Ação principal grande</b> (47 px de altura), com cristais nas pontas e na cor do estado.</div></div>
  <div class="leg"><div class="n">10</div><div class="t"><b>Purificar / Selar dentro do card</b>, discretos no rodapé &mdash; somem os dois botões soltos embaixo.</div></div>
  <div class="hr" style="margin:12px 0 11px"></div>
  <div class="kick" style="font-size:9.5px;letter-spacing:2.6px;margin-bottom:9px">EFEITOS PLANEJADOS</div>
  <div class="fx"><i class="d"></i><div class="t"><b>Varredura de luz</b> diagonal a cada ~9 s, mais um clarão curto ao trocar de talento.</div></div>
  <div class="fx"><i class="d"></i><div class="t"><b>Runas do emblema</b> pulsando e girando devagar, na cor da senda.</div></div>
  <div class="fx"><i class="d"></i><div class="t"><b>Losangos acesos em sequência</b> ao infundir, com clarão no emblema.</div></div>
  <div class="fx"><i class="d"></i><div class="t"><b>Botão com cristais que acendem</b> no hover e ondulação no clique.</div></div>
  <div class="fx"><i class="d"></i><div class="t"><b>Moldura que respira</b> na cor do estado (ciano/ouro/vermelho) e tremor curto ao tentar algo bloqueado.</div></div>
</div>`;
shot(page(sh3, GW, GH), path.join(OUT, "v2-guia.png"), GW, GH);
