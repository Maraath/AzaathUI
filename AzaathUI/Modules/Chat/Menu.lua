--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Chat/Menu.lua
    1. Menu completo do Chat estilo Blizzard (Dizer /s, Grupo /p, Raide /raide,
       Instância /i, Guilda /g, Gritar /y, Sussurrar /w, Responder /r, Macro,
       Expressão /e ▶, Expressão Vocal ▶, Idioma ▶).
    2. Menu de contexto das abas e configurações do chat (Blizzard + AzaathUI).
    3. Janela modal "Nova Aba / Configurar Canais" para separar mensagens por aba.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local C = Azaath.ChatUI
local M = C.M

local _G = _G
local type, ipairs, pairs, pcall, tostring, tonumber = type, ipairs, pairs, pcall, tostring, tonumber
local table, string = table, string
local InCombatLockdown = InCombatLockdown

--------------------------------------------------------------------------------
-- Helpers de Ativação da Caixa de Digitação
--------------------------------------------------------------------------------
local function GetMainEditBox()
    return _G.ChatFrame1EditBox or (_G.ChatFrame1 and _G.ChatFrame1.editBox)
end

local function SetEditBoxChannel(chatType, target)
    local box = GetMainEditBox()
    if not box then return end

    if not box:IsShown() then
        box:Show()
    end
    pcall(box.SetAttribute, box, "chatType", chatType)
    if chatType == "WHISPER" or chatType == "BN_WHISPER" then
        pcall(box.SetAttribute, box, "tellTarget", target)
        pcall(box.SetAttribute, box, "channelTarget", nil)
    elseif chatType == "CHANNEL" then
        pcall(box.SetAttribute, box, "channelTarget", target)
        pcall(box.SetAttribute, box, "tellTarget", nil)
    else
        pcall(box.SetAttribute, box, "tellTarget", nil)
        pcall(box.SetAttribute, box, "channelTarget", nil)
    end

    if _G.ChatEdit_UpdateHeader then
        pcall(_G.ChatEdit_UpdateHeader, box)
    end
    if C.UpdateInputPillFromEditBox then
        C.UpdateInputPillFromEditBox(box)
    end
    box:SetFocus()
end

