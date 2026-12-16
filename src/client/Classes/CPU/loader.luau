local loader = {}
local memory = require(script.Parent.Parent.Parent.Services.memory.memory)

local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local lookup = table.create(256, 0)
for i = 1, 64 do
	lookup[string.byte(alphabet, i) + 1] = i - 1
end

function loader.loadChunks(folder, address)
	local offset = address - memory.BASE
	local chunks = folder:GetChildren()
	table.sort(chunks, function(a, b)
		return a.Name < b.Name
	end)
	for _, module in chunks do
		local text = require(module)
		for i = 1, #text, 4 do
			local a, b, c, d = string.byte(text, i, i + 3)
			local v = lookup[a + 1] * 262144 + lookup[b + 1] * 4096 + lookup[c + 1] * 64 + lookup[d + 1]
			buffer.writeu8(memory.storage, offset, v // 65536)
			buffer.writeu8(memory.storage, offset + 1, (v // 256) % 256)
			buffer.writeu8(memory.storage, offset + 2, v % 256)
			offset += 3
		end
	end
end

return loader
