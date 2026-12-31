--!strict
-- Input del cliente (R13): la tecla F (`config.ReelKeyCode`) manda intención mínima al server.
-- La fase se conoce SÓLO por facts: bite -> reel, idle -> cast; wait/sin personaje -> nada.
-- El prompt E no se toca acá (lo maneja el server en el Triggered). Sin predicción de capturas.

local UserInputService = game:GetService("UserInputService")
local ClientIntent = require(script.Parent:WaitForChild("ClientIntent"))

export type InputDeps = {
	player: Player,
	request: RemoteEvent,
	config: any,
}

export type InputController = {
	apply: (any, any) -> (),
	reset: (any) -> (),
	destroy: (any) -> (),
}

local Input = {}

function Input.new(deps: InputDeps): InputController
	local player = deps.player
	local request = deps.request
	local keyCode = (Enum.KeyCode :: any)[deps.config.ReelKeyCode]
	local phase = "idle"
	local counter = 0

	local connection: RBXScriptConnection? = UserInputService.InputBegan:Connect(
		function(input: InputObject, processed: boolean)
			if processed then
				return
			end
			if input.KeyCode ~= keyCode then
				return
			end
			if player.Character == nil then
				return
			end
			local action: string? = nil
			if phase == "bite" then
				action = "reel"
			elseif phase == "idle" then
				action = "cast"
			end
			if action == nil then
				return
			end
			counter += 1
			local intent = ClientIntent.build(action, ClientIntent.nextRequestId(counter))
			if intent ~= nil then
				request:FireServer(intent)
			end
		end
	)

	local function apply(_self: any, fact: any): ()
		if type(fact) ~= "table" then
			return
		end
		if fact.kind == "state" then
			if fact.phase == "wait" or fact.phase == "bite" or fact.phase == "idle" then
				phase = fact.phase
			end
		elseif fact.kind == "result" then
			phase = "idle"
		elseif fact.kind == "error" then
			if fact.code == "blocked" then
				phase = "idle"
			end
		end
	end

	local function reset(_self: any): ()
		phase = "idle"
	end

	local function destroy(_self: any): ()
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
	end

	return {
		apply = apply,
		reset = reset,
		destroy = destroy,
	}
end

return Input
