--!native
-- Shapes the island out of Roblox Terrain: hills, mountains, dunes, the
-- bayou, beaches, the sea, the lakes and the river, plus flat beds under
-- every road and a bore through the mountain for the tunnel.
--
-- The island is worked out in 256 x 256 stud squares. The squares nearest
-- the players are made first, so the land appears around you straight
-- away and the far corners fill in over the next minute or two.
--
-- Faster start (optional): see OpenWorld.bakeTerrain - you can make the
-- terrain once in Studio and save it with the place.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local WorldPaths = require(Shared:WaitForChild("WorldPaths"))

local TerrainGen = {}

local M = Enum.Material
local SEA = WorldMap.Sea
local SNOW = WorldMap.SnowLine
local HALF = WorldMap.Half
local SUPER = 256 -- studs per square of work
local CHUNK = 64 -- studs per terrain write
local COARSE = 16 -- the land's shape is worked out every 16 studs, then smoothed between
local VOX = 4 -- Roblox terrain cells are 4 studs
local CS = SUPER / COARSE + 3 -- coarse samples per side (one extra each side, two at the end)

local floor, ceil, min, max, abs, sqrt = math.floor, math.ceil, math.min, math.max, math.abs, math.sqrt
local noise = math.noise
local smooth = WorldMap.smooth

TerrainGen.Version = "world-1"

-- A fingerprint of everything that changes the land; saved terrain is only
-- reused when it matches
function TerrainGen.signature(): string
	return string.format(
		"%s|%d|%d|%d",
		TerrainGen.Version,
		Config.World.Size,
		Config.World.Seed,
		Config.City.BlocksPerSide
	)
end

-- Colours for the terrain materials (some are borrowed for crops)
local MATERIAL_COLORS = {
	[M.Grass] = Color3.fromRGB(96, 138, 66),
	[M.LeafyGrass] = Color3.fromRGB(78, 116, 56),
	[M.Ground] = Color3.fromRGB(112, 92, 68),
	[M.Mud] = Color3.fromRGB(74, 64, 50),
	[M.Sand] = Color3.fromRGB(226, 208, 160),
	[M.Sandstone] = Color3.fromRGB(190, 116, 76),
	[M.Rock] = Color3.fromRGB(118, 116, 112),
	[M.Slate] = Color3.fromRGB(92, 92, 96),
	[M.Snow] = Color3.fromRGB(240, 244, 250),
	[M.Glacier] = Color3.fromRGB(196, 222, 236),
	[M.Salt] = Color3.fromRGB(232, 226, 210),
	[M.Limestone] = Color3.fromRGB(212, 180, 96), -- ripe wheat fields
	[M.Pavement] = Color3.fromRGB(128, 124, 118), -- gravel road shoulders
	[M.Asphalt] = Color3.fromRGB(58, 58, 62),
	[M.Basalt] = Color3.fromRGB(70, 68, 66),
	[M.CrackedLava] = Color3.fromRGB(150, 98, 60), -- ploughed earth
}

function TerrainGen.setupLook()
	local terrain = Workspace.Terrain
	for material, color in MATERIAL_COLORS do
		pcall(function()
			terrain:SetMaterialColor(material, color)
		end)
	end
	terrain.WaterColor = Color3.fromRGB(28, 104, 128)
	terrain.WaterTransparency = 0.45
	terrain.WaterReflectance = 0.6
	terrain.WaterWaveSize = 0.2
	terrain.WaterWaveSpeed = 9
	pcall(function()
		-- waving grass blades on grass terrain
		(terrain :: any).Decoration = true
	end)
end

-- Material rules ---------------------------------------------------------------------

local BIOME_MATERIAL = {}

local function fieldMaterial(x: number, z: number): Enum.Material?
	-- farm fields: big rectangles of crops, ploughed earth and pasture
	local fx, fz = floor((x + 37) / 230), floor((z + 11) / 330)
	local r = WorldMap.hash(fx, fz)
	-- a strip of grass between fields
	local lx, lz = (x + 37) % 230, (z + 11) % 330
	if lx < 8 or lz < 8 then
		return nil
	end
	if r < 0.28 then
		return M.Limestone -- wheat
	elseif r < 0.48 then
		return M.CrackedLava -- ploughed
	elseif r < 0.7 then
		return M.LeafyGrass -- green crops
	end
	return nil
end

