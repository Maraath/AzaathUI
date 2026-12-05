--[[----------------------------------------------------------------------------
    AzaathUI - Core.lua
    Cliente alvo: World of Warcraft 3.3.5a (Interface 30300)

    Responsabilidades:
      * Namespace privado do addon (compartilhado entre todos os arquivos via "...")
      * SavedVariables (AzaathUIDB) com merge de valores padrão
      * Sistema simples de módulos (OnInitialize -> ADDON_LOADED, OnEnable -> PLAYER_LOGIN)
      * Fila de ações fora de combate (evita ADDON_ACTION_BLOCKED em frames protegidos)
      * Frame raiz (todos os elementos da Azaath são filhos dele) e frame "hider"
      * Comandos de barra: /azaath
------------------------------------------------------------------------------]]

local ADDON_NAME, Azaath = ...
_G.AzaathUI = Azaath -- exposto globalmente apenas para depuração (/dump AzaathUI)

local _G = _G
local type, pairs, ipairs, pcall, tostring, select = type, pairs, ipairs, pcall, tostring, select
local tinsert, wipe = table.insert, wipe
local InCombatLockdown = InCombatLockdown

Azaath.version = Azaath.API.GetAddOnMetadata(ADDON_NAME, "Version") or "dev"

--------------------------------------------------------------------------------
-- Global Localization (ptBR / enUS) — driven by Azaath.db.config.lang
--------------------------------------------------------------------------------
function Azaath.LangCode()
    local cfg = Azaath.db and Azaath.db.config
    local lang = cfg and cfg.lang
    if lang == "ptBR" or lang == "enUS" then return lang end
    return (_G.GetLocale and _G.GetLocale() == "ptBR") and "ptBR" or "enUS"
end

function Azaath.IsPT()
    return Azaath.LangCode() == "ptBR"
end

function Azaath.L(pt, en)
    return Azaath.IsPT() and pt or en
end

