--!strict
local Harness = require("../lib/harness")
local SkinCatalog = require("../../src/ReplicatedStorage/Shared/Passes/SkinCatalog")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("SkinCatalog", function()
		t.it("tiene al menos una skin con campos completos", function()
			t.expect(#SkinCatalog.skins >= 1).toBe(true)
			for _, skin in SkinCatalog.skins do
				t.expect(type(skin.id) == "string" and #skin.id > 0).toBe(true)
				t.expect(type(skin.displayName) == "string" and #skin.displayName > 0).toBe(true)
				t.expect(type(skin.fishId) == "string" and #skin.fishId > 0).toBe(true)
				t.expect(type(skin.passId) == "number" and skin.passId > 0).toBe(true)
				t.expect(math.floor(skin.passId) == skin.passId).toBe(true)
			end
		end)

		t.it("ids y passIds son únicos", function()
			local ids: { [string]: number } = {}
			local passIds: { [number]: number } = {}
			for _, skin in SkinCatalog.skins do
				t.expect(ids[skin.id] == nil).toBe(true)
				t.expect(passIds[skin.passId] == nil).toBe(true)
				ids[skin.id] = 1
				passIds[skin.passId] = 1
			end
		end)

		t.it("está congelado (módulo, array, entradas y mapas)", function()
			t.expect(table.isfrozen(SkinCatalog)).toBe(true)
			t.expect(table.isfrozen(SkinCatalog.skins)).toBe(true)
			t.expect(table.isfrozen(SkinCatalog.byId)).toBe(true)
			t.expect(table.isfrozen(SkinCatalog.byPassId)).toBe(true)
			for _, skin in SkinCatalog.skins do
				t.expect(table.isfrozen(skin)).toBe(true)
			end
		end)

		t.it("busca por pez, por passId y por id", function()
			local first = SkinCatalog.skins[1]
			t.expect(SkinCatalog.forFish(first.fishId)).toEqual(first)
			t.expect(SkinCatalog.forPassId(first.passId)).toEqual(first)
			t.expect(SkinCatalog.bySkinId(first.id)).toEqual(first)
			t.expect(SkinCatalog.forFish("no_existe")).toBe(nil)
			t.expect(SkinCatalog.forPassId(-1)).toBe(nil)
		end)

		t.it("pasa validate y detecta catálogos inválidos", function()
			local ok, message = SkinCatalog.validate()
			t.expect(ok).toBe(true)
			t.expect(message).toBe(nil)

			local duplicated = {
				{ id = "a", fishId = "normal", displayName = "A", passId = 1 },
				{ id = "a", fishId = "rare", displayName = "B", passId = 2 },
			}
			t.expect((SkinCatalog.validate(duplicated))).toBe(false)

			local samePass = {
				{ id = "a", fishId = "normal", displayName = "A", passId = 1 },
				{ id = "b", fishId = "rare", displayName = "B", passId = 1 },
			}
			t.expect((SkinCatalog.validate(samePass))).toBe(false)

			t.expect((SkinCatalog.validate({}))).toBe(false)
		end)
	end)

	return results
end

return { run = run }