-- What the surface is made of
local function surfaceMaterial(
	biome: number,
	x: number,
	z: number,
	h: number,
	slope: number,
	coast: number,
	wet: boolean
): Enum.Material
	local n = noise(x / 90, z / 90, 3.3)
	if wet then
		if biome == 6 then
			return M.Mud
		elseif coast < 0 or biome == 0 then
			return if h < SEA - 30 and n > 0.25 then M.Rock else M.Sand
		end
		return if n > 0 then M.Mud else M.Ground
	end
	if biome == 0 then -- beach
		if slope > 0.9 then
			return M.Rock
		end
		return M.Sand
	elseif biome == 1 then -- meadow
		if slope > 0.9 then
			return M.Rock
		elseif slope > 0.55 then
			return M.Ground
		end
		return if n > 0.22 then M.LeafyGrass else M.Grass
	elseif biome == 2 then -- farmland
		if slope > 0.8 then
			return M.Rock
		elseif slope < 0.12 then
			local f = fieldMaterial(x, z)
			if f then
				return f
			end
		end
		return if n > 0.3 then M.LeafyGrass else M.Grass
	elseif biome == 3 then -- forest
		if slope > 0.85 then
			return M.Rock
		elseif slope > 0.55 or n < -0.3 then
			return M.Ground
		end
		return if n > -0.05 then M.LeafyGrass else M.Grass
	elseif biome == 4 then -- mountains
		local snowLine = SNOW + noise(x / 300, z / 300, 9.1) * 120
		if h > snowLine then
			if slope > 1.25 then
				return M.Rock
			end
			return if h > snowLine + 260 and slope < 0.5 then M.Glacier else M.Snow
		elseif slope > 0.7 then
			return if n > 0 then M.Rock else M.Slate
		elseif h > 520 then
			return if n > 0.1 then M.Ground else M.Rock
		end
		return if n > 0 then M.Grass else M.LeafyGrass
	elseif biome == 5 then -- desert
		if slope > 0.55 then
			return M.Sandstone
		elseif n < -0.38 and h < 30 then
			return M.Salt
		elseif slope > 0.3 and n > 0.2 then
			return M.Ground
		end
		return M.Sand
	else -- swamp
		if slope > 0.8 then
			return M.Ground
		end
		if n > 0.15 then
			return M.LeafyGrass
		elseif n < -0.25 then
			return M.Mud
		end
		return M.Grass
	end
end
BIOME_MATERIAL.surface = surfaceMaterial

local function underMaterial(biome: number): Enum.Material
	if biome == 5 then
		return M.Sandstone
	elseif biome == 0 then
		return M.Sand
	elseif biome == 6 then
		return M.Mud
	end
	return M.Rock
end

-- One square of work ---------------------------------------------------------------------

-- Coarse samples for a square: height, biome and coast distance every 16 studs
local cH = table.create(CS * CS, 0)
local cB = table.create(CS * CS, 0)
local cC = table.create(CS * CS, 0)
local cF = table.create(CS * CS, 0)

local terrain: Terrain

local function fillSea(x0: number, z0: number)
	-- open sea: no need to work out every cell
	local sum = 0
	for i = 0, CS * CS - 1 do
		sum += cH[i + 1]
	end
	local floorY = math.min(floor(sum / (CS * CS) / VOX) * VOX, SEA - 8)
	local size = Vector3.new(SUPER, 0, SUPER)
	local center = Vector3.new(x0 + SUPER / 2, 0, z0 + SUPER / 2)
	terrain:FillBlock(CFrame.new(center.X, (floorY - 12 + floorY) / 2, center.Z), size + Vector3.new(0, 12, 0), M.Sand)
	terrain:FillBlock(
		CFrame.new(center.X, (floorY + SEA) / 2, center.Z),
		size + Vector3.new(0, SEA - floorY, 0),
		M.Water
	)
end

-- Per-cell scratch arrays (16 x 16 cells per chunk)
local N = CHUNK / VOX
local colH = table.create(N * N, 0)
local colMat = table.create(N * N, M.Grass)
local colUnder = table.create(N * N, M.Rock)
local colWater = table.create(N * N, -1e9)
local colAirLo = table.create(N * N, 0)
local colAirHi = table.create(N * N, 0)

