-- Little moving touches that only need to happen on your own screen:
-- traffic lights changing (each crossing on its own timing), the nightclub dance floor and disco ball,
-- and the coloured club lights. Every player sees the same timing.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TrafficSignals = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("TrafficSignals"))

local PARTY = {
	Color3.fromRGB(255, 40, 150),
	Color3.fromRGB(60, 200, 255),
	Color3.fromRGB(160, 60, 255),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(60, 255, 140),
}

local LAMP_ON = {
	R = Color3.fromRGB(255, 40, 30),
	Y = Color3.fromRGB(255, 190, 30),
	G = Color3.fromRGB(40, 255, 110),
}
local LAMP_OFF = {
	R = Color3.fromRGB(70, 10, 10),
	Y = Color3.fromRGB(70, 55, 10),
	G = Color3.fromRGB(10, 60, 25),
}
local WALK_ON = {
	Stop = Color3.fromRGB(255, 110, 30),
	Walk = Color3.fromRGB(235, 245, 255),
}
local WALK_OFF = Color3.fromRGB(40, 40, 40)

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Traffic lights: every crossing has its own timing (see
-- Shared/TrafficSignals). Only touch a lamp when its colour changes.
local lampShown: { [BasePart]: Color3 } = setmetatable({}, { __mode = "k" }) :: any

-- what each lamp is, read once (reading attributes every tick is slow)
type LampInfo = { axis: string, signal: string, ix: number, iz: number }
local lampInfo: { [BasePart]: LampInfo | false } = setmetatable({}, { __mode = "k" }) :: any

local function infoFor(lamp: BasePart): LampInfo?
	local info = lampInfo[lamp]
	if info == nil then
		local axis, signal = lamp:GetAttribute("Axis"), lamp:GetAttribute("Signal")
		local ix, iz = lamp:GetAttribute("IX"), lamp:GetAttribute("IZ")
		if axis and signal and ix and iz then
			info = { axis = axis, signal = signal, ix = ix, iz = iz }
		else
			info = false
		end
		lampInfo[lamp] = info
	end
	return info or nil
end

local function setLamp(lamp: BasePart, color: Color3)
	if lampShown[lamp] ~= color then
		lampShown[lamp] = color
		lamp.Color = color
	end
end

local function updateTraffic(t: number)
	local cache: { [string]: string } = {}
	local function stateFor(ix: number, iz: number, axis: string): string
		local key = ix .. "," .. iz .. axis
		local signal = cache[key]
		if not signal then
			signal = TrafficSignals.state(ix, iz, axis, t)
			cache[key] = signal
		end
		return signal :: string
	end
	for _, lamp in CollectionService:GetTagged("TrafficLamp") do
		local info = infoFor(lamp)
		if info then
			local on = stateFor(info.ix, info.iz, info.axis) == info.signal
			setLamp(lamp, if on then LAMP_ON[info.signal] else LAMP_OFF[info.signal])
		end
	end
	local flashOn = (t % 1) < 0.5
	local walkCache: { [string]: string } = {}
	for _, lamp in CollectionService:GetTagged("WalkLamp") do
		local info = infoFor(lamp)
		if info then
			local signal = info.signal
			local key = info.ix .. "," .. info.iz .. info.axis
			local walk = walkCache[key]
			if not walk then
				walk = TrafficSignals.walk(info.ix, info.iz, info.axis, t)
				walkCache[key] = walk
			end
			local on
			if signal == "Walk" then
				on = walk == "Walk"
			else
				on = walk == "Stop" or (walk == "Flash" and flashOn)
			end
			setLamp(lamp, if on then WALK_ON[signal] else WALK_OFF)
		end
	end
end

local function updateClub(t: number)
	local beat = math.floor(t * 2) -- two changes a second
	for _, tile in CollectionService:GetTagged("DanceTile") do
		local phase = tile:GetAttribute("Phase") or 0
		tile.Color = PARTY[(beat + phase) % #PARTY + 1]
	end
	for _, spot in CollectionService:GetTagged("DiscoLight") do
		local light = spot:FindFirstChildOfClass("PointLight")
		local phase = if light then light:GetAttribute("Phase") or 0 else 0
		local color = PARTY[(beat + phase) % #PARTY + 1]
		spot.Color = color
		if light then
			light.Color = color
		end
	end
end

local elapsed = 0
RunService.Heartbeat:Connect(function(dt)
	-- the disco ball turns smoothly
	for _, ball in CollectionService:GetTagged("DiscoBall") do
		ball.CFrame *= CFrame.Angles(0, dt * 0.8, 0)
	end
	elapsed += dt
	if elapsed < 0.1 then
		return
	end
	elapsed = 0
	local t = now()
	updateTraffic(t)
	updateClub(t)
end)
