--!strict
local Harness = require("../lib/harness")
local ProfileSchema = require("../../src/ServerStorage/Profiles/Core/ProfileSchema")
local ProfilePolicy = require("../../src/ServerStorage/Profiles/Core/ProfilePolicy")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("ProfilePolicy.applyCatch", function()
		t.it("aplica una épica de 3.5 kg al perfil default", function()
			local profile = ProfileSchema.default()
			local nextProfile, delta = ProfilePolicy.applyCatch(
				profile,
				{ caught = true, rarity = "epic", weightKg = 3.5 }
			)
			t.expect(nextProfile.totalKg).toBe(3.5)
			t.expect(nextProfile.totalFish).toBe(1)
			t.expect(nextProfile.fishByRarity.epic).toBe(1)
			t.expect(nextProfile.fishByRarity.normal).toBe(0)
			t.expect(delta.kgAdded).toBe(3.5)
			t.expect(delta.fishAdded).toBe(1)
			t.expect(delta.byRarity).toEqual({ normal = 0, rare = 0, epic = 1 })
		end)

		t.it("una tirada sin picada no muta el perfil ni genera delta", function()
			local profile = ProfileSchema.default()
			profile.totalKg = 4
			local nextProfile, delta = ProfilePolicy.applyCatch(profile, { caught = false })
			t.expect(nextProfile).toEqual(profile)
			t.expect(nextProfile == profile).toBe(false)
			t.expect(delta.kgAdded).toBe(0)
			t.expect(delta.fishAdded).toBe(0)
			t.expect(ProfilePolicy.isEmptyDelta(delta)).toBe(true)
		end)

		t.it("no muta el perfil de entrada", function()
			local profile = ProfileSchema.default()
			ProfilePolicy.applyCatch(profile, { caught = true, rarity = "rare", weightKg = 2 })
			t.expect(profile.totalKg).toBe(0)
			t.expect(profile.totalFish).toBe(0)
			t.expect(profile.fishByRarity.rare).toBe(0)
		end)

		t.it("trata rareza inválida o peso no positivo como sin picada", function()
			local profile = ProfileSchema.default()
			local _, deltaRarity = ProfilePolicy.applyCatch(
				profile,
				{ caught = true, rarity = "legendaria", weightKg = 1 }
			)
			t.expect(ProfilePolicy.isEmptyDelta(deltaRarity)).toBe(true)
			local _, deltaWeight = ProfilePolicy.applyCatch(
				profile,
				{ caught = true, rarity = "normal", weightKg = 0 }
			)
			t.expect(ProfilePolicy.isEmptyDelta(deltaWeight)).toBe(true)
		end)
	end)

	t.describe("ProfilePolicy.applyPending", function()
		t.it("compone el delta sobre el documento durable", function()
			local durable = ProfileSchema.default()
			durable.totalKg = 10
			durable.totalFish = 2
			durable.fishByRarity.normal = 2

			local pending = {
				kgAdded = 3.5,
				fishAdded = 1,
				byRarity = { normal = 0, rare = 0, epic = 1 },
				ownedSkins = {},
			}
			local merged = ProfilePolicy.applyPending(durable, pending)
			t.expect(merged.totalKg).toBe(13.5)
			t.expect(merged.totalFish).toBe(3)
			t.expect(merged.fishByRarity).toEqual({ normal = 2, rare = 0, epic = 1 })
			t.expect(durable.totalKg).toBe(10)
		end)

		t.it("aplica el delta de cache de skins (alta y baja)", function()
			local durable = ProfileSchema.default()
			durable.ownedSkins = { skin_vieja = true, skin_ok = true }
			local merged = ProfilePolicy.applyPending(durable, {
				kgAdded = 0,
				fishAdded = 0,
				byRarity = { normal = 0, rare = 0, epic = 0 },
				ownedSkins = { skin_vieja = false, skin_dorado = true },
			})
			t.expect(merged.ownedSkins).toEqual({ skin_ok = true, skin_dorado = true })
		end)

		t.it("mergeDelta coalesce capturas de distinta rareza y skins", function()
			local profile = ProfileSchema.default()
			local first, deltaOne = ProfilePolicy.applyCatch(
				profile,
				{ caught = true, rarity = "normal", weightKg = 1.5 }
			)
			local _, deltaTwo =
				ProfilePolicy.applyCatch(first, { caught = true, rarity = "epic", weightKg = 3.5 })
			local merged = ProfilePolicy.mergeDelta(deltaOne, deltaTwo)
			t.expect(merged.kgAdded).toBe(5)
			t.expect(merged.fishAdded).toBe(2)
			t.expect(merged.byRarity).toEqual({ normal = 1, rare = 0, epic = 1 })

			local durable = ProfileSchema.default()
			local applied = ProfilePolicy.applyPending(durable, merged)
			t.expect(applied.totalKg).toBe(5)
			t.expect(applied.totalFish).toBe(2)
			t.expect(applied.fishByRarity).toEqual({ normal = 1, rare = 0, epic = 1 })

			local withSkins = ProfilePolicy.mergeDelta(merged, {
				kgAdded = 0,
				fishAdded = 0,
				byRarity = { normal = 0, rare = 0, epic = 0 },
				ownedSkins = { skin_dorado = true },
			})
			t.expect(withSkins.ownedSkins).toEqual({ skin_dorado = true })
		end)
	end)

	t.describe("ProfilePolicy.reconcileSkins", function()
		t.it("deja la cache exactamente con los poseídos en vivo", function()
			local profile = ProfileSchema.default()
			profile.ownedSkins = { skin_miente = true }

			local reconciled = ProfilePolicy.reconcileSkins(profile, { "skin_dorado", "skin_azul" })
			t.expect(reconciled.ownedSkins).toEqual({ skin_dorado = true, skin_azul = true })
			t.expect(profile.ownedSkins).toEqual({ skin_miente = true })
		end)

		t.it("vacía la cache si no hay posesiones en vivo", function()
			local profile = ProfileSchema.default()
			profile.ownedSkins = { skin_miente = true }
			local reconciled = ProfilePolicy.reconcileSkins(profile, {})
			t.expect(reconciled.ownedSkins).toEqual({})
		end)

		t.it("diffSkins devuelve altas y bajas, o nil si no hubo cambio", function()
			local before = ProfileSchema.default()
			before.ownedSkins = { skin_vieja = true, skin_ok = true }
			local after = ProfilePolicy.reconcileSkins(before, { "skin_ok", "skin_dorado" })
			local diff = ProfilePolicy.diffSkins(before, after)
			t.expect(diff).toEqual({ skin_vieja = false, skin_dorado = true })
			t.expect(ProfilePolicy.diffSkins(before, before)).toBe(nil)
			t.expect(
				ProfilePolicy.diffSkins(
					before,
					ProfilePolicy.reconcileSkins(before, { "skin_vieja", "skin_ok" })
				)
			).toBe(nil)
		end)
	end)

	return results
end

return { run = run }
