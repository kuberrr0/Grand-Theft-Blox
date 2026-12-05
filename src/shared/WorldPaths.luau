--!native
-- Works out exactly where the roads and the river go: a smooth line
-- through each road's guide points, with heights that follow the land
-- but never get steeper than the road allows. Where the land drops away
-- (a valley, the river, a lake) the road becomes a bridge.
--
-- Plain maths, shared by the server (which builds the roads and shapes
-- the ground under them) and your screen (which draws them on the map).

local WorldMap = require(script.Parent.WorldMap)

local WorldPaths = {}

local SPACING = 10 -- studs between road samples
local RIVER_SPACING = 12
local SEA = WorldMap.Sea

local sqrt, min, max, abs, floor = math.sqrt, math.min, math.max, math.abs, math.floor

WorldPaths.Sides = {
	N = Vector2.new(0, -1),
	E = Vector2.new(1, 0),
	S = Vector2.new(0, 1),
	W = Vector2.new(-1, 0),
}
local SIDE_ORDER = { "N", "E", "S", "W" }

export type Road = {
	Name: string,
	Kind: string,
	Width: number,
	Lanes: number,
	Speed: number,
	Dirt: boolean,
	From: string,
	To: string,
	X: { number },
	Y: { number },
	Z: { number },
	Bridge: { boolean },
	Tunnel: { boolean },
	Length: number,
}

export type River = {
	X: { number },
	Z: { number },
	Level: { number },
	Width: number,
}

-- Smooth curve through points (Catmull-Rom), then even spacing ---------------------

