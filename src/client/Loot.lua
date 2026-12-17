--[[
	Loot: the window that opens when you search a body, go through somebody's
	pockets, or hand somebody something (docs/art/loot-window.png). The server says
	what's in it and how long the body will still be there.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Items = require(ReplicatedStorage.Shared.Items)
local Icons = require(script.Parent.Icons)
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local LootTake = Remotes:WaitForChild("LootTake")
local LootClose = Remotes:WaitForChild("LootClose")

local WIDE, TALL, HEAD = 480, 452, 84
local frame = UIKit.round(make("Frame", {
	Name = "Loot", Size = UDim2.fromOffset(WIDE, TALL), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
	BackgroundColor3 = Color3.fromRGB(18, 18, 20), BackgroundTransparency = 0.02, Visible = false,
}, UIKit.gui), 14)
make("UIStroke", { Color = Color3.fromRGB(58, 59, 62), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
UIKit.fitted(frame, WIDE, TALL)
UIKit.screen(frame)

-- the top: the city in red behind it
local city = UIKit.round(make("ImageLabel", {
	Size = UDim2.new(0, 250, 0, HEAD), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Image = UIKit.ART.City, ScaleType = Enum.ScaleType.Crop, BackgroundTransparency = 1,
}, frame), 14)
make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.45, 0.35), NumberSequenceKeypoint.new(1, 0.1) }) }, city)
make("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.fromOffset(0, HEAD), BackgroundColor3 = UIKit.LINE, BackgroundTransparency = 0.4, BorderSizePixel = 0 }, frame)
local badge = UIKit.icon("body", frame, { Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(20, 14), ImageColor3 = UIKit.HOT })
for x = 0, 1 do -- the corners of a viewfinder
	for y = 0, 1 do
		for _, size in { Vector2.new(12, 3), Vector2.new(3, 12) } do
			make("Frame", { Size = UDim2.fromOffset(size.X, size.Y), AnchorPoint = Vector2.new(x, y), Position = UDim2.fromOffset(16 + x * 62, 12 + y * 58), BackgroundColor3 = UIKit.HOT, BorderSizePixel = 0 }, frame)
		end
	end
end
make("Frame", { Size = UDim2.fromOffset(1, 56), Position = UDim2.fromOffset(92, 14), BackgroundColor3 = UIKit.LINE, BorderSizePixel = 0 }, frame)
local small = UIKit.label("SEARCH BODY", frame, { Size = UDim2.fromOffset(150, 20), Position = UDim2.fromOffset(106, 13), FontFace = UIKit.MEDIUM, TextSize = 16, TextColor3 = UIKit.GREY, TextWrapped = false })
local title = UIKit.label("", frame, { Size = UDim2.new(1, -170, 0, 34), Position = UDim2.fromOffset(106, 34), FontFace = UIKit.BOLD, TextSize = 29, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
make("UIStroke", { Color = Color3.fromRGB(18, 18, 20), Thickness = 1.5, Transparency = 0.4 }, title)
local timer = UIKit.card(frame, { Size = UDim2.fromOffset(104, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -62, 0, 13) })
UIKit.icon("stopwatch", timer, { Size = UDim2.fromOffset(17, 17), Position = UDim2.fromOffset(8, 4), ImageColor3 = UIKit.HOT })
local left = UIKit.label("", timer, { Size = UDim2.new(1, -32, 1, 0), Position = UDim2.fromOffset(30, 0), FontFace = UIKit.BOLD, TextSize = 16, TextColor3 = UIKit.HOT, TextWrapped = false })
local closeButton = UIKit.button("", UIKit.DARK, frame, { Size = UDim2.fromOffset(38, 38), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12) })
UIKit.edge(closeButton)
UIKit.icon("x", closeButton, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })

local list = UIKit.list(frame, { Size = UDim2.new(1, -32, 1, -HEAD - 112), Position = UDim2.fromOffset(16, HEAD + 10), ScrollBarThickness = 4 })
local takeAll = UIKit.button("TAKE ALL", UIKit.BLUE, frame, { Size = UDim2.new(1, -32, 0, 54), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -36), TextSize = 25 })
make("UIStroke", { Color = UIKit.HOT, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, takeAll)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 170, 170)) }, takeAll)
UIKit.icon("box", takeAll, { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0.5, -62, 0.5, 0) })
UIKit.label("Carry limit: " .. Config.MaxWeapons .. " weapons", frame, { Size = UDim2.new(1, 0, 0, 22), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -8), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 16, TextColor3 = UIKit.GREY })

