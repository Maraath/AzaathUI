--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Tooltip.lua
    Tooltip nativo configurável (D3):
      * Cor da classe no nome da unidade / reação para NPCs
      * Guilda + cargo, Função (Tank/Healer/DPS), Montaria e NPC ID
      * Linha "Alvo: <Nome>" colorida pela classe/reação
      * Texto de vida sobre a barra de vida do GameTooltip
      * Modos de âncora: padrão, cursor ou âncora livre (/azaath edit)
      * Ocultar em combate (Shift mostra temporariamente)
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("Tooltip")

local _G = _G
local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local floor, format, tonumber = math.floor, string.format, tonumber
local UnitExists, UnitIsPlayer, UnitName, UnitClass = UnitExists, UnitIsPlayer, UnitName, UnitClass
local UnitHealth, UnitHealthMax, UnitGUID = UnitHealth, UnitHealthMax, UnitGUID
local GetGuildInfo, UnitGroupRolesAssigned = GetGuildInfo, UnitGroupRolesAssigned

local anchor
local hooked = false
local hpText

local ROLE_LABELS = {
    TANK    = { "|cff60a5faTanque|r", "|cff60a5faTank|r" },
    HEALER  = { "|cff4ade80Curandeiro|r", "|cff4ade80Healer|r" },
    DAMAGER = { "|cfff87171Dano|r", "|cfff87171Damage|r" },
}

local function UnitColor(unit)
    if UnitIsPlayer and UnitIsPlayer(unit) then
        local _, cls = UnitClass(unit)
        if cls and Azaath.ClassColor then
            return Azaath:ClassColor(cls)
        end
    end
    if UnitReaction then
        local react = UnitReaction(unit, "player")
        if react and not Azaath.IsSecret(react) and FACTION_BAR_COLORS and FACTION_BAR_COLORS[react] then
            local c = FACTION_BAR_COLORS[react]
            return c.r, c.g, c.b
        end
    end
    return 0.9, 0.9, 0.9
end

local function ExtractNPCID(unit)
    if not UnitGUID then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" or Azaath.IsSecret(guid) then return nil end
    local utype, _, _, _, _, id = strsplit("-", guid)
    if utype == "Creature" or utype == "Vehicle" then
        return tonumber(id)
    end
    return nil
end

local function FindMountName(unit)
    if not (Azaath.API and Azaath.API.UnitAura) then return nil end
    for i = 1, 40 do
        local name, _, _, _, _, _, _, _, spellId = Azaath.API.UnitAura(unit, i, "HELPFUL")
        if not name then break end
        if type(name) == "string" and spellId and C_MountJournal and C_MountJournal.GetMountFromSpell then
            local ok, mid = pcall(C_MountJournal.GetMountFromSpell, spellId)
            if ok and mid then return name end
        end
    end
    return nil
end

local function UpdateHealthText(tt, unit)
    if not hpText then return end
    local db = M.db
    if not (db and db.enabled and db.healthText and unit and UnitExists(unit)) then
        hpText:Hide()
        return
    end
    local cur = UnitHealth and UnitHealth(unit)
    local mx = UnitHealthMax and UnitHealthMax(unit)
    if Azaath.AnySecret(cur, mx) or not (cur and mx) or mx <= 0 then
        hpText:Hide()
        return
    end
    local pct = floor((cur / mx) * 100 + 0.5)
    hpText:SetText(format("%s / %s (%d%%)", Azaath.AbbreviateNumber and Azaath:AbbreviateNumber(cur) or tostring(cur),
        Azaath.AbbreviateNumber and Azaath:AbbreviateNumber(mx) or tostring(mx), pct))
    hpText:Show()
end

