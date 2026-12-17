--[[
	Crew: your organization on your phone. Start one or join one, see who's in
	it, the money, promotions. It only shows what the server sent you, and the
	server checks every button again.
	Also puts a small name over your own people when they're close.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UIKit = require(script.Parent.UIKit)
local Phone = require(script.Parent.Phone)

local make = UIKit.make
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local ask = remotes:WaitForChild("OrgDo")
local RANKS = Config.OrgRanks

local view = { invites = {} }
local screen, about = "home", nil -- which page, and who it's about
local app, list
local typed = ""

local function act(what, value)
	ask:FireServer(what, value or "")
end

local function money(amount)
	local text = tostring(math.floor(amount))
	local done
	repeat
		text, done = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
	until done == 0
	return "$" .. text
end

-- Pieces ----------------------------------------------------------------------
local order = 0
local function nextOrder()
	order += 1
	return order
end

local function words(text, props)
	local label = UIKit.label(text, list, {
		Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextSize = 15, LayoutOrder = nextOrder(),
	})
	for key, value in props or {} do
		label[key] = value
	end
	return label
end

local function small(text)
	return words(text, { TextColor3 = UIKit.GREY, TextSize = 14 })
end

-- "Street Fund      $400"
local function line(left, right)
	local row = make("Frame", { Size = UDim2.new(1, -8, 0, 20), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, list)
	UIKit.label(left, row, { TextColor3 = UIKit.GREY, TextSize = 15 })
	UIKit.label(right, row, { TextXAlignment = Enum.TextXAlignment.Right, FontFace = UIKit.BOLD, TextSize = 15 })
end

local function button(text, fn, color)
	local made = UIKit.button(text, color or UIKit.PANEL, list, { Size = UDim2.new(1, -8, 0, 34), TextSize = 15, LayoutOrder = nextOrder() })
	made.Activated:Connect(function()
		fn(made)
	end)
	return made
end

-- For things you can't take back: press it twice.
local function sure(text, fn, color)
	local ready = false
	button(text, function(made)
		if ready then
			fn()
			return
		end
		ready = true
		made.Text = "Sure? Press again"
		task.delay(3, function()
			ready = false
			if made.Parent then
				made.Text = text
			end
		end)
	end, color)
end

-- Two or more small buttons next to each other: { { text, fn, color }, ... }
local function pair(choices)
	local row = make("Frame", { Size = UDim2.new(1, -8, 0, 32), BackgroundTransparency = 1, LayoutOrder = nextOrder() }, list)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	for i, choice in choices do
		UIKit.button(choice[1], choice[3] or UIKit.PANEL, row, {
			Size = UDim2.new(1 / #choices, -4 * (#choices - 1) / #choices, 1, 0), LayoutOrder = i,
		}).Activated:Connect(choice[2])
	end
end

local function amounts(what)
	local choices = {}
	for _, amount in Config.OrgAmounts do
		table.insert(choices, { amount >= 1000 and "$" .. amount / 1000 .. "k" or "$" .. amount, function()
			act(what, tostring(amount))
		end })
	end
	pair(choices)
end

-- Pages -------------------------------------------------------------------------
local draw

local function to(name, who)
	return function()
		screen, about = name, who
		list.CanvasPosition = Vector2.zero
		draw()
	end
end

local pages = {}

local function offers()
	for _, invite in view.invites do
		words(("%s wants you with %s."):format(invite.from, invite.name))
		pair({
			{ "I'm in", function() act("accept", invite.id) end, UIKit.GREEN },
			{ "Nah", function() act("decline", invite.id) end },
		})
	end
end

local function outside()
	offers()
	small("You're on your own. Get with somebody, or start something and put people to work.")
	local box = UIKit.round(make("TextBox", {
		Size = UDim2.new(1, -8, 0, 36), BackgroundColor3 = UIKit.PANEL, TextColor3 = UIKit.WHITE,
		PlaceholderText = "Name it", PlaceholderColor3 = UIKit.GREY, FontFace = UIKit.MEDIUM,
		TextSize = 16, ClearTextOnFocus = false, Text = typed, LayoutOrder = nextOrder(),
	}, list))
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > 20 then
			box.Text = box.Text:sub(1, 20)
		end
		typed = box.Text
	end)
	button("Start it, " .. money(Config.OrgPrice), function()
		act("create", typed)
	end, UIKit.GREEN)
end

function pages.home()
	app.title("Crew")
	-- the banner: who you are, and who's on
	local on = 0
	for _, person in view.people do
		on += person.here and 1 or 0
	end
	local banner = UIKit.round(make("Frame", { Size = UDim2.new(1, -8, 0, 78), BackgroundColor3 = Color3.fromRGB(30, 31, 34), LayoutOrder = nextOrder() }, list), 10)
	UIKit.edge(banner)
	UIKit.round(make("ImageLabel", { Size = UDim2.fromOffset(78, 62), Position = UDim2.fromOffset(8, 8), Image = UIKit.ART.City, ScaleType = Enum.ScaleType.Crop, BackgroundTransparency = 1 }, banner), 7)
	UIKit.label(view.name, banner, { Size = UDim2.new(1, -104, 0, 28), Position = UDim2.fromOffset(96, 12), FontFace = UIKit.BOLD, TextSize = 21, TextWrapped = false, TextTruncate = Enum.TextTruncate.AtEnd })
	UIKit.label(('<font color="#62C05A">●</font> Here now: %d / %d'):format(on, #view.people), banner, { Size = UDim2.new(1, -104, 0, 20), Position = UDim2.fromOffset(96, 42), TextSize = 15, RichText = true })
	if view.vault then
		local vault = UIKit.round(make("Frame", { Size = UDim2.new(1, -8, 0, 44), BackgroundColor3 = Color3.fromRGB(30, 31, 34), LayoutOrder = nextOrder() }, list), 10)
		UIKit.edge(vault)
		UIKit.icon("bank", vault, { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(12, 11) })
		UIKit.label("Vault Balance", vault, { Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromOffset(44, 0), TextSize = 16 })
		UIKit.label(money(view.vault), vault, { Size = UDim2.new(1, -12, 1, 0), FontFace = UIKit.BOLD, TextSize = 21, TextColor3 = UIKit.MONEY, TextXAlignment = Enum.TextXAlignment.Right })
	end
	-- the ladder, yours picked out
	local ladder = UIKit.round(make("Frame", { Size = UDim2.new(1, -8, 0, 40 + #RANKS * 23), BackgroundColor3 = Color3.fromRGB(24, 25, 28), LayoutOrder = nextOrder() }, list), 10)
	UIKit.edge(ladder)
	UIKit.label("Crew Ranks", ladder, { Position = UDim2.fromOffset(12, 8), FontFace = UIKit.BOLD, TextSize = 18 })
	local SIGNS = { "person", "binoculars", "rank1", "rank2", "rank3", "star", "crown" }
	for rank, name in RANKS do
		local row = UIKit.round(make("Frame", { Size = UDim2.new(1, -16, 0, 22), Position = UDim2.fromOffset(8, 34 + (#RANKS - rank) * 23), BackgroundColor3 = rank == view.rank and UIKit.RED or Color3.fromRGB(34, 35, 39) }, ladder), 4)
		UIKit.icon(SIGNS[rank], row, { Size = UDim2.fromOffset(17, 17), Position = UDim2.fromOffset(16, 2), ImageColor3 = rank == 7 and Color3.fromRGB(240, 186, 70) or UIKit.WHITE })
		UIKit.label(name, row, { Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(52, 0), TextSize = 15 })
	end
	line(RANKS[view.rank], view.cut .. "% goes up")
	line("On the street", view.street or "Nobody")
	line("Running things here", view.boss and "You" or view.acting or "Nobody")
	if view.target then
		line("Brought in", money(view.since) .. " of " .. money(view.target))
	else
		line("Brought in", money(view.made))
	end
	if view.fund then
		line("Street Fund here", money(view.fund))
	end
	if view.requests and #view.requests > 0 then
		button("Waiting on you (" .. #view.requests .. ")", to("requests"), UIKit.RED)
	end
	button("People (" .. #view.people .. ")", to("people"))
	button("Money", to("money"))
	if #(view.shops or {}) > 0 then
		local ready = 0
		for _, shop in view.shops do
			ready += shop.d <= 0 and 1 or 0
		end
		button(ready > 0 and "Shops, " .. ready .. " ready" or "Shops (" .. #view.shops .. ")", to("shops"), ready > 0 and UIKit.GREEN or nil)
	end
	button("Call backup", function() act("backup") end)
	if view.canInvite then
		button("Bring somebody in", to("invite"))
	end
	if view.log then
		button("What happened", to("log"))
	end
	if view.rank < 7 then
		sure("Walk away", function() act("leave") end)
	elseif #view.people == 1 then
		sure("Shut it down", function() act("disband") end)
	end
end

function pages.people()
	app.title("People")
	for _, person in view.people do
		local top = view.rank >= 6 and person.r < view.rank and person.u ~= view.uid
		local text = person.n .. (person.here and "  (here)" or "") .. "\n" .. RANKS[person.r]
		if top then
			local made = button(text, to("person", person.u))
			made.Size = UDim2.new(1, -8, 0, 44)
			made.TextXAlignment = Enum.TextXAlignment.Left
			UIKit.make("UIPadding", { PaddingLeft = UDim.new(0, 10) }, made)
		else
			words(text)
		end
	end
end

function pages.person()
	local person
	for _, other in view.people do
		if other.u == about then
			person = other
		end
	end
	if not person or person.r >= view.rank then
		screen = "people"
		return pages.people()
	end
	app.title(person.n)
	line(RANKS[person.r], person.here and "Here" or "Somewhere else")
	line("Brought in", money(person.made or 0))
	local up = person.r + 1
	if up < view.rank then
		button("Make them " .. RANKS[up], function() act("promote", about) end, UIKit.GREEN)
	end
	if person.r > 1 then
		button("Put down to " .. RANKS[person.r - 1], function() act("demote", about) end)
	end
	if person.r >= 3 and person.r < 6 then
		button(person.blocked and "Trust them to run things" or "Don't let them run things", function() act("trust", about) end)
	end
	if view.rank == 7 and person.r == 6 then
		sure("Hand it all over to them", function() act("crown", about) end)
	end
	sure("Put them out", function() act("kick", about) end, UIKit.RED)
end

function pages.requests()
	app.title("Waiting on you")
	if #view.requests == 0 then
		small("Nothing right now.")
	end
	for _, request in view.requests do
		if request.K == "rank" then
			words(("%s brought in %s. Make them %s?"):format(request.N, money(request.M or 0), RANKS[request.A]))
		else
			words(("%s needs %s from the Vault."):format(request.N, money(request.A)))
		end
		pair({
			{ "Approve", function() act("approve", request.Id) end, UIKit.GREEN },
			{ "Deny", function() act("deny", request.Id) end, UIKit.RED },
		})
	end
end

function pages.money()
	app.title("Money")
	if view.vault then
		line("Vault", money(view.vault))
	end
	small("Put in what you're carrying")
	amounts("putin")
	if view.vault then
		small("Take out")
		amounts("takeout")
	elseif view.asked then
		small("You asked for " .. money(view.asked) .. ". Wait on it.")
	else
		small("Ask the top for money")
		amounts("ask")
	end
	if view.fund then
		line("Street Fund here", money(view.fund))
	end
	if view.vault then
		small("Vault to Street Fund")
		amounts("fund")
	end
	if view.boss then
		button(view.useFund and "Street Fund pays: on" or "Street Fund pays: off", function() act("usefund") end, view.useFund and UIKit.GREEN or nil)
		small("Pays Chuy, the dealer and lookouts. It can't go in your pocket.")
	end
	if view.vault then
		line("The cut", view.cut .. "%")
		pair({ { "Less", function() act("cut", "down") end }, { "More", function() act("cut", "up") end } })
		line("New servers start with", money(view.budget))
		pair({ { "Less", function() act("budget", "down") end }, { "More", function() act("budget", "up") end } })
	end
end

function pages.shops()
	app.title("Shops")
	local day = Config.DayLengthMinutes * 60
	for _, shop in view.shops or {} do
		words(shop.n)
		small(shop.o .. ", " .. shop.h .. ". " .. (shop.d <= 0 and "Envelope's ready." or ("Pays in %.1f days."):format(shop.d / day)))
	end
	if #(view.shops or {}) == 0 then
		small("Nobody pays you here.")
	end
end

function pages.invite()
	app.title("Bring in")
	local inside = {}
	for _, person in view.people do
		inside[person.u] = true
	end
	local some = false
	for _, other in Players:GetPlayers() do
		if other ~= Players.LocalPlayer and not inside["u" .. other.UserId] then
			some = true
			button(other.DisplayName, function() act("invite", tostring(other.UserId)) end)
		end
	end
	if not some then
		small("Nobody else is around.")
	end
end

function pages.log()
	app.title("What happened")
	for i = #view.log, 1, -1 do
		local entry = view.log[i]
		local minutes = math.max(math.floor((os.time() - entry.t) / 60), 0)
		local ago = minutes < 60 and minutes .. "m" or minutes < 1440 and math.floor(minutes / 60) .. "h" or math.floor(minutes / 1440) .. "d"
		small(("%s %s  (%s)"):format(entry.w, entry.x, ago))
	end
end

function draw()
	local focus = game:GetService("UserInputService"):GetFocusedTextBox()
	if not app.page.Visible or focus and focus:IsDescendantOf(list) then
		return
	end
	local at = list.CanvasPosition
	order = 0
	UIKit.clear(list)
	if not view.name then
		screen = "home"
		app.title("Crew")
		outside()
	else
		if screen ~= "home" then
			button("Back", to(screen == "person" and "people" or "home"))
		else
			offers()
		end
		if (screen == "requests" or screen == "log") and not view.log then
			screen = "home"
		end
		pages[screen]()
	end
	list.CanvasPosition = at
end

app = Phone.app("Crew", { "people", Color3.fromRGB(164, 40, 38), 6 }, function()
	screen = "home"
	act("look")
	draw()
end)
list = UIKit.list(app.page, { ScrollBarThickness = 3 })

local function badge()
	local waiting = #view.invites + (view.requests and #view.requests or 0)
	app.badge(waiting)
end

-- Your own people have their name over their head, close up.
local tags = {}
local function tagPeople()
	local mine = {}
	for _, person in view.people or {} do
		if person.here and person.u ~= view.uid then
			mine[tonumber(person.u:sub(2))] = person
		end
	end
	for player, tag in tags do
		if not mine[player.UserId] or not tag.Adornee or not tag.Adornee:IsDescendantOf(workspace) then
			tag:Destroy()
			tags[player] = nil
		end
	end
	for id, person in mine do
		local player = Players:GetPlayerByUserId(id)
		local head = player and player.Character and player.Character:FindFirstChild("Head")
		if head and not tags[player] then
			local gui = make("BillboardGui", {
				Size = UDim2.fromOffset(160, 18), StudsOffset = Vector3.new(0, 1.7, 0), MaxDistance = 60, LightInfluence = 0, Adornee = head,
			}, UIKit.gui.Parent)
			make("UIStroke", { Color = Color3.new(), Thickness = 1, Transparency = 0.5 }, UIKit.label(person.n, gui, {
				Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, TextColor3 = Color3.fromRGB(176, 190, 168),
				FontFace = UIKit.BOLD,
			}))
			tags[player] = gui
		end
	end
end
task.spawn(function()
	while true do
		task.wait(1)
		tagPeople()
	end
end)

remotes:WaitForChild("Org").OnClientEvent:Connect(function(new)
	view = new
	badge()
	draw()
end)

return {}