local relocalizeCallbacks = {}
function Azaath:RegisterRelocalize(fn)
    if type(fn) ~= "function" then return end
    for _, existing in ipairs(relocalizeCallbacks) do
        if existing == fn then return end
    end
    relocalizeCallbacks[#relocalizeCallbacks + 1] = fn
end

function Azaath.RelocalizeAll()
    for _, fn in ipairs(relocalizeCallbacks) do
        local ok, err = pcall(fn)
        if not ok and Azaath.LogError then
            Azaath.LogError("AzaathUI relocalize: " .. tostring(err))
        end
    end
end

--------------------------------------------------------------------------------
-- Valores padrão (mesclados no AzaathUIDB sem sobrescrever o que o jogador já salvou)
--------------------------------------------------------------------------------
Azaath.defaults = {
    enabled = true, -- visibilidade da camada Azaath (/azaath toggle)
    scale   = 1,    -- escala geral de todos os elementos Azaath
    skin    = "modern", -- skin da Azaath UI: "modern", "elegancy", "bdo" ou "blizzard"

    -- Painel de configuração (/azaath): idioma ("auto" segue o cliente, "ptBR", "enUS"),
    -- tamanho da janela e última aba aberta
    config = {
        lang  = "auto",
        scale = 1,
        page  = "general",
    },

    theme = {
        accent         = { 0.96, 0.78, 0.38 },
        useClassAccent = false,
        font           = "ptsans",
        fontSize       = 12,
        fontOutline    = "OUTLINE",
        statusbar      = "flat",
        panelHairline  = true,
        dispelColors   = {
            Magic   = { 0.24, 0.62, 1.00 },
            Curse   = { 0.68, 0.34, 0.96 },
            Disease = { 0.76, 0.56, 0.24 },
            Poison  = { 0.22, 0.82, 0.40 },
        },
    },

    layoutContext = "auto",
    movers        = {},

    -- Skin BDO: quadro do jogador no estilo Black Desert Online (canto superior esquerdo)
    bdo = {
        scale   = 1,
        offsetX = 8,  -- distância da borda esquerda da tela
        offsetY = 6,  -- distância do topo da tela
    },

    hideBlizzard = {
        actionBars  = true, -- MainMenuBar (+ XP/rep e barras inferiores)
        playerFrame = true,
        targetFrame = true,
        petFrame    = true,
        minimap     = true, -- MinimapCluster (indicadores de fila/correio são preservados)
        buffs       = true, -- BuffFrame / TemporaryEnchantFrame
        questTracker = true, -- WatchFrame (substituído pelo módulo QuestTracker)
        partyFrames  = true, -- PartyMemberFrame1-4 (substituídos pelo módulo PartyFrames)
    },

    compass = {
        enabled     = true,
        width       = 640,
        height      = 34,
        offsetX     = 0,     -- deslocamento horizontal a partir do centro
        offsetY     = -10,   -- distância do topo da tela
        scale       = 1,
        fov         = 180,   -- graus visíveis de ponta a ponta da bússola
        interval    = 0.04,  -- throttle do OnUpdate (limitado entre 0.03 e 0.05)
        showDegrees = false, -- rumo numérico abaixo da placa (o Azaath não mostra)
        showZone    = true,  -- placa dourada com o nome da subzona
    },

    unitframes = {
        style = "auto", -- "auto" = segue a skin · "azaath" | "elegancy"
        -- Jogador: barra larga de vida no centro inferior (estilo Azaath).
        player = {
            enabled         = true,
            width           = 320,
            healthHeight    = 20,
            powerHeight     = 7,   -- HUD Azaath: recurso fino segmentado encostado na vida
            healthFont      = 13,
            powerFont       = 0,   -- 0 = sem texto
            fadeOutOfCombat = false, -- barra de vida transparente fora de combate (ignorado na HUD Azaath)
            scale           = 1,
            offsetX         = 0,
            offsetY         = 100, -- distância da base da tela (losango de nível/XP e debuffs ficam embaixo)
            healthTag       = "",
        },
        -- Alvo: centro superior, abaixo da bússola (estilo aliado Azaath).
        target = {
            enabled      = true,
            width        = 300,
            healthHeight = 14,
            powerHeight  = 4,
            healthFont   = 11,
            powerFont    = 0,
            nameFont     = 14,
            scale        = 1,
            offsetX      = 0,
            offsetY      = -78, -- distância do topo da tela
            nameTag      = "",
            healthTag    = "",
        },
        -- Pet: quadro do ajudante (caçador, bruxo etc.), segue a skin do personagem
        pet = {
            enabled      = true,
            width        = 180,
            healthHeight = 14,
            powerHeight  = 5,
            healthFont   = 10,
            powerFont    = 0,
            nameFont     = 12,
            scale        = 1,
            offsetX      = 270,
            offsetY      = 226,
        },
        -- Cópia Azaath do PlayerFrame da Blizzard (skin "blizzard")
        blizzPlayer = {
            border  = "paladin", -- "paladin" | "auto" | "none"
            statusText = "auto", -- "auto" | "none" | "percent" | "numeric" | "both"
            scale   = 1,
            offsetX = 18,
            offsetY = -12,
        },
        -- Âncora do TargetFrame nativo da Blizzard (skin "blizzard")
        blizzTarget = {
            scale   = 1,
            offsetX = 320,
            offsetY = -12,
        },
    },

    -- Contador compacto e editável de munições (Losango + Pílula)
    ammo = {
        enabled      = true,
        alwaysShow   = false, -- mostra mesmo sem arma/munição equipada
        lowThreshold = 50,    -- destaque visual quando restar igual ou menos que isso
        size         = 44,
        scale        = 1,
        offsetX      = 136,
        offsetY      = 226,
    },

    -- Placas de nome dos inimigos (sobre a cabeça) no estilo Azaath:
    -- nome espaçado, barra fina, losango do nível, moldura de combate,
    -- asas de prata/ouro nas elites e efeitos (buffs/debuffs) acima do nome.
    nameplates = {
        enabled      = true,
        -- visual das placas de inimigo: "auto" (Zerker = minimalista, demais = Azaath),
        -- "azaath" (pincel e tinta), "zerker" (paralelogramo) ou "minimal" (estilo BDO)
        style         = "auto",
        castBar       = true, -- barra de conjuração tática nos inimigos
        comboPoints   = true, -- pontos de combo (ladino/druida) na placa do alvo
        width         = 110,  -- discreta: ~70% da barra do Azaath (155 x 10 px em 1080p)
        healthHeight  = 6,
        nameFont      = 15,   -- escala com a largura: ~11 px na barra de 110
        auraSize      = 12,   -- ícones pequenos de efeitos acima do nome
        maxDebuffs    = 8,    -- debuffs de qualquer origem (seus e dos aliados)
        maxBuffs      = 4,
        selectedScale = 0.85, -- inimigo selecionado: o jogo aumenta a placa; compensa
        allies        = true, -- jogadores aliados: losango do nível + nome; barra branca em combate
        friendlyClickable = true, -- permite selecionar aliados clicando na placa (desativa click-through)
        allyBarWidth  = 104,  -- barra do aliado no Azaath: 106 x 3 px em 1080p
        allyNameFont  = 14,
        allyNameMaxW  = 185,  -- largura máx. para o nome todo caber (só corta se super comprido)
        allyOffsetY   = -8,   -- aproxima levemente a placa da cabeça do aliado
        pets          = true, -- pets amigos: placa de aliado em tamanho menor
        petScale      = 0.72,
        utilityNPCs   = true, -- placas para NPCs utilitários (leilão, conserto, venda, estalagem, quests)
        showMyPet     = true, -- mostra placa do seu próprio pet/ajudante de combate
        showAllyPets  = true, -- mostra placas dos pets/ajudantes dos aliados
        showCompanions = false, -- mostra nomes 3D de mascotes (suas e de aliados) e criaturas no mundo
        hideWorldNames = true, -- some com o nome padrão do WoW de aliados/pets fora do alcance das placas
    },

    actionbars = {
        enabled       = true,  -- exige hideBlizzard.actionBars = true
        layout        = "az",  -- "az" = barra 1 à direita e barra 2 à esquerda da vida · "split" = duas barras 6x2 na base · "blizzard" = barras do jogo
        style         = "auto", -- "auto" = segue a skin · "azaath" | "elegancy" | "bdo" | "blizzard"
        bars          = 3,     -- 1 = principal, 2 = + inferior esquerda, 3 = + inferior direita, 4 = + barra extra
        orientation   = "horizontal", -- "horizontal" (botões por linha) ou "vertical" (botões por fileira/coluna)
        buttonSize    = 46,    -- barra principal
        smallSize     = 36,    -- barras secundárias (2, 3 e 4) no layout "az"
        spacing       = 6,
        scale         = 1,
        offsetX       = 0,     -- layout "az"/"split": deslocamento horizontal de todas as barras
        offsetY       = 34,    -- distância da base da tela
        showHotkeys   = true,
        bagButton     = true,  -- botão redondo de inventário (layout "az")
        blizzEndCap   = "gryphon", -- cantos da barra Blizzard: "gryphon" | "paladin" | "auto" | "none"
        blizzWidth    = 0,     -- largura da barra Blizzard (0 = 1024 padrão)
        blizzBtnSize  = 0,     -- tamanho dos botões da barra Blizzard (0 = 36 padrão)
        blizzCols     = 0,     -- botões por linha na barra Blizzard (0 = 12 padrão)
        -- Modo de Edição da barra Blizzard: acoplado = tudo junto (como sempre
        -- foi); desacoplado = barra 1, 2, 3, 4, micromenu e bolsas soltos.
        blizzAttached = true,
        blizzUtilBars = 0,
        blizzShowXP   = true,
        blizzMicro    = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, customPos = false },
        blizzBags     = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, customPos = false },
        blizzXP       = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, width = 0, customPos = false },
        blizzCapL     = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, size = 104, customPos = false },
        blizzCapR     = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, size = 104, customPos = false },
        rangeInterval = 0.2,   -- throttle da checagem de alcance

        bar1 = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, cols = 0, numButtons = 12, buttonSize = 0, customPos = false },
        bar2 = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, cols = 0, numButtons = 12, buttonSize = 0, customPos = false },
        bar3 = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, cols = 0, numButtons = 12, buttonSize = 0, customPos = false },
        bar4 = { scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, cols = 0, numButtons = 12, buttonSize = 0, customPos = false },
        bar5 = { enabled = true, scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, cols = 6, numButtons = 6, buttonSize = 0, customPos = false },
        bar6 = { enabled = true, scale = 1, scaleCustom = false, offsetX = 0, offsetY = 0, cols = 6, numButtons = 6, buttonSize = 0, customPos = false },
        bag  = { scale = 1, size = 42, offsetX = -24, offsetY = 30 },

        -- Postura/forma/aura/presença: alinhada à esquerda, acima da barra superior.
        stance = { enabled = true, buttonSize = 28, spacing = 3, scale = 1, offsetX = 0, offsetY = 0, customPos = false },
        -- Pet: alinhada à direita, acima da barra superior.
        -- Assistente de rotação (Modules/RotationAssist.lua; só Guerreiro por enquanto)
        rotation = { enabled = true, sound = true, shout = true, castSounds = true, castSfx = true, volume = 1 },
        pet    = { enabled = true, buttonSize = 28, spacing = 3, scale = 1, offsetX = 0, offsetY = 0, customPos = false },

        -- Cores de estado, fade fora de combate e leitura dos textos (Passo 3A)
        colors = {
            usable             = { 1.00, 1.00, 1.00 },
            notUsable          = { 0.40, 0.40, 0.40 },
            noRange            = { 0.85, 0.25, 0.20 },
            noPower            = { 0.50, 0.50, 0.85 },
            desaturateCooldown = false,
        },
        fade = {
            oocAlpha  = 1.0,
            mouseover = false,
        },
        text = {
            hotkeyPos      = "TOPRIGHT",
            hotkeyFontSize = 10,
            countFontSize  = 11,
            showMacroText  = false,
        },
    },

    castbar = {
        -- Jogador: acima das barras de vida/recurso (ancorada no frame do jogador).
        player = {
            enabled     = true,
            width       = 300,
            height      = 14,
            scale       = 1,
            offsetX     = 0,
            offsetY     = 18,   -- distância acima do frame do jogador
            customPos   = false,
            showLatency = true, -- "zona segura" vermelha no fim da barra (só no estilo barra)
            style       = "ring", -- "ring" = espiral do Azaath · "bar" = barra horizontal
            ringSize    = 56,     -- diâmetro do anel (estilo espiral moderno; era 72)
            effects     = true,   -- efeitos por escola de magia (luz, fogo, gelo...)
            ticks       = true,   -- marcas de ticks em canalizações
            holdTime    = 0.4,    -- pausa após terminar/interromper
            format      = "REMAINING", -- "REMAINING" | "CURRENT" | "CURRENT_MAX" | "PERCENT"
            hideName    = false,
            showIcon    = true,
        },
        -- Interação com o mundo (baús, minérios, ervas, objetos de missão):
        -- anel em espiral em cima do objeto, no lugar da barra do jogador.
        world = {
            enabled   = true,
            size      = 54,     -- anel moderno, discreto (era 64 no visual clássico)
            fallbackX = 0,      -- sem cursor sobre o objeto: posição em relação
            fallbackY = -20,    -- ao centro da tela
            plateOffsetY = -45, -- placa fica acima do objeto; valor negativo desce o anel ao centro do item
        },
        -- Alvo: logo abaixo do frame do alvo, com a mesma largura dele.
        target = {
            enabled   = true,
            width     = 300,
            height    = 12,
            scale     = 1,
            offsetX   = 0,
            offsetY   = -8,     -- distância abaixo do frame do alvo
            customPos = false,
            ticks     = true,
            holdTime  = 0.4,
            format    = "REMAINING",
            hideName  = false,
            showIcon  = true,
        },
    },

    minimap = {
        enabled    = true,    -- exige hideBlizzard.minimap = true
        size       = 170,
        scale      = 1,
        shape      = "square", -- "round" ou "square" (padrão quadrado)
        offsetX    = -24,     -- a partir do canto superior direito
        offsetY    = -24,
        showCoords = true,
        showClock  = true,
    },

    auras = {
        -- Buffs do jogador: grade no canto superior direito (exige hideBlizzard.buffs).
        playerBuffs = {
            enabled = true, size = 24, spacing = 6, perRow = 10, perCol = 4, max = 40,
            scale = 1, offsetX = -12, offsetY = -52, customPos = false,
            growDir = "rtl", weaponEnchants = true,
        },
        -- Debuffs do jogador: linha centralizada acima da barra de conjuração.
        playerDebuffs = {
            enabled = true, size = 28, spacing = 4, perRow = 10, perCol = 2, max = 16,
            scale = 1, offsetX = 0, offsetY = 18, customPos = false,
            growDir = "ltr",
        },
        -- Alvo: debuffs e depois buffs, abaixo do frame do alvo.
        target = {
            enabled = true, size = 22, spacing = 3, perRow = 11, max = 22,
            scale = 1, offsetX = 0, offsetY = -26, customPos = false,
            onlyMine = false, -- true = mostra só os debuffs aplicados por você
        },
        filters = {
            allow = "",
            block = "",
        },
    },

    aurawatch = {
        enabled     = true,
        size        = 28,
        spacing     = 4,
        scale       = 1,
        showMissing = true,
        offsetX     = 0,
        offsetY     = 190,
    },

    datatexts = {
        enabled  = true,
        width    = 460,
        height   = 22,
        scale    = 1,
        backdrop = true,
        offsetX  = 18,
        offsetY  = -14,
        slots    = { "gold", "bags", "durability", "ilvl", "latency", "time" },
    },

    party = {
        enabled    = true,
        style      = "azaath", -- "azaath" (losango + barras metálicas) | "elegancy" (minimalista)
        width      = 190,   -- desenho clean (01/12/2026): nível, vida e recurso
        barHeight  = 9,     -- barra de vida fina
        spacing    = 40,    -- distância vertical entre membros
        scale      = 1,
        offsetX    = 16,    -- a partir do canto superior esquerdo
        offsetY    = -140,
        classColor = true,  -- barra de vida na cor da classe
        showInRaid = false, -- em raide os quadros de grupo somem
    },

    questnav = {
        enabled     = true, -- navegação 3D nativa (C_Navigation / C_SuperTrack)
        worldMarker = true, -- marcador 3D no estilo Azaath com distância e Dentro/Fora/Acima
        compassPin  = true, -- pino da missão em foco na bússola
        magicPath   = true, -- caminho mágico (rota caminhável contornando obstáculos)
        routeStyle  = "balanced", -- "roads" | "balanced" | "fastest"
        useTaxi     = true, -- combina Mestre de Voo e barco/zepelim em rotas longas
    },

    questroute = {
        enabled     = true, -- guia dinâmico passo a passo (pegar -> fazer -> entregar)
        autoAdvance = true, -- avança automaticamente ao concluir/entregar
        autoQuest   = false, -- aceitar e entregar missões automaticamente ao falar com NPC
        mode        = "loremaster", -- "none" (Livre) | "loremaster" | "tryhard"
    },

    questtracker = {
        enabled          = true,
        style            = "auto", -- "auto" = segue a skin · "azaath" | "elegancy" | "blizzard"
        width            = 270,
        maxHeight        = 300,  -- missões que não cabem viram "+N missões"
        scale            = 1,
        offsetX          = -8,
        offsetY          = -140, -- abaixo dos buffs (com o minimapa Azaath) ou do topo
        customPos        = false,
        showAchievements = true, -- conquistas acompanhadas, depois das missões
        collapsed        = false,
        transparentBg    = false,
    },

    dialog = {
        enabled    = true,  -- janela própria para conversa com NPC e missões
        numberKeys = true,  -- teclas 1-9 escolhem as opções enquanto a janela está aberta
        interactKey = true, -- tecla F (atalho principal da Azaath) escolhe a primeira opção
        width      = 500,   -- painel Azaath: 698x800 px de referência em 1080p
        scale      = 1,
        offsetX    = -57,   -- a partir da borda direita
        offsetY    = -12,   -- a partir do centro vertical
    },

    npcCamera = {
        enabled            = true,  -- câmera cinemática nativa (estilo Immersion) ao interagir com NPCs
        questAndGossip     = true,  -- ativa em diálogos e missões (Gossip / Quest)
        otherNPCs          = true,  -- ativa em mercadores, treinadores, banco, leilão, estábulo, voo
        zoomDistance       = 4.5,   -- distância alvo da câmera em jardas
        shoulderOffset     = 1.25,  -- deslocamento lateral para enquadrar NPC à esquerda do painel
        focusStrength      = 0.80,  -- força de foco no NPC (Pitch/Yaw)
        dynamicPitch       = true,  -- inclinação dinâmica suave durante a conversa
        fovZoom            = true,  -- aproxima levemente o campo de visão (cameraFov)
        fovTarget          = 78,    -- FOV alvo durante a conversa
        subtlePan          = false, -- leve movimento panorâmico contínuo
        vignette           = true,  -- vinheta cinematográfica nas bordas da tela
        disableInCombat    = true,  -- não ativa em combate e restaura ao entrar em combate
        disableInInstances = false, -- desativa dentro de masmorras/raides
    },

    merchant = {
        enabled     = true,   -- janela própria de mercador (comprar, recomprar, consertar)
        autoRepair  = false,  -- consertar tudo ao abrir um mercador que conserta
        guildRepair = true,   -- o conserto automático usa o banco da guilda quando ele cobre
        scale       = 1,
    },

    auction = {
        autoScan  = true,     -- varredura completa automática ao abrir o leilão (1 a cada 15 min)
        cardPrice = true,     -- preço do leilão no card de item
    },

    inventory = {
        enabled       = true,  -- janela única para as bolsas 0-4 (o banco continua Blizzard)
        style         = "classic", -- "classic" (padrão) ou "azaath" (moldura do conceito, InventorySkin.lua)
        viewMode      = "az",  -- "az" (categorias estilo Azaath), "bags" (bolsas separadas) ou "unified" (grade única)
        columns       = 8,     -- total: metade por coluna de seções (2 colunas, como no Azaath)
        buttonSize    = 36,    -- (antigo; o layout Azaath usa slotSize)
        slotSize      = 44,    -- tamanho dos espaços de item no painel Azaath
        sort          = "recent", -- "recent" (relógio), "rarity" (estrela), "level" (triângulo)
        collapsed     = {},    -- seções recolhidas pela seta do título
        maxHeight     = 600,   -- acima disso, rola com a roda do mouse
        showItemLevel = true,  -- nível do item no canto (armas e equipamentos)
        combatUse     = true,  -- usar item da mochila no clique direito em combate (botão seguro fixo por espaço)
        unified       = true,  -- abre junto com o personagem (estilo Azaath)
        openMode      = "camera", -- "camera" (personagem no mundo), "panel" (painel Equipado ao lado) ou "bags"
        equipHidden   = false, -- painel Equipado recolhido pela aba ao lado da mochila (fica salvo)
        keepOnMove    = true,  -- andar não fecha as bolsas (só o personagem, para soltar a câmera)
        cameraLock    = true,  -- gira e aproxima a câmera de frente para o personagem
        cameraDistance = 3.7,  -- distância da câmera (jardas) com o personagem aberto
        pos           = nil,   -- posição salva ao arrastar o cabeçalho (fora do personagem)
        showUpgrade   = true,  -- seta verde quando o item tem ilvl maior que o equipado
        autoOpen      = false, -- abre e fecha junto com banco/mercador/correio/leilão
    },

    loot = {
        enabled = true,  -- janela de saque (loot) elegante no estilo Azaath
        width   = 320,
        scale   = 1,
        offsetX = 180,
        offsetY = 20,
        autoLoot     = true,  -- pega tudo na hora, sem janela (Shift inverte)
        showWhenFull = true,  -- no automático, abre a janela se sobrar item (inventário cheio)
        feed         = true,  -- notificações "+1 Madeira Verde" do que você recebeu
        feedDuration = 5,     -- segundos na tela
        feedMax      = 6,     -- linhas ao mesmo tempo
        feedScale    = 1,
        feedX        = 330,   -- a partir do centro da tela
        feedY        = -60,
    },

    lootRolls = {
        enabled = true,  -- painel de rolagens do grupo (Necessidade/Ganância, números, vencedor)
        pos     = nil,   -- posição salva ao arrastar o cabeçalho
    },

    lootBeam = {
        enabled        = true,   -- facho de luz sobre corpos com saque (estilo Azaath)
        effect         = "aura", -- desenho do efeito (reutiliza os efeitos do Olho de Azaath)
        showOnUnopened = true,   -- mostrar luz sob o corpo antes de abrir se houver drop
        rarityBurst    = true,  -- explosão de luz na cor da maior raridade (Verde/Azul/Roxo/Laranja)
        persistRarity  = true,  -- manter o facho na cor da raridade enquanto sobrar item no corpo
        beamHeight     = 180,   -- altura do feixe vertical
        beamWidth      = 75,    -- largura do anel no chão
        offsetY        = 0,     -- ajuste fino de altura (px) depois da descida automática
        groundFactor   = 100,   -- % da altura do mob usada para descer o facho até o pé
        multiCorpse    = true,  -- manter o facho nos corpos já vistos (vários ao mesmo tempo)
        duration       = 2.6,   -- duração da explosão de luz
    },

    lootCelebration = {
        enabled       = true,     -- popups chamativos no estilo Azaath ao obter saques raros/marcos
        sound         = true,     -- fanfarra sonora por tipo de conquista
        edgeGlow      = true,     -- brilho suave nas bordas da tela
        glowIntensity = "normal", -- "normal" ou "soft"
        borderPulse   = true,     -- pulso luminoso percorrendo a moldura do card
        greenBoE      = true,     -- celebrar equipamentos verdes BoE saqueados
        quietFishing  = true,     -- aviso discreto para poções pescadas
        milestones    = true,     -- marcos de profissão (75, 150, 225, 300)
        rareKills     = true,     -- celebrar inimigos raros abatidos (com retrato 3D)
        showVendor    = true,     -- mostrar valor de venda em NPC
        showAH        = true,     -- mostrar valor estimado do Auctionator (se instalado)
        movableAlerts = true,     -- permitir arrastar um alerta ativo temporariamente
        durationScale = 1.0,      -- multiplicador de duração (0.5x a 2.0x)
        scale         = 1.0,      -- escala do card de celebração
        offsetX       = 0,        -- deslocamento horizontal a partir do centro
        offsetY       = 210,      -- deslocamento vertical a partir do centro
        watch         = {},       -- itemIDs customizados para vigiar
        ignore        = {},       -- itemIDs silenciados
        durations     = {},       -- durações customizadas por categoria
    },

    chat = {
        enabled        = true,  -- chat minimalista e imersivo no estilo Azaath
        backdrop       = true,  -- painel escuro Azaath com borda e filete
        activeTab      = "geral", -- aba ativa (Geral, Combate, Sussurros ou personalizada)
        channelFilter  = "FEED", -- compatibilidade retroativa
        cleanTabs      = true,  -- barra de abas limpa no topo
        cleanEditBox   = true,  -- barra de digitação estilizada com pílula de canal e contador
        hideButtons    = true,  -- oculta botões poluídos (menu, canal de voz, amigos rápidos)
        mouseScroll    = true,  -- rolagem com a roda do mouse e botão de retorno
        hoverLinks     = true,  -- mostra card de informações ao passar o mouse em links no chat
        showTimestamps = true,  -- exibe hora da mensagem
        showClassLevel = true,  -- exibe ícone de classe e nível antes do nome do jogador
        whisperToast   = true,  -- notificação discreta acima do chat quando chega sussurro
        whisperSound   = true,  -- alerta sonoro discreto ao receber sussurro
        activeAlpha    = 0.88,  -- opacidade ao passar o mouse ou digitar
        idleAlpha      = 0.0,   -- opacidade em repouso (fundo invisível estilo Azaath)
        idleTextAlpha  = 0.65,  -- opacidade do texto em repouso (levemente transparente)
        fontStyle      = "ptsans",  -- "ptsans" (fonte oficial UI/chat Azaath), "bold", ou "imfell"
        fontSize       = 13,        -- tamanho da fonte
        fontOutline    = "OUTLINE", -- contorno nítido Azaath
        width          = 420,
        height         = 290,
        offsetX        = 28,
        offsetY        = 48,
        scale          = 1,
        collapsed      = false,
        urlLinks       = true,  -- links http/www clicáveis para copiar
        shortChannels  = false, -- abrevia canais ([G], [P], [R], [1])
        keywords       = "",    -- palavras separadas por vírgula para destacar
        keywordSound   = true,  -- som discreto quando uma palavra-chave aparece
        saveHistory    = true,  -- restaura as últimas linhas após /reload
    },

    sheet = {
        enabled = true,        -- ficha completa Azaath; a tecla "Personagem" (C) passa a abri-la
        tab     = "character", -- última aba aberta
        sub     = "attributes", -- sub-aba do Personagem (atributos, conjuntos, títulos)
        pos     = nil,         -- posição salva ao arrastar o cabeçalho
    },

    talents = {
        enabled = true,  -- janela de talentos Azaath; a tecla de Talentos passa a abri-la
        pos     = nil,
    },

    professions = {
        enabled   = true, -- aba Ofícios (K / janelas de profissão)
        favorites = {},   -- receitas favoritadas
        cache     = {},   -- cache de receitas por personagem
    },

    character = {
        enabled = true,  -- equipamento ao redor do personagem; abre com a mochila (B)
        hideHUD = true,  -- esconde o HUD da Azaath enquanto o personagem está aberto
        scale   = 1,     -- escala dos espaços de equipamento (além do ajuste à tela)
        offsetX = 0,     -- deslocamento do conjunto em relação ao centro da tela
        offsetY = 0,
    },

    spellbook = {
        enabled = true,  -- livro Azaath; a tecla do livro de feitiços (P) passa a abri-lo
        pos     = nil,   -- posição salva ao arrastar o cabeçalho
    },

    skins = {
        tooltips = true,    -- tooltips no painel Azaath + borda na cor da raridade
        popups   = true,    -- caixas de confirmação e menus suspensos
        itemCard       = true,  -- card de item no estilo New World no lugar da tooltip
        itemCardSparks = true,  -- fagulhas no cabeçalho (quantidade pela raridade)
        itemCardScale  = 1,
    },

    tooltip = {
        enabled         = true,
        classColorNames = true,
        targetInfo      = true,
        guildRanks      = true,
        role            = true,
        npcID           = true,
        mount           = true,
        healthText      = true,
        hideInCombat    = false,
        anchorMode      = "default", -- "default" | "cursor" | "mover"
        offsetX         = -24,
        offsetY         = 90,
        scale           = 1.0,
    },

    experience = {
        enabled    = true,
        showBadge  = true,  -- exibe o selo de nível em losango
        showAtMax  = false, -- mantém a barra visível no nível máximo
        width      = 0,     -- 0 = largura automática na base da tela; > 0 = largura fixa (px)
        height     = 5,     -- altura da barra de XP segmentada (px)
        segments   = 20,    -- quantidade de divisórias (1 a 40)
        scale      = 1,     -- escala da barra de XP
        offsetX    = 0,     -- deslocamento horizontal da barra (px)
        offsetY    = 6,     -- distância da base da tela (px)
        badgeSize  = 34,    -- tamanho do losango de nível (px)
        badgeScale = 1,     -- escala do losango de nível
        badgeX     = 12,    -- distância esquerda do losango (px)
        badgeY     = 4,     -- distância inferior do losango (px)
    },

    micromenu = {
        enabled    = true,
        style      = "bdo", -- "bdo" (minimalista), "azaath" (arcano), "numenor" (forja/astrolábio), "tabletop" (mesa de RPG / WoW)
        buttonSize = 26,
        spacing    = 5,
        scale      = 1,
        anchor     = "BOTTOMRIGHT",
        offsetX    = -16,
        offsetY    = 14,
        idleAlpha  = 0.80, -- opacidade discreta em repouso (1.0 ao passar o mouse)
        collapsed  = false,
    },

    worldmap = {
        enabled        = true,  -- mapa-múndi próprio do Azaath (tecla do mapa); desligado, abre o da Blizzard
        style          = "auto", -- "auto" = segue a skin · "azaath" | "elegancy" | "blizzard"
        showUnexplored = true,  -- mostra as áreas ainda não exploradas (escurecidas)
        revealAll      = false, -- mostra as não exploradas coloridas, como se estivessem exploradas
        terrain        = true,  -- visão de terreno (imagens do minimapa) no lugar da arte pintada
        showNames      = true,  -- nomes das zonas e sub-regiões na visão de terreno
        rememberZoom   = true,  -- sempre abre o mapa no último zoom escolhido pelo usuário
        lastZoom       = nil,   -- último zoom relativo (zoom / zmin) na visão de terreno
        lastArtZoom    = nil,   -- último zoom relativo na visão de arte pintada
        maximized      = false, -- mapa em tela cheia (botão da barra superior / dois cliques nela)
        questCollapsed = {},    -- [zona] = true: grupo recolhido na lista de missões do mapa
        poiTaxi        = true,  -- mestres de voo no mapa (o seu lado e os neutros)
        taxiMap        = true,  -- falar com o mestre de voo abre este mapa no lugar do da Blizzard (Modules/MapTaxi.lua)
        poiDungeons    = true,  -- entradas de masmorras e raides
        poiQuests      = true,  -- missões do diário (de perto)
        questAreas     = true,  -- áreas das missões (onde ficam os objetivos), em dourado
        interiors      = "auto", -- interiores: "auto" (subterrâneos: cidades, cavernas, minas + a construção onde você está), "all", "off"
        poiGroup       = true,  -- membros do grupo/raide
        gatherHerb     = true,  -- pinos de ervas no mapa (Modules/MapGather.lua)
        gatherOre      = true,  -- pinos de minérios no mapa
        gatherOnlyKnown = false, -- só o que a sua profissão já colhe
        gatherLite     = true,  -- usar também os pontos do GatherLite, se ele estiver ligado
        gatherHide     = {},    -- [nome do nó] = true: tipo escondido no filtro
    },

    combattext = {
        enabled       = true,        -- dano flutuante no estilo Azaath
        fontStyle     = "cinzel",    -- "cinzel" (fonte oficial Azaath), "imfell", "ptsans"
        normalSize    = 28,          -- tamanho do dano normal (ampliado, nítido e legível)
        critSize      = 40,          -- tamanho do dano crítico (laranja, grande e imponente)
        offsetX       = 68,          -- deslocamento horizontal à direita do alvo (estilo Azaath)
        duration      = 1.15,        -- duração total da animação em segundos
        floatDistance = 48,          -- distância vertical que o número sobe (pixels)
        showIcons     = true,        -- ícone do tipo de dano (corte, perfuração, etc.)
        iconSize      = 26,          -- tamanho do ícone no dano normal
        critIconSize  = 38,          -- tamanho do ícone no dano crítico
        onlyMine      = true,        -- esconde o dano que aliados causam no seu alvo
        showPet       = true,        -- exibe dano causado pelo pet do jogador
        showPeriodic  = true,        -- exibe dano periódico (DoTs)
        showMiss      = true,        -- exibe erros (Esquiva, Apara, etc.)
        hideBlizzard  = true,        -- desativa o texto nativo da Blizzard
        scale         = 1,           -- escala geral do texto flutuante
    },

    actioncam = {
        enabled                    = true,   -- ativa o sistema de Câmera Action / Mouse Look nativo
        -- Mouse Look & Câmera
        mouseLookSpeed             = 100,    -- velocidade de giro da câmera (20-200)
        minCameraZoom              = 3,      -- zoom mínimo em jardas (0 = desligado)
        shoulderOffset             = 1.2,    -- deslocamento lateral da câmera (test_cameraOverShoulder)
        shoulderFollowsMouseLook   = false,  -- suaviza o ombro junto com o Mouse Look
        shoulderZoomScale          = true,   -- ombro proporcional à distância da câmera
        situations                 = true,   -- câmera muda por situação (combate, chefe, montaria...)
        situationZoomMemory        = true,   -- cada situação lembra a distância usada nela
        dynamicPitch               = true,   -- inclinação dinâmica (test_cameraDynamicPitch)
        dynamicPitchStrength       = 0.4,    -- força da inclinação dinâmica (0-1)
        autofocusLockedTarget      = false,  -- câmera segue o alvo travado (test_cameraTargetFocusEnemyEnable)
        respectMotionSickness      = false,  -- respeita opções de acessibilidade contra enjoo
        -- Vignette (escurecimento nas bordas)
        vignetteConditions         = "mouselook", -- CSV: mouselook | combat | interaction ("" = desligado)
        vignetteMatch              = "any",       -- "any" | "all"
        -- Comportamento Geral
        pulseCursor                = true,   -- pulso visual ao destravar o cursor
        hideTooltip                = true,   -- esconde tooltips durante o Mouse Look
        tooltipModifier            = "ALT",  -- tecla para espiar tooltip: ALT | CTRL | SHIFT
        sheathWeaponsWithMouselook = false,  -- embainha armas ao sair do Mouse Look
        closeWindowsOnMouseLook    = false,  -- tecla Mouse Look fecha janelas abertas
        ctrlToggle                 = true,   -- toque rápido no Ctrl alterna o Mouse Look (como a tecla V)
        interactUnit               = "target",
        -- Sons
        soundMouseLook             = true,
        soundTargetLock            = true,
        soundRadialMenu            = true,
        soundAllyCycle             = true,
        -- Mira (Crosshair)
        crosshair                  = true,
        crosshairStyle             = "diamond", -- "diamond" | "ring" | "dot" | "cross" | "star" | "hidden"
        crosshairScale             = 1.0,
        crosshairY                 = 100,    -- deslocamento vertical em pixels
        crosshairSteadyAim         = false,  -- reduz/zera balanço de cabeça da câmera para mira firme
        crosshairColors            = {},     -- overrides de cor por reação
        crosshairSituationalCondition = "local d = UnitIsDeadOrGhost and UnitIsDeadOrGhost('player')\nif d then return true end\nreturn false",
        crosshairSituationalStyle     = "hidden",
        -- HUD de Interação e Assistência
        interactionHUD             = true,   -- mostra prompt de interação abaixo da mira
        interactionHUDScale        = 1.0,    -- escala do texto/ícone de interação (independente da mira)
        crosshairTargetPreview     = true,   -- mostra prévia Azaath do alvo sob a mira no canto inferior direito
        interactionHUDPlayers      = true,   -- mostra nome/retrato de outros jogadores sob a mira
        disablePlayerInteract      = false,  -- desativa menu de contexto em jogadores ao interagir
        showTargetLockMarker       = true,   -- marcador na nameplate do alvo travado (focus)
        assistedHighlightMode      = "always", -- "always" | "combat" | "hidden"
        assistedHighlightSide      = "RIGHT",
        assistedHighlightScale     = 1.0,
        assistedHighlightPadding   = 24,
        -- Reticle Targeting (Soft Target)
        reticleTargeting           = true,   -- mira reticular (SoftTarget)
        softTargetEnemyRange       = 35,     -- alcance do SoftTargetEnemy/Friend (jardas)
        softTargetInteractRange    = 15,     -- alcance do SoftTargetInteract (jardas)
        reticleOutline             = true,   -- contorno brilhante no alvo (Outline 3)
        selectionCircleMode        = "target", -- "target" | "locked" | "soft" | "hidden"
        autoTargetLockOnAttack     = false,  -- trava foco automaticamente ao atacar
        targetLockBehavior         = "toggle", -- "toggle" | "switch"
        targetMenuKey              = "'",     -- tecla que abre o menu do alvo ("" = desligado)
        reticleCVarOverrides       = {},
        priorCVarSnapshot          = nil,
        -- Click Casting (botões do mouse no Mouse Look)
        useGlobalBindings          = true,
        macroInjectionClickCastOnly = false,
        excludeFromTargetingSpells = "",
        castAtCursorSpells         = "",
        bindings = {
            button1      = { enabled = true, key = "BUTTON1",       value = "TARGETMOUSEOVER", macroName = "" },
            button2      = { enabled = true, key = "BUTTON2",       value = "STARTATTACK",     macroName = "" },
            shiftbutton1 = { enabled = true, key = "SHIFT-BUTTON1", value = "ACTIONBUTTON3",   macroName = "" },
            shiftbutton2 = { enabled = true, key = "SHIFT-BUTTON2", value = "ACTIONBUTTON4",   macroName = "" },
            ctrlbutton1  = { enabled = true, key = "CTRL-BUTTON1",  value = "ACTIONBUTTON5",   macroName = "" },
            ctrlbutton2  = { enabled = true, key = "CTRL-BUTTON2",  value = "ACTIONBUTTON6",   macroName = "" },
            altbutton1   = { enabled = true, key = "ALT-BUTTON1",   value = "TARGETMOUSEOVER", macroName = "" },
            altbutton2   = { enabled = true, key = "ALT-BUTTON2",   value = "CLEARTARGET",     macroName = "" },
        },
        -- Modo Suporte
        supportModePage            = 2,          -- página de barra ao ativar (2-6, 0 = não troca)
        supportModeNameplateMode   = "friendly", -- "keep" | "friendly" | "all" | "none"
        supportModeCrosshairFirst  = false,
        supportModeTintVignette    = true,
        supportModeActive          = false,
        -- Ciclo de Aliados (Ally Cycle)
        allyCycle = {
            showHud                 = true,
            hudSide                 = "BOTTOM",
            scale                   = 1.0,
            padding                 = 24,
            skipPlayer              = true,
            extraUnits              = "playerPet", -- CSV: playerPet | partyPets
            restoreAllyAfterHarm    = false,
        },
        -- Menu Radial
        radialEnabled              = true,
        radialBackdrop             = true,  -- false: menu radial transparente (só os aros)
        radialConsumables          = { 6948 }, -- Pedra de Regresso no slot 1 por padrão
        radialSpells               = {},       -- habilidades da aba Habilidades (IDs de feitiço)
        radialWheels               = {},
        partyWheelSpells           = "",
        -- Auto Cursor Unlock
        frameWatching              = true,
        watchlist                  = {},
        mountsToUnlock             = "",
        customCondition            = "",
        customConditionOnce        = false,
        customLockCondition        = "",
        customLockConditionOnce    = false,
        -- Perfis por personagem
        chars                      = {},
    },

    -- Destaque de objetos do mundo e nós no minimapa (Olho de Azaath nativo)
    olho = {
        enabled        = true,
        range          = 15,
        arc            = 2,
        glowOnly       = false,
        exclusive      = true,
        silhouette     = true,
        hideInCombat   = false,
        hideInInstance = false,
    },
}

