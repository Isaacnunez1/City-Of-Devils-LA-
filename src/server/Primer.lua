--[[
	Primer: learning the game from your phone and the street (data: Shared.Primer).
	  * First day: your cousin Nene texts you where you are and where the first money is.
	    "What should I do?" gets the next thing for where you are.
	  * The Guide app's pages: some open from the start, the rest when you reach them
	    (player attribute GuidePages = the open ones, comma-separated). Nene texts when one opens.
	  * Hints: the client shows one line under a prompt you've never used, and tells us when you
	    use it (Remotes.Primer "used", kind). Player attribute PrimerUsed = the kinds you've used.
	Saved as data.Primer = { Texted, Pages = { [id] = true }, Used = { [kind] = true } }.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Primer = require(ReplicatedStorage.Shared.Primer)
local Data = require(script.Parent.Data)
local Inventory = require(script.Parent.Inventory)
local Phone = require(script.Parent.Phone)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)

local Server = {}

local CONTACT = Primer.Contact
local BETO = Vector3.new(24, 0.6, 47) -- Server.Deliveries SPOT

local function stateOf(player)
	local data = Data.get(player)
	if not data then
		return nil
	end
	data.Primer = data.Primer or {}
	local s = data.Primer
	s.Pages = s.Pages or {}
	s.Used = s.Used or {}
	return s, data
end

local function publish(player, s)
	local pages, used = {}, {}
	for _, page in Primer.Pages do
		if not page.Open or s.Pages[page.Id] then
			table.insert(pages, page.Id)
		end
	end
	for kind in s.Used do
		table.insert(used, kind)
	end
	player:SetAttribute("GuidePages", table.concat(pages, ","))
	player:SetAttribute("PrimerUsed", table.concat(used, ","))
end

local function markBeto(player)
	Remotes.Waypoint:FireClient(player, BETO, "Beto", 240)
end

-- What opens each page that isn't open from the start.
local OPENS = {
	home = function(player)
		return player:GetAttribute("Home") ~= nil
	end,
	dirty = function(player)
		return (player:GetAttribute("Dirty") or 0) > 0
	end,
	cops = function(player)
		return (player:GetAttribute("Wanted") or 0) > 0 or player:GetAttribute("Jailed") ~= nil
	end,
	guns = function(player)
		return Phone.has(player, "BlackMarket")
	end,
	fair = function(player)
		return player:GetAttribute("Protected") == false
	end,
	crew = function(player)
		return player:GetAttribute("OrgId") ~= nil
	end,
	car = function(player, data)
		return data.Cars ~= nil and #data.Cars > 0
	end,
}

-- The first "What should I do?" answer that fits.
local NEEDS = {
	noBeto = function(player)
		return not Phone.has(player, "Beto")
	end,
	broke = function(player)
		return player:GetAttribute("Home") == nil and Inventory.bank(player) + Inventory.cash(player) < 300
	end,
	noHome = function(player)
		return player:GetAttribute("Home") == nil
	end,
	noGear = function(player, data)
		for _, home in data.Homes or {} do
			if next(home.Machines or {}) then
				return false
			end
		end
		return true
	end,
	noCrew = function(player)
		return player:GetAttribute("OrgId") == nil
	end,
}

local function check(player, quiet)
	local s, data = stateOf(player)
	if not s then
		return
	end
	local opened
	for _, page in Primer.Pages do
		if page.Open and not s.Pages[page.Id] and OPENS[page.Open] and OPENS[page.Open](player, data) then
			s.Pages[page.Id] = true
			opened = opened or page
		end
	end
	if opened then
		publish(player, s)
		if not quiet and not opened.Quiet and Phone.has(player, CONTACT) then
			Phone.text(player, CONTACT, Primer.Unlocked:format(opened.Title:lower()))
		end
	end
end

function Server.setup(player)
	local s = stateOf(player)
	if not s then
		return
	end
	check(player, true) -- what an old save already has doesn't need a text
	publish(player, s)
	if s.Texted then
		return
	end
	s.Texted = true
	Phone.add(player, CONTACT)
	for _, line in Primer.First do
		task.delay(line[1], function()
			if player.Parent then
				Phone.text(player, CONTACT, line[2])
				if line[3] then
					markBeto(player)
				end
			end
		end)
	end
end

-- Test hooks
function Server.state(player)
	local s = stateOf(player)
	return s and ("texted %s pages %s used %s"):format(tostring(s.Texted), player:GetAttribute("GuidePages") or "", player:GetAttribute("PrimerUsed") or "") or "no data"
end
function Server.reset(player) -- as if they'd never played
	local _, data = stateOf(player)
	if data then
		data.Primer = nil
		Phone.remove(player, CONTACT)
		Server.setup(player)
	end
end

function Server.init()
	Phone.onAsk(CONTACT, function(player, index)
		local _, data = stateOf(player)
		if not data then
			return
		end
		if index == 2 then
			Phone.text(player, CONTACT, "by the plaza on 7th. i put it on your map")
			markBeto(player)
			return
		end
		for _, step in Primer.Next do
			if not step.Need or NEEDS[step.Need](player, data) then
				Phone.text(player, CONTACT, step.Text)
				if step.Beto then
					markBeto(player)
				end
				return
			end
		end
	end)
	Security.on(Remotes.Primer, { rate = 2, burst = 6, types = { "string", "string" } }, function(player, what, kind)
		local s = stateOf(player)
		if what == "used" and s and Primer.Hints[kind] and not s.Used[kind] then
			s.Used[kind] = true
			publish(player, s)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				check(player)
			end
		end
	end)
end

return Server
