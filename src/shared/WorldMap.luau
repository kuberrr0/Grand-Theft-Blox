--!native
-- The plan of the whole island around Palmhaven: where the coast is, which
-- biome every spot belongs to, how high the ground is, and where the
-- towns, lakes, the river and the roads go.
--
-- Everything here is plain maths with no parts, so the server (which
-- builds the world) and your screen (map, location card) get exactly the
-- same answers. The same numbers always give the same island.
--
-- Directions: north is -Z, east is +X. 1 stud is about 33 cm, so the
-- island (about 15,000 studs across) is roughly 5 km wide.

local Config = require(script.Parent.Config)
local Design = require(script.Parent.WorldDesign)

local WorldMap = {}

local W = Config.World
WorldMap.Half = W.Size / 2 -- the world runs from -Half to +Half on X and Z
WorldMap.Sea = -4 -- sea level (the city sits at 0)
WorldMap.SnowLine = 950

local SEA = WorldMap.Sea
local abs, sqrt, min, max, floor = math.abs, math.sqrt, math.min, math.max, math.floor
local rad = math.rad

-- The city's grass square (see CityBuilder): the world blends into it
local CITY_SPAN = Config.City.BlocksPerSide * Config.City.BlockSize
	+ (Config.City.BlocksPerSide + 1) * Config.City.RoadWidth
WorldMap.CityHalf = CITY_SPAN / 2 -- outer edge of the outer roads
WorldMap.CityGroundHalf = CITY_SPAN / 2 + 120 -- outer edge of the grass ring

-- Helpers -------------------------------------------------------------------------

local function clamp01(t: number): number
	return if t < 0 then 0 elseif t > 1 then 1 else t
end

local function smooth(a: number, b: number, x: number): number
	local t = clamp01((x - a) / (b - a))
	return t * t * (3 - 2 * t)
end
WorldMap.smooth = smooth

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- A fixed pattern (not random) used to blend materials at region borders
local function hash(x: number, z: number): number
	local h = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
	return h - floor(h)
end
WorldMap.hash = hash

-- Outlines (the coast, region borders): smoothed closed curves, with
-- lookup tables so "how far inside am I?" is quick to answer
local CELL, ROW = 256, 64

type Outline = {
	segs: { number }, -- ax, az, bx, bz for each segment
	cells: { [number]: { number } }, -- segment numbers near each 256 cell
	rows: { [number]: { number } }, -- segment numbers crossing each 64-stud row
	reach: number,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
}

local function cellKey(i: number, j: number): number
	return (i + 1024) * 4096 + (j + 1024)
end

