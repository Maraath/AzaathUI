// Prepara os quadros da chama para a textura da aba ativa da ficha (tecla C).
//
// Fonte: vídeo enviado pelo usuário em 2026-11-27 (chama azul fantasmagórica,
// "gemini_generated_video_4b6ff31e.mp4"). A chama nasce de uma vareta/mecha
// fininha; o pedido é usar SÓ a chama, então este script:
//   * isola o maior componente claro (a chama), descartando a poeira/faíscas;
//   * acha o pé (última linha larga) e corta a vareta abaixo dele;
//   * fecha o buraco escuro da mecha dentro da chama (preenchimento horizontal
//     entre as bordas acesas);
//   * ancora cada quadro pelo pé (centro da base) e recorta sempre a mesma
//     janela, para o loop não "pular";
//   * reduz para 48x64, esmaece topo/laterais e tira o pedestal do fundo
//     (o preto do vídeo e o retângulo da textura somem no ADD).
//
// Uso:
//   ffmpeg -y -ss 3.4 -i <video> -t 2.25 -vf fps=24 flame-raw/r_%03d.png
//   node tools/sheet-nav-concept/prep-flame.js [pasta-dos-quadros]
// Saída: flame-frames/f001..f054.png (48x64) + preview/flame-frames.png
const fs = require("fs");
const path = require("path");
const I = require("../sheet-concept/img");
const { readPNG } = require("../grimoire-concept/png");

const RAW = process.argv[2] ? path.resolve(process.argv[2]) : path.join(__dirname, "flame-raw");
const OUT = process.env.AZAATH_FLAME_OUT ? path.resolve(process.env.AZAATH_FLAME_OUT) : path.join(__dirname, "flame-frames");
const PREV = process.env.AZAATH_FLAME_OUT ? OUT : path.join(__dirname, "preview");
fs.mkdirSync(OUT, { recursive: true });

const CW = 460, CH = 640;      // janela de recorte no vídeo (1280x720)
const FW = 48, FH = 64;        // quadro final (48x64 = 8 colunas x 6 linhas em 512x512)
const PEDESTAL = 10;           // fundo do vídeo vira preto puro
const THR = 9;                 // limiar de luminância da chama (com o halo)
const CORE = 60;               // miolo aceso: define topo, pé e centro
const MIN_BASE = 30;           // largura mínima para a linha contar como pé
const CUT = 6;                 // corta a vareta abaixo do pé
const FEATHER = 24;            // esmaece topo e laterais (o retângulo some no ADD)

const files = fs.readdirSync(RAW).filter((f) => /^r_\d+\.png$/.test(f)).sort();
if (!files.length) throw new Error("nenhum quadro em " + RAW);

