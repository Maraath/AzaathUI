# AzaathUI

**[🇺🇸 English](#-english)** | **[🇧🇷 Português abaixo](#-português)**

---

## 🇺🇸 English

### Turn WoW Forever into a modern action RPG

**AzaathUI** replaces the entire game interface with a handcrafted **action-RPG experience**, built specifically for **WoW Forever** (WotLK content on the modern engine). Your HUD stays centered around combat, nameplates give instant tactical clarity, and every window — from the Character Sheet to the Grimoire, Talents, Professions, Reliquary, Dungeons, and Bags — features bespoke art designed for the addon.

Want to keep certain parts classic? With the **Module Hub (22 independent modules)** you can switch any module between AzaathUI and Blizzard default in 1 click.

![Character Sheet - Sanctuary](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/sanctuary.png)

---

### ✨ Highlights

#### ⚔️ Combat HUD, Unit Frames & Nameplates
- **3 Player Frame Skins:** **Azaath (Modern)** centered at the bottom, **Zerker (Black Desert)** at the top-left with a level diamond and liquid health bar, and **Blizzard Replica** featuring custom sculpted **Silver Hand** Paladin portrait art (or classic gryphon/atlas).
- **Complete, Editable Frames:** Target, Party, **Pet Frame** (with happiness indicator), compact **Ammo Counter** (with low-ammo alert), and **Combo Points** (Rogue/Druid).
- **Smart Nameplates + Visual Designer (`/azplates`):** Choose between **Azaath (Ink-Brush)**, **Modern**, **Zerker**, **Minimalist (BDO)**, or **Blizzard**, or customize everything live in the Visual Designer: cast bars, execute range, auras, threat colors, rising target embers, **quest objective** markers, and elite/rare wings.
- **Casting & Combat:** Spiral or horizontal cast bar with spell-school effects, world interaction ring on gatherable/quest objects, stylized **Floating Combat Text** (`/damage`), and rarity-colored **Loot Beam** above corpses with loot.

![Unit Frames and Nameplates](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/frames_and_plates.png)

---

#### 🎯 Action Bars & Smart Edit Mode (`/azaath edit`)
- **3 Bar Layouts:** **Minimalist** (centered around health), **NextGen** (octagons with a glass strip), and **Blizzard Replica** (attachable as one piece or detached into independent Main Bar, Bars 2–4, Micro Menu, and Bags modules).
- **Free Layout Editing:** Drag and resize bars **1–4** independently on screen, switch between **horizontal and vertical** orientations, and customize button size, columns, and scale in the Inspector.
- **Rotation Assistant (`/azrot`):** Highlights the next recommended ability on your bars with audio/visual cues (currently for Warrior).

![Action Bar Styles](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/bars_styles.png)

---

#### 📜 Character Sheet (`C`) — Fullscreen or Compact Windowed Mode
Switch anytime between the immersive fullscreen Sanctuary and a **compact Windowed Mode**.
- **Sanctuary:** 3D character on a runic pedestal, glowing equipment orbs, **Alchemy Constellation** stat pentagon, and combat telemetry.
- **Grimoire (`P` / `C`):** Animated spellbook with page-turn audio, spell progression trees, and an integrated Rune Table.
- **Talent Crucible:** All 3 talent trees together around the Primordial Core of Azaath.
- **Artisan's Table (Professions `K`):** Recipe cards, quick filters (*Ready to craft*, *Skill-ups*, *Missing 1 mat*, *Favorites*), and a crafting altar linked to your bag.
- **Reliquary (Drops):** Searchable 16,000+ item catalog with origin/level/rarity filters, embedded `ItemCard` ("Where to Obtain"), drop-chance rings, **3D Dressing Room**, and automatic learning from loot & vendors.
- **Dungeons:** HD dungeon catalog with boss rail, class/upgrade-filtered loot cards, favorites (*My List*), and integrated quests.
- **More Tabs:** Reputation, Skills, Gladiator (PvP), Treasure (Currencies), and **Loot Chronicles (`/saques`)**.

![Spellbook Grimoire](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/grimoire.png)

![Talent Crucible](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/talents.png)

![Artisan's Table - Professions](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/professions.png)

![Reliquary - Loot Catalog](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/reliquary.png)

![Dungeons Catalog](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/dungeons.png)

---

#### 🎒 Unified Bags (`B`), Item Cards & Auction House
- **2 Bag Skins:** **Classic** or **Azaath** (runic frame), with **Categories**, **Bags**, and **Unified Grid** views plus a native **Sort All Bags** button.
- **3 Open Modes:** Zoomed **3D World Character** camera, side **Equipped Astrolabe** panel, or bags only.
- **Item Lock & Item Card:** Lock gear against accidental selling/deleting and replace default tooltips with a detailed **Item Card** including scanned auction prices (`/leilao`).
- **Loot Celebrations & Journal (`/saques`):** Special celebration popups for epics, legendaries, rare kills, and fishing milestones.

![Unified Bags and 3D Character Camera](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/inventory.png)

---

#### 🗺️ World Map, Action Camera & Eye of Azaath
- **Custom Expedition World Map (`M`) & Compass:** Built from scratch without external map addons, featuring quest areas, dungeon entrances, discovered & undiscovered flight points, **Rare Scanner (`/azrare`)**, and a walkable **Magic Path** (`AzaathUI_Nav_EK` and `AzaathUI_Nav_Kalimdor`).
- **Minimap & Quest Tracker:** Faithful Blizzard-style round minimap or bronze-framed square minimap, plus a Quest Tracker with clickable secure quest item buttons.
- **Quest Guide (`/lore`):** Interactive **Loremaster** quest routes and dungeon suggestions.
- **Action Camera & Immersion:** Critically-damped spring `CameraDirector` (dynamic shoulder offset, combat/boss/mount zoom memory, hit-stop), **Mouse Look**, **Click Casting**, consumables **Radial Menu**, and **Cinematic NPC Dialogs** with focus camera and quick hotkeys (`1–9`, `F`).
- **Eye of Azaath (`/olho`):** 3D Studio to customize world highlights on herbs, ores, chests, and quest objects plus minimap gathering icons.
- **Illustrated Tutorial & Setup Wizard:** Opens automatically once per character with an **18-chapter Illustrated Tutorial (`/azaath tutorial`)** featuring real screenshots and live previews, alongside an **8-session Setup Wizard (`/azaath setup`)** and full **Options Codex (`/azaath`)** in **English (EN-US)** and **Portuguese (PT-BR)**.

---

### 📦 Installation

1. Install via the **CurseForge** app **or** extract the `.zip` into your **WoW Forever** `Interface\AddOns\` folder.
2. It includes 3 folders:
   - `AzaathUI` — main addon *(required)*
   - `AzaathUI_Nav_EK` and `AzaathUI_Nav_Kalimdor` — Magic Path navigation routes *(optional)*
3. Log in and follow the **Illustrated Tutorial** (or reopen anytime with `/azaath tutorial` or `/azaath setup`).

> Settings are saved **per character**.

---

### ⌨️ Key Slash Commands

| Command | Function |
|---|---|
| `/azaath` | Opens the Options Codex |
| `/azaath tutorial` | Opens the 18-chapter Illustrated Tutorial |
| `/azaath setup` | Opens the 8-session Setup Wizard |
| `/azaath edit` | Toggles Visual Edit Mode |
| `/azplates` or `/np` | Opens the Nameplates Visual Designer |
| `/olho` | Opens the Eye of Azaath 3D Studio |
| `/lore` | Opens the Quest Guide (Loremaster) |
| `/azrare` | Rare Scanner |
| `/azrot` | Rotation Assistant options |
| `/damage` | Floating Combat Text options |
| `/leilao` | Auction House scan & prices |
| `/saques` | Opens Loot, Fishing & Roll Chronicles |

---

### ⚠️ Notes

- **Beta** development: found a bug or have feedback? Please report it in the GitHub *Issues* tab.
- Built exclusively for **WoW Forever** (does not work on other game clients).
- Due to game client rules, player and party positions **are not shown inside dungeons**.
- Options Codex and Tutorial support both **English (EN-US)** and **Portuguese (PT-BR)**.

---

### 🙏 Credits & Source Code

Quest, NPC, spawn, area, and dungeon data adapted from **AzerothCore** (GPL-2.0+), **pfQuest** (MIT), **Polestar** (GPL-3.0 / MIT / CC-BY-4.0), **QuestieDB** (GPL-3.0), **ForeverLoremaster**, **Dungeon Master** (GPL), **CMaNGOS classic-db** (GPL-3.0), **TrinityCore Forever** (GPL-2.0), and **OneForAll**. Original code and art licensed under **GNU GPL v3.0**.

Source code: https://github.com/Maraath/AzaathUI

---

### ☕ Support the Project

If you enjoyed the project and would like to support the continued development of **AzaathUI**, please support me on Buy Me a Coffee:

👉 **https://buymeacoffee.com/maraath**

---
---

## 🇧🇷 Português

### Transforme o WoW Forever em um RPG de ação moderno

O **AzaathUI** substitui a interface inteira do jogo por uma experiência completa de **RPG de ação**, feita à mão para o **WoW Forever** (conteúdo WotLK sobre o motor moderno). A HUD fica centralizada para você manter o foco no combate, as placas de nome trazem leitura tática imediata e cada janela — da Ficha do Personagem ao Grimório, Talentos, Ofícios, Relicário, Masmorras e Mochila — tem arte própria desenhada especialmente para o addon.

Prefere manter alguma parte no visual original? Pela **Central de Módulos (22 módulos independentes)** você escolhe em 1 clique o que usa AzaathUI e o que permanece no padrão Blizzard.

![Ficha do Personagem - Santuário](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/sanctuary.png)

---

### ✨ Destaques

#### ⚔️ HUD de Combate, Quadros e Placas de Nome
- **3 Skins de Quadro do Jogador:** **Azaath (Modern)** centralizado na base, **Zerker (Black Desert)** no canto superior esquerdo com losango de nível e barra líquida, e **Blizzard Replica** com arte esculpida exclusiva do **Punho de Prata** para Paladinos (ou clássico).
- **Quadros completos e editáveis:** Alvo, Grupo, **Quadro do Pet** (com indicador de felicidade), **Contador de Munições** (com alerta configurável) e **Pontos de Combo** (Ladino/Druida) integrados.
- **Placas de Nome Inteligentes + Designer Visual (`/azplates`):** Escolha entre **Azaath (Pincel & Tinta)**, **Modern**, **Zerker**, **Minimalista (BDO)** ou **Blizzard**, ou personalize tudo ao vivo no editor: barra de conjuração, faixa de execute, auras, ameaça, centelhas de alvo, marcadores de **objetivo de missão** e asas para raros/elites.
- **Conjuração & Combate:** Espiral ou barra de conjuração com efeitos por escola de magia, anel de interação em objetos do mundo, texto de dano flutuante (`/damage`) e **Facho de Saque** colorido por raridade sobre corpos com loot.

![Quadros de Unidade e Placas de Nome](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/frames_and_plates.png)

---

#### 🎯 Barras de Ação & Modo de Edição Inteligente (`/azaath edit`)
- **3 Layouts de Barra:** **Minimalist** (centralizado ao redor da vida), **NextGen** (octógonos com faixa de vidro) e **Blizzard Replica** (com opção de desacoplar Barra Principal, Barras 2–4, Micromenu e Bolsas em módulos independentes).
- **Edição Livre:** Arraste e redimensione as barras **1 a 4** individualmente na tela, alterne entre **horizontal e vertical** e ajuste tamanho dos botões, colunas e escala pelo Inspetor.
- **Assistente de Rotação (`/azrot`):** Destaca a próxima habilidade na barra com efeitos visuais e sonoros (disponível para Guerreiro).

![Estilos das Barras de Ação](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/bars_styles.png)

---

#### 📜 Ficha do Personagem (`C`) — Tela Cheia ou Modo Janela
Alterne a qualquer momento entre o modo imersivo em tela cheia e o **Modo Janela compacto**.
- **Santuário:** Modelo 3D sobre pedestal rúnico, orbes de equipamento iluminados, **Constelação Alquímica** de atributos e telemetria de combate.
- **Grimório (`P` / `C`):** Livro de feitiços animado com som de virar páginas, árvore de magias e Mesa de Runas para montar suas barras.
- **Crisol de Talentos:** Todas as 3 árvores reunidas ao redor do Núcleo Primordial de Azaath.
- **Mesa do Artesão (Ofícios `K`):** Cartas de receitas, filtros rápidos (*Prontas para criar*, *Sobem perícia*, *Falta pouco*, *Favoritas*) e altar de criação integrado à mochila.
- **Relicário (Drops):** Catálogo pesquisável com +16.000 itens, filtros por origem/nível/raridade, `ItemCard` com "Onde Obter", anéis de chance de drop, **Provador 3D** e auto-aprendizado ao saquear e visitar vendedores.
- **Masmorras:** Catálogo com arte em HD, trilha de chefes, espólio filtrável por classe e melhorias, favoritos (*Minha lista*) e missões integradas.
- **Extras:** Reputação, Perícias, Gladiador (PvP), Tesouro (Moedas) e **Crônicas de Saque (`/saques`)**.

![Grimório de Magias](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/grimoire.png)

![Crisol de Talentos](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/talents.png)

![Mesa do Artesão - Ofícios](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/professions.png)

![Relicário - Espólio](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/reliquary.png)

![Catálogo de Masmorras](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/dungeons.png)

---

#### 🎒 Mochila Unificada (`B`), Cartas de Item & Leilão
- **2 Visuais de Mochila:** **Classic** ou **Azaath** (moldura rúnica), com modos **Categorias**, **Bolsas** ou **Grade Unificada** e botão nativo **Organizar tudo**.
- **Modos de Abertura:** Câmera aproximada no **personagem 3D no mundo**, painel **Equipado com astrolábio** ao lado da bolsa ou somente bolsas.
- **Trava de Itens & Card de Item:** Proteja equipamentos contra venda/descarte acidental e substitua a tooltip padrão pelo **Card de Item** com preço de leilão integrado (`/leilao`).
- **Celebrações & Diário de Saques (`/saques`):** Popups especiais para itens épicos, lendários, saques raros e pesca.

![Mochila Unificada e Personagem 3D](https://raw.githubusercontent.com/Maraath/AzaathUI/main/docs/images/inventory.png)

---

#### 🗺️ Mundo, Mapa-Múndi Próprio, Câmera Action & Olho de Azaath
- **Mapa-Múndi Expedição (`M`) & Bússola:** Mapa desenhado do zero sem depender de addons de mapa externos, com áreas de missão, entradas de masmorras, pontos de voo (descobertos e não descobertos), **Rare Scanner (`/azrare`)** e **Caminho Mágico** caminhável até o objetivo (`AzaathUI_Nav_EK` e `AzaathUI_Nav_Kalimdor`).
- **Minimapa & Rastreador:** Minimapa redondo (réplica Blizzard) ou quadrado com moldura de bronze, além de rastreador de missões com botões seguros clicáveis para itens de missão.
- **Guia de Missões (`/lore`):** Painel **Loremaster** interativo com rotas e sugestões de masmorras.
- **Câmera Action & Imersão:** `CameraDirector` com física de molas (ombro dinâmico, zoom em combate/chefe/montaria e hit-stop), **Mouse Look**, **Click Casting**, **Menu Radial** de consumíveis e **Diálogos Cinematográficos** com câmera de foco no NPC e atalhos (`1–9`, `F`).
- **Olho de Azaath (`/olho`):** Estúdio 3D para personalizar o brilho em ervas, minérios, baús e objetos de missão no mundo e seus ícones no minimapa.
- **Tutorial Ilustrado & Assistente:** Na primeira entrada, um **Tutorial em 18 capítulos (`/azaath tutorial`)** com prints reais e prévia ao vivo apresenta tudo passo a passo; use também o **Assistente de 8 sessões (`/azaath setup`)** e o **Códice de Opções (`/azaath`)** em **Português (PT-BR)** ou **Inglês (EN-US)**.

---

### 📦 Instalação

1. Instale pelo app do **CurseForge** **ou** extraia o `.zip` dentro da pasta `Interface\AddOns\` do seu cliente **WoW Forever**.
2. O pacote inclui 3 pastas:
   - `AzaathUI` — addon principal *(obrigatório)*
   - `AzaathUI_Nav_EK` e `AzaathUI_Nav_Kalimdor` — rotas do Caminho Mágico *(opcionais)*
3. Entre no jogo e siga o **Tutorial Ilustrado** (ou abra a qualquer momento com `/azaath tutorial` ou `/azaath setup`).

> As configurações são salvas **por personagem**.

---

### ⌨️ Principais Comandos

| Comando | Função |
|---|---|
| `/azaath` | Abre o Códice de Opções |
| `/azaath tutorial` | Abre o Tutorial Ilustrado em 18 capítulos |
| `/azaath setup` | Abre o Assistente de Configuração em 8 sessões |
| `/azaath edit` | Ativa o Modo de Edição visual da interface |
| `/azplates` ou `/np` | Abre o Designer Visual de Placas de Nome |
| `/olho` | Abre o Estúdio 3D do Olho de Azaath |
| `/lore` | Abre o Guia de Missões (Loremaster) |
| `/azrare` | Rare Scanner |
| `/azrot` | Opções do Assistente de Rotação |
| `/damage` | Opções do texto de dano flutuante |
| `/leilao` | Dados e preços da Casa de Leilões |
| `/saques` | Abre as Crônicas de Saque, Pesca e Rolagens |

---

### ⚠️ Observações

- Projeto em desenvolvimento ativo (**beta**): encontrou algum bug ou sugestão? Relate na aba *Issues* do GitHub.
- Feito exclusivamente para **WoW Forever** (não funciona em outros clientes).
- Por limitações do próprio cliente de jogo, a posição do jogador e do grupo **não aparece dentro de masmorras**.
- Suporte completo de idioma para **Português (PT-BR)** e **Inglês (EN-US)** no painel e tutorial.

---

### 🙏 Créditos & Código-Fonte

Dados de missões, NPCs, spawns, áreas e masmorras adaptados de **AzerothCore** (GPL-2.0+), **pfQuest** (MIT), **Polestar** (GPL-3.0 / MIT / CC-BY-4.0), **QuestieDB** (GPL-3.0), **ForeverLoremaster**, **Dungeon Master** (GPL), **CMaNGOS classic-db** (GPL-3.0), **TrinityCore Forever** (GPL-2.0) e **OneForAll**. Código e arte originais sob **GNU GPL v3.0**.

Repositório oficial: https://github.com/Maraath/AzaathUI

---

### ☕ Apoie o Projeto

Se você gostou do projeto e gostaria de apoiar o desenvolvimento contínuo do **AzaathUI**, me apoie no Buy Me a Coffee:

👉 **https://buymeacoffee.com/maraath**
