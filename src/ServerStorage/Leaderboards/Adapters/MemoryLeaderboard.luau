--!strict
-- Ranking local en memoria del server actual (líder en vivo, sin esperar flush).
-- El orden y desempate los resuelve el módulo puro LeaderboardAggregate inyectado.

export type Entry = {
	userId: number,
	kg: number,
	name: string?,
}

export type MemoryLeaderboardDeps = {
	aggregate: any,
}

export type Leaderboard = {
	update: (number, string, number) -> (),
	remove: (number) -> (),
	top: (number?) -> { Entry },
}

local MemoryLeaderboard = {}

function MemoryLeaderboard.new(deps: MemoryLeaderboardDeps): Leaderboard
	local aggregate = deps.aggregate
	local entries: { [number]: Entry } = {}

	local function update(userId: number, name: string, kg: number): ()
		entries[userId] = { userId = userId, name = name, kg = kg }
	end

	local function remove(userId: number): ()
		entries[userId] = nil
	end

	local function top(limit: number?): { Entry }
		local list: { Entry } = {}
		for _, entry in entries do
			table.insert(list, entry)
		end
		return aggregate.top(list, limit)
	end

	return {
		update = update,
		remove = remove,
		top = top,
	}
end

return MemoryLeaderboard
