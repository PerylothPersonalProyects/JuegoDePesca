--!strict
-- Único Script de servidor: composition root.
-- Solo instancia servicios reales y cablea módulos (Core puro + Adapters + FishingFlow).
-- La lógica de dominio y la re-verificación post-compra viven en los módulos, no acá.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local RunService = game:GetService("RunService")

local analyticsOk, analyticsService = pcall(function()
	return game:GetService("AnalyticsService")
end)

-- Require por ruta de instancia (WaitForChild) para no depender del orden de carga.
local function requireAt(root: Instance, segments: { string }): any
	local node: Instance = root
	for _, segment in segments do
		node = node:WaitForChild(segment)
	end
	return require(node :: any)
end

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = requireAt(Shared, { "GameConfig" })
local FishingConfig = requireAt(Shared, { "FishingConfig" })
local SkinCatalog = requireAt(Shared, { "Passes", "SkinCatalog" })

local FishingRules = requireAt(ServerStorage, { "Fishing", "Core", "FishingRules" })
local FishingFlow = requireAt(ServerStorage, { "Fishing", "Core", "FishingFlow" })
local SpotClaims = requireAt(ServerStorage, { "Fishing", "Core", "SpotClaims" })
local RateBudget = requireAt(ServerStorage, { "Fishing", "Core", "RateBudget" })
local FishingCycleRunner = requireAt(ServerStorage, { "Fishing", "Adapters", "FishingCycleRunner" })
local ProfileSchema = requireAt(ServerStorage, { "Profiles", "Core", "ProfileSchema" })
local ProfilePolicy = requireAt(ServerStorage, { "Profiles", "Core", "ProfilePolicy" })
local DataStoreProfileStore =
	requireAt(ServerStorage, { "Profiles", "Adapters", "DataStoreProfileStore" })
local PassLookup = requireAt(ServerStorage, { "Passes", "Core", "PassLookup" })
local GamePassClient = requireAt(ServerStorage, { "Passes", "Adapters", "GamePassClient" })
local LeaderboardAggregate =
	requireAt(ServerStorage, { "Leaderboards", "Core", "LeaderboardAggregate" })
local MemoryLeaderboard =
	requireAt(ServerStorage, { "Leaderboards", "Adapters", "MemoryLeaderboard" })
local OrderedDataStoreLeaderboard =
	requireAt(ServerStorage, { "Leaderboards", "Adapters", "OrderedDataStoreLeaderboard" })
local AnalyticsPlan = requireAt(ServerStorage, { "Analytics", "Core", "AnalyticsPlan" })
local AnalyticsEventSink =
	requireAt(ServerStorage, { "Analytics", "Adapters", "AnalyticsEventSink" })

-- Ventanas de guardado y ranking global.
local FLUSH_INTERVAL = 90
local FLUSH_JITTER = 15
local GLOBAL_FLUSH_INTERVAL = 130
local GLOBAL_MIN_INTERVAL = 120
local CLOSE_BUDGET_SECONDS = 20
-- Backoff del reintento de load para sesiones bloqueadas por error de DataStore.
local LOAD_RETRY_BASE_DELAY = 5
local LOAD_RETRY_MAX_DELAY = 60

-- Adaptadores con servicios reales inyectados.
local profileStore = DataStoreProfileStore.new({
	dataStoreService = DataStoreService,
	schema = ProfileSchema,
	policy = ProfilePolicy,
})
local memoryLeaderboard = MemoryLeaderboard.new({
	aggregate = LeaderboardAggregate,
})
local passClient = GamePassClient.new({
	marketplaceService = MarketplaceService,
})
local analyticsSink = AnalyticsEventSink.new({
	analyticsService = if analyticsOk then analyticsService else nil,
})
local globalLeaderboard = OrderedDataStoreLeaderboard.new({
	orderedDataStore = DataStoreService:GetOrderedDataStore("PlayerTotals"),
	aggregate = LeaderboardAggregate,
	now = function()
		return os.time()
	end,
	minIntervalSeconds = GLOBAL_MIN_INTERVAL,
})

local flow = FishingFlow.new({
	rules = FishingRules,
	schema = ProfileSchema,
	policy = ProfilePolicy,
	passLookup = PassLookup,
	analyticsPlan = AnalyticsPlan,
	catalog = SkinCatalog,
	profileStore = profileStore,
	leaderboard = memoryLeaderboard,
	passClient = passClient,
	sink = analyticsSink,
	rng = function()
		return math.random()
	end,
})

