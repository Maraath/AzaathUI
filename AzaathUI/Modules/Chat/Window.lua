--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Chat/Window.lua
    Interface principal do Chat Azaath:
      * Painel escuro obsidian/slate com fade suave ao passar o mouse / digitar
        (fundo 100% invisível em repouso, texto sempre nítido).
      * Barra superior limpa apenas com as abas (Geral, Combate, Sussurros,
        abas criadas pelo usuário e botão +), engrenagem e botão de minimizar
        no canto superior direito. Sem barra lateral poluída.
      * Barra de digitação com pílula de canal (clique esquerdo abre o menu
        Blizzard completo da foto; roda do mouse alterna canais) e contador.
      * Travamento seguro de ChatFrame1/ChatFrame2 e ocultação de botões extras.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local C = Azaath.ChatUI
local M = C.M

local _G = _G
local type, ipairs, pairs, pcall, tostring, tonumber = type, ipairs, pairs, pcall, tostring, tonumber
local math = math
local max, min = math.max, math.min
local InCombatLockdown = InCombatLockdown
local hooksecurefunc = hooksecurefunc
local GetCursorPosition = GetCursorPosition

local ICONS = C.ICONS
local skinnedEditBoxes = C.skinnedEditBoxes
local LockChatFramePoints
local LockEditBoxPoints
local IsChatActive

--------------------------------------------------------------------------------
-- Helpers Visuais e Remoção de Texturas Nativas
--------------------------------------------------------------------------------
local function StripTextures(frame)
    if not frame or not frame.GetRegions then return end
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:IsObjectType("Texture") then
            region:SetTexture(nil)
            region:SetAlpha(0)
        end
    end
    if frame.NineSlice then
        frame.NineSlice:SetAlpha(0)
        frame.NineSlice:Hide()
    end
end

local CLUTTER_BUTTONS = {
    "ChatFrameMenuButton",
    "ChatFrameChannelButton",
    "FriendsMicroButton",
    "QuickJoinToastButton",
    "ChatAlertFrame",
}

local TEXTURE_NAMES = {
    "Background", "TopLeftTexture", "BottomLeftTexture", "TopRightTexture", "BottomRightTexture",
    "LeftTexture", "RightTexture", "BottomTexture", "TopTexture",
}

local function HideClutterElement(btn)
    if type(btn) == "string" then btn = _G[btn] end
    if not btn or (btn.IsForbidden and btn:IsForbidden()) then return end
    if btn.SetParent and Azaath.hider then btn:SetParent(Azaath.hider) end
    if btn.UnregisterAllEvents then btn:UnregisterAllEvents() end
    if btn.Hide then btn:Hide() end
    if btn.SetAlpha then btn:SetAlpha(0) end
    if btn.EnableMouse then btn:EnableMouse(false) end
end

local function NeutralizeTab(tab)
    if not tab then return end
    if tab.UnregisterAllEvents then tab:UnregisterAllEvents() end
    tab:SetAlpha(0)
    tab:EnableMouse(false)
    if Azaath.hider and tab.SetParent then tab:SetParent(Azaath.hider) end
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -9999, -9999)

    if not tab.azNeutralized then
        tab.azNeutralized = true
        hooksecurefunc(tab, "Show", function(self)
            if M.db and M.db.enabled and not self.azAllow then
                self:Hide()
                self:SetAlpha(0)
                self:ClearAllPoints()
                self:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -9999, -9999)
            end
        end)
        hooksecurefunc(tab, "SetAlpha", function(self, a)
            if M.db and M.db.enabled and a > 0 and not self.azAllow then
                self.azAllow = true
                self:SetAlpha(0)
                self.azAllow = false
            end
        end)
    end
    tab:Hide()
end

local function NeutralizeBlizzardChat()
    local activeTab = C.GetActiveTab and C.GetActiveTab()
    local showCF1 = not M.isCollapsed and activeTab and not activeTab.isCombatLog and not activeTab.isWhisperTab
    local showCF2 = not M.isCollapsed and activeTab and activeTab.isCombatLog
    local textAlpha = (IsChatActive and IsChatActive()) and 1.0 or (M.db.idleTextAlpha or 0.65)

    for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
        local tab = _G["ChatFrame" .. i .. "Tab"]
        if tab then NeutralizeTab(tab) end

        local cf = _G["ChatFrame" .. i]
        if cf then
            StripTextures(cf)
            if cf.Background then cf.Background:Hide() end
            for _, tName in ipairs(TEXTURE_NAMES) do
                local tex = _G["ChatFrame" .. i .. tName]
                if tex then tex:SetTexture(nil); tex:SetAlpha(0); tex:Hide() end
            end

            if i == 1 then
                if showCF1 then
                    cf:Show()
                    cf:SetAlpha(textAlpha)
                    if LockChatFramePoints then LockChatFramePoints(cf) end
                else
                    cf:SetAlpha(0)
                    cf:Hide()
                end
            elseif i == 2 then
                if showCF2 then
                    cf:Show()
                    cf:SetAlpha(textAlpha)
                    if LockChatFramePoints then LockChatFramePoints(cf) end
                else
                    cf:SetAlpha(0)
                    cf:Hide()
                end
            else
                cf:SetAlpha(0)
                cf:Hide()
            end
        end
    end

    local dock = _G.GENERAL_CHAT_DOCK
    if dock then
        dock:SetAlpha(0)
        dock:EnableMouse(false)
        if Azaath.hider and dock.SetParent then dock:SetParent(Azaath.hider) end
        dock:ClearAllPoints()
        dock:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -9999, -9999)
        if not dock.azNeutralized then
            dock.azNeutralized = true
            hooksecurefunc(dock, "Show", function(self)
                if M.db and M.db.enabled and not self.azAllow then
                    self:Hide()
                    self:SetAlpha(0)
                end
            end)
        end
        dock:Hide()
    end

    local clQuick = _G.CombatLogQuickButtonFrame_Custom
    if clQuick then
        clQuick:Hide()
        clQuick:SetAlpha(0)
        clQuick:EnableMouse(false)
        if Azaath.hider and clQuick.SetParent then clQuick:SetParent(Azaath.hider) end
    end
end

local function HideChatClutter()
    if not M.db.hideButtons then return end
    for _, name in ipairs(CLUTTER_BUTTONS) do
        HideClutterElement(name)
    end
    for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
        local btnFrame = _G["ChatFrame" .. i .. "ButtonFrame"] or (_G["ChatFrame" .. i] and _G["ChatFrame" .. i].buttonFrame)
        if btnFrame then HideClutterElement(btnFrame) end
        for _, suf in ipairs({ "UpButton", "DownButton", "BottomButton" }) do
            HideClutterElement("ChatFrame" .. i .. suf)
        end
    end
    NeutralizeBlizzardChat()
end

--------------------------------------------------------------------------------
-- Detecção de Cursor & Estado Ativo (para Transparência ao Passar o Mouse)
--------------------------------------------------------------------------------
local function IsCursorOverFrame(frame, pad)
    if not frame or not frame:IsVisible() then return false end
    local x, y = GetCursorPosition()
    local s = frame:GetEffectiveScale() or 1
    x, y = x / s, y / s
    local l, r, b, t = frame:GetLeft(), frame:GetRight(), frame:GetBottom(), frame:GetTop()
    if not (l and r and b and t) then return false end
    pad = pad or 0
    return (x >= l - pad) and (x <= r + pad) and (y >= b - pad) and (y <= t + pad)
end

IsChatActive = function()
    local container = M.container
    if not container or not container:IsShown() then return false end

    if IsCursorOverFrame(container, 4) then return true end
    for box in pairs(skinnedEditBoxes) do
        if box:IsShown() and box:HasFocus() then return true end
    end
    if C.HasWhisperInputFocus and C.HasWhisperInputFocus() then return true end
    if C.tabEditorFrame and C.tabEditorFrame:IsShown() then return true end
    if _G.Menu and _G.Menu.GetManager then
        local mgr = _G.Menu.GetManager()
        if mgr and mgr.GetOpenMenu and mgr:GetOpenMenu() then return true end
    end
    return false
end

--------------------------------------------------------------------------------
-- Pílula de Canal de Envio (InputBar)
--------------------------------------------------------------------------------
local function GetAvailableSendChannels()
    local channels = {}
    local lastTell = (_G.ChatEdit_GetLastTellTarget and _G.ChatEdit_GetLastTellTarget())
        or (_G.ChatEdit_LastTell and _G.ChatEdit_LastTell[1])
    if lastTell and lastTell ~= "" then
        channels[#channels + 1] = {
            chatType = "WHISPER", target = lastTell,
            label = Azaath.L("Sussurro: ", "Whisper: ") .. lastTell, icon = ICONS.WHISPER, color = { 1.0, 0.5, 0.8 },
        }
    end
    channels[#channels + 1] = {
        chatType = "SAY", label = Azaath.L("Dizer", "Say"), icon = ICONS.AREA, color = { 1.0, 1.0, 1.0 },
    }
    if (_G.IsInGroup and _G.IsInGroup()) or (_G.GetNumSubgroupMembers and _G.GetNumSubgroupMembers() > 0) then
        channels[#channels + 1] = {
            chatType = "PARTY", label = Azaath.L("Grupo", "Party"), icon = ICONS.GROUP, color = { 0.4, 0.75, 1.0 },
        }
    end
    if _G.IsInRaid and _G.IsInRaid() then
        channels[#channels + 1] = {
            chatType = "RAID", label = Azaath.L("Raide", "Raid"), icon = ICONS.RAID, color = { 1.0, 0.5, 0.1 },
        }
    end
    if _G.IsInGuild and _G.IsInGuild() then
        channels[#channels + 1] = {
            chatType = "GUILD", label = Azaath.L("Guilda", "Guild"), icon = ICONS.GUILD, color = { 0.3, 0.9, 0.3 },
        }
    end
    if _G.GetChannelName then
        for _, num in ipairs({ 1, 2, 4 }) do
            local id, cname = _G.GetChannelName(num)
            if id and id > 0 then
                local ic = (num == 2 and ICONS.TRADE) or (num == 4 and ICONS.LFG) or ICONS.GLOBAL
                local col = (num == 2 and { 0.85, 0.75, 0.55 }) or (num == 4 and { 0.5, 0.85, 0.9 }) or { 0.8, 0.8, 0.8 }
                channels[#channels + 1] = {
                    chatType = "CHANNEL", target = id,
                    label = (cname and cname ~= "") and cname or (Azaath.L("Canal /", "Channel /") .. num),
                    icon = ic, color = col,
                }
            end
        end
    end
    return channels
end

