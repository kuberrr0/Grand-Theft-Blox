-- People who walk loops around the city blocks.
-- If a car hits them they get knocked over, then get up and run off (a
-- fast car can kill them). Gunfire nearby sends them running, and they
-- can be hurt like anyone else (see Combat/Damage). Anyone who dies is
-- replaced by someone new, out of sight, after a while.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Damage = require(script.Parent.Combat.Damage)

local Pedestrians = {}

type PedData = {
	humanoid: Humanoid,
	root: BasePart,
	route: { Vector3 },
	index: number,
	knocked: boolean,
	redirect: boolean?,
	calmAt: number?,
}

local folder: Folder
local peds: { [Model]: PedData } = {}
local deathListeners: { (model: Model, position: Vector3) -> () } = {}
local spawnRng = Random.new()
local routesForRespawn: { { Vector3 } } = {}

local SKIN_TONES = {
	Color3.fromRGB(255, 220, 185),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 96),
	Color3.fromRGB(141, 85, 54),
	Color3.fromRGB(94, 60, 40),
}

local CLOTHES = {
	Color3.fromRGB(200, 60, 60),
	Color3.fromRGB(60, 110, 200),
	Color3.fromRGB(240, 200, 60),
	Color3.fromRGB(70, 160, 90),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(40, 40, 45),
	Color3.fromRGB(230, 120, 170),
	Color3.fromRGB(120, 80, 170),
}

