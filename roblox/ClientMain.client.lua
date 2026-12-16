--[[
	ClientMain  (a LocalScript inside StarterPlayer > StarterPlayerScripts)

	Runs on each player's own device. It only:
	  - shows the server's messages as pop-up notifications
	  - tells the server where you aimed when you click with a gun
	  - draws the phone (P key or the Phone button) and the waypoint marker
	It never touches money, health or the dealer's location: the server does that.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local mouse = player:GetMouse()
local shootEvent = ReplicatedStorage:WaitForChild("Shoot")
local notifyEvent = ReplicatedStorage:WaitForChild("Notify")
local phoneAskEvent = ReplicatedStorage:WaitForChild("PhoneAsk")
local phoneMessageEvent = ReplicatedStorage:WaitForChild("PhoneMessage")
local waypointEvent = ReplicatedStorage:WaitForChild("Waypoint")

local ARRIVE_DISTANCE = 15 -- the waypoint disappears this close to the dealer

local function popup(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "City Of Devils (LA)",
			Text = text,
			Duration = 3,
		})
	end)
end

notifyEvent.OnClientEvent:Connect(popup)

-- Guns ---------------------------------------------------------------------
local hooked = setmetatable({}, { __mode = "k" })

local function hookTool(tool)
	if hooked[tool] or not tool:IsA("Tool") or not tool:GetAttribute("IsGun") then
		return
	end
	hooked[tool] = true
	tool.Activated:Connect(function()
		shootEvent:FireServer(mouse.Hit.Position)
	end)
end

-- A tool moves into your character when you equip it.
local function onCharacter(character)
	for _, child in character:GetChildren() do
		hookTool(child)
	end
	character.ChildAdded:Connect(hookTool)
end

if player.Character then
	onCharacter(player.Character)
end
player.CharacterAdded:Connect(onCharacter)

-- Phone UI -----------------------------------------------------------------
local WHITE = Color3.new(1, 1, 1)
local DARK = Color3.fromRGB(15, 15, 18)
local PANEL = Color3.fromRGB(35, 35, 40)
local RED = Color3.fromRGB(220, 50, 50)
local BLUE = Color3.fromRGB(40, 110, 220)

local function make(className, props, parent)
	local object = Instance.new(className)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

local function round(object)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, object)
end

local gui = make("ScreenGui", { Name = "PhoneGui", ResetOnSpawn = false }, player:WaitForChild("PlayerGui"))

local phoneButton = make("TextButton", {
	Size = UDim2.fromOffset(120, 40),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -16),
	BackgroundColor3 = DARK,
	TextColor3 = WHITE,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	Text = "Phone [P]",
}, gui)
round(phoneButton)

local phone = make("Frame", {
	Size = UDim2.fromOffset(260, 400),
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -64),
	BackgroundColor3 = DARK,
	Visible = false,
}, gui)
round(phone)

local title = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 40),
	BackgroundTransparency = 1,
	TextColor3 = WHITE,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Text = "Contacts",
}, phone)

local function page()
	return make("Frame", {
		Size = UDim2.new(1, -20, 1, -50),
		Position = UDim2.fromOffset(10, 42),
		BackgroundTransparency = 1,
	}, phone)
end

-- Contacts page
local contactsPage = page()
local noContacts = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 60),
	BackgroundTransparency = 1,
	TextColor3 = Color3.fromRGB(150, 150, 150),
	Font = Enum.Font.Gotham,
	TextSize = 14,
	TextWrapped = true,
	Text = "No contacts yet. Find people in the city.",
}, contactsPage)
local dealerContact = make("TextButton", {
	Size = UDim2.new(1, 0, 0, 44),
	BackgroundColor3 = PANEL,
	TextColor3 = RED,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	Text = "Black Market",
	Visible = false,
}, contactsPage)
round(dealerContact)

-- Chat page
local chatPage = page()
chatPage.Visible = false
local backButton = make("TextButton", {
	Size = UDim2.fromOffset(70, 28),
	BackgroundColor3 = PANEL,
	TextColor3 = WHITE,
	Font = Enum.Font.Gotham,
	TextSize = 14,
	Text = "< Back",
}, chatPage)
round(backButton)

local messages = make("ScrollingFrame", {
	Size = UDim2.new(1, 0, 1, -90),
	Position = UDim2.fromOffset(0, 34),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 4,
	CanvasSize = UDim2.new(),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, chatPage)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, messages)

local askButton = make("TextButton", {
	Size = UDim2.new(1, 0, 0, 44),
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	BackgroundColor3 = BLUE,
	TextColor3 = WHITE,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	Text = "Send: \"Where you stay at?\"",
}, chatPage)
round(askButton)

local messageCount = 0
local unread = 0

local function refreshPhoneButton()
	phoneButton.Text = unread > 0 and ("Phone [P] (" .. unread .. ")") or "Phone [P]"
end

local function addMessage(fromMe, text)
	messageCount += 1
	local bubble = make("TextLabel", {
		Size = UDim2.new(0.9, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = fromMe and BLUE or PANEL,
		TextColor3 = WHITE,
		Font = Enum.Font.Gotham,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = (fromMe and "You: " or "Black Market: ") .. text,
		LayoutOrder = messageCount,
	}, messages)
	round(bubble)
	make("UIPadding", {
		PaddingTop = UDim.new(0, 6),
		PaddingBottom = UDim.new(0, 6),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
	}, bubble)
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
	if os.clock() - lastAsk < 8 then
		popup("Give him a second to reply.")
		return
	end
	lastAsk = os.clock()
	addMessage(true, "Where you stay at?")
	phoneAskEvent:FireServer("BlackMarket")
end)

phoneMessageEvent.OnClientEvent:Connect(function(_, text)
	addMessage(false, text)
	if not (phone.Visible and chatPage.Visible) then
		unread += 1
		refreshPhoneButton()
		popup("New text from Black Market")
	end
end)

-- Waypoint -----------------------------------------------------------------
-- A marker you can see through walls, with the distance. It is only on your screen.
local waypoint = nil

local function clearWaypoint()
	if waypoint then
		waypoint.marker:Destroy()
		waypoint = nil
	end
end

waypointEvent.OnClientEvent:Connect(function(position, label)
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
	local text = make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		TextColor3 = RED,
		TextStrokeTransparency = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 16,
		Text = label,
	}, billboard)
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
	if distance <= ARRIVE_DISTANCE then
		clearWaypoint()
		popup("You're here.")
	else
		waypoint.text.Text = waypoint.label .. "\n" .. math.floor(distance) .. " studs"
	end
end)
