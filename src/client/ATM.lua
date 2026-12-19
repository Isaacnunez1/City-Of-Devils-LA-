--[[
	ATM: the cash machine's screen. Deposit, withdraw, the transaction log, and the bank's notice
	about the weekly cash limit at the bottom. It only asks: Server.World decides (Remotes.ATM).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)

local make, label, money = UIKit.make, UIKit.label, UIKit.money
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ATM")
local player = Players.LocalPlayer

local ATM = {}

-- An old machine's screen: dark blue glass, pale green letters, a fixed-width font.
local GLASS = Color3.fromRGB(10, 24, 30)
local INK = Color3.fromRGB(170, 224, 186)
local DIM = Color3.fromRGB(96, 140, 112)
local KEY = Color3.fromRGB(22, 46, 50)
local CODE = Font.new("rbxasset://fonts/families/Inconsolata.json")
local CODE_BOLD = Font.new("rbxasset://fonts/families/Inconsolata.json", Enum.FontWeight.Bold)

local frame, body = UIKit.window("Diablo Savings & Loan", 470, 470, 400)
frame.Name = "ATM"

local glass = UIKit.round(make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = GLASS, ClipsDescendants = true }, body), 6)
make("UIStroke", { Color = Color3.fromRGB(4, 8, 10), Thickness = 3, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, glass)
make("UIGradient", { -- the glass is a little brighter in the middle, like an old tube
	Rotation = 90,
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 0.15) }),
}, glass)

local function text(t, parent, props)
	local l = label(t, parent, { FontFace = CODE, TextColor3 = INK, TextSize = 17 })
	for k, v in props or {} do
		l[k] = v
	end
	return l
end

local function key(t, parent, props, pressed)
	local b = UIKit.button(t, KEY, parent, { FontFace = CODE_BOLD, TextColor3 = INK, TextSize = 18, Size = UDim2.new(1, 0, 0, 44) })
	make("UIStroke", { Color = DIM, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	for k, v in props or {} do
		b[k] = v
	end
	b.Activated:Connect(function()
		pressed()
	end)
	return b
end

-- Top: whose money, how much.
local head = make("Frame", { Size = UDim2.new(1, -24, 0, 54), Position = UDim2.fromOffset(12, 10), BackgroundTransparency = 1 }, glass)
local balance = text("", head, { Size = UDim2.new(1, 0, 0, 26), FontFace = CODE_BOLD, TextSize = 24 })
local pocket = text("", head, { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 28), TextColor3 = DIM, TextSize = 15 })
make("Frame", { Size = UDim2.new(1, -24, 0, 1), Position = UDim2.fromOffset(12, 66), BackgroundColor3 = DIM, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, glass)

-- The middle: one page at a time.
local page = make("Frame", { Size = UDim2.new(1, -24, 1, -190), Position = UDim2.fromOffset(12, 76), BackgroundTransparency = 1 }, glass)
local said = text("", glass, { -- what the machine just did
	Size = UDim2.new(1, -24, 0, 52), Position = UDim2.new(0, 12, 1, -124), TextSize = 15, TextYAlignment = Enum.TextYAlignment.Top,
})

-- Bottom: the bank's notice, small.
local line = make("Frame", { Size = UDim2.new(1, -24, 0, 1), Position = UDim2.new(0, 12, 1, -68), BackgroundColor3 = DIM, BackgroundTransparency = 0.5, BorderSizePixel = 0 }, glass)
local notice = text("", glass, {
	Size = UDim2.new(1, -24, 0, 58), Position = UDim2.new(0, 12, 1, -62), TextSize = 12, TextColor3 = DIM, TextYAlignment = Enum.TextYAlignment.Top,
})

UIKit.onSmall(function(small) -- no room for the small print on a phone: the deposit page says what's left
	line.Visible, notice.Visible = not small, not small
	page.Size = UDim2.new(1, -24, 1, small and -126 or -190)
	said.Position = UDim2.new(0, 12, 1, small and -46 or -124)
end)

local state, shown, at = nil, "Menu", nil

local function ask(what, amount)
	remote:FireServer(what, amount or 0)
end

local pages = {}

-- An amount: quick buttons and a box for any other number.
local function amounts(parent, quick, verb, what, all)
	local grid = make("Frame", { Size = UDim2.new(1, 0, 0, 100), BackgroundTransparency = 1 }, parent)
	make("UIGridLayout", { CellSize = UDim2.new(0.5, -5, 0, 44), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, grid)
	for i, n in quick do
		key(n == 0 and all or money(n), grid, { LayoutOrder = i }, function()
			ask(what, n)
		end)
	end
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 112), BackgroundTransparency = 1 }, parent)
	local box = UIKit.round(make("TextBox", {
		Size = UDim2.new(0.5, -5, 1, 0), BackgroundColor3 = Color3.fromRGB(6, 14, 18), TextColor3 = INK, PlaceholderColor3 = DIM,
		PlaceholderText = "Other amount", Text = "", FontFace = CODE, TextSize = 18, ClearTextOnFocus = true,
	}, row), 4)
	make("UIStroke", { Color = DIM, Transparency = 0.45, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local digits = box.Text:gsub("%D", ""):sub(1, 9)
		if digits ~= box.Text then
			box.Text = digits
		end
	end)
	key(verb, row, { Size = UDim2.new(0.5, -5, 1, 0), Position = UDim2.new(0.5, 5, 0, 0) }, function()
		local n = tonumber(box.Text)
		if n and n > 0 then
			ask(what, n)
			box.Text = ""
		end
	end)
	key("< Back", parent, { Size = UDim2.new(0.5, -5, 0, 38), Position = UDim2.fromOffset(0, 168) }, function()
		ATM.show("Menu")
	end)
end

pages.Menu = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, page)
do
	local list = make("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder }, pages.Menu)
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	key("Deposit", pages.Menu, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 52) }, function() ATM.show("Deposit") end)
	key("Withdraw", pages.Menu, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 52) }, function() ATM.show("Withdraw") end)
	key("Transaction Log", pages.Menu, { LayoutOrder = 3, Size = UDim2.new(1, 0, 0, 52) }, function() ATM.show("Log") end)
