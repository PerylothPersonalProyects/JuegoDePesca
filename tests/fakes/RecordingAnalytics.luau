--!strict
-- Sink de analytics que registra eventos en memoria para tests offline.
-- Con `fail = true`, emit lanza error para probar que el gameplay no se rompe.

export type EventLike = {
	name: string,
	fields: { [string]: any },
}

export type RecordingAnalytics = {
	emit: (any, EventLike) -> boolean,
	setFail: (boolean) -> (),
	getEvents: () -> { EventLike },
	countByName: (string) -> number,
}

local RecordingAnalytics = {}

function RecordingAnalytics.new(): RecordingAnalytics
	local events: { EventLike } = {}
	local fail = false

	local function emit(_player: any, event: EventLike): boolean
		if fail then
			error("analytics sink caido", 0)
		end
		table.insert(events, { name = event.name, fields = table.clone(event.fields) })
		return true
	end

	local function setFail(value: boolean): ()
		fail = value
	end

	local function getEvents(): { EventLike }
		local copies: { EventLike } = {}
		for _, event in events do
			table.insert(copies, { name = event.name, fields = table.clone(event.fields) })
		end
		return copies
	end

	local function countByName(name: string): number
		local count = 0
		for _, event in events do
			if event.name == name then
				count += 1
			end
		end
		return count
	end

	return {
		emit = emit,
		setFail = setFail,
		getEvents = getEvents,
		countByName = countByName,
	}
end

return RecordingAnalytics
