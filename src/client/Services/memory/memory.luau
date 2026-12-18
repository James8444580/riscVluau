--!strict
--!native
--!optimize 2
local memory = {}

memory.BASE = 0x80000000
memory.SIZE = 1024 * 1024 * 32
local storage = buffer.create(memory.SIZE)
memory.storage = storage
local writei8, writei16, writei32, writeu8, writeu16, writeu32 =
	buffer.writei8, buffer.writei16, buffer.writei32, buffer.writeu8, buffer.writeu16, buffer.writeu32
local readi8, readi16, readi32, readu8, readu16, readu32 =
	buffer.readi8, buffer.readi16, buffer.readi32, buffer.readu8, buffer.readu16, buffer.readu32
local signedwriteorno = {
	[true] = {
		[8] = writei8,
		[16] = writei16,
		[32] = writei32,
	},
	[false] = {
		[8] = writeu8,
		[16] = writeu16,
		[32] = writeu32,
	},
}
local function addresstranslation(address: number)
	return address - 0x80000000
end

local bytetofunctionmap = {
	[false] = {
		[1] = readu8,
		[2] = readu16,
		[4] = readu32,
	},
	[true] = {
		[1] = readi8,
		[2] = readi16,
		[4] = readi32,
	},
}
local validreadsize = {
	[1] = true,
	[2] = true,
	[4] = true,
}
function memory.read(address: number, bytecount: number, signed: boolean)
	if bytecount == 4 then
		if signed then
			return readi32(storage, address - 0x80000000)
		end
		return readu32(storage, address - 0x80000000)
	elseif bytecount == 1 and not signed then
		return readu8(storage, address - 0x80000000)
	end
	if not validreadsize[bytecount] then
		error("Unaccepted read size")
	end
	--debugprint(address, bytecount, signed)
	local returnval = bytetofunctionmap[signed][bytecount](storage, addresstranslation(address))
	return returnval
end
function memory.write(address: number, byte: number, write: number, signed: boolean)
	if byte == 4 and not signed then
		writeu32(storage, address - 0x80000000, write)
		return
	elseif byte == 1 and not signed then
		writeu8(storage, address - 0x80000000, write)
		return
	end
	if not validreadsize[byte] then
		error("Unaccepted write size")
	end
	--debugprint("write to memory", addresstranslation(address))
	--debugprint("RAM WRITE:", string.format("0x%08X", address), string.format("0x%08X", write))
	signedwriteorno[signed][byte * 8](storage, addresstranslation(address), write)
end
local RAM_BASE = 0x80000000
local RAM_SIZE = buffer.len(storage)

function memory.copyToBuffer(destination: buffer, sourceAddress: number, bytecount: number, destOffset: number?)
	local offset = sourceAddress - RAM_BASE

	if offset < 0 or offset + bytecount > RAM_SIZE then
		error("Image source is outside RAM")
	end

	if buffer.len(destination) + (destOffset or 0) < bytecount then
		error("Destination buffer is too small")
	end
	buffer.copy(destination, destOffset or 0, storage, offset, bytecount)
end
function memory.OnLoad()
	--test
end
memory.name = "Main Memory"
return memory
