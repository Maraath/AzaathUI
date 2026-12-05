--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config/Locale.lua
    Textos do painel de configuração em Português (ptBR) e Inglês (enUS).

      * Chave = caminho da opção no banco ("compass.width") ou um prefixo:
        page.* (aba: título, subtítulo), sec.* (seção: título, descrição),
        btn.* (botão: título, descrição, texto do botão), note.*, why.*,
        o.<caminho>=<valor> (escolhas: rótulo, explicação), ui.*, pop.*, msg.*
      * Valor = string ou { rótulo, descrição[, ação] }.
      * Idioma: AzaathUIDB.config.lang = "auto" (segue o cliente), "ptBR" ou
        "enUS". Falta de chave cai no outro idioma e, por último, na própria chave.
      * EDITOR_EN traduz os textos do Modo de Edição (escritos em português no
        Config.lua) pelo próprio texto, sem mexer nas definições dos elementos.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = {}
Azaath.ConfigUI = U

local type = type

local ptBR, enUS = {}, {}
U.STR = { ptBR = ptBR, enUS = enUS }

function U.LangCode()
    if Azaath.LangCode then return Azaath.LangCode() end
    local cfg = Azaath.db and Azaath.db.config
    local lang = cfg and cfg.lang
    if lang == "ptBR" or lang == "enUS" then return lang end
    return (GetLocale and GetLocale() == "ptBR") and "ptBR" or "enUS"
end

local function Entry(key)
    local code = U.LangCode()
    local v = U.STR[code][key]
    if v == nil then v = U.STR[code == "ptBR" and "enUS" or "ptBR"][key] end
    return v
end

-- idx: 1 = rótulo, 2 = descrição, 3 = texto do botão
function U.L(key, idx)
    local v = Entry(key)
    if type(v) == "table" then return v[idx or 1] end
    if (idx or 1) == 1 then return v or key end
    return nil
end

function U.Has(key) return Entry(key) ~= nil end

U.EDITOR_EN = {}
function U.Tr(s)
    if s == nil or U.LangCode() ~= "enUS" then return s end
    return U.EDITOR_EN[s] or s
end

--==============================================================================
-- PORTUGUÊS
--==============================================================================
local P = ptBR

-- Interface do painel
P["ui.title"]        = "AzaathUI"
P["ui.subtitle"]     = "Configurações"
P["ui.editMode"]     = "Modo de Edição"
P["ui.editModeTip"]  = { "Modo de Edição", "Fecha este painel e mostra todos os elementos da interface com alças: arraste para mover, puxe o canto para redimensionar, gire a roda do mouse para mudar a escala e clique para ajustes finos." }
P["ui.wizardBtn"]    = "Tutorial"
P["ui.wizardTip"]    = { "Tutorial ilustrado", "Abre o tutorial (/azaath tutorial): um passeio por cada aba da ficha, barras, placas, quadros e mochila, com prints reais e prévia ao vivo." }
P["ui.close"]        = "Fechar"
P["ui.search"]       = "Buscar opção..."
P["ui.noResults"]    = "Nenhuma opção encontrada para \"%s\"."
P["ui.pending"]      = "Há mudanças que só valem depois de recarregar."
P["ui.reloadNow"]    = "Recarregar agora"
P["ui.legendReload"] = "Requer recarregar a interface (/reload)"
P["ui.legendHelp"]   = "Passe o mouse sobre qualquer opção para ver a explicação completa"
P["ui.resetSection"] = "Restaurar seção"
P["ui.resetSectionTip"] = { "Restaurar seção", "Volta todas as opções desta seção para o valor padrão. Pede confirmação antes." }
P["ui.default"]      = "Padrão: %s"
P["ui.rangeTip"]     = "Faixa: %s a %s · passo %s"
P["ui.resetRowTip"]  = "Voltar esta opção ao padrão"
P["ui.searchUnavailable"] = "indisponível agora"
P["ui.on"]           = "Ligado"
P["ui.off"]          = "Desligado"
P["ui.reloadTip"]    = "Só vale depois de recarregar a interface."
P["ui.needs"]        = "Disponível ao ativar: %s"
P["ui.wheelTip"]     = "Arraste o losango, use - e + para um passo ou clique no número para digitar."
P["ui.stubInfo"]     = "As opções ficam em uma janela própria. Atalhos: /azaath e /azaath edit"
P["ui.stubOpen"]     = "Abrir configurações"
P["ui.stubEdit"]     = "Modo de Edição"
P["ui.langShort.ptBR"] = "PT"
P["ui.langShort.enUS"] = "EN"
P["ui.langTip"]      = { "Idioma do addon", "Troca o idioma do AzaathUI na hora. A escolha fica salva; em Geral & Módulos > Idioma dá para voltar a seguir o idioma do jogo." }
P["ui.keyPress"]     = "Pressione uma tecla..."
P["ui.keyNone"]      = "Sem tecla"
P["ui.keyClearTip"]  = "Remover atalho"
P["ui.geoDrawerTitle"] = "Medidas & Posição na Tela"
P["ui.geoDrawerTip"]   = "Expanda para ajustar largura, altura, espaçamento e coordenadas exatas, ou clique em Mover na Tela para arrastar visualmente."
P["ui.geoDrawerOpen"]   = "recolher"
P["ui.geoDrawerClosed"] = "expandir"
P["ui.moveOnScreen"]    = "Mover na Tela"
P["mod.state.azaath"]   = "Ativo: Visual AzaathUI"
P["mod.state.blizz"]    = "Ativo: Padrão Blizzard"

-- Diálogos e mensagens
P["pop.skin"]      = "A skin muda o tema inteiro (barras, quadros, grupo, mochila, placas, menu, mapa e rastreador) e só fica completa depois de recarregar a interface.\nRecarregar agora?"
P["pop.bars"]      = "A disposição das barras muda a forma dos botões e só fica completa depois de recarregar a interface.\nRecarregar agora?"
P["pop.bag"]       = "O visual da mochila só é montado de novo depois de recarregar a interface.\nRecarregar agora?"
P["pop.style"]     = "Essa escolha de aparência só fica completa depois de recarregar a interface.\nRecarregar agora?"
P["pop.reset"]     = "Restaurar TODAS as configurações do AzaathUI deste personagem para o padrão?\nA interface será recarregada."
P["pop.resetElements"] = "Voltar a posição e o tamanho de todos os elementos para o padrão?"
P["pop.section"]   = "Restaurar os padrões da seção \"%s\"?"
P["pop.profileReset"]  = "Voltar o perfil atual para as configurações de fábrica?"
P["pop.profileCopy"]   = "Substituir todas as configurações do perfil atual pelas de \"%s\"?"
P["pop.profileDelete"] = "Apagar permanentemente o perfil \"%s\"?"
P["pop.reloadNow"] = "Recarregar"
P["pop.later"]     = "Depois"
P["pop.yes"]       = "Sim"
P["pop.no"]        = "Não"
P["msg.sectionReset"] = "Seção \"%s\" restaurada."

-- Motivos de indisponibilidade
P["why.bdo"]       = "Só vale com a skin Zerker."
P["why.notBdo"]    = "Na skin Zerker, o tamanho do quadro é ajustado só pela escala."
P["why.xpAuto"]    = "Desligue a largura automática para definir uma largura fixa."
P["why.ring"]      = "Só vale com o estilo Círculo (espiral)."
P["why.bar"]       = "Só vale com o estilo Barra horizontal."
P["why.blizzBars"] = "Só vale com a disposição Blizzard."
P["why.blizzSkin"] = "Só vale com a skin Blizzard."

-- Macro-Domínios (barra superior)
P["domain.core"]   = { "Painel & Tema", "Escala, idioma, módulos ativos, skins e aparência geral." }
P["domain.hud"]    = { "Combate & HUD", "Placas de nome, barras de ação, quadros de unidade, auras, dano e conjuração." }
P["domain.camera"] = { "Câmera & Ação", "Câmera Action, mira, click casting, menu radial e atalhos." }
P["domain.world"]  = { "Mundo & Exploração", "Mapa-múndi, minimapa, bússola, rastreador, Olho de Azaath e NPCs." }
P["domain.social"] = { "Mochila, Loot & Chat", "Mochila, personagem 3D, leilão, saque, celebrações e chat." }

-- Abas (2º nível: módulos por domínio; 3º item = subtítulo curto do cartão)
P["page.general"]      = { "Geral & Módulos", "Edição visual, assistente inicial, escala global, idioma e central de módulos Azaath/Blizzard.", "Escala e módulos Azaath/Blizzard" }
P["page.appearance"]   = { "Visual & Tema", "Skin principal da HUD, ajustes exclusivos do tema ativo, tooltips e Card de Item.", "Skin da HUD, tooltips e Card" }
P["page.profiles"]     = { "Perfis", "Escolha qual perfil usar, crie novos perfis e copie ajustes entre personagens.", "Trocar, criar e copiar perfis" }
P["page.nameplates"]   = { "Placas de Nome", "Designer Visual (/azplates), estilos de placa, barra de conjuração, combos e NPCs.", "Designer /azplates, estilos e aura" }
P["page.actionbars"]   = { "Barras & Micro Menu", "Disposição das barras de ação, postura, pet, atalhos e micro menu de utilidades.", "Barras de ação, pet e micro menu" }
P["page.unitframes"]   = { "Jogador, Alvo & Grupo", "Quadros de vida, buffs/debuffs do jogador, pet, alvo, grupo, XP e munições.", "Quadros, auras, pet, grupo e XP" }
P["page.combat"]       = { "Combate & Conjuração", "Espiral/barra de conjuração, barra do alvo, anel de objetos, dano flutuante e rotação.", "Conjuração, anel, dano e rotação" }
P["page.actioncam"]    = { "Câmera Action & Mira", "Mouse Look, ombro, mira, mira reticular e alvo por mira.", "Ombro, mira e Mouse Look" }
P["page.actioncombat"] = { "Ação, Alvo & Radial", "Click casting, alvo reticular, menu radial de consumíveis e ciclo de aliados.", "Alvo, click cast e radial" }
P["page.ackeys"]       = { "Atalhos da Ação", "Teclas de Mouse Look, menu radial, câmera livre e ciclo de aliados em um só lugar.", "Atalhos de mira, radial e ciclo" }
P["page.map"]          = { "Mapa, Bússola & Missões", "Bússola no topo, minimapa, mapa-múndi, guia de missões (/lore) e rastreador.", "Bússola, mapa, missões e guia" }
P["page.olho"]         = { "Olho de Azaath", "Estúdio 3D (/olho), brilho em objetos do mundo, alcance e filtros de exibição.", "Estúdio 3D e destaque no mundo" }
P["page.npc"]          = { "NPCs & Diálogos", "Conversas cinematográficas com NPCs, câmera de diálogo e janela de mercadores.", "Diálogos imersivos e mercadores" }
P["page.inventory"]    = { "Inventário, Leilão & Chat", "Mochila, personagem 3D, ficha, talentos, grimório, ofícios, leilão e janela de chat.", "Mochila, ficha, leilão e chat" }
P["page.loot"]         = { "Saque & Celebrações", "Janela de saque, notificações, rolagens em grupo, facho de luz e celebrações.", "Saque, rolagens, facho e alertas" }

-- Banners destaque (Hero)
P["hero.general"]   = { "Personalização Visual da Interface", "Arraste e redimensione os quadros direto na tela, abra o assistente de configuração inicial ou restaure as posições de fábrica." }
P["hero.plates"]    = { "Designer Visual de Placas de Nome", "Editor completo com prévia ao vivo: personalize auras, faixa de execute, cores de ameaça, conjuração, perfis e importação/exportação." }
P["hero.lore"]      = { "Guia de Missões & Rotas (/lore)", "Abra o guia interativo de missões, rotas de up e sugestões de masmorras com prévia de recompensas." }
P["hero.olho"]      = { "Estúdio do Olho de Azaath", "Prévia 3D ao vivo para personalizar efeitos visuais, cores por tipo de objeto (ervas, minérios, baús, missões) e ícones no minimapa." }

-- Central de Módulos (AzaathUI vs Blizzard)
P["sec.moduleHub"]  = { "Central de Módulos (AzaathUI / Blizzard)", "Ligue ou desligue cada módulo da AzaathUI em 1 clique. Ao desligar, o quadro original da Blizzard volta após recarregar." }
P["mod.actionbars"]   = { "Barras de Ação", "Barras principais, extras, postura e pet no estilo AzaathUI." }
P["mod.player"]       = { "Quadro do Jogador", "Vida, recurso, nível e retrato do seu personagem." }
P["mod.target"]       = { "Quadro do Alvo", "Vida, recurso, cast e auras do alvo selecionado." }
P["mod.pet"]          = { "Quadro do Pet", "Vida, mana e barra de felicidade do seu pet." }
P["mod.party"]        = { "Quadros de Grupo", "Membros do grupo à esquerda com vida, recurso e status." }
P["mod.auras"]        = { "Bônus e Penalidades", "Buffs, debuffs e encantamentos de arma do jogador." }
P["mod.nameplates"]   = { "Placas de Nome", "Barras sobre os inimigos com auras, cast, execute e ameaça." }
P["mod.castbar"]      = { "Barras de Conjuração", "Espiral/barra de cast do jogador e barra de cast do alvo." }
P["mod.combattext"]   = { "Dano Flutuante", "Números animados de dano, cura e acertos críticos." }
P["mod.minimap"]      = { "Minimapa", "Minimapa Azaath com coordenadas, relógio e botões organizados." }
P["mod.worldmap"]     = { "Mapa-múndi", "Mapa-múndi próprio da AzaathUI na tecla M com rotas e áreas." }
P["mod.questtracker"] = { "Rastreador de Missões", "Lista elegante de missões e objetivos na lateral da tela." }
P["mod.inventory"]    = { "Mochila Unificada", "Inventário único da tecla B com abas, filtros e equipamento." }
P["mod.character"]    = { "Personagem 3D", "Modelo 3D com os espaços de equipamento integrados." }
P["mod.sheet"]        = { "Santuário (Ficha)", "Ficha da tecla C com atributos, perícias, reputação e Grimório." }
P["mod.talents"]      = { "Crisol de Talentos", "Árvores de talento redesenhadas com prévia de builds." }
P["mod.spellbook"]    = { "Grimório de Magias", "Livro de feitiços estilizado no lugar da janela padrão." }
P["mod.professions"]  = { "Mesa do Artesão", "Janela de profissões, receitas e materiais estilizada." }
P["mod.dialog"]       = { "Diálogos Cinematográficos", "Conversas com NPCs e missões com foco e atalhos rápidos." }
P["mod.merchant"]     = { "Mercadores", "Janela de compra, venda e reparo nos vendedores." }
P["mod.loot"]         = { "Saque & Rolagens", "Janela de saque, rolagens em grupo, facho de luz e alertas." }
P["mod.chat"]         = { "Chat", "Janela de conversa limpa, transparente e estilizada." }

-- Seções consolidadas do novo menu
P["sec.playerAuras"]     = { "Bônus e Penalidades do Jogador", "Exibição, posição e visual de buffs e debuffs do jogador." }
P["sec.petAmmo"]         = { "Pet, Munição & Aljava", "Quadro do pet, barra de felicidade e contador de flechas/balas." }
P["sec.castBars"]        = { "Conjuração (Jogador & Alvo)", "Espiral/barra de conjuração do jogador e barra de cast do alvo." }
P["sec.acClickRadial"]   = { "Click Casting & Menu Radial", "Conjurador direto no clique/cursor e roda de consumíveis e habilidades." }
P["sec.compassMinimap"]  = { "Bússola & Minimapa", "Bússola direcional no topo e minimapa com ícones e rastreamento." }
P["sec.questTrackerNav"] = { "Rastreador, Missões & Navegação", "Objetivos na tela, guia de missões (/lore) e seta guia no mundo." }

-- Geral ----------------------------------------------------------------------
P["sec.language"]    = { "Idioma", "Escolha o idioma de todo o addon." }
P["config.lang"]     = { "Idioma do AzaathUI", "Automático segue o idioma do cliente do jogo. Escolher Português ou English fixa o idioma do addon inteiro, mesmo que o jogo esteja em outro." }
P["o.config.lang=auto"] = { "Automático", "Segue o idioma do cliente (Português se o jogo estiver em ptBR, senão English)." }
P["o.config.lang=ptBR"] = { "Português", "Addon sempre em português." }
P["o.config.lang=enUS"] = { "English", "Addon sempre em inglês." }
P["sec.interface"]   = { "Interface", "Visibilidade e tamanho geral." }
P["enabled"]         = { "Mostrar a interface AzaathUI", "Esconde ou mostra todos os elementos da AzaathUI de uma vez (o mesmo que /azaath toggle). Útil para prints ou para comparar com a interface original." }
P["scale"]           = { "Escala geral da HUD", "Multiplica o tamanho de todos os elementos da AzaathUI. Aumente em monitores grandes ou 4K; diminua em telas pequenas para liberar espaço." }
P["config.scale"]    = { "Tamanho deste painel", "Aumenta ou diminui só esta janela de configuração. Não afeta o jogo." }
P["sec.layout"]      = { "Posições e tamanhos", "Mova e redimensione os elementos direto na tela." }
P["note.editMode"]   = "No Modo de Edição você arrasta qualquer elemento, puxa o canto para redimensionar, gira a roda do mouse para mudar a escala e clica para abrir o Inspetor com ajuste fino. Atalho: /azaath edit."
P["btn.editMode"]    = { "Modo de Edição Visual", "Mostra alças sobre todos os elementos para mover e redimensionar com o mouse.", "Abrir editor" }
P["btn.resetElements"] = { "Posições de fábrica", "Volta posição e tamanho de todos os elementos para o padrão. As demais opções continuam como estão.", "Restaurar" }
P["sec.maintenance"] = { "Manutenção", "Recarregar e restaurar." }
P["btn.reload"]      = { "Recarregar a interface", "Aplica as mudanças marcadas com o losango laranja (o mesmo que /reload).", "Recarregar" }
P["btn.factoryReset"] = { "Restaurar padrões de fábrica", "Apaga TODAS as configurações da AzaathUI e recarrega. Use se algo ficou estranho e você quer começar do zero.", "Restaurar tudo" }

-- Personagem -------------------------------------------------------------------
P["sec.skin"]        = { "Skin (tema completo)", "A troca de skin leva junto barras, quadros, grupo, mochila, menu, minimapa, mapa, rastreador e placas." }
P["skin"]            = { "Skin da Azaath UI", "Troca o tema inteiro entre Azaath, Elegancy (minimalista), Zerker ou Blizzard, aplicando o estilo combinado de cada parte. Recarrega ao trocar." }
P["o.skin=modern"]   = { "Azaath", "Recurso e vida no centro inferior, losango de nível e XP sob a vida." }
P["o.skin=elegancy"] = { "Elegancy", "Skin completa minimalista escura (bordas 1px, barras retas e limpas em toda a interface: barras, quadros de vida, bolsa, chat, placas, minimapa, mapa e rastreador)." }
P["o.skin=blizzard"] = { "Blizzard", "Cópia fiel do quadro de jogador da Blizzard (com borda de Paladino) e alvo padrão do jogo." }
P["o.skin=bdo"]      = { "Zerker", "Quadro no canto superior esquerdo: losango com nível e XP pela borda, vida vermelha e recurso em seta. Barras e buffs ficam livres." }
P["unitframes.style"] = { "Estilo dos quadros de vida", "Permite usar o visual de jogador/alvo Azaath ou Elegancy independente da skin principal. Recarrega ao trocar." }
P["o.unitframes.style=auto"]     = { "Seguir a skin", "Usa o visual de quadros que combina com a skin ativa." }
P["o.unitframes.style=azaath"]   = { "Azaath", "Barras centrais com losango de nível e XP." }
P["o.unitframes.style=elegancy"] = { "Elegancy", "Caixas minimalistas 1px com retrato 3D sutil e tags limpas." }
P["sec.zerker"]      = { "Quadro Zerker", "Ajustes do quadro da skin Zerker." }
P["bdo.scale"]       = { "Escala do quadro", "Tamanho do quadro Zerker no canto superior esquerdo." }
P["bdo.offsetX"]     = { "Distância da borda esquerda", "Afasta o quadro da borda esquerda da tela." }
P["bdo.offsetY"]     = { "Distância do topo", "Afasta o quadro do topo da tela." }
P["sec.blizzPlayer"] = { "Quadro Blizzard (Jogador)", "Ajustes da cópia Azaath do quadro de jogador da Blizzard." }
P["unitframes.blizzPlayer.border"]  = { "Borda do retrato", "Moldura estilo Elite ao redor do retrato do jogador." }
P["o.unitframes.blizzPlayer.border=paladin"] = { "Paladino", "Asa dourada, Punho de Prata, libram e martelo rúnico envolvendo o retrato." }
P["o.unitframes.blizzPlayer.border=auto"]    = { "Por classe", "Mostra a borda de Paladino ao jogar de Paladino e o círculo simples nas demais classes." }
P["o.unitframes.blizzPlayer.border=none"]    = { "Clássica", "Mantém o anel circular padrão da Blizzard sem borda extra." }
P["unitframes.blizzPlayer.statusText"] = { "Texto de status (vida e mana)", "Mostra a vida e a mana do jogador na barra: porcentagem, número real ou os dois." }
P["o.unitframes.blizzPlayer.statusText=auto"]    = { "Automático (Blizzard)", "Como antes: aparece ao passar o mouse ou quando o texto de status da Blizzard está ligado." }
P["o.unitframes.blizzPlayer.statusText=none"]    = { "Desligado", "Sem texto nas barras de vida e mana." }
P["o.unitframes.blizzPlayer.statusText=percent"] = { "Porcentagem", "Ex.: 56%." }
P["o.unitframes.blizzPlayer.statusText=numeric"] = { "Número", "Quantidade real de vida/mana, com separador de milhar (ex.: 12,345)." }
P["o.unitframes.blizzPlayer.statusText=both"]    = { "Ambos", "Número real e porcentagem juntos (ex.: 12,345 (56%))." }
P["unitframes.blizzPlayer.scale"]   = { "Escala do quadro", "Tamanho do quadro Blizzard do jogador." }
P["unitframes.blizzPlayer.offsetX"] = { "Distância da borda esquerda", "Afasta o quadro da borda esquerda da tela." }
P["unitframes.blizzPlayer.offsetY"] = { "Distância do topo", "Afasta o quadro do topo da tela." }
P["unitframes.blizzTarget.scale"]   = { "Escala do alvo (Blizzard)", "Tamanho do quadro Blizzard do alvo." }
P["unitframes.blizzTarget.offsetX"] = { "Distância horizontal do alvo", "Afasta o quadro do alvo da borda esquerda." }
P["unitframes.blizzTarget.offsetY"] = { "Distância do topo do alvo", "Afasta o quadro do alvo do topo da tela." }
P["sec.player"]      = { "Vida e recurso do jogador", "Barra de vida e de mana/energia/fúria." }
P["unitframes.player.enabled"] = { "Ativar barras do jogador", "Substitui o quadro do jogador da Blizzard pelas barras no estilo Azaath." }
P["unitframes.player.fadeOutOfCombat"] = { "Transparente fora de combate", "A barra fica discreta enquanto você não está lutando e volta ao normal no combate. Não vale na skin Black Desert." }
P["unitframes.player.scale"]        = { "Escala", "Tamanho do conjunto de vida e recurso." }
P["unitframes.player.width"]        = { "Largura", "Comprimento das barras de vida e recurso." }
P["unitframes.player.healthHeight"] = { "Altura da vida", "Espessura da barra de vida." }
P["unitframes.player.powerHeight"]  = { "Altura do recurso", "Espessura da barra de mana/energia/fúria." }
P["unitframes.player.healthFont"]   = { "Tamanho do texto de vida", "Tamanho dos números de vida sobre a barra." }
P["unitframes.player.offsetX"]      = { "Posição horizontal", "Desloca para a esquerda (negativo) ou direita (positivo) a partir do centro." }
P["unitframes.player.offsetY"]      = { "Distância da base", "Altura das barras em relação à parte de baixo da tela." }
P["sec.pet"]         = { "Quadro do pet (ajudante)", "Vida, recurso e felicidade do seu pet, seguindo a mesma skin do personagem." }
P["unitframes.pet.enabled"]      = { "Ativar quadro do pet", "Substitui o quadro do pet da Blizzard pelo do estilo da skin ativa, incluindo o ícone de felicidade ao lado da barra." }
P["unitframes.pet.scale"]        = { "Escala", "Tamanho do quadro do pet." }
P["unitframes.pet.width"]        = { "Largura", "Comprimento das barras de vida e recurso do pet." }
P["unitframes.pet.healthHeight"] = { "Altura da vida", "Espessura da barra de vida do pet." }
P["unitframes.pet.powerHeight"]  = { "Altura do recurso", "Espessura da barra de mana/foco/energia do pet (0 oculta)." }
P["unitframes.pet.offsetX"]      = { "Posição horizontal", "Deslocamento horizontal do quadro do pet." }
P["unitframes.pet.offsetY"]      = { "Posição vertical", "Deslocamento vertical do quadro do pet." }
P["sec.ammo"]        = { "Contador de munições", "Ícone em losango com a quantidade de flechas, balas ou arremessáveis restantes no inventário." }
P["ammo.enabled"]      = { "Ativar contador de munições", "Mostra um ícone editável com o total de munição restante quando você usa arma à distância." }
P["ammo.alwaysShow"]   = { "Mostrar sempre", "Mantém o contador visível mesmo quando nenhuma arma à distância ou munição está equipada." }
P["ammo.lowThreshold"] = { "Aviso de munição baixa", "Quando a quantidade ficar igual ou abaixo deste valor, a borda e o número ficam em destaque vermelho." }
P["ammo.size"]         = { "Tamanho do ícone", "Tamanho do losango em pixels." }
P["ammo.scale"]        = { "Escala", "Multiplica o tamanho do contador de munições." }
P["ammo.offsetX"]      = { "Posição horizontal", "Desloca para a esquerda (negativo) ou direita (positivo) a partir do centro." }
P["ammo.offsetY"]      = { "Distância da base", "Altura do contador em relação à parte de baixo da tela." }
P["sec.xp"]          = { "Experiência (XP)", "Barra de experiência no rodapé." }
P["experience.enabled"]   = { "Ativar barra de XP e selo de nível", "Mostra o progresso até o próximo nível e o losango com o seu nível." }
P["experience.showAtMax"] = { "Mostrar no nível máximo", "Mantém a barra visível mesmo sem XP para ganhar (no nível máximo ela some por padrão)." }
P["experience.autoWidth"] = { "Largura automática", "A barra estica de ponta a ponta na base da tela. Desligue para escolher uma largura fixa." }
P["experience.width"]     = { "Largura fixa", "Comprimento da barra quando a largura automática está desligada." }
P["experience.height"]    = { "Altura", "Espessura da barra de XP." }
P["experience.segments"]  = { "Divisões", "Quantos segmentos marcam a barra (ajuda a estimar quanto falta)." }
P["experience.scale"]     = { "Escala", "Tamanho da barra de XP." }
P["experience.offsetX"]   = { "Posição horizontal", "Desloca a barra a partir do centro da tela." }
P["experience.offsetY"]   = { "Distância da base", "Altura da barra em relação à parte de baixo da tela." }
P["sec.badge"]       = { "Selo de nível", "Losango com o seu nível." }
P["experience.showBadge"]  = { "Mostrar selo de nível", "Exibe o losango com o número do seu nível junto da barra de XP." }
P["experience.badgeSize"]  = { "Tamanho do selo", "Tamanho do losango em pixels." }
P["experience.badgeScale"] = { "Escala do selo", "Multiplica o tamanho do losango." }
P["sec.buffs"]       = { "Buffs do jogador", "Efeitos positivos ativos em você." }
P["auras.playerBuffs.enabled"]        = { "Ativar buffs", "Mostra os seus buffs no estilo Azaath no lugar dos da Blizzard." }
P["auras.playerBuffs.weaponEnchants"] = { "Encantamentos de arma", "Inclui venenos, pedras de afiar e outros encantamentos temporários de arma." }
P["auras.playerBuffs.scale"]   = { "Escala", "Tamanho do grupo de buffs." }
P["auras.playerBuffs.size"]    = { "Tamanho dos ícones", "Tamanho de cada ícone em pixels." }
P["auras.playerBuffs.spacing"] = { "Espaçamento", "Espaço entre os ícones." }
P["auras.playerBuffs.perRow"]  = { "Ícones por linha", "Quantos ícones antes de quebrar para a linha de baixo (1 = coluna vertical)." }
P["auras.playerBuffs.perCol"]  = { "Ícones por coluna", "Quantas linhas/ícones verticais podem ser exibidos." }
P["auras.playerBuffs.growDir"] = { "Crescimento (Buffs)", "Direção em que os ícones de buff são preenchidos na linha." }
P["o.auras.playerBuffs.growDir=ltr"] = { "Esquerda > Direita", "O primeiro buff aparece à esquerda e os seguintes crescem para a direita." }
P["o.auras.playerBuffs.growDir=rtl"] = { "Direita > Esquerda", "O primeiro buff aparece à direita e os seguintes crescem para a esquerda." }
P["sec.debuffs"]     = { "Debuffs do jogador", "Efeitos negativos ativos em você." }
P["auras.playerDebuffs.enabled"] = { "Ativar debuffs", "Mostra os debuffs que estão em você, com a borda colorida pelo tipo (magia, veneno, doença...)." }
P["auras.playerDebuffs.scale"]   = { "Escala", "Tamanho do grupo de debuffs." }
P["auras.playerDebuffs.size"]    = { "Tamanho dos ícones", "Tamanho de cada ícone em pixels." }
P["auras.playerDebuffs.spacing"] = { "Espaçamento", "Espaço entre os ícones." }
P["auras.playerDebuffs.perRow"]  = { "Ícones por linha", "Quantos ícones antes de quebrar para a linha de baixo (1 = coluna vertical)." }
P["auras.playerDebuffs.perCol"]  = { "Ícones por coluna", "Quantas linhas/ícones verticais podem ser exibidos." }
P["auras.playerDebuffs.growDir"] = { "Crescimento (Debuffs)", "Direção em que os ícones de debuff são preenchidos na linha." }
P["o.auras.playerDebuffs.growDir=ltr"] = { "Esquerda > Direita", "O primeiro debuff aparece à esquerda e os seguintes crescem para a direita." }
P["o.auras.playerDebuffs.growDir=rtl"] = { "Direita > Esquerda", "O primeiro debuff aparece à direita e os seguintes crescem para a esquerda." }

-- Barras de ação ---------------------------------------------------------------
P["sec.barLayout"]   = { "Disposição", "Formato e posição das barras de ação." }
P["actionbars.layout"] = { "Disposição das barras", "Escolhe o desenho das barras de ação. Recarrega ao trocar." }
P["o.actionbars.layout=split"] = { "NextGen", "Duas barras de 12 teclas, uma em cada borda, em octógonos com faixa de vidro." }
P["o.actionbars.layout=az"]    = { "Minimalist", "Barra 1 à direita e barra 2 à esquerda da vida, como no Azaath." }
P["o.actionbars.layout=blizzard"] = { "Blizzard", "Cópia fiel da barra clássica da Blizzard feita pelo Azaath, com grifos, XP, micromenu e bolsas — e funcionalidade completa Azaath." }
P["actionbars.style"]  = { "Estilo visual dos botões", "Escolhe a arte dos botões e da moldura das barras (independente da disposição). Recarrega ao trocar." }
P["o.actionbars.style=auto"]     = { "Seguir a skin", "Usa o visual padrão da skin ativa." }
P["o.actionbars.style=azaath"]   = { "Azaath", "Botões e moldura no estilo cristal/metálico do AzaathUI." }
P["o.actionbars.style=elegancy"] = { "Elegancy", "Botões limpos com borda de 1px e caixa escura minimalista." }
P["o.actionbars.style=bdo"]      = { "Zerker (BDO)", "Visual discreto combinando com a HUD Zerker." }
P["actionbars.blizzEndCap"] = { "Ornamento dos cantos", "Substitui os grifos nas pontas da barra Blizzard pelos símbolos esculpidos." }
P["o.actionbars.blizzEndCap=paladin"] = { "Paladino", "Asa blindada, escudo do Punho de Prata, martelo rúnico e libram na mesma pedra e bronze da barra." }
P["o.actionbars.blizzEndCap=auto"]    = { "Por classe", "Mostra os ornamentos de Paladino quando jogar de Paladino e os grifos nas demais classes." }
P["o.actionbars.blizzEndCap=gryphon"] = { "Grifos clássicos", "Mantém os grifos tradicionais nas duas pontas da barra." }
P["o.actionbars.blizzEndCap=none"]    = { "Sem ornamento", "Oculta os grifos e emblemas das pontas." }
P["actionbars.blizzShowXP"]           = { "Mostrar barra de XP", "Exibe a barra clássica de experiência (20 segmentos) na barra Blizzard." }
P["sec.rotation"] = { "Assistente de rotação", "Só para Guerreiro por enquanto. Acende na barra o Brado de Batalha e as habilidades situacionais." }
P["actionbars.rotation.enabled"] = { "Ligar assistente", "Faz brilhar Executar, Sobrepujar, Revanche, Ímpeto da Vitória, procs (Golpe, Batida com Escudo) e interrupções quando ficam disponíveis." }
P["actionbars.rotation.shout"] = { "Lembrar do Brado de Batalha", "O botão do Brado brilha em vermelho enquanto você está sem o efeito." }
P["actionbars.rotation.sound"] = { "Som de aviso", "Toca um som leve quando uma habilidade situacional acende." }
P["actionbars.rotation.volume"] = { "Volume dos sons", "1x = normal. 2x e 3x tocam o som em camadas para ficar mais alto que o limite do arquivo; em 3x pode distorcer." }
P["actionbars.rotation.castSfx"] = { "Efeitos sonoros das habilidades", "Golpe Heroico, Cutilada, Batida, Subjugar, Executar e os três brados trocam o som original do jogo por um efeito próprio (o original fica mudo só no instante do seu uso)." }
P["sec.barsGeneral"] = { "Geral", "Vale para todas as barras." }
P["actionbars.enabled"]     = { "Ativar barras de ação AzaathUI", "Substitui as barras da Blizzard pelas da AzaathUI." }
P["actionbars.showHotkeys"] = { "Mostrar teclas de atalho", "Escreve a tecla de cada botão. Desligue se você já decorou e prefere um visual limpo." }
P["actionbars.bagButton"]   = { "Botão da mochila", "Mostra um botão para abrir o inventário junto das barras." }
P["actionbars.bars"]        = { "Barras visíveis", "Quantas barras (1 a 4) aparecem na tela." }
P["actionbars.orientation"] = { "Orientação das barras", "Horizontal: os botões se alinham em linhas. Vertical: em fileiras (colunas), subindo pela tela." }
P["o.actionbars.orientation=horizontal"] = { "Horizontal", "Cada barra cresce em linhas, da esquerda para a direita." }
P["o.actionbars.orientation=vertical"]   = { "Vertical", "Cada barra cresce em colunas, de baixo para cima." }
P["actionbars.scale"]       = { "Escala da barra Blizzard", "Aumenta ou reduz toda a barra Blizzard proporcionalmente." }
P["actionbars.blizzWidth"]  = { "Largura da barra Blizzard", "Largura da moldura. Ela nunca fica menor que a fileira única (12 botões + micromenu + chaveiro + bolsas): a barra cresce o necessário para caber tudo lado a lado." }
P["actionbars.blizzBtnSize"] = { "Tamanho dos botões", "Aumenta os botões de ação sem precisar esticar a barra inteira pela tela." }
P["actionbars.blizzCols"]   = { "Botões por linha (Barra 1)", "12 = uma fileira clássica; 6 = duas fileiras compactas." }
P["actionbars.bar1.offsetX"] = { "Posição horizontal", "Desloca a barra Blizzard para os lados a partir do centro." }
P["actionbars.bar1.offsetY"] = { "Distância da base", "Altura da barra Blizzard em relação à parte de baixo da tela." }
P["actionbars.spacing"]     = { "Espaçamento entre botões", "Espaço entre um botão e outro." }
P["actionbars.buttonSize"]  = { "Tamanho dos botões da barra 1", "Tamanho dos botões principais. Zera o ajuste individual da barra 1 feito no Modo de Edição." }
P["actionbars.smallSize"]   = { "Tamanho dos botões das barras 2, 3 e 4", "Tamanho dos botões secundários. Zera o ajuste individual dessas barras." }
P["actionbars.offsetX"]     = { "Posição horizontal", "Desloca todas as barras a partir do centro." }
P["actionbars.offsetY"]     = { "Distância da base", "Altura das barras em relação à parte de baixo da tela." }
P["sec.barsEach"]    = { "Ajuste por barra", "Escala e quantidade de botões por linha ou fileira de cada barra. No Modo de Edição você arrasta cada barra livremente." }
P["actionbars.bar1.scale"] = { "Barra 1: escala", "Tamanho só da barra 1." }
P["actionbars.bar1.cols"]  = { "Barra 1: botões por linha/fileira", "Quantos botões por linha (ou por coluna, na vertical) na barra 1." }
P["actionbars.bar1.numButtons"] = { "Barra 1: total de botões", "Quantos botões a barra 1 mostra (1 a 12), em qualquer skin ou disposição." }
P["actionbars.bar2.scale"] = { "Barra 2: escala", "Tamanho só da barra 2." }
P["actionbars.bar2.cols"]  = { "Barra 2: botões por linha/fileira", "Quantos botões por linha (ou por coluna, na vertical) na barra 2." }
P["actionbars.bar2.numButtons"] = { "Barra 2: total de botões", "Quantos botões a barra 2 mostra (1 a 12)." }
P["actionbars.bar3.scale"] = { "Barra 3: escala", "Tamanho só da barra 3." }
P["actionbars.bar3.cols"]  = { "Barra 3: botões por linha/fileira", "Quantos botões por linha (ou por coluna, na vertical) na barra 3." }
P["actionbars.bar3.numButtons"] = { "Barra 3: total de botões", "Quantos botões a barra 3 mostra (1 a 12)." }
P["actionbars.bar4.scale"] = { "Barra 4: escala", "Tamanho só da barra 4." }
P["actionbars.bar4.cols"]  = { "Barra 4: botões por linha/fileira", "Quantos botões por linha (ou por coluna, na vertical) na barra 4." }
P["actionbars.bar4.numButtons"] = { "Barra 4: total de botões", "Quantos botões a barra 4 mostra (1 a 12)." }
P["sec.stancePet"]   = { "Postura e pet", "Barras de forma/postura e de comandos do ajudante." }
P["actionbars.stance.enabled"]    = { "Barra de postura/forma", "Botões de posturas do guerreiro, formas do druida, presenças etc." }
P["actionbars.stance.buttonSize"] = { "Tamanho dos botões de postura", "Tamanho de cada botão de postura." }
P["actionbars.stance.scale"]      = { "Escala da barra de postura", "Tamanho do conjunto de posturas." }
P["actionbars.pet.enabled"]       = { "Barra de pet", "Comandos do ajudante (atacar, seguir, habilidades do pet)." }
P["actionbars.pet.buttonSize"]    = { "Tamanho dos botões de pet", "Tamanho de cada botão de pet." }
P["actionbars.pet.scale"]         = { "Escala da barra de pet", "Tamanho do conjunto de pet." }
P["sec.micromenu"]   = { "Menu de utilidades", "Botões de personagem, feitiços, talentos, missões, menu etc." }
P["micromenu.enabled"]    = { "Ativar menu de utilidades", "Mostra a barra com os atalhos para as janelas do jogo." }
P["micromenu.style"]      = { "Estilo do menu de utilidades", "Visual da barra de atalhos e dos placares de informação." }
P["o.micromenu.style=auto"]     = { "Seguir a skin", "Usa automaticamente o estilo que combina com a skin ativa." }
P["o.micromenu.style=bdo"]      = { "Minimalista", "Visual atual discreto: discos translúcidos, glifos limpos e losango central." }
P["o.micromenu.style=azaath"]   = { "Azaath Arcano", "Doca de obsidiana e ouro velho com ponteiras em cristal ciano e placar arcano." }
P["o.micromenu.style=numenor"]  = { "Forja de Númenor", "Ardósia negra, bronze oxidado, ícones gravados a buril e brilho de brasa." }
P["o.micromenu.style=tabletop"] = { "Mesa de RPG (WoW)", "Pedra cinzelada, slots retrato 3D, ícones coloridos, barra de latência e pergaminho." }
P["o.micromenu.style=elegancy"] = { "Elegancy (Minimalista)", "Doca escura reta com borda de 1px e ícones limpos." }
P["micromenu.buttonSize"] = { "Tamanho dos botões", "Tamanho de cada atalho." }
P["micromenu.spacing"]    = { "Espaçamento", "Espaço entre os atalhos." }
P["micromenu.scale"]      = { "Escala", "Tamanho de toda a barra." }
P["micromenu.offsetX"]    = { "Posição horizontal", "Desloca a barra para os lados." }
P["micromenu.offsetY"]    = { "Posição vertical", "Desloca a barra para cima ou para baixo." }
P["micromenu.idleAlpha"]  = { "Opacidade em repouso", "Quão visível a barra fica sem o mouse em cima. Valores baixos deixam a tela mais limpa." }

