local EncodingService = game:GetService("EncodingService")
local loadChunks = {}
local programchunks = script.Parent.Parent.Parent.Programs.doom.programchunks
function loadChunks.Load()
	local programs = programchunks:GetChildren()
	local chunks = {}
	local largestIndex = -1
	local totalSize = 0
	for _, file in programs do
		local index = tonumber(file.Name:match("^chunk(%d+)$"))

		if index then
			local encoded = require(file)
			local decoded = EncodingService:Base64Decode(buffer.fromstring(encoded))

			chunks[index] = decoded
			largestIndex = math.max(largestIndex, index)
			totalSize += buffer.len(decoded)
		end
	end
	local program = buffer.create(totalSize)
	local offset = 0

	for index = 0, largestIndex do
		local chunk = chunks[index]

		assert(chunk, "Missing program chunk: " .. index)

		local size = buffer.len(chunk)

		buffer.copy(program, offset, chunk, 0, size)
		offset += size
	end

	return program
end
return loadChunks
