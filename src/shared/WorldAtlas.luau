--!native
-- What the maps need to know about the land outside the city: a coloured
-- picture of the biomes (as strips, so the map can draw it with plain
-- frames), the country roads as dots, the towns, and a sat-nav that finds
-- a way along the city streets and the country roads.
--
-- Everything here is worked out from WorldMap and WorldPaths, the same
-- maths the server uses to build the land, so the map always matches it.

local Config = require(script.Parent.Config)
local Grid = require(script.Parent.CityGrid)
local WorldMap = require(script.Parent.WorldMap)
local WorldPaths = require(script.Parent.WorldPaths)

local WorldAtlas = {}

WorldAtlas.Size = WorldMap.Half * 2
-- deep sea, for whatever lies past the edge of the map
WorldAtlas.WaterColor = WorldMap.Biomes.Ocean.MapColor:Lerp(Color3.new(0, 0, 0.1), 0.25)

local floor, sqrt, abs = math.floor, math.sqrt, math.abs

-- Picture of the land --------------------------------------------------------------

export type Strip = { x0: number, x1: number, z: number, color: Color3 }

local function cellColor(x: number, z: number, step: number): (Color3, number)
	local h, b = WorldMap.ground(x, z)
	local water = WorldMap.lakeAt(x, z) or WorldMap.Sea
	local rd = WorldPaths.riverNear(x, z)
	local wet = h < water or (rd ~= nil and rd < 34)
	if wet then
		local depth = water - h
		local c = WorldMap.Biomes.Ocean.MapColor
		if rd and rd < 34 then
			return c:Lerp(Color3.new(1, 1, 1), 0.12), 0
		end
		-- three bands: shallows, sea, deep sea
		local band = if depth < 14 then 0.22 elseif depth < 70 then 0 else -0.25
		return if band > 0 then c:Lerp(Color3.new(1, 1, 1), band) else c:Lerp(Color3.new(0, 0, 0.1), -band), 0
	end
	if h > WorldMap.SnowLine then
		return Color3.fromRGB(240, 242, 248), 1
	end
	local c = if b == 0 then WorldMap.Biomes.Beach.MapColor else WorldMap.Biomes[WorldMap.BiomeOrder[b]].MapColor
	-- light from the north-west: slopes facing it are lighter
	local hx = WorldMap.ground(x + step * 0.5, z)
	local hz = WorldMap.ground(x, z + step * 0.5)
	local slope = ((hx - h) + (hz - h)) / (step * 0.5)
	local shade = if slope > 0.35
		then -0.22
		elseif slope > 0.12 then -0.1
		elseif slope < -0.35 then 0.16
		elseif slope < -0.12 then 0.07
		else 0
	if h > 420 then
		shade += 0.06 -- high ground a touch paler
	end
	if shade > 0 then
		c = c:Lerp(Color3.new(1, 1, 0.95), shade)
	elseif shade < 0 then
		c = c:Lerp(Color3.new(0.05, 0.06, 0.1), -shade)
	end
	return c, 1
end

export type Rect = { x: number, z: number, w: number, d: number, color: Color3 }

-- The land in the square from (x0, z0), `size` studs across, as n x n
-- cells, merged into as few one-colour rectangles as possible (runs along
-- each row, then runs that repeat down the rows). Positions are the
-- rectangles' middles. Calls yield() now and then so a client doesn't
-- freeze while it works.
function WorldAtlas.rects(x0: number, z0: number, size: number, n: number, yield: (() -> ())?): { Rect }
	local step = size / n
	local out: { Rect } = {}
	local open: { [string]: Rect } = {} -- runs still growing downwards
	for j = 0, n - 1 do
		local z = z0 + (j + 0.5) * step
		local row: { [string]: Rect } = {}
		local runColor: Color3? = nil
		local runHex = ""
		local runStart = 0
		for i = 0, n do
			local c: Color3? = nil
			local hex = ""
			if i < n then
				local x = x0 + (i + 0.5) * step
				-- the city draws itself; leave a hole for it
				if abs(x) >= WorldMap.CityGroundHalf or abs(z) >= WorldMap.CityGroundHalf then
					c = cellColor(x, z, step)
					hex = (c :: Color3):ToHex()
				end
			end
			if hex ~= runHex then
				if runColor then
					local key = runStart .. ":" .. i .. ":" .. runHex
					local r = open[key]
					if r then
						r.d += step
						r.z += step / 2
					else
						r = {
							x = x0 + (runStart + i) * 0.5 * step,
							z = z,
							w = (i - runStart) * step,
							d = step,
							color = runColor,
						}
						table.insert(out, r)
					end
					row[key] = r
				end
				runColor = c
				runHex = hex
				runStart = i
			end
		end
		open = row
		if yield and j % 4 == 3 then
			yield()
		end
	end
	return out
