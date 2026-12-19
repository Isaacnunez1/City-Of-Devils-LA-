--[[
	Phone: the one in your pocket (DESIGN.md 12b). Put away, only its top shows in
	the corner: the time and what came in. Click it or press P and it slides up.
	A lock screen, a home screen with apps, your contacts and a thread with each of
	them. Other modules add an app with Phone.app(name, look, onShow) and put
	something on the lock screen with Phone.notify(title, text, look, id).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

-- Beto's clients are people who live here (Server.Clients): their names come from the server.
local function addClients()
	local ok, names = pcall(game:GetService("HttpService").JSONDecode, game:GetService("HttpService"), ReplicatedStorage:GetAttribute("Clients") or "{}")
	for key, name in ok and names or {} do
		Config.Contacts[key] = Config.Contacts[key] or { Name = name, Asks = { "You need another one?" } }
	end
end
addClients()
ReplicatedStorage:GetAttributeChangedSignal("Clients"):Connect(addClients)
local Guide = require(script.Parent.Guide)
local UIKit = require(script.Parent.UIKit)
local Messages = require(script.Parent.Messages)

local make, round, icon, label = UIKit.make, UIKit.round, UIKit.icon, UIKit.label
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local WIDE, TALL = 292, 610
local SHORT = false -- on a real phone, held sideways: a shorter, wider one, so you can read it (shape)
local LOCK_AFTER = 120 -- seconds in your pocket before it locks itself

-- The case and the glass -------------------------------------------------------------------
local phone = round(make("Frame", {
	Name = "Phone", Size = UDim2.fromOffset(WIDE, TALL), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 2, 0), BackgroundColor3 = Color3.fromRGB(8, 8, 10), Active = true,
}, UIKit.gui), 38)
local phoneSize = make("UIScale", {}, phone)
local function shape()
	local room = UIKit.gui.AbsoluteSize
	if room.X < 50 then
		return
	end
	SHORT = room.Y < 430
	WIDE, TALL = SHORT and 360 or 292, SHORT and 350 or 610
	phone.Size = UDim2.fromOffset(WIDE, TALL)
	phoneSize.Scale = math.clamp(math.min((room.X - 24) / WIDE, (room.Y - 20) / (TALL + 16), math.max(room.Y / 720, 1)), 0.4, 1.35)
end
shape()
function UIKit.phoneScale()
	return phone:FindFirstChildOfClass("UIScale").Scale
end
-- Visible here means "it's out" (the phone itself is always on the screen, tucked away).
local out = UIKit.screen(make("Frame", { Name = "PhoneOut", Size = UDim2.new(), BackgroundTransparency = 1, Visible = false }, UIKit.gui))
local PEEK, NUDGE = 46, 122 -- how much of it shows when it's tucked away, and when something just came in
make("UIStroke", { Color = Color3.fromRGB(52, 51, 52), Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, phone)
make("Frame", { Size = UDim2.fromOffset(4, 46), Position = UDim2.new(1, 3, 0, 130), BackgroundColor3 = Color3.fromRGB(44, 43, 44), BorderSizePixel = 0 }, phone)
local glass = round(make("Frame", { Name = "Glass", Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(15, 16, 19) }, phone), 32)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 146, 150)) }, glass)
local wall = round(make("ImageLabel", { Name = "Wallpaper", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = UIKit.ART.Wall, ScaleType = Enum.ScaleType.Crop }, glass), 32)
local top = make("Frame", { Name = "Status", Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 6), BackgroundTransparency = 1, ZIndex = 8 }, glass)
local clock = label("", top, { Size = UDim2.new(0, 44, 1, 0), FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false, ZIndex = 8 })
local signs = make("Frame", { Name = "Signs", Size = UDim2.fromOffset(60, 30), Position = UDim2.fromOffset(44, 0), BackgroundTransparency = 1, ZIndex = 8 }, top) -- what came in
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, signs)
local heat = make("Frame", { Name = "Heat", Size = UDim2.fromOffset(48, 30), Position = UDim2.new(0.5, 14, 0, 0), BackgroundTransparency = 1, ZIndex = 8 }, top) -- police alerts, or your badge
round(make("Frame", { Size = UDim2.fromOffset(13, 13), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.new(), ZIndex = 8 }, top), 7)
icon("battery", top, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), ZIndex = 8 })
icon("signal", top, { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -30, 0.5, 0), ZIndex = 8 })

-- the line at the bottom: back to the home screen, or put it away
local line = make("TextButton", { Name = "HomeLine", Text = "", BackgroundTransparency = 1, Size = UDim2.new(0.7, 0, 0, 26), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), ZIndex = 9 }, glass)
round(make("Frame", { Size = UDim2.fromOffset(104, 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = UIKit.WHITE, BorderSizePixel = 0, ZIndex = 9 }, line), 2)

local App = {}
local apps = {} -- in the order they were added
local open -- the app on the screen, nil = the home screen
local locked, putAway = true, -1000

-- Lock screen ------------------------------------------------------------------------------------
local lock = make("TextButton", { Name = "Lock", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Visible = false }, glass)
local THIN = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Light)
local lockDay = label("", lock, { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 64), TextXAlignment = CENTER, FontFace = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium), TextSize = 18, ZIndex = 5 })
local lockTime = label("", lock, { Size = UDim2.new(1, 0, 0, 78), Position = UDim2.fromOffset(0, 86), TextXAlignment = CENTER, FontFace = THIN, TextSize = 78, TextWrapped = false, ZIndex = 5 })
local notes = make("Frame", { Name = "Notes", Size = UDim2.new(1, -20, 1, -230), Position = UDim2.fromOffset(10, 186), BackgroundTransparency = 1, ClipsDescendants = true, ZIndex = 5 }, lock)
make("UIListLayout", { Padding = UDim.new(0, 7), SortOrder = Enum.SortOrder.LayoutOrder }, notes)

