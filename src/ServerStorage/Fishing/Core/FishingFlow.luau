--!strict
-- Orquestación del flujo de pesca, compra de skin y flush.
-- No toca APIs de Roblox: todos los puertos y módulos (reglas, schema, política, catálogo,
-- store de perfiles, leaderboard, cliente de passes, sink de analytics y RNG) se inyectan.
-- El mismo módulo corre en el Bootstrap del server y en los tests de Lune.
--
-- Reglas clave:
-- - Load fallido => sesión bloqueada (no muta, no guarda).
-- - Captura: roll -> applyCatch -> leaderboard local -> evento -> pendiente (se guarda en flush).
-- - Skin: ownership EN VIVO; permanente entra a la cache, trial da acceso runtime y NO se persiste.
-- - Prompt: re-verificación en vivo vía passClient.reverify (ignora wasPurchased).
-- - pass_purchased: solo transición a permanente en la sesión, una vez por pase, nunca trial.

export type PlayerLike = {
	UserId: number,
	Name: string?,
}

export type Session = {
	player: { UserId: number, Name: string },
	userId: number,
	name: string,
	profile: any,
	pending: any,
	blocked: boolean,
	blockReason: string?,
	permanentAtJoin: { [number]: boolean },
	emittedPass: { [number]: boolean },
}

export type CastResult = {
	ok: boolean,
	caught: boolean,
	rarity: string?,
	weightKg: number?,
	skinId: string?,
	totalKg: number,
	reason: string?,
}

export type PromptResult = {
	ok: boolean,
	enabled: boolean,
	permanent: boolean,
	temporary: boolean,
	skinId: string?,
	reason: string?,
}

export type FlushResult = {
	saved: boolean,
	skipped: boolean,
	error: string?,
}

export type FishingFlowDeps = {
	rules: any,
	schema: any,
	policy: any,
	passLookup: any,
	analyticsPlan: any,
	catalog: any,
	profileStore: any,
	leaderboard: any,
	passClient: any,
	sink: any,
	rng: () -> number,
}

export type FishingFlow = {
	join: (PlayerLike) -> Session,
	castLine: (Session) -> CastResult,
	finishPrompt: (Session, number, boolean) -> PromptResult,
	flush: (Session) -> FlushResult,
}

local FishingFlow = {}

local function emptySkinDelta(skinId: string, desired: boolean): any
	return {
		kgAdded = 0,
		fishAdded = 0,
		byRarity = { normal = 0, rare = 0, epic = 0 },
		ownedSkins = { [skinId] = desired },
	}
end

