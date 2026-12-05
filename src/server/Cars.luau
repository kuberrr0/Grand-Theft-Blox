-- Builds the cars, lets players get in (E) and out (F or Space),
-- and notices when a speeding car hits people or street props.
--
-- How driving works: each car has two "movers" on its chassis
-- (DriveVelocity and DriveTurn). When you sit in the driver's seat the
-- server hands that car's physics to your computer, and the
-- CarController script on your side sets those movers from your keys.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Wanted = require(script.Parent.Wanted)
local Pedestrians = require(script.Parent.Pedestrians)
local CityBuilder = require(script.Parent.CityBuilder)

local Cars = {}

local CAR_COLORS = {
	Color3.fromRGB(220, 50, 50),
	Color3.fromRGB(40, 110, 220),
	Color3.fromRGB(250, 200, 40),
	Color3.fromRGB(30, 30, 35),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(60, 170, 110),
	Color3.fromRGB(240, 130, 40),
	Color3.fromRGB(150, 80, 200),
}

type CarData = {
	model: Model,
	chassis: BasePart,
	seat: VehicleSeat,
	prompt: ProximityPrompt,
}

local cars: { [Model]: CarData } = {}
local carsFolder: Folder

local function addPart(model: Model, base: CFrame, properties: { [string]: any }, className: string?): BasePart
	local part = Instance.new(className or "Part") :: BasePart
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.SmoothPlastic
	local offset = properties.Offset or CFrame.new()
	properties.Offset = nil
	for key, value in properties do
		(part :: any)[key] = value
	end
	part.CFrame = base * offset
	part.Parent = model
	return part
end

