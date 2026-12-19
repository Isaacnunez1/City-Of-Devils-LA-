--[[
	Apps: the smaller apps on your phone. Bank, Garage, Jobs, Camera, Settings, and
	the Underground: a private browser. Night Shift is crews' gigs (Client.Gigs, through
	Phone.sites); the other sites are still invite only.
]]

local Players = game:GetService("Players")

local Guide = require(script.Parent.Guide)

local Phone = require(script.Parent.Phone)
local UIKit = require(script.Parent.UIKit)

local make, round, icon, label = UIKit.make, UIKit.round, UIKit.icon, UIKit.label
local player = Players.LocalPlayer

local function card(list, order, height)
	local made = round(make("Frame", { Size = UDim2.new(1, -6, 0, height), BackgroundColor3 = Color3.fromRGB(30, 31, 34), LayoutOrder = order }, list), 10)
	UIKit.edge(made)
	return made
end

-- Bank -------------------------------------------------------------------------------------
local bank
local booksRemote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Books")
local moves = {} -- newest first: what went in and out since you joined
bank = Phone.app("Bank", { "bank", Color3.fromRGB(74, 84, 100), 4 }, function()
	local list = bank.list
	UIKit.clear(list)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		return
	end
	local top = round(make("Frame", { Size = UDim2.new(1, -6, 0, 150), BackgroundColor3 = Color3.fromRGB(34, 62, 78), LayoutOrder = 1 }, list), 14)
	make("UIGradient", { Rotation = 115, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(96, 104, 116)) }, top)
	icon("bank", top, { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(15, 13) })
	label("Diablo Savings & Loan", top, { Size = UDim2.new(1, -50, 0, 22), Position = UDim2.fromOffset(43, 12), FontFace = UIKit.MEDIUM, TextSize = 16, TextWrapped = false })
	label("Checking  ••" .. ("%04d"):format(player.UserId % 10000), top, { Size = UDim2.new(1, -30, 0, 20), Position = UDim2.fromOffset(15, 58), TextSize = 15, TextColor3 = Color3.fromRGB(190, 204, 210) })
	label(UIKit.money(stats.Bank.Value), top, { Size = UDim2.new(1, -30, 0, 44), Position = UDim2.fromOffset(15, 76), FontFace = UIKit.BOLD, TextSize = 40 })
	label("Available balance", top, { Size = UDim2.new(1, -30, 0, 18), Position = UDim2.fromOffset(15, 119), TextSize = 13, TextColor3 = Color3.fromRGB(190, 204, 210) })
	local go = UIKit.button("Find an ATM", Color3.fromRGB(52, 88, 108), list, { Size = UDim2.new(1, -6, 0, 42), LayoutOrder = 3, TextSize = 17 })
	go.Activated:Connect(function()
		local atm, far = workspace:FindFirstChild("ATM"), math.huge -- the nearest one you can see from here
		local me = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		for _, a in game:GetService("CollectionService"):GetTagged("ATM") do
			local d = me and (a.Position - me.Position).Magnitude or 0
			if a:IsA("BasePart") and d < far then
				atm, far = a, d
			end
		end
		if atm then
			Guide.pin(atm.Position, "ATM")
			Phone.map()
		end
	end)
	-- County Jail: put money on somebody's books (Server.Jail, Remotes.Books)
	local inside = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute("Jailed") then
			table.insert(inside, other)
		end
	end
	if #inside > 0 and not player:GetAttribute("Jailed") then
		label("County Jail: put money on their books", list, { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 10, TextSize = 16, FontFace = UIKit.BOLD })
		for i, other in inside do
			local row = card(list, 10 + i, 52)
			label(other.DisplayName, row, { Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(12, 0), TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd })
			for k, amount in { 20, 100 } do
				local send = UIKit.button("$" .. amount, Color3.fromRGB(52, 88, 108), row, { Size = UDim2.fromOffset(60, 34), Position = UDim2.new(1, -136 + (k - 1) * 66, 0, 9), TextSize = 15 })
				send.Activated:Connect(function()
					booksRemote:FireServer(other.UserId, amount)
				end)
			end
		end
	end
	label("Activity", list, { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 100, TextSize = 16, FontFace = UIKit.BOLD })
	for i, move in moves do
		local row = card(list, 100 + i, 44)
		label(move[1] > 0 and "Deposit" or "Withdrawal", row, { Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), TextSize = 16 })
		label((move[1] > 0 and "+" or "-") .. UIKit.money(math.abs(move[1])), row, { Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(12, 0), TextXAlignment = Enum.TextXAlignment.Right, FontFace = UIKit.BOLD, TextSize = 17, TextColor3 = move[1] > 0 and UIKit.MONEY or UIKit.WHITE })
	end
	if #moves == 0 then
		label("No transactions today.", list, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 101, TextSize = 15, TextColor3 = UIKit.GREY })
	end
