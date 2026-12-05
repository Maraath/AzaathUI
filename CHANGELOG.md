# Changelog

## 0.1.10

### English (enUS)

#### English (enUS) support

- **Full English support, kept in this build:** every window, options page, tooltip, popup, chat message and slash command is localized (introduced in 0.1.9), and every new option and message of this release — bar button count, Blizzard status text, castbar style labels, clickable chat channels, bag view mode and reload popups — is bilingual too, switching live with the addon language.

#### Theme: the skin now changes the whole look

- **One skin, one theme (`ApplySkinLook`):** picking a skin now also switches action bars, unit frames, party, bag, utility menu, minimap shape, world map, quest tracker and nameplates at once, without touching the sizes and positions you set.
- **Skin presets** (Azaath/Elegancy/Zerker/Blizzard) now ask for the reload and start from a clean state instead of inheriting the Blizzard bar-layout/party backup.
- **Castbar shape is a player choice in every theme:** "Circular (spiral)" or "Linear (bar)" stays as you set it when you change skin or apply a preset.
- **Reload prompts** for the appearance choices that are only complete after `/reload` (unit frame, party, action bars, world map, tracker and castbar styles).

#### Action bars

- **Button count per bar:** `actionbars.barN.numButtons` (1–12; utility bars 6) is available in the options and in the Edit Mode Inspector for every skin and layout. Extra buttons are hidden and the bar shrinks to fit, so a 6-button bar no longer reserves 12 slots.
- **Blizzard bar replica** computes rows/columns from that count, hides the unused buttons and only stacks/detaches the utility bars when they need the space.

#### Blizzard player frame

- **Status text option** (`unitframes.blizzPlayer.statusText`): automatic (Blizzard), off, percentage, numeric or both (e.g. `12,345 (56%)`). Percentages come from the client's `UnitHealthPercent`/`UnitPowerPercent` curves, so they keep working with secret values in combat.

#### Chat

- **Clickable channel tags:** `[Party]`, `[Guild]`, `[Raid]`, `[Instance]`, `[Officers]` and numbered channels are links that open the chat box already pointed at that channel — no typing `/p`, `/g` or `/ra`.
- **Full channel names by default:** old Elegancy profiles had "short channels" forced on; it is turned off once, and the option remains for those who prefer `[P]`/`[G]`/`[Gu]`.

#### Auras and Edit Mode

- **Buffs no longer get stuck behind the action bars:** the context system no longer stores player buff/debuff positions, and a one-time repair (`RepairAuraPins`) unpins the profiles (and layout snapshots) already affected.
- **Edit Mode:** buffs/debuffs are no longer "restored" to an absolute position when another element is moved, and the scaled buff container converts coordinates correctly.

#### Bags

- **Bag art follows the bag setting:** `inventory.style` (not the main skin) decides the Blizzard/Azaath/Elegancy art, so "Blizzard skin + Azaath bag" no longer mixes the Blizzard bag strip and Equip panel.
- **Open mode works:** "Equipped panel" and "Bags only" apply again even with the legacy `unified` flag left on; view-mode changes apply live and the bag rises above Blizzard's combined bag window.
- **`/azaath bagdiag`** prints the bag state for troubleshooting.

#### Action camera

- **Crosshair cleanup:** the cast-progress ring on the crosshair (and its option) was removed, and the camera module no longer listens to five cast events.

#### Magic path (Nav): corrupt route data no longer breaks it

- **`DecompressString(): internal decompression error` (thousands per session) on the magic path (`Nav`):** the two data files of map 2991 (Zephras Isle, `Modules/Nav/Nav/Nav2991_1.lua` and `Nav2991_2.lua`) had been saved as UTF-8 text at some point, so every compressed byte above 127 was replaced by the UTF-8 replacement character and the client's `DecompressString` raised on every search, flooding the error log and tainting actions ("A ação falhou devido a um AddOn"). Both files were rebuilt from the source data (same 2026-11-16 generation, same clusters), with `floor` included: the vertical data now lives in the source's region pages (`Region2991_*.lua`) instead of the old `packed.floor`, and those blocks were copied back, so the map is complete (surfaces above and below the base) and every search decodes.
- **A corrupt route file can no longer spam errors (`PathGrid`):** decompressing a packed block is now isolated; a block the client refuses drops that map from the router once (the magic path points straight there and `/azaath caminho` reports `DECODE <field>`) instead of raising again on every frame. `API` also checks `Enum.CompressionMethod.Zlib` before keeping the maps.
- **`.gitattributes`:** the three raw-binary 2991 route files are marked `-text` like the route addons, so no tool converts their line endings again.
- **Automation (`tools/`):** `Validar-Nav.js` decompresses every route block, compares the fields with each map's `counts` and flags the UTF-8 corruption signature; it runs on every push/PR touching route data and **before packaging**, so a broken map blocks the release. `Atualizar-Nav2991.js` rebuilds map 2991 (parts + `floor`) from an installed Polestar in one command; with `--check` it only compares and says whether the installed pack changed (exit 1) or is still the one in the addon. End users need nothing: the finished files ship inside the AzaathUI zip and the addon never reads Polestar's files at runtime.

#### Data and internals

- **Client build 1.60.1.71309:** map data regenerated; quest database and dungeon quests refreshed, with pt-BR text fixes (leftover "rápido/rápida", wrong counts and duplicated titles).
- **Lua 5.1 limits:** bag build constants moved to the module table, so the 60-upvalue limit cannot take the whole file down.
- **Combat safety:** profile/theme/context changes queued in combat now go through the shared `RunOutOfCombat` path.
- **CI:** route data is validated on every push/PR and before packaging; `Tools/Atualizar-Nav2991.js --check` tells whether the installed Polestar pack changed.

---

### Português (ptBR)

#### Suporte a inglês (enUS)