local function buildChunk(sx0: number, sz0: number, cx: number, cz: number)
	-- cx, cz: chunk's corner in world studs
	local ymin, ymax = math.huge, -math.huge
	local roadsHere = WorldPaths.segmentsInCell(floor(cx / 64), floor(cz / 64)) ~= nil
	local river = WorldPaths.river()

	for i = 0, N - 1 do
		local x = cx + i * VOX + VOX / 2
		-- coarse cell this column falls in
		local fx = (x - sx0) / COARSE + 1 -- +1: sample 0 is one step before the square
		local ia = floor(fx)
		local tx = fx - ia
		for j = 0, N - 1 do
			local z = cz + j * VOX + VOX / 2
			local fz = (z - sz0) / COARSE + 1
			local ja = floor(fz)
			local tz = fz - ja
			local k00 = ia * CS + ja + 1
			local k10 = k00 + CS
			local h00, h10, h01, h11 = cH[k00], cH[k10], cH[k00 + 1], cH[k10 + 1]
			local h = (h00 * (1 - tx) + h10 * tx) * (1 - tz) + (h01 * (1 - tx) + h11 * tx) * tz
			-- slope (rise over run) from the coarse samples
			local gx = ((h10 - h00) * (1 - tz) + (h11 - h01) * tz) / COARSE
			local gz = ((h01 - h00) * (1 - tx) + (h11 - h10) * tx) / COARSE
			local slope = sqrt(gx * gx + gz * gz)
			local coast = (cC[k00] * (1 - tx) + cC[k10] * tx) * (1 - tz)
				+ (cC[k00 + 1] * (1 - tx) + cC[k10 + 1] * tx) * tz
			local flat = (cF[k00] * (1 - tx) + cF[k10] * tx) * (1 - tz)
				+ (cF[k00 + 1] * (1 - tx) + cF[k10 + 1] * tx) * tz
			-- the biome: nearest coarse sample, with a ragged edge
			local jit = WorldMap.hash(x, z)
			local bi = if tx + (jit - 0.5) * 0.6 > 0.5 then ia + 1 else ia
			local bj = if tz + (WorldMap.hash(z, x) - 0.5) * 0.6 > 0.5 then ja + 1 else ja
			local biome = cB[bi * CS + bj + 1]

			-- small bumps, but not on flat town ground
			if flat < 0.98 then
				h += noise(x / 23, z / 23, 5.5) * 1.3 * (1 - flat) * (if biome == 4 then 3 else 1)
			end

			local water = if h < SEA then SEA else -1e9
			local lake = WorldMap.lakeAt(x, z)
			if lake and h < lake then
				water = lake
			end

			-- the river: a channel with sloping banks
			local rd, rl = WorldPaths.riverNear(x, z)
			local riverBed = false
			if rd then
				local w2 = river.Width / 2
				local level = rl :: number
				if rd < w2 + 160 then
					local depth = h - level
					local bank = w2 + 40 + max(depth, 0) * 1.4
					if rd < w2 then
						local t = rd / w2
						h = min(h, level - 3 - 9 * (1 - t * t))
						riverBed = true
						water = max(water, level)
					elseif rd < bank and h > level + 1 then
						h = level + 1 + (h - level - 1) * smooth(w2, bank, rd)
					end
				end
			end

			local airLo, airHi = 0, 0
			local mat: Enum.Material? = nil
			if roadsHere then
				local edge, ry, road, isBridge, isTunnel = WorldPaths.nearestRoad(x, z)
				if road and edge < WorldPaths.Reach then
					if isTunnel then
						-- a bore through the rock for the tunnel
						if edge < 6 then
							airLo, airHi = ry - 1.5, ry + 30
							if edge < 0 then
								mat = M.Asphalt
							end
						end
					elseif not isBridge then
						local dirt = (road :: any).Dirt
						local target
						if edge < 0 then
							target = if dirt then ry else ry - 0.9
							mat = if dirt
								then (if biome == 6 then M.Mud elseif biome == 5 then M.Sandstone else M.Ground)
								else M.Asphalt
						elseif edge < 5 then
							target = if dirt then ry else ry - 0.3
							mat = if dirt then M.Ground else M.Pavement
						end
						if target then
							h = target
							water = -1e9
						else
							-- cut or fill slopes running down to the natural ground
							local reach = 30 + abs(h - ry) * 1.3
							if edge < reach + 5 then
								local t = smooth(5, 5 + reach, edge)
								local nh = ry - 0.3 + (h - (ry - 0.3)) * t
								if nh > h + 2 and slope < 0.5 then
									mat = M.Ground -- an embankment
								elseif nh < h - 6 then
									mat = if biome == 5 then M.Sandstone else M.Rock -- a cutting
								end
								h = nh
								if water > h and not riverBed and not lake then
									water = -1e9
								end
							end
						end
					end
				end
			end

			local wet = water > h
			local k = i * N + j + 1
			colH[k] = h
			colWater[k] = water
			colMat[k] = mat or surfaceMaterial(biome, x, z, h, slope, coast, wet)
			colUnder[k] = underMaterial(biome)
			colAirLo[k], colAirHi[k] = airLo, airHi
			local top = max(h, water)
			if airHi > top then
				top = airHi
			end
			if h - 10 < ymin then
				ymin = h - 10
			end
			if top + 2 > ymax then
				ymax = top + 2
			end
		end
	end

	local y0 = floor(ymin / VOX) * VOX
	local y1 = ceil(ymax / VOX) * VOX
	local ny = (y1 - y0) / VOX
	local mats = table.create(N)
	local occs = table.create(N)
	local AIR, WATER = M.Air, M.Water
	for i = 0, N - 1 do
		local mx = table.create(ny)
		local ox = table.create(ny)
		mats[i + 1] = mx
		occs[i + 1] = ox
		for yi = 0, ny - 1 do
			mx[yi + 1] = table.create(N, AIR)
			ox[yi + 1] = table.create(N, 0)
		end
		for j = 0, N - 1 do
			local k = i * N + j + 1
			local h, water = colH[k], colWater[k]
			local surf, under = colMat[k], colUnder[k]
			local airLo, airHi = colAirLo[k], colAirHi[k]
			for yi = 0, ny - 1 do
				local vy = y0 + yi * VOX
				local occ = (h - vy) / VOX
				local m, o = AIR, 0
				if occ > 0 then
					o = if occ > 1 then 1 else occ
					m = if vy + VOX < h - 8 then under else surf
				end
				if vy + VOX <= water and o < 0.4 then
					m, o = WATER, 1
				end
				if airHi > 0 and vy + VOX > airLo and vy < airHi then
					m, o = AIR, 0
				end
				if o > 0 then
					mats[i + 1][yi + 1][j + 1] = m
					occs[i + 1][yi + 1][j + 1] = o
				end
			end
		end
	end
	local region = Region3.new(Vector3.new(cx, y0, cz), Vector3.new(cx + CHUNK, y1, cz + CHUNK))
	terrain:WriteVoxels(region, VOX, mats, occs)
