--!native
--!optimize 2
--!strict
local disk = {}
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local store = DataStoreService:GetDataStore("DoomSaves_v1")
local remote = ReplicatedStorage.RemoteEvents.diskreadwrite
local remotefunction = ReplicatedStorage.RemoteEvents.diskremotefunction
remote.OnServerEvent:Connect(function(player: Player, name, text)
	print("Saving From server")
	if type(name) ~= "string" or not string.match(name, "^doomsav[0-5]%.dsg$") then
		return
	end
	if type(text) ~= "string" or #text > 270000 then
		return
	end
	local ok, err = pcall(store.SetAsync, store, `u{player.UserId}_{name}`, text)
	print(ok and "saved" or "FAILED", name, err)
end)
function disk.OnLoad()
	remotefunction.OnServerInvoke = function(player: Player, name)
		if type(name) ~= "string" or not string.match(name, "^doomsav[0-5]%.dsg$") then
			return nil
		end
		local ok, data = pcall(store.GetAsync, store, `u{player.UserId}_{name}`)
		return ok and data or nil
	end
end
return disk
