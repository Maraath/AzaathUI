--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config/Setup.lua
    Tutorial completo e assistente de configuração em 8 sessões guiadas:
      1. Boas-vindas & Perfil Ponto de Partida
      2. Visual, Skin & Escala da HUD
      3. Central de Módulos (22 módulos: AzaathUI x Blizzard)
      4. Placas de Nome, Conjuração & Combate
      5. Câmera Action, Mira & Física
      6. Mundo, Bússola, Missões & Olho de Azaath
      7. Mochila, Leilão, Saque & Chat
      8. Guia do Novo Jogador & Resumo Interativo

      * Cada sessão (1..7) possui "Pular esta sessão ->" (descarta alterações só
        daquela sessão e avança) e todas as sessões (2..8) possuem "<- Sessão
        Anterior".
      * As escolhas ficam em rascunho (S.staged) até concluir na Sessão 8.
      * Combate: nunca abre em combate; oculta ao entrar em combate e retoma
        na mesma sessão ao sair de combate.
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.ConfigUI
local M = Azaath:NewModule("Setup")

local ipairs, pairs, type, format, wipe, tostring = ipairs, pairs, type, string.format, wipe, tostring
local floor, max, min = math.floor, math.max, math.min
local C, MEDIA, L, A, ART = U.C, U.MEDIA, U.L, U.Apply, U.ART
local ICON = "Interface\\Icons\\"

local G = { W = 980, H = 700, pad = 24, headerH = 80, stepsH = 74, footerH = 60 }
local NSTEPS = 8
local CONTENT_W = G.W - G.pad * 2

--------------------------------------------------------------------------------
-- Catálogo completo dos 22 módulos substituíveis (AzaathUI x Blizzard)
--------------------------------------------------------------------------------
local MODULES = {
    { key = "actionbars",   icon = "Ability_DualWield",            hint = "setup.h.actionbars",
      paths = { "actionbars.enabled", "actionbars.stance.enabled", "actionbars.pet.enabled", "hideBlizzard.actionBars" } },
    { key = "player",       icon = "INV_Misc_Head_Human_01",       hint = "setup.h.player",
      paths = { "unitframes.player.enabled", "hideBlizzard.playerFrame" } },
    { key = "target",       icon = "Ability_Hunter_SniperShot",    hint = "setup.h.target",
      paths = { "unitframes.target.enabled", "hideBlizzard.targetFrame" } },
    { key = "pet",          icon = "Ability_Hunter_BeastCall",     hint = "setup.h.pet",
      paths = { "unitframes.pet.enabled", "hideBlizzard.petFrame" } },
    { key = "party",        icon = "Spell_Holy_PrayerOfHealing02", hint = "setup.h.party",
      paths = { "party.enabled", "hideBlizzard.partyFrames" } },
    { key = "auras",        icon = "Spell_Holy_WordFortitude",     hint = "setup.h.auras",
      paths = { "auras.playerBuffs.enabled", "auras.playerDebuffs.enabled", "hideBlizzard.buffs" } },
    { key = "nameplates",   icon = "Ability_Warrior_BattleShout",  hint = "setup.h.nameplates",
      paths = { "nameplates.enabled" } },
    { key = "castbar",      icon = "Spell_Fire_FlameBolt",         hint = "setup.h.castbar",
      paths = { "castbar.player.enabled", "castbar.target.enabled" } },
    { key = "combattext",   icon = "Ability_Warrior_Rampage",      hint = "setup.h.combattext",
      paths = { "combattext.enabled", "combattext.hideBlizzard" } },
    { key = "minimap",      icon = "INV_Misc_Spyglass_03",         hint = "setup.h.minimap",
      paths = { "minimap.enabled", "hideBlizzard.minimap" } },
    { key = "worldmap",     icon = "INV_Misc_Map_01",              hint = "setup.h.worldmap",
      paths = { "worldmap.enabled" } },
    { key = "questtracker", icon = "INV_Misc_Book_08",             hint = "setup.h.questtracker",
      paths = { "questtracker.enabled", "hideBlizzard.questTracker" } },
    { key = "inventory",    icon = "INV_Misc_Bag_08",              hint = "setup.h.inventory",
      paths = { "inventory.enabled" } },
    { key = "character",    icon = "INV_Chest_Chain_05",           hint = "setup.h.character",
      paths = { "character.enabled" } },
    { key = "sheet",        icon = "INV_Misc_Book_09",             hint = "setup.h.sheet",
      paths = { "sheet.enabled" } },
    { key = "talents",      icon = "Ability_Marksmanship",         hint = "setup.h.talents",
      paths = { "talents.enabled" } },
    { key = "spellbook",    icon = "INV_Misc_Book_11",             hint = "setup.h.spellbook",
      paths = { "spellbook.enabled" } },
    { key = "professions",  icon = "Trade_BlackSmithing",          hint = "setup.h.professions",
      paths = { "professions.enabled" } },
    { key = "dialog",       icon = "INV_Misc_Note_01",             hint = "setup.h.dialog",
      paths = { "dialog.enabled" } },
    { key = "merchant",     icon = "INV_Misc_Coin_01",             hint = "setup.h.merchant",
      paths = { "merchant.enabled" } },
    { key = "loot",         icon = "INV_Misc_Coin_02",             hint = "setup.h.loot",
      paths = { "loot.enabled" } },
    { key = "chat",         icon = "INV_Scroll_08",                hint = "setup.h.chat",
      paths = { "chat.enabled" } },
}

local LIVE = { skin = true, ["actionbars.layout"] = true, scale = true }
local RELOAD = { skin = true, ["actionbars.layout"] = true }
local ONCOMMIT = {}

local CAM_KEYS = { "AZAATH_MOUSELOOK", "INTERACTTARGET", "AZAATH_RADIALMENU" }

local FULL_FEATURES = {
    "compass.enabled", "experience.enabled", "micromenu.enabled", "castbar.world.enabled",
    "questnav.magicPath", "questnav.worldMarker", "questnav.compassPin",
    "loot.autoLoot", "loot.feed", "lootRolls.enabled", "lootBeam.enabled", "lootCelebration.enabled",
    "npcCamera.enabled", "olho.enabled", "skins.itemCard", "skins.tooltips", "skins.popups",
    "merchant.autoRepair", "combattext.enabled",
}

local CLASSIC_FEATURES = {
    "questnav.magicPath", "questnav.worldMarker", "olho.enabled", "skins.itemCard",
    "loot.autoLoot", "merchant.autoRepair",
}
local CLASSIC_MODS = {
    minimap = true, worldmap = true, questtracker = true, inventory = true, character = true,
    sheet = true, talents = true, spellbook = true, professions = true, dialog = true,
    merchant = true, loot = true, chat = true,
}

local STEP_PATHS = {}

--------------------------------------------------------------------------------
-- Estado do assistente e rascunho
--------------------------------------------------------------------------------
local S = {
    staged = {}, snapshots = {}, keySnaps = {}, skipped = {}, visited = {},
    step = 1, profile = "full",
    resumeAfterCombat = false, pendingOpen = false, combatHide = false,
}
local W, pages, stepBtns, stepSegs, header, footer = {}, {}, {}, {}, {}, {}
local win, shade
local RefreshAll, ShowStep, Localize

local function DBGet(path)
    local t, k = U.Resolve(path, Azaath.db)
    if t then return t[k] end
end

local function Get(path)
    local v = S.staged[path]
    if v ~= nil then return v end
    return DBGet(path)
end

local function Stage(path, v, quiet)
    if v == DBGet(path) then S.staged[path] = nil else S.staged[path] = v end
    if not quiet and RefreshAll then RefreshAll() end
end

local function IsAddon(m) return Get(m.paths[1]) and true or false end

local function SetModule(m, on, quiet)
    for _, p in ipairs(m.paths) do Stage(p, on and true or false, true) end
    if not quiet and RefreshAll then RefreshAll() end
end

local function ModChanged(m)
    for _, p in ipairs(m.paths) do if S.staged[p] ~= nil then return true end end
    return false
end

local function ReloadCount()
    local n = 0
    for _, m in ipairs(MODULES) do if ModChanged(m) then n = n + 1 end end
    for p in pairs(RELOAD) do if S.staged[p] ~= nil then n = n + 1 end end
    return n
end

local function SetAllModules(on)
    for _, m in ipairs(MODULES) do SetModule(m, on, true) end
    if RefreshAll then RefreshAll() end
end

local function CamPreset()
    return Get("actioncam.enabled") and "classic" or "off"
end

local function SetCamPreset(v, quiet)
    Stage("actioncam.enabled", v ~= "off", true)
    if not quiet and RefreshAll then RefreshAll() end
end

