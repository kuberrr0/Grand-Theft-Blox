-- Police dispatch: decides who gets sent after whom.
--
-- Every half second, for every player with stars, it tops up the units
-- chasing them to what their star level calls for (Config.Police):
-- officers on foot, patrol cars, roadblocks ahead of a fleeing car, and
-- the helicopter. New units turn up a few blocks away, out of sight.
-- When the stars go, everyone stands down and leaves.
--
-- It also handles arrests: stand still (or stop your car) next to an
-- officer at 1-2 stars and a bar fills up; when it's full you're arrested.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("CityGrid"))
local Server = script.Parent.Parent
local Wanted = require(Server.Wanted)
local Vehicles = require(Server.Vehicles)
local Health = require(Server.Combat.Health)
local Guns = require(Server.Combat.Guns)
local Cops = require(script.Parent.Cops)
local PoliceCars = require(script.Parent.PoliceCars)
local Helicopter = require(script.Parent.Helicopter)

local Dispatch = {}

local P = Config.Police
local MAX_COPS_EACH = 14

type Track = {
	lastStars: number,
	nextFoot: number,
	nextCar: number,
	nextRoadblock: number,
	arrest: number,
}

local tracks: { [Player]: Track } = {}
local walkRoutes: { { Vector3 } } = {}
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil
	end
	return root, humanoid
end

local function footCount(player: Player): number
	local n = 0
	for _, cop in Cops.all() do
		if cop.target == player and not cop.standDown and not cop.guard and cop.humanoid.Health > 0 then
			n += 1
		end
	end
	return n
end

local function totalCount(player: Player): number
	local n = 0
	for _, cop in Cops.all() do
		if cop.target == player and not cop.standDown then
			n += 1
		end
	end
	return n
end