-- Alvo -------------------------------------------------------------------------
P["sec.targetFrame"] = { "Quadro do alvo", "Vida e nome de quem você selecionou." }
P["unitframes.target.enabled"]      = { "Ativar quadro do alvo", "Substitui o quadro de alvo da Blizzard pelo do estilo Azaath." }
P["unitframes.target.scale"]        = { "Escala", "Tamanho do quadro do alvo." }
P["unitframes.target.width"]        = { "Largura", "Comprimento da barra de vida do alvo." }
P["unitframes.target.healthHeight"] = { "Altura da vida", "Espessura da barra de vida do alvo." }
P["unitframes.target.nameFont"]     = { "Tamanho do nome", "Tamanho do nome do alvo." }
P["unitframes.target.offsetX"]      = { "Posição horizontal", "Desloca o quadro a partir do centro." }
P["unitframes.target.offsetY"]      = { "Distância do topo", "Distância do quadro até o topo da tela." }
P["sec.targetAuras"] = { "Efeitos do alvo", "Buffs e debuffs de quem você selecionou." }
P["auras.target.enabled"]  = { "Ativar efeitos do alvo", "Mostra buffs e debuffs do alvo junto do quadro dele." }
P["auras.target.onlyMine"] = { "Só os meus debuffs", "Esconde os debuffs de outros jogadores. Bom para acompanhar seus DoTs em raides." }
P["auras.target.scale"]    = { "Escala", "Tamanho do grupo de ícones." }
P["auras.target.size"]     = { "Tamanho dos ícones", "Tamanho de cada ícone em pixels." }
P["auras.target.spacing"]  = { "Espaçamento", "Espaço entre os ícones." }
P["sec.nameplates"]      = { "Estilo & Combate", "Visual geral, barra de conjuração, pontos de combo e largura das placas." }
P["sec.nameplatesUnits"] = { "NPCs, Pets & Nomes no Mundo", "Placas de NPCs de serviço, visibilidade de pets e nomes padrão do WoW." }
P["nameplates.enabled"]           = { "Placas no estilo Azaath", "Inimigos com nome espaçado, barra fina, losango de nível e asas nas elites." }
P["nameplates.style"]             = { "Estilo das placas", "Visual das placas de inimigo. Em todas: o alvo fica maior com nome dourado e mob com aggro em você ganha uma aura vermelha. Recarrega ao trocar." }
P["o.nameplates.style=auto"]   = { "Conforme a skin", "Zerker usa a minimalista; as demais skins usam a Azaath." }
P["o.nameplates.style=azaath"] = { "Azaath", "Nome espaçado, barra em pincel e tinta, losango de nível e asas nas elites." }
P["o.nameplates.style=zerker"] = { "Zerker", "Barra em paralelogramo com a mesma arte líquida da vida do quadro." }
P["o.nameplates.style=blizzard"] = { "Blizzard (Original)", "Réplica fiel da placa clássica com moldura metálica chanfrada, caixinha de nível à direita e brilho dourado no alvo." }
P["o.nameplates.style=native"]   = { "Blizzard (Nativa do Jogo)", "Placas de nome padrão sem o sistema do AzaathUI." }
P["o.nameplates.style=minimal"] = { "Minimalista", "Como no Black Desert: nome pequeno e barra fina arredondada." }
P["nameplates.castBar"]           = { "Conjuração nos inimigos", "Barra de conjuração sob a placa do inimigo, para saber o que interromper." }
P["nameplates.comboPoints"]       = { "Pontos de combo na placa", "Mostra os pontos de combo (Ladino e Druida Felino) na placa do alvo, estilizados conforme o visual da placa." }
P["nameplates.allies"]            = { "Aliados no estilo Azaath", "Jogadores aliados com losango de nível e nome." }
P["nameplates.friendlyClickable"] = { "Selecionar aliados pela placa", "Permite clicar na placa de um aliado para selecioná-lo. Desligue se ela atrapalhar cliques no mundo." }
P["nameplates.utilityNPCs"]       = { "Placas de NPCs de serviço", "Leiloeiro, conserto, estalajadeiro, vendedores e quem dá missões ganham placa própria." }
P["nameplates.pets"]              = { "Pets no estilo Azaath", "Pets aliados com uma placa menor." }
P["nameplates.showMyPet"]         = { "Mostrar meu pet", "Exibe a placa de nome do seu pet/ajudante de combate." }
P["nameplates.showAllyPets"]      = { "Mostrar pets de aliados", "Exibe as placas de nome dos pets/ajudantes de outros jogadores aliados." }
P["nameplates.showCompanions"]    = { "Mostrar nomes de mascotes", "Ativa os nomes 3D do jogo para mascotes (suas e de aliados) e criaturas não combativas no mundo." }
P["nameplates.hideWorldNames"]    = { "Esconder nomes do WoW ao longe", "Tira os nomes padrão do jogo de aliados e pets para não duplicar com as placas." }
P["nameplates.width"]             = { "Largura das placas", "Comprimento da barra de vida dos inimigos." }
P["nameplates.allyOffsetY"]       = { "Altura da placa dos aliados", "Aproxima (negativo) ou afasta a placa da cabeça do aliado." }
P["btn.openPlatesDesigner"] = { "Personalizar tudo (Designer Visual)", "Abre o editor completo de placas com prévia ao vivo, auras, execute, ameaça, cores, perfis e importação (/azplates).", "Abrir Designer" }
P["btn.testPlates"]  = { "Testar placas", "Simula uma conjuração nas placas visíveis.", "Testar" }

-- Combate ----------------------------------------------------------------------
P["sec.castPlayer"]  = { "Conjuração do jogador", "Barra ou espiral que mostra suas magias sendo lançadas." }
P["castbar.player.enabled"]  = { "Ativar conjuração do jogador", "Mostra o progresso das suas magias no estilo AzaathUI." }
P["castbar.player.style"]    = { "Estilo", "Círculo (anel/espiral) ou barra linear; vale em todas as skins. Recarrega ao trocar." }
P["o.castbar.player.style=ring"] = { "Círculo (espiral)", "Anel que se preenche em volta do ícone da magia." }
P["o.castbar.player.style=bar"]  = { "Linear (barra)", "Barra reta com ícone e zona de latência." }
P["castbar.player.effects"]  = { "Efeitos da escola de magia", "Brilho com a cor da escola (luz, fogo, gelo, sombra...) durante a conjuração." }
P["castbar.player.ringSize"] = { "Tamanho da espiral", "Diâmetro do anel de conjuração." }
P["castbar.player.showLatency"] = { "Mostrar latência", "Pinta o fim da barra com a sua latência: pode apertar a próxima magia quando entrar nessa zona." }
P["castbar.player.scale"]    = { "Escala", "Tamanho da conjuração." }
P["castbar.player.width"]    = { "Largura", "Comprimento da barra." }
P["castbar.player.height"]   = { "Altura", "Espessura da barra." }
P["castbar.player.offsetX"]  = { "Posição horizontal", "Desloca a partir do centro." }
P["castbar.player.offsetY"]  = { "Posição vertical", "Desloca para cima ou para baixo." }
P["btn.testCast"]    = { "Testar conjuração", "Mostra uma conjuração de exemplo no jogador, no alvo e nas placas.", "Testar" }
P["sec.castWorld"]   = { "Interação com objetos", "Coleta de ervas, minérios, baús e objetos de missão." }
P["castbar.world.enabled"]      = { "Espiral sobre o objeto", "Ao coletar ou abrir algo, a espiral aparece em cima do objeto em vez de no personagem." }
P["castbar.world.size"]         = { "Tamanho do anel", "Diâmetro da espiral sobre o objeto." }
P["castbar.world.plateOffsetY"] = { "Posição vertical", "Sobe ou desce a espiral em relação ao objeto (negativo desce)." }
P["sec.castTarget"]  = { "Conjuração do alvo", "Barra com o que o seu alvo está lançando." }
P["castbar.target.enabled"] = { "Ativar conjuração do alvo", "Mostra as magias do alvo para você saber quando interromper." }
P["castbar.target.scale"]   = { "Escala", "Tamanho da barra do alvo." }
P["castbar.target.width"]   = { "Largura", "Comprimento da barra." }
P["castbar.target.height"]  = { "Altura", "Espessura da barra." }
P["castbar.target.offsetX"] = { "Posição horizontal", "Desloca a partir do centro." }
P["castbar.target.offsetY"] = { "Posição vertical", "Desloca para cima ou para baixo." }
P["sec.combatText"]  = { "Dano flutuante", "Números de dano saindo do alvo, no estilo Azaath." }
P["combattext.enabled"]      = { "Ativar dano flutuante", "Mostra o dano que você causa ao lado do alvo, com críticos em laranja." }
P["combattext.hideBlizzard"] = { "Esconder o dano da Blizzard", "Desliga os números padrão do jogo para não aparecer dano duplicado." }
P["combattext.showIcons"]    = { "Ícones do tipo de dano", "Desenha corte, perfuração, fogo etc. ao lado do número." }
P["combattext.onlyMine"]     = { "Só o meu dano", "Esconde o dano que os aliados causam no seu alvo." }
P["combattext.showPet"]      = { "Dano do pet", "Inclui o dano causado pelo seu ajudante." }
P["combattext.showPeriodic"] = { "Dano contínuo", "Inclui DoTs, venenos e sangramentos (gera mais números na tela)." }
P["combattext.showMiss"]     = { "Mostrar falhas", "Mostra Esquiva, Aparo e Erro quando o golpe não acerta." }
P["combattext.normalSize"]   = { "Tamanho do dano normal", "Tamanho da fonte dos acertos comuns." }
P["combattext.critSize"]     = { "Tamanho do crítico", "Tamanho da fonte dos acertos críticos." }
P["combattext.offsetX"]      = { "Distância do alvo", "Quão à direita do alvo os números nascem." }
P["combattext.duration"]     = { "Duração", "Por quanto tempo cada número fica visível." }
P["combattext.floatDistance"] = { "Distância de subida", "Quanto o número sobe enquanto desaparece." }
P["combattext.scale"]        = { "Escala geral", "Multiplica o tamanho de todos os números." }
P["btn.testDamage"]  = { "Testar dano", "Mostra um acerto normal (65) e um crítico (84) na tela.", "Testar" }

-- Grupo ------------------------------------------------------------------------
P["sec.party"]       = { "Quadros de grupo", "Vida dos membros do seu grupo." }
P["note.party"]      = "Clique: seleciona. Clique do meio: foco. Clique direito: menu (sussurrar, inspecionar, negociar e, se você for o líder, promover ou remover)."
P["party.enabled"]    = { "Ativar quadros de grupo AzaathUI", "Substitui os quadros de grupo da Blizzard." }
P["party.style"]      = { "Estilo do grupo", "Escolhe entre seguir a skin, o quadro clássico do AzaathUI ou o retângulo da Elegancy." }
P["o.party.style=auto"]     = { "Seguir a skin", "Usa o visual de grupo que combina com a skin ativa." }
P["o.party.style=azaath"]   = { "Azaath (Losango)", "Quadro original do AzaathUI com losango de nível e barras metálicas." }
P["o.party.style=elegancy"] = { "Elegancy (Minimalista)", "Caixa simples com borda de 1 px no estilo da skin Elegancy." }
P["party.classColor"] = { "Vida na cor da classe", "Pinta a barra de cada membro com a cor da classe dele." }
P["party.showInRaid"] = { "Mostrar também em raides", "Mantém os quadros visíveis dentro de raides (mostra o seu subgrupo)." }
P["party.scale"]      = { "Escala", "Tamanho dos quadros." }
P["party.width"]      = { "Largura", "Comprimento de cada quadro." }
P["party.barHeight"]  = { "Altura da vida", "Espessura da barra de vida." }
P["party.spacing"]    = { "Espaço entre membros", "Distância vertical entre um membro e outro." }
P["party.offsetX"]    = { "Distância da esquerda", "Afasta os quadros da borda esquerda." }
P["party.offsetY"]    = { "Distância do topo", "Afasta os quadros do topo da tela." }

-- Mapa e missões ---------------------------------------------------------------
P["sec.compass"]     = { "Bússola", "Faixa de rumo no topo da tela." }
P["compass.enabled"]     = { "Ativar bússola", "Mostra a bússola do Azaath com pontos cardeais e o pino da missão em foco." }
P["compass.showZone"]    = { "Nome da zona", "Placa dourada com o nome da área atual sob a bússola." }
P["compass.showDegrees"] = { "Rumo em graus", "Mostra o ângulo numérico do seu rumo (o Azaath não mostra)." }
P["compass.scale"]       = { "Escala", "Tamanho da bússola." }
P["compass.width"]       = { "Largura", "Comprimento da faixa da bússola." }
P["compass.height"]      = { "Altura", "Espessura da faixa." }
P["compass.fov"]         = { "Campo de visão", "Quantos graus cabem na bússola de ponta a ponta. Menos graus = marcas mais espaçadas." }
P["compass.offsetX"]     = { "Posição horizontal", "Desloca a bússola a partir do centro." }
P["compass.offsetY"]     = { "Distância do topo", "Afasta a bússola do topo da tela." }
P["sec.minimap"]     = { "Minimapa", "Mapa pequeno no canto da tela." }
P["minimap.enabled"]    = { "Ativar minimapa AzaathUI", "Substitui o minimapa da Blizzard." }
P["minimap.square"]     = { "Formato quadrado", "Minimapa quadrado em vez de redondo." }
P["minimap.showCoords"] = { "Coordenadas", "Mostra as suas coordenadas no minimapa." }
P["minimap.showClock"]  = { "Relógio", "Mostra a hora no minimapa." }
P["minimap.scale"]      = { "Escala", "Tamanho do minimapa." }
P["minimap.size"]       = { "Tamanho", "Largura e altura do mapa em pixels." }
P["minimap.offsetX"]    = { "Posição horizontal", "Desloca a partir do canto superior direito." }
P["minimap.offsetY"]    = { "Posição vertical", "Desloca a partir do canto superior direito." }
P["sec.worldmap"]    = { "Mapa-múndi", "Mapa grande (tecla M) e visão de terreno." }
P["worldmap.enabled"] = { "Mapa-múndi da AzaathUI", "Usa o mapa próprio da AzaathUI na tecla do mapa. Desligado, abre o mapa da Blizzard." }
P["worldmap.style"]   = { "Moldura e painel do mapa", "Escolhe o visual da janela do mapa e da lista de missões. Recarrega ao trocar." }
P["o.worldmap.style=auto"]     = { "Seguir a skin", "Usa a moldura que combina com a skin ativa." }
P["o.worldmap.style=azaath"]   = { "Azaath (Expedição)", "Moldura de pedra com runas, estandarte e painéis em ardósia." }
P["o.worldmap.style=elegancy"] = { "Elegancy", "Janela reta escura com borda de 1px e cabeçalho minimalista." }
P["o.worldmap.style=blizzard"] = { "Blizzard", "Moldura clássica com ícone redondo no canto, barra de navegação (Mundo / Continente / Zona) e Registro de Missões." }
P["worldmap.taxiMap"] = { "Mapa Azaath nos Mestres de Voo", "Ao falar com um mestre de voo, usa o mapa-múndi Azaath com rotas no lugar da janela padrão." }
P["worldmap.terrain"] = { "Visão de terreno por padrão", "Mostra o mapa detalhado de terreno (estilo minimapa) no lugar da arte pintada." }
P["worldmap.showNames"] = { "Nomes das zonas e sub-regiões", "Exibe os nomes dos locais sobre o mapa na visão de terreno." }
P["worldmap.showUnexplored"] = { "Mostrar áreas não exploradas", "Exibe áreas ainda não descobertas escurecidas no mapa." }
P["note.worldmap"]   = "Filtros rápidos (ervas, minérios, masmorras, voo, áreas de missão, terreno) também ficam na barra superior do próprio mapa."
P["sec.questNav"]    = { "Navegação & Guia de Missões", "Marcadores 3D, caminho mágico e guia Loremaster." }
P["questnav.enabled"]     = { "Navegação de missões", "Sistema de navegação até a missão em foco." }
P["questnav.worldMarker"] = { "Marcador 3D no mundo", "Losango sobre o objetivo com distância e indicação de dentro/fora/acima." }
P["questnav.compassPin"]  = { "Pino na bússola", "Mostra a missão em foco como um pino na bússola." }
P["questnav.magicPath"]   = { "Caminho mágico", "Desenha uma trilha caminhável até o objetivo, contornando obstáculos. Precisa dos addons de rota (AzaathUI_Nav_EK/Kalimdor) habilitados." }
P["questroute.autoAdvance"] = { "Avanço automático", "O guia passa sozinho para o próximo passo quando você conclui o atual." }
P["questroute.autoQuest"]   = { "Aceitar e entregar sozinho", "Aceita e entrega missões automaticamente ao falar com NPCs. Segure Shift para pausar." }
P["btn.openLore"]           = { "Guia de Missões (Loremaster)", "Abre o painel completo de zonas, progresso de Loremaster e missões disponíveis (/lore).", "Abrir Guia (/lore)" }
P["sec.questTracker"] = { "Rastreador de missões", "Lista de missões acompanhadas na lateral." }
P["note.questTracker"] = "Clique numa missão para abri-la no registro; clique direito para parar de acompanhar. Clique no título MISSÕES para recolher."
P["questtracker.enabled"]          = { "Ativar rastreador AzaathUI", "Substitui o rastreador de missões da Blizzard." }
P["questtracker.style"]            = { "Estilo do rastreador", "Visual do rastreador de missões (independente da skin). Recarrega ao trocar." }
P["o.questtracker.style=auto"]     = { "Seguir a skin", "Usa o visual padrão da skin ativa." }
P["o.questtracker.style=azaath"]   = { "Azaath", "Painel escuro com losangos ciano." }
P["o.questtracker.style=elegancy"] = { "Elegancy", "Minimalista com borda de 1px." }
P["o.questtracker.style=blizzard"] = { "Blizzard (Original)", "Rastreador clássico transparente igual ao do jogo." }
P["questtracker.showAchievements"] = { "Conquistas acompanhadas", "Inclui as conquistas que você está acompanhando." }
P["questtracker.customPos"]        = { "Posição livre", "Solta o rastreador do minimapa para posicioná-lo onde quiser." }
P["questtracker.transparentBg"]    = { "Fundo transparente", "Remove o painel escuro atrás da lista." }
P["questtracker.scale"]     = { "Escala", "Tamanho do rastreador." }
P["questtracker.width"]     = { "Largura", "Largura da lista." }
P["questtracker.maxHeight"] = { "Altura máxima", "Altura máxima antes de rolar a lista." }
P["questtracker.offsetX"]   = { "Posição horizontal", "Desloca o rastreador (com posição livre)." }
P["questtracker.offsetY"]   = { "Distância do topo", "Afasta o rastreador do topo (com posição livre)." }

-- Saque ------------------------------------------------------------------------
P["sec.lootWindow"]  = { "Janela de saque", "O que acontece ao saquear um corpo ou baú." }
P["loot.enabled"]      = { "Saque no estilo Azaath", "Janela de saque própria da AzaathUI." }
P["loot.autoLoot"]     = { "Saque automático", "Pega tudo sem abrir janela, como no Azaath. Segurar Shift ao saquear inverte o modo." }
P["loot.showWhenFull"] = { "Abrir se sobrar item", "Com o inventário cheio, abre a janela para você escolher o que deixar." }
P["loot.scale"]   = { "Escala da janela", "Tamanho da janela de saque." }
P["loot.width"]   = { "Largura da janela", "Largura da janela de saque." }
P["loot.offsetX"] = { "Posição horizontal", "Desloca a janela a partir do centro." }
P["loot.offsetY"] = { "Posição vertical", "Desloca a janela para cima ou para baixo." }
P["sec.lootFeed"]    = { "Notificações", "Avisos \"+1 item\" do que você recebeu." }
P["loot.feed"]         = { "Notificações de itens", "Mostra cada item, ouro ou moeda recebido em uma faixa na tela." }
P["loot.feedDuration"] = { "Tempo na tela", "Quanto tempo cada aviso fica visível." }
P["loot.feedMax"]      = { "Máximo ao mesmo tempo", "Quantos avisos cabem empilhados." }
P["loot.feedScale"]    = { "Escala", "Tamanho dos avisos." }
P["loot.feedX"]        = { "Posição horizontal", "Desloca os avisos para os lados." }
P["loot.feedY"]        = { "Posição vertical", "Desloca os avisos para cima ou para baixo." }
P["btn.testFeed"]    = { "Testar notificações", "Mostra avisos de exemplo para conferir posição e tamanho.", "Testar" }
P["sec.lootRolls"]   = { "Rolagens do grupo", "Painel com a escolha e o número de cada membro nos itens disputados." }
P["lootRolls.enabled"] = { "Painel de rolagens", "Mostra quem pediu Necessidade, Ganância ou passou, os números tirados, quem está na frente e o vencedor. Arraste o cabeçalho para mover." }
P["btn.testRolls"]   = { "Testar rolagens", "Mostra um exemplo do painel (o mesmo que /azaath rolls).", "Testar" }
P["sec.lootBeam"]    ={ "Facho de luz nos corpos", "Feixe colorido pela raridade sobre corpos com saque." }
P["lootBeam.enabled"]        = { "Facho de luz de saque", "Feixe vertical sobre o corpo: verde incomum, azul raro, roxo épico, laranja lendário." }
P["lootBeam.effect"]         = { "Efeito visual", "Desenho animado exibido sobre os corpos com saque (usa os efeitos do Olho de Azaath)." }
P["o.lootBeam.effect=aura"]     = { "Aura", "Halo com névoa, anel, cometas e uma coroa de chamas." }
P["o.lootBeam.effect=subtle"]   = { "Sutil", "Só um halo macio, sem anel." }
P["o.lootBeam.effect=sigil"]    = { "Selo", "Círculo de runas girando em volta do objeto." }
P["o.lootBeam.effect=brackets"] = { "Mira", "Quatro cantos procuram o alvo e travam nele ao alcance." }
P["o.lootBeam.effect=vortex"]   = { "Vórtice", "Braços de luz se enrolando como um portal." }
P["o.lootBeam.effect=rift"]     = { "Fenda", "Um buraco escuro que engole faíscas em espiral." }
P["o.lootBeam.effect=flame"]    = { "Chama", "Fogo na cor da raridade, com brasas e fumaça." }
P["o.lootBeam.effect=storm"]    = { "Tempestade", "Uma nuvem acima do corpo soltando raios." }
P["o.lootBeam.effect=beam"]     = { "Facho", "Coluna de luz subindo do corpo." }
P["o.lootBeam.effect=geyser"]   = { "Gêiser", "Jato de luz com gotas caindo em volta." }
P["o.lootBeam.effect=beacon"]   = { "Farol", "Um cristal flutuando acima do corpo." }
P["o.lootBeam.effect=orbit"]    = { "Órbita", "Três luzes girando em órbitas inclinadas." }
P["o.lootBeam.effect=spirit"]   = { "Espírito", "Dois fogos-fátuos dançando com fitas de luz." }
P["o.lootBeam.effect=ripple"]   = { "Ondas", "Ondulações abrindo no chão." }
P["o.lootBeam.effect=sparkle"]  = { "Cintilar", "Lampejos que acendem e apagam em volta." }
P["lootBeam.showOnUnopened"] = { "Luz em corpos fechados", "Mostra a luz mesmo antes de você abrir o corpo." }
P["lootBeam.rarityBurst"]    = { "Explosão da raridade", "Ao saquear, uma explosão de luz na cor do item mais raro." }
P["lootBeam.persistRarity"]  = { "Manter a cor se sobrar item", "Se você deixou algo no corpo, a luz continua com a cor da raridade." }
P["lootBeam.multiCorpse"]    = { "Vários corpos ao mesmo tempo", "Mantém a luz nos corpos já vistos, não só no último." }
P["lootBeam.beamHeight"]     = { "Altura do feixe", "Altura da coluna de luz." }
P["lootBeam.beamWidth"]      = { "Largura do feixe", "Espessura da coluna de luz." }
P["lootBeam.groundFactor"]   = { "Descida até o chão", "Quanto o feixe desce até o pé do corpo. Ajuste se ficar flutuando ou enterrado." }
P["lootBeam.offsetY"]        = { "Ajuste fino vertical", "Pequena correção de altura do feixe." }
P["btn.testBeam"]    = { "Testar facho de luz", "Liga e desliga um facho de exemplo (o mesmo que /azaath beam).", "Testar" }
P["sec.lootCelebration"] = { "Celebrações de saque (Dopamina)", "Cartões chamativos no estilo Azaath para saques raros, Peixes Inchados, marcos e raros abatidos." }
P["lootCelebration.enabled"]       = { "Ativar celebrações de saque", "Mostra um cartão épico com partículas, raios e som ao conquistar algo raro." }
P["lootCelebration.sound"]         = { "Fanfarra sonora", "Toca o som temático da conquista (verde, raro, épico, tesouro, pesca, peixe inchado)." }
P["lootCelebration.edgeGlow"]      = { "Brilho nas bordas da tela", "Ilumina suavemente as bordas da tela na cor da raridade em grandes achados." }
P["lootCelebration.glowIntensity"] = { "Intensidade do brilho na tela", "Controla a força da vinheta luminosa nas bordas." }
P["o.lootCelebration.glowIntensity=normal"] = { "Normal", "Impacto visual completo para máxima dopamina." }
P["o.lootCelebration.glowIntensity=soft"]   = { "Suave", "Brilho mais discreto nas bordas da tela." }
P["lootCelebration.borderPulse"]   = { "Pulso luminoso na moldura", "Um feixe de luz na cor da raridade percorre continuamente a borda do cartão." }
P["lootCelebration.greenBoE"]      = { "Equipamentos verdes (BoE)", "Celebra equipamentos incomuns vinculados ao equipar saqueados." }
P["lootCelebration.quietFishing"]  = { "Achados silenciosos da pesca", "Mostra um aviso mais discreto ao pescar poções úteis." }
P["lootCelebration.milestones"]    = { "Marcos de profissão", "Celebra ao atingir 75, 150, 225 e 300 em qualquer ofício." }
P["lootCelebration.rareKills"]     = { "Inimigos raros abatidos", "Celebra ao derrotar um inimigo raro ou raro-elite, exibindo seu retrato 3D." }
P["lootCelebration.showVendor"]    = { "Mostrar valor de venda (NPC)", "Exibe quanto o item vale ao vender para um mercador." }
P["lootCelebration.showAH"]        = { "Mostrar valor do leilão", "Exibe o menor preço visto na Casa de Leilões (varredura do Azaath ou do Auctionator)." }
P["lootCelebration.movableAlerts"] = { "Arrastar alerta ativo", "Permite arrastar temporariamente um cartão enquanto ele está na tela." }
P["lootCelebration.durationScale"] = { "Duração dos cartões", "Multiplica o tempo que cada celebração permanece na tela." }
P["lootCelebration.scale"]         = { "Escala do cartão", "Tamanho do cartão de celebração." }
P["lootCelebration.offsetX"]       = { "Posição horizontal", "Desloca o cartão para os lados a partir do centro." }
P["lootCelebration.offsetY"]       = { "Posição vertical", "Sobe ou desce o cartão a partir do centro." }
P["btn.testCelebration"] = { "Testar celebração", "Dispara exemplos de celebração (Épico e Peixe Inchado) para testar visual e som.", "Testar" }
P["btn.testLegendary"]   = { "Prévia do item Lendário", "Mostra a janela de conquista Lendária (Trovofúria) com o coro épico completo.", "Testar Lendário" }
P["btn.openLootJournal"] = { "Crônicas de Saque e Pesca", "Abre o diário com estatísticas de pesca, saques por raridade e sorte em rolagens (/saques).", "Abrir diário" }

-- NPCs -------------------------------------------------------------------------
P["sec.dialog"]      = { "Diálogos", "Conversas com NPCs e janelas de missão." }
P["dialog.enabled"]     = { "Diálogos no estilo Azaath", "Substitui as janelas de conversa e de missão da Blizzard." }
P["dialog.numberKeys"]  = { "Teclas 1-9 escolhem as opções", "Responda e escolha missões pelo teclado." }
P["dialog.interactKey"] = { "Tecla F escolhe a primeira opção", "Aperte F para avançar sem usar o mouse." }
P["dialog.scale"]       = { "Escala", "Tamanho da janela de diálogo." }
P["dialog.width"]       = { "Largura", "Largura da janela de diálogo." }
P["dialog.offsetX"]     = { "Posição horizontal", "Desloca a janela para os lados." }
P["dialog.offsetY"]     = { "Posição vertical", "Desloca a janela para cima ou para baixo." }
P["sec.npcCamera"]   = { "Câmera cinematográfica", "Aproxima a câmera ao conversar com NPCs." }
P["npcCamera.enabled"]         = { "Câmera cinematográfica", "Ao falar com um NPC, a câmera aproxima e enquadra a conversa." }
P["npcCamera.questAndGossip"]  = { "NPCs de missão e conversa", "Ativa a câmera em diálogos e missões." }
P["npcCamera.otherNPCs"]       = { "Outros NPCs", "Ativa também em mercador, treinador, banco, leilão e voo." }
P["npcCamera.zoomDistance"]    = { "Distância do zoom", "Quão perto a câmera chega do personagem." }
P["npcCamera.shoulderOffset"]  = { "Deslocamento de ombro", "Move a câmera para o lado, deixando o NPC mais à vista." }
P["npcCamera.focusStrength"]   = { "Foco no NPC", "Quanto a câmera gira para olhar o NPC (0 = nada, 1 = totalmente)." }
P["npcCamera.dynamicPitch"]    = { "Inclinação dinâmica", "Inclina a câmera durante a conversa para um enquadramento mais cinematográfico." }
P["npcCamera.fovZoom"]         = { "Zoom de campo de visão", "Fecha o campo de visão durante a conversa, como uma lente." }
P["npcCamera.fovTarget"]       = { "Campo de visão na conversa", "Ângulo usado enquanto fala com o NPC (menor = mais zoom)." }
P["npcCamera.subtlePan"]       = { "Movimento panorâmico leve", "Pequeno movimento contínuo da câmera, para a cena não ficar parada." }
P["npcCamera.vignette"]        = { "Vinheta nas bordas", "Escurece as bordas da tela durante a conversa." }
P["npcCamera.disableInCombat"] = { "Desligar em combate", "Restaura a câmera na hora se o combate começar." }
P["npcCamera.disableInInstances"] = { "Desligar em masmorras e raides", "Não muda a câmera dentro de instâncias." }
P["sec.merchant"]    = { "Mercador", "Compra, venda e conserto." }
P["merchant.enabled"]     = { "Mercador no estilo Azaath", "Janela de compra, recompra e conserto da AzaathUI." }
P["merchant.autoRepair"]  = { "Consertar sozinho", "Conserta todo o equipamento ao abrir um mercador que conserta." }
P["merchant.guildRepair"] = { "Usar o banco da guilda", "O conserto automático usa o dinheiro da guilda, quando permitido." }
P["sec.auction"]          = { "Casa de Leilões", "Preços lidos sozinhos ao abrir o leilão; dispensa o Auctionator." }
P["auction.autoScan"]     = { "Varredura automática", "Ao abrir a Casa de Leilões, lê todos os preços (o servidor libera uma vez a cada 15 min). /leilao varrer força." }
P["auction.cardPrice"]    = { "Preço do leilão no card", "Mostra no card de item o menor preço visto na última varredura." }

-- Inventário -------------------------------------------------------------------
P["sec.inventory"]   = { "Inventário", "Bolsas e itens." }
P["inventory.enabled"]       = { "Inventário unificado", "Junta todas as bolsas em uma janela no estilo Azaath." }
P["inventory.style"]         = { "Visual da mochila", "Moldura e estilo da janela do inventário. Vale após /reload." }
P["o.inventory.style=auto"]     = { "Seguir a skin", "Usa o visual de mochila que combina com a skin ativa." }
P["o.inventory.style=classic"] = { "Padrão", "Cabeçalho azul escovado e corpo escuro (visual atual)." }
P["o.inventory.style=azaath"]  = { "Azaath", "Moldura azul-petróleo com ouro, brasão de cristal, chips de categoria e aros por raridade." }
P["o.inventory.style=elegancy"] = { "Elegancy", "Janela reta escura com borda 1px, espaços quadrados limpos e raridade na borda." }
P["o.inventory.style=blizzard"] = { "Blizzard (Mochila Combinada)", "Réplica fiel da mochila combinada original com retrato, busca e moeda na base." }
P["inventory.viewMode"]      = { "Modo de exibição", "Como os itens são agrupados na janela." }
P["o.inventory.viewMode=az"]   = { "Categorias", "Armas, equipamentos, consumíveis, materiais etc., como no Azaath." }
P["o.inventory.viewMode=bags"] = { "Bolsas separadas", "Cada bolsa em uma seção própria." }
P["o.inventory.viewMode=unified"] = { "Unificado", "Todos os espaços de todas as bolsas em uma grade única." }
P["inventory.showItemLevel"] = { "Nível do item", "Escreve o nível de cada equipamento no canto do ícone." }
P["inventory.combatUse"]     = { "Usar itens da mochila em combate", "Clique direito nos itens da mochila durante a briga (poção, comida, item de missão). Sem isso o cliente bloqueia o uso pela mochila em combate e você precisa usar a barra de ações. Vale após /reload." }
P["inventory.columns"]       = { "Colunas", "Quantos itens por linha." }
P["sec.charView"]    = { "Personagem com a mochila", "Equipamento ao redor do personagem (tecla B)." }
P["character.enabled"]        = { "Equipamento ao redor do personagem", "A tecla B mostra o personagem no centro com os espaços de equipamento em volta." }
P["inventory.unified"]        = { "Abrir o personagem junto", "Abre o personagem com o inventário. Desligado, a tecla B abre só as bolsas, sem girar a câmera nem esconder a HUD." }
P["inventory.openMode"]       = { "Ao abrir a mochila", "O que aparece junto com o inventário (tecla B)." }
P["o.inventory.openMode=camera"] = { "Personagem (câmera)", "Gira a câmera para o personagem e mostra o equipamento em volta dele." }
P["o.inventory.openMode=panel"]  = { "Painel Equipado", "Painel de equipamento ao lado da mochila, com o menu radial embaixo. Não mexe na câmera." }
P["o.inventory.openMode=bags"]   = { "Só a mochila", "Abre apenas as bolsas, sem girar a câmera nem esconder a HUD." }
P["inventory.keepOnMove"]     = { "Andar com o inventário aberto", "Ao andar, o personagem fecha (a câmera volta) e as bolsas continuam abertas. Entrar em combate ainda fecha tudo." }
P["inventory.cameraLock"]     = { "Girar a câmera para a frente", "Vira a câmera para o rosto do personagem enquanto a janela está aberta." }
P["inventory.cameraDistance"] = { "Distância da câmera", "Quão longe a câmera fica do personagem (em jardas)." }
P["character.offsetY"]        = { "Altura do equipamento", "Sobe ou desce o conjunto de espaços de equipamento." }
P["character.hideHUD"]        = { "Esconder a HUD", "Esconde as barras da AzaathUI enquanto o personagem está aberto, para uma vista limpa." }
P["sec.windows"]     = { "Janelas da AzaathUI", "Substitutos das janelas da Blizzard." }
P["sheet.enabled"]       = { "Ficha do personagem (C)", "Ficha completa: atributos, PvP, santuário, reputação e perícias." }
P["talents.enabled"]     = { "Crisol de talentos (N)", "Janela de talentos com as três árvores saindo do núcleo." }
P["spellbook.enabled"]   = { "Grimório (P)", "Livro de feitiços no estilo da arte de conceito." }
P["professions.enabled"] = { "Mesa do artesão (K)", "Janela de ofícios com cartas de receita, favoritos e altar." }

