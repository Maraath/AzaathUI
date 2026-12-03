# Regras do Projeto — AzaathUI (ProjectAzaath)

## Estrutura do Projeto

- `AzaathUI/` — o addon. `Compat.lua` e `Core.lua` primeiro (namespace, módulos, API compatível), depois `Modules/` (um módulo por arquivo ou pasta) e `Data/` (dados gerados, não editar à mão). A ordem de carga é a do `AzaathUI.toc`.
  - `Modules/Sheet/` — ficha do personagem (tecla C): `Core.lua` (utilitários e dados), um arquivo por aba e `Window.lua` (janela, abas, eventos; carrega por último). Símbolos comuns em `Azaath.SheetUI`.
  - `Modules/Talents/` — Crisol de talentos: `Core`, `Tree` (leitura das árvores), `Visuals`, `Crucible`, `Panel`, `Page`. Símbolos comuns em `Azaath.TalentsUI`. O bloco entre `@@CURVAS DOS CANTOS@@` em `Visuals.lua` é gerado por `tools/talents-concept/gen-sounds.js`.
  - Nesses dois módulos, cada arquivo importa o que usa no topo (`local X = U.X`); estado que muda (janela atual, aba, seleção) fica direto em `U.campo`, nunca copiado para um `local`.
  - `Modules/Config/` — painel `/azaath`: `Locale.lua` (textos ptBR/enUS por chave; idioma em `AzaathUIDB.config.lang`), `Options.lua` (aplicação ao vivo, migração e o esquema das abas), `Widgets.lua` (estilo e controles), `Window.lua` (janela, navegação, busca). `Modules/Config.lua` ficou só com o Modo de Edição. Opção nova = linha em `Options.lua` + chave com rótulo e descrição nos dois idiomas.
    `Setup.lua` é o assistente completo (`/azaath setup`); `Tutorial.lua` é o tutorial ilustrado (`/azaath tutorial`, abre sozinho na primeira vez por personagem) com 18 capítulos, prints reais em `Media/Tutorial` e prévia ao vivo de barras, placas, quadros e mochila, além da tecla do mouse look na página da Câmera Action.
  - `Modules/OlhoAzaath/` — Olho de Azaath (brilho no objeto interativo mirado + ícones de coleta no minimapa). Namespace `Azaath.OlhoNS`, dados em `AzaathUIDB.olho` (o `Core.lua` migra a chave antiga `lueur`), comando `/olho`, idiomas só `enUS` e `ptBR`, texturas em `Media/OlhoAzaath`.
  - `Modules/Nav/` — código de terceiros embutido (Polestar Nav, com `CREDITS.md`/`LICENSE.txt`). Mexer só no necessário.
- `AzaathUI_Nav_EK/`, `AzaathUI_Nav_Kalimdor/` — dados de caminho por continente (addons separados, habilitados por personagem).
- `tools/` — nada daqui vai para o jogo:
  - `Sync-Jogo.ps1` — espelha os três addons na pasta do jogo e confere por hash.
  - `Atualizar-Azaath.bat` (+ `Agendar-Atualizacao-Azaath.ps1`, tarefa diária às 04:00) — regenera os dados e sincroniza.
  - `map-extract/` — extrator de dados do cliente e dos bancos de missões. `questdb.js` gera `Data/Quests/QuestDB.lua` a partir do **ForeverLoremaster** (escolha do usuário em 2026-11-20).
  - `media/` — geradores procedurais de texturas (`generate-*.js`).
  - `tutorial-media/` — prints do tutorial: `src/` guarda os originais, `build.py` limpa o aviso "Tela capturada", redimensiona e monta telas POT em TGA; `pack.js` converte para `AzaathUI/Media/Tutorial/*.blp` (BLP2 DXT1 com mipmaps). O `Tutorial.lua` referencia as medidas em `T.IMG`.
  - `tutorial-preview/` — roda o `Modules/Config/Tutorial.lua` no stub do cliente (`harness.lua` + `lupa`) e renderiza as páginas em PNG sem abrir o jogo (`render.py`); útil para conferir layout e textos.
  - `drops-espolio/` — arte da aba **Drops (Espólio)**. Parte da arte de conceito (`concept.png`, a moldura gótica com a coroa rúnica): `gen-frame.py` recorta a coroa e o corpo da moldura com alpha; `ui.py` + `textures.py` geram as texturas de `AzaathUI/Media/Drops/` (cards, pílulas, painéis, anéis de chance, ícones, fundo); `stub.lua` + `dump.lua` + `tests.lua` simulam o cliente e `render_lua.py` monta a prévia **a partir do `Modules/SheetDrops.lua` real** (sem abrir o jogo). `SheetDrops.v4.bak.lua` guarda a implementação anterior (Relicário).