local function ApplyProfile(kind)
    S.profile = kind
    wipe(S.staged)
    wipe(S.snapshots)
    if kind == "custom" then
        if RefreshAll then RefreshAll() end
        return
    end
    if kind == "classic" then
        for _, m in ipairs(MODULES) do SetModule(m, CLASSIC_MODS[m.key] == true, true) end
        for _, p in ipairs(FULL_FEATURES) do Stage(p, false, true) end
        for _, p in ipairs(CLASSIC_FEATURES) do Stage(p, true, true) end
        Stage("skin", "blizzard", true)
        Stage("actionbars.layout", "blizzard", true)
        Stage("actionbars.style", "blizzard", true)
        Stage("inventory.style", "classic", true)
        Stage("micromenu.style", "tabletop", true)
        Stage("nameplates.style", "blizzard", true)
        Stage("minimap.shape", "round", true)
        SetCamPreset("off", true)
    else
        for _, m in ipairs(MODULES) do SetModule(m, true, true) end
        for _, p in ipairs(FULL_FEATURES) do Stage(p, true, true) end
        if kind == "bdo" then
            Stage("skin", "bdo", true)
            Stage("actionbars.layout", "az", true)
            Stage("actionbars.style", "bdo", true)
            Stage("inventory.style", "azaath", true)
            Stage("micromenu.style", "bdo", true)
            Stage("nameplates.style", "zerker", true)
            SetCamPreset("classic", true)
        else
            Stage("skin", "modern", true)
            Stage("actionbars.layout", "az", true)
            Stage("actionbars.style", "azaath", true)
            Stage("inventory.style", "azaath", true)
            Stage("micromenu.style", "azaath", true)
            Stage("nameplates.style", "azaath", true)
            SetCamPreset("classic", true)
        end
    end
    if RefreshAll then RefreshAll() end
end

local function CaptureStepSnapshot(i)
    if S.snapshots[i] then return end
    local snap = {}
    if i == 1 then
        snap._profile = S.profile
        for p, v in pairs(S.staged) do snap[p] = v end
        S.snapshots[i] = snap
        return
    end
    if i == 3 then
        for _, m in ipairs(MODULES) do
            for _, p in ipairs(m.paths) do snap[p] = Get(p) end
        end
        S.snapshots[i] = snap
        return
    end
    for _, p in ipairs(STEP_PATHS[i] or {}) do snap[p] = Get(p) end
    if i == 5 then
        local ks = {}
        for _, cmd in ipairs(CAM_KEYS) do ks[cmd] = _G.GetBindingKey and _G.GetBindingKey(cmd) or "" end
        S.keySnaps[i] = ks
    end
    S.snapshots[i] = snap
end

local function RevertStepSnapshot(i)
    local snap = S.snapshots[i]
    if not snap then return end
    if i == 1 then
        S.profile = snap._profile or S.profile
        wipe(S.staged)
        for p, v in pairs(snap) do
            if p ~= "_profile" and v ~= DBGet(p) then S.staged[p] = v end
        end
        return
    end
    for p, val in pairs(snap) do Stage(p, val, true) end
    if i == 5 and S.keySnaps[i] and U.SetBindingKey and not InCombatLockdown() then
        for cmd, key in pairs(S.keySnaps[i]) do
            local cur = _G.GetBindingKey and _G.GetBindingKey(cmd) or ""
            if cur ~= key then U.SetBindingKey(cmd, key ~= "" and key or nil) end
        end
    end
end

local function Write(path, v)
    local t, k = U.Resolve(path)
    if t then t[k] = v end
end

local function SafeApply(fn, v)
    local ok, err = pcall(fn, v)
    if not ok and Azaath.LogError then Azaath.LogError("AzaathUI setup " .. tostring(err)) end
end

local function Commit()
    if InCombatLockdown() then return false end
    local needReload = ReloadCount() > 0
    local calls, called = {}, {}
    for path, v in pairs(S.staged) do
        if not LIVE[path] then
            Write(path, v)
            local fn = ONCOMMIT[path]
            if fn and not called[fn] then called[fn] = true; calls[#calls + 1] = { fn, v } end
        end
    end
    for _, c in ipairs(calls) do SafeApply(c[1], c[2]) end
    if S.staged.skin ~= nil then
        Write("skin", S.staged.skin)
        -- O assistente já definiu o conjunto dele; a normalização única de
        -- "skin = tema completo" (Core) não deve sobrescrever essas escolhas.
        Azaath.db.themeLookV1 = true
        SafeApply(A.Layout)
    end
    if S.staged["actionbars.layout"] ~= nil then
        Write("actionbars.layout", S.staged["actionbars.layout"])
        SafeApply(A.Layout)
    end
    if S.staged.scale ~= nil then
        Write("scale", S.staged.scale)
        SafeApply(A.Scale)
    end
    wipe(S.staged)
    wipe(S.snapshots)
    local s = Azaath.db.setup
    s.seen, s.done = true, true
    if U.RefreshVisible then U.RefreshVisible() end
    return needReload
end

--------------------------------------------------------------------------------
-- Utilidades visuais
--------------------------------------------------------------------------------
local function Fade(f, to, dur, done)
    f.fFrom, f.fTo, f.fT, f.fDur, f.fDone = f:GetAlpha(), to, 0, dur or 0.2, done
    f:SetScript("OnUpdate", function(self, e)
        self.fT = self.fT + e
        local p = min(1, self.fT / self.fDur)
        p = 1 - (1 - p) * (1 - p)
        self:SetAlpha(self.fFrom + (self.fTo - self.fFrom) * p)
        if self.slideY and self.slideParent then
            local y = self.slideY * (1 - p)
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", self.slideParent, "TOPLEFT", 0, -y)
            self:SetPoint("BOTTOMRIGHT", self.slideParent, "BOTTOMRIGHT", 0, -y)
        end
        if p >= 1 then
            self:SetScript("OnUpdate", nil)
            local d = self.fDone
            self.fDone = nil
            if d then d(self) end
        end
    end)
end

local function Upper(s) return Azaath.Upper and Azaath.Upper(s) or s end

local function IconBox(parent, size, path)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    U.Box(f, C.bg, 1, C.gold, 0.5)
    f.tex = U.Tex(f, "ARTWORK", path)
    f.tex:SetPoint("TOPLEFT", 2, -2)
    f.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return f
end

local function Plate(parent, alpha)
    local card = CreateFrame("Frame", nil, parent)
    U.Box(card, C.card, alpha or 0.86, C.gold, 0.20)
    U.CardCorners(card, 0.78)
    local glow = U.Tex(card, "BORDER")
    glow:SetHeight(1)
    glow:SetPoint("TOPLEFT", 1, -1)
    glow:SetPoint("TOPRIGHT", card, "TOP", 0, -1)
    Azaath.Gradient(glow, "HORIZONTAL", C.cyan[1], C.cyan[2], C.cyan[3], 0.75, C.gold[1], C.gold[2], C.gold[3], 0)
    return card
end

local function PageHead(page, w)
    local t = U.Text(page, 18, C.cream, Azaath.media.fontTitleB)
    t:SetWordWrap(false)
    t:SetPoint("TOPLEFT", page, "TOPLEFT", 2, -2)
    local d = U.Text(page, 12, C.dim)
    d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -5)
    d:SetWidth(w or (CONTENT_W - 60))
    return t, d
end

local function ScrollArea(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    local child = CreateFrame("Frame", nil, sf)
    child:SetSize(10, 10)
    sf:SetScrollChild(child)
    sf.child, sf.target = child, 0
    local track = U.Tex(parent, "ARTWORK", nil, C.gold[1], C.gold[2], C.gold[3], 0.10)
    track:SetWidth(3)
    track:SetPoint("TOPLEFT", sf, "TOPRIGHT", 6, 0)
    track:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 6, 0)
    local thumb = U.Tex(parent, "OVERLAY", nil, C.cyan[1], C.cyan[2], C.cyan[3], 0.78)
    thumb:SetWidth(3)
    local function MaxScroll() return max(0, child:GetHeight() - sf:GetHeight()) end
    function sf:UpdateThumb()
        local ms, h = MaxScroll(), self:GetHeight()
        if ms <= 0 or h <= 0 then thumb:Hide(); track:Hide(); return end
        thumb:Show(); track:Show()
        local th = max(30, h * h / child:GetHeight())
        thumb:SetHeight(th)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", track, "TOP", 0, -(h - th) * (self:GetVerticalScroll() / ms))
    end
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        self.target = max(0, min(MaxScroll(), self.target - delta * 70))
        self:SetScript("OnUpdate", function(s, e)
            local cur = s:GetVerticalScroll()
            local nv = cur + (s.target - cur) * min(1, e * 14)
            if math.abs(nv - s.target) < 0.5 then nv = s.target; s:SetScript("OnUpdate", nil) end
            s:SetVerticalScroll(nv)
            s:UpdateThumb()
        end)
    end)
    sf:SetScript("OnSizeChanged", function(self) self:UpdateThumb() end)
    return sf
