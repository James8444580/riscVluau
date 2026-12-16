local UserInputService = game:GetService("UserInputService")
local keyboardintercepter = {}
local KEY_BITS = {
	[Enum.KeyCode.W] = 0,
	[Enum.KeyCode.A] = 1,
	[Enum.KeyCode.S] = 2,
	[Enum.KeyCode.D] = 3,
	[Enum.KeyCode.Space] = 4,
	[Enum.KeyCode.Return] = 5,
	[Enum.KeyCode.Backspace] = 6,
	[Enum.KeyCode.LeftControl] = 7,
	[Enum.KeyCode.LeftShift] = 8,
	[Enum.KeyCode.Y] = 9,
	[Enum.KeyCode.N] = 10,
	[Enum.KeyCode.Tab] = 11,
	[Enum.KeyCode.Q] = 12,
	[Enum.KeyCode.E] = 13,
	[Enum.KeyCode.One] = 14,
	[Enum.KeyCode.Two] = 15,
	[Enum.KeyCode.Three] = 16,
	[Enum.KeyCode.Four] = 17,
}
local keystate = 0
function keyboardintercepter.OnLoad()
	UserInputService.InputBegan:Connect(function(input: InputObject, gameprocessed)
		if gameprocessed then
			return
		end
		local bit = KEY_BITS[input.KeyCode]
		if bit ~= nil then
			keystate = bit32.bor(keystate, bit32.lshift(1, bit))
		end
	end)
	UserInputService.InputEnded:Connect(function(input, gameProcessedEvent)
		local bit = KEY_BITS[input.KeyCode]
		if bit ~= nil then
			keystate = bit32.band(keystate, bit32.bnot(bit32.lshift(1, bit)))
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		keystate = 0
	end)
end
function keyboardintercepter.read(address, bytecount, signed)
	return keystate
end
function keyboardintercepter.write(address, bytecount, value, signed) end
return keyboardintercepter
