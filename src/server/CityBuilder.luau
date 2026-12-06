-- Builds the whole city out of parts when the game starts, so nothing
-- has to be placed by hand in Studio. The same Seed always gives the
-- same city.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CityGrid = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("CityGrid"))

local World = script.Parent.World
local Kit = require(World.Kit)
local Shell = require(World.Shell)
local BuildingTypes = require(World.BuildingTypes)
local CityLayout = require(World.CityLayout)
local Street = require(World.StreetDetail)
local Doors = require(World.Doors)
local Furniture = require(World.Furniture)

local CityBuilder = {}

local ROAD_TOP = 0.2 -- height of the road surface
local PROP_RESPAWN_TIME = 25

local COLORS = {
	Grass = Color3.fromRGB(88, 140, 72),
	Asphalt = Color3.fromRGB(45, 45, 50),
	Sidewalk = Color3.fromRGB(170, 168, 160),
	Curb = Color3.fromRGB(205, 203, 195),
	Marking = Color3.fromRGB(240, 200, 60),
	Crosswalk = Color3.fromRGB(235, 235, 235),
}


local props = {} -- prop model -> { pivot, broken }
local propsFolder: Folder

local function makePart(parent: Instance, properties: { [string]: any }): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in properties do
		(part :: any)[key] = value
	end
	part.Parent = parent
	return part
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- Layout maths -------------------------------------------------------------

local n = Config.City.BlocksPerSide
local B = Config.City.BlockSize
local R = Config.City.RoadWidth
local SW = Config.City.SidewalkWidth
local SPAN = n * B + (n + 1) * R
local HALF = SPAN / 2

local function roadCenter(k: number): number
	return -HALF + R / 2 + k * (B + R)
end

local function blockCenter(j: number): number
	return -HALF + R + B / 2 + j * (B + R)
end

-- Clean up the default template --------------------------------------------

local function clearTemplate()
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	for _, item in Workspace:GetDescendants() do
		if item:IsA("SpawnLocation") then
			item:Destroy()
		end
	end
	local old = Workspace:FindFirstChild("City")
	if old then
		old:Destroy()
	end
end

local function setupLighting()
	Lighting.ClockTime = Config.Time.StartHour -- DayNight moves it from here
	Lighting.Brightness = 2.5
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 140, 150)
	-- the light indoors, away from windows and lamps
	Lighting.Ambient = Color3.fromRGB(95, 95, 105)
	Lighting.EnvironmentDiffuseScale = 1
	Lighting.EnvironmentSpecularScale = 1
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Haze = 1
		atmosphere.Color = Color3.fromRGB(220, 200, 180)
		atmosphere.Parent = Lighting
	end
	-- a soft glow on neon signs and a touch more colour
	if not Lighting:FindFirstChild("CityBloom") then
		local bloom = Instance.new("BloomEffect")
		bloom.Name = "CityBloom"
		bloom.Intensity = 0.5
		bloom.Size = 24
		bloom.Threshold = 1.4
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChild("CityColor") then
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Name = "CityColor"
		grade.Saturation = 0.08
		grade.Contrast = 0.05
		grade.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("SunRaysEffect") then
		local rays = Instance.new("SunRaysEffect")
		rays.Intensity = 0.05
		rays.Spread = 0.6
		rays.Parent = Lighting
	end
end

-- Ground and roads ----------------------------------------------------------

local function buildGround(city: Folder)
	local size = SPAN + 240
	makePart(city, {
		Name = "Ground",
		Size = Vector3.new(size, 2, size),
		Position = Vector3.new(0, -1, 0),
		Color = COLORS.Grass,
		Material = Enum.Material.Grass,
	})

	-- With the open world on, the land carries on past the grass and the
	-- island has its own edge out at sea
	if Config.World and Config.World.Enabled then
		return
	end

	-- Invisible walls at the edge of the map so cars cannot fall off
	local walls = Instance.new("Folder")
	walls.Name = "EdgeWalls"
	walls.Parent = city
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local alongX = side.Z ~= 0
		makePart(walls, {
			Name = "Wall",
			Size = alongX and Vector3.new(size, 60, 2) or Vector3.new(2, 60, size),
			Position = side * (size / 2) + Vector3.new(0, 30, 0),
			Transparency = 1,
		})
	end
end

