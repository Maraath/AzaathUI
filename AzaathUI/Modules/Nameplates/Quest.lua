--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Nameplates/Quest.lua
    Detecção de mobs de missão (QuestLog, Tooltip, progresso 3/10, Questie) +
    detecção preservada de NPCs utilitários aliados (leilão, estalagem, banco,
    voo, treinador, conserto e vendedor).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local NP = Azaath.NP
local _G = _G
local pairs, ipairs, pcall, tonumber, tostring, type = pairs, ipairs, pcall, tonumber, tostring, type
local wipe = wipe

local QL = _G.C_QuestLog
local TI = _G.C_TooltipInfo
local TLT = _G.Enum and _G.Enum.TooltipDataLineType
local QUEST_OBJ_LINE = TLT and TLT.QuestObjective or 8
local QUEST_TITLE_LINE = TLT and TLT.QuestTitle or 17
local QUEST_PLAYER_LINE = TLT and TLT.QuestPlayer or 18

-- Utilitários aliados (preservado do sistema original do AzaathUI)
NP.UTILITY_ICONS = {
    auction = "Interface\\Icons\\INV_Misc_Coin_01",
    inn     = "Interface\\Icons\\INV_Misc_Rune_01",
    bank    = "Interface\\GossipFrame\\BankerGossipIcon",
    repair  = "Interface\\Icons\\Trade_BlackSmithing",
    flight  = "Interface\\GossipFrame\\TaxiGossipIcon",
    trainer = "Interface\\GossipFrame\\TrainerGossipIcon",
    vendor  = "Interface\\GossipFrame\\VendorGossipIcon",
}

local UTILITY_KEYWORDS = {
    { type = "auction", words = { "leiloeir", "leilao", "leilão", "auctioneer", "auction", "subasta" } },
    { type = "inn",     words = { "estalajad", "estalagem", "taverneir", "taverna", "taberneir", "pousadeir", "pousada", "innkeeper", "inn", "tavern", "bartender", "posader", "taberner" } },
    { type = "bank",    words = { "banqueir", "banker", "banco", "bank", "cofre", "vault" } },
    { type = "flight",  words = { "mestre de voo", "mestra de voo", "mestre de vôo", "mestre de grifos", "mestra de grifos", "dracole", "hipogrifo", "grifo", "flight master", "flightmaster", "gryphon master", "bat rider", "wind rider", "maestro de vuelo" } },
    { type = "trainer", words = { "treinador", "treinadora", "instrutor", "instrutora", "trainer", "instructor", "mestre de armas", "weapon master" } },
    { type = "repair",  words = { "conserto", "consertos", "repara", "reparo", "ferreir", "ferraria", "armeir", "armaria", "armadur", "forja", "repair", "blacksmith", "armorer", "armourer", "weaponsmith", "armorsmith", "herrero", "armero" } },
    { type = "vendor",  words = { "vendedor", "vendedora", "comerciante", "mercador", "mercadora", "suprimentos", "provis", "vendor", "merchant", "supplies", "provisions", "alquimista", "alfaiate", "coureiro", "comida", "bebida", "reagentes", "reagents", "trader", "goods" } },
}
local NAME_TYPES = { inn = true, bank = true, flight = true, trainer = true, auction = true }

local function WordAt(clean, word, startOnly)
    local init = 1
    while true do
        local s = clean:find(word, init, true)
        if not s then return false end
        if s == 1 then return true end
        if startOnly then return false end
        if not clean:sub(s - 1, s - 1):find("[%w\128-\255]") then return true end
        init = s + 1
    end
end

local function MatchUtilityType(text, isName)
    if type(text) ~= "string" or text == "" or NP.IsSecret(text) then return nil end
    local clean = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s*<", ""):lower()
    for _, entry in ipairs(UTILITY_KEYWORDS) do
        if not isName or NAME_TYPES[entry.type] then
            for _, w in ipairs(entry.words) do
                if WordAt(clean, w, isName) then return entry.type end
            end
        end
    end
    return nil
end

NP.utilityCache = {}

local function GetInteractingNPCGUID(strict)
    if _G.UnitExists and _G.UnitExists("npc") then
        local g = _G.UnitGUID("npc")
        if g and not NP.IsSecret(g) and g ~= "" then return g end
    end
    if strict then return nil end
    if _G.UnitExists and _G.UnitExists("target") and _G.UnitCanAttack and not NP.Truthy(_G.UnitCanAttack("player", "target"), false) then
        local g = _G.UnitGUID("target")
        if g and not NP.IsSecret(g) and g ~= "" then return g end
    end
    return nil
end

