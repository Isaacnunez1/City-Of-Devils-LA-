--[[
	Hotbar: six slots at the bottom, and your pockets at the end. 1 is your fists, always
	(Client.Fists: not an item). 2 to 4 are weapons (that's all you can carry), 5 and 6 the
	things you can eat, drink or use. Press the number to take something out, put it away,
	or use it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")

local Items = require(ReplicatedStorage:WaitForChild("Shared").Items)
local Weapons = require(ReplicatedStorage.Shared.Weapons)
local Guns = require(script.Parent.Guns)
local Fists = require(script.Parent.Fists)
local Icons = require(script.Parent.Icons)
local UIKit = require(script.Parent.UIKit)

local player = Players.LocalPlayer
local make = UIKit.make
local useItem = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("UseItem")
local WEAPONS, SLOTS, SIZE, BIG = 3, 6, 72, 82
local FIRST = 2 -- the first weapon slot: 1 is your fists

task.spawn(function()
	for _ = 1, 20 do
		if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
			return
		end
		task.wait(0.5)
	end
end)

local bar = make("Frame", {
	Name = "Hotbar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(580, BIG), BackgroundTransparency = 1,
}, UIKit.stage)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
}, bar)

-- On a phone the bar moves over and gets a little smaller, between the stick and the phone.
local barSize = make("UIScale", {}, bar)
local function fit()
	local room = UIKit.gui.AbsoluteSize
	local phone = UIKit.touch() and room.Y < 430 and UIKit.gui:FindFirstChild("Phone")
	local from, to = 116, phone and phone.AbsolutePosition.X - 8 or 0
	local wide = 480 * UIKit.scale -- what the seven slots take up
	if phone and to > from + 120 then
		barSize.Scale = math.min((to - from) / wide, 1)
		bar.Position = UDim2.new(0, (from + to) / 2 / UIKit.scale, 1, -14)
	else
		barSize.Scale = 1
		bar.Position = UDim2.new(0.5, 0, 1, -14)
	end
end
UIKit.onInput(function()
	task.defer(fit)
end)
UIKit.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	task.delay(0.2, fit)
end)
task.delay(2, fit) -- (the phone is made after this)

-- the name of what you just took out
local name = UIKit.label("", UIKit.stage, {
	Name = "Holding", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -102), Size = UDim2.fromOffset(300, 22),
	TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 18, TextTransparency = 1,
})
local nameEdge = make("UIStroke", { Color = Color3.new(), Transparency = 1 }, name)

local context = make("InputContext", { Name = "Hotbar", Enabled = true }, ReplicatedStorage)
local order = {} -- the tools, in the order you got them
local handy = {} -- the two things you can use
local slots = {}

local function humanoid()
	local character = player.Character
	local found = character and character:FindFirstChildOfClass("Humanoid")
	return found and found.Health > 0 and found or nil
end

-- In a car: are you the one driving? (Server.Cars puts your UserId on the car)
local function driving()
	local body = humanoid()
	local model = body and player:GetAttribute("InCar") and body.SeatPart
	local holder = workspace:FindFirstChild("Cars")
	while model and model.Parent ~= holder do
		model = model.Parent
	end
	return model ~= nil and model:GetAttribute("Driver") == player.UserId
end

-- Can this slot be used where you are? In a car: no fists, and only the guns that fit your seat.
local function usable(index, tool)
	if not player:GetAttribute("InCar") then
		return true
	elseif index == 1 then
		return false
	elseif index < FIRST + WEAPONS then
		return tool ~= nil and Weapons.inCar(tool:GetAttribute("Kind") or "", driving())
	end
	return true
end

local function use(index)
	local body = humanoid()
	if not body or not usable(index, order[index - FIRST + 1]) then
		return
	end
	if index == 1 then
		Fists.toggle()
		return
	end
	if index >= FIRST + WEAPONS then
		local entry = handy[index - FIRST - WEAPONS + 1]
		if entry then
			useItem:FireServer(entry.K)
		end
		return
	end
	local tool = order[index - FIRST + 1]
	if tool and tool.Parent == player.Character then
		body:UnequipTools()
	elseif tool then
		body:EquipTool(tool)
	end
end

local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four, Enum.KeyCode.Five, Enum.KeyCode.Six }
for index = 1, SLOTS do
	local button = UIKit.round(make("TextButton", {
		Name = "Slot" .. index, Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(SIZE, SIZE), LayoutOrder = index, BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.2,
	}, bar), 7)
	local edge = make("UIStroke", { Color = UIKit.LINE, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	local picture = make("Frame", { Name = "Picture", BackgroundTransparency = 1, Size = UDim2.new(1, -14, 1, -26), Position = UDim2.fromOffset(7, 11) }, button)
	local dim = make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.45, Visible = false, ZIndex = 4 }, button)
	UIKit.round(dim, 7)
	local number = UIKit.label(tostring(index), button, { Size = UDim2.fromOffset(14, 18), Position = UDim2.fromOffset(6, 2), TextSize = 17, FontFace = UIKit.BOLD, ZIndex = 3 })
	local count = UIKit.label("", button, {
		Size = UDim2.new(1, -4, 0, 16), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 2, 1, -2), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 14, FontFace = UIKit.MEDIUM, TextWrapped = false, ZIndex = 3,
	})
	button.Activated:Connect(function()
		use(index)
	end)
	local action = make("InputAction", { Name = "Slot" .. index, Type = Enum.InputActionType.Bool }, context)
	make("InputBinding", { KeyCode = KEYS[index] }, action)
	action.Pressed:Connect(function()
		use(index)
	end)
	slots[index] = { button = button, picture = picture, number = number, count = count, edge = edge, dim = dim }
