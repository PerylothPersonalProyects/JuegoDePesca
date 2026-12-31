--!strict
local Harness = require("../lib/harness")
local FakePassClient = require("../fakes/FakePassClient")
local RecordingAnalytics = require("../fakes/RecordingAnalytics")
local GamePassClient = require("../../src/ServerStorage/Passes/Adapters/GamePassClient")
local AnalyticsEventSink = require("../../src/ServerStorage/Analytics/Adapters/AnalyticsEventSink")
local SkinCatalog = require("../../src/ReplicatedStorage/Shared/Passes/SkinCatalog")

local function fakeMarketplace()
	local state: any = {
		calls = {},
		ownership = {},
		ownershipError = nil,
		promptError = nil,
	}
	function state:GetPassOwnershipAsync(userId: number, passId: number): any
		table.insert(self.calls, { userId = userId, passId = passId })
		if self.ownershipError ~= nil then
			error(self.ownershipError, 0)
		end
		return self.ownership[userId] and self.ownership[userId][passId] or nil
	end
	function state:PromptGamePassPurchase(_player: any, passId: number): any
		if self.promptError ~= nil then
			error(self.promptError, 0)
		end
		table.insert(self.calls, { prompt = passId })
	end
	return state
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("GamePassClient", function()
		t.it("lee ownership en vivo desde GetPassOwnershipAsync", function()
			local marketplace = fakeMarketplace()
			local player = { UserId = 1 }
			marketplace.ownership[1] = {
				[9000003] = { Owned = true, Active = true },
			}
			local client = GamePassClient.new({ marketplaceService = marketplace })
			local ownership = client.ownership(player, 9000003)
			t.expect(ownership).toEqual({ Owned = true, Active = true })
			t.expect(#marketplace.calls).toBe(1)
		end)

		t.it("un error de la API devuelve nil (deny) sin lanzar", function()
			local marketplace = fakeMarketplace()
			marketplace.ownershipError = "marketplace caido"
			local client = GamePassClient.new({ marketplaceService = marketplace })
			local ownership = client.ownership({ UserId = 1 }, 9000003)
			t.expect(ownership).toBe(nil)
		end)

		t.it("promptPurchase llama PromptGamePassPurchase y reporta fallo", function()
			local marketplace = fakeMarketplace()
			local client = GamePassClient.new({ marketplaceService = marketplace })
			t.expect(client.promptPurchase({ UserId = 1 }, 9000003)).toBe(true)
			t.expect(#marketplace.calls).toBe(1)
			marketplace.promptError = "no se pudo abrir el prompt"
			t.expect(client.promptPurchase({ UserId = 1 }, 9000003)).toBe(false)
		end)

		t.it("reverify ignora wasPurchased y re-consulta ownership en vivo", function()
			local marketplace = fakeMarketplace()
			local player = { UserId = 2 }
			-- API dice NO poseído aunque el flag del evento sea true.
			marketplace.ownership[2] = {
				[9000003] = { Owned = false, Active = false },
			}
			local client = GamePassClient.new({ marketplaceService = marketplace })
			local ownership = client.reverify(player, 9000003, true)
			t.expect(ownership ~= nil).toBe(true)
			t.expect(ownership.Owned).toBe(false)
			t.expect(#marketplace.calls).toBe(1)
		end)
	end)

	t.describe("AnalyticsEventSink", function()
		t.it("sin servicio es no-op silencioso", function()
			local sink = AnalyticsEventSink.new({})
			local ok = sink.emit(
				{ UserId = 1 },
				{ name = "fish_caught", fields = { rarity = "normal" } }
			)
			t.expect(ok).toBe(true)
		end)

		t.it("emite por LogCustomEvent con nombre y campos", function()
			local recorded: { any } = {}
			local service = {}
			function service:LogCustomEvent(player: any, name: string, fields: any): ()
				table.insert(recorded, { player = player, name = name, fields = fields })
			end
			local sink = AnalyticsEventSink.new({ analyticsService = service })
			local player = { UserId = 5 }
			local ok = sink.emit(player, { name = "fish_caught", fields = { rarity = "rare" } })
			t.expect(ok).toBe(true)
			t.expect(#recorded).toBe(1)
			t.expect(recorded[1].name).toBe("fish_caught")
			t.expect(recorded[1].fields.rarity).toBe("rare")
			t.expect(recorded[1].player).toBe(player)
		end)

		t.it("un error del servicio devuelve false sin lanzar", function()
			local service = {}
			function service:LogCustomEvent(_player: any, _name: string, _fields: any): ()
				error("analytics no disponible", 0)
			end
			local sink = AnalyticsEventSink.new({ analyticsService = service })
			local ok = sink.emit({ UserId = 1 }, { name = "fish_caught", fields = {} })
			t.expect(ok).toBe(false)
		end)

		t.it("no usa LogEconomyEvent", function()
			local calls: { string } = {}
			local service = {}
			function service:LogCustomEvent(_player: any, name: string, _fields: any): ()
				table.insert(calls, name)
			end
			function service:LogEconomyEvent(): ()
				error("no debe llamarse", 0)
			end
			local sink = AnalyticsEventSink.new({ analyticsService = service })
			sink.emit({ UserId = 1 }, { name = "pass_purchased", fields = { passId = 1 } })
			t.expect(#calls).toBe(1)
			t.expect(calls[1]).toBe("pass_purchased")
		end)
	end)

	t.describe("Fakes de soporte", function()
		t.it("FakePassClient cuenta consultas y registra prompts", function()
			local client = FakePassClient.new()
			local skin = SkinCatalog.skins[1]
			client.setOwnership(7, skin.passId, { Owned = true, Active = true })
			local player = { UserId = 7 }
			t.expect(client.promptPurchase(player, skin.passId)).toBe(true)
			t.expect(client.ownership(player, skin.passId).Owned).toBe(true)
			t.expect(client.getOwnershipCalls()).toBe(1)
			t.expect(client.getPrompts()[1].passId).toBe(skin.passId)
			client.setFail(true)
			t.expect(client.ownership(player, skin.passId)).toBe(nil)
		end)

		t.it("RecordingAnalytics registra y puede simular falla", function()
			local analytics = RecordingAnalytics.new()
			analytics.emit({ UserId = 1 }, { name = "fish_caught", fields = { rarity = "epic" } })
			t.expect(analytics.countByName("fish_caught")).toBe(1)
			t.expect(analytics.getEvents()[1].fields.rarity).toBe("epic")
			analytics.setFail(true)
			local ok = pcall(function()
				analytics.emit({ UserId = 1 }, { name = "fish_caught", fields = {} })
			end)
			t.expect(ok).toBe(false)
		end)
	end)

	return results
end

return { run = run }
