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
	{ "MotorSedan", 133943543681579, 108385382210453, V(7, 4.447, 13.652) },
	{ "MotorSedanWheel", 92164315181169, 118313097350850, V(1.02, 2.21, 2.21) },
	{ "MotorSuv", 91769878539673, 75285976424782, V(7.715, 7.4, 14.389) },
	{ "MotorSuvWheel", 122338465305159, 104104720109669, V(1.2, 3.1, 3.1) },
	{ "MotorVan", 131567586271642, 103580598681776, V(8, 6.488, 14.322) },
	{ "MotorVanWheel", 114619925797593, 138907820141279, V(1.1, 2.79, 2.79) },
	{ "MotorBox", 96878054381618, 103214817239605, V(9, 11.575, 15.997) },
	{ "MotorBoxWheel", 94737729248984, 108647877417800, V(1.8, 2.97, 2.97) },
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

-- The gun, the hands that hold it, a shell and a bullet hole: name, mesh, size, place relative to the gun
local GUN = {
	{ "Frame", 76871263218815, V(0.2028, 0.7614, 1.2762), V(-0.0018, -0.2673, -0.4281) },
	{ "Dots", 139258208759816, V(0.0900, 0.0148, 0.9276), V(0.0000, 0.1788, -0.4800) },
	{ "Magazine", 78542473851267, V(0.1944, 0.6318, 0.3840), V(0.0000, -0.3951, 0.0300) },
	{ "Trigger", 75544782396785, V(0.0432, 0.1470, 0.0630), V(0.0000, -0.1755, -0.3585) },
	{ "Slide", 111450117487434, V(0.1572, 0.1908, 1.0800), V(0.0000, 0.0966, -0.4980) },
	{ "Casing", 113007011710583, V(0.0588, 0.0588, 0.1152), V(0.0000, 0.0000, -0.0006) },
	{ "RightGrip", 95051418625538, V(0.8946, 1.0746, 2.5320), V(0.2426, -0.5726, 0.8039) },
	{ "RightGripSleeve", 96329936515671, V(0.7667, 0.8221, 1.2752), V(0.3861, -0.7760, 1.3307) },
	{ "LeftMagazine", 83137525950854, V(1.3909, 1.5340, 2.0638), V(-0.5343, -1.0628, 0.7980) },
	{ "LeftMagazineSleeve", 83973266600092, V(1.0252, 1.0439, 1.2316), V(-0.7574, -1.3308, 1.1908) },
	{ "LeftSupport", 113844271416383, V(1.4826, 1.1924, 2.3752), V(-0.4885, -0.6936, 0.7623) },
	{ "LeftSupportSleeve", 132107320224557, V(1.0283, 0.9108, 1.3226), V(-0.7595, -0.8821, 1.2429) },
	{ "Hole", 75891117826246, V(0.3461, 0.3020, 0.0030), V(-0.0288, -0.0036, -0.0015) },
	{ "ChainLink", 70807496320209, V(8.0311, 8.0311, 0.0200) },
}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local gunModels = ReplicatedStorage:FindFirstChild("GunModels") or Instance.new("Folder")
gunModels.Name = "GunModels"
gunModels.Parent = ReplicatedStorage
for _, g in GUN do
	local home = g[1] == "ChainLink" and ServerStorage.CityAssets or gunModels
	local old = home:FindFirstChild(g[1])
	if old then
		old:Destroy()
	end
	local part = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. string.format("%d", g[2])), { CollisionFidelity = Enum.CollisionFidelity.Box })
	part.Name, part.Size = g[1], g[3]
	part:SetAttribute("Offset", g[4])
	part.Color = g[1] == "Dots" and rgb(64, 190, 84) or rgb(255, 255, 255)
	part.Material = g[1] == "Dots" and Enum.Material.Neon or g[1] == "Hole" and Enum.Material.Concrete or Enum.Material.SmoothPlastic
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.DoubleSided = g[1] == "ChainLink"
	part.Parent = home
end

return "models and surfaces rebuilt"