-- Chat -------------------------------------------------------------------------
P["sec.chat"]        = { "Chat", "Estrutura da janela de conversa." }
P["chat.enabled"]      = { "Chat no estilo Azaath", "Ativa o visual Aeternum na janela de conversa." }
P["chat.backdrop"]     = { "Painel escuro de fundo", "Desenha o painel escuro atrás das mensagens." }
P["chat.cleanTabs"]    = { "Barra lateral de canais", "Troca as abas do chat por uma barra lateral com cabeçalho." }
P["chat.cleanEditBox"] = { "Barra de digitação nova", "Caixa de texto com a pílula do canal e contador de caracteres." }
P["chat.hideButtons"]  = { "Esconder botões extras", "Remove os botões de menu, voz e setas laterais." }
P["chat.mouseScroll"]  = { "Rolagem suave", "Rola com a roda do mouse e mostra um botão para voltar às mensagens recentes." }
P["chat.hoverLinks"]     = { "Card ao passar em links", "Exibe o card de informações ao passar o mouse sobre links do chat (itens, missões, feitiços, conquistas etc.)." }
P["chat.showTimestamps"] = { "Hora nas mensagens", "Mostra o horário [HH:MM] à esquerda de cada mensagem." }
P["chat.showClassLevel"] = { "Ícone de classe e nível", "Exibe ícone de classe e nível antes do nome do jogador." }
P["chat.whisperToast"]   = { "Notificação de sussurro", "Mostra um aviso discreto acima do chat ao receber novo sussurro." }
P["chat.whisperSound"]   = { "Som de sussurro", "Toca um alerta sonoro discreto quando chega um sussurro." }
P["sec.chatLook"]    = { "Aparência", "Opacidade e fonte." }
P["chat.activeAlpha"] = { "Opacidade em uso", "Quão visível o chat fica com o mouse em cima ou digitando." }
P["chat.idleAlpha"]   = { "Opacidade em repouso", "Quão visível o chat fica parado. 0 esconde o fundo por completo." }
P["chat.fontSize"]    = { "Tamanho da fonte", "Tamanho do texto das mensagens." }
P["chat.bold"]        = { "Fonte em negrito", "Usa PT Sans Bold nas mensagens (mais legível em telas grandes)." }

-- Câmera Action ----------------------------------------------------------------
P["sec.acMain"]      = { "Câmera Action", "Câmera com o mouse travado, como em jogos de ação." }
P["note.actioncam"]  = "Mouse Look, mira, alvo pela mira, clique para conjurar, trava de alvo, ciclo de aliados e menu radial. Todos os atalhos — incluindo Câmera Action e Interação — podem ser configurados logo abaixo."
P["actioncam.enabled"] = { "Ativar Câmera Action", "Liga todo o sistema de câmera action. Desligado, todas as opções abaixo ficam inativas." }
P["sec.acKeys"]      = { "Teclas de atalho", "Configure todas as teclas da Câmera Action e a tecla de Interação direto por aqui (também sincroniza com Esc > Teclas)." }
P["bind.mouselook"]      = { "Alternar / Segurar Mouse Look", "Trava ou libera o cursor para girar a câmera e usar a mira. Toque rápido no Ctrl também alterna se estiver ativado abaixo." }
P["bind.interact"]       = { "Tecla de interação", "Interage com NPCs, objetos, baús, coleta e saque sob a mira." }
P["bind.radial"]         = { "Menu Radial (segurar)", "Abre a roda de consumíveis e habilidades." }
P["actioncam.targetMenuKey"] = { "Menu do alvo", "Abre o menu do alvo selecionado, como o clique direito no quadro de alvo." }
P["bind.toggleFocus"]    = { "Target Lock (travar / destravar)", "Trava ou destrava o foco no inimigo mirado." }
P["bind.cycleFocusNext"] = { "Target Lock: próximo inimigo", "Troca o foco travado para o próximo inimigo." }
P["bind.cycleFocusPrev"] = { "Target Lock: inimigo anterior", "Volta o foco travado para o inimigo anterior." }
P["bind.supportMode"]    = { "Modo Suporte (alternar)", "Alterna entre modo combate e modo suporte para curar/ajudar aliados na mira." }
P["bind.allyNext"]       = { "Ciclo de aliados: próximo", "Seleciona o próximo aliado na lista." }
P["bind.allyPrev"]       = { "Ciclo de aliados: anterior", "Seleciona o aliado anterior na lista." }
P["bind.flipCamera"]     = { "Virar câmera 180°", "Gira a câmera rapidamente para olhar para trás." }
P["bind.swapShoulder"]   = { "Trocar ombro da câmera", "Inverte o deslocamento lateral entre ombro direito e esquerdo." }
P["bind.resetMouselook"] = { "Resetar Mouse Look", "Recupera o cursor caso o Mouse Look fique preso fora do padrão." }
P["sec.acCamera"]    = { "Câmera e Mouse Look", "Movimento e enquadramento da câmera." }
P["actioncam.mouseLookSpeed"]       = { "Velocidade do Mouse Look", "Sensibilidade do mouse com a câmera travada." }
P["actioncam.shoulderOffset"]       = { "Deslocamento de ombro", "Coloca o personagem um pouco de lado, como em jogos em terceira pessoa." }
P["actioncam.shoulderFollowsMouseLook"] = { "Ombro só no Mouse Look", "Aplica o deslocamento de ombro apenas enquanto a câmera está travada." }
P["actioncam.situations"] = { "Câmera por situação", "Combate, chefe, montaria, voo, nado, masmorra, interior, descanso e morte ganham enquadramento próprio, com transição suave." }
P["actioncam.situationZoomMemory"] = { "Lembrar zoom por situação", "Cada situação guarda a distância de câmera que você usou nela e volta para ela ao entrar de novo." }
P["actioncam.shoulderZoomScale"] = { "Ombro proporcional ao zoom", "Ajusta o deslocamento de ombro à distância da câmera: o enquadramento fica igual de perto e de longe." }
P["actioncam.dynamicPitch"]         = { "Inclinação dinâmica", "Inclina a câmera para mostrar mais do que está à frente." }
P["actioncam.dynamicPitchStrength"] = { "Força da inclinação", "Quanto a câmera inclina." }
P["actioncam.minCameraZoom"]        = { "Zoom mínimo", "Distância mínima da câmera (0 = sem limite)." }
P["actioncam.autofocusLockedTarget"] = { "Seguir alvo travado", "Com a trava de alvo, a câmera acompanha o inimigo." }
P["actioncam.respectMotionSickness"] = { "Proteção contra enjoo", "Respeita a opção do jogo que reduz movimentos bruscos de câmera." }
P["actioncam.vignetteConditions"]    = { "Vinheta nas bordas", "Quando escurecer as bordas da tela." }
P["o.actioncam.vignetteConditions=mouselook"] = { "Mouse Look", "Só com a câmera travada." }
P["o.actioncam.vignetteConditions=combat"]    = { "Combate", "Só em combate." }
P["o.actioncam.vignetteConditions=mouselook,combat"] = { "Ambos", "Com a câmera travada ou em combate." }
P["o.actioncam.vignetteConditions="]          = { "Desligada", "Nunca escurece as bordas." }
P["sec.acCursor"]    = { "Cursor", "Quando o cursor aparece e some." }
P["actioncam.frameWatching"]           = { "Destravar ao abrir janelas", "Solta o cursor sozinho quando você abre bolsas, mapa, diálogos etc." }
P["actioncam.ctrlToggle"]              = { "Ctrl alterna a Câmera Action", "Um toque rápido no Ctrl trava/destrava o Mouse Look, igual à tecla escolhida por você. Ctrl+tecla, Ctrl+clique ou segurar o Ctrl não alternam." }
P["actioncam.closeWindowsOnMouseLook"] = { "Mouse Look fecha janelas", "A tecla de Mouse Look fecha as janelas abertas antes de travar." }
P["actioncam.pulseCursor"]             = { "Pulso no cursor", "Um brilho rápido mostra onde o cursor reapareceu." }
P["actioncam.hideTooltip"]             = { "Esconder tooltips no Mouse Look", "Evita tooltips piscando enquanto você gira a câmera." }
P["actioncam.tooltipModifier"]         = { "Espiar tooltip segurando", "Tecla que mostra a tooltip mesmo no Mouse Look." }
P["o.actioncam.tooltipModifier=ALT"]   = { "Alt" }
P["o.actioncam.tooltipModifier=CTRL"]  = { "Ctrl" }
P["o.actioncam.tooltipModifier=SHIFT"] = { "Shift" }
P["actioncam.sheathWeaponsWithMouselook"] = { "Embainhar ao sair", "Guarda as armas quando você sai do Mouse Look fora de combate." }
P["sec.acCrosshair"] = { "Mira e HUD", "Mira central e informações sob ela." }
P["actioncam.crosshair"]             = { "Mira central", "Mostra uma mira no centro da tela." }
P["actioncam.crosshairStyle"]        = { "Estilo da mira", "Formato do desenho da mira." }
P["o.actioncam.crosshairStyle=diamond"] = { "Losango" }
P["o.actioncam.crosshairStyle=ring"]    = { "Anel" }
P["o.actioncam.crosshairStyle=dot"]     = { "Ponto" }
P["o.actioncam.crosshairStyle=cross"]   = { "Cruz" }
P["o.actioncam.crosshairStyle=star"]    = { "Estrela" }
P["actioncam.crosshairScale"]        = { "Escala da mira", "Tamanho da mira (não afeta o texto de interação)." }
P["actioncam.crosshairY"]            = { "Altura da mira", "Sobe ou desce a mira (útil com ombro deslocado)." }
P["actioncam.crosshairSteadyAim"]    = { "Estabilizar câmera na mira", "Zera o balanço de cabeça da câmera para manter o retículo firme em alvos pequenos." }
P["actioncam.interactionHUD"]        = { "HUD de interação", "Ao lado da mira, mostra o nome do que você pode interagir." }
P["actioncam.interactionHUDScale"]   = { "Escala do texto da mira", "Tamanho do texto e ícone de interação ao lado da mira (independente da escala da mira)." }
P["actioncam.interactionHUDPlayers"] = { "Jogadores na HUD de interação", "Inclui jogadores na HUD de interação." }
P["actioncam.crosshairTargetPreview"] = { "Prévia do alvo", "Mostra no canto direito uma placa com o que está na mira." }
P["actioncam.showTargetLockMarker"]  = { "Marcador de trava", "Desenha um marcador na placa do inimigo travado." }
P["sec.acTargeting"] = { "Alvo pela mira", "Seleção automática e trava de alvo." }
P["actioncam.reticleTargeting"]       = { "Alvo pela mira", "Seleciona sozinho o inimigo no centro da tela." }
P["actioncam.softTargetEnemyRange"]   = { "Alcance da mira (unidades)", "Distância máxima em que a mira detecta inimigos e aliados." }
P["actioncam.softTargetInteractRange"] = { "Alcance da interação", "Distância máxima para mostrar e interagir com objetos e NPCs na mira." }
P["actioncam.reticleOutline"]         = { "Contorno no alvo", "Contorno brilhante em volta do alvo da mira." }
P["actioncam.selectionCircleMode"]    = { "Círculo no chão", "Qual alvo ganha o círculo de seleção sob os pés." }
P["o.actioncam.selectionCircleMode=target"] = { "Alvo", "Só o alvo selecionado." }
P["o.actioncam.selectionCircleMode=soft"]   = { "Mira", "O alvo provisório da mira." }
P["o.actioncam.selectionCircleMode=hidden"] = { "Oculto", "Nenhum círculo." }
P["actioncam.autoTargetLockOnAttack"] = { "Travar ao atacar", "Trava o alvo automaticamente quando você ataca." }
P["actioncam.targetLockBehavior"]     = { "Tecla de trava", "O que a tecla de trava faz com um alvo já travado." }
P["o.actioncam.targetLockBehavior=toggle"] = { "Alternar", "Aperte de novo para soltar." }
P["o.actioncam.targetLockBehavior=switch"] = { "Trocar", "Aperte de novo para trocar para o próximo inimigo." }
P["sec.acClick"]     = { "Clique para conjurar", "O que cada botão do mouse faz no Mouse Look." }
P["actioncam.bindings.button1.value"]      = { "Botão esquerdo", "Ação do clique esquerdo com a câmera travada." }
P["actioncam.bindings.button2.value"]      = { "Botão direito", "Ação do clique direito com a câmera travada." }
P["actioncam.bindings.shiftbutton1.value"] = { "Shift + esquerdo", "Ação do Shift + clique esquerdo." }
P["actioncam.bindings.shiftbutton2.value"] = { "Shift + direito", "Ação do Shift + clique direito." }
P["o.actioncam.bindings.button1.value=ACTIONBUTTON1"]   = { "Barra 1, botão 1" }
P["o.actioncam.bindings.button1.value=STARTATTACK"]     = { "Atacar" }
P["o.actioncam.bindings.button1.value=TARGETMOUSEOVER"] = { "Alvo na mira" }
P["o.actioncam.bindings.button2.value=ACTIONBUTTON2"]     = { "Barra 1, botão 2" }
P["o.actioncam.bindings.button2.value=STARTATTACK"]       = { "Atacar" }
P["o.actioncam.bindings.button2.value=INTERACTMOUSEOVER"] = { "Interagir" }
P["o.actioncam.bindings.button2.value=CLEARTARGET"]       = { "Limpar alvo" }
P["o.actioncam.bindings.shiftbutton1.value=ACTIONBUTTON3"] = { "Barra 1, botão 3" }
P["o.actioncam.bindings.shiftbutton1.value=ACTIONBUTTON7"] = { "Barra 1, botão 7" }
P["o.actioncam.bindings.shiftbutton1.value="]              = { "Desativado" }
P["o.actioncam.bindings.shiftbutton2.value=ACTIONBUTTON4"] = { "Barra 1, botão 4" }
P["o.actioncam.bindings.shiftbutton2.value=ACTIONBUTTON8"] = { "Barra 1, botão 8" }
P["o.actioncam.bindings.shiftbutton2.value="]              = { "Desativado" }
P["sec.acAlly"]      = { "Aliados e suporte", "Ciclo de aliados para curar e ajudar." }
P["actioncam.allyCycle.showHud"]    = { "HUD do ciclo de aliados", "Mostra quem está selecionado ao ciclar aliados." }
P["actioncam.allyCycle.skipPlayer"] = { "Pular a si mesmo", "O ciclo não passa pelo seu personagem." }
P["actioncam.supportModeTintVignette"] = { "Vinheta no modo suporte", "Tinge as bordas da tela enquanto o modo suporte está ativo." }
P["sec.acRadial"]    = { "Menu radial", "Roda de consumíveis e atalhos." }
P["actioncam.radialEnabled"]   = { "Ativar menu radial", "Segure a tecla do menu radial para escolher consumíveis em roda." }
P["actioncam.radialBackdrop"] = { "Fundo do menu radial", "Desligado, a roda fica transparente: só os aros de ouro, os ícones e o centro, para ver o jogo por trás." }
P["actioncam.soundRadialMenu"] = { "Sons do menu radial", "Toca sons ao abrir e escolher." }
P["btn.radialConsumables"] = { "Consumíveis do menu radial", "Escolha quais poções, comidas e itens aparecem na roda.", "Configurar" }
P["btn.radialSpells"] = { "Habilidades do menu radial", "Escolha até oito habilidades (bênçãos, buffs, formas...) para a aba Habilidades da roda.", "Configurar" }
P["sec.acMaint"]     = { "Manutenção", "Voltar ao padrão." }
P["btn.acReset"]     = { "Restaurar Câmera Action", "Volta todas as opções da câmera action e as CVars de câmera do jogo ao padrão.", "Restaurar" }

-- Olho de Azaath ---------------------------------------------------------------
P["sec.olho"]        = { "Destaque de objetos", "Brilho em minérios, ervas, baús, objetos de missão e boias." }
P["btn.olhoStudio"]  = { "Estúdio do Olho de Azaath", "Prévia 3D, efeitos e cores do brilho (o mesmo que /olho).", "Abrir estúdio" }
P["olho.enabled"]    = { "Ativar Olho de Azaath", "Faz os objetos do mundo brilharem quando você se aproxima." }
P["olho.range"]      = { "Alcance", "Até que distância os objetos são destacados." }
P["olho.arc"]        = { "Direção", "Em que direção ao redor do personagem procurar objetos." }
P["o.olho.arc=0"]    = { "Bem à frente", "Só o que está diretamente na sua frente." }
P["o.olho.arc=1"]    = { "À frente", "Um cone largo à frente." }
P["o.olho.arc=2"]    = { "360 graus", "Em todas as direções." }
P["olho.glowOnly"]   = { "Só o brilho", "Mantém a placa padrão do jogo (ou de outro addon) e só adiciona o brilho." }
P["olho.exclusive"]  = { "Só alvos destacados", "Esconde as placas de objetos que não estão destacados." }
P["olho.silhouette"] = { "Atravessar o personagem", "O brilho aparece mesmo atrás do seu personagem (silhueta)." }
P["olho.hideInCombat"]   = { "Ocultar em combate", "Desliga o brilho enquanto você luta." }
P["olho.hideInInstance"] = { "Ocultar em instâncias", "Desliga o brilho em masmorras e raides." }

-- Avançado ---------------------------------------------------------------------
P["sec.blizzard"]    = { "Interface da Blizzard", "Quais quadros originais ficam escondidos." }
P["note.blizzard"]   = "Desligar um módulo na aba dele já restaura o quadro original da Blizzard automaticamente após recarregar. Use os interruptores abaixo apenas para controle manual direto (marcado = escondido)."
P["hideBlizzard.actionBars"]   = { "Esconder barras de ação", "Barra principal, XP/reputação e barras inferiores da Blizzard." }
P["hideBlizzard.playerFrame"]  = { "Esconder quadro do jogador", "Retrato e barras do jogador da Blizzard." }
P["hideBlizzard.targetFrame"]  = { "Esconder quadro do alvo", "Retrato e barras do alvo da Blizzard." }
P["hideBlizzard.petFrame"]     = { "Esconder quadro do pet", "Retrato, barras e felicidade do pet da Blizzard." }
P["hideBlizzard.minimap"]      = { "Esconder minimapa", "Minimapa da Blizzard (avisos de fila e correio continuam)." }
P["hideBlizzard.buffs"]        = { "Esconder buffs", "Buffs, debuffs e encantamentos de arma da Blizzard." }
P["hideBlizzard.questTracker"] = { "Esconder rastreador de missões", "Lista de missões da Blizzard." }
P["hideBlizzard.partyFrames"]  = { "Esconder quadros de grupo", "Quadros de grupo da Blizzard." }
P["sec.skins"]       = { "Tooltips, Caixas & Card de Item", "Card de item no estilo New World e visual AzaathUI em tooltips e janelas." }
P["sec.themeAccent"] = { "Cor de Destaque (Accent)", "Define a cor de destaque usada em controles ativos, realces, seletores e Modo de Edição." }
P["theme.useClassAccent"] = { "Usar cor da classe como destaque", "Usa automaticamente a cor da classe do personagem atual no lugar da cor personalizada." }
P["theme.accent"]         = { "Cor de destaque personalizada", "Clique na amostra para escolher a cor de destaque do painel e do editor." }
P["theme.font"]           = { "Fonte global da interface", "Fonte usada pelos painéis e textos registrados do addon." }
P["theme.fontSize"]       = { "Tamanho base da fonte", "Tamanho padrão usado ao aplicar a fonte global." }
P["theme.fontOutline"]    = { "Contorno dos textos", "Estilo de contorno/sombra aplicado pelos registros globais de texto." }
P["o.theme.fontOutline=NONE"]         = { "Sem contorno", "Texto limpo apenas com sombra leve." }
P["o.theme.fontOutline=OUTLINE"]      = { "Fino (Outline)", "Contorno fino de 1px para máxima leitura." }
P["o.theme.fontOutline=THICKOUTLINE"] = { "Grosso", "Contorno reforçado para números e títulos." }
P["o.theme.fontOutline=SHADOW"]       = { "Sombra", "Sem contorno, com sombra projetada." }
P["theme.statusbar"]      = { "Textura padrão de barras", "Textura aplicada às barras registradas pelo tema global." }
P["theme.panelHairline"]  = { "Borda dupla nítida (Hairline)", "Desenha uma linha interna preta de 1px nos painéis modernos para contraste máximo." }
P["btn.applyFontAll"]     = { "Aplicar fonte a tudo", "Propaga fonte, tamanho e contorno atuais para o chat, painéis e textos registrados.", "Aplicar agora" }
P["sec.skinPresets"]     = { "Predefinições de Skin (Conjunto Completo)", "Aplica um conjunto coordenado (quadros, barras, mochila, menu de utilidades, grupo, placas e tema) em um perfil próprio, sem apagar suas outras configurações. Depois você pode ajustar qualquer elemento individualmente." }
P["btn.presetModern"]     = { "Conjunto Azaath", "Cria e ativa o perfil 'Azaath' com HUD central, losango de XP, mochila Azaath, menu arcano e placas Azaath.", "Aplicar conjunto" }
P["btn.presetElegancy"]   = { "Conjunto Elegancy", "Cria e ativa o perfil 'Elegancy' com textura lisa, bordas 1px, cor de classe, barras alinhadas, tags limpas e mochila Elegancy.", "Aplicar conjunto" }
P["btn.presetBdo"]        = { "Conjunto Zerker (BDO)", "Cria e ativa o perfil 'Zerker' com HUD no canto superior esquerdo, placas Zerker, menu minimalista e mochila Azaath.", "Aplicar conjunto" }
P["btn.presetBlizzard"]   = { "Conjunto Blizzard", "Cria e ativa o perfil 'Blizzard' com barras clássicas, quadro estilo Blizzard, minimapa redondo e placas padrão do jogo.", "Aplicar conjunto" }

P["layoutContext"]            = { "Contexto de posições", "Permite guardar posições separadas no Modo de Edição para Solo, Grupo, Raide e PvP." }
P["o.layoutContext=auto"]     = { "Automático", "Alterna automaticamente entre Solo, Grupo, Raide e PvP." }
P["o.layoutContext=solo"]     = { "Solo", "Usa o conjunto de posições solo." }
P["o.layoutContext=party"]    = { "Grupo", "Usa o conjunto de posições para grupo de 5." }
P["o.layoutContext=raid"]     = { "Raide", "Usa o conjunto de posições para raide." }
P["o.layoutContext=pvp"]      = { "PvP", "Usa o conjunto de posições para campos de batalha/arena." }

P["sec.profileActive"]      = { "Seu Perfil", "Tudo o que você configura na tela fica salvo automaticamente no perfil em uso." }
P["note.profiles"]          = "Cada personagem usa o perfil escolhido abaixo. Sempre que você trocar de perfil, toda a interface volta exatamente para o jeito em que ele estava salvo da última vez."
P["profile.active"]         = { "Perfil em uso", "Escolha qual perfil carregar neste personagem." }
P["profile.new"]            = { "Criar um perfil novo", "Digite um nome (ex.: Tank, PvP, Alts) e clique em Criar. Ele começa copiando seu visual atual." }
P["btn.createProfile"]      = "Criar"
P["btn.profileReset"]       = { "Restaurar perfil atual ao padrão", "Devolve o perfil em uso para as configurações de fábrica.", "Resetar perfil" }

P["sec.profileCopy"]        = { "Copiar ou Apagar Outro Perfil", "Puxe ajustes de outro perfil salvo ou apague perfis que você não usa mais." }
P["note.profileCopy"]       = "Escolha de qual perfil copiar, se quer puxar tudo ou só uma área (ex.: apenas as barras) e clique em Aplicar cópia."
P["profile.modSource"]      = { "Copiar de qual perfil?", "Perfil de onde vêm as configurações." }
P["profile.modGroup"]       = { "O que copiar?", "Tudo de uma vez, ou apenas uma parte específica." }
P["btn.copyModule"]         = { "Aplicar cópia no perfil atual", "Traz o que foi selecionado acima para o perfil que você está usando agora.", "Aplicar cópia" }
P["profile.deleteSelect"]   = { "Apagar um perfil antigo", "Só é possível apagar perfis que não estão em uso agora." }
P["btn.profileDelete"]      = { "Apagar perfil selecionado", "Remove permanentemente o perfil escolhido acima.", "Apagar" }
P["o.profile.group=__all__"]    = "Tudo (perfil inteiro)"
P["o.profile.group=theme"]      = "Tema & Cores"
P["o.profile.group=unitframes"] = "Quadros & Castbar"
P["o.profile.group=actionbars"] = "Barras & Micro Menu"
P["o.profile.group=auras"]      = "Auras (Buffs/Debuffs)"
P["o.profile.group=nameplates"] = "Placas de Nome"
P["o.profile.group=chat"]       = "Chat"
P["o.profile.group=inventory"]  = "Inventário & Comércio"
P["o.profile.group=map"]        = "Mapa, Bússola & Missões"
P["o.profile.group=loot"]       = "Saque & Celebrações"
P["o.profile.group=movers"]     = "Posições da Tela"

P["sec.unitTags"]                 = { "Textos Customizados (Tags)", "Substitua os textos padrão por expressões entre colchetes. Deixe vazio para manter o padrão da skin." }
P["note.tags"]                    = "Tags principais: [name], [name:short], [name:medium], [classcolor], [health:cur], [health:current:short], [health:percent], [health:deficit], [health:current-percent], [healthcolor], [power:cur], [power:percent], [level], [smartlevel], [difficultycolor], [status], [target], [mouseover]. Ex.: [classcolor][name:medium] [difficultycolor][smartlevel]"
P["unitframes.player.healthTag"]  = { "Tag de vida do jogador", "Ex.: [health:current:short] ([health:percent]) — vazio mantém o padrão." }
P["unitframes.target.nameTag"]    = { "Tag de nome do alvo", "Ex.: [classcolor][name:medium] [difficultycolor][smartlevel] — vazio mantém o padrão." }
P["unitframes.target.healthTag"]  = { "Tag de vida do alvo", "Ex.: [health:current-percent] — vazio mantém o padrão." }
P["skins.tooltips"]  = { "Tooltips no estilo Azaath", "Tooltips escuras com a borda na cor da raridade do item." }
P["skins.popups"]    = { "Caixas e menus no estilo Azaath", "Caixas de confirmação e menus suspensos com o visual AzaathUI." }
P["skins.itemCard"]  = { "Card de item (New World)", "Ao passar o mouse num item: cabeçalho na cor da raridade, nível do item em destaque, efeitos com ícone e rodapé com vínculo, durabilidade e valor de venda." }
P["skins.itemCardSparks"] = { "Fagulhas no card", "Fagulhas subindo no cabeçalho; quanto mais raro o item, mais fagulhas." }
P["skins.itemCardScale"]  = { "Tamanho do card", "Escala do card de item." }

-- Primeiros Passos (Modules/Config/Setup.lua) ---------------------------------
P["sec.setup"]       = { "Primeiros Passos", "Assistente de configuração inicial." }
P["btn.setup"]       = { "Assistente de Configuração", "Escolhe módulo por módulo entre o visual do addon e o da Blizzard, a skin, as barras e a escala. Reabrir não apaga o resto das suas configurações. Atalho: /azaath setup.", "Abrir assistente" }
P["setup.title"]     = "Assistente de Configuração"
P["setup.subtitle"]  = "Módulos, câmera, mundo e janelas passo a passo"
P["setup.step.1"]    = "Boas-vindas"
P["setup.step.2"]    = "Visual & HUD"
P["setup.step.3"]    = "Módulos"
P["setup.step.4"]    = "Combate"
P["setup.step.5"]    = "Câmera & Ação"
P["setup.step.6"]    = "Mundo & Missões"
P["setup.step.7"]    = "Janelas & Saque"
P["setup.step.8"]    = "Conclusão"
P["setup.prevStep"]  = "<- Sessão Anterior"
P["setup.next"]      = "Próximo ->"
P["setup.skipStep"]  = "Pular esta sessão ->"
P["setup.skipStepTip"] = "Descarta alterações feitas apenas nesta sessão, mantém o restante e avança para a próxima etapa."
P["setup.cancel"]    = "Fechar assistente"
P["setup.skipTip"]   = "Fecha sem aplicar nada. Você pode reabrir quando quiser com /azaath setup ou /azaath tutorial."
P["setup.jumpFinish"] = "Ir direto para a Conclusão ->"
P["setup.finish"]    = "Concluir Configuração"
P["setup.applyReload"] = "Aplicar e Recarregar UI"
P["setup.applyReloadTip"] = "Grava todas as escolhas feitas e recarrega a interface para ativar as mudanças marcadas com losango laranja."
P["setup.pending"]   = "%d mudança(s) exigem recarregar"
P["setup.sessionBadge"] = "Sessão %d de %d"
P["setup.livePreview"]  = "Prévia Visual & Estado"
P["setup.quickAction"]  = "Atalho Rápido"
P["setup.testLive"]     = "Demonstrar na Tela Agora"
P["setup.guideTitle"]   = "Guia do Novo Jogador"
P["setup.clickToEdit"]  = "Clique para voltar a esta sessão e revisar ou ajustar."
P["setup.clickToJump"]  = "Clique para ir direto para esta sessão."
P["setup.status.done"]    = "Configurada"
P["setup.status.skipped"] = "Pulada"

P["setup.pill.skin"]    = "Skin da HUD"
P["setup.pill.bars"]    = "Barras"
P["setup.pill.scale"]   = "Escala"
P["setup.pill.reload"]  = "Pede Reload"
P["setup.pill.plates"]  = "Placas"
P["setup.pill.cast"]    = "Conjuração"
P["setup.pill.dmg"]     = "Dano"
P["setup.pill.aim"]     = "Mira"
P["setup.pill.radial"]  = "Menu Radial"
P["setup.pill.compass"] = "Bússola"
P["setup.pill.path"]    = "Magic Path"
P["setup.pill.olho"]    = "Olho de Azaath"
P["setup.pill.bag"]     = "Mochila (B)"
P["setup.pill.beam"]    = "Facho de Luz"
P["setup.pill.celeb"]   = "Celebração"

P["setup.test.cast"]   = "Testar Cast"
P["setup.test.plates"] = "Testar Placas"
P["setup.test.damage"] = "Testar Dano"
P["setup.test.feed"]   = "Testar Saque"
P["setup.test.beam"]   = "Testar Facho"
P["setup.test.celeb"]  = "Celebrar Loot"

P["setup.welcome.title"] = "Escolha seu ponto de partida"
P["setup.welcome.body"]  = "Selecione um estilo pronto e depois personalize, pule ou revise cada sessão do addon com calma."
P["setup.welcome.foot"]  = "Nada altera seu personagem até concluir na Sessão 8. Você pode voltar ou pular qualquer sessão a qualquer momento."
P["setup.mode.full"]     = { "Experiência Completa Azaath", "Ativa todos os 22 módulos da AzaathUI, Skin New Modern, Barras Minimalist, exploração guiada, saque estilizado e Câmera Action Clássica.", "Ideal para quem quer experimentar o pacote completo do addon logo no primeiro acesso." }
P["setup.mode.bdo"]      = { "Action RPG & Black Desert", "Visual Zerker no topo esquerdo com o centro livre, barras Minimalist, mira reticular ativa e Câmera & Física estilo Black Desert.", "Recomendado para quem busca combate ágil com câmera sobre o ombro e feedback de impacto." }
P["setup.mode.classic"]  = { "Clássico Aprimorado (Leve)", "Mantém barras, quadros e câmera clássicos da Blizzard, ligando só Mapa, Guia de Missões, Mochila 3D, Card New World, Olho e Saque.", "Ótimo se você já gosta do visual tradicional do WoW mas quer qualidade de vida moderna." }
P["setup.mode.custom"]   = { "Manter Atual & Personalizar", "Preserva todas as escolhas atuais deste personagem para você ajustar apenas o que quiser sessão por sessão.", "Use quando quiser revisar configurações específicas sem mudar seu setup atual." }
P["setup.recommended"] = "Recomendado"

P["setup.step2.title"] = "Visual, Skin & Escala da HUD"
P["setup.step2.desc"]  = "Defina o visual das barras e da barra de vida, o estilo da mochila e o tamanho geral da interface."
P["setup.step2.note"]  = "Passe o mouse em qualquer opção para ver o diagrama ao lado. Skins afetam apenas barras de ação e quadro de vida/XP."
P["setup.step3.title"] = "Módulos: AzaathUI ou Blizzard"
P["setup.step3.desc"]  = "Escolha módulo por módulo se deseja a interface AzaathUI ou o original da Blizzard."
P["setup.step4.title"] = "Placas, Conjuração & Combate"
P["setup.step4.desc"]  = "Configure placas sobre os inimigos (/azplates), espiral de cast, dano flutuante e assistente de rotação."
P["setup.step4.note"]  = "Use os botões 'Demonstrar na Tela Agora' à direita para ver cast, placas e dano ao vivo antes de continuar."
P["setup.step5.title"] = "Câmera Action, Mira & Física"
P["setup.step5.desc"]  = "Transforme a câmera com presets prontos, teclas rápidas (V/F/G), mira reticular, click cast e física."
P["setup.step5.note"]  = "Não se preocupe: todas as teclas continuam editáveis no painel /azaath > Câmera & Ação."
P["setup.step6.title"] = "Mundo, Bússola, Missões & Olho"
P["setup.step6.desc"]  = "Ative bússola superior, trilha dourada Magic Path, guia /lore, destaque /olho em objetos e diálogos com NPCs."
P["setup.step6.note"]  = "O Olho de Azaath destaca ervas, minérios, baús e objetos de missão automaticamente quando você se aproxima."
P["setup.step7.title"] = "Mochila, Leilão, Saque & Chat"
P["setup.step7.desc"]  = "Escolha como a mochila abre na tecla B, preços de leilão, facho de luz nos drops e celebrações."
P["setup.step7.note"]  = "Use os botões à direita para testar o feed de saque, o facho de luz nos corpos e a celebração de item raro."
P["setup.step8.title"] = "Tudo Pronto — Guia & Resumo"
P["setup.step8.desc"]  = "Confira os atalhos essenciais à esquerda ou clique em qualquer sessão à direita caso tenha esquecido algo."

P["setup.guide.1.title"] = "Como funciona este Tutorial"
P["setup.guide.1.body"]  = "O AzaathUI é modular: você decide quais partes da interface quer usar. Escolha um ponto de partida ao lado e avance pelas 7 sessões configuráveis."
P["setup.guide.1.hint"]  = "Dica: em todas as sessões você pode clicar em 'Pular esta sessão' para avançar sem alterar nada ou 'Sessão Anterior' para voltar."
P["setup.guide.2.title"] = "Escolhendo seu Visual Principal"
P["setup.guide.2.body"]  = "New Modern centraliza vida e XP em baixo; Minimalist deixa as barras ao lado da vida; Zerker libera o centro; Blizzard mantém o clássico."
P["setup.guide.2.hint"]  = "Dica: opções marcadas com o losango laranja pedem recarregar a interface (/reload) ao concluir o tutorial."
P["setup.guide.3.title"] = "22 Módulos Independentes"
P["setup.guide.3.body"]  = "Prefere o minimapa da AzaathUI com o chat da Blizzard, ou a mochila unificada com as barras clássicas? Cada linha permite alternar livremente."
P["setup.guide.3.hint"]  = "Passe o mouse em qualquer módulo à esquerda para ver onde ele aparece no jogo e seu atalho principal."
P["setup.guide.4.title"] = "Clareza durante o Combate"
P["setup.guide.4.body"]  = "Placas de nome mostram debuffs, cast inimigo e faixa de Execute. A espiral de conjuração central evita desviar os olhos da luta."
P["setup.guide.4.hint"]  = "Depois você pode abrir o editor visual completo de placas digitando /azplates no chat."
P["setup.guide.5.title"] = "Jogando como Action RPG"
P["setup.guide.5.body"]  = "Mouse Look trava a câmera no movimento do mouse sem segurar botão; a mira seleciona inimigos/objetos à frente e o Menu Radial (G) abre consumíveis."
P["setup.guide.5.hint"]  = "Dica para iniciantes: ative a Câmera Action Clássica e aperte V quando quiser usar o cursor normal."
P["setup.guide.6.title"] = "Exploração & Missões sem Perder Tempo"
P["setup.guide.6.body"]  = "A Bússola no topo aponta o objetivo atual, o Magic Path traça o caminho dourado até a missão e o guia /lore sugere rotas e masmorras."
P["setup.guide.6.hint"]  = "Personalize as cores e efeitos 3D de ervas, minérios e baús a qualquer hora digitando /olho."
P["setup.guide.7.title"] = "Inventário 3D & Saque Memorável"
P["setup.guide.7.body"]  = "Ao abrir a mochila (tecla B), o modo Câmera exibe seu personagem em 3D junto aos equipamentos e bolsas. Itens raros ganham fachos de luz e alertas."
P["setup.guide.7.hint"]  = "Passe o mouse sobre qualquer item para abrir o Card estilo New World com raridade, ilvl e preços de leilão."