local function UpdateInputPillFromEditBox(editBox)
    local container = M.container
    if not container or not container.chanPill then return end
    local pill = container.chanPill

    if not editBox then
        editBox = _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)
    end
    if not editBox then return end

    local chatType = editBox:GetAttribute("chatType")
    local tellTarget = editBox:GetAttribute("tellTarget")
    local chanTarget = editBox:GetAttribute("channelTarget")

    local icon, label, color = ICONS.AREA, Azaath.L("Dizer", "Say"), { 0.95, 0.96, 0.98 }

    if chatType == "WHISPER" then
        icon = ICONS.WHISPER; color = { 1.0, 0.5, 0.8 }
        label = (tellTarget and tellTarget ~= "") and (Azaath.L("Sussurro: ", "Whisper: ") .. tellTarget) or Azaath.L("Sussurro", "Whisper")
    elseif chatType == "BN_WHISPER" then
        icon = ICONS.WHISPER; color = { 0.4, 0.78, 1.0 }
        local bn = tellTarget
        if tonumber(tellTarget) and _G.BNet_GetAccountInfoByID then
            local info = _G.BNet_GetAccountInfoByID(tonumber(tellTarget))
            if info and info.accountName then bn = info.accountName end
        end
        label = (bn and bn ~= "") and ("BNet: " .. bn) or "BNet"
    elseif chatType == "PARTY" then
        icon = ICONS.GROUP; color = { 0.4, 0.75, 1.0 }; label = Azaath.L("Grupo", "Party")
    elseif chatType == "INSTANCE_CHAT" then
        icon = ICONS.GROUP; color = { 1.0, 0.55, 0.25 }; label = Azaath.L("Instância", "Instance")
    elseif chatType == "RAID" then
        icon = ICONS.RAID; color = { 1.0, 0.5, 0.1 }; label = Azaath.L("Raide", "Raid")
    elseif chatType == "RAID_WARNING" then
        icon = ICONS.RAID; color = { 1.0, 0.3, 0.1 }; label = Azaath.L("Aviso de Raide", "Raid Warning")
    elseif chatType == "GUILD" then
        icon = ICONS.GUILD; color = { 0.3, 0.9, 0.3 }; label = Azaath.L("Guilda", "Guild")
    elseif chatType == "OFFICER" then
        icon = ICONS.GUILD; color = { 0.2, 0.75, 0.2 }; label = Azaath.L("Oficiais", "Officer")
    elseif chatType == "YELL" then
        icon = ICONS.AREA; color = { 1.0, 0.3, 0.3 }; label = Azaath.L("Gritar", "Yell")
    elseif chatType == "EMOTE" then
        icon = ICONS.AREA; color = { 1.0, 0.5, 0.2 }; label = Azaath.L("Expressão", "Emote")
    elseif chatType == "CHANNEL" then
        icon = ICONS.GLOBAL; color = { 0.82, 0.84, 0.88 }
        local cNum = tonumber(chanTarget)
        if cNum and _G.GetChannelName then
            local _, cName = _G.GetChannelName(cNum)
            label = (cName and cName ~= "") and string.format("%s (/%d)", cName, cNum) or (Azaath.L("Canal /", "Channel /") .. cNum)
            if cNum == 2 then icon = ICONS.TRADE; color = { 0.85, 0.75, 0.55 }
            elseif cNum == 4 then icon = ICONS.LFG; color = { 0.5, 0.85, 0.9 } end
        else
            label = Azaath.L("Canal", "Channel")
        end
    end

    pill.icon:SetTexture(icon)
    pill.icon:SetVertexColor(color[1], color[2], color[3], 1.0)
    pill.text:SetText(label)
    pill.text:SetTextColor(color[1], color[2], color[3], 1.0)
    local textW = pill.text:GetStringWidth() or 40
    pill:SetWidth(max(74, min(180, textW + 28)))
end
C.UpdateInputPillFromEditBox = UpdateInputPillFromEditBox

function M:CycleInputChannel(step)
    local box = _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)
    if not box then return end
    local avail = GetAvailableSendChannels()
    if #avail == 0 then return end

    local curType = box:GetAttribute("chatType")
    local curChan = box:GetAttribute("channelTarget")
    local curTell = box:GetAttribute("tellTarget")

    local curIdx = 1
    for i, c in ipairs(avail) do
        if c.chatType == curType then
            if c.chatType == "CHANNEL" and tonumber(c.target) == tonumber(curChan) then curIdx = i; break
            elseif (c.chatType == "WHISPER" or c.chatType == "BN_WHISPER") and c.target == curTell then curIdx = i; break
            elseif c.chatType ~= "CHANNEL" and c.chatType ~= "WHISPER" then curIdx = i; break end
        end
    end

    local nextIdx = ((curIdx - 1 + (step or 1)) % #avail) + 1
    local nxt = avail[nextIdx]
    pcall(box.SetAttribute, box, "chatType", nxt.chatType)
    pcall(box.SetAttribute, box, "channelTarget", (nxt.chatType == "CHANNEL") and nxt.target or nil)
    pcall(box.SetAttribute, box, "tellTarget", (nxt.chatType == "WHISPER") and nxt.target or nil)
    UpdateInputPillFromEditBox(box)
    if not box:IsShown() then box:Show() end
    box:SetFocus()
end

--------------------------------------------------------------------------------
-- Barra de Abas Horizontal (Geral, Combate, Sussurros + Personalizadas + "+")
--------------------------------------------------------------------------------
local tabButtonsPool = {}

function C.UpdateWhisperBadge()
    local container = M.container
    if not container or not container.tabButtons then return end
    local wBtn = container.tabButtons["whispers"]
    if not wBtn or not wBtn.badge then return end
    local count = (C.GetTotalUnreadWhispers and C.GetTotalUnreadWhispers()) or 0
    if count > 0 then
        wBtn.badgeTxt:SetText(count > 9 and "9+" or tostring(count))
        wBtn.badge:Show()
    else
        wBtn.badge:Hide()
    end
end

local function CreateOrGetTabButton(idx)
    if tabButtonsPool[idx] then return tabButtonsPool[idx] end
    local c, media = Azaath.colors, Azaath.media
    local btn = CreateFrame("Button", nil, M.container.tabStrip)
    btn:SetHeight(24)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(media.blank)
    bg:SetVertexColor(0.08, 0.11, 0.15, 0.0)
    btn.bg = bg

    local line = btn:CreateTexture(nil, "OVERLAY")
    line:SetHeight(2)
    line:SetPoint("BOTTOMLEFT", 4, 0)
    line:SetPoint("BOTTOMRIGHT", -4, 0)
    line:SetTexture(media.blank)
    line:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 1)
    line:Hide()
    btn.activeLine = line

    local lbl = btn:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(media.fontBold, 11, "")
    lbl:SetPoint("CENTER", 0, 1)
    lbl:SetTextColor(0.68, 0.74, 0.82)
    btn.label = lbl

    local dot = btn:CreateTexture(nil, "OVERLAY", nil, 6)
    dot:SetSize(5, 5)
    dot:SetPoint("TOPRIGHT", -3, -3)
    dot:SetTexture(media.blank)
    dot:SetVertexColor(0.15, 0.80, 1.0, 1)
    dot:Hide()
    btn.unreadDot = dot

    local badge = CreateFrame("Frame", nil, btn)
    badge:SetSize(15, 13)
    badge:SetPoint("RIGHT", -3, 0)
    Azaath.SetBackdrop(badge, { bgFile = media.blank })
    badge:SetBackdropColor(0.78, 0.20, 0.48, 0.95)
    local bTxt = badge:CreateFontString(nil, "OVERLAY")
    bTxt:SetFont(media.fontBold, 9, "")
    bTxt:SetPoint("CENTER")
    bTxt:SetTextColor(1, 1, 1)
    badge:Hide()
    btn.badge = badge
    btn.badgeTxt = bTxt

    btn:SetScript("OnEnter", function(self)
        if M.activeTabId ~= self.tabId then
            self.bg:SetVertexColor(0.14, 0.18, 0.24, 0.45)
            self.label:SetTextColor(0.95, 0.96, 0.98)
        end
    end)
    btn:SetScript("OnLeave", function(self)
        if M.activeTabId ~= self.tabId then
            self.bg:SetVertexColor(0.08, 0.11, 0.15, 0.0)
            self.label:SetTextColor(0.68, 0.74, 0.82)
        end
    end)
    btn:SetScript("OnClick", function(self, mouseBtn)
        if mouseBtn == "RightButton" then
            if C.OpenChatSettingsMenu then
                C.OpenChatSettingsMenu(self, self.tabId)
            end
        else
            M:SelectTab(self.tabId)
        end
    end)

    tabButtonsPool[idx] = btn
    return btn
end

function C.RebuildTabBar()
    local container = M.container
    if not container or not container.tabStrip then return end
    local c = Azaath.colors
    local tabs = C.GetTabs()
    container.tabButtons = {}

    local x = 2
    for idx, tab in ipairs(tabs) do
        local btn = CreateOrGetTabButton(idx)
        btn.tabId = tab.id
        btn.label:SetText(tab.name)

        local textW = btn.label:GetStringWidth() or 40
        local extraRight = tab.isWhisperTab and 16 or 0
        local btnW = max(50, min(118, textW + 18 + extraRight))
        btn:SetWidth(btnW)
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", container.tabStrip, "LEFT", x, 0)

        if tab.isWhisperTab then
            btn.label:ClearAllPoints()
            btn.label:SetPoint("LEFT", 8, 1)
        else
            btn.label:ClearAllPoints()
            btn.label:SetPoint("CENTER", 0, 1)
        end

        local isAct = (M.activeTabId == tab.id)
        btn.activeLine:SetShown(isAct)
        if Azaath.IsElegancy and Azaath.IsElegancy() then
            btn.bg:SetVertexColor(0.14, 0.14, 0.17, isAct and 0.85 or 0.0)
            local ar, ag, ab = (Azaath.GetAccentColor and Azaath:GetAccentColor()) or c.gold[1], c.gold[2], c.gold[3]
            if btn.activeLine.SetVertexColor then btn.activeLine:SetVertexColor(ar, ag, ab, 1) end
            if isAct then
                btn.label:SetTextColor(1, 1, 1)
                btn.unreadDot:Hide()
            else
                btn.label:SetTextColor(0.65, 0.65, 0.70)
            end
        else
            btn.bg:SetVertexColor(0.10, 0.14, 0.20, isAct and 0.65 or 0.0)
            if isAct then
                btn.label:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
                btn.unreadDot:Hide()
            else
                btn.label:SetTextColor(0.68, 0.74, 0.82)
            end
        end

        btn:Show()
        container.tabButtons[tab.id] = btn
        x = x + btnW + 3
    end

    for i = #tabs + 1, #tabButtonsPool do
        tabButtonsPool[i]:Hide()
    end

    if container.addTabBtn then
        container.addTabBtn:ClearAllPoints()
        container.addTabBtn:SetPoint("LEFT", container.tabStrip, "LEFT", x + 2, 0)
    end

    C.UpdateWhisperBadge()
end

