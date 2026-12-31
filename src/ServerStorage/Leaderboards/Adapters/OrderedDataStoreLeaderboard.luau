--!strict
-- Ranking global contra un OrderedDataStore de universo (inyectado).
-- - Valores enteros centi-kg (vía LeaderboardAggregate inyectado): 3.5 kg = 350 > 3.4 kg = 340.
-- - Key "Player_<UserId>".
-- - Escritura SOLO por flush (nunca por captura), a lo sumo 1 por jugador por ventana,
--   solo si el kg cambió y nunca kg = 0. pcall por clave: un fallo no corta a los demás.
-- - Lectura ordenada descendente con GetSortedAsync(false, limit).

export type GlobalEntry = {
	userId: number,
	kg: number,
}

export type FlushEntry = {
	userId: number,
	kg: number,
}

export type FlushResult = {
	written: number,
	skipped: number,
	failed: number,
	errors: { string },
	-- Jugadores cuya entrada NO quedó persistida y conviene reintentar en la próxima ventana
	-- (fallos de escritura y frenados por la ventana mínima; no incluye kg sin cambio o kg = 0).
	retryIds: { [number]: boolean },
}

export type OrderedLeaderboardDeps = {
	orderedDataStore: any,
	aggregate: any,
	now: () -> number,
	minIntervalSeconds: number?,
}

export type OrderedLeaderboard = {
	getTop: (number) -> ({ GlobalEntry }, string?),
	flush: ({ FlushEntry }) -> FlushResult,
}

local KEY_PREFIX = "Player_"
local DEFAULT_MIN_INTERVAL = 120

local OrderedDataStoreLeaderboard = {}

function OrderedDataStoreLeaderboard.keyFor(userId: number): string
	return KEY_PREFIX .. tostring(userId)
end

function OrderedDataStoreLeaderboard.new(deps: OrderedLeaderboardDeps): OrderedLeaderboard
	local store = deps.orderedDataStore
	local aggregate = deps.aggregate
	local now = deps.now
	local minInterval = deps.minIntervalSeconds or DEFAULT_MIN_INTERVAL

	-- Último valor persistido por jugador (centi-kg) y momento del último write OK.
	local lastValue: { [number]: number } = {}
	local lastFlushedAt: { [number]: number } = {}

	local function getTop(limit: number): ({ GlobalEntry }, string?)
		if limit <= 0 then
			return {}, nil
		end
		local ok, result = pcall(function()
			return store:GetSortedAsync(false, limit)
		end)
		if not ok then
			return {}, tostring(result)
		end
		local pageOk, items = pcall(function()
			return result:GetCurrentPage()
		end)
		if not pageOk or type(items) ~= "table" then
			return {}, tostring(items)
		end

		local parsed: { GlobalEntry } = {}
		for _, item in items do
			local key = item.key
			local value = item.value
			if type(key) == "string" and type(value) == "number" then
				local userId = tonumber(string.sub(key, #KEY_PREFIX + 1))
				if userId ~= nil then
					table.insert(parsed, {
						userId = userId,
						kg = aggregate.fromOrderedValue(value),
					})
				end
			end
		end

		local ranked = aggregate.top(parsed, limit)
		local entries: { GlobalEntry } = {}
		for _, entry in ranked do
			table.insert(entries, { userId = entry.userId, kg = entry.kg })
		end
		return entries, nil
	end

	local function flush(entries: { FlushEntry }): FlushResult
		local result: FlushResult = {
			written = 0,
			skipped = 0,
			failed = 0,
			errors = {},
			retryIds = {},
		}

		-- Dedupe por jugador conservando el máximo kg dentro de esta ventana.
		local best: { [number]: number } = {}
		local order: { number } = {}
		for _, entry in entries do
			local existing = best[entry.userId]
			if existing == nil then
				best[entry.userId] = entry.kg
				table.insert(order, entry.userId)
			elseif entry.kg > existing then
				best[entry.userId] = entry.kg
			end
		end

		local currentTime = now()
		for _, userId in order do
			local kg = best[userId]
			local value = aggregate.toOrderedValue(kg)
			if value <= 0 then
				result.skipped += 1
				continue
			end
			local previousAt = lastFlushedAt[userId]
			if previousAt ~= nil and currentTime - previousAt < minInterval then
				result.skipped += 1
				result.retryIds[userId] = true
				continue
			end
			if lastValue[userId] == value then
				result.skipped += 1
				continue
			end

			local ok, err = pcall(function()
				return store:SetAsync(OrderedDataStoreLeaderboard.keyFor(userId), value)
			end)
			if ok then
				lastValue[userId] = value
				lastFlushedAt[userId] = currentTime
				result.written += 1
			else
				result.failed += 1
				result.retryIds[userId] = true
				table.insert(result.errors, tostring(err))
			end
		end

		return result
	end

	return {
		getTop = getTop,
		flush = flush,
	}
end

return OrderedDataStoreLeaderboard