- **Suporte completo a inglês, mantido nesta versão:** toda janela, página de opções, tooltip, popup, mensagem de chat e comando de barra é localizada (introduzido na 0.1.9), e toda opção e mensagem nova desta versão — total de botões das barras, texto de status do quadro Blizzard, rótulos do estilo de conjuração, canais clicáveis no chat, modo de exibição da mochila e avisos de recarga — também é bilíngue, trocando na hora com o idioma do addon.

#### Tema: a skin agora muda o visual inteiro

- **Uma skin, um tema (`ApplySkinLook`):** escolher a skin também troca barras de ação, quadros de unidade, grupo, mochila, menu de utilidades, forma do minimapa, mapa-múndi, rastreador e placas de uma vez, sem mexer nos tamanhos e posições que você definiu.
- **Conjuntos de skin** (Azaath/Elegancy/Zerker/Blizzard) agora pedem a recarga e começam do zero em vez de herdar o backup de layout de barras/grupo da skin Blizzard.
- **A forma da conjuração é escolha do jogador em todos os temas:** "Círculo (espiral)" ou "Linear (barra)" continua como você deixou ao trocar de skin ou aplicar um conjunto.
- **Avisos de recarga** para as escolhas de aparência que só ficam completas depois de `/reload` (estilos de quadro, grupo, barras, mapa-múndi, rastreador e conjuração).

#### Barras de ação

- **Total de botões por barra:** `actionbars.barN.numButtons` (1–12; barras de utilidades 6) está nas opções e no Inspetor do Modo de Edição, em qualquer skin ou disposição. Os botões que sobram ficam escondidos e a barra encolhe para caber — uma barra de 6 botões não reserva mais 12 espaços.
- **Réplica Blizzard** calcula linhas/colunas por essa contagem, esconde os botões sem uso e só empilha/desacopla as barras de utilidades quando precisam de espaço.

#### Quadro Blizzard do jogador

- **Opção de texto de status** (`unitframes.blizzPlayer.statusText`): automático (Blizzard), desligado, porcentagem, número ou os dois (ex.: `12.345 (56%)`). As porcentagens vêm das curvas `UnitHealthPercent`/`UnitPowerPercent` do cliente, então continuam funcionando com valores secretos em combate.

#### Chat

- **Tags de canal clicáveis:** `[Grupo]`, `[Guilda]`, `[Raide]`, `[Instância]`, `[Oficiais]` e canais numerados são links que abrem a caixa de chat já apontada para aquele canal — sem digitar `/p`, `/g` ou `/ra`.
- **Nomes completos de canal por padrão:** perfis antigos da Elegancy tinham "canais abreviados" forçado; a opção é desligada uma única vez e continua disponível para quem preferir `[P]`/`[G]`/`[Gu]`.

#### Auras e Modo de Edição

- **Buffs não ficam mais presos atrás das barras de ação:** o sistema de contextos não guarda mais a posição dos buffs/debuffs do jogador, e um reparo único (`RepairAuraPins`) desprende os perfis (e as fotos de layout) já afetados.
- **Modo de Edição:** buffs/debuffs não são mais "restaurados" para uma posição absoluta ao mover outro elemento, e o contêiner de buffs com escala converte as coordenadas corretamente.

#### Mochila

- **A arte da mochila segue a opção da mochila:** `inventory.style` (e não a skin principal) decide a arte Blizzard/Azaath/Elegancy, então "skin Blizzard + mochila Azaath" não mistura mais a faixa de bolsas e o painel Equipado da Blizzard.
- **Modo de abertura funciona:** "Painel Equipado" e "Só a mochila" voltam a valer mesmo com o antigo `unified` ligado; a troca do modo de exibição aplica na hora e a mochila sobe acima da janela combinada da Blizzard.
- **`/azaath bagdiag`** imprime o estado da mochila para diagnóstico.

#### Câmera Action

- **Limpeza da mira:** o anel de progresso de conjuração na mira (e sua opção) foi removido, e o módulo de câmera não escuta mais cinco eventos de conjuração.

#### Caminho mágico (Nav): dados de rota corrompidos não quebram mais

- **`DecompressString(): internal decompression error` (milhares por sessão) no caminho mágico (`Nav`):** os dois arquivos de dados do mapa 2991 (Zephras, `Modules/Nav/Nav/Nav2991_1.lua` e `Nav2991_2.lua`) tinham sido salvos como texto UTF-8 em algum momento, então todo byte comprimido acima de 127 virou o caractere de substituição do UTF-8 e o `DecompressString` do cliente passou a estourar a cada busca — enchendo o log de erros e contaminando ações ("A ação falhou devido a um AddOn"). Os dois arquivos foram refeitos dos dados de origem (mesma geração de 2026-11-16, mesmos clusters), com o `floor` incluído: os dados verticais agora vivem nas páginas de região da origem (`Region2991_*.lua`) em vez do antigo `packed.floor`, e esses blocos foram copiados de volta — o mapa fica completo (superfícies acima e abaixo da base) e toda busca decodifica.
- **Arquivo de rota corrompido não gera mais enxurrada de erros (`PathGrid`):** a descompressão de um bloco empacotado agora é isolada; um bloco que o cliente recusa tira aquele mapa do roteador uma única vez (o caminho mágico aponta reto ali e o `/azaath caminho` mostra `DECODE <campo>`), em vez de estourar de novo a cada quadro. O `API` também confere `Enum.CompressionMethod.Zlib` antes de manter os mapas.
- **`.gitattributes`:** os três arquivos de rota 2991 com bytes crus ficam marcados `-text`, como os addons de rota, para nenhuma ferramenta converter as quebras de linha deles de novo.
- **Automação (`tools/`):** o `Validar-Nav.js` descomprime cada bloco de rota, compara os campos com os `counts` de cada mapa e acusa a assinatura da corrupção UTF-8; ele roda em todo push/PR que mexa nos dados de rota e **antes do empacotamento**, então um mapa quebrado barra o release. O `Atualizar-Nav2991.js` refaz o mapa 2991 (partes + `floor`) de um Polestar instalado em um comando; com `--check` ele só compara e diz se o pack instalado mudou (sai com 1) ou se ainda é o que está no addon. O usuário final não precisa de nada: os arquivos prontos vão no zip do AzaathUI e o addon nunca lê os arquivos do Polestar em tempo de execução.

