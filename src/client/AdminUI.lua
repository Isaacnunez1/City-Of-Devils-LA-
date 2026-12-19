--[[
	AdminUI: the moderator panel (only admins get the button).
	Players: kick, ban, freeze, see their money ledger.
	Log: bans, kicks, flags, deaths, loot.
	Feedback: what players sent with the Feedback button.
	Items: give yourself (or somebody else here) anything in the game. Pick how many, then press it.
	Go to: jump to a place (Beto, Lefty, the ER, each district).
	F2 opens it too, and while jail has your phone there's a small Admin button.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Items = require(ReplicatedStorage:WaitForChild("Shared").Items)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Threads = require(ReplicatedStorage.Shared.Threads)
local UIKit = require(script.Parent.UIKit)
local Icons = require(script.Parent.Icons)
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

	for i, name in { "Players", "Log", "Feedback", "Items", "Go to" } do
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

	-- Items page: what kind of thing along the top, then everything there is, with its picture
	local page = pages.Items
	local count, kindShown, who = 1, "Redline", player.UserId
	local sets, order = {}, { "Redline", "Machines", "Guns", "Supplies", "Food", "Home", "Clothes", "Cars" }
	for _, name in order do
		sets[name] = {}
	end
	for kind, def in Items do
		local set = def.Kind == "Weapon" and "Guns" or def.Kind == "Machine" and (def.Decor and "Home" or "Machines") or def.Use and (def.Use.Food or def.Use.Water) and "Food"
			or (def.MagFor or def.Gun) and "Guns" or (kind == "Can" or kind == "Drum" or kind == "Pods" or kind == "Resin" or kind == "Raw" or kind == "Blend" or kind == "EmptyCan" or kind == "EmptyDrum") and "Redline" or "Supplies"
		if def.Kind ~= "Fixture" and kind ~= "Pack" then
			table.insert(sets[set], { kind, def.Name })
		end
	end
	for id, item in Threads.Items do
		if not item.Duty and item.Slot ~= "Hair" then
			table.insert(sets.Clothes, { "Thread:" .. id, item.Name, item })
		end
	end
	for kind, def in Motors.Kinds do
		if not def.Police then
			table.insert(sets.Cars, { "Car:" .. kind, def.Name .. " (" .. def.Plain .. ")" })
		end
	end
	table.insert(sets.Cars, { "Car:BoxFull", "Box truck full of drums" })
	for _, set in sets do
		table.sort(set, function(a, b)
			return a[2] < b[2]
		end)
	end
	local picks = UIKit.make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1 }, page)
	UIKit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder }, picks)
	local line = UIKit.make("Frame", { Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 36), BackgroundTransparency = 1 }, page)
	local wall = UIKit.grid(page, { Size = UDim2.new(1, 0, 1, -72), Position = UDim2.fromOffset(0, 72) })
	local search = UIKit.round(UIKit.make("TextBox", {
		Size = UDim2.fromOffset(190, 28), BackgroundColor3 = UIKit.PANEL, TextColor3 = UIKit.WHITE, PlaceholderText = "Find something", PlaceholderColor3 = UIKit.GREY,
		FontFace = UIKit.REGULAR, TextSize = 14, Text = "", ClearTextOnFocus = false,
	}, line), 5)
	local forWho = UIKit.button("", UIKit.PANEL, line, { Size = UDim2.fromOffset(210, 28), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), TextSize = 14 })
	local setButtons, countButtons = {}, {}
	local function drawItems()
		for name, button in setButtons do
			button.BackgroundColor3 = name == kindShown and search.Text == "" and UIKit.BLUE or UIKit.PANEL
		end
		for n, button in countButtons do
			button.BackgroundColor3 = n == count and UIKit.BLUE or UIKit.PANEL
		end
		local target = Players:GetPlayerByUserId(who) or player
		who = target.UserId
		forWho.Text = "For: " .. (target == player and "you" or target.DisplayName)
		UIKit.clear(wall)
		local words, n = search.Text:lower(), 0
		for _, name in order do
			for _, thing in (words ~= "" or name == kindShown) and sets[name] or {} do
				if words == "" or thing[2]:lower():find(words, 1, true) then
					n += 1
					local picture = UIKit.tile(wall, n, thing[2], false, nil, function()
						AdminAction:FireServer("give", who, thing[1], count)
					end)
					if thing[3] then
						require(script.Parent.Stock).photo(picture, thing[3])
					elseif thing[1]:sub(1, 4) == "Car:" then
						UIKit.icon("car", picture, { Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
					else
						Icons.show(thing[1], picture, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4) })
					end
				end
			end
		end
	end
	for i, name in order do
		setButtons[name] = UIKit.button(name, UIKit.PANEL, picks, { Size = UDim2.fromOffset(86, 28), LayoutOrder = i, TextSize = 14 })
		setButtons[name].Activated:Connect(function()
			kindShown, search.Text = name, ""
			drawItems()
		end)
	end
	for i, n in { 1, 5, 20 } do
		countButtons[n] = UIKit.button("x" .. n, UIKit.PANEL, line, { Size = UDim2.fromOffset(48, 28), Position = UDim2.fromOffset(200 + (i - 1) * 54, 0), TextSize = 14 })
		countButtons[n].Activated:Connect(function()
			count = n
			drawItems()
		end)
	end
	forWho.Activated:Connect(function() -- the next player in this server
		local all = Players:GetPlayers()
		local at = table.find(all, Players:GetPlayerByUserId(who)) or 0
		who = all[at % #all + 1].UserId
		drawItems()
	end)
	search:GetPropertyChangedSignal("Text"):Connect(function()
		task.defer(drawItems)
	end)
	tabs.Items.Activated:Connect(drawItems)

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
