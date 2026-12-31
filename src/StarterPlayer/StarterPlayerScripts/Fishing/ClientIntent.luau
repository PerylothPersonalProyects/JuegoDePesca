--!strict
-- Intención mínima del cliente (R13): el pedido que viaja por FishingRequest lleva SÓLO
-- `{ action, requestId }`. Módulo PURO (sin APIs de Roblox): sin estado, sin reloj, sin RNG.

export type Intent = {
	action: string,
	requestId: string,
}

local ACTIONS = {
	cast = true,
	reel = true,
}

local MAX_REQUEST_ID = 32

local ClientIntent = {}

-- Arma el pedido si action está en la allowlist y el requestId es válido; si no, nil.
function ClientIntent.build(action: any, requestId: any): Intent?
	if type(action) ~= "string" or ACTIONS[action] ~= true then
		return nil
	end
	if type(requestId) ~= "string" or #requestId < 1 or #requestId > MAX_REQUEST_ID then
		return nil
	end
	return { action = action, requestId = requestId }
end

-- requestId fresco y corto: "c"..counter (siempre <= 32 chars para contadores normales).
function ClientIntent.nextRequestId(counter: number): string
	local value = math.floor(counter)
	if value ~= value or value < 0 then
		value = 0
	end
	return "c" .. tostring(value)
end

return ClientIntent
