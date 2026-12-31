--!strict
-- Spec de SpotClaims y RateBudget (R7/R8/R10 capa 1) con reloj inyectado (V0).
local Harness = require("../lib/harness")
local FishingConfig = require("../../src/ReplicatedStorage/Shared/FishingConfig")
local SpotClaims = require("../../src/ServerStorage/Fishing/Core/SpotClaims")
local RateBudget = require("../../src/ServerStorage/Fishing/Core/RateBudget")
local FishingSession = require("../../src/ServerStorage/Fishing/Core/FishingSession")

local function newClaims(): any
	return SpotClaims.new(FishingConfig)
end

local function newBudget(capacity: number?, refillPerSecond: number?): any
	return RateBudget.new({
		capacity = capacity or FishingConfig.Rate.capacity,
		refillPerSecond = refillPerSecond or FishingConfig.Rate.refillPerSecond,
	})
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("SpotClaims (R7)", function()
		t.it("claim feliz: el spot queda a nombre del jugador", function()
			local claims = newClaims()
			local ok, code, previous = claims:claim("spot_0", 42)
			t.expect(ok).toBe(true)
			t.expect(code).toBe(nil)
			t.expect(previous).toBe(nil)
			t.expect(claims:owner("spot_0")).toBe(42)
			t.expect(claims:spotOf(42)).toBe("spot_0")
		end)

		t.it("spot ocupado: el segundo jugador recibe spotBusy y el dueño no cambia", function()
			local claims = newClaims()
			claims:claim("spot_0", 1)
			local ok, code, previous = claims:claim("spot_0", 2)
			t.expect(ok).toBe(false)
			t.expect(code).toBe("spotBusy")
			t.expect(previous).toBe(nil)
			t.expect(claims:owner("spot_0")).toBe(1)
			t.expect(claims:spotOf(2)).toBe(nil)
			t.expect(claims:spotOf(1)).toBe("spot_0")
		end)

		t.it("re-trigger idempotente: el mismo dueño sigue siendo dueño", function()
			local claims = newClaims()
			claims:claim("spot_3", 7)
			local ok, code, previous = claims:claim("spot_3", 7)
			t.expect(ok).toBe(true)
			t.expect(code).toBe(nil)
			t.expect(previous).toBe(nil)
			t.expect(claims:owner("spot_3")).toBe(7)
			t.expect(claims:spotOf(7)).toBe("spot_3")
		end)

		t.it("spot inválido o desconocido: false, invalid", function()
			local claims = newClaims()
			local invalids: { any } = { "spot_9", "spot_", "", nil, 3, "otro" }
			for _, spotId in invalids do
				local ok, code, previous = claims:claim(spotId, 1)
				t.expect(ok).toBe(false)
				t.expect(code).toBe("invalid")
				t.expect(previous).toBe(nil)
			end
			t.expect(claims:owner("spot_9")).toBe(nil)
			t.expect(claims:spotOf(1)).toBe(nil)
		end)

		t.it("un jugador tiene a lo sumo un spot: reclamar otro libera el anterior", function()
			local claims = newClaims()
			claims:claim("spot_0", 5)
			local ok, code, previous = claims:claim("spot_1", 5)
			t.expect(ok).toBe(true)
			t.expect(code).toBe(nil)
			t.expect(previous).toBe("spot_0")
			t.expect(claims:owner("spot_0")).toBe(nil)
			t.expect(claims:owner("spot_1")).toBe(5)
			t.expect(claims:spotOf(5)).toBe("spot_1")
			-- El spot liberado ya lo puede tomar otro.
			local otherOk = claims:claim("spot_0", 6)
			t.expect(otherOk).toBe(true)
			t.expect(claims:owner("spot_0")).toBe(6)
		end)

		t.it("release libera el spot y devuelve cuál era", function()
			local claims = newClaims()
			claims:claim("spot_2", 9)
			t.expect(claims:release(9)).toBe("spot_2")
			t.expect(claims:owner("spot_2")).toBe(nil)
			t.expect(claims:spotOf(9)).toBe(nil)
			t.expect(claims:release(9)).toBe(nil)
			-- Otro jugador puede tomarlo.
			t.expect((claims:claim("spot_2", 10))).toBe(true)
		end)

		t.it("releaseSpot libera por spot y devuelve el userId", function()
			local claims = newClaims()
			claims:claim("spot_4", 11)
			t.expect(claims:releaseSpot("spot_4")).toBe(11)
			t.expect(claims:owner("spot_4")).toBe(nil)
			t.expect(claims:spotOf(11)).toBe(nil)
			t.expect(claims:releaseSpot("spot_4")).toBe(nil)
			t.expect(claims:releaseSpot("spot_x")).toBe(nil)
		end)

		t.it(
			"6 jugadores ocupan los 6 spots y un 7º sobre un spot ocupado recibe spotBusy",
			function()
				local claims = newClaims()
				for i = 0, FishingConfig.Spots.count - 1 do
					local ok = claims:claim(FishingConfig.spotId(i), 100 + i)
					t.expect(ok).toBe(true)
					t.expect(claims:owner(FishingConfig.spotId(i))).toBe(100 + i)
				end
				local ok, code = claims:claim("spot_0", 999)
				t.expect(ok).toBe(false)
				t.expect(code).toBe("spotBusy")
				t.expect(claims:owner("spot_0")).toBe(100)
			end
		)
	end)

	t.describe("SpotClaims zona (R8)", function()
		t.it("isWithin usa la distancia horizontal al ancla del spot", function()
			local claims = newClaims()
			local anchor = FishingConfig.spotPosition(1)
			t.expect(claims:isWithin("spot_1", anchor)).toBe(true)
			t.expect(claims:isWithin("spot_1", { x = anchor.x + 5, y = anchor.y, z = anchor.z }))
				.toBe(true)
			t.expect(claims:isWithin("spot_1", { x = anchor.x + 5.6, y = anchor.y, z = anchor.z }))
				.toBe(false)
			t.expect(claims:isWithin("spot_1", nil)).toBe(false)
			t.expect(claims:isWithin("spot_1", { x = 0 / 0, y = 0, z = 0 })).toBe(false)
			t.expect(claims:isWithin("spot_1", { x = math.huge, y = 0, z = 0 })).toBe(false)
			t.expect(claims:isWithin("spot_9", anchor)).toBe(false)
		end)

		t.it("spot ajeno: parado en el spot de otro no habilita el cast", function()
			local claims = newClaims()
			claims:claim("spot_0", 1) -- A es dueño del spot_0
			local spotOfB = claims:spotOf(2)
			t.expect(spotOfB).toBe(nil)
			-- B está físicamente en zona del spot_0, pero sin claim no tiene spot para pescar.
			local positionOfA = FishingConfig.spotPosition(0)
			t.expect(claims:isWithin("spot_0", positionOfA)).toBe(true)
			local machine = FishingSession.new({
				config = FishingConfig,
				rng = function()
					return 0.5
				end,
			})
			local castResult = machine:cast(0, {
				requestId = "r1",
				spotId = spotOfB,
				ready = true,
			})
			t.expect(castResult.ok).toBe(false)
			t.expect(castResult.code).toBe("notAtSpot")
			-- A tampoco valida contra el spot de otro: su claim es spot_0, no spot_1.
			local anchor1 = FishingConfig.spotPosition(1)
			t.expect(claims:isWithin("spot_1", anchor1)).toBe(true)
			t.expect(claims:isWithin("spot_1", positionOfA)).toBe(false)
		end)

		t.it("fuera de zona: el spot reclamado no alcanza si el personaje se alejó", function()
			local claims = newClaims()
			claims:claim("spot_0", 1)
			local anchor = FishingConfig.spotPosition(0)
			local outside = { x = anchor.x, y = anchor.y, z = anchor.z + 10 }
			t.expect(claims:isWithin("spot_0", outside)).toBe(false)
		end)
	end)

	t.describe("RateBudget (R10 capa 1)", function()
		t.it("arranca lleno: acepta capacity y después rechaza", function()
			local budget = newBudget(6, 3)
			for _ = 1, 6 do
				t.expect(budget:take(1, 0)).toBe(true)
			end
			t.expect(budget:take(1, 0)).toBe(false)
			t.expect(budget:tokens(1, 0)).toBe(0)
		end)

		t.it("recarga proporcional al tiempo y con tope capacity", function()
			local budget = newBudget(6, 3)
			for _ = 1, 6 do
				budget:take(1, 0)
			end
			t.expect(budget:tokens(1, 1000)).toBe(3)
			t.expect(budget:tokens(1, 500)).toBe(1.5)
			t.expect(budget:take(1, 1000)).toBe(true)
			t.expect(budget:tokens(1, 1000)).toBe(2)
			-- Mucho tiempo después: tope capacity.
			t.expect(budget:tokens(1, 100000)).toBe(6)
			local fresh = newBudget(6, 3)
			for _ = 1, 6 do
				fresh:take(2, 0)
			end
			t.expect(fresh:tokens(2, 100000)).toBe(6)
		end)

		t.it("presupuesto independiente por jugador", function()
			local budget = newBudget(2, 1)
			t.expect(budget:take(1, 0)).toBe(true)
			t.expect(budget:take(1, 0)).toBe(true)
			t.expect(budget:take(1, 0)).toBe(false)
			t.expect(budget:take(2, 0)).toBe(true)
			t.expect(budget:take(2, 0)).toBe(true)
			t.expect(budget:take(2, 0)).toBe(false)
		end)

		t.it("reset deja el bucket como nuevo (lleno)", function()
			local budget = newBudget(4, 2)
			for _ = 1, 4 do
				budget:take(1, 0)
			end
			t.expect(budget:take(1, 0)).toBe(false)
			budget:reset(1)
			t.expect(budget:tokens(1, 0)).toBe(4)
			for _ = 1, 4 do
				t.expect(budget:take(1, 0)).toBe(true)
			end
			t.expect(budget:take(1, 0)).toBe(false)
		end)

		t.it("un reloj que retrocede no recarga ni rompe el bucket", function()
			local budget = newBudget(2, 1)
			budget:take(1, 5000)
			budget:take(1, 5000)
			t.expect(budget:tokens(1, 4000)).toBe(0)
			t.expect(budget:take(1, 4000)).toBe(false)
			t.expect(budget:tokens(1, 6000)).toBe(1)
		end)

		t.it("jugador desconocido: tokens devuelve capacity", function()
			local budget = newBudget(6, 3)
			t.expect(budget:tokens(77, 0)).toBe(6)
		end)
	end)

	return results
end

return { run = run }