-- Versão do esquema do banco. Ao mudar o layout padrão de forma incompatível,
-- incremente: bancos antigos são redefinidos uma vez (ver ADDON_LOADED).
Azaath.DB_VERSION = 2

--------------------------------------------------------------------------------
-- Mídia e paleta (inspiradas na linguagem visual de Azaath; arte própria)
--------------------------------------------------------------------------------
local MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"

-- Validador seguro de fontes: verifica se o motor gráfico do WoW consegue carregar
-- o arquivo .ttf. Se o jogo foi iniciado antes da cópia de novos arquivos, o cliente WoW
-- exige reinicialização completa para indexar novos .ttf; enquanto isso, usamos o
-- fallback nativo de forma 100% transparente sem quebrar nada nem retornar nil.
local probeFS
local function SafeFont(path, fallback)
    if not probeFS and UIParent and UIParent.CreateFontString then
        probeFS = UIParent:CreateFontString(nil, "BACKGROUND", "GameFontNormal")
    end
    if path and probeFS then
        local ok = pcall(probeFS.SetFont, probeFS, path, 12, "")
        if ok then
            local cur = probeFS:GetFont()
            if cur and (string.lower(cur) == string.lower(path) or string.find(string.lower(cur), string.lower(path), 1, true)) then
                return path
            end
        end
    end
    return fallback
end

local fontPTSans   = SafeFont(MEDIA .. "Fonts\\PTSans-Regular.ttf", "Fonts\\ARIALN.TTF")
local fontPTSansB  = SafeFont(MEDIA .. "Fonts\\PTSans-Bold.ttf", fontPTSans or "Fonts\\ARIALN.TTF")
local fontCinzelB  = SafeFont(MEDIA .. "Fonts\\Cinzel-Bold.ttf", "Fonts\\FRIZQT__.TTF")
local fontCinzelR  = SafeFont(MEDIA .. "Fonts\\Cinzel-Regular.ttf", fontCinzelB or "Fonts\\FRIZQT__.TTF")
local fontIMFell   = SafeFont(MEDIA .. "Fonts\\IMFell-Regular.ttf", fontCinzelR or "Fonts\\FRIZQT__.TTF")
local fontIMFellI  = SafeFont(MEDIA .. "Fonts\\IMFell-Italic.ttf", fontIMFell)
-- Card de atributos (tecla C): sans larga do conceito
local fontCardSB   = SafeFont(MEDIA .. "Fonts\\SegoeUI-Semibold.ttf", fontPTSansB or "Fonts\\ARIALN.TTF")
local fontCardR    = SafeFont(MEDIA .. "Fonts\\SegoeUI-Regular.ttf", fontCardSB or fontPTSans)
-- Skin Black Desert: Noto Sans Medium (fonte da interface do BDO)
local fontBDO      = SafeFont(MEDIA .. "Fonts\\NotoSans-Medium.ttf", fontPTSans)
local fontBDOB     = SafeFont(MEDIA .. "Fonts\\NotoSans-SemiBold.ttf", fontBDO)

Azaath.media = {
    path        = MEDIA,
    font        = fontPTSans,    -- fonte UI limpa Azaath (chat, objetivos, loot, botões)
    fontBold    = fontPTSansB,   -- números, quantidades e destaques em negrito
    fontTitle   = fontIMFell,    -- fonte oficial de títulos Azaath (Pilgrimage of Pain, Isle of Night)
    fontTitleB  = fontCinzelB,   -- títulos monumentais em maiúsculas (bússola, brasões, abas)
    fontCinzel  = fontCinzelR,   -- nomes de inimigos (serifa clássica, peso normal)
    fontDamage  = fontCinzelB,   -- fonte oficial dos números de dano Azaath (Cinzel Bold, mesma do inventário e UI)
    fontDamageR = fontCinzelR,
    fontItalic  = fontIMFellI,
    fontCard    = fontCardSB,    -- card "Atributos & Combate" (rótulos, números)
    fontCardR   = fontCardR,
    fontBDO     = fontBDO,
    fontBDOB    = fontBDOB,  -- número do nível no losango
    blank       = "Interface\\Buttons\\WHITE8X8",
}

