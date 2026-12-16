local clock = {}
local start = time()
function clock.read(address, bytecount, signed)
	return math.floor((time() - start) * 1000000)
end

function clock.write(address, bytecount, signed) end

return clock
