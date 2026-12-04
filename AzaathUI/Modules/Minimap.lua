--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Minimap.lua
    Minimapa no estilo exato da Blizzard (barra superior + anel com ponteiro
    norte + botão de hora do dia + coordenadas embaixo), com opção de formato
    quadrado configurável pelo usuário em /azaath.

      * Modo redondo: replica a barra superior (lupa de rastreamento, nome da
        zona, relógio, calendário), o anel metálico com seta norte giratória,
        o botão de sol/lua, o ícone de correio sob a lupa e as coordenadas.
      * Modo quadrado: mantém a barra superior e os controles no mesmo estilo,
        com moldura quadrada de bronze/ouro e botões de zoom (+ / −).
      * Botões de addons (LibDBIcon, Olho de Azaath etc.) mantidos fora da
        borda e sempre acima da moldura, inclusive após arrastar ou Refresh.
------------------------------------------------------------------------------]]

local ADDON_NAME, Azaath = ...
local M = Azaath:NewModule("Minimap")

local _G = _G
local sin, cos, max, abs, sqrt, format, date = math.sin, math.cos, math.max, math.abs, math.sqrt, string.format, date
local rad = math.rad
local GetPlayerFacing = GetPlayerFacing
local API = Azaath.API

local MEDIA       = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Media\\"
local ROUND_MASK  = Azaath.IS_MODERN and "Interface\\CharacterFrame\\TempPortraitAlphaMask"
                    or "Textures\\MinimapMask"
local SQUARE_MASK = "Interface\\Buttons\\WHITE8X8"
local RING_SCALE  = Azaath.IS_MODERN and 1.12 or 1.06
local HEADER_H    = 24
local HEADER_GAP  = 4

local INFO_INTERVAL  = 0.2
local NORTH_INTERVAL = 0.05

local PVP_COLORS = {
    sanctuary = { 0.41, 0.80, 0.94 },
    arena     = { 1.00, 0.25, 0.25 },
    friendly  = { 0.35, 0.90, 0.35 },
    hostile   = { 1.00, 0.25, 0.25 },
    contested = { 1.00, 0.70, 0.10 },
    combat    = { 1.00, 0.25, 0.25 },
}

local holder, zoneText, coordText, clockText, diffText, north, northBacking
local round, northRadius
local rotating, lastAngle = false, nil
local lastClock
local origMapWidth = 170
local blizzAssets = {}

--------------------------------------------------------------------------------
-- Utilitários e captura de texturas da Blizzard
--------------------------------------------------------------------------------
local function CreateText(parent, size, layer)
    local c = Azaath.colors.cream
    local fs = parent:CreateFontString(nil, layer or "OVERLAY", "GameFontNormal")
    local fontPath = Azaath.media and Azaath.media.font or "Fonts\\ARIALN.TTF"
    local ok = pcall(fs.SetFont, fs, fontPath, size, "OUTLINE")
    if not ok or not fs:GetFont() then
        fs:SetFont("Fonts\\ARIALN.TTF", size, "OUTLINE")
    end
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    fs:SetTextColor(c[1], c[2], c[3])
    fs.azSize = size
    return fs
end

local function ReadTexInfo(tex)
    if not tex then return nil end
    local info = {}
    if tex.GetAtlas then
        local ok, atlas = pcall(tex.GetAtlas, tex)
        if ok and atlas and atlas ~= "" then info.atlas = atlas end
    end
    if not info.atlas and tex.GetTexture then
        local ok, path = pcall(tex.GetTexture, tex)
        if ok and path and path ~= "" then
            info.texture = path
            if tex.GetTexCoord then
                local cok, l, r, t, b = pcall(tex.GetTexCoord, tex)
                if cok and l then info.coords = { l, r, t, b } end
            end
        end
    end
    if not info.atlas and not info.texture then return nil end
    if tex.GetWidth then
        local w, h = tex:GetWidth(), tex:GetHeight()
        if w and w > 0 and h and h > 0 then
            info.w, info.h = w, h
        end
    end
    return info
end

local function ApplyTexInfo(dst, info, useAtlasSize)
    if not (dst and info) then return false end
    if info.atlas and dst.SetAtlas then
        local ok, res = pcall(dst.SetAtlas, dst, info.atlas, useAtlasSize and true or false)
        if ok and res ~= false then return true end
    end
    if info.texture then
        dst:SetTexture(info.texture)
        if info.coords then
            dst:SetTexCoord(info.coords[1], info.coords[2], info.coords[3], info.coords[4])
        else
            dst:SetTexCoord(0, 1, 0, 1)
        end
        return true
    end
    return false
end

local function TryAtlas(dst, atlasName, useAtlasSize)
    if not (dst and dst.SetAtlas and atlasName) then return false end
    local ok, res = pcall(dst.SetAtlas, dst, atlasName, useAtlasSize and true or false)
    return ok and res ~= false
end

local function CaptureBlizzardAssets()
    if blizzAssets.captured then return end
    blizzAssets.captured = true

    local mc = _G.MinimapCluster
    local bt = mc and mc.BorderTop
    if bt then
        local btTex = bt.Bg or bt.Background
        if btTex then blizzAssets.headerBg = ReadTexInfo(btTex) end
        if not blizzAssets.headerBg and bt.GetRegions then
            for _, reg in ipairs({ bt:GetRegions() }) do
                if reg and reg.IsObjectType and reg:IsObjectType("Texture") then
                    local info = ReadTexInfo(reg)
                    if info and (not info.w or info.w > 60) then
                        blizzAssets.headerBg = info
                        break
                    end
                end
            end
        end
    end

    local trk = mc and mc.Tracking
    if trk then
        if trk.Background then blizzAssets.trackBg = ReadTexInfo(trk.Background) end
        local btn = trk.Button or _G.MiniMapTrackingButton
        if btn then
            blizzAssets.trackUp = btn.GetNormalTexture and ReadTexInfo(btn:GetNormalTexture())
            blizzAssets.trackHl = btn.GetHighlightTexture and ReadTexInfo(btn:GetHighlightTexture())
            blizzAssets.trackDown = btn.GetPushedTexture and ReadTexInfo(btn:GetPushedTexture())
        end
    elseif _G.MiniMapTrackingIcon then
        blizzAssets.trackUp = ReadTexInfo(_G.MiniMapTrackingIcon)
    end

    -- Botão de calendário (na barra superior) e botão de sol/lua (na borda superior direita)
    local gt = _G.GameTimeFrame
    if gt then
        local gtTex = (gt.GetNormalTexture and ReadTexInfo(gt:GetNormalTexture()))
                   or (gt.Texture and ReadTexInfo(gt.Texture))
        if not gtTex and gt.GetRegions then
            for _, reg in ipairs({ gt:GetRegions() }) do
                if reg and reg.IsObjectType and reg:IsObjectType("Texture") then
                    gtTex = ReadTexInfo(reg)
                    if gtTex then break end
                end
            end
        end
        if gtTex then
            local id = (gtTex.atlas or tostring(gtTex.texture or "")):lower()
            if id:find("calendar") then
                blizzAssets.calUp = gtTex
                if gt.GetHighlightTexture then blizzAssets.calHl = ReadTexInfo(gt:GetHighlightTexture()) end
                if gt.GetPushedTexture then blizzAssets.calDown = ReadTexInfo(gt:GetPushedTexture()) end
            else
                blizzAssets.sun = gtTex
            end
        end
    end
    if bt and bt.GetChildren then
        for _, kid in ipairs({ bt:GetChildren() }) do
            if kid and kid.IsObjectType and kid:IsObjectType("Button") and kid ~= (trk and trk.Button) then
                local norm = kid.GetNormalTexture and ReadTexInfo(kid:GetNormalTexture())
                if norm then
                    local id = (norm.atlas or tostring(norm.texture or "")):lower()
                    if id:find("calendar") or kid == _G.CalendarButton or kid == _G.GameTimeFrame then
                        blizzAssets.calUp = norm
                        if kid.GetHighlightTexture then blizzAssets.calHl = ReadTexInfo(kid:GetHighlightTexture()) end
                        if kid.GetPushedTexture then blizzAssets.calDown = ReadTexInfo(kid:GetPushedTexture()) end
                    end
                end
            end
        end
    end

    -- Anel circular e seta norte (MinimapCompassTexture / MinimapBackdrop / MinimapContainer / Minimap)
    local compass = _G.MinimapCompassTexture or Minimap.CompassTexture or (mc and mc.MinimapContainer and mc.MinimapContainer.MinimapCompassTexture)
    if compass then
        blizzAssets.compass = ReadTexInfo(compass)
    end
    for _, container in ipairs({ _G.MinimapBackdrop, Minimap.Backdrop, mc and mc.MinimapContainer, Minimap }) do
        if container and container.GetRegions then
            for _, reg in ipairs({ container:GetRegions() }) do
                if reg and reg ~= compass and reg.IsObjectType and reg:IsObjectType("Texture") then
                    local info = ReadTexInfo(reg)
                    if info then
                        local id = (info.atlas or tostring(info.texture or "")):lower()
                        if id:find("compass") and not blizzAssets.compass then
                            blizzAssets.compass = info
                        elseif not id:find("shadow") and not id:find("mask") and (not info.w or info.w >= 100) then
                            blizzAssets.ring = blizzAssets.ring or info
                        end
                    end
                end
            end
        end
    end
