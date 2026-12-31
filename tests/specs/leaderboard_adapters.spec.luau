--!strict
local Harness = require("../lib/harness")
local FakeOrderedDataStore = require("../fakes/FakeOrderedDataStore")
local LeaderboardAggregate =
	require("../../src/ServerStorage/Leaderboards/Core/LeaderboardAggregate")
local MemoryLeaderboard = require("../../src/ServerStorage/Leaderboards/Adapters/MemoryLeaderboard")
local OrderedDataStoreLeaderboard =
	require("../../src/ServerStorage/Leaderboards/Adapters/OrderedDataStoreLeaderboard")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("MemoryLeaderboard", function()
		t.it("refleja la captura sin esperar flush", function()
			local board = MemoryLeaderboard.new({ aggregate = LeaderboardAggregate })
			board.update(1, "Ana", 5)
			local top = board.top(10)
			t.expect(#top).toBe(1)
			t.expect(top[1].userId).toBe(1)
			t.expect(top[1].name).toBe("Ana")
			t.expect(top[1].kg).toBe(5)
		end)

		t.it("ordena por kg descendente y desempata por userId ascendente", function()
			local board = MemoryLeaderboard.new({ aggregate = LeaderboardAggregate })
			board.update(30, "C", 5)
			board.update(10, "A", 5)
			board.update(20, "B", 8)
			local top = board.top(10)
			t.expect(top[1].userId).toBe(20)
			t.expect(top[2].userId).toBe(10)
			t.expect(top[3].userId).toBe(30)
		end)

		t.it("saca al jugador que se va del server", function()
			local board = MemoryLeaderboard.new({ aggregate = LeaderboardAggregate })
			board.update(1, "Ana", 5)
			board.update(2, "Beto", 3)
			board.remove(1)
			local top = board.top(10)
			t.expect(#top).toBe(1)
			t.expect(top[1].userId).toBe(2)
		end)
	end)

	t.describe("OrderedDataStoreLeaderboard", function()
		local function newGlobal(minInterval: number?)
			local fake = FakeOrderedDataStore.new()
			local clock = 1000
			local board = OrderedDataStoreLeaderboard.new({
				orderedDataStore = fake,
				aggregate = LeaderboardAggregate,
				now = function()
					return clock
				end,
				minIntervalSeconds = minInterval,
			})
			local function advance(seconds: number)
				clock += seconds
			end
			return board, fake, advance
		end

		t.it("escribe exactamente 1 vez por flush con el total en centi-kg", function()
			local board, fake = newGlobal()
			local result = board.flush({ { userId = 1, kg = 3.5 } })
			t.expect(result.written).toBe(1)
			t.expect(fake:getWriteCount()).toBe(1)
			-- 3 capturas coalescidas ya llegan como un único total por jugador.
			t.expect(fake:getWrites()[1].key).toBe("Player_1")
			t.expect(fake:getWrites()[1].value).toBe(350)
		end)

		t.it("no reescribe si el kg no cambió", function()
			local board, fake, advance = newGlobal()
			board.flush({ { userId = 1, kg = 3.5 } })
			advance(500)
			local second = board.flush({ { userId = 1, kg = 3.5 } })
			t.expect(second.written).toBe(0)
			t.expect(second.skipped).toBe(1)
			t.expect(second.retryIds[1]).toBe(nil)
			t.expect(fake:getWriteCount()).toBe(1)
		end)

		t.it("no escribe kg = 0", function()
			local board, fake = newGlobal()
			local result = board.flush({ { userId = 1, kg = 0 } })
			t.expect(result.written).toBe(0)
			t.expect(result.retryIds[1]).toBe(nil)
			t.expect(fake:getWriteCount()).toBe(0)
		end)

		t.it("dedupe dentro del flush: 1 write por jugador con el máximo", function()
			local board, fake = newGlobal()
			local result = board.flush({
				{ userId = 1, kg = 2 },
				{ userId = 1, kg = 5 },
				{ userId = 2, kg = 1.5 },
			})
			t.expect(result.written).toBe(2)
			t.expect(fake:getWriteCount("Player_1")).toBe(1)
			t.expect(fake:getStored("Player_1")).toBe(500)
			t.expect(fake:getStored("Player_2")).toBe(150)
		end)

		t.it("respeta la ventana mínima por jugador", function()
			local board, fake, advance = newGlobal(120)
			board.flush({ { userId = 1, kg = 3.5 } })
			advance(10)
			local throttled = board.flush({ { userId = 1, kg = 4 } })
			t.expect(throttled.written).toBe(0)
			t.expect(throttled.skipped).toBe(1)
			t.expect(throttled.retryIds[1]).toBe(true)
			t.expect(fake:getStored("Player_1")).toBe(350)
			advance(111)
			local released = board.flush({ { userId = 1, kg = 4 } })
			t.expect(released.written).toBe(1)
			t.expect(released.retryIds[1]).toBe(nil)
			t.expect(fake:getStored("Player_1")).toBe(400)
		end)

		t.it(
			"pcall aislado: fallo de una key no corta al resto y reintenta la próxima ventana",
			function()
				local board, fake, advance = newGlobal()
				fake:setFailKey("Player_1", "throttled")
				local result = board.flush({
					{ userId = 1, kg = 3.5 },
					{ userId = 2, kg = 2 },
				})
				t.expect(result.failed).toBe(1)
				t.expect(result.written).toBe(1)
				t.expect(#result.errors).toBe(1)
				t.expect(result.retryIds[1]).toBe(true)
				t.expect(result.retryIds[2]).toBe(nil)
				t.expect(fake:getStored("Player_2")).toBe(200)
				t.expect(fake:getStored("Player_1")).toBe(nil)

				fake:setFailKey("Player_1", nil)
				advance(130)
				local retry = board.flush({ { userId = 1, kg = 3.5 } })
				t.expect(retry.written).toBe(1)
				t.expect(retry.retryIds[1]).toBe(nil)
				t.expect(fake:getStored("Player_1")).toBe(350)
			end
		)

		t.it("lee el top descendente convirtiendo centi-kg de vuelta (3.5 sobre 3.4)", function()
			local board, fake = newGlobal()
			fake:setRaw("Player_1", 350)
			fake:setRaw("Player_2", 340)
			fake:setRaw("Player_3", 100)
			local entries, err = board.getTop(10)
			t.expect(err).toBe(nil)
			t.expect(#entries).toBe(3)
			t.expect(entries[1].userId).toBe(1)
			t.expect(entries[1].kg).toBe(3.5)
			t.expect(entries[2].userId).toBe(2)
			t.expect(entries[2].kg).toBe(3.4)
			t.expect(entries[3].kg).toBe(1)
			local requests = fake:getSortedRequests()
			t.expect(requests[1].ascending).toBe(false)
			t.expect(requests[1].pageSize).toBe(10)
		end)

		t.it("getTop devuelve vacío si el OrderedDataStore falla", function()
			local board, fake = newGlobal()
			fake:setFailSorted("unavailable")
			local entries, err = board.getTop(10)
			t.expect(entries).toEqual({})
			t.expect(err ~= nil).toBe(true)
		end)
	end)

	return results
end

return { run = run }
