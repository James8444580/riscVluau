local Module = {}
local Players = game:GetService("Players")

local runservice = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
function Module.LoadAll()
	local rs = game:GetService("ReplicatedStorage")
	local serverscripts = nil
	if runservice:IsServer() then
		serverscripts = game:GetService("ServerScriptService")
	end
	local PlayerAddedTableRs = {}
	local PlayerRemovingTableRs = {}
	for i, v in pairs(rs:GetDescendants()) do
		if v:IsDescendantOf(rs.Packages) then
			continue
		end
		if v:IsA("ModuleScript") then
			if type(require(v)) == "table" then --//Cycle through all the items in the table
				local Modules = require(v)
				--sprint(Modules)
				if rawget(Modules, "OnGlobalLoad") then
					task.spawn(Modules.OnGlobalLoad)
				end
				if rawget(Modules, "OnClientLoad") and not runservice:IsServer() then
					task.spawn(Modules.OnClientLoad)
				end
				if rawget(Modules, "OnServerLoad") and runservice:IsServer() then
					task.spawn(Modules.OnServerLoad)
				end
				if runservice:IsServer() then
					if rawget(Modules, "OnPlayerAdded") then
						table.insert(PlayerAddedTableRs, Modules.OnPlayerAdded) --//Add the function to the table
						--	print("OnPlayerAdded function detected")
					end
					if rawget(Modules, "OnPlayerRemoved") then
						table.insert(PlayerRemovingTableRs, Modules.OnPlayerRemoved)
					end
				end
			end
		end
	end
	if serverscripts then
		for i, v in pairs(serverscripts:GetDescendants()) do
			if v:IsDescendantOf(ServerScriptService.Packages) then
				continue
			end
			--[[
			local iserror = pcall(function()
				require(v)
			end)
			if iserror then
				error(v)
			end]]
			if v:IsA("ModuleScript") then
				if type(require(v)) == "table" then
					local module = require(v)
					--print(module, v)
					if rawget(module, "OnLoad") then
						task.spawn(module.OnLoad)
					end
					if rawget(module, "OnPlayerAdded") then
						table.insert(PlayerAddedTableRs, module.OnPlayerAdded)
					end
					if rawget(module, "OnPlayerRemoved") then
						table.insert(PlayerRemovingTableRs, module.OnPlayerRemoved)
					end
				end
			end
		end
	else
		for i, v in pairs(Players.LocalPlayer.PlayerScripts:GetDescendants()) do
			if v:IsA("ModuleScript") then
				--local playerModule = Players.LocalPlayer.PlayerScripts:WaitForChild("PlayerModule")
				if true then
					if type(require(v)) ~= "function" then
						local module = require(v)
						if module["OnLoad"] then
							task.spawn(module.OnLoad)
						end
					end
				end
			end
		end
		for i, v in pairs(Players.LocalPlayer.PlayerGui:GetDescendants()) do
			if v:IsA("ModuleScript") then
				--local playerModule = Players.LocalPlayer.PlayerScripts:WaitForChild("PlayerModule")
				if true then
					if type(require(v)) ~= "function" then
						local module = require(v)
						if module["OnLoad"] then
							task.spawn(module.OnLoad)
						end
					end
				end
			end
		end
	end
	if runservice:IsServer() then --//Runs the Player Added functions to the functions ran
		Players.PlayerAdded:Connect(function(player: Player)
			for _, v: (Player) -> () in ipairs(PlayerAddedTableRs) do
				v(player)
			end
		end)
		Players.PlayerRemoving:Connect(function(player, reason)
			for _, v: (Player, string) -> () in ipairs(PlayerRemovingTableRs) do
				v(player, reason)
			end
		end)
	end
end

return Module
