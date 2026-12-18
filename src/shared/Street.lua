--[[
	Street: night meetups, takeovers and street races (DESIGN.md 13b, part 1). Data only;
	Server.Races runs them, Client.Races moves the other racers and the car doing donuts.
	Redline is race fuel: a car with Redline in the tank (Motors.Boost) is clearly faster,
	which is why racers buy it. Prizes come from Chuy, the organizer. Never bets, never
	putting your car up (DESIGN.md section 14: no gambling of any kind).
	A route is the start line's crossing, then every corner, then the finish (x, z on the
	ground). The crowd and the donuts are at the first crossing; the line is LINE studs up
	the first street.
]]

local V = Vector3.new

local Street = {}

Street.Meets = {
	{ Name = "Ceniza", Where = "the east end of Barrio Ceniza, where the houses stop", Route = { { 1050, -210 }, { 490, -210 }, { 490, 70 }, { 1330, 70 } } },
	{ Name = "Linea", Where = "the back streets of La Línea, by the yards", Route = { { 1190, 210 }, { 490, 210 }, { 490, -350 }, { 1050, -350 } } },
	{ Name = "Belt", Where = "the west end of the Industrial Belt, between the warehouses", Route = { { -1330, -770 }, { -1330, -1330 }, { -1062, -1330 }, { -1062, -490 } } },
	{ Name = "Kingsdale", Where = "Sereno St in Kingsdale, west of Kingsdale Ave", Route = { { -770, -350 }, { -350, -350 }, { -350, 210 }, { -910, 210 } } },
}

Street.LINE = 40 -- studs from the crossing to the start line
Street.Night = { 20.5, 4.5 } -- the clock: meets only happen between these hours
Street.Gap = { 200, 360 } -- real seconds between one meet and the next
Street.Last = 420 -- seconds a meet goes on if the cops don't come
Street.Cops = { 230, 380 } -- seconds in when they do (most nights)
Street.CopOdds = 0.8
Street.Lineup = 25 -- seconds from "I'm in" until the start
Street.Line = 45 -- studs from the start line you have to be, at the wheel, when it starts
Street.Gate = 30 -- studs from a corner that count as making it
Street.Limit = 150 -- seconds before a race is over for whoever hasn't finished
Street.Racers = 2 -- people from the meet who race too
Street.Pace = { 54, 64 } -- their average speed, studs a second (a stock sedan tops out at 78)
Street.Crowd = 8
Street.Prize = { 400, 180, 80 } -- what Chuy hands out: first, second, third
Street.Rep = { 6, 3, 1 } -- street reputation
Street.Buys = { Most = 4, Bonus = 1.25 } -- cans Chuy buys from you each meet, and how much over the street price
Street.Tints = { Color3.fromRGB(150, 30, 34), Color3.fromRGB(34, 36, 40), Color3.fromRGB(220, 214, 200), Color3.fromRGB(40, 70, 120), Color3.fromRGB(96, 104, 60) }

Street.Lines = {
	Invite = { "Meet tonight. %s. Bring something fast.", "Pull up tonight, %s. People are bringing their cars out.", "Something's going on tonight at %s. Come through." },
	Hello = { "You racing or watching?", "Nice night for it. What you driving?", "Keep it moving, the cops drive by here." },
	What = "We take over a street, people show off, and whoever's fastest takes the money. I pay the winners, nobody bets nothing. Cops show up, everybody runs.",
	NoCar = "You gotta be at the wheel, homie. Go get a car.",
	Lined = { "Line up. %d seconds.", "Get to the line. %d." },
	Busy = "They're already going. Next one.",
	Win = { "First place. That's yours.", "Nobody caught you. Here." },
	Place = { "Second. Not bad.", "Third. You'll get them next time." },
	Lost = { "You got smoked.", "Maybe put something in the tank next time." },
	Cans = "Racers been asking for Redline. I'll take %d off you for $%d.",
	NoCans = "You don't have any cans on you.",
	Full = "I'm good on cans tonight.",
	Cops = "Cops! Everybody go!",
	Nothing = "Nothing tonight yet. I'll text you.",
}

-- The route as a smooth line (rounded corners), one point every 4 studs, plus its length.
function Street.path(route)
	local pts = {}
	for _, p in route do
		table.insert(pts, V(p[1], 0, p[2]))
	end
	local first, second = pts[1], pts[2]
	pts[1] = first + (second - first).Unit * Street.LINE -- the start line
	for _ = 1, 3 do -- Chaikin: corners rounded off
		local soft = { pts[1] }
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			table.insert(soft, a:Lerp(b, 0.25))
			table.insert(soft, a:Lerp(b, 0.75))
		end
		table.insert(soft, pts[#pts])
		pts = soft
	end
	local out, length = { pts[1] }, 0
	for i = 2, #pts do
		local a, b = pts[i - 1], pts[i]
		local d = (b - a).Magnitude
		for s = 4, d, 4 do
			table.insert(out, a:Lerp(b, s / d))
		end
		length += d
	end
	table.insert(out, pts[#pts])
	return out, length
end

-- Where a racer is on the path after going that far (flat; the device puts it on the road).
function Street.at(path, distance, side)
	local i = math.clamp(math.floor(distance / 4) + 1, 1, #path - 1)
	local a, b = path[i], path[i + 1]
	local t = math.clamp((distance - (i - 1) * 4) / 4, 0, 1)
	local p = a:Lerp(b, t)
	local dir = (b - a).Magnitude > 0 and (b - a).Unit or V(0, 0, -1)
	return CFrame.lookAt(p, p + dir) * CFrame.new(side or 0, 0, 0)
end

function Street.meet(name)
	for _, m in Street.Meets do
		if m.Name == name then
			return m
		end
	end
	return nil
end

return Street