-- Home screen -----------------------------------------------------------------------------------------
local home = make("ScrollingFrame", { Name = "Home", BorderSizePixel = 0, ScrollBarThickness = 3, ScrollBarImageColor3 = UIKit.GREY, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollingDirection = Enum.ScrollingDirection.Y, Size = UDim2.new(1, -20, 1, -96), Position = UDim2.fromOffset(10, 60), BackgroundTransparency = 1 }, glass)
make("UIGridLayout", { CellSize = UDim2.fromOffset(80, 94), CellPadding = UDim2.fromOffset(6, 14), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, home)

-- Pages ---------------------------------------------------------------------------------------------------
local head = make("Frame", { Name = "Head", Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 40), BackgroundTransparency = 1, Visible = false }, glass)
local backButton = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(32, 44) }, head)
icon("chevL", backButton, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.45, 0.5) })
local face = round(make("Frame", { Size = UDim2.fromOffset(38, 38), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0), BackgroundColor3 = Color3.fromRGB(8, 8, 9), Visible = false }, head), 19)
local title = label("", head, { Size = UDim2.new(1, -84, 1, 0), FontFace = UIKit.BOLD, TextSize = 23, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })

local function page(name)
	return make("Frame", { Name = name, Size = UDim2.new(1, -28, 1, -120), Position = UDim2.fromOffset(14, 90), BackgroundTransparency = 1, Visible = false }, glass)
end

-- Somebody's picture: a dark circle with their sign in it.
local SIGNS = {
	BlackMarket = { "horns", UIKit.HOT, "rbxassetid://95206337175533" }, -- Lefty: his own face (tools/art/ui/lefty.html)
	Landlord = { "house", Color3.fromRGB(196, 160, 110) }, Supplier = { "box", Color3.fromRGB(196, 160, 110) },
	Beto = { "box", Color3.fromRGB(206, 170, 112) }, Ray = { "car", Color3.fromRGB(150, 176, 200) }, Nando = { "car", Color3.fromRGB(196, 110, 84) }, Bonds = { "lock", Color3.fromRGB(190, 186, 120) }, County = { "lock", Color3.fromRGB(150, 160, 150) }, Friend = { "eye", Color3.fromRGB(150, 176, 200) },
}
local function portrait(holder, contact)
	holder:ClearAllChildren()
	round(holder, 99)
	local sign = SIGNS[contact] or { "person", Color3.fromRGB(172, 130, 100) }
	make("UIStroke", { Color = Color3.fromRGB(64, 64, 68), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, holder)
	if sign[3] then -- a photo of their face
		round(make("ImageLabel", { Size = UDim2.fromScale(1, 1), Image = sign[3], BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop }, holder), 99)
		return
	end
	icon(sign[1], holder, { Size = UDim2.fromScale(0.66, 0.66), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = sign[2] })
end

-- What came in ---------------------------------------------------------------------------------------------------
local notices = {} -- newest first: { title, text, icon, color, id, at, open }
local function noteCard(note, parent, order, z)
	local card = round(make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(38, 42, 52), BackgroundTransparency = 0.16, LayoutOrder = order, ZIndex = z }, parent), 15)
	UIKit.pad(card, 10)
	local tile = round(make("Frame", { Size = UDim2.fromOffset(34, 34), BackgroundColor3 = note.color, ZIndex = z }, card), 9)
	icon(note.icon, tile, { Size = UDim2.fromOffset(21, 21), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = z })
	label(note.title, card, { Size = UDim2.new(1, -90, 0, 17), Position = UDim2.fromOffset(43, 0), FontFace = UIKit.BOLD, TextSize = 16, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = z })
	label(note.text, card, { Size = UDim2.new(1, -44, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.fromOffset(43, 17), TextSize = 15, TextColor3 = Color3.fromRGB(214, 214, 218), ZIndex = z })
	local ago = os.clock() - note.at
	label(ago < 45 and "now" or math.max(math.floor(ago / 60 + 0.5), 1) .. "m ago", card, { Size = UDim2.fromOffset(46, 17), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), TextXAlignment = RIGHT, TextSize = 13, TextColor3 = UIKit.GREY, ZIndex = z })
	return card
end

-- What's on the glass right now.
local refresh
function refresh()
	lock.Visible = locked
	home.Visible = not locked and open == nil

	head.Visible = not locked and open ~= nil
	line.Visible = not locked
	wall.Visible = locked or open == nil
	wall.ImageColor3 = locked and Color3.new(1, 1, 1) or Color3.fromRGB(176, 176, 182)
	for _, app in apps do
		app.page.Visible = not locked and open == app
	end
	if open then
		local picture = open.contact
		face.Visible = picture ~= nil
		if picture then
			portrait(face, picture)
		end
		title.Position = UDim2.fromOffset(picture and 82 or 36, 0)
		title.Text = open.heading or open.name
	end
	if locked then

		for _, child in notes:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		for i, note in notices do
			if i > 5 then
				break
			end
			noteCard(note, notes, i, 5).Activated:Connect(function()
				locked, open = false, nil
				refresh()
				if note.open then
					note.open()
				end
			end)
		end
	end
