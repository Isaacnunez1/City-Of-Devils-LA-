--[[
	AdminUI: the moderator panel (only admins get the button).
	Players: kick, ban, freeze, see their money ledger.
	Log: bans, kicks, flags, deaths, loot.
	Feedback: what players sent with the Feedback button.
	Go to: jump to a place (Beto, Lefty, the ER, each district).
	F2 opens it too, and while jail has your phone there's a small Admin button.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local UIKit = require(script.Parent.UIKit)
local Messages = require(script.Parent.Messages)

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local AdminGet = Remotes:WaitForChild("AdminGet")
local AdminAction = Remotes:WaitForChild("AdminAction")

local built = false
local openPanel -- set by build()

local function timeText(t)
	return os.date("%m/%d %H:%M", t)
end

local function build()
	built = true

	local frame, body, _, title = UIKit.window("Admin panel", 760, 540)

	local tabs = {}
	local pages = {}
	local current = "Players"
	local refresh -- defined below

	local function showTab(name)
		current = name
		for tabName, button in tabs do
			button.BackgroundColor3 = tabName == name and UIKit.BLUE or UIKit.PANEL
			pages[tabName].Visible = tabName == name
		end
	end

	for i, name in { "Players", "Log", "Feedback", "Go to" } do
		local button = UIKit.button(name, UIKit.PANEL, body, {
			Size = UDim2.fromOffset(110, 30),
			Position = UDim2.fromOffset((i - 1) * 116, 0),
		})
		tabs[name] = button
		pages[name] = UIKit.make("Frame", {
			Size = UDim2.new(1, 0, 1, -40),
			Position = UDim2.fromOffset(0, 40),
			BackgroundTransparency = 1,
			Visible = false,
		}, body)
		button.Activated:Connect(function()
			showTab(name)
		end)
	end

	local refreshButton = UIKit.button("Refresh", UIKit.GREEN, body, {
		Size = UDim2.fromOffset(90, 30),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
	})

	-- Players page
	local playerList = UIKit.list(pages.Players, { Size = UDim2.new(1, 0, 1, -44) })
	local unbanBox = UIKit.round(UIKit.make("TextBox", {
		Size = UDim2.new(1, -110, 0, 34),
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = UIKit.PANEL,
		TextColor3 = UIKit.WHITE,
		PlaceholderText = "User ID to unban",
		PlaceholderColor3 = UIKit.GREY,
		FontFace = UIKit.REGULAR,
		TextSize = 14,
		Text = "",
	}, pages.Players))
	local unbanButton = UIKit.button("Unban", UIKit.BLUE, pages.Players, {
		Size = UDim2.fromOffset(100, 34),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.fromScale(1, 1),
	})
	unbanButton.Activated:Connect(function()
		local id = tonumber(unbanBox.Text)
		if id then
			AdminAction:FireServer("unban", id)
			unbanBox.Text = ""
		end
	end)

	local logList = UIKit.list(pages.Log)
	local feedbackList = UIKit.list(pages.Feedback)
	local placeList = UIKit.list(pages["Go to"])
	local placesShown = false
	local function showPlaces()
		if placesShown then
			return
		end
		local ok, names = pcall(function()
			return AdminGet:InvokeServer("places")
		end)
		if not ok or type(names) ~= "table" then
			return
		end
		placesShown = true
		for i, name in names do
			local button = UIKit.button(name, UIKit.PANEL, placeList, {
				Size = UDim2.new(1, -8, 0, 34),
				LayoutOrder = i,
				TextSize = 15,
			})
			button.Activated:Connect(function()
				AdminAction:FireServer("goto", i)
			end)
		end
	end
	tabs["Go to"].Activated:Connect(showPlaces)

	local function textRow(list, text, order, color)
		local label = UIKit.label(text, list, {
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = order,
			TextSize = 13,
			TextColor3 = color or UIKit.WHITE,
		})
		return label
	end

	local function showLedger(entry)
		local ok, ledger = pcall(function()
			return AdminGet:InvokeServer("ledger", entry.UserId)
		end)
		if not ok or type(ledger) ~= "table" then
			return
		end
		showTab("Log")
		title.Text = "Ledger: " .. entry.Name
		UIKit.clear(logList)
		for i = #ledger, 1, -1 do
			local e = ledger[i]
			textRow(logList, ("%s  %s%s  %s   (cash $%d, bank $%d)"):format(
				timeText(e.t), e.a >= 0 and "+" or "-", "$" .. math.abs(e.a), tostring(e.r), e.cash, e.bank
			), #ledger - i + 1)
		end
	end

	local function playerRow(entry, order)
		local line = UIKit.round(UIKit.make("Frame", {
			Size = UDim2.new(1, -8, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundColor3 = UIKit.PANEL,
			LayoutOrder = order,
		}, playerList))
		UIKit.make("UIPadding", { PaddingBottom = UDim.new(0, 8) }, line)
		local tags = {}
		if entry.Watched then
			table.insert(tags, "WATCHED")
		end
		if entry.Protected then
			table.insert(tags, "protected")
		end
		if entry.Frozen then
			table.insert(tags, "frozen")
		end
		UIKit.label(("%s   cash $%d  bank $%d  suspicion %d   %s"):format(
			entry.Name, entry.Cash, entry.Bank, entry.Suspicion, table.concat(tags, " ")
		), line, {
			Size = UDim2.new(1, -12, 0, 24),
			Position = UDim2.fromOffset(8, 2),
			TextColor3 = entry.Watched and UIKit.RED or UIKit.WHITE,
		})
		-- every button, as many to a line as fit
		local actions = UIKit.make("Frame", {
			Size = UDim2.new(1, -12, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Position = UDim2.fromOffset(6, 30),
			BackgroundTransparency = 1,
		}, line)
		UIKit.make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Wraps = true,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}, actions)
		local placed = 0

		local function action(text, color, onClick)
			placed += 1
			local button = UIKit.button(text, color, actions, { Size = UDim2.fromOffset(math.max(78, 22 + text:len() * 7.5), 30), TextSize = 14, LayoutOrder = placed })
			button.Activated:Connect(function()
				onClick(button)
			end)
		end

		action("Kick", UIKit.DARK, function()
			AdminAction:FireServer("kick", entry.UserId)
			task.delay(1, refresh)
		end)
		local armed = false
		action("Ban", UIKit.RED, function(button)
			if not armed then
				armed = true
				button.Text = "Sure?"
				task.delay(3, function()
					armed = false
					button.Text = "Ban"
				end)
				return
			end
			AdminAction:FireServer("ban", entry.UserId)
			task.delay(1, refresh)
		end)
		action(entry.Frozen and "Unfreeze" or "Freeze", UIKit.DARK, function()
			AdminAction:FireServer(entry.Frozen and "unfreeze" or "freeze", entry.UserId)
			task.delay(0.5, refresh)
		end)
		action("Ledger", UIKit.BLUE, function()
			showLedger(entry)
		end)
		-- test tools
		action("Go to", UIKit.BLUE, function()
			AdminAction:FireServer("goplayer", entry.UserId)
		end)
		action("Bring here", UIKit.BLUE, function()
			AdminAction:FireServer("bring", entry.UserId)
		end)
		action("Out of jail", UIKit.BLUE, function()
			AdminAction:FireServer("release", entry.UserId)
		end)
		action("Clear wanted", UIKit.BLUE, function()
			AdminAction:FireServer("unwanted", entry.UserId)
		end)
		action("Fill all bars", UIKit.GREEN, function() -- health, food and water, and up off the ground
			AdminAction:FireServer("heal", entry.UserId)
		end)
		action("+$1,000", UIKit.GREEN, function()
			AdminAction:FireServer("givecash", entry.UserId)
			task.delay(0.5, refresh)
		end)
	end

	local colors = {
		Ban = UIKit.RED,
		Kick = Color3.fromRGB(255, 150, 60),
		Flag = Color3.fromRGB(255, 210, 80),
		Watch = Color3.fromRGB(255, 210, 80),
		Bug = Color3.fromRGB(255, 120, 120),
		Suggestion = Color3.fromRGB(140, 200, 255),
	}

	refresh = function()
		local ok, data = pcall(function()
			return AdminGet:InvokeServer("overview")
		end)
		if not ok or type(data) ~= "table" then
			Messages.popup("Admin panel couldn't load.")
			return
		end
		title.Text = "Admin panel"
		UIKit.clear(playerList)
		for i, entry in data.Players do
			playerRow(entry, i)
		end
		UIKit.clear(logList)
		for i, e in data.Events do
			textRow(logList, ("%s  [%s] %s%s"):format(timeText(e.t), e.kind, e.user and (e.user .. ": ") or "", e.text), i, colors[e.kind])
		end
		if #data.Events == 0 then
			textRow(logList, "Nothing yet.", 1, UIKit.GREY)
		end
		UIKit.clear(feedbackList)
		for i, e in data.Feedback do
			textRow(feedbackList, ("%s  [%s] %s: %s"):format(timeText(e.t), e.kind, e.user, e.text), i, colors[e.kind])
		end
		if #data.Feedback == 0 then
			textRow(feedbackList, "No feedback yet.", 1, UIKit.GREY)
		end
	end

	refreshButton.Activated:Connect(refresh)
	local Phone = require(script.Parent.Phone)
	openPanel = function()
		frame.Visible = true
		refresh()
	end
	Phone.app("Admin", { "shield", Color3.fromRGB(54, 56, 62), 12 }, function()
		Phone.home()
		openPanel()
	end)
	UserInputService.InputBegan:Connect(function(input, typing)
		if not typing and input.KeyCode == Enum.KeyCode.F2 then
			if frame.Visible then
				frame.Visible = false
			else
				openPanel()
			end
		end
	end)
	-- jail takes the phone: admins still need a way in (small, plain, only then)
	local jailButton = UIKit.button("Admin", UIKit.DARK, frame.Parent, {
		Size = UDim2.fromOffset(70, 26),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -10, 0, 10),
		TextSize = 13,
		Visible = false,
	})
	jailButton.Activated:Connect(openPanel)
	local function jailed()
		jailButton.Visible = player:GetAttribute("NoPhone") == true
	end
	player:GetAttributeChangedSignal("NoPhone"):Connect(jailed)
	jailed()
	showTab(current)
end

local function check()
	if not built and player:GetAttribute("IsAdmin") == true then
		build()
	end
end

player:GetAttributeChangedSignal("IsAdmin"):Connect(check)
check()

return {}
