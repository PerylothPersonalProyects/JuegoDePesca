--!strict
-- Claims de spots (R7/R8): 1 spot = 1 jugador y 1 jugador = a lo sumo 1 spot.
-- Módulo PURO (corre igual en Roblox y en Lune): la geometría vive en FishingConfig.
-- Mapas `spotId -> userId` y `userId -> spotId` siempre consistentes.

export type SpotConfig = {
	spotIndex: (any) -> number?,
	isAtSpot: (any, any) -> boolean,
}

export type Claims = {
	claim: (string, number) -> (boolean, string?, string?),
	release: (number) -> string?,
	releaseSpot: (string) -> number?,
	owner: (string) -> number?,
	spotOf: (number) -> string?,
	isWithin: (any, any) -> boolean,
}

local SpotClaims = {}

function SpotClaims.new(config: SpotConfig): Claims
	local spotToUser: { [string]: number } = {}
	local userToSpot: { [number]: string } = {}

	local function claim(_self: any, spotId: string, userId: number): (boolean, string?, string?)
		if config.spotIndex(spotId) == nil then
			return false, "invalid", nil
		end
		local owner = spotToUser[spotId]
		if owner == userId then
			-- Re-trigger idempotente: sigue siendo suyo.
			return true, nil, nil
		end
		if owner ~= nil then
			return false, "spotBusy", nil
		end
		local previous = userToSpot[userId]
		if previous ~= nil then
			spotToUser[previous] = nil
			userToSpot[userId] = nil
		end
		spotToUser[spotId] = userId
		userToSpot[userId] = spotId
		return true, nil, previous
	end

	local function release(_self: any, userId: number): string?
		local spotId = userToSpot[userId]
		if spotId == nil then
			return nil
		end
		userToSpot[userId] = nil
		spotToUser[spotId] = nil
		return spotId
	end

	local function releaseSpot(_self: any, spotId: string): number?
		local userId = spotToUser[spotId]
		if userId == nil then
			return nil
		end
		spotToUser[spotId] = nil
		if userToSpot[userId] == spotId then
			userToSpot[userId] = nil
		end
		return userId
	end

	local function owner(_self: any, spotId: string): number?
		return spotToUser[spotId]
	end

	local function spotOf(_self: any, userId: number): string?
		return userToSpot[userId]
	end

	local function isWithin(_self: any, spotId: any, position: any): boolean
		return config.isAtSpot(spotId, position)
	end

	return {
		claim = claim,
		release = release,
		releaseSpot = releaseSpot,
		owner = owner,
		spotOf = spotOf,
		isWithin = isWithin,
	}
end

return SpotClaims
