--!strict
-- Fake en memoria de un GlobalDataStore de Roblox para tests offline.
-- Implementa GetAsync / UpdateAsync con falla inyectable y callback sin yields anidados.
-- Expone controles: setFailGet, setFailUpdate, setRaw (simula otro server), solicitadas y escrituras.

local FakeDataStore = {}
FakeDataStore.__index = FakeDataStore

type State = {
	_data: { [string]: any },
	_requestedKeys: { string },
	_updates: { { key: string, value: any } },
	_failGet: string?,
	_failUpdate: string?,
	_inCallback: boolean,
}

export type FakeStore = typeof(setmetatable({} :: State, FakeDataStore))

export type FakeService = {
	stores: { [string]: FakeStore },
	GetDataStore: (any, string) -> FakeStore,
}

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy: any = {}
	for key, nested in value do
		copy[deepCopy(key)] = deepCopy(nested)
	end
	return copy
end

function FakeDataStore.new(initial: { [string]: any }?): FakeStore
	local state: State = {
		_data = {},
		_requestedKeys = {},
		_updates = {},
		_failGet = nil,
		_failUpdate = nil,
		_inCallback = false,
	}
	if initial ~= nil then
		for key, value in initial do
			state._data[key] = deepCopy(value)
		end
	end
	return setmetatable(state, FakeDataStore)
end

function FakeDataStore:GetAsync(key: string): any
	if self._inCallback then
		error("GetAsync durante el callback de UpdateAsync (yield prohibido)", 0)
	end
	table.insert(self._requestedKeys, key)
	if self._failGet ~= nil then
		error(self._failGet, 0)
	end
	local value = self._data[key]
	if value == nil then
		return nil
	end
	return deepCopy(value)
end

function FakeDataStore:UpdateAsync(key: string, transform: (any) -> any): any
	if self._inCallback then
		error("UpdateAsync anidado durante el callback (yield prohibido)", 0)
	end
	table.insert(self._requestedKeys, key)
	if self._failUpdate ~= nil then
		error(self._failUpdate, 0)
	end
	local current = self._data[key]
	local currentCopy = if current == nil then nil else deepCopy(current)

	self._inCallback = true
	local ok, result = pcall(transform, currentCopy)
	self._inCallback = false
	if not ok then
		error(result, 0)
	end

	-- Devolver nil cancela la escritura (semántica de UpdateAsync en Roblox).
	if result == nil then
		return nil
	end

	local stored = deepCopy(result)
	self._data[key] = stored
	table.insert(self._updates, { key = key, value = deepCopy(result) })
	return deepCopy(result)
end

function FakeDataStore:setFailGet(message: string?): ()
	self._failGet = message
end

function FakeDataStore:setFailUpdate(message: string?): ()
	self._failUpdate = message
end

-- Simula que otro server escribió el documento durable.
function FakeDataStore:setRaw(key: string, value: any): ()
	if value == nil then
		self._data[key] = nil
	else
		self._data[key] = deepCopy(value)
	end
end

function FakeDataStore:getStored(key: string): any
	local value = self._data[key]
	if value == nil then
		return nil
	end
	return deepCopy(value)
end

function FakeDataStore:getUpdates(): { { key: string, value: any } }
	return deepCopy(self._updates)
end

function FakeDataStore:getUpdateCount(key: string?): number
	if key == nil then
		return #self._updates
	end
	local count = 0
	for _, update in self._updates do
		if update.key == key then
			count += 1
		end
	end
	return count
end

function FakeDataStore:getRequestedKeys(): { string }
	return table.clone(self._requestedKeys)
end

-- Fábrica de un servicio estilo DataStoreService con stores nombrados.
function FakeDataStore.newService(): FakeService
	local stores: { [string]: FakeStore } = {}
	local service: any = { stores = stores }
	function service:GetDataStore(name: string): FakeStore
		local existing = stores[name]
		if existing == nil then
			existing = FakeDataStore.new()
			stores[name] = existing
		end
		return existing
	end
	return service :: FakeService
end

return FakeDataStore