end

pages.Deposit = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, page)
amounts(pages.Deposit, { 100, 500, 1000, 0 }, "Deposit", "deposit", "All cash")

pages.Withdraw = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, page)
amounts(pages.Withdraw, { 20, 100, 500, 1000 }, "Withdraw", "withdraw")

pages.Log = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, page)
local logList = UIKit.list(pages.Log, { Size = UDim2.new(1, 0, 1, -46), ScrollBarImageColor3 = DIM })
key("< Back", pages.Log, { Size = UDim2.new(0.5, -5, 0, 38), Position = UDim2.new(0, 0, 1, -38) }, function()
	ATM.show("Menu")
end)

local function drawLog()
	UIKit.clear(logList)
	local log = state and state.Log or {}
	if #log == 0 then
		text("No transactions on this account.", logList, { TextColor3 = DIM })
		return
	end
	for i, e in log do
		local row = make("Frame", { Size = UDim2.new(1, -8, 0, 22), BackgroundTransparency = 1, LayoutOrder = i }, logList)
		text(os.date("%m/%d %H:%M", e.t), row, { Size = UDim2.new(0, 94, 1, 0), TextSize = 14, TextColor3 = DIM, TextWrapped = false })
		text((tostring(e.r):gsub("%$(%d+)", function(d) return money(tonumber(d)) end)):upper(), row, { Size = UDim2.new(1, -244, 1, 0), Position = UDim2.fromOffset(96, 0), TextSize = 14, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
		text((e.d > 0 and "+" or "-") .. money(math.abs(e.d)), row, {
			Size = UDim2.new(0, 72, 1, 0), Position = UDim2.new(1, -146, 0, 0), TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false,
			TextColor3 = e.d > 0 and INK or Color3.fromRGB(220, 140, 120),
		})
		text(money(e.b), row, { Size = UDim2.new(0, 70, 1, 0), Position = UDim2.new(1, -70, 0, 0), TextSize = 14, TextColor3 = DIM, TextXAlignment = Enum.TextXAlignment.Right, TextWrapped = false })
	end
end

local function draw()
	if not state then
		return
	end
	balance.Text = "BALANCE  " .. money(state.Bank)
	pocket.Text = "CASH ON YOU  " .. money(state.Cash) .. (state.Dirty > 0 and ("  (" .. money(state.Dirty) .. " of it dirty)") or "")
	notice.Text = "NOTICE: Under federal reporting rules this machine accepts no more than " .. money(state.Week)
		.. " in unverified cash per account each week. Larger amounts must be made in person with ID. This week: "
		.. money(state.Left) .. " left."
	if shown == "Log" then
		drawLog()
	end
end

function ATM.show(name)
	shown = name
	for n, p in pages do
		p.Visible = n == name
	end
	said.Text = name == "Deposit" and "Clean bills go in first." .. (notice.Visible and "" or state and "  Dirty ones: " .. money(state.Left) .. " left this week." or "") or ""
	draw()
end

remote.OnClientEvent:Connect(function(now, open, message)
	if now == nil and not open then
		frame.Visible = false
		return
	end
	state = now
	if open then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		at = root and root.Position
		frame.Visible = true
		ATM.show("Menu")
		said.Text = "Select a transaction."
	else
		draw()
	end
	if message then
		said.Text = message
	end
end)

-- Walk away and the screen shuts; Escape too.
RunService.Heartbeat:Connect(function()
	if frame.Visible and at then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - at).Magnitude > 9 then
			frame.Visible = false
		end
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Escape and frame.Visible then
		frame.Visible = false
	end
end)

ATM.show("Menu")
return ATM
