-- Getting someone out of a seat, reliably.
--
-- Roblox normally lets you leave a seat by jumping, but our cars use
-- Space for the handbrake, and a jump set for a single moment from a
-- script is often ignored. So when someone needs to get out (pressing F,
-- the car blowing up, being arrested) the server undoes the weld that
-- holds them in the seat.

local Seats = {}

function Seats.eject(humanoid: Humanoid?)
	if not humanoid or not humanoid.Parent then
		return
	end
	local seat = humanoid.SeatPart
	if seat then
		local character = humanoid.Parent
		for _, child in seat:GetChildren() do
			if child:IsA("JointInstance") and child.Name == "SeatWeld" then
				local p1 = child.Part1
				if p1 == nil or p1:IsDescendantOf(character) then
					child:Destroy()
				end
			end
		end
	end
	humanoid.Sit = false
end

return Seats