end

--------------------------------------------------------------------------------
-- Sessão 1: Boas-vindas & Escolha de Perfil Inicial (grade 2x2)
--------------------------------------------------------------------------------
local PROFILES = {
    { id = "full",    icon = "Spell_Holy_SurgeOfLight", badge = true },
    { id = "bdo",     icon = "Ability_Warrior_Rampage" },
    { id = "classic", icon = "INV_Misc_Map_01" },
    { id = "custom",  icon = "Trade_Engineering" },
}

local function PaintProfileCard(c, hover)
    local sel = (S.profile == c.pid)
    local bc = sel and C.cyan or (hover and C.accent or C.gold)
    c:SetBackdropColor(sel and 0.08 or C.card[1], sel and 0.16 or C.card[2], sel and 0.24 or C.card[3], sel and 0.96 or 0.82)
    c:SetBackdropBorderColor(bc[1], bc[2], bc[3], sel and 0.95 or (hover and 0.72 or 0.22))
    c.glow:SetShown(sel or hover)
    c.glow:SetAlpha(sel and 0.85 or 0.40)
    c.check:SetShown(sel)
    local tc = sel and C.cyan or (hover and C.accent or C.cream)
    c.title:SetTextColor(tc[1], tc[2], tc[3])
    for _, k in ipairs(c.corners) do k:SetAlpha(sel and 1 or 0.55) end
end

local function BuildWelcome(page, p)
    p.title, p.desc = PageHead(page, CONTENT_W - 20)

    p.cards = {}
    local gap = 16
    local cw = floor((CONTENT_W - gap) / 2)
    local ch = 148
    for i, info in ipairs(PROFILES) do
        local col, row = (i - 1) % 2, floor((i - 1) / 2)
        local c = CreateFrame("Button", nil, page)
        c.pid = info.id
        c:SetSize(cw, ch)
        c:SetPoint("TOPLEFT", page, "TOPLEFT", col * (cw + gap), -62 - row * (ch + gap))
        U.Box(c, C.card, 0.84, C.gold, 0.22)
        U.CardCorners(c, 0.65, 14)
        c.glow = U.Tex(c, "BORDER", ART .. "CardGlow", C.cyan[1], C.cyan[2], C.cyan[3])
        c.glow:SetPoint("TOPLEFT", 1, -1)
        c.glow:SetPoint("BOTTOMRIGHT", -1, 1)

        c.icon = IconBox(c, 46, ICON .. info.icon)
        c.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -16)

        c.check = U.Tex(c, "OVERLAY", MEDIA .. "MapUI\\Check", C.cyan[1], C.cyan[2], C.cyan[3])
        c.check:SetSize(22, 22)
        c.check:SetPoint("TOPRIGHT", c, "TOPRIGHT", -14, -14)

        c.title = U.Text(c, 15, C.cream, Azaath.media.fontTitleB)
        c.title:SetWordWrap(false)
        c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 14, -2)
        c.title:SetPoint("RIGHT", c, "RIGHT", -40, 0)

        if info.badge then
            c.badge = CreateFrame("Frame", nil, c)
            U.Box(c.badge, { C.cyan[1] * 0.20, C.cyan[2] * 0.22, C.cyan[3] * 0.24 }, 1, C.cyan, 0.85)
            c.badge.text = U.Text(c.badge, 9, C.cyan, Azaath.media.fontBold)
            c.badge.text:SetPoint("CENTER")
            c.badge:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -5)
        end

        c.desc = U.Text(c, 12, C.dim)
        c.desc:SetSpacing(2)
        c.desc:SetPoint("TOPLEFT", c.icon, "BOTTOMLEFT", 0, -14)
        c.desc:SetPoint("RIGHT", c, "RIGHT", -16, 0)

        c:SetScript("OnEnter", function(self)
            PaintProfileCard(self, true)
            U.Tooltip(self, L("setup.mode." .. self.pid), L("setup.mode." .. self.pid, 3) or L("setup.mode." .. self.pid, 2))
        end)
        c:SetScript("OnLeave", function(self)
            PaintProfileCard(self, false)
            U.HideTip()
        end)
        c:SetScript("OnClick", function(self)
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            ApplyProfile(self.pid)
        end)
        c:SetScript("OnDoubleClick", function(self)
            ApplyProfile(self.pid)
            M.Next()
        end)
        p.cards[i] = c
    end

    p.jumpBtn = U.Button(page, "", 240, function()
        Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
        S.visited[1] = true
        S.skipped[1] = false
        ShowStep(NSTEPS)
    end)
    p.jumpBtn:SetHeight(30)
    p.jumpBtn:SetPoint("TOP", page, "TOP", 0, -62 - 2 * (ch + gap) + 2)

    p.foot = U.Text(page, 12, C.dim, Azaath.media.fontItalic or Azaath.media.font)
    p.foot:SetJustifyH("CENTER")
    p.foot:SetPoint("TOP", p.jumpBtn, "BOTTOM", 0, -12)
    p.foot:SetWidth(CONTENT_W - 40)

    function p.Localize()
        p.title:SetText(Upper(L("setup.welcome.title")))
        p.desc:SetText(L("setup.welcome.body"))
        for _, c in ipairs(p.cards) do
            c.title:SetText(Upper(L("setup.mode." .. c.pid)))
            c.desc:SetText(L("setup.mode." .. c.pid, 2))
            if c.badge then
                c.badge.text:SetText(Upper(L("setup.recommended")))
                c.badge:SetSize(c.badge.text:GetStringWidth() + 14, 17)
            end
        end
        p.jumpBtn.text:SetText(L("setup.jumpFinish"))
        p.jumpBtn:SetWidth(max(220, p.jumpBtn.text:GetStringWidth() + 36))
        p.foot:SetText(L("setup.welcome.foot"))
    end
    function p.Refresh()
        for _, c in ipairs(p.cards) do PaintProfileCard(c, c:IsMouseOver()) end
    end
end

--------------------------------------------------------------------------------
-- Sessão 3: Central de Módulos (22 módulos em 2 colunas: AzaathUI x Blizzard)
--------------------------------------------------------------------------------
local function PaintSeg(b, sel, hover)
    if sel then
        b:SetBackdropColor(C.cyan[1] * 0.22, C.cyan[2] * 0.24, C.cyan[3] * 0.26, 1)
        b:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.95)
        b.text:SetTextColor(C.cyan[1], C.cyan[2], C.cyan[3])
        b.mark:Show()
    else
        b:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.95)
        local bc = hover and C.accent or C.gold
        b:SetBackdropBorderColor(bc[1], bc[2], bc[3], hover and 0.78 or 0.22)
        local t = hover and C.cream or C.dim
        b.text:SetTextColor(t[1], t[2], t[3])
        b.mark:Hide()
    end
end

local function PaintModCard(c, hover)
    local on = IsAddon(c.m)
    local bc = hover and C.cyan or (on and C.gold or C.off)
    c:SetBackdropBorderColor(bc[1], bc[2], bc[3], hover and 0.85 or (on and 0.34 or 0.18))
    c.hl:SetShown(hover and true or false)
    local s = on and C.cyan or C.off
    c.stripe:SetVertexColor(s[1], s[2], s[3], on and 0.95 or 0.45)
    c.icon.tex:SetDesaturated(not on)
    c.icon.tex:SetAlpha(on and 1 or 0.6)
    for _, k in ipairs(c.corners) do k:SetAlpha(on and 0.85 or 0.28) end
    PaintSeg(c.segA, on, c.segA.hover)
    PaintSeg(c.segB, not on, c.segB.hover)
    local name = L("setup.m." .. c.m.key)
    if ModChanged(c.m) then name = name .. "  " .. U.RELOAD_ICON end
    c.name:SetText(name)
end

