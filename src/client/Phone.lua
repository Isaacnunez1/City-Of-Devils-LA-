--[[
	Phone: P key (or the Phone button). Contacts, texting the Black Market
	dealer, and the waypoint marker he sends you.
]]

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

local phoneButton = UIKit.barButton("Phone [P]", 1)

local phone = round(make("Frame", {
	Size = UDim2.fromOffset(260, 400),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -64),
	BackgroundColor3 = UIKit.DARK,
	Visible = false,
}, UIKit.gui))
UIKit.screen(phone)
UIKit.edge(phone)

local title = UIKit.label("Contacts", phone, {
	Size = UDim2.new(1, 0, 0, 40),
	TextXAlignment = Enum.TextXAlignment.Center,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
})

local function page()
	return make("Frame", {
		Size = UDim2.new(1, -20, 1, -50),
		Position = UDim2.fromOffset(10, 42),
		BackgroundTransparency = 1,
	}, phone)
end

-- Contacts page
local contactsPage = page()
local noContacts = UIKit.label("No contacts yet. Find people in the city.", contactsPage, {
	Size = UDim2.new(1, 0, 0, 60),
	TextColor3 = UIKit.GREY,
	TextXAlignment = Enum.TextXAlignment.Center,
})
local dealerContact = UIKit.button("Black Market", UIKit.PANEL, contactsPage, {
	Size = UDim2.new(1, 0, 0, 44),
	TextColor3 = UIKit.RED,
	TextSize = 16,
	Visible = false,
})

-- Chat page
local chatPage = page()
chatPage.Visible = false
local backButton = UIKit.button("< Back", UIKit.PANEL, chatPage, { Size = UDim2.fromOffset(70, 28) })
local messages = UIKit.list(chatPage, {
	Size = UDim2.new(1, 0, 1, -90),
	Position = UDim2.fromOffset(0, 34),
	ScrollBarThickness = 4,
})
local askButton = UIKit.button("Send: \"Where you stay at?\"", UIKit.BLUE, chatPage, {
	Size = UDim2.new(1, 0, 0, 44),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	TextSize = 15,
})

local messageCount = 0
local unread = 0

local function refreshPhoneButton()
	phoneButton.Text = unread > 0 and ("Phone [P] (" .. unread .. ")") or "Phone [P]"
end

local function addMessage(fromMe, text)
	messageCount += 1
	local bubble = UIKit.label((fromMe and "You: " or "Black Market: ") .. text, messages, {
		Size = UDim2.new(0.9, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		BackgroundColor3 = fromMe and UIKit.BLUE or UIKit.PANEL,
		LayoutOrder = messageCount,
	})
	round(bubble)
	UIKit.pad(bubble, 7)
	task.defer(function()
		messages.CanvasPosition = Vector2.new(0, messages.AbsoluteCanvasSize.Y)
	end)
end

local function showContacts()
	title.Text = "Contacts"
	chatPage.Visible = false
	contactsPage.Visible = true
	local hasContact = player:GetAttribute("HasDealerContact") == true
	dealerContact.Visible = hasContact
	noContacts.Visible = not hasContact
end

local function showChat()
	title.Text = "Black Market"
	contactsPage.Visible = false
	chatPage.Visible = true
	unread = 0
	refreshPhoneButton()
end

local function togglePhone()
	phone.Visible = not phone.Visible
	if phone.Visible then
		showContacts()
	end
end

phoneButton.Activated:Connect(togglePhone)
dealerContact.Activated:Connect(showChat)
backButton.Activated:Connect(showContacts)
player:GetAttributeChangedSignal("HasDealerContact"):Connect(function()
	if contactsPage.Visible then
		showContacts()
	end
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if not typing and input.KeyCode == Enum.KeyCode.P then
		togglePhone()
	end
end)

local lastAsk = 0
askButton.Activated:Connect(function()
	if os.clock() - lastAsk < Config.TextCooldown then
		Messages.popup("Give him a second to reply.")
		return
	end
	lastAsk = os.clock()
	addMessage(true, "Where you stay at?")
	Remotes:WaitForChild("PhoneAsk"):FireServer("BlackMarket")
end)

Remotes:WaitForChild("PhoneMessage").OnClientEvent:Connect(function(_, text)
	addMessage(false, text)
	if not (phone.Visible and chatPage.Visible) then
		unread += 1
		refreshPhoneButton()
		Messages.popup("New text from Black Market")
	end
end)

-- Waypoint: a marker only you can see, through walls, with the distance.
local waypoint = nil

local function clearWaypoint()
	if waypoint then
		waypoint.marker:Destroy()
		waypoint = nil
	end
end

Remotes:WaitForChild("Waypoint").OnClientEvent:Connect(function(position, label)
	clearWaypoint()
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
		Size = UDim2.fromOffset(160, 50),
		AlwaysOnTop = true,
		LightInfluence = 0,
	}, marker)
	local text = UIKit.label(label, billboard, {
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = UIKit.RED,
		TextStrokeTransparency = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
	})
	waypoint = { marker = marker, text = text, label = label, position = position }
end)

RunService.Heartbeat:Connect(function()
	if not waypoint then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local distance = (root.Position - waypoint.position).Magnitude
	if distance <= Config.WaypointArriveDistance then
		clearWaypoint()
		Messages.popup("You're here.")
	else
		waypoint.text.Text = waypoint.label .. "\n" .. math.floor(distance) .. " studs"
	end
end)

return {}
