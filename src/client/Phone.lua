--[[
	Phone: P key (or the Phone button). Your contacts, a thread with each one,
	the ready-made texts you can send, and waypoints.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIKit = require(script.Parent.UIKit)
local Messages = require(script.Parent.Messages)

local make, round = UIKit.make, UIKit.round
local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local phoneButton = UIKit.barButton("Phone  P", 1)

local phone = round(make("Frame", {
	Size = UDim2.fromOffset(236, 430),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -24, 1, -62),
	BackgroundColor3 = Color3.fromRGB(9, 9, 10),
	Visible = false,
}, UIKit.gui), 22)
UIKit.screen(phone)
make("UIStroke", { Color = Color3.fromRGB(44, 43, 42), Thickness = 4, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, phone)
local clock = UIKit.label("", phone, {
	Size = UDim2.new(1, -36, 0, 16),
	Position = UDim2.fromOffset(18, 8),
	TextSize = 13,
	Font = Enum.Font.BuilderSansBold,
})

local title = UIKit.label("Contacts", phone, {
	Size = UDim2.new(1, -36, 0, 34),
	Position = UDim2.fromOffset(18, 28),
	Font = Enum.Font.BuilderSansBold,
	TextSize = 22,
})

local function page()
	return make("Frame", {
		Size = UDim2.new(1, -28, 1, -122),
		Position = UDim2.fromOffset(14, 68),
		BackgroundTransparency = 1,
	}, phone)
end

-- The row at the bottom: Contacts, and whatever other modules add with Phone.app.
local tabs = make("Frame", {
	Size = UDim2.new(1, -28, 0, 30),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 14, 1, -14),
	BackgroundTransparency = 1,
}, phone)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, tabs)
local apps = {} -- { page, button, show }

-- Contacts page
local contactsPage = page()
local noContacts = UIKit.label("No contacts", contactsPage, {
	Size = UDim2.new(1, 0, 0, 60),
	TextColor3 = UIKit.GREY,
	TextYAlignment = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(4, 4),
})
local contactList = UIKit.list(contactsPage, { ScrollBarThickness = 3 })

-- Chat page
local chatPage = page()
chatPage.Visible = false
local backButton = UIKit.button("Back", UIKit.PANEL, chatPage, { Size = UDim2.fromOffset(56, 26) })
local threadHolder = make("Frame", {
	Size = UDim2.new(1, 0, 1, -34),
	Position = UDim2.fromOffset(0, 34),
	BackgroundTransparency = 1,
}, chatPage)

local threads = {} -- [contact] = { page, list, unread, count, lastAsk }
local openContact = nil

local function unreadTotal()
	local total = 0
	for _, thread in threads do
		total += thread.unread
	end
	return total
end

local function refreshPhoneButton()
	local unread = unreadTotal()
	phoneButton.Text = unread > 0 and ("Phone  P  (" .. unread .. ")") or "Phone  P"
end

