--!strict
local Harness = require("../lib/harness")
local GameConfig = require("../../src/ReplicatedStorage/Shared/GameConfig")

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("GameConfig", function()
		t.it("expone nombre y version no vacios", function()
			t.expect(type(GameConfig.Name)).toBe("string")
			t.expect(#GameConfig.Name > 0).toBeTruthy()
			t.expect(type(GameConfig.Version)).toBe("string")
			t.expect(#GameConfig.Version > 0).toBeTruthy()
		end)

		t.it("esta congelada", function()
			t.expect(table.isfrozen(GameConfig)).toBeTruthy()
		end)
	end)

	return results
end

return { run = run }