end)
task.spawn(function()
	local value = player:WaitForChild("leaderstats"):WaitForChild("Bank")
	local before = value.Value
	value.Changed:Connect(function(now)
		table.insert(moves, 1, { now - before })
		moves[9] = nil
		before = now
		if bank.page.Visible then
			bank.show()
		end
	end)
end)
bank.list = UIKit.list(bank.page, { ScrollBarThickness = 3 })

-- Garage: your cars, where they are and what's in the tank -------------------------------------------
local garage
local garageRemote = game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Garage")
local STATES = {
	Out = { "On the street", Color3.fromRGB(104, 190, 92) }, Lot = { "In Ray's back lot", UIKit.GREY },
	Stolen = { "Stolen", UIKit.HOT }, Stripped = { "Stripped", UIKit.HOT },
}
garage = Phone.app("Garage", { "car", Color3.fromRGB(92, 104, 120), 7 }, function()
	garageRemote:FireServer("list", "")
end)
garage.list = UIKit.list(garage.page, { ScrollBarThickness = 3 })
garageRemote.OnClientEvent:Connect(function(cars)
	local list = garage.list
	UIKit.clear(list)
	if #cars == 0 then
		label("No cars. Ray's got some on his lot, across from the taco place.", list, { Size = UDim2.new(1, -10, 0, 60), TextSize = 17, TextColor3 = UIKit.GREY })
	end
	for i, info in cars do
		local row = card(list, i, 200)
		local state = STATES[info.State]
		label(info.Name, row, { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 9), FontFace = UIKit.BOLD, TextSize = 20 })
		label(state[1], row, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 35), TextSize = 15, TextColor3 = state[2] })
		for j, line in { { "Trunk", ("%d / %d lb"):format(info.Load, info.Holds), info.Load / info.Holds }, { "Redline", info.Fuel > 0 and ("%d s, %d octane"):format(math.ceil(info.Fuel), info.Octane or 86) or "Empty", info.Fuel / 30 }, { "Condition", info.Hurt >= 100 and "Dead" or info.Hurt >= 55 and "Bad" or info.Hurt >= 20 and "Beat up" or "Runs good", 1 - info.Hurt / 100 } } do
			local y = 40 + j * 24
			label(line[1], row, { Size = UDim2.fromOffset(80, 18), Position = UDim2.fromOffset(14, y), TextSize = 14, TextColor3 = UIKit.GREY })
			label(line[2], row, { Size = UDim2.new(1, -28, 0, 18), Position = UDim2.fromOffset(14, y), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right })
			local back = round(make("Frame", { Size = UDim2.new(1, -28, 0, 3), Position = UDim2.fromOffset(14, y + 19), BackgroundColor3 = UIKit.PANEL }, row), 2)
			round(make("Frame", { Size = UDim2.fromScale(math.clamp(line[3], 0, 1), 1), BackgroundColor3 = (j == 2 or j == 3 and info.Hurt >= 55) and UIKit.HOT or UIKit.GREY }, back), 2)
		end
		local find = info.State == "Out" or info.State == "Stolen"
		local function act(text, what, x, wide, color)
			UIKit.button(text, color, row, { Size = UDim2.new(wide, -14, 0, 34), Position = UDim2.new(x, 8, 0, 156), TextSize = 15 }).Activated:Connect(function()
				garageRemote:FireServer(what, info.Id)
			end)
		end
		if find then
			act("Where is it?", "find", 0, 0.5, UIKit.PANEL)
		end
		act((info.State == "Stripped" and "Fix it, $" or "Bring it, $") .. info.Fee, "bring", find and 0.5 or 0, find and 0.5 or 1, UIKit.BLUE)
	end
