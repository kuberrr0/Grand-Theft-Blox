-- AI traffic: cars that drive themselves around Palmhaven.
--
-- Each AI driver keeps to the inner lane on the right-hand side of the
-- road, and at every crossing picks a way to go (straight on, left or
-- right). On the way they:
--   * stop at the white line on red, and on yellow unless they are too
--     close to stop safely (the same light timing you see, from
--     Shared/TrafficSignals);
--   * slow down for corners;
--   * keep a safe gap to whatever is in front: other cars, you, people;
--   * when turning left, wait for oncoming traffic to clear.
-- Bump one hard and the driver loses control for a moment. Press E next
-- to a traffic car to pull the driver out and take it (that earns a star).
-- With the open world on, some drivers at the edge of town head out onto
-- the highways (HighwayTraffic drives them from there), and cars coming
-- in off the highways join the city's traffic.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("CityGrid"))
local Signals = require(Shared:WaitForChild("TrafficSignals"))
local Vehicles = require(script.Parent.Vehicles)
local VehicleModels = require(script.Parent.VehicleModels)
local Pedestrians = require(script.Parent.Pedestrians)
local Wanted = require(script.Parent.Wanted)

local Traffic = {}

local LANE = Grid.InnerLane
local HALF_ROAD = Grid.Road / 2
local BRAKE = 22 -- comfortable braking (studs/s each second)
local HARD_BRAKE = 48
local RIGHT_TURN_SPEED = 15
local LEFT_TURN_SPEED = 19

type Waypoint = {
	pos: Vector3,
	limit: number,
	-- the stop line of a crossing: wait here for the lights
	stop: { a: number, b: number, axis: string }?,
	committed: boolean?,
	-- turning left: wait here for oncoming traffic
	yieldAt: { node: Vector3, d: Vector3 }?,
	cleared: boolean?,
}

type Driver = {
	v: Vehicles.Vehicle,
	path: { Waypoint },
	idx: number,
	-- the next crossing to plan for, and the direction we arrive at it in
	na: number,
	nb: number,
	dir: number,
	cruise: number,
	speed: number,
	lastCmd: Vector3,
	stunUntil: number,
	stuck: number,
	castTimer: number,
	castLimit: number,
	born: number,
	dummy: Model?,
	-- heading out of town along this road (see Config.World)
	leaving: string?,
}

local drivers: { [Model]: Driver } = {}
local rng = Random.new(Config.City.Seed + 3)
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
local pedFolder: Instance

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Roads out of town ------------------------------------------------------------------

type Exit = { id: string, a: number, b: number, dir: number, pos: Vector3 }
-- keyed "a,b,dir": leaving crossing (a, b) in direction dir goes out of town
local exitsOut: { [string]: Exit } = {}
local exitsById: { [string]: Exit } = {}
-- who drives cars once they've left (set by HighwayTraffic)
local leaveHandler: ((v: Vehicles.Vehicle, exitId: string, dummy: Model?) -> boolean)? = nil

local function setupExits()
	if not (Config.World and Config.World.Enabled) then
		return
	end
	local WorldMap = require(Shared:WaitForChild("WorldMap"))
	for id, exit in WorldMap.CityExits do
		local pos = Vector3.new(exit.X, Grid.RoadTop, exit.Z)
		local a, b = Grid.nearestNode(pos)
		local dir = 1
		for k, d in Grid.Dirs do
			if d.X == exit.Dir.X and d.Z == exit.Dir.Y then
				dir = k
			end
		end
		local info = { id = id, a = a, b = b, dir = dir, pos = pos }
		exitsOut[a .. "," .. b .. "," .. dir] = info
		exitsById[id] = info
	end
end

-- Route planning -------------------------------------------------------------------

local function push(dr: Driver, wp: Waypoint)
	table.insert(dr.path, wp)
end

