-- Things on the street: palm trees, benches, bins, bus stops, newspaper
-- boxes, traffic lights with street-name signs, small parks and car parks.

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent.Kit)
local F = require(script.Parent.Furniture)

local Street = {}

local Metal = Enum.Material.Metal
local Neon = Enum.Material.Neon
local Plastic = Enum.Material.SmoothPlastic
local Grass = Enum.Material.Grass

local SIGN_GREEN = Color3.fromRGB(20, 110, 60)

-- Turn (degrees) that makes a builder's front (-Z) point along (dx, dz)
local function facing(dx: number, dz: number): number
	return math.deg(math.atan2(-dx, -dz))
end
Street.facing = facing

function Street.palm(b, x, z, rng)
	local h = rng:NextNumber(26, 38)
	local lean = rng:NextNumber(-10, 10)
	local trunk = Color3.fromRGB(140, 110, 80)
	local segments = 4
	local top = Vector3.zero
	for i = 0, segments - 1 do
		local y = i * h / segments
		local part = b:cyl(x + lean * (i / segments) * 0.15, y, z, h / segments + 0.2, 2.2 - i * 0.25, trunk, Enum.Material.Wood)
		part.CastShadow = true
		top = Vector3.new(x + lean * ((i + 1) / segments) * 0.15, h, z)
	end
	local frond = Color3.fromRGB(60 + rng:NextInteger(0, 30), 140 + rng:NextInteger(0, 30), 60)
	for i = 0, 7 do
		local a = i * 45 + rng:NextNumber(-10, 10)
		local c = b:at(top.X, top.Y, top.Z, a)
		c:box(0, -0.4, -5.6, 2.6, 0.3, 11.5, frond, Grass, { tilt = -25, collide = false })
	end
	for i = 0, 2 do
		local a = math.rad(i * 120)
		b:ball(top.X + math.cos(a) * 0.9, top.Y - 0.9, top.Z + math.sin(a) * 0.9, 1.3, Color3.fromRGB(110, 80, 40), Plastic, {
			collide = false,
		})
	end
end

function Street.bin(b, x, z)
	b:cyl(x, 0, z, 3, 1.8, Color3.fromRGB(40, 80, 60), Metal)
	b:cyl(x, 3, z, 0.3, 2, Color3.fromRGB(30, 60, 45), Metal)
end

function Street.newsBoxes(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	for i, color in { Color3.fromRGB(200, 40, 40), Color3.fromRGB(40, 90, 180) } do
		local bx = (i - 1.5) * 2
		c:box(bx, 0, 0, 1.8, 3.6, 1.6, color, Metal)
		c:box(bx, 2.2, -0.81, 1.4, 1, 0.05, Kit.Glass, Enum.Material.Glass, { transparency = 0.3, collide = false })
	end
end

function Street.mailbox(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 2, 3.4, 2, Color3.fromRGB(30, 60, 140), Metal)
	c:cyl(0, 3.4, 0, 0.6, 2, Color3.fromRGB(30, 60, 140), Metal, { collide = false })
end

function Street.busStop(b, x, z, rot, roadName: string)
	local c = b:at(x, 0, z, rot)
	-- the open side faces -Z (the road)
	for _, px in { -4.4, 4.4 } do
		c:box(px, 0, 1.2, 0.3, 8, 0.3, Kit.DarkMetal, Metal)
	end
	c:box(0, 8, 0, 9.6, 0.3, 3.4, Kit.DarkMetal, Metal)
	c:box(0, 0.4, 1.3, 8.6, 7.4, 0.1, Kit.Glass, Enum.Material.Glass, { transparency = 0.6 })
	c:sign(-2, 1.5, 1.05, 3.2, 5, "PALMHAVEN\nSUMMER\nFEST", { bg = Color3.fromRGB(240, 120, 60), fg = Kit.White, glow = true, font = Enum.Font.Bangers })
	F.bench(c, 1.8, 0.2, 0, 4.4, Kit.LightWood)
	c:box(4.8, 0, -1.2, 0.25, 9, 0.25, Kit.Metal, Metal)
	c:sign(4.8, 8, -1.4, 1.8, 1.4, "BUS", { bg = Color3.fromRGB(40, 90, 180), fg = Kit.White, font = Enum.Font.GothamBlack })
	c:sign(0, 8.3, -1.75, 9, 0.9, roadName, { bg = Kit.DarkMetal, fg = Kit.White })
end

-- A traffic light head; colours are switched by the Ambience script
local function signalHead(b, x, y, z, rot, axis: string)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0, 1.4, 4, 1, Color3.fromRGB(30, 30, 30), Metal, { collide = false })
	for i, signal in { "R", "Y", "G" } do
		local ly = 3.1 - (i - 1) * 1.2
		c:box(0, ly + 0.45, -0.55, 1.1, 0.12, 0.5, Color3.fromRGB(20, 20, 20), Metal, { collide = false })
		local lampColor = ({ R = Color3.fromRGB(70, 10, 10), Y = Color3.fromRGB(70, 55, 10), G = Color3.fromRGB(10, 60, 25) })[signal]
		local lamp = c:box(0, ly - 0.4, -0.52, 0.8, 0.8, 0.08, lampColor, Neon, { collide = false })
		lamp:SetAttribute("Axis", axis)
		lamp:SetAttribute("Signal", signal)
		CollectionService:AddTag(lamp, "TrafficLamp")
	end
