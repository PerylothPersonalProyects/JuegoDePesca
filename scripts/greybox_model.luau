--!strict
-- Modelo del mundo greybox generado desde `Shared/FishingConfig.luau` (fuente única de números).
-- Módulo Lune (fuera de Rojo): `build()` devuelve el XML RBXMX determinístico del árbol.
-- Nada de esto corre en runtime: el `.rbxmx` versionado es el que Rojo sincroniza a Workspace.

local roblox = require("@lune/roblox")
local FishingConfig = require("../src/ReplicatedStorage/Shared/FishingConfig")

local greybox = {}

local function materialOf(name: string): any
	return (roblox.Enum.Material :: any)[name]
end

local function keyCodeOf(name: string): any
	return (roblox.Enum.KeyCode :: any)[name]
end

-- Cylinder de Roblox: eje en X => Size = (thickness, 2r, 2r) y se rota 90° en Z para pararlo.
local function makeCylinder(
	name: string,
	radius: number,
	thickness: number,
	centerX: number,
	centerY: number,
	centerZ: number,
	style: any,
	canCollide: boolean
): any
	local part = roblox.Instance.new("Part")
	part.Name = name
	part.Shape = roblox.Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = canCollide
	part.Material = materialOf(style.material)
	part.Color = roblox.Color3.fromHex(style.color)
	if style.transparency ~= nil then
		part.Transparency = style.transparency
	end
	part.Size = roblox.Vector3.new(thickness, radius * 2, radius * 2)
	part.CFrame = roblox.CFrame.new(centerX, centerY, centerZ)
		* roblox.CFrame.Angles(0, 0, math.rad(90))
	return part
end

function greybox.build(): string
	local config = FishingConfig
	local world = roblox.Instance.new("Model")
	world.Name = "GreyboxWorld"

	-- Pradera: tope en groundY (centro en groundY - meadowThickness / 2).
	local meadow = makeCylinder(
		"Meadow",
		config.World.meadowRadius,
		config.World.meadowThickness,
		0,
		config.World.groundY - config.World.meadowThickness / 2,
		0,
		config.Palette.grass,
		true
	)
	meadow.Parent = world

	-- Banco de arena: tope en sandTopY.
	local sand = makeCylinder(
		"SandBank",
		config.World.shoreOuterRadius,
		config.World.sandThickness,
		0,
		config.World.sandTopY - config.World.sandThickness / 2,
		0,
		config.Palette.sand,
		true
	)
	sand.Parent = world

	-- Laguna: Part Glass translúcida, sin colisión, tope en waterTopY.
	local water = makeCylinder(
		"PondWater",
		config.World.waterRadius,
		config.World.waterThickness,
		0,
		config.World.waterTopY - config.World.waterThickness / 2,
		0,
		config.Palette.water,
		false
	)
	water.Parent = world

	-- Marcadores de spot: pad + ProximityPrompt con el atributo SpotId.
	for i = 0, config.Spots.count - 1 do
		local position = config.spotPosition(i)
		local marker = makeCylinder(
			"Spot_" .. tostring(i),
			config.Spots.markerRadius,
			config.Spots.markerThickness,
			position.x,
			config.Spots.markerThickness / 2,
			position.z,
			config.Palette.marker,
			false
		)
		marker:SetAttribute("SpotId", config.spotId(i))

		local prompt = roblox.Instance.new("ProximityPrompt")
		prompt.Name = "Prompt"
		prompt.ActionText = config.Prompt.actionText
		prompt.ObjectText = config.Prompt.objectText
		prompt.HoldDuration = config.Prompt.holdDuration
		prompt.MaxActivationDistance = config.Spots.interactionRadius
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = keyCodeOf(config.Prompt.keyboardKey)
		prompt.Parent = marker

		marker.Parent = world
	end

	-- Spawn: en la posición de config, mirando por defecto hacia -Z (a la laguna).
	local spawnPosition = config.Spawn.position
	local spawnSize = config.Spawn.size
	local spawn = roblox.Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.CanCollide = true
	spawn.Material = materialOf(config.Palette.spawn.material)
	spawn.Color = roblox.Color3.fromHex(config.Palette.spawn.color)
	spawn.Size = roblox.Vector3.new(spawnSize.x, spawnSize.y, spawnSize.z)
	spawn.CFrame = roblox.CFrame.new(spawnPosition.x, spawnPosition.y, spawnPosition.z)
	spawn.Parent = world

	return roblox.serializeModel({ world }, "xml")
end

return greybox
