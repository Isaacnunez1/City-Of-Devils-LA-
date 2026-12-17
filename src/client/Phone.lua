--[[
	Phone: P key (or the Phone button). Contacts, texting the Black Market
	dealer, and the waypoint marker he sends you.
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
		Size = UDim2.new(1, -28, 1, -84),
		Position = UDim2.fromOffset(14, 68),
		BackgroundTransparency = 1,
	}, phone)
end

-- Contacts page
local contactsPage = page()
local noContacts = UIKit.label("No contacts", contactsPage, {
	Size = UDim2.new(1, 0, 0, 60),
	TextColor3 = UIKit.GREY,
	TextYAlignment = Enum.TextYAlignment.Top,
	Position = UDim2.fromOffset(4, 4),
})
local dealerContact = UIKit.button("Black Market", UIKit.PANEL, contactsPage, {
	Size = UDim2.new(1, 0, 0, 44),
	TextSize = 17,
	TextXAlignment = Enum.TextXAlignment.Left,
	Visible = false,
})

make("UIPadding", { PaddingLeft = UDim.new(0, 12) }, dealerContact)

-- Chat page
local chatPage = page()
chatPage.Visible = false
local backButton = UIKit.button("Back", UIKit.PANEL, chatPage, { Size = UDim2.fromOffset(56, 26) })
local messages = UIKit.list(chatPage, {
	Size = UDim2.new(1, 0, 1, -90),
	Position = UDim2.fromOffset(0, 34),
	ScrollBarThickness = 4,
})
local askButton = UIKit.button("Where you stay at?", UIKit.BLUE, chatPage, {
	Size = UDim2.new(1, 0, 0, 44),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	TextSize = 15,
})

local messageCount = 0
local unread = 0

local function refreshPhoneButton()
	phoneButton.Text = unread > 0 and ("Phone  P  (" .. unread .. ")") or "Phone  P"
end

local function addMessage(fromMe, text)
	messageCount += 1
	local row = make("Frame", {
		Size = UDim2.new(1, -6, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		LayoutOrder = messageCount,
	}, messages)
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
		Messages.popup("Black Market: " .. text)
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
	for label, waypoint in waypoints do
		local distance = (root.Position - waypoint.position).Magnitude
		if distance <= Config.WaypointArriveDistance then
			clearWaypoint(label)
		else
			waypoint.text.Text = label .. "\n" .. math.floor(distance) .. " ft"
		end
	end
end)

return {}
