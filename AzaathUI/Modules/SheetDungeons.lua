--[[----------------------------------------------------------------------------
    AzaathUI - Modules/SheetDungeons.lua
    Aba "Masmorras" do Santuário: catálogo, herói e espólio numa página só.
      * Barra: busca (masmorra/chefe/item), filtros e "Minha lista".
      * Catálogo: 11 locais com a arte da masmorra no cartão, nível, chefes e missões.
      * Herói: arte cobrindo o painel inteiro, nome, local, ficha, ações e o rail de chefes.
      * Espólio: cartões com qualidade, tipo, iLvl e % de queda em anel; MISSÕES na mesma aba.
    Dados: Data/Quests/Dungeons.lua (OneForAll) e DungeonQuests.lua (Dungeon Master).
    Arte: Media/Sheet/DungeonArt (tools/map-extract/dungeon-art-import.py + dungeon-art-hd-pack.js).
    As peças visuais são as mesmas da aba Drops (SheetDrops expõe H, C e utilitários).
------------------------------------------------------------------------------]]

local ADDON_NAME, Azaath = ...
local M = Azaath:NewModule("SheetDungeons")

local _G = _G
local ipairs, pairs, tonumber, type, select = ipairs, pairs, tonumber, type, select
local min, max, floor, ceil, format = math.min, math.max, math.floor, math.ceil, string.format
local sort, insert = table.sort, table.insert

local ART_W, ART_H = 1920, 1080
local HERO_W, HERO_H = 1438, 500
local SHEET_MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\Sheet\\"
local ART_DIR = SHEET_MEDIA .. "DungeonArt\\"
local UF_MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\UnitFrames\\"

local LIST_ROWS = 11
local BOSS_ROWS = 4
local CARD_ROWS, CARD_COLS = 1, 3
local QUEST_ROWS = 5

local U = {
    filter = "all", query = "", dOff = 0, bOff = 0, lOff = 0, qOff = 0,
    mode = "loot", class = "ALL", onlyMine = true, onlyUp = false, favOnly = false,
    sort = "level", itemSort = "pct", fav = {},
}
local catalog, byKey
local SD, H, C, QC
local SUB = { 0.76, 0.84, 0.89 }
local F -- fontes (preenchidas em BuildPage)

