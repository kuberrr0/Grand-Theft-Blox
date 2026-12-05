-- Every weapon in the game: what it costs, how hard it hits and how it
-- handles. The server uses these numbers to decide what a shot does, and
-- your screen uses the same numbers for aim, recoil and the ammo counter,
-- so change one here and both follow.
--
--   Class        melee, pistol, smg, shotgun, rifle, sniper or throwable
--   Price        cost at the gun store ($). 0 = you always have it
--   Damage       per bullet (per pellet for shotguns). People have 100 health
--   Headshot     damage multiplier for a hit to the head
--   FireRate     shots per second
--   Auto         true = hold the mouse button to keep firing
--   Mag          bullets per magazine; Reserve = most spare bullets you can carry
--   Reload       seconds to reload
--   Range        how far a bullet goes, in studs (1 stud is about 33 cm)
--   Spread       how far shots stray, in degrees: from the hip / aiming down
--   Recoil       how much the camera kicks up per shot (degrees)
--   AimFov       how far the camera zooms in while aiming (lower = closer)
--   AmmoPack     bullets in one box of ammo, AmmoPrice what a box costs
--
-- Sounds: any sound from the Creator Store works. Paste its number as
-- "rbxassetid://123456". The ones below ship with Roblox itself, so they
-- always play, but you may want punchier gunshots.

local Weapons = {}

Weapons.Fists = {
	Name = "Fists",
	Class = "melee",
	Price = 0,
	Damage = 10,
	Range = 4.5,
	FireRate = 2.4,
	Knockback = 18,
	Sound = "rbxasset://sounds/swordlunge.wav",
	Pitch = 1.6,
	Description = "Free, always with you.",
}

Weapons.Bat = {
	Name = "Slugger Bat",
	Class = "melee",
	Price = 120,
	Damage = 28,
	Range = 6.5,
	FireRate = 1.5,
	Knockback = 45,
	Sound = "rbxasset://sounds/swordslash.wav",
	Pitch = 0.8,
	Description = "Aluminium. Sends people flying.",
}

Weapons.Knife = {
	Name = "Field Knife",
	Class = "melee",
	Price = 250,
	Damage = 38,
	Range = 5,
	FireRate = 2,
	Knockback = 8,
	Sound = "rbxasset://sounds/swordslash.wav",
	Pitch = 1.3,
	Description = "Quick, quiet and nasty.",
}

Weapons.Pistol = {
	Name = "Hammer P9",
	Class = "pistol",
	Price = 650,
	Damage = 24,
	Headshot = 2.5,
	FireRate = 5,
	Auto = false,
	Mag = 12,
	Reserve = 144,
	Reload = 1.4,
	Range = 450,
	Spread = { 2.2, 0.5 },
	Recoil = 1.6,
	AimFov = 52,
	AmmoPack = 36,
	AmmoPrice = 60,
	Sound = "rbxasset://sounds/paintball.wav",
	Pitch = 0.55,
	Volume = 1.4,
	Description = "Reliable 9mm. Light and accurate.",
}

Weapons.Revolver = {
	Name = "Bull .44",
	Class = "pistol",
	Price = 1400,
	Damage = 62,
	Headshot = 2,
	FireRate = 1.6,
	Auto = false,
	Mag = 6,
	Reserve = 60,
	Reload = 2.4,
	Range = 500,
	Spread = { 2.5, 0.3 },
	Recoil = 5.5,
	AimFov = 48,
	AmmoPack = 12,
	AmmoPrice = 90,
	Sound = "rbxasset://sounds/Rocket shot.wav",
	Pitch = 1.9,
	Volume = 1.2,
	Description = "Six shots. Each one counts.",
}

Weapons.SMG = {
	Name = "Wasp SMG",
	Class = "smg",
	Price = 2000,
	Damage = 15,
	Headshot = 1.8,
	FireRate = 12,
	Auto = true,
	Mag = 30,
	Reserve = 300,
	Reload = 1.8,
	Range = 320,
	Spread = { 3.4, 1.5 },
	Recoil = 0.9,
	AimFov = 54,
	AmmoPack = 60,
	AmmoPrice = 120,
	Sound = "rbxasset://sounds/paintball.wav",
	Pitch = 0.8,
	Volume = 1.1,
	Description = "Sprays fast. Works from a car window.",
}