-- Define globalmente a fonte padrão de texto de dano (3.3.5 e Classic)
_G.DAMAGE_TEXT_FONT = fontCinzelB

-- Registro de fontes no LibSharedMedia para compatibilidade geral de addons
local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
if LSM then
    pcall(LSM.Register, LSM, "font", "PT Sans", Azaath.media.font)
    pcall(LSM.Register, LSM, "font", "PT Sans Bold", Azaath.media.fontBold)
    pcall(LSM.Register, LSM, "font", "IM Fell DW Pica", Azaath.media.fontTitle)
    pcall(LSM.Register, LSM, "font", "IM Fell DW Pica Italic", Azaath.media.fontDamage)
    pcall(LSM.Register, LSM, "font", "Cinzel Bold", Azaath.media.fontTitleB)
end

Azaath.colors = {
    gold      = { 0.79, 0.66, 0.42 },  -- filetes e bordas
    cream     = { 0.93, 0.90, 0.83 },  -- texto principal
    accent    = { 0.96, 0.78, 0.38 },  -- destaques (marcadores, ativo)
    dark      = { 0.07, 0.085, 0.10 }, -- painéis azul-carvão
    dim       = { 0.58, 0.60, 0.60 },  -- texto secundário
    parchment = { 0.87, 0.85, 0.80 },  -- preenchimento da vida do jogador
    slate     = { 0.34, 0.38, 0.42 },  -- bordas de botões
}

Azaath.DEFAULT_ACCENT = { 0.96, 0.78, 0.38 }
Azaath._accentCallbacks = Azaath._accentCallbacks or {}

function Azaath:GetAccentColor()
    local theme = Azaath.db and Azaath.db.theme
    if theme and theme.useClassAccent and UnitClass then
        local _, cls = UnitClass("player")
        local cc = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
        if cc and cc.r and cc.g and cc.b then
            return cc.r, cc.g, cc.b
        end
    end
    local ac = theme and theme.accent
    if type(ac) == "table" and type(ac[1]) == "number" and type(ac[2]) == "number" and type(ac[3]) == "number" then
        return ac[1], ac[2], ac[3]
    end
    local def = Azaath.DEFAULT_ACCENT
    return def[1], def[2], def[3]
end

function Azaath:RegisterAccent(fn)
    if type(fn) ~= "function" then return end
    for _, existing in ipairs(Azaath._accentCallbacks) do
        if existing == fn then return end
    end
    Azaath._accentCallbacks[#Azaath._accentCallbacks + 1] = fn
end

function Azaath:ApplyAccent()
    local r, g, b = Azaath:GetAccentColor()
    local ac = Azaath.colors.accent
    ac[1], ac[2], ac[3] = r, g, b
    for _, fn in ipairs(Azaath._accentCallbacks) do
        pcall(fn, r, g, b)
    end
end

-- Espaça as letras de um título ("POSTREKHIN" -> "P O S T R E K H I N"),
-- imitando o tracking largo dos títulos do Azaath (FontString 3.3.5 não tem
-- espaçamento de letras). Palavras ficam separadas por 3 espaços.
-- string.upper só conhece ASCII: acentos do português são convertidos à mão
local ACCENT_UPPER = {
    ["á"] = "Á", ["à"] = "À", ["â"] = "Â", ["ã"] = "Ã", ["é"] = "É", ["ê"] = "Ê",
    ["í"] = "Í", ["ó"] = "Ó", ["ô"] = "Ô", ["õ"] = "Õ", ["ú"] = "Ú", ["ü"] = "Ü", ["ç"] = "Ç",
}
function Azaath.Upper(text)
    if text == nil then return "" end
    if type(text) ~= "string" or Azaath.IsSecret(text) then return "" end
    return (text:upper():gsub("\195[\160-\191]", ACCENT_UPPER))
end

function Azaath.Tracked(text)
    if type(text) ~= "string" or Azaath.IsSecret(text) then return "" end
    text = Azaath.Upper(text)
    local out = {}
    for word in text:gmatch("%S+") do
        local letters = {}
        -- percorre caracteres UTF-8 inteiros (acentos têm 2 bytes)
        for ch in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            letters[#letters + 1] = ch
        end
        out[#out + 1] = table.concat(letters, " ")
    end
    return table.concat(out, "   ")
end

-- Formata 3010 -> "3,010" (BreakUpLargeNumbers não existe na 3.3.5)
function Azaath.Thousands(n)
    local s = tostring(math.floor((n or 0) + 0.5))
    local formatted
    repeat
        s, formatted = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until formatted == 0
    return s
end

-- 47530 -> "4 ouro  75 prata  30 cobre" (com as cores das moedas)
function Azaath.FormatMoney(copper)
    copper = copper or 0
    local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = format("|cffffd700%s|r %s", Azaath.Thousands(g), Azaath.L("ouro", "gold")) end
    if s > 0 then parts[#parts + 1] = format("|cffc7c7cf%d|r %s", s, Azaath.L("prata", "silver")) end
    if c > 0 or #parts == 0 then parts[#parts + 1] = format("|cffeda55f%d|r %s", c, Azaath.L("cobre", "copper")) end
    return table.concat(parts, "  ")
end

--------------------------------------------------------------------------------
-- Menu de contexto próprio (no lugar do UIDropDownMenu)
-- Abrir um UIDropDownMenu a partir de código de addon contamina as globais
-- UIDROPDOWNMENU_* e quebra "Definir foco" nos menus da Blizzard. Este menu
-- é um frame comum: só deve conter ações NÃO protegidas.
--   entries = { title = "Nome", { text = "...", func = fn, disabled = bool }, ... }
--------------------------------------------------------------------------------
local menu
local MENU_ROW, MENU_W = 18, 170

local function Menu_OnUpdate(self, elapsed)
    -- fecha sozinho com o mouse fora por 1.5s
    local over = (self.IsMouseOver and self:IsMouseOver()) or (_G.MouseIsOver and _G.MouseIsOver(self))
    if over then
        self.idle = 0
    else
        self.idle = self.idle + elapsed
        if self.idle > 1.5 then self:Hide() end
    end
end

function Azaath:ShowMenu(entries)
    local c, media = self.colors, self.media
    if not menu then
        menu = CreateFrame("Frame", "AzaathUIMenu", UIParent)
        menu:SetFrameStrata("DIALOG")
        menu:SetWidth(MENU_W)
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        Azaath.SetBackdrop(menu, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        menu:SetBackdropColor(c.dark[1], c.dark[2], c.dark[3], 0.96)
        menu:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.6)
        menu.title = menu:CreateFontString(nil, "OVERLAY")
        menu.title:SetFont(media.fontTitleB, 11, "")
        menu.title:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
        menu.title:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -8)
        menu.rows = {}
        menu.idle = 0
        menu:SetScript("OnUpdate", Menu_OnUpdate)
        menu:SetScript("OnShow", function(f) f.idle = 0 end)
        menu:Hide()
        tinsert(UISpecialFrames, "AzaathUIMenu") -- fecha com ESC
    end

    local top = 8
    if entries.title then
        menu.title:SetText(entries.title)
        menu.title:Show()
        top = 26
    else
        menu.title:Hide()
    end

    for i, entry in ipairs(entries) do
        local row = menu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row:SetHeight(MENU_ROW)
            row:SetHighlightTexture(media.blank)
            local hl = row:GetHighlightTexture()
            hl:SetVertexColor(1, 1, 1)
            hl:SetAlpha(0.08)
            row.text = row:CreateFontString(nil, "OVERLAY")
            row.text:SetFont(media.font, 13, "")
            row.text:SetPoint("LEFT", row, "LEFT", 10, 0)
            row:SetScript("OnClick", function(r)
                menu:Hide()
                if r.func then r.func() end
            end)
            menu.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -(top + (i - 1) * MENU_ROW))
        row:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -1, -(top + (i - 1) * MENU_ROW))
        row.text:SetText(entry.text)
        row.func = entry.func
        if entry.disabled then
            row:Disable()
            row.text:SetTextColor(c.dim[1], c.dim[2], c.dim[3])
        else
            row:Enable()
            row.text:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
        end
        row:Show()
    end
    for i = #entries + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetHeight(top + #entries * MENU_ROW + 8)

    local scale = UIParent:GetEffectiveScale()
    local x, y = GetCursorPosition()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    menu:Show()
end

--------------------------------------------------------------------------------
-- Utilitários
--------------------------------------------------------------------------------
local PREFIX = "|cffe3c78bAzaath|r|cffbfa77bUI|r: "

function Azaath:Print(msg, ...)
    if select("#", ...) > 0 then
        msg = msg:format(...)
    end
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. tostring(msg))
end

local function MergeDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = MergeDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
    return dst
end

Azaath.MergeDefaults = MergeDefaults