local function addDashes(parent: Instance, center: Vector3, alongX: boolean, length: number)
	local dash, gap = 6, 6
	local count = math.floor(length / (dash + gap))
	local start = -((count - 1) * (dash + gap)) / 2
	for i = 0, count - 1 do
		local offset = start + i * (dash + gap)
		local pos = center + (alongX and Vector3.new(offset, 0, 0) or Vector3.new(0, 0, offset))
		makePart(parent, {
			Name = "LaneDash",
			Size = alongX and Vector3.new(dash, 0.1, 0.6) or Vector3.new(0.6, 0.1, dash),
			Position = Vector3.new(pos.X, ROAD_TOP - 0.03, pos.Z),
			Color = COLORS.Marking,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
		})
	end
end

local function addLine(parent: Instance, center: Vector3, alongX: boolean, length: number, color: Color3)
	makePart(parent, {
		Name = "Line",
		Size = alongX and Vector3.new(length, 0.1, 0.45) or Vector3.new(0.45, 0.1, length),
		Position = Vector3.new(center.X, ROAD_TOP - 0.03, center.Z),
		Color = color,
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
		CanQuery = false,
	})
end

local function addCrosswalk(parent: Instance, center: Vector3, alongX: boolean)
	-- stripes run across the road, so they are spread along the road's width
	local stripes = math.max(7, math.floor(R / 5))
	local spacing = R / (stripes + 1)
	for i = 1, stripes do
		local offset = -R / 2 + i * spacing
		local pos = center + (alongX and Vector3.new(0, 0, offset) or Vector3.new(offset, 0, 0))
		makePart(parent, {
			Name = "Crosswalk",
			Size = alongX and Vector3.new(6, 0.1, 2) or Vector3.new(2, 0.1, 6),
			Position = Vector3.new(pos.X, ROAD_TOP - 0.03, pos.Z),
			Color = COLORS.Crosswalk,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
		})
	end
end

local function buildRoads(city: Folder)
	local roads = Instance.new("Folder")
	roads.Name = "Roads"
	roads.Parent = city

	for k = 0, n do
		local c = roadCenter(k)
		-- East-west road, full length
		makePart(roads, {
			Name = "Road",
			Size = Vector3.new(SPAN, 0.4, R),
			Position = Vector3.new(0, ROAD_TOP - 0.2, c),
			Color = COLORS.Asphalt,
			Material = Enum.Material.Asphalt,
		})
		for j = 0, n - 1 do
			local b = blockCenter(j)
			-- North-south road pieces between the east-west roads
			makePart(roads, {
				Name = "Road",
				Size = Vector3.new(R, 0.4, B),
				Position = Vector3.new(c, ROAD_TOP - 0.2, b),
				Color = COLORS.Asphalt,
				Material = Enum.Material.Asphalt,
			})
			-- double yellow line down the middle, dashed white lines between lanes
			for _, off in { -0.5, 0.5 } do
				addLine(roads, Vector3.new(b, 0, c + off), true, B - 16, COLORS.Marking)
				addLine(roads, Vector3.new(c + off, 0, b), false, B - 16, COLORS.Marking)
			end
			for _, lane in { -R / 4, R / 4 } do
				addDashes(roads, Vector3.new(b, 0, c + lane), true, B - 16)
				addDashes(roads, Vector3.new(c + lane, 0, b), false, B - 16)
			end
			-- white edge lines along both sides of each stretch of road
			for _, side in { -1, 1 } do
				makePart(roads, {
					Name = "EdgeLine",
					Size = Vector3.new(B - 16, 0.1, 0.5),
					Position = Vector3.new(b, ROAD_TOP - 0.03, c + side * (R / 2 - 2)),
					Color = COLORS.Crosswalk,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					CanQuery = false,
				})
				makePart(roads, {
					Name = "EdgeLine",
					Size = Vector3.new(0.5, 0.1, B - 16),
					Position = Vector3.new(c + side * (R / 2 - 2), ROAD_TOP - 0.03, b),
					Color = COLORS.Crosswalk,
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					CanQuery = false,
				})
			end
			-- a manhole cover in each stretch
			local manhole = makePart(roads, {
				Name = "Manhole",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.1, 3, 3),
				Color = Color3.fromRGB(70, 70, 72),
				Material = Enum.Material.DiamondPlate,
				CanCollide = false,
				CanQuery = false,
			})
			manhole.CFrame = CFrame.new(b + 20, ROAD_TOP - 0.02, c - R / 4) * CFrame.Angles(0, 0, math.rad(90))
			addCrosswalk(roads, Vector3.new(b - B / 2 + 4, 0, c), true)
			addCrosswalk(roads, Vector3.new(b + B / 2 - 4, 0, c), true)
			addCrosswalk(roads, Vector3.new(c, 0, b - B / 2 + 4), false)
			addCrosswalk(roads, Vector3.new(c, 0, b + B / 2 - 4), false)
		end
	end