end

local function unlock()
	if locked then
		TweenService:Create(lock, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromScale(0, -0.35) }):Play()
		task.wait(0.15)
		locked = false
		refresh()
		task.delay(0.1, function()
			lock.Position = UDim2.new()
		end)
	end
end
lock.Activated:Connect(unlock)

-- In your first hour (player attribute Story, Server.Primer) these stay off the home screen, unless
-- there's something in them for you (a badge, or you're already in a crew).
local LATER = { Underground = true, Crew = true, Wallet = true, Garage = true, Jobs = true }

-- Puts an app on the phone. onShow runs each time it's opened. Returns { page, title(text), show(), badge(n) }.
-- look = { icon, colour }, or nil for a page that isn't on the home screen.
-- An app with pages of its own sets app.back: one page back, and true if there was one.
local trail = {} -- the apps you came through to get to this one, for the arrow at the top
local returning = false
function App.app(name, look, onShow)
	local app = { name = name, page = page(name) }
	table.insert(apps, app)
	function app.title(text, contact)
		app.heading, app.contact = text, contact
		if open == app then
			refresh()
		end
	end
	function app.show()
		if player:GetAttribute("NoPhone") then
			return
		end
		if not returning and open ~= app then
			if locked or not open or not out.Visible then
				trail = {}
			else
				local was = table.find(trail, app)
				for i = #trail, was or #trail + 1, -1 do
					trail[i] = nil
				end
				if not was then
					table.insert(trail, open)
				end
			end
		end
		locked, open = false, app
		out.Visible = true
		refresh()
		if onShow then
			onShow()
		end
	end
	if look then
		local tile = make("Frame", { Name = name, BackgroundTransparency = 1, LayoutOrder = look[3] or #apps }, home)
		local button = round(make("TextButton", { Text = "", Size = UDim2.fromOffset(64, 64), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), BackgroundColor3 = look[2] }, tile), 14)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(176, 172, 176)) }, button)
		make("UIStroke", { Color = Color3.fromRGB(120, 120, 126), Transparency = 0.55, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
		icon(look[1], button, { Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = look[4] or UIKit.WHITE })
		label(name, tile, { Size = UDim2.new(1, 8, 0, 20), Position = UDim2.fromOffset(-4, 68), TextXAlignment = CENTER, FontFace = UIKit.MEDIUM, TextSize = 15, TextWrapped = false })
		local dot = round(label("", button, {
			Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), BackgroundTransparency = 0, BackgroundColor3 = UIKit.HOT, TextXAlignment = CENTER, FontFace = UIKit.BOLD, TextSize = 14, Visible = false, ZIndex = 3,
		}), 11)
		local function offer()
			tile.Visible = not LATER[name] or not player:GetAttribute("Story") or dot.Visible or name == "Crew" and player:GetAttribute("OrgId") ~= nil
		end
		function app.badge(count)
			dot.Text, dot.Visible = tostring(count), count > 0
			offer()
		end
		offer()
		player:GetAttributeChangedSignal("Story"):Connect(offer)
		player:GetAttributeChangedSignal("OrgId"):Connect(offer)
		button.Activated:Connect(app.show)
	end
	return app
end

function App.home()
	trail = {}
	locked, open = false, nil
	refresh()
end

-- In and out of your pocket -----------------------------------------------------------------------------------
local nudged = 0 -- until when it's peeking out further, because something came in
local banner = make("Frame", { Name = "Banner", Size = UDim2.new(1, -16, 0, 70), Position = UDim2.fromOffset(8, 36), BackgroundTransparency = 1, Visible = false, ZIndex = 14 }, glass)
local grab = make("TextButton", { Name = "Grab", Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 20 }, phone) -- tucked away, all of it is one button
local slide
local function arrange() -- the lock screen, for the shape it has
	lockDay.Position = UDim2.fromOffset(0, SHORT and 34 or 64)
	lockTime.Position, lockTime.Size, lockTime.TextSize = UDim2.fromOffset(0, SHORT and 52 or 86), UDim2.new(1, 0, 0, SHORT and 46 or 78), SHORT and 46 or 78
	notes.Position, notes.Size = UDim2.fromOffset(10, SHORT and 104 or 186), UDim2.new(1, -20, 1, SHORT and -140 or -230)
end
arrange()
local function settle(now)
	local scale = phone:FindFirstChildOfClass("UIScale").Scale
	local gone = player:GetAttribute("NoPhone") or player:GetAttribute("Booked")
	local tall = TALL * scale
	gone = gone or SHORT and player:GetAttribute("Talking") -- no room for both
	local low = gone and not out.Visible and 30 or out.Visible and -14 - tall or os.clock() < nudged and -NUDGE * scale or -PEEK * scale
	local goal = UDim2.new(1, UIKit.touch() and (SHORT and -106 or -200) or -22, 1, low + tall) -- (clear of the jump button)
	grab.Visible = not out.Visible
	if slide then
		slide:Cancel()
	end
	if now then
		phone.Position = goal
		return
	end
	slide = TweenService:Create(phone, TweenInfo.new(out.Visible and 0.42 or 0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Position = goal })
	slide:Play()
end
settle(true)
UIKit.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	shape()
	arrange()
	task.defer(settle, true)
end)
UIKit.onInput(function()
	settle(true)
end)
for _, name in { "Booked", "Talking" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		settle()
	end)
end

