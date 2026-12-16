local imageDevice = {}

local memory = require(script.Parent.memory.memory)
local screen = require(script.Parent.screen)

local BASE = 0x100B0000
local IMAGE_SIZE = 160 * 120 * 4

local sourceAddress = 0
local imageLength = 0
local CLEAR_COLOR = 12 -- offset 0x0C
local clearColor = 0xFF000000
local copyToBuffer: (buffer, number, number) -> () = memory.copyToBuffer
local getFramebuffer: () -> buffer = screen.getFramebuffer
function imageDevice.write(address, bytecount, value, signed)
	if bytecount ~= 4 then
		error("Image device requires 32-bit writes")
	end

	local offset = address - BASE

	if offset == 4 then
		sourceAddress = value
	elseif offset == 8 then
		imageLength = value
	elseif offset == 0 then
		if value == 1 then
			if imageLength ~= IMAGE_SIZE then
				error("Incorrect image size")
			end

			copyToBuffer(getFramebuffer(), sourceAddress, imageLength)

			screen.dirty = true
		elseif value == 2 then
			local framebuffer = getFramebuffer()

			for i = 0, (IMAGE_SIZE / 4) - 1 do
				buffer.writeu32(framebuffer, i * 4, clearColor)
			end

			screen.dirty = true
		end
	elseif offset == CLEAR_COLOR then
		clearColor = value
	end
end

imageDevice.name = "Image Device"

return imageDevice
