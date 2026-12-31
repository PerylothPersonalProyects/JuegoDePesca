--!strict
local Harness = require("../lib/harness")
local FakeDataStore = require("../fakes/FakeDataStore")
local FakeOrderedDataStore = require("../fakes/FakeOrderedDataStore")
local FakePassClient = require("../fakes/FakePassClient")
local RecordingAnalytics = require("../fakes/RecordingAnalytics")
local FishingRules = require("../../src/ServerStorage/Fishing/Core/FishingRules")
local FishingFlow = require("../../src/ServerStorage/Fishing/Core/FishingFlow")
local ProfileSchema = require("../../src/ServerStorage/Profiles/Core/ProfileSchema")
local ProfilePolicy = require("../../src/ServerStorage/Profiles/Core/ProfilePolicy")
local PassLookup = require("../../src/ServerStorage/Passes/Core/PassLookup")
local AnalyticsPlan = require("../../src/ServerStorage/Analytics/Core/AnalyticsPlan")
local LeaderboardAggregate =
	require("../../src/ServerStorage/Leaderboards/Core/LeaderboardAggregate")
local DataStoreProfileStore =
	require("../../src/ServerStorage/Profiles/Adapters/DataStoreProfileStore")
local MemoryLeaderboard = require("../../src/ServerStorage/Leaderboards/Adapters/MemoryLeaderboard")
local OrderedDataStoreLeaderboard =
	require("../../src/ServerStorage/Leaderboards/Adapters/OrderedDataStoreLeaderboard")
local SkinCatalog = require("../../src/ReplicatedStorage/Shared/Passes/SkinCatalog")

local SKIN_NORMAL = SkinCatalog.skins[1]
local SKIN_RARE = SkinCatalog.skins[2]
local SKIN_EPIC = SkinCatalog.skins[3]

local PERMANENT = { Owned = true, Active = true }
local FREE_TRIAL = { Owned = false, Active = true }
local REVOKED = { Owned = false, Active = false }

-- Secuencia: primer valor picada, segundo rareza, tercero peso.
local EPIC_MID = { 0.9, 0.9, 0.5 } -- épica 7.5 kg
local MISS = { 0.1, 0.5, 0.5 }
local RARE_35 = { 0.9, 0.7, 0.4 } -- raro 3.5 kg
local RARE_34 = { 0.9, 0.7, 0.36 } -- raro 3.4 kg

