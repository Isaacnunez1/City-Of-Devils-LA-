--[[
	Pockets: what you're carrying, cash included (G key), and the window
	for shelves, stashes and boxes. The server owns all of it; this only draws.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Items = require(Shared.Items)
local Goods = require(Shared.Goods)
local Threads = require(Shared.Threads)
local UIKit = require(script.Parent.UIKit)
local Stock = require(script.Parent.Stock)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local StoreMove = Remotes:WaitForChild("StoreMove")

local Pockets = { goods = {} }
local changed = Instance.new("BindableEvent")
Pockets.changed = changed.Event -- other modules listen for new contents



local function bar(parent)
	local back = UIKit.round(UIKit.make("Frame", {
		Size = UDim2.new(1, 0, 0, 5),
		Position = UDim2.fromOffset(0, 20),
		BackgroundColor3 = UIKit.PANEL,
	}, parent), 2)
	return UIKit.round(UIKit.make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = UIKit.GREY,
	}, back), 2)
end

local player = game:GetService("Players").LocalPlayer
function Pockets.load() -- everything on you: goods, guns and cash
	return player:GetAttribute("Load") or Goods.weight(Pockets.goods)
end

local function setWeight(label, fill, weight, limit)
	label.Text = ("%.0f of %d lb"):format(weight, limit)
	fill.Size = UDim2.fromScale(math.clamp(weight / limit, 0, 1), 1)
	fill.BackgroundColor3 = weight > limit * 0.85 and UIKit.RED or UIKit.GREY
end

