--!strict
-- Protocolo de remotos (R9/R10 capas 2-3 + builders de facts).
-- Módulo PURO (corre igual en Roblox y en Lune): allowlists congeladas, parser que sólo lee
-- `action`/`requestId` y builders que validan y copian sólo los campos permitidos.
-- El adaptador nunca arma un fact a mano: siempre pasa por estos builders.

export type Fact = { [string]: any }

export type ParsedRequest = {
	ok: boolean,
	action: string?,
	requestId: string?,
	code: "invalid"?,
}

local ACTIONS = table.freeze({
	cast = true,
	reel = true,
})

local ERROR_CODES = table.freeze({
	blocked = true,
	notReady = true,
	notAtSpot = true,
	spotBusy = true,
	rateLimited = true,
	invalid = true,
	busy = true,
})

local UPDATE_KINDS = table.freeze({
	state = true,
	result = true,
	error = true,
})

local RESULT_OUTCOMES = table.freeze({
	caught = true,
	miss = true,
	escaped = true,
})

local STATE_PHASES = table.freeze({
	wait = true,
	bite = true,
	idle = true,
})

local MAX_REQUEST_ID = 32

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function isRequestId(value: any): boolean
	return type(value) == "string" and #value >= 1 and #value <= MAX_REQUEST_ID
end

local FishingProtocol = {}

FishingProtocol.ACTIONS = ACTIONS
FishingProtocol.ERROR_CODES = ERROR_CODES
FishingProtocol.UPDATE_KINDS = UPDATE_KINDS
FishingProtocol.RESULT_OUTCOMES = RESULT_OUTCOMES
FishingProtocol.MAX_REQUEST_ID = MAX_REQUEST_ID

-- Capas 2 y 3: forma/tipos y allowlist. Sólo lee `action` y `requestId`; el resto se ignora.
function FishingProtocol.parseRequest(raw: any): ParsedRequest
	if type(raw) ~= "table" then
		return { ok = false, code = "invalid" }
	end
	local action = raw.action
	if type(action) ~= "string" or ACTIONS[action] ~= true then
		return { ok = false, code = "invalid" }
	end
	local requestId = raw.requestId
	if not isRequestId(requestId) then
		return { ok = false, code = "invalid" }
	end
	return { ok = true, action = action, requestId = requestId }
end

function FishingProtocol.stateFact(phase: string, requestId: string?, spotId: string?): Fact
	if type(phase) ~= "string" or STATE_PHASES[phase] ~= true then
		error("fase de update inválida: " .. tostring(phase), 2)
	end
	local fact: Fact = { kind = "state", phase = phase }
	if isRequestId(requestId) then
		fact.requestId = requestId
	end
	if type(spotId) == "string" and #spotId > 0 then
		fact.spotId = spotId
	end
	return fact
end

function FishingProtocol.resultFact(outcome: string, requestId: string, fields: Fact?): Fact
	if type(outcome) ~= "string" or RESULT_OUTCOMES[outcome] ~= true then
		error("outcome de resultado inválido: " .. tostring(outcome), 2)
	end
	if not isRequestId(requestId) then
		error("requestId inválido en result: " .. tostring(requestId), 2)
	end
	local fact: Fact = {
		kind = "result",
		outcome = outcome,
		requestId = requestId,
	}
	if type(fields) == "table" then
		if type(fields.rarity) == "string" then
			fact.rarity = fields.rarity
		end
		if isFiniteNumber(fields.weightKg) then
			fact.weightKg = fields.weightKg
		end
		if type(fields.skinId) == "string" then
			fact.skinId = fields.skinId
		end
		if isFiniteNumber(fields.totalKg) then
			fact.totalKg = fields.totalKg
		end
	end
	return fact
end

function FishingProtocol.errorFact(code: string, requestId: string?): Fact
	if type(code) ~= "string" or ERROR_CODES[code] ~= true then
		error("code de error inválido: " .. tostring(code), 2)
	end
	local fact: Fact = { kind = "error", code = code }
	if isRequestId(requestId) then
		fact.requestId = requestId
	end
	return fact
end

return FishingProtocol