--------------------------------------------------------------------------------
-- Construção do Container Principal
--------------------------------------------------------------------------------
local function CreateAzaathChatUI()
    if M.container then return M.container end
    local c, media = Azaath.colors, Azaath.media
    if not _G.ChatFrame1 then return end

    local container = CreateFrame("Frame", "AzaathChatContainer", UIParent)
    container:SetSize(M.db.width or 420, M.db.height or 290)
    container:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", M.db.offsetX or 28, M.db.offsetY or 48)
    container:SetScale(M.db.scale or 1)
    container:SetFrameStrata("LOW")
    container:SetFrameLevel(10)
    container:SetClampedToScreen(true)
    container:EnableMouse(false)
    M.container = container

    -- Chrome visual (fundo obsidian, fade 0 em repouso, visível ao passar o mouse)
    local chrome = CreateFrame("Frame", nil, container)
    chrome:SetAllPoints(container)
    chrome:SetFrameLevel(container:GetFrameLevel() + 1)
    chrome:SetAlpha(0.0)
    chrome:EnableMouse(false)
    container.chrome = chrome

    Azaath.SetBackdrop(chrome, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    local isEleg = Azaath.IsElegancy and Azaath.IsElegancy()
    if isEleg then
        chrome:SetBackdropColor(0.06, 0.06, 0.075, M.db.activeAlpha or 0.88)
        chrome:SetBackdropBorderColor(0, 0, 0, 1)
    else
        chrome:SetBackdropColor(0.04, 0.05, 0.07, M.db.activeAlpha or 0.88)
        chrome:SetBackdropBorderColor(c.slate[1] * 0.7, c.slate[2] * 0.7, c.slate[3] * 0.7, 0.85)
    end

    local innerGlow = chrome:CreateTexture(nil, "BACKGROUND", nil, 1)
    innerGlow:SetPoint("TOPLEFT", 1, -1)
    innerGlow:SetPoint("BOTTOMRIGHT", -1, 1)
    innerGlow:SetTexture(media.blank)
    innerGlow:SetVertexColor(0.02, 0.03, 0.04, 0.60)
    if isElv then innerGlow:Hide() end
    chrome.innerGlow = innerGlow

    -- 1. Cabeçalho Superior com Abas + Engrenagem + Botão Minimizar no Canto Direito
    local header = CreateFrame("Button", nil, chrome)
    header:SetPoint("TOPLEFT", chrome, "TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", chrome, "TOPRIGHT", 0, 0)
    header:SetHeight(30)
    header:SetFrameLevel(chrome:GetFrameLevel() + 15)
    header:RegisterForClicks("RightButtonUp")
    header:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" and C.OpenChatSettingsMenu then
            C.OpenChatSettingsMenu(self)
        end
    end)
    container.header = header

    local headDiv = header:CreateTexture(nil, "BORDER")
    headDiv:SetPoint("BOTTOMLEFT", 0, 0)
    headDiv:SetPoint("BOTTOMRIGHT", 0, 0)
    headDiv:SetHeight(1)
    headDiv:SetTexture(media.blank)
    headDiv:SetVertexColor(0.12, 0.16, 0.22, 0.9)

    -- Botão de Minimizar no Canto Superior Direito (▲ / ▼)
    local collapseBtn = CreateFrame("Button", nil, header)
    collapseBtn:SetSize(20, 20)
    collapseBtn:SetPoint("RIGHT", header, "RIGHT", -6, 0)
    collapseBtn:SetFrameLevel(header:GetFrameLevel() + 5)
    Azaath.SetBackdrop(collapseBtn, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    collapseBtn:SetBackdropColor(0.08, 0.10, 0.13, 0.9)
    collapseBtn:SetBackdropBorderColor(c.slate[1] * 0.8, c.slate[2] * 0.8, c.slate[3] * 0.8, 0.85)
    local collapseIcon = collapseBtn:CreateTexture(nil, "OVERLAY")
    collapseIcon:SetSize(12, 12)
    collapseIcon:SetPoint("CENTER")
    collapseIcon:SetTexture(ICONS.COLLAPSE)
    collapseIcon:SetVertexColor(0.85, 0.85, 0.85, 1.0)
    collapseBtn.icon = collapseIcon
    collapseBtn:SetScript("OnClick", function() M:ToggleCollapse() end)
    collapseBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.9, 0.5, 1)
        self.icon:SetVertexColor(1, 1, 1, 1)
        _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        _G.GameTooltip:SetText(M.isCollapsed and Azaath.L("Expandir Chat", "Expand Chat") or Azaath.L("Minimizar Chat", "Minimize Chat"))
        _G.GameTooltip:Show()
    end)
    collapseBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(c.slate[1] * 0.8, c.slate[2] * 0.8, c.slate[3] * 0.8, 0.85)
        self.icon:SetVertexColor(0.85, 0.85, 0.85, 1.0)
        _G.GameTooltip:Hide()
    end)
    container.collapseBtn = collapseBtn

    -- Botão de Configurações ao lado do minimizar
    local gearBtn = CreateFrame("Button", nil, header)
    gearBtn:SetSize(20, 20)
    gearBtn:SetPoint("RIGHT", collapseBtn, "LEFT", -4, 0)
    gearBtn:SetFrameLevel(header:GetFrameLevel() + 5)
    local gearIcon = gearBtn:CreateTexture(nil, "OVERLAY")
    gearIcon:SetSize(13, 13)
    gearIcon:SetPoint("CENTER")
    gearIcon:SetTexture(ICONS.GEAR)
    gearIcon:SetVertexColor(0.75, 0.78, 0.82, 0.85)
    gearBtn.icon = gearIcon
    gearBtn:SetScript("OnClick", function(self)
        if C.OpenChatSettingsMenu then C.OpenChatSettingsMenu(self) end
    end)
    gearBtn:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 0.9, 0.55, 1)
        _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        _G.GameTooltip:SetText(Azaath.L("Opções do Chat", "Chat Options"))
        _G.GameTooltip:Show()
    end)
    gearBtn:SetScript("OnLeave", function(self)
        self.icon:SetVertexColor(0.75, 0.78, 0.82, 0.85)
        _G.GameTooltip:Hide()
    end)
    container.gearBtn = gearBtn

    local copyBtn = CreateFrame("Button", nil, header)
    copyBtn:SetSize(20, 20)
    copyBtn:SetPoint("RIGHT", gearBtn, "LEFT", -3, 0)
    copyBtn:SetFrameLevel(header:GetFrameLevel() + 5)
    local copyTxt = copyBtn:CreateFontString(nil, "OVERLAY")
    copyTxt:SetFont(media.fontBold, 10, "OUTLINE")
    copyTxt:SetPoint("CENTER", 0, 0)
    copyTxt:SetText("C")
    copyTxt:SetTextColor(0.75, 0.78, 0.82, 0.9)
    copyBtn:SetScript("OnClick", function()
        if C.OpenChatCopyBox then C.OpenChatCopyBox(C.GetPlainHistoryText and C.GetPlainHistoryText() or "", Azaath.L("HISTÓRICO DO CHAT (Ctrl+C)", "CHAT HISTORY (Ctrl+C)")) end
    end)
    copyBtn:SetScript("OnEnter", function(self)
        copyTxt:SetTextColor(1, 0.9, 0.55, 1)
        _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        _G.GameTooltip:SetText(Azaath.L("Copiar linhas do Chat", "Copy chat lines"))
        _G.GameTooltip:Show()
    end)
    copyBtn:SetScript("OnLeave", function()
        copyTxt:SetTextColor(0.75, 0.78, 0.82, 0.9)
        _G.GameTooltip:Hide()
    end)
    container.copyBtn = copyBtn

    -- Faixa de Abas
    local tabStrip = CreateFrame("Frame", nil, header)
    tabStrip:SetPoint("TOPLEFT", header, "TOPLEFT", 6, -3)
    tabStrip:SetPoint("BOTTOMRIGHT", copyBtn, "BOTTOMLEFT", -6, 3)
    if tabStrip.SetClipsChildren then tabStrip:SetClipsChildren(true) end
    container.tabStrip = tabStrip

    local addTabBtn = CreateFrame("Button", nil, tabStrip)
    addTabBtn:SetSize(22, 22)
    Azaath.SetBackdrop(addTabBtn, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    addTabBtn:SetBackdropColor(0.07, 0.09, 0.13, 0.85)
    addTabBtn:SetBackdropBorderColor(0.22, 0.28, 0.35, 0.85)
    local plusTxt = addTabBtn:CreateFontString(nil, "OVERLAY")
    plusTxt:SetFont(media.fontBold, 13, "")
    plusTxt:SetPoint("CENTER", 0, 1)
    plusTxt:SetText("+")
    plusTxt:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
    addTabBtn:SetScript("OnClick", function()
        if C.OpenTabEditor then C.OpenTabEditor(nil) end
    end)
    addTabBtn:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(1, 0.9, 0.5, 1)
        _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        _G.GameTooltip:SetText(Azaath.L("Criar Nova Aba de Chat", "Create New Chat Tab"))
        _G.GameTooltip:Show()
    end)
    addTabBtn:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.22, 0.28, 0.35, 0.85)
        _G.GameTooltip:Hide()
    end)
    container.addTabBtn = addTabBtn

    C.RebuildTabBar()

    -- 2. Barra de Digitação Inferior (EditBox + Pílula com Menu Blizzard)
    local inputBar = CreateFrame("Frame", nil, chrome)
    inputBar:SetPoint("BOTTOMLEFT", chrome, "BOTTOMLEFT", 8, 6)
    inputBar:SetPoint("BOTTOMRIGHT", chrome, "BOTTOMRIGHT", -8, 6)
    inputBar:SetHeight(48)
    inputBar:SetFrameLevel(chrome:GetFrameLevel() + 15)
    container.inputBar = inputBar

    local chanPill = CreateFrame("Button", nil, inputBar)
    chanPill:SetSize(82, 18)
    chanPill:SetPoint("TOPLEFT", inputBar, "TOPLEFT", 0, 0)
    Azaath.SetBackdrop(chanPill, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    chanPill:SetBackdropColor(0.06, 0.08, 0.11, 0.95)
    chanPill:SetBackdropBorderColor(0.20, 0.26, 0.32, 0.85)

    local pillIcon = chanPill:CreateTexture(nil, "OVERLAY")
    pillIcon:SetSize(12, 12)
    pillIcon:SetPoint("LEFT", 4, 0)
    pillIcon:SetTexture(ICONS.AREA)
    chanPill.icon = pillIcon

    local pillText = chanPill:CreateFontString(nil, "OVERLAY")
    pillText:SetFont(media.font, 10, "")
    pillText:SetPoint("LEFT", pillIcon, "RIGHT", 4, 0)
    pillText:SetPoint("RIGHT", chanPill, "RIGHT", -4, 0)
    pillText:SetJustifyH("LEFT")
    pillText:SetWordWrap(false)
    pillText:SetText(Azaath.L("Dizer", "Say"))
    chanPill.text = pillText

    chanPill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    chanPill:EnableMouseWheel(true)
    chanPill:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            M:CycleInputChannel(1)
        elseif C.OpenBlizzardChatMenu then
            C.OpenBlizzardChatMenu(self)
        end
    end)
    chanPill:SetScript("OnMouseWheel", function(_, delta)
        M:CycleInputChannel(delta > 0 and -1 or 1)
    end)
    chanPill:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 1.0)
        _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        _G.GameTooltip:SetText(Azaath.L("Menu de Canais & Expressões", "Channel & Emote Menu"), 1, 1, 1)
        _G.GameTooltip:AddLine(Azaath.L("Clique esquerdo: abrir opções (Dizer, Grupo, Raide, Expressão, Idioma...)\nRoda / Clique direito: alternar canal rápido.", "Left-click: open options (Say, Party, Raid, Emote, Language...)\nWheel / Right-click: cycle channel quickly."), 0.8, 0.84, 0.9, true)
        _G.GameTooltip:Show()
    end)
    chanPill:SetScript("OnLeave", function(self)
        self:SetBackdropBorderColor(0.20, 0.26, 0.32, 0.85)
        _G.GameTooltip:Hide()
    end)
    container.chanPill = chanPill

    -- 3. Barra de Rolagem
    local scrollTrack = CreateFrame("Frame", nil, chrome)
    scrollTrack:SetPoint("TOPRIGHT", chrome, "TOPRIGHT", -4, -34)
    scrollTrack:SetPoint("BOTTOMRIGHT", chrome, "BOTTOMRIGHT", -4, 58)
    scrollTrack:SetWidth(4)
    local trackBg = scrollTrack:CreateTexture(nil, "BACKGROUND")
    trackBg:SetAllPoints()
    trackBg:SetTexture(media.blank)
    trackBg:SetVertexColor(0.08, 0.10, 0.14, 0.55)
    local scrollThumb = scrollTrack:CreateTexture(nil, "ARTWORK")
    scrollThumb:SetSize(4, 24)
    scrollThumb:SetPoint("TOP", scrollTrack, "TOP", 0, 0)
    scrollThumb:SetTexture(media.blank)
    scrollThumb:SetVertexColor(0.35, 0.42, 0.50, 0.85)
    container.scrollTrack = scrollTrack
    container.scrollThumb = scrollThumb

    -- 4. Visão de Sussurros Integrada + Notificação Discreta Acima do Chat
    if C.CreateWhisperView then
        C.CreateWhisperView(container)
    end
    if C.UpdateWhisperToast then
        C.UpdateWhisperToast()
    end

    return container