end

local function buildSquare(sx0: number, sz0: number)
	-- coarse samples, starting one step before the square
	local allSea = true
	for a = 0, CS - 1 do
		local x = sx0 + (a - 1) * COARSE
		for b = 0, CS - 1 do
			local z = sz0 + (b - 1) * COARSE
			local h, biome, coast = WorldMap.ground(x, z)
			local k = a * CS + b + 1
			cH[k] = h
			cB[k] = biome
			cC[k] = coast
			if coast > -400 then
				allSea = false
				cF[k] = WorldMap.flatness(x, z)
			else
				cF[k] = 0
			end
		end
	end
	if allSea then
		fillSea(sx0, sz0)
		return
	end
	for ci = 0, SUPER / CHUNK - 1 do
		for cj = 0, SUPER / CHUNK - 1 do
			buildChunk(sx0, sz0, sx0 + ci * CHUNK, sz0 + cj * CHUNK)
		end
	end
end

-- Where to build next: the unbuilt square closest to any player
local function focusPoints(): { Vector3 }
	local list = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			table.insert(list, (root :: BasePart).Position)
		end
	end
	if #list == 0 then
		table.insert(list, Vector3.zero)
	end
	return list
end

TerrainGen.Progress = 0
TerrainGen.SquareSize = SUPER

-- Every square of the world, as { x0, z0 }
function TerrainGen.squares(): { { number } }
	local count = floor(2 * HALF / SUPER)
	local list = {}
	for i = 0, count - 1 do
		for j = 0, count - 1 do
			table.insert(list, { -HALF + i * SUPER, -HALF + j * SUPER })
		end
	end
	return list
end

-- Build the whole island. yieldEvery: seconds of work before letting the
-- game run a frame (nil = never pause, for baking in Studio).
function TerrainGen.build(
	yieldEvery: number?,
	onProgress: ((number) -> ())?,
	onSquare: ((number, number, number) -> ())?
)
	terrain = Workspace.Terrain
	TerrainGen.setupLook()
	WorldPaths.roads() -- make sure the roads are worked out first
	WorldPaths.river()

	local pending = TerrainGen.squares()
	local total = #pending
	local started = os.clock()
	local lastPick = 0
	local focus = focusPoints()
	while #pending > 0 do
		if os.clock() - lastPick > 2 then
			focus = focusPoints()
			lastPick = os.clock()
		end
		local bestIndex, bestD = 1, math.huge
		for index, sq in pending do
			local cx, cz = sq[1] + SUPER / 2, sq[2] + SUPER / 2
			for _, p in focus do
				local dx, dz = cx - p.X, cz - p.Z
				local d = dx * dx + dz * dz
				if d < bestD then
					bestD, bestIndex = d, index
				end
			end
		end
		local sq = pending[bestIndex]
		pending[bestIndex] = pending[#pending]
		pending[#pending] = nil
		local ok, err = pcall(buildSquare, sq[1], sq[2])
		if not ok then
			warn("[World] terrain square failed: " .. tostring(err))
		end
		if onSquare then
			onSquare(sq[1], sq[2], SUPER)
		end
		TerrainGen.Progress = 1 - #pending / total
		if yieldEvery and os.clock() - started > yieldEvery then
			if onProgress then
				onProgress(TerrainGen.Progress)
			end
			task.wait()
			started = os.clock()
		end
	end
	terrain:SetAttribute("WorldBuilt", TerrainGen.signature())
	TerrainGen.Progress = 1
end

return TerrainGen
