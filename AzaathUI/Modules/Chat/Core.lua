--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Chat/Core.lua
    Núcleo do novo Chat Azaath:
      * Categorias de canais e sistema de abas personalizáveis (Geral + Combate +
        Sussurros + abas criadas pelo usuário com filtros individuais).
      * Formatação com hora, ícone de classe, nível e nome clicável (esquerda ->
        direita: hora > ícone de classe > nível > nome) mantendo o comportamento
        nativo da Blizzard para sussurrar com clique esquerdo.
      * Histórico de mensagens para filtragem instantânea ao trocar de aba.
------------------------------------------------------------------------------]]

local ADDON_NAME, Azaath = ...
local M = Azaath:NewModule("Chat")

local C = {}
Azaath.ChatUI = C
C.M = M

local _G = _G
local type, ipairs, pairs, pcall, tostring, tonumber = type, ipairs, pairs, pcall, tostring, tonumber
local math, string, table = math, string, table
local max, min = math.max, math.min
local date = date

local MEDIA_CHAT = Azaath.media.path .. "Chat\\"
C.MEDIA_CHAT = MEDIA_CHAT

C.ICONS = {
    GLOBAL      = MEDIA_CHAT .. "ChatGlobal",
    COMBAT      = MEDIA_CHAT .. "ChatCombat",
    AREA        = MEDIA_CHAT .. "ChatArea",
    GROUP       = MEDIA_CHAT .. "ChatGroup",
    TRADE       = MEDIA_CHAT .. "ChatTrade",
    WHISPER     = MEDIA_CHAT .. "ChatWhisper",
    GUILD       = MEDIA_CHAT .. "ChatGuild",
    RAID        = MEDIA_CHAT .. "ChatRaid",
    LFG         = MEDIA_CHAT .. "ChatLFG",
    GEAR        = MEDIA_CHAT .. "ChatGear",
    COLLAPSE    = MEDIA_CHAT .. "ChatCollapse",
}

--------------------------------------------------------------------------------
-- Categorias de Mensagens (usadas para filtragem nas abas)
--------------------------------------------------------------------------------
C.CATEGORIES = {
    { key = "SAY",             pt = "Dizer / Gritar / Emote",  en = "Say / Yell / Emote",      descPt = "/s, /y, /e e falas locais",                           descEn = "/s, /y, /e and local chat" },
    { key = "PARTY",           pt = "Grupo / Instância",       en = "Party / Instance",        descPt = "/p, /i e líder de grupo",                            descEn = "/p, /i and party leader" },
    { key = "RAID",            pt = "Raide",                   en = "Raid",                    descPt = "/raide, /ra e aviso de raide (/rw)",                 descEn = "/raid, /ra and raid warning (/rw)" },
    { key = "GUILD",           pt = "Guilda / Oficiais",       en = "Guild / Officer",         descPt = "/g e /o",                                            descEn = "/g and /o" },
    { key = "WHISPER",         pt = "Sussurros",               en = "Whispers",                descPt = "Mensagens privadas (/w e Battle.net)",               descEn = "Private messages (/w and Battle.net)" },
    { key = "CHANNEL_GENERAL", pt = "Geral / Mundo",           en = "General / World",         descPt = "Canal /1, Defesa Local e Mundo",                     descEn = "Channel /1, LocalDefense and World" },
    { key = "CHANNEL_TRADE",   pt = "Comércio",                en = "Trade",                   descPt = "Canal /2 Comércio",                                  descEn = "Channel /2 Trade" },
    { key = "CHANNEL_LFG",     pt = "Procurando Grupo (LFG)",  en = "Looking For Group (LFG)", descPt = "Canal /4 LFG, Recrutamento e Ajuda",                 descEn = "Channel /4 LFG, Recruitment and Help" },
    { key = "CHANNEL_CUSTOM",  pt = "Outros Canais",           en = "Other Channels",          descPt = "Canais numerados adicionais (/5+)",                  descEn = "Additional numbered channels (/5+)" },
    { key = "LOOT",            pt = "Saque / Rolagens / XP",   en = "Loot / Rolls / XP",       descPt = "Itens saqueados, rolagens, moedas, XP e perícia",    descEn = "Looted items, rolls, currency, XP and skill-ups" },
    { key = "SYSTEM",          pt = "Sistema / Outros",        en = "System / Other",          descPt = "Mensagens do servidor, conquistas e addons",         descEn = "Server messages, achievements and addons" },
}

function C.SyncChatLocale()
    for _, cat in ipairs(C.CATEGORIES) do
        cat.label = Azaath.L(cat.pt, cat.en)
        cat.desc = Azaath.L(cat.descPt, cat.descEn)
    end
    if type(C.WHISPER_SOUNDS) == "table" then
        for _, opt in ipairs(C.WHISPER_SOUNDS) do
            if opt.pt and opt.en then opt.label = Azaath.L(opt.pt, opt.en) end
        end
    end
end
C.SyncChatLocale()

local function BuildAllCategoriesTable()
    local t = {}
    for _, cat in ipairs(C.CATEGORIES) do
        t[cat.key] = true
    end
    return t
end
C.BuildAllCategoriesTable = BuildAllCategoriesTable

--------------------------------------------------------------------------------
-- Estado Compartilhado
--------------------------------------------------------------------------------
M.activeTabId = "geral"
M.isCollapsed = false
M.messageHistory = {}
C.skinnedEditBoxes = {}
local MAX_HISTORY = 500