end)

-- The Underground: a private browser. Purple, onions, long ugly addresses. The market itself isn't built yet.
local ONION, NIGHT, TOOL = Color3.fromRGB(150, 92, 214), Color3.fromRGB(28, 18, 46), Color3.fromRGB(43, 31, 66)
local PALE = Color3.fromRGB(196, 182, 220)
local under, connect
under = Phone.app("Underground", { "onion", Color3.fromRGB(92, 46, 148), 5 }, function()
	connect()
end)
local browser = round(make("Frame", { Name = "Browser", Size = UDim2.new(1, 20, 1, 4), Position = UDim2.fromOffset(-10, -2), BackgroundColor3 = NIGHT, ClipsDescendants = true }, under.page), 12)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(120, 104, 150)) }, browser)
-- the bar at the top: who can see you (nobody), where you are, again
local tools = make("Frame", { Name = "Tools", Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = TOOL, BorderSizePixel = 0, ZIndex = 3 }, browser)
local address = round(make("TextButton", { Name = "Address", Text = "", AutoButtonColor = false, Size = UDim2.new(1, -84, 0, 32), Position = UDim2.fromOffset(8, 7), BackgroundColor3 = Color3.fromRGB(27, 19, 43), ZIndex = 3 }, tools), 16)
icon("onion", address, { Size = UDim2.fromOffset(17, 17), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), ImageColor3 = ONION, ZIndex = 3 })
local where = label("", address, { Size = UDim2.new(1, -42, 1, 0), Position = UDim2.fromOffset(33, 0), TextSize = 14, TextColor3 = PALE, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 3 })
local reload = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, -72, 0, 7), ZIndex = 3 }, tools)
icon("again", reload, { Size = UDim2.fromOffset(19, 19), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = PALE, ZIndex = 3 })
local tabs = make("Frame", { Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -33, 0, 12), BackgroundTransparency = 1, ZIndex = 3 }, tools)
make("UIStroke", { Color = PALE, Thickness = 1.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, round(tabs, 5))
label("1", tabs, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, FontFace = UIKit.BOLD, TextSize = 14, TextColor3 = PALE, ZIndex = 3 })
local loading = make("Frame", { Size = UDim2.new(0, 0, 0, 2), Position = UDim2.fromOffset(0, 44), BackgroundColor3 = ONION, BorderSizePixel = 0, ZIndex = 4 }, tools)
local screen = make("Frame", { Name = "Screen", Size = UDim2.new(1, 0, 1, -46), Position = UDim2.fromOffset(0, 46), BackgroundTransparency = 1 }, browser)

local function middle(text, y, props) -- a centred line
	local made = label(text, screen, { Size = UDim2.new(1, -30, 0, 24), Position = UDim2.fromOffset(15, y), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = PALE, TextSize = 15 })
	for key, value in props or {} do
		made[key] = value
	end
	return made
end
local SITES = { -- name, what it says it is, address
	{ "The Board", "Redline, by the can and by the drum", "brd7qmx2ke4vs9ylt8wzn3.onion" },
	{ "Night Shift", "Work nobody posts on the wall", "nshft0c5hq3r8uavd62pje.onion" },
	{ "Paperless", "Plates, keys, things with no receipt", "pprls91xw7tgk4mzs5bf8o.onion" },
}
local away = false -- on a site, not on the browser's own page
local trip = 0 -- going somewhere else stops whatever was loading
local home
local function leave()
	if Phone.sites and Phone.sites.leave then
		Phone.sites.leave()
	end
