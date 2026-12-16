local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local screen = require(script.Parent.Parent.Services.screen)
local localplayer = Players.LocalPlayer
local playergui = localplayer.PlayerGui
local Emulator = {}

local WIDTH, HEIGHT = screen.WIDTH, screen.HEIGHT
local framebuffer = screen.getFramebuffer()
function Emulator.OnLoad()
	print("Screen is ran")
	local ScreenGUI = Instance.new("ScreenGui")
	ScreenGUI.Parent = playergui
	ScreenGUI.Name = "EmulatorDisplay"
	ScreenGUI.IgnoreGuiInset = true
	ScreenGUI.ScreenInsets = Enum.ScreenInsets.None

	local imagelabel = Instance.new("ImageLabel")
	imagelabel.Parent = ScreenGUI
	imagelabel.Position = UDim2.fromScale(0, 0)
	imagelabel.Size = UDim2.fromScale(1, 1)
	imagelabel.Name = "EmulatorScreen"
	imagelabel.BackgroundTransparency = 0
	imagelabel.BackgroundColor3 = Color3.fromRGB(0, 0, 0)

	local editableImage = AssetService:CreateEditableImage({
		Size = Vector2.new(WIDTH, HEIGHT),
	})

	screen.dirty = true
	imagelabel.ImageContent = Content.fromObject(editableImage)

	local function UpdateLoop()
		if not screen.dirty then
			return
		end
		--print("Fetched")

		editableImage:WritePixelsBuffer(Vector2.new(0, 0), Vector2.new(WIDTH, HEIGHT), framebuffer())

		screen.dirty = false
	end

	local interval = 1 / 60
	local count = 0
	print("Fetching")
	RunService.RenderStepped:Connect(function(deltaTime)
		count += deltaTime

		if count >= interval then
			count %= interval
			UpdateLoop()
		end
	end)
end

return Emulator
