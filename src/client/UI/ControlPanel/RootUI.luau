local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Button = require(script.Parent.Elements.Button)
local React = require(ReplicatedStorage.Packages.React)
local e = React.createElement
local function rootui()
	local visible, setvis = React.useState(false)
	React.useEffect(function()
		local connection = UserInputService.InputBegan:Connect(function(input, gameProcessed)
			if gameProcessed then
				return
			end

			if input.KeyCode == Enum.KeyCode.RightControl then
				setvis(function(old)
					return not old
				end)
			end
		end)

		return function()
			connection:Disconnect()
		end
	end, {})
	return e("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	}, {
		window = visible and e("Frame", {
			BackgroundColor3 = Color3.fromRGB(170, 255, 255),
			BackgroundTransparency = 0.2,
			Position = UDim2.fromScale(0.3, 0.85),
			Size = UDim2.fromScale(0.5, -0.73),
		}, {
			Corner = e("UICorner", { CornerRadius = UDim.new(0, 10) }),
			Button1 = e(Button, {
				Text = "Emulator Screen",
				Id = 1,
				OnActivated = function()
					setvis(false)
				end,
				Location = 1,
			}),
			Button2 = e(Button, {
				Text = "uart",
				Id = 2,
				OnActivated = function()
					setvis(false)
				end,
				Location = 2,
			}),
		}),
	})
end
return rootui
