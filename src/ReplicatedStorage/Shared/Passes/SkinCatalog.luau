--!strict
-- Catálogo de skins cosméticas de pez (metadata pura y congelada).
-- Vive en Shared para que cliente y servidor muestren las mismas skins.
-- Módulo PURO: sin APIs de Roblox, sin reloj ni RNG.
--
-- En v1 cada pez corresponde a una rareza (`fishId` = normal | rare | epic).
-- Los `passId` son placeholders hasta que el dueño cree los Game Pass reales.

export type Skin = {
	id: string,
	fishId: string,
	displayName: string,
	passId: number,
}

local SKINS: { Skin } = {
	{
		id = "skin_pez_arcoiris",
		fishId = "normal",
		displayName = "Pez Arcoíris",
		passId = 9000001,
	},
	{ id = "skin_pez_plateado", fishId = "rare", displayName = "Pez Plateado", passId = 9000002 },
	{ id = "skin_pez_dorado", fishId = "epic", displayName = "Pez Dorado", passId = 9000003 },
}

local byId: { [string]: Skin } = {}
local byPassId: { [number]: Skin } = {}
for _, skin in SKINS do
	table.freeze(skin)
	byId[skin.id] = skin
	byPassId[skin.passId] = skin
end
table.freeze(SKINS)
table.freeze(byId)
table.freeze(byPassId)

local SkinCatalog = {}

SkinCatalog.skins = SKINS
SkinCatalog.byId = byId
SkinCatalog.byPassId = byPassId

-- Busca la skin asociada a un pez (fishId). Devuelve nil si ese pez no tiene skin.
function SkinCatalog.forFish(fishId: string): Skin?
	for _, skin in SKINS do
		if skin.fishId == fishId then
			return skin
		end
	end
	return nil
end

-- Busca la skin por su PassId de Roblox.
function SkinCatalog.forPassId(passId: number): Skin?
	return byPassId[passId]
end

-- Busca la skin por id.
function SkinCatalog.bySkinId(skinId: string): Skin?
	return byId[skinId]
end

-- Valida el catálogo: no vacío, ids y passIds únicos, campos completos.
function SkinCatalog.validate(skins: { Skin }?): (boolean, string?)
	local list = skins or SKINS
	if #list == 0 then
		return false, "el catálogo de skins está vacío"
	end
	local seenIds: { [string]: boolean } = {}
	local seenPasses: { [number]: boolean } = {}
	for _, skin in list do
		if type(skin.id) ~= "string" or skin.id == "" then
			return false, "skin con id inválido"
		end
		if type(skin.fishId) ~= "string" or skin.fishId == "" then
			return false, string.format("skin %s con fishId inválido", skin.id)
		end
		if type(skin.displayName) ~= "string" or skin.displayName == "" then
			return false, string.format("skin %s con displayName inválido", skin.id)
		end
		if
			type(skin.passId) ~= "number"
			or skin.passId <= 0
			or math.floor(skin.passId) ~= skin.passId
		then
			return false, string.format("skin %s con passId inválido", skin.id)
		end
		if seenIds[skin.id] then
			return false, string.format("id de skin duplicado: %s", skin.id)
		end
		if seenPasses[skin.passId] then
			return false, string.format("passId duplicado: %d", skin.passId)
		end
		seenIds[skin.id] = true
		seenPasses[skin.passId] = true
	end
	return true, nil
end

table.freeze(SkinCatalog)

return SkinCatalog
