--[[
	Gigs: Night Shift, the site in the Underground browser (Client.Apps) where crews post one-off work
	(Server.Gigs decides everything). Shows what's up, who's paying, and the gig you're on.
	Apps draws the browser; this fills the page: Phone.sites["Night Shift"](screen, back).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local G = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Gigs"))
local T = require(ReplicatedStorage.Shared:WaitForChild("Tips"))
local Phone = require(script.Parent.Phone)
local UIKit = require(script.Parent.UIKit)

local make, round, label, money = UIKit.make, UIKit.round, UIKit.label, UIKit.money
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Gigs")
local tipRemote = ReplicatedStorage.Remotes:WaitForChild("Tips")

local ONION, TOOL = Color3.fromRGB(150, 92, 214), Color3.fromRGB(43, 31, 66)
local PALE = Color3.fromRGB(196, 182, 220)

local state = { list = {} }
local screen, goHome -- the browser's page while Night Shift is open, and how to leave it

local function minutes(seconds)
	return ("%d:%02d"):format(seconds // 60, seconds % 60)
end

local function draw()
	if not screen or not screen.Parent or not screen:IsDescendantOf(game) then
		return
	end
	local old = screen:FindFirstChild("Gigs")
	local y = old and old.CanvasPosition.Y or 0
	UIKit.clear(screen)
	local list = UIKit.list(screen, { ScrollBarThickness = 3, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 6) })
	list.Name = "Gigs"
	task.defer(function()
		list.CanvasPosition = Vector2.new(0, y)
	end)
	local order = 0
	local function text(words, props)
		order += 1
		local made = label(words, list, { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 14, TextColor3 = PALE, LayoutOrder = order })
		for key, value in props or {} do
			made[key] = value
		end
		return made
	end
	text("Night Shift", { FontFace = UIKit.BOLD, TextSize = 22, TextColor3 = UIKit.WHITE })
	text("Work nobody posts on the wall. Paid in cash, no names.")
	local doing = state.doing
	if doing then
		order += 1
		local card = round(make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(70, 34, 40), LayoutOrder = order }, list), 10)
		UIKit.pad(card, 10)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, card)
		local def = G.Kinds[doing.k]
		label("You're on it: " .. def.Name .. (doing.b and ", " .. doing.b or ""), card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, FontFace = UIKit.BOLD, TextSize = 16, LayoutOrder = 1 })
		label(def.Does, card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 13, TextColor3 = PALE, LayoutOrder = 2 })
		local bits = { money(doing.p) .. " from " .. doing.c }
		if doing.done and doing.need then
			table.insert(bits, minutes(doing.done) .. " of " .. minutes(doing.need))
		end
		if doing.left then
			table.insert(bits, minutes(doing.left) .. " left")
		end
		label(table.concat(bits, "   "), card, { Size = UDim2.new(1, 0, 0, 18), TextSize = 14, LayoutOrder = 3 })
		round(UIKit.button("Drop it", Color3.fromRGB(110, 44, 52), card, { Size = UDim2.new(1, 0, 0, 30), TextSize = 14, LayoutOrder = 4 }), 8).Activated:Connect(function()
			remote:FireServer("drop", "")
		end)
	end
	if #state.list == 0 then
		text("Nothing posted right now. Check back later.", { TextColor3 = UIKit.GREY })
	end
	for _, gig in state.list do
		order += 1
		local def = G.Kinds[gig.k]
		local card = round(make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = TOOL, LayoutOrder = order }, list), 10)
		UIKit.pad(card, 10)
		make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, card)
		local top = make("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 1 }, card)
		label(def.Name .. (gig.b and ", " .. gig.b or ""), top, { Size = UDim2.new(1, -80, 1, 0), FontFace = UIKit.BOLD, TextSize = 16, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
		label(money(gig.p), top, { Size = UDim2.new(0, 80, 1, 0), Position = UDim2.new(1, -80, 0, 0), FontFace = UIKit.BOLD, TextSize = 16, TextColor3 = UIKit.MONEY, TextXAlignment = Enum.TextXAlignment.Right })
		label(def.Does, card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 13, TextColor3 = PALE, LayoutOrder = 2 })
		label(("Posted by %s. Up for %s more."):format(gig.c, minutes(gig.left)), card, { Size = UDim2.new(1, 0, 0, 16), TextSize = 12, TextColor3 = Color3.fromRGB(150, 128, 190), LayoutOrder = 3 })
		if gig.mine then
			label("Your crew's.", card, { Size = UDim2.new(1, 0, 0, 16), TextSize = 13, TextColor3 = UIKit.GREY, LayoutOrder = 4 })
		elseif not doing then
			round(UIKit.button("Take it", Color3.fromRGB(98, 54, 158), card, { Size = UDim2.new(1, 0, 0, 30), TextSize = 14, LayoutOrder = 4 }), 8).Activated:Connect(function()
				remote:FireServer("take", gig.id)
			end)
		end
	end
	-- crews that have seen you work for them (Orgs.trial): enough and their Kingpin may bring you in
	if state.trial then
		text("Who's watching you", { FontFace = UIKit.BOLD, TextSize = 18, TextColor3 = UIKit.WHITE })
		for _, crew in state.trial do
			text(("%s: %s of work. %s"):format(crew.n, money(crew.m), crew.m >= crew.t and "They know your name." or "Keep it up and they'll notice."))
		end
	end
	-- what you know about crews, and who here would pay for it (Server.Tips)
	local tips = state.tips
	if tips and #tips.list > 0 then
		text("What you know", { FontFace = UIKit.BOLD, TextSize = 18, TextColor3 = UIKit.WHITE })
		text("Word on a crew, for another crew. They never hear who sold it.")
		for _, tip in tips.list do
			order += 1
			local def = T.Kinds[tip.k]
			local card = round(make("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Color3.fromRGB(34, 40, 58), LayoutOrder = order }, list), 10)
			UIKit.pad(card, 10)
			make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }, card)
			local top = make("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundTransparency = 1, LayoutOrder = 1 }, card)
			label(def.Name .. ", " .. tip.c, top, { Size = UDim2.new(1, -70, 1, 0), FontFace = UIKit.BOLD, TextSize = 15, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
			label(money(def.Price), top, { Size = UDim2.new(0, 70, 1, 0), Position = UDim2.new(1, -70, 0, 0), FontFace = UIKit.BOLD, TextSize = 15, TextColor3 = UIKit.MONEY, TextXAlignment = Enum.TextXAlignment.Right })
			label(tip.t, card, { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 13, TextColor3 = PALE, LayoutOrder = 2 })
			local bits = { "Good for " .. minutes(tip.left) }
			if #tip.out > 0 then
				table.insert(bits, "waiting on " .. table.concat(tip.out, ", "))
			end
			label(table.concat(bits, ", ") .. ".", card, { Size = UDim2.new(1, 0, 0, 16), TextSize = 12, TextColor3 = Color3.fromRGB(140, 150, 190), LayoutOrder = 3 })
			local any = false
			for i, crew in tips.crews do
				if crew.id ~= tip.o and not tip.sold[crew.id] and not table.find(tip.out, crew.n) then
					any = true
					round(UIKit.button("Sell to " .. crew.n, Color3.fromRGB(52, 70, 120), card, { Size = UDim2.new(1, 0, 0, 30), TextSize = 14, LayoutOrder = 3 + i }), 8).Activated:Connect(function()
						tipRemote:FireServer("sell", tip.id, crew.id)
					end)
				end
			end
			if not any and #tip.out == 0 then
				label("No crew around to sell it to right now.", card, { Size = UDim2.new(1, 0, 0, 16), TextSize = 13, TextColor3 = UIKit.GREY, LayoutOrder = 4 })
			end
		end
	end
	order += 1
	local back = round(UIKit.button("Go back", Color3.fromRGB(70, 46, 110), list, { Size = UDim2.new(1, -6, 0, 32), TextSize = 14, LayoutOrder = order }), 8)
	back.Activated:Connect(function()
		if goHome then
			goHome()
		end
	end)
end

Phone.sites = Phone.sites or {}
Phone.sites["Night Shift"] = function(page, home)
	screen, goHome = page, home
	remote:FireServer("get", "")
	draw()
end
Phone.sites.leave = function() -- the browser went somewhere else
	screen = nil
end

remote.OnClientEvent:Connect(function(view)
	state = view
	draw()
end)

-- the clocks on the page count down while you look
task.spawn(function()
	while true do
		task.wait(5)
		if screen and screen.Parent then
			remote:FireServer("get", "")
		end
	end
end)

return {}
