--!strict
-- Agregación pura de rankings por kilos y encoding entero centi-kg para OrderedDataStore.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG.
--
-- Orden: kg descendente; empate -> userId ascendente. Dedupe por userId conservando el máximo.
-- Centi-kg (entero) preserva el orden sub-kilo: 3.5 kg = 350 > 3.4 kg = 340.

export type Entry = {
	userId: number,
	kg: number,
	name: string?,
}

local EPSILON = 1e-9

local LeaderboardAggregate = {}

local function copyEntry(entry: Entry): Entry
	if entry.name ~= nil then
		return { userId = entry.userId, kg = entry.kg, name = entry.name }
	end
	return { userId = entry.userId, kg = entry.kg }
end

-- Devuelve el top-N ordenado y deduplicado por userId (máximo kg por jugador).
-- `limit` nil => todos. No muta la entrada.
function LeaderboardAggregate.top(entries: { Entry }, limit: number?): { Entry }
	if limit ~= nil and limit <= 0 then
		return {}
	end

	local best: { [number]: Entry } = {}
	local order: { number } = {}
	for _, entry in entries do
		local existing = best[entry.userId]
		if existing == nil then
			best[entry.userId] = copyEntry(entry)
			table.insert(order, entry.userId)
		elseif entry.kg > existing.kg then
			best[entry.userId] = copyEntry(entry)
		end
	end

	local list: { Entry } = {}
	for _, userId in order do
		local entry = best[userId]
		if entry ~= nil then
			table.insert(list, entry)
		end
	end

	table.sort(list, function(a: Entry, b: Entry): boolean
		if a.kg ~= b.kg then
			return a.kg > b.kg
		end
		if a.userId ~= b.userId then
			return a.userId < b.userId
		end
		return false
	end)

	if limit ~= nil and #list > limit then
		local trimmed: { Entry } = {}
		for index = 1, limit do
			trimmed[index] = list[index]
		end
		return trimmed
	end

	return list
end

-- Convierte kilos a entero centi-kg (no negativo). 3.5 -> 350.
function LeaderboardAggregate.toOrderedValue(kg: number): number
	if kg ~= kg or kg <= 0 or kg == math.huge then
		return 0
	end
	local centi = math.floor(kg * 100 + EPSILON)
	if centi < 0 then
		return 0
	end
	return centi
end

-- Convierte un entero centi-kg de vuelta a kilos. 350 -> 3.5.
function LeaderboardAggregate.fromOrderedValue(value: number): number
	if value ~= value or value <= 0 or value == math.huge then
		return 0
	end
	return value / 100
end

return LeaderboardAggregate
