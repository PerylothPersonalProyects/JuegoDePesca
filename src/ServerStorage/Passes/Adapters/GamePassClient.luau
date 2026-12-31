--!strict
-- Adaptador de Game Passes: ownership EN VIVO y prompt de compra.
-- - La verdad de ownership es GetPassOwnershipAsync (pcall; error => nil => se niega acceso).
-- - La re-verificación post-compra VIVE ACÁ: `reverify` ignora `wasPurchased` y vuelve a
--   consultar ownership en vivo. Nunca se confía en el flag del evento.
-- - Servicio inyectado por parámetro (sin `game:GetService` acá): carga en Lune.

export type Ownership = {
	Owned: boolean,
	Active: boolean,
	EndTime: number?,
}

export type PlayerLike = {
	UserId: number,
}

export type GamePassClientDeps = {
	marketplaceService: any,
}

export type GamePassClient = {
	ownership: (PlayerLike, number) -> Ownership?,
	promptPurchase: (PlayerLike, number) -> boolean,
	reverify: (PlayerLike, number, boolean) -> Ownership?,
}

local GamePassClient = {}

function GamePassClient.new(deps: GamePassClientDeps): GamePassClient
	local marketplaceService = deps.marketplaceService

	-- Consulta ownership en vivo. Error de red/API => nil (deny).
	-- La API real recibe el objeto Player como primer argumento: GetPassOwnershipAsync(user, passId).
	local function ownership(player: PlayerLike, passId: number): Ownership?
		local ok, result = pcall(function()
			return marketplaceService:GetPassOwnershipAsync(player, passId)
		end)
		if not ok or type(result) ~= "table" then
			return nil
		end
		return result :: Ownership
	end

	local function promptPurchase(player: PlayerLike, passId: number): boolean
		local ok = pcall(function()
			return marketplaceService:PromptGamePassPurchase(player, passId)
		end)
		return ok
	end

	-- Re-verifica al terminar el prompt: `wasPurchased` se ignora a propósito.
	local function reverify(player: PlayerLike, passId: number, _wasPurchased: boolean): Ownership?
		return ownership(player, passId)
	end

	return {
		ownership = ownership,
		promptPurchase = promptPurchase,
		reverify = reverify,
	}
end

return GamePassClient
