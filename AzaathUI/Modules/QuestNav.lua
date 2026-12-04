--[[----------------------------------------------------------------------------
    AzaathUI - Modules/QuestNav.lua
    Navegação 3D nativa e estado espacial de missões (Fase 1):
      * Integra com C_SuperTrack e C_Navigation do cliente (16001) para
        exibir marcador 3D no estilo Azaath com altura real.
      * Se C_Navigation não retornar um frame visível, usa projeção direcional
        na tela baseada na posição do jogador, orientação (GetPlayerFacing) e
        coordenadas da missão (GetNextWaypoint / GetQuestsOnMap / QuestAreaData),
        garantindo que o losango apareça sempre.
      * Mudança de foco funciona inclusive em combate (a chamada protegida
        ao C_SuperTrack fica enfileirada para PLAYER_REGEN_ENABLED).
      * Detecta contexto espacial: Dentro / Fora, Desnível e Na área.
      * Quando o NPC do destino (quem dá / recebe a missão) tem placa visível, o
        losango vai sobre a cabeça dele (altura exata, inclusive em andares).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("QuestNav")

local _G = _G
local pcall, type, ipairs, tonumber = pcall, type, ipairs, tonumber
local floor, sqrt, atan2, abs, format = math.floor, math.sqrt, math.atan2, math.abs, string.format
local GetTime = GetTime

local NAV_IN_AREA  = (_G.Enum and _G.Enum.NavigationState and _G.Enum.NavigationState.InArea) or 2
local NAV_OCCLUDED = (_G.Enum and _G.Enum.NavigationState and _G.Enum.NavigationState.Occluded) or 1
local NAV_INVALID  = (_G.Enum and _G.Enum.NavigationState and _G.Enum.NavigationState.Invalid) or 0
local RAD2DEG = 180 / math.pi

local markerFrame, focusedQuestID, customTarget, UpdateNavigation
local navGone = false
local pendingNativeCheckAt = 0
local usingUserWaypoint = false
local pendingSuperTrack = false
-- destino escolhido pelo jogador (mapa, rastreador, cartão da rota): o avanço automático
-- do QuestRoute não pode trocá-lo. M.autoFocusing = true marca as trocas automáticas.
local userPicked, userQuestWasInLog = false, false

local function Safe(fn, ...)
    if not fn then return end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return a, b, c, d end
end

local magicState = {
    key = nil, lastReqAt = 0, lastX = 0, lastY = 0,
    job = nil, coarseJob = nil, multiJob = nil,
    hasFine = false, isCoarse = false, isFallback = false,
    nodes = nil, mapID = nil, inst = nil, idx = 1,
    totalYds = nil, remainingYds = nil, wetYds = 0,
    status = "idle", statusText = nil,
    chokepoints = nil, hubs = nil, avoided = nil,
    flightArc = nil, travelHint = nil, lastFloorZ = nil,
}

-- Helpers e estado estendido agrupados em tabela única (mantém locais do arquivo baixos)
local R = {
    surfZ = {},
    surfA = {},
    waterSpells = {
        [546] = true,    -- Water Walking (Shaman)
        [3714] = true,   -- Path of Frost (DK)
        [1706] = true,   -- Levitate (Priest)
        [1066] = true,   -- Aquatic Form (Druid)
        [118089] = true, -- Azure Water Strider
        [127271] = true, -- Crimson Water Strider
        [179244] = true, -- Chauffeured / Water
    },
    chokeLabelsPT = {
        lift     = "Pegue o elevador",
        tunnel   = "Entre no túnel",
        cave     = "Entre na caverna",
        bridge   = "Atravesse a ponte",
        gate     = "Passe pelo portão",
        pass     = "Siga pela passagem",
        building = "Passe por",
    },
    chokeLabelsEN = {
        lift     = "Take the elevator",
        tunnel   = "Enter the tunnel",
        cave     = "Enter the cave",
        bridge   = "Cross the bridge",
        gate     = "Go through the gate",
        pass     = "Follow the pass",
        building = "Pass through",
    },
    offmeshAngles = { 0, 0.785, -0.785, 1.571, -1.571, 2.356, -2.356, 3.1416 },
    offmeshRadii  = { 30, 65 },
}

-- diagnóstico (SavedVariables: AzaathUIDB.questnav.pathDiag): o último motivo do caminho mágico, só quando muda
local lastWhy
local function Why(msg)
    if msg == lastWhy or not M.db then return end
    lastWhy = msg
    M.db.pathDiag = { time = date("%H:%M:%S"), why = msg }
end

local function SetRouteStatus(status, text)
    magicState.status = status or "idle"
    magicState.statusText = text
end

local function ClearMagicPath(keepStatus)
    if Azaath.NavEngine and Azaath.NavEngine.Cancel then
        if magicState.job then pcall(Azaath.NavEngine.Cancel, magicState.job) end
        if magicState.coarseJob then pcall(Azaath.NavEngine.Cancel, magicState.coarseJob) end
        if magicState.multiJob then pcall(Azaath.NavEngine.Cancel, magicState.multiJob) end
    end
    magicState.key, magicState.lastReqAt, magicState.job, magicState.coarseJob, magicState.multiJob = nil, 0, nil, nil, nil
    magicState.hasFine, magicState.isCoarse, magicState.isFallback = false, false, false
    magicState.nodes, magicState.mapID, magicState.inst, magicState.idx = nil, nil, nil, 1
    magicState.totalYds, magicState.remainingYds, magicState.wetYds = nil, nil, 0
    magicState.chokepoints, magicState.hubs, magicState.avoided = nil, nil, nil
    magicState.flightArc, magicState.travelHint = nil, nil
    if not keepStatus then
        SetRouteStatus("idle", nil)
    end
end

function R.HasWaterWalking()
    local CA = _G.C_UnitAuras
    if CA and CA.GetPlayerAuraBySpellID then
        for sid in pairs(R.waterSpells) do
            if Safe(CA.GetPlayerAuraBySpellID, sid) then return true end
        end
    elseif _G.UnitBuff then
        for i = 1, 40 do
            local _, _, _, _, _, _, _, _, _, sid = Safe(_G.UnitBuff, "player", i)
            if not sid then break end
            if R.waterSpells[sid] then return true end
        end
    end
    return false
end

function R.SafePlayerSpeed()
    if not _G.GetUnitSpeed then return (_G.IsMounted and Safe(_G.IsMounted)) and 14 or 7 end
    local spd = Safe(_G.GetUnitSpeed, "player")
    if type(spd) ~= "number" or (_G.issecretvalue and _G.issecretvalue(spd)) then
        return (_G.IsMounted and Safe(_G.IsMounted)) and 14 or 7
    end
    return spd >= 3.5 and spd or 7
end

function R.DetectPlayerFloor(eng, pInst, pwx, pwy)
    if not (eng and eng.SurfacesAt) then return nil, nil end
    local n = Safe(eng.SurfacesAt, pInst, pwx, pwy, R.surfZ, R.surfA)
    if not n or n <= 0 then
        if magicState.lastFloorZ then
            return magicState.lastFloorZ, { magicState.lastFloorZ }
        end
        return nil, nil
    end
    local indoors = _G.IsIndoors and (Safe(_G.IsIndoors) == true) or false
    local subzone = _G.GetSubZoneText and Safe(_G.GetSubZoneText)
    if type(subzone) ~= "string" or (_G.issecretvalue and _G.issecretvalue(subzone)) then
        subzone = nil
    end
    local bestIdx, bestScore
    for i = 1, n do
        local z = R.surfZ[i]
        local mk = R.surfZ[-i] or 0
        local isWater = (mk % 2) == 1
        local isIn = (floor(mk / 2) % 2) == 1
        local score = 0
        if isIn == indoors then score = score + 100 end
        if isWater then score = score - 25 end
        if subzone and subzone ~= "" and eng.AreaName and R.surfA[i] and R.surfA[i] > 0 then
            local aname = eng.AreaName(pInst, R.surfA[i])
            if aname and aname == subzone then score = score + 150 end
        end
        if magicState.lastFloorZ then
            score = score - math.min(60, abs(z - magicState.lastFloorZ))
        elseif not indoors then
            score = score + z * 0.05
        end
        if not bestScore or score > bestScore then
            bestScore, bestIdx = score, i
        end
    end
    local chosen = bestIdx and R.surfZ[bestIdx]
    if chosen then
        magicState.lastFloorZ = chosen
        return chosen, { chosen }
    end
    return nil, nil
end

function R.BuildFindOpts(eng, pInst, pwx, pwy, twx, twy)
    local profile = _G.UnitFactionGroup and Safe(_G.UnitFactionGroup, "player")
    if profile ~= "Alliance" and profile ~= "Horde" then profile = nil end
    local style = (M.db and M.db.routeStyle) or "balanced"
    local homeHub
    if eng.HubAt and profile then
        if eng.HubAt(pInst, pwx, pwy, profile) or (twx and twy and eng.HubAt(pInst, twx, twy, profile)) then
            homeHub = true
        end
    end
    return {
        waterWalking = R.HasWaterWalking(),
        profile      = profile,
        style        = style,
        homeHub      = homeHub,
    }
end

function R.ScanChokepoints(pInst, nodes)
    local list = type(_G.PolestarNavChokepoints) == "table" and _G.PolestarNavChokepoints[pInst]
    if not (list and nodes and #nodes >= 2) then return nil end
    local hits, seen = {}, {}
    local CMap = _G.C_Map
    local cumDist = 0
    for i = 2, #nodes do
        local a, b = nodes[i - 1], nodes[i]
        local dx, dy = b.wx - a.wx, b.wy - a.wy
        local segLen = sqrt(dx * dx + dy * dy)
        local seg2 = dx * dx + dy * dy
        for cpIdx, cp in ipairs(list) do
            if not seen[cpIdx] and cp.wx and cp.wy then
                local rad = (cp.r or 10) + 10
                local t = seg2 > 0 and ((cp.wx - a.wx) * dx + (cp.wy - a.wy) * dy) / seg2 or 0
                if t < 0 then t = 0 elseif t > 1 then t = 1 end
                local px, py = a.wx + dx * t, a.wy + dy * t
                local d2 = (cp.wx - px) ^ 2 + (cp.wy - py) ^ 2
                if d2 <= rad * rad then
                    local zOK = true
                    local nz = a.wz or b.wz
                    if cp.z and nz and abs(cp.z - nz) > 22 then zOK = false end
                    if zOK then
                        seen[cpIdx] = true
                        local locName = (cp.area and CMap and CMap.GetAreaInfo and Safe(CMap.GetAreaInfo, cp.area)) or cp.name
                        local prefix = (Azaath.IsPT() and R.chokeLabelsPT[cp.kind] or R.chokeLabelsEN[cp.kind]) or Azaath.L("Siga por", "Follow")
                        local text = (locName and locName ~= "") and (prefix .. " (" .. locName .. ")") or prefix
                        if cp.kind == "lift" and cp.liftEnd then
                            text = prefix .. (cp.liftEnd == "bottom" and Azaath.L(" (subir)", " (up)") or Azaath.L(" (descer)", " (down)"))
                                .. ((locName and locName ~= "") and (" · " .. locName) or "")
                        end
                        hits[#hits + 1] = {
                            nodeIdx = i,
                            kind    = cp.kind,
                            name    = locName,
                            text    = text,
                            wx      = cp.wx,
                            wy      = cp.wy,
                            dist    = cumDist + segLen * t,
                        }
                    end
                end
            end
        end
        cumDist = cumDist + segLen
    end
    return #hits > 0 and hits or nil
end

function R.NoDataStatus(eng, pInst, fallback)
    local diag = eng and eng.partDiag and pInst and eng.partDiag[pInst]
    if diag then
        if diag.reason == "DISABLED" or diag.reason == "DEP_DISABLED" then
            return Azaath.L("Dê /reload para ativar os dados de rota", "Run /reload to enable route data")
        elseif diag.reason == "MISSING" or diag.reason == "DEP_MISSING" then
            return format(Azaath.L("Falta a pasta %s em AddOns", "Missing %s folder in AddOns"), tostring(diag.part))
        elseif diag.reason and diag.reason ~= "OK" then
            return format(Azaath.L("Erro nos dados de rota (%s)", "Route data error (%s)"), tostring(diag.reason))
        end
    end
    if InCombatLockdown and InCombatLockdown() and eng and eng.Resident and pInst and not eng.Resident(pInst) then
        return Azaath.L("Saia de combate para carregar a malha", "Leave combat to load navmesh")
    end
    return fallback
end

function R.ContinentOf(mapID)
    if not (mapID and mapID > 0) then return 0 end
    if mapID == 2652 then return 12 end
    local CMap = _G.C_Map
    if not (CMap and CMap.GetMapInfo) then return 0 end
    local cur = mapID
    for _ = 1, 6 do
        local info = Safe(CMap.GetMapInfo, cur)
        if not info then break end
        if info.mapType == 2 then return info.mapID end
        if not info.parentMapID or info.parentMapID == 0 or info.parentMapID == cur then break end
        cur = info.parentMapID
    end
    return 0
end

-- Portos/zepelins para navegação multimodal entre continentes e Teldrassil
function R.CrossTravelHub(pMapID, pCont, dMap, dCont, profile)
    local CMap = _G.C_Map
    if not (CMap and CMap.GetWorldPosFromMapPos and _G.CreateVector2D) then return end
    local m, xPct, yPct, kind, text
    if pCont == 13 and dCont == 12 then
        if profile == "Horde" then
            if pMapID == 1434 then
                m, xPct, yPct, kind, text = 1434, 31.4, 30.1, "zep", Azaath.L("Pegue o zepelim em Grom'gol para Orgrimmar", "Take the zeppelin from Grom'gol to Orgrimmar")
            else
                m, xPct, yPct, kind, text = 1420, 60.6, 58.8, "zep", Azaath.L("Pegue o zepelim em Tirisfal para Orgrimmar", "Take the zeppelin from Tirisfal to Orgrimmar")
            end
        else
            local northKal = (dMap == 1438 or dMap == 1439 or dMap == 1440 or dMap == 1448 or dMap == 1452)
            m, xPct, yPct = 1437, northKal and 4.6 or 9.4, northKal and 57.1 or 59.6
            kind = "boat"
            text = Azaath.L("Pegue o barco em Menethil para ", "Take the boat from Menethil to ") .. (northKal and "Auberdine" or "Theramore")
        end
    elseif pCont == 12 and dCont == 13 then
        if profile == "Horde" then
            m, xPct, yPct, kind, text = 1411, 50.8, 13.8, "zep", Azaath.L("Pegue o zepelim em Durotar para Reinos do Leste", "Take the zeppelin from Durotar to Eastern Kingdoms")
        elseif pMapID == 1438 then
            m, xPct, yPct, kind, text = 1438, 54.9, 96.8, "boat", Azaath.L("Pegue o barco em Rut'theran para Auberdine", "Take the boat from Rut'theran to Auberdine")
        else
            m, xPct, yPct, kind, text = 1439, 32.4, 43.8, "boat", Azaath.L("Pegue o barco em Auberdine para Menethil", "Take the boat from Auberdine to Menethil")
        end
    elseif pMapID == 1438 and dMap ~= 1438 and pCont == 12 and dCont == 12 then
        m, xPct, yPct, kind, text = 1438, 54.9, 96.8, "boat", Azaath.L("Pegue o barco em Rut'theran para Auberdine", "Take the boat from Rut'theran to Auberdine")
    elseif dMap == 1438 and pMapID ~= 1438 and pCont == 12 and dCont == 12 then
        m, xPct, yPct, kind, text = 1439, 33.2, 40.1, "boat", Azaath.L("Pegue o barco em Auberdine para Teldrassil", "Take the boat from Auberdine to Teldrassil")
    end
    if not m then return end
    local inst, vec = Safe(CMap.GetWorldPosFromMapPos, m, _G.CreateVector2D(xPct / 100, yPct / 100))
    local wx, wy
    if vec and vec.GetXY then wx, wy = vec:GetXY() end
    if inst and wx and wy then
        return m, xPct / 100, yPct / 100, inst, wx, wy, kind, text
    end
end

local function ApplyMagicPathResult(path, tMap, pInst, isCoarse, job)
    local CMap = _G.C_Map
    if type(path) ~= "table" or #path < 2 then return false end
    local nodes = {}
    local total = 0
    for i, pt in ipairs(path) do
        local mx, my
        if CMap and CMap.GetMapPosFromWorldPos and tMap then
            local _, mvec = Safe(CMap.GetMapPosFromWorldPos, tMap, _G.CreateVector2D(pt.x, pt.y))
            if not mvec then
                _, mvec = Safe(CMap.GetMapPosFromWorldPos, pInst, _G.CreateVector2D(pt.x, pt.y), tMap)
            end
            if mvec and mvec.GetXY then mx, my = mvec:GetXY() end
        end
        if i > 1 then
            local prev = path[i - 1]
            total = total + sqrt((pt.x - prev.x) ^ 2 + (pt.y - prev.y) ^ 2)
        end
        nodes[i] = { wx = pt.x, wy = pt.y, wz = pt.z, mx = mx, my = my }
    end
    magicState.nodes = nodes
    magicState.mapID = tMap
    magicState.inst = pInst
    magicState.idx = 2
    magicState.totalYds = total
    magicState.remainingYds = total
    magicState.wetYds = path.wet or 0
    magicState.isCoarse = isCoarse and true or false
    magicState.hubs = job and job.hubs or nil
    magicState.avoided = job and job.avoided or nil
    magicState.chokepoints = not isCoarse and R.ScanChokepoints(pInst, nodes) or nil
    local cp = Azaath:GetModule("Compass")
    if cp and cp.UpdateHeading then cp:UpdateHeading(true) end
    return true
end

-- Verifica se há um ponto evitado pelo usuário perto do trajeto reto até o alvo
function R.ActiveAvoidSpot(pInst, pwx, pwy, twx, twy)
    local list = M.db and M.db.avoidSpots and M.db.avoidSpots[pInst]
    if not (list and #list > 0) then return nil end
    local dx, dy = twx - pwx, twy - pwy
    local len2 = dx * dx + dy * dy
    if len2 < 100 then return nil end
    for i = #list, 1, -1 do
        local sp = list[i]
        local dTarget = sqrt((twx - sp.x) ^ 2 + (twy - sp.y) ^ 2)
        local dPlayer = sqrt((pwx - sp.x) ^ 2 + (pwy - sp.y) ^ 2)
        if dTarget > 25 and dPlayer < 600 then
            local t = ((sp.x - pwx) * dx + (sp.y - pwy) * dy) / len2
            if t > 0.02 and t < 0.95 then
                local px, py = pwx + dx * t, pwy + dy * t
                if ((sp.x - px) ^ 2 + (sp.y - py) ^ 2) <= (sp.r + 35) ^ 2 then
                    return sp
                end
            end
        end
    end
end

function R.StitchPaths(p1, p2)
    if not (p1 and p2 and #p1 >= 1 and #p2 >= 1) then return nil end
    local out = { wet = (p1.wet or 0) + (p2.wet or 0) }
    for i = 1, #p1 do out[#out + 1] = p1[i] end
    for i = 2, #p2 do out[#out + 1] = p2[i] end
    return out
end

function R.KnownTaxisOnContinent(contMapID, profile)
    local CT = _G.C_TaxiMap
    if not (CT and CT.GetTaxiNodesForMap and contMapID and contMapID > 0) then return {} end
    local nodes = Safe(CT.GetTaxiNodesForMap, contMapID)
    if type(nodes) ~= "table" then return {} end
    local wantF = (profile == "Horde" and 1) or (profile == "Alliance" and 2) or 0
    local CMap = _G.C_Map
    local out = {}
    for _, n in ipairs(nodes) do
        local fOK = (n.faction == 0 or n.faction == wantF)
        local isNew = Azaath.TaxiIsNew and Azaath.TaxiIsNew(n.name)
        local disc = (isNew == false) or (isNew == nil and not n.isUndiscovered and not (n.atlasName and (n.atlasName:find("Undiscovered") or n.atlasName:find("Gr[ae]y"))))
        if fOK and disc and n.position and not (n.name and n.name:find("^zzOLD")) then
            local nx, ny = n.position:GetXY()
            if nx and ny and CMap and CMap.GetWorldPosFromMapPos and _G.CreateVector2D then
                local inst, vec = Safe(CMap.GetWorldPosFromMapPos, contMapID, _G.CreateVector2D(nx, ny))
                local wx, wy
                if vec and vec.GetXY then wx, wy = vec:GetXY() end
                if inst and wx and wy then
                    out[#out + 1] = { name = n.name or Azaath.L("Mestre de Voo", "Flight Master"), wx = wx, wy = wy, inst = inst, nx = nx, ny = ny }
                end
            end
        end
    end
    return out
end

local function RunPathSearch(eng, pInst, fromPt, toPt, opts, tMap, key, allowFallback, skipAvoid)
    local function Finish(path, reason, job, isFallback)
        if magicState.key ~= key then return end
        if type(path) == "table" and #path >= 2 then
            if ApplyMagicPathResult(path, tMap, pInst, false, job) then
                magicState.hasFine = true
                magicState.isFallback = isFallback and true or false
                if magicState.coarseJob and eng.Cancel then
                    pcall(eng.Cancel, magicState.coarseJob)
                    magicState.coarseJob = nil
                end
                if isFallback then
                    SetRouteStatus("fallback", Azaath.L("Rota até o ponto acessível mais próximo", "Route to closest reachable point"))
                elseif magicState.travelHint then
                    SetRouteStatus("multimodal", magicState.travelHint)
                else
                    SetRouteStatus("ready", nil)
                end
                Why("rota fina: " .. #path .. " pontos" .. (isFallback and " (fallback)" or ""))
                return true
            end
        end
        return false
    end

    -- Se há trecho evitado no caminho, tenta desvio lateral antes da busca direta
    local avoid = not skipAvoid and R.ActiveAvoidSpot(pInst, fromPt.x, fromPt.y, toPt.x, toPt.y)
    if avoid then
        local dx, dy = toPt.x - fromPt.x, toPt.y - fromPt.y
        local dlen = sqrt(dx * dx + dy * dy)
        if dlen > 1 then
            local px, py = -dy / dlen, dx / dlen
            local cand1 = { x = avoid.x + px * 85, y = avoid.y + py * 85 }
            local cand2 = { x = avoid.x - px * 85, y = avoid.y - py * 85 }
            local bestPath, bestCost, tried = nil, math.huge, 0
            local function TryBypass(midPt)
                local j1
                j1 = eng.Find(pInst, fromPt, midPt, function(p1, r1)
                    if magicState.key ~= key then return end
                    if type(p1) == "table" and #p1 >= 2 and type(r1) == "number" then
                        local j2
                        j2 = eng.Find(pInst, midPt, toPt, function(p2, r2, jb2)
                            tried = tried + 1
                            if magicState.key ~= key then return end
                            if type(p2) == "table" and #p2 >= 2 and type(r2) == "number" and (r1 + r2) < bestCost then
                                bestCost = r1 + r2
                                bestPath = R.StitchPaths(p1, p2)
                            end
                            if tried >= 2 and bestPath then
                                magicState.job = nil
                                Finish(bestPath, nil, jb2, false)
                            elseif tried >= 2 then
                                RunPathSearch(eng, pInst, fromPt, toPt, opts, tMap, key, allowFallback, true)
                            end
                        end, opts)
                        if j2 then j2.urgent = true end
                    else
                        tried = tried + 1
                        if tried >= 2 and bestPath then
                            magicState.job = nil
                            Finish(bestPath, nil, nil, false)
                        elseif tried >= 2 then
                            RunPathSearch(eng, pInst, fromPt, toPt, opts, tMap, key, allowFallback, true)
                        end
                    end
                end, opts)
                if j1 then j1.urgent = true end
            end
            TryBypass(cand1)
            TryBypass(cand2)
            return
        end
    end

    local job
    job = eng.Find(pInst, fromPt, toPt, function(path, reason)
        if magicState.job == job then magicState.job = nil end
        if magicState.key ~= key then return end
        if Finish(path, reason, job, false) then return end

        Why("rota fina falhou: " .. tostring(reason))
        if allowFallback and reason == "offmesh" then
            -- Tenta pontos caminháveis próximos em anéis radiais voltados para o jogador
            local baseAng = atan2(fromPt.y - toPt.y, fromPt.x - toPt.x)
            local cands = {}
            for _, rad in ipairs(R.offmeshRadii) do
                for _, da in ipairs(R.offmeshAngles) do
                    local a = baseAng + da
                    cands[#cands + 1] = { x = toPt.x + math.cos(a) * rad, y = toPt.y + math.sin(a) * rad }
                end
            end
            local idxTry = 0
            local function NextCand()
                idxTry = idxTry + 1
                local pt = cands[idxTry]
                if not pt or magicState.key ~= key then
                    ClearMagicPath(true)
                    SetRouteStatus("offmesh", Azaath.L("Destino fora da área caminhável", "Destination outside walkable mesh"))
                    return
                end
                local fjob
                fjob = eng.Find(pInst, fromPt, pt, function(fpath, freason)
                    if magicState.job == fjob then magicState.job = nil end
                    if magicState.key ~= key then return end
                    if not Finish(fpath, freason, fjob, true) then
                        NextCand()
                    end
                end, opts)
                magicState.job, magicState.jobAt = fjob, GetTime()
                if fjob then fjob.urgent = true end
            end
            NextCand()
            return
        end

        -- Se falhou definitivamente, não deixa rota grossa atravessando paredes na tela
        ClearMagicPath(true)
        if reason == "offmesh" then
            SetRouteStatus("offmesh", Azaath.L("Destino fora da área caminhável", "Destination outside walkable mesh"))
        elseif reason == "unreachable" then
            SetRouteStatus("unreachable", Azaath.L("Sem caminho caminhável até o destino", "No walkable path to destination"))
        elseif reason == "nodata" then
            SetRouteStatus("nodata", R.NoDataStatus(eng, pInst, Azaath.L("Dados de rota carregando...", "Loading route data...")))
        else
            SetRouteStatus("unreachable", Azaath.L("Não foi possível formar a rota", "Could not build route"))
        end
    end, opts)
    magicState.job, magicState.jobAt = job, GetTime()
    if magicState.job then
        magicState.job.urgent = true
        if not magicState.nodes then SetRouteStatus("calculating", Azaath.L("Calculando rota...", "Calculating route...")) end
        Why("pedido enviado, aguardando o motor")
    else
        Why("eng.Find devolveu nil")
    end
end

local function UpdateMagicPath(tMap, tx, ty)
    if not (M.db and M.db.magicPath ~= false and tMap and tx and ty) then
        if magicState.nodes or magicState.status ~= "idle" then ClearMagicPath() end
        return
    end
    if not (customTarget or focusedQuestID) then
        if magicState.nodes or magicState.job or magicState.coarseJob then ClearMagicPath() end
        Why("sem alvo ativo")
        return
    end
    local eng = Azaath.NavEngine
    local CMap = _G.C_Map
    if not (eng and eng.Available and eng.Find and _G.UnitPosition and CMap and CMap.GetWorldPosFromMapPos and _G.CreateVector2D) then
        Why("motor ausente")
        SetRouteStatus("nodata", Azaath.L("Motor de rota indisponível", "Route engine unavailable"))
        return
    end
    local pwx, pwy, _, pInst = Safe(_G.UnitPosition, "player")
    if not (pwx and pwy and pInst and eng.Available(pInst)) then
        Why("sem dados de rota para inst=" .. tostring(pInst))
        SetRouteStatus("nodata", R.NoDataStatus(eng, pInst, Azaath.L("Sem malha de navegação nesta instância", "No navmesh in this instance")))
        return
    end

    local pMap = CMap.GetBestMapForUnit and Safe(CMap.GetBestMapForUnit, "player")
    local tInst, vec = Safe(CMap.GetWorldPosFromMapPos, tMap, _G.CreateVector2D(tx, ty))
    local twx, twy
    if vec and vec.GetXY then twx, twy = vec:GetXY() end

    -- Rota multimodal entre continentes ou Teldrassil <-> continente: direciona ao porto/zepelim local
    local travelHint, flightArc
    local pCont, dCont = R.ContinentOf(pMap), R.ContinentOf(tMap)
    local profile = _G.UnitFactionGroup and Safe(_G.UnitFactionGroup, "player")
    if profile ~= "Alliance" and profile ~= "Horde" then profile = nil end
    local origTwx, origTwy = twx, twy
    if tInst and pInst and (tInst ~= pInst or (pMap == 1438 and tMap ~= 1438) or (tMap == 1438 and pMap ~= 1438)) then
        local hm, hx, hy, hInst, hwx, hwy, _, hText = R.CrossTravelHub(pMap, pCont, tMap, dCont, profile)
        if hm and hInst == pInst then
            tMap, tx, ty, tInst, twx, twy = hm, hx, hy, hInst, hwx, hwy
            travelHint = hText
        else
            ClearMagicPath(true)
            SetRouteStatus("cross_continent", Azaath.L("Destino em outro continente", "Destination on another continent"))
            Why("alvo em outra instância sem hub mapeado: tMap=" .. tostring(tMap))
            return
        end
    end

    if not (tInst and tInst == pInst and twx and twy) then
        ClearMagicPath(true)
        SetRouteStatus("cross_continent", Azaath.L("Destino em outra instância", "Destination in another instance"))
        Why("alvo em outra instância/sem posição: tMap=" .. tostring(tMap) .. " tInst=" .. tostring(tInst) .. " pInst=" .. tostring(pInst))
        return
    end

    local straight = sqrt((twx - pwx) ^ 2 + (twy - pwy) ^ 2)
    local key = format("%d:%.3f,%.3f:%s:%s", tMap, tx, ty, tostring(M.db.routeStyle or "balanced"), tostring(travelHint or ""))
    local now = GetTime()
    local moved = sqrt((pwx - magicState.lastX) ^ 2 + (pwy - magicState.lastY) ^ 2)

    -- Detecção inteligente de desvio da rota ou obstrução à frente
    local deviated = false
    if magicState.key == key and magicState.nodes and #magicState.nodes >= 2 and not magicState.isCoarse then
        local idx = magicState.idx or 2
        local prevN = magicState.nodes[math.max(1, idx - 1)]
        local nextN = magicState.nodes[idx]
        if prevN and nextN then
            local sdx, sdy = nextN.wx - prevN.wx, nextN.wy - prevN.wy
            local sl2 = sdx * sdx + sdy * sdy
            local tt = sl2 > 0 and ((pwx - prevN.wx) * sdx + (pwy - prevN.wy) * sdy) / sl2 or 0
            if tt < 0 then tt = 0 elseif tt > 1 then tt = 1 end
            local cx, cy = prevN.wx + sdx * tt, prevN.wy + sdy * tt
            local perpDist = sqrt((pwx - cx) ^ 2 + (pwy - cy) ^ 2)
            if perpDist > 28 then
                deviated = true
            elseif eng.Sight and (now - magicState.lastReqAt) >= 2.2 then
                local fz = magicState.lastFloorZ or nextN.wz
                if fz then
                    local okS, clear = pcall(eng.Sight, pInst, pwx, pwy, fz, nextN.wx, nextN.wy, nextN.wz, profile)
                    if okS and clear == false and perpDist > 12 then
                        deviated = true
                    end
                end
            end
        end
    end

    if magicState.key == key and not deviated and moved < 22 and (now - magicState.lastReqAt) < 3.0 then
        return
    end
    if not deviated and (now - magicState.lastReqAt) < 1.0 and magicState.key == key then
        return
    end
    if magicState.key == key and not deviated and magicState.job and (now - (magicState.jobAt or 0)) < 15 then
        return
    end

    local isNewKey = (magicState.key ~= key)
    if magicState.job and eng.Cancel then pcall(eng.Cancel, magicState.job) end
    if isNewKey and magicState.coarseJob and eng.Cancel then
        pcall(eng.Cancel, magicState.coarseJob)
        magicState.coarseJob = nil
    end
    if isNewKey and magicState.multiJob and eng.Cancel then
        pcall(eng.Cancel, magicState.multiJob)
        magicState.multiJob = nil
    end
    if isNewKey then
        magicState.hasFine = false
        magicState.isFallback = false
    end
    magicState.key = key
    magicState.lastReqAt = now
    magicState.lastX, magicState.lastY = pwx, pwy
    magicState.travelHint = travelHint

    local fz, floors = R.DetectPlayerFloor(eng, pInst, pwx, pwy)
    local fromPt = { x = pwx, y = pwy, z = fz, floors = floors }
    local toPt = { x = twx, y = twy }
    local opts = R.BuildFindOpts(eng, pInst, pwx, pwy, twx, twy)

    local function LaunchGroundSearch(targetMap, targetPt, targetYds, arc, hint)
        magicState.flightArc = arc
        magicState.travelHint = hint
        if isNewKey and eng.FindCoarse and not R.ActiveAvoidSpot(pInst, fromPt.x, fromPt.y, targetPt.x, targetPt.y) then
            magicState.coarseJob = eng.FindCoarse(pInst, fromPt, targetPt, function(path, reason)
                magicState.coarseJob = nil
                if magicState.key ~= key or magicState.hasFine then return end
                if ApplyMagicPathResult(path, targetMap, pInst, true, nil) then
                    SetRouteStatus("coarse", "Estimando rota...")
                else
                    Why("rota grossa falhou: " .. tostring(reason))
                end
            end, opts, true)
            if magicState.coarseJob then magicState.coarseJob.urgent = true end
        end
        RunPathSearch(eng, pInst, fromPt, targetPt, opts, targetMap, key, not arc and targetYds > 20)
    end

    -- Avaliação multimodal de voo (mesmo continente, distância > 750 yd, opção ativada)
    if isNewKey and M.db.useTaxi ~= false and not travelHint and straight > 750 and pCont > 0 and eng.FindMany then
        local taxis = R.KnownTaxisOnContinent(pCont, profile)
        local arrBest, arrD = nil, math.huge
        for _, txN in ipairs(taxis) do
            if txN.inst == pInst then
                local d = sqrt((txN.wx - twx) ^ 2 + (txN.wy - twy) ^ 2)
                if d < arrD then arrD, arrBest = d, txN end
            end
        end
        if arrBest and arrD < straight * 0.55 then
            local depCands = {}
            for _, txN in ipairs(taxis) do
                if txN.inst == pInst and txN.name ~= arrBest.name then
                    local dp = sqrt((txN.wx - pwx) ^ 2 + (txN.wy - pwy) ^ 2)
                    if dp < straight * 0.6 then
                        depCands[#depCands + 1] = { node = txN, dp = dp }
                    end
                end
            end
            table.sort(depCands, function(a, b) return a.dp < b.dp end)
            if #depCands > 0 then
                local targets = {}
                local nCheck = math.min(3, #depCands)
                for i = 1, nCheck do
                    targets[i] = { x = depCands[i].node.wx, y = depCands[i].node.wy }
                end
                local spd = R.SafePlayerSpeed()
                if spd < 7 then spd = 7 end
                magicState.multiJob = eng.FindMany(pInst, fromPt, targets, function(_, _, mjob)
                    magicState.multiJob = nil
                    if magicState.key ~= key then return end
                    local bestDep, bestWalk = nil, math.huge
                    for i = 1, nCheck do
                        local yd = mjob and mjob.yards and mjob.yards[i]
                        if type(yd) == "number" and yd < bestWalk then
                            bestWalk, bestDep = yd, depCands[i].node
                        end
                    end
                    local flyDist = bestDep and sqrt((arrBest.wx - bestDep.wx) ^ 2 + (arrBest.wy - bestDep.wy) ^ 2) or 0
                    local estWalkTime = straight / spd
                    local estFlyTime = bestDep and ((bestWalk / spd) + 18 + (flyDist / 32) + ((arrD * 1.15) / spd)) or math.huge
                    if bestDep and flyDist > 600 and estFlyTime < estWalkTime * 0.78 then
                        local arc = {
                            fromWx = bestDep.wx, fromWy = bestDep.wy,
                            toWx = arrBest.wx, toWy = arrBest.wy,
                            destWx = origTwx, destWy = origTwy,
                            fromName = bestDep.name, toName = arrBest.name,
                        }
                        local hint = Azaath.L("Voe: ", "Fly: ") .. bestDep.name .. " → " .. arrBest.name
                        LaunchGroundSearch(tMap, { x = bestDep.wx, y = bestDep.wy }, bestWalk, arc, hint)
                    else
                        LaunchGroundSearch(tMap, toPt, straight, nil, travelHint)
                    end
                end, opts)
                SetRouteStatus("calculating", Azaath.L("Avaliando rotas e voos...", "Evaluating routes and flights..."))
                return
            end
        end
    end

    LaunchGroundSearch(tMap, toPt, straight, flightArc, travelHint)
end

local function NextMagicSteer()
    local nodes = magicState.nodes
    if not (M.db and M.db.magicPath ~= false and nodes and #nodes >= 2 and _G.UnitPosition) then return end
    local pwx, pwy = Safe(_G.UnitPosition, "player")
    if not (pwx and pwy) then return end
    local idx = magicState.idx or 2
    while idx < #nodes do
        local nd = nodes[idx]
        local d = sqrt((nd.wx - pwx) ^ 2 + (nd.wy - pwy) ^ 2)
        if d > 14 then break end
        idx = idx + 1
    end
    -- Avança se o jogador cortou caminho e já está mais perto de um nó logo à frente
    local bestJ, bestD = idx, sqrt((nodes[idx].wx - pwx) ^ 2 + (nodes[idx].wy - pwy) ^ 2)
    for j = idx + 1, math.min(#nodes, idx + 5) do
        local d = sqrt((nodes[j].wx - pwx) ^ 2 + (nodes[j].wy - pwy) ^ 2)
        if d < bestD * 0.75 and d < 28 then
            bestJ, bestD = j, d
        end
    end
    idx = bestJ
    magicState.idx = idx

    -- Distância restante real ao longo dos segmentos restantes
    local rem = bestD
    for j = idx, #nodes - 1 do
        local a, b = nodes[j], nodes[j + 1]
        rem = rem + sqrt((b.wx - a.wx) ^ 2 + (b.wy - a.wy) ^ 2)
    end
    magicState.remainingYds = rem

    local target = nodes[idx] or nodes[#nodes]
    local dNorth = target.wx - pwx
    local dEast = -(target.wy - pwy)
    local angle = (atan2(dEast, dNorth) * RAD2DEG) % 360
    return angle, rem
end

function M:GetMagicPath()
    if not (self.db and self.db.magicPath ~= false and magicState.nodes) then return nil end
    return magicState
end

function M:GetRouteMeta()
    local mp = (self.db and self.db.magicPath ~= false) and magicState or nil
    if not mp then return nil end
    local hasTarget = (customTarget ~= nil) or (focusedQuestID ~= nil)
    if not hasTarget and not mp.nodes and mp.status == "idle" then return nil end
    local rem = mp.remainingYds or mp.totalYds
    local effSpd = R.SafePlayerSpeed()
    local eta = rem and (rem / effSpd) or nil
    local nextChoke
    if mp.chokepoints then
        local curIdx = mp.idx or 2
        for _, cp in ipairs(mp.chokepoints) do
            if cp.nodeIdx >= curIdx - 1 then
                nextChoke = cp
                break
            end
        end
    end
    local hint = mp.travelHint
    if not hint and nextChoke then
        hint = nextChoke.text
    elseif not hint and mp.wetYds and mp.wetYds > 20 then
        hint = format(Azaath.L("Trecho a nado (%d m)", "Swim segment (%d yd)"), floor(mp.wetYds + 0.5))
    elseif not hint and mp.hubs and #mp.hubs > 0 then
        hint = Azaath.L("Atenção: passa por área hostil (", "Warning: passes through hostile area (") .. (mp.hubs[1].name or "") .. ")"
    elseif not hint and mp.avoided and #mp.avoided > 0 then
        hint = Azaath.L("Contornando área hostil (", "Routing around hostile area (") .. (mp.avoided[1].name or "") .. ")"
    end
    return {
        status        = mp.status,
        statusText    = mp.statusText,
        isCoarse      = mp.isCoarse,
        isFallback    = mp.isFallback,
        remainingYds  = rem,
        etaSeconds    = eta,
        wetYds        = mp.wetYds or 0,
        hint          = hint,
        nextChoke     = nextChoke,
        chokepoints   = mp.chokepoints,
        hubs          = mp.hubs,
        avoided       = mp.avoided,
        flightArc     = mp.flightArc,
        style         = (self.db and self.db.routeStyle) or "balanced",
    }
end

function M:SetRouteStyle(style)
    if not self.db then return end
    if style ~= "roads" and style ~= "balanced" and style ~= "fastest" then style = "balanced" end
    self.db.routeStyle = style
    magicState.key = nil
    UpdateNavigation(true)
end

function M:AvoidAhead()
    if not (self.db and _G.UnitPosition) then return false end
    local pwx, pwy, _, pInst = Safe(_G.UnitPosition, "player")
    if not (pwx and pwy and pInst) then return false end
    local bx, by
    local nodes = magicState.nodes
    if nodes and #nodes >= 2 then
        local idx = math.min(#nodes, (magicState.idx or 2) + 1)
        bx, by = nodes[idx].wx, nodes[idx].wy
    elseif _G.GetPlayerFacing then
        local f = Safe(_G.GetPlayerFacing)
        if f then
            bx = pwx + math.cos(f) * 45
            by = pwy + math.sin(f) * 45
        end
    end
    if not (bx and by) then return false end
    self.db.avoidSpots = self.db.avoidSpots or {}
    self.db.avoidSpots[pInst] = self.db.avoidSpots[pInst] or {}
    local list = self.db.avoidSpots[pInst]
    list[#list + 1] = { x = bx, y = by, r = 45 }
    if #list > 12 then table.remove(list, 1) end
    magicState.key = nil
    UpdateNavigation(true)
    return true
end

function M:ClearAvoidSpots()
    if not self.db then return end
    self.db.avoidSpots = {}
    magicState.key = nil
    UpdateNavigation(true)
end

function M:HasAvoidSpots()
    local t = self.db and self.db.avoidSpots
    if type(t) ~= "table" then return false end
    for _, list in pairs(t) do
        if type(list) == "table" and #list > 0 then return true end
    end
    return false
end

function M:SetMagicPathEnabled(on)
    if not self.db then return end
    self.db.magicPath = on and true or false
    if not self.db.magicPath then ClearMagicPath() end
    UpdateNavigation(true)
end

local currentInfo = {
    questID    = nil,
    distance   = nil,
    state      = nil,
    clamped    = false,
    indoors    = false,
    elevation  = nil,   -- "diff" (outro nível) | nil
    contextTag = nil,   -- "Lá fora" | "Na área" | "Dentro / Oculto" | "Desnível N m"
    mapX       = nil,
    mapY       = nil,
}

local function NavSupported()
    return _G.C_SuperTrack ~= nil and _G.C_Navigation ~= nil and type(_G.C_Navigation.GetFrame) == "function"
end

--------------------------------------------------------------------------------
-- Posição da missão no mapa atual (NextWaypoint -> GetQuestsOnMap -> QuestAreaData)
-- Para missões ainda NÃO aceitas (!), usa exclusivamente a posição do NPC/objeto
-- que entrega a missão (QuestDB: sMap, sX, sY), nunca os objetivos.
--------------------------------------------------------------------------------
local function IsQuestInLog(questID)
    if not (questID and questID > 0) then return false end
    local QL = _G.C_QuestLog
    if QL and QL.GetLogIndexForQuestID then
        local idx = Safe(QL.GetLogIndexForQuestID, questID)
        if idx and idx > 0 then return true end
    end
    if Azaath.API and Azaath.API.NumQuestLogEntries then
        for i = 1, Azaath.API.NumQuestLogEntries() do
            local _, _, _, _, isHeader, _, _, id = Azaath.API.QuestInfo8(i)
            if not isHeader and id == questID then return true end
        end
    end
    return false
end

local function GetUnacceptedQuestPos(questID)
    if not (questID and questID > 0) or IsQuestInLog(questID) then return end
    local qdb = Azaath:GetModule("QuestDB")
    local q = qdb and qdb.GetQuest and qdb:GetQuest(questID)
    if q and q.sMap and q.sX and q.sY and q.sX > 0 and q.sY > 0 then
        return q.sMap, q.sX / 100, q.sY / 100
    end
end

-- Pontos dos objetivos ainda não cumpridos (Data/Map/QuestAreas.lua) no mapa pedido, em 0..1.
-- A posição que o jogo dá (GetQuestsOnMap / GetNextWaypoint) erra em algumas missões no Forever
-- (ex.: 1032, sátiros no leste de Vale Gris, marcada onde o jogador estava).
local areaCache = {}
local function AreaToMap(D, srcMap, f, x, y, mapID)
    if f == 0 then
        local fr = D.frames and D.frames[srcMap]
        local CMap = _G.C_Map
        if fr and CMap and CMap.GetMapPosFromWorldPos and _G.CreateVector2D then
            local wy = fr[2] + (fr[3] - fr[2]) * y / 100
            local wx = fr[4] + (fr[5] - fr[4]) * x / 100
            local _, mvec = Safe(CMap.GetMapPosFromWorldPos, fr[1], _G.CreateVector2D(wy, wx), mapID)
            if mvec and mvec.GetXY then
                local mx, my = mvec:GetXY()
                if mx and my and mx >= 0 and mx <= 1 and my >= 0 and my <= 1 then return mx, my end
            end
        end
    end
    if srcMap == mapID then return x / 100, y / 100 end
end

local function QuestAreaPoints(questID, mapID)
    local key = questID .. ":" .. mapID
    local c = areaCache[key]
    local now = GetTime()
    if c and now - c.t < 5 then return c.pts end
    local pts = {}
    local D = Azaath.QuestAreaData
    local per = D and D.quests and D.quests[questID]
    if per and D.spawns then
        local QL = _G.C_QuestLog
        local objs = (QL and QL.GetQuestObjectives and Safe(QL.GetQuestObjectives, questID)) or {}
        for i, keys in ipairs(per) do
            local o = objs[i]
            if keys ~= "" and not (o and o.finished) then
                for k in keys:gmatch("[^%s,]+") do
                    local raw = D.spawns[k]
                    if raw then
                        for seg in raw:gmatch("[^|]+") do
                            local m, f, rest = seg:match("^(%d+),(%d+):(.+)$")
                            m, f = tonumber(m), tonumber(f)
                            if m and rest then
                                for sx, sy, sr in rest:gmatch("([%d%.%-]+),([%d%.%-]+),([%d%.%-]+)") do
                                    local mx, my = AreaToMap(D, m, f, tonumber(sx), tonumber(sy), mapID)
                                    if mx then pts[#pts + 1] = { mx, my, tonumber(sr) or 0 } end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    areaCache[key] = { t = now, pts = pts }
    return pts
end

-- ponto da área mais perto do jogador (sem posição do jogador: o de maior raio = grupo principal)
local function QuestAreaPos(questID, mapID)
    local pts = QuestAreaPoints(questID, mapID)
    if #pts == 0 then return end
    local CMap = _G.C_Map
    local pPos = CMap and CMap.GetPlayerMapPosition and Safe(CMap.GetPlayerMapPosition, mapID, "player")
    local px, py
    if pPos and pPos.GetXY then px, py = pPos:GetXY() end
    local best, bestV
    for _, p in ipairs(pts) do
        local v
        if px and py then v = (p[1] - px) ^ 2 + (p[2] - py) ^ 2 else v = -p[3] end
        if not bestV or v < bestV then best, bestV = p, v end
    end
    return best[1], best[2]
end

function M:GetQuestAreaPos(questID, mapID)
    if not (questID and mapID) then return end
    return QuestAreaPos(questID, mapID)
end

local function GetQuestTargetMapPos(questID, mapID)
    if not (questID and questID > 0 and mapID) then return end
    if not IsQuestInLog(questID) then
        local uMap, ux, uy = GetUnacceptedQuestPos(questID)
        if uMap and ux and uy then
            if uMap == mapID then return ux, uy end
            local CMap = _G.C_Map
            if CMap and CMap.GetWorldPosFromMapPos and CMap.GetMapPosFromWorldPos and _G.CreateVector2D then
                local inst, wvec = Safe(CMap.GetWorldPosFromMapPos, uMap, _G.CreateVector2D(ux, uy))
                if inst and wvec then
                    local _, mvec = Safe(CMap.GetMapPosFromWorldPos, inst, wvec, mapID)
                    if mvec and mvec.GetXY then
                        local mx, my = mvec:GetXY()
                        if mx and my then return mx, my end
                    end
                end
            end
        end
        return
    end
    local QL = _G.C_QuestLog

    -- objetivo em andamento: as áreas dos nossos dados vêm antes da posição do jogo
    local done = QL and QL.IsComplete and Safe(QL.IsComplete, questID)
    if done ~= true then
        local ax, ay = QuestAreaPos(questID, mapID)
        if ax and ay then return ax, ay end
    end

    if QL and QL.GetNextWaypoint then
        local wx, wy = Safe(QL.GetNextWaypoint, questID)
        if wx and wy and (wx > 0 or wy > 0) then
            return wx, wy
        end
    end

    if QL and QL.GetQuestsOnMap then
        local list = Safe(QL.GetQuestsOnMap, mapID)
        if type(list) == "table" then
            for _, q in ipairs(list) do
                if q.questID == questID and q.x and q.y then
                    return q.x, q.y
                end
            end
        end
    end

    -- (as áreas de QuestAreas.lua já foram tentadas no começo, para objetivo em andamento)
end

local lastTargetAt, cachedQid, cachedMapID, cachedTx, cachedTy = 0, nil, nil, nil, nil

local function GetCachedTargetPos(qid, mapID)
    local now = GetTime()
    if cachedQid == qid and cachedMapID == mapID and (now - lastTargetAt) < 0.5 and cachedTx then
        return cachedTx, cachedTy
    end
    lastTargetAt, cachedQid, cachedMapID = now, qid, mapID
    cachedTx, cachedTy = GetQuestTargetMapPos(qid, mapID)
    return cachedTx, cachedTy
end

-- Resolve a posição da missão mesmo quando está em outra zona/continente
function R.ResolveQuestTarget(questID, playerMapID)
    if not (questID and questID > 0) then return end
    if playerMapID then
        local tx, ty = GetCachedTargetPos(questID, playerMapID)
        if tx and ty then return playerMapID, tx, ty end
    end
    local qdb = Azaath:GetModule("QuestDB")
    local q = qdb and qdb.GetQuest and qdb:GetQuest(questID)
    if not IsQuestInLog(questID) then
        if q and q.sMap and q.sX and q.sY and q.sX > 0 and q.sY > 0 then
            return q.sMap, q.sX / 100, q.sY / 100
        end
        return
    end
    local QL = _G.C_QuestLog
    local done = QL and ((QL.ReadyForTurnIn and Safe(QL.ReadyForTurnIn, questID)) or (QL.IsComplete and Safe(QL.IsComplete, questID)))
    if done == true and q and q.eMap and q.eX and q.eY and q.eX > 0 and q.eY > 0 then
        return q.eMap, q.eX / 100, q.eY / 100
    end
    local QA = Azaath.QuestAreaData
    local qz = QA and QA.zones and QA.zones[questID]
    if qz and qz ~= playerMapID then
        local ax, ay = QuestAreaPos(questID, qz)
        if ax and ay then return qz, ax, ay end
    end
    if q and q.sMap and q.sMap ~= playerMapID then
        local ax, ay = QuestAreaPos(questID, q.sMap)
        if ax and ay then return q.sMap, ax, ay end
    end
    if QA and QA.quests and QA.quests[questID] and QA.spawns then
        for _, keys in ipairs(QA.quests[questID]) do
            if keys ~= "" then
                for k in keys:gmatch("[^%s,]+") do
                    local raw = QA.spawns[k]
                    if raw then
                        local m = tonumber(raw:match("^(%d+),"))
                        if m and m ~= playerMapID then
                            local ax, ay = QuestAreaPos(questID, m)
                            if ax and ay then return m, ax, ay end
                        end
                    end
                end
            end
        end
    end
    if q and q.eMap and q.eX and q.eY and q.eX > 0 and q.eY > 0 then
        return q.eMap, q.eX / 100, q.eY / 100
    end
end

local function ComputeMapVector(questID)
    local CMap = _G.C_Map
    if not (CMap and CMap.GetBestMapForUnit and CMap.GetPlayerMapPosition) then return end
    local mapID = Safe(CMap.GetBestMapForUnit, "player")
    if not mapID then return end

    local pPos = Safe(CMap.GetPlayerMapPosition, mapID, "player")
    if not pPos then return end
    local px, py = pPos:GetXY()
    if not (px and py) then return end

    local tx, ty = GetQuestTargetMapPos(questID, mapID)
    if not (tx and ty) then return end

    local dx = tx - px
    local dy = ty - py
    local angle = (atan2(dx, -dy) * RAD2DEG) % 360

    local distYards
    if CMap.GetMapWorldSize then
        local w, h = Safe(CMap.GetMapWorldSize, mapID)
        if w and h and w > 0 and h > 0 then
            distYards = sqrt((dx * w) ^ 2 + (dy * h) ^ 2)
        end
    end
    return angle, distYards, tx, ty, mapID
end

--------------------------------------------------------------------------------
-- Foco / SuperTrack (100% funcional em combate)
--------------------------------------------------------------------------------
local function ApplySuperTrack(qid)
    pendingSuperTrack = false
    if not (M.db and M.db.enabled) then return end
    if InCombatLockdown and InCombatLockdown() then
        pendingSuperTrack = true
        return
    end

    if _G.GetCVar and _G.SetCVar and _G.GetCVar("inGameNavigation") == "0" then
        Safe(_G.SetCVar, "inGameNavigation", "1")
    end

    local st = _G.C_SuperTrack
    if not qid then
        if usingUserWaypoint and _G.C_Map and _G.C_Map.ClearUserWaypoint then
            Safe(_G.C_Map.ClearUserWaypoint)
        end
        usingUserWaypoint = false
        if st and st.SetSuperTrackedQuestID then Safe(st.SetSuperTrackedQuestID, 0) end
        return
    end

    if usingUserWaypoint and _G.C_Map and _G.C_Map.ClearUserWaypoint then
        Safe(_G.C_Map.ClearUserWaypoint)
        usingUserWaypoint = false
    end

    if st and st.SetSuperTrackedQuestID then
        Safe(st.SetSuperTrackedQuestID, qid)
    end
    pendingNativeCheckAt = GetTime() + 0.25
end

local PlaceFallbackUserWaypoint

-- O pin 3D do jogo segue o ponto do usuário (no Forever o SuperTrack de missão não pega) e esse
-- ponto sobrevive ao /reload: se ficou velho ou o alvo mudou, recoloca no alvo atual.
local lastWpSyncAt = 0
local function SyncQuestUserWaypoint(qid, now)
    if not qid or customTarget or now - lastWpSyncAt < 1 then return end
    lastWpSyncAt = now
    if InCombatLockdown and InCombatLockdown() then return end
    local st, CMap = _G.C_SuperTrack, _G.C_Map
    if not (CMap and CMap.GetBestMapForUnit and CMap.GetUserWaypoint) then return end
    local mapID = Safe(CMap.GetBestMapForUnit, "player")
    if not mapID then return end
    -- rastrear a missão em si faz o jogo usar a posição dele (errada em algumas, ex.: 1032).
    -- Objetivo em andamento com área nos nossos dados: o pin segue o nosso ponto.
    local QL = _G.C_QuestLog
    local done = QL and QL.IsComplete and Safe(QL.IsComplete, qid) == true
    local ownArea = not done and QuestAreaPos(qid, mapID)
    if not ownArea and st and st.GetSuperTrackedQuestID and Safe(st.GetSuperTrackedQuestID) == qid then return end
    local tx, ty = GetQuestTargetMapPos(qid, mapID)
    if not (tx and ty) then return end
    local wp = Safe(CMap.GetUserWaypoint)
    local wx, wy
    if wp and wp.position and wp.position.GetXY then wx, wy = wp.position:GetXY() end
    local tracking = st and st.IsSuperTrackingUserWaypoint and Safe(st.IsSuperTrackingUserWaypoint)
    if wp and wp.uiMapID == mapID and wx and abs(wx - tx) < 0.004 and abs(wy - ty) < 0.004 and tracking then return end
    PlaceFallbackUserWaypoint(qid)
end

PlaceFallbackUserWaypoint = function(qid)
    if InCombatLockdown and InCombatLockdown() then return end
    local CMap = _G.C_Map
    local st = _G.C_SuperTrack
    if not (CMap and CMap.SetUserWaypoint and _G.UiMapPoint and _G.UiMapPoint.CreateFromCoordinates and st and st.SetSuperTrackedUserWaypoint) then
        return
    end
    local _, _, tx, ty, mapID = ComputeMapVector(qid)
    if not (mapID and tx and ty) then return end
    local pt = Safe(_G.UiMapPoint.CreateFromCoordinates, mapID, tx, ty)
    if pt then
        Safe(CMap.SetUserWaypoint, pt)
        Safe(st.SetSuperTrackedUserWaypoint, true)
        usingUserWaypoint = true
    end
end

function M:GetFocusedQuest()
    return focusedQuestID
end

function M:SetFocusedQuest(questID, fromMap)
    ClearMagicPath()
    customTarget = nil
    currentInfo.distance = nil
    focusedQuestID = (questID and questID > 0) and questID or nil
    userPicked = (focusedQuestID ~= nil) and not M.autoFocusing
    userQuestWasInLog = focusedQuestID ~= nil and IsQuestInLog(focusedQuestID)
    ApplySuperTrack(focusedQuestID)

    if not fromMap then
        local wm = Azaath:GetModule("WorldMap")
        if wm and wm.api and wm.api.SelectQuest then
            wm.api.SelectQuest(focusedQuestID, true)
        end
    end
    local qt = Azaath:GetModule("QuestTracker")
    if qt and qt.Refresh then qt:Refresh() end
    UpdateNavigation(true)
    local cp = Azaath:GetModule("Compass")
    if cp and cp.UpdateHeading then cp:UpdateHeading(true) end
end

function M:SetCustomWaypoint(mapID, xPct, yPct, label)
    if not (mapID and xPct and yPct) then return end
    ClearMagicPath()
    focusedQuestID = nil
    currentInfo.distance = nil
    customTarget = { mapID = mapID, x = xPct / 100, y = yPct / 100, label = label or Azaath.L("Destino", "Destination") }
    userPicked = not M.autoFocusing
    UpdateMagicPath(mapID, customTarget.x, customTarget.y)
    if not (InCombatLockdown and InCombatLockdown()) then
        local CMap, st = _G.C_Map, _G.C_SuperTrack
        if CMap and CMap.SetUserWaypoint and _G.UiMapPoint and _G.UiMapPoint.CreateFromCoordinates then
            local pt = Safe(_G.UiMapPoint.CreateFromCoordinates, mapID, customTarget.x, customTarget.y)
            if pt then
                Safe(CMap.SetUserWaypoint, pt)
                usingUserWaypoint = true
                if st and st.SetSuperTrackedUserWaypoint then
                    Safe(st.SetSuperTrackedUserWaypoint, true)
                end
            end
        end
    end
    local qt = Azaath:GetModule("QuestTracker")
    if qt and qt.Refresh then qt:Refresh() end
    UpdateNavigation(true)
    local cp = Azaath:GetModule("Compass")
    if cp and cp.UpdateHeading then cp:UpdateHeading(true) end
end

function M:GetCustomWaypoint()
    return customTarget
end

-- tira o destino personalizado (pin do mapa): caminho mágico, marcador do jogo e bússola
function M:ClearCustomWaypoint()
    if not customTarget or customTarget.isCorpse then return end
    customTarget = nil
    userPicked = false
    ClearMagicPath()
    if _G.C_Map and _G.C_Map.ClearUserWaypoint then Safe(_G.C_Map.ClearUserWaypoint) end
    usingUserWaypoint = false
    local qt = Azaath:GetModule("QuestTracker")
    if qt and qt.Refresh then qt:Refresh() end
    UpdateNavigation(true)
    local cp = Azaath:GetModule("Compass")
    if cp and cp.UpdateHeading then cp:UpdateHeading(true) end
end

-- true enquanto o destino atual foi escolhido pelo jogador e ainda vale:
-- missão segue até ser entregue/abandonada; ponto do mapa até chegar (< 10 jardas)
function M:HasUserTarget()
    if not userPicked then return false end
    if customTarget then
        if customTarget.isCorpse then return true end
        local d = currentInfo.distance
        if type(d) == "number" and d >= 0 and d < 10 then userPicked = false end
    elseif focusedQuestID then
        local inLog = IsQuestInLog(focusedQuestID)
        if inLog then
            userQuestWasInLog = true
        elseif userQuestWasInLog then
            userPicked = false
        end
    else
        userPicked = false
    end
    return userPicked
end

function M:GetNavInfo()
    return currentInfo
end

function M:GetCompassVector()
    if not (self.db and self.db.enabled and self.db.compassPin) then return end
    if customTarget then
        local CMap = _G.C_Map
        local tMap = customTarget.mapID
        local pPos = tMap and CMap and CMap.GetPlayerMapPosition and Safe(CMap.GetPlayerMapPosition, tMap, "player")
        local px, py
        if pPos and pPos.GetXY then px, py = pPos:GetXY() end
        if px and py then
            local dx, dy = customTarget.x - px, customTarget.y - py
            local angle = (atan2(dx, -dy) * RAD2DEG) % 360
            local distYards = currentInfo.distance
            if not distYards and CMap.GetMapWorldSize then
                local w, h = Safe(CMap.GetMapWorldSize, tMap)
                if w and h and w > 0 and h > 0 then distYards = sqrt((dx * w) ^ 2 + (dy * h) ^ 2) end
            end
            local mAngle, mDist = NextMagicSteer()
            if mAngle then angle = mAngle end
            return angle, mDist or distYards
        end
        return
    end
    local qid = self:GetFocusedQuest()
    if not qid then return end
    local angle, distYards = ComputeMapVector(qid)
    local mAngle, mDist = NextMagicSteer()
    if mAngle then
        angle = mAngle
        if mDist and mDist > 0 then distYards = mDist end
    end
    if not angle then return end
    return angle, distYards or currentInfo.distance
end

--------------------------------------------------------------------------------
-- Marcador na tela (3D nativo via C_Navigation ou projeção direcional Azaath)
--------------------------------------------------------------------------------
local function FormatDist(yards)
    if not yards then return "" end
    if yards < 10 then return "Perto" end
    if yards >= 1000 then return format("%.1f km", yards / 1000) end
    return format("%d m", floor(yards + 0.5))
end

local function BuildMarker()
    if markerFrame then return end
    local c, media = Azaath.colors, Azaath.media

    local f = CreateFrame("Frame", "AzaathUIQuestNavMarker", UIParent)
    f:SetSize(48, 48)
    f:SetFrameStrata("MEDIUM")
    f:Hide()

    f.outer = f:CreateTexture(nil, "ARTWORK")
    f.outer:SetTexture(media.path .. "Diamond")
    f.outer:SetSize(24, 24)
    f.outer:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.outer:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.95)

    f.inner = f:CreateTexture(nil, "OVERLAY")
    f.inner:SetTexture(media.path .. "Diamond")
    f.inner:SetSize(15, 15)
    f.inner:SetPoint("CENTER", f.outer, "CENTER", 0, 0)
    f.inner:SetVertexColor(c.dark[1], c.dark[2], c.dark[3], 0.95)

    f.dot = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.dot:SetTexture(media.path .. "Diamond")
    f.dot:SetSize(7, 7)
    f.dot:SetPoint("CENTER", f.outer, "CENTER", 0, 0)
    f.dot:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 1)

    f.distText = f:CreateFontString(nil, "OVERLAY")
    f.distText:SetFont(media.font, 11, "OUTLINE")
    f.distText:SetPoint("TOP", f.outer, "BOTTOM", 0, -2)
    f.distText:SetTextColor(1, 1, 1, 0.95)

    f.tagText = f:CreateFontString(nil, "OVERLAY")
    f.tagText:SetFont(media.font, 10, "OUTLINE")
    f.tagText:SetPoint("BOTTOM", f.outer, "TOP", 0, 2)
    f.tagText:SetTextColor(c.gold[1], c.gold[2], c.gold[3], 0.95)

    markerFrame = f
end

-- vert = desnível em jardas (distância 3D do motor contra a distância no mapa, que é só
-- horizontal). A posição do pin na tela não serve: muda com a inclinação da câmera e
-- trocava Acima/Abaixo. O sentido (cima/baixo) não é exposto pelo cliente, só o tamanho.
local function ComputeContextTag(state, clamped, indoors, dist, vert)
    local elev
    if vert and vert >= 7 and dist and dist < 90 then elev = "diff" end

    if elev then
        return format(Azaath.L("Desnível %d m", "Elevation %d yd"), floor(vert + 0.5)), elev
    elseif state == NAV_IN_AREA or (dist and dist < 35) then
        return indoors and Azaath.L("Na área - aqui dentro", "In area - indoors") or Azaath.L("Na área", "In area"), nil
    elseif indoors then
        -- Jogador está em ambiente fechado e o objetivo está longe -> objetivo lá fora
        return Azaath.L("Lá fora", "Outdoors"), nil
    elseif state == NAV_OCCLUDED and dist and dist < 140 then
        -- Jogador está do lado de fora e o marcador está ocluso perto -> dentro/atrás de algo
        return Azaath.L("Dentro / Oculto", "Inside / Hidden"), nil
    end
    return nil, nil
end

local function PaintMarker(dist, tag, state, clamped)
    local c = Azaath.colors
    if state == NAV_IN_AREA or (dist and dist < 35) then
        markerFrame.outer:SetVertexColor(0.38, 0.92, 0.58, 0.95)
        markerFrame.dot:SetVertexColor(0.38, 0.92, 0.58, 1)
    elseif state == NAV_OCCLUDED then
        markerFrame.outer:SetVertexColor(1.00, 0.65, 0.28, 0.92)
        markerFrame.dot:SetVertexColor(1.00, 0.65, 0.28, 1)
    else
        markerFrame.outer:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.95)
        markerFrame.dot:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 1)
    end
    markerFrame.distText:SetText(FormatDist(dist))
    markerFrame.tagText:SetText(tag or "")
    markerFrame:SetAlpha(clamped and 0.72 or 0.96)
    markerFrame:Show()
end

local lastSync = 0

local function ComputeFastMapVector(questID)
    local CMap = _G.C_Map
    if not (CMap and CMap.GetBestMapForUnit and CMap.GetPlayerMapPosition) then return end
    local mapID = Safe(CMap.GetBestMapForUnit, "player")
    if not mapID then return end

    local pPos = Safe(CMap.GetPlayerMapPosition, mapID, "player")
    if not pPos then return end
    local px, py = pPos:GetXY()
    if not (px and py) then return end

    local tx, ty = GetCachedTargetPos(questID, mapID)
    if not (tx and ty) then
        local tMap, rx, ry = R.ResolveQuestTarget(questID, nil)
        if tMap and rx and ry and _G.UnitPosition and CMap.GetWorldPosFromMapPos and _G.CreateVector2D then
            local pwx, pwy, _, pInst = Safe(_G.UnitPosition, "player")
            local tInst, vec = Safe(CMap.GetWorldPosFromMapPos, tMap, _G.CreateVector2D(rx, ry))
            if pwx and pwy and tInst and tInst == pInst and vec and vec.GetXY then
                local twx, twy = vec:GetXY()
                local dNorth, dEast = twx - pwx, -(twy - pwy)
                return (atan2(dEast, dNorth) * RAD2DEG) % 360, sqrt(dNorth * dNorth + dEast * dEast), rx, ry, tMap
            end
        end
        return
    end

    local dx, dy = tx - px, ty - py
    local angle = (atan2(dx, -dy) * RAD2DEG) % 360

    local distYards
    if CMap.GetMapWorldSize then
        local w, h = Safe(CMap.GetMapWorldSize, mapID)
        if w and h and w > 0 and h > 0 then
            distYards = sqrt((dx * w) ^ 2 + (dy * h) ^ 2)
        end
    end
    return angle, distYards, tx, ty, mapID
end

--------------------------------------------------------------------------------
-- NPC do destino pela placa de nome: âncora 3D exata (o pin do motor usa a altura
-- do chão sob a coordenada do mapa e erra NPC em andar de cima / porão).
--------------------------------------------------------------------------------
local plateNpc = {}   -- unidade da placa -> id do NPC (lido ao surgir a placa)
local npcCacheAt, npcCacheQid, npcCacheId = 0, nil, nil

local function NpcIdFromUnit(unit)
    local g = Safe(_G.UnitGUID, unit)
    if type(g) ~= "string" or (_G.issecretvalue and _G.issecretvalue(g)) then return end
    local kind, _, _, _, _, id = strsplit("-", g)
    if kind == "Creature" then return tonumber(id) end
end

-- quem está no destino: missão não aceita = quem dá; pronta para entregar = quem recebe
local function TargetNpcId(qid)
    if customTarget or not qid then return end
    local now = GetTime()
    if npcCacheQid == qid and now - npcCacheAt < 1 then return npcCacheId end
    npcCacheAt, npcCacheQid, npcCacheId = now, qid, nil
    local qdb = Azaath:GetModule("QuestDB")
    local q = qdb and qdb.GetQuest and qdb:GetQuest(qid)
    if not q then return end
    if not IsQuestInLog(qid) then
        npcCacheId = q.startId
    else
        local QL = _G.C_QuestLog
        local done = QL and ((QL.ReadyForTurnIn and Safe(QL.ReadyForTurnIn, qid))
            or (QL.IsComplete and Safe(QL.IsComplete, qid)))
        if done == true then npcCacheId = q.endId end
    end
    return npcCacheId
end

local function FindTargetPlate(qid)
    local npc = TargetNpcId(qid)
    local CNP = _G.C_NamePlate
    if not (npc and npc > 0 and CNP and CNP.GetNamePlateForUnit) then return end
    for unit, id in pairs(plateNpc) do
        if id == npc then
            local plate = Safe(CNP.GetNamePlateForUnit, unit)
            if plate and not (plate.IsForbidden and plate:IsForbidden()) and plate:IsVisible() then
                return plate
            end
        end
    end
end

-- desnível: distância 3D do motor contra a horizontal no mapa (só perto, onde é confiável)
local function VerticalYards(dist3d, tMap, tx, ty)
    if not (dist3d and dist3d > 0 and dist3d < 90 and tMap and tx and ty) then return end
    local CMap = _G.C_Map
    if not (CMap and CMap.GetPlayerMapPosition and CMap.GetMapWorldSize) then return end
    local pPos = Safe(CMap.GetPlayerMapPosition, tMap, "player")
    local px, py
    if pPos and pPos.GetXY then px, py = pPos:GetXY() end
    local w, h = Safe(CMap.GetMapWorldSize, tMap)
    if not (px and py and w and h and w > 0 and h > 0) then return end
    local horiz = sqrt(((tx - px) * w) ^ 2 + ((ty - py) * h) ^ 2)
    if dist3d <= horiz then return 0 end
    local v = sqrt(dist3d * dist3d - horiz * horiz)
    -- diferença pequena perto do alvo é ruído entre a coordenada do mapa e a do motor
    if v < horiz * 0.3 then return 0 end
    return v
end

local lastNativeAt = 0
local NATIVE_GRACE = 0.75   -- segura o pin quando o motor some por instantes (evita piscar)

local lastTextAt = 0
UpdateNavigation = function(forceText)
    if not (M.db and M.db.enabled) then
        if markerFrame then markerFrame:Hide() end
        return
    end

    local qid = focusedQuestID
    currentInfo.questID = qid
    currentInfo.indoors = IsIndoors and (IsIndoors() == true) or false

    -- rastreia cadáver dinamicamente enquanto fantasma
    if _G.UnitIsGhost and _G.UnitIsGhost("player") then
        local CMap = _G.C_Map
        local CDeath = _G.C_DeathInfo
        if CMap and CDeath and CDeath.GetCorpseMapPosition and CMap.GetBestMapForUnit then
            local mapID = Safe(CMap.GetBestMapForUnit, "player")
            if mapID then
                local cPos = Safe(CDeath.GetCorpseMapPosition, mapID)
                if cPos and cPos.GetXY then
                    local cx, cy = cPos:GetXY()
                    if cx and cy and (cx ~= 0 or cy ~= 0) then
                        customTarget = { mapID = mapID, x = cx, y = cy, label = Azaath.L("Cadáver", "Corpse"), isCorpse = true }
                    end
                end
            end
        end
    elseif customTarget and customTarget.isCorpse then
        customTarget = nil
    end

    if not qid and not customTarget then
        Why("sem missão em foco (rastreie uma missão)")
        currentInfo.distance = nil
        currentInfo.state = nil
        currentInfo.contextTag = nil
        currentInfo.elevation = nil
        if markerFrame then markerFrame:Hide() end
        return
    end

    local now = GetTime()
    SyncQuestUserWaypoint(qid, now)
    local updateText = forceText or (now - lastTextAt >= 0.15)
    if updateText then lastTextAt = now end

    local navFrame, dist, state, clamped
    if NavSupported() and not navGone then
        local CNav = _G.C_Navigation
        navFrame = Safe(CNav.GetFrame)
        dist = Safe(CNav.GetDistance)
        state = Safe(CNav.GetTargetState)
        clamped = Safe(CNav.WasClampedToScreen) and true or false
    end

    local nx, ny
    if navFrame and navFrame.GetCenter then nx, ny = Safe(navFrame.GetCenter, navFrame) end
    -- no Forever GetTargetState devolve 0 (Invalid) mesmo com o pin ativo e distância válida
    -- (visto no navDiag): a distância positiva também confirma o pin nativo
    local hasNative3D = navFrame and navFrame:IsVisible() and nx and ny and (nx ~= 0 or ny ~= 0)
        and (state ~= NAV_INVALID or (type(dist) == "number" and dist > 0))

    -- diagnóstico (SavedVariables: questnav.navDiag): por que o pin nativo está ou não ativo
    if updateText then
        local st, CMap = _G.C_SuperTrack, _G.C_Map
        local d = format("sup=%s gone=%s frame=%s vis=%s state=%s ctr=%s,%s dist=%s clamp=%s cvar=%s stQ=%s stWp=%s hasWp=%s userWp=%s qid=%s",
            tostring(NavSupported()), tostring(navGone), tostring(navFrame ~= nil),
            tostring(navFrame and navFrame:IsVisible()), tostring(state),
            tostring(nx and floor(nx)), tostring(ny and floor(ny)), tostring(dist), tostring(clamped),
            tostring(_G.GetCVar and Safe(_G.GetCVar, "inGameNavigation")),
            tostring(st and st.GetSuperTrackedQuestID and Safe(st.GetSuperTrackedQuestID)),
            tostring(st and st.IsSuperTrackingUserWaypoint and Safe(st.IsSuperTrackingUserWaypoint)),
            tostring(CMap and CMap.HasUserWaypoint and Safe(CMap.HasUserWaypoint)),
            tostring(usingUserWaypoint), tostring(qid))
        if M.db.navDiag == nil or M.db.navDiag.d ~= d then
            M.db.navDiag = { time = date("%H:%M:%S"), d = d, native = hasNative3D and true or false }
        end
    end

    if not hasNative3D and pendingNativeCheckAt > 0 and now >= pendingNativeCheckAt then
        pendingNativeCheckAt = 0
        PlaceFallbackUserWaypoint(qid)
    end

    -- NPC do destino com placa visível: a âncora mais precisa (cabeça do NPC)
    local plate = M.db.worldMarker and FindTargetPlate(qid)

    -- Atualiza o caminho mágico independentemente de worldMarker / placa visível / ramo nativo
    local routeMap, routeX, routeY
    if customTarget then
        routeMap, routeX, routeY = customTarget.mapID, customTarget.x, customTarget.y
    elseif qid then
        local CMap = _G.C_Map
        local pMap = CMap and CMap.GetBestMapForUnit and Safe(CMap.GetBestMapForUnit, "player")
        routeMap, routeX, routeY = R.ResolveQuestTarget(qid, pMap)
    end
    if routeMap and routeX and routeY then
        magicState.missingSince = nil
        UpdateMagicPath(routeMap, routeX, routeY)
    end

    if hasNative3D then
        pendingNativeCheckAt = 0
        lastNativeAt = now
        currentInfo.distance = (type(dist) == "number" and dist >= 0) and dist or nil
        currentInfo.state = state
        currentInfo.clamped = clamped

        if navFrame.SetAlpha and navFrame:GetAlpha() > 0 then
            navFrame:SetAlpha(0)
        end

        if updateText then
            local vert = not clamped and VerticalYards(currentInfo.distance, routeMap, routeX, routeY) or nil
            local tag, elev = ComputeContextTag(state, clamped, currentInfo.indoors, currentInfo.distance, vert)
            if not tag and not magicState.isCoarse then
                local meta = M:GetRouteMeta()
                if meta and meta.hint then tag = meta.hint end
            end
            currentInfo.contextTag = tag
            currentInfo.elevation = elev
        end

        if M.db.worldMarker then
            if not markerFrame then BuildMarker() end
            markerFrame:ClearAllPoints()
            if plate and not clamped then
                markerFrame:SetPoint("BOTTOM", plate, "TOP", 0, 6)
            else
                markerFrame:SetPoint("CENTER", navFrame, "CENTER", 0, 0)
            end
            if updateText or not markerFrame:IsShown() then
                PaintMarker(currentInfo.distance, currentInfo.contextTag, state, clamped)
            end
            return
        end
    elseif M.db.worldMarker and markerFrame and markerFrame:IsShown() and now - lastNativeAt < NATIVE_GRACE then
        -- o motor apagou o pin por instantes (atualização do registro, troca de rastreio):
        -- mantém o losango onde estava em vez de saltar para a projeção direcional
        if plate then
            markerFrame:ClearAllPoints()
            markerFrame:SetPoint("BOTTOM", plate, "TOP", 0, 6)
        end
        return
    end

    -- sem pin do motor mas com a placa do NPC à vista: usa a placa (posição 3D real)
    if plate then
        local _, mapDist = ComputeFastMapVector(qid)
        currentInfo.distance = mapDist
        currentInfo.state, currentInfo.clamped, currentInfo.elevation = nil, false, nil
        currentInfo.contextTag = ComputeContextTag(nil, false, currentInfo.indoors, mapDist, nil)
        markerFrame:ClearAllPoints()
        markerFrame:SetPoint("BOTTOM", plate, "TOP", 0, 6)
        if updateText or not markerFrame:IsShown() then
            PaintMarker(mapDist, currentInfo.contextTag, nil, false)
        end
        return
    end

    -- Fallback direcional na tela (atualiza posição a cada frame para 100% de fluidez)
    local angle, mapDist, tx, ty
    if customTarget then
        local CMap = _G.C_Map
        local tMap = customTarget.mapID
        local pPos = tMap and CMap and CMap.GetPlayerMapPosition and Safe(CMap.GetPlayerMapPosition, tMap, "player")
        local px, py
        if pPos and pPos.GetXY then px, py = pPos:GetXY() end
        if px and py then
            local dx, dy = customTarget.x - px, customTarget.y - py
            angle = (atan2(dx, -dy) * RAD2DEG) % 360
            if CMap.GetMapWorldSize then
                local w, h = Safe(CMap.GetMapWorldSize, tMap)
                if w and h and w > 0 and h > 0 then mapDist = sqrt((dx * w) ^ 2 + (dy * h) ^ 2) end
            end
            tx, ty = customTarget.x, customTarget.y
        end
    else
        angle, mapDist, tx, ty = ComputeFastMapVector(qid)
    end
    if routeX and routeY then
        local mAngle, mDist = NextMagicSteer()
        if mAngle then
            angle = mAngle
            if mDist and mDist > 0 then mapDist = mDist end
        end
        magicState.missingSince = nil
    else
        Why("sem posição do alvo no mapa (qid=" .. tostring(qid) .. ")")
        -- a posição da missão some por instantes (registro atualizando): só apaga após 2 s
        magicState.missingSince = magicState.missingSince or now
        if now - magicState.missingSince > 2 then ClearMagicPath() end
    end
    currentInfo.distance = mapDist
    currentInfo.state = nil
    currentInfo.elevation = nil
    currentInfo.mapX, currentInfo.mapY = tx, ty

    local tag = ComputeContextTag(nil, false, currentInfo.indoors, mapDist, nil)
    if not tag and not magicState.isCoarse then
        local meta = M:GetRouteMeta()
        if meta and meta.hint then tag = meta.hint end
    end
    currentInfo.contextTag = tag

    if M.db.worldMarker and angle and GetPlayerFacing then
        local facing = Safe(GetPlayerFacing)
        if facing then
            if not markerFrame then BuildMarker() end
            local h = (360 - facing * RAD2DEG) % 360
            local delta = (angle - h + 540) % 360 - 180
            local fov = 52
            local offscreen = abs(delta) > fov
            currentInfo.clamped = offscreen

            local sw = UIParent:GetWidth() or 1280
            local sh = UIParent:GetHeight() or 768
            local clampedDelta = delta
            if clampedDelta > fov then clampedDelta = fov
            elseif clampedDelta < -fov then clampedDelta = -fov end

            local x = (clampedDelta / fov) * (sw * 0.42)
            local y = sh * 0.14
            markerFrame:ClearAllPoints()
            markerFrame:SetPoint("CENTER", UIParent, "CENTER", x, y)
            if updateText or not markerFrame:IsShown() then
                PaintMarker(mapDist, tag, nil, offscreen)
            else
                markerFrame:SetAlpha(offscreen and 0.72 or 0.96)
            end
            return
        end
    end

    if markerFrame then markerFrame:Hide() end
end

--------------------------------------------------------------------------------
-- Driver e eventos
--------------------------------------------------------------------------------
local driver = CreateFrame("Frame", nil, UIParent)

driver:SetScript("OnUpdate", function()
    UpdateNavigation(false)

    local now = GetTime()
    if now - lastSync >= 0.4 then
        lastSync = now
        local qt = Azaath:GetModule("QuestTracker")
        if qt and qt.UpdateNavBadge then qt:UpdateNavBadge() end
    end
end)

driver:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" then
        if unit then plateNpc[unit] = NpcIdFromUnit(unit) end
        return
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if unit then plateNpc[unit] = nil end
        return
    end
    if event == "NAVIGATION_FRAME_CREATED" then
        navGone = false
    elseif event == "NAVIGATION_FRAME_DESTROYED" then
        navGone = true
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingSuperTrack then
            ApplySuperTrack(focusedQuestID)
        end
        local eng = Azaath.NavEngine
        local _, _, _, pInst = Safe(_G.UnitPosition, "player")
        if eng and eng.Preload and pInst then Safe(eng.Preload, pInst) end
    elseif event == "PLAYER_ENTERING_WORLD" then
        if not focusedQuestID and _G.C_SuperTrack and _G.C_SuperTrack.GetSuperTrackedQuestID then
            local qid = Safe(_G.C_SuperTrack.GetSuperTrackedQuestID)
            if qid and qid > 0 then focusedQuestID = qid end
        end
        if _G.C_Timer and _G.C_Timer.After then
            _G.C_Timer.After(1.0, function()
                local eng = Azaath.NavEngine
                local _, _, _, pInst = Safe(_G.UnitPosition, "player")
                if eng and eng.Preload and pInst then Safe(eng.Preload, pInst) end
            end)
        end
    end
    UpdateNavigation()
    local qt = Azaath:GetModule("QuestTracker")
    if qt and qt.Refresh then qt:Refresh() end
end)

function M:OnInitialize()
    self.db = Azaath.db.questnav
    if self.db then
        if self.db.routeStyle == nil then self.db.routeStyle = "balanced" end
        if self.db.useTaxi == nil then self.db.useTaxi = true end
    end
end

function M:OnEnable()
    if not (self.db and self.db.enabled) then return end
    -- diagnóstico: resultado do carregamento do motor de rotas (Nav/API.lua) a cada início
    do
        local d, eng = Azaath.navLoadDiag, Azaath.NavEngine
        local avail = {}
        for _, inst in ipairs({ 0, 1 }) do avail[#avail + 1] = inst .. "=" .. tostring(eng and eng.Available and eng.Available(inst)) end
        self.db.navLoadDiag = { time = date("%H:%M:%S"), tag = "fix7", avail = table.concat(avail, " "),
            load = d and ("decodes=" .. tostring(d.decodes) .. " C_EncodingUtil=" .. d.enc .. " b64=" .. d.b64 .. " zlib=" .. d.zlib
                .. " dados=" .. d.data .. " mapas=[" .. d.maps .. "] descartados=[" .. d.dropped .. "]") or "navLoadDiag ausente",
            eng = tostring(eng), loadAddOn = tostring(_G.LoadAddOn) .. " C_AddOns=" .. tostring(_G.C_AddOns) }
    end
    BuildMarker()
    -- placas que já estavam na tela no /reload
    local CNP = _G.C_NamePlate
    if CNP and CNP.GetNamePlates then
        for _, plate in ipairs(Safe(CNP.GetNamePlates) or {}) do
            local u = plate.namePlateUnitToken
            if u then plateNpc[u] = NpcIdFromUnit(u) end
        end
    end
    for _, ev in ipairs({
        "PLAYER_ENTERING_WORLD",
        "PLAYER_REGEN_ENABLED",
        "SUPER_TRACKING_CHANGED",
        "NAVIGATION_FRAME_CREATED",
        "NAVIGATION_FRAME_DESTROYED",
        "QUEST_LOG_UPDATE",
        "ZONE_CHANGED",
        "ZONE_CHANGED_INDOORS",
        "PLAYER_DEAD",
        "PLAYER_ALIVE",
        "PLAYER_UNGHOST",
        "NAME_PLATE_UNIT_ADDED",
        "NAME_PLATE_UNIT_REMOVED",
    }) do
        Azaath.SafeRegister(driver, ev)
    end
    UpdateNavigation()
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0.5, function()
            local eng = Azaath.NavEngine
            local _, _, _, pInst = Safe(_G.UnitPosition, "player")
            if eng and eng.Preload and pInst then Safe(eng.Preload, pInst) end
        end)
    end
end

_G.SLASH_AZAATHNAV1 = "/azaathnav"
_G.SlashCmdList["AZAATHNAV"] = function()
    local CMap = _G.C_Map
    local bMap = CMap and CMap.GetBestMapForUnit and Safe(CMap.GetBestMapForUnit, "player")
    local tMap = (customTarget and customTarget.mapID) or bMap
    local pPos = tMap and CMap and CMap.GetPlayerMapPosition and Safe(CMap.GetPlayerMapPosition, tMap, "player")
    local px, py
    if pPos and pPos.GetXY then px, py = pPos:GetXY() end
    local a, d = M:GetCompassVector()
    local eng = Azaath.NavEngine
    local _, _, _, pInst = Safe(_G.UnitPosition, "player")
    print(format("|cff5edee6[Azaath Nav]|r en=%s wm=%s cp=%s mp=%s eng=%s avail=%s nodes=%d bMap=%s px=%s py=%s custom=%s ang=%s dist=%s mk=%s",
        tostring(M.db and M.db.enabled),
        tostring(M.db and M.db.worldMarker),
        tostring(M.db and M.db.compassPin),
        tostring(M.db and M.db.magicPath),
        tostring(eng ~= nil),
        tostring(eng and pInst and eng.Available and eng.Available(pInst)),
        magicState.nodes and #magicState.nodes or 0,
        tostring(bMap),
        tostring(px and format("%.3f", px) or "nil"),
        tostring(py and format("%.3f", py) or "nil"),
        tostring(customTarget and format("%d:%.1f,%.1f", customTarget.mapID, customTarget.x*100, customTarget.y*100) or "nil"),
        tostring(a and floor(a) or "nil"),
        tostring(d and floor(d) or "nil"),
        tostring(markerFrame and markerFrame:IsShown())))
    -- para onde o pin 3D do jogo aponta (ponto do usuário) x alvo do Azaath (bússola / caminho)
    local st = _G.C_SuperTrack
    local wp = CMap and CMap.GetUserWaypoint and Safe(CMap.GetUserWaypoint)
    local wx, wy
    if wp and wp.position and wp.position.GetXY then wx, wy = wp.position:GetXY() end
    local qx, qy
    if focusedQuestID and bMap then qx, qy = GetQuestTargetMapPos(focusedQuestID, bMap) end
    local CNav = _G.C_Navigation
    print(format("|cff5edee6[Azaath Nav]|r qid=%s alvo=%s wp=%s stWp=%s stQ=%s navDist=%s getWp=%s",
        tostring(focusedQuestID),
        qx and format("%d:%.1f,%.1f", bMap, qx * 100, qy * 100) or "nil",
        wx and format("%s:%.1f,%.1f", tostring(wp.uiMapID), wx * 100, wy * 100) or tostring(wp),
        tostring(st and st.IsSuperTrackingUserWaypoint and Safe(st.IsSuperTrackingUserWaypoint)),
        tostring(st and st.GetSuperTrackedQuestID and Safe(st.GetSuperTrackedQuestID)),
        tostring(CNav and CNav.GetDistance and Safe(CNav.GetDistance)),
        tostring(CMap and CMap.GetUserWaypoint ~= nil)))
    local pd = eng and eng.partDiag and pInst and eng.partDiag[pInst]
    local ld = Azaath.navLoadDiag
    print(format("|cff5edee6[Azaath Nav]|r status=%s(%s) why=%s part=%s:%s load=%s",
        tostring(magicState.status),
        tostring(magicState.statusText or "-"),
        tostring(M.db and M.db.pathDiag and M.db.pathDiag.why or "-"),
        tostring(pd and pd.part or "-"),
        tostring(pd and pd.reason or "-"),
        tostring(ld and ("dec=" .. tostring(ld.decodes) .. " maps=[" .. ld.maps .. "] drop=[" .. ld.dropped .. "]") or "-")))
end
