--[[
	Hotbar: what's on you, small and dark at the bottom. Press the number to take
	it out or put it away. The rounds only show while the gun is in your hand.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Guns = require(script.Parent.Guns)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local make = UIKit.make
local SLOTS = 3

task.spawn(function()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			return
		end
		task.wait(0.5)
	end
end)

local bar = make("Frame", {
	Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16),
	Size = UDim2.fromOffset(400, 46), BackgroundTransparency = 1,
}, UIKit.gui)
-- On a narrow screen the buttons in the corner need that space.
local function settle()
	bar.Position = UDim2.new(0.5, 0, 1, UIKit.gui.AbsoluteSize.X < 1250 and -56 or -16)
end
settle()
UIKit.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(settle)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)

local context = make("InputContext", { Name = "Hotbar", Enabled = true }, ReplicatedStorage)
local order = {} -- the tools, in the order you got them
local slots = {}

local function humanoid()
	local character = player.Character
	local found = character and character:FindFirstChildOfClass("Humanoid")
	return found and found.Health > 0 and found or nil
end

local function use(index)
	local tool, body = order[index], humanoid()
	if not body then
		return
	end
	if tool and tool.Parent == player.Character then
		body:UnequipTools()
	elseif tool then
		body:EquipTool(tool)
	end
end

local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
for index = 1, SLOTS do
	local button = UIKit.button("", UIKit.DARK, bar, {
		Size = UDim2.fromOffset(124, 40), LayoutOrder = index, BackgroundTransparency = 0.45, Visible = false, AutoButtonColor = false,
	})
	UIKit.edge(button)
	UIKit.label(tostring(index), button, { Size = UDim2.fromOffset(12, 14), Position = UDim2.fromOffset(6, 3), TextSize = 12, TextColor3 = UIKit.GREY })
	local name = UIKit.label("", button, {
		Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 5), TextXAlignment = Enum.TextXAlignment.Center, Font = Enum.Font.BuilderSansMedium,
	})
	local rounds = UIKit.label("", button, {
		Size = UDim2.new(1, -8, 0, 14), Position = UDim2.fromOffset(4, 22), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 12, TextColor3 = UIKit.GREY,
	})
	button.Activated:Connect(function()
		use(index)
	end)
	local action = make("InputAction", { Name = "Slot" .. index, Type = Enum.InputActionType.Bool }, context)
	make("InputBinding", { KeyCode = KEYS[index] }, action)
	action.Pressed:Connect(function()
		use(index)
	end)
	slots[index] = { button = button, name = name, rounds = rounds }
end

-- R1 goes to the next thing, then back to empty hands.
local cycle = make("InputAction", { Name = "Next", Type = Enum.InputActionType.Bool }, context)
make("InputBinding", { KeyCode = Enum.KeyCode.ButtonR1 }, cycle)
cycle.Pressed:Connect(function()
	local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local at = held and table.find(order, held) or 0
	if order[at + 1] then
		use(at + 1)
	elseif at > 0 then
		use(at)
	end
end)

local function refresh()
	local found = {}
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, item in container:GetChildren() do
			if item:IsA("Tool") then
				found[item] = true
				if not table.find(order, item) then
					table.insert(order, item)
				end
			end
		end
	end
	for i = #order, 1, -1 do
		if not found[order[i]] then
			table.remove(order, i)
		end
	end
	local inHand, mag, total = Guns.current()
	for index, slot in slots do
		local tool = order[index]
		slot.button.Visible = tool ~= nil
		if tool then
			local held = tool.Parent == player.Character
			slot.name.Text = tool.Name
			slot.name.TextColor3 = held and UIKit.WHITE or UIKit.GREY
			slot.button.BackgroundTransparency = held and 0.2 or 0.55
			local now = tool == inHand and mag or tool:GetAttribute("Mag") or 0
			slot.rounds.Text = tool:GetAttribute("IsGun") and ("%d | %d"):format(now, math.max((tool == inHand and total or tool:GetAttribute("Ammo") or 0) - now, 0)) or ""
			slot.rounds.Visible = held
		end
	end
end

local since = 0
RunService.Heartbeat:Connect(function(dt)
	since += dt
	if since > 0.1 then
		since = 0
		bar.Visible = not player:GetAttribute("InCar") -- no guns from behind the wheel
		refresh()
	end
end)

return {}
