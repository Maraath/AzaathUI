# Conceito — novo menu superior da ficha

Estudo visual para substituir a faixa de identidade + abas + poder de item + botões da
ficha (tecla C). **Nada foi alterado no addon**: são só as imagens e o HTML/CSS que as gera.

## Imagens

- `menu-superior-conceito.png` — prancha 1920×1220 com o antes (print real), o conceito A,
  o conceito B e os detalhes em 1,7×.
- `menu-superior-tela.png` — o conceito A aplicado sobre o print real da aba Masmorras,
  1920×1080 (mesmo tamanho do cliente).

## Os dois caminhos

- **A · Faixa de obsidiana (recomendado)** — faixa de 112 px com moldura 9-slice (obsidiana,
  fio de ouro, cantos chanfrados), identidade em medalhão à esquerda, abas entalhadas com
  recesso iluminado e gema ciano na ativa, selo de poder de item com estrela de 4 pontas e
  controles integrados à direita.
- **B · Relicário** — sem moldura, retrato em arco, abas suspensas por fios na linha do
  horizonte (pinos de ouro; o ativo vira uma gema ciano), selo astrolábio e controles soltos.
  Mais leve e mais próximo do Grimório.

## Como regerar

```powershell
$chrome = 'C:\Program Files\Google\Chrome\Application\chrome.exe'
$dir = 'D:\ProjectAzaath\tools\sheet-header-concept'
& $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 `
  --window-size=1920,1220 --virtual-time-budget=4000 `
  --screenshot="$dir\menu-superior-conceito.png" "file:///$($dir -replace '\\','/')/board.html"
& $chrome --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 `
  --window-size=1920,1080 --virtual-time-budget=4000 `
  --screenshot="$dir\menu-superior-tela.png" "file:///$($dir -replace '\\','/')/sheet.html"
```

`board.html` monta a prancha; `sheet.html` monta a tela cheia. `header.js` gera os dois
menus; `concept.css` tem o desenho; `tela.png` é o print base (1920×1080).

## Se for implementado

- A faixa tem 112 px (o cabeçalho atual ocupa ~96), então `HEADER_H` e o offset do conteúdo
  sobem ~16 px; dá para compactar para 96 px se preferir não mexer no layout.
- Tudo é desenhável com texturas 9-slice geradas (como as do Grimório) + FontStrings
  (Cinzel/Noto). Abas, tooltips, arraste, tecla C, ordem das abas e o orbe continuam no Lua.
