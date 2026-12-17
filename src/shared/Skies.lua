--[[
	Skies: every kind of weather in Los Diablos. Server.Weather picks one,
	Client.Sky paints it and Client.Rain makes it fall. To change how a day looks
	or add a new kind, change it here.

	Odds   = how likely, by time of day: { morning, day, evening, night }
	Hours  = { shortest, longest } it lasts, in game hours
	Cover, Thick, Cloud  = how much sky the clouds take, how dense, their color
	Fog    = how soon things fade into the distance (0.3 is a normal smoggy day)
	Haze   = added to the time of day's own haze
	Tint, TintBy = pulls the haze toward this color, and how far
	Sun    = sunlight and moonlight, 1 is normal     Shade = light in the shadows
	Color  = added to how much color there is (minus is greyer)
	Gloom  = 0..1 how dark it feels. Above 0.5 the street lamps come on
	Rain, Wind, Litter = 0..1
]]

local rgb = Color3.fromRGB

return {
	Smog = { -- most days
		Odds = { 4, 8, 7, 6 }, Hours = { 6, 12 },
		Cover = 0.8, Thick = 0.5, Cloud = rgb(156, 148, 138), Fog = 0.32, Haze = 0, Tint = rgb(206, 160, 126), TintBy = 0,
		Sun = 1, Shade = 1, Color = 0, Gloom = 0, Rain = 0, Wind = 0.15, Litter = 0.1,
	},
	Clear = { -- rare: the wind took the smog away and you can see the hills
		Odds = { 2, 3, 3, 3 }, Hours = { 4, 9 },
		Cover = 0.64, Thick = 0.34, Cloud = rgb(184, 178, 170), Fog = 0.27, Haze = -0.45, Tint = rgb(176, 176, 180), TintBy = 0.35,
		Sun = 1.15, Shade = 0.94, Color = -0.06, Gloom = 0, Rain = 0, Wind = 0.25, Litter = 0.15,
	},
	Marine = { -- grey fog off the ocean, until the sun burns it away
		Odds = { 7, 0.5, 1, 3 }, Hours = { 3, 6 },
		Cover = 0.97, Thick = 0.75, Cloud = rgb(138, 140, 142), Fog = 0.47, Haze = 1.2, Tint = rgb(158, 150, 144), TintBy = 0.85,
		Sun = 0.5, Shade = 1.02, Color = -0.1, Gloom = 0.35, Rain = 0, Wind = 0.1, Litter = 0,
	},
	Overcast = {
		Odds = { 3, 3, 3, 3 }, Hours = { 4, 9 },
		Cover = 0.96, Thick = 0.85, Cloud = rgb(112, 110, 110), Fog = 0.34, Haze = 0.3, Tint = rgb(136, 136, 138), TintBy = 0.7,
		Sun = 0.55, Shade = 0.92, Color = -0.08, Gloom = 0.4, Rain = 0, Wind = 0.35, Litter = 0.2,
	},
	Drizzle = {
		Odds = { 1.5, 1, 1, 1.5 }, Hours = { 3, 6 },
		Cover = 1, Thick = 0.85, Cloud = rgb(104, 104, 106), Fog = 0.39, Haze = 0.7, Tint = rgb(132, 128, 126), TintBy = 0.85,
		Sun = 0.4, Shade = 0.88, Color = -0.12, Gloom = 0.55, Rain = 0.3, Wind = 0.25, Litter = 0,
	},
	Rain = {
		Odds = { 1, 1, 1.4, 1.6 }, Hours = { 3, 7 },
		Cover = 1, Thick = 1, Cloud = rgb(82, 83, 87), Fog = 0.44, Haze = 1, Tint = rgb(110, 108, 110), TintBy = 0.92,
		Sun = 0.28, Shade = 0.8, Color = -0.15, Gloom = 0.75, Rain = 0.75, Wind = 0.5, Litter = 0,
	},
	Storm = {
		Odds = { 0.3, 0.4, 0.7, 0.8 }, Hours = { 2, 4 },
		Cover = 1, Thick = 1, Cloud = rgb(56, 57, 62), Fog = 0.47, Haze = 1.2, Tint = rgb(76, 80, 88), TintBy = 0.95,
		Sun = 0.15, Shade = 0.68, Color = -0.18, Gloom = 1, Rain = 1, Wind = 0.9, Litter = 0, Thunder = true,
	},
	HotWind = { -- dry wind off the desert: dust, orange light, everybody on edge
		Odds = { 1, 2, 2, 1 }, Hours = { 5, 10 },
		Cover = 0.5, Thick = 0.35, Cloud = rgb(190, 150, 112), Fog = 0.38, Haze = 1.4, Tint = rgb(238, 116, 72), TintBy = 0.8,
		Sun = 0.95, Shade = 0.98, Color = 0.02, Gloom = 0, Rain = 0, Wind = 1, Litter = 1,
	},
}
