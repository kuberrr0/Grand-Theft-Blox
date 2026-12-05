-- Starts everything when the game runs: builds the city, then adds
-- people, parked cars, AI traffic and the wanted system.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")

local Server = script.Parent
local CityBuilder = require(Server.CityBuilder)
local Wanted = require(Server.Wanted)
local Pedestrians = require(Server.Pedestrians)
local Vehicles = require(Server.Vehicles)
local Traffic = require(Server.Traffic)
local MapData = require(Server.MapData)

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
Pedestrians.start(city)
Vehicles.start(city)
Traffic.start(city)

print("[Grand Theft Blox] City ready")