P["setup.allAddon"]  = { "Todos Azaath", "Marca todos os 22 módulos com o visual AzaathUI." }
P["setup.allBlizz"]  = { "Todos Blizzard", "Marca todos os 22 módulos para usar o padrão da Blizzard." }
P["setup.count"]     = "%d de %d módulos no visual AzaathUI"
P["setup.addon"]     = "Azaath"
P["setup.blizz"]     = "Blizzard"
P["setup.state.addon"] = "Ativo no momento: visual AzaathUI"
P["setup.state.blizz"] = "Ativo no momento: original da Blizzard"

P["setup.m.actionbars"]   = { "Barras de Ação", "Barras principais, extras, postura e pet estilizadas." }
P["setup.m.player"]       = { "Quadro do Jogador", "Vida, recurso, nível e retrato do seu personagem." }
P["setup.m.target"]       = { "Quadro do Alvo", "Vida, nome, nível e status do alvo selecionado." }
P["setup.m.pet"]          = { "Quadro do Pet", "Vida, mana e barra de felicidade do seu pet." }
P["setup.m.party"]        = { "Quadros de Grupo", "Membros do grupo à esquerda com vida e classe." }
P["setup.m.auras"]        = { "Bônus e Penalidades", "Buffs, debuffs e encantamentos de arma do jogador." }
P["setup.m.castbar"]      = { "Conjuração", "Espiral ou barra do jogador e barra de cast do alvo." }
P["setup.m.nameplates"]   = { "Placas de Nome", "Barras sobre os inimigos com cast, auras e execute." }
P["setup.m.combattext"]   = { "Dano Flutuante", "Números animados de dano, cura e críticos." }
P["setup.m.minimap"]      = { "Minimapa", "Minimapa Azaath com coordenadas, relógio e botões." }
P["setup.m.worldmap"]     = { "Mapa-múndi", "Mapa próprio da AzaathUI na tecla M com rotas e zonas." }
P["setup.m.questtracker"] = { "Rastreador de Missões", "Lista elegante de objetivos e missões na tela." }
P["setup.m.inventory"]    = { "Mochila Unificada", "Inventário único na tecla B com filtros e abas." }
P["setup.m.character"]    = { "Personagem 3D", "Modelo 3D com os espaços de equipamento integrados." }
P["setup.m.sheet"]        = { "Santuário (Ficha)", "Ficha da tecla C: atributos, perícias, reputação e Grimório." }
P["setup.m.talents"]      = { "Crisol de Talentos", "Árvores de talento redesenhadas com prévia de build." }
P["setup.m.spellbook"]    = { "Livro de Magias", "Grimório da AzaathUI no lugar do livro de feitiços." }
P["setup.m.professions"]  = { "Mesa do Artesão", "Janela estilizada de profissões e receitas." }
P["setup.m.dialog"]       = { "Diálogos Cinematográficos", "Conversas com NPCs e missões com atalhos numéricos." }
P["setup.m.loot"]         = { "Janela de Saque", "Janela própria de loot e rolagens em grupo." }
P["setup.m.merchant"]     = { "Mercadores", "Janela limpa de compra, venda e reparo automático." }
P["setup.m.chat"]         = { "Chat", "Janela de conversa limpa, transparente e estilizada." }

P["setup.h.actionbars"]   = "Substitui as barras na base da tela e organiza postura/pet."
P["setup.h.player"]       = "Segue automaticamente a Skin escolhida na Sessão 2."
P["setup.h.target"]       = "Mostra barras, conjuração e debuffs importantes do alvo."
P["setup.h.pet"]          = "Exibe felicidade e vida do pet perto do jogador."
P["setup.h.party"]        = "Organiza até 4 aliados com cores de classe e alertas."
P["setup.h.auras"]        = "Buffs e debuffs ficam livres para arrastar em qualquer skin."
P["setup.h.nameplates"]   = "Use /azplates depois para editar cores, auras e perfis."
P["setup.h.castbar"]      = "Mostra sua conjuração no centro (espiral ou barra) e a do alvo."
P["setup.h.combattext"]   = "Substitui ou complementa os números padrão de dano do jogo."
P["setup.h.minimap"]      = "Agrupa ícones de addons e mostra coordenadas exatas."
P["setup.h.worldmap"]     = "Aperte M para abrir o mapa próprio com áreas inexploradas."
P["setup.h.questtracker"] = "Combina com o guia /lore e com a trilha Magic Path."
P["setup.h.inventory"]    = "Aperte B para abrir todas as bolsas juntas em um painel."
P["setup.h.character"]    = "Exibe seu personagem 3D ao abrir a mochila ou equipamentos."
P["setup.h.sheet"]        = "Aperte C para abrir o Santuário com estatísticas completas."
P["setup.h.talents"]      = "Aperte N para planejar e aplicar talentos no Crisol."
P["setup.h.spellbook"]    = "Aperte P para navegar por especialização e magias no Grimório."
P["setup.h.professions"]  = "Aperte K ou abra uma profissão para ver a Mesa do Artesão."
P["setup.h.dialog"]       = "Use 1-9 para escolher respostas e Barra de Espaço para avançar."
P["setup.h.merchant"]     = "Facilita vender lixo cinza e reparar equipamentos ao falar com NPCs."
P["setup.h.loot"]         = "Mostra todos os itens saqueados sem ocupar o cursor."
P["setup.h.chat"]         = "Ativa rolagem pela roda do mouse e visual limpo na conversa."

P["setup.camPreset"] = { "Estilo da câmera", "Desligada mantém a câmera do jogo. Clássica liga a Câmera Action padrão." }
P["o.setup.camPreset=off"]     = { "Desligada", "Câmera e cursor normais do jogo." }
P["o.setup.camPreset=classic"] = { "Clássica", "Câmera Action com os valores padrão do addon." }
P["setup.why.cam"]   = "Escolha um estilo de câmera (diferente de Desligada) para ativar."
P["setup.sum.features"] = "Recursos ligados"
P["setup.sum.camera"] = "Câmera Action"
P["setup.tips"]      = "Comandos & Teclas Essenciais"
P["setup.summary"]   = "Resumo por Sessão (clique para revisar)"
P["setup.tip.1"]     = "Abre o menu completo (/azaath) com todas as configurações."
P["setup.tip.2"]     = "Modo de Edição: arraste e redimensione cada quadro na tela."
P["setup.tip.3"]     = "Reabre este tutorial passo a passo quando quiser."
P["setup.tip.5"]     = "Abre o Estúdio 3D do Olho de Azaath (coleta e brilho)."
P["setup.tip.7"]     = "Abre o Designer Visual completo de Placas de Nome."
P["setup.tip.8"]     = "Abre o Guia de Missões, Rotas de Up e Masmorras."
P["setup.tip.9"]     = "Santuário (C), Mochila 3D (B) e Mapa-múndi Azaath (M)."
P["setup.tip.10"]    = "Alternar Mouse Look (definida por você), Interagir (F) e Menu Radial (G)."
P["setup.where"]     = "Para reabrir este tutorial depois: digite /azaath setup ou /azaath tutorial, ou clique em Assistente no topo do /azaath."
P["setup.sum.addon"] = "Módulos do addon"
P["setup.sum.blizz"] = "Módulos da Blizzard"
P["setup.sum.reload"] = "Recarregar a interface"
P["setup.sum.reloadN"] = "%d mudança(s) serão aplicadas após recarregar a interface"
P["setup.sum.none"]  = "Nenhuma mudança exige recarregar — aplica tudo na hora!"
P["setup.msg.combat"] = "o assistente abre assim que você sair do combate."
P["setup.msg.done"]  = "assistente concluído! Reabra quando quiser com |cffe3c78b/azaath setup|r."
P["setup.msg.hint"]  = "assistente de configuração completo em |cffe3c78b/azaath setup|r."

-- Passo 3 (DataTexts, Tooltip, Comportamento das Barras, Filtros/AuraWatch, Conjuração, Mochila e Chat)
P["sec.datatexts"]   = { "Faixa de Informações (DataTexts)", "Barra discreta e clicável com ouro, bolsas, durabilidade, nível de item, latência/FPS, relógio, amigos, guilda e coordenadas." }
P["datatexts.enabled"]  = { "Ativar faixa de informações", "Exibe a faixa configurável de informações na tela (movível no Modo de Edição)." }
P["datatexts.backdrop"] = { "Fundo e moldura", "Mostra painel escuro com borda hairline atrás dos indicadores." }
P["datatexts.width"]    = { "Largura da faixa", "Largura total da faixa de informações em pixels." }
P["datatexts.height"]   = { "Altura da faixa", "Altura da faixa de informações em pixels." }
P["datatexts.scale"]    = { "Escala da faixa", "Multiplicador de tamanho da faixa de informações." }
P["datatexts.slot1"]    = { "Espaço 1", "Informação exibida na 1ª posição da faixa." }
P["datatexts.slot2"]    = { "Espaço 2", "Informação exibida na 2ª posição da faixa." }
P["datatexts.slot3"]    = { "Espaço 3", "Informação exibida na 3ª posição da faixa." }
P["datatexts.slot4"]    = { "Espaço 4", "Informação exibida na 4ª posição da faixa." }
P["datatexts.slot5"]    = { "Espaço 5", "Informação exibida na 5ª posição da faixa." }
P["datatexts.slot6"]    = { "Espaço 6", "Informação exibida na 6ª posição da faixa." }

P["sec.tooltip"]     = { "Tooltip Inteligente", "Enriquece as dicas de unidades com cor de classe, guilda, função, montaria, alvo e posição configurável." }
P["tooltip.enabled"]         = { "Ativar tooltip aprimorado", "Adiciona informações extras e controle de âncora ao GameTooltip." }
P["tooltip.hideInCombat"]    = { "Ocultar em combate", "Esconde o tooltip durante o combate (segure Shift para mostrar temporariamente)." }
P["tooltip.anchorMode"]      = { "Posição do tooltip", "Onde o tooltip aparece ao passar o mouse em unidades e objetos." }
P["o.tooltip.anchorMode=default"] = { "Padrão do jogo", "Mantém o canto padrão da interface." }
P["o.tooltip.anchorMode=cursor"]  = { "Seguir cursor", "Acompanha o ponteiro do mouse." }
P["o.tooltip.anchorMode=mover"]   = { "Âncora livre", "Fixa na posição definida pelo Modo de Edição (/azaath edit)." }
P["tooltip.classColorNames"] = { "Cor da classe no nome", "Colore o nome de jogadores pela classe e NPCs pela reação." }
P["tooltip.targetInfo"]      = { "Mostrar alvo da unidade", "Exibe a linha 'Alvo: <Nome>' colorida dentro do tooltip." }
P["tooltip.guildRanks"]      = { "Guilda e cargo", "Exibe nome da guilda e cargo do jogador." }
P["tooltip.role"]            = { "Função no grupo", "Mostra Tanque, Curandeiro ou Dano quando atribuído." }
P["tooltip.npcID"]           = { "Mostrar NPC ID", "Exibe o ID numérico da criatura ou veículo." }
P["tooltip.mount"]           = { "Mostrar montaria", "Exibe em qual montaria o jogador inspecionado está." }
P["tooltip.healthText"]      = { "Vida na barra do tooltip", "Mostra vida atual/máxima e porcentagem sobre a barra do tooltip." }
P["tooltip.scale"]           = { "Escala do tooltip", "Tamanho geral da janela de dica do jogo." }

P["sec.barBehavior"] = { "Cores de Estado, Fade & Textos das Barras", "Feedback visual estilo Elegancy para alcance, recurso, recarga, fade fora de combate e tipografia." }
P["actionbars.colors.desaturateCooldown"] = { "Cinza em recarga", "Deixa o ícone em preto e branco enquanto a habilidade está em cooldown." }
P["actionbars.fade.mouseover"]            = { "Mostrar ao passar o mouse", "Ao reduzir a opacidade fora de combate, revela as barras ao passar o cursor." }
P["actionbars.text.showMacroText"]        = { "Mostrar nome de macros", "Exibe ou oculta o título das macros nos botões das barras." }
P["actionbars.fade.oocAlpha"]             = { "Opacidade fora de combate", "Transparência das barras fora de combate (1.00 = sempre 100% visível)." }
P["actionbars.colors.noRange"]            = { "Cor fora de alcance", "Tonalidade do botão quando o alvo está longe demais." }
P["actionbars.colors.noPower"]            = { "Cor sem mana/raiva/energia", "Tonalidade do botão quando falta recurso para conjurar." }
P["actionbars.colors.notUsable"]          = { "Cor indisponível", "Tonalidade do botão quando a habilidade não pode ser usada agora." }
P["actionbars.text.hotkeyPos"]            = { "Posição do atalho", "Canto do botão onde a tecla de atalho é desenhada." }
P["o.actionbars.text.hotkeyPos=TOPRIGHT"]    = { "Superior direito", "Posição clássica no topo à direita." }
P["o.actionbars.text.hotkeyPos=TOPLEFT"]     = { "Superior esquerdo", "Posição no topo à esquerda." }
P["o.actionbars.text.hotkeyPos=BOTTOMRIGHT"] = { "Inferior direito", "Posição na base à direita." }
P["actionbars.text.hotkeyFontSize"]       = { "Fonte do atalho", "Tamanho da letra da tecla de atalho nos botões." }
P["actionbars.text.countFontSize"]        = { "Fonte de cargas/itens", "Tamanho do contador de cargas ou munições nos botões." }

P["auras.filters.allow"]  = { "Auras permitidas (lista)", "Nomes ou IDs separados por vírgula. Se preenchido, mostra apenas estes buffs/debuffs (além dos não filtrados)." }
P["auras.filters.block"]  = { "Auras bloqueadas (lista)", "Nomes ou IDs separados por vírgula para ocultar sempre nos quadros de aura." }
P["aurawatch.enabled"]    = { "Ativar AuraWatch da classe", "Exibe ícones compactos para buffs e defensivos importantes da sua classe." }
P["aurawatch.showMissing"] = { "Avisar buff faltando", "Mostra em cinza pulsante quando um buff de manutenção da classe não está ativo." }
P["aurawatch.size"]       = { "Tamanho dos ícones (AuraWatch)", "Lado de cada ícone do AuraWatch em pixels." }
P["aurawatch.spacing"]    = { "Espaçamento (AuraWatch)", "Distância entre os ícones do AuraWatch." }
P["aurawatch.scale"]      = { "Escala (AuraWatch)", "Multiplicador de tamanho do conjunto AuraWatch." }

P["castbar.player.ticks"]    = { "Marcas de ticks (Jogador)", "Mostra divisórias de ticks nas magias canalizadas (só no estilo barra)." }
P["castbar.player.showIcon"] = { "Ícone da magia (Jogador)", "Exibe ou oculta o ícone da magia conjurada." }
P["castbar.player.hideName"] = { "Ocultar nome (Jogador)", "Esconde o nome da magia e deixa apenas barra/espiral e tempo." }
P["castbar.player.format"]   = { "Formato do tempo (Jogador)", "Como o contador de tempo é exibido durante a conjuração." }
P["o.castbar.player.format=REMAINING"]   = { "Restante", "Mostra quanto tempo falta (ex: 1.4)." }
P["o.castbar.player.format=CURRENT"]     = { "Decorrido", "Mostra o tempo já conjurado (ex: 0.6)." }
P["o.castbar.player.format=CURRENT_MAX"] = { "Atual / Total", "Mostra decorrido e duração total (ex: 0.6 / 2.0)." }
P["o.castbar.player.format=PERCENT"]     = { "Porcentagem", "Mostra o progresso de 0% a 100%." }
P["castbar.player.holdTime"] = { "Pausa ao concluir (Jogador)", "Tempo que a barra/espiral permanece visível após concluir ou interromper." }
P["castbar.target.ticks"]    = { "Marcas de ticks (Alvo)", "Mostra divisórias de ticks nas canalizações do alvo." }
P["castbar.target.showIcon"] = { "Ícone da magia (Alvo)", "Exibe ou oculta o ícone da magia do alvo." }
P["castbar.target.hideName"] = { "Ocultar nome (Alvo)", "Esconde o nome da magia conjurada pelo alvo." }
P["castbar.target.format"]   = { "Formato do tempo (Alvo)", "Como o contador de tempo da barra do alvo é exibido." }
P["o.castbar.target.format=REMAINING"]   = { "Restante", "Mostra quanto tempo falta." }
P["o.castbar.target.format=CURRENT"]     = { "Decorrido", "Mostra o tempo já conjurado." }
P["o.castbar.target.format=CURRENT_MAX"] = { "Atual / Total", "Mostra decorrido e duração total." }
P["o.castbar.target.format=PERCENT"]     = { "Porcentagem", "Mostra o progresso em porcentagem." }
P["castbar.target.holdTime"] = { "Pausa ao concluir (Alvo)", "Tempo que a barra do alvo permanece após concluir ou falhar." }

P["inventory.showUpgrade"]  = { "Seta de upgrade (ilvl)", "Exibe seta verde quando um item na bolsa tem ilvl maior que o equipado." }
P["inventory.autoOpen"]     = { "Abrir/fechar com NPCs", "Abre e fecha a mochila automaticamente com mercador, banco, correio e leilão." }

P["chat.urlLinks"]      = { "Links clicáveis (URL)", "Transforma endereços http/www no chat em links clicáveis para copiar." }
P["chat.shortChannels"] = { "Canais abreviados", "Encurta nomes de canais no chat ([G], [P], [R], [1])." }
P["chat.saveHistory"]   = { "Salvar histórico do chat", "Restaura as últimas mensagens do chat automaticamente após /reload." }
P["chat.keywordSound"]  = { "Som em palavra-chave", "Toca um alerta discreto quando alguma palavra-chave configurada aparece." }
P["chat.keywords"]      = { "Palavras-chave de alerta", "Palavras separadas por vírgula para destacar e alertar no chat (ex: seu nick, raid)." }

--==============================================================================
-- ENGLISH
--==============================================================================
local E = enUS

E["ui.title"]        = "AzaathUI"
E["ui.subtitle"]     = "Settings"
E["ui.editMode"]     = "Edit Mode"
E["ui.editModeTip"]  = { "Edit Mode", "Closes this panel and shows handles on every interface element: drag to move, pull the corner to resize, use the mouse wheel to scale and click for fine tuning." }
E["ui.wizardBtn"]    = "Tutorial"
E["ui.wizardTip"]    = { "Illustrated tutorial", "Opens the tutorial (/azaath tutorial): a tour of every sheet tab, action bars, nameplates, unit frames and bags, with real screenshots and live preview." }
E["ui.close"]        = "Close"
E["ui.search"]       = "Search settings..."
E["ui.noResults"]    = "No settings found for \"%s\"."
E["ui.pending"]      = "Some changes only take effect after reloading."
E["ui.reloadNow"]    = "Reload now"
E["ui.legendReload"] = "Requires a UI reload (/reload)"
E["ui.legendHelp"]   = "Hover any setting to read its full explanation"
E["ui.resetSection"] = "Reset section"
E["ui.resetSectionTip"] = { "Reset section", "Restores every setting in this section to its default value. Asks for confirmation first." }
E["ui.default"]      = "Default: %s"
E["ui.rangeTip"]     = "Range: %s to %s · step %s"
E["ui.resetRowTip"]  = "Reset this setting to default"
E["ui.searchUnavailable"] = "unavailable now"
E["ui.on"]           = "On"
E["ui.off"]          = "Off"
E["ui.reloadTip"]    = "Takes effect after reloading the interface."
E["ui.needs"]        = "Available when enabled: %s"
E["ui.wheelTip"]     = "Drag the diamond, use - and + for one step or click the number to type a value."
E["ui.stubInfo"]     = "Settings live in their own window. Shortcuts: /azaath and /azaath edit"
E["ui.stubOpen"]     = "Open settings"
E["ui.stubEdit"]     = "Edit Mode"
E["ui.langShort.ptBR"] = "PT"
E["ui.langShort.enUS"] = "EN"
E["ui.langTip"]      = { "Addon language", "Switches AzaathUI's language instantly. The choice is saved; use General & Modules > Language to follow the game client again." }
E["ui.keyPress"]     = "Press a key..."
E["ui.keyNone"]      = "Unbound"
E["ui.keyClearTip"]  = "Unbind key"
E["ui.geoDrawerTitle"] = "Sizing & Screen Position"
E["ui.geoDrawerTip"]   = "Expand to fine-tune width, height, spacing and exact coordinates, or click Move on Screen to drag visually."
E["ui.geoDrawerOpen"]   = "collapse"
E["ui.geoDrawerClosed"] = "expand"
E["ui.moveOnScreen"]    = "Move on Screen"
E["mod.state.azaath"]   = "Active: AzaathUI Look"
E["mod.state.blizz"]    = "Active: Blizzard Default"

E["pop.skin"]      = "The skin switches the whole theme (bars, frames, party, bag, nameplates, menu, map and tracker) and is only complete after reloading the interface.\nReload now?"
E["pop.bars"]      = "The bar layout changes the button shapes and is only complete after reloading the interface.\nReload now?"
E["pop.bag"]       = "The bag look is only rebuilt after reloading the interface.\nReload now?"
E["pop.style"]     = "This appearance choice is only complete after reloading the interface.\nReload now?"
E["pop.reset"]     = "Restore ALL AzaathUI settings of this character to their defaults?\nThe interface will reload."
E["pop.resetElements"] = "Restore the position and size of every element to the default?"
E["pop.section"]   = "Restore the defaults of the \"%s\" section?"
E["pop.profileReset"]  = "Reset the active profile to factory defaults?"
E["pop.profileCopy"]   = "Replace all settings in the active profile with \"%s\"?"
E["pop.profileDelete"] = "Permanently delete the profile \"%s\"?"
E["pop.reloadNow"] = "Reload"
E["pop.later"]     = "Later"
E["pop.yes"]       = "Yes"
E["pop.no"]        = "No"
E["msg.sectionReset"] = "Section \"%s\" restored."

E["why.bdo"]       = "Only applies to the Zerker skin."
E["why.notBdo"]    = "With the Zerker skin, the frame size is adjusted using scale only."
E["why.xpAuto"]    = "Turn off automatic width to set a fixed width."
E["why.ring"]      = "Only applies to the Circular style."
E["why.bar"]       = "Only applies to the Horizontal bar style."
E["why.blizzBars"] = "Only applies to the Blizzard layout."
E["why.blizzSkin"] = "Only applies to the Blizzard skin."

-- Macro-Domains (top bar)
E["domain.core"]   = { "Panel & Theme", "Scale, language, active modules, skins and overall look." }
E["domain.hud"]    = { "Combat & HUD", "Nameplates, action bars, unit frames, auras, damage and casts." }
E["domain.camera"] = { "Camera & Action", "Action Camera, aim, click casting, radial wheel and keys." }
E["domain.world"]  = { "World & Questing", "World map, minimap, compass, quest tracker, Eye of Azaath and NPCs." }
E["domain.social"] = { "Bags, Loot & Chat", "Bags, 3D character, auction, loot, celebrations and chat." }

-- Tabs (2nd level: modules per domain; 3rd item = short card subtitle)
E["page.general"]      = { "General & Modules", "Visual editor, setup wizard, global scale, language and Azaath/Blizzard module hub.", "Scale & Azaath/Blizzard modules" }
E["page.appearance"]   = { "Visual & Theme", "Main HUD skin, active theme settings, tooltips and Item Card.", "HUD skin, tooltips & Item Card" }
E["page.profiles"]     = { "Profiles", "Choose which profile to use, create new profiles and copy settings between characters.", "Switch, create & copy profiles" }
E["page.nameplates"]   = { "Nameplates", "Visual Designer (/azplates), plate styles, cast bar, combo points and NPCs.", "Designer /azplates, styles & aura" }
E["page.actionbars"]   = { "Bars & Micro Menu", "Action bar layout, stance, pet, keybinds and utility micro menu.", "Action bars, pet & micro menu" }
E["page.unitframes"]   = { "Player, Target & Party", "Unit frames, player buffs/debuffs, pet, target, party, XP and ammo.", "Frames, auras, pet, party & XP" }
E["page.combat"]       = { "Combat & Casting", "Player cast spiral/bar, target cast bar, object ring, floating damage and rotation.", "Casts, object ring & damage" }
E["page.actioncam"]    = { "Action Camera & Aim", "Mouse Look, shoulder, crosshair, reticle and soft target.", "Shoulder, aim & Mouse Look" }
E["page.actioncombat"] = { "Action, Target & Radial", "Click casting, reticle targeting, consumable radial wheel and ally cycle.", "Target, click cast & radial" }
E["page.ackeys"]       = { "Action Keybinds", "Bindings for Mouse Look, radial menu, free camera and ally cycling in one place.", "Aim, radial & cycle bindings" }
E["page.map"]          = { "Map, Compass & Quests", "Top compass, minimap, world map, quest guide (/lore) and tracker.", "Compass, map, quests & guide" }
E["page.olho"]         = { "Eye of Azaath", "3D Studio (/olho), world object glow, range and visibility filters.", "3D Studio & world highlight" }
E["page.npc"]          = { "NPCs & Dialogs", "Cinematic NPC conversations, dialog camera and merchant window.", "Cinematic dialogs & merchants" }
E["page.inventory"]    = { "Inventory, Auction & Chat", "Bags, 3D character, sheet, talents, spellbook, professions, auction and chat.", "Bags, sheet, auction & chat" }
E["page.loot"]         = { "Loot & Celebrations", "Loot window, alerts, group rolls, loot beams and celebrations.", "Loot, rolls, beams & alerts" }

E["hero.general"]   = { "Visual Interface Customization", "Drag and resize HUD elements directly on screen, open the setup wizard or restore default element positions." }
E["hero.plates"]    = { "Nameplates Visual Designer", "Full interactive editor with live preview: customize auras, execute threshold, threat colors, casts, profiles and import/export." }
E["hero.lore"]      = { "Quest Guide & Routes (/lore)", "Open the interactive quest guide, leveling routes and dungeon suggestions with reward previews." }
E["hero.olho"]      = { "Eye of Azaath Studio", "Live 3D preview to customize visual effects, colors per object type (herbs, ore, chests, quests) and minimap icons." }

-- Module Hub (AzaathUI vs Blizzard)
E["sec.moduleHub"]  = { "Module Hub (AzaathUI / Blizzard)", "Toggle any AzaathUI module in 1 click. Turning one off restores Blizzard's original frame after reload." }
E["mod.actionbars"]   = { "Action Bars", "Main, extra, stance and pet bars in AzaathUI style." }
E["mod.player"]       = { "Player Frame", "Your character's health, resource, level and portrait." }
E["mod.target"]       = { "Target Frame", "Health, resource, cast and auras for your target." }
E["mod.pet"]          = { "Pet Frame", "Health, mana and happiness indicator for your pet." }
E["mod.party"]        = { "Party Frames", "Group members on the left with health, resource and status." }
E["mod.auras"]        = { "Buffs & Debuffs", "Player buffs, debuffs and weapon enchants." }
E["mod.nameplates"]   = { "Nameplates", "Enemy overhead bars with auras, casts, execute and threat." }
E["mod.castbar"]      = { "Cast Bars", "Player cast spiral/bar and target cast bar." }
E["mod.combattext"]   = { "Floating Damage", "Animated damage, healing and critical numbers." }
E["mod.minimap"]      = { "Minimap", "Azaath minimap with coordinates, clock and neat buttons." }
E["mod.worldmap"]     = { "World Map", "AzaathUI's custom world map on the M key with routes and areas." }
E["mod.questtracker"] = { "Quest Tracker", "Sleek on-screen quest and objective list." }
E["mod.inventory"]    = { "Unified Bag", "One-bag inventory on the B key with tabs, filters and gear." }
E["mod.character"]    = { "3D Character", "3D model integrated with your equipment slots." }
E["mod.sheet"]        = { "Sanctuary (Sheet)", "C key sheet with stats, skills, reputation and Grimoire." }
E["mod.talents"]      = { "Talent Crucible", "Redesigned talent trees with build preview." }
E["mod.spellbook"]    = { "Spellbook Grimoire", "Styled spellbook replacing the default window." }
E["mod.professions"]  = { "Artisan's Table", "Styled professions, recipes and crafting reagents window." }
E["mod.dialog"]       = { "Cinematic Dialogs", "NPC and quest conversations with focus and quick keys." }
E["mod.merchant"]     = { "Merchants", "Styled vendor buy, sell and repair window." }
E["mod.loot"]         = { "Loot & Rolls", "Loot frame, group roll bars, loot beams and alerts." }
E["mod.chat"]         = { "Chat", "Clean, transparent, styled chat window." }

-- Consolidated sections of the new menu
E["sec.playerAuras"]     = { "Player Buffs & Debuffs", "Visibility, position and look of player buffs and debuffs." }
E["sec.petAmmo"]         = { "Pet, Ammo & Quiver", "Pet frame, happiness bar and arrow/bullet counter." }
E["sec.castBars"]        = { "Cast Bars (Player & Target)", "Player cast spiral/bar and target cast bar." }
E["sec.acClickRadial"]   = { "Click Casting & Radial Menu", "Hover/click casting and the consumable & ability wheel." }
E["sec.compassMinimap"]  = { "Compass & Minimap", "Top directional compass and minimap with icons and tracking." }
E["sec.questTrackerNav"] = { "Tracker, Quests & Navigation", "On-screen objectives, quest guide (/lore) and world waypointer." }

E["sec.language"]    = { "Language", "Choose the language for the entire addon." }
E["config.lang"]     = { "Addon language", "Automatic follows the game client language. Picking Português or English locks the addon language regardless of the client." }
E["o.config.lang=auto"] = { "Automatic", "Follows the client (Portuguese on a ptBR client, English otherwise)." }
E["o.config.lang=ptBR"] = { "Português", "Addon always in Portuguese." }
E["o.config.lang=enUS"] = { "English", "Addon always in English." }
E["sec.interface"]   = { "Interface", "Visibility and overall size." }
E["enabled"]         = { "Show the AzaathUI interface", "Hides or shows every AzaathUI element at once (same as /azaath toggle). Handy for screenshots or comparing with the default UI." }
E["scale"]           = { "Global HUD scale", "Multiplies the size of every AzaathUI element. Increase on large or 4K screens; decrease on small screens to free up space." }
E["config.scale"]    = { "Settings panel size", "Makes only this settings window bigger or smaller. Does not affect the game." }
E["sec.layout"]      = { "Positions and sizes", "Move and resize elements right on the screen." }
E["note.editMode"]   = "In Edit Mode you drag any element, pull its corner to resize, use the mouse wheel to change scale and click to open the Inspector for fine tuning. Shortcut: /azaath edit."
E["btn.editMode"]    = { "Visual Edit Mode", "Shows handles over every element so you can move and resize them with the mouse.", "Open editor" }
E["btn.resetElements"] = { "Factory positions", "Restores the position and size of every element. Other settings are kept.", "Restore" }
E["sec.maintenance"] = { "Maintenance", "Reload and restore." }
E["btn.reload"]      = { "Reload the interface", "Applies changes marked with the orange diamond (same as /reload).", "Reload" }
E["btn.factoryReset"] = { "Restore factory defaults", "Erases ALL AzaathUI settings and reloads. Use it if something looks wrong and you want a fresh start.", "Restore all" }

E["sec.skin"]        = { "Skin (full theme)", "Changing the skin also switches action bars, unit frames, party, bag, menu, minimap, map, tracker and nameplates." }
E["skin"]            = { "Azaath UI skin", "Switches the whole theme between Azaath, Elegancy (minimal), Zerker or Blizzard, applying each part's matching style. Reloads on change." }
E["o.skin=modern"]   = { "Azaath", "Resource and health at the bottom center, level diamond and XP below health." }
E["o.skin=elegancy"] = { "Elegancy", "Full dark pixel-clean skin (1px borders, flat bars across action bars, unit frames, bags, chat, nameplates, minimap, map and tracker)." }
E["unitframes.style"] = { "Unit frame style", "Lets you pick Azaath or Elegancy player/target frames independently from the main skin. Reloads on change." }
E["o.unitframes.style=auto"]     = { "Follow the skin", "Uses the frame style matching the active skin." }
E["o.unitframes.style=azaath"]   = { "Azaath", "Central bars with level diamond and XP bar." }
E["o.unitframes.style=elegancy"] = { "Elegancy", "Minimal 1px hairline boxes with subtle 3D portrait and clean tags." }
E["o.skin=blizzard"] = { "Blizzard", "Azaath's faithful replica of Blizzard's player frame (with Paladin portrait border) and default target frame." }
E["o.skin=bdo"]      = { "Zerker", "Frame at the top left: level diamond with XP around its edge, red health and arrow resource. Bars and buffs stay free." }
E["sec.zerker"]      = { "Zerker frame", "Settings for the Zerker skin frame." }
E["bdo.scale"]       = { "Frame scale", "Size of the Zerker frame at the top left." }
E["bdo.offsetX"]     = { "Distance from left edge", "Moves the frame away from the left edge of the screen." }
E["bdo.offsetY"]     = { "Distance from top", "Moves the frame away from the top of the screen." }
E["sec.blizzPlayer"] = { "Blizzard player frame", "Settings for Azaath's replica of the Blizzard player frame." }
E["unitframes.blizzPlayer.border"]  = { "Portrait border", "Elite-style frame wrapping around the player portrait." }
E["o.unitframes.blizzPlayer.border=paladin"] = { "Paladin", "Golden wing, Silver Hand crest, libram and runic warhammer wrapping the portrait." }
E["o.unitframes.blizzPlayer.border=auto"]    = { "By class", "Uses the Paladin border on Paladin characters and the plain circle on other classes." }
E["o.unitframes.blizzPlayer.border=none"]    = { "Classic", "Keeps Blizzard's plain circular portrait ring with no extra border." }
E["unitframes.blizzPlayer.statusText"] = { "Status text (health & power)", "Shows player health and power on the bars as a percentage, the real number, or both." }
E["o.unitframes.blizzPlayer.statusText=auto"]    = { "Automatic (Blizzard)", "As before: shows on hover or when Blizzard's status text is enabled." }
E["o.unitframes.blizzPlayer.statusText=none"]    = { "Off", "No text on the health and power bars." }
E["o.unitframes.blizzPlayer.statusText=percent"] = { "Percentage", "E.g. 56%." }
E["o.unitframes.blizzPlayer.statusText=numeric"] = { "Numeric", "Real health/power amount with thousands separator (e.g. 12,345)." }
E["o.unitframes.blizzPlayer.statusText=both"]    = { "Both", "Real number and percentage together (e.g. 12,345 (56%))." }
E["unitframes.blizzPlayer.scale"]   = { "Frame scale", "Size of the Blizzard player frame." }
E["unitframes.blizzPlayer.offsetX"] = { "Distance from left edge", "Moves the frame away from the left edge of the screen." }
E["unitframes.blizzPlayer.offsetY"] = { "Distance from top", "Moves the frame away from the top of the screen." }
E["unitframes.blizzTarget.scale"]   = { "Target frame scale (Blizzard)", "Size of the Blizzard target frame." }
E["unitframes.blizzTarget.offsetX"] = { "Target distance from left", "Moves the target frame away from the left edge." }
E["unitframes.blizzTarget.offsetY"] = { "Target distance from top", "Moves the target frame away from the top of the screen." }
E["sec.player"]      = { "Player health and resource", "Health bar and mana/energy/rage bar." }
E["unitframes.player.enabled"] = { "Enable player bars", "Replaces Blizzard's player frame with Azaath style bars." }
E["unitframes.player.fadeOutOfCombat"] = { "Transparent out of combat", "The bar stays subtle while you are not fighting and returns in combat. Not used by the Black Desert skin." }
E["unitframes.player.scale"]        = { "Scale", "Size of the health and resource group." }
E["unitframes.player.width"]        = { "Width", "Length of the health and resource bars." }
E["unitframes.player.healthHeight"] = { "Health height", "Thickness of the health bar." }
E["unitframes.player.powerHeight"]  = { "Resource height", "Thickness of the mana/energy/rage bar." }
E["unitframes.player.healthFont"]   = { "Health text size", "Size of the health numbers on the bar." }
E["unitframes.player.offsetX"]      = { "Horizontal position", "Moves left (negative) or right (positive) from the center." }
E["unitframes.player.offsetY"]      = { "Distance from bottom", "Height of the bars from the bottom of the screen." }
E["sec.pet"]         = { "Pet frame", "Health, resource and happiness icon for your pet, matching the active character skin." }
E["unitframes.pet.enabled"]      = { "Enable pet frame", "Replaces Blizzard's pet frame with one matching the selected character skin, including the pet happiness icon next to the bar." }
E["unitframes.pet.scale"]        = { "Scale", "Size of the pet frame." }
E["unitframes.pet.width"]        = { "Width", "Length of the pet health and resource bars." }
E["unitframes.pet.healthHeight"] = { "Health height", "Thickness of the pet health bar." }
E["unitframes.pet.powerHeight"]  = { "Resource height", "Thickness of the pet mana/focus/energy bar (0 hides)." }
E["unitframes.pet.offsetX"]      = { "Horizontal position", "Horizontal offset of the pet frame." }
E["unitframes.pet.offsetY"]      = { "Vertical position", "Vertical offset of the pet frame." }
E["sec.ammo"]        = { "Ammo counter", "Diamond emblem showing remaining arrows, bullets or thrown weapons in your inventory." }
E["ammo.enabled"]      = { "Enable ammo counter", "Shows an editable icon with your remaining ammo total when using a ranged weapon." }
E["ammo.alwaysShow"]   = { "Always show", "Keeps the counter visible even when no ranged weapon or ammo is equipped." }
E["ammo.lowThreshold"] = { "Low ammo threshold", "Highlights the border and count in red when remaining ammo is at or below this value." }
E["ammo.size"]         = { "Icon size", "Size of the diamond icon in pixels." }
E["ammo.scale"]        = { "Scale", "Multiplies the ammo counter size." }
E["ammo.offsetX"]      = { "Horizontal position", "Moves left (negative) or right (positive) from the center." }
E["ammo.offsetY"]      = { "Distance from bottom", "Height of the counter from the bottom of the screen." }
E["sec.xp"]          = { "Experience (XP)", "Experience bar at the bottom." }
E["experience.enabled"]   = { "Enable XP bar and level badge", "Shows progress to the next level and the diamond with your level." }
E["experience.showAtMax"] = { "Show at max level", "Keeps the bar visible even with no XP left to earn (hidden at max level by default)." }
E["experience.autoWidth"] = { "Automatic width", "The bar stretches edge to edge at the bottom. Turn off to choose a fixed width." }
E["experience.width"]     = { "Fixed width", "Bar length when automatic width is off." }
E["experience.height"]    = { "Height", "Thickness of the XP bar." }
E["experience.segments"]  = { "Segments", "How many ticks divide the bar (helps estimate what is left)." }
E["experience.scale"]     = { "Scale", "Size of the XP bar." }
E["experience.offsetX"]   = { "Horizontal position", "Moves the bar from the screen center." }
E["experience.offsetY"]   = { "Distance from bottom", "Height of the bar from the bottom of the screen." }
E["sec.badge"]       = { "Level badge", "Diamond with your level." }
E["experience.showBadge"]  = { "Show level badge", "Displays the diamond with your level number next to the XP bar." }
E["experience.badgeSize"]  = { "Badge size", "Diamond size in pixels." }
E["experience.badgeScale"] = { "Badge scale", "Multiplies the diamond size." }
E["sec.buffs"]       = { "Player buffs", "Beneficial effects active on you." }
E["auras.playerBuffs.enabled"]        = { "Enable buffs", "Shows your buffs in Azaath style instead of Blizzard's." }
E["auras.playerBuffs.weaponEnchants"] = { "Weapon enchants", "Includes poisons, sharpening stones and other temporary weapon enchants." }
E["auras.playerBuffs.scale"]   = { "Scale", "Size of the buff group." }
E["auras.playerBuffs.size"]    = { "Icon size", "Size of each icon in pixels." }
E["auras.playerBuffs.spacing"] = { "Spacing", "Space between icons." }
E["auras.playerBuffs.perRow"]  = { "Icons per row", "How many icons before wrapping to the next row (1 = vertical column)." }
E["auras.playerBuffs.perCol"]  = { "Icons per column", "How many vertical rows/icons can be displayed." }
E["auras.playerBuffs.growDir"] = { "Growth (Buffs)", "Direction in which buff icons fill each row." }
E["o.auras.playerBuffs.growDir=ltr"] = { "Left > Right", "First buff starts on the left and new ones grow to the right." }
E["o.auras.playerBuffs.growDir=rtl"] = { "Right > Left", "First buff starts on the right and new ones grow to the left." }
E["sec.debuffs"]     = { "Player debuffs", "Harmful effects active on you." }
E["auras.playerDebuffs.enabled"] = { "Enable debuffs", "Shows debuffs on you, bordered by type (magic, poison, disease...)." }
E["auras.playerDebuffs.scale"]   = { "Scale", "Size of the debuff group." }
E["auras.playerDebuffs.size"]    = { "Icon size", "Size of each icon in pixels." }
E["auras.playerDebuffs.spacing"] = { "Spacing", "Space between icons." }
E["auras.playerDebuffs.perRow"]  = { "Icons per row", "How many icons before wrapping to the next row (1 = vertical column)." }
E["auras.playerDebuffs.perCol"]  = { "Icons per column", "How many vertical rows/icons can be displayed." }
E["auras.playerDebuffs.growDir"] = { "Growth (Debuffs)", "Direction in which debuff icons fill each row." }
E["o.auras.playerDebuffs.growDir=ltr"] = { "Left > Right", "First debuff starts on the left and new ones grow to the right." }
E["o.auras.playerDebuffs.growDir=rtl"] = { "Right > Left", "First debuff starts on the right and new ones grow to the left." }