end

--------------------------------------------------------------------------------
-- Travamento Seguro dos ChatFrames e EditBox
--------------------------------------------------------------------------------
LockChatFramePoints = function(cf)
    if not cf or not M.container or not M.db or not M.db.enabled then return end
    if cf.azLockingPoints then return end
    cf.azLockingPoints = true

    if not InCombatLockdown() then
        if cf:GetParent() ~= M.container then
            cf:SetParent(M.container)
        end
        cf:SetFrameStrata(M.container:GetFrameStrata())
        cf:SetFrameLevel(M.container:GetFrameLevel() + 5)
        cf:ClearAllPoints()
        cf:SetPoint("TOPLEFT", M.container, "TOPLEFT", 10, -34)
        cf:SetPoint("BOTTOMRIGHT", M.container, "BOTTOMRIGHT", -14, 58)
        if cf.SetMovable then pcall(cf.SetMovable, cf, true) end
        if cf.SetUserPlaced then pcall(cf.SetUserPlaced, cf, true) end
        if cf.SetClampedToScreen then pcall(cf.SetClampedToScreen, cf, false) end
        if cf.SetClampRectInsets then pcall(cf.SetClampRectInsets, cf, 0, 0, 0, 0) end
        if cf.SetClipsChildren then pcall(cf.SetClipsChildren, cf, true) end
    end

    cf.azLockingPoints = false
end

local function SecureLockChatFrame(cf)
    if not cf or cf.azSecureHooked then return end
    cf.azSecureHooked = true
    local function ReLock(self)
        if M.db and M.db.enabled and not self.azLockingPoints then
            LockChatFramePoints(self)
        end
    end
    hooksecurefunc(cf, "SetPoint", ReLock)
    hooksecurefunc(cf, "SetAllPoints", ReLock)
    hooksecurefunc(cf, "SetWidth", ReLock)
    hooksecurefunc(cf, "SetHeight", ReLock)
    hooksecurefunc(cf, "SetSize", ReLock)
    hooksecurefunc(cf, "SetParent", function(self, newP)
        if M.db and M.db.enabled and not self.azLockingPoints and M.container and newP ~= M.container then
            LockChatFramePoints(self)
        end
    end)
end

local function AttachChatFrame(cf)
    if not cf or not M.container then return end
    if not cf.azAttached then
        cf.azAttached = true
        StripTextures(cf)
        if cf.Background then cf.Background:Hide() end
        C.ApplyChatFont(cf)
        if not cf.azFontHooked then
            cf.azFontHooked = true
            hooksecurefunc(cf, "SetFont", function(self)
                if not self.azApplyingFont then C.ApplyChatFont(self) end
            end)
        end
        if cf.SetSpacing then pcall(cf.SetSpacing, cf, 3) end
        cf:EnableMouseWheel(true)
        M:HookChatHyperlinks(cf)
        SecureLockChatFrame(cf)
    end
    LockChatFramePoints(cf)
end

LockEditBoxPoints = function(editBox)
    if not editBox or not M.container or not M.container.inputBar or not M.db or not M.db.enabled then return end
    if editBox.azLockingPoints then return end
    editBox.azLockingPoints = true
    if not InCombatLockdown() then
        if editBox:GetParent() ~= M.container.inputBar then
            editBox:SetParent(M.container.inputBar)
        end
        editBox:ClearAllPoints()
        editBox:SetPoint("BOTTOMLEFT", M.container.inputBar, "BOTTOMLEFT", 0, 0)
        editBox:SetPoint("BOTTOMRIGHT", M.container.inputBar, "BOTTOMRIGHT", 0, 0)
        editBox:SetHeight(26)
    end
    editBox.azLockingPoints = false
end

local function SetupEditBox(editBox)
    if not editBox or editBox.azInitialized then return end
    editBox.azInitialized = true
    skinnedEditBoxes[editBox] = true

    local media, container = Azaath.media, M.container
    local boxName = editBox:GetName()
    if boxName then
        for _, suf in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
            local tex = _G[boxName .. suf]
            if tex then tex:SetTexture(nil); tex:SetAlpha(0) end
        end
    end
    StripTextures(editBox)

    Azaath.SetBackdrop(editBox, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 4, right = 32, top = 2, bottom = 2 },
    })
    if Azaath.IsElegancy and Azaath.IsElegancy() then
        editBox:SetBackdropColor(0.06, 0.06, 0.075, 0.94)
        editBox:SetBackdropBorderColor(0, 0, 0, 1)
    else
        editBox:SetBackdropColor(0.04, 0.05, 0.07, 0.96)
        editBox:SetBackdropBorderColor(0.18, 0.23, 0.28, 0.85)
    end

    local ph = editBox:CreateFontString(nil, "OVERLAY")
    ph:SetFont(media.font, 12, "")
    ph:SetTextColor(0.42, 0.48, 0.55, 0.75)
    ph:SetPoint("LEFT", 8, 0)
    ph:SetText(Azaath.L("Digite sua mensagem...", "Type your message..."))
    editBox.azPlaceholder = ph

    local counter = editBox:CreateFontString(nil, "OVERLAY")
    counter:SetFont(media.font, 11, "")
    counter:SetTextColor(0.55, 0.62, 0.70, 0.85)
    counter:SetPoint("RIGHT", -6, 0)
    counter:SetText("255")
    editBox.azCounter = counter

    C.ApplyEditBoxFont(editBox)
    LockEditBoxPoints(editBox)

    if not editBox.azPointHooked then
        editBox.azPointHooked = true
        local function ReLockEB(self)
            if M.db and M.db.enabled and not self.azLockingPoints then LockEditBoxPoints(self) end
        end
        hooksecurefunc(editBox, "SetPoint", ReLockEB)
        hooksecurefunc(editBox, "SetAllPoints", ReLockEB)
        hooksecurefunc(editBox, "SetWidth", ReLockEB)
        hooksecurefunc(editBox, "SetHeight", ReLockEB)
        hooksecurefunc(editBox, "SetParent", function(self, newP)
            if M.db and M.db.enabled and not self.azLockingPoints and container.inputBar and newP ~= container.inputBar then
                LockEditBoxPoints(self)
            end
        end)
    end

    local function ForceInsets(box)
        box.azSettingInsets = true
        box:SetTextInsets(8, 32, 0, 0)
        box.azSettingInsets = false
    end
    ForceInsets(editBox)
    if not editBox.azInsetsHooked then
        editBox.azInsetsHooked = true
        hooksecurefunc(editBox, "SetTextInsets", function(self, l, r)
            if not self.azSettingInsets and (l ~= 8 or r ~= 32) then ForceInsets(self) end
        end)
    end

    local header = editBox.header or (boxName and _G[boxName .. "Header"])
    if header then
        header:SetAlpha(0); header:Hide(); header:SetText(""); header:SetWidth(0.001)
        if not header.azHooked then
            header.azHooked = true
            hooksecurefunc(header, "SetText", function(self, txt)
                if M.db.enabled and txt and txt ~= "" then self:SetText("") end
            end)
            hooksecurefunc(header, "Show", function(self)
                if M.db.enabled then self:Hide(); self:SetAlpha(0) end
            end)
        end
    end

    if _G.ChatEdit_UpdateHeader and not M.chatEditHeaderHooked then
        M.chatEditHeaderHooked = true
        hooksecurefunc("ChatEdit_UpdateHeader", function(box)
            if not M.db.enabled or not box then return end
            local h = box.header or (box:GetName() and _G[box:GetName() .. "Header"])
            if h then h:SetText(""); h:SetAlpha(0); h:Hide(); h:SetWidth(0.001) end
            ForceInsets(box)
            UpdateInputPillFromEditBox(box)
        end)
    end

    local function HandleBlizzardChatOpen(text, editBoxRef)
        if M.azHandlingChatOpen then return end
        local tab = C.GetActiveTab()
        if not (tab and tab.isWhisperTab and not M.isCollapsed) then return end
        if C.HasWhisperInputFocus and C.HasWhisperInputFocus() then return end

        local box = editBoxRef or _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)
        local txt = text
        if txt == nil and box and box.GetText then
            txt = box:GetText()
        end
        txt = txt or ""

        local ct = box and box.GetAttribute and box:GetAttribute("chatType")
        local tt = box and box.GetAttribute and box:GetAttribute("tellTarget")

        M.azHandlingChatOpen = true
        if txt == "" and not ((ct == "WHISPER" or ct == "BN_WHISPER") and tt and tt ~= "")
           and C.CanOpenWhisperComposer and C.CanOpenWhisperComposer() then
            if box then
                if _G.ChatFrameUtil and _G.ChatFrameUtil.DeactivateChat then
                    pcall(_G.ChatFrameUtil.DeactivateChat, box)
                elseif _G.ChatEdit_DeactivateChat then
                    pcall(_G.ChatEdit_DeactivateChat, box)
                else
                    box:ClearFocus()
                    box:Hide()
                end
            end
            if container.inputBar then
                container.inputBar._tempShownForEdit = nil
                container.inputBar:Hide()
            end
            if C.OpenWhisperComposer then C.OpenWhisperComposer() end
        elseif container.inputBar then
            container.inputBar._tempShownForEdit = true
            container.inputBar:Show()
            if box then
                if not box:IsShown() then box:Show() end
                if txt ~= "" and (box:GetText() or "") == "" then box:SetText(txt) end
                box:SetFocus()
            end
        end
        M.azHandlingChatOpen = false
    end

    if not M.chatOpenHooked then
        M.chatOpenHooked = true
        if _G.ChatFrameUtil and type(_G.ChatFrameUtil.OpenChat) == "function" then
            hooksecurefunc(_G.ChatFrameUtil, "OpenChat", function(text)
                HandleBlizzardChatOpen(text, nil)
            end)
        end
        if type(_G.ChatFrame_OpenChat) == "function" then
            hooksecurefunc("ChatFrame_OpenChat", function(text)
                HandleBlizzardChatOpen(text, nil)
            end)
        end
        if _G.ChatFrameUtil and type(_G.ChatFrameUtil.ActivateChat) == "function" then
            hooksecurefunc(_G.ChatFrameUtil, "ActivateChat", function(box)
                HandleBlizzardChatOpen(nil, box)
            end)
        end
        if type(_G.ChatEdit_ActivateChat) == "function" then
            hooksecurefunc("ChatEdit_ActivateChat", function(box)
                HandleBlizzardChatOpen(nil, box)
            end)
        end
    end

    editBox:HookScript("OnEditFocusGained", function(self)
        local tab = C.GetActiveTab()
        local txt = self:GetText() or ""
        local ct = self:GetAttribute("chatType")
        local tt = self:GetAttribute("tellTarget")
        -- Na aba Sussurros, Enter com texto vazio redireciona para a caixa de sussurro
        if not M.azHandlingChatOpen and tab and tab.isWhisperTab and not M.isCollapsed and txt == ""
           and not ((ct == "WHISPER" or ct == "BN_WHISPER") and tt and tt ~= "")
           and C.CanOpenWhisperComposer and C.CanOpenWhisperComposer() then
            if _G.C_Timer and _G.C_Timer.After then
                _G.C_Timer.After(0, function()
                    HandleBlizzardChatOpen("", self)
                end)
            end
            return
        end

        if container.inputBar and not container.inputBar:IsShown() and not M.isCollapsed then
            container.inputBar:Show()
            container.inputBar._tempShownForEdit = true
        end
        if container.chrome then container.chrome:SetAlpha(M.db.activeAlpha or 0.88) end
        ForceInsets(self)
        if Azaath.IsElegancy and Azaath.IsElegancy() then
            local ar, ag, ab = (Azaath.GetAccentColor and Azaath:GetAccentColor()) or 0.96, 0.78, 0.38
            self:SetBackdropBorderColor(ar, ag, ab, 1)
        else
            self:SetBackdropBorderColor(0.0, 0.72, 0.95, 0.95)
        end
        if self.azPlaceholder then self.azPlaceholder:Hide() end
        UpdateInputPillFromEditBox(self)
    end)

    editBox:HookScript("OnEditFocusLost", function(self)
        if Azaath.IsElegancy and Azaath.IsElegancy() then
            self:SetBackdropBorderColor(0, 0, 0, 1)
        else
            self:SetBackdropBorderColor(0.18, 0.23, 0.28, 0.85)
        end
        if self.azPlaceholder and self:GetText() == "" then self.azPlaceholder:Show() end
        if container.inputBar and container.inputBar._tempShownForEdit then
            container.inputBar._tempShownForEdit = nil
            local tab = C.GetActiveTab()
            if tab and tab.isWhisperTab then container.inputBar:Hide() end
        end
    end)

    editBox:HookScript("OnTextChanged", function(self)
        local len = #(self:GetText() or "")
        if self.azPlaceholder then self.azPlaceholder:SetShown(len == 0 and not self:HasFocus()) end
        if self.azCounter then self.azCounter:SetText(tostring(max(0, 255 - len))) end
        UpdateInputPillFromEditBox(self)
    end)

    editBox:HookScript("OnShow", function(self)
        ForceInsets(self)
        UpdateInputPillFromEditBox(self)
    end)

    if C.AttachInputCopyPasteMenu then
        C.AttachInputCopyPasteMenu(editBox, false)
    end