Weapons.Shotgun = {
	Name = "Breacher 12",
	Class = "shotgun",
	Price = 2400,
	Damage = 13,
	Pellets = 9,
	Headshot = 1.5,
	FireRate = 1.15,
	Auto = false,
	Mag = 6,
	Reserve = 48,
	Reload = 2.6,
	Range = 130,
	Spread = { 6, 4.5 },
	Recoil = 7,
	AimFov = 56,
	AmmoPack = 12,
	AmmoPrice = 100,
	Sound = "rbxasset://sounds/Rocket shot.wav",
	Pitch = 1.25,
	Volume = 1.4,
	Description = "Pump action. Devastating up close.",
}

Weapons.Rifle = {
	Name = "Vanta AR",
	Class = "rifle",
	Price = 3800,
	Damage = 26,
	Headshot = 2,
	FireRate = 9,
	Auto = true,
	Mag = 30,
	Reserve = 300,
	Reload = 2.1,
	Range = 650,
	Spread = { 3, 0.7 },
	Recoil = 1.3,
	AimFov = 45,
	AmmoPack = 60,
	AmmoPrice = 160,
	Sound = "rbxasset://sounds/Rocket shot.wav",
	Pitch = 2.3,
	Volume = 1,
	Description = "Full-auto rifle. Hits hard at any range.",
}

Weapons.Sniper = {
	Name = "Longbow .308",
	Class = "sniper",
	Price = 6000,
	Damage = 110,
	Headshot = 3,
	FireRate = 0.8,
	Auto = false,
	Mag = 5,
	Reserve = 40,
	Reload = 3,
	Range = 1500,
	Spread = { 9, 0 },
	Recoil = 8,
	AimFov = 14,
	Scope = true,
	AmmoPack = 10,
	AmmoPrice = 150,
	Sound = "rbxasset://sounds/Rocket shot.wav",
	Pitch = 1.5,
	Volume = 1.6,
	Description = "Scoped rifle. Right-click to look down the scope.",
}

Weapons.Grenade = {
	Name = "Frag Grenade",
	Class = "throwable",
	Price = 300, -- buys AmmoPack grenades
	Damage = 150,
	Radius = 24,
	Fuse = 2.6,
	ThrowSpeed = 95,
	FireRate = 1,
	Mag = 1,
	Reserve = 10,
	AmmoPack = 3,
	AmmoPrice = 300,
	Sound = "rbxasset://sounds/swordlunge.wav",
	Pitch = 0.7,
	Description = "Hold right-click to aim the throw. Explodes after a few seconds.",
}

-- The order weapons sit in on the weapon bar (and the number key for each)
Weapons.Order = { "Fists", "Bat", "Knife", "Pistol", "Revolver", "SMG", "Shotgun", "Rifle", "Sniper", "Grenade" }

-- Gun store extras
Weapons.ArmorPrice = 500 -- full body armor (100 points)
Weapons.HealPrice = 100 -- hospital: patched back to full health

-- Shared sounds
Weapons.Sounds = {
	Empty = "rbxasset://sounds/clickfast.wav",
	Reload = "rbxasset://sounds/unsheath.wav",
	Hit = "rbxasset://sounds/electronicpingshort.wav",
	Impact = "rbxasset://sounds/collide.wav",
	-- left empty: police sirens are silent until you paste a siren sound
	-- from the Creator Store here (the lights still flash)
	Siren = "",
	Buy = "rbxasset://sounds/electronicpingshort.wav",
}

function Weapons.get(id: string?)
	if id == nil then
		return nil
	end
	local w = (Weapons :: any)[id]
	if type(w) == "table" and w.Class then
		return w
	end
	return nil
end

function Weapons.isGun(id: string?): boolean
	local w = Weapons.get(id)
	return w ~= nil and w.Class ~= "melee" and w.Class ~= "throwable"
end

-- A shot's direction, spread out by up to `degrees` from `dir`.
-- r1 and r2 are random numbers 0..1.
function Weapons.spread(dir: Vector3, degrees: number, r1: number, r2: number): Vector3
	if degrees <= 0 then
		return dir.Unit
	end
	local cf = CFrame.lookAt(Vector3.zero, dir)
	local angle = math.rad(degrees) * math.sqrt(r1)
	local around = r2 * math.pi * 2
	return (cf * CFrame.Angles(0, 0, around) * CFrame.Angles(angle, 0, 0)).LookVector
end

return Weapons
