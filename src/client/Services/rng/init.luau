local random = Random.new()
local rng = {}

function rng.read(address: number, bytecount: number, signed: boolean)
	if bytecount == 1 then
		return random:NextInteger(0, 255)
	elseif bytecount == 2 then
		return random:NextInteger(0, 65535)
	elseif bytecount == 4 then
		local low = random:NextInteger(0, 65535)
		local high = random:NextInteger(0, 65535)

		return bit32.bor(low, bit32.lshift(high, 16))
	end

	return 0
end

function rng.write(address: number, bytecount: number, signed: boolean) end

return rng
