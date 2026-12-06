-- Starts everything when the game runs: builds the city, then adds
-- people, parked cars, AI traffic, weapons and health, the wanted system,
-- the police, and money and progress (saving, the bank, cars, heists).

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local Server = script.Parent
local CityBuilder = require(Server.CityBuilder)
local Wanted = require(Server.Wanted)
local Pedestrians = require(Server.Pedestrians)
local Vehicles = require(Server.Vehicles)
local Traffic = require(Server.Traffic)
local MapData = require(Server.MapData)
local Places = require(Server.Combat.Places)
local Damage = require(Server.Combat.Damage)
local Loadout = require(Server.Combat.Loadout)
local Health = require(Server.Combat.Health)
local Guns = require(Server.Combat.Guns)
local Shops = require(Server.Combat.Shops)
local Pickups = require(Server.Combat.Pickups)
local Dispatch = require(Server.Police.Dispatch)
local Net = require(Server.Economy.Net)
local Progress = require(Server.Economy.Progress)
local Career = require(Server.Economy.Career)
local Banking = require(Server.Economy.Banking)
local Garage = require(Server.Economy.Garage)
local Heists = require(Server.Economy.Heists)

-- Start loading everyone's saves straight away, while the city builds
Net.start()
Progress.start()
Career.start()

-- Collision rules: cars drive "through" people and street props so the
-- game can knock them over itself instead of the car just stopping dead.
local function setupCollisionGroups()
	for _, name in { "Car", "Pedestrian", "Prop" } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable("Car", "Pedestrian", false)
	PhysicsService:CollisionGroupSetCollidable("Car", "Prop", false)
end

setupCollisionGroups()
local city = CityBuilder.build()
MapData.publish(city)

-- Anyone who loaded in before the city existed goes to the spawn point
for _, player in Players:GetPlayers() do
	local character = player.Character
	if character then
		character:PivotTo(city.Spawn.CFrame + Vector3.new(0, 4, 0))
	end
end

Wanted.start()
Places.start(city)
Damage.start()
Loadout.start()
Health.start()
Guns.start(city)
Shops.start()
Pickups.start(city)
Pedestrians.start(city)
Vehicles.start(city)
Traffic.start(city)
Dispatch.start(city)
Banking.start()
Garage.start()
Heists.start()

-- people who go down sometimes drop a little cash
local dropRng = Random.new()
Pedestrians.onDeath(function(_model, position)
	if dropRng:NextNumber() < 0.7 then
		Pickups.drop("Cash", position, dropRng:NextInteger(10, 70))
	end
end)

print("[Grand Theft Blox] City ready")

-- The island around the city: terrain, roads, towns and wildlife
require(Server.OpenWorld).build()
-- and traffic on its highways
require(Server.HighwayTraffic).start()