-- A sidewalk spot a little way off, out of the player's sight if possible
local function footSpot(pos: Vector3): Vector3?
	local fallback: Vector3? = nil
	for attempt = 1, 40 do
		local route = walkRoutes[rng:NextInteger(1, #walkRoutes)]
		if not route then
			return nil
		end
		local spot = route[rng:NextInteger(1, #route)]
		local d = (flat(spot) - flat(pos)).Magnitude
		if d < 90 or d > 240 then
			continue
		end
		if attempt > 30 or not Cops.clearLine(pos + Vector3.new(0, 2, 0), spot + Vector3.new(0, 1, 0)) then
			return spot
		end
		fallback = fallback or spot
	end
	return fallback
end

local function standDownAll(player: Player)
	Cops.standDown(player)
	PoliceCars.standDown(player)
	Helicopter.standDown(player)
end

local function roadblockAhead(player: Player, chassis: BasePart, heavy: boolean, weapon: string): boolean
	local vel = flat(chassis.AssemblyLinearVelocity)
	if vel.Magnitude < 30 then
		return false
	end
	-- the main direction they're heading in
	local dir = 1
	local best = -math.huge
	for i, d in Grid.Dirs do
		local dot = vel.Unit:Dot(d)
		if dot > best then
			best, dir = dot, i
		end
	end
	if best < 0.85 then
		return false -- going round a corner; wait
	end
	local a, b = Grid.nearestNode(chassis.Position)
	local step = Grid.Steps[dir]
	for ahead = 2, 3 do
		local na, nb = a + step[1] * ahead, b + step[2] * ahead
		if Grid.inRange(na, nb) then
			local node = Grid.node(na, nb)
			if (flat(node) - flat(chassis.Position)):Dot(Grid.Dirs[dir]) > 180 then
				PoliceCars.roadblock(player, node, Grid.Dirs[dir], heavy, weapon)
				return true
			end
		end
	end
	return false
end

local function manage(player: Player, track: Track, now: number)
	local stars = Wanted.getLevel(player)
	local root, humanoid = rootOf(player)
	if stars == 0 or not root or not humanoid or Health.isArrested(player) then
		if track.lastStars > 0 then
			standDownAll(player)
		end
		track.lastStars = stars
		return
	end
	-- stars went up: the units already out are told to get serious
	track.lastStars = stars

	local i = math.clamp(stars, 1, 5)
	local heavy = stars >= P.ArmorFrom
	local weapon = P.Weapon[i] or "Pistol"
	local pos = root.Position

	-- patrol cars
	if PoliceCars.countActive(player) < (P.Cars[i] or 0) and now > track.nextCar then
		track.nextCar = now + 3.5
		local spot = PoliceCars.roadSpot(pos, P.SpawnDistance[1], P.SpawnDistance[2])
		if spot then
			PoliceCars.spawn(player, spot, heavy, weapon)
		end
	end

	-- officers on foot (cars on their way bring two each)
	local onTheWay = PoliceCars.countActive(player) * 2
	local wantFoot = (P.FootCops[i] or 0) - onTheWay
	if footCount(player) < wantFoot and totalCount(player) < MAX_COPS_EACH and now > track.nextFoot then
		track.nextFoot = now + rng:NextNumber(1.2, 2.5)
		local spot = footSpot(pos)
		if spot then
			Cops.spawn(player, spot, { heavy = heavy, weapon = weapon })
		end
	end

	-- the helicopter
	if P.Helicopter[i] then
		Helicopter.spawn(player)
	elseif Helicopter.has(player) then
		Helicopter.standDown(player)
	end

	-- roadblocks ahead of a car on the run
	local seat = humanoid.SeatPart
	local chassis = seat and seat.Parent and seat.Parent:FindFirstChild("Chassis") :: BasePart?
	if chassis and (P.Roadblocks[i] or 0) > PoliceCars.countRoadblocks(player) and now > track.nextRoadblock then
		if roadblockAhead(player, chassis, heavy, weapon) then
			track.nextRoadblock = now + 25
		end
	end
end

local function arrests(dt: number, near: { [Player]: boolean })
	for player, track in tracks do
		local root, humanoid = rootOf(player)
		local holding = false
		if root and humanoid and near[player] and not Health.isArrested(player) then
			local seat = humanoid.SeatPart
			local body = seat and seat.Parent and seat.Parent:FindFirstChild("Chassis") :: BasePart?
			local speed = flat((body or root).AssemblyLinearVelocity).Magnitude
			holding = speed < 8
		end
		if holding then
			track.arrest += dt / P.ArrestTime
		else
			track.arrest = math.max(0, track.arrest - dt * 1.5)
		end
		if track.arrest >= 1 then
			track.arrest = 0
			standDownAll(player)
			task.spawn(Health.arrest, player)
		end
		local shown = math.floor(track.arrest * 20) / 20
		if player:GetAttribute("ArrestProgress") ~= shown then
			player:SetAttribute("ArrestProgress", shown)
		end
	end
end

function Dispatch.start(city)
	walkRoutes = city.WalkRoutes
	Cops.start(city)
	Helicopter.start(city)

	local function added(player: Player)
		tracks[player] = { lastStars = 0, nextFoot = 0, nextCar = 0, nextRoadblock = 0, arrest = 0 }
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		tracks[player] = nil
		standDownAll(player)
	end)

	-- what blocks an officer's view: buildings and the ground, not people or cars
	task.spawn(function()
		while true do
			local list: { Instance } = { Vehicles.folder(), city.PedestrianFolder, Cops.folder(), Guns.fxFolder() }
			local pickups = city.Folder:FindFirstChild("Pickups")
			if pickups then
				table.insert(list, pickups)
			end
			local helis = city.Folder:FindFirstChild("Helicopters")
			if helis then
				table.insert(list, helis)
			end
			for _, player in Players:GetPlayers() do
				if player.Character then
					table.insert(list, player.Character)
				end
			end
			Cops.setSightIgnore(list)
			task.wait(1)
		end
	end)

	-- dispatch
	task.spawn(function()
		while true do
			task.wait(0.5)
			local now = os.clock()
			for player, track in tracks do
				local ok, err = pcall(manage, player, track, now)
				if not ok then
					warn("[Police] dispatch error: " .. tostring(err))
				end
			end
		end
	end)

	-- officers think ten times a second
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			local now = os.clock()
			local dt = now - last
			last = now
			local near = Cops.step(now)
			arrests(dt, near)
		end
	end)

	-- cars and the helicopter move every frame
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		PoliceCars.step(dt, now)
		Helicopter.step(dt, now)
	end)
end

return Dispatch
