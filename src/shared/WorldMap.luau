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

local WorldMap = {}

local W = Config.World
WorldMap.Half = W.Size / 2 -- the world runs from -Half to +Half on X and Z
WorldMap.Sea = -4 -- sea level (the city sits at 0)
WorldMap.SnowLine = 950

local SEA = WorldMap.Sea
local noise = math.noise
local abs, sqrt, exp, min, max, floor = math.abs, math.sqrt, math.exp, math.min, math.max, math.floor
local atan2, rad = math.atan2, math.rad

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

local SEED = (W.Seed % 997) * 1.618

-- Layered noise, roughly -1..1
local function fbm(x: number, z: number, octaves: number, salt: number): number
	local total, amp, freq, norm = 0, 1, 1, 0
	for _ = 1, octaves do
		total += noise(x * freq, z * freq, salt + SEED) * amp
		norm += amp
		amp *= 0.5
		freq *= 2.03
	end
	return total / norm * 1.6
end
WorldMap.fbm = fbm

-- Sharp mountain ridges, 0..1
local function ridged(x: number, z: number, octaves: number, salt: number): number
	local total, amp, freq, norm = 0, 1, 1, 0
	local weight = 1
	for _ = 1, octaves do
		local n = 1 - abs(noise(x * freq, z * freq, salt + SEED) * 1.6)
		n = clamp01(n)
		n *= n
		total += n * amp * weight
		weight = clamp01(n * 1.4)
		norm += amp
		amp *= 0.5
		freq *= 2.1
	end
	return total / norm
end

local function hash(x: number, z: number): number
	local h = math.sin(x * 12.9898 + z * 78.233 + SEED) * 43758.5453
	return h - floor(h)
end
WorldMap.hash = hash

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

-- Inland biomes, each with a few "anchor" points. A spot belongs to the
-- biome of the nearest anchor (with wobbly, blended borders).
local ANCHORS = {
	{ "Meadow", 0, 0 },
	{ "Meadow", -1500, -900 },
	{ "Farmland", 400, -2900 },
	{ "Farmland", 3700, -3300 },
	{ "Farmland", 2300, -1500 },
	{ "Forest", -4300, -900 },
	{ "Forest", -3500, -3400 },
	{ "Forest", -5900, 500 },
	{ "Forest", -1900, -2300 },
	{ "Mountains", -1300, -6200 },
	{ "Mountains", 1700, -6000 },
	{ "Mountains", -4300, -5900 },
	{ "Mountains", 4300, -5400 },
	{ "Desert", 4800, 300 },
	{ "Desert", 3300, 2400 },
	{ "Desert", 6000, -1700 },
	{ "Swamp", -2900, 1900 },
	{ "Swamp", -4700, 2500 },
}
local BIOME_ORDER = { "Meadow", "Farmland", "Forest", "Mountains", "Desert", "Swamp" }
local BIOME_INDEX = {}
for i, name in BIOME_ORDER do
	BIOME_INDEX[name] = i
end
WorldMap.BiomeOrder = BIOME_ORDER

-- The coast: how far the shore is from the city in each direction
-- (degrees: 0 = south, 90 = east, 180 = north, 270 = west)
local COAST = {
	{ 0, 1450 },
	{ 20, 1700 },
	{ 45, 4300 },
	{ 70, 6300 },
	{ 100, 7200 },
	{ 135, 7500 },
	{ 180, 7600 },
	{ 225, 7500 },
	{ 260, 7100 },
	{ 290, 6300 },
	{ 315, 4600 },
	{ 335, 2600 },
	{ 350, 1700 },
	{ 360, 1450 },
}

local function coastRadius(angle: number): number
	for i = 1, #COAST - 1 do
		local a, b = COAST[i], COAST[i + 1]
		if angle <= b[1] then
			local t = (angle - a[1]) / (b[1] - a[1])
			t = (1 - math.cos(t * math.pi)) / 2
			return lerp(a[2], b[2], t)
		end
	end
	return COAST[1][2]
end

-- How far inland a point is (negative = out at sea)
function WorldMap.coastDistance(x: number, z: number): number
	local r = sqrt(x * x + z * z)
	local angle = math.deg(atan2(x, z)) % 360
	local ux, uz = x / max(r, 1), z / max(r, 1)
	-- a ragged shoreline: bays and headlands
	local base = coastRadius(angle)
	local wobble = noise(ux * 3.1, uz * 3.1, 7.3 + SEED) * 520 + noise(ux * 11, uz * 11, 3.7 + SEED) * 140
	-- keep the shore by the city fairly even, so the beach is right there
	wobble *= 0.3 + 0.7 * smooth(1500, 4000, base)
	return base + wobble - r
end

-- Lakes, the river and the offshore island -----------------------------------------

WorldMap.Lakes = {
	{ Name = "Mirror Lake", X = -5200, Z = -2300, R = 520, Level = 40 },
	{ Name = "Glacier Tarn", X = 600, Z = -6700, R = 260, Level = 0 }, -- level set from the ground
}

WorldMap.Islands = {
	{ Name = "Gull Rock", X = 1300, Z = 3300, R = 330, Height = 60 },
}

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
		Level = 180,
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

