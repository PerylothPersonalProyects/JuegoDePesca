--!strict
local Harness = require("../lib/harness")
local AnalyticsPlan = require("../../src/ServerStorage/Analytics/Core/AnalyticsPlan")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("AnalyticsPlan.catchEvent", function()
		t.it("devuelve nil cuando la tirada no picó", function()
			local event = AnalyticsPlan.catchEvent(
				{ caught = false },
				{ totalKg = 0, totalFish = 0 }
			)
			t.expect(event).toBe(nil)
			local invalid = AnalyticsPlan.catchEvent(
				{ caught = true, rarity = "legendaria", weightKg = 1 },
				{ totalKg = 0, totalFish = 0 }
			)
			t.expect(invalid).toBe(nil)
		end)

		t.it("emite un evento con rareza, peso y total para una captura", function()
			local event = AnalyticsPlan.catchEvent(
				{ caught = true, rarity = "epic", weightKg = 3.5 },
				{ totalKg = 3.5, totalFish = 1 }
			)
			t.expect(event ~= nil).toBe(true)
			local resolved = event :: AnalyticsPlan.AnalyticsEvent
			t.expect(resolved.name).toBe("fish_caught")
			t.expect(resolved.fields.rarity).toBe("epic")
			t.expect(resolved.fields.weightKg).toBe(3.5)
			t.expect(resolved.fields.totalKg).toBe(3.5)
		end)

		t.it("los campos son JSON-like y sin timestamps", function()
			local event = AnalyticsPlan.catchEvent(
				{ caught = true, rarity = "normal", weightKg = 1.25 },
				{ totalKg = 1.25, totalFish = 1 }
			)
			local resolved = event :: AnalyticsPlan.AnalyticsEvent
			for key, value in resolved.fields do
				local kind = type(value)
				t.expect(kind == "string" or kind == "number" or kind == "boolean").toBe(true)
				t.expect(string.find(string.lower(key), "time", 1, true)).toBe(nil)
			end
		end)
	end)

	t.describe("AnalyticsPlan.passPurchasedEvent", function()
		t.it("arma el evento pass_purchased con skin, pase y flag de trial", function()
			local event = AnalyticsPlan.passPurchasedEvent("skin_pez_dorado", 9000003, false)
			t.expect(event.name).toBe("pass_purchased")
			t.expect(event.fields.skinId).toBe("skin_pez_dorado")
			t.expect(event.fields.passId).toBe(9000003)
			t.expect(event.fields.trial).toBe(false)
		end)
	end)

	t.describe("AnalyticsPlan.shouldEmitPass", function()
		t.it("emite al adquirir permanente en la sesión por primera vez", function()
			t.expect(AnalyticsPlan.shouldEmitPass(false, true, false, false)).toBe(true)
		end)

		t.it("no emite si ya lo poseía al entrar", function()
			t.expect(AnalyticsPlan.shouldEmitPass(true, true, false, false)).toBe(false)
		end)

		t.it("no emite para trial", function()
			t.expect(AnalyticsPlan.shouldEmitPass(false, true, true, false)).toBe(false)
		end)

		t.it("no emite dos veces para el mismo pase", function()
			t.expect(AnalyticsPlan.shouldEmitPass(false, true, false, true)).toBe(false)
		end)

		t.it("no emite si sigue sin posesión permanente", function()
			t.expect(AnalyticsPlan.shouldEmitPass(false, false, false, false)).toBe(false)
		end)
	end)

	return results
end

return { run = run }