--------------------------------------------------------------------------------
-- Gerenciamento de Abas (Geral, Combate, Sussurros + Abas Personalizadas)
--------------------------------------------------------------------------------
local function EnsureTabsDB(db)
    if type(db.geralFilters) ~= "table" then
        db.geralFilters = BuildAllCategoriesTable()
    end
    if type(db.customTabs) ~= "table" then
        db.customTabs = {}
    end
    if not db.nextTabSeq then
        db.nextTabSeq = #db.customTabs + 1
    end
end

function C.GetTabs()
    local db = M.db or {}
    EnsureTabsDB(db)

    local list = {
        {
            id = "geral",
            name = Azaath.L("Geral", "General"),
            isDefault = true,
            locked = true,
            filters = db.geralFilters,
        },
        {
            id = "combat",
            name = Azaath.L("Combate", "Combat"),
            isCombatLog = true,
            locked = true,
        },
        {
            id = "whispers",
            name = Azaath.L("Sussurros", "Whispers"),
            isWhisperTab = true,
            locked = true,
        },
    }

    for _, tab in ipairs(db.customTabs) do
        if type(tab) == "table" and tab.id and tab.name then
            if type(tab.filters) ~= "table" then
                tab.filters = {}
            end
            list[#list + 1] = {
                id = tab.id,
                name = tab.name,
                isCustom = true,
                filters = tab.filters,
                data = tab,
            }
        end
    end

    return list
end

function C.GetTabById(tabId)
    for _, tab in ipairs(C.GetTabs()) do
        if tab.id == tabId then
            return tab
        end
    end
    return nil
end

function C.GetActiveTab()
    return C.GetTabById(M.activeTabId) or C.GetTabById("geral")
end

function C.TabAcceptsCategory(tab, category)
    if not tab then return true end
    if tab.isCombatLog or tab.isWhisperTab then return false end
    local filters = tab.filters
    if not filters then return true end
    return filters[category or "SYSTEM"] == true
end