end

-- Posiciona indicadores resgatados pelo HideBlizz junto ao minimapa.
function Azaath.AnchorIndicators(indicators)
    local mm = _G.AzaathUIMinimap
    if not (mm and indicators) then return false end
    indicators:ClearAllPoints()
    if mm.mail and mm.mail:IsShown() then
        indicators:SetPoint("TOPRIGHT", mm.mail, "TOPLEFT", -4, 0)
    elseif round and mm.header then
        indicators:SetPoint("TOPRIGHT", mm.header, "BOTTOMLEFT", 0, -2)
    elseif round then
        indicators:SetPoint("TOPRIGHT", mm, "BOTTOMLEFT", 10, 10)
    else
        indicators:SetPoint("TOPRIGHT", mm, "BOTTOMLEFT", -6, 24)
    end
    return true
end

local function UpdateMailTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
    local s1, s2, s3
    if _G.GetLatestThreeSenders then
        s1, s2, s3 = _G.GetLatestThreeSenders()
    end
    local text
    if s1 or s2 or s3 then
        text = _G.HAVE_MAIL_FROM or Azaath.L("Correio não lido de:", "Unread mail from:")
        if s1 then text = text .. "\n" .. s1 end
        if s2 then text = text .. "\n" .. s2 end
        if s3 then text = text .. "\n" .. s3 end
    else
        text = _G.HAVE_MAIL or Azaath.L("Você tem correio não lido", "You have unread mail")
    end
    GameTooltip:SetText(text)
    GameTooltip:Show()
end

local function UpdateMail()
    local mail = holder and holder.mail
    if not mail then return end
    local hasMail = _G.HasNewMail and _G.HasNewMail()
    if Azaath.IsSecret and Azaath.IsSecret(hasMail) then hasMail = false end
    if hasMail then
        mail:Show()
        if GameTooltip:IsOwned(mail) then
            UpdateMailTooltip(mail)
        end
    else
        mail:Hide()
        if GameTooltip:IsOwned(mail) then
            GameTooltip:Hide()
        end
    end
    Azaath.AnchorIndicators(_G.AzaathUIIndicators)
end

--------------------------------------------------------------------------------
-- Atualizações
--------------------------------------------------------------------------------
local function UpdateZone()
    if not zoneText then return end
    local pvp = API.ZonePVPInfo()
    local col = PVP_COLORS[pvp or ""] or Azaath.colors.cream
    zoneText:SetText(GetMinimapZoneText() or "")
    zoneText:SetTextColor(col[1], col[2], col[3])
end

local function UpdateDifficulty()
    if not diffText then return end
    local _, instanceType, difficulty, _, maxPlayers = GetInstanceInfo()
    if (instanceType == "party" or instanceType == "raid") and maxPlayers and maxPlayers > 0 then
        local heroic = (instanceType == "party" and difficulty == 2)
                    or (instanceType == "raid" and difficulty and difficulty >= 3)
        diffText:SetText(maxPlayers .. (heroic and "H" or "N"))
        local col = heroic and Azaath.colors.accent or Azaath.colors.gold
        diffText:SetTextColor(col[1], col[2], col[3])
    else
        diffText:SetText("")
    end
end

local function SyncMapZone()
    local wm = Azaath:GetModule("WorldMap")
    local mapOpen = (WorldMapFrame and WorldMapFrame:IsShown()) or (wm and wm.IsOpen and wm:IsOpen())
    if API.NeedsMapSync and not mapOpen then
        SetMapToCurrentZone()
    end
end

local function UpdateCoords()
    if not coordText then return end
    local x, y = API.PlayerMapPosition()
    if x and y and (x > 0 or y > 0) then
        coordText:SetText(format("%.1f, %.1f", x * 100, y * 100))
    else
        coordText:SetText("--")
    end
end

local function UpdateClock()
    if not clockText then return end
    local t = date("%H:%M")
    if t ~= lastClock then
        lastClock = t
        clockText:SetText(t)
    end
end

local function UpdateNorth(force)
    local angle = 0
    if rotating then
        angle = GetPlayerFacing() or 0
    end
    if not force and angle == lastAngle then return end
    lastAngle = angle

    if round and holder and holder.blizzCompass and holder.blizzCompass:IsShown() then
        if holder.blizzCompass.SetRotation then
            pcall(holder.blizzCompass.SetRotation, holder.blizzCompass, angle)
        end
        return
    end

    if not (north and northBacking and north:IsShown()) then return end
    local x, y
    if round then
        x, y = northRadius * sin(angle), northRadius * cos(angle)
    else
        local dx, dy = sin(angle), cos(angle)
        local m = max(abs(dx), abs(dy))
        if m > 0.001 then
            local scale = northRadius / m
            x, y = dx * scale, dy * scale
        else
            x, y = 0, northRadius
        end
    end
    north:SetPoint("CENTER", holder, "CENTER", x, y)
    northBacking:SetPoint("CENTER", holder, "CENTER", x, y)
end

local ZOOM_YARDS = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 }
local mmPathOverlay, mmPathDots = nil, {}