#### Dados e bastidores

- **Cliente 1.60.1.71309:** dados do mapa regerados; base de missões e missões de masmorra atualizadas, com correções de texto em pt-BR (sobras de "rápido/rápida", contagens erradas e títulos duplicados).
- **Limites do Lua 5.1:** constantes da mochila passaram para a tabela do módulo, então o limite de 60 upvalues não derruba mais o arquivo inteiro.
- **Segurança em combate:** trocas de perfil/tema/contexto enfileiradas em combate passam pelo caminho único `RunOutOfCombat`.
- **CI:** os dados de rota são validados em todo push/PR e antes do empacotamento; `Tools/Atualizar-Nav2991.js --check` diz se o pack do Polestar instalado mudou.

## 0.1.9

### English (enUS)

#### Full English (enUS) Support
- **Whole addon localized (`Core`, `Modules/`, `Config`):** every slash command, chat message, tooltip, popup, dialog, options page, character sheet tab (Attributes, Skills, Reputation, PvP, Sanctuary, Dungeons, Drops), loot roll/celebration, world map, quest tracker/navigation, professions, merchant, inventory, nameplates, chat and Olho de Azaath now renders in English when the addon language is `enUS`. Portuguese keeps working exactly as before.
- **New `Azaath.L(pt, en)` helper (`Core`):** single source of truth for runtime strings, driven by `Azaath.db.config.lang` (`Azaath.LangCode`), falling back to the game client when set to `auto`.
- **Live language switch:** the existing language choice now changes the **entire addon** on the spot — no `/reload` needed. Modules register `Azaath:RegisterRelocalize` callbacks (`Core`) so open windows, tabs, bar labels, tooltips and prices refresh immediately.
- **Language option moved to *General & Modules*:** `config.lang` (`auto` / `ptBR` / `enUS`) now lives in the general page, with clearer labels explaining that it affects the whole addon instead of just the panel.
- **Layout recalculated on switch:** sheet navigation tabs, mobile window tabs, professions lanes/filters, bag labels and other measured elements recompute their widths after a language change, so English labels never overlap.
- **TOC:** `## Notes` is now English and a new `## Notes-ptBR` carries the Portuguese description for the ptBR client.
- **English strings for gameplay data:** profession verbs (`SMELT`, `FORGE`, `TRANSMUTE`...), difficulty/skill-up labels, stat and telemetry headers, money format (`gold`/`silver`/`copper`) and the built-in Lua error report were all translated; tooltip edge-case translations for DataTexts panels were added.

#### Fixes & Improvements
- **Blizzard & skin parity in English:** Blizzard-framed bags, drop panels, sheet headers and tooltips now keep the same casing and spacing in both languages.
- **Minor:** chat, minimap, combat text and action bars no longer print leftover Portuguese in English mode.

---

### Português (ptBR)

#### Suporte Completo a Inglês (enUS)
- **Addon inteiro localizado (`Core`, `Modules/`, `Config`):** todo comando de barra, mensagem no chat, tooltip, popup, diálogo, página de opções, aba da ficha (Atributos, Perícias, Reputação, JxJ, Santuário, Masmorras, Drops), rolagem/celebração de loot, mapa-múndi, rastreador e navegação de missões, profissões, mercador, mochila, placas de nome, chat e Olho de Azaath agora aparecem em inglês quando o idioma do addon é `enUS`. O português continua funcionando exatamente como antes.
- **Novo helper `Azaath.L(pt, en)` (`Core`):** fonte única dos textos em tempo de execução, controlada por `Azaath.db.config.lang` (`Azaath.LangCode`), com fallback para o idioma do cliente quando está em `auto`.
- **Troca de idioma ao vivo:** a escolha de idioma agora muda o **addon inteiro** na hora — sem `/reload`. Os módulos registram callbacks em `Azaath:RegisterRelocalize` (`Core`) para atualizar janelas abertas, abas, rótulos de barras, tooltips e preços imediatamente.
- **Opção de idioma movida para *Geral & Módulos*:** `config.lang` (`auto` / `ptBR` / `enUS`) agora fica na página geral, com textos mais claros explicando que vale para todo o addon e não só para o painel.
- **Layout recalculado na troca:** abas da ficha, abas da janela mobile, pistas/filtros de profissões, rótulos das bolsas e outros elementos medidos recalculam a largura após mudar o idioma, então rótulos em inglês não se sobrepõem.
- **TOC:** `## Notes` agora está em inglês e um novo `## Notes-ptBR` traz a descrição em português para o cliente ptBR.
- **Textos de jogo em inglês:** verbos de profissão (`SMELT`, `FORGE`, `TRANSMUTE`...), rótulos de dificuldade/skill-up, cabeçalhos de atributos e telemetria, formato de dinheiro (`gold`/`silver`/`copper`) e o relatório de erros de Lua foram traduzidos; adicionadas traduções de tooltip para os painéis de DataTexts.

#### Correções e Melhorias
- **Paridade Blizzard e skins em inglês:** bolsas, painéis de drops, cabeçalhos da ficha e tooltips no estilo Blizzard mantêm a mesma caixa alta e espaçamento nos dois idiomas.
- **Diversos:** chat, minimapa, texto de combate e barras de ação não mostram mais português residual no modo inglês.

## 0.1.8

### English (enUS)