function C.CreateCustomTab(name, filters)
    local db = M.db
    if not db then return nil end
    EnsureTabsDB(db)

    name = tostring(name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then
        name = Azaath.L("Aba ", "Tab ") .. tostring(db.nextTabSeq or 1)
    end

    local id = "custom_" .. tostring(db.nextTabSeq or 1)
    db.nextTabSeq = (db.nextTabSeq or 1) + 1

    local cleanFilters = {}
    if type(filters) == "table" then
        for k, v in pairs(filters) do
            if v then cleanFilters[k] = true end
        end
    end

    local entry = {
        id = id,
        name = name,
        filters = cleanFilters,
    }
    db.customTabs[#db.customTabs + 1] = entry
    if C.RebuildTabBar then C.RebuildTabBar() end
    return entry
end

function C.UpdateTab(tabId, newName, newFilters)
    local db = M.db
    if not db then return false end
    EnsureTabsDB(db)

    if tabId == "geral" then
        if type(newFilters) == "table" then
            local updated = {}
            for k, v in pairs(newFilters) do
                if v then updated[k] = true end
            end
            db.geralFilters = updated
        end
        if M.activeTabId == "geral" then
            M:FilterChatMessages("geral")
        end
        return true
    end

    for _, tab in ipairs(db.customTabs) do
        if tab.id == tabId then
            if type(newName) == "string" then
                local trimmed = newName:gsub("^%s+", ""):gsub("%s+$", "")
                if trimmed ~= "" then
                    tab.name = trimmed
                end
            end
            if type(newFilters) == "table" then
                local updated = {}
                for k, v in pairs(newFilters) do
                    if v then updated[k] = true end
                end
                tab.filters = updated
            end
            if C.RebuildTabBar then C.RebuildTabBar() end
            if M.activeTabId == tabId then
                M:FilterChatMessages(tabId)
            end
            return true
        end
    end
    return false
end

function C.DeleteCustomTab(tabId)
    local db = M.db
    if not db or type(db.customTabs) ~= "table" then return false end
    for i, tab in ipairs(db.customTabs) do
        if tab.id == tabId then
            table.remove(db.customTabs, i)
            if M.activeTabId == tabId then
                M:SelectTab("geral")
            elseif C.RebuildTabBar then
                C.RebuildTabBar()
            end
            return true
        end
    end
    return false
end

--------------------------------------------------------------------------------
-- Fontes e Estilo de Texto
--------------------------------------------------------------------------------
function C.GetChatFont()
    local media = Azaath.media
    local db = M.db or {}
    if db.fontStyle == "bold" or db.fontStyle == "ptsans_bold" then
        return media.fontBold or media.font
    elseif db.fontStyle == "serif" or db.fontStyle == "imfell" then
        return media.fontTitle
    elseif db.fontStyle == "cinzel" then
        return media.fontTitleB
    end
    return media.font
end

function C.ApplyChatFont(frame)
    if not frame or not frame.SetFont then return end
    local db = M.db or {}
    local fontFile = C.GetChatFont()
    local fontSize = db.fontSize or 13
    local flags = db.fontOutline or "OUTLINE"

    frame.azApplyingFont = true
    pcall(frame.SetFont, frame, fontFile, fontSize, flags)
    frame.azApplyingFont = false
end

function C.ApplyEditBoxFont(editBox)
    if not editBox or not editBox.SetFont then return end
    local db = M.db or {}
    local fontFile = C.GetChatFont()
    local fontSize = db.fontSize or 13

    editBox.azApplyingFont = true
    pcall(editBox.SetFont, editBox, fontFile, fontSize, "")
    editBox.azApplyingFont = false
end

--------------------------------------------------------------------------------
-- Classificação de Mensagens por Canal / Cor
--------------------------------------------------------------------------------
local function NearColor(r, g, b, info)
    if not info then return false end
    return math.abs(r - (info.r or 0)) < 0.04
       and math.abs(g - (info.g or 0)) < 0.04
       and math.abs(b - (info.b or 0)) < 0.04
end

local function MatchCategoryByColor(r, g, b)
    if not r or not g or not b or not _G.ChatTypeInfo then return nil end
    local info = _G.ChatTypeInfo

    if NearColor(r, g, b, info.WHISPER) or NearColor(r, g, b, info.WHISPER_INFORM)
       or NearColor(r, g, b, info.BN_WHISPER) or NearColor(r, g, b, info.BN_WHISPER_INFORM) then
        return "WHISPER"
    end
    if NearColor(r, g, b, info.PARTY) or NearColor(r, g, b, info.PARTY_LEADER)
       or NearColor(r, g, b, info.INSTANCE_CHAT) or NearColor(r, g, b, info.INSTANCE_CHAT_LEADER) then
        return "PARTY"
    end
    if NearColor(r, g, b, info.RAID) or NearColor(r, g, b, info.RAID_LEADER)
       or NearColor(r, g, b, info.RAID_WARNING) then
        return "RAID"
    end
    if NearColor(r, g, b, info.GUILD) or NearColor(r, g, b, info.OFFICER) then
        return "GUILD"
    end
    if NearColor(r, g, b, info.YELL) or NearColor(r, g, b, info.SAY)
       or NearColor(r, g, b, info.EMOTE) or NearColor(r, g, b, info.TEXT_EMOTE)
       or NearColor(r, g, b, info.MONSTER_SAY) or NearColor(r, g, b, info.MONSTER_YELL) then
        return "SAY"
    end
    if NearColor(r, g, b, info.LOOT) or NearColor(r, g, b, info.MONEY)
       or NearColor(r, g, b, info.COMBAT_XP_GAIN) or NearColor(r, g, b, info.COMBAT_FACTION_CHANGE)
       or NearColor(r, g, b, info.COMBAT_HONOR_GAIN) or NearColor(r, g, b, info.SKILL) then
        return "LOOT"
    end
    if NearColor(r, g, b, info.SYSTEM) or NearColor(r, g, b, info.ACHIEVEMENT)
       or NearColor(r, g, b, info.GUILD_ACHIEVEMENT) then
        return "SYSTEM"
    end
    return nil
end

function C.ClassifyMessage(text, r, g, b)
    if type(text) ~= "string" then return "SYSTEM" end
    local lower = text:lower()

    -- 1. Link de canal explícito ou prefixo numerado
    local chanLinkNum = lower:match("|hchannel:channel:(%d+)") or lower:match("%[(%d+)%.")
    if lower:find("%[%d+%.%s*trade") or lower:find("%[%d+%.%s*com[e\195\169]rcio") then
        return "CHANNEL_TRADE"
    elseif lower:find("%[%d+%.%s*lookingforgroup") or lower:find("%[%d+%.%s*procurandogrupo")
        or lower:find("%[%d+%.%s*recrutamento") or lower:find("%[%d+%.%s*lfg")
        or lower:find("%[%d+%.%s*ajuda") or lower:find("%[%d+%.%s*help") then
        return "CHANNEL_LFG"
    elseif lower:find("%[%d+%.%s*general") or lower:find("%[%d+%.%s*geral")
        or lower:find("%[%d+%.%s*world") or lower:find("%[%d+%.%s*global")
        or lower:find("%[%d+%.%s*localdefense") or lower:find("%[%d+%.%s*defesalocal") then
        return "CHANNEL_GENERAL"
    elseif chanLinkNum then
        local num = tonumber(chanLinkNum)
        if num == 1 then return "CHANNEL_GENERAL"
        elseif num == 2 then return "CHANNEL_TRADE"
        elseif num == 4 then return "CHANNEL_LFG"
        else return "CHANNEL_CUSTOM" end
    end

    -- 2. Links de canal do sistema Blizzard
    if lower:find("|hchannel:party") or lower:find("|hchannel:instance_chat")
       or lower:find("%[party%]") or lower:find("%[grupo%]")
       or lower:find("%[party leader%]") or lower:find("%[l[\195\173i]der do grupo%]")
       or lower:find("%[dungeon guide%]") or lower:find("%[guia da masmorra%]")
       or lower:find("%[instance%]") or lower:find("%[inst[\195\162a]ncia%]")
       or lower:find("%[instance leader%]") or lower:find("%[l[\195\173i]der da inst[\195\162a]ncia%]") then
        return "PARTY"
    elseif lower:find("|hchannel:raid")
        or lower:find("%[raid%]") or lower:find("%[raide%]")
        or lower:find("%[raid warning%]") or lower:find("%[aviso de raide%]")
        or lower:find("%[raid leader%]") or lower:find("%[l[\195\173i]der da raide%]") then
        return "RAID"
    elseif lower:find("|hchannel:guild") or lower:find("|hchannel:officer")
        or lower:find("%[guild%]") or lower:find("%[guilda%]")
        or lower:find("%[officer%]") or lower:find("%[oficia[il]s?%]") then
        return "GUILD"
    elseif lower:find("whispers:") or lower:find("sussurra:")
        or lower:find(":whisper") or lower:find(":bn_whisper")
        or lower:find("to%s+|h") or lower:find("para%s+|h")
        or lower:find("%f[%a]to%s+%[") or lower:find("%f[%a]para%s+%[") then
        return "WHISPER"
    elseif lower:find("says:") or lower:find("diz:")
        or lower:find("yells:") or lower:find("grita:") then
        return "SAY"
    end

    -- 3. Texto típico de Saque / Rolagens / XP / Reputação
    if lower:find("recebe o saque") or lower:find("você recebe") or lower:find("you receive")
       or lower:find("receives loot") or lower:find("saqueia ") or lower:find(" loots ")
       or lower:find("você cria") or lower:find("you create")
       or lower:find("necessidade") or lower:find("ganância") or lower:find("rolagem")
       or lower:find("passou:") or lower:find("todos passaram") or lower:find("ganhou:")
       or lower:find("tirou %d+") or lower:find("rolls %d+")
       or lower:find("ganhou.*experiência") or lower:find("gain.*experience")
       or lower:find("reputação com") or lower:find("reputation with") then
        return "LOOT"
    end

    -- 4. Cor Blizzard (ChatTypeInfo)
    local byColor = MatchCategoryByColor(r, g, b)
    if byColor then
        return byColor
    end

    return "SYSTEM"
end

--------------------------------------------------------------------------------
-- Formatação: Hora -> Ícone de Classe -> Nível -> Nome -> Mensagem
--------------------------------------------------------------------------------
local function ColorToHex(r, g, b)
    local hr = math.floor(min(1, max(0, r or 1)) * 255 + 0.5)
    local hg = math.floor(min(1, max(0, g or 1)) * 255 + 0.5)
    local hb = math.floor(min(1, max(0, b or 1)) * 255 + 0.5)
    return string.format("%02x%02x%02x", hr, hg, hb)
end

local function StripColorCodes(str)
    if (Azaath.IsSecret and Azaath.IsSecret(str)) or type(str) ~= "string" then return "" end
    return str:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
end

local SHORT_CHAN_MAP = {
    party = "P", grupo = "G", raid = "R", raide = "R",
    guild = "Gu", guilda = "Gu", officer = "O", oficiais = "O",
    instance = "I", ["instância"] = "I",
}

local function ShortenChannel(prefix)
    if type(prefix) ~= "string" or prefix == "" then return prefix end
    local num = prefix:match("%[(%d+)%.")
    if num then return "[" .. num .. "]" end
    local low = StripColorCodes(prefix):lower()
    for k, tag in pairs(SHORT_CHAN_MAP) do
        if low:find(k, 1, true) then return "[" .. tag .. "]" end
    end
    return prefix
end

--------------------------------------------------------------------------------
-- Tag de canal clicável ([Grupo], [Guilda], [Raide], [Instância]...)
-- O link "azchan:<comando>" é tratado em Modules/Chat/Window.lua: abre a caixa
-- de chat já apontada para o canal, sem precisar digitar /grupo, /g etc.
--------------------------------------------------------------------------------
local CHANNEL_TAG_INFO = {
    PARTY        = { pt = "Grupo",          en = "Party",        short = "P",  cmd = "/p"  },
    INSTANCE     = { pt = "Instância",      en = "Instance",     short = "I",  cmd = "/i"  },
    RAID         = { pt = "Raide",          en = "Raid",         short = "R",  cmd = "/ra" },
    RAID_WARNING = { pt = "Aviso de Raide", en = "Raid Warning", short = "AR", cmd = "/rw" },
    GUILD        = { pt = "Guilda",         en = "Guild",        short = "Gu", cmd = "/g"  },
    OFFICER      = { pt = "Oficiais",       en = "Officers",     short = "O",  cmd = "/o"  },
}

local function StripChatMarkup(str)
    if type(str) ~= "string" or str == "" then return "" end
    local s = str:gsub("|H[^|]*|h(.-)|h", "%1")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("|T.-|t", "")
    return s
end

local function ChannelTagKey(cat, plainPrefix)
    local low = (plainPrefix or ""):lower()
    if cat == "PARTY" then
        if low:find("inst", 1, true) or low:find("masmorra", 1, true) then
            return "INSTANCE"
        end
        return "PARTY"
    elseif cat == "RAID" then
        if low:find("warning", 1, true) or low:find("aviso", 1, true) then
            return "RAID_WARNING"
        end
        return "RAID"
    elseif cat == "GUILD" then
        if low:find("officer", 1, true) or low:find("oficia", 1, true) then
            return "OFFICER"
        end
        return "GUILD"
    end
    return nil
end

local function BuildChannelTag(cat, prefix, db, colorHex)
    local plain = StripChatMarkup(prefix or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local key = ChannelTagKey(cat, plain)
    if key then
        local info = CHANNEL_TAG_INFO[key]
        local label = (db and db.shortChannels) and info.short or Azaath.L(info.pt, info.en)
        return "|cff" .. colorHex .. "|Hazchan:" .. info.cmd .. "|h[" .. label .. "]|h|r"
    end

    -- Canais numerados (/1 Geral, /2 Comércio, /4 LFG, /5+): mantém o rótulo do
    -- cliente e adiciona o link para abrir a caixa já naquele canal.
    if cat and cat:sub(1, 8) == "CHANNEL_" then
        local num = (prefix or ""):lower():match("channel:channel:(%d+)") or plain:match("^%[(%d+)%.")
        if not num then return nil end
        local label = plain ~= "" and plain or num
        if label:sub(1, 1) ~= "[" then label = "[" .. label .. "]" end
        if db and db.shortChannels then label = "[" .. num .. "]" end
        return "|cff" .. colorHex .. "|Hazchan:/" .. num .. "|h" .. label .. "|h|r"
    end
    return nil
end

local function LinkifyURLs(str)
    if type(str) ~= "string" or str == "" or str:find("|H", 1, true) then return str end
    return str:gsub("(%f[%S]https?://[^%s<>\"']+)", "|Hazurl:%1|h|cff60a5fa%1|r|h")
              :gsub("(%f[%S]www%.[^%s<>\"']+)", "|Hazurl:https://%1|h|cff60a5fa%1|r|h")
end

local lastKeywordPing = 0
local function ApplyKeywords(str, db)
    local raw = db and db.keywords
    if type(raw) ~= "string" or raw == "" or type(str) ~= "string" or str:find("|H", 1, true) then
        return str
    end
    local matched = false
    for word in raw:gmatch("[^,;]+") do
        local w = word:gsub("^%s+", ""):gsub("%s+$", "")
        if #w >= 2 then
            local pat = w:gsub("[%(%)%.%%%+%-%*%?%[%]%^%$]", "%%%1")
            local lowStr, lowPat = str:lower(), pat:lower()
            if lowStr:find(lowPat, 1, true) then
                matched = true
                str = str:gsub("(" .. pat .. ")", "|cfffbbf24%1|r")
            end
        end
    end
    if matched and db.keywordSound ~= false and GetTime then
        local now = GetTime()
        if (now - lastKeywordPing) > 2.0 then
            lastKeywordPing = now
            pcall(Azaath.PlaySound, "igMainMenuOptionCheckBoxOn")
        end
    end
    return str
end

function C.FormatChatMessage(text, r, g, b)
    if (Azaath.IsSecret and Azaath.IsSecret(text)) or type(text) ~= "string" or text == "" then
        return text, "SYSTEM"
    end

    -- Evita reformatar mensagens que já passaram pelo parser
    if text:find("^|Hazcopy:") or text:find("^|cff64748b%[%d%d:%d%d%]|r") or text:find("UI%-CHARACTERCREATE%-CLASSES", 1, true) then
        return text, C.ClassifyMessage(text, r, g, b)
    end

    local db = M.db or {}
    local cat = C.ClassifyMessage(text, r, g, b)
    local showTime = (db.showTimestamps ~= false)
    local showClassLevel = (db.showClassLevel ~= false)
    local iconSize = max(12, min(18, (db.fontSize or 13) + 1))
    M.nextMsgId = (M.nextMsgId or 0) + 1
    local msgId = M.nextMsgId

    -- Tenta capturar link de jogador (|Hplayer:...|h...|h ou |HBNplayer:...|h...|h)
    local pStart, pEnd, pLink, pRawDisplay = text:find("(|Hplayer:[^|]+|h(.-)|h)")
    local isBNet = false
    if not pStart then
        pStart, pEnd, pLink, pRawDisplay = text:find("(|HBNplayer:[^|]+|h(.-)|h)")
        isBNet = (pStart ~= nil)
    end
    if pLink and pRawDisplay then
        local prefix = text:sub(1, pStart - 1)
        local rest = text:sub(pEnd + 1)

        local cleanName = StripColorCodes(pRawDisplay):gsub("|T.-|t", ""):gsub("^%s*%[", ""):gsub("%]%s*$", ""):gsub("^%s+", ""):gsub("%s+$", "")
        local linkPayload = pLink:match("^|Hplayer:([^|]+)|h") or pLink:match("^|HBNplayer:([^|]+)|h") or ""
        local payloadName = linkPayload:match("^([^:]+)")
        local lineID = tonumber(linkPayload:match("^[^:]+:(%d+)"))

        -- Hora da mensagem (usa timestamp existente do cliente ou relógio atual)
        local ts = prefix:match("%[?(%d%d:%d%d)%:?%d*%d*%]?")
        if not ts or ts == "" then
            ts = date("%H:%M")
        end

        -- Cor de classe eventualmente já presente no prefixo ou dentro do link
        local prefixClassHex = prefix:match("|c%x%x(%x%x%x%x%x%x)%s*$") or pRawDisplay:match("|c%x%x(%x%x%x%x%x%x)")

        -- Limpa timestamp e códigos de cor soltos do prefixo, preservando tag de canal ([Grupo], [1. Geral], etc.)
        local cleanPrefix = prefix
            :gsub("%[?%d%d:%d%d:?%d*%d*%]?%s*", "")
            :gsub("|c%x%x%x%x%x%x%x%x%s*$", "")
            :gsub("^%s+", ""):gsub("%s+$", "")

        -- Detecta se é sussurro enviado ("Para [Alvo]")
        local lowerPrefix = StripColorCodes(cleanPrefix):lower()
        local isWhisperOut = (cat == "WHISPER") and (
            lowerPrefix:find("^to$") or lowerPrefix:find("^para$")
            or lowerPrefix:find("%f[%a]to$") or lowerPrefix:find("%f[%a]para$")
        )
        if isWhisperOut then
            cleanPrefix = cleanPrefix:gsub("%s*[Tt]o%s*$", ""):gsub("%s*[Pp]ara%s*$", ""):gsub("%s+$", "")
        end

        local msgColorHex = ColorToHex(r, g, b)
        local chanTag = BuildChannelTag(cat, cleanPrefix, db, msgColorHex)
        if chanTag then
            cleanPrefix = chanTag
        elseif db.shortChannels and cleanPrefix ~= "" then
            cleanPrefix = ShortenChannel(cleanPrefix)
        end

        -- Consulta classe e nível no cache de jogadores (prioriza cleanName pois payloadName pode ser Player-GUID)
        local pInfo = nil
        if not isBNet and C.GetPlayerInfo then
            local lookupName = (cleanName and cleanName ~= "") and cleanName or payloadName
            local guidFromLine
            if lineID and C_ChatInfo and C_ChatInfo.GetChatLineSenderGUID then
                local ok, gVal = pcall(C_ChatInfo.GetChatLineSenderGUID, lineID)
                if ok and gVal and not (Azaath.IsSecret and Azaath.IsSecret(gVal)) then
                    guidFromLine = gVal
                end
            end
            pInfo = C.GetPlayerInfo(lookupName, guidFromLine, prefixClassHex)
            if (not pInfo or not pInfo.level) and payloadName and payloadName ~= lookupName and not payloadName:find("^Player%-") then
                local alt = C.GetPlayerInfo(payloadName, guidFromLine, prefixClassHex)
                if alt and (not pInfo or (alt.level and not pInfo.level)) then
                    pInfo = alt
                end
            end
            C.lastDiag = {
                cleanName = cleanName,
                payloadName = payloadName,
                lineID = lineID,
                guid = guidFromLine,
                prefixHex = prefixClassHex,
                classToken = pInfo and pInfo.classToken,
                level = pInfo and pInfo.level,
            }
        end

        local authorHex = (pInfo and pInfo.classToken and C.GetClassColorHex and C.GetClassColorHex(pInfo.classToken))
            or prefixClassHex
            or msgColorHex

        -- Monta parte do canal + jogador na ordem exata:
        -- [hora] [canal] [icone de classe] [nivel] [nome]
        local parts = {}
        if showTime then
            parts[#parts + 1] = "|Hazcopy:" .. msgId .. "|h|cff64748b[" .. ts .. "]|r|h"
        end
        if cleanPrefix ~= "" then
            parts[#parts + 1] = cleanPrefix
        end
        if isWhisperOut then
            parts[#parts + 1] = "|cff" .. msgColorHex .. "Para|r"
        end
        if showClassLevel and not isBNet and pInfo then
            if pInfo.classToken and C.GetClassIconMarkup then
                local iconMarkup = C.GetClassIconMarkup(pInfo.classToken, iconSize)
                if iconMarkup then
                    parts[#parts + 1] = iconMarkup
                end
            end
            if pInfo.level and pInfo.level > 0 then
                parts[#parts + 1] = "|cffcbd5e1" .. tostring(pInfo.level) .. "|r"
            end
        end

        local linkHead = pLink:match("^(|Hplayer:[^|]+|h)") or pLink:match("^(|HBNplayer:[^|]+|h)")
        local clickableName = "|cff" .. authorHex .. linkHead .. "[" .. cleanName .. "]|h|r"
        parts[#parts + 1] = clickableName

        local headerStr = table.concat(parts, " ")

        -- Trata o corpo preservando verbos naturais (diz, grita, sussurra, emotes)
        local bodyOut
        if rest:match("^%s*:") then
            local body = rest:gsub("^%s*:%s*", "")
            if db.urlLinks ~= false then body = LinkifyURLs(body) end
            body = ApplyKeywords(body, db)
            bodyOut = "|cff" .. msgColorHex .. ": " .. body .. "|r"
        elseif rest:match("^%s*says:") or rest:match("^%s*diz:") then
            local verb = rest:match("^%s*(%a+):") or "diz"
            local body = rest:gsub("^%s*%a+:%s*", "")
            if db.urlLinks ~= false then body = LinkifyURLs(body) end
            body = ApplyKeywords(body, db)
            bodyOut = "|cff" .. msgColorHex .. " " .. verb .. ": " .. body .. "|r"
        elseif rest:match("^%s*yells:") or rest:match("^%s*grita:") then
            local verb = rest:match("^%s*(%a+):") or "grita"
            local body = rest:gsub("^%s*%a+:%s*", "")
            if db.urlLinks ~= false then body = LinkifyURLs(body) end
            body = ApplyKeywords(body, db)
            bodyOut = "|cff" .. msgColorHex .. " " .. verb .. ": " .. body .. "|r"
        elseif rest:match("^%s*whispers:") or rest:match("^%s*sussurra:") then
            local verb = rest:match("^%s*(%a+):") or "sussurra"
            local body = rest:gsub("^%s*%a+:%s*", "")
            if db.urlLinks ~= false then body = LinkifyURLs(body) end
            body = ApplyKeywords(body, db)
            bodyOut = "|cff" .. msgColorHex .. " " .. verb .. ": " .. body .. "|r"
        else
            -- Emote ou texto livre após o nome
            local body = rest
            if db.urlLinks ~= false then body = LinkifyURLs(body) end
            body = ApplyKeywords(body, db)
            bodyOut = "|cff" .. msgColorHex .. body .. "|r"
        end

        return headerStr .. bodyOut, cat, msgId
    end

    -- Mensagens do sistema / saque / addons (sem link de jogador)
    if showTime then
        local existingTs = text:match("^%s*%[?(%d%d:%d%d)%:?%d*%d*%]?")
        local stripped = existingTs and text:gsub("^%s*%[?%d%d:%d%d:?%d*%d*%]?%s*", "") or text
        local ts = (existingTs and existingTs ~= "") and existingTs or date("%H:%M")
        return "|Hazcopy:" .. msgId .. "|h|cff64748b[" .. ts .. "]|r|h " .. stripped, cat, msgId
    end

    return text, cat, msgId
end

--------------------------------------------------------------------------------
-- Histórico e Filtragem
--------------------------------------------------------------------------------
function M:StoreMessage(rawText, formattedText, category, r, g, b, msgId)
    local history = M.messageHistory
    M.messagesById = M.messagesById or {}
    msgId = msgId or ((M.nextMsgId or 0) + 1)
    M.nextMsgId = max(M.nextMsgId or 0, msgId)

    local entry = {
        id        = msgId,
        raw       = rawText,
        formatted = formattedText,
        plain     = C.CleanMessageText and C.CleanMessageText(formattedText or rawText) or "",
        category  = category or "SYSTEM",
        r = r, g = g, b = b,
    }
    history[#history + 1] = entry
    M.messagesById[msgId] = entry
    if #history > MAX_HISTORY then
        local removed = table.remove(history, 1)
        if removed and removed.id and M.messagesById then
            M.messagesById[removed.id] = nil
        end
    end
    if self.db and self.db.saveHistory and not M.replayingHistory then
        if type(self.db.savedHistory) ~= "table" then self.db.savedHistory = {} end
        local sh = self.db.savedHistory
        sh[#sh + 1] = { formatted = formattedText, category = entry.category, r = r, g = g, b = b }
        while #sh > 40 do table.remove(sh, 1) end
    end

    -- Acende ponto de não lida nas abas visíveis que aceitam esta categoria (exceto a ativa)
    local tabs = C.GetTabs()
    for _, tab in ipairs(tabs) do
        if tab.id ~= M.activeTabId and C.TabAcceptsCategory(tab, category) then
            local btn = M.container and M.container.tabButtons and M.container.tabButtons[tab.id]
            if btn and btn.unreadDot then
                btn.unreadDot:Show()
            end
        end
    end
end

function M:FilterChatMessages(tabId)
    local chatFrame = _G.ChatFrame1
    if not chatFrame or not chatFrame.Clear or not chatFrame.azOriginalAddMessage then return end

    local tab = C.GetTabById(tabId or M.activeTabId)
    if not tab or tab.isCombatLog or tab.isWhisperTab then return end

    chatFrame.azFiltering = true
    chatFrame:Clear()

    for _, entry in ipairs(M.messageHistory) do
        if C.TabAcceptsCategory(tab, entry.category) then
            chatFrame.azOriginalAddMessage(chatFrame, entry.formatted, entry.r, entry.g, entry.b)
        end
    end

    chatFrame.azFiltering = false
    chatFrame:ScrollToBottom()
    if M.UpdateScrollVisual then M:UpdateScrollVisual() end
end

--------------------------------------------------------------------------------
-- Ciclo de Vida do Módulo
--------------------------------------------------------------------------------
function M:OnInitialize()
    self.db = Azaath.db.chat or {}
    Azaath.db.chat = self.db

    if self.db.idleAlpha == nil then self.db.idleAlpha = 0.0 end
    if self.db.idleTextAlpha == nil then self.db.idleTextAlpha = 0.65 end
    if self.db.activeAlpha == nil then self.db.activeAlpha = 0.88 end
    if self.db.showTimestamps == nil then self.db.showTimestamps = true end
    if self.db.showClassLevel == nil then self.db.showClassLevel = true end
    if self.db.whisperToast == nil then self.db.whisperToast = true end
    if self.db.whisperSound == nil then self.db.whisperSound = true end

    -- Perfis antigos (preset elegancy) herdaram "Canais abreviados" ligado, o que
    -- trocava [Grupo]/[Guilda] por [G]/[Gu] e tirava o clique da tag. Volta ao
    -- nome completo uma única vez; quem quiser reativar usa a opção no /azaath.
    if not self.db.channelTagsFullV1 then
        self.db.channelTagsFullV1 = true
        if self.db.shortChannels then self.db.shortChannels = false end
    end

    -- Migra perfil antigo (FEED/GERAL/etc.) para a nova aba "geral"
    if not self.db.activeTab or self.db.channelFilter == "FEED" then
        self.db.activeTab = self.db.activeTab or "geral"
    end
    if self.db.activeTab == "FEED" then
        self.db.activeTab = "geral"
    end

    EnsureTabsDB(self.db)
    if C.InitPlayerInfo then C.InitPlayerInfo() end
    if C.InitWhisperCore then C.InitWhisperCore() end
end

function M:OnEnable()
    if C.HookAllChatHyperlinks then C.HookAllChatHyperlinks() end
    if not self.db.enabled then return end
    Azaath:RunOutOfCombat(function()
        if C.BuildChatWindow then
            C.BuildChatWindow()
        end
    end)
end

function M:RefreshStyle()
    if _G.ChatFrame1 then C.ApplyChatFont(_G.ChatFrame1) end
    if _G.ChatFrame2 then C.ApplyChatFont(_G.ChatFrame2) end
    for box in pairs(C.skinnedEditBoxes) do
        C.ApplyEditBoxFont(box)
    end
    if self.container and self.container.chrome then
        self.container.chrome:SetBackdropColor(0.04, 0.05, 0.07, self.db.activeAlpha or 0.88)
    end
    if C.UpdateWhisperToastStyle then C.UpdateWhisperToastStyle() end
    self:ApplyLayout()
end

function C.ReplaySavedHistory()
    local db = M.db
    local cf = _G.ChatFrame1
    if not (db and db.saveHistory and type(db.savedHistory) == "table" and #db.savedHistory > 0 and cf and cf.azOriginalAddMessage) then
        return
    end
    M.replayingHistory = true
    for _, entry in ipairs(db.savedHistory) do
        if type(entry.formatted) == "string" then
            M:StoreMessage(entry.formatted, entry.formatted, entry.category, entry.r, entry.g, entry.b)
        end
    end
    M.replayingHistory = false
    M:FilterChatMessages(M.activeTabId)
end

function C.CleanMessageText(str)
    if (Azaath.IsSecret and Azaath.IsSecret(str)) or type(str) ~= "string" then return "" end
    local s = StripColorCodes(str)
    s = s:gsub("|H[^|]*|h([^|]*)|h", "%1"):gsub("|T[^|]*|t", "")
    s = s:gsub("  +", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return s
end

function C.GetPlainHistoryText()
    local out = {}
    for _, entry in ipairs(M.messageHistory) do
        local s = (entry.plain and entry.plain ~= "") and entry.plain or C.CleanMessageText(entry.formatted or entry.raw or "")
        if s ~= "" then out[#out + 1] = s end
    end
    return table.concat(out, "\n")
end

function C.GetRecentCopyableMessages(limit, tabId)
    local tab = (tabId and C.GetTabById(tabId)) or C.GetActiveTab()
    limit = limit or 6
    local list = {}
    if tab and tab.isWhisperTab then
        return list
    end
    if tab and tab.isCombatLog then
        local cf2 = _G.ChatFrame2
        if cf2 and cf2.GetNumMessages and cf2.GetMessageInfo then
            local n = cf2:GetNumMessages() or 0
            for i = n, max(1, n - limit + 1), -1 do
                local msg = cf2:GetMessageInfo(i)
                local s = C.CleanMessageText(msg)
                if s ~= "" then list[#list + 1] = s end
            end
        end
        return list
    end
    for i = #M.messageHistory, 1, -1 do
        local entry = M.messageHistory[i]
        if not tab or C.TabAcceptsCategory(tab, entry.category) then
            local s = (entry.plain and entry.plain ~= "") and entry.plain or C.CleanMessageText(entry.formatted or entry.raw or "")
            if s ~= "" then
                list[#list + 1] = s
                if #list >= limit then break end
            end
        end
    end
    if #list == 0 and _G.ChatFrame1 and _G.ChatFrame1.GetNumMessages and _G.ChatFrame1.GetMessageInfo then
        local cf1 = _G.ChatFrame1
        local n = cf1:GetNumMessages() or 0
        for i = n, max(1, n - limit + 1), -1 do
            local msg = cf1:GetMessageInfo(i)
            local s = C.CleanMessageText(msg)
            if s ~= "" then list[#list + 1] = s end
        end
    end
    return list
end

function C.GetCopyableTabText(tabId)
    local tab = (tabId and C.GetTabById(tabId)) or C.GetActiveTab()
    if tab and tab.isWhisperTab then
        if C.GetActiveWhisperPlainText then
            return C.GetActiveWhisperPlainText()
        end
        return ""
    end
    if tab and tab.isCombatLog then
        local cf2 = _G.ChatFrame2
        local out = {}
        if cf2 and cf2.GetNumMessages and cf2.GetMessageInfo then
            local n = cf2:GetNumMessages() or 0
            local start = max(1, n - 199)
            for i = start, n do
                local msg = cf2:GetMessageInfo(i)
                local s = C.CleanMessageText(msg)
                if s ~= "" then out[#out + 1] = s end
            end
        end
        return table.concat(out, "\n")
    end

    local out = {}
    for _, entry in ipairs(M.messageHistory) do
        if not tab or C.TabAcceptsCategory(tab, entry.category) then
            local s = (entry.plain and entry.plain ~= "") and entry.plain or C.CleanMessageText(entry.formatted or entry.raw or "")
            if s ~= "" then out[#out + 1] = s end
        end
    end
    if (#out == 0 or (tab and tab.id == "geral")) and _G.ChatFrame1 and _G.ChatFrame1.GetNumMessages and _G.ChatFrame1.GetMessageInfo then
        local cf1 = _G.ChatFrame1
        local n = cf1:GetNumMessages() or 0
        if n > #out then
            local cfLines = {}
            local start = max(1, n - 199)
            for i = start, n do
                local msg = cf1:GetMessageInfo(i)
                local s = C.CleanMessageText(msg)
                if s ~= "" then cfLines[#cfLines + 1] = s end
            end
            if #cfLines > #out then
                out = cfLines
            end
        end
    end
    return table.concat(out, "\n")
end
