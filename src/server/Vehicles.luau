-- Every vehicle in the city: parked cars you can take, the AI traffic
-- (see Traffic), getting in (E) and out (F), and noticing when a speeding
-- car hits people, street props or other cars.
--
-- How driving works: each vehicle has two "movers" on its chassis
-- (DriveVelocity and DriveTurn). When you sit in the driver's seat the
-- server hands that car's physics to your computer, and CarController
-- sets the movers from your keys. Traffic cars are moved by the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local VehicleTypes = require(Shared:WaitForChild("VehicleTypes"))
local Wanted = require(script.Parent.Wanted)
local Pedestrians = require(script.Parent.Pedestrians)
local CityBuilder = require(script.Parent.CityBuilder)
local VehicleModels = require(script.Parent.VehicleModels)
local Seats = require(script.Parent.Seats)

local Vehicles = {}

export type Vehicle = {
	model: Model,
	chassis: BasePart,
	hull: BasePart,
	seat: VehicleSeat,
	prompt: ProximityPrompt,
	drive: LinearVelocity,
	turn: AngularVelocity,
	spec: any,
	kind: string,
	permanent: boolean, -- parked at the start; never tidied away
	lastUsed: number,
	-- set by Traffic while an AI is driving; called when a player takes the car
	onTaken: ((player: Player) -> ())?,
}

local registry: { [Model]: Vehicle } = {}
local folder: Folder
local rng = Random.new(Config.City.Seed + 2)

function Vehicles.folder(): Folder
	return folder
end

function Vehicles.all(): { [Model]: Vehicle }
	return registry
end

function Vehicles.fromModel(model: Model): Vehicle?
	return registry[model]
end

-- Pick a kind at random, weighted by how common it is on the road
function Vehicles.randomKind(random: Random): string
	local total = 0
	for _, kind in VehicleTypes.Order do
		total += VehicleTypes[kind].TrafficWeight
	end
	local roll = random:NextNumber() * total
	for _, kind in VehicleTypes.Order do
		roll -= VehicleTypes[kind].TrafficWeight
		if roll <= 0 then
			return kind
		end
	end
	return "Sedan"
end

-- Nobody driving: the car rolls to a stop and can be shoved by others
function Vehicles.setIdle(v: Vehicle)
	local mass = v.chassis.AssemblyMass
	v.drive.PlaneVelocity = Vector2.zero
	v.drive.MaxForce = mass * 45
	v.turn.AngularVelocity = Vector3.zero
	v.turn.MaxTorque = mass * 2500
	v.model:SetAttribute("Driven", false)
end

-- Where to stand someone who just got out: beside the driver's door if
-- it's clear, otherwise the passenger side, behind, in front, or on top.
local standSize = Vector3.new(2.5, 4.5, 2.5)
function Vehicles.exitSpot(v: Vehicle, character: Model): CFrame
	local cf = v.chassis.CFrame
	local flatLook = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if flatLook.Magnitude < 0.1 then
		flatLook = Vector3.zAxis
	end
	flatLook = flatLook.Unit
	local upright = CFrame.lookAt(cf.Position, cf.Position + flatLook)
	local _, _, sz = VehicleModels.seatPosition(v.spec)
	local side = v.spec.Width / 2 + 2.5
	local ends = v.spec.Length / 2 + 3
	local tries = {
		Vector3.new(-side, 3, sz), -- driver's door
		Vector3.new(side, 3, sz), -- passenger side
		Vector3.new(-side, 3, sz + 4),
		Vector3.new(side, 3, sz + 4),
		Vector3.new(0, 3, ends), -- behind
		Vector3.new(0, 3, -ends), -- in front
	}
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { v.model, character, Workspace.Terrain }
	params.RespectCanCollide = true
	for _, offset in tries do
		local spot = upright * CFrame.new(offset)
		if #Workspace:GetPartBoundsInBox(spot, standSize, params) == 0 then
			return spot
		end
	end
	-- boxed in on every side: climb out onto the roof
	return upright * CFrame.new(0, VehicleTypes.roofTop(v.spec) + 2.5, 0)