local function sequenceRng(values: { number }): () -> number
	local index = 0
	return function()
		index += 1
		local value = values[index]
		if value == nil then
			return values[#values]
		end
		return value
	end
end

local function newHarness()
	local service = FakeDataStore.newService()
	local profileStore = DataStoreProfileStore.new({
		dataStoreService = service,
		schema = ProfileSchema,
		policy = ProfilePolicy,
	})
	local dataStore = service:GetDataStore("PlayerProfiles")
	local memory = MemoryLeaderboard.new({ aggregate = LeaderboardAggregate })
	local passClient = FakePassClient.new()
	local analytics = RecordingAnalytics.new()
	local globalFake = FakeOrderedDataStore.new()
	local clock = 1000
	local global = OrderedDataStoreLeaderboard.new({
		orderedDataStore = globalFake,
		aggregate = LeaderboardAggregate,
		now = function()
			return clock
		end,
	})
	local rngImpl: () -> number = function()
		return 0.9
	end
	local flow = FishingFlow.new({
		rules = FishingRules,
		schema = ProfileSchema,
		policy = ProfilePolicy,
		passLookup = PassLookup,
		analyticsPlan = AnalyticsPlan,
		catalog = SkinCatalog,
		profileStore = profileStore,
		leaderboard = memory,
		passClient = passClient,
		sink = analytics,
		rng = function()
			return rngImpl()
		end,
	})

	local harnessState: any = {
		flow = flow,
		dataStore = dataStore,
		memory = memory,
		passClient = passClient,
		analytics = analytics,
		global = global,
		globalFake = globalFake,
		setRng = function(values: { number })
			rngImpl = sequenceRng(values)
		end,
		advance = function(seconds: number)
			clock += seconds
		end,
	}
	return harnessState
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("FishingFlow.join", function()
		t.it("jugador nuevo arranca con perfil default v1 y ranking local en 0", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 1, Name = "Ana" })
			t.expect(session.blocked).toBe(false)
			t.expect(session.profile).toEqual(ProfileSchema.default())
			local top = h.memory.top(10)
			t.expect(#top).toBe(1)
			t.expect(top[1].kg).toBe(0)
		end)

		t.it("load fallido bloquea la sesión: no muta, no guarda, no emite", function()
			local h = newHarness()
			h.dataStore:setFailGet("datastore 503")
			local session = h.flow.join({ UserId = 2, Name = "Beto" })
			t.expect(session.blocked).toBe(true)
			t.expect(session.blockReason ~= nil).toBe(true)

			h.setRng(EPIC_MID)
			local cast = h.flow.castLine(session)
			t.expect(cast.ok).toBe(false)
			t.expect(cast.caught).toBe(false)
			t.expect(session.profile.totalKg).toBe(0)
			t.expect(h.analytics.countByName("fish_caught")).toBe(0)
			t.expect(#h.memory.top(10)).toBe(0)

			local flushed = h.flow.flush(session)
			t.expect(flushed.saved).toBe(false)
			t.expect(h.dataStore:getUpdateCount()).toBe(0)
		end)
	end)

	t.describe("FishingFlow.castLine", function()
		t.it("miss no muta perfil, no emite eventos y el flush no escribe", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 3, Name = "Caro" })
			h.setRng(MISS)
			local cast = h.flow.castLine(session)
			t.expect(cast.ok).toBe(true)
			t.expect(cast.caught).toBe(false)
			t.expect(session.profile.totalKg).toBe(0)
			t.expect(h.analytics.countByName("fish_caught")).toBe(0)
			local flushed = h.flow.flush(session)
			t.expect(flushed.skipped).toBe(true)
			t.expect(h.dataStore:getUpdateCount()).toBe(0)
		end)

		t.it("captura aplica perfil, ranking local y evento; flush coalesce en 1 write", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 4, Name = "Dani" })
			h.setRng(EPIC_MID)
			for _ = 1, 3 do
				h.setRng(EPIC_MID)
				local cast = h.flow.castLine(session)
				t.expect(cast.ok).toBe(true)
				t.expect(cast.caught).toBe(true)
				t.expect(cast.rarity).toBe("epic")
				t.expect(cast.weightKg).toBe(7.5)
			end

			-- Ranking local refleja la captura antes de cualquier flush.
			local top = h.memory.top(10)
			t.expect(top[1].userId).toBe(4)
			t.expect(top[1].kg).toBe(22.5)
			t.expect(h.dataStore:getUpdateCount()).toBe(0)
			t.expect(h.analytics.countByName("fish_caught")).toBe(3)
			local events = h.analytics.getEvents()
			t.expect(events[1].fields.rarity).toBe("epic")
			t.expect(events[1].fields.weightKg).toBe(7.5)

			local flushed = h.flow.flush(session)
			t.expect(flushed.saved).toBe(true)
			t.expect(flushed.skipped).toBe(false)
			t.expect(h.dataStore:getUpdateCount("Player_4")).toBe(1)
			local stored = h.dataStore:getStored("Player_4")
			t.expect(stored.totalKg).toBe(22.5)
			t.expect(stored.totalFish).toBe(3)
			t.expect(stored.fishByRarity.epic).toBe(3)

			local second = h.flow.flush(session)
			t.expect(second.skipped).toBe(true)
			t.expect(h.dataStore:getUpdateCount("Player_4")).toBe(1)
		end)

		t.it("cache miente: no aplica la skin y reconcilia la cache", function()
			local h = newHarness()
			h.dataStore:setRaw("Player_10", {
				version = 1,
				totalKg = 0,
				totalFish = 0,
				fishByRarity = { normal = 0, rare = 0, epic = 0 },
				ownedSkins = { [SKIN_EPIC.id] = true },
			})
			-- El vivo dice que no la posee (ni revocada ni trial).
			h.passClient.setOwnership(10, SKIN_EPIC.passId, REVOKED)
			local session = h.flow.join({ UserId = 10, Name = "Eva" })
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(nil)

			h.setRng(EPIC_MID)
			local cast = h.flow.castLine(session)
			t.expect(cast.caught).toBe(true)
			t.expect(cast.skinId).toBe(nil)
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(nil)

			t.expect(h.flow.flush(session).saved).toBe(true)
			local stored = h.dataStore:getStored("Player_10")
			t.expect(stored.ownedSkins[SKIN_EPIC.id]).toBe(nil)
			t.expect(stored.totalKg).toBe(7.5)
		end)

		t.it("cache vacía + vivo poseído: aplica la skin e incorpora la cache", function()
			local h = newHarness()
			h.passClient.setOwnership(11, SKIN_EPIC.passId, PERMANENT)
			local session = h.flow.join({ UserId = 11, Name = "Fer" })
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(true)

			h.setRng(EPIC_MID)
			local cast = h.flow.castLine(session)
			t.expect(cast.skinId).toBe(SKIN_EPIC.id)
			t.expect(h.flow.flush(session).saved).toBe(true)
			local stored = h.dataStore:getStored("Player_11")
			t.expect(stored.ownedSkins[SKIN_EPIC.id]).toBe(true)
		end)

		t.it("sink caído: la captura y el guardado siguen OK", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 12, Name = "Gabi" })
			h.analytics.setFail(true)
			h.setRng(EPIC_MID)
			local cast = h.flow.castLine(session)
			t.expect(cast.ok).toBe(true)
			t.expect(cast.caught).toBe(true)
			t.expect(session.profile.totalKg).toBe(7.5)
			local flushed = h.flow.flush(session)
			t.expect(flushed.saved).toBe(true)
			t.expect(h.dataStore:getStored("Player_12").totalKg).toBe(7.5)
		end)

		t.it("flush fallido conserva lo pendiente y reintenta", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 13, Name = "Hugo" })
			h.setRng(EPIC_MID)
			h.flow.castLine(session)
			h.dataStore:setFailUpdate("throttled")
			t.expect(h.flow.flush(session).saved).toBe(false)
			t.expect(h.dataStore:getStored("Player_13")).toBe(nil)

			h.dataStore:setFailUpdate(nil)
			t.expect(h.flow.flush(session).saved).toBe(true)
			t.expect(h.dataStore:getStored("Player_13").totalKg).toBe(7.5)
		end)
	end)

	t.describe("FishingFlow.finishPrompt", function()
		t.it("compra confirmada: re-verifica en vivo, actualiza cache y emite 1 vez", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 20, Name = "Ines" })
			h.passClient.setOwnership(20, SKIN_EPIC.passId, PERMANENT)

			local result = h.flow.finishPrompt(session, SKIN_EPIC.passId, true)
			t.expect(result.ok).toBe(true)
			t.expect(result.enabled).toBe(true)
			t.expect(result.permanent).toBe(true)
			t.expect(result.skinId).toBe(SKIN_EPIC.id)
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(true)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(1)

			-- Repetir el finish no duplica pass_purchased.
			h.flow.finishPrompt(session, SKIN_EPIC.passId, true)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(1)

			-- La próxima captura del pez aplica la skin y la cache se persiste.
			h.setRng(EPIC_MID)
			local cast = h.flow.castLine(session)
			t.expect(cast.skinId).toBe(SKIN_EPIC.id)
			t.expect(h.flow.flush(session).saved).toBe(true)
			local stored = h.dataStore:getStored("Player_20")
			t.expect(stored.ownedSkins[SKIN_EPIC.id]).toBe(true)
		end)

		t.it(
			"flag mentiroso: wasPurchased=true sin ownership vivo no habilita ni cachea",
			function()
				local h = newHarness()
				local session = h.flow.join({ UserId = 21, Name = "Juan" })
				h.passClient.setOwnership(21, SKIN_RARE.passId, REVOKED)

				local result = h.flow.finishPrompt(session, SKIN_RARE.passId, true)
				t.expect(result.ok).toBe(true)
				t.expect(result.enabled).toBe(false)
				t.expect(result.reason).toBe("not_owned")
				t.expect(session.profile.ownedSkins[SKIN_RARE.id]).toBe(nil)
				t.expect(h.analytics.countByName("pass_purchased")).toBe(0)

				h.setRng(RARE_35)
				local cast = h.flow.castLine(session)
				t.expect(cast.skinId).toBe(nil)
				t.expect(h.flow.flush(session).saved).toBe(true)
				t.expect(h.dataStore:getStored("Player_21").ownedSkins[SKIN_RARE.id]).toBe(nil)
			end
		)

		t.it("free trial: acceso runtime, sin cache persistida ni pass_purchased", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 22, Name = "Kari" })
			h.passClient.setOwnership(22, SKIN_EPIC.passId, FREE_TRIAL)

			local result = h.flow.finishPrompt(session, SKIN_EPIC.passId, true)
			t.expect(result.enabled).toBe(true)
			t.expect(result.temporary).toBe(true)
			t.expect(result.permanent).toBe(false)
			t.expect(result.skinId).toBe(SKIN_EPIC.id)
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(nil)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(0)

			h.setRng(EPIC_MID)
			local cast = h.flow.castLine(session)
			t.expect(cast.skinId).toBe(SKIN_EPIC.id)
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(nil)

			t.expect(h.flow.flush(session).saved).toBe(true)
			local stored = h.dataStore:getStored("Player_22")
			t.expect(stored.totalKg).toBe(7.5)
			t.expect(stored.ownedSkins[SKIN_EPIC.id]).toBe(nil)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(0)
		end)

		t.it(
			"trial con EndTime futuro da acceso temporal runtime sin persistir ni emitir",
			function()
				local h = newHarness()
				local session = h.flow.join({ UserId = 23, Name = "Luz" })
				h.passClient.setOwnership(23, SKIN_NORMAL.passId, {
					Owned = false,
					Active = true,
					EndTime = 1700000000,
				})
				local result = h.flow.finishPrompt(session, SKIN_NORMAL.passId, true)
				t.expect(result.enabled).toBe(true)
				t.expect(result.temporary).toBe(true)
				t.expect(result.permanent).toBe(false)
				t.expect(session.profile.ownedSkins[SKIN_NORMAL.id]).toBe(nil)
				t.expect(h.analytics.countByName("pass_purchased")).toBe(0)
			end
		)

		t.it("trial expirado (Active=false) no habilita ni cachea", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 26, Name = "Oli" })
			h.passClient.setOwnership(26, SKIN_NORMAL.passId, {
				Owned = false,
				Active = false,
				EndTime = 1700000000,
			})
			local result = h.flow.finishPrompt(session, SKIN_NORMAL.passId, true)
			t.expect(result.enabled).toBe(false)
			t.expect(result.reason).toBe("not_owned")
			t.expect(session.profile.ownedSkins[SKIN_NORMAL.id]).toBe(nil)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(0)
		end)

		t.it("pase inactivo (Owned=true pero Active=false) no habilita ni cachea", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 27, Name = "Paz" })
			h.passClient.setOwnership(27, SKIN_NORMAL.passId, {
				Owned = true,
				Active = false,
				EndTime = nil,
			})
			local result = h.flow.finishPrompt(session, SKIN_NORMAL.passId, true)
			t.expect(result.enabled).toBe(false)
			t.expect(result.permanent).toBe(false)
			t.expect(result.temporary).toBe(false)
			t.expect(session.profile.ownedSkins[SKIN_NORMAL.id]).toBe(nil)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(0)
			h.setRng({ 0.9, 0.1, 0.5 })
			local cast = h.flow.castLine(session)
			t.expect(cast.caught).toBe(true)
			t.expect(cast.skinId).toBe(nil)
		end)

		t.it("ownership preexistente al join no emite pass_purchased", function()
			local h = newHarness()
			h.passClient.setOwnership(24, SKIN_EPIC.passId, PERMANENT)
			local session = h.flow.join({ UserId = 24, Name = "Mara" })
			t.expect(session.profile.ownedSkins[SKIN_EPIC.id]).toBe(true)

			local result = h.flow.finishPrompt(session, SKIN_EPIC.passId, true)
			t.expect(result.enabled).toBe(true)
			t.expect(h.analytics.countByName("pass_purchased")).toBe(0)
		end)

		t.it("sink caído no afecta la habilitación de la compra", function()
			local h = newHarness()
			local session = h.flow.join({ UserId = 25, Name = "Nico" })
			h.passClient.setOwnership(25, SKIN_RARE.passId, PERMANENT)
			h.analytics.setFail(true)
			local result = h.flow.finishPrompt(session, SKIN_RARE.passId, true)
			t.expect(result.enabled).toBe(true)
			t.expect(result.permanent).toBe(true)
			t.expect(session.profile.ownedSkins[SKIN_RARE.id]).toBe(true)
			t.expect(h.flow.flush(session).saved).toBe(true)
		end)
	end)

	t.describe("FishingFlow + leaderboard global en flush", function()
		t.it("0 writes por captura, 1 write en flush y lectura 3.5 sobre 3.4", function()
			local h = newHarness()
			local ana = h.flow.join({ UserId = 30, Name = "Ana" })
			local beto = h.flow.join({ UserId = 31, Name = "Beto" })

			h.setRng(RARE_35)
			h.flow.castLine(ana)
			h.setRng(RARE_34)
			h.flow.castLine(beto)
			t.expect(h.globalFake:getWriteCount()).toBe(0)

			t.expect(h.flow.flush(ana).saved).toBe(true)
			t.expect(h.flow.flush(beto).saved).toBe(true)
			local flushResult = h.global.flush({
				{ userId = ana.userId, kg = ana.profile.totalKg },
				{ userId = beto.userId, kg = beto.profile.totalKg },
			})
			t.expect(flushResult.written).toBe(2)
			t.expect(h.globalFake:getWriteCount()).toBe(2)
			t.expect(h.globalFake:getStored("Player_30")).toBe(350)
			t.expect(h.globalFake:getStored("Player_31")).toBe(340)

			-- Segundo flush sin cambios => skipped, no se encola ni escribe.
			t.expect(h.flow.flush(ana).skipped).toBe(true)
			t.expect(h.globalFake:getWriteCount()).toBe(2)

			local top = h.global.getTop(10)
			t.expect(#top).toBe(2)
			t.expect(top[1].userId).toBe(30)
			t.expect(top[1].kg).toBe(3.5)
			t.expect(top[2].userId).toBe(31)
			t.expect(top[2].kg).toBe(3.4)
		end)
	end)

	return results
end

return { run = run }