end

-- Corner pole with traffic lights for both roads and the two street names.
-- sx, sz: which corner of the block (+1 / -1).
function Street.signalPole(b, x, z, sx: number, sz: number, nsName: string, ewName: string)
	b:cyl(x, 0, z, 0.4, 1.2, Kit.DarkMetal, Metal)
	b:cyl(x, 0, z, 20, 0.8, Kit.DarkMetal, Metal)
	-- arm out over the north-south road, with the light above the lanes
	b:box(x + sx * 8, 18.6, z, 16, 0.5, 0.5, Kit.DarkMetal, Metal, { collide = false })
	signalHead(b, x + sx * 14, 14.4, z, facing(0, -sz), "NS")
	-- a head on the pole for the east-west road
	signalHead(b, x - sx * 0.8, 5, z + sz * 0.8, facing(-sx, 0), "EW")
	-- street name blades
	-- two blades back to back, each pushed out a little so the writing on
	-- one never sits on the back of the other (that flickers)
	for _, r in { 90, -90 } do
		local off = if r == 90 then -0.08 else 0.08
		b:sign(x + off, 20.2, z, 8, 1.3, nsName, { bg = SIGN_GREEN, fg = Kit.White, rot = r, depth = 0.12 })
	end
	for _, r in { 0, 180 } do
		local off = if r == 0 then -0.08 else 0.08
		b:sign(x, 21.7, z + off, 8, 1.3, ewName, { bg = SIGN_GREEN, fg = Kit.White, rot = r, depth = 0.12 })
	end
	-- walk button
	b:box(x - sx * 0.4, 3.6, z, 0.4, 0.8, 0.5, Color3.fromRGB(240, 200, 40), Plastic, { collide = false })
end

-- Decorate the curb side of one city block. b is centred on the block
-- at pavement level. half = half the block width.
function Street.decorateBlock(b, half: number, rng: Random, info)
	local edge = half - 1.6
	local sides = {
		{ nx = 0, nz = -1, name = info.northRoad },
		{ nx = 0, nz = 1, name = info.southRoad },
		{ nx = 1, nz = 0, name = info.eastRoad },
		{ nx = -1, nz = 0, name = info.westRoad },
	}
	for index, side in sides do
		local tx, tz = -side.nz, side.nx -- direction along the side
		local function spot(along: number, inset: number?)
			local d = edge - (inset or 0)
			return side.nx * d + tx * along, side.nz * d + tz * along
		end
		local outward = facing(side.nx, side.nz)
		local inward = facing(-side.nx, -side.nz)
		-- palm trees
		for _, along in { -32, 34, -72, 70 } do
			local x, z = spot(along)
			Street.palm(b, x, z, rng)
			b:box(x, 0, z, 4.5, 0.25, 4.5, Color3.fromRGB(90, 70, 50), Enum.Material.Ground, { collide = false })
		end
		-- bench facing the pavement, with a bin next to it
		local bx, bz = spot(-14, 0.4)
		F.bench(b, bx, bz, inward, 6)
		local tbx, tbz = spot(-9.5)
		Street.bin(b, tbx, tbz)
		-- newspaper boxes or a mailbox
		local nx, nz = spot(14, 0.3)
		if (index + info.seed) % 2 == 0 then
			Street.newsBoxes(b, nx, nz, inward)
		else
			Street.mailbox(b, nx, nz, inward)
		end
		-- bus stop on some north and south sides
		if info.busStop and side.nx == 0 and (index + info.seed) % 3 == 0 then
			local sx, sz = spot(-46 + 4, 0.2)
			Street.busStop(b, sx, sz, outward, side.name or "")
		end
	end
	-- traffic lights on the four corners
	for _, c in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
		local sx, sz = c[1], c[2]
		local ns = if sx > 0 then info.eastRoad else info.westRoad
		local ew = if sz > 0 then info.southRoad else info.northRoad
		Street.signalPole(b, sx * edge, sz * (edge - 7), sx, sz, ns or "", ew or "")
	end
