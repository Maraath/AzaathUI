--[[----------------------------------------------------------------------------
    AzaathUI - Modules/DataTexts.lua
    Faixa de informações discreta e clicável (D5):
      * 6 espaços configuráveis (ouro, bolsas, durabilidade, ilvl, latência/FPS,
        hora, amigos, guilda, coordenadas, correio, XP, vazio)
      * Atualização por eventos + ticker leve de 1 s para relógio e FPS/MS
      * Estilo Azaath/hairline com suporte à cor de destaque (Accent)
------------------------------------------------------------------------------]]

local _, Azaath = ...
local M = Azaath:NewModule("DataTexts")

local _G = _G
local pairs, ipairs, pcall, type = pairs, ipairs, pcall, type
local floor, max, format = math.floor, math.max, string.format

local MAX_SLOTS = 6
local bar
local slotButtons = {}

local DATA_CATALOG = {
    none = { label = "Vazio", labelEN = "Empty", events = {} },
    gold = {
        label = "Ouro", labelEN = "Gold",
        events = { "PLAYER_MONEY", "PLAYER_ENTERING_WORLD" },
        update = function()
            local money = (GetMoney and GetMoney()) or 0
            local g = floor(money / 10000)
            local s = floor((money % 10000) / 100)
            if g >= 1000 then
                return format("%d|cffe6c25a g|r", g)
            end
            return format("%d|cffe6c25ag|r %02d|cffc0c7d0s|r", g, s)
        end,
        click = function()
            local inv = Azaath:GetModule("Inventory")
            if inv and inv.Toggle then inv:Toggle() elseif _G.ToggleAllBags then _G.ToggleAllBags() end
        end,
        tooltip = function(tt)
            local money = (GetMoney and GetMoney()) or 0
            local g = floor(money / 10000)
            local s = floor((money % 10000) / 100)
            local c = money % 100
            tt:AddLine(Azaath.L("Ouro do Personagem", "Character Gold"), 0.96, 0.78, 0.38)
            tt:AddLine(format(Azaath.L("%d Ouro · %d Prata · %d Cobre", "%d Gold · %d Silver · %d Copper"), g, s, c), 1, 1, 1)
            tt:AddLine(Azaath.L("Clique para abrir as bolsas.", "Click to open bags."), 0.65, 0.72, 0.80)
        end,
    },
    bags = {
        label = "Bolsas", labelEN = "Bags",
        events = { "BAG_UPDATE", "PLAYER_ENTERING_WORLD" },
        update = function()
            local free, total = 0, 0
            local GetNumSlots = Azaath.API and Azaath.API.GetContainerNumSlots or _G.GetContainerNumSlots
            local GetFree = Azaath.API and Azaath.API.GetContainerNumFreeSlots or _G.GetContainerNumFreeSlots
            for bag = 0, 4 do
                local n = GetNumSlots and GetNumSlots(bag) or 0
                if n > 0 then
                    total = total + n
                    free = free + (GetFree and (GetFree(bag) or 0) or 0)
                end
            end
            local col = (free <= 4) and "|cffff6b57" or "|cffd6e0ec"
            return format(Azaath.L("Bolsas: %s%d|r/%d", "Bags: %s%d|r/%d"), col, free, total)
        end,
        click = function()
            local inv = Azaath:GetModule("Inventory")
            if inv and inv.Toggle then inv:Toggle() elseif _G.ToggleAllBags then _G.ToggleAllBags() end
        end,
        tooltip = function(tt)
            tt:AddLine(Azaath.L("Espaço nas Bolsas", "Bag Space"), 0.96, 0.78, 0.38)
            tt:AddLine(Azaath.L("Clique para abrir ou fechar o inventário.", "Click to open or close inventory."), 0.65, 0.72, 0.80)
        end,
    },
    durability = {
        label = "Durabilidade", labelEN = "Durability",
        events = { "UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD" },
        update = function()
            local curSum, maxSum, lowest = 0, 0, 100
            for slot = 1, 18 do
                if GetInventoryItemDurability then
                    local cur, mx = GetInventoryItemDurability(slot)
                    if cur and mx and mx > 0 then
                        curSum = curSum + cur
                        maxSum = maxSum + mx
                        local p = (cur / mx) * 100
                        if p < lowest then lowest = p end
                    end
                end
            end
            local pct = (maxSum > 0) and floor((curSum / maxSum) * 100 + 0.5) or 100
            local hex = pct <= 25 and "|cffff5c5c" or (pct <= 60 and "|cfffbbf24" or "|cff86efac")
            return format("Dur: %s%d%%|r", hex, pct)
        end,
        click = function()
            if _G.ToggleCharacter then _G.ToggleCharacter("PaperDollFrame") end
        end,
        tooltip = function(tt)
            tt:AddLine(Azaath.L("Durabilidade do Equipamento", "Equipment Durability"), 0.96, 0.78, 0.38)
            tt:AddLine(Azaath.L("Mostra a média atual de todas as peças equipadas.", "Shows the current average across all equipped gear."), 0.85, 0.88, 0.92)
            tt:AddLine(Azaath.L("Clique para abrir a Ficha do Personagem.", "Click to open Character Sheet."), 0.65, 0.72, 0.80)
        end,
    },
    ilvl = {
        label = "Item Level", labelEN = "Item Level",
        events = { "PLAYER_EQUIPMENT_CHANGED", "PLAYER_AVG_ITEM_LEVEL_UPDATE", "PLAYER_ENTERING_WORLD" },
        update = function()
            if GetAverageItemLevel then
                local ok, overall, equipped = pcall(GetAverageItemLevel)
                if ok and equipped and not Azaath.IsSecret(equipped) then
                    return format("iLvl: |cffe3c78b%.0f|r", equipped or overall or 0)
                end
            end
            local total, count = 0, 0
            for slot = 1, 17 do
                if slot ~= 4 then
                    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
                    if link and Azaath.API and Azaath.API.GetItemInfo then
                        local _, _, _, lvl = Azaath.API.GetItemInfo(link)
                        if type(lvl) == "number" and lvl > 0 then
                            total = total + lvl
                            count = count + 1
                        end
                    end
                end
            end
            local avg = count > 0 and floor(total / count + 0.5) or 0
            return format("iLvl: |cffe3c78b%d|r", avg)
        end,
        click = function()
            if _G.ToggleCharacter then _G.ToggleCharacter("PaperDollFrame") end
        end,
    },
    latency = {
        label = "FPS / Latência", labelEN = "FPS / Latency",
        tick = true,
        update = function()
            local fps = floor((GetFramerate and GetFramerate() or 0) + 0.5)
            local _, _, home, world = GetNetStats()
            local ms = max(home or 0, world or 0)
            local col = ms >= 200 and "|cffff6b57" or (ms >= 100 and "|cfffbbf24" or "|cff86efac")
            return format("%d fps · %s%dms|r", fps, col, ms)
        end,
        tooltip = function(tt)
            local fps = floor((GetFramerate and GetFramerate() or 0) + 0.5)
            local _, _, home, world = GetNetStats()
            tt:AddLine(Azaath.L("Desempenho e Rede", "Performance & Network"), 0.96, 0.78, 0.38)
            tt:AddDoubleLine(Azaath.L("Quadros por segundo:", "Frames per second:"), format("%d FPS", fps), 0.85, 0.88, 0.92, 1, 1, 1)
            tt:AddDoubleLine(Azaath.L("Latência local:", "Home latency:"), format("%d ms", home or 0), 0.85, 0.88, 0.92, 1, 1, 1)
            tt:AddDoubleLine(Azaath.L("Latência mundo:", "World latency:"), format("%d ms", world or 0), 0.85, 0.88, 0.92, 1, 1, 1)
        end,
    },
    time = {
        label = "Relógio", labelEN = "Clock",
        tick = true,
        update = function()
            return date and date("%H:%M") or "--:--"
        end,
        click = function(_, btn)
            if btn == "RightButton" and _G.ToggleCalendar then
                pcall(_G.ToggleCalendar)
            elseif _G.TimeManager_Toggle then
                pcall(_G.TimeManager_Toggle)
            end
        end,
        tooltip = function(tt)
            local h, m = GetGameTime()
            tt:AddLine(Azaath.L("Relógio", "Clock"), 0.96, 0.78, 0.38)
            tt:AddDoubleLine(Azaath.L("Horário local:", "Local time:"), date and date("%H:%M") or "--:--", 0.85, 0.88, 0.92, 1, 1, 1)
            tt:AddDoubleLine(Azaath.L("Horário do servidor:", "Server time:"), format("%02d:%02d", h or 0, m or 0), 0.85, 0.88, 0.92, 1, 1, 1)
            tt:AddLine(Azaath.L("Clique: cronômetro · Direito: calendário", "Click: stopwatch · Right: calendar"), 0.65, 0.72, 0.80)
        end,
    },
    friends = {
        label = "Amigos", labelEN = "Friends",
        events = { "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "PLAYER_ENTERING_WORLD" },
        update = function()
            local on = 0
            if C_FriendList and C_FriendList.GetNumOnlineFriends then
                on = C_FriendList.GetNumOnlineFriends() or 0
            elseif GetNumFriends then
                local _, online = GetNumFriends()
                on = online or 0
            end
            if BNGetNumFriends then
                local _, bnOnline = BNGetNumFriends()
                on = on + (bnOnline or 0)
            end
            return format(Azaath.L("Amigos: |cff6ee7b7%d|r", "Friends: |cff6ee7b7%d|r"), on)
        end,
        click = function()
            if _G.ToggleFriendsFrame then _G.ToggleFriendsFrame(1) end
        end,
    },
    guild = {
        label = "Guilda", labelEN = "Guild",
        events = { "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE", "PLAYER_ENTERING_WORLD" },
        update = function()
            if not (IsInGuild and IsInGuild()) then return Azaath.L("Sem guilda", "No guild") end
            local _, online = GetNumGuildMembers()
            return format(Azaath.L("Guilda: |cff6ee7b7%d|r", "Guild: |cff6ee7b7%d|r"), online or 0)
        end,
        click = function()
            if _G.ToggleGuildFrame then _G.ToggleGuildFrame() elseif _G.ToggleFriendsFrame then _G.ToggleFriendsFrame(3) end
        end,
    },
    coords = {
        label = "Coordenadas", labelEN = "Coordinates",
        tick = true,
        update = function()
            if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return "--, --" end
            local mapID = C_Map.GetBestMapForUnit("player")
            if not mapID then return "--, --" end
            local pos = C_Map.GetPlayerMapPosition(mapID, "player")
            if not pos then return "--, --" end
            return format("%.1f, %.1f", pos.x * 100, pos.y * 100)
        end,
        click = function()
            if _G.ToggleWorldMap then _G.ToggleWorldMap() end
        end,
    },
    mail = {
        label = "Correio", labelEN = "Mail",
        events = { "UPDATE_PENDING_MAIL", "MAIL_CLOSED", "PLAYER_ENTERING_WORLD" },
        update = function()
            local has = HasNewMail and HasNewMail()
            return has and Azaath.L("|cfffbbf24Novo Correio!|r", "|cfffbbf24New Mail!|r") or Azaath.L("|cff788492Sem correio|r", "|cff788492No mail|r")
        end,
    },
    xp = {
        label = "Experiência", labelEN = "Experience",
        events = { "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" },
        update = function()
            local lvl = UnitLevel and UnitLevel("player") or 1
            local cur, mx = UnitXP("player") or 0, UnitXPMax("player") or 1
            if mx <= 0 then mx = 1 end
            local pct = floor((cur / mx) * 100 + 0.5)
            return format(Azaath.L("Nv %d (%d%%)", "Lv %d (%d%%)"), lvl, pct)
        end,
    },
}

local DATA_ORDER = {
    "gold", "bags", "durability", "ilvl", "latency", "time",
    "friends", "guild", "coords", "mail", "xp", "none",
}

function Azaath.GetDataTextOptions()
    local map = {}
    for _, k in ipairs(DATA_ORDER) do
        local e = DATA_CATALOG[k]
        map[k] = Azaath.L(e.label, e.labelEN or e.label)
    end
    return map, DATA_ORDER
end

local function RefreshSlot(i)
    local btn = slotButtons[i]
    if not btn or not M.db then return end
    local key = (M.db.slots and M.db.slots[i]) or "none"
    local def = DATA_CATALOG[key] or DATA_CATALOG.none
    btn.dataKey = key
    btn.def = def
    if key == "none" or not def.update then
        btn.text:SetText("")
    else
        local ok, txt = pcall(def.update)
        btn.text:SetText(ok and txt or "-")
    end
end

local function RefreshAll()
    for i = 1, MAX_SLOTS do
        RefreshSlot(i)
    end
end

local function BuildBar()
    if bar then return end
    local c = Azaath.colors

    bar = CreateFrame("Frame", "AzaathUIDataTextBar", Azaath.root)
    bar:SetFrameStrata("LOW")
    bar:SetSize(460, 22)

    for i = 1, MAX_SLOTS do
        local b = CreateFrame("Button", nil, bar)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        local txt = b:CreateFontString(nil, "OVERLAY")
        txt:SetPoint("CENTER", b, "CENTER", 0, 0)
        txt:SetJustifyH("CENTER")
        txt:SetWordWrap(false)
        if Azaath.RegisterText then
            Azaath:RegisterText(txt, { size = 11, outline = "OUTLINE" })
        else
            txt:SetFont(Azaath.media.font, 11, "OUTLINE")
        end
        txt:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
        b.text = txt

        b:SetScript("OnEnter", function(self)
            local ac = Azaath.colors.accent
            self.text:SetTextColor(ac[1], ac[2], ac[3])
            if self.def and self.def.tooltip then
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:ClearLines()
                pcall(self.def.tooltip, GameTooltip)
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave", function(self)
            local cr = Azaath.colors.cream
            self.text:SetTextColor(cr[1], cr[2], cr[3])
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", function(self, mouseBtn)
            if self.def and self.def.click then
                pcall(self.def.click, self, mouseBtn)
            end
        end)
        slotButtons[i] = b
    end

    local registered = {}
    for _, def in pairs(DATA_CATALOG) do
        if def.events then
            for _, ev in ipairs(def.events) do
                if not registered[ev] then
                    registered[ev] = true
                    Azaath.SafeRegister(bar, ev)
                end
            end
        end
    end

    bar:SetScript("OnEvent", function(_, ev)
        for i = 1, MAX_SLOTS do
            local btn = slotButtons[i]
            local def = btn and btn.def
            if def and def.events then
                for _, dEv in ipairs(def.events) do
                    if dEv == ev then
                        RefreshSlot(i)
                        break
                    end
                end
            end
        end
    end)

    local acc = 0
    bar:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + (elapsed or 0)
        if acc < 1.0 then return end
        acc = 0
        for i = 1, MAX_SLOTS do
            local btn = slotButtons[i]
            if btn and btn.def and btn.def.tick then
                RefreshSlot(i)
            end
        end
    end)
