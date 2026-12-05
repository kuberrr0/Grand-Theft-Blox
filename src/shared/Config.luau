-- Game settings in one place. Change a number here, save, and Rojo
-- sends it to Studio. Press Play again to try it.

local Config = {}

Config.City = {
	Name = "Palmhaven",
	Seed = 2026, -- change this to get a different random skyline
	BlocksPerSide = 3, -- 3 means a 3 x 3 grid of city blocks
	BlockSize = 120, -- width of one city block, in studs
	RoadWidth = 36,
	SidewalkWidth = 10,
	MinBuildingHeight = 24,
	MaxBuildingHeight = 120,
	TreeCount = 40,
}

Config.Car = {
	Count = 6, -- parked cars around the city
	MaxSpeed = 100, -- studs per second (about 63 mph on the speedometer)
	ReverseSpeed = 30,
	Acceleration = 45,
	BrakeForce = 110,
	Coast = 18, -- how fast the car slows down with no pedal pressed
	TurnSpeed = 1.9,
}

Config.Wanted = {
	MaxStars = 5,
	-- Heat needed for each star (1 star at 20 heat, 2 stars at 60, ...)
	StarThresholds = { 20, 60, 120, 200, 300 },
	PedestrianHeat = 25, -- heat for knocking over a pedestrian with a car
	PropHeat = 8, -- heat for flattening a street lamp or hydrant
	CalmDownDelay = 15, -- seconds without trouble before stars start dropping
	CoolRate = 8, -- heat lost per second while calming down
	HitSpeed = 15, -- the car must be going at least this fast to cause trouble
}

Config.Pedestrians = {
	Count = 12,
	WalkSpeed = 8,
	FleeSpeed = 22,
	KnockdownTime = 3,
}

return Config
