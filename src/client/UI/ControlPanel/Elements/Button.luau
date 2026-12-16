local ReplicatedStorage = game:GetService("ReplicatedStorage")
local React = require(ReplicatedStorage.Packages.React)
local e = React.createElement

export type Props = {
	Text: string,
	Id: number,
	OnActivated: (() -> ())?,
	Location: number,
}

local function Button(Props: Props)
	return e("TextButton", {
		Text = Props.Text,
		[React.Event.Activated] = Props.OnActivated,
		Position = UDim2.fromScale(0.2 * (Props.Location - 1), 0),
		Size = UDim2.fromScale(1, 0.2),
		TextScaled = true,
		RichText = true,
	})
end

return Button
