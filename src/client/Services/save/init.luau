--!native
--!optimize 2
--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local memory = require(script.Parent.memory.memory)
local save = {}
local BASE: number = 0x100D0000
local slot_number = 0
local readu32 = buffer.readu32
local EncodingService = game:GetService("EncodingService")
local remote = ReplicatedStorage.RemoteEvents.diskreadwrite
local remotefucntion = ReplicatedStorage.RemoteEvents.diskremotefunction
local function commit(slot: number)
	if slot >= 8 then
		return
	end
	local entry = (0x80600000 - memory.BASE) + slot * 40
	local data = (0x80600000 - memory.BASE) + 0x1000 + slot * 0x30000
	local length = readu32(memory.storage, entry + 32)
	local used = readu32(memory.storage, entry + 36)
	print("commit?", slot, length, used)
	if used ~= 1 or length == 0 or length > 0x30000 then
		return
	end
	local raw = buffer.readstring(memory.storage, entry, 32)
	local nul = string.find(raw, "\0", 1, true)
	local name = if nul then string.sub(raw, 1, nul - 1) else raw
	print("commit", slot, length, used)
	local raw_file = buffer.create(length)
	buffer.copy(raw_file, 0, memory.storage, data, length)

	local text = buffer.tostring(EncodingService:Base64Encode(raw_file))
	print(name, #text)
	remote:FireServer(name, text)
end
function save.read(address, bytecount, signed)
	return 0
end
function save.write(address: number, bytecount, value, signed)
	local offset = address - BASE
	print("save.write", string.format("%x", address), value)
	if offset == 0 then
		slot_number = value
	elseif offset == 4 and value == 1 then
		commit(slot_number)
	end
end
function save.LoadSave()
	local function install(slot: number, name, text)
		local raw = EncodingService:Base64Decode(buffer.fromstring(text))
		local length = buffer.len(raw)
		local entry = (0x80600000 - memory.BASE) + slot * 40
		local data = (0x80600000 - memory.BASE) + 0x1000 + slot * 0x30000

		buffer.copy(memory.storage, data, raw, 0, length) -- file bytes
		buffer.fill(memory.storage, entry, 0, 40) -- clear the entry
		buffer.writestring(memory.storage, entry, name) -- name, 32 bytes max
		buffer.writeu32(memory.storage, entry + 32, length)
		buffer.writeu32(memory.storage, entry + 36, 1) -- used
	end
	local slot = 0
	for i = 0, 5 do
		local name = `doomsav{i}.dsg`
		local text = remotefucntion:InvokeServer(name) -- string, or nil if never saved
		if text then
			install(slot, name, text)
			slot += 1
		end
	end
end
return save
