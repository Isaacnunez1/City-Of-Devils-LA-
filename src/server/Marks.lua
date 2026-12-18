--[[
	Marks: crew tags on the walls of the blocks they hold (DESIGN.md 13b item 6; data in
	Shared.Marks). Every TagSpot (tools/build_murals.luau M.tags()) has one hold prompt, which
	Client.Marks shows only to people in the crew holding that block, and only when the wall
	isn't theirs yet:
	  - a rival crew's tag is there: "Paint over" (a grey patch goes over it),
	  - bare wall or a patch: "Tag it" (your crew's tag in your crew's colour).
	The server checks it all again. Tagging is a crime (Law.Crimes.Tagging) and a little respect
	on the block. Tags live as long as the server: spot attributes Org (crew id), Tag, Color.
	The Kingpin or Underboss picks the crew's tag and colour on the phone (Crew app, Orgs.acts.mark),
	saved as record.Mark = { T, C, At }. Shoes on the wire hang from laces in the crew's colour.
	Player attribute OrgId = your crew's id (for the client).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Marks = require(ReplicatedStorage.Shared.Marks)
local Orgs = require(script.Parent.Orgs)
local Territory = require(script.Parent.Territory)
local Protection = require(script.Parent.Protection)
local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local Server = {}

local spots = {} -- [part] = { part, decal, prompt, hood }

-- The crew's tag and colour, from its record.
function Server.of(org)
	return Marks.of(org.id, org.record.Mark)
end

function Server.color(org)
	local _, c = Server.of(org)
	return Marks.Colors[c].Color
end

local function paint(spot, orgId, tag, color)
	local part = spot.part
	part:SetAttribute("Org", orgId)
	part:SetAttribute("Tag", tag)
	part:SetAttribute("Color", color)
	if not spot.decal then
		local decal = Instance.new("Decal")
		decal.Name = "Paint"
		decal.Face = Enum.NormalId.Front
		decal.Parent = part
		spot.decal = decal
	end
	if tag then
		spot.decal.Texture = "rbxassetid://" .. Marks.Tags[tag].Id
		spot.decal.Color3 = Marks.Colors[color].Color
		spot.decal.Transparency = 0.08
		spot.prompt.ActionText = "Paint over"
		spot.prompt.HoldDuration = Marks.PaintOut
	else
		spot.decal.Texture = "rbxassetid://" .. Marks.Buff
		spot.decal.Color3 = Marks.BuffColor
		spot.decal.Transparency = 0.12
		spot.prompt.ActionText = "Tag it"
		spot.prompt.HoldDuration = Marks.Spray
	end
end

local function use(spot, player)
	local org = Orgs.of(player)
	local holder = Territory.owner(spot.hood)
	if not org or holder ~= org then
		Remotes.notify(player, "This isn't your block to write on.")
		return
	end
	local there = spot.part:GetAttribute("Org")
	if there == org.id then
		return
	end
	if there then
		paint(spot, nil, nil, nil) -- the old crew's tag goes under grey
		Protection.crime(player, "tagging a wall", "Tagging")
		return
	end
	local tag, color = Server.of(org)
	paint(spot, org.id, tag, color)
	Territory.feel(org, spot.hood, 0, Marks.Respect)
	Protection.crime(player, "tagging a wall", "Tagging")
end

local function add(part)
	if spots[part] or not part:IsA("BasePart") then
		return
	end
	local prompt = Use.prompt(part, "Tag it", "Wall", Marks.Spray)
	prompt.Name = "Tag"
	prompt.MaxActivationDistance = Marks.Reach
	prompt.Enabled = false -- Client.Marks turns it on for the right people
	prompt:AddTag("TagPrompt")
	prompt.Parent = part
	local spot = { part = part, prompt = prompt, hood = part:GetAttribute("Hood") }
	spots[part] = spot
	Use.on(prompt, part, function(player)
		use(spot, player)
	end)
end

-- A crew changed its tag: its walls in this server change with it.
local function repaint(org)
	local tag, color = Server.of(org)
	for _, spot in spots do
		if spot.part:GetAttribute("Org") == org.id then
			paint(spot, org.id, tag, color)
		end
	end
end

function Server.init()
	for _, part in CollectionService:GetTagged("TagSpot") do
		add(part)
	end
	CollectionService:GetInstanceAddedSignal("TagSpot"):Connect(add)

	-- the phone: pick the crew's tag and colour ("tag|color")
	Orgs.acts.mark = function(player, value)
		local t, c = string.match(tostring(value), "^(%d+)|(%d+)$")
		t, c = tonumber(t), tonumber(c)
		if not (t and c and Marks.Tags[t] and Marks.Colors[c]) then
			return
		end
		local org = Orgs.of(player)
		local ok, why = Orgs.fromTop(player, function(record)
			local was = record.Mark
			if was and was.T == t and was.C == c then
				return false
			end
			if was and was.At and os.time() - was.At < Marks.Change then
				return false, "You just changed it. Give it a day."
			end
			record.Mark = { T = t, C = c, At = os.time() }
			return true
		end)
		if ok and org then
			repaint(org)
			Orgs.news(org, 1, "New tag: " .. Marks.Tags[t].Word .. " in " .. Marks.Colors[c].Name .. ".")
			return
		end
		return why
	end
	table.insert(Orgs.extras, function(player, view)
		local org = Orgs.of(player)
		if org then
			local t, c = Server.of(org)
			view.mark = { t = t, c = c, can = view.rank >= 6 }
		end
	end)

	-- who's in what, for the client
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local org = Orgs.of(player)
				local id = org and org.id or nil
				if player:GetAttribute("OrgId") ~= id then
					player:SetAttribute("OrgId", id)
				end
			end
			task.wait(2)
		end
	end)
end

return Server
