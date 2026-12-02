# AzaathUI

Interface completa de RPG de ação para **WoW Forever** (conteúdo WotLK sobre o motor moderno, `## Interface: 16001`): bússola superior, quadros de unidade, barras de ação centralizadas, mapa-múndi próprio, ficha de personagem, mochila, Olho de Azaath e mais.

## Instalação

Baixe o pacote completo pela aba **Releases** (ou pelo **CurseForge**) — evite baixar pelo botão *"Code → Download ZIP"*, ou lembre-se de copiar **as três pastas de dentro** para `Interface\AddOns\`:

- `AzaathUI` (addon principal)
- `AzaathUI_Nav_EK` (malha de navegação de Reinos do Leste — necessária para o caminho mágico)
- `AzaathUI_Nav_Kalimdor` (malha de navegação de Kalimdor — necessária para o caminho mágico)

Certifique-se de que os três addons estão marcados como habilitados na tela de AddOns do personagem.

## Estrutura

- `AzaathUI/`: código Lua, mídia e dados do addon
- `AzaathUI_Nav_*`: dados de navegação por continente
- `tools/`: geradores de texturas (`gen.js`), extratores de dados e scripts de empacotamento/sincronização

## Créditos e licenças de terceiros

Partes dos dados vêm destes projetos:

- [AzerothCore](https://www.azerothcore.org/): GPL-2.0-or-later
- [pfQuest](https://github.com/shagu/pfQuest): MIT
- Dungeon Master: GPL
- Polestar, OneForAll, TryhardRoutes: dados de referência

O código e a arte próprios deste repositório são distribuídos sob a **GNU GPL v3.0**, que você encontra em [LICENSE](LICENSE).

World of Warcraft e Blizzard Entertainment são marcas registradas da Blizzard Entertainment, Inc. Este projeto não é afiliado à Blizzard.