## Regras de Código

1. **Limite de 200 locais por função** (o arquivo inteiro conta como uma função). Arquivos grandes agrupam constantes em tabelas e cada aba/parte grande vai para o próprio arquivo. Antes de acrescentar `local` no topo de um arquivo grande, confira a contagem.
2. **Sem globais**: tudo fica no namespace `Azaath` (`local _, Azaath = ...`). Exceções conhecidas: SavedVariables, `SLASH_*`/`BINDING_*` e `Polestar_*` (biblioteca Nav).
3. **Arquivo `.lua` novo ou `.toc` alterado** exige reiniciar o cliente; editar um `.lua` existente basta `/reload`.

## Sincronização Obrigatória com a Pasta do Jogo (WoW AddOns)

O jogo lê uma **cópia** do addon em `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`, não a pasta do projeto. Ao terminar qualquer mudança em `AzaathUI`, `AzaathUI_Nav_EK` ou `AzaathUI_Nav_Kalimdor`, rode:

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Sync-Jogo.ps1
```

Ele espelha as pastas (inclusive apagando no jogo o que saiu do projeto) e confere o conteúdo por hash. Não copie arquivos avulsos à mão: foi assim que a cópia do jogo ficou divergente até 2026-11-20.

## Escopo das Skins (`modern`, `bdo`, `blizzard` e `elegancy`)

1. **Skins Ativas**: **New Modern** (`modern`), **Black Desert** (`bdo`), **Blizzard** (`blizzard`) e **Elegancy** (`elegancy`, autorizada pelo usuário em 2026-12-02). As skins `classic` e `azaath_crystal` foram removidas antes; a skin **Azaath Reforged** (`azaath`, `Modules/AzaathHUD.lua` + barras `reforged`) e a skin de barras **Losyx** (`actionbars.layout = "bdo"`) foram removidas em **2026-11-26** e **não devem ser reintroduzidas** (o `Core.lua` converte as escolhas antigas para `modern` / layout `az`).
2. **Escopo `modern` / `bdo` / `blizzard`**: Nas skins `modern`, `bdo` e `blizzard`, a variação visual continua restrita à barra de tarefas e ao frame do personagem (vida, recurso e XP), mantendo as demais áreas da interface inalteradas.
3. **Escopo da Skin `elegancy` (autorizada em 2026-12-02)**: A skin `elegancy` é uma skin visual completa em estilo pixel-clean/minimalista escuro (`1px` hairline, painéis foscos, barras retas e tipografia limpa) que se aplica a toda a interface configurada pelo jogador: barras de ação, quadros de vida (jogador, alvo, pet e grupo), castbar, barra de XP, auras, bolsa/inventário (`inventory.style = "elegancy"`), chat, placas de nome (`nameplates.style = "elegancy"`), micromenu, minimapa, mapa-múndi e rastreador de missões.
4. **Buffs e Debuffs livres**: sem a HUD Azaath, os buffs/debuffs do jogador têm posição e tamanho livres em todas as skins (o layout `az` ancora no quadro do jogador, o `bdo` na caixa do canto e o `split` segue o minimapa).
5. **Opções "Blizzard" (pedido do usuário, 2026-11-24)**: skin `blizzard` = quadros de jogador e alvo padrão do jogo (sem as nossas auras e conjuração do alvo); barra `actionbars.layout = "blizzard"` = barras da Blizzard com o micromenu dela (o nosso some); placas `nameplates.style = "blizzard"` = placas padrão. Tudo passa por `Azaath.IsBlizzSkin/IsBlizzBars/IsBlizzPlates` e `Azaath.HideBlizzOn(chave)` (Core.lua); vale após /reload.
6. **Visual da mochila**: `inventory.style` aceita `classic`, `azaath` (Modules/InventorySkin.lua) e `elegancy` (pixel-clean escuro, também usado quando `skin == "elegancy"`).
7. **Edição Inteligente das barras (pedido do usuário, 2026-11-26)**: vale para os layouts `az` e `split` e, desde 2026-11-27, também para a réplica `blizzard` (item 8). Os controles ficam **no Modo de Edição** (`/azaath edit`), não no menu, porque o menu cobre a tela: painel flutuante "Barras de Ação" com `bars` (1 a 4) e `orientation` (`horizontal`/`vertical`), e, ao clicar numa barra, o Inspetor mostra `barN.cols` (botões por linha — ou por fileira/coluna na vertical), `barN.scale` e `barN.buttonSize`. Cada barra (`AzaathUIBar1` a `AzaathUIBar4`) arrasta e redimensiona livremente; `barN.offsetX/offsetY` guarda o deslocamento por cima da posição de fábrica. A arte de cada layout é mantida: `az` = botões lisos, `split` = octógonos + faixa de vidro (a faixa some na vertical) e a arte do losango BDO segue na postura e na munição. A barra 4 usa os slots 73-84 (`MULTIACTIONBAR3BUTTONx`, página 7).
8. **Réplica Blizzard editável em módulos (pedido do usuário, 2026-11-27)**: `actionbars.blizzAttached` (padrão `true`) controla o painel "Barras de Ação" no Modo de Edição. Acoplado, a réplica é uma peça só (como sempre foi): barra 1 dentro da arte, barra 2 acima, barra 3 à direita da 2 e barra 4 acima da 2 (empilhada só quando não couber); as asas laterais aparecem. Separado, as asas somem e viram módulos independentes: barra 1 + arte (`AzaathUIBlizzMainBar`), barras 2-4 (`AzaathUIBar2/3/4`, com `barN.buttonSize`, `barN.cols`, `barN.scale` e `offsetX/offsetY` próprios), micromenu (`AzaathUIBlizzMicroMenu`) e chaveiro+bolsas (`AzaathUIBlizzBags`, posição/escala em `blizzMicro`/`blizzBags`). Ao separar, cada módulo é congelado na posição em que estava (`customPos = true`, escala atual fixada em `scaleCustom`) e passa a ser livre; voltar a acoplar ignora essas posições e separar de novo as restaura. Tudo isso também entra no perfil de geometria por layout (`GEO_PATHS`/`GEO_KEYS`). Uma migração única (`blizzModuleSizeFix`, em `Core.lua`) devolve ao tamanho de fábrica os perfis que a primeira versão deixou com `blizzWidth`/`blizzBtnSize`/`blizzCols`/`scale` contaminados.

## Mapa-Múndi Próprio do Azaath (sem OpenMap)

O mapa antigo, portado do **OpenMap**, foi removido em 2026-11-17 (a cópia de segurança foi descartada em 2026-11-20). O mapa do `AzaathUI` está sendo criado **do zero** e **não deve depender nem copiar código ou dados de addons de terceiros** (OpenMap, Leatrix Maps etc.).

1. **Dados em tempo real vêm do jogo**: hierarquia de mapas, arte, áreas exploradas, posição, nomes e demais informações devem usar as funções do próprio cliente (`C_Map`, `C_MapExplorationInfo`, `C_TaxiMap` etc.), para que o mapa acompanhe os patches automaticamente.
2. **O que o jogo não informa ao addon** (quadros do minimapa, partes das zonas inexploradas, posição dos nomes de sub-região) é gerado pelo nosso extrator em `D:\ProjectAzaath\tools\map-extract\`, que lê os arquivos de dados do cliente instalado. Edite o extrator e gere de novo; não edite os arquivos gerados à mão. Após um patch do jogo, rode o extrator outra vez.
3. **Ervas e minérios**: podem integrar com o GatherLite quando ele estiver instalado, mas o mapa deve funcionar sem ele (coletor próprio).
   **Exceção autorizada pelo usuário (2026-11-17)**: as áreas dos objetivos de missão usam dados e código do Polestar — `Data/Map/QuestAreas.lua` (gerado por `tools/map-extract/questareas.js` a partir do `Polestar_QuestDB`, origem pfQuest/MIT, aviso em `Data/Map/QuestAreas-NOTICE.txt`) e `Modules/MapRegions.lua` (cópia do `Nav/Regions.lua` do Polestar, GPL-3.0, com crédito). Não remover essa atribuição.
   **Exceção autorizada pelo usuário (2026-11-18)**: o nível mínimo de profissão das missões (coluna `skill` de `Data/Quests/QuestDB.lua`, formato `SkillLine:nível`) vem do QuestieDB (`github.com/Questie/QuestieDB`, `data/Classic/classicQuestDB.lua`, GPL-3.0), lido por `tools/map-extract/questie-skills.js` a partir da cópia em `tools/map-extract/thirdparty/questiedb/` (não vai para o addon; nenhum addon precisa estar instalado). Crédito em `Data/Quests/QuestDB-NOTICE.txt`; não remover.
4. Mantenha a sincronização obrigatória com a pasta ativa do jogo.
