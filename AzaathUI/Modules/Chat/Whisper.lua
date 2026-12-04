--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Chat/Whisper.lua
    Sistema de Sussurros integrado ao Chat Azaath (inspirado no WhisperLink):
      * Aba dedicada "Sussurros" dentro da janela de chat, com lista de
        conversas à esquerda, bolhas de conversa (esquerda/direita) à direita,
        links clicáveis, Shift+clique para inserir itens, copiar mensagem,
        convite/amigo/ignorar e reconciliação de envio/falha.
      * Notificação discreta (visual + sonora) logo acima do chat quando chega
        um novo sussurro; clicar nela expande o chat, abre a aba Sussurros e
        leva direto à nova conversa.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local C = Azaath.ChatUI
local M = C.M

local _G = _G
local type, ipairs, pairs, pcall, tostring, tonumber, select =
    type, ipairs, pairs, pcall, tostring, tonumber, select
local math, string, table, time, date = math, string, table, time, date
local max, min = math.max, math.min

local W = {}
C.Whisper = W

W.activeKey = nil
W.toastDismissed = false
W.seenLineIDs = {}
W.bnetSessionIDs = {}
W.pendingProtected = {}
W.pendingLockdown = {}
W.pendingLockdownIDs = {}
W.confirmedAtByMsg = setmetatable({}, { __mode = "k" })

local MAX_MSG_HISTORY = 200
local URL_PREFIX = "azwhisperurl:"

--------------------------------------------------------------------------------
-- Helpers Gerais e Segurança contra Secret Values
--------------------------------------------------------------------------------
local function CanAccess(v)
    if v == nil then return true end
    if Azaath.IsSecret and Azaath.IsSecret(v) then return false end
    return true
end

local function SafeStr(v)
    if not CanAccess(v) or type(v) ~= "string" or v == "" then return nil end
    return v
end

local function StripRealm(name)
    if not SafeStr(name) then return nil end
    local base = name:match("^([^%-]+)") or name
    base = base:gsub("^%s+", ""):gsub("%s+$", "")
    return (base ~= "") and base or nil
end

local function PlayerSelfName()
    local n = _G.UnitName and _G.UnitName("player")
    if SafeStr(n) then return n end
    return Azaath.L("Você", "You")
end

local function IsChatLocked()
    if _G.C_ChatInfo and type(_G.C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(_G.C_ChatInfo.InChatMessagingLockdown)
        return ok and locked == true
    end
    return false
end

local function Clamp(v, lo, hi)
    v = tonumber(v) or 0
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function GetStore()
    local priv = Azaath.private or _G.AzaathUICharPrivateDB
    if type(priv) ~= "table" then
        priv = {}
        _G.AzaathUICharPrivateDB = priv
    end
    if type(priv.chatWhispers) ~= "table" then
        priv.chatWhispers = {}
    end
    return priv.chatWhispers
end

local function GetConv(key)
    if not key then return nil end
    return GetStore()[key]
end

--------------------------------------------------------------------------------
-- Links, URLs e Texto Legível
--------------------------------------------------------------------------------
local function HexEncode(s)
    return (tostring(s or ""):gsub(".", function(ch)
        return string.format("%02X", string.byte(ch))
    end))
end

local function HexDecode(s)
    return (tostring(s or ""):gsub("(%x%x)", function(h)
        return string.char(tonumber(h, 16))
    end))
end

local function ReadableText(text)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "")
    return (text:gsub("[\r\n]+", " "))
end

local function LinkifyPlain(segment)
    return (segment:gsub("(%S+)", function(tok)
        local lead, core, trail = tok:match("^([%(%[%{\"']*)(.-)([%)%]%}\"',%.!?;]*)$")
        if not core or core == "" then return tok end
        local low = core:lower()
        local isURL = low:match("^https?://") or low:match("^www%.")
        if not isURL then
            local host = core:match("^([^/%?#:]+)") or core
            local tld = host:match("%.([%a]+)$")
            isURL = tld and #tld >= 2 and host:match("^[%w_%-%.]+$") ~= nil
        end
        if not isURL then return tok end
        return string.format("%s|cff5db9ff|H%s%s|h%s|h|r%s",
            lead or "", URL_PREFIX, HexEncode(core), core, trail or "")
    end))
end

