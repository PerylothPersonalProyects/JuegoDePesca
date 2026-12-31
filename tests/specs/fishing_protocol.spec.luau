--!strict
-- Spec de FishingProtocol (R9/R10/R11): allowlists, parseRequest, builders de facts y
-- composición falsa de capas (rate -> forma -> allowlist -> estado) con reloj inyectado (V0).
local Harness = require("../lib/harness")
local FishingConfig = require("../../src/ReplicatedStorage/Shared/FishingConfig")
local FishingProtocol = require("../../src/ServerStorage/Fishing/Core/FishingProtocol")
local RateBudget = require("../../src/ServerStorage/Fishing/Core/RateBudget")
local FishingSession = require("../../src/ServerStorage/Fishing/Core/FishingSession")

local function allTrue(map: any): boolean
	for _, value in map do
		if value ~= true then
			return false
		end
	end
	return true
end

local function keyCount(map: any): number
	local count = 0
	for _ in map do
		count += 1
	end
	return count
end

local function hasOnlyKeys(map: any, allowed: { [string]: boolean }): boolean
	for key in map do
		if allowed[key] ~= true then
			return false
		end
	end
	return true
end

-- Pipeline falso de las 4 capas: budget -> parseRequest -> máquina (cast/reel -> resolve).
local function makePipeline(): any
	local budget = RateBudget.new(FishingConfig.Rate)
	local machine = FishingSession.new({
		config = FishingConfig,
		rng = function()
			return 0.5
		end,
	})
	local counters = { rolls = 0, errors = 0 }
	local function handle(raw: any, nowMs: number): string
		if not budget:take(1, nowMs) then
			counters.errors += 1
			return "rateLimited"
		end
		local parsed = FishingProtocol.parseRequest(raw)
		if not parsed.ok then
			counters.errors += 1
			return "invalid"
		end
		if parsed.action == "cast" then
			local result = machine:cast(nowMs, {
				requestId = parsed.requestId,
				spotId = "spot_0",
				ready = true,
			})
			if result.ok then
				return "accepted"
			end
			counters.errors += 1
			return result.code or "invalid"
		end
		local outcome = machine:reel(nowMs)
		if outcome.action == "resolve" then
			counters.rolls += 1
			machine:complete(outcome.token or 0, nowMs, {
				ok = true,
				caught = true,
				totalKg = 1,
			})
			return "resolved"
		end
		counters.errors += 1
		return outcome.code or "invalid"
	end
	return { handle = handle, machine = machine, counters = counters }
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("FishingProtocol allowlists (R9)", function()
		t.it("expone allowlists congeladas y MAX_REQUEST_ID = 32", function()
			t.expect(table.isfrozen(FishingProtocol.ACTIONS)).toBe(true)
			t.expect(table.isfrozen(FishingProtocol.ERROR_CODES)).toBe(true)
			t.expect(table.isfrozen(FishingProtocol.UPDATE_KINDS)).toBe(true)
			t.expect(table.isfrozen(FishingProtocol.RESULT_OUTCOMES)).toBe(true)
			t.expect(FishingProtocol.MAX_REQUEST_ID).toBe(32)
			t.expect(FishingProtocol.ACTIONS.cast).toBe(true)
			t.expect(FishingProtocol.ACTIONS.reel).toBe(true)
			t.expect(FishingProtocol.ACTIONS.rod).toBe(nil)
			for _, code in
				{ "blocked", "notReady", "notAtSpot", "spotBusy", "rateLimited", "invalid", "busy" }
			do
				t.expect(FishingProtocol.ERROR_CODES[code]).toBe(true)
			end
			t.expect(keyCount(FishingProtocol.ERROR_CODES)).toBe(7)
			for _, kind in { "state", "result", "error" } do
				t.expect(FishingProtocol.UPDATE_KINDS[kind]).toBe(true)
			end
			t.expect(keyCount(FishingProtocol.UPDATE_KINDS)).toBe(3)
			for _, outcome in { "caught", "miss", "escaped" } do
				t.expect(FishingProtocol.RESULT_OUTCOMES[outcome]).toBe(true)
			end
			t.expect(keyCount(FishingProtocol.RESULT_OUTCOMES)).toBe(3)
		end)
	end)

	t.describe("FishingProtocol.parseRequest (R10 capas 2-3)", function()
		t.it("acepta cast y reel con requestId válido (1..32 chars)", function()
			local cast = FishingProtocol.parseRequest({ action = "cast", requestId = "c1" })
			t.expect(cast.ok).toBe(true)
			t.expect(cast.action).toBe("cast")
			t.expect(cast.requestId).toBe("c1")
			t.expect(keyCount(cast)).toBe(3)
			local reel =
				FishingProtocol.parseRequest({ action = "reel", requestId = string.rep("a", 32) })
			t.expect(reel.ok).toBe(true)
			t.expect(reel.action).toBe("reel")
			t.expect(reel.requestId).toBe(string.rep("a", 32))
		end)

		t.it("ignora cualquier campo extra: sólo lee action y requestId", function()
			local parsed = FishingProtocol.parseRequest({
				action = "cast",
				requestId = "c17",
				totalKg = 999,
				spotId = 3,
				rarity = "epic",
				weightKg = 99,
				price = 1,
				owned = true,
			})
			t.expect(parsed.ok).toBe(true)
			t.expect(parsed.action).toBe("cast")
			t.expect(parsed.requestId).toBe("c17")
			t.expect(keyCount(parsed)).toBe(3)
			t.expect(parsed.totalKg).toBe(nil)
			t.expect(parsed.spotId).toBe(nil)
		end)

		t.it("payload basura: nil, número, string o boolean -> invalid sin lanzar", function()
			local invalids: { any } = { nil, 42, "cast", true, 0 / 0, math.huge }
			for _, raw in invalids do
				local parsed = FishingProtocol.parseRequest(raw)
				t.expect(parsed.ok).toBe(false)
				t.expect(parsed.code).toBe("invalid")
				t.expect(keyCount(parsed)).toBe(2)
			end
		end)

		t.it("action inválida o fuera de allowlist -> invalid", function()
			local actions: { any } = { nil, 1, true, {}, 0 / 0, "", "rod", "CAST", "Reel", "cast " }
			for _, action in actions do
				local parsed = FishingProtocol.parseRequest({ action = action, requestId = "r1" })
				t.expect(parsed.ok).toBe(false)
				t.expect(parsed.code).toBe("invalid")
			end
		end)

		t.it("requestId inválido: nil, no string, vacío o gigante -> invalid", function()
			local requestIds: { any } =
				{ nil, 3, {}, true, 0 / 0, "", string.rep("a", 33), string.rep("x", 500) }
			for _, requestId in requestIds do
				local parsed =
					FishingProtocol.parseRequest({ action = "cast", requestId = requestId })
				t.expect(parsed.ok).toBe(false)
				t.expect(parsed.code).toBe("invalid")
			end
		end)

		t.it("tabla con NaN/inf en campos extra no lanza y sigue siendo válida", function()
			local parsed = FishingProtocol.parseRequest({
				action = "reel",
				requestId = "r1",
				totalKg = 0 / 0,
				weightKg = math.huge,
				spotId = -math.huge,
			})
			t.expect(parsed.ok).toBe(true)
			t.expect(parsed.action).toBe("reel")
			t.expect(parsed.requestId).toBe("r1")
			t.expect(keyCount(parsed)).toBe(3)
			local nanAction = FishingProtocol.parseRequest({
				action = 0 / 0,
				requestId = "r1",
			})
			t.expect(nanAction.ok).toBe(false)
			t.expect(nanAction.code).toBe("invalid")
		end)
	end)

	t.describe("FishingProtocol builders de facts (R9 kind cerrado)", function()
		t.it("stateFact arma state con fase allowlisted y sólo campos permitidos", function()
			local wait = FishingProtocol.stateFact("wait", "r1", "spot_0")
			t.expect(wait.kind).toBe("state")
			t.expect(wait.phase).toBe("wait")
			t.expect(wait.requestId).toBe("r1")
			t.expect(wait.spotId).toBe("spot_0")
			t.expect(keyCount(wait)).toBe(4)
			t.expect(hasOnlyKeys(wait, {
				kind = true,
				phase = true,
				requestId = true,
				spotId = true,
			})).toBe(true)
			local bite = FishingProtocol.stateFact("bite", "r1", "spot_0")
			t.expect(bite.phase).toBe("bite")
			local idle = FishingProtocol.stateFact("idle")
			t.expect(idle.kind).toBe("state")
			t.expect(idle.phase).toBe("idle")
			t.expect(keyCount(idle)).toBe(2)
			for _, fact in { wait, bite, idle } do
				t.expect(FishingProtocol.UPDATE_KINDS[fact.kind]).toBe(true)
			end
		end)

		t.it("stateFact rechaza fases fuera de allowlist", function()
			for _, phase in { "resolving", "waiting", "", nil, 3 } do
				local ok = pcall(function()
					FishingProtocol.stateFact(phase :: any)
				end)
				t.expect(ok).toBe(false)
			end
		end)

		t.it("resultFact caught copia sólo rarity/weightKg/skinId/totalKg", function()
			local fact = FishingProtocol.resultFact("caught", "r1", {
				rarity = "epic",
				weightKg = 7.5,
				skinId = "normal",
				totalKg = 20.4,
				totalFish = 999,
				owned = true,
				price = 100,
			})
			t.expect(fact.kind).toBe("result")
			t.expect(fact.outcome).toBe("caught")
			t.expect(fact.requestId).toBe("r1")
			t.expect(fact.rarity).toBe("epic")
			t.expect(fact.weightKg).toBe(7.5)
			t.expect(fact.skinId).toBe("normal")
			t.expect(fact.totalKg).toBe(20.4)
			t.expect(fact.totalFish).toBe(nil)
			t.expect(fact.owned).toBe(nil)
			t.expect(fact.price).toBe(nil)
			t.expect(hasOnlyKeys(fact, {
				kind = true,
				outcome = true,
				requestId = true,
				rarity = true,
				weightKg = true,
				skinId = true,
				totalKg = true,
			})).toBe(true)
			t.expect(keyCount(fact)).toBe(7)
		end)

		t.it("resultFact miss y escaped no inventan campos de captura", function()
			local miss = FishingProtocol.resultFact("miss", "r1", { totalKg = 3 })
			t.expect(miss.outcome).toBe("miss")
			t.expect(miss.rarity).toBe(nil)
			t.expect(miss.weightKg).toBe(nil)
			t.expect(miss.skinId).toBe(nil)
			t.expect(miss.totalKg).toBe(3)
			local escaped = FishingProtocol.resultFact("escaped", "r2")
			t.expect(escaped.outcome).toBe("escaped")
			t.expect(escaped.requestId).toBe("r2")
			t.expect(keyCount(escaped)).toBe(3)
			t.expect(escaped.rarity).toBe(nil)
			t.expect(escaped.weightKg).toBe(nil)
			t.expect(escaped.totalKg).toBe(nil)
			for _, fact in { miss, escaped } do
				t.expect(FishingProtocol.UPDATE_KINDS[fact.kind]).toBe(true)
				t.expect(FishingProtocol.RESULT_OUTCOMES[fact.outcome]).toBe(true)
			end
		end)

		t.it("resultFact descarta valores no finitos o de tipo incorrecto", function()
			local fact = FishingProtocol.resultFact("caught", "r1", {
				rarity = 42,
				weightKg = 0 / 0,
				skinId = false,
				totalKg = math.huge,
			})
			t.expect(fact.kind).toBe("result")
			t.expect(fact.rarity).toBe(nil)
			t.expect(fact.weightKg).toBe(nil)
			t.expect(fact.skinId).toBe(nil)
			t.expect(fact.totalKg).toBe(nil)
			t.expect(keyCount(fact)).toBe(3)
		end)

		t.it("resultFact rechaza outcome fuera de allowlist y requestId inválido", function()
			for _, outcome in { "happy", "", nil, 7 } do
				local ok = pcall(function()
					FishingProtocol.resultFact(outcome :: any, "r1")
				end)
				t.expect(ok).toBe(false)
			end
			for _, requestId in { "", string.rep("a", 33), nil, 5 } do
				local ok = pcall(function()
					FishingProtocol.resultFact("caught", requestId :: any)
				end)
				t.expect(ok).toBe(false)
			end
		end)

		t.it("errorFact arma error con code allowlisted y requestId opcional", function()
			for code in FishingProtocol.ERROR_CODES do
				local fact = FishingProtocol.errorFact(code)
				t.expect(fact.kind).toBe("error")
				t.expect(fact.code).toBe(code)
				t.expect(keyCount(fact)).toBe(2)
				t.expect(FishingProtocol.UPDATE_KINDS[fact.kind]).toBe(true)
			end
			local withId = FishingProtocol.errorFact("notAtSpot", "r1")
			t.expect(withId.code).toBe("notAtSpot")
			t.expect(withId.requestId).toBe("r1")
			t.expect(keyCount(withId)).toBe(3)
			local droppedId = FishingProtocol.errorFact("invalid", 3 :: any)
			t.expect(droppedId.requestId).toBe(nil)
			local bad = pcall(function()
				FishingProtocol.errorFact("nope")
			end)
			t.expect(bad).toBe(false)
		end)

		t.it("todo fact emitido por los builders tiene kind del allowlist", function()
			local facts = {
				FishingProtocol.stateFact("wait", "r1", "spot_0"),
				FishingProtocol.stateFact("bite", "r1", "spot_0"),
				FishingProtocol.stateFact("idle"),
				FishingProtocol.resultFact("caught", "r1", { totalKg = 1 }),
				FishingProtocol.resultFact("miss", "r1", { totalKg = 1 }),
				FishingProtocol.resultFact("escaped", "r1"),
				FishingProtocol.errorFact("busy", "r1"),
			}
			for _, fact in facts do
				t.expect(FishingProtocol.UPDATE_KINDS[fact.kind]).toBe(true)
			end
			t.expect(allTrue(FishingProtocol.UPDATE_KINDS)).toBe(true)
		end)
	end)

	t.describe("FishingProtocol composición de capas (R10/R11)", function()
		t.it(
			"100 cast en la misma ventana: 1 aceptado, 5 busy y 94 rateLimited, 0 rolls",
			function()
				local pipeline = makePipeline()
				local tally: { [string]: number } = {}
				for i = 1, 100 do
					local result = pipeline.handle({ action = "cast", requestId = "c" .. i }, 0)
					tally[result] = (tally[result] or 0) + 1
				end
				t.expect(tally.accepted).toBe(1)
				t.expect(tally.busy).toBe(5)
				t.expect(tally.rateLimited).toBe(94)
				t.expect(pipeline.counters.rolls).toBe(0)
				t.expect(pipeline.machine:state().phase).toBe("wait")
			end
		)

		t.it("el rate va primero: con budget agotado ni el payload basura se parsea", function()
			local pipeline = makePipeline()
			for _ = 1, 6 do
				local result = pipeline.handle(nil, 0)
				t.expect(result).toBe("invalid")
			end
			t.expect(pipeline.handle(nil, 0)).toBe("rateLimited")
			t.expect(pipeline.handle({ action = "cast", requestId = "r1" }, 0)).toBe("rateLimited")
			t.expect(pipeline.machine:state().phase).toBe("idle")
			-- Pasada la ventana de recarga (1 s -> 3 tokens) vuelve a procesar.
			t.expect(pipeline.handle(nil, 1000)).toBe("invalid")
		end)

		t.it("action válida en fase inválida: error de estado y 0 rolls", function()
			local pipeline = makePipeline()
			t.expect(pipeline.handle({ action = "cast", requestId = "c1" }, 0)).toBe("accepted")
			t.expect(pipeline.handle({ action = "cast", requestId = "c2" }, 0)).toBe("busy")
			t.expect(pipeline.handle({ action = "reel", requestId = "r1" }, 0)).toBe("notReady")
			t.expect(pipeline.counters.rolls).toBe(0)
			t.expect(pipeline.machine:state().phase).toBe("wait")
		end)

		t.it("reel en bite resuelve una vez; cast en cooldown se rechaza hasta vencer", function()
			local pipeline = makePipeline()
			t.expect(pipeline.handle({ action = "cast", requestId = "c1" }, 0)).toBe("accepted")
			pipeline.machine:advance(2500)
			t.expect(pipeline.machine:state().phase).toBe("bite")
			t.expect(pipeline.handle({ action = "reel", requestId = "r1" }, 3000)).toBe("resolved")
			t.expect(pipeline.counters.rolls).toBe(1)
			t.expect(pipeline.machine:state().phase).toBe("idle")
			t.expect(pipeline.handle({ action = "cast", requestId = "c2" }, 3000)).toBe("notReady")
			t.expect(pipeline.handle({ action = "cast", requestId = "c3" }, 4000)).toBe("accepted")
		end)

		t.it("pedido con campos extra: sólo se leen action y requestId", function()
			local pipeline = makePipeline()
			local result = pipeline.handle({
				action = "cast",
				requestId = "c17",
				totalKg = 999,
				spotId = 3,
				rarity = "epic",
				weightKg = 99,
				price = 1,
				owned = true,
			}, 0)
			t.expect(result).toBe("accepted")
			local state = pipeline.machine:state()
			t.expect(state.phase).toBe("wait")
			t.expect(state.requestId).toBe("c17")
			t.expect(state.spotId).toBe("spot_0")
			t.expect(state.token).toBe(1)
			t.expect(pipeline.counters.rolls).toBe(0)
		end)
	end)

	return results
end

return { run = run }
