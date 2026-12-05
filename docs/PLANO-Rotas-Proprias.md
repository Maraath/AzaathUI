# Plano: gerar as nossas próprias rotas (sem depender do Polestar)

> **Status:** parado de propósito em 2026-12-05. O pack atual está completo, validado e dentro do
> addon — nada quebra enquanto isso fica para depois. Este documento é o passo a passo para quando
> decidirmos retomar.
>
> **Objetivo:** parar de depender do Polestar **só para os dados** de navegação. O motor de busca
> (`Modules/Nav/Routing/`) já é nosso, está no repo (GPL, créditos no topo dos arquivos) e não
> precisa ser trocado.

---

## 0. O que já está pronto (não refazer)

| Item | Onde | Observação |
|---|---|---|
| Motor de rotas (HPA* + suavização) | `Modules/Nav/Routing/PathGrid.lua`, `Path.lua`, `PathJobs.lua`, `Costs.lua` | Lê formato 1 e 5; pode ficar como está |
| Formato dos dados, documentado campo a campo | cabeçalho de `Modules/Nav/Nav/Nav0.lua` e `Nav2991.lua` | É a especificação; seguir à risca |
| Carregamento e diagnóstico | `Modules/Nav/API.lua`, `Nav/Nav.xml`, `EnsurePart`/`partDiag` | `counts` conferido no load; mapa ruim é descartado |
| Proteção contra dado quebrado | `PathGrid.unpackField` (pcall + `Drop`) | Erro de bloco não vira enxurrada; seta aponta reto |
| Validador | `tools/Validar-Nav.js` | Descomprime todo bloco e confere `counts`; roda em push/PR e barra o release |
| Refazer o mapa 2991 a partir de um Polestar instalado | `tools/Atualizar-Nav2991.js` | `--check` diz se o pack instalado mudou; idempotente |
| Pipeline de release | `.github/workflows/release.yml`, `validar.yml` | Zip não sai com bloco que não abra |
| Leitor CASC do cliente | `tools/map-extract/casc.js` | `openCasc("C:/Program Files (x86)/World of Warcraft", "wowf")` |
| ADT/MCNK/MCVT, área e colocações de WMO | `tools/map-extract/extract.js`, `interiors.js` | MCVT já é lido (inclusive chunk invertido "TVCM"); MODF/MOHD/MOGI também |
| Tabelas DB2 (WDC5) | `tools/map-extract/db2.js` | AreaTable, WMOAreaTable etc. |
| Escritor byte-safe + validação | `Atualizar-Nav2991.js` + `Validar-Nav.js` | Modelo para o gerador novo |

**Dependência que resta:** os arquivos de dados (`Nav*.lua` e as partes). Hoje eles vêm do pack do
Polestar; o plano abaixo gera os nossos.

---

## 1. Como o dado é hoje (resumo para quem for implementar)

- Um **mapa** = um continente (0 Reinos do Leste, 1 Kalimdor, 2991 Zephras). Cada mapa tem
  `cx0`, `cy0`, `nx`, `ny` (canto e tamanho em ADTs), `cells = 128` células por ADT, `swim`,
  `zstep = 2` e `format`.
- Um **cluster** = um ADT (533,33 jardas) cortado em 128×128 células (~4,17 jardas cada).
- Campos por cluster: `grid` (andável/água/bloqueado + flags de passo), `height` (alturas contra o
  vizinho), `floor` (andares acima/abaixo + ligações), `class` (classe do chão e hub de facção),
  `zone` (uiMapID por bloco 16×16), `area` (WMOAreaTable por nó), `arc` (saltos de mão única),
  `graph` (entradas do cluster com arestas, custo por perfil e jardas).
- **Formato 1** não tem `class` e usa aresta de 7 símbolos: é o mínimo viável e o motor aceita.
- Coordenadas: `UnitPosition` (x norte, y oeste). `TILE = 1600/3` jardas. Nó = célula base ou
  `cells*cells + andar`.
- `counts` promete quantos clusters cada campo tem; o load descarta o mapa se não bater.
- Mapa com `part` (EK/Kalimdor) mora em addon separado carregado sob demanda; os blocos vão em
  strings Lua **cruas** (`blocks = "zlib"`) — binário, nunca salvar como texto.

