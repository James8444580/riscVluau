local screen = {}

local BASE = 0x10040000
local WIDTH, HEIGHT = 320, 200
local SIZE = WIDTH * HEIGHT * 4

local framebuffer = buffer.create(SIZE)
screen.dirty = false
screen.WIDTH = WIDTH
screen.HEIGHT = HEIGHT

function screen.write(address, bytecount, value, signed)
	--print("SCREEN WRITE:", string.format("0x%X", address), value)
	local offset = address - BASE
	if bytecount == 4 then
		buffer.writeu32(framebuffer, offset, value)
	else
		for i = 0, bytecount - 1 do
			buffer.writeu8(framebuffer, offset + i, bit32.band(bit32.rshift(value, i * 8), 0xFF))
		end
	end

	screen.dirty = true
end
function screen.loadImage(imageBuffer)
	assert(buffer.len(imageBuffer) == SIZE, "Image buffer must be exactly " .. SIZE .. " bytes")

	buffer.copy(
		framebuffer, -- destination
		0, -- destination offset
		imageBuffer, -- source
		0, -- source offset
		SIZE -- number of bytes
	)

	screen.dirty = true
end
function screen.getFramebuffer(): buffer
	return framebuffer
end

return screen
