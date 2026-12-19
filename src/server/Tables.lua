--[[
	Tables: the quiet side of the dayroom (County.Tables, County.Library, County.Letters are the data,
	JailBuilder J.tables the places). No stakes, ever.
	- Dominoes (part DominoTable): a real draw game against an inmate (Jail.borrow), seven each,
	  match the ends, played in the talk box; the tiles go down on the table for everyone to see.
	- Chess (part ChessBoard): three stretches of a game, you pick how to play each one; every
	  player across the board leans one way, and the dayroom tells you which.
	  Wins at both are saved as data.Tables = { Dom, Chess }; the best in the server is chalked on
	  the wall (part TableBoard).
	- The library (part BookShelf): pick a book, read a chapter (Act "Read"). Finishing a book is
	  saved in data.Read[key] and sets player attribute Read<key>: Locks (Server.Theft), Chess
	  (here), Money (Inventory.weekLeft).
	- Letters (part LetterDesk): a stamp each. Nene writes back once a stay with a little on your
	  books (Jail.books); the crew gets one of three lines (Orgs.tellId).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local County = require(ReplicatedStorage.Shared.County)
local Data = require(script.Parent.Data)
local Dialog = require(script.Parent.Dialog)
local Goods = require(ReplicatedStorage.Shared.Goods)
local Inventory = require(script.Parent.Inventory)
local Jail = require(script.Parent.Jail)
local Orgs = require(script.Parent.Orgs)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local T, B, LT = County.Tables, County.Library, County.Letters
local L = T.Lines

local Tables = {}

local rng = Random.new()
local place, domPart, board, slate
local stools = { Dom = {}, Chess = {} } -- spot parts
local games = {} -- [kind] = the game being played there
local reading = {} -- [player] = true while a chapter is being read

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function open(cfg)
	return cfg.Open[Jail.now() or ""] == true
end

local function rootOf(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function chalk(part, text)
	local gui = part:FindFirstChild("Chalk")
	if not gui then
		gui = Instance.new("SurfaceGui")
		gui.Name, gui.Face, gui.PixelsPerStud = "Chalk", Enum.NormalId.Front, 40
		gui.LightInfluence, gui.SizingMode = 1, Enum.SurfaceGuiSizingMode.PixelsPerStud
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
		label.Font, label.TextScaled, label.TextWrapped = Enum.Font.PermanentMarker, true, true
		label.TextColor3, label.TextTransparency = Color3.fromRGB(226, 224, 214), 0.15
		label.Parent = gui
		gui.Parent = part
	end
	gui.Text.Text = text
end

-- The best at each table among the people in this server.
local function kings()
	if not slate then
		return
	end
	local lines = { "TABLE KINGS" }
	for _, kind in { { "Dom", "DOMINOES" }, { "Chess", "CHESS" } } do
		local best, n = nil, 0
		for _, player in Players:GetPlayers() do
			local data = Data.get(player)
			local wins = data and data.Tables and data.Tables[kind[1]] or 0
			if wins > n then
				best, n = player, wins
			end
		end
		table.insert(lines, kind[2] .. "  " .. (best and best.DisplayName:upper():sub(1, 12) .. "  " .. n or "-"))
	end
	chalk(slate, table.concat(lines, "\n"))
end

local function won(player, kind)
	local data = Data.get(player)
	if not data then
		return
	end
	data.Tables = data.Tables or {}
	data.Tables[kind] = (data.Tables[kind] or 0) + 1
	local n = (data.Tables.Dom or 0) + (data.Tables.Chess or 0)
	Remotes.notify(player, L.Wins:format(n, n == 1 and "" or "s"))
	Jail.respect(player, County.Inside.Gain.Tables)
	kings()
end

-- Sitting down at a stool: a seat made for it, the hips where Objects.seat would put them.
local function hipsOf(stool)
	return CFrame.lookAlong(stool.Position + Vector3.new(0, Config.SeatHeight, 0), stool.CFrame.LookVector)
end

local function sitDown(player, stool)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return nil
	end
	local hips = hipsOf(stool)
	local seat = Instance.new("Seat")
	seat.Name, seat.Size, seat.Transparency = "TableSeat", Vector3.new(1.6, 0.4, 1.4), 1
	seat.Anchored, seat.CanCollide, seat.CanQuery, seat.CanTouch = true, false, false, false
	seat.CFrame = hips * CFrame.new(0, -1.2, 0)
	seat.Parent = place
	Security.allowTeleport(player, 2)
	seat:Sit(humanoid)
	task.delay(0.1, function()
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld.C0, weld.C1 = seat.CFrame:ToObjectSpace(hips), CFrame.identity
		end
	end)
	character:SetAttribute("Seated", true) -- Client.Bodies does the rest
	return seat
end

local function getUp(player, seat, stool)
	if seat then
		seat:Destroy()
	end
	local character = player.Character
	if not character then
		return
	end
	character:SetAttribute("Seated", nil)
	character:SetAttribute("Act", nil)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Sit = false
	end
	if stool and (character:GetPivot().Position - stool.Position).Magnitude < 4 then
		local hips = hipsOf(stool)
		Security.allowTeleport(player, 2)
		character:PivotTo(hips.Rotation + (stool.CFrame * CFrame.new(0, 0, 1.5)).Position + Vector3.new(0, 3, 0))
	end
end

-- Where you sit (the free stool nearest you) and where they sit (across from you).
local function places(kind, player)
	local root = rootOf(player)
	local mine, far = nil, math.huge
	for _, s in stools[kind] do
		local d = (s.Position - root.Position).Magnitude
		if d < far then
			mine, far = s, d
		end
	end
	if not mine then
		return nil
	end
	local center = (kind == "Dom" and domPart or board).Position
	local across = nil
	for _, s in stools[kind] do
		if s ~= mine and math.sign(s.Position.X - center.X) == math.sign(mine.Position.X - center.X) then
			across = s
		end
	end
	return mine, across
end

-- Common start and end of a game at a table.
local function begin(kind, player)
	if games[kind] then
		Remotes.notify(player, L.Taken)
		return nil
	end
	if not open(T) then
		Remotes.notify(player, L.Shut)
		return nil
	end
	if player.Character and player.Character:GetAttribute("Seated") then
		return nil
	end
	local mine, across = places(kind, player)
	local root = rootOf(player)
	local one = mine and across and root and Jail.borrow(root.Position)
	if not one then
		return nil
	end
	local g = { kind = kind, player = player, one = one, stool = mine, across = across, parts = {} }
	games[kind] = g
	g.seat = sitDown(player, mine)
	task.spawn(function()
		local person = one.person
		person:go(across.Position, 5.4)
		if games[kind] == g and person:alive() then
			person:sit(hipsOf(across))
		end
	end)
	return g
end

local function finish(g)
	if games[g.kind] ~= g then
		return
	end
	games[g.kind] = nil
	Dialog.close(g.player)
	getUp(g.player, g.seat, g.stool)
	for _, p in g.parts do
		p:Destroy()
	end
	for _, p in g.standing or {} do
		p:Destroy()
	end
	task.delay(2, function()
		if g.one.person:alive() then
			g.one.person:stand()
		end
		Jail.giveBack(g.one)
	end)
	if g.kind == "Chess" then
		task.delay(3, Tables.setBoard)
	end
end

-- Dominoes -------------------------------------------------------------------------------------
local function tileText(t)
	return t[1] .. "-" .. t[2]
end

local function pips(hand)
	local n = 0
	for _, t in hand do
		n += t[1] + t[2]
	end
	return n
end

local function fits(g, t)
	if not g.left then
		return { "L" }
	end
	local out = {}
	if t[1] == g.left or t[2] == g.left then
		table.insert(out, "L")
	end
	if (t[1] == g.right or t[2] == g.right) and not (g.left == g.right and #out > 0) then
		table.insert(out, "R")
	end
	return out
end

local function plays(g, hand)
	local list = {}
	for i, t in hand do
		for _, side in fits(g, t) do
			table.insert(list, { i = i, side = side, t = t })
		end
	end
	table.sort(list, function(a, b)
		return a.t[1] + a.t[2] > b.t[1] + b.t[2]
	end)
	return list
end

local function tilePart(g, t, side)
	local n = g.count[side]
	g.count[side] += 1
	local k = n -- 0 = the first tile, in the middle
	local x, z = 0, 0
	if k > 0 then
		local row = (k - 1) // 5
		x = ((k - 1) % 5 + 1) * 0.54 * (side == "L" and -1 or 1)
		z = row * 0.34 * (side == "L" and 1 or -1)
	end
	local p = Instance.new("Part")
	p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery = "Domino", Vector3.new(0.5, 0.1, 0.26), true, false, false
	p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(226, 222, 206)
	p.CFrame = domPart.CFrame * CFrame.new(x, 0.02, z)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.PixelsPerStud, gui.SizingMode = Enum.NormalId.Top, 80, Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.LightInfluence = 1
	local label = Instance.new("TextLabel")
	label.Size, label.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	label.Font, label.TextScaled = Enum.Font.GothamBold, true
	label.TextColor3 = Color3.fromRGB(30, 30, 32)
	local a, b = t[1], t[2]
	if side == "L" then
		a, b = b, a
	end
	label.Text = a .. " | " .. b
	label.Parent = gui
	gui.Parent = p
	p.Parent = place
	table.insert(g.parts, p)
	Remotes.WorldSound:FireAllClients("HitWood", p.Position)
end

-- The tiles in each hand stand on edge in front of whoever holds them, backs out.
local function hands(g)
	for _, p in g.standing or {} do
		p:Destroy()
	end
	g.standing = {}
	for _, who in { { g.hand, g.stool }, { g.them, g.across } } do
		local rel = domPart.CFrame:PointToObjectSpace(who[2].Position) -- the table's own frame
		local edge = domPart.CFrame * CFrame.new(rel.X, 0.19, math.sign(rel.Z) * 1.2) -- on the near edge, in front of them
		for i = 1, #who[1] do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Anchored, p.CanCollide, p.CanQuery = "Domino", Vector3.new(0.26, 0.42, 0.08), true, false, false
			p.Material, p.Color = Enum.Material.SmoothPlastic, Color3.fromRGB(30, 30, 32)
			p.CFrame = edge * CFrame.new((i - (#who[1] + 1) / 2) * 0.3, 0, 0)
			p.Parent = place
			table.insert(g.standing, p)
		end
	end
end

local function domEnd(g, text, youWon)
	if games.Dom ~= g then
		return
	end
	for _, p in g.standing or {} do
		p:Destroy()
	end
	g.one.person:say(text)
	if youWon then
		won(g.player, "Dom")
	end
	g.done = true
	task.delay(4, finish, g)
end

local function lay(g, hand, play)
	table.remove(hand, play.i)
	local t = play.t
	if not g.left then
		g.left, g.right = t[1], t[2]
		tilePart(g, t, "L")
		g.count.R = 1
		return
	end
	if play.side == "L" then
		g.left = t[1] == g.left and t[2] or t[1]
	else
		g.right = t[1] == g.right and t[2] or t[1]
	end
	tilePart(g, t, play.side)
end

local yourTurn -- (g, said)

local function blocked(g)
	local mine, theirs = pips(g.hand), pips(g.them)
	if mine == theirs then
		domEnd(g, L.Blocked .. " Even. Nobody.", false)
	else
		Remotes.notify(g.player, L.Blocked .. " You " .. mine .. ", them " .. theirs .. ".")
		domEnd(g, mine < theirs and pick(L.DomLost) or pick(L.DomWon), mine < theirs)
	end
end

local function theirTurn(g)
	task.wait(rng:NextNumber(T.Think[1], T.Think[2]))
	if games.Dom ~= g or g.done then
		return
	end
	local list = plays(g, g.them)
	local said = nil
	while #list == 0 and #g.yard > 0 do
		table.insert(g.them, table.remove(g.yard))
		said = pick(L.Draws)
		list = plays(g, g.them)
	end
	if #list == 0 then
		g.passes += 1
		said = pick(L.Knock)
		if g.passes >= 2 then
			hands(g)
			blocked(g)
			return
		end
	else
		g.passes = 0
		lay(g, g.them, list[1])
		said = rng:NextNumber() < 0.4 and pick(L.Slap) or said
		if #g.them == 0 then
			domEnd(g, pick(L.DomWon), false)
			return
		end
	end
	if said then
		g.one.person:say(said)
	end
	hands(g)
	yourTurn(g, said)
end

yourTurn = function(g, said)
	if games.Dom ~= g or g.done then
		return
	end
	local list = plays(g, g.hand)
	local choices = {}
	for k = 1, math.min(#list, T.Most) do
		local p = list[k]
		local text = "Play " .. tileText(p.t)
		if g.left then
			text ..= " on the " .. (p.side == "L" and g.left or g.right)
		end
		table.insert(choices, { "play|" .. p.i .. "|" .. p.side, text })
	end
	if #list == 0 then
		if #g.yard > 0 then
			table.insert(choices, { "draw", "Draw from the boneyard (" .. #g.yard .. " left)" })
		else
			table.insert(choices, { "knock", "Knock. You can't go" })
		end
	end
	table.insert(choices, { "quit", "Get up" })
	local shown = {}
	for _, t in g.hand do
		table.insert(shown, tileText(t))
	end
	local board_ = g.left and ("Ends " .. g.left .. " and " .. g.right) or "Nothing down yet. You go first"
	local line = (said and said .. "\n" or "") .. board_ .. ". Boneyard " .. #g.yard .. ". They hold " .. #g.them .. ".\nYou: " .. table.concat(shown, "   ")
	Dialog.open(g.player, domPart, g.one.who.Name, line, choices, function(key)
		if games.Dom ~= g or g.done then
			return
		end
		if key == "quit" then
			Remotes.notify(g.player, L.Quit)
			finish(g)
		elseif key == "draw" then
			if #g.yard > 0 and #plays(g, g.hand) == 0 then
				table.insert(g.hand, table.remove(g.yard))
				hands(g)
			end
			task.delay(0.2, yourTurn, g, nil)
		elseif key == "knock" then
			g.passes += 1
			if g.passes >= 2 then
				blocked(g)
			else
				task.spawn(theirTurn, g)
			end
		else
			local i, side = key:match("^play|(%d+)|(%a)$")
			i = tonumber(i)
			local t = i and g.hand[i]
			if not t then
				return
			end
			local ok = false
			for _, s in fits(g, t) do
				ok = ok or s == side
			end
			if not ok then
				task.delay(0.2, yourTurn, g, nil)
				return
			end
			g.passes = 0
			lay(g, g.hand, { i = i, side = side, t = t })
			hands(g)
			if #g.hand == 0 then
				Remotes.notify(g.player, "Domino. You're out.")
				domEnd(g, pick(L.DomLost), true)
				return
			end
			task.spawn(theirTurn, g)
		end
	end)
end

local function dominoes(player)
	local g = begin("Dom", player)
	if not g then
		return
	end
	local set = {}
	for a = 0, 6 do
		for b = a, 6 do
			table.insert(set, { a, b })
		end
	end
	for i = #set, 2, -1 do
		local j = rng:NextInteger(1, i)
		set[i], set[j] = set[j], set[i]
	end
	g.hand, g.them, g.yard = {}, {}, set
	for _ = 1, T.Hand do
		table.insert(g.hand, table.remove(g.yard))
		table.insert(g.them, table.remove(g.yard))
	end
	g.count, g.passes = { L = 0, R = 0 }, 0
	hands(g)
	local said = pick(L.Dom)
	g.one.person:say(said)
	yourTurn(g, said)
end

-- Chess ----------------------------------------------------------------------------------------
local pieces = {} -- the men on the board: { part, side = "near" | "far", i, j, king }

local function square(i, j, high)
	return board.CFrame * CFrame.new(-1.44 + 0.18 + i * 0.36, 0.03 + high / 2, -1.44 + 0.18 + j * 0.36)
end

function Tables.setBoard()
	if not board or games.Chess then
		return
	end
	for _, p in pieces do
		p.part:Destroy()
	end
	pieces = {}
	local BACK = { 0.4, 0.36, 0.38, 0.48, 0.52, 0.38, 0.36, 0.4 } -- rook, knight, bishop, queen, king...
	for _, side in { { "near", 7, 6, Color3.fromRGB(220, 214, 196) }, { "far", 0, 1, Color3.fromRGB(36, 34, 32) } } do
		for i = 0, 7 do
			for _, row in { { side[2], BACK[i + 1] }, { side[3], 0.26 } } do
				local high = row[2]
				local p = Instance.new("Part")
				p.Name, p.Shape = "ChessMan", Enum.PartType.Cylinder
				p.Size = Vector3.new(high, 0.24, 0.24)
				p.Anchored, p.CanCollide, p.CanQuery = true, false, false
				p.Material, p.Color = Enum.Material.SmoothPlastic, side[4]
				p.CFrame = square(i, row[1], high) * CFrame.Angles(0, 0, math.pi / 2)
				p.Parent = place
				table.insert(pieces, { part = p, side = side[1], i = i, j = row[1], high = high, king = row[1] == side[2] and i == 4 })
			end
		end
	end
end

local function taken(i, j)
	for _, p in pieces do
		if p.i == i and p.j == j then
			return true
		end
	end
	return false
end

local function shuffleMen(side, n)
	for _ = 1, n do
		local list = {}
		for _, p in pieces do
			if p.side == side and not p.king then
				table.insert(list, p)
			end
		end
		local p = #list > 0 and pick(list)
		if p then
			for _ = 1, 8 do
				local i, j = rng:NextInteger(0, 7), rng:NextInteger(2, 5)
				if not taken(i, j) then
					p.i, p.j = i, j
					p.part.CFrame = square(i, j, p.high) * CFrame.Angles(0, 0, math.pi / 2)
					break
				end
			end
		end
	end
	Remotes.WorldSound:FireAllClients("HitWood", board.Position)
end

local function capture(side)
	for k, p in pieces do
		if p.side == side and not p.king then
			p.part:Destroy()
			table.remove(pieces, k)
			return
		end
	end
end

local function chessTurn(g, said)
	if games.Chess ~= g then
		return
	end
	local line = (said and said .. "\n" or "") .. L.Phases[g.phase]
	Dialog.open(g.player, board, g.one.who.Name, line, {
		{ "Attack", "Go at him" },
		{ "Trade", "Trade pieces off" },
		{ "Hold", "Sit tight" },
		{ "quit", "Get up" },
	}, function(key)
		if games.Chess ~= g then
			return
		end
		if key == "quit" then
			Remotes.notify(g.player, L.Quit)
			finish(g)
			return
		end
		if not T.Styles[key] then
			return
		end
		local theirs = rng:NextNumber() < T.Lean and g.lean or pick({ "Attack", "Trade", "Hold" })
		local result
		if T.Styles[key] == theirs then
			g.score += 1
			result = pick(L.YouAhead)
			capture("far")
		elseif T.Styles[theirs] == key then
			g.score -= 1
			result = pick(L.TheyAhead)
			capture("near")
		else
			result = pick(L.Even)
		end
		shuffleMen("near", 2)
		local moved = pick(L.Moves[key]) .. " " .. result
		task.delay(rng:NextNumber(T.Think[1], T.Think[2]), function()
			if games.Chess ~= g then
				return
			end
			shuffleMen("far", 2)
			g.phase += 1
			if g.phase <= #L.Phases then
				chessTurn(g, moved)
				return
			end
			local book = g.player:GetAttribute("ReadChess") and T.Book or 0
			local outcome = g.score
			if outcome == 0 then
				local r = rng:NextNumber()
				outcome = r < 0.3 and 0 or (rng:NextNumber() < 0.5 + book and 1 or -1)
			end
			if outcome > 0 then
				g.one.person:say(pick(L.DomLost))
				Remotes.notify(g.player, moved .. " " .. L.Checkmate)
				won(g.player, "Chess")
			elseif outcome < 0 then
				g.one.person:say("Mate.")
				Remotes.notify(g.player, moved .. " " .. L.Mated)
			else
				Remotes.notify(g.player, moved .. " " .. L.Draw)
			end
			Dialog.close(g.player)
			task.delay(4, finish, g)
		end)
	end)
end

local function chess(player)
	local g = begin("Chess", player)
	if not g then
		return
	end
	local style = pick(T.Players)
	g.lean, g.score, g.phase = style.Lean, 0, 1
	Tables.setBoard()
	g.one.person:say(pick(L.Chess))
	chessTurn(g, style.Tell:format(g.one.who.Name))
end

-- The library ----------------------------------------------------------------------------------
local function readAttributes(player)
	local data = Data.get(player)
	for _, book in B.Books do
		local n = data and data.Read and data.Read[book.Key] or 0
		player:SetAttribute("Read" .. book.Key, n >= #book.Chapters or nil)
	end
end

local function read(player, book, shelf)
	local data = Data.get(player)
	if not data or reading[player] then
		return
	end
	data.Read = data.Read or {}
	local n = data.Read[book.Key] or 0
	if n >= #book.Chapters then
		Remotes.notify(player, B.Lines.Done)
		return
	end
	reading[player] = true
	local character = player.Character
	local root0 = character and character:FindFirstChild("HumanoidRootPart")
	local prop
	if root0 then -- held open in front of the chest, between the hands, tilted up at the face
		prop = Instance.new("Part")
		prop.Name, prop.Size, prop.Massless = "Paperback", Vector3.new(1.1, 0.06, 0.78), true
		prop.CanCollide, prop.CanQuery, prop.CanTouch = false, false, false
		prop.Color, prop.Material = Color3.fromRGB(150, 70, 56), Enum.Material.Plastic
		prop.CFrame = root0.CFrame * CFrame.new(0, 0.55, -1.25) * CFrame.Angles(0.7, 0, 0)
		local pages = Instance.new("Part")
		pages.Name, pages.Size, pages.Massless = "Pages", Vector3.new(1, 0.06, 0.7), true
		pages.CanCollide, pages.CanQuery, pages.CanTouch = false, false, false
		pages.Color, pages.Material = Color3.fromRGB(222, 214, 190), Enum.Material.SmoothPlastic
		pages.CFrame = prop.CFrame * CFrame.new(0, 0.05, 0)
		pages.Parent = prop
		for _, p in { prop, pages } do
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = p, root0
			weld.Parent = p
		end
		prop.Parent = character
		character:SetAttribute("Act", "Read")
	end
	Remotes.notify(player, "You pull " .. book.Name .. " off the shelf.")
	local t0 = os.clock()
	local root = rootOf(player)
	local start = root and root.Position
	while os.clock() - t0 < B.Hold do
		task.wait(0.25)
		root = rootOf(player)
		if not root or not start or (root.Position - start).Magnitude > 3 or not Jail.inside(player) then
			break
		end
	end
	local finished = os.clock() - t0 >= B.Hold
	if prop then
		prop:Destroy()
	end
	if character and character:GetAttribute("Act") == "Read" then
		character:SetAttribute("Act", nil)
	end
	reading[player] = nil
	if not finished then
		return
	end
	n += 1
	data.Read[book.Key] = n
	Remotes.notify(player, B.Lines.Chapter:format(n, #book.Chapters, book.Chapters[n]))
	readAttributes(player)
end

local function shelfOf(part)
	local prompt = Use.prompt(part, "Read", "Library")
	prompt.MaxActivationDistance = 6
	Use.on(prompt, part, function(player)
		if not Jail.inside(player) then
			return
		end
		if not open(B) then
			Remotes.notify(player, B.Lines.Shut)
			return
		end
		local data = Data.get(player)
		local choices = {}
		for k, book in B.Books do
			local n = data and data.Read and data.Read[book.Key] or 0
			local text = book.Name .. (n >= #book.Chapters and "  (read)" or n > 0 and "  (chapter " .. n + 1 .. ")" or "")
			table.insert(choices, { "book|" .. k, text })
		end
		table.insert(choices, { "leave", "Put it back" })
		Dialog.open(player, part, "Library", B.Lines.Pick, choices, function(key)
			local book = B.Books[tonumber(key:match("^book|(%d+)$") or "") or 0]
			if book and Jail.inside(player) then
				task.spawn(read, player, book, part)
			end
		end)
	end)
end

-- Letters --------------------------------------------------------------------------------------
local function stamp(player)
	if Goods.count(Inventory.goods(player), "Stamps") < LT.Stamps then
		Remotes.notify(player, LT.NoStamps)
		return false
	end
	Inventory.takeGoods(player, "Stamps", LT.Stamps)
	return true
end

local function deskOf(part)
	local prompt = Use.prompt(part, "Write a letter", "")
	prompt.MaxActivationDistance = 6
	Use.on(prompt, part, function(player)
		if not Jail.inside(player) then
			return
		end
		local choices = {}
		local Mail = require(script.Parent.Mail)
		if Mail.count(player) > 0 then
			table.insert(choices, { "mail", ("Read your mail (%d)"):format(Mail.count(player)) })
		end
		for _, to in LT.To do
			table.insert(choices, { to.Key, to.Name })
		end
		table.insert(choices, { "leave", "Not now" })
		Dialog.open(player, part, "Letter", "A pad, a pen on a string, and a slot that says MAIL. A letter costs a stamp.", choices, function(key)
			local jail = Jail.inside(player)
			if not jail then
				return
			end
			if key == "mail" then
				Mail.open(player)
			elseif key == "Nene" then
				if not stamp(player) then
					return
				end
				Remotes.notify(player, LT.To[1].Says .. " " .. LT.Sent)
				if not jail.NeneWrote then
					jail.NeneWrote = true
					task.delay(LT.Nene.Wait, function()
						if player.Parent and Jail.inside(player) == jail then
							Jail.books(player, LT.Nene.Books, "Nene")
							require(script.Parent.Mail).send(player, "Nene", pick(LT.Back):format(LT.Nene.Books))
						end
					end)
				end
			elseif key == "Crew" then
				local org = Orgs.of(player)
				if not org then
					Remotes.notify(player, LT.NoCrew)
					return
				end
				local lines = {}
				for k, c in LT.Crew do
					table.insert(lines, { "crew|" .. k, c.Name })
				end
				table.insert(lines, { "leave", "Never mind" })
				task.delay(0.2, Dialog.open, player, part, "Letter", LT.To[2].Says, lines, function(key2)
					local c = LT.Crew[tonumber(key2:match("^crew|(%d+)$") or "") or 0]
					local mine = Orgs.of(player)
					if not c or not mine or not Jail.inside(player) or not stamp(player) then
						return
					end
					Orgs.tellId(mine.id, 0, c.Text:format(player.DisplayName), "Letter")
					Remotes.notify(player, LT.Sent)
				end)
			end
		end)
	end)
end

-- ----------------------------------------------------------------------------------------------
function Tables.setup(player)
	readAttributes(player)
	task.defer(kings)
end

function Tables.init()
	local jail = workspace.City:WaitForChild("Jail", 10)
	place = jail and jail:FindFirstChild("Tables")
	if not place then
		warn("No jail tables: require(ServerStorage.JailBuilder).tables(workspace.City.Jail)")
		return
	end
	domPart, board, slate = place:FindFirstChild("DominoTable"), place:FindFirstChild("ChessBoard"), place:FindFirstChild("TableBoard")
	for _, s in place:GetChildren() do
		if s.Name == "Stool" and stools[s:GetAttribute("Table")] then
			table.insert(stools[s:GetAttribute("Table")], s)
		end
	end
	if domPart then
		local prompt = Use.prompt(domPart, "Play dominoes", "")
		prompt.MaxActivationDistance = 6
		Use.on(prompt, domPart, function(player)
			if Jail.inside(player) then
				dominoes(player)
			end
		end)
	end
	if board then
		local prompt = Use.prompt(board, "Play chess", "")
		prompt.MaxActivationDistance = 6
		Use.on(prompt, board, function(player)
			if Jail.inside(player) then
				chess(player)
			end
		end)
		Tables.setBoard()
	end
	if place:FindFirstChild("BookShelf") then
		shelfOf(place.BookShelf)
	end
	if place:FindFirstChild("LetterDesk") then
		deskOf(place.LetterDesk)
	end
	kings()
	-- a game ends when you leave the table, leave the jail, or the schedule moves on
	task.spawn(function()
		while true do
			task.wait(1)
			for _, g in games do
				local p = g.player
				local root = p.Parent and rootOf(p)
				local part = g.kind == "Dom" and domPart or board
				local seated = g.seat and g.seat.Occupant ~= nil
				g.sat = g.sat or seated
				if not root or not Jail.inside(p) or not open(T) or (root.Position - part.Position).Magnitude > 9 or not g.one.person:alive() or g.sat and not seated then
					finish(g)
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		reading[player] = nil
		for _, g in games do
			if g.player == player then
				finish(g)
			end
		end
		task.defer(kings)
	end)
end

return Tables
