// Prepara os quadros do emblema Azaath (menu superior da ficha, tecla C).
//
// Fonte: vídeo enviado pelo usuário em 2026-11-28, "gemini_generated_video_eaccc09e.mp4"
// (1280x720, 24 fps, 10 s): o A rúnico de pedra que acende em chama azul.
// Este script só extrai os quadros: recorte quadrado no centro do A (720x720 a
// partir de x=280) reduzido para 96x96, que é o tamanho do quadro na folha
// (o emblema aparece com 52 px na tela).
//
// Uso:
//   node tools/sheet-nav-concept/prep-mark-video.js "C:\caminho\video.mp4"
// Saída: video-frames/anim/f001..f240.png (96x96, 24 fps, 10 s)
// Depois: node tools/sheet-nav-concept/gen-mark-anim.js
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const VIDEO = process.argv[2];
if (!VIDEO) throw new Error("passe o caminho do vídeo: node prep-mark-video.js <video.mp4>");

const OUT = path.join(__dirname, "video-frames", "anim");
fs.rmSync(OUT, { recursive: true, force: true });
fs.mkdirSync(OUT, { recursive: true });

execFileSync("ffmpeg", [
  "-y", "-loglevel", "error",
  "-i", VIDEO,
  "-vf", "fps=24,crop=720:720:280:0,scale=96:96:flags=lanczos",
  "-start_number", "1",
  path.join(OUT, "f%03d.png"),
], { stdio: "inherit" });

const n = fs.readdirSync(OUT).filter((f) => /^f\d+\.png$/.test(f)).length;
console.log("ok: " + n + " quadros 96x96 em " + OUT);
