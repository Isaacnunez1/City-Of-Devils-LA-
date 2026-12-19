--[[
	Hotbar: six slots at the bottom, and your pockets at the end. You decide what goes where (owner,
	Dec 19): drag something from your pockets onto a slot, or one slot onto another. A slot holds
	  "Fists" (Client.Fists, not an item), "Keys" (your car's), "Gun:<id>" or "Good:<kind>".
	Anything can come off the bar, the fists too: drag it into your pockets, or use the button there.
	New things find a free slot by themselves: weapons in 2 to 4, things you use in 5 and 6.
	Saved by Server.Preferences. Press the number to take it out, put it away, or use it.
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
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local useItem = Remotes:WaitForChild("UseItem")
local SLOTS, SIZE, BIG = 6, 72, 82
local HOME = { Fists = { 1 }, Gun = { 2, 3, 4, 6, 5 }, Good = { 5, 6 }, Keys = { 4, 6, 5 } } -- where a new thing looks for room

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
local layout = {} -- [slot] = what's in it (a key, see above)
local have = {} -- [key] = { sort, tool or entry }: everything on you that could be in a slot
local off = {} -- [key] = true: you took it off the bar yourself
local slots = {}
local started = os.clock()
local Hotbar = {}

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
local function usable(index)
	local thing = have[layout[index]]
	if not thing or not player:GetAttribute("InCar") then
		return true
	elseif thing.sort == "Gun" then
		return Weapons.inCar(thing.tool:GetAttribute("Kind") or "", driving())
	end
	return thing.sort ~= "Fists"
end

local function use(index)
	local body, thing = humanoid(), have[layout[index]]
	if not body or not thing or not usable(index) then
		return
	end
	if thing.sort == "Fists" then
		Fists.toggle()
	elseif thing.sort == "Keys" then
		Remotes.Keys:FireServer()
	elseif thing.sort == "Good" then
		if Items[thing.entry.K].Kind == "Machine" then
			require(script.Parent.Placement).start(thing.entry.K)
		else
			useItem:FireServer(thing.entry.K)
		end
	elseif thing.tool.Parent == player.Character then
		body:UnequipTools()
	else
		body:EquipTool(thing.tool)
	end
end

local function save()
	local list = {}
	for i = 1, SLOTS do
		list[i] = layout[i] or ""
	end
	for key in off do -- after the slots: what you took off yourself, so it stays off next time
		if have[key] and #list < SLOTS + 12 then
			table.insert(list, key)
		end
	end
	Remotes.Bar:FireServer(table.concat(list, "|"))
end
Remotes:WaitForChild("Bar").OnClientEvent:Connect(function(text)
	for i, key in text:split("|") do
		if i <= SLOTS then
			layout[i] = key ~= "" and key or nil
		else
			off[key] = true
		end
	end
end)

local function find(key)
	for i = 1, SLOTS do
		if layout[i] == key then
			return i
		end
	end
	return nil
end

-- Somewhere for a new thing: a slot that's free, or one kept for something you don't have anymore.
local function settle(key, sort, taken) -- taken = a slot that was just filled
	for pass = 1, 2 do
		for _, i in HOME[sort] do
			if i ~= taken and (not layout[i] or pass == 2 and not have[layout[i]] and os.clock() - started > 12) then -- (your saved things are still arriving)
				layout[i] = key
				return
			end
		end
	end
end

-- The slot under the pointer, or nil (Client.Pockets asks too).
function Hotbar.slotAt(at)
	for i, slot in slots do
		local p, s = slot.button.AbsolutePosition, slot.button.AbsoluteSize
		if bar.Visible and at.X >= p.X and at.X <= p.X + s.X and at.Y >= p.Y and at.Y <= p.Y + s.Y then
			return i
		end
	end
	return nil
end

-- What something in your pockets is called on the bar, or nil if it can't go there.
function Hotbar.keyOf(info)
	local def = Items[info.kind]
	if info.what == "gun" or info.what == "keys" or info.what == "fists" then
		return info.key
	elseif info.what == "goods" and def and (def.Use or def.Kind == "Machine") then
		return "Good:" .. info.kind
	end
	return nil
end

-- Puts it in that slot. What was there goes where it came from, or finds another place.
function Hotbar.put(key, index)
	local from, was = find(key), layout[index]
	if from == index then
		return
	end
	off[key] = nil
	layout[index] = key
	if from then
		layout[from] = was
	elseif was and have[was] then
		settle(was, have[was].sort, index)
		off[was] = find(was) == nil or nil
	end
	save()
end

function Hotbar.has(key)
	return find(key) ~= nil
end

-- Off the bar, back to your pockets: its number is free for something else.
function Hotbar.takeOff(key)
	local index = find(key)
	if not index then
		return
	end
	if key == "Fists" and Fists.up() then
		Fists.toggle()
	end
	layout[index] = nil
	off[key] = true
	save()
end

-- On the bar, in the first free slot. False if they're all taken.
function Hotbar.add(key)
	local sort = key:match("^%a+")
	for _, list in { HOME[sort] or {}, { 1, 2, 3, 4, 5, 6 } } do
		for _, i in list do
			if not layout[i] or not have[layout[i]] then
				Hotbar.put(key, i)
				return true
			end
		end
	end
	return false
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
	local held
	for i = 1, SLOTS do
		local thing = have[layout[i]]
		if thing and thing.sort == "Gun" then
			if thing.tool.Parent == player.Character then
				held = i
			elseif held then
				use(i)
				return
			end
		end
	end
	for i = 1, SLOTS do
		local thing = have[layout[i]]
		if thing and thing.sort == "Gun" then
			use(held or i)
			return
		end
	end
end)

-- dragging a slot: onto another one to swap them, into your open pockets to take it off the bar
task.defer(function()
	local Pockets = require(script.Parent.Pockets)
	for index, slot in slots do
		local info = { kind = nil }
		Pockets.kit.drag(slot.button, info, function(at)
			local key, to = info.held, Hotbar.slotAt(at)
			if to and key then
				Hotbar.put(key, to)
			elseif key and Pockets.over(at) then
				Hotbar.takeOff(key)
				Pockets.draw()
			end
		end, function(at)
			return Hotbar.slotAt(at) and "Put it here" or Pockets.over(at) and "Off the bar" or ""
		end, function() -- when you press it: what's in it now
			info.held = have[layout[index]] and layout[index]
			info.kind = slot.kind
			return info.held ~= nil
		end)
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
	if not script.Parent then return end -- the player left: PlayerScripts are gone
	table.clear(have)
	local new = {} -- in order, so the first gun you got takes the first slot
	local function add(key, sort, what)
		if not have[key] then
			have[key] = { sort = sort, tool = sort == "Gun" and what or nil, entry = sort == "Good" and what or nil }
			if not off[key] and not find(key) then
				table.insert(new, key)
			end
		end
	end
	add("Fists", "Fists")
	for _, container in { player:FindFirstChildOfClass("Backpack"), player.Character } do
		for _, item in container:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("WeaponId") then
				add("Gun:" .. item:GetAttribute("WeaponId"), "Gun", item)
			end
		end
	end
	if player:GetAttribute("CarKeys") then
		add("Keys", "Keys")
	end
	for _, entry in require(script.Parent.Pockets).goods do
		local def = Items[entry.K]
		local key = "Good:" .. entry.K
		if def and (def.Use and not def.Use.Pockets or find(key)) then
			add(key, "Good", entry)
		end
	end
	for _, key in new do
		settle(key, have[key].sort)
	end

	local inHand, mag, total = Guns.current()
	local holding
	for index, slot in slots do
		local thing = have[layout[index]]
		local tool = thing and thing.tool
		local held = tool ~= nil and tool.Parent == player.Character or thing ~= nil and thing.sort == "Fists" and Fists.up()
		show(slot, thing and (tool and tool:GetAttribute("Kind") or thing.entry and thing.entry.K or thing.sort))
		slot.button.Size = held and UDim2.fromOffset(BIG, BIG) or UDim2.fromOffset(SIZE, SIZE)
		slot.edge.Color, slot.edge.Thickness, slot.edge.Transparency = held and UIKit.HOT or UIKit.LINE, held and 2 or 1, held and 0 or 0.3
		slot.number.TextColor3 = held and UIKit.HOT or UIKit.WHITE
		slot.count.Text = thing and thing.entry and thing.entry.N > 1 and "x" .. thing.entry.N or ""
		slot.count.TextColor3 = UIKit.WHITE
		slot.dim.Visible = not usable(index) -- greyed out: can't use it from this seat
		if held then
			holding = tool or "Fists"
			if tool and tool:GetAttribute("IsGun") then
				local now = tool == inHand and mag or tool:GetAttribute("Mag") or 0
				local spare = math.max((tool == inHand and total or tool:GetAttribute("Ammo") or 0) - now, 0)
				slot.count.Text = ("Ammo: %d / %d"):format(now, spare)
				slot.count.TextColor3 = now == 0 and UIKit.HOT or UIKit.WHITE
			end
		end
	end
	if holding ~= lastHeld then
		lastHeld, shownAt = holding, os.clock()
		if holding then
			name.Text = holding == "Fists" and "Fists" or holding.Name
		end
	end
	local gone = holding and math.clamp((os.clock() - shownAt - 1.6) / 0.5, 0, 1) or 1
	name.TextTransparency, nameEdge.Transparency = gone, 0.5 + gone / 2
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

return Hotbar