local function pick(rng: Random, list: { any }): any
	return list[rng:NextInteger(1, #list)]
end

local function makePerson(rng: Random): Model?
	local desc = Instance.new("HumanoidDescription")
	local skin = pick(rng, SKIN_TONES)
	local shirt = pick(rng, CLOTHES)
	local pants = pick(rng, CLOTHES)
	desc.HeadColor = skin
	desc.LeftArmColor = skin
	desc.RightArmColor = skin
	desc.TorsoColor = shirt
	desc.LeftLegColor = pants
	desc.RightLegColor = pants

	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[Pedestrians] Could not create a person:", model)
		return nil
	end
	return model
end

local function walkLoop(model: Model, data: PedData)
	while model.Parent and data.humanoid.Health > 0 do
		if data.knocked then
			task.wait(0.5)
		else
			data.index = data.index % #data.route + 1
			local target = data.route[data.index]
			-- MoveTo gives up after 8 seconds, so keep asking until we arrive
			repeat
				data.humanoid:MoveTo(target)
				local reached = data.humanoid.MoveToFinished:Wait()
			until reached or data.knocked or data.redirect or not model.Parent or data.humanoid.Health <= 0
			data.redirect = false
			if data.calmAt and os.clock() > data.calmAt then
				data.calmAt = nil
				data.humanoid.WalkSpeed = Config.Pedestrians.WalkSpeed
			end
			if not data.knocked and not data.calmAt and math.random() < 0.3 then
				task.wait(math.random(1, 4)) -- pause now and then
			end
		end
	end
end

local spawnPerson: (rng: Random, routes: { { Vector3 } }, awayFromPlayers: boolean?) -> ()

-- Someone has died: they stay down for a while, then someone new turns up
local function watchDeath(model: Model, data: PedData, replace: boolean)
	data.humanoid.Died:Connect(function()
		data.knocked = true
		Damage.ragdoll(model)
		local root = data.root
		for _, fn in deathListeners do
			task.spawn(fn, model, root.Position)
		end
		task.delay(25, function()
			peds[model] = nil
			model:Destroy()
		end)
		if replace and #routesForRespawn > 0 then
			task.delay(20, function()
				spawnPerson(spawnRng, routesForRespawn, true)
			end)
		end
	end)
end

local function nearestPlayerDistance(pos: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			best = math.min(best, (root.Position - pos).Magnitude)
		end
	end
	return best
end

spawnPerson = function(rng: Random, routes: { { Vector3 } }, awayFromPlayers: boolean?)
	local model = makePerson(rng)
	if not model then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = Config.Pedestrians.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	model.Name = "Pedestrian"

	local route = pick(rng, routes)
	local start = rng:NextInteger(1, #route)
	if awayFromPlayers then
		for _ = 1, 20 do
			if nearestPlayerDistance(route[start]) > 200 then
				break
			end
			route = pick(rng, routes)
			start = rng:NextInteger(1, #route)
		end
	end
	model:PivotTo(CFrame.new(route[start]))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Pedestrian"
		end
	end
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil) -- the server moves people around
	end)

	local data: PedData = {
		humanoid = humanoid,
		root = root,
		route = route,
		index = start,
		knocked = false,
	}
	peds[model] = data
	watchDeath(model, data, true)
	task.spawn(walkLoop, model, data)
end

function Pedestrians.getFromPart(part: BasePart): Model?
	local node: Instance? = part
	while node and node.Parent ~= folder do
		node = node.Parent
	end
	if node and peds[node :: Model] then
		return node :: Model
	end
	return nil
end

-- Knock a person over. Returns true if they were standing.
function Pedestrians.knockDown(model: Model, carVelocity: Vector3): boolean
	local data = peds[model]
	if not data or data.knocked then
		return false
	end
	data.knocked = true
	local humanoid, root = data.humanoid, data.root

	humanoid:MoveTo(root.Position) -- stop walking
	humanoid.PlatformStand = true
	-- a fast car does real harm
	local impact = Vector3.new(carVelocity.X, 0, carVelocity.Z).Magnitude
	if impact > 30 then
		humanoid.Health -= (impact - 30) * 1.6
	end
	local flat = Vector3.new(carVelocity.X, 0, carVelocity.Z)
	local speed = math.clamp(flat.Magnitude, 30, 90)
	local push = (flat.Magnitude > 0.1 and flat.Unit or Vector3.zAxis) * speed + Vector3.new(0, 35, 0)
	root:ApplyImpulse(push * root.AssemblyMass)
	if flat.Magnitude > 0.1 then
		root:ApplyAngularImpulse(Vector3.new(flat.Z, 0, -flat.X).Unit * root.AssemblyMass * 20)
	end

	task.delay(Config.Pedestrians.KnockdownTime, function()
		if not model.Parent or humanoid.Health <= 0 then
			return
		end
		-- Stand back up where they landed (or back on their route if they fell off the map)
		local landing = root.Position
		if landing.Y < -20 then
			landing = data.route[data.index]
		end
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		model:PivotTo(CFrame.new(landing + Vector3.new(0, 3, 0)))
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		humanoid.WalkSpeed = Config.Pedestrians.FleeSpeed
		data.knocked = false
		task.delay(6, function()
			if model.Parent then
				humanoid.WalkSpeed = Config.Pedestrians.WalkSpeed
			end
		end)
	end)
	return true
end

-- Someone who has just been pulled out of their car: they run to the
-- nearest sidewalk loop and carry on from there, then leave after a while
local allRoutes: { { Vector3 } } = {}
local bystanderRng = Random.new()

function Pedestrians.spawnBystander(position: Vector3)
	if #allRoutes == 0 then
		return
	end
	local model = makePerson(bystanderRng)
	if not model then
		return
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.WalkSpeed = Config.Pedestrians.FleeSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	model.Name = "Pedestrian"

	-- the closest point of any sidewalk loop
	local bestRoute, bestIndex, best = allRoutes[1], 1, math.huge
	for _, route in allRoutes do
		for i, point in route do
			local d = (point - position).Magnitude
			if d < best then
				bestRoute, bestIndex, best = route, i, d
			end
		end
	end

	model:PivotTo(CFrame.new(position + Vector3.new(0, 3, 0)))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Pedestrian"
		end
	end
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local data: PedData = {
		humanoid = humanoid,
		root = root,
		route = bestRoute,
		index = bestIndex - 1,
		knocked = false,
	}
	peds[model] = data
	watchDeath(model, data, false)
	task.spawn(walkLoop, model, data)
	task.delay(8, function()
		if model.Parent then
			humanoid.WalkSpeed = Config.Pedestrians.WalkSpeed
		end
	end)
	-- they go home after a while, so the crowd doesn't keep growing
	task.delay(90, function()
		if humanoid.Health > 0 then
			peds[model] = nil
			model:Destroy()
		end
	end)
end

-- Everyone on the street (for the police and for witnesses)
function Pedestrians.all(): { [Model]: PedData }
	return peds
end

-- Run fn whenever someone on the street dies (model, where)
function Pedestrians.onDeath(fn: (model: Model, position: Vector3) -> ())
	table.insert(deathListeners, fn)
end

-- Something scary happened here (gunshots, an explosion): everyone close
-- by runs off the other way for a while
function Pedestrians.panic(position: Vector3, radius: number)
	for model, data in peds do
		if data.knocked or data.humanoid.Health <= 0 then
			continue
		end
		local away = data.root.Position - position
		if away.Magnitude > radius then
			continue
		end
		-- head for whichever corner of their loop is furthest from the danger
		local best, bestIndex = -1, data.index
		for i, point in data.route do
			local d = (point - position).Magnitude
			if d > best then
				best, bestIndex = d, i
			end
		end
		data.index = bestIndex - 1
		data.humanoid.WalkSpeed = Config.Pedestrians.FleeSpeed
		data.calmAt = os.clock() + 10
		data.redirect = true
		data.humanoid:MoveTo(data.root.Position + (if away.Magnitude > 0.1 then away.Unit else Vector3.xAxis) * 12)
		local _ = model
	end
end

function Pedestrians.start(city)
	allRoutes = city.WalkRoutes
	routesForRespawn = city.WalkRoutes
	folder = city.PedestrianFolder
	local rng = Random.new(Config.City.Seed + 1)
	for _ = 1, Config.Pedestrians.Count do
		task.spawn(spawnPerson, rng, city.WalkRoutes)
	end
end

return Pedestrians
