--!strict
local Harness = require("../lib/harness")
local PassLookup = require("../../src/ServerStorage/Passes/Core/PassLookup")
local SkinCatalog = require("../../src/ReplicatedStorage/Shared/Passes/SkinCatalog")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("PassLookup.isPermanent / isTemporary", function()
		t.it("permanente: Owned + Active + sin EndTime", function()
			t.expect(PassLookup.isPermanent({ Owned = true, Active = true, EndTime = nil }))
				.toBe(true)
			t.expect(PassLookup.isTemporary({ Owned = true, Active = true, EndTime = nil }))
				.toBe(false)
		end)

		t.it("trial activo con EndTime futuro es acceso temporal", function()
			local trial = { Owned = false, Active = true, EndTime = 1700000000 }
			t.expect(PassLookup.isPermanent(trial)).toBe(false)
			t.expect(PassLookup.isTemporary(trial)).toBe(true)
		end)

		t.it("free trial sin EndTime también es acceso temporal", function()
			local freeTrial = { Owned = false, Active = true }
			t.expect(PassLookup.isPermanent(freeTrial)).toBe(false)
			t.expect(PassLookup.isTemporary(freeTrial)).toBe(true)
		end)

		t.it("inactivo/vencido (Owned con Active=false) queda denegado", function()
			local inactive = { Owned = true, Active = false, EndTime = nil }
			t.expect(PassLookup.isPermanent(inactive)).toBe(false)
			t.expect(PassLookup.isTemporary(inactive)).toBe(false)
		end)

		t.it("con EndTime no es permanente (aunque Owned y Active sean true)", function()
			local withEnd = { Owned = true, Active = true, EndTime = 1700000000 }
			t.expect(PassLookup.isPermanent(withEnd)).toBe(false)
			t.expect(PassLookup.isTemporary(withEnd)).toBe(false)
		end)

		t.it("ninguno: sin Owned ni Active queda denegado; ausente también", function()
			local revoked = { Owned = false, Active = false }
			t.expect(PassLookup.isPermanent(revoked)).toBe(false)
			t.expect(PassLookup.isTemporary(revoked)).toBe(false)
			t.expect(PassLookup.isPermanent(nil)).toBe(false)
			t.expect(PassLookup.isTemporary(nil)).toBe(false)
		end)
	end)

	t.describe("PassLookup.decide", function()
		t.it("clasifica el catálogo real por estado de ownership", function()
			local ownership: { [string]: PassLookup.Ownership? } = {}
			for index, skin in SkinCatalog.skins do
				local key = tostring(skin.passId)
				if index == 1 then
					ownership[key] = { Owned = true, Active = true }
				elseif index == 2 then
					ownership[key] = { Owned = false, Active = true }
				else
					ownership[key] = { Owned = false, Active = false }
				end
			end

			local decision = PassLookup.decide(ownership, SkinCatalog.skins)
			t.expect(decision.permanent).toEqual({ SkinCatalog.skins[1].id })
			t.expect(decision.temporary).toEqual({ SkinCatalog.skins[2].id })
		end)

		t.it("sin ownership no habilita nada y ordena ids", function()
			local decision = PassLookup.decide({}, SkinCatalog.skins)
			t.expect(decision.permanent).toEqual({})
			t.expect(decision.temporary).toEqual({})
		end)

		t.it("es determinístico con el orden del catálogo", function()
			local catalog = {
				{ id = "z_skin", passId = 1 },
				{ id = "a_skin", passId = 2 },
			}
			local ownership: { [string]: PassLookup.Ownership? } = {
				["1"] = { Owned = true, Active = true },
				["2"] = { Owned = true, Active = true },
			}
			local decision = PassLookup.decide(ownership, catalog)
			t.expect(decision.permanent).toEqual({ "a_skin", "z_skin" })
		end)
	end)

	return results
end

return { run = run }
