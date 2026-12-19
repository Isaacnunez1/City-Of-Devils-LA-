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
Street.Lineup = 35 -- seconds from "I'm in" until the start
Street.Line = 45 -- studs from the start line you have to be, at the wheel, when it starts
Street.Gate = 30 -- studs from a corner that count as making it
Street.Limit = 150 -- seconds before a race is over for whoever hasn't finished
Street.Racers = 2 -- people from the meet who race too
Street.Pace = { 54, 64 } -- their average speed, studs a second (a stock sedan tops out at 78)
Street.Show = { On = { 13, 20 }, Off = { 7, 11 } } -- seconds the car in the middle spins, and rests while people talk
Street.Prize = { 400, 180, 80 } -- what Chuy hands out: first, second, third
Street.Rep = { 6, 3, 1 } -- street reputation
Street.Buys = { Most = 4, Bonus = 1.25 } -- cans Chuy buys from you each meet, and how much over the street price
Street.Tints = { Color3.fromRGB(150, 30, 34), Color3.fromRGB(34, 36, 40), Color3.fromRGB(220, 214, 200), Color3.fromRGB(40, 70, 120), Color3.fromRGB(96, 104, 60) }

Street.Lines = {
	Invite = { "Meet tonight. %s. Bring something fast.", "Pull up tonight, %s. People are bringing their cars out.", "Something's going on tonight at %s. Come through." },
	Hello = { "You racing or watching?", "Nice night for it. What you driving?", "Keep it moving, the cops drive by here." },
	What = "We take over a street, people show off, and whoever's fastest takes the money. I pay the winners, nobody bets nothing. Cops show up, everybody runs.",
	NoCar = "You want in, bring a car and park it here. Then talk to me.",
	Lined = { "Get in your car and line up. %d seconds.", "You're in. Be at the line, at the wheel. %d seconds." },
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

-- The people who come (Server.Crowd): names, and what they say.
Street.People = {
	Ring = 11, -- around the crossing, plus four by the parked cars
	Names = {
		him = { "Turbo", "Lil Ray", "Cheeto", "Danny", "Vic", "Monty", "Kike", "Flaco", "Dre", "Sonny", "Boogie", "Ghost", "Tiny", "Mario", "Quan" },
		her = { "Jazz", "Vero", "Kiki", "Lupe", "Nessa", "Dani", "Star", "Monique", "Gabi", "Trina" },
	},
	Says = { -- while they're doing it
		Cheer = { "Yeeeah!", "Do it again!", "Let's go!", "Ohhh!", "Burn 'em up!", "That's what I'm talking about!" },
		Clap = { "Okay, okay!", "That was clean.", "Keep it going!" },
		Film = { "I'm getting all of this.", "Somebody move, you're in my shot.", "This one's going up tonight." },
		Phone = { "My battery's at four percent.", "My mom's calling. Not now.", "Look at this one I got." },
		Point = { "Look at the back tires!", "Too close to that curb.", "Right there, look!" },
		Groove = { "Turn that up!", "This my song.", "I love this station." },
		Wipe = { "Who touched my hood?", "Dust. Everywhere, dust." },
	},
	Chats = {
		{ "They're gonna blow that motor.", "You said that last week. It's still running.", "Barely." },
		{ "You drive here?", "I took the bus.", "To a car meet?" },
		{ "Those tires new?", "They were this morning." },
		{ "Who's got next?", "Not me. I got work at six." },
		{ "What'd you do to it?", "Intake, exhaust. And a lot of prayer." },
		{ "Last time the cops came in from both sides.", "That's why I park facing out." },
		{ "Your brother still got that truck?", "He sold it. Then he bought it back.", "For more?", "For more." },
		{ "You racing tonight?", "With what? You seen my car?" },
		{ "Put Redline in it and it flies.", "Put Redline in it and it's a different car." },
		{ "I almost had first last time.", "You were fourth.", "Almost." },
		{ "Whose music is that?", "Mine. You want to complain?", "Nah. Turn it up." },
		{ "My neighbor called the cops on my exhaust.", "Your exhaust called the cops on your exhaust." },
		{ "You hungry? Taco truck after this?", "You buying?" },
		{ "I'd be out there if I had my clutch.", "You been saying clutch since summer." },
	},
	Hey = { "What's good. First time out here?", "Stay back from the circle, they slide wide.", "Hey, you made it.", "Where your car at?" },
	Hello = {
		Owner = { "Don't lean on it.", "You like it? Took me two years.", "Hey. Look all you want, just don't touch." },
		Film = { "Hold up, I'm recording. Okay, what's up?", "You trying to be in the video?" },
		Fan = { "You see that last one?", "What's up. Good crowd tonight.", "I come every time. Better than TV." },
		Won = { "You're the one who took first! That was crazy.", "First place! You gotta tell me what's in that tank." },
		Raced = { "I saw you out there. You were right there with them.", "Respect for lining up. Most people just talk." },
	},
	Answers = {
		yours = { "All mine. Every dent too.", "Paid it off in March. Crashed it in April. Fixed it in May.", "It was my uncle's. He'd cry if he saw what I do with it.", "Mine and the bank's." },
		video = { "Got the whole thing. Got my thumb in it too.", "Yeah. Spin yours out there and I'll get that too. People love that.", "I got six videos and zero space left." },
		fast = { "Whoever's got Redline in the tank. Memo buys it, so you know they're running it.", "Two regulars. They're good, but they're not that good.", "Talk to Memo by the line. Bring a car and he'll put you in.", "Not the one who says they are. Never that one." },
	},
	Cops = {
		Soon = { "Scanner's talking. I'd say any minute now.", "Saw one roll by real slow. I'm parked facing out.", "It's about that time. I wouldn't start a race right now." },
		Quiet = { "Not yet. You got time.", "Nah, we're good for a while.", "Quiet so far. Don't jinx it." },
	},
	Cars = { -- what they think of yours, by kind (Shared.Motors)
		Wreck = { "What happened to that thing?", "That's not a car, that's a police report.", "You drove that here? On purpose?" },
		Redline = { "That's Redline I smell. You came to win.", "Okay, that tank's not regular gas. I see you." },
		Beater = { "It runs. That counts.", "My first one looked just like that. Loud?", "Ugly and fast is still fast." },
		Sedan = { "Clean. Nobody expects the sedan.", "A Merit? My tía has one. Yours sounds better." },
		Pickup = { "Back end's light. That thing'll spin all day.", "A truck! Do a donut, please." },
		Suv = { "You bring the whole family?", "Big. Don't take the corners like you mean it." },
		Van = { "You delivering something?", "A van. I respect the confidence." },
		Any = { "You racing that?", "Okay. I see you.", "That's different. I like it." },
	},
	Cop = { "We're just hanging out, officer.", "Nobody's doing anything.", "That mark was there already." },
	Armed = { "Whoa. Put that up, it's not that kind of night.", "Hey, hey. Nobody's beefing here.", "Not here. We came for the cars." },
	Dodge = { "Yo! Watch it!", "People standing here!", "Are you crazy?!", "Brakes! Use your brakes!" },
	Donut = { "Ohhh! Who is that?!", "Again! Again!", "Okay, they can drive!", "Somebody tell me you filmed that!" },
	Start = { "Go go go!", "Here we go!", "Get it!" },
	First = { "That's first place right there!", "Nobody even came close!", "Run that back!" },
	Placed = { "You got paid! Good run!", "That was close!", "Almost had it!" },
	Lost = { "Hey, you showed up. Next time.", "It's cool. Get some Redline.", "At least you finished!" },
	Next = { "Who's next?", "Let it cool down!", "Those tires are gone." },
	Run = { "Cops! Go!", "Go, go, go!", "Where'd I park?!", "Every time, man!" },
	Later = { "Alright. Enjoy it.", "Later.", "Stick around, it gets better." },
	Bye = { "Alright, I'm out.", "Be safe.", "Same time next week.", "Drive slow. Or don't." },
}

-- How far round the car doing donuts has turned, t seconds into a run that lasts `last` (radians).
-- It winds up and slows down instead of switching on and off.
function Street.spun(t, last)
	local speed, ease = 1.6, 1.6
	t = math.clamp(t, 0, last)
	if t < ease then
		return speed * t * t / (2 * ease)
	elseif t < last - ease then
		return speed * (t - ease / 2)
	end
	return speed * (last - ease) - speed * (last - t) ^ 2 / (2 * ease)
end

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
