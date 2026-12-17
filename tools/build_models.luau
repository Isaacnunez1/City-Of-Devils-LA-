--[[
	Rebuilds ServerStorage.CityAssets (cars, truck, props, plants) and the city's
	surfaces from the assets uploaded to the owner's Roblox account.
	Only needed if they go missing from the place. Run it in Studio's command bar
	while logged in as the owner, then run the CityBuilder stages.
]]

local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local V, rgb = Vector3.new, Color3.fromRGB

-- name, mesh, texture, size, paint tint (optional)
local MODELS = {
	{ "Car1", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8) },
	{ "Car2", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8), rgb(70, 96, 140) },
	{ "Car3", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8), rgb(64, 66, 72) },
	{ "Car4", 110941938139312, 93299251968594, V(6.6, 4.8, 13.8), rgb(176, 160, 132) },
	{ "Car5", 119920798151293, 109165375919221, V(7, 6.9, 12.4) },
	{ "Car6", 119920798151293, 109165375919221, V(7, 6.9, 12.4), rgb(255, 150, 120) },
	{ "Car7", 91222547758001, 115004976742246, V(7, 4.6, 13.8) },
	{ "Car8", 91222547758001, 115004976742246, V(7, 4.6, 13.8), rgb(120, 90, 110) },
	{ "BoxTruck", 92520789868797, 130602373488744, V(9, 11.5, 19.5) },
	{ "Dumpster", 70835448125432, 109567059023411, V(6.6, 4.9, 4.4) },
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
	local part = add(m[1], m[2], m[4], Enum.CollisionFidelity.Default)
	part.TextureID = asset(m[3])
	if m[5] then
		local paint = Instance.new("SurfaceAppearance")
		paint.ColorMap = asset(m[3])
		paint.Color = m[5]
		paint.Parent = part
	end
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

return "models and surfaces rebuilt"