end

--------------------------------------------------------------------------------
-- Troca de Abas, Rolagem, Minimizar e Hook do AddMessage
--------------------------------------------------------------------------------
function M:UpdateScrollVisual()
    local container = M.container
    if not container or not container.scrollThumb or not container.scrollTrack then return end
    local tab = C.GetActiveTab()
    if tab and tab.isWhisperTab then return end

    local cf = (tab and tab.isCombatLog and _G.ChatFrame2) or _G.ChatFrame1
    if not cf then return end

    local numMsg = (cf.GetNumMessages and cf:GetNumMessages()) or 0
    local offset = (cf.GetScrollOffset and cf:GetScrollOffset()) or 0
    local trackH = container.scrollTrack:GetHeight() or 0
    if trackH <= 0 then return end

    if numMsg <= 0 then
        container.scrollThumb:SetHeight(trackH)
        container.scrollThumb:ClearAllPoints()
        container.scrollThumb:SetPoint("TOP", container.scrollTrack, "TOP", 0, 0)
        return
    end

    local h = (cf.GetHeight and cf:GetHeight()) or 200
    local vis = max(1, math.floor(h / ((M.db.fontSize or 13) + 3)))
    local thumbH = max(18, min(trackH, trackH * (vis / max(vis, numMsg))))
    container.scrollThumb:SetHeight(thumbH)
    local maxOff = max(1, numMsg - vis)
    local prog = min(1, max(0, (maxOff - offset) / maxOff))
    container.scrollThumb:ClearAllPoints()
    container.scrollThumb:SetPoint("TOP", container.scrollTrack, "TOP", 0, -prog * (trackH - thumbH))

    if cf.azScrollBtn and cf.AtBottom then
        cf.azScrollBtn:SetShown(not cf:AtBottom())
    end
end

function M:SelectTab(tabId)
    local tab = C.GetTabById(tabId) or C.GetTabById("geral")
    if not tab then return end

    M.activeTabId = tab.id
    if M.db then M.db.activeTab = tab.id end
    C.RebuildTabBar()

    local container = M.container
    if not container then return end

    local cf1, cf2 = _G.ChatFrame1, _G.ChatFrame2
    local textAlpha = IsChatActive() and 1.0 or (M.db.idleTextAlpha or 0.65)

    if tab.isWhisperTab then
        if cf1 then cf1:Hide(); cf1:SetAlpha(0); cf1:EnableMouse(false) end
        if cf2 then cf2:Hide(); cf2:SetAlpha(0); cf2:EnableMouse(false) end
        if container.inputBar then container.inputBar:Hide() end
        if container.scrollTrack then container.scrollTrack:Hide() end
        if C.SetWhisperViewVisible then C.SetWhisperViewVisible(not M.isCollapsed) end
        if C.SetWhisperViewAlpha then
            C.SetWhisperViewAlpha(textAlpha, (container.chrome and container.chrome:GetAlpha()) or 0)
        end
    elseif tab.isCombatLog then
        if C.SetWhisperViewVisible then C.SetWhisperViewVisible(false) end
        if cf1 then cf1:Hide(); cf1:SetAlpha(0); cf1:EnableMouse(false) end
        if cf2 and not M.isCollapsed then
            AttachChatFrame(cf2)
            cf2:Show(); cf2:SetAlpha(textAlpha); cf2:EnableMouse(true)
            LockChatFramePoints(cf2)
        end
        if container.inputBar then container.inputBar:SetShown(not M.isCollapsed) end
        if container.scrollTrack then container.scrollTrack:SetShown(not M.isCollapsed) end
    else
        if C.SetWhisperViewVisible then C.SetWhisperViewVisible(false) end
        if cf2 then cf2:Hide(); cf2:SetAlpha(0); cf2:EnableMouse(false) end
        if cf1 and not M.isCollapsed then
            cf1:Show(); cf1:SetAlpha(textAlpha); cf1:EnableMouse(true)
            LockChatFramePoints(cf1)
            M:FilterChatMessages(tab.id)
        end
        if container.inputBar then container.inputBar:SetShown(not M.isCollapsed) end
        if container.scrollTrack then container.scrollTrack:SetShown(not M.isCollapsed) end
    end

    UpdateInputPillFromEditBox()
    M:UpdateScrollVisual()
end

function M:ToggleCollapse()
    local container = M.container
    if not container then return end
    local tab = C.GetActiveTab()
    local activeCf = (tab and tab.isCombatLog and _G.ChatFrame2) or _G.ChatFrame1
    local editBox = _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)

    M.isCollapsed = not M.isCollapsed
    M.db.collapsed = M.isCollapsed

    if M.isCollapsed then
        container:SetHeight(30)
        if activeCf then activeCf:SetAlpha(0); activeCf:Hide(); activeCf:EnableMouse(false) end
        if C.SetWhisperViewVisible then C.SetWhisperViewVisible(false) end
        if container.inputBar then container.inputBar:Hide() end
        if container.scrollTrack then container.scrollTrack:Hide() end
        if editBox and editBox.ClearFocus then editBox:ClearFocus() end
        if container.collapseBtn and container.collapseBtn.icon then
            container.collapseBtn.icon:SetTexCoord(0, 1, 1, 0)
        end
        if container.chrome then container.chrome:SetAlpha(0.45) end
    else
        container:SetHeight(M.db.height or 290)
        if container.collapseBtn and container.collapseBtn.icon then
            container.collapseBtn.icon:SetTexCoord(0, 1, 0, 1)
        end
        M:SelectTab(M.activeTabId)
    end
end

function M:ApplyLayout()
    local container = M.container
    if not container then return end
    local db = self.db or {}
    if not InCombatLockdown() then
        container:SetScale(db.scale or 1)
        container:ClearAllPoints()
        container:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", db.offsetX or 28, db.offsetY or 48)
        container:SetSize(db.width or 420, M.isCollapsed and 30 or (db.height or 290))
        if Azaath.ClampToScreen then Azaath.ClampToScreen(container) end
    end
    if _G.ChatFrame1 then LockChatFramePoints(_G.ChatFrame1) end
    if _G.ChatFrame2 then LockChatFramePoints(_G.ChatFrame2) end
    for box in pairs(skinnedEditBoxes) do LockEditBoxPoints(box) end
    if C.UpdateWhisperToastStyle then C.UpdateWhisperToastStyle() end
    M:UpdateScrollVisual()
end

