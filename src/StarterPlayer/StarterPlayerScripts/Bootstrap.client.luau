--!strict
-- Único LocalScript de cliente: composition root del cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

print(string.format("[%s] cliente iniciado v%s", GameConfig.Name, GameConfig.Version))
