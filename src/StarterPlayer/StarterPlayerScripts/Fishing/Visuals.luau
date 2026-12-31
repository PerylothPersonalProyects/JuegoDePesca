--!strict
-- Visuales del cliente (R13/D10): caña sin Tool, boya y línea reaccionando SÓLO a facts.
-- Caña = Part fina welded a la mano (R15 RightHand / R6 Right Arm); boya = Part anclada en
-- `config.bobberPosition`; línea = Beam del tip de la caña a la boya. Todo local del cliente,
-- sin assets externos. state wait -> muestra caña+boya+línea; bite -> la boya pica; idle/result
-- -> oculta boya y línea tras 0.3 s. reset() (CharacterAdded) reconstruye la caña y oculta todo.

local TweenService = game:GetService("TweenService")

export type VisualsDeps = {
	player: Player,
	config: any,
}

export type VisualsController = {
	apply: (any, any) -> (),
	reset: (any) -> (),
}

local HIDE_DELAY_SECONDS = 0.3
local BITE_BOUNCE_SECONDS = 0.15
local BITE_DIP = 0.3

local Visuals = {}

local function findHand(character: any): any?
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if hand ~= nil then
		return hand
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return nil
	end
	local limbName = if humanoid.RigType == Enum.HumanoidRigType.R15
		then "RightHand"
		else "Right Arm"
	return character:WaitForChild(limbName, 3)
end

function Visuals.new(deps: VisualsDeps): VisualsController
	local player = deps.player
	local config = deps.config
	local palette = config.Palette

	local folder = Instance.new("Folder")
	folder.Name = "FishingVisuals"
	folder.Parent = workspace

	local bobber = Instance.new("Part")
	bobber.Name = "FishingBobber"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.45, 0.45, 0.45)
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.Massless = true
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Color = Color3.fromHex(palette.marker.color)
	bobber.Transparency = 1

	local bobberAttachment = Instance.new("Attachment")
	bobberAttachment.Name = "LineEnd"
	bobberAttachment.Position = Vector3.new(0, 0.22, 0)
	bobberAttachment.Parent = bobber
	bobber.Parent = folder

	local rod: Part? = nil
	local rodTip: Attachment? = nil
	local beam: Beam? = nil
	local biteTween: Tween? = nil
	local bobberBase = Vector3.new(0, 0, 0)
	local hideToken = 0

	local function stopBite(): ()
		if biteTween ~= nil then
			biteTween:Cancel()
			biteTween = nil
		end
	end

	local function destroyRod(): ()
		if rod ~= nil then
			rod:Destroy()
		end
		rod = nil
		rodTip = nil
		beam = nil
	end

	local function createRod(character: any): ()
		destroyRod()
		local hand = findHand(character)
		if hand == nil then
			return
		end
		local style = palette.rod
		local part = Instance.new("Part")
		part.Name = "FishingRod"
		part.Anchored = false
		part.CanCollide = false
		part.Massless = true
		part.Material = (Enum.Material :: any)[style.material]
		part.Color = Color3.fromHex(style.color)
		part.Size = Vector3.new(0.16, 3, 0.16)
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.CFrame = hand.CFrame
			* CFrame.new(0.25, -0.9, -0.65)
			* CFrame.Angles(math.rad(-55), 0, 0)

		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part

		local tip = Instance.new("Attachment")
		tip.Name = "RodTip"
		tip.Position = Vector3.new(0, 1.5, 0)
		tip.Parent = part

		part.Parent = folder
		rod = part
		rodTip = tip
	end

	local function ensureRod(): ()
		if rod ~= nil then
			return
		end
		local character = player.Character
		if character == nil then
			return
		end
		createRod(character)
	end

	local function ensureBeam(): ()
		if beam ~= nil or rodTip == nil then
			return
		end
		local line = Instance.new("Beam")
		line.Name = "FishingLine"
		line.Attachment0 = rodTip
		line.Attachment1 = bobberAttachment
		line.Width0 = 0.06
		line.Width1 = 0.06
		line.Color = Color3.new(1, 1, 1)
		line.FaceCamera = true
		line.Enabled = true
		line.Parent = rodTip
		beam = line
	end

	local function hideOpenLine(): ()
		stopBite()
		bobber.Transparency = 1
		bobber.Position = bobberBase
		if beam ~= nil then
			beam.Enabled = false
		end
	end

	local function scheduleHide(): ()
		hideToken += 1
		local token = hideToken
		task.delay(HIDE_DELAY_SECONDS, function()
			if hideToken == token then
				hideOpenLine()
			end
		end)
	end

	local function showLine(spotId: any): ()
		local index = config.spotIndex(spotId)
		if index == nil then
			hideOpenLine()
			return
		end
		local point = config.bobberPosition(index)
		bobberBase = Vector3.new(point.x, point.y, point.z)
		stopBite()
		bobber.Position = bobberBase
		bobber.Transparency = 0
		ensureBeam()
		if beam ~= nil then
			beam.Enabled = true
		end
	end

	local function playBite(): ()
		stopBite()
		local info = TweenInfo.new(
			BITE_BOUNCE_SECONDS,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out,
			-1,
			true
		)
		local target = { Position = bobberBase + Vector3.new(0, -BITE_DIP, 0) }
		local tween = TweenService:Create(bobber, info, target)
		biteTween = tween
		tween:Play()
	end

	local function apply(_self: any, fact: any): ()
		if type(fact) ~= "table" then
			return
		end
		if fact.kind == "state" then
			if fact.phase == "wait" then
				hideToken += 1
				ensureRod()
				showLine(fact.spotId)
			elseif fact.phase == "bite" then
				hideToken += 1
				ensureRod()
				showLine(fact.spotId)
				playBite()
			elseif fact.phase == "idle" then
				scheduleHide()
			end
		elseif fact.kind == "result" then
			scheduleHide()
		end
	end

	local function reset(_self: any): ()
		hideToken += 1
		hideOpenLine()
		destroyRod()
		local character = player.Character
		if character ~= nil then
			createRod(character)
		end
	end

	return {
		apply = apply,
		reset = reset,
	}
end

return Visuals
