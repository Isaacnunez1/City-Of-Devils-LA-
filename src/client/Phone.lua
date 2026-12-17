--[[
	Phone: "LD OS" (docs/art/phone-ui.png). P or the Phone button. A lock screen, a
	home screen with apps, your contacts and a thread with each of them. Other
	modules add an app with Phone.app(name, icon, onShow).
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Guide = require(script.Parent.Guide)
local UIKit = require(script.Parent.UIKit)
local Messages = require(script.Parent.Messages)

local make, round, icon, label = UIKit.make, UIKit.round, UIKit.icon, UIKit.label
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local WIDE, TALL = 292, 610
local LOCK_AFTER = 120 -- seconds in your pocket before it locks itself

-- The case and the glass -------------------------------------------------------------------
local phone = round(make("Frame", {
	Name = "Phone", Size = UDim2.fromOffset(WIDE, TALL), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -14), BackgroundColor3 = Color3.fromRGB(8, 8, 10), Visible = false, Active = true,
}, UIKit.gui), 38)
UIKit.fitted(phone, WIDE, TALL + 16)
UIKit.screen(phone)
make("UIStroke", { Color = Color3.fromRGB(52, 51, 52), Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, phone)
make("Frame", { Size = UDim2.fromOffset(4, 46), Position = UDim2.new(1, 3, 0, 130), BackgroundColor3 = Color3.fromRGB(44, 43, 44), BorderSizePixel = 0 }, phone)
local glass = round(make("Frame", { Name = "Glass", Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(15, 16, 19) }, phone), 32)
make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(150, 146, 150)) }, glass)
local wall = round(make("ImageLabel", { Name = "Wallpaper", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = UIKit.ART.Sunset, ScaleType = Enum.ScaleType.Crop }, glass), 32)
local top = make("Frame", { Name = "Status", Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 6), BackgroundTransparency = 1, ZIndex = 8 }, glass)
label("LD OS", top, { Size = UDim2.fromScale(0.4, 1), FontFace = UIKit.MEDIUM, TextSize = 15, ZIndex = 8 })
round(make("Frame", { Size = UDim2.fromOffset(13, 13), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.new(), ZIndex = 8 }, top), 7)
icon("battery", top, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), ZIndex = 8 })
icon("signal", top, { Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -30, 0.5, 0), ZIndex = 8 })
local clock = label("", glass, { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 34), TextXAlignment = CENTER, TextSize = 16, FontFace = UIKit.MEDIUM, ZIndex = 8 })
-- the line at the bottom: back to the home screen, or put it away
local line = make("TextButton", { Name = "HomeLine", Text = "", BackgroundTransparency = 1, Size = UDim2.new(0.7, 0, 0, 26), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), ZIndex = 9 }, glass)
round(make("Frame", { Size = UDim2.fromOffset(104, 4), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = UIKit.WHITE, BorderSizePixel = 0, ZIndex = 9 }, line), 2)

local App = {}
local apps = {} -- in the order they were added
local open -- the app on the screen, nil = the home screen
local locked, putAway = true, -1000

-- Lock screen ------------------------------------------------------------------------------------
local lock = make("TextButton", { Name = "Lock", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5, Visible = false }, glass)
local lockTime = label("", lock, { Size = UDim2.new(1, 0, 0, 54), Position = UDim2.fromOffset(0, 74), TextXAlignment = CENTER, FontFace = UIKit.BOLD, TextSize = 52, RichText = true, ZIndex = 5 })
make("ImageLabel", { Image = UIKit.ART.Gothic, BackgroundTransparency = 1, Size = UDim2.fromOffset(224, 56), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 122), ZIndex = 5 }, lock)
local lockDay = label("", lock, { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 174), TextXAlignment = CENTER, FontFace = UIKit.MEDIUM, TextSize = 20, ZIndex = 5 })
local notes = make("Frame", { Size = UDim2.new(1, -24, 0, 130), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 12, 1, -82), BackgroundTransparency = 1, ZIndex = 5 }, lock)
make("UIListLayout", { Padding = UDim.new(0, 7), VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }, notes)
icon("lock", lock, { Size = UDim2.fromOffset(17, 17), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -54), ZIndex = 5 })
label("Swipe up to unlock", lock, { Size = UDim2.new(1, 0, 0, 20), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -30), TextXAlignment = CENTER, TextSize = 15, ZIndex = 5 })

-- Home screen -----------------------------------------------------------------------------------------
local home = make("Frame", { Name = "Home", Size = UDim2.new(1, -24, 1, -130), Position = UDim2.fromOffset(12, 96), BackgroundTransparency = 1 }, glass)
make("UIGridLayout", { CellSize = UDim2.fromOffset(80, 96), CellPadding = UDim2.fromOffset(6, 14), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, home)

local scratches = make("ImageLabel", { Image = UIKit.ART.Scratch, ImageTransparency = 0.35, BackgroundTransparency = 1, Size = UDim2.fromOffset(190, 95), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -4, 1, -40) }, glass)

