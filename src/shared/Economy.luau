-- Money and progress settings in one place: what cars cost, what heists
-- pay, how ranks work and how saving behaves. Change a number here, save,
-- and press Play again to try it.
--
-- Money you carry is "cash". Money in the bank is safe: the hospital bill
-- and police fines only ever come out of your cash. Buying something uses
-- your cash first and pays the rest by card from the bank.

local Economy = {}

-- Saving ------------------------------------------------------------------------------------------

Economy.Save = {
	-- the name of the save file on Roblox's servers. Changing it starts
	-- everybody from scratch (the old saves stay where they were).
	StoreName = "GrandTheftBlox_Progress",
	Scope = "v1",
	AutosaveEvery = 90, -- seconds between automatic saves while you play
	-- Saves are locked to one server at a time so you can't lose progress by
	-- hopping between servers. A lock older than this is treated as stale.
	LockTimeout = 150,
}

-- Cars at the dealership -------------------------------------------------------------------------
-- Kind = the vehicle in Shared/VehicleTypes. Rank = the rank you need to buy it.

Economy.Cars = {
	{ Kind = "Compact", Price = 9000, Rank = 1, Blurb = "Tiny, thrifty and easy to park. Everybody's first car." },
	{ Kind = "Sedan", Price = 14500, Rank = 1, Blurb = "A comfortable four-door that blends into traffic." },
	{ Kind = "Taxi", Price = 12000, Rank = 2, Blurb = "An ex-fleet cab. Nobody looks twice at a taxi." },
	{ Kind = "Van", Price = 17500, Rank = 2, Blurb = "Room for the whole crew and everything you took." },
	{ Kind = "Pickup", Price = 19500, Rank = 3, Blurb = "Built for dirt roads, farm tracks and the desert." },
	{ Kind = "SUV", Price = 27000, Rank = 4, Blurb = "Big, heavy and hard to stop. Shrugs off roadblocks." },
	{ Kind = "Muscle", Price = 39000, Rank = 6, Blurb = "A loud V8 that loves to slide. Hold on tight." },
	{ Kind = "Sports", Price = 68000, Rank = 9, Blurb = "The fastest thing on four wheels in Palmhaven." },
}

-- Paint colours you can pick (the first is the default)
Economy.Paints = {
	{ Name = "Ivory", Color = Color3.fromRGB(236, 234, 228) },
	{ Name = "Midnight", Color = Color3.fromRGB(22, 22, 26) },
	{ Name = "Silver", Color = Color3.fromRGB(165, 168, 175) },
	{ Name = "Racing Red", Color = Color3.fromRGB(200, 22, 32) },
	{ Name = "Sunset Orange", Color = Color3.fromRGB(240, 110, 30) },
	{ Name = "Taxi Yellow", Color = Color3.fromRGB(245, 190, 25) },
	{ Name = "Lime", Color = Color3.fromRGB(120, 210, 40) },
	{ Name = "Bayou Green", Color = Color3.fromRGB(30, 85, 60) },
	{ Name = "Ocean Blue", Color = Color3.fromRGB(30, 90, 200) },
	{ Name = "Royal Purple", Color = Color3.fromRGB(100, 45, 160) },
	{ Name = "Hot Pink", Color = Color3.fromRGB(255, 90, 160) },
	{ Name = "Gunmetal", Color = Color3.fromRGB(70, 74, 82) },
}

Economy.Garage = {
	Slots = 10, -- how many cars you can own
	SellBack = 0.5, -- selling a car gives back this share of what you paid
	DeliverCooldown = 20, -- seconds between calling your car
	InsuranceFee = 750, -- calling a car again after it was wrecked costs this
	DeliverDistance = { 14, 70 }, -- your car turns up this far away from you
}

-- Heists and robberies ---------------------------------------------------------------------------
-- Loot goes in your bag. You only get the money once the police lose you
-- (no stars left). Die and half the bag spills on the ground; get
-- arrested and the police keep all of it.

Economy.Bank = {
	Stars = 3, -- the alarm brings this many stars straight away...
	StarsIfYouStay = 4, -- ...and this many if you're still inside after:
	StayTime = 75,
	DrillTime = 45, -- seconds to drill through the vault door
	DrillRange = 28, -- the drill stops if you go further away than this
	Trolleys = 3, -- cash trolleys in the vault
	TrolleyCash = { 5500, 8500 }, -- each
	GrabTime = 3.5, -- seconds to empty one trolley
	DepositBoxes = 3, -- safe deposit box banks you can crack open
	DepositCash = { 900, 2600 },
	CrackTime = 4,
	GuardCount = 2, -- security guards who come running when the alarm goes
	PoliceArrive = 22, -- seconds until patrol cars block the street outside
	Cooldown = 12 * 60, -- seconds before the same bank can be robbed again
	Rep = 450, -- rank points for getting away with it
}

Economy.Jewelry = {
	Stars = 2,
	StarsIfYouStay = 3,
	StayTime = 45,
	SmashTime = 0.6, -- hold E this long to smash a case
	CaseCash = { 500, 1200 }, -- each smashed section of a display case
	WatchShare = 0.75, -- watch stores pay this share of a jewelry store
	PoliceArrive = 28,
	Cooldown = 8 * 60,
	Rep = 260,
}

Economy.Register = { -- emptying the till at a convenience store
	Stars = 1,
	Time = 3.5,
	Cash = { 250, 750 },
	Cooldown = 4 * 60,
	Rep = 40,
}

Economy.BagMax = 60000 -- the most loot one bag holds
Economy.SpillOnDeath = 0.5 -- share of the bag dropped where you die

-- Sounds. These ship with Roblox itself. For better ones, find a sound in
-- the Creator Store (Toolbox > Audio) and paste its number here as
-- "rbxassetid://123456".
Economy.Sounds = {
	Alarm = "rbxasset://sounds/electronicpingshort.wav", -- the alarm bell (repeats)
	Drill = "rbxasset://sounds/clickfast.wav", -- the vault drill (loops)
	VaultOpen = "rbxasset://sounds/unsheath.wav",
	Smash = "rbxasset://sounds/collide.wav", -- a display case breaking
	Grab = "rbxasset://sounds/swordlunge.wav", -- stuffing loot in the bag
}

-- Rank ---------------------------------------------------------------------------------------------
-- Rank points ("rep") come from heists, robberies and losing the police.

Economy.Rep = {
	EvadePerStar = 25, -- losing the police with N stars gives N x this
	MaxRank = 50,
}

-- Rep needed to reach a rank (rank 1 = 0)
function Economy.repFor(rank: number): number
	local n = math.max(0, rank - 1)
	return math.floor(60 * n * n + 90 * n)
end

function Economy.rankFor(rep: number): number
	local rank = 1
	while rank < Economy.Rep.MaxRank and rep >= Economy.repFor(rank + 1) do
		rank += 1
	end
	return rank
end

local TITLES = {
	{ 1, "Nobody" },
	{ 3, "Street Rat" },
	{ 6, "Hustler" },
	{ 10, "Crook" },
	{ 15, "Enforcer" },
	{ 20, "Heister" },
	{ 28, "Boss" },
	{ 36, "Kingpin" },
	{ 45, "Legend of Palmhaven" },
}
function Economy.title(rank: number): string
	local title = TITLES[1][2]
	for _, t in TITLES do
		if rank >= t[1] then
			title = t[2]
		end
	end
	return title
end

function Economy.car(kind: string)
	for _, c in Economy.Cars do
		if c.Kind == kind then
			return c
		end
	end
	return nil
end

function Economy.money(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-$" else "$") .. out
end

return Economy