end

-- the last one opens your pockets
local more = UIKit.round(make("TextButton", { Name = "Pockets", Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(40, SIZE), LayoutOrder = SLOTS + 1, BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.2 }, bar), 7)
make("UIStroke", { Color = UIKit.LINE, Transparency = 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, more)
UIKit.icon("pockets", more, { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.6) })
UIKit.label("G", more, { Size = UDim2.fromOffset(14, 18), Position = UDim2.fromOffset(6, 2), TextSize = 17, FontFace = UIKit.BOLD })
more.Activated:Connect(function()
	require(script.Parent.Pockets).toggle()
end)

-- R1 goes to the next weapon, then back to empty hands.
local cycle = make("InputAction", { Name = "Next", Type = Enum.InputActionType.Bool }, context)
make("InputBinding", { KeyCode = Enum.KeyCode.ButtonR1 }, cycle)
cycle.Pressed:Connect(function()
	local held = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local at = held and table.find(order, held) or 0
	if order[at + 1] then
		use(at + FIRST)
	elseif at > 0 then
		use(at + FIRST - 1)
	end
end)

local function show(slot, kind)
	if slot.kind == kind then
		return
	end
	slot.kind = kind
	slot.picture:ClearAllChildren()
	if kind then
		Icons.show(kind, slot.picture)
	end
end

local lastHeld, shownAt = nil, 0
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
	local holding
	do -- your fists
		local slot, up = slots[1], Fists.up()
		show(slot, "Fists")
		slot.button.Size = up and UDim2.fromOffset(BIG, BIG) or UDim2.fromOffset(SIZE, SIZE)
		slot.edge.Color, slot.edge.Thickness, slot.edge.Transparency = up and UIKit.HOT or UIKit.LINE, up and 2 or 1, up and 0 or 0.3
		slot.number.TextColor3 = up and UIKit.HOT or UIKit.WHITE
		slot.count.Text = ""
		if up then
			holding = "Fists"
		end
	end
	for index = FIRST, FIRST + WEAPONS - 1 do
		local slot, tool = slots[index], order[index - FIRST + 1]
		local held = tool ~= nil and tool.Parent == player.Character
		show(slot, tool and tool:GetAttribute("Kind"))
		slot.button.Size = held and UDim2.fromOffset(BIG, BIG) or UDim2.fromOffset(SIZE, SIZE)
		slot.edge.Color, slot.edge.Thickness, slot.edge.Transparency = held and UIKit.HOT or UIKit.LINE, held and 2 or 1, held and 0 or 0.3
		slot.number.TextColor3 = held and UIKit.HOT or UIKit.WHITE
		slot.count.Text = ""
		if held then
			holding = tool
			if tool:GetAttribute("IsGun") then
				local now = tool == inHand and mag or tool:GetAttribute("Mag") or 0
				local spare = math.max((tool == inHand and total or tool:GetAttribute("Ammo") or 0) - now, 0)
				slot.count.Text = ("Ammo: %d / %d"):format(now, spare)
				slot.count.TextColor3 = now == 0 and UIKit.HOT or UIKit.WHITE
			end
		end
	end
	for index, slot in slots do -- greyed out: can't use it from this seat
		slot.dim.Visible = not usable(index, order[index - FIRST + 1])
	end
	if holding ~= lastHeld then
		lastHeld, shownAt = holding, os.clock()
		if holding then
			name.Text = holding == "Fists" and "Fists" or holding.Name
		end
	end
	local gone = holding and math.clamp((os.clock() - shownAt - 1.6) / 0.5, 0, 1) or 1
	name.TextTransparency, nameEdge.Transparency = gone, 0.5 + gone / 2

	if not script.Parent then return end -- the player left: PlayerScripts are gone
	table.clear(handy)
	for _, entry in require(script.Parent.Pockets).goods do
		local def = Items[entry.K]
		if def and def.Use and not def.Use.Pockets and #handy < SLOTS - WEAPONS - 1 then
			table.insert(handy, entry)
		end
	end
	for i = 1, SLOTS - WEAPONS - 1 do
		local slot, entry = slots[FIRST + WEAPONS - 1 + i], handy[i]
		show(slot, entry and entry.K)
		slot.count.Text = entry and entry.N > 1 and "x" .. entry.N or ""
	end
end

local since = 0
RunService.Heartbeat:Connect(function(dt)
	since += dt
	if since > 0.1 then
		since = 0
		bar.Visible = not player:GetAttribute("Talking")
		bar.Position = UDim2.new(bar.Position.X, UDim.new(1, player:GetAttribute("InCar") and -4 or -14)) -- (across: fit)
		refresh()
	end
end)

return {}
