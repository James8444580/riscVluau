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
	local convertedBuffer = buffer.create(WIDTH * HEIGHT * 4)

	local function UpdateLoop()
		if not screen.dirty then
			return
		end
		for i = 0, WIDTH * HEIGHT - 1 do
			local offset = i * 4
			local pixel = buffer.readu32(framebuffer, offset)

			local r = bit32.band(pixel, 0x00FF0000)
			local g = bit32.band(pixel, 0x0000FF00)
			local b = bit32.band(pixel, 0x000000FF)

			-- RGBA byte order, alpha forced opaque
			buffer.writeu32(convertedBuffer, offset, bit32.bor(0xFF000000, bit32.lshift(b, 16), g, bit32.rshift(r, 16)))
		end
		editableImage:WritePixelsBuffer(Vector2.new(0, 0), Vector2.new(WIDTH, HEIGHT), convertedBuffer)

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
