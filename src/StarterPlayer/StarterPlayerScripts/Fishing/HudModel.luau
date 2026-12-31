--!strict
-- Reducer puro de la vista del HUD (R13): nace idle y sólo cambia con facts del server.
-- Módulo PURO (corre igual en Roblox y en Lune): sin APIs de Roblox, sin reloj ni RNG.
-- NUNCA muestra éxito antes del fact `result`.

export type Popup = {
	title: string,
	detail: string,
	outcome: string,
}

export type View = {
	phase: "idle" | "wait" | "bite",
	status: string,
	popup: Popup?,
}

local PHASE_TEXT = {
	idle = "",
	wait = "Esperando que pique…",
	bite = "¡PICÓ! Presioná F",
}

local HudModel = {}

-- Hasta 2 decimales sin ceros de cola: 3.5 -> "3.5", 12.345 -> "12.35", 7 -> "7".
local function formatKg(kg: number): string
	if kg ~= kg then
		return "0"
	end
	local rounded = math.floor(kg * 100 + 0.5) / 100
	local text = string.format("%.2f", rounded)
	while string.sub(text, -1) == "0" do
		text = string.sub(text, 1, #text - 1)
	end
	if string.sub(text, -1) == "." then
		text = string.sub(text, 1, #text - 1)
	end
	return text
end

local function copyView(view: View): View
	local copy: View = { phase = view.phase, status = view.status, popup = nil }
	local popup = view.popup
	if popup ~= nil then
		copy.popup = {
			title = popup.title,
			detail = popup.detail,
			outcome = popup.outcome,
		}
	end
	return copy
end

function HudModel.new(): any
	local view: View = { phase = "idle", status = PHASE_TEXT.idle, popup = nil }

	local function snapshot(): View
		return copyView(view)
	end

	local function setPhase(phase: "idle" | "wait" | "bite"): ()
		view.phase = phase
		view.status = PHASE_TEXT[phase]
		view.popup = nil
	end

	local function applyState(fact: any): ()
		local phase = fact.phase
		if phase == "wait" then
			setPhase("wait")
		elseif phase == "bite" then
			setPhase("bite")
		elseif phase == "idle" then
			setPhase("idle")
		end
	end

	local function applyResult(fact: any): ()
		local outcome = fact.outcome
		if outcome == "caught" then
			local rarity = if type(fact.rarity) == "string" then fact.rarity else "común"
			local kg = if type(fact.weightKg) == "number" then fact.weightKg else 0
			local detail = ""
			if type(fact.totalKg) == "number" then
				detail = "Total: " .. formatKg(fact.totalKg) .. " kg"
			end
			view.phase = "idle"
			view.status = PHASE_TEXT.idle
			view.popup = {
				title = "Pez " .. rarity .. " de " .. formatKg(kg) .. " kg",
				detail = detail,
				outcome = "caught",
			}
		elseif outcome == "miss" then
			local detail = ""
			if type(fact.totalKg) == "number" then
				detail = "Total: " .. formatKg(fact.totalKg) .. " kg"
			end
			view.phase = "idle"
			view.status = PHASE_TEXT.idle
			view.popup = { title = "No picó nada", detail = detail, outcome = "miss" }
		elseif outcome == "escaped" then
			view.phase = "idle"
			view.status = PHASE_TEXT.idle
			view.popup = { title = "Se escapó…", detail = "", outcome = "escaped" }
		end
	end

	local function applyError(fact: any): ()
		if fact.code == "blocked" then
			view.popup = {
				title = "No se pudo cargar tu perfil",
				detail = "",
				outcome = "error",
			}
		end
	end

	local function apply(_self: any, fact: any): View
		if type(fact) ~= "table" then
			return snapshot()
		end
		if fact.kind == "state" then
			applyState(fact)
		elseif fact.kind == "result" then
			applyResult(fact)
		elseif fact.kind == "error" then
			applyError(fact)
		end
		return snapshot()
	end

	local function reset(_self: any): View
		setPhase("idle")
		return snapshot()
	end

	return {
		apply = apply,
		reset = reset,
	}
end

return HudModel