local function EnrichUnitTooltip(tt)
    if not tt or tt ~= _G.GameTooltip then return end
    if tt.IsForbidden and tt:IsForbidden() then return end
    local db = M.db
    if not (db and db.enabled) then return end

    if db.hideInCombat and InCombatLockdown and InCombatLockdown() and not (IsShiftKeyDown and IsShiftKeyDown()) then
        tt:Hide()
        return
    end

    if not tt.GetUnit then return end
    local _, unit = tt:GetUnit()
    if not unit or Azaath.IsSecret(unit) or not UnitExists(unit) then
        if hpText then hpText:Hide() end
        return
    end

    if db.classColorNames then
        local line1 = _G["GameTooltipTextLeft1"]
        if line1 then
            local r, g, b = UnitColor(unit)
            line1:SetTextColor(r, g, b)
        end
    end

    if db.guildRanks and UnitIsPlayer(unit) and GetGuildInfo then
        local gName, gRank = GetGuildInfo(unit)
        if gName and not Azaath.IsSecret(gName) and gName ~= "" then
            local line2 = _G["GameTooltipTextLeft2"]
            if line2 then
                local curTxt = line2:GetText()
                if curTxt and not Azaath.IsSecret(curTxt) and curTxt:find(gName, 1, true) and gRank and not Azaath.IsSecret(gRank) and gRank ~= "" then
                    line2:SetText(format("<%s> · %s", gName, gRank))
                    line2:SetTextColor(0.55, 0.85, 0.65)
                end
            end
        end
    end

    if db.role and UnitIsPlayer(unit) and UnitGroupRolesAssigned then
        local ok, role = pcall(UnitGroupRolesAssigned, unit)
        if ok and role and ROLE_LABELS[role] then
            local rl = ROLE_LABELS[role]
            tt:AddDoubleLine(Azaath.L("Função", "Role"), Azaath.L(rl[1], rl[2]), 0.65, 0.72, 0.80, 1, 1, 1)
        end
    end

    if db.mount and UnitIsPlayer(unit) then
        local mName = FindMountName(unit)
        if mName then
            tt:AddDoubleLine(Azaath.L("Montaria", "Mount"), mName, 0.65, 0.72, 0.80, 0.90, 0.82, 0.58)
        end
    end

    if db.targetInfo then
        local tUnit = unit .. "target"
        if UnitExists(tUnit) then
            local tName = UnitName(tUnit)
            if tName and not Azaath.IsSecret(tName) then
                local r, g, b = UnitColor(tUnit)
                if UnitIsUnit(tUnit, "player") then
                    tName = Azaath.L(">> VOCÊ <<", ">> YOU <<")
                    r, g, b = 1, 0.35, 0.30
                end
                tt:AddDoubleLine(Azaath.L("Alvo", "Target"), tName, 0.65, 0.72, 0.80, r, g, b)
            end
        end
    end

    if db.npcID and not UnitIsPlayer(unit) then
        local id = ExtractNPCID(unit)
        if id then
            tt:AddDoubleLine("NPC ID", tostring(id), 0.65, 0.72, 0.80, 0.82, 0.86, 0.92)
        end
    end

    UpdateHealthText(tt, unit)
    tt:Show()
end

local function ApplyAnchor(tt, parent)
    local db = M.db
    if not (db and db.enabled and tt == _G.GameTooltip) then return end
    if db.anchorMode == "cursor" then
        tt:SetOwner(parent or UIParent, "ANCHOR_CURSOR")
    elseif db.anchorMode == "mover" and anchor then
        tt:ClearAllPoints()
        tt:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
    end
end

function M:ApplyLayout()
    local db = self.db
    if not db then return end
    if _G.GameTooltip and not (InCombatLockdown and InCombatLockdown()) then
        _G.GameTooltip:SetScale((db.scale and db.scale > 0) and db.scale or 1)
    end
    if anchor then
        anchor:ClearAllPoints()
        anchor:SetPoint("BOTTOMRIGHT", Azaath.root, "BOTTOMRIGHT", db.offsetX or -24, db.offsetY or 90)
        if Azaath.ClampToScreen then Azaath.ClampToScreen(anchor) end
    end
end

function M:OnInitialize()
    self.db = Azaath.db.tooltip
end

function M:OnEnable()
    anchor = CreateFrame("Frame", "AzaathUITooltipAnchor", Azaath.root)
    anchor:SetSize(220, 44)
    anchor:SetFrameStrata("LOW")

    local sb = _G.GameTooltipStatusBar or (_G.GameTooltip and (_G.GameTooltip.StatusBar or _G.GameTooltip.healthBar))
    if sb then
        hpText = sb:CreateFontString(nil, "OVERLAY")
        hpText:SetPoint("CENTER", sb, "CENTER", 0, 1)
        if Azaath.RegisterText then
            Azaath:RegisterText(hpText, { size = 10, outline = "OUTLINE" })
        else
            hpText:SetFont(Azaath.media.font, 10, "OUTLINE")
        end
        hpText:Hide()
    end

    if not hooked then
        hooked = true
        if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
            TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, EnrichUnitTooltip)
        elseif _G.GameTooltip and _G.GameTooltip:HasScript("OnTooltipSetUnit") then
            _G.GameTooltip:HookScript("OnTooltipSetUnit", EnrichUnitTooltip)
        end
        if _G.GameTooltip then
            _G.GameTooltip:HookScript("OnHide", function()
                if hpText then hpText:Hide() end
            end)
        end
        if _G.GameTooltip_SetDefaultAnchor then
            hooksecurefunc("GameTooltip_SetDefaultAnchor", ApplyAnchor)
        end
    end

    self:ApplyLayout()
end
