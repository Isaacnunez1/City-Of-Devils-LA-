--[[
	Mirror: choosing what you look like. The camera turns around to face you and
	everything you pick goes straight on your own body, so there's no preview doll.
	It only asks: Server.Mirror and Server.Stores decide.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Selves = require(Shared.Selves)
local Threads = require(Shared.Threads)
local Facing = require(script.Parent.Facing)
local Stock = require(script.Parent.Stock)
local UIKit = require(script.Parent.UIKit)

local make = UIKit.make
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local remote = Remotes:WaitForChild("Mirror")

local Mirror = {}
local me = { Build = "Broad" } -- what the server says you look like
local tab = "Face"

local frame, body = UIKit.window("Mirror", 372, 470, 330)
frame.Name = "Mirror"
frame.AnchorPoint, frame.Position = Vector2.new(1, 0.5), UDim2.new(1, -24, 0.5, 0) -- off to the side, so you can see yourself

-- The tabs --------------------------------------------------------------------------
local TABS = { "Face", "Skin", "Hair", "Build", "Clothes" }
local tabs = {}
local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 }, body)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, bar)
local note = UIKit.label("", body, { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 20), TextColor3 = UIKit.GREY, TextSize = 13 })
local grid = UIKit.grid(body, { Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 1, -100) })

local row = 0 -- where the one you have is
local function tile(order, name, on, ...)
	if on then
		row = math.ceil(order / 3)
	end
	return UIKit.tile(grid, order, name, on, ...)
end

local function skinNow()
	return Selves.Skins[me.Skin or 0] or me.Own or Selves.Skins[5]
end

local photo = Stock.photo

local function ask(what, value)
	return function()
		remote:FireServer(what, value)
	end
end

local DRAW = {
	Face = function()
		note.Text = "This is the face people remember."
		for i, id in Selves.FaceOrder do
			local face = Selves.Faces[id]
			local picture = tile(i, face.Name, me.Face == id, skinNow(), ask("Face", id))
			make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Fit, Image = "rbxassetid://" .. face.Image, ImageRectOffset = Vector2.new(192, 270), ImageRectSize = Vector2.new(640, 640) }, picture)
		end
	end,
	Skin = function()
		note.Text = "The first one is your own avatar's."
		tile(0, "Yours", me.Skin == nil, me.Own, ask("Skin", "Own"))
		for i, n in Selves.SkinOrder do
			tile(i, tostring(i), me.Skin == n, Selves.Skins[n], ask("Skin", tostring(n)))
		end
	end,
	Hair = function()
		note.Text = me.Free and "First haircut's free. Make up your mind within five minutes." or "Want it different? Fade Kings Barber, cash."
		for i, id in Threads.inSlot("Hair") do
			local on = Stock.wear.Hair == id
			if me.Free or on then
				photo(tile(i, Threads.Items[id].Name, on, nil, ask("Hair", id)), Threads.Items[id])
			end
		end
	end,
	Build = function()
		note.Text = "Same strength, same speed. Just how clothes sit on you."
		for i, id in Selves.BuildOrder do
			local picture = tile(i, Selves.Builds[id], (me.Build or "Broad") == id, nil, ask("Build", id))
			UIKit.icon("person", picture, { ScaleType = Enum.ScaleType.Stretch, Size = UDim2.fromOffset(id == "Lean" and 44 or 66, 64), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		end
	end,
	Clothes = function()
		local order = 0
		for _, slot in Threads.Slots do
			for _, id in Threads.inSlot(slot) do
				if Stock.own[id] then
					order += 1
					photo(tile(order, Threads.Items[id].Name, Stock.wear[slot] == id, nil, function()
						if Threads.Off[slot] then
							Remotes.ClosetWear:FireServer(id)
						end
					end), Threads.Items[id])
				end
			end
		end
		note.Text = order > 0 and "What you have on. A mask, gloves, a hoodie or jacket and a bag come off." or "You don't own anything."
	end,
}

local shown = nil
local function draw()
	if not frame.Visible then
		return
	end
	local at = shown == tab and grid.CanvasPosition
	shown, row = tab, 0
	for name, button in tabs do
		button.BackgroundColor3 = name == tab and UIKit.BLUE or UIKit.PANEL
	end
	UIKit.clear(grid)
	DRAW[tab]()
	task.defer(function()
		grid.CanvasPosition = at or Vector2.new(0, math.max(row - 2, 0) * 134)
	end)
end

for i, name in TABS do
	tabs[name] = UIKit.button(name, UIKit.PANEL, bar, { Size = UDim2.new(0.2, -4, 1, 0), TextSize = 14, LayoutOrder = i })
	tabs[name].Activated:Connect(function()
		tab = name
		draw()
	end)
end

-- Turn around -------------------------------------------------------------------------
local spin = make("Frame", { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.new(0, 0, 1, -34), BackgroundTransparency = 1 }, body)
for i, info in { { "chevL", -1, "Turn left" }, { "chevR", 1, "Turn right" } } do
	local button = UIKit.button("", UIKit.PANEL, spin, { Name = info[3], Size = UDim2.new(0.5, -3, 1, 0), Position = UDim2.new((i - 1) / 2, (i - 1) * 3, 0, 0) })
	UIKit.icon(info[1], button, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	button.Activated:Connect(function()
		Facing.turn(info[2])
	end)
end

function Mirror.open()
	if not Facing.can() then
		return
	end
	frame.Visible, shown = true, nil
	Facing.start(frame, function() -- true = close up
		return tab == "Face" or tab == "Hair" or tab == "Skin"
	end, function()
		frame.Visible = false
	end)
	draw()
end

remote.OnClientEvent:Connect(function(now, open)
	me = now
	if open then
		Mirror.open()
	else
		draw()
	end
end)
Stock.changed:Connect(draw)

return Mirror
