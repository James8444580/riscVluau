--!native
--!optimize 2
local root = script.Parent.Parent.Parent.Parent
local ImageDevice = require(script.Parent.Parent.Parent.Parent.Services.ImageDevice)
local clock = require(script.Parent.Parent.Parent.Parent.Services.clock)
local displayControl = require(script.Parent.Parent.Parent.Parent.Services.displayControl)
local dma = require(script.Parent.Parent.Parent.Parent.Services.dma)
local gpu = require(script.Parent.Parent.Parent.Parent.Services.gpu)
local rng = require(script.Parent.Parent.Parent.Parent.Services.rng)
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
}

function bus.new()
	return bus
end

local ramRead, ramWrite = memory.read, memory.write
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
function bus.NoOnLoad()
	local BASE = 0x80000000

	assert(bus:write(BASE, 4, 123, false) == false, "write 1")
	local actual, ok = bus:read(BASE, 4, false)
	assert(not ok and actual == 123, "read 1")

	assert(bus:write(BASE + 100, 4, 456, false) == false, "write 2")
	actual, ok = bus:read(BASE + 100, 4, false)
	assert(not ok and actual == 456, "read 2")

	-- Unmapped access should fail.
	local value
	value, ok = bus:read(0x90000000, 4, false)
	assert(ok and value == nil, "unmapped read")
	assert(bus:write(0x90000000, 4, 123, false) == true, "unmapped write")
end
return bus