function FishingFlow.new(deps: FishingFlowDeps): FishingFlow
	local rules = deps.rules
	local schema = deps.schema
	local policy = deps.policy
	local passLookup = deps.passLookup
	local analyticsPlan = deps.analyticsPlan
	local catalog = deps.catalog
	local profileStore = deps.profileStore
	local leaderboard = deps.leaderboard
	local passClient = deps.passClient
	local sink = deps.sink
	local rng = deps.rng

	local function safeEmit(player: any, event: any): ()
		-- Un sink roto jamás rompe el gameplay ni el guardado.
		pcall(function()
			sink.emit(player, event)
		end)
	end

	-- Reconciliación de cache de una skin: solo el ownership permanente se persiste.
	-- El trial (temporal) nunca entra acá como `true`.
	local function setOwnedSkin(session: Session, skinId: string, desired: boolean): ()
		local isOwned = session.profile.ownedSkins[skinId] == true
		if desired == isOwned then
			return
		end
		if desired then
			session.profile.ownedSkins[skinId] = true
		else
			session.profile.ownedSkins[skinId] = nil
		end
		session.pending = policy.mergeDelta(session.pending, emptySkinDelta(skinId, desired))
	end

	local function join(player: PlayerLike): Session
		local userId = player.UserId
		local name = tostring(userId)
		if type(player.Name) == "string" and player.Name ~= "" then
			name = player.Name :: string
		end
		local snapshot = { UserId = userId, Name = name }
		local session: Session = {
			player = snapshot,
			userId = userId,
			name = name,
			profile = schema.default(),
			pending = policy.emptyDelta(),
			blocked = false,
			blockReason = nil,
			permanentAtJoin = {},
			emittedPass = {},
		}

		local loaded = profileStore.load(userId)
		if loaded.status == "error" then
			-- Load fallido != jugador nuevo: sesión bloqueada, sin mutar ni guardar.
			session.blocked = true
			session.blockReason = tostring(loaded.message or "error de carga")
			return session
		end
		if loaded.profile ~= nil then
			session.profile = loaded.profile
		end

		-- Snapshot de ownership permanente al entrar (preexistente NO emite pass_purchased)
		-- y reconciliación inicial de la cache ownedSkins contra el vivo.
		for _, skin in catalog.skins do
			local ownership = passClient.ownership(snapshot, skin.passId)
			local permanent = passLookup.isPermanent(ownership)
			session.permanentAtJoin[skin.passId] = permanent
			setOwnedSkin(session, skin.id, permanent)
		end

		leaderboard.update(userId, name, session.profile.totalKg)
		return session
	end

	local function castLine(session: Session): CastResult
		if session.blocked then
			return {
				ok = false,
				caught = false,
				totalKg = session.profile.totalKg,
				reason = "blocked",
			}
		end

		local roll = rules.roll(rng)
		if roll.caught ~= true then
			-- Sin picada: no muta perfil, no toca leaderboard, no emite eventos.
			return { ok = true, caught = false, totalKg = session.profile.totalKg }
		end

		local nextProfile, delta = policy.applyCatch(session.profile, roll)
		session.profile = nextProfile
		session.pending = policy.mergeDelta(session.pending, delta)

		-- Skin automática: ownership EN VIVO del pase del pez capturado.
		local skinId: string? = nil
		local skin = catalog.forFish(roll.rarity)
		if skin ~= nil then
			local ownership = passClient.ownership(session.player, skin.passId)
			local permanent = passLookup.isPermanent(ownership)
			local temporary = passLookup.isTemporary(ownership)
			if permanent or temporary then
				skinId = skin.id
			end
			-- Solo lo permanente entra a la cache; el trial no se persiste.
			setOwnedSkin(session, skin.id, permanent)
		end

		leaderboard.update(session.userId, session.name, session.profile.totalKg)

		local event = analyticsPlan.catchEvent(roll, session.profile)
		if event ~= nil then
			safeEmit(session.player, event)
		end

		return {
			ok = true,
			caught = true,
			rarity = roll.rarity,
			weightKg = roll.weightKg,
			skinId = skinId,
			totalKg = session.profile.totalKg,
		}
	end

	local function finishPrompt(
		session: Session,
		passId: number,
		wasPurchased: boolean
	): PromptResult
		if session.blocked then
			return {
				ok = false,
				enabled = false,
				permanent = false,
				temporary = false,
				reason = "blocked",
			}
		end
		local skin = catalog.forPassId(passId)
		if skin == nil then
			return {
				ok = false,
				enabled = false,
				permanent = false,
				temporary = false,
				reason = "unknown_pass",
			}
		end

		-- Re-verificación en vivo: `wasPurchased` NO se usa como verdad.
		local ownership = passClient.reverify(session.player, passId, wasPurchased)
		local permanent = passLookup.isPermanent(ownership)
		local temporary = passLookup.isTemporary(ownership)

		if permanent then
			local wasPermanent = session.permanentAtJoin[passId] == true
			local alreadyEmitted = session.emittedPass[passId] == true
			if analyticsPlan.shouldEmitPass(wasPermanent, true, false, alreadyEmitted) then
				session.emittedPass[passId] = true
				safeEmit(session.player, analyticsPlan.passPurchasedEvent(skin.id, passId, false))
			end
			session.permanentAtJoin[passId] = true
			setOwnedSkin(session, skin.id, true)
			return {
				ok = true,
				enabled = true,
				permanent = true,
				temporary = false,
				skinId = skin.id,
			}
		end

		if temporary then
			-- Free trial: acceso runtime, sin cache persistida ni pass_purchased.
			return {
				ok = true,
				enabled = true,
				permanent = false,
				temporary = true,
				skinId = skin.id,
			}
		end

		-- Revocado o denegado: si la cache lo tenía, se reconcilia hacia afuera.
		setOwnedSkin(session, skin.id, false)
		return {
			ok = true,
			enabled = false,
			permanent = false,
			temporary = false,
			reason = "not_owned",
		}
	end

	local function flush(session: Session): FlushResult
		if session.blocked then
			return {
				saved = false,
				skipped = false,
				error = session.blockReason or "blocked",
			}
		end
		if policy.isEmptyDelta(session.pending) then
			return { saved = true, skipped = true }
		end
		local ok = profileStore.save(session.userId, session.pending)
		if not ok then
			-- Lo pendiente se conserva para reintentar en el próximo flush.
			return { saved = false, skipped = false, error = "save failed" }
		end
		session.pending = policy.emptyDelta()
		return { saved = true, skipped = false }
	end

	return {
		join = join,
		castLine = castLine,
		finishPrompt = finishPrompt,
		flush = flush,
	}
end

return FishingFlow
