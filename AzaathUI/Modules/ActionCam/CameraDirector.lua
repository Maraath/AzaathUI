--[[----------------------------------------------------------------------------
    AzaathUI - Modules/ActionCam/CameraDirector.lua
    Diretor de câmera: ÚNICO módulo que grava ombro (test_cameraOverShoulder),
    inclinação (test_cameraDynamicPitchBaseFovPad) e o zoom extra da Câmera
    Action. Os outros módulos só pedem:
      * base do ombro (preferência do jogador, com transição suave);
      * camadas somadas por nome (tremor, recuo, foco de conjuração...);
      * camadas de zoom por nome (+ afasta, - aproxima), reconciliadas pela
        soma: nada de "aproxima X e depois devolve X" espalhado pelo código.
    O ombro é proporcional à distância da câmera (enquadramento igual de perto
    e de longe). Cenas (NPC, ficha) suspendem o diretor; ao sair, ele volta
    misturando a partir de onde a cena deixou a câmera.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local _G = _G

local AC = Azaath.ActionCam or {}
Azaath.ActionCam = AC

local Cam = {}
AC.Cam = Cam

local CreateFrame   = _G.CreateFrame
local GetTime       = _G.GetTime
local GetCameraZoom = _G.GetCameraZoom

local pairs, tonumber, format = pairs, tonumber, string.format
local abs, exp, floor, max, min = math.abs, math.exp, math.floor, math.max, math.min

local SHOULDER_FADE  = 0.35   -- transição da base do ombro (mesmo tempo do tween antigo)
local RESUME_FADE    = 0.35   -- volta suave depois de uma cena
local SHOULDER_REF   = 8      -- distância (jardas) em que o ombro vale 100%
local SHOULDER_MIN_K = 0.45
local SHOULDER_MAX_K = 1.6
local ZOOM_STEP_MIN  = 0.15   -- menor passo de zoom que vale a pena mandar
local WRITE_EPS      = 0.001

--------------------------------------------------------------------------------
-- Estado
--------------------------------------------------------------------------------
local baseFrom, baseTo, baseStart = 0, 0, 0
local offsets = { shoulder = {}, pitch = {}, head = {} }
local zoomLayers = {}
local zoomApplied = 0

-- Foco no inimigo travado: força entra suave em vez de pular
local FOCUS_FADE = 0.6
local focus = { active = false, yawFrom = 0, yawTo = 0, pitchFrom = 0, pitchTo = 0, start = 0 }
local pulseToken = {}

-- Situação atual (Situations.lua): mola criticamente amortecida para ombro, inclinação e cabeça
local sit = {
    name = "-",
    mulPos = 1, mulVel = 0, mulTo = 1,
    pitchPos = 0, pitchVel = 0, pitchTo = 0,
    headPos = 0.16, headVel = 0, headTo = 0.16,
    omega = 7.5,
}

local rig = {
    turnRate = 0,
    turnNorm = 0,
    clutch = 1,
    wallCrush = 0,
    collisionCrush = 0,
    lastZoom = nil,
    zoomSpeedOverride = nil,
    headMovingDamp = nil,
    headStanding = nil,
    autoFocusActive = false,
    mouseScaled = false,
    lastZoomCmdAt = 0,
    lastZoomTarget = 0,
}

local lastWritten = {}
local wasSuspended = false
local resumeStart, resumeShoulder, resumePitch = nil, nil, nil

local out = { shoulder = 0, pitch = 0, zoomK = 1, zoom = 0, head = 0 }

local function SmoothStep(t)
    if t <= 0 then return 0 end
    if t >= 1 then return 1 end
    return t * t * (3 - 2 * t)
end

local function StepSpring(pos, vel, goal, w, damp, dt, eps)
    vel = (vel + (goal - pos) * (w * w) * dt) * damp
    pos = pos + vel * dt
    if abs(goal - pos) < eps and abs(vel) < eps * 2 then
        return goal, 0
    end
    return pos, vel
end

local function ReadCVarNumber(name)
    local get = _G.C_CVar and _G.C_CVar.GetCVar or _G.GetCVar
    if not get then return nil end
    local ok, v = pcall(get, name)
    return ok and tonumber(v) or nil
end

local function WriteEps(name, value, eps, fmt)
    local last = lastWritten[name]
    if last and abs(last - value) < eps then return end
    lastWritten[name] = value
    AC.SetCVar(name, format(fmt, value))
end

local function Write(name, value)
    WriteEps(name, value, WRITE_EPS, "%.3f")
end

local function Sum(t)
    local s = 0
    for _, v in pairs(t) do s = s + v end
    return s
end

local function CurrentZoom()
    if not GetCameraZoom then return nil end
    local z = GetCameraZoom()
    if z == nil or (Azaath.IsSecret and Azaath.IsSecret(z)) then return nil end
    return tonumber(z)
end

local function BaseShoulderNow(now)
    local t = (now - baseStart) / SHOULDER_FADE
    return baseFrom + (baseTo - baseFrom) * SmoothStep(t)
end

local function ShoulderZoomFactor(db)
    if db.shoulderZoomScale == false then return 1 end
    local z = CurrentZoom()
    if not z then return out.zoomK end
    return max(SHOULDER_MIN_K, min(SHOULDER_MAX_K, z / SHOULDER_REF))
end

--------------------------------------------------------------------------------
-- Zoom por camada: cada uma guarda o pedido (want) e o que o jogo de fato
-- andou (done). Ao soltar a camada, devolve só o "done" e esquece o resto:
-- se o limite mínimo/máximo cortou o movimento, nada de dívida acumulada
-- (era isso que fazia a câmera "andar" sozinha com o tempo).
--------------------------------------------------------------------------------
local function MoveZoom(diff, cur, db)
    if diff > 0 then
        if not _G.CameraZoomOut then return 0 end
        local maxDist = 15 * (ReadCVarNumber("cameraDistanceMaxZoomFactor") or 2.6)
        local actual = cur and min(diff, max(0, maxDist - cur)) or diff
        if actual < ZOOM_STEP_MIN then return 0 end
        _G.CameraZoomOut(actual)
        return actual
    else
        if not _G.CameraZoomIn then return 0 end
        local floorZoom = max(1.8, (db and tonumber(db.minCameraZoom)) or 0)
        local actual = cur and min(-diff, max(0, cur - floorZoom)) or -diff
        if actual < ZOOM_STEP_MIN then return 0 end
        _G.CameraZoomIn(actual)
        return -actual
    end
end

local function ReconcileZoom(db, now)
    local wantTotal = Sum(zoomLayers)
    local diff = wantTotal - zoomApplied
    if abs(diff) >= ZOOM_STEP_MIN
        and ((now - rig.lastZoomCmdAt) >= 0.10 or abs(wantTotal - rig.lastZoomTarget) >= 0.40)
    then
        local cur = CurrentZoom()
        local moved = MoveZoom(diff, cur, db)
        zoomApplied = zoomApplied + moved
        rig.lastZoomCmdAt = now
        rig.lastZoomTarget = wantTotal
    end
end

--------------------------------------------------------------------------------
-- Laço principal
--------------------------------------------------------------------------------
local driver = CreateFrame("Frame", "AzaathUICameraDirector", _G.UIParent)
local running = false

local function Stop()
    running = false
    driver:SetScript("OnUpdate", nil)
end

local function Tick(_, elapsed)
    local db = AC.DB and AC.DB()
    if not db or not db.enabled then
        Stop()
        return
    end

    if AC.npcCinematicActive then
        wasSuspended = true
        return
    end

    local now = GetTime()
    local dt = min(elapsed or 0.016, 0.05)
    if wasSuspended then
        -- A cena mexeu nas CVars por fora: parte de onde ela deixou
        wasSuspended = false
        lastWritten = {}
        resumeStart = now
        resumeShoulder = ReadCVarNumber("test_cameraOverShoulder")
        resumePitch = ReadCVarNumber("test_cameraDynamicPitchBaseFovPad")
    end

    -- Mola criticamente amortecida da situação (ζ = 1 -> damping = 2 * ω)
    local w = sit.omega
    local damp = exp(-2 * w * dt)
    sit.mulPos, sit.mulVel = StepSpring(sit.mulPos, sit.mulVel, sit.mulTo, w, damp, dt, 0.0005)
    sit.pitchPos, sit.pitchVel = StepSpring(sit.pitchPos, sit.pitchVel, sit.pitchTo, w, damp, dt, 0.0005)
    sit.headPos, sit.headVel = StepSpring(sit.headPos, sit.headVel, sit.headTo, w, damp, dt, 0.001)

    local z = CurrentZoom()
    out.zoomK = (db.shoulderZoomScale == false or not z) and 1
        or max(SHOULDER_MIN_K, min(SHOULDER_MAX_K, z / SHOULDER_REF))

    local onTaxi = _G.UnitOnTaxi and _G.UnitOnTaxi("player")
    if onTaxi and Azaath.IsSecret and Azaath.IsSecret(onTaxi) then onTaxi = false end

    -- Atenuação dinâmica pela distância: 100% perto (<=7m), cai suavemente até 0.05 longe (>=20m); no táxi fica 1.25x
    local zoomDamp = z and max(0.05, min(1.0, (20 - z) / 13)) or 1
    local dynScale = onTaxi and 1.25 or zoomDamp
    local effMul = onTaxi and sit.mulPos or (1 + (sit.mulPos - 1) * zoomDamp)

    local base = (db.shoulderEnabled == false) and 0
        or BaseShoulderNow(now) * effMul * out.zoomK
    local shoulder = base + Sum(offsets.shoulder) * dynScale

    local pitchOffset = (Sum(offsets.pitch) + sit.pitchPos) * dynScale
    local pitchBase = db.dynamicPitch and (tonumber(db.dynamicPitchStrength) or 0.4)
        or (abs(pitchOffset) > 0.005 and 0.25 or 0)
    local pitch = pitchBase + pitchOffset
    pitch = max(0, min(1, pitch))

    if resumeStart then
        local k = 1 - SmoothStep((now - resumeStart) / RESUME_FADE)
        if k <= 0 then
            resumeStart = nil
        else
            if resumeShoulder then shoulder = shoulder + (resumeShoulder - shoulder) * k end
            if resumePitch then pitch = pitch + (resumePitch - pitch) * k end
        end
    end

    out.shoulder, out.pitch = shoulder, pitch
    Write("test_cameraOverShoulder", shoulder)
    Write("test_cameraDynamicPitchBaseFovPad", pitch)

    if focus.active then
        if not rig.autoFocusActive then
            rig.autoFocusActive = true
            AC.SetCVar("test_cameraTargetFocusEnemyEnable", 1)
            lastWritten.test_cameraTargetFocusEnemyStrengthYaw = nil
            lastWritten.test_cameraTargetFocusEnemyStrengthPitch = nil
        end
        local fk = SmoothStep((now - focus.start) / FOCUS_FADE)
        local yawVal = focus.yawFrom + (focus.yawTo - focus.yawFrom) * fk
        local pitchVal = focus.pitchFrom + (focus.pitchTo - focus.pitchFrom) * fk
        WriteEps("test_cameraTargetFocusEnemyStrengthYaw", yawVal, 0.02, "%.2f")
        WriteEps("test_cameraTargetFocusEnemyStrengthPitch", pitchVal, 0.02, "%.2f")
    elseif rig.autoFocusActive then
        rig.autoFocusActive = false
        AC.SetCVar("test_cameraTargetFocusEnemyEnable", 0)
    end

    -- Velocidade de zoom assimétrica (Hit-Stop)
    WriteEps("cameraZoomSpeed", rig.zoomSpeedOverride or 18, 0.5, "%.1f")

    ReconcileZoom(db, now)
    out.zoom = zoomApplied
end

function Cam.Wake()
    if running then return end
    running = true
    lastWritten = {}
    AC.SetCVar("cameraFov", 90)
    driver:SetScript("OnUpdate", Tick)
end

-- Alguém gravou as CVars por fora: regrava tudo no próximo quadro
function Cam.Invalidate()
    lastWritten = {}
end

--------------------------------------------------------------------------------
-- API para os outros módulos
--------------------------------------------------------------------------------
function Cam.SetBaseShoulder(value, instant)
    value = tonumber(value) or 0
    local now = GetTime()
    if instant then
        baseFrom, baseTo = value, value
    else
        baseFrom = BaseShoulderNow(now)
        baseTo = value
    end
    baseStart = now
    Cam.Wake()
end

function Cam.GetBaseShoulderGoal()
    return baseTo
end

-- channel = "shoulder" | "pitch"; value nil ou 0 remove a camada
function Cam.SetOffset(layer, channel, value)
    local t = offsets[channel]
    if not t then return end
    if value == nil or value == 0 then
        t[layer] = nil
    else
        t[layer] = value
        Cam.Wake()
    end
end

-- delta > 0 afasta, < 0 aproxima; nil ou 0 remove a camada
function Cam.SetZoom(layer, delta)
    if delta == nil or delta == 0 then
        zoomLayers[layer] = nil
    else
        zoomLayers[layer] = delta
    end
    Cam.Wake()
end

-- Troca de situação: muda o alvo da mola mantendo posição e velocidade atuais
function Cam.SetSituation(name, shoulderMul, pitchAdd, duration, headStrength)
    sit.mulTo = tonumber(shoulderMul) or 1
    sit.pitchTo = tonumber(pitchAdd) or 0
    sit.headTo = tonumber(headStrength) or 0.16
    local dur = max(0.08, tonumber(duration) or 0.6)
    sit.omega = 4.6 / dur
    sit.name = name or "-"
    Cam.Wake()
end

function Cam.SetTurnRate(rate)
    rig.turnRate = tonumber(rate) or 0
    rig.turnNorm = min(1, abs(rig.turnRate) / 2.5)
end

function Cam.SetZoomSpeed(speed)
    rig.zoomSpeedOverride = speed and tonumber(speed) or nil
    Cam.Wake()
end

function Cam.SetHeadDamp(dampRate, standingStrength)
    rig.headMovingDamp = dampRate and tonumber(dampRate) or nil
    rig.headStanding = standingStrength and tonumber(standingStrength) or nil
end

-- Distância "do jogador" = zoom atual sem o extra das camadas
function Cam.GetUserZoom()
    local z = CurrentZoom()
    return z and (z - zoomApplied) or nil
end

-- Move a distância base (memória de zoom por situação); devolve o que andou
function Cam.ZoomBy(delta)
    if not delta or abs(delta) < ZOOM_STEP_MIN then return 0 end
    return MoveZoom(delta, CurrentZoom(), AC.DB and AC.DB())
end

-- Zoom de ida e volta: segura "hold" segundos e solta (golpes, investidas)
function Cam.PulseZoom(layer, delta, hold)
    pulseToken[layer] = (pulseToken[layer] or 0) + 1
    local token = pulseToken[layer]
    Cam.SetZoom(layer, delta)
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(hold or 0.2, function()
            if pulseToken[layer] == token then Cam.SetZoom(layer, nil) end
        end)
    end
end

-- Foco no inimigo: entra em FOCUS_FADE s a partir de 0; desligar é imediato
function Cam.SetEnemyFocus(on, yaw, pitch)
    if on then
        AC.SetCVar("test_cameraTargetFocusEnemyEnable", 1)
        if not focus.active then
            focus.yawFrom, focus.pitchFrom = 0, 0
        else
            local fk = SmoothStep((GetTime() - focus.start) / FOCUS_FADE)
            focus.yawFrom = focus.yawFrom + (focus.yawTo - focus.yawFrom) * fk
            focus.pitchFrom = focus.pitchFrom + (focus.pitchTo - focus.pitchFrom) * fk
        end
        focus.active = true
        rig.autoFocusActive = true
        focus.yawTo, focus.pitchTo = yaw or 0.7, pitch or 0.2
        focus.start = GetTime()
        lastWritten.test_cameraTargetFocusEnemyStrengthYaw = nil
        lastWritten.test_cameraTargetFocusEnemyStrengthPitch = nil
        Cam.Wake()
    else
        focus.active = false
        rig.autoFocusActive = false
        AC.SetCVar("test_cameraTargetFocusEnemyEnable", 0)
        Cam.Wake()
    end
end

-- Teste fora de combate: até onde o cliente aceita o cameraFov (faixa 50..90)
function Cam.ProbeFov()
    if _G.InCombatLockdown and _G.InCombatLockdown() then return Azaath.L("saia do combate para testar", "leave combat to test") end
    local orig = ReadCVarNumber("cameraFov")
    local function try(v)
        AC.SetCVar("cameraFov", v)
        return ReadCVarNumber("cameraFov")
    end
    local hi, lo = try(90), try(50)
    if orig then AC.SetCVar("cameraFov", orig) end
    return format(Azaath.L("cameraFov atual=%s aceita de %s a %s", "cameraFov current=%s accepts %s to %s"), tostring(orig), tostring(lo), tostring(hi))
end

function Cam.GetZoom(layer)
    return zoomLayers[layer] or 0
end

-- Desligar a Câmera Action: zera as camadas e devolve o zoom extra na hora
-- (a base do ombro fica, para religar como estava)
function Cam.ClearAll()
    for _, t in pairs(offsets) do
        for k in pairs(t) do t[k] = nil end
    end
    for k in pairs(zoomLayers) do zoomLayers[k] = nil end
    rig.zoomSpeedOverride = nil
    rig.headMovingDamp = nil
    rig.headStanding = nil
    rig.wallCrush = 0
    rig.collisionCrush = 0
    rig.lastZoom = nil
    if rig.autoFocusActive and not focus.active then
        rig.autoFocusActive = false
        AC.SetCVar("test_cameraTargetFocusEnemyEnable", 0)
    end
    if rig.mouseScaled then
        rig.mouseScaled = false
        if AC.ApplyMouseLookSpeed then AC.ApplyMouseLookSpeed() end
    end
    AC.SetCVar("cameraFov", 90)
    AC.SetCVar("cameraZoomSpeed", 18)
    AC.SetCVar("test_cameraHeadMovementMovingDampRate", "3.5")
    AC.SetCVar("test_cameraHeadMovementStandingStrength", "0.25")
    ReconcileZoom(AC.DB and AC.DB(), GetTime())
    resumeStart = nil
    lastWritten = {}
end

function Cam.Diag()
    local parts = { format("sit=%s ombro=%.3f(x%.2f,sit%.2f) incl=%.3f head=%.2f par=%.2f clutch=%.2f giro=%.2f z=%.1f(ex%.1f)",
        sit.name, out.shoulder, out.zoomK, sit.mulTo, out.pitch, out.head, rig.wallCrush, rig.clutch, rig.turnRate,
        CurrentZoom() or -1, zoomApplied) }
    local cvarSh = ReadCVarNumber("test_cameraOverShoulder")
    local cvarDyn = ReadCVarNumber("test_cameraDynamicPitch")
    local cvarPit = ReadCVarNumber("test_cameraDynamicPitchBaseFovPad")
    local cvarHead = ReadCVarNumber("test_cameraHeadMovementStrength")
    local cvarKeep = ReadCVarNumber("CameraKeepCharacterCentered")
    local cvarZSpd = ReadCVarNumber("cameraZoomSpeed")
    local cvarSmooth = ReadCVarNumber("cameraSmoothStyle")
    parts[#parts + 1] = format("CVar[sh=%s dyn=%s pit=%s head=%s keep=%s smooth=%s zspd=%s]",
        tostring(cvarSh), tostring(cvarDyn), tostring(cvarPit), tostring(cvarHead), tostring(cvarKeep), tostring(cvarSmooth), tostring(cvarZSpd))
    for ch, t in pairs(offsets) do
        for k, v in pairs(t) do parts[#parts + 1] = format("%s.%s=%.3f", ch, k, v) end
    end
    for k, v in pairs(zoomLayers) do parts[#parts + 1] = format("zoom.%s=%.2f", k, v) end
    return table.concat(parts, " ")
end

if Azaath.commands then
    Azaath.commands.camera = function(arg)
        if arg == "fov" then
            Azaath:Print(Azaath.L("câmera: ", "camera: ") .. Cam.ProbeFov())
            return
        end
        if arg == "test" then
            Azaath:Print(Azaath.L("câmera test: 1) ombro +1.5 (1s), 2) pitch 1.0 (1s), 3) zoom -2.5 (1s)", "camera test: 1) shoulder +1.5 (1s), 2) pitch 1.0 (1s), 3) zoom -2.5 (1s)"))
            Cam.SetOffset("diag", "shoulder", 1.5)
            _G.C_Timer.After(1.0, function()
                Cam.SetOffset("diag", "shoulder", nil)
                Cam.SetOffset("diag", "pitch", 0.6)
                _G.C_Timer.After(1.0, function()
                    Cam.SetOffset("diag", "pitch", nil)
                    Cam.SetZoomSpeed(45)
                    Cam.SetZoom("diag", -2.5)
                    _G.C_Timer.After(0.6, function()
                        Cam.SetZoom("diag", nil)
                        Cam.SetZoomSpeed(nil)
                        Azaath:Print(Azaath.L("câmera test: concluído", "camera test: done"))
                    end)
                end)
            end)
            return
        end
        Azaath:Print(Azaath.L("câmera: ", "camera: ") .. Cam.Diag())
    end
end
