local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RootUi = require(script.Parent.RootUI)
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local e = React.createElement
return function(parent: Instance)
	local root = ReactRoblox.createRoot(parent)
	local app = e(RootUi)
	root:render(app)

	return function()
		root:unmount()
	end
end