-- Car layout (in studs, relative to a point on the road under the car's
-- middle). The car faces -Z, which is "forward" in Roblox.
local function buildCar(spot: CFrame, color: Color3): CarData
	local model = Instance.new("Model")
	model.Name = "Car"

	local chassis = addPart(model, spot, {
		Name = "Chassis",
		Size = Vector3.new(7, 1.1, 14),
		Offset = CFrame.new(0, 0.6, 0),
		Transparency = 1,
		-- No friction: the movers do all the driving
		CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1),
	})
	chassis.RootPriority = 100

	local visuals: { BasePart } = {}
	local function visual(properties)
		local part = addPart(model, spot, properties)
		part.Massless = true
		table.insert(visuals, part)
		return part
	end

	visual({ Name = "Body", Size = Vector3.new(7, 1.8, 14), Offset = CFrame.new(0, 2, 0), Color = color })
	visual({
		Name = "Cabin",
		Size = Vector3.new(6.4, 3, 6.5),
		Offset = CFrame.new(0, 4.4, 1),
		Color = Color3.fromRGB(150, 200, 230),
		Material = Enum.Material.Glass,
		Transparency = 0.45,
		CanCollide = false,
	})
	visual({ Name = "Roof", Size = Vector3.new(6.6, 0.3, 6.7), Offset = CFrame.new(0, 6.05, 1), Color = color })
	visual({
		Name = "FrontBumper",
		Size = Vector3.new(7.2, 0.8, 0.6),
		Offset = CFrame.new(0, 1.4, -7.1),
		Color = Color3.fromRGB(40, 40, 40),
	})
	visual({
		Name = "RearBumper",
		Size = Vector3.new(7.2, 0.8, 0.6),
		Offset = CFrame.new(0, 1.4, 7.1),
		Color = Color3.fromRGB(40, 40, 40),
	})
	for _, x in { -2.4, 2.4 } do
		visual({
			Name = "Headlight",
			Size = Vector3.new(1.4, 0.6, 0.2),
			Offset = CFrame.new(x, 2.3, -7.05),
			Color = Color3.fromRGB(255, 250, 220),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		visual({
			Name = "Taillight",
			Size = Vector3.new(1.4, 0.6, 0.2),
			Offset = CFrame.new(x, 2.3, 7.05),
			Color = Color3.fromRGB(220, 30, 30),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
	end
	for _, x in { -3.4, 3.4 } do
		for _, z in { -4.6, 4.6 } do
			visual({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.2, 2.8, 2.8),
				Offset = CFrame.new(x, 1.4, z),
				Color = Color3.fromRGB(25, 25, 25),
				CanCollide = false,
			})
		end
	end

	local seat = addPart(model, spot, {
		Name = "DriverSeat",
		Size = Vector3.new(2, 0.6, 2),
		Offset = CFrame.new(0, 2.6, 1.6),
		Transparency = 1,
		CanCollide = false,
		HeadsUpDisplay = false,
	}, "VehicleSeat") :: VehicleSeat
	seat.Massless = true
	seat:SetAttribute("IsCar", true)

	-- Glue everything to the chassis
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part ~= chassis then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = part
			weld.Parent = part
		end
	end

	-- The movers
	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = chassis

	local mass = chassis:GetMass()
	local drive = Instance.new("LinearVelocity")
	drive.Name = "DriveVelocity"
	drive.Attachment0 = center
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis = Vector3.xAxis
	drive.SecondaryTangentAxis = Vector3.zAxis
	drive.PlaneVelocity = Vector2.zero
	drive.MaxForce = mass * 400
	drive.Parent = chassis

	-- Also keeps the car from tipping over
	local turn = Instance.new("AngularVelocity")
	turn.Name = "DriveTurn"
	turn.Attachment0 = center
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.AngularVelocity = Vector3.zero
	turn.MaxTorque = mass * 20000
	turn.Parent = chassis

	-- "Press E to drive"
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "PromptPoint"
	promptPoint.Position = Vector3.new(-3.8, 2, 1)
	promptPoint.Parent = chassis
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Drive"
	prompt.ObjectText = "Car"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPoint

	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Car"
		end
	end

	model.PrimaryPart = chassis
	model.Parent = carsFolder
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end

	return {
		model = model,
		chassis = chassis,
		seat = seat,
		prompt = prompt,
	}
end

local function hookUpSeat(data: CarData)
	local lastDriver: Humanoid? = nil

	data.prompt.Triggered:Connect(function(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and not data.seat.Occupant and not humanoid.SeatPart then
			data.seat:Sit(humanoid)
		end
	end)

	data.seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local humanoid = data.seat.Occupant
		if humanoid then
			lastDriver = humanoid
			data.prompt.Enabled = false
			local player = Players:GetPlayerFromCharacter(humanoid.Parent)
			if player then
				pcall(function()
					data.chassis:SetNetworkOwner(player)
				end)
			end
		else
			data.prompt.Enabled = true
			pcall(function()
				data.chassis:SetNetworkOwner(nil)
			end)
			-- Put the driver down next to the driver's door
			local previous = lastDriver
			lastDriver = nil
			if previous and previous.Parent then
				local root = previous.Parent:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					task.defer(function()
						root.CFrame = data.chassis.CFrame * CFrame.new(-6, 3, 0)
					end)
				end
			end
		end
	end)
end

-- Check every frame whether a speeding car is plowing into something
local function watchForCrashes(city)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { city.PedestrianFolder, city.Folder:WaitForChild("StreetProps") }

	RunService.Heartbeat:Connect(function()
		for _, data in cars do
			local humanoid = data.seat.Occupant
			if not humanoid then
				continue
			end
			local player = Players:GetPlayerFromCharacter(humanoid.Parent)
			local velocity = data.chassis.AssemblyLinearVelocity
			local flat = Vector3.new(velocity.X, 0, velocity.Z)
			if flat.Magnitude < Config.Wanted.HitSpeed then
				continue
			end
			-- A box a little bigger than the car
			local hits = Workspace:GetPartBoundsInBox(
				data.chassis.CFrame * CFrame.new(0, 2.5, 0),
				Vector3.new(9, 6, 18),
				params
			)
			local handled = {}
			for _, part in hits do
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
			end
		end
	end)
end

function Cars.start(city)
	carsFolder = Instance.new("Folder")
	carsFolder.Name = "Cars"
	carsFolder.Parent = city.Folder

	local rng = Random.new(Config.City.Seed + 2)
	local spots = table.clone(city.CarSpots)
	for i = 1, math.min(Config.Car.Count, #spots) do
		local spot = table.remove(spots, rng:NextInteger(1, #spots)) :: CFrame
		local data = buildCar(spot, CAR_COLORS[(i - 1) % #CAR_COLORS + 1])
		cars[data.model] = data
		hookUpSeat(data)
	end

	-- One car right next to where players appear, so there is always one close by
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
		local data = buildCar(nearSpot, Color3.fromRGB(255, 90, 160))
		cars[data.model] = data
		hookUpSeat(data)
	end

	watchForCrashes(city)
end

return Cars
