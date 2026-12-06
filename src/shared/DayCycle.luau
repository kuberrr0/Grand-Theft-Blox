-- The game clock. Every player and the server read the time of day from
-- here, so everyone sees the same sunrise and the same sunset.
--
-- The server stores one number on ReplicatedStorage ("ClockEpoch": the
-- moment a day started at 6 AM) and everyone works the hour out from the
-- shared server clock. Nothing needs to be sent every frame.
--
-- Daytime (6 AM to 8 PM) and night-time (8 PM to 6 AM) each take their
-- own number of real minutes; see Config.Time.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(script.Parent:WaitForChild("Config"))

local DayCycle = {}

local DAWN = 6 -- the "day" part of the clock runs from 6 AM...
local DUSK = 20 -- ...to 8 PM; the rest is night
local DAY_HOURS = DUSK - DAWN
local NIGHT_HOURS = 24 - DAY_HOURS

local function lengths(): (number, number)
	local t = Config.Time
	return math.max(t.DayMinutes, 0.1) * 60, math.max(t.NightMinutes, 0.1) * 60
end

-- How many real seconds after 6 AM the clock reaches this hour
function DayCycle.secondsFromDawn(hour: number): number
	local day, night = lengths()
	hour %= 24
	if hour >= DAWN and hour < DUSK then
		return (hour - DAWN) / DAY_HOURS * day
	end
	local intoNight = (hour - DUSK) % 24
	return day + intoNight / NIGHT_HOURS * night
end

-- The hour (0-24) this many real seconds after 6 AM
function DayCycle.hourAt(seconds: number): number
	local day, night = lengths()
	local p = seconds % (day + night)
	if p < day then
		return DAWN + p / day * DAY_HOURS
	end
	return (DUSK + (p - day) / night * NIGHT_HOURS) % 24
end

-- The time of day right now, as an hour from 0 to 24 (19.5 = 7:30 PM)
function DayCycle.now(): number
	local frozen = ReplicatedStorage:GetAttribute("ClockFrozenHour")
	if typeof(frozen) == "number" then
		return frozen % 24
	end
	local epoch = ReplicatedStorage:GetAttribute("ClockEpoch")
	if typeof(epoch) ~= "number" then
		return Config.Time.StartHour % 24
	end
	return DayCycle.hourAt(Workspace:GetServerTimeNow() - epoch)
end

-- True when an hour falls between two times, even across midnight
-- (between(23, 18, 6) is true: 11 PM is between 6 PM and 6 AM).
function DayCycle.between(hour: number, from: number, to: number): boolean
	from %= 24
	to %= 24
	if from <= to then
		return hour >= from and hour < to
	end
	return hour >= from or hour < to
end

-- Dark enough for street lamps and headlights
function DayCycle.isNight(hour: number?): boolean
	return DayCycle.between(hour or DayCycle.now(), 18.6, 6.2)
end

-- "7:42 PM"
function DayCycle.format(hour: number): string
	local minutes = math.floor(hour * 60) % (24 * 60)
	local h = minutes // 60
	local m = minutes % 60
	local suffix = if h < 12 then "AM" else "PM"
	local h12 = h % 12
	if h12 == 0 then
		h12 = 12
	end
	return string.format("%d:%02d %s", h12, m, suffix)
end

return DayCycle