function Azaath.CopyDeep(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Azaath.CopyDeep(x) end
    return t
end

-- Volta este personagem aos padrões (o modelo da conta também, senão ele seria copiado de volta)
function Azaath.ResetDB()
    if type(AzaathUIProfilesDB) == "table" and Azaath.CurrentProfile then
        local cur = Azaath:CurrentProfile()
        if type(AzaathUIProfilesDB.profiles) == "table" and cur then
            AzaathUIProfilesDB.profiles[cur] = nil
        end
    end
    AzaathUIDB = nil
    AzaathUICharDB = nil
    AzaathUICharPrivateDB = nil
end

-- Chama um método de módulo isolando erros: um módulo quebrado não derruba os demais.
-- Diagnóstico: guarda os últimos erros de Lua do addon no AzaathUIDB.errorLog
-- (o cliente esconde erros por padrão; o arquivo salvo é gravado no /reload)
local pendingErrors = {}
function Azaath.LogError(msg)
    local line = (date and date("%H:%M:%S") or "") .. " " .. tostring(msg)
    local db = Azaath.db
    if type(db) ~= "table" then
        pendingErrors[#pendingErrors + 1] = line -- antes do ADDON_LOADED
        return
    end
    db.errorLog = type(db.errorLog) == "table" and db.errorLog or {}
    local log = db.errorLog
    log[#log + 1] = line
    while #log > 60 do table.remove(log, 1) end
end

--------------------------------------------------------------------------------
-- Censo de erros de Lua (de qualquer addon)
--------------------------------------------------------------------------------
-- O cliente esconde os erros por padrão. Quando eles se repetem, aparece o aviso
-- "Há muitos erros relacionados aos seus AddOns". Aqui todo erro não tratado é
-- contado por addon e por mensagem normalizada, com a pilha da primeira ocorrência
-- (só as linhas de arquivos de addon; os quadros deste censo ficam de fora):
--   /azaath erros [tudo]   resumo no chat (tudo = com pilha)
--   /azaath erros copiar   abre o texto num EditBox (Ctrl+C para copiar)
--   /azaath erros on|off   liga/desliga a exibição de erros do próprio jogo
--   /azaath erros limpar   zera o censo
-- A sessão fica em AzaathUIDB.errors; a anterior, em AzaathUIDB.errorsLast.
local ERR_MAX      = 25 -- assinaturas distintas guardadas
local ERR_STACK    = 6  -- linhas de pilha por assinatura
local ERR_WARN_AT  = 25 -- repetições de um mesmo erro antes do aviso no chat
local ERR_WARN_MAX = 3  -- avisos no chat por sessão

local errStats = { total = 0, list = {}, warned = 0 } -- errStats.list vai para o SavedVariables
local errByKey = {}
local errSkip = {} -- funções do próprio censo (para não entrarem na pilha)

-- Números e endereços variáveis não podem separar ocorrências do mesmo erro.
local function ErrKey(msg)
    local s = msg:gsub("0x%x+", "0x?"):gsub("%d+", "n")
    return s:sub(1, 160)
end

-- Pilha a partir do erro (o tratador e o censo ficam de fora), só com arquivos de addon.
local function ErrTrace()
    local out, n, level = {}, 0, 2
    while n < ERR_STACK do
        local info = debug.getinfo(level, "Slnf")
        if not info then break end
        level = level + 1
        if info.what ~= "C" and info.func and not errSkip[info.func] then
            local src = info.source or info.short_src or ""
            if src:find("AddOns", 1, true) then
                src = src:gsub("^.*[\\/]AddOns[\\/]", "")
                n = n + 1
                out[n] = ("%s:%d%s"):format(src, info.currentline or 0,
                    info.name and ("  (" .. info.name .. ")") or "")
            end
        end
    end
    return table.concat(out, "\n")
end

local function ErrWarn(e)
    if errStats.warned >= ERR_WARN_MAX then return end
    errStats.warned = errStats.warned + 1
    local text = (Azaath.L("|cffff8080%d erros de Lua|r de %s: ", "|cffff8080%d Lua errors|r from %s: ")):format(e.count, e.addon) .. tostring(e.msg)
    local function show()
        Azaath:Print(text .. Azaath.L("  (|cffe3c78b/azaath erros|r para o relatório)", "  (|cffe3c78b/azaath errors|r for report)"))
    end
    if _G.C_Timer and _G.C_Timer.After then pcall(_G.C_Timer.After, 0, show) else pcall(show) end
end

local function ErrRecord(msg)
    local raw = tostring(msg or "?")
    errStats.total = errStats.total + 1
    local e = errByKey[ErrKey(raw)]
    if e then
        e.count = e.count + 1
        e.last = time()
        if e.count == ERR_WARN_AT then pcall(ErrWarn, e) end
        return
    end
    if #errStats.list >= ERR_MAX then return end
    local ok, trace = pcall(ErrTrace)
    trace = ok and type(trace) == "string" and trace or ""
    e = {
        addon = trace:match("^([^\\/\n]+)") or "?",
        msg   = (raw:gsub("Interface[\\/]AddOns[\\/]", "")):sub(1, 220),
        count = 1,
        first = time(),
        last  = time(),
        stack = trace,
    }
    errStats.list[#errStats.list + 1] = e
    errByKey[ErrKey(raw)] = e
end

-- Texto puro (uma linha por item), usado no chat e na caixa de copiar.
local function ErrReport(detail)
    local lines = { (Azaath.L("AzaathUI: %d erro(s) de Lua nesta sessão, em %d tipo(s)%s", "AzaathUI: %d Lua error(s) this session, across %d type(s)%s")):format(
        errStats.total, #errStats.list, errStats.started and (Azaath.L(" (desde ", " (since ") .. errStats.started .. ")") or "") }
    local list = {}
    for i = 1, #errStats.list do list[i] = errStats.list[i] end
    table.sort(list, function(a, b) return (a.count or 0) > (b.count or 0) end)
    for _, e in ipairs(list) do
        lines[#lines + 1] = ("%dx [%s] %s"):format(e.count or 0, e.addon or "?", e.msg or "?")
        if detail and e.stack and e.stack ~= "" then
            for line in e.stack:gmatch("[^\n]+") do lines[#lines + 1] = "    " .. line end
        end
    end
    local log = Azaath.db and Azaath.db.errorLog
    if type(log) == "table" and #log > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = Azaath.L("Erros tratados pelo addon (AzaathUIDB.errorLog, últimos ", "Errors handled by the addon (AzaathUIDB.errorLog, last ") .. #log .. "):"
        for i = math.max(1, #log - 9), #log do lines[#lines + 1] = "    " .. tostring(log[i]) end
    end
    if errStats.total == 0 then lines[#lines + 1] = Azaath.L("Nenhum erro de Lua desde o login. Bom sinal.", "No Lua errors since login. Good sign.") end
    return table.concat(lines, "\n")
end

-- Janela só para copiar o relatório (EditBox: Ctrl+C).
local function ErrCopyBox(text)
    local f = Azaath.errReportBox
    if not f then
        f = CreateFrame("Frame", "AzaathUIErrorReport", UIParent)
        f:SetSize(640, 440)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Azaath.SetBackdrop(f, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        f:SetBackdropColor(0.04, 0.04, 0.05, 0.97)
        f:SetBackdropBorderColor(0.89, 0.78, 0.55, 0.65)

        local title = f:CreateFontString(nil, "OVERLAY")
        title:SetFont(Azaath.media.fontTitleB, 13, "")
        title:SetTextColor(0.89, 0.78, 0.55)
        title:SetPoint("TOPLEFT", 14, -10)
        f.title = title

        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 2, 2)

        local eb = CreateFrame("EditBox", nil, f)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(0)
        eb:SetFont(Azaath.media.font, 11, "")
        eb:SetPoint("TOPLEFT", 14, -36)
        eb:SetPoint("BOTTOMRIGHT", -14, 14)
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        f.text = eb
        Azaath.errReportBox = f
        tinsert(UISpecialFrames, "AzaathUIErrorReport") -- fecha com ESC
    end
    if f.title then f.title:SetText(Azaath.L("AzaathUI — relatório de erros (Ctrl+C copia)", "AzaathUI — error report (Ctrl+C to copy)")) end
    f.text:SetText(text)
    f:Show()
    f.text:HighlightText()
    f.text:SetFocus()
end

do
    local prev = geterrorhandler()
    local function Handler(msg, ...)
        local s = tostring(msg)
        if s:find("AzaathUI", 1, true) then pcall(Azaath.LogError, s) end
        pcall(ErrRecord, s)
        if prev then return prev(msg, ...) end
    end
    errSkip[Handler] = true
    errSkip[ErrRecord] = true
    seterrorhandler(Handler)
    -- "ação bloqueada" (a janela de Desativar/Ignorar): anota qual função o jogo barrou
    local blocked = CreateFrame("Frame")
    for _, ev in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN" }) do
        pcall(blocked.RegisterEvent, blocked, ev)
    end
    blocked:SetScript("OnEvent", function(_, event, addon, func)
        if addon ~= "AzaathUI" then return end
        pcall(Azaath.LogError, ("%s: %s (combate: %s)"):format(event, tostring(func),
            tostring(InCombatLockdown and InCombatLockdown())))
        -- a pilha no momento do bloqueio (o evento chega durante a chamada barrada)
        local ok, stack = pcall(debugstack, 2, 30, 0)
        if ok and type(stack) == "string" then
            for line in stack:gmatch("[^\n]+") do pcall(Azaath.LogError, "  " .. line) end
        end
    end)
end

local function SafeCall(mod, method, ...)
    local fn = mod[method]
    if type(fn) ~= "function" then return end
    local ok, err = pcall(fn, mod, ...)
    if not ok then
        local msg = ("AzaathUI [%s:%s] %s"):format(mod.name, method, tostring(err))
        pcall(Azaath.LogError, msg)
        geterrorhandler()(msg)
    end
end
Azaath.SafeCall = SafeCall

--------------------------------------------------------------------------------
-- Frames base
--------------------------------------------------------------------------------
-- Raiz de toda a interface Azaath. Filho de UIParent => respeita Alt+Z e cinemáticas.
local root = CreateFrame("Frame", "AzaathUIRoot", UIParent)
root:SetAllPoints(UIParent)
Azaath.root = root

-- Frame oculto usado como "pai" de frames da Blizzard que queremos sumir.
-- Reparentar para um pai oculto é a forma limpa: não substitui métodos (sem taint)
-- e o frame continua invisível mesmo que o código da Blizzard chame :Show().
local hider = CreateFrame("Frame", "AzaathUIHider")
hider:Hide()
Azaath.hider = hider

--------------------------------------------------------------------------------
-- Sistema de módulos
--------------------------------------------------------------------------------
Azaath.modules = {}
Azaath.moduleOrder = {}

function Azaath:NewModule(name)
    assert(not self.modules[name], "AzaathUI: módulo duplicado: " .. tostring(name))
    local mod = { name = name }
    self.modules[name] = mod
    tinsert(self.moduleOrder, name)
    return mod
end

function Azaath:GetModule(name)
    return self.modules[name]
end

function Azaath:IterateModules()
    local i = 0
    return function()
        i = i + 1
        local name = self.moduleOrder[i]
        if name then return name, self.modules[name] end
    end
end

--------------------------------------------------------------------------------
-- Eventos e fila fora de combate
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
local combatQueue = {}

-- Executa func imediatamente, ou assim que o jogador sair de combate.
-- Retorna true se executou na hora.
function Azaath:RunOutOfCombat(func)
    if not InCombatLockdown() then
        func()
        return true
    end
    tinsert(combatQueue, func)
    Azaath.SafeRegister(events, "PLAYER_REGEN_ENABLED")
    return false
end

local function FlushCombatQueue()
    events:UnregisterEvent("PLAYER_REGEN_ENABLED")
    for i = 1, #combatQueue do
        local ok, err = pcall(combatQueue[i])
        if not ok then geterrorhandler()(err) end
    end
    wipe(combatQueue)
end

-- Mostra/esconde toda a camada Azaath.
function Azaath:SetUIShown(show)
    self.db.enabled = show and true or false
    local ranNow = self:RunOutOfCombat(function()
        if self.db.enabled then root:Show() else root:Hide() end
        for _, mod in self:IterateModules() do
            SafeCall(mod, "OnVisibilityChanged", self.db.enabled)
        end
    end)
    if not ranNow then
        self:Print(Azaath.L("em combate: a alteração será aplicada ao sair do combate.", "in combat: the change will apply after leaving combat."))
    end
end

-- Escala geral e ajuste automático para manter todos os elementos dentro da
-- tela sempre que a escala (Blizzard ou AzaathUI) ou a resolução mudarem.
-- O root tem filhos protegidos (barras de ação), então em combate é adiado.
function Azaath.ClampToScreen(frame, pad)
    if not frame or not UIParent then return 0, 0 end
    if frame.IsProtected and frame:IsProtected() and InCombatLockdown() then return 0, 0 end
    if frame.SetClampedToScreen then pcall(frame.SetClampedToScreen, frame, true) end

    local left, right, bottom, top = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    local fs = frame:GetEffectiveScale()
    local us = UIParent:GetEffectiveScale()
    if not (left and right and bottom and top and fs and us) or fs <= 0 or us <= 0 then
        frame._azClampDX, frame._azClampDY = 0, 0
        return 0, 0
    end

    local sLeft   = (UIParent:GetLeft()   or 0) * us
    local sRight  = (UIParent:GetRight()  or UIParent:GetWidth()  or 0) * us
    local sBottom = (UIParent:GetBottom() or 0) * us
    local sTop    = (UIParent:GetTop()    or UIParent:GetHeight() or 0) * us
    if sRight <= sLeft or sTop <= sBottom then
        frame._azClampDX, frame._azClampDY = 0, 0
        return 0, 0
    end

    local pL, pR, pB, pT
    if type(pad) == "table" then
        pL, pR, pB, pT = (pad.left or 0) * us, (pad.right or 0) * us, (pad.bottom or 0) * us, (pad.top or 0) * us
    else
        local p = (pad or 0) * us
        pL, pR, pB, pT = p, p, p, p
    end

    left, right   = left * fs, right * fs
    bottom, top   = bottom * fs, top * fs
    local fw, fh  = right - left, top - bottom
    local sw, sh  = (sRight - sLeft) - (pL + pR), (sTop - sBottom) - (pB + pT)
    local dxPx, dyPx = 0, 0

    if fw <= sw then
        if left < sLeft + pL then dxPx = (sLeft + pL) - left
        elseif right > sRight - pR then dxPx = (sRight - pR) - right end
    else
        dxPx = (sLeft + sRight) / 2 - (left + right) / 2
    end
    if fh <= sh then
        if bottom < sBottom + pB then dyPx = (sBottom + pB) - bottom
        elseif top > sTop - pT then dyPx = (sTop - pT) - top end
    else
        dyPx = (sBottom + sTop) / 2 - (bottom + top) / 2
    end

    local dx, dy = dxPx / fs, dyPx / fs
    if math.abs(dxPx) >= 0.5 or math.abs(dyPx) >= 0.5 then
        local n = frame:GetNumPoints()
        if n and n > 0 then
            local pts = {}
            for i = 1, n do pts[i] = { frame:GetPoint(i) } end
            frame:ClearAllPoints()
            for i = 1, n do
                local p = pts[i]
                frame:SetPoint(p[1], p[2], p[3], (p[4] or 0) + dx, (p[5] or 0) + dy)
            end
        end
        frame._azClampDX, frame._azClampDY = dx, dy
    else
        frame._azClampDX, frame._azClampDY = 0, 0
    end
    return frame._azClampDX, frame._azClampDY
end

local SCALE_LAYOUT_MODULES = {
    "BDOHUD", "UnitFrames", "PetFrame", "AmmoFrame", "Experience", "Compass",
    "ActionBars", "StancePetBars", "CastBar", "Minimap", "Auras",
    "PartyFrames", "QuestTracker", "MicroMenu", "Dialog", "Loot",
    "Chat", "Merchant",
}

local scaleRefreshFrame = CreateFrame("Frame")
scaleRefreshFrame:Hide()
scaleRefreshFrame:SetScript("OnUpdate", function(self)
    self:Hide()
    if Azaath.RefreshScaleLayout then Azaath:RefreshScaleLayout() end
end)

local function ScheduleScaleRefresh()
    scaleRefreshFrame:Show()
end

function Azaath:RefreshScaleLayout()
    if not self.db then return end
    self:RunOutOfCombat(function()
        root:ClearAllPoints()
        root:SetAllPoints(UIParent)
        root:SetScale(self.db.scale or 1)
        for _, name in ipairs(SCALE_LAYOUT_MODULES) do
            local mod = self:GetModule(name)
            if mod and mod.ApplyLayout then
                local ok, err = pcall(mod.ApplyLayout, mod)
                if not ok and self.LogError then
                    self.LogError("AzaathUI scale [" .. name .. "]: " .. tostring(err))
                end
            end
        end
        local cfg = self:GetModule("Config")
        if cfg and cfg.OnScaleChanged then pcall(cfg.OnScaleChanged, cfg) end
    end)
end

function Azaath:ApplyScale()
    self:RefreshScaleLayout()
    ScheduleScaleRefresh()
end

--------------------------------------------------------------------------------
-- Perfis de geometria por disposição ("az" = skin Modern, "split" = NextGen,
-- "blizzard" = barras do jogo). Mexer nos elementos (Modo de Edição ou
-- opções) numa disposição não altera as outras: cada uma guarda a sua cópia
-- de posição/tamanho/escala. Opções de comportamento (ligado/desligado,
-- atalhos, fontes...) continuam compartilhadas.
-- AzaathUIDB.layoutProfiles = { active = "az", az = { [caminho] = { chave = valor } }, ... }
--------------------------------------------------------------------------------
local GEO_PATHS = {
    "experience", "compass", "minimap", "party", "questtracker", "micromenu",
    "dialog", "loot", "chat",
    "unitframes.player", "unitframes.target", "unitframes.pet", "unitframes.blizzPlayer", "unitframes.blizzTarget", "ammo",
    "castbar.player", "castbar.target",
    "actionbars", "actionbars.bar1", "actionbars.bar2", "actionbars.bar3",
    "actionbars.bar4", "actionbars.bar5", "actionbars.bar6", "actionbars.blizzMicro", "actionbars.blizzBags",
    "actionbars.blizzXP", "actionbars.blizzCapL", "actionbars.blizzCapR",
    "actionbars.bag", "actionbars.pet", "actionbars.stance",
    "auras.playerBuffs", "auras.playerDebuffs", "auras.target",
    "lootCelebration",
}
local GEO_KEYS = {
    "offsetX", "offsetY", "scale", "width", "height", "size", "buttonSize",
    "smallSize", "spacing", "cols", "perRow", "perCol", "customPos", "healthHeight",
    "powerHeight", "segments", "maxHeight", "barHeight", "nameFont", "fov",
    "badgeX", "badgeY", "badgeSize", "badgeScale", "feedX", "feedY", "feedScale",
    "ringSize", "anchor", "blizzWidth", "blizzBtnSize", "blizzCols", "blizzAttached", "scaleCustom", "orientation", "growDir",
}
Azaath.LAYOUT_GEO_PATHS, Azaath.LAYOUT_GEO_KEYS = GEO_PATHS, GEO_KEYS

-- Skins da Azaath UI (apenas barra de tarefas e frame do personagem):
-- "modern" = Azaath Modern (HUD com losango/XP sob a vida)
-- "bdo"    = Black Desert (HUD própria, BDOHUD.lua)
-- "blizzard" = quadros padrão do jogo
function Azaath.IsAzLayout(layout)
    return layout == "az" or layout == "azclassic"
end

-- Opção 2 (split): duas barras de 12 teclas na base, uma de cada lado da vida
function Azaath.IsSplitLayout(layout)
    return layout == "split"
end

-- Barras em grade de 6 colunas (Opção 1 e Opção 2): 12 teclas em 2 fileiras
function Azaath.IsSixCols(layout)
    return Azaath.IsAzLayout(layout) or Azaath.IsSplitLayout(layout)
end

-- Quantos botões cada barra de ação mostra. "actionbars.barN.numButtons" vale
-- para todas as skins/disposições (não entra no perfil de geometria): 0 ou
-- ausente = padrão, 12 nas barras 1-4 e 6 nas barras 5/6 (utilidades).
function Azaath.GetBarButtonCount(id, db)
    db = db or (Azaath.db and Azaath.db.actionbars) or {}
    local barID = id or 1
    local maxBtn = (barID >= 5) and 6 or 12
    local cfg = db["bar" .. barID]
    local n = tonumber(cfg and cfg.numButtons)
    if not n or n <= 0 then n = maxBtn end
    n = math.floor(n + 0.5)
    if n < 1 then n = 1 end
    if n > maxBtn then n = maxBtn end
    return n
end

function Azaath.GetSkin()
    local s = Azaath.db and Azaath.db.skin
    if s == "bdo"      then return "bdo" end
    if s == "blizzard" then return "blizzard" end
    if s == "elegancy" or s == ("elv" .. "ui") then return "elegancy" end
    return "modern"
end

-- Opções "Blizzard": a parte fica com o quadro/barra/placa padrão do jogo (vale após /reload)
--   skin "blizzard" ............ quadros do jogador e do alvo da Blizzard
--   actionbars.layout "blizzard" barras de ação da Blizzard (com o micromenu dela; o nosso some)
--   nameplates.style "native"    placas de nome padrão sem o módulo AzaathUI
function Azaath.IsBlizzSkin()
    return Azaath.db ~= nil and Azaath.db.skin == "blizzard"
end
function Azaath.IsBlizzBars()
    local ab = Azaath.db and Azaath.db.actionbars
    return ab ~= nil and ab.layout == "blizzard"
end
function Azaath.IsBlizzPlates()
    local np = Azaath.db and Azaath.db.nameplates
    return np ~= nil and (np.enabled == false or np.style == "native")
end
-- hideBlizzard[key] já descontando as opções "Blizzard" (alvo e placas)
function Azaath.HideBlizzOn(key)
    local hb = Azaath.db and Azaath.db.hideBlizzard
    if not (hb and hb[key]) then return false end
    if key == "targetFrame" and Azaath.IsBlizzSkin() then return false end
    -- "Ativar quadro do alvo" desligado: volta o quadro de alvo da Blizzard (em qualquer skin)
    if key == "targetFrame" and not Azaath.TargetFrameOn() then return false end
    if key == "petFrame" and not Azaath.PetFrameOn() then return false end
    return true
end

-- quadro de alvo do Azaath (UnitFrames ou o da skin Zerker): ligado no menu e fora da skin Blizzard
function Azaath.TargetFrameOn()
    local t = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.target
    return t ~= nil and t.enabled ~= false and not Azaath.IsBlizzSkin()
end

-- quadro de pet do Azaath (PetFrame): ligado no menu em todas as skins (incluindo Blizzard)
function Azaath.PetFrameOn()
    local p = Azaath.db and Azaath.db.unitframes and Azaath.db.unitframes.pet
    return p ~= nil and p.enabled ~= false
end

-- Skin BDO: HUD própria em BDOHUD.lua
function Azaath.IsBDO()
    return Azaath.GetSkin() == "bdo"
end

-- Skin Elegancy: visual pixel-clean escuro (1px hairline + barras lisas) em toda a UI
function Azaath.IsElegancy()
    return Azaath.GetSkin() == "elegancy"
end

-- Mapeia cada skin principal para o estilo visual padrão dos módulos individuais
-- quando o módulo está configurado em "auto" (seguir a skin).
Azaath.SKIN_TO_STYLE = {
    modern   = "azaath",
    elegancy = "elegancy",
    bdo      = "bdo",
    blizzard = "blizzard",
}

function Azaath.ResolveModuleStyle(dbTable, field, map)
    local v = type(dbTable) == "table" and dbTable[field or "style"] or nil
    if v and v ~= "auto" then return v end
    local tbl = map or Azaath.SKIN_TO_STYLE
    return tbl[Azaath.GetSkin()] or "azaath"
end

-- Chave do perfil de medidas: uma por skin ("modern", "bdo" ou "blizzard")
-- A skin só muda vida/recurso, XP e nível; a barra de ação é escolha à parte (actionbars.layout):
-- "split" = Opção 2, "az" = Opção 1. Cada combinação skin + barra tem as suas medidas
-- (a combinação "natural" usa só o nome da skin).
function Azaath.LayoutKey()
    local skin = Azaath.GetSkin()
    local ab = Azaath.db and Azaath.db.actionbars
    local layout = ab and ab.layout or "az"
    if layout == "azclassic" then layout = "az" end
    local natural = (skin == "blizzard") and "blizzard" or "az"
    if layout ~= natural then return skin .. "_" .. layout end
    return skin
end

-- Garante que barras e skin estejam sempre nos valores suportados ("modern", "elegancy", "bdo" ou "blizzard")
function Azaath.EnforceSkinBars()
    local db = Azaath.db
    local legacySkin = "elv" .. "ui"
    if db and (db.skin == "classic" or db.skin == "azoth_crystal" or db.skin == "azaath") then
        db.skin = "modern"
    elseif db and db.skin == legacySkin then
        db.skin = "elegancy"
    end
    if db and db.inventory and db.inventory.style == legacySkin then
        db.inventory.style = "elegancy"
    end
    if Azaath.private and Azaath.private.skin == legacySkin then
        Azaath.private.skin = "elegancy"
    end
    local ab = db and db.actionbars
    if type(ab) == "table" then
        -- "center"/"reforged" e "bdo" (Losyx) saíram do addon: voltam para o layout "az"
        if ab.layout == "center" or ab.layout == "reforged" or ab.layout == "bdo"
            or ab.layout == "azclassic" then
            ab.layout = "az"
        end
        if type(ab.bars) == "number" then
            ab.bars = math.max(1, math.min(4, ab.bars))
        end
    end
end

-- Medidas iniciais de uma combinação na primeira vez que é escolhida.
local LAYOUT_SEEDS = {
    bdo = {
        ["unitframes.pet"] = { offsetX = 122, offsetY = -100, scale = 1 },
    },
    bdo_az = {
        ["unitframes.pet"] = { offsetX = 122, offsetY = -100, scale = 1 },
    },
    bdo_split = {
        ["unitframes.pet"] = { offsetX = 122, offsetY = -100, scale = 1 },
    },
}

local function ResolvePath(root, path)
    local t = root
    for part in path:gmatch("[^%.]+") do
        if type(t) ~= "table" then return nil end
        t = t[part]
    end
    return type(t) == "table" and t or nil
end

local function CopyGeoValue(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = CopyGeoValue(x) end
    return out
end

-- Foto da geometria atual
local function CaptureGeometry()
    local snap = {}
    for _, path in ipairs(GEO_PATHS) do
        local t = ResolvePath(Azaath.db, path)
        if t then
            local s = {}
            for _, k in ipairs(GEO_KEYS) do
                if t[k] ~= nil then s[k] = CopyGeoValue(t[k]) end
            end
            snap[path] = s
        end
    end
    return snap
end

-- Aplica uma foto: chaves ausentes nela voltam ao padrão do addon
local function RestoreGeometry(snap)
    for _, path in ipairs(GEO_PATHS) do
        local t = ResolvePath(Azaath.db, path)
        local s = snap[path]
        if t and s then
            local d = ResolvePath(Azaath.defaults, path)
            for _, k in ipairs(GEO_KEYS) do
                local v = s[k]
                if v == nil and d then v = d[k] end
                t[k] = CopyGeoValue(v)
            end
        end
    end
end

local function Profiles()
    local lp = Azaath.db.layoutProfiles
    if type(lp) ~= "table" then
        lp = {}
        Azaath.db.layoutProfiles = lp
    end
    return lp
end

local function CurrentLayout()
    return Azaath.LayoutKey()
end

-- 10/11/2026: Modern/Classic viraram skins e Custom virou opção só das
-- barras. Converte a escolha antiga e os perfis já salvos (uma vez).
function Azaath.MigrateSkins()
    local db = Azaath.db
    local ab = db.actionbars
    -- 20/11/2026: o nome Azoth virou Azaath; as medidas antigas não são mais usadas
    local OLD = "az" .. "oth"
    if db.skin == OLD then db.skin = "modern" end
    if db[OLD] ~= nil then db[OLD] = nil end
    if db[OLD .. "V1"] then db[OLD .. "V1"] = nil end
    if db.skin == "azaath" then db.skin = "modern" end
    local lp0 = db.layoutProfiles
    if type(lp0) == "table" then
        if lp0.active == OLD then lp0.active = "modern" end
        if lp0[OLD] ~= nil then lp0[OLD] = nil end
    end
    if not db.skinV1 then
        if type(ab) == "table" and (ab.layout == "azclassic" or ab.layout == "center") then
            ab.layout = "az"
        end
        if db.skin ~= "bdo" and db.skin ~= "blizzard" then db.skin = "modern" end
        local lp = db.layoutProfiles
        if type(lp) == "table" then
            if type(lp.az) == "table" and lp.modern == nil then lp.modern = lp.az end
            lp.az, lp.azclassic, lp.center, lp.classic, lp.classic_custom, lp.modern_custom = nil, nil, nil, nil, nil, nil
            if lp.active and lp.active ~= "bdo" and lp.active ~= "blizzard" then lp.active = "modern" end
        end
        db.skinV1 = true
    end
    if db.skin == "classic" or db.skin == "azoth_crystal" then db.skin = "modern" end
    -- 26/11/2026: skins Azaath Reforged e barras Losyx (bdo) removidas do addon.
    -- Quem as usava volta para a skin Modern e para as barras "az".
    if not db.barEditV2 then
        db.barEditV2 = true
        if db.skin == "azaath" then db.skin = "modern" end
        if db.azaath ~= nil then db.azaath = nil end
        if type(ab) == "table" and (ab.layout == "reforged" or ab.layout == "bdo") then
            ab.layout = "az"
        end
        -- o deslocamento horizontal global era ignorado; o padrão antigo (-28) viraria um salto
        if type(ab) == "table" and ab.offsetX == -28 then ab.offsetX = 0 end
        local lp = db.layoutProfiles
        if type(lp) == "table" then
            for k in pairs(lp) do
                if k ~= "active" and (k == "azaath" or k == "azaath_az" or k == "bdo_reforged"
                    or k == "modern_reforged" or k == "bdo_bdo" or k == "modern_bdo"
                    or k == "blizzard_reforged" or k == "blizzard_bdo") then
                    lp[k] = nil
                end
            end
            if lp.active == "azaath" or lp.active == "azaath_az" or lp.active == "bdo_reforged" then
                lp.active = "modern"
            end
        end
    end
end

-- 05/12/2026: o sistema de contextos (Movers) gravava a posição dos buffs e
-- debuffs do jogador e reaplicava ao entrar/sair de grupo. A barra ia parar
-- atrás das barras de ação e ficava presa ali (customPos). Limpa as posições
-- salvas e devolve a barra à âncora do layout, uma vez por perfil.
local AURA_DERIVED = { "playerBuffs", "playerDebuffs" }

function Azaath.RepairAuraPins()
    local db = Azaath.db
    if not db or db.aurasContextFix then return end
    local touched = Azaath.Movers and Azaath.Movers.PurgeDerived and Azaath.Movers.PurgeDerived()
    local function Reset(cfg, key)
        local d = Azaath.defaults and Azaath.defaults.auras and Azaath.defaults.auras[key]
        cfg.customPos = false
        if d then
            cfg.offsetX = d.offsetX or cfg.offsetX
            cfg.offsetY = d.offsetY or cfg.offsetY
        end
    end
    for _, key in ipairs(AURA_DERIVED) do
        local cfg = db.auras and db.auras[key]
        -- só desprende quando a posição veio do contexto (senão é escolha do jogador)
        if cfg and cfg.customPos and touched and touched[key] then Reset(cfg, key) end
    end
    -- fotos de layout (troca de skin/disposição) também não podem trazer a barra presa
    local lp = db.layoutProfiles
    if type(lp) == "table" then
        for _, prof in pairs(lp) do
            if type(prof) == "table" then
                for _, key in ipairs(AURA_DERIVED) do
                    local s = prof["auras." .. key]
                    if type(s) == "table" and s.customPos then Reset(s, key) end
                end
            end
        end
    end
    db.aurasContextFix = true
end

-- 27/11/2026: a primeira versão da edição em módulos da barra Blizzard deixava
-- o tamanho acoplado contaminado ao redimensionar a barra 1 separada
-- (blizzBtnSize/blizzWidth enormes). Corrige uma vez os perfis já salvos.
function Azaath.RepairBlizzModuleSizes()
    local db = Azaath.db
    if not db or db.blizzModuleSizeFix then return end
    db.blizzModuleSizeFix = true
    local ab = db.actionbars
    if type(ab) ~= "table" then return end
    local function ResetGlobals(t)
        if type(t) ~= "table" then return end
        t.blizzWidth, t.blizzBtnSize, t.blizzCols = 0, 0, 0
        t.scale = 1
        t.blizzAttachedSize = nil
    end
    local function ResetModules(t)
        if type(t) ~= "table" then return end
        for id = 2, 4 do
            local b = t["bar" .. id]
            if type(b) == "table" then
                b.buttonSize, b.cols, b.scale, b.scaleCustom = 0, 0, 1, false
            end
        end
        for _, key in ipairs({ "blizzMicro", "blizzBags" }) do
            local c = t[key]
            if type(c) == "table" then c.scale, c.scaleCustom = 1, false end
        end
    end
    ResetGlobals(ab)
    ResetModules(ab)
    local lp = db.layoutProfiles
    if type(lp) == "table" then
        for key, prof in pairs(lp) do
            if type(prof) == "table" and tostring(key):find("blizzard", 1, true) then
                ResetGlobals(prof["actionbars"])
                ResetModules({
                    bar2 = prof["actionbars.bar2"],
                    bar3 = prof["actionbars.bar3"],
                    bar4 = prof["actionbars.bar4"],
                    blizzMicro = prof["actionbars.blizzMicro"],
                    blizzBags = prof["actionbars.blizzBags"],
                })
            end
        end
    end
    if Azaath.SaveLayoutProfile then Azaath.SaveLayoutProfile() end
end

function Azaath.InitLayoutProfiles()
    local lp = Profiles()
    local cur = CurrentLayout()
    if not lp.active then
        -- primeira vez: a combinação atual guarda a geometria de hoje; as
        -- outras ganham a sua na primeira troca (ou a semente delas)
        lp[cur] = lp[cur] or CaptureGeometry()
        lp.active = cur
    elseif lp.active ~= cur then
        -- disposição trocada fora do menu (migração): carrega a dela
        if type(lp[cur]) == "table" then RestoreGeometry(lp[cur]) end
        lp.active = cur
    end
end

-- Chamado depois de actionbars.layout mudar para "new": salva a disposição
-- anterior e carrega a nova. Devolve true se a nova já tinha perfil próprio.
function Azaath.SwitchLayoutProfile(new)
    local lp = Profiles()
    local old = lp.active
    if old == new then return true end
    if old then lp[old] = CaptureGeometry() end
    lp.active = new
    if type(lp[new]) == "table" then
        RestoreGeometry(lp[new])
        return true
    end
    -- Combinação nova: começa das medidas de fábrica (+ semente dela), nunca das da skin
    -- anterior — senão buffs/barras de uma skin "vazavam" para a outra.
    local seed = LAYOUT_SEEDS[new]
    local snap = {}
    if seed then
        for path, vals in pairs(seed) do snap[path] = CopyGeoValue(vals) end
    end
    for _, path in ipairs(GEO_PATHS) do snap[path] = snap[path] or {} end
    RestoreGeometry(snap)
    lp[new] = CaptureGeometry()
    return seed ~= nil
end

-- Grava a geometria atual no perfil da combinação ativa (logout e saída do Modo de Edição),
-- para o preset da skin nunca depender só do momento da troca.
function Azaath.SaveLayoutProfile()
    if not Azaath.db then return end
    local lp = Profiles()
    local cur = lp.active or CurrentLayout()
    if cur ~= CurrentLayout() then return end -- troca em andamento: SwitchLayoutProfile cuida
    lp[cur] = CaptureGeometry()
    lp.active = cur
end

Azaath.SafeRegister(events, "ADDON_LOADED")
Azaath.SafeRegister(events, "PLAYER_LOGIN")
Azaath.SafeRegister(events, "PLAYER_LOGOUT")
Azaath.SafeRegister(events, "UI_SCALE_CHANGED")
Azaath.SafeRegister(events, "DISPLAY_SIZE_CHANGED")
events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        self:UnregisterEvent("ADDON_LOADED")

        -- Configurações por personagem (AzaathUICharDB). O AzaathUIDB da conta vira só o
        -- modelo: um personagem sem banco próprio começa com uma cópia dele (o último
        -- personagem jogado, pois no fim da carga os dois apontam para a mesma tabela).
        if type(AzaathUICharDB) ~= "table" then
            AzaathUICharDB = type(AzaathUIDB) == "table" and Azaath.CopyDeep(AzaathUIDB) or nil
        end
        AzaathUIDB = AzaathUICharDB

        -- Layout padrão mudou de forma incompatível: redefine bancos antigos uma vez
        if type(AzaathUIDB) == "table" and (AzaathUIDB.dbVersion or 1) < Azaath.DB_VERSION then
            AzaathUIDB = nil
            Azaath.dbWasReset = true
        end
        Azaath.freshDB = type(AzaathUIDB) ~= "table" -- instalação nova (Setup.lua abre o assistente)
        AzaathUIDB = MergeDefaults(Azaath.defaults, AzaathUIDB)
        AzaathUIDB.dbVersion = Azaath.DB_VERSION
        if AzaathUIDB.actionbars and AzaathUIDB.actionbars.layout == "cards" then
            AzaathUIDB.actionbars.layout = "az"
        end
        if AzaathUIDB.actionbars then
            AzaathUIDB.actionbars.layoutBeforeCards = nil
            if not AzaathUIDB.actionbars.bastionV2Fixed then
                AzaathUIDB.actionbars.bars = 3
                AzaathUIDB.actionbars.offsetX = 0
                AzaathUIDB.actionbars.bar1 = { scale = 1, offsetX = 0, offsetY = 0, cols = 12, buttonSize = 42, customPos = false }
                AzaathUIDB.actionbars.bar2 = { scale = 1, offsetX = 0, offsetY = 0, cols = 2, buttonSize = 38, customPos = false }
                AzaathUIDB.actionbars.bar3 = { scale = 1, offsetX = 0, offsetY = 0, cols = 2, buttonSize = 38, customPos = false }
                if AzaathUIDB.unitframes and AzaathUIDB.unitframes.player then
                    AzaathUIDB.unitframes.player.width = 440
                    AzaathUIDB.unitframes.player.scale = 1
                    AzaathUIDB.unitframes.player.offsetX = 0
                    AzaathUIDB.unitframes.player.customPos = false
                end
                AzaathUIDB.actionbars.bastionV2Fixed = true
            end
            -- HUD Azaath (09/11/2026): passa uma vez para o layout "az" com
            -- as medidas da captura de referência. Depois disso a escolha do
            -- jogador no menu de opções é respeitada.
            if not AzaathUIDB.actionbars.hudV1 then
                local ab = AzaathUIDB.actionbars
                ab.layout = "az"
                ab.buttonSize, ab.smallSize, ab.spacing, ab.offsetY = 46, 36, 6, 34
                for _, k in ipairs({ "bar1", "bar2", "bar3" }) do
                    ab[k] = { scale = 1, offsetX = 0, offsetY = 0, cols = 0, buttonSize = 0, customPos = false }
                end
                local pl = AzaathUIDB.unitframes and AzaathUIDB.unitframes.player
                if pl then
                    pl.width, pl.healthHeight, pl.powerHeight = 340, 20, 16
                    pl.scale, pl.offsetX, pl.offsetY, pl.customPos = 1, 0, 84, false
                    pl.fadeOutOfCombat = false
                end
                local au = AzaathUIDB.auras
                if au and au.playerBuffs then
                    au.playerBuffs.size, au.playerBuffs.perRow, au.playerBuffs.spacing = 30, 10, 4
                    au.playerBuffs.offsetX, au.playerBuffs.offsetY, au.playerBuffs.customPos = 0, 0, false
                end
                if au and au.playerDebuffs then
                    au.playerDebuffs.size, au.playerDebuffs.perRow, au.playerDebuffs.spacing = 28, 10, 4
                    au.playerDebuffs.offsetX, au.playerDebuffs.offsetY, au.playerDebuffs.customPos = 0, 0, false
                end
                ab.hudV1 = true
            end
            -- HUD v2 (09/11/2026): losango de nível + XP sob o quadro; sobe o quadro
            if not AzaathUIDB.actionbars.hudV2 then
                local pl = AzaathUIDB.unitframes and AzaathUIDB.unitframes.player
                if pl and not pl.customPos then pl.offsetY = 100 end
                AzaathUIDB.actionbars.hudV2 = true
            end
            -- HUD v3 (09/11/2026): barras mais finas, como a captura de referência
            if not AzaathUIDB.actionbars.hudV3 then
                local pl = AzaathUIDB.unitframes and AzaathUIDB.unitframes.player
                if pl then pl.healthHeight, pl.powerHeight = 16, 10 end
                AzaathUIDB.actionbars.hudV3 = true
            end
            -- HUD v4 (09/11/2026): medidas da especificação (320 x 20 / 7 / 4) e buffs menores
            if not AzaathUIDB.actionbars.hudV4 then
                local pl = AzaathUIDB.unitframes and AzaathUIDB.unitframes.player
                if pl then pl.width, pl.healthHeight, pl.powerHeight = 320, 20, 7 end
                local pb = AzaathUIDB.auras and AzaathUIDB.auras.playerBuffs
                if pb then pb.size, pb.spacing = 24, 6 end
                AzaathUIDB.actionbars.hudV4 = true
            end
        end
        -- restos de diagnósticos antigos
        AzaathUIDB.apiDump, AzaathUIDB.apiDump2 = nil, nil
        AzaathUIDB.errorLog = pendingErrors -- log de erros recomeça a cada sessão
        -- restos de diagnósticos das placas de nome (07/11/2026)
        AzaathUIDB.npStats, AzaathUIDB.auraDiag, AzaathUIDB.apiProbe = nil, nil, nil
        AzaathUIDB.auraFrameProbe, AzaathUIDB.diagTarget = nil, nil
        if not AzaathUIDB.aurasCustomPosFix then
            AzaathUIDB.aurasCustomPosFix = true
            if type(AzaathUIDB.movers) == "table" then
                for _, tbl in pairs(AzaathUIDB.movers) do
                    if type(tbl) == "table" then
                        tbl.playerBuffs = nil
                        tbl.playerDebuffs = nil
                    end
                end
            end
            local au = AzaathUIDB.auras
            if au and au.playerBuffs and au.playerBuffs.customPos then
                au.playerBuffs.customPos = false
                au.playerBuffs.offsetX = -12
                au.playerBuffs.offsetY = -52
            end
            if au and au.playerDebuffs and au.playerDebuffs.customPos then
                au.playerDebuffs.customPos = false
                au.playerDebuffs.offsetX = 0
                au.playerDebuffs.offsetY = 18
            end
        end
        -- disposição "Asas do Bastião" (Opção B) removida do menu: volta ao HUD Azaath
        if type(AzaathUIDB.actionbars) == "table" and AzaathUIDB.actionbars.layout == "bastion" then
            AzaathUIDB.actionbars.layout = "az"
        end
        -- Chat: aba Geral como padrão na primeira inicialização
        if AzaathUIDB.chat and not AzaathUIDB.chat.activeTab then
            AzaathUIDB.chat.activeTab = "geral"
        end
        Azaath.db = AzaathUIDB
        AzaathUICharDB = AzaathUIDB -- (MergeDefaults pode ter criado a tabela)
        Azaath:ApplyAccent()
        -- Censo de erros: guarda o relatório da sessão anterior e recomeça o desta.
        if type(AzaathUIDB.errors) == "table" and AzaathUIDB.errors ~= errStats then
            AzaathUIDB.errorsLast = AzaathUIDB.errors
        end
        errStats.started = date and date("%d/%m/%Y %H:%M") or ""
        AzaathUIDB.errors = errStats
        Azaath.MigrateSkins()
        Azaath.EnforceSkinBars()
        Azaath.InitLayoutProfiles()
        Azaath.RepairBlizzModuleSizes()
        -- Quadro do pet: ajusta a posição inicial conforme a skin já ativa
        if not AzaathUIDB.petFrameV1 then
            AzaathUIDB.petFrameV1 = true
            local pt = AzaathUIDB.unitframes and AzaathUIDB.unitframes.pet
            if pt and Azaath.IsBDO() then
                pt.offsetX, pt.offsetY = 122, -100
            end
        end
        if not AzaathUIDB.blizzPetFrameV1 then
            AzaathUIDB.blizzPetFrameV1 = true
            if Azaath.IsBlizzSkin() and Azaath.PetFrameOn() and AzaathUIDB.hideBlizzard then
                AzaathUIDB.hideBlizzard.petFrame = true
            end
        end
        if not AzaathUIDB.ammoFrameV1 then
            AzaathUIDB.ammoFrameV1 = true
        end
        -- 01/12/2026: habilita uso de itens em combate pela mochila por padrão.
        if not AzaathUIDB.inventoryCombatUseV1 then
            AzaathUIDB.inventoryCombatUseV1 = true
            if AzaathUIDB.inventory then
                AzaathUIDB.inventory.combatUse = true
            end
        end
        -- 01/12/2026: quadro de grupo clean (nível no losango, vida por classe,
        -- recurso embaixo e debuffs acima da vida). Ajusta quem ficou no desenho
        -- antigo (barra fina de 5 px e 150 px de largura).
        if not AzaathUIDB.partyV2 then
            AzaathUIDB.partyV2 = true
            local pt = AzaathUIDB.party
            if pt then
                pt.width      = 190
                pt.barHeight  = 9
                pt.spacing    = 40
                pt.classColor = true
                pt.offsetX    = 16
                pt.offsetY    = -140
            end
        end
        -- 19/11/2026: Micro Menu estilo Black Desert no canto inferior direito
        if not AzaathUIDB.bdoMicroV1 then
            AzaathUIDB.bdoMicroV1 = true
            local m = AzaathUIDB.micromenu
            if m then
                m.anchor     = "BOTTOMRIGHT"
                m.offsetX    = -16
                m.offsetY    = 14
                m.buttonSize = 26
                m.spacing    = 5
                m.idleAlpha  = 0.80
                m.collapsed  = false
            end
        end

        if Azaath.InitProfiles then
            Azaath.InitProfiles()
            -- 05/12/2026: contextos prendiam a barra de buffs atrás das barras de ação
            if Azaath.RepairAuraPins then pcall(Azaath.RepairAuraPins) end
            if Azaath.db and Azaath.db.aurawatch and not Azaath.db.aurawatchMissingV1 then
                Azaath.db.aurawatchMissingV1 = true
                Azaath.db.aurawatch.showMissing = true
            end
            Azaath:ApplyAccent()
            if Azaath.ApplyTheme then Azaath:ApplyTheme("all") end
        end

        for _, mod in Azaath:IterateModules() do
            SafeCall(mod, "OnInitialize")
        end

        -- 04/12/2026: a skin virou o "tema completo" (barras, quadros, grupo,
        -- castbar, mochila, menu, minimapa, mapa, rastreador e placas). Normaliza
        -- UMA vez o perfil atual para a skin escolhida; depois disso, ajustes
        -- manuais do jogador em cada módulo continuam valendo.
        if Azaath.ApplySkinLook and Azaath.db and not Azaath.db.themeLookV1 then
            Azaath.db.themeLookV1 = true
            local okLook, errLook = pcall(Azaath.ApplySkinLook)
            if not okLook and Azaath.LogError then
                Azaath.LogError("AzaathUI skin look: " .. tostring(errLook))
            end
            -- A skin/layout pode ter mudado: alinha o perfil de medidas ativo.
            if Azaath.InitLayoutProfiles then pcall(Azaath.InitLayoutProfiles) end
        end

    elseif event == "PLAYER_LOGOUT" then
        pcall(Azaath.SaveLayoutProfile)
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")

        if not Azaath.db.enabled then root:Hide() end
        -- Antes dos módulos: o root ainda não tem filhos protegidos, então
        -- pode ser escalado mesmo após um /reload em combate.
        root:SetScale(Azaath.db.scale or 1)

        for _, mod in Azaath:IterateModules() do
            SafeCall(mod, "OnEnable")
        end

        Azaath:Print(Azaath.L("v%s carregado. Digite |cffe3c78b/azaath|r para ver os comandos.", "v%s loaded. Type |cffe3c78b/azaath|r to view commands."), Azaath.version)
        if Azaath.dbWasReset then
            Azaath:Print(Azaath.L("o layout padrão mudou nesta versão: suas configurações foram redefinidas.", "the default layout changed in this version: your settings have been reset."))
        end
        ScheduleScaleRefresh()

    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        Azaath:RefreshScaleLayout()
        ScheduleScaleRefresh()

    elseif event == "PLAYER_REGEN_ENABLED" then
        FlushCombatQueue()
    end
end)

--------------------------------------------------------------------------------
-- Comandos de barra
--------------------------------------------------------------------------------
-- Aliases aceitos em "/azaath blizz <parte>"
local BLIZZ_KEYS = {
    actionbars = "actionBars", bars = "actionBars",
    player = "playerFrame",
    target = "targetFrame",
    pet = "petFrame",
    minimap = "minimap", map = "minimap",
    buffs = "buffs",
}

local commands = {}
Azaath.commands = commands -- módulos acrescentam subcomandos (ex.: AzaathHUD)

commands.reload = function()
    ReloadUI()
end
commands.rl = commands.reload

commands.toggle = function()
    Azaath:SetUIShown(not Azaath.db.enabled)
    Azaath:Print(Azaath.L("interface %s.", "interface %s."), Azaath.db.enabled and Azaath.L("|cff80ff80visível|r", "|cff80ff80shown|r") or Azaath.L("|cffff8080oculta|r", "|cffff8080hidden|r"))
end

commands.compass = function()
    local compass = Azaath:GetModule("Compass")
    if compass then
        compass:SetEnabled(not Azaath.db.compass.enabled)
        Azaath:Print(Azaath.L("bússola %s.", "compass %s."), Azaath.db.compass.enabled and Azaath.L("ativada", "enabled") or Azaath.L("desativada", "disabled"))
    end
end

commands.config = function()
    local config = Azaath:GetModule("Config")
    if config then config:Toggle() end
end
commands.options = commands.config

commands.edit = function()
    local config = Azaath:GetModule("Config")
    if config and config.ToggleEditMode then
        config:ToggleEditMode()
    end
end
commands.layout = commands.edit
commands.move = commands.edit

commands.char = function()
    local sheet = Azaath:GetModule("Sheet")
    if sheet and sheet.Toggle and Azaath.db.sheet.enabled then sheet:Toggle() end
end

commands.bag = function()
    local inv = Azaath:GetModule("Inventory")
    if inv and inv.Toggle then inv:Toggle() end
end

commands.map = function()
    local wm = Azaath:GetModule("WorldMap")
    if wm and wm.Toggle and Azaath.db.worldmap.enabled then wm:Toggle()
    elseif _G.ToggleWorldMap then _G.ToggleWorldMap() end
end

commands.cast = function(arg)
    local castbar = Azaath:GetModule("CastBar")
    if castbar and castbar.Test then
        castbar:Test(arg) -- /azaath cast luz|fogo|gelo|arcano|sombra|vil|natureza|fisico
    end
    local np = Azaath:GetModule("Nameplates")
    if np and np.Test then
        np:Test()
    end
end

commands.plates = function()
    local np = Azaath:GetModule("Nameplates")
    if np and np.OpenDesigner then
        np:OpenDesigner()
    end
end
commands.nameplates = commands.plates
commands.placas = commands.plates

commands.damage = function()
    local ct = Azaath:GetModule("CombatText")
    if ct and ct.Test then
        ct:Test()
    else
        Azaath:Print(Azaath.L("Módulo de dano flutuante (CombatText) não encontrado. Reinicie o cliente do World of Warcraft para indexar os novos arquivos.", "Floating combat text module (CombatText) not found. Restart your World of Warcraft client to index new files."))
    end
end
commands.test = commands.damage
commands.ct = commands.damage

commands.loot = function()
    local loot = Azaath:GetModule("Loot")
    if loot and loot.TestFeed then loot:TestFeed() end
end
commands.loottest = commands.loot

commands.rolls = function()
    local r = Azaath:GetModule("LootRolls")
    if r and r.Preview then r:Preview() end
end

commands.beam = function()
    local beam = Azaath:GetModule("LootBeam")
    if beam and beam.ToggleTest then beam:ToggleTest() end
end
commands.lootbeam = commands.beam

commands.beamdiag = function()
    local beam = Azaath:GetModule("LootBeam")
    if beam and beam.Diag then beam:Diag() end
end

commands.aurawatch = function()
    local aw = Azaath:GetModule("AuraWatch")
    if aw and aw.Diag then aw:Diag() end
end
commands.aw = commands.aurawatch

commands.saques = function()
    if Azaath.LootCel and Azaath.LootCel.ToggleJournal then
        Azaath.LootCel.ToggleJournal()
    end
end
commands.journal = commands.saques

commands.celebrate = function(arg)
    local lc = Azaath:GetModule("LootCelebration")
    if lc and lc.Test then lc:Test(arg) end
end
commands.celebrar = commands.celebrate

commands.olho = function(arg)
    local olho = Azaath:GetModule("OlhoAzaath")
    if not olho then return end
    if arg and arg ~= "" then
        if olho.SlashCommand then olho:SlashCommand(arg) end
    else
        if olho.OpenMenu then olho:OpenMenu() end
    end
end

-- Ocultar frames da Blizzard é irreversível sem /reload (os eventos são desregistrados),
-- então este comando alterna a opção e recarrega a UI.
commands.blizz = function(arg)
    local hb = Azaath.db.hideBlizzard
    if arg and arg ~= "" then
        local key = BLIZZ_KEYS[arg]
        if not key then
            Azaath:Print(Azaath.L("parte desconhecida '%s'. Use: actionbars, player, target, pet, minimap, buffs.", "unknown part '%s'. Use: actionbars, player, target, pet, minimap, buffs."), arg)
            return
        end
        hb[key] = not hb[key]
    else
        local anyHidden = false
        for _, v in pairs(hb) do
            if v then anyHidden = true break end
        end
        for k in pairs(hb) do hb[k] = not anyHidden end
    end
    ReloadUI()
end

-- /azaath cd [nome]: diagnóstico das recargas das barras de ação (ActionBars.lua)
commands.cd = function(arg)
    if Azaath.DebugCooldowns then
        Azaath.DebugCooldowns(arg or "")
    else
        Azaath:Print(Azaath.L("barras de ação do AzaathUI desligadas.", "AzaathUI action bars are disabled."))
    end
end

-- /azaath perf: quanto de memória Lua e de CPU o AzaathUI usa agora (e os addons que mais pesam).
-- Imprime no chat e grava em AzaathUIDB.perf (vai para o SavedVariables no /reload).
commands.perf = function()
    local A = C_AddOns or {}
    local num = A.GetNumAddOns or GetNumAddOns
    local info = A.GetAddOnInfo or GetAddOnInfo
    local out = { at = date and date("%H:%M:%S") or "", fps = GetFramerate and math.floor(GetFramerate() + 0.5) or nil }
    local c = "|cffe3c78b"

    -- memória Lua de cada addon (texturas ficam na placa de vídeo e não entram aqui)
    local mem, total = {}, 0
    if UpdateAddOnMemoryUsage and GetAddOnMemoryUsage and num and info and pcall(UpdateAddOnMemoryUsage) then
        for i = 1, num() do
            local kb = GetAddOnMemoryUsage(i) or 0
            if kb > 0 then
                local name = info(i)
                mem[#mem + 1] = { name = name, mb = kb / 1024 }
                total = total + kb / 1024
                if name == "AzaathUI" then out.memMB = kb / 1024 end
            end
        end
        table.sort(mem, function(a, b) return a.mb > b.mb end)
    end
    out.memTotalMB = total

    -- CPU: tempo por quadro (ms), pelo perfilador de addons do cliente
    local P = C_AddOnProfiler
    local M = Enum and Enum.AddOnProfilerMetric
    local function metric(addon, key)
        if not (P and M and M[key] ~= nil) then return nil end
        local fn = addon and P.GetAddOnMetric or P.GetOverallMetric
        if not fn then return nil end
        local ok, v
        if addon then ok, v = pcall(fn, addon, M[key]) else ok, v = pcall(fn, M[key]) end
        return ok and type(v) == "number" and v or nil
    end
    out.cpuRecent  = metric("AzaathUI", "RecentAverageTime")
    out.cpuSession = metric("AzaathUI", "SessionAverageTime")
    out.cpuPeak    = metric("AzaathUI", "PeakTime")
    out.cpuAllRecent = metric(nil, "RecentAverageTime")
    out.cpuAllSession = metric(nil, "SessionAverageTime")
    local cpu = {}
    if P and M and num and info then
        for i = 1, num() do
            local name = info(i)
            local v = (A.IsAddOnLoaded or IsAddOnLoaded) and (A.IsAddOnLoaded or IsAddOnLoaded)(name) and metric(name, "SessionAverageTime")
            if v and v > 0 then cpu[#cpu + 1] = { name = name, ms = v } end
        end
        table.sort(cpu, function(a, b) return a.ms > b.ms end)
    end

    Azaath:Print(Azaath.L("desempenho (%s, %s FPS):", "performance (%s, %s FPS):"), out.at, tostring(out.fps or "?"))
    if out.memMB then
        DEFAULT_CHAT_FRAME:AddMessage((Azaath.L("%sMemória Lua|r: %.1f MB (todos os addons: %.1f MB)", "%sLua Memory|r: %.1f MB (all addons: %.1f MB)")):format(c, out.memMB, total))
    end
    if out.cpuSession then
        local frameMs = out.fps and out.fps > 0 and 1000 / out.fps or nil
        DEFAULT_CHAT_FRAME:AddMessage((Azaath.L("%sCPU|r: %.2f ms/quadro agora, %.2f na sessão, pico %.1f ms%s", "%sCPU|r: %.2f ms/frame now, %.2f session, peak %.1f ms%s")):format(c,
            out.cpuRecent or 0, out.cpuSession, out.cpuPeak or 0,
            frameMs and (Azaath.L(" (%.1f%% do quadro)", " (%.1f%% of frame)")):format((out.cpuRecent or out.cpuSession) / frameMs * 100) or ""))
        if out.cpuAllSession then
            DEFAULT_CHAT_FRAME:AddMessage((Azaath.L("%sCPU de todos os addons|r: %.2f ms/quadro agora, %.2f na sessão", "%sAll addons CPU|r: %.2f ms/frame now, %.2f session")):format(c,
                out.cpuAllRecent or 0, out.cpuAllSession))
        end
    else
        DEFAULT_CHAT_FRAME:AddMessage(c .. Azaath.L("CPU|r: o cliente não expõe o perfilador de addons.", "CPU|r: client does not expose the addon profiler."))
    end
    out.memTop, out.cpuTop = {}, {}
    for i = 1, math.min(6, #mem) do
        out.memTop[i] = ("%s %.1f MB"):format(mem[i].name, mem[i].mb)
    end
    for i = 1, math.min(6, #cpu) do
        out.cpuTop[i] = ("%s %.3f ms"):format(cpu[i].name, cpu[i].ms)
    end
    if #out.memTop > 0 then DEFAULT_CHAT_FRAME:AddMessage(c .. Azaath.L("Mais memória|r: ", "Top memory|r: ") .. table.concat(out.memTop, ", ")) end
    if #out.cpuTop > 0 then DEFAULT_CHAT_FRAME:AddMessage(c .. Azaath.L("Mais CPU (média da sessão)|r: ", "Top CPU (session avg)|r: ") .. table.concat(out.cpuTop, ", ")) end

    if AzaathUIDB then
        AzaathUIDB.perf = AzaathUIDB.perf or {}
        table.insert(AzaathUIDB.perf, 1, out)
        while #AzaathUIDB.perf > 5 do table.remove(AzaathUIDB.perf) end
    end
end

commands.reset = function()
    Azaath.ResetDB()
    ReloadUI()
end

commands.erros = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "ligar" then
        local ok = _G.SetCVar and pcall(_G.SetCVar, "scriptErrors", "1")
        Azaath:Print(ok and Azaath.L("exibição de erros de Lua ativada (o jogo volta ao normal ao sair).", "Lua error display enabled (resets on exit).")
            or Azaath.L("não consegui ativar; use /console scriptErrors 1.", "could not enable; use /console scriptErrors 1."))
        return
    end
    if arg == "off" or arg == "desligar" then
        if _G.SetCVar then pcall(_G.SetCVar, "scriptErrors", "0") end
        Azaath:Print(Azaath.L("exibição de erros de Lua desativada.", "Lua error display disabled."))
        return
    end
    if arg == "limpar" or arg == "clear" then
        wipe(errStats.list)
        errByKey = {}
        errStats.total, errStats.warned = 0, 0
        if type(Azaath.db) == "table" then Azaath.db.errorLog = {} end
        Azaath:Print(Azaath.L("censo de erros zerado.", "error log cleared."))
        return
    end
    if arg == "copiar" or arg == "copy" then
        local text = ErrReport(true):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        ErrCopyBox(text)
        Azaath:Print(Azaath.L("relatório aberto: o texto já vem selecionado, Ctrl+C copia.", "report opened: text is selected, press Ctrl+C to copy."))
        return
    end
    local text = ErrReport(arg == "tudo" or arg == "detalhe" or arg == "all" or arg == "detail")
    for line in text:gmatch("[^\n]+") do Azaath:Print((line:gsub("|", "||"))) end
    Azaath:Print(Azaath.L("para copiar tudo: |cffe3c78b/azaath erros copiar|r. O relatório fica salvo em AzaathUIDB.errors.", "to copy all: |cffe3c78b/azaath errors copy|r. Report is saved in AzaathUIDB.errors."))
end
commands.errors = commands.erros

commands.help = function()
    local L = Azaath.L
    Azaath:Print(L("comandos:", "commands:"))
    local c = "|cffe3c78b"
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath|r " .. L("ou", "or") .. " |cffe3c78b/azaath config|r - " .. L("abre o painel de configuração", "opens the configuration panel"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath tutorial|r - " .. L("tutorial ilustrado: passeio por todas as abas, barras, placas, quadros e mochila", "illustrated tutorial: tour of all tabs, bars, nameplates, frames and bag"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath setup|r - " .. L("assistente de configuração (módulos Addon/Blizzard, skin, barras, escala)", "setup assistant (Addon/Blizzard modules, skin, bars, scale)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath edit|r " .. L("ou", "or") .. " |cffe3c78b/azaath layout|r - " .. L("modo de edição (mover e redimensionar todos os elementos)", "edit mode (move and resize all elements)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath reload|r - " .. L("recarrega a interface", "reloads the interface"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath toggle|r - " .. L("mostra/esconde a interface AzaathUI", "shows/hides the AzaathUI interface"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath compass|r - " .. L("liga/desliga a bússola", "toggles the compass"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath damage|r - " .. L("dispara teste de dano Azaath (normal e crítico)", "triggers Azaath damage test (normal and critical)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. L("/azaath cast [luz|fogo|gelo|arcano|sombra|vil|natureza]|r - conjuração de teste (posição e efeitos)", "/azaath cast [holy|fire|frost|arcane|shadow|fel|nature]|r - test cast (position and effects)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath loot|r - " .. L("mostra notificações de saque de teste (posicionamento)", "shows test loot notifications (positioning)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. L("/azaath celebrate [tipo]|r - testa os cards de celebração (epic, legendary, bloated, jackpot, rarekill, skill)", "/azaath celebrate [type]|r - tests celebration cards (epic, legendary, bloated, jackpot, rarekill, skill)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath saques|r (" .. L("ou", "or") .. " |cffe3c78b/saques|r) - " .. L("abre as Crônicas de Saque, Pesca e Rolagens", "opens Loot, Fishing & Rolls Chronicles"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath olho [" .. L("comando", "command") .. "]|r - " .. L("abre o Estúdio do Olho de Azaath ou executa subcomando (/olho help)", "opens Eye of Azaath Studio or runs subcommand (/olho help)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath char|r - " .. L("abre a ficha do personagem (tecla C)", "opens the character sheet (C key)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath bag|r - " .. L("abre a mochila com o equipamento (tecla B)", "opens the bag with equipment (B key)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath map|r - " .. L("abre o mapa-múndi Azaath (tecla M)", "opens the Azaath world map (M key)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath blizz [actionbars|player|target|pet|minimap|buffs]|r - " .. L("restaura/oculta frames da Blizzard (recarrega)", "restores/hides Blizzard frames (reloads)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath perf|r - " .. L("mostra a memória e a CPU que o AzaathUI usa", "shows AzaathUI memory and CPU usage"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. L("/azaath erros|r [tudo|copiar|on|off|limpar] - erros de Lua da sessão, por addon (/azaath erros copiar copia o texto)", "/azaath errors|r [all|copy|on|off|clear] - session Lua errors by addon (/azaath errors copy copies the text)"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath cd [" .. L("nome", "name") .. "]|r - " .. L("diagnóstico da recarga dos botões das barras", "action bar cooldown diagnostics"))
    DEFAULT_CHAT_FRAME:AddMessage(c .. "/azaath reset|r - " .. L("volta as configurações DESTE personagem ao padrão (recarrega)", "resets THIS character's settings to default (reloads)"))
end

--------------------------------------------------------------------------------
-- Pontos de Combo (Ladino e Druida em Forma de Felino)
--------------------------------------------------------------------------------
function Azaath.IsComboClass()
    local _, cls = UnitClass("player")
    if cls == "ROGUE" then return true, false end
    if cls == "DRUID" then
        local cat = (_G.GetShapeshiftFormID and _G.GetShapeshiftFormID() == 1)
            or (_G.UnitPowerType and _G.UnitPowerType("player") == 3)
        return cat == true, true
    end
    return false, false
end

function Azaath.GetComboPointsState()
    local active, isDruid = Azaath.IsComboClass()
    if not active then return false, 0, 5, false end
    local pt = _G.Enum and _G.Enum.PowerType and _G.Enum.PowerType.ComboPoints
    local mx = (pt and _G.UnitPowerMax) and _G.UnitPowerMax("player", pt) or nil
    if Azaath.IsSecret(mx) or type(mx) ~= "number" or mx <= 0 then
        mx = _G.MAX_COMBO_POINTS or 5
    end
    if mx > 10 then mx = 10 end

    local cur
    if _G.GetComboPoints then
        local u = (_G.UnitHasVehicleUI and _G.UnitHasVehicleUI("player")) and "vehicle" or "player"
        local cp = _G.GetComboPoints(u, "target")
        if Azaath.IsSecret(cp) then
            cur = cp
        elseif type(cp) == "number" and cp > 0 then
            cur = cp
        end
    end
    if cur == nil and pt and _G.UnitPower then
        local up = _G.UnitPower("player", pt)
        if Azaath.IsSecret(up) then
            cur = up
        elseif type(up) == "number" and up > 0 then
            cur = up
        end
    end
    return true, cur or 0, mx, isDruid
end

function Azaath.RegisterComboEvents(frame)
    if not frame then return end
    for _, ev in ipairs({
        "UNIT_COMBO_POINTS",
        "UNIT_POWER_UPDATE",
        "UNIT_POWER_FREQUENT",
        "UNIT_MAXPOWER",
        "UNIT_DISPLAYPOWER",
        "PLAYER_TARGET_CHANGED",
        "UPDATE_SHAPESHIFT_FORM",
        "PLAYER_ENTERING_WORLD",
    }) do
        Azaath.SafeRegister(frame, ev)
    end
end

SLASH_AZAATHUI1 = "/azaath"
SlashCmdList["AZAATHUI"] = function(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    local handler = (cmd == "" and commands.config) or commands[cmd] or commands.help
    handler(arg)
end
