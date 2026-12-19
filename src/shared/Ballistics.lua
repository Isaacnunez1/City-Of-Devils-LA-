--[[
	Ballistics: where bullets really go and what they do when they get there. The
	server and your device run the same sums, so what you see is what happened,
	but only the server's answer counts.
]]

local Ballistics = {}

-- How far off a shot can be, in degrees.
--   state = { Aim = 0..1, Speed = studs/s, Air = bool, Crouch = bool, Heat = shots still settling }
function Ballistics.spread(handling, state)
	local s = handling.Spread
	local base = s.Hip + (s.Aim - s.Hip) * state.Aim
	local moving = math.clamp(state.Speed / 9, 0, 2.2) * s.Move * (1 - state.Aim * 0.55)
	local total = base + moving + math.min(state.Heat * s.Bloom, s.BloomMax) * (1 - state.Aim * 0.35)
	if state.Crouch then
		total *= 0.68
	end
	if state.OneHand then -- a long gun held in one hand (a duffel bag in the other)
		total *= 1.45
	end
	return total + (state.Air and s.Air or 0)
end

-- Every pellet's turn away from the middle. Same seed, same pattern.
function Ballistics.pellets(item, spread, seed)
	local rng = Random.new(seed)
	local list = {}
	for i = 1, item.Pellets or 1 do
		local angle, far = rng:NextNumber(0, math.pi * 2), math.sqrt(rng:NextNumber())
		local r = math.rad(spread + (item.Choke or 0)) * far
		list[i] = CFrame.Angles(math.sin(angle) * r, math.cos(angle) * r, 0)
	end
	return list
end

function Ballistics.turn(direction, pellet)
	local up = math.abs(direction.Y) > 0.99 and Vector3.zAxis or Vector3.yAxis
	return (CFrame.lookAlong(Vector3.zero, direction, up) * pellet).LookVector
end

-- Falloff = { full damage up to, weakest from, weakest }
function Ballistics.damage(item, part, distance)
	local base = item.Damage
	if part == "Head" then
		base = item.HeadDamage
	elseif part == "Limb" then
		base = item.LimbDamage
	end
	local f = item.Falloff
	if f then
		base *= 1 - (1 - f[3]) * math.clamp((distance - f[1]) / (f[2] - f[1]), 0, 1)
	end
	return base
end

return Ballistics
