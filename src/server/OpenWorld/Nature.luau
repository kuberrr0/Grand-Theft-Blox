-- Trees, cacti, bushes, boulders and other wild things, planted only in
-- the forests, groves and patches drawn by hand in Shared/WorldDesign
-- (Design.Vegetation): tall pines in Timberline, cypress standing in the
-- bayou water, cacti in the desert, palms along the beaches, oaks around
-- the farms. Once baked into the place, each one is a plain model you can
-- move or delete in Studio.
--
-- Each 256-stud square is planted right after its terrain is made, so
-- every plant sits exactly on the ground (we look down at the real terrain
-- to find it). Plants in a square are grouped into one model so Roblox can
-- show far-away forests as a simple stand-in.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local WorldPaths = require(Shared:WaitForChild("WorldPaths"))

local Nature = {}

local rgb = Color3.fromRGB
local M = Enum.Material
local SEA = WorldMap.Sea

local folder: Folder
local afterTerrain: (number, number, number, () -> ()) -> ()
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Include
castParams.IgnoreWater = true

-- Making parts ----------------------------------------------------------------------------

local function make(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	if not collide then
		p.CanCollide = false
		p.CanQuery = false
	end
	p.Parent = parent
	return p
end

-- An upright cylinder: bottom centre at pos
local function trunk(
	parent: Instance,
	pos: Vector3,
	height: number,
	diameter: number,
	color: Color3,
	lean: CFrame?
): Part
	local base = CFrame.new(pos) * (lean or CFrame.identity)
	local p = make(
		parent,
		Vector3.new(height, diameter, diameter),
		base * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		M.Wood,
		true
	)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- A smooth egg shape (for leaves): centre at pos
local function blob(parent: Instance, pos: Vector3, size: Vector3, color: Color3, material: Enum.Material?): Part
	local p = make(parent, size, CFrame.new(pos), color, material or M.Grass, false)
	if size.X == size.Y and size.Y == size.Z then
		p.Shape = Enum.PartType.Ball
	else
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	return p
end

local function vary(rng: Random, c: Color3, amount: number): Color3
	local k = 1 + rng:NextNumber(-amount, amount)
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

-- The plants ------------------------------------------------------------------------------

local PINE_GREENS = { rgb(42, 84, 52), rgb(36, 74, 46), rgb(52, 92, 56), rgb(46, 80, 60) }

local function pine(parent: Instance, rng: Random, pos: Vector3, scale: number)
	local h = rng:NextNumber(52, 86) * scale
	local green = vary(rng, PINE_GREENS[rng:NextInteger(1, #PINE_GREENS)], 0.08)
	trunk(parent, pos - Vector3.new(0, 3, 0), h * 0.7 + 3, rng:NextNumber(2.4, 3.4) * scale, rgb(92, 66, 46))
	local d = h * rng:NextNumber(0.3, 0.36)
	blob(parent, pos + Vector3.new(0, h * 0.42, 0), Vector3.new(d, h * 0.6, d), green)
	blob(parent, pos + Vector3.new(0, h * 0.78, 0), Vector3.new(d * 0.58, h * 0.42, d * 0.58), vary(rng, green, 0.06))
end

local function fir(parent: Instance, rng: Random, pos: Vector3, scale: number)
	-- a slimmer, darker conifer
	local h = rng:NextNumber(40, 64) * scale
	trunk(parent, pos - Vector3.new(0, 3, 0), h * 0.5 + 3, rng:NextNumber(1.8, 2.4) * scale, rgb(80, 60, 44))
	local d = h * 0.26
	blob(parent, pos + Vector3.new(0, h * 0.5, 0), Vector3.new(d, h * 0.86, d), vary(rng, rgb(30, 64, 44), 0.08))
end

local function oak(parent: Instance, rng: Random, pos: Vector3, scale: number)
	local h = rng:NextNumber(22, 34) * scale
	trunk(parent, pos - Vector3.new(0, 2, 0), h * 0.62 + 2, rng:NextNumber(2.6, 3.6) * scale, rgb(98, 72, 50))
	local green = vary(rng, rgb(74, 122, 58), 0.12)
	local r = h * 0.42
	blob(parent, pos + Vector3.new(0, h * 0.72, 0), Vector3.new(r * 2, r * 2, r * 2), green)
	for i = 1, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local off = Vector3.new(math.cos(a) * r * 0.7, h * 0.62 + rng:NextNumber(-2, 3), math.sin(a) * r * 0.7)
		local s = r * rng:NextNumber(1.1, 1.5)
		blob(parent, pos + off, Vector3.new(s, s, s), vary(rng, green, 0.08))
	end
end

local function birch(parent: Instance, rng: Random, pos: Vector3, scale: number)
	local h = rng:NextNumber(30, 44) * scale
	trunk(parent, pos - Vector3.new(0, 2, 0), h * 0.75 + 2, 1.6 * scale, rgb(225, 222, 210))
	blob(
		parent,
		pos + Vector3.new(0, h * 0.7, 0),
		Vector3.new(h * 0.32, h * 0.55, h * 0.32),
		vary(rng, rgb(112, 150, 68), 0.1)
	)
end

local function palm(parent: Instance, rng: Random, pos: Vector3)
	local h = rng:NextNumber(28, 42)
	local lean = CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), rng:NextNumber(0, 6.28), 0)
	local t = trunk(parent, pos - Vector3.new(0, 2, 0), h + 2, 2.2, rgb(140, 110, 80), lean)
	-- the trunk is lying along X: its far end is the crown
	local top = (t.CFrame * CFrame.new(h / 2 + 1, 0, 0)).Position
	local frond = vary(rng, rgb(70, 150, 66), 0.1)
	for i = 0, 5 do
		local a = math.rad(i * 60 + rng:NextNumber(-12, 12))
		local cf = CFrame.new(top) * CFrame.Angles(0, a, 0) * CFrame.Angles(math.rad(-28), 0, 0) * CFrame.new(0, 0, -6)
		make(parent, Vector3.new(2.8, 0.3, 13), cf, frond, M.Grass, false)
	end
end

local function cactus(parent: Instance, rng: Random, pos: Vector3)
	local green = vary(rng, rgb(74, 120, 70), 0.1)
	local h = rng:NextNumber(14, 26)
	local body = trunk(parent, pos - Vector3.new(0, 2, 0), h + 2, 2.6, green)
	body.Material = M.Grass
	local arms = rng:NextInteger(0, 2)
	for i = 1, arms do
		local side = if i == 1 then 1 else -1
		local y = h * rng:NextNumber(0.35, 0.6)
		local out = make(
			parent,
			Vector3.new(3.4, 1.9, 1.9),
			CFrame.new(pos + Vector3.new(side * 2.4, y, 0)) * CFrame.Angles(0, 0, 0),
			green,
			M.Grass,
			true
		)
		out.Shape = Enum.PartType.Cylinder
		local up = trunk(parent, pos + Vector3.new(side * 4, y - 0.8, 0), rng:NextNumber(4, 8), 1.9, green)
		up.Material = M.Grass
	end
end

local function shrub(parent: Instance, rng: Random, pos: Vector3, color: Color3, size: number)
	local s = rng:NextNumber(0.7, 1.3) * size
	blob(parent, pos + Vector3.new(0, s * 0.25, 0), Vector3.new(s * 1.4, s, s * 1.4), vary(rng, color, 0.1))
end

local function cypress(parent: Instance, rng: Random, pos: Vector3, bed: number)
	-- stands in shallow water: flared base, tall trunk, flat crown, hanging moss
	local h = rng:NextNumber(34, 52)
	local base = Vector3.new(pos.X, bed - 2, pos.Z)
	trunk(parent, base, 8 + (pos.Y - bed), 6, rgb(96, 82, 66))
	trunk(parent, base, h, 2.8, rgb(104, 88, 70))
	local crown = base + Vector3.new(0, h, 0)
	local green = vary(rng, rgb(70, 96, 52), 0.1)
	blob(parent, crown, Vector3.new(30, 12, 30) * rng:NextNumber(0.85, 1.15), green)
	for i = 1, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local moss = make(
			parent,
			Vector3.new(3, 10, 0.2),
			CFrame.new(crown + Vector3.new(math.cos(a) * 9, -9, math.sin(a) * 9)) * CFrame.Angles(0, a, 0),
			rgb(120, 130, 100),
			M.Fabric,
			false
		)
		moss.Transparency = 0.25
	end
end

local function deadTree(parent: Instance, rng: Random, pos: Vector3)
	local h = rng:NextNumber(14, 24)
	local grey = rgb(120, 108, 96)
	trunk(parent, pos - Vector3.new(0, 2, 0), h, 1.6, grey, CFrame.Angles(0, 0, math.rad(rng:NextNumber(-6, 6))))
	for i = 1, 2 do
		local a = rng:NextNumber(0, math.pi * 2)
		local branch = make(
			parent,
			Vector3.new(7, 0.7, 0.7),
			CFrame.new(pos + Vector3.new(0, h * (0.5 + i * 0.15), 0))
				* CFrame.Angles(0, a, math.rad(35))
				* CFrame.new(3, 0, 0),
			grey,
			M.Wood,
			false
		)
		branch.Shape = Enum.PartType.Cylinder
	end
end

local function hayBale(parent: Instance, rng: Random, pos: Vector3)
	local p = make(
		parent,
		Vector3.new(5, 6, 6),
		CFrame.new(pos + Vector3.new(0, 2.6, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
		rgb(214, 186, 110),
		M.Fabric,
		true
	)
	p.Shape = Enum.PartType.Cylinder
end

local function lilyPads(parent: Instance, rng: Random, pos: Vector3)
	for _ = 1, rng:NextInteger(3, 6) do
		local p = make(
			parent,
			Vector3.new(0.15, 3, 3) * rng:NextNumber(0.7, 1.3),
			CFrame.new(pos + Vector3.new(rng:NextNumber(-6, 6), 0.08, rng:NextNumber(-6, 6)))
				* CFrame.Angles(0, 0, math.rad(90)),
			rgb(80, 130, 60),
			M.Grass,
			false
		)
		p.Shape = Enum.PartType.Cylinder
		p.CastShadow = false
	end
end

-- Where things grow comes from the hand-drawn patches in WorldDesign
local Design = require(Shared:WaitForChild("WorldDesign"))
local KIND_ORDER = {
	"pine",
	"fir",
	"birch",
	"oak",
	"bush",
	"palm",
	"cactus",
	"dry",
	"dead",
	"cypress",
	"lily",
	"reedbush",
	"hay",
	"boulder",
}

-- The patch a spot is in (the one it's deepest inside), and how thick the
-- planting is there (thinning out towards the patch's edge)
local function patchAt(x: number, z: number): (any?, number)
	local best, bestT = nil, 0
	for _, patch in Design.Vegetation do
		local dx, dz = x - patch.X, z - patch.Z
		if math.abs(dx) < patch.R and math.abs(dz) < patch.R then
			local t = 1 - math.sqrt(dx * dx + dz * dz) / patch.R
			if t > bestT then
				best, bestT = patch, t
			end
		end
	end
	if not best then
		return nil, 0
	end
	return best, math.min(1, bestT / 0.3)
end

local terrain: Terrain

local function plant(model: Model, rng: Random, kind: string, x: number, z: number)
	-- keep off the roads, the river banks, the city and the towns
	if math.max(math.abs(x), math.abs(z)) < WorldMap.CityGroundHalf + 30 then
		return
	end
	if WorldMap.flatness(x, z) > 0.25 then
		return
	end
	if WorldPaths.nearRoad(x, z, 14) then
		return
	end
	local rd = WorldPaths.riverNear(x, z)
	local riverClear = WorldMap.River.Width / 2 + (if kind == "cypress" then 0 else 8)
	if rd and rd < riverClear then
		return
	end

	local hit = Workspace:Raycast(Vector3.new(x, 2500, z), Vector3.new(0, -2700, 0), castParams)
	if not hit then
		return
	end
	local ground = hit.Position
	local mat = hit.Material
	if mat == M.Asphalt or mat == M.Pavement or mat == M.Limestone or mat == M.CrackedLava then
		return -- roads and crop fields
	end
	-- is there water above this spot?
	local wet = ground.Y < SEA - 0.3 or (WorldMap.lakeAt(x, z) ~= nil)
	if kind == "cypress" then
		if ground.Y < SEA - 6 then
			return -- too deep
		end
		cypress(model, rng, Vector3.new(x, math.max(ground.Y, SEA), z), ground.Y)
		return
	elseif kind == "lily" then
		if ground.Y < SEA - 0.5 and ground.Y > SEA - 8 then
			lilyPads(model, rng, Vector3.new(x, SEA, z))
		end
		return
	end
	if wet then
		return
	end
	-- not on cliffs
	local n = hit.Normal
	if n.Y < 0.82 and kind ~= "boulder" then
		return
	end
	local pos = ground
	if kind == "pine" then
		local alt = ground.Y
		if alt > WorldMap.SnowLine - 150 then
			return -- above the tree line
		end
		pine(model, rng, pos, if alt > 600 then 0.75 else 1)
	elseif kind == "fir" then
		if ground.Y > WorldMap.SnowLine - 100 then
			return
		end
		fir(model, rng, pos, 1)
	elseif kind == "oak" then
		oak(model, rng, pos, rng:NextNumber(0.85, 1.2))
	elseif kind == "birch" then
		birch(model, rng, pos, 1)
	elseif kind == "palm" then
		if mat ~= M.Sand and mat ~= M.Grass then
			return
		end
		palm(model, rng, pos)
	elseif kind == "cactus" then
		if mat == M.Salt then
			return
		end
		cactus(model, rng, pos)
	elseif kind == "dry" then
		shrub(model, rng, pos, rgb(150, 140, 90), 5)
	elseif kind == "dead" then
		deadTree(model, rng, pos)
	elseif kind == "bush" then
		shrub(model, rng, pos, rgb(70, 110, 50), 7)
	elseif kind == "reedbush" then
		shrub(model, rng, pos, rgb(110, 120, 60), 6)
	elseif kind == "hay" then
		if mat ~= M.Grass and mat ~= M.LeafyGrass then
			return
		end
		hayBale(model, rng, pos)
	elseif kind == "boulder" then
		-- boulders are lumps of terrain rock (no parts at all)
		local biome = WorldMap.biomeAt(x, z)
		local rock = if biome == "Desert" then M.Sandstone elseif biome == "Mountains" then M.Slate else M.Rock
		local r = rng:NextNumber(4, 11)
		local second = if rng:NextNumber() < 0.5
			then Vector3.new(r * 0.8, r * 0.1, rng:NextNumber(-r, r) * 0.5)
			else nil
		afterTerrain(pos.X, pos.Z, r * 2, function()
			terrain:FillBall(pos + Vector3.new(0, r * 0.3, 0), r, rock)
			if second then
				terrain:FillBall(pos + second, r * 0.6, rock)
			end
		end)
	end
end

-- Plant one 256 x 256 square (called right after its terrain is made)
function Nature.plantSquare(x0: number, z0: number, size: number)
	local density = Config.World.TreeDensity
	if density <= 0 then
		return
	end
	-- skip open sea quickly
	local cx, cz = x0 + size / 2, z0 + size / 2
	if WorldMap.coastDistance(cx, cz) < -size then
		local nearIsland = false
		for _, isl in WorldMap.Islands do
			if math.abs(cx - isl.X) < isl.R + size and math.abs(cz - isl.Z) < isl.R + size then
				nearIsland = true
			end
		end
		if not nearIsland then
			return
		end
	end
	local rng = Random.new(Config.World.Seed * 100003 + math.floor(x0 / size) * 7919 + math.floor(z0 / size))
	local model = Instance.new("Model")
	model.Name = string.format("Nature_%d_%d", x0, z0)
	-- a pass at 4 x 4 spots in the square, so patch edges thin out nicely
	local cell = size / 4
	for i = 0, 3 do
		for j = 0, 3 do
			local sx, sz = x0 + (i + 0.5) * cell, z0 + (j + 0.5) * cell
			local patch, thickness = patchAt(sx, sz)
			if not patch or WorldMap.coastDistance(sx, sz) < 0 then
				continue
			end
			for _, kind in KIND_ORDER do
				local per = patch.Mix[kind]
				if not per then
					continue
				end
				local expected = per * density * thickness / 16
				local count = math.floor(expected)
				if rng:NextNumber() < expected - count then
					count += 1
				end
				for _ = 1, count do
					plant(
						model,
						rng,
						kind,
						sx + rng:NextNumber(-cell / 2, cell / 2),
						sz + rng:NextNumber(-cell / 2, cell / 2)
					)
				end
			end
		end
	end
	if #model:GetChildren() == 0 then
		model:Destroy()
		return
	end
	pcall(function()
		-- far away, Roblox shows a simple stand-in for the whole square
		(model :: any).LevelOfDetail = Enum.ModelLevelOfDetail.StreamingMesh
	end)
	model.Parent = folder
end

function Nature.start(parent: Instance, whenGroundReady)
	afterTerrain = whenGroundReady
	terrain = Workspace.Terrain
	castParams.FilterDescendantsInstances = { terrain }
	folder = Instance.new("Folder")
	folder.Name = "Nature"
	folder.Parent = parent
end

return Nature
