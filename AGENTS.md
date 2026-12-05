# Regras — AzaathUI (ProjectAzaath)

Idioma: responda em **PT-BR**. Alvo: **WoW Forever** (`## Interface: 16001`, WotLK sobre motor moderno); diferenças de API ficam em `Compat.lua`.

## Orçamento de leitura (economia de tokens)

1. **Nunca leia um arquivo inteiro acima de ~100 KB.** Localize com `grep` e leia só o trecho (`read` com `offset`/`limit`).
2. **Armadilhas (não abrir inteiro):** `AzaathUI/Data/Quests/ItemDrops.lua` (2,1 MB), `AzaathUI/Data/**` (gerado), `Modules/Nav/Nav/Nav2991_1.lua` e `Nav2991_2.lua` (~0,7 MB), `Modules/Config/Locale.lua` (273 KB), `Modules/WorldMap.lua` (170 KB), `tools/map-extract/thirdparty/**`, `tools/*-concept/*assets*.js` (até 8 MB), `concept-*/insp/**`.
3. **Fora do escopo por padrão** (só com `@arquivo` do usuário): `dist/`, `tools/.cache/`, `AzaathUI/Media/`, `concept-*`, `Referencias/`, `References/`, `Inspiracoes/`, `Libs/`, `docs/Dossie-ElvUI-AzaathUI.md` (152 KB) e `tools/map-extract/thirdparty/`.
4. **Não varra o projeto para se orientar:** use este arquivo, o `.toc` e um `grep` pontual.
5. Leia `docs/DECISOES.md` **somente** antes de mexer em skins, barras de ação, `GEO_PATHS`/`GEO_KEYS` ou migrações do `Core.lua`.

## Estilo de resposta

Respostas curtas e diretas: sem introduções, sem explicar o básico de Lua/WoW, sem listar possibilidades antes de agir. Escopo fechado: só o que foi pedido, sem refatorações extras. Ao terminar, um resumo em tópicos com **arquivo alterado** e **o que mudou** (1 linha cada). Não repita verificações redundantes depois de uma edição simples.

## Estrutura e onde procurar

- `AzaathUI/` — o addon. Ordem de carga = `AzaathUI.toc`: `Compat.lua` e `Core.lua` primeiro, depois `Modules/` (um módulo por arquivo/pasta) e `Data/` (gerado).
  - `Modules/Sheet/` — ficha (tecla C): `Core.lua` + uma aba por arquivo + `Window.lua` (por último). Símbolos em `Azaath.SheetUI`.
  - `Modules/Talents/` — Crisol: `Core`, `Tree`, `Visuals`, `Crucible`, `Panel`, `Page`. Símbolos em `Azaath.TalentsUI`.
  - `Modules/Config/` — painel `/azaath`: `Locale.lua` (ptBR/enUS por chave; idioma em `AzaathUIDB.config.lang`), `Options.lua` (aplicação ao vivo, migração, esquema das abas), `Widgets.lua`, `Window.lua`. `Modules/Config.lua` só tem o Modo de Edição. `Setup.lua` = `/azaath setup`; `Tutorial.lua` = `/azaath tutorial`.
  - `Modules/OlhoAzaath/` — Olho de Azaath. Namespace `Azaath.OlhoNS`, dados em `AzaathUIDB.olho`, comando `/olho`.
  - `Modules/Nav/` — terceiro embutido (Polestar Nav, com `CREDITS.md`/`LICENSE.txt`): mexa só no necessário.
- `AzaathUI_Nav_EK/`, `AzaathUI_Nav_Kalimdor/` — dados de caminho por continente (addons separados).
- `tools/` — nada daqui vai para o jogo: `Sync-Jogo.ps1` (espelha e confere por hash), `Validar-Nav.js` (confere os dados de rota: todo bloco descomprime e os `counts` batem), `Atualizar-Nav2991.js` (refaz o mapa 2991 a partir do Polestar instalado; `--check` diz se o pack instalado mudou; só manutenção), `Atualizar-Azaath.bat` (+ `Agendar-Atualizacao-Azaath.ps1`, diária 04:00), `map-extract/` (extrator + geradores), `media/`, `tutorial-media/` (prints → TGA → `AzaathUI/Media/Tutorial/*.blp`), `tutorial-preview/` (renderiza o `Tutorial.lua` sem abrir o jogo), `drops-espolio/` (arte da aba Drops).

## Regras de código

