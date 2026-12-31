--!strict
-- Runner de tests offline. Uso (desde la raíz del repo):
--   lune run tests/run.luau
-- Descubre tests/specs/*.spec.luau, ejecuta cada spec y sale con código 1 si hay fallas.

local fs = require("@lune/fs")
local process = require("@lune/process")
local Harness = require("./lib/harness")

local SPECS_DIR = "tests/specs"
local EXT = ".luau"

local function listSpecFiles(): { string }
	local entries = fs.readDir(SPECS_DIR)
	local specs: { string } = {}
	for _, entry in entries do
		local isSpec = string.sub(entry, -#".spec.luau") == ".spec.luau"
		if isSpec and fs.isFile(SPECS_DIR .. "/" .. entry) then
			table.insert(specs, entry)
		end
	end
	table.sort(specs)
	return specs
end

local specFiles = listSpecFiles()
if #specFiles == 0 then
	print("No se encontraron specs en " .. SPECS_DIR)
	process.exit(1)
end

local totalPassed = 0
local totalFailed = 0

for _, file in specFiles do
	print("\n# " .. file)
	local moduleName = string.sub(file, 1, #file - #EXT)
	local spec = require("./specs/" .. moduleName)
	local results: Harness.Results = spec.run(Harness)
	totalPassed += results.passed
	totalFailed += results.failed
end

print(string.format("\nResultado: %d passed, %d failed", totalPassed, totalFailed))
if totalFailed > 0 then
	process.exit(1)
end
