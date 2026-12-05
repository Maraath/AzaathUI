# Decisões e detalhes operacionais (leia só quando for mexer nessa área)

Referência detalhada das decisões do projeto. O `AGENTS.md` tem o resumo; este arquivo guarda o histórico e os detalhes que valem ao alterar skins, barras, `GEO_PATHS`/`GEO_KEYS` e migrações do `Core.lua`.

## Edição Inteligente das barras (pedido do usuário, 2026-11-26)

Vale para os layouts `az` e `split` e, desde 2026-11-27, também para a réplica `blizzard` (ver seção seguinte). Os controles de arrastar/redimensionar ficam **no Modo de Edição** (`/azaath edit`), não no menu, porque o menu cobre a tela: painel flutuante "Barras de Ação" com `bars` (1 a 4) e `orientation` (`horizontal`/`vertical`); ao clicar numa barra, o Inspetor mostra `barN.cols` (botões por linha — ou por fileira/coluna na vertical), `barN.numButtons` (total de botões da barra), `barN.scale` e `barN.buttonSize`. O total de botões também fica no menu (`/azaath`), vale em todas as skins/disposições e não entra no perfil de geometria; os botões que sobram ficam escondidos.

Cada barra (`AzaathUIBar1` a `AzaathUIBar4`) arrasta e redimensiona livremente; `barN.offsetX/offsetY` guarda o deslocamento por cima da posição de fábrica. A arte de cada layout é mantida: `az` = botões lisos, `split` = octógonos + faixa de vidro (a faixa some na vertical) e a arte do losango BDO segue na postura e na munição. A barra 4 usa os slots 73-84 (`MULTIACTIONBAR3BUTTONx`, página 7).

## Réplica Blizzard editável em módulos (pedido do usuário, 2026-11-27)

`actionbars.blizzAttached` (padrão `true`) controla o painel "Barras de Ação" no Modo de Edição. Acoplado, a réplica é uma peça só: barra 1 dentro da arte, barra 2 acima, barra 3 à direita da 2 e barra 4 acima da 2 (empilhada só quando não couber); as asas laterais aparecem.

Separado, as asas somem e viram módulos independentes: barra 1 + arte (`AzaathUIBlizzMainBar`), barras 2-4 (`AzaathUIBar2/3/4`, com `barN.buttonSize`, `barN.cols`, `barN.scale` e `offsetX/offsetY` próprios), micromenu (`AzaathUIBlizzMicroMenu`) e chaveiro+bolsas (`AzaathUIBlizzBags`, posição/escala em `blizzMicro`/`blizzBags`).

Ao separar, cada módulo é congelado na posição em que estava (`customPos = true`, escala atual fixada em `scaleCustom`) e passa a ser livre; voltar a acoplar ignora essas posições e separar de novo as restaura. Tudo isso também entra no perfil de geometria por layout (`GEO_PATHS`/`GEO_KEYS`). A migração única `blizzModuleSizeFix` (em `Core.lua`) devolve ao tamanho de fábrica os perfis que a primeira versão deixou com `blizzWidth`/`blizzBtnSize`/`blizzCols`/`scale` contaminados.

## Escopo da skin `elegancy` (autorizada em 2026-12-02)

Skin visual completa em estilo pixel-clean/minimalista escuro (`1px` hairline, painéis foscos, barras retas e tipografia limpa) que se aplica a toda a interface configurada pelo jogador: barras de ação, quadros de vida (jogador, alvo, pet e grupo), castbar, barra de XP, auras, bolsa/inventário (`inventory.style = "elegancy"`), chat, placas de nome (`nameplates.style = "elegancy"`), micromenu, minimapa, mapa-múndi e rastreador de missões.

## Conjuração em anel ou barra (pedido do usuário, 2026-12-05)

`castbar.player.style` (`ring` = anel/espiral, `bar` = barra horizontal) é escolha do jogador e vale em todas as skins e conjuntos: `SKIN_LOOK_PATHS` e `SKIN_PRESETS` (`Modules/Profile.lua`) não trocam o estilo. Os conjuntos continuam ajustando a geometria da conjuração (`ringSize`, `width`, `height`); a forma fica como o jogador deixou.

## Opções "Blizzard" (pedido do usuário, 2026-11-24)

Skin `blizzard` = quadros de jogador e alvo padrão do jogo (sem as nossas auras e conjuração do alvo); barra `actionbars.layout = "blizzard"` = barras da Blizzard com o micromenu dela (o nosso some); placas `nameplates.style = "blizzard"` = placas padrão. Tudo passa por `Azaath.IsBlizzSkin/IsBlizzBars/IsBlizzPlates` e `Azaath.HideBlizzOn(chave)` (`Core.lua`); vale após `/reload`.

## Buffs, debuffs e mochila

- Buffs e debuffs livres em todas as skins: o layout `az` ancora no quadro do jogador, o `bdo` na caixa do canto e o `split` segue o minimapa.
- `inventory.style` aceita `classic`, `azaath` (`Modules/InventorySkin.lua`) e `elegancy` (pixel-clean escuro, também usado quando `skin == "elegancy"`).

## Migrações e compatibilidade no `Core.lua`

- Escolhas antigas das skins `classic`/`azaath_crystal` e do layout Losyx são convertidas para `modern` / `az`; as skins removidas não devem ser reintroduzidas.
- A chave antiga `lueur` do Olho de Azaath é migrada para `AzaathUIDB.olho`.
- `blizzModuleSizeFix` (acima) roda uma única vez por perfil.

## Mapa: exceções autorizadas de terceiros

- Áreas dos objetivos de missão: `Data/Map/QuestAreas.lua` (gerado por `tools/map-extract/questareas.js` a partir do `Polestar_QuestDB`, origem pfQuest/MIT, aviso em `Data/Map/QuestAreas-NOTICE.txt`) e `Modules/MapRegions.lua` (cópia do `Nav/Regions.lua` do Polestar, GPL-3.0, com crédito). Não remover a atribuição.
- Nível mínimo de profissão das missões (coluna `skill` de `Data/Quests/QuestDB.lua`, formato `SkillLine:nível`): vem do QuestieDB (`github.com/Questie/QuestieDB`, `data/Classic/classicQuestDB.lua`, GPL-3.0), lido por `tools/map-extract/questie-skills.js` a partir da cópia em `tools/map-extract/thirdparty/questiedb/`. Crédito em `Data/Quests/QuestDB-NOTICE.txt`; não remover.