function M:SetEditing(isEditing)
    if isEditing then
        if M.isCollapsed then M:ToggleCollapse() end
        if M.container and M.container.chrome then
            M.container.chrome:SetAlpha(1.0)
        end
    end
end

local function HookChatFrameAddMessage(cf)
    if not cf or cf.azAddMessageHooked then return end
    cf.azAddMessageHooked = true
    local orig = cf.AddMessage
    cf.azOriginalAddMessage = orig

    cf.AddMessage = function(self, text, r, g, b, ...)
        if self.azFiltering then
            return orig(self, text, r, g, b, ...)
        end
        local formatted, cat, msgId = C.FormatChatMessage(text, r, g, b)
        M:StoreMessage(text, formatted, cat, r, g, b, msgId)
        local activeTab = C.GetActiveTab()
        if activeTab and C.TabAcceptsCategory(activeTab, cat) then
            local res = orig(self, formatted, r, g, b, ...)
            M:UpdateScrollVisual()
            return res
        end
    end
end

local function CreateScrollBottomButton(frame)
    if not frame or frame.azScrollBtn then return end
    local c, media = Azaath.colors, Azaath.media
    local btn = CreateFrame("Button", nil, frame)
    btn:SetSize(84, 20)
    btn:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 4)
    btn:SetFrameLevel(frame:GetFrameLevel() + 5)
    Azaath.SetBackdrop(btn, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    btn:SetBackdropColor(0.06, 0.08, 0.10, 0.95)
    btn:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.85)
    local arrow = btn:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(10, 10)
    arrow:SetPoint("LEFT", 8, 0)
    arrow:SetTexture(ICONS.COLLAPSE)
    arrow:SetTexCoord(0, 1, 1, 0)
    arrow:SetVertexColor(c.accent[1], c.accent[2], c.accent[3], 1)
    local lbl = btn:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(media.fontTitleB, 9, "")
    lbl:SetPoint("LEFT", arrow, "RIGHT", 4, 0)
    lbl:SetTextColor(c.accent[1], c.accent[2], c.accent[3])
    lbl:SetText(Azaath.L("RECENTE", "LATEST"))
    btn.lbl = lbl
    btn:SetScript("OnClick", function()
        frame:ScrollToBottom()
        btn:Hide()
        M:UpdateScrollVisual()
    end)
    btn:Hide()
    frame.azScrollBtn = btn
end

local function OnChatMouseWheel(self, delta)
    if delta > 0 then
        if _G.IsShiftKeyDown() then self:ScrollToTop()
        elseif _G.IsControlKeyDown() then self:PageUp()
        else self:ScrollUp(); self:ScrollUp(); self:ScrollUp() end
    elseif delta < 0 then
        if _G.IsShiftKeyDown() then self:ScrollToBottom()
        elseif _G.IsControlKeyDown() then self:PageDown()
        else self:ScrollDown(); self:ScrollDown(); self:ScrollDown() end
    end
    M:UpdateScrollVisual()
end

--------------------------------------------------------------------------------
-- Fade Suave ao Passar o Mouse
--------------------------------------------------------------------------------
local fadeDriver
local fadeOutTimer = 0

local function InitFadeDriver()
    if fadeDriver then return end
    fadeDriver = CreateFrame("Frame")
    fadeDriver:SetScript("OnUpdate", function(_, elapsed)
        local container = M.container
        if not container or not container:IsShown() then return end
        local chrome = container.chrome
        if not chrome then return end

        local isOver = IsChatActive()
        local targetAlpha, targetTextAlpha
        if isOver then
            fadeOutTimer = 0.5
            targetAlpha = M.db.activeAlpha or 0.88
            targetTextAlpha = 1.0
        elseif fadeOutTimer > 0 then
            fadeOutTimer = fadeOutTimer - elapsed
            targetAlpha = M.db.activeAlpha or 0.88
            targetTextAlpha = 1.0
        else
            targetAlpha = (M.isCollapsed and 0.45) or (M.db.idleAlpha or 0.0)
            targetTextAlpha = (M.isCollapsed and 0.0) or (M.db.idleTextAlpha or 0.65)
        end

        local cur = chrome:GetAlpha()
        if math.abs(cur - targetAlpha) > 0.005 then
            local nextA = cur + (targetAlpha - cur) * (isOver and 0.35 or 0.12)
            if math.abs(nextA - targetAlpha) < 0.015 then nextA = targetAlpha end
            chrome:SetAlpha(nextA)
            cur = nextA
        end

        local tab = C.GetActiveTab()
        if not M.isCollapsed then
            if tab and tab.isWhisperTab then
                if C.SetWhisperViewAlpha then C.SetWhisperViewAlpha(targetTextAlpha, cur) end
            else
                local activeCf = (tab and tab.isCombatLog and _G.ChatFrame2) or _G.ChatFrame1
                if activeCf then
                    local ca = activeCf:GetAlpha()
                    if math.abs(ca - targetTextAlpha) > 0.005 then
                        local na = ca + (targetTextAlpha - ca) * (isOver and 0.35 or 0.12)
                        if math.abs(na - targetTextAlpha) < 0.015 then na = targetTextAlpha end
                        activeCf:SetAlpha(na)
                    end
                end
            end
        end

        if cur > 0.05 and not chrome.azMouseEnabled then
            chrome.azMouseEnabled = true
            chrome:EnableMouse(true)
        elseif cur <= 0.05 and chrome.azMouseEnabled then
            chrome.azMouseEnabled = false
            chrome:EnableMouse(false)
        end
    end)
end

--------------------------------------------------------------------------------
-- Tooltips de Hiperlinks
--------------------------------------------------------------------------------
M.HOVER_SKIP_LINKS = {
    player = true, playerCommunity = true, BNplayer = true,
    channel = true, clubTicket = true, community = true, url = true,
    censoredmessage = true, reportcensoredmessage = true, addon = true,
    azchan = true,
}

function M:ShowHyperlinkTooltip(chatFrame, link)
    if type(link) ~= "string" or (Azaath.IsSecret and Azaath.IsSecret(link)) then return end
    local linkType = link:match("^([^:]+)")
    if not linkType then return end

    local tt = _G.GameTooltip
    if linkType == "azcopy" then
        if not tt then return end
        local msgId = tonumber(link:sub(8))
        local entry = msgId and M.messagesById and M.messagesById[msgId]
        tt:SetOwner(chatFrame, "ANCHOR_CURSOR")
        tt:SetText(Azaath.L("Clique para copiar esta mensagem", "Click to copy this message"), 1, 0.85, 0.4)
        if entry and C.CleanMessageText then
            local preview = C.CleanMessageText(entry.formatted or entry.raw or "")
            if preview ~= "" then
                if #preview > 140 then preview = preview:sub(1, 137) .. "..." end
                tt:AddLine(preview, 0.88, 0.91, 0.96, true)
            end
        end
        tt:Show()
        return
    elseif linkType == "azurl" then
        if not tt then return end
        tt:SetOwner(chatFrame, "ANCHOR_CURSOR")
        tt:SetText(Azaath.L("Clique para copiar link", "Click to copy link"), 1, 0.85, 0.4)
        tt:AddLine(link:sub(7), 0.55, 0.82, 1.0, true)
        tt:Show()
        return
    end

    if not self.db or self.db.hoverLinks == false then return end
    if self.HOVER_SKIP_LINKS[linkType] then return end
    if not tt then return end
    if linkType == "battlepet" and _G.BattlePetToolTip_ShowLink then
        tt:SetOwner(chatFrame, "ANCHOR_CURSOR")
        pcall(_G.BattlePetToolTip_ShowLink, link)
        return
    end
    tt:SetOwner(chatFrame, "ANCHOR_CURSOR")
    local ok = pcall(tt.SetHyperlink, tt, link)
    if ok and tt.NumLines and (tt:NumLines() or 0) > 0 then
        tt:Show()
    elseif tt.IsOwned and tt:IsOwned(chatFrame) then
        tt:Hide()
    end
end

function M:HideHyperlinkTooltip(chatFrame)
    if _G.BattlePetTooltip and _G.BattlePetTooltip:IsShown() then _G.BattlePetTooltip:Hide() end
    local tt = _G.GameTooltip
    if tt and tt.IsOwned and tt:IsOwned(chatFrame) then tt:Hide() end
end

local CHAT_CMD_TYPES = {
    p  = "PARTY",
    i  = "INSTANCE_CHAT",
    ra = "RAID",
    rw = "RAID_WARNING",
    g  = "GUILD",
    o  = "OFFICER",
}

