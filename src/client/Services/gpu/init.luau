--!native
--!optimize 2

local gpu = {}

local memory = require(script.Parent.memory.memory)
local screen = require(script.Parent.screen)

local BASE = 0x100A0000

-- Register offsets
local COMMAND = 0x00
local SOURCE = 0x04
local WIDTH = 0x08
local HEIGHT = 0x0C
local X = 0x10
local Y = 0x14
local COLOR = 0x18
local STATUS = 0x1C

-- Commands
local CMD_CLEAR = 1
local CMD_DRAW_IMAGE = 2
local CMD_DRAW_RECT = 3
local CMD_PRESENT = 4

-- Device registers
local sourceAddress = 0
local imageWidth = 0
local imageHeight = 0
local destinationX = 0
local destinationY = 0
local clearColor = 0xFF000000
local status = 0
local copyToBuffer = memory.copyToBuffer
local imageSize = 0
local imageBuffer = nil
local getFramebuffer = screen.getFramebuffer
local writeu32 = buffer.writeu32
local function clear()
	local framebuffer = getFramebuffer()

	local pixelCount = screen.WIDTH * screen.HEIGHT

	for i = 0, pixelCount - 1 do
		writeu32(framebuffer, i * 4, clearColor)
	end

	screen.dirty = true
end
local band, rshift = bit32.band, bit32.rshift
local readu8, writeu8, readu32 = buffer.readu8, buffer.writeu8, buffer.readu32

local function renderListInner()
	local st, base = memory.storage, memory.BASE
	local q = sourceAddress - base
	local stride = destinationX
	for i = 0, imageWidth - 1 do
		local o = q + i * 28
		local kind = readu32(st, o)
		local dest = readu32(st, o + 4) - base
		local count = readu32(st, o + 8)
		local a = readu32(st, o + 12)
		local step = readu32(st, o + 16)
		local src = readu32(st, o + 20) - base
		local cm = readu32(st, o + 24) - base
		if kind == 1 then
			for _ = 1, count do
				writeu8(st, dest, readu8(st, cm + readu8(st, src + band(rshift(a, 16), 127))))
				dest += stride
				a = band(a + step, 0xFFFFFFFF)
			end
		elseif kind == 2 then
			for _ = 1, count do
				local spot = rshift(a, 26) + band(rshift(a, 4), 0xFC0)
				writeu8(st, dest, readu8(st, cm + readu8(st, src + spot)))
				dest += 1
				a = band(a + step, 0xFFFFFFFF)
			end
		elseif kind == 3 then
			for _ = 1, count do
				local px = readu8(st, cm + readu8(st, src + band(rshift(a, 16), 127)))
				writeu8(st, dest, px)
				writeu8(st, dest + 1, px)
				dest += stride
				a = band(a + step, 0xFFFFFFFF)
			end
		elseif kind == 4 then
			for _ = 1, count do
				local spot = rshift(a, 26) + band(rshift(a, 4), 0xFC0)
				local px = readu8(st, cm + readu8(st, src + spot))
				writeu8(st, dest, px)
				writeu8(st, dest + 1, px)
				dest += 2
				a = band(a + step, 0xFFFFFFFF)
			end
		end
	end
end
local drawTime, drawCalls, lastReport = 0, 0, os.clock()

local function renderList()
	local t0 = os.clock()
	renderListInner()
	drawTime += os.clock() - t0
	drawCalls += 1
	if t0 - lastReport > 2 then
		print(string.format("renderList: %.1f ms/frame over %d frames", drawTime / drawCalls * 1000, drawCalls))
		drawTime, drawCalls, lastReport = 0, 0, t0
	end
end
local function drawImage()
	local fb, W, H = getFramebuffer(), screen.WIDTH, screen.HEIGHT
	local x0 = math.max(destinationX, 0)
	local x1 = math.min(destinationX + imageWidth, W)
	if x1 > x0 then
		for iy = 0, imageHeight - 1 do
			local sy = destinationY + iy
			if sy >= 0 and sy < H then
				buffer.copy(
					fb,
					(sy * W + x0) * 4,
					memory.storage,
					sourceAddress - memory.BASE + (iy * imageWidth + (x0 - destinationX)) * 4,
					(x1 - x0) * 4
				)
			end
		end
	end
	screen.dirty = true
end
local function drawrect()
	local framebuffer = getFramebuffer()
	for iy = 0, imageHeight - 1 do
		for ix = 0, imageWidth - 1 do
			local screenX = destinationX + ix
			local screenY = destinationY + iy

			if screenX >= 0 and screenX < screen.WIDTH and screenY >= 0 and screenY < screen.HEIGHT then
				local destinationOffset = (screenY * screen.WIDTH + screenX) * 4
				writeu32(framebuffer, destinationOffset, clearColor)
			end
		end
	end
	screen.dirty = true
end
local function executeCommand(command)
	if command == CMD_CLEAR then
		clear()
	elseif command == CMD_DRAW_IMAGE then
		drawImage()
	elseif command == CMD_PRESENT then
		screen.dirty = true
	elseif command == CMD_DRAW_RECT then
		drawrect()
	elseif command == 5 then
		renderList()
	end
end

function gpu.write(address, bytecount, value, signed)
	if bytecount ~= 4 then
		error("GPU requires 32-bit writes")
	end

	local offset = address - BASE

	if offset == COMMAND then
		executeCommand(value)
	elseif offset == SOURCE then
		sourceAddress = value
	elseif offset == WIDTH then
		imageWidth = value
	elseif offset == HEIGHT then
		imageHeight = value
	elseif offset == X then
		destinationX = value
	elseif offset == Y then
		destinationY = value
	elseif offset == COLOR then
		clearColor = value
	end
end

function gpu.read(address, bytecount, signed)
	if bytecount ~= 4 then
		error("GPU requires 32-bit reads")
	end

	local offset = address - BASE

	if offset == STATUS then
		return status
	end

	return 0
end

gpu.name = "GPU"

return gpu
