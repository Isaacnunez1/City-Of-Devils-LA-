--[[
	Wallet: the phone app for the coins Silvio sells (Server.Broker). Prices and news come from
	Shared.Coins and the server clock, so the app works them out itself; selling asks the server
	(Remotes.Wallet), which pays what the coins are worth at that moment into your bank.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Coins = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Coins"))
local Phone = require(script.Parent.Phone)
local UIKit = require(script.Parent.UIKit)

local make, round, label, money = UIKit.make, UIKit.round, UIKit.label, UIKit.money
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Wallet")
local player = Players.LocalPlayer

local UP = Color3.fromRGB(104, 190, 92)
local DOWN = Color3.fromRGB(222, 84, 62)
local CARD = Color3.fromRGB(30, 31, 34)

local mine = { Wallet = {}, Left = Coins.Week, Week = Coins.Week, Fee = Coins.Fee }
local said, saidAt = nil, 0
local sure = {} -- [coin id .. share] = time of the first tap: selling takes two

local function clock()
	return workspace:GetServerTimeNow()
end

local function priceText(p)
	return p >= 10 and ("$%.2f"):format(p) or ("$%.3f"):format(p)
end

local function unitsText(n)
	return n >= 100 and ("%d"):format(math.floor(n)) or ("%.2f"):format(n)
end

local function ago(seconds)
	if seconds < 3600 then
		return math.max(math.floor(seconds / 60), 1) .. "m ago"
	end
	return math.floor(seconds / 3600) .. "h ago"
end

local app
app = Phone.app("Wallet", { "diamond", Color3.fromRGB(46, 58, 54), 6, Color3.fromRGB(150, 220, 170) }, function()
	remote:FireServer("get", "", 0)
	app.draw()
end)
app.list = UIKit.list(app.page, { ScrollBarThickness = 3 })

-- A day of prices as thin bars, in the coin's colour.
local function chart(parent, coin, t)
	local holder = make("Frame", { Size = UDim2.new(1, -24, 0, 46), Position = UDim2.fromOffset(12, 58), BackgroundTransparency = 1, ClipsDescendants = true }, parent)
	local points, low, high = {}, math.huge, 0
	local grid = math.floor(t / 1800) * 1800 -- fixed half hours, so the bars don't shuffle on every redraw
	for i = 0, 47 do
		local p = i == 47 and Coins.price(coin.Id, t) or Coins.price(coin.Id, grid - (46 - i) * 1800)
		points[i + 1] = p
		low, high = math.min(low, p), math.max(high, p)
	end
	local span = math.max(high - low, high * 0.02)
	for i, p in points do
		local share = 0.12 + 0.88 * (p - low) / span
		make("Frame", {
			Size = UDim2.new(1 / 48, -1, share, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale((i - 1) / 48, 1),
			BackgroundColor3 = coin.Color, BackgroundTransparency = i == 48 and 0 or 0.45, BorderSizePixel = 0,
		}, holder)
	end
	return points[1]
end

local function sell(coin, share, button, worth)
	local key = coin.Id .. share
	if sure[key] and os.clock() - sure[key] < 3 then
		sure[key] = nil
		remote:FireServer("sell", coin.Id, share)
		return
	end
	sure[key] = os.clock()
	button.Text = "Sure? ~" .. money(worth)
	task.delay(3, function()
		if sure[key] and os.clock() - sure[key] >= 2.9 then
			sure[key] = nil
			app.draw()
		end
	end)
end

function app.draw()
	if not app.page.Visible then
		return
	end
	local list = app.list
	local y = list.CanvasPosition.Y
	UIKit.clear(list)
	local t = clock()
	local total = 0
	for id, units in mine.Wallet do
		total += units * Coins.price(id, t)
	end

	local top = round(make("Frame", { Size = UDim2.new(1, -6, 0, 104), BackgroundColor3 = Color3.fromRGB(24, 40, 36), LayoutOrder = 1 }, list), 14)
	make("UIGradient", { Rotation = 115, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(110, 120, 116)) }, top)
	label("Your coins", top, { Size = UDim2.new(1, -30, 0, 20), Position = UDim2.fromOffset(15, 10), TextSize = 15, TextColor3 = Color3.fromRGB(190, 210, 200) })
	label(money(total), top, { Size = UDim2.new(1, -30, 0, 40), Position = UDim2.fromOffset(15, 30), FontFace = UIKit.BOLD, TextSize = 36 })
	label(("Silvio: %s more this week, %d%% fee"):format(money(mine.Left), math.round(mine.Fee * 100)), top, {
		Size = UDim2.new(1, -30, 0, 18), Position = UDim2.fromOffset(15, 76), TextSize = 13, TextColor3 = Color3.fromRGB(190, 210, 200),
	})
	if said and os.clock() - saidAt < 12 then
		label(said, list, { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, TextSize = 14, TextColor3 = UP })
	end

	for i, coin in Coins.LIST do
		local units = mine.Wallet[coin.Id] or 0
		local price = Coins.price(coin.Id, t)
		local card = round(make("Frame", { Size = UDim2.new(1, -6, 0, units > 0 and 172 or 116), BackgroundColor3 = CARD, LayoutOrder = 2 + i }, list), 10)
		UIKit.edge(card)
		round(make("Frame", { Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(12, 15), BackgroundColor3 = coin.Color }, card), 5)
		label(coin.Name, card, { Size = UDim2.new(1, -40, 0, 22), Position = UDim2.fromOffset(28, 9), FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false })
		label(coin.Id, card, { Size = UDim2.new(1, -40, 0, 18), Position = UDim2.fromOffset(28, 31), TextSize = 13, TextColor3 = UIKit.GREY })
		local day = chart(card, coin, t)
		local change = (price - day) / day * 100
		label(priceText(price), card, { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, 9), TextXAlignment = Enum.TextXAlignment.Right, FontFace = UIKit.BOLD, TextSize = 17, TextWrapped = false })
		label(("%s%.1f%% today"):format(change >= 0 and "+" or "", change), card, {
			Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 31), TextXAlignment = Enum.TextXAlignment.Right, TextSize = 13, TextColor3 = change >= 0 and UP or DOWN, TextWrapped = false,
		})
		if units > 0 then
			local worth = units * price
			label(("You hold %s %s, worth %s"):format(unitsText(units), coin.Id, money(worth)), card, { Size = UDim2.new(1, -24, 0, 18), Position = UDim2.fromOffset(12, 110), TextSize = 14, TextWrapped = false })
			for j, share in { 0.5, 1 } do
				local button = UIKit.button(share == 1 and "Sell all" or "Sell half", Color3.fromRGB(46, 58, 54), card, {
					Size = UDim2.new(0.5, -18, 0, 32), Position = UDim2.new((j - 1) * 0.5, j == 1 and 12 or 6, 0, 132), TextSize = 15,
				})
				button.Activated:Connect(function()
					sell(coin, share, button, worth * share)
				end)
			end
		end
	end

	label("News", list, { Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 10, TextSize = 16, FontFace = UIKit.BOLD })
	local news = Coins.news(t, 18)
	for i, story in news do
		if i > 10 then
			break
		end
		local row = round(make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = CARD, LayoutOrder = 10 + i }, list), 8)
		UIKit.pad(row, 8)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 2) }, row)
		label(story.text, row, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 14, LayoutOrder = 1 })
		label(("%s  %s %s"):format(ago(t - story.t), story.push > 0 and "▲" or "▼", story.id), row, {
			Size = UDim2.new(1, 0, 0, 16), TextSize = 12, LayoutOrder = 2, TextColor3 = story.push > 0 and UP or DOWN,
		})
	end
	if #news == 0 then
		label("Quiet day.", list, { Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 11, TextSize = 14, TextColor3 = UIKit.GREY })
	end
	if #Coins.LIST > 0 and next(mine.Wallet) == nil then
		label("No coins yet. Somebody behind the glass at the check-cashing place in Palmera Plaza can set you up.", list, {
			Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, TextSize = 14, TextColor3 = UIKit.GREY,
		})
	end
	task.defer(function()
		list.CanvasPosition = Vector2.new(0, y)
	end)
end

remote.OnClientEvent:Connect(function(state, message)
	mine = state
	if message then
		said, saidAt = message, os.clock()
	end
	app.draw()
end)

-- Prices move while you watch.
task.spawn(function()
	while true do
		task.wait(5)
		if app.page.Visible and not next(sure) then
			app.draw()
		end
	end
end)

return {}