-- Add the next crossing to the driver's route: the stop line, then the
-- way through (straight on, or a curve for a turn)
local function planLeg(dr: Driver)
	local a, b, dir = dr.na, dr.nb, dr.dir
	local node = flat(Grid.node(a, b))
	local d = Grid.Dirs[dir]
	local r = Grid.right(d)

	-- where can we go from here? (no U-turns)
	local options = {}
	local total = 0
	for _, turn in { 0, 1, -1 } do
		local nd = (dir - 1 + turn) % 4 + 1
		local step = Grid.Steps[nd]
		if Grid.inRange(a + step[1], b + step[2]) then
			local weight = if turn == 0 then 5 else 3
			table.insert(options, { turn = turn, nd = nd, weight = weight })
			total += weight
		elseif leaveHandler and exitsOut[a .. "," .. b .. "," .. nd] then
			-- a road out of town
			local weight = if turn == 0 then 3 else 2
			local exit = exitsOut[a .. "," .. b .. "," .. nd]
			table.insert(options, { turn = turn, nd = nd, weight = weight, exit = exit })
			total += weight
		end
	end
	local choice = options[1]
	local roll = rng:NextNumber() * total
	for _, option in options do
		roll -= option.weight
		if roll <= 0 then
			choice = option
			break
		end
	end

	push(dr, {
		pos = node - d * Grid.StopLine + r * LANE,
		limit = dr.cruise,
		stop = { a = a, b = b, axis = Grid.axis(dir) },
	})

	local nd = choice.nd
	local ndv = Grid.Dirs[nd]
	local nr = Grid.right(ndv)
	local entry = node - d * HALF_ROAD + r * LANE
	local exit = node + ndv * HALF_ROAD + nr * LANE
	if choice.turn == 0 then
		push(dr, { pos = entry, limit = dr.cruise })
		push(dr, { pos = exit, limit = dr.cruise })
	else
		-- a smooth curve from lane to lane, bending around the corner
		local corner = node + r * LANE + nr * LANE
		local limit = if choice.turn == 1 then RIGHT_TURN_SPEED else LEFT_TURN_SPEED
		for i = 0, 6 do
			local t = i / 6
			local p = entry * (1 - t) * (1 - t) + corner * 2 * (1 - t) * t + exit * t * t
			local wp: Waypoint = { pos = p, limit = limit }
			if choice.turn == -1 and i == 1 then
				wp.yieldAt = { node = node, d = d }
			end
			push(dr, wp)
		end
	end

	if choice.exit then
		-- out over the grass to where the highway begins
		push(dr, { pos = flat(choice.exit.pos) + nr * LANE, limit = dr.cruise })
		dr.leaving = choice.exit.id
		return
	end

	local step = Grid.Steps[nd]
	dr.na, dr.nb, dr.dir = a + step[1], b + step[2], nd
end

-- Is anything coming the other way that a left turn would cut across?
local function oncomingTraffic(dr: Driver, node: Vector3, d: Vector3): boolean
	local r = Grid.right(d)
	for model, other in Vehicles.all() do
		if model == dr.v.model then
			continue
		end
		local p = flat(other.chassis.Position) - node
		local along = p:Dot(d)
		local lateral = p:Dot(r)
		if lateral < 1 and lateral > -HALF_ROAD and along > -HALF_ROAD and along < 80 then
			local vel = flat(other.chassis.AssemblyLinearVelocity)
			local towards = vel:Dot(-d)
			if towards > 2 or (along < HALF_ROAD + 4 and vel.Magnitude > 1.5) then
				return true
			end
		end
	end
	return false
end

-- Spawning and letting go ------------------------------------------------------------

local function nearestPlayer(pos: Vector3): number
	return Vehicles.nearestPlayerDistance(pos)
end

local spawnOne: (farFromPlayers: boolean) -> ()

-- Stop driving a car: the AI driver gets out and walks off. The car stays
-- where it is as an ordinary car anyone can drive.
local function release(dr: Driver, driverRunsOff: boolean)
	local v = dr.v
	drivers[v.model] = nil
	v.onTaken = nil
	v.prompt.ActionText = "Drive"
	v.prompt.HoldDuration = 0
	v.lastUsed = os.clock()
	if dr.dummy then
		dr.dummy:Destroy()
		dr.dummy = nil
	end
	if driverRunsOff and v.model.Parent then
		local _, _, sz = VehicleModels.seatPosition(v.spec)
		local door = (v.chassis.CFrame * CFrame.new(-(v.spec.Width / 2 + 3), 0, sz)).Position
		task.spawn(Pedestrians.spawnBystander, door)
	end
	if v.model.Parent then
		Vehicles.setIdle(v)
	end
	-- keep the streets busy: a new car turns up somewhere out of sight
	task.delay(3, spawnOne, true)
end