local function UpdateMagicMinimap()
    local qn = Azaath:GetModule("QuestNav")
    local mp = qn and qn.GetMagicPath and qn:GetMagicPath()
    if not (mp and mp.nodes and #mp.nodes >= 2 and _G.UnitPosition and Minimap and Minimap:IsVisible()) then
        for i = 1, #mmPathDots do mmPathDots[i]:Hide() end
        return
    end
    local pwx, pwy = _G.UnitPosition("player")
    if not (pwx and pwy) then
        for i = 1, #mmPathDots do mmPathDots[i]:Hide() end
        return
    end
    if not mmPathOverlay then
        mmPathOverlay = CreateFrame("Frame", nil, Minimap)
        mmPathOverlay:SetAllPoints(Minimap)
        mmPathOverlay:SetFrameLevel((Minimap:GetFrameLevel() or 2) + 2)
    end
    local halfW = (Minimap:GetWidth() or 160) * 0.5
    local radiusYds = (_G.C_Minimap and _G.C_Minimap.GetViewRadius and _G.C_Minimap.GetViewRadius())
                   or ZOOM_YARDS[Minimap:GetZoom() or 0] or 180
    local scale = halfW / radiusYds
    local cosF, sinF = 1, 0
    if rotating and _G.GetPlayerFacing then
        local f = _G.GetPlayerFacing()
        if f then cosF, sinF = math.cos(f), math.sin(f) end
    end

    local dotTex = Azaath.media.path .. "MapFrame\\Dot.tga"
    local isCoarse = mp.isCoarse
    local spacingYds = isCoarse and 32 or 26
    local now = GetTime()
    local phase = (now % (isCoarse and 1.8 or 1.1)) / (isCoarse and 1.8 or 1.1)
    local carry = phase * spacingYds
    local count, maxDots = 0, 48
    local startIdx = math.max(1, (mp.idx or 2) - 1)

    for i = startIdx, #mp.nodes - 1 do
        local a, b = mp.nodes[i], mp.nodes[i + 1]
        local awx, awy = a.wx, a.wy
        if i == startIdx then awx, awy = pwx, pwy end
        local dx = b.wx - awx
        local dy = b.wy - awy
        local segLen = math.sqrt(dx * dx + dy * dy)
        if segLen > 0.1 then
            local pos = carry
            while pos <= segLen do
                local frac = pos / segLen
                local wx = awx + dx * frac
                local wy = awy + dy * frac
                local dEast = -(wy - pwy)
                local dNorth = wx - pwx
                local rx, ry
                if rotating then
                    rx = (dEast * cosF - dNorth * sinF) * scale
                    ry = (dEast * sinF + dNorth * cosF) * scale
                else
                    rx = dEast * scale
                    ry = dNorth * scale
                end
                if math.abs(rx) <= halfW - 6 and math.abs(ry) <= halfW - 6 then
                    local r2 = rx * rx + ry * ry
                    count = count + 1
                    if count > maxDots then break end
                    local dot = mmPathDots[count]
                    if not dot then
                        dot = mmPathOverlay:CreateTexture(nil, "OVERLAY")
                        dot:SetTexture(dotTex)
                        dot:SetBlendMode("ADD")
                        mmPathDots[count] = dot
                    end
                    local wave = 0.5 + 0.5 * math.sin(now * (isCoarse and 3.0 or 5.0) - count * 0.55)
                    local sz = (isCoarse and 4.2 or 5) + wave * 2.2
                    dot:SetSize(sz, sz)
                    dot:ClearAllPoints()
                    dot:SetPoint("CENTER", mmPathOverlay, "CENTER", rx, ry)
                    if isCoarse then
                        dot:SetVertexColor(0.95, 0.78, 0.35)
                        dot:SetAlpha(r2 < 144 and 0.25 or 0.55)
                    else
                        dot:SetVertexColor(0.45 + 0.55 * wave, 0.90, 0.55 + 0.45 * (1 - wave))
                        dot:SetAlpha(r2 < 144 and 0.35 or (0.68 + 0.32 * wave))
                    end
                    dot:Show()
                end
                pos = pos + spacingYds
            end
            carry = pos - segLen
            if count >= maxDots then break end
        end
    end
    for i = count + 1, #mmPathDots do mmPathDots[i]:Hide() end
end

local function OnUpdate(self, elapsed)
    self.infoElapsed = self.infoElapsed + elapsed
    if self.infoElapsed >= INFO_INTERVAL then
        self.infoElapsed = 0
        UpdateCoords()
        UpdateClock()
        local nowRotating = GetCVar("rotateMinimap") == "1"
        if nowRotating ~= rotating then
            rotating = nowRotating
            UpdateNorth(true)
        end
    end
    if rotating then
        self.northElapsed = self.northElapsed + elapsed
        if self.northElapsed >= NORTH_INTERVAL then
            self.northElapsed = 0
            UpdateNorth()
        end
    end
    self.pathElapsed = (self.pathElapsed or 0) + elapsed
    if self.pathElapsed >= 0.05 then
        self.pathElapsed = 0
        UpdateMagicMinimap()
    end
end

--------------------------------------------------------------------------------
-- Interação e menu de rastreamento próprio (sem UIDropDownMenu -> sem taint)
--------------------------------------------------------------------------------
local function Minimap_OnMouseWheel(self, delta)
    local zoom, levels = self:GetZoom(), self:GetZoomLevels()
    if delta > 0 and zoom < levels - 1 then
        self:SetZoom(zoom + 1)
    elseif delta < 0 and zoom > 0 then
        self:SetZoom(zoom - 1)
    end
end

local function OpenCalendar()
    if ToggleCalendar then ToggleCalendar() end
end

local trackingMenu
local TRACK_ROW, TRACK_WIDTH = 20, 200

local function RefreshTrackingMenu()
    if not (trackingMenu and trackingMenu:IsShown()) then return end
    local c = Azaath.colors
    local n = API.NumTracking()
    for i = 1, n do
        local row = trackingMenu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, trackingMenu)
            row:SetHeight(TRACK_ROW)
            row:SetPoint("TOPLEFT", trackingMenu, "TOPLEFT", 6, -6 - (i - 1) * TRACK_ROW)
            row:SetPoint("TOPRIGHT", trackingMenu, "TOPRIGHT", -6, -6 - (i - 1) * TRACK_ROW)
            row:SetHighlightTexture(Azaath.media.blank)
            local hl = row:GetHighlightTexture()
            hl:SetVertexColor(1, 1, 1)
            hl:SetAlpha(0.08)

            row.check = row:CreateTexture(nil, "ARTWORK")
            row.check:SetTexture(Azaath.media.blank)
            row.check:SetVertexColor(c.accent[1], c.accent[2], c.accent[3])
            row.check:SetWidth(6)
            row.check:SetHeight(6)
            row.check:SetPoint("LEFT", row, "LEFT", 4, 0)

            row.icon = row:CreateTexture(nil, "ARTWORK")
            row.icon:SetWidth(14)
            row.icon:SetHeight(14)
            row.icon:SetPoint("LEFT", row, "LEFT", 16, 0)
            row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

            row.text = CreateText(row, 11)
            row.text:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
            row.text:SetPoint("RIGHT", row, "RIGHT", -4, 0)
            row.text:SetJustifyH("LEFT")

            row:SetScript("OnClick", function(self)
                local _, _, active = API.TrackingInfo(self.id)
                API.SetTracking(self.id, not active)
                Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            end)
            trackingMenu.rows[i] = row
        end

        local name, texture, active = API.TrackingInfo(i)
        row.id = i
        row.icon:SetTexture(texture)
        row.text:SetText(name or "?")
        if active then
            row.check:Show()
            row.text:SetTextColor(1, 1, 1)
        else
            row.check:Hide()
            row.text:SetTextColor(c.dim[1], c.dim[2], c.dim[3])
        end
        row:Show()
    end
    for i = n + 1, #trackingMenu.rows do
        trackingMenu.rows[i]:Hide()
    end
    trackingMenu:SetHeight(12 + n * TRACK_ROW)
end

local function IsOver(f)
    if f.IsMouseOver then return f:IsMouseOver() end
    if _G.MouseIsOver then return _G.MouseIsOver(f) end
    return false
end

local function TrackingMenu_OnUpdate(self, elapsed)
    local overBtn = holder and holder.trackBtn and IsOver(holder.trackBtn)
    if IsOver(self) or IsOver(Minimap) or overBtn then
        self.idle = 0
    else
        self.idle = self.idle + elapsed
        if self.idle > 1.5 then self:Hide() end
    end
end

