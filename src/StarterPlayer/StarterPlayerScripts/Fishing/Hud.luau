--!strict
-- HUD mínimo del cliente (R13/D10): ScreenGui armada por código, ResetOnSpawn=false.
-- Pinta SÓLO la vista que produce HudModel a partir de facts del server; el popup se oculta
-- solo a los 2.5 s con token propio. Armada por código y sin assets externos.

local HudModel = require(script.Parent:WaitForChild("HudModel"))

export type HudDeps = {
	player: Player,
}

export type HudController = {
	apply: (any, any) -> (),
	reset: (any) -> (),
}

local POPUP_SECONDS = 2.5

local Hud = {}

function Hud.new(deps: HudDeps): HudController
	local player = deps.player
	local playerGui = player:WaitForChild("PlayerGui")
	local model = HudModel.new()

	local gui = Instance.new("ScreenGui")
	gui.Name = "FishingHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Name = "Status"
	statusLabel.AnchorPoint = Vector2.new(0.5, 1)
	statusLabel.Position = UDim2.new(0.5, 0, 1, -24)
	statusLabel.Size = UDim2.new(0.6, 0, 0, 44)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.TextSize = 24
	statusLabel.TextColor3 = Color3.new(1, 1, 1)
	statusLabel.TextStrokeTransparency = 0.4
	statusLabel.Text = ""
	statusLabel.Parent = gui

	local popup = Instance.new("Frame")
	popup.Name = "Popup"
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(0.5, 0.35)
	popup.Size = UDim2.fromOffset(320, 96)
	popup.BackgroundColor3 = Color3.fromRGB(20, 32, 46)
	popup.BackgroundTransparency = 0.15
	popup.BorderSizePixel = 0
	popup.Visible = false

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(12, 10)
	title.Size = UDim2.new(1, -24, 0, 40)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextSize = 22
	title.TextColor3 = Color3.new(1, 1, 1)
	title.Text = ""
	title.Parent = popup

	local detail = Instance.new("TextLabel")
	detail.Name = "Detail"
	detail.Position = UDim2.fromOffset(12, 52)
	detail.Size = UDim2.new(1, -24, 0, 30)
	detail.BackgroundTransparency = 1
	detail.Font = Enum.Font.Gotham
	detail.TextSize = 18
	detail.TextColor3 = Color3.fromRGB(214, 228, 240)
	detail.Text = ""
	detail.Parent = popup

	popup.Parent = gui
	gui.Parent = playerGui

	local popupToken = 0

	local function paint(view: any): ()
		statusLabel.Text = view.status or ""
		if view.popup ~= nil then
			title.Text = view.popup.title or ""
			detail.Text = view.popup.detail or ""
			popup.Visible = true
			popupToken += 1
			local token = popupToken
			task.delay(POPUP_SECONDS, function()
				if popupToken == token then
					popup.Visible = false
				end
			end)
		end
	end

	local function apply(_self: any, fact: any): ()
		paint(model:apply(fact))
	end

	local function reset(_self: any): ()
		popupToken += 1
		popup.Visible = false
		paint(model:reset())
	end

	return {
		apply = apply,
		reset = reset,
	}
end

return Hud