end
local function visit(site)
	leave()
	trip += 1
	away = true
	local mine = trip
	UIKit.clear(screen)
	where.Text = "http://" .. site[3]
	loading.Size = UDim2.new(0, 0, 0, 2)
	loading:TweenSize(UDim2.new(0.7, 0, 0, 2), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 1.6, true)
	middle("Looking for the address...", 150)
	task.delay(1.7, function()
		if trip ~= mine then
			return
		end
		loading.Size = UDim2.new()
		UIKit.clear(screen)
		local page = Phone.sites and Phone.sites[site[1]] -- a site somebody built (Client.Gigs: Night Shift)
		if page then
			page(screen, home)
			return
		end
		icon("lock", screen, { Size = UDim2.fromOffset(52, 52), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 70), ImageColor3 = ONION })
		middle(site[1] .. " is invite only", 136, { FontFace = UIKit.BOLD, TextSize = 21, TextColor3 = UIKit.WHITE })
		middle("This onion site answered, then it closed the door. Somebody inside has to let you in.", 166, { Size = UDim2.new(1, -50, 0, 62), Position = UDim2.fromOffset(25, 166) })
		round(UIKit.button("Go back", Color3.fromRGB(98, 54, 158), screen, { Size = UDim2.fromOffset(130, 38), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 244), TextSize = 16 }), 19).Activated:Connect(function()
			home()
		end)
	end)
