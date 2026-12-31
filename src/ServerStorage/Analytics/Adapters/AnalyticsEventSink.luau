--!strict
-- Sink de analytics: emite eventos JSON-like por AnalyticsService:LogCustomEvent.
-- - Servicio inyectado (puede ser nil => no-op silencioso, sin errores).
-- - pcall obligatorio: un fallo del sink nunca rompe gameplay ni guardado.
-- - v1 NO usa LogEconomyEvent (solo eventos custom de captura y pass).

export type EventLike = {
	name: string,
	fields: { [string]: string | number | boolean },
}

export type SinkDeps = {
	analyticsService: any?,
}

export type Sink = {
	emit: (any, EventLike) -> boolean,
}

local AnalyticsEventSink = {}

function AnalyticsEventSink.new(deps: SinkDeps): Sink
	local analyticsService = deps.analyticsService

	local function emit(player: any, event: EventLike): boolean
		if analyticsService == nil then
			return true
		end
		local ok = pcall(function()
			return analyticsService:LogCustomEvent(player, event.name, event.fields)
		end)
		return ok
	end

	return {
		emit = emit,
	}
end

return AnalyticsEventSink
