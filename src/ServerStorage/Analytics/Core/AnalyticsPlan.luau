--!strict
-- Plan puro de eventos de analytics: captura y compra de pase.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni timestamps (el sink pone el borde).
-- Los campos son JSON-like: string | number | boolean.

export type EventFields = { [string]: string | number | boolean }

export type AnalyticsEvent = {
	name: string,
	fields: EventFields,
}

export type RollLike = {
	caught: boolean,
	rarity: string?,
	weightKg: number?,
}

export type ProfileLike = {
	totalKg: number,
	totalFish: number,
}

local AnalyticsPlan = {}

AnalyticsPlan.CATCH_EVENT = "fish_caught"
AnalyticsPlan.PASS_EVENT = "pass_purchased"

local function isRarity(rarity: any): boolean
	return rarity == "normal" or rarity == "rare" or rarity == "epic"
end

-- Evento de captura aplicada. Devuelve nil si la tirada no picó (no se emite nada).
function AnalyticsPlan.catchEvent(roll: RollLike, profile: ProfileLike): AnalyticsEvent?
	if roll.caught ~= true then
		return nil
	end
	local rarity = roll.rarity
	local weightKg = roll.weightKg
	if
		not isRarity(rarity)
		or type(weightKg) ~= "number"
		or weightKg ~= weightKg
		or weightKg <= 0
	then
		return nil
	end

	return {
		name = AnalyticsPlan.CATCH_EVENT,
		fields = {
			rarity = rarity :: string,
			weightKg = weightKg :: number,
			totalKg = profile.totalKg,
		},
	}
end

-- Evento de adquisición permanente de un pase. El llamador decide cuándo emitirlo
-- con `shouldEmitPass` (solo transición en sesión, sin trial, una vez por pase).
function AnalyticsPlan.passPurchasedEvent(
	skinId: string,
	passId: number,
	wasTrial: boolean
): AnalyticsEvent
	return {
		name = AnalyticsPlan.PASS_EVENT,
		fields = {
			skinId = skinId,
			passId = passId,
			trial = wasTrial,
		},
	}
end

-- Regla de emisión de pass_purchased:
-- solo cuando el ownership permanente pasa de no poseído a poseído durante la sesión,
-- nunca para trial, nunca si ya se emitió para ese pase.
function AnalyticsPlan.shouldEmitPass(
	hadPermanent: boolean,
	hasPermanent: boolean,
	wasTrial: boolean,
	alreadyEmitted: boolean
): boolean
	if hadPermanent then
		return false
	end
	if not hasPermanent then
		return false
	end
	if wasTrial then
		return false
	end
	if alreadyEmitted then
		return false
	end
	return true
end

return AnalyticsPlan
