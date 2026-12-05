-- Police patrol cars: they race through the streets (lights flashing,
-- ignoring red lights) to wherever you are, or were last seen.
--   * You're on foot: they pull up nearby and two officers jump out.
--   * You're driving: they chase you and try to ram you off the road.
--   * 4+ stars and driving: roadblocks of two cars across the road ahead
--     of you, with officers behind them.
-- Officers who get out leave the car where it is (you can steal it).
--
-- Getting around: the city is a grid, so a car works out which crossings
-- to go through to reach you, and only drives straight at you once it can
-- see you down the road.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("CityGrid"))
local Server = script.Parent.Parent
local Vehicles = require(Server.Vehicles)
local Wanted = require(Server.Wanted)
local PoliceLook = require(script.Parent.PoliceLook)
local Cops = require(script.Parent.Cops)

local PoliceCars = {}

local P = Config.Police
local BRAKE = 55
local TURN_SPEED = 30
local PITCH = Grid.Block + Grid.Road

export type Car = {
	v: Vehicles.Vehicle,
	target: Player,
	crew: Model?,
	deployed: boolean,
	roadblock: boolean,
	standDown: boolean,
	leaveAt: number,
	speed: number,
	route: { Vector3 },
	routeTime: number,
	stuckFor: number,
	reverseUntil: number,
	reverseSteer: number,
	seeing: boolean,
	born: number,
	heavy: boolean,
	weapon: string,
}

local cars: { [Model]: Car } = {}
local rng = Random.new()

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function PoliceCars.all(): { [Model]: Car }
	return cars
end

