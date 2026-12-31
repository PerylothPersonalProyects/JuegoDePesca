--!strict
-- Adaptador de perfiles contra un DataStore de Roblox.
-- Servicios y módulos Core se reciben por inyección (no usa `game:GetService` acá),
-- así el mismo módulo carga y se testea en Lune.
--
-- Contrato:
--   load(userId): { status = "ok" | "not_found" | "error", profile?, message? }
--     - key "Player_<UserId>" en el DataStore "PlayerProfiles"
--     - lectura fallida => "error" (NO es jugador nuevo, no se guarda nada)
--     - key ausente => "not_found" con perfil default v1 (sí es jugador nuevo)
--     - documento inválido o versión futura => "error"
--   save(userId, pendingDelta): boolean
--     - UpdateAsync transform-only: normalize(lastDurable) + applyPending(delta)
--     - callback puro (sin yields ni side effects)
--     - documento durable inválido/versión futura => cancela la escritura y devuelve false

export type LoadResult = {
	status: "ok" | "not_found" | "error",
	profile: any?,
	message: string?,
}

export type ProfileStore = {
	load: (number) -> LoadResult,
	save: (number, any) -> boolean,
}

export type DataStoreProfileStoreDeps = {
	dataStoreService: any,
	schema: any,
	policy: any,
}

local DATASTORE_NAME = "PlayerProfiles"
local KEY_PREFIX = "Player_"

local DataStoreProfileStore = {}

function DataStoreProfileStore.keyFor(userId: number): string
	return KEY_PREFIX .. tostring(userId)
end

function DataStoreProfileStore.new(deps: DataStoreProfileStoreDeps): ProfileStore
	local store = deps.dataStoreService:GetDataStore(DATASTORE_NAME)
	local schema = deps.schema
	local policy = deps.policy

	local function load(userId: number): LoadResult
		local key = DataStoreProfileStore.keyFor(userId)
		local ok, raw = pcall(function()
			return store:GetAsync(key)
		end)
		if not ok then
			return { status = "error", message = tostring(raw) }
		end
		if raw == nil then
			return { status = "not_found", profile = schema.default() }
		end
		local valid, reason = schema.validate(raw)
		if not valid then
			return { status = "error", message = reason }
		end
		return { status = "ok", profile = schema.normalize(raw) }
	end

	local function save(userId: number, pending: any): boolean
		local key = DataStoreProfileStore.keyFor(userId)
		local ok, result = pcall(function()
			return store:UpdateAsync(key, function(current: any): any
				local base = current
				if base == nil then
					base = schema.default()
				else
					local valid = schema.validate(base)
					if not valid then
						-- Documento durable inválido o versión futura: no se pisa.
						return nil
					end
				end
				local normalized = schema.normalize(base)
				return policy.applyPending(normalized, pending)
			end)
		end)
		if not ok then
			return false
		end
		if result == nil then
			return false
		end
		return true
	end

	return {
		load = load,
		save = save,
	}
end

return DataStoreProfileStore
