--!strict
-- Decisión pura de acceso a skins a partir del ownership EN VIVO por pase.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG.
--
-- Reglas (sin reloj; `Owned`/`Active`/`EndTime` vienen del dict de ownership de Roblox):
--   permanente = Owned == true y Active == true y EndTime == nil
--   temporal   = Owned ~= true y Active == true (trial activo, aunque traiga EndTime futuro)
--   denegado   = todo lo demás (Active == false, pase inactivo/vencido, ausente)
-- `EndTime` solo distingue permanente (nil) de trial (no nil); nunca se compara con "ahora".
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
	return ownership.Owned == true and ownership.Active == true and ownership.EndTime == nil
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
