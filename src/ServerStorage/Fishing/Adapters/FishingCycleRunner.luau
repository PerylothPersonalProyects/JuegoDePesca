--!strict
-- Adaptador Roblox del ciclo de pesca por jugador (R6/R8/R10 capa 4).
-- Junta HECHOS (perfil vivo, spot reclamado, posición del HRP, reloj real), deja que el núcleo
-- puro decida y después aplica: ÚNICO call-site de flow castLine (un roll por ciclo) y facts
-- privados por sendFact. Las conexiones de personaje son propias y se desconectan en destroy().
-- El reloj real entra como `nowMs` por hook; el núcleo puro nunca lo lee.

local Core = script.Parent.Parent:WaitForChild("Core")
local FishingSession = require(Core:WaitForChild("FishingSession"))
local FishingProtocol = require(Core:WaitForChild("FishingProtocol"))

-- Prune de zona (R7/R8): cada 0.1 s, si el dueño se alejó de su spot se libera y cancela.
local PRUNE_INTERVAL_SECONDS = 0.1

export type RunnerHooks = {
	getProfileSession: () -> any?,
	flow: any,
	claims: any,
	budget: any,
	sendFact: (any) -> (),
	nowMs: () -> number,
	rng: () -> number,
}

export type RunnerDeps = {
	player: Player,
	config: any,
	hooks: RunnerHooks,
}

export type Runner = {
	start: (any) -> (),
	destroy: (any) -> (),
	onPromptTriggered: (any, any) -> (),
	onRequest: (any, any) -> (),
	tick: (any, number, number) -> (),
}

local FishingCycleRunner = {}

