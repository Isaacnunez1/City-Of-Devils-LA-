--[[
	Doors: every door in the city that swings, and every roll-up gate that lifts. Nothing in
	this game teleports you inside: you open the door and walk in (owner, Dec 17).

	A swinging door is a kit model named "Door" with a part "Slab": the Slab's pivot is the
	hinge. A roll-up gate is a model tagged "RollUp" with a part "Curtain" (the steel sheet).
	The server decides open or shut (model attribute Open) and turns the collision off while
	it's open; Client.Doors swings or rolls them so everybody sees the same thing.

	Locks: Doors.guard(fn) adds a rule. fn(player, model) returns false (and a line to show)
	if it's locked for them, true if they may open it, nil if it has no say. Doors.manage(model)
	takes a door out of the plain prompt so another module drives it (Server.Property, for homes).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Remotes = require(script.Parent.Remotes)
local Use = require(script.Parent.Use)

local Doors = {}

local SHUT_AFTER = 45 -- seconds an open door stays open with nobody near it
local NEAR = 14
local COMMERCE = { Store = true, Mall = true, Unit1 = true, Unit2 = true, Unit3 = true, Unit4 = true, ShopBay = true }

local all = {} -- [model] = { kind = "swing" or "roll", part, prompt, openedAt }
local guards = {}

local function building(model)
	return model.Parent and model.Parent:IsA("Model") and model.Parent or nil
end

local function shutBuilding(model)
	local b = building(model)
	return b and (b:GetAttribute("Shut") or (b.Parent and b.Parent:GetAttribute("Shut")))
end

-- Empty houses (KitBuilder Kit.openAll, attribute Vacant) are left unlocked: anyone can walk in.
local function vacant(model)
	local b = building(model)
	return model:GetAttribute("Vacant") or b and (b:GetAttribute("Vacant") or (b.Parent and b.Parent:GetAttribute("Vacant")))
end

function Doors.guard(fn)
	table.insert(guards, fn)
end

-- May this player open it? Returns ok, line.
function Doors.may(player, model)
	for _, fn in guards do
		local ok, line = fn(player, model)
		if ok ~= nil then
			return ok, line
		end
	end
	if model:GetAttribute("Locked") then
		return false, model:GetAttribute("Locked")
	end
	return true
end

local function soundOf(door, open)
	if door.kind == "roll" then
		return "RollUp"
	end
	return open and "DoorOpen" or "DoorShut"
end

-- Is whoever's opening it standing where it would swing? Then it goes the other way: out, away from them
-- (owner, Dec 19). It normally swings into the room.
local function towardsThem(slab)
	local hinge = slab.CFrame * slab.PivotOffset
	local way = hinge.UpVector:Cross(slab.Position - hinge.Position) -- where its edge starts moving
	local nearest, side = 9, 0
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local offset = root and root.Position - slab.Position
		if offset and offset.Magnitude < nearest then
			nearest, side = offset.Magnitude, offset:Dot(way)
		end
	end
	return side > 0
end

function Doors.set(model, open)
	local door = all[model]
	if not door or (model:GetAttribute("Open") or false) == (open or false) then
		return
	end
	if open and door.kind == "swing" then
		model:SetAttribute("Out", towardsThem(door.part) or nil)
	end
	model:SetAttribute("Open", open or nil)
	door.openedAt = open and os.clock() or nil
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Solid") then
			p.CanCollide = not open
		end
	end
	if door.prompt then
		door.prompt.ActionText = open and "Close" or "Open"
	end
	Remotes.WorldSound:FireAllClients(soundOf(door, open), door.part.Position)
end

function Doors.isOpen(model)
	return model:GetAttribute("Open") == true
end

-- What a door belongs to, for other modules: every door within range of a point.
function Doors.near(position, range)
	local found = {}
	for model, door in all do
		if door.part.Parent and (door.part.Position - position).Magnitude <= range then
			table.insert(found, model)
		end
	end
	return found
end

function Doors.manage(model)
	local door = all[model]
	if door and door.prompt then
		door.prompt:Destroy()
		door.prompt = nil
	end
	if door then
		door.managed = true
	end
end

local function toggle(player, model)
	local door = all[model]
	local open = not Doors.isOpen(model)
	if open then
		local ok, line = Doors.may(player, model)
		if not ok then
			Remotes.WorldSound:FireAllClients("DoorLocked", door.part.Position)
			if line then
				Remotes.notify(player, line)
			end
			return
		end
	end
	Doors.set(model, open)
end

local function add(model, kind, part)
	if all[model] or not part then
		return
	end
	local door = { kind = kind, part = part }
	all[model] = door
	part:SetAttribute("Solid", part.CanCollide or nil)
	if kind == "swing" then
		local b = building(model)
		if not COMMERCE[b and b.Name or ""] and not model:GetAttribute("Locked") and not vacant(model) then
			model:SetAttribute("Locked", shutBuilding(model) and "Boarded up. Nobody lives here." or "Locked. Nobody's answering.")
		end
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- every piece arrives together, or it can't swing as one
	CollectionService:AddTag(model, kind == "roll" and "RollUp" or "SwingDoor")
	door.prompt = Use.prompt(part, "Open", kind == "roll" and "Gate" or "Door", 0, Enum.KeyCode.E)
	door.prompt.MaxActivationDistance = kind == "roll" and math.max(6, part.Size.X / 2 + 2.5) or 6 -- a wide gate: reach it from anywhere along it
	Use.on(door.prompt, part, function(player)
		toggle(player, model)
	end)
	-- a door behind a shutter (a shop's glass door, KitBuilder Kit.hollow): only there once the shutter is up
	local behind = model:FindFirstChild("Behind")
	local shutter = behind and behind:IsA("ObjectValue") and behind.Value
	if shutter then
		local function sync()
			local up = shutter:GetAttribute("Open") == true
			if door.prompt then
				door.prompt.Enabled = up
			end
			if not up then
				Doors.set(model, false)
			end
		end
		shutter:GetAttributeChangedSignal("Open"):Connect(sync)
		sync()
	end
end

local function scan(root)
	for _, m in root:GetDescendants() do
		if m:IsA("Model") then
			if m.Name == "Door" then
				local slab = m:FindFirstChild("Slab")
				if slab and slab:IsA("BasePart") and slab.CanCollide then -- shop doors already standing open stay that way
					add(m, "swing", slab)
				end
			elseif CollectionService:HasTag(m, "RollUp") then
				add(m, "roll", m:FindFirstChild("Curtain"))
			end
		end
	end
end

function Doors.init()
	-- Homes you rent are opened by Server.Property: anything within reach of a home's door is its door
	local homes = workspace:FindFirstChild("Homes")
	scan(workspace)
	if homes then
		for _, spot in homes:GetChildren() do
			if spot:IsA("BasePart") then
				for _, model in Doors.near(spot.Position, 4) do
					model:SetAttribute("Home", spot.Name)
					Doors.manage(model)
				end
			end
		end
	end
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for model, door in all do
				if door.openedAt and not door.managed and now - door.openedAt > SHUT_AFTER then
					local busy = false
					for _, player in Players:GetPlayers() do
						local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
						if root and (root.Position - door.part.Position).Magnitude < NEAR then
							busy = true
							break
						end
					end
					if busy then
						door.openedAt = now
					else
						Doors.set(model, false)
					end
				end
			end
		end
	end)
end

return Doors