end

-- Pocket park on a lot. W along the street, D deep, front at -Z.
function Street.park(b, W: number, D: number, rng: Random)
	b:box(0, 0, 0, W, 0.3, D, Color3.fromRGB(90, 150, 70), Grass)
	b:box(0, 0.3, 0, 4, 0.05, D, Color3.fromRGB(200, 190, 170), Enum.Material.Pavement, { collide = false })
	b:box(0, 0.3, 0, W, 0.05, 4, Color3.fromRGB(200, 190, 170), Enum.Material.Pavement, { collide = false })
	-- low hedge around the edge with gaps for the paths
	for _, s in { -1, 1 } do
		b:box(s * (W / 4 + 1), 0.3, -D / 2 + 0.8, W / 2 - 6, 1.6, 1.2, Color3.fromRGB(50, 110, 50), Grass)
		b:box(s * (W / 4 + 1), 0.3, D / 2 - 0.8, W / 2 - 6, 1.6, 1.2, Color3.fromRGB(50, 110, 50), Grass)
	end
	-- trees in the four quarters
	for _, q in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		Street.palm(b, q[1] * W / 4, q[2] * D / 4, rng)
	end
	-- benches along the paths
	F.bench(b, -5, -D / 4, -90, 6)
	F.bench(b, 5, D / 4, 90, 6)
	-- small playground
	local p = b:at(W / 4, 0.3, -D / 4 + 7, 0)
	p:box(0, 0, 0, 10, 0.1, 8, Color3.fromRGB(200, 120, 60), Enum.Material.Sand, { collide = false })
	p:box(-2.5, 0, 0, 2, 5, 2, Color3.fromRGB(230, 60, 60), Plastic)
	p:wedge(-2.5, 0, -3.5, 2, 5, 5, Color3.fromRGB(240, 200, 40), Plastic)
	for _, sx in { 1, 4.5 } do
		p:box(sx, 0, -1.5, 0.3, 6, 0.3, Kit.DarkMetal, Metal)
		p:box(sx, 0, 1.5, 0.3, 6, 0.3, Kit.DarkMetal, Metal)
	end
	p:box(2.75, 6, 0, 3.8, 0.3, 3.3, Kit.DarkMetal, Metal)
	p:box(2.75, 1.8, 0, 1.4, 0.2, 1, Color3.fromRGB(60, 120, 220), Plastic)
	p:box(2.75, 2, 0, 0.05, 4, 0.05, Kit.Metal, Metal, { collide = false })
	Street.bin(b, -3, -D / 2 + 3)
end

-- Small car park on a lot, with a few parked cars and a pay machine
function Street.parking(b, W: number, D: number, rng: Random)
	b:box(0, 0, 0, W, 0.25, D, Color3.fromRGB(55, 55, 60), Enum.Material.Asphalt)
	local spaces = math.floor((W - 4) / 8)
	local colors = {
		Color3.fromRGB(200, 40, 40),
		Color3.fromRGB(240, 240, 240),
		Color3.fromRGB(30, 30, 35),
		Color3.fromRGB(40, 90, 180),
		Color3.fromRGB(150, 150, 155),
	}
	for row = 0, 1 do
		local rz = if row == 0 then -D / 2 + 9 else D / 2 - 9
		for i = 0, spaces do
			local x = -W / 2 + 2 + i * 8
			b:box(x, 0.25, rz, 0.4, 0.03, 15, Kit.White, Plastic, { collide = false })
			if i < spaces and rng:NextNumber() < 0.6 then
				F.car(b:at(0, 0.25, 0), x + 4, rz, if row == 0 then 180 else 0, Kit.pick(rng, colors), Kit.pick(rng, { "sedan", "suv", "sport" }))
			end
		end
	end
	b:box(W / 2 - 2, 0.25, 0, 1.2, 4.6, 1, Kit.DarkMetal, Metal)
	b:box(W / 2 - 2.62, 3, 0, 0.05, 1, 0.8, Color3.fromRGB(80, 200, 255), Neon, { collide = false })
	b:box(-W / 2 + 1.5, 0.25, -D / 2 + 1.5, 0.4, 9, 0.4, Kit.DarkMetal, Metal)
	b:sign(-W / 2 + 1.5, 7, -D / 2 + 1.2, 3, 3, "P", { bg = Color3.fromRGB(40, 90, 180), fg = Kit.White, font = Enum.Font.GothamBlack })
end

return Street