end

-- White stop lines where each lane of traffic waits for the lights. Traffic
-- keeps right, so the line covers the right-hand half of each approach.
local function buildStopLines(city: Folder)
	local lines = Instance.new("Folder")
	lines.Name = "StopLines"
	lines.Parent = city
	for a = 0, n do
		for b = 0, n do
			local node = Vector3.new(roadCenter(a), 0, roadCenter(b))
			for dir = 1, 4 do
				local d = CityGrid.Dirs[dir]
				local step = CityGrid.Steps[dir]
				-- only where a road actually arrives from that side
				if CityGrid.inRange(a - step[1], b - step[2]) then
					local right = CityGrid.right(d)
					local c = node - d * CityGrid.StopLine + right * (R / 4)
					local across = R / 2 - 2.5
					makePart(lines, {
						Name = "StopLine",
						Size = if d.X ~= 0 then Vector3.new(1.4, 0.1, across) else Vector3.new(across, 0.1, 1.4),
						-- a hair higher than the other paint so nothing flickers
						Position = Vector3.new(c.X, ROAD_TOP - 0.025, c.Z),
						Color = COLORS.Crosswalk,
						Material = Enum.Material.SmoothPlastic,
						CanCollide = false,
						CanQuery = false,
					})
				end
			end
		end
	end
end

-- Street props (break when a car hits them) ----------------------------------

local function registerProp(model: Model)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Prop"
		end
	end
	model.Parent = propsFolder
	props[model] = { pivot = model:GetPivot(), broken = false }
end

local function buildLamp(position: Vector3, facing: Vector3)
	local model = Instance.new("Model")
	model.Name = "StreetLamp"
	local pole = makePart(model, {
		Name = "Pole",
		Size = Vector3.new(0.9, 24, 0.9),
		Position = position + Vector3.new(0, 12, 0),
		Color = Color3.fromRGB(60, 60, 65),
		Material = Enum.Material.Metal,
	})
	local arm = makePart(model, {
		Name = "Arm",
		Size = Vector3.new(0.5, 0.5, 8),
		CFrame = CFrame.lookAt(position + Vector3.new(0, 23.6, 0) + facing * 4, position + Vector3.new(0, 23.6, 0) + facing * 8),
		Color = Color3.fromRGB(60, 60, 65),
		Material = Enum.Material.Metal,
		Anchored = false,
	})
	-- lamp head: a dark housing with the glowing lens underneath
	local housing = makePart(model, {
		Name = "Housing",
		Size = Vector3.new(2.1, 0.5, 3.6),
		CFrame = arm.CFrame * CFrame.new(0, -0.05, -3),
		Color = Color3.fromRGB(50, 50, 55),
		Material = Enum.Material.Metal,
		Anchored = false,
	})
	local lamp = makePart(model, {
		Name = "Lamp",
		Size = Vector3.new(1.7, 0.3, 3.1),
		CFrame = arm.CFrame * CFrame.new(0, -0.4, -3),
		Color = Color3.fromRGB(205, 205, 195),
		Material = Enum.Material.Glass,
		Anchored = false,
		CanCollide = false,
	})
	-- Off by day. Each player's screen switches them on at dusk
	-- (Client/DayNight), one street at a time.
	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Range = 26
	glow.Brightness = 0.6
	glow.Color = Color3.fromRGB(255, 205, 140)
	glow.Shadows = false
	glow.Enabled = false
	glow.Parent = lamp
	local pool = Instance.new("SpotLight")
	pool.Name = "Pool"
	pool.Face = Enum.NormalId.Bottom
	pool.Angle = 115
	pool.Range = 48
	pool.Brightness = 2.2
	pool.Color = Color3.fromRGB(255, 200, 135)
	pool.Shadows = false
	pool.Enabled = false
	pool.Parent = lamp
	lamp:AddTag("StreetLight")
	weld(pole, housing)
	weld(pole, arm)
	weld(pole, lamp)
	model.PrimaryPart = pole
	registerProp(model)
