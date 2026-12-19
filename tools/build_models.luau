--[[
	Rebuilds ServerStorage.CityAssets (cars, truck, props, plants) and the city's
	surfaces from the assets uploaded to the owner's Roblox account.
	Also rebuilds ReplicatedStorage.GunModels and the chain-link wire (shaped by tools/build_gun.luau).
	The people (Dealer, Supplier) come from Server.Looks: Looks.npc("Dealer").
	Only needed if they go missing from the place. Run it in Studio's command bar
	while logged in as the owner, then run the CityBuilder stages.
]]

local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local V, rgb = Vector3.new, Color3.fromRGB

-- name, mesh, texture, size, paint tint (optional), true = exact collisions (porches, doorways)
local WHITE = rgb(255, 255, 255)
local MODELS = {
	{ "Cruiser", 74464409120457, 125311389798683, V(6.9, 5.15, 13.5), rgb(176, 170, 158) },
	{ "MotorSedan", 133943543681579, 108385382210453, V(7, 4.447, 13.652) },
	{ "MotorSedanWheel", 92164315181169, 118313097350850, V(1.02, 2.21, 2.21) },
	{ "MotorSuv", 91769878539673, 75285976424782, V(7.715, 7.4, 14.389) },
	{ "MotorSuvWheel", 122338465305159, 104104720109669, V(1.2, 3.1, 3.1) },
	{ "MotorVan", 131567586271642, 103580598681776, V(8, 6.488, 14.322) },
	{ "EngineHoist", 75306819584188, 112132864719648, V(5.76, 7.18, 3.974), rgb(104, 98, 94) },
	{ "ToolChest", 125080970220276, 92023304760651, V(4, 3.675, 2.046), rgb(104, 98, 94) },
	{ "MotorVanWheel", 114619925797593, 138907820141279, V(1.1, 2.79, 2.79) },
	{ "MotorBox", 96878054381618, 103214817239605, V(9, 11.575, 15.997) },
	{ "MotorBoxWheel", 94737729248984, 108647877417800, V(1.8, 2.97, 2.97) },
	{ "Duffel", 17173797918, 17173797929, V(2.21, 1.8, 2.341) }, -- the dealer's car and lantern: KitBuilder.dealerCar(), .lantern()
	{ "SwatVan", 102021695381762, 129031518948960, V(8.8, 10, 17.5), rgb(120, 120, 124) },
	{ "Ram", 138417819847898, 74369256604347, V(0.8, 1.05, 2.6), rgb(150, 150, 150) },
	{ "Filter", 131955039113470, 70903932659801, V(1.9, 3.9, 1.9), rgb(200, 192, 176) },
	{ "Foam", 127556626339127, 80329869548544, V(3.8, 6.2, 0.9), rgb(150, 138, 116) },
	{ "Car1", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8) },
	{ "Car2", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8), rgb(70, 96, 140) },
	{ "Car3", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8), rgb(64, 66, 72) },
	{ "Car4", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8), rgb(176, 160, 132) },
	{ "Car5", 119920798151293, 109165375919221, V(7, 6.9, 12.4) },
	{ "Car6", 119920798151293, 109165375919221, V(7, 6.9, 12.4), rgb(255, 150, 120) },
	{ "Car7", 91222547758001, 115004976742246, V(7, 4.6, 13.8) },
	{ "Car8", 91222547758001, 115004976742246, V(7, 4.6, 13.8), rgb(120, 90, 110) },
	{ "BoxTruck", 92520789868797, 130602373488744, V(9, 11.5, 19.5) },
	{ "SemiCab", 135085789958837, 120100993409976, V(8.363, 11, 13.102) }, -- Port Diablo (generated Dec 17): a worn white tractor, no trailer, front faces -Z
	{ "Bus", 84175014212248, 128213058765835, V(8.925, 9.469, 27.054) }, -- the Metro bus yard (generated Dec 18, stretched 1.55 long), front faces -Z
	{ "TowTruck", 129892156338663, 95584670966258, V(8.8, 9.73, 17.974) }, -- the police impound (generated Dec 18), front faces +Z
	{ "Dumpster", 70835448125432, 109567059023411, V(6.6, 4.9, 4.4), rgb(140, 112, 128) },
	{ "Dumpster2", 70835448125432, 109567059023411, V(6.6, 4.9, 4.4), rgb(150, 120, 190) },
	{ "WindowAC", 131671233449550, 91735067331606, V(2.6, 1.8, 1.7) },
	{ "TrashPile", 82640211496760, 115053383272593, V(4.4, 2.6, 3) },
	{ "ATMMesh", 81670537105569, 106639440595273, V(3, 6.6, 2.8) },
	{ "RoofHVAC", 110344390083867, 112715680248654, V(6, 5, 4) },
	{ "Beater1", 93828608825198, 111908015526846, V(6.55, 4.9, 13.69), rgb(176, 168, 154) },
	{ "Beater2", 93828608825198, 111908015526846, V(6.55, 4.9, 13.69), rgb(96, 108, 124) },
	{ "Beater3", 93828608825198, 111908015526846, V(6.55, 4.9, 13.69), rgb(98, 62, 54) },
	{ "Beater4", 93828608825198, 111908015526846, V(6.55, 4.9, 13.69), rgb(70, 70, 72) },
	{ "Beater5", 93828608825198, 111908015526846, V(6.55, 4.9, 13.69), rgb(94, 104, 84) },
	{ "Pickup1", 139105074287089, 83011634627361, V(6.8, 6.2, 13.43), rgb(188, 180, 166) },
	{ "Pickup2", 139105074287089, 83011634627361, V(6.8, 6.2, 13.43), rgb(104, 84, 68) },
	{ "Wreck", 87318457388183, 137813977071782, V(6.32, 4.8, 11.34), rgb(104, 112, 112) },
	{ "Junk", 104132148091712, 113057468238940, V(5.16, 5, 3.61), rgb(170, 162, 150) },
	-- the north desert (generated Dec 18): DesertBuilder D.scrub(), D.camp()
	{ "JoshuaTree", 137428978481708, 109547240454019, V(14, 18.5, 13.8) },
	{ "Boulders", 90491528100548, 93928085021562, V(12, 5.5, 11), rgb(190, 166, 138) },
	-- furniture you place at home (generated Dec 18, Round 98): Items Sofa ... FloorLamp; the front faces -Z
	{ "Sofa", 98582007290662, 126945783815950, V(7, 3.2, 3) },
	{ "Armchair", 107341940288658, 113692870552223, V(3, 3.3, 3), rgb(150, 150, 128) },
	{ "FloorBed", 72066188804509, 97390903063654, V(4.6, 1.1, 6.6) },
	{ "CoffeeTable", 125312626800268, 91497127190625, V(3.9, 1.6, 2) },
	{ "TV", 87935415778139, 94590117382868, V(4.4, 4.4, 1.9) },
	{ "FloorLamp", 97560802923281, 122426045565891, V(1.6, 5.6, 1.6) },
	-- the laptop and the home camera (generated Dec 18, Round 149): Items Laptop, HomeCam; the front faces -Z
	{ "Laptop", 129408768003805, 86622584986690, V(3, 3.061, 2.881), rgb(150, 140, 132) },
	{ "HomeCam", 123250252072073, 121201750504810, V(1.6, 3.974, 1.494), rgb(190, 188, 182) },
	{ "Trailer", 131276843556552, 75279368133396, V(10.5, 10.5, 26), rgb(196, 186, 168) }, -- a single-wide, door on its +X side
	{ "Bungalow", 75908229905989, 86184000206849, V(28.08, 15.45, 28), nil, true },
	{ "Craftsman", 83621458383565, 125914760847920, V(18.71, 17, 22.44), nil, true },
	{ "Duplex", 130565093868629, 98832586953917, V(16.65, 13, 14.73), nil, true },
	{ "Dingbat", 113062319002102, 108254771819066, V(28.78, 26, 28.71), nil, true },
	{ "BrickWalkup", 87378317471111, 71656030387125, V(33.12, 38.11, 30), nil, true },
	{ "BusStop", 121445254743840, 96084384049451, V(9.33, 9, 4.42), nil, true },
	{ "TacoTruck", 88187894269583, 133919741363701, V(10, 10.37, 15.12) },
	{ "Hydrant", 110451763209781, 76261274027989, V(1.6, 2.8, 1.4) },
	{ "TrashCan", 89643022535177, 80714881313806, V(2.74, 3.8, 2.57) },
	{ "Cart", 95988914306778, 134297114341637, V(2.06, 4, 2.32) },
	{ "FruitCart", 78255822755328, 95233032133920, V(6.39, 8.2, 7.23), rgb(176, 160, 136) },
	{ "Bench", 90401212883001, 136505669658492, V(4.86, 2.99, 2.6) },
	{ "Laurel", 130159113732929, 135776889038482, V(18.12, 25.28, 17.42), rgb(172, 150, 126) },
	{ "Pistol", 84497490162312, 95454867542647, V(0.2, 0.95, 1.25), rgb(112, 110, 108) }, -- the gun in your hand
	{ "Shoes1", 116249479595946, 104946110080392, V(1.32, 0.9, 1.43) },
	{ "Shoes2", 110099215111641, 85472494002205, V(0.6, 0.69, 1.45) },
	{ "Shoes3", 113475291849169, 111263852442049, V(0.71, 1.26, 1.47), rgb(150, 135, 130) },
	{ "AptDoor", 101724937161789, 102620026619260, V(4.6, 7.8, 0.9), rgb(96, 92, 90) },
	{ "Shelf", 137497983422382, 98672660900878, V(3.8, 6, 1.8), rgb(128, 120, 112) },
	{ "Kitchenette", 87300608605049, 114161767200448, V(9.5, 7.6, 2.8), rgb(122, 116, 112) },
	{ "Boxes", 112636748651341, 91537717451432, V(2.8, 2, 2.6) },
	{ "Mattress", 100925042854894, 118556846705832, V(4.32, 1.5, 7.01) },
	{ "Couch", 89839045858517, 106463279814459, V(7.14, 3.17, 3.4) },
	{ "BlindWindow", 108961674010072, 132479574404983, V(4.4, 5, 0.6) },
	-- Redline: containers, plants and machines from docs/art (shapes and paint made by build_redline.luau).
	-- The last two are the glow map and how strong it is
{ "Can", 138200735677885, 87219175892783, V(0.2274, 0.84, 0.2274), WHITE, false, 113552576026884, 2.5 },
	{ "Drum", 95219629427351, 120713529215408, V(1.823, 3.217, 1.823), WHITE, false, 96949404189184, 2.5 },
	{ "JerryCan", 86393006679029, 108257333141523, V(1.004, 1.61, 0.5408), WHITE, false, nil, 2.5 },
	{ "Thorn1", 140135783392487, 116666560686076, V(1.173, 0.5551, 1.204), WHITE, false, 98971815854631, 4 },
	{ "Thorn2", 118299447119389, 116666560686076, V(2.267, 1.212, 2.202), WHITE, false, 98971815854631, 4 },
	{ "Thorn3", 104027809413323, 116666560686076, V(3.883, 1.89, 3.689), WHITE, false, 98971815854631, 4 },
	{ "Thorn4", 119326902011307, 116666560686076, V(3.883, 3.45, 3.689), WHITE, false, 98971815854631, 4 },
	{ "Pod", 98427907149000, 116666560686076, V(0.486, 0.6993, 0.486), WHITE, false, 98971815854631, 4 },
	{ "Pot", 131904223625549, 97856280569703, V(1.48, 1.116, 1.48), WHITE },
	{ "Planter", 133935474307476, 97856280569703, V(5.5, 1.5, 2.5), WHITE },
	{ "HydroRack", 127928058753100, 97856280569703, V(6.45, 5.62, 2.4), WHITE },
	{ "AgCrate", 96275025730860, 97856280569703, V(3.66, 1.925, 2), WHITE },
	{ "ColumnRefinery", 139509036750675, 72054062340819, V(3.7, 6.593, 2.336), WHITE, false, 85924677485871, 2.5 },
	{ "MixingDrum", 73517599087618, 134261319270230, V(5.4, 5.714, 3.837), WHITE, false, 72691488570041, 2.5 },
	{ "Press", 73813610726643, 107421556438536, V(3.201, 3.522, 2.2), WHITE },
	{ "BoilerStill", 99362051551705, 134610693757759, V(3.6, 4.129, 1.744), WHITE },
	{ "Cracker", 105334107026366, 112720179719304, V(11.36, 10.5, 6.719), WHITE, false, 108429543470225, 2.5 },
	{ "CanningBench", 85041261893462, 73665419207543, V(6, 3.678, 2.294), WHITE },
	{ "AdditiveShelf", 87473362381771, 80762425782727, V(3.715, 4.4, 2.318), WHITE },
	{ "WaterTank", 82280880500549, 138428136739973, V(1.5, 2.207, 1.489), WHITE },
	-- inside the shops
	{ "Register", 76932357015133, 78037970767280, V(1.18, 1.15, 1.5), rgb(120, 114, 102) },
	{ "BakeryCase", 78880678342033, 114683051727949, V(4.06, 4, 2.39), rgb(168, 150, 130) },
	{ "SnackShelf", 107713799134277, 81164132680031, V(4, 2.74, 1.49), rgb(150, 138, 122) },
	{ "Fridge", 110826157793321, 106691098415507, V(2.55, 5.56, 2.6), rgb(140, 122, 118) },
	{ "Washer", 75976035437243, 140426785099945, V(2.58, 3.6, 2.34), rgb(176, 168, 148) },
	{ "BarberChair", 110770518878706, 71426113703450, V(2.45, 3.86, 3.6), rgb(170, 160, 148) },
	{ "ClothesRack", 115769506755932, 117549750281941, V(4.73, 5, 1.88), rgb(140, 134, 126) },
	{ "RecordBin", 125591545859601, 125417201894844, V(3.79, 2.49, 2.4), rgb(156, 144, 130) },
	{ "PawnShelf", 79309942127212, 115307012837932, V(3.47, 4.5, 1.6), rgb(160, 150, 136) },
	{ "SneakerWall", 123825591251657, 87643066903778, V(3.23, 2.81, 1.2), rgb(150, 138, 124) },
	{ "JewelCase", 96344283503139, 139293277659669, V(3.8, 2.64, 2.2), rgb(150, 138, 126) },
	{ "Counter", 85687903330950, 128418559982515, V(3.29, 1.66, 2.2), rgb(128, 112, 98) },
	{ "GadgetWall", 131475337253040, 118067433887754, V(5, 4.05, 0.89), rgb(140, 136, 130) },
	{ "CoffeeMachine", 118640470069292, 100721769541026, V(1.23, 1.95, 2), rgb(150, 144, 134) },
	{ "SecurityCamera", 121347319356507, 89563460338082, V(0.8, 1.0478, 1.8006), rgb(168, 160, 146) },
	{ "Speaker", 82894776906623, 99014929326695, V(0.54, 0.9, 0.32), rgb(163, 162, 165) },
}