local function ToggleTrackingMenu(anchorBtn)
    if not trackingMenu then
        local c = Azaath.colors
        trackingMenu = CreateFrame("Frame", "AzaathUITrackingMenu", UIParent)
        trackingMenu:SetFrameStrata("DIALOG")
        trackingMenu:SetWidth(TRACK_WIDTH)
        trackingMenu:SetClampedToScreen(true)
        trackingMenu:EnableMouse(true)
        Azaath.SetBackdrop(trackingMenu, {
            bgFile = Azaath.media.blank, edgeFile = Azaath.media.blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        trackingMenu:SetBackdropColor(c.dark[1], c.dark[2], c.dark[3], 0.95)
        trackingMenu:SetBackdropBorderColor(c.gold[1], c.gold[2], c.gold[3], 0.6)
        trackingMenu.rows = {}
        trackingMenu.idle = 0
        trackingMenu:SetScript("OnUpdate", TrackingMenu_OnUpdate)
        trackingMenu:SetScript("OnShow", function(self) self.idle = 0 end)
        trackingMenu:Hide()
        tinsert(UISpecialFrames, "AzaathUITrackingMenu")
    end

    if trackingMenu:IsShown() then
        trackingMenu:Hide()
        return
    end

    trackingMenu:ClearAllPoints()
    if anchorBtn then
        trackingMenu:SetPoint("TOPRIGHT", anchorBtn, "BOTTOMLEFT", 0, -2)
    else
        local scale = UIParent:GetEffectiveScale()
        local x, y = GetCursorPosition()
        trackingMenu:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    end
    trackingMenu:Show()
    RefreshTrackingMenu()
end

local function Minimap_OnMouseUp(self, button)
    if button == "RightButton" then
        ToggleTrackingMenu()
    elseif button == "MiddleButton" then
        OpenCalendar()
    elseif Minimap_OnClick then
        Minimap_OnClick(self)
    elseif self.PingLocation then
        local x, y = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        x = x / scale - (self:GetLeft() + self:GetWidth() / 2)
        y = y / scale - (self:GetBottom() + self:GetHeight() / 2)
        self:PingLocation(x, y)
    end
end

local function HideTimeManagerButton()
    local b = _G.TimeManagerClockButton
    if b and Azaath.DisableBlizzardFrame then
        Azaath.DisableBlizzardFrame(b, { keepEvents = true })
    end
end

--------------------------------------------------------------------------------
-- Botões de addons ao redor do minimapa
--------------------------------------------------------------------------------
function Azaath.MinimapButtonRadius()
    local half = (Minimap and Minimap:GetWidth() or 170) * 0.5
    if half <= 0 then half = 85 end
    return round and (half + 8) or (half + 13)
end

function Azaath.MinimapButtonOffset(angleRad, radius)
    local r = radius or Azaath.MinimapButtonRadius()
    local dx, dy = cos(angleRad), sin(angleRad)
    if round then
        return dx * r, dy * r
    end
    local m = max(abs(dx), abs(dy))
    if m > 0.001 then
        local s = r / m
        return dx * s, dy * s
    end
    return r, 0
end

local BLIZZ_MM_BUTTONS = {
    MinimapZoomIn = true, MinimapZoomOut = true,
    MiniMapTracking = true, MiniMapTrackingButton = true,
    MiniMapWorldMapButton = true, GameTimeFrame = true,
    MiniMapBattlefieldFrame = true, MiniMapMailFrame = true,
    QueueStatusMinimapButton = true,
    GarrisonLandingPageMinimapButton = true,
    ExpansionLandingPageMinimapButton = true,
    TimeManagerClockButton = true,
    OlhoAzaathMinimapButton = true,
    AzaathUIMailButton = true,
    AzaathUITrackingButton = true,
    AzaathUICalendarButton = true,
    AzaathUISunButton = true,
    AzaathUIZoomIn = true,
    AzaathUIZoomOut = true,
}

local hookedButtons = {}
local hookedLDBI = false

local function IsAddonButton(child)
    if not (child and child.IsObjectType and child:IsObjectType("Button")) then return false end
    if child == Minimap.ZoomIn or child == Minimap.ZoomOut then return false end
    local name = child.GetName and child:GetName() or ""
    if BLIZZ_MM_BUTTONS[name] then return false end
    local w, h = child:GetWidth() or 0, child:GetHeight() or 0
    return w >= 16 and w <= 48 and h >= 16 and h <= 48
end

local function SnapAddonButton(child)
    if not (Minimap and holder and IsAddonButton(child) and not child.azaathPosLock) then return end
    if not child:IsShown() then return end

    local minLevel = (holder.decor and holder.decor:GetFrameLevel() or 3) + 7
    if (child:GetFrameLevel() or 0) < minLevel then
        child:SetFrameLevel(minLevel)
    end

    local half = (Minimap:GetWidth() or 0) * 0.5
    if half <= 0 then return end

    local ux, uy
    if child.db and type(child.db.minimapPos) == "number" then
        local a = rad(child.db.minimapPos)
        ux, uy = cos(a), sin(a)
    else
        local mx, my = Minimap:GetCenter()
        local bx, by = child:GetCenter()
        if not (mx and my and bx and by) then return end
        local dx, dy = bx - mx, by - my
        local dist = sqrt(dx * dx + dy * dy)
        if dist < half * 0.3 or dist > half * 2.5 then return end
        ux, uy = dx / dist, dy / dist
    end

    local targetR = Azaath.MinimapButtonRadius()
    local px, py
    if round then
        px, py = ux * targetR, uy * targetR
    else
        local m = max(abs(ux), abs(uy))
        local s = (m > 0.001) and (targetR / m) or targetR
        px, py = ux * s, uy * s
    end

    local mx, my = Minimap:GetCenter()
    local bx, by = child:GetCenter()
    if mx and my and bx and by and abs((bx - mx) - px) < 0.5 and abs((by - my) - py) < 0.5 then
        return
    end

    child.azaathPosLock = true
    child:ClearAllPoints()
    child:SetPoint("CENTER", Minimap, "CENTER", px, py)
    child.azaathPosLock = nil
end

local function HookAddonButton(child)
    if hookedButtons[child] then return end
    hookedButtons[child] = true
    if child.SetPoint then
        hooksecurefunc(child, "SetPoint", function(btn)
            SnapAddonButton(btn)
        end)
    end
    if child.HookScript then
        pcall(child.HookScript, child, "OnShow", function(btn)
            SnapAddonButton(btn)
        end)
    end
end

local function LayoutAddonButtons()
    if not (Minimap and Minimap:GetWidth()) then return end

    if Azaath.OlhoNS and Azaath.OlhoNS.PlaceMinimapButton then
        Azaath.OlhoNS.PlaceMinimapButton()
    end

    local LDBI = _G.LibStub and _G.LibStub("LibDBIcon-1.0", true)
    if LDBI then
        if not hookedLDBI and LDBI.Refresh then
            hookedLDBI = true
            hooksecurefunc(LDBI, "Refresh", function(_, name)
                local btn = name and _G["LibDBIcon10_" .. name]
                if btn then
                    HookAddonButton(btn)
                    SnapAddonButton(btn)
                end
            end)
        end
        if LDBI.GetButtonList and LDBI.Refresh then
            for _, name in ipairs(LDBI:GetButtonList()) do
                pcall(LDBI.Refresh, LDBI, name)
            end
        end
    end

    for _, child in ipairs({ Minimap:GetChildren() }) do
        if IsAddonButton(child) then
            HookAddonButton(child)
            SnapAddonButton(child)
        end
    end
end

--------------------------------------------------------------------------------
-- Construção (réplica fiel do minimapa Blizzard + modo quadrado opcional)
--------------------------------------------------------------------------------
local function IsRound(db)
    if Azaath.IsElegancy and Azaath.IsElegancy() then return false end
    return (db and db.shape ~= "square")
end

local function BuildHeader(size)
    local c, blank = Azaath.colors, Azaath.media.blank
    local isEleg = Azaath.IsElegancy and Azaath.IsElegancy()

    local header = CreateFrame("Frame", "AzaathUIMinimapHeader", holder)
    header:SetFrameLevel(holder.overlay:GetFrameLevel())
    header:SetSize(isEleg and (size + 2) or (size + 14), HEADER_H)
    header:SetPoint("BOTTOM", holder, "TOP", 0, isEleg and 2 or HEADER_GAP)

    local bg = header:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(header)
    local hasBgAtlas = not isEleg and ((blizzAssets.headerBg and ApplyTexInfo(bg, blizzAssets.headerBg, false))
                    or TryAtlas(bg, "ui-hud-minimap-bg", false)
                    or TryAtlas(bg, "UI-HUD-Minimap-Border-Top", false))
    if not hasBgAtlas then
        bg:Hide()
        if isEleg and Azaath.SkinElegancyBox then
            Azaath.SkinElegancyBox(header, 0.90, 0, 0, 0, 1, false)
        else
            Azaath.SetBackdrop(header, {
                bgFile = blank, edgeFile = blank, edgeSize = 1,
                insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
            header:SetBackdropColor(0.09, 0.08, 0.06, 0.92)
            header:SetBackdropBorderColor(0.55, 0.43, 0.22, 0.85)
        end
    end
    holder.header = header

    -- Lupa de rastreamento (canto esquerdo da barra superior)
    local trackBtn = CreateFrame("Button", "AzaathUITrackingButton", header)
    trackBtn:SetSize(20, 20)
    trackBtn:SetPoint("LEFT", header, "LEFT", 3, 0)
    local tBg = trackBtn:CreateTexture(nil, "BACKGROUND")
    tBg:SetAllPoints(trackBtn)
    if isEleg then
        tBg:SetTexture(blank)
        tBg:SetVertexColor(0.08, 0.08, 0.10, 0.85)
    elseif not ((blizzAssets.trackBg and ApplyTexInfo(tBg, blizzAssets.trackBg, false))
         or TryAtlas(tBg, "ui-hud-minimap-button-bg", false)) then
        tBg:SetTexture(blank)
        tBg:SetVertexColor(0.12, 0.10, 0.08, 0.7)
    end
    local tNorm = trackBtn:CreateTexture(nil, "ARTWORK")
    tNorm:SetAllPoints(trackBtn)
    if not ((blizzAssets.trackUp and ApplyTexInfo(tNorm, blizzAssets.trackUp, false))
         or TryAtlas(tNorm, "ui-hud-minimap-tracking-up", false)) then
        tNorm:SetTexture("Interface\\Minimap\\Tracking\\None")
        tNorm:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local tHl = trackBtn:CreateTexture(nil, "HIGHLIGHT")
    tHl:SetAllPoints(trackBtn)
    if not ((blizzAssets.trackHl and ApplyTexInfo(tHl, blizzAssets.trackHl, false))
         or TryAtlas(tHl, "ui-hud-minimap-tracking-mouseover", false)) then
        tHl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        tHl:SetBlendMode("ADD")
    end
    trackBtn:RegisterForClicks("AnyUp")
    trackBtn:SetScript("OnClick", function(self)
        ToggleTrackingMenu(self)
    end)
    trackBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine(_G.MINIMAP_TRACKING_TOOLTIP_NONE or Azaath.L("Rastreamento", "Tracking"), 1, 0.82, 0)
        GameTooltip:AddLine(Azaath.L("Clique para selecionar o que rastrear", "Click to select tracking"), 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    trackBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    holder.trackBtn = trackBtn

    -- Botão de calendário (canto direito da barra superior)
    local calBtn = CreateFrame("Button", "AzaathUICalendarButton", header)
    calBtn:SetSize(20, 20)
    calBtn:SetPoint("RIGHT", header, "RIGHT", -3, 0)
    local cNorm = calBtn:CreateTexture(nil, "ARTWORK")
    cNorm:SetAllPoints(calBtn)
    if not ((blizzAssets.calUp and ApplyTexInfo(cNorm, blizzAssets.calUp, false))
         or TryAtlas(cNorm, "ui-hud-minimap-calendar-up", false)) then
        cNorm:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
        cNorm:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local cHl = calBtn:CreateTexture(nil, "HIGHLIGHT")
    cHl:SetAllPoints(calBtn)
    if not ((blizzAssets.calHl and ApplyTexInfo(cHl, blizzAssets.calHl, false))
         or TryAtlas(cHl, "ui-hud-minimap-calendar-mouseover", false)) then
        cHl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        cHl:SetBlendMode("ADD")
    end
    calBtn:SetScript("OnClick", OpenCalendar)
    calBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine(_G.GAMETIME_TOOLTIP_TOGGLE_CALENDAR or Azaath.L("Calendário", "Calendar"), 1, 0.82, 0)
        GameTooltip:Show()
    end)
    calBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    holder.calBtn = calBtn
end

local function BuildMailButton()
    local mail = CreateFrame("Button", "AzaathUIMailButton", holder.overlay)
    local mailIcon = mail:CreateTexture(nil, "ARTWORK")
    mailIcon:SetPoint("CENTER", mail, "CENTER")
    mail.icon = mailIcon

    local blizzMail = _G.MinimapCluster and _G.MinimapCluster.IndicatorFrame and _G.MinimapCluster.IndicatorFrame.MailFrame
    local atlas
    if blizzMail then
        if blizzMail.MailIcon and blizzMail.MailIcon.GetAtlas then
            atlas = blizzMail.MailIcon:GetAtlas()
        elseif blizzMail.GetRegions then
            for _, reg in ipairs({ blizzMail:GetRegions() }) do
                if reg and reg.GetAtlas then
                    local a = reg:GetAtlas()
                    if a and a ~= "" then atlas = a break end
                end
            end
        end
    end
    if not atlas and _G.MiniMapMailIcon and _G.MiniMapMailIcon.GetAtlas then
        atlas = _G.MiniMapMailIcon:GetAtlas()
    end
    atlas = atlas or "ui-hud-minimap-mail-up"

    local usedAtlas = false
    if mailIcon.SetAtlas then
        local ok, res = pcall(mailIcon.SetAtlas, mailIcon, atlas, true)
        if ok and res ~= false then
            local aw, ah = mailIcon:GetSize()
            if (not aw or aw <= 0) and _G.C_Texture and C_Texture.GetAtlasInfo then
                local info = C_Texture.GetAtlasInfo(atlas)
                if info then aw, ah = info.width, info.height end
            end
            if aw and ah and aw > 0 and ah > 0 then
                usedAtlas = true
                local w, h = aw, ah
                if w < 34 then
                    h = ah * (34 / aw)
                    w = 34
                elseif w > 42 then
                    h = ah * (38 / aw)
                    w = 38
                end
                mail:SetSize(w, h)
                mailIcon:ClearAllPoints()
                mailIcon:SetAllPoints(mail)
                local hl = mail:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints(mail)
                local hoverAtlas = atlas:find("%-up$") and atlas:gsub("%-up$", "-mouseover") or "ui-hud-minimap-mail-mouseover"
                local hok, hres = pcall(hl.SetAtlas, hl, hoverAtlas, false)
                if not (hok and hres ~= false) then
                    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
                    hl:SetBlendMode("ADD")
                end
            end
        end
    end

    if not usedAtlas then
        mail:SetSize(31, 31)
        local bg = mail:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
        bg:SetSize(20, 20)
        bg:SetPoint("TOPLEFT", mail, "TOPLEFT", 7, -5)
        mailIcon:ClearAllPoints()
        mailIcon:SetSize(18, 18)
        mailIcon:SetPoint("TOPLEFT", mail, "TOPLEFT", 7, -6)
        mailIcon:SetTexture((_G.MiniMapMailIcon and _G.MiniMapMailIcon:GetTexture()) or "Interface\\Icons\\INV_Letter_15")
        mailIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local ringTex = mail:CreateTexture(nil, "OVERLAY")
        ringTex:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ringTex:SetSize(53, 53)
        ringTex:SetPoint("TOPLEFT", mail, "TOPLEFT", 0, 0)
        mail:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    end

    mail:SetScript("OnEnter", function(self) UpdateMailTooltip(self) end)
    mail:SetScript("OnLeave", function() GameTooltip:Hide() end)
    mail:Hide()
    holder.mail = mail
end

local function BuildDecor(size)
    local c, blank = Azaath.colors, Azaath.media.blank

    -- decor (nível 3) acima do mapa (2), mas abaixo do overlay (6) e dos botões de addons (10+)
    local decor = CreateFrame("Frame", nil, holder)
    decor:SetAllPoints(holder)
    decor:SetFrameLevel(Minimap:GetFrameLevel() + 1)
    holder.decor = decor

    local overlay = CreateFrame("Frame", nil, holder)
    overlay:SetAllPoints(holder)
    overlay:SetFrameLevel(Minimap:GetFrameLevel() + 4)
    holder.overlay = overlay

    -- Anel / bússola original da Blizzard (capturados antes de ocultar o cluster)
    local blizzRing = decor:CreateTexture(nil, "ARTWORK")
    blizzRing:SetPoint("CENTER", holder, "CENTER")
    local hasBlizzRing = (blizzAssets.ring and ApplyTexInfo(blizzRing, blizzAssets.ring, false))
                      or TryAtlas(blizzRing, "ui-hud-minimap-frame", false)
    if not hasBlizzRing then blizzRing:Hide() end
    holder.blizzRing = blizzRing
    holder.hasBlizzRing = hasBlizzRing

    local blizzCompass = decor:CreateTexture(nil, "OVERLAY")
    blizzCompass:SetPoint("CENTER", holder, "CENTER")
    local hasBlizzCompass = (blizzAssets.compass and ApplyTexInfo(blizzCompass, blizzAssets.compass, false))
                         or TryAtlas(blizzCompass, "ui-hud-minimap-compass", false)
    if not hasBlizzCompass then blizzCompass:Hide() end
    holder.blizzCompass = blizzCompass
    holder.hasBlizzCompass = hasBlizzCompass

    -- Fallback do anel quando nenhum atlas da Blizzard existir (ex.: 3.3.5a)
    local ring = decor:CreateTexture(nil, "ARTWORK")
    ring:SetTexture(MEDIA .. "Ring")
    ring:SetVertexColor(0.68, 0.54, 0.31)
    ring:SetAlpha(0.95)
    ring:SetPoint("CENTER", holder, "CENTER")
    holder.ring = ring

    -- Moldura do modo quadrado
    local isEleg = Azaath.IsElegancy and Azaath.IsElegancy()
    local border = CreateFrame("Frame", nil, decor)
    if isEleg then
        border:SetPoint("TOPLEFT", holder, "TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 1, -1)
        Azaath.SetBackdrop(border, {
            bgFile = nil, edgeFile = blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        border:SetBackdropBorderColor(0, 0, 0, 1)
    else
        border:SetPoint("TOPLEFT", holder, "TOPLEFT", -3, 3)
        border:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 3, -3)
        Azaath.SetBackdrop(border, {
            bgFile = nil, edgeFile = blank, edgeSize = 2,
            insets = { left = 2, right = 2, top = 2, bottom = 2 },
        })
        border:SetBackdropBorderColor(0.58, 0.45, 0.24, 0.95)
        local innerBorder = CreateFrame("Frame", nil, border)
        innerBorder:SetPoint("TOPLEFT", border, "TOPLEFT", 2, -2)
        innerBorder:SetPoint("BOTTOMRIGHT", border, "BOTTOMRIGHT", -2, 2)
        Azaath.SetBackdrop(innerBorder, {
            bgFile = nil, edgeFile = blank, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        innerBorder:SetBackdropBorderColor(0.08, 0.07, 0.05, 0.9)
    end
    holder.border = border

    -- Botão de hora do dia (sol/lua azul na borda superior direita do modo redondo)
    if blizzAssets.sun then
        local sunBtn = CreateFrame("Button", "AzaathUISunButton", overlay)
        sunBtn:SetSize(32, 32)
        local sTex = sunBtn:CreateTexture(nil, "ARTWORK")
        sTex:SetAllPoints(sunBtn)
        ApplyTexInfo(sTex, blizzAssets.sun, false)
        sunBtn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        sunBtn:SetScript("OnClick", OpenCalendar)
        sunBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
            local h, m = GetGameTime()
            GameTooltip:AddLine(format(Azaath.L("Horário do servidor: %02d:%02d", "Server time: %02d:%02d"), h, m), 1, 1, 1)
            GameTooltip:AddLine(Azaath.L("Clique: calendário", "Click: calendar"), 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        sunBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
        holder.sunBtn = sunBtn
    end

    -- Botões de zoom (+ / −) no modo quadrado
    local zoomIn = CreateFrame("Button", "AzaathUIZoomIn", overlay)
    zoomIn:SetSize(18, 18)
    zoomIn:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -4, -4)
    Azaath.SetBackdrop(zoomIn, {
        bgFile = blank, edgeFile = blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    if isEleg then
        zoomIn:SetBackdropColor(0.06, 0.06, 0.075, 0.90)
        zoomIn:SetBackdropBorderColor(0, 0, 0, 1)
    else
        zoomIn:SetBackdropColor(0.10, 0.09, 0.07, 0.85)
        zoomIn:SetBackdropBorderColor(0.58, 0.45, 0.24, 0.85)
    end
    local tIn = CreateText(zoomIn, 12)
    tIn:SetPoint("CENTER", zoomIn, "CENTER", 0, 0)
    tIn:SetText("+")
    if isEleg then
        tIn:SetTextColor(1, 1, 1)
    else
        tIn:SetTextColor(c.accent[1], c.accent[2], c.accent[3])
    end
    zoomIn:SetScript("OnClick", function()
        local z = Minimap:GetZoom()
        if z < Minimap:GetZoomLevels() - 1 then
            Minimap:SetZoom(z + 1)
            Azaath.PlaySound("igMiniMapZoomIn")
        end
    end)
    holder.zoomIn = zoomIn

    local zoomOut = CreateFrame("Button", "AzaathUIZoomOut", overlay)
    zoomOut:SetSize(18, 18)
    zoomOut:SetPoint("TOPRIGHT", zoomIn, "BOTTOMRIGHT", 0, -2)
    Azaath.SetBackdrop(zoomOut, {
        bgFile = blank, edgeFile = blank, edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    if isEleg then
        zoomOut:SetBackdropColor(0.06, 0.06, 0.075, 0.90)
        zoomOut:SetBackdropBorderColor(0, 0, 0, 1)
    else
        zoomOut:SetBackdropColor(0.10, 0.09, 0.07, 0.85)
        zoomOut:SetBackdropBorderColor(0.58, 0.45, 0.24, 0.85)
    end
    local tOut = CreateText(zoomOut, 12)
    tOut:SetPoint("CENTER", zoomOut, "CENTER", 0, 0)
    tOut:SetText("−")
    if isEleg then
        tOut:SetTextColor(1, 1, 1)
    else
        tOut:SetTextColor(c.accent[1], c.accent[2], c.accent[3])
    end
    zoomOut:SetScript("OnClick", function()
        local z = Minimap:GetZoom()
        if z > 0 then
            Minimap:SetZoom(z - 1)
            Azaath.PlaySound("igMiniMapZoomOut")
        end
    end)
    holder.zoomOut = zoomOut

    -- Marcador "N" (usado quando não houver bússola nativa da Blizzard ou no modo quadrado)
    northBacking = overlay:CreateTexture(nil, "ARTWORK")
    northBacking:SetTexture(MEDIA .. "Glow")
    northBacking:SetVertexColor(c.dark[1], c.dark[2], c.dark[3])
    northBacking:SetAlpha(0.9)
    northBacking:SetSize(18, 18)

    north = CreateText(overlay, 11)
    north:SetText("N")
    north:SetTextColor(c.accent[1], c.accent[2], c.accent[3])

    diffText = CreateText(overlay, 11)

    local mapBackdrop = holder:CreateTexture(nil, "ARTWORK")
    mapBackdrop:SetPoint("CENTER", holder, "CENTER")
    holder.mapBackdrop = mapBackdrop

    BuildHeader(size)
    BuildMailButton()

    return decor
end

local function LayoutDecor(size, db)
    local overT = HEADER_H + HEADER_GAP
    holder.overTop = overT
    holder:ClearAllPoints()
    holder:SetPoint("TOPRIGHT", Azaath.root, "TOPRIGHT", db.offsetX or -24, (db.offsetY or -24) - overT)
    if Azaath.ClampToScreen then Azaath.ClampToScreen(holder) end

    local isEleg = Azaath.IsElegancy and Azaath.IsElegancy()
    if holder.header then
        holder.header:SetWidth(isEleg and (size + 2) or (size + 14))
        holder.header:ClearAllPoints()
        holder.header:SetPoint("BOTTOM", holder, "TOP", 0, isEleg and 2 or HEADER_GAP)
    end

    if round then
        local ringScale = RING_SCALE
        if blizzAssets.ring and blizzAssets.ring.w and origMapWidth > 0 then
            ringScale = blizzAssets.ring.w / origMapWidth
        elseif blizzAssets.compass and blizzAssets.compass.w and origMapWidth > 0 then
            ringScale = blizzAssets.compass.w / origMapWidth
        end
        if ringScale < 1.02 or ringScale > 1.35 then ringScale = RING_SCALE end

        if holder.hasBlizzRing then
            holder.blizzRing:SetSize(size * ringScale, size * ringScale)
            holder.blizzRing:Show()
        else
            holder.blizzRing:Hide()
        end
        if holder.hasBlizzCompass then
            local cScale = ringScale
            if blizzAssets.compass and blizzAssets.compass.w and origMapWidth > 0 then
                cScale = blizzAssets.compass.w / origMapWidth
            end
            holder.blizzCompass:SetSize(size * cScale, size * cScale)
            holder.blizzCompass:Show()
        else
            holder.blizzCompass:Hide()
        end

        if holder.hasBlizzRing or holder.hasBlizzCompass then
            holder.ring:Hide()
        else
            holder.ring:SetSize(size * 1.04, size * 1.04)
            holder.ring:Show()
        end

        if holder.hasBlizzCompass then
            north:Hide()
            northBacking:Hide()
        else
            north:Show()
            northBacking:Show()
        end

        if holder.sunBtn then
            local ang = rad(45)
            local r = size * 0.45
            holder.sunBtn:ClearAllPoints()
            holder.sunBtn:SetPoint("CENTER", holder, "CENTER", cos(ang) * r, sin(ang) * r)
            holder.sunBtn:Show()
        end

        holder.border:Hide()
        holder.zoomIn:Hide()
        holder.zoomOut:Hide()
        northRadius = size * 0.495
        holder.leftPad = 24
        holder.belowHeight = 28
    else
        holder.blizzRing:Hide()
        holder.blizzCompass:Hide()
        holder.ring:Hide()
        if holder.sunBtn then holder.sunBtn:Hide() end
        holder.border:Show()
        holder.zoomIn:Show()
        holder.zoomOut:Show()
        north:Show()
        northBacking:Show()
        northRadius = size * 0.49
        holder.leftPad = 28
        holder.belowHeight = 28
    end

    if holder.mapBackdrop then
        holder.mapBackdrop:SetSize(size, size)
        holder.mapBackdrop:SetTexture(round and "Interface\\Minimap\\UI-Minimap-Background" or Azaath.media.blank)
        holder.mapBackdrop:SetVertexColor(0, 0, 0, 1)
        holder.mapBackdrop:Show()
    end

    diffText:ClearAllPoints()
    diffText:SetPoint("TOPLEFT", holder, "TOPLEFT", round and 4 or 6, round and -4 or -6)

    -- Zona e relógio ficam sempre na barra superior estilo Blizzard
    zoneText:ClearAllPoints()
    zoneText:SetParent(holder.header)
    zoneText:SetPoint("LEFT", holder.trackBtn, "RIGHT", 6, 0)
    zoneText:SetPoint("RIGHT", db.showClock and clockText or holder.calBtn, "LEFT", -6, 0)
    zoneText:SetHeight(14)
    zoneText:SetJustifyH("LEFT")

    clockText:ClearAllPoints()
    clockText:SetParent(holder.header)
    clockText:SetPoint("RIGHT", holder.calBtn, "LEFT", -5, 0)
    clockText:SetTextColor(Azaath.colors.cream[1], Azaath.colors.cream[2], Azaath.colors.cream[3])

    -- Coordenadas centralizadas logo abaixo do minimapa (como na captura)
    coordText:ClearAllPoints()
    coordText:SetParent(holder.overlay)
    coordText:SetPoint("TOP", holder, "BOTTOM", 0, round and -6 or -7)
    coordText:SetTextColor(Azaath.colors.cream[1], Azaath.colors.cream[2], Azaath.colors.cream[3])

    if db.showCoords then coordText:Show() else coordText:Hide() end
    if db.showClock then
        clockText:Show()
        if holder.clockClick then holder.clockClick:Show() end
        lastClock = nil
        UpdateClock()
    else
        clockText:Hide()
        if holder.clockClick then holder.clockClick:Hide() end
    end

    if holder.mail then
        holder.mail:ClearAllPoints()
        if round then
            -- Sob a lupa de rastreamento, igual à captura original da Blizzard
            holder.mail:SetPoint("TOPLEFT", holder.header, "BOTTOMLEFT", 4, -2)
        else
            holder.mail:SetPoint("TOPRIGHT", holder, "BOTTOMLEFT", -6, 24)
        end
    end

    UpdateZone()
    UpdateDifficulty()
    UpdateMail()
end

local function BelowHeight()
    return (holder and holder.belowHeight) or 28
end

local function PlaceCluster(size, db)
    if not MinimapCluster then return end
    local bottom = -(db.offsetY or -24) + (holder.overTop or 0) + size + BelowHeight()
    MinimapCluster:ClearAllPoints()
    MinimapCluster:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0,
        -max(0, bottom - MinimapCluster:GetHeight() + 8))
end

local function BuildInfo(size, db)
    zoneText = CreateText(holder.header, 12)
    coordText = CreateText(holder.overlay, 11)
    if not db.showCoords then coordText:Hide() end

    clockText = CreateText(holder.header, 11)

    local click = CreateFrame("Button", "AzaathUIMinimapClock", holder.header)
    click:SetSize(44, 16)
    click:SetPoint("CENTER", clockText, "CENTER", 0, 0)
    click:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    click:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            OpenCalendar()
        elseif TimeManager_Toggle then
            TimeManager_Toggle()
        end
    end)
    click:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        local h, m = GetGameTime()
        GameTooltip:AddLine(format(Azaath.L("Horário do servidor: %02d:%02d", "Server time: %02d:%02d"), h, m), 1, 1, 1)
        GameTooltip:AddLine(Azaath.L("Clique: relógio e cronômetro", "Click: clock & stopwatch"), 0.8, 0.8, 0.8)
        GameTooltip:AddLine(Azaath.L("Clique direito: calendário", "Right-click: calendar"), 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    click:SetScript("OnLeave", function() GameTooltip:Hide() end)
    holder.clockClick = click
    if not db.showClock then
        clockText:Hide()
        click:Hide()
    end
end

function M:ApplyLayout()
    if not holder then return end
    local db = self.db
    if not db then return end
    if not db.enabled then
        holder:Hide()
        return
    end
    holder:Show()

    round = IsRound(db)

    local size = db.size or 170
    local scale = (db.scale and db.scale > 0) and db.scale or 1

    holder:SetScale(scale)
    holder:SetSize(size, size)

    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", holder, "CENTER")
    Minimap:SetSize(size, size)
    Minimap:SetMaskTexture(round and ROUND_MASK or SQUARE_MASK)

    local backdrop = _G.MinimapBackdrop
    if backdrop then backdrop:Hide() if Azaath.hider then backdrop:SetParent(Azaath.hider) end end
    local mb = _G.MinimapBorder
    if mb then mb:Hide() end
    local mt = _G.MiniMapTracking
    if mt then mt:Hide() if Azaath.hider then mt:SetParent(Azaath.hider) end end

    local zoom = Minimap:GetZoom()
    Minimap:SetZoom(zoom > 0 and zoom - 1 or zoom + 1)
    Minimap:SetZoom(zoom)

    if zoneText then
        LayoutDecor(size, db)
        PlaceCluster(size, db)
    end

    UpdateNorth(true)
    Azaath.AnchorIndicators(_G.AzaathUIIndicators)
    LayoutAddonButtons()

    local qt = Azaath:GetModule("QuestTracker")
    if qt and qt.ApplyAnchor then qt:ApplyAnchor() end
    local auras = Azaath:GetModule("Auras")
    if auras and auras.ApplyLayout then auras:ApplyLayout() end
end

function M:Build()
    local db = self.db
    round = IsRound(db)
    local size = db.size or 170

    origMapWidth = Minimap:GetWidth() or size
    if origMapWidth <= 0 then origMapWidth = size end
    CaptureBlizzardAssets()

    holder = CreateFrame("Frame", "AzaathUIMinimap", Azaath.root)
    holder:SetFrameStrata("LOW")
    holder:SetFrameLevel(1)
    holder:SetScale((db.scale and db.scale > 0) and db.scale or 1)
    holder:SetSize(size, size)
    holder:SetPoint("TOPRIGHT", Azaath.root, "TOPRIGHT", db.offsetX or -24, (db.offsetY or -24) - (HEADER_H + HEADER_GAP))
    if Azaath.ClampToScreen then Azaath.ClampToScreen(holder) end

    Minimap:SetParent(holder)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("CENTER", holder, "CENTER")
    Minimap:SetSize(size, size)
    Minimap:SetFrameStrata("LOW")
    Minimap:SetFrameLevel(2)
    Minimap:SetMaskTexture(round and ROUND_MASK or SQUARE_MASK)
    Minimap:EnableMouseWheel(true)
    Minimap:SetScript("OnMouseWheel", Minimap_OnMouseWheel)
    Minimap:SetScript("OnMouseUp", Minimap_OnMouseUp)

    for _, name in ipairs({
        "MinimapBackdrop", "MinimapBorder", "MinimapBorderTop",
        "MiniMapTracking", "MiniMapTrackingButton", "MiniMapTrackingBorder", "MiniMapTrackingIcon",
        "MiniMapWorldMapButton", "MinimapZoomIn", "MinimapZoomOut",
        "MinimapZoneTextButton", "GameTimeFrame", "MinimapNorthTag",
    }) do
        local f = _G[name]
        if f then
            if f.UnregisterAllEvents then f:UnregisterAllEvents() end
            f:Hide()
            if f.SetParent and Azaath.hider then f:SetParent(Azaath.hider) end
        end
    end
    for _, f in ipairs({ Minimap.ZoomIn, Minimap.ZoomOut }) do
        if f then
            if f.UnregisterAllEvents then pcall(f.UnregisterAllEvents, f) end
            f:Hide()
            if f.SetParent and Azaath.hider then pcall(f.SetParent, f, Azaath.hider) end
        end
    end
    for _, region in ipairs({ Minimap:GetRegions() }) do
        if region and region.IsObjectType and region:IsObjectType("Texture") then
            local tex = region:GetTexture()
            local atlas = region.GetAtlas and region:GetAtlas() or ""
            if (type(tex) == "string" and (tex:find("Border") or tex:find("Corner") or tex:find("Compass")))
            or (type(atlas) == "string" and (atlas:find("minimap%-frame") or atlas:find("minimap%-compass"))) then
                region:SetTexture(nil)
                region:Hide()
            end
        end
    end

    local zoom = Minimap:GetZoom()
    Minimap:SetZoom(zoom > 0 and zoom - 1 or zoom + 1)
    Minimap:SetZoom(zoom)

    BuildDecor(size)
    BuildInfo(size, db)

    _G.GetMinimapShape = function() return round and "ROUND" or "SQUARE" end

    LayoutDecor(size, db)
    PlaceCluster(size, db)

    Azaath.AnchorIndicators(_G.AzaathUIIndicators)
    HideTimeManagerButton()
    LayoutAddonButtons()

    holder.infoElapsed, holder.northElapsed = INFO_INTERVAL, 0
    holder:SetScript("OnUpdate", OnUpdate)

    rotating = GetCVar("rotateMinimap") == "1"
    UpdateNorth(true)
    SyncMapZone()
    UpdateZone()
    UpdateDifficulty()
    UpdateMail()
end

--------------------------------------------------------------------------------
-- Eventos
--------------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, arg1)
    if event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD" then
        SyncMapZone()
        UpdateZone()
        UpdateDifficulty()
        if event == "PLAYER_ENTERING_WORLD" then
            UpdateMail()
            LayoutAddonButtons()
            if C_Timer and C_Timer.After then
                C_Timer.After(0.5, function()
                    LayoutAddonButtons()
                    UpdateMail()
                end)
                C_Timer.After(2.0, LayoutAddonButtons)
            end
        end
    elseif event == "ZONE_CHANGED" or event == "ZONE_CHANGED_INDOORS" then
        UpdateZone()
    elseif event == "PLAYER_DIFFICULTY_CHANGED" or event == "UPDATE_INSTANCE_INFO" then
        UpdateDifficulty()
    elseif event == "UPDATE_PENDING_MAIL" or event == "MAIL_INBOX_UPDATE" or event == "MAIL_CLOSED" then
        UpdateMail()
    elseif event == "MINIMAP_UPDATE_TRACKING" then
        RefreshTrackingMenu()
    elseif event == "UI_SCALE_CHANGED" or event == "EDIT_MODE_LAYOUTS_UPDATED" then
        M:ApplyLayout()
    elseif event == "ADDON_LOADED" then
        if arg1 == "Blizzard_TimeManager" then HideTimeManagerButton() end
        if C_Timer and C_Timer.After then C_Timer.After(0.1, LayoutAddonButtons) end
    end
end)

--------------------------------------------------------------------------------
-- Ciclo de vida
--------------------------------------------------------------------------------
function M:OnInitialize()
    self.db = Azaath.db.minimap
    if self.db and self.db.enabled and Azaath.db and Azaath.db.hideBlizzard and Azaath.db.hideBlizzard.minimap then
        round = IsRound(self.db)
        _G.GetMinimapShape = function() return round and "ROUND" or "SQUARE" end
    end
end

function M:OnEnable()
    if not self.db.enabled then return end
    if not Azaath.db.hideBlizzard.minimap then return end

    self:Build()

    for _, e in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
                         "PLAYER_ENTERING_WORLD", "PLAYER_DIFFICULTY_CHANGED",
                         "UPDATE_INSTANCE_INFO", "MINIMAP_UPDATE_TRACKING",
                         "UPDATE_PENDING_MAIL", "MAIL_INBOX_UPDATE", "MAIL_CLOSED",
                         "UI_SCALE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED", "ADDON_LOADED" }) do
        Azaath.SafeRegister(events, e)
    end
end