end

local function buildHydrant(position: Vector3)
	local model = Instance.new("Model")
	model.Name = "Hydrant"
	local body = makePart(model, {
		Name = "Body",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(2.2, 1.1, 1.1),
		CFrame = CFrame.new(position + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(200, 40, 40),
		Material = Enum.Material.Metal,
	})
	local cap = makePart(model, {
		Name = "Cap",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.1, 1.1, 1.1),
		Position = position + Vector3.new(0, 2.2, 0),
		Color = Color3.fromRGB(200, 40, 40),
		Material = Enum.Material.Metal,
		Anchored = false,
	})
	weld(body, cap)
	model.PrimaryPart = body
	registerProp(model)
end

function CityBuilder.getPropFromPart(part: BasePart): Model?
	local node: Instance? = part
	while node and node.Parent ~= propsFolder do
		node = node.Parent
	end
	if node and props[node :: Model] then
		return node :: Model
	end
	return nil
end

-- Knock a prop over. Returns true the first time it is hit.
function CityBuilder.breakProp(model: Model, push: Vector3): boolean
	local data = props[model]
	if not data or data.broken then
		return false
	end
	data.broken = true
	model:SetAttribute("Broken", true) -- its light goes out
	local primary = model.PrimaryPart :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Default"
		end
	end
	primary.Anchored = false
	pcall(function()
		primary:SetNetworkOwner(nil)
	end)
	local mass = primary.AssemblyMass
	primary:ApplyImpulse((push + Vector3.new(0, 20, 0)) * mass)
	primary:ApplyAngularImpulse(Vector3.new(push.Z, 0, -push.X) * mass * 0.5)

	task.delay(PROP_RESPAWN_TIME, function()
		if not model.Parent then
			return
		end
		primary.Anchored = true
		primary.AssemblyLinearVelocity = Vector3.zero
		primary.AssemblyAngularVelocity = Vector3.zero
		model:PivotTo(data.pivot)
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CollisionGroup = "Prop"
			end
		end
		data.broken = false
		model:SetAttribute("Broken", nil)
	end)
	return true
end

-- Buildings -------------------------------------------------------------------------------