1. **Limite de 200 locais por função** (o arquivo inteiro conta como uma função): constantes em tabelas, abas grandes em arquivos próprios.
2. **Sem globais**: tudo em `Azaath` (`local _, Azaath = ...`). Exceções: SavedVariables, `SLASH_*`/`BINDING_*`, `Polestar_*`.
3. `.lua` novo ou `.toc` alterado exige reiniciar o cliente; editar `.lua` existente basta `/reload`.
4. **Edite só o trecho necessário** — não reescreva o arquivo inteiro. Opção nova = linha em `Options.lua` + chave com rótulo e descrição nos dois idiomas.

## Sincronização obrigatória com o jogo

O jogo lê uma **cópia** em `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`. Ao terminar qualquer mudança em `AzaathUI`, `AzaathUI_Nav_EK` ou `AzaathUI_Nav_Kalimdor`:

```
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Sync-Jogo.ps1
```

Ele espelha (apagando no jogo o que saiu do projeto) e confere por hash. Não copie arquivos à mão.

## Dados gerados (não editar à mão)

- `AzaathUI/Data/Map/` e `AzaathUI/Data/Quests/` vêm de `tools/map-extract/` (reexecute após patch do jogo).
- O bloco entre `@@CURVAS DOS CANTOS@@` em `Modules/Talents/Visuals.lua` é gerado por `tools/talents-concept/gen-sounds.js`.

## Dados de rota (Nav)

Os `Modules/Nav/Nav/Nav*.lua` e os addons de rota guardam zlib cru (bytes >= 128) dentro de strings Lua: são **binários** (`-text` no `.gitattributes`), nunca abra nem salve como texto. Antes de commitar ou publicar: `node tools/Validar-Nav.js` — descomprime cada bloco e confere os `counts`; o `release.yml` roda esse passo e barra o release se algo não abrir. Quando o pack de navegação do servidor mudar, `node tools/Atualizar-Nav2991.js --check` diz se o pack instalado ainda é o que está no addon (sai com 1 quando mudou) e `node tools/Atualizar-Nav2991.js` refaz o mapa 2991 a partir do `Polestar_Nav` instalado (só na máquina do desenvolvedor; o usuário final não precisa do Polestar — os arquivos prontos vão no zip). O plano para gerar os nossos próprios packs (sem depender do Polestar) está em `docs/PLANO-Rotas-Proprias.md` — parado por decisão do usuário em 2026-12-05; não mexer nisso sem pedido.

## Skins

1. Ativas: **modern**, **bdo** (Black Desert), **blizzard**, **elegancy**. Removidas e proibidas de voltar: `classic`, `azaath_crystal`, skin **Azaath Reforged** (`azaath`, `Modules/AzaathHUD.lua`) e barras **Losyx**; o `Core.lua` converte escolhas antigas para `modern`/`az`.
2. `modern`, `bdo`, `blizzard`: variação visual restrita à barra de ação e ao frame do personagem.
3. `elegancy`: skin completa pixel-clean escura (barras, quadros, castbar, XP, auras, bolsa, chat, placas, micromenu, minimapa, mapa, rastreador).
4. Buffs/debuffs livres em todas as skins (layout `az` ancora no jogador, `bdo` na caixa do canto, `split` segue o minimapa).
5. Opções "Blizzard" passam por `Azaath.IsBlizzSkin/IsBlizzBars/IsBlizzPlates` e `Azaath.HideBlizzOn(chave)`; valem após `/reload`.
6. Mochila: `inventory.style` = `classic`, `azaath` (`Modules/InventorySkin.lua`) ou `elegancy`.
7. A forma da conjuração do jogador (`castbar.player.style` = `ring`/`bar`) é escolha do jogador e vale em todas as skins e conjuntos; trocar skin/conjunto não troca o estilo.
8. Edição das barras, réplica Blizzard em módulos e detalhes de `GEO_PATHS`/`GEO_KEYS`: **ver `docs/DECISOES.md`**.

## Mapa-múndi próprio (sem OpenMap)

1. Nada de código/dados de terceiros do OpenMap ou de addons de mapa; dados em tempo real do cliente (`C_Map`, `C_MapExplorationInfo`, `C_TaxiMap`).
2. O que o jogo não informa é gerado por `tools/map-extract/` a partir do cliente instalado; reexecute após patch, não edite os gerados.
3. Exceções autorizadas pelo usuário (manter atribuições): áreas de objetivo de missão vêm do Polestar (`Data/Map/QuestAreas.lua` + `QuestAreas-NOTICE.txt` e `Modules/MapRegions.lua`, GPL-3.0) e o nível mínimo de profissão vem do QuestieDB (`Data/Quests/QuestDB.lua`, `QuestDB-NOTICE.txt`).
4. Ervas/minérios podem integrar com GatherLite, mas o mapa funciona sem ele.
