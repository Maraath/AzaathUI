--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Config/Options.lua
    Dados do painel de configuração: aplicação ao vivo das opções, migração do
    banco do painel e o ESQUEMA das abas (sem textos: rótulos e descrições
    saem de Locale.lua pela chave de cada linha, normalmente o caminho no banco).

    Linha:
      t       = "toggle" | "slider" | "choice" | "button" | "note"
      path    = caminho em AzaathUIDB ("compass.width"); também é a chave do texto
      key     = chave do texto quando difere do caminho
      neg     = o banco guarda negativo (distância do topo), o controle mostra positivo
      get/set = acesso próprio; resetPaths = caminhos restaurados pelo "Restaurar seção"
      apply   = função chamada após mudar; reload = true se só vale após /reload
      needs   = caminho que precisa estar ligado; when/why = condição própria + texto
------------------------------------------------------------------------------]]

local _, Azaath = ...
local U = Azaath.ConfigUI

local type = type

--------------------------------------------------------------------------------
-- Banco por caminho
--------------------------------------------------------------------------------
function U.Resolve(path, root)
    local t, last = root or Azaath.db, nil
    for key in path:gmatch("[^%.]+") do
        if last then
            if type(t[last]) ~= "table" then
                if root then return nil end
                t[last] = {}
            end
            t = t[last]
        end
        last = key
    end
    return t, last
end

function U.DefaultOf(path)
    local t, k = U.Resolve(path, Azaath.defaults)
    if t then return t[k] end
end

--------------------------------------------------------------------------------
-- Aplicação imediata por módulo
--------------------------------------------------------------------------------
local A = {}
U.Apply = A

local function CallApply(modName, method)
    local mod = Azaath:GetModule(modName)
    method = method or "ApplyLayout"
    if mod and mod[method] then mod[method](mod) end
end
A.Call = CallApply

A.Compass     = function() CallApply("Compass") end
A.Experience  = function() CallApply("Experience") end
A.UnitFrames  = function() CallApply("UnitFrames") end
A.BlizzPlayer = function() CallApply("BlizzPlayerFrame") end
A.BlizzTarget = function() CallApply("BlizzPlayerFrame", "ApplyTarget") end
A.PetFrame    = function() CallApply("PetFrame") end
A.AmmoFrame   = function() CallApply("AmmoFrame") end
A.ActionBars  = function() CallApply("ActionBars") end
A.Rotation    = function() local m = Azaath:GetModule("RotationAssist"); if m and m.ApplySettings then m:ApplySettings() end end
A.StancePet   = function() CallApply("StancePetBars") end
A.MicroMenu   = function() CallApply("MicroMenu") end
A.CastBar     = function() CallApply("CastBar") end
A.Auras       = function() CallApply("Auras") end
A.Party       = function() CallApply("PartyFrames") end
A.QuestTracker = function() CallApply("QuestTracker") end
A.Minimap     = function() CallApply("Minimap") end
A.Dialog      = function() CallApply("Dialog") end
A.NpcCamera   = function() CallApply("NpcCamera") end
A.Loot        = function() CallApply("Loot") end
A.LootCelebration = function() CallApply("LootCelebration") end
A.TestCelebration = function()
    local lc = Azaath:GetModule("LootCelebration")
    if lc and lc.Test then lc:Test("showcase") end
end
A.TestLegendary = function()
    local lc = Azaath:GetModule("LootCelebration")
    if lc and lc.Test then lc:Test("legendary") end
end
A.OpenLootJournal = function()
    if Azaath.LootCel and Azaath.LootCel.ToggleJournal then
        Azaath.LootCel.ToggleJournal(true)
    end
end
A.ActionCam   = function() CallApply("ActionCam") end
A.BDOHUD      = function() CallApply("BDOHUD") end
A.LootBeam    = function() CallApply("LootBeam", "ApplyConfig") end
A.ItemCard    = function() CallApply("ItemCard", "ApplyConfig") end
A.Chat        = function() CallApply("Chat", "RefreshStyle") end
A.Olho        = function() CallApply("OlhoAzaath", "ApplyConfig") end
A.Character   = function() CallApply("Character", "Layout") end
A.AuraWatch   = function() CallApply("AuraWatch") end
A.DataTexts   = function() CallApply("DataTexts") end
A.Tooltip     = function() CallApply("Tooltip") end
A.Inventory   = function()
    local m = Azaath:GetModule("Inventory")
    if m and m.Refresh then m:Refresh() end
end

-- posição/escala das notificações: mostra exemplos para ver onde ficam
A.LootFeed = function()
    CallApply("Loot")
    local loot = Azaath:GetModule("Loot")
    if loot and loot.TestFeed and loot.HasFeedEntries and not loot:HasFeedEntries() then
        loot:TestFeed()
    end
end

A.CompassEnabled = function(v)
    local compass = Azaath:GetModule("Compass")
    if compass and compass.SetEnabled then compass:SetEnabled(v) end
end

A.ExperienceEnabled = function(v)
    local xp = Azaath:GetModule("Experience")
    if xp and xp.SetEnabled then xp:SetEnabled(v) else A.Experience() end
end

-- Inventário com/sem personagem. Desligar com a mochila aberta fecha o
-- personagem na hora; ligar vale na próxima vez que abrir.
A.InventoryUnified = function(v)
    local db = Azaath.db.inventory
    -- O antigo "unified" e o novo openMode precisam andar juntos: se ficar
    -- unified=true, OpenMode() sempre voltava para "camera" e as opções
    -- Painel Equipado / Só a mochila (inclusive pela skin Blizzard) não valiam.
    db.unified = (v ~= false)
    if v ~= false then
        db.openMode = "camera"
    elseif db.openMode == "camera" then
        db.openMode = "bags"
    end
    local inv0 = Azaath:GetModule("Inventory")
    if inv0 and inv0.SyncEquipPanel then inv0:SyncEquipPanel() end
    if v ~= false then return end
    local inv, char = Azaath:GetModule("Inventory"), Azaath:GetModule("Character")
    if inv and inv.IsOpen and inv:IsOpen() and char and char.IsOpen and char:IsOpen() then
        char:Close(true)
    end
end

-- Troca de skin ou de barras: cada combinação tem a sua geometria
-- (Core: Azaath.LayoutKey/SwitchLayoutProfile); depois todos se reposicionam.
A.Layout = function()
    if Azaath.EnforceSkinBars then Azaath.EnforceSkinBars() end
    local key = Azaath.LayoutKey and Azaath.LayoutKey()
    local hadProfile = key and Azaath.SwitchLayoutProfile and Azaath.SwitchLayoutProfile(key)
    if not hadProfile then
        local ab = Azaath.db.actionbars
        if ab.bar1 then ab.bar1.customPos = false end
        if ab.bar2 then ab.bar2.customPos = false end
        if ab.bar3 then ab.bar3.customPos = false end
    end
    for _, mod in Azaath:IterateModules() do
        if mod.ApplyLayout then
            local ok, err = pcall(mod.ApplyLayout, mod)
            if not ok and Azaath.LogError then Azaath.LogError("AzaathUI layout " .. tostring(err)) end
        end
    end
end
A.SkinChoice = function()
    -- A skin é o "tema" do painel: leva junto os estilos das barras, quadros,
    -- grupo, castbar, mochila, menu, minimapa, mapa, rastreador e placas.
    if Azaath.ApplySkinLook then
        local ok, err = pcall(Azaath.ApplySkinLook)
        if not ok and Azaath.LogError then Azaath.LogError("AzaathUI skin look: " .. tostring(err)) end
    end
    A.Layout()
    U.ShowPopup("AZAATHUI_SKIN_RELOAD")
end
A.BarChoice  = function() A.Layout(); U.ShowPopup("AZAATHUI_BARS_RELOAD") end
-- Escolhas de aparência que só ficam completas depois de /reload
A.ReloadPrompt = function() U.ShowPopup("AZAATHUI_STYLE_RELOAD") end

A.MagicPath = function(v)
    local nav = Azaath:GetModule("QuestNav")
    if nav and nav.SetMagicPathEnabled then nav:SetMagicPathEnabled(v) end
end

A.Scale = function() Azaath:ApplyScale() end
A.Shown = function(v) Azaath:SetUIShown(v) end

-- Testes
A.TestCast = function()
    local castbar = Azaath:GetModule("CastBar")
    if castbar and castbar.Test then castbar:Test() end
    local np = Azaath:GetModule("Nameplates")
    if np and np.Test then np:Test() end
end
A.TestPlates = function()
    local np = Azaath:GetModule("Nameplates")
    if np and np.Test then np:Test() end
end
A.OpenPlatesDesigner = function()
    if Azaath.ConfigUI and Azaath.ConfigUI.Hide then Azaath.ConfigUI.Hide() end
    local np = Azaath:GetModule("Nameplates")
    if np and np.OpenDesigner then np:OpenDesigner() end
end
A.SyncPlateStyle = function(v)
    local np = Azaath.NP
    if np and np.db and v and v ~= "native" then
        local map = { auto = "modern", azaath = "azaath", zerker = "bdo", minimal = "bdo_pill", blizzard = "blizzard" }
        np.ApplyBarStylePreset(map[v] or "modern", false)
    end
    A.Layout()
end
A.SyncPlateSetting = function()
    local np = Azaath.NP
    local cfg = Azaath.db and Azaath.db.nameplates
    if np and np.db and cfg then
        np.db.general.enabled = cfg.enabled ~= false
        np.db.general.utilityNPCs = cfg.utilityNPCs ~= false
        np.db.general.hideWorldNames = cfg.hideWorldNames ~= false
        np.db.general.friendlyNpcHideMyPet = (cfg.showMyPet == false)
        np.db.general.friendlyNpcHidePets = (cfg.showAllyPets == false)
        np.db.general.showCompanionNames = (cfg.showCompanions == true)
        if cfg.width and cfg.width >= 80 then
            np.db.units.enemynpc.healthWidth = cfg.width
            np.db.units.enemynpc.castWidth = cfg.width + 4
        end
        np.db.cast.enabled = cfg.castBar ~= false
        if np.db.classResources then
            np.db.classResources.enabled = cfg.comboPoints ~= false
        end
        np.InvalidateUnitProfiles()
        np.RefreshAll()
        if np.RefreshBlizzCombo then np.RefreshBlizzCombo() end
    end
end
A.OpenLore = function()
    if Azaath.ConfigUI and Azaath.ConfigUI.Hide then Azaath.ConfigUI.Hide() end
    local qg = Azaath:GetModule("QuestGuideMenu")
    if qg and qg.Open then qg:Open() end
end
A.TestDamage = function()
    local ct = Azaath:GetModule("CombatText")
    if ct and ct.Test then ct:Test() end
end
A.TestFeed = function()
    local loot = Azaath:GetModule("Loot")
    if loot and loot.TestFeed then loot:TestFeed() end
end
A.TestRolls = function()
    local r = Azaath:GetModule("LootRolls")
    if r and r.Preview then r:Preview() end
end
A.TestBeam = function()
    local beam = Azaath:GetModule("LootBeam")
    if beam and beam.ToggleTest then beam:ToggleTest() end
end

--------------------------------------------------------------------------------
-- Condições
--------------------------------------------------------------------------------
local function IsBDO()        return Azaath.IsBDO and Azaath.IsBDO() end
local function NotBDO()       return not IsBDO() end
local function IsBlizzSkin()  return Azaath.IsBlizzSkin and Azaath.IsBlizzSkin() end
local function IsModernSkin()
    local s = Azaath.GetSkin and Azaath.GetSkin()
    return s == "modern" or s == "elegancy"
end
local function IsBlizzBars()  return Azaath.IsBlizzBars and Azaath.IsBlizzBars() end
local function NotBlizzBars() return not IsBlizzBars() end
local function CastStyle(s)   return function() return Azaath.db.castbar.player.style == s end end
local function XPFixedWidth() return (Azaath.db.experience.width or 0) > 0 end

