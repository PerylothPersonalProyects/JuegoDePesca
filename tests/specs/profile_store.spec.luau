--!strict
local Harness = require("../lib/harness")
local FakeDataStore = require("../fakes/FakeDataStore")
local ProfileSchema = require("../../src/ServerStorage/Profiles/Core/ProfileSchema")
local ProfilePolicy = require("../../src/ServerStorage/Profiles/Core/ProfilePolicy")
local DataStoreProfileStore =
	require("../../src/ServerStorage/Profiles/Adapters/DataStoreProfileStore")

local function newStore(initial: { [string]: any }?)
	local service = FakeDataStore.newService()
	local store = DataStoreProfileStore.new({
		dataStoreService = service,
		schema = ProfileSchema,
		policy = ProfilePolicy,
	})
	local dataStore = service.stores["PlayerProfiles"]
	if dataStore == nil then
		-- Forzar la creación vía el adaptador (new ya pidió el DataStore).
		dataStore = service:GetDataStore("PlayerProfiles")
	end
	if initial ~= nil then
		for key, value in initial do
			dataStore:setRaw(key, value)
		end
	end
	return store, dataStore
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("DataStoreProfileStore.load", function()
		t.it("lectura fallida deja la sesión en error y no escribe", function()
			local store, dataStore = newStore()
			dataStore:setFailGet("datastore 503")
			local result = store.load(101)
			t.expect(result.status).toBe("error")
			t.expect(result.profile).toBe(nil)
			t.expect(string.find(tostring(result.message), "503", 1, true) ~= nil).toBe(true)
			t.expect(dataStore:getUpdateCount()).toBe(0)
		end)

		t.it("key ausente es jugador nuevo con perfil default v1", function()
			local store, dataStore = newStore()
			local result = store.load(202)
			t.expect(result.status).toBe("not_found")
			t.expect(result.profile).toEqual(ProfileSchema.default())
			local keys = dataStore:getRequestedKeys()
			t.expect(keys[1]).toBe("Player_202")
		end)

		t.it("acepta un documento v1 válido tal cual", function()
			local doc = {
				version = 1,
				totalKg = 12.5,
				totalFish = 4,
				fishByRarity = { normal = 2, rare = 1, epic = 1 },
				ownedSkins = { skin_pez_dorado = true },
			}
			local store = newStore({ ["Player_303"] = doc })
			local result = store.load(303)
			t.expect(result.status).toBe("ok")
			t.expect(result.profile).toEqual(doc)
		end)

		t.it("rechaza versión futura como error sin reemplazarla", function()
			local future = {
				version = 2,
				totalKg = 50,
				totalFish = 10,
				fishByRarity = { normal = 10, rare = 0, epic = 0 },
				ownedSkins = {},
			}
			local store, dataStore = newStore({ ["Player_404"] = future })
			local result = store.load(404)
			t.expect(result.status).toBe("error")
			t.expect(result.profile).toBe(nil)
			t.expect(dataStore:getStored("Player_404")).toEqual(future)
			t.expect(dataStore:getUpdateCount()).toBe(0)
		end)

		t.it("rechaza documentos malformados como error, no como default", function()
			local store = newStore({ ["Player_505"] = { version = 1, totalKg = "roto" } })
			local result = store.load(505)
			t.expect(result.status).toBe("error")
			t.expect(result.profile).toBe(nil)
		end)
	end)

	t.describe("DataStoreProfileStore.save", function()
		t.it("coalesce 3 capturas pendientes en un solo UpdateAsync", function()
			local store, dataStore = newStore()
			local profile = ProfileSchema.default()
			local pending = ProfilePolicy.emptyDelta()
			for _, weightKg in { 1.5, 2, 3.5 } do
				local nextProfile, delta = ProfilePolicy.applyCatch(
					profile,
					{ caught = true, rarity = "epic", weightKg = weightKg }
				)
				profile = nextProfile
				pending = ProfilePolicy.mergeDelta(pending, delta)
			end

			local ok = store.save(606, pending)
			t.expect(ok).toBe(true)
			t.expect(dataStore:getUpdateCount("Player_606")).toBe(1)
			local stored = dataStore:getStored("Player_606")
			t.expect(stored.version).toBe(1)
			t.expect(stored.totalKg).toBe(7)
			t.expect(stored.totalFish).toBe(3)
			t.expect(stored.fishByRarity.epic).toBe(3)
		end)

		t.it("compone el delta sobre lo durable actualizado por otro server", function()
			local store, dataStore = newStore({
				["Player_707"] = {
					version = 1,
					totalKg = 10,
					totalFish = 2,
					fishByRarity = { normal = 2, rare = 0, epic = 0 },
					ownedSkins = {},
				},
			})
			local _, delta = ProfilePolicy.applyCatch(
				ProfileSchema.default(),
				{ caught = true, rarity = "epic", weightKg = 3.5 }
			)
			local ok = store.save(707, delta)
			t.expect(ok).toBe(true)
			local stored = dataStore:getStored("Player_707")
			t.expect(stored.totalKg).toBe(13.5)
			t.expect(stored.totalFish).toBe(3)
			t.expect(stored.fishByRarity).toEqual({ normal = 2, rare = 0, epic = 1 })
		end)

		t.it("jugador nuevo escribe el documento v1 desde default", function()
			local store, dataStore = newStore()
			local _, delta = ProfilePolicy.applyCatch(
				ProfileSchema.default(),
				{ caught = true, rarity = "rare", weightKg = 2.25 }
			)
			t.expect(store.save(808, delta)).toBe(true)
			local stored = dataStore:getStored("Player_808")
			t.expect(ProfileSchema.validate(stored)).toBe(true)
			t.expect(stored.totalKg).toBe(2.25)
		end)

		t.it("escritura fallida conserva lo pendiente para reintentar", function()
			local store, dataStore = newStore()
			local _, delta = ProfilePolicy.applyCatch(
				ProfileSchema.default(),
				{ caught = true, rarity = "normal", weightKg = 1.5 }
			)
			dataStore:setFailUpdate("throttled")
			t.expect(store.save(909, delta)).toBe(false)
			t.expect(dataStore:getStored("Player_909")).toBe(nil)

			dataStore:setFailUpdate(nil)
			t.expect(store.save(909, delta)).toBe(true)
			local stored = dataStore:getStored("Player_909")
			t.expect(stored.totalKg).toBe(1.5)
			t.expect(stored.totalFish).toBe(1)
		end)

		t.it("no pisa un documento durable con versión futura", function()
			local future = {
				version = 2,
				totalKg = 50,
				totalFish = 10,
				fishByRarity = { normal = 10, rare = 0, epic = 0 },
				ownedSkins = {},
			}
			local store, dataStore = newStore({ ["Player_111"] = future })
			local _, delta = ProfilePolicy.applyCatch(
				ProfileSchema.default(),
				{ caught = true, rarity = "normal", weightKg = 1 }
			)
			t.expect(store.save(111, delta)).toBe(false)
			t.expect(dataStore:getStored("Player_111")).toEqual(future)
		end)

		t.it("persiste el delta de cache de skins (solo altas true)", function()
			local store, dataStore = newStore()
			local pending = {
				kgAdded = 0,
				fishAdded = 0,
				byRarity = { normal = 0, rare = 0, epic = 0 },
				ownedSkins = { skin_pez_dorado = true },
			}
			t.expect(store.save(222, pending)).toBe(true)
			local stored = dataStore:getStored("Player_222")
			t.expect(stored.ownedSkins).toEqual({ skin_pez_dorado = true })
		end)

		t.it("usa el DataStore PlayerProfiles y la key Player_<UserId>", function()
			local store, dataStore = newStore()
			local pending = {
				kgAdded = 1,
				fishAdded = 1,
				byRarity = { normal = 1, rare = 0, epic = 0 },
				ownedSkins = {},
			}
			store.save(333, pending)
			local keys = dataStore:getRequestedKeys()
			t.expect(keys[1]).toBe("Player_333")
		end)
	end)

	return results
end

return { run = run }