local function targetRoot(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil
	end
	return root, humanoid
end

-- The car the player is driving (if any)
local function targetVehicle(humanoid: Humanoid): BasePart?
	local seat = humanoid.SeatPart
	local model = seat and seat.Parent
	return model and model:FindFirstChild("Chassis") :: BasePart?
end

-- Route finding over the street grid ----------------------------------------------------

local function nodeIndex(x: number): number
	return math.clamp(math.floor((x - Grid.roadCenter(0)) / PITCH + 0.5), 0, Grid.N)
end

-- The crossings to drive through, from where the car is to the goal
local function planRoute(from: Vector3, heading: Vector3, goal: Vector3): { Vector3 }
	-- which crossing to head for first: the next one ahead along this road
	local ax = (from.X - Grid.roadCenter(0)) / PITCH
	local bz = (from.Z - Grid.roadCenter(0)) / PITCH
	local onNS = math.abs(ax - math.floor(ax + 0.5)) * PITCH < Grid.Road / 2 + 6
	local onEW = math.abs(bz - math.floor(bz + 0.5)) * PITCH < Grid.Road / 2 + 6
	local a, b
	if onNS and (not onEW or math.abs(heading.Z) >= math.abs(heading.X)) then
		a = nodeIndex(from.X)
		b = math.clamp(if heading.Z > 0 then math.ceil(bz) else math.floor(bz), 0, Grid.N)
	elseif onEW then
		b = nodeIndex(from.Z)
		a = math.clamp(if heading.X > 0 then math.ceil(ax) else math.floor(ax), 0, Grid.N)
	else
		a, b = Grid.nearestNode(from)
	end
	local ta, tb = Grid.nearestNode(goal)

	-- breadth-first search over the crossings
	local key = function(i: number, j: number): number
		return i * 100 + j
	end
	local cameFrom: { [number]: number } = {}
	local queue = { { a, b } }
	local seen = { [key(a, b)] = true }
	local head = 1
	while head <= #queue do
		local cur = queue[head]
		head += 1
		if cur[1] == ta and cur[2] == tb then
			break
		end
		for _, step in Grid.Steps do
			local ni, nj = cur[1] + step[1], cur[2] + step[2]
			if Grid.inRange(ni, nj) and not seen[key(ni, nj)] then
				seen[key(ni, nj)] = true
				cameFrom[key(ni, nj)] = key(cur[1], cur[2])
				table.insert(queue, { ni, nj })
			end
		end
	end
	local nodes = {}
	local k = key(ta, tb)
	local guard = 0
	while k and guard < 100 do
		guard += 1
		table.insert(nodes, 1, flat(Grid.node(k // 100, k % 100)))
		if k == key(a, b) then
			break
		end
		k = cameFrom[k]
	end
	table.insert(nodes, flat(goal))
	return nodes
end

-- Spawning ------------------------------------------------------------------------------

-- A spot on a road somewhere between min and max studs from pos, facing
-- towards it, preferably where the player can't see it appear
function PoliceCars.roadSpot(pos: Vector3, minD: number, maxD: number): CFrame?
	local fallback: CFrame? = nil
	for attempt = 1, 40 do
		local a, b = rng:NextInteger(0, Grid.N), rng:NextInteger(0, Grid.N)
		local dir = rng:NextInteger(1, 4)
		local step = Grid.Steps[dir]
		if not Grid.inRange(a - step[1], b - step[2]) then
			continue
		end
		local d = Grid.Dirs[dir]
		local back = rng:NextNumber(Grid.StopLine + 10, PITCH - Grid.Road / 2 - 10)
		local spot = Grid.node(a, b) - d * back + Grid.right(d) * Grid.InnerLane
		local dist = (flat(spot) - flat(pos)).Magnitude
		if dist < minD or dist > maxD then
			continue
		end
		local clear = true
		for _, other in Vehicles.all() do
			if (flat(other.chassis.Position) - flat(spot)).Magnitude < 24 then
				clear = false
				break
			end
		end
		if not clear then
			continue
		end
		-- face the way that heads towards the player
		local face = if (pos - spot):Dot(d) >= 0 then d else -d
		local cf = CFrame.lookAt(spot, spot + face)
		if attempt > 25 or not Cops.clearLine(pos + Vector3.new(0, 2, 0), spot + Vector3.new(0, 3, 0)) then
			return cf
		end
		fallback = fallback or cf
	end
	return fallback
end

local function makeCar(target: Player, spot: CFrame, heavy: boolean, weapon: string): Car
	local v = Vehicles.spawn("Police", spot, { color = Color3.fromRGB(240, 240, 242) })
	PoliceLook.decorateCar(v.model, v.chassis, v.spec)
	local crew = PoliceLook.crew(v.model, v.chassis, v.spec, rng)
	v.model:SetAttribute("Driven", true)
	v.model:SetAttribute("Siren", true)
	v.model:SetAttribute("MaxHealth", 450)
	v.prompt.Enabled = false
	v.permanent = true -- Vehicles mustn't tidy it away under us
	local mass = v.chassis.AssemblyMass
	v.drive.MaxForce = mass * 170
	v.turn.MaxTorque = mass * 5000
	local car: Car = {
		v = v,
		target = target,
		crew = crew,
		deployed = false,
		roadblock = false,
		standDown = false,
		leaveAt = 0,
		speed = 0,
		route = {},
		routeTime = 0,
		stuckFor = 0,
		reverseUntil = 0,
		reverseSteer = 1,
		seeing = false,
		born = os.clock(),
		heavy = heavy,
		weapon = weapon,
	}
	cars[v.model] = car
	v.model.Destroying:Connect(function()
		cars[v.model] = nil
	end)
	return car
end

function PoliceCars.spawn(target: Player, spot: CFrame, heavy: boolean, weapon: string): Car
	return makeCar(target, spot, heavy, weapon)
end

-- The officers get out (two of them) and carry on on foot
local function deploy(car: Car)
	if car.deployed then
		return
	end
	car.deployed = true
	local v = car.v
	if car.crew then
		car.crew:Destroy()
		car.crew = nil
	end
	Vehicles.setIdle(v)
	v.model:SetAttribute("Driven", false)
	-- lights keep flashing, but anyone can take the car now (it's a crime)
	v.prompt.Enabled = true
	v.prompt.ActionText = "Steal"
	v.prompt.HoldDuration = 0.4
	v.permanent = false
	v.lastUsed = os.clock()
	v.onTaken = function(player: Player)
		v.model:SetAttribute("Siren", false)
		Wanted.atLeast(player, 2, "Police car stolen!")
	end
	local cf = v.chassis.CFrame
	for _, side in { -1, 1 } do
		local door = (cf * CFrame.new(side * (v.spec.Width / 2 + 2.5), 0, v.spec.HoodEnd + v.spec.Windshield + 1.2)).Position
		Cops.spawn(car.target, door, { heavy = car.heavy, weapon = car.weapon })
	end
	-- the siren goes quiet after a while
	task.delay(20, function()
		if v.model.Parent and not v.seat.Occupant then
			v.model:SetAttribute("Siren", false)
		end
	end)
end

-- A roadblock: two cars parked at an angle across the road, officers behind
function PoliceCars.roadblock(target: Player, node: Vector3, approach: Vector3, heavy: boolean, weapon: string)
	local d = flat(approach).Unit
	local r = Grid.right(d)
	local center = node - d * (Grid.Road / 2 + 30)
	for _, side in { -1, 1 } do
		local pos = center + r * side * 9
		local facing = (r * -side + d * 0.6).Unit
		local car = makeCar(target, CFrame.lookAt(pos, pos + facing), heavy, weapon)
		car.roadblock = true
		car.deployed = true
		if car.crew then
			car.crew:Destroy()
			car.crew = nil
		end
		Vehicles.setIdle(car.v)
		-- heavy to push out of the way
		car.v.drive.MaxForce = car.v.chassis.AssemblyMass * 70
		car.v.model:SetAttribute("Driven", false)
		car.leaveAt = os.clock() + 70
		local behind = pos + d * 12
		Cops.spawn(target, behind, { heavy = heavy, weapon = weapon, guard = behind })
	end
end

function PoliceCars.standDown(player: Player)
	for _, car in cars do
		if car.target == player and not car.standDown then
			car.standDown = true
			car.leaveAt = os.clock() + rng:NextNumber(15, 25)
		end
	end
end

-- Driving --------------------------------------------------------------------------------

local function steerTo(car: Car, aim: Vector3, wanted: number, dt: number)
	local v = car.v
	local cf = v.chassis.CFrame
	local fwd = flat(cf.LookVector)
	if fwd.Magnitude < 0.1 then
		return
	end
	fwd = fwd.Unit
	local actual = flat(v.chassis.AssemblyLinearVelocity):Dot(fwd)
	local now = os.clock()

	-- stuck against something? back up and try again
	if now < car.reverseUntil then
		local planar = -fwd * 18
		v.drive.PlaneVelocity = Vector2.new(planar.X, planar.Z)
		v.turn.AngularVelocity = Vector3.new(0, car.reverseSteer * 1.4, 0)
		car.speed = 0
		return
	end
	if wanted > 8 and actual < 2.5 then
		car.stuckFor += dt
		if car.stuckFor > 1.4 then
			car.stuckFor = 0
			car.reverseUntil = now + 1.3
			local rel = cf:PointToObjectSpace(Vector3.new(aim.X, cf.Position.Y, aim.Z))
			car.reverseSteer = if rel.X > 0 then 1 else -1
			return
		end
	else
		car.stuckFor = math.max(0, car.stuckFor - dt)
	end

	local cmd = car.speed
	if wanted > cmd then
		cmd = math.min(wanted, cmd + v.spec.Accel * 0.9 * dt)
	else
		cmd = math.max(wanted, cmd - BRAKE * 1.4 * dt)
	end
	car.speed = cmd
	local rel = cf:PointToObjectSpace(Vector3.new(aim.X, cf.Position.Y, aim.Z))
	local d2 = rel.X * rel.X + rel.Z * rel.Z
	local yaw = 0
	if d2 > 0.5 then
		yaw = math.clamp(-(2 * rel.X / d2) * math.max(cmd, 8), -2.6, 2.6)
	end
	-- something right behind the aim point: turn on the spot-ish
	if rel.Z > 0 and math.abs(rel.X) < 6 then
		yaw = 2.2
	end
	local planar = fwd * cmd
	v.drive.PlaneVelocity = Vector2.new(planar.X, planar.Z)
	v.turn.AngularVelocity = Vector3.new(0, yaw, 0)
end

-- Follow the route: aim a little way down it, slow down for corners
local function followRoute(car: Car, pos: Vector3, topSpeed: number): (Vector3, number)
	local route = car.route
	while #route > 1 and (route[1] - pos).Magnitude < 14 do
		table.remove(route, 1)
	end
	local aim = route[1] or pos
	local wanted = topSpeed
	if route[1] and route[2] then
		local toNode = (route[1] - pos)
		local nextLeg = route[2] - route[1]
		if toNode.Magnitude > 0.1 and nextLeg.Magnitude > 0.1 then
			local bend = 1 - toNode.Unit:Dot(nextLeg.Unit)
			if bend > 0.3 then
				local dist = math.max(0, toNode.Magnitude - 10)
				wanted = math.min(wanted, math.sqrt(TURN_SPEED * TURN_SPEED + 2 * BRAKE * dist))
			end
			-- start the turn a little early
			if toNode.Magnitude < 16 then
				aim = route[1] + nextLeg.Unit * 10
			end
		end
	end
	return aim, wanted
end

local function drive(car: Car, dt: number, now: number)
	local v = car.v
	if v.model:GetAttribute("Wrecked") then
		cars[v.model] = nil
		return
	end
	if car.deployed then
		-- parked: tidy away later
		if car.roadblock and now > car.leaveAt and Vehicles.nearestPlayerDistance(v.chassis.Position) > 200 then
			v.model:Destroy()
		end
		return
	end
	local pos = flat(v.chassis.Position)
	if v.chassis.Position.Y < -30 then
		v.model:Destroy()
		return
	end

	if car.standDown then
		-- drive off and disappear once out of sight
		if now - car.routeTime > 3 or #car.route == 0 then
			car.routeTime = now
			local away = pos + flat(v.chassis.CFrame.LookVector) * 400
			car.route = planRoute(pos, flat(v.chassis.CFrame.LookVector), away)
		end
		local aim, wanted = followRoute(car, pos, 45)
		steerTo(car, aim, wanted, dt)
		v.model:SetAttribute("Siren", false)
		if now > car.leaveAt and Vehicles.nearestPlayerDistance(v.chassis.Position) > 160 then
			v.model:Destroy()
		end
		return
	end

	local root, humanoid = targetRoot(car.target)
	if not root or not humanoid then
		Vehicles.setIdle(v)
		v.model:SetAttribute("Driven", true)
		return
	end
	local theirCar = targetVehicle(humanoid)
	local tpos = flat(root.Position)
	local lastKnown = Wanted.lastKnown(car.target)
	local goal = if car.seeing or not lastKnown then tpos else flat(lastKnown :: Vector3)
	local dist = (tpos - pos).Magnitude

	-- can it see the player straight down the road?
	car.seeing = dist < P.SightRange
		and Cops.clearLine(v.chassis.Position + Vector3.new(0, 3.5, 0), root.Position + Vector3.new(0, 1.5, 0))
	if car.seeing then
		Wanted.spotted(car.target, root.Position)
	end

	if theirCar then
		-- they're driving: chase and ram
		if car.seeing and dist < 140 then
			local lead = flat(theirCar.AssemblyLinearVelocity) * math.clamp(dist / 80, 0.2, 0.9)
			local theirSpeed = flat(theirCar.AssemblyLinearVelocity).Magnitude
			steerTo(car, tpos + lead, math.min(P.CarSpeed, theirSpeed + 15 + dist * 0.4), dt)
			return
		end
	else
		-- they're on foot: pull up nearby and get out
		if dist < 45 and (car.seeing or dist < 25) then
			steerTo(car, tpos, 0, dt)
			if math.abs(car.speed) < 4 then
				deploy(car)
			end
			return
		end
		if car.seeing and dist < 110 then
			steerTo(car, tpos, math.min(P.CarSpeed, 20 + dist * 0.6), dt)
			if car.stuckFor > 1 and dist < 80 then
				deploy(car)
			end
			return
		end
	end

	-- otherwise: through the streets towards them
	if now - car.routeTime > 1 or #car.route == 0 then
		car.routeTime = now
		car.route = planRoute(pos, flat(v.chassis.CFrame.LookVector), goal)
	end
	local aim, wanted = followRoute(car, pos, P.CarSpeed)
	if (goal - pos).Magnitude < 20 then
		-- got to where they were last seen and they're not here: look around
		wanted = 12
		if not theirCar and now - car.born > 8 then
			deploy(car)
			return
		end
	end
	steerTo(car, aim, wanted, dt)
end

-- Players' cars hitting officers on foot
local function runOverCheck()
	for _, v in Vehicles.all() do
		local occupant = v.seat.Occupant
		if not occupant then
			continue
		end
		local vel = v.chassis.AssemblyLinearVelocity
		if flat(vel).Magnitude < 20 then
			continue
		end
		local driver = Players:GetPlayerFromCharacter(occupant.Parent)
		local front = v.chassis.Position
		for _, cop in Cops.all() do
			local d = cop.root.Position - front
			if math.abs(d.Y) < 6 and flat(d).Magnitude < v.spec.Length / 2 + 2 then
				-- inside the car's box?
				local rel = v.chassis.CFrame:PointToObjectSpace(cop.root.Position)
				if math.abs(rel.X) < v.spec.Width / 2 + 1.5 and math.abs(rel.Z) < v.spec.Length / 2 + 1.5 then
					Cops.runOver(cop, vel, driver)
				end
			end
		end
	end
end

function PoliceCars.step(dt: number, now: number)
	for model, car in cars do
		if not model.Parent then
			cars[model] = nil
			continue
		end
		local ok, err = pcall(drive, car, dt, now)
		if not ok then
			warn("[Police] car error: " .. tostring(err))
			car.deployed = true
		end
	end
	runOverCheck()
end

function PoliceCars.countActive(player: Player): number
	local n = 0
	for _, car in cars do
		if car.target == player and not car.deployed and not car.standDown then
			n += 1
		end
	end
	return n
end

function PoliceCars.countRoadblocks(player: Player): number
	local n = 0
	for _, car in cars do
		if car.target == player and car.roadblock then
			n += 1
		end
	end
	return n // 2
end

return PoliceCars
