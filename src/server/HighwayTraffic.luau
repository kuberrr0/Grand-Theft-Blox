-- AI traffic out in the county: cars and trucks that drive the highways
-- and country roads between the towns.
--
-- Drivers keep right (on the highways, slower cars use the outer lane and
-- faster ones the inner lane), slow down for bends, keep a safe gap to
-- whatever is in front, and at each town pick another road to carry on
-- along. Cars heading into Palmhaven are handed to the city's own traffic
-- at the edge of town (and city cars sometimes head out of town the same
-- way). Cars only exist near players: they turn up a little way off and
-- are cleared away once everyone is far from them.
-- Press E next to one to pull the driver out and take it (that earns a
-- star), just like in the city.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Grid = require(Shared:WaitForChild("CityGrid"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local WorldPaths = require(Shared:WaitForChild("WorldPaths"))
local Vehicles = require(script.Parent.Vehicles)
local VehicleModels = require(script.Parent.VehicleModels)
local Traffic = require(script.Parent.Traffic)
local Wanted = require(script.Parent.Wanted)

local HighwayTraffic = {}

local BRAKE = 20 -- comfortable braking (studs/s each second)
local HARD_BRAKE = 46
local GRIP = 16 -- how hard drivers are happy to corner (sideways studs/s each second)
local JUNCTION_SPEED = 20
local SPAWN_NEAR, SPAWN_FAR = 380, 1100 -- how far from a player new cars turn up
local FORGET = 1500 -- cleared away once every player is this far off

-- A lane: points in the order cars drive them, with a speed limit at each
type Lane = {
	road: any,
	pts: { Vector3 },
	limit: { number },
	from: string, -- the town (or city exit) it starts at
	to: string, -- and the one it ends at
	offset: number, -- how far right of the road's middle
	fast: boolean, -- the inner lane of a highway
}

type Driver = {
	v: Vehicles.Vehicle,
	lane: Lane,
	-- the points being driven: a lane, then a curve through a junction, ...
	path: { Vector3 },
	limits: { number },
	idx: number,
	cruise: number,
	speed: number,
	lastCmd: Vector3,
	castTimer: number,
	castLimit: number,
	born: number,
	stuck: number,
	dummy: Model?,
	-- what happens when the path runs out
	next: Lane?,
	handoff: string?, -- a city exit: Traffic takes over here
}

local lanes: { Lane } = {}
local lanesFrom: { [string]: { Lane } } = {}
local drivers: { [Model]: Driver } = {}
local rng = Random.new(Config.World.Seed + 11)
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Lanes ----------------------------------------------------------------------------

local function laneOffsets(road): { { offset: number, fast: boolean } }
	if road.Kind == "highway" then
		-- two lanes each way: the outer one for slower traffic
		return { { offset = road.Width * 3 / 8, fast = false }, { offset = road.Width / 8, fast = true } }
	end
	return { { offset = road.Width / 4, fast = false } }
end

local function makeLane(road, forward: boolean, offset: number, fast: boolean): Lane
	local n = #road.X
	local centre = {}
	for i = 1, n do
		local k = if forward then i else n + 1 - i
		centre[i] = Vector3.new(road.X[k], road.Y[k], road.Z[k])
	end
	local pts = table.create(n)
	for i = 1, n do
		local a = centre[math.max(i - 1, 1)]
		local b = centre[math.min(i + 1, n)]
		local d = flat(b - a)
		d = if d.Magnitude > 0.01 then d.Unit else Vector3.zAxis
		local right = Vector3.new(-d.Z, 0, d.X)
		pts[i] = centre[i] + right * offset
	end
	-- speed limits: the road's own, and slower for bends (looking at how
	-- much the road turns over the next few points)
	local base = road.Speed * (if fast then 1.12 else 1)
	local limit = table.create(n, base)
	for i = 2, n - 1 do
		local j = math.min(i + 3, n)
		local d0 = flat(pts[i] - pts[i - 1])
		local d1 = flat(pts[j] - pts[i])
		if d0.Magnitude > 0.1 and d1.Magnitude > 0.1 then
			local turn = math.acos(math.clamp(d0.Unit:Dot(d1.Unit), -1, 1))
			if turn > 0.01 then
				local radius = d1.Magnitude / turn
				limit[i] = math.min(base, math.sqrt(GRIP * radius))
			end
		end
	end
	-- brake before slow bits rather than in them
	for i = n - 1, 1, -1 do
		local gap = (pts[i + 1] - pts[i]).Magnitude
		limit[i] = math.min(limit[i], math.sqrt(limit[i + 1] ^ 2 + 2 * BRAKE * gap))
	end
	return {
		road = road,
		pts = pts,
		limit = limit,
		from = if forward then road.From else road.To,
		to = if forward then road.To else road.From,
		offset = offset,
		fast = fast,
	}
end

local function buildLanes()
	for _, road in WorldPaths.roads() do
		-- dirt tracks are left for players (they're rough going)
		if road.Dirt or #road.X < 4 then
			continue
		end
		for _, forward in { true, false } do
			for _, o in laneOffsets(road) do
				local lane = makeLane(road, forward, o.offset, o.fast)
				table.insert(lanes, lane)
				lanesFrom[lane.from] = lanesFrom[lane.from] or {}
				table.insert(lanesFrom[lane.from], lane)
			end
		end
	end
end

-- Which lane to take on leaving a town (not straight back the way we came,
-- unless it's a dead end)
local function pickNext(lane: Lane): Lane?
	local options = {}
	for _, other in lanesFrom[lane.to] or {} do
		if other.road ~= lane.road and other.fast == lane.fast then
			table.insert(options, other)
		end
	end
	if #options == 0 then
		for _, other in lanesFrom[lane.to] or {} do
			if other.road ~= lane.road then
				table.insert(options, other)
			end
		end
	end
	if #options == 0 then
		-- a dead end (like the observatory): turn round
		for _, other in lanesFrom[lane.to] or {} do
			if other.offset == lane.offset or #options == 0 then
				table.insert(options, other)
			end
		end
	end
	if #options == 0 then
		return nil
	end
	return options[rng:NextInteger(1, #options)]
end

-- A smooth curve across a junction, from the end of one lane to the start of the next
local function curve(path: { Vector3 }, limits: { number }, a: Vector3, da: Vector3, b: Vector3, db: Vector3)
	local len = (b - a).Magnitude
	local handle = math.max(len * 0.4, 22)
	local p1, p2 = a + da * handle, b - db * handle
	for i = 1, 9 do
		local t = i / 10
		local u = 1 - t
		local p = a * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + b * (t * t * t)
		table.insert(path, p)
		table.insert(limits, JUNCTION_SPEED)
	end
end

local function laneDir(lane: Lane, atEnd: boolean): Vector3
	local n = #lane.pts
	local d = if atEnd then flat(lane.pts[n] - lane.pts[n - 1]) else flat(lane.pts[2] - lane.pts[1])
	return if d.Magnitude > 0.01 then d.Unit else Vector3.zAxis
end

-- Put a lane (from point `first`) on the end of the driver's path, then
-- decide what comes after it
local function follow(dr: Driver, lane: Lane, first: number)
	for k = first, #lane.pts do
		table.insert(dr.path, lane.pts[k])
		table.insert(dr.limits, math.min(lane.limit[k], dr.cruise))
	end
	dr.lane = lane
	dr.next = nil
	dr.handoff = nil
	if WorldMap.CityExits[lane.to] then
		dr.handoff = lane.to
	else
		dr.next = pickNext(lane)
		-- slow for the junction at the end
		local n = #dr.limits
		for k = n, math.max(1, n - 8), -1 do
			local gap = (#dr.limits - k) * 10
			dr.limits[k] = math.min(dr.limits[k], math.sqrt(JUNCTION_SPEED ^ 2 + 2 * BRAKE * gap))
		end
	end
end

-- Spawning and letting go ----------------------------------------------------------

local spawnOne: () -> ()

local function forget(dr: Driver)
	drivers[dr.v.model] = nil
	dr.v.onTaken = nil
end

local function release(dr: Driver)
	local v = dr.v
	forget(dr)
	v.prompt.ActionText = "Drive"
	v.prompt.HoldDuration = 0
	v.lastUsed = os.clock()
	if dr.dummy then
		dr.dummy:Destroy()
		dr.dummy = nil
	end
	if v.model.Parent then
		v.model:SetAttribute("Highway", nil)
		Vehicles.setIdle(v)
	end
end

local function remove(dr: Driver)
	forget(dr)
	dr.v.model:Destroy()
end

local function count(): number
	local n = 0
	for _ in drivers do
		n += 1
	end
	return n
end

-- Start driving a car along a lane from point k
local function takeOver(v: Vehicles.Vehicle, lane: Lane, k: number, dummy: Model?, speed: number)
	local cruise = lane.road.Speed * rng:NextNumber(0.85, 1.05) * (if lane.fast then 1.12 else 1)
	local dr: Driver = {
		v = v,
		lane = lane,
		path = {},
		limits = {},
		idx = 1,
		cruise = cruise,
		speed = speed,
		lastCmd = Vector3.zero,
		castTimer = 0,
		castLimit = math.huge,
		born = os.clock(),
		stuck = 0,
		dummy = dummy or VehicleModels.addDriver(v.model, v.chassis, v.spec, rng),
	}
	follow(dr, lane, k)
	drivers[v.model] = dr
	v.model:SetAttribute("Driven", true)
	v.model:SetAttribute("Traffic", true)
	v.model:SetAttribute("Highway", true)
	v.prompt.ActionText = "Steal"
	v.prompt.HoldDuration = 0.25
	local mass = v.chassis.AssemblyMass
	v.drive.MaxForce = mass * 140
	v.turn.MaxTorque = mass * 4000
	v.onTaken = function(player: Player)
		if drivers[v.model] == dr then
			release(dr)
			Wanted.addHeat(player, Config.Traffic.CarjackHeat, "Car stolen!")
		end
	end
	v.model.Destroying:Connect(function()
		if drivers[v.model] == dr then
			drivers[v.model] = nil
		end
	end)
end

local function playerPositions(): { Vector3 }
	local out = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			table.insert(out, root.Position)
		end
	end
	return out
end

spawnOne = function()
	if count() >= Config.Traffic.HighwayCount then
		return
	end
	local players = playerPositions()
	if #players == 0 or #lanes == 0 then
		return
	end
	for _ = 1, 30 do
		local lane = lanes[rng:NextInteger(1, #lanes)]
		local k = rng:NextInteger(2, math.max(2, #lane.pts - 12))
		local pos = lane.pts[k]
		-- a little way from somebody, but not right next to anyone
		local nearest = math.huge
		for _, p in players do
			nearest = math.min(nearest, (flat(p) - flat(pos)).Magnitude)
		end
		if nearest < SPAWN_NEAR or nearest > SPAWN_FAR then
			continue
		end
		local clear = true
		for _, other in Vehicles.all() do
			if (flat(other.chassis.Position) - flat(pos)).Magnitude < 40 then
				clear = false
				break
			end
		end
		if not clear then
			continue
		end
		local ahead = lane.pts[k + 1]
		local lift = Vector3.new(0, 0.6, 0)
		local spot = CFrame.lookAt(pos + lift, ahead + lift)
		local v = Vehicles.spawn(Vehicles.randomKind(rng), spot)
		takeOver(v, lane, k + 1, nil, math.min(lane.limit[k], lane.road.Speed) * 0.8)
		-- already moving, as if it had been driving all along
		local fwd = spot.LookVector
		v.chassis.AssemblyLinearVelocity = fwd * (math.min(lane.limit[k], lane.road.Speed) * 0.8)
		return
	end
end

-- The city hands over a car that is driving out of town
local function fromCity(v: Vehicles.Vehicle, exitId: string, dummy: Model?): boolean
	local options = {}
	for _, lane in lanesFrom[exitId] or {} do
		if not lane.fast then
			table.insert(options, lane)
		end
	end
	if #options == 0 then
		return false
	end
	local lane = options[rng:NextInteger(1, #options)]
	local speed = flat(v.chassis.AssemblyLinearVelocity).Magnitude
	-- join the lane where it starts, at the city's edge
	takeOver(v, lane, 1, dummy, speed)
	return true
end

-- Driving ----------------------------------------------------------------------------

local function update(dr: Driver, dt: number, now: number)
	local v = dr.v
	local chassis = v.chassis
	local cf = chassis.CFrame
	if cf.Position.Y < WorldMap.Sea - 60 then
		remove(dr)
		return
	end
	if v.model:GetAttribute("Wrecked") then
		forget(dr)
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

	-- knocked about hard (a crash, a shove from a player): the driver gives up
	if now - dr.born > 3 and (velocity - dr.lastCmd).Magnitude > 18 then
		release(dr)
		return
	end

	-- move along the path
	local path = dr.path
	while dr.idx <= #path do
		local to = flat(path[dr.idx]) - pos
		if to.Magnitude < 5 or to:Dot(fwd) < 0 then
			dr.idx += 1
		else
			break
		end
	end
	-- tidy up behind us, and plan ahead
	if dr.idx > 60 then
		for _ = 1, dr.idx - 1 do
			table.remove(path, 1)
			table.remove(dr.limits, 1)
		end
		dr.idx = 1
	end
	if #path - dr.idx < 20 then
		if dr.handoff then
			if dr.idx > #path then
				-- at the city's edge: the city's traffic takes it from here
				local exitId = dr.handoff :: string
				local dummy = dr.dummy
				forget(dr)
				dr.dummy = nil
				if not (Traffic.adopt and Traffic.adopt(v, exitId, dummy)) then
					if dummy then
						dummy:Destroy()
					end
					Vehicles.setIdle(v)
					v.model:SetAttribute("Highway", nil)
				end
				return
			end
		elseif dr.next then
			local nextLane = dr.next :: Lane
			local a = path[#path]
			curve(path, dr.limits, a, laneDir(dr.lane, true), nextLane.pts[1], laneDir(nextLane, false))
			follow(dr, nextLane, 1)
		elseif dr.idx > #path then
			release(dr)
			return
		end
	end

	-- how fast? the limits ahead, braking in time for each
	local target = dr.cruise
	local distance = 0
	local prev = pos
	for k = dr.idx, math.min(#path, dr.idx + 30) do
		distance += (flat(path[k]) - prev).Magnitude
		prev = flat(path[k])
		target = math.min(target, math.sqrt(dr.limits[k] ^ 2 + 2 * BRAKE * distance))
		if distance > 260 then
			break
		end
	end
	local wanted = target

	-- steer at a point a little way down the path
	local lookAhead = math.clamp(6 + math.max(actual, 0) * 0.45, 9, 34)
	local aim = flat(path[math.min(dr.idx, #path)])
	do
		local remaining = lookAhead
		local from = pos
		for k = dr.idx, #path do
			local p = flat(path[k])
			local seg = p - from
			local len = seg.Magnitude
			if len >= remaining and len > 0 then
				aim = from + seg.Unit * remaining
				break
			end
			remaining -= len
			from = p
			aim = from
		end
	end

	-- keep a gap to whatever is in front
	dr.castTimer -= dt
	if dr.castTimer <= 0 then
		dr.castTimer = 0.12
		dr.castLimit = math.huge
		local towards = aim - pos
		local castDir = if towards.Magnitude > 1 then towards.Unit else fwd
		local speedNow = math.max(actual, 0)
		local range = 10 + speedNow * 1.1 + speedNow * speedNow / (2 * BRAKE)
		local start = cf.Position + fwd * (halfL + 0.8) + Vector3.new(0, 1.8, 0)
		local origin = CFrame.lookAt(start, start + castDir)
		local hit = Workspace:Blockcast(origin, Vector3.new(v.spec.Width - 1.6, 2.4, 1), castDir * range, castParams)
		if hit and not hit.Instance:IsDescendantOf(v.model) then
			local gap = hit.Distance - 6
			local lead = math.max(0, flat(hit.Instance.AssemblyLinearVelocity):Dot(castDir))
			local limit = if gap <= 0 then 0 else math.sqrt(lead * lead + 2 * BRAKE * gap)
			if gap < 4 then
				limit = math.min(limit, lead * 0.7)
			end
			dr.castLimit = limit
		end
	end
	target = math.min(target, dr.castLimit)

	local cmd = dr.speed
	if target > cmd then
		cmd = math.min(target, cmd + v.spec.Accel * 0.5 * dt)
	else
		cmd = math.max(target, cmd - HARD_BRAKE * dt)
	end
	cmd = math.max(cmd, 0)
	dr.speed = cmd

	-- pure pursuit steering
	local rel = cf:PointToObjectSpace(Vector3.new(aim.X, cf.Position.Y, aim.Z))
	local d2 = rel.X * rel.X + rel.Z * rel.Z
	local yaw = 0
	if d2 > 0.5 then
		yaw = math.clamp(-(2 * rel.X / d2) * cmd, -2, 2)
	end
	local planar = fwd * cmd
	v.drive.PlaneVelocity = Vector2.new(planar.X, planar.Z)
	v.turn.AngularVelocity = Vector3.new(0, yaw, 0)
	dr.lastCmd = planar

	-- stuck for ages (something across the road)? give up when nobody's looking
	if wanted > 3 and actual < 1 then
		dr.stuck += dt
	else
		dr.stuck = math.max(0, dr.stuck - dt * 2)
	end
	if dr.stuck > 25 and Vehicles.nearestPlayerDistance(cf.Position) > 160 then
		remove(dr)
	end
end

function HighwayTraffic.start()
	if not Config.World.Enabled or (Config.Traffic.HighwayCount or 0) <= 0 then
		return
	end
	buildLanes()
	if Traffic.setLeaveHandler then
		Traffic.setLeaveHandler(fromCity)
	end

	task.spawn(function()
		while true do
			local list: { Instance } = { Vehicles.folder() }
			for _, player in Players:GetPlayers() do
				if player.Character then
					table.insert(list, player.Character)
				end
			end
			castParams.FilterDescendantsInstances = list
			task.wait(1)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for model, dr in drivers do
			if not model.Parent then
				drivers[model] = nil
				continue
			end
			local ok, err = pcall(update, dr, dt, now)
			if not ok then
				warn("[HighwayTraffic] driver error: " .. tostring(err))
				release(dr)
			end
		end
	end)

	-- top up near players, and clear away cars nobody is near
	task.spawn(function()
		while true do
			task.wait(1.5)
			for _, dr in drivers do
				if Vehicles.nearestPlayerDistance(dr.v.chassis.Position) > FORGET then
					remove(dr)
				end
			end
			-- only out in the county (the city has its own traffic)
			local outside = false
			for _, p in playerPositions() do
				if math.max(math.abs(p.X), math.abs(p.Z)) > Grid.Half + 200 then
					outside = true
				end
			end
			if outside then
				spawnOne()
			end
		end
	end)
end

return HighwayTraffic
