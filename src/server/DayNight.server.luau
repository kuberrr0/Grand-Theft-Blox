-- Runs the game clock. It only stores when the day started (see
-- Shared/DayCycle); every player's screen moves the sun, sky and lights
-- smoothly by itself (Client/DayNight).
--
-- While testing in Studio (or as the game's owner) type in chat:
--   !time 19       jump to 7 PM        !time 6:30   jump to 6:30 AM
--   !time sunset   / sunrise / noon / night / midnight
--   !time stop     freeze the clock    !time go     let it run again

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local DayCycle = require(Shared:WaitForChild("DayCycle"))

local running = Config.Time.Cycle ~= false

local function setHour(hour: number)
	hour %= 24
	ReplicatedStorage:SetAttribute("ClockEpoch", Workspace:GetServerTimeNow() - DayCycle.secondsFromDawn(hour))
	ReplicatedStorage:SetAttribute("ClockFrozenHour", if running then nil else hour)
	Lighting.ClockTime = hour
end

setHour(Config.Time.StartHour)

-- Soft clouds that pick up the sunrise and sunset colours
local terrain = Workspace:FindFirstChildOfClass("Terrain")
if terrain and not terrain:FindFirstChildOfClass("Clouds") then
	local clouds = Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = Color3.new(1, 1, 1)
	clouds.Parent = terrain
end

-- A clear sky with a big sun, a bright moon and plenty of stars
if not Lighting:FindFirstChildOfClass("Sky") then
	local sky = Instance.new("Sky")
	sky.Name = "DaySky"
	sky.CelestialBodiesShown = true
	sky.StarCount = 3000
	sky.SunAngularSize = 14
	sky.MoonAngularSize = 9
	sky.Parent = Lighting
end

-- Chat commands for trying out different times ---------------------------------------

local NAMED = {
	sunrise = 6.1,
	morning = 8,
	noon = 12,
	afternoon = 15.5,
	sunset = 17.9,
	dusk = 18.9,
	night = 22,
	midnight = 0,
}

local function canUse(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	return game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
end

local function parseHour(word: string): number?
	if NAMED[word] then
		return NAMED[word]
	end
	local h, m = string.match(word, "^(%d+):(%d+)$")
	if h then
		return (tonumber(h) or 0) + (tonumber(m) or 0) / 60
	end
	return tonumber(word)
end

local function onChat(player: Player, message: string)
	if not canUse(player) then
		return
	end
	local word = string.match(string.lower(message), "^[!/]time%s+(%S+)")
	if not word then
		return
	end
	local current = DayCycle.now()
	if word == "stop" or word == "freeze" then
		running = false
		setHour(current)
	elseif word == "go" or word == "run" then
		running = true
		setHour(current)
	else
		local hour = parseHour(word)
		if hour then
			setHour(hour)
		end
	end
end

local function watch(player: Player)
	player.Chatted:Connect(function(message)
		onChat(player, message)
	end)
end

Players.PlayerAdded:Connect(watch)
for _, player in Players:GetPlayers() do
	watch(player)
end