local openId, gone = nil, nil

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

-- { kind = picture, name, note, hot = the part in orange }
local function row(info, order, onTake, verb)
	local line = UIKit.round(make("Frame", { Size = UDim2.new(1, -8, 0, 66), BackgroundColor3 = Color3.fromRGB(27, 28, 30), LayoutOrder = order }, list), 8)
	make("UIStroke", { Color = UIKit.LINE, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, line)
	local x = 16
	if info.kind then
		local box = UIKit.round(make("Frame", { Size = UDim2.fromOffset(92, 54), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(15, 15, 17) }, line), 6)
		Icons.show(info.kind, box, { Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 4) })
		make("Frame", { Size = UDim2.fromOffset(1, 46), Position = UDim2.fromOffset(108, 10), BackgroundColor3 = UIKit.LINE, BorderSizePixel = 0 }, line)
		x = 122
	end
	local words = UIKit.label(info.name, line, {
		Size = UDim2.new(1, -x - (onTake and 104 or 12), 0, info.note and 28 or 66), Position = UDim2.fromOffset(x, info.note and 8 or 0), FontFace = UIKit.BOLD, TextSize = info.kind and 21 or 17, RichText = info.hot ~= nil, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	if info.hot then
		words.Text = ('%s <font color="#FF4E30">%s</font>'):format(info.name, info.hot)
	end
	if info.note then
		UIKit.label(info.note, line, { Size = UDim2.new(1, -x - 104, 0, 20), Position = UDim2.fromOffset(x, 35), TextSize = 16, TextColor3 = UIKit.GREY, TextWrapped = false })
	end
	if onTake then
		local take = UIKit.button(verb or "Take", UIKit.BLUE, line, { Size = UDim2.fromOffset(86, 38), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), TextSize = 18 })
		make("UIStroke", { Color = UIKit.HOT, Transparency = 0.2, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, take)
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
	small.Text = contents.Title and "POCKETS" or "SEARCH BODY"
	UIKit.setIcon(badge, contents.Title and "hands" or "body")
	gone = contents.Seconds and os.clock() + contents.Seconds
	timer.Visible = gone ~= nil
	UIKit.clear(list)
	local order = 0
	local function add(info, what, verb)
		order += 1
		row(info, order, function()
			LootTake:FireServer(id, what)
		end, verb)
	end
	for _, entry in contents.Rows or {} do -- { id, what it says, button }
		add({ name = entry[2] }, entry[1], entry[3] or contents.Verb)
	end
	if contents.Note then
		row({ name = contents.Note }, 99)
	end
	if (contents.Cash or 0) > 0 then
		add({ kind = "Cash", name = "Cash:", hot = UIKit.money(contents.Cash) }, "cash")
	end
	for _, weapon in contents.Weapons or {} do
		local melee = weapon.Kind and Items[weapon.Kind] and Items[weapon.Kind].Melee
		add({ kind = weapon.Kind, name = weapon.Name, note = not melee and "(" .. weapon.Ammo .. (weapon.Ammo == 1 and " round)" or " rounds)") or nil }, weapon.Id)
	end
	for _, good in contents.Goods or {} do
		local name, octane = good.Name:match("^(.-),? ?%(?(%d+ octane)%)?$")
		add({ kind = good.Kind, name = (name or good.Name) .. (good.Count > 1 and "  x" .. good.Count or ""), note = octane and octane:gsub("(%d+) octane", "Octane %1") }, good.Id)
	end
	if order == 0 then
		row({ name = contents.Empty or "Nothing left on them." }, 1)
	end
	takeAll.Visible = order > 0 and contents.All ~= false
end)

Remotes:WaitForChild("LootClose").OnClientEvent:Connect(function(id)
	if id == openId then
		openId = nil
		frame.Visible = false
	end
end)

task.spawn(function()
	local player = Players.LocalPlayer
	while true do
		task.wait(0.25)
		if openId then
			if gone then
				local seconds = math.max(gone - os.clock(), 0)
				left.Text = ("%d:%02d left"):format(seconds // 60, seconds % 60)
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not humanoid or humanoid.Health <= 0 then
				close()
			end
		end
	end
end)

return {}