E["sec.barLayout"]   = { "Layout", "Shape and placement of the action bars." }
E["actionbars.layout"] = { "Bar layout", "Picks the action bar design. Reloads on change." }
E["o.actionbars.layout=split"] = { "NextGen", "Two 12-key bars, one on each edge, in octagons with a glass strip." }
E["o.actionbars.layout=az"]    = { "Minimalist", "Bar 1 to the right and bar 2 to the left of health, like Azaath." }
E["o.actionbars.layout=blizzard"] = { "Blizzard", "Azaath's faithful replica of the classic Blizzard bar, with gryphons, XP, micro menu and bags — with full Azaath functionality." }
E["actionbars.style"]  = { "Button visual style", "Picks button and bar frame artwork independently from layout. Reloads on change." }
E["o.actionbars.style=auto"]     = { "Follow the skin", "Uses the default look for the active skin." }
E["o.actionbars.style=azaath"]   = { "Azaath", "Crystal and metallic framed buttons matching AzaathUI." }
E["o.actionbars.style=elegancy"] = { "Elegancy", "Clean flat buttons with 1px borders and dark hairline backdrop." }
E["o.actionbars.style=bdo"]      = { "Zerker (BDO)", "Sleek button look matching the Zerker HUD." }
E["actionbars.blizzEndCap"] = { "Corner ornaments", "Replaces the gryphons at the ends of the Blizzard bar with sculpted emblems." }
E["o.actionbars.blizzEndCap=paladin"] = { "Paladin", "Armored wing, Silver Hand shield, runic warhammer and libram in the same stone and bronze texture." }
E["o.actionbars.blizzEndCap=auto"]    = { "By class", "Uses Paladin emblems on Paladin characters and classic gryphons on other classes." }
E["o.actionbars.blizzEndCap=gryphon"] = { "Classic gryphons", "Keeps the traditional gryphons on both ends of the bar." }
E["o.actionbars.blizzEndCap=none"]    = { "None", "Hides end-cap gryphons and emblems." }
E["actionbars.blizzShowXP"]           = { "Show XP bar", "Shows the classic 20-segment experience bar on the Blizzard layout." }
E["sec.rotation"] = { "Rotation helper", "Warrior only for now. Lights up Battle Shout and situational abilities on the bar." }
E["actionbars.rotation.enabled"] = { "Enable helper", "Makes Execute, Overpower, Revenge, Victory Rush, procs (Slam, Shield Slam) and interrupts glow when available." }
E["actionbars.rotation.shout"] = { "Battle Shout reminder", "The Battle Shout button glows red while you lack the buff." }
E["actionbars.rotation.sound"] = { "Alert sound", "Plays a soft sound when a situational ability lights up." }
E["actionbars.rotation.volume"] = { "Sound volume", "1x = normal. 2x and 3x layer the sound to go past the file's limit; 3x may distort." }
E["actionbars.rotation.castSfx"] = { "Ability sound effects", "Heroic Strike, Execute and the three shouts replace the game's original sound with their own effect (the original is muted only around your use)." }
E["sec.barsGeneral"] = { "General", "Applies to every bar." }
E["actionbars.enabled"]     = { "Enable AzaathUI action bars", "Replaces Blizzard's action bars with AzaathUI's." }
E["actionbars.showHotkeys"] = { "Show keybinds", "Prints each button's key. Turn off if you know them by heart and prefer a clean look." }
E["actionbars.bagButton"]   = { "Bag button", "Shows a button to open the inventory next to the bars." }
E["actionbars.bars"]        = { "Visible bars", "How many bars (1 to 4) are shown." }
E["actionbars.orientation"] = { "Bar orientation", "Horizontal: buttons line up in rows. Vertical: in columns, growing upward." }
E["o.actionbars.orientation=horizontal"] = { "Horizontal", "Each bar grows in rows, left to right." }
E["o.actionbars.orientation=vertical"]   = { "Vertical", "Each bar grows in columns, bottom to top." }
E["actionbars.scale"]       = { "Blizzard bar scale", "Scales the entire Blizzard bar proportionally." }
E["actionbars.blizzWidth"]  = { "Blizzard bar width", "Frame width. It is never narrower than the single row (12 buttons + micro menu + keyring + bags): the bar grows just enough to fit everything side by side." }
E["actionbars.blizzBtnSize"] = { "Button size", "Enlarges action buttons without stretching the bar across the whole screen." }
E["actionbars.blizzCols"]   = { "Buttons per row (Bar 1)", "12 = classic single row; 6 = compact two rows." }
E["actionbars.bar1.offsetX"] = { "Horizontal position", "Moves the Blizzard bar left or right from the center." }
E["actionbars.bar1.offsetY"] = { "Distance from bottom", "Height of the Blizzard bar from the bottom of the screen." }
E["actionbars.spacing"]     = { "Button spacing", "Space between buttons." }
E["actionbars.buttonSize"]  = { "Bar 1 button size", "Size of the main buttons. Clears bar 1's individual size from Edit Mode." }
E["actionbars.smallSize"]   = { "Bars 2, 3 and 4 button size", "Size of the secondary buttons. Clears the individual size of those bars." }
E["actionbars.offsetX"]     = { "Horizontal position", "Moves every bar from the center." }
E["actionbars.offsetY"]     = { "Distance from bottom", "Height of the bars from the bottom of the screen." }
E["sec.barsEach"]    = { "Per bar", "Scale and number of buttons per row or column on each bar. In Edit Mode you can drag each bar freely." }
E["actionbars.bar1.scale"] = { "Bar 1: scale", "Size of bar 1 only." }
E["actionbars.bar1.cols"]  = { "Bar 1: buttons per row/column", "How many buttons per row (or per column, when vertical) on bar 1." }
E["actionbars.bar1.numButtons"] = { "Bar 1: button count", "How many buttons bar 1 shows (1 to 12), on any skin or layout." }
E["actionbars.bar2.scale"] = { "Bar 2: scale", "Size of bar 2 only." }
E["actionbars.bar2.cols"]  = { "Bar 2: buttons per row/column", "How many buttons per row (or per column, when vertical) on bar 2." }
E["actionbars.bar2.numButtons"] = { "Bar 2: button count", "How many buttons bar 2 shows (1 to 12)." }
E["actionbars.bar3.scale"] = { "Bar 3: scale", "Size of bar 3 only." }
E["actionbars.bar3.cols"]  = { "Bar 3: buttons per row/column", "How many buttons per row (or per column, when vertical) on bar 3." }
E["actionbars.bar3.numButtons"] = { "Bar 3: button count", "How many buttons bar 3 shows (1 to 12)." }
E["actionbars.bar4.scale"] = { "Bar 4: scale", "Size of bar 4 only." }
E["actionbars.bar4.cols"]  = { "Bar 4: buttons per row/column", "How many buttons per row (or per column, when vertical) on bar 4." }
E["actionbars.bar4.numButtons"] = { "Bar 4: button count", "How many buttons bar 4 shows (1 to 12)." }
E["sec.stancePet"]   = { "Stance and pet", "Stance/form bar and pet command bar." }
E["actionbars.stance.enabled"]    = { "Stance/form bar", "Warrior stances, druid forms, presences and so on." }
E["actionbars.stance.buttonSize"] = { "Stance button size", "Size of each stance button." }
E["actionbars.stance.scale"]      = { "Stance bar scale", "Size of the stance group." }
E["actionbars.pet.enabled"]       = { "Pet bar", "Pet commands (attack, follow, pet abilities)." }
E["actionbars.pet.buttonSize"]    = { "Pet button size", "Size of each pet button." }
E["actionbars.pet.scale"]         = { "Pet bar scale", "Size of the pet group." }
E["sec.micromenu"]   = { "Utility menu", "Character, spellbook, talents, quests, game menu buttons and more." }
E["micromenu.enabled"]    = { "Enable utility menu", "Shows the bar with shortcuts to the game windows." }
E["micromenu.style"]      = { "Utility menu style", "Visual theme of the utility bar and info placards." }
E["o.micromenu.style=auto"]     = { "Follow the skin", "Automatically uses the utility bar style matching the active skin." }
E["o.micromenu.style=bdo"]      = { "Minimalist", "Current sleek look: translucent discs, clean glyphs and central diamond." }
E["o.micromenu.style=azaath"]   = { "Azaath Arcane", "Obsidian and antique gold dock with cyan crystal wings and arcane placard." }
E["o.micromenu.style=numenor"]  = { "Forge of Númenor", "Dark slate, tarnished bronze, etched icons and forge ember glow." }
E["o.micromenu.style=tabletop"] = { "Tabletop RPG (WoW)", "Chiseled stone rail, 3D portrait slots, painted icons, latency bar and parchment." }
E["o.micromenu.style=elegancy"] = { "Elegancy (Minimal)", "Flat dark 1px hairline dock with clean icons." }
E["micromenu.buttonSize"] = { "Button size", "Size of each shortcut." }
E["micromenu.spacing"]    = { "Spacing", "Space between shortcuts." }
E["micromenu.scale"]      = { "Scale", "Size of the whole bar." }
E["micromenu.offsetX"]    = { "Horizontal position", "Moves the bar sideways." }
E["micromenu.offsetY"]    = { "Vertical position", "Moves the bar up or down." }
E["micromenu.idleAlpha"]  = { "Idle opacity", "How visible the bar is without the mouse over it. Low values keep the screen cleaner." }

E["sec.targetFrame"] = { "Target frame", "Health and name of your selection." }
E["unitframes.target.enabled"]      = { "Enable target frame", "Replaces Blizzard's target frame with the Azaath style one." }
E["unitframes.target.scale"]        = { "Scale", "Size of the target frame." }
E["unitframes.target.width"]        = { "Width", "Length of the target health bar." }
E["unitframes.target.healthHeight"] = { "Health height", "Thickness of the target health bar." }
E["unitframes.target.nameFont"]     = { "Name size", "Size of the target's name." }
E["unitframes.target.offsetX"]      = { "Horizontal position", "Moves the frame from the center." }
E["unitframes.target.offsetY"]      = { "Distance from top", "Distance from the frame to the top of the screen." }
E["sec.targetAuras"] = { "Target auras", "Buffs and debuffs of your selection." }
E["auras.target.enabled"]  = { "Enable target auras", "Shows the target's buffs and debuffs next to its frame." }
E["auras.target.onlyMine"] = { "Only my debuffs", "Hides other players' debuffs. Good for tracking your DoTs in raids." }
E["auras.target.scale"]    = { "Scale", "Size of the icon group." }
E["auras.target.size"]     = { "Icon size", "Size of each icon in pixels." }
E["auras.target.spacing"]  = { "Spacing", "Space between icons." }
E["sec.nameplates"]      = { "Style & Combat", "Overall look, enemy cast bar, combo points and plate width." }
E["sec.nameplatesUnits"] = { "NPCs, Pets & World Names", "Utility NPC plates, pet visibility and Blizzard world names." }
E["nameplates.enabled"]           = { "Azaath style nameplates", "Enemies with spaced names, thin bars, level diamond and wings on elites." }
E["nameplates.style"]             = { "Nameplate style", "Look of enemy nameplates. In all of them: your target is bigger with a golden name and mobs aggroed on you get a red aura. Reloads on change." }
E["o.nameplates.style=auto"]   = { "Follow the skin", "Zerker uses Minimal; every other skin uses Azaath." }
E["o.nameplates.style=azaath"] = { "Azaath", "Spaced name, ink-brush bar, level diamond and wings on elites." }
E["o.nameplates.style=zerker"] = { "Zerker", "Parallelogram bar with the same liquid art as the health frame." }
E["o.nameplates.style=blizzard"] = { "Blizzard (Original)", "Faithful classic metallic beveled frame, right level box and golden target glow." }
E["o.nameplates.style=native"]   = { "Blizzard (Native)", "Untouched default client nameplates without AzaathUI features." }
E["o.nameplates.style=minimal"] = { "Minimal", "Like Black Desert: small name and a thin rounded bar." }
E["nameplates.castBar"]           = { "Enemy cast bars", "Cast bar under the enemy plate so you know what to interrupt." }
E["nameplates.comboPoints"]       = { "Combo points on nameplate", "Shows combo points (Rogue and Feral Druid) on the target's nameplate, styled to match the nameplate look." }
E["nameplates.allies"]            = { "Azaath style allies", "Friendly players with level diamond and name." }
E["nameplates.friendlyClickable"] = { "Select allies via plate", "Lets you click an ally's plate to target them. Turn off if it gets in the way of world clicks." }
E["nameplates.utilityNPCs"]       = { "Service NPC plates", "Auctioneers, repair, innkeepers, vendors and quest givers get their own plate." }
E["nameplates.pets"]              = { "Azaath style pets", "Friendly pets with a smaller plate." }
E["nameplates.showMyPet"]         = { "Show my pet", "Shows the nameplate of your own combat pet/minion." }
E["nameplates.showAllyPets"]      = { "Show ally pets", "Shows the nameplates of allied players' combat pets/minions." }
E["nameplates.showCompanions"]    = { "Show companion names", "Enables the game's 3D names for companions (yours and allies') and non-combat critters in the world." }
E["nameplates.hideWorldNames"]    = { "Hide WoW names at range", "Removes the game's default names on allies and pets to avoid duplicates." }
E["nameplates.width"]             = { "Plate width", "Length of enemy health bars." }
E["nameplates.allyOffsetY"]       = { "Ally plate height", "Moves the ally plate closer (negative) or farther from their head." }
E["btn.openPlatesDesigner"] = { "Customize everything (Visual Designer)", "Opens the full Nameplates Designer with live preview, auras, execute, threat, colors, profiles and import/export (/azplates).", "Open Designer" }
E["btn.testPlates"]  = { "Test nameplates", "Simulates a cast on visible nameplates.", "Test" }

E["sec.castPlayer"]  = { "Player cast bar", "Bar or spiral showing your spells being cast." }
E["castbar.player.enabled"]  = { "Enable player cast bar", "Shows your spell progress in AzaathUI style." }
E["castbar.player.style"]    = { "Style", "Circular (ring/spiral) or linear bar; works in every skin. Reloads on change." }
E["o.castbar.player.style=ring"] = { "Circular (spiral)", "Ring that fills around the spell icon." }
E["o.castbar.player.style=bar"]  = { "Linear (bar)", "Straight bar with icon and latency zone." }
E["castbar.player.effects"]  = { "Spell school effects", "Glow in the school color (holy, fire, frost, shadow...) while casting." }
E["castbar.player.ringSize"] = { "Spiral size", "Diameter of the cast ring." }
E["castbar.player.showLatency"] = { "Show latency", "Paints the end of the bar with your latency: you can queue the next spell once inside it." }
E["castbar.player.scale"]    = { "Scale", "Size of the cast bar." }
E["castbar.player.width"]    = { "Width", "Bar length." }
E["castbar.player.height"]   = { "Height", "Bar thickness." }
E["castbar.player.offsetX"]  = { "Horizontal position", "Moves from the center." }
E["castbar.player.offsetY"]  = { "Vertical position", "Moves up or down." }
E["btn.testCast"]    = { "Test cast bars", "Shows a sample cast on the player, the target and nameplates.", "Test" }
E["sec.castWorld"]   = { "Object interaction", "Gathering herbs, ore, chests and quest objects." }
E["castbar.world.enabled"]      = { "Spiral over the object", "When gathering or opening something, the spiral appears on the object instead of your character." }
E["castbar.world.size"]         = { "Ring size", "Diameter of the spiral over the object." }
E["castbar.world.plateOffsetY"] = { "Vertical position", "Raises or lowers the spiral relative to the object (negative lowers)." }
E["sec.castTarget"]  = { "Target cast bar", "Bar with what your target is casting." }
E["castbar.target.enabled"] = { "Enable target cast bar", "Shows the target's spells so you know when to interrupt." }
E["castbar.target.scale"]   = { "Scale", "Size of the target bar." }
E["castbar.target.width"]   = { "Width", "Bar length." }
E["castbar.target.height"]  = { "Height", "Bar thickness." }
E["castbar.target.offsetX"] = { "Horizontal position", "Moves from the center." }
E["castbar.target.offsetY"] = { "Vertical position", "Moves up or down." }
E["sec.combatText"]  = { "Floating damage", "Damage numbers coming off the target, Azaath style." }
E["combattext.enabled"]      = { "Enable floating damage", "Shows the damage you deal next to the target, crits in orange." }
E["combattext.hideBlizzard"] = { "Hide Blizzard damage", "Turns off the game's default numbers to avoid duplicates." }
E["combattext.showIcons"]    = { "Damage type icons", "Draws slash, pierce, fire and so on next to the number." }
E["combattext.onlyMine"]     = { "Only my damage", "Hides damage dealt by allies to your target." }
E["combattext.showPet"]      = { "Pet damage", "Includes damage dealt by your pet." }
E["combattext.showPeriodic"] = { "Periodic damage", "Includes DoTs, poisons and bleeds (more numbers on screen)." }
E["combattext.showMiss"]     = { "Show misses", "Shows Dodge, Parry and Miss when a hit fails." }
E["combattext.normalSize"]   = { "Normal hit size", "Font size of regular hits." }
E["combattext.critSize"]     = { "Critical size", "Font size of critical hits." }
E["combattext.offsetX"]      = { "Distance from target", "How far to the right of the target numbers spawn." }
E["combattext.duration"]     = { "Duration", "How long each number stays visible." }
E["combattext.floatDistance"] = { "Float distance", "How far the number rises while fading." }
E["combattext.scale"]        = { "Global scale", "Multiplies the size of every number." }
E["btn.testDamage"]  = { "Test damage", "Shows a normal (65) and a critical (84) hit.", "Test" }

E["sec.party"]       = { "Party frames", "Health of your party members." }
E["note.party"]      = "Click: target. Middle click: focus. Right click: menu (whisper, inspect, trade and, if you are the leader, promote or remove)."
E["party.enabled"]    = { "Enable AzaathUI party frames", "Replaces Blizzard's party frames." }
E["party.style"]      = { "Party style", "Choose between following the skin, the classic AzaathUI frame or the Elegancy minimal box." }
E["o.party.style=auto"]     = { "Follow the skin", "Uses the party frame style matching the active skin." }
E["o.party.style=azaath"]   = { "Azaath (Diamond)", "Original AzaathUI frame with level diamond and metallic beveled bars." }
E["o.party.style=elegancy"] = { "Elegancy (Minimal)", "Flat 1px hairline box matching the Elegancy skin." }
E["party.classColor"] = { "Class colored health", "Paints each member's bar with their class color." }
E["party.showInRaid"] = { "Also show in raids", "Keeps the frames visible inside raids (shows your subgroup)." }
E["party.scale"]      = { "Scale", "Size of the frames." }
E["party.width"]      = { "Width", "Length of each frame." }
E["party.barHeight"]  = { "Health height", "Thickness of the health bar." }
E["party.spacing"]    = { "Member spacing", "Vertical distance between members." }
E["party.offsetX"]    = { "Distance from left", "Moves the frames away from the left edge." }
E["party.offsetY"]    = { "Distance from top", "Moves the frames away from the top of the screen." }

E["sec.compass"]     = { "Compass", "Heading strip at the top of the screen." }
E["compass.enabled"]     = { "Enable compass", "Shows the Azaath compass with cardinal points and the focused quest pin." }
E["compass.showZone"]    = { "Zone name", "Golden plate with the current area name under the compass." }
E["compass.showDegrees"] = { "Heading in degrees", "Shows the numeric angle of your heading (Azaath doesn't)." }
E["compass.scale"]       = { "Scale", "Size of the compass." }
E["compass.width"]       = { "Width", "Length of the compass strip." }
E["compass.height"]      = { "Height", "Thickness of the strip." }
E["compass.fov"]         = { "Field of view", "How many degrees fit edge to edge. Fewer degrees = more spaced marks." }
E["compass.offsetX"]     = { "Horizontal position", "Moves the compass from the center." }
E["compass.offsetY"]     = { "Distance from top", "Moves the compass away from the top of the screen." }
E["sec.minimap"]     = { "Minimap", "Small map in the screen corner." }
E["minimap.enabled"]    = { "Enable AzaathUI minimap", "Replaces Blizzard's minimap." }
E["minimap.square"]     = { "Square shape", "Square minimap instead of round." }
E["minimap.showCoords"] = { "Coordinates", "Shows your coordinates on the minimap." }
E["minimap.showClock"]  = { "Clock", "Shows the time on the minimap." }
E["minimap.scale"]      = { "Scale", "Size of the minimap." }
E["minimap.size"]       = { "Size", "Map width and height in pixels." }
E["minimap.offsetX"]    = { "Horizontal position", "Moves from the top right corner." }
E["minimap.offsetY"]    = { "Vertical position", "Moves from the top right corner." }
E["sec.worldmap"]    = { "World map", "Big map (M key) and terrain view." }
E["worldmap.enabled"] = { "AzaathUI world map", "Uses AzaathUI's own map on the map key. Off opens Blizzard's map." }
E["worldmap.style"]   = { "Map frame & quest panel style", "Picks the visual style for the world map frame and active quests panel. Reloads on change." }
E["o.worldmap.style=auto"]     = { "Follow the skin", "Uses the map frame style matching the active skin." }
E["o.worldmap.style=azaath"]   = { "Azaath (Expedition)", "Stone frame with runes, hanging banner and slate panels." }
E["o.worldmap.style=elegancy"] = { "Elegancy", "Flat dark 1px window with minimal header." }
E["o.worldmap.style=blizzard"] = { "Blizzard", "Classic Blizzard frame with corner portrait, breadcrumb dropdown bar and Quest Log panel." }
E["worldmap.taxiMap"] = { "Azaath map at Flight Masters", "When talking to a flight master, uses the Azaath world map with flight routes instead of Blizzard's window." }
E["worldmap.terrain"] = { "Terrain view by default", "Shows the detailed terrain map (minimap style) instead of painted zone art." }
E["worldmap.showNames"] = { "Zone & sub-zone names", "Displays location labels over the map in terrain view." }
E["worldmap.showUnexplored"] = { "Show unexplored areas", "Displays undiscovered areas darkened on the map." }
E["note.worldmap"]   = "Quick filters (herbs, ore, dungeons, flight, quest areas, terrain) also live in the map's own top bar."
E["sec.questNav"]    = { "Quest Navigation & Guide", "3D markers, magic path and Loremaster guide." }
E["questnav.enabled"]     = { "Quest navigation", "Navigation system toward the focused quest." }
E["questnav.worldMarker"] = { "3D world marker", "Diamond over the objective with distance and inside/outside/above hints." }
E["questnav.compassPin"]  = { "Compass pin", "Shows the focused quest as a pin on the compass." }
E["questnav.magicPath"]   = { "Magic path", "Draws a walkable trail to the objective around obstacles. Needs the route addons (AzaathUI_Nav_EK/Kalimdor) enabled." }
E["questroute.autoAdvance"] = { "Auto advance", "The guide moves to the next step on its own when you finish the current one." }
E["questroute.autoQuest"]   = { "Auto accept and turn in", "Accepts and turns in quests automatically when talking to NPCs. Hold Shift to pause." }
E["btn.openLore"]           = { "Quest Guide (Loremaster)", "Opens the full zones, Loremaster progress and available quests browser (/lore).", "Open Guide (/lore)" }
E["sec.questTracker"] = { "Quest tracker", "Side list of tracked quests." }
E["note.questTracker"] = "Click a quest to open it in the log; right click to untrack. Click the QUESTS title to collapse."
E["questtracker.enabled"]          = { "Enable AzaathUI tracker", "Replaces Blizzard's quest tracker." }
E["questtracker.style"]            = { "Tracker style", "Visual theme of the quest tracker (independent from main skin). Reloads on change." }
E["o.questtracker.style=auto"]     = { "Follow the skin", "Uses the default look for the active skin." }
E["o.questtracker.style=azaath"]   = { "Azaath", "Dark slate panel with cyan diamonds." }
E["o.questtracker.style=elegancy"] = { "Elegancy", "Minimalist 1px hairline style." }
E["o.questtracker.style=blizzard"] = { "Blizzard (Original)", "Transparent classic objective tracker matching Blizzard." }
E["questtracker.showAchievements"] = { "Tracked achievements", "Includes the achievements you are tracking." }
E["questtracker.customPos"]        = { "Free position", "Detaches the tracker from the minimap so you can place it anywhere." }
E["questtracker.transparentBg"]    = { "Transparent background", "Removes the dark panel behind the list." }
E["questtracker.scale"]     = { "Scale", "Size of the tracker." }
E["questtracker.width"]     = { "Width", "Width of the list." }
E["questtracker.maxHeight"] = { "Maximum height", "Maximum height before the list scrolls." }
E["questtracker.offsetX"]   = { "Horizontal position", "Moves the tracker (with free position)." }
E["questtracker.offsetY"]   = { "Distance from top", "Moves the tracker from the top (with free position)." }

E["sec.lootWindow"]  = { "Loot window", "What happens when looting a corpse or chest." }
E["loot.enabled"]      = { "Azaath style loot", "AzaathUI's own loot window." }
E["loot.autoLoot"]     = { "Auto loot", "Takes everything without a window, like Azaath. Holding Shift while looting inverts it." }
E["loot.showWhenFull"] = { "Open if items are left", "With full bags, opens the window so you choose what to leave." }
E["loot.scale"]   = { "Window scale", "Size of the loot window." }
E["loot.width"]   = { "Window width", "Width of the loot window." }
E["loot.offsetX"] = { "Horizontal position", "Moves the window from the center." }
E["loot.offsetY"] = { "Vertical position", "Moves the window up or down." }
E["sec.lootFeed"]    = { "Notifications", "\"+1 item\" notices of what you received." }
E["loot.feed"]         = { "Item notifications", "Shows each item, gold or currency received as a strip on screen." }
E["loot.feedDuration"] = { "Time on screen", "How long each notice stays visible." }
E["loot.feedMax"]      = { "Maximum at once", "How many notices can stack." }
E["loot.feedScale"]    = { "Scale", "Size of the notices." }
E["loot.feedX"]        = { "Horizontal position", "Moves the notices sideways." }
E["loot.feedY"]        = { "Vertical position", "Moves the notices up or down." }
E["btn.testFeed"]    = { "Test notifications", "Shows sample notices to check position and size.", "Test" }
E["sec.lootRolls"]   = { "Group rolls", "Panel with each member's choice and roll on contested items." }
E["lootRolls.enabled"] = { "Roll panel", "Shows who chose Need, Greed or passed, the rolls, the current leader and the winner. Drag the header to move it." }
E["btn.testRolls"]   = { "Test rolls", "Shows a sample of the panel (same as /azaath rolls).", "Test" }
E["sec.lootBeam"]    ={ "Corpse loot beams", "Rarity-colored beam over corpses with loot." }
E["lootBeam.enabled"]        = { "Loot beam", "Vertical beam over the corpse: green uncommon, blue rare, purple epic, orange legendary." }
E["lootBeam.effect"]         = { "Visual effect", "Animated effect drawn over lootable corpses (reuses Olho de Azaath effects)." }
E["o.lootBeam.effect=aura"]     = { "Aura", "Halo with mist, ring, comets and a crown of flames." }
E["o.lootBeam.effect=subtle"]   = { "Subtle", "Just a soft halo, no ring." }
E["o.lootBeam.effect=sigil"]    = { "Sigil", "A circle of runes turning around the corpse." }
E["o.lootBeam.effect=brackets"] = { "Sight", "Four corners hunt for the target and lock on in reach." }
E["o.lootBeam.effect=vortex"]   = { "Vortex", "Arms of light coiling like a portal." }
E["o.lootBeam.effect=rift"]     = { "Rift", "A dark hole swallowing sparks in a spiral." }
E["o.lootBeam.effect=flame"]    = { "Flame", "Fire in the rarity color, with embers and smoke." }
E["o.lootBeam.effect=storm"]    = { "Storm", "A cloud above the corpse throwing lightning." }
E["o.lootBeam.effect=beam"]     = { "Beam", "A column of light rising from the corpse." }
E["o.lootBeam.effect=geyser"]   = { "Geyser", "A jet of light with drops falling around." }
E["o.lootBeam.effect=beacon"]   = { "Beacon", "A crystal floating above the corpse." }
E["o.lootBeam.effect=orbit"]    = { "Orbit", "Three lights on tilted orbits." }
E["o.lootBeam.effect=spirit"]   = { "Spirit", "Two wisps dancing with ribbons of light." }
E["o.lootBeam.effect=ripple"]   = { "Ripples", "Ripples spreading on the ground." }
E["o.lootBeam.effect=sparkle"]  = { "Sparkle", "Glints flaring and fading around it." }
E["lootBeam.showOnUnopened"] = { "Light on unopened corpses", "Shows the light before you open the corpse." }
E["lootBeam.rarityBurst"]    = { "Rarity burst", "On loot, a burst of light in the color of the rarest item." }
E["lootBeam.persistRarity"]  = { "Keep color if items remain", "If you left something on the corpse, the light keeps the rarity color." }
E["lootBeam.multiCorpse"]    = { "Several corpses at once", "Keeps the light on corpses you have seen, not only the last one." }
E["lootBeam.beamHeight"]     = { "Beam height", "Height of the light column." }
E["lootBeam.beamWidth"]      = { "Beam width", "Thickness of the light column." }
E["lootBeam.groundFactor"]   = { "Drop to ground", "How far the beam reaches down to the corpse's feet. Adjust if it floats or sinks." }
E["lootBeam.offsetY"]        = { "Vertical fine tune", "Small height correction of the beam." }
E["btn.testBeam"]    = { "Test loot beam", "Toggles a sample beam (same as /azaath beam).", "Test" }
E["sec.lootCelebration"] = { "Loot celebrations (Dopamine)", "Flashy Azaath-styled celebration cards for rare loot, Bloated fish, milestones and rare kills." }
E["lootCelebration.enabled"]       = { "Enable loot celebrations", "Shows a celebratory card with particles, rays and fanfare when obtaining rare finds." }
E["lootCelebration.sound"]         = { "Fanfare sound", "Plays the themed celebration audio (uncommon, rare, epic, treasure, fish, bloated)." }
E["lootCelebration.edgeGlow"]      = { "Screen edge glow", "Softly illuminates screen edges in the rarity color on major drops." }
E["lootCelebration.glowIntensity"] = { "Edge glow intensity", "Controls the strength of the screen-edge vignette." }
E["o.lootCelebration.glowIntensity=normal"] = { "Normal", "Full visual punch for maximum dopamine." }
E["o.lootCelebration.glowIntensity=soft"]   = { "Soft", "Subtler edge lighting." }
E["lootCelebration.borderPulse"]   = { "Animated border pulse", "A rarity-colored light trail continuously sweeps around the card border." }
E["lootCelebration.greenBoE"]      = { "Uncommon BoE gear", "Celebrates Bind-on-Equip green gear dropped in the world." }
E["lootCelebration.quietFishing"]  = { "Quiet fishing finds", "Shows a restrained card when fishing up useful potions." }
E["lootCelebration.milestones"]    = { "Profession milestones", "Celebrates reaching 75, 150, 225 and 300 in any profession." }
E["lootCelebration.rareKills"]     = { "Rare enemies defeated", "Celebrates defeating a rare or rare-elite enemy with its 3D portrait." }
E["lootCelebration.showVendor"]    = { "Show vendor value", "Displays NPC merchant sell value on qualifying item cards." }
E["lootCelebration.showAH"]        = { "Show auction value", "Displays the lowest Auction House price seen (Azaath or Auctionator scan)." }
E["lootCelebration.movableAlerts"] = { "Drag active alert", "Allows temporarily dragging an active alert card on screen." }
E["lootCelebration.durationScale"] = { "Card duration", "Scales how long each celebration stays visible." }
E["lootCelebration.scale"]         = { "Card scale", "Size of the celebration card." }
E["lootCelebration.offsetX"]       = { "Horizontal position", "Moves the card sideways from center." }
E["lootCelebration.offsetY"]       = { "Vertical position", "Moves the card up or down from center." }
E["btn.testCelebration"] = { "Test celebration", "Triggers sample celebrations (Epic and Bloated Fish) to preview visuals and sound.", "Test" }
E["btn.testLegendary"]   = { "Legendary item preview", "Triggers the Legendary loot card (Thunderfury) with the full epic choir.", "Test Legendary" }
E["btn.openLootJournal"] = { "Loot & Fishing Chronicles", "Opens the journal with fishing records, loot breakdown and roll luck (/saques).", "Open journal" }

E["sec.dialog"]      = { "Dialogs", "NPC conversations and quest windows." }
E["dialog.enabled"]     = { "Azaath style dialogs", "Replaces Blizzard's gossip and quest windows." }
E["dialog.numberKeys"]  = { "Keys 1-9 pick options", "Answer and choose quests with the keyboard." }
E["dialog.interactKey"] = { "F picks the first option", "Press F to advance without the mouse." }
E["dialog.scale"]       = { "Scale", "Size of the dialog window." }
E["dialog.width"]       = { "Width", "Width of the dialog window." }
E["dialog.offsetX"]     = { "Horizontal position", "Moves the window sideways." }
E["dialog.offsetY"]     = { "Vertical position", "Moves the window up or down." }
E["sec.npcCamera"]   = { "Cinematic camera", "Zooms the camera in while talking to NPCs." }
E["npcCamera.enabled"]         = { "Cinematic camera", "When talking to an NPC, the camera closes in and frames the conversation." }
E["npcCamera.questAndGossip"]  = { "Quest and gossip NPCs", "Enables the camera for dialogs and quests." }
E["npcCamera.otherNPCs"]       = { "Other NPCs", "Also enables it for vendors, trainers, bank, auction house and flight masters." }
E["npcCamera.zoomDistance"]    = { "Zoom distance", "How close the camera gets to the character." }
E["npcCamera.shoulderOffset"]  = { "Shoulder offset", "Moves the camera sideways, giving the NPC more room." }
E["npcCamera.focusStrength"]   = { "NPC focus", "How much the camera turns to look at the NPC (0 = none, 1 = fully)." }
E["npcCamera.dynamicPitch"]    = { "Dynamic pitch", "Tilts the camera during the conversation for a more cinematic framing." }
E["npcCamera.fovZoom"]         = { "Field of view zoom", "Narrows the field of view during the conversation, like a lens." }
E["npcCamera.fovTarget"]       = { "Conversation field of view", "Angle used while talking (smaller = more zoom)." }
E["npcCamera.subtlePan"]       = { "Subtle pan", "Small continuous camera drift so the scene isn't static." }
E["npcCamera.vignette"]        = { "Edge vignette", "Darkens the screen edges during the conversation." }
E["npcCamera.disableInCombat"] = { "Disable in combat", "Restores the camera immediately if combat starts." }
E["npcCamera.disableInInstances"] = { "Disable in dungeons and raids", "Leaves the camera alone inside instances." }
E["sec.merchant"]    = { "Merchant", "Buying, selling and repairs." }
E["merchant.enabled"]     = { "Azaath style merchant", "AzaathUI buy, buyback and repair window." }
E["merchant.autoRepair"]  = { "Auto repair", "Repairs all gear when opening a merchant that repairs." }
E["merchant.guildRepair"] = { "Use guild bank", "Auto repair uses guild funds when allowed." }
E["sec.auction"]          = { "Auction House", "Prices read automatically when the auction house opens; no Auctionator needed." }
E["auction.autoScan"]     = { "Automatic scan", "When the Auction House opens, reads every price (the server allows it once every 15 min). /leilao varrer forces it." }
E["auction.cardPrice"]    = { "Auction price on card", "Shows the lowest price seen in the last scan on the item card." }