-- name, mesh, size, where the trunk meets the ground (made by build_art.luau)
local PLANTS = {
	{ "FanPalmTall", 107846228725383, V(11.1209, 43.0929, 10.6907), V(-1.44251, 0, -0.60636) },
	{ "FanPalm", 83040958330677, V(10.3193, 33.7136, 10.1521), V(1.1689, 0, 0.09319) },
	{ "FeatherPalm", 76141202954327, V(18.9087, 18.7008, 19.642), V(-0.63179, 0, -0.08436) },
	{ "StreetTree", 74072662876711, V(17.5977, 19.9273, 17.1748), V(0.32267, 0, 0.05005) },
	{ "Bush", 76413153886166, V(4.9224, 3.0879, 4.828), V(0.01856, 0, 0.02346) },
}

-- name, base material, colour, normal, roughness, studs per tile (made by build_art.luau)
local SURFACES = {
	{ "CityAsphalt", "Asphalt", 137612337182423, 105176094398696, 96010893240515, 18 },
	{ "CityConcrete", "Concrete", 128569029502021, 73326266020908, 93415474320833, 16 },
	{ "CityStucco", "Plaster", 117815369156968, 73407745248084, 123025510059988, 14 },
	{ "CityBrick", "Brick", 115963639951090, 92342523058774, 118640157425229, 12 },
}

