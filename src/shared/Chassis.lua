--[[
	Chassis: how a car sits on its wheels. Four springs, four tires and the
	weight on top. Your own device runs it while you drive (so it answers right
	away) and the server runs it to roll an empty car to a stop.
]]

local Motors = require(script.Parent.Motors)

local Chassis = {}

local V3, UP = Vector3.new, Vector3.yAxis
local TRAVEL = 1 -- studs the springs can move
local GRAVITY = workspace.Gravity
local HILL = 0.7 -- how much of a hill's pull the engine makes up for, when you're on the gas

-- model = a car built by Server.Cars
function Chassis.new(model)
	local def = Motors.Kinds[model:GetAttribute("Kind")]
	local root = model:WaitForChild("Chassis", 10)
	if not def or not root then
		return nil
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local _, radius, track, front, back = table.unpack(def.Wheel)
	local top = radius + TRAVEL - def.Low[4] -- measured from the middle of the low box
	local wheels = {}
	for i, at in { V3(-track, top, front), V3(track, top, front), V3(-track, top, back), V3(track, top, back) } do
		at -= V3(0, 0, def.Low[5])
		wheels[i] = { at = at, front = i <= 2, squeeze = 0.5, slip = 0 }
	end
	return { model = model, root = root, def = def, params = params, wheels = wheels, radius = radius, steer = 0, speed = 0, skid = 0, ground = 0 }
end

-- Everybody riding in it, so the springs don't push off somebody's head.
function Chassis.ignore(car, characters)
	local list = { car.model }
	for _, character in characters do
		table.insert(list, character)
	end
	car.params.FilterDescendantsInstances = list
end

-- Where each wheel is, for drawing. Works for cars somebody else is driving too.
function Chassis.look(car)
	local cf = car.root.CFrame
	local reach = car.radius + TRAVEL * 1.5
	for _, wheel in car.wheels do
		local hit = workspace:Raycast(cf * wheel.at, -cf.UpVector * reach, car.params)
		wheel.squeeze = hit and math.clamp(reach - hit.Distance, 0, TRAVEL) or 0
	end
end