local function remove(dr: Driver)
	drivers[dr.v.model] = nil
	dr.v.model:Destroy()
	task.delay(1, spawnOne, true)
end

-- An AI driver takes the wheel of car v, heading for crossing (a, b) in direction dir
local function takeOver(v: Vehicles.Vehicle, a: number, b: number, dir: number, dummy: Model?, speed: number)
	local dr: Driver = {
		v = v,
		path = {},
		idx = 1,
		na = a,
		nb = b,
		dir = dir,
		cruise = Config.Traffic.CruiseSpeed * rng:NextNumber(0.88, 1.12),
		speed = speed,
		lastCmd = Vector3.zero,
		stunUntil = 0,
		stuck = 0,
		castTimer = 0,
		castLimit = math.huge,
		born = os.clock(),
		dummy = dummy or VehicleModels.addDriver(v.model, v.chassis, v.spec, rng),
	}
	planLeg(dr)
	if not dr.leaving then
		planLeg(dr)
	end
	drivers[v.model] = dr
	v.model:SetAttribute("Driven", true)
	v.model:SetAttribute("Traffic", true)
	v.prompt.ActionText = "Steal"
	v.prompt.HoldDuration = 0.25
	local mass = v.chassis.AssemblyMass
	v.drive.MaxForce = mass * 140
	v.turn.MaxTorque = mass * 4000

	-- a player pulls the driver out
	v.onTaken = function(player: Player)
		if drivers[v.model] then
			release(dr, true)
			Wanted.addHeat(player, Config.Traffic.CarjackHeat, "Car stolen!")
		end
	end
	v.model.Destroying:Connect(function()
		if drivers[v.model] == dr then
			drivers[v.model] = nil
		end
	end)
end

spawnOne = function(farFromPlayers: boolean)
	local count = 0
	for _ in drivers do
		count += 1
	end
	if count >= Config.Traffic.Count then
		return
	end
	for _ = 1, 40 do
		local a, b = rng:NextInteger(0, Grid.N), rng:NextInteger(0, Grid.N)
		local dir = rng:NextInteger(1, 4)
		local step = Grid.Steps[dir]
		if not Grid.inRange(a - step[1], b - step[2]) then
			continue
		end
		local d = Grid.Dirs[dir]
		local node = Grid.node(a, b)
		local back = rng:NextNumber(Grid.StopLine + 16, Grid.Block + Grid.Road - HALF_ROAD - 16)
		local pos = node - d * back + Grid.right(d) * LANE
		local clear = true
		for _, other in Vehicles.all() do
			if (flat(other.chassis.Position) - flat(pos)).Magnitude < 26 then
				clear = false
				break
			end
		end
		if not clear then
			continue
		end
		if farFromPlayers and nearestPlayer(pos) < 170 then
			continue
		end

		local kind = Vehicles.randomKind(rng)
		local v = Vehicles.spawn(kind, CFrame.lookAt(pos, pos + d))
		takeOver(v, a, b, dir, nil, 0)
		return
	end
end

-- Driving ----------------------------------------------------------------------------------