--------------------------------------------------------------------------------
-- Diálogos (textos trocados conforme o idioma na hora de mostrar)
--------------------------------------------------------------------------------
local POPUPS = {
    AZAATHUI_SKIN_RELOAD   = { text = "pop.skin",    yes = "pop.reloadNow", no = "pop.later",
                                 accept = function() ReloadUI() end },
    AZAATHUI_BAG_RELOAD    = { text = "pop.bag",     yes = "pop.reloadNow", no = "pop.later",
                                 accept = function() ReloadUI() end },
    AZAATHUI_STYLE_RELOAD  = { text = "pop.style",   yes = "pop.reloadNow", no = "pop.later",
                                 accept = function() ReloadUI() end },
    AZAATHUI_BARS_RELOAD   = { text = "pop.bars",    yes = "pop.reloadNow", no = "pop.later",
                                 accept = function() ReloadUI() end },
    AZAATHUI_RESET         = { text = "pop.reset",   yes = "pop.yes", no = "pop.no",
                                 accept = function() Azaath.ResetDB(); ReloadUI() end },
    AZAATHUI_RESET_ELEMENTS = { text = "pop.resetElements", yes = "pop.yes", no = "pop.no",
                                 accept = function() local m = Azaath:GetModule("Config"); if m then m:ResetAllElements() end end },
    AZAATHUI_SECTION_RESET = { text = "pop.section", yes = "pop.yes", no = "pop.no",
                                 accept = function(_, data) if data and data.run then data.run() end end },
    AZAATHUI_PROFILE_RESET = { text = "pop.profileReset", yes = "pop.yes", no = "pop.no",
                                 accept = function() if Azaath.ResetProfile then Azaath:ResetProfile() end end },
    AZAATHUI_PROFILE_COPY  = { text = "pop.profileCopy", yes = "pop.yes", no = "pop.no",
                                 accept = function(_, data)
                                     if data and data.from and Azaath.CopyProfile and Azaath:CopyProfile(data.from) then
                                         Azaath:Print(Azaath.L("perfil '%s' copiado para o atual.", "profile '%s' copied to current."), data.from)
                                     end
                                 end },
    AZAATHUI_PROFILE_DELETE = { text = "pop.profileDelete", yes = "pop.yes", no = "pop.no",
                                 accept = function(_, data)
                                     if data and data.target and Azaath.DeleteProfile and Azaath:DeleteProfile(data.target) then
                                         Azaath:Print(Azaath.L("perfil '%s' apagado.", "profile '%s' deleted."), data.target)
                                         if data.onDone then data.onDone() end
                                         if U.RefreshVisible then U.RefreshVisible() end
                                     end
                                 end },
}

function U.ShowPopup(name, data, ...)
    local def = POPUPS[name]
    if not (def and StaticPopup_Show) then return end
    local d = StaticPopupDialogs[name] or {}
    StaticPopupDialogs[name] = d
    d.text = U.L(def.text)
    d.button1 = U.L(def.yes)
    d.button2 = U.L(def.no)
    d.OnAccept = def.accept
    d.timeout, d.whileDead, d.hideOnEscape, d.preferredIndex = 0, 1, 1, 3
    local dialog = StaticPopup_Show(name, ...)
    if dialog then dialog.data = data end
    return dialog
end

--------------------------------------------------------------------------------
-- Migração do banco do painel (as opções em si não mudaram de lugar no banco:
-- a reorganização é só visual, então os SavedVariables antigos valem como estão)
--------------------------------------------------------------------------------
local LANGS = { auto = true, ptBR = true, enUS = true }
local PAGE_MIGRATE = {
    character = "unitframes",
    target    = "unitframes",
    party     = "unitframes",
    auction   = "inventory",
    advanced  = "general",
}

function U.Migrate()
    local db = Azaath.db
    if not db then return end
    if type(db.config) ~= "table" then db.config = {} end
    local cfg = db.config
    if not LANGS[cfg.lang or ""] then cfg.lang = "auto" end
    local s = tonumber(cfg.scale) or 1
    cfg.scale = s < 0.8 and 0.8 or (s > 1.3 and 1.3 or s)
    if type(cfg.page) ~= "string" then
        cfg.page = "general"
    elseif PAGE_MIGRATE[cfg.page] then
        cfg.page = PAGE_MIGRATE[cfg.page]
    end
    -- A largura fixa da XP agora começa em 200 px (0 continua sendo "automática")
    local xp = db.experience
    if xp and type(xp.width) == "number" and xp.width > 0 and xp.width < 200 then xp.width = 200 end
end

local function SyncBlizz(hbKey)
    return function(v)
        if Azaath.db and Azaath.db.hideBlizzard then
            Azaath.db.hideBlizzard[hbKey] = v and true or false
        end
    end
end

local function SyncBlizzBuffs()
    local au = Azaath.db and Azaath.db.auras
    local hb = Azaath.db and Azaath.db.hideBlizzard
    if au and hb then
        hb.buffs = ((au.playerBuffs and au.playerBuffs.enabled) or (au.playerDebuffs and au.playerDebuffs.enabled)) and true or false
    end
end

--------------------------------------------------------------------------------
-- Esquema das abas (5 Macro-Domínios · 14 módulos sem redundâncias)
--------------------------------------------------------------------------------
local ICON = "Interface\\Icons\\"