-- No cliente, um gradiente so aparece se a textura tiver uma base (branca) por baixo.
local function Grad(tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
    tex:SetColorTexture(1, 1, 1, 1)
    Azaath.Gradient(tex, orientation, r1, g1, b1, a1, r2, g2, b2, a2)
end

--------------------------------------------------------------------------------
-- Classes: o que cada uma pode usar (armadura = classe 4, arma = classe 2 do item)
--------------------------------------------------------------------------------
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local function ClassSet(s)
    local t = {}
    for c in s:gmatch("%u+") do t[c] = true end
    return t
end
local ARMOR = {
    [2] = ClassSet("WARRIOR PALADIN HUNTER ROGUE SHAMAN DRUID DEATHKNIGHT"),       -- couro
    [3] = ClassSet("WARRIOR PALADIN HUNTER SHAMAN DEATHKNIGHT"),                   -- malha
    [4] = ClassSet("WARRIOR PALADIN DEATHKNIGHT"),                                 -- placa
    [6] = ClassSet("WARRIOR PALADIN SHAMAN"),                                      -- escudo
    [7] = ClassSet("PALADIN"), [8] = ClassSet("DRUID"), [9] = ClassSet("SHAMAN"), -- libra, ídolo, totem
    [10] = ClassSet("DEATHKNIGHT"),                                                -- selo
}
local WEAPON = {
    [0]  = ClassSet("WARRIOR PALADIN HUNTER SHAMAN DEATHKNIGHT"),                  -- machado 1M
    [1]  = ClassSet("WARRIOR PALADIN HUNTER SHAMAN DEATHKNIGHT"),                  -- machado 2M
    [2]  = ClassSet("WARRIOR HUNTER ROGUE"),                                       -- arco
    [3]  = ClassSet("WARRIOR HUNTER ROGUE"),                                       -- arma de fogo
    [4]  = ClassSet("WARRIOR PALADIN ROGUE PRIEST SHAMAN DRUID DEATHKNIGHT"),      -- maça 1M
    [5]  = ClassSet("WARRIOR PALADIN SHAMAN DRUID DEATHKNIGHT"),                   -- maça 2M
    [6]  = ClassSet("WARRIOR PALADIN HUNTER DEATHKNIGHT"),                         -- arma de haste
    [7]  = ClassSet("WARRIOR PALADIN HUNTER ROGUE MAGE WARLOCK DEATHKNIGHT"),      -- espada 1M
    [8]  = ClassSet("WARRIOR PALADIN HUNTER DEATHKNIGHT"),                         -- espada 2M
    [10] = ClassSet("WARRIOR HUNTER PRIEST SHAMAN MAGE WARLOCK DRUID"),            -- cajado
    [13] = ClassSet("WARRIOR HUNTER ROGUE SHAMAN DRUID"),                          -- arma de punho
    [15] = ClassSet("WARRIOR HUNTER ROGUE PRIEST SHAMAN MAGE WARLOCK DRUID"),      -- adaga
    [16] = ClassSet("WARRIOR HUNTER ROGUE"),                                       -- arremesso
    [18] = ClassSet("WARRIOR HUNTER ROGUE"),                                       -- besta
    [19] = ClassSet("PRIEST MAGE WARLOCK"),                                        -- varinha
}

-- linha "Classes: X, Y" do item (tier, tomos): lida da dica do cliente, guardada por item
local allowedCache, allowedPat = {}, nil
local function AllowedClasses(id)
    local c = allowedCache[id]
    if c ~= nil then return c or nil end
    local TI, fmt = _G.C_TooltipInfo, _G.ITEM_CLASSES_ALLOWED
    if not (TI and TI.GetItemByID and type(fmt) == "string") then return nil end
    if not allowedPat then
        local esc = fmt:gsub("([%%%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
        allowedPat = "^" .. esc:gsub("%%%%s", "(.+)") .. "$"
    end
    local ok, data = pcall(TI.GetItemByID, id)
    if not (ok and type(data) == "table" and type(data.lines) == "table" and #data.lines > 1) then return nil end
    local found = false
    for _, line in ipairs(data.lines) do
        local txt = line.leftText
        if type(txt) == "string" and not Azaath.IsSecret(txt) then
            local names = txt:match(allowedPat)
            if names then
                found = {}
                for _, t in ipairs({ _G.LOCALIZED_CLASS_NAMES_MALE or {}, _G.LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
                    for cls, n in pairs(t) do
                        if names:find(n, 1, true) then found[cls] = true end
                    end
                end
                break
            end
        end
    end
    allowedCache[id] = found
    return found or nil
end

local function Usable(id, class)
    if not class or class == "ALL" then return true end
    local get = (_G.C_Item and _G.C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    if get then
        local _, _, _, equipLoc, _, classID, subID = get(id)
        local rule
        if classID == 4 and equipLoc ~= "INVTYPE_CLOAK" then rule = ARMOR[subID]
        elseif classID == 2 then rule = WEAPON[subID] end
        if rule and not rule[class] then return false end
    end
    local allowed = AllowedClasses(id)
    return not (allowed and not allowed[class])
end

local function ClassName(class)
    if class == "ALL" then return Azaath.L("Todas as classes", "All classes") end
    local t = _G.LOCALIZED_CLASS_NAMES_MALE
    return t and t[class] or class
end

--------------------------------------------------------------------------------
-- Missões das masmorras (Data/Quests/DungeonQuests.lua)
--------------------------------------------------------------------------------
local quests, questsByDungeon -- quests[id] = { id, name, level, ... }; questsByDungeon[nome] = { ids finais }

local function QNum(f, i) return tonumber(f[i] or "") end
local function QStr(f, i) local v = f[i]; return v and v ~= "" and v or nil end
local function QIds(f, i)
    local t = {}
    for x in (f[i] or ""):gmatch("%d+") do t[#t + 1] = tonumber(x) end
    return #t > 0 and t or nil
end

local function EnsureQuests()
    if quests then return end
    quests, questsByDungeon = {}, {}
    local raw = Azaath.DungeonQuestsRaw
    if type(raw) ~= "string" then return end
    for line in raw:gmatch("[^\r\n]+") do
        local f = {}
        for v in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = v end
        if f[1] == "D" then
            questsByDungeon[f[2]] = QIds(f, 3) or {}
        elseif f[1] == "Q" then
            local id = tonumber(f[2])
            quests[id] = {
                id = id, name = f[3], level = QNum(f, 4), minLevel = QNum(f, 5), faction = QStr(f, 6), prev = QNum(f, 7),
                flags = f[8] or "", npc = QStr(f, 9), npcID = QNum(f, 10), map = QNum(f, 11), x = QNum(f, 12), y = QNum(f, 13),
                ender = QStr(f, 14), emap = QNum(f, 15), ex = QNum(f, 16), ey = QNum(f, 17), classes = QStr(f, 18),
                choices = QIds(f, 19), rewards = QIds(f, 20), item = QNum(f, 21), alt = QNum(f, 22),
                objective = QStr(f, 23), tip = QStr(f, 24),
                namePt = QStr(f, 25), npcPt = QStr(f, 26), enderPt = QStr(f, 27), objPt = QStr(f, 28), tipPt = QStr(f, 29),
            }
        end
    end
    Azaath.DungeonQuestsRaw = nil
end

local function QCall(fn, ...)
    if not fn then return nil end
    local ok, r = pcall(fn, ...)
    if ok and not Azaath.IsSecret(r) then return r end
end

local function QDone(q)
    local CQ = _G.C_QuestLog
    if not CQ then return false end
    return QCall(CQ.IsQuestFlaggedCompleted, q.id) or (q.alt and QCall(CQ.IsQuestFlaggedCompleted, q.alt)) or false
end

local function QInLog(q)
    local CQ = _G.C_QuestLog
    if not CQ then return nil end
    if QCall(CQ.IsOnQuest, q.id) then return q.id end
    if q.alt and QCall(CQ.IsOnQuest, q.alt) then return q.alt end
end

local function QTitle(q, pt)
    local CQ = _G.C_QuestLog
    if pt and q.namePt then return q.namePt end
    if pt and CQ then
        local t = QCall(CQ.GetTitleForQuestID, q.id)
        if type(t) == "string" and t ~= "" then return t end
        QCall(CQ.RequestLoadQuestByID, q.id)
    end
    return q.name or (Azaath.L("Missão #", "Quest #") .. q.id)
end

-- textos no idioma escolhido (pt quando houver tradução; senão o original em inglês)
local function QNpc(q, pt) return pt and q.npcPt or q.npc end
local function QEnder(q, pt) return pt and q.enderPt or q.ender end
local function QObjective(q, pt)
    local t = pt and q.objPt or q.objective
    if t and t:find("{", 1, true) then
        t = t:gsub("{nome}", UnitName("player") or ""):gsub("{classe}", UnitClass("player") or ""):gsub("{raça}", UnitRace("player") or "")
    end
    return t
end
local function QTip(q, pt) return pt and q.tipPt or q.tip end

local mapNames = {}
local function MapName(map)
    if not map then return nil end
    if mapNames[map] == nil then
        local info = _G.C_Map and QCall(_G.C_Map.GetMapInfo, map)
        mapNames[map] = info and info.name or false
    end
    return mapNames[map] or nil
end

-- estado de uma missão final da masmorra: etapa atual da cadeia, situação e grupo
local QSTATE = {
    ready = { "ENTREGAR",   { 1.00, 0.82, 0.30 }, 1, "Interface\\GossipFrame\\ActiveQuestIcon",   en = "TURN IN" },
    log   = { "NO DIÁRIO",  { 0.55, 0.88, 1.00 }, 2, "Interface\\GossipFrame\\IncompleteQuestIcon", en = "IN LOG" },
    avail = { "DISPONÍVEL", { 0.93, 0.90, 0.83 }, 3, "Interface\\GossipFrame\\AvailableQuestIcon", en = "AVAILABLE" },
    low   = { "NÍVEL %d",   { 0.95, 0.42, 0.36 }, 4, "Interface\\GossipFrame\\AvailableQuestIcon", en = "LEVEL %d" },
    done  = { "CONCLUÍDA",  { 0.45, 0.86, 0.45 }, 5, "Interface\\RaidFrame\\ReadyCheck-Ready",     en = "COMPLETED" },
}
local function QStateLabel(st) return Azaath.IsPT() and st[1] or st.en end

local function QuestView(q, ctx)
    local chain, s, guard = {}, q, 0
    while s and guard < 40 do
        table.insert(chain, 1, s)
        s = s.prev and quests[s.prev]
        guard = guard + 1
    end
    local v = { q = q, chain = chain, step = #chain }
    if QDone(q) then
        v.state, v.cur = "done", q
    else
        for i, st in ipairs(chain) do
            if not QDone(st) then v.cur, v.step = st, i break end
        end
        v.cur = v.cur or q
        local logID = QInLog(v.cur)
        if logID then
            v.logID = logID
            v.state = QCall(_G.C_QuestLog.IsComplete, logID) and "ready" or "log"
        elseif (v.cur.minLevel or 0) > ctx.level then
            v.state = "low"
        else
            v.state = "avail"
        end
    end
    v.classOk = not q.classes or q.classes:find(ctx.class, 1, true) ~= nil
    v.party = 0
    if v.state ~= "done" and _G.C_QuestLog and _G.C_QuestLog.IsUnitOnQuest then
        for i = 1, 4 do
            local unit = "party" .. i
            if UnitExists(unit) and QCall(_G.C_QuestLog.IsUnitOnQuest, unit, v.logID or v.cur.id) then v.party = v.party + 1 end
        end
    end
    return v
end

local function DungeonQuests(d)
    EnsureQuests()
    local out = {}
    if not d then return out end
    local ids = questsByDungeon[d.name] or {}
    local fac = (UnitFactionGroup("player") or ""):sub(1, 1)
    local ctx = { level = UnitLevel("player") or 1, class = select(2, UnitClass("player")) or "" }
    for _, id in ipairs(ids) do
        local q = quests[id]
        if q and (not q.faction or q.faction == fac) then out[#out + 1] = QuestView(q, ctx) end
    end
    table.sort(out, function(a, b)
        if a.classOk ~= b.classOk then return a.classOk end
        local sa, sb = QSTATE[a.state][3], QSTATE[b.state][3]
        if sa ~= sb then return sa < sb end
        local la, lb = a.q.level or 0, b.q.level or 0
        if la ~= lb then return la < lb end
        return a.q.id < b.q.id
    end)
    return out
end

local function QuestCount(d)
    EnsureQuests()
    local ids = d and questsByDungeon[d.name]
    if not ids then return 0 end
    local fac, n = (UnitFactionGroup("player") or ""):sub(1, 1), 0
    for _, id in ipairs(ids) do
        local q = quests[id]
        if q and (not q.faction or q.faction == fac) then n = n + 1 end
    end
    return n
end

--------------------------------------------------------------------------------
-- Dados
--------------------------------------------------------------------------------
local FOLD = {
    ["á"]="a", ["à"]="a", ["â"]="a", ["ã"]="a", ["ä"]="a",
    ["Á"]="a", ["À"]="a", ["Â"]="a", ["Ã"]="a", ["Ä"]="a",
    ["é"]="e", ["è"]="e", ["ê"]="e", ["ë"]="e",
    ["É"]="e", ["È"]="e", ["Ê"]="e", ["Ë"]="e",
    ["í"]="i", ["ì"]="i", ["î"]="i", ["ï"]="i",
    ["Í"]="i", ["Ì"]="i", ["Î"]="i", ["Ï"]="i",
    ["ó"]="o", ["ò"]="o", ["ô"]="o", ["õ"]="o", ["ö"]="o",
    ["Ó"]="o", ["Ò"]="o", ["Ô"]="o", ["Õ"]="o", ["Ö"]="o",
    ["ú"]="u", ["ù"]="u", ["û"]="u", ["ü"]="u",
    ["Ú"]="u", ["Ù"]="u", ["Û"]="u", ["Ü"]="u",
    ["ç"]="c", ["Ç"]="c",
}
local function Norm(s)
    s = (s or ""):gsub("[\194-\244][\128-\191]*", FOLD):lower()
    return (s:gsub("[%c%p]", " "))
end

local function AreaName(area)
    if area and area > 0 and _G.C_Map and _G.C_Map.GetAreaInfo then
        local ok, name = pcall(_G.C_Map.GetAreaInfo, area)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
end

local function EnsureCatalog()
    if catalog then return end
    catalog, byKey = {}, {}
    local raw = Azaath.DungeonCatalogRaw
    if type(raw) ~= "string" then return end
    local cur
    for line in raw:gmatch("[^\r\n]+") do
        local f = {}
        for v in (line .. "\t"):gmatch("([^\t]*)\t") do f[#f + 1] = v end
        local kind, a, b, c, d, e, g = f[1], f[2] or "", f[3] or "", f[4] or "", f[5] or "", f[6] or "", f[7] or ""
        if kind == "D" then
            local area = tonumber(e) or 0
            local pt = f[8] or ""
            cur = {
                name = a, pt = pt ~= "" and pt or nil, locPt = (f[9] or "") ~= "" and f[9] or nil, level = b, location = c, raid = d == "1", area = area,
                bosses = {}, artKind = g:match("^(%a+)"), artFid = tonumber(g:match("(%d+)$")),
            }
            cur.search = Norm((cur.pt or "") .. " " .. (AreaName(area) or "") .. " " .. a .. " " .. c .. " " .. (f[9] or ""))
            catalog[#catalog + 1] = cur
        elseif kind == "B" and cur then
            local pt = f[6] or ""
            local boss = { key = a, name = b, pt = pt ~= "" and pt or nil, items = {}, dungeon = cur, display = tonumber(d) or 0 }
            for id, pct in c:gmatch("(%d+):([%d%.]+)") do
                boss.items[#boss.items + 1] = { id = tonumber(id), pct = tonumber(pct) or 0 }
            end
            table.sort(boss.items, function(x, y) return x.pct > y.pct end)
            cur.bosses[#cur.bosses + 1] = boss
            boss.index = #cur.bosses
            byKey[a] = byKey[a] or boss
        end
    end
    Azaath.DungeonCatalogRaw = nil
    -- masmorras primeiro (pela faixa de nível), raides no fim
    local function lvl(d) return tonumber((d.level or ""):match("^(%d+)")) or 99 end
    table.sort(catalog, function(x, y)
        if x.raid ~= y.raid then return not x.raid end
        if lvl(x) ~= lvl(y) then return lvl(x) < lvl(y) end
        return x.name < y.name
    end)
end

-- Nome no idioma escolhido nas configurações do Azaath (Português/Inglês; padrão = idioma do cliente).
-- Em português: tradução do catálogo, senão o nome da zona dado pelo cliente, senão o original.
local function IsPt()
    return Azaath.IsPT()
end

local function DName(d)
    if not d then return "" end
    if IsPt() then return d.pt or AreaName(d.area) or d.name end
    return d.name
end

local function BName(b)
    if not b then return "" end
    return IsPt() and b.pt or b.name
end

-- local da masmorra no idioma escolhido; a vírgula vira traço (a fonte do texto não tem vírgula)
local function DLoc(d)
    local loc = (IsPt() and d.locPt) or d.location
    if not loc or loc == "" then return "?" end
    return (loc:gsub(",", " -"))
end

function M:HasBoss(key)
    EnsureCatalog()
    return key and byKey[key] ~= nil
end

-- busca tambem por chefe e por item (indice montado na primeira busca da masmorra)
local function ExtraMatch(d, q)
    if q == "" then return false end
    if not d._extra then
        local t, idr = {}, Azaath:GetModule("ItemDrops")
        for _, b in ipairs(d.bosses) do
            t[#t + 1] = Norm(BName(b))
            for _, it in ipairs(b.items) do
                local e = idr and idr:GetItem(it.id)
                if e and e.name then t[#t + 1] = Norm(e.name) end
            end
        end
        d._extra = table.concat(t, " ")
    end
    return d._extra:find(q, 1, true) ~= nil
end

local function Filtered()
    EnsureCatalog()
    local out, q = {}, Norm(U.query)
    for _, d in ipairs(catalog) do
        local okF = U.filter == "all" or (U.filter == "raid") == d.raid
        if okF and (q == "" or d.search:find(q, 1, true) or ExtraMatch(d, q)) then out[#out + 1] = d end
    end
    return out
end

function M:GetMobileData()
    EnsureCatalog()
    return {
        Filtered = Filtered, DName = DName, BName = BName, DLoc = DLoc,
        DungeonQuests = DungeonQuests, QTitle = QTitle, QObjective = QObjective,
        QNpc = QNpc, QEnder = QEnder, QTip = QTip, QSTATE = QSTATE,
        GetFilter = function() return U.filter end,
        SetFilter = function(v) U.filter = v end,
        GetQuery = function() return U.query end,
        SetQuery = function(v) U.query = v end,
    }
end

local T_DONE = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t "
local T_NOW = "|TInterface\\RaidFrame\\ReadyCheck-Waiting:14:14|t "

local function ItemList(ids)
    local CI, names = _G.C_Item, {}
    for _, id in ipairs(ids) do
        local n = CI and QCall(CI.GetItemNameByID, id)
        if not n and CI then QCall(CI.RequestLoadItemDataByID, id) end
        local q = CI and QCall(CI.GetItemQualityByID, id)
        local col = q and _G.ITEM_QUALITY_COLORS and _G.ITEM_QUALITY_COLORS[q]
        names[#names + 1] = (col and col.hex or "|cffffffff") .. (n or ("Item #" .. id)) .. "|r"
    end
    return table.concat(names, ", ")
end

local function PartyNames(questID)
    local out = {}
    if not (_G.C_QuestLog and _G.C_QuestLog.IsUnitOnQuest) then return out end
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists(unit) and QCall(_G.C_QuestLog.IsUnitOnQuest, unit, questID) then
            local n = UnitName(unit)
            if n and not Azaath.IsSecret(n) then out[#out + 1] = n end
        end
    end
    return out
end

function M.QuestTooltip(owner, v)
    local pt, q, cur = IsPt(), v.q, v.cur
    local st = QSTATE[v.state]
    local stLab = QStateLabel(st)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(QTitle(q, pt), 1, 0.82, 0.3)
    GameTooltip:AddLine(format(pt and "Nível %s%s  ·  %s" or "Level %s%s  ·  %s", q.level or "?", q.minLevel and format(pt and " (mín. %d)" or " (min. %d)", q.minLevel) or "",
        v.state == "low" and format(stLab, cur.minLevel or 0) or stLab), st[2][1], st[2][2], st[2][3])
    if q.objective then GameTooltip:AddLine(QObjective(q, pt), 0.85, 0.85, 0.85, true) end
    if q.tip then GameTooltip:AddLine((pt and "Dica: " or "Tip: ") .. QTip(q, pt), 0.55, 0.88, 1, true) end
    local tags = {}
    if q.flags:find("b", 1, true) then tags[#tags + 1] = pt and "introdutória" or "breadcrumb" end
    if q.flags:find("o", 1, true) then tags[#tags + 1] = pt and "opcional" or "optional" end
    if q.flags:find("r", 1, true) then tags[#tags + 1] = pt and "repetível" or "repeatable" end
    if q.flags:find("f", 1, true) then tags[#tags + 1] = pt and "nova do Forever" or "Forever new" end
    if #tags > 0 then GameTooltip:AddLine((pt and "Missão " or "Quest ") .. table.concat(tags, ", "), 0.6, 0.6, 0.6) end
    if #v.chain > 1 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(format(pt and "CADEIA  (%d etapas)" or "CHAIN  (%d steps)", #v.chain), 0.79, 0.66, 0.42)
        for _, s in ipairs(v.chain) do
            local done = QDone(s)
            local mark = done and T_DONE or (s == cur and v.state ~= "done" and T_NOW or "      ")
            local who = s.npc and ("  |cff8a8a8a" .. QNpc(s, pt) .. "|r") or (s.flags:find("i", 1, true) and (pt and "  |cff8a8a8adentro|r" or "  |cff8a8a8ainside|r") or "")
            if done then
                GameTooltip:AddLine(mark .. QTitle(s, pt) .. who, 0.50, 0.78, 0.50)
            else
                GameTooltip:AddLine(mark .. QTitle(s, pt) .. who, 0.93, 0.90, 0.83)
            end
        end
    end
    if v.state ~= "done" then
        GameTooltip:AddLine(" ")
        if cur.npc then
            GameTooltip:AddDoubleLine(pt and "Pegar com" or "Accept from", QNpc(cur, pt) .. (MapName(cur.map) and ("  (" .. MapName(cur.map) .. ")") or ""), 0.6, 0.6, 0.6, 1, 1, 1)
        elseif cur.flags:find("i", 1, true) then
            GameTooltip:AddDoubleLine(pt and "Começa" or "Starts", pt and "dentro da masmorra" or "inside the dungeon", 0.6, 0.6, 0.6, 1, 1, 1)
        elseif cur.item then
            GameTooltip:AddDoubleLine(pt and "Começa com" or "Starts from", ItemList({ cur.item }), 0.6, 0.6, 0.6, 1, 1, 1)
        end
        if cur.ender then
            GameTooltip:AddDoubleLine(pt and "Entregar a" or "Turn in to", QEnder(cur, pt) .. (MapName(cur.emap) and ("  (" .. MapName(cur.emap) .. ")") or ""), 0.6, 0.6, 0.6, 1, 1, 1)
        end
    end
    if q.choices or q.rewards then
        GameTooltip:AddLine(" ")
        if q.choices then GameTooltip:AddLine((pt and "Escolha uma: " or "Choose one: ") .. ItemList(q.choices), 0.8, 0.8, 0.8, true) end
        if q.rewards then GameTooltip:AddLine((pt and "Recebe: " or "Reward: ") .. ItemList(q.rewards), 0.8, 0.8, 0.8, true) end
    end
    local party = v.state ~= "done" and PartyNames(v.logID or cur.id) or {}
    if #party > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine((pt and "Do grupo nesta missão: " or "Party on this quest: ") .. table.concat(party, ", "), 0.55, 0.88, 1, true)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(pt and "Clique: pin fixo no mapa   ·   Shift + clique: link no chat" or "Click: pin on map   ·   Shift + click: link in chat", 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

-- onde ir: quem entrega (missão no diário) ou quem dá a etapa atual; nil sem posição conhecida
function M.QuestTarget(v)
    local pt, cur = IsPt(), v.cur
    if v.state == "done" then return end
    if (v.state == "log" or v.state == "ready") and cur.emap and cur.ex and cur.ey then
        return cur.emap, cur.ex, cur.ey, QEnder(cur, pt), true
    end
    if cur.map and cur.x and cur.y then
        return cur.map, cur.x, cur.y, QNpc(cur, pt), false
    end
end

-- pin fixo no mapa do Azaath (o mesmo do Ctrl+clique: salvo, seguido pela navegação e só some quando
-- o jogador o remove com Ctrl+clique). Sem o mapa, só o destino da navegação. -> true se fez o pin
local function PinQuest(v, map, x, y, who, turnIn)
    local pt = IsPt()
    local title = QTitle(v.cur, pt)
    local note = format("%s %s", turnIn and (pt and "Entregar a" or "Turn in to") or (pt and "Pegar com" or "Accept from"), who or "?")
    local wm = Azaath:GetModule("WorldMap")
    if wm and wm.api and wm.api.AddUserPin and wm.db then
        wm.api.AddUserPin(map, x, y, title, note)
        return true
    end
    local qn = Azaath:GetModule("QuestNav")
    if qn and qn.SetCustomWaypoint then qn:SetCustomWaypoint(map, x, y, title .. " - " .. note) end
end

-- leva ao mapa do Azaath: fecha a ficha, abre o mapa no ponto e deixa o pin fixo (com navegação)
function M.QuestOnMap(v)
    local map, x, y, who, turnIn = M.QuestTarget(v)
    if not (map and x and y) then return end
    SD.PlayClick()
    local sheet = Azaath:GetModule("Sheet")
    if sheet and sheet.Close then sheet:Close() end
    local wm = Azaath:GetModule("WorldMap")
    if wm and wm.Open then wm:Open(map) end
    PinQuest(v, map, x, y, who, turnIn)
    if wm and wm.api and wm.api.FocusMapXY then wm.api.FocusMapXY(map, x, y) end
end

function M.QuestClick(v)
    local pt, cur = IsPt(), v.cur
    if _G.IsModifiedClick and _G.IsModifiedClick("CHATLINK") then
        local link = format("|cffffff00|Hquest:%d:%d|h[%s]|h|r", v.q.id, v.q.level or 0, QTitle(v.q, pt))
        if _G.ChatEdit_InsertLink then _G.ChatEdit_InsertLink(link) end
        return
    end
    local map, x, y, who, turnIn = M.QuestTarget(v)
    if not (map and x and y) then
        Azaath:Print(pt and "Sem posição conhecida para \"%s\"" or "No known location for \"%s\"", QTitle(cur, pt))
        return
    end
    SD.PlayClick()
    local pinned = PinQuest(v, map, x, y, who, turnIn)
    Azaath:Print("%s: %s  (%s)", pinned and (pt and "Pin fixo no mapa" or "Pinned on map") or (pt and "Marcado no mapa" or "Marked on map"), who or QTitle(cur, pt), MapName(map) or "?")
end


--------------------------------------------------------------------------------
-- Arte das masmorras (Media/Sheet/DungeonArt, 2048x1024, 2:1)
--------------------------------------------------------------------------------
local ART_KEYS = {
    alcazprison = true, barrowdeeps = true, blackfathomdeeps = true, blackmawhold = true,
    blackrockdepths = true, blackrockspire = true, cityofdalaran = true, deadmines = true,
    diremaul = true, drownedcity = true, excavationsitewetlands = true, gnomeregan = true,
    hallofthanes = true, hyjalpast = true, kroldokstronghold = true, maraudon = true,
    onyxia = true, ragefirechasm = true, razorfendowns = true, razorfenkraul = true,
    ruinsoflordaeron = true, scarletmonastery = true, scholomance = true, shadowfangkeep = true,
    shapersterrace = true, stratholme = true, sunkentemple = true, thestockade = true,
    uldaman = true, wailingcaverns = true, zulfarrak = true,
}
local SLUG_ALIAS = {
    { "^scarletmonastery", "scarletmonastery" }, { "^diremaul", "diremaul" },
    { "blackrockspire$", "blackrockspire" }, { "^templeofatalhakkar$", "sunkentemple" },
    { "^stockade$", "thestockade" }, { "^onyxiaslair$", "onyxia" }, { "^hyjalsummit$", "hyjalpast" },
}
local function ArtSlug(name)
    local k = tostring(name or ""):lower():gsub("^the ", ""):gsub("[^a-z0-9]", "")
    for _, a in ipairs(SLUG_ALIAS) do
        if k:find(a[1]) then k = a[2] break end
    end
    return k
end

local function ArtPath(d)
    local k = d and ArtSlug(d.name)
    if k and ART_KEYS[k] then return ART_DIR .. k end
    return ART_DIR .. "default"
end

local ART_SRC_W, ART_SRC_H = 2048, 1024
-- recorta a arte (2:1) na proporção w:h, pelo centro (anchorY escolhe a faixa vertical)
local function SetArt(tex, d, w, h, anchorY)
    if not (tex and d) then return end
    local want = w / h
    local src = ART_SRC_W / ART_SRC_H
    if want > src then
        local ph = (ART_SRC_W / want) / ART_SRC_H
        local v0 = (1 - ph) * (anchorY or 0.5)
        tex:SetTexCoord(0, 1, v0, v0 + ph)
    else
        local pw = (ART_SRC_H * want) / ART_SRC_W
        local u0 = (1 - pw) / 2
        tex:SetTexCoord(u0, u0 + pw, 0, 1)
    end
    tex:SetTexture(ArtPath(d))
end

-- herói: arte de ponta a ponta (1438x500), faixa horizontal um pouco abaixo do centro
local function SetArtHero(tex, d)
    if not (tex and d) then return end
    SetArt(tex, d, HERO_W, HERO_H, 0.46)
end

local function SetRing(tex, pct)
    local i = floor(max(0, min(100, pct or 0)) + 0.5)
    tex:SetTexture(SHEET_MEDIA .. "DropRing")
    tex:SetTexCoord(i / 101, (i + 1) / 101, 0, 1)
end

--------------------------------------------------------------------------------
-- Peças visuais
--------------------------------------------------------------------------------
local function PlayClick()
    if SD and SD.PlayClick then SD.PlayClick() end
end

-- ícones próprios da aba (32x32, brancos, tingidos no Lua)
local function DIcon(tex, name, size)
    tex:SetTexture(SHEET_MEDIA .. name)
    tex:SetSize(size or 16, size or 16)
    tex:SetVertexColor(1, 1, 1, 1)
    return tex
end

local function StarTex(tex, size)
    tex:SetTexture(SHEET_MEDIA .. "DStar")
    tex:SetSize(size, size)
    tex:SetVertexColor(1, 1, 1, 1)
    return tex
end

-- chevron (NavChevron 64x64): 0 = para cima, pi = para baixo, pi/2 = direita
local function Caret(parent, size, rot, col, alpha)
    local t = parent:CreateTexture(nil, "ARTWORK")
    t:SetTexture(SHEET_MEDIA .. "NavChevron")
    t:SetSize(size, size)
    t:SetRotation(rot or 0)
    t:SetVertexColor(col[1], col[2], col[3], alpha or 1)
    return t
end

-- "SALÃO DOS THANES" com a última palavra em dourado, como no conceito
local function GoldTitle(s)
    local a, b = s:match("^(.-)(%s+%S+)$")
    if a and a ~= "" then return a .. "|cffffe6ab" .. b .. "|r" end
    return s
end

-- 9-slice arredondado (atlas 256x256, margem 48, raio 32)
local ROUND_SZ, ROUND_MARGIN, ROUND_RADIUS = 256, 48, 32
local RoundMethods = {}
function RoundMethods:SetColor(r, g, b, a)
    for i = 1, 9 do self[i]:SetVertexColor(r, g, b, a or 1) end
end
function RoundMethods:SetShown(v) for i = 1, 9 do self[i]:SetShown(v) end end
function RoundMethods:Show() for i = 1, 9 do self[i]:Show() end end
function RoundMethods:Hide() for i = 1, 9 do self[i]:Hide() end end

local function Round9(f, file, w, h, radius, layer, sub)
    local s = (radius or 6) / ROUND_RADIUS
    local c = min(ROUND_MARGIN * s, w / 2 - 0.01, h / 2 - 0.01)
    if c < 1 then c = 1 end
    local u1 = ROUND_MARGIN / ROUND_SZ
    local u2 = 1 - u1
    local us = { 0, u1, u2, 1 }
    local t = setmetatable({}, { __index = RoundMethods })
    for i = 1, 9 do
        local tex = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 1)
        tex:SetTexture(SHEET_MEDIA .. file)
        local col, row = (i - 1) % 3 + 1, floor((i - 1) / 3) + 1
        tex:SetTexCoord(us[col], us[col + 1], us[row], us[row + 1])
        t[i] = tex
    end
    t[1]:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0); t[1]:SetSize(c, c)
    t[2]:SetPoint("TOPLEFT", f, "TOPLEFT", c, 0); t[2]:SetPoint("TOPRIGHT", f, "TOPRIGHT", -c, 0); t[2]:SetHeight(c)
    t[3]:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0); t[3]:SetSize(c, c)
    t[4]:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -c); t[4]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, c); t[4]:SetWidth(c)
    t[5]:SetPoint("TOPLEFT", f, "TOPLEFT", c, -c); t[5]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -c, c)
    t[6]:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -c); t[6]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, c); t[6]:SetWidth(c)
    t[7]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0); t[7]:SetSize(c, c)
    t[8]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", c, 0); t[8]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -c, 0); t[8]:SetHeight(c)
    t[9]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0); t[9]:SetSize(c, c)
    return t
end

local function RoundBox(f, w, h, radius, fill, fillA, rim, rimA, fillLayer, fillSub)
    local fillT = Round9(f, "RoundFill", w, h, radius, fillLayer or "BACKGROUND", fillSub or 1)
    fillT:SetColor(fill[1], fill[2], fill[3], fillA)
    local rimT = Round9(f, "RoundRim", w, h, radius, "BORDER", (fillSub or 1) + 1)
    rimT:SetColor(rim[1], rim[2], rim[3], rimA)
    return fillT, rimT
end

local function MaskTex(tex, file, parent)
    if not (tex and tex.AddMaskTexture and parent and parent.CreateMaskTexture) then return end
    local m = parent:CreateMaskTexture()
    if not m then return end
    m:SetTexture(SHEET_MEDIA .. file)
    m:SetAllPoints(tex)
    tex:AddMaskTexture(m)
    return m
end

local function Panel(parent, x, y, w, h)
    local p = CreateFrame("Frame", nil, parent)
    p:SetPoint("TOPLEFT", x, -y)
    p:SetSize(w, h)
    RoundBox(p, w, h, 10, { 0.030, 0.058, 0.098 }, 0.96, { 0.94, 0.78, 0.38 }, 0.30, "BACKGROUND", -8)
    return p
end

local function Btn(parent, w, h, text, gold, iconName)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    local fill = gold and { 0.34, 0.27, 0.13 } or { 0.08, 0.15, 0.24 }
    local rim = gold and { 0.96, 0.80, 0.42 } or { 0.55, 0.72, 0.85 }
    b.fill, b.rim = RoundBox(b, w, h, 6, fill, 0.98, rim, gold and 0.72 or 0.30, "BACKGROUND", 1)
    local aura = b:CreateTexture(nil, "BORDER", nil, 3)
    aura:SetTexture(UF_MEDIA .. "ClassicGlassH")
    aura:SetBlendMode("ADD")
    aura:SetPoint("TOPLEFT", 5, -3)
    aura:SetPoint("BOTTOMRIGHT", -5, 3)
    aura:SetVertexColor(gold and 1.0 or 0.45, gold and 0.85 or 0.85, gold and 0.45 or 1.0, 1)
    aura:SetAlpha(0)
    b.label = H.Txt(b, F.B, 14.5, gold and C.GOLD_HI or C.TEXT_HI, "CENTER")
    b.label:SetPoint("CENTER", 0, 0)
    b.label:SetText(text or "")
    if iconName then
        b.icon = DIcon(b:CreateTexture(nil, "ARTWORK"), iconName, 15)
        b.icon:SetPoint("LEFT", 10, 0)
        if gold then
            b.icon:SetVertexColor(C.GOLD_HI[1], C.GOLD_HI[2], C.GOLD_HI[3], 1)
        else
            b.icon:SetVertexColor(0.70, 0.88, 0.95, 1)
        end
        b.label:ClearAllPoints()
        b.label:SetPoint("CENTER", 10, 0)
    end
    local base = gold and C.GOLD_HI or C.TEXT_HI
    function b:SetHover(on)
        if on then
            self.label:SetTextColor(1, 1, 1)
            aura:SetAlpha(0.22)
        else
            self.label:SetTextColor(base[1], base[2], base[3])
            aura:SetAlpha(0)
        end
    end
    b:SetScript("OnEnter", function(self) self:SetHover(true) end)
    b:SetScript("OnLeave", function(self) self:SetHover(false) end)
    return b
end

local function Chip(parent, w, text, color)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(w, 32)
    c.fill = Round9(c, "RoundFill", w, 32, 16, "BACKGROUND", 0)
    c.fill:SetColor(0.03, 0.07, 0.11, 0.72)
    local sk = H.Skin(c, "Search", 32 / 87, "BACKGROUND", 1)
    sk:SetColor(0.30 + 0.55 * color[1], 0.30 + 0.55 * color[2], 0.30 + 0.55 * color[3], 1)
    sk:SetAlpha(0.85)
    c.label = H.Txt(c, F.B, 13.5, color, "CENTER")
    c.label:SetPoint("CENTER")
    c.label:SetText(text)
    return c
end

-- aba retangular do conceito (Espólio / Missões)
local function Tab(parent, w, h, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.fill, b.rim = RoundBox(b, w, h, 6, { 0.039, 0.078, 0.133 }, 0.86, { 0.59, 0.75, 0.86 }, 0.16, "BACKGROUND", 1)
    b.label = H.Txt(b, F.CB, 13.5, C.MUTED, "CENTER")
    b.label:SetPoint("CENTER", -9, 0)
    b.label:SetText(text)
    local cnt = CreateFrame("Frame", nil, b)
    cnt:SetSize(26, 20)
    cnt:SetPoint("LEFT", b.label, "RIGHT", 7, 0)
    cnt.fill, cnt.rim = RoundBox(cnt, 26, 20, 3, { 1, 1, 1 }, 0.06, { 1, 1, 1 }, 0.12, "BACKGROUND", 1)
    b.countBg = cnt
    b.count = H.Txt(cnt, F.B, 13, C.MUTED, "CENTER")
    b.count:SetPoint("CENTER")
    cnt:Hide()
    b.count:Hide()
    function b:SetCount(n)
        if n == nil then self.count:Hide(); self.countBg:Hide() return end
        self.count:SetText(tostring(n))
        self.count:Show(); self.countBg:Show()
    end
    function b:SetOn(on)
        if on then
            self.fill:SetColor(0.21, 0.17, 0.09, 0.95)
            self.rim:SetColor(0.94, 0.78, 0.38, 0.55)
            self.label:SetTextColor(1, 0.89, 0.65)
            self.count:SetTextColor(0.95, 0.85, 0.63)
            self.countBg.fill:SetColor(0.94, 0.78, 0.38, 0.14)
            self.countBg.rim:SetColor(0.94, 0.78, 0.38, 0.30)
        else
            self.fill:SetColor(0.039, 0.078, 0.133, 0.86)
            self.rim:SetColor(0.59, 0.75, 0.86, 0.16)
            self.label:SetTextColor(0.70, 0.78, 0.84)
            self.count:SetTextColor(0.62, 0.70, 0.76)
            self.countBg.fill:SetColor(1, 1, 1, 0.06)
            self.countBg.rim:SetColor(1, 1, 1, 0.12)
        end
    end
    return b
end

--------------------------------------------------------------------------------
-- Retrato do chefe e meta do item
--------------------------------------------------------------------------------
local function SetPortrait(medal, boss)
    local tex = medal.icon
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tex:SetVertexColor(1, 1, 1)
    if boss and boss.display and boss.display > 0 and _G.SetPortraitTextureFromCreatureDisplayID then
        if pcall(_G.SetPortraitTextureFromCreatureDisplayID, tex, boss.display) then return end
    end
    H.SkillIconTex(tex, boss and boss.key and boss.key:match("^t") and "axe" or "great", 14)
    tex:SetVertexColor(C.GOLD[1], C.GOLD[2], C.GOLD[3])
end

local function ItemInfo(id)
    local idr = Azaath:GetModule("ItemDrops")
    local e = idr and idr:GetItem(id)
    local meta = SD.GetItemMeta(id, e and e.quality)
    return e, meta
end

--------------------------------------------------------------------------------
-- Ordenação e contagens
--------------------------------------------------------------------------------
-- pílula redonda simples (mesma peça do campo de busca), como no conceito
local function Pill(parent, w, h, text)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    b.fill = Round9(b, "RoundFill", w, h, h / 2, "BACKGROUND", 0)
    b.fill:SetColor(0.03, 0.07, 0.11, 0.72)
    b.sk = H.Skin(b, "Search", h / 87, "BACKGROUND", 1)
    b.sk:SetColor(0.55, 0.65, 0.75, 1)
    b.sk:SetAlpha(0.75)
    b.label = H.Txt(b, F.B, 13.5, C.TEXT_HI, "LEFT")
    b.label:SetPoint("LEFT", 14, 0)
    b.label:SetText(text or "")
    function b:SetCount(n)
        if n == nil then
            if self.badge then self.badge:Hide(); self.badgeBg:Hide() end
            return
        end
        if not self.badge then
            local bf = CreateFrame("Frame", nil, self)
            bf:SetSize(30, 20)
            bf:SetPoint("RIGHT", -9, 0)
            bf.fill = Round9(bf, "RoundFill", 30, 20, 4, "BACKGROUND", 1)
            bf.fill:SetColor(1, 1, 1, 0.10)
            bf.rim = Round9(bf, "RoundRim", 30, 20, 4, "BORDER", 2)
            bf.rim:SetColor(1, 1, 1, 0.10)
            self.badgeBg = bf
            self.badge = H.Txt(bf, F.B, 13, C.MUTED, "CENTER")
            self.badge:SetPoint("CENTER")
        end
        self.badge:SetText(tostring(n))
        self.badge:Show()
        self.badgeBg:Show()
    end
    function b:SetOn(on, tint)
        tint = tint or C.CYAN
        if on then
            self.fill:SetColor(0.08, 0.22, 0.26, 0.80)
            self.sk:SetColor(tint[1], tint[2], tint[3], 1)
            self.sk:SetAlpha(0.95)
            self.label:SetTextColor(0.72 + 0.28 * tint[1], 0.80 + 0.20 * tint[2], 0.84 + 0.16 * tint[3])
            if self.badge then
                self.badge:SetTextColor(tint[1], tint[2], tint[3])
                self.badgeBg.fill:SetColor(tint[1], tint[2], tint[3], 0.16)
                self.badgeBg.rim:SetColor(tint[1], tint[2], tint[3], 0.30)
            end
        else
            self.fill:SetColor(0.03, 0.07, 0.11, 0.72)
            self.sk:SetColor(0.55, 0.65, 0.75, 1)
            self.sk:SetAlpha(0.70)
            self.label:SetTextColor(0.78, 0.84, 0.88)
            if self.badge then
                self.badge:SetTextColor(0.68, 0.76, 0.82)
                self.badgeBg.fill:SetColor(1, 1, 1, 0.10)
                self.badgeBg.rim:SetColor(1, 1, 1, 0.10)
            end
        end
    end
    return b
end

-- pílula com caixa de marcar (Só o que eu uso / Só melhorias)
local function CheckPill(parent, w, h, text)
    local b = Pill(parent, w, h, text)
    b.label:SetPoint("LEFT", 34, 0)
    local box = CreateFrame("Frame", nil, b)
    box:SetSize(13, 13)
    box:SetPoint("LEFT", 13, 0)
    box.fill, box.rim = RoundBox(box, 13, 13, 3, { 0.03, 0.07, 0.11 }, 0.90, { 0.63, 0.78, 0.88 }, 0.45, "BACKGROUND", 1)
    b.boxFill, b.boxRim = box.fill, box.rim
    b.check = box:CreateTexture(nil, "ARTWORK")
    DIcon(b.check, "DIconCheck", 12)
    b.check:SetPoint("CENTER")
    b.check:SetVertexColor(C.CYAN[1], C.CYAN[2], C.CYAN[3], 1)
    b.check:Hide()
    function b:SetChecked(on)
        self:SetOn(on and true or false, C.CYAN)
        self.check:SetShown(on and true or false)
        self.boxFill:SetColor(0.03, 0.07, 0.11, 0.92)
        if on then
            self.boxRim:SetColor(0.38, 0.90, 0.98, 0.80)
            self.label:SetTextColor(0.72, 0.96, 1.00)
        else
            self.boxRim:SetColor(0.63, 0.78, 0.88, 0.45)
            self.label:SetTextColor(0.78, 0.84, 0.88)
        end
    end
    return b
end

-- pílula pequena com seta (classe / ordenação)
local function CaretPill(parent, w, h, text)
    local b = Pill(parent, w, h, text)
    b.caret = Caret(b, 8, math.pi, C.MUTED, 0.9)
    b.caret:SetPoint("RIGHT", -9, -1)
    b.label:SetPoint("CENTER", -6, 0)
    return b
end

local function SortList(list)
    local s = U.sort
    if s == "name" then
        sort(list, function(a, b) return DName(a) < DName(b) end)
    elseif s == "bosses" then
        sort(list, function(a, b)
            if #a.bosses ~= #b.bosses then return #a.bosses > #b.bosses end
            return DName(a) < DName(b)
        end)
    else
        local function lvl(d) return tonumber((d.level or ""):match("^(%d+)")) or 99 end
        sort(list, function(a, b)
            if a.raid ~= b.raid then return not a.raid end
            if lvl(a) ~= lvl(b) then return lvl(a) < lvl(b) end
            return DName(a) < DName(b)
        end)
    end
end

local function DungeonUsable(d, class)
    if not d then return 0 end
    d._usable = d._usable or {}
    local n = d._usable[class]
    if n == nil then
        n = 0
        for _, b in ipairs(d.bosses) do
            for _, it in ipairs(b.items) do if Usable(it.id, class) then n = n + 1 end end
        end
        d._usable[class] = n
    end
    return n
end

local function DungeonItems(d)
    local n = 0
    for _, b in ipairs(d and d.bosses or {}) do n = n + #b.items end
    return n
end

-- missões ainda por fazer (o conceito mostra "2 missões para fazer")
local function PendingQuests(d)
    local n = 0
    for _, v in ipairs(DungeonQuests(d)) do
        if v.state ~= "done" and v.classOk then n = n + 1 end
    end
    return n
end

-- comparação simples com o equipado (iLvl) para o selo MELHORA
local EQUIP_SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_SHIELD = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}
local function EquippedIlvl(equipLoc)
    local slots = EQUIP_SLOTS[equipLoc or ""]
    if not (slots and _G.GetInventoryItemLink) then return nil end
    local best
    for _, slot in ipairs(slots) do
        local ok, link = pcall(_G.GetInventoryItemLink, "player", slot)
        if ok and type(link) == "string" then
            local iok, _, _, _, ilvl = pcall(_G.GetItemInfo, link)
            if iok and type(ilvl) == "number" and (not best or ilvl > best) then best = ilvl end
        end
    end
    return best or 0
end
local function ItemUpgrade(id, class)
    if not Usable(id, class) then return false end
    local _, meta = ItemInfo(id)
    if not (meta and meta.equipLoc and meta.equipLoc ~= "") then return false end
    local eq = EquippedIlvl(meta.equipLoc)
    if not eq then return false end
    return (meta.iLevel or 0) > eq
end
local function BossUpgrades(boss, class)
    local n = 0
    for _, it in ipairs(boss and boss.items or {}) do
        if ItemUpgrade(it.id, class) then n = n + 1 end
    end
    return n
end

local function CatalogIndex(d)
    for i, x in ipairs(catalog) do if x == d then return i end end
    return 0
end

--------------------------------------------------------------------------------
-- Pintura
--------------------------------------------------------------------------------
local PaintList, PaintBosses, PaintHero, PaintLoot, PaintItems, PaintQuests

PaintList = function()
    local list = Filtered()
    if U.favOnly then
        local out = {}
        for _, d in ipairs(list) do if U.fav[d.name] then out[#out + 1] = d end end
        list = out
    end
    SortList(list)
    U.list = list
    local raids, dungeons, favN = 0, 0, 0
    for _, d in ipairs(catalog) do
        if d.raid then raids = raids + 1 else dungeons = dungeons + 1 end
    end
    for _ in pairs(U.fav) do favN = favN + 1 end
    U.count:SetText(format(Azaath.L("%d LOCAIS  ·  %d RAIDES", "%d LOCATIONS  ·  %d RAIDS"), #catalog, raids))
    if U.footCount then U.footCount:SetText(format(Azaath.L("%d LOCAIS  ·  %d RAIDES", "%d LOCATIONS  ·  %d RAIDS"), #catalog, raids)) end
    local maxOff = max(0, #list - LIST_ROWS)
    U.dOff = min(maxOff, max(0, U.dOff))
    U.selectedRow = nil
    for i = 1, LIST_ROWS do
        local row, d = U.rows[i], list[i + U.dOff]
        row.dungeon = d
        if d then
            local sel = (d == U.dungeon)
            row.name:SetText(DName(d))
            row.name:SetWidth(min(d.raid and 225 or 258, max(60, row.name:GetStringWidth() + 3)))
            row.name:SetTextColor(sel and 1 or C.CREAM[1], sel and 0.97 or C.CREAM[2], sel and 0.90 or C.CREAM[3])
            row.sub:SetText(format(Azaath.L("%d chefes  ·  %d missões", "%d bosses  ·  %d quests"), #d.bosses, QuestCount(d)))
            row.lvl:SetText(d.level ~= "" and d.level or "?")
            if row.raid then row.raid.label:SetText(Azaath.L("RAIDE", "RAID")); row.raid:SetShown(d.raid and true or false) end
            SetArt(row.wash, d, 380, 64, 0.42)
            row.wash:SetAlpha(1)
            row.shade:SetAlpha(sel and 0.76 or 0.90)
            row.glow:SetShown(sel)
            row.glow:SetAlpha(sel and 0.45 or 0)
            row.fav:SetShown(U.fav[d.name] and true or false)
            local lr, lg, lb = 0.94, 0.78, 0.38
            if sel then lr, lg, lb = 0.55, 0.93, 1.00 end
            row.lvl:SetTextColor(lr, lg, lb)
            row.lvlBg.fill:SetColor(lr, lg, lb, sel and 0.14 or 0.08)
            row.lvlBg.rim:SetColor(lr, lg, lb, sel and 0.65 or 0.22)
            row.rim:SetColor(sel and 0.55 or 0.62, sel and 0.95 or 0.78, sel and 1.00 or 0.92, sel and 1.00 or 0.45)
            row.fill:SetColor(sel and 0.045 or 0.039, sel and 0.10 or 0.078, sel and 0.14 or 0.133, sel and 0.90 or 0.82)
            local baseLvl = row:GetParent():GetFrameLevel() or 1
            row:SetFrameLevel(baseLvl + (sel and 8 or 2))
            if row.sel then
                row.sel:SetFrameLevel(row:GetFrameLevel() + 1)
                row.selRing:SetShown(sel)
                row.selBar:SetShown(sel)
            end
            if sel then U.selectedRow = row end
            row:Show()
        else
            row:Hide()
        end
    end
    for k, p in pairs(U.pills) do
        p:SetCount(k == "all" and #catalog or (k == "dungeon" and dungeons or raids))
        p:SetOn(U.filter == k, C.CYAN)
    end
    if U.favPill then
        U.favPill:SetCount(favN)
        U.favPill:SetOn(U.favOnly, C.GOLD)
        U.favPill.label:SetTextColor(C.GOLD[1], C.GOLD[2], C.GOLD[3])
        if U.favPill.badge then U.favPill.badge:SetTextColor(0.94, 0.86, 0.66) end
    end
    if U.scroll then
        local total = #list
        local frac = total > 0 and min(1, LIST_ROWS / total) or 1
        local h = max(30, 758 * frac)
        U.scroll.thumb:SetHeight(h)
        U.scroll.thumb:ClearAllPoints()
        local span = 758 - h
        local p = (total > LIST_ROWS) and (U.dOff / (total - LIST_ROWS)) or 0
        U.scroll.thumb:SetPoint("TOP", U.scroll, "TOP", 0, -p * span)
        U.scroll:SetShown(total > LIST_ROWS)
    end
end

PaintBosses = function()
    local d = U.dungeon
    local bosses = d and d.bosses or {}
    local maxOff = max(0, #bosses - BOSS_ROWS)
    U.bOff = min(maxOff, max(0, U.bOff))
    U.castCount:SetText(format("%d de %d", min(U.bOff + BOSS_ROWS, #bosses), #bosses))
    U.selectedBossRow = nil
    if U.bossPrev then
        local can = U.bOff > 0
        U.bossPrev:SetEnabled(can)
        U.bossPrev.icon:SetVertexColor(can and C.GOLD[1] or C.DIM[1], can and C.GOLD[2] or C.DIM[2], can and C.GOLD[3] or C.DIM[3], can and 0.95 or 0.45)
        local canN = U.bOff + BOSS_ROWS < #bosses
        U.bossNext:SetEnabled(canN)
        U.bossNext.icon:SetVertexColor(canN and C.GOLD[1] or C.DIM[1], canN and C.GOLD[2] or C.DIM[2], canN and C.GOLD[3] or C.DIM[3], canN and 0.95 or 0.45)
    end
    for i = 1, BOSS_ROWS do
        local row, b = U.bossRows[i], bosses[i + U.bOff]
        row.boss = b
        if b then
            SetPortrait(row.medal, b)
            row.name:SetText(BName(b))
            row.sub:SetText(format("%d %s", #b.items, #b.items == 1 and "item" or "itens"))
            local sel = (b == U.boss)
            row.bg:SetShown(sel)
            row.rim:SetShown(sel)
            row.rim:SetColor(0.38, 0.90, 0.98, 0.55)
            row.glow:SetShown(sel)
            row.glow:SetAlpha(sel and 0.30 or 0)
            local baseLvl = row:GetParent():GetFrameLevel() or 1
            row:SetFrameLevel(baseLvl + (sel and 8 or 2))
            if sel then U.selectedBossRow = row end
            row.name:SetTextColor(sel and 1 or C.CREAM[1], sel and 0.95 or C.CREAM[2], sel and 0.84 or C.CREAM[3])
            row.sub:SetTextColor(sel and 0.62 or C.MUTED[1], sel and 0.91 or C.MUTED[2], sel and 0.97 or C.MUTED[3])
            row.chev:SetVertexColor(sel and C.GOLD_HI[1] or C.DIM[1], sel and C.GOLD_HI[2] or C.DIM[2], sel and C.GOLD_HI[3] or C.DIM[3], sel and 1 or 0.6)
            row:Show()
        else
            row:Hide()
        end
    end
end

PaintHero = function()
    local d = U.dungeon
    if not d then return end
    local loc = DLoc(d)
    local zone, where = loc:match("^(.-)%s+%-%s+(.+)$")
    U.hEyebrow:SetText((d.raid and Azaath.L("RAIDE", "RAID") or Azaath.L("MASMORRA", "DUNGEON")) .. "  ·  " .. Azaath.Upper(zone or loc))
    U.hTitle:SetText(GoldTitle(Azaath.Upper(DName(d))))
    local ts = 54
    U.hTitle:SetFont(F.CB, ts, "")
    while ts > 30 and U.hTitle:GetStringWidth() > 820 do
        ts = ts - 2
        U.hTitle:SetFont(F.CB, ts, "")
    end
    local meta = format(Azaath.L("Nível %s  ·  %d chefes  ·  %d missões", "Level %s  ·  %d bosses  ·  %d quests"), d.level ~= "" and d.level or "?", #d.bosses, QuestCount(d))
    if where and where ~= "" then
        meta = where:sub(1, 1):upper() .. where:sub(2) .. "  ·  " .. meta
    end
    U.hMeta:SetText(meta)
    local usable = 0
    for _, it in ipairs(U.boss and U.boss.items or {}) do
        if Usable(it.id, U.class) then usable = usable + 1 end
    end
    local t1 = format(Azaath.L("%d ITENS PARA %s", "%d ITEMS FOR %s"), usable, Azaath.Upper(ClassName(U.class)))
    U.hChipItems.label:SetText(t1)
    U.hChipItems:SetWidth(min(380, 30 + #t1 * 7.2))
    local t2 = d.raid and Azaath.L("RAIDE", "RAID") or "NORMAL"
    U.hChipType.label:SetText(t2)
    U.hChipType:SetWidth(100)
    local pending = PendingQuests(d)
    local t3 = pending == 0 and Azaath.L("MISSÕES EM DIA", "QUESTS CLEAR") or (pending == 1 and Azaath.L("1 MISSÃO PARA FAZER", "1 QUEST TO DO") or format(Azaath.L("%d MISSÕES PARA FAZER", "%d QUESTS TO DO"), pending))
    U.hChipQuests.label:SetText(t3)
    U.hChipQuests:SetWidth(min(320, 30 + #t3 * 7.0))
    local idx = 0
    for i, x in ipairs(U.list or catalog) do
        if x == d then idx = i break end
    end
    if idx == 0 then idx = CatalogIndex(d) end
    U.statPage.value:SetText(format("%d / %d", idx, U.list and #U.list or #catalog))
    U.statLevel.value:SetText(d.level ~= "" and d.level or "?")
    U.statBoss.value:SetText(format("%d", #d.bosses))
    U.statQuest.value:SetText(format("%d", QuestCount(d)))
    U.statItems.value:SetText(format("%d", DungeonItems(d)))
    if U.heroArt then
        SetArtHero(U.heroArt, d)
        U.heroArt:SetAlpha(1)
    end
    local fav = U.fav[d.name] and true or false
    U.favBtn.icon:SetVertexColor(fav and 1 or 0.45, fav and 0.86 or 0.50, fav and 0.50 or 0.58, 1)
    local wm = Azaath:GetModule("WorldMap")
    local mapOK, exactLoc = false, false
    if wm and wm.api and wm.api.DungeonSpot then
        local spot = wm.api.DungeonSpot(d.name, d.area)
        if spot then mapOK, exactLoc = true, spot.exact and true or false end
    elseif d.area and _G.C_Map and _G.C_Map.GetMapInfo then
        local ok, info = pcall(_G.C_Map.GetMapInfo, d.area)
        mapOK = (ok and info) and true or false
    end
    U.mapBtn:SetAlpha(mapOK and 1 or 0.4)
    U.mapBtn.enabled = mapOK
    U.mapBtn.exactLoc = exactLoc
end

PaintItems = function()
    if U.mode == "quests" then return end
    local boss = U.boss
    local all = boss and boss.items or {}
    local list = {}
    for _, it in ipairs(all) do
        if (not U.onlyMine or Usable(it.id, U.class)) and (not U.onlyUp or ItemUpgrade(it.id, U.class)) then
            list[#list + 1] = it
        end
    end
    if U.itemSort == "name" then
        sort(list, function(a, b)
            local _, ma = ItemInfo(a.id)
            local _, mb = ItemInfo(b.id)
            return (ma and ma.name or "") < (mb and mb.name or "")
        end)
    elseif U.itemSort == "ilvl" then
        sort(list, function(a, b)
            local _, ma = ItemInfo(a.id)
            local _, mb = ItemInfo(b.id)
            return ((ma and ma.iLevel) or 0) > ((mb and mb.iLevel) or 0)
        end)
    end
    U.itemList = list
    local pages = CARD_ROWS * CARD_COLS
    local maxOff = max(0, #list - pages)
    U.lOff = min(maxOff, max(0, U.lOff))
    local usable = 0
    for _, it in ipairs(all) do if Usable(it.id, U.class) then usable = usable + 1 end end
    for i = 1, pages do
        local card, it = U.cards[i], list[i + U.lOff]
        card.item = it
        if it then
            local e, meta = ItemInfo(it.id)
            local q = meta.quality or (e and e.quality) or 1
            local qc = QC[q] or QC[1]
            local us = Usable(it.id, U.class)
            local up = ItemUpgrade(it.id, U.class)
            card.icon:SetTexture(meta.icon)
            card.icon:SetDesaturated(not us)
            card._qc = qc
            card.rim:SetVertexColor(qc[1], qc[2], qc[3], us and 0.62 or 0.30)
            card._rimA = us and 0.62 or 0.30
            card.iconBd:SetColor(qc[1], qc[2], qc[3], 0.45)
            card.name:SetText((e and SD.ItemName(e, meta)) or meta.name or ("Item #" .. it.id))
            card.name:SetTextColor(qc[1], qc[2], qc[3])
            local s = meta.slot or meta.subType or ""
            if meta.subType and meta.slot and meta.subType ~= meta.slot then s = meta.slot .. "  ·  " .. meta.subType end
            card.sub:SetText(s)
            local hasIlvl = meta.iLevel and meta.iLevel > 1
            card.ilvlBg:SetShown(hasIlvl and true or false)
            card.ilvl:SetText(hasIlvl and ("iLvl " .. meta.iLevel) or "")
            local pct = floor((it.pct or 0) + 0.5)
            card.pct:SetText(it.pct > 0 and (pct .. "%") or "?")
            card.queda:SetText(it.pct > 0 and Azaath.L("queda", "drop") or "")
            SetRing(card.ring, it.pct)
            if it.pct > 0 then
                local three = 1 - (1 - it.pct / 100) ^ 3
                card.runs:SetText(format("3 runs · %d%%", floor(three * 100 + 0.5)))
            else
                card.runs:SetText("")
            end
            card.up.label:SetText(Azaath.L("MELHORA", "UPGRADE"))
            card.up:SetShown(up and true or false)
            card.runs:SetShown((not up) and it.pct > 0)
            local idr = Azaath:GetModule("ItemDrops")
            local fav = idr and idr:IsFavorite(it.id) or false
            card.favIcon:SetVertexColor(fav and 1 or 0.60, fav and 0.86 or 0.72, fav and 0.48 or 0.80, 1)
            card.favText:SetTextColor(fav and 1 or 0.72, fav and 0.88 or 0.80, fav and 0.55 or 0.86)
            card.favText:SetText(Azaath.L("Favoritar", "Favorite"))
            card:SetAlpha(us and 1 or 0.42)
            card:Show()
        else
            card:Hide()
        end
    end
    local sub = ""
    if boss then
        if #all == 0 then
            sub = Azaath.L("Espólio ainda não publicado", "Loot table not yet available")
        else
            local total, upg = 0, BossUpgrades(boss, U.class)
            for _, it in ipairs(all) do total = total + (it.pct or 0) end
            local avg = #all > 0 and ceil(total / #all) or 0
            local uptxt = upg == 0 and Azaath.L("nenhuma melhora para você", "no upgrades for you") or (upg == 1 and Azaath.L("1 melhora para você", "1 upgrade for you") or format(Azaath.L("%d melhoras para você", "%d upgrades for you"), upg))
            if upg > 0 then
                sub = format(Azaath.L("%d itens  ·  queda média |cff6fe6fb%d%%|r  ·  |cff8fe2a4%s|r", "%d items  ·  avg drop |cff6fe6fb%d%%|r  ·  |cff8fe2a4%s|r"), #all, avg, uptxt)
            else
                sub = format(Azaath.L("%d itens  ·  queda média |cff6fe6fb%d%%|r  ·  %s", "%d items  ·  avg drop |cff6fe6fb%d%%|r  ·  %s"), #all, avg, uptxt)
            end
        end
    end
    U.lootSub:SetText(sub)
    if U.footItems then
        local sets = (boss and #all > 0) and 1 or 0
        U.footItems:SetText(format(Azaath.L("%d ITENS · %d CONJUNTO · 0 COLECIONÁVEIS", "%d ITEMS · %d SET · 0 COLLECTIBLES"), boss and #all or 0, sets))
    end
    if U.sortItem then
        U.sortItem.label:SetText(U.itemSort == "name" and Azaath.L("NOME", "NAME") or (U.itemSort == "ilvl" and "ILVL" or Azaath.L("QUEDA", "DROP")))
    end
end

PaintQuests = function()
    if U.mode ~= "quests" then return end
    local d = U.dungeon
    local list = DungeonQuests(d)
    U.questList = list
    local maxOff = max(0, #list - QUEST_ROWS)
    U.qOff = min(maxOff, max(0, U.qOff))
    local done, inLog = 0, 0
    for _, v in ipairs(list) do
        if v.state == "done" then done = done + 1 elseif v.state == "log" or v.state == "ready" then inLog = inLog + 1 end
    end
    U.lootSub:SetText(#list > 0 and format(Azaath.L("%d %s  ·  %d %s  ·  %d no diário", "%d %s  ·  %d %s  ·  %d in log"), #list, #list == 1 and Azaath.L("missão", "quest") or Azaath.L("missões", "quests"),
        done, done == 1 and Azaath.L("concluída", "completed") or Azaath.L("concluídas", "completed"), inLog) or Azaath.L("Nenhuma missão conhecida para este local", "No known quests for this location"))
    local pt = IsPt()
    for i = 1, QUEST_ROWS do
        local row, v = U.questRows[i], list[i + U.qOff]
        row.quest = v
        if v then
            local st = QSTATE[v.state]
            local stLab = QStateLabel(st)
            row.icon:SetTexture(st[4])
            row.icon:SetDesaturated(v.state == "low")
            row.icon:SetTexCoord(0, 1, 0, 1)
            row.name:SetText(QTitle(v.q, pt))
            row.name:SetTextColor(st[2][1], st[2][2], st[2][3])
            local parts = {}
            if #v.chain > 1 and v.state ~= "done" then
                parts[#parts + 1] = v.cur ~= v.q and format(pt and "Etapa %d/%d" or "Step %d/%d", v.step, #v.chain) or format(pt and "Etapa final (%d/%d)" or "Final step (%d/%d)", v.step)
            end
            if v.q.level then parts[#parts + 1] = (pt and "Nv " or "Lv ") .. v.q.level end
            local map = M.QuestTarget(v)
            if map then parts[#parts + 1] = pt and "mapa disponível" or "map available" end
            if v.party > 0 then parts[#parts + 1] = format(pt and "+%d do grupo" or "+%d in party", v.party) end
            row.sub:SetText(table.concat(parts, "  ·  "))
            row.tag:SetText(stLab:find("%%") and format(stLab, v.cur.minLevel or 0) or stLab)
            row.tag:SetTextColor(st[2][1], st[2][2], st[2][3])
            row.map:SetShown(map ~= nil)
            row:SetAlpha(v.classOk and (v.state == "done" and 0.55 or 1) or 0.4)
            row:Show()
        else
            row:Hide()
        end
    end
end

PaintLoot = function()
    local quest = U.mode == "quests"
    U.tabs.loot:SetOn(not quest)
    U.tabs.quests:SetOn(quest)
    local n = QuestCount(U.dungeon)
    U.tabs.quests:SetCount(n > 0 and n or nil)
    local nb = U.boss and #U.boss.items or 0
    U.tabs.loot:SetCount(nb > 0 and nb or nil)
    U.tabs.loot.label:SetText(Azaath.L("ESPÓLIO", "LOOT"))
    U.tabs.quests.label:SetText(Azaath.L("MISSÕES", "QUESTS"))
    local boss = U.boss
    U.lootTitle:SetText(quest and (U.dungeon and DName(U.dungeon) or "") or (boss and BName(boss) or ""))
    U.lootEyebrow:SetText(quest and Azaath.L("MISSÕES DA MASMORRA", "DUNGEON QUESTS") or Azaath.L("ESPÓLIO DO CHEFE", "BOSS LOOT"))
    U.heroFilter:SetShown(not quest)
    U.classBtn.label:SetText(Azaath.Upper(ClassName(U.class)))
    U.classBtn:SetShown(not quest)
    U.onlyBtn:SetShown(not quest)
    U.upBtn:SetShown(not quest)
    U.onlyBtn:SetChecked(U.onlyMine)
    U.upBtn:SetChecked(U.onlyUp)
    U.sortItem:SetShown(not quest)
    if U.footItems then U.footItems:SetShown(not quest) end
    if quest then
        PaintQuests()
        for _, c in ipairs(U.cards) do c:Hide() end
    else
        for _, r in ipairs(U.questRows) do r:Hide() end
        PaintItems()
    end
end


--------------------------------------------------------------------------------
-- Construção
--------------------------------------------------------------------------------
local function SelectDungeon(d, boss)
    U.dungeon = d
    U.boss = boss or (d and d.bosses[1])
    U.bOff, U.lOff, U.qOff = 0, 0, 0
    if boss then U.mode = "loot" end
    PaintList(); PaintHero(); PaintBosses(); PaintLoot()
end

local function BuildBar(art)
    local bar = CreateFrame("Frame", nil, art)
    bar:SetPoint("TOPLEFT", 34, -108)
    bar:SetSize(1852, 48)

    local sf = CreateFrame("Frame", nil, bar)
    sf:SetSize(372, 40)
    sf:SetPoint("LEFT", 0, 0)
    H.Skin(sf, "Search", 40 / 87, "BACKGROUND", 1)
    local mag = DIcon(sf:CreateTexture(nil, "ARTWORK"), "DIconSearch", 16)
    mag:SetPoint("LEFT", 16, 0)
    mag:SetVertexColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 0.85)
    local eb = CreateFrame("EditBox", nil, sf)
    eb:SetPoint("TOPLEFT", 42, -4)
    eb:SetPoint("BOTTOMRIGHT", -18, 4)
    eb:SetAutoFocus(false)
    eb:SetFont(F.B, 17, "")
    eb:SetTextColor(C.CREAM[1], C.CREAM[2], C.CREAM[3])
    local hint = H.Txt(sf, F.B, 17, C.MUTED, "LEFT")
    hint:SetPoint("LEFT", 42, 0)
    hint:SetText(Azaath.L("Buscar masmorra, chefe ou item...", "Search dungeon, boss, or item..."))
    eb:SetScript("OnTextChanged", function(self)
        U.query = self:GetText() or ""
        hint:SetShown(U.query == "")
        U.dOff = 0
        PaintList()
    end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    U.search, U.searchHint = eb, hint

    U.pills = {}
    local defs = {
        { "all",     "Todas",     "All",      118 },
        { "dungeon", "Masmorras", "Dungeons", 138 },
        { "raid",    "Raides",    "Raids",    118 },
    }
    local x = 388
    for _, def in ipairs(defs) do
        local p = Pill(bar, def[4], 34, Azaath.L(def[2], def[3]))
        p.loc = def
        p:SetPoint("LEFT", x, 0)
        p:SetScript("OnClick", function()
            PlayClick()
            U.filter, U.dOff = def[1], 0
            local list = Filtered()
            if list[1] then
                SelectDungeon(list[1])
            else
                PaintList(); PaintHero()
            end
        end)
        U.pills[def[1]] = p
        x = x + def[4] + 8
    end

    local fav = Pill(bar, 184, 34, Azaath.L("Minha lista", "My list"))
    fav:SetPoint("RIGHT", 0, 0)
    local bdiv = bar:CreateTexture(nil, "ARTWORK")
    bdiv:SetSize(1, 22)
    bdiv:SetPoint("RIGHT", fav, "LEFT", -12, 0)
    bdiv:SetColorTexture(0.94, 0.78, 0.38, 0.28)
    local star = fav:CreateTexture(nil, "ARTWORK")
    StarTex(star, 14)
    star:SetPoint("LEFT", 13, 0)
    star:SetVertexColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
    fav.label:SetPoint("LEFT", 33, 0)
    fav.label:SetTextColor(C.GOLD[1], C.GOLD[2], C.GOLD[3])
    fav:SetCount(0)
    fav:SetScript("OnClick", function()
        PlayClick()
        U.favOnly = not U.favOnly
        local list, first = Filtered(), nil
        for _, d in ipairs(list) do
            if U.fav[d.name] then first = first or d end
        end
        if U.favOnly then
            if first then SelectDungeon(first) end
        elseif not U.favOnly then
            local inList = false
            for _, d in ipairs(list) do if d == U.dungeon then inList = true break end end
            if not inList and list[1] then SelectDungeon(list[1]) end
        end
        PaintList(); PaintHero()
    end)
    U.favPill = fav
end

local function MakeDungeonRow(parent, i)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(380, 64)
    r:SetPoint("TOPLEFT", 10, -72 - (i - 1) * 70)
    r.fill, r.rim = RoundBox(r, 380, 64, 5, { 0.039, 0.078, 0.133 }, 0.82, { 0.47, 0.67, 0.78 }, 0.12, "BACKGROUND", 0)
    r.wash = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.wash:SetAllPoints()
    r.wash:SetAlpha(1)
    r.shade = r:CreateTexture(nil, "BACKGROUND", nil, 2)
    r.shade:SetAllPoints()
    Grad(r.shade, "HORIZONTAL", 0.02, 0.055, 0.098, 0.94, 0.02, 0.047, 0.086, 0.18)
    local rmask = r.CreateMaskTexture and r:CreateMaskTexture()
    if rmask then
        rmask:SetTexture(SHEET_MEDIA .. "RowMask")
        rmask:SetAllPoints(r)
        if r.wash.AddMaskTexture then r.wash:AddMaskTexture(rmask) end
        if r.shade.AddMaskTexture then r.shade:AddMaskTexture(rmask) end
    end
    r.glow = r:CreateTexture(nil, "BACKGROUND", nil, -1)
    r.glow:SetTexture(SHEET_MEDIA .. "SlotAura")
    r.glow:SetBlendMode("ADD")
    r.glow:SetPoint("TOPLEFT", -14, 14)
    r.glow:SetPoint("BOTTOMRIGHT", 14, -14)
    r.glow:SetVertexColor(0.30, 0.85, 1, 1)
    r.glow:SetAlpha(0)
    -- seleção: aro interno (2ª linha) + barra de acento à esquerda, para o cartão escolhido saltar
    r.sel = CreateFrame("Frame", nil, r)
    r.sel:SetSize(378, 62)
    r.sel:SetPoint("CENTER")
    r.selRing = Round9(r.sel, "RoundRim", 378, 62, 5, "ARTWORK", 2)
    r.selRing:SetColor(0.55, 0.95, 1.0, 0.55)
    r.selRing:Hide()
    r.selBar = r:CreateTexture(nil, "ARTWORK", nil, 3)
    r.selBar:SetPoint("TOPLEFT", 2, -7)
    r.selBar:SetPoint("BOTTOMLEFT", 2, 7)
    r.selBar:SetWidth(3)
    r.selBar:SetColorTexture(0.55, 0.95, 1.0, 0.95)
    r.selBar:Hide()
    r.name = H.Txt(r, F.C, 17, C.CREAM, "LEFT")
    r.name:SetPoint("TOPLEFT", 16, -11)
    r.name:SetWidth(270)
    r.sub = H.Txt(r, F.B, 14.5, SUB, "LEFT")
    r.sub:SetPoint("TOPLEFT", 16, -37)
    r.sub:SetPoint("RIGHT", -70, 0)
    r.lvlBg = CreateFrame("Frame", nil, r)
    r.lvlBg:SetSize(54, 24)
    r.lvlBg:SetPoint("RIGHT", -12, 0)
    r.lvlBg.fill, r.lvlBg.rim = RoundBox(r.lvlBg, 54, 24, 3, { 0.94, 0.78, 0.38 }, 0.08, { 0.94, 0.78, 0.38 }, 0.22, "BACKGROUND", 1)
    r.lvl = H.Txt(r.lvlBg, F.B, 13, C.GOLD, "CENTER")
    r.lvl:SetPoint("CENTER")
    r.raid = CreateFrame("Frame", nil, r)
    r.raid:SetSize(48, 20)
    r.raid:SetPoint("LEFT", r.name, "RIGHT", 7, 0)
    r.raid.fill, r.raid.rim = RoundBox(r.raid, 48, 20, 3, { 0.94, 0.78, 0.38 }, 0.07, { 0.94, 0.78, 0.38 }, 0.28, "BACKGROUND", 1)
    r.raid.label = H.Txt(r.raid, F.B, 11, { 0.86, 0.74, 0.48 }, "CENTER")
    r.raid.label:SetPoint("CENTER", 0, 0)
    r.raid.label:SetText(Azaath.L("RAIDE", "RAID"))
    r.raid:Hide()
    r.fav = r:CreateTexture(nil, "OVERLAY", nil, 3)
    StarTex(r.fav, 12)
    r.fav:SetPoint("BOTTOMRIGHT", -12, 10)
    r.fav:SetVertexColor(0.94, 0.78, 0.38, 1)
    r.fav:Hide()
    r:SetScript("OnEnter", function(self)
        if not self.dungeon then return end
        self.name:SetTextColor(1, 1, 1)
        if self.dungeon ~= U.dungeon then
            self.shade:SetAlpha(0.72)
            self.rim:SetColor(0.65, 0.92, 1.00, 0.80)
        end
    end)
    r:SetScript("OnLeave", function(self)
        local sel = self.dungeon == U.dungeon
        self.name:SetTextColor(sel and 1 or C.CREAM[1], sel and 0.97 or C.CREAM[2], sel and 0.90 or C.CREAM[3])
        self.wash:SetAlpha(1)
        self.shade:SetAlpha(sel and 0.76 or 0.90)
        self.rim:SetColor(sel and 0.55 or 0.62, sel and 0.95 or 0.78, sel and 1.00 or 0.92, sel and 1.00 or 0.45)
    end)
    r:SetScript("OnClick", function(self)
        if not self.dungeon then return end
        PlayClick()
        SelectDungeon(self.dungeon)
    end)
    return r
end

local function BuildCatalog(art)
    local p = Panel(art, 34, 172, 400, 880)
    local h = H.Txt(p, F.CB, 15, C.GOLD, "LEFT")
    U.catHdr = h
    h:SetPoint("TOPLEFT", 22, -18)
    h:SetText(Azaath.L("CATÁLOGO", "CATALOG"))
    U.count = H.Txt(p, F.B, 14, C.MUTED, "LEFT")
    U.count:SetPoint("TOPLEFT", 22, -38)
    U.sortBtn = CreateFrame("Button", nil, p)
    U.sortBtn:SetSize(130, 18)
    U.sortBtn:SetPoint("TOPRIGHT", -18, -18)
    U.sortBtn.label = H.Txt(U.sortBtn, F.B, 13, C.MUTED, "RIGHT")
    U.sortBtn.label:SetPoint("RIGHT", -12, 0)
    U.sortBtn.label:SetText(Azaath.L("ORDEM NÍVEL", "SORT LEVEL"))
    local sc = Caret(U.sortBtn, 8, math.pi, C.MUTED, 0.9)
    sc:SetPoint("RIGHT", -1, -1)
    U.sortBtn:SetScript("OnClick", function()
        U.sort = U.sort == "level" and "name" or (U.sort == "name" and "bosses" or "level")
        U.sortBtn.label:SetText(Azaath.L("ORDEM ", "SORT ") .. (U.sort == "level" and Azaath.L("NÍVEL", "LEVEL") or (U.sort == "name" and Azaath.L("NOME", "NAME") or Azaath.L("CHEFES", "BOSSES"))))
        PaintList(); PaintHero()
    end)
    local line = p:CreateTexture(nil, "BORDER", nil, 4)
    line:SetPoint("TOPLEFT", 22, -60)
    line:SetPoint("TOPRIGHT", -22, -60)
    line:SetHeight(1)
    Grad(line, "HORIZONTAL", 0.94, 0.78, 0.38, 0.28, 0.94, 0.78, 0.38, 0.03)

    U.rows = {}
    for i = 1, LIST_ROWS do U.rows[i] = MakeDungeonRow(p, i) end
    Azaath:RegisterRelocalize(function()
        for _, row in ipairs(U.rows or {}) do
            if row.raid and row.raid.label then row.raid.label:SetText(Azaath.L("RAIDE", "RAID")) end
        end
    end)

    U.scroll = CreateFrame("Frame", nil, p)
    U.scroll:SetPoint("TOPRIGHT", -7, -78)
    U.scroll:SetSize(3, 758)
    local track = U.scroll:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(1, 1, 1, 0.04)
    U.scroll.thumb = U.scroll:CreateTexture(nil, "OVERLAY")
    U.scroll.thumb:SetWidth(3)
    U.scroll.thumb:SetColorTexture(0.94, 0.78, 0.38, 0.35)

    local foot = H.Txt(p, F.B, 13, C.MUTED, "RIGHT")
    U.footScroll = foot
    foot:SetPoint("BOTTOMRIGHT", -22, 16)
    foot:SetText(Azaath.L("ROLE PARA VER MAIS", "SCROLL FOR MORE"))
    U.footCount = H.Txt(p, F.B, 13, C.MUTED, "LEFT")
    U.footCount:SetPoint("BOTTOMLEFT", 22, 16)
    U.footCount:SetText(Azaath.L("0 LOCAIS  ·  0 RAIDES", "0 LOCATIONS  ·  0 RAIDS"))

    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        local maxOff = max(0, #(U.list or {}) - LIST_ROWS)
        U.dOff = min(maxOff, max(0, U.dOff - delta))
        PaintList()
    end)

    U.pulseT = 0
    p:SetScript("OnUpdate", function(_, el)
        U.pulseT = (U.pulseT + el) % 6.2832
        local a = 0.5 + 0.5 * math.sin(U.pulseT * 2.4)
        local row = U.selectedRow
        if row then
            row.rim:SetColor(0.38, 0.90, 0.98, 0.78 + 0.20 * a)
            row.glow:SetAlpha(0.26 + 0.16 * a)
        end
        local br = U.selectedBossRow
        if br then
            br.rim:SetColor(0.38, 0.90, 0.98, 0.55 + 0.25 * a)
            br.glow:SetAlpha(0.20 + 0.12 * a)
        end
    end)
end

local function MakeBossRow(parent, i)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(352, 78)
    r:SetPoint("TOPLEFT", 0, -46 - (i - 1) * 78)
    r.bg = Round9(r, "RoundFill", 352, 78, 5, "BACKGROUND", 1)
    r.bg:SetColor(0.09, 0.25, 0.31, 0.55)
    r.bg:Hide()
    r.rim = Round9(r, "RoundRim", 352, 78, 5, "BORDER", 2)
    r.rim:SetColor(0.38, 0.90, 0.98, 0.18)
    r.rim:Hide()
    r.glow = r:CreateTexture(nil, "BACKGROUND", nil, -1)
    r.glow:SetTexture(SHEET_MEDIA .. "SlotAura")
    r.glow:SetBlendMode("ADD")
    r.glow:SetPoint("TOPLEFT", -10, 10)
    r.glow:SetPoint("BOTTOMRIGHT", 10, -10)
    r.glow:SetVertexColor(0.30, 0.85, 1, 1)
    r.glow:SetAlpha(0)
    r.medal = H.CircleIcon(r, 46, 52, "bezel")
    r.medal:SetPoint("LEFT", 16, 0)
    r.name = H.Txt(r, F.C, 17.5, C.CREAM, "LEFT")
    r.name:SetPoint("TOPLEFT", 78, -18)
    r.name:SetPoint("RIGHT", -30, 0)
    r.sub = H.Txt(r, F.B, 14, SUB, "LEFT")
    r.sub:SetPoint("TOPLEFT", 78, -44)
    r.sub:SetPoint("RIGHT", -30, 0)
    r.chev = Caret(r, 10, -math.pi / 2, C.DIM, 0.65)
    r.chev:SetPoint("RIGHT", -9, 0)
    r:SetScript("OnEnter", function(self) if self.boss then self.name:SetTextColor(1, 1, 1) end end)
    r:SetScript("OnLeave", function(self)
        local sel = self.boss == U.boss
        self.name:SetTextColor(sel and 1 or C.CREAM[1], sel and 0.95 or C.CREAM[2], sel and 0.84 or C.CREAM[3])
    end)
    r:SetScript("OnClick", function(self)
        if not self.boss then return end
        PlayClick()
        U.boss, U.lOff, U.mode = self.boss, 0, "loot"
        PaintBosses(); PaintLoot()
    end)
    return r
end

local function BuildHero(art)
    local hero = CreateFrame("Frame", nil, art)
    hero:SetPoint("TOPLEFT", 448, -172)
    hero:SetSize(1438, 500)

    local bg = hero:CreateTexture(nil, "BACKGROUND", nil, -8)
    bg:SetAllPoints()
    Grad(bg, "VERTICAL", 0.012, 0.031, 0.063, 0.99, 0.008, 0.016, 0.031, 0.99)
    -- arte da masmorra cobrindo o herói inteiro (sem cartão em cima do nome)
    U.heroArt = hero:CreateTexture(nil, "BACKGROUND", nil, -7)
    U.heroArt:SetAllPoints()
    U.heroArt:SetAlpha(1)
    -- véus para o texto respirar sobre a arte: esquerda (título/pílulas) e base (ficha)
    local shade = hero:CreateTexture(nil, "BACKGROUND", nil, -6)
    shade:SetAllPoints()
    Grad(shade, "HORIZONTAL", 0.012, 0.031, 0.063, 0.93, 0.012, 0.031, 0.063, 0.05)
    local shadeR = hero:CreateTexture(nil, "BACKGROUND", nil, -5)
    shadeR:SetPoint("TOPRIGHT"); shadeR:SetPoint("BOTTOMRIGHT"); shadeR:SetWidth(340)
    Grad(shadeR, "HORIZONTAL", 0.012, 0.031, 0.063, 0, 0.012, 0.031, 0.063, 0.42)
    local shadeB = hero:CreateTexture(nil, "BACKGROUND", nil, -5)
    shadeB:SetPoint("BOTTOMLEFT"); shadeB:SetPoint("BOTTOMRIGHT"); shadeB:SetHeight(170)
    -- VERTICAL: a 1ª cor é a de baixo (a base escurece de leve para a ficha e some para cima)
    Grad(shadeB, "VERTICAL", 0.012, 0.031, 0.063, 0.65, 0.012, 0.031, 0.063, 0)

    local hmask = hero.CreateMaskTexture and hero:CreateMaskTexture()
    if hmask then
        hmask:SetTexture(SHEET_MEDIA .. "HeroMask")
        hmask:SetAllPoints(hero)
        for _, t in ipairs({ bg, U.heroArt, shade, shadeR, shadeB }) do
            if t.AddMaskTexture then t:AddMaskTexture(hmask) end
        end
    end
    Round9(hero, "RoundRim", 1438, 500, 10, "BORDER", 5):SetColor(0.94, 0.78, 0.38, 0.30)

    U.hEyebrow = H.Txt(hero, F.CB, 13.5, C.GOLD, "LEFT")
    U.hEyebrow:SetPoint("TOPLEFT", 40, -34)
    U.hTitle = H.Txt(hero, F.CB, 54, { 0.97, 0.93, 0.84 }, "LEFT")
    U.hTitle:SetPoint("TOPLEFT", 40, -50)
    U.hTitle:SetWidth(820)
    U.hMeta = H.Txt(hero, F.B, 17.5, C.TEXT_HI, "LEFT")
    U.hMeta:SetPoint("TOPLEFT", 40, -118)

    U.hChipItems = Chip(hero, 190, Azaath.L("0 ITENS", "0 ITEMS"), C.GOLD)
    U.hChipItems:SetPoint("TOPLEFT", 40, -143)
    U.hChipType = Chip(hero, 98, Azaath.L("MASMORRA", "DUNGEON"), C.TEXT_HI)
    U.hChipType:SetPoint("LEFT", U.hChipItems, "RIGHT", 8, 0)
    U.hChipQuests = Chip(hero, 122, Azaath.L("0 MISSÕES", "0 QUESTS"), C.CYAN)
    U.hChipQuests:SetPoint("LEFT", U.hChipType, "RIGHT", 8, 0)

    U.mapBtn = Btn(hero, 132, 36, Azaath.L("ONDE FICA", "LOCATION"), true, "DIconPin")
    U.mapBtn:SetPoint("TOPRIGHT", -244, -26)
    U.mapBtn:SetScript("OnClick", function()
        local d = U.dungeon
        if not (d and U.mapBtn.enabled) then return end
        PlayClick()
        local sheet = Azaath:GetModule("Sheet")
        if sheet and sheet.Close then sheet:Close() end
        local wm = Azaath:GetModule("WorldMap")
        if wm and wm.api and wm.api.FocusDungeon then
            wm.api.FocusDungeon(d.name, d.area, DName(d), d.raid)
        elseif wm and wm.Open then
            wm:Open(d.area)
        end
    end)
    U.mapBtn:HookScript("OnEnter", function(self)
        local d = U.dungeon
        if not d then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(DName(d), 1, 0.85, 0.35)
        if self.exactLoc then
            GameTooltip:AddLine(d.raid and Azaath.L("Mostrar a entrada da raide no mapa", "Show raid entrance on the map") or Azaath.L("Mostrar a entrada da masmorra no mapa", "Show dungeon entrance on the map"), 0.9, 0.9, 0.9, true)
        elseif self.enabled then
            GameTooltip:AddLine(Azaath.L("Mostrar a região da masmorra no mapa (portal exato não registrado)", "Show dungeon region on the map (exact portal unrecorded)"), 0.85, 0.85, 0.75, true)
        else
            GameTooltip:AddLine(Azaath.L("Localização no mapa indisponível", "Map location unavailable"), 0.65, 0.65, 0.65, true)
        end
        GameTooltip:Show()
    end)
    U.mapBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    -- Botão comum dentro da ficha: colocar SecureActionButtonTemplate aqui tornava
    -- AzaathUISheet inteiro protegido e impedia abrir/fechar Santuário/Talentos em combate.
    -- O clique seguro da Blizzard usa um overlay flutuante em UIParent ao passar o mouse.
    U.queueBtn = Btn(hero, 170, 36, Azaath.L("ENTRAR NA FILA", "JOIN QUEUE"), false, "DIconQueue")
    U.queueBtn:SetPoint("TOPRIGHT", -71, -26)
    U.queueBtn:RegisterForClicks("AnyUp")
    local function ResolveLFGButton()
        for _, name in ipairs({ "LFDMicroButton", "LFGMicroButton" }) do
            local btn = _G[name]
            if btn and btn.Click then return name end
        end
    end
    local function SyncQueueAttr(overlay)
        local shown = (_G.PVEFrame and _G.PVEFrame:IsShown())
            or (_G.LFGParentFrame and _G.LFGParentFrame:IsShown())
            or (_G.LFDParentFrame and _G.LFDParentFrame:IsShown())
        if _G.InCombatLockdown and _G.InCombatLockdown() then return shown, nil end
        local target = (not shown) and ResolveLFGButton() or nil
        if overlay then
            overlay:SetAttribute("type1", target and "macro" or nil)
            overlay:SetAttribute("macrotext1", target and ("/click " .. target) or nil)
        end
        return shown, target
    end
    local function ShowQueueTooltip(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        GameTooltip:SetText(Azaath.L("Localizador de Grupos", "Group Finder"), 1, 0.85, 0.35)
        local key = _G.GetBindingKey and (_G.GetBindingKey("TOGGLEGROUPFINDER") or _G.GetBindingKey("TOGGLELFGPARENT"))
        local suffix = (key and key ~= "") and format(" (%s)", key) or Azaath.L(" (tecla I)", " (key I)")
        GameTooltip:AddLine(Azaath.L("Abre o painel do Localizador de Grupos da Blizzard", "Opens Blizzard's Group Finder panel") .. suffix .. ".", 0.9, 0.9, 0.9, true)
        GameTooltip:Show()
    end
    local function RunQueueFallback(alreadyOpen, viaBlizz)
        PlayClick()
        if not alreadyOpen and not viaBlizz then
            if _G.PVEFrame_ToggleFrame then pcall(_G.PVEFrame_ToggleFrame, "GroupFinderFrame")
            elseif _G.ToggleLFGParentFrame then pcall(_G.ToggleLFGParentFrame)
            elseif _G.ToggleLFDParentFrame then pcall(_G.ToggleLFDParentFrame)
            elseif _G.ToggleLFG then pcall(_G.ToggleLFG)
            elseif Azaath.MicroMenuAPI and Azaath.MicroMenuAPI.ToggleGroupFinder then
                pcall(Azaath.MicroMenuAPI.ToggleGroupFinder, "LeftButton")
            end
        end
        local sheet = Azaath:GetModule("Sheet")
        if sheet and sheet.Close then sheet:Close() end
    end
    local function DetachQueueSecure()
        local o = U.queueSecure
        if not o or (_G.InCombatLockdown and _G.InCombatLockdown()) then return end
        o.owner = nil
        o:Hide()
        o:ClearAllPoints()
        o:SetAttribute("type1", nil)
        o:SetAttribute("macrotext1", nil)
    end
    U.DetachQueueSecure = DetachQueueSecure
    local function EnsureQueueSecure()
        if U.queueSecure or (_G.InCombatLockdown and _G.InCombatLockdown()) then return U.queueSecure end
        local o = CreateFrame("Button", "AzaathUIDungeonQueueSecure", UIParent, "SecureActionButtonTemplate")
        o:SetFrameStrata("DIALOG")
        o:SetFrameLevel(200)
        o:RegisterForClicks("AnyUp", "AnyDown")
        o:SetAttribute("useOnKeyDown", false)
        o:Hide()
        o:SetScript("OnEnter", function(self)
            local owner = self.owner
            if owner and owner.SetHover then owner:SetHover(true) end
            ShowQueueTooltip(owner or self)
        end)
        o:SetScript("OnLeave", function(self)
            local owner = self.owner
            if owner and owner.SetHover then owner:SetHover(false) end
            GameTooltip:Hide()
            DetachQueueSecure()
        end)
        o:SetScript("PreClick", function(self)
            local shown, target = SyncQueueAttr(self)
            self.azAlreadyOpen = shown and true or false
            self.azViaBlizz = (self:GetAttribute("type1") ~= nil) or (target ~= nil)
        end)
        o:SetScript("PostClick", function(self, _, down)
            if down then return end
            DetachQueueSecure()
            RunQueueFallback(self.azAlreadyOpen, self.azViaBlizz)
        end)
        U.queueSecure = o
        return o
    end
    local function AttachQueueSecure(owner)
        if (_G.InCombatLockdown and _G.InCombatLockdown()) or not owner or not owner:IsVisible() then return end
        local o = EnsureQueueSecure()
        if not o then return end
        local l, t = owner:GetLeft(), owner:GetTop()
        if not (l and t) then return end
        local s = owner:GetEffectiveScale() / o:GetEffectiveScale()
        o:ClearAllPoints()
        o:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * s, t * s)
        o:SetSize(owner:GetWidth() * s, owner:GetHeight() * s)
        o.owner = owner
        SyncQueueAttr(o)
        o:Show()
    end
    U.queueBtn:SetScript("OnClick", function()
        local shown = SyncQueueAttr(nil)
        RunQueueFallback(shown and true or false, false)
    end)
    U.queueBtn:HookScript("OnEnter", function(self)
        ShowQueueTooltip(self)
        AttachQueueSecure(self)
    end)
    U.queueBtn:HookScript("OnLeave", function()
        if not (U.queueSecure and U.queueSecure:IsShown() and U.queueSecure:IsMouseOver()) then
            GameTooltip:Hide()
        end
    end)
    U.queueBtn:SetScript("OnHide", DetachQueueSecure)
    U.favBtn = CreateFrame("Button", nil, hero)
    U.favBtn:SetSize(36, 36)
    U.favBtn:SetPoint("TOPRIGHT", -26, -26)
    U.favBtn.fill, U.favBtn.rim = RoundBox(U.favBtn, 36, 36, 6, { 0.10, 0.09, 0.05 }, 0.95, { 0.94, 0.78, 0.38 }, 0.45, "BACKGROUND", 1)
    U.favBtn.icon = U.favBtn:CreateTexture(nil, "ARTWORK")
    StarTex(U.favBtn.icon, 18)
    U.favBtn.icon:SetPoint("CENTER")
    U.favBtn:SetScript("OnClick", function()
        local d = U.dungeon
        if not d then return end
        PlayClick()
        U.fav[d.name] = (not U.fav[d.name]) and true or nil
        PaintHero(); PaintList()
    end)

    local rail = CreateFrame("Frame", nil, hero)
    rail:SetPoint("TOPRIGHT", -26, -88)
    rail:SetSize(352, 388)
    RoundBox(rail, 352, 388, 8, { 0.020, 0.047, 0.086 }, 0.88, { 0.94, 0.78, 0.38 }, 0.24, "BACKGROUND", -4)
    local rh = H.Txt(rail, F.CB, 13, C.GOLD, "LEFT")
    U.bossesHdr = rh
    rh:SetPoint("TOPLEFT", 16, -16)
    rh:SetText(Azaath.L("CHEFES", "BOSSES"))
    U.castCount = H.Txt(rail, F.B, 13, C.MUTED, "RIGHT")
    U.castCount:SetPoint("TOPRIGHT", -52, -16)
    U.bossPrev = CreateFrame("Button", nil, rail)
    U.bossPrev:SetSize(16, 18)
    U.bossPrev:SetPoint("TOPRIGHT", -38, -13)
    U.bossPrev.icon = Caret(U.bossPrev, 9, math.pi / 2, C.MUTED, 0.75)
    U.bossPrev.icon:SetPoint("CENTER")
    U.bossNext = CreateFrame("Button", nil, rail)
    U.bossNext:SetSize(16, 18)
    U.bossNext:SetPoint("TOPRIGHT", -17, -13)
    U.bossNext.icon = Caret(U.bossNext, 9, -math.pi / 2, C.MUTED, 0.75)
    U.bossNext.icon:SetPoint("CENTER")
    U.bossPrev:SetScript("OnClick", function()
        if U.bOff <= 0 then return end
        PlayClick(); U.bOff = max(0, U.bOff - BOSS_ROWS); PaintBosses()
    end)
    U.bossNext:SetScript("OnClick", function()
        local n = U.dungeon and #U.dungeon.bosses or 0
        if U.bOff + BOSS_ROWS >= n then return end
        PlayClick(); U.bOff = min(max(0, n - BOSS_ROWS), U.bOff + BOSS_ROWS); PaintBosses()
    end)
    local rline = rail:CreateTexture(nil, "BORDER", nil, 1)
    rline:SetPoint("TOPLEFT", 16, -46); rline:SetPoint("TOPRIGHT", -16, -46); rline:SetHeight(1)
    rline:SetColorTexture(0.94, 0.78, 0.38, 0.14)
    U.bossRows = {}
    for i = 1, BOSS_ROWS do U.bossRows[i] = MakeBossRow(rail, i) end
    rail:EnableMouseWheel(true)
    rail:SetScript("OnMouseWheel", function(_, delta)
        local bosses = U.dungeon and U.dungeon.bosses or {}
        local maxOff = max(0, #bosses - BOSS_ROWS)
        U.bOff = min(maxOff, max(0, U.bOff - delta))
        PaintBosses()
    end)

    local stats = CreateFrame("Frame", nil, hero)
    stats:SetPoint("BOTTOMLEFT", 40, 26)
    stats:SetSize(560, 46)
    local defs = {
        { "NÍVEL",   "LEVEL",  "statLevel" },
        { "CHEFES",  "BOSSES", "statBoss" },
        { "MISSÕES", "QUESTS", "statQuest" },
        { "ITENS",   "ITEMS",  "statItems" },
        { "PÁGINA",  "PAGE",   "statPage" },
    }
    local x = 0
    for _, def in ipairs(defs) do
        local f = CreateFrame("Frame", nil, stats)
        f:SetPoint("TOPLEFT", x, 0)
        f:SetSize(104, 44)
        local l = H.Txt(f, F.B, 14, C.MUTED, "LEFT")
        l:SetPoint("TOPLEFT", 0, 0)
        l:SetText(Azaath.L(def[1], def[2]))
        f.label, f.loc = l, def
        local v = H.Txt(f, F.C, 21, C.GOLD_HI, "LEFT")
        v:SetPoint("TOPLEFT", 0, -17)
        f.value = v
        U[def[3]] = f
        if x > 0 then
            local sep = f:CreateTexture(nil, "BORDER")
            sep:SetSize(1, 26)
            sep:SetPoint("LEFT", -8, -6)
            sep:SetColorTexture(0.94, 0.78, 0.38, 0.18)
        end
        x = x + 112
    end
    U.hero = hero
end

local function MakeCard(parent, i)
    local c = CreateFrame("Button", nil, parent)
    local col = (i - 1) % CARD_COLS
    c:SetSize(451, 170)
    c:SetPoint("TOPLEFT", 26 + col * 466, -140)
    c.shadow = c:CreateTexture(nil, "BACKGROUND", nil, -2)
    c.shadow:SetTexture(SHEET_MEDIA .. "CardShadow")
    c.shadow:SetPoint("TOPLEFT", -7, 7)
    c.shadow:SetSize(465, 184)
    c.shadow:SetAlpha(0.85)
    c.hoverGlow = c:CreateTexture(nil, "BACKGROUND", nil, -2)
    c.hoverGlow:SetTexture(SHEET_MEDIA .. "SlotAura")
    c.hoverGlow:SetBlendMode("ADD")
    c.hoverGlow:SetPoint("TOPLEFT", -10, 10)
    c.hoverGlow:SetPoint("BOTTOMRIGHT", 10, -10)
    c.hoverGlow:SetVertexColor(0.30, 0.85, 1, 1)
    c.hoverGlow:SetAlpha(0)
    local bg = c:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetTexture(SHEET_MEDIA .. "CardFill")
    bg:SetAllPoints()
    c.rim = c:CreateTexture(nil, "BORDER", nil, 2)
    c.rim:SetTexture(SHEET_MEDIA .. "CardRim")
    c.rim:SetAllPoints()
    c.rim:SetVertexColor(0.47, 0.65, 0.80, 0.62)
    c.gloss = c:CreateTexture(nil, "ARTWORK", nil, -1)
    c.gloss:SetTexture(SHEET_MEDIA .. "CardGloss")
    c.gloss:SetAllPoints()
    c.gloss:SetAlpha(0.55)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(78, 78)
    c.icon:SetPoint("TOPLEFT", 18, -22)
    local ib = CreateFrame("Frame", nil, c)
    ib:SetSize(80, 80)
    ib:SetPoint("CENTER", c.icon, "CENTER")
    c.iconBd = Round9(ib, "RoundRim", 80, 80, 6, "BORDER", 2)
    c.iconBd:SetColor(0.47, 0.65, 0.80, 0.30)
    MaskTex(c.icon, "IconMask", c)
    c.name = H.Txt(c, F.B, 17, C.CREAM, "LEFT")
    c.name:SetPoint("TOPLEFT", 108, -24)
    c.name:SetPoint("RIGHT", -72, 0)
    c.sub = H.Txt(c, F.B, 14, SUB, "LEFT")
    c.sub:SetPoint("TOPLEFT", 108, -56)
    c.sub:SetPoint("RIGHT", -76, 0)
    c.ilvlBg = CreateFrame("Frame", nil, c)
    c.ilvlBg:SetSize(68, 22)
    c.ilvlBg:SetPoint("TOPLEFT", 108, -74)
    c.ilvlBg.fill, c.ilvlBg.rim = RoundBox(c.ilvlBg, 68, 22, 3, { 0.94, 0.78, 0.38 }, 0.06, { 0.94, 0.78, 0.38 }, 0.24, "BACKGROUND", 1)
    c.ilvl = H.Txt(c.ilvlBg, F.B, 13, C.GOLD, "CENTER")
    c.ilvl:SetPoint("CENTER")
    c.ring = c:CreateTexture(nil, "ARTWORK")
    c.ring:SetSize(56, 56)
    c.ring:SetPoint("TOPRIGHT", -16, -12)
    c.pct = H.Txt(c, F.B, 16.5, { 0.79, 0.96, 1.00 }, "CENTER")
    c.pct:SetPoint("CENTER", c.ring, "CENTER", 0, 7)
    c.queda = H.Txt(c, F.B, 11.5, { 0.62, 0.72, 0.78 }, "CENTER")
    c.queda:SetPoint("CENTER", c.ring, "CENTER", 0, -14)
    c.queda:SetText("queda")
    local line = c:CreateTexture(nil, "BORDER", nil, 1)
    line:SetPoint("BOTTOMLEFT", 18, 38); line:SetPoint("BOTTOMRIGHT", -16, 38); line:SetHeight(1)
    line:SetColorTexture(0.47, 0.65, 0.80, 0.10)
    c.favBtn = CreateFrame("Button", nil, c)
    c.favBtn:SetSize(96, 22)
    c.favBtn:SetPoint("BOTTOMLEFT", 12, 5)
    c.favIcon = c.favBtn:CreateTexture(nil, "ARTWORK")
    StarTex(c.favIcon, 11)
    c.favIcon:SetPoint("LEFT", 6, 0)
    c.favIcon:SetVertexColor(0.48, 0.62, 0.70, 1)
    c.favText = H.Txt(c.favBtn, F.B, 13, C.MUTED, "LEFT")
    c.favText:SetPoint("LEFT", 20, 0)
    c.favText:SetText("Favoritar")
    c.favBtn:SetScript("OnClick", function()
        local it = c.item
        local idr = it and Azaath:GetModule("ItemDrops")
        if not idr then return end
        PlayClick()
        idr:ToggleFavorite(it.id)
        PaintItems()
    end)
    c.up = CreateFrame("Frame", nil, c)
    c.up:SetSize(104, 24)
    c.up:SetPoint("BOTTOMRIGHT", -14, 9)
    c.up.fill, c.up.rim = RoundBox(c.up, 104, 24, 4, { 0.09, 0.24, 0.14 }, 0.55, { 0.56, 0.89, 0.64 }, 0.38, "BACKGROUND", 1)
    c.up.icon = Caret(c.up, 7, 0, { 0.56, 0.89, 0.64 }, 1)
    c.up.icon:SetPoint("LEFT", 8, 0)
    c.up.label = H.Txt(c.up, F.B, 11.5, { 0.56, 0.89, 0.64 }, "CENTER")
    c.up.label:SetPoint("CENTER", 6, 0)
    c.up.label:SetText("MELHORA")
    c.up:Hide()
    c.runs = H.Txt(c, F.B, 13, C.MUTED, "RIGHT")
    c.runs:SetPoint("BOTTOMRIGHT", -16, 13)
    c:SetScript("OnEnter", function(self)
        self.rim:SetVertexColor(0.38, 0.90, 0.98, 0.95)
        self.gloss:SetAlpha(1)
        self.shadow:SetAlpha(1)
        self.hoverGlow:SetAlpha(0.32)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local ok = pcall(GameTooltip.SetItemByID, GameTooltip, self.item.id)
        if not ok then GameTooltip:SetText(self.name:GetText() or "") end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function(self)
        local qc = self._qc or { 0.47, 0.65, 0.80 }
        self.rim:SetVertexColor(qc[1], qc[2], qc[3], self._rimA or 0.62)
        self.gloss:SetAlpha(0.55)
        self.shadow:SetAlpha(0.85)
        self.hoverGlow:SetAlpha(0)
        GameTooltip:Hide()
    end)
    c:SetScript("OnMouseDown", function(self)
        self.rim:SetVertexColor(0.56, 0.96, 1.00, 1)
        self.gloss:SetAlpha(1)
        self.shadow:SetAlpha(1)
        self.hoverGlow:SetAlpha(0.45)
    end)
    c:SetScript("OnMouseUp", function(self)
        if self:IsMouseOver() then
            self.rim:SetVertexColor(0.38, 0.90, 0.98, 0.95)
            self.gloss:SetAlpha(1)
            self.hoverGlow:SetAlpha(0.32)
        end
    end)
    c:SetScript("OnClick", function(self)
        if not self.item then return end
        if _G.IsModifiedClick and _G.IsModifiedClick("CHATLINK") and SD.LinkItemToChat then
            local e = ItemInfo(self.item.id)
            SD.LinkItemToChat(e or { id = self.item.id, name = self.name:GetText() })
        end
    end)
    return c
end

local function MakeQuestRow(parent, i)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(1386, 44)
    r:SetPoint("TOPLEFT", 26, -128 - (i - 1) * 44)
    r.fill, r.rim = RoundBox(r, 1386, 40, 5, { 0.055, 0.11, 0.19 }, 0.80, { 0.55, 0.72, 0.85 }, 0.12, "BACKGROUND", 1)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(26, 26)
    r.icon:SetPoint("LEFT", 10, 0)
    MaskTex(r.icon, "IconMask", r)
    r.name = H.Txt(r, F.B, 16, C.CREAM, "LEFT")
    r.name:SetPoint("TOPLEFT", 46, -4)
    r.name:SetPoint("RIGHT", -330, 0)
    r.sub = H.Txt(r, F.B, 14, SUB, "LEFT")
    r.sub:SetPoint("TOPLEFT", 46, -24)
    r.sub:SetPoint("RIGHT", -244, 0)
    r.tag = H.Txt(r, F.CB, 12, C.CYAN, "RIGHT")
    r.tag:SetPoint("RIGHT", -146, 0)
    r.map = H.Pill(r, 124, 28, "ONDE PEGAR", 12, C.GOLD, "PillN", 28 / 54)
    r.map:SetPoint("RIGHT", -10, 0)
    r.map:SetScript("OnClick", function(self)
        local v = self:GetParent().quest
        if v then M.QuestOnMap(v) end
    end)
    r:SetScript("OnEnter", function(self)
        if not self.quest then return end
        M.QuestTooltip(self, self.quest)
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        if self.quest then M.QuestClick(self.quest) end
    end)
    return r
end

local function BuildClassMenu()
    local m = CreateFrame("Frame", nil, UIParent)
    local mh = 4 + 10 * 26 + 6
    m:SetSize(230, mh)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    RoundBox(m, 230, mh, 8, { 0.020, 0.040, 0.070 }, 0.98, { 0.94, 0.78, 0.38 }, 0.40, "BACKGROUND", 1)
    local classes = { "ALL", "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
    for i, cls in ipairs(classes) do
        local r = CreateFrame("Button", nil, m)
        r:SetSize(222, 26)
        r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 26)
        r.text = H.Txt(r, F.B, 15, C.TEXT_HI, "LEFT")
        r.text:SetPoint("LEFT", 8, 0)
        r.text:SetText(ClassName(cls))
        r:SetScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
        r:SetScript("OnLeave", function(self) self.text:SetTextColor(C.TEXT_HI[1], C.TEXT_HI[2], C.TEXT_HI[3]) end)
        r:SetScript("OnClick", function()
            U.class = cls
            if Azaath.db then Azaath.db.dungeonClass = cls end
            m:Hide()
            PaintHero(); PaintLoot()
        end)
        m["row" .. i] = r
    end
    m:Hide()
    return m
end

local function ToggleClassMenu(anchor)
    if not U.classMenu then U.classMenu = BuildClassMenu() end
    local m = U.classMenu
    if m:IsShown() then m:Hide() return end
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    m:Show()
end

local function BuildLoot(art)
    local p = Panel(art, 448, 688, 1438, 364)
    U.lootEyebrow = H.Txt(p, F.CB, 13.5, C.GOLD, "LEFT")
    U.lootEyebrow:SetPoint("TOPLEFT", 26, -18)
    U.lootTitle = H.Txt(p, F.CB, 27, C.CREAM, "LEFT")
    U.lootTitle:SetPoint("TOPLEFT", 26, -34)
    U.lootTitle:SetWidth(900)
    U.lootSub = H.Txt(p, F.B, 16, C.MUTED, "LEFT")
    U.lootSub:SetPoint("TOPLEFT", 26, -72)

    U.tabs = {}
    U.tabs.quests = Tab(p, 140, 36, Azaath.L("MISSÕES", "QUESTS"))
    U.tabs.quests:SetPoint("TOPRIGHT", -24, -20)
    U.tabs.loot = Tab(p, 140, 36, Azaath.L("ESPÓLIO", "LOOT"))
    U.tabs.loot:SetPoint("RIGHT", U.tabs.quests, "LEFT", -8, 0)
    U.tabs.loot:SetScript("OnClick", function()
        if U.mode == "loot" then return end
        PlayClick()
        U.mode, U.lOff = "loot", 0
        PaintLoot()
    end)
    U.tabs.quests:SetScript("OnClick", function()
        if U.mode == "quests" then return end
        PlayClick()
        U.mode, U.qOff = "quests", 0
        PaintLoot()
    end)

    U.heroFilter = CreateFrame("Frame", nil, p)
    U.heroFilter:SetPoint("TOPLEFT", 26, -96)
    U.heroFilter:SetSize(1386, 30)

    local lbl = H.Txt(U.heroFilter, F.B, 13, C.MUTED, "LEFT")
    U.classLbl = lbl
    lbl:SetPoint("LEFT", 0, 0)
    lbl:SetText(Azaath.L("CLASSE", "CLASS"))
    U.classBtn = CaretPill(U.heroFilter, 180, 30, "")
    U.classBtn:SetPoint("LEFT", 56, 0)
    U.classBtn:SetScript("OnClick", function() PlayClick(); ToggleClassMenu(U.classBtn) end)
    U.onlyBtn = CheckPill(U.heroFilter, 220, 30, Azaath.L("Só o que eu uso", "Usable only"))
    U.onlyBtn:SetPoint("LEFT", 246, 0)
    U.onlyBtn:SetScript("OnClick", function()
        PlayClick()
        U.onlyMine = not U.onlyMine
        U.onlyBtn:SetChecked(U.onlyMine)
        U.lOff = 0
        PaintItems()
    end)
    U.upBtn = CheckPill(U.heroFilter, 200, 30, Azaath.L("Só melhorias", "Upgrades only"))
    U.upBtn:SetPoint("LEFT", 476, 0)
    U.upBtn:SetScript("OnClick", function()
        PlayClick()
        U.onlyUp = not U.onlyUp
        U.upBtn:SetChecked(U.onlyUp)
        U.lOff = 0
        PaintItems()
    end)
    U.sortItem = CaretPill(U.heroFilter, 160, 30, "QUEDA")
    U.sortItem:SetPoint("RIGHT", 0, 0)
    U.sortItem:SetScript("OnClick", function()
        U.itemSort = U.itemSort == "pct" and "name" or (U.itemSort == "name" and "ilvl" or "pct")
        PaintItems()
    end)
    local filterLine = U.heroFilter:CreateTexture(nil, "BORDER", nil, 1)
    filterLine:SetPoint("BOTTOMLEFT", 0, 0); filterLine:SetPoint("BOTTOMRIGHT", 0, 0); filterLine:SetHeight(1)
    filterLine:SetColorTexture(0.47, 0.65, 0.80, 0.12)

    U.cards = {}
    for i = 1, CARD_ROWS * CARD_COLS do U.cards[i] = MakeCard(p, i) end
    U.questRows = {}
    for i = 1, QUEST_ROWS do U.questRows[i] = MakeQuestRow(p, i) end

    local fl = p:CreateTexture(nil, "BORDER", nil, 1)
    fl:SetPoint("BOTTOMLEFT", 26, 12); fl:SetPoint("BOTTOMRIGHT", -26, 12); fl:SetHeight(1)
    fl:SetColorTexture(0.47, 0.65, 0.80, 0.08)
    local f1 = H.Txt(p, F.B, 12.5, C.MUTED, "LEFT")
    U.footChatHint = f1
    f1:SetPoint("BOTTOMLEFT", 26, 16)
    f1:SetText(Azaath.L("SHIFT + CLIQUE LINKA NO CHAT   ·", "SHIFT + CLICK LINKS IN CHAT   ·"))
    local fstar = p:CreateTexture(nil, "ARTWORK")
    StarTex(fstar, 10)
    fstar:SetPoint("BOTTOMLEFT", 270, 17)
    fstar:SetVertexColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 0.85)
    local f1b = H.Txt(p, F.B, 12.5, C.MUTED, "LEFT")
    U.footFavHint = f1b
    f1b:SetPoint("BOTTOMLEFT", 282, 16)
    f1b:SetText(Azaath.L("FAVORITAR", "FAVORITE"))
    U.footItems = H.Txt(p, F.B, 12.5, C.MUTED, "RIGHT")
    U.footItems:SetPoint("BOTTOMRIGHT", -26, 16)
    U.footItems:SetText(Azaath.L("0 ITENS · 0 CONJUNTO · 0 COLECIONÁVEIS", "0 ITEMS · 0 SET · 0 COLLECTIBLES"))

    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        if U.mode == "quests" then
            local maxOff = max(0, #(U.questList or {}) - QUEST_ROWS)
            U.qOff = min(maxOff, max(0, U.qOff - delta))
            PaintQuests()
        else
            local maxOff = max(0, #(U.itemList or {}) - CARD_ROWS * CARD_COLS)
            U.lOff = min(maxOff, max(0, U.lOff - delta * CARD_COLS))
            PaintItems()
        end
    end)

    U.classBtn.label:SetText(Azaath.Upper(ClassName(U.class)))
    U.onlyBtn:SetChecked(U.onlyMine)
    U.upBtn:SetChecked(U.onlyUp)
end

--------------------------------------------------------------------------------
-- Página
--------------------------------------------------------------------------------
local function BuildPageImpl(parent, cw, ch)
    if not parent or parent.dungeons then return end
    SD = Azaath:GetModule("SheetDrops")
    if not (SD and SD.H and SD.GetFonts and SD:GetFonts().B) then
        error("a aba Drops precisa ser montada antes da aba Masmorras")
    end
    H, C, QC = SD.H, SD.C, SD.QUALITY_COLORS
    F = SD:GetFonts()
    U.page = parent
    parent.dungeons = true
    local playerClass = select(2, UnitClass("player")) or "ALL"
    if Azaath.db then
        -- a primeira versão gravava a classe de teste (Guerreiro); recompõe uma vez com a classe do jogador
        if not Azaath.db.dungeonClassV2 then
            Azaath.db.dungeonClass = playerClass
            Azaath.db.dungeonClassV2 = true
        end
        U.class = Azaath.db.dungeonClass or playerClass
    else
        U.class = playerClass
    end
    U.fav = (Azaath.db and Azaath.db.dungeonFav) or {}
    if Azaath.db and not Azaath.db.dungeonFav then Azaath.db.dungeonFav = U.fav end

    local root = parent:GetParent() and parent:GetParent():GetParent() or UIParent
    local art = CreateFrame("Frame", nil, parent)
    art:SetSize(ART_W, ART_H)
    art:SetPoint("CENTER", root, "CENTER", 0, 0)
    art:SetFrameLevel(parent:GetFrameLevel())
    local function Fit()
        local w, h = root:GetWidth(), root:GetHeight()
        if not (w and h and w > 0 and h > 0) then w, h = UIParent:GetWidth(), UIParent:GetHeight() end
        art:SetScale(max(w / ART_W, h / ART_H))
    end
    Fit()
    parent:HookScript("OnShow", function() Fit(); M:Refresh() end)

    local bg = art:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetTexture(SHEET_MEDIA .. "ProfessionsBG")
    bg:SetTexCoord(0, ART_W / 2048, 0, ART_H / 2048)
    bg:SetAllPoints(art)
    local veil = art:CreateTexture(nil, "BACKGROUND", nil, 0)
    veil:SetAllPoints(art)
    veil:SetColorTexture(0.01, 0.024, 0.042, 0.24)

    local strip = art:CreateTexture(nil, "BACKGROUND", nil, 1)
    strip:SetPoint("TOPLEFT", 0, -96)
    strip:SetPoint("TOPRIGHT", 0, -96)
    strip:SetHeight(72)
    Grad(strip, "VERTICAL", 0.02, 0.04, 0.07, 0.97, 0.02, 0.04, 0.07, 0.45)
    local stripLine = art:CreateTexture(nil, "BORDER", nil, 1)
    stripLine:SetPoint("TOPLEFT", 0, -96)
    stripLine:SetPoint("TOPRIGHT", 0, -96)
    stripLine:SetHeight(1)
    stripLine:SetColorTexture(0.94, 0.78, 0.38, 0.10)

    BuildBar(art)
    BuildCatalog(art)
    BuildHero(art)
    BuildLoot(art)

    local ev, pending = CreateFrame("Frame", nil, parent), 0
    for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
                         "GET_ITEM_INFO_RECEIVED", "QUEST_DATA_LOAD_RESULT", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN",
                         "GROUP_ROSTER_UPDATE", "UNIT_QUEST_LOG_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            if U.DetachQueueSecure then U.DetachQueueSecure() end
            return
        elseif event == "PLAYER_REGEN_ENABLED" then
            local o = U.queueSecure
            if o and o:IsShown() and (not U.queueBtn or not U.queueBtn:IsVisible() or not o:IsMouseOver()) then
                if U.DetachQueueSecure then U.DetachQueueSecure() end
            end
            return
        end
        pending = 0.2
        for _, d in ipairs(catalog or {}) do d._usable = nil; d._extra = nil end
    end)
    ev:SetScript("OnUpdate", function(_, el)
        if pending > 0 then
            pending = pending - el
            if pending <= 0 and parent:IsShown() then
                PaintHero(); PaintLoot(); PaintList()
            end
        end
    end)
    M:Refresh()
    Azaath:RegisterRelocalize(function()
        if U.searchHint then U.searchHint:SetText(Azaath.L("Buscar masmorra, chefe ou item...", "Search dungeon, boss, or item...")) end
        for _, p in pairs(U.pills or {}) do
            if p.loc and p.label then p.label:SetText(Azaath.L(p.loc[2], p.loc[3])) end
        end
        if U.favPill and U.favPill.label then U.favPill.label:SetText(Azaath.L("Minha lista", "My list")) end
        if U.catHdr then U.catHdr:SetText(Azaath.L("CATÁLOGO", "CATALOG")) end
        if U.sortBtn and U.sortBtn.label then
            U.sortBtn.label:SetText(Azaath.L("ORDEM ", "SORT ") .. (U.sort == "level" and Azaath.L("NÍVEL", "LEVEL") or (U.sort == "name" and Azaath.L("NOME", "NAME") or Azaath.L("CHEFES", "BOSSES"))))
        end
        if U.footScroll then U.footScroll:SetText(Azaath.L("ROLE PARA VER MAIS", "SCROLL FOR MORE")) end
        if U.mapBtn and U.mapBtn.label then U.mapBtn.label:SetText(Azaath.L("ONDE FICA", "LOCATION")) end
        if U.queueBtn and U.queueBtn.label then U.queueBtn.label:SetText(Azaath.L("ENTRAR NA FILA", "JOIN QUEUE")) end
        if U.bossesHdr then U.bossesHdr:SetText(Azaath.L("CHEFES", "BOSSES")) end
        for _, k in ipairs({ "statLevel", "statBoss", "statQuest", "statItems", "statPage" }) do
            local st = U[k]
            if st and st.loc and st.label then st.label:SetText(Azaath.L(st.loc[1], st.loc[2])) end
        end
        if U.classLbl then U.classLbl:SetText(Azaath.L("CLASSE", "CLASS")) end
        if U.onlyBtn and U.onlyBtn.label then U.onlyBtn.label:SetText(Azaath.L("Só o que eu uso", "Usable only")) end
        if U.upBtn and U.upBtn.label then U.upBtn.label:SetText(Azaath.L("Só melhorias", "Upgrades only")) end
        if U.footChatHint then U.footChatHint:SetText(Azaath.L("SHIFT + CLIQUE LINKA NO CHAT   ·", "SHIFT + CLICK LINKS IN CHAT   ·")) end
        if U.footFavHint then U.footFavHint:SetText(Azaath.L("FAVORITAR", "FAVORITE")) end
        M:Refresh()
    end)
end

function M:BuildPage(parent, cw, ch)
    local ok, err = pcall(BuildPageImpl, parent, cw, ch)
    if not ok then
        Azaath:Print(Azaath.L("Masmorras: falha ao montar a aba: ", "Dungeons: failed to build tab: ") .. tostring(err))
        if Azaath.LogError then Azaath.LogError(Azaath.L("Masmorras: ", "Dungeons: ") .. tostring(err)) end
    end
end

function M:Refresh()
    if not (U.page and U.page:IsShown()) then return end
    if not U.count then return end -- página ainda não construída (BuildPage falhou ou não rodou)
    EnsureCatalog()
    if not U.dungeon then
        local list = Filtered()
        if #list > 0 then SelectDungeon(list[1]) return end
    end
    PaintList(); PaintHero(); PaintBosses(); PaintLoot()
end

-- Abre a aba já no chefe (botão VER CHEFE da aba Drops)
function M:ShowBoss(key)
    EnsureCatalog()
    local b = key and byKey[key]
    if not b then return false end
    U.filter, U.query = "all", ""
    if U.search then
        U.search:SetText("")
        if U.searchHint then U.searchHint:Show() end
    end
    local list = Filtered()
    for i, d in ipairs(list) do
        if d == b.dungeon then U.dOff = max(0, i - floor(LIST_ROWS / 2)) break end
    end
    U.dungeon, U.boss = nil, nil
    local sheet = Azaath:GetModule("Sheet")
    if sheet and sheet.Open then sheet:Open("dungeons") end
    SelectDungeon(b.dungeon, b)
    return true
end