E["sec.inventory"]   = { "Inventory", "Bags and items." }
E["inventory.enabled"]       = { "Unified inventory", "Merges every bag into one Azaath style window." }
E["inventory.style"]         = { "Bag look", "Frame and style of the inventory window. Applies after /reload." }
E["o.inventory.style=auto"]     = { "Follow the skin", "Uses the bag style matching the active skin." }
E["o.inventory.style=classic"] = { "Default", "Brushed blue header and dark body (current look)." }
E["o.inventory.style=azaath"]  = { "Azaath", "Teal and gold frame, crystal crest, category chips and rarity rims." }
E["o.inventory.style=elegancy"] = { "Elegancy", "Flat dark 1px pixel window with clean square slots and 1px rarity borders." }
E["o.inventory.style=blizzard"] = { "Blizzard (Combined Bag)", "Faithful Blizzard combined bag replica with portrait header, search bar and coin tray." }
E["inventory.viewMode"]      = { "View mode", "How items are grouped in the window." }
E["o.inventory.viewMode=az"]   = { "Categories", "Weapons, gear, consumables, materials and so on, like Azaath." }
E["o.inventory.viewMode=bags"] = { "Separate bags", "Each bag in its own section." }
E["o.inventory.viewMode=unified"] = { "Unified", "All slots from every bag in a single grid." }
E["inventory.showItemLevel"] = { "Item level", "Prints each gear piece's item level on the icon corner." }
E["inventory.combatUse"]     = { "Use bag items in combat", "Right-click items in the bag while fighting (potion, food, quest item). Without it the client blocks using items from the bag in combat and you have to use the action bar. Applies after /reload." }
E["inventory.columns"]       = { "Columns", "Items per row." }
E["sec.charView"]    = { "Character with bags", "Gear around your character (B key)." }
E["character.enabled"]        = { "Gear around the character", "The B key shows your character in the center with gear slots around it." }
E["inventory.unified"]        = { "Open character together", "Opens the character with the inventory. Off, B opens only the bags, without turning the camera or hiding the HUD." }
E["inventory.openMode"]       = { "When opening the bag", "What shows up together with the inventory (B key)." }
E["o.inventory.openMode=camera"] = { "Character (camera)", "Turns the camera to the character and shows the gear around it." }
E["o.inventory.openMode=panel"]  = { "Equipped panel", "Gear panel beside the bag, with the radial menu below. Leaves the camera alone." }
E["o.inventory.openMode=bags"]   = { "Bag only", "Opens only the bags, without turning the camera or hiding the HUD." }
E["inventory.keepOnMove"]     = { "Walk with inventory open", "When you move, the character view closes (camera returns) and bags stay open. Entering combat still closes everything." }
E["inventory.cameraLock"]     = { "Turn camera to face you", "Turns the camera to the character's face while the window is open." }
E["inventory.cameraDistance"] = { "Camera distance", "How far the camera stays from the character (yards)." }
E["character.offsetY"]        = { "Gear height", "Raises or lowers the gear slot group." }
E["character.hideHUD"]        = { "Hide the HUD", "Hides AzaathUI bars while the character is open, for a clean view." }
E["sec.windows"]     = { "AzaathUI windows", "Replacements for Blizzard windows." }
E["sheet.enabled"]       = { "Character sheet (C)", "Full sheet: attributes, PvP, sanctuary, reputation and skills." }
E["talents.enabled"]     = { "Talent crucible (N)", "Talent window with the three trees branching from the core." }
E["spellbook.enabled"]   = { "Grimoire (P)", "Spellbook in the concept art style." }
E["professions.enabled"] = { "Crafting table (K)", "Professions window with recipe cards, favorites and altar." }

E["sec.chat"]        = { "Chat", "Chat window structure." }
E["chat.enabled"]      = { "Azaath style chat", "Enables the Aeternum look on the chat window." }
E["chat.backdrop"]     = { "Dark background panel", "Draws the dark panel behind messages." }
E["chat.cleanTabs"]    = { "Channel sidebar", "Replaces chat tabs with a sidebar and header." }
E["chat.cleanEditBox"] = { "New input bar", "Text box with channel pill and character counter." }
E["chat.hideButtons"]  = { "Hide extra buttons", "Removes the menu, voice and side arrow buttons." }
E["chat.mouseScroll"]  = { "Smooth scrolling", "Scrolls with the mouse wheel and shows a button to jump back to recent messages." }
E["chat.hoverLinks"]     = { "Hover info cards on links", "Shows the info card when hovering chat links (items, quests, spells, achievements, etc.)." }
E["chat.showTimestamps"] = { "Show timestamps", "Displays [HH:MM] before each message." }
E["chat.showClassLevel"] = { "Class icon & level", "Shows the sender's class icon and level next to their name." }
E["chat.whisperToast"]   = { "Whisper notification", "Shows a discrete alert above chat when a whisper arrives." }
E["chat.whisperSound"]   = { "Whisper sound alert", "Plays a soft sound when a new whisper arrives." }
E["sec.chatLook"]    = { "Appearance", "Opacity and font." }
E["chat.activeAlpha"] = { "Active opacity", "How visible chat is while hovered or typing." }
E["chat.idleAlpha"]   = { "Idle opacity", "How visible chat is when idle. 0 hides the background completely." }
E["chat.fontSize"]    = { "Font size", "Size of message text." }
E["chat.bold"]        = { "Bold font", "Uses PT Sans Bold for messages (easier to read on large screens)." }

E["sec.acMain"]      = { "Action Camera", "Mouse-locked camera, like action games." }
E["note.actioncam"]  = "Mouse Look, crosshair, reticle targeting, click casting, target lock, ally cycling and radial menu. Every shortcut — including Action Camera and Interact — can be configured right below."
E["actioncam.enabled"] = { "Enable Action Camera", "Turns on the whole action camera system. Off, every option below is inactive." }
E["sec.acKeys"]      = { "Keybindings", "Configure every Action Camera shortcut and the Interact key right here (also syncs with Esc > Keybindings)." }
E["bind.mouselook"]      = { "Toggle / Hold Mouse Look", "Locks or unlocks the cursor to steer the camera and use the crosshair. Quick-tapping Ctrl also toggles if enabled below." }
E["bind.interact"]       = { "Interact key", "Interacts with NPCs, objects, chests, gathering nodes and loot under the crosshair." }
E["bind.radial"]         = { "Radial Menu (hold)", "Opens the consumables and abilities wheel." }
E["actioncam.targetMenuKey"] = { "Target menu key", "Opens the selected target's context menu, like right-clicking its unit frame." }
E["bind.toggleFocus"]    = { "Target Lock (lock / unlock)", "Locks or unlocks focus on the aimed enemy." }
E["bind.cycleFocusNext"] = { "Target Lock: next enemy", "Switches locked focus to the next enemy." }
E["bind.cycleFocusPrev"] = { "Target Lock: previous enemy", "Switches locked focus to the previous enemy." }
E["bind.supportMode"]    = { "Support Mode (toggle)", "Toggles between combat mode and support mode to heal/assist allies under the crosshair." }
E["bind.allyNext"]       = { "Ally cycle: next", "Targets the next ally in the list." }
E["bind.allyPrev"]       = { "Ally cycle: previous", "Targets the previous ally in the list." }
E["bind.flipCamera"]     = { "Flip camera 180°", "Quickly flips the camera to look behind you." }
E["bind.swapShoulder"]   = { "Swap camera shoulder", "Switches horizontal shoulder offset between left and right." }
E["bind.resetMouselook"] = { "Reset Mouse Look", "Recovers the cursor if Mouse Look gets stuck." }
E["sec.acCamera"]    = { "Camera and Mouse Look", "Camera movement and framing." }
E["actioncam.mouseLookSpeed"]       = { "Mouse Look speed", "Mouse sensitivity while the camera is locked." }
E["actioncam.shoulderOffset"]       = { "Shoulder offset", "Places the character slightly to the side, like third-person games." }
E["actioncam.shoulderFollowsMouseLook"] = { "Shoulder only in Mouse Look", "Applies the shoulder offset only while the camera is locked." }
E["actioncam.situations"] = { "Camera per situation", "Combat, boss, mount, flying, swimming, dungeon, indoors, resting and death get their own framing with smooth transitions." }
E["actioncam.situationZoomMemory"] = { "Remember zoom per situation", "Each situation keeps the camera distance you used in it and returns to it when you enter again." }
E["actioncam.shoulderZoomScale"] = { "Shoulder scales with zoom", "Scales the shoulder offset with camera distance so framing stays the same up close and far away." }
E["actioncam.dynamicPitch"]         = { "Dynamic pitch", "Tilts the camera to show more of what's ahead." }
E["actioncam.dynamicPitchStrength"] = { "Pitch strength", "How much the camera tilts." }
E["actioncam.minCameraZoom"]        = { "Minimum zoom", "Minimum camera distance (0 = no limit)." }
E["actioncam.autofocusLockedTarget"] = { "Follow locked target", "With target lock, the camera tracks the enemy." }
E["actioncam.respectMotionSickness"] = { "Motion sickness protection", "Honors the game option that reduces sudden camera motion." }
E["actioncam.vignetteConditions"]    = { "Edge vignette", "When to darken the screen edges." }
E["o.actioncam.vignetteConditions=mouselook"] = { "Mouse Look", "Only with the camera locked." }
E["o.actioncam.vignetteConditions=combat"]    = { "Combat", "Only in combat." }
E["o.actioncam.vignetteConditions=mouselook,combat"] = { "Both", "Camera locked or in combat." }
E["o.actioncam.vignetteConditions="]          = { "Off", "Never darkens the edges." }
E["sec.acCursor"]    = { "Cursor", "When the cursor shows and hides." }
E["actioncam.frameWatching"]           = { "Unlock when windows open", "Frees the cursor on its own when you open bags, map, dialogs and so on." }
E["actioncam.ctrlToggle"]              = { "Ctrl toggles Action Camera", "A quick tap on Ctrl locks/unlocks Mouse Look, like your Mouse Look key. Ctrl+key, Ctrl+click or holding Ctrl do not toggle." }
E["actioncam.closeWindowsOnMouseLook"] = { "Mouse Look closes windows", "The Mouse Look key closes open windows before locking." }
E["actioncam.pulseCursor"]             = { "Cursor pulse", "A quick flash shows where the cursor reappeared." }
E["actioncam.hideTooltip"]             = { "Hide tooltips in Mouse Look", "Avoids flickering tooltips while you turn the camera." }
E["actioncam.tooltipModifier"]         = { "Peek tooltip while holding", "Key that shows the tooltip even in Mouse Look." }
E["o.actioncam.tooltipModifier=ALT"]   = { "Alt" }
E["o.actioncam.tooltipModifier=CTRL"]  = { "Ctrl" }
E["o.actioncam.tooltipModifier=SHIFT"] = { "Shift" }
E["actioncam.sheathWeaponsWithMouselook"] = { "Sheathe on exit", "Puts weapons away when leaving Mouse Look out of combat." }
E["sec.acCrosshair"] = { "Crosshair and HUD", "Center crosshair and info under it." }
E["actioncam.crosshair"]             = { "Center crosshair", "Shows a crosshair in the middle of the screen." }
E["actioncam.crosshairStyle"]        = { "Crosshair style", "Shape of the crosshair." }
E["o.actioncam.crosshairStyle=diamond"] = { "Diamond" }
E["o.actioncam.crosshairStyle=ring"]    = { "Ring" }
E["o.actioncam.crosshairStyle=dot"]     = { "Dot" }
E["o.actioncam.crosshairStyle=cross"]   = { "Cross" }
E["o.actioncam.crosshairStyle=star"]    = { "Star" }
E["actioncam.crosshairScale"]        = { "Crosshair scale", "Size of the crosshair (does not affect interaction text)." }
E["actioncam.crosshairY"]            = { "Crosshair height", "Raises or lowers the crosshair (useful with shoulder offset)." }
E["actioncam.crosshairSteadyAim"]    = { "Steady camera aim", "Disables camera head-bob sway so the reticle stays rock-steady on small targets." }
E["actioncam.interactionHUD"]        = { "Interaction HUD", "Next to the crosshair, shows the name of what you can interact with." }
E["actioncam.interactionHUDScale"]   = { "Crosshair text scale", "Size of the interaction text and icon next to the crosshair (independent of crosshair scale)." }
E["actioncam.interactionHUDPlayers"] = { "Players in interaction HUD", "Includes players in the interaction HUD." }
E["actioncam.crosshairTargetPreview"] = { "Target preview", "Shows a plate with what's under the crosshair on the right." }
E["actioncam.showTargetLockMarker"]  = { "Lock marker", "Draws a marker on the locked enemy's nameplate." }
E["sec.acTargeting"] = { "Reticle targeting", "Automatic selection and target lock." }
E["actioncam.reticleTargeting"]       = { "Reticle targeting", "Selects the enemy in the center of the screen on its own." }
E["actioncam.softTargetEnemyRange"]   = { "Crosshair range (units)", "Maximum distance at which the crosshair detects enemies and allies." }
E["actioncam.softTargetInteractRange"] = { "Interact range", "Maximum distance to show and interact with objects and NPCs under the crosshair." }
E["actioncam.reticleOutline"]         = { "Target outline", "Glowing outline around the reticle target." }
E["actioncam.selectionCircleMode"]    = { "Ground circle", "Which target gets the selection circle under its feet." }
E["o.actioncam.selectionCircleMode=target"] = { "Target", "Only the selected target." }
E["o.actioncam.selectionCircleMode=soft"]   = { "Reticle", "The reticle's soft target." }
E["o.actioncam.selectionCircleMode=hidden"] = { "Hidden", "No circle." }
E["actioncam.autoTargetLockOnAttack"] = { "Lock on attack", "Locks the target automatically when you attack." }
E["actioncam.targetLockBehavior"]     = { "Lock key", "What the lock key does with an already locked target." }
E["o.actioncam.targetLockBehavior=toggle"] = { "Toggle", "Press again to release." }
E["o.actioncam.targetLockBehavior=switch"] = { "Switch", "Press again to switch to the next enemy." }
E["sec.acClick"]     = { "Click casting", "What each mouse button does in Mouse Look." }
E["actioncam.bindings.button1.value"]      = { "Left button", "Left click action while the camera is locked." }
E["actioncam.bindings.button2.value"]      = { "Right button", "Right click action while the camera is locked." }
E["actioncam.bindings.shiftbutton1.value"] = { "Shift + left", "Shift + left click action." }
E["actioncam.bindings.shiftbutton2.value"] = { "Shift + right", "Shift + right click action." }
E["o.actioncam.bindings.button1.value=ACTIONBUTTON1"]   = { "Bar 1, button 1" }
E["o.actioncam.bindings.button1.value=STARTATTACK"]     = { "Attack" }
E["o.actioncam.bindings.button1.value=TARGETMOUSEOVER"] = { "Reticle target" }
E["o.actioncam.bindings.button2.value=ACTIONBUTTON2"]     = { "Bar 1, button 2" }
E["o.actioncam.bindings.button2.value=STARTATTACK"]       = { "Attack" }
E["o.actioncam.bindings.button2.value=INTERACTMOUSEOVER"] = { "Interact" }
E["o.actioncam.bindings.button2.value=CLEARTARGET"]       = { "Clear target" }
E["o.actioncam.bindings.shiftbutton1.value=ACTIONBUTTON3"] = { "Bar 1, button 3" }
E["o.actioncam.bindings.shiftbutton1.value=ACTIONBUTTON7"] = { "Bar 1, button 7" }
E["o.actioncam.bindings.shiftbutton1.value="]              = { "Disabled" }
E["o.actioncam.bindings.shiftbutton2.value=ACTIONBUTTON4"] = { "Bar 1, button 4" }
E["o.actioncam.bindings.shiftbutton2.value=ACTIONBUTTON8"] = { "Bar 1, button 8" }
E["o.actioncam.bindings.shiftbutton2.value="]              = { "Disabled" }
E["sec.acAlly"]      = { "Allies and support", "Ally cycling for healing and support." }
E["actioncam.allyCycle.showHud"]    = { "Ally cycle HUD", "Shows who is selected while cycling allies." }
E["actioncam.allyCycle.skipPlayer"] = { "Skip yourself", "The cycle doesn't stop on your character." }
E["actioncam.supportModeTintVignette"] = { "Support mode vignette", "Tints the screen edges while support mode is active." }
E["sec.acRadial"]    = { "Radial menu", "Wheel of consumables and shortcuts." }
E["actioncam.radialEnabled"]   = { "Enable radial menu", "Hold the radial menu key to pick consumables on a wheel." }
E["actioncam.radialBackdrop"] = { "Radial menu background", "When off, the wheel is transparent: only the gold rings, icons and center, so you see the game behind it." }
E["actioncam.soundRadialMenu"] = { "Radial menu sounds", "Plays sounds when opening and choosing." }
E["btn.radialConsumables"] = { "Radial menu consumables", "Choose which potions, food and items appear on the wheel.", "Configure" }
E["btn.radialSpells"] = { "Radial menu abilities", "Pick up to eight abilities (blessings, buffs, forms...) for the wheel's Abilities tab.", "Configure" }
E["sec.acMaint"]     = { "Maintenance", "Back to defaults." }
E["btn.acReset"]     = { "Reset Action Camera", "Restores every action camera setting and the game's camera CVars to default.", "Restore" }

E["sec.olho"]        = { "Object highlight", "Glow on ore, herbs, chests, quest objects and fishing bobbers." }
E["btn.olhoStudio"]  = { "Eye of Azaath studio", "3D preview, effects and glow colors (same as /olho).", "Open studio" }
E["olho.enabled"]    = { "Enable Eye of Azaath", "Makes world objects glow as you get close." }
E["olho.range"]      = { "Range", "How far objects are highlighted." }
E["olho.arc"]        = { "Direction", "Which direction around the character to look for objects." }
E["o.olho.arc=0"]    = { "Straight ahead", "Only what's directly in front of you." }
E["o.olho.arc=1"]    = { "Ahead", "A wide cone in front." }
E["o.olho.arc=2"]    = { "360 degrees", "Every direction." }
E["olho.glowOnly"]   = { "Glow only", "Keeps the game's (or another addon's) plate and only adds the glow." }
E["olho.exclusive"]  = { "Only highlighted targets", "Hides plates of objects that are not highlighted." }
E["olho.silhouette"] = { "Through the character", "The glow shows even behind your character (silhouette)." }
E["olho.hideInCombat"]   = { "Hide in combat", "Turns the glow off while fighting." }
E["olho.hideInInstance"] = { "Hide in instances", "Turns the glow off in dungeons and raids." }

E["sec.blizzard"]    = { "Blizzard interface", "Which original frames stay hidden." }
E["note.blizzard"]   = "Disabling any module in its own tab automatically restores Blizzard's original frame after reloading. Use these switches only for manual override (checked = hidden)."
E["hideBlizzard.actionBars"]   = { "Hide action bars", "Blizzard's main bar, XP/reputation and bottom bars." }
E["hideBlizzard.playerFrame"]  = { "Hide player frame", "Blizzard's player portrait and bars." }
E["hideBlizzard.targetFrame"]  = { "Hide target frame", "Blizzard's target portrait and bars." }
E["hideBlizzard.petFrame"]     = { "Hide pet frame", "Blizzard's pet portrait, bars and happiness icon." }
E["hideBlizzard.minimap"]      = { "Hide minimap", "Blizzard's minimap (queue and mail indicators remain)." }
E["hideBlizzard.buffs"]        = { "Hide buffs", "Blizzard's buffs, debuffs and weapon enchants." }
E["hideBlizzard.questTracker"] = { "Hide quest tracker", "Blizzard's quest list." }
E["hideBlizzard.partyFrames"]  = { "Hide party frames", "Blizzard's party frames." }
E["sec.skins"]       = { "Tooltips, Dialogs & Item Card", "New World style item card and AzaathUI look on tooltips and popups." }
E["sec.themeAccent"] = { "Accent Color", "Sets the highlight color used on active controls, selections, indicators and Edit Mode." }
E["theme.useClassAccent"] = { "Use class color as accent", "Automatically uses the current character's class color instead of a custom color." }
E["theme.accent"]         = { "Custom accent color", "Click the swatch to pick the highlight color for the config panel and editor." }
E["theme.font"]           = { "Global interface font", "Font used across registered addon panels and texts." }
E["theme.fontSize"]       = { "Base font size", "Default font size applied by the global theme." }
E["theme.fontOutline"]    = { "Text outline", "Outline/shadow flag applied by global text registries." }
E["o.theme.fontOutline=NONE"]         = { "None", "Clean text with subtle drop shadow." }
E["o.theme.fontOutline=OUTLINE"]      = { "Thin (Outline)", "Crisp 1px outline for maximum readability." }
E["o.theme.fontOutline=THICKOUTLINE"] = { "Thick", "Heavy outline for numbers and titles." }
E["o.theme.fontOutline=SHADOW"]       = { "Shadow", "No outline, drop shadow only." }
E["theme.statusbar"]      = { "Default statusbar texture", "Texture applied to statusbars registered with the global theme." }
E["theme.panelHairline"]  = { "Crisp hairline border", "Draws a 1px black inner border on modern panels for sharp contrast." }
E["btn.applyFontAll"]     = { "Apply font to all", "Propagates font, size and outline to chat, panels and registered texts.", "Apply now" }
E["sec.skinPresets"]     = { "Skin Presets (Full Set)", "Applies a coordinated set (frames, bars, bags, utility menu, party, nameplates and theme) into its own profile without overwriting your other setups. You can customize any part individually afterward." }
E["btn.presetModern"]     = { "Azaath Set", "Creates and activates the 'Azaath' profile with central HUD, XP diamond, Azaath bags, arcane menu and Azaath plates.", "Apply set" }
E["btn.presetElegancy"]   = { "Elegancy Set", "Creates and activates the 'Elegancy' profile with flat textures, 1px borders, class accent, aligned bars, clean tags and Elegancy bags.", "Apply set" }
E["btn.presetBdo"]        = { "Zerker (BDO) Set", "Creates and activates the 'Zerker' profile with top-left HUD, Zerker plates, minimalist menu and Azaath bags.", "Apply set" }
E["btn.presetBlizzard"]   = { "Blizzard Set", "Creates and activates the 'Blizzard' profile with classic bars, Blizzard player frame, round minimap and default game nameplates.", "Apply set" }

E["layoutContext"]            = { "Layout position context", "Allows storing separate Edit Mode positions for Solo, Party, Raid and PvP." }
E["o.layoutContext=auto"]     = { "Automatic", "Automatically switches between Solo, Party, Raid and PvP." }
E["o.layoutContext=solo"]     = { "Solo", "Use solo position overrides." }
E["o.layoutContext=party"]    = { "Party", "Use 5-man party position overrides." }
E["o.layoutContext=raid"]     = { "Raid", "Use raid position overrides." }
E["o.layoutContext=pvp"]      = { "PvP", "Use battleground/arena position overrides." }

E["sec.profileActive"]      = { "Your Profile", "Everything you customize on screen is automatically saved to the active profile." }
E["note.profiles"]          = "Each character uses the profile selected below. Whenever you switch profiles, the entire interface returns to exactly how it was last saved on that profile."
E["profile.active"]         = { "Profile in use", "Pick which profile to load on this character." }
E["profile.new"]            = { "Create a new profile", "Type a name (e.g. Tank, PvP, Alt) and click Create. It starts by copying your current setup." }
E["btn.createProfile"]      = "Create"
E["btn.profileReset"]       = { "Reset active profile to defaults", "Restores the current profile to factory defaults.", "Reset profile" }

E["sec.profileCopy"]        = { "Copy or Delete Another Profile", "Pull settings from another saved profile or remove profiles you no longer need." }
E["note.profileCopy"]       = "Choose which profile to copy from, pick all or just one area (e.g. only bars), and click Apply copy."
E["profile.modSource"]      = { "Copy from profile", "Source profile to read settings from." }
E["profile.modGroup"]       = { "What to copy", "Everything at once, or just one specific area." }
E["btn.copyModule"]         = { "Apply copy to current profile", "Copies the chosen settings into the profile you are using right now.", "Apply copy" }
E["profile.deleteSelect"]   = { "Delete an unused profile", "You can only delete profiles that are not currently active." }
E["btn.profileDelete"]      = { "Delete selected profile", "Permanently deletes the profile chosen above.", "Delete" }
E["o.profile.group=__all__"]    = "Everything (full profile)"
E["o.profile.group=theme"]      = "Theme & Colors"
E["o.profile.group=unitframes"] = "Unit Frames & Castbar"
E["o.profile.group=actionbars"] = "Action Bars & Micro Menu"
E["o.profile.group=auras"]      = "Auras (Buffs/Debuffs)"
E["o.profile.group=nameplates"] = "Nameplates"
E["o.profile.group=chat"]       = "Chat"
E["o.profile.group=inventory"]  = "Inventory & Trade"
E["o.profile.group=map"]        = "Map, Compass & Quests"
E["o.profile.group=loot"]       = "Loot & Celebrations"
E["o.profile.group=movers"]     = "Screen Positions"

E["sec.unitTags"]                 = { "Custom Texts (Tags)", "Replace default unit texts with bracket expressions. Leave blank to keep the skin default." }
E["note.tags"]                    = "Core tags: [name], [name:short], [name:medium], [classcolor], [health:cur], [health:current:short], [health:percent], [health:deficit], [health:current-percent], [healthcolor], [power:cur], [power:percent], [level], [smartlevel], [difficultycolor], [status], [target], [mouseover]. Ex.: [classcolor][name:medium] [difficultycolor][smartlevel]"
E["unitframes.player.healthTag"]  = { "Player health tag", "Ex.: [health:current:short] ([health:percent]) — blank keeps default." }
E["unitframes.target.nameTag"]    = { "Target name tag", "Ex.: [classcolor][name:medium] [difficultycolor][smartlevel] — blank keeps default." }
E["unitframes.target.healthTag"]  = { "Target health tag", "Ex.: [health:current-percent] — blank keeps default." }
E["skins.tooltips"]  = { "Azaath style tooltips", "Dark tooltips bordered by item rarity color." }
E["skins.popups"]    = { "Azaath style dialogs and menus", "Confirmation boxes and dropdown menus with the AzaathUI look." }
E["skins.itemCard"]  = { "Item card (New World)", "When hovering an item: rarity-colored header, highlighted item level, effects with icons and a footer with binding, durability and sell value." }
E["skins.itemCardSparks"] = { "Card sparks", "Sparks rising in the header; rarer items get more sparks." }
E["skins.itemCardScale"]  = { "Card size", "Scale of the item card." }

-- First Steps (Modules/Config/Setup.lua) --------------------------------------
E["sec.setup"]       = { "First Steps", "Initial setup wizard." }
E["btn.setup"]       = { "Setup Assistant", "Choose module by module between the addon look and Blizzard's, plus skin, bars and scale. Reopening keeps the rest of your settings. Shortcut: /azaath setup.", "Open assistant" }
E["setup.title"]     = "Setup Assistant"
E["setup.subtitle"]  = "Modules, camera, world and windows step by step"
E["setup.step.1"]    = "Welcome"
E["setup.step.2"]    = "Visual & HUD"
E["setup.step.3"]    = "Modules"
E["setup.step.4"]    = "Combat"
E["setup.step.5"]    = "Camera & Aim"
E["setup.step.6"]    = "World & Quests"
E["setup.step.7"]    = "Bags & Loot"
E["setup.step.8"]    = "Finish"
E["setup.prevStep"]  = "<- Previous Session"
E["setup.next"]      = "Next ->"
E["setup.skipStep"]  = "Skip this session ->"
E["setup.skipStepTip"] = "Discards changes made in this session only, keeps everything else, and advances to the next step."
E["setup.cancel"]    = "Close assistant"
E["setup.skipTip"]   = "Closes without applying anything. Reopen any time with /azaath setup or /azaath tutorial."
E["setup.jumpFinish"] = "Jump to Summary ->"
E["setup.finish"]    = "Finish Setup"
E["setup.applyReload"] = "Apply and Reload UI"
E["setup.applyReloadTip"] = "Saves all your choices and reloads the interface so changes marked with an orange diamond take effect."
E["setup.pending"]   = "%d change(s) need a reload"
E["setup.sessionBadge"] = "Session %d of %d"
E["setup.livePreview"]  = "Live Visual Preview"
E["setup.quickAction"]  = "Quick Action"
E["setup.testLive"]     = "Demonstrate on Screen Now"
E["setup.guideTitle"]   = "New Player Guide"
E["setup.clickToEdit"]  = "Click to jump back to this session and review or tweak settings."
E["setup.clickToJump"]  = "Click to jump straight to this session."
E["setup.status.done"]    = "Configured"
E["setup.status.skipped"] = "Skipped"

E["setup.pill.skin"]    = "HUD Skin"
E["setup.pill.bars"]    = "Action Bars"
E["setup.pill.scale"]   = "Scale"
E["setup.pill.reload"]  = "Reloads"
E["setup.pill.plates"]  = "Nameplates"
E["setup.pill.cast"]    = "Cast Bar"
E["setup.pill.dmg"]     = "Damage"
E["setup.pill.aim"]     = "Crosshair"
E["setup.pill.radial"]  = "Radial Wheel"
E["setup.pill.compass"] = "Compass"
E["setup.pill.path"]    = "Magic Path"
E["setup.pill.olho"]    = "Eye of Azaath"
E["setup.pill.bag"]     = "Bag Mode (B)"
E["setup.pill.beam"]    = "Loot Beam"
E["setup.pill.celeb"]   = "Celebration"

E["setup.test.cast"]   = "Test Cast"
E["setup.test.plates"] = "Test Plates"
E["setup.test.damage"] = "Test Damage"
E["setup.test.feed"]   = "Test Loot Feed"
E["setup.test.beam"]   = "Test Beam"
E["setup.test.celeb"]  = "Celebrate Loot"

E["setup.welcome.title"] = "Choose your starting point"
E["setup.welcome.body"]  = "Pick a ready-made preset and then customize, skip, or revisit every addon session at your own pace."
E["setup.welcome.foot"]  = "Nothing changes on your character until you finish on Session 8. You can skip or go back at any time."
E["setup.mode.full"]     = { "Full Azaath Experience", "Enables all 22 AzaathUI modules, New Modern skin, Minimalist bars, guided questing, styled loot and Classic Action Camera.", "Ideal if you want the complete addon suite ready right away." }
E["setup.mode.bdo"]      = { "Action RPG & Black Desert", "Top-left Zerker HUD leaving the center clear, Minimalist bars, reticle targeting and full Black Desert Camera & Physics.", "Recommended for fast over-the-shoulder combat with impact feedback." }
E["setup.mode.classic"]  = { "Enhanced Classic (Light)", "Keeps Blizzard bars, frames and camera while enabling World Map, Quest Guide, 3D Bags, New World Item Card, Eye and Loot.", "Great if you love Blizzard's classic feel with modern quality of life." }
E["setup.mode.custom"]   = { "Keep Current & Customize", "Preserves your character's current setup so you can fine-tune session by session.", "Pick this when revisiting specific modules without resetting your choices." }
E["setup.recommended"] = "Recommended"

E["setup.step2.title"] = "Visual Theme, Skin & HUD Scale"
E["setup.step2.desc"]  = "Pick your action bar and health frame look, bag theme and overall UI scale."
E["setup.step2.note"]  = "Hover any setting to preview its diagram on the right. Skins only change action bars and player/XP frames."
E["setup.step3.title"] = "Modules: AzaathUI vs Blizzard"
E["setup.step3.desc"]  = "Choose module by module between the AzaathUI design or Blizzard's original UI."
E["setup.step4.title"] = "Nameplates, Casting & Combat"
E["setup.step4.desc"]  = "Set up enemy nameplates (/azplates), cast spiral, floating damage and rotation helper."
E["setup.step4.note"]  = "Use the 'Demonstrate on Screen Now' buttons on the right to preview casts, plates and combat numbers live."
E["setup.step5.title"] = "Action Camera, Aim & Physics"
E["setup.step5.desc"]  = "Customize camera presets, quick bindings (V/F/G), reticle crosshair, click casting and physics."
E["setup.step5.note"]  = "Don't worry: every binding and slider remains editable under /azaath > Camera & Action."
E["setup.step6.title"] = "World, Compass, Quests & Eye"
E["setup.step6.desc"]  = "Enable the top compass, golden Magic Path trail, /lore guide, /olho object glow and NPC dialogs."
E["setup.step6.note"]  = "Eye of Azaath automatically highlights herbs, ore, chests and quest objects as you approach."
E["setup.step7.title"] = "Bags, Auction, Loot & Chat"
E["setup.step7.desc"]  = "Choose how bags open on the B key, auction prices, loot beams and epic celebrations."
E["setup.step7.note"]  = "Use the buttons on the right to preview the loot feed, corpse loot beams and rare loot celebration live."
E["setup.step8.title"] = "All Set — Guide & Summary"
E["setup.step8.desc"]  = "Review essential commands on the left or click any session on the right if you forgot to tweak something."

E["setup.guide.1.title"] = "How this Tutorial Works"
E["setup.guide.1.body"]  = "AzaathUI is modular: you decide which parts of the UI to replace. Pick a starting preset on the left and step through all 7 configurable sessions."
E["setup.guide.1.hint"]  = "Tip: on every session you can click 'Skip this session' to leave it untouched or 'Previous Session' to go back."
E["setup.guide.2.title"] = "Choosing Your Main Look"
E["setup.guide.2.body"]  = "New Modern centers health and XP below; Minimalist keeps the bars beside the health; Zerker clears the screen center; Blizzard keeps the classic frame."
E["setup.guide.2.hint"]  = "Tip: choices marked with an orange diamond require a UI reload (/reload) when you finish."
E["setup.guide.3.title"] = "22 Independent Modules"
E["setup.guide.3.body"]  = "Want AzaathUI's minimap with Blizzard's chat, or the unified 3D bag with classic bars? Every row toggles independently."
E["setup.guide.3.hint"]  = "Hover any module on the left to see where it appears in-game and its main shortcut."
E["setup.guide.4.title"] = "Clarity in Combat"
E["setup.guide.4.body"]  = "Nameplates display debuffs, enemy casts and execute markers. The center cast spiral keeps your eyes focused on the fight."
E["setup.guide.4.hint"]  = "Later you can open the full interactive nameplate designer by typing /azplates in chat."
E["setup.guide.5.title"] = "Playing Like an Action RPG"
E["setup.guide.5.body"]  = "Mouse Look steers the camera with mouse movement; reticle targeting selects what you face, and the Radial Menu (G) opens consumables."
E["setup.guide.5.hint"]  = "Beginner tip: enable Classic Action Camera and press V whenever you need the regular mouse cursor."
E["setup.guide.6.title"] = "Effortless World & Questing"
E["setup.guide.6.body"]  = "The top Compass points toward your objective, Magic Path draws a golden trail, and /lore recommends quest routes and dungeons."
E["setup.guide.6.hint"]  = "Customize 3D highlight colors and effects for herbs, ore and chests any time with /olho."
E["setup.guide.7.title"] = "3D Inventory & Memorable Loot"
E["setup.guide.7.body"]  = "Pressing B in Camera mode shows your 3D character beside gear and unified bags. Rare drops get vertical loot beams and alerts."
E["setup.guide.7.hint"]  = "Hover any item to show the New World style Item Card with rarity, item level and auction values."

E["setup.allAddon"]  = { "All Azaath", "Sets all 22 modules to the AzaathUI look." }
E["setup.allBlizz"]  = { "All Blizzard", "Sets all 22 modules to Blizzard's default UI." }
E["setup.count"]     = "%d of %d modules using AzaathUI"
E["setup.addon"]     = "Azaath"
E["setup.blizz"]     = "Blizzard"
E["setup.state.addon"] = "Currently set: AzaathUI look"
E["setup.state.blizz"] = "Currently set: Blizzard default"

E["setup.m.actionbars"]   = { "Action Bars", "Styled main, extra, stance and pet bars." }
E["setup.m.player"]       = { "Player Frame", "Your character's health, resource, level and portrait." }
E["setup.m.target"]       = { "Target Frame", "Health, name, level and status of your target." }
E["setup.m.pet"]          = { "Pet Frame", "Health, mana and happiness bar for your pet." }
E["setup.m.party"]        = { "Party Frames", "Group members on the left with health and class color." }
E["setup.m.auras"]        = { "Buffs & Debuffs", "Player buffs, debuffs and weapon enchants." }
E["setup.m.castbar"]      = { "Cast Bar", "Player cast spiral or bar and target cast bar." }
E["setup.m.nameplates"]   = { "Nameplates", "Enemy overhead bars with casts, auras and execute." }
E["setup.m.combattext"]   = { "Floating Damage", "Animated damage, healing and critical numbers." }
E["setup.m.minimap"]      = { "Minimap", "Azaath minimap with coordinates, clock and neat buttons." }
E["setup.m.worldmap"]     = { "World Map", "AzaathUI's custom world map on the M key." }
E["setup.m.questtracker"] = { "Quest Tracker", "Sleek on-screen quest and objective list." }
E["setup.m.inventory"]    = { "Unified Bag", "One-bag inventory on the B key with tabs and filters." }
E["setup.m.character"]    = { "3D Character", "3D model integrated with your equipment slots." }
E["setup.m.sheet"]        = { "Sanctuary (Sheet)", "C key sheet: attributes, skills, reputation and Grimoire." }
E["setup.m.talents"]      = { "Talent Crucible", "Redesigned talent trees with build preview." }
E["setup.m.spellbook"]    = { "Spellbook", "AzaathUI Grimoire replacing the default spellbook." }
E["setup.m.professions"]  = { "Artisan's Table", "Styled professions and crafting window." }
E["setup.m.dialog"]       = { "Cinematic Dialogs", "NPC and quest conversations with number key shortcuts." }
E["setup.m.loot"]         = { "Loot Window", "Custom loot frame and group roll bars." }
E["setup.m.merchant"]     = { "Merchants", "Clean vendor buy, sell and auto-repair window." }
E["setup.m.chat"]         = { "Chat", "Clean, transparent chat window with mouse scroll." }