function NP.DetectNPCUtility(unit)
    if not unit then return nil end
    if _G.UnitIsPlayer and NP.Truthy(_G.UnitIsPlayer(unit), false) then return nil end
    local guid = _G.UnitGUID and _G.UnitGUID(unit)
    if guid and NP.IsSecret(guid) then guid = nil end
    if guid and NP.utilityCache[guid] ~= nil then return NP.utilityCache[guid] or nil end
    local gtype = guid and guid:match("^(%a+)%-")
    if gtype and gtype ~= "Creature" and gtype ~= "Vehicle" then
        if guid then NP.utilityCache[guid] = false end
        return nil
    end

    local subtitle = NP.NPCTitle and NP.NPCTitle(unit)
    local rawName = _G.UnitName and _G.UnitName(unit)
    if rawName and NP.IsSecret(rawName) then rawName = nil end

    local serviceType = MatchUtilityType(subtitle) or (rawName and MatchUtilityType(rawName, true))
    local icon = serviceType and NP.UTILITY_ICONS[serviceType]
    local res = nil
    if serviceType and icon then
        res = {
            type = serviceType,
            icon = icon,
        }
        if guid then NP.utilityCache[guid] = res end
    end
    return res
end

-- Detecção de inimigos de missão + progresso (ex: "3/10") e tipo (kill / item)
local function QuestieOn()
    local g = NP.db and NP.db.general
    if not (g and g.questieSource) then return false end
    return type(_G.QuestieLoader) == "table" and not NP.inInstance
end

