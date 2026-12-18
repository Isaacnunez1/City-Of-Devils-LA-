--[[
	Objects: ordinary things on the street you can use. Sit on a bench, dig through
	the trash. Each kind is a small function that finds its objects on the map.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Items = require(ReplicatedStorage.Shared.Items)
local Inventory = require(script.Parent.Inventory)
local Lives = require(script.Parent.Lives)
local Remotes = require(script.Parent.Remotes)
local Residents = require(script.Parent.Residents)
local Use = require(script.Parent.Use)

local Objects = {}

local rng = Random.new()

-- Benches -----------------------------------------------------------------------------
local benches = {} -- each one keeps its "Sit" prompt right

local function bench(spot, parent)
	local seat = Instance.new("Seat")
	seat.Name, seat.Size, seat.Transparency = "SitHere", Vector3.new(1.6, 0.4, 1.4), 1
	seat.Anchored, seat.CanCollide, seat.CanQuery, seat.CanTouch = true, false, false, false
	local hips = CFrame.lookAlong(Vector3.new(spot.seat.X, spot.pos.Y + Config.SeatHeight, spot.seat.Z), spot.look)
	seat.CFrame = hips * CFrame.new(0, -1.2, 0)
	seat.Parent = parent or workspace.City
	local prompt = Use.prompt(seat, "Sit", "")
	prompt.MaxActivationDistance = 4.5
	local sitting
	Use.on(prompt, seat, function(player)
		local character = player.Character
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if seat.Occupant or humanoid.Sit or spot.user and spot.user.there then
			return
		end
		spot.user = player -- a neighbor on their way here finds another one
		seat:Sit(humanoid)
	end)
	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = seat.Occupant
		if sitting then
			sitting:SetAttribute("Seated", nil)
			local who = sitting
			task.delay(0.1, function() -- up and away from it, not standing on the bench
				local them = who.Parent and who:FindFirstChildOfClass("Humanoid")
				if them and not them.Sit and (who:GetPivot().Position - hips.Position).Magnitude < 3 then
					who:PivotTo(hips.Rotation + Vector3.new(spot.pos.X, hips.Y + 0.15, spot.pos.Z))
				end
			end)
			sitting = nil
		end
		if humanoid then
			local weld = seat:FindFirstChild("SeatWeld")
			if weld then
				weld.C0, weld.C1 = seat.CFrame:ToObjectSpace(hips), CFrame.identity
			end
			sitting = humanoid.Parent
			sitting:SetAttribute("Seated", true) -- Client.Bodies does the rest
		elseif typeof(spot.user) == "Instance" then
			spot.user = nil
		end
	end)
	return function() -- no "Sit" on somebody's lap
		if not seat.Parent then
			if sitting then
				sitting:SetAttribute("Seated", nil)
				sitting = nil
			end
			return false
		end
		prompt.Enabled = not seat.Occupant and not (spot.user and spot.user.there)
	end
end

-- Trash ---------------------------------------------------------------------------------
-- { how likely, what you find, how many }. Cash is in dollars.
local FOUND = {
	{ 46 }, { 18, "EmptyCan", { 1, 3 } }, { 12, "Cash", { 1, 4 } }, { 6, "Water", { 1, 1 } }, { 5, "Chips", { 1, 1 } },
	{ 4, "Cash", { 5, 20 } }, { 3, "Bandage", { 1, 1 } }, { 3, "Record4", { 1, 1 } }, { 2, "Flashlight", { 1, 1 } }, { 1, "Shoes1", { 1, 1 } },
}
local NOTHING = { "Just trash.", "Nothing. And now your hands smell.", "Somebody already went through this one.", "Rats got it all." }

local function roll()
	local total = 0
	for _, entry in FOUND do
		total += entry[1]
	end
	local at = rng:NextNumber(0, total)
	for _, entry in FOUND do
		at -= entry[1]
		if at <= 0 then
			return entry
		end
	end
	return FOUND[1]
end

local function trash(model, hold)
	local part = model:FindFirstChildWhichIsA("BasePart", true)
	if not part then
		return
	end
	local prompt = Use.prompt(part, "Dig through it", "", hold)
	prompt.MaxActivationDistance = 6
	local day
	prompt.PromptButtonHoldBegan:Connect(function()
		Remotes.WorldSound:FireAllClients("Rummage", part.Position)
	end)
	Use.on(prompt, part, function(player)
		Residents.remark(part.Position, 16, Lives.Trash)
		local today = workspace:GetAttribute("Day")
		local found = day ~= today and roll() or FOUND[1]
		day = today
		local what = found[2]
		if not what then
			Remotes.notify(player, NOTHING[rng:NextInteger(1, #NOTHING)])
			return
		end
		local count = rng:NextInteger(found[3][1], found[3][2])
		if what == "Cash" then
			Inventory.addCash(player, count, "Found in the trash")
		else
			count = math.min(count, Inventory.room(player, what))
			if count < 1 then
				Remotes.notify(player, "You can't carry any more.")
				return
			end
			Inventory.addGoods(player, what, count)
			Remotes.notify(player, Items[what].Name .. (count > 1 and " x" .. count or "") .. ". Still good.")
		end
	end)
end

-- Somewhere to sit on anything (Machines: a couch in your place). spot = { pos = the floor under it,
-- seat = where the hips go (X, Z), look = the way you face }. Goes away with the parent.
function Objects.seat(spot, parent)
	table.insert(benches, bench(spot, parent))
end

function Objects.init()
	for _, spot in Residents.seats() do
		table.insert(benches, bench(spot))
	end
	for _, thing in workspace.City:GetDescendants() do
		if thing:IsA("Model") and thing.Name == "TrashCan" then
			trash(thing, 2.2)
		elseif thing:IsA("Model") and thing.Name == "Dumpster" then
			trash(thing, 3.5)
		end
	end
	task.spawn(function()
		while true do
			for i = #benches, 1, -1 do
				if benches[i]() == false then
					table.remove(benches, i)
				end
			end
			task.wait(0.5)
		end
	end)
end

return Objects