end

local function hookUp(v: Vehicle)
	local lastDriver: Humanoid? = nil

	v.prompt.Triggered:Connect(function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 or v.seat.Occupant or humanoid.SeatPart then
			return
		end
		-- someone's own car (Economy/Garage): only they can drive it
		local owner = v.model:GetAttribute("OwnerId")
		if owner and owner ~= player.UserId then
			Wanted.notify(player, "That's " .. tostring(v.model:GetAttribute("OwnerName")) .. "'s car. It's locked")
			return
		end
		if v.onTaken then
			local taken = v.onTaken
			v.onTaken = nil
			taken(player)
		end
		v.seat:Sit(humanoid)
	end)

	v.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = v.seat.Occupant
		v.lastUsed = os.clock()
		if humanoid then
			lastDriver = humanoid
			v.prompt.Enabled = false
			v.model:SetAttribute("Driven", true)
			local player = Players:GetPlayerFromCharacter(humanoid.Parent)
			if player then
				pcall(function()
					v.chassis:SetNetworkOwner(player)
				end)
			end
		else
			v.prompt.Enabled = true
			pcall(function()
				v.chassis:SetNetworkOwner(nil)
			end)
			Vehicles.setIdle(v)
			-- Put the driver down next to the driver's door (or wherever
			-- there's room, if a wall or another car is in the way)
			local previous = lastDriver
			lastDriver = nil
			if previous and previous.Parent then
				local character = previous.Parent :: Model
				local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					task.defer(function()
						if root.Parent and v.chassis.Parent then
							root.AssemblyLinearVelocity = Vector3.zero
							root.CFrame = Vehicles.exitSpot(v, character)
						end
					end)
				end
			end
		end
	end)
end

-- Make a vehicle. spot: road point under the middle of the car, facing
-- the way it should point.
function Vehicles.spawn(kind: string, spot: CFrame, options: { color: Color3?, permanent: boolean? }?): Vehicle
	local o = options or {}
	local built = VehicleModels.build(kind, spot, o.color, rng, folder)
	local v: Vehicle = {
		model = built.model,
		chassis = built.chassis,
		hull = built.hull,
		seat = built.seat,
		prompt = built.prompt,
		drive = built.drive,
		turn = built.turn,
		spec = built.spec,
		kind = built.kind,
		permanent = o.permanent == true,
		lastUsed = os.clock(),
		onTaken = nil,
	}
	registry[v.model] = v
	pcall(function()
		v.chassis:SetNetworkOwner(nil)
	end)
	Vehicles.setIdle(v)
	hookUp(v)
	v.model.Destroying:Connect(function()
		registry[v.model] = nil
	end)
	return v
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
Vehicles.nearestPlayerDistance = nearestPlayerDistance

