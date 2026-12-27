local random = Random.new()
local rng = {}
local NextInteger = random.NextInteger
function rng.read(address: number, bytecount: number, signed: boolean)
	if bytecount == 1 then
		return NextInteger(random, 0, 255)
	elseif bytecount == 2 then
		return NextInteger(random, 0, 65535)
	elseif bytecount == 4 then
		local low = NextInteger(random, 0, 65535)
		local high = NextInteger(random, 0, 65535)

		return bit32.bor(low, bit32.lshift(high, 16))
	end

	return 0
end

function rng.write(address: number, bytecount: number, signed: boolean) end

return rng
