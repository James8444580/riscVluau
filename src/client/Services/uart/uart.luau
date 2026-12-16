local uart = {}

uart.BASE = 0x10010000
uart.buffer = ""

-- Receive FIFO
uart.rxbuffer = {}
uart.rxhead = 1
uart.rxtail = 0

-- Register offsets
local TXDATA = 0x00
local RXDATA = 0x04
local STATUS = 0x08

-- Called by Roblox when text is submitted
function uart.receive(text)
	for i = 1, #text do
		uart.rxtail += 1
		uart.rxbuffer[uart.rxtail] = string.byte(text, i)
	end
end

function uart.fetch()
	return uart.buffer
end

function uart.read(address, bytecount, signed)
	local offset = address - uart.BASE

	if offset == RXDATA then
		if uart.rxhead > uart.rxtail then
			return 0
		end

		local value = uart.rxbuffer[uart.rxhead]
		uart.rxbuffer[uart.rxhead] = nil
		uart.rxhead += 1

		-- Reset indices when FIFO becomes empty
		if uart.rxhead > uart.rxtail then
			uart.rxhead = 1
			uart.rxtail = 0
		end

		return value
	elseif offset == STATUS then
		local status = 2 -- TX ready

		if uart.rxhead <= uart.rxtail then
			status = bit32.bor(status, 1)
		end

		return status
	end

	return 0
end

function uart.write(address, bytecount, value, signed)
	local offset = address - uart.BASE

	if offset == TXDATA then
		local character = string.char(bit32.band(value, 0xFF))
		uart.buffer = uart.buffer .. character

		if character == "\n" then
			print(uart.buffer)
			uart.buffer = ""
		end
	end
end

return uart
