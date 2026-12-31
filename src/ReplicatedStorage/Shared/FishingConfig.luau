--!strict
-- Configuración pura y congelada de la pesca: mundo greybox, spots, boya, spawn, ciclo y rate.
-- Módulo PURO (corre igual en Roblox y en Lune): sin APIs de Roblox, sin reloj ni RNG global.
-- Materiales y colores viajan como strings porque el núcleo no puede tocar `Enum` ni `Color3`;
-- cada adaptador (generador Lune del mundo / cliente) los convierte al materializar.

export type Vec3 = { x: number, y: number, z: number }

local World = {
	waterRadius = 9,
	shoreInnerRadius = 9,
	shoreOuterRadius = 13,
	meadowRadius = 30,
	footprintRadius = 26,
	groundY = 0,
	sandTopY = 0.2,
	waterTopY = 0.3,
	waterThickness = 0.3,
	sandThickness = 0.2,
	meadowThickness = 2,
}

local Spots = {
	count = 6,
	ringRadius = 11.5,
	startAngleDeg = 0,
	stepDeg = 60,
	anchorY = 0.5,
	interactionRadius = 5.5,
	markerRadius = 2.2,
	markerThickness = 0.2,
}

local Bobber = {
	radius = 8,
	maxReach = 6.5,
}

local Spawn = {
	position = { x = 0, y = 0.5, z = 15 },
	radius = 15,
	size = { x = 6, y = 1, z = 6 },
}

local Cycle = {
	waitMinMs = 2000,
	waitMaxMs = 3000,
	biteWindowMs = 2000,
	cooldownMs = 1000,
}

local Rate = {
	capacity = 6,
	refillPerSecond = 3,
	notifyThrottleMs = 1000,
}

local Prompt = {
	actionText = "Pescar",
	objectText = "Spot de pesca",
	holdDuration = 0,
	keyboardKey = "E",
}

local Palette = {
	grass = { color = "#5FA352", material = "Grass" },
	sand = { color = "#E3D2A2", material = "Sand" },
	water = { color = "#4FB3D9", material = "Glass", transparency = 0.35 },
	marker = { color = "#F2A541", material = "SmoothPlastic" },
	spawn = { color = "#BFC7CF", material = "SmoothPlastic" },
	rod = { color = "#8B5A2B", material = "Wood" },
}

local function deepFreeze(value: any): any
	if type(value) ~= "table" then
		return value
	end
	for _, child in value do
		deepFreeze(child)
	end
	return table.freeze(value)
end

local function isFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local FishingConfig = {}

FishingConfig.World = World
FishingConfig.Spots = Spots
FishingConfig.Bobber = Bobber
FishingConfig.Spawn = Spawn
FishingConfig.Cycle = Cycle
FishingConfig.Rate = Rate
FishingConfig.Prompt = Prompt
FishingConfig.Palette = Palette
FishingConfig.ReelKeyCode = "F"

-- Ángulo (grados) del spot `i` sobre el anillo de spots.
function FishingConfig.spotAngleDeg(i: number): number
	return Spots.startAngleDeg + i * Spots.stepDeg
end

-- Ancla de validación/claim del spot `i`: sobre el anillo, a la altura del ancla.
function FishingConfig.spotPosition(i: number): Vec3
	local angle = math.rad(FishingConfig.spotAngleDeg(i))
	local radius = Spots.ringRadius
	return {
		x = radius * math.cos(angle),
		y = Spots.anchorY,
		z = radius * math.sin(angle),
	}
end

-- Posición objetivo de la boya del spot `i`: dentro de la laguna, a la altura del agua.
function FishingConfig.bobberPosition(i: number): Vec3
	local angle = math.rad(FishingConfig.spotAngleDeg(i))
	local radius = Bobber.radius
	return {
		x = radius * math.cos(angle),
		y = World.waterTopY,
		z = radius * math.sin(angle),
	}
end

function FishingConfig.spotId(i: number): string
	return "spot_" .. tostring(i)
end

-- Índice del spot a partir de su id canónico ("spot_0".."spot_5"); nil si no es válido.
function FishingConfig.spotIndex(spotId: any): number?
	if type(spotId) ~= "string" then
		return nil
	end
	local digits = string.match(spotId, "^spot_(%d+)$")
	if digits == nil then
		return nil
	end
	local index = tonumber(digits)
	if index == nil or index ~= math.floor(index) then
		return nil
	end
	if index < 0 or index >= Spots.count then
		return nil
	end
	if spotId ~= FishingConfig.spotId(index) then
		return nil
	end
	return index
end

function FishingConfig.anchorOf(spotId: any): Vec3?
	local index = FishingConfig.spotIndex(spotId)
	if index == nil then
		return nil
	end
	return FishingConfig.spotPosition(index)
end

function FishingConfig.isFiniteVec3(v: any): boolean
	if type(v) ~= "table" then
		return false
	end
	return isFiniteNumber(v.x) and isFiniteNumber(v.y) and isFiniteNumber(v.z)
end

-- Distancia horizontal (ignora Y): el HRP va ~2.5 studs arriba del piso y no debe restar radio.
function FishingConfig.distanceXZ(a: Vec3, b: Vec3): number
	local dx = a.x - b.x
	local dz = a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- Predicado de zona (R8): posición finita y a <= interactionRadius del ancla del spot.
function FishingConfig.isAtSpot(spotId: any, position: any): boolean
	local anchor = FishingConfig.anchorOf(spotId)
	if anchor == nil or not FishingConfig.isFiniteVec3(position) then
		return false
	end
	return FishingConfig.distanceXZ(anchor, position) <= Spots.interactionRadius
end

deepFreeze(FishingConfig)

return FishingConfig