local function spline(points: { Vector2 }, spacing: number): { Vector2 }
	local n = #points
	local dense = {}
	for i = 1, n - 1 do
		local p0 = points[i - 1] or (points[i] * 2 - points[i + 1])
		local p1 = points[i]
		local p2 = points[i + 1]
		local p3 = points[i + 2] or (points[i + 1] * 2 - points[i])
		local steps = max(2, floor((p2 - p1).Magnitude / 3))
		for s = 0, steps - 1 do
			local t = s / steps
			local t2, t3 = t * t, t * t * t
			local p = (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3)
				* 0.5
			table.insert(dense, p)
		end
	end
	table.insert(dense, points[n])
	-- resample at even spacing
	local out = { dense[1] }
	local carried = 0
	for i = 2, #dense do
		local a, b = dense[i - 1], dense[i]
		local seg = (b - a).Magnitude
		local pos = spacing - carried
		while pos <= seg do
			table.insert(out, a:Lerp(b, pos / seg))
			pos += spacing
		end
		carried = seg - (pos - spacing)
	end
	if (out[#out] - dense[#dense]).Magnitude > 1 then
		table.insert(out, dense[#dense])
	else
		out[#out] = dense[#dense]
	end
	return out
end
WorldPaths.spline = spline

-- The river ---------------------------------------------------------------------------

local river: River? = nil

function WorldPaths.river(): River
	if river then
		return river
	end
	local def = WorldMap.River
	local pts = spline(def.Points, RIVER_SPACING)
	local xs, zs, levels = {}, {}, {}
	local level = math.huge
	for i, p in pts do
		local g = WorldMap.ground(p.X, p.Y)
		-- water never runs uphill: the level only ever drops
		level = min(level, g - 7)
		xs[i], zs[i] = p.X, p.Y
		levels[i] = max(SEA, floor(level / 4) * 4)
	end
	river = { X = xs, Z = zs, Level = levels, Width = def.Width }
	return river :: River
end

-- Spatial lookup for line samples: which samples are near a spot
local function makeIndex(cell: number)
	return { cell = cell, map = {} :: { [number]: { any } } }
end

local function key(i: number, j: number): number
	return (i + 4096) * 8192 + (j + 4096)
end

local function indexAdd(index, x0: number, z0: number, x1: number, z1: number, item)
	local c = index.cell
	for i = floor(x0 / c), floor(x1 / c) do
		for j = floor(z0 / c), floor(z1 / c) do
			local k = key(i, j)
			local list = index.map[k]
			if not list then
				list = {}
				index.map[k] = list
			end
			table.insert(list, item)
		end
	end
end

local riverIndex = nil

local function getRiverIndex()
	if riverIndex then
		return riverIndex
	end
	local r = WorldPaths.river()
	riverIndex = makeIndex(128)
	local reach = r.Width / 2 + 220
	for i = 1, #r.X - 1 do
		local x0, x1 = min(r.X[i], r.X[i + 1]), max(r.X[i], r.X[i + 1])
		local z0, z1 = min(r.Z[i], r.Z[i + 1]), max(r.Z[i], r.Z[i + 1])
		indexAdd(riverIndex, x0 - reach, z0 - reach, x1 + reach, z1 + reach, i)
	end
	return riverIndex
end

-- Distance from a point to a sampled line's segment i (2D), and how far along it
local function segDist(xs, zs, i: number, x: number, z: number): (number, number)
	local ax, az = xs[i], zs[i]
	local dx, dz = xs[i + 1] - ax, zs[i + 1] - az
	local len2 = dx * dx + dz * dz
	local t = if len2 > 0 then ((x - ax) * dx + (z - az) * dz) / len2 else 0
	t = if t < 0 then 0 elseif t > 1 then 1 else t
	local px, pz = ax + dx * t - x, az + dz * t - z
	return sqrt(px * px + pz * pz), t
end

-- Distance to the river and its water level there (nil if far away)
function WorldPaths.riverNear(x: number, z: number): (number?, number?)
	local index = getRiverIndex()
	local list = index.map[key(floor(x / index.cell), floor(z / index.cell))]
	if not list then
		return nil, nil
	end
	local r = river :: River
	local best, level = math.huge, 0
	for _, i in list do
		local d, t = segDist(r.X, r.Z, i, x, z)
		if d < best then
			best = d
			level = r.Level[i] + (r.Level[i + 1] - r.Level[i]) * t
		end
	end
	return best, level
end

-- Roads ---------------------------------------------------------------------------------

local roads: { Road }? = nil
local junctions: { [string]: { Size: number, Level: number, Sides: { [string]: number } } } = {}

local function endInfo(id: string)
	local exit = WorldMap.CityExits[id]
	if exit then
		return { exit = exit, pos = Vector2.new(exit.X, exit.Z) }
	end
	local town = WorldMap.TownById[id]
	assert(town, "unknown road end " .. id)
	return { town = town, pos = Vector2.new(town.X, town.Z) }
end

-- Pick which side of a town a road comes in on (each side once)
local function pickSide(town, toward: Vector2): string
	local j = junctions[town.Id]
	local dir = (toward - Vector2.new(town.X, town.Z)).Unit
	local best, bestDot = "N", -math.huge
	for _, side in SIDE_ORDER do
		if not j.Sides[side] then
			local d = WorldPaths.Sides[side]:Dot(dir)
			if d > bestDot then
				best, bestDot = side, d
			end
		end
	end
	return best
end

-- The guide points leading out of one end of a road
local function endPoints(info, toward: Vector2, roadIndex: number): ({ Vector2 }, string?)
	if info.exit then
		local p, d = info.pos, info.exit.Dir
		return { p, p + d * 160, p + d * 340 }, nil
	end
	local town = info.town
	local side = pickSide(town, toward)
	junctions[town.Id].Sides[side] = roadIndex
	local c = info.pos
	local d = WorldPaths.Sides[side]
	return { c, c + d * (town.R * 0.6), c + d * (town.R + 200) }, side
end

local function buildRoad(def, index: number): Road
	local kind = WorldMap.RoadKinds[def.Kind]
	local from, to = endInfo(def.From), endInfo(def.To)
	local first = def.Points[1] or to.pos
	local last = def.Points[#def.Points] or from.pos
	local startPts, startSide = endPoints(from, first, index)
	local endPts, endSide = endPoints(to, last, index)

	-- guide points, minus any that crowd the towns' straight approaches
	local guide = table.clone(startPts)
	for _, p in def.Points do
		local ok = true
		for _, info in { from, to } do
			if info.town and (p - info.pos).Magnitude < info.town.R + 320 then
				ok = false
			end
		end
		if ok then
			table.insert(guide, p)
		end
	end
	for i = #endPts, 1, -1 do
		table.insert(guide, endPts[i])
	end

	local pts = spline(guide, SPACING)
	local n = #pts

	-- ground under the road, and what it has to clear
	local g, need, must = table.create(n, 0), table.create(n, -math.huge), table.create(n, false)
	local fixed: { number? } = {}
	for i, p in pts do
		local h = WorldMap.ground(p.X, p.Y)
		g[i] = h
		local floorY = SEA + 3.5
		local rd, rl = WorldPaths.riverNear(p.X, p.Y)
		if rd and rd < WorldMap.River.Width / 2 + 30 then
			floorY = max(floorY, (rl :: number) + 16)
			must[i] = true
		end
		local lake = WorldMap.lakeAt(p.X, p.Y)
		if lake then
			floorY = max(floorY, lake + 12)
			must[i] = true
		end
		need[i] = floorY
	end
	-- flat where the road meets the city or a town square
	for _, info in { { from, 1, 1 }, { to, n, -1 } } do
		local e, start, step = info[1], info[2], info[3]
		local reach = if e.exit then 300 else e.town.R * 0.9
		local level = if e.exit then 0.2 else WorldMap.townLevel(e.town) + 0.2
		local i = start
		while i >= 1 and i <= n and (pts[i] - e.pos).Magnitude <= reach do
			fixed[i] = level
			i += step
		end
	end

	-- the lowest the road may go and still clear water, without breaking the grade
	local step = kind.MaxGrade * SPACING
	local low = table.clone(need)
	for i = 2, n do
		low[i] = max(low[i], low[i - 1] - step)
	end
	for i = n - 1, 1, -1 do
		low[i] = max(low[i], low[i + 1] - step)
	end

	-- follow the ground, smoothed
	local y = table.create(n, 0)
	local W = 9
	for i = 1, n do
		local sum, cnt = 0, 0
		for k = max(1, i - W), min(n, i + W) do
			sum += g[k]
			cnt += 1
		end
		y[i] = max(sum / cnt, low[i])
	end
	for i = 1, n do
		if fixed[i] then
			y[i] = fixed[i] :: number
		end
	end
	-- never steeper than the road allows
	for _ = 1, 3 do
		for i = 2, n do
			if not fixed[i] then
				y[i] = max(low[i], math.clamp(y[i], y[i - 1] - step, y[i - 1] + step))
			end
		end
		for i = n - 1, 1, -1 do
			if not fixed[i] then
				y[i] = max(low[i], math.clamp(y[i], y[i + 1] - step, y[i + 1] + step))
			end
		end
	end
	-- round off the tops and bottoms of hills
	local smoothY = table.clone(y)
	for i = 1, n do
		if not fixed[i] then
			local sum, cnt = 0, 0
			for k = max(1, i - 3), min(n, i + 3) do
				sum += y[k]
				cnt += 1
			end
			smoothY[i] = max(sum / cnt, low[i])
		end
	end
	y = smoothY
	for i = 2, n do
		if not fixed[i] then
			y[i] = math.clamp(y[i], y[i - 1] - step, y[i - 1] + step)
		end
	end
	for i = n - 1, 1, -1 do
		if not fixed[i] then
			y[i] = math.clamp(y[i], y[i + 1] - step, y[i + 1] + step)
		end
	end

	-- bridges: over water, and wherever the land falls well below the road
	local bridge = table.create(n, false)
	for i = 1, n do
		bridge[i] = must[i] or (not fixed[i] and y[i] - g[i] > 14)
	end
	-- tiny bridges are just embankments, unless they cross water
	local i = 1
	while i <= n do
		if bridge[i] then
			local j = i
			local wet = false
			while j <= n and bridge[j] do
				wet = wet or must[j]
				j += 1
			end
			if j - i < 4 and not wet then
				for k = i, j - 1 do
					bridge[k] = false
				end
			else
				-- start and end a little early so the ends sit on solid ground
				for k = max(1, i - 2), min(n, j + 1) do
					if not fixed[k] then
						bridge[k] = true
					end
				end
			end
			i = j + 2
		else
			i += 1
		end
	end
	-- tunnels: where the road would need a very deep cutting
	local tunnel = table.create(n, false)
	i = 1
	while i <= n do
		if not fixed[i] and not bridge[i] and g[i] - y[i] > 42 then
			local j = i
			while j <= n and not fixed[j] and not bridge[j] and g[j] - y[j] > 30 do
				j += 1
			end
			if j - i >= 6 and not kind.Dirt then
				for k = i, j - 1 do
					tunnel[k] = true
				end
			end
			i = j + 1
		else
			i += 1
		end
	end
	if kind.Dirt then
		-- dirt tracks are just shaped ground: they ford instead of bridging
		for k = 1, n do
			if not must[k] then
				bridge[k] = false
			end
		end
	end

	local xs, ys, zs = table.create(n, 0), y, table.create(n, 0)
	local length = 0
	for k, p in pts do
		xs[k], zs[k] = p.X, p.Y
		if k > 1 then
			length += (p - pts[k - 1]).Magnitude
		end
	end
	return {
		Name = def.Name,
		Kind = def.Kind,
		Width = kind.Width,
		Lanes = kind.Lanes,
		Speed = kind.Speed,
		Dirt = kind.Dirt == true,
		From = def.From,
		To = def.To,
		FromSide = startSide,
		ToSide = endSide,
		X = xs,
		Y = ys,
		Z = zs,
		Bridge = bridge,
		Tunnel = tunnel,
		Length = length,
	} :: any
end

-- Cut back road ends so they stop at the edge of each town's crossroads square
local function trimEnds(road)
	for _, which in { "From", "To" } do
		local town = WorldMap.TownById[road[which]]
		if town then
			local half = junctions[town.Id].Size / 2
			local xs, ys, zs, br = road.X, road.Y, road.Z, road.Bridge
			local side = WorldPaths.Sides[road[which .. "Side"]]
			local cut = Vector2.new(town.X, town.Z) + side * half
			if which == "From" then
				while #xs > 2 and (Vector2.new(xs[2], zs[2]) - Vector2.new(town.X, town.Z)).Magnitude <= half do
					table.remove(xs, 1)
					table.remove(ys, 1)
					table.remove(zs, 1)
					table.remove(br, 1)
					table.remove(road.Tunnel, 1)
				end
				xs[1], zs[1] = cut.X, cut.Y
			else
				while
					#xs > 2
					and (Vector2.new(xs[#xs - 1], zs[#zs - 1]) - Vector2.new(town.X, town.Z)).Magnitude <= half
				do
					table.remove(xs)
					table.remove(ys)
					table.remove(zs)
					table.remove(br)
					table.remove(road.Tunnel)
				end
				xs[#xs], zs[#zs] = cut.X, cut.Y
			end
		end
	end
end

function WorldPaths.roads(): { Road }
	if roads then
		return roads
	end
	junctions = {}
	for _, town in WorldMap.Towns do
		junctions[town.Id] = { Size = 0, Level = WorldMap.townLevel(town), Sides = {} }
	end
	local list = {}
	for index, def in WorldMap.Roads do
		local road = buildRoad(def, index)
		list[index] = road
		for _, id in { def.From, def.To } do
			local j = junctions[id]
			if j then
				j.Size = max(j.Size, road.Width)
			end
		end
	end
	for _, road in list do
		trimEnds(road)
	end
	roads = list
	return list
end

-- Each town's crossroads: how big the square is, how high, and which road
-- (by index) comes in on which side
function WorldPaths.junction(townId: string)
	WorldPaths.roads()
	return junctions[townId]
end

-- Roads near a spot ----------------------------------------------------------------------

local roadIndex = nil
WorldPaths.Reach = 140 -- how far from a road its effect on the ground reaches

function WorldPaths.roadIndex()
	if roadIndex then
		return roadIndex
	end
	roadIndex = makeIndex(64)
	for r, road in WorldPaths.roads() do
		local reach = road.Width / 2 + WorldPaths.Reach
		local xs, zs = road.X, road.Z
		for i = 1, #xs - 1 do
			local x0, x1 = min(xs[i], xs[i + 1]), max(xs[i], xs[i + 1])
			local z0, z1 = min(zs[i], zs[i + 1]), max(zs[i], zs[i + 1])
			indexAdd(roadIndex, x0 - reach, z0 - reach, x1 + reach, z1 + reach, r * 100000 + i)
		end
	end
	return roadIndex
end

-- Road segments whose reach covers a 64-stud cell (as road*100000 + segment)
function WorldPaths.segmentsInCell(i: number, j: number): { number }?
	return WorldPaths.roadIndex().map[key(i, j)]
end

-- Nearest road to a point: distance, road height there, the road, whether
-- that bit is a bridge. Only looks at roads within reach.
function WorldPaths.nearestRoad(x: number, z: number): (number, number, Road?, boolean, boolean)
	local index = WorldPaths.roadIndex()
	local list = index.map[key(floor(x / 64), floor(z / 64))]
	if not list then
		return math.huge, 0, nil, false, false
	end
	local all = roads :: { Road }
	local best, height, which, isBridge, isTunnel = math.huge, 0, nil, false, false
	for _, code in list do
		local r = floor(code / 100000)
		local i = code - r * 100000
		local road = all[r]
		local d, t = segDist(road.X, road.Z, i, x, z)
		-- prefer whichever road's edge is closest
		local edge = d - road.Width / 2
		if edge < best then
			best = edge
			height = road.Y[i] + (road.Y[i + 1] - road.Y[i]) * t
			which = road
			isBridge = road.Bridge[i] and road.Bridge[i + 1]
			isTunnel = road.Tunnel[i] or road.Tunnel[i + 1]
		end
	end
	return best, height, which, isBridge, isTunnel
end

-- Is any road (or its verge) within `clear` studs of a spot?
function WorldPaths.nearRoad(x: number, z: number, clear: number): boolean
	local edge = WorldPaths.nearestRoad(x, z)
	return edge < clear
end

return WorldPaths
