--!strict
-- Decisión pura de acceso a skins a partir del ownership EN VIVO por pase.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG.
--
-- Reglas (sin reloj: `Active` ya refleja el estado actual del trial en Roblox):
--   permanente = Owned == true
--   temporal   = Owned == false y Active == true (trial activo, aunque tenga EndTime futuro)
--   denegado   = ausente o Active == false (revocado o sin acceso)
-- `EndTime` se ignora a propósito: un trial real llega con EndTime futuro y Active=true.
-- Ninguno de estos resultados se persiste como beneficio: `ownedSkins` es solo cache de lo permanente.

export type Ownership = {
	Owned: boolean,
	Active: boolean,
	EndTime: number?,
}

export type CatalogEntry = {
	id: string,
	passId: number,
}

export type Decision = {
	permanent: { string },
	temporary: { string },
}

local PassLookup = {}

-- ¿El pase está poseído de forma permanente?
function PassLookup.isPermanent(ownership: Ownership?): boolean
	if ownership == nil then
		return false
	end
	return ownership.Owned == true
end

-- ¿El pase da acceso temporal (trial activo) sin ser permanente?
function PassLookup.isTemporary(ownership: Ownership?): boolean
	if ownership == nil then
		return false
	end
	return ownership.Owned ~= true and ownership.Active == true
end

-- Clasifica las skins del catálogo según el ownership por passId (clave string de passId).
-- Devuelve ids de skin ordenados de forma determinística.
function PassLookup.decide(
	ownershipByPassId: { [string]: Ownership? },
	catalog: { CatalogEntry }
): Decision
	local permanent: { string } = {}
	local temporary: { string } = {}

	for _, entry in catalog do
		local ownership = ownershipByPassId[tostring(entry.passId)]
		if PassLookup.isPermanent(ownership) then
			table.insert(permanent, entry.id)
		elseif PassLookup.isTemporary(ownership) then
			table.insert(temporary, entry.id)
		end
	end

	table.sort(permanent)
	table.sort(temporary)
	return {
		permanent = permanent,
		temporary = temporary,
	}
end

return PassLookup
