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
}

-- Day and night. The sun moves, the sky changes colour, and street lamps,
-- windows and car lights come on after dark.
-- (While testing, type "!time 19" in chat to jump to 7 PM, or "!time stop".)
Config.Time = {
	StartHour = 9, -- time of day when the server starts (0-24). Try 18 for sunset or 22 for night
	Cycle = true, -- false = the clock stays at StartHour
	DayMinutes = 24, -- real minutes from 6 AM to 8 PM
	NightMinutes = 10, -- real minutes from 8 PM to 6 AM
	ShowClock = true, -- the time in the corner of the screen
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
	HighwayCount = 14, -- AI cars out on the highways and country roads, near players (0 = none)
}

Config.Wanted = {
	MaxStars = 5,
	-- Once you have stars, they only go away when the police lose you:
	-- stay out of sight of every cop (and the helicopter) this many seconds.
	-- The more stars, the longer it takes. One number per star level.
	EvadeTime = { 8, 12, 16, 22, 30 },
	-- Heat needed for each star (1 star at 20 heat, 2 stars at 60, ...)
	StarThresholds = { 20, 60, 120, 200, 300 },
	PedestrianHeat = 25, -- heat for knocking over a pedestrian with a car
	PropHeat = 8, -- heat for flattening a street lamp or hydrant
	CalmDownDelay = 15, -- below one star, heat starts fading after this many quiet seconds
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

-- Fighting: guns, health, armor, money. Each weapon's own numbers (damage,
-- price, magazine...) are in Shared/Weapons.
Config.Combat = {
	StartingCash = 2500, -- money you start with
	PvP = true, -- can players hurt each other?
	RespawnTime = 6, -- seconds on the "FLATLINED" screen before the hospital
	HospitalBill = 0.1, -- share of your cash the hospital takes when you die...
	HospitalBillMax = 600, -- ...but never more than this
	ArrestFine = 0.15, -- share of your cash taken when you're arrested
	ArrestFineMax = 1000,
	LoseWeaponsOnArrest = false, -- true = the police keep your guns (not your fists)
	-- Health comes back by itself after a while, but only up to this share
	-- (eat, or visit the hospital, for the rest)
	RegenDelay = 7,
	RegenUpTo = 0.5,
	RegenRate = 4, -- health per second
	FallDamageSpeed = 70, -- landing faster than this (studs/s) hurts
	-- Crimes
	ShotsFiredHeat = 6, -- firing a gun where people can see/hear it
	AssaultHeat = 22, -- hurting a person
	MurderHeat = 45, -- killing a person
	CopAssaultHeat = 60, -- hurting a police officer
	CopKillHeat = 110, -- killing one
	WitnessRange = 160, -- shots fired with nobody this close don't count
}

-- The police. What turns up depends on your stars (index = star count).
Config.Police = {
	FootCops = { 2, 3, 4, 5, 6 }, -- officers on foot at once
	Cars = { 0, 2, 3, 4, 5 }, -- patrol cars chasing you
	Roadblocks = { 0, 0, 0, 1, 2 }, -- roadblocks set up ahead when you drive
	Helicopter = { false, false, false, true, true },
	-- what the officers carry, and whether they shoot on sight (otherwise
	-- they try to arrest you, and only shoot if you're armed or hurt them)
	Weapon = { "Pistol", "Pistol", "Pistol", "SMG", "Rifle" },
	ShootOnSight = { false, false, true, true, true },
	ArmorFrom = 4, -- officers wear body armor from this many stars
	Accuracy = 0.55, -- 0..1, how good their aim is (worse while you move fast)
	ReactionTime = 0.7, -- seconds before an officer opens fire after seeing you
	SightRange = 260, -- how far an officer can spot you
	HeliSightRange = 420,
	ArrestTime = 1.6, -- seconds an officer must hold you (standing still) to arrest you
	ArrestMaxStars = 2, -- above this the police stop trying to arrest you
	SpawnDistance = { 180, 320 }, -- units turn up this far away, out of sight
	CarSpeed = 95, -- patrol car top speed when chasing (studs/s)
	CopHealth = 100,
	DamageScale = 0.5, -- police bullets do this share of a gun's normal damage
	CashDrop = { 40, 140 }, -- money a downed officer drops
}

-- The open world around the city: forest, mountains, farmland, desert,
-- bayou, beaches and sea, joined up by highways and country roads.
Config.World = {
	-- The land itself is designed by hand in Shared/WorldDesign and saved into
	-- the place from Studio (see the top of Server/OpenWorld/init.luau).
	Enabled = true, -- false = just the city on its grass square, like before
	Size = 16384, -- the world is this many studs across (about 5.4 km). The island fills most of it.
	Seed = 7, -- only decides each tree's exact shape and spot inside its hand-drawn patch
	TreeDensity = 1, -- 0.5 = half as many trees, 1.5 = thicker forests (bake again after changing)
	-- How far you can see is set in default.project.json (StreamingTargetRadius).
}

return Config
