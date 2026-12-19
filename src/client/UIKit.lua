--[[
	UIKit: small helpers so every screen looks the same: near-black cards, thin grey
	edges, orange-red for what matters. What may be on the game screen: DESIGN.md 12b.
	  * UIKit.stage: the game screen (your body, the item bar). Design it for 1280 x 720,
	    it grows and shrinks with the player's screen.
	  * UIKit.gui: windows that need the mouse.
	The pictures come from tools/art/ui.
]]

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local UIKit = {}

UIKit.WHITE = Color3.fromRGB(242, 239, 233)
UIKit.DARK = Color3.fromRGB(15, 15, 17)
UIKit.PANEL = Color3.fromRGB(34, 35, 38)
UIKit.GREY = Color3.fromRGB(166, 164, 162)
UIKit.LINE = Color3.fromRGB(86, 87, 92)
UIKit.HOT = Color3.fromRGB(255, 78, 48)
UIKit.RED = Color3.fromRGB(156, 38, 32)
UIKit.BLUE = Color3.fromRGB(206, 54, 38) -- the main button colour
UIKit.GREEN = Color3.fromRGB(46, 128, 62)
UIKit.MONEY = Color3.fromRGB(104, 190, 92)

local FAMILY = "rbxasset://fonts/families/RobotoCondensed.json"
UIKit.REGULAR = Font.new(FAMILY)
UIKit.MEDIUM = Font.new(FAMILY, Enum.FontWeight.Medium)
UIKit.BOLD = Font.new(FAMILY, Enum.FontWeight.Bold)
UIKit.SLANT = Font.new(FAMILY, Enum.FontWeight.Heavy, Enum.FontStyle.Italic)

UIKit.ART = {
	Icons = "rbxassetid://126100889504297", Bar = "rbxassetid://128311451106347", City = "rbxassetid://124302719633784",
	Wall = "rbxassetid://82831526147359", Map = "rbxassetid://105954451016947", Cash = "rbxassetid://131120165172509",
}
-- where each icon is on the sheet (column, row)
local ICONS = { clipboard = { 0,0 }, pin = { 1,0 }, pinline = { 2,0 }, camera = { 3,0 }, heart = { 4,0 }, phone = { 5,0 }, feedback = { 6,0 }, chat = { 7,0 }, bell = { 0,1 }, right = { 1,1 }, chevR = { 2,1 }, chevL = { 3,1 }, target = { 4,1 }, warn = { 5,1 }, bank = { 6,1 }, star = { 7,1 }, starline = { 0,2 }, body = { 1,2 }, box = { 2,2 }, x = { 3,2 }, lock = { 4,2 }, send = { 5,2 }, plus = { 6,2 }, minus = { 7,2 }, center = { 0,3 }, search = { 1,3 }, people = { 2,3 }, person = { 3,3 }, crown = { 4,3 }, gear = { 5,3 }, photo = { 6,3 }, clock = { 7,3 }, stopwatch = { 0,4 }, shield = { 1,4 }, map = { 2,4 }, run = { 3,4 }, up = { 4,4 }, pockets = { 5,4 }, hands = { 6,4 }, crouch = { 7,4 }, eye = { 0,5 }, horns = { 1,5 }, rank1 = { 2,5 }, rank2 = { 3,5 }, rank3 = { 4,5 }, binoculars = { 5,5 }, signal = { 6,5 }, battery = { 7,5 }, ticks = { 0,6 }, car = { 1,6 }, house = { 2,6 }, nav = { 3,6 }, diamond = { 4,6 }, note = { 5,6 }, check = { 6,6 }, badge = { 7,6 }, down = { 0,7 }, music = { 1,7 }, calendar = { 2,7 }, gun = { 3,7 }, drop = { 4,7 }, food = { 5,7 }, onion = { 6,7 }, again = { 7,7 } }

function UIKit.make(className, props, parent)
	local object = Instance.new(className)
	for key, value in props do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function UIKit.round(object, radius)
	UIKit.make("UICorner", { CornerRadius = UDim.new(0, radius or 4) }, object)
	return object
end

function UIKit.setIcon(image, name)
	local at = ICONS[name] or ICONS.box
	image.ImageRectOffset = Vector2.new(at[1] * 64, at[2] * 64)
end

-- One of our own drawn icons, in any colour.
function UIKit.icon(name, parent, props)
	local image = UIKit.make("ImageLabel", {
		Name = "Icon", BackgroundTransparency = 1, Image = UIKit.ART.Icons, ImageRectSize = Vector2.new(64, 64), ImageColor3 = UIKit.WHITE, Size = UDim2.fromOffset(22, 22),
	}, parent)
	UIKit.setIcon(image, name)
	for key, value in props or {} do
		image[key] = value
	end
	return image
