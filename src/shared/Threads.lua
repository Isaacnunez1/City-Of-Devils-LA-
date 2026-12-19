--[[
	Threads: everything you can wear, and what it costs. Slots go on in this order:
	Shoes, Bottom, Top, Layer, Over (a vest), Gloves, and then Hat, Mask, Carry, Chain and Hair.
	  Parts  = the catalog pieces it's made of
	  Sleeve = colour of the sleeve you see in first person (nil = bare arms)
	  Shod   = pants that come with their own shoes
	  Hood   = covers hair and hats
	  Full   = a mask over the whole head: covers hair and hats
	  Loose  = a hat that long hair hangs out of (Hangs = hair that does)
	  Plain  = its own picture comes off (a logo on it) and it's plain cloth in this colour
	  Tint   = dyed this colour (HoodTint = the hood, when it's its own piece)
	  Called = what the catalog calls it, when two pieces of the same kind are worn at once
	  Closed = zipped or pulled over: no shirt underneath, so it sits close to the body
	  Hands  = full gloves: the hands themselves go this colour, and they leave no fingerprints
	  Own    = our own model in ServerStorage.Wear, on the head (from tools/build_wear.luau)
	  Bare   = what this turns into when there's no hood over it
	  Holds  = a bag: how many pounds of things go in it, on top of your pockets (Server.Crates)
	  Start  = what people down here already have on
]]

local rgb = Color3.fromRGB

local function pair(left, right)
	return { { left, "LeftShoe" }, { right, "RightShoe" } }
end
local function one(id, kind)
	return { { id, kind } }
end

local Threads = {
	Slots = { "Shoes", "Bottom", "Top", "Layer", "Over", "Gloves", "Hat", "Mask", "Carry", "Chain", "Hair" },
	Items = {
		-- Shoes
		Slides = { Slot = "Shoes", Name = "Slides and socks", Price = 10, Parts = pair(128623061036928, 128174516701494), Start = true },
		OldSneakers = { Slot = "Shoes", Name = "Worn grey sneakers", Price = 20, Parts = pair(7193165925, 7193166879), Start = true },
		BlackKicks = { Slot = "Shoes", Name = "Scuffed black sneakers", Price = 25, Parts = pair(131151355602923, 139251884094327), Start = true },
		DutyBoots = { Slot = "Shoes", Name = "Black duty boots", Price = 0, Parts = pair(131151355602923, 139251884094327), Tint = rgb(34, 34, 37), Duty = true },
		CanvasHighs = { Slot = "Shoes", Name = "Black canvas high-tops", Price = 45, Parts = pair(95560295830764, 90262301119541), Start = true },
		WhiteCanvas = { Slot = "Shoes", Name = "White canvas high-tops", Price = 45, Parts = pair(95506040116996, 94033929154650) },
		BlackSocks = { Slot = "Shoes", Name = "Black sneakers, white socks", Price = 90, Parts = pair(88729204668152, 88425709000032) },
		WhiteSocks = { Slot = "Shoes", Name = "White sneakers, white socks", Price = 95, Parts = pair(99544832767469, 103233389943683) },
		WhiteLows = { Slot = "Shoes", Name = "Clean white lows", Price = 160, Parts = pair(9482987287, 9482991343) },
		WhiteHighs = { Slot = "Shoes", Name = "Fresh white high-tops", Price = 280, Parts = pair(9542380884, 9542391112) },
		RedBlacks = { Slot = "Shoes", Name = "Red and black high-tops", Price = 320, Parts = pair(91383359809519, 92730315069643) },

		-- Bottoms
		RipBlue = { Slot = "Bottom", Name = "Ripped blue jeans", Price = 45, Parts = one(118115438818042, "Pants") },
		RipGrey = { Slot = "Bottom", Name = "Shredded black jeans", Price = 55, Parts = one(78352908902497, "Pants") },
		RipDark = { Slot = "Bottom", Name = "Ripped dark jeans", Price = 55, Parts = one(74568004986179, "Pants") },
		RedSweats = { Slot = "Bottom", Name = "Red sweatpants", Price = 65, Parts = one(107677980027566, "Pants"), Tint = rgb(196, 44, 40) },
		WineSweats = { Slot = "Bottom", Name = "Dark red sweatpants", Price = 65, Parts = one(107677980027566, "Pants"), Tint = rgb(128, 40, 46) },
		GreyJeans = { Slot = "Bottom", Name = "Faded grey baggy jeans", Price = 30, Parts = one(15714392030, "Pants"), Start = true },
		StainJeans = { Slot = "Bottom", Name = "Stained black jeans", Price = 20, Parts = one(15715415144, "Pants"), Start = true },
		GreySweats = { Slot = "Bottom", Name = "Grey sweatpants", Price = 25, Parts = one(107677980027566, "Pants"), Start = true },
		BlackSweats = { Slot = "Bottom", Name = "Black sweatpants", Price = 25, Parts = one(126135883970838, "Pants"), Start = true },
		BlackJorts = { Slot = "Bottom", Name = "Black baggy jorts", Price = 35, Parts = one(78910671422828, "Shorts"), Start = true },
		BlueJorts = { Slot = "Bottom", Name = "Blue baggy jorts", Price = 35, Parts = one(127865893104781, "Shorts"), Start = true },
		SagBlue = { Slot = "Bottom", Name = "Sagging blue jeans", Price = 60, Parts = one(102662145005516, "Pants") },
		SagBlack = { Slot = "Bottom", Name = "Sagging black jeans", Price = 60, Parts = one(71597524246131, "Pants") },
		WhiteSweats = { Slot = "Bottom", Name = "White sweatpants", Price = 70, Parts = one(130503417556547, "Pants") },
		Cargos = { Slot = "Bottom", Name = "Black cargos and sneakers", Price = 150, Parts = one(78616333121549, "Pants"), Shod = true },
		WashedJeans = { Slot = "Bottom", Name = "Washed baggy jeans and sneakers", Price = 190, Parts = one(76887080705630, "Pants"), Shod = true },

		-- Tops
		DirtyTank = { Slot = "Top", Name = "Dirty white tank", Price = 8, Parts = one(18249305858, "TShirt"), Start = true },
		BlackTank = { Slot = "Top", Name = "Black tank", Price = 12, Parts = one(18249165929, "TShirt"), Start = true },
		GreyTee = { Slot = "Top", Name = "Washed-out grey tee", Price = 15, Parts = one(120470333364069, "TShirt"), Tint = rgb(122, 121, 118), Start = true },
		BlackTee = { Slot = "Top", Name = "Black tee", Price = 20, Parts = one(120470333364069, "TShirt"), Tint = rgb(36, 36, 38), Start = true },
		WhiteTank = { Slot = "Top", Name = "Clean white tank", Price = 18, Parts = one(18249231739, "TShirt") },
		WhiteTee = { Slot = "Top", Name = "White tee", Price = 25, Parts = one(120470333364069, "TShirt") },

		-- Over the top
		GreyHoodie = { Slot = "Layer", Name = "Grey hoodie", Price = 45, Parts = one(122877300643098, "Jacket"), Sleeve = rgb(150, 150, 152), Tint = rgb(196, 195, 192), Closed = true, Start = true },
		HoodUp = { Slot = "Layer", Name = "Black hoodie, hood up", Price = 60, Parts = { { 88473821300242, "Sweater" }, { 100150060490708, "Hat" } }, Sleeve = rgb(20, 20, 21), Hood = true, Closed = true },
		GreyHoodUp = { Slot = "Layer", Name = "Grey hoodie, hood up", Price = 60, Parts = { { 122877300643098, "Jacket" }, { 112731208985519, "Hat" } }, HoodTint = rgb(146, 147, 149), Sleeve = rgb(150, 150, 152), Tint = rgb(196, 195, 192), Hood = true, Closed = true },
		RedHoodie = { Slot = "Layer", Name = "Red hoodie", Price = 85, Parts = one(94485863246848, "Sweater"), Sleeve = rgb(112, 14, 14), Tint = rgb(124, 112, 108), Closed = true },
		RedHoodUp = { Slot = "Layer", Name = "Red hoodie, hood up", Price = 95, Parts = { { 94485863246848, "Sweater" }, { 129430427916791, "Hat" } }, Sleeve = rgb(112, 14, 14), Tint = rgb(124, 112, 108), HoodTint = rgb(138, 8, 10), Hood = true, Closed = true },
		WorkJacket = { Slot = "Layer", Name = "Brown work jacket", Price = 120, Parts = one(128186729213935, "Jacket"), Sleeve = rgb(122, 86, 50) },
		PufferHood = { Slot = "Layer", Name = "Black puffer, hood up", Price = 430, Parts = { { 132713882935758, "Jacket" }, { 100150060490708, "Hat" } }, Sleeve = rgb(26, 26, 28), Hood = true, Closed = true },
		ZipHoodie = { Slot = "Layer", Name = "Black zip hoodie", Price = 55, Parts = one(7192553841, "Jacket"), Sleeve = rgb(40, 40, 43) },
		PlaidShirt = { Slot = "Layer", Name = "Open plaid shirt", Price = 40, Parts = one(9130428195, "Jacket"), Sleeve = rgb(92, 70, 58), Start = true },
		BlackHoodie = { Slot = "Layer", Name = "Heavy black hoodie", Price = 80, Parts = one(88473821300242, "Sweater"), Sleeve = rgb(20, 20, 21), Closed = true },
		Denim = { Slot = "Layer", Name = "Denim jacket", Price = 110, Parts = one(8516609675, "Jacket"), Sleeve = rgb(112, 132, 152) },
		Track = { Slot = "Layer", Name = "Black track jacket", Price = 170, Parts = one(85462052945673, "Jacket"), Sleeve = rgb(24, 24, 26) },
		Varsity = { Slot = "Layer", Name = "Varsity jacket", Price = 260, Parts = one(9040843755, "Jacket"), Sleeve = rgb(206, 204, 198) },
		Puffer = { Slot = "Layer", Name = "Black puffer", Price = 380, Parts = one(132713882935758, "Jacket"), Sleeve = rgb(26, 26, 28), Closed = true },
		Leather = { Slot = "Layer", Name = "Leather jacket", Price = 520, Parts = one(7192549218, "Jacket"), Sleeve = rgb(34, 33, 33) },
		WhiteJacket = { Slot = "Layer", Name = "White designer jacket", Price = 950, Parts = one(131073534875640, "Sweater"), Sleeve = rgb(220, 218, 212) },

		-- County issue
		JailShirt = { Slot = "Top", Name = "County shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(172, 90, 44), Duty = true },
		TrusteeShirt = { Slot = "Top", Name = "Trustee shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(86, 108, 96), Duty = true }, -- jail trustees (Server.Jail)
		JailPants = { Slot = "Bottom", Name = "County pants", Price = 0, Parts = one(107677980027566, "Pants"), Tint = rgb(255, 158, 92), Duty = true },

		-- Police issue (Duty = never for sale)
		DutyShirt = { Slot = "Top", Name = "Duty shirt", Price = 0, Parts = one(119414264449567, "Shirt"), Duty = true },
		DutyPants = { Slot = "Bottom", Name = "Duty pants", Price = 0, Parts = one(78616333121549, "Pants"), Tint = rgb(58, 60, 66), Duty = true }, -- dark soles: the shoes are part of it 
		DutyVest = { Slot = "Layer", Name = "Police vest", Price = 0, Parts = one(9039294821, "Jacket"), Sleeve = rgb(18, 20, 28), Duty = true },
		DutyPouches = { Slot = "Layer", Name = "Police vest with pouches", Price = 0, Parts = one(81056234467054, "Jacket"), Duty = true },
		DutyBelt = { Slot = "Carry", Name = "Duty belt", Price = 0, Parts = one(101157713887362, "Waist"), Duty = true },
		DutyCap = { Slot = "Hat", Name = "Duty cap", Price = 0, Parts = one(10715773961, "Hat"), Duty = true },
		-- Border agents (olive green) and county deputies (tan shirt, dark green pants): light pieces, so the dye shows
		LineShirt = { Slot = "Top", Name = "Border agent shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(92, 102, 72), Duty = true },
		LinePants = { Slot = "Bottom", Name = "Border agent pants", Price = 0, Parts = one(107677980027566, "Pants"), Tint = rgb(70, 78, 56), Duty = true },
		LineCap = { Slot = "Hat", Name = "Border agent cap", Price = 0, Parts = one(10715773961, "Hat"), Tint = rgb(78, 86, 60), Duty = true },
		-- Halcón Security, the private guards in Cresta Heights (Server.HeightsWatch)
		GuardShirt = { Slot = "Top", Name = "Security shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(38, 48, 74), Duty = true },
		GuardPants = { Slot = "Bottom", Name = "Security pants", Price = 0, Parts = one(107677980027566, "Pants"), Tint = rgb(44, 46, 52), Duty = true },
		-- County Corrections: khaki shirt, dark green pants and cap (DESIGN.md 12b item 14)
		COShirt = { Slot = "Top", Name = "Corrections shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(158, 146, 108), Duty = true },
		COPants = { Slot = "Bottom", Name = "Corrections pants", Price = 0, Parts = one(107677980027566, "Pants"), Tint = rgb(58, 70, 52), Duty = true },
		COCap = { Slot = "Hat", Name = "Corrections cap", Price = 0, Parts = one(10715773961, "Hat"), Tint = rgb(54, 66, 48), Duty = true },
		GuardCap = { Slot = "Hat", Name = "Security cap", Price = 0, Parts = one(10715773961, "Hat"), Tint = rgb(36, 44, 68), Duty = true },
		-- what the longshoremen at Terminal 4 wear
		DockTee = { Slot = "Top", Name = "Hi-vis work shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(232, 124, 38), Duty = true },
		DockLime = { Slot = "Top", Name = "Hi-vis work shirt, yellow", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(204, 214, 60), Duty = true },
		DockCap = { Slot = "Hat", Name = "Work cap", Price = 0, Parts = one(10715773961, "Hat"), Tint = rgb(226, 190, 52), Duty = true },
		SheriffShirt = { Slot = "Top", Name = "Deputy shirt", Price = 0, Parts = one(120470333364069, "TShirt"), Tint = rgb(176, 150, 110), Duty = true },
		SheriffPants = { Slot = "Bottom", Name = "Deputy pants", Price = 0, Parts = one(107677980027566, "Pants"), Tint = rgb(56, 66, 52), Duty = true },

		SwatVest = { Slot = "Layer", Name = "Tactical vest", Price = 0, Parts = one(122231500272137, "Jacket"), Sleeve = rgb(18, 20, 22), Duty = true },
		SwatHelmet = { Slot = "Hat", Name = "Tactical helmet", Price = 0, Parts = one(85900570982103, "Hat"), Duty = true },

		-- The Black Market dealer's own (docs/art/black-market-dealer.png)
		DealerHood = { Slot = "Layer", Name = "Charcoal hoodie, beanie under the hood", Price = 0, Parts = { { 122877300643098, "Jacket" }, { 15548473139, "Hat" } }, Sleeve = rgb(52, 52, 55), Tint = rgb(88, 88, 92), Hood = true, Closed = true, Duty = true },
		UtilityVest = { Slot = "Over", Name = "Olive utility vest", Price = 0, Parts = one(131991408757153, "Jacket"), Called = "Vest", Tint = rgb(176, 168, 120), Duty = true },
		CutGloves = { Slot = "Gloves", Name = "Fingerless gloves", Price = 0, Parts = one(10954568687, "Jacket"), Called = "Gloves", Duty = true },
		ChinMask = { Slot = "Mask", Name = "Black mask, pulled down", Price = 0, Parts = one(80421174749161, "Face"), Duty = true },
		LooseCargos = { Slot = "Bottom", Name = "Worn black cargo pants", Price = 0, Parts = one(17163024759, "Pants"), Duty = true },
		Duffel = { Slot = "Carry", Name = "Heavy black duffel", Price = 0, Parts = one(17174260778, "Shoulder"), Duty = true },

		-- Hats
		Durag = { Slot = "Hat", Name = "Black durag", Price = 12, Parts = one(12805077075, "Hat") },
		Beanie = { Slot = "Hat", Name = "Worn black beanie", Price = 12, Parts = one(12092086350, "Hat") },
		BackCap = { Slot = "Hat", Name = "Black cap, backwards", Price = 35, Parts = one(87288010402245, "Hat") },
		FrontCap = { Slot = "Hat", Name = "Black snapback", Price = 30, Parts = one(121620069058182, "Hat"), Loose = true },

		-- Masks
		ClothMask = { Slot = "Mask", Name = "Black face mask", Price = 5, Parts = one(84333567812410, "Face") },
		HalfMask = { Slot = "Mask", Name = "Black half mask", Price = 15, Parts = one(97947019950817, "Face"), Bare = "Shiesty" },
		Shiesty = { Slot = "Mask", Name = "Black ski mask, eyes out", Price = 30, Parts = {}, Own = "Shiesty", Full = true },
		SkiMask = { Slot = "Mask", Name = "Three-hole ski mask", Price = 25, Parts = {}, Own = "SkiMask", Full = true },

		-- Gloves
		WorkGloves = { Slot = "Gloves", Name = "Black gloves", Price = 8, Parts = {}, Hands = rgb(30, 30, 32) },
		TanGloves = { Slot = "Gloves", Name = "Tan work gloves", Price = 10, Parts = {}, Hands = rgb(142, 112, 74) },

		-- Over the shoulder
		RedRag = { Slot = "Carry", Name = "Red bandana", Price = 8, Parts = one(78124410843321, "Shoulder") },
		Crossbody = { Slot = "Carry", Name = "Black crossbody", Price = 70, Holds = 8, Parts = one(18961139852, "Front"), Plain = rgb(38, 37, 38) },
		Satchel = { Slot = "Carry", Name = "Black satchel", Price = 55, Holds = 14, Parts = one(84342432244943, "Front"), Plain = rgb(40, 38, 36) },
		Backpack = { Slot = "Carry", Name = "Black backpack", Price = 90, Holds = 30, Parts = one(76674853264828, "Back") },

		-- Chains
		GoldCross = { Slot = "Chain", Name = "Gold chain with a cross", Price = 1800, Parts = one(74187745166360, "Neck") },
		SilverChain = { Slot = "Chain", Name = "Silver chain", Price = 650, Parts = one(17509989216, "Neck") },
		CrossChain = { Slot = "Chain", Name = "Silver chain with a cross", Price = 900, Parts = one(110314182697395, "Neck") },
		SilverCuban = { Slot = "Chain", Name = "Heavy silver link", Price = 1500, Parts = one(15058238195, "Neck") },
		GoldCuban = { Slot = "Chain", Name = "Heavy gold link", Price = 2400, Parts = one(15058312012, "Neck") },

		-- Hair: paid every time, because it's a haircut
		Bald = { Slot = "Hair", Name = "All off", Price = 10, Parts = {} },
		Buzz = { Slot = "Hair", Name = "Buzz cut", Price = 15, Parts = one(18156853677, "Hair"), Start = true },
		Waves = { Slot = "Hair", Name = "Waves and a fade", Price = 25, Parts = one(5153072488, "Hair"), Start = true },
		Taper = { Slot = "Hair", Name = "Sponge top, low taper", Price = 25, Parts = one(135443922739388, "Hair"), Start = true },
		Curls = { Slot = "Hair", Name = "Curls, taper fade", Price = 30, Parts = one(116581653150487, "Hair"), Start = true },
		Freeforms = { Slot = "Hair", Name = "Sponged fro", Price = 30, Parts = one(75858623823215, "Hair"), Start = true },
		Cornrows = { Slot = "Hair", Name = "Cornrows", Price = 50, Parts = one(17750359523, "Hair"), Start = true },
		ShortDreads = { Slot = "Hair", Name = "Short dreads", Price = 60, Parts = one(137340581600610, "Hair"), Start = true, Hangs = true },
		FadeDreads = { Slot = "Hair", Name = "Dreads, taper fade", Price = 70, Parts = one(16830468957, "Hair"), Start = true },
		LongBraids = { Slot = "Hair", Name = "Long braids", Price = 80, Parts = one(138685096898796, "Hair"), Hangs = true },
		Straight = { Slot = "Hair", Name = "Long and straight", Price = 60, Parts = one(87549044824881, "Hair") },
		Fringe = { Slot = "Hair", Name = "Long with bangs", Price = 60, Parts = one(104772504057431, "Hair") },
		Fluffy = { Slot = "Hair", Name = "Big curls", Price = 45, Parts = one(11523758418, "Hair") },
	},
}

-- What you can take off and put back on (owner, Dec 19). Everything else is simply what you have on:
-- buy another one and the old one's gone. Nobody carries a wardrobe around.
Threads.Off = { Mask = true, Gloves = true, Layer = true, Carry = true }

-- Everything in a slot, cheapest first. startOnly = just what broke people wear.
function Threads.inSlot(slot, startOnly)
	local list = {}
	for id, item in Threads.Items do
		if item.Slot == slot and not item.Duty and (item.Start or not startOnly) then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local x, y = Threads.Items[a].Price, Threads.Items[b].Price
		return x == y and a < b or x < y
	end)
	return list
end

return Threads