#### Fixes & Improvements
- **Pet Frame & Happiness Across All Skins (`PetFrame`, `Core`, `Profile`, `PetTargetFrame`, `Config`, `HideBlizz`):**
  - The Azaath pet frame and happiness indicator now appear across **all** skins (**Modern**, **Elegancy**, **Black Desert / BDO**, and **Blizzard**).
  - Added a faithful Blizzard pet frame layout using the client's native `UI-HUD-UnitFrame-TargetofTarget-PortraitOn` frame atlas, circular portrait, health bar above the resource bar, and the HD pet happiness indicator (`UI-PetHappiness` / `UI-PetNeutral` / `UI-PetMad`) on the right side, with Edit Mode and `PetTargetFrame` support.
  - Fixed the pet happiness tooltip so **Diet** (`C_PetInfo.GetPetFoodTypes()` table return and legacy fallback) displays properly alongside happiness status, damage modifier, and loyalty rate.
- **Blizzard Player Frame Colors (`BlizzPlayerFrame`):** Fixed the dark/muted health and mana bar colors on the default Blizzard player frame by layering `blizzArt` behind the status bars (`+1` vs `+2`, moving combat/resting overlays to `topLayer`) and aligning the bar slot bounds cleanly below the name divider.
- **Elegancy Unit Frame Health Tag (`Profile`, `TagsCatalog`):** Fixed `[health:current]` rendering literally on Elegancy unit frames by switching the Elegancy preset to `[health:cur]` and adding `[health:current]` as an alias in `TagsCatalog`.

---

### Português (ptBR)

#### Correções e Melhorias
- **Quadro do Pet e Mostrador de Felicidade em Todas as Skins (`PetFrame`, `Core`, `Profile`, `PetTargetFrame`, `Config`, `HideBlizz`):**
  - O quadro do pet e o indicador de felicidade agora aparecem em **todas** as skins (**Modern**, **Elegancy**, **Black Desert / BDO** e **Blizzard**).
  - Adicionado layout fiel à Blizzard para o quadro do pet usando o atlas nativo `UI-HUD-UnitFrame-TargetofTarget-PortraitOn`, retrato circular, vida acima da barra de recurso, mostrador HD de felicidade (`UI-PetHappiness` / `UI-PetNeutral` / `UI-PetMad`) ao lado direito e suporte completo ao Modo de Edição e ao `PetTargetFrame`.
  - Corrigido o card de informação da felicidade para exibir a **Dieta** do pet (compatível com o retorno em tabela de `C_PetInfo.GetPetFoodTypes()` e fallback legado), além do estado, dano e lealdade.
- **Cores do Quadro de Jogador Blizzard (`BlizzPlayerFrame`):** Corrigidas as cores mortas/escuras das barras de vida e mana no quadro de jogador padrão da skin Blizzard, colocando `blizzArt` atrás das barras (`+1` contra `+2`, com overlays de combate/descanso em `topLayer`) e alinhando os limites das barras abaixo do divisor de nome.
- **Tag de Vida da Skin Elegancy (`Profile`, `TagsCatalog`):** Corrigido o texto literal `[health:current]` nos quadros de unidade da skin Elegancy, ajustando o preset para `[health:cur]` e adicionando `[health:current]` como alias no `TagsCatalog`.

## 0.1.7

### English (enUS)

> **About the New Theme System:** Our new unified theme system is currently **in development**. The **Blizzard** theme is the first one we are actively focusing on and polishing right now, and we will be refining the remaining themes (**Modern**, **Black Desert / BDO**, and **Elegancy**) soon!

#### What's New
- **New Theme System & Elegancy Preview:** Laid the foundation for a unified theme and media engine (`Theme`, `Media`, `Profile`, `Tags`, `Movers`), introducing early support for the **Elegancy** dark minimal theme alongside shared profile management.
- **AuraWatch, DataTexts & Tooltips:** Added built-in aura/proc tracking (`AuraWatch`), screen info texts (`DataTexts`), and custom Azaath tooltips (`Tooltip`).
- **Modular Chat:** Reorganized the chat module into cleaner parts (window, player info, whispers, and context menu) for smoother behavior.

#### Improvements & Fixes
- **Blizzard Theme & Action Bars:** Major polish on the Blizzard bar replica (custom gryphons, frame art, and slot borders), player frame, and stance/pet bars.
- **World Map & Questing:** Adjusted quest icon scaling on the World Map so quest pins remain clearly visible even when zoomed out, without cluttering the map. Also improved the Quest Tracker, map chrome, and quest database.
- **General UI & Options:** Refinements across the `/azaath` options panel, Edit Mode, inventory & equipment handling, unit/party frames, combat text, cast bar, nameplates, and minimap.

#### Known Issues
- **Pet Bar & Happiness:** The pet bar and pet happiness indicator are not appearing as they should; we are already working on fixing this.
- **Buffs Bar Position on Theme Switch:** When switching themes, your buffs bar may occasionally end up behind the action bar, requiring you to move it back to where it was.
- **Quest Card on Map Close:** When hovering over a quest on the map and closing the map, the quest card may remain stuck under the cursor (simply moving the mouse makes it disappear).

---

### Português (ptBR)

> **Sobre o Novo Sistema de Temas:** O nosso novo sistema de temas está **em desenvolvimento**. O primeiro tema em que estamos trabalhando e polindo ativamente é o tema **Blizzard**, e em breve vamos refinar os outros temas (**Modern**, **Black Desert / BDO** e **Elegancy**)!

#### Novidades
- **Novo Sistema de Temas e Prévia do Elegancy:** Base unificada de temas, mídia, perfis compartilhados e posicionamento (`Theme`, `Media`, `Profile`, `Tags`, `Movers`), já trazendo os primeiros passos do tema minimalista escuro **Elegancy**.
- **AuraWatch, DataTexts e Tooltips:** Novos módulos integrados para acompanhar auras/procs (`AuraWatch`), textos informativos na tela (`DataTexts`) e dicas de tela personalizadas (`Tooltip`).
- **Chat Modularizado:** O chat foi reorganizado em partes menores (janela, informações de jogadores, sussurros e menu) para ficar mais estável e fácil de manter.