function C.OpenChatChannel(cmd)
    if type(cmd) ~= "string" or cmd == "" then return false end
    local box = _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)
    if not box then return false end
    if M.isCollapsed and M.ToggleCollapse then M:ToggleCollapse() end
    if M.container and M.container.inputBar and not M.container.inputBar:IsShown() then
        M.container.inputBar:Show()
        M.container.inputBar._tempShownForEdit = true
    end

    local draft = box.GetText and (box:GetText() or "") or ""
    if draft:sub(1, 1) == "/" then draft = "" end
    local text = cmd .. " " .. draft

    if _G.ChatFrameUtil and type(_G.ChatFrameUtil.OpenChat) == "function" then
        pcall(_G.ChatFrameUtil.OpenChat, text, _G.ChatFrame1)
    elseif type(_G.ChatFrame_OpenChat) == "function" then
        pcall(_G.ChatFrame_OpenChat, text, _G.ChatFrame1)
    end

    if not box:IsShown() then
        if _G.ChatFrameUtil and type(_G.ChatFrameUtil.ActivateChat) == "function" then
            pcall(_G.ChatFrameUtil.ActivateChat, box)
        elseif type(_G.ChatEdit_ActivateChat) == "function" then
            pcall(_G.ChatEdit_ActivateChat, box)
        else
            box:Show()
        end
    end

    box:Show()
    box:SetText(text)
    box:SetFocus()
    if box.SetCursorPosition then box:SetCursorPosition(#text) end

    -- Deixa a pílula de canal do chat já apontando para o canal clicado
    if box.SetAttribute then
        local key = cmd:sub(1, 1) == "/" and cmd:sub(2) or cmd
        local chatType = CHAT_CMD_TYPES[key]
        local chanNum = tonumber(key)
        if chatType then
            box:SetAttribute("chatType", chatType)
        elseif chanNum then
            box:SetAttribute("chatType", "CHANNEL")
            box:SetAttribute("channelTarget", tostring(chanNum))
        end
        if C.UpdateInputPillFromEditBox then C.UpdateInputPillFromEditBox(box) end
    end
    return true
end

function C.PasteTextIntoChat(text)
    local raw = (type(text) == "string" and text ~= "") and text or C.clipboardText
    if type(raw) ~= "string" or raw == "" then return false end
    local singleLine = raw:gsub("[\r\n]+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if singleLine == "" then return false end
    C.clipboardText = raw

    local tab = C.GetActiveTab()
    if tab and tab.isWhisperTab and not M.isCollapsed
       and C.CanOpenWhisperComposer and C.CanOpenWhisperComposer()
       and C.InsertIntoWhisperInput then
        return C.InsertIntoWhisperInput(singleLine)
    end

    local box = _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)
    if not box then return false end
    if M.isCollapsed and M.ToggleCollapse then M:ToggleCollapse() end
    if M.container and M.container.inputBar and not M.container.inputBar:IsShown() then
        M.container.inputBar:Show()
        M.container.inputBar._tempShownForEdit = true
    end
    if not box:IsShown() then
        if _G.ChatFrameUtil and type(_G.ChatFrameUtil.ActivateChat) == "function" then
            pcall(_G.ChatFrameUtil.ActivateChat, box)
        elseif type(_G.ChatEdit_ActivateChat) == "function" then
            pcall(_G.ChatEdit_ActivateChat, box)
        else
            box:Show()
        end
    end
    box:Show()
    box:SetFocus()
    box:Insert(singleLine)
    return true
end

function C.CopyTextToClipboardAndBox(text, title)
    local str = tostring(text or "")
    C.clipboardText = str
    C.OpenChatCopyBox(str, title)
end

function C.AttachInputCopyPasteMenu(editBox, isWhisperBox)
    if not editBox or editBox.azCopyPasteHooked then return end
    editBox.azCopyPasteHooked = true
    editBox:HookScript("OnMouseUp", function(self, btn)
        if btn ~= "RightButton" then return end
        if not (_G.MenuUtil and _G.MenuUtil.CreateContextMenu) then return end
        _G.MenuUtil.CreateContextMenu(self, function(_, root)
            root:CreateTitle(Azaath.L("Copiar e Colar", "Copy & Paste"))
            local clip = C.clipboardText
            if type(clip) == "string" and clip ~= "" then
                local prev = clip:gsub("[\r\n]+", " ")
                if #prev > 28 then prev = prev:sub(1, 25) .. "..." end
                root:CreateButton(Azaath.L("Colar: \"", "Paste: \"") .. prev .. "\"", function()
                    if isWhisperBox and C.InsertIntoWhisperInput then
                        C.InsertIntoWhisperInput(clip:gsub("[\r\n]+", " "))
                    else
                        C.PasteTextIntoChat(clip)
                    end
                end)
            end
            local curTxt = self:GetText() or ""
            if curTxt ~= "" then
                root:CreateButton(Azaath.L("Copiar texto digitado...", "Copy typed text..."), function()
                    C.CopyTextToClipboardAndBox(curTxt, Azaath.L("COPIAR TEXTO (Ctrl+C)", "COPY TEXT (Ctrl+C)"))
                end)
                root:CreateButton(Azaath.L("Selecionar tudo", "Select all"), function()
                    self:SetFocus()
                    self:HighlightText()
                end)
                root:CreateButton(Azaath.L("Limpar campo", "Clear field"), function()
                    self:SetText("")
                end)
            end
            root:CreateDivider()
            root:CreateTitle(Azaath.L("Ctrl+C copiar  •  Ctrl+V colar", "Ctrl+C copy  •  Ctrl+V paste"))
        end)
    end)
end

function C.OpenChatCopyBox(text, title)
    local f = M.copyDialog
    if not f then
        local c, media = Azaath.colors, Azaath.media
        f = CreateFrame("Frame", "AzaathChatCopyDialog", UIParent)
        f:SetSize(480, 270)
        f:SetPoint("CENTER", 0, 40)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        Azaath.SetBackdrop(f, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        f:SetBackdropColor(0.04, 0.05, 0.07, 0.98)
        f:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.85)

        local t = f:CreateFontString(nil, "OVERLAY")
        t:SetFont(media.fontTitleB, 12, "")
        t:SetPoint("TOPLEFT", 14, -12)
        t:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
        f.title = t

        local closeTop = CreateFrame("Button", nil, f)
        closeTop:SetSize(20, 20)
        closeTop:SetPoint("TOPRIGHT", -8, -8)
        local ctTop = closeTop:CreateFontString(nil, "OVERLAY")
        ctTop:SetFont(media.fontBold, 13, "")
        ctTop:SetPoint("CENTER")
        ctTop:SetText("×")
        ctTop:SetTextColor(0.70, 0.74, 0.80)
        closeTop:SetScript("OnEnter", function() ctTop:SetTextColor(1, 0.4, 0.4) end)
        closeTop:SetScript("OnLeave", function() ctTop:SetTextColor(0.70, 0.74, 0.80) end)
        closeTop:SetScript("OnClick", function() f:Hide() end)

        local boxWrap = CreateFrame("Frame", nil, f)
        boxWrap:SetPoint("TOPLEFT", 14, -34)
        boxWrap:SetPoint("BOTTOMRIGHT", -14, 42)
        Azaath.SetBackdrop(boxWrap, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        boxWrap:SetBackdropColor(0.02, 0.03, 0.045, 1)
        boxWrap:SetBackdropBorderColor(0.18, 0.23, 0.30, 0.9)

        local sf = CreateFrame("ScrollFrame", nil, boxWrap)
        sf:SetPoint("TOPLEFT", 8, -8)
        sf:SetPoint("BOTTOMRIGHT", -14, 8)
        sf:EnableMouse(true)
        sf:EnableMouseWheel(true)

        local track = boxWrap:CreateTexture(nil, "ARTWORK")
        track:SetWidth(2)
        track:SetPoint("TOPRIGHT", -5, -6)
        track:SetPoint("BOTTOMRIGHT", -5, 6)
        track:SetTexture(media.blank)
        track:SetVertexColor(0.15, 0.20, 0.26, 0.55)
        track:Hide()

        local thumb = boxWrap:CreateTexture(nil, "OVERLAY")
        thumb:SetWidth(4)
        thumb:SetHeight(24)
        thumb:SetTexture(media.blank)
        thumb:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.80)
        thumb:Hide()

        local function UpdateCopyScrollBar()
            local vh = max(1, sf:GetHeight() or 180)
            local ch = max(1, sf.azContentH or vh)
            local maxS = max(0, ch - vh)
            sf.azMaxScroll = maxS
            local show = maxS > 1
            track:SetShown(show)
            thumb:SetShown(show)
            if show then
                local th = max(20, min(vh, vh * (vh / ch)))
                thumb:SetHeight(th)
                local cur = max(0, min(maxS, sf:GetVerticalScroll() or 0))
                local prog = cur / maxS
                thumb:ClearAllPoints()
                thumb:SetPoint("TOP", track, "TOP", 0, -prog * (vh - th))
            end
        end

        sf:SetScript("OnMouseWheel", function(self, delta)
            local maxS = self.azMaxScroll or 0
            if maxS <= 0 then return end
            local cur = self:GetVerticalScroll() or 0
            self:SetVerticalScroll(max(0, min(maxS, cur - delta * 36)))
            UpdateCopyScrollBar()
        end)
        sf:SetScript("OnVerticalScroll", UpdateCopyScrollBar)

        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(0)
        eb:SetWidth(424)
        eb:SetHeight(180)
        eb:SetFont(media.font, 11.5, "")
        eb:SetTextColor(0.94, 0.96, 0.98)
        eb:SetTextInsets(2, 2, 2, 2)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        sf:SetScrollChild(eb)
        sf:SetScript("OnMouseDown", function() eb:SetFocus() end)

        local measureFS = f:CreateFontString(nil, "BACKGROUND")
        measureFS:SetFont(media.font, 11.5, "")
        measureFS:SetWidth(420)
        measureFS:SetJustifyH("LEFT")
        measureFS:SetWordWrap(true)
        measureFS:Hide()

        local function SyncCopyBoxHeight()
            measureFS:SetText((eb:GetText() or "") .. "\n")
            local vh = max(180, sf:GetHeight() or 180)
            local h = max(vh, (measureFS:GetStringHeight() or vh) + 18)
            eb:SetHeight(h)
            sf.azContentH = h
            if sf.UpdateScrollChildRect then sf:UpdateScrollChildRect() end
            UpdateCopyScrollBar()
        end
        eb:SetScript("OnTextChanged", SyncCopyBoxHeight)

        f.eb = eb
        f.sf = sf
        f.syncHeight = SyncCopyBoxHeight
        f.updateScrollBar = UpdateCopyScrollBar

        local hint = f:CreateFontString(nil, "OVERLAY")
        hint:SetFont(media.font, 10.5, "")
        hint:SetPoint("BOTTOMLEFT", 14, 15)
        hint:SetTextColor(0.62, 0.68, 0.76)
        hint:SetText(Azaath.L("Ctrl+C copiar  •  Ctrl+V no chat colar", "Ctrl+C copy  •  Ctrl+V in chat to paste"))
        f.hint = hint

        local function MakeCopyBtn(rightOff, w, labelTxt, onClick)
            local b = CreateFrame("Button", nil, f)
            b:SetSize(w, 22)
            b:SetPoint("BOTTOMRIGHT", rightOff, 10)
            Azaath.SetBackdrop(b, {
                bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            b:SetBackdropColor(0.08, 0.10, 0.14, 0.95)
            b:SetBackdropBorderColor(c.gold[1] * 0.75, c.gold[2] * 0.75, c.gold[3] * 0.75, 0.85)
            local lbl = b:CreateFontString(nil, "OVERLAY")
            lbl:SetFont(media.fontBold, 10.5, "")
            lbl:SetPoint("CENTER")
            lbl:SetText(labelTxt)
            lbl:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
            b.lbl = lbl
            b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 1) end)
            b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(c.gold[1] * 0.75, c.gold[2] * 0.75, c.gold[3] * 0.75, 0.85) end)
            b:SetScript("OnClick", onClick)
            return b
        end

        f.btnClose = MakeCopyBtn(-14, 68, Azaath.L("Fechar", "Close"), function() f:Hide() end)
        f.btnPaste = MakeCopyBtn(-88, 96, Azaath.L("Colar no Chat", "Paste in Chat"), function()
            local txt = eb:GetText() or ""
            f:Hide()
            if txt ~= "" then C.PasteTextIntoChat(txt) end
        end)
        f.btnSelAll = MakeCopyBtn(-190, 104, Azaath.L("Selecionar Tudo", "Select All"), function()
            eb:SetFocus()
            eb:HighlightText()
        end)

        table.insert(_G.UISpecialFrames, "AzaathChatCopyDialog")
        M.copyDialog = f
    end
    local val = text or ""
    C.clipboardText = val
    f.title:SetText(title or Azaath.L("COPIAR MENSAGEM (Ctrl+C)", "COPY MESSAGE (Ctrl+C)"))
    f:Show()
    f:Raise()
    f.eb:SetText(val)
    if f.syncHeight then f.syncHeight() end
    if f.sf then
        f.sf:SetVerticalScroll(f.sf.azMaxScroll or 0)
        if f.updateScrollBar then f.updateScrollBar() end
    end
    f.eb:SetFocus()
    f.eb:HighlightText()
    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, function()
            if f:IsShown() then
                if f.syncHeight then f.syncHeight() end
                f.eb:SetFocus()
                f.eb:HighlightText()
            end
        end)
    end
