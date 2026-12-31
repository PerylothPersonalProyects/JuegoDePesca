--!strict
-- Único LocalScript de cliente: composition root de input, HUD, visuales y feedback.
-- El cliente sólo manda intención (cast/reel por FishingRequest) y pinta los facts privados
-- que llegan por FishingUpdate. No decide capturas ni zonas: todo eso es server-side.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local FishingConfig = require(Shared:WaitForChild("FishingConfig"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestRemote = remotes:WaitForChild("FishingRequest") :: RemoteEvent
local updateRemote = remotes:WaitForChild("FishingUpdate") :: RemoteEvent

local fishingModules = script.Parent:WaitForChild("Fishing")
local Input = require(fishingModules:WaitForChild("Input"))
local Hud = require(fishingModules:WaitForChild("Hud"))
local Visuals = require(fishingModules:WaitForChild("Visuals"))
local Feedback = require(fishingModules:WaitForChild("Feedback"))

local player = Players.LocalPlayer

local hud = Hud.new({ player = player })
local visuals = Visuals.new({ player = player, config = FishingConfig })
local feedback = Feedback.new({ config = FishingConfig })
local inputController = Input.new({
	player = player,
	request = requestRemote,
	config = FishingConfig,
})

-- Facts del server (sólo al dueño): cada módulo se actualiza desde el mismo fact.
updateRemote.OnClientEvent:Connect(function(fact: any)
	hud:apply(fact)
	visuals:apply(fact)
	feedback:apply(fact)
	inputController:apply(fact)
end)

-- Respawn: el HUD vuelve a idle sin esperar fact; la caña se reconstruye en el personaje nuevo.
player.CharacterAdded:Connect(function()
	hud:reset()
	visuals:reset()
	inputController:reset()
end)

print(string.format("[%s] cliente iniciado v%s", GameConfig.Name, GameConfig.Version))
