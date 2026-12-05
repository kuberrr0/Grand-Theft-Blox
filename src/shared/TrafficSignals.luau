-- When each traffic light is green, yellow or red. The server (AI drivers)
-- and every player's screen (the lamps) use this same clock, so what you
-- see is exactly what the traffic obeys.
--
-- Each crossing runs its own cycle: north-south gets green while
-- east-west is red, then yellow, then a short all-red so the junction
-- clears, then the other way round. Neighbouring crossings are offset
-- from each other (a "green wave"), so a driver going steadily east or
-- south tends to meet several greens in a row, and the city's lights
-- never all change at once.

local TrafficSignals = {}

TrafficSignals.Green = 13
TrafficSignals.Yellow = 3.5
TrafficSignals.AllRed = 2

local HALF = TrafficSignals.Green + TrafficSignals.Yellow + TrafficSignals.AllRed
TrafficSignals.Cycle = HALF * 2

-- About how long it takes to drive one block at city speed
local WAVE_STEP = 6.4

function TrafficSignals.offset(a: number, b: number): number
	return (-(a + b) * WAVE_STEP + ((a * 7 + b * 13) % 5) * 0.7) % TrafficSignals.Cycle
end

-- Returns "G", "Y" or "R" for traffic on that axis ("NS" or "EW") at
-- crossing (a, b), and how many seconds until it changes.
function TrafficSignals.state(a: number, b: number, axis: string, t: number): (string, number)
	local s = (t + TrafficSignals.offset(a, b)) % TrafficSignals.Cycle
	if axis == "EW" then
		s = (s + HALF) % TrafficSignals.Cycle
	end
	local g, y = TrafficSignals.Green, TrafficSignals.Yellow
	if s < g then
		return "G", g - s
	elseif s < g + y then
		return "Y", g + y - s
	end
	return "R", TrafficSignals.Cycle - s
end

-- Walk signs for people crossing alongside traffic on that axis:
-- "Walk", "Flash" (finish crossing) or "Stop"
function TrafficSignals.walk(a: number, b: number, axis: string, t: number): string
	local signal, left = TrafficSignals.state(a, b, axis, t)
	if signal == "G" then
		return if left > 5 then "Walk" else "Flash"
	elseif signal == "Y" then
		return "Flash"
	end
	return "Stop"
end

return TrafficSignals