end

-- A thin outline, so dark panels stand out from the city.
function UIKit.edge(object)
	UIKit.make("UIStroke", {
		Color = UIKit.LINE,
		Transparency = 0.35,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, object)
	return object
end

function UIKit.pad(object, pixels)
	UIKit.make("UIPadding", {
		PaddingTop = UDim.new(0, pixels),
		PaddingBottom = UDim.new(0, pixels),
		PaddingLeft = UDim.new(0, pixels),
		PaddingRight = UDim.new(0, pixels),
	}, object)
	return object
end

function UIKit.button(text, color, parent, props)
	local button = UIKit.make("TextButton", {
		Size = UDim2.fromOffset(120, 36),
		BackgroundColor3 = color or UIKit.PANEL,
		TextColor3 = UIKit.WHITE,
		FontFace = UIKit.BOLD,
		TextSize = 15,
		Text = text,
		AutoButtonColor = true,
	}, parent)
	for key, value in props or {} do
		button[key] = value
	end
	return UIKit.round(button)
end

function UIKit.label(text, parent, props)
	local label = UIKit.make("TextLabel", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		TextColor3 = UIKit.WHITE,
		FontFace = UIKit.REGULAR,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Text = text,
	}, parent)
	for key, value in props or {} do
		label[key] = value
	end
	return label
end

-- The one ScreenGui every screen lives in (stays across respawns).
local gui = UIKit.make("ScreenGui", {
	Name = "CityHUD",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, Players.LocalPlayer:WaitForChild("PlayerGui"))
UIKit.gui = gui

-- The game screen: one sheet of 720 tall that fits whatever the player has.
local hud = UIKit.make("ScreenGui", {
	Name = "CityInfo", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = -1,
}, gui.Parent)
UIKit.hud = hud
UIKit.stage = UIKit.make("Frame", { Name = "Stage", BackgroundTransparency = 1 }, hud)
local stageScale = UIKit.make("UIScale", {}, UIKit.stage)
UIKit.scale = 1
local function fit()
	local size = hud.AbsoluteSize
	if size.X < 50 then
		return
	end
	UIKit.scale = math.clamp(math.min(size.X / 1280, (size.Y + 36) / 720), 0.6, 1.45)
	stageScale.Scale = UIKit.scale
	UIKit.stage.Size = UDim2.fromScale(1 / UIKit.scale, 1 / UIKit.scale)
end
fit()
hud:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

function UIKit.touch()
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end
-- Texts are written for a keyboard: on a touch screen or a controller they say what you really press.
local RUN = { Touch = { "Tap Run to go faster", "tap Run to go faster" }, Gamepad = { "Click the left stick to run", "click the left stick to run" } }
function UIKit.words(text)
	local run = RUN[UserInputService.PreferredInput.Name]
	if not run then
		return text
	end
	text = text:gsub("Hold Shift to run", run[1]):gsub("hold Shift to run", run[2]):gsub(" %(%u%)", "")
	if UIKit.touch() then
		text = text:gsub("^P %(or the phone in the corner%) takes it out", "Tap the phone in the corner to take it out")
			:gsub("press their number to use them", "tap them to use them"):gsub("Right click to aim", "Hold Aim to aim")
			:gsub("Hold E on", "Hold the button on"):gsub("G shows your pockets", "The G slot opens your pockets")
	end
	return text
end
-- Runs now, and again whenever they pick up a controller or touch the screen.
function UIKit.onInput(fn)
	fn(UIKit.touch())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		fn(UIKit.touch())
	end)
end

-- A phone held sideways. onSmall: runs now, and again when that changes.
function UIKit.small()
	return UIKit.touch() and gui.AbsoluteSize.Y > 50 and gui.AbsoluteSize.Y < 430
end
function UIKit.onSmall(fn)
	local was
	local function check()
		if UIKit.small() ~= was then
			was = UIKit.small()
			fn(was)
		end
	end
	check()
	UIKit.onInput(check)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(check)
end

-- Keeps a window inside the screen, and a fair size on a big one. short = how tall it is on a phone:
-- what scrolls shows fewer lines, but big enough to read and tap.
function UIKit.fitted(frame, width, tall, short)
	local scale = UIKit.make("UIScale", {}, frame)
	local function size()
		local room = gui.AbsoluteSize
		local height = short and UIKit.small() and short or tall
		if short then
			frame.Size = UDim2.fromOffset(width, height)
		end
		scale.Scale = math.clamp(math.min((room.X - 24) / width, (room.Y - 20) / height, math.max(room.Y / 720, 1)), 0.4, 1.35)
	end
	UIKit.onInput(size)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(size)
	return frame
