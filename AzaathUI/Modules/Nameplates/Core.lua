--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Nameplates/Core.lua
    Núcleo compartilhado do sistema completo de placas de nome (Nameplates).
    Namespace: Azaath.NP
------------------------------------------------------------------------------]]

local _, Azaath = ...
local _G = _G
local type, pairs, ipairs, pcall, tostring, tonumber, select = type, pairs, ipairs, pcall, tostring, tonumber, select
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local wipe = wipe

local NP = {}
Azaath.NP = NP

NP.Elements = {}
NP.ElementOrder = {}
NP.ActivePlates = {}

function NP.RegisterElement(name, el)
    el.name = name
    NP.Elements[name] = el
    NP.ElementOrder[#NP.ElementOrder + 1] = el
end

-- Detecção segura de secret values (reaproveita Compat.lua + issecretvalue nativo)
local issecret = _G.issecretvalue or function() return false end
function NP.IsSecret(v)
    if v == nil then return false end
    if issecret(v) then return true end
    return Azaath.IsSecret(v)
end

function NP.Plain(v, fallback)
    if NP.IsSecret(v) then return fallback end
    return v
end

function NP.Truthy(v, fallback)
    if NP.IsSecret(v) then return fallback end
    return v and true or false
end

function NP.RGBA(t, fallbackAlpha)
    if type(t) ~= "table" then return 1, 1, 1, fallbackAlpha or 1 end
    return t[1] or 1, t[2] or 1, t[3] or 1, t[4] ~= nil and t[4] or (fallbackAlpha or 1)
end

function NP.CopyTable(src)
    if type(src) ~= "table" then return src end
    local out = {}
    for k, v in pairs(src) do
        out[k] = NP.CopyTable(v)
    end
    return out
end

function NP.MergeInto(dst, src)
    if type(dst) ~= "table" or type(src) ~= "table" then return dst end
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            NP.MergeInto(dst[k], v)
        else
            dst[k] = v
        end
    end
    return dst
end

-- Profiler leve para diagnóstico (/azplates perf)
local Perf = { on = false, data = {} }
NP.Perf = Perf
local dps = _G.debugprofilestop
local function PNow()
    local v = dps and dps()
    return type(v) == "number" and v or (_G.GetTime() * 1000)
end
Perf.Now = PNow
function Perf.Add(name, t0)
    local e = Perf.data[name]
    if not e then e = { 0, 0 }; Perf.data[name] = e end
    e[1] = e[1] + 1
    e[2] = e[2] + (PNow() - t0)
end
local function PerfDone(name, t0, ...)
    Perf.Add(name, t0)
    return ...
end
function Perf.Wrap(name, fn)
    if type(fn) ~= "function" then return fn end
    return function(...)
        if not Perf.on then return fn(...) end
        return PerfDone(name, PNow(), fn(...))
    end
end

-- Tipos de unidade e mapeamentos
NP.OOC_OF = {
    enemynpc    = "enemynpc_ooc",
    enemyplayer = "enemyplayer_ooc",
}
NP.NAME_ONLY_OF = {
    friendlyplate    = "friendlyplayer",
    npcplate         = "friendlynpc",
    enemynpc_ooc     = "enemynpc",
    enemyplayer_ooc  = "enemyplayer",
}
NP.SHARED_KEYS = {
    general = true, style = true, colors = true, debug = true, unitOverrides = true, customDebuffs = true,
}

local FRIENDLY_PLATE_MAP = {
    ["units.friendlyplayer."] = "units.friendlyplate.",
    ["unitOverrides.friendlyplayer."] = "unitOverrides.friendlyplate.",
}
function NP.FriendlyPlatePath(path)
    if type(path) ~= "string" then return nil end
    for k, rep in pairs(FRIENDLY_PLATE_MAP) do
        if path:sub(1, #k) == k then
            return rep .. path:sub(#k + 1)
        end
    end
    return nil
end

-- Perfis por tipo de unidade (mescla profile global + unitOverrides[kind])
local mergedCache = {}
function NP.InvalidateUnitProfiles()
    wipe(mergedCache)
end

function NP.ActiveProfile()
    return NP.db
end

function NP.Prof(f)
    if f and f.isPreview and NP.previewProfile then
        return NP.previewProfile
    end
    local kind = f and (f.profKind or f.kind)
    return NP.UnitProfile(kind)
end

function NP.UnitProfile(kind)
    if not NP.db then return NP.DEFAULTS end
    local m = kind and mergedCache[kind]
    if m then return m end
    local p = NP.db
    local d = NP.DEFAULTS
    m = {}
    for k in pairs(d) do m[k] = p[k] end
    for k, v in pairs(p) do m[k] = v end
    local o = kind and p.unitOverrides and p.unitOverrides[kind]
    if o then
        local eff = NP.CopyTable((d.unitOverrides and d.unitOverrides[kind]) or {})
        NP.MergeInto(eff, o)
        for k, v in pairs(eff) do
            if type(v) == "table" and type(p[k]) == "table" then
                local copy = NP.CopyTable(p[k])
                NP.MergeInto(copy, v)
                m[k] = copy
            else
                m[k] = v
            end
        end
    end
    if kind then mergedCache[kind] = m end
    return m
end

-- Âncoras (13 pontos: fora e dentro da barra)
NP.ANCHOR_SIDES = {
    [1]  = { "BOTTOMLEFT",  "TOPLEFT",     "LEFT",   "Acima (Esq.)" },
    [2]  = { "RIGHT",       "LEFT",        "RIGHT",  "Esquerda" },
    [3]  = { "LEFT",        "LEFT",        "LEFT",   "Dentro (Esq.)" },
    [4]  = { "TOP",         "BOTTOM",      "CENTER", "Abaixo" },
    [5]  = { "LEFT",        "RIGHT",       "LEFT",   "Direita" },
    [6]  = { "LEFT",        "RIGHT",       "LEFT",   "Direita (Fora)" },
    [7]  = { "TOPLEFT",     "BOTTOMLEFT",  "LEFT",   "Abaixo (Esq.)" },
    [8]  = { "BOTTOM",      "TOP",         "CENTER", "Acima (Centro)" },
    [9]  = { "CENTER",      "CENTER",      "CENTER", "Centro" },
    [10] = { "BOTTOMLEFT",  "TOPLEFT",     "LEFT",   "Topo (Esq.)" },
    [11] = { "RIGHT",       "RIGHT",       "RIGHT",  "Dentro (Dir.)" },
    [12] = { "TOP",         "TOP",         "CENTER", "Dentro (Topo)" },
    [13] = { "BOTTOM",      "BOTTOM",      "CENTER", "Dentro (Base)" },
}
NP.ANCHOR_ORDER = { 1, 8, 2, 9, 6, 7, 4, 3, 11, 12, 13 }

-- Pixel snap para nitidez de textos e bordas
function NP.PxSnap(f, v, isSize)
    v = tonumber(v) or 0
    if not (NP.db and NP.db.general and NP.db.general.pixelSnap ~= false) then
        return v
    end
    local ok, eff = pcall(f.GetEffectiveScale, f)
    local physH = _G.GetPhysicalScreenSize and select(2, _G.GetPhysicalScreenSize())
    if not ok or type(eff) ~= "number" or NP.IsSecret(eff) or eff <= 0 or type(physH) ~= "number" or physH <= 0 then
        return v
    end
    local px = (768 / physH) / eff
    if px <= 0 then return v end
    local res = floor(v / px + 0.5) * px
    if isSize and v > 0 and res < px then res = px end
    return res
end

function NP.PixelRound(frame)
    if not frame then return end
    if frame.SetSnapToPixelGrid then pcall(frame.SetSnapToPixelGrid, frame, true) end
    if frame.SetRoundLayoutToNearestPixel then pcall(frame.SetRoundLayoutToNearestPixel, frame, true) end
end

function NP.SetAnchor(region, anchor, rel)
    if not region or not rel then return end
    anchor = anchor or {}
    local side = NP.ANCHOR_SIDES[anchor.side or 9] or NP.ANCHOR_SIDES[9]
    local x = tonumber(anchor.x) or 0
    local y = tonumber(anchor.y) or 0
    region:ClearAllPoints()
    region:SetPoint(side[1], rel, side[2], x, y)
    if region.SetJustifyH then
        region:SetJustifyH(side[3])
    end
end

-- Ordem das classes e cores de classe
local EXCLUDE_CLASS = { ADVENTURER = true, TRAVELER = true }
function NP.ClassOrder()
    if type(_G.CLASS_SORT_ORDER) == "table" and #_G.CLASS_SORT_ORDER > 0 then
        return _G.CLASS_SORT_ORDER
    end
    local t = {}
    for cls in pairs(_G.RAID_CLASS_COLORS or {}) do
        if not EXCLUDE_CLASS[cls] then t[#t + 1] = cls end
    end
    table.sort(t)
    return t
end

function NP.GameClassColors()
    local out = {}
    local src = _G.CUSTOM_CLASS_COLORS or _G.RAID_CLASS_COLORS or {}
    for _, cls in ipairs(NP.ClassOrder()) do
        local c = src[cls]
        if c then out[cls] = { c.r, c.g, c.b, 1 } end
    end
    return out
end

-- Classes sociais / grupo reutilizáveis
function NP.IsGroupMate(unit)
    if not unit then return false end
    if _G.UnitPlayerOrPetInParty and NP.Truthy(_G.UnitPlayerOrPetInParty(unit), false) then return true end
    if _G.UnitPlayerOrPetInRaid and NP.Truthy(_G.UnitPlayerOrPetInRaid(unit), false) then return true end
    if _G.UnitInParty and NP.Truthy(_G.UnitInParty(unit), false) then return true end
    if _G.UnitInRaid and NP.Truthy(_G.UnitInRaid(unit), false) then return true end
    return false
end

function NP.IsGuildMate(unit)
    if not unit or not _G.IsInGuild or not _G.IsInGuild() then return false end
    local ok, isSame = pcall(function()
        local myG = _G.GetGuildInfo("player")
        local theirG = _G.GetGuildInfo(unit)
        if NP.IsSecret(myG) or NP.IsSecret(theirG) then return false end
        return myG and theirG and myG == theirG
    end)
    return ok and isSame or false
end

-- Helper simples para curvas booleanas (seguro para valores secretos)
function NP.EvalBool(cond, yesVal, noVal)
    if _G.C_CurveUtil and _G.C_CurveUtil.EvaluateColorValueFromBoolean then
        return _G.C_CurveUtil.EvaluateColorValueFromBoolean(cond, yesVal, noVal)
    end
    return cond and yesVal or noVal
end

--------------------------------------------------------------------------------
-- Localization table for Nameplates Designer, options & previews (ptBR -> enUS)
--------------------------------------------------------------------------------
NP.EN = {
    -- Anchors (Core.lua)
    ["Acima (Esq.)"] = "Top (Left)",
    ["Esquerda"] = "Left",
    ["Dentro (Esq.)"] = "Inside (Left)",
    ["Abaixo"] = "Below",
    ["Direita"] = "Right",
    ["Direita (Fora)"] = "Right (Outside)",
    ["Abaixo (Esq.)"] = "Bottom (Left)",
    ["Acima (Centro)"] = "Top (Center)",
    ["Centro"] = "Center",
    ["Topo (Esq.)"] = "Top (Left)",
    ["Dentro (Dir.)"] = "Inside (Right)",
    ["Dentro (Topo)"] = "Inside (Top)",
    ["Dentro (Base)"] = "Inside (Bottom)",

    -- Media & Outlines & Textures (Media.lua)
    ["Sem contorno"] = "No Outline",
    ["Contorno fino"] = "Thin Outline",
    ["Contorno grosso"] = "Thick Outline",
    ["Azaath Clássico"] = "Azaath Classic",
    ["Azaath Tinta"] = "Azaath Ink",
    ["Azaath Mancha"] = "Azaath Smudge",
    ["BDO Barra"] = "BDO Bar",
    ["BDO Fundo"] = "BDO Background",
    ["BDO Pílula"] = "BDO Pill",
    ["BDO Trilho"] = "BDO Track",

    -- Bar Styles (Defaults.lua)
    ["Moderno (Padrão)"] = "Modern (Default)",
    ["Blizzard (Clássica)"] = "Blizzard (Classic)",
    ["Azaath Clássico (Moldura + Losango)"] = "Azaath Classic (Frame + Diamond)",
    ["Azaath Tinta (Pincel + Losango)"] = "Azaath Ink (Brush + Diamond)",
    ["Zerker (Paralelogramo BDO)"] = "Zerker (BDO Parallelogram)",
    ["Minimalista (Pílula BDO)"] = "Minimalist (BDO Pill)",
    ["Elegancy (Minimalista 1px)"] = "Elegancy (1px Minimalist)",

    -- Cast, Auras, Execute, Health, Effects, Resources, Text styles
    ["Brilho suave"] = "Soft Glow",
    ["Linha fina"] = "Thin Line",
    ["Moldura clássica"] = "Classic Frame",
    ["EM VOCÊ!"] = "ON YOU!",
    ["EM VOCÊ"] = "ON YOU",
    [">> VOCÊ <<"] = ">> YOU <<",
    ["MIRANDO VOCÊ"] = "TARGETING YOU",
    ["Brilho"] = "Glow",
    ["Brilho pulsante"] = "Pulsing Glow",
    ["Formigas marchando"] = "Marching Ants",
    ["Borda colorida"] = "Colored Border",
    ["Brilho + borda"] = "Glow + Border",
    ["Borda pulsante"] = "Pulsing Border",
    ["Borda Blizzard"] = "Blizzard Border",
    ["Anel"] = "Ring",
    ["Quadrado"] = "Square",
    ["Sem brilho"] = "No Glow",
    ["Leve"] = "Slight",
    ["Médio"] = "Medium",
    ["Redondo"] = "Round",
    ["Brilho nas bordas"] = "Edge Glow",
    ["Brilho superior"] = "Top Glow",
    ["Cor sólida"] = "Solid Color",
    ["Pontos"] = "Dots",
    ["Grade"] = "Grid",
    ["Centelhas (BDO)"] = "Sparks (BDO)",
    ["Estrelas"] = "Stars",
    ["Brasas suaves"] = "Soft Embers",
    ["Borda"] = "Border",
    ["Halo (Brilho externo)"] = "Halo (Outer Glow)",
    ["Barra de vida"] = "Health Bar",
    ["Nome"] = "Name",
    ["Setas"] = "Arrows",
    ["Setas (fora)"] = "Arrows (Outside)",
    ["Divisa"] = "Chevron",
    ["Divisas duplas"] = "Double Chevrons",
    ["Divisas triplas"] = "Triple Chevrons",
    ["Colchetes"] = "Brackets",
    ["Seta acima"] = "Top Arrow",
    ["Divisa acima"] = "Top Chevron",
    ["Dardo"] = "Dart",
    ["Traço fino"] = "Thin Dash",
    ["Ponteiro"] = "Pointer",
    ["Acento"] = "Caret",
    ["Losango"] = "Diamond",
    ["Setas nos cantos"] = "Corner Arrows",
    ["Divisas nos cantos"] = "Corner Chevrons",
    ["Dardos nos cantos"] = "Corner Darts",
    ["Estilo do Jogo (Blizzard)"] = "Game Style (Blizzard)",
    ["Barras simples"] = "Simple Bars",
    ["Clássico (runas, crânios)"] = "Classic (runes, skulls)",
    ["Temático por classe"] = "Class-Themed",
    ["Gemas"] = "Gems",
    ["Orbes"] = "Orbs",
    ["Diamantes"] = "Diamonds",
    ["Hexágonos"] = "Hexagons",
    ["Fragmentos"] = "Shards",
    ["Cápsulas"] = "Capsules",
    ["Lâminas"] = "Blades",
    ["Arredondado"] = "Rounded",
    ["Chanfrado"] = "Beveled",
    ["Hexágono"] = "Hexagon",
    ["Círculo"] = "Circle",

    -- DesignerSchema: Anchor, Modes, Parts, Global Tabs
    ["Âncora"] = "Anchor",
    ["Deslocamento X"] = "Offset X",
    ["Deslocamento Y"] = "Offset Y",
    ["Barra completa"] = "Full Bar",
    ["Somente nome"] = "Name Only",
    ["Padrão Blizzard"] = "Blizzard Default",
    ["Barra de Vida"] = "Health Bar",
    ["Estilo & Dimensões"] = "Style & Dimensions",
    ["Estilo predefinido de barra"] = "Preset Bar Style",
    ["Aplica os visuais Moderno, Azaath Clássico, Azaath Tinta, Zerker ou Minimalista."] = "Applies Modern, Azaath Classic, Azaath Ink, Zerker or Minimalist visuals.",
    ["Modo desta unidade"] = "Unit Mode",
    ["Largura"] = "Width",
    ["Altura"] = "Height",
    ["Posição X"] = "Position X",
    ["Posição Y"] = "Position Y",
    ["Cor de classe na barra"] = "Class Color on Bar",
    ["Aparência"] = "Appearance",
    ["Textura da vida"] = "Health Texture",
    ["Opacidade da textura"] = "Texture Opacity",
    ["Textura de fundo"] = "Background Texture",
    ["Cor de fundo"] = "Background Color",
    ["Estilo da borda"] = "Border Style",
    ["Espessura da borda"] = "Border Thickness",
    ["Cor da borda"] = "Border Color",
    ["Cantos arredondados"] = "Rounded Corners",
    ["Degradê vertical"] = "Vertical Gradient",
    ["Força do degradê"] = "Gradient Strength",
    ["Animar barra suave"] = "Smooth Bar Animation",
    ["Absorção & Cura"] = "Absorbs & Healing",
    ["Mostrar absorção (escudos)"] = "Show Absorbs (Shields)",
    ["Cor da absorção"] = "Absorb Color",
    ["Posição da absorção"] = "Absorb Position",
    ["Inteligente"] = "Smart",
    ["Após a vida"] = "After Health",
    ["Sobreposta"] = "Overlay",
    ["Mostrar previsão de cura"] = "Show Heal Prediction",
    ["Cor da previsão de cura"] = "Heal Prediction Color",
    ["Faixa de Execute"] = "Execute Range",
    ["Ativar linha de Execute"] = "Enable Execute Line",
    ["Detectar pelas suas magias"] = "Detect from Your Spells",
    ["Só mostrar se possuir Execute"] = "Only Show if You Have Execute",
    ["Porcentagem manual (%)"] = "Manual Percentage (%)",
    ["Cor normal da linha"] = "Normal Line Color",
    ["Cor dentro da faixa"] = "In-Range Color",
    ["Destacar zona de Execute"] = "Highlight Execute Zone",
    ["Cor da zona"] = "Zone Color",
    ["Ícone de Execute"] = "Execute Icon",
    ["Tamanho do ícone"] = "Icon Size",
    ["Brilho do ícone"] = "Icon Glow",
    ["Mostrar cooldown no ícone"] = "Show Cooldown on Icon",
    ["Sempre visível (esmaecido fora)"] = "Always Visible (Faded Outside)",
    ["Fora de Combate (OOC) & CastWatch"] = "Out of Combat (OOC) & CastWatch",
    ["Inimigos só com nome até entrar em combate"] = "Name-only Enemies Until Combat",
    ["Apenas inimigos hostis"] = "Hostile Enemies Only",
    ["Desativar OOC dentro de instâncias"] = "Disable OOC Inside Instances",
    ["Mostrar barra completa ao conjurar"] = "Show Full Bar While Casting",
    ["Não expandir em áreas de descanso"] = "Don't Expand in Resting Areas",
    ["Estilo próprio do nome em OOC"] = "Custom OOC Name Style",
    ["Tamanho do nome em OOC"] = "OOC Name Size",
    ["Cor do nome em OOC"] = "OOC Name Color",
    ["Igual ao normal"] = "Same as Normal",
    ["Reação"] = "Reaction",
    ["Cor fixa"] = "Fixed Color",
    ["Cor fixa em OOC"] = "Fixed OOC Color",
    ["Mostrar ícone Elite em OOC"] = "Show Elite Icon in OOC",
    ["Mostrar nível em OOC"] = "Show Level in OOC",

    ["Texto do Nome"] = "Name Text",
    ["Mostrar nome"] = "Show Name",
    ["Fonte"] = "Font",
    ["Tamanho"] = "Size",
    ["Contorno"] = "Outline",
    ["Sombra"] = "Shadow",
    ["Letras espaçadas (Estilo Azaath)"] = "Tracked Letters (Azaath Style)",
    ["Cor padrão"] = "Default Color",
    ["Cor de classe (jogadores)"] = "Class Color (Players)",
    ["Cor de reação no nome"] = "Reaction Color on Name",
    ["Cor vermelha ao atacar você"] = "Red Color When Attacking You",
    ["Largura máxima (0 = livre)"] = "Max Width (0 = unlimited)",
    ["Quebrar linha"] = "Wrap Text",
    ["Preenchimento de Vida no Nome"] = "Health Fill in Name",
    ["Nome esvazia com a vida"] = "Name Drains with Health",
    ["Seguir largura da barra"] = "Follow Bar Width",
    ["Cor da vida perdida"] = "Lost Health Color",

    ["Guilda / Subtítulo"] = "Guild / Subtitle",
    ["Guilda / Subtítulo do NPC"] = "Guild / NPC Subtitle",
    ["Mostrar"] = "Show",
    ["Cor"] = "Color",
    ["Cor própria para sua guilda"] = "Custom Color for Your Guild",
    ["Cor da sua guilda"] = "Your Guild Color",
    ["Esconder durante conjuração"] = "Hide While Casting",
    ["Ocultar em pets"] = "Hide on Pets",

    ["Texto de Vida"] = "Health Text",
    ["Mostrar porcentagem (%)"] = "Show Percentage (%)",
    ["Mostrar valor numérico"] = "Show Numeric Value",
    ["Casas decimais (%.1f%%)"] = "Decimal Places (%.1f%%)",
    ["Números completos (sem K/M)"] = "Full Numbers (no K/M)",

    ["Nível"] = "Level",
    ["Mostrar nível"] = "Show Level",
    ["Cor fixa (ignorar dificuldade)"] = "Fixed Color (ignore difficulty)",
    ["Caixa do Nível"] = "Level Box",
    ["Mostrar caixa ao redor"] = "Show Box Around Level",
    ["Formato da caixa"] = "Box Shape",
    ["Largura da caixa"] = "Box Width",
    ["Altura (0 = automática)"] = "Height (0 = auto)",
    ["Cores da caixa"] = "Box Colors",
    ["Igual à barra"] = "Match Bar",
    ["Próprias"] = "Custom",
    ["Fundo próprio"] = "Custom Background",
    ["Borda própria"] = "Custom Border",
    ["Borda na cor de classe"] = "Class-Colored Border",
    ["Fundo na cor de classe"] = "Class-Colored Background",

    ["Barra de Conjuração"] = "Cast Bar",
    ["Ativar barra de conjuração"] = "Enable Cast Bar",
    ["Ocultar em aliados"] = "Hide on Friendlies",
    ["Textura"] = "Texture",
    ["Cores da Conjuração"] = "Cast Colors",
    ["Conjuração normal"] = "Normal Cast",
    ["Canalização"] = "Channeling",
    ["Cor para casts importantes"] = "Color Important Casts",
    ["Cast importante"] = "Important Cast",
    ["Ininterruptível"] = "Uninterruptible",
    ["Interrompido"] = "Interrupted",
    ["Brilho de Cast Importante"] = "Important Cast Glow",
    ["Destacar casts importantes"] = "Highlight Important Casts",
    ["Estilo"] = "Style",
    ["Cor do destaque"] = "Highlight Color",
    ["Tamanho / espessura"] = "Size / Thickness",
    ["Ativar Kick + Tick"] = "Enable Kick + Tick",
    ["Modo de indicação"] = "Indicator Mode",
    ["Barra"] = "Bar",
    ["Ambos"] = "Both",
    ["Cor quando pronto"] = "Ready Color",
    ["Cor quando em recarga"] = "Color on Cooldown",
    ["Cor em recarga"] = "Cooldown Color",
    ["Cor ininterruptível"] = "Uninterruptible Color",
    ["Mostrar marcador (tick) de retorno"] = "Show Ready Tick Marker",
    ["Cor do tick"] = "Tick Color",
    ["Largura do tick"] = "Tick Width",
    ["Tingir barra de vida se Kick pronto"] = "Tint Health Bar if Kick Ready",
    ["Ícone, Spark & Textos"] = "Icon, Spark & Texts",
    ["Mostrar ícone do feitiço"] = "Show Spell Icon",
    ["Lado do ícone"] = "Icon Side",
    ["Tamanho do ícone (0 = auto)"] = "Icon Size (0 = auto)",
    ["Deslocamento X do ícone"] = "Icon Offset X",
    ["Deslocamento Y do ícone"] = "Icon Offset Y",
    ["Ícone altura dupla (vida + cast)"] = "Double-Height Icon (health + cast)",
    ["Mostrar faísca (spark)"] = "Show Spark",
    ["Estilo do spark"] = "Spark Style",
    ["Largura do spark"] = "Spark Width",
    ["Cor do spark"] = "Spark Color",
    ["Mostrar nome do feitiço"] = "Show Spell Name",
    ["Fonte do nome"] = "Name Font",
    ["Tamanho do nome"] = "Name Size",
    ["Mostrar tempo restante"] = "Show Remaining Time",
    ["Tamanho do tempo"] = "Time Size",
    ["Mostrar alvo da magia"] = "Show Spell Target",
    ["Tamanho do alvo"] = "Target Size",
    ["Mostrar quem interrompeu"] = "Show Interrupter",
    ["Alerta 'EM VOCÊ!'"] = "'ON YOU!' Alert",
    ["Ativar alerta quando conjurar em você"] = "Alert When Casting on You",
    ["Texto"] = "Text",
    ["Pulsar texto"] = "Pulse Text",
    ["Substituir alvo do cast"] = "Replace Cast Target",

    ["Debuffs (Inimigos)"] = "Debuffs (Enemies)",
    ["Debuffs nos Inimigos"] = "Enemy Debuffs",
    ["Mostrar debuffs"] = "Show Debuffs",
    ["Apenas os seus debuffs"] = "Only Your Debuffs",
    ["Apenas debuffs importantes"] = "Only Important Debuffs",
    ["Largura do ícone"] = "Icon Width",
    ["Altura do ícone"] = "Icon Height",
    ["Por linha"] = "Per Row",
    ["Máximo"] = "Max",
    ["Espaçamento"] = "Spacing",
    ["Crescimento"] = "Growth",
    ["Ordenação"] = "Sorting",
    ["Padrão"] = "Default",
    ["Tempo restante"] = "Remaining Time",
    ["Borda por tipo de dispel"] = "Border by Dispel Type",
    ["Mostrar varredura (swipe)"] = "Show Cooldown Swipe",
    ["Inverter varredura"] = "Reverse Swipe",
    ["Timer & Acúmulos (Stacks)"] = "Timer & Stacks",
    ["Fonte das auras"] = "Aura Font",
    ["Tamanho do timer"] = "Timer Size",
    ["Cor do timer"] = "Timer Color",
    ["Mostrar acúmulos (stacks)"] = "Show Stacks",
    ["Tamanho dos acúmulos"] = "Stacks Size",
    ["Cor dos acúmulos"] = "Stacks Color",
    ["Pandemic (Últimos 30%)"] = "Pandemic (Last 30%)",
    ["Efeito Pandemic"] = "Pandemic Effect",
    ["Cor Pandemic"] = "Pandemic Color",
    ["Timer vermelho no Pandemic"] = "Red Timer in Pandemic",
    ["Debuffs em Aliados"] = "Friendly Debuffs",
    ["Mostrar debuffs em aliados"] = "Show Debuffs on Friendlies",
    ["Apenas dissipáveis"] = "Dispellable Only",
    ["Tamanho (Aliados)"] = "Size (Friendlies)",

    ["Buffs (Inimigos)"] = "Buffs (Enemies)",
    ["Buffs nos Inimigos"] = "Enemy Buffs",
    ["Mostrar buffs"] = "Show Buffs",
    ["Dissipáveis (Purge)"] = "Dispellable (Purge)",
    ["Enfurecer (Enrage)"] = "Enrage",
    ["Importantes"] = "Important",
    ["Mostrar todos os buffs"] = "Show All Buffs",
    ["Duração máx. (0 = qualquer)"] = "Max Duration (0 = any)",
    ["Destaque Purge / Enrage"] = "Purge / Enrage Highlight",
    ["Estilo do destaque"] = "Highlight Style",
    ["Destacar Purge (Magia)"] = "Highlight Purge (Magic)",
    ["Cor Purge"] = "Purge Color",
    ["Destacar Enrage"] = "Highlight Enrage",
    ["Cor Enrage"] = "Enrage Color",
    ["Buffs em Aliados"] = "Friendly Buffs",
    ["Mostrar buffs em aliados"] = "Show Buffs on Friendlies",
    ["Largura (Aliados)"] = "Width (Friendlies)",
    ["Máximo (Aliados)"] = "Max (Friendlies)",

    ["Controle de Grupo (CC)"] = "Crowd Control (CC)",
    ["Linha de CC"] = "CC Row",
    ["Mostrar CC separado"] = "Show Separate CC",
    ["Cor da borda de CC"] = "CC Border Color",

    ["Alvo, Aggro & Foco"] = "Target, Aggro & Focus",
    ["Aggro & Ameaça (Quando o mob mira você)"] = "Aggro & Threat (When Mob Targets You)",
    ["Ativar alerta de Aggro / Ameaça"] = "Enable Aggro / Threat Alert",
    ["Onde exibir o Aggro"] = "Where to Show Aggro",
    ["Espessura da borda de Aggro"] = "Aggro Border Thickness",
    ["Forma do halo de Aggro"] = "Aggro Halo Shape",
    ["Halo redondo"] = "Round Halo",
    ["Tamanho do halo de Aggro"] = "Aggro Halo Size",
    ["Alpha do halo de Aggro"] = "Aggro Halo Alpha",
    ["Cor da borda/alerta de Aggro"] = "Aggro Border/Alert Color",
    ["Cor puxando Aggro"] = "Pulling Aggro Color",
    ["Função (Tank / DPS)"] = "Role (Tank / DPS)",
    ["Automático"] = "Automatic",
    ["DPS / Curandeiro"] = "DPS / Healer",
    ["Alvo Selecionado"] = "Selected Target",
    ["Escala da placa do alvo"] = "Target Plate Scale",
    ["Borda de alvo"] = "Target Border",
    ["Brilho externo (Glow)"] = "Outer Glow",
    ["Forma do brilho"] = "Glow Shape",
    ["Cor do brilho"] = "Glow Color",
    ["Tamanho do brilho"] = "Glow Size",
    ["Marcadores laterais/topo"] = "Side/Top Markers",
    ["Estilo dos marcadores"] = "Marker Style",
    ["Cor dos marcadores"] = "Marker Color",
    ["Animar marcadores"] = "Animate Markers",
    ["Overlay brilhante na barra"] = "Bar Glow Overlay",
    ["Alpha do overlay"] = "Overlay Alpha",
    ["Centelhas no Alvo"] = "Target Sparks",
    ["Ativar centelhas no alvo"] = "Enable Target Sparks",
    ["Estilo das centelhas"] = "Spark Style",
    ["Cor das centelhas"] = "Spark Color",
    ["Opacidade das centelhas"] = "Spark Opacity",
    ["Quantidade"] = "Count",
    ["Altura da subida"] = "Rise Height",
    ["Velocidade"] = "Speed",
    ["Posição vertical (Y)"] = "Vertical Position (Y)",
    ["Foco & Mouseover"] = "Focus & Mouseover",
    ["Borda no foco"] = "Focus Border",
    ["Cor da borda do foco"] = "Focus Border Color",
    ["Brilho interno no foco"] = "Focus Inner Glow",
    ["Estilo do brilho do foco"] = "Focus Glow Style",
    ["Cor do brilho do foco"] = "Focus Glow Color",
    ["Brilho ao passar o mouse"] = "Mouseover Glow",
    ["Alpha do hover"] = "Hover Alpha",

    ["Ícones & Indicadores"] = "Icons & Indicators",
    ["Ícones de Missão & Utilidade"] = "Quest & Utility Icons",
    ["Ícone de Quest (inimigos)"] = "Quest Icon (enemies)",
    ["Ícone distinto (kill/loot)"] = "Distinct Icon (kill/loot)",
    ["Tamanho do ícone de Quest"] = "Quest Icon Size",
    ["Texto de progresso (3/8)"] = "Progress Text (3/8)",
    ["Ícones de utilidade (NPCs aliados)"] = "Utility Icons (friendly NPCs)",
    ["Tamanho do ícone de utilidade"] = "Utility Icon Size",
    ["Marcadores & Ícones"] = "Markers & Icons",
    ["Marcador de Raide"] = "Raid Marker",
    ["Tamanho do Raid Mark"] = "Raid Mark Size",
    ["Ícone de Elite / Raro"] = "Elite / Rare Icon",
    ["Tamanho Elite"] = "Elite Size",
    ["Ícone de Classe (jogadores)"] = "Class Icon (players)",
    ["Tamanho Classe"] = "Class Size",
    ["Ícone de Facção"] = "Faction Icon",
    ["Ícone de Tipo (Boss/Caster/Elite)"] = "Type Icon (Boss/Caster/Elite)",
    ["Texto de Ameaça (%)"] = "Threat Text (%)",
    ["Alvo da Unidade (quem o mob mira)"] = "Unit Target (who mob targets)",
    ["Última magia (LastSpell)"] = "Last Spell",

    ["Recursos & Extras"] = "Resources & Extras",
    ["Recursos de Classe na Placa"] = "Class Resources on Plate",
    ["Mostrar recursos (Combo/Runas/etc.)"] = "Show Resources (Combo/Runes/etc.)",
    ["Só em inimigos atacáveis"] = "Attackable Enemies Only",
    ["Só em combate"] = "In Combat Only",
    ["Vida & Poder Pessoal no Alvo"] = "Personal Health & Power on Target",
    ["Barra de poder pessoal no alvo"] = "Personal Power Bar on Target",
    ["Altura da barra de poder"] = "Power Bar Height",
    ["Barra de vida pessoal no alvo"] = "Personal Health Bar on Target",
    ["Altura da barra de vida"] = "Health Bar Height",
    ["Mítica+ & Energia de Chefes"] = "Mythic+ & Boss Energy",
    ["Mostrar % Enemy Forces (M+)"] = "Show Enemy Forces % (M+)",
    ["Formato M+"] = "M+ Format",
    ["Somente %"] = "% Only",
    ["Valor bruto"] = "Raw Value",
    ["Casas decimais (M+)"] = "Decimal Places (M+)",
    ["Tamanho da fonte (M+)"] = "Font Size (M+)",
    ["Cor do texto (M+)"] = "Text Color (M+)",
    ["Barra de Energia de Boss"] = "Boss Energy Bar",
    ["Mostrar também em Minibosses"] = "Also Show on Minibosses",
    ["Altura da barra de Energia"] = "Energy Bar Height",
    ["Cor da barra de Energia"] = "Energy Bar Color",
    ["Texto de Energia"] = "Energy Text",
    ["Formato do texto de Energia"] = "Energy Text Format",
    ["Atual"] = "Current",

    -- Global Tabs
    ["Geral & Estilo"] = "General & Style",
    ["Sistema & Predefinições de Barra"] = "System & Bar Presets",
    ["Ativar sistema de Nameplates"] = "Enable Nameplates System",
    ["Aplica os visuais Moderno, Azaath Clássico, Azaath Tinta, Zerker ou Minimalista como ponto de partida."] = "Applies Modern, Azaath Classic, Azaath Ink, Zerker or Minimalist visuals as a starting point.",
    ["Substituir fonte em todas as placas"] = "Override Font on All Plates",
    ["Fonte global"] = "Global Font",
    ["Ícones de utilidade em NPCs aliados"] = "Utility Icons on Friendly NPCs",
    ["Mostrar ícone de Soft-Target (Mira Rápida)"] = "Show Soft-Target Icon",
    ["Ocultar nomes 3D de aliados fora do alcance"] = "Hide Out-of-Range Friendly 3D Names",
    ["Usar nomes de RP (Total RP 3)"] = "Use RP Names (Total RP 3)",
    ["Comportamento em Combate & Aliados"] = "Combat & Friendly Behavior",
    ["Mostrar barra completa se estiver conjurando"] = "Show Full Bar When Casting",
    ["Ocultar inimigos fora de combate"] = "Hide Out-of-Combat Enemies",
    ["Ocultar unidades mortas"] = "Hide Dead Units",
    ["Aliados viram barra ao selecionar"] = "Friendlies Become Bar on Target",
    ["Aliados viram barra quando feridos"] = "Friendlies Become Bar When Hurt",
    ["Aliados viram barra em combate"] = "Friendlies Become Bar in Combat",
    ["Aliados viram barra no grupo/raide"] = "Friendlies Become Bar in Party/Raid",
    ["Mostrar apenas jogadores aliados do grupo"] = "Only Show Party/Raid Friendly Players",
    ["Mostrar aliados apenas se estiverem feridos"] = "Only Show Hurt Friendlies",
    ["Ocultar NPCs aliados comuns (só importantes/quest)"] = "Hide Common Friendly NPCs (quest/important only)",
    ["Ocultar meu próprio pet"] = "Hide My Own Pet",
    ["Esconde a placa de nome do seu pet/ajudante de combate."] = "Hides your combat pet's nameplate.",
    ["Ocultar pets de aliados"] = "Hide Friendly Pets",
    ["Esconde as placas de nome dos pets/ajudantes dos aliados."] = "Hides friendly players' pet nameplates.",
    ["Mostrar nomes de mascotes (e criaturas)"] = "Show Companion Names (and Critters)",
    ["Ativa os nomes 3D do jogo para mascotes (suas e de aliados) e criaturas não combativas no mundo."] = "Enables in-game 3D names for companion pets and non-combat critters.",

    ["Alpha, Alcance & CVars"] = "Alpha, Range & CVars",
    ["Transparência (Alpha)"] = "Transparency (Alpha)",
    ["Esmaecer placas que não são o alvo"] = "Fade Non-Target Plates",
    ["Alpha das não-alvo"] = "Non-Target Alpha",
    ["Alpha do alvo"] = "Target Alpha",
    ["Alpha quando sem alvo"] = "No-Target Alpha",
    ["Alpha de aliados não-alvo"] = "Friendly Non-Target Alpha",
    ["Esmaecer apenas em instâncias"] = "Fade in Instances Only",
    ["Alpha 100% ao passar o mouse"] = "100% Alpha on Mouseover",
    ["Destacar placas que estão conjurando"] = "Highlight Casting Plates",
    ["Apenas conjurações importantes"] = "Important Casts Only",
    ["Esmaecer atrás de paredes"] = "Fade Behind Walls",
    ["Alpha atrás de paredes"] = "Behind-Walls Alpha",
    ["Alcance & Escala por Distância"] = "Range & Distance Scale",
    ["Esmaecer inimigos fora de alcance"] = "Fade Out-of-Range Enemies",
    ["Alpha fora de alcance"] = "Out-of-Range Alpha",
    ["Aplicar também no alvo"] = "Also Apply to Target",
    ["Reduzir escala conforme a distância"] = "Scale Down by Distance",
    ["Escala mínima à distância"] = "Min Distance Scale",
    ["Distância máxima (jardas)"] = "Max Distance (yards)",
    ["Escala, Clique & Empilhamento"] = "Scale, Clickbox & Stacking",
    ["Escala global das placas"] = "Global Plate Scale",
    ["Placas menores para lacaios/triviais"] = "Smaller Plates for Minions/Trivial",
    ["Escala de placas menores"] = "Minor Plates Scale",
    ["Largura clicável (Inimigos)"] = "Clickable Width (Enemies)",
    ["Altura clicável (Inimigos)"] = "Clickable Height (Enemies)",
    ["Largura clicável (Aliados)"] = "Clickable Width (Friendlies)",
    ["Altura clicável (Aliados)"] = "Clickable Height (Friendlies)",
    ["Empilhar placas (não sobrepor)"] = "Stack Plates (avoid overlap)",
    ["Caixa de empilhamento automática"] = "Automatic Stacking Box",
    ["Escala horiz. empilhamento"] = "Horiz. Stack Scale",
    ["Escala vert. empilhamento"] = "Vert. Stack Scale",
    ["Espaçamento horizontal"] = "Horizontal Spacing",
    ["Espaçamento vertical"] = "Vertical Spacing",
    ["Distância máxima das placas"] = "Max Plate View Distance",
    ["Mostrar caixas de clique/empilhamento (Debug)"] = "Show Click/Stack Boxes (Debug)",

    ["Cores & Ameaça"] = "Colors & Threat",
    ["Reação & Missões"] = "Reaction & Quests",
    ["Hostil"] = "Hostile",
    ["Neutro"] = "Neutral",
    ["Aliado"] = "Friendly",
    ["Mob já marcado por outro (Tapped)"] = "Tapped Mob",
    ["Colorir mobs de missão"] = "Color Quest Mobs",
    ["Quest (Hostil)"] = "Quest (Hostile)",
    ["Quest (Neutro)"] = "Quest (Neutral)",
    ["Ameaça / Threat (Tank & DPS)"] = "Threat (Tank & DPS)",
    ["Ativar cores de ameaça"] = "Enable Threat Colors",
    ["Função"] = "Role",
    ["Onde exibir"] = "Where to Show",
    ["DPS: Com aggro (Perigo)"] = "DPS: Has Aggro (Danger)",
    ["DPS: Puxando aggro"] = "DPS: Pulling Aggro",
    ["Tank: Sem aggro"] = "Tank: No Aggro",
    ["Tank: Perdendo aggro"] = "Tank: Losing Aggro",
    ["Tank: Outro tank segurando"] = "Tank: Other Tank Holding",
    ["Conjuradores & Tipos de Masmorra"] = "Casters & Dungeon Unit Types",
    ["Cor própria para conjuradores (Caster)"] = "Custom Color for Casters",
    ["Cor de Caster"] = "Caster Color",
    ["Apenas em instâncias"] = "Instances Only",
    ["Cores por tipo em instâncias"] = "Type Colors in Instances",
    ["Chefe (Boss)"] = "Boss",
    ["Mini-chefe (Miniboss)"] = "Miniboss",
    ["Trivial / Lacaio"] = "Trivial / Minion",
    ["Mundo Aberto & Ociosos"] = "Open World & Idle",
    ["Cores especiais no mundo aberto"] = "Special Open-World Colors",
    ["Raro"] = "Rare",
    ["Cor de Raro"] = "Rare Color",
    ["Raro Elite"] = "Rare Elite",
    ["Cor de Raro Elite"] = "Rare Elite Color",
    ["Chefe de Mundo"] = "World Boss",
    ["Cor de Chefe de Mundo"] = "World Boss Color",
    ["Esmaecer mobs fora de combate (Idle)"] = "Fade Idle Mobs Out of Combat",
    ["Força do esmaecimento"] = "Fade Strength",

    -- Designer.lua chrome, tabs & dialogs
    ["NPC Inimigo"] = "Enemy NPC",
    ["Jog. Inimigo"] = "Enemy Player",
    ["Jog. Aliado"] = "Friendly Player",
    ["Aliado (Barra)"] = "Friendly (Bar)",
    ["NPC Aliado"] = "Friendly NPC",
    ["NPC (Barra)"] = "NPC (Bar)",
    ["Designer Visual"] = "Visual Designer",
    ["Alpha & CVars"] = "Alpha & CVars",
    ["Debuffs Custom"] = "Custom Debuffs",
    ["Perfis & Import"] = "Profiles & Import",
    ["Moderno"] = "Modern",
    ["Minimalista BDO"] = "BDO Minimalist",
    ["Alvo"] = "Target",
    ["Foco"] = "Focus",
    ["Canal"] = "Channel",
    ["Importante"] = "Important",
    ["Escudo"] = "Shield",
    ["Chefe"] = "Boss",
}

function NP.Tr(s)
    if s == nil or type(s) ~= "string" then return s end
    if Azaath.IsPT and Azaath.IsPT() then return s end
    return NP.EN[s] or s
end