end

local function HandleCustomChatLink(link)
    if type(link) ~= "string" then return false end
    local now = (_G.GetTime and _G.GetTime()) or 0
    if M.lastCopyLink == link and M.lastCopyLinkAt and (now - M.lastCopyLinkAt) < 0.08 then
        return true
    end
    if link:sub(1, 7) == "azchan:" then
        M.lastCopyLink, M.lastCopyLinkAt = link, now
        if C.OpenChatChannel then C.OpenChatChannel(link:sub(8)) end
        return true
    elseif link:sub(1, 6) == "azurl:" then
        M.lastCopyLink, M.lastCopyLinkAt = link, now
        C.CopyTextToClipboardAndBox(link:sub(7), Azaath.L("COPIAR LINK (Ctrl+C)", "COPY LINK (Ctrl+C)"))
        return true
    elseif link:sub(1, 7) == "azcopy:" then
        M.lastCopyLink, M.lastCopyLinkAt = link, now
        local msgId = tonumber(link:sub(8))
        local entry = msgId and M.messagesById and M.messagesById[msgId]
        if entry then
            local plain = (entry.plain and entry.plain ~= "") and entry.plain
                or (C.CleanMessageText and C.CleanMessageText(entry.formatted or entry.raw or ""))
            if plain and plain ~= "" then
                C.CopyTextToClipboardAndBox(plain, Azaath.L("COPIAR MENSAGEM (Ctrl+C)", "COPY MESSAGE (Ctrl+C)"))
            end
        end
        return true
    end
    return false
end

function M:HookChatHyperlinks(cf)
    if not cf or cf.azHyperlinkHooked then return end
    cf.azHyperlinkHooked = true
    cf:HookScript("OnHyperlinkEnter", function(frame, link) M:ShowHyperlinkTooltip(frame, link) end)
    cf:HookScript("OnHyperlinkLeave", function(frame) M:HideHyperlinkTooltip(frame) end)
    cf:HookScript("OnHyperlinkClick", function(frame, link)
        frame.azLastHyperlinkClick = (_G.GetTime and _G.GetTime()) or 0
        HandleCustomChatLink(link)
    end)
    if cf == _G.ChatFrame1 or cf == _G.ChatFrame2 then
        cf:HookScript("OnMouseUp", function(frame, btn)
            if btn ~= "RightButton" then return end
            local now = (_G.GetTime and _G.GetTime()) or 0
            if frame.azLastHyperlinkClick and (now - frame.azLastHyperlinkClick) < 0.08 then return end
            if not (_G.MenuUtil and _G.MenuUtil.CreateContextMenu) then return end
            _G.MenuUtil.CreateContextMenu(frame, function(_, root)
                root:CreateTitle(Azaath.L("Copiar e Colar", "Copy & Paste"))
                local recent = C.GetRecentCopyableMessages and C.GetRecentCopyableMessages(6, M.activeTabId) or {}
                if #recent > 0 then
                    for idx, line in ipairs(recent) do
                        local label = line
                        if #label > 44 then label = label:sub(1, 41) .. "..." end
                        root:CreateButton((idx == 1 and Azaath.L("Copiar última: ", "Copy latest: ") or Azaath.L("Copiar: ", "Copy: ")) .. label, function()
                            C.CopyTextToClipboardAndBox(line, Azaath.L("COPIAR MENSAGEM (Ctrl+C)", "COPY MESSAGE (Ctrl+C)"))
                        end)
                    end
                    root:CreateDivider()
                end
                root:CreateButton(Azaath.L("Copiar todas mensagens desta aba...", "Copy all messages from this tab..."), function()
                    local tab = C.GetActiveTab()
                    local txt = C.GetCopyableTabText and C.GetCopyableTabText(tab and tab.id or M.activeTabId) or ""
                    if txt ~= "" then
                        C.CopyTextToClipboardAndBox(txt, Azaath.L("COPIAR CHAT (", "COPY CHAT (") .. (tab and tab.name or Azaath.L("Geral", "General")) .. ")")
                    end
                end)
                if type(C.clipboardText) == "string" and C.clipboardText ~= "" then
                    root:CreateButton("Colar mensagem copiada no chat", function()
                        C.PasteTextIntoChat(C.clipboardText)
                    end)
                end
            end)
        end)
    end
    if not M.urlSetItemRefHooked and _G.SetItemRef then
        M.urlSetItemRefHooked = true
        hooksecurefunc("SetItemRef", function(link)
            HandleCustomChatLink(link)
        end)
    end
end

function C.HookAllChatHyperlinks()
    if _G.CHAT_FRAMES then
        for _, name in ipairs(_G.CHAT_FRAMES) do M:HookChatHyperlinks(_G[name]) end
    end
    for i = 1, (_G.NUM_CHAT_WINDOWS or 10) do
        M:HookChatHyperlinks(_G["ChatFrame" .. i])
    end
    if _G.FCF_OpenTemporaryWindow and not M.tempHyperlinkHooked then
        M.tempHyperlinkHooked = true
        hooksecurefunc("FCF_OpenTemporaryWindow", function()
            if _G.CHAT_FRAMES then
                for _, name in ipairs(_G.CHAT_FRAMES) do M:HookChatHyperlinks(_G[name]) end
            end
        end)
    end
end

--------------------------------------------------------------------------------
-- Construção Principal
--------------------------------------------------------------------------------
function C.BuildChatWindow()
    if not M.db.enabled then return end
    HideChatClutter()
    CreateAzaathChatUI()

    -- Garante que saque e rolagens detalhadas apareçam no ChatFrame1
    if M.db.detailedLootRolls ~= false then
        if _G.C_CVar and _G.C_CVar.SetCVar then
            pcall(_G.C_CVar.SetCVar, "detailedLootRolls", "1")
        elseif _G.SetCVar then
            pcall(_G.SetCVar, "detailedLootRolls", "1")
        end
    end
    local cf1, cf2 = _G.ChatFrame1, _G.ChatFrame2
    if cf1 and not M.db.lootGroupsEnsuredV1 and _G.ChatFrame_AddMessageGroup then
        M.db.lootGroupsEnsuredV1 = true
        for _, grp in ipairs({ "LOOT", "MONEY", "CURRENCY", "SYSTEM" }) do
            pcall(_G.ChatFrame_AddMessageGroup, cf1, grp)
        end
    end
    if cf1 then
        if #M.messageHistory == 0 and cf1.GetNumMessages and cf1.GetMessageInfo then
            local n = cf1:GetNumMessages() or 0
            for i = 1, n do
                local rawMsg, r, g, b = cf1:GetMessageInfo(i)
                if type(rawMsg) == "string" and rawMsg ~= "" and not (Azaath.IsSecret and Azaath.IsSecret(rawMsg)) then
                    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
                        r, g, b = 1, 1, 1
                    end
                    local formatted, cat, msgId = C.FormatChatMessage(rawMsg, r, g, b)
                    M:StoreMessage(rawMsg, formatted, cat, r, g, b, msgId)
                end
            end
        end
        AttachChatFrame(cf1)
        HookChatFrameAddMessage(cf1)
        CreateScrollBottomButton(cf1)
        cf1:SetScript("OnMouseWheel", OnChatMouseWheel)
        if C.ReplaySavedHistory then C.ReplaySavedHistory() end
    end
    if cf2 then
        AttachChatFrame(cf2)
        CreateScrollBottomButton(cf2)
        cf2:SetScript("OnMouseWheel", OnChatMouseWheel)
    end

    local editBox = _G.ChatFrame1EditBox or (cf1 and cf1.editBox)
    if editBox then SetupEditBox(editBox) end

    M:SelectTab(M.db.activeTab or "geral")
    M:ApplyLayout()
    if M.db.collapsed then
        M.isCollapsed = false
        M:ToggleCollapse()
    end

    for _, fnName in ipairs({ "FCFDock_UpdateTabs", "FCF_DockUpdate", "FCF_RestorePositionAndDimensions", "FCF_SetChatWindowFontSize", "FCF_OpenTemporaryWindow" }) do
        if type(_G[fnName]) == "function" then
            hooksecurefunc(fnName, function()
                if M.db and M.db.enabled then
                    if _G.ChatFrame1 then LockChatFramePoints(_G.ChatFrame1) end
                    if _G.ChatFrame2 then LockChatFramePoints(_G.ChatFrame2) end
                    NeutralizeBlizzardChat()
                end
            end)
        end
    end

    if not M.eventWatcher then
        local w = CreateFrame("Frame")
        for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_CHAT_WINDOWS", "VARIABLES_LOADED", "UI_SCALE_CHANGED" }) do
            Azaath.SafeRegister(w, ev)
        end
        w:SetScript("OnEvent", function()
            if not (M.db and M.db.enabled) then return end
            if _G.ChatFrame1 then LockChatFramePoints(_G.ChatFrame1) end
            if _G.ChatFrame2 then LockChatFramePoints(_G.ChatFrame2) end
            NeutralizeBlizzardChat()
            if _G.C_Timer and _G.C_Timer.After then
                _G.C_Timer.After(0.2, NeutralizeBlizzardChat)
            end
        end)
        M.eventWatcher = w
    end

    InitFadeDriver()
    Azaath:RegisterRelocalize(function()
        if C.SyncChatLocale then C.SyncChatLocale() end
        if C.RebuildTabBar then C.RebuildTabBar() end
        UpdateInputPillFromEditBox(editBox)
        if editBox and editBox.azPlaceholder then
            editBox.azPlaceholder:SetText(Azaath.L("Digite sua mensagem...", "Type your message..."))
        end
        for _, cf in ipairs({ _G.ChatFrame1, _G.ChatFrame2 }) do
            if cf and cf.azScrollBtn and cf.azScrollBtn.lbl then
                cf.azScrollBtn.lbl:SetText(Azaath.L("RECENTE", "LATEST"))
            end
        end
        if M.copyDialog then
            if M.copyDialog.hint then M.copyDialog.hint:SetText(Azaath.L("Ctrl+C copiar  •  Ctrl+V no chat colar", "Ctrl+C copy  •  Ctrl+V in chat to paste")) end
            if M.copyDialog.btnClose and M.copyDialog.btnClose.lbl then M.copyDialog.btnClose.lbl:SetText(Azaath.L("Fechar", "Close")) end
            if M.copyDialog.btnPaste and M.copyDialog.btnPaste.lbl then M.copyDialog.btnPaste.lbl:SetText(Azaath.L("Colar no Chat", "Paste in Chat")) end
            if M.copyDialog.btnSelAll and M.copyDialog.btnSelAll.lbl then M.copyDialog.btnSelAll.lbl:SetText(Azaath.L("Selecionar Tudo", "Select All")) end
        end
        if C.RefreshTabEditorLocale then C.RefreshTabEditorLocale() end
        if C.RefreshWhisperLocale then C.RefreshWhisperLocale() end
    end)
end
