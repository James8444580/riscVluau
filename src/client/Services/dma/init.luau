--!native
--!optimize 2
local dma = {}
local memory = require(script.Parent.memory.memory)
local screen = require(script.Parent.screen)
local Framebuffer = screen.getFramebuffer()
local copyToBuffer = memory.copyToBuffer
local dmabase = 0x100C0000
local band, rshift = bit32.band, bit32.rshift
local readu32, writeu32 = buffer.readu32, buffer.writeu32
-- register offsets
local SOURCE = 0
local DESTINATION = 4
local LENGTH = 8
local COMMAND = 0x0C
local ChangeFrameBuffer = 0x10
-- registers
local source_address = 0
local destination_address = 0
local datalength = 0
local write_framebuffersetting = 0 --0 ram 1 frame buffer
-- commands
local startTransfer = 1
local reset = 2
--
local memorybuffer = memory.storage
local memorybase = memory.BASE
local loadPalette = 3
local drawIndexed = 4
local palette = table.create(256, 0)
local function executeCommand(cmd)
	if cmd == startTransfer then
		if write_framebuffersetting ~= 0 and write_framebuffersetting ~= 1 then
			error("Invalid DMA destination mode")
		end
		if write_framebuffersetting == 0 then
			if
				source_address < destination_address + datalength
				and destination_address < source_address + datalength
			then
				error("Overlapping memory copy")
			end
			copyToBuffer(memorybuffer, source_address, datalength, destination_address - memorybase)
		else
			copyToBuffer(Framebuffer, source_address, datalength, destination_address)
			screen.dirty = true
			write_framebuffersetting = 0
		end
	elseif cmd == reset then
		source_address = 0
		destination_address = 0
		datalength = 0
	elseif cmd == loadPalette then
		local base = source_address - memorybase
		for i = 0, 255 do
			palette[i + 1] = buffer.readu32(memorybuffer, base + i * 4)
		end
	elseif cmd == drawIndexed then
		local base = source_address - memorybase
		local pal = palette
		local fb = Framebuffer
		local src = memorybuffer
		local n = datalength
		local quads = rshift(n, 2)

		for q = 0, quads - 1 do
			local w = readu32(src, base + q * 4)
			local o = q * 16
			writeu32(fb, o, pal[band(w, 255) + 1])
			writeu32(fb, o + 4, pal[band(rshift(w, 8), 255) + 1])
			writeu32(fb, o + 8, pal[band(rshift(w, 16), 255) + 1])
			writeu32(fb, o + 12, pal[rshift(w, 24) + 1])
		end
		for i = quads * 4, n - 1 do
			writeu32(fb, i * 4, pal[buffer.readu8(src, base + i) + 1])
		end
	end
	screen.dirty = true
end

function dma.write(address, bytecount, value, signed)
	if bytecount ~= 4 then
		error("DMA requires 32-bit writes")
	end
	local offset = address - dmabase
	if offset == COMMAND then
		executeCommand(value)
	elseif offset == DESTINATION then
		destination_address = value
	elseif offset == LENGTH then
		datalength = value
	elseif offset == SOURCE then
		source_address = value
	elseif offset == ChangeFrameBuffer then
		write_framebuffersetting = value
	end
end

function dma.read(address, bytecount, signed)
	if bytecount ~= 4 then
		error("DMA requires 32-bit reads")
	end
	local offset = address - dmabase
	if offset == COMMAND then
		return 0
	elseif offset == DESTINATION then
		return destination_address
	elseif offset == LENGTH then
		return datalength
	elseif offset == SOURCE then
		return source_address
	end
	return 0
end
return dma