local function ModTooltip(c)
    local m = c.m
    local extra = {
        { L(m.hint), C.cream[1], C.cream[2], C.cream[3] },
        { L(IsAddon(m) and "setup.state.addon" or "setup.state.blizz"), C.cyan[1], C.cyan[2], C.cyan[3] },
    }
    if ModChanged(m) then extra[#extra + 1] = { L("ui.reloadTip"), C.reload[1], C.reload[2], C.reload[3] } end
    U.Tooltip(c, L("setup.m." .. m.key), L("setup.m." .. m.key, 2), extra)
end

local function BuildModules(page, p)
    p.title, p.desc = PageHead(page, CONTENT_W - 400)
    p.allBlizz = U.Button(page, "", 180, function() SetAllModules(false) end)
    p.allBlizz:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -2)
    p.allAddon = U.Button(page, "", 180, function() SetAllModules(true) end, "primary", MEDIA .. "MapUI\\Check")
    p.allAddon:SetPoint("RIGHT", p.allBlizz, "LEFT", -8, 0)
    p.count = U.Text(page, 11, C.dim)
    p.count:SetJustifyH("RIGHT")
    p.count:SetPoint("TOPRIGHT", p.allBlizz, "BOTTOMRIGHT", 0, -8)

    local sf = ScrollArea(page)
    sf:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -62)
    sf:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -12, 0)
    p.scroll = sf
    local child = sf.child

    local innerW = CONTENT_W - 14
    local gap, ch = 10, 64
    local cw = floor((innerW - gap) / 2)
    child:SetSize(innerW, 10)
    p.cards = {}
    for i, m in ipairs(MODULES) do
        local col, row = (i - 1) % 2, floor((i - 1) / 2)
        local c = CreateFrame("Button", nil, child)
        c.m = m
        c:SetSize(cw, ch)
        c:SetPoint("TOPLEFT", child, "TOPLEFT", col * (cw + gap), -row * (ch + gap))
        U.Box(c, C.card, 0.84, C.gold, 0.16)
        U.CardCorners(c, 0.78, 11)
        c.hl = U.Tex(c, "BORDER")
        c.hl:SetPoint("TOPLEFT", 1, -1)
        c.hl:SetPoint("BOTTOMRIGHT", -1, 1)
        Azaath.Gradient(c.hl, "HORIZONTAL", C.cyan[1], C.cyan[2], C.cyan[3], 0.10, C.cyan[1], C.cyan[2], C.cyan[3], 0)
        c.stripe = U.Tex(c, "ARTWORK")
        c.stripe:SetWidth(3)
        c.stripe:SetPoint("TOPLEFT", 1, -5)
        c.stripe:SetPoint("BOTTOMLEFT", 1, 5)
        c.icon = IconBox(c, 38, ICON .. m.icon)
        c.icon:SetPoint("LEFT", c, "LEFT", 12, 0)

        local seg = CreateFrame("Frame", nil, c)
        seg:SetSize(156, 26)
        seg:SetPoint("RIGHT", c, "RIGHT", -10, 0)
        for j, on in ipairs({ true, false }) do
            local b = CreateFrame("Button", nil, seg)
            b:SetSize(76, 26)
            b:SetPoint("LEFT", seg, "LEFT", (j - 1) * 79, 0)
            Azaath.SetBackdrop(b, U.Backdrop())
            b.mark = U.Tex(b, "OVERLAY", MEDIA .. "Diamond", C.cyan[1], C.cyan[2], C.cyan[3])
            b.mark:SetSize(7, 7)
            b.mark:SetPoint("LEFT", b, "LEFT", 7, 0)
            b.text = U.Text(b, 10, C.dim, Azaath.media.fontBold)
            b.text:SetWordWrap(false)
            b.text:SetJustifyH("CENTER")
            b.text:SetPoint("LEFT", 12, 0)
            b.text:SetPoint("RIGHT", -4, 0)
            b:SetScript("OnEnter", function(self) self.hover = true; PaintModCard(c, true); ModTooltip(c) end)
            b:SetScript("OnLeave", function(self) self.hover = false; PaintModCard(c, false); U.HideTip() end)
            b:SetScript("OnClick", function()
                if IsAddon(m) == on then return end
                Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
                SetModule(m, on)
                ModTooltip(c)
            end)
            if on then c.segA = b else c.segB = b end
        end

        c.name = U.Text(c, 13, C.cream, Azaath.media.fontBold)
        c.name:SetWordWrap(false)
        c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 11, -1)
        c.name:SetPoint("RIGHT", seg, "LEFT", -8, 0)
        c.desc = U.Text(c, 11, C.dim)
        c.desc:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -3)
        c.desc:SetPoint("RIGHT", seg, "LEFT", -8, 0)
        c.desc:SetHeight(26)
        c.desc:SetJustifyV("TOP")

        c:SetScript("OnEnter", function(self) PaintModCard(self, true); ModTooltip(self) end)
        c:SetScript("OnLeave", function(self) PaintModCard(self, false); U.HideTip() end)
        c:SetScript("OnClick", function(self)
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            SetModule(m, not IsAddon(m))
            ModTooltip(self)
        end)
        p.cards[i] = c
    end
    local rowsN = math.ceil(#MODULES / 2)
    child:SetHeight(rowsN * ch + (rowsN - 1) * gap + 4)

    function p.Localize()
        p.title:SetText(Upper(L("setup.step3.title")))
        p.desc:SetText(L("setup.step3.desc"))
        p.allAddon.text:SetText(L("setup.allAddon"))
        p.allBlizz.text:SetText(L("setup.allBlizz"))
        p.allAddon.tipTitle, p.allAddon.tipBody = L("setup.allAddon"), L("setup.allAddon", 2)
        p.allBlizz.tipTitle, p.allBlizz.tipBody = L("setup.allBlizz"), L("setup.allBlizz", 2)
        for _, c in ipairs(p.cards) do
            c.desc:SetText(L("setup.m." .. c.m.key, 2) or "")
            c.segA.text:SetText(L("setup.addon"))
            c.segB.text:SetText(L("setup.blizz"))
        end
    end
    function p.Refresh()
        local n = 0
        for _, c in ipairs(p.cards) do
            PaintModCard(c, c:IsMouseOver())
            if IsAddon(c.m) then n = n + 1 end
        end
        p.count:SetText(format(L("setup.count"), n, #MODULES))
        sf:UpdateThumb()
    end
end

--------------------------------------------------------------------------------
-- Construtor das sessões 2, 4, 5, 6 e 7 (controles em largura total)
--------------------------------------------------------------------------------
local function D(t, path, extra)
    local def = { t = t, path = path,
        get = function() return Get(path) end,
        set = function(v) Stage(path, v) end }
    for k, v in pairs(extra or {}) do def[k] = v end
    if def.onCommit then ONCOMMIT[path] = def.onCommit end
    if def.needsReload then
        RELOAD[path] = true
        def.reload = true
    end
    return def
end

local function CamOn() return Get("actioncam.enabled") and true or false end
local function Cam(t, path, extra)
    extra = extra or {}
    extra.onCommit = A.ActionCam
    extra.when = extra.when or CamOn
    extra.why = extra.why or "setup.why.cam"
    return D(t, path, extra)
end

local function BuildStepDefs()
    ONCOMMIT["inventory.openMode"] = function(v)
        if A.InventoryUnified then A.InventoryUnified(v == "camera") end
    end

    local s2 = {
        D("choice", "skin", { options = { { v = "modern" }, { v = "elegancy" }, { v = "bdo" }, { v = "blizzard" } } }),
        D("choice", "actionbars.layout", { options = { { v = "az" }, { v = "split" }, { v = "blizzard" } } }),
        D("choice", "actionbars.style", {
            options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" }, { v = "bdo" } },
            needsReload = true,
            when = function() return Get("actionbars.layout") ~= "blizzard" end,
        }),
        D("choice", "inventory.style", { options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" }, { v = "classic" } }, needsReload = true }),
        D("slider", "scale", { min = 0.6, max = 1.5, step = 0.05, fmt = "%.2fx" }),
        D("toggle", "experience.enabled", { half = true, onCommit = A.ExperienceEnabled }),
        D("toggle", "micromenu.enabled", { half = true, onCommit = A.MicroMenu }),
        D("toggle", "skins.itemCard", { half = true, onCommit = A.ItemCard }),
        D("toggle", "skins.itemCardSparks", { half = true, req = "skins.itemCard" }),
        D("toggle", "skins.tooltips", { half = true, needsReload = true }),
        D("toggle", "skins.popups", { half = true, needsReload = true }),
    }

    local s4 = {
        D("toggle", "nameplates.enabled", { needsReload = true, onCommit = A.SyncPlateSetting }),
        D("choice", "nameplates.style", { req = "nameplates.enabled", onCommit = A.SyncPlateStyle,
            options = { { v = "auto" }, { v = "azaath" }, { v = "zerker" }, { v = "minimal" }, { v = "blizzard" } } }),
        D("toggle", "nameplates.castBar", { half = true, req = "nameplates.enabled", onCommit = A.SyncPlateSetting }),
        D("toggle", "nameplates.comboPoints", { half = true, req = "nameplates.enabled", onCommit = A.SyncPlateSetting }),
        D("toggle", "nameplates.utilityNPCs", { half = true, req = "nameplates.enabled", onCommit = A.SyncPlateSetting }),
        D("toggle", "nameplates.showMyPet", { half = true, req = "nameplates.enabled", onCommit = A.SyncPlateSetting }),
        D("choice", "castbar.player.style", { needsReload = true, req = "castbar.player.enabled",
            options = { { v = "ring" }, { v = "bar" } } }),
        D("toggle", "castbar.player.effects", { half = true, req = "castbar.player.enabled", onCommit = A.CastBar }),
        D("toggle", "castbar.world.enabled", { half = true, onCommit = A.CastBar }),
        D("toggle", "combattext.enabled", { half = true }),
        D("toggle", "combattext.showIcons", { half = true, req = "combattext.enabled" }),
        D("toggle", "actionbars.rotation.enabled", { half = true, onCommit = A.Rotation }),
    }

    local s5 = {
        { t = "choice", path = "setup.camPreset",
          options = { { v = "off" }, { v = "classic" } },
          get = CamPreset, set = function(v) SetCamPreset(v) end },
        { t = "keybind", binding = "AZAATH_MOUSELOOK", key = "bind.mouselook",
          apply = A.ActionCam, when = CamOn, why = "setup.why.cam" },
        { t = "keybind", binding = "INTERACTTARGET", defaultKey = "F", key = "bind.interact",
          apply = A.ActionCam, when = CamOn, why = "setup.why.cam" },
        { t = "keybind", binding = "AZAATH_RADIALMENU", defaultKey = "G", key = "bind.radial",
          apply = A.ActionCam, when = CamOn, why = "setup.why.cam" },
        Cam("slider", "actioncam.shoulderOffset", { min = -3.0, max = 3.0, step = 0.1, fmt = "%.1f" }),
        Cam("slider", "actioncam.mouseLookSpeed", { min = 20, max = 200, step = 5, fmt = "%d%%" }),
        Cam("toggle", "actioncam.crosshair", { half = true }),
        Cam("toggle", "actioncam.reticleTargeting", { half = true }),
        Cam("choice", "actioncam.crosshairStyle", { req = "actioncam.crosshair",
            options = { { v = "diamond" }, { v = "ring" }, { v = "dot" }, { v = "cross" }, { v = "star" } } }),
        Cam("toggle", "actioncam.interactionHUD", { half = true }),
        Cam("toggle", "actioncam.crosshairTargetPreview", { half = true }),
        Cam("toggle", "actioncam.autoTargetLockOnAttack", { half = true }),
        Cam("toggle", "actioncam.radialEnabled", { half = true }),
        Cam("choice", "actioncam.bindings.button1.value",
            { options = { { v = "ACTIONBUTTON1" }, { v = "STARTATTACK" }, { v = "TARGETMOUSEOVER" } } }),
        Cam("choice", "actioncam.bindings.button2.value",
            { options = { { v = "STARTATTACK" }, { v = "ACTIONBUTTON2" }, { v = "INTERACTMOUSEOVER" }, { v = "CLEARTARGET" } } }),
    }

    local s6 = {
        D("toggle", "compass.enabled", { half = true, onCommit = A.CompassEnabled }),
        D("toggle", "compass.showZone", { half = true, req = "compass.enabled", onCommit = A.Compass }),
        D("toggle", "minimap.showCoords", { half = true, req = "minimap.enabled", onCommit = A.Minimap }),
        D("toggle", "minimap.showClock", { half = true, req = "minimap.enabled", onCommit = A.Minimap }),
        D("toggle", "worldmap.showUnexplored", { half = true, req = "worldmap.enabled" }),
        D("toggle", "worldmap.taxiMap", { half = true, req = "worldmap.enabled" }),
        D("toggle", "questnav.magicPath", { half = true, onCommit = A.MagicPath }),
        D("toggle", "questnav.worldMarker", { half = true }),
        D("toggle", "questnav.compassPin", { half = true }),
        D("toggle", "questroute.autoQuest", { half = true }),
        D("toggle", "questroute.autoAdvance", { half = true }),
        D("toggle", "olho.enabled", { half = true, onCommit = A.Olho }),
        D("slider", "olho.range", { min = 5, max = 15, step = 1, fmt = "%d m", req = "olho.enabled", onCommit = A.Olho }),
        D("choice", "olho.arc", { req = "olho.enabled", onCommit = A.Olho, options = { { v = 0 }, { v = 1 }, { v = 2 } } }),
        D("toggle", "npcCamera.enabled", { half = true, onCommit = A.NpcCamera }),
        D("toggle", "dialog.numberKeys", { half = true, req = "dialog.enabled" }),
    }

    local s7 = {
        D("choice", "inventory.openMode", { options = { { v = "camera" }, { v = "panel" }, { v = "bags" } } }),
        D("toggle", "inventory.showItemLevel", { half = true, needsReload = true, req = "inventory.enabled" }),
        D("toggle", "auction.cardPrice", { half = true }),
        D("toggle", "auction.autoScan", { half = true }),
        D("toggle", "merchant.autoRepair", { half = true }),
        D("toggle", "loot.autoLoot", { half = true, req = "loot.enabled" }),
        D("toggle", "loot.feed", { half = true }),
        D("toggle", "lootRolls.enabled", { half = true }),
        D("toggle", "lootBeam.enabled", { half = true, onCommit = A.LootBeam }),
        D("choice", "lootBeam.effect", { req = "lootBeam.enabled", onCommit = A.LootBeam,
            options = { { v = "aura" }, { v = "beam" }, { v = "flame" }, { v = "storm" },
                        { v = "vortex" }, { v = "sigil" }, { v = "sparkle" }, { v = "subtle" } } }),
        D("toggle", "lootCelebration.enabled", { half = true, onCommit = A.LootCelebration }),
        D("toggle", "chat.backdrop", { half = true, needsReload = true, req = "chat.enabled" }),
        D("toggle", "chat.mouseScroll", { half = true, needsReload = true, req = "chat.enabled" }),
    }

    return { [2] = s2, [4] = s4, [5] = s5, [6] = s6, [7] = s7 }
end

local STEP_DEFS

local function IndexStepPaths()
    for st, defs in pairs(STEP_DEFS) do
        local list = {}
        for _, def in ipairs(defs) do
            if def.path and def.path ~= "setup.camPreset" then list[#list + 1] = def.path end
        end
        STEP_PATHS[st] = list
    end
end

local function BuildRows(key, icon, defs)
    return function(page, p)
        p.title, p.desc = PageHead(page, CONTENT_W - 64)
        local badge = IconBox(page, 34, ICON .. icon)
        badge:SetPoint("TOPRIGHT", page, "TOPRIGHT", -14, -4)

        local sf = ScrollArea(page)
        sf:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -56)
        sf:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -12, 0)
        local child = sf.child
        local w = CONTENT_W - 14
        child:SetWidth(w)
        local card = Plate(child)
        card:SetPoint("TOPLEFT", child, "TOPLEFT", 0, 0)
        card:SetWidth(w)

        p.note = U.Text(child, 11, C.dim, Azaath.media.fontItalic or Azaath.media.font)
        p.note:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 4, -10)
        p.note:SetWidth(w - 8)

        p.rows = {}
        for i, def in ipairs(defs) do
            local row = U.BUILDERS[def.t](card, def)
            if def.req then
                row.RefreshActive = function(self)
                    local ok = Get(def.req) and true or false
                    if ok and def.when and not def.when() then
                        self:SetActiveState(false, def.why and L(def.why))
                        return false
                    end
                    self:SetActiveState(ok, not ok and format(L("ui.needs"), L(def.req)) or nil)
                    return ok
                end
            end
            p.rows[i] = row
        end

        function p.Layout()
            local innerW = w - 16
            local hw = floor((innerW - 10) / 2)
            local y, i, n = 8, 1, #p.rows
            while i <= n do
                local r1 = p.rows[i]
                local r2 = p.rows[i + 1]
                if r1.isHalf and r2 and r2.isHalf then
                    local h = max(r1:Measure(hw), r2:Measure(hw))
                    r1:ClearAllPoints(); r2:ClearAllPoints()
                    r1:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -y); r1:SetSize(hw, h)
                    r2:SetPoint("TOPLEFT", card, "TOPLEFT", 8 + hw + 10, -y); r2:SetSize(hw, h)
                    r1.sep:SetShown(y > 10); r2.sep:SetShown(y > 10)
                    y = y + h
                    i = i + 2
                else
                    local h = r1:Measure(innerW)
                    r1:ClearAllPoints()
                    r1:SetPoint("TOPLEFT", card, "TOPLEFT", 8, -y)
                    r1:SetSize(innerW, h)
                    r1.sep:SetShown(y > 10)
                    y = y + h
                    i = i + 1
                end
            end
            card:SetHeight(y + 8)
            child:SetHeight(y + 8 + 12 + (p.note:GetStringHeight() or 14) + 8)
            sf:UpdateThumb()
        end
        function p.Localize()
            p.title:SetText(Upper(L("setup." .. key .. ".title")))
            p.desc:SetText(L("setup." .. key .. ".desc"))
            p.note:SetText(L("setup." .. key .. ".note"))
            for _, row in ipairs(p.rows) do row:Localize() end
            p.Layout()
        end
        function p.Refresh()
            for _, row in ipairs(p.rows) do row:Refresh() end
        end
    end
end

--------------------------------------------------------------------------------
-- Sessão 8: Guia do Novo Jogador & Resumo Interativo por Sessão
--------------------------------------------------------------------------------
local GUIDE_ENTRIES = {
    { cmd = "/azaath",      k = "setup.tip.1" },
    { cmd = "/azaath edit", k = "setup.tip.2" },
    { cmd = "/azplates",    k = "setup.tip.7" },
    { cmd = "/olho",        k = "setup.tip.5" },
    { cmd = "/lore",        k = "setup.tip.8" },
    { cmd = "C / B / M",    k = "setup.tip.9" },
    { cmd = "Mouse Look / F / G", k = "setup.tip.10" },
    { cmd = "/azaath setup", k = "setup.tip.3" },
}

local function SmallCard(page)
    local card = Plate(page, 0.88)
    local mark = U.Tex(card, "ARTWORK", MEDIA .. "Diamond", C.cyan[1], C.cyan[2], C.cyan[3])
    mark:SetSize(9, 9)
    mark:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -19)
    card.title = U.Text(card, 13, C.accent, Azaath.media.fontTitleB)
    card.title:SetWordWrap(false)
    card.title:SetPoint("TOPLEFT", mark, "TOPRIGHT", 8, 3)
    return card
end

local function BuildFinish(page, p)
    p.title, p.desc = PageHead(page, CONTENT_W - 70)
    local seal = U.Tex(page, "ARTWORK", ART .. "Emblem")
    seal:SetSize(46, 46)
    seal:SetPoint("TOPRIGHT", page, "TOPRIGHT", -6, 2)

    local half = floor((CONTENT_W - 18) / 2)
    local cardH = 382

    local tips = SmallCard(page)
    tips:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -58)
    tips:SetSize(half, cardH)
    p.tips = tips
    p.tipRows = {}
    for i, e in ipairs(GUIDE_ENTRIES) do
        local c = U.Text(tips, 12, C.cyan, Azaath.media.fontBold)
        c:SetWordWrap(false)
        c:SetPoint("TOPLEFT", tips, "TOPLEFT", 18, -46 - (i - 1) * 40)
        c:SetText(e.cmd)
        local d = U.Text(tips, 11, C.dim)
        d:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -3)
        d:SetWidth(half - 36)
        d:SetWordWrap(false)
        p.tipRows[i] = d
    end

    local sum = SmallCard(page)
    sum:SetPoint("TOPLEFT", tips, "TOPRIGHT", 18, 0)
    sum:SetSize(half, cardH)
    p.sum = sum
    p.sumRows = {}
    for i = 1, 7 do
        local b = CreateFrame("Button", nil, sum)
        b:SetSize(half - 24, 42)
        b:SetPoint("TOPLEFT", sum, "TOPLEFT", 12, -46 - (i - 1) * 44)
        U.Box(b, C.bg, 0.72, C.gold, 0.16)
        b.k = U.Text(b, 12, C.cream, Azaath.media.fontBold)
        b.k:SetWordWrap(false)
        b.k:SetPoint("TOPLEFT", b, "TOPLEFT", 10, -5)
        b.st = U.Text(b, 10, C.dim)
        b.st:SetWordWrap(false)
        b.st:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 10, 5)
        b.v = U.Text(b, 11, C.cyan, Azaath.media.fontBold)
        b.v:SetWordWrap(false)
        b.v:SetJustifyH("RIGHT")
        b.v:SetPoint("RIGHT", b, "RIGHT", -10, 0)
        b.v:SetPoint("LEFT", b.k, "RIGHT", 8, 0)
        b:SetScript("OnEnter", function(self)
            self:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], 0.85)
            U.Tooltip(self, L("setup.step." .. i), L("setup.clickToEdit"))
        end)
        b:SetScript("OnLeave", function(self)
            self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.16)
            U.HideTip()
        end)
        b:SetScript("OnClick", function()
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            ShowStep(i)
        end)
        p.sumRows[i] = b
    end

    p.reloadLine = U.Text(sum, 11, C.reload, Azaath.media.fontBold)
    p.reloadLine:SetPoint("BOTTOMLEFT", sum, "BOTTOMLEFT", 14, 10)
    p.reloadLine:SetPoint("BOTTOMRIGHT", sum, "BOTTOMRIGHT", -14, 10)
    p.reloadLine:SetJustifyH("CENTER")

    p.where = U.Text(page, 12, C.dim, Azaath.media.fontItalic or Azaath.media.font)
    p.where:SetJustifyH("CENTER")
    p.where:SetPoint("TOP", page, "TOP", 0, -58 - cardH - 14)
    p.where:SetWidth(CONTENT_W)

    function p.Localize()
        p.title:SetText(Upper(L("setup.step8.title")))
        p.desc:SetText(L("setup.step8.desc"))
        tips.title:SetText(Upper(L("setup.tips")))
        sum.title:SetText(Upper(L("setup.summary")))
        for i, d in ipairs(p.tipRows) do d:SetText(L(GUIDE_ENTRIES[i].k)) end
        p.where:SetText(L("setup.where"))
    end
    function p.Refresh()
        local nA = 0
        for _, m in ipairs(MODULES) do if IsAddon(m) then nA = nA + 1 end end
        local vals = {
            [1] = L("setup.mode." .. S.profile),
            [2] = L("o.skin=" .. (Get("skin") or "modern")) .. " · " .. format("%.2fx", Get("scale") or 1),
            [3] = format("%d / %d Azaath", nA, #MODULES),
            [4] = Get("nameplates.enabled") and L("o.nameplates.style=" .. (Get("nameplates.style") or "auto")) or L("setup.blizz"),
            [5] = L("o.setup.camPreset=" .. CamPreset()),
            [6] = (Get("questnav.magicPath") and "Magic Path" or L("setup.step.6")) .. (Get("olho.enabled") and " + /olho" or ""),
            [7] = L("o.inventory.openMode=" .. (Get("inventory.openMode") or "camera")),
        }
        for i, b in ipairs(p.sumRows) do
            local skip = S.skipped[i]
            b.k:SetText(i .. ". " .. L("setup.step." .. i))
            b.st:SetText(skip and L("setup.status.skipped") or L("setup.status.done"))
            b.st:SetTextColor(skip and C.reload[1] or C.dim[1], skip and C.reload[2] or C.dim[2], skip and C.reload[3] or C.dim[3])
            b.v:SetText(vals[i] or "")
        end
        local nr = ReloadCount()
        p.reloadLine:SetText(nr > 0 and (U.RELOAD_ICON .. " " .. format(L("setup.sum.reloadN"), nr)) or L("setup.sum.none"))
        p.reloadLine:SetTextColor(nr > 0 and C.reload[1] or C.cyan[1], nr > 0 and C.reload[2] or C.cyan[2], nr > 0 and C.reload[3] or C.cyan[3])
    end
end

--------------------------------------------------------------------------------
-- Janela, Stepper (8 sessões) e Rodapé (Voltar + Pular esta sessão + Próximo)
--------------------------------------------------------------------------------
local function PaintSteps()
    for i, b in ipairs(stepBtns) do
        local cur, skip, vis = (i == S.step), S.skipped[i], S.visited[i]
        local c = (cur or b.hover) and C.cyan or (skip and C.reload) or ((vis or i < S.step) and C.gold) or C.off
        b.gem:SetVertexColor(c[1], c[2], c[3], (cur or vis or skip or b.hover or i < S.step) and 1 or 0.55)
        b.gem:SetSize((cur and 26) or (b.hover and 24) or 21, (cur and 26) or (b.hover and 24) or 21)
        b.mount:SetAlpha((cur or vis or skip or b.hover or i < S.step) and 1 or 0.55)
        b.ring:SetShown(cur)
        b.halo:SetShown(cur)
        b.num:SetTextColor(cur and 0.06 or 0.92, cur and 0.10 or 0.90, cur and 0.12 or 0.85)
        b.num:SetAlpha((cur or vis or skip or b.hover or i < S.step) and 1 or 0.65)
        local t = (cur or b.hover) and C.cyan or (skip and C.reload) or ((vis or i < S.step) and C.cream) or C.dim
        b.label:SetTextColor(t[1], t[2], t[3])
    end
    for i, s in ipairs(stepSegs) do
        local on = i < S.step
        local c = on and C.cyan or C.gold
        s:SetVertexColor(c[1], c[2], c[3], on and 0.72 or 0.18)
    end
end

local function UpdateFooter()
    local n = ReloadCount()
    footer.back:SetShown(S.step > 1)
    footer.skipStep:SetShown(S.step < NSTEPS)
    footer.back:ClearAllPoints()
    if S.step < NSTEPS then
        footer.back:SetPoint("RIGHT", footer.skipStep, "LEFT", -8, 0)
    else
        footer.back:SetPoint("RIGHT", footer.next, "LEFT", -8, 0)
    end
    if n > 0 then
        footer.pending:SetText(U.RELOAD_ICON .. "  " .. format(L("setup.pending"), n))
        footer.pending:Show()
    else
        footer.pending:Hide()
    end
    local key
    if S.step < NSTEPS then key = "setup.next"
    elseif n > 0 then key = "setup.applyReload"
    else key = "setup.finish" end
    footer.next.text:SetText(L(key))
    footer.next:SetWidth(max(150, footer.next.text:GetStringWidth() + 42))
    footer.next.tipTitle = (key == "setup.applyReload") and L(key) or nil
    footer.next.tipBody = (key == "setup.applyReload") and L("setup.applyReloadTip") or nil
    footer.back:SetWidth(max(142, footer.back.text:GetStringWidth() + 34))
    footer.skipStep:SetWidth(max(160, footer.skipStep.text:GetStringWidth() + 34))
end

RefreshAll = function()
    if not win then return end
    local p = W[S.step]
    if p and p.Refresh then p.Refresh() end
    PaintSteps()
    UpdateFooter()
end

ShowStep = function(i, instant)
    i = max(1, min(NSTEPS, i))
    local prev = S.step
    S.step = i
    CaptureStepSnapshot(i)
    for j, pg in ipairs(pages) do
        if j ~= i then pg:Hide() end
    end
    local pg = pages[i]
    pg:Show()
    if instant or prev == i then
        pg:SetScript("OnUpdate", nil)
        pg:SetAlpha(1)
        pg:ClearAllPoints()
        pg:SetAllPoints(pg.slideParent)
    else
        pg:SetAlpha(0)
        pg.slideY = (i > prev) and 10 or -10
        Fade(pg, 1, 0.20, function(self) self.slideY = nil end)
    end
    RefreshAll()
end

function M.SkipStep()
    if S.step >= NSTEPS then return end
    Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
    RevertStepSnapshot(S.step)
    S.skipped[S.step] = true
    S.visited[S.step] = true
    ShowStep(S.step + 1)
end

function M.Next()
    Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
    S.skipped[S.step] = false
    S.visited[S.step] = true
    if S.step < NSTEPS then
        ShowStep(S.step + 1)
    else
        M.Finish()
    end
end

Localize = function()
    if not win then return end
    header.title:SetText(Upper(L("setup.title")))
    header.sub:SetText(L("setup.subtitle"))
    header.close.tipTitle = L("ui.close")
    for i, b in ipairs(stepBtns) do b.label:SetText(Upper(L("setup.step." .. i))) end
    footer.cancel.text:SetText(L("setup.cancel"))
    footer.cancel.tipTitle, footer.cancel.tipBody = L("setup.cancel"), L("setup.skipTip")
    footer.back.text:SetText(L("setup.prevStep"))
    footer.skipStep.text:SetText(L("setup.skipStep"))
    footer.skipStep.tipTitle, footer.skipStep.tipBody = L("setup.skipStep"), L("setup.skipStepTip")
    for i = 1, NSTEPS do if W[i] and W[i].Localize then W[i].Localize() end end
    for lang, b in pairs(header.lang) do
        local on = (lang == U.LangCode())
        b:SetBackdropColor(on and C.cyan[1] * 0.22 or 0, on and C.cyan[2] * 0.24 or 0, on and C.cyan[3] * 0.26 or 0, on and 1 or 0.4)
        b:SetBackdropBorderColor(C.cyan[1], C.cyan[2], C.cyan[3], on and 0.9 or 0.2)
        local t = on and C.cyan or C.dim
        b.text:SetTextColor(t[1], t[2], t[3])
    end
    RefreshAll()
end

local function FitScale()
    local cfg = Azaath.db and Azaath.db.config
    local want = cfg and cfg.scale or 1
    local pw, ph = UIParent:GetWidth() or G.W, UIParent:GetHeight() or G.H
    local fit = min((pw - 40) / G.W, (ph - 50) / G.H)
    win:SetScale(max(0.5, min(want, fit)))
end

local function BuildHeader()
    local h = CreateFrame("Frame", nil, win)
    h:SetPoint("TOPLEFT", win, "TOPLEFT", G.pad, -G.pad + 6)
    h:SetPoint("TOPRIGHT", win, "TOPRIGHT", -G.pad, -G.pad + 6)
    h:SetHeight(G.headerH - G.pad)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() win:StartMoving() end)
    h:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)

    local hg = U.Tex(h, "BACKGROUND", ART .. "HeaderGlow")
    hg:SetSize(480, 72)
    hg:SetPoint("LEFT", h, "LEFT", -10, 0)
    local ring = U.Tex(h, "ARTWORK", ART .. "EmblemRing", C.cyan[1], C.cyan[2], C.cyan[3], 0.50)
    ring:SetSize(64, 64)
    ring:SetPoint("CENTER", h, "LEFT", 28, 0)
    U.Spin(ring, 50)
    local emblem = U.Tex(h, "OVERLAY", ART .. "Emblem")
    emblem:SetSize(48, 48)
    emblem:SetPoint("CENTER", ring, "CENTER")

    header.title = U.Text(h, 21, C.gold, Azaath.media.fontTitleB)
    header.title:SetWordWrap(false)
    header.title:SetPoint("TOPLEFT", h, "LEFT", 66, 16)
    header.sub = U.Text(h, 12, C.dim, Azaath.media.fontItalic or Azaath.media.font)
    header.sub:SetWordWrap(false)
    header.sub:SetPoint("TOPLEFT", header.title, "BOTTOMLEFT", 1, -3)

    header.close = U.IconButton(h, 30, MEDIA .. "MapUI\\Close", function() M.Close() end)
    header.close:SetPoint("RIGHT", h, "RIGHT", 4, 0)

    header.lang = {}
    local prev
    for _, lang in ipairs({ "enUS", "ptBR" }) do
        local b = U.Button(h, L("ui.langShort." .. lang), 40, function()
            Azaath.db.config.lang = lang
            if U.Relocalize then U.Relocalize() elseif Azaath.RelocalizeAll then Azaath.RelocalizeAll() end
            Localize()
        end)
        b:SetHeight(26)
        b:SetScript("OnLeave", function() Localize(); U.HideTip() end)
        if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0)
        else b:SetPoint("RIGHT", header.close, "LEFT", -14, 0) end
        header.lang[lang] = b
        prev = b
    end

    local div = CreateFrame("Frame", nil, win)
    div:SetHeight(22)
    div:SetPoint("TOPLEFT", win, "TOPLEFT", G.pad, -G.headerH + 10)
    div:SetPoint("TOPRIGHT", win, "TOPRIGHT", -G.pad, -G.headerH + 10)
    U.Divider(div, 0.55)