end

-- Roads as dots ------------------------------------------------------------------

export type Dot = { x: number, z: number, w: number, kind: string, bridge: boolean, tunnel: boolean }

-- A dot every `spacing` studs along every country road and highway
function WorldAtlas.roadDots(spacing: number): { Dot }
	local out = {}
	for _, road in WorldPaths.roads() do
		local carry = spacing
		for k = 2, #road.X do
			local x0, z0, x1, z1 = road.X[k - 1], road.Z[k - 1], road.X[k], road.Z[k]
			local len = sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2)
			local t = carry
			while t <= len do
				local f = t / len
				table.insert(out, {
					x = x0 + (x1 - x0) * f,
					z = z0 + (z1 - z0) * f,
					w = road.Width,
					kind = if road.Dirt then "track" else road.Kind,
					bridge = road.Bridge[k] == true,
					tunnel = road.Tunnel[k] == true,
				})
				t += spacing
			end
			carry = t - len
		end
	end
	return out
end

-- The dots in each `tile`-stud square, keyed "i,j" (tile = floor(x / tile))
function WorldAtlas.dotTiles(spacing: number, tile: number): { [string]: { Dot } }
	local out = {}
	for _, dot in WorldAtlas.roadDots(spacing) do
		local key = floor(dot.x / tile) .. "," .. floor(dot.z / tile)
		local list = out[key]
		if not list then
			list = {}
			out[key] = list
		end
		table.insert(list, dot)
	end
	return out
end

-- The town squares (a road ends at the edge of each)
function WorldAtlas.junctions(): { { x: number, z: number, size: number } }
	local out = {}
	for _, town in WorldMap.Towns do
		local j = WorldPaths.junction(town.Id)
		if j then
			table.insert(out, { x = town.X, z = town.Z, size = j.Size })
		end
	end
	return out
end

-- Sat-nav ------------------------------------------------------------------------
-- A graph of the city's crossings and points every ~100 studs along every
-- country road, joined where roads meet. A* finds the shortest way.

type Node = { x: number, z: number, links: { [number]: number } }

local nodes: { Node }? = nil
local roadNodes: { number } = {} -- every node out in the country (for "nearest")

local function addNode(list: { Node }, x: number, z: number): number
	table.insert(list, { x = x, z = z, links = {} })
	return #list
end

local function link(list: { Node }, a: number, b: number)
	if a == b then
		return
	end
	local na, nb = list[a], list[b]
	local d = sqrt((na.x - nb.x) ^ 2 + (na.z - nb.z) ^ 2)
	na.links[b] = d
	nb.links[a] = d
end

local function build(): { Node }
	if nodes then
		return nodes
	end
	local list: { Node } = {}
	-- the city grid
	local gridIds = {}
	for a = 0, Grid.N do
		for b = 0, Grid.N do
			local p = Grid.node(a, b)
			gridIds[a * 100 + b] = addNode(list, p.X, p.Z)
		end
	end
	for a = 0, Grid.N do
		for b = 0, Grid.N do
			if a < Grid.N then
				link(list, gridIds[a * 100 + b], gridIds[(a + 1) * 100 + b])
			end
			if b < Grid.N then
				link(list, gridIds[a * 100 + b], gridIds[a * 100 + b + 1])
			end
		end
	end
	-- where each road meets a town or the city
	local hubs: { [string]: number } = {}
	local function hub(id: string): number
		local existing = hubs[id]
		if existing then
			return existing
		end
		local exit = WorldMap.CityExits[id]
		local n
		if exit then
			n = addNode(list, exit.X, exit.Z)
			local a, b = Grid.nearestNode(Vector3.new(exit.X, 0, exit.Z))
			link(list, n, gridIds[a * 100 + b])
		else
			for _, town in WorldMap.Towns do
				if town.Id == id then
					n = addNode(list, town.X, town.Z)
					table.insert(roadNodes, n)
					break
				end
			end
		end
		hubs[id] = n
		return n
	end
	for _, road in WorldPaths.roads() do
		local prev = hub(road.From)
		local walked = 0
		for k = 1, #road.X do
			if k > 1 then
				walked += sqrt((road.X[k] - road.X[k - 1]) ^ 2 + (road.Z[k] - road.Z[k - 1]) ^ 2)
			end
			if k == 1 or k == #road.X or walked >= 100 then
				walked = 0
				local n = addNode(list, road.X[k], road.Z[k])
				table.insert(roadNodes, n)
				link(list, prev, n)
				prev = n
			end
		end
		link(list, prev, hub(road.To))
	end
	nodes = list
	return list
end