#### Melhorias e Correções
- **Tema Blizzard e Barras de Ação:** Grandes melhorias na réplica das barras Blizzard (novas artes de grifos, moldura e slots), no quadro do jogador e nas barras de postura/ajudante.
- **Mapa-Múndi e Missões:** Ajustamos o tamanho dos ícones de missões no mapa para que fiquem bem visíveis mesmo com o mapa afastado, sem exagero. Também melhoramos o rastreador de missões, o visual do mapa e a base de quests.
- **Interface e Configurações:** Diversos ajustes no painel `/azaath`, Modo de Edição, mochila e equipamentos, quadros de unidade e grupo, texto de combate, barra de conjuração, placas de nome e minimapa.

#### Erros Conhecidos
- **Barra do Pet e Felicidade:** A barra do pet e a felicidade não aparecem como deveriam e já estamos trabalhando nisso.
- **Posição da Barra de Buffs ao Trocar de Tema:** Ao mudar de tema, eventualmente sua barra de buffs pode ir para trás da barra de ação, sendo necessário movê-la novamente para onde estava.
- **Card de Missão ao Fechar o Mapa:** Ao passar o mouse em uma missão no mapa e fechar o mapa, o card da missão continua sob o mouse (basta mexer o mouse que ele some).

## 0.1.6

### English (enUS)

#### New Features
- **Pet Target Frame (`PetTargetFrame`):** Added an editable `pettarget` unit frame matching the active skin (`modern`, `bdo`, or Blizzard fallback) with combat-safe `RegisterUnitWatch`, left-click targeting, middle-click focus, and right-click unit menu.
- **Party Frames Redesign (`PartyFrames`):** Rebuilt party frames (`party1`–`party4`) with faceted class-colored level diamonds, brushed health/resource bars, dispellable debuff gems, range dimming, and a taint-free Azaath right-click menu.
- **Bag Item Use in Combat (`inventory.combatUse`):** Added an option to allow right-clicking consumables and quest items directly from bags during combat.

#### Fixes & Improvements
- **Quest Map Filtering (`QuestDB`, `WorldMap`, `QuestRoute`):** Fixed level-60 holiday/event quests, profession quests, reputation-locked quests, chain-superseded breadcrumbs, `parentQuest` sub-quests, missing class/race restrictions, and item-only quests appearing when unavailable. Switched `PlayerSkills()` to `C_SkillInfo`/`C_SkillLine`, matched seasonal events individually against `C_Calendar` titles, prevented `SpecialFlags & 2` from hiding normal exploration/script quests, and indexed map pins by starter map (`GetMapAvailableQuests`).
- **UI, Combat & Navigation:** General refinements across `Dialog`, `QuestNav`, `Nameplates`, `Inventory`, `BlizzPlayerFrame`, `Minimap`, `Compass`, and `Nav` routing, plus `.gitattributes` binary protection for continent navigation meshes.

---

### Português (ptBR)

#### Novidades
- **Quadro do Alvo do Ajudante (`PetTargetFrame`):** Novo quadro para a unidade `pettarget` acompanhando a skin ativa (`modern`, `bdo` ou padrão Blizzard), com `RegisterUnitWatch` seguro em combate, clique esquerdo para selecionar alvo, meio para foco e direito para menu de unidade.
- **Novo Visual dos Quadros de Grupo (`PartyFrames`):** Quadros de grupo (`party1`–`party4`) redesenhados com losangos facetados na cor da classe, barras escovadas de vida/recurso, gemas de debuffs dissipáveis, indicação de alcance e menu próprio livre de contaminação (taint).
- **Uso de Itens da Mochila em Combate (`inventory.combatUse`):** Nova opção para permitir clicar com o botão direito em poções, comidas e itens de missão diretamente na mochila durante o combate.

#### Correções e Melhorias
- **Filtro de Missões no Mapa (`QuestDB`, `WorldMap`, `QuestRoute`):** Corrigido o vazamento de missões de nível 60 de feriados/eventos, profissões, reputação, etapas já superadas em cadeias, submissões sem missão pai ativa (`parentQuest`), restrições ausentes de classe/raça e missões iniciadas apenas por item. Atualizada a leitura de perícias para `C_SkillInfo`/`C_SkillLine`, validação individual de eventos pelo título no `C_Calendar`, remoção de falsos positivos de evento em missões de exploração (`SpecialFlags & 2`) e indexação dos pinos do mapa pelo mapa de origem do iniciador (`GetMapAvailableQuests`).
- **Interface, Combate e Navegação:** Ajustes gerais em `Dialog`, `QuestNav`, `Nameplates`, `Inventory`, `BlizzPlayerFrame`, `Minimap`, `Compass` e roteamento `Nav`, além de proteção binária em `.gitattributes` para as malhas de navegação dos continentes.

## 0.1.5

### English (enUS)

#### Fixes
- **Character Sheet (`Sanctuary`, `Talents`, `Grimoire`, etc.) in Combat:** Fixed a bug that prevented opening or closing the Character Sheet (`AzaathUISheet`) and its tabs while in combat (`InCombatLockdown`). Moved the Dungeons tab's secure Group Finder action (`U.queueBtn`) to a floating `UIParent` overlay (`AzaathUIDungeonQueueSecure`) so `AzaathUISheet` remains unprotected and can always be opened or closed with `ESC`, keybinds, or the close button inside or outside combat.

---

### Português (ptBR)

#### Correções
- **Ficha do Personagem (`Santuário`, `Talentos`, `Grimório`, etc.) em Combate:** Corrigido um bug que impedia abrir ou fechar a ficha do personagem (`AzaathUISheet`) e suas abas durante o combate (`InCombatLockdown`). A ação segura do botão do Localizador de Grupos na aba Masmorras (`U.queueBtn`) foi movida para um overlay flutuante em `UIParent` (`AzaathUIDungeonQueueSecure`), mantendo `AzaathUISheet` desprotegido para abrir e fechar normalmente com `ESC`, atalhos ou o botão de fechar dentro ou fora de combate.

