--[[
	Stock: what's on each shelf, rack and counter in the shops.
	  Verb  = what the prompt says
	  Items = things for your pockets (Shared.Items)
	  Wear  = clothes, chains and haircuts (Shared.Threads)
]]

local Threads = require(script.Parent.Threads)

local jackets, chains, hair = Threads.inSlot("Layer"), Threads.inSlot("Chain"), Threads.inSlot("Hair")
local extras = {}
for _, slot in { "Hat", "Mask", "Gloves", "Carry" } do
	table.move(Threads.inSlot(slot), 1, #Threads.inSlot(slot), #extras + 1, extras)
end

return {
	Fridge = { Name = "Cold drinks", Verb = "Open the fridge", Items = { "Water", "Soda", "EnergyDrink" } },
	Snacks = { Name = "Snacks", Verb = "Look at the shelf", Items = { "Chips", "Cookies", "Bandage", "EmptyCan", "GasCan" } },
	Deli = { Name = "Hot food", Verb = "Get something to eat", Items = { "Coffee", "HotDog", "Torta" } },
	Bread = { Name = "Pan dulce", Verb = "Look at the bread", Items = { "Bolillo", "Concha", "Coffee" } },
	Kitchen = { Name = "Soul food", Verb = "Order", Items = { "Plate", "Wings", "SweetTea" } },
	Noodles = { Name = "Dumpling house", Verb = "Order", Items = { "Dumplings", "Pho", "MilkTea" } },
	Boba = { Name = "Boba", Verb = "Order", Items = { "MilkTea", "ThaiTea", "Mochi" } },
	NightMarket = { Name = "Night market", Verb = "Order", Items = { "Dumplings", "Skewers", "MilkTea" } },
	Donuts = { Name = "Donuts", Verb = "Look at the donuts", Items = { "Donut", "Coffee" } },
	TacoTruck = { Name = "Tacos", Verb = "Order", Items = { "Taco", "Burrito", "Horchata" } },
	FruitCart = { Name = "Fruit and corn", Verb = "Get something", Items = { "FruitCup", "Elote", "Water" } },
	Vending = { Name = "Vending machine", Verb = "Use the machine", Items = { "Water", "Soda", "Chips", "Cookies" } },
	Records = { Name = "Records", Verb = "Dig through the crate", Items = { "Record1", "Record2", "Record3", "Record4", "Record5" } },
	Gadgets = { Name = "On the wall", Verb = "See what they got", Items = { "Flashlight", "Speaker" } },
	Pawned = { Name = "Pawned stuff", Verb = "Look through it", Items = { "Flashlight", "Speaker", "Lockpick", "Record2", "Record4", "TV", "Laptop", "HomeCam" } },
	Furniture = { Name = "Used furniture", Verb = "Look it over", Items = { "Sofa", "Armchair", "FloorBed", "CoffeeTable", "TV", "FloorLamp", "Rug" } },
	Parts = { Name = "Parts and tools", Verb = "Look at the shelf", Items = { "GasCan", "EmptyCan", "Flashlight", "Lockpick" } },
	Jewelry = { Name = "Chains", Verb = "Look in the case", Wear = chains },
	Haircut = { Name = "Haircuts", Verb = "Sit down", Wear = hair },
	LostFound = { Name = "Lost and found", Verb = "Dig through the rack", Wear = { "DirtyTank", "BlackTank", "GreyTee", "StainJeans", "GreySweats", "BlackJorts", "OldSneakers", "Beanie", "ClothMask", "WorkGloves" } },
	Shirts = { Name = "Shirts", Verb = "Look through the rack", Wear = Threads.inSlot("Top") },
	Pants = { Name = "Pants", Verb = "Look through the rack", Wear = Threads.inSlot("Bottom") },
	Jackets = { Name = "Hoodies and jackets", Verb = "Look through the rack", Wear = jackets },
	Kicks = { Name = "Shoes", Verb = "Look at the shoes", Wear = Threads.inSlot("Shoes") },
	Hats = { Name = "Hats, masks and gloves", Verb = "Look through it", Wear = extras },
}
