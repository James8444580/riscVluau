--!native
--!optimize 2
local UserInputService = game:GetService("UserInputService")
local keyboardintercepter = {}
local KEY_BITS = {
	[Enum.KeyCode.A] = string.byte("a"),
	[Enum.KeyCode.B] = string.byte("b"),
	[Enum.KeyCode.C] = string.byte("c"),
	[Enum.KeyCode.D] = string.byte("d"),
	[Enum.KeyCode.E] = string.byte("e"),
	[Enum.KeyCode.F] = string.byte("f"),
	[Enum.KeyCode.G] = string.byte("g"),
	[Enum.KeyCode.H] = string.byte("h"),
	[Enum.KeyCode.I] = string.byte("i"),
	[Enum.KeyCode.J] = string.byte("j"),
	[Enum.KeyCode.K] = string.byte("k"),
	[Enum.KeyCode.L] = string.byte("l"),
	[Enum.KeyCode.M] = string.byte("m"),
	[Enum.KeyCode.N] = string.byte("n"),
	[Enum.KeyCode.O] = string.byte("o"),
	[Enum.KeyCode.P] = string.byte("p"),
	[Enum.KeyCode.Q] = string.byte("q"),
	[Enum.KeyCode.R] = string.byte("r"),
	[Enum.KeyCode.S] = string.byte("s"),
	[Enum.KeyCode.T] = string.byte("t"),
	[Enum.KeyCode.U] = string.byte("u"),
	[Enum.KeyCode.V] = string.byte("v"),
	[Enum.KeyCode.W] = string.byte("w"),
	[Enum.KeyCode.X] = string.byte("x"),
	[Enum.KeyCode.Y] = string.byte("y"),
	[Enum.KeyCode.Z] = string.byte("z"),
	[Enum.KeyCode.Zero] = string.byte("0"),
	[Enum.KeyCode.One] = string.byte("1"),
	[Enum.KeyCode.Two] = string.byte("2"),
	[Enum.KeyCode.Three] = string.byte("3"),
	[Enum.KeyCode.Four] = string.byte("4"),
	[Enum.KeyCode.Five] = string.byte("5"),
	[Enum.KeyCode.Six] = string.byte("6"),
	[Enum.KeyCode.Seven] = string.byte("7"),
	[Enum.KeyCode.Eight] = string.byte("8"),
	[Enum.KeyCode.Nine] = string.byte("9"),
	[Enum.KeyCode.Space] = string.byte(" "),
	[Enum.KeyCode.Return] = 13, -- KEY_ENTER
	[Enum.KeyCode.Escape] = 27, -- KEY_ESCAPE
	[Enum.KeyCode.Tab] = 9,
	[Enum.KeyCode.Backspace] = 127,
	[Enum.KeyCode.Up] = 0xAD,
	[Enum.KeyCode.Down] = 0xAF,
	[Enum.KeyCode.Left] = 0xAC,
	[Enum.KeyCode.Right] = 0xAE,

	-- Modifiers
	[Enum.KeyCode.LeftShift] = 0xB6,
	[Enum.KeyCode.RightShift] = 0xB6,
	[Enum.KeyCode.Space] = 0xA2, -- KEY_USE (was string.byte(" "))
	[Enum.KeyCode.LeftControl] = 0xA3, -- KEY_FIRE
	[Enum.KeyCode.RightControl] = 0xA3, -- KEY_FIRE
	[Enum.KeyCode.LeftAlt] = 0xB8, -- KEY_RALT, strafe modifier
	[Enum.KeyCode.RightAlt] = 0xB8,
	-- Punctuation
	[Enum.KeyCode.Minus] = string.byte("-"),
	[Enum.KeyCode.Equals] = string.byte("="),
	[Enum.KeyCode.LeftBracket] = string.byte("["),
	[Enum.KeyCode.RightBracket] = string.byte("]"),
	[Enum.KeyCode.Semicolon] = string.byte(";"),
	[Enum.KeyCode.Quote] = string.byte("'"),
	[Enum.KeyCode.Comma] = string.byte(","),
	[Enum.KeyCode.Period] = string.byte("."),
	[Enum.KeyCode.Slash] = string.byte("/"),
	[Enum.KeyCode.BackSlash] = string.byte("\\"),
	[Enum.KeyCode.Backquote] = string.byte("`"),

	-- Function keys
	[Enum.KeyCode.F1] = 0xBB,
	[Enum.KeyCode.F2] = 0xBC,
	[Enum.KeyCode.F3] = 0xBD,
	[Enum.KeyCode.F4] = 0xBE,
	[Enum.KeyCode.F5] = 0xBF,
	[Enum.KeyCode.F6] = 0xC0,
	[Enum.KeyCode.F7] = 0xC1,
	[Enum.KeyCode.F8] = 0xC2,
	[Enum.KeyCode.F9] = 0xC3,
	[Enum.KeyCode.F10] = 0xC4,
	[Enum.KeyCode.F11] = 0xD7,
	[Enum.KeyCode.F12] = 0xD8,
}

local keystack = {}
local head = 1
local tail = 0
local KEYBOARD_BASE = 0x10020000
local function pushKey(key, pressed)
	tail += 1
	keystack[tail] = { key, pressed }
end

local function popKey()
	if head > tail then
		return nil
	end

	local event = keystack[head]
	keystack[head] = nil
	head += 1

	if head > tail then
		head = 1
		tail = 0
	end

	return event
end
function keyboardintercepter.OnLoad()
	UserInputService.InputBegan:Connect(function(input: InputObject, gameprocessed)
		if gameprocessed then
			return
		end
		local key = KEY_BITS[input.KeyCode]
		if not key then
			return
		end
		pushKey(key, 1)
	end)
	UserInputService.InputEnded:Connect(function(input, gameProcessedEvent)
		local key = KEY_BITS[input.KeyCode]
		if not key then
			return
		end
		pushKey(key, 0)
	end)
end
function keyboardintercepter.read(address: number, bytecount, signed)
	local offset: number = address - KEYBOARD_BASE
	if offset == 0x00 then
		return if head > tail then 0 else 1
	elseif offset == 0x04 then
		if head > tail then
			return 0
		end

		local event = popKey()
		return bit32.bor(event[1], bit32.lshift(event[2], 8))
	else
		warn("Unkown offset")
		return 0
	end
end
function keyboardintercepter.write(address, bytecount, value, signed) end
return keyboardintercepter