## 0.1.4

### English (enUS)

#### New Features
- **Illustrated Tutorial (`/azaath tutorial`):** Added an interactive 18-chapter guided tour covering the Character Sheet (Sanctuary, Grimoire, Talents, Professions, Reliquary, Dungeons), action bars, nameplates, unit frames, bags, world/combat, modules, shortcuts, and conclusion. Opens automatically once per character (never during combat), uses real interface screenshots with numbered callouts, applies live visual previews for bars/plates/frames/bags, includes a live Action Camera toggle and `AZAATH_MOUSELOOK` keybind picker, and marks reload-required changes with an **Apply & Reload** button.
- **Compact Windowed Character Sheet ("Mobile" Mode):** Added a dedicated `950x620` windowed layout for the Character Sheet (`C`) with full Azaath styling across all main and extra tabs, plus a quick toggle between fullscreen Sanctuary and windowed mode.
- **Smart Action Bar Editing (`/azaath edit`):** Action bars 1–4 (`AzaathUIBar1`–`4`) can now be dragged and resized independently in Edit Mode, with a floating bar panel for active bar count (1–4) and horizontal/vertical orientation, plus per-bar button size, buttons-per-row/column (`cols`), and scale in the Inspector. Bar 4 uses slots 73–84, and the `split` glass strip adapts cleanly to vertical layouts.
- **Modular Blizzard Bar & Player Frame Replica:**
  - **Blizzard Action Bars:** Can now be detached (`blizzAttached = false`) into independent draggable/scalable modules (Main Bar, Bars 2–4, Micro Menu, Bags + Keyring) while preserving Azaath cooldowns, range indicators, procs, and rotation assist.
  - **Blizzard Player Frame (`BlizzPlayerFrame`):** Custom Azaath-built replica featuring sculpted Paladin Silver Hand frame art (`paladin`, `auto`, or `none`) alongside standard Blizzard atlas fallback.
- **Pet Frame (`PetFrame`):** Added an editable pet unit frame matching the active character skin (`modern` or `bdo`), complete with pet happiness indicator and damage modifier tooltip.
- **Ammo Counter (`AmmoFrame`):** Added a compact, editable diamond + pill counter tracking equipped/bagged arrows, bullets, or thrown weapons with a configurable low-ammo alert.
- **Combo Points:** Added Rogue/Druid combo points to Modern unit frames, BDO HUD (animated blades), and enemy nameplates.

#### Visual & UI Redesigns
- **Options Codex (`/azaath`) & Setup Wizard (`/azaath setup`):** Reorganized options into 5 macro-domains (*Panel & Theme*, *Combat & HUD*, *Camera & Action*, *World & Questing*, *Bags, Loot & Chat*) with 14 focused modules, a 1-click AzaathUI vs. Blizzard module grid, hero banners, inline keybind capture, and collapsible size/position drawers. Expanded Setup Wizard to 8 sessions with 2x2 profile presets, a 22-module catalog, snapshot/revert on skip, and an interactive summary.
- **Reliquary / Drops Tab (`SheetDrops`):** Full 1920x1080 "Espólio" redesign with origin/level/rarity filters, category tree, 3x4 item card grid, embedded live `ItemCard` details with "Where to Obtain" and drop-chance rings, 3D dressing room toggle, and automatic learning of looted drops (`LOOT_OPENED`) and visited vendors (`MERCHANT_SHOW`).
- **Dungeons Tab (`SheetDungeons`):** Complete overhaul with HD dungeon artwork, an 11-row dungeon catalog, hero panel with boss rail, class-matched and filterable loot cards with drop-chance rings, favorites ("My List"), and an integrated quests view.
- **Character Sheet (`Sanctuary`, `Grimoire`, `Talents`):** New top **Fio** navigation bar with animated blue-flame Azaath emblem and active-tab flame; enhanced hover halos on Sanctuary equipment orbs; 4x resolution alchemy diagram and crisper typography/page arrows in Grimoire; refined Crucible talent card focused on readability.
- **Minimap:** Rebuilt as a faithful Blizzard-style round minimap (top header bar with tracking menu, zone, clock, calendar, metallic ring with rotating north arrow, day/night button, and mail indicator) plus an optional square mode with bronze frame and `+`/`-` zoom buttons.

#### Improvements & Fixes
- **Action Camera:** Replaced `CombatCamera` and `CameraMoves` with critically-damped springs in `CameraDirector` (smooth shoulder, pitch, head damping, asymmetric hit-stop zoom, and distance attenuation); updated default mouse-look clicks (`BUTTON1` target mouseover, `BUTTON2` start attack), added configurable target menu key (`'`), soft-target enemy/interact range sliders, and Mouse Look `/ping` support.
- **Action Bars & Combat Safety:** Helpful spells/buffs on Azaath bars now smartly target `player` or friendly `target` without leaking onto soft targets; fixed Blizzard hotkey boxes overlapping the XP bar.
- **Quest Tracker & World Map:** Added clickable secure quest item buttons with cooldown and range indicators in the Quest Tracker; added `+`/`-` zoom controls, persistent user zoom memory, and Scarlet Monastery wing / Forever dungeon coordinate resolution on the World Map.
- **Nameplates & Loot Beam:** Improved pt-BR quest objective classification (kill vs. loot matching against the quest log), customizable target rising embers, separate visibility toggles for own pet, ally pets, and companions/critters, and enhanced multi-effect pooling/live config updates in Loot Beam.
- **Inventory:** Added Unified Bags mode, native "Sort All Bags" button, and safer secure clicking for targeted items/spells (armor kits, enchants, feed pet).
- **Skins & Cleanup:** Removed legacy **Azaath Reforged** (`azaath` / `AzaathHUD`) and **Losyx** (`bdo` action bars) skins (old profiles migrate automatically to `modern` / `az`), keeping **Modern**, **Black Desert (BDO)**, and **Blizzard**. Removed unused `TryhardRoutes` and legacy textures/audio; updated QuestDB, ItemDrops, Dungeons, and Map data; fixed `HealthBar_OnValueChanged` secret-value taint in `Compat.lua`.

