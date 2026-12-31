--!strict
-- Rate budget por jugador (capa 1 de R10): token bucket con reloj inyectado (`nowMs`).
-- Módulo PURO (corre igual en Roblox y en Lune): sin timers ni reloj global.
-- Arranca lleno; recarga (elapsed / 1000) * refillPerSecond con tope `capacity`.

export type RateBudgetConfig = {
	capacity: number,
	refillPerSecond: number,
}

type Bucket = {
	tokens: number,
	lastMs: number,
}

export type Budget = {
	take: (number, number) -> boolean,
	reset: (number) -> (),
	tokens: (number, number) -> number,
}

local RateBudget = {}

function RateBudget.new(config: RateBudgetConfig): Budget
	local capacity = config.capacity
	local refillPerSecond = config.refillPerSecond
	local buckets: { [number]: Bucket } = {}

	local function refill(bucket: Bucket, nowMs: number): number
		local elapsed = nowMs - bucket.lastMs
		if elapsed < 0 then
			-- Reloj que retrocede: no se resta nada.
			elapsed = 0
		end
		local filled = bucket.tokens + (elapsed / 1000) * refillPerSecond
		if filled > capacity then
			filled = capacity
		end
		if filled ~= filled then
			return bucket.tokens
		end
		return filled
	end

	local function take(_self: any, userId: number, nowMs: number): boolean
		local bucket = buckets[userId]
		if bucket == nil then
			bucket = { tokens = capacity, lastMs = nowMs }
			buckets[userId] = bucket
		else
			bucket.tokens = refill(bucket, nowMs)
			if nowMs > bucket.lastMs then
				bucket.lastMs = nowMs
			end
		end
		if bucket.tokens >= 1 then
			bucket.tokens -= 1
			return true
		end
		return false
	end

	local function reset(_self: any, userId: number): ()
		buckets[userId] = nil
	end

	local function tokens(_self: any, userId: number, nowMs: number): number
		local bucket = buckets[userId]
		if bucket == nil then
			return capacity
		end
		return refill(bucket, nowMs)
	end

	return {
		take = take,
		reset = reset,
		tokens = tokens,
	}
end

return RateBudget
