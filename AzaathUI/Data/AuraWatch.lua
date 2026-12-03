--[[----------------------------------------------------------------------------
    AzaathUI - Data/AuraWatch.lua
    Lista nativa por classe para o rastreador Aura Watch (D1).
    Cada entrada define o spellID principal (e ranks via includeIDs) e se é um
    buff de manutenção (selfBuff = true, útil para exibir quando estiver faltando).
------------------------------------------------------------------------------]]

local _, Azaath = ...

Azaath.AuraWatchData = {
    WARRIOR = {
        { id = 6673,  includeIDs = { 5242, 6192, 11549, 11550, 11551, 25289, 2048, 47436 }, selfBuff = true, missingGroup = "shout" }, -- Grito de Batalha / Battle Shout
        { id = 469,   includeIDs = { 47439, 47440 }, selfBuff = true, missingGroup = "shout" }, -- Grito de Comando / Commanding Shout
        { id = 871 },   -- Muralha de Escudos / Shield Wall
        { id = 12975 }, -- Último Recurso / Last Stand
        { id = 2565 },  -- Bloquear com Escudo / Shield Block
        { id = 1719 },  -- Temeridade / Recklessness
        { id = 12292 }, -- Desejo de Morte / Death Wish
        { id = 18499 }, -- Fúria Berserker / Berserker Rage
    },
    PALADIN = {
        { id = 19740, includeIDs = { 19834, 19835, 19836, 19837, 19838, 25291, 27140, 48931, 48932, 25782, 25916, 27141, 48933, 48934 }, selfBuff = true, missingGroup = "blessing" }, -- Bênção do Poder / Might
        { id = 20217, includeIDs = { 25898 }, selfBuff = true, missingGroup = "blessing" }, -- Bênção dos Reis / Kings
        { id = 19742, includeIDs = { 19850, 19852, 19853, 19854, 25290, 27142, 48935, 48936, 25894, 25918, 27143, 48937, 48938 }, selfBuff = true, missingGroup = "blessing" }, -- Sabedoria / Wisdom
        { id = 25780 }, -- Fúria Íntegra / Righteous Fury
        { id = 642,   includeIDs = { 1020 } }, -- Escudo Divino / Divine Shield
        { id = 498,   includeIDs = { 5573 } }, -- Proteção Divina / Divine Protection
        { id = 31884 }, -- Ira Vingativa / Avenging Wrath
        { id = 53601 }, -- Escudo Sagrado / Sacred Shield
    },
    HUNTER = {
        { id = 13165, includeIDs = { 14318, 14319, 14320, 14321, 14322, 25296, 27044, 49044, 49045, 61846, 61847 }, selfBuff = true, missingGroup = "aspect" }, -- Aspecto do Falcão / Dragão
        { id = 13163, includeIDs = { 5118, 13159, 13161, 20043, 20190, 27045, 34074 }, selfBuff = true, missingGroup = "aspect" }, -- Outros Aspectos
        { id = 19506, includeIDs = { 20905, 20906, 27066 }, selfBuff = true }, -- Aura de Tiro Certo / Trueshot Aura
        { id = 3045 },  -- Tiro Rápido / Rapid Fire
        { id = 19263 }, -- Coibição / Deterrence
        { id = 34471 }, -- A Fera Interior / The Beast Within
    },
    ROGUE = {
        { id = 5171,  includeIDs = { 6774 } }, -- Retalhar / Slice and Dice
        { id = 5277,  includeIDs = { 26669 } }, -- Evasão / Evasion
        { id = 31224 }, -- Manto das Sombras / Cloak of Shadows
        { id = 13750 }, -- Ímpeto de Adrenalina / Adrenaline Rush
        { id = 13877 }, -- Rajada de Lâminas / Blade Flurry
        { id = 2983,  includeIDs = { 8696, 11305 } }, -- Disparada / Sprint
    },
    PRIEST = {
        { id = 588,   includeIDs = { 602, 1006, 7128, 10951, 10952, 25431, 48040, 48168 }, selfBuff = true }, -- Fogo Interior / Inner Fire
        { id = 1243,  includeIDs = { 1244, 1245, 2791, 10937, 10938, 25389, 48161, 21562, 21564, 25392, 48162 }, selfBuff = true }, -- Fortitude
        { id = 17,    includeIDs = { 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, 25217, 25218, 48065, 48066 } }, -- Palavra de Poder: Escudo
        { id = 10060 }, -- Infusão de Poder / Power Infusion
        { id = 33206 }, -- Supressão da Dor / Pain Suppression
        { id = 47585 }, -- Dispersão / Dispersion
    },
    SHAMAN = {
        { id = 324,   includeIDs = { 325, 905, 945, 8134, 10431, 10432, 25469, 25472, 49280, 49281, 24398, 33736, 57960, 974, 32593, 32594, 49283, 49284 }, selfBuff = true }, -- Escudos
        { id = 2825,  includeIDs = { 32182, 80353, 90355 } }, -- Sede de Sangue / Heroísmo
        { id = 30823 }, -- Ira do Xamã / Shamanistic Rage
        { id = 16166 }, -- Maestria Elemental / Elemental Mastery
    },
    MAGE = {
        { id = 7302,  includeIDs = { 168, 7300, 7301, 7320, 10219, 10220, 27124, 43008, 6117, 22782, 22783, 27125, 43023, 43024, 30482, 43045, 43046 }, selfBuff = true }, -- Armaduras
        { id = 1459,  includeIDs = { 1460, 1461, 10156, 10157, 27126, 42995, 23028, 27127, 43002 }, selfBuff = true }, -- Intelecto Arcano
        { id = 1463,  includeIDs = { 8494, 8495, 10191, 10192, 10193, 27131, 43020, 11426, 13031, 13032, 13033, 27134, 33405, 43038, 43039 } }, -- Escudos de Mana / Gelo
        { id = 45438 }, -- Bloco de Gelo / Ice Block
        { id = 12472 }, -- Veias Gélidas / Icy Veins
        { id = 12042 }, -- Poder Arcano / Arcane Power
    },
    WARLOCK = {
        { id = 687,   includeIDs = { 696, 706, 1086, 11733, 11734, 11735, 27260, 47889, 28176, 28189, 47892, 47893 }, selfBuff = true }, -- Armaduras Demoníacas / Vis
        { id = 6229,  includeIDs = { 11739, 11740, 28610, 47891 } }, -- Proteção contra Sombra
        { id = 47241 }, -- Metamorfose
    },
    DRUID = {
        { id = 1126,  includeIDs = { 5232, 6756, 5234, 8907, 9884, 9885, 26990, 48469, 21849, 21850, 26991, 48470 }, selfBuff = true }, -- Marca do Indomado
        { id = 22812 }, -- Pele de Árvore / Barkskin
        { id = 61336 }, -- Instintos de Sobrevivência / Survival Instincts
        { id = 50334 }, -- Berserk
        { id = 29166 }, -- Avivar / Innervate
        { id = 1850,  includeIDs = { 9821, 33357 } }, -- Arremetida / Dash
    },
    DEATHKNIGHT = {
        { id = 57330, includeIDs = { 57623 }, selfBuff = true }, -- Berrante do Inverno / Horn of Winter
        { id = 48792 }, -- Fortitude Congelada / Icebound Fortitude
        { id = 48707 }, -- Carapaça Antimagia / Anti-Magic Shell
        { id = 55233 }, -- Sangue Vampírico / Vampiric Blood
        { id = 49039 }, -- Nascido das Sombras / Lichborne
        { id = 49222 }, -- Escudo Ósseo / Bone Shield
    },
}
