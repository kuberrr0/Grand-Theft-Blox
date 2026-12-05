-- Builds the roads out in the country as parts: the asphalt, lane lines,
-- bridges with barriers and pillars, tunnels with lights, marker posts and
-- road signs. Where each road goes comes from Shared/WorldPaths. Dirt tracks
-- are left to the terrain (they are shaped ground, not parts).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local WorldPaths = require(Shared:WaitForChild("WorldPaths"))
local Grid = require(Shared:WaitForChild("CityGrid"))

local Kit = require(script.Parent.Parent.World.Kit)

local RoadBuilder = {}

local rgb = Color3.fromRGB
local M = Enum.Material

local ASPHALT = rgb(48, 48, 53)
local YELLOW = rgb(240, 200, 60)
local WHITE = rgb(235, 235, 235)
local CONCRETE = rgb(178, 174, 166)
local SIGN_GREEN = rgb(20, 105, 60)

local DECK = 1 -- thickness of the road surface
local TUNNEL_HEIGHT = 26

local function part(
	parent: Instance,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	solid: boolean?
): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanTouch = false
	if solid == false then
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
	end
	p.Parent = parent
	return p
end

-- Fewer, longer pieces where the road is straight -------------------------------------

local function simplify(pts: { Vector3 }, first: number, last: number, tolerance: number, keep: { boolean })
	if last <= first + 1 then
		return
	end
	local a, b = pts[first], pts[last]
	local ab = b - a
	local len = ab.Magnitude
	local worst, worstIndex = 0, -1
	for i = first + 1, last - 1 do
		local ap = pts[i] - a
		local d
		if len < 1e-3 then
			d = ap.Magnitude
		else
			d = ap:Cross(ab).Magnitude / len
		end
		if d > worst then
			worst, worstIndex = d, i
		end
	end
	if worst > tolerance or len > 160 then
		if worstIndex < 0 then
			worstIndex = (first + last) // 2
		end
		keep[worstIndex] = true
		simplify(pts, first, worstIndex, tolerance, keep)
		simplify(pts, worstIndex, last, tolerance, keep)
	end
end

-- Pieces of road between kept points, each a straight run of one type
type Piece = { a: Vector3, b: Vector3, s0: number, s1: number, bridge: boolean, tunnel: boolean, index: number }

local function piecesOf(road): { Piece }
	local n = #road.X
	local pts = table.create(n)
	for i = 1, n do
		pts[i] = Vector3.new(road.X[i], road.Y[i], road.Z[i])
	end
	local function state(i: number): number
		return if road.Tunnel[i] then 2 elseif road.Bridge[i] then 1 else 0
	end
	local keep = table.create(n, false)
	keep[1], keep[n] = true, true
	for i = 2, n do
		if state(i) ~= state(i - 1) then
			keep[i - 1] = true
			keep[i] = true
		end
	end
	local runStart = 1
	for i = 2, n do
		if keep[i] then
			simplify(pts, runStart, i, 0.45, keep)
			runStart = i
		end
	end
	local pieces = {}
	local s = 0
	local prev = 1
	for i = 2, n do
		if keep[i] then
			local a, b = pts[prev], pts[i]
			local len = (b - a).Magnitude
			if len > 0.05 then
				table.insert(pieces, {
					a = a,
					b = b,
					s0 = s,
					s1 = s + len,
					bridge = road.Bridge[prev] and road.Bridge[i],
					tunnel = road.Tunnel[prev] and road.Tunnel[i],
					index = #pieces + 1,
				})
				s += len
			end
			prev = i
		end
	end
	return pieces
end

