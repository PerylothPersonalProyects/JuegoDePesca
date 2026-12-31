--!strict
-- Máquina de estados PURA del ciclo de pesca por jugador (R4/R5/R6/R11).
-- Módulo PURO (corre igual en Roblox y en Lune): el tiempo entra como `nowMs` y el RNG de la
-- espera se inyecta. La máquina NO conoce FishingRules ni hace el roll: sólo emite UNA orden
-- `resolve` por ciclo (de `bite` a `reel`) y el adaptador llama a FishingFlow.castLine.
--
-- Fases: idle -> wait -> bite -> resolving -> idle
--   - `complete(token, nowMs, capture)` es el único que muta a idle + cooldown tras `resolving`;
--     con token viejo devuelve committed=false sin mutar ni emitir eventos.
--   - El cooldown es un timestamp (`cooldownUntilMs`), sin timers: se evalúa contra `nowMs`.
--   - `cancel()` invalida el token: cualquier `complete` tardío de ese ciclo se descarta.

export type Phase = "idle" | "wait" | "bite" | "resolving"

export type ErrorCode =
	"blocked"
	| "notReady"
	| "notAtSpot"
	| "spotBusy"
	| "rateLimited"
	| "invalid"
	| "busy"

export type CycleConfig = {
	Cycle: {
		waitMinMs: number,
		waitMaxMs: number,
		biteWindowMs: number,
		cooldownMs: number,
	},
}

export type SessionDeps = {
	config: CycleConfig,
	rng: () -> number,
}

export type State = {
	phase: Phase,
	token: number,
	requestId: string?,
	spotId: string?,
	waitDeadlineMs: number?,
	biteDeadlineMs: number?,
	cooldownUntilMs: number,
}

export type StateEvent = {
	kind: "state",
	phase: "wait" | "bite" | "idle",
	token: number,
	requestId: string?,
	spotId: string?,
}

export type ResultEvent = {
	kind: "result",
	token: number,
	requestId: string,
	outcome: "caught" | "miss",
	rarity: string?,
	weightKg: number?,
	skinId: string?,
	totalKg: number?,
}

export type EscapedEvent = {
	kind: "escaped",
	token: number,
	requestId: string,
	spotId: string,
}

export type ErrorEvent = {
	kind: "error",
	code: ErrorCode,
	requestId: string?,
}

export type Event = StateEvent | ResultEvent | EscapedEvent | ErrorEvent

export type Capture = {
	ok: boolean,
	caught: boolean,
	rarity: string?,
	weightKg: number?,
	skinId: string?,
	totalKg: number?,
}

export type CastRequest = {
	requestId: string,
	spotId: string?,
	ready: boolean,
}

export type CastResult = {
	ok: boolean,
	token: number?,
	waitMs: number?,
	events: { Event }?,
	code: ErrorCode?,
}

export type ReelResult = {
	action: "resolve"?,
	token: number?,
	requestId: string?,
	spotId: string?,
	ok: boolean?,
	code: ErrorCode?,
	events: { Event }?,
}

export type CompleteResult = {
	committed: boolean,
	reason: "stale"?,
	events: { Event }?,
}

export type Machine = {
	state: () -> State,
	cast: (number, CastRequest) -> CastResult,
	reel: (number) -> ReelResult,
	complete: (number, number, Capture) -> CompleteResult,
	advance: (number) -> Event?,
	cancel: () -> Event?,
}

local FishingSession = {}

local function clamp01(value: number): number
	if value ~= value then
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

