--!strict
local Harness = require("../lib/harness")
local FishingRules = require("../../src/ServerStorage/Fishing/Core/FishingRules")

local function sequence(values: { number }): () -> number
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

local function constant(value: number): () -> number
	return function()
		return value
	end
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("FishingRules.roll", function()
		t.it("es determinística con la misma secuencia de RNG", function()
			local first = FishingRules.roll(sequence({ 0.9, 0.45, 0.3 }))
			local second = FishingRules.roll(sequence({ 0.9, 0.45, 0.3 }))
			t.expect(first).toEqual(second)
			t.expect(first.caught).toBe(true)
		end)

		t.it("devuelve sin picada cuando el RNG indica no-picada", function()
			local roll = FishingRules.roll(sequence({ 0.1, 0.5, 0.5 }))
			t.expect(roll.caught).toBe(false)
			t.expect(roll.rarity).toBe(nil)
			t.expect(roll.weightKg).toBe(nil)
		end)

		t.it("clampea el borde 1.0 al último bucket con peso en rango", function()
			local roll = FishingRules.roll(constant(1))
			t.expect(roll.caught).toBe(true)
			t.expect(roll.rarity).toBe("epic")
			t.expect(roll.weightKg).toBe(10)
		end)

		t.it("lleva el valor 0 de rareza al primer bucket", function()
			local roll = FishingRules.roll(sequence({ 0.9, 0, 0 }))
			t.expect(roll.caught).toBe(true)
			t.expect(roll.rarity).toBe("normal")
			t.expect(roll.weightKg).toBe(0.5)
		end)

		t.it("en un umbral exacto cae en el bucket siguiente", function()
			local atThreshold = FishingRules.roll(sequence({ 0.9, 0.6, 0.5 }))
			t.expect(atThreshold.rarity).toBe("rare")
			local justBelow = FishingRules.roll(sequence({ 0.9, 0.5999, 0.5 }))
			t.expect(justBelow.rarity).toBe("normal")
		end)

		t.it("aplica el umbral rare/epic en 0.9", function()
			local atThreshold = FishingRules.roll(sequence({ 0.9, 0.9, 0.5 }))
			t.expect(atThreshold.rarity).toBe("epic")
			local justBelow = FishingRules.roll(sequence({ 0.9, 0.8999, 0.5 }))
			t.expect(justBelow.rarity).toBe("rare")
		end)

		t.it("clampea valores negativos a 0", function()
			local miss = FishingRules.roll(sequence({ -1, 0.5, 0.5 }))
			t.expect(miss.caught).toBe(false)
			local caught = FishingRules.roll(sequence({ 0.9, -5, -5 }))
			t.expect(caught.caught).toBe(true)
			t.expect(caught.rarity).toBe("normal")
			t.expect(caught.weightKg).toBe(0.5)
		end)

		t.it("mantiene el peso dentro del rango de la rareza para todo el sweep", function()
			local byId: { [string]: { minKg: number, maxKg: number } } = {}
			for _, entry in FishingRules.RARITIES do
				byId[entry.id] = entry
			end
			for i = 0, 20 do
				local rarityDraw = i / 20
				for j = 0, 20 do
					local weightDraw = j / 20
					local roll = FishingRules.roll(sequence({ 0.9, rarityDraw, weightDraw }))
					t.expect(roll.caught).toBe(true)
					local rarity = roll.rarity
					t.expect(rarity ~= nil).toBe(true)
					local config = byId[rarity :: string]
					t.expect(config ~= nil).toBe(true)
					local kg = roll.weightKg :: number
					t.expect(kg >= config.minKg and kg <= config.maxKg).toBe(true)
				end
			end
		end)
	end)

	t.describe("FishingRules.validate", function()
		t.it("acepta la tabla de rarezas por defecto", function()
			local ok, message = FishingRules.validate()
			t.expect(ok).toBe(true)
			t.expect(message).toBe(nil)
		end)

		t.it("las probabilidades suman 1 y minKg <= maxKg en cada rareza", function()
			t.expect(#FishingRules.RARITIES >= 3).toBe(true)
			local total = 0
			for _, entry in FishingRules.RARITIES do
				total += entry.chance
				t.expect(entry.minKg <= entry.maxKg).toBe(true)
				t.expect(entry.chance > 0).toBe(true)
			end
			t.expect(math.abs(total - 1) < 1e-6).toBe(true)
		end)

		t.it("está congelada", function()
			t.expect(table.isfrozen(FishingRules.RARITIES)).toBe(true)
			for _, entry in FishingRules.RARITIES do
				t.expect(table.isfrozen(entry)).toBe(true)
			end
		end)

		t.it("rechaza probabilidades que no suman 1", function()
			local broken = {
				{ id = "normal" :: "normal", chance = 0.6, minKg = 1, maxKg = 2 },
				{ id = "rare" :: "rare", chance = 0.3, minKg = 2, maxKg = 3 },
			}
			local ok, message = FishingRules.validate(broken)
			t.expect(ok).toBe(false)
			t.expect(message ~= nil).toBe(true)
		end)

		t.it("rechaza rangos invertidos", function()
			local broken = {
				{ id = "normal" :: "normal", chance = 1, minKg = 5, maxKg = 1 },
			}
			local ok = FishingRules.validate(broken)
			t.expect(ok).toBe(false)
		end)
	end)

	return results
end

return { run = run }