-- Sesiones por UserId y cola de totales para el ranking global (se escribe solo en su ventana).
local sessions: { [number]: any } = {}
local pendingGlobal: { [number]: { userId: number, kg: number } } = {}

local function flushSession(userId: number, session: any): boolean
	local result = flow.flush(session)
	if result.saved and not result.skipped then
		pendingGlobal[userId] = { userId = userId, kg = session.profile.totalKg }
	elseif not result.saved and not result.skipped then
		warn(
			string.format(
				"[%s] flush fallido para %d: %s",
				GameConfig.Name,
				userId,
				tostring(result.error)
			)
		)
	end
	return result.saved
end

local function drainPendingGlobal(): ()
	local entries: { { userId: number, kg: number } } = {}
	for userId, entry in pendingGlobal do
		table.insert(entries, entry)
		pendingGlobal[userId] = nil
	end
	if #entries == 0 then
		return
	end
	local result = globalLeaderboard.flush(entries)
	-- Las fallidas y las frenadas por ventana se retienen para la próxima ventana.
	-- Las escritas OK (y las que no necesitaban escritura) se descartan.
	for _, entry in entries do
		if result.retryIds[entry.userId] and pendingGlobal[entry.userId] == nil then
			pendingGlobal[entry.userId] = entry
		end
	end
	if result.failed > 0 then
		warn(
			string.format(
				"[%s] leaderboard global: %d fallos (%s)",
				GameConfig.Name,
				result.failed,
				table.concat(result.errors, "; ")
			)
		)
	end
end

-- Remotos authored en Rojo: intención cliente->server y facts privados server->dueño.
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local requestRemote = remotes:WaitForChild("FishingRequest") :: RemoteEvent
local updateRemote = remotes:WaitForChild("FishingUpdate") :: RemoteEvent

-- Claims de spots, rate budget y runners: una instancia compartida de claims/budget por server.
local claims = SpotClaims.new(FishingConfig)
local budget = RateBudget.new(FishingConfig.Rate)
local runners: { [number]: any } = {}
local worldConnections: { RBXScriptConnection } = {}

-- Prompts del mundo greybox: el Triggered reclama el spot y lanza el ciclo (server-side).
local function connectWorldPrompts(): ()
	local world = workspace:FindFirstChild("GreyboxWorld")
	if world == nil then
		warn(
			string.format(
				"[%s] GreyboxWorld ausente: pesca deshabilitada hasta sincronizar el mundo",
				GameConfig.Name
			)
		)
		return
	end
	for _, child in world:GetChildren() do
		local spotId = child:GetAttribute("SpotId")
		if FishingConfig.spotIndex(spotId) ~= nil then
			local prompt = child:FindFirstChild("Prompt")
			if prompt ~= nil and prompt:IsA("ProximityPrompt") then
				table.insert(
					worldConnections,
					(prompt :: ProximityPrompt).Triggered:Connect(function(player: Player)
						local runner = runners[player.UserId]
						if runner ~= nil then
							runner:onPromptTriggered(spotId)
						end
					end)
				)
			end
		end
	end
	if #worldConnections == 0 then
		warn(
			string.format(
				"[%s] GreyboxWorld sin spots con prompt: pesca deshabilitada",
				GameConfig.Name
			)
		)
	end
end

-- Reintento de carga con backoff simple para sesiones bloqueadas por error de load.
-- El loop queda atado a la sesión que lo lanzó (token de generación): si el jugador se va,
-- vuelve a entrar o la sesión se recupera, el loop viejo muere. Tras el yield de `flow.join`
-- se re-chequea identidad de sesión y de jugador antes de reasignar.
local function scheduleLoadRetry(userId: number, session: any): ()
	task.spawn(function()
		local tracked = session
		local delay = LOAD_RETRY_BASE_DELAY
		while true do
			task.wait(delay)
			if sessions[userId] ~= tracked or not tracked.blocked then
				return
			end
			local player = Players:GetPlayerByUserId(userId)
			if player == nil then
				return
			end
			local retried = flow.join(player)
			-- Re-chequeo post-yield: no pisar una sesión más nueva ni resucitar una ghost.
			if sessions[userId] ~= tracked then
				if sessions[userId] == nil then
					-- El jugador se fue mientras se cargaba: limpiar el ranking local.
					memoryLeaderboard.remove(userId)
				end
				return
			end
			if Players:GetPlayerByUserId(userId) ~= player then
				sessions[userId] = nil
				memoryLeaderboard.remove(userId)
				return
			end
			if not retried.blocked then
				sessions[userId] = retried
				print(
					string.format(
						"[%s] perfil de %d recuperado tras reintento de load",
						GameConfig.Name,
						userId
					)
				)
				return
			end
			sessions[userId] = retried
			tracked = retried
			delay = math.min(delay * 2, LOAD_RETRY_MAX_DELAY)
		end
	end)
