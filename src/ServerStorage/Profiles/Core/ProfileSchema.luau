--!strict
-- Schema del perfil de jugador (v1): default, validación y normalización.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG.
--
-- `validate` es estricto: un documento con versión futura o malformado es un error
-- de carga (NO se convierte en default ni se pisa).
-- `normalize` es tolerante: construye un perfil v1 válido a partir de basura; nunca lanza.
-- Solo se acepta `version` entero = 1.

export type FishByRarity = {
	normal: number,
	rare: number,
	epic: number,
}

export type Profile = {
	version: number,
	totalKg: number,
	totalFish: number,
	fishByRarity: FishByRarity,
	ownedSkins: { [string]: boolean },
}

local CURRENT_VERSION = 1
local RARITY_IDS = { "normal", "rare", "epic" }

local ProfileSchema = {}

ProfileSchema.CURRENT_VERSION = CURRENT_VERSION

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isNonNegativeCount(value: any): boolean
	return isFiniteNumber(value) and value >= 0 and math.floor(value) == value
end

local function toCount(value: any): number
	if isNonNegativeCount(value) then
		return value
	end
	return 0
end

local function toKg(value: any): number
	if isFiniteNumber(value) and value >= 0 then
		return value
	end
	return 0
end

-- Perfil vacío para jugador nuevo (tablas frescas en cada llamada).
function ProfileSchema.default(): Profile
	return {
		version = CURRENT_VERSION,
		totalKg = 0,
		totalFish = 0,
		fishByRarity = {
			normal = 0,
			rare = 0,
			epic = 0,
		},
		ownedSkins = {},
	}
end

-- Valida un documento crudo contra el schema v1.
-- Devuelve (ok, mensajeDeError?).
function ProfileSchema.validate(raw: any): (boolean, string?)
	if type(raw) ~= "table" then
		return false, "el documento no es una tabla"
	end

	local version = raw.version
	if type(version) ~= "number" or math.floor(version) ~= version then
		return false, "version ausente o no entera"
	end
	if version > CURRENT_VERSION then
		return false, string.format("version futura %d no soportada (v1)", version)
	end
	if version ~= CURRENT_VERSION then
		return false, string.format("version %d inválida (se espera v1)", version)
	end

	if not isFiniteNumber(raw.totalKg) or raw.totalKg < 0 then
		return false, "totalKg ausente o inválido"
	end
	if not isNonNegativeCount(raw.totalFish) then
		return false, "totalFish ausente o inválido"
	end

	local fishByRarity = raw.fishByRarity
	if type(fishByRarity) ~= "table" then
		return false, "fishByRarity ausente o inválido"
	end
	for _, rarityId in RARITY_IDS do
		if not isNonNegativeCount(fishByRarity[rarityId]) then
			return false, string.format("fishByRarity.%s ausente o inválido", rarityId)
		end
	end

	local ownedSkins = raw.ownedSkins
	if type(ownedSkins) ~= "table" then
		return false, "ownedSkins ausente o inválido"
	end
	for skinId, owned in ownedSkins do
		if type(skinId) ~= "string" or type(owned) ~= "boolean" then
			return false, "ownedSkins con entradas inválidas"
		end
	end

	return true, nil
end

-- Normaliza cualquier valor a un perfil v1 válido. Nunca lanza.
-- Descarta basura y entradas de `ownedSkins` que no sean `true` (solo se persiste Owned).
function ProfileSchema.normalize(raw: any): Profile
	local profile = ProfileSchema.default()
	if type(raw) ~= "table" then
		return profile
	end

	profile.totalKg = toKg(raw.totalKg)
	profile.totalFish = toCount(raw.totalFish)

	local fishByRarity = raw.fishByRarity
	if type(fishByRarity) == "table" then
		profile.fishByRarity.normal = toCount(fishByRarity.normal)
		profile.fishByRarity.rare = toCount(fishByRarity.rare)
		profile.fishByRarity.epic = toCount(fishByRarity.epic)
	end

	local ownedSkins = raw.ownedSkins
	if type(ownedSkins) == "table" then
		for skinId, owned in ownedSkins do
			if type(skinId) == "string" and owned == true then
				profile.ownedSkins[skinId] = true
			end
		end
	end

	return profile
end

return ProfileSchema
