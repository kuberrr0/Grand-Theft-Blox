-- Finds the inside of a kind of building (the hospital, the police
-- station, the gun store) so other scripts can put things in it.
--
-- A room is given as a CFrame on its floor, in the middle of the shop
-- floor, facing the street (-Z is towards the front door), plus half its
-- width (hx) and half its depth (hz). That matches how the furniture
-- scripts in World/Interiors place things, so a spot like (0, 0, -6)
-- there is (0, 0, -6) here too.

local Places = {}

export type Room = { cf: CFrame, hx: number, hz: number, name: string, model: Model }

local FLOOR = 0.3 -- floor slab thickness (World/Shell)

local cache: { [string]: { Room } } = {}
local cityFolder: Instance

function Places.start(city)
	cityFolder = city.Folder
end

function Places.rooms(kind: string): { Room }
	local found = cache[kind]
	if found then
		return found
	end
	found = {}
	if cityFolder then
		for _, d in cityFolder:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Zone" then
				local model = d.Parent
				if model and model:IsA("Model") and model:GetAttribute("Kind") == kind then
					table.insert(found, {
						cf = d.CFrame * CFrame.new(0, -d.Size.Y / 2 + FLOOR, 0),
						hx = d.Size.X / 2,
						hz = d.Size.Z / 2,
						name = model.Name,
						model = model,
					})
				end
			end
		end
	end
	cache[kind] = found
	return found
end

-- The room of this kind nearest to a point
function Places.nearest(kind: string, pos: Vector3?): Room?
	local best, bestD = nil, math.huge
	for _, room in Places.rooms(kind) do
		local d = if pos then (room.cf.Position - pos).Magnitude else 0
		if d < bestD then
			best, bestD = room, d
		end
	end
	return best
end

return Places
