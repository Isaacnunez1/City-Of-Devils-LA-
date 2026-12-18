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
	Crew prints (Round 150): anyone in a crew can wear the tag on their clothes (Crew app, act "wear",
	saved as data.Closet.Print): a small print on the chest and a big one across the back, in the
	crew's colour. Character attribute Print = "tag|color"; the two parts are CrewPrint and CrewBack.
	Never in a jail or duty uniform.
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
local Data = require(script.Parent.Data)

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

-- Prints on clothes -------------------------------------------------------------------
local CLOTHES = { Shirt = true, TShirt = true, Jacket = true, Sweater = true }

-- How far in front of (side = -1) or behind (side = 1) the middle of the chest the clothes reach.
local function reach(character, torso, side)
	local far = torso.Size.Z / 2 + 0.03
	for _, accessory in character:GetChildren() do
		local handle = accessory:IsA("Accessory") and CLOTHES[accessory.AccessoryType.Name] and accessory:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			local size = handle.Size
			for _, z in { -0.5, 0.5 } do
				local point = torso.CFrame:PointToObjectSpace(handle.CFrame:PointToWorldSpace(Vector3.new(0, 0, z * size.Z)))
				if point.Z * side > 0 and math.abs(point.Z) < torso.Size.Z / 2 + 0.6 then
					far = math.max(far, math.abs(point.Z))
				end
			end
		end
	end
	return far
end

local function stamp(character, torso, name, size, at, face, tag, color)
	local part = character:FindFirstChild(name)
	if not part then
		part = Instance.new("Part")
		part.Name = name
		part.Transparency, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = 1, false, false, false, true
		part.CastShadow = false
		local decal = Instance.new("Decal")
		decal.Name = "Ink"
		decal.Face = face
		decal.Parent = part
		local weld = Instance.new("Weld")
		weld.Name = "Stick"
		weld.Part0, weld.Part1 = torso, part
		weld.Parent = part
		part.Parent = character
	end
	part.Size = size
	part.Stick.Part0, part.Stick.C0 = torso, at
	part.Ink.Texture = "rbxassetid://" .. Marks.Tags[tag].Id
	part.Ink.Color3 = Marks.Colors[color].Color:Lerp(Color3.fromRGB(120, 116, 108), 0.18) -- printed on cloth, a bit washed
	part.Ink.Transparency = 0.12
end

-- Puts the crew print on a player's clothes, or takes it off.
function Server.dress(player)
	local character = player.Character
	local torso = character and character:FindFirstChild("UpperTorso")
	if not torso then
		return
	end
	local data = Data.get(player)
	local org = Orgs.of(player)
	local want
	if org and data and data.Closet and data.Closet.Print and not data.Jail and not player:GetAttribute("OnDuty") then
		local tag, color = Server.of(org)
		want = tag .. "|" .. color
	end
	local names = {} -- what they have on: when it changes, it's measured again
	for _, accessory in character:GetChildren() do
		if accessory:IsA("Accessory") and CLOTHES[accessory.AccessoryType.Name] then
			table.insert(names, accessory.Name)
		end
	end
	table.sort(names)
	local fits = table.concat(names, ",")
	if character:GetAttribute("Print") == want and character:GetAttribute("PrintFit") == (want and fits) and (not want or character:FindFirstChild("CrewPrint")) then
		return
	end
	character:SetAttribute("Print", want)
	character:SetAttribute("PrintFit", want and fits)
	if not want then
		for _, name in { "CrewPrint", "CrewBack" } do
			local part = character:FindFirstChild(name)
			if part then
				part:Destroy()
			end
		end
		return
	end
	local tag, color = string.match(want, "^(%d+)|(%d+)$")
	tag, color = tonumber(tag), tonumber(color)
	local w, h = torso.Size.X, torso.Size.Y
	local front, back = reach(character, torso, -1), reach(character, torso, 1)
	stamp(character, torso, "CrewPrint", Vector3.new(w * 0.4, w * 0.2, 0.05), CFrame.new(-w * 0.18, h * 0.22, -front - 0.02), Enum.NormalId.Front, tag, color)
	stamp(character, torso, "CrewBack", Vector3.new(w * 0.84, w * 0.42, 0.05), CFrame.new(0, h * 0.12, back + 0.02), Enum.NormalId.Back, tag, color)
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
			local data = Data.get(player)
			view.mark = { t = t, c = c, can = view.rank >= 6, wear = data and data.Closet and data.Closet.Print == true }
		end
	end)

	-- wearing the tag ("on" or "off")
	Orgs.acts.wear = function(player, value)
		local data = Data.get(player)
		if not data or not Orgs.of(player) then
			return
		end
		data.Closet = data.Closet or { Own = {}, Wear = {} }
		data.Closet.Print = value == "on" or nil
		Server.dress(player)
	end

	-- who's in what, for the client, and the prints on their clothes
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				local org = Orgs.of(player)
				local id = org and org.id or nil
				if player:GetAttribute("OrgId") ~= id then
					player:SetAttribute("OrgId", id)
				end
				local ok, err = pcall(Server.dress, player)
				if not ok then
					warn("Marks.dress: " .. tostring(err))
				end
			end
			task.wait(2)
		end
	end)
end

return Server
