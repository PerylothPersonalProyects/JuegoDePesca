--!strict
-- Política pura del perfil: aplicar capturas, aplicar deltas pendientes y reconciliar skins.
-- Todas las funciones devuelven copias nuevas; la entrada nunca se muta.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG.

export type FishByRarity = {
	normal: number,
	rare: number,
	epic: number,
}

export type Profile = {
	version: number,
	totalKg: number,
	totalFish: number,
	fishByRarity: FishByRarity,
	ownedSkins: { [string]: boolean },
}

export type RollLike = {
	caught: boolean,
	rarity: string?,
	weightKg: number?,
}

-- Delta de sesión acumulable: se aplica sobre el documento durable en UpdateAsync.
-- `ownedSkins`: true = agregar a la cache, false = quitar de la cache.
export type Delta = {
	kgAdded: number,
	fishAdded: number,
	byRarity: FishByRarity,
	ownedSkins: { [string]: boolean },
}

local ProfilePolicy = {}

local function emptyByRarity(): FishByRarity
	return {
		normal = 0,
		rare = 0,
		epic = 0,
	}
end

local function isRarity(rarity: any): boolean
	return rarity == "normal" or rarity == "rare" or rarity == "epic"
end

local function cloneProfile(profile: Profile): Profile
	return {
		version = profile.version,
		totalKg = profile.totalKg,
		totalFish = profile.totalFish,
		fishByRarity = {
			normal = profile.fishByRarity.normal,
			rare = profile.fishByRarity.rare,
			epic = profile.fishByRarity.epic,
		},
		ownedSkins = table.clone(profile.ownedSkins),
	}
end

function ProfilePolicy.emptyDelta(): Delta
	return {
		kgAdded = 0,
		fishAdded = 0,
		byRarity = emptyByRarity(),
		ownedSkins = {},
	}
end

local function isEmptyDelta(delta: Delta): boolean
	if delta.kgAdded ~= 0 or delta.fishAdded ~= 0 then
		return false
	end
	if delta.byRarity.normal ~= 0 or delta.byRarity.rare ~= 0 or delta.byRarity.epic ~= 0 then
		return false
	end
	for _ in delta.ownedSkins do
		return false
	end
	return true
end

ProfilePolicy.isEmptyDelta = isEmptyDelta

-- Suma dos deltas (coalescing de capturas y cambios de cache antes del flush).
function ProfilePolicy.mergeDelta(first: Delta, second: Delta): Delta
	local merged: Delta = {
		kgAdded = first.kgAdded + second.kgAdded,
		fishAdded = first.fishAdded + second.fishAdded,
		byRarity = {
			normal = first.byRarity.normal + second.byRarity.normal,
			rare = first.byRarity.rare + second.byRarity.rare,
			epic = first.byRarity.epic + second.byRarity.epic,
		},
		ownedSkins = {},
	}
	for skinId, owned in first.ownedSkins do
		merged.ownedSkins[skinId] = owned
	end
	for skinId, owned in second.ownedSkins do
		merged.ownedSkins[skinId] = owned
	end
	return merged
end

-- Aplica una tirada al perfil. Una tirada sin picada no muta nada (delta en cero).
function ProfilePolicy.applyCatch(profile: Profile, roll: RollLike): (Profile, Delta)
	local delta = ProfilePolicy.emptyDelta()
	local nextProfile = cloneProfile(profile)

	if roll.caught ~= true then
		return nextProfile, delta
	end

	local rarity = roll.rarity
	local weightKg = roll.weightKg
	if
		not isRarity(rarity)
		or type(weightKg) ~= "number"
		or weightKg ~= weightKg
		or weightKg <= 0
	then
		return nextProfile, delta
	end

	local rarityId = rarity :: string
	local kg = weightKg :: number

	nextProfile.totalKg += kg
	nextProfile.totalFish += 1
	nextProfile.fishByRarity[rarityId :: "normal" | "rare" | "epic"] += 1

	delta.kgAdded = kg
	delta.fishAdded = 1
	delta.byRarity[rarityId :: "normal" | "rare" | "epic"] = 1

	return nextProfile, delta
end

-- Aplica un delta pendiente sobre un perfil durable (callback puro de UpdateAsync).
function ProfilePolicy.applyPending(profile: Profile, delta: Delta): Profile
	local nextProfile = cloneProfile(profile)

	nextProfile.totalKg += delta.kgAdded
	nextProfile.totalFish += delta.fishAdded
	nextProfile.fishByRarity.normal += delta.byRarity.normal
	nextProfile.fishByRarity.rare += delta.byRarity.rare
	nextProfile.fishByRarity.epic += delta.byRarity.epic

	for skinId, owned in delta.ownedSkins do
		if owned == true then
			nextProfile.ownedSkins[skinId] = true
		else
			nextProfile.ownedSkins[skinId] = nil
		end
	end

	return nextProfile
end

-- Reconcilia la cache `ownedSkins` contra la verdad de ownership en vivo:
-- la cache queda EXACTAMENTE con los ids poseídos (solo Owned; nunca trials).
function ProfilePolicy.reconcileSkins(profile: Profile, ownedIds: { string }): Profile
	local nextProfile = cloneProfile(profile)
	local nextOwned: { [string]: boolean } = {}
	for _, skinId in ownedIds do
		if type(skinId) == "string" then
			nextOwned[skinId] = true
		end
	end
	nextProfile.ownedSkins = nextOwned
	return nextProfile
end

-- Calcula el delta de cache entre dos perfiles (para persistir solo lo que cambió).
-- Devuelve nil si la cache no cambió.
function ProfilePolicy.diffSkins(before: Profile, after: Profile): { [string]: boolean }?
	local diff: { [string]: boolean } = {}
	local changed = false

	for skinId in after.ownedSkins do
		if before.ownedSkins[skinId] ~= true then
			diff[skinId] = true
			changed = true
		end
	end
	for skinId in before.ownedSkins do
		if after.ownedSkins[skinId] ~= true then
			diff[skinId] = false
			changed = true
		end
	end

	if not changed then
		return nil
	end
	return diff
end

return ProfilePolicy
