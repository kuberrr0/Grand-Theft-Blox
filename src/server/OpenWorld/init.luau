-- The open world around Palmhaven: an island about 5 km across with
-- forest, mountains, farm country, desert, bayou, beaches and sea, joined
-- up by highways and country roads, with towns and places to find.
--
-- Order of work when the game starts:
--   1. roads and towns are built straight away (they are just parts);
--   2. the terrain is made square by square, nearest to the players first,
--      and each square gets its trees as soon as its ground exists.
--
-- Optional: to skip making the terrain every time you press Play, run this
-- once in Studio's command bar (View > Command Bar), then save the place:
--     require(game.ServerScriptService.Server.OpenWorld).bakeTerrain()
-- The game notices the saved terrain and only plants the trees.

local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local WorldPaths = require(Shared:WaitForChild("WorldPaths"))

local TerrainGen = require(script.TerrainGen)
local RoadBuilder = require(script.RoadBuilder)
local Nature = require(script.Nature)
local Towns = require(script.Towns)

local OpenWorld = {}

-- Terrain changes made by towns (rock piles, the mine's hill...) wait until
-- the ground under them has been made, or it would wipe them out.
type Edit = { x0: number, z0: number, x1: number, z1: number, run: () -> () }
local pending: { Edit } = {}
local done: { [string]: boolean } = {}
local SQUARE = TerrainGen.SquareSize

local function squareKey(x: number, z: number): string
	local i = math.floor((x + WorldMap.Half) / SQUARE)
	local j = math.floor((z + WorldMap.Half) / SQUARE)
	return i .. "," .. j
end

local function ready(e: Edit): boolean
	local x = e.x0
	while true do
		local z = e.z0
		while true do
			if not done[squareKey(x, z)] then
				return false
			end
			if z >= e.z1 then
				break
			end
			z = math.min(z + SQUARE, e.z1)
		end
		if x >= e.x1 then
			break
		end
		x = math.min(x + SQUARE, e.x1)
	end
	return true
end

local function runReady()
	local i = 1
	while i <= #pending do
		local e = pending[i]
		if ready(e) then
			table.remove(pending, i)
			local ok, err = pcall(e.run)
			if not ok then
				warn("[World] terrain edit failed: " .. tostring(err))
			end
		else
			i += 1
		end
	end
end

-- Run fn once the terrain around (x, z) out to radius exists
function OpenWorld.afterTerrain(x: number, z: number, radius: number, fn: () -> ())
	table.insert(pending, { x0 = x - radius, z0 = z - radius, x1 = x + radius, z1 = z + radius, run = fn })
	runReady()
end

local function onSquare(x0: number, z0: number, size: number)
	done[squareKey(x0 + 1, z0 + 1)] = true
	local ok, err = pcall(Nature.plantSquare, x0, z0, size)
	if not ok then
		warn("[World] planting failed: " .. tostring(err))
	end
	runReady()
end

local function edgeWalls(folder: Folder)
	-- invisible walls at the very edge of the world (far out at sea)
	local half = WorldMap.Half
	for _, side in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
		local wall = Instance.new("Part")
		wall.Name = "WorldEdge"
		wall.Anchored = true
		wall.Transparency = 1
		wall.CanQuery = false
		wall.CastShadow = false
		local alongX = side.Z ~= 0
		wall.Size = if alongX then Vector3.new(half * 2, 3000, 4) else Vector3.new(4, 3000, half * 2)
		wall.Position = side * (half - 2) + Vector3.new(0, 1200, 0)
		wall.Parent = folder
	end
end

local function sky()
	local terrain = Workspace.Terrain
	if not terrain:FindFirstChildOfClass("Clouds") then
		local clouds = Instance.new("Clouds")
		clouds.Cover = 0.55
		clouds.Density = 0.6
		clouds.Color = Color3.fromRGB(255, 255, 255)
		clouds.Parent = terrain
	end
	-- a softer haze so the mountains show up in the distance
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmosphere then
		atmosphere.Density = 0.28
		atmosphere.Offset = 0.1
		atmosphere.Haze = 1.2
		atmosphere.Glare = 0.2
	end
end

OpenWorld.Ready = false

function OpenWorld.build()
	if not Config.World.Enabled then
		return
	end
	local started = os.clock()
	local folder = Instance.new("Folder")
	folder.Name = "World"
	folder.Parent = Workspace
	edgeWalls(folder)
	sky()

	-- the route of every road and the river (plain maths, quick)
	WorldPaths.roads()
	WorldPaths.river()

	Nature.start(folder, OpenWorld.afterTerrain)

	-- the ground, in the background, nearest the players first
	task.spawn(function()
		local terrain = Workspace.Terrain
		if terrain:GetAttribute("WorldBuilt") == TerrainGen.signature() then
			TerrainGen.setupLook()
			for _, sq in TerrainGen.squares() do
				onSquare(sq[1], sq[2], SQUARE)
				task.wait()
			end
		else
			terrain:Clear()
			TerrainGen.build(0.015, nil, onSquare)
		end
		OpenWorld.Ready = true
		print(string.format("[World] island finished in %.0f s", os.clock() - started))
	end)

	RoadBuilder.build(folder)
	Towns.build(folder, OpenWorld.afterTerrain)
	print(string.format("[World] roads and towns built in %.1f s", os.clock() - started))
end

-- Make the terrain once in Studio (not while playing) so Play starts faster
function OpenWorld.bakeTerrain()
	local terrain = Workspace.Terrain
	terrain:Clear()
	print("[World] making the island's terrain - this takes a few minutes...")
	TerrainGen.build(0.5, function(p)
		print(string.format("[World] %d%%", math.floor(p * 100)))
	end)
	print("[World] done. Save the place (File > Save) to keep it.")
end

return OpenWorld
