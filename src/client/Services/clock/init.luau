local clock = {}
local start = DateTime.now().UnixTimestampMillis

function clock.read(address, bytecount, signed)
	local ms = DateTime.now().UnixTimestampMillis - start
	return (ms * 1000) % 4294967296 -- microseconds, kept inside 32 bits
end

function clock.write(address, bytecount, signed) end

return clock