end

local function BuildSteps()
    local bar = CreateFrame("Frame", nil, win)
    bar:SetPoint("TOPLEFT", win, "TOPLEFT", G.pad, -G.headerH - 4)
    bar:SetPoint("TOPRIGHT", win, "TOPRIGHT", -G.pad, -G.headerH - 4)
    bar:SetHeight(G.stepsH)
    local slot = CONTENT_W / NSTEPS
    local GY = -20
    for i = 1, NSTEPS do
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(slot, G.stepsH - 6)
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) * slot, 0)
        b.halo = U.Tex(b, "BACKGROUND", MEDIA .. "Glow", C.cyan[1], C.cyan[2], C.cyan[3], 0.45)
        b.halo:SetBlendMode("ADD")
        b.halo:SetSize(74, 74)
        b.halo:SetPoint("CENTER", b, "TOP", 0, GY)
        b.ring = U.Tex(b, "BORDER", ART .. "StepRing", C.cyan[1], C.cyan[2], C.cyan[3], 0.85)
        b.ring:SetSize(58, 58)
        b.ring:SetPoint("CENTER", b, "TOP", 0, GY)
        U.Spin(b.ring, 14)
        b.mount = U.Tex(b, "ARTWORK", ART .. "StepMount")
        b.mount:SetSize(42, 42)
        b.mount:SetPoint("CENTER", b, "TOP", 0, GY)
        b.gem = U.Tex(b, "OVERLAY", ART .. "StepGem")
        b.gem:SetPoint("CENTER", b, "TOP", 0, GY)
        b.num = U.Text(b, 11, C.bg, Azaath.media.fontBold, "OVERLAY")
        b.num:SetJustifyH("CENTER")
        b.num:SetPoint("CENTER", b, "TOP", 0, GY)
        b.num:SetText(tostring(i))
        b.label = U.Text(b, 10, C.dim, Azaath.media.fontTitleB)
        b.label:SetWordWrap(false)
        b.label:SetJustifyH("CENTER")
        b.label:SetPoint("TOP", b, "TOP", 0, -45)
        b:SetScript("OnEnter", function(self)
            self.hover = true
            PaintSteps()
            local st = S.skipped[i] and L("setup.status.skipped") or (S.visited[i] and L("setup.status.done")) or nil
            U.Tooltip(self, i .. ". " .. L("setup.step." .. i), L("setup.clickToJump"), st and { { st, C.dim[1], C.dim[2], C.dim[3] } } or nil)
        end)
        b:SetScript("OnLeave", function(self) self.hover = false; PaintSteps(); U.HideTip() end)
        b:SetScript("OnClick", function()
            if S.step == i then return end
            Azaath.PlaySound("igMainMenuOptionCheckBoxOn")
            ShowStep(i)
        end)
        stepBtns[i] = b
        if i > 1 then
            local s = U.Tex(bar, "BORDER")
            s:SetHeight(1)
            s:SetPoint("LEFT", bar, "TOPLEFT", (i - 1.5) * slot + 24, GY)
            s:SetPoint("RIGHT", bar, "TOPLEFT", (i - 0.5) * slot - 24, GY)
            stepSegs[i - 1] = s
        end
    end