function FishingCycleRunner.new(deps: RunnerDeps): Runner
	local player = deps.player
	local config = deps.config
	local hooks = deps.hooks
	local claims = hooks.claims
	local budget = hooks.budget
	local clock = hooks.nowMs
	local notifyThrottleMs = config.Rate.notifyThrottleMs
	local userId = player.UserId

	local machine = FishingSession.new({ config = config, rng = hooks.rng })

	local connections: { RBXScriptConnection } = {}
	local diedConnection: RBXScriptConnection? = nil
	local lastRateNoticeMs: number? = nil
	local promptSeq = 0
	local pruneAccumulator = 0

	local function send(fact: any): ()
		hooks.sendFact(fact)
	end

	local function sendError(code: string, requestId: string?): ()
		send(FishingProtocol.errorFact(code, requestId))
	end

	-- Traduce un evento de la máquina pura a un fact del protocolo (siempre por builders).
	local function applyEvent(event: any): ()
		if event == nil then
			return
		end
		if event.kind == "state" then
			send(FishingProtocol.stateFact(event.phase, event.requestId, event.spotId))
		elseif event.kind == "result" then
			send(FishingProtocol.resultFact(event.outcome, event.requestId, {
				rarity = event.rarity,
				weightKg = event.weightKg,
				skinId = event.skinId,
				totalKg = event.totalKg,
			}))
		elseif event.kind == "escaped" then
			send(FishingProtocol.resultFact("escaped", event.requestId))
		elseif event.kind == "error" then
			send(FishingProtocol.errorFact(event.code, event.requestId))
		end
	end

	local function currentPosition(): { x: number, y: number, z: number }?
		local character = player.Character
		if character == nil then
			return nil
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		if root == nil then
			return nil
		end
		local position = (root :: any).Position
		if typeof(position) ~= "Vector3" then
			return nil
		end
		return { x = position.X, y = position.Y, z = position.Z }
	end

	local function cancelCycle(): ()
		local event = machine:cancel()
		if event ~= nil then
			applyEvent(event)
		end
	end

	-- Pérdida de personaje (muerte, respawn, CharacterRemoving): libera el claim e invalida
	-- el token del ciclo en vuelo; un resultado tardío ya no puede commitear.
	local function onCharacterLost(): ()
		claims:release(userId)
		cancelCycle()
	end

	-- Descarta un ciclo en vuelo sin tocar perfil: invalida el token y vuelve a idle.
	local function discard(): ()
		local event = machine:cancel()
		if event ~= nil then
			applyEvent(event)
		end
	end

	-- Único lugar con roll: se llama sólo con la orden `resolve` de la máquina (1 por ciclo).
	local function resolve(order: any): ()
		local profileSession = hooks.getProfileSession()
		if profileSession == nil or profileSession.blocked then
			discard()
			return
		end
		-- Puede ceder ownership: después del yield se re-valida sesión y jugador.
		local capture = hooks.flow.castLine(profileSession)
		if hooks.getProfileSession() ~= profileSession or player.Parent == nil then
			discard()
			return
		end
		local completion = machine:complete(order.token, clock(), capture)
		if not completion.committed then
			return
		end
		for _, event in completion.events or {} do
			applyEvent(event)
		end
	end

	local function onPromptTriggered(_self: any, spotId: any): ()
		if config.spotIndex(spotId) == nil then
			sendError("invalid", nil)
			return
		end
		local position = currentPosition()
		if not claims:isWithin(spotId, position) then
			sendError("notAtSpot", nil)
			return
		end
		local ok, code, previous = claims:claim(spotId, userId)
		if not ok then
			sendError(code or "invalid", nil)
			return
		end
		if previous ~= nil then
			-- Reclamó otro spot: el ciclo anterior (si había) ya no corresponde.
			cancelCycle()
		end
		if machine:state().phase ~= "idle" then
			-- Re-trigger idempotente del mismo spot con ciclo en vuelo: nada que hacer.
			return
		end
		local now = clock()
		if not budget:take(userId, now) then
			-- El prompt también pasa por el rate budget (R11); excedido = silencio.
			return
		end
		local profileSession = hooks.getProfileSession()
		local ready = profileSession ~= nil and profileSession.blocked ~= true
		promptSeq += 1
		local result = machine:cast(now, {
			requestId = "prompt_" .. tostring(promptSeq),
			spotId = spotId,
			ready = ready,
		})
		if result.ok then
			for _, event in result.events or {} do
				applyEvent(event)
			end
		else
			sendError(result.code or "invalid", nil)
		end
	end

	-- Pipeline en capas (R10): 1) rate, 2-3) forma/allowlist, 4) estado de juego.
	local function onRequest(_self: any, raw: any): ()
		local now = clock()
		if not budget:take(userId, now) then
			if lastRateNoticeMs == nil or now - lastRateNoticeMs >= notifyThrottleMs then
				lastRateNoticeMs = now
				sendError("rateLimited", nil)
			end
			return
		end
		local parsed = FishingProtocol.parseRequest(raw)
		if not parsed.ok then
			sendError("invalid", nil)
			return
		end
		local requestId = parsed.requestId
		local profileSession = hooks.getProfileSession()
		if profileSession == nil then
			return
		end
		if profileSession.blocked then
			sendError("blocked", requestId)
			return
		end
		local spotId = claims:spotOf(userId)
		if parsed.action == "cast" then
			local position = currentPosition()
			if spotId == nil or position == nil or not claims:isWithin(spotId, position) then
				sendError("notAtSpot", requestId)
				return
			end
			local result = machine:cast(now, {
				requestId = requestId or "",
				spotId = spotId,
				ready = true,
			})
			if result.ok then
				for _, event in result.events or {} do
					applyEvent(event)
				end
			else
				sendError(result.code or "invalid", requestId)
			end
			return
		end
		-- action == "reel" (allowlist ya garantizada por el parser).
		local outcome = machine:reel(now)
		if outcome.action == "resolve" then
			resolve(outcome)
			return
		end
		for _, event in outcome.events or {} do
			applyEvent(event)
		end
		sendError(outcome.code or "notReady", requestId)
	end

	local function step(_self: any, nowMs: number, dt: number): ()
		local event = machine:advance(nowMs)
		if event ~= nil then
			applyEvent(event)
		end
		pruneAccumulator += dt or 0
		if pruneAccumulator >= PRUNE_INTERVAL_SECONDS then
			pruneAccumulator = 0
			local spotId = claims:spotOf(userId)
			if spotId ~= nil then
				local position = currentPosition()
				if position == nil or not claims:isWithin(spotId, position) then
					claims:release(userId)
					cancelCycle()
				end
			end
		end
	end

	local function bindCharacter(character: any): ()
		if diedConnection ~= nil then
			diedConnection:Disconnect()
			diedConnection = nil
		end
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid == nil then
			humanoid = character:WaitForChild("Humanoid", 5)
		end
		if humanoid ~= nil then
			diedConnection = humanoid.Died:Connect(function()
				onCharacterLost()
			end)
		end
	end

	local function start(_self: any): ()
		local character = player.Character
		if character ~= nil then
			bindCharacter(character)
		end
		table.insert(
			connections,
			player.CharacterAdded:Connect(function(child: any)
				bindCharacter(child)
				onCharacterLost()
			end)
		)
		table.insert(
			connections,
			player.CharacterRemoving:Connect(function()
				onCharacterLost()
			end)
		)
	end

	local function destroy(_self: any): ()
		cancelCycle()
		claims:release(userId)
		budget:reset(userId)
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if diedConnection ~= nil then
			diedConnection:Disconnect()
			diedConnection = nil
		end
	end

	return {
		start = start,
		destroy = destroy,
		onPromptTriggered = onPromptTriggered,
		onRequest = onRequest,
		tick = step,
	}
end

return FishingCycleRunner