local function update(dr: Driver, dt: number, now: number, t: number)
	local v = dr.v
	local chassis = v.chassis
	local cf = chassis.CFrame
	if cf.Position.Y < -30 then
		remove(dr)
		return
	end
	-- shot up and burnt out (see Combat/VehicleDamage)
	if v.model:GetAttribute("Wrecked") then
		drivers[v.model] = nil
		v.onTaken = nil
		task.delay(3, spawnOne, true)
		return
	end
	local pos = flat(cf.Position)
	local look = flat(cf.LookVector)
	if look.Magnitude < 0.1 then
		return
	end
	local fwd = look.Unit
	local velocity = flat(chassis.AssemblyLinearVelocity)
	local actual = velocity:Dot(fwd)
	local halfL = v.spec.Length / 2
	local mass = chassis.AssemblyMass

	-- Knocked about? (we went somewhere very different from where we steered)
	if now < dr.stunUntil then
		return
	end
	if dr.stunUntil > 0 then
		-- just got control back: carry on if still in lane, otherwise give up
		dr.stunUntil = 0
		local wp = dr.path[dr.idx]
		local prev = if dr.idx > 1 then dr.path[dr.idx - 1].pos else pos - fwd * 10
		local line = wp and (wp.pos - prev) or fwd
		if line.Magnitude < 1 then
			line = fwd
		end
		line = line.Unit
		local lateral = math.abs((pos - prev):Cross(line).Y)
		if fwd:Dot(line) > 0.8 and lateral < 6 then
			v.drive.MaxForce = mass * 140
			v.turn.MaxTorque = mass * 4000
			v.model:SetAttribute("Driven", true)
			dr.speed = math.max(0, actual)
		else
			release(dr, true)
			return
		end
	end
	if now - dr.born > 3 and (velocity - dr.lastCmd).Magnitude > 16 then
		dr.stunUntil = now + 2.5
		Vehicles.setIdle(v)
		v.drive.MaxForce = mass * 20
		v.turn.MaxTorque = mass * 1200
		v.model:SetAttribute("Driven", true)
		dr.lastCmd = Vector3.zero
		return
	end

	-- Move along the route
	local path = dr.path
	while dr.idx <= #path do
		local wp = path[dr.idx]
		local to = wp.pos - pos
		local dist = to.Magnitude
		local ahead = to:Dot(fwd)
		local passed = dist < 4 or ahead < 0
		-- shoved past a stop line or a give-way point? we're through it now
		if ahead < -2 then
			wp.committed = true
			wp.cleared = true
		end
		if wp.stop and not wp.committed then
			passed = false
		end
		if wp.yieldAt and not wp.cleared then
			passed = false
		end
		if not passed then
			break
		end
		dr.idx += 1
	end
	if dr.idx > 24 then
		for _ = 1, dr.idx - 1 do
			table.remove(path, 1)
		end
		dr.idx = 1
	end
	if dr.leaving and dr.idx > #path then
		-- out of town: the highway traffic takes it from here
		drivers[v.model] = nil
		v.onTaken = nil
		local handler = leaveHandler
		if not (handler and handler(v, dr.leaving :: string, dr.dummy)) then
			if dr.dummy then
				dr.dummy:Destroy()
			end
			Vehicles.setIdle(v)
		end
		task.delay(3, spawnOne, true)
		return
	end
	while not dr.leaving and #path - dr.idx < 14 do
		planLeg(dr)
	end

	-- How fast should we be going?
	local target = dr.cruise
	local distance = 0
	local prev = pos
	for k = dr.idx, math.min(#path, dr.idx + 16) do
		local wp = path[k]
		distance += (wp.pos - prev).Magnitude
		prev = wp.pos
		if distance > 140 then
			break
		end
		target = math.min(target, math.sqrt(wp.limit * wp.limit + 2 * BRAKE * distance))

		if wp.stop and not wp.committed then
			local s = wp.stop
			local signal = Signals.state(s.a, s.b, s.axis, t)
			local toLine = distance - halfL - 1.5
			local go = signal == "G"
			if signal == "Y" then
				-- too close to stop safely: keep going
				go = toLine < (actual * actual) / (2 * HARD_BRAKE) + 1
			end
			if go then
				if toLine < 3 then
					wp.committed = true
				end
			else
				target = math.min(target, if toLine < 0.4 then 0 else math.sqrt(2 * BRAKE * toLine))
				break -- nothing past a red light matters yet
			end
		end
		if wp.yieldAt and not wp.cleared then
			local toPoint = distance - 1
			if toPoint < 30 then
				if oncomingTraffic(dr, wp.yieldAt.node, wp.yieldAt.d) then
					target = math.min(target, if toPoint < 0.4 then 0 else math.sqrt(2 * BRAKE * toPoint))
					break
				elseif toPoint < 6 then
					wp.cleared = true
				end
			end
		end
	end
	local wanted = target

	-- Steering: aim at a point a little way down the route
	local lookAhead = math.clamp(5 + math.max(actual, 0) * 0.35, 7, 22)
	local aim = path[dr.idx].pos
	do
		local remaining = lookAhead
		local from = pos
		for k = dr.idx, #path do
			local seg = path[k].pos - from
			local len = seg.Magnitude
			if len >= remaining then
				aim = from + seg.Unit * remaining
				break
			end
			remaining -= len
			from = path[k].pos
			aim = from
		end
	end

	-- Keep a gap to whatever is in front (a box swept ahead of the car)
	dr.castTimer -= dt
	if dr.castTimer <= 0 then
		dr.castTimer = 0.1
		dr.castLimit = math.huge
		local towards = flat(aim - pos)
		local castDir = if towards.Magnitude > 1 then towards.Unit else fwd
		local speedNow = math.max(actual, 0)
		local range = 8 + speedNow * 0.9 + speedNow * speedNow / (2 * BRAKE)
		local origin = CFrame.lookAt(
			cf.Position + fwd * (halfL + 0.8) + Vector3.new(0, 1.8, 0),
			cf.Position + fwd * (halfL + 0.8) + castDir + Vector3.new(0, 1.8, 0)
		)
		local hit = Workspace:Blockcast(origin, Vector3.new(v.spec.Width - 1.6, 2.4, 1), castDir * range, castParams)
		if hit and not hit.Instance:IsDescendantOf(v.model) then
			local gap = hit.Distance - 4
			local lead = math.max(0, flat(hit.Instance.AssemblyLinearVelocity):Dot(castDir))
			local limit = if gap <= 0 then 0 else math.sqrt(lead * lead + 2 * BRAKE * gap)
			if gap < 4 then
				limit = math.min(limit, lead * 0.7)
			end
			dr.castLimit = limit
		end
	end
	target = math.min(target, dr.castLimit)

	-- Speed up gently, brake as hard as needed
	local cmd = dr.speed
	if target > cmd then
		cmd = math.min(target, cmd + v.spec.Accel * 0.55 * dt)
	else
		cmd = math.max(target, cmd - HARD_BRAKE * dt)
	end
	cmd = math.max(cmd, 0)
	dr.speed = cmd

	-- Turn towards the aim point (pure pursuit)
	local rel = cf:PointToObjectSpace(Vector3.new(aim.X, cf.Position.Y, aim.Z))
	local d2 = rel.X * rel.X + rel.Z * rel.Z
	local yaw = 0
	if d2 > 0.5 then
		yaw = math.clamp(-(2 * rel.X / d2) * cmd, -2.2, 2.2)
	end

	local planar = fwd * cmd
	v.drive.PlaneVelocity = Vector2.new(planar.X, planar.Z)
	v.turn.AngularVelocity = Vector3.new(0, yaw, 0)
	dr.lastCmd = planar

	-- Stuck behind something for ages (say a car parked across the lane)?
	if wanted > 3 and actual < 1 then
		dr.stuck += dt
	else
		dr.stuck = math.max(0, dr.stuck - dt * 2)
	end
	if dr.stuck > 25 and nearestPlayer(cf.Position) > 140 then
		remove(dr)
	end
end

-- A car coming in off a highway at one of the roads into town: drive it on
-- into the city (false if there's no such road)
function Traffic.adopt(v: Vehicles.Vehicle, exitId: string, dummy: Model?): boolean
	local exit = exitsById[exitId]
	if not exit then
		return false
	end
	local inward = (exit.dir + 1) % 4 + 1
	local speed = math.max(0, flat(v.chassis.AssemblyLinearVelocity):Dot(Grid.Dirs[inward]))
	takeOver(v, exit.a, exit.b, inward, dummy, speed)
	return true
end

-- Who drives the cars that head out of town (HighwayTraffic)
function Traffic.setLeaveHandler(handler: (v: Vehicles.Vehicle, exitId: string, dummy: Model?) -> boolean)
	leaveHandler = handler
end

function Traffic.start(city)
	pedFolder = city.PedestrianFolder
	setupExits()

	-- refresh who the forward check looks out for: cars, people, players
	task.spawn(function()
		while true do
			local list: { Instance } = { Vehicles.folder(), pedFolder }
			for _, player in Players:GetPlayers() do
				if player.Character then
					table.insert(list, player.Character)
				end
			end
			castParams.FilterDescendantsInstances = list
			task.wait(1)
		end
	end)

	for _ = 1, Config.Traffic.Count do
		spawnOne(false)
	end

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local t = Workspace:GetServerTimeNow()
		for model, dr in drivers do
			if not model.Parent then
				drivers[model] = nil
				continue
			end
			local ok, err = pcall(update, dr, dt, now, t)
			if not ok then
				warn("[Traffic] driver error: " .. tostring(err))
				release(dr, false)
			end
		end
	end)

	-- top up now and then (cars get stolen, wrecked or stuck)
	task.spawn(function()
		while true do
			task.wait(4)
			spawnOne(true)
		end
	end)
end

return Traffic
