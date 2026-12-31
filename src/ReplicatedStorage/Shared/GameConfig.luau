--!strict
-- Configuración base compartida por todo el juego.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni aleatoriedad.
-- Debe poder ejecutarse igual en Roblox y en Lune (tests offline).

export type GameConfig = {
	Name: string,
	DisplayName: string,
	Version: string,
}

local GameConfig: GameConfig = {
	Name = "JuegoDePesca",
	DisplayName = "Pesca Divertida",
	Version = "0.1.0",
}

table.freeze(GameConfig)

return GameConfig