local profileUI = { copyFrom = nil, copyGroup = "__all__", delTarget = nil }
local function OtherProfiles()
    local cur = Azaath.CurrentProfile and Azaath:CurrentProfile() or "Default"
    local map, ord = {}, {}
    for _, name in ipairs(Azaath.ListProfiles and Azaath:ListProfiles() or {}) do
        if name ~= cur then
            map[name] = name
            ord[#ord + 1] = name
        end
    end
    return map, ord
end
local function PickOtherProfile(curVal)
    local map, ord = OtherProfiles()
    if curVal and map[curVal] then return curVal end
    return ord[1]
end
local function HasOtherProfiles()
    local _, ord = OtherProfiles()
    return #ord > 0
end
local function AllProfiles()
    local map, ord = {}, {}
    for _, name in ipairs(Azaath.ListProfiles and Azaath:ListProfiles() or { "Default" }) do
        map[name] = name
        ord[#ord + 1] = name
    end
    return map, ord
end
local function ModuleGroupOptions()
    local map, ord = { __all__ = U.L("o.profile.group=__all__") }, { "__all__" }
    for _, k in ipairs(Azaath.PROFILE_MODULE_GROUPS or {}) do
        map[k] = U.L("o.profile.group=" .. k)
        ord[#ord + 1] = k
    end
    return map, ord
end

local HUB_MODULES = {
    { key = "actionbars",   icon = ICON .. "Ability_DualWield",            paths = { "actionbars.enabled", "actionbars.stance.enabled", "actionbars.pet.enabled" }, hb = "actionBars" },
    { key = "player",       icon = ICON .. "INV_Misc_Head_Human_01",       paths = { "unitframes.player.enabled" }, hb = "playerFrame" },
    { key = "target",       icon = ICON .. "Ability_Hunter_SniperShot",    paths = { "unitframes.target.enabled" }, hb = "targetFrame" },
    { key = "pet",          icon = ICON .. "Ability_Hunter_BeastCall",     paths = { "unitframes.pet.enabled" }, hb = "petFrame" },
    { key = "party",        icon = ICON .. "Spell_Holy_PrayerOfHealing02", paths = { "party.enabled" }, hb = "partyFrames" },
    { key = "auras",        icon = ICON .. "Spell_Holy_WordFortitude",     paths = { "auras.playerBuffs.enabled", "auras.playerDebuffs.enabled" }, hb = "buffs" },
    { key = "nameplates",   icon = ICON .. "Ability_Warrior_BattleShout",  paths = { "nameplates.enabled" }, onToggle = A.SyncPlateSetting },
    { key = "castbar",      icon = ICON .. "Spell_Fire_FlameBolt",         paths = { "castbar.player.enabled", "castbar.target.enabled" } },
    { key = "combattext",   icon = ICON .. "Ability_Warrior_Rampage",      paths = { "combattext.enabled", "combattext.hideBlizzard" } },
    { key = "minimap",      icon = ICON .. "INV_Misc_Spyglass_03",         paths = { "minimap.enabled" }, hb = "minimap" },
    { key = "worldmap",     icon = ICON .. "INV_Misc_Map_01",              paths = { "worldmap.enabled" } },
    { key = "questtracker", icon = ICON .. "INV_Misc_Book_08",             paths = { "questtracker.enabled" }, hb = "questTracker" },
    { key = "inventory",    icon = ICON .. "INV_Misc_Bag_08",              paths = { "inventory.enabled" } },
    { key = "character",    icon = ICON .. "INV_Chest_Chain_05",           paths = { "character.enabled" } },
    { key = "sheet",        icon = ICON .. "INV_Misc_Book_09",             paths = { "sheet.enabled" } },
    { key = "talents",      icon = ICON .. "Ability_Marksmanship",         paths = { "talents.enabled" } },
    { key = "spellbook",    icon = ICON .. "INV_Misc_Book_11",             paths = { "spellbook.enabled" } },
    { key = "professions",  icon = ICON .. "Trade_BlackSmithing",          paths = { "professions.enabled" } },
    { key = "dialog",       icon = ICON .. "INV_Misc_Note_01",             paths = { "dialog.enabled" } },
    { key = "merchant",     icon = ICON .. "INV_Misc_Coin_01",             paths = { "merchant.enabled" } },
    { key = "loot",         icon = ICON .. "INV_Misc_Coin_02",             paths = { "loot.enabled" } },
    { key = "chat",         icon = ICON .. "INV_Scroll_08",                paths = { "chat.enabled" } },
}

local function RunSkinPreset(skinKey)
    if Azaath.ApplySkinPreset then
        local ok, needReload = Azaath:ApplySkinPreset(skinKey)
        if ok and needReload then
            if U.MarkReload then U.MarkReload() end
            if U.ShowPopup then U.ShowPopup("AZAATHUI_SKIN_RELOAD") end
        end
    end
end

U.PAGES = {
    ----------------------------------------------------------------------------
    -- DOMÍNIO 1: PAINEL & TEMA
    ----------------------------------------------------------------------------
    { key = "general", domain = "domain.core", icon = ICON .. "INV_Misc_Gear_01", sections = {
        { key = "sec.interface", rows = {
            { t = "toggle", path = "enabled", apply = A.Shown },
            { t = "slider", path = "scale", min = 0.6, max = 1.5, step = 0.05, fmt = "%.2fx", apply = A.Scale },
            { t = "slider", path = "config.scale", min = 0.8, max = 1.3, step = 0.05, fmt = "%.2fx",
              apply = function() U.ApplyWindowScale() end },
            { t = "choice", path = "layoutContext",
              apply = function() if Azaath.Movers then Azaath.Movers.ApplyContext() end end,
              options = { { v = "auto" }, { v = "solo" }, { v = "party" }, { v = "raid" }, { v = "pvp" } } },
            { t = "button", key = "btn.resetElements",
              run = function() U.ShowPopup("AZAATHUI_RESET_ELEMENTS") end },
            { t = "button", key = "btn.factoryReset", danger = true,
              run = function() U.ShowPopup("AZAATHUI_RESET") end },
        } },
        { key = "sec.language", rows = {
            { t = "choice", path = "config.lang",
              options = { { v = "auto" }, { v = "ptBR" }, { v = "enUS" } },
              apply = function() if U.Relocalize then U.Relocalize() end end },
        } },
        { key = "sec.moduleHub", noReset = true, rows = {
            { t = "modulegrid", key = "modulegrid.hub", modules = HUB_MODULES },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "appearance", domain = "domain.core", icon = ICON .. "INV_Enchant_ShardBrilliantLarge", sections = {
        { key = "sec.skinPresets", noReset = true, rows = {
            { t = "button", key = "btn.presetModern",   run = function() RunSkinPreset("modern") end },
            { t = "button", key = "btn.presetElegancy", run = function() RunSkinPreset("elegancy") end },
            { t = "button", key = "btn.presetBdo",      run = function() RunSkinPreset("bdo") end },
            { t = "button", key = "btn.presetBlizzard", run = function() RunSkinPreset("blizzard") end },
        } },
        { key = "sec.themeAccent", rows = {
            { t = "toggle", path = "theme.useClassAccent", apply = function() Azaath:ApplyAccent() end },
            { t = "color",  path = "theme.accent",
              when = function() return not (Azaath.db.theme and Azaath.db.theme.useClassAccent) end,
              apply = function() Azaath:ApplyAccent() end },
            { t = "select", path = "theme.font",
              options = function() return Azaath:GetFontOptions() end,
              apply = function() if Azaath.ApplyFontToAll then Azaath:ApplyFontToAll() end end },
            { t = "slider", path = "theme.fontSize", min = 10, max = 18, step = 1, fmt = "%d pt",
              apply = function() if Azaath.ApplyFontToAll then Azaath:ApplyFontToAll() end end },
            { t = "choice", path = "theme.fontOutline",
              options = { { v = "NONE" }, { v = "OUTLINE" }, { v = "THICKOUTLINE" }, { v = "SHADOW" } },
              apply = function() if Azaath.ApplyFontToAll then Azaath:ApplyFontToAll() end end },
            { t = "select", path = "theme.statusbar",
              options = function() return Azaath:GetStatusBarOptions() end,
              apply = function() if Azaath.ApplyTheme then Azaath:ApplyTheme("bar") end end },
            { t = "toggle", path = "theme.panelHairline",
              apply = function() if Azaath.ApplyTheme then Azaath:ApplyTheme("frame") end end },
            { t = "button", key = "btn.applyFontAll",
              run = function() if Azaath.ApplyFontToAll then Azaath:ApplyFontToAll() end end },
        } },
        { key = "sec.skin", rows = {
            { t = "choice", path = "skin", reload = true, onChange = A.SkinChoice,
              options = { { v = "modern" }, { v = "elegancy" }, { v = "bdo" }, { v = "blizzard" } } },
            { t = "choice", path = "unitframes.style", reload = true, apply = A.UnitFrames, when = IsModernSkin,
              onChange = A.ReloadPrompt,
              options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" } } },
            -- Zerker (BDO)
            { t = "slider", path = "bdo.scale", min = 0.5, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.BDOHUD, when = IsBDO, geo = true },
            { t = "slider", path = "bdo.offsetX", min = 0, max = 800, step = 2, fmt = "%d px", apply = A.BDOHUD, when = IsBDO, geo = true },
            { t = "slider", path = "bdo.offsetY", min = 0, max = 600, step = 2, fmt = "%d px", apply = A.BDOHUD, when = IsBDO, geo = true },
            -- Blizzard (Jogador)
            { t = "choice", path = "unitframes.blizzPlayer.border", apply = A.BlizzPlayer, when = IsBlizzSkin,
              options = { { v = "paladin" }, { v = "auto" }, { v = "none" } } },
            { t = "choice", path = "unitframes.blizzPlayer.statusText", apply = A.BlizzPlayer, when = IsBlizzSkin,
              options = { { v = "auto" }, { v = "none" }, { v = "percent" }, { v = "numeric" }, { v = "both" } } },
            { t = "slider", path = "unitframes.blizzPlayer.scale", min = 0.5, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.BlizzPlayer, when = IsBlizzSkin, geo = true },
            { t = "slider", path = "unitframes.blizzPlayer.offsetX", min = 0, max = 900, step = 2, fmt = "%d px", apply = A.BlizzPlayer, when = IsBlizzSkin, geo = true },
            { t = "slider", path = "unitframes.blizzPlayer.offsetY", neg = true, min = 0, max = 700, step = 2, fmt = "%d px", apply = A.BlizzPlayer, when = IsBlizzSkin, geo = true },
            -- Blizzard (Alvo)
            { t = "slider", path = "unitframes.blizzTarget.scale", min = 0.5, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.BlizzTarget, when = IsBlizzSkin, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.blizzTarget.offsetX", min = 0, max = 1600, step = 2, fmt = "%d px", apply = A.BlizzTarget, when = IsBlizzSkin, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.blizzTarget.offsetY", neg = true, min = 0, max = 900, step = 2, fmt = "%d px", apply = A.BlizzTarget, when = IsBlizzSkin, needs = "unitframes.target.enabled", geo = true },
            -- Azaath Modern (barras de vida/recurso + XP)
            { t = "toggle", path = "unitframes.player.fadeOutOfCombat", half = true, apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled" },
            { t = "toggle", path = "experience.enabled", half = true, apply = A.ExperienceEnabled, when = IsModernSkin },
            { t = "toggle", path = "experience.showAtMax", half = true, apply = A.Experience, when = IsModernSkin, needs = "experience.enabled" },
            { t = "toggle", path = "experience.showBadge", half = true, apply = A.Experience, when = IsModernSkin, needs = "experience.enabled" },
            { t = "toggle", key = "experience.autoWidth", half = true, when = IsModernSkin, needs = "experience.enabled",
              resetPaths = { "experience.width", "experience.offsetX" },
              get = function() return (Azaath.db.experience.width or 0) <= 0 end,
              set = function(v)
                  Azaath.db.experience.width = v and 0 or 1000
                  if v then Azaath.db.experience.offsetX = 0 end
              end,
              apply = A.Experience },
            { t = "slider", path = "unitframes.player.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "unitframes.player.width", min = 160, max = 600, step = 5, fmt = "%d px", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "unitframes.player.healthHeight", min = 8, max = 40, step = 1, fmt = "%d px", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "unitframes.player.powerHeight", min = 2, max = 20, step = 1, fmt = "%d px", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "unitframes.player.healthFont", min = 9, max = 24, step = 1, fmt = "%d pt", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "unitframes.player.offsetX", min = -700, max = 700, step = 2, fmt = "%d px", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "unitframes.player.offsetY", min = 10, max = 600, step = 2, fmt = "%d px", apply = A.UnitFrames, when = IsModernSkin, needs = "unitframes.player.enabled", geo = true },
            { t = "slider", path = "experience.width", min = 200, max = 1920, step = 10, fmt = "%d px",
              apply = A.Experience, needs = "experience.enabled", when = function() return IsModernSkin() and XPFixedWidth() end, geo = true },
            { t = "slider", path = "experience.height", min = 3, max = 28, step = 1, fmt = "%d px", apply = A.Experience, when = IsModernSkin, needs = "experience.enabled", geo = true },
            { t = "slider", path = "experience.segments", min = 1, max = 40, step = 1, fmt = "%d", apply = A.Experience, when = IsModernSkin, needs = "experience.enabled", geo = true },
            { t = "slider", path = "experience.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Experience, when = IsModernSkin, needs = "experience.enabled", geo = true },
            { t = "slider", path = "experience.offsetX", min = -800, max = 800, step = 2, fmt = "%d px", apply = A.Experience, when = IsModernSkin, needs = "experience.enabled", geo = true },
            { t = "slider", path = "experience.offsetY", min = 0, max = 600, step = 1, fmt = "%d px", apply = A.Experience, when = IsModernSkin, needs = "experience.enabled", geo = true },
            { t = "slider", path = "experience.badgeSize", min = 18, max = 64, step = 1, fmt = "%d px", apply = A.Experience, when = IsModernSkin, needs = "experience.showBadge", geo = true },
            { t = "slider", path = "experience.badgeScale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Experience, when = IsModernSkin, needs = "experience.showBadge", geo = true },
        } },
        { key = "sec.skins", rows = {
            { t = "toggle", path = "skins.itemCard", half = true, apply = A.ItemCard },
            { t = "toggle", path = "skins.itemCardSparks", half = true, needs = "skins.itemCard" },
            { t = "toggle", path = "skins.tooltips", half = true, reload = true },
            { t = "toggle", path = "skins.popups", half = true, reload = true },
            { t = "slider", path = "skins.itemCardScale", min = 0.7, max = 1.5, step = 0.05, fmt = "%.2fx", needs = "skins.itemCard" },
        } },
        { key = "sec.datatexts", rows = {
            { t = "toggle", path = "datatexts.enabled", half = true, apply = A.DataTexts },
            { t = "toggle", path = "datatexts.backdrop", half = true, apply = A.DataTexts, needs = "datatexts.enabled" },
            { t = "slider", path = "datatexts.width", min = 180, max = 1200, step = 10, fmt = "%d px", apply = A.DataTexts, needs = "datatexts.enabled", geo = true },
            { t = "slider", path = "datatexts.height", min = 16, max = 40, step = 1, fmt = "%d px", apply = A.DataTexts, needs = "datatexts.enabled", geo = true },
            { t = "slider", path = "datatexts.scale", min = 0.6, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.DataTexts, needs = "datatexts.enabled", geo = true },
            { t = "select", key = "datatexts.slot1", half = true, needs = "datatexts.enabled", resetPaths = { "datatexts.slots" }, apply = A.DataTexts,
              options = function() return Azaath.GetDataTextOptions and Azaath.GetDataTextOptions() or {} end,
              get = function() return Azaath.db.datatexts and Azaath.db.datatexts.slots and Azaath.db.datatexts.slots[1] or "gold" end,
              set = function(v) if Azaath.db.datatexts then Azaath.db.datatexts.slots = Azaath.db.datatexts.slots or {}; Azaath.db.datatexts.slots[1] = v end end },
            { t = "select", key = "datatexts.slot2", half = true, needs = "datatexts.enabled", resetPaths = { "datatexts.slots" }, apply = A.DataTexts,
              options = function() return Azaath.GetDataTextOptions and Azaath.GetDataTextOptions() or {} end,
              get = function() return Azaath.db.datatexts and Azaath.db.datatexts.slots and Azaath.db.datatexts.slots[2] or "bags" end,
              set = function(v) if Azaath.db.datatexts then Azaath.db.datatexts.slots = Azaath.db.datatexts.slots or {}; Azaath.db.datatexts.slots[2] = v end end },
            { t = "select", key = "datatexts.slot3", half = true, needs = "datatexts.enabled", resetPaths = { "datatexts.slots" }, apply = A.DataTexts,
              options = function() return Azaath.GetDataTextOptions and Azaath.GetDataTextOptions() or {} end,
              get = function() return Azaath.db.datatexts and Azaath.db.datatexts.slots and Azaath.db.datatexts.slots[3] or "durability" end,
              set = function(v) if Azaath.db.datatexts then Azaath.db.datatexts.slots = Azaath.db.datatexts.slots or {}; Azaath.db.datatexts.slots[3] = v end end },
            { t = "select", key = "datatexts.slot4", half = true, needs = "datatexts.enabled", resetPaths = { "datatexts.slots" }, apply = A.DataTexts,
              options = function() return Azaath.GetDataTextOptions and Azaath.GetDataTextOptions() or {} end,
              get = function() return Azaath.db.datatexts and Azaath.db.datatexts.slots and Azaath.db.datatexts.slots[4] or "ilvl" end,
              set = function(v) if Azaath.db.datatexts then Azaath.db.datatexts.slots = Azaath.db.datatexts.slots or {}; Azaath.db.datatexts.slots[4] = v end end },
            { t = "select", key = "datatexts.slot5", half = true, needs = "datatexts.enabled", resetPaths = { "datatexts.slots" }, apply = A.DataTexts,
              options = function() return Azaath.GetDataTextOptions and Azaath.GetDataTextOptions() or {} end,
              get = function() return Azaath.db.datatexts and Azaath.db.datatexts.slots and Azaath.db.datatexts.slots[5] or "latency" end,
              set = function(v) if Azaath.db.datatexts then Azaath.db.datatexts.slots = Azaath.db.datatexts.slots or {}; Azaath.db.datatexts.slots[5] = v end end },
            { t = "select", key = "datatexts.slot6", half = true, needs = "datatexts.enabled", resetPaths = { "datatexts.slots" }, apply = A.DataTexts,
              options = function() return Azaath.GetDataTextOptions and Azaath.GetDataTextOptions() or {} end,
              get = function() return Azaath.db.datatexts and Azaath.db.datatexts.slots and Azaath.db.datatexts.slots[6] or "time" end,
              set = function(v) if Azaath.db.datatexts then Azaath.db.datatexts.slots = Azaath.db.datatexts.slots or {}; Azaath.db.datatexts.slots[6] = v end end },
        } },
        { key = "sec.tooltip", rows = {
            { t = "toggle", path = "tooltip.enabled", half = true, apply = A.Tooltip },
            { t = "toggle", path = "tooltip.hideInCombat", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "choice", path = "tooltip.anchorMode", apply = A.Tooltip, needs = "tooltip.enabled",
              options = { { v = "default" }, { v = "cursor" }, { v = "mover" } } },
            { t = "toggle", path = "tooltip.classColorNames", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "toggle", path = "tooltip.targetInfo", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "toggle", path = "tooltip.guildRanks", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "toggle", path = "tooltip.role", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "toggle", path = "tooltip.npcID", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "toggle", path = "tooltip.mount", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "toggle", path = "tooltip.healthText", half = true, apply = A.Tooltip, needs = "tooltip.enabled" },
            { t = "slider", path = "tooltip.scale", min = 0.6, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.Tooltip, needs = "tooltip.enabled", geo = true },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "profiles", domain = "domain.core", icon = ICON .. "INV_Misc_Book_07", sections = {
        { key = "sec.profileActive", noReset = true, rows = {
            { t = "note", key = "note.profiles" },
            { t = "select", key = "profile.active",
              get = function() return Azaath.CurrentProfile and Azaath:CurrentProfile() or "Default" end,
              set = function(v)
                  if Azaath.SetProfile and Azaath:SetProfile(v) then
                      Azaath:Print(Azaath.L("perfil ativo: '%s'.", "active profile: '%s'."), v)
                  end
              end,
              options = AllProfiles },
            { t = "input", key = "profile.new", btnKey = "btn.createProfile", clearOnRun = true,
              get = function() return "" end,
              run = function(txt)
                  if Azaath.CreateProfile and Azaath:CreateProfile(txt, true) then
                      Azaath:Print(Azaath.L("novo perfil '%s' criado e ativado.", "new profile '%s' created and activated."), txt)
                      return true
                  end
                  return false
              end },
            { t = "button", key = "btn.presetModern",   run = function() RunSkinPreset("modern") end },
            { t = "button", key = "btn.presetElegancy", run = function() RunSkinPreset("elegancy") end },
            { t = "button", key = "btn.presetBdo",      run = function() RunSkinPreset("bdo") end },
            { t = "button", key = "btn.presetBlizzard", run = function() RunSkinPreset("blizzard") end },
            { t = "button", key = "btn.profileReset", danger = true,
              run = function() U.ShowPopup("AZAATHUI_PROFILE_RESET") end },
        } },
        { key = "sec.profileCopy", noReset = true, when = HasOtherProfiles, rows = {
            { t = "note", key = "note.profileCopy" },
            { t = "select", key = "profile.modSource",
              get = function()
                  profileUI.copyFrom = PickOtherProfile(profileUI.copyFrom)
                  return profileUI.copyFrom
              end,
              set = function(v) profileUI.copyFrom = v end,
              options = OtherProfiles },
            { t = "select", key = "profile.modGroup",
              get = function() return profileUI.copyGroup or "__all__" end,
              set = function(v) profileUI.copyGroup = v end,
              options = ModuleGroupOptions },
            { t = "button", key = "btn.copyModule", primary = true,
              run = function()
                  local src = PickOtherProfile(profileUI.copyFrom)
                  local grp = profileUI.copyGroup or "__all__"
                  if not src then return end
                  if grp == "__all__" then
                      U.ShowPopup("AZAATHUI_PROFILE_COPY", { from = src }, src)
                  elseif Azaath.CopyProfileModule and Azaath:CopyProfileModule(src, grp) then
                      Azaath:Print(Azaath.L("área '%s' copiada de '%s'.", "section '%s' copied from '%s'."), U.L("o.profile.group=" .. grp), src)
                  end
              end },
            { t = "select", key = "profile.deleteSelect",
              get = function()
                  profileUI.delTarget = PickOtherProfile(profileUI.delTarget)
                  return profileUI.delTarget
              end,
              set = function(v) profileUI.delTarget = v end,
              options = OtherProfiles },
            { t = "button", key = "btn.profileDelete", danger = true,
              run = function()
                  local target = PickOtherProfile(profileUI.delTarget)
                  if not target then return end
                  U.ShowPopup("AZAATHUI_PROFILE_DELETE", {
                      target = target,
                      onDone = function() profileUI.delTarget = nil end,
                  }, target)
              end },
        } },
    } },
    ----------------------------------------------------------------------------
    -- DOMÍNIO 2: HUD & COMBATE
    ----------------------------------------------------------------------------
    { key = "nameplates", domain = "domain.hud", icon = ICON .. "Ability_Warrior_BattleShout", sections = {
        { key = "sec.heroPlates", heroBanner = true, noReset = true, rows = {
            { t = "hero", key = "hero.plates", cmd = "/azplates", icon = ICON .. "Ability_Warrior_BattleShout",
              buttons = {
                  { key = "btn.openPlatesDesigner", primary = true, needs = "nameplates.enabled", run = A.OpenPlatesDesigner },
                  { key = "btn.testPlates", needs = "nameplates.enabled", run = A.TestPlates },
              } },
        } },
        { key = "sec.nameplates", rows = {
            { t = "toggle", path = "nameplates.enabled", apply = A.SyncPlateSetting, reload = true },
            { t = "choice", path = "nameplates.style", apply = A.SyncPlateStyle, needs = "nameplates.enabled",
              options = { { v = "auto" }, { v = "azaath" }, { v = "zerker" }, { v = "minimal" }, { v = "blizzard" }, { v = "native" } } },
            { t = "toggle", path = "nameplates.castBar", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "toggle", path = "nameplates.comboPoints", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "toggle", path = "nameplates.utilityNPCs", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "toggle", path = "nameplates.showMyPet", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "toggle", path = "nameplates.showAllyPets", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "toggle", path = "nameplates.showCompanions", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "toggle", path = "nameplates.hideWorldNames", half = true, apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
            { t = "slider", path = "nameplates.width", min = 100, max = 260, step = 5, fmt = "%d px", apply = A.SyncPlateSetting, needs = "nameplates.enabled" },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "actionbars", domain = "domain.hud", icon = ICON .. "Ability_DualWield", sections = {
        { key = "sec.barLayout", rows = {
            { t = "choice", path = "actionbars.layout", onChange = A.BarChoice,
              options = { { v = "az" }, { v = "split" }, { v = "blizzard" } } },
            { t = "choice", path = "actionbars.style", reload = true, apply = A.ActionBars, when = NotBlizzBars,
              onChange = A.ReloadPrompt,
              options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" }, { v = "bdo" } } },
            { t = "choice", path = "actionbars.blizzEndCap", apply = A.ActionBars, when = IsBlizzBars,
              options = { { v = "gryphon" }, { v = "paladin" }, { v = "auto" }, { v = "none" } } },
            { t = "toggle", path = "actionbars.blizzShowXP", half = true, apply = A.ActionBars, when = IsBlizzBars },
            { t = "toggle", path = "actionbars.enabled", half = true, reload = true, onChange = SyncBlizz("actionBars") },
            { t = "toggle", path = "actionbars.showHotkeys", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "toggle", path = "actionbars.bagButton", half = true, apply = A.ActionBars, needs = "actionbars.enabled", when = NotBlizzBars },
            { t = "toggle", path = "actionbars.stance.enabled", half = true, reload = true },
            { t = "toggle", path = "actionbars.pet.enabled", half = true, reload = true },
            { t = "slider", path = "actionbars.scale", min = 0.5, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.ActionBars, needs = "actionbars.enabled", when = IsBlizzBars, geo = true },
            { t = "slider", path = "actionbars.blizzWidth", min = 480, max = 1400, step = 10, fmt = "%d px", needs = "actionbars.enabled", when = IsBlizzBars, geo = true,
              get = function()
                  local BB = Azaath.BlizzBar
                  local L = BB and BB.ComputeLayout and BB.ComputeLayout(Azaath.db.actionbars)
                  return (L and L.mainW) or 1024
              end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.blizzBtnSize", min = 24, max = 64, step = 1, fmt = "%d px", needs = "actionbars.enabled", when = IsBlizzBars, geo = true,
              get = function()
                  local s = Azaath.db.actionbars and Azaath.db.actionbars.blizzBtnSize
                  return (s and s > 0) and s or 36
              end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.blizzCols", min = 4, max = 12, step = 1, fmt = "%d", needs = "actionbars.enabled", when = IsBlizzBars, geo = true,
              get = function()
                  local c = Azaath.db.actionbars and Azaath.db.actionbars.blizzCols
                  return (c and c > 0) and c or 12
              end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.bar1.numButtons", min = 1, max = 12, step = 1, fmt = "%d", needs = "actionbars.enabled",
              get = function() return Azaath.GetBarButtonCount(1) end,
              set = function(v) Azaath.db.actionbars.bar1.numButtons = v end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.bar2.numButtons", min = 1, max = 12, step = 1, fmt = "%d", needs = "actionbars.enabled",
              get = function() return Azaath.GetBarButtonCount(2) end,
              set = function(v) Azaath.db.actionbars.bar2.numButtons = v end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.bar3.numButtons", min = 1, max = 12, step = 1, fmt = "%d", needs = "actionbars.enabled",
              get = function() return Azaath.GetBarButtonCount(3) end,
              set = function(v) Azaath.db.actionbars.bar3.numButtons = v end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.bar4.numButtons", min = 1, max = 12, step = 1, fmt = "%d", needs = "actionbars.enabled",
              get = function() return Azaath.GetBarButtonCount(4) end,
              set = function(v) Azaath.db.actionbars.bar4.numButtons = v end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.bar1.offsetX", min = -800, max = 800, step = 2, fmt = "%d px", apply = A.ActionBars, needs = "actionbars.enabled", when = IsBlizzBars, geo = true },
            { t = "slider", path = "actionbars.bar1.offsetY", min = 0, max = 800, step = 2, fmt = "%d px", apply = A.ActionBars, needs = "actionbars.enabled", when = IsBlizzBars, geo = true },
            { t = "slider", path = "actionbars.spacing", min = 1, max = 14, step = 1, fmt = "%d px", apply = A.ActionBars, needs = "actionbars.enabled", when = NotBlizzBars, geo = true },
            { t = "slider", path = "actionbars.buttonSize", min = 20, max = 64, step = 1, fmt = "%d px", needs = "actionbars.enabled", when = NotBlizzBars, geo = true,
              set = function(v)
                  Azaath.db.actionbars.buttonSize = v
                  if Azaath.db.actionbars.bar1 then Azaath.db.actionbars.bar1.buttonSize = 0 end
              end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.smallSize", min = 18, max = 56, step = 1, fmt = "%d px", needs = "actionbars.enabled", when = NotBlizzBars, geo = true,
              set = function(v)
                  Azaath.db.actionbars.smallSize = v
                  if Azaath.db.actionbars.bar2 then Azaath.db.actionbars.bar2.buttonSize = 0 end
                  if Azaath.db.actionbars.bar3 then Azaath.db.actionbars.bar3.buttonSize = 0 end
                  if Azaath.db.actionbars.bar4 then Azaath.db.actionbars.bar4.buttonSize = 0 end
              end,
              apply = A.ActionBars },
            { t = "slider", path = "actionbars.offsetX", min = -600, max = 200, step = 2, fmt = "%d px", apply = A.ActionBars, needs = "actionbars.enabled", when = NotBlizzBars, geo = true },
            { t = "slider", path = "actionbars.offsetY", min = 0, max = 300, step = 2, fmt = "%d px", apply = A.ActionBars, needs = "actionbars.enabled", when = NotBlizzBars, geo = true },
            { t = "slider", path = "actionbars.stance.buttonSize", min = 18, max = 52, step = 1, fmt = "%d px", apply = A.StancePet, needs = "actionbars.stance.enabled", geo = true },
            { t = "slider", path = "actionbars.stance.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.StancePet, needs = "actionbars.stance.enabled", geo = true },
            { t = "slider", path = "actionbars.pet.buttonSize", min = 18, max = 52, step = 1, fmt = "%d px", apply = A.StancePet, needs = "actionbars.pet.enabled", geo = true },
            { t = "slider", path = "actionbars.pet.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.StancePet, needs = "actionbars.pet.enabled", geo = true },
        } },
        { key = "sec.micromenu", rows = {
            { t = "toggle", path = "micromenu.enabled", apply = A.MicroMenu },
            { t = "choice", path = "micromenu.style", apply = A.MicroMenu, needs = "micromenu.enabled",
              options = { { v = "auto" }, { v = "bdo" }, { v = "azaath" }, { v = "numenor" }, { v = "tabletop" }, { v = "elegancy" } } },
            { t = "slider", path = "micromenu.idleAlpha", min = 0.1, max = 1.0, step = 0.05, fmt = "%.2f", apply = A.MicroMenu, needs = "micromenu.enabled" },
            { t = "slider", path = "micromenu.buttonSize", min = 14, max = 44, step = 1, fmt = "%d px", apply = A.MicroMenu, needs = "micromenu.enabled", geo = true },
            { t = "slider", path = "micromenu.spacing", min = 1, max = 12, step = 1, fmt = "%d px", apply = A.MicroMenu, needs = "micromenu.enabled", geo = true },
            { t = "slider", path = "micromenu.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.MicroMenu, needs = "micromenu.enabled", geo = true },
            { t = "slider", path = "micromenu.offsetX", min = -800, max = 800, step = 2, fmt = "%d px", apply = A.MicroMenu, needs = "micromenu.enabled", geo = true },
            { t = "slider", path = "micromenu.offsetY", min = -400, max = 400, step = 2, fmt = "%d px", apply = A.MicroMenu, needs = "micromenu.enabled", geo = true },
        } },
        { key = "sec.barBehavior", rows = {
            { t = "toggle", path = "actionbars.colors.desaturateCooldown", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "toggle", path = "actionbars.fade.mouseover", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "toggle", path = "actionbars.text.showMacroText", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "slider", path = "actionbars.fade.oocAlpha", min = 0.0, max = 1.0, step = 0.05, fmt = "%.2f", apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "color", path = "actionbars.colors.noRange", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "color", path = "actionbars.colors.noPower", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "color", path = "actionbars.colors.notUsable", half = true, apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "choice", path = "actionbars.text.hotkeyPos", apply = A.ActionBars, needs = "actionbars.enabled",
              options = { { v = "TOPRIGHT" }, { v = "TOPLEFT" }, { v = "BOTTOMRIGHT" } } },
            { t = "slider", path = "actionbars.text.hotkeyFontSize", min = 8, max = 16, step = 1, fmt = "%d pt", apply = A.ActionBars, needs = "actionbars.enabled" },
            { t = "slider", path = "actionbars.text.countFontSize", min = 8, max = 18, step = 1, fmt = "%d pt", apply = A.ActionBars, needs = "actionbars.enabled" },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "unitframes", domain = "domain.hud", icon = ICON .. "INV_Misc_Head_Human_01", sections = {
        { key = "sec.targetFrame", rows = {
            { t = "toggle", path = "unitframes.target.enabled", half = true, reload = true, onChange = SyncBlizz("targetFrame") },
            { t = "toggle", path = "auras.target.enabled", half = true, reload = true },
            { t = "toggle", path = "auras.target.onlyMine", half = true, apply = A.Auras, needs = "auras.target.enabled" },
            { t = "slider", path = "unitframes.target.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.UnitFrames, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.target.width", min = 160, max = 600, step = 5, fmt = "%d px", apply = A.UnitFrames, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.target.healthHeight", min = 6, max = 36, step = 1, fmt = "%d px", apply = A.UnitFrames, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.target.nameFont", min = 10, max = 26, step = 1, fmt = "%d pt", apply = A.UnitFrames, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.target.offsetX", min = -700, max = 700, step = 2, fmt = "%d px", apply = A.UnitFrames, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "unitframes.target.offsetY", neg = true, min = 10, max = 500, step = 2, fmt = "%d px", apply = A.UnitFrames, needs = "unitframes.target.enabled", geo = true },
            { t = "slider", path = "auras.target.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Auras, needs = "auras.target.enabled", geo = true },
            { t = "slider", path = "auras.target.size", min = 16, max = 48, step = 1, fmt = "%d px", apply = A.Auras, needs = "auras.target.enabled", geo = true },
            { t = "slider", path = "auras.target.spacing", min = 1, max = 14, step = 1, fmt = "%d px", apply = A.Auras, needs = "auras.target.enabled", geo = true },
        } },
        { key = "sec.playerAuras", rows = {
            { t = "toggle", path = "auras.playerBuffs.enabled", half = true, reload = true, onChange = SyncBlizzBuffs },
            { t = "toggle", path = "auras.playerBuffs.weaponEnchants", half = true, apply = A.Auras, needs = "auras.playerBuffs.enabled" },
            { t = "toggle", path = "auras.playerDebuffs.enabled", half = true, reload = true, onChange = SyncBlizzBuffs },
            { t = "slider", path = "auras.playerBuffs.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Auras, needs = "auras.playerBuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerBuffs.size", min = 18, max = 54, step = 1, fmt = "%d px", apply = A.Auras, needs = "auras.playerBuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerBuffs.spacing", min = 1, max = 14, step = 1, fmt = "%d px", apply = A.Auras, needs = "auras.playerBuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerBuffs.perRow", min = 1, max = 20, step = 1, fmt = "%d", apply = A.Auras, needs = "auras.playerBuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerBuffs.perCol", min = 1, max = 20, step = 1, fmt = "%d", apply = A.Auras, needs = "auras.playerBuffs.enabled", geo = true },
            { t = "choice", path = "auras.playerBuffs.growDir", options = { { v = "ltr" }, { v = "rtl" } }, apply = A.Auras, needs = "auras.playerBuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerDebuffs.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Auras, needs = "auras.playerDebuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerDebuffs.size", min = 18, max = 56, step = 1, fmt = "%d px", apply = A.Auras, needs = "auras.playerDebuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerDebuffs.spacing", min = 1, max = 14, step = 1, fmt = "%d px", apply = A.Auras, needs = "auras.playerDebuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerDebuffs.perRow", min = 1, max = 16, step = 1, fmt = "%d", apply = A.Auras, needs = "auras.playerDebuffs.enabled", geo = true },
            { t = "slider", path = "auras.playerDebuffs.perCol", min = 1, max = 20, step = 1, fmt = "%d", apply = A.Auras, needs = "auras.playerDebuffs.enabled", geo = true },
            { t = "choice", path = "auras.playerDebuffs.growDir", options = { { v = "ltr" }, { v = "rtl" } }, apply = A.Auras, needs = "auras.playerDebuffs.enabled", geo = true },
            { t = "input", path = "auras.filters.allow", maxLetters = 256, apply = A.Auras },
            { t = "input", path = "auras.filters.block", maxLetters = 256, apply = A.Auras },
            { t = "toggle", path = "aurawatch.enabled", half = true, apply = A.AuraWatch },
            { t = "toggle", path = "aurawatch.showMissing", half = true, apply = A.AuraWatch, needs = "aurawatch.enabled" },
            { t = "slider", path = "aurawatch.size", min = 18, max = 64, step = 1, fmt = "%d px", apply = A.AuraWatch, needs = "aurawatch.enabled", geo = true },
            { t = "slider", path = "aurawatch.spacing", min = 1, max = 16, step = 1, fmt = "%d px", apply = A.AuraWatch, needs = "aurawatch.enabled", geo = true },
            { t = "slider", path = "aurawatch.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.AuraWatch, needs = "aurawatch.enabled", geo = true },
        } },
        { key = "sec.petAmmo", rows = {
            { t = "toggle", path = "unitframes.pet.enabled", half = true, reload = true, onChange = SyncBlizz("petFrame") },
            { t = "toggle", path = "ammo.enabled", half = true, apply = A.AmmoFrame },
            { t = "toggle", path = "ammo.alwaysShow", half = true, apply = A.AmmoFrame, needs = "ammo.enabled" },
            { t = "slider", path = "ammo.lowThreshold", min = 0, max = 200, step = 5, fmt = "%d", apply = A.AmmoFrame, needs = "ammo.enabled" },
            { t = "slider", path = "unitframes.pet.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.PetFrame, needs = "unitframes.pet.enabled", geo = true },
            { t = "slider", path = "unitframes.pet.width", min = 120, max = 400, step = 5, fmt = "%d px", apply = A.PetFrame, needs = "unitframes.pet.enabled", when = NotBDO, geo = true },
            { t = "slider", path = "unitframes.pet.healthHeight", min = 6, max = 30, step = 1, fmt = "%d px", apply = A.PetFrame, needs = "unitframes.pet.enabled", when = NotBDO, geo = true },
            { t = "slider", path = "unitframes.pet.powerHeight", min = 0, max = 16, step = 1, fmt = "%d px", apply = A.PetFrame, needs = "unitframes.pet.enabled", when = NotBDO, geo = true },
            { t = "slider", path = "unitframes.pet.offsetX", min = -700, max = 700, step = 2, fmt = "%d px", apply = A.PetFrame, needs = "unitframes.pet.enabled", geo = true },
            { t = "slider", path = "unitframes.pet.offsetY", min = -500, max = 500, step = 2, fmt = "%d px", apply = A.PetFrame, needs = "unitframes.pet.enabled", geo = true },
            { t = "slider", path = "ammo.size", min = 28, max = 72, step = 1, fmt = "%d px", apply = A.AmmoFrame, needs = "ammo.enabled", geo = true },
            { t = "slider", path = "ammo.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.AmmoFrame, needs = "ammo.enabled", geo = true },
            { t = "slider", path = "ammo.offsetX", min = -700, max = 700, step = 2, fmt = "%d px", apply = A.AmmoFrame, needs = "ammo.enabled", geo = true },
            { t = "slider", path = "ammo.offsetY", min = -400, max = 600, step = 2, fmt = "%d px", apply = A.AmmoFrame, needs = "ammo.enabled", geo = true },
        } },
        { key = "sec.party", rows = {
            { t = "note", key = "note.party" },
            { t = "toggle", path = "party.enabled", half = true, reload = true, onChange = SyncBlizz("partyFrames") },
            { t = "choice", path = "party.style", reload = true, needs = "party.enabled",
              onChange = A.ReloadPrompt,
              options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" } } },
            { t = "toggle", path = "party.classColor", half = true, apply = A.Party, needs = "party.enabled" },
            { t = "toggle", path = "party.showInRaid", half = true, apply = A.Party, needs = "party.enabled" },
            { t = "slider", path = "party.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Party, needs = "party.enabled", geo = true },
            { t = "slider", path = "party.width", min = 100, max = 340, step = 5, fmt = "%d px", apply = A.Party, needs = "party.enabled", geo = true },
            { t = "slider", path = "party.barHeight", min = 3, max = 20, step = 1, fmt = "%d px", apply = A.Party, needs = "party.enabled", geo = true },
            { t = "slider", path = "party.spacing", min = 24, max = 80, step = 1, fmt = "%d px", apply = A.Party, needs = "party.enabled", geo = true },
            { t = "slider", path = "party.offsetX", min = 0, max = 600, step = 2, fmt = "%d px", apply = A.Party, needs = "party.enabled", geo = true },
            { t = "slider", path = "party.offsetY", neg = true, min = 0, max = 600, step = 2, fmt = "%d px", apply = A.Party, needs = "party.enabled", geo = true },
        } },
        { key = "sec.unitTags", rows = {
            { t = "note", key = "note.tags" },
            { t = "input", path = "unitframes.player.healthTag", placeholder = "[health:current:short] ([health:percent])", apply = A.UnitFrames },
            { t = "input", path = "unitframes.target.nameTag",   placeholder = "[classcolor][name:medium] [difficultycolor][smartlevel]", apply = A.UnitFrames },
            { t = "input", path = "unitframes.target.healthTag", placeholder = "[health:current-percent]", apply = A.UnitFrames },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "combat", domain = "domain.hud", icon = ICON .. "Spell_Fire_FlameBolt", sections = {
        { key = "sec.castBars", rows = {
            { t = "choice", path = "castbar.player.style", reload = true, needs = "castbar.player.enabled",
              onChange = A.ReloadPrompt,
              options = { { v = "ring" }, { v = "bar" } } },
            { t = "toggle", path = "castbar.player.enabled", half = true, reload = true },
            { t = "toggle", path = "castbar.player.effects", half = true, apply = A.CastBar, needs = "castbar.player.enabled" },
            { t = "toggle", path = "castbar.player.showLatency", half = true, apply = A.CastBar, needs = "castbar.player.enabled", when = CastStyle("bar") },
            { t = "toggle", path = "castbar.world.enabled", half = true, apply = A.CastBar },
            { t = "toggle", path = "castbar.target.enabled", half = true, reload = true },
            { t = "button", key = "btn.testCast", run = A.TestCast },
            { t = "slider", path = "castbar.player.ringSize", min = 32, max = 200, step = 2, fmt = "%d px", apply = A.CastBar,
              needs = "castbar.player.enabled", when = CastStyle("ring"), geo = true },
            { t = "slider", path = "castbar.player.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.CastBar, needs = "castbar.player.enabled", geo = true },
            { t = "slider", path = "castbar.player.width", min = 120, max = 600, step = 5, fmt = "%d px", apply = A.CastBar,
              needs = "castbar.player.enabled", when = CastStyle("bar"), geo = true },
            { t = "slider", path = "castbar.player.height", min = 6, max = 36, step = 1, fmt = "%d px", apply = A.CastBar,
              needs = "castbar.player.enabled", when = CastStyle("bar"), geo = true },
            { t = "slider", path = "castbar.player.offsetX", min = -600, max = 600, step = 2, fmt = "%d px", apply = A.CastBar, needs = "castbar.player.enabled", geo = true },
            { t = "slider", path = "castbar.player.offsetY", min = -200, max = 400, step = 2, fmt = "%d px", apply = A.CastBar, needs = "castbar.player.enabled", geo = true },
            { t = "slider", path = "castbar.world.size", min = 28, max = 120, step = 2, fmt = "%d px", apply = A.CastBar, needs = "castbar.world.enabled", geo = true },
            { t = "slider", path = "castbar.world.plateOffsetY", min = -120, max = 40, step = 2, fmt = "%d px", apply = A.CastBar, needs = "castbar.world.enabled", geo = true },
            { t = "slider", path = "castbar.target.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.CastBar, needs = "castbar.target.enabled", geo = true },
            { t = "slider", path = "castbar.target.width", min = 120, max = 600, step = 5, fmt = "%d px", apply = A.CastBar, needs = "castbar.target.enabled", geo = true },
            { t = "slider", path = "castbar.target.height", min = 6, max = 32, step = 1, fmt = "%d px", apply = A.CastBar, needs = "castbar.target.enabled", geo = true },
            { t = "slider", path = "castbar.target.offsetX", min = -600, max = 600, step = 2, fmt = "%d px", apply = A.CastBar, needs = "castbar.target.enabled", geo = true },
            { t = "slider", path = "castbar.target.offsetY", min = -400, max = 200, step = 2, fmt = "%d px", apply = A.CastBar, needs = "castbar.target.enabled", geo = true },
            { t = "toggle", path = "castbar.player.ticks", half = true, apply = A.CastBar, needs = "castbar.player.enabled", when = CastStyle("bar") },
            { t = "toggle", path = "castbar.player.showIcon", half = true, apply = A.CastBar, needs = "castbar.player.enabled" },
            { t = "toggle", path = "castbar.player.hideName", half = true, apply = A.CastBar, needs = "castbar.player.enabled" },
            { t = "choice", path = "castbar.player.format", apply = A.CastBar, needs = "castbar.player.enabled",
              options = { { v = "REMAINING" }, { v = "CURRENT" }, { v = "CURRENT_MAX" }, { v = "PERCENT" } } },
            { t = "slider", path = "castbar.player.holdTime", min = 0.0, max = 2.0, step = 0.1, fmt = "%.1f s", apply = A.CastBar, needs = "castbar.player.enabled" },
            { t = "toggle", path = "castbar.target.ticks", half = true, apply = A.CastBar, needs = "castbar.target.enabled" },
            { t = "toggle", path = "castbar.target.showIcon", half = true, apply = A.CastBar, needs = "castbar.target.enabled" },
            { t = "toggle", path = "castbar.target.hideName", half = true, apply = A.CastBar, needs = "castbar.target.enabled" },
            { t = "choice", path = "castbar.target.format", apply = A.CastBar, needs = "castbar.target.enabled",
              options = { { v = "REMAINING" }, { v = "CURRENT" }, { v = "CURRENT_MAX" }, { v = "PERCENT" } } },
            { t = "slider", path = "castbar.target.holdTime", min = 0.0, max = 2.0, step = 0.1, fmt = "%.1f s", apply = A.CastBar, needs = "castbar.target.enabled" },
        } },
        { key = "sec.combatText", rows = {
            { t = "toggle", path = "combattext.enabled", half = true },
            { t = "toggle", path = "combattext.hideBlizzard", half = true, reload = true },
            { t = "toggle", path = "combattext.showIcons", half = true, needs = "combattext.enabled" },
            { t = "toggle", path = "combattext.onlyMine", half = true, needs = "combattext.enabled" },
            { t = "toggle", path = "combattext.showPet", half = true, needs = "combattext.enabled" },
            { t = "toggle", path = "combattext.showPeriodic", half = true, needs = "combattext.enabled" },
            { t = "toggle", path = "combattext.showMiss", half = true, needs = "combattext.enabled" },
            { t = "button", key = "btn.testDamage", run = A.TestDamage, needs = "combattext.enabled" },
            { t = "slider", path = "combattext.normalSize", min = 24, max = 46, step = 1, fmt = "%d pt", needs = "combattext.enabled", geo = true },
            { t = "slider", path = "combattext.critSize", min = 24, max = 58, step = 1, fmt = "%d pt", needs = "combattext.enabled", geo = true },
            { t = "slider", path = "combattext.offsetX", min = 20, max = 160, step = 5, fmt = "%d px", needs = "combattext.enabled", geo = true },
            { t = "slider", path = "combattext.duration", min = 0.6, max = 2.5, step = 0.05, fmt = "%.2f s", needs = "combattext.enabled", geo = true },
            { t = "slider", path = "combattext.floatDistance", min = 20, max = 100, step = 5, fmt = "%d px", needs = "combattext.enabled", geo = true },
            { t = "slider", path = "combattext.scale", min = 0.6, max = 2.0, step = 0.05, fmt = "%.2fx", needs = "combattext.enabled", geo = true },
        } },
        { key = "sec.rotation", rows = {
            { t = "toggle", path = "actionbars.rotation.enabled", half = true, apply = A.Rotation },
            { t = "toggle", path = "actionbars.rotation.shout", half = true, needs = "actionbars.rotation.enabled" },
            { t = "toggle", path = "actionbars.rotation.sound", half = true, needs = "actionbars.rotation.enabled" },
            { t = "toggle", path = "actionbars.rotation.castSfx", half = true, needs = "actionbars.rotation.enabled" },
            { t = "slider", path = "actionbars.rotation.volume", min = 1, max = 3, step = 1, fmt = "%dx", needs = "actionbars.rotation.enabled" },
        } },
    } },
    ----------------------------------------------------------------------------
    -- DOMÍNIO 3: CÂMERA ACTION
    ----------------------------------------------------------------------------
    { key = "actioncam", domain = "domain.camera", icon = ICON .. "Ability_EyeOfTheOwl", sections = {
        { key = "sec.acCamera", rows = {
            { t = "note", key = "note.actioncam" },
            { t = "toggle", path = "actioncam.enabled", apply = A.ActionCam },
            { t = "slider", path = "actioncam.mouseLookSpeed", min = 20, max = 200, step = 5, fmt = "%d%%", apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "slider", path = "actioncam.shoulderOffset", min = -3.0, max = 3.0, step = 0.1, fmt = "%.1f", apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "slider", path = "actioncam.minCameraZoom", min = 0, max = 15, step = 1, fmt = "%d m", apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "slider", path = "actioncam.dynamicPitchStrength", min = 0.0, max = 1.0, step = 0.05, fmt = "%.2f", apply = A.ActionCam, needs = "actioncam.dynamicPitch" },
            { t = "choice", path = "actioncam.vignetteConditions", apply = A.ActionCam, needs = "actioncam.enabled",
              options = { { v = "mouselook" }, { v = "combat" }, { v = "mouselook,combat" }, { v = "" } } },
            { t = "choice", path = "actioncam.tooltipModifier", apply = A.ActionCam, needs = "actioncam.hideTooltip",
              options = { { v = "ALT" }, { v = "CTRL" }, { v = "SHIFT" } } },
            { t = "toggle", path = "actioncam.shoulderFollowsMouseLook", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.shoulderZoomScale", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.situations", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.situationZoomMemory", half = true, apply = A.ActionCam, needs = "actioncam.situations" },
            { t = "toggle", path = "actioncam.dynamicPitch", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.autofocusLockedTarget", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.respectMotionSickness", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.frameWatching", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.ctrlToggle", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.closeWindowsOnMouseLook", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.pulseCursor", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.hideTooltip", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
            { t = "toggle", path = "actioncam.sheathWeaponsWithMouselook", half = true, apply = A.ActionCam, needs = "actioncam.enabled" },
        } },
        { key = "sec.acCrosshair", needs = "actioncam.enabled", rows = {
            { t = "choice", path = "actioncam.crosshairStyle", apply = A.ActionCam, needs = "actioncam.crosshair",
              options = { { v = "diamond" }, { v = "ring" }, { v = "dot" }, { v = "cross" }, { v = "star" } } },
            { t = "toggle", path = "actioncam.crosshair", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.crosshairSteadyAim", half = true, apply = A.ActionCam, needs = "actioncam.crosshair" },
            { t = "toggle", path = "actioncam.interactionHUD", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.interactionHUDPlayers", half = true, apply = A.ActionCam, needs = "actioncam.interactionHUD" },
            { t = "toggle", path = "actioncam.crosshairTargetPreview", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.showTargetLockMarker", half = true, apply = A.ActionCam },
            { t = "slider", path = "actioncam.crosshairScale", min = 0.5, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.ActionCam, needs = "actioncam.crosshair", geo = true },
            { t = "slider", path = "actioncam.crosshairY", min = -200, max = 300, step = 5, fmt = "%d px", apply = A.ActionCam, needs = "actioncam.crosshair", geo = true },
            { t = "slider", path = "actioncam.interactionHUDScale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.ActionCam, needs = "actioncam.interactionHUD", geo = true },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "actioncombat", domain = "domain.camera", icon = ICON .. "Ability_Warrior_Rampage", sections = {
        { key = "sec.acTargeting", needs = "actioncam.enabled", rows = {
            { t = "toggle", path = "actioncam.reticleTargeting", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.reticleOutline", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.autoTargetLockOnAttack", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.allyCycle.showHud", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.allyCycle.skipPlayer", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.supportModeTintVignette", half = true, apply = A.ActionCam },
            { t = "choice", path = "actioncam.selectionCircleMode", apply = A.ActionCam,
              options = { { v = "target" }, { v = "soft" }, { v = "hidden" } } },
            { t = "choice", path = "actioncam.targetLockBehavior", apply = A.ActionCam,
              options = { { v = "toggle" }, { v = "switch" } } },
            { t = "slider", path = "actioncam.softTargetEnemyRange", min = 10, max = 60, step = 5, fmt = "%d m", apply = A.ActionCam, needs = "actioncam.reticleTargeting" },
            { t = "slider", path = "actioncam.softTargetInteractRange", min = 5, max = 40, step = 1, fmt = "%d m", apply = A.ActionCam, needs = "actioncam.reticleTargeting" },
        } },
        { key = "sec.acClickRadial", needs = "actioncam.enabled", rows = {
            { t = "choice", path = "actioncam.bindings.button1.value", apply = A.ActionCam,
              options = { { v = "ACTIONBUTTON1" }, { v = "STARTATTACK" }, { v = "TARGETMOUSEOVER" } } },
            { t = "choice", path = "actioncam.bindings.button2.value", apply = A.ActionCam,
              options = { { v = "STARTATTACK" }, { v = "ACTIONBUTTON2" }, { v = "INTERACTMOUSEOVER" }, { v = "CLEARTARGET" } } },
            { t = "choice", path = "actioncam.bindings.shiftbutton1.value", apply = A.ActionCam,
              options = { { v = "ACTIONBUTTON3" }, { v = "ACTIONBUTTON7" }, { v = "" } } },
            { t = "choice", path = "actioncam.bindings.shiftbutton2.value", apply = A.ActionCam,
              options = { { v = "ACTIONBUTTON4" }, { v = "ACTIONBUTTON8" }, { v = "" } } },
            { t = "toggle", path = "actioncam.radialEnabled", half = true, apply = A.ActionCam },
            { t = "toggle", path = "actioncam.radialBackdrop", half = true, apply = A.ActionCam, needs = "actioncam.radialEnabled" },
            { t = "toggle", path = "actioncam.soundRadialMenu", half = true, apply = A.ActionCam, needs = "actioncam.radialEnabled" },
            { t = "button", key = "btn.radialConsumables", needs = "actioncam.radialEnabled",
              run = function()
                  if Azaath.ActionCam and Azaath.ActionCam.OpenRadialConsumablesEditor then
                      Azaath.ActionCam.OpenRadialConsumablesEditor()
                  end
              end },
            { t = "button", key = "btn.radialSpells", needs = "actioncam.radialEnabled",
              run = function()
                  if Azaath.ActionCam and Azaath.ActionCam.OpenRadialConsumablesEditor then
                      Azaath.ActionCam.OpenRadialConsumablesEditor("spells")
                  end
              end },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "ackeys", domain = "domain.camera", icon = ICON .. "Ability_Rogue_Sprint", sections = {
        { key = "sec.acKeys", needs = "actioncam.enabled", rows = {
            { t = "keybind", binding = "AZAATH_MOUSELOOK",                                key = "bind.mouselook",      apply = A.ActionCam },
            { t = "keybind", binding = "INTERACTTARGET",        defaultKey = "F",       key = "bind.interact",       apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_RADIALMENU",     defaultKey = "G",       key = "bind.radial",         apply = A.ActionCam },
            { t = "keybind", path = "actioncam.targetMenuKey",                          key = "actioncam.targetMenuKey", apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_TOGGLEFOCUS",    defaultKey = "BUTTON3", key = "bind.toggleFocus",    apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_CYCLEFOCUS_NEXT",                        key = "bind.cycleFocusNext", apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_CYCLEFOCUS_PREV",                        key = "bind.cycleFocusPrev", apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_SUPPORTMODE",                            key = "bind.supportMode",    apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_ALLYCYCLE_NEXT",                         key = "bind.allyNext",       apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_ALLYCYCLE_PREV",                         key = "bind.allyPrev",       apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_FLIPCAMERA",                             key = "bind.flipCamera",     apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_SWAPSHOULDER",                           key = "bind.swapShoulder",   apply = A.ActionCam },
            { t = "keybind", binding = "AZAATH_RESETMOUSELOOK",                         key = "bind.resetMouselook", apply = A.ActionCam },
            { t = "button", key = "btn.acReset", danger = true,
              run = function()
                  if Azaath.ActionCam and Azaath.ActionCam.ResetAllToDefaults then
                      Azaath.ActionCam.ResetAllToDefaults()
                      if U.RefreshVisible then U.RefreshVisible() end
                  end
              end },
        } },
    } },
    ----------------------------------------------------------------------------
    -- DOMÍNIO 4: MUNDO & MISSÕES
    ----------------------------------------------------------------------------
    { key = "map", domain = "domain.world", icon = ICON .. "INV_Misc_Map_01", sections = {
        { key = "sec.heroLore", heroBanner = true, noReset = true, rows = {
            { t = "hero", key = "hero.lore", cmd = "/lore", icon = ICON .. "INV_Misc_Book_08",
              buttons = {
                  { key = "btn.openLore", primary = true, run = A.OpenLore },
              } },
        } },
        { key = "sec.worldmap", rows = {
            { t = "toggle", path = "worldmap.enabled", half = true, reload = true },
            { t = "choice", path = "worldmap.style", reload = true, needs = "worldmap.enabled",
              onChange = A.ReloadPrompt,
              options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" }, { v = "blizzard" } } },
            { t = "toggle", path = "worldmap.taxiMap", half = true, needs = "worldmap.enabled" },
            { t = "toggle", path = "worldmap.terrain", half = true, needs = "worldmap.enabled" },
            { t = "toggle", path = "worldmap.showNames", half = true, needs = "worldmap.enabled" },
            { t = "toggle", path = "worldmap.showUnexplored", half = true, needs = "worldmap.enabled" },
            { t = "note", key = "note.worldmap" },
        } },
        { key = "sec.compassMinimap", rows = {
            { t = "toggle", path = "compass.enabled", half = true, apply = A.CompassEnabled },
            { t = "toggle", path = "compass.showZone", half = true, apply = A.Compass, needs = "compass.enabled" },
            { t = "toggle", path = "compass.showDegrees", half = true, apply = A.Compass, needs = "compass.enabled" },
            { t = "toggle", path = "minimap.enabled", half = true, reload = true, onChange = SyncBlizz("minimap") },
            { t = "toggle", key = "minimap.square", half = true, resetPaths = { "minimap.shape" }, needs = "minimap.enabled",
              get = function() return Azaath.db.minimap.shape == "square" end,
              set = function(v) Azaath.db.minimap.shape = v and "square" or "round" end,
              apply = A.Minimap },
            { t = "toggle", path = "minimap.showCoords", half = true, apply = A.Minimap, needs = "minimap.enabled" },
            { t = "toggle", path = "minimap.showClock", half = true, apply = A.Minimap, needs = "minimap.enabled" },
            { t = "slider", path = "compass.fov", min = 90, max = 360, step = 15, fmt = "%d°", apply = A.Compass, needs = "compass.enabled", geo = true },
            { t = "slider", path = "compass.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Compass, needs = "compass.enabled", geo = true },
            { t = "slider", path = "compass.width", min = 200, max = 1200, step = 10, fmt = "%d px", apply = A.Compass, needs = "compass.enabled", geo = true },
            { t = "slider", path = "compass.height", min = 18, max = 60, step = 1, fmt = "%d px", apply = A.Compass, needs = "compass.enabled", geo = true },
            { t = "slider", path = "compass.offsetX", min = -600, max = 600, step = 2, fmt = "%d px", apply = A.Compass, needs = "compass.enabled", geo = true },
            { t = "slider", path = "compass.offsetY", neg = true, min = 0, max = 300, step = 2, fmt = "%d px", apply = A.Compass, needs = "compass.enabled", geo = true },
            { t = "slider", path = "minimap.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.Minimap, needs = "minimap.enabled", geo = true },
            { t = "slider", path = "minimap.size", min = 100, max = 320, step = 2, fmt = "%d px", apply = A.Minimap, needs = "minimap.enabled", geo = true },
            { t = "slider", path = "minimap.offsetX", min = -600, max = 50, step = 2, fmt = "%d px", apply = A.Minimap, needs = "minimap.enabled", geo = true },
            { t = "slider", path = "minimap.offsetY", min = -600, max = 50, step = 2, fmt = "%d px", apply = A.Minimap, needs = "minimap.enabled", geo = true },
        } },
        { key = "sec.questTrackerNav", rows = {
            { t = "note", key = "note.questTracker" },
            { t = "toggle", path = "questnav.worldMarker", half = true, needs = "questnav.enabled" },
            { t = "toggle", path = "questnav.compassPin", half = true, needs = "questnav.enabled" },
            { t = "toggle", path = "questnav.magicPath", half = true, needs = "questnav.enabled",
              set = function(v) Azaath.db.questnav.magicPath = v and true or false end, apply = A.MagicPath },
            { t = "toggle", path = "questroute.autoAdvance", half = true },
            { t = "toggle", path = "questroute.autoQuest", half = true },
            { t = "toggle", path = "questtracker.enabled", half = true, reload = true, onChange = SyncBlizz("questTracker") },
            { t = "choice", path = "questtracker.style", reload = true, apply = A.QuestTracker, needs = "questtracker.enabled",
              onChange = A.ReloadPrompt,
              options = { { v = "auto" }, { v = "azaath" }, { v = "elegancy" }, { v = "blizzard" } } },
            { t = "toggle", path = "questtracker.showAchievements", half = true, apply = A.QuestTracker, needs = "questtracker.enabled" },
            { t = "toggle", path = "questtracker.customPos", half = true, apply = A.QuestTracker, needs = "questtracker.enabled" },
            { t = "toggle", path = "questtracker.transparentBg", half = true, apply = A.QuestTracker, needs = "questtracker.enabled" },
            { t = "slider", path = "questtracker.scale", min = 0.5, max = 2.5, step = 0.05, fmt = "%.2fx", apply = A.QuestTracker, needs = "questtracker.enabled", geo = true },
            { t = "slider", path = "questtracker.width", min = 180, max = 450, step = 5, fmt = "%d px", apply = A.QuestTracker, needs = "questtracker.enabled", geo = true },
            { t = "slider", path = "questtracker.maxHeight", min = 120, max = 700, step = 10, fmt = "%d px", apply = A.QuestTracker, needs = "questtracker.enabled", geo = true },
            { t = "slider", path = "questtracker.offsetX", min = -600, max = 100, step = 2, fmt = "%d px", apply = A.QuestTracker, needs = "questtracker.customPos", geo = true },
            { t = "slider", path = "questtracker.offsetY", neg = true, min = 0, max = 600, step = 5, fmt = "%d px", apply = A.QuestTracker, needs = "questtracker.customPos", geo = true },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "olho", domain = "domain.world", icon = ICON .. "Spell_Holy_MindVision", sections = {
        { key = "sec.heroOlho", heroBanner = true, noReset = true, rows = {
            { t = "hero", key = "hero.olho", cmd = "/olho", icon = ICON .. "Spell_Holy_MindVision",
              buttons = {
                  { key = "btn.olhoStudio", primary = true,
                    run = function()
                        local m = Azaath:GetModule("OlhoAzaath")
                        if m and m.OpenMenu then m:OpenMenu() end
                    end },
              } },
        } },
        { key = "sec.olho", rows = {
            { t = "toggle", path = "olho.enabled", apply = A.Olho },
            { t = "slider", path = "olho.range", min = 5, max = 15, step = 1, fmt = "%d m", apply = A.Olho, needs = "olho.enabled" },
            { t = "choice", path = "olho.arc", apply = A.Olho, needs = "olho.enabled",
              options = { { v = 0 }, { v = 1 }, { v = 2 } } },
            { t = "toggle", path = "olho.glowOnly", half = true, apply = A.Olho, needs = "olho.enabled" },
            { t = "toggle", path = "olho.exclusive", half = true, apply = A.Olho, needs = "olho.enabled" },
            { t = "toggle", path = "olho.silhouette", half = true, apply = A.Olho, needs = "olho.enabled" },
            { t = "toggle", path = "olho.hideInCombat", half = true, apply = A.Olho, needs = "olho.enabled" },
            { t = "toggle", path = "olho.hideInInstance", half = true, apply = A.Olho, needs = "olho.enabled" },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "npc", domain = "domain.world", icon = ICON .. "INV_Misc_Note_01", sections = {
        { key = "sec.dialog", rows = {
            { t = "toggle", path = "dialog.enabled", half = true, reload = true },
            { t = "toggle", path = "dialog.numberKeys", half = true, needs = "dialog.enabled" },
            { t = "toggle", path = "dialog.interactKey", half = true, apply = A.Dialog, needs = "dialog.enabled" },
            { t = "toggle", path = "merchant.enabled", half = true, reload = true },
            { t = "toggle", path = "merchant.autoRepair", half = true },
            { t = "toggle", path = "merchant.guildRepair", half = true, needs = "merchant.autoRepair" },
            { t = "slider", path = "dialog.scale", min = 0.6, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.Dialog, needs = "dialog.enabled", geo = true },
            { t = "slider", path = "dialog.width", min = 400, max = 800, step = 10, fmt = "%d px", apply = A.Dialog, needs = "dialog.enabled", geo = true },
            { t = "slider", path = "dialog.offsetX", min = -600, max = 100, step = 5, fmt = "%d px", apply = A.Dialog, needs = "dialog.enabled", geo = true },
            { t = "slider", path = "dialog.offsetY", min = -300, max = 300, step = 5, fmt = "%d px", apply = A.Dialog, needs = "dialog.enabled", geo = true },
        } },
        { key = "sec.npcCamera", rows = {
            { t = "toggle", path = "npcCamera.enabled", half = true, apply = A.NpcCamera },
            { t = "toggle", path = "npcCamera.questAndGossip", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.otherNPCs", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.dynamicPitch", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.fovZoom", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.subtlePan", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.vignette", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.disableInCombat", half = true, needs = "npcCamera.enabled" },
            { t = "toggle", path = "npcCamera.disableInInstances", half = true, needs = "npcCamera.enabled" },
            { t = "slider", path = "npcCamera.zoomDistance", min = 2.5, max = 12.0, step = 0.5, fmt = "%.1f m", needs = "npcCamera.enabled" },
            { t = "slider", path = "npcCamera.shoulderOffset", min = -3.0, max = 3.0, step = 0.05, fmt = "%.2f", needs = "npcCamera.enabled" },
            { t = "slider", path = "npcCamera.focusStrength", min = 0.0, max = 1.0, step = 0.05, fmt = "%.2f", needs = "npcCamera.enabled" },
            { t = "slider", path = "npcCamera.fovTarget", min = 65, max = 90, step = 1, fmt = "%d°", needs = "npcCamera.fovZoom" },
        } },
    } },
    ----------------------------------------------------------------------------
    -- DOMÍNIO 5: SAQUE, BOLSAS & SOCIAL
    ----------------------------------------------------------------------------
    { key = "inventory", domain = "domain.social", icon = ICON .. "INV_Misc_Bag_08", sections = {
        { key = "sec.inventory", rows = {
            { t = "choice", path = "inventory.style", reload = true, needs = "inventory.enabled",
              onChange = function() if U.ShowPopup then U.ShowPopup("AZAATHUI_BAG_RELOAD") end end,
              options = { { v = "auto" }, { v = "classic" }, { v = "azaath" }, { v = "elegancy" }, { v = "blizzard" } } },
            { t = "choice", path = "inventory.viewMode", needs = "inventory.enabled",
              apply = function()
                  local inv = Azaath:GetModule("Inventory")
                  if inv and inv.Refresh then inv:Refresh() end
              end,
              options = { { v = "az" }, { v = "bags" }, { v = "unified" } } },
            { t = "choice", path = "inventory.openMode", resetPaths = { "inventory.openMode", "inventory.unified" },
              apply = function(v)
                  Azaath.db.inventory.openMode = v
                  Azaath.db.inventory.unified = (v == "camera")
                  A.InventoryUnified(v == "camera")
              end,
              options = { { v = "camera" }, { v = "panel" }, { v = "bags" } } },
            { t = "toggle", path = "inventory.enabled", half = true, reload = true },
            { t = "toggle", path = "inventory.showItemLevel", half = true, reload = true, needs = "inventory.enabled" },
            { t = "toggle", path = "inventory.showUpgrade", half = true, apply = A.Inventory, needs = "inventory.enabled" },
            { t = "toggle", path = "inventory.autoOpen", half = true, needs = "inventory.enabled" },
            { t = "toggle", path = "inventory.combatUse", half = true, reload = true, needs = "inventory.enabled" },
            { t = "toggle", path = "character.enabled", half = true, reload = true },
            { t = "toggle", path = "character.hideHUD", half = true, needs = "character.enabled" },
            { t = "toggle", path = "inventory.keepOnMove", half = true, needs = "inventory.unified" },
            { t = "toggle", path = "inventory.cameraLock", half = true, needs = "inventory.unified" },
            { t = "toggle", path = "auction.autoScan", half = true },
            { t = "toggle", path = "auction.cardPrice", half = true },
            { t = "slider", path = "inventory.columns", min = 6, max = 14, step = 1, fmt = "%d", reload = true, needs = "inventory.enabled", geo = true },
            { t = "slider", path = "inventory.cameraDistance", min = 2, max = 10, step = 0.5, fmt = "%.1f", needs = "inventory.cameraLock", geo = true },
            { t = "slider", path = "character.offsetY", min = -200, max = 200, step = 5, fmt = "%d px", apply = A.Character, needs = "character.enabled", geo = true },
        } },
        { key = "sec.chat", rows = {
            { t = "toggle", path = "chat.enabled", half = true, reload = true },
            { t = "toggle", path = "chat.backdrop", half = true, reload = true, needs = "chat.enabled" },
            { t = "toggle", path = "chat.hideButtons", half = true, reload = true, needs = "chat.enabled" },
            { t = "toggle", path = "chat.mouseScroll", half = true, reload = true, needs = "chat.enabled" },
            { t = "toggle", path = "chat.showTimestamps", half = true, apply = A.Chat, needs = "chat.enabled" },
            { t = "toggle", path = "chat.showClassLevel", half = true, apply = A.Chat, needs = "chat.enabled" },
            { t = "toggle", path = "chat.whisperToast", half = true, apply = A.Chat, needs = "chat.enabled" },
            { t = "toggle", path = "chat.whisperSound", half = true, apply = A.Chat, needs = "chat.enabled" },
            { t = "toggle", path = "chat.urlLinks", half = true, needs = "chat.enabled" },
            { t = "toggle", path = "chat.shortChannels", half = true, needs = "chat.enabled" },
            { t = "toggle", path = "chat.saveHistory", half = true, needs = "chat.enabled" },
            { t = "toggle", path = "chat.keywordSound", half = true, needs = "chat.enabled" },
            { t = "input", path = "chat.keywords", maxLetters = 256, apply = A.Chat, needs = "chat.enabled" },
            { t = "toggle", key = "chat.bold", half = true, resetPaths = { "chat.fontStyle" }, needs = "chat.enabled",
              get = function() return Azaath.db.chat and Azaath.db.chat.fontStyle == "bold" end,
              set = function(v) if Azaath.db.chat then Azaath.db.chat.fontStyle = v and "bold" or "ptsans" end end,
              apply = A.Chat },
            { t = "toggle", path = "chat.hoverLinks", half = true, apply = A.Chat },
            { t = "slider", path = "chat.activeAlpha", min = 0.40, max = 1.0, step = 0.05, fmt = "%.2f", apply = A.Chat, needs = "chat.enabled" },
            { t = "slider", path = "chat.idleAlpha", min = 0.0, max = 0.80, step = 0.05, fmt = "%.2f", apply = A.Chat, needs = "chat.enabled" },
            { t = "slider", path = "chat.fontSize", min = 10, max = 20, step = 1, fmt = "%d pt", apply = A.Chat, needs = "chat.enabled" },
        } },
    } },
    ----------------------------------------------------------------------------
    { key = "loot", domain = "domain.social", icon = ICON .. "INV_Misc_Coin_02", sections = {
        { key = "sec.lootWindow", rows = {
            { t = "toggle", path = "loot.enabled", half = true, reload = true },
            { t = "toggle", path = "loot.autoLoot", half = true, needs = "loot.enabled" },
            { t = "toggle", path = "loot.showWhenFull", half = true, needs = "loot.autoLoot" },
            { t = "toggle", path = "loot.feed", half = true },
            { t = "toggle", path = "lootRolls.enabled", half = true },
            { t = "slider", path = "loot.feedDuration", min = 2, max = 15, step = 0.5, fmt = "%.1f s", needs = "loot.feed" },
            { t = "slider", path = "loot.feedMax", min = 2, max = 12, step = 1, fmt = "%d", needs = "loot.feed" },
            { t = "button", key = "btn.testFeed", run = A.TestFeed, needs = "loot.feed" },
            { t = "button", key = "btn.testRolls", run = A.TestRolls, needs = "lootRolls.enabled" },
            { t = "slider", path = "loot.scale", min = 0.6, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.Loot, needs = "loot.enabled", geo = true },
            { t = "slider", path = "loot.width", min = 240, max = 500, step = 10, fmt = "%d px", apply = A.Loot, needs = "loot.enabled", geo = true },
            { t = "slider", path = "loot.offsetX", min = -600, max = 600, step = 5, fmt = "%d px", apply = A.Loot, needs = "loot.enabled", geo = true },
            { t = "slider", path = "loot.offsetY", min = -400, max = 400, step = 5, fmt = "%d px", apply = A.Loot, needs = "loot.enabled", geo = true },
            { t = "slider", path = "loot.feedScale", min = 0.6, max = 2.0, step = 0.05, fmt = "%.2fx", apply = A.LootFeed, needs = "loot.feed", geo = true },
            { t = "slider", path = "loot.feedX", min = -900, max = 900, step = 5, fmt = "%d px", apply = A.LootFeed, needs = "loot.feed", geo = true },
            { t = "slider", path = "loot.feedY", min = -500, max = 500, step = 5, fmt = "%d px", apply = A.LootFeed, needs = "loot.feed", geo = true },
        } },
        { key = "sec.lootBeam", rows = {
            { t = "choice", path = "lootBeam.effect", apply = A.LootBeam, needs = "lootBeam.enabled",
              options = {
                  { v = "aura" }, { v = "subtle" }, { v = "sigil" }, { v = "brackets" }, { v = "vortex" },
                  { v = "rift" }, { v = "flame" }, { v = "storm" }, { v = "beam" }, { v = "geyser" },
                  { v = "beacon" }, { v = "orbit" }, { v = "spirit" }, { v = "ripple" }, { v = "sparkle" },
              } },
            { t = "toggle", path = "lootBeam.enabled", half = true, apply = A.LootBeam },
            { t = "toggle", path = "lootBeam.showOnUnopened", half = true, needs = "lootBeam.enabled" },
            { t = "toggle", path = "lootBeam.rarityBurst", half = true, needs = "lootBeam.enabled" },
            { t = "toggle", path = "lootBeam.persistRarity", half = true, needs = "lootBeam.enabled" },
            { t = "toggle", path = "lootBeam.multiCorpse", half = true, needs = "lootBeam.enabled" },
            { t = "button", key = "btn.testBeam", run = A.TestBeam, needs = "lootBeam.enabled" },
            { t = "slider", path = "lootBeam.beamHeight", min = 80, max = 260, step = 5, fmt = "%d px", apply = A.LootBeam, needs = "lootBeam.enabled", geo = true },
            { t = "slider", path = "lootBeam.beamWidth", min = 16, max = 80, step = 2, fmt = "%d px", apply = A.LootBeam, needs = "lootBeam.enabled", geo = true },
            { t = "slider", path = "lootBeam.groundFactor", min = 30, max = 250, step = 5, fmt = "%d%%", apply = A.LootBeam, needs = "lootBeam.enabled", geo = true },
            { t = "slider", path = "lootBeam.offsetY", min = -40, max = 30, step = 1, fmt = "%d px", apply = A.LootBeam, needs = "lootBeam.enabled", geo = true },
        } },
        { key = "sec.lootCelebration", rows = {
            { t = "choice", path = "lootCelebration.glowIntensity", options = { { v = "normal" }, { v = "soft" } }, needs = "lootCelebration.edgeGlow" },
            { t = "toggle", path = "lootCelebration.enabled", half = true, apply = A.LootCelebration },
            { t = "toggle", path = "lootCelebration.sound", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.edgeGlow", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.borderPulse", half = true, apply = A.LootCelebration, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.greenBoE", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.quietFishing", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.milestones", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.rareKills", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.showVendor", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.showAH", half = true, needs = "lootCelebration.enabled" },
            { t = "toggle", path = "lootCelebration.movableAlerts", half = true, apply = A.LootCelebration, needs = "lootCelebration.enabled" },
            { t = "slider", path = "lootCelebration.durationScale", min = 0.5, max = 2.0, step = 0.1, fmt = "%.1fx", needs = "lootCelebration.enabled" },
            { t = "button", key = "btn.openLootJournal", primary = true, run = A.OpenLootJournal },
            { t = "button", key = "btn.testCelebration", run = A.TestCelebration, needs = "lootCelebration.enabled" },
            { t = "button", key = "btn.testLegendary", run = A.TestLegendary, needs = "lootCelebration.enabled" },
            { t = "slider", path = "lootCelebration.scale", min = 0.6, max = 1.6, step = 0.05, fmt = "%.2fx", apply = A.LootCelebration, needs = "lootCelebration.enabled", geo = true },
            { t = "slider", path = "lootCelebration.offsetX", min = -700, max = 700, step = 10, fmt = "%d px", apply = A.LootCelebration, needs = "lootCelebration.enabled", geo = true },
            { t = "slider", path = "lootCelebration.offsetY", min = -450, max = 450, step = 10, fmt = "%d px", apply = A.LootCelebration, needs = "lootCelebration.enabled", geo = true },
        } },
    } },
}
