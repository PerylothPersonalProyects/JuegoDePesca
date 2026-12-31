--!strict
-- Feedback visual del cliente (R13/D10): en el pique (state bite) aparece un splash geométrico
-- en la boya (Part plano translúcido + Tween de escala/transparencia, 0.4 s). Sin assets ni
-- ids de sonido/textura externos. El popup de captura lo hace el HUD.

local TweenService = game:GetService("TweenService")

export type FeedbackDeps = {
	config: any,
}

export type FeedbackController = {
	apply: (any, any) -> (),
}

local SPLASH_SECONDS = 0.4

local Feedback = {}

function Feedback.new(deps: FeedbackDeps): FeedbackController
	local config = deps.config
	local palette = config.Palette

	local function spawnSplash(position: { x: number, y: number, z: number }): ()
		local style = palette.water
		local part = Instance.new("Part")
		part.Name = "FishingSplash"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Material = (Enum.Material :: any)[style.material]
		part.Color = Color3.fromHex(style.color)
		part.Size = Vector3.new(1.2, 0.06, 1.2)
		part.CFrame = CFrame.new(position.x, position.y + 0.05, position.z)
		part.Transparency = 0.3
		part.Parent = workspace

		local info = TweenInfo.new(SPLASH_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		local tween = TweenService:Create(part, info, {
			Size = Vector3.new(3.4, 0.06, 3.4),
			Transparency = 1,
		})
		tween.Completed:Connect(function()
			part:Destroy()
		end)
		tween:Play()
	end

	local function apply(_self: any, fact: any): ()
		if type(fact) ~= "table" then
			return
		end
		if fact.kind ~= "state" or fact.phase ~= "bite" then
			return
		end
		local index = config.spotIndex(fact.spotId)
		if index == nil then
			return
		end
		spawnSplash(config.bobberPosition(index))
	end

	return {
		apply = apply,
	}
end

return Feedback
