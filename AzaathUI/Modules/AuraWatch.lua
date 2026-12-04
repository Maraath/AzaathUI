--[[----------------------------------------------------------------------------
    AzaathUI - Modules/AuraWatch.lua
    Rastreador compacto por classe (D1): mostra buffs/defensivos importantes
    do jogador (com espiral de duração) e opcionalmente avisa quando um buff
    de manutenção está faltando.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("AuraWatch")

local _G = _G
local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local floor, max, format = math.floor, math.max, string.format
local GetTime, UnitClass = GetTime, UnitClass

local TICK = 0.1
local PREVIEW_ICONS = {
    "Interface\\Icons\\Ability_Warrior_BattleShout",
    "Interface\\Icons\\Spell_Holy_PowerWordShield",
    "Interface\\Icons\\Ability_Warrior_ShieldWall",
}

local holder
local buttons = {}
local watchList = {}
local bySpellID = {}
local bySpellName = {}
local knownBookNames = {}
local knownBookIcons = {}

local backdrop
local function GetBackdrop()
    if not backdrop then
        local b = Azaath.media.blank
        backdrop = { bgFile = b, edgeFile = b, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
    end
    return backdrop
end

local function SpellNameAndIcon(id)
    if _G.C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" and not Azaath.IsSecret(info) then
            local n = not Azaath.IsSecret(info.name) and info.name or nil
            local ic = not Azaath.IsSecret(info.iconID) and info.iconID or nil
            if n or ic then return n, ic end
        end
    end
    if _G.GetSpellInfo then
        local ok, name, _, icon = pcall(GetSpellInfo, id)
        if ok then
            local n = not Azaath.IsSecret(name) and name or nil
            local ic = not Azaath.IsSecret(icon) and icon or nil
            return n, ic
        end
    end
    return nil, nil
end

local function ScanPlayerSpellbook()
    knownBookNames = {}
    knownBookIcons = {}
    local API = Azaath.API
    if not (API and API.SpellTabCount and API.SpellTabInfo and API.SpellName) then return end
    local tabs = API.SpellTabCount() or 0
    for tab = 1, tabs do
        local _, offset, num = API.SpellTabInfo(tab)
        local first = (offset or 0) + 1
        local last = (offset or 0) + (num or 0)
        for i = first, last do
            local ok, sname = pcall(API.SpellName, i, "spell")
            if ok and type(sname) == "string" and not Azaath.IsSecret(sname) and sname ~= "" then
                knownBookNames[sname] = true
                if not knownBookIcons[sname] and API.SpellTexture then
                    local okT, tex = pcall(API.SpellTexture, i, "spell")
                    if okT and tex and not Azaath.IsSecret(tex) then
                        knownBookIcons[sname] = tex
                    end
                end
            end
        end
    end
end

local function SpellKnown(id)
    if not id then return false end
    local sb = _G.C_SpellBook
    if sb then
        local bank = _G.Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
        for _, fn in ipairs({ sb.IsSpellKnown, sb.IsSpellKnownOrInSpellBook, sb.IsSpellInSpellBook }) do
            if fn then
                local ok, res = pcall(fn, id, bank)
                if ok and res then return true end
                if bank ~= nil then
                    ok, res = pcall(fn, id)
                    if ok and res then return true end
                end
            end
        end
    end
    if _G.IsPlayerSpell then
        local ok, res = pcall(IsPlayerSpell, id)
        if ok and res then return true end
    end
    if _G.IsSpellKnown then
        local ok, res = pcall(IsSpellKnown, id)
        if ok and res then return true end
    end
    return false
end

local function IsEntryKnown(entry)
    for _, nm in ipairs(entry.allNames) do
        if knownBookNames[nm] then return true end
    end
    for _, id in ipairs(entry.allIDs) do
        if SpellKnown(id) then return true end
    end
    return false
end

local function BuildClassWatchList()
    watchList = {}
    bySpellID = {}
    bySpellName = {}
    ScanPlayerSpellbook()
    local classToken
    if UnitClass then _, classToken = UnitClass("player") end
    local src = classToken and Azaath.AuraWatchData and Azaath.AuraWatchData[classToken]
    if type(src) ~= "table" then return end

    for _, def in ipairs(src) do
        local name, tex = SpellNameAndIcon(def.id)
        local allIDs = { def.id }
        local allNames = {}
        local seenNames = {}
        if type(name) == "string" and name ~= "" then
            seenNames[name] = true
            allNames[#allNames + 1] = name
        end
        if type(def.includeIDs) == "table" then
            for _, altID in ipairs(def.includeIDs) do
                allIDs[#allIDs + 1] = altID
                local an, atex = SpellNameAndIcon(altID)
                if type(an) == "string" and an ~= "" then
                    if not name or name == "" then name = an end
                    if not seenNames[an] then
                        seenNames[an] = true
                        allNames[#allNames + 1] = an
                    end
                    if not tex and knownBookIcons[an] then tex = knownBookIcons[an] end
                end
                if not tex and atex then tex = atex end
            end
        end
        if not tex and name and knownBookIcons[name] then
            tex = knownBookIcons[name]
        end
        if tex or #allNames > 0 then
            local entry = {
                id = def.id,
                allIDs = allIDs,
                allNames = allNames,
                name = name,
                tex = tex or "Interface\\Icons\\INV_Misc_QuestionMark",
                selfBuff = def.selfBuff and true or false,
                missingGroup = def.missingGroup,
            }
            watchList[#watchList + 1] = entry
            for _, sid in ipairs(allIDs) do
                bySpellID[sid] = entry
            end
            for _, nm in ipairs(allNames) do
                bySpellName[nm] = entry
            end
        end
    end
end

local function GetButton(i)
    local b = buttons[i]
    if b then return b end
    local c = Azaath.colors
    b = CreateFrame("Button", "AzaathUIAuraWatchBtn" .. i, holder)
    b:SetSize(28, 28)
    Azaath.SetBackdrop(b, GetBackdrop())
    b:SetBackdropColor(c.dark[1], c.dark[2], c.dark[3], 0.85)
    b:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.6)

    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 1, -1)
    icon:SetPoint("BOTTOMRIGHT", -1, 1)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon = icon

    local cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:SetReverse(true)
    b.cd = cd

    local overlay = CreateFrame("Frame", nil, b)
    overlay:SetAllPoints(b)
    overlay:SetFrameLevel(cd:GetFrameLevel() + 2)

    local time = overlay:CreateFontString(nil, "OVERLAY")
    time:SetPoint("CENTER", b, "CENTER", 0, 0)
    if Azaath.RegisterText then
        Azaath:RegisterText(time, { size = 10, outline = "OUTLINE" })
    else
        time:SetFont(Azaath.media.font, 10, "OUTLINE")
    end
    b.time = time

    local count = overlay:CreateFontString(nil, "OVERLAY")
    count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 1)
    if Azaath.RegisterText then
        Azaath:RegisterText(count, { size = 9, outline = "OUTLINE" })
    else
        count:SetFont(Azaath.media.font, 9, "OUTLINE")
    end
    b.count = count

    b:SetScript("OnEnter", function(self)
        if not self.auraIndex then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        pcall(GameTooltip.SetUnitAura, GameTooltip, "player", self.auraIndex, "HELPFUL")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    buttons[i] = b
    return b
end

local function FormatRem(s)
    if s >= 60 then return format("%dm", floor(s / 60 + 0.5)) end
    if s >= 10 then return format("%d", s) end
    return format("%.1f", s)
end

local function Refresh()
    if not holder then return end
    local db = M.db or (Azaath.db and Azaath.db.aurawatch)
    if not (db and db.enabled) then
        holder:Hide()
        return
    end
    if #watchList == 0 then BuildClassWatchList() end
    holder:Show()

    local activeByEntry = {}
    local activeGroups = {}
    local idx = 1
    while idx <= 40 do
        local name, texture, count, _, duration, expiration, _, _, spellId = Azaath.API.UnitAura("player", idx, "HELPFUL")
        if not name then break end
        local entry = (spellId and bySpellID[spellId]) or (type(name) == "string" and bySpellName[name])
        if entry and not activeByEntry[entry] then
            if Azaath.AnySecret(duration, expiration) then duration, expiration = 0, 0 end
            activeByEntry[entry] = {
                index = idx,
                tex = texture or entry.tex,
                count = count,
                duration = duration or 0,
                expiration = expiration or 0,
            }
            if entry.missingGroup then activeGroups[entry.missingGroup] = true end
        end
        idx = idx + 1
    end

    local shown = 0
    local shownMissingGroups = {}
    local c = Azaath.colors
    local sz = db.size or 28
    local sp = db.spacing or 4

    for _, entry in ipairs(watchList) do
        local hit = activeByEntry[entry]
        if hit then
            shown = shown + 1
            local b = GetButton(shown)
            b:SetSize(sz, sz)
            b.auraIndex = hit.index
            b.icon:SetTexture(hit.tex)
            b.icon:SetDesaturated(false)
            b:SetAlpha(1)
            b:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 0.9)
            b.expiration = (hit.duration > 0) and hit.expiration or 0
            if hit.duration > 0 and hit.expiration > 0 then
                b.cd:SetCooldown(hit.expiration - hit.duration, hit.duration)
                b.cd:Show()
            else
                b.cd:Hide()
            end
            if Azaath.IsSecret(hit.count) then
                b.count:SetText(hit.count)
            elseif hit.count and hit.count > 1 then
                b.count:SetText(hit.count)
            else
                b.count:SetText("")
            end
            b.time:SetText("")
            b:Show()
        elseif db.showMissing and entry.selfBuff and IsEntryKnown(entry) then
            local grp = entry.missingGroup
            if not grp or (not activeGroups[grp] and not shownMissingGroups[grp]) then
                if grp then shownMissingGroups[grp] = true end
                shown = shown + 1
                local b = GetButton(shown)
                b:SetSize(sz, sz)
                b.auraIndex = nil
                b.icon:SetTexture(entry.tex)
                b.icon:SetDesaturated(true)
                b:SetAlpha(0.65)
                b:SetBackdropBorderColor(0.90, 0.30, 0.26, 0.90)
                b.expiration = 0
                b.cd:Hide()
                b.count:SetText("")
                b.time:SetText("")
                b:Show()
            end
        end
    end

    if shown == 0 and M.editing then
        for i = 1, 3 do
            shown = shown + 1
            local b = GetButton(shown)
            b:SetSize(sz, sz)
            b.auraIndex = nil
            b.icon:SetTexture(PREVIEW_ICONS[i])
            b.icon:SetDesaturated(false)
            b:SetAlpha(0.9)
            b:SetBackdropBorderColor(c.accent[1], c.accent[2], c.accent[3], 0.9)
            b.expiration = 0
            b.cd:Hide()
            b.count:SetText("")
            b.time:SetText("14s")
            b:Show()
        end
    end

    for i = shown + 1, #buttons do
        buttons[i]:Hide()
        buttons[i].expiration = 0
    end

    local totalW = max(1, shown) * sz + max(0, shown - 1) * sp
    holder:SetSize(totalW, sz)
    for i = 1, shown do
        local b = buttons[i]
        b:ClearAllPoints()
        b:SetPoint("LEFT", holder, "LEFT", (i - 1) * (sz + sp), 0)
    end
end

function M:ApplyLayout()
    local db = self.db or (Azaath.db and Azaath.db.aurawatch)
    if not db or not holder then return end
    holder:SetScale((db.scale and db.scale > 0) and db.scale or 1)
    holder:ClearAllPoints()
    holder:SetPoint("BOTTOM", Azaath.root, "BOTTOM", db.offsetX or 0, db.offsetY or 190)
    if Azaath.ClampToScreen then Azaath.ClampToScreen(holder) end
    Refresh()
end

function M:SetEditing(editing)
    self.editing = editing and true or false
    Refresh()
end

function M:OnInitialize()
    self.db = Azaath.db.aurawatch
end

function M:OnEnable()
    BuildClassWatchList()
    holder = CreateFrame("Frame", "AzaathUIAuraWatch", Azaath.root)
    holder:SetFrameStrata("MEDIUM")
    holder:SetSize(100, 28)

    local acc = 0
    holder:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < TICK then return end
        acc = 0
        local now = GetTime()
        for _, b in ipairs(buttons) do
            if b:IsShown() and b.expiration and b.expiration > 0 then
                local rem = b.expiration - now
                b.time:SetText(rem > 0 and FormatRem(rem) or "")
            end
        end
    end)

    holder:SetScript("OnEvent", function(_, ev, unit)
        if ev == "UNIT_AURA" and unit ~= "player" then return end
        if ev == "SPELLS_CHANGED" or ev == "LEARNED_SPELL_IN_TAB" or ev == "PLAYER_LOGIN" or ev == "PLAYER_ENTERING_WORLD" then
            BuildClassWatchList()
        end
        Refresh()
    end)
    Azaath.SafeRegister(holder, "UNIT_AURA")
    Azaath.SafeRegister(holder, "PLAYER_ENTERING_WORLD")
    Azaath.SafeRegister(holder, "SPELLS_CHANGED")
    Azaath.SafeRegister(holder, "LEARNED_SPELL_IN_TAB")

    self:ApplyLayout()
end

function M:Diag()
    BuildClassWatchList()
    Refresh()
    local db = self.db or (Azaath.db and Azaath.db.aurawatch) or {}
    local cls
    if UnitClass then _, cls = UnitClass("player") end
    local knownSelf, activeN, shownN = 0, 0, 0
    local names = {}
    for _, e in ipairs(watchList) do
        if e.selfBuff and IsEntryKnown(e) then
            knownSelf = knownSelf + 1
            names[#names + 1] = e.name or tostring(e.id)
        end
    end
    for _, b in ipairs(buttons) do
        if b:IsShown() then
            shownN = shownN + 1
            if b.auraIndex then activeN = activeN + 1 end
        end
    end
    local vis = holder and holder:IsVisible() and Azaath.L("sim", "yes") or Azaath.L("não", "no")
    local cx, cy
    if holder and holder.GetCenter then cx, cy = holder:GetCenter() end
    Azaath:Print(Azaath.L("AuraWatch diag: classe=%s | enabled=%s | showMissing=%s | watchList=%d | selfBuffsConhecidos=%d (%s) | ativos=%d | exibidos=%d | visível=%s | pos=(%s,%s)", "AuraWatch diag: class=%s | enabled=%s | showMissing=%s | watchList=%d | knownSelfBuffs=%d (%s) | active=%d | shown=%d | visible=%s | pos=(%s,%s)"),
        tostring(cls), tostring(db.enabled), tostring(db.showMissing), #watchList, knownSelf,
        #names > 0 and table.concat(names, ", ") or Azaath.L("nenhum", "none"),
        activeN, shownN, vis,
        cx and format("%.0f", cx) or "nil", cy and format("%.0f", cy) or "nil")
end