E["setup.h.actionbars"]   = "Replaces bottom action bars and styles stance & pet bars."
E["setup.h.player"]       = "Automatically follows the Skin chosen in Session 2."
E["setup.h.target"]       = "Shows health, cast bar and important debuffs on your target."
E["setup.h.pet"]          = "Displays pet health and happiness near your player frame."
E["setup.h.party"]        = "Organizes up to 4 allies cleanly with class colors."
E["setup.h.auras"]        = "Buffs and debuffs are freely movable in any skin."
E["setup.h.nameplates"]   = "Use /azplates later to customize colors, auras and profiles."
E["setup.h.castbar"]      = "Shows your casts in the center (spiral or bar) plus target casts."
E["setup.h.combattext"]   = "Replaces or enhances default floating combat numbers."
E["setup.h.minimap"]      = "Gathers addon icons and adds exact coordinates."
E["setup.h.worldmap"]     = "Press M to open the custom world map with unexplored areas."
E["setup.h.questtracker"] = "Pairs with the /lore quest guide and Magic Path."
E["setup.h.inventory"]    = "Press B to view all bags unified in one clean panel."
E["setup.h.character"]    = "Displays your 3D character beside gear when opening bags."
E["setup.h.sheet"]        = "Press C to open Sanctuary with complete character stats."
E["setup.h.talents"]      = "Press N to plan and apply talents in the Crucible."
E["setup.h.spellbook"]    = "Press P to browse specializations and spells in the Grimoire."
E["setup.h.professions"]  = "Press K or open any profession to use Artisan's Table."
E["setup.h.dialog"]       = "Use keys 1-9 to pick replies and Spacebar to advance."
E["setup.h.merchant"]     = "Auto-sells gray junk and auto-repairs gear at vendors."
E["setup.h.loot"]         = "Shows all dropped items cleanly without covering your cursor."
E["setup.h.chat"]         = "Enables mouse-wheel scrolling and a sleek transparent frame."

E["setup.camPreset"] = { "Camera style", "Off keeps the normal game camera. Classic turns on the default Action Camera." }
E["o.setup.camPreset=off"]     = { "Off", "Normal game camera and cursor." }
E["o.setup.camPreset=classic"] = { "Classic", "Action Camera with the addon's default values." }
E["setup.why.cam"]   = "Pick a camera style (other than Off) to enable."
E["setup.sum.features"] = "Features on"
E["setup.sum.camera"] = "Action Camera"
E["setup.tips"]      = "Essential Commands & Keys"
E["setup.summary"]   = "Summary by Session (click to revisit)"
E["setup.tip.1"]     = "Opens the full /azaath panel with every setting."
E["setup.tip.2"]     = "Edit Mode: drag and resize any HUD element on screen."
E["setup.tip.3"]     = "Reopens this step-by-step tutorial any time."
E["setup.tip.5"]     = "Opens Eye of Azaath 3D Studio (gathering & glow)."
E["setup.tip.7"]     = "Opens the full Nameplates Visual Designer."
E["setup.tip.8"]     = "Opens Quest Guide, Leveling Routes and Dungeons."
E["setup.tip.9"]     = "Sanctuary (C), 3D Bag (B) and Azaath World Map (M)."
E["setup.tip.10"]    = "Toggle Mouse Look (your key), Interact (F) and Radial Wheel (G)."
E["setup.where"]     = "To reopen this tutorial later: type /azaath setup or /azaath tutorial, or click Wizard in /azaath."
E["setup.sum.addon"] = "Addon modules"
E["setup.sum.blizz"] = "Blizzard modules"
E["setup.sum.reload"] = "Reload the interface"
E["setup.sum.reloadN"] = "%d change(s) will take effect after reloading the interface"
E["setup.sum.none"]  = "No reload needed — everything applies immediately!"
E["setup.msg.combat"] = "the assistant will open as soon as combat ends."
E["setup.msg.done"]  = "assistant finished! Reopen any time with |cffe3c78b/azaath setup|r."
E["setup.msg.hint"]  = "full setup assistant at |cffe3c78b/azaath setup|r."

--==============================================================================
-- Modo de Edição (texto em português -> inglês)
--==============================================================================
local ED = U.EDITOR_EN
ED["Barra de Experiência (XP)"] = "Experience Bar (XP)"
ED["Largura (0 = Auto)"] = "Width (0 = Auto)"
ED["Altura da Barra"] = "Bar Height"
ED["Divisões (Segmentos)"] = "Segments"
ED["Bússola"] = "Compass"
ED["Largura"] = "Width"
ED["Altura"] = "Height"
ED["Campo de Visão (°)"] = "Field of View (°)"
ED["Vida e Mana (Jogador)"] = "Health and Mana (Player)"
ED["Altura da Vida"] = "Health Height"
ED["Altura do Recurso (Mana)"] = "Resource Height (Mana)"
ED["Quadro do Alvo"] = "Target Frame"
ED["Quadro Blizzard (Jogador)"] = "Blizzard Frame (Player)"
ED["Quadro Blizzard (Alvo)"] = "Blizzard Frame (Target)"
ED["Utilidades (Esq.)"] = "Utility Bar (Left)"
ED["Utilidades (Dir.)"] = "Utility Bar (Right)"
ED["Utilidades"] = "Utility"
ED["Quadro do Pet"] = "Pet Frame"
ED["Altura do Recurso (Pet)"] = "Resource Height (Pet)"
ED["Contador de Munições"] = "Ammo Counter"
ED["Tamanho do Ícone"] = "Icon Size"
ED["Alerta de Munição Baixa"] = "Low Ammo Alert"
ED["Tamanho da Fonte do Nome"] = "Name Font Size"
ED["Conjuração (Jogador)"] = "Cast Bar (Player)"
ED["Largura (barra) / Diâmetro (espiral)"] = "Width (bar) / Diameter (spiral)"
ED["Altura (barra)"] = "Height (bar)"
ED["Conjuração (Alvo)"] = "Cast Bar (Target)"
ED["Barra Blizzard (Completa)"] = "Blizzard Bar (Complete)"
ED["Barra 1 + Arte (Blizzard)"] = "Bar 1 + Art (Blizzard)"
ED["Acoplar"] = "Attach"
ED["Acoplar Elementos"] = "Attach Elements"
ED["Ativado"] = "On"
ED["Desativado"] = "Off"
ED["Acoplado: a barra inteira se move junto."] = "Attached: the whole bar moves together."
ED["Separado: arraste cada módulo no editor."] = "Detached: drag each module in the editor."
ED["Micromenu"] = "Micro Menu"
ED["Bolsas & Chaveiro"] = "Bags & Key Ring"
ED["Barra de Ação 1"] = "Action Bar 1"
ED["Barra de Ação 2"] = "Action Bar 2"
ED["Barra de Ação 3"] = "Action Bar 3"
ED["Barra de Ação 4"] = "Action Bar 4"
ED["Tamanho dos Botões"] = "Button Size"
ED["Colunas (Botões por linha)"] = "Columns (Buttons per row)"
ED["Botões por linha ou fileira"] = "Buttons per row or column"
ED["Botões na barra"] = "Buttons on the bar"
ED["Barras de Ação"] = "Action Bars"
ED["Barras"] = "Bars"
ED["Direção"] = "Direction"
ED["Horizontal"] = "Horizontal"
ED["Vertical"] = "Vertical"
ED["Botões por linha e total de botões: use o Inspetor."] = "Buttons per row and button count: use the Inspector."
ED["Mochila"] = "Bag"
ED["Tamanho do Botão"] = "Button Size"
ED["Barra de Postura"] = "Stance Bar"
ED["Barra de Pet"] = "Pet Bar"
ED["Minimapa"] = "Minimap"
ED["Tamanho"] = "Size"
ED["Buffs do Jogador"] = "Player Buffs"
ED["Debuffs do Jogador"] = "Player Debuffs"
ED["Tamanho dos Ícones"] = "Icon Size"
ED["Ícones por Linha"] = "Icons per Row"
ED["Ícones por Coluna"] = "Icons per Column"
ED["Crescimento"] = "Growth"
ED["Esq > Dir"] = "Left > Right"
ED["Dir > Esq"] = "Right > Left"
ED["Auras do Alvo"] = "Target Auras"
ED["Quadros de Grupo"] = "Party Frames"
ED["Altura da Barra de Vida"] = "Health Bar Height"
ED["Espaçamento entre Membros"] = "Member Spacing"
ED["Rastreador de Missões"] = "Quest Tracker"
ED["Altura Máxima"] = "Max Height"
ED["Micro Menu (Utilidades)"] = "Micro Menu (Utilities)"
ED["Espaçamento"] = "Spacing"
ED["Janela de Diálogo NPC"] = "NPC Dialog Window"
ED["Largura da Janela"] = "Window Width"
ED["Janela de Saque (Loot)"] = "Loot Window"
ED["Notificações de Saque"] = "Loot Notifications"
ED["Celebrações de Saque"] = "Loot Celebrations"
ED["Chat Azaath"] = "Azaath Chat"
ED["Largura do Chat"] = "Chat Width"
ED["Altura do Chat"] = "Chat Height"
ED["Inspetor de Elemento"] = "Element Inspector"
ED["Escala"] = "Scale"
ED["Posição Horizontal (X)"] = "Horizontal Position (X)"
ED["Posição Vertical (Y)"] = "Vertical Position (Y)"
ED["Centralizar X"] = "Center X"
ED["Resetar Elemento"] = "Reset Element"
ED["MODO DE EDIÇÃO AZAATHUI"] = "AZAATHUI EDIT MODE"
ED["Arraste = Mover · Canto = Redimensionar · Roda = Escala · Clique = Ajuste Fino"] = "Drag = Move · Corner = Resize · Wheel = Scale · Click = Fine Tune"
ED["Concluir"] = "Done"
ED["Menu /azaath"] = "/azaath Menu"
ED["Resetar Tudo"] = "Reset All"
ED["Grade"] = "Grid"
ED["Imã"] = "Snap"
ED["Tudo"] = "All"
ED["Unidades"] = "Units"
ED["Mundo"] = "World"
ED["Janelas"] = "Windows"
ED["Contexto: Auto"] = "Context: Auto"
ED["Contexto: Solo"] = "Context: Solo"
ED["Contexto: Grupo"] = "Context: Party"
ED["Contexto: Raide"] = "Context: Raid"
ED["Contexto: PvP"] = "Context: PvP"
ED["\n• Posição fixa nesta skin\n• Canto ou Roda: Dimensionar HUD\n• Clique esquerdo: Inspetor (setas movem 1 px)\n• Clique direito: Opções · Ctrl+Direito: Resetar\n• Shift+Direito: Ocultar alça"] =
    "\n• Fixed position in this skin\n• Corner or Wheel: Resize HUD\n• Left click: Inspector (arrows nudge 1 px)\n• Right click: Settings · Ctrl+Right: Reset\n• Shift+Right: Hide handle"
ED["\n• Arraste: Mover · Canto: Redimensionar\n• Roda do mouse: Escala\n• Clique esquerdo: Inspetor (setas movem 1 px)\n• Clique direito: Opções · Ctrl+Direito: Resetar\n• Shift+Direito: Ocultar alça"] =
    "\n• Drag: Move · Corner: Resize\n• Mouse wheel: Scale\n• Left click: Inspector (arrows nudge 1 px)\n• Right click: Settings · Ctrl+Right: Reset\n• Shift+Right: Hide handle"
ED["Arraste para redimensionar "] = "Drag to resize "
ED["AuraWatch (Classe)"] = "AuraWatch (Class)"
ED["Faixa de Informações"] = "DataTexts Strip"
ED["Largura da Faixa"] = "Strip Width"
ED["Altura da Faixa"] = "Strip Height"
ED["Âncora do Tooltip"] = "Tooltip Anchor"


--==============================================================================
-- TUTORIAL ILUSTRADO (Modules/Config/Tutorial.lua)
--==============================================================================
P["tut.title"]       = "Tutorial AzaathUI"
P["tut.key"]         = "Tecla %s"
P["tut.subtitle"]    = "Um passeio guiado por tudo o que o addon faz — e como deixar do seu jeito"
P["tut.chapter"]     = "Capítulo %d de %d"
P["tut.close"]       = "Fechar tutorial"
P["tut.next"]        = "Próximo"
P["tut.prev"]        = "Anterior"
P["tut.start"]       = "Começar o passeio"
P["tut.skipToEnd"]   = "Ir para a conclusão"
P["tut.finish"]      = "Concluir"
P["tut.applyReload"] = "Aplicar e recarregar"
P["tut.review"]      = "Rever os capítulos"
P["tut.reload"]      = "Pede /reload"
P["tut.pending"]     = "mudanças só valem depois de recarregar"
P["tut.needReload"]  = "Este estilo pede /reload para aparecer por completo."
P["tut.dot"]         = "Ponto %d"
P["tut.about"]       = "Sobre esta aba"
P["tut.legend"]      = "O que você está vendo"
P["tut.tip"]         = "Dica"
P["tut.current"]     = "Escolha atual"
P["tut.summary"]     = "Suas escolhas"
P["tut.quick"]       = "Abra agora"
P["tut.ready"]       = "Tudo pronto!"
P["tut.saved"]       = "Escolhas salvas"
P["tut.on"]          = "Ligado"
P["tut.off"]         = "Desligado"
P["tut.addon"]       = "Azaath"
P["tut.blizz"]       = "Blizzard"
P["tut.openGame"]    = "Abrir no jogo"
P["tut.clickRun"]    = "Clique para abrir."
P["tut.fullSetup"]   = "Abrir assistente completo"
P["tut.action.edit"]   = "Abrir Modo de Edição"
P["tut.action.plates"] = "Testar placas agora"
P["tut.action.bag"]    = "Abrir a mochila"
P["tut.quick.char"]    = "Ficha do personagem (C)"
P["tut.quick.bag"]     = "Mochila (B)"
P["tut.quick.plates"]  = "Editor de placas"
P["tut.quick.edit"]    = "Modo de Edição"

P["tut.g.1"] = "A ficha do personagem"
P["tut.g.2"] = "Seu personagem"
P["tut.g.3"] = "O mundo e a luta"
P["tut.g.4"] = "Ajustes finais"

P["tut.ch.welcome"]     = "Boas-vindas"
P["tut.ch.sanctuary"]   = "Santuário"
P["tut.ch.grimoire"]    = "Grimório"
P["tut.ch.talents"]     = "Talentos"
P["tut.ch.professions"] = "Ofícios"
P["tut.ch.reliquary"]   = "Relicário"
P["tut.ch.dungeons"]    = "Masmorras"
P["tut.ch.bars"]        = "Barras"
P["tut.ch.plates"]      = "Placas"
P["tut.ch.frames"]      = "Quadros"
P["tut.ch.bag"]         = "Mochila"
P["tut.ch.openmode"]    = "Como abrir"
P["tut.ch.world"]       = "Mundo & missões"
P["tut.ch.combat"]      = "Combate"
P["tut.ch.modules"]     = "Módulos"
P["tut.ch.shortcuts"]   = "Atalhos"
P["tut.ch.finish"]      = "Conclusão"
P["tut.ch.actioncam"]   = "Câmera Action"

-- Câmera Action ---------------------------------------------------------------
P["tut.p.actioncam.kick"]  = "AÇÃO"
P["tut.p.actioncam.title"] = "Câmera Action: o mouse no seu controle"
P["tut.p.actioncam.sub"]   = "Ligue ou desligue aqui mesmo, sem sair do tutorial."
P["tut.p.actioncam.body"]  = "A Câmera Action aproxima a câmera do ombro e deixa o mouse comandar o olhar. É ótima para combate, mas atrapalha quando você precisa clicar em janelas. Por isso o tutorial começa com ela desligada — e você escolhe o que fica valendo depois."
P["tut.p.actioncam.b1"]    = "A tecla escolhida segura ou alterna o mouse look: a câmera gira com o mouse."
P["tut.p.actioncam.b2"]    = "F interage com o alvo mirado, sem clique."
P["tut.p.actioncam.b3"]    = "G abre o menu radial; as teclas podem ser trocadas no jogo."
P["tut.p.actioncam.b4"]    = "Não há tecla padrão: clique ao lado em Teclas da Câmera Action para escolher a sua."
P["tut.p.actioncam.tip"]   = "O ajuste fino (ombro, mira, sensibilidade, física e menu radial) fica em /azaath > Câmera & Ação."
P["tut.cam.name"]          = "Câmera Action"
P["tut.cam.on"]            = "Ligada"
P["tut.cam.off"]           = "Desligada"
P["tut.cam.rule"]          = "Regra do tutorial: a Câmera Action começa desligada para você navegar com o mouse livre."
P["tut.cam.note"]          = "Ligue quando quiser: o mouse só é preso enquanto você usa o mouse look."
P["tut.cam.forced"]        = "Desligada automaticamente ao abrir o tutorial para o mouse ficar livre."
P["tut.cam.keys"]          = "Teclas da Câmera Action"
P["tut.cam.k1"]            = "Mouse look: clique para escolher a tecla; segure ou alterne para girar a câmera."
P["tut.cam.k2"]            = "Interagir com o alvo mirado, sem clicar."
P["tut.cam.k3"]            = "Menu radial (segure)."
P["tut.cam.panel"]         = "Abrir painel /azaath"
P["tut.cam.key"]           = "Tecla do mouse look"
P["tut.cam.keyHint"]       = "Clique e pressione a tecla ou botão do mouse desejado. ESC cancela; Backspace/Delete remove."
P["tut.cam.press"]         = "Pressione..."

-- Capa -----------------------------------------------------------------------
P["tut.p.welcome.kick"]  = "TUTORIAL INTERATIVO"
P["tut.p.welcome.title"] = "Bem-vindo ao AzaathUI"
P["tut.p.welcome.sub"]   = "Uma interface completa, feita à mão, para o World of Warcraft."
P["tut.p.welcome.body"]  = "Este passeio mostra cada canto do addon no seu ritmo: a ficha, as barras, as placas, os quadros e a mochila. Em cada capítulo você vê um print real da interface, entende o que cada parte faz e experimenta as opções na hora."
P["tut.p.welcome.chip1"] = "18 capítulos"
P["tut.p.welcome.chip2"] = "Prévia ao vivo"
P["tut.p.welcome.chip3"] = "PT-BR e EN"
P["tut.p.welcome.foot"]  = "Nada muda sem você escolher. Feche quando quiser: o que já estava configurado continua igual."
P["tut.p.welcome.cap"]   = "Santuário · a ficha do personagem (tecla C)"

-- Santuário ------------------------------------------------------------------
P["tut.p.sanctuary.kick"]  = "A FICHA · ABA 1"
P["tut.p.sanctuary.title"] = "Santuário: seu personagem em cena"
P["tut.p.sanctuary.sub"]   = "A tecla C abre a ficha; o Santuário é a primeira aba."
P["tut.p.sanctuary.body"]  = "O personagem aparece no centro, em um palco 3D, com o equipamento em volta. À direita ficam os atributos, os sinais vitais, a constelação alquímica e a telemetria de combate. Embaixo, a barra de poses troca a arma e a munição em exibição."
P["tut.p.sanctuary.b1"]    = "Onze abas no topo, de Santuário a Crônicas."
P["tut.p.sanctuary.b2"]    = "Equipamento à esquerda e à direita; clique para trocar."
P["tut.p.sanctuary.b3"]    = "Arsenal Salvo e Títulos ao lado de Atributos."
P["tut.p.sanctuary.tip"]   = "Passe o mouse em um atributo para ver de onde vem cada bônus. A aba Crônicas guarda o resumo do seu progresso."
P["tut.c.sanctuary.1"]     = "Onze abas: Santuário, Grimório, Talentos, Profissões, Relicário, Masmorras, Reputação, Perícias, Gladiador, Tesouro e Crônicas."
P["tut.c.sanctuary.2"]     = "As peças equipadas aparecem em volta do modelo; clique para trocar ou comparar."
P["tut.c.sanctuary.3"]     = "Atributos & Combate, Arsenal Salvo e Títulos no painel da direita."
P["tut.c.sanctuary.4"]     = "Poses, armas e munição: mude a cena do personagem sem sair da ficha."

-- Grimório -------------------------------------------------------------------
P["tut.p.grimoire.kick"]  = "A FICHA · ABA 2"
P["tut.p.grimoire.title"] = "Grimório: seu livro de feitiços"
P["tut.p.grimoire.sub"]   = "Abra com C ou P e vire as páginas."
P["tut.p.grimoire.body"]  = "O Grimório transforma o livro de feitiços em um grimório de verdade: capítulos por escola nos marcadores de couro, a árvore de técnicas na página esquerda e a inscrição completa do feitiço na direita. A Mesa de Runas, no canto, mostra as suas barras de ação reais."
P["tut.p.grimoire.b1"]    = "Cada medalhão é uma técnica; as linhas mostram o que abre o quê."
P["tut.p.grimoire.b2"]    = "A página direita traz custo, alcance, tempo e o diagrama do feitiço."
P["tut.p.grimoire.b3"]    = "A Mesa de Runas edita as barras 1, 2, 3 e lateral sem sair do livro."
P["tut.p.grimoire.tip"]   = "Os capítulos seguem a sua classe e especialização; técnica sem atalho aparece marcada no rodapé do livro."
P["tut.c.grimoire.1"]     = "Marcadores de couro: um capítulo por escola de magia."
P["tut.c.grimoire.2"]     = "Árvore de técnicas com os pré-requisitos ligados por linhas de tinta."
P["tut.c.grimoire.3"]     = "Inscrição do feitiço escolhido, com custo, alcance e descrição."
P["tut.c.grimoire.4"]     = "Mesa de Runas: arraste uma runa para montar as barras de ação."

-- Talentos -------------------------------------------------------------------
P["tut.p.talents.kick"]  = "A FICHA · ABA 3"
P["tut.p.talents.title"] = "Talentos: o Crisol de Azaath"
P["tut.p.talents.sub"]   = "Três ramos em volta de um núcleo."
P["tut.p.talents.body"]  = "O Crisol dispensa a grade antiga: você infunde essência nos nós ao redor do Núcleo Primordial. Cada nó aceita pontos até o seu limite e o painel da direita mostra o que o próximo ponto faz, quanto custa e as ações disponíveis."
P["tut.p.talents.b1"]    = "Sagrado, Proteção e Retribuição ficam à vista ao mesmo tempo."
P["tut.p.talents.b2"]    = "O contador de cada ramo mostra os pontos já investidos."
P["tut.p.talents.b3"]    = "Infundir +1 aplica; Selar Infusão guarda a build."
P["tut.p.talents.tip"]   = "Pode experimentar sem medo: Purificar Fluxo devolve os pontos do nó selecionado."
P["tut.c.talents.1"]     = "Núcleo Primordial: a essência que abastece os três ramos."
P["tut.c.talents.2"]     = "Nós do ramo; os acesos já receberam pontos."
P["tut.c.talents.3"]     = "Painel do nó: efeito atual, custo e o que o próximo ponto muda."
P["tut.c.talents.4"]     = "Infundir, purificar e selar a infusão."

-- Ofícios --------------------------------------------------------------------
P["tut.p.professions.kick"]  = "A FICHA · ABA 4"
P["tut.p.professions.title"] = "Ofícios: a oficina do artesão"
P["tut.p.professions.sub"]   = "Tecla K, ou pela ficha do personagem."
P["tut.p.professions.body"]  = "A aba reúne todas as profissões em uma bancada só. A coluna da esquerda troca de ofício; os contadores dizem o que está pronto, o que sobe a perícia e o que falta pouco. As receitas viram cartas com os materiais e o altar à direita mostra o resultado em círculo."
P["tut.p.professions.b1"]    = "Busca, dificuldade e favoritas filtram na hora."
P["tut.p.professions.b2"]    = "Cada carta mostra os materiais que faltam (0/1, 2/4...)."
P["tut.p.professions.b3"]    = "Criar, parar, favoritar e linkar direto do altar."
P["tut.p.professions.tip"]   = "Abrir Ofício alterna entre as profissões sem fechar a ficha; a barra de criação pode ser interrompida em Parar."
P["tut.c.professions.1"]     = "Medalhões das profissões, com o anel de progresso da perícia."
P["tut.c.professions.2"]     = "Trilhas rápidas: prontas, sobem perícia, falta pouco e favoritas."
P["tut.c.professions.3"]     = "Receitas em cartas: a cor indica a chance de subir e as bolinhas, os materiais."
P["tut.c.professions.4"]     = "Altar: resultado, materiais em círculo e a barra de criação."

-- Relicário ------------------------------------------------------------------
P["tut.p.reliquary.kick"]  = "A FICHA · ABA 5"
P["tut.p.reliquary.title"] = "Relicário: todo o espólio do jogo"
P["tut.p.reliquary.sub"]   = "Busque por item, chefe, zona ou receita."
P["tut.p.reliquary.body"]  = "O Relicário é um catálogo de tudo o que pode cair no jogo. Filtre por nível, raridade e origem, navegue pela árvore de categorias e veja cada item em uma carta com a chance de drop em anel. À direita, o card completo mostra atributos, onde obter e o Provador 3D."
P["tut.p.reliquary.b1"]    = "Cada carta traz iLvl, tipo, origem e a porcentagem de queda."
P["tut.p.reliquary.b2"]    = "Favoritar guarda o item na sua lista pessoal."
P["tut.p.reliquary.b3"]    = "O Provador 3D gira a arma ou a armadura na hora."
P["tut.p.reliquary.tip"]   = "A chance em anel é a mesma da aba Masmorras; use o filtro Só o que eu uso para esconder o resto."
P["tut.c.reliquary.1"]     = "Busca, escopo (mundo aberto, masmorra/raide, profissão) e nível."
P["tut.c.reliquary.2"]     = "Árvore de categorias com a contagem de itens."
P["tut.c.reliquary.3"]     = "Cartas com a chance de drop em anel e a origem."
P["tut.c.reliquary.4"]     = "Card do item, onde obter e a chance detalhada."

-- Masmorras ------------------------------------------------------------------
P["tut.p.dungeons.kick"]  = "A FICHA · ABA 6"
P["tut.p.dungeons.title"] = "Masmorras: catálogo, chefes e espólio"
P["tut.p.dungeons.sub"]   = "Tudo em uma página só."
P["tut.p.dungeons.body"]  = "O catálogo lista masmorras e raides com nível, chefes e missões. Ao escolher uma, a arte do lugar ocupa o painel central; à direita ficam os chefes e, embaixo, o espólio com a chance de cada item. Os filtros mostram só o que serve para a sua classe e só o que é melhoria."
P["tut.p.dungeons.b1"]    = "Onze locais com arte, faixa de nível e contagem de chefes."
P["tut.p.dungeons.b2"]    = "Rail de chefes: clique para ver o loot de cada um."
P["tut.p.dungeons.b3"]    = "Filtros por classe, melhorias e fila de espera."
P["tut.p.dungeons.tip"]   = "Shift + clique linka o item no chat; a estrela marca o item como favorito."
P["tut.c.dungeons.1"]     = "Catálogo com busca e a arte de cada masmorra."
P["tut.c.dungeons.2"]     = "Herói do local: nome, nível, chefes, missões e itens."
P["tut.c.dungeons.3"]     = "Rail de chefes, com a quantidade de itens de cada um."
P["tut.c.dungeons.4"]     = "Espólio do chefe com a chance em anel e a marca de melhoria."

-- Barras ---------------------------------------------------------------------
P["tut.p.bars.kick"]  = "SEU PERSONAGEM"
P["tut.p.bars.title"] = "Barras de ação: três estilos"
P["tut.p.bars.sub"]   = "Clique em um estilo e veja a arte mudar na hora."
P["tut.p.bars.body"]  = "As barras guardam as suas teclas e habilidades. O estilo muda só a arte e o encaixe: a função é a mesma, com quatro barras, postura, pet e a barra 4 na página 7. No Modo de Edição você arrasta cada barra e ajusta colunas, tamanho e escala."
P["tut.p.bars.b1"]    = "Minimalist: botões lisos, barra 1 à direita e barra 2 à esquerda da vida."
P["tut.p.bars.b2"]    = "NextGen: octógonos com faixa de vidro, doze teclas de cada lado."
P["tut.p.bars.b3"]    = "Blizzard: réplica da barra clássica, com grifos, XP, micromenu e bolsas."
P["tut.p.bars.note"]  = "A arte escolhida aparece por completo depois de /reload; o botão da conclusão faz isso por você."
P["tut.p.bars.tip"]   = "No Modo de Edição (/azaath edit), arraste cada barra, puxe o canto para redimensionar e use a roda para a escala."
P["tut.v.bars.az"]       = "Minimalist"
P["tut.v.bars.split"]    = "NextGen"
P["tut.v.bars.blizzard"] = "Blizzard"

-- Placas ---------------------------------------------------------------------
P["tut.p.plates.kick"]  = "SEU PERSONAGEM"
P["tut.p.plates.title"] = "Placas: o inimigo bem legível"
P["tut.p.plates.sub"]   = "Quatro visuais; o Azaath cuida do resto."
P["tut.p.plates.body"]  = "As placas ficam sobre a cabeça dos inimigos e trazem nome, vida, nível, conjuração e os seus efeitos. O visual muda a moldura e a tipografia sem perder a leitura de combate. O teste abaixo mostra uma placa de exemplo na hora."
P["tut.p.plates.b1"]    = "Azaath Tinta: nome espaçado, pincel e tinta, losango de nível e asas nas elites."
P["tut.p.plates.b2"]    = "Moderno: barra limpa, ícone de dragão e porcentagem."
P["tut.p.plates.b3"]    = "Zerker e Minimalista: paralelogramo líquido e pílula fina, como no Black Desert."
P["tut.p.plates.note"]  = "A troca de placas é ao vivo: olhe para um inimigo ou use o teste abaixo."
P["tut.p.plates.tip"]   = "/azplates abre o editor: largura, fonte, efeitos e posição de cada elemento."
P["tut.v.plates.auto"]    = "Moderno"
P["tut.v.plates.azaath"]  = "Azaath Tinta"
P["tut.v.plates.zerker"]  = "Zerker"
P["tut.v.plates.minimal"] = "Minimalista"

-- Quadros --------------------------------------------------------------------
P["tut.p.frames.kick"]  = "SEU PERSONAGEM"
P["tut.p.frames.title"] = "Quadros de vida: três identidades"
P["tut.p.frames.sub"]   = "A mesma informação, três artes."
P["tut.p.frames.body"]  = "O quadro do jogador mostra vida, recurso, nível e XP. A skin troca a arte e a posição, mas os números continuam os mesmos. A skin também vale para as barras de ação e para o quadro do alvo."
P["tut.p.frames.b1"]    = "Azaath: vida larga no centro inferior, losango de nível e XP embaixo."
P["tut.p.frames.b2"]    = "Zerker: canto superior esquerdo, losango com nível, vida vermelha e recurso em seta."
P["tut.p.frames.b3"]    = "Blizzard: cópia fiel do quadro clássico, com borda de Paladino."
P["tut.p.frames.note"]  = "A skin vale para o quadro do jogador e para as barras de ação."
P["tut.p.frames.tip"]   = "A skin não altera minimapa, ficha, mochila, chat nem placas: só barras e quadro do jogador."
P["tut.v.frames.modern"]   = "Azaath"
P["tut.v.frames.bdo"]      = "Zerker"
P["tut.v.frames.blizzard"] = "Blizzard"

-- Mochila --------------------------------------------------------------------
P["tut.p.bag.kick"]  = "SEU PERSONAGEM"
P["tut.p.bag.title"] = "Mochila: duas peles"
P["tut.p.bag.sub"]   = "Azaath ou o visual padrão."
P["tut.p.bag.body"]  = "A mochila unifica as bolsas 0–4 em um painel só, com seções por tipo, busca, ordenação e o dinheiro no rodapé. O visual Azaath troca o cabeçalho e as molduras; o Padrão mantém o painel escuro original."
P["tut.p.bag.b1"]    = "Categorias recolhíveis com contador (Armas, Consumíveis, Materiais...)."
P["tut.p.bag.b2"]    = "Busca, ordenar e favoritos no topo."
P["tut.p.bag.b3"]    = "Itens de missão com losango e contador de espaço livre."
P["tut.p.bag.note"]  = "A pele escolhida aparece depois de /reload."
P["tut.p.bag.tip"]   = "A mochila soma as bolsas e mantém o que não couber no correio; nada se perde ao fechar."
P["tut.v.bag.azaath"]  = "Azaath"
P["tut.v.bag.classic"] = "Padrão"

-- Como abrir -----------------------------------------------------------------
P["tut.p.openmode.kick"]  = "SEU PERSONAGEM"
P["tut.p.openmode.title"] = "Como abrir a mochila"
P["tut.p.openmode.sub"]   = "A tecla B, do seu jeito."
P["tut.p.openmode.body"]  = "A tecla B abre a mochila. Você escolhe o que acontece junto: girar a câmera para o personagem com o equipamento em volta, mostrar um painel de equipamento ao lado ou abrir só as bolsas."
P["tut.p.openmode.b1"]    = "Personagem (câmera): a câmera gira e o equipamento aparece no modelo."
P["tut.p.openmode.b2"]    = "Painel Equipado: equipamento ao lado da mochila, sem mexer na câmera."
P["tut.p.openmode.b3"]    = "Só a mochila: as bolsas e nada mais."
P["tut.p.openmode.note"]  = "A forma de abrir vale na próxima vez que você apertar B."
P["tut.p.openmode.tip"]   = "No modo câmera, o menu radial (G) fica embaixo do personagem; no modo painel, ele acompanha o painel."
P["tut.v.openmode.camera"] = "Personagem (câmera)"
P["tut.v.openmode.panel"]  = "Painel Equipado"
P["tut.v.openmode.bags"]   = "Só a mochila"

-- Mundo & missões ------------------------------------------------------------
P["tut.p.world.kick"]  = "O MUNDO"
P["tut.p.world.title"] = "Mapa, bússola e missões"
P["tut.p.world.sub"]   = "Tudo alimentado pelos dados do próprio cliente."
P["tut.p.world.body"]  = "O Azaath substitui o mapa, o minimapa e o rastreador por uma versão própria. A bússola no topo mostra o rumo e a subzona; o mapa-múndi tem vista de terreno e de arte; as missões viram caminho no mundo. Ligue só o que combina com o seu jeito de jogar."
P["tut.p.world.tip"]   = "A tecla M abre o mapa. O Olho brilha no objeto mirado e marca coletas no minimapa (/olho)."
P["tut.card.world.1"]  = "Bússola"
P["tut.card.world.1d"] = "Rumo, letras cardeais e o nome da subzona no topo da tela."
P["tut.card.world.2"]  = "Minimapa"
P["tut.card.world.2d"] = "Mapa redondo com coordenadas, relógio e ícones de coleta."
P["tut.card.world.3"]  = "Mapa-múndi"
P["tut.card.world.3d"] = "Vista de terreno e arte, com zoom contínuo e áreas exploradas."
P["tut.card.world.4"]  = "Rastreador"
P["tut.card.world.4d"] = "Missões com objetivos, distância e seta de direção."
P["tut.card.world.5"]  = "Caminho mágico"
P["tut.card.world.5d"] = "Uma trilha luminosa no chão até o objetivo da missão."
P["tut.card.world.6"]  = "Olho de Azaath"
P["tut.card.world.6d"] = "Brilho no objeto mirado e ícones de coleta no minimapa."

-- Combate --------------------------------------------------------------------
P["tut.p.combat.kick"]  = "A LUTA"
P["tut.p.combat.title"] = "Combate: leia a luta"
P["tut.p.combat.sub"]   = "Conjuração, auras, dano flutuante e saque."
P["tut.p.combat.body"]  = "Cada elemento foi desenhado para você não perder o que importa no meio da luta. Ligue e desligue os cartões abaixo para montar o seu painel de combate. O restante fica no painel /azaath."
P["tut.p.combat.tip"]   = "Cada cartão é salvo na hora; quando a mudança pede /reload, o rodapé avisa. O ajuste fino fica em /azaath > Combate."
P["tut.card.combat.1"]  = "Conjuração"
P["tut.card.combat.1d"] = "Barra com escola, tempo e interrupção, no jogador e no alvo."
P["tut.card.combat.2"]  = "Auras"
P["tut.card.combat.2d"] = "Seus buffs e debuffs com duração e pilhas."
P["tut.card.combat.3"]  = "Dano flutuante"
P["tut.card.combat.3d"] = "Números de dano e cura no estilo Azaath, com ícones por escola."
P["tut.card.combat.4"]  = "Assistente de rotação"
P["tut.card.combat.4d"] = "A próxima habilidade sugerida, sem apertar por você."
P["tut.card.combat.5"]  = "Facho de loot"
P["tut.card.combat.5d"] = "Um feixe de luz marca o item raro no chão."
P["tut.card.combat.6"]  = "Celebração"
P["tut.card.combat.6d"] = "Cards cinematográficos para itens épicos e lendários."

