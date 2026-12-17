--[[
	Loot: the window that opens when you search a body, go through somebody's
	pockets, or hand somebody something. The server says what's in it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIKit = require(script.Parent.UIKit)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local LootTake = Remotes:WaitForChild("LootTake")
local LootClose = Remotes:WaitForChild("LootClose")

local frame, body, closeButton, title = UIKit.window("Body", 340, 360)
local list = UIKit.list(body, { Size = UDim2.new(1, 0, 1, -50) })
local takeAll = UIKit.button("Take all", UIKit.GREEN, body, {
	Size = UDim2.new(1, 0, 0, 40),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
})

local openId = nil

local function close()
	if openId then
		LootClose:FireServer(openId)
	end
	openId = nil
	frame.Visible = false
end

closeButton.Activated:Connect(close)
frame:GetPropertyChangedSignal("Visible"):Connect(function()
	if not frame.Visible then
		close() -- another screen took its place
	end
end)
takeAll.Activated:Connect(function()
	if openId then
		LootTake:FireServer(openId, "all")
	end
end)

local function row(text, order, onTake, verb)
	local line = UIKit.round(UIKit.make("Frame", {
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = UIKit.PANEL,
		LayoutOrder = order,
	}, list))
	UIKit.label(text, line, {
		Size = UDim2.new(1, -90, 1, 0),
		Position = UDim2.fromOffset(10, 0),
	})
	if onTake then
		local take = UIKit.button(verb or "Take", UIKit.BLUE, line, {
			Size = UDim2.fromOffset(70, 30),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
		})
		take.Activated:Connect(onTake)
	end
end

Remotes:WaitForChild("LootOpen").OnClientEvent:Connect(function(id, contents)
	if type(contents) ~= "table" then
		return
	end
	openId = id
	frame.Visible = true
	title.Text = contents.Title or tostring(contents.Owner) .. "'s body"
	UIKit.clear(list)
	local order = 0
	for _, entry in contents.Rows or {} do -- { id, what it says, button }
		order += 1
		row(entry[2], order, function()
			LootTake:FireServer(id, entry[1])
		end, entry[3] or contents.Verb)
	end
	if contents.Note then
		row(contents.Note, 99)
	end
	if (contents.Cash or 0) > 0 then
		order += 1
		row("Cash: $" .. contents.Cash, order, function()
			LootTake:FireServer(id, "cash")
		end)
	end
	for _, weapon in contents.Weapons or {} do
		order += 1
		row(weapon.Name .. "  (" .. weapon.Ammo .. " rounds)", order, function()
			LootTake:FireServer(id, weapon.Id)
		end)
	end
	for _, good in contents.Goods or {} do
		order += 1
		row(good.Count .. "x  " .. good.Name, order, function()
			LootTake:FireServer(id, good.Id)
		end)
	end
	if order == 0 then
		row(contents.Empty or "Nothing left on them.", 1, nil)
	end
	takeAll.Visible = order > 0 and contents.All ~= false
end)

Remotes:WaitForChild("LootClose").OnClientEvent:Connect(function(id)
	if id == openId then
		openId = nil
		frame.Visible = false
	end
end)

-- walking away closes it
task.spawn(function()
	local player = game:GetService("Players").LocalPlayer
	while true do
		task.wait(0.5)
		if openId then
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not humanoid or humanoid.Health <= 0 then
				close()
			end
		end
	end
end)

return {}
