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

-- Guardas de cliente y adapters (R13/R14): ServerScriptService, adapters de pesca y cliente.
local LEGACY_ROOTS = {
	"src/ServerScriptService",
	"src/ServerStorage/Fishing/Adapters",
	"src/StarterPlayer",
}

-- APIs legacy de Roblox: se prohiben como llamadas GLOBALES (bare). `task.wait(`, `task.delay(`,
-- `task.spawn(` y métodos como `runner:tick(` van tras '.' o ':' y no cuentan.
local FORBIDDEN_LEGACY = {
	"wait(",
	"spawn(",
	"delay(",
	"tick(",
}

-- `game.X` prohibido: los servicios van por `game:GetService`. Estas props de DataModel son
-- valores (no servicios) y no tienen equivalente por GetService.
local ALLOWED_GAME_PROPS = {
	PlaceId = true,
	GameId = true,
	JobId = true,
}

local FORBIDDEN_STRUCTURE = {
	"StarterPack",
	'"Tool"',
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

local function sortViolations(violations: { Violation }): ()
	table.sort(violations, function(a: Violation, b: Violation): boolean
		if a.line ~= b.line then
			return a.line < b.line
		end
		return a.token < b.token
	end)
end

-- Llamadas legacy globales (wait/spawn/delay/tick). Se saltan las que van tras ':' o '.'.
local function scanLegacy(source: string, tokens: { string }): { Violation }
	local violations: { Violation } = {}
	for _, token in tokens do
		local start = 1
		while true do
			local index = string.find(source, token, start, true)
			if index == nil then
				break
			end
			local before = string.sub(source, index - 1, index - 1)
			if before ~= ":" and before ~= "." then
				table.insert(violations, { token = token, line = lineAt(source, index) })
			end
			start = index + 1
		end
	end
	sortViolations(violations)
	return violations
end

-- Indexado `game.X`: viola salvo las props de DataModel allowlisted.
local function scanGameIndex(source: string): { Violation }
	local violations: { Violation } = {}
	local start = 1
	while true do
		local index = string.find(source, "game.", start, true)
		if index == nil then
			break
		end
		local before = string.sub(source, index - 1, index - 1)
		if not isWordChar(before) then
			local name = string.match(string.sub(source, index + 5), "^(%a[%w_]*)")
			if name == nil or ALLOWED_GAME_PROPS[name] ~= true then
				table.insert(violations, { token = "game.", line = lineAt(source, index) })
			end
		end
		start = index + 1
	end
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

	t.describe("guardas de cliente y adapters (R13/R14)", function()
		for _, root in LEGACY_ROOTS do
			local files: { string } = {}
			if fs.isDir(root) then
				collectLuauFiles(root, files)
			end
			table.sort(files)
			t.it("hay módulos .luau en " .. root, function()
				t.expect(#files > 0).toBe(true)
			end)
			for _, path in files do
				t.it("sin APIs legacy (wait/spawn/delay/tick) en " .. path, function()
					local violations = scanLegacy(fs.readFile(path), FORBIDDEN_LEGACY)
					assertNoViolations(path, violations, "API legacy")
				end)

				t.it("sin indexar game. en " .. path, function()
					local violations = scanGameIndex(fs.readFile(path))
					assertNoViolations(path, violations, "indexado de game")
				end)
			end
		end

		t.it("sin StarterPack ni Tool en src/ ni en el manifiesto", function()
			local files: { string } = {}
			collectFiles("src", files, nil)
			table.sort(files)
			for _, path in files do
				local violations = scanSource(fs.readFile(path), FORBIDDEN_STRUCTURE)
				assertNoViolations(path, violations, "token estructural prohibido")
			end
			local manifestViolations =
				scanSource(fs.readFile("default.project.json"), FORBIDDEN_STRUCTURE)
			assertNoViolations("default.project.json", manifestViolations, "token estructural")
		end)

		t.it(
			"el HUD arma la ScreenGui por código con ResetOnSpawn=false (sin StarterGui)",
			function()
				local hud = fs.readFile("src/StarterPlayer/StarterPlayerScripts/Fishing/Hud.luau")
				t.expect(string.find(hud, "ResetOnSpawn = false", 1, true) ~= nil).toBe(true)
				t.expect(string.find(hud, "ScreenGui", 1, true) ~= nil).toBe(true)
				local files: { string } = {}
				collectLuauFiles("src/StarterPlayer", files)
				for _, path in files do
					local source = fs.readFile(path)
					local violations = scanSource(source, { "StarterGui" })
					assertNoViolations(path, violations, "StarterGui prohibido")
				end
				-- Sin ids externos de assets/sonido (rbxassetid:// / http de assets).
				for _, path in files do
					local source = fs.readFile(path)
					if
						string.find(source, "rbxassetid://", 1, true) ~= nil
						or string.find(source, "rbxasset://", 1, true) ~= nil
						or string.find(source, "SoundId", 1, true) ~= nil
					then
						error(string.format("asset/sonido externo en %s", path), 2)
					end
				end
			end
		)

		t.it("scanners: detectan legacy y game. inyectados, toleran task.* y métodos", function()
			t.expect(#scanLegacy("local x = wait(1)\n", FORBIDDEN_LEGACY)).toBe(1)
			t.expect(#scanLegacy("tick()\n", FORBIDDEN_LEGACY)).toBe(1)
			t.expect(#scanLegacy("spawn(f)\n", FORBIDDEN_LEGACY)).toBe(1)
			t.expect(#scanLegacy("delay(1, f)\n", FORBIDDEN_LEGACY)).toBe(1)
			t.expect(#scanLegacy("local x = task.wait(1)\n", FORBIDDEN_LEGACY)).toBe(0)
			t.expect(#scanLegacy("runner:tick(now, dt)\n", FORBIDDEN_LEGACY)).toBe(0)
			t.expect(#scanLegacy("task.delay(1, f)\ntask.spawn(f)\n", FORBIDDEN_LEGACY)).toBe(0)
			local violation = scanLegacy("local a = 1\nwait(2)\n", FORBIDDEN_LEGACY)
			t.expect(violation[1].token).toBe("wait(")
			t.expect(violation[1].line).toBe(2)
			t.expect(#scanGameIndex("local p = game.Players\n")).toBe(1)
			t.expect(#scanGameIndex("local w = game.Workspace\n")).toBe(1)
			t.expect(#scanGameIndex("local id = game.PlaceId\n")).toBe(0)
			t.expect(#scanGameIndex('local r = game:GetService("RunService")\n')).toBe(0)
			t.expect(#scanGameIndex("local gameplay = 1\n")).toBe(0)
		end)
	end)

	return results
end

return { run = run, scanSource = scanSource }