-- Catmull-Rom through the points (closed loop), `steps` pieces per span
local function smoothLoop(points: { { number } }, steps: number): { { number } }
	local n = #points
	local out = {}
	for i = 1, n do
		local p0, p1 = points[(i - 2) % n + 1], points[i]
		local p2, p3 = points[i % n + 1], points[(i + 1) % n + 1]
		for k = 0, steps - 1 do
			local t = k / steps
			local t2, t3 = t * t, t * t * t
			local x = 0.5
				* (
					2 * p1[1]
					+ (-p0[1] + p2[1]) * t
					+ (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2
					+ (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3
				)
			local z = 0.5
				* (
					2 * p1[2]
					+ (-p0[2] + p2[2]) * t
					+ (2 * p0[2] - 5 * p1[2] + 4 * p2[2] - p3[2]) * t2
					+ (-p0[2] + 3 * p1[2] - 3 * p2[2] + p3[2]) * t3
				)
			table.insert(out, { x, z })
		end
	end
	return out
end

local function makeOutline(points: { { number } }, reach: number, steps: number): Outline
	local pts = if steps > 1 then smoothLoop(points, steps) else points
	local o: Outline = {
		segs = {},
		cells = {},
		rows = {},
		reach = reach,
		x0 = math.huge,
		z0 = math.huge,
		x1 = -math.huge,
		z1 = -math.huge,
	}
	local n = #pts
	for i = 1, n do
		local a, b = pts[i], pts[i % n + 1]
		local ax, az, bx, bz = a[1], a[2], b[1], b[2]
		table.insert(o.segs, ax)
		table.insert(o.segs, az)
		table.insert(o.segs, bx)
		table.insert(o.segs, bz)
		local id = #o.segs - 3
		o.x0, o.z0 = min(o.x0, ax), min(o.z0, az)
		o.x1, o.z1 = max(o.x1, ax), max(o.z1, az)
		for ci = floor((min(ax, bx) - reach) / CELL), floor((max(ax, bx) + reach) / CELL) do
			for cj = floor((min(az, bz) - reach) / CELL), floor((max(az, bz) + reach) / CELL) do
				local k = cellKey(ci, cj)
				local list = o.cells[k]
				if not list then
					list = {}
					o.cells[k] = list
				end
				table.insert(list, id)
			end
		end
		for r = floor(min(az, bz) / ROW), floor(max(az, bz) / ROW) do
			local list = o.rows[r]
			if not list then
				list = {}
				o.rows[r] = list
			end
			table.insert(list, id)
		end
	end
	return o
end

-- How far inside the outline a point is (negative outside), up to `reach`
local function insideDistance(o: Outline, x: number, z: number): number
	local reach = o.reach
	if x < o.x0 - reach or x > o.x1 + reach or z < o.z0 - reach or z > o.z1 + reach then
		return -reach
	end
	local segs = o.segs
	-- inside? (count crossings of a line running east from the point)
	local inside = false
	local row = o.rows[floor(z / ROW)]
	if row then
		for _, id in row do
			local ax, az, bx, bz = segs[id], segs[id + 1], segs[id + 2], segs[id + 3]
			if (az > z) ~= (bz > z) then
				local cx = ax + (z - az) * (bx - ax) / (bz - az)
				if x < cx then
					inside = not inside
				end
			end
		end
	end
	-- distance to the nearest piece of the outline
	local best = reach
	local near = o.cells[cellKey(floor(x / CELL), floor(z / CELL))]
	if near then
		for _, id in near do
			local ax, az = segs[id], segs[id + 1]
			local dx, dz = segs[id + 2] - ax, segs[id + 3] - az
			local len2 = dx * dx + dz * dz
			local t = if len2 > 0 then ((x - ax) * dx + (z - az) * dz) / len2 else 0
			t = if t < 0 then 0 elseif t > 1 then 1 else t
			local px, pz = ax + dx * t - x, az + dz * t - z
			local d = sqrt(px * px + pz * pz)
			if d < best then
				best = d
			end
		end
	end
	return if inside then best else -best
end

-- Biomes ----------------------------------------------------------------------------

WorldMap.Biomes = {
	Meadow = {
		Name = "Palmhaven Outskirts",
		Blurb = "Rolling grass at the edge of the city",
		Color = Color3.fromRGB(120, 170, 90),
		MapColor = Color3.fromRGB(128, 168, 98),
	},
	Farmland = {
		Name = "Harlow Valley",
		Blurb = "Farm country - fields, barns and long straight roads",
		Color = Color3.fromRGB(210, 190, 90),
		MapColor = Color3.fromRGB(170, 170, 100),
	},
	Forest = {
		Name = "Timberline Forest",
		Blurb = "Deep pine woods, logging trails and a quiet lake",
		Color = Color3.fromRGB(50, 120, 70),
		MapColor = Color3.fromRGB(62, 110, 70),
	},
	Mountains = {
		Name = "Greyspine Mountains",
		Blurb = "High rock, snowy peaks and a long way down",
		Color = Color3.fromRGB(170, 170, 185),
		MapColor = Color3.fromRGB(140, 136, 130),
	},
	Desert = {
		Name = "Saltbrush Desert",
		Blurb = "Dunes, red mesas and nothing for miles",
		Color = Color3.fromRGB(225, 170, 90),
		MapColor = Color3.fromRGB(214, 184, 126),
	},
	Swamp = {
		Name = "Mosswater Bayou",
		Blurb = "Murky water, cypress trees and stilt shacks",
		Color = Color3.fromRGB(110, 130, 70),
		MapColor = Color3.fromRGB(96, 112, 74),
	},
	Beach = {
		Name = "Palm Coast",
		Blurb = "White sand, warm surf and the boardwalk",
		Color = Color3.fromRGB(240, 220, 160),
		MapColor = Color3.fromRGB(236, 222, 170),
	},
	Ocean = {
		Name = "Opal Sea",
		Blurb = "Open water",
		Color = Color3.fromRGB(60, 140, 200),
		MapColor = Color3.fromRGB(64, 120, 168),
	},
}

-- Inland regions, drawn by hand in WorldDesign. Anything outside them is
-- the Palmhaven Outskirts (Meadow).
local BIOME_ORDER = { "Meadow", "Farmland", "Forest", "Mountains", "Desert", "Swamp" }
local BIOME_INDEX = {}
for i, name in BIOME_ORDER do
	BIOME_INDEX[name] = i
end
WorldMap.BiomeOrder = BIOME_ORDER

local BLEND = 280 -- how wide the soft edge between two regions is
local REGIONS: { { index: number, outline: Outline } } = {}
for name, points in Design.Regions do
	table.insert(REGIONS, { index = BIOME_INDEX[name], outline = makeOutline(points, BLEND, 5) })
end
local BASE = table.create(#BIOME_ORDER, 0)
for i, name in BIOME_ORDER do
	BASE[i] = Design.BaseHeight[name]
end

-- The coast, from the hand-drawn outline (out to 1600 studs either side)
local COAST = makeOutline(Design.Coast, 1600, 6)

-- How far inland a point is (negative = out at sea)
function WorldMap.coastDistance(x: number, z: number): number
	return insideDistance(COAST, x, z)
end

-- Lakes, the river and the offshore island -----------------------------------------

-- Lakes (from WorldDesign): X, Z is the middle of the first lobe, R the
-- reach of the whole lake from there
WorldMap.Lakes = {}
for _, lake in Design.Lakes do
	local first = lake.Lobes[1]
	local reach = 0
	for _, lobe in lake.Lobes do
		reach = max(reach, sqrt((lobe[1] - first[1]) ^ 2 + (lobe[2] - first[2]) ^ 2) + lobe[3])
	end
	table.insert(WorldMap.Lakes, {
		Name = lake.Name,
		X = first[1],
		Z = first[2],
		R = reach,
		Level = lake.Level,
		Lobes = lake.Lobes,
	})
end

WorldMap.Islands = Design.Islands

-- The Silverrun River runs from the mountains, down through the forest and
-- the bayou, into the sea.
WorldMap.River = {
	Name = "Silverrun River",
	Width = 56,
	Points = {
		Vector2.new(-2300, -5600),
		Vector2.new(-2700, -4300),
		Vector2.new(-2500, -3200),
		Vector2.new(-3000, -2100),
		Vector2.new(-3300, -900),
		Vector2.new(-3000, 300),
		Vector2.new(-3300, 1400),
		Vector2.new(-3700, 2400),
		Vector2.new(-4100, 3600),
		Vector2.new(-4300, 4600),
	},
}

-- Towns and places ----------------------------------------------------------------
-- R is the flat pad the town is built on. Level (optional) caps how high it sits.

WorldMap.Towns = {
	{
		Id = "Pinecrest",
		Name = "Pinecrest",
		Kind = "Logging town",
		Biome = "Forest",
		X = -4300,
		Z = -900,
		R = 300,
		Rot = 90,
	},
	{
		Id = "Ridgeview",
		Name = "Ridgeview",
		Kind = "Mountain village",
		Biome = "Mountains",
		X = -300,
		Z = -4700,
		R = 280,
		Level = 130,
		Rot = 0,
	},
	{ Id = "Harlow", Name = "Harlow", Kind = "Farm town", Biome = "Farmland", X = 3300, Z = -2700, R = 300, Rot = 0 },
	{
		Id = "Northfield",
		Name = "Northfield Farms",
		Kind = "Farmstead",
		Biome = "Farmland",
		X = 300,
		Z = -2600,
		R = 200,
		Rot = 0,
	},
	{
		Id = "Dustwater",
		Name = "Dustwater",
		Kind = "Desert town",
		Biome = "Desert",
		X = 4300,
		Z = 600,
		R = 320,
		Rot = 90,
	},
	{
		Id = "CoralBay",
		Name = "Coral Bay",
		Kind = "Beach boardwalk",
		Biome = "Beach",
		X = -900,
		Z = 1180,
		R = 240,
		Level = 4,
		Rot = 90,
	},
	{
		Id = "Mosswater",
		Name = "Mosswater",
		Kind = "Bayou village",
		Biome = "Swamp",
		X = -3200,
		Z = 2000,
		R = 220,
		Level = 6,
		Rot = 90,
	},
	-- points of interest
	{
		Id = "Observatory",
		Name = "Greyspine Observatory",
		Kind = "Observatory",
		Biome = "Mountains",
		X = 900,
		Z = -5500,
		R = 120,
		Level = 300,
		Rot = 0,
	},
	{
		Id = "Campground",
		Name = "Mirror Lake Campground",
		Kind = "Campground",
		Biome = "Forest",
		X = -5000,
		Z = -1650,
		R = 150,
		Rot = 0,
	},
	{
		Id = "Mine",
		Name = "Red Mesa Mine",
		Kind = "Abandoned mine",
		Biome = "Desert",
		X = 5900,
		Z = -800,
		R = 170,
		Rot = 90,
	},
	{
		Id = "Airstrip",
		Name = "Saltbrush Airfield",
		Kind = "Airstrip",
		Biome = "Desert",
		X = 3800,
		Z = 2050,
		R = 180,
		Rot = 90,
		Long = 760,
	},
	{
		Id = "Lighthouse",
		Name = "Gull Rock Lighthouse",
		Kind = "Lighthouse",
		Biome = "Beach",
		X = 1300,
		Z = 3300,
		R = 45,
		Rot = 0,
	},
	{
		Id = "Quarry",
		Name = "Stonegate Quarry",
		Kind = "Quarry",
		Biome = "Mountains",
		X = -3000,
		Z = -4600,
		R = 160,
		Level = 260,
		Rot = 0,
	},
	{
		Id = "Pier",
		Name = "Sunset Pier",
		Kind = "Pier",
		Biome = "Beach",
		X = 900,
		Z = 1250,
		R = 120,
		Level = 4,
		Rot = 0,
	},
	{
		Id = "Solar",
		Name = "Helio Solar Farm",
		Kind = "Solar farm",
		Biome = "Desert",
		X = 6200,
		Z = 1400,
		R = 220,
		Rot = 0,
	},
}
WorldMap.TownById = {}
for _, town in WorldMap.Towns do
	WorldMap.TownById[town.Id] = town
end

-- Roads ------------------------------------------------------------------------------
-- Kind "highway" is as wide as a city street (4 lanes); "country" is one lane
-- each way. Points are rough guides: the road is smoothed through them.
-- Start/End: a town id, or a city exit. Names show on signs and the map.

-- Speed is in studs a second (x 0.74 for mph); AI traffic cruises at about it
WorldMap.RoadKinds = {
	highway = { Width = 56, Lanes = 2, MaxGrade = 0.07, Speed = 88 },
	country = { Width = 30, Lanes = 1, MaxGrade = 0.1, Speed = 67 },
	mountain = { Width = 26, Lanes = 1, MaxGrade = 0.14, Speed = 47 },
	track = { Width = 22, Lanes = 1, MaxGrade = 0.13, Speed = 40, Dirt = true },
}

local CH = CITY_SPAN / 2
WorldMap.CityExits = {
	North = { X = 128, Z = -CH, Dir = Vector2.new(0, -1) },
	East = { X = CH, Z = 128, Dir = Vector2.new(1, 0) },
	West = { X = -CH, Z = -128, Dir = Vector2.new(-1, 0) },
	South = { X = -128, Z = CH, Dir = Vector2.new(0, 1) },
}

WorldMap.Roads = {
	{
		Name = "Route 9",
		Kind = "highway",
		From = "North",
		To = "Northfield",
		Points = { Vector2.new(128, -1300), Vector2.new(250, -2000) },
	},
	{
		Name = "Route 9",
		Kind = "highway",
		From = "Northfield",
		To = "Ridgeview",
		Points = { Vector2.new(250, -3300), Vector2.new(-150, -4100) },
	},
	{
		Name = "Sun Valley Highway",
		Kind = "highway",
		From = "East",
		To = "Dustwater",
		Points = { Vector2.new(1300, 128), Vector2.new(2100, 300), Vector2.new(3000, 650), Vector2.new(3700, 600) },
	},
	{
		Name = "Timberline Road",
		Kind = "highway",
		From = "West",
		To = "Pinecrest",
		Points = {
			Vector2.new(-1300, -128),
			Vector2.new(-2100, -300),
			Vector2.new(-2900, -650),
			Vector2.new(-3700, -900),
		},
	},
	{
		Name = "Coast Road",
		Kind = "country",
		From = "South",
		To = "CoralBay",
		Points = { Vector2.new(-128, 860), Vector2.new(-500, 880) },
	},
	{
		Name = "Seaview Drive",
		Kind = "country",
		From = "CoralBay",
		To = "Pier",
		Points = { Vector2.new(-450, 1240), Vector2.new(300, 1270) },
	},
	{
		Name = "Seaview Drive",
		Kind = "country",
		From = "Pier",
		To = "Airstrip",
		Points = { Vector2.new(1500, 1150), Vector2.new(2300, 1350), Vector2.new(3000, 1850) },
	},
	{
		Name = "Airfield Road",
		Kind = "country",
		From = "Airstrip",
		To = "Dustwater",
		Points = { Vector2.new(4100, 1500) },
	},
	{
		Name = "Bayou Road",
		Kind = "country",
		From = "CoralBay",
		To = "Mosswater",
		Points = { Vector2.new(-1400, 1250), Vector2.new(-2100, 1500), Vector2.new(-2700, 1900) },
	},
	{
		Name = "Cypress Lane",
		Kind = "country",
		From = "Mosswater",
		To = "Pinecrest",
		Points = { Vector2.new(-3600, 1500), Vector2.new(-4000, 700), Vector2.new(-4200, -200) },
	},
	{
		Name = "Lakeshore Trail",
		Kind = "track",
		From = "Pinecrest",
		To = "Campground",
		Points = { Vector2.new(-4600, -1200), Vector2.new(-4850, -1450) },
	},
	{
		Name = "Old Pass Road",
		Kind = "country",
		From = "Pinecrest",
		To = "Quarry",
		Points = {
			Vector2.new(-4200, -1700),
			Vector2.new(-3900, -2700),
			Vector2.new(-3400, -3700),
			Vector2.new(-3100, -4200),
		},
	},
	{
		Name = "Old Pass Road",
		Kind = "country",
		From = "Quarry",
		To = "Ridgeview",
		Points = { Vector2.new(-2400, -4500), Vector2.new(-1600, -4900), Vector2.new(-800, -4800) },
	},
	{
		Name = "Summit Road",
		Kind = "mountain",
		From = "Ridgeview",
		To = "Observatory",
		Points = {
			Vector2.new(500, -4700),
			Vector2.new(1050, -4850),
			Vector2.new(500, -5000),
			Vector2.new(1050, -5150),
			Vector2.new(700, -5300),
		},
	},
	{
		Name = "Harvest Road",
		Kind = "country",
		From = "Northfield",
		To = "Harlow",
		Points = { Vector2.new(900, -2450), Vector2.new(1800, -2550), Vector2.new(2800, -2700) },
	},
	{
		Name = "Mesa Highway",
		Kind = "country",
		From = "Harlow",
		To = "Dustwater",
		Points = { Vector2.new(3500, -2200), Vector2.new(3900, -1300), Vector2.new(4200, -400), Vector2.new(4300, 200) },
	},
	{
		Name = "Mine Road",
		Kind = "track",
		From = "Dustwater",
		To = "Mine",
		Points = { Vector2.new(4800, 500), Vector2.new(5400, 0), Vector2.new(5700, -500) },
	},
	{
		Name = "Solar Road",
		Kind = "track",
		From = "Airstrip",
		To = "Solar",
		Points = { Vector2.new(4700, 1900), Vector2.new(5600, 1600) },
	},
}

-- Ground height ----------------------------------------------------------------------

-- How far a spot is from the rough line of any road (up to 600). Mesas and
-- the like keep out of the way of the roads.
local guideCells: { [number]: { { number } } } = {}
do
	local CELL = 256
	local function addLine(ax: number, az: number, bx: number, bz: number)
		local reach = 600
		for i = floor((min(ax, bx) - reach) / CELL), floor((max(ax, bx) + reach) / CELL) do
			for j = floor((min(az, bz) - reach) / CELL), floor((max(az, bz) + reach) / CELL) do
				local k = (i + 512) * 1024 + (j + 512)
				local list = guideCells[k]
				if not list then
					list = {}
					guideCells[k] = list
				end
				table.insert(list, { ax, az, bx, bz })
			end
		end
	end
	local function endPos(id: string): (number, number)
		local town = WorldMap.TownById[id]
		if town then
			return town.X, town.Z
		end
		local exit = WorldMap.CityExits[id]
		return exit.X, exit.Z
	end
	for _, road in WorldMap.Roads do
		local px, pz = endPos(road.From)
		for _, p in road.Points do
			addLine(px, pz, p.X, p.Y)
			px, pz = p.X, p.Y
		end
		local ex, ez = endPos(road.To)
		addLine(px, pz, ex, ez)
	end
end

function WorldMap.routeClearance(x: number, z: number): number
	local list = guideCells[(floor(x / 256) + 512) * 1024 + (floor(z / 256) + 512)]
	if not list then
		return 600
	end
	local best = 600
	for _, l in list do
		local ax, az = l[1], l[2]
		local dx, dz = l[3] - ax, l[4] - az
		local len2 = dx * dx + dz * dz
		local t = if len2 > 0 then ((x - ax) * dx + (z - az) * dz) / len2 else 0
		t = if t < 0 then 0 elseif t > 1 then 1 else t
		local px, pz = ax + dx * t - x, az + dz * t - z
		local d = sqrt(px * px + pz * pz)
		if d < best then
			best = d
		end
	end
	return best
end

-- Landforms (all from WorldDesign) --------------------------------------------------

local function bump(s: number): number
	-- a smooth, rounded rise: 1 in the middle, 0 at the edge
	if s >= 1 then
		return 0
	end
	local t = 1 - s * s
	return t * t
end

type Seg = { ax: number, az: number, bx: number, bz: number, ha: number, hb: number, w: number }
local RIDGE_SEGS: { Seg } = {}
local RIDGE_BOX = { x0 = math.huge, z0 = math.huge, x1 = -math.huge, z1 = -math.huge }
for _, ridge in Design.Ridges do
	local pts = ridge.Points
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		table.insert(RIDGE_SEGS, { ax = a[1], az = a[2], bx = b[1], bz = b[2], ha = a[3], hb = b[3], w = ridge.Width })
		for _, p in { a, b } do
			RIDGE_BOX.x0 = min(RIDGE_BOX.x0, p[1] - ridge.Width)
			RIDGE_BOX.z0 = min(RIDGE_BOX.z0, p[2] - ridge.Width)
			RIDGE_BOX.x1 = max(RIDGE_BOX.x1, p[1] + ridge.Width)
			RIDGE_BOX.z1 = max(RIDGE_BOX.z1, p[2] + ridge.Width)
		end
	end
end
for _, peak in Design.Peaks do
	RIDGE_BOX.x0 = min(RIDGE_BOX.x0, peak.X - peak.R)
	RIDGE_BOX.z0 = min(RIDGE_BOX.z0, peak.Z - peak.R)
	RIDGE_BOX.x1 = max(RIDGE_BOX.x1, peak.X + peak.R)
	RIDGE_BOX.z1 = max(RIDGE_BOX.z1, peak.Z + peak.R)
end

-- The mountains: the highest ridge or peak over this spot
local function mountains(x: number, z: number): number
	if x < RIDGE_BOX.x0 or x > RIDGE_BOX.x1 or z < RIDGE_BOX.z0 or z > RIDGE_BOX.z1 then
		return 0
	end
	local h = 0
	for _, sg in RIDGE_SEGS do
		local dx, dz = sg.bx - sg.ax, sg.bz - sg.az
		local len2 = dx * dx + dz * dz
		local t = ((x - sg.ax) * dx + (z - sg.az) * dz) / len2
		t = if t < 0 then 0 elseif t > 1 then 1 else t
		local px, pz = sg.ax + dx * t - x, sg.az + dz * t - z
		local s = sqrt(px * px + pz * pz) / sg.w
		if s < 1 then
			-- a sharp crest with slopes that ease out at the bottom
			local v = (sg.ha + (sg.hb - sg.ha) * t) * (1 - s) ^ 1.6
			if v > h then
				h = v
			end
		end
	end
	for _, peak in Design.Peaks do
		local dx, dz = x - peak.X, z - peak.Z
		local s = sqrt(dx * dx + dz * dz) / peak.R
		if s < 1 then
			local v = peak.H * (1 - s) ^ 1.7
			if v > h then
				h = v
			end
		end
	end
	for _, basin in Design.Basins do
		local dx, dz = x - basin.X, z - basin.Z
		local s = sqrt(dx * dx + dz * dz) / basin.R
		if s < 1 then
			h -= basin.H * bump(s)
		end
	end
	return h
end

local function hills(x: number, z: number): number
	local h = 0
	for _, hill in Design.Hills do
		local dx, dz = x - hill.X, z - hill.Z
		if abs(dx) < hill.R and abs(dz) < hill.R then
			h += hill.H * bump(sqrt(dx * dx + dz * dz) / hill.R)
		end
	end
	return h
end

-- Mesas, buttes and dunes (they keep clear of the roads)
local function desertForms(x: number, z: number): number
	local h = 0
	for _, m in Design.Mesas do
		local dx, dz = x - m.X, z - m.Z
		local reach = max(m.RX, m.RZ) * 1.7
		if abs(dx) < reach and abs(dz) < reach then
			local a = rad(m.Rot)
			local c, sn = math.cos(a), math.sin(a)
			local lx, lz = dx * c - dz * sn, dx * sn + dz * c
			local e = sqrt((lx / m.RX) ^ 2 + (lz / m.RZ) ^ 2)
			local edge = 28 / min(m.RX, m.RZ)
			-- flat top, steep cliff, then a skirt of fallen rock
			local v = m.H * (1 - smooth(1 - edge, 1 + edge, e)) + m.H * 0.18 * (1 - smooth(1, 1.65, e))
			h = max(h, v)
		end
	end
	for _, f in Design.Dunes do
		local dx, dz = x - f.X, z - f.Z
		local reach = max(f.W, f.D) * 0.75
		if abs(dx) < reach and abs(dz) < reach then
			local a = rad(f.Rot)
			local c, sn = math.cos(a), math.sin(a)
			local u, v = dx * c - dz * sn, dx * sn + dz * c
			local env = (1 - smooth(0.65, 1, abs(u) / (f.W / 2))) * (1 - smooth(0.65, 1, abs(v) / (f.D / 2)))
			if env > 0 then
				-- rows of dunes, gently bending, with a long gentle side and a steep side
				local phase = (v + math.sin(u / 310) * 70) / f.Spacing
				local p = phase - floor(phase)
				local profile = if p < 0.72 then p / 0.72 else (1 - p) / 0.28
				profile = profile * profile * (3 - 2 * profile)
				h += f.H * profile * env * (0.8 + 0.2 * math.sin(u / 520))
			end
		end
	end
	if h > 0 then
		h *= smooth(90, 380, WorldMap.routeClearance(x, z))
	end
	return h
end

local function bayou(x: number, z: number): number
	local h = 0
	for _, pool in Design.Pools do
		local dx, dz = x - pool.X, z - pool.Z
		if abs(dx) < pool.R and abs(dz) < pool.R then
			h -= 6 * bump(sqrt(dx * dx + dz * dz) / pool.R)
		end
	end
	for _, ch in Design.Channels do
		local pts = ch.Points
		local half = ch.Width / 2 + 30
		for i = 1, #pts - 1 do
			local ax, az = pts[i][1], pts[i][2]
			local dx, dz = pts[i + 1][1] - ax, pts[i + 1][2] - az
			if
				x > min(ax, ax + dx) - half
				and x < max(ax, ax + dx) + half
				and z > min(az, az + dz) - half
				and z < max(az, az + dz) + half
			then
				local t = clamp01(((x - ax) * dx + (z - az) * dz) / (dx * dx + dz * dz))
				local px, pz = ax + dx * t - x, az + dz * t - z
				local d = sqrt(px * px + pz * pz)
				h = min(h, -ch.Depth * (1 - smooth(ch.Width * 0.3, half, d)))
			end
		end
	end
	for _, m in Design.Hummocks do
		local dx, dz = x - m.X, z - m.Z
		if abs(dx) < m.R and abs(dz) < m.R then
			h += m.H * bump(sqrt(dx * dx + dz * dz) / m.R)
		end
	end
	return h
end

local NB = #BIOME_ORDER
local weights = table.create(NB, 0)

-- How much each region counts at a point (soft at the borders). Returns
-- the strongest region too.
local function biomeWeights(x: number, z: number): number
	for i = 1, NB do
		weights[i] = 0
	end
	local total = 0
	for _, region in REGIONS do
		local d = insideDistance(region.outline, x, z)
		if d > -BLEND then
			local w = smooth(-BLEND, BLEND, d)
			if w > weights[region.index] then
				total += w - weights[region.index]
				weights[region.index] = w
			end
		end
	end
	-- the outskirts fill whatever's left
	if total < 1 then
		weights[1] += 1 - total
		total = 1
	end
	local best, bestW = 1, -1
	for i = 1, NB do
		weights[i] /= total
		if weights[i] > bestW then
			best, bestW = i, weights[i]
		end
	end
	return best
end

local function biomeHeight(x: number, z: number): number
	local h = 0
	for i = 1, NB do
		h += BASE[i] * weights[i]
	end
	h += mountains(x, z) + hills(x, z)
	if weights[5] > 0 then
		h += desertForms(x, z) * weights[5]
	end
	if weights[6] > 0 then
		h += bayou(x, z) * weights[6]
	end
	return h
end

local function cityFlat(x: number, z: number): number
	local d = max(abs(x), abs(z))
	return 1 - smooth(WorldMap.CityGroundHalf + 40, WorldMap.CityGroundHalf + 700, d)
end

-- Town pads: computed once (their level depends on the land around them)
local padLevels: { [string]: number } = {}

local function rawLand(x: number, z: number): (number, number)
	local best = biomeWeights(x, z)
	local h = biomeHeight(x, z)
	-- flatten into the city
	local cf = cityFlat(x, z)
	if cf > 0 then
		h = lerp(h, -0.3, cf)
	end
	return h, best
end

local function padShape(town, x: number, z: number): number
	local dx, dz = x - town.X, z - town.Z
	local r = town.R
	if r <= 0 then
		return 0
	end
	local d
	if town.Long then
		-- a long, thin pad (airstrip) along the town's direction
		local along = if town.Rot == 90 then dx else dz
		local across = if town.Rot == 90 then dz else dx
		local over = max(abs(along) - town.Long / 2, 0)
		d = sqrt(over * over + across * across)
	else
		d = sqrt(dx * dx + dz * dz)
	end
	return 1 - smooth(r, r + 260, d)
end

local function townLevel(town): number
	local level = padLevels[town.Id]
	if level then
		return level
	end
	-- average the ground over the pad, so the town sits naturally
	local sum, count = 0, 0
	for i = -2, 2 do
		for j = -2, 2 do
			local h = rawLand(town.X + i * town.R / 2.5, town.Z + j * town.R / 2.5)
			sum += h
			count += 1
		end
	end
	level = sum / count
	if town.Level then
		level = min(level, town.Level)
	end
	level = max(level, SEA + 6)
	level = math.round(level)
	padLevels[town.Id] = level
	return level
end
WorldMap.townLevel = townLevel

local lakeLevels: { [number]: number } = {}

-- 1 on a town pad or in the city (flat ground for buildings), 0 out in the wild
function WorldMap.flatness(x: number, z: number): number
	local f = cityFlat(x, z)
	for _, town in WorldMap.Towns do
		local dx, dz = x - town.X, z - town.Z
		if abs(dx) < town.R + 900 and abs(dz) < town.R + 900 then
			f = max(f, padShape(town, x, z))
		end
	end
	return f
end

-- How far outside a lake's shore a point is (negative = in the water)
local function lakeEdge(lake, x: number, z: number): number
	local dx, dz = x - lake.X, z - lake.Z
	if abs(dx) > lake.R * 1.7 or abs(dz) > lake.R * 1.7 then
		return lake.R
	end
	local e = math.huge
	for _, lobe in lake.Lobes do
		local lx, lz = x - lobe[1], z - lobe[2]
		e = min(e, sqrt(lx * lx + lz * lz) - lobe[3])
	end
	return e
end

-- The natural ground: biomes, coast, lakes, islands and town pads.
-- Returns height, biome index (or 0 for beach/sea) and coast distance.
function WorldMap.ground(x: number, z: number): (number, number, number)
	local coast = WorldMap.coastDistance(x, z)
	if coast < -400 then
		-- open sea: skip the land maths
		local h = SEA - 3 - min(-coast * 0.09, 110)
		for _, isl in WorldMap.Islands do
			local dx, dz = x - isl.X, z - isl.Z
			if dx * dx + dz * dz < (isl.R * 1.6) ^ 2 then
				coast = -399 -- near an island: do it properly
				break
			end
		end
		if coast < -400 then
			return h, 0, coast
		end
	end
	local h, best = rawLand(x, z)

	-- shoreline: a beach in most places, cliffs below the mountains
	local beachW = 190
	if best == 4 then
		beachW = 40
	elseif best == 6 then
		beachW = 90
	end
	if coast < 0 then
		local depth = min(-coast * 0.09, 110)
		h = SEA - 3 - depth
		best = 0
	elseif coast < beachW then
		local t = coast / beachW
		local beach = SEA - 3 + t * 7.5
		if best == 6 then
			beach = SEA - 1.5 + t * 2.5
		end
		h = beach
		if best ~= 6 then
			best = 0
		end
	else
		local t = smooth(beachW, beachW + 520, coast)
		local beachTop = if best == 6 then SEA + 1 else SEA + 4.5
		h = lerp(beachTop, h, t)
	end

	-- islands: the land (and its hills) rising out of the sea
	for _, isl in WorldMap.Islands do
		local dx, dz = x - isl.X, z - isl.Z
		local d = sqrt(dx * dx + dz * dz)
		if d < isl.R * 1.6 then
			local m = 1 - smooth(isl.R * 0.35, isl.R * 1.6, d)
			local top = rawLand(x, z)
			h = max(h, lerp(SEA - 30, top, m))
			if m > 0.5 then
				best = 4 -- rocky
			end
		end
	end

	-- lakes: a bowl with raised banks
	for k, lake in WorldMap.Lakes do
		local e = lakeEdge(lake, x, z)
		local bankW = lake.R * 0.6
		if e < bankW then
			local level = WorldMap.lakeLevel(k)
			local bank = level + 3 + max(e, 0) * 0.05
			h = lerp(h, max(h, bank), 1 - smooth(0, bankW, e))
			if e < 0 then
				local depth = 34 * smooth(0, lake.R * 0.45, -e) + 2
				h = min(h, level - depth)
			end
		end
	end

	-- town pads
	for _, town in WorldMap.Towns do
		local dx, dz = x - town.X, z - town.Z
		if abs(dx) < town.R + 900 and abs(dz) < town.R + 900 then
			local m = padShape(town, x, z)
			if m > 0 then
				h = lerp(h, townLevel(town), m)
			end
		end
	end
	return h, best, coast
end

function WorldMap.lakeLevel(k: number): number
	local level = lakeLevels[k]
	if level then
		return level
	end
	local lake = WorldMap.Lakes[k]
	level = lake.Level
	if level == 0 then
		local h = rawLand(lake.X, lake.Z)
		level = h - 20
	end
	level = floor(level / 4) * 4 -- water surfaces line up with terrain cells
	lakeLevels[k] = level
	return level
end

-- Which lake (if any) a point is in, and its water level
function WorldMap.lakeAt(x: number, z: number): number?
	for k, lake in WorldMap.Lakes do
		if lakeEdge(lake, x, z) < 0 then
			return WorldMap.lakeLevel(k)
		end
	end
	return nil
end

-- Biome weights at a point, for materials and scattering trees
function WorldMap.biomeAt(x: number, z: number): (string, number)
	local best = biomeWeights(x, z)
	return BIOME_ORDER[best], weights[best]
end

-- What to call the place you're standing in (for the location card)
function WorldMap.describe(x: number, z: number): (string, string, Color3)
	for _, town in WorldMap.Towns do
		local dx, dz = x - town.X, z - town.Z
		local r = max(town.R, 150) + 120
		if dx * dx + dz * dz < r * r then
			local biome = WorldMap.Biomes[town.Biome]
			return town.Name, town.Kind .. " - " .. biome.Name, biome.Color
		end
	end
	local coast = WorldMap.coastDistance(x, z)
	if coast < -40 then
		local b = WorldMap.Biomes.Ocean
		return b.Name, b.Blurb, b.Color
	end
	local name = WorldMap.biomeAt(x, z)
	if coast < 260 and name ~= "Swamp" and name ~= "Mountains" then
		name = "Beach"
	end
	local b = WorldMap.Biomes[name]
	return b.Name, b.Blurb, b.Color
end

return WorldMap