---

## 2. Fases

### Fase A — Terreno (2–4 semanas part-time; ~2–3 dias para um v1 de um continente)

1. Abrir o WDT do continente (EK `775971`, Kalimdor `782779`; conferir em `extract.js`), achar o
   `MAID` e listar os ADT roots (índice `row*64 + col`).
2. Para cada ADT: ler `MCNK`s; de `MCVT` tirar a grade 9×9 (ou 8×8) por chunk, com atenção ao
   chunk invertido `TVCM`; `MCNK + 0x34` = AreaTable do bloco; flags de buraco/água.
3. Amostrar 128×128 alturas por cluster (bilinear/por triângulo) no frame x norte/y oeste.
4. Andabilidade: declive entre células > ~45° = bloqueado; marcar água (MCLQ/MCSE quando existir,
   senão heurística de nível do mar); buracos = bloqueado.
5. Emitir `grid` (run-length) + `height` (diferenças) no formato 1, com writer byte-safe (modelo:
   `Atualizar-Nav2991.js`).
6. Rodar `node tools/Validar-Nav.js` e comparar com o pack atual célula a célula (ver §3).

**Aceite:** ≥90% de células iguais ao pack atual na primeira passada; sem crash no load.

### Fase B — Grafo (2–3 semanas; ~1–2 dias para o v1)

1. Para cada fronteira de cluster, achar as células andáveis dos dois lados → entradas.
2. Agrupar células adjacentes em **uma** entrada por trecho (senão o dado incha).
3. Custo de cada aresta: jardas + multiplicador (declive/água/perfil); `yards` = caminhada real.
4. Emitir `graph` (formato 1: 7 símbolos por aresta) + `counts`.
5. Teste offline de rotas (A* em Node sobre as duas grades): comparar caminho e comprimento com o
   pack atual nos mesmos pares de pontos.

**Aceite:** ≥97% de células iguais e rotas equivalentes nos 20 trajetos de referência.

### Fase C — Interiores e obstáculos (4–8 semanas; a parte difícil)

1. WMO: colocações (`MODF`), raiz (`MOHD`/`MOGI`), geometria (`MOVT`/`MOVI`/`MOPY`) e portais
   (`MOPR`); rasterizar pisos andáveis por grupo interno; reaproveitar a matemática de mundo do
   `interiors.js` (posição + giro + escala).
2. Ligar andares (`floor`): superfícies sobrepostas na mesma célula, degraus/rampas por proximidade
   de altura, ligações entre clusters; `arc` para saltos/queda.
3. M2 (árvores, cercas): caixa de colisão como obstáculo.
4. Classes/facção (hubs hostis) e `areaName` (`WMOAreaTable`).

**Aceite:** entrar e sair das cavernas/cidades principais; rotas dentro de Altaforja/Cidade Baixa.

### Fase D — Fechamento (3–5 semanas)

1. Gerar EK e Kalimdor inteiros; medir tempo de geração e tamanho (hoje: ~30 MB nos dois).
2. Zonas (`zone`), áreas, chokepoints, hubs; ajuste de custos.
3. Spot checks em jogo (10–20 pontos por continente, ver §3).
4. Trocar mapa por mapa, com o validador e o release no caminho.

---

## 3. Como validar (sem passear o mapa)

1. **Oráculo célula a célula:** comparar a grade gerada com o pack atual (andável, altura, água).
2. **Oráculo de rotas:** A* em Node nas duas grades, mesmos pontos (capitais, masmorras, passagens).
3. **Spot check em jogo:** 10–20 pontos por continente, 1–2 min cada — entrada de cidade, lago,
   passagem de montanha, boca de caverna, orla. Nunca "andar o mapa todo".
4. **Relato do usuário:** se um canto estiver errado, o addon aponta reto (não quebra); corrige-se o
   cluster. Opcional: modo de teste que mede o desvio do jogador durante o jogo normal.

---

## 4. Zephras (continente 2991) — bloqueio conhecido