-- Módulos --------------------------------------------------------------------
P["tut.p.modules.kick"]  = "AJUSTES"
P["tut.p.modules.title"] = "Azaath ou Blizzard, módulo por módulo"
P["tut.p.modules.sub"]   = "Você não precisa escolher tudo ou nada."
P["tut.p.modules.body"]  = "Cada módulo pode ficar com a nossa versão ou com a da Blizzard. As escolhas abaixo são as que mais mudam o dia a dia; o assistente completo cobre os 22 módulos, incluindo pet, grupo, auras, conjuração, chat, saque e leilão."
P["tut.p.modules.note"]  = "Os 14 módulos restantes (pet, grupo, auras, conjuração, dano, chat, saque, leilão, mercador, diálogo, entre outros) ficam no assistente completo."
P["tut.p.modules.tip"]   = "O que ficar na Blizzard continua funcionando normalmente; o Azaath apenas não desenha por cima."

-- Atalhos --------------------------------------------------------------------
P["tut.p.shortcuts.kick"]  = "AJUSTES"
P["tut.p.shortcuts.title"] = "Atalhos e comandos"
P["tut.p.shortcuts.sub"]   = "Os principais atalhos e o comando que abre cada parte."
P["tut.p.shortcuts.body"]  = "Todos os atalhos podem ser trocados no jogo, em Opções > Teclas. Clique em uma linha para abrir o recurso na hora."
P["tut.p.shortcuts.tip"]   = "No Modo de Edição: arraste para mover, canto para redimensionar, roda para escala e clique para ajustes finos."
P["tut.cmd.1"]  = "Ficha do personagem"
P["tut.cmd.2"]  = "Grimório (livro de feitiços)"
P["tut.cmd.3"]  = "Ofícios (profissões)"
P["tut.cmd.4"]  = "Mochila"
P["tut.cmd.5"]  = "Mapa-múndi"
P["tut.cmd.6"]  = "Mouse look (câmera action)"
P["tut.cmd.7"]  = "Interagir com o alvo"
P["tut.cmd.8"]  = "Menu radial"
P["tut.cmd.9"]  = "Painel de configuração"
P["tut.cmd.10"] = "Modo de Edição"
P["tut.cmd.11"] = "Este tutorial"
P["tut.cmd.12"] = "Assistente completo"
P["tut.cmd.13"] = "Editor de placas de nome"
P["tut.cmd.14"] = "Olho de Azaath"
P["tut.cmd.15"] = "Crônicas de saque"
P["tut.cmd.16"] = "Fecha a janela atual"

-- Conclusão ------------------------------------------------------------------
P["tut.p.finish.kick"]  = "ÚLTIMO CAPÍTULO"
P["tut.p.finish.title"] = "Tudo pronto"
P["tut.p.finish.sub"]   = "Suas escolhas já estão salvas."
P["tut.p.finish.body"]  = "O que você mudou neste passeio já está valendo. As opções marcadas com o losango laranja só aparecem por completo depois de recarregar a interface; o botão abaixo faz isso."
P["tut.p.finish.where"] = "Para reabrir depois: /azaath tutorial, ou o botão Tutorial no topo do painel /azaath."
P["tut.p.finish.foot"]  = "Você pode voltar a qualquer capítulo pela lista da esquerda. Nada aqui apaga o restante das suas configurações."
P["tut.sum.1"]  = "Skin do jogador"
P["tut.sum.1d"] = "Barras de ação e quadro do personagem"
P["tut.sum.2"]  = "Barras de ação"
P["tut.sum.2d"] = "Arte e encaixe das quatro barras"
P["tut.sum.3"]  = "Placas de nome"
P["tut.sum.3d"] = "Visual das placas dos inimigos"
P["tut.sum.4"]  = "Mochila"
P["tut.sum.4d"] = "Pele do inventário"
P["tut.sum.5"]  = "Abrir a mochila"
P["tut.sum.5d"] = "O que aparece junto com as bolsas"
P["tut.sum.6"]  = "Módulos Azaath"
P["tut.sum.6d"] = "Quantos dos 8 em destaque estão ativos"
P["tut.sum.7"]  = "Câmera Action"
P["tut.sum.7d"] = "Ligada ou desligada no tutorial"

-- Mensagens ------------------------------------------------------------------
P["tut.msg.combat"] = "o tutorial abre assim que você sair do combate."
P["tut.msg.done"]   = "tutorial concluído! Reabra quando quiser com |cffe3c78b/azaath tutorial|r."
P["tut.msg.hint"]   = "novo tutorial ilustrado em |cffe3c78b/azaath tutorial|r."

--==============================================================================
-- ENUS
--==============================================================================
E["tut.title"]       = "AzaathUI Tutorial"
E["tut.key"]         = "Key %s"
E["tut.subtitle"]    = "A guided tour of everything the addon does — and how to make it yours"
E["tut.chapter"]     = "Chapter %d of %d"
E["tut.close"]       = "Close tutorial"
E["tut.next"]        = "Next"
E["tut.prev"]        = "Back"
E["tut.start"]       = "Start the tour"
E["tut.skipToEnd"]   = "Go to the summary"
E["tut.finish"]      = "Finish"
E["tut.applyReload"] = "Apply and reload"
E["tut.review"]      = "Review chapters"
E["tut.reload"]      = "Needs /reload"
E["tut.pending"]     = "changes take effect after reloading"
E["tut.needReload"]  = "This style needs /reload to show completely."
E["tut.dot"]         = "Point %d"
E["tut.about"]       = "About this tab"
E["tut.legend"]      = "What you are seeing"
E["tut.tip"]         = "Tip"
E["tut.current"]     = "Current choice"
E["tut.summary"]     = "Your choices"
E["tut.quick"]       = "Open now"
E["tut.ready"]       = "All set!"
E["tut.saved"]       = "Choices saved"
E["tut.on"]          = "On"
E["tut.off"]         = "Off"
E["tut.addon"]       = "Azaath"
E["tut.blizz"]       = "Blizzard"
E["tut.openGame"]    = "Open in game"
E["tut.clickRun"]    = "Click to open."
E["tut.fullSetup"]   = "Open full setup assistant"
E["tut.action.edit"]   = "Open Edit Mode"
E["tut.action.plates"] = "Test nameplates now"
E["tut.action.bag"]    = "Open the bags"
E["tut.quick.char"]    = "Character sheet (C)"
E["tut.quick.bag"]     = "Bags (B)"
E["tut.quick.plates"]  = "Nameplate editor"
E["tut.quick.edit"]    = "Edit Mode"

E["tut.g.1"] = "The character sheet"
E["tut.g.2"] = "Your character"
E["tut.g.3"] = "The world and the fight"
E["tut.g.4"] = "Finishing touches"

E["tut.ch.welcome"]     = "Welcome"
E["tut.ch.sanctuary"]   = "Sanctuary"
E["tut.ch.grimoire"]    = "Grimoire"
E["tut.ch.talents"]     = "Talents"
E["tut.ch.professions"] = "Crafts"
E["tut.ch.reliquary"]   = "Reliquary"
E["tut.ch.dungeons"]    = "Dungeons"
E["tut.ch.bars"]        = "Action bars"
E["tut.ch.plates"]      = "Nameplates"
E["tut.ch.frames"]      = "Unit frames"
E["tut.ch.bag"]         = "Bags"
E["tut.ch.openmode"]    = "Open mode"
E["tut.ch.world"]       = "World & quests"
E["tut.ch.combat"]      = "Combat"
E["tut.ch.modules"]     = "Modules"
E["tut.ch.shortcuts"]   = "Shortcuts"
E["tut.ch.finish"]      = "Summary"
E["tut.ch.actioncam"]   = "Action Camera"

E["tut.p.actioncam.kick"]  = "ACTION"
E["tut.p.actioncam.title"] = "Action Camera: your mouse, your call"
E["tut.p.actioncam.sub"]   = "Turn it on or off right here, without leaving the tutorial."
E["tut.p.actioncam.body"]  = "The Action Camera pulls the camera to your shoulder and lets the mouse steer your view. It shines in combat but gets in the way when you need to click windows. That is why the tutorial starts with it off — and you choose what stays afterwards."
E["tut.p.actioncam.b1"]    = "Your chosen key holds or toggles mouse look: the camera follows your mouse."
E["tut.p.actioncam.b2"]    = "F interacts with the targeted object, no clicking."
E["tut.p.actioncam.b3"]    = "G opens the radial menu; keys can be rebound in game."
E["tut.p.actioncam.b4"]    = "There is no default key: click under Action Camera keys below to choose yours."
E["tut.p.actioncam.tip"]   = "Fine tuning (shoulder, reticle, sensitivity, physics and radial menu) lives in /azaath > Camera & Action."
E["tut.cam.name"]          = "Action Camera"
E["tut.cam.on"]            = "On"
E["tut.cam.off"]           = "Off"
E["tut.cam.rule"]          = "Tutorial rule: the Action Camera starts off so you can navigate with a free mouse."
E["tut.cam.note"]          = "Turn it on whenever you like: the mouse is only captured while mouse look is active."
E["tut.cam.forced"]        = "Turned off automatically when the tutorial opens, so the mouse stays free."
E["tut.cam.keys"]          = "Action Camera keys"
E["tut.cam.k1"]            = "Mouse look: click to choose your key; hold or toggle it to steer the camera."
E["tut.cam.k2"]            = "Interact with the targeted object, no clicking."
E["tut.cam.k3"]            = "Radial menu (hold)."
E["tut.cam.panel"]         = "Open /azaath panel"
E["tut.cam.key"]           = "Mouse look key"
E["tut.cam.keyHint"]       = "Click and press the key or mouse button you want. ESC cancels; Backspace/Delete clears."
E["tut.cam.press"]         = "Press..."

E["tut.p.welcome.kick"]  = "INTERACTIVE TUTORIAL"
E["tut.p.welcome.title"] = "Welcome to AzaathUI"
E["tut.p.welcome.sub"]   = "A complete, hand-crafted interface for World of Warcraft."
E["tut.p.welcome.body"]  = "This tour walks through every corner of the addon at your own pace: the character sheet, action bars, nameplates, unit frames and bags. Each chapter shows a real screenshot, explains what each part does and lets you try the options right away."
E["tut.p.welcome.chip1"] = "18 chapters"
E["tut.p.welcome.chip2"] = "Live preview"
E["tut.p.welcome.chip3"] = "PT-BR & EN"
E["tut.p.welcome.foot"]  = "Nothing changes unless you choose it. Close it any time: your current setup stays as it is."
E["tut.p.welcome.cap"]   = "Sanctuary · the character sheet (C)"

E["tut.p.sanctuary.kick"]  = "THE SHEET · TAB 1"
E["tut.p.sanctuary.title"] = "Sanctuary: your character on stage"
E["tut.p.sanctuary.sub"]   = "Press C to open the sheet; Sanctuary is the first tab."
E["tut.p.sanctuary.body"]  = "Your character stands in the center on a 3D stage, gear around the model. On the right are attributes, vitals, the alchemical constellation and combat telemetry. At the bottom, the pose bar swaps the displayed weapon and ammo."
E["tut.p.sanctuary.b1"]    = "Eleven tabs across the top, from Sanctuary to Chronicles."
E["tut.p.sanctuary.b2"]    = "Gear on the left and right; click to swap."
E["tut.p.sanctuary.b3"]    = "Saved Arsenal and Titles beside Attributes."
E["tut.p.sanctuary.tip"]   = "Hover an attribute to see where each bonus comes from. The Chronicles tab keeps a summary of your progress."
E["tut.c.sanctuary.1"]     = "Eleven tabs: Sanctuary, Grimoire, Talents, Crafts, Reliquary, Dungeons, Reputation, Skills, Gladiator, Treasury and Chronicles."
E["tut.c.sanctuary.2"]     = "Equipped pieces surround the model; click to swap or compare."
E["tut.c.sanctuary.3"]     = "Attributes & Combat, Saved Arsenal and Titles on the right panel."
E["tut.c.sanctuary.4"]     = "Poses, weapons and ammo: change the scene without leaving the sheet."

E["tut.p.grimoire.kick"]  = "THE SHEET · TAB 2"
E["tut.p.grimoire.title"] = "Grimoire: your spellbook"
E["tut.p.grimoire.sub"]   = "Open with C or P and turn the pages."
E["tut.p.grimoire.body"]  = "The Grimoire turns the spellbook into an actual grimoire: school chapters on the leather bookmarks, the technique tree on the left page and the full spell inscription on the right. The Rune Table in the corner mirrors your real action bars."
E["tut.p.grimoire.b1"]    = "Each medallion is a technique; lines show what unlocks what."
E["tut.p.grimoire.b2"]    = "The right page lists cost, range, cast time and the spell diagram."
E["tut.p.grimoire.b3"]    = "The Rune Table edits bars 1, 2, 3 and the side bar without leaving the book."
E["tut.p.grimoire.tip"]   = "Chapters follow your class and specialization; techniques without a keybind are marked in the footer."
E["tut.c.grimoire.1"]     = "Leather bookmarks: one chapter per school of magic."
E["tut.c.grimoire.2"]     = "Technique tree with prerequisites linked by ink lines."
E["tut.c.grimoire.3"]     = "Inscription of the chosen spell, with cost, range and description."
E["tut.c.grimoire.4"]     = "Rune Table: drag a rune to build your action bars."

E["tut.p.talents.kick"]  = "THE SHEET · TAB 3"
E["tut.p.talents.title"] = "Talents: the Azaath Crucible"
E["tut.p.talents.sub"]   = "Three branches around one core."
E["tut.p.talents.body"]  = "The Crucible drops the old grid: you infuse essence into the nodes around the Primordial Core. Each node takes points up to its cap and the right panel shows what the next point does, what it costs and the available actions."
E["tut.p.talents.b1"]    = "Holy, Protection and Retribution are all visible at once."
E["tut.p.talents.b2"]    = "Each branch counter shows the points already invested."
E["tut.p.talents.b3"]    = "Infuse +1 applies; Seal Infusion saves the build."
E["tut.p.talents.tip"]   = "Experiment freely: Purify Flow refunds the selected node's points."
E["tut.c.talents.1"]     = "Primordial Core: the essence feeding all three branches."
E["tut.c.talents.2"]     = "Branch nodes; lit ones already have points."
E["tut.c.talents.3"]     = "Node panel: current effect, cost and what the next point changes."
E["tut.c.talents.4"]     = "Infuse, purify and seal the infusion."

E["tut.p.professions.kick"]  = "THE SHEET · TAB 4"
E["tut.p.professions.title"] = "Crafts: the artisan's workshop"
E["tut.p.professions.sub"]   = "Press K, or open it from the sheet."
E["tut.p.professions.body"]  = "The tab gathers every profession on one bench. The left column switches crafts; the counters show what is ready, what raises skill and what is close. Recipes become cards with their materials, and the altar on the right shows the result in a circle."
E["tut.p.professions.b1"]    = "Search, difficulty and favorites filter instantly."
E["tut.p.professions.b2"]    = "Each card shows the missing materials (0/1, 2/4...)."
E["tut.p.professions.b3"]    = "Craft, stop, favorite and link straight from the altar."
E["tut.p.professions.tip"]   = "Open Craft switches professions without closing the sheet; the craft bar can be stopped at any time."
E["tut.c.professions.1"]     = "Profession medallions with the skill progress ring."
E["tut.c.professions.2"]     = "Quick tracks: ready, raises skill, almost there and favorites."
E["tut.c.professions.3"]     = "Recipe cards: color is the skill-up chance, dots are materials."
E["tut.c.professions.4"]     = "Altar: result, materials in a circle and the craft bar."

E["tut.p.reliquary.kick"]  = "THE SHEET · TAB 5"
E["tut.p.reliquary.title"] = "Reliquary: every drop in the game"
E["tut.p.reliquary.sub"]   = "Search by item, boss, zone or recipe."
E["tut.p.reliquary.body"]  = "The Reliquary catalogs everything that can drop. Filter by level, rarity and source, browse the category tree and see each item on a card with its drop chance in a ring. On the right, the full card shows stats, where to get it and the 3D Try-On."
E["tut.p.reliquary.b1"]    = "Every card shows iLvl, type, source and drop percentage."
E["tut.p.reliquary.b2"]    = "Favorite saves the item to your personal list."
E["tut.p.reliquary.b3"]    = "The 3D Try-On spins the weapon or armor instantly."
E["tut.p.reliquary.tip"]   = "The ring chance matches the Dungeons tab; use Only what I use to hide the rest."
E["tut.c.reliquary.1"]     = "Search, scope (open world, dungeon/raid, crafting) and level."
E["tut.c.reliquary.2"]     = "Category tree with item counts."
E["tut.c.reliquary.3"]     = "Cards with the drop chance ring and source."
E["tut.c.reliquary.4"]     = "Item card, where to get it and the detailed chance."

E["tut.p.dungeons.kick"]  = "THE SHEET · TAB 6"
E["tut.p.dungeons.title"] = "Dungeons: catalog, bosses and loot"
E["tut.p.dungeons.sub"]   = "Everything on a single page."
E["tut.p.dungeons.body"]  = "The catalog lists dungeons and raids with level, bosses and quests. Pick one and the place's art fills the center panel; bosses sit on the right and the loot with each item's chance sits below. Filters show only what fits your class and only upgrades."
E["tut.p.dungeons.b1"]    = "Eleven places with art, level range and boss count."
E["tut.p.dungeons.b2"]    = "Boss rail: click to see each boss's loot."
E["tut.p.dungeons.b3"]    = "Filters by class, upgrades and dungeon queue."
E["tut.p.dungeons.tip"]   = "Shift-click links the item in chat; the star marks it as a favorite."
E["tut.c.dungeons.1"]     = "Catalog with search and each dungeon's art."
E["tut.c.dungeons.2"]     = "Place hero: name, level, bosses, quests and items."
E["tut.c.dungeons.3"]     = "Boss rail with each boss's item count."
E["tut.c.dungeons.4"]     = "Boss loot with the chance ring and the upgrade tag."

E["tut.p.bars.kick"]  = "YOUR CHARACTER"
E["tut.p.bars.title"] = "Action bars: three styles"
E["tut.p.bars.sub"]   = "Click a style and watch the art change instantly."
E["tut.p.bars.body"]  = "The bars hold your keys and abilities. The style only changes the art and the fit: the function is the same, with four bars, stance, pet and bar 4 on page 7. In Edit Mode you drag each bar and adjust columns, size and scale."
E["tut.p.bars.b1"]    = "Minimalist: smooth buttons, bar 1 right and bar 2 left of health."
E["tut.p.bars.b2"]    = "NextGen: octagons with a glass band, twelve keys on each side."
E["tut.p.bars.b3"]    = "Blizzard: a faithful copy of the classic bar, with griffins, XP, micro menu and bags."
E["tut.p.bars.note"]  = "The chosen art shows completely after /reload; the final button does it for you."
E["tut.p.bars.tip"]   = "In Edit Mode (/azaath edit), drag each bar, pull the corner to resize and use the wheel to scale."
E["tut.v.bars.az"]       = "Minimalist"
E["tut.v.bars.split"]    = "NextGen"
E["tut.v.bars.blizzard"] = "Blizzard"

E["tut.p.plates.kick"]  = "YOUR CHARACTER"
E["tut.p.plates.title"] = "Nameplates: a readable enemy"
E["tut.p.plates.sub"]   = "Four looks; Azaath handles the rest."
E["tut.p.plates.body"]  = "Nameplates sit above enemy heads with name, health, level, cast and your auras. The look changes the frame and typography without losing combat readability. The test below shows a sample plate right away."
E["tut.p.plates.b1"]    = "Azaath Ink: spaced name, brush and ink, level diamond and elite wings."
E["tut.p.plates.b2"]    = "Modern: clean bar, dragon icon and percentage."
E["tut.p.plates.b3"]    = "Zerker and Minimal: liquid parallelogram and thin pill, like Black Desert."
E["tut.p.plates.note"]  = "Nameplate changes are live: target an enemy or use the test below."
E["tut.p.plates.tip"]   = "/azplates opens the editor: width, font, effects and position for every element."
E["tut.v.plates.auto"]    = "Modern"
E["tut.v.plates.azaath"]  = "Azaath Ink"
E["tut.v.plates.zerker"]  = "Zerker"
E["tut.v.plates.minimal"] = "Minimal"

E["tut.p.frames.kick"]  = "YOUR CHARACTER"
E["tut.p.frames.title"] = "Unit frames: three identities"
E["tut.p.frames.sub"]   = "Same information, three looks."
E["tut.p.frames.body"]  = "The player frame shows health, resource, level and XP. The skin changes the art and position, but the numbers stay the same. The skin also applies to the action bars and the target frame."
E["tut.p.frames.b1"]    = "Azaath: wide health at the bottom center, level diamond and XP below."
E["tut.p.frames.b2"]    = "Zerker: top-left corner, level diamond, red health and an arrow resource."
E["tut.p.frames.b3"]    = "Blizzard: a faithful copy of the classic frame with a Paladin border."
E["tut.p.frames.note"]  = "The skin applies to the player frame and the action bars."
E["tut.p.frames.tip"]   = "The skin does not touch the minimap, sheet, bags, chat or nameplates: only bars and the player frame."
E["tut.v.frames.modern"]   = "Azaath"
E["tut.v.frames.bdo"]      = "Zerker"
E["tut.v.frames.blizzard"] = "Blizzard"

E["tut.p.bag.kick"]  = "YOUR CHARACTER"
E["tut.p.bag.title"] = "Bags: two skins"
E["tut.p.bag.sub"]   = "Azaath or the default look."
E["tut.p.bag.body"]  = "The bag unifies bags 0–4 into one panel with sections by type, search, sorting and money in the footer. The Azaath skin changes the header and frames; Default keeps the original dark panel."
E["tut.p.bag.b1"]    = "Collapsible categories with counters (Weapons, Consumables, Materials...)."
E["tut.p.bag.b2"]    = "Search, sort and favorites at the top."
E["tut.p.bag.b3"]    = "Quest items with a diamond and a free-space counter."
E["tut.p.bag.note"]  = "The chosen skin shows after /reload."
E["tut.p.bag.tip"]   = "The bag adds up all bags and keeps overflow in the mail; nothing is lost when you close it."
E["tut.v.bag.azaath"]  = "Azaath"
E["tut.v.bag.classic"] = "Default"

E["tut.p.openmode.kick"]  = "YOUR CHARACTER"
E["tut.p.openmode.title"] = "How the bags open"
E["tut.p.openmode.sub"]   = "The B key, your way."
E["tut.p.openmode.body"]  = "Press B to open the bags. You choose what happens next: turn the camera to the character with gear around the model, show a gear panel beside the bags or open just the bags."
E["tut.p.openmode.b1"]    = "Character (camera): the camera turns and gear appears on the model."
E["tut.p.openmode.b2"]    = "Equipped Panel: gear beside the bags without moving the camera."
E["tut.p.openmode.b3"]    = "Bags only: the bags and nothing else."
E["tut.p.openmode.note"]  = "The open mode applies the next time you press B."
E["tut.p.openmode.tip"]   = "In camera mode the radial menu (G) sits under the character; in panel mode it follows the panel."
E["tut.v.openmode.camera"] = "Character (camera)"
E["tut.v.openmode.panel"]  = "Equipped Panel"
E["tut.v.openmode.bags"]   = "Bags only"

E["tut.p.world.kick"]  = "THE WORLD"
E["tut.p.world.title"] = "Map, compass and quests"
E["tut.p.world.sub"]   = "All fed by the game client's own data."
E["tut.p.world.body"]  = "Azaath replaces the map, minimap and quest tracker with its own versions. The compass at the top shows heading and subzone; the world map has terrain and art views; quests become a path in the world. Turn on only what fits the way you play."
E["tut.p.world.tip"]   = "Press M for the map. The Eye glows on the object you target and marks nodes on the minimap (/olho)."
E["tut.card.world.1"]  = "Compass"
E["tut.card.world.1d"] = "Heading, cardinal letters and the subzone name at the top."
E["tut.card.world.2"]  = "Minimap"
E["tut.card.world.2d"] = "Round map with coordinates, clock and gathering icons."
E["tut.card.world.3"]  = "World map"
E["tut.card.world.3d"] = "Terrain and art views with continuous zoom and explored areas."
E["tut.card.world.4"]  = "Quest tracker"
E["tut.card.world.4d"] = "Quests with objectives, distance and a direction arrow."
E["tut.card.world.5"]  = "Magic path"
E["tut.card.world.5d"] = "A glowing trail on the ground to the quest objective."
E["tut.card.world.6"]  = "Azaath Eye"
E["tut.card.world.6d"] = "A glow on the targeted object and gathering icons on the minimap."

E["tut.p.combat.kick"]  = "THE FIGHT"
E["tut.p.combat.title"] = "Combat: read the fight"
E["tut.p.combat.sub"]   = "Casts, auras, floating damage and loot."
E["tut.p.combat.body"]  = "Every element is designed so you never miss what matters mid-fight. Turn the cards below on and off to build your combat panel. The rest lives in the /azaath panel."
E["tut.p.combat.tip"]   = "Each card saves instantly; when a change needs /reload, the footer tells you. Fine tuning lives in /azaath > Combat."
E["tut.card.combat.1"]  = "Cast bar"
E["tut.card.combat.1d"] = "Bar with school, timer and interrupts, on you and your target."
E["tut.card.combat.2"]  = "Auras"
E["tut.card.combat.2d"] = "Your buffs and debuffs with duration and stacks."
E["tut.card.combat.3"]  = "Floating combat text"
E["tut.card.combat.3d"] = "Azaath-style damage and healing numbers with school icons."
E["tut.card.combat.4"]  = "Rotation helper"
E["tut.card.combat.4d"] = "The next suggested ability, without pressing it for you."
E["tut.card.combat.5"]  = "Loot beam"
E["tut.card.combat.5d"] = "A beam of light marks a rare item on the ground."
E["tut.card.combat.6"]  = "Celebration"
E["tut.card.combat.6d"] = "Cinematic cards for epic and legendary items."

E["tut.p.modules.kick"]  = "SETTINGS"
E["tut.p.modules.title"] = "Azaath or Blizzard, module by module"
E["tut.p.modules.sub"]   = "You do not have to choose all or nothing."
E["tut.p.modules.body"]  = "Each module can use our version or Blizzard's. The choices below are the ones that change daily play the most; the full assistant covers all 22 modules, including pet, party, auras, cast bar, chat, loot and auction."
E["tut.p.modules.note"]  = "The other 14 modules (pet, party, auras, cast bar, damage, chat, loot, auction, merchant, dialog and more) live in the full assistant."
E["tut.p.modules.tip"]   = "Whatever stays with Blizzard keeps working normally; Azaath simply does not draw over it."

E["tut.p.shortcuts.kick"]  = "SETTINGS"
E["tut.p.shortcuts.title"] = "Shortcuts and commands"
E["tut.p.shortcuts.sub"]   = "The main keys and the command that opens each part."
E["tut.p.shortcuts.body"]  = "Every key can be changed in game under Options > Key Bindings. Click a row to open that feature right away."
E["tut.p.shortcuts.tip"]   = "In Edit Mode: drag to move, corner to resize, wheel to scale and click for fine tuning."
E["tut.cmd.1"]  = "Character sheet"
E["tut.cmd.2"]  = "Grimoire (spellbook)"
E["tut.cmd.3"]  = "Crafts (professions)"
E["tut.cmd.4"]  = "Bags"
E["tut.cmd.5"]  = "World map"
E["tut.cmd.6"]  = "Mouse look (action camera)"
E["tut.cmd.7"]  = "Interact with target"
E["tut.cmd.8"]  = "Radial menu"
E["tut.cmd.9"]  = "Configuration panel"
E["tut.cmd.10"] = "Edit Mode"
E["tut.cmd.11"] = "This tutorial"
E["tut.cmd.12"] = "Full setup assistant"
E["tut.cmd.13"] = "Nameplate editor"
E["tut.cmd.14"] = "Azaath Eye"
E["tut.cmd.15"] = "Loot chronicles"
E["tut.cmd.16"] = "Close the current window"

E["tut.p.finish.kick"]  = "LAST CHAPTER"
E["tut.p.finish.title"] = "All set"
E["tut.p.finish.sub"]   = "Your choices are already saved."
E["tut.p.finish.body"]  = "What you changed on this tour is already in effect. Options marked with the orange diamond only show completely after reloading the UI; the button below does that."
E["tut.p.finish.where"] = "To reopen later: /azaath tutorial, or the Tutorial button at the top of the /azaath panel."
E["tut.p.finish.foot"]  = "You can return to any chapter from the list on the left. Nothing here erases the rest of your settings."
E["tut.sum.1"]  = "Player skin"
E["tut.sum.1d"] = "Action bars and player frame"
E["tut.sum.2"]  = "Action bars"
E["tut.sum.2d"] = "Art and layout of the four bars"
E["tut.sum.3"]  = "Nameplates"
E["tut.sum.3d"] = "Look of enemy plates"
E["tut.sum.4"]  = "Bags"
E["tut.sum.4d"] = "Inventory skin"
E["tut.sum.5"]  = "Bag opening"
E["tut.sum.5d"] = "What appears with the bags"
E["tut.sum.6"]  = "Azaath modules"
E["tut.sum.6d"] = "How many of the 8 highlighted are on"
E["tut.sum.7"]  = "Action Camera"
E["tut.sum.7d"] = "On or off in the tutorial"

E["tut.msg.combat"] = "the tutorial opens as soon as you leave combat."
E["tut.msg.done"]   = "tutorial complete! Reopen it any time with |cffe3c78b/azaath tutorial|r."
E["tut.msg.hint"]   = "new illustrated tutorial at |cffe3c78b/azaath tutorial|r."

-- Step 3 (DataTexts, Tooltip, ActionBar Behavior, Filters/AuraWatch, CastBar, Inventory & Chat)
E["sec.datatexts"]   = { "DataTexts Strip", "Clean clickable strip displaying gold, bags, durability, item level, latency/FPS, clock, friends, guild and coordinates." }
E["datatexts.enabled"]  = { "Enable DataTexts strip", "Shows the configurable info bar on screen (movable in Edit Mode)." }
E["datatexts.backdrop"] = { "Background & frame", "Shows a dark panel with a hairline border behind the readouts." }
E["datatexts.width"]    = { "Strip width", "Total width of the DataTexts strip in pixels." }
E["datatexts.height"]   = { "Strip height", "Height of the DataTexts strip in pixels." }
E["datatexts.scale"]    = { "Strip scale", "Overall size multiplier for the DataTexts strip." }
E["datatexts.slot1"]    = { "Slot 1", "Information shown in the 1st position." }
E["datatexts.slot2"]    = { "Slot 2", "Information shown in the 2nd position." }
E["datatexts.slot3"]    = { "Slot 3", "Information shown in the 3rd position." }
E["datatexts.slot4"]    = { "Slot 4", "Information shown in the 4th position." }
E["datatexts.slot5"]    = { "Slot 5", "Information shown in the 5th position." }
E["datatexts.slot6"]    = { "Slot 6", "Information shown in the 6th position." }

E["sec.tooltip"]     = { "Smart Tooltip", "Enriches unit tooltips with class colors, guild ranks, group role, mount, target and configurable anchor." }
E["tooltip.enabled"]         = { "Enable enhanced tooltip", "Adds extra details and anchor control to GameTooltip." }
E["tooltip.hideInCombat"]    = { "Hide in combat", "Hides tooltips during combat (hold Shift to show temporarily)." }
E["tooltip.anchorMode"]      = { "Tooltip position", "Where the tooltip appears when hovering units or objects." }
E["o.tooltip.anchorMode=default"] = { "Game default", "Keeps the default screen corner." }
E["o.tooltip.anchorMode=cursor"]  = { "Follow cursor", "Follows your mouse pointer." }
E["o.tooltip.anchorMode=mover"]   = { "Custom anchor", "Locks to the position set in Edit Mode (/azaath edit)." }
E["tooltip.classColorNames"] = { "Class colored names", "Colors player names by class and NPCs by reaction." }
E["tooltip.targetInfo"]      = { "Show unit target", "Adds a colored 'Target: <Name>' line to unit tooltips." }
E["tooltip.guildRanks"]      = { "Guild & rank", "Displays the player's guild name and rank." }
E["tooltip.role"]            = { "Group role", "Shows Tank, Healer or Damager when assigned." }
E["tooltip.npcID"]           = { "Show NPC ID", "Displays the numeric creature or vehicle ID." }
E["tooltip.mount"]           = { "Show mount", "Displays the current mount of the inspected player." }
E["tooltip.healthText"]      = { "Tooltip health text", "Shows current/max health and percentage on the tooltip bar." }
E["tooltip.scale"]           = { "Tooltip scale", "Overall scale of the game tooltip." }

E["sec.barBehavior"] = { "Bar State Colors, Fade & Texts", "Elegancy-style feedback for range, power, cooldown desaturation, OOC fade and button typography." }
E["actionbars.colors.desaturateCooldown"] = { "Desaturate on cooldown", "Turns icons grayscale while abilities are on cooldown." }
E["actionbars.fade.mouseover"]            = { "Show on mouseover", "When fading out of combat, reveals action bars on hover." }
E["actionbars.text.showMacroText"]        = { "Show macro names", "Displays or hides macro titles on action buttons." }
E["actionbars.fade.oocAlpha"]             = { "Out-of-combat opacity", "Bar opacity outside combat (1.00 = always fully visible)." }
E["actionbars.colors.noRange"]            = { "Out-of-range tint", "Button tint when the target is too far away." }
E["actionbars.colors.noPower"]            = { "Out-of-power tint", "Button tint when lacking mana, rage or energy." }
E["actionbars.colors.notUsable"]          = { "Unusable tint", "Button tint when the ability cannot currently be used." }
E["actionbars.text.hotkeyPos"]            = { "Hotkey position", "Corner of the button where keybind text is placed." }
E["o.actionbars.text.hotkeyPos=TOPRIGHT"]    = { "Top right", "Classic upper-right placement." }
E["o.actionbars.text.hotkeyPos=TOPLEFT"]     = { "Top left", "Upper-left placement." }
E["o.actionbars.text.hotkeyPos=BOTTOMRIGHT"] = { "Bottom right", "Lower-right placement." }
E["actionbars.text.hotkeyFontSize"]       = { "Hotkey font size", "Font size of keybind labels on buttons." }
E["actionbars.text.countFontSize"]        = { "Count font size", "Font size of charge and stack counters on buttons." }

E["auras.filters.allow"]  = { "Allowed auras (list)", "Comma-separated names or spell IDs to always allow in aura frames." }
E["auras.filters.block"]  = { "Blocked auras (list)", "Comma-separated names or spell IDs to always hide from aura frames." }
E["aurawatch.enabled"]    = { "Enable class AuraWatch", "Shows compact icons for your class's key buffs and defensives." }
E["aurawatch.showMissing"] = { "Alert missing buff", "Shows a faded icon when an important self-buff is missing." }
E["aurawatch.size"]       = { "Icon size (AuraWatch)", "Side length of each AuraWatch icon in pixels." }
E["aurawatch.spacing"]    = { "Spacing (AuraWatch)", "Gap between AuraWatch icons." }
E["aurawatch.scale"]      = { "Scale (AuraWatch)", "Overall size multiplier for AuraWatch." }

E["castbar.player.ticks"]    = { "Channel ticks (Player)", "Shows tick dividers on channeled spells (bar style only)." }
E["castbar.player.showIcon"] = { "Spell icon (Player)", "Shows or hides the cast spell icon." }
E["castbar.player.hideName"] = { "Hide spell name (Player)", "Hides the spell name, leaving only the bar/ring and timer." }
E["castbar.player.format"]   = { "Time format (Player)", "How the cast timer is formatted during casts." }
E["o.castbar.player.format=REMAINING"]   = { "Remaining", "Shows time left (e.g. 1.4)." }
E["o.castbar.player.format=CURRENT"]     = { "Elapsed", "Shows elapsed cast time (e.g. 0.6)." }
E["o.castbar.player.format=CURRENT_MAX"] = { "Current / Total", "Shows elapsed and total duration (e.g. 0.6 / 2.0)." }
E["o.castbar.player.format=PERCENT"]     = { "Percentage", "Shows progress from 0% to 100%." }
E["castbar.player.holdTime"] = { "Finish hold time (Player)", "How long the castbar lingers after finishing or interrupting." }
E["castbar.target.ticks"]    = { "Channel ticks (Target)", "Shows tick dividers on the target's channeled spells." }
E["castbar.target.showIcon"] = { "Spell icon (Target)", "Shows or hides the target's cast spell icon." }
E["castbar.target.hideName"] = { "Hide spell name (Target)", "Hides the spell name on the target castbar." }
E["castbar.target.format"]   = { "Time format (Target)", "How the target castbar timer is formatted." }
E["o.castbar.target.format=REMAINING"]   = { "Remaining", "Shows time left." }
E["o.castbar.target.format=CURRENT"]     = { "Elapsed", "Shows elapsed cast time." }
E["o.castbar.target.format=CURRENT_MAX"] = { "Current / Total", "Shows elapsed and total duration." }
E["o.castbar.target.format=PERCENT"]     = { "Percentage", "Shows progress as percentage." }
E["castbar.target.holdTime"] = { "Finish hold time (Target)", "How long the target castbar lingers after finishing or failing." }

E["inventory.showUpgrade"]  = { "Upgrade arrow (ilvl)", "Shows a green arrow when a bagged item has higher ilvl than equipped." }
E["inventory.autoOpen"]     = { "Auto open/close with NPCs", "Automatically opens and closes bags at merchant, bank, mail and auction house." }

E["chat.urlLinks"]      = { "Clickable URLs", "Turns http/www URLs in chat into clickable links for easy copying." }
E["chat.shortChannels"] = { "Short channel names", "Abbreviates chat channel tags ([G], [P], [R], [1])." }
E["chat.saveHistory"]   = { "Save chat history", "Restores recent chat lines automatically after /reload." }
E["chat.keywordSound"]  = { "Keyword alert sound", "Plays a subtle chime when a configured keyword appears in chat." }
E["chat.keywords"]      = { "Alert keywords", "Comma-separated keywords to highlight and alert on (e.g. your name, raid)." }