-- Lines painted on one piece (in the piece's own space: -Z runs from a to b)
local function paint(
	parent: Instance,
	cf: CFrame,
	len: number,
	x: number,
	width: number,
	color: Color3,
	from: number?,
	to: number?
)
	local z0 = -len / 2 + (from or 0)
	local z1 = -len / 2 + (to or len)
	if z1 - z0 < 0.2 then
		return
	end
	-- just above the road, so it never flickers
	part(
		parent,
		Vector3.new(width, 0.1, z1 - z0),
		cf * CFrame.new(x, 0.03, -(z0 + z1) / 2),
		color,
		M.SmoothPlastic,
		false
	)
end

local function dashes(parent: Instance, cf: CFrame, piece: Piece, x: number)
	local len = piece.s1 - piece.s0
	local DASH, PERIOD = 10, 40
	local s = math.floor(piece.s0 / PERIOD) * PERIOD
	while s < piece.s1 do
		local from = math.max(s, piece.s0) - piece.s0
		local to = math.min(s + DASH, piece.s1) - piece.s0
		if to > from then
			paint(parent, cf, len, x, 0.5, WHITE, from, to)
		end
		s += PERIOD
	end
end

-- Distance in miles, for road signs (1 stud is about a third of a metre)
local function miles(studs: number): string
	local mi = studs * 0.33 / 1609
	return string.format("%.1f mi", math.max(mi, 0.1))
end

local function placeName(id: string): string
	local town = WorldMap.TownById[id]
	if town then
		return town.Name
	end
	return Config.City.Name
end

-- Green guide sign on two legs, at the side of the road
local function guideSign(parent: Instance, at: CFrame, lines: { string })
	local b = Kit.builder(parent, at)
	local h = 4 + #lines * 3.2
	b:cyl(-7, 0, 0, 9 + h, 0.8, Kit.Metal, M.Metal)
	b:cyl(7, 0, 0, 9 + h, 0.8, Kit.Metal, M.Metal)
	b:sign(0, 9, -0.6, 18, h, table.concat(lines, "\n"), {
		bg = SIGN_GREEN,
		fg = WHITE,
		font = Enum.Font.GothamBold,
		pps = 20,
		maxDistance = 400,
	})
end

local function speedSign(parent: Instance, at: CFrame, limit: number)
	local b = Kit.builder(parent, at)
	b:cyl(0, 0, 0, 9, 0.5, Kit.Metal, M.Metal)
	b:sign(
		0,
		8.5,
		-0.3,
		3.6,
		4.6,
		"SPEED\nLIMIT\n" .. limit,
		{ bg = WHITE, fg = Kit.Black, pps = 30, maxDistance = 200 }
	)
end

-- Place something at distance s along the road, on its right (side = 1)
-- or left (-1), off the edge by `out` studs, facing oncoming drivers
local function alongRoad(pieces: { Piece }, s: number, side: number, out: number, width: number): CFrame?
	for _, p in pieces do
		if s >= p.s0 and s <= p.s1 then
			local t = (s - p.s0) / math.max(p.s1 - p.s0, 0.01)
			local pos = p.a:Lerp(p.b, t)
			local dir = Vector3.new(p.b.X - p.a.X, 0, p.b.Z - p.a.Z).Unit
			local right = Vector3.new(-dir.Z, 0, dir.X)
			local spot = pos + right * side * (width / 2 + out)
			-- face drivers coming along the road towards the sign
			local facing = if side > 0 then -dir else dir
			return CFrame.lookAt(spot, spot + facing)
		end
	end
	return nil
end

local function buildRoad(folder: Folder, road, roadIndex: number)
	local model = Instance.new("Model")
	model.Name = road.Name
	model:SetAttribute("Road", road.Name)
	model:SetAttribute("Kind", road.Kind)
	model.Parent = folder

	local W = road.Width
	local isHighway = road.Kind == "highway"
	local pieces = piecesOf(road)
	local lastDir: Vector3? = nil
	local railSpacing = 0

	for _, p in pieces do
		local len = p.s1 - p.s0
		local mid = (p.a + p.b) / 2
		-- alternate pieces sit a hair apart in height, so where two overlap on
		-- a bend nothing flickers
		local lift = if p.index % 2 == 0 then 0.02 else 0
		local cf = CFrame.lookAt(mid, p.b) * CFrame.new(0, lift, 0)
		local deck = part(model, Vector3.new(W, DECK, len), cf * CFrame.new(0, -DECK / 2, 0), ASPHALT, M.Asphalt)
		deck.Name = "Road"

		-- fill the little gap on the outside of each bend
		local dir = Vector3.new(p.b.X - p.a.X, 0, p.b.Z - p.a.Z).Unit
		if lastDir and lastDir:Dot(dir) < 0.99998 then
			local disc = part(
				model,
				Vector3.new(DECK, W, W),
				CFrame.new(p.a - Vector3.new(0, DECK / 2 + 0.035, 0)) * CFrame.Angles(0, 0, math.rad(90)),
				ASPHALT,
				M.Asphalt
			)
			disc.Shape = Enum.PartType.Cylinder
			disc.Name = "Joint"
		end
		lastDir = dir

		-- lane lines
		for _, off in { -0.45, 0.45 } do
			paint(model, cf, len, off, 0.35, YELLOW)
		end
		for _, side in { -1, 1 } do
			paint(model, cf, len, side * (W / 2 - 1.6), 0.5, WHITE)
			if isHighway then
				dashes(model, cf, p, side * W / 4)
			end
		end

		if p.bridge then
			-- concrete beam under the deck and barriers along the edges
			part(model, Vector3.new(W - 2, 3, len + 0.2), cf * CFrame.new(0, -DECK - 1.5, 0), CONCRETE, M.Concrete)
			for _, side in { -1, 1 } do
				local barrier = part(
					model,
					Vector3.new(1.4, 3, len + 0.1),
					cf * CFrame.new(side * (W / 2 - 0.7), 1.5, 0),
					CONCRETE,
					M.Concrete
				)
				barrier.Name = "Barrier"
			end
			-- pillars about every 70 studs, down into the ground
			railSpacing += len
			if railSpacing > 70 or p.index == 1 then
				railSpacing = 0
				local top = mid.Y - DECK - 3
				local ground = WorldMap.ground(mid.X, mid.Z)
				local rd, rl = WorldPaths.riverNear(mid.X, mid.Z)
				if rd and rd < WorldMap.River.Width / 2 + 20 then
					ground = math.min(ground, (rl :: number) - 14)
				end
				local lake = WorldMap.lakeAt(mid.X, mid.Z)
				if lake then
					ground = math.min(ground, lake - 40)
				end
				local bottom = ground - 8
				local h = top - bottom
				if h > 1 then
					local flat = CFrame.lookAt(Vector3.new(mid.X, 0, mid.Z), Vector3.new(p.b.X, 0, p.b.Z))
					local xs = if isHighway then { -W / 4, W / 4 } else { 0 }
					for _, x in xs do
						local pillar = part(
							model,
							Vector3.new(5, h, 5),
							flat * CFrame.new(x, bottom + h / 2, 0),
							CONCRETE,
							M.Concrete
						)
						pillar.Name = "Pillar"
					end
					part(model, Vector3.new(W - 4, 2.5, 6), flat * CFrame.new(0, top - 1.25, 0), CONCRETE, M.Concrete)
				end
			end
		elseif p.tunnel then
			-- walls, a roof and lights
			for _, side in { -1, 1 } do
				part(
					model,
					Vector3.new(2, TUNNEL_HEIGHT + 2, len + 0.2),
					cf * CFrame.new(side * (W / 2 + 2), TUNNEL_HEIGHT / 2 - 1, 0),
					rgb(196, 192, 182),
					M.Concrete
				)
				-- a walkway kerb
				part(
					model,
					Vector3.new(2.5, 0.8, len + 0.1),
					cf * CFrame.new(side * (W / 2 - 0.25), 0.4, 0),
					CONCRETE,
					M.Concrete
				)
			end
			part(
				model,
				Vector3.new(W + 6, 2, len + 0.2),
				cf * CFrame.new(0, TUNNEL_HEIGHT + 1, 0),
				rgb(150, 146, 138),
				M.Concrete
			)
			local strip = part(
				model,
				Vector3.new(1.2, 0.3, len - 2),
				cf * CFrame.new(0, TUNNEL_HEIGHT - 0.15, 0),
				rgb(255, 214, 150),
				M.Neon,
				false
			)
			if len > 30 then
				local light = Instance.new("PointLight")
				light.Range = 45
				light.Brightness = 1.2
				light.Color = rgb(255, 214, 150)
				light.Shadows = false
				light.Parent = strip
			end
		end
	end

	-- tunnel portals with the road's name over the entrance
	for k, p in pieces do
		local before = pieces[k - 1]
		local after = pieces[k + 1]
		if p.tunnel and (not before or not before.tunnel) then
			local at = CFrame.lookAt(p.a, p.b)
			local b = Kit.builder(model, at)
			b:box(0, TUNNEL_HEIGHT, 1, W + 16, 10, 4, rgb(170, 165, 155), M.Concrete)
			b:sign(
				0,
				TUNNEL_HEIGHT + 2,
				-1.2,
				W,
				5,
				string.upper(road.Name) .. " TUNNEL",
				{ bg = rgb(170, 165, 155), fg = Kit.Black, pps = 14, maxDistance = 400 }
			)
		end
		if p.tunnel and (not after or not after.tunnel) then
			local at = CFrame.lookAt(p.b, p.a)
			local b = Kit.builder(model, at)
			b:box(0, TUNNEL_HEIGHT, 1, W + 16, 10, 4, rgb(170, 165, 155), M.Concrete)
			b:sign(
				0,
				TUNNEL_HEIGHT + 2,
				-1.2,
				W,
				5,
				string.upper(road.Name) .. " TUNNEL",
				{ bg = rgb(170, 165, 155), fg = Kit.Black, pps = 14, maxDistance = 400 }
			)
		end
	end

	-- white marker posts along both sides (not on bridges, in tunnels or in towns)
	local total = pieces[#pieces] and pieces[#pieces].s1 or 0
	local posts = Instance.new("Folder")
	posts.Name = "Posts"
	posts.Parent = model
	local s = 60
	while s < total - 60 do
		for _, side in { -1, 1 } do
			local at = alongRoad(pieces, s, side, 3, W)
			if at then
				local pos = at.Position
				local inTown = WorldMap.flatness(pos.X, pos.Z) > 0.5
				local _, _, _, isBridge, isTunnel = WorldPaths.nearestRoad(pos.X, pos.Z)
				if not inTown and not isBridge and not isTunnel then
					-- a white marker post (one part, kept cheap)
					local post = part(
						posts,
						Vector3.new(0.5, 3.6, 0.5),
						at * CFrame.new(0, 1.8, 0),
						WHITE,
						M.SmoothPlastic,
						false
					)
					post.Name = "Post"
				end
			end
		end
		s += if road.Kind == "highway" then 120 else 100
	end

	-- signs at each end: where this road goes and how far, and the speed limit
	local fromName, toName = placeName(road.From), placeName(road.To)
	local startSign = alongRoad(pieces, math.min(150, total * 0.2), 1, 6, W)
	if startSign then
		guideSign(model, startSign, { string.upper(road.Name), toName .. "  " .. miles(total) })
	end
	local endSign = alongRoad(pieces, math.max(total - 150, total * 0.8), -1, 6, W)
	if endSign then
		-- this one faces drivers heading back the other way
		guideSign(
			model,
			endSign * CFrame.Angles(0, math.pi, 0),
			{ string.upper(road.Name), fromName .. "  " .. miles(total) }
		)
	end
	local limitAt = alongRoad(pieces, math.min(260, total * 0.3), 1, 5, W)
	if limitAt then
		-- Speed is in studs a second; signs are in mph (x 0.74), to the nearest 5
		speedSign(model, limitAt, math.floor(road.Speed * 0.74 / 5 + 0.5) * 5)
	end
	return model
end

-- The short stretch from the city's outer street, over the grass, to
-- where each road out of town begins
local function cityLink(folder: Folder, road, exitId: string)
	local exit = WorldMap.CityExits[exitId]
	local d = Vector3.new(exit.Dir.X, 0, exit.Dir.Y)
	local top = 0.2
	local b = Vector3.new(exit.X, top, exit.Z)
	local a = b - d * (WorldMap.CityGroundHalf - Grid.Half)
	local len = (b - a).Magnitude
	local W = road.Width
	local model = Instance.new("Model")
	model.Name = road.Name .. " (city link)"
	model.Parent = folder
	local cf = CFrame.lookAt((a + b) / 2, b)
	local deck = part(model, Vector3.new(W, DECK, len), cf * CFrame.new(0, -DECK / 2, 0), ASPHALT, M.Asphalt)
	deck.Name = "Road"
	for _, off in { -0.45, 0.45 } do
		paint(model, cf, len, off, 0.35, YELLOW)
	end
	for _, side in { -1, 1 } do
		paint(model, cf, len, side * (W / 2 - 1.6), 0.5, WHITE)
	end
end

function RoadBuilder.build(parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Highways"
	folder.Parent = parent
	for index, road in WorldPaths.roads() do
		if not road.Dirt then
			local ok, err = pcall(buildRoad, folder, road, index)
			if not ok then
				warn("[World] could not build " .. road.Name .. ": " .. tostring(err))
			end
			task.wait()
		end
		for _, id in { road.From, road.To } do
			if WorldMap.CityExits[id] then
				local ok, err = pcall(cityLink, folder, road, id)
				if not ok then
					warn("[World] could not join " .. road.Name .. " to the city: " .. tostring(err))
				end
			end
		end
	end
	return folder
end

return RoadBuilder
