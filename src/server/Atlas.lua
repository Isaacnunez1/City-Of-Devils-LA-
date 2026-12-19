--[[
	Atlas: the places the Maps app marks (Shared.Atlas is the data).
	Everybody gets the public list (ReplicatedStorage.Atlas attribute "Places", JSON):
	the fixed places, every shop, every ATM and every job boss, worked out once from the map.
	Each player also gets their own (player attribute "MapMarks", JSON): the places they rent,
	and the secret places they know (somebody already texted them the way there).
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Shapes = require(Shared.Atlas)
local Work = require(Shared.Work)
local Data = require(script.Parent.Data)
local Property = require(script.Parent.Property)

local Atlas = {}

local function made(data, kind) -- nobody puts a buyer on your map before you make that much
	return (data.Made or {})[kind] or 0
end

local SECRETS = { -- what in your save means you know the place
	Fausto = function(data) -- (Next alone is only the clock to his first text: he hasn't said where yet)
		local f = data.Fausto
		return f ~= nil and (f.Order ~= nil or (data.Contacts or {}).Fausto == true and made(data, "Can") >= Config.Wholesale.Cans)
	end,
	Chato = function(data)
		local t = data.Fausto and data.Fausto.Truck
		return t ~= nil and (t.Order or t.Met) ~= nil and made(data, "Drum") >= Config.Wholesale.Drums
	end,
	Teo = function(data)
		local s = data.Ship
		return s and (s.Met or s.Order) ~= nil and made(data, "Drum") >= Config.Wholesale.Drums
	end,
	Hollis = function(data)
		local i = data.Iron
		return i and (i.Met or i.Seen) ~= nil
	end,
}

local function where(thing)
	if thing:IsA("Model") then
		return thing:GetPivot().Position
	end
	return thing:IsA("BasePart") and thing.Position or nil
end

local function kindOf(name)
	for _, word in Shapes.Food do
		if name:find(word, 1, true) then
			return "food", "Food and water"
		end
	end
	if name:find("Pawn") or name:find("Gold") then
		return "diamond", "Pawn shop"
	end
	if name:find("Barber") or name:find("Cuts") or name:find("Threads") then
		return "person", name:find("Threads") and "Clothes" or "Haircuts"
	end
	if name:find("Phone") then
		return "phone", "Phones"
	end
	return "box", "Shop"
end

-- The small shops say what they are by what's on their shelves: { icon, word, the stocks }
local SELLS = {
	{ "diamond", "Pawn shop", { "Jewelry", "Pawned" } }, { "person", "Haircuts", { "Haircut" } }, { "person", "Clothes", { "Shirts" } },
	{ "phone", "Phones", { "Gadgets" } }, { "box", "Laundromat", { "LostFound" } }, { "box", "Furniture", { "Furniture" } }, { "gear", "Parts and tools", { "Parts" } },
	{ "box", "Records", { "Records" } }, { "food", "Food and water", { "Fridge", "Snacks", "Deli", "Bread", "TacoTruck", "Kitchen", "Noodles", "Boba" } },
}
local function sells(spot)
	local has = {}
	for _, part in spot:GetDescendants() do
		has[part:GetAttribute("Stock") or ""] = true
	end
	for _, kind in SELLS do
		for _, stock in kind[3] do
			if has[stock] then
				return kind[1], kind[2]
			end
		end
	end
	return "box", "Shop"
end

local function publicList()
	local list = {}
	local function add(name, icon, p, what, small)
		table.insert(list, { N = name, I = icon, X = math.floor(p.X), Z = math.floor(p.Z), W = what, S = small })
	end
	for _, place in Shapes.Places do
		if not place[6] then
			add(place[1], place[2], Vector3.new(place[3], 0, place[4]), place[5])
		end
	end
	local shops = workspace:FindFirstChild("Shops")
	for _, spot in shops and shops:GetChildren() or {} do
		local p = where(spot)
		if p then
			local small = spot:GetAttribute("Small") and 1 or nil -- only on the map when you're zoomed in
			local icon, what = (small and sells or kindOf)(small and spot or spot.Name)
			add(spot.Name, icon, p, what, small)
		end
	end
	for _, atm in CollectionService:GetTagged("ATM") do
		local p = where(atm)
		if p then
			add("ATM", "bank", p, "Cash in and out")
		end
	end
	for _, boss in CollectionService:GetTagged("JobBoss") do
		local p, job = where(boss), Work.Jobs[boss:GetAttribute("Job") or ""]
		if p and job and job.Boss ~= "Lalo" then -- his garage is on the map already (Shared.Atlas)
			add("Hiring", "clipboard", p, "Work as a " .. tostring(job.Title or "hand"))
		end
	end
	return list
end

local function mine(player)
	local data = Data.get(player)
	if not data then
		return
	end
	local list = {}
	for _, place in Property.placesOf(player) do
		local door = place.door
		if door and door:IsA("BasePart") then
			table.insert(list, { N = place.address, I = "house", X = math.floor(door.Position.X), Z = math.floor(door.Position.Z), W = place.size == "Warehouse" and "Your warehouse" or "Your place", Mine = true })
		end
	end
	for _, place in Shapes.Places do
		local check = place[6] and SECRETS[place[6]]
		if check and check(data) then
			table.insert(list, { N = place[1], I = place[2], X = place[3], Z = place[4], W = place[5] })
		end
	end
	local text = HttpService:JSONEncode(list)
	if player:GetAttribute("MapMarks") ~= text then
		player:SetAttribute("MapMarks", text)
	end
end

function Atlas.refresh(player)
	pcall(mine, player)
end

function Atlas.init()
	local folder = ReplicatedStorage:FindFirstChild("Atlas") or Instance.new("Folder")
	folder.Name = "Atlas"
	folder.Parent = ReplicatedStorage
	task.delay(3, function() -- the shops and job bosses are set up by now
		folder:SetAttribute("Places", HttpService:JSONEncode(publicList()))
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			for _, player in Players:GetPlayers() do
				Atlas.refresh(player)
			end
		end
	end)
end

return Atlas