local function IsMyName(txt)
    if type(txt) ~= "string" or NP.IsSecret(txt) then return false end
    local myName = _G.UnitName and _G.UnitName("player")
    if type(myName) ~= "string" or NP.IsSecret(myName) or myName == "" then return false end
    local clean = txt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
    if clean == myName then return true end
    -- "Nome-Reino" ou "Nome II" (o Forever pode acrescentar sufixo ao nome na tooltip)
    local nxt = clean:sub(#myName + 1, #myName + 1)
    return clean:sub(1, #myName) == myName and (nxt == "-" or nxt == " ")
end

local function IsMyQuestID(qid)
    if type(qid) ~= "number" or NP.IsSecret(qid) or qid <= 0 then return nil end
    if QL and QL.IsOnQuest then
        local ok, onQ = pcall(QL.IsOnQuest, qid)
        if ok and not NP.IsSecret(onQ) then return onQ == true end
    end
    return nil
end

-- Tipo do objetivo pelo diário (monster = matar, item = drop); o texto da tooltip
-- em pt-BR não traz "morto", então a palavra-chave sozinha classificava tudo como item.
local OBJ_KIND = { monster = "kill", item = "item" }
local objCache, objCacheAt = nil, -10
local function ObjKey(txt)
    return (txt:gsub("%d+%s*/%s*%d+", ""):gsub("[%s:%-%.]", ""):lower())
end
local function AddObjectives(map, qid)
    if type(qid) ~= "number" or qid <= 0 or not (QL and QL.GetQuestObjectives) then return end
    local ok, objs = pcall(QL.GetQuestObjectives, qid)
    if not ok or type(objs) ~= "table" then return end
    for _, o in ipairs(objs) do
        if type(o) == "table" and type(o.text) == "string" and not NP.IsSecret(o.text)
            and type(o.type) == "string" and not NP.IsSecret(o.type) then
            map[ObjKey(o.text)] = OBJ_KIND[o.type] or map[ObjKey(o.text)]
            -- texto exato (com o meu progresso): prova que o objetivo da tooltip é meu
            map.exact[(o.text:gsub("%s+", " "))] = true
        end
    end
end
local function ObjectiveKind(txt)
    local now = _G.GetTime and _G.GetTime() or 0
    if not objCache or now - objCacheAt > 2 then
        objCache, objCacheAt = { exact = {} }, now
        local n = QL and QL.GetNumQuestLogEntries and select(2, pcall(QL.GetNumQuestLogEntries))
        if type(n) == "number" and QL.GetInfo then
            for i = 1, n do
                local ok, info = pcall(QL.GetInfo, i)
                if ok and type(info) == "table" and not info.isHeader then AddObjectives(objCache, info.questID) end
            end
        elseif _G.GetNumQuestLogEntries and _G.GetQuestLogTitle then
            for i = 1, (_G.GetNumQuestLogEntries()) or 0 do
                local _, _, _, isHeader, _, _, _, qid = _G.GetQuestLogTitle(i)
                if not isHeader then AddObjectives(objCache, qid) end
            end
        end
    end
    return objCache[ObjKey(txt)], objCache.exact[(txt:gsub("%s+", " "))] == true
end

local function ReadTooltipQuests(unit)
    if not (TI and TI.GetUnit) then return false, nil, nil, false end
    local ok, data = pcall(TI.GetUnit, unit)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return false, nil, nil, false end
    if _G.TooltipUtil and _G.TooltipUtil.SurfaceArgs then pcall(_G.TooltipUtil.SurfaceArgs, data) end
    local related, progText, qKind, sawQuestLine = false, nil, nil, false
    local foreignSection = false
    for _, line in ipairs(data.lines) do
        if type(line) == "table" then
            local t = line.type
            if not NP.IsSecret(t) then
                if t == QUEST_PLAYER_LINE then
                    sawQuestLine = true
                    foreignSection = not IsMyName(line.leftText)
                elseif t == QUEST_TITLE_LINE then
                    sawQuestLine = true
                    local mine = IsMyQuestID(line.id or line.questID)
                    if mine ~= nil then foreignSection = not mine end
                elseif t == QUEST_OBJ_LINE then
                    sawQuestLine = true
                    local mine = IsMyQuestID(line.id or line.questID)
                    local allowed = (mine ~= nil) and mine or (not foreignSection)
                    local lt = line.leftText
                    if not allowed and mine == nil and type(lt) == "string" and not NP.IsSecret(lt) then
                        allowed = select(2, ObjectiveKind(lt)) -- texto idêntico ao do meu diário
                    end
                    local done = line.completed
                    if allowed and not NP.IsSecret(done) and not done then
                        related = true
                        local txt = line.leftText
                        if type(txt) == "string" and not NP.IsSecret(txt) then
                            local cur, tot = txt:match("(%d+)%s*/%s*(%d+)")
                            if cur and tot and tonumber(cur) < tonumber(tot) then
                                progText = cur .. "/" .. tot
                            end
                            local low = txt:lower()
                            local k = ObjectiveKind(txt)
                            if k then
                                qKind = qKind or k
                            elseif low:find("slain") or low:find("mort") or low:find("abatid") or low:find("killed") then
                                qKind = qKind or "kill"
                            else
                                qKind = qKind or "item"
                            end
                        end
                    end
                end
            end
        end
    end
    return related, progText, qKind, sawQuestLine
end

function NP.IsMyQuestUnit(unit)
    if not unit or NP.inInstance then return false, nil, nil end
    if QuestieOn() then
        local qid = NP.NpcID and NP.NpcID(unit)
        local qdb = _G.QuestieDB
        local qpl = _G.QuestiePlayer
        if qid and qdb and qpl and type(qpl.currentQuestlog) == "table" and qdb.GetNPC then
            local ok, npc = pcall(qdb.GetNPC, qid)
            if ok and type(npc) == "table" and type(npc.questStarts) == "table" then
                for _, questId in ipairs(npc.questStarts) do
                    if qpl.currentQuestlog[questId] then return true, nil, "default" end
                end
            end
            if ok and type(npc) == "table" and type(npc.questEnds) == "table" then
                for _, questId in ipairs(npc.questEnds) do
                    if qpl.currentQuestlog[questId] then return true, nil, "default" end
                end
            end
        end
    end
    local tipRel, prog, kind, sawQuestLine = ReadTooltipQuests(unit)
    if tipRel then return true, prog, kind end
    if sawQuestLine then return false, nil, nil end
    local related = false
    if QL and QL.UnitIsRelatedToActiveQuest then
        local ok, v = pcall(QL.UnitIsRelatedToActiveQuest, unit)
        if ok and not NP.IsSecret(v) and v then related = true end
    end
    return related, prog, kind
end

function NP.QuestKind(unit)
    local _, _, kind = NP.IsMyQuestUnit(unit)
    return kind or "default"
end

-- Eventos de atualização de missões e utilidade de NPCs
local qEvents = _G.CreateFrame("Frame")
for _, e in ipairs({
    "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "MERCHANT_SHOW", "TAXIMAP_OPENED",
}) do
    Azaath.SafeRegister(qEvents, e)
end

local questPending = false
local function RefreshAllQuests()
    if questPending then return end
    questPending = true
    _G.C_Timer.After(0.2, function()
        questPending = false
        for _, f in pairs(NP.ActivePlates) do
            if f.active then
                local q, prog, kind = NP.IsMyQuestUnit(f.unit)
                f.isQuest, f.questText, f.questKind = q, prog, kind
                if NP.UpdateQuestIcon then NP.UpdateQuestIcon(f) end
                if NP.UpdateServiceIcon then NP.UpdateServiceIcon(f) end
                if NP.UpdateHealthColor then NP.UpdateHealthColor(f) end
            end
        end
    end)
end

qEvents:SetScript("OnEvent", function(_, event)
    if not NP.db then return end
    if event == "QUEST_LOG_UPDATE" or event == "UNIT_QUEST_LOG_CHANGED" then
        RefreshAllQuests()
    elseif event == "MERCHANT_SHOW" then
        local g = GetInteractingNPCGUID(true)
        if g then
            local rep = _G.CanMerchantRepair and _G.CanMerchantRepair()
            NP.utilityCache[g] = { type = rep and "repair" or "vendor", icon = rep and NP.UTILITY_ICONS.repair or NP.UTILITY_ICONS.vendor }
            RefreshAllQuests()
        end
    elseif event == "TAXIMAP_OPENED" then
        local g = GetInteractingNPCGUID(true)
        if g then
            NP.utilityCache[g] = { type = "flight", icon = NP.UTILITY_ICONS.flight }
            RefreshAllQuests()
        end
    end
end)