local function OpenSlashPrompt(prefix)
    local box = GetMainEditBox()
    if not box then return end
    box:Show()
    box:SetFocus()
    box:SetText(prefix or "")
    if box.SetCursorPosition then
        box:SetCursorPosition(#(prefix or ""))
    end
end

local function PerformEmote(token)
    if not token then return end
    if _G.DoEmote then
        pcall(_G.DoEmote, token)
    end
end

local function FormatEmoteLabel(token)
    if type(token) ~= "string" then return tostring(token or "") end
    -- Tenta comando localizado da Blizzard (ex: EMOTE_AGREE ou SlashCmd)
    local upper = token:upper()
    local cmd = _G["SLASH_" .. upper .. "1"]
    if type(cmd) == "string" and cmd ~= "" then
        local clean = cmd:gsub("^/", "")
        return clean:sub(1, 1):upper() .. clean:sub(2)
    end
    local glob = _G["EMOTE_" .. upper] or _G[upper]
    if type(glob) == "string" and glob ~= "" and #glob < 32 then
        return glob
    end
    local pretty = token:gsub("_", " "):lower()
    return pretty:sub(1, 1):upper() .. pretty:sub(2)
end

--------------------------------------------------------------------------------
-- Menu do Chat (Idêntico ao Menu Blizzard da Foto)
--------------------------------------------------------------------------------
local function AddShortcutRightText(btn, shortcut)
    if not btn or not shortcut or shortcut == "" or not btn.AddInitializer then return end
    pcall(btn.AddInitializer, btn, function(button)
        if not button or not button.AttachFontString then return end
        local rt = button:AttachFontString()
        rt:SetFontObject("GameFontHighlightSmall")
        rt:SetTextColor(0.82, 0.84, 0.88, 0.9)
        rt:SetText(shortcut)
        rt:SetPoint("RIGHT", button, "RIGHT", -10, 0)
    end)
end

local function BuildBlizzardChatRoot(root)
    local box = GetMainEditBox()

    local items = {
        { label = _G.SAY or Azaath.L("Dizer", "Say"),                  cmd = "/s",                                         type = "SAY" },
        { label = _G.PARTY or Azaath.L("Bate-papo do grupo", "Party"), cmd = "/p",                                         type = "PARTY" },
        { label = _G.RAID or Azaath.L("Raide", "Raid"),                cmd = _G.SLASH_RAID1 or Azaath.L("/raide", "/raid"), type = "RAID" },
        { label = _G.INSTANCE_CHAT or Azaath.L("Instância", "Instance"), cmd = "/i",                                       type = "INSTANCE_CHAT" },
        { label = _G.GUILD or Azaath.L("Bate-papo da guilda", "Guild"), cmd = "/g",                                        type = "GUILD" },
        { label = _G.YELL or Azaath.L("Gritar", "Yell"),               cmd = "/y",                                         type = "YELL" },
    }

    for _, item in ipairs(items) do
        local btn = root:CreateButton(item.label, function()
            SetEditBoxChannel(item.type)
        end)
        AddShortcutRightText(btn, item.cmd)
    end

    -- Sussurrar (/w)
    local whisperBtn = root:CreateButton(_G.WHISPER or Azaath.L("Sussurrar", "Whisper"), function()
        if _G.UnitExists and _G.UnitIsPlayer and _G.UnitIsFriend
           and _G.UnitExists("target") and _G.UnitIsPlayer("target") and _G.UnitIsFriend("player", "target") then
            local tName = _G.GetUnitName and _G.GetUnitName("target", true) or _G.UnitName("target")
            if tName and tName ~= "" and not (Azaath.IsSecret and Azaath.IsSecret(tName)) then
                if _G.ChatFrameUtil and _G.ChatFrameUtil.SendTell then
                    pcall(_G.ChatFrameUtil.SendTell, tName)
                    return
                elseif _G.ChatFrame_SendTell then
                    pcall(_G.ChatFrame_SendTell, tName)
                    return
                end
            end
        end
        OpenSlashPrompt("/w ")
    end)
    AddShortcutRightText(whisperBtn, "/w")

    -- Responder (/r)
    local replyBtn = root:CreateButton(_G.REPLY_MESSAGE or "Responder", function()
        local lastTell = (_G.ChatEdit_GetLastTellTarget and _G.ChatEdit_GetLastTellTarget())
            or (_G.ChatEdit_LastTell and _G.ChatEdit_LastTell[1])
        if lastTell and lastTell ~= "" then
            SetEditBoxChannel("WHISPER", lastTell)
        elseif _G.ChatFrameUtil and _G.ChatFrameUtil.ReplyTell then
            pcall(_G.ChatFrameUtil.ReplyTell)
        elseif _G.ChatFrame_ReplyTell then
            pcall(_G.ChatFrame_ReplyTell)
        else
            OpenSlashPrompt("/r ")
        end
    end)
    AddShortcutRightText(replyBtn, "/r")

    -- Macro (/macro)
    local macroBtn = root:CreateButton(_G.MACRO or "Macro", function()
        if InCombatLockdown and InCombatLockdown() then return end
        if _G.ShowMacroFrame then
            pcall(_G.ShowMacroFrame)
        elseif _G.SlashCmdList and _G.SlashCmdList.MACRO then
            pcall(_G.SlashCmdList.MACRO, "")
        end
    end)
    AddShortcutRightText(macroBtn, "/macro")

    -- Expressão (/e ▶)
    local emoteSub = root:CreateButton(_G.EMOTE or Azaath.L("Expressão", "Emote"))
    AddShortcutRightText(emoteSub, "/e")
    emoteSub:CreateButton(Azaath.L("Expressão personalizada (/e)", "Custom Emote (/e)"), function()
        SetEditBoxChannel("EMOTE")
    end)
    emoteSub:CreateDivider()

    local emoteSource = _G.EmoteList
    if type(emoteSource) == "table" and #emoteSource > 0 then
        local seen = {}
        for _, tok in ipairs(emoteSource) do
            if type(tok) == "string" and not seen[tok] then
                seen[tok] = true
                emoteSub:CreateButton(FormatEmoteLabel(tok), function()
                    PerformEmote(tok)
                end)
            end
        end
    else
        for i = 1, 180 do
            local tok = _G["EMOTE" .. i .. "_TOKEN"]
            if not tok then break end
            local label = _G["EMOTE" .. i .. "_CMD1"]
            if type(label) == "string" and label ~= "" then
                label = label:gsub("^/", "")
                label = label:sub(1, 1):upper() .. label:sub(2)
            else
                label = FormatEmoteLabel(tok)
            end
            emoteSub:CreateButton(label, function()
                PerformEmote(tok)
            end)
        end
    end

    -- Expressão Vocal (▶)
    local voiceSub = root:CreateButton(_G.VOICEMACRO_LABEL or "Expressão Vocal")
    local speechSource = _G.TextEmoteSpeechList
    if type(speechSource) == "table" and #speechSource > 0 then
        for _, tok in ipairs(speechSource) do
            if type(tok) == "string" then
                voiceSub:CreateButton(FormatEmoteLabel(tok), function()
                    PerformEmote(tok)
                end)
            end
        end
    else
        for _, tok in ipairs({
            "HELPME", "INCOMING", "OOM", "OPENFIRE", "CHARGE", "FLEE",
            "FOLLOW", "WAIT", "HEALME", "CHEER", "CONGRATULATE", "APPLAUSE",
            "HELLO", "GOODBYE", "THANK", "SORRY", "NO", "YES",
        }) do
            voiceSub:CreateButton(FormatEmoteLabel(tok), function()
                PerformEmote(tok)
            end)
        end
    end

    -- Idioma (▶)
    local langSub = root:CreateButton(_G.LANGUAGE or "Idioma")
    local numLang = (_G.GetNumLanguages and _G.GetNumLanguages()) or 0
    if numLang > 0 and _G.GetLanguageByIndex then
        for i = 1, numLang do
            local langName, langID = _G.GetLanguageByIndex(i)
            if langName then
                langSub:CreateRadio(langName, function()
                    local cur = box and (box.languageID or box:GetAttribute("languageID"))
                    if cur then return cur == langID end
                    local def = _G.GetDefaultLanguage and _G.GetDefaultLanguage("player")
                    return def == langName
                end, function()
                    if box then
                        box.language = langName
                        box.languageID = langID
                        pcall(box.SetAttribute, box, "languageID", langID)
                        if _G.ChatEdit_UpdateHeader then
                            pcall(_G.ChatEdit_UpdateHeader, box)
                        end
                    end
                end)
            end
        end
    else
        langSub:CreateButton(Azaath.L("Padrão", "Default"), function() end)
    end
end

function C.OpenBlizzardChatMenu(anchorFrame)
    -- Usa o MenuUtil moderno (igual ao da foto) para zero taint
    if _G.MenuUtil and _G.MenuUtil.CreateContextMenu then
        _G.MenuUtil.CreateContextMenu(anchorFrame or UIParent, function(_, root)
            BuildBlizzardChatRoot(root)
        end)
    elseif _G.ToggleChatMenu then
        pcall(_G.ToggleChatMenu)
    end
end

--------------------------------------------------------------------------------
-- Menu de Contexto de Aba e Opções Gerais
--------------------------------------------------------------------------------
function C.OpenChatSettingsMenu(anchorFrame, tabId)
    local tab = tabId and C.GetTabById(tabId) or C.GetActiveTab()

    if not (_G.MenuUtil and _G.MenuUtil.CreateContextMenu) then return end

    _G.MenuUtil.CreateContextMenu(anchorFrame or UIParent, function(_, root)
        if tab then
            root:CreateTitle(tab.name)
            if not tab.isCombatLog and not tab.isWhisperTab then
                root:CreateButton(Azaath.L("Configurar canais desta aba...", "Configure tab channels..."), function()
                    C.OpenTabEditor(tab.id)
                end)
            end
            if tab.isCustom then
                root:CreateButton(string.format(Azaath.L("Excluir aba \"%s\"", "Delete tab \"%s\""), tab.name), function()
                    C.DeleteCustomTab(tab.id)
                end)
            end
            root:CreateButton(Azaath.L("Nova aba de chat (+)", "New chat tab (+)"), function()
                C.OpenTabEditor(nil)
            end)
            root:CreateDivider()
        end

        root:CreateTitle(Azaath.L("Opções do Chat", "Chat Options"))
        root:CreateButton(Azaath.L("Configurações da Janela (Blizzard)...", "Window Settings (Blizzard)..."), function()
            local cf = (tab and tab.isCombatLog and _G.ChatFrame2) or _G.ChatFrame1
            if _G.ChatConfigFrame then
                if _G.ChatConfigFrame:IsShown() then
                    Azaath.HidePanel(_G.ChatConfigFrame)
                else
                    Azaath.ShowPanel(_G.ChatConfigFrame)
                    if _G.ChatConfigFrame_OpenChatConfig and cf then
                        _G.ChatConfigFrame_OpenChatConfig(cf)
                    end
                end
            elseif _G.FCF_OpenChatConfig and cf then
                _G.FCF_OpenChatConfig(cf)
            end
        end)
        root:CreateButton(Azaath.L("Canais de Conversa...", "Chat Channels..."), function()
            if _G.ToggleChannelFrame then
                _G.ToggleChannelFrame()
            end
        end)

        local fontMenu = root:CreateButton(Azaath.L("Tamanho da Fonte", "Font Size"))
        for _, sz in ipairs({ 11, 12, 13, 14, 15, 16, 18 }) do
            fontMenu:CreateRadio(sz .. " pt", function()
                return (M.db.fontSize or 13) == sz
            end, function()
                M.db.fontSize = sz
                M:RefreshStyle()
            end)
        end

        local alphaMenu = root:CreateButton(Azaath.L("Opacidade do Texto em Repouso", "Idle Text Opacity"))
        for _, opt in ipairs({
            { v = 0.50, t = Azaath.L("50% (Mais discreto)", "50% (Subtle)") },
            { v = 0.65, t = Azaath.L("65% (Padrão)", "65% (Default)") },
            { v = 0.80, t = Azaath.L("80% (Translúcido)", "80% (Translucent)") },
            { v = 1.00, t = Azaath.L("100% (Opaco)", "100% (Opaque)") },
        }) do
            alphaMenu:CreateRadio(opt.t, function()
                return (M.db.idleTextAlpha or 0.65) == opt.v
            end, function()
                M.db.idleTextAlpha = opt.v
            end)
        end

        root:CreateCheckbox(Azaath.L("Hora nas mensagens", "Timestamps"), function()
            return M.db.showTimestamps ~= false
        end, function()
            M.db.showTimestamps = (M.db.showTimestamps == false)
        end)

        root:CreateCheckbox(Azaath.L("Ícone de classe e nível", "Class icon & level"), function()
            return M.db.showClassLevel ~= false
        end, function()
            M.db.showClassLevel = (M.db.showClassLevel == false)
        end)

        root:CreateCheckbox(Azaath.L("Notificação de sussurro acima do chat", "Whisper toast above chat"), function()
            return M.db.whisperToast ~= false
        end, function()
            M.db.whisperToast = (M.db.whisperToast == false)
            if C.UpdateWhisperToast then C.UpdateWhisperToast() end
        end)

        root:CreateCheckbox(Azaath.L("Som ao receber sussurro", "Sound on whisper"), function()
            return M.db.whisperSound ~= false
        end, function()
            M.db.whisperSound = (M.db.whisperSound == false)
        end)

        if type(C.WHISPER_SOUNDS) == "table" then
            if C.SyncChatLocale then C.SyncChatLocale() end
            local soundSub = root:CreateButton(Azaath.L("Som do alerta de sussurro", "Whisper alert sound"))
            for _, opt in ipairs(C.WHISPER_SOUNDS) do
                soundSub:CreateRadio(opt.label, function()
                    return (M.db.whisperSoundType or "ping") == opt.key
                end, function()
                    M.db.whisperSoundType = opt.key
                    M.db.whisperSound = true
                    if C.PlayWhisperAlertSound then
                        C.PlayWhisperAlertSound(opt.key)
                    end
                end)
            end
        end

        root:CreateCheckbox(Azaath.L("Card ao passar o mouse em links", "Link hover card"), function()
            return M.db.hoverLinks ~= false
        end, function()
            M.db.hoverLinks = (M.db.hoverLinks == false)
        end)

        root:CreateDivider()
        root:CreateButton(Azaath.L("Copiar mensagens desta aba...", "Copy messages from this tab..."), function()
            local tabId = tab and tab.id or M.activeTabId
            local txt = C.GetCopyableTabText and C.GetCopyableTabText(tabId) or ""
            if txt == "" then
                txt = C.GetPlainHistoryText and C.GetPlainHistoryText() or ""
            end
            if txt ~= "" and C.CopyTextToClipboardAndBox then
                C.CopyTextToClipboardAndBox(txt, Azaath.L("COPIAR CHAT (", "COPY CHAT (") .. (tab and tab.name or Azaath.L("Geral", "General")) .. ")")
            end
        end)
        if type(C.clipboardText) == "string" and C.clipboardText ~= "" then
            root:CreateButton(Azaath.L("Colar mensagem copiada no chat", "Paste copied message into chat"), function()
                if C.PasteTextIntoChat then C.PasteTextIntoChat(C.clipboardText) end
            end)
        end
        root:CreateButton(Azaath.L("Limpar Janela Atual", "Clear Current Window"), function()
            local cf = (tab and tab.isCombatLog and _G.ChatFrame2) or _G.ChatFrame1
            if cf and cf.Clear then cf:Clear() end
        end)
        root:CreateButton(Azaath.L("Opções AzaathUI (/azaath)", "AzaathUI Options (/azaath)"), function()
            local config = Azaath:GetModule("Config")
            if config and config.Open then config:Open() end
        end)
        root:CreateButton(Azaath.L("Modo de Edição (/azaath edit)", "Edit Mode (/azaath edit)"), function()
            if Azaath.commands and Azaath.commands.edit then
                Azaath.commands.edit()
            end
        end)
    end)
end

--------------------------------------------------------------------------------
-- Modal de Criação / Edição de Aba Personalizada
--------------------------------------------------------------------------------
local tabEditorFrame

local function EnsureTabEditor()
    if tabEditorFrame then return tabEditorFrame end

    local c, media = Azaath.colors, Azaath.media
    local f = CreateFrame("Frame", "AzaathChatTabEditor", UIParent)
    f:SetSize(340, 412)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetFrameLevel(60)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)

    Azaath.SetBackdrop(f, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    f:SetBackdropColor(0.04, 0.05, 0.07, 0.97)
    f:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.85)
    table.insert(_G.UISpecialFrames, f:GetName())

    local title = f:CreateFontString(nil, "OVERLAY")
    title:SetFont(media.fontTitleB, 13, "")
    title:SetPoint("TOPLEFT", 16, -14)
    title:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
    f.title = title

    local closeBtn = CreateFrame("Button", nil, f)
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("TOPRIGHT", -10, -10)
    local closeTxt = closeBtn:CreateFontString(nil, "OVERLAY")
    closeTxt:SetFont(media.fontBold, 13, "")
    closeTxt:SetPoint("CENTER")
    closeTxt:SetText("×")
    closeTxt:SetTextColor(0.75, 0.78, 0.82)
    closeBtn:SetScript("OnEnter", function() closeTxt:SetTextColor(1, 0.4, 0.4) end)
    closeBtn:SetScript("OnLeave", function() closeTxt:SetTextColor(0.75, 0.78, 0.82) end)
    closeBtn:SetScript("OnClick", function() f:Hide() end)

    local nameLabel = f:CreateFontString(nil, "OVERLAY")
    nameLabel:SetFont(media.font, 11, "")
    nameLabel:SetPoint("TOPLEFT", 16, -42)
    nameLabel:SetTextColor(0.78, 0.82, 0.88)
    nameLabel:SetText(Azaath.L("Nome da Aba:", "Tab Name:"))
    f.nameLabel = nameLabel

    local nameBox = CreateFrame("EditBox", nil, f)
    nameBox:SetSize(308, 26)
    nameBox:SetPoint("TOPLEFT", 16, -60)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(20)
    nameBox:SetFont(media.font, 12, "")
    nameBox:SetTextColor(1, 1, 1)
    nameBox:SetTextInsets(8, 8, 0, 0)
    Azaath.SetBackdrop(nameBox, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    nameBox:SetBackdropColor(0.02, 0.03, 0.04, 0.96)
    nameBox:SetBackdropBorderColor(0.22, 0.28, 0.34, 0.9)
    nameBox:SetScript("OnEscapePressed", function() f:Hide() end)
    f.nameBox = nameBox

    local catLabel = f:CreateFontString(nil, "OVERLAY")
    catLabel:SetFont(media.font, 11, "")
    catLabel:SetPoint("TOPLEFT", 16, -96)
    catLabel:SetTextColor(0.78, 0.82, 0.88)
    catLabel:SetText(Azaath.L("Quais canais devem aparecer nesta aba:", "Channels to show in this tab:"))
    f.catLabel = catLabel

    f.checks = {}
    local y = -118
    for _, cat in ipairs(C.CATEGORIES) do
        local row = CreateFrame("Button", nil, f)
        row:SetSize(308, 22)
        row:SetPoint("TOPLEFT", 16, y)

        local box = CreateFrame("Frame", nil, row)
        box:SetSize(14, 14)
        box:SetPoint("LEFT", 2, 0)
        Azaath.SetBackdrop(box, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        box:SetBackdropColor(0.03, 0.04, 0.06, 1)
        box:SetBackdropBorderColor(0.32, 0.38, 0.44, 0.9)

        local fill = box:CreateTexture(nil, "OVERLAY")
        fill:SetPoint("TOPLEFT", 3, -3)
        fill:SetPoint("BOTTOMRIGHT", -3, 3)
        fill:SetTexture(media.blank)
        fill:SetVertexColor(0.15, 0.78, 0.95, 1)
        box.fill = fill

        local lbl = row:CreateFontString(nil, "OVERLAY")
        lbl:SetFont(media.font, 12, "")
        lbl:SetPoint("LEFT", box, "RIGHT", 8, 0)
        lbl:SetTextColor(0.92, 0.94, 0.96)
        lbl:SetText(cat.label)

        row.catKey = cat.key
        row.cat = cat
        row.lbl = lbl
        row.checked = false
        row.SetChecked = function(self, state)
            self.checked = state and true or false
            fill:SetShown(self.checked)
            if self.checked then
                box:SetBackdropBorderColor(0.15, 0.78, 0.95, 0.95)
            else
                box:SetBackdropBorderColor(0.32, 0.38, 0.44, 0.9)
            end
        end
        row:SetScript("OnClick", function(self)
            self:SetChecked(not self.checked)
        end)
        row:SetScript("OnEnter", function()
            lbl:SetTextColor(1, 0.9, 0.6)
            _G.GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
            _G.GameTooltip:SetText(cat.label, 1, 1, 1)
            _G.GameTooltip:AddLine(cat.desc, 0.78, 0.82, 0.86, true)
            _G.GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function()
            lbl:SetTextColor(0.92, 0.94, 0.96)
            _G.GameTooltip:Hide()
        end)

        f.checks[cat.key] = row
        y = y - 22
    end

    local function MakeActionBtn(text, w)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(w, 26)
        Azaath.SetBackdrop(b, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        b:SetBackdropColor(0.08, 0.11, 0.15, 0.95)
        b:SetBackdropBorderColor(c.gold[1] * 0.8, c.gold[2] * 0.8, c.gold[3] * 0.8, 0.85)
        local t = b:CreateFontString(nil, "OVERLAY")
        t:SetFont(media.fontBold, 11, "")
        t:SetPoint("CENTER")
        t:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
        t:SetText(text)
        b.txt = t
        b:SetScript("OnEnter", function() b:SetBackdropBorderColor(1, 0.9, 0.5, 1) end)
        b:SetScript("OnLeave", function() b:SetBackdropBorderColor(c.gold[1] * 0.8, c.gold[2] * 0.8, c.gold[3] * 0.8, 0.85) end)
        return b
    end

    local saveBtn = MakeActionBtn(Azaath.L("Salvar", "Save"), 110)
    saveBtn:SetPoint("BOTTOMRIGHT", -16, 14)
    local cancelBtn = MakeActionBtn(Azaath.L("Cancelar", "Cancel"), 96)
    f.saveBtn, f.cancelBtn = saveBtn, cancelBtn
    cancelBtn:SetPoint("RIGHT", saveBtn, "LEFT", -8, 0)
    cancelBtn:SetScript("OnClick", function() f:Hide() end)

    saveBtn:SetScript("OnClick", function()
        local filters = {}
        for k, row in pairs(f.checks) do
            if row.checked then filters[k] = true end
        end
        local name = nameBox:GetText()
        if f.editingTabId then
            C.UpdateTab(f.editingTabId, name, filters)
        else
            local created = C.CreateCustomTab(name, filters)
            if created and M.SelectTab then
                M:SelectTab(created.id)
            end
        end
        f:Hide()
    end)

    f:Hide()
    tabEditorFrame = f
    C.tabEditorFrame = f
    return f
end

function C.RefreshTabEditorLocale()
    local f = tabEditorFrame
    if not f then return end
    if f.nameLabel then f.nameLabel:SetText(Azaath.L("Nome da Aba:", "Tab Name:")) end
    if f.catLabel then f.catLabel:SetText(Azaath.L("Quais canais devem aparecer nesta aba:", "Channels to show in this tab:")) end
    if f.saveBtn and f.saveBtn.txt then f.saveBtn.txt:SetText(Azaath.L("Salvar", "Save")) end
    if f.cancelBtn and f.cancelBtn.txt then f.cancelBtn.txt:SetText(Azaath.L("Cancelar", "Cancel")) end
    for _, row in pairs(f.checks or {}) do
        if row.lbl and row.cat then row.lbl:SetText(row.cat.label) end
    end
    local existing = f.editingTabId and C.GetTabById(f.editingTabId) or nil
    if f.title then
        f.title:SetText(existing and (Azaath.L("CONFIGURAR ABA: ", "CONFIGURE TAB: ") .. existing.name:upper()) or Azaath.L("NOVA ABA DE CHAT", "NEW CHAT TAB"))
    end
end

function C.OpenTabEditor(tabId)
    local f = EnsureTabEditor()
    if C.SyncChatLocale then C.SyncChatLocale() end
    local existing = tabId and C.GetTabById(tabId) or nil
    f.editingTabId = existing and existing.id or nil
    C.RefreshTabEditorLocale()

    if existing then
        f.title:SetText(Azaath.L("CONFIGURAR ABA: ", "CONFIGURE TAB: ") .. existing.name:upper())
        f.nameBox:SetText(existing.name)
        if existing.isDefault then
            f.nameBox:Disable()
            f.nameBox:SetAlpha(0.6)
        else
            f.nameBox:Enable()
            f.nameBox:SetAlpha(1)
        end
        for k, row in pairs(f.checks) do
            row:SetChecked(existing.filters and existing.filters[k] == true)
        end
    else
        f.title:SetText(Azaath.L("NOVA ABA DE CHAT", "NEW CHAT TAB"))
        f.nameBox:Enable()
        f.nameBox:SetAlpha(1)
        f.nameBox:SetText("")
        for _, row in pairs(f.checks) do
            row:SetChecked(false)
        end
    end

    f:Show()
    f:Raise()
    if not existing then
        f.nameBox:SetFocus()
    end
end
