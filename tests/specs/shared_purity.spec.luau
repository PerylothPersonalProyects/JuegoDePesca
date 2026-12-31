--!strict
-- Guardia de pureza: los modulos de Shared no deben tocar APIs de Roblox, reloj ni RNG global.
-- Deben poder ejecutarse igual en Lune (tests offline) y en Roblox.

local fs = require("@lune/fs")
local Harness = require("../lib/harness")

local SHARED_DIR = "src/ReplicatedStorage/Shared"
local EXT = ".luau"

local FORBIDDEN = {
	"game",
	"workspace",
	"script",
	"task.",
	"os.time",
	"os.clock",
	"tick(",
	"wait(",
	"spawn(",
	"delay(",
	"math.random",
	"Instance.new",
	"Enum.",
	"Random.new",
}

local function collectLuauFiles(dir: string, out: { string })
	for _, entry in fs.readDir(dir) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			collectLuauFiles(path, out)
		elseif string.sub(entry, -#EXT) == EXT then
			table.insert(out, path)
		end
	end
end

local function isWordChar(char: string): boolean
	return char ~= "" and string.match(char, "[%w_]") ~= nil
end

local function findToken(source: string, token: string): number?
	local wordish = string.match(token, "^[%a_]+$") ~= nil
	local start = 1
	while true do
		local index = string.find(source, token, start, true)
		if index == nil then
			return nil
		end
		if not wordish then
			return index
		end
		local before = string.sub(source, index - 1, index - 1)
		local after = string.sub(source, index + #token, index + #token)
		if not isWordChar(before) and not isWordChar(after) then
			return index
		end
		start = index + 1
	end
end

local function lineAt(source: string, index: number): number
	local _, newlines = string.gsub(string.sub(source, 1, index - 1), "\n", "\n")
	return newlines + 1
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	local files: { string } = {}
	collectLuauFiles(SHARED_DIR, files)
	table.sort(files)

	t.describe("pureza de Shared", function()
		t.it("hay modulos .luau en " .. SHARED_DIR, function()
			t.expect(#files > 0).toBeTruthy()
		end)

		for _, path in files do
			t.it("sin tokens prohibidos en " .. path, function()
				local source = fs.readFile(path)
				for _, token in FORBIDDEN do
					local index = findToken(source, token)
					if index ~= nil then
						error(
							string.format(
								"token prohibido %q en %s:%d",
								token,
								path,
								lineAt(source, index)
							),
							2
						)
					end
				end
			end)
		end
	end)

	return results
end

return { run = run }