-- go: -1 to 1, turn: -1 (left) to 1, hand: handbrake, weight: 0 to 1 how full the trunk is
function Chassis.step(car, go, turn, hand, weight, dt)
	dt = math.min(dt, 1 / 30)
	local root, def = car.root, car.def
	local cf, mass = root.CFrame, root.AssemblyMass
	local velocity = root.AssemblyLinearVelocity
	local speed = velocity:Dot(cf.LookVector)
	car.speed = speed
	local quarter = mass / 4
	local hurt = car.model:GetAttribute("Hurt") or 0 -- Server.Cars keeps track of it
	local weak = math.clamp((hurt - Motors.Damage.Weak) / (100 - Motors.Damage.Weak), 0, 1)
	if hurt >= 100 and go * speed >= -1 then
		go = 0 -- the engine's done: all you can do is brake
	elseif weak > 0 and math.abs(speed) > 4 then
		turn = math.clamp(turn + weak * 0.1, -1, 1) -- pulls to the right, where it got hit
	end
	local stiff, damp = quarter * GRAVITY / (TRAVEL * 0.5), 0
	damp = 2 * 0.42 * math.sqrt(stiff * quarter)

	local kick = car.kick or 1 -- burning Redline
	local top, pull = def.Top * kick * (1 - weak * 0.4), def.Pull * (1 + (kick - 1) * Motors.Boost.Pull) * (1 - weak * 0.5)

	-- the faster you go, the less the wheel turns
	local most = math.rad(def.Turn) / (1 + (math.abs(speed) / 34) ^ 1.6)
	local goal = -turn * most
	local rate = (math.abs(goal) < math.abs(car.steer) and 3.6 or 2) * dt
	car.steer += math.clamp(goal - car.steer, -rate, rate)

	local reach = car.radius + TRAVEL * 1.5
	local grounded, sliding = 0, 0
	for _, wheel in car.wheels do
		local from = cf * wheel.at
		local hit = workspace:Raycast(from, -cf.UpVector * reach, car.params)
		if not hit then
			wheel.squeeze = math.max(wheel.squeeze - dt * 6, 0)
			wheel.slip = 0
			continue
		end
		grounded += 1
		wheel.squeeze = math.clamp(reach - hit.Distance, 0, TRAVEL)
		local at = root:GetVelocityAtPosition(hit.Position)
		local load = wheel.squeeze * stiff - at:Dot(cf.UpVector) * damp
		if wheel.squeeze > TRAVEL * 0.92 then
			load += quarter * GRAVITY * 1.4 -- down on the stops
		end
		load = math.clamp(load, 0, quarter * GRAVITY * 4)

		local ahead = cf.LookVector
		if wheel.front then
			ahead = CFrame.fromAxisAngle(cf.UpVector, car.steer):VectorToWorldSpace(ahead)
		end
		ahead = (ahead - hit.Normal * ahead:Dot(hit.Normal)).Unit
		local side = ahead:Cross(hit.Normal)
		local along, across = at:Dot(ahead), at:Dot(side)

		local grip = def.Grip * load * (hit.Material == Enum.Material.Asphalt and (hit.Instance:GetAttribute("Wet") and 0.82 or 1) or (hit.Material == Enum.Material.Grass or hit.Material == Enum.Material.Ground) and 0.72 or 0.95)
		local lateral = -across * quarter * 15 + quarter * GRAVITY * side.Y -- tires hold a car across a slope
		local hold = quarter * GRAVITY * ahead.Y * math.clamp(1.5 - math.abs(along) / 3, 0, 1) -- and one that's stopped stays stopped
		local push = 0
		if hand and not wheel.front then
			grip *= 0.62
			push = -math.clamp(along * quarter * 10, -mass * def.Stop * 0.3, mass * def.Stop * 0.3) + hold * 2
		elseif go > 0 and speed > -2 then
			local left = 1 - math.clamp(speed / top, 0, 1) ^ 2
			push = quarter * pull * (1 - weight * 0.35) * go * left * (1 + math.max(0, 1 - math.abs(speed) / 16) * 0.35)
			-- low gears: going up a hill on the gas, the engine takes most of the hill (Roblox gravity is strong)
			push += quarter * GRAVITY * math.max(ahead.Y, 0) * HILL * go
		elseif go < 0 and speed < 2 then
			push = quarter * def.Pull * 0.8 * go * (1 - math.clamp(-speed / def.Back, 0, 1) ^ 2)
		elseif go ~= 0 then
			push = -math.clamp(along * quarter * 12, -quarter * def.Stop, quarter * def.Stop) * math.abs(go)
		else
			push = -math.clamp(along * quarter * 8, -quarter * 7, quarter * 7) + hold -- rolling to a stop
		end
		local total = math.sqrt(lateral * lateral + push * push)
		wheel.slip = math.max(total / math.max(grip, 1) - 1, 0)
		if total > grip then
			lateral, push = lateral * grip / total, push * grip / total
			if math.abs(across) > 5 or hand or math.abs(along) > 12 and go < 0 then
				sliding += 1
			end
		end
		root:ApplyImpulseAtPosition(hit.Normal * load * dt, from)
		-- pushed a little above the road, so it leans instead of rolling over
		root:ApplyImpulseAtPosition((side * lateral + ahead * push) * dt, hit.Position + cf.UpVector * (def.Low[4] - 0.1) * 0.72)
	end
	car.ground = grounded
	local skid = sliding / 4 * math.clamp((velocity.Magnitude - 7) / 14, 0, 1)
	car.skid += (skid - car.skid) * math.min(dt * 10, 1)
	if grounded == 0 then -- in the air it keeps itself mostly level
		local tip = cf.UpVector:Cross(UP)
		root:ApplyAngularImpulse((tip * 14 - root.AssemblyAngularVelocity * 1.2) * mass * dt * 4)
	end
	root:ApplyImpulse(-velocity * velocity.Magnitude * mass * 0.0006 * dt) -- wind
end

return Chassis