end

local function BuildFooter()
    local f = CreateFrame("Frame", nil, win)
    f:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", G.pad, 14)
    f:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -G.pad, 14)
    f:SetHeight(G.footerH - 18)
    local line = CreateFrame("Frame", nil, f)
    line:SetHeight(22)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 16)
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 16)
    U.Divider(line, 0.35)

    footer.cancel = U.Button(f, "", 130, function() M.Close() end, "ghost")
    footer.cancel:SetPoint("LEFT", f, "LEFT", -6, -4)
    footer.next = U.Button(f, "", 160, function() M.Next() end, "primary")
    footer.next:SetHeight(32)
    footer.next:SetPoint("RIGHT", f, "RIGHT", 0, -4)
    footer.skipStep = U.Button(f, "", 166, function() M.SkipStep() end)
    footer.skipStep:SetHeight(32)
    footer.skipStep:SetPoint("RIGHT", footer.next, "LEFT", -8, 0)
    footer.back = U.Button(f, "", 148, function()
        Azaath.PlaySound("igMainMenuOptionCheckBoxOff")
        ShowStep(S.step - 1)
    end)
    footer.back:SetHeight(32)
    footer.back:SetPoint("RIGHT", footer.skipStep, "LEFT", -8, 0)
    footer.pending = U.Text(f, 12, C.reload, Azaath.media.fontBold)
    footer.pending:SetWordWrap(false)
    footer.pending:SetPoint("LEFT", footer.cancel, "RIGHT", 10, 0)