local function FormatBubbleText(text)
    text = tostring(text or "")
    if text == "" then return "" end
    local out, cursor = {}, 1
    while cursor <= #text do
        local s, e = text:find("|H.-|h.-|h", cursor)
        if not s then
            out[#out + 1] = LinkifyPlain(text:sub(cursor))
            break
        end
        local fs, fe = s, e
        if s - 10 >= cursor and text:sub(s - 10, s - 1):match("^|c%x%x%x%x%x%x%x%x$") then
            fs = s - 10
        end
        if text:sub(e + 1, e + 2) == "|r" then
            fe = e + 2
        end
        if fs > cursor then
            out[#out + 1] = LinkifyPlain(text:sub(cursor, fs - 1))
        end
        out[#out + 1] = text:sub(fs, fe)
        cursor = fe + 1
    end
    return table.concat(out)
end

--------------------------------------------------------------------------------
-- Dialogo de Cópia (Ctrl+C) e Novo Sussurro
--------------------------------------------------------------------------------
local newWhisperDlg

local function ShowCopyDialog(text, titleText)
    if not SafeStr(text) then return end
    if C.CopyTextToClipboardAndBox then
        C.CopyTextToClipboardAndBox(text, titleText)
    elseif C.OpenChatCopyBox then
        C.OpenChatCopyBox(text, titleText)
    end
end

local function OpenNewWhisperPrompt()
    if not newWhisperDlg then
        local c, media = Azaath.colors, Azaath.media
        local f = CreateFrame("Frame", "AzaathChatNewWhisperDialog", UIParent)
        f:SetSize(280, 112)
        f:SetPoint("CENTER", 0, 40)
        f:SetFrameStrata("DIALOG")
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
        f:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.9)
        table.insert(_G.UISpecialFrames, f:GetName())

        local t = f:CreateFontString(nil, "OVERLAY")
        t:SetFont(media.fontTitleB, 12, "")
        t:SetPoint("TOPLEFT", 12, -11)
        t:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
        t:SetText(Azaath.L("NOVO SUSSURRO", "NEW WHISPER"))
        f.title = t

        local eb = CreateFrame("EditBox", nil, f)
        eb:SetSize(256, 26)
        eb:SetPoint("TOPLEFT", 12, -36)
        eb:SetAutoFocus(false)
        eb:SetFont(media.font, 12, "")
        eb:SetTextColor(1, 1, 1)
        eb:SetTextInsets(8, 8, 0, 0)
        Azaath.SetBackdrop(eb, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        eb:SetBackdropColor(0.02, 0.03, 0.04, 1)
        eb:SetBackdropBorderColor(0.22, 0.28, 0.34, 0.9)
        f.eb = eb

        local function Submit()
            local name = StripRealm(eb:GetText() or "")
            if name then
                f:Hide()
                W.StartWoWConversation(name, true)
            end
        end
        eb:SetScript("OnEnterPressed", Submit)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)

        local okBtn = CreateFrame("Button", nil, f)
        okBtn:SetSize(88, 22)
        okBtn:SetPoint("BOTTOMRIGHT", -12, 10)
        Azaath.SetBackdrop(okBtn, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        okBtn:SetBackdropColor(0.08, 0.11, 0.15, 0.95)
        okBtn:SetBackdropBorderColor(c.gold[1] * 0.8, c.gold[2] * 0.8, c.gold[3] * 0.8, 0.85)
        local ot = okBtn:CreateFontString(nil, "OVERLAY")
        ot:SetFont(media.fontBold, 11, "")
        ot:SetPoint("CENTER")
        ot:SetText(Azaath.L("Abrir", "Open"))
        f.okText = ot
        okBtn:SetScript("OnClick", Submit)

        local cancelBtn = CreateFrame("Button", nil, f)
        cancelBtn:SetSize(80, 22)
        cancelBtn:SetPoint("RIGHT", okBtn, "LEFT", -8, 0)
        Azaath.SetBackdrop(cancelBtn, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        cancelBtn:SetBackdropColor(0.06, 0.08, 0.11, 0.95)
        cancelBtn:SetBackdropBorderColor(0.25, 0.30, 0.36, 0.85)
        local ct = cancelBtn:CreateFontString(nil, "OVERLAY")
        ct:SetFont(media.font, 11, "")
        ct:SetPoint("CENTER")
        ct:SetText(Azaath.L("Cancelar", "Cancel"))
        f.cancelText = ct
        cancelBtn:SetScript("OnClick", function() f:Hide() end)

        newWhisperDlg = f
    end
    if newWhisperDlg.title then newWhisperDlg.title:SetText(Azaath.L("NOVO SUSSURRO", "NEW WHISPER")) end
    if newWhisperDlg.okText then newWhisperDlg.okText:SetText(Azaath.L("Abrir", "Open")) end
    if newWhisperDlg.cancelText then newWhisperDlg.cancelText:SetText(Azaath.L("Cancelar", "Cancel")) end
    newWhisperDlg.eb:SetText("")
    newWhisperDlg:Show()
    newWhisperDlg:Raise()
    newWhisperDlg.eb:SetFocus()
end

--------------------------------------------------------------------------------
-- Lógica de Conversas, Mensagens e Envio
--------------------------------------------------------------------------------
local function GetBNetInfo(accountID)
    if not accountID or not _G.C_BattleNet or not _G.C_BattleNet.GetAccountInfoByID then return nil end
    local ok, info = pcall(_G.C_BattleNet.GetAccountInfoByID, accountID)
    if not ok or not info or not CanAccess(info) then return nil end
    if not SafeStr(info.battleTag) then return nil end
    return info
end

local function ResolveBNetSessionID(conv)
    if not conv or conv.kind ~= "BNET" or not conv.battleTag then return nil end
    if W.bnetSessionIDs[conv.key] then return W.bnetSessionIDs[conv.key] end
    if not _G.C_BattleNet or not _G.C_BattleNet.GetFriendAccountInfo or not _G.BNGetNumFriends then return nil end
    local ok, count = pcall(_G.BNGetNumFriends)
    if not ok or not count then return nil end
    for i = 1, count do
        local good, info = pcall(_G.C_BattleNet.GetFriendAccountInfo, i)
        if good and info and CanAccess(info) and SafeStr(info.battleTag) and CanAccess(info.bnetAccountID) then
            if info.battleTag:lower() == conv.battleTag:lower() then
                W.bnetSessionIDs[conv.key] = info.bnetAccountID
                return info.bnetAccountID
            end
        end
    end
    return nil
end

local function GetOrCreateConv(key, kind, target, displayName)
    local store = GetStore()
    local conv = store[key]
    if not conv then
        conv = {
            key = key,
            kind = kind,
            target = (kind == "WOW") and target or nil,
            battleTag = (kind == "BNET") and target or nil,
            displayName = displayName,
            unread = 0,
            lastAt = 0,
            messages = {},
        }
        store[key] = conv
    else
        conv.displayName = displayName or conv.displayName
        if kind == "WOW" and target then conv.target = target
        elseif kind == "BNET" and target then conv.battleTag = target end
    end
    return conv
end

local function IsViewingConv(key)
    return M.container and M.container:IsShown() and not M.isCollapsed
       and M.activeTabId == "whispers" and W.activeKey == key
end

function C.GetTotalUnreadWhispers()
    local total = 0
    for _, conv in pairs(GetStore()) do
        total = total + (tonumber(conv.unread) or 0)
    end
    return total
end

local function FindNewestUnreadKey()
    local bestKey, bestAt
    for key, conv in pairs(GetStore()) do
        if (tonumber(conv.unread) or 0) > 0 then
            local t = tonumber(conv.lastAt) or 0
            if not bestAt or t > bestAt then
                bestKey, bestAt = key, t
            end
        end
    end
    return bestKey
end

local WHISPER_SOUNDS = {
    { key = "ping",     pt = "Ping de Notificação (Padrão)", en = "Notification Ping (Default)", kit = "MAP_PING",                 fallback = 3175 },
    { key = "ready",    pt = "Sino Duplo (Ready Check)",     en = "Double Chime (Ready Check)",  kit = "READY_CHECK",              fallback = 8960 },
    { key = "bell",     pt = "Sino Dourado",                 en = "Golden Bell",                 kit = "IG_QUEST_LIST_COMPLETE",   fallback = 878  },
    { key = "tutorial", pt = "Chime Suave",                  en = "Soft Chime",                  kit = "TUTORIAL_POPUP",           fallback = 7355 },
    { key = "raid",     pt = "Alerta Forte",                 en = "Strong Alert",                kit = "RAID_WARNING",             fallback = 8959 },
    { key = "azaath",   pt = "Alerta Azaath (.ogg)",         en = "Azaath Alert (.ogg)",         file = "Rotation\\Alert.ogg" },
}
C.WHISPER_SOUNDS = WHISPER_SOUNDS
if C.SyncChatLocale then C.SyncChatLocale() end

local function PlayWhisperAlertSound(overrideKey)
    if not overrideKey and M.db and M.db.whisperSound == false then return end
    local key = overrideKey or (M.db and M.db.whisperSoundType) or "ping"
    local chosen = WHISPER_SOUNDS[1]
    for _, opt in ipairs(WHISPER_SOUNDS) do
        if opt.key == key then chosen = opt; break end
    end

    if chosen.file and type(_G.PlaySoundFile) == "function" then
        local ok = pcall(_G.PlaySoundFile, Azaath.media.path .. chosen.file, "Master")
        if ok then return end
    end

    local soundID = (chosen.kit and _G.SOUNDKIT and _G.SOUNDKIT[chosen.kit]) or chosen.fallback or 3175
    if _G.C_Sound and type(_G.C_Sound.PlaySound) == "function" then
        local ok = pcall(_G.C_Sound.PlaySound, soundID, "Master", false, false, nil, 1.0)
        if ok then return end
    end
    if type(_G.PlaySound) == "function" then
        pcall(_G.PlaySound, soundID, "Master")
    end
end
C.PlayWhisperAlertSound = PlayWhisperAlertSound

local function NotifyAll(convKey, incoming)
    if incoming then
        W.toastDismissed = false
    end
    if W.RefreshUI then W.RefreshUI(convKey, incoming) end
    if C.UpdateWhisperBadge then C.UpdateWhisperBadge() end
    if C.UpdateWhisperToast then C.UpdateWhisperToast(incoming) end
end

local function TrimMessages(conv)
    while #conv.messages > MAX_MSG_HISTORY do
        table.remove(conv.messages, 1)
    end
end

local function AddMessage(conv, direction, text, lineID, timestamp)
    if lineID and W.seenLineIDs[lineID] then return false end
    if lineID then W.seenLineIDs[lineID] = true end

    local now = tonumber(timestamp) or time()
    local prev = conv.messages and conv.messages[#conv.messages]
    if prev and prev.direction == direction and prev.text == text and math.abs(now - (prev.at or 0)) <= 2 then
        return false
    end

    local msg = {
        id = lineID,
        at = now,
        direction = direction,
        text = text,
        character = PlayerSelfName(),
    }
    conv.messages[#conv.messages + 1] = msg
    conv.lastAt = now

    if direction == "in" then
        if IsViewingConv(conv.key) then
            conv.unread = 0
        else
            conv.unread = (tonumber(conv.unread) or 0) + 1
        end
    end

    TrimMessages(conv)
    NotifyAll(conv.key, direction == "in")
    return msg
end

local function NormalizeEcho(text)
    if type(text) ~= "string" then return nil end
    return ReadableText(text):gsub("^%s+", ""):gsub("%s+$", "")
end

local function FindPendingOutgoing(conv, text)
    if not conv or not conv.messages then return nil end
    if text == nil then
        for i = #conv.messages, 1, -1 do
            local m = conv.messages[i]
            if m.direction == "out" and m.status == "pending" then return m end
        end
        return nil
    end
    local now = time()
    local normText, normMatch
    for i = 1, #conv.messages do
        local m = conv.messages[i]
        if m.direction == "out" and m.status == "pending" and now - (m.at or 0) <= 15 then
            if m.text == text then return m end
            normText = normText or NormalizeEcho(text)
            if not normMatch and NormalizeEcho(m.text) == normText then
                normMatch = m
            end
        end
    end
    return normMatch
end

local function FindJustConfirmed(conv, text)
    local now = _G.GetTime and _G.GetTime() or time()
    local norm = NormalizeEcho(text)
    for i = #conv.messages, max(1, #conv.messages - 5), -1 do
        local m = conv.messages[i]
        local ts = W.confirmedAtByMsg[m]
        if m.direction == "out" and m.status == "sent" and ts and (now - ts) >= 0 and (now - ts) < 1.0
           and NormalizeEcho(m.text) == norm then
            return m
        end
    end
    return nil
end

local function AttemptOutgoing(conv, msg)
    if not conv or not msg then return false end
    msg.status = "pending"
    msg.failure = nil
    msg.at = time()
    conv.lastAt = msg.at
    NotifyAll(conv.key, false)

    if conv.kind == "BNET" then
        local accID = ResolveBNetSessionID(conv)
        if not accID or not _G.C_BattleNet or not _G.C_BattleNet.SendWhisper then
            msg.status = "failed"; msg.failure = "offline"
            NotifyAll(conv.key, false)
            return true
        end
        local ok, res = pcall(_G.C_BattleNet.SendWhisper, accID, msg.text)
        if not ok or res == false then
            msg.status = "failed"; msg.failure = "send_failed"
            NotifyAll(conv.key, false)
        end
        return true
    end

    if not conv.target or not _G.C_ChatInfo or not _G.C_ChatInfo.SendChatMessage then
        msg.status = "failed"; msg.failure = "send_failed"
        NotifyAll(conv.key, false)
        return true
    end
    local ok = pcall(_G.C_ChatInfo.SendChatMessage, msg.text, "WHISPER", nil, conv.target)
    if not ok then
        msg.status = "failed"; msg.failure = "send_failed"
        NotifyAll(conv.key, false)
    end
    return true
end

function W.SendText(conv, text)
    if not conv or not SafeStr(text) then return false end
    local msg = {
        at = time(),
        direction = "out",
        text = text,
        character = PlayerSelfName(),
        status = "pending",
    }
    conv.messages[#conv.messages + 1] = msg
    conv.lastAt = msg.at
    TrimMessages(conv)
    return AttemptOutgoing(conv, msg)
end

function W.StartWoWConversation(name, focusInput)
    local base = StripRealm(name)
    if not base then return false end
    local key = "wow:" .. base:lower()
    GetOrCreateConv(key, "WOW", base, base)
    if M.isCollapsed and M.ToggleCollapse then M:ToggleCollapse() end
    if M.SelectTab then M:SelectTab("whispers") end
    W.SelectConversation(key, focusInput ~= false)
    return true
end

local function ShouldMuteBlacklist(name)
    local base = StripRealm(name)
    if not base then return false end
    if type(_G.BlacklistForever_ShouldMuteChat) == "function" then
        local ok, muted = pcall(_G.BlacklistForever_ShouldMuteChat, base)
        return ok and muted == true
    end
    return false
end

local function ProcessEvent(event, text, playerName, lineID, guid, bnSenderID, allowQueue, opts)
    local incoming = (event == "CHAT_MSG_WHISPER" or event == "CHAT_MSG_BN_WHISPER")
    local isBNet = (event == "CHAT_MSG_BN_WHISPER" or event == "CHAT_MSG_BN_WHISPER_INFORM")

    if incoming and IsChatLocked() then
        if lineID and CanAccess(lineID) and not W.pendingLockdownIDs[lineID] then
            W.pendingLockdownIDs[lineID] = true
            W.pendingLockdown[#W.pendingLockdown + 1] = { event = event, lineID = lineID, at = time() }
        end
        return false
    end

    if not CanAccess(text) then return false end
    if isBNet and not CanAccess(bnSenderID) then return false end
    if not isBNet and not CanAccess(playerName) then return false end
    if incoming and not isBNet and ShouldMuteBlacklist(playerName) then return true end

    local key, kind, target, displayName
    if isBNet then
        local info = GetBNetInfo(bnSenderID)
        if not info then
            if allowQueue then
                W.pendingProtected[#W.pendingProtected + 1] = {
                    event = event, text = text, playerName = playerName,
                    lineID = lineID, guid = guid, bnSenderID = bnSenderID,
                }
            end
            return false
        end
        key = "bn:" .. info.battleTag:lower()
        W.bnetSessionIDs[key] = bnSenderID
        kind, target, displayName = "BNET", info.battleTag, info.battleTag
    else
        local base = StripRealm(playerName)
        if not base then return false end
        key = "wow:" .. base:lower()
        kind, target, displayName = "WOW", base, base
    end

    local conv = GetOrCreateConv(key, kind, target, displayName)
    if not isBNet and SafeStr(guid) then
        conv.guid = guid
    end

    if not incoming then
        if lineID and W.seenLineIDs[lineID] then return true end
        local pending = FindPendingOutgoing(conv, text)
        if pending then
            pending.status = "sent"
            pending.failure = nil
            W.confirmedAtByMsg[pending] = _G.GetTime and _G.GetTime() or time()
            if lineID then pending.id = lineID; W.seenLineIDs[lineID] = true end
            NotifyAll(conv.key, false)
            return true
        end
        if FindJustConfirmed(conv, text) then
            if lineID then W.seenLineIDs[lineID] = true end
            return true
        end
    end

    opts = opts or {}
    local added = AddMessage(conv, incoming and "in" or "out", text, lineID, opts.timestamp)
    if added and incoming and not opts.suppressAlerts then
        if not IsViewingConv(conv.key) then
            PlayWhisperAlertSound()
        end
    end
    return true
end

--------------------------------------------------------------------------------
-- UI da Aba Sussurros (Lista à esquerda + Bolhas à direita)
--------------------------------------------------------------------------------
local ui = {
    convRows = {},
    msgBlocks = {},
}
W.ui = ui

local function FormatRelTime(ts)
    if not ts or ts <= 0 then return "" end
    local el = max(0, time() - ts)
    if el < 60 then return "agora"
    elseif el < 3600 then return math.floor(el / 60) .. "m"
    elseif el < 86400 then return math.floor(el / 3600) .. "h"
    else
        local yest = date("%Y%m%d", time() - 86400)
        if date("%Y%m%d", ts) == yest then return "Ontem" end
        return date("%d/%m", ts)
    end
end

local function ConvDisplayName(conv)
    if not conv then return "" end
    local n = conv.displayName or conv.target or "?"
    if conv.kind == "BNET" then
        local short = tostring(n):match("^([^#]+)#")
        if short and short ~= "" then return short end
    end
    return n
end

local function ConvNameColor(conv)
    if not conv then return 0.92, 0.82, 0.45 end
    if conv.kind == "BNET" then return 0.36, 0.72, 1.0 end
    if C.GetPlayerInfo then
        local pInfo = C.GetPlayerInfo(conv.target or conv.displayName, conv.guid)
        if pInfo and pInfo.classToken and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[pInfo.classToken] then
            local cc = _G.RAID_CLASS_COLORS[pInfo.classToken]
            return cc.r, cc.g, cc.b
        end
    end
    if C.GetRelationshipType then
        local rel = C.GetRelationshipType(conv.target or conv.displayName, conv.guid)
        if rel == "GUILD" then return 0.35, 0.90, 0.45 end
    end
    return 1.0, 0.82, 0.35
end

local function UpdateScrollBar(sf)
    if not sf or not sf.azTrack or not sf.azThumb then return end
    local vh = max(1, sf:GetHeight() or 1)
    local ch = max(1, sf.azContentH or 1)
    local maxS = max(0, ch - vh)
    sf.azMaxScroll = maxS
    local show = maxS > 0.5
    sf.azTrack:SetShown(show)
    sf.azThumb:SetShown(show)

    local child = sf:GetScrollChild()
    local vw = sf:GetWidth() or 0
    if child and vw > 0 then
        child:SetWidth(max(1, vw - (show and 8 or 2)))
    end
    if not show then
        sf:SetVerticalScroll(0)
        return
    end
    local cur = Clamp(sf:GetVerticalScroll(), 0, maxS)
    sf:SetVerticalScroll(cur)
    local trackH = max(1, vh - 4)
    local thumbH = max(20, min(trackH, trackH * vh / ch))
    local off = (trackH - thumbH) * (cur / maxS)
    sf.azThumb:SetHeight(thumbH)
    sf.azThumb:ClearAllPoints()
    sf.azThumb:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -2, -2 - off)
end

local function CreateSlimScroll(parent)
    local media, c = Azaath.media, Azaath.colors
    local sf = CreateFrame("ScrollFrame", nil, parent)
    if sf.SetClipsChildren then sf:SetClipsChildren(true) end
    sf:EnableMouse(true)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local maxS = self.azMaxScroll or 0
        if maxS <= 0 then return end
        local cur = self:GetVerticalScroll() or 0
        self:SetVerticalScroll(Clamp(cur - delta * 42, 0, maxS))
        UpdateScrollBar(self)
    end)
    sf:SetScript("OnVerticalScroll", function(self) UpdateScrollBar(self) end)
    sf:SetScript("OnSizeChanged", function(self)
        if _G.C_Timer and _G.C_Timer.After then
            _G.C_Timer.After(0, function() UpdateScrollBar(self) end)
        end
    end)

    local track = sf:CreateTexture(nil, "ARTWORK")
    track:SetWidth(2)
    track:SetPoint("TOPRIGHT", -3, -2)
    track:SetPoint("BOTTOMRIGHT", -3, 2)
    track:SetTexture(media.blank)
    track:SetVertexColor(0.15, 0.20, 0.26, 0.5)
    track:Hide()
    sf.azTrack = track

    local thumb = sf:CreateTexture(nil, "OVERLAY")
    thumb:SetWidth(3)
    thumb:SetHeight(24)
    thumb:SetTexture(media.blank)
    thumb:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.75)
    thumb:Hide()
    sf.azThumb = thumb

    local child = CreateFrame("Frame", nil, sf)
    child:SetWidth(100)
    child:SetHeight(1)
    sf:SetScrollChild(child)
    sf.azChild = child
    sf.azContentH = 1
    return sf
end

local function EnsureConvRow(idx)
    if ui.convRows[idx] then return ui.convRows[idx] end
    local media = Azaath.media
    local row = CreateFrame("Button", nil, ui.convScroll.azChild)
    row:SetHeight(38)

    local selBg = row:CreateTexture(nil, "BACKGROUND")
    selBg:SetAllPoints()
    selBg:SetTexture(media.blank)
    selBg:SetVertexColor(0.16, 0.45, 0.62, 0.22)
    selBg:Hide()
    row.selBg = selBg

    local div = row:CreateTexture(nil, "BORDER")
    div:SetHeight(1)
    div:SetPoint("BOTTOMLEFT", 4, 0)
    div:SetPoint("BOTTOMRIGHT", -4, 0)
    div:SetTexture(media.blank)
    div:SetVertexColor(0.14, 0.18, 0.24, 0.55)

    row.name = row:CreateFontString(nil, "OVERLAY")
    row.name:SetFont(media.fontBold, 11, "")
    row.name:SetPoint("TOPLEFT", 6, -5)
    row.name:SetPoint("TOPRIGHT", -30, -5)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)

    row.time = row:CreateFontString(nil, "OVERLAY")
    row.time:SetFont(media.font, 9, "")
    row.time:SetPoint("TOPRIGHT", -6, -6)
    row.time:SetTextColor(0.50, 0.56, 0.64)

    row.preview = row:CreateFontString(nil, "OVERLAY")
    row.preview:SetFont(media.font, 10, "")
    row.preview:SetPoint("TOPLEFT", 6, -20)
    row.preview:SetPoint("TOPRIGHT", -28, -20)
    row.preview:SetJustifyH("LEFT")
    row.preview:SetWordWrap(false)
    row.preview:SetTextColor(0.62, 0.67, 0.74)

    row.badge = CreateFrame("Frame", nil, row)
    row.badge:SetSize(16, 13)
    row.badge:SetPoint("BOTTOMRIGHT", -18, 4)
    Azaath.SetBackdrop(row.badge, { bgFile = media.blank })
    row.badge:SetBackdropColor(0.75, 0.18, 0.45, 0.95)
    row.badgeTxt = row.badge:CreateFontString(nil, "OVERLAY")
    row.badgeTxt:SetFont(media.fontBold, 9, "")
    row.badgeTxt:SetPoint("CENTER")
    row.badgeTxt:SetTextColor(1, 1, 1)
    row.badge:Hide()

    local del = CreateFrame("Button", nil, row)
    del:SetSize(13, 13)
    del:SetPoint("BOTTOMRIGHT", -4, 4)
    local dt = del:CreateFontString(nil, "OVERLAY")
    dt:SetFont(media.fontBold, 11, "")
    dt:SetPoint("CENTER")
    dt:SetText("×")
    dt:SetTextColor(0.50, 0.54, 0.60)
    del:SetScript("OnEnter", function() dt:SetTextColor(1, 0.4, 0.4) end)
    del:SetScript("OnLeave", function() dt:SetTextColor(0.50, 0.54, 0.60) end)
    del:SetScript("OnClick", function()
        local key = row.convKey
        if key then
            GetStore()[key] = nil
            if W.activeKey == key then W.activeKey = nil end
            NotifyAll(nil, false)
        end
    end)
    row.del = del

    row:SetScript("OnEnter", function(self)
        if not self.isSel then
            self.selBg:SetVertexColor(0.25, 0.30, 0.38, 0.18)
            self.selBg:Show()
        end
    end)
    row:SetScript("OnLeave", function(self)
        if not self.isSel then
            self.selBg:Hide()
        else
            self.selBg:SetVertexColor(0.16, 0.45, 0.62, 0.24)
        end
    end)
    row:SetScript("OnClick", function(self)
        W.SelectConversation(self.convKey, false)
    end)

    ui.convRows[idx] = row
    return row
end

local function EnsureMsgBlock(idx)
    if ui.msgBlocks[idx] then return ui.msgBlocks[idx] end
    local media = Azaath.media
    local block = CreateFrame("Frame", nil, ui.msgScroll.azChild)

    block.meta = block:CreateFontString(nil, "OVERLAY")
    block.meta:SetFont(media.font, 10, "")
    block.meta:SetWordWrap(false)

    local bubble = CreateFrame("Frame", nil, block)
    Azaath.SetBackdrop(bubble, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    bubble:EnableMouse(true)
    if bubble.SetHyperlinksEnabled then
        bubble:SetHyperlinksEnabled(true)
        bubble:SetScript("OnHyperlinkClick", function(self, link, text, button)
            if type(link) ~= "string" then return end
            if link:sub(1, #URL_PREFIX) == URL_PREFIX then
                ShowCopyDialog(HexDecode(link:sub(#URL_PREFIX + 1)), "LINK EXTERNO")
                return
            end
            if _G.SetItemRef then pcall(_G.SetItemRef, link, text, button, self) end
        end)
        bubble:SetScript("OnHyperlinkEnter", function(self, link)
            if type(link) ~= "string" then return end
            if link:sub(1, #URL_PREFIX) == URL_PREFIX then
                _G.GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
                _G.GameTooltip:SetText(Azaath.L("Clique para copiar link", "Click to copy link"), 1, 0.85, 0.4)
                _G.GameTooltip:AddLine(HexDecode(link:sub(#URL_PREFIX + 1)), 0.7, 0.85, 1, true)
                _G.GameTooltip:Show()
                return
            end
            if M.ShowHyperlinkTooltip then M:ShowHyperlinkTooltip(self, link) end
        end)
        bubble:SetScript("OnHyperlinkLeave", function(self)
            if M.HideHyperlinkTooltip then M:HideHyperlinkTooltip(self) else _G.GameTooltip:Hide() end
        end)
    end
    bubble:EnableMouseWheel(true)
    bubble:SetScript("OnMouseWheel", function(_, delta)
        ui.msgScroll:GetScript("OnMouseWheel")(ui.msgScroll, delta)
    end)
    block.bubble = bubble

    block.body = bubble:CreateFontString(nil, "OVERLAY")
    block.body:SetFont(media.font, 12, "")
    block.body:SetJustifyH("LEFT")
    block.body:SetJustifyV("TOP")
    block.body:SetWordWrap(true)

    local copyBtn = CreateFrame("Button", nil, block)
    copyBtn:SetSize(14, 14)
    local ct = copyBtn:CreateFontString(nil, "OVERLAY")
    ct:SetFont(media.fontBold, 9, "")
    ct:SetPoint("CENTER")
    ct:SetText("C")
    ct:SetTextColor(0.65, 0.72, 0.80)
    copyBtn:SetScript("OnEnter", function(self)
        ct:SetTextColor(1, 0.88, 0.45)
        _G.GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        _G.GameTooltip:SetText(Azaath.L("Copiar mensagem", "Copy message"))
        _G.GameTooltip:Show()
    end)
    copyBtn:SetScript("OnLeave", function()
        ct:SetTextColor(0.65, 0.72, 0.80)
        _G.GameTooltip:Hide()
    end)
    copyBtn:SetScript("OnClick", function(self)
        if self.rawText then ShowCopyDialog(self.rawText, Azaath.L("COPIAR MENSAGEM", "COPY MESSAGE")) end
    end)
    copyBtn:Hide()
    block.copyBtn = copyBtn

    bubble:SetScript("OnEnter", function() if copyBtn.rawText then copyBtn:Show() end end)
    bubble:SetScript("OnLeave", function()
        if _G.C_Timer and _G.C_Timer.After then
            _G.C_Timer.After(0, function()
                if not bubble:IsMouseOver() and not copyBtn:IsMouseOver() then copyBtn:Hide() end
            end)
        else
            copyBtn:Hide()
        end
    end)

    block.status = block:CreateFontString(nil, "OVERLAY")
    block.status:SetFont(media.font, 10, "")
    block.status:SetTextColor(1.0, 0.40, 0.35)
    block.status:Hide()

    local retryBtn = CreateFrame("Button", nil, block)
    retryBtn:SetSize(56, 14)
    local rt = retryBtn:CreateFontString(nil, "OVERLAY")
    rt:SetFont(media.fontBold, 10, "")
    rt:SetPoint("RIGHT")
    rt:SetText(Azaath.L("Reenviar", "Retry"))
    block.retryText = rt
    rt:SetTextColor(1.0, 0.82, 0.35)
    retryBtn:SetScript("OnClick", function(self)
        if self.conv and self.msg then AttemptOutgoing(self.conv, self.msg) end
    end)
    retryBtn:Hide()
    block.retryBtn = retryBtn

    ui.msgBlocks[idx] = block
    return block
end

local function SortedConversations()
    local list = {}
    for _, conv in pairs(GetStore()) do
        list[#list + 1] = conv
    end
    table.sort(list, function(a, b)
        if (a.lastAt or 0) == (b.lastAt or 0) then
            return (a.displayName or "") < (b.displayName or "")
        end
        return (a.lastAt or 0) > (b.lastAt or 0)
    end)
    return list
end

local function RefreshHeader(conv)
    if not ui.hdrName then return end
    if not conv then
        ui.hdrName:SetText(Azaath.L("Selecione uma conversa", "Select a conversation"))
        ui.hdrName:SetTextColor(0.65, 0.70, 0.78)
        ui.hdrSub:SetText(Azaath.L("Clique em + para iniciar um sussurro", "Click + to start a whisper"))
        ui.hdrActionBar:Hide()
        ui.input:Disable()
        ui.sendBtn:Disable()
        return
    end

    local nr, ng, nb = ConvNameColor(conv)
    local prefix = ""
    if conv.kind == "WOW" and C.GetPlayerInfo then
        local pInfo = C.GetPlayerInfo(conv.target or conv.displayName, conv.guid)
        if pInfo then
            if pInfo.classToken and C.GetClassIconMarkup then
                local ic = C.GetClassIconMarkup(pInfo.classToken, 13)
                if ic then prefix = ic .. " " end
            end
            if pInfo.level and pInfo.level > 0 then
                prefix = prefix .. "|cffcbd5e1" .. pInfo.level .. "|r "
            end
        end
    end

    ui.hdrName:SetText(prefix .. ConvDisplayName(conv))
    ui.hdrName:SetTextColor(nr, ng, nb)

    local sub = (conv.kind == "BNET") and "Battle.net" or Azaath.L("Sussurro WoW", "WoW Whisper")
    if conv.kind == "WOW" and C.GetPlayerInfo then
        local pInfo = C.GetPlayerInfo(conv.target or conv.displayName, conv.guid)
        if pInfo and pInfo.className then
            sub = sub .. " · " .. pInfo.className
        end
    end
    ui.hdrSub:SetText(sub)
    ui.hdrActionBar:Show()
    ui.hdrInvite:SetShown(true)
    ui.hdrFriend:SetShown(conv.kind == "WOW")
    ui.hdrIgnore:SetShown(conv.kind == "WOW")
    ui.input:Enable()
    ui.sendBtn:Enable()
end

local function LayoutMsgBlock(block, msg, conv, y)
    local childW = max(160, ui.msgScroll.azChild:GetWidth() or 250)
    local usable = max(120, childW - 14)
    local maxBubbleW = max(64, math.floor(usable * 0.80))
    local maxTextW = max(40, maxBubbleW - 16)

    local out = (msg.direction == "out")
    local disp = FormatBubbleText(msg.text or "")
    local fontSz = max(11, (M.db and M.db.fontSize or 13) - 1)
    block.body:SetFont(Azaath.media.font, fontSz, "")
    block.body:SetWidth(maxTextW)
    block.body:SetText(disp)

    local rawW = block.body:GetStringWidth() or maxTextW
    local txtW = Clamp(rawW, 32, maxTextW)
    block.body:SetWidth(txtW)
    local txtH = max(14, block.body:GetStringHeight() or 14)

    local bubW = txtW + 16
    local bubH = txtH + 10
    local topOff = 14

    block:ClearAllPoints()
    block:SetPoint("TOPLEFT", 0, -y)
    block:SetPoint("TOPRIGHT", 0, -y)

    block.meta:ClearAllPoints()
    block.bubble:ClearAllPoints()
    block.copyBtn:ClearAllPoints()

    if out then
        block.bubble:SetPoint("TOPRIGHT", block, "TOPRIGHT", -6, -topOff)
        block.bubble:SetBackdropColor(0.08, 0.16, 0.22, 0.94)
        block.bubble:SetBackdropBorderColor(0.22, 0.46, 0.60, 0.85)
        block.body:SetTextColor(0.95, 0.98, 1.0)
        block.meta:SetPoint("TOPRIGHT", block.bubble, "TOPRIGHT", 0, topOff - 1)
        block.meta:SetJustifyH("RIGHT")
        block.meta:SetText(string.format("|cff64748b%s|r  " .. Azaath.L("Você", "You"), date("%H:%M", msg.at or time())))
        block.meta:SetTextColor(0.90, 0.78, 0.44)
        block.copyBtn:SetPoint("TOPRIGHT", block.bubble, "TOPLEFT", -3, -2)
    else
        block.bubble:SetPoint("TOPLEFT", block, "TOPLEFT", 6, -topOff)
        block.bubble:SetBackdropColor(0.10, 0.11, 0.15, 0.95)
        block.bubble:SetBackdropBorderColor(0.24, 0.28, 0.36, 0.85)
        block.body:SetTextColor(0.94, 0.95, 0.97)
        block.meta:SetPoint("TOPLEFT", block.bubble, "TOPLEFT", 0, topOff - 1)
        block.meta:SetJustifyH("LEFT")
        local nr, ng, nb = ConvNameColor(conv)
        block.meta:SetText(string.format("%s  |cff64748b%s|r", ConvDisplayName(conv), date("%H:%M", msg.at or time())))
        block.meta:SetTextColor(nr, ng, nb)
        block.copyBtn:SetPoint("TOPLEFT", block.bubble, "TOPRIGHT", 3, -2)
    end

    block.bubble:SetSize(bubW, bubH)
    block.body:ClearAllPoints()
    block.body:SetPoint("TOPLEFT", block.bubble, "TOPLEFT", 8, -5)
    block.copyBtn.rawText = msg.text

    local statusH = 0
    if out and msg.status == "failed" then
        block.status:SetText(msg.failure == "offline" and Azaath.L("Offline", "Offline") or (msg.failure == "ignored" and Azaath.L("Ignorado", "Ignored") or Azaath.L("Falhou", "Failed")))
        block.status:ClearAllPoints()
        block.status:SetPoint("TOPRIGHT", block.bubble, "BOTTOMRIGHT", -60, -2)
        block.status:Show()
        block.retryBtn:ClearAllPoints()
        block.retryBtn:SetPoint("TOPRIGHT", block.bubble, "BOTTOMRIGHT", 0, -1)
        block.retryBtn.conv = conv
        block.retryBtn.msg = msg
        block.retryBtn:Show()
        statusH = 16
    else
        block.status:Hide()
        block.retryBtn:Hide()
    end

    local totalH = topOff + bubH + statusH
    block:SetHeight(totalH)
    return y + totalH + 5
end

local function RefreshConversations()
    if not ui.root then return end
    local list = SortedConversations()
    local y = 0
    for i = 1, #list do
        local conv = list[i]
        local row = EnsureConvRow(i)
        row.convKey = conv.key
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 0, -y)
        row:SetPoint("TOPRIGHT", 0, -y)
        y = y + 38

        local nr, ng, nb = ConvNameColor(conv)
        row.name:SetText(ConvDisplayName(conv))
        row.name:SetTextColor(nr, ng, nb)
        row.time:SetText(FormatRelTime(conv.lastAt))

        local last = conv.messages[#conv.messages]
        row.preview:SetText(last and ReadableText(last.text) or "")

        local unread = tonumber(conv.unread) or 0
        if unread > 0 then
            row.badgeTxt:SetText(unread > 9 and "9+" or tostring(unread))
            row.badge:Show()
        else
            row.badge:Hide()
        end

        row.isSel = (W.activeKey == conv.key)
        row.selBg:SetShown(row.isSel)
        if row.isSel then
            row.selBg:SetVertexColor(0.16, 0.45, 0.62, 0.24)
        end
        row:Show()
    end
    for i = #list + 1, #ui.convRows do
        ui.convRows[i]:Hide()
    end
    ui.convScroll.azContentH = max(1, y)
    ui.convScroll.azChild:SetHeight(ui.convScroll.azContentH)
    UpdateScrollBar(ui.convScroll)
    ui.emptyLeft:SetShown(#list == 0)
end

local function RefreshMessages()
    if not ui.root then return end
    local conv = GetConv(W.activeKey)
    RefreshHeader(conv)

    if not conv then
        if ui.comp then ui.comp:Hide() end
        if ui.msgScroll and ui.hdr and ui.rightPane then
            ui.msgScroll:ClearAllPoints()
            ui.msgScroll:SetPoint("TOPLEFT", ui.hdr, "BOTTOMLEFT", 0, -4)
            ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.rightPane, "BOTTOMRIGHT", 0, 2)
        end
        for _, b in ipairs(ui.msgBlocks) do b:Hide() end
        ui.emptyRight:Show()
        ui.msgScroll.azContentH = 1
        UpdateScrollBar(ui.msgScroll)
        return
    end

    if ui.comp then
        ui.comp:Show()
        if ui.msgScroll and ui.hdr then
            ui.msgScroll:ClearAllPoints()
            ui.msgScroll:SetPoint("TOPLEFT", ui.hdr, "BOTTOMLEFT", 0, -4)
            ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.comp, "TOPRIGHT", 0, 4)
        end
    end

    ui.emptyRight:Hide()
    local y = 4
    local msgs = conv.messages or {}
    for i = 1, #msgs do
        local block = EnsureMsgBlock(i)
        y = LayoutMsgBlock(block, msgs[i], conv, y)
        block:Show()
    end
    for i = #msgs + 1, #ui.msgBlocks do
        ui.msgBlocks[i]:Hide()
    end

    ui.msgScroll.azContentH = max(1, y + 4)
    ui.msgScroll.azChild:SetHeight(ui.msgScroll.azContentH)
    UpdateScrollBar(ui.msgScroll)

    if _G.C_Timer and _G.C_Timer.After then
        _G.C_Timer.After(0, function()
            if not ui.root or not ui.root:IsShown() then return end
            local c2 = GetConv(W.activeKey)
            if c2 ~= conv then return end
            local y2 = 4
            for i = 1, #msgs do
                if ui.msgBlocks[i] and ui.msgBlocks[i]:IsShown() then
                    y2 = LayoutMsgBlock(ui.msgBlocks[i], msgs[i], conv, y2)
                end
            end
            ui.msgScroll.azContentH = max(1, y2 + 4)
            ui.msgScroll.azChild:SetHeight(ui.msgScroll.azContentH)
            UpdateScrollBar(ui.msgScroll)
            ui.msgScroll:SetVerticalScroll(ui.msgScroll.azMaxScroll or 0)
            UpdateScrollBar(ui.msgScroll)
        end)
    end
end

function W.RefreshUI(convKey, incoming)
    if not ui.root then return end
    RefreshConversations()
    if GetConv(W.activeKey) then
        RefreshMessages()
    elseif convKey and GetConv(convKey) and M.activeTabId == "whispers" and incoming then
        W.SelectConversation(convKey, false)
    else
        RefreshMessages()
    end
end

function W.SelectConversation(key, focusInput)
    if key and not GetConv(key) then return end
    W.activeKey = key
    local conv = GetConv(key)
    if conv and (conv.unread or 0) > 0 then
        conv.unread = 0
    end
    RefreshConversations()
    RefreshMessages()
    if C.UpdateWhisperBadge then C.UpdateWhisperBadge() end
    if C.UpdateWhisperToast then C.UpdateWhisperToast() end

    if key and focusInput then
        if C.OpenWhisperComposer then C.OpenWhisperComposer() end
    elseif C.CloseWhisperComposer then
        C.CloseWhisperComposer()
    end
end

function C.CreateWhisperView(parentContainer)
    if ui.root then return ui.root end
    local c, media = Azaath.colors, Azaath.media

    local root = CreateFrame("Frame", nil, parentContainer)
    root:SetPoint("TOPLEFT", parentContainer, "TOPLEFT", 4, -32)
    root:SetPoint("BOTTOMRIGHT", parentContainer, "BOTTOMRIGHT", -4, 4)
    root:SetFrameLevel(parentContainer:GetFrameLevel() + 12)
    ui.root = root

    -- Painel Esquerdo: Lista de Conversas
    local left = CreateFrame("Frame", nil, root)
    left:SetPoint("TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", 0, 0)
    left:SetWidth(136)
    ui.leftPane = left

    local leftHdr = CreateFrame("Frame", nil, left)
    leftHdr:SetPoint("TOPLEFT", 0, 0)
    leftHdr:SetPoint("TOPRIGHT", 0, 0)
    leftHdr:SetHeight(24)

    local leftTitle = leftHdr:CreateFontString(nil, "OVERLAY")
    leftTitle:SetFont(media.fontTitleB, 10, "")
    leftTitle:SetPoint("LEFT", 6, 0)
    leftTitle:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
    leftTitle:SetText(Azaath.L("CONVERSAS", "CONVERSATIONS"))
    ui.leftTitle = leftTitle

    local newBtn = CreateFrame("Button", nil, leftHdr)
    newBtn:SetSize(18, 18)
    newBtn:SetPoint("RIGHT", -4, 0)
    Azaath.SetBackdrop(newBtn, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    newBtn:SetBackdropColor(0.08, 0.10, 0.14, 0.9)
    newBtn:SetBackdropBorderColor(c.gold[1] * 0.8, c.gold[2] * 0.8, c.gold[3] * 0.8, 0.8)
    local nt = newBtn:CreateFontString(nil, "OVERLAY")
    nt:SetFont(media.fontBold, 12, "")
    nt:SetPoint("CENTER", 0, 1)
    nt:SetText("+")
    nt:SetTextColor(c.gold[1], c.gold[2], c.gold[3])
    newBtn:SetScript("OnClick", OpenNewWhisperPrompt)
    newBtn:SetScript("OnEnter", function(self)
        _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
        _G.GameTooltip:SetText(Azaath.L("Novo Sussurro", "New Whisper"))
        _G.GameTooltip:Show()
    end)
    newBtn:SetScript("OnLeave", function() _G.GameTooltip:Hide() end)

    local leftRule = left:CreateTexture(nil, "BORDER")
    leftRule:SetHeight(1)
    leftRule:SetPoint("TOPLEFT", leftHdr, "BOTTOMLEFT", 2, 0)
    leftRule:SetPoint("TOPRIGHT", leftHdr, "BOTTOMRIGHT", -2, 0)
    leftRule:SetTexture(media.blank)
    leftRule:SetVertexColor(0.18, 0.22, 0.28, 0.8)

    ui.convScroll = CreateSlimScroll(left)
    ui.convScroll:SetPoint("TOPLEFT", 0, -26)
    ui.convScroll:SetPoint("BOTTOMRIGHT", 0, 2)

    local emptyLeft = left:CreateFontString(nil, "OVERLAY")
    emptyLeft:SetFont(media.font, 11, "")
    emptyLeft:SetPoint("CENTER", 0, 0)
    emptyLeft:SetWidth(120)
    emptyLeft:SetTextColor(0.45, 0.50, 0.58)
    emptyLeft:SetText(Azaath.L("Sem sussurros", "No whispers"))
    ui.emptyLeft = emptyLeft

    local vDiv = root:CreateTexture(nil, "BORDER")
    vDiv:SetWidth(1)
    vDiv:SetPoint("TOPLEFT", left, "TOPRIGHT", 2, -2)
    vDiv:SetPoint("BOTTOMLEFT", left, "BOTTOMRIGHT", 2, 2)
    vDiv:SetTexture(media.blank)
    vDiv:SetVertexColor(0.16, 0.21, 0.28, 0.9)

    -- Painel Direito: Conversa Ativa
    local right = CreateFrame("Frame", nil, root)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 5, 0)
    right:SetPoint("BOTTOMRIGHT", 0, 0)
    ui.rightPane = right

    local hdr = CreateFrame("Frame", nil, right)
    hdr:SetPoint("TOPLEFT", 0, 0)
    hdr:SetPoint("TOPRIGHT", 0, 0)
    hdr:SetHeight(34)
    ui.hdr = hdr

    ui.hdrName = hdr:CreateFontString(nil, "OVERLAY")
    ui.hdrName:SetFont(media.fontBold, 12, "")
    ui.hdrName:SetPoint("TOPLEFT", 6, -3)
    ui.hdrName:SetPoint("TOPRIGHT", -86, -3)
    ui.hdrName:SetJustifyH("LEFT")
    ui.hdrName:SetWordWrap(false)

    ui.hdrSub = hdr:CreateFontString(nil, "OVERLAY")
    ui.hdrSub:SetFont(media.font, 10, "")
    ui.hdrSub:SetPoint("TOPLEFT", 6, -18)
    ui.hdrSub:SetPoint("TOPRIGHT", -86, -18)
    ui.hdrSub:SetJustifyH("LEFT")
    ui.hdrSub:SetTextColor(0.58, 0.64, 0.72)

    local actionBar = CreateFrame("Frame", nil, hdr)
    actionBar:SetSize(82, 20)
    actionBar:SetPoint("TOPRIGHT", -2, -6)
    ui.hdrActionBar = actionBar

    local function MakeHdrBtn(xOff, glyph, tip, onClick)
        local b = CreateFrame("Button", nil, actionBar)
        b:SetSize(18, 18)
        b:SetPoint("RIGHT", xOff, 0)
        Azaath.SetBackdrop(b, {
            bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        b:SetBackdropColor(0.07, 0.09, 0.12, 0.9)
        b:SetBackdropBorderColor(0.22, 0.27, 0.34, 0.85)
        local lbl = b:CreateFontString(nil, "OVERLAY")
        lbl:SetFont(media.fontBold, 10, "")
        lbl:SetPoint("CENTER")
        lbl:SetText(glyph)
        lbl:SetTextColor(0.80, 0.84, 0.90)
        b:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 1)
            lbl:SetTextColor(1, 1, 1)
            _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
            _G.GameTooltip:SetText(type(tip) == "function" and tip() or tip)
            _G.GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(0.22, 0.27, 0.34, 0.85)
            lbl:SetTextColor(0.80, 0.84, 0.90)
            _G.GameTooltip:Hide()
        end)
        b:SetScript("OnClick", onClick)
        return b
    end

    ui.hdrCopy = MakeHdrBtn(-60, "C", function() return Azaath.L("Copiar nome", "Copy name") end, function()
        local conv = GetConv(W.activeKey)
        if conv then
            local n = (conv.kind == "BNET") and (conv.battleTag or conv.displayName) or (conv.target or conv.displayName)
            ShowCopyDialog(n, Azaath.L("COPIAR NOME", "COPY NAME"))
        end
    end)
    ui.hdrFriend = MakeHdrBtn(-40, "+", function() return Azaath.L("Adicionar amigo", "Add friend") end, function()
        local conv = GetConv(W.activeKey)
        if not conv or conv.kind ~= "WOW" then return end
        local n = conv.target or conv.displayName
        if _G.C_BattleNet and _G.C_BattleNet.AreTitleFriendsEnabled and _G.C_BattleNet.AreTitleFriendsEnabled() then
            if _G.C_AddOns and _G.C_AddOns.LoadAddOn then pcall(_G.C_AddOns.LoadAddOn, "Blizzard_AddFriend") end
            if _G.EventRegistry and _G.BattleNetInviteFrame then
                pcall(_G.EventRegistry.TriggerEvent, _G.EventRegistry,
                    "BattleNetInviteFrame.TitleFriendInviteByNameRequested", n)
            end
        elseif _G.C_FriendList and _G.C_FriendList.AddFriend then
            pcall(_G.C_FriendList.AddFriend, n)
        end
    end)
    ui.hdrInvite = MakeHdrBtn(-20, "G", function() return Azaath.L("Convidar para grupo", "Invite to group") end, function()
        local conv = GetConv(W.activeKey)
        if not conv then return end
        if conv.kind == "BNET" then
            local accID = ResolveBNetSessionID(conv)
            local info = accID and GetBNetInfo(accID)
            local gID = info and info.gameAccountInfo and info.gameAccountInfo.gameAccountID
            if gID and _G.C_BattleNet and _G.C_BattleNet.InviteFriend then
                pcall(_G.C_BattleNet.InviteFriend, gID)
            end
        elseif conv.target and _G.C_PartyInfo and _G.C_PartyInfo.InviteUnit then
            pcall(_G.C_PartyInfo.InviteUnit, conv.target)
        end
    end)
    ui.hdrIgnore = MakeHdrBtn(0, "!", function() return Azaath.L("Ignorar jogador", "Ignore player") end, function()
        local conv = GetConv(W.activeKey)
        if not conv or conv.kind ~= "WOW" then return end
        local n = conv.target or conv.displayName
        if type(_G.BlacklistForever_OpenEditor) == "function" then
            pcall(_G.BlacklistForever_OpenEditor, n, "azaathchat")
        elseif _G.C_FriendList and _G.C_FriendList.AddIgnore then
            pcall(_G.C_FriendList.AddIgnore, n)
        end
    end)

    local hdrRule = right:CreateTexture(nil, "BORDER")
    hdrRule:SetHeight(1)
    hdrRule:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 2, 0)
    hdrRule:SetPoint("TOPRIGHT", hdr, "BOTTOMRIGHT", -2, 0)
    hdrRule:SetTexture(media.blank)
    hdrRule:SetVertexColor(0.18, 0.22, 0.28, 0.85)

    -- Área de Digitação do Sussurro (acompanha transparência do chrome; Enter abre/fecha foco como na aba Geral)
    local comp = CreateFrame("Frame", nil, right)
    comp:SetPoint("BOTTOMLEFT", 0, 2)
    comp:SetPoint("BOTTOMRIGHT", 0, 2)
    comp:SetHeight(32)
    comp:Hide()
    ui.comp = comp

    local sendBtn = CreateFrame("Button", nil, comp)
    sendBtn:SetSize(56, 26)
    sendBtn:SetPoint("RIGHT", -2, 0)
    Azaath.SetBackdrop(sendBtn, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    sendBtn:SetBackdropColor(0.08, 0.11, 0.15, 0.95)
    sendBtn:SetBackdropBorderColor(c.gold[1] * 0.8, c.gold[2] * 0.8, c.gold[3] * 0.8, 0.85)
    local st = sendBtn:CreateFontString(nil, "OVERLAY")
    st:SetFont(media.fontBold, 11, "")
    st:SetPoint("CENTER")
    st:SetText(Azaath.L("Enviar", "Send"))
    st:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
    ui.sendBtn = sendBtn
    ui.sendText = st

    local inputWrap = CreateFrame("Frame", nil, comp)
    inputWrap:SetPoint("TOPLEFT", 2, -3)
    inputWrap:SetPoint("BOTTOMRIGHT", sendBtn, "BOTTOMLEFT", -6, 0)
    Azaath.SetBackdrop(inputWrap, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    inputWrap:SetBackdropColor(0.03, 0.04, 0.06, 0.96)
    inputWrap:SetBackdropBorderColor(0.20, 0.26, 0.34, 0.9)

    local input = CreateFrame("EditBox", "AzaathChatWhisperInput", inputWrap)
    input:SetPoint("TOPLEFT", 6, -4)
    input:SetPoint("BOTTOMRIGHT", -6, 4)
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input:SetFont(media.font, 12, "")
    input:SetTextColor(1, 1, 1)
    input:EnableMouse(true)
    if input.SetHyperlinksEnabled then input:SetHyperlinksEnabled(false) end

    local ph = input:CreateFontString(nil, "OVERLAY")
    ph:SetFont(media.font, 11, "")
    ph:SetPoint("LEFT", 2, 0)
    ph:SetTextColor(0.42, 0.48, 0.56, 0.8)
    ph:SetText(Azaath.L("Escrever sussurro...", "Write a whisper..."))
    input.ph = ph

    ui.msgScroll = CreateSlimScroll(right)
    ui.msgScroll:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, -4)
    ui.msgScroll:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 2)

    local function CloseComposer()
        if ui.input then
            ui.input:ClearFocus()
            if ui.inputWrap then
                ui.inputWrap:SetBackdropBorderColor(0.20, 0.26, 0.34, 0.9)
            end
            if ui.input.ph and (ui.input:GetText() or "") == "" then
                ui.input.ph:Show()
            end
        end
        if ui.comp and not GetConv(W.activeKey) then
            ui.comp:Hide()
        end
    end

    local function OpenComposer()
        if not C.CanOpenWhisperComposer() then return end
        if ui.comp then
            ui.comp:Show()
            ui.comp:SetAlpha(1)
            ui.comp.azMouseEnabled = true
            ui.comp:EnableMouse(true)
        end
        if ui.msgScroll and ui.comp then
            ui.msgScroll:ClearAllPoints()
            ui.msgScroll:SetPoint("TOPLEFT", hdr, "BOTTOMLEFT", 0, -4)
            ui.msgScroll:SetPoint("BOTTOMRIGHT", ui.comp, "TOPRIGHT", 0, 4)
            UpdateScrollBar(ui.msgScroll)
            ui.msgScroll:SetVerticalScroll(ui.msgScroll.azMaxScroll or 0)
            UpdateScrollBar(ui.msgScroll)
        end
        if ui.input then
            ui.input._openedAt = (_G.GetTime and _G.GetTime()) or 0
            ui.input:EnableMouse(true)
            ui.input:Show()
            ui.input:SetFocus()
        end
        if ui.sendBtn then ui.sendBtn:EnableMouse(true) end
    end
    C.OpenWhisperComposer = OpenComposer
    C.CloseWhisperComposer = CloseComposer

    ui.inputWrap = inputWrap
    inputWrap:EnableMouse(true)
    inputWrap:SetScript("OnMouseDown", function()
        if C.CanOpenWhisperComposer() then OpenComposer() end
    end)

    local function DoSend()
        if ui.input and ui.input._openedAt and _G.GetTime then
            if (_G.GetTime() - ui.input._openedAt) < 0.05 and ((input:GetText() or "") == "") then
                return
            end
        end
        local conv = GetConv(W.activeKey)
        local txt = (input:GetText() or ""):match("^%s*(.-)%s*$")
        if conv and txt ~= "" then
            if W.SendText(conv, txt) then
                input:SetText("")
            end
        end
        CloseComposer()
    end

    input:SetScript("OnEnterPressed", DoSend)
    input:SetScript("OnEscapePressed", CloseComposer)
    input:SetScript("OnEditFocusGained", function(self)
        self._openedAt = (_G.GetTime and _G.GetTime()) or self._openedAt
        inputWrap:SetBackdropBorderColor(0.0, 0.72, 0.95, 0.95)
        ph:Hide()
    end)
    input:SetScript("OnEditFocusLost", function(self)
        inputWrap:SetBackdropBorderColor(0.20, 0.26, 0.34, 0.9)
        if (self:GetText() or "") == "" then ph:Show() end
    end)
    input:SetScript("OnTextChanged", function(self)
        ph:SetShown((self:GetText() or "") == "" and not self:HasFocus())
    end)
    sendBtn:SetScript("OnClick", DoSend)
    if C.AttachInputCopyPasteMenu then
        C.AttachInputCopyPasteMenu(input, true)
    end
    ui.input = input

    local emptyRight = right:CreateFontString(nil, "OVERLAY")
    emptyRight:SetFont(media.font, 12, "")
    emptyRight:SetPoint("CENTER", ui.msgScroll, "CENTER", 0, 0)
    emptyRight:SetTextColor(0.45, 0.50, 0.58)
    emptyRight:SetText(Azaath.L("Nenhuma conversa aberta", "No open conversation"))
    ui.emptyRight = emptyRight

    C.RefreshWhisperLocale = function()
        if ui.leftTitle then ui.leftTitle:SetText(Azaath.L("CONVERSAS", "CONVERSATIONS")) end
        if ui.emptyLeft then ui.emptyLeft:SetText(Azaath.L("Sem sussurros", "No whispers")) end
        if ui.emptyRight then ui.emptyRight:SetText(Azaath.L("Nenhuma conversa aberta", "No open conversation")) end
        if ui.sendText then ui.sendText:SetText(Azaath.L("Enviar", "Send")) end
        if ui.input and ui.input.ph then ui.input.ph:SetText(Azaath.L("Escrever sussurro...", "Write a whisper...")) end
        for _, blk in ipairs(ui.msgBlocks or {}) do
            if blk.retryText then blk.retryText:SetText(Azaath.L("Reenviar", "Retry")) end
        end
        RefreshMessages()
        if C.UpdateWhisperToast then C.UpdateWhisperToast() end
    end

    root:Hide()
    RefreshConversations()
    RefreshMessages()
    return root
end

function C.CanOpenWhisperComposer()
    return ui.root and ui.root:IsShown() and GetConv(W.activeKey) ~= nil
end

function C.InsertIntoWhisperInput(text)
    if type(text) ~= "string" or text == "" or not ui.input or not C.CanOpenWhisperComposer() then
        return false
    end
    if C.OpenWhisperComposer then C.OpenWhisperComposer() end
    ui.input:Show()
    ui.input:SetFocus()
    ui.input:Insert(text)
    return true
end

function C.GetActiveWhisperPlainText()
    local conv = GetConv(W.activeKey)
    if not conv or type(conv.messages) ~= "table" then return "" end
    local out = {}
    local whoName = ConvDisplayName(conv)
    for _, msg in ipairs(conv.messages) do
        local ts = msg.at and date("%H:%M", msg.at) or ""
        local sender = (msg.direction == "out") and (msg.character or PlayerSelfName()) or whoName
        local body = ReadableText(msg.text or "")
        if body ~= "" then
            out[#out + 1] = string.format("[%s] %s: %s", ts, sender, body)
        end
    end
    return table.concat(out, "\n")
end

function C.SetWhisperViewVisible(visible)
    if not ui.root then return end
    if visible then
        local w = (M.container and M.container:GetWidth()) or 420
        if ui.leftPane then
            ui.leftPane:SetWidth(Clamp(math.floor(w * 0.32), 124, 172))
        end
        if C.CloseWhisperComposer then C.CloseWhisperComposer() end
        ui.root:Show()
        if not W.activeKey or not GetConv(W.activeKey) then
            local list = SortedConversations()
            W.SelectConversation(list[1] and list[1].key or nil, false)
        else
            local conv = GetConv(W.activeKey)
            if conv and (conv.unread or 0) > 0 then
                conv.unread = 0
                if C.UpdateWhisperBadge then C.UpdateWhisperBadge() end
                if C.UpdateWhisperToast then C.UpdateWhisperToast() end
            end
            RefreshConversations()
            RefreshMessages()
        end
    else
        if C.CloseWhisperComposer then C.CloseWhisperComposer() end
        ui.root:Hide()
    end
end

function C.HasWhisperInputFocus()
    return ui.root and ui.root:IsShown() and ui.input and ui.input:HasFocus()
end

function C.SetWhisperViewAlpha(textAlpha, chromeAlpha)
    if ui.root then
        ui.root:SetAlpha(textAlpha or 1)
    end
    if ui.comp then
        local ca = chromeAlpha
        if ca == nil then ca = 1 end
        local activeA = (M.db and M.db.activeAlpha) or 0.88
        local compAlpha = (ca <= 0.02) and 0 or Clamp(ca / activeA, 0, 1)
        if ui.input and ui.input:HasFocus() then compAlpha = 1 end
        ui.comp:SetAlpha(compAlpha)
        local clickable = compAlpha > 0.05
        if ui.comp.azMouseEnabled ~= clickable then
            ui.comp.azMouseEnabled = clickable
            ui.comp:EnableMouse(clickable)
            if ui.input then ui.input:EnableMouse(clickable) end
            if ui.sendBtn then ui.sendBtn:EnableMouse(clickable) end
        end
    end
end

--------------------------------------------------------------------------------
-- Notificação Elegante Acima do Chat (Obsidian & Gold + Clique leva à conversa)
--------------------------------------------------------------------------------
local toastFrame

local function EnsureToast()
    if toastFrame or not M.container then return toastFrame end
    local c, media = Azaath.colors, Azaath.media

    local f = CreateFrame("Button", "AzaathChatWhisperToast", UIParent)
    f:SetHeight(44)
    f:SetWidth(286)
    f:SetPoint("BOTTOMLEFT", M.container, "TOPLEFT", 0, 8)
    f:SetFrameStrata("HIGH")
    f:SetFrameLevel(35)
    f:SetClampedToScreen(true)
    if f.SetClipsChildren then f:SetClipsChildren(false) end

    -- Sombra suave para destacar o card sobre qualquer cenário do jogo
    local shadow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    shadow:SetPoint("TOPLEFT", f, "TOPLEFT", -3, 3)
    shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
    shadow:SetTexture(media.blank)
    shadow:SetVertexColor(0.0, 0.0, 0.0, 0.52)
    f.shadow = shadow

    Azaath.SetBackdrop(f, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    f:SetBackdropColor(0.045, 0.055, 0.078, 0.95)
    f:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.72)

    -- Filete superior sutil de vidro iluminado
    local topRim = f:CreateTexture(nil, "BORDER")
    topRim:SetHeight(1)
    topRim:SetPoint("TOPLEFT", 2, -1)
    topRim:SetPoint("TOPRIGHT", -2, -1)
    topRim:SetTexture(media.blank)
    topRim:SetVertexColor(1.0, 0.90, 0.62, 0.35)
    f.topRim = topRim

    -- Barra vertical fina à esquerda (dourado antigo / cor da classe) com pulso suave
    local accentBar = f:CreateTexture(nil, "ARTWORK")
    accentBar:SetWidth(2)
    accentBar:SetPoint("TOPLEFT", 1, -1)
    accentBar:SetPoint("BOTTOMLEFT", 1, 1)
    accentBar:SetTexture(media.blank)
    accentBar:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.95)
    f.accentBar = accentBar

    local rimAnim = topRim:CreateAnimationGroup()
    rimAnim:SetLooping("REPEAT")
    local ra1 = rimAnim:CreateAnimation("Alpha")
    ra1:SetOrder(1); ra1:SetFromAlpha(0.25); ra1:SetToAlpha(0.95); ra1:SetDuration(1.1); ra1:SetSmoothing("IN_OUT")
    local ra2 = rimAnim:CreateAnimation("Alpha")
    ra2:SetOrder(2); ra2:SetFromAlpha(0.95); ra2:SetToAlpha(0.25); ra2:SetDuration(1.1); ra2:SetSmoothing("IN_OUT")
    f.pulse = rimAnim

    -- Reflexo vítreo discreto varrendo o fundo escuro em intervalos espaçados
    local sheenClip = CreateFrame("Frame", nil, f)
    sheenClip:SetPoint("TOPLEFT", 1, -1)
    sheenClip:SetPoint("BOTTOMRIGHT", -1, 1)
    if sheenClip.SetClipsChildren then sheenClip:SetClipsChildren(true) end
    local shimmer = sheenClip:CreateTexture(nil, "BORDER")
    shimmer:SetSize(44, 52)
    shimmer:SetPoint("LEFT", sheenClip, "LEFT", -60, 0)
    shimmer:SetTexture(media.blank)
    shimmer:SetBlendMode("ADD")
    shimmer:SetVertexColor(1.0, 0.92, 0.68, 0.08)
    local sheenAnim = shimmer:CreateAnimationGroup()
    sheenAnim:SetLooping("REPEAT")
    local tr = sheenAnim:CreateAnimation("Translation")
    tr:SetOrder(1); tr:SetOffset(420, 0); tr:SetDuration(1.3); tr:SetSmoothing("IN_OUT")
    local pause = sheenAnim:CreateAnimation("Alpha")
    pause:SetOrder(2); pause:SetFromAlpha(0); pause:SetToAlpha(0); pause:SetDuration(2.4)
    f.shimmerAnim = sheenAnim

    -- Entrada suave com leve zoom elegante ao receber novo sussurro
    local popAnim = f:CreateAnimationGroup()
    local pAlpha = popAnim:CreateAnimation("Alpha")
    pAlpha:SetOrder(1); pAlpha:SetFromAlpha(0); pAlpha:SetToAlpha(1); pAlpha:SetDuration(0.18)
    local pUp = popAnim:CreateAnimation("Scale")
    pUp:SetOrder(1); pUp:SetDuration(0.14); pUp:SetSmoothing("OUT")
    if pUp.SetOrigin then pUp:SetOrigin("CENTER", 0, 0) end
    if pUp.SetScaleFrom then
        pUp:SetScaleFrom(0.94, 0.94); pUp:SetScaleTo(1.03, 1.03)
    elseif pUp.SetScale then
        pUp:SetScale(1.03, 1.03)
    end
    local pSettle = popAnim:CreateAnimation("Scale")
    pSettle:SetOrder(2); pSettle:SetDuration(0.14); pSettle:SetSmoothing("IN_OUT")
    if pSettle.SetOrigin then pSettle:SetOrigin("CENTER", 0, 0) end
    if pSettle.SetScaleFrom then
        pSettle:SetScaleFrom(1.03, 1.03); pSettle:SetScaleTo(1, 1)
    elseif pSettle.SetScale then
        pSettle:SetScale(1 / 1.03, 1 / 1.03)
    end
    f.popAnim = popAnim

    -- Medalhão do remetente (ícone da classe quando conhecido, ou emblema dourado)
    local iconFrame = CreateFrame("Frame", nil, f)
    iconFrame:SetSize(26, 26)
    iconFrame:SetPoint("LEFT", 10, 0)
    Azaath.SetBackdrop(iconFrame, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    iconFrame:SetBackdropColor(0.07, 0.09, 0.13, 0.96)
    iconFrame:SetBackdropBorderColor(c.gold[1] * 0.65, c.gold[2] * 0.65, c.gold[3] * 0.65, 0.85)
    f.iconFrame = iconFrame

    local icon = iconFrame:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 2, -2)
    icon:SetPoint("BOTTOMRIGHT", -2, 2)
    icon:SetTexture(C.ICONS.WHISPER)
    icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
    icon:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.95)
    f.icon = icon

    local label = f:CreateFontString(nil, "OVERLAY")
    label:SetFont(media.fontBold, 11.5, "")
    label:SetPoint("TOPLEFT", iconFrame, "TOPRIGHT", 9, -1)
    label:SetPoint("TOPRIGHT", f, "TOPRIGHT", -52, -7)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
    f.label = label

    local preview = f:CreateFontString(nil, "OVERLAY")
    preview:SetFont(media.font, 10.5, "")
    preview:SetPoint("BOTTOMLEFT", iconFrame, "BOTTOMRIGHT", 9, 1)
    preview:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -52, 7)
    preview:SetJustifyH("LEFT")
    preview:SetWordWrap(false)
    preview:SetTextColor(0.84, 0.88, 0.94)
    f.preview = preview

    local badge = CreateFrame("Frame", nil, f)
    badge:SetSize(20, 16)
    badge:SetPoint("RIGHT", f, "RIGHT", -24, 0)
    Azaath.SetBackdrop(badge, {
        bgFile = media.blank, edgeFile = media.blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    badge:SetBackdropColor(0.14, 0.11, 0.06, 0.96)
    badge:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.80)
    local badgeTxt = badge:CreateFontString(nil, "OVERLAY")
    badgeTxt:SetFont(media.fontBold, 10, "")
    badgeTxt:SetPoint("CENTER")
    badgeTxt:SetTextColor(c.cream[1], c.cream[2], c.cream[3])
    f.badge = badge
    f.badgeTxt = badgeTxt

    local close = CreateFrame("Button", nil, f)
    close:SetSize(16, 16)
    close:SetPoint("RIGHT", -6, 0)
    local ct = close:CreateFontString(nil, "OVERLAY")
    ct:SetFont(media.fontBold, 12, "")
    ct:SetPoint("CENTER")
    ct:SetText("×")
    ct:SetTextColor(0.55, 0.60, 0.68)
    close:SetScript("OnEnter", function() ct:SetTextColor(c.gold[1], c.gold[2], c.gold[3]) end)
    close:SetScript("OnLeave", function() ct:SetTextColor(0.55, 0.60, 0.68) end)
    local function DismissToast()
        W.toastDismissed = true
        for _, conv in pairs(GetStore()) do
            conv.unread = 0
        end
        if C.UpdateWhisperBadge then C.UpdateWhisperBadge() end
        RefreshConversations()
        f:Hide()
    end

    close:SetScript("OnClick", DismissToast)

    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            DismissToast()
            return
        end
        local key = f.targetKey or FindNewestUnreadKey()
        if M.isCollapsed and M.ToggleCollapse then M:ToggleCollapse() end
        if M.SelectTab then M:SelectTab("whispers") end
        if key then W.SelectConversation(key, false) end
        f:Hide()
    end)
    f:SetScript("OnEnter", function(self)
        self:SetBackdropColor(0.065, 0.080, 0.112, 0.98)
        self:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 1.0)
        local conv = self.targetKey and GetConv(self.targetKey)
        if conv then
            _G.GameTooltip:SetOwner(self, "ANCHOR_TOP")
            _G.GameTooltip:SetText(Azaath.L("Sussurro de ", "Whisper from ") .. ConvDisplayName(conv), c.gold[1], c.gold[2], c.gold[3])
            local last = conv.messages and conv.messages[#conv.messages]
            if last and last.text then
                _G.GameTooltip:AddLine(ReadableText(last.text), 0.92, 0.94, 0.98, true)
            end
            _G.GameTooltip:AddLine(Azaath.L("Clique para abrir a conversa", "Click to open conversation"), 0.55, 0.84, 1.0)
            _G.GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function(self)
        self:SetBackdropColor(0.045, 0.055, 0.078, 0.95)
        self:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.72)
        _G.GameTooltip:Hide()
    end)

    f:Hide()
    toastFrame = f
    C.whisperToastFrame = f
    return f
end

function C.UpdateWhisperToast(isNewIncoming)
    local f = EnsureToast()
    if not f then return end

    local c = Azaath.colors
    local enabled = not (M.db and M.db.whisperToast == false)
    local total = C.GetTotalUnreadWhispers()
    if not enabled or total <= 0 or W.toastDismissed then
        if f.pulse:IsPlaying() then f.pulse:Stop() end
        if f.shimmerAnim and f.shimmerAnim:IsPlaying() then f.shimmerAnim:Stop() end
        f:Hide()
        return
    end

    local key = FindNewestUnreadKey()
    local conv = key and GetConv(key)
    if not conv then
        f:Hide()
        return
    end

    f.targetKey = key

    -- Cor e ícone refinados no medalhão: usa ícone de classe quando conhecido
    local nr, ng, nb = ConvNameColor(conv)
    local nameHex = string.format("%02x%02x%02x",
        math.floor(nr * 255 + 0.5),
        math.floor(ng * 255 + 0.5),
        math.floor(nb * 255 + 0.5))

    local classCoords = nil
    if conv.kind == "WOW" and C.GetPlayerInfo then
        local pInfo = C.GetPlayerInfo(conv.target or conv.displayName, conv.guid)
        if pInfo and pInfo.classToken and _G.CLASS_ICON_TCOORDS then
            classCoords = _G.CLASS_ICON_TCOORDS[pInfo.classToken]
        end
    end

    if classCoords then
        f.icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        f.icon:SetTexCoord(classCoords[1] + 0.02, classCoords[2] - 0.02, classCoords[3] + 0.02, classCoords[4] - 0.02)
        f.icon:SetVertexColor(1, 1, 1, 1)
        f.iconFrame:SetBackdropBorderColor(nr * 0.85, ng * 0.85, nb * 0.85, 0.90)
        f.accentBar:SetVertexColor(nr, ng, nb, 0.95)
    else
        f.icon:SetTexture(C.ICONS.WHISPER)
        f.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        f.icon:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.95)
        f.iconFrame:SetBackdropBorderColor(c.gold[1] * 0.65, c.gold[2] * 0.65, c.gold[3] * 0.65, 0.85)
        f.accentBar:SetVertexColor(c.gold[1], c.gold[2], c.gold[3], 0.95)
    end

    f.label:SetText(Azaath.L("|cffb89d64SUSSURRO|r |cff64748b·|r |cff", "|cffb89d64WHISPER|r |cff64748b·|r |cff") .. nameHex .. ConvDisplayName(conv) .. "|r")

    local last = conv.messages and conv.messages[#conv.messages]
    local snip = (last and last.text) and ReadableText(last.text) or Azaath.L("Clique para responder", "Click to reply")
    f.preview:SetText(snip)

    f.badgeTxt:SetText(total > 9 and "9+" or tostring(total))

    local maxW = (M.container and M.container:GetWidth()) or 420
    local w1 = (f.label:GetStringWidth() or 140) + 106
    f:SetWidth(Clamp(w1, 256, min(350, maxW)))

    local wasHidden = not f:IsShown()
    f:Show()
    if not f.pulse:IsPlaying() then f.pulse:Play() end
    if f.shimmerAnim and not f.shimmerAnim:IsPlaying() then f.shimmerAnim:Play() end
    if (isNewIncoming or wasHidden) and f.popAnim then
        f.popAnim:Stop()
        f.popAnim:Play()
    end
end

function C.UpdateWhisperToastStyle()
    if toastFrame and M.container then
        toastFrame:ClearAllPoints()
        toastFrame:SetPoint("BOTTOMLEFT", M.container, "TOPLEFT", 0, 8)
    end
end

--------------------------------------------------------------------------------
-- Registro de Eventos, Shift+Clique em Links e Recuperação pós-combate
--------------------------------------------------------------------------------
local eventFrame
local lastLink, lastLinkAt = nil, 0

local function InsertLinkIntoWhisper(text)
    if type(text) ~= "string" or text == "" then return end
    if not C.HasWhisperInputFocus() then return end
    if _G.IsModifiedClick and not _G.IsModifiedClick("CHATLINK") then return end
    local now = _G.GetTime and _G.GetTime() or 0
    if text == lastLink and (now - lastLinkAt) < 0.10 then return end
    lastLink, lastLinkAt = text, now
    ui.input:Insert(text)
end

local function RecoverLockdown()
    if #W.pendingLockdown == 0 or IsChatLocked() then return end
    local rem = {}
    for _, item in ipairs(W.pendingLockdown) do
        local lid = item.lineID
        local done = false
        if _G.C_ChatInfo and _G.C_ChatInfo.IsValidChatLine then
            local okV, valid = pcall(_G.C_ChatInfo.IsValidChatLine, lid)
            if okV and CanAccess(valid) and valid then
                local okT, txt = pcall(_G.C_ChatInfo.GetChatLineText, lid)
                local okS, snd = pcall(_G.C_ChatInfo.GetChatLineSenderName, lid)
                local okG, gid = pcall(_G.C_ChatInfo.GetChatLineSenderGUID, lid)
                if okT and CanAccess(txt) and SafeStr(txt) and okS and CanAccess(snd) and SafeStr(snd) then
                    local g = (okG and CanAccess(gid)) and gid or nil
                    done = ProcessEvent(item.event, txt, snd, lid, g, nil, false, { timestamp = item.at, suppressAlerts = true })
                end
            end
        end
        if done then
            W.pendingLockdownIDs[lid] = nil
        else
            rem[#rem + 1] = item
        end
    end
    W.pendingLockdown = rem
end

function C.InitWhisperCore()
    -- Remove histórico antigo que ficava no perfil compartilhado da conta para
    -- garantir que sussurros fiquem isolados por personagem (AzaathUICharPrivateDB).
    if M.db and M.db.whispers ~= nil then
        M.db.whispers = nil
    end

    -- Limpa pendências antigas de sessões anteriores ao logar/recarregar para não
    -- reexibir o pop-up piscando de sussurros já vistos antes do relog.
    for _, conv in pairs(GetStore()) do
        if type(conv) == "table" then
            conv.unread = 0
        end
    end

    if eventFrame then return end
    eventFrame = CreateFrame("Frame")

    for _, ev in ipairs({
        "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM",
        "CHAT_MSG_BN_WHISPER", "CHAT_MSG_BN_WHISPER_INFORM",
        "CHAT_MSG_AFK", "CHAT_MSG_DND", "CHAT_MSG_IGNORED",
        "CHAT_MSG_SYSTEM", "CHAT_MSG_FILTERED", "CHAT_MSG_RESTRICTED",
        "PLAYER_REGEN_ENABLED", "ADDON_RESTRICTION_STATE_CHANGED",
        "BN_FRIEND_INFO_CHANGED", "BN_CONNECTED",
    }) do
        Azaath.SafeRegister(eventFrame, ev)
    end

    eventFrame:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_SYSTEM" then
            local sysText = ...
            if not SafeStr(sysText) then return end
            for _, conv in pairs(GetStore()) do
                if conv.kind == "WOW" and conv.target then
                    local pending = FindPendingOutgoing(conv)
                    if pending and time() - (pending.at or 0) <= 8 then
                        local match = false
                        if _G.ERR_CHAT_PLAYER_NOT_FOUND_S then
                            local ok, exp = pcall(string.format, _G.ERR_CHAT_PLAYER_NOT_FOUND_S, conv.target)
                            match = ok and exp == sysText
                        else
                            match = sysText:lower():find(conv.target:lower(), 1, true) ~= nil
                        end
                        if match then
                            pending.status = "failed"; pending.failure = "offline"
                            NotifyAll(conv.key, false)
                            break
                        end
                    end
                end
            end
        elseif event == "CHAT_MSG_IGNORED" then
            local _, playerName = ...
            local base = StripRealm(playerName)
            local conv = base and GetConv("wow:" .. base:lower())
            local pending = conv and FindPendingOutgoing(conv)
            if pending then
                pending.status = "failed"; pending.failure = "ignored"
                NotifyAll(conv.key, false)
            end
        elseif event == "CHAT_MSG_AFK" or event == "CHAT_MSG_DND" then
            local text, playerName, _, _, _, _, _, _, _, _, lineID, guid = ...
            local base = StripRealm(playerName)
            if base and CanAccess(text) then
                local conv = GetOrCreateConv("wow:" .. base:lower(), "WOW", base, base)
                if SafeStr(guid) then conv.guid = guid end
                local tag = (event == "CHAT_MSG_DND") and Azaath.L("[Não Perturbe]", "[DND]") or Azaath.L("[Ausente]", "[AFK]")
                AddMessage(conv, "in", tag .. " " .. tostring(text or ""), lineID)
            end
        elseif event == "PLAYER_REGEN_ENABLED" or event == "ADDON_RESTRICTION_STATE_CHANGED" then
            RecoverLockdown()
        elseif event == "BN_FRIEND_INFO_CHANGED" or event == "BN_CONNECTED" then
            if #W.pendingProtected > 0 then
                local list = W.pendingProtected
                W.pendingProtected = {}
                for _, item in ipairs(list) do
                    ProcessEvent(item.event, item.text, item.playerName, item.lineID, item.guid, item.bnSenderID, false)
                end
            end
        elseif event == "CHAT_MSG_FILTERED" or event == "CHAT_MSG_RESTRICTED" then
            local _, playerName, _, _, _, _, _, _, _, _, lineID = ...
            local base = StripRealm(playerName)
            local conv = base and GetConv("wow:" .. base:lower())
            if conv then
                AddMessage(conv, "in", Azaath.L("[Mensagem filtrada pelo cliente]", "[Message filtered by client]"), lineID)
            end
        else
            local text, playerName, _, _, _, _, _, _, _, _, lineID, guid, bnSenderID = ...
            ProcessEvent(event, text, playerName, lineID, guid, bnSenderID, true)
        end
    end)

    if _G.ChatFrameUtil and type(_G.ChatFrameUtil.InsertLink) == "function" then
        hooksecurefunc(_G.ChatFrameUtil, "InsertLink", InsertLinkIntoWhisper)
    end
    if type(_G.ChatEdit_InsertLink) == "function" then
        hooksecurefunc("ChatEdit_InsertLink", InsertLinkIntoWhisper)
    end
end
