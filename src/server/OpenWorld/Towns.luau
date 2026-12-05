-- Lays out the towns and places around the island. Every town sits on a
-- flat pad (see Shared/WorldMap) with a crossroads in the middle where its
-- roads meet. A main street runs through it with pavements, street lamps
-- and a row of buildings down each side: real walk-in shops (the same kinds
-- as in the city, under local names) mixed with houses and cabins. Around
-- them go each town's own landmarks: a lumber mill, barns and silos, a
-- motel, a boardwalk, stilt houses over the bayou and so on.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local WorldPaths = require(Shared:WaitForChild("WorldPaths"))

local World = script.Parent.Parent.World
local Kit = require(World.Kit)
local Shell = require(World.Shell)
local BuildingTypes = require(World.BuildingTypes)
local F = require(World.Furniture)
local S = require(script.Parent.Structures)

local Towns = {}

-- Set by OpenWorld: run a terrain change once the ground there exists
local afterTerrain: (number, number, number, () -> ()) -> () = function(_, _, _, fn)
	fn()
end

local rgb = Color3.fromRGB
local M = Enum.Material
local ASPHALT = rgb(48, 48, 53)
local SIDEWALK = rgb(176, 172, 164)
local YELLOW = rgb(240, 200, 60)
local WHITE = rgb(235, 235, 235)
local CONCRETE = rgb(178, 174, 166)
local SEA = WorldMap.Sea

local STREET = 30 -- width of a town's own side streets
local WALK = 10 -- pavement width

-- A building or spot to put along the main street. w = frontage, d = depth.
type Lot = { [string]: any }

-- Helpers ---------------------------------------------------------------------------------

local function shop(kind: string, name: string, w: number?, d: number?): Lot
	return { shop = kind, name = name, w = w or 52, d = d or 46 }
end

local function gas(name: string): Lot
	return { gas = true, name = name, w = 46, d = 82 }
end

local function house(w: number?, d: number?, opts): Lot
	return { house = true, w = w or 26, d = d or 22, opts = opts }
end

local function custom(w: number, d: number, fn): Lot
	return { fn = fn, w = w, d = d }
end

-- Build one lot. b: builder at the lot's middle, facing the street (-Z).
local function buildLot(b, rng: Random, lot: Lot, town)
	if lot.shop then
		local spec = BuildingTypes[lot.shop]
		if not spec then
			warn("[World] unknown shop kind " .. lot.shop)
			return
		end
		b:box(0, -2, 0, lot.w + 1, 2.4, lot.d + 1, CONCRETE, M.Concrete)
		Shell.build(b.parent, b.cf * CFrame.new(0, 0.4, 0), lot.w, lot.d, spec, rng, lot.name, town.Name)
	elseif lot.gas then
		-- forecourt in front, little shop at the back
		local spec = BuildingTypes.GasStation
		local shell = spec.shell
		b:box(0, -2, 0, lot.w + 6, 2.4, lot.d, rgb(70, 70, 75), M.Asphalt)
		local back = b:at(0, 0.4, lot.d / 2 - shell.Y / 2 - 2)
		Shell.build(b.parent, back.cf, shell.X, shell.Y, spec, rng, lot.name, town.Name)
	elseif lot.house then
		S.house(b, rng, lot.w - 4, lot.d - 2, lot.opts)
	elseif lot.fn then
		lot.fn(b, rng, town)
	end
end

