--!strict
-- Fake del cliente de Game Passes para tests offline (mismo contrato que GamePassClient).
-- Ownership configurable por jugador/pase, falla inyectable (devuelve nil = deny),
-- prompts registrados y contador de consultas en vivo.

local FakePassClient = {}

type Ownership = {
	Owned: boolean,
	Active: boolean,
	EndTime: number?,
}

export type FakeClient = {
	ownership: (any, number) -> Ownership?,
	promptPurchase: (any, number) -> boolean,
	reverify: (any, number, boolean) -> Ownership?,
	setOwnership: (number, number, Ownership?) -> (),
	setFail: (boolean) -> (),
	setPromptResult: (boolean) -> (),
	getOwnershipCalls: () -> number,
	getPrompts: () -> { { userId: number, passId: number } },
}

local function assertPlayer(player: any, method: string): ()
	local isPlayer = type(player) == "userdata"
		or (type(player) == "table" and type(player.UserId) == "number")
	if not isPlayer then
		error(string.format("%s exige un Player como primer argumento (con UserId)", method), 0)
	end
end

local function copyOwnership(ownership: Ownership?): Ownership?
	if ownership == nil then
		return nil
	end
	local copy: Ownership = { Owned = ownership.Owned, Active = ownership.Active }
	if ownership.EndTime ~= nil then
		copy.EndTime = ownership.EndTime
	end
	return copy
end

function FakePassClient.new(): FakeClient
	local ownershipByUser: { [number]: { [number]: Ownership } } = {}
	local fail = false
	local promptResult = true
	local ownershipCalls = 0
	local prompts: { { userId: number, passId: number } } = {}

	local function ownership(player: any, passId: number): Ownership?
		-- Igual que la API real: el primer argumento es el objeto Player (no un UserId).
		assertPlayer(player, "FakePassClient.ownership")
		ownershipCalls += 1
		if fail then
			return nil
		end
		local byUser = ownershipByUser[player.UserId]
		if byUser == nil then
			return nil
		end
		return copyOwnership(byUser[passId])
	end

	local function promptPurchase(player: any, passId: number): boolean
		assertPlayer(player, "FakePassClient.promptPurchase")
		table.insert(prompts, { userId = player.UserId, passId = passId })
		return promptResult
	end

	-- Igual que el cliente real: `wasPurchased` se ignora y se consulta en vivo.
	local function reverify(player: any, passId: number, _wasPurchased: boolean): Ownership?
		return ownership(player, passId)
	end

	local function setOwnership(userId: number, passId: number, value: Ownership?): ()
		local byUser = ownershipByUser[userId]
		if byUser == nil then
			byUser = {}
			ownershipByUser[userId] = byUser
		end
		byUser[passId] = copyOwnership(value) :: any
	end

	local function setFail(value: boolean): ()
		fail = value
	end

	local function setPromptResult(value: boolean): ()
		promptResult = value
	end

	local function getOwnershipCalls(): number
		return ownershipCalls
	end

	local function getPrompts(): { { userId: number, passId: number } }
		local copies: { { userId: number, passId: number } } = {}
		for _, prompt in prompts do
			table.insert(copies, { userId = prompt.userId, passId = prompt.passId })
		end
		return copies
	end

	return {
		ownership = ownership,
		promptPurchase = promptPurchase,
		reverify = reverify,
		setOwnership = setOwnership,
		setFail = setFail,
		setPromptResult = setPromptResult,
		getOwnershipCalls = getOwnershipCalls,
		getPrompts = getPrompts,
	}
end

return FakePassClient
