local displayControl = {}

local BASE = 0x10030000
local WIDTH = 160
local HEIGHT = 120
local FRAMEBUFFER = 0x10040000

function displayControl.read(address: number, bytecount: number, signed: boolean)
	local offset = address - BASE

	if bytecount ~= 4 then
		error("Unsupported display-control read size")
	end

	if offset == 0 then
		return WIDTH
	elseif offset == 4 then
		return HEIGHT
	elseif offset == 8 then
		return FRAMEBUFFER
	end

	error(string.format("Invalid display-control read: 0x%X", address))
end

function displayControl.write(address: number, bytecount: number, value: number, signed: boolean)
	error(string.format("Display-control register is read-only: 0x%X", address))
end

return displayControl
