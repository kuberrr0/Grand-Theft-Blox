-- Finds the inside of a kind of building (the hospital, the police
-- station, the gun store) so other scripts can put things in it.
--
-- It looks everywhere in the world: the city, and the towns out on the
-- island (which are saved with the place, or built a little after the
-- city when nothing has been saved). Use Places.onRoom to hear about
-- every room of a kind, including ones that appear later.
--
-- A room is given as a CFrame on its floor, in the middle of the shop
-- floor, facing the street (-Z is towards the front door), plus half its
-- width (hx) and half its depth (hz). That matches how the furniture
-- scripts in World/Interiors place things, so a spot like (0, 0, -6)
-- there is (0, 0, -6) here too.

local Workspace = game:GetService("Workspace")

local Places = {}

export type Room = { cf: CFrame, hx: number, hz: number, name: string, model: Model }

local FLOOR = 0.3 -- floor slab thickness (World/Shell)

local byKind: { [string]: { Room } } = {}
local seen: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local listeners: { [string]: { (Room) -> () } } = {}
local started = false

local function consider(d: Instance)
	if not d:IsA("BasePart") or d.Name ~= "Zone" or seen[d] then
		return
	end
	local model = d.Parent
	if not model or not model:IsA("Model") then
		return
	end
	local kind = model:GetAttribute("Kind")
	if type(kind) ~= "string" then
		return
	end
	seen[d] = true
	local room: Room = {
		cf = d.CFrame * CFrame.new(0, -d.Size.Y / 2 + FLOOR, 0),
		hx = d.Size.X / 2,
		hz = d.Size.Z / 2,
		name = model.Name,
		model = model,
	}
	local list = byKind[kind]
	if not list then
		list = {}
		byKind[kind] = list
	end
	table.insert(list, room)
	model.Destroying:Connect(function()
		local i = table.find(list, room)
		if i then
			table.remove(list, i)
		end
	end)
	for _, fn in listeners[kind] or {} do
		task.spawn(fn, room)
	end
end

function Places.start(_city)
	if started then
		return
	end
	started = true
	for _, d in Workspace:GetDescendants() do
		consider(d)
	end
	Workspace.DescendantAdded:Connect(function(d)
		if d.Name == "Zone" then
			-- wait a moment so the building is fully put together
			task.defer(consider, d)
		end
	end)
end

function Places.rooms(kind: string): { Room }
	return byKind[kind] or {}
end

-- Call fn for every room of this kind there is now, and for each new one
function Places.onRoom(kind: string, fn: (Room) -> ())
	local list = listeners[kind]
	if not list then
		list = {}
		listeners[kind] = list
	end
	table.insert(list, fn)
	for _, room in Places.rooms(kind) do
		task.spawn(fn, room)
	end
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