local function biomeHeight(index: number, x: number, z: number): number
	if index == 1 then -- Meadow
		return 10 + fbm(x / 900, z / 900, 3, 1) * 16 + fbm(x / 160, z / 160, 2, 2) * 3
	elseif index == 2 then -- Farmland: wide, gentle swells
		return 22 + fbm(x / 1300, z / 1300, 3, 3) * 26 + fbm(x / 220, z / 220, 2, 4) * 2.5
	elseif index == 3 then -- Forest: hills
		local hills = fbm(x / 950, z / 950, 4, 5)
		return 70 + hills * 80 + fbm(x / 200, z / 200, 3, 6) * 14
	elseif index == 4 then -- Mountains
		local r = ridged(x / 2300, z / 2300, 5, 7)
		local bulk = fbm(x / 3000, z / 3000, 2, 8) * 0.5 + 0.5
		return 220 + r * 1350 * (0.55 + 0.45 * bulk) + fbm(x / 140, z / 140, 2, 9) * 10
	elseif index == 5 then -- Desert: dunes and flat-topped mesas
		local dunes = abs(noise(x / 340 + noise(x / 900, z / 900, 10.5 + SEED), z / 520, 11 + SEED)) * 14
		local m = fbm(x / 900, z / 900, 3, 12)
		local mesa = smooth(0.32, 0.38, m) * 110 + smooth(0.55, 0.6, m) * 60
		if mesa > 0 then
			mesa *= smooth(90, 380, WorldMap.routeClearance(x, z))
		end
		return 18 + fbm(x / 1500, z / 1500, 2, 13) * 18 + dunes + mesa
	else -- Swamp: just above and below the water
		return SEA + 1 + fbm(x / 260, z / 260, 3, 14) * 6 + fbm(x / 60, z / 60, 2, 15) * 1.2
	end
end

local NB = #BIOME_ORDER
local weights = table.create(NB, 0)
local dists = table.create(#ANCHORS, 0)

-- Blend weights of each biome at a point. Returns the strongest biome too.
local function biomeWeights(x: number, z: number): number
	local wx = x
		+ noise(x / 3200, z / 3200, 21 + SEED) * 1500
		+ noise(x / 900, z / 900, 22 + SEED) * 420
		+ noise(x / 280, z / 280, 25 + SEED) * 110
	local wz = z
		+ noise(x / 3200, z / 3200, 23 + SEED) * 1500
		+ noise(x / 900, z / 900, 24 + SEED) * 420
		+ noise(x / 280, z / 280, 26 + SEED) * 110
	for i = 1, NB do
		weights[i] = 0
	end
	local best, bestD = 1, math.huge
	for k, a in ANCHORS do
		local dx, dz = wx - a[2], wz - a[3]
		local d = sqrt(dx * dx + dz * dz)
		dists[k] = d
		if d < bestD then
			bestD = d
			best = BIOME_INDEX[a[1]]
		end
	end
	local total = 0
	for k, a in ANCHORS do
		local w = exp(-(dists[k] - bestD) / 380)
		local i = BIOME_INDEX[a[1]]
		if w > weights[i] then
			total += w - weights[i]
			weights[i] = w
		end
	end
	for i = 1, NB do
		weights[i] /= total
	end
	return best
end

local function cityFlat(x: number, z: number): number
	local d = max(abs(x), abs(z))
	return 1 - smooth(WorldMap.CityGroundHalf + 40, WorldMap.CityGroundHalf + 700, d)
end

-- Town pads: computed once (their level depends on the land around them)
local padLevels: { [string]: number } = {}

local function rawLand(x: number, z: number): (number, number)
	local best = biomeWeights(x, z)
	local h = 0
	for i = 1, NB do
		local w = weights[i]
		if w > 0.002 then
			h += biomeHeight(i, x, z) * w
		end
	end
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

-- The natural ground: biomes, coast, lakes, islands and town pads.
-- Returns height, biome index (or 0 for beach/sea) and coast distance.
function WorldMap.ground(x: number, z: number): (number, number, number)
	local coast = WorldMap.coastDistance(x, z)
	if coast < -400 then
		-- open sea: skip the land maths
		local h = SEA - 3 - min(-coast * 0.09, 110) + fbm(x / 400, z / 400, 2, 30) * 4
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
		h = SEA - 3 - depth + fbm(x / 400, z / 400, 2, 30) * 4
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

	-- islands
	for _, isl in WorldMap.Islands do
		local dx, dz = x - isl.X, z - isl.Z
		local d = sqrt(dx * dx + dz * dz)
		if d < isl.R * 1.6 then
			local m = 1 - smooth(isl.R * 0.35, isl.R * 1.6, d)
			local top = isl.Height * (0.75 + fbm(x / 120, z / 120, 2, 31) * 0.35)
			h = max(h, lerp(SEA - 30, top, m))
			if m > 0.5 then
				best = 4 -- rocky
			end
		end
	end

	-- lakes: a bowl with raised banks
	for k, lake in WorldMap.Lakes do
		local dx, dz = x - lake.X, z - lake.Z
		local d = sqrt(dx * dx + dz * dz) * (1 + noise(dx / 300, dz / 300, 40 + k) * 0.18)
		if d < lake.R * 1.8 then
			local level = WorldMap.lakeLevel(k)
			local bank = level + 3 + (d - lake.R) * 0.05
			h = lerp(h, max(h, bank), 1 - smooth(lake.R, lake.R * 1.8, d))
			if d < lake.R then
				local depth = 34 * smooth(lake.R, lake.R * 0.35, d) + 2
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
		local dx, dz = x - lake.X, z - lake.Z
		local d = sqrt(dx * dx + dz * dz) * (1 + noise(dx / 300, dz / 300, 40 + k) * 0.18)
		if d < lake.R then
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
