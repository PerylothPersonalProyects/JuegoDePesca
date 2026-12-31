--!strict
-- Único Script de servidor: composition root.
-- Solo cablea servicios; la lógica de dominio vive en módulos (Core / Adapters).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

print(
	string.format(
		"[%s] servidor iniciado v%s (place %d)",
		GameConfig.Name,
		GameConfig.Version,
		game.PlaceId
	)
)