local function asset(id)
	return "rbxassetid://" .. string.format("%d", id)
end

local folder = ServerStorage:FindFirstChild("CityAssets")
if not folder then
	folder = Instance.new("Folder")
	folder.Name = "CityAssets"
	folder.Parent = ServerStorage
end

local function add(name, mesh, size, fidelity)
	local part = AssetService:CreateMeshPartAsync(Content.fromUri(asset(mesh)), { CollisionFidelity = fidelity })
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanTouch = false
	part.Material = Enum.Material.SmoothPlastic
	local old = folder:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	part.Parent = folder
	return part
end

for _, m in MODELS do
	local part = add(m[1], m[2], m[4], m[6] and Enum.CollisionFidelity.PreciseConvexDecomposition or Enum.CollisionFidelity.Default)
	part.TextureID = asset(m[3])
	-- Every model carries its own paint layer and copies only change its tint.
	-- (Making a new layer per copy hits Roblox's upload limit and shows up white.)
	local paint = Instance.new("SurfaceAppearance")
	paint.ColorMap = asset(m[3])
	paint.Color = m[5] or rgb(176, 168, 158) -- fades the factory-fresh paint
	if m[7] then
		paint.EmissiveMaskContent = Content.fromUri(asset(m[7]))
		paint.EmissiveStrength = m[8]
		paint.EmissiveTint = rgb(255, 92, 18)
	end
	part.DoubleSided = string.find(m[1], "Thorn") ~= nil
	paint.Parent = part
	if m[1] == "Laurel" then
		part.CanCollide = false
		part:SetAttribute("Foot", V(0, 0, 0))
	end
	task.wait(1)
end

for _, p in PLANTS do
	local part = add(p[1], p[2], p[3], Enum.CollisionFidelity.Box)
	part.Color = rgb(222, 222, 214)
	part.CanCollide = false
	part:SetAttribute("Foot", p[4])
end

for _, s in SURFACES do
	local variant = MaterialService:FindFirstChild(s[1]) or Instance.new("MaterialVariant")
	variant.Name = s[1]
	variant.BaseMaterial = Enum.Material[s[2]]
	variant.ColorMap, variant.NormalMap, variant.RoughnessMap = asset(s[3]), asset(s[4]), asset(s[5])
	variant.StudsPerTile = s[6]
	variant.Parent = MaterialService
	MaterialService:SetBaseMaterialOverride(variant.BaseMaterial, s[1])
end

-- The guns, the hands that hold them, shells and bullet holes: which folder, part, mesh, size, place relative to the gun, metal
local GUN = {
	-- Taser
	{ "Taser", "Dots", 117076432688694, V(0.0156, 0.0148, 0.0036), V(0, 0.21, -0.6354) },
	{ "Taser", "Magazine", 120731875484566, V(0.18, 0.534, 0.354), V(0, -0.447, 0.039) },
	{ "Taser", "Slide", 112844606139672, V(0.1848, 0.234, 0.882), V(0, 0.111, -0.327) },
	{ "Taser", "Trigger", 128683395041432, V(0.0432, 0.147, 0.063), V(0, -0.1755, -0.3585) },
	{ "Taser", "Frame", 125134027890549, V(0.192, 0.648, 0.93), V(0, -0.324, -0.255) },
	{ "Taser", "Barrel", 124300565251987, V(0.192, 0.204, 0.2196), V(0, 0.072, -0.8778) },
	-- Rifle
	{ "Rifle", "Bolt", 101953408210928, V(0.012, 0.072, 0.324), V(0.0912, 0.12, -0.462), true },
	{ "Rifle", "Guard", 131786533272124, V(0.2621, 0.4066, 1.116), V(0, 0.0337, -1.602) },
	{ "Rifle", "Magazine", 99233243567999, V(0.1188, 0.9192, 0.48), V(0, -0.4884, -0.852), true },
	{ "Rifle", "Trigger", 79294672111736, V(0.0408, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "Rifle", "Frame", 110473584960548, V(0.1992, 0.702, 1.188), V(0, -0.297, -0.342), true },
	{ "Rifle", "Stock", 91136356061652, V(0.162, 0.51, 0.612), V(0, -0.081, 0.552) },
	{ "Rifle", "Barrel", 93572226975593, V(0.1344, 0.3408, 0.9012), V(0, 0.2196, -2.6106), true },
	{ "Rifle", "Body", 112952019923873, V(0.219, 0.327, 1.296), V(0.0165, 0.2145, -0.396), true },
	-- Bits
	{ "Bits", "HoleGlass", 125496441143636, V(0.6718, 0.7264, 0.0018), V(0.0338, 0.0137, -0.0021) },
	{ "Bits", "HoleWood", 119262510298555, V(0.3929, 0.1094, 0.0018), V(-0.0037, -0.001, -0.0021) },
	{ "Bits", "HoleMetal", 109719125394994, V(0.1208, 0.1135, 0.0022), V(0.002, -0.0006, -0.0025) },
	{ "Bits", "Hole", 107043723235937, V(0.3461, 0.302, 0.003), V(-0.0288, -0.0036, -0.0015) },
	{ "Bits", "Hull", 87544900098490, V(0.12, 0.117, 0.3804), V(0, 0, -0.0042) },
	{ "Bits", "Casing", 106795992671407, V(0.0588, 0.0588, 0.1152), V(0, 0, -0.0006), true },
	-- Hands
	{ "Hands", "LeftPumpSleeve", 81244728112509, V(0.9548, 0.9944, 1.4174), V(-0.6039, -0.7685, -0.1236) },
	{ "Hands", "LeftPumpFar", 134455610360449, V(1.2682, 1.2761, 2.4263), V(-0.3851, -0.5612, -0.5832) },
	{ "Hands", "LeftPump", 71478749504505, V(1.2708, 1.2785, 2.4295), V(-0.3845, -0.5607, -0.5848) },
	{ "Hands", "LeftMagazineSleeve", 83470384964436, V(1.0252, 1.0439, 1.2316), V(-0.7574, -1.3308, 1.1908) },
	{ "Hands", "LeftMagazineFar", 109538762471242, V(1.3851, 1.5354, 2.0519), V(-0.5372, -1.0621, 0.804) },
	{ "Hands", "LeftMagazine", 103312175619896, V(1.3909, 1.534, 2.0638), V(-0.5343, -1.0628, 0.798) },
	{ "Hands", "LeftSupportSleeve", 90181454798222, V(1.0283, 0.9108, 1.3226), V(-0.7595, -0.8821, 1.2429) },
	{ "Hands", "LeftSupportFar", 77493461701273, V(1.4819, 1.1874, 2.3692), V(-0.4881, -0.6954, 0.7654) },
	{ "Hands", "LeftSupport", 86321402803574, V(1.4826, 1.1924, 2.3752), V(-0.4885, -0.6936, 0.7623) },
	{ "Hands", "RightGripSleeve", 111674722120849, V(0.7667, 0.8221, 1.2752), V(0.3861, -0.776, 1.3307) },
	{ "Hands", "RightGripFar", 88446573387572, V(0.8886, 1.0679, 2.5321), V(0.2444, -0.5742, 0.8039) },
	{ "Hands", "RightGrip", 123943810472780, V(0.8946, 1.0746, 2.532), V(0.2426, -0.5726, 0.8039) },
	{ "Hands", "RightFist", 104481739432075, V(0.9175, 1.938, 1.5782), V(0.2312, -1.041, 0.5609) },
	{ "Hands", "RightFistFar", 121715114053417, V(0.9152, 1.935, 1.5772), V(0.232, -1.0416, 0.5609) },
	{ "Hands", "RightFistSleeve", 127615968082154, V(0.7546, 1.2092, 1.0622), V(0.3905, -1.3666, 0.8591) },
	-- Pistol
	{ "Pistol", "Dots", 125963305549021, V(0.09, 0.0148, 0.9276), V(0, 0.1788, -0.48) },
	{ "Pistol", "Magazine", 137361639426248, V(0.1944, 0.6318, 0.384), V(0, -0.3951, 0.03), true },
	{ "Pistol", "Slide", 113070425351788, V(0.1572, 0.1908, 1.08), V(0, 0.0966, -0.498), true },
	{ "Pistol", "Trigger", 138185622224421, V(0.0432, 0.147, 0.063), V(0, -0.1755, -0.3585) },
	{ "Pistol", "Frame", 83682855489096, V(0.2028, 0.6456, 1.224), V(-0.0018, -0.3252, -0.402) },
	{ "Pistol", "Barrel", 90265027586235, V(0.0888, 0.168, 0.1662), V(0, 0.0294, -0.9831), true },
	-- Revolver
	{ "Revolver", "Grip", 121427045414185, V(0.2016, 0.54, 0.42), V(0, -0.396, 0.012) },
	{ "Revolver", "Hammer", 88574841069887, V(0.0408, 0.147, 0.156), V(0, 0.1275, 0.024), true },
	{ "Revolver", "Frame", 140248924936382, V(0.1398, 0.504, 0.726), V(-0.0105, -0.057, -0.231), true },
	{ "Revolver", "Trigger", 99656905115452, V(0.0408, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "Revolver", "Loader", 81421227092133, V(0.228, 0.228, 0.348), V(0, 0, 0.114) },
	{ "Revolver", "Barrel", 100924467610385, V(0.1104, 0.219, 0.6192), V(0, 0.0855, -0.8916), true },
	{ "Revolver", "Cylinder", 116270081540446, V(0.234, 0.234, 0.3018), V(0, 0.009, -0.3573), true },
	-- SMG
	{ "SMG", "Bolt", 131435648192301, V(0.0408, 0.12, 0.348), V(0.0924, 0.123, -0.39), true },
	{ "SMG", "Frame", 75447490561341, V(0.2256, 0.645, 1.47), V(0, -0.3255, -0.141), true },
	{ "SMG", "Magazine", 96534357068895, V(0.168, 1.1148, 0.432), V(0, -0.6366, 0.066), true },
	{ "SMG", "Trigger", 113843554217486, V(0.0432, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "SMG", "Handle", 73998460761086, V(0.09, 0.3052, 0.648), V(0, 0.1474, -0.324), true },
	{ "SMG", "Body", 92902710053056, V(0.2328, 0.336, 1.488), V(0, 0.162, -0.18), true },
	{ "SMG", "Barrel", 130362652718460, V(0.15, 0.15, 0.2232), V(0, 0.114, -1.0236), true },
	-- Shotgun
	{ "Shotgun", "Grip", 126845775053239, V(0.2016, 0.576, 0.4626), V(0, -0.36, -0.0147) },
	{ "Shotgun", "Shell", 126350264178164, V(0.12, 0.1182, 0.3672), V(0, 0, 0.0024) },
	{ "Shotgun", "Frame", 132818601296458, V(0.132, 0.243, 0.792), V(0, -0.1875, -0.264) },
	{ "Shotgun", "Trigger", 88874049825782, V(0.0432, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "Shotgun", "Pump", 89890412644215, V(0.267, 0.2111, 1.236), V(0, -0.0667, -1.362) },
	{ "Shotgun", "Body", 114936281919476, V(0.2028, 0.2964, 1.05), V(0.009, 0.0726, -0.327), true },
	{ "Shotgun", "Barrel", 119438540242232, V(0.174, 0.3655, 2.1612), V(0, 0.0741, -1.9206), true },
	-- Deuce
	{ "Deuce", "Barrel", 106623578107836, V(0.0552, 0.0552, 0.1152), V(0, 0.054, -0.5736), true },
	{ "Deuce", "Trigger", 77250966773239, V(0.036, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "Deuce", "Slide", 110019682790573, V(0.1176, 0.1278, 0.672), V(0, 0.0651, -0.264), true },
	{ "Deuce", "Frame", 104078461517775, V(0.1848, 0.5256, 0.777), V(0, -0.2652, -0.1995), true },
	{ "Deuce", "Magazine", 98198904306530, V(0.138, 0.4803, 0.36), V(0, -0.3299, 0), true },
	-- Sevens
	{ "Sevens", "Barrel", 126982668167599, V(0.1224, 0.1242, 0.3972), V(0, 0.0699, -1.1586), true },
	{ "Sevens", "Frame", 90652059288853, V(0.2046, 0.6456, 1.344), V(-0.0021, -0.3252, -0.462) },
	{ "Sevens", "Trigger", 129037003433986, V(0.0432, 0.147, 0.063), V(0, -0.1755, -0.3585) },
	{ "Sevens", "Slide", 86040364416467, V(0.1632, 0.1998, 1.236), V(0, 0.1011, -0.546), true },
	{ "Sevens", "Magazine", 107652229408064, V(0.18, 0.7452, 0.414), V(0, -0.4554, 0.045), true },
	{ "Sevens", "Dots", 132129647387281, V(0.0936, 0.016, 1.0596), V(0, 0.186, -0.54) },
	-- Chopper
	{ "Chopper", "Body", 106111503161687, V(0.1932, 0.459, 1.56), V(0.003, 0.1275, -0.384), true },
	{ "Chopper", "Barrel", 79425999984072, V(0.1944, 0.504, 1.0104), V(0, 0.114, -2.3052), true },
	{ "Chopper", "Bolt", 121847037894145, V(0.126, 0.078, 0.324), V(0.135, 0.171, -0.51), true },
	{ "Chopper", "Frame", 109232472273478, V(0.144, 0.258, 0.924), V(0, -0.18, -0.15), true },
	{ "Chopper", "Trigger", 113297926412091, V(0.0408, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "Chopper", "Magazine", 123820103229351, V(0.1284, 1.1244, 0.696), V(0, -0.5658, -0.984), true },
	{ "Chopper", "Guard", 108954513453382, V(0.2436, 0.438, 0.864), V(0, 0.054, -1.548) },
	{ "Chopper", "Grip", 110186694905595, V(0.2004, 0.576, 0.4626), V(0, -0.36, -0.0147) },
	-- K47
	{ "K47", "Stock", 79440158691124, V(0.168, 0.54, 0.852), V(0, -0.114, 0.738) },
	{ "K47", "Trigger", 105992596053883, V(0.0408, 0.147, 0.063), V(0, -0.1755, -0.3585), true },
	{ "K47", "Magazine", 97293886317418, V(0.1284, 1.1244, 0.696), V(0, -0.5658, -0.984) },
	{ "K47", "Body", 102032241421969, V(0.1932, 0.459, 1.488), V(0.003, 0.1275, -0.42), true },
	{ "K47", "Barrel", 108052778414742, V(0.18, 0.504, 1.8), V(0, 0.114, -2.7), true },
	{ "K47", "Grip", 84942471486367, V(0.192, 0.576, 0.456), V(0, -0.36, -0.018) },
	{ "K47", "Frame", 71816846392994, V(0.144, 0.258, 0.924), V(0, -0.18, -0.15), true },
	{ "K47", "Guard", 121641435525477, V(0.2436, 0.438, 0.864), V(0, 0.054, -1.548) },
	{ "K47", "Bolt", 118237226906732, V(0.126, 0.078, 0.324), V(0.135, 0.171, -0.51), true },
	-- Knife
	{ "Knife", "Blade", 118570084456418, V(0.096, 1.077, 0.27), V(0, 0.5175, -0.015), true },
	{ "Knife", "Frame", 133868211337691, V(0.12, 0.672, 0.216), V(0, -0.348, 0.006) },
}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local function folder(parent, name)
	local found = parent:FindFirstChild(name) or Instance.new("Folder")
	found.Name, found.Parent = name, parent
	return found
end
local gunModels = folder(ReplicatedStorage, "GunModels")
local function rebuild(home, name, id, size)
	local old = home:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. string.format("%d", id)), { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name, part.Size = name, size
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = home
	return part
end
for _, g in GUN do
	local part = rebuild(folder(gunModels, g[1]), g[2], g[3], g[4])
	part:SetAttribute("Offset", g[5])
	part.Material = g[6] and Enum.Material.Metal or Enum.Material.SmoothPlastic
end
rebuild(ServerStorage.CityAssets, "ChainLink", 70807496320209, V(8.0311, 8.0311, 0.0200)).DoubleSided = true

-- What Client.Icons draws in your hotbar and the loot window: the same models, named by item.
local itemModels = folder(ReplicatedStorage, "ItemModels")
local SAME = { Raw = "JerryCan", Blend = "JerryCan", Boxes = "MachineCrate", EmptyCan = "Can", Pods = "Pod" }
for _, kind in { "Raw", "Blend", "Boxes", "EmptyCan", "Pods", "Can", "Pot", "Planter", "HydroRack", "Press", "CanningBench", "BoilerStill", "ColumnRefinery", "Cracker", "MixingDrum", "Filter", "Foam", "Shelf", "Speaker", "Shoes1", "Shoes2", "Shoes3",
	"Duffel", "Drum", "Sofa", "Armchair", "CoffeeTable", "FloorBed", "FloorLamp", "TV", "Laptop", "HomeCam" } do
	local from = ServerStorage.CityAssets:FindFirstChild(SAME[kind] or kind, true)
	if from and not itemModels:FindFirstChild(kind) then
		local copy = from:Clone()
		copy.Name, copy.Parent = kind, itemModels
	end
end

-- The crashed versions (shaped by tools/build_dents.luau): mesh, where it sits on the car, size. The paint is the whole car's.
local DENTS = {
	{ "Cruiser", 140533658360454, V(0.1128, -0.1114, 0.3643), V(6.674, 5.373, 12.771) },
	{ "MotorVan", 122810616871400, V(0.00114, 0.1112, 0.3826), V(7.973, 6.789, 13.527) },
	{ "MotorSuv", 79807216538191, V(0, 0, 0.3818), V(7.715, 7.4, 13.617) },
	{ "MotorSedan", 118659176745592, V(0.1638, -0.0962, 0.3339), V(6.657, 4.639, 12.984) },
	{ "Pickup1", 87393142958446, V(0.00146, 0, 0.4094), V(6.798, 6.2, 12.614) },
	{ "Beater1", 78531975941688, V(0.0486, 0, 0.3952), V(6.452, 4.9, 12.890) },
	{ "MotorBox", 72144499464926, V(-0.0513, 0, 0.2572), V(9.073, 11.575, 15.483) },
}
for _, d in DENTS do
	local source = ServerStorage.CityAssets[d[1]]
	local part = rebuild(ServerStorage.CityAssets, d[1] .. "Dent", d[2], d[4])
	part.CastShadow, part.TextureID = true, source.TextureID
	part:SetAttribute("Off", d[3])
	local paint = source:FindFirstChildOfClass("SurfaceAppearance")
	if paint then
		paint:Clone().Parent = part
	end
end

-- The border trucks Client.Linewatch drives (generated Dec 17): mesh, texture, size. Front faces -Z.
local lineTrucks = folder(ReplicatedStorage, "LineTrucks")
for _, t in { { "AgentTruck", 125885502556938, 79947894247181, V(7.84, 7.014, 13.324) }, { "SheriffCar", 84149273063462, 125352818483949, V(6.907, 6.048, 13.614) } } do
	local old = lineTrucks:FindFirstChild(t[1])
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = t[1]
	local body = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. string.format("%d", t[2])), { CollisionFidelity = Enum.CollisionFidelity.Box })
	body.Name, body.Size, body.TextureID = "Body", t[4], "rbxassetid://" .. string.format("%d", t[3])
	body.Anchored, body.CanCollide, body.CanTouch, body.CanQuery = true, false, false, false
	body.Parent = model
	model.PrimaryPart = body
	model.Parent = lineTrucks
end

return "models and surfaces rebuilt"
