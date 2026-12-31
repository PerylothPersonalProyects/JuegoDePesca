--!strict
local Harness = require("../lib/harness")
local LeaderboardAggregate =
	require("../../src/ServerStorage/Leaderboards/Core/LeaderboardAggregate")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("LeaderboardAggregate.top", function()
		t.it("ordena por kg descendente y desempata por userId ascendente", function()
			local entries = {
				{ userId = 30, kg = 5, name = "C" },
				{ userId = 10, kg = 5, name = "A" },
				{ userId = 20, kg = 7.5, name = "B" },
			}
			local ranked = LeaderboardAggregate.top(entries, 10)
			t.expect(#ranked).toBe(3)
			t.expect(ranked[1].userId).toBe(20)
			t.expect(ranked[2].userId).toBe(10)
			t.expect(ranked[3].userId).toBe(30)
		end)

		t.it("deduplica por userId conservando el máximo kg", function()
			local entries = {
				{ userId = 1, kg = 5 },
				{ userId = 1, kg = 7 },
				{ userId = 1, kg = 6 },
				{ userId = 2, kg = 6.5 },
			}
			local ranked = LeaderboardAggregate.top(entries, 10)
			t.expect(#ranked).toBe(2)
			t.expect(ranked[1]).toEqual({ userId = 1, kg = 7 })
			t.expect(ranked[2]).toEqual({ userId = 2, kg = 6.5 })
		end)

		t.it("respeta el limite y devuelve vacio con limite no positivo", function()
			local entries = {
				{ userId = 1, kg = 1 },
				{ userId = 2, kg = 3 },
				{ userId = 3, kg = 2 },
			}
			local topTwo = LeaderboardAggregate.top(entries, 2)
			t.expect(#topTwo).toBe(2)
			t.expect(topTwo[1].userId).toBe(2)
			t.expect(topTwo[2].userId).toBe(3)
			t.expect(LeaderboardAggregate.top(entries, 0)).toEqual({})
			t.expect(#LeaderboardAggregate.top(entries, nil)).toBe(3)
		end)

		t.it("no muta la entrada", function()
			local entries = {
				{ userId = 2, kg = 1 },
				{ userId = 1, kg = 3 },
			}
			LeaderboardAggregate.top(entries, 10)
			t.expect(entries[1].userId).toBe(2)
			t.expect(entries[2].userId).toBe(1)
		end)
	end)

	t.describe("LeaderboardAggregate centi-kg", function()
		t.it("convierte kilos a entero centi-kg preservando el orden sub-kilo", function()
			t.expect(LeaderboardAggregate.toOrderedValue(3.5)).toBe(350)
			t.expect(LeaderboardAggregate.toOrderedValue(3.4)).toBe(340)
			t.expect(
				LeaderboardAggregate.toOrderedValue(3.5) > LeaderboardAggregate.toOrderedValue(3.4)
			)
				.toBe(true)
			t.expect(LeaderboardAggregate.toOrderedValue(0.129)).toBe(12)
			t.expect(LeaderboardAggregate.toOrderedValue(0)).toBe(0)
			t.expect(LeaderboardAggregate.toOrderedValue(-5)).toBe(0)
		end)

		t.it("convierte de vuelta a kilos", function()
			t.expect(LeaderboardAggregate.fromOrderedValue(350)).toBe(3.5)
			t.expect(LeaderboardAggregate.fromOrderedValue(340)).toBe(3.4)
			t.expect(LeaderboardAggregate.fromOrderedValue(0)).toBe(0)
			t.expect(LeaderboardAggregate.fromOrderedValue(-1)).toBe(0)
		end)

		t.it("hace roundtrip de kilos con dos decimales", function()
			for _, kg in { 0.5, 1.25, 2.75, 3.5, 3.4, 9.99, 10 } do
				local value = LeaderboardAggregate.toOrderedValue(kg)
				t.expect(math.floor(value) == value).toBe(true)
				t.expect(LeaderboardAggregate.fromOrderedValue(value)).toBe(kg)
			end
		end)
	end)

	return results
end

return { run = run }
