-- The hand-made design of the island around Palmhaven.
--
-- Every coastline point, region border, mountain ridge, peak, hill, mesa,
-- dune field, lake, swamp pool, farm field and forest is written out here
-- by hand, with its position and size. Nothing is random. WorldMap turns
-- this list into the shape of the ground; the terrain and trees are then
-- built from it once in Studio and saved with the place (see
-- OpenWorld.bakeWorld), where you can keep changing them by hand.
--
-- Directions: north is -Z, east is +X, positions are in studs (1 stud is
-- about 33 cm). The city covers roughly -790..790 on both axes.
-- To change the land: edit a number here, then bake again in Studio.

local Design = {}

-- The coast, going clockwise (east from the city's beach, round the north,
-- and back along the bayou). The shore is smoothed through these points.
Design.Coast = {
	{ 0, 1480 }, -- Palmhaven Beach, south of the city
	{ 500, 1460 },
	{ 900, 1430 }, -- Sunset Pier
	{ 1250, 1700 },
	{ 1500, 2250 }, -- East Cove headland
	{ 2050, 2750 },
	{ 2700, 3050 },
	{ 3300, 2900 }, -- Saltbrush Bay
	{ 3900, 3100 },
	{ 4700, 2900 },
	{ 5400, 2650 },
	{ 5950, 2200 },
	{ 6450, 1200 },
	{ 6800, 300 },
	{ 7100, -500 }, -- Cape Helio
	{ 7100, -1300 },
	{ 6850, -2450 },
	{ 6300, -3300 }, -- Red Cove
	{ 6450, -3950 },
	{ 5750, -4800 },
	{ 4800, -5750 },
	{ 3750, -6500 },
	{ 2600, -7100 },
	{ 1300, -7450 },
	{ 0, -7600 }, -- the Greyspine cliffs
	{ -1300, -7450 },
	{ -2600, -7100 },
	{ -3750, -6550 },
	{ -4800, -5800 },
	{ -5700, -4850 },
	{ -6350, -3700 },
	{ -6750, -2500 },
	{ -7100, -1300 }, -- Cape Timber
	{ -6950, 0 },
	{ -6450, 1100 },
	{ -5950, 2150 },
	{ -5100, 2900 },
	{ -4400, 3350 }, -- Silverrun mouth
	{ -3650, 3150 },
	{ -2800, 3250 },
	{ -2100, 2850 },
	{ -1600, 2250 },
	{ -1250, 1700 }, -- Coral Point
	{ -900, 1500 }, -- Coral Bay beach
	{ -450, 1490 },
}