end

local function Build()
    shade = CreateFrame("Frame", nil, UIParent)
    shade:SetAllPoints(UIParent)
    shade:SetFrameStrata("FULLSCREEN_DIALOG")
    shade:SetFrameLevel(1)
    shade:EnableMouse(true)
    local dark = U.Tex(shade, "BACKGROUND", nil, 0, 0, 0, 0.64)
    dark:SetAllPoints()
    shade:Hide()

    win = CreateFrame("Frame", "AzaathUISetup", UIParent)
    win:SetSize(G.W, G.H)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("FULLSCREEN_DIALOG")
    win:SetFrameLevel(20)
    win:SetToplevel(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    U.Box(win, C.bg, 1, C.gold, 0.6)
    win:Hide()
    tinsert(UISpecialFrames, "AzaathUISetup")

    local inner = CreateFrame("Frame", nil, win)
    inner:SetPoint("TOPLEFT", 6, -6)
    inner:SetPoint("BOTTOMRIGHT", -6, 6)
    Azaath.SetBackdrop(inner, { edgeFile = Azaath.media.blank, edgeSize = 1 })
    inner:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.18)
    U.Chrome(win, 112)

    BuildHeader()
    BuildSteps()
    BuildFooter()

    STEP_DEFS = BuildStepDefs()
    IndexStepPaths()

    local body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", win, "TOPLEFT", G.pad, -G.headerH - G.stepsH - 2)
    body:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -G.pad, G.footerH + 6)

    local builders = {
        BuildWelcome,
        BuildRows("step2", "INV_Enchant_ShardBrilliantLarge", STEP_DEFS[2]),
        BuildModules,
        BuildRows("step4", "Ability_Warrior_BattleShout", STEP_DEFS[4]),
        BuildRows("step5", "Ability_EyeOfTheOwl", STEP_DEFS[5]),
        BuildRows("step6", "INV_Misc_Map_01", STEP_DEFS[6]),
        BuildRows("step7", "INV_Misc_Coin_02", STEP_DEFS[7]),
        BuildFinish,
    }
    for i, fn in ipairs(builders) do
        local pg = CreateFrame("Frame", nil, body)
        pg:SetAllPoints(body)
        pg.slideParent = body
        pg:Hide()
        W[i] = {}
        fn(pg, W[i])
        pages[i] = pg
    end

    win:SetScript("OnShow", function()
        win.closing = nil
        Azaath.PlaySound("igCharacterInfoOpen")
        FitScale()
        shade:Show()
    end)
    win:SetScript("OnHide", function()
        U.HideTip()
        shade:Hide()
        if S.combatHide then return end
        Azaath.PlaySound("igCharacterInfoClose")
        if Azaath.db and Azaath.db.setup then Azaath.db.setup.seen = true end
    end)