local key = round(label("P", phone, {
	Name = "Key", Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -8), BackgroundTransparency = 0.25, BackgroundColor3 = Color3.fromRGB(16, 16, 18),
	TextXAlignment = CENTER, FontFace = UIKit.BOLD, TextSize = 16, Visible = false,
}), 6)
make("UIStroke", { Color = Color3.fromRGB(120, 120, 124), Transparency = 0.4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, key)

local function cover() -- a text coming in covers the clock while it's still in your pocket
	lockDay.Visible = out.Visible or not banner.Visible
	lockTime.Visible = lockDay.Visible
end
out:GetPropertyChangedSignal("Visible"):Connect(cover)
banner:GetPropertyChangedSignal("Visible"):Connect(cover)

local function drawSigns()
	for _, child in signs:GetChildren() do
		if child:IsA("ImageLabel") then
			child:Destroy()
		end
	end
	local seen, count = {}, 0
	for _, note in notices do
		if not seen[note.icon] and count < 3 then
			seen[note.icon] = true
			count += 1
			icon(note.icon, signs, { Size = UDim2.fromOffset(15, 15), LayoutOrder = count, ZIndex = 8 })
		end
	end
end

-- Something came in: it's on the lock screen until you've seen it, and the phone peeks out of your pocket.
-- look = { icon, colour }, id = a newer one with the same id takes its place, onOpen = what tapping it does
function App.notify(title, text, look, id, onOpen)
	App.seen(id)
	text = UIKit.words(text)
	local note = { title = title, text = text, icon = look[1], color = look[2], id = id, at = os.clock(), open = onOpen }
	table.insert(notices, 1, note)
	notices[9] = nil
	drawSigns()
	if locked then
		refresh()
	end
	banner:ClearAllChildren()
	local card = noteCard(note, banner, 1, 14)
	card.BackgroundTransparency = 0 -- (whatever is under it on the phone never shows through)
	card.Activated:Connect(function()
		banner.Visible = false
		if onOpen then
			onOpen()
		end
	end)
	banner.Visible = not (locked and out.Visible)
	local stay = out.Visible and 3.5 or 5.5
	nudged = os.clock() + stay
	settle()
	task.delay(stay + 0.1, function()
		if os.clock() >= nudged then
			banner.Visible = false
			settle()
		end
	end)
end

function App.seen(id)
	for i = #notices, 1, -1 do
		if id == nil or notices[i].id == id then
			table.remove(notices, i)
		end
	end
	drawSigns()
end

-- The police: stars next to the camera, red while they can see you. On duty: your badge.
local function drawHeat()
	heat:ClearAllChildren()
	local level = player:GetAttribute("Wanted") or 0
	if player:GetAttribute("OnDuty") then
		icon("shield", heat, { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(0, 7), ImageColor3 = Color3.fromRGB(116, 170, 232), ZIndex = 8 })
	elseif level > 0 then
		icon("star", heat, { Size = UDim2.fromOffset(15, 15), Position = UDim2.fromOffset(0, 7), ImageColor3 = UIKit.HOT, ZIndex = 8 })
		label(tostring(level), heat, { Size = UDim2.fromOffset(20, 30), Position = UDim2.fromOffset(18, 0), FontFace = UIKit.BOLD, TextSize = 16, TextColor3 = UIKit.HOT, ZIndex = 8 })
	end
end
local warned = 0
local function police()
	drawHeat()
	local level = player:GetAttribute("OnDuty") and 0 or player:GetAttribute("Wanted") or 0
	if level > warned and not player:GetAttribute("Jailed") then
		App.notify("City Alerts", ("Police are looking for someone over %s. Level %d."):format(player:GetAttribute("WantedFor") or "something", level), { "shield", Color3.fromRGB(150, 34, 30) }, "Law")
	elseif level == 0 and warned > 0 then
		App.seen("Law")
	end
	warned = level
end
for _, name in { "Wanted", "OnDuty" } do
	player:GetAttributeChangedSignal(name):Connect(function()
		task.defer(police)
	end)
end
task.defer(police)

-- Your first crime: no big message (owner, Dec 18), just this on the lock screen (and the mark on the health bar cracks, Client.HUD).
local safe = player:GetAttribute("Protected")
player:GetAttributeChangedSignal("Protected"):Connect(function()
	local now = player:GetAttribute("Protected")
	if safe == true and now == false then
		App.notify("Street", "You're in it now. People can come for you.", { "shield", Color3.fromRGB(150, 112, 60) }, "Fair")
	end
	safe = now
end)

-- Contacts and messages --------------------------------------------------------------------------------------
local threads = {} -- [contact] = { page, list, unread, count, lastAsk, last }
local chat
local talking = nil -- the contact on the screen

local function unreadTotal()
	local total = 0
	for _, thread in threads do
		total += thread.unread
	end
	return total
end

local contactsApp, messagesApp
local fresh = false -- something came in since you last had it out
local function badges()
	local unread = unreadTotal()
	messagesApp.badge(unread)
	key.Visible = fresh and unread > 0 and not out.Visible and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

local function hour()
	local minutes = math.floor(Lighting.ClockTime * 60)
	return ("%d:%02d %s"):format((minutes // 60 + 11) % 12 + 1, minutes % 60, minutes < 720 and "AM" or "PM")
end

local function down(thread)
	task.defer(function()
		thread.list.CanvasPosition = Vector2.new(0, thread.list.AbsoluteCanvasSize.Y)
	end)
end

local function addMessage(thread, fromMe, text)
	thread.count += 1
	text = UIKit.words(text)
	thread.last, thread.at = (fromMe and "You: " or "") .. text, os.clock()
	local row = make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = thread.count }, thread.list)
	make("UIListLayout", { Padding = UDim.new(0, 3), HorizontalAlignment = fromMe and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left, SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local bubble = round(label(text, row, {
		Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 0, BackgroundColor3 = fromMe and UIKit.BLUE or Color3.fromRGB(45, 46, 50), TextSize = 17,
	}), 10)
	make("UISizeConstraint", { MaxSize = Vector2.new(196, 600) }, bubble)
	UIKit.pad(bubble, 10)
	task.spawn(function() -- measured at the size it's really drawn: scaled down, letters take more room and the last word got lost
		local scale, most = phoneSize.Scale, SHORT and 260 or 196
		local ask = make("GetTextBoundsParams", { Text = text, Font = bubble.FontFace, Size = bubble.TextSize * scale, Width = (most - 20) * scale - 4 })
		local ok, size = pcall(TextService.GetTextBoundsAsync, TextService, ask)
		if ok and bubble.Parent then
			bubble.AutomaticSize = Enum.AutomaticSize.None
			bubble.UISizeConstraint.MaxSize = Vector2.new(most, 900)
			bubble.Size = UDim2.fromOffset(math.min(math.ceil((size.X + 5) / scale) + 20, most), math.ceil((size.Y + 2) / scale) + 20)
			down(thread)
		end
	end)
	label(hour(), row, { Size = UDim2.fromOffset(80, 16), TextSize = 13, TextColor3 = UIKit.GREY, TextXAlignment = fromMe and RIGHT or Enum.TextXAlignment.Left, LayoutOrder = 2 })
	down(thread)
end

-- They sent you a place: a bit of map and how far it is.
local function addPlace(thread, position)
	thread.count += 1
	if thread.place then
		thread.place:Destroy()
	end
	local card = round(make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(1, -10, 0, 132), BackgroundColor3 = Color3.fromRGB(26, 27, 30), LayoutOrder = thread.count }, thread.list), 10)
	UIKit.edge(card)
	local map = round(make("ImageLabel", {
		Size = UDim2.new(1, -8, 0, 86), Position = UDim2.fromOffset(4, 4), Image = UIKit.ART.Map, ScaleType = Enum.ScaleType.Crop, BackgroundTransparency = 1,
		ImageRectSize = Vector2.new(190, 70), ImageRectOffset = Vector2.new(math.clamp(512 + position.X - 95, 0, 834), math.clamp(512 + position.Z - 35, 0, 954)),
	}, card), 8)
	icon("pin", map, { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = UIKit.HOT })
	icon("pin", card, { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(12, 99), ImageColor3 = UIKit.HOT })
	local words = label("", card, { Size = UDim2.new(1, -50, 0, 30), Position = UDim2.fromOffset(44, 96), FontFace = UIKit.MEDIUM, TextSize = 17 })
	thread.place = card
	thread.where = position
	function thread.measure()
		words.Text = ("On your map – %d m"):format((Guide.position - position).Magnitude / 3.5)
	end
	thread.measure()
	card.Activated:Connect(function()
		App.map()
	end)
	down(thread)
end
App.map = function() end -- Client.Turf fills this in

local function threadFor(contact)
	local thread = threads[contact]
	if thread then
		return thread
	end
	local asks = Config.Contacts[contact].Asks
	local holder = make("Frame", { Name = contact, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, chat.page)
	local height = #asks * 46
	thread = {
		page = holder, unread = 0, count = 0, lastAsk = -100,
		list = UIKit.list(holder, { Size = UDim2.new(1, 0, 1, -height - 8), ScrollBarThickness = 3 }),
	}
	threads[contact] = thread
	for i, ask in asks do
		local button = round(make("TextButton", { Text = "", Size = UDim2.new(1, 0, 0, 40), Position = UDim2.new(0, 0, 1, -height + (i - 1) * 46), BackgroundColor3 = Color3.fromRGB(30, 31, 34), AutoButtonColor = true }, holder), 9)
		UIKit.edge(button)
		label("Send: " .. ask, button, { Size = UDim2.new(1, -58, 1, 0), Position = UDim2.fromOffset(12, 0), TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd })
		local go = round(make("Frame", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -3, 0.5, 0), BackgroundColor3 = UIKit.BLUE }, button), 8)
		icon("send", go, { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		button.Activated:Connect(function()
			if os.clock() - thread.lastAsk < Config.TextCooldown then
				Messages.popup("Give them a second to reply.")
				return
			end
			thread.lastAsk = os.clock()
			addMessage(thread, true, ask)
			Remotes:WaitForChild("PhoneAsk"):FireServer(contact, i)
		end)
	end
	return thread
end

chat = App.app("Chat", nil, function()
	local current = threadFor(talking)
	for _, thread in threads do
		thread.page.Visible = thread == current
	end
	current.unread = 0
	App.seen(talking)
	if current.measure then
		current.measure()
	end
	down(current)
	badges()
end)

local function talk(contact)
	talking = contact
	chat.title(Config.Contacts[contact].Name, contact)
	chat.show()
end

local function contacts()
	local list = {}
	for _, key in string.split(player:GetAttribute("Contacts") or "", ",") do
		if Config.Contacts[key] then -- (a client's name may still be on its way)
			table.insert(list, key)
		end
	end
	return list
end

App.talk = talk

-- Somebody wants something brought to them: take it, or pass (Server.Deliveries) -----------------------------------
local offers = {} -- [id] = { thread, card, words, buttons }
Remotes:WaitForChild("Offer").OnClientEvent:Connect(function(what, id, info)
	local offer = offers[id]
	if what == "ask" then -- a buyer wants to know if you have any (Server.Phone deal)
		local thread = threadFor(info.Contact)
		thread.count += 1
		local card = round(make("Frame", { Name = "Offer", Size = UDim2.new(1, -10, 0, 122), BackgroundColor3 = Color3.fromRGB(30, 31, 35), LayoutOrder = thread.count }, thread.list), 12)
		UIKit.edge(card)
		icon("box", card, { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(12, 12), ImageColor3 = Color3.fromRGB(196, 160, 110) })
		label(info.Title, card, { Size = UDim2.new(1, -56, 0, 20), Position = UDim2.fromOffset(44, 9), FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false })
		local words = label(info.Note, card, { Size = UDim2.new(1, -56, 0, 18), Position = UDim2.fromOffset(44, 30), TextSize = 14, TextColor3 = UIKit.GREY, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
		offer = { thread = thread, card = card, words = words, buttons = {}, info = info }
		offers[id] = offer
		for i, choice in { { info.Yes, UIKit.GREEN, "accept" }, { info.No, UIKit.PANEL, "pass" } } do
			local button = round(UIKit.button(choice[1], choice[2], card, { Name = i == 1 and "Accept" or "Pass", Size = UDim2.new(0.5, -15, 0, 40), Position = UDim2.new((i - 1) * 0.5, i == 1 and 10 or 5, 0, 70), TextSize = 16 }), 9)
			offer.buttons[i] = button
			button.Activated:Connect(function()
				Remotes.Offer:FireServer(choice[3], id)
			end)
		end
		down(thread)
	elseif what == "new" then
		local thread = threadFor(info.Contact)
		thread.count += 1
		local card = round(make("Frame", { Name = "Offer", Size = UDim2.new(1, -10, 0, 122), BackgroundColor3 = Color3.fromRGB(30, 31, 35), LayoutOrder = thread.count }, thread.list), 12)
		UIKit.edge(card)
		icon("box", card, { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(12, 12), ImageColor3 = Color3.fromRGB(196, 160, 110) })
		label(info.Where, card, { Size = UDim2.new(1, -110, 0, 20), Position = UDim2.fromOffset(44, 9), FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
		label("$" .. info.Pay, card, { Size = UDim2.fromOffset(60, 20), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 9), TextXAlignment = RIGHT, FontFace = UIKit.BOLD, TextSize = 18, TextColor3 = UIKit.MONEY })
		local words = label(("One package, %d m away"):format((Guide.position - info.Position).Magnitude / 3.5), card, { Size = UDim2.new(1, -56, 0, 18), Position = UDim2.fromOffset(44, 30), TextSize = 14, TextColor3 = UIKit.GREY, TextWrapped = false })
		offer = { thread = thread, card = card, words = words, buttons = {}, info = info }
		offers[id] = offer
		for i, choice in { { "Accept", UIKit.GREEN, "accept" }, { "Pass", UIKit.PANEL, "pass" } } do
			local button = round(UIKit.button(choice[1], choice[2], card, { Name = choice[1], Size = UDim2.new(0.5, -15, 0, 40), Position = UDim2.new((i - 1) * 0.5, i == 1 and 10 or 5, 0, 70), TextSize = 17 }), 9)
			offer.buttons[i] = button
			button.Activated:Connect(function()
				Remotes.Offer:FireServer(choice[3], id)
			end)
		end
		down(thread)
	elseif offer and what == "over" then -- the job's done, or it isn't happening
		offers[id] = nil
		offer.words.Text = info or "Delivered"
		if offer.place and offer.place == offer.thread.place then
			offer.place:Destroy()
			offer.thread.place, offer.thread.measure = nil, nil
		end
	elseif offer then
		for _, button in offer.buttons do
			button:Destroy()
		end
		offer.buttons = {}
		if what ~= "taken" then
			offers[id] = nil
		end
		offer.card.Size = UDim2.new(1, -10, 0, 60)
		offer.words.Text = what == "taken" and "Accepted. It's in Maps." or info or "Gone"
		if what == "taken" then
			addPlace(offer.thread, offer.info.Position)
			offer.place = offer.thread.place
		end
	end
end)

-- Messages come in three piles (owner, Dec 19): who you deal with, who you sell to, and your own people.
local GROUPS = { "Services", "Customers", "People" }
local EMPTY = { Services = "No dealers or shops have texted you yet.", Customers = "No customers yet. Sell to people and some will take your number.", People = "Nothing from your people." }
local function groupOf(contact)
	if Config.Customers[contact] or contact:find("^Client") then
		return "Customers"
	end
	return Config.Contacts[contact].Group or "Services"
end

-- One list for both apps: everybody you know (under their group's name), or everybody in this tab who wrote you.
local function roster(app, all)
	local list = app.list
	UIKit.clear(list)
	local shown = 0
	local known = contacts()
	if all then
		for i, contact in known do
			known[i] = { contact, table.find(GROUPS, groupOf(contact)), i }
		end
		table.sort(known, function(a, b)
			return a[2] < b[2] or a[2] == b[2] and a[3] < b[3]
		end)
		for i, one in known do
			known[i] = one[1]
		end
	else
		app.drawTabs()
	end
	local under = nil
	for i, contact in known do
		local info, thread = Config.Contacts[contact], threads[contact]
		if all and (app.looking or "") == "" and groupOf(contact) ~= under then
			under = groupOf(contact)
			label(under, list, { Size = UDim2.new(1, -10, 0, 24), LayoutOrder = i * 2 - 1, TextColor3 = UIKit.GREY, FontFace = UIKit.BOLD, TextSize = 14, TextWrapped = false })
		end
		if info and (all or groupOf(contact) == app.tab) and (all and (app.looking or "") ~= "" and info.Name:lower():find(app.looking, 1, true) or all and (app.looking or "") == "" or not all and thread and thread.count > 0) then
			shown += 1
			local row = round(make("TextButton", { Text = "", Size = UDim2.new(1, -6, 0, 62), BackgroundColor3 = Color3.fromRGB(32, 33, 36), LayoutOrder = all and i * 2 or -math.floor((thread.at or 0) * 10) }, list), 10)
			UIKit.edge(row)
			local picture = round(make("Frame", { Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 9, 0.5, 0), BackgroundColor3 = Color3.fromRGB(8, 8, 9) }, row), 22)
			portrait(picture, contact)
			label(info.Name, row, { Size = UDim2.new(1, -90, 0, all and 62 or 26), Position = UDim2.fromOffset(62, all and 0 or 7), FontFace = UIKit.MEDIUM, TextSize = 18, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
			if not all then
				label(thread.last, row, { Size = UDim2.new(1, -96, 0, 20), Position = UDim2.fromOffset(62, 33), TextSize = 14, TextColor3 = UIKit.GREY, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
			end
			if thread and thread.unread > 0 then
				round(label(tostring(thread.unread), row, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), BackgroundTransparency = 0, BackgroundColor3 = UIKit.HOT, TextXAlignment = CENTER, FontFace = UIKit.BOLD, TextSize = 14 }), 11)
			else
				icon("chevR", row, { Size = UDim2.fromOffset(17, 17), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -11, 0.5, 0) })
			end
			row.Activated:Connect(function()
				talk(contact)
			end)
		end
	end
	if shown == 0 then
		label(all and ((app.looking or "") ~= "" and "Nobody by that name." or "No numbers yet. Meet some people.") or EMPTY[app.tab], list, { Size = UDim2.new(1, 0, 0, 40), TextColor3 = UIKit.GREY, TextSize = 16 })
	end
end

messagesApp = App.app("Messages", { "chat", Color3.fromRGB(52, 168, 83), 1 }, function()
	local unread, newest = {}, nil
	for contact, thread in threads do
		if thread.unread > 0 then
			unread[groupOf(contact)] = true
			if not newest or (thread.at or 0) > (threads[newest].at or 0) then
				newest = contact
			end
		end
	end
	if newest and not returning and not unread[messagesApp.tab] then -- open on the tab that has something new
		messagesApp.tab = groupOf(newest)
	end
	roster(messagesApp, false)
end)
messagesApp.tab = GROUPS[1]
messagesApp.list = UIKit.list(messagesApp.page, { Size = UDim2.new(1, 0, 1, -48), Position = UDim2.fromOffset(0, 48), ScrollBarThickness = 3 })
local groupTabs = {}
for i, name in GROUPS do
	local button = round(UIKit.button(name, UIKit.PANEL, messagesApp.page, { Name = "Tab" .. name, Size = UDim2.new(1 / #GROUPS, -6, 0, 36), Position = UDim2.new((i - 1) / #GROUPS, 0, 0, 2), TextSize = 14 }), 9)
	UIKit.edge(button)
	local dot = round(label("", button, {
		Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 3, 0, 4), BackgroundTransparency = 0, BackgroundColor3 = UIKit.HOT, TextXAlignment = CENTER, FontFace = UIKit.BOLD, TextSize = 13, Visible = false, ZIndex = 3,
	}), 10)
	groupTabs[name] = { button = button, dot = dot }
	button.Activated:Connect(function()
		messagesApp.tab = name
		roster(messagesApp, false)
	end)
end
function messagesApp.drawTabs()
	for name, one in groupTabs do
		local n = 0
		for contact, thread in threads do
			n += groupOf(contact) == name and thread.unread or 0
		end
		one.button.BackgroundColor3 = name == messagesApp.tab and UIKit.BLUE or UIKit.PANEL
		one.dot.Visible, one.dot.Text = n > 0, tostring(n)
	end
end
contactsApp = App.app("Contacts", { "person", Color3.fromRGB(92, 94, 100), 2 }, function()
	roster(contactsApp, true)
end)
local searchBar = round(make("Frame", { Size = UDim2.new(1, -6, 0, 38), BackgroundColor3 = Color3.fromRGB(28, 29, 32) }, contactsApp.page), 9)
UIKit.edge(searchBar)
icon("search", searchBar, { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 11, 0.5, 0) })
local searchBox = make("TextBox", {
	Size = UDim2.new(1, -44, 1, 0), Position = UDim2.fromOffset(38, 0), BackgroundTransparency = 1, Text = "", PlaceholderText = "Search contacts...", PlaceholderColor3 = UIKit.GREY, TextColor3 = UIKit.WHITE, FontFace = UIKit.REGULAR, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false,
}, searchBar)
contactsApp.list = UIKit.list(contactsApp.page, { Size = UDim2.new(1, 0, 1, -48), Position = UDim2.fromOffset(0, 48), ScrollBarThickness = 3 })
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	contactsApp.looking = searchBox.Text:lower()
	roster(contactsApp, true)
end)

-- Opening it and putting it away --------------------------------------------------------------------------------
local function toggle()
	if player:GetAttribute("NoPhone") then
		out.Visible = false
		Messages.popup("They took your phone.")
		return
	end
	if not out.Visible then
		local newest = notices[1]
		if newest and newest.open and os.clock() - newest.at < 120 then -- it just buzzed: straight to what it says
			locked, open = false, nil
			out.Visible = true
			newest.open()
			return
		end
		if os.clock() - putAway > LOCK_AFTER then
			locked, open = true, nil
		end
		refresh()
		if open == messagesApp or open == contactsApp then
			open.show()
		end
	end
	out.Visible = not out.Visible
end
App.toggle = toggle

out:GetPropertyChangedSignal("Visible"):Connect(function()
	player:SetAttribute("OnPhone", out.Visible or nil) -- (Client.Movement puts its buttons away)
	if player:GetAttribute("Jailed") then
		Remotes:WaitForChild("PhoneUp"):FireServer(out.Visible) -- a CO who sees it takes it (Server.Contraband)
	end
	if not out.Visible then
		putAway = os.clock()
	end
	banner.Visible = false
	nudged = 0
	fresh = false
	badges()
	settle()
end)
grab.Activated:Connect(toggle)
line.Activated:Connect(function()
	if open then
		App.home()
	else
		out.Visible = false
	end
end)
backButton.Activated:Connect(function() -- always one page back, never straight to the home screen (owner, Dec 19)
	if open and open.back and open.back() then
		return
	end
	local from = table.remove(trail)
	if from and from.back then -- it's still on the page you left
		open = from
		refresh()
	elseif from then
		returning = true
		from.show()
		returning = false
	elseif open == chat then
		messagesApp.show()
		trail = {}
	else
		App.home()
	end
end)

local function taken()
	local gone = player:GetAttribute("NoPhone") == true
	if gone then
		out.Visible = false
	end
	settle()
end
player:GetAttributeChangedSignal("NoPhone"):Connect(taken)
taken()
player:GetAttributeChangedSignal("Contacts"):Connect(function()
	if contactsApp.page.Visible then
		roster(contactsApp, true)
	end
end)

UserInputService.TouchTap:Connect(function(_, onScreenThing) -- tapping the street puts it away
	if out.Visible and not onScreenThing then
		out.Visible = false
	end
end)
UserInputService.InputBegan:Connect(function(input, typing)
	local click = input.UserInputType == Enum.UserInputType.MouseButton1 and not typing or input.UserInputType == Enum.UserInputType.MouseButton2
	if click and out.Visible then -- with a gun or your fists up, a click on the street puts the phone away
		local character = player.Character
		local tool = character and character:FindFirstChildOfClass("Tool")
		local at, from, size = input.Position, phone.AbsolutePosition, phone.AbsoluteSize
		local off = at.X < from.X or at.X > from.X + size.X or at.Y < from.Y or at.Y > from.Y + size.Y
		if off and character and (tool and tool:GetAttribute("IsWeapon") or character:GetAttribute("Fists")) then
			out.Visible = false
		end
		return
	end
	if not typing and input.KeyCode == Enum.KeyCode.P then
		toggle()
	elseif not typing and input.KeyCode == Enum.KeyCode.M then -- straight to the map, and away again (owner, Dec 19)
		if out.Visible and open and open.name == "Maps" or player:GetAttribute("NoPhone") then
			toggle()
			return
		end
		for _, app in apps do
			if app.name == "Maps" then
				app.show()
			end
		end
	end
end)
-- swipe up, or the same with a mouse
local from
lock.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		from = input.Position.Y
	end
end)
lock.InputEnded:Connect(function(input)
	if from and from - input.Position.Y > 30 then
		unlock()
	end
	from = nil
end)

Remotes:WaitForChild("PhoneMessage").OnClientEvent:Connect(function(contact, text)
	local info = Config.Contacts[contact]
	if not info then
		return
	end
	local thread = threadFor(contact)
	addMessage(thread, false, text)
	if not (out.Visible and open == chat and talking == contact) then
		thread.unread += 1
		fresh = not out.Visible
		badges()
		App.notify(info.Name, text, { "chat", Color3.fromRGB(52, 168, 83) }, contact, function()
			if not out.Visible then
				toggle()
			end
			talk(contact)
		end)
		if messagesApp.page.Visible then
			roster(messagesApp, false)
		end
	end
end)

-- A waypoint from somebody you know shows up in their thread.
Remotes:WaitForChild("Waypoint").OnClientEvent:Connect(function(position, name)
	if typeof(position) ~= "Vector3" then
		return
	end
	for contact, info in Config.Contacts do
		if info.Name == (name or "Lefty") and threads[contact] then
			addPlace(threads[contact], position)
		end
	end
end)

task.spawn(function()
	while true do
		local short = hour():gsub(" %a+$", "")
		clock.Text, lockTime.Text = short, short
		lockDay.Text = (os.date("!%A, %B %d", 1749340800 + (workspace:GetAttribute("Day") or 1) * 86400):gsub(" 0", " "))
		if out.Visible then
			local thread = open == chat and threads[talking]
			if thread and thread.measure then
				thread.measure()
			end
		end
		task.wait(0.5)
	end
end)

return App
