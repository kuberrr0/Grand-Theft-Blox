-- Little moving touches that only need to happen on your own screen:
-- traffic lights changing, the nightclub dance floor and disco ball,
-- and the coloured club lights. Every player sees the same timing.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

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

-- One full traffic light cycle, in seconds
local CYCLE = 24

local function signalFor(axis: string, t: number): string
	local s = t % CYCLE
	if axis == "EW" then
		s = (s + CYCLE / 2) % CYCLE
	end
	if s < 10 then
		return "G"
	elseif s < 12 then
		return "Y"
	end
	return "R"
end

local function now(): number
	return Workspace:GetServerTimeNow()
end

-- Traffic lights: only touch a lamp when its state changes
local lastSignal: { [string]: string } = {}
local lastCount = 0
local function updateTraffic(t: number)
	local states = { NS = signalFor("NS", t), EW = signalFor("EW", t) }
	local lamps = CollectionService:GetTagged("TrafficLamp")
	if states.NS == lastSignal.NS and states.EW == lastSignal.EW and #lamps == lastCount then
		return
	end
	lastSignal = states
	lastCount = #lamps
	for _, lamp in lamps do
		local axis = lamp:GetAttribute("Axis")
		local signal = lamp:GetAttribute("Signal")
		if axis and signal then
			local on = states[axis] == signal
			lamp.Color = if on then LAMP_ON[signal] else LAMP_OFF[signal]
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
