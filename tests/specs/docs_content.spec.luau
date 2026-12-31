--!strict
-- Chequeo de contenido de docs/ (barra V1): secciones, links internos y comandos.
-- Los docs son entregables del vertical: si falta una sección, el test falla.

local fs = require("@lune/fs")
local Harness = require("../lib/harness")

local DOCS = {
	"README.md",
	"GDD.md",
	"economy.md",
	"validation.md",
}

local function readDoc(name: string): string
	return string.lower(fs.readFile("docs/" .. name))
end

local function expectAll(_t: any, source: string, needles: { string }): ()
	for _, needle in needles do
		if string.find(source, string.lower(needle), 1, true) == nil then
			error(string.format("falta el término %q en el doc", needle), 2)
		end
	end
end

local function expectNone(_t: any, source: string, forbidden: { string }): ()
	for _, needle in forbidden do
		if string.find(source, string.lower(needle), 1, true) ~= nil then
			error(string.format("término prohibido %q presente en el doc", needle), 2)
		end
	end
end

local function resolveLink(target: string): string
	local clean = target
	local hash = string.find(clean, "#", 1, true)
	if hash ~= nil then
		clean = string.sub(clean, 1, hash - 1)
	end
	if string.sub(clean, 1, 3) == "../" then
		return string.sub(clean, 4)
	end
	return "docs/" .. clean
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("docs/README.md", function()
		t.it("existe y es el índice de los tres docs", function()
			local source = readDoc("README.md")
			expectAll(t, source, { "GDD.md", "economy.md", "validation.md" })
		end)
	end)

	t.describe("docs/GDD.md", function()
		t.it("cubre loop, rarezas, skins, leaderboards y analytics", function()
			local source = readDoc("GDD.md")
			expectAll(t, source, {
				"lanzar",
				"picada",
				"rareza",
				"peso",
				"kg",
				"normal",
				"raro",
				"épico",
				"skin",
				"game pass",
				"leaderboard",
				"local",
				"global",
				"analytics",
			})
		end)

		t.it("linkea economy.md y validation.md", function()
			local source = readDoc("GDD.md")
			expectAll(t, source, { "economy.md", "validation.md" })
		end)

		t.it("no promete features v2", function()
			local source = readDoc("GDD.md")
			expectNone(
				t,
				source,
				{ "ProcessReceipt", "cebos pagos", "PolicyService", "LogEconomyEvent", "v2" }
			)
		end)
	end)

	t.describe("docs/economy.md", function()
		t.it("documenta kilos como puntaje, no moneda", function()
			local source = readDoc("economy.md")
			expectAll(t, source, { "no moneda", "puntaje" })
		end)

		t.it("documenta skins cosméticas permanentes como único Game Pass", function()
			local source = readDoc("economy.md")
			expectAll(
				t,
				source,
				{ "única venta", "cosméticas", "permanentes", "game pass", "aleatorios" }
			)
		end)

		t.it("documenta ownership en vivo con trial, revocación y cache ownedSkins", function()
			local source = readDoc("economy.md")
			expectAll(t, source, {
				"getpassownershipasync",
				"trial",
				"revocación",
				"ownedskins",
				"cache",
				"endtime",
			})
		end)

		t.it("lista explícitamente lo que queda fuera de alcance en v2", function()
			local source = readDoc("economy.md")
			expectAll(t, source, {
				"v2",
				"cebos pagos",
				"processreceipt",
				"policyservice",
				"odds",
				"fuera de alcance",
			})
		end)
	end)

	t.describe("docs/validation.md", function()
		t.it("define la escalera V0–V3 y la barra mínima V0 + V1", function()
			local source = readDoc("validation.md")
			expectAll(t, source, { "v0", "v1", "v2", "v3", "v0 + v1", "barra mínima de merge" })
		end)

		t.it("lista los comandos offline", function()
			local source = readDoc("validation.md")
			expectAll(t, source, {
				"lune run tests/run.luau",
				"selene src tests",
				"stylua --check src tests",
				"rojo build",
			})
		end)

		t.it("lista lo que requiere place con su barra", function()
			local source = readDoc("validation.md")
			expectAll(t, source, {
				"requiere place",
				"datastore",
				"getpassownershipasync",
				"promptgamepasspurchase",
				"ordereddatastore",
				"analyticsservice",
				"bootstrap",
				"v3",
			})
		end)
	end)

	t.describe("docs/ links internos", function()
		for _, name in DOCS do
			t.it(name .. " existe", function()
				t.expect(fs.isFile("docs/" .. name)).toBe(true)
			end)

			t.it("links de " .. name .. " resuelven a archivos existentes", function()
				local source = fs.readFile("docs/" .. name)
				for target in string.gmatch(source, "%[.-%]%(([^%)]+)%)") do
					if string.sub(target, 1, 4) ~= "http" and string.sub(target, 1, 1) ~= "#" then
						local resolved = resolveLink(target)
						local exists = fs.isFile(resolved)
						if not exists then
							error(
								string.format(
									"link roto en docs/%s -> %s (resuelve a %s)",
									name,
									target,
									resolved
								),
								2
							)
						end
					end
				end
			end)
		end
	end)

	return results
end

return { run = run }