local LOT = (B - 2 * SW) / 2 -- one corner lot (a quarter of a block's inside)
local SETBACK = 3 -- gap between the pavement and a building's front

-- Building sizes (in studs; a player is about 5.5 studs tall, so 1 stud is
-- roughly 33 cm). Normal shops are about 23 x 22 m, big ones 26 x 25 m.
local FOOTPRINTS = {
	normal = Vector2.new(LOT - 12, LOT - 16),
	large = Vector2.new(LOT - 6, LOT - 8),
}

-- Where a lot is, which way it faces, and how big its building is
local LOTS = {
	NW = { q = Vector2.new(-1, -1), front = -1 },
	NE = { q = Vector2.new(1, -1), front = -1 },
	SW = { q = Vector2.new(-1, 1), front = 1 },
	SE = { q = Vector2.new(1, 1), front = 1 },
	N = { q = Vector2.new(0, -1), front = -1, half = true },
	S = { q = Vector2.new(0, 1), front = 1, half = true },
}

local nameCounters: { [string]: number } = {}

-- Everything the minimap needs to draw: one entry per building, park or
-- car park (centre, size along X and Z, kind and name)
type Footprint = { x: number, z: number, w: number, d: number, kind: string, name: string }
local footprints: { Footprint } = {}

local function addFootprint(cf: CFrame, w: number, d: number, kind: string, name: string)
	-- lots only ever face north or south, so width is always along X
	local p = cf.Position
	table.insert(footprints, { x = p.X, z = p.Z, w = w, d = d, kind = kind, name = name })
end

local function nextName(kind: string, spec, roadName: string?): string
	local count = (nameCounters[kind] or 0) + 1
	nameCounters[kind] = count
	local names = spec.names or { spec.label }
	if count <= #names then
		return names[count]
	end
	if kind == "Apartments" and roadName then
		return string.format("%d %s", 100 + count * 12, roadName)
	end
	return names[(count - 1) % #names + 1]
end

local function buildLot(block: Instance, rng: Random, center: Vector3, lot, district: string, roads)
	local where = LOTS[lot.at]
	if not where then
		warn("[City] unknown lot position " .. tostring(lot.at))
		return
	end
	local pos = center + Vector3.new(where.q.X * LOT / 2, ROAD_TOP, where.q.Y * LOT / 2)
	local lotW = if where.half then 2 * LOT else LOT
	local cf = CFrame.lookAt(pos, pos + Vector3.new(0, 0, where.front))
	local roadName = if where.front < 0 then roads.northRoad else roads.southRoad
	local lotBuilder = Kit.builder(block, cf)

	if lot.kind == "Park" then
		Street.park(lotBuilder, lotW - 6, LOT - 6, rng)
		addFootprint(cf, lotW - 6, LOT - 6, "Park", "Park")
		return
	elseif lot.kind == "Parking" then
		Street.parking(lotBuilder, lotW - 6, LOT - 6, rng)
		addFootprint(cf, lotW - 6, LOT - 6, "Parking", "Parking")
		return
	end

	local spec = BuildingTypes[lot.kind]
	if not spec then
		warn("[City] unknown building kind " .. tostring(lot.kind))
		return
	end
	local name = lot.name or nextName(lot.kind, spec, roadName)
	if spec.size == "half" and not where.half then
		warn("[City] " .. lot.kind .. " needs half a block (use N or S)")
	end

	-- how big the building is
	local size = FOOTPRINTS[spec.footprint or "normal"] or FOOTPRINTS.normal
	local bW, bD = size.X, size.Y
	if where.half then
		bW = 2 * LOT - 8
	end
	if spec.shell then
		-- small shop at the back of the lot, with a forecourt in front
		bW, bD = spec.shell.X, spec.shell.Y
		local yard = LOT - bD - SETBACK
		lotBuilder:box(0, 0, -LOT / 2 + yard / 2, lotW - 2, 0.06, yard + 2, Color3.fromRGB(70, 70, 75), Enum.Material.Asphalt)
		local bCF = cf * CFrame.new(0, 0, LOT / 2 - SETBACK - bD / 2)
		Shell.build(block, bCF, bW, bD, spec, rng, name, district)
		addFootprint(bCF, bW, bD, lot.kind, name)
		return
	end
	-- the front lines up with the street; the space behind is a service alley
	local bCF = cf * CFrame.new(0, 0, -LOT / 2 + SETBACK + bD / 2)
	Shell.build(block, bCF, bW, bD, spec, rng, name, district)
	addFootprint(bCF, bW, bD, lot.kind, name)
	local backZ = -LOT / 2 + SETBACK + bD
	if LOT - SETBACK - bD > 6 then
		local alley = Kit.builder(block, cf)
		local dx = if where.half then -bW / 4 else bW / 4
		alley:box(dx, 0, backZ + 2.2, 7, 4.2, 3.6, Color3.fromRGB(40, 90, 60), Enum.Material.Metal)
		alley:box(dx, 4.2, backZ + 2.2, 7.2, 0.3, 3.8, Color3.fromRGB(30, 70, 45), Enum.Material.Metal)
	end
end

local function buildTree(parent: Instance, rng: Random, position: Vector3)
	local trunkHeight = rng:NextNumber(12, 20)
	makePart(parent, {
		Name = "Trunk",
		Size = Vector3.new(2.2, trunkHeight, 2.2),
		Position = position + Vector3.new(0, trunkHeight / 2, 0),
		Color = Color3.fromRGB(105, 75, 50),
		Material = Enum.Material.Wood,
	})
	local leaves = rng:NextNumber(16, 24)
	makePart(parent, {
		Name = "Leaves",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(leaves, leaves, leaves),
		Position = position + Vector3.new(0, trunkHeight + leaves / 3, 0),
		Color = Color3.fromRGB(70 + rng:NextInteger(0, 30), 130 + rng:NextInteger(0, 30), 60),
		Material = Enum.Material.Grass,
	})
end

local function buildPlaza(parent: Instance, rng: Random, center: Vector3): SpawnLocation
	local inner = B - 2 * SW - 10
	makePart(parent, {
		Name = "PlazaGrass",
		Size = Vector3.new(inner, 0.4, inner),
		Position = center + Vector3.new(0, ROAD_TOP - 0.15, 0),
		Color = COLORS.Grass,
		Material = Enum.Material.Grass,
	})
	local b = Kit.builder(parent, CFrame.new(center + Vector3.new(0, ROAD_TOP + 0.05, 0)))
	local k = inner / 90 -- the plaza was first laid out 90 studs across
	-- paving: a ring around the fountain and paths to each side
	b:cyl(0, 0, 0, 0.1, 40 * k, Color3.fromRGB(215, 205, 185), Enum.Material.Pavement, { collide = false })
	b:box(0, 0, 0, 12, 0.08, inner, Color3.fromRGB(215, 205, 185), Enum.Material.Pavement, { collide = false })
	b:box(0, 0, 0, inner, 0.06, 12, Color3.fromRGB(215, 205, 185), Enum.Material.Pavement, { collide = false })
	-- fountain
	b:cyl(0, 0, 0, 2.4, 22 * k, Color3.fromRGB(200, 200, 205), Enum.Material.Marble)
	b:cyl(0, 2.4, 0, 0.3, 22 * k - 3, Color3.fromRGB(80, 160, 220), Enum.Material.Glass, { transparency = 0.3, collide = false })
	b:cyl(0, 0, 0, 6, 4, Color3.fromRGB(200, 200, 205), Enum.Material.Marble)
	b:cyl(0, 6, 0, 0.6, 11, Color3.fromRGB(200, 200, 205), Enum.Material.Marble)
	b:cyl(0, 6.6, 0, 0.2, 10, Color3.fromRGB(80, 160, 220), Enum.Material.Glass, { transparency = 0.3, collide = false })
	b:cyl(0, 6.6, 0, 4, 1.4, Color3.fromRGB(200, 200, 205), Enum.Material.Marble)
	local spray = b:ball(0, 11, 0, 2.2, Color3.fromRGB(200, 235, 255), Enum.Material.Neon, { collide = false, transparency = 0.3 })
	spray.Name = "FountainSpray"
	-- palm trees, flower beds and benches around the paths
	for _, q in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
		local qx, qz = q[1], q[2]
		local px, pz = qx * 30 * k, qz * 30 * k
		Street.palm(b, px, pz, rng)
		b:box(px, 0, pz, 12, 0.8, 12, Color3.fromRGB(120, 90, 60), Enum.Material.Brick)
		for i = 1, 8 do
			local a = math.rad(i * 45)
			b:ball(px + math.cos(a) * 4.4, 1.1, pz + math.sin(a) * 4.4, 1.4, Kit.pick(rng, {
				Color3.fromRGB(240, 70, 110),
				Color3.fromRGB(250, 200, 60),
				Color3.fromRGB(250, 250, 250),
				Color3.fromRGB(180, 90, 220),
			}), Enum.Material.Plastic, { collide = false })
		end
		Street.bin(b, qx * 10, qz * 24 * k)
	end
	local r = 11 * k + 5
	for _, spot in { { 0, -r, 180 }, { 0, r, 0 }, { -r, 0, -90 }, { r, 0, 90 } } do
		local x, z, r = spot[1], spot[2], spot[3]
		-- benches either side of each path, facing the fountain
		local c = b:at(x, 0, z, r)
		Furniture.bench(c, -9, 0, 0, 7)
		Furniture.bench(c, 9, 0, 0, 7)
	end
	-- welcome sign
	local s = b:at(0, 0, inner * 0.42, 0)
	s:box(0, 0, 0, 30, 1.2, 3, Color3.fromRGB(235, 230, 215), Enum.Material.Limestone)
	s:box(0, 1.2, 0.4, 28, 4.5, 1, Color3.fromRGB(235, 230, 215), Enum.Material.Limestone)
	s:sign(0, 1.5, -0.15, 27, 4, "WELCOME TO " .. string.upper(Config.City.Name), {
		fg = Color3.fromRGB(30, 110, 130),
		font = Enum.Font.GothamBlack,
		pps = 30,
	})
	s:sign(0, 1.5, 0.95, 27, 4, "WELCOME TO " .. string.upper(Config.City.Name), {
		fg = Color3.fromRGB(30, 110, 130),
		font = Enum.Font.GothamBlack,
		pps = 30,
		rot = 180,
	})

	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "CitySpawn"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = center + Vector3.new(0, ROAD_TOP + 0.3, 24 * k)
	spawn.Color = Color3.fromRGB(240, 200, 60)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = parent
	return spawn
end

local function roadNames(i: number, j: number)
	local ew, ns = CityLayout.EastWestRoads, CityLayout.NorthSouthRoads
	local function name(list, k)
		return list[(k % #list) + 1]
	end
	return {
		northRoad = name(ew, j),
		southRoad = name(ew, j + 1),
		westRoad = name(ns, i),
		eastRoad = name(ns, i + 1),
	}
end

local function buildBlock(parent: Instance, rng: Random, center: Vector3, i: number, j: number): (SpawnLocation?, string)
	local plan = CityLayout.block(n, i, j, rng)
	local isPlaza = plan.plaza == true
	local block = Instance.new("Model")
	block.Name = if isPlaza then "Plaza" else "Block_" .. (i + 1) .. "_" .. (j + 1)
	block:SetAttribute("District", plan.district)
	block.Parent = parent

	makePart(block, {
		Name = "Sidewalk",
		Size = Vector3.new(B, 0.4, B),
		Position = center + Vector3.new(0, ROAD_TOP - 0.2, 0),
		Color = COLORS.Sidewalk,
		Material = Enum.Material.Concrete,
	})
	-- Curb strips (just for looks; cars drive straight over them)
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local alongX = side.Z ~= 0
		makePart(block, {
			Name = "Curb",
			Size = alongX and Vector3.new(B, 0.4, 1) or Vector3.new(1, 0.4, B),
			Position = center + side * (B / 2 - 0.5) + Vector3.new(0, ROAD_TOP - 0.15, 0),
			Color = COLORS.Curb,
			Material = Enum.Material.Concrete,
			CanCollide = false,
			CanQuery = false,
		})
	end

	-- Street lamps at corners and mid-sides, hydrants on two sides
	local edge = B / 2 - 2
	for _, offset in {
		Vector3.new(edge, 0, edge),
		Vector3.new(-edge, 0, edge),
		Vector3.new(edge, 0, -edge),
		Vector3.new(-edge, 0, -edge),
		Vector3.new(0, 0, edge),
		Vector3.new(0, 0, -edge),
		Vector3.new(edge, 0, 0),
		Vector3.new(-edge, 0, 0),
		Vector3.new(edge / 2, 0, edge),
		Vector3.new(-edge / 2, 0, edge),
		Vector3.new(edge / 2, 0, -edge),
		Vector3.new(-edge / 2, 0, -edge),
		Vector3.new(edge, 0, edge / 2),
		Vector3.new(edge, 0, -edge / 2),
		Vector3.new(-edge, 0, edge / 2),
		Vector3.new(-edge, 0, -edge / 2),
	} do
		-- point the lamp arm toward the nearest road
		local facing = math.abs(offset.X) >= math.abs(offset.Z) and Vector3.new(math.sign(offset.X), 0, 0)
			or Vector3.new(0, 0, math.sign(offset.Z))
		buildLamp(center + offset + Vector3.new(0, ROAD_TOP, 0), facing)
	end
	buildHydrant(center + Vector3.new(edge, ROAD_TOP, 25))
	buildHydrant(center + Vector3.new(-edge, ROAD_TOP, -25))

	-- Benches, palms, bins, bus stops, traffic lights, street names
	local roads = roadNames(i, j)
	local streetInfo = table.clone(roads)
	streetInfo.seed = i * 7 + j * 3
	streetInfo.i = i
	streetInfo.j = j
	streetInfo.busStop = not isPlaza
	local ok, err = pcall(Street.decorateBlock, Kit.builder(block, CFrame.new(center + Vector3.new(0, ROAD_TOP, 0))), B / 2, rng, streetInfo)
	if not ok then
		warn("[City] street detail failed: " .. tostring(err))
	end

	if isPlaza then
		local inner = B - 2 * SW - 10
		addFootprint(CFrame.new(center), inner, inner, "Plaza", "Central Plaza")
		return buildPlaza(block, rng, center), plan.district
	end

	for _, lot in plan.lots do
		local built, problem = pcall(buildLot, block, rng, center, lot, plan.district, roads)
		if not built then
			warn("[City] could not build " .. tostring(lot.kind) .. ": " .. tostring(problem))
		end
	end
	return nil, plan.district
end

-- Invisible boxes that tell the location display which district you are in
local function addDistrictZone(folder: Folder, center: Vector3, district: string)
	local info = CityLayout.Districts[district]
	local zone = Instance.new("Part")
	zone.Name = "DistrictZone"
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone.Transparency = 1
	zone.Size = Vector3.new(B + R, 200, B + R)
	zone.Position = center + Vector3.new(0, 90, 0)
	zone:SetAttribute("District", district)
	if info then
		zone:SetAttribute("Blurb", info.Blurb)
		zone:SetAttribute("Color", info.Color)
	end
	zone.Parent = folder
end

-- Public ------------------------------------------------------------------------

export type CityInfo = {
	Folder: Folder,
	Footprints: { Footprint },
	Blocks: { { x: number, z: number, district: string } },
	Spawn: SpawnLocation,
	CarSpots: { CFrame },
	WalkRoutes: { { Vector3 } },
	PedestrianFolder: Folder,
}

function CityBuilder.build(): CityInfo
	clearTemplate()
	setupLighting()

	local rng = Random.new(Config.City.Seed)
	local city = Instance.new("Folder")
	city.Name = "City"
	city:SetAttribute("CityName", Config.City.Name)

	propsFolder = Instance.new("Folder")
	propsFolder.Name = "StreetProps"
	propsFolder.Parent = city

	local pedestrianFolder = Instance.new("Folder")
	pedestrianFolder.Name = "Pedestrians"
	pedestrianFolder.Parent = city

	local districtFolder = Instance.new("Folder")
	districtFolder.Name = "Districts"
	districtFolder.Parent = city

	buildGround(city)
	buildRoads(city)
	buildStopLines(city)
	-- put the ground in the world straight away so nobody falls while
	-- the rest of the city is being built
	city.Parent = Workspace

	local blocks = Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = city

	local spawn: SpawnLocation? = nil
	local walkRoutes = {}
	local blockList = {}
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local center = Vector3.new(blockCenter(i), 0, blockCenter(j))
			local s, district = buildBlock(blocks, rng, center, i, j)
			if s then
				spawn = s
			end
			addDistrictZone(districtFolder, center, district)
			table.insert(blockList, { x = center.X, z = center.Z, district = district })
			-- A loop around the sidewalk of this block for people to walk
			local e = B / 2 - SW / 2
			local y = ROAD_TOP + 3
			table.insert(walkRoutes, {
				center + Vector3.new(-e, y, -e),
				center + Vector3.new(0, y, -e),
				center + Vector3.new(e, y, -e),
				center + Vector3.new(e, y, 0),
				center + Vector3.new(e, y, e),
				center + Vector3.new(0, y, e),
				center + Vector3.new(-e, y, e),
				center + Vector3.new(-e, y, 0),
			})
			-- let the server breathe while the city is being built
			task.wait()
		end
	end

	-- Trees and palms on the grass around the city
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	trees.Parent = city
	local treeBuilder = Kit.builder(trees, CFrame.new())
	local limit = HALF + 110
	local planted = 0
	while planted < Config.City.TreeCount do
		local pos = Vector3.new(rng:NextNumber(-limit, limit), 0, rng:NextNumber(-limit, limit))
		-- only on the grass ring outside the outer roads
		if math.max(math.abs(pos.X), math.abs(pos.Z)) > HALF + 8 then
			if rng:NextNumber() < 0.5 then
				Street.palm(treeBuilder, pos.X, pos.Z, rng)
			else
				buildTree(trees, rng, pos)
			end
			planted += 1
		end
	end

	-- Parking spots: right-hand lane of every east-west road segment
	local carSpots = {}
	for k = 0, n do
		for j = 0, n - 1 do
			local x = blockCenter(j)
			local z = roadCenter(k)
			-- parked along the curb, facing the way traffic goes
			for _, dx in { -B / 4, B / 4 } do
				local east = Vector3.new(x + dx - 10, ROAD_TOP, z + R / 2 - 6)
				local west = Vector3.new(x + dx + 10, ROAD_TOP, z - R / 2 + 6)
				table.insert(carSpots, CFrame.lookAt(east, east + Vector3.xAxis))
				table.insert(carSpots, CFrame.lookAt(west, west - Vector3.xAxis))
			end
		end
	end

	Doors.start()

	return {
		Folder = city,
		Footprints = footprints,
		Blocks = blockList,
		Spawn = spawn :: SpawnLocation,
		CarSpots = carSpots,
		WalkRoutes = walkRoutes,
		PedestrianFolder = pedestrianFolder,
	}
end

return CityBuilder