-- One line: what it is, and what you can do with it.
local function row(list, order, text, actionText, color, action)
	local line = UIKit.round(UIKit.make("Frame", {
		Size = UDim2.new(1, -6, 0, 40),
		BackgroundColor3 = UIKit.PANEL,
		LayoutOrder = order,
	}, list))
	UIKit.label(text, line, {
		Size = UDim2.new(1, actionText and -92 or -16, 1, 0),
		Position = UDim2.fromOffset(10, 0),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if actionText then
		UIKit.button(actionText, color, line, {
			Size = UDim2.fromOffset(70, 28),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, 0),
		}).Activated:Connect(action)
	end
end

local function nothing(list, text)
	UIKit.label(text, list, { Size = UDim2.new(1, 0, 0, 30), TextColor3 = UIKit.GREY })
end

-- Pockets -----------------------------------------------------------------------
local frame, body = UIKit.window("Pockets", 330, 380)
local weightText = UIKit.label("", body, { TextColor3 = UIKit.GREY, TextSize = 13, Size = UDim2.new(1, 0, 0, 16) })
local weightFill = bar(body)
local list = UIKit.list(body, { Size = UDim2.new(1, 0, 1, -36), Position = UDim2.fromOffset(0, 36) })

function Pockets.draw()
	setWeight(weightText, weightFill, Pockets.load(), Config.CarryLimit)
	if Pockets.load() > Config.CarryLimit then
		weightText.Text ..= ", too heavy to run"
	end
	UIKit.clear(list)
	local stats = player:FindFirstChild("leaderstats")
	local money = UIKit.round(UIKit.make("Frame", { Name = "Cash", Size = UDim2.new(1, -6, 0, 46), BackgroundColor3 = UIKit.PANEL, LayoutOrder = 0 }, list))
	UIKit.make("ImageLabel", { BackgroundTransparency = 1, Image = UIKit.ART.Cash, ScaleType = Enum.ScaleType.Fit, Size = UDim2.fromOffset(44, 28), Position = UDim2.fromOffset(8, 9) }, money)
	UIKit.label(UIKit.money(stats and stats.Cash.Value or 0), money, { Size = UDim2.new(0.5, -40, 1, 0), Position = UDim2.fromOffset(62, 0), FontFace = UIKit.BOLD, TextSize = 20 })
	local dirty = math.min(player:GetAttribute("Dirty") or 0, stats and stats.Cash.Value or 0)
	UIKit.label(dirty > 0 and UIKit.money(dirty) .. " of it dirty" or "Gone if you die", money, { Size = UDim2.new(0.5, -10, 1, 0), Position = UDim2.fromScale(0.5, 0), TextSize = 13, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Right })
	for i, entry in Pockets.goods do
		local def = Items[entry.K]
		local machine = def and def.Kind == "Machine"
		local use = def and def.Use
		row(list, i, entry.N .. "x  " .. Goods.name(entry), machine and "Set up" or use and use.Verb or nil, machine and UIKit.GREEN or UIKit.BLUE, function()
			if use then
				Remotes.UseItem:FireServer(entry.K)
				return
			end
			frame.Visible = false
			require(script.Parent.Placement).start(entry.K)
		end)
	end
	if #Pockets.goods == 0 then
		nothing(list, "Nothing else on you.")
	end
	-- and what's in your closet
	row(list, 100, "How you look", "Change", UIKit.BLUE, function()
		require(script.Parent.Mirror).open()
	end)
	local order = 100
	for _, slot in Threads.Slots do
		for _, id in Threads.inSlot(slot) do
			if Stock.own[id] then
				order += 1
				local on = Stock.wear[slot] == id
				row(list, order, Threads.Items[id].Name, on and (slot == "Bottom" and "On" or "Take off") or "Wear", on and UIKit.PANEL or UIKit.GREEN, function()
					Remotes.ClosetWear:FireServer(id)
				end)
			end
		end
	end
end

-- Shelves, stashes and boxes -------------------------------------------------------
local storeFrame, storeBody, storeClose, storeTitle = UIKit.window("Shelf", 600, 400)
local function column(x, name)
	local side = UIKit.make("Frame", {
		Size = UDim2.new(0.5, -8, 1, 0),
		Position = UDim2.new(x, x > 0 and 8 or 0, 0, 0),
		BackgroundTransparency = 1,
	}, storeBody)
	local text = UIKit.label(name, side, { TextColor3 = UIKit.GREY, TextSize = 13, Size = UDim2.new(1, 0, 0, 16) })
	return text, bar(side), UIKit.list(side, { Size = UDim2.new(1, 0, 1, -36), Position = UDim2.fromOffset(0, 36) })
end
local mineText, mineFill, mineList = column(0, "On you")
local storeText, storeFill, storeList = column(0.5, "Inside")
local open = nil -- { id, items, limit, cash }

local function drawStore()
	if not open then
		return
	end
	setWeight(mineText, mineFill, Pockets.load(), Config.CarryLimit)
	mineText.Text = "On you: " .. mineText.Text
	UIKit.clear(mineList)
	UIKit.clear(storeList)
	local function send(direction, key)
		return function()
			if open then
				StoreMove:FireServer(open.id, direction, key)
			end
		end
	end
	if open.cash then
		row(mineList, 0, "Your cash", open.guns and "Put" or "Hide", UIKit.BLUE, send("put", "Cash"))
		row(storeList, 0, "Cash: " .. UIKit.money(open.cash), open.cash > 0 and "Take" or nil, UIKit.BLUE, send("take", "Cash"))
	end
	if open.guns then
		for _, where in { player:FindFirstChild("Backpack"), player.Character } do
			for _, tool in where:GetChildren() do
				local id = tool:IsA("Tool") and tool:GetAttribute("IsWeapon") and tool:GetAttribute("WeaponId")
				if id and not id:find("^duty%-") then
					row(mineList, 1, Goods.gun(tool:GetAttribute("Kind"), tool:GetAttribute("Ammo")), "Put", UIKit.BLUE, send("put", "Gun:" .. id))
				end
			end
		end
		for _, record in open.guns do
			row(storeList, 1, Goods.gun(record.Kind, record.Ammo), "Take", UIKit.BLUE, send("take", "Gun:" .. record.Id))
		end
	end
	for i, entry in Pockets.goods do
		row(mineList, i + 1, entry.N .. "x  " .. Goods.name(entry), open.limit > 0 and "Put" or nil, UIKit.BLUE, send("put", Goods.key(entry)))
	end
	if open.limit > 0 then
		setWeight(storeText, storeFill, Goods.weight(open.items) + (open.guns and Goods.extra(open.guns, open.cash) or 0), open.limit)
		storeText.Text = "Inside: " .. storeText.Text
	else
		storeText.Text, storeFill.Size = "Inside", UDim2.fromScale(0, 1)
	end
	for i, entry in open.items do
		row(storeList, i + 1, entry.N .. "x  " .. Goods.name(entry), "Take", UIKit.BLUE, send("take", Goods.key(entry)))
	end
	if #open.items == 0 and not open.cash then
		nothing(storeList, "Empty.")
	end
end

Remotes:WaitForChild("StoreOpen").OnClientEvent:Connect(function(id, name, items, limit, cash, guns)
	open = { id = id, items = items, limit = limit, cash = cash, guns = guns }
	storeTitle.Text = name
	storeFrame.Visible = true
	drawStore()
end)
Remotes:WaitForChild("StoreClose").OnClientEvent:Connect(function()
	open = nil
	storeFrame.Visible = false
end)
storeFrame:GetPropertyChangedSignal("Visible"):Connect(function()
	if not storeFrame.Visible and open then
		open = nil
		Remotes.StoreClose:FireServer()
	end
end)

player:GetAttributeChangedSignal("Load"):Connect(function()
	if frame.Visible then
		Pockets.draw()
	end
	drawStore()
end)

Remotes:WaitForChild("Goods").OnClientEvent:Connect(function(goods)
	Pockets.goods = goods
	if frame.Visible then
		Pockets.draw()
	end
	drawStore()
	changed:Fire()
end)

Stock.changed:Connect(function()
	if frame.Visible then
		Pockets.draw()
	end
end)

-- G, or the button, or D-pad up on a controller
local context = UIKit.make("InputContext", { Name = "PocketKeys" }, ReplicatedStorage)
local action = UIKit.make("InputAction", { Name = "Pockets" }, context)
for _, key in { Enum.KeyCode.G, Enum.KeyCode.DPadUp } do
	UIKit.make("InputBinding", { KeyCode = key }, action)
end
local function toggle()
	frame.Visible = not frame.Visible
	if frame.Visible then
		Pockets.draw()
	end
end
action.Pressed:Connect(toggle)
Pockets.toggle = toggle

-- walking away closes the shelf
task.spawn(function()
	local player = game:GetService("Players").LocalPlayer
	local from
	while true do
		task.wait(0.4)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if open and root then
			from = from or root.Position
			if (root.Position - from).Magnitude > 10 then
				storeFrame.Visible = false
			end
		else
			from = nil
		end
	end
end)

return Pockets
