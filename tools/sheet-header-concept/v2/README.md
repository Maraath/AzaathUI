# Conceito v2 — topo sem identidade e sem poder de item

Segunda rodada do menu superior da ficha: o retrato/nome/nível e o poder de item saem do
topo (vão para a aba Santuário no futuro). O topo fica só com as abas e janela/fechar.
A opção **Fio** foi implementada em 27/11/2026, com o emblema Azaath animado no canto
esquerdo (quadros tirados do vídeo do A em chamas azuis) — ver "Implementação" no fim.

## Imagens

- `menu-superior-3-opcoes.png` — prancha 1920×1400 com o antes e as três opções + detalhes
  em 1,51× (Fio e Placa) e 2,0× (Friso).
- `menu-superior-placa-tela.png` — a opção Placa em tela cheia, 1920×1080, sobre o print real.
- `menu-superior-fio.png` — prévia do Fio implementado com o emblema animado no canto
  esquerdo; o print base está em `tela.png`.
- `azaath-anim.gif` — animação do emblema (24 quadros, ping-pong) para conferir o efeito.

## As três opções

1. **Fio** — sem moldura; uma linha de ouro no horizonte, abas soltas e o ativo marcado por
   uma gema ciano na linha. É o mais leve: o topo fica quase todo livre.
2. **Placa** — moldura curta e central (1260×64) com as abas em recesso; os controles ficam
   soltos no canto direito. Presença sem faixa de ponta a ponta.
3. **Friso** — o topo vira um friso de células iguais, com capitéis de ouro, rune à esquerda
   e o controle à direita; a célula ativa é um nicho aceso. O mais arquitetônico.

O usuário escolheu o **Fio**; o Friso (e o giro na borda) foi descartado nesta rodada.

## Como regerar

```powershell
$chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
$dir = 'D:\ProjectAzaath\tools\sheet-header-concept\v2'
$ud = Join-Path $env:TEMP ('chrome-concept-' + [guid]::NewGuid().ToString('N'))
& $chrome --headless=new --disable-gpu --no-first-run --user-data-dir="$ud" `
  --hide-scrollbars --force-device-scale-factor=1 --window-size=1920,1400 `
  --virtual-time-budget=4000 --screenshot="$dir\menu-superior-3-opcoes.png" `
  "file:///$($dir -replace '\\','/')/board.html"
& $chrome --headless=new --disable-gpu --no-first-run --user-data-dir="$ud" `
  --hide-scrollbars --force-device-scale-factor=1 --window-size=1920,1080 `
  --virtual-time-budget=4000 --screenshot="$dir\menu-superior-placa-tela.png" `
  "file:///$($dir -replace '\\','/')/sheet-placa.html"
& $chrome --headless=new --disable-gpu --no-first-run --user-data-dir="$ud" `
  --hide-scrollbars --force-device-scale-factor=1 --window-size=1920,1080 `
  --virtual-time-budget=4000 --screenshot="$dir\menu-superior-fio.png" `
  "file:///$($dir -replace '\\','/')/sheet-fio.html"
```

`board.html` monta a prancha; `sheet-fio.html` monta o Fio em tela cheia; `sheet-placa.html`
monta a Placa; `nav.js` gera as três opções; `nav.css` tem o desenho; `tela.png` é o print
base. O Fio usa `azaath-anim.gif` no mockup; no addon o emblema é a textura `AzaathMarkAnim`
(24 quadros em 6x4).

## Notas

- As três opções mantêm a ordem das abas, os atalhos, o arraste e os controles.
- O mockup da tela cheia usa um véu no topo só para esconder o menu antigo do print; no
  addon o topo mostraria a cena.
- A identidade e o poder de item ainda não foram recriados na aba Santuário — próxima etapa.

## Implementação (27/11/2026)

O **Fio** foi implementado no addon, com o **emblema Azaath animado** (o A de pedra em
chamas azuis) no canto esquerdo. As abas continuam soltas sobre a linha e a ativa é marcada
pela gema ciano. O Friso e o efeito girando na borda foram descartados com a troca de opção.

- `Modules/Sheet/Window.lua` — emblema animado, linha, abas, gema/glow da ativa e controles
  (`BuildNav`; `NAV_GAP = 28`, `NAV_ICON = 52`; sprite 12x10, 24 fps, 5 s, loop para frente
  com crossfade de 0,5 s).
- `Modules/Sheet/Core.lua` — `HEADER_H = 80`, `NAV_FONT = 13`.
- `Media/Sheet/AzaathMarkAnim.tga` — sprite 1536×1280 com 120 quadros de 128 px, gerado por
  `tools/sheet-nav-concept/gen-mark-anim.js` a partir dos quadros do vídeo.
- `Media/Sheet/FioLine.tga` — linha do horizonte gerada por `tools/sheet-nav-concept/gen-fio.js`.
- `Media/Sheet/AzaathMark.tga` (estático), `NavCometH/V.tga` e `FriezeRune.tga` — removidas.

Prévia da animação: `azaath-anim.gif` (24 fps, 120 quadros, 5 s). O vídeo original está em
`C:\Users\Novo Usuario\Downloads\gemini_generated_video_27573a1e.mp4`; os 132 quadros usados
(2,5–8,0 s, 24 fps) ficam em `tools/sheet-nav-concept/video-frames/anim/` e o áudio foi
ignorado. O loop usa 120 quadros: os 12 últimos são um crossfade com os 12 primeiros, então
o fim emenda no início sem voltar. Para regerar:

```powershell
ffmpeg -ss 2.5 -t 5.5 -i "C:\caminho\gemini_generated_video_27573a1e.mp4" `
  -vf "fps=24,crop=720:720:280:0,scale=128:128" -an `
  "tools\sheet-nav-concept\video-frames\anim\f%03d.png"
node tools\sheet-nav-concept\gen-mark-anim.js
ffmpeg -framerate 24 -i "tools\sheet-nav-concept\preview\anim\f%03d.png" `
  -vf "scale=104:104:flags=lanczos,format=rgba,split[a][b];[b]palettegen=reserve_transparent=1[p];[a][p]paletteuse=alpha_threshold=128" `
  -loop 0 "tools\sheet-header-concept\v2\azaath-anim.gif"
```

O modo janela (`MobileWindow`) não foi alterado. Nada de novo no `.toc`: `/reload` basta.
