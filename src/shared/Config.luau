-- Game settings in one place. Change a number here, save, and Rojo
-- sends it to Studio. Press Play again to try it.

local Config = {}

Config.City = {
	Name = "Palmhaven",
	Seed = 2026, -- change this to get a different random skyline
	BlocksPerSide = 5, -- 5 means a 5 x 5 grid of city blocks (the hand-made plan)
	BlockSize = 200, -- width of one city block, in studs (a player is about 5.5 studs tall)
	RoadWidth = 56, -- two lanes each way plus room to park
	SidewalkWidth = 16,
	TreeCount = 70, -- trees and palms on the grass around the city
	ClockTime = 14.5, -- time of day (0-24). Try 19 for sunset or 21 for night
}

Config.Car = {
	Count = 12, -- parked cars around the city you can just get into (one of every kind, then repeats)
	-- Each kind of vehicle has its own speed, grip and handling in
	-- Shared/VehicleTypes. These two scale all of them at once:
	SpeedScale = 1, -- 1.2 = every car 20% faster
	GripScale = 1, -- lower = slidier, higher = more grip
}

Config.Traffic = {
	Count = 22, -- AI cars driving around the city
	CruiseSpeed = 40, -- studs per second (about 30 mph); each driver varies a little
	CarjackHeat = 22, -- heat for pulling someone out of their car (one star)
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
	CrashSpeed = 35, -- smashing into another car this hard (studs/s) counts as reckless driving
	CrashHeat = 6,
}

Config.Pedestrians = {
	Count = 30,
	WalkSpeed = 8,
	FleeSpeed = 22,
	KnockdownTime = 3,
}

return Config