---

### Português (ptBR)

#### Novidades
- **Tutorial Ilustrado (`/azaath tutorial`):** Novo passeio guiado em 18 capítulos cobrindo a Ficha do Personagem (Santuário, Grimório, Talentos, Ofícios, Relicário, Masmorras), barras de ação, placas de nome, quadros de vida, mochila, mundo/combate, módulos, atalhos e conclusão. Abre automaticamente na primeira vez por personagem (nunca em combate), usa prints reais com marcadores numerados, aplica prévias ao vivo para barras/placas/quadros/mochila, traz seletor de tecla do mouse look (`AZAATH_MOUSELOOK`) e interruptor da Câmera Action, e marca alterações que exigem recarga com o botão **Aplicar e recarregar**.
- **Ficha de Personagem em Modo Janela Dedicada ("Mobile"):** Novo modo compacto (`950x620`) para a Ficha do Personagem (`C`), mantendo o visual autêntico do Azaath em todas as abas principais e extras, com alternância rápida entre tela cheia e janela.
- **Edição Inteligente das Barras de Ação (`/azaath edit`):** As barras 1–4 (`AzaathUIBar1`–`4`) agora podem ser arrastadas e redimensionadas livremente no Modo de Edição, com painel flutuante para quantidade de barras (1–4) e orientação (horizontal/vertical), além de tamanho de botão, botões por linha/coluna (`cols`) e escala no Inspetor. A barra 4 usa os slots 73–84 e a faixa de vidro do layout `split` se adapta automaticamente à vertical.
- **Réplica Modular da Barra e Quadro Blizzard:**
  - **Barras Blizzard:** Agora podem ser desacopladas (`blizzAttached = false`) em módulos independentes e arrastáveis (Barra Principal, Barras 2–4, Micromenu, Bolsas + Chaveiro), preservando recargas, alcance, procs e assistente de rotação do Azaath.
  - **Quadro do Jogador Blizzard (`BlizzPlayerFrame`):** Réplica própria feita pelo Azaath com arte esculpida do Punho de Prata para Paladinos (`paladin`, `auto` ou `none`) e fallback para os atlas padrão da Blizzard.
- **Quadro do Ajudante (`PetFrame`):** Novo quadro de pet editável que acompanha a skin selecionada (`modern` ou `bdo`), com ícone de felicidade do pet e tooltip com modificador de dano.
- **Contador de Munições (`AmmoFrame`):** Novo contador compacto e editável (Losango + Pílula) para flechas, balas ou armas de arremesso equipadas/nas bolsas, com alerta configurável de munição baixa.
- **Pontos de Combo:** Adicionados pontos de combo (Ladino/Druida) nos quadros de unidade Modern, na HUD BDO (lâminas animadas) e nas placas de nome dos inimigos.

#### Reformulações Visuais e de Interface
- **Códice de Opções (`/azaath`) e Assistente (`/azaath setup`):** Opções reorganizadas em 5 macro-domínios (*Painel & Tema*, *Combate & HUD*, *Câmera & Ação*, *Mundo & Exploração*, *Mochila, Loot & Chat*) com 14 módulos sem redundâncias, grade de 1 clique AzaathUI x Blizzard, banners de destaque, captura direta de atalhos e gavetas recolhíveis de medidas e posição. Assistente ampliado para 8 sessões com perfis em grade 2x2, catálogo de 22 módulos, restauração ao pular sessão e resumo interativo.
- **Aba Relicário / Espólio (`SheetDrops`):** Reformulação completa em 1920x1080 com filtros por origem, nível e raridade, árvore de categorias, grade 3x4 de cartas, `ItemCard` ao vivo integrado com "Onde Obter" e anéis de chance de drop, alternância do Provador 3D e auto-aprendizado ao saquear (`LOOT_OPENED`) e visitar vendedores (`MERCHANT_SHOW`).
- **Aba Masmorras (`SheetDungeons`):** Novo visual com arte em HD das masmorras, catálogo de 11 locais, painel de herói com trilha de chefes, cartões de espólio filtráveis por classe e raridade com anéis de chance, favoritos ("Minha lista") e aba integrada de missões.
- **Ficha do Personagem (`Sanctuary`, `Grimoire`, `Talents`):** Novo menu superior **Fio** com emblema Azaath em chamas azuis animado e chama na aba ativa; halos de foco aprimorados nos orbes do Santuário; diagrama alquímico em 4x de resolução e setas/títulos mais legíveis no Grimório; card do Crisol de Talentos refinado para priorizar leitura.
- **Minimapa:** Reconstruído como réplica fiel do minimapa redondo da Blizzard (barra superior com lupa de rastreamento, zona, relógio, calendário, anel metálico com seta norte giratória, botão dia/noite e correio), com modo quadrado opcional com moldura de bronze e botões `+`/`-` de zoom.

