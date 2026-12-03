--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Tags.lua
    Sistema de Tags programáveis (F3):
      * Sintaxe: [tag], [tag:arg], [tag{arg}], texto literal, |cffRRGGBB...|r e [mouseover]
      * Compilação com cache por string de formato
      * Coalescing de eventos (0.12s) e proteção contra valores secretos (Forever)
------------------------------------------------------------------------------]]

local _, Azaath = ...

local _G = _G
local type, pairs, ipairs, pcall, tostring = type, pairs, ipairs, pcall, tostring
local tconcat = table.concat
local UnitExists = UnitExists
local UnitIsUnit = UnitIsUnit

local COALESCE_DELAY = 0.12

local SECRET_SENTINEL = {}
local Tags = {
    methods  = {},
    info     = {},
    order    = {},
    compiled = {},
    active   = setmetatable({}, { __mode = "k" }),
    SECRET   = SECRET_SENTINEL,
}
Azaath.Tags = Tags

local eventFrame = CreateFrame("Frame")
local registeredEvents = {}
local dirtyUnits = {}
local flushScheduled = false

local function EnsureEvent(ev)
    if not ev or ev == "" or registeredEvents[ev] then return end
    registeredEvents[ev] = true
    Azaath.SafeRegister(eventFrame, ev)
end

function Azaath:AddTag(name, events, fn, category, descKey)
    if type(name) ~= "string" or type(fn) ~= "function" then return end
    Tags.methods[name] = { fn = fn, events = events or "" }
    if not Tags.info[name] then
        Tags.order[#Tags.order + 1] = name
    end
    Tags.info[name] = {
        name = name,
        category = category or "other",
        descKey = descKey,
        events = events or "",
    }
    if type(events) == "string" then
        for ev in events:gmatch("%S+") do
            EnsureEvent(ev)
        end
    end
    -- invalida cache compilado caso a tag seja redefinida
    Tags.compiled = {}
end

local function ParseToken(raw)
    -- Suporta [tag], [tag:arg] e [tag{arg}]
    local base, custom = raw:match("^([^{]+)(%b{})$")
    if base and custom then
        return base, custom:sub(2, -2)
    end
    return raw, nil
end

function Azaath:CompileTagString(fmt)
    if type(fmt) ~= "string" then return nil end
    local cached = Tags.compiled[fmt]
    if cached then return cached end

    local parts = {}
    local needsMouseover = false
    local pos = 1
    local len = #fmt

    while pos <= len do
        local s, e, token = fmt:find("%[([^%]]+)%]", pos)
        if not s then
            parts[#parts + 1] = { literal = fmt:sub(pos) }
            break
        end
        if s > pos then
            parts[#parts + 1] = { literal = fmt:sub(pos, s - 1) }
        end
        local tagName, arg = ParseToken(token)
        if tagName == "mouseover" then
            needsMouseover = true
        else
            local entry = Tags.methods[tagName]
            if entry then
                parts[#parts + 1] = { fn = entry.fn, arg = arg }
            elseif tagName:find(":", 1, true) then
                -- Tenta fallback "prefixo" passando o sufixo como arg
                local pfx, rest = tagName:match("^([^:]+):(.+)$")
                local pEntry = pfx and Tags.methods[pfx]
                if pEntry then
                    parts[#parts + 1] = { fn = pEntry.fn, arg = rest }
                else
                    parts[#parts + 1] = { literal = "[" .. token .. "]" }
                end
            else
                parts[#parts + 1] = { literal = "[" .. token .. "]" }
            end
        end
        pos = e + 1
    end

    local compiled = { parts = parts, mouseover = needsMouseover }
    Tags.compiled[fmt] = compiled
    return compiled
end

local outBuf = {}
local function Evaluate(fs, state)
    if not (fs and state and state.compiled) then return end
    local unit = state.unit
    if not unit or (UnitExists and not UnitExists(unit)) then return end
    if fs.IsVisible and not fs:IsVisible() then return end

    local comp = state.compiled
    if comp.mouseover then
        local owner = state.owner
        local hover = (owner and owner.IsMouseOver and owner:IsMouseOver())
                   or (UnitIsUnit and UnitExists("mouseover") and UnitIsUnit("mouseover", unit))
        if not hover then
            fs:SetText("")
            return
        end
    end

    local n = 0
    for _, part in ipairs(comp.parts) do
        if part.literal then
            n = n + 1
            outBuf[n] = part.literal
        else
            local ok, res = pcall(part.fn, unit, part.arg)
            if not ok or res == SECRET_SENTINEL or (Azaath.IsSecret and Azaath.IsSecret(res)) then
                return -- valor secreto ou indisponível: preserva último texto seguro
            end
            if res ~= nil and res ~= "" then
                n = n + 1
                outBuf[n] = tostring(res)
            end
        end
    end

    local text = tconcat(outBuf, "", 1, n)
    -- Remove espaços sobrando nas pontas
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    pcall(fs.SetText, fs, text)
end

function Tags.UpdateFontString(fs)
    local state = Tags.active[fs]
    if state then Evaluate(fs, state) end
end

function Tags.UpdateUnit(unit)
    if not unit then return end
    for fs, state in pairs(Tags.active) do
        if state.unit == unit or (UnitIsUnit and UnitExists(unit) and UnitExists(state.unit) and UnitIsUnit(unit, state.unit)) then
            Evaluate(fs, state)
        end
    end
end

function Tags.UpdateAll()
    for fs, state in pairs(Tags.active) do
        Evaluate(fs, state)
    end
end

local function FlushDirty()
    flushScheduled = false
    for unit in pairs(dirtyUnits) do
        dirtyUnits[unit] = nil
        if unit == "__ALL__" then
            Tags.UpdateAll()
        else
            Tags.UpdateUnit(unit)
        end
    end
end

local function ScheduleUnit(unit)
    dirtyUnits[unit or "__ALL__"] = true
    if flushScheduled then return end
    flushScheduled = true
    if C_Timer and C_Timer.After then
        C_Timer.After(COALESCE_DELAY, FlushDirty)
    else
        FlushDirty()
    end
end

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "UPDATE_MOUSEOVER_UNIT" or event == "PLAYER_TARGET_CHANGED"
        or event == "GROUP_ROSTER_UPDATE" or event == "PLAYER_ENTERING_WORLD" then
        ScheduleUnit("__ALL__")
    elseif type(arg1) == "string" then
        ScheduleUnit(arg1)
    else
        ScheduleUnit("__ALL__")
    end
end)

function Azaath:Tag(fs, formatStr, unit, ownerFrame)
    if not fs then return end
    if type(formatStr) ~= "string" or formatStr == "" then
        Azaath:Untag(fs)
        return
    end
    local comp = Azaath:CompileTagString(formatStr)
    local state = Tags.active[fs] or {}
    state.fmt = formatStr
    state.unit = unit or "player"
    state.owner = ownerFrame
    state.compiled = comp
    Tags.active[fs] = state

    if comp and comp.mouseover and ownerFrame and not ownerFrame._azTagMouseHooked then
        ownerFrame._azTagMouseHooked = true
        ownerFrame:HookScript("OnEnter", function() Tags.UpdateAll() end)
        ownerFrame:HookScript("OnLeave", function() Tags.UpdateAll() end)
    end
    if comp and comp.mouseover then
        EnsureEvent("UPDATE_MOUSEOVER_UNIT")
    end

    Evaluate(fs, state)
end

function Azaath:Untag(fs)
    if fs then Tags.active[fs] = nil end
end