-- Region borders. Anything not inside one of these is the Palmhaven
-- Outskirts (open meadow). Neighbours share border points so they meet
-- cleanly; points outside the coast are fine (the sea covers them).
Design.Regions = {
	Mountains = {
		{ -8400, -3000 },
		{ -7400, -3000 },
		{ -6200, -3600 },
		{ -4900, -4300 },
		{ -3900, -3900 },
		{ -3100, -4000 },
		{ -2200, -4300 },
		{ -1300, -4000 },
		{ -400, -4000 },
		{ 600, -4200 },
		{ 1700, -4500 },
		{ 2800, -4300 },
		{ 3900, -4600 },
		{ 5000, -4100 },
		{ 6000, -3600 },
		{ 7200, -3200 },
		{ 8400, -3000 },
		{ 8400, -8400 },
		{ -8400, -8400 },
	},
	Forest = {
		{ -8400, -3000 },
		{ -7400, -3000 },
		{ -6200, -3600 },
		{ -4900, -4300 },
		{ -3900, -3900 },
		{ -3100, -4000 },
		{ -2200, -4300 },
		{ -1300, -4000 },
		{ -1200, -3200 },
		{ -1700, -2400 },
		{ -1500, -1700 },
		{ -2100, -1100 },
		{ -2300, -300 },
		{ -2100, 500 },
		{ -2500, 1100 },
		{ -3600, 1200 },
		{ -4600, 1300 },
		{ -5600, 1500 },
		{ -8400, 1400 },
	},
	Swamp = {
		{ -8400, 1400 },
		{ -5600, 1500 },
		{ -4600, 1300 },
		{ -3600, 1200 },
		{ -2500, 1100 },
		{ -2000, 1600 },
		{ -1750, 2300 },
		{ -1900, 3400 },
		{ -3000, 4300 },
		{ -8400, 4600 },
	},
	Farmland = {
		{ -1300, -4000 },
		{ -400, -4000 },
		{ 600, -4200 },
		{ 1700, -4500 },
		{ 2800, -4300 },
		{ 3900, -4600 },
		{ 5000, -4100 },
		{ 4700, -3200 },
		{ 4000, -2200 },
		{ 3200, -1500 },
		{ 2400, -1300 },
		{ 1600, -1500 },
		{ 800, -1300 },
		{ 0, -1300 },
		{ -800, -1600 },
		{ -1500, -1700 },
		{ -1700, -2400 },
		{ -1200, -3200 },
	},
	Desert = {
		{ 5000, -4100 },
		{ 6000, -3600 },
		{ 7200, -3200 },
		{ 8400, -3000 },
		{ 8400, 3900 },
		{ 2600, 3900 },
		{ 2100, 2800 },
		{ 1900, 2000 },
		{ 2000, 1200 },
		{ 2200, 300 },
		{ 2700, -600 },
		{ 3200, -1500 },
		{ 4000, -2200 },
		{ 4700, -3200 },
	},
}

-- Ground level of each region before the landforms below are added
Design.BaseHeight = {
	Meadow = 10,
	Farmland = 22,
	Forest = 55,
	Mountains = 120,
	Desert = 20,
	Swamp = -3, -- just above the water (sea level is -4)
}

-- Landforms -------------------------------------------------------------------------

-- Mountain ridges: a line of points along the crest, each with its height
-- above the region's ground. Width is how far the slopes run out to each side.
Design.Ridges = {
	{
		Name = "Greyspine Ridge",
		Width = 1150,
		Points = {
			{ -6300, -6200, 650 },
			{ -5300, -6300, 950 },
			{ -4300, -6550, 1150 },
			{ -3300, -6750, 1000 },
			{ -2300, -6650, 1250 },
			{ -1300, -6500, 1400 },
			{ -300, -6950, 1250 },
			{ 1100, -7000, 1100 },
			{ 1900, -6400, 1250 },
			{ 3200, -6650, 1300 },
			{ 4300, -6000, 1050 },
			{ 5400, -5300, 750 },
		},
	},
	{
		Name = "Stonegate Spur", -- runs down to the quarry
		Width = 650,
		Points = { { -3700, -6300, 750 }, { -3400, -5600, 520 }, { -3350, -5050, 260 } },
	},
	{
		Name = "Lookout Spur", -- the observatory sits at its foot
		Width = 600,
		Points = { { 1600, -6350, 820 }, { 1200, -5850, 520 }, { 900, -5450, 300 }, { 750, -5050, 90 } },
	},
	{
		Name = "Ridgeview Spur", -- shelters the village from the west
		Width = 550,
		Points = { { -1600, -6200, 700 }, { -1400, -5500, 420 }, { -1150, -4950, 160 } },
	},
	{
		Name = "Ironback",
		Width = 700,
		Points = { { 3900, -6300, 850 }, { 4300, -5400, 520 }, { 4500, -4800, 230 } },
	},
	{
		Name = "Westwall",
		Width = 800,
		Points = { { -6400, -5300, 600 }, { -5600, -4700, 420 }, { -5200, -4200, 180 } },
	},
	{
		Name = "Sawtooth",
		Width = 500,
		Points = { { 400, -6700, 650 }, { 100, -6050, 450 }, { -200, -5500, 220 } },
	},
	-- shorter spurs falling off the main ridge, with gullies between them
	{
		Name = "Hawk Spur",
		Width = 420,
		Points = { { -5000, -6400, 800 }, { -4900, -5600, 430 }, { -4700, -5100, 160 } },
	},
	{
		Name = "Cutback Spur",
		Width = 380,
		Points = { { -2800, -6700, 820 }, { -2600, -5900, 470 }, { -2450, -5350, 170 } },
	},
	{ Name = "Tarn Spur", Width = 400, Points = { { -500, -6900, 760 }, { -800, -6100, 460 }, { -750, -5600, 200 } } },
	{
		Name = "Glassy Spur",
		Width = 420,
		Points = { { 2600, -6550, 820 }, { 2500, -5800, 470 }, { 2300, -5250, 180 } },
	},
	{
		Name = "Hollow Spur",
		Width = 380,
		Points = { { 3600, -6400, 760 }, { 3350, -5600, 420 }, { 3250, -5100, 150 } },
	},
	{ Name = "Far Spur", Width = 450, Points = { { 5100, -5500, 600 }, { 5400, -4800, 330 }, { 5500, -4400, 120 } } },
	-- northern spurs dropping to the sea cliffs
	{ Name = "Cliffside", Width = 380, Points = { { -3300, -6750, 700 }, { -3200, -7200, 520 } } },
	{ Name = "Gull Cliffs", Width = 380, Points = { { 1100, -7000, 700 }, { 1300, -7350, 480 } } },
	{ Name = "North Horn", Width = 360, Points = { { 3800, -6300, 650 }, { 4100, -6700, 420 } } },
}

