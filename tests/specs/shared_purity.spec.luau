--!strict
-- Guardias de arquitectura offline:
-- 1) Pureza multi-root: Shared + los 5 Core server (Fishing, Passes, Profiles, Leaderboards,
--    Analytics) no tocan APIs de Roblox, reloj ni RNG global; corren igual en Lune.
-- 2) Anti-replicación: ProcessReceipt / PurchaseId / processedPurchases prohibidos en
--    CUALQUIER módulo de ReplicatedStorage (los recibos y el ledger son server-only, v2).
-- 3) Manifiesto Rojo: default.project.json mapea src/ServerStorage.

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Harness = require("../lib/harness")

local PURITY_ROOTS = {
	"src/ReplicatedStorage/Shared",
	"src/ServerStorage/Fishing/Core",
	"src/ServerStorage/Passes/Core",
	"src/ServerStorage/Profiles/Core",
	"src/ServerStorage/Leaderboards/Core",
	"src/ServerStorage/Analytics/Core",
}

local FORBIDDEN_PURITY = {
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

local FORBIDDEN_REPLICATED = {
	"ProcessReceipt",
	"PurchaseId",
	"processedPurchases",
}

local EXT = ".luau"

export type Violation = {
	token: string,
	line: number,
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

-- Junta todos los archivos de un directorio (o solo los de una extensión si se pasa).
local function collectFiles(dir: string, out: { string }, extension: string?): ()
	for _, entry in fs.readDir(dir) do
		local path = dir .. "/" .. entry
		if fs.isDir(path) then
			collectFiles(path, out, extension)
		elseif extension == nil or string.sub(entry, -#extension) == extension then
			table.insert(out, path)
		end
	end
end

local function countOccurrences(source: string, needle: string): number
	local count = 0
	local start = 1
	while true do
		local index = string.find(source, needle, start, true)
		if index == nil then
			break
		end
		count += 1
		start = index + 1
	end
	return count
end

local function isWordChar(char: string): boolean
	return char ~= "" and string.match(char, "[%w_]") ~= nil
end

local function lineAt(source: string, index: number): number
	local _, newlines = string.gsub(string.sub(source, 1, index - 1), "\n", "\n")
	return newlines + 1
end

-- Escanea un fuente y devuelve todas las apariciones de los tokens con su línea.
-- Los tokens solo-letra exigen límite de palabra (gameplay no cuenta como game).
local function scanSource(source: string, tokens: { string }): { Violation }
	local violations: { Violation } = {}
	for _, token in tokens do
		local wordish = string.match(token, "^[%a_]+$") ~= nil
		local start = 1
		while true do
			local index = string.find(source, token, start, true)
			if index == nil then
				break
			end
			local matches = true
			if wordish then
				local before = string.sub(source, index - 1, index - 1)
				local after = string.sub(source, index + #token, index + #token)
				matches = not isWordChar(before) and not isWordChar(after)
			end
			if matches then
				table.insert(violations, { token = token, line = lineAt(source, index) })
			end
			start = index + 1
		end
	end
	table.sort(violations, function(a: Violation, b: Violation): boolean
		if a.line ~= b.line then
			return a.line < b.line
		end
		return a.token < b.token
	end)
	return violations
end

local function assertNoViolations(path: string, violations: { Violation }, kind: string): ()
	if #violations > 0 then
		local first = violations[1]
		error(string.format("%s %q en %s:%d", kind, first.token, path, first.line), 2)
	end
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("pureza multi-root (Shared + 5 Core)", function()
		for _, root in PURITY_ROOTS do
			t.it("existe el root " .. root, function()
				t.expect(fs.isDir(root)).toBe(true)
			end)

			local files: { string } = {}
			if fs.isDir(root) then
				collectLuauFiles(root, files)
			end
			table.sort(files)

			t.it("hay módulos .luau en " .. root, function()
				t.expect(#files > 0).toBe(true)
			end)

			for _, path in files do
				t.it("sin tokens prohibidos en " .. path, function()
					local violations = scanSource(fs.readFile(path), FORBIDDEN_PURITY)
					assertNoViolations(path, violations, "token prohibido")
				end)
			end
		end
	end)

	t.describe("anti-replicación en ReplicatedStorage", function()
		local files: { string } = {}
		collectLuauFiles("src/ReplicatedStorage", files)
		table.sort(files)

		t.it("hay módulos en ReplicatedStorage", function()
			t.expect(#files > 0).toBe(true)
		end)

		for _, path in files do
			t.it("sin tokens de recibo/ledger en " .. path, function()
				local violations = scanSource(fs.readFile(path), FORBIDDEN_REPLICATED)
				assertNoViolations(path, violations, "token de recibo/ledger prohibido")
			end)
		end

		t.it("el guard falla indicando archivo y línea ante un token inyectado", function()
			local injected = 'local normal = 1\nlocal roto = "ProcessReceipt"\n'
			local violations = scanSource(injected, FORBIDDEN_REPLICATED)
			t.expect(#violations).toBe(1)
			t.expect(violations[1].token).toBe("ProcessReceipt")
			t.expect(violations[1].line).toBe(2)
			local ok, message = pcall(function()
				assertNoViolations("src/ReplicatedStorage/Inyectado.luau", violations, "token")
			end)
			t.expect(ok).toBe(false)
			t.expect(string.find(tostring(message), "Inyectado.luau:2", 1, true) ~= nil).toBe(true)
		end)
	end)

	t.describe("scanner de pureza", function()
		t.it("reporta un token prohibido inyectado con archivo y línea", function()
			local injected = 'local x = 1\nlocal y = game:GetService("Players")\n'
			local violations = scanSource(injected, FORBIDDEN_PURITY)
			t.expect(#violations >= 1).toBe(true)
			t.expect(violations[1].token).toBe("game")
			t.expect(violations[1].line).toBe(2)
		end)

		t.it("respeta límites de palabra (gameplay no es game)", function()
			local violations = scanSource("local gameplay = 1\n", FORBIDDEN_PURITY)
			t.expect(#violations).toBe(0)
		end)

		t.it("detecta tokens con símbolo dentro de una línea", function()
			local violations = scanSource("local t = os.time()\n", FORBIDDEN_PURITY)
			t.expect(#violations).toBe(1)
			t.expect(violations[1].token).toBe("os.time")
			t.expect(violations[1].line).toBe(1)
		end)
	end)

	t.describe("manifiesto Rojo", function()
		t.it("mapea ServerStorage a src/ServerStorage y el resto de los servicios", function()
			local manifest: any = serde.decode("json", fs.readFile("default.project.json"))
			t.expect(manifest.tree.ServerStorage ~= nil).toBe(true)
			t.expect(manifest.tree.ServerStorage["$path"]).toBe("src/ServerStorage")
			t.expect(manifest.tree.ReplicatedStorage["$path"]).toBe("src/ReplicatedStorage")
			t.expect(manifest.tree.ServerScriptService["$path"]).toBe("src/ServerScriptService")
			t.expect(manifest.tree.StarterPlayer.StarterPlayerScripts["$path"])
				.toBe("src/StarterPlayer/StarterPlayerScripts")
		end)

		t.it("mapea Workspace a src/Workspace y no declara Terrain", function()
			local raw = fs.readFile("default.project.json")
			local manifest: any = serde.decode("json", raw)
			t.expect(manifest.tree.Workspace ~= nil).toBe(true)
			t.expect(manifest.tree.Workspace["$path"]).toBe("src/Workspace")
			t.expect(string.find(raw, "Terrain", 1, true)).toBe(nil)
		end)

		t.it("GreyboxWorld.rbxmx está versionado (negado en .gitignore) y presente", function()
			t.expect(fs.isFile("src/Workspace/GreyboxWorld.rbxmx")).toBe(true)
			t.expect(fs.isFile("scripts/greybox_model.luau")).toBe(true)
			t.expect(fs.isFile("scripts/generate_greybox.luau")).toBe(true)
			local ignore = fs.readFile(".gitignore")
			local patternAt = string.find(ignore, "*.rbxmx", 1, true)
			local negationAt = string.find(ignore, "!src/Workspace/GreyboxWorld.rbxmx", 1, true)
			t.expect(patternAt ~= nil).toBe(true)
			t.expect(negationAt ~= nil).toBe(true)
			t.expect(negationAt > patternAt).toBe(true)
		end)
	end)

	t.describe("remotos authoreados y protocolo (R9/R14)", function()
		local remotes = {
			{
				path = "src/ReplicatedStorage/Remotes/FishingRequest.model.json",
				name = "FishingRequest",
			},
			{
				path = "src/ReplicatedStorage/Remotes/FishingUpdate.model.json",
				name = "FishingUpdate",
			},
		}
		for _, remote in remotes do
			t.it("existe " .. remote.name .. " como RemoteEvent authoreado en Rojo", function()
				t.expect(fs.isFile(remote.path)).toBe(true)
				local doc: any = serde.decode("json", fs.readFile(remote.path))
				t.expect(doc.className).toBe("RemoteEvent")
			end)
		end

		t.it("CastLine no aparece en ningún archivo de src/", function()
			local files: { string } = {}
			collectFiles("src", files, nil)
			table.sort(files)
			t.expect(#files > 0).toBe(true)
			for _, path in files do
				local source = fs.readFile(path)
				if string.find(source, "CastLine", 1, true) ~= nil then
					error(string.format("CastLine presente en %s", path), 2)
				end
			end
		end)

		t.it("FireAllClients prohibido en ServerScriptService y ServerStorage", function()
			local files: { string } = {}
			collectLuauFiles("src/ServerScriptService", files)
			collectLuauFiles("src/ServerStorage", files)
			table.sort(files)
			t.expect(#files > 0).toBe(true)
			for _, path in files do
				local violations = scanSource(fs.readFile(path), { "FireAllClients" })
				assertNoViolations(path, violations, "token prohibido")
			end
		end)

		t.it(".castLine( aparece una sola vez fuera de FishingFlow y vive en el runner", function()
			local files: { string } = {}
			collectLuauFiles("src", files)
			table.sort(files)
			local hits: { { path: string, count: number } } = {}
			local total = 0
			for _, path in files do
				if string.sub(path, -#"FishingFlow.luau") ~= "FishingFlow.luau" then
					local count = countOccurrences(fs.readFile(path), ".castLine(")
					if count > 0 then
						table.insert(hits, { path = path, count = count })
						total += count
					end
				end
			end
			t.expect(total).toBe(1)
			t.expect(#hits).toBe(1)
			t.expect(hits[1].path)
				.toBe("src/ServerStorage/Fishing/Adapters/FishingCycleRunner.luau")
			t.expect(hits[1].count).toBe(1)
		end)
	end)

	return results
end

return { run = run, scanSource = scanSource }