function prepFrame(file) {
  const im = readPNG(path.join(RAW, file));
  const { w, h, px } = im;
  const lum = new Float32Array(w * h);
  for (let i = 0; i < w * h; i++) {
    const o = i * 4;
    lum[i] = Math.max(px[o], px[o + 1], px[o + 2]);
  }

  // maior componente do miolo (a chama): exclui poeira e a vareta fina
  const core = new Uint8Array(w * h);
  const queue = new Int32Array(w * h);
  let coreY = 0, coreX = 0, coreTop = 0, coreBottom = 0;
  const best = { n: 0, top: 0, bottom: 0, sx: 0, sy: 0 };
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const p = y * w + x;
      if (lum[p] <= CORE || core[p]) continue;
      // BFS do componente
      let head = 0, tail = 0;
      queue[tail++] = p; core[p] = 1;
      let n = 0, top = y, bottom = y, sx = 0, sy = 0;
      while (head < tail) {
        const q = queue[head++];
        const qx = q % w, qy = (q - qx) / w;
        n++; sx += qx; sy += qy;
        if (qy < top) top = qy; if (qy > bottom) bottom = qy;
        if (qx > 0 && lum[q - 1] > CORE && !core[q - 1]) { core[q - 1] = 1; queue[tail++] = q - 1; }
        if (qx < w - 1 && lum[q + 1] > CORE && !core[q + 1]) { core[q + 1] = 1; queue[tail++] = q + 1; }
        if (qy > 0 && lum[q - w] > CORE && !core[q - w]) { core[q - w] = 1; queue[tail++] = q - w; }
        if (qy < h - 1 && lum[q + w] > CORE && !core[q + w]) { core[q + w] = 1; queue[tail++] = q + w; }
      }
      if (n > best.n) {
        best.n = n; best.top = top; best.bottom = bottom; best.sx = sx / n; best.sy = sy / n;
      }
    }
  }
  coreY = Math.round(best.sy); coreX = Math.round(best.sx);
  coreTop = best.top; coreBottom = best.bottom;
  if (!best.n) throw new Error("chama não encontrada em " + file);

  // pé: última linha em que o miolo é largo (a vareta fina fica de fora)
  let base = coreTop;
  for (let y = coreTop; y <= coreBottom; y++) {
    let x0 = -1, x1 = -1;
    for (let x = 0; x < w; x++) if (core[y * w + x]) { if (x0 < 0) x0 = x; x1 = x; }
    if (x0 >= 0 && x1 - x0 + 1 >= MIN_BASE) base = y;
  }
  const cutY = Math.min(h - 1, base + CUT);

  // componente da chama com o halo (THR baixo), semeado no miolo
  const comp = new Uint8Array(w * h);
  let head = 0, tail = 0;
  const seed = coreY * w + coreX;
  if (lum[seed] > THR) { comp[seed] = 1; queue[tail++] = seed; }
  else { // acha um pixel do miolo próximo
    for (let d = 1; d < 40 && !tail; d++) {
      for (let k = -d; k <= d && !tail; k++) {
        const p1 = (coreY + k) * w + coreX + d, p2 = (coreY + k) * w + coreX - d;
        if (p1 >= 0 && p1 < w * h && lum[p1] > THR) { comp[p1] = 1; queue[tail++] = p1; }
        if (!tail && p2 >= 0 && p2 < w * h && lum[p2] > THR) { comp[p2] = 1; queue[tail++] = p2; }
      }
    }
  }
  while (head < tail) {
    const p = queue[head++];
    const x = p % w, y = (p - x) / w;
    if (x > 0 && y <= cutY && lum[p - 1] > THR && !comp[p - 1]) { comp[p - 1] = 1; queue[tail++] = p - 1; }
    if (x < w - 1 && y <= cutY && lum[p + 1] > THR && !comp[p + 1]) { comp[p + 1] = 1; queue[tail++] = p + 1; }
    if (y > 0 && y - 1 <= cutY && lum[p - w] > THR && !comp[p - w]) { comp[p - w] = 1; queue[tail++] = p - w; }
    if (y < h - 1 && y + 1 <= cutY && lum[p + w] > THR && !comp[p + w]) { comp[p + w] = 1; queue[tail++] = p + w; }
  }

  // preenche o buraco da mecha: entre as bordas acesas, interpola na horizontal
  const solid = new Uint8Array(w * h);
  for (let y = 0; y <= cutY; y++) {
    let x0 = -1, x1 = -1;
    for (let x = 0; x < w; x++) if (comp[y * w + x]) { if (x0 < 0) x0 = x; x1 = x; }
    if (x0 < 0) continue;
    for (let x = x0; x <= x1; x++) solid[y * w + x] = 1;
    let lx = -1;
    for (let x = x0; x <= x1; x++) {
      if (!comp[y * w + x]) continue;
      if (lx >= 0 && x - lx > 1) {
        const a = (y * w + lx) * 4, b = (y * w + x) * 4, n = x - lx;
        for (let k = 1; k < n; k++) {
          const t = k / n, o = (y * w + lx + k) * 4;
          for (let c = 0; c < 3; c++) px[o + c] = px[a + c] * (1 - t) + px[b + c] * t;
        }
      }
      lx = x;
    }
  }

  // centro do bulbo (últimos 120 px acima do pé) para ancorar a chama
  let sx = 0, sw = 0;
  for (let y = Math.max(0, base - 120); y <= base; y++) for (let x = 0; x < w; x++) {
    if (!solid[y * w + x]) continue;
    const wgt = Math.pow(lum[y * w + x], 2);
    sx += x * wgt; sw += wgt;
  }
  const cx = Math.round(sx / (sw || 1));

  // recorte fixo ancorado no pé (fora do vídeo = preto), com as bordas esmaecidas
  const x0 = cx - CW / 2, y0 = cutY - CH;
  const crop = I.create(CW, CH);
  for (let y = 0; y < CH; y++) for (let x = 0; x < CW; x++) {
    const sx2 = x0 + x, sy = y0 + y;
    const d = (y * CW + x) * 4;
    crop.px[d + 3] = 255;
    if (sx2 < 0 || sx2 >= w || sy < 0 || sy >= h || !solid[sy * w + sx2]) continue;
    const s = (sy * w + sx2) * 4;
    // o pé (borda de baixo) fica cheio: ele encosta na linha da aba
    const edge = Math.min(1, Math.min(x, CW - 1 - x) / FEATHER) * Math.min(1, y / FEATHER);
    for (let c = 0; c < 3; c++) crop.px[d + c] = Math.max(0, px[s + c] - PEDESTAL) * edge;
  }
  return I.resize(crop, FW, FH);
}

const frames = [];
for (const f of fs.readdirSync(OUT)) if (/^f\d+\.png$/.test(f)) fs.unlinkSync(path.join(OUT, f));
for (let i = 0; i < files.length; i++) {
  const im = prepFrame(files[i]);
  frames.push(im);
  I.writePNG(path.join(OUT, "f" + String(i + 1).padStart(3, "0") + ".png"), im);
}

// prévia: todos os quadros com o pé alinhado
const cols = 9, rows = Math.ceil(frames.length / cols);
const prev = I.create(cols * FW, rows * FH, 3, 5, 10, 255);
for (let i = 0; i < frames.length; i++) I.blit(prev, frames[i], (i % cols) * FW, Math.floor(i / cols) * FH);
I.writePNG(path.join(PREV, "flame-frames.png"), prev);
console.log("ok: " + frames.length + " quadros " + FW + "x" + FH + " em " + OUT + " + flame-frames.png");