-- A straight bit of town street (in the town builder's space, running along Z)
local function streetPiece(b, x: number, z0: number, z1: number, width: number, lines: boolean)
	local len = z1 - z0
	b:box(x, -1 + 0.2, (z0 + z1) / 2, width, 1, len, ASPHALT, M.Asphalt)
	if lines then
		for _, off in { -0.45, 0.45 } do
			b:box(x + off, 0.2, (z0 + z1) / 2, 0.35, 0.03, len - 2, YELLOW, M.SmoothPlastic, { collide = false })
		end
		for _, side in { -1, 1 } do
			b:box(
				x + side * (width / 2 - 1.6),
				0.2,
				(z0 + z1) / 2,
				0.5,
				0.03,
				len - 2,
				WHITE,
				M.SmoothPlastic,
				{ collide = false }
			)
		end
	end
end

-- A street lamp on the pavement, its arm reaching over the road
local function lamp(b, x: number, z: number, toward: number)
	local s = b:at(x, 0.5, z, if toward > 0 then -90 else 90)
	s:cyl(0, 0, 0, 22, 0.8, rgb(60, 60, 65), M.Metal)
	s:box(0, 21.4, -3, 0.5, 0.5, 6.5, rgb(60, 60, 65), M.Metal)
	local head = s:box(0, 20.6, -5.8, 1.6, 0.6, 2.8, Kit.WarmLight, M.Neon, { collide = false })
	Kit.pointLight(head, 40, 0.8)
end

-- One town ------------------------------------------------------------------------------

local LAYOUTS = {}

local function buildTown(parent: Instance, town)
	local level = WorldMap.townLevel(town)
	local rng = Random.new(Config.World.Seed * 31 + #town.Id * 977 + math.floor(town.X))
	local model = Instance.new("Model")
	model.Name = town.Name
	model:SetAttribute("Town", town.Name)
	model.Parent = parent
	local frame = CFrame.new(town.X, level, town.Z) * CFrame.Angles(0, math.rad(town.Rot or 0), 0)
	local b = Kit.builder(model, frame)

	local layout = LAYOUTS[town.Id]
	local j = WorldPaths.junction(town.Id)
	local hasStreets = layout and layout.lots ~= nil
	local square = math.max(j.Size, if hasStreets then STREET else 0)

	-- which way each road comes in, in the town's own space
	local roadOn = {} -- "+Z", "-Z", "+X", "-X" -> road width
	for side, roadIndex in j.Sides do
		local d = WorldPaths.Sides[side]
		local localDir = frame:VectorToObjectSpace(Vector3.new(d.X, 0, d.Y))
		local key
		if math.abs(localDir.Z) > 0.5 then
			key = if localDir.Z > 0 then "+Z" else "-Z"
		else
			key = if localDir.X > 0 then "+X" else "-X"
		end
		roadOn[key] = WorldPaths.roads()[roadIndex].Width
	end

	if square > 0 and (hasStreets or next(j.Sides) ~= nil) then
		-- the crossroads square where the roads meet (flush with them)
		Kit.builder(model, CFrame.new(town.X, level, town.Z)):box(0, -1 + 0.2, 0, square, 1, square, ASPHALT, M.Asphalt)
	end

	if hasStreets then
		local reach = town.R * 0.82
		for _, dz in { -1, 1 } do
			local key = if dz > 0 then "+Z" else "-Z"
			local width = roadOn[key] or STREET
			if not roadOn[key] then
				-- a town street that ends in a turning circle
				local z0, z1 = square / 2, reach
				streetPiece(b, 0, if dz > 0 then z0 else -z1, if dz > 0 then z1 else -z0, width, true)
				local circle = b:cyl(0, -1 + 0.22, dz * reach, 1, 48, ASPHALT, M.Asphalt)
				circle.Name = "TurningCircle"
			end
			-- pavements, lamps and the lots on both sides
			for _, sx in { -1, 1 } do
				local x = sx * (width / 2 + WALK / 2)
				local from, to = square / 2 + 2, reach
				b:box(x, -1.5, dz * (from + to) / 2, WALK, 2, to - from, SIDEWALK, M.Concrete)
				b:box(
					sx * (width / 2 + 0.3),
					-0.45,
					dz * (from + to) / 2,
					0.6,
					1.0,
					to - from,
					rgb(205, 203, 195),
					M.Concrete
				)
				for z = from + 20, to - 10, 56 do
					lamp(b, sx * (width / 2 + 1.5), dz * z, -sx)
				end
			end
		end

		-- buildings down both sides of the main street, outward from the middle
		local lots = layout.lots
		local nextLot = 1
		local rows = {}
		for _, dz in { 1, -1 } do
			for _, sx in { 1, -1 } do
				table.insert(rows, { dz = dz, sx = sx, cursor = square / 2 + 16 })
			end
		end
		local placed = true
		while nextLot <= #lots and placed do
			placed = false
			for _, row in rows do
				local lot = lots[nextLot]
				if not lot then
					break
				end
				local width = roadOn[if row.dz > 0 then "+Z" else "-Z"] or STREET
				if row.cursor + lot.w <= town.R * 0.82 then
					local z = row.dz * (row.cursor + lot.w / 2)
					local x = row.sx * (width / 2 + WALK + 4 + lot.d / 2)
					-- keep inside the flat pad
					if math.sqrt(x * x + z * z) + math.max(lot.w, lot.d) / 2 < town.R + 30 then
						local ok, err = pcall(buildLot, b:at(x, 0, z, 90 * row.sx), rng, lot, town)
						if not ok then
							warn("[World] " .. town.Name .. " lot failed: " .. tostring(err))
						end
					end
					placed = true
					row.cursor += lot.w + rng:NextNumber(6, 14)
					nextLot += 1
					task.wait()
				end
			end
		end
		-- a sign at each end of town
		for _, dz in { -1, 1 } do
			local width = roadOn[if dz > 0 then "+Z" else "-Z"] or STREET
			local s = b:at(width / 2 + 8, 0, dz * (town.R * 0.82 + 30), if dz > 0 then 180 else 0)
			S.postSign(s, 0, 0, 0, "WELCOME TO " .. string.upper(town.Name), rgb(30, 70, 50))
		end
	end

	-- the town's own landmarks
	if layout and layout.extras then
		local ok, err = pcall(layout.extras, b, rng, town, roadOn, level)
		if not ok then
			warn("[World] " .. town.Name .. " landmarks failed: " .. tostring(err))
		end
	end

	return model
end

-- The towns -------------------------------------------------------------------------------

LAYOUTS.Pinecrest = {
	lots = {
		shop("Convenience", "Pinecrest General Store"),
		shop("Diner", "Timber Jack's Diner"),
		gas("Pinecrest Fuel"),
		shop("Bar", "The Sawdust Saloon"),
		shop("Hardware", "Pinecrest Hardware & Feed", 56, 48),
		house(28, 24),
		shop("Cafe", "Trailhead Coffee", 42, 40),
		shop("Barber", "Pine Needle Barbers", 40, 38),
		house(26, 22),
		house(30, 24),
		custom(40, 62, function(b, rng)
			S.church(b, rng, "Pinecrest Chapel")
		end),
		house(26, 24),
	},
	extras = function(b, rng, town)
		S.lumberMill(b:at(-150, 0, 160, 180), rng, "Pinecrest Lumber Co.")
		S.waterTower(b:at(160, 0, -150), town.Name, rgb(150, 180, 160))
		-- ranger station with a flag
		local r = b:at(-170, 0, -130, 0)
		S.house(r, rng, 30, 24, { wall = rgb(120, 90, 60), roof = rgb(60, 80, 60) })
		r:cyl(22, 0, -10, 30, 0.6, Kit.Metal, M.Metal)
		r:box(24.5, 25, -10, 5, 3, 0.1, rgb(40, 110, 70), M.Fabric, { collide = false })
		S.postSign(r, -10, -22, 0, "PINECREST RANGER STATION", rgb(40, 80, 50))
		S.fireLookout(b:at(200, 0, 120))
		for k = 0, 2 do
			F.car(
				b:at(-140 + k * 14, 0.2, -80, 0),
				0,
				0,
				0,
				Kit.pick(rng, { rgb(120, 40, 40), rgb(60, 80, 60), rgb(70, 70, 80) }),
				"suv"
			)
		end
	end,
}

LAYOUTS.Ridgeview = {
	lots = {
		shop("Cafe", "Summit Cafe", 44, 40),
		custom(40, 44, function(b, rng)
			S.chalet(b, rng, 32, 40)
		end),
		shop("Bar", "The Snowline Tavern"),
		shop("Convenience", "Ridgeview Market"),
		gas("Ridgeview Fuel"),
		custom(36, 40, function(b, rng)
			S.chalet(b, rng)
		end),
		shop("Clothing", "Alpine Outfitters"),
		custom(36, 40, function(b, rng)
			S.chalet(b, rng)
		end),
		shop("Pharmacy", "Ridgeview Pharmacy", 44, 40),
		custom(36, 40, function(b, rng)
			S.chalet(b, rng)
		end),
	},
	extras = function(b, rng, town)
		-- the big lodge, more chalets up the slope and a radio mast
		S.chalet(b:at(-160, 0, -140, 30), rng, 56, 70)
		S.postSign(b:at(-160, 0, -196, 30), 0, 0, 0, "GREYSPINE LODGE", rgb(80, 50, 40))
		for k = 0, 3 do
			S.chalet(b:at(140 + (k % 2) * 50, 0, -200 + k * 55, -90), rng)
		end
		S.radioMast(b:at(-200, 0, 170), 90)
		S.waterTower(b:at(160, 0, 170), town.Name, rgb(200, 200, 210))
	end,
}

LAYOUTS.Harlow = {
	lots = {
		shop("Diner", "Harvest Moon Diner"),
		shop("Hardware", "Harlow Feed & Seed", 56, 48),
		gas("Harlow Gas & Go"),
		shop("Convenience", "Harlow Grocery"),
		shop("Bar", "The Hayloft"),
		house(28, 24, { wall = rgb(240, 236, 220) }),
		shop("Laundromat", "Harlow Wash House", 44, 40),
		shop("Barber", "Main Street Barbers", 40, 38),
		house(26, 24),
		custom(40, 62, function(b, rng)
			S.church(b, rng, "Harlow Community Church")
		end),
		house(28, 22),
		shop("Pharmacy", "Harlow Drug Store", 46, 42),
	},
	extras = function(b, rng, town)
		S.waterTower(b:at(-150, 0, 170), town.Name, rgb(220, 220, 200))
		for k = 0, 2 do
			S.grainBin(b:at(170 + k * 28, 0, -140), rng)
		end
		S.silo(b:at(170, 0, 150), rng, 70)
		S.silo(b:at(192, 0, 150), rng, 62)
		S.barn(b:at(-180, 0, -150, 90), rng)
	end,
}

LAYOUTS.Northfield = {
	extras = function(b, rng)
		S.house(b:at(-70, 0, -70, 90), rng, 34, 28, { wall = rgb(245, 245, 240), roof = rgb(70, 70, 80) })
		S.barn(b:at(80, 0, -60, -90), rng)
		S.silo(b:at(80, 0, 20), rng)
		S.silo(b:at(102, 0, 20), rng)
		S.windpump(b:at(-90, 0, 60), rng)
		S.tractor(b:at(40, 0, 50, 30), rgb(200, 60, 40))
		-- paddock fences and a farm stand by the road
		S.fence(b, -150, 60, -40, 60)
		S.fence(b, -150, 60, -150, 150)
		S.fence(b, -40, 60, -40, 150)
		S.fence(b, -150, 150, -40, 150)
		S.beachHut(b:at(45, 0, -110, 90), rng, "FARM STAND")
		for k = 0, 5 do
			b:cyl(120 + (k % 3) * 8, 0, 60 + math.floor(k / 3) * 9, 6, 6, rgb(214, 186, 110), M.Fabric)
		end
	end,
}

LAYOUTS.Dustwater = {
	lots = {
		shop("Diner", "Rattlesnake Diner"),
		gas("Dustwater Gas"),
		custom(150, 60, function(b, rng)
			S.motel(b:at(-10, 0, 6), rng, "Desert Rose Motel")
		end),
		shop("Bar", "The Dry Gulch"),
		shop("Convenience", "Dustwater Trading Post"),
		shop("Pawn", "Sun-Bleached Pawn"),
		shop("GunShop", "Dustwater Arms & Range", 56, 48),
		house(26, 22, { wall = rgb(220, 190, 150), roof = rgb(150, 90, 60) }),
		shop("Hardware", "Dustwater Hardware"),
		house(26, 22, { wall = rgb(230, 210, 170), roof = rgb(120, 80, 60) }),
	},
	extras = function(b, rng, town)
		S.junkyard(b:at(-190, 0, 150, 180), rng)
		S.waterTower(b:at(200, 0, -170), town.Name, rgb(200, 170, 130))
		S.radioMast(b:at(-210, 0, -170), 80)
	end,
}

LAYOUTS.CoralBay = {
	lots = {
		shop("Cafe", "Seashell Cafe", 44, 40),
		shop("Clothing", "Coral Surf Co.", 46, 42),
		shop("Pizzeria", "Boardwalk Pizza", 44, 42),
		shop("Bar", "The Salty Pelican"),
		shop("Arcade", "Tidepool Arcade", 48, 44),
		shop("Burger", "Shoreline Burgers", 44, 42),
		shop("Convenience", "Beach Mart", 44, 40),
		house(26, 22, { wall = rgb(250, 230, 200), roof = rgb(60, 140, 160) }),
		house(26, 22, { wall = rgb(200, 230, 240), roof = rgb(220, 120, 90) }),
	},
	extras = function(b, rng, town, roadOn, level)
		-- the beach is to the south: in this town's space that is -X
		local beach = b:at(-150, 0, 0, 90)
		S.boardwalk(beach:at(0, -1.6, 0, 90), 460, 18)
		for k = 0, 3 do
			S.lifeguardTower(b:at(-230, 0, -180 + k * 120, 90))
		end
		for k = 0, 13 do
			S.umbrella(b:at(-200 - rng:NextNumber(0, 50), 0, -200 + k * 30 + rng:NextNumber(-6, 6)), rng)
		end
		-- beach volleyball
		local v = b:at(-205, 0, 120, 90)
		for _, x in { -12, 12 } do
			v:cyl(x, 0, 0, 10, 0.4, WHITE, M.Metal)
		end
		v:box(0, 6.5, 0, 24, 3, 0.1, WHITE, M.Fabric, { collide = false, transparency = 0.5 })
		S.beachHut(b:at(-175, 0, -120, 90), rng, "SURF RENTALS")
		S.beachHut(b:at(-175, 0, 60, 90), rng, "SNACKS")
		local _ = level
		local _ = roadOn
	end,
}

LAYOUTS.Pier = {
	extras = function(b, rng)
		-- parking, then the pier heads out to sea (south)
		b:box(-60, 0, -40, 70, 0.3, 50, rgb(70, 70, 75), M.Asphalt)
		S.pier(b:at(0, -1, 30, 180), rng, 320)
		S.postSign(b:at(26, 0, 30, 180), 0, 0, 0, "SUNSET PIER", rgb(30, 90, 120))
	end,
}

LAYOUTS.Mosswater = {
	lots = {
		shop("Bar", "The Muddy Oar", 46, 42),
		custom(34, 30, function(b, rng)
			S.house(
				b,
				rng,
				26,
				24,
				{ wall = rgb(140, 120, 95), roof = rgb(110, 110, 105), roofMaterial = M.CorrodedMetal }
			)
			S.postSign(b, 16, -16, 0, "BAIT & TACKLE", rgb(60, 70, 40))
		end),
		shop("Convenience", "Mosswater Supply", 44, 40),
		house(26, 22, { wall = rgb(150, 140, 110), roof = rgb(100, 100, 95), roofMaterial = M.CorrodedMetal }),
		house(26, 22, { wall = rgb(130, 140, 120), roof = rgb(100, 100, 95), roofMaterial = M.CorrodedMetal }),
	},
	extras = function(b, rng, town)
		-- stilt houses and docks out on the water around the village
		local placed = 0
		for k = 0, 15 do
			if placed >= 8 then
				break
			end
			local a = k * math.pi * 2 / 16 + rng:NextNumber(-0.1, 0.1)
			local r = town.R + rng:NextNumber(40, 160)
			local x, z = math.cos(a) * r, math.sin(a) * r
			local world = b.cf * CFrame.new(x, 0, z)
			local ground = WorldMap.ground(world.X, world.Z)
			if ground < SEA - 1 and ground > SEA - 9 and not WorldPaths.nearRoad(world.X, world.Z, 30) then
				local spot =
					Kit.builder(b.parent, CFrame.new(world.X, SEA, world.Z) * CFrame.Angles(0, -a + math.pi / 2, 0))
				S.stiltHouse(spot, rng, SEA - ground)
				placed += 1
			end
		end
		-- the boat dock with airboats
		local dock = b:at(0, 0, 0)
		for k = 0, 7 do
			local a = k * math.pi / 4
			local x, z = math.cos(a) * (town.R + 20), math.sin(a) * (town.R + 20)
			local world = b.cf * CFrame.new(x, 0, z)
			if WorldMap.ground(world.X, world.Z) < SEA - 1 and not WorldPaths.nearRoad(world.X, world.Z, 30) then
				local d =
					Kit.builder(b.parent, CFrame.new(world.X, SEA, world.Z) * CFrame.Angles(0, -a - math.pi / 2, 0))
				S.dock(d, 50, 8, 6)
				S.airboat(d:at(8, 0, -20), Kit.pick(rng, { rgb(60, 90, 60), rgb(140, 120, 80), rgb(80, 80, 90) }))
				break
			end
		end
		local _ = dock
	end,
}

LAYOUTS.Observatory = {
	extras = function(b, rng, town, roadOn)
		-- face the way the road comes in
		local rot = 0
		if roadOn["+Z"] then
			rot = 180
		elseif roadOn["+X"] then
			rot = -90
		elseif roadOn["-X"] then
			rot = 90
		end
		S.observatory(b:at(0, 0, 0, rot):at(0, 0, 45), rng)
	end,
}

LAYOUTS.Campground = {
	extras = function(b, rng)
		S.house(b:at(-60, 0, 60, 180), rng, 26, 22, { wall = rgb(120, 90, 60), roof = rgb(60, 80, 60) })
		S.postSign(b:at(-60, 0, 30, 180), 0, 0, 0, "MIRROR LAKE CAMPGROUND", rgb(40, 80, 50))
		for k = 0, 7 do
			local a = k * math.pi / 4 + 0.3
			local p = b:at(math.cos(a) * 85, 0, math.sin(a) * 85, math.deg(-a))
			S.tent(p:at(0, 0, 0), rng)
			S.picnicTable(p:at(14, 0, 4))
			if k % 2 == 0 then
				S.campfire(p:at(8, 0, -10))
			end
		end
		S.camper(b:at(70, 0, 70, 30), rng)
		S.camper(b:at(100, 0, 20, 60), rng)
		S.campfire(b:at(0, 0, 0))
		for k = 0, 5 do
			local a = k * math.pi / 3
			F.bench(b, math.cos(a) * 9, math.sin(a) * 9, math.deg(-a) - 90, 6, rgb(110, 80, 55))
		end
	end,
}

-- Offsets in a town's space for each side, and the turn that faces that side
local SIDE_OFFSET = {
	["+X"] = { 1, 0, -90 },
	["-X"] = { -1, 0, 90 },
	["+Z"] = { 0, 1, 180 },
	["-Z"] = { 0, -1, 0 },
}

LAYOUTS.Mine = {
	extras = function(b, rng, town, roadOn)
		-- a big lump of red rock to dig into, on a side with no road
		local side = "-X"
		for _, key in { "-X", "+X", "-Z", "+Z" } do
			if not roadOn[key] then
				side = key
				break
			end
		end
		local o = SIDE_OFFSET[side]
		local hill = b.cf * CFrame.new(o[1] * 120, 0, o[2] * 120)
		-- the entrance faces away from the hill, cut into its near side
		local e = b:at(o[1] * 48, 0, o[2] * 48, o[3] + 180)
		afterTerrain(hill.X, hill.Z, 100, function()
			workspace.Terrain:FillBall(hill.Position + Vector3.new(0, -24, 0), 85, M.Sandstone)
			workspace.Terrain:FillBlock(e.cf * CFrame.new(0, 7, 14), Vector3.new(13, 14, 30), M.Air)
		end)
		S.mineEntrance(e)
		S.headframe(b:at(-o[2] * 70 + o[1] * 10, 0, o[1] * 70 + o[2] * 10))
		S.house(b:at(o[2] * 70 - o[1] * 40, 0, -o[1] * 70 - o[2] * 40, o[3]), rng, 30, 22, {
			wall = rgb(150, 110, 80),
			roof = rgb(120, 120, 120),
			roofMaterial = M.CorrodedMetal,
			furnish = false,
		})
		for k = 0, 2 do
			local pile = b.cf * CFrame.new(-o[2] * (100 + k * 18) - o[1] * 30, 0, o[1] * (100 + k * 18) - o[2] * 30)
			afterTerrain(pile.X, pile.Z, 20, function()
				workspace.Terrain:FillBall(pile.Position, 8 + k * 2, M.Ground)
			end)
		end
		S.postSign(b:at(-o[1] * 60, 0, -o[2] * 60, o[3] + 180), 0, 0, 0, "DANGER - OLD WORKINGS", rgb(140, 50, 30))
		local _ = town
	end,
}

LAYOUTS.Airstrip = {
	extras = function(b, rng, town, roadOn)
		-- runway along the long side of the pad, away from any side road
		local side = if roadOn["+X"] then -1 else 1
		local runway = b:at(side * 150, 0, 0)
		local L = town.Long - 40
		runway:box(0, -0.8, 0, 46, 1, L, rgb(58, 58, 62), M.Asphalt)
		for z = -L / 2 + 40, L / 2 - 40, 30 do
			runway:box(0, 0.2, z, 0.8, 0.03, 14, WHITE, M.SmoothPlastic, { collide = false })
		end
		for _, e in { -1, 1 } do
			for k = -3, 3 do
				runway:box(k * 5, 0.2, e * (L / 2 - 14), 2, 0.03, 18, WHITE, M.SmoothPlastic, { collide = false })
			end
			local light =
				runway:box(0, 0.2, e * (L / 2 - 2), 40, 0.3, 0.8, rgb(80, 255, 120), M.Neon, { collide = false })
			Kit.pointLight(light, 24, 0.8, rgb(80, 255, 120))
		end
		-- hangar doors face the runway
		S.hangar(b:at(side * 62, 0, -230, -side * 90), town.Name)
		S.controlTower(b:at(side * 40, 0, 60))
		S.windsock(b:at(side * 112, 0, 120))
		S.plane(b:at(side * 88, 0, 160, 90), rgb(250, 250, 250), rgb(40, 90, 180))
		S.plane(b:at(side * 88, 0, 220, 70), rgb(240, 220, 120), rgb(180, 40, 40))
		for k = 0, 1 do
			b:cyl(side * 30, 0, 260 + k * 18, 10, 14, rgb(230, 230, 230), M.Metal)
		end
	end,
}

LAYOUTS.Lighthouse = {
	extras = function(b, rng)
		S.lighthouse(b, rng)
	end,
}

LAYOUTS.Quarry = {
	extras = function(b, rng)
		for k = 0, 5 do
			local spot = b.cf * CFrame.new(-100 + k * 36, 0, 90 + (k % 2) * 20)
			local rock = Kit.pick(rng, { M.Rock, M.Slate, M.Basalt })
			afterTerrain(spot.X, spot.Z, 24, function()
				workspace.Terrain:FillBall(spot.Position, 10 + (k % 3) * 4, rock)
			end)
		end
		-- crusher shed with a long conveyor
		S.house(
			b:at(60, 0, -60, 0),
			rng,
			34,
			30,
			{
				wall = rgb(170, 170, 165),
				roof = rgb(120, 120, 120),
				roofMaterial = M.CorrodedMetal,
				furnish = false,
				porch = false,
			}
		)
		b:box(20, 10, -10, 4, 1, 80, rgb(60, 60, 65), M.Metal, { tilt = 12 })
		for z = -40, 20, 20 do
			b:box(20, 0, z, 1, 10 + (z + 40) * 0.1, 1, rgb(220, 170, 40), M.Metal)
		end
		-- dump trucks
		for k = 0, 1 do
			local t = b:at(-40 + k * 30, 0, -40, 20 * k)
			t:box(0, 2.5, -6, 9, 7, 6, rgb(230, 180, 40), M.Metal)
			t:box(0, 3.5, 5, 10, 6, 14, rgb(200, 150, 30), M.Metal)
			for _, x in { -4.8, 4.8 } do
				for _, z in { -6, 6 } do
					t:rod(x, 2.5, z, 2, 5, Kit.Black, M.Rubber)
				end
			end
		end
		S.camper(b:at(-80, 0, -70, 90), rng)
		S.postSign(b:at(0, 0, -120, 0), 0, 0, 0, "STONEGATE QUARRY", rgb(80, 80, 85))
	end,
}

LAYOUTS.Solar = {
	extras = function(b, rng)
		S.solarRows(b:at(0, 0, -80), 8, 180)
		S.solarRows(b:at(0, 0, 100), 7, 180)
		S.camper(b:at(-150, 0, 0, 90), rng)
		for k = 0, 2 do
			b:box(130, 0, -30 + k * 20, 6, 7, 8, rgb(210, 210, 205), M.Metal)
		end
		S.postSign(b:at(-120, 0, -40, 90), 0, 0, 0, "HELIO SOLAR FARM", rgb(30, 60, 110))
	end,
}

function Towns.build(parent: Instance, whenGroundReady): Folder
	if whenGroundReady then
		afterTerrain = whenGroundReady
	end
	local folder = Instance.new("Folder")
	folder.Name = "Towns"
	folder.Parent = parent
	for _, town in WorldMap.Towns do
		local ok, err = pcall(buildTown, folder, town)
		if not ok then
			warn("[World] could not build " .. town.Name .. ": " .. tostring(err))
		end
		task.wait()
	end
	return folder
end

return Towns