#### Melhorias e Correções
- **Câmera Action:** Substituídos `CombatCamera` e `CameraMoves` por molas criticamente amortecidas no `CameraDirector` (ombro, inclinação, amortecimento de cabeça, zoom assimétrico de hit-stop e atenuação por distância); novos cliques padrão no Mouse Look (`BUTTON1` seleciona sob a mira, `BUTTON2` inicia ataque), tecla configurável para menu do alvo (`'`), sliders de alcance SoftTarget e suporte a `/ping` no Mouse Look.
- **Barras de Ação e Segurança em Combate:** Magias benéficas/buffs nas barras Azaath agora escolhem inteligentemente `player` ou `target` amigo sem vazar para alvos suaves; corrigidas as caixinhas de tecla da skin Blizzard que sobrepunham a barra de XP.
- **Rastreador de Missões e Mapa-Múndi:** Botões clicáveis seguros para itens de missão (`QuestSpecialItem`) com recarga e alcance no rastreador; botões discretos de zoom (`+`/`-`), memória do último zoom escolhido pelo usuário e resolução das alas do Monastério Escarlate / masmorras do Forever no Mapa-Múndi.
- **Placas de Nome e Facho de Saque:** Classificação aprimorada de objetivos em pt-BR (matar vs. saquear conferindo com o diário), centelhas de alvo editáveis, filtros separados para próprio pet, pets aliados e mascotes/criaturas, e atualizações ao vivo e pool de efeitos no Facho de Saque.
- **Mochila:** Novo modo Unificado (todas as bolsas juntas), botão nativo "Organizar tudo" (`SortBags`) e clique seguro aprimorado para itens/feitiços que miram itens (kits de armadura, encantamentos, alimentar ajudante).
- **Skins e Limpeza:** Removidas as antigas skins **Azaath Reforged** (`azaath` / `AzaathHUD`) e **Losyx** (barras `bdo`), migrando perfis antigos automaticamente para `modern` / `az` e mantendo **Modern**, **Black Desert (BDO)** e **Blizzard**. Removidos `TryhardRoutes` e texturas/áudios sem uso; bases `QuestDB`, `ItemDrops`, `Dungeons` e mapa atualizadas; corrigida contaminação de valores secretos em `HealthBar_OnValueChanged` no `Compat.lua`.

## 0.1.3

- Releases are now packaged and uploaded to CurseForge automatically from GitHub.
- Assorted fixes and improvements across the HUD, map, action camera and options.

## 0.1.2

### New

- **"Blizzard" skin:** keeps the game's default player and target frames. The Azaath target auras and target cast bar are turned off, since the default target frame has its own. Player buffs, player cast bar and XP bar stay Azaath.
- **"Blizzard" bar layout:** keeps the game's default action bars, with their micro menu and bags. The Azaath bars, stance/pet bars and micro menu are not built.
- **"Blizzard" nameplate style:** keeps the game's default nameplates. AzaathUI stops changing nameplate sizes and restores the world name settings.

All three are available in the options panel and the setup wizard, and apply after a reload.

- **Undiscovered flight points:** AzaathUI now remembers, per character, the flight points you already know (updated every time you talk to a flight master). Missing ones show on the world map with a bigger amber ring drawn above quest pins, and on the flight master map with an amber pulsing ring, their name and a "not yet discovered" tooltip.

### Known limitations

- The rotation assistant only lights up Azaath bars, so it does nothing with the "Blizzard" bar layout.
- With the "Blizzard" bar layout, the game's XP bar shows alongside the Azaath one.
- With the "Blizzard" nameplate style, features drawn on Azaath nameplates are not shown: quest and service markers above NPCs and enemies, the loot beam on corpses and the cast ring over world objects. Map pins and the 3D waypoint are not affected.

## 0.1.1

### New

- **Rotation assistant (Warrior):** lights up the next ability on your bars, with sounds, shouts and cast effects. Toggle it in the options panel.
- **Camera director:** the camera adapts to the situation (combat, boss, mount...) and remembers the zoom distance used in each one. The shoulder offset follows the zoom, abilities get their own camera moves (charge, whirlwind, heavy strike, shout) and the camera shakes when you take damage.
- **Reforged bars (Option 4):** the concept-art action bars are now a bar choice for any skin, not only Azaath Reforged. Each strip moves on its own, and the stance tabs sit on top of the left strip.
- **Azaath Reforged HUD:** the center frame (health, resource and XP) is now a standalone piece with a new glow.

### Map and quests

- Undiscovered flight points are bigger, with an amber ring, and their tooltip says "Ainda não coletado" (not yet discovered).
- New "Pins de quest" filter to show the game's original quest pins instead of ours.
- The map quest panel has four buttons and a resize handle; its size is saved.
- The focused quest's area disappears once the quest is turned in or abandoned.
- The quest tracker uses the map's green pin for quests ready to turn in.
- Zone level ranges are worked out from the quests in each zone.

### Fixes

- **Flight master:** the Blizzard window no longer closes the flight session on the server, which could disconnect you when taking a flight. The chosen destination is now always the right one.
- **NPC nameplates:** fewer false vendors and services (only the first subtitle line counts, and words must match at the start). Map quest pins now show above the NPC.
- **Target on nameplates:** the aura around the bar, which blurred the end of the health bar, was replaced with rising embers.
- **Square minimap:** buttons around the minimap follow the straight edge.
- **Action Camera:** turning it off now resets every camera setting to the game's factory defaults.

### Cleanup

- Removed the old quest guide code, unused filters from the Drops tab and dead functions in the chat, the radial menu and the options panel.
- Removed textures that were no longer used, making the package smaller.

## 0.1.0 (first public release)

First release of AzaathUI for WoW Forever.

- **HUD:** top compass, unit frames and centered action bars. Azaath, Black Desert (Zerker), Modern and Classic skins.
- **Nameplates:** enemy bars with quest, target and mouseover markers, rare and elite frames, and a loot beam on corpses.
- **Combat:** floating combat text, spiral cast bar, auras and action camera (FreeLook).
- **Custom world map** in the Expedition frame: quests, dungeon entrances, Rare Scanner and the magic path, whose routes live in the `AzaathUI_Nav_EK` and `AzaathUI_Nav_Kalimdor` addons.
- **Character sheet:** stats, talents (Crucible), reputation, skills, Sanctuary with the Dungeons tab, and Grimoire.
- **Bag:** Azaath skin, Equipped panel (astrolabe), item lock and item card with auction price.
- **Professions:** Artisan's Table.
- **Eye of Azaath:** radial menu, Loremaster panel and setup wizard.
- **Per-character database.**
