--[[
	Crew: your organization on your phone. Start one or join one, see who's in
	it, the money, promotions. It only shows what the server sent you, and the
	server checks every button again.
	Also puts a small name over your own people when they're close.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Marks = require(ReplicatedStorage.Shared:WaitForChild("Marks"))
local Heists = require(ReplicatedStorage.Shared:WaitForChild("Heists"))
local Gigs = require(ReplicatedStorage.Shared:WaitForChild("Gigs"))
local Tips = require(ReplicatedStorage.Shared:WaitForChild("Tips"))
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

-- Somewhere to type a name. Comes back as it was when the page is drawn again.
local function entry(hint)
	local box = UIKit.round(make("TextBox", {
		Size = UDim2.new(1, -8, 0, 36), BackgroundColor3 = UIKit.PANEL, TextColor3 = UIKit.WHITE,
		PlaceholderText = hint, PlaceholderColor3 = UIKit.GREY, FontFace = UIKit.MEDIUM,
		TextSize = 16, ClearTextOnFocus = false, Text = typed, LayoutOrder = nextOrder(),
	}, list))
	box:GetPropertyChangedSignal("Text"):Connect(function()
		if #box.Text > 20 then
			box.Text = box.Text:sub(1, 20)
		end
		typed = box.Text
	end)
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

local function before() -- the page this one opened from
	return screen == "person" and "people" or screen == "crew" and "others" or "home"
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
	entry("Name it")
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
	local fighting, waiting = 0, #(view.offers or {})
	for _, them in view.ties or {} do
		fighting += (them.s == "war" or them.s == "kos" or them.s == "street") and 1 or 0
	end
	button(waiting > 0 and "Other crews, " .. waiting .. " waiting on you" or fighting > 0 and "Other crews, at war with " .. fighting or "Other crews", to("others"), (waiting > 0 or fighting > 0) and UIKit.RED or nil)
	if #(view.shops or {}) > 0 then
		local ready = 0
		for _, shop in view.shops do
			ready += shop.d <= 0 and 1 or 0
		end
		button(ready > 0 and "Shops, " .. ready .. " ready" or "Shops (" .. #view.shops .. ")", to("shops"), ready > 0 and UIKit.GREEN or nil)
	end
	if view.watch and #view.watch.list > 0 then
		button(("Lookouts, %d of %d blocks"):format(view.watch.on, #view.watch.list), to("watch"), view.watch.unpaid and UIKit.RED or nil)
	end
	button("Call backup", function() act("backup") end)
	if view.canInvite then
		button("Bring somebody in", to("invite"))
	end
	if view.log then
		button("What happened", to("log"))
	end
	if view.heists then
		local plan = view.heists.plan
		button(plan and "Heists, " .. Heists.Jobs[plan.job].Name:lower() .. " is on" or "Heists", to("heists"), plan and UIKit.RED or nil)
	end
	if view.tips then
		button("Word for sale, " .. #view.tips.list, to("word"), UIKit.GREEN)
	end
	if view.gigs then
		local out = #view.gigs.list
		button(out > 0 and "Gigs, " .. out .. " posted" or "Gigs", to("gigs"))
	end
	if view.mark then
		button("Our tag: " .. Marks.Tags[view.mark.t].Word .. ", " .. Marks.Colors[view.mark.c].Name, to("tag"))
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
		elseif request.K == "join" then
			words(("%s isn't with anybody, but put in %s of work for us. Bring them in? Only the Kingpin says yes."):format(request.N, money(request.M or 0)))
		else
			words(("%s needs %s from the Vault."):format(request.N, money(request.A)))
		end
		pair({
			{ "Approve", function() act("approve", request.Id) end, UIKit.GREEN },
			{ "Deny", function() act("deny", request.Id) end, UIKit.RED },
		})
	end
end

-- Other organizations: who you're at war with, who's with you, and the deals.
local STATE = { street = "War, here only", war = "War", kos = "On sight", peace = "Peace", ally = "With you" }
local HOT = Color3.fromRGB(214, 84, 66)
local COLOR = { street = HOT, war = HOT, kos = HOT, ally = Color3.fromRGB(112, 176, 112) }

local function dealWords(deal)
	if deal.K == "ally" then
		return deal.N .. " wants to work with you. Their people leave yours alone, and come when you call."
	elseif deal.P > 0 then
		return ("%s wants it over. They'll pay you %s."):format(deal.N, money(deal.P))
	elseif deal.P < 0 then
		return ("%s will let it go for %s."):format(deal.N, money(-deal.P))
	end
	return deal.N .. " wants it over. Nobody pays."
end

function pages.others()
	app.title("Other crews")
	for _, deal in view.offers or {} do
		words(dealWords(deal))
		pair({
			{ "Deal", function() act("deal", deal.Id) end, UIKit.GREEN },
			{ "No", function() act("nodeal", deal.Id) end },
		})
	end
	for _, them in view.ties or {} do
		local made = button("", to("crew", them.id))

		made.Size = UDim2.new(1, -8, 0, 46)
		UIKit.edge(made)
		UIKit.label(them.n, made, { Position = UDim2.fromOffset(12, 5), Size = UDim2.new(1, -24, 0, 18), FontFace = UIKit.BOLD, TextSize = 16, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
		UIKit.label(STATE[them.s] or "Nothing between you", made, { Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -24, 0, 16), TextSize = 14, TextColor3 = COLOR[them.s] or UIKit.GREY })
		if (them.here or 0) > 0 then
			UIKit.label(them.here .. " here", made, { Position = UDim2.fromOffset(12, 24), Size = UDim2.new(1, -24, 0, 16), TextSize = 14, TextColor3 = UIKit.GREY, TextXAlignment = Enum.TextXAlignment.Right })
		end
	end
	if #(view.ties or {}) == 0 then
		small("No other crew around here.")
	end
	if view.rank >= 6 then
		small("Somebody who isn't here? Their exact name:")
		entry("Crew name")
		sure("Go to war", function() act("declare", typed) end, UIKit.RED)
		button("Offer an alliance", function() act("ally", typed) end)
	end
end

function pages.crew()
	local them
	for _, other in view.ties or {} do
		if other.id == about then
			them = other
		end
	end
	if not them then
		screen = "others"
		return pages.others()
	end
	app.title(them.n)
	local state, top = them.s, view.rank >= 6
	local war = state == "war" or state == "kos" or state == "street"
	line("Between you", STATE[state] or "Nothing")
	line("Around here", tostring(them.here or 0))
	if war then
		line("You dropped", tostring(them.k))
		line("They dropped", tostring(them.d))
		if state == "kos" then
			small(them.f and "Your people see theirs through a mask, in every server." or "They see you coming, mask or not.")
		end
	elseif state == "peace" then
		small(("You stay off each other's blocks for %d more hours."):format(math.ceil((them.left or 0) / 3600)))
	elseif state == "ally" then
		small("They don't slow down your claims, and they hear it when you call backup.")
	end
	if not state or state == "street" then
		if top then
			sure("Go to war, everywhere", function() act("declare", them.id) end, UIKit.RED)
		elseif view.boss and not state then
			if them.hit then
				sure("Go to war, here", function() act("declare", them.id) end, UIKit.RED)
			else
				small("They haven't touched you. Only the top can start something.")
			end
		end
	end
	if view.rank == 7 and (not state or state == "street" or state == "war") then
		sure("On sight, " .. money(Config.War.KosPrice), function() act("kos", them.id) end, UIKit.RED)
		small("Everybody you have, in every server. Comes out of the Vault, and you can't do it again for days.")
	end
	if top and war then
		small("Make a deal")
		for _, terms in { { "even", "Nobody pays" }, { "wepay", "We pay " .. money(Config.War.PeaceMoney) }, { "theypay", "They pay " .. money(Config.War.PeaceMoney) } } do
			button(terms[2], function() act("peace", them.id .. "|" .. terms[1]) end)
		end
	end
	if top and (not state or state == "peace") then
		button("Offer an alliance", function() act("ally", them.id) end)
	end
	if state == "ally" and top or war and them.f and (top or state == "street" and view.boss) then
		sure(state == "ally" and "Cut them off" or "Call it off", function() act("calloff", them.id) end)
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

-- Lookouts on the blocks you run (Server.Lookouts): hired once, paid by the Vault every day.
function pages.watch()
	app.title("Lookouts")
	local w = view.watch
	if not w then
		return pages.home()
	end
	local day = Config.Lookouts.Day
	small(("$%d a day each. The Vault pays them by itself, then the Street Fund. They tell you when another crew walks in, and a watched block takes longer to take."):format(day))
	line("On the payroll", ("%d, $%d a day"):format(w.on, w.on * day))
	if w.unpaid then
		small(("No money for %d of them. Put some in the Vault."):format(w.unpaid))
	end
	if w.can then
		button("Every block, new ones too", function() act("watch", "all") end, w.all and UIKit.GREEN or nil)
		if w.on > 0 or w.all then
			button("Let them all go", function() act("watch", "none") end)
		end
	end
	for _, block in w.list do
		if w.can then
			button(block.n .. (block.on and ": on" or ": off"), function() act("watch", block.n) end, block.on and UIKit.GREEN or nil)
		else
			line(block.n, block.on and "Watched" or "Nobody")
		end
	end
	if #w.list == 0 then
		small("You don't run any blocks here.")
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

-- Heists (Server.Heists): Captains and up set one up, everybody picks a role.
function pages.heists()
	app.title("Heists")
	local h = view.heists
	if not h then
		return pages.home()
	end
	local plan = h.plan
	if plan then
		local def = Heists.Jobs[plan.job]
		words(def.Name .. ", " .. def.Where, { FontFace = UIKit.BOLD })
		small("It's on your map. Pick a role, then get over there.")
		for _, role in Heists.Roles do
			local who = plan.roles[role.Id]
			line(role.Name, who or "Nobody")
			small(role.Does)
			button(who == "You" and "Drop " .. role.Name or "Take " .. role.Name, function() act("heist", "role|" .. role.Id) end, who == "You" and UIKit.GREEN or nil)
		end
		if h.can then
			sure("Call it off", function() act("heist", "drop|") end)
		end
		return
	end
	small(("Bigger jobs for the crew. You need %d of your people around. Each role that's in place when it pays adds %d%% to the take."):format(Heists.Need, Heists.RoleBonus * 100))
	for _, job in h.jobs do
		words(job.n .. ", " .. job.w, { FontFace = UIKit.BOLD })
		if job.wait > 0 then
			small(("Your crew hit it lately. Ready in %.1f hours."):format(job.wait / 3600))
		elseif job.hit then
			small("Somebody already got to it. Give it time.")
		elseif h.can then
			button("Set it up", function() act("heist", "plan|" .. job.id) end, UIKit.GREEN)
		else
			small("A Captain or higher sets it up.")
		end
	end
end

-- Word for sale (Server.Tips): somebody knows something about another crew. You see what it's about
-- and the price; the words come after you pay.
function pages.word()
	app.title("Word for sale")
	local w = view.tips
	if not w then
		return pages.home()
	end
	small("Somebody on the street knows something. You don't get a name, and you don't get the words until you pay.")
	for _, offer in w.list do
		line(Tips.Kinds[offer.k].Name .. ", " .. offer.c, money(offer.p))
		small(("Answer in %d:%02d."):format(offer.left // 60, offer.left % 60))
		if w.can then
			pair({
				{ "Buy it", function() act("word", "buy|" .. offer.id) end },
				{ "Pass", function() act("word", "pass|" .. offer.id) end },
			})
		end
	end
	if not w.can then
		small("A Crew Chief or higher buys word.")
	end
end

-- Gigs (Server.Gigs): one-off work for people outside the crew, posted on Night Shift.
function pages.gigs()
	app.title("Gigs")
	local g = view.gigs
	if not g then
		return pages.home()
	end
	small("Work for people outside the crew. They find it on Night Shift, in the Underground. You pay up front; if nobody takes it, the money comes back.")
	for _, gig in g.list do
		local def = Gigs.Kinds[gig.k]
		line(def.Name .. (gig.b and ", " .. gig.b or ""), money(gig.p))
		small(gig.t and gig.t .. " is on it." or "Nobody's taken it yet.")
	end
	if not g.can then
		small("A Crew Chief or higher posts them.")
		return
	end
	for _, kind in Gigs.Order do
		local def = Gigs.Kinds[kind]
		words(def.Name, { FontFace = UIKit.BOLD })
		small(def.Does)
		local choices = {}
		for _, pay in Gigs.Pay do
			table.insert(choices, { "Post, " .. money(pay), function() act("gig", "post|" .. kind .. "|" .. pay) end })
		end
		pair(choices)
	end
end

-- The crew's tag on the walls of its blocks (Server.Marks). The top picks it.
local picking -- { t, c } while choosing
function pages.tag()
	app.title("Our tag")
	local mark = view.mark
	if not mark then
		return pages.home()
	end
	picking = picking or { t = mark.t, c = mark.c }
	local wall = UIKit.round(make("Frame", { Size = UDim2.new(1, -8, 0, 120), BackgroundColor3 = Color3.fromRGB(112, 104, 94), LayoutOrder = nextOrder() }, list), 8)
	make("ImageLabel", {
		Size = UDim2.new(1, -16, 1, -12), Position = UDim2.fromOffset(8, 6), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit,
		Image = "rbxassetid://" .. Marks.Tags[picking.t].Id, ImageColor3 = Marks.Colors[picking.c].Color,
	}, wall)
	small("Your people put it up on the blocks you hold. A rival tag has to be painted out first.")
	if mark.wear then
		button("Take it off your clothes", function()
			act("wear", "off")
		end)
	else
		button("Wear it on your clothes", function()
			act("wear", "on")
		end, UIKit.GREEN)
	end
	if not mark.can then
		small("The Kingpin or Underboss picks it.")
		return
	end
	small("Tag")
	for row = 0, 1 do
		local choices = {}
		for i = row * 4 + 1, row * 4 + 4 do
			table.insert(choices, { Marks.Tags[i].Word, function() picking.t = i draw() end, i == picking.t and UIKit.RED or nil })
		end
		pair(choices)
	end
	small("Colour")
	for row = 0, 1 do
		local choices = {}
		for i = row * 4 + 1, row * 4 + 4 do
			table.insert(choices, { Marks.Colors[i].Name, function() picking.c = i draw() end, i == picking.c and Marks.Colors[i].Color or nil })
		end
		pair(choices)
	end
	if picking.t ~= mark.t or picking.c ~= mark.c then
		sure("Put it up", function()
			act("mark", picking.t .. "|" .. picking.c)
			picking = nil
		end, UIKit.GREEN)
		small("You can change it once a day.")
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
	if not (app.page.Visible or list.Parent ~= app.page) or focus and focus:IsDescendantOf(list) then -- (or the laptop has it)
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
			button("Back", to(before()))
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
function app.back()
	if not view.name or screen == "home" or list.Parent ~= app.page then
		return false
	end
	to(before())()
	return true
end
list = UIKit.list(app.page, { ScrollBarThickness = 3 })

local function badge()
	local waiting = #view.invites + (view.requests and #view.requests or 0) + #(view.offers or {})
	app.badge(waiting)
end

-- Your own people have their name over their head, close up. So do people you're at war
-- with and your allies (the server says who: view.marks).
local LOOK = {
	mine = { color = Color3.fromRGB(176, 190, 168), far = 60 },
	ally = { color = Color3.fromRGB(150, 172, 196), far = 60 },
	street = { color = Color3.fromRGB(206, 92, 78), far = 70 },
	war = { color = Color3.fromRGB(206, 92, 78), far = 70 },
	kos = { color = Color3.fromRGB(226, 58, 44), far = 160 },
}
local tags = {}
local function tagPeople()
	local mine = {}
	for _, person in view.people or {} do
		if person.here and person.u ~= view.uid then
			mine[tonumber(person.u:sub(2))] = { n = person.n, s = "mine" }
		end
	end
	for _, mark in view.marks or {} do
		mine[mark.u] = { n = mark.n .. "  ·  " .. mark.o, s = mark.s }
	end
	for player, tag in tags do
		if not mine[player.UserId] or tag:GetAttribute("Kind") ~= mine[player.UserId].s or not tag.Adornee or not tag.Adornee:IsDescendantOf(workspace) then
			tag:Destroy()
			tags[player] = nil
		end
	end
	for id, person in mine do
		local player = Players:GetPlayerByUserId(id)
		local head = player and player.Character and player.Character:FindFirstChild("Head")
		if head and not tags[player] then
			local look = LOOK[person.s]
			local gui = make("BillboardGui", {
				Size = UDim2.fromOffset(220, 18), StudsOffset = Vector3.new(0, 1.7, 0), MaxDistance = look.far, LightInfluence = 0, Adornee = head,
			}, UIKit.gui.Parent)
			make("UIStroke", { Color = Color3.new(), Thickness = 1, Transparency = 0.5 }, UIKit.label(person.n, gui, {
				Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextSize = 13, TextColor3 = look.color,
				FontFace = UIKit.BOLD,
			}))
			gui:SetAttribute("Kind", person.s)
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

-- News too big for a small card: it stays on the lock screen.
remotes:WaitForChild("OrgNews").OnClientEvent:Connect(function(title, text)
	Phone.notify(title, text, { "people", Color3.fromRGB(164, 40, 38) }, "war", function()
		app.show()
		to("others")()
	end)
end)

remotes:WaitForChild("Org").OnClientEvent:Connect(function(new)
	view = new
	badge()
	draw()
end)

-- The laptop (Client.Laptop) shows these same pages on its bigger screen: it borrows the list.
local Crew = {}
function Crew.into(parent)
	list.Parent = parent
	screen = "home"
	act("look")
	draw()
end
function Crew.back()
	list.Parent = app.page
end
return Crew