-- Pages ---------------------------------------------------------------------------------------------------
local head = make("Frame", { Name = "Head", Size = UDim2.new(1, -20, 0, 44), Position = UDim2.fromOffset(10, 56), BackgroundTransparency = 1, Visible = false }, glass)
local backButton = make("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromOffset(32, 44) }, head)
icon("chevL", backButton, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.45, 0.5) })
local face = round(make("Frame", { Size = UDim2.fromOffset(38, 38), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 34, 0.5, 0), BackgroundColor3 = Color3.fromRGB(8, 8, 9), Visible = false }, head), 19)
local title = label("", head, { Size = UDim2.new(1, -84, 1, 0), FontFace = UIKit.BOLD, TextSize = 23, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })

local function page(name)
	return make("Frame", { Name = name, Size = UDim2.new(1, -28, 1, -136), Position = UDim2.fromOffset(14, 106), BackgroundTransparency = 1, Visible = false }, glass)
end

-- Somebody's picture: a dark circle with their sign in it.
local SIGNS = {
	BlackMarket = { "horns", UIKit.HOT }, Landlord = { "house", Color3.fromRGB(196, 160, 110) }, Supplier = { "box", Color3.fromRGB(196, 160, 110) },
	Ray = { "car", Color3.fromRGB(150, 176, 200) }, Nando = { "car", Color3.fromRGB(196, 110, 84) }, Bonds = { "lock", Color3.fromRGB(190, 186, 120) }, Friend = { "eye", Color3.fromRGB(150, 176, 200) },
}
local function portrait(holder, contact)
	holder:ClearAllChildren()
	round(holder, 99)
	local sign = SIGNS[contact] or { "person", Color3.fromRGB(172, 130, 100) }
	make("UIStroke", { Color = Color3.fromRGB(64, 64, 68), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, holder)
	icon(sign[1], holder, { Size = UDim2.fromScale(0.66, 0.66), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ImageColor3 = sign[2] })
end

-- What's on the glass right now.
local function refresh()
	lock.Visible = locked
	home.Visible = not locked and open == nil
	scratches.Visible = home.Visible
	head.Visible = not locked and open ~= nil
	clock.Visible = not locked
	line.Visible = not locked
	wall.Visible = locked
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
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		lockDay.Text = "Day " .. (workspace:GetAttribute("Day") or 1)
		for i = 1, 2 do
			local note = Messages.log[i]
			if note then
				local card = round(make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(24, 18, 22), BackgroundTransparency = 0.18, LayoutOrder = i, ZIndex = 5 }, notes), 9)
				make("UIStroke", { Color = Color3.fromRGB(150, 100, 90), Transparency = 0.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
				UIKit.pad(card, 9)
				icon(note.icon, card, { Size = UDim2.fromOffset(22, 22), ImageColor3 = note.icon == "note" and UIKit.MONEY or UIKit.HOT, ZIndex = 5 })
				label(note.text, card, { Size = UDim2.new(1, -76, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.fromOffset(32, 2), TextSize = 15, ZIndex = 5 })
				local ago = os.clock() - note.at
				label(ago < 45 and "now" or math.floor(ago / 60 + 0.5) .. "m ago", card, { Size = UDim2.fromOffset(44, 18), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), TextXAlignment = RIGHT, TextSize = 13, TextColor3 = UIKit.GREY, ZIndex = 5 })
			end
		end
	end
end

local function unlock()
	if locked then
		TweenService:Create(wall, TweenInfo.new(0.18), { ImageTransparency = 1 }):Play()
		task.wait(0.16)
		locked = false
		wall.ImageTransparency = 0
		refresh()
	end
end
lock.Activated:Connect(unlock)

-- Puts an app on the phone. onShow runs each time it's opened. Returns { page, title(text), show(), badge(n) }.
-- look = { icon, colour }, or nil for a page that isn't on the home screen.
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
		locked, open = false, app
		phone.Visible = true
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
		function app.badge(count)
			dot.Text, dot.Visible = tostring(count), count > 0
		end
		button.Activated:Connect(app.show)
	end
	return app
end

function App.home()
	locked, open = false, nil
	refresh()
end

-- The button on the game screen, with how many you haven't read
local phoneButton = UIKit.barButton("Phone [P]", 2, "phone")
local unreadDot = round(label("", UIKit.stage, {
	Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 0, BackgroundColor3 = UIKit.HOT, TextXAlignment = CENTER, FontFace = UIKit.BOLD, TextSize = 15, Visible = false, ZIndex = 6,
}), 12)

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
local function badges()
	local unread = unreadTotal()
	messagesApp.badge(unread)
	unreadDot.Text, unreadDot.Visible = tostring(unread), unread > 0 and phoneButton.Visible and not phone.Visible
end
task.spawn(function() -- keeps the dot on the corner of the button
	while true do
		local corner = (phoneButton.AbsolutePosition + Vector2.new(phoneButton.AbsoluteSize.X, 0) - UIKit.stage.AbsolutePosition) / UIKit.scale
		unreadDot.Position = UDim2.fromOffset(corner.X - 4, corner.Y + 2)
		task.wait(0.5)
	end
end)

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
	thread.last = (fromMe and "You: " or "") .. text
	local row = make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = thread.count }, thread.list)
	make("UIListLayout", { Padding = UDim.new(0, 3), HorizontalAlignment = fromMe and Enum.HorizontalAlignment.Right or Enum.HorizontalAlignment.Left, SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local bubble = round(label(text, row, {
		Size = UDim2.new(), AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 0, BackgroundColor3 = fromMe and UIKit.BLUE or Color3.fromRGB(45, 46, 50), TextSize = 17,
	}), 10)
	make("UISizeConstraint", { MaxSize = Vector2.new(196, 600) }, bubble)
	UIKit.pad(bubble, 10)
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
		words.Text = ("Waypoint set – %d m"):format((Guide.position - position).Magnitude / 3.5)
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
	return string.split(player:GetAttribute("Contacts") or "", ",")
end

-- One list for both apps: everybody you know, or everybody who wrote you.
local function roster(app, all)
	local list = app.list
	UIKit.clear(list)
	local shown = 0
	for i, contact in contacts() do
		local info, thread = Config.Contacts[contact], threads[contact]
		if info and (all and (app.looking or "") ~= "" and info.Name:lower():find(app.looking, 1, true) or all and (app.looking or "") == "" or not all and thread and thread.count > 0) then
			shown += 1
			local row = round(make("TextButton", { Text = "", Size = UDim2.new(1, -6, 0, 62), BackgroundColor3 = Color3.fromRGB(32, 33, 36), LayoutOrder = i }, list), 10)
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
		label(all and ((app.looking or "") ~= "" and "Nobody by that name." or "No numbers yet. Meet some people.") or "No messages yet.", list, { Size = UDim2.new(1, 0, 0, 40), TextColor3 = UIKit.GREY, TextSize = 16 })
	end
end

messagesApp = App.app("Messages", { "chat", Color3.fromRGB(52, 168, 83), 1 }, function()
	roster(messagesApp, false)
end)
messagesApp.list = UIKit.list(messagesApp.page, { ScrollBarThickness = 3 })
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
		phone.Visible = false
		Messages.popup("They took your phone.")
		return
	end
	if not phone.Visible then
		if os.clock() - putAway > LOCK_AFTER then
			locked, open = true, nil
		end
		refresh()
		if open == messagesApp or open == contactsApp then
			open.show()
		end
	end
	phone.Visible = not phone.Visible
end
App.toggle = toggle

phone:GetPropertyChangedSignal("Visible"):Connect(function()
	if not phone.Visible then
		putAway = os.clock()
	end
	badges()
end)
phoneButton.Activated:Connect(toggle)
line.Activated:Connect(function()
	if open then
		App.home()
	else
		phone.Visible = false
	end
end)
backButton.Activated:Connect(function()
	if open == chat then
		messagesApp.show()
	else
		App.home()
	end
end)

local function taken()
	local gone = player:GetAttribute("NoPhone") == true
	phoneButton.Visible = not gone
	if gone then
		phone.Visible = false
	end
	badges()
end
player:GetAttributeChangedSignal("NoPhone"):Connect(taken)
taken()
player:GetAttributeChangedSignal("Contacts"):Connect(function()
	if contactsApp.page.Visible then
		roster(contactsApp, true)
	end
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if not typing and input.KeyCode == Enum.KeyCode.P then
		toggle()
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
	if not (phone.Visible and open == chat and talking == contact) then
		thread.unread += 1
		badges()
		Messages.popup(info.Name .. ": " .. text, SIGNS[contact] and SIGNS[contact][1] or "chat")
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
		if info.Name == (name or "Black Market") and threads[contact] then
			addPlace(threads[contact], position)
		end
	end
end)

task.spawn(function()
	while true do
		if phone.Visible then
			clock.Text = hour()
			lockTime.Text = hour():gsub(" (%a+)$", ' <font size="26">%1</font>')
			local thread = open == chat and threads[talking]
			if thread and thread.measure then
				thread.measure()
			end
		end
		task.wait(0.5)
	end
end)

return App
