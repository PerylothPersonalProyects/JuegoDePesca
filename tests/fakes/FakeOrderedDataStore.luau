--!strict
-- Fake en memoria de un OrderedDataStore de Roblox para tests offline.
-- Implementa SetAsync / GetAsync / GetSortedAsync descendente/ascendente,
-- con falla inyectable global o por key, y registra escrituras.

local FakeOrderedDataStore = {}
FakeOrderedDataStore.__index = FakeOrderedDataStore

type State = {
	_data: { [string]: number },
	_writes: { { key: string, value: number } },
	_failSet: string?,
	_failSetKeys: { [string]: string },
	_failSorted: string?,
	_sortedRequests: { { ascending: boolean, pageSize: number } },
}

export type FakeStore = typeof(setmetatable({} :: State, FakeOrderedDataStore))

function FakeOrderedDataStore.new(initial: { [string]: number }?): FakeStore
	local state: State = {
		_data = {},
		_writes = {},
		_failSet = nil,
		_failSetKeys = {},
		_failSorted = nil,
		_sortedRequests = {},
	}
	if initial ~= nil then
		for key, value in initial do
			state._data[key] = value
		end
	end
	return setmetatable(state, FakeOrderedDataStore)
end

function FakeOrderedDataStore:SetAsync(key: string, value: number): number
	local keyFailure = self._failSetKeys[key]
	if keyFailure ~= nil then
		error(keyFailure, 0)
	end
	if self._failSet ~= nil then
		error(self._failSet, 0)
	end
	if type(value) ~= "number" or value ~= value or math.floor(value) ~= value then
		error("OrderedDataStore solo acepta enteros", 0)
	end
	self._data[key] = value
	table.insert(self._writes, { key = key, value = value })
	return value
end

function FakeOrderedDataStore:GetAsync(key: string): number?
	return self._data[key]
end

function FakeOrderedDataStore:GetSortedAsync(ascending: boolean, pageSize: number): any
	if self._failSorted ~= nil then
		error(self._failSorted, 0)
	end
	table.insert(self._sortedRequests, { ascending = ascending, pageSize = pageSize })

	local items: { { key: string, value: number } } = {}
	for key, value in self._data do
		table.insert(items, { key = key, value = value })
	end
	table.sort(items, function(a: { key: string, value: number }, b: { key: string, value: number })
		if a.value ~= b.value then
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end
		return a.key < b.key
	end)

	local pageItems: { { key: string, value: number } } = {}
	for index = 1, math.min(pageSize, #items) do
		pageItems[index] = items[index]
	end

	local page: any = {}
	function page.GetCurrentPage(): { { key: string, value: number } }
		return pageItems
	end
	return page
end

function FakeOrderedDataStore:setFailSet(message: string?): ()
	self._failSet = message
end

function FakeOrderedDataStore:setFailKey(key: string, message: string?): ()
	self._failSetKeys[key] = message
end

function FakeOrderedDataStore:setFailSorted(message: string?): ()
	self._failSorted = message
end

function FakeOrderedDataStore:setRaw(key: string, value: number): ()
	self._data[key] = value
end

function FakeOrderedDataStore:getStored(key: string): number?
	return self._data[key]
end

function FakeOrderedDataStore:getWrites(): { { key: string, value: number } }
	local copies: { { key: string, value: number } } = {}
	for _, write in self._writes do
		table.insert(copies, { key = write.key, value = write.value })
	end
	return copies
end

function FakeOrderedDataStore:getWriteCount(key: string?): number
	if key == nil then
		return #self._writes
	end
	local count = 0
	for _, write in self._writes do
		if write.key == key then
			count += 1
		end
	end
	return count
end

function FakeOrderedDataStore:getSortedRequests(): { { ascending: boolean, pageSize: number } }
	local copies: { { ascending: boolean, pageSize: number } } = {}
	for _, request in self._sortedRequests do
		table.insert(copies, { ascending = request.ascending, pageSize = request.pageSize })
	end
	return copies
end

return FakeOrderedDataStore