local function nearestNode(list: { Node }, x: number, z: number): number
	if abs(x) < Grid.Half + 60 and abs(z) < Grid.Half + 60 then
		local a, b = Grid.nearestNode(Vector3.new(x, 0, z))
		return a * (Grid.N + 1) + b + 1 -- grid nodes were added first, in this order
	end
	local best, bestD = 1, math.huge
	for _, n in roadNodes do
		local node = list[n]
		local d = (node.x - x) ^ 2 + (node.z - z) ^ 2
		if d < bestD then
			best, bestD = n, d
		end
	end
	-- the city's edge may still be nearer than any country road
	local a, b = Grid.nearestNode(Vector3.new(x, 0, z))
	local g = a * (Grid.N + 1) + b + 1
	if (list[g].x - x) ^ 2 + (list[g].z - z) ^ 2 < bestD then
		return g
	end
	return best
end

-- The node a position snaps to (the map redraws the route when it changes)
function WorldAtlas.nodeAt(x: number, z: number): number
	return nearestNode(build(), x, z)
end

-- Points from `from` to `to` along the roads (the first and last legs go
-- straight to the road, then along it)
function WorldAtlas.route(from: Vector3, to: Vector3): { Vector3 }
	local list = build()
	local s = nearestNode(list, from.X, from.Z)
	local t = nearestNode(list, to.X, to.Z)
	local goal = list[t]
	local gScore = { [s] = 0 }
	local cameFrom = {}
	local open = { s }
	local closed = {}
	while #open > 0 do
		-- small graph: a plain scan for the best open node is quick enough
		local bi, best, bestF = 1, open[1], math.huge
		for i, n in open do
			local node = list[n]
			local f = gScore[n] + sqrt((node.x - goal.x) ^ 2 + (node.z - goal.z) ^ 2)
			if f < bestF then
				bi, best, bestF = i, n, f
			end
		end
		if best == t then
			break
		end
		open[bi] = open[#open]
		open[#open] = nil
		closed[best] = true
		for other, d in list[best].links do
			if not closed[other] then
				local g = gScore[best] + d
				if gScore[other] == nil then
					table.insert(open, other)
					gScore[other] = g
					cameFrom[other] = best
				elseif g < gScore[other] then
					gScore[other] = g
					cameFrom[other] = best
				end
			end
		end
	end
	local path = {}
	local n: number? = t
	while n do
		local node = list[n]
		table.insert(path, 1, Vector3.new(node.x, 0, node.z))
		n = cameFrom[n]
	end
	if path[1] and (list[s].x ~= path[1].X or list[s].z ~= path[1].Z) then
		-- no way through (shouldn't happen): just point at it
		path = { Vector3.new(list[s].x, 0, list[s].z) }
	end
	table.insert(path, 1, Vector3.new(from.X, 0, from.Z))
	table.insert(path, Vector3.new(to.X, 0, to.Z))
	return path
end

-- Labels ----------------------------------------------------------------------------

export type Label = { name: string, kind: string, x: number, z: number, color: Color3, big: boolean }

function WorldAtlas.labels(): { Label }
	local out = {}
	for _, town in WorldMap.Towns do
		local biome = WorldMap.Biomes[town.Biome]
		table.insert(out, {
			name = town.Name,
			kind = town.Kind,
			x = town.X,
			z = town.Z,
			color = biome and biome.Color or Color3.new(1, 1, 1),
			big = town.R >= 200,
		})
	end
	for _, lake in WorldMap.Lakes do
		table.insert(
			out,
			{
				name = lake.Name,
				kind = "Lake",
				x = lake.X,
				z = lake.Z,
				color = WorldMap.Biomes.Ocean.Color,
				big = false,
			}
		)
	end
	return out
end

-- Big faint region names across the full map
local REGION_SPOTS = {
	{ "Forest", -3500, -3300 },
	{ "Mountains", -1500, -6300 },
	{ "Farmland", 2000, -1500 },
	{ "Desert", 5000, -2000 },
	{ "Swamp", -4700, 2700 },
	{ "Ocean", 2600, 5600 },
}
function WorldAtlas.regions(): { Label }
	local out = {}
	for _, spot in REGION_SPOTS do
		local biome = WorldMap.Biomes[spot[1]]
		table.insert(
			out,
			{ name = biome.Name, kind = "Region", x = spot[2], z = spot[3], color = biome.Color, big = true }
		)
	end
	return out
end

-- The map key: each kind of land and road, with its colour on the map
function WorldAtlas.legend(): { { name: string, color: Color3 } }
	local out = {}
	for _, name in { "Meadow", "Farmland", "Forest", "Mountains", "Desert", "Swamp", "Beach", "Ocean" } do
		local biome = WorldMap.Biomes[name]
		table.insert(out, { name = biome.Name, color = biome.MapColor })
	end
	return out
end

WorldAtlas.Enabled = Config.World.Enabled

return WorldAtlas