function FishingSession.new(deps: SessionDeps): Machine
	local cycle = deps.config.Cycle
	local rng = deps.rng

	local state: State = {
		phase = "idle",
		token = 0,
		requestId = nil,
		spotId = nil,
		waitDeadlineMs = nil,
		biteDeadlineMs = nil,
		cooldownUntilMs = 0,
	}

	local function clearCycle(): ()
		state.requestId = nil
		state.spotId = nil
		state.waitDeadlineMs = nil
		state.biteDeadlineMs = nil
	end

	-- El evento `state` lleva el token del estado resultante (después de los incrementos).
	local function stateEvent(
		phase: "wait" | "bite" | "idle",
		requestId: string?,
		spotId: string?
	): StateEvent
		return {
			kind = "state",
			phase = phase,
			token = state.token,
			requestId = requestId,
			spotId = spotId,
		}
	end

	-- Escape de la ventana de pique: token invalidado, idle con cooldown, evento `escaped`
	-- con el token del ciclo que escapó. No toca el perfil ni produce roll.
	local function escapo(nowMs: number): { Event }
		local escaped: EscapedEvent = {
			kind = "escaped",
			token = state.token,
			requestId = state.requestId or "",
			spotId = state.spotId or "",
		}
		state.token += 1
		state.phase = "idle"
		state.cooldownUntilMs = nowMs + cycle.cooldownMs
		clearCycle()
		return { escaped }
	end

	local function snapshot(_self: any): State
		return {
			phase = state.phase,
			token = state.token,
			requestId = state.requestId,
			spotId = state.spotId,
			waitDeadlineMs = state.waitDeadlineMs,
			biteDeadlineMs = state.biteDeadlineMs,
			cooldownUntilMs = state.cooldownUntilMs,
		}
	end

	local function cast(_self: any, nowMs: number, request: CastRequest): CastResult
		if state.phase ~= "idle" then
			return { ok = false, code = "busy" }
		end
		if request.ready ~= true then
			return { ok = false, code = "blocked" }
		end
		local spotId = request.spotId
		if spotId == nil then
			return { ok = false, code = "notAtSpot" }
		end
		if nowMs < state.cooldownUntilMs then
			return { ok = false, code = "notReady" }
		end

		local span = cycle.waitMaxMs - cycle.waitMinMs
		local waitMs = math.floor(cycle.waitMinMs + clamp01(rng()) * span)
		state.token += 1
		state.phase = "wait"
		state.requestId = request.requestId
		state.spotId = spotId
		state.waitDeadlineMs = nowMs + waitMs
		state.biteDeadlineMs = nil
		return {
			ok = true,
			token = state.token,
			waitMs = waitMs,
			events = { stateEvent("wait", state.requestId, state.spotId) },
		}
	end

	local function reel(_self: any, nowMs: number): ReelResult
		if state.phase ~= "bite" then
			return { ok = false, code = "notReady", events = {} }
		end
		local deadline = state.biteDeadlineMs or 0
		if nowMs > deadline then
			-- La ventana ya venció: mismo efecto que el escape por advance.
			return { ok = false, code = "notReady", events = escapo(nowMs) }
		end
		state.phase = "resolving"
		return {
			action = "resolve",
			token = state.token,
			requestId = state.requestId or "",
			spotId = state.spotId or "",
		}
	end

	local function complete(
		_self: any,
		token: number,
		nowMs: number,
		capture: Capture
	): CompleteResult
		if state.phase ~= "resolving" or token ~= state.token then
			return { committed = false, reason = "stale" }
		end
		local requestId = state.requestId or ""
		local cycleToken = state.token

		if capture.ok ~= true then
			-- Carrera rara de sesión bloqueada: vuelve a idle sin cooldown.
			local errorEvent: ErrorEvent = {
				kind = "error",
				code = "blocked",
				requestId = requestId,
			}
			state.token += 1
			state.phase = "idle"
			clearCycle()
			return { committed = true, events = { errorEvent } }
		end

		local outcome: "caught" | "miss" = if capture.caught == true then "caught" else "miss"
		local resultEvent: ResultEvent = {
			kind = "result",
			token = cycleToken,
			requestId = requestId,
			outcome = outcome,
			rarity = capture.rarity,
			weightKg = capture.weightKg,
			skinId = capture.skinId,
			totalKg = capture.totalKg,
		}
		state.token += 1
		state.phase = "idle"
		state.cooldownUntilMs = nowMs + cycle.cooldownMs
		clearCycle()
		return { committed = true, events = { resultEvent } }
	end

	local function advance(_self: any, nowMs: number): Event?
		if state.phase == "wait" then
			local deadline = state.waitDeadlineMs or 0
			if nowMs >= deadline then
				state.phase = "bite"
				state.biteDeadlineMs = nowMs + cycle.biteWindowMs
				return stateEvent("bite", state.requestId, state.spotId)
			end
			return nil
		end
		if state.phase == "bite" then
			local deadline = state.biteDeadlineMs or 0
			if nowMs > deadline then
				local events = escapo(nowMs)
				return events[1]
			end
		end
		return nil
	end

	local function cancel(_self: any): Event?
		if state.phase == "idle" then
			return nil
		end
		state.token += 1
		state.phase = "idle"
		clearCycle()
		return stateEvent("idle", nil, nil)
	end

	return {
		state = snapshot,
		cast = cast,
		reel = reel,
		complete = complete,
		advance = advance,
		cancel = cancel,
	}
end

return FishingSession
