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
local readu32 = buffer.readu32
local function clear()
	local framebuffer = getFramebuffer()

	local pixelCount = screen.WIDTH * screen.HEIGHT

	for i = 0, pixelCount - 1 do
		writeu32(framebuffer, i * 4, clearColor)
	end

	screen.dirty = true
end

local function drawImage()
	local framebuffer = getFramebuffer()
	local requiredSize = imageWidth * imageHeight * 4

	if imageBuffer == nil or imageSize ~= requiredSize then
		imageBuffer = buffer.create(requiredSize)
		imageSize = requiredSize
	end

	copyToBuffer(imageBuffer, sourceAddress, imageSize)

	for iy = 0, imageHeight - 1 do
		for ix = 0, imageWidth - 1 do
			local screenX = destinationX + ix
			local screenY = destinationY + iy

			if screenX >= 0 and screenX < screen.WIDTH and screenY >= 0 and screenY < screen.HEIGHT then
				local sourceOffset = (iy * imageWidth + ix) * 4
				local destinationOffset = (screenY * screen.WIDTH + screenX) * 4

				local pixel = readu32(imageBuffer, sourceOffset)

				writeu32(framebuffer, destinationOffset, pixel)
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