-- Peaks: a summit standing up from the ridge (H above the region's ground)
Design.Peaks = {
	{ Name = "Mount Greyspine", X = -1300, Z = -6550, R = 950, H = 1580 },
	{ Name = "Frostcap", X = -4300, Z = -6550, R = 800, H = 1250 },
	{ Name = "Iron Peak", X = 3200, Z = -6650, R = 850, H = 1420 },
	{ Name = "Sentinel", X = 1900, Z = -6450, R = 700, H = 1300 },
	{ Name = "Old Baldy", X = -2600, Z = -6600, R = 650, H = 1150 },
	{ Name = "Kestrel Peak", X = 4600, Z = -5900, R = 700, H = 1050 },
	{ Name = "Westwatch", X = -5600, Z = -5900, R = 700, H = 900 },
	{ Name = "The Needle", X = -300, Z = -6950, R = 420, H = 1330 },
	{ Name = "Twin Horns (west)", X = 1050, Z = -7000, R = 480, H = 1180 },
	{ Name = "Twin Horns (east)", X = 1450, Z = -6900, R = 420, H = 1120 },
	{ Name = "Crag Top", X = -3500, Z = -6800, R = 520, H = 1080 },
	{ Name = "Grey Lady", X = 4150, Z = -6150, R = 520, H = 1080 },
}

-- Hollows cut into the mountains (H is how deep)
Design.Basins = {
	{ Name = "Glacier Tarn cirque", X = 650, Z = -6650, R = 620, H = 420 },
	{ Name = "Quarry hollow", X = -3000, Z = -4600, R = 380, H = 60 },
}

-- Rolling hills: a rounded rise (R across the base, H tall)
Design.Hills = {
	-- Palmhaven Outskirts
	{ X = -1600, Z = -1100, R = 650, H = 22 },
	{ X = 1700, Z = -600, R = 700, H = 26 },
	{ X = -1700, Z = 600, R = 500, H = 14 },
	{ X = 1500, Z = 900, R = 450, H = 12 },
	-- Harlow Valley
	{ X = 1500, Z = -3100, R = 1100, H = 30 },
	{ X = 2900, Z = -1900, R = 900, H = 22 },
	{ X = 4200, Z = -3400, R = 1000, H = 40 },
	{ X = 600, Z = -1900, R = 700, H = 16 },
	{ X = 2300, Z = -4000, R = 900, H = 45 },
	{ X = -700, Z = -3300, R = 800, H = 35 },
	-- Timberline Forest
	{ X = -2300, Z = -3000, R = 1125, H = 110 }, -- Bear Hill
	{ X = -4700, Z = -3500, R = 1350, H = 140 }, -- Lynx Ridge
	{ X = -5900, Z = -1000, R = 1050, H = 95 },
	{ X = -3700, Z = 200, R = 975, H = 70 },
	{ X = -5700, Z = 900, R = 1050, H = 110 },
	{ X = -2600, Z = -1700, R = 900, H = 60 },
	{ X = -6600, Z = -2300, R = 1050, H = 120 },
	{ X = -3300, Z = -3700, R = 900, H = 90 },
	{ X = -1800, Z = -200, R = 750, H = 35 },
	{ X = -6500, Z = 300, R = 900, H = 90 },
	{ X = -4900, Z = -200, R = 675, H = 50 },
	{ X = -3900, Z = -2300, R = 825, H = 75 },
	-- foothills below the mountains
	{ X = -5600, Z = -4200, R = 800, H = 140 },
	{ X = 2800, Z = -4900, R = 800, H = 160 },
	{ X = 4800, Z = -4600, R = 700, H = 140 },
	{ X = -2200, Z = -4900, R = 700, H = 120 },
	-- Gull Rock (the lighthouse island)
	{ X = 1300, Z = 3300, R = 420, H = 62 },
	{ X = 1480, Z = 3190, R = 200, H = 26 },
	{ X = 1160, Z = 3420, R = 160, H = 14 },
}

-- Islands: where land rises out of the sea away from the coast
Design.Islands = {
	{ Name = "Gull Rock", X = 1300, Z = 3300, R = 330 },
}

-- Flat-topped desert mesas and buttes: an oval RX by RZ, turned Rot
-- degrees, standing H tall with steep sides
Design.Mesas = {
	{ Name = "Red Mesa", X = 6450, Z = -1450, RX = 420, RZ = 260, Rot = 30, H = 130 },
	{ Name = "Twin Buttes (north)", X = 5200, Z = -2350, RX = 160, RZ = 140, Rot = 0, H = 150 },
	{ Name = "Twin Buttes (south)", X = 5560, Z = -2150, RX = 130, RZ = 120, Rot = 0, H = 120 },
	{ Name = "Table Rock", X = 6950, Z = 800, RX = 300, RZ = 200, Rot = -20, H = 90 },
	{ Name = "Coyote Mesa", X = 5000, Z = 2150, RX = 350, RZ = 220, Rot = 60, H = 80 },
	{ Name = "Sentinel Butte", X = 2950, Z = -350, RX = 120, RZ = 120, Rot = 0, H = 110 },
	{ Name = "Broken Mesa", X = 7300, Z = -2200, RX = 260, RZ = 380, Rot = 10, H = 100 },
	{ Name = "Dusk Mesa", X = 4250, Z = 2600, RX = 200, RZ = 160, Rot = 0, H = 70 },
	{ Name = "Hat Rock", X = 3600, Z = -1700, RX = 90, RZ = 90, Rot = 0, H = 75 },
	{ Name = "Long Mesa", X = 6050, Z = -2900, RX = 500, RZ = 170, Rot = -15, H = 95 },
}

-- Sand dune fields: rows of dunes Spacing apart, across a W by D patch
-- turned Rot degrees, up to H tall
Design.Dunes = {
	{ Name = "Saltbrush Dunes", X = 6550, Z = -250, W = 1300, D = 1900, Rot = 25, H = 18, Spacing = 240 },
	{ Name = "Little Sands", X = 2800, Z = 1900, W = 650, D = 900, Rot = -10, H = 12, Spacing = 200 },
}

-- Bayou pools (dips below the water) and hummocks (dry mounds)
Design.Pools = {
	{ X = -2650, Z = 1500, R = 160 },
	{ X = -2900, Z = 2450, R = 210 },
	{ X = -3550, Z = 1650, R = 140 },
	{ X = -3800, Z = 2350, R = 240 },
	{ X = -4300, Z = 1850, R = 180 },
	{ X = -4700, Z = 2550, R = 260 },
	{ X = -5200, Z = 1900, R = 170 },
	{ X = -5600, Z = 2450, R = 200 },
	{ X = -2400, Z = 2900, R = 180 },
	{ X = -3300, Z = 2900, R = 230 },
	{ X = -4100, Z = 2950, R = 200 },
	{ X = -2200, Z = 2100, R = 130 },
	{ X = -5000, Z = 1550, R = 120 },
	{ X = -6000, Z = 1850, R = 150 },
	{ X = -3500, Z = 1300, R = 110 },
}
-- Bayou channels: winding sloughs of open water (Width wide, Depth deep)
Design.Channels = {
	{
		Width = 90,
		Depth = 7,
		Points = {
			{ -2300, 1300 },
			{ -2700, 1800 },
			{ -2600, 2300 },
			{ -3000, 2700 },
			{ -3600, 2750 },
			{ -4100, 3150 },
		},
	},
	{
		Width = 70,
		Depth = 6,
		Points = {
			{ -3500, 1400 },
			{ -3900, 1700 },
			{ -4400, 1650 },
			{ -4900, 2000 },
			{ -5400, 2100 },
			{ -5900, 2550 },
		},
	},
	{ Width = 60, Depth = 6, Points = { { -4300, 2000 }, { -4500, 2500 }, { -4300, 2900 } } },
	{ Width = 80, Depth = 6, Points = { { -1900, 2500 }, { -2300, 2700 }, { -2600, 3100 } } },
	{ Width = 60, Depth = 5, Points = { { -5200, 1700 }, { -5500, 1600 }, { -6100, 1900 } } },
}
Design.Hummocks = {
	{ X = -2800, Z = 1950, R = 120, H = 5 },
	{ X = -3500, Z = 2600, R = 90, H = 4 },
	{ X = -4400, Z = 2300, R = 140, H = 5 },
	{ X = -4900, Z = 2200, R = 100, H = 4 },
	{ X = -5300, Z = 2700, R = 130, H = 6 },
	{ X = -2500, Z = 2500, R = 80, H = 4 },
	{ X = -3900, Z = 1950, R = 110, H = 5 },
	{ X = -5800, Z = 2100, R = 120, H = 5 },
}

-- Lakes: each is a few overlapping round lobes. Level is the water
-- height (0 = worked out from the ground around it).
Design.Lakes = {
	{
		Name = "Mirror Lake",
		Level = 40,
		Lobes = { { -5200, -2300, 470 }, { -5560, -2020, 300 }, { -4880, -2600, 260 }, { -5420, -2620, 220 } },
	},
	{
		Name = "Glacier Tarn",
		Level = 0,
		Lobes = { { 600, -6700, 230 }, { 790, -6600, 160 } },
	},
}

-- Farm fields around Harlow and Northfield: X, Z is the middle, W by D,
-- and Crop is wheat, ploughed earth or green crops
Design.Fields = {
	-- Harlow, west side
	{ X = 2550, Z = -2350, W = 420, D = 300, Crop = "wheat" },
	{ X = 2550, Z = -2700, W = 420, D = 300, Crop = "green" },
	{ X = 2550, Z = -3050, W = 420, D = 300, Crop = "ploughed" },
	{ X = 2100, Z = -2550, W = 380, D = 560, Crop = "wheat" },
	{ X = 2100, Z = -3150, W = 380, D = 520, Crop = "green" },
	-- Harlow, east side
	{ X = 4050, Z = -2350, W = 420, D = 300, Crop = "ploughed" },
	{ X = 4050, Z = -2700, W = 420, D = 300, Crop = "wheat" },
	{ X = 4050, Z = -3050, W = 420, D = 300, Crop = "wheat" },
	{ X = 4500, Z = -2700, W = 380, D = 900, Crop = "green" },
	-- Harlow, north
	{ X = 3100, Z = -3500, W = 500, D = 360, Crop = "wheat" },
	{ X = 3650, Z = -3500, W = 500, D = 360, Crop = "ploughed" },
	{ X = 3100, Z = -3900, W = 500, D = 360, Crop = "green" },
	{ X = 3650, Z = -3900, W = 500, D = 360, Crop = "wheat" },
	-- Harlow, south
	{ X = 3000, Z = -1950, W = 460, D = 320, Crop = "green" },
	{ X = 3550, Z = -1950, W = 460, D = 320, Crop = "wheat" },
	-- Northfield
	{ X = -200, Z = -2300, W = 380, D = 300, Crop = "wheat" },
	{ X = -200, Z = -2950, W = 380, D = 360, Crop = "ploughed" },
	{ X = 800, Z = -2350, W = 380, D = 340, Crop = "green" },
	{ X = 800, Z = -2900, W = 380, D = 360, Crop = "wheat" },
	{ X = 1350, Z = -2600, W = 420, D = 700, Crop = "wheat" },
	{ X = -700, Z = -2600, W = 380, D = 700, Crop = "green" },
	{ X = 1350, Z = -1950, W = 420, D = 380, Crop = "ploughed" },
	{ X = 300, Z = -3400, W = 600, D = 300, Crop = "wheat" },
}

-- Trees and plants ----------------------------------------------------------------
-- Each patch is a circle (X, Z, R) planted with a mix of things; the
-- numbers are how many per 256 x 256 studs. Plants stay off roads, rivers,
-- towns, water and cliffs. After baking, every tree is an ordinary model
-- you can move or delete in Studio.

Design.Vegetation = {
	-- Timberline Forest
	{
		Name = "Timberline North",
		X = -3300,
		Z = -3300,
		R = 1300,
		Mix = { pine = 22, fir = 9, birch = 2, bush = 4, boulder = 1 },
	},
	{ Name = "Lynx Woods", X = -5300, Z = -3400, R = 1100, Mix = { pine = 24, fir = 10, bush = 3, boulder = 1 } },
	{ Name = "Mirror Lake Woods", X = -5600, Z = -1700, R = 900, Mix = { pine = 16, birch = 6, fir = 4, bush = 5 } },
	{ Name = "Pinecrest Woods", X = -4500, Z = -1100, R = 950, Mix = { pine = 20, fir = 8, birch = 3, bush = 4 } },
	{
		Name = "Bear Hill",
		X = -2400,
		Z = -2600,
		R = 900,
		Mix = { pine = 18, fir = 6, birch = 4, bush = 4, boulder = 1 },
	},
	{ Name = "Cape Timber Woods", X = -6300, Z = -500, R = 800, Mix = { pine = 22, fir = 10, bush = 3 } },
	{ Name = "Silverrun Woods", X = -3200, Z = -400, R = 900, Mix = { pine = 14, birch = 8, oak = 3, bush = 6 } },
	{ Name = "Southwood", X = -4900, Z = 600, R = 900, Mix = { pine = 16, fir = 6, birch = 4, bush = 5 } },
	{ Name = "Birch Hollow", X = -2300, Z = -1300, R = 500, Mix = { birch = 18, oak = 4, bush = 6 } },
	-- mountain slopes (pines thin out higher up; nothing above the tree line)
	{ Name = "Greyspine West Slopes", X = -4300, Z = -5000, R = 1300, Mix = { pine = 10, fir = 7, boulder = 4 } },
	{ Name = "Greyspine Middle Slopes", X = -1000, Z = -5300, R = 1200, Mix = { pine = 8, fir = 6, boulder = 4 } },
	{ Name = "Greyspine East Slopes", X = 2600, Z = -5400, R = 1300, Mix = { pine = 8, fir = 6, boulder = 4 } },
	{ Name = "Ironback Slopes", X = 4900, Z = -4900, R = 900, Mix = { pine = 6, fir = 5, boulder = 5 } },
	{ Name = "High Rocks", X = -1000, Z = -6600, R = 2400, Mix = { boulder = 3 } },
	{ Name = "High Rocks East", X = 3000, Z = -6500, R = 1800, Mix = { boulder = 3 } },
	-- Harlow Valley: hedgerow trees and hay
	{ Name = "Harlow Meadows", X = 3300, Z = -2700, R = 1400, Mix = { oak = 3, bush = 3, hay = 4 } },
	{ Name = "Northfield Meadows", X = 300, Z = -2600, R = 1100, Mix = { oak = 3, bush = 3, hay = 4 } },
	{ Name = "Valley Copse", X = 1900, Z = -1700, R = 450, Mix = { oak = 16, birch = 4, bush = 6 } },
	{ Name = "Windbreak Wood", X = 4400, Z = -3800, R = 400, Mix = { oak = 14, pine = 6, bush = 4 } },
	{ Name = "Hilltop Oaks", X = 2300, Z = -4000, R = 500, Mix = { oak = 10, bush = 4 } },
	-- Palmhaven Outskirts
	{ Name = "Outskirts West", X = -1500, Z = -600, R = 900, Mix = { oak = 5, birch = 2, bush = 8 } },
	{ Name = "Outskirts North", X = 600, Z = -1100, R = 700, Mix = { oak = 4, birch = 2, bush = 7 } },
	{ Name = "Outskirts East", X = 1600, Z = 200, R = 800, Mix = { oak = 5, bush = 8 } },
	{ Name = "Sunset Park Oaks", X = -1300, Z = 700, R = 400, Mix = { oak = 12, birch = 4, bush = 6 } },
	-- Saltbrush Desert
	{ Name = "Cactus Flats", X = 5200, Z = -800, R = 1500, Mix = { cactus = 8, dry = 5, dead = 1, boulder = 2 } },
	{ Name = "Mesa Country", X = 6000, Z = -2300, R = 1300, Mix = { cactus = 6, dry = 6, boulder = 3 } },
	{ Name = "Coyote Flats", X = 4600, Z = 1800, R = 1200, Mix = { cactus = 7, dry = 5, dead = 1 } },
	{ Name = "Western Scrub", X = 2900, Z = 700, R = 900, Mix = { cactus = 5, dry = 7, boulder = 1 } },
	-- Mosswater Bayou
	{
		Name = "Mosswater Bayou",
		X = -3700,
		Z = 2200,
		R = 1600,
		Mix = { cypress = 13, dead = 3, lily = 6, reedbush = 6 },
	},
	{ Name = "Silverrun Delta", X = -4500, Z = 3000, R = 800, Mix = { cypress = 16, lily = 8, reedbush = 6 } },
	{ Name = "Far Bayou", X = -5800, Z = 2000, R = 800, Mix = { cypress = 12, dead = 4, reedbush = 5 } },
	-- palms along the beaches
	{ Name = "Palmhaven Beach Palms", X = 0, Z = 1350, R = 700, Mix = { palm = 7 } },
	{ Name = "Coral Bay Palms", X = -1200, Z = 1600, R = 600, Mix = { palm = 8 } },
	{ Name = "East Cove Palms", X = 1700, Z = 2400, R = 700, Mix = { palm = 6 } },
	{ Name = "Saltbrush Bay Palms", X = 3600, Z = 2900, R = 800, Mix = { palm = 5 } },
	{ Name = "Gull Rock Palms", X = 1300, Z = 3300, R = 300, Mix = { palm = 4 } },
}

return Design