-- Check every frame whether a speeding car is plowing into something
local function watchForCrashes(city)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city.PedestrianFolder, city.Folder:WaitForChild("StreetProps"), folder }

	-- don't charge twice for the same bump
	local recentCrash: { [Instance]: { [number]: number } } = setmetatable({}, { __mode = "k" }) :: any

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		for _, v in registry do
			local humanoid = v.seat.Occupant
			if not humanoid then
				continue
			end
			local player = Players:GetPlayerFromCharacter(humanoid.Parent)
			local velocity = v.chassis.AssemblyLinearVelocity
			local flat = Vector3.new(velocity.X, 0, velocity.Z)
			if flat.Magnitude < Config.Wanted.HitSpeed then
				continue
			end
			-- A box a little bigger than the car
			local hits = Workspace:GetPartBoundsInBox(
				v.chassis.CFrame * CFrame.new(0, 2.5, 0),
				Vector3.new(v.spec.Width + 1.5, 6, v.spec.Length + 2),
				params
			)
			local handled = {}
			for _, part in hits do
				if part:IsDescendantOf(v.model) then
					continue
				end
				local person = Pedestrians.getFromPart(part)
				if person and not handled[person] then
					handled[person] = true
					if Pedestrians.knockDown(person, velocity) and player then
						Wanted.addHeat(player, Config.Wanted.PedestrianHeat, "You hit someone!")
					end
				end
				local prop = CityBuilder.getPropFromPart(part)
				if prop and not handled[prop] then
					handled[prop] = true
					if CityBuilder.breakProp(prop, flat * 0.6) and player then
						Wanted.addHeat(player, Config.Wanted.PropHeat, "Property damage!")
					end
				end
				-- another car (only the chassis and hull of a car can be found
				-- this way, and both sit right inside the car's model)
				local otherModel = part.Parent
				local other = if otherModel and otherModel:IsA("Model") then registry[otherModel] else nil
				if other and not handled[otherModel] and player then
					handled[otherModel] = true
					local closing = (velocity - other.chassis.AssemblyLinearVelocity).Magnitude
					local times = recentCrash[otherModel]
					if not times then
						times = {}
						recentCrash[otherModel] = times
					end
					if closing > Config.Wanted.CrashSpeed and (times[player.UserId] or 0) < now then
						times[player.UserId] = now + 4
						Wanted.addHeat(player, Config.Wanted.CrashHeat, "Reckless driving!")
					end
				end
			end
		end
	end)
end

-- Cars that were stolen from traffic and left somewhere are tidied away
-- once nobody is near them, so the streets don't fill up
local function tidyLoop()
	while true do
		task.wait(5)
		for model, v in registry do
			-- an empty car left on its side or roof gets put back on its wheels
			if not v.seat.Occupant and v.chassis.CFrame.UpVector.Y < 0.6 then
				local p = v.chassis.Position
				local look = v.chassis.CFrame.LookVector
				local flatLook = Vector3.new(look.X, 0, look.Z)
				if flatLook.Magnitude < 0.1 then
					flatLook = Vector3.zAxis
				end
				v.chassis.AssemblyLinearVelocity = Vector3.zero
				v.chassis.AssemblyAngularVelocity = Vector3.zero
				model:PivotTo(CFrame.lookAt(p + Vector3.new(0, 3, 0), p + Vector3.new(0, 3, 0) + flatLook.Unit))
			end
			if v.permanent or v.onTaken or v.seat.Occupant or model:GetAttribute("Driven") then
				continue
			end
			if os.clock() - v.lastUsed > 60 and nearestPlayerDistance(v.chassis.Position) > 300 then
				model:Destroy()
			end
		end
	end
end

function Vehicles.start(city)
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = city.Folder

	-- Parked cars along the curbs, of every kind
	local spots = table.clone(city.CarSpots)
	for i = 1, math.min(Config.Car.Count, #spots) do
		local spot = table.remove(spots, rng:NextInteger(1, #spots)) :: CFrame
		local kind = VehicleTypes.Order[(i - 1) % #VehicleTypes.Order + 1]
		Vehicles.spawn(kind, spot, { permanent = true })
	end

	-- A sports car right next to where players appear, so there is always one close by
	local spawnPos = city.Spawn.Position
	local nearSpot = spots[1]
	local best = math.huge
	for _, spot in spots do
		local d = (spot.Position - spawnPos).Magnitude
		if d < best then
			best = d
			nearSpot = spot
		end
	end
	if nearSpot then
		Vehicles.spawn("Sports", nearSpot, { color = Color3.fromRGB(255, 90, 160), permanent = true })
	end

	-- F: get out. The server lifts you out of the seat, which always works
	-- (a jump from your own computer can be ignored, see Seats)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local exitRemote = Instance.new("RemoteEvent")
	exitRemote.Name = "ExitVehicle"
	exitRemote.Parent = remotes
	exitRemote.OnServerEvent:Connect(function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or not humanoid.SeatPart then
			return
		end
		if player:GetAttribute("Arrested") then
			return
		end
		Seats.eject(humanoid)
	end)

	watchForCrashes(city)
	task.spawn(tidyLoop)
end

return Vehicles