local function addMessage(thread, fromMe, text)
	thread.count += 1
	local row = make("Frame", {
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = thread.count,
	}, thread.list)
	local bubble = UIKit.label(text, row, {
		Size = UDim2.new(),
		AnchorPoint = Vector2.new(fromMe and 1 or 0, 0),
		Position = UDim2.fromScale(fromMe and 1 or 0, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundTransparency = 0,
		BackgroundColor3 = fromMe and UIKit.BLUE or UIKit.PANEL,
		TextSize = 15,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(160, 400) }, bubble)
	round(bubble, 10)
	UIKit.pad(bubble, 8)
	task.defer(function()
		thread.list.CanvasPosition = Vector2.new(0, thread.list.AbsoluteCanvasSize.Y)
	end)
end

local function threadFor(contact)
	local thread = threads[contact]
	if thread then
		return thread
	end
	local asks = Config.Contacts[contact].Asks
	local page = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, threadHolder)
	local height = #asks * 38
	thread = {
		page = page, unread = 0, count = 0, lastAsk = -100,
		list = UIKit.list(page, { Size = UDim2.new(1, 0, 1, -height - 6), ScrollBarThickness = 4 }),
	}
	threads[contact] = thread
	for i, ask in asks do
		UIKit.button(ask, UIKit.BLUE, page, {
			Size = UDim2.new(1, 0, 0, 34),
			Position = UDim2.new(0, 0, 1, -height + (i - 1) * 38),
			TextSize = 15,
		}).Activated:Connect(function()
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

local showChat

local function only(app) -- nil = contacts
	for _, other in apps do
		other.page.Visible = other == app
		other.button.BackgroundColor3 = other == app and UIKit.BLUE or UIKit.PANEL
	end
end

local function showContacts()
	only(nil)
	title.Text = "Contacts"
	openContact = nil
	chatPage.Visible = false
	contactsPage.Visible = true
	UIKit.clear(contactList)
	local known = string.split(player:GetAttribute("Contacts") or "", ",")
	local shown = 0
	for i, contact in known do
		local info = Config.Contacts[contact]
		if info then
			shown += 1
			local unread = threads[contact] and threads[contact].unread or 0
			local button = UIKit.button(unread > 0 and (info.Name .. "  (" .. unread .. ")") or info.Name, UIKit.PANEL, contactList, {
				Size = UDim2.new(1, -4, 0, 44),
				TextSize = 17,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = i,
			})
			make("UIPadding", { PaddingLeft = UDim.new(0, 12) }, button)
			button.Activated:Connect(function()
				showChat(contact)
			end)
		end
	end
	noContacts.Visible = shown == 0
end

function showChat(contact)
	only(nil)
	openContact = contact
	title.Text = Config.Contacts[contact].Name
	contactsPage.Visible = false
	chatPage.Visible = true
	local current = threadFor(contact)
	for _, thread in threads do
		thread.page.Visible = thread == current
	end
	current.unread = 0
	refreshPhoneButton()
end

local function togglePhone()
	if player:GetAttribute("NoPhone") then
		phone.Visible = false
		Messages.popup("They took your phone.")
		return
	end
	phone.Visible = not phone.Visible
	if phone.Visible then
		showContacts()
	end
end

local App = {}

local function tab(text, order)
	return UIKit.button(text, UIKit.PANEL, tabs, { Size = UDim2.new(1 / 3, -4, 1, 0), LayoutOrder = order, TextSize = 13 })
end
tab("Contacts", 0).Activated:Connect(showContacts)

-- Adds a page to the phone. onShow runs each time it's opened. Returns { page, button, title }.
function App.app(name, onShow)
	local app = { page = page(), button = tab(name, #apps + 1) }
	app.page.Visible = false
	table.insert(apps, app)
	function app.title(text)
		if app.page.Visible then
			title.Text = text
		end
	end
	function app.show()
		if player:GetAttribute("NoPhone") then
			return
		end
		phone.Visible = true
		openContact = nil
		chatPage.Visible, contactsPage.Visible = false, false
		only(app)
		onShow()
	end
	app.button.Activated:Connect(app.show)
	return app
end

phoneButton.Activated:Connect(togglePhone)
local function taken()
	local gone = player:GetAttribute("NoPhone") == true
	phoneButton.Visible = not gone
	if gone then
		phone.Visible = false
	end
end
player:GetAttributeChangedSignal("NoPhone"):Connect(taken)
taken()
backButton.Activated:Connect(showContacts)
player:GetAttributeChangedSignal("Contacts"):Connect(function()
	if contactsPage.Visible then
		showContacts()
	end
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if not typing and input.KeyCode == Enum.KeyCode.P then
		togglePhone()
	end
end)

Remotes:WaitForChild("PhoneMessage").OnClientEvent:Connect(function(contact, text)
	local info = Config.Contacts[contact]
	if not info then
		return
	end
	local thread = threadFor(contact)
	addMessage(thread, false, text)
	if not (phone.Visible and openContact == contact) then
		thread.unread += 1
		refreshPhoneButton()
		Messages.popup(info.Name .. ": " .. text)
		if contactsPage.Visible then
			showContacts()
		end
	end
end)

-- The time on the lock bar
task.spawn(function()
	while true do
		if phone.Visible then
			local minutes = math.floor(Lighting.ClockTime * 60)
			clock.Text = ("%d:%02d"):format((math.floor(minutes / 60) + 11) % 12 + 1, minutes % 60)
		end
		task.wait(0.5)
	end
end)

-- Waypoints: small markers only you can see, with how far away they are.
-- There's one per name, so the dealer and your body can both be marked.
local waypoints = {}

local function clearWaypoint(label)
	if waypoints[label] then
		waypoints[label].marker:Destroy()
		waypoints[label] = nil
	end
end

Remotes:WaitForChild("Waypoint").OnClientEvent:Connect(function(position, label, seconds)
	label = label or "Black Market"
	clearWaypoint(label)
	if typeof(position) ~= "Vector3" then
		return -- nil means "clear it" (the dealer moved)
	end
	local marker = make("Part", {
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Transparency = 1,
		Size = Vector3.new(1, 1, 1),
		Position = position + Vector3.new(0, 5, 0),
	}, workspace)
	local billboard = make("BillboardGui", {
		Name = "Gui",
		Size = UDim2.fromOffset(160, 44),
		AlwaysOnTop = true,
		LightInfluence = 0,
	}, marker)
	UIKit.round(make("Frame", {
		Size = UDim2.fromOffset(7, 7),
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0),
		Rotation = 45,
		BackgroundColor3 = UIKit.WHITE,
		BorderSizePixel = 0,
	}, billboard), 1)
	local text = UIKit.label(label, billboard, {
		Size = UDim2.new(1, 0, 1, -12),
		Position = UDim2.fromOffset(0, 12),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		Font = Enum.Font.BuilderSansBold,
		TextSize = 14,
	})
	make("UIStroke", { Color = Color3.new(), Thickness = 1, Transparency = 0.5 }, text)
	local entry = { marker = marker, text = text, position = position }
	waypoints[label] = entry
	if type(seconds) == "number" then
		task.delay(seconds, function()
			if waypoints[label] == entry then
				clearWaypoint(label)
			end
		end)
	end
end)

RunService.Heartbeat:Connect(function()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local inside = player:GetAttribute("Inside") ~= nil -- rooms sit under the map, so distances would be nonsense
	for label, waypoint in waypoints do
		waypoint.marker.Gui.Enabled = not inside
		if inside then
			continue
		end
		local distance = (root.Position - waypoint.position).Magnitude
		if distance <= Config.WaypointArriveDistance then
			clearWaypoint(label)
		else
			waypoint.text.Text = label .. "\n" .. math.floor(distance) .. " ft"
		end
	end
end)

return App
