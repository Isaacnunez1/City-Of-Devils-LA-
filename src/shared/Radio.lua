--[[
	Radio: the car radio stations (DESIGN.md 13b, part 5). Every station runs on the server
	clock, the same for everybody: two people in the same car, or a car rolling past with the
	windows down, hear the same song at the same second. After every few songs the DJ talks
	(Client.Radio speaks it with AudioTextToSpeech), about the city: what Server.Radio heard
	about (raids, takeovers, street meets, fires), the weather, the hour, or just talk.
	Music: only Roblox's licensed library (APM Music and DistroKid uploads in the Creator Store).
	  Tracks = { asset id, seconds long }. Voice = an AudioTextToSpeech VoiceId.
	A car's model attribute Radio = the station number it's on (none = off).
]]

local Radio = {}

Radio.Stations = {
	{
		Name = "The Block", Freq = "89.1", Dj = "Cuete", Voice = "5",
		Tracks = {
			{ 128563409090413, 129.4 }, { 92774322259700, 120.7 }, { 104710949810835, 98.6 },
			{ 91156323239170, 126.7 }, { 128130187183528, 242.2 }, { 9044508438, 128.1 },
		},
		Hello = { "Eighty nine point one, The Block. Cuete on the board.", "You're locked in to The Block. Turn it up, roll the windows down." },
		Talk = {
			"If you can hear me, your speakers still work. That's more than I can say for my car.",
			"Shout out to everybody stuck on the R7 right now. You're not going nowhere. Might as well listen.",
			"Somebody keeps tagging my name on the overpass. I didn't ask for that. I appreciate it, though.",
			"Rent went up again on Morales Row. They fixed nothing. Just the rent.",
			"Big love to the taco spot on Flats Plaza. Feeding the whole hood at two in the morning.",
		},
	},
	{
		Name = "Lowrider Oldies", Freq = "106.3", Dj = "Old Man Ruben", Voice = "3",
		Tracks = {
			{ 1840686609, 197.4 }, { 1836526638, 148.1 }, { 1839181628, 144.3 },
			{ 1836568532, 173.4 }, { 1846142716, 150.0 }, { 1836684482, 135.4 },
		},
		Hello = { "One oh six point three. Lowrider Oldies. This is Ruben, take it slow.", "Oldies on a Sunday, oldies every day. Ruben here." },
		Talk = {
			"I had a sixty four with gold wires once. The tow yard has it now. Long story.",
			"To the young guys burning rubber at Kingsdale: slow down, mijo. Let people see the paint.",
			"Your abuela's listening to this station. Be nice.",
			"Back in my day the only thing on Cypress Row was a gas station and a dog. Same dog, I think.",
			"Low and slow, that's the rule. Anybody can go fast.",
		},
	},
	{
		Name = "Radio Ceniza", Freq = "101.5", Dj = "La Guera", Voice = "6",
		Tracks = {
			{ 140621779714208, 240.0 }, { 138025604880384, 248.4 }, { 9048582508, 155.7 },
			{ 94498805031789, 189.1 }, { 140436375113544, 195.7 }, { 133914514568153, 165.5 },
		},
		Hello = { "Radio Ceniza, one oh one point five. La Guera with you, from Calle Ceniza to the border.", "Cumbia all night on Radio Ceniza. Dance in your car, nobody's looking." },
		Talk = {
			"Saludos to everybody working the late shift at the port. We see you.",
			"The church on Ceniza is doing tamales Saturday. Get there early, they go fast.",
			"If the line at the checkpoint is long tonight, this one's for you.",
			"My cousin says the pupusas in Jade Row are better than ours. My cousin is wrong.",
			"Somebody called in, said the bus never came. The bus never comes, mija.",
		},
	},
	{
		Name = "Night Shift", Freq = "94.7", Dj = "Mona", Voice = "4",
		Tracks = {
			{ 140277562613590, 132.8 }, { 136228570470406, 137.8 }, { 119721983234750, 164.3 },
			{ 100001805913571, 211.6 }, { 75094043560596, 314.9 },
		},
		Hello = { "Ninety four point seven, Night Shift. Mona here. Keep your eyes on the road.", "Night Shift. Quiet music for loud streets." },
		Talk = {
			"Downtown's all lit up and nobody's home. Strange city.",
			"If you're driving home from work right now, you made it through another one.",
			"The fog's rolling in off the port. Lights on, people.",
			"Somebody asked if I ever sleep. Sometimes. In the parking lot.",
			"Hills look nice from down here. Never been up there. Don't think they want me.",
		},
	},
}

Radio.Every = 2 -- songs between DJ breaks
Radio.Break = 16 -- seconds a DJ break takes
Radio.Hear = 70 -- studs: past this you don't hear a car's radio from outside
Radio.News = 600 -- seconds a story stays on the air

-- What a station is playing at server time t: ("song", track, seconds in) or ("talk", break number, seconds in).
local loops = {}
local function loopOf(i)
	if not loops[i] then
		local station, parts, total = Radio.Stations[i], {}, 0
		for n, track in station.Tracks do
			table.insert(parts, { "song", n, total, track[2] })
			total += track[2]
			if n % Radio.Every == 0 or n == #station.Tracks then
				table.insert(parts, { "talk", n, total, Radio.Break })
				total += Radio.Break
			end
		end
		loops[i] = { parts = parts, total = total }
	end
	return loops[i]
end

function Radio.at(i, t)
	local loop = loopOf(i)
	local turn = math.floor((t + i * 977) / loop.total) -- stations don't start together
	local into = (t + i * 977) % loop.total
	for _, part in loop.parts do
		if into < part[3] + part[4] then
			if part[1] == "song" then
				return "song", Radio.Stations[i].Tracks[part[2]], into - part[3]
			end
			return "talk", turn * 100 + part[2], into - part[3]
		end
	end
	return "talk", turn * 100, 0
end

return Radio
