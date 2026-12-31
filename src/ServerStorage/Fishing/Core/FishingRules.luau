--!strict
-- Reglas puras de pesca: tirada -> picada -> rareza -> peso.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG global; el RNG se inyecta.
-- Corre igual en Roblox y en Lune.
--
-- Protocolo de la función `rng` inyectada (devuelve un número por llamada):
--   1ra llamada: decide picada (valor < MISS_CHANCE = sin picada)
--   2da llamada: rareza (umbral acumulado de la tabla única de rarezas)
--   3ra llamada: peso dentro del rango [minKg, maxKg] de la rareza
-- Todos los valores se clampean a [0, 1]; en la rareza, 1.0 cae en el último bucket.

export type RarityId = "normal" | "rare" | "epic"

export type RarityConfig = {
	id: RarityId,
	chance: number,
	minKg: number,
	maxKg: number,
}

export type Roll = {
	caught: boolean,
	rarity: RarityId?,
	weightKg: number?,
}

-- Probabilidad de no-picada; el resto (1 - MISS_CHANCE) siempre pesca algo.
local MISS_CHANCE = 0.25

-- Única fuente de verdad de rarezas: probabilidades (deben sumar 1) y rango de peso.
local RARITIES: { RarityConfig } = {
	{ id = "normal", chance = 0.6, minKg = 0.5, maxKg = 2.5 },
	{ id = "rare", chance = 0.3, minKg = 2.5, maxKg = 5.0 },
	{ id = "epic", chance = 0.1, minKg = 5.0, maxKg = 10.0 },
}

local EPSILON = 1e-6

local function clamp01(value: number): number
	if value ~= value then
		-- NaN se trata como 0 para no romper la tirada.
		return 0
	end
	if value < 0 then
		return 0
	end
	if value > 1 then
		return 1
	end
	return value
end

local function roundKg(kg: number): number
	return math.floor(kg * 100 + 0.5) / 100
end

local FishingRules = {}

FishingRules.MISS_CHANCE = MISS_CHANCE

for _, entry in RARITIES do
	table.freeze(entry)
end
table.freeze(RARITIES)
FishingRules.RARITIES = RARITIES

-- Valida una tabla de rarezas: probabilidades suman 1 y minKg <= maxKg.
-- Devuelve (ok, mensajeDeError?).
function FishingRules.validate(rarities: { RarityConfig }?): (boolean, string?)
	local list = rarities or RARITIES
	if #list == 0 then
		return false, "la tabla de rarezas está vacía"
	end
	local total = 0
	for _, entry in list do
		if entry.chance <= 0 then
			return false,
				string.format("rareza %s con probabilidad no positiva", tostring(entry.id))
		end
		if entry.minKg > entry.maxKg then
			return false, string.format("rareza %s con minKg > maxKg", tostring(entry.id))
		end
		total += entry.chance
	end
	if math.abs(total - 1) > EPSILON then
		return false, string.format("las probabilidades suman %.6f, deben sumar 1", total)
	end
	return true, nil
end

-- Ejecuta una tirada completa. Pura y determinística dado el RNG inyectado.
function FishingRules.roll(rng: () -> number): Roll
	local missDraw = clamp01(rng())
	if missDraw < MISS_CHANCE then
		return { caught = false }
	end

	local rarityDraw = clamp01(rng())
	local chosen: RarityConfig = RARITIES[#RARITIES]
	local cumulative = 0
	for _, entry in RARITIES do
		cumulative += entry.chance
		if rarityDraw < cumulative then
			chosen = entry
			break
		end
	end

	local weightDraw = clamp01(rng())
	local kg = chosen.minKg + weightDraw * (chosen.maxKg - chosen.minKg)
	kg = roundKg(kg)
	if kg < chosen.minKg then
		kg = chosen.minKg
	elseif kg > chosen.maxKg then
		kg = chosen.maxKg
	end

	return {
		caught = true,
		rarity = chosen.id,
		weightKg = kg,
	}
end

return FishingRules
