--!strict
-- Spec de FishingSession (R4/R5/R6/R11) con reloj y RNG falsos (V0).
local Harness = require("../lib/harness")
local FishingConfig = require("../../src/ReplicatedStorage/Shared/FishingConfig")
local FishingSession = require("../../src/ServerStorage/Fishing/Core/FishingSession")

type RngState = { count: number }

local function fixedRng(value: number): (() -> number, RngState)
	local state: RngState = { count = 0 }
	local fn = function(): number
		state.count += 1
		return value
	end
	return fn, state
end

local function newMachine(rngValue: number?): (any, RngState)
	local rng, state = fixedRng(rngValue or 0.5)
	local machine = FishingSession.new({ config = FishingConfig, rng = rng })
	return machine, state
end

local function castRequest(requestId: string, spotId: string?, ready: boolean): any
	return { requestId = requestId, spotId = spotId, ready = ready }
end

local function caughtCapture(overrides: any?): any
	local capture = {
		ok = true,
		caught = true,
		rarity = "rare",
		weightKg = 3.5,
		skinId = "normal",
		totalKg = 12.3,
	}
	if overrides ~= nil then
		for key, value in overrides do
			capture[key] = value
		end
	end
	return capture
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("FishingSession (R4) transiciones", function()
		t.it("nace idle, token 0, sin cooldown ni ciclo", function()
			local machine = newMachine(0.5)
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(0)
			t.expect(state.cooldownUntilMs).toBe(0)
			t.expect(state.requestId).toBe(nil)
			t.expect(state.spotId).toBe(nil)
		end)

		t.it("cast aceptado entra en wait con deadline en [now+2000, now+3000]", function()
			for _, value in { 0, 0.25, 0.5, 0.75, 1, 2, -1, 0 / 0 } do
				local machine = newMachine(value)
				local start = 10000
				local result = machine:cast(start, castRequest("r1", "spot_0", true))
				t.expect(result.ok).toBe(true)
				t.expect(result.token).toBe(1)
				t.expect(result.waitMs >= 2000 and result.waitMs <= 3000).toBe(true)
				t.expect(result.waitMs).toBe(math.floor(result.waitMs))
				local events = result.events or {}
				t.expect(#events).toBe(1)
				t.expect(events[1].kind).toBe("state")
				t.expect(events[1].phase).toBe("wait")
				t.expect(events[1].token).toBe(1)
				t.expect(events[1].requestId).toBe("r1")
				t.expect(events[1].spotId).toBe("spot_0")
				local state = machine:state()
				t.expect(state.phase).toBe("wait")
				t.expect(state.waitDeadlineMs).toBe(start + result.waitMs)
				t.expect(state.waitDeadlineMs >= start + 2000).toBe(true)
				t.expect(state.waitDeadlineMs <= start + 3000).toBe(true)
			end
		end)

		t.it("camino feliz: idle -> wait -> bite -> resolving -> idle con cooldown", function()
			local machine, rngState = newMachine(0.5)
			local castResult = machine:cast(0, castRequest("r1", "spot_0", true))
			t.expect(castResult.ok).toBe(true)
			t.expect(castResult.waitMs).toBe(2500)
			t.expect(rngState.count).toBe(1)

			t.expect(machine:advance(2499)).toBe(nil)
			t.expect(machine:state().phase).toBe("wait")

			local biteEvent = machine:advance(2500)
			t.expect(biteEvent ~= nil).toBe(true)
			t.expect(biteEvent.kind).toBe("state")
			t.expect(biteEvent.phase).toBe("bite")
			t.expect(biteEvent.token).toBe(1)
			t.expect(machine:state().phase).toBe("bite")
			t.expect(machine:state().biteDeadlineMs).toBe(4500)

			local order = machine:reel(3000)
			t.expect(order.action).toBe("resolve")
			t.expect(order.token).toBe(1)
			t.expect(order.requestId).toBe("r1")
			t.expect(order.spotId).toBe("spot_0")
			t.expect(machine:state().phase).toBe("resolving")

			local capture = caughtCapture()
			local completion = machine:complete(1, 3500, capture)
			t.expect(completion.committed).toBe(true)
			local events = completion.events or {}
			t.expect(#events).toBe(1)
			local event = events[1]
			t.expect(event.kind).toBe("result")
			t.expect(event.outcome).toBe("caught")
			t.expect(event.token).toBe(1)
			t.expect(event.requestId).toBe("r1")
			t.expect(event.rarity).toBe("rare")
			t.expect(event.weightKg).toBe(3.5)
			t.expect(event.skinId).toBe("normal")
			t.expect(event.totalKg).toBe(12.3)

			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(2)
			t.expect(state.cooldownUntilMs).toBe(4500)
			t.expect(state.requestId).toBe(nil)
			t.expect(state.spotId).toBe(nil)
			-- El único uso del rng fue el draw de la espera, nunca el roll.
			t.expect(rngState.count).toBe(1)
		end)

		t.it("reel temprano en wait: notReady, sin cambio y 0 rolls", function()
			local machine, rngState = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			local outcome = machine:reel(100)
			t.expect(outcome.ok).toBe(false)
			t.expect(outcome.code).toBe("notReady")
			t.expect(outcome.action).toBe(nil)
			local events = outcome.events or {}
			t.expect(#events).toBe(0)
			local state = machine:state()
			t.expect(state.phase).toBe("wait")
			t.expect(state.token).toBe(1)
			t.expect(rngState.count).toBe(1)
		end)

		t.it("reel en idle o resolving: notReady sin eventos", function()
			local machine = newMachine(0.5)
			local inIdle = machine:reel(0)
			t.expect(inIdle.ok).toBe(false)
			t.expect(inIdle.code).toBe("notReady")
			t.expect(#(inIdle.events or {})).toBe(0)

			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			local inResolving = machine:reel(3001)
			t.expect(inResolving.ok).toBe(false)
			t.expect(inResolving.code).toBe("notReady")
			t.expect(#(inResolving.events or {})).toBe(0)
			t.expect(machine:state().phase).toBe("resolving")
		end)

		t.it("bite vencida por advance: escaped, idle + cooldown y 0 rolls", function()
			local machine, rngState = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500) -- biteDeadline = 4500
			local event = machine:advance(4501)
			t.expect(event ~= nil).toBe(true)
			t.expect(event.kind).toBe("escaped")
			t.expect(event.token).toBe(1)
			t.expect(event.requestId).toBe("r1")
			t.expect(event.spotId).toBe("spot_0")
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(2)
			t.expect(state.cooldownUntilMs).toBe(5501)
			t.expect(rngState.count).toBe(1)
			-- Ya en idle: advance no emite nada más.
			t.expect(machine:advance(6000)).toBe(nil)
		end)

		t.it("bite vencida por reel: notReady + escaped (mismo efecto que escape)", function()
			local machine, rngState = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			local outcome = machine:reel(4501)
			t.expect(outcome.ok).toBe(false)
			t.expect(outcome.code).toBe("notReady")
			t.expect(outcome.action).toBe(nil)
			local events = outcome.events or {}
			t.expect(#events).toBe(1)
			t.expect(events[1].kind).toBe("escaped")
			t.expect(events[1].token).toBe(1)
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(2)
			t.expect(state.cooldownUntilMs).toBe(5501)
			t.expect(rngState.count).toBe(1)
		end)

		t.it("reel en el borde exacto de la ventana (now == biteDeadline) resuelve", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			local order = machine:reel(4500)
			t.expect(order.action).toBe("resolve")
			t.expect(order.token).toBe(1)
			t.expect(machine:state().phase).toBe("resolving")
		end)

		t.it("cast en wait, bite o resolving: busy sin cambio de estado", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			local inWait = machine:cast(1000, castRequest("r2", "spot_1", true))
			t.expect(inWait.ok).toBe(false)
			t.expect(inWait.code).toBe("busy")
			t.expect(machine:state().token).toBe(1)

			machine:advance(2500)
			local inBite = machine:cast(3000, castRequest("r2", "spot_1", true))
			t.expect(inBite.ok).toBe(false)
			t.expect(inBite.code).toBe("busy")
			t.expect(machine:state().phase).toBe("bite")
			t.expect(machine:state().token).toBe(1)

			machine:reel(3000)
			local inResolving = machine:cast(3001, castRequest("r2", "spot_1", true))
			t.expect(inResolving.ok).toBe(false)
			t.expect(inResolving.code).toBe("busy")
			t.expect(machine:state().phase).toBe("resolving")
			t.expect(machine:state().token).toBe(1)
		end)

		t.it("cast con ready=false: blocked, sin consumir rng ni cambiar estado", function()
			local machine, rngState = newMachine(0.5)
			local result = machine:cast(0, castRequest("r1", "spot_0", false))
			t.expect(result.ok).toBe(false)
			t.expect(result.code).toBe("blocked")
			t.expect(rngState.count).toBe(0)
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(0)
			t.expect(state.cooldownUntilMs).toBe(0)
		end)

		t.it("cast sin spotId: notAtSpot sin consumir rng", function()
			local machine, rngState = newMachine(0.5)
			local result = machine:cast(0, castRequest("r1", nil, true))
			t.expect(result.ok).toBe(false)
			t.expect(result.code).toBe("notAtSpot")
			t.expect(rngState.count).toBe(0)
			t.expect(machine:state().phase).toBe("idle")
		end)

		t.it("cast en cooldown: notReady hasta que el cooldown vence", function()
			local machine, rngState = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			machine:complete(1, 3500, caughtCapture())
			local inCooldown = machine:cast(4499, castRequest("r2", "spot_0", true))
			t.expect(inCooldown.ok).toBe(false)
			t.expect(inCooldown.code).toBe("notReady")
			t.expect(machine:state().phase).toBe("idle")
			t.expect(machine:state().token).toBe(2)
			t.expect(rngState.count).toBe(1)
			-- Justo al vencer (now == cooldownUntil) se acepta.
			local accepted = machine:cast(4500, castRequest("r2", "spot_0", true))
			t.expect(accepted.ok).toBe(true)
			t.expect(accepted.token).toBe(3)
			t.expect(machine:state().phase).toBe("wait")
		end)

		t.it("cancel en vuelo: idle, token++, state idle y cooldown intacto", function()
			local machine, rngState = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			local event = machine:cancel()
			t.expect(event ~= nil).toBe(true)
			t.expect(event.kind).toBe("state")
			t.expect(event.phase).toBe("idle")
			t.expect(event.token).toBe(2)
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(2)
			t.expect(state.cooldownUntilMs).toBe(0)
			t.expect(state.requestId).toBe(nil)
			t.expect(rngState.count).toBe(1)
			-- Sin cooldown, se puede volver a lanzar de inmediato.
			local again = machine:cast(0, castRequest("r2", "spot_0", true))
			t.expect(again.ok).toBe(true)
			t.expect(again.token).toBe(3)
		end)

		t.it("cancel en bite y en resolving también vuelve a idle", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			local biteCancel = machine:cancel()
			t.expect(biteCancel.kind).toBe("state")
			t.expect(biteCancel.phase).toBe("idle")
			t.expect(machine:state().phase).toBe("idle")

			machine:cast(3000, castRequest("r2", "spot_0", true))
			machine:advance(5500)
			machine:reel(6000)
			t.expect(machine:state().phase).toBe("resolving")
			local resolvingCancel = machine:cancel()
			t.expect(resolvingCancel.kind).toBe("state")
			t.expect(resolvingCancel.phase).toBe("idle")
			t.expect(machine:state().phase).toBe("idle")
		end)

		t.it("cancel en idle: sin eventos ni cambio de token", function()
			local machine = newMachine(0.5)
			t.expect(machine:cancel()).toBe(nil)
			t.expect(machine:state().token).toBe(0)
			t.expect(machine:state().phase).toBe("idle")
		end)

		t.it("el estado devuelto es una copia de lectura", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			local snapshot = machine:state()
			snapshot.phase = "idle"
			snapshot.token = 99
			local fresh = machine:state()
			t.expect(fresh.phase).toBe("wait")
			t.expect(fresh.token).toBe(1)
		end)
	end)

	t.describe("FishingSession (R5/R6) resultado, token y roll", function()
		t.it("complete con token viejo: committed=false, 0 eventos, 0 mutación", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			local stale = machine:complete(0, 3100, caughtCapture())
			t.expect(stale.committed).toBe(false)
			t.expect(stale.reason).toBe("stale")
			t.expect(#(stale.events or {})).toBe(0)
			local state = machine:state()
			t.expect(state.phase).toBe("resolving")
			t.expect(state.token).toBe(1)
			t.expect(state.cooldownUntilMs).toBe(0)
			-- El token actual sí completa.
			local ok = machine:complete(1, 3100, caughtCapture())
			t.expect(ok.committed).toBe(true)
			t.expect(machine:state().phase).toBe("idle")
		end)

		t.it("complete en fase que no es resolving: stale sin mutar", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			local stale = machine:complete(1, 100, caughtCapture())
			t.expect(stale.committed).toBe(false)
			t.expect(stale.reason).toBe("stale")
			t.expect(machine:state().phase).toBe("wait")
		end)

		t.it("resultado tardío de un ciclo cancelado no muta ni emite", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			machine:cancel()
			local late = machine:complete(1, 3200, caughtCapture())
			t.expect(late.committed).toBe(false)
			t.expect(late.reason).toBe("stale")
			t.expect(#(late.events or {})).toBe(0)
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.token).toBe(2)
			t.expect(state.cooldownUntilMs).toBe(0)
		end)

		t.it("miss: result miss, idle con cooldown y perfil intacto (sin extras)", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			local missCapture = { ok = true, caught = false, totalKg = 5 }
			local completion = machine:complete(1, 3100, missCapture)
			t.expect(completion.committed).toBe(true)
			local events = completion.events or {}
			t.expect(#events).toBe(1)
			local event = events[1]
			t.expect(event.kind).toBe("result")
			t.expect(event.outcome).toBe("miss")
			t.expect(event.token).toBe(1)
			t.expect(event.requestId).toBe("r1")
			t.expect(event.rarity).toBe(nil)
			t.expect(event.weightKg).toBe(nil)
			t.expect(event.skinId).toBe(nil)
			t.expect(event.totalKg).toBe(5)
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.cooldownUntilMs).toBe(4100)
		end)

		t.it("complete con capture.ok=false: error blocked, idle sin cooldown", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			local completion = machine:complete(1, 3100, { ok = false, caught = false })
			t.expect(completion.committed).toBe(true)
			local events = completion.events or {}
			t.expect(#events).toBe(1)
			local event = events[1]
			t.expect(event.kind).toBe("error")
			t.expect(event.code).toBe("blocked")
			t.expect(event.requestId).toBe("r1")
			local state = machine:state()
			t.expect(state.phase).toBe("idle")
			t.expect(state.cooldownUntilMs).toBe(0)
			-- Sin cooldown: se puede recastar en el mismo instante.
			t.expect(machine:cast(3100, castRequest("r2", "spot_0", true)).ok).toBe(true)
		end)

		t.it("R5: una sola orden resolve por ciclo (reel en resolving no repite)", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			local resolves = 0
			local first = machine:reel(3000)
			if first.action == "resolve" then
				resolves += 1
			end
			for _ = 1, 50 do
				local later = machine:reel(3001)
				if later.action == "resolve" then
					resolves += 1
				end
			end
			t.expect(resolves).toBe(1)
			machine:complete(1, 3100, caughtCapture())
			for _ = 1, 50 do
				local later = machine:reel(3200)
				if later.action == "resolve" then
					resolves += 1
				end
			end
			t.expect(resolves).toBe(1)
		end)

		t.it("R5: ni escape ni cancel producen orden resolve ni consumen rng", function()
			local machine, rngState = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			local escaped = machine:reel(4501)
			t.expect(escaped.action).toBe(nil)
			t.expect(rngState.count).toBe(1)

			machine:cast(6000, castRequest("r2", "spot_0", true))
			local order = machine:cancel()
			t.expect(order.kind).toBe("state")
			t.expect(rngState.count).toBe(2)
			-- Sólo los dos casts consumieron rng; ningún reel/escape/cancel.
			t.expect(rngState.count).toBe(2)
		end)

		t.it("R11: 100 cast en el mismo instante -> 1 aceptado, 99 rechazados, 0 rolls", function()
			local machine, rngState = newMachine(0.5)
			local accepted = 0
			local busy = 0
			local resolves = 0
			for i = 1, 100 do
				local result = machine:cast(0, castRequest("spam_" .. i, "spot_0", true))
				if result.ok then
					accepted += 1
				elseif result.code == "busy" then
					busy += 1
				end
			end
			t.expect(accepted).toBe(1)
			t.expect(busy).toBe(99)
			t.expect(rngState.count).toBe(1)
			t.expect(machine:state().phase).toBe("wait")
			for _ = 1, 100 do
				local outcome = machine:reel(0)
				if outcome.action == "resolve" then
					resolves += 1
				end
			end
			t.expect(resolves).toBe(0)
		end)

		t.it("R11: 100 reel en bite -> 1 resolve y 99 notReady", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			local resolves = 0
			local rejected = 0
			for _ = 1, 100 do
				local outcome = machine:reel(3000)
				if outcome.action == "resolve" then
					resolves += 1
				elseif outcome.code == "notReady" then
					rejected += 1
				end
			end
			t.expect(resolves).toBe(1)
			t.expect(rejected).toBe(99)
		end)

		t.it("R11: 100 cast en cooldown -> todos rechazados hasta que vence", function()
			local machine = newMachine(0.5)
			machine:cast(0, castRequest("r1", "spot_0", true))
			machine:advance(2500)
			machine:reel(3000)
			machine:complete(1, 3500, caughtCapture())
			local rejected = 0
			for i = 1, 100 do
				local result = machine:cast(4000, castRequest("spam_" .. i, "spot_0", true))
				if not result.ok and result.code == "notReady" then
					rejected += 1
				end
			end
			t.expect(rejected).toBe(100)
			t.expect(machine:state().phase).toBe("idle")
			local accepted = machine:cast(4500, castRequest("r2", "spot_0", true))
			t.expect(accepted.ok).toBe(true)
		end)

		t.it("R6: cast bloqueado no captura; al recuperarse la sesión se acepta", function()
			local machine, rngState = newMachine(0.5)
			for i = 1, 50 do
				local blocked = machine:cast(0, castRequest("b_" .. i, "spot_0", false))
				t.expect(blocked.ok).toBe(false)
				t.expect(blocked.code).toBe("blocked")
			end
			t.expect(rngState.count).toBe(0)
			t.expect(machine:state().phase).toBe("idle")
			local ok = machine:cast(0, castRequest("r1", "spot_0", true))
			t.expect(ok.ok).toBe(true)
			t.expect(machine:state().phase).toBe("wait")
		end)
	end)

	return results
end

return { run = run }
