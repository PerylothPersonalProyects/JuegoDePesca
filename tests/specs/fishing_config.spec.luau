--!strict
-- Spec de FishingConfig (R1 congelado/derivación/spawn, R3 invariantes de capacidad) y del
-- mundo greybox generado (R2: determinismo, .rbxmx versionado, deriva de config).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local Harness = require("../lib/harness")
local FishingConfig = require("../../src/ReplicatedStorage/Shared/FishingConfig")
local greybox = require("../../scripts/greybox_model")

local EPS = 1e-6

local function near(actual: number, expected: number, eps: number?): boolean
	return math.abs(actual - expected) <= (eps or EPS)
end

local function run(harness: Harness.Module): Harness.Results
	local t, results = harness.new()

	t.describe("FishingConfig (R1)", function()
		t.it("expone los números del mundo, spots, boya, spawn y ciclo", function()
			local World = FishingConfig.World
			local Spots = FishingConfig.Spots
			local Bobber = FishingConfig.Bobber
			local Spawn = FishingConfig.Spawn
			local Cycle = FishingConfig.Cycle
			t.expect(World.waterRadius).toBe(9)
			t.expect(World.shoreInnerRadius).toBe(9)
			t.expect(World.shoreOuterRadius).toBe(13)
			t.expect(World.footprintRadius).toBe(26)
			t.expect(World.waterTopY).toBe(0.3)
			t.expect(Spots.count).toBe(6)
			t.expect(Spots.ringRadius).toBe(11.5)
			t.expect(Spots.startAngleDeg).toBe(0)
			t.expect(Spots.stepDeg).toBe(60)
			t.expect(Spots.anchorY).toBe(0.5)
			t.expect(Spots.interactionRadius).toBe(5.5)
			t.expect(Bobber.radius).toBe(8)
			t.expect(Bobber.maxReach).toBe(6.5)
			t.expect(Spawn.position.x).toBe(0)
			t.expect(Spawn.position.y).toBe(0.5)
			t.expect(Spawn.position.z).toBe(15)
			t.expect(Cycle.waitMinMs).toBe(2000)
			t.expect(Cycle.waitMaxMs).toBe(3000)
			t.expect(Cycle.biteWindowMs).toBe(2000)
			t.expect(Cycle.cooldownMs > 0).toBe(true)
			t.expect(FishingConfig.Rate.capacity > 0).toBe(true)
			t.expect(FishingConfig.Rate.refillPerSecond > 0).toBe(true)
		end)

		t.it("está congelada en profundidad y mutar falla sin cambiar valores", function()
			t.expect(table.isfrozen(FishingConfig)).toBe(true)
			t.expect(table.isfrozen(FishingConfig.Cycle)).toBe(true)
			t.expect(table.isfrozen(FishingConfig.World)).toBe(true)
			t.expect(table.isfrozen(FishingConfig.Palette)).toBe(true)
			t.expect(table.isfrozen(FishingConfig.Palette.grass)).toBe(true)
			local ok = pcall(function()
				(FishingConfig.Cycle :: any).waitMinMs = 1
			end)
			t.expect(ok).toBe(false)
			t.expect(FishingConfig.Cycle.waitMinMs).toBe(2000)
			local okNested = pcall(function()
				(FishingConfig.Palette.grass :: any).color = "#000000"
			end)
			t.expect(okNested).toBe(false)
			t.expect(FishingConfig.Palette.grass.color).toBe("#5FA352")
		end)

		t.it("los materiales y colores son strings (sin tokens de Roblox)", function()
			t.expect(type(FishingConfig.Palette.water.color)).toBe("string")
			t.expect(type(FishingConfig.Palette.water.material)).toBe("string")
			t.expect(FishingConfig.Palette.water.transparency).toBe(0.35)
			t.expect(type(FishingConfig.Palette.rod.material)).toBe("string")
		end)

		t.it("deriva 6 spots a r=11.5 en ángulos i*60", function()
			for i = 0, FishingConfig.Spots.count - 1 do
				t.expect(FishingConfig.spotAngleDeg(i)).toBe(i * 60)
				local position = FishingConfig.spotPosition(i)
				local radius = math.sqrt(position.x * position.x + position.z * position.z)
				t.expect(near(radius, 11.5)).toBe(true)
				t.expect(position.y).toBe(0.5)
				local angleDeg = math.deg(math.atan2(position.z, position.x))
				angleDeg = ((angleDeg % 360) + 360) % 360
				t.expect(near(angleDeg, i * 60, 1e-4)).toBe(true)
			end
			local first = FishingConfig.spotPosition(0)
			t.expect(near(first.x, 11.5)).toBe(true)
			t.expect(near(first.z, 0)).toBe(true)
		end)

		t.it("deriva las boyas a r=8 sobre la superficie del agua", function()
			for i = 0, FishingConfig.Spots.count - 1 do
				local bobber = FishingConfig.bobberPosition(i)
				local radius = math.sqrt(bobber.x * bobber.x + bobber.z * bobber.z)
				t.expect(near(radius, 8)).toBe(true)
				t.expect(bobber.y).toBe(FishingConfig.World.waterTopY)
				local spot = FishingConfig.spotPosition(i)
				local spotRadius = math.sqrt(spot.x * spot.x + spot.z * spot.z)
				t.expect(near(radius, 8)).toBe(true)
				t.expect(spotRadius).toBe(11.5)
			end
		end)

		t.it("id y ancla: round-trip y rechazo de ids no canónicos", function()
			for i = 0, FishingConfig.Spots.count - 1 do
				local id = FishingConfig.spotId(i)
				t.expect(id).toBe("spot_" .. tostring(i))
				t.expect(FishingConfig.spotIndex(id)).toBe(i)
				local anchor = FishingConfig.anchorOf(id)
				t.expect(anchor ~= nil).toBe(true)
				local position = FishingConfig.spotPosition(i)
				t.expect(near((anchor :: any).x, position.x)).toBe(true)
				t.expect(near((anchor :: any).z, position.z)).toBe(true)
			end
			local invalids: { any } = {
				nil,
				3,
				{},
				"",
				"spot_",
				"spot_-1",
				"spot_6",
				"spot_01",
				"spot_x",
				"spot_0 ",
				"SPOT_0",
			}
			for _, value in invalids do
				t.expect(FishingConfig.spotIndex(value)).toBe(nil)
				t.expect(FishingConfig.anchorOf(value)).toBe(nil)
			end
		end)

		t.it("isFiniteVec3 rechaza NaN, infinitos y no-tablas", function()
			t.expect(FishingConfig.isFiniteVec3({ x = 1, y = 2, z = 3 })).toBe(true)
			t.expect(FishingConfig.isFiniteVec3({ x = 0 / 0, y = 0, z = 0 })).toBe(false)
			t.expect(FishingConfig.isFiniteVec3({ x = 0, y = math.huge, z = 0 })).toBe(false)
			t.expect(FishingConfig.isFiniteVec3({ x = 0, y = 0, z = -math.huge })).toBe(false)
			t.expect(FishingConfig.isFiniteVec3({ x = 0, y = 0 })).toBe(false)
			t.expect(FishingConfig.isFiniteVec3({ x = "1", y = 0, z = 0 })).toBe(false)
			t.expect(FishingConfig.isFiniteVec3(nil)).toBe(false)
			t.expect(FishingConfig.isFiniteVec3(5)).toBe(false)
		end)

		t.it("distanceXZ ignora Y", function()
			local a = { x = 0, y = 0, z = 0 }
			local b = { x = 3, y = 100, z = 4 }
			t.expect(near(FishingConfig.distanceXZ(a, b), 5)).toBe(true)
		end)

		t.it("isAtSpot valida zona con distancia horizontal y posición finita", function()
			local anchor = FishingConfig.spotPosition(2)
			t.expect(FishingConfig.isAtSpot("spot_2", anchor)).toBe(true)
			t.expect(FishingConfig.isAtSpot("spot_2", { x = anchor.x + 5, y = 0, z = anchor.z }))
				.toBe(true)
			t.expect(FishingConfig.isAtSpot("spot_2", { x = anchor.x + 5.6, y = 0, z = anchor.z }))
				.toBe(false)
			-- La Y no resta radio (el HRP va flotando sobre el piso).
			t.expect(FishingConfig.isAtSpot("spot_2", { x = anchor.x, y = 50, z = anchor.z }))
				.toBe(true)
			t.expect(FishingConfig.isAtSpot("spot_2", nil)).toBe(false)
			t.expect(FishingConfig.isAtSpot("spot_2", { x = 0 / 0, y = 0, z = anchor.z }))
				.toBe(false)
			t.expect(FishingConfig.isAtSpot("spot_2", { x = math.huge, y = 0, z = anchor.z }))
				.toBe(false)
			t.expect(FishingConfig.isAtSpot("spot_9", anchor)).toBe(false)
			t.expect(FishingConfig.isAtSpot(nil, anchor)).toBe(false)
		end)

		t.it("el spawn queda fuera de la orilla y dentro de la huella", function()
			local position = FishingConfig.Spawn.position
			local radius = math.sqrt(position.x * position.x + position.z * position.z)
			t.expect(near(radius, FishingConfig.Spawn.radius)).toBe(true)
			t.expect(radius > FishingConfig.World.shoreOuterRadius).toBe(true)
			t.expect(radius <= FishingConfig.World.footprintRadius).toBe(true)
		end)
	end)

	t.describe("FishingConfig invariantes de capacidad (R3)", function()
		local positions = {}
		for i = 0, FishingConfig.Spots.count - 1 do
			positions[i + 1] = FishingConfig.spotPosition(i)
		end

		t.it("la cuerda mínima entre spots es >= 11 y ningún par coincide", function()
			local minDistance = math.huge
			for i = 1, #positions do
				for j = i + 1, #positions do
					local distance = FishingConfig.distanceXZ(positions[i], positions[j])
					t.expect(distance > 0).toBe(true)
					if distance < minDistance then
						minDistance = distance
					end
				end
			end
			t.expect(minDistance >= 11).toBe(true)
			-- Adyacentes: 2 * 11.5 * sin(pi/6) = 11.5
			local adjacent = FishingConfig.distanceXZ(positions[1], positions[2])
			t.expect(near(adjacent, 11.5, 1e-6)).toBe(true)
		end)

		t.it("las boyas adyacentes quedan a >= 8 y alcanzables desde su spot", function()
			local bobbers = {}
			for i = 0, FishingConfig.Spots.count - 1 do
				bobbers[i + 1] = FishingConfig.bobberPosition(i)
			end
			local minBobber = math.huge
			for i = 1, #bobbers do
				for j = i + 1, #bobbers do
					local distance = FishingConfig.distanceXZ(bobbers[i], bobbers[j])
					t.expect(distance > 0).toBe(true)
					if distance < minBobber then
						minBobber = distance
					end
				end
			end
			t.expect(minBobber >= 8 - 1e-6).toBe(true)
			for i = 1, FishingConfig.Spots.count do
				local reach = FishingConfig.distanceXZ(positions[i], bobbers[i])
				t.expect(reach <= FishingConfig.Bobber.maxReach).toBe(true)
			end
			local ring = FishingConfig.Spots.ringRadius
			t.expect(math.abs(ring - FishingConfig.Bobber.radius) <= FishingConfig.Bobber.maxReach)
				.toBe(true)
			t.expect(ring - FishingConfig.Bobber.maxReach > 0).toBe(true)
		end)

		t.it("a lo sumo un ancla entra en el radio de interacción", function()
			local radius = FishingConfig.Spots.interactionRadius
			-- interactionRadius < cuerda / 2 => no hay dos anclas en alcance a la vez.
			t.expect(radius < 11.5 / 2).toBe(true)
			for i = 1, #positions do
				local inRange = 0
				for j = 1, #positions do
					if FishingConfig.distanceXZ(positions[i], positions[j]) <= radius then
						inRange += 1
					end
				end
				t.expect(inRange).toBe(1)
			end
		end)
	end)

	t.describe("mundo greybox generado (R2)", function()
		t.it(
			"build() es determinístico y coincide byte a byte con el .rbxmx versionado",
			function()
				local first = greybox.build()
				local second = greybox.build()
				t.expect(type(first)).toBe("string")
				t.expect(#first > 0).toBe(true)
				t.expect(first == second).toBe(true)
				local versioned = fs.readFile("src/Workspace/GreyboxWorld.rbxmx")
				t.expect(first == versioned).toBe(true)
			end
		)

		t.it("deserializa GreyboxWorld con 6 spots con prompt y sin Terrain ni scripts", function()
			local xml = greybox.build()
			local models = roblox.deserializeModel(xml, "xml")
			t.expect(#models).toBe(1)
			local world = models[1]
			t.expect(world.Name).toBe("GreyboxWorld")
			t.expect(world.ClassName).toBe("Model")

			local spotCount = 0
			local terrainCount = 0
			local scriptCount = 0
			local partCount = 0
			local unanchored = 0
			local function walk(inst: any): ()
				for _, child in inst:GetChildren() do
					if child.ClassName == "Terrain" then
						terrainCount += 1
					end
					if
						child.ClassName == "Script"
						or child.ClassName == "LocalScript"
						or child.ClassName == "ModuleScript"
					then
						scriptCount += 1
					end
					if string.match(child.Name, "^Spot_%d+$") then
						spotCount += 1
					end
					if child.ClassName == "Part" then
						partCount += 1
						if child.Anchored ~= true then
							unanchored += 1
						end
					end
					walk(child)
				end
			end
			walk(world)
			t.expect(spotCount).toBe(FishingConfig.Spots.count)
			t.expect(terrainCount).toBe(0)
			t.expect(scriptCount).toBe(0)
			t.expect(partCount).toBe(3 + FishingConfig.Spots.count)
			t.expect(unanchored).toBe(0)

			-- Deriva de config: cada marcador coincide posición a posición con spotPosition(i).
			for i = 0, FishingConfig.Spots.count - 1 do
				local marker = world:FindFirstChild("Spot_" .. tostring(i))
				t.expect(marker ~= nil).toBe(true)
				t.expect(marker.ClassName).toBe("Part")
				t.expect(marker:GetAttribute("SpotId")).toBe(FishingConfig.spotId(i))
				local expected = FishingConfig.spotPosition(i)
				local position = marker.CFrame.Position
				t.expect(near(position.X, expected.x, 1e-4)).toBe(true)
				t.expect(near(position.Z, expected.z, 1e-4)).toBe(true)
				t.expect(near(position.Y, FishingConfig.Spots.markerThickness / 2, 1e-4)).toBe(true)
				t.expect(marker.Anchored).toBe(true)
				t.expect(marker.CanCollide).toBe(false)
				t.expect(marker.Shape == roblox.Enum.PartType.Cylinder).toBe(true)
				t.expect(marker.Material == roblox.Enum.Material.SmoothPlastic).toBe(true)
				t.expect(near(marker.Size.X, FishingConfig.Spots.markerThickness, 1e-4)).toBe(true)
				t.expect(near(marker.Size.Y, FishingConfig.Spots.markerRadius * 2, 1e-4)).toBe(true)
				t.expect(near(marker.Size.Z, FishingConfig.Spots.markerRadius * 2, 1e-4)).toBe(true)
				t.expect(marker.Color == roblox.Color3.fromHex(FishingConfig.Palette.marker.color))
					.toBe(true)

				local prompt = marker:FindFirstChild("Prompt")
				t.expect(prompt ~= nil).toBe(true)
				t.expect(prompt.ClassName).toBe("ProximityPrompt")
				t.expect(prompt.ActionText).toBe(FishingConfig.Prompt.actionText)
				t.expect(prompt.ObjectText).toBe(FishingConfig.Prompt.objectText)
				t.expect(prompt.HoldDuration).toBe(FishingConfig.Prompt.holdDuration)
				t.expect(prompt.MaxActivationDistance).toBe(FishingConfig.Spots.interactionRadius)
				t.expect(prompt.RequiresLineOfSight).toBe(false)
				t.expect(prompt.KeyboardKeyCode == roblox.Enum.KeyCode.E).toBe(true)
			end
		end)

		t.it("spawn, pradera, arena y laguna coinciden con la config", function()
			local models = roblox.deserializeModel(greybox.build(), "xml")
			local world = models[1]

			local spawn = world:FindFirstChild("SpawnLocation")
			t.expect(spawn ~= nil).toBe(true)
			t.expect(spawn.ClassName).toBe("SpawnLocation")
			local spawnPosition = spawn.CFrame.Position
			t.expect(near(spawnPosition.X, FishingConfig.Spawn.position.x, 1e-4)).toBe(true)
			t.expect(near(spawnPosition.Y, FishingConfig.Spawn.position.y, 1e-4)).toBe(true)
			t.expect(near(spawnPosition.Z, FishingConfig.Spawn.position.z, 1e-4)).toBe(true)
			t.expect(near(spawn.Size.X, FishingConfig.Spawn.size.x, 1e-4)).toBe(true)
			t.expect(near(spawn.Size.Y, FishingConfig.Spawn.size.y, 1e-4)).toBe(true)
			t.expect(near(spawn.Size.Z, FishingConfig.Spawn.size.z, 1e-4)).toBe(true)
			t.expect(spawn.Anchored).toBe(true)
			t.expect(spawn.Neutral).toBe(true)

			local meadow = world:FindFirstChild("Meadow")
			t.expect(meadow ~= nil).toBe(true)
			t.expect(meadow.Material == roblox.Enum.Material.Grass).toBe(true)
			t.expect(meadow.CanCollide).toBe(true)
			t.expect(near(meadow.CFrame.Position.Y, -1, 1e-4)).toBe(true)
			t.expect(near(meadow.Size.X, FishingConfig.World.meadowThickness, 1e-4)).toBe(true)
			t.expect(near(meadow.Size.Y, FishingConfig.World.meadowRadius * 2, 1e-4)).toBe(true)
			t.expect(near(meadow.Size.Z, FishingConfig.World.meadowRadius * 2, 1e-4)).toBe(true)

			local sand = world:FindFirstChild("SandBank")
			t.expect(sand ~= nil).toBe(true)
			t.expect(sand.Material == roblox.Enum.Material.Sand).toBe(true)
			t.expect(near(sand.CFrame.Position.Y, 0.1, 1e-4)).toBe(true)
			t.expect(near(sand.Size.X, FishingConfig.World.sandThickness, 1e-4)).toBe(true)
			t.expect(near(sand.Size.Y, FishingConfig.World.shoreOuterRadius * 2, 1e-4)).toBe(true)

			local water = world:FindFirstChild("PondWater")
			t.expect(water ~= nil).toBe(true)
			t.expect(water.Material == roblox.Enum.Material.Glass).toBe(true)
			t.expect(water.CanCollide).toBe(false)
			t.expect(near(water.Transparency, 0.35, 1e-4)).toBe(true)
			t.expect(near(water.CFrame.Position.Y, 0.15, 1e-4)).toBe(true)
			t.expect(near(water.Size.X, FishingConfig.World.waterThickness, 1e-4)).toBe(true)
			t.expect(near(water.Size.Y, FishingConfig.World.waterRadius * 2, 1e-4)).toBe(true)
			t.expect(near(water.Size.Z, FishingConfig.World.waterRadius * 2, 1e-4)).toBe(true)
			-- Tope del agua en waterTopY.
			t.expect(
				near(
					water.CFrame.Position.Y + water.Size.X / 2,
					FishingConfig.World.waterTopY,
					1e-4
				)
			)
				.toBe(true)
		end)
	end)

	return results
end

return { run = run }
