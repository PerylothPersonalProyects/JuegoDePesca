--!strict
-- Spec del cliente puro (R13): HudModel (vista por facts) y ClientIntent (pedido mínimo) (V0).
local Harness = require("../lib/harness")
local HudModel = require("../../src/StarterPlayer/StarterPlayerScripts/Fishing/HudModel")
local ClientIntent = require("../../src/StarterPlayer/StarterPlayerScripts/Fishing/ClientIntent")

local function keyCount(map: any): number
	local count = 0
	for _ in map do
		count += 1
	end
	return count
end

local function stateFact(phase: string): any
	return { kind = "state", phase = phase, token = 1 }
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("HudModel (R13)", function()
		t.it("nace idle sin popup", function()
			local hud = HudModel.new()
			local view = hud:apply({ kind = "desconocido" })
			t.expect(view.phase).toBe("idle")
			t.expect(type(view.status)).toBe("string")
			t.expect(view.popup).toBe(nil)
		end)

		t.it("state wait muestra el texto de espera y no hay popup", function()
			local hud = HudModel.new()
			local view = hud:apply(stateFact("wait"))
			t.expect(view.phase).toBe("wait")
			t.expect(view.status).toBe("Esperando que pique…")
			t.expect(view.popup).toBe(nil)
		end)

		t.it("state bite muestra el texto de pique y nunca éxito antes de result", function()
			local hud = HudModel.new()
			hud:apply(stateFact("wait"))
			local view = hud:apply(stateFact("bite"))
			t.expect(view.phase).toBe("bite")
			t.expect(view.status).toBe("¡PICÓ! Presioná F")
			t.expect(view.popup).toBe(nil)
		end)

		t.it("state idle vuelve a idle sin popup", function()
			local hud = HudModel.new()
			hud:apply(stateFact("bite"))
			local view = hud:apply(stateFact("idle"))
			t.expect(view.phase).toBe("idle")
			t.expect(view.popup).toBe(nil)
		end)

		t.it("result caught: popup con rareza, peso y totalKg, y vuelve a idle", function()
			local hud = HudModel.new()
			hud:apply(stateFact("bite"))
			local view = hud:apply({
				kind = "result",
				outcome = "caught",
				requestId = "r1",
				rarity = "rare",
				weightKg = 3.5,
				skinId = "normal",
				totalKg = 12.3,
			})
			t.expect(view.phase).toBe("idle")
			t.expect(view.popup ~= nil).toBe(true)
			t.expect(view.popup.title).toBe("Pez rare de 3.5 kg")
			t.expect(view.popup.detail).toBe("Total: 12.3 kg")
			t.expect(view.popup.outcome).toBe("caught")
		end)

		t.it("result miss: popup 'No picó nada' y vuelve a idle", function()
			local hud = HudModel.new()
			hud:apply(stateFact("bite"))
			local view = hud:apply({
				kind = "result",
				outcome = "miss",
				requestId = "r1",
				totalKg = 12.3,
			})
			t.expect(view.phase).toBe("idle")
			t.expect(view.popup ~= nil).toBe(true)
			t.expect(view.popup.title).toBe("No picó nada")
			t.expect(view.popup.outcome).toBe("miss")
		end)

		t.it("result escaped: popup 'Se escapó…' y vuelve a idle", function()
			local hud = HudModel.new()
			hud:apply(stateFact("bite"))
			local view = hud:apply({
				kind = "result",
				outcome = "escaped",
				requestId = "r1",
			})
			t.expect(view.phase).toBe("idle")
			t.expect(view.popup ~= nil).toBe(true)
			t.expect(view.popup.title).toBe("Se escapó…")
			t.expect(view.popup.outcome).toBe("escaped")
			t.expect(view.popup.detail).toBe("")
		end)

		t.it("error blocked muestra 'No se pudo cargar tu perfil'", function()
			local hud = HudModel.new()
			local view = hud:apply({
				kind = "error",
				code = "blocked",
				requestId = "r1",
			})
			t.expect(view.phase).toBe("idle")
			t.expect(view.popup ~= nil).toBe(true)
			t.expect(view.popup.title).toBe("No se pudo cargar tu perfil")
		end)

		t.it("error rateLimited/invalid y kinds desconocidos se ignoran", function()
			local hud = HudModel.new()
			hud:apply(stateFact("bite"))
			local afterRate = hud:apply({ kind = "error", code = "rateLimited" })
			t.expect(afterRate.phase).toBe("bite")
			t.expect(afterRate.popup).toBe(nil)
			local afterInvalid = hud:apply({ kind = "error", code = "invalid" })
			t.expect(afterInvalid.phase).toBe("bite")
			t.expect(afterInvalid.popup).toBe(nil)
			local afterUnknown = hud:apply({ kind = "nope", phase = "idle" })
			t.expect(afterUnknown.phase).toBe("bite")
			t.expect(afterUnknown.popup).toBe(nil)
			local afterGarbage = hud:apply(nil)
			t.expect(afterGarbage.phase).toBe("bite")
		end)

		t.it("reset() en bite vuelve a idle sin popup (respawn)", function()
			local hud = HudModel.new()
			hud:apply(stateFact("bite"))
			local view = hud:reset()
			t.expect(view.phase).toBe("idle")
			t.expect(view.popup).toBe(nil)
			t.expect(view.status).toBe("")
		end)

		t.it("la vista devuelta es una copia: mutarla no afecta al modelo", function()
			local hud = HudModel.new()
			hud:apply({
				kind = "result",
				outcome = "caught",
				requestId = "r1",
				rarity = "epic",
				weightKg = 7.5,
				totalKg = 20,
			})
			local view = hud:apply({ kind = "unknown" })
			t.expect(view.popup ~= nil).toBe(true)
			t.expect(view.popup.title).toBe("Pez epic de 7.5 kg")
			view.popup.title = "hackeado"
			local fresh = hud:apply({ kind = "unknown" })
			t.expect(fresh.popup.title).toBe("Pez epic de 7.5 kg")
		end)
	end)

	t.describe("ClientIntent (R13)", function()
		t.it("build arma sólo { action, requestId }", function()
			local cast = ClientIntent.build("cast", "c1")
			t.expect(cast ~= nil).toBe(true)
			t.expect(cast.action).toBe("cast")
			t.expect(cast.requestId).toBe("c1")
			t.expect(keyCount(cast)).toBe(2)
			t.expect(cast).toEqual({ action = "cast", requestId = "c1" })
			local reel = ClientIntent.build("reel", "c2")
			t.expect(reel.action).toBe("reel")
			t.expect(reel.requestId).toBe("c2")
			t.expect(keyCount(reel)).toBe(2)
		end)

		t.it("build rechaza acciones fuera de allowlist y requestId inválidos", function()
			local badActions: { any } = { "rod", "", "CAST", nil, 3, {} }
			for _, action in badActions do
				t.expect(ClientIntent.build(action, "c1")).toBe(nil)
			end
			local badIds: { any } = { nil, 3, {}, "", string.rep("a", 33) }
			for _, requestId in badIds do
				t.expect(ClientIntent.build("cast", requestId)).toBe(nil)
			end
		end)

		t.it("nextRequestId produce ids cortos y válidos para build", function()
			t.expect(ClientIntent.nextRequestId(0)).toBe("c0")
			t.expect(ClientIntent.nextRequestId(1)).toBe("c1")
			t.expect(ClientIntent.nextRequestId(17)).toBe("c17")
			t.expect(ClientIntent.nextRequestId(999)).toBe("c999")
			for counter = 1, 1000 do
				local id = ClientIntent.nextRequestId(counter)
				t.expect(#id <= 32).toBe(true)
				t.expect(string.match(id, "^c%d+$") ~= nil).toBe(true)
				t.expect(ClientIntent.build("cast", id) ~= nil).toBe(true)
			end
		end)
	end)

	return results
end

return { run = run }