end

local function onPlayerAdded(player: Player): ()
	if sessions[player.UserId] ~= nil then
		return
	end
	local session = flow.join(player)
	sessions[player.UserId] = session
	if session.blocked then
		warn(
			string.format(
				"[%s] perfil bloqueado para %d: %s (reintenta con backoff)",
				GameConfig.Name,
				player.UserId,
				tostring(session.blockReason)
			)
		)
		scheduleLoadRetry(player.UserId, session)
	end
	-- Un runner por jugador: lee la sesión en vivo del mapa (sobrevive al retry de load).
	local runner = FishingCycleRunner.new({
		player = player,
		config = FishingConfig,
		hooks = {
			getProfileSession = function()
				return sessions[player.UserId]
			end,
			flow = flow,
			claims = claims,
			budget = budget,
			sendFact = function(fact)
				if player.Parent ~= nil then
					updateRemote:FireClient(player, fact)
				end
			end,
			nowMs = function()
				return os.clock() * 1000
			end,
			rng = function()
				return math.random()
			end,
		},
	})
	runner:start()
	runners[player.UserId] = runner
end

-- Intención del cliente (cast/reel): la valida el pipeline del runner (rate->forma->estado).
requestRemote.OnServerEvent:Connect(function(player: Player, raw: any)
	local runner = runners[player.UserId]
	if runner ~= nil then
		runner:onRequest(raw)
	end
end)

-- Único Heartbeat del server: avanza las máquinas (pique/escape) y prunea la zona.
RunService.Heartbeat:Connect(function(dt: number)
	local now = os.clock() * 1000
	for _, runner in runners do
		runner:tick(now, dt)
	end
end)

-- Prompt de compra terminado: la re-verificación en vivo ocurre dentro de FishingFlow/GamePassClient.
MarketplaceService.PromptGamePassPurchaseFinished:Connect(
	function(player: Player, passId: number, wasPurchased: boolean)
		local session = sessions[player.UserId]
		if session == nil or session.blocked then
			return
		end
		local result = flow.finishPrompt(session, passId, wasPurchased)
		if result.permanent then
			-- La cache de skins ya quedó reconciliada; el próximo ciclo de flush la persiste.
			print(
				string.format(
					"[%s] %d habilitó skin permanente %s",
					GameConfig.Name,
					player.UserId,
					tostring(result.skinId)
				)
			)
		end
	end
)

connectWorldPrompts()

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
	local runner = runners[player.UserId]
	if runner ~= nil then
		runner:destroy()
		runners[player.UserId] = nil
	end
	local session = sessions[player.UserId]
	if session == nil then
		return
	end
	flushSession(player.UserId, session)
	memoryLeaderboard.remove(player.UserId)
	sessions[player.UserId] = nil
end)

-- Flush periódico de perfiles con jitter.
task.spawn(function()
	while true do
		task.wait(FLUSH_INTERVAL + math.random(-FLUSH_JITTER, FLUSH_JITTER))
		for userId, session in sessions do
			flushSession(userId, session)
		end
	end
end)

-- Ventana del ranking global: escribe lo encolado por los flushes exitosos.
task.spawn(function()
	while true do
		task.wait(GLOBAL_FLUSH_INTERVAL)
		drainPendingGlobal()
	end
end)

-- Cierre del server: flush acotado de todos los perfiles y última pasada del global.
game:BindToClose(function()
	local deadline = os.clock() + CLOSE_BUDGET_SECONDS
	for userId, session in sessions do
		if os.clock() >= deadline then
			warn(string.format("[%s] BindToClose agotó el presupuesto de tiempo", GameConfig.Name))
			break
		end
		flushSession(userId, session)
		memoryLeaderboard.remove(userId)
	end
	drainPendingGlobal()
	task.wait(1)
end)

print(
	string.format(
		"[%s] servidor iniciado v%s (place %d)",
		GameConfig.Name,
		GameConfig.Version,
		game.PlaceId
	)
)