end

--------------------------------------------------------------------------------
-- API pública e proteção de combate
--------------------------------------------------------------------------------
function M.Open(isAuto)
    if InCombatLockdown() then
        S.pendingOpen = true
        if not isAuto then Azaath:Print(L("setup.msg.combat")) end
        return
    end
    if not win then Build() end
    if win:IsShown() then return end
    if not S.resumeAfterCombat then
        wipe(S.staged); wipe(S.snapshots); wipe(S.keySnaps); wipe(S.skipped); wipe(S.visited)
        S.step = 1
        S.profile = (Azaath.db.setup and Azaath.db.setup.done) and "custom" or "full"
        if S.profile == "full" then ApplyProfile("full") end
    end
    S.resumeAfterCombat, S.pendingOpen = false, false
    if U.IsShown and U.IsShown() then U.Hide() end
    Localize()
    win:SetAlpha(0); shade:SetAlpha(0)
    win:Show()
    ShowStep(S.step, true)
    Fade(win, 1, 0.25); Fade(shade, 1, 0.25)
end
U.OpenSetup = M.Open

function M.Close()
    if not (win and win:IsShown()) then return end
    win.closing = true
    Fade(shade, 0, 0.18)
    Fade(win, 0, 0.18, function(self) self:Hide() end)
end

function M.Finish()
    if InCombatLockdown() then return end
    if Commit() then ReloadUI(); return end
    Azaath:Print(L("setup.msg.done"))
    M.Close()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        if win and win:IsShown() and win.closing then
            win:SetScript("OnUpdate", nil); win:Hide()
        elseif win and win:IsShown() then
            S.resumeAfterCombat, S.combatHide = true, true
            win:SetScript("OnUpdate", nil); win:Hide()
            S.combatHide = false
        end
    elseif S.resumeAfterCombat or S.pendingOpen then
        M.Open(true)
    end
end)

function M:OnInitialize()
    local db = Azaath.db
    if type(db.setup) ~= "table" then
        db.setup = { seen = not Azaath.freshDB, done = false, hinted = Azaath.freshDB and true or false }
    end
end

function M:OnEnable()
    -- O Tutorial.lua cuida da primeira execução (abre sozinho). O assistente
    -- completo continua disponível por /azaath setup e pelo botão do Tutorial.
end

if Azaath.commands then
    Azaath.commands.setup = function() M.Open() end
    Azaath.commands.tutorial = Azaath.commands.setup
end
