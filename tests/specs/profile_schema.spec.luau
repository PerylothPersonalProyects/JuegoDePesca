--!strict
local Harness = require("../lib/harness")
local ProfileSchema = require("../../src/ServerStorage/Profiles/Core/ProfileSchema")

local function validDoc(): any
	return {
		version = 1,
		totalKg = 12.5,
		totalFish = 4,
		fishByRarity = { normal = 2, rare = 1, epic = 1 },
		ownedSkins = { skin_dorado = true },
	}
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("ProfileSchema.default", function()
		t.it("devuelve un perfil v1 vacío para jugador nuevo", function()
			local profile = ProfileSchema.default()
			t.expect(profile.version).toBe(1)
			t.expect(profile.totalKg).toBe(0)
			t.expect(profile.totalFish).toBe(0)
			t.expect(profile.fishByRarity).toEqual({ normal = 0, rare = 0, epic = 0 })
			t.expect(profile.ownedSkins).toEqual({})
		end)

		t.it("devuelve tablas frescas en cada llamada", function()
			local first = ProfileSchema.default()
			local second = ProfileSchema.default()
			t.expect(first == second).toBe(false)
			first.ownedSkins.x = true
			t.expect(second.ownedSkins.x).toBe(nil)
		end)

		t.it("pasa validate", function()
			local ok, message = ProfileSchema.validate(ProfileSchema.default())
			t.expect(ok).toBe(true)
			t.expect(message).toBe(nil)
		end)
	end)

	t.describe("ProfileSchema.validate", function()
		t.it("acepta un documento v1 válido", function()
			local ok = ProfileSchema.validate(validDoc())
			t.expect(ok).toBe(true)
		end)

		t.it("rechaza version futura como error (nunca la reemplaza)", function()
			local doc = validDoc()
			doc.version = 2
			local ok, message = ProfileSchema.validate(doc)
			t.expect(ok).toBe(false)
			t.expect(string.find(tostring(message), "futura", 1, true) ~= nil).toBe(true)
		end)

		t.it("rechaza documentos malformados como error de carga", function()
			t.expect((ProfileSchema.validate(nil))).toBe(false)
			t.expect((ProfileSchema.validate("basura"))).toBe(false)
			t.expect((ProfileSchema.validate({}))).toBe(false)

			local missingFish = validDoc()
			missingFish.fishByRarity = nil
			t.expect((ProfileSchema.validate(missingFish))).toBe(false)

			local badType = validDoc()
			badType.totalKg = "5"
			t.expect((ProfileSchema.validate(badType))).toBe(false)

			local negative = validDoc()
			negative.totalKg = -1
			t.expect((ProfileSchema.validate(negative))).toBe(false)

			local badRarity = validDoc()
			badRarity.fishByRarity = { normal = 1, rare = 1 }
			t.expect((ProfileSchema.validate(badRarity))).toBe(false)

			local badSkins = validDoc()
			badSkins.ownedSkins = { skin_dorado = "si" }
			t.expect((ProfileSchema.validate(badSkins))).toBe(false)

			local badVersion = validDoc()
			badVersion.version = 1.5
			t.expect((ProfileSchema.validate(badVersion))).toBe(false)
		end)
	end)

	t.describe("ProfileSchema.normalize", function()
		t.it("devuelve default para valores no-tabla", function()
			t.expect(ProfileSchema.normalize(nil)).toEqual(ProfileSchema.default())
			t.expect(ProfileSchema.normalize(42)).toEqual(ProfileSchema.default())
		end)

		t.it("conserva un documento v1 válido tal cual", function()
			local doc = validDoc()
			t.expect(ProfileSchema.normalize(doc)).toEqual(doc)
			t.expect(ProfileSchema.validate(ProfileSchema.normalize(doc))).toBe(true)
		end)

		t.it("descarta basura y completa faltantes", function()
			local profile = ProfileSchema.normalize({
				version = 99,
				totalKg = "mucho",
				totalFish = -3,
				fishByRarity = { normal = 2, rare = "x" },
				ownedSkins = { skin_ok = true, skin_false = false, skin_rara = "true", [1] = true },
				extra = "se descarta",
			})
			t.expect(profile.version).toBe(1)
			t.expect(profile.totalKg).toBe(0)
			t.expect(profile.totalFish).toBe(0)
			t.expect(profile.fishByRarity).toEqual({ normal = 2, rare = 0, epic = 0 })
			t.expect(profile.ownedSkins).toEqual({ skin_ok = true })
			t.expect((profile :: any).extra).toBe(nil)
			t.expect(ProfileSchema.validate(profile)).toBe(true)
		end)

		t.it("no lanza con entradas anidadas raras", function()
			local profile = ProfileSchema.normalize({ fishByRarity = "no", ownedSkins = 5 })
			t.expect(profile).toEqual(ProfileSchema.default())
		end)
	end)

	return results
end

return { run = run }
