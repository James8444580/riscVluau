local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage.Packages.React)
local ReactRoblox = require(ReplicatedStorage.Packages.ReactRoblox)
local RootUi = require(script.Parent.RootUI)
local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

return function()
	local Container = Instance.new("ScreenGui") --//Defines the ScreenGUI
	Container.Name = "React Test"
	Container.IgnoreGuiInset = true
	Container.ResetOnSpawn = false
	Container.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	Container.ClipToDeviceSafeArea = false
	Container.Parent = PlayerGui
	local root = ReactRoblox.createRoot(Container)
	local app = React.createElement(RootUi)
	root:render(app)
end