end

-- A near-black card with a thin edge. hot = orange-red edge.
function UIKit.card(parent, props, hot)
	local card = UIKit.round(UIKit.make("Frame", { BackgroundColor3 = UIKit.DARK, BackgroundTransparency = 0.12, BorderSizePixel = 0 }, parent), 7)
	UIKit.make("UIStroke", { Name = "Edge", Color = hot and UIKit.HOT or UIKit.LINE, Transparency = hot and 0.15 or 0.3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, card)
	for key, value in props or {} do
		card[key] = value
	end
	return card
end



-- Only one of these screens is open at a time: opening one closes the others.
local screens = {}
-- The server keeps people from texting you while one is open (Server.Phone). The phone itself doesn't count.
local told = false
local function tell()
	local open = false
	for _, frame in screens do
		open = open or frame.Visible and frame.Name ~= "PhoneOut"
	end
	if open ~= told then
		told = open
		game:GetService("GuiService").TouchControlsEnabled = not open -- the stick and the jump button sat on top of it
		Players.LocalPlayer:SetAttribute("OnScreen", open or nil)
		game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild("Screen"):FireServer(open)
	end
end
function UIKit.screen(frame)
	table.insert(screens, frame)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		task.defer(tell)
		if frame.Visible then
			for _, other in screens do
				if other ~= frame then
					other.Visible = false
				end
			end
		end
	end)
	return frame
end

-- A centered window with a title and a close button. Returns frame, body, close button, title label.
function UIKit.window(title, width, height, short)
	local frame = UIKit.round(UIKit.make("Frame", {
		Size = UDim2.fromOffset(width, height),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = UIKit.DARK,
		BackgroundTransparency = 0.04,
		Visible = false,
	}, gui), 10)
	UIKit.fitted(frame, width, height, short)
	UIKit.screen(frame)
	UIKit.edge(frame)
	local titleLabel = UIKit.label(title, frame, {
		Size = UDim2.new(1, -60, 0, 40),
		Position = UDim2.fromOffset(14, 0),
		FontFace = UIKit.BOLD,
		TextSize = 21,
	})
	local close = UIKit.button("", UIKit.DARK, frame, {
		Size = UDim2.fromOffset(32, 32),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -6, 0, 4),
	})
	UIKit.edge(close)
	UIKit.icon("x", close, { Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	close.Activated:Connect(function()
		frame.Visible = false
	end)
	local body = UIKit.make("Frame", {
		Size = UDim2.new(1, -24, 1, -52),
		Position = UDim2.fromOffset(12, 42),
		BackgroundTransparency = 1,
	}, frame)
	return frame, body, close, titleLabel
end

-- A scrolling list that grows with its content.
function UIKit.list(parent, props)
	local scroll = UIKit.make("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 5,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, parent)
	for key, value in props or {} do
		scroll[key] = value
	end
	UIKit.make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	return scroll
end

-- A scrolling wall of tiles, and one tile: a picture with its name under it.
function UIKit.grid(parent, props)
	local scroll = UIKit.make("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, parent)
	for key, value in props do
		scroll[key] = value
	end
	UIKit.make("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingBottom = UDim.new(0, 4) }, scroll)
	UIKit.make("UIGridLayout", { CellSize = UDim2.fromOffset(107, 128), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	return scroll
end
function UIKit.tile(grid, order, name, on, color, pressed)
	local button = UIKit.round(UIKit.make("TextButton", { Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = UIKit.PANEL, LayoutOrder = order }, grid), 6)
	UIKit.make("UIStroke", { Color = on and UIKit.HOT or UIKit.LINE, Transparency = on and 0 or 0.6, Thickness = on and 2 or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	local picture = UIKit.round(UIKit.make("Frame", {
		Name = "Picture", BackgroundColor3 = color or Color3.fromRGB(62, 61, 60), Size = UDim2.new(1, -8, 1, -32), Position = UDim2.fromOffset(4, 4), ClipsDescendants = true,
	}, button), 4)
	UIKit.label(name, button, {
		Size = UDim2.new(1, -8, 0, 24), Position = UDim2.new(0, 4, 1, -26), TextSize = 13, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd,
	})
	button.Activated:Connect(pressed)
	return picture
end

function UIKit.clear(container)
	for _, child in container:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

function UIKit.money(n)
	local text, done = tostring(math.floor(n)), 0
	repeat
		text, done = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until done == 0
	return "$" .. text
end

return UIKit
