--!native
--!optimize 2
local root = script.Parent.Parent.Parent.Parent
local ImageDevice = require(script.Parent.Parent.Parent.Parent.Services.ImageDevice)
local clock = require(script.Parent.Parent.Parent.Parent.Services.clock)
local displayControl = require(script.Parent.Parent.Parent.Parent.Services.displayControl)
local dma = require(script.Parent.Parent.Parent.Parent.Services.dma)
local gpu = require(script.Parent.Parent.Parent.Parent.Services.gpu)
local rng = require(script.Parent.Parent.Parent.Parent.Services.rng)
local save = require(script.Parent.Parent.Parent.Parent.Services.save)
local screen = require(root.Services.screen)
local uart = require(root.Services.uart.uart)
local Keyboard = require(root.Services.keyboard)
local memory = require(root.Services.memory.memory)

local bus = {}
local RAM_START = memory.BASE
local RAM_END = RAM_START + memory.SIZE - 1
local memorymap = {
	{ start = RAM_START, endloc = RAM_END - 1, device = memory },
	{ start = 0x10080000, endloc = 0x10080003, device = clock },
	{ start = 0x10020000, endloc = 0x10020007, device = Keyboard },
	{ start = 0x10040000, endloc = 0x1007E7FF, device = screen },
	{ start = 0x10010000, endloc = 0x1001000B, device = uart },
	{ start = 0x10030000, endloc = 0x1003000B, device = displayControl },
	{ start = 0x100B0000, endloc = 0x100B000F, device = ImageDevice },
	{ start = 0x100A0000, endloc = 0x100A001F, device = gpu },
	{ start = 0x10090000, endloc = 0x10090003, device = rng },
	{ start = 0x100C0000, endloc = 0x100CFFFF, device = dma },
	{ start = 0x100D0000, endloc = 0x100D0007, device = save },
}

function bus.new()
	return bus
end

local ramRead: (number, number, boolean) -> number, ramWrite: (number, number, number, boolean) -> () =
	memory.read, memory.write
local mapCount = #memorymap
local pagemap = {}
for i = 2, mapCount do
	local entry = memorymap[i]
	for page = bit32.rshift(entry.start, 16), bit32.rshift(entry.endloc, 16) do
		assert(not pagemap[page], `Page already occupied {page}`)
		pagemap[page] = entry
	end
end
function bus:read(address: number, bytecount: number, signed: boolean)
	address = bit32.band(address, 0xFFFFFFFF)
	if address >= RAM_START and address + bytecount - 1 <= RAM_END then
		return ramRead(address, bytecount, signed), false
	end

	local ls = pagemap[bit32.rshift(address, 16)]
	if ls and ls.start <= address and address + bytecount - 1 <= ls.endloc then
		return ls.device.read(address, bytecount, signed), false
	end
	warn("Unkown device")
	return nil, true
end

function bus:write(address: number, bytecount: number, write: number, signed: boolean)
	address = bit32.band(address, 0xFFFFFFFF)
	if address >= RAM_START and address + bytecount - 1 <= RAM_END then
		ramWrite(address, bytecount, write, signed)
		return false
	end

	local ls = pagemap[bit32.rshift(address, 16)]
	if ls and ls.start <= address and address + bytecount - 1 <= ls.endloc then
		ls.device.write(address, bytecount, write, signed)
		return false
	end
	warn("Unkown device ")
	return true
end

return bus
