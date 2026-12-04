--[[----------------------------------------------------------------------------
    AzaathUI - Modules/Nameplates/Serializer.lua
    Exportação e importação de perfis comprimidos em string (!AZNP:1!...).
------------------------------------------------------------------------------]]

local _, Azaath = ...
local NP = Azaath.NP
local _G = _G
local type, pcall = type, pcall

local PREFIX = "!AZNP:1!"
NP.EXPORT_PREFIX = PREFIX

local function Encode(tbl)
    local E = _G.C_EncodingUtil
    if not (E and E.SerializeCBOR and E.CompressString and E.EncodeBase64) then
        return nil, Azaath.L("API de codificação indisponível neste cliente.", "Encoding API unavailable on this client.")
    end
    local ok, str = pcall(function()
        local cbor = E.SerializeCBOR(tbl)
        local comp = E.CompressString(cbor, _G.Enum.CompressionMethod.Deflate, _G.Enum.CompressionLevel.OptimizeForSize)
        return PREFIX .. E.EncodeBase64(comp)
    end)
    if not ok then return nil, Azaath.L("Falha ao codificar o perfil.", "Failed to encode profile.") end
    return str
end

local function Decode(str)
    if type(str) ~= "string" then return nil, Azaath.L("Nada para importar.", "Nothing to import.") end
    str = str:gsub("%s+", "")
    if str:sub(1, #PREFIX) ~= PREFIX then
        return nil, Azaath.L("Esta string não pertence a um perfil de Nameplates do AzaathUI.", "This string does not belong to an AzaathUI Nameplates profile.")
    end
    local E = _G.C_EncodingUtil
    if not (E and E.DecodeBase64 and E.DecompressString and E.DeserializeCBOR) then
        return nil, Azaath.L("API de decodificação indisponível neste cliente.", "Decoding API unavailable on this client.")
    end
    local ok, data = pcall(function()
        local packed = E.DecodeBase64(str:sub(#PREFIX + 1))
        local cbor = E.DecompressString(packed, _G.Enum.CompressionMethod.Deflate)
        return E.DeserializeCBOR(cbor)
    end)
    if not ok or type(data) ~= "table" then
        return nil, Azaath.L("String corrompida ou incompleta.", "Corrupted or incomplete string.")
    end
    return data
end

function NP.ExportProfile(profileTable, name)
    return Encode({
        kind = "AzaathNameplatesProfile",
        version = 1,
        name = name or "Default",
        addonVersion = Azaath.version,
        profile = profileTable,
    })
end

function NP.ImportProfileString(str)
    local data, err = Decode(str)
    if not data then return nil, err end
    if data.kind ~= "AzaathNameplatesProfile" or type(data.profile) ~= "table" then
        return nil, Azaath.L("A string não contém um perfil válido.", "The string does not contain a valid profile.")
    end
    return data.profile, data.name
end
