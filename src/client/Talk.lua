--[[
	Talk: what people on the street say out loud, over their head for a moment.
	Only if you're close enough to hear it.
]]

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local UIKit = require(script.Parent.UIKit)

local current = {} -- [head] = what they're saying now

ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Say").OnClientEvent:Connect(function(model, text, reach)
	local head = model and (model:FindFirstChild("Head") or model:FindFirstChild("Eye")) -- or whoever's driving that car
	if not head then
		return
	end
	reach = reach or 42
	if (head.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > reach then
		return
	end
	if current[head] then
		current[head]:Destroy()
	end
	local gui = UIKit.make("BillboardGui", {
		Size = UDim2.fromOffset(240, 44), StudsOffset = Vector3.new(0, 1.9, 0), MaxDistance = reach,
		LightInfluence = 0, AlwaysOnTop = reach > 42, Adornee = head,
	}, head)
	current[head] = gui
	local line = UIKit.round(UIKit.label(text, gui, {
		Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.45, FontFace = UIKit.MEDIUM, TextSize = 15, TextWrapped = false,
	}), 3)
	UIKit.pad(line, 5)
	local seconds = 1.8 + #text * 0.05
	task.delay(seconds, function()
		TweenService:Create(line, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
	end)
	Debris:AddItem(gui, seconds + 0.5)
	gui.Destroying:Once(function()
		if current[head] == gui then
			current[head] = nil
		end
	end)
end)

return {}
