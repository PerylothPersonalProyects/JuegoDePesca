--!strict
-- Único Script de servidor: composition root.
-- Solo instancia servicios reales y cablea módulos (Core puro + Adapters + FishingFlow).
-- La lógica de dominio y la re-verificación post-compra viven en los módulos, no acá.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")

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
local SkinCatalog = requireAt(Shared, { "Passes", "SkinCatalog" })

local FishingRules = requireAt(ServerStorage, { "Fishing", "Core", "FishingRules" })
local FishingFlow = requireAt(ServerStorage, { "Fishing", "Core", "FishingFlow" })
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

-- Evento servidor -> cliente para lanzar la caña (v1 no tiene UI todavía; el cliente puede escucharlo).
local remotes = ReplicatedStorage:FindFirstChild("Remotes")
if remotes == nil then
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	remotes = folder
end
local castLineRemote = (remotes :: Instance):FindFirstChild("CastLine")
if castLineRemote == nil then
	local remote = Instance.new("RemoteEvent")
	remote.Name = "CastLine"
	remote.Parent = remotes
	castLineRemote = remote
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
end

(castLineRemote :: RemoteEvent).OnServerEvent:Connect(function(player: Player)
	local session = sessions[player.UserId]
	if session == nil then
		return
	end
	local result = flow.castLine(session)
	if result.ok then
		(castLineRemote :: RemoteEvent):FireClient(player, result)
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

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player: Player)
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