end

function M:ApplyLayout()
    local db = self.db
    if not (db and bar) then return end
    if not db.enabled then
        bar:Hide()
        return
    end
    bar:Show()
    local w = db.width or 460
    local h = db.height or 22
    bar:SetSize(w, h)
    bar:SetScale((db.scale and db.scale > 0) and db.scale or 1)
    bar:ClearAllPoints()
    bar:SetPoint("TOPLEFT", Azaath.root, "TOPLEFT", db.offsetX or 18, db.offsetY or -14)
    if Azaath.ClampToScreen then Azaath.ClampToScreen(bar) end

    if db.backdrop ~= false then
        if Azaath.SkinPanel then
            Azaath.SkinPanel(bar, Azaath.colors.dark, 0.82, Azaath.colors.gold, 0.35, true)
        end
    else
        if bar.SetBackdrop then bar:SetBackdrop(nil) end
        if bar._azHairline then bar._azHairline:Hide() end
    end

    local slots = db.slots or {}
    local activeIdx = {}
    for i = 1, MAX_SLOTS do
        if (slots[i] or "none") ~= "none" then
            activeIdx[#activeIdx + 1] = i
        else
            slotButtons[i]:Hide()
        end
    end
    local n = max(1, #activeIdx)
    local sw = w / n
    for idx, i in ipairs(activeIdx) do
        local b = slotButtons[i]
        b:ClearAllPoints()
        b:SetSize(sw, h)
        b:SetPoint("LEFT", bar, "LEFT", (idx - 1) * sw, 0)
        b:Show()
    end

    RefreshAll()
end

Azaath:RegisterAccent(function()
    if bar and bar:IsShown() then RefreshAll() end
end)

if Azaath.RegisterRelocalize then
    Azaath:RegisterRelocalize(function()
        if bar and bar:IsShown() then RefreshAll() end
    end)
end

function M:OnInitialize()
    self.db = Azaath.db.datatexts
end

function M:OnEnable()
    BuildBar()
    self:ApplyLayout()
end