end
function home()
	away = false
	leave()
	trip += 1
	UIKit.clear(screen)
	loading.Size = UDim2.new()
	where.Text = "Search or enter address"
	icon("onion", screen, { Size = UDim2.fromOffset(104, 104), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 14), ImageColor3 = ONION })
	middle("Browse without a name.", 122, { FontFace = UIKit.BOLD, TextSize = 21, TextColor3 = UIKit.WHITE })
	middle("Connected through 3 relays", 146, { TextSize = 14 })
	for i, site in SITES do
		local row = round(make("TextButton", { Name = site[1], Text = "", Size = UDim2.new(1, -20, 0, 66), Position = UDim2.fromOffset(10, 178 + (i - 1) * 73), BackgroundColor3 = TOOL, AutoButtonColor = true }, screen), 10)
		icon("onion", row, { Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 12, 0.5, 0), ImageColor3 = ONION })
		label(site[1], row, { Size = UDim2.new(1, -54, 0, 20), Position = UDim2.fromOffset(46, 6), FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false })
		label(site[2], row, { Size = UDim2.new(1, -54, 0, 16), Position = UDim2.fromOffset(46, 26), TextSize = 13, TextColor3 = PALE, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
		label(site[3], row, { Size = UDim2.new(1, -54, 0, 14), Position = UDim2.fromOffset(46, 43), TextSize = 12, TextColor3 = Color3.fromRGB(140, 112, 190), FontFace = Font.fromEnum(Enum.Font.RobotoMono), TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
		row.Activated:Connect(function()
			visit(site)
		end)
	end
end
local RELAYS = { "Guard relay, Reykjavik", "Middle relay, Bucharest", "Exit relay, somewhere" }
function connect()
	away = false
	leave()
	trip += 1
	local mine = trip
	UIKit.clear(screen)
	where.Text = "Not connected"
	local big = icon("onion", screen, { Size = UDim2.fromOffset(130, 130), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 50), ImageColor3 = ONION, ImageTransparency = 0.5 })
	local words = middle("Connecting...", 196, { FontFace = UIKit.BOLD, TextSize = 22, TextColor3 = UIKit.WHITE })
	local line = middle("Hiding where you are", 224)
	local back = round(make("Frame", { Size = UDim2.new(1, -70, 0, 6), Position = UDim2.fromOffset(35, 262), BackgroundColor3 = TOOL, BorderSizePixel = 0 }, screen), 3)
	local fill = round(make("Frame", { Size = UDim2.fromScale(0.04, 1), BackgroundColor3 = ONION, BorderSizePixel = 0 }, back), 3)
	task.spawn(function()
		for i, relay in RELAYS do
			task.wait(0.55)
			if trip ~= mine then
				return
			end
			line.Text = relay
			big.ImageTransparency = 0.5 - i * 0.16
			fill:TweenSize(UDim2.fromScale(i / #RELAYS, 1), Enum.EasingDirection.Out, Enum.EasingStyle.Quad, 0.4, true)
		end
		words.Text = "Connected"
		task.wait(0.6)
		if trip == mine then
			home()
		end
	end)
end
function under.back()
	if not away then
		return false
	end
	home()
	return true
end
reload.Activated:Connect(function()
	connect()
end)
address.Activated:Connect(function()
	home()
end)

-- Jobs: what there is to do, and how to find it ---------------------------------------------------
local jobs
jobs = Phone.app("Jobs", { "clipboard", Color3.fromRGB(190, 46, 40), 8 }, function()
	local list = jobs.list
	UIKit.clear(list)
	local function job(order, name, text, action, go)
		local row = card(list, order, go and 116 or 72)
		label(name, row, { Size = UDim2.new(1, -28, 0, 24), Position = UDim2.fromOffset(14, 8), FontFace = UIKit.BOLD, TextSize = 19 })
		label(text, row, { Size = UDim2.new(1, -28, 0, 34), Position = UDim2.fromOffset(14, 32), TextSize = 15, TextColor3 = UIKit.GREY, TextYAlignment = Enum.TextYAlignment.Top })
		if go then
			UIKit.button(action, UIKit.BLUE, row, { Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 73), TextSize = 16 }).Activated:Connect(go)
		end
	end
	local known = ("," .. (player:GetAttribute("Contacts") or "") .. ","):find(",Beto,", 1, true) ~= nil
	local left = 0
	for _, entry in require(script.Parent.Pockets).goods do
		left += entry.K == "Parcel" and entry.N or 0
	end
	job(1, "Deliveries", not known and "Somebody around here always needs something moved." or left > 0 and ("%d %s on you. People text when they want one."):format(left, left == 1 and "package" or "packages") or "You're out of packages. Beto has more.", "Open Beto's messages", known and function()
		Phone.talk("Beto")
	end or nil)
	job(2, "Wear a badge", "Voss at the substation is hiring. Nobody asks why.", "Mark it on the map", function()
		Guide.pin(Vector3.new(-158, 4, -174), "Substation")
		Phone.map()
	end)
end)
jobs.list = UIKit.list(jobs.page, { ScrollBarThickness = 3 })

-- Camera: photo mode (Client.Photo) -----------------------------------------------------------------------
local photo = Phone.app("Camera", { "photo", Color3.fromRGB(74, 80, 92), 9 })
label("Puts the phone away and leaves you the street. Tilt it, zoom, pick a filter, and save the picture to your captures to share it.", photo.page, { Size = UDim2.new(1, -20, 0, 90), Position = UDim2.fromOffset(10, 20), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 17, TextColor3 = UIKit.GREY })
local shutter = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(84, 84), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -30), BackgroundColor3 = UIKit.WHITE }, photo.page), 42)
make("UIStroke", { Color = Color3.fromRGB(60, 60, 64), Thickness = 5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, shutter)
shutter.Activated:Connect(function()
	Phone.toggle()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools() -- a click takes a picture, it doesn't fire a gun
	end
	task.wait(0.2)
	require(script.Parent.Photo).open()
end)

-- Settings opens the window ---------------------------------------------------------------------------
Phone.app("Settings", { "gear", Color3.fromRGB(88, 92, 100), 10 }, function()
	Phone.home()
	require(script.Parent.Settings).open()
end)

return {}
