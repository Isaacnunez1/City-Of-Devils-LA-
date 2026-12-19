--[[
	Yard: the jail yard's games (County.Yard is the data, JailBuilder J.games the places).
	No stakes, bragging rights only.
	- Basketball: one ball (part Basketball). Pick it up, shoot with Remotes.Yard "shoot" from
	  wherever you stand: the odds fall off with distance from the rim. "Run one" at the chalk
	  wall (part ScoreWall) starts a game to County.Yard.Hoop.To against an inmate (Jail.borrow),
	  by ones, possession changing every shot; the score is chalked on the wall.
	- Weights: curls at the dumbbells (part Dumbbells), pull-ups (part PullUpBar). Every set counts
	  in data.Lift; every Lift.Every sets add Lift.Step to your punches (player attribute Strong,
	  used by Server.Brawl), up to Lift.Most.
	- Handball (part HandballSpot): a rally against the wall, Remotes.Yard "hit" to send it back
	  (character attribute Rally while it's on). The best rally is chalked on the wall (part
	  HandballBoard), for this server.
	Character attributes: Ball (holding the ball), Rally, Act (poses in Client.Bodies).
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local County = require(ReplicatedStorage.Shared.County)
local Data = require(script.Parent.Data)
local Jail = require(script.Parent.Jail)
local Remotes = require(script.Parent.Remotes)
local Security = require(script.Parent.Security)
local Use = require(script.Parent.Use)

local Y = County.Yard
local L = Y.Lines

local Yard = {}

local rng = Random.new()
local place -- the Games model
local ball, home, rim, wall -- the ball, where it lives, the rim's middle, the chalk wall
local holder = nil -- the player holding the ball
local flying = false
local game_ = nil -- { player, one, me, them, turn = "me" | "them", busy }
local rally = {} -- [player] = { n, back = when the ball comes back, window }
local best = { n = 0, name = nil } -- the best rally on the wall
local floorY = 0 -- the yard's ground

local function pick(list)
	return list[rng:NextInteger(1, #list)]
end

local function open()
	return Y.Open[Jail.now() or ""] == true
end

local function rootOf(player)
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function act(player, name)
	if player.Character then
		player.Character:SetAttribute("Act", name)
	end
end

-- Chalk ---------------------------------------------------------------------------------------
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

local function board()
	if not wall then
		return
	end
	if game_ then
		local me = game_.player.DisplayName:upper():sub(1, 12)
		local them = game_.one.who.Name:upper()
		chalk(wall, me .. "  " .. game_.me .. "\n" .. them .. "  " .. game_.them)
	else
		chalk(wall, "NEXT GAME\nTO " .. Y.Hoop.To)
	end
end

-- The ball ------------------------------------------------------------------------------------
local function letGo()
	if holder and holder.Character then
		holder.Character:SetAttribute("Ball", nil)
		if holder.Character:GetAttribute("Act") == "Ball" then
			holder.Character:SetAttribute("Act", nil)
		end
	end
	holder = nil
	local weld = ball:FindFirstChild("Hold")
	if weld then
		weld:Destroy()
	end
	ball.Anchored = true
end

local function rest(at) -- the ball on the ground
	letGo()
	ball.CFrame = CFrame.new(at.X, home.Y, at.Z)
	ball.Prompt.Enabled = true
end

local function hold(character) -- the ball at their chest, a player's or a person's
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return false
	end
	letGo()
	ball.Prompt.Enabled = false
	ball.CFrame = root.CFrame * CFrame.new(0, 0.1, -1.3)
	local weld = Instance.new("WeldConstraint")
	weld.Name = "Hold"
	weld.Part0, weld.Part1 = root, ball
	weld.Parent = ball
	ball.Anchored = false
	character:SetAttribute("Act", "Ball")
	return true
end

local function give(player) -- the ball in their hands
	if not hold(player.Character) then
		return false
	end
	holder = player
	player.Character:SetAttribute("Ball", true)
	return true
end

-- Moves the ball along an arc from a to b, and waits till it's there.
local function arc(a, b, seconds, high)
	ball.Anchored = true
	local start = os.clock()
	while true do
		local t = math.min((os.clock() - start) / seconds, 1)
		local p = a:Lerp(b, t) + Vector3.new(0, 4 * high * t * (1 - t), 0)
		ball.CFrame = CFrame.new(p) * CFrame.Angles(t * 9, 0, 0)
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

local function bounceOut()
	local away = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1.4, -0.2))
	away = away.Magnitude > 0.1 and away.Unit or Vector3.new(0, 0, -1)
	local to = Vector3.new(rim.X, home.Y, rim.Z) + away * rng:NextNumber(5, 11)
	arc(ball.Position, to, 0.7, 1.5)
	Remotes.WorldSound:FireAllClients("Land", to)
	return to
end

local function odds(from)
	local d = ((from - rim) * Vector3.new(1, 0, 1)).Magnitude
	return math.clamp(Y.Hoop.Best - d * Y.Hoop.Drop, Y.Hoop.Worst, Y.Hoop.Best)
end

-- One shot from a hand. Returns whether it went in.
local function shot(from, chance)
	flying = true
	ball.Prompt.Enabled = false
	local made = rng:NextNumber() < chance
	local d = ((from - rim) * Vector3.new(1, 0, 1)).Magnitude
	local target = made and rim + Vector3.new(0, 0.4, 0) or rim + Vector3.new(rng:NextNumber(-0.7, 0.7), 0.3, rng:NextNumber(-0.7, 0.7))
	arc(from, target, 0.55 + d * 0.022, 2.2 + d * 0.12)
	local landed
	if made then -- through the net
		arc(ball.Position, Vector3.new(rim.X, home.Y, rim.Z), 0.45, 0)
		Remotes.WorldSound:FireAllClients("Land", ball.Position)
		landed = ball.Position + Vector3.new(rng:NextNumber(-1.5, 1.5), 0, -rng:NextNumber(1, 3))
		arc(ball.Position, landed, 0.35, 0.4)
	else
		Remotes.WorldSound:FireAllClients("HitMetal", rim)
		landed = bounceOut()
	end
	flying = false
	return made, landed
end

-- A game against an inmate ----------------------------------------------------------------------
local function endGame(text, won)
	local g = game_
	if not g then
		return
	end
	game_ = nil
	if g.one.person:alive() then
		g.one.person:say(text)
		if g.one.person.model:GetAttribute("Act") == "Ball" then
			g.one.person.model:SetAttribute("Act", nil)
		end
	end
	if ball:FindFirstChild("Hold") and not holder then -- it was in their hands
		rest(g.one.person.root.Position)
	end
	task.delay(4, Jail.giveBack, g.one)
	local jail = Jail.inside(g.player)
	if jail and won then
		jail.Hoops = (jail.Hoops or 0) + 1
		Jail.respect(g.player, County.Inside.Gain.Hoops)
	end
	if wall then
		chalk(wall, g.player.DisplayName:upper():sub(1, 12) .. "  " .. g.me .. "\n" .. g.one.who.Name:upper() .. "  " .. g.them)
	end
	task.delay(10, function()
		if not game_ then
			board()
		end
	end)
end

local function score(who)
	local g = game_
	g[who] += 1
	board()
	if g.me >= Y.Hoop.To then
		endGame(pick(L.Won), true)
		Remotes.notify(g.player, "You won " .. g.me .. " to " .. g.them .. ".")
		return true
	elseif g.them >= Y.Hoop.To then
		endGame(pick(L.Lost), false)
		Remotes.notify(g.player, "You lost " .. g.me .. " to " .. g.them .. ".")
		return true
	end
	return false
end

local function theirTurn()
	local g = game_
	if not g then
		return
	end
	g.turn, g.busy = "them", true
	local person = g.one.person
	-- they take it to a spot and let it go
	local way = rng:NextNumber(-1.2, 1.2)
	local far = rng:NextNumber(7, 18)
	local spot = Vector3.new(rim.X + math.sin(way) * far, person.root.Position.Y, rim.Z - math.cos(way) * far)
	hold(person.model)
	person:go(spot, 5.4)
	if game_ ~= g or not person:alive() then
		return
	end
	person:face(Vector3.new(rim.X, spot.Y, rim.Z))
	person.model:SetAttribute("Act", "Shoot")
	letGo()
	task.wait(0.35)
	local made, landed = shot(person.root.Position + Vector3.new(0, 2.6, 0), Y.Hoop.Them)
	person.model:SetAttribute("Act", nil)
	if game_ ~= g then
		return
	end
	person:say(pick(made and L.TheyScore or L.TheyMiss))
	if made and score("them") then
		rest(landed)
		return
	end
	-- your ball: check it up
	task.wait(1)
	if game_ ~= g then
		return
	end
	g.turn, g.busy = "me", false
	if not give(g.player) then
		rest(landed)
	end
end

local function startGame(player)
	if game_ or not Jail.inside(player) then
		return
	end
	if not open() then
		Remotes.notify(player, L.Shut)
		return
	end
	if holder and holder ~= player then
		Remotes.notify(player, L.Taken)
		return
	end
	local root = rootOf(player)
	local one = root and Jail.borrow(root.Position)
	if not one then
		return
	end
	game_ = { player = player, one = one, me = 0, them = 0, turn = "me", busy = false }
	board()
	one.person:say(pick(L.Challenge))
	task.spawn(function()
		one.person:go(Vector3.new(rim.X + 4, root.Position.Y, rim.Z - 12), 5.4)
	end)
	give(player)
end

-- Your shot (game or not).
local function shoot(player)
	if holder ~= player or flying then
		return
	end
	local root = rootOf(player)
	if not root then
		return
	end
	local g = game_ and game_.player == player and game_ or nil
	if g and (g.turn ~= "me" or g.busy) then
		return
	end
	if g then
		g.busy = true
	end
	act(player, "Shoot")
	local from = root.Position + Vector3.new(0, 2.6, 0)
	letGo()
	local made, landed = shot(from, odds(from))
	act(player, nil)
	if g and game_ == g then
		if made then
			local person = g.one.person
			if person:alive() and rng:NextNumber() < 0.5 then
				person:say(pick(L.YouScore))
			end
			if score("me") then
				rest(landed)
				return
			end
		end
		task.wait(0.6)
		if game_ == g then
			theirTurn()
		end
		return
	end
	rest(landed)
end

-- Weights -------------------------------------------------------------------------------------
local function strong(player)
	local data = Data.get(player)
	local sets = data and data.Lift or 0
	player:SetAttribute("Strong", math.min(math.floor(sets / Y.Lift.Every) * Y.Lift.Step, Y.Lift.Most))
end

-- stand = where your feet go for this lift, in the part's frame, facing its +X
local function lift(part, verb, pose, stand)
	local prompt = Use.prompt(part, verb, "", Y.Lift.Hold)
	prompt.MaxActivationDistance = 6
	prompt.PromptButtonHoldBegan:Connect(function(player)
		if Jail.inside(player) then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if root then
				-- step up to it: under the bar, in front of the rack
				local spot = (part.CFrame * stand).Position
				spot = Vector3.new(spot.X, root.Position.Y, spot.Z)
				Security.allowTeleport(player, 2)
				player.Character:PivotTo(CFrame.lookAt(spot, spot + part.CFrame.RightVector))
			end
			act(player, pose)
		end
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		if player.Character and player.Character:GetAttribute("Act") == pose then
			act(player, nil)
		end
	end)
	local last = {}
	Use.on(prompt, part, function(player)
		local data = Data.get(player)
		if not data or not Jail.inside(player) or os.clock() - (last[player] or 0) < Y.Lift.Hold * 0.85 then
			return
		end
		if not open() then
			Remotes.notify(player, L.Shut)
			return
		end
		last[player] = os.clock()
		local was = player:GetAttribute("Strong") or 0
		data.Lift = (data.Lift or 0) + 1
		strong(player)
		local now = player:GetAttribute("Strong") or 0
		if now > was then
			Remotes.notify(player, now >= Y.Lift.Most and L.Strongest or L.Stronger)
		else
			Remotes.notify(player, L.Set:format(data.Lift))
		end
	end)
end

-- Handball ------------------------------------------------------------------------------------
local function handball(spot, face)
	local prompt = Use.prompt(spot, "Play handball", "", 0)
	prompt.MaxActivationDistance = 7
	local H = Y.Handball
	local function finish(player, r)
		rally[player] = nil
		if player.Character then
			player.Character:SetAttribute("Rally", nil)
			if player.Character:GetAttribute("Act") == "Swing" then
				player.Character:SetAttribute("Act", nil)
			end
		end
		if r.ball then
			r.ball:Destroy()
		end
		if r.n > best.n then
			best.n, best.name = r.n, player.DisplayName
			chalk(face, "BEST RALLY\n" .. best.n .. " " .. best.name:upper():sub(1, 12))
			Remotes.notify(player, L.Record:format(r.n))
		else
			Remotes.notify(player, L.Rally:format(r.n))
		end
	end
	local function serve(player, r)
		-- out to the wall and back: the hit has to land while it's coming back
		local root = rootOf(player)
		if not root or rally[player] ~= r then
			return finish(player, r)
		end
		local hand = root.Position + root.CFrame.LookVector * 1.2 + Vector3.new(0, 0.6, 0)
		local onWall = Vector3.new(face.Position.X + 0.4 * math.sign(hand.X - face.Position.X), floorY + rng:NextNumber(2.5, 6), hand.Z + rng:NextNumber(-3, 3))
		local speed = math.max(1 - r.n * H.Faster, H.Least)
		local b = r.ball
		local function fly(a, c, seconds)
			local start = os.clock()
			while rally[player] == r do
				local t = math.min((os.clock() - start) / seconds, 1)
				b.CFrame = CFrame.new(a:Lerp(c, t) + Vector3.new(0, 2 * t * (1 - t), 0))
				if t >= 1 then
					break
				end
				RunService.Heartbeat:Wait()
			end
		end
		fly(hand, onWall, H.Out * speed)
		if rally[player] ~= r then
			return
		end
		Remotes.WorldSound:FireAllClients("Hit", onWall)
		local back = Vector3.new(hand.X + rng:NextNumber(-1, 1), floorY + 1.4, hand.Z + rng:NextNumber(-2.5, 2.5))
		r.hit = false
		r.window = os.clock() + H.Back * speed + H.Window * speed
		fly(onWall, back, H.Back * speed)
		local wait = os.clock() + H.Window * speed
		while rally[player] == r and not r.hit and os.clock() < wait do
			RunService.Heartbeat:Wait()
		end
		if rally[player] ~= r then
			return
		end
		if not r.hit then -- it got past you
			Remotes.WorldSound:FireAllClients("Land", b.Position)
			return finish(player, r)
		end
		r.n += 1
		serve(player, r)
	end
	Use.on(prompt, spot, function(player)
		if not Jail.inside(player) or rally[player] then
			return
		end
		if not open() then
			Remotes.notify(player, L.Shut)
			return
		end
		if holder == player then
			rest((rootOf(player) or ball).Position)
		end
		local b = Instance.new("Part")
		b.Name, b.Shape, b.Size = "Handball", Enum.PartType.Ball, Vector3.new(0.5, 0.5, 0.5)
		b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch = true, false, false, false
		b.Color, b.Material = Color3.fromRGB(40, 70, 150), Enum.Material.SmoothPlastic
		b.Parent = place
		local r = { n = 0, ball = b, hit = true, window = 0 }
		rally[player] = r
		player.Character:SetAttribute("Rally", true)
		task.spawn(serve, player, r)
	end)
end

local function hit(player)
	local r = rally[player]
	if not r or r.hit then
		return
	end
	if os.clock() > r.window then
		return
	end
	r.hit = true
	act(player, "Swing")
	Remotes.WorldSound:FireAllClients("Punch", r.ball.Position)
	task.delay(0.35, function()
		if player.Character and player.Character:GetAttribute("Act") == "Swing" then
			player.Character:SetAttribute("Act", nil)
		end
	end)
end

-- Setup ----------------------------------------------------------------------------------------
function Yard.setup(player)
	strong(player)
end

function Yard.init()
	local jail = workspace.City:FindFirstChild("Jail")
	place = jail and jail:FindFirstChild("Games")
	if not place then
		return
	end
	local rimPart, homePart = place:FindFirstChild("Rim"), place:FindFirstChild("BallHome")
	wall = place:FindFirstChild("ScoreWall")
	if rimPart and homePart then
		rim, home = rimPart.Position, homePart.Position
		floorY = home.Y - 0.58
		ball = Instance.new("Part")
		ball.Name, ball.Shape, ball.Size = "Basketball", Enum.PartType.Ball, Vector3.new(1.15, 1.15, 1.15)
		ball.Color, ball.Material = Color3.fromRGB(166, 82, 40), Enum.Material.Fabric
		ball.Anchored, ball.CanCollide, ball.CanTouch, ball.Massless = true, false, false, true
		ball.CFrame = CFrame.new(home)
		ball.Parent = place
		local prompt = Use.prompt(ball, "Pick up", "Ball", 0)
		prompt.Name = "Prompt"
		prompt.MaxActivationDistance = 6
		Use.on(prompt, ball, function(player)
			if holder or flying or not Jail.inside(player) or rally[player] then
				return
			end
			if not open() then
				Remotes.notify(player, L.Shut)
				return
			end
			if game_ and game_.player ~= player then
				Remotes.notify(player, L.Taken)
				return
			end
			if game_ and game_.turn ~= "me" then
				return
			end
			give(player)
		end)
	end
	if wall and ball then
		local prompt = Use.prompt(wall, "Run one", "To " .. Y.Hoop.To, 0)
		prompt.MaxActivationDistance = 9
		Use.on(prompt, wall, startGame)
		board()
	end
	for _, part in place:GetChildren() do
		if part.Name == "Dumbbells" then
			lift(part, "Curls", "Curl", CFrame.new(1.6, 0, 0))
		elseif part.Name == "PullUpBar" then
			lift(part, "Pull-ups", "Bar", CFrame.new(0, 0, 0))
		elseif part.Name == "HandballSpot" and place:FindFirstChild("HandballBoard") then
			handball(part, place.HandballBoard)
			chalk(place.HandballBoard, "BEST RALLY\n-")
		end
	end
	Security.on(Remotes.Yard, { rate = 6, burst = 6, types = { "string" } }, function(player, what)
		if what == "shoot" then
			shoot(player)
		elseif what == "hit" then
			hit(player)
		elseif what == "tray" then
			require(script.Parent.Chow).throw(player)
		end
	end)
	-- the ball and the game don't leave the yard
	task.spawn(function()
		while true do
			task.wait(1)
			if holder then
				local root = rootOf(holder)
				if not root or not Jail.inside(holder) or not open() or (root.Position - rim).Magnitude > Y.Hoop.Leave then
					rest(root and root.Position or home) -- (a game they were in ends below)
				end
			end
			local g = game_
			if g then
				local root = rootOf(g.player)
				if not g.player.Parent or not root or not Jail.inside(g.player) or not open() or (root.Position - rim).Magnitude > Y.Hoop.Leave then
					endGame(L.Quit, false)
					if not flying then
						rest(home)
					end
				end
			end
			for player, r in rally do
				local root = rootOf(player)
				if not player.Parent or not root or not Jail.inside(player) or not open() then
					rally[player] = nil
					if r.ball then
						r.ball:Destroy()
					end
					if player.Character then
						player.Character:SetAttribute("Rally", nil)
					end
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		if holder == player then
			rest(home)
		end
		local r = rally[player]
		rally[player] = nil
		if r and r.ball then
			r.ball:Destroy()
		end
	end)
end

return Yard