- É **continente próprio** (`AreaTable 16593`, "Zephras Isle", `ContinentID 2991`), com WDT/ADT
  próprios — não está no `azeroth.wdt`. O cliente do dono do projeto (sem pacote premium) não tem
  esses arquivos; o pack de Zephras que shipamos veio do Polestar.
- O pack atual está **completo e recuperado** (`floor` inclusive). Nada a fazer nele agora.
- Para gerar o nosso no futuro, precisa dos **arquivos do mapa** (não da conta): pedir ao admin do
  servidor, ou um jogador premium roda um dumper que só lê os arquivos do cliente e devolve um
  `.bin`. Validar por oráculo (o pack atual) e, se possível, um spot check de quem tem acesso.
- Enquanto isso: Zephras fica com o pack atual; o pipeline novo cobre EK/Kalimdor.

---

## 5. Armadilhas já conhecidas (lição de casa paga)

1. **Binário não é texto:** os blocos são bytes zlib crus. `.gitattributes` marca `-text`; nunca
   abrir/salvar como UTF-8 (foi assim que o `floor` se perdeu). O validador acusa U+FFFD.
2. **`counts` tem que bater** com o número de clusters por campo, senão o mapa é descartado.
3. **Bloco que não descomprime** derruba o mapa (por design) — valide antes de publicar.
4. **Deriva de build:** o pack atual foi gerado do build `1.60.1.70532`; o cliente hoje está no
   `1.60.1.71309`. Vale criar um teste de "impressão digital do terreno" (amostrar MCVT do cliente
   e comparar com `height`) para detectar pack velho sem depender do Polestar.
5. **Custo de dado:** entrada por célula de fronteira incha o arquivo; agrupe em trechos.
6. **Memória/limites do motor:** cluster com 131.072+ nós aborta; andares contam nós.

---

## 6. Comandos úteis

```
node tools/Validar-Nav.js                      # dados de rota: blocos + counts + corrupção
node tools/Atualizar-Nav2991.js --check        # o pack instalado ainda é o que está no addon?
node tools/Atualizar-Nav2991.js                # refaz 2991 a partir do Polestar instalado
powershell -NoProfile -ExecutionPolicy Bypass -File tools\Sync-Jogo.ps1
```

Extração existente (referência para o gerador): `tools/map-extract/casc.js` (CASC),
`extract.js` (ADT/área), `interiors.js` (WMO), `db2.js` (tabelas).

---

## 7. Ordem recomendada e portões

1. Fase A em **Kalimdor** (mapa mais simples) → oráculo célula a célula.
2. Fase B em Kalimdor → oráculo de rotas. **Portão:** ≥97% e rotas ok; senão ajustar antes de seguir.
3. EK (repetir A+B).
4. Fase C (WMO/andares) por último — é onde o tempo está.
5. Fase D e troca dos mapas, um por vez.

Cada fase termina com `Validar-Nav.js` verde e o pack atual **intacto** (nada é substituído antes de
vencer a comparação).

---

## 8. Custos (estimativa de 2026-12-05)

- **Tempo:** v1 usável (A+B em um continente) em **dias**; "100% pronto" (A–D, com interiores) em
  ~3–5 meses part-time ou ~7–10 semanas full-time.
- **Tokens:** ~3–8M tokens de sessão no total, na ordem de **US$ 5–25** de API equivalente
  (DeepSeek, com cache). O trabalho pesado (gerar os mapas) é CPU local, não token.
- **Portões:** dá para parar em qualquer fase; A+B já entrega caminho de chão no continente.

---

## 9. Próximo passo concreto (quando retomar)

**Dia 1:** criar `tools/nav-extract/adt.js` (ou um job novo em `tools/map-extract/`) que:

1. abre o WDT do Kalimdor, percorre os ADTs, lê `MCNK`/`MCVT`;
2. amostra 128×128 alturas por cluster e calcula declive;
3. escreve `grid`+`height` no formato 1 num arquivo de **staging** (não no addon);
4. roda o validador e imprime o `%` de células iguais ao pack atual.

Saída esperada no fim do dia: número de acerto na mão e o caminho de chão funcionando no jogo.
