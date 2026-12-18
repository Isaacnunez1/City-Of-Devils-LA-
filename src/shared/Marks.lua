--[[
	Marks: crew tags (DESIGN.md 13b item 6). A crew that holds a block sprays its tag on the
	block's tag spots (parts tagged TagSpot, from tools/build_murals.luau M.tags()). Taking a
	block means painting the old crew's tag out first. Tags are made-up words from a fixed set,
	painted in one of a few colours: no free drawing, no real gang signs or colours (section 14:
	no red, blue or purple, no yellow-and-black).
	Pictures: Art.crewTag in tools/build_art.luau (white paint, dark line; the colour is Decal.Color3).
]]

local Marks = {}

Marks.Tags = {
	{ Word = "OMEN", Id = 81330760706576 },
	{ Word = "ECHO", Id = 140365940141975 },
	{ Word = "KAOS", Id = 129747871378597 },
	{ Word = "NOVA", Id = 94876475461067 },
	{ Word = "VYPR", Id = 112601876975279 },
	{ Word = "RUKS", Id = 93339951614064 },
	{ Word = "SOLO", Id = 90280619592633 },
	{ Word = "DUSK", Id = 78333606085280 },
}
Marks.Buff = 101910829476938 -- the grey patch over a painted-out tag

Marks.Colors = {
	{ Name = "Bone", Color = Color3.fromRGB(214, 206, 188) },
	{ Name = "Rust", Color = Color3.fromRGB(160, 82, 50) },
	{ Name = "Ochre", Color = Color3.fromRGB(188, 146, 62) },
	{ Name = "Teal", Color = Color3.fromRGB(58, 140, 132) },
	{ Name = "Pink", Color = Color3.fromRGB(204, 112, 146) },
	{ Name = "Silver", Color = Color3.fromRGB(164, 170, 176) },
	{ Name = "Lime", Color = Color3.fromRGB(132, 176, 70) },
	{ Name = "Orange", Color = Color3.fromRGB(214, 118, 46) },
}
Marks.BuffColor = Color3.fromRGB(150, 146, 138)

Marks.Spray = 3.5 -- seconds holding E to tag a wall
Marks.PaintOut = 2.5 -- seconds holding E to paint an old tag out
Marks.Reach = 9 -- studs from the wall
Marks.Change = 86400 -- seconds between two changes of a crew's tag
Marks.Respect = 1 -- what a fresh tag on your block does for you there (Territory.feel)

-- The crew's tag and colour (numbers into the lists). A crew that never picked one gets one
-- from its id, so every crew has a tag from the start.
function Marks.of(id, saved)
	if saved and Marks.Tags[saved.T] and Marks.Colors[saved.C] then
		return saved.T, saved.C
	end
	local h = 0
	for i = 1, #id do
		h = (h * 31 + string.byte(id, i)) % 2147483647
	end
	return h % #Marks.Tags + 1, (h // #Marks.Tags) % #Marks.Colors + 1
end

return Marks
