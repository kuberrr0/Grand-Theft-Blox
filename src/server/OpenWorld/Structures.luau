-- The buildings and landmarks out in the country: cabins and farmhouses
-- you can walk into, barns, silos, a windpump, water towers, a motel, a
-- lumber mill, ski chalets, stilt shacks, a boardwalk and pier with a big
-- wheel, a lighthouse, an observatory, an airfield, a mine, a quarry, a
-- solar farm and a campground.
--
-- Every function takes a builder whose spot is the middle of the thing at
-- ground level, with -Z as its front (see World/Kit).

local Kit = require(script.Parent.Parent.World.Kit)
local F = require(script.Parent.Parent.World.Furniture)
local Doors = require(script.Parent.Parent.World.Doors)

local S = {}

local rgb = Color3.fromRGB
local M = Enum.Material
local WOOD = rgb(124, 88, 58)
local DARK_WOOD = rgb(84, 60, 42)
local WHITE = Kit.White
local CONCRETE = rgb(178, 174, 166)
local RUST = rgb(150, 82, 50)

local function pick(rng: Random, list)
	return list[rng:NextInteger(1, #list)]
end

-- A gable roof over a W x D box whose walls are wallH tall. Ridge runs along X.
function S.gableRoof(b, W: number, D: number, wallH: number, rise: number, color: Color3, material: Enum.Material?)
	local over = 1.5
	b:wedge(0, wallH, -D / 4 - over / 2, W + over * 2, rise, D / 2 + over, color, material or M.Slate)
	b:wedge(0, wallH, D / 4 + over / 2, W + over * 2, rise, D / 2 + over, color, material or M.Slate, { rot = 180 })
end

-- A little sign on a post
function S.postSign(b, x: number, z: number, rot: number, text: string, bg: Color3?, fg: Color3?)
	local s = b:at(x, 0, z, rot)
	s:box(-3.2, 0, 0, 0.5, 6, 0.5, DARK_WOOD, M.Wood)
	s:box(3.2, 0, 0, 0.5, 6, 0.5, DARK_WOOD, M.Wood)
	s:sign(
		0,
		3.4,
		-0.4,
		7.4,
		2.6,
		text,
		{ bg = bg or WOOD, fg = fg or rgb(250, 240, 220), font = Enum.Font.Merriweather, pps = 30 }
	)
end

-- A glowing lamp on a post with a real light
function S.lampPost(b, x: number, z: number, height: number?, color: Color3?)
	local h = height or 14
	b:cyl(x, 0, z, h, 0.6, Kit.DarkMetal, M.Metal)
	local bulb = b:box(x, h, z, 1.6, 1.6, 1.6, color or Kit.WarmLight, M.Neon, { collide = false })
	Kit.pointLight(bulb, 32, 0.9, color or Kit.WarmLight)
	b:box(x, h + 1.6, z, 2.2, 0.4, 2.2, Kit.DarkMetal, M.Metal)
end

local function fence(b, x0: number, z0: number, x1: number, z1: number, color: Color3?)
	local c = color or rgb(230, 225, 210)
	local dx, dz = x1 - x0, z1 - z0
	local len = math.sqrt(dx * dx + dz * dz)
	local rot = math.deg(math.atan2(-dx, -dz))
	local mid = b:at((x0 + x1) / 2, 0, (z0 + z1) / 2, rot)
	mid:box(0, 2.2, 0, 0.3, 0.5, len, c, M.Wood)
	mid:box(0, 3.8, 0, 0.3, 0.5, len, c, M.Wood)
	local posts = math.max(1, math.floor(len / 10))
	for i = 0, posts do
		mid:box(0, 0, -len / 2 + i * len / posts, 0.6, 4.6, 0.6, c, M.Wood)
	end
end
S.fence = fence

-- A house or cabin you can walk into ---------------------------------------------------------
-- opts: wall, roof, wallMaterial, trim, porch (bool), chimney, furnish (bool), door (colour)
function S.house(b, rng: Random, W: number, D: number, opts)
	opts = opts or {}
	local wallH = opts.height or 12
	local T = 0.8
	local wall = opts.wall
		or pick(rng, { rgb(230, 225, 210), rgb(200, 170, 130), rgb(170, 190, 200), rgb(220, 200, 160) })
	local mat = opts.wallMaterial or M.WoodPlanks
	local roof = opts.roof or pick(rng, { rgb(90, 60, 50), rgb(60, 70, 80), rgb(110, 50, 40) })
	b:box(0, -2, 0, W + 1, 2.4, D + 1, CONCRETE, M.Concrete) -- foundation
	local f = b:at(0, 0.4, 0)
	f:box(0, 0, 0, W, 0.3, D, rgb(150, 110, 75), M.WoodPlanks)
	local i = f:at(0, 0.3, 0)
	local doorW = 5
	local front = {
		{ from = W / 2 - doorW / 2, to = W / 2 + doorW / 2, bottom = 0, top = 8.5 },
		{ from = 3, to = 7, bottom = 3.5, top = 8, glass = true },
		{ from = W - 7, to = W - 3, bottom = 3.5, top = 8, glass = true },
	}
	local side = { { from = D / 2 - 2.5, to = D / 2 + 2.5, bottom = 3.5, top = 8, glass = true } }
	i:wall(-W / 2, -D / 2 + T / 2, W / 2, -D / 2 + T / 2, wallH, T, wall, mat, front, rgb(170, 200, 220))
	i:wall(-W / 2, D / 2 - T / 2, W / 2, D / 2 - T / 2, wallH, T, wall, mat, {
		{ from = W / 2 - 3, to = W / 2 + 3, bottom = 3.5, top = 8, glass = true },
	}, rgb(170, 200, 220))
	i:wall(-W / 2 + T / 2, -D / 2 + T, -W / 2 + T / 2, D / 2 - T, wallH, T, wall, mat, side, rgb(170, 200, 220))
	i:wall(W / 2 - T / 2, -D / 2 + T, W / 2 - T / 2, D / 2 - T, wallH, T, wall, mat, side, rgb(170, 200, 220))
	-- ceiling, then the roof on top
	i:box(0, wallH, 0, W, 0.4, D, rgb(235, 230, 220), M.SmoothPlastic)
	S.gableRoof(i, W, D, wallH + 0.4, opts.rise or math.min(D * 0.35, 10), roof, opts.roofMaterial)
	local light = i:lamp(0, wallH, 0, { range = 22, brightness = 0.7 })
	light.Name = "CeilingLight"
	-- door that swings open by itself as you walk up
	local doorColor = opts.door or rgb(120, 60, 40)
	local panel = i:box(0, 0, -D / 2 + T / 2, doorW - 0.2, 8.4, 0.3, doorColor, M.Wood)
	panel.Name = "Door"
	local hinge = panel.CFrame * CFrame.new(-doorW / 2, 0, 0)
	local open = hinge * CFrame.Angles(0, math.rad(-95), 0) * CFrame.new(doorW / 2, 0, 0)
	Doors.add(panel.Position, { { part = panel, closed = panel.CFrame, open = open } })
	if opts.porch ~= false then
		b:box(0, 0, -D / 2 - 4, W * 0.6, 0.7, 8, rgb(140, 100, 70), M.WoodPlanks)
		for _, x in { -W * 0.3 + 0.5, W * 0.3 - 0.5 } do
			b:box(x, 0.7, -D / 2 - 7.5, 0.6, 9, 0.6, WHITE, M.Wood)
		end
		b:box(0, 9.7, -D / 2 - 4, W * 0.6 + 1, 0.4, 8.5, roof, M.Slate)
		F.chair(b:at(0, 0.7, 0), -W * 0.2, -D / 2 - 3, 180, rgb(200, 190, 170))
	end
	if opts.chimney ~= false then
		i:box(W / 2 - 3, wallH, D / 4, 2.6, (opts.rise or 8) + 5, 2.6, rgb(140, 80, 60), M.Brick)
	end
	if opts.furnish ~= false then
		local r = i
		F.rug(r, 0, 0, W * 0.4, D * 0.35, pick(rng, { rgb(160, 60, 50), rgb(60, 90, 140), rgb(170, 140, 80) }))
		F.sofa(
			r,
			-W / 2 + 4,
			0,
			90,
			pick(rng, { rgb(120, 90, 70), rgb(70, 90, 110), rgb(150, 70, 60) }),
			math.min(10, D - 8)
		)
		F.table(r, W / 4, D / 4, 0, 6, 4, WOOD)
		F.chair(r, W / 4 - 2, D / 4 - 3.5, 0, WOOD)
		F.chair(r, W / 4 + 2, D / 4 + 3.5, 180, WOOD)
		-- a bed in the corner
		r:box(W / 2 - 5, 0, -D / 2 + 6, 7, 2, 10, rgb(240, 240, 235), M.Fabric)
		r:box(W / 2 - 5, 2, -D / 2 + 2.2, 7, 0.8, 2, WHITE, M.Fabric)
		r:box(W / 2 - 5, 0, -D / 2 + 0.9, 7.4, 4.5, 0.6, DARK_WOOD, M.Wood)
		F.tv(r, -W / 2 + T + 0.2, 4, D / 4, 90, 5, 3)
	end
end

-- Farm ----------------------------------------------------------------------------------------

function S.barn(b, rng: Random)
	local W, D, H = 46, 64, 22
	local red = pick(rng, { rgb(160, 40, 36), rgb(140, 36, 34), rgb(120, 90, 70) })
	b:box(0, -2, 0, W + 1, 2.4, D + 1, CONCRETE, M.Concrete)
	local f = b:at(0, 0.4, 0)
	f:box(0, 0, 0, W, 0.3, D, rgb(150, 120, 80), M.WoodPlanks)
	local i = f:at(0, 0.3, 0)
	local door = { { from = W / 2 - 9, to = W / 2 + 9, bottom = 0, top = 16 } }
	i:wall(-W / 2, -D / 2 + 0.5, W / 2, -D / 2 + 0.5, H, 1, red, M.WoodPlanks, door)
	i:wall(-W / 2, D / 2 - 0.5, W / 2, D / 2 - 0.5, H, 1, red, M.WoodPlanks, door)
	i:wall(-W / 2 + 0.5, -D / 2 + 1, -W / 2 + 0.5, D / 2 - 1, H, 1, red, M.WoodPlanks, nil)
	i:wall(W / 2 - 0.5, -D / 2 + 1, W / 2 - 0.5, D / 2 - 1, H, 1, red, M.WoodPlanks, nil)
	-- white trim round the doors and a hay-loft door
	for _, z in { -D / 2 - 0.1, D / 2 + 0.1 } do
		i:box(-9.4, 0, z, 0.8, 16.8, 0.4, WHITE, M.Wood, { collide = false })
		i:box(9.4, 0, z, 0.8, 16.8, 0.4, WHITE, M.Wood, { collide = false })
		i:box(0, 16, z, 19.6, 0.8, 0.4, WHITE, M.Wood, { collide = false })
		i:box(0, 18, z, 6, 4, 0.4, WHITE, M.Wood, { collide = false })
	end
	-- a tall two-slope roof (ridge along Z, so the big doors are on the gable ends)
	local rb = i:at(0, 0, 0, 90)
	rb:box(0, H, 0, D, 0.4, W, rgb(220, 215, 205), M.Wood)
	S.gableRoof(rb, D, W, H + 0.4, 16, rgb(70, 70, 75), M.CorrodedMetal)
	-- hay inside, a loft and a tractor
	for k = 1, 6 do
		i:cyl(-W / 2 + 5, 0, -D / 2 + 6 + k * 6, 5, 6, rgb(214, 186, 110), M.Fabric)
	end
	i:box(W / 4, 12, D / 4, W / 2 - 1, 0.6, D / 2 - 1, rgb(140, 100, 70), M.WoodPlanks)
	for _, x in { 2, W / 2 - 2 } do
		i:box(x, 0, D / 4, 0.8, 12, 0.8, DARK_WOOD, M.Wood)
	end
	S.tractor(i:at(4, 0, -6, 180), rgb(50, 140, 60))
	local l = i:lamp(0, H, 0, { range = 40, brightness = 0.6 })
	l.Name = "BarnLight"
end

function S.tractor(b, color: Color3)
	b:box(0, 2.5, 0, 5, 4, 9, color, M.SmoothPlastic)
	b:box(0, 6.5, 1.5, 4.4, 4.5, 4, color, M.SmoothPlastic, { transparency = 0 })
	b:box(0, 11, 1.5, 5, 0.4, 4.6, color, M.SmoothPlastic)
	b:box(0, 7, -0.6, 4, 3.6, 0.2, Kit.Glass, M.Glass, { transparency = 0.4 })
	b:cyl(1.4, 6.5, -3, 4, 0.6, Kit.DarkMetal, M.Metal)
	for _, x in { -3.2, 3.2 } do
		b:rod(x, 3.6, 2.5, 1.6, 7.2, Kit.Black, M.Rubber)
		b:rod(x, 2, -3.2, 1.2, 4, Kit.Black, M.Rubber)
	end
end

function S.silo(b, rng: Random, height: number?)
	local h = height or rng:NextNumber(44, 62)
	local c = pick(rng, { rgb(200, 200, 205), rgb(170, 60, 50), rgb(210, 210, 200) })
	b:cyl(0, 0, 0, h, 18, c, M.Concrete)
	b:ball(0, h, 0, 18, rgb(150, 155, 160), M.Metal)
	b:box(9.2, 0, 0, 0.4, h, 2.4, Kit.DarkMetal, M.DiamondPlate) -- ladder cage
end

function S.grainBin(b, rng: Random)
	local d = rng:NextNumber(20, 26)
	b:cyl(0, 0, 0, 16, d, rgb(200, 205, 210), M.CorrodedMetal)
	local cap = b:ball(0, 16, 0, d, rgb(185, 190, 195), M.CorrodedMetal)
	cap.Size = Vector3.new(d, 8, d)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = cap
end

-- An old metal windpump; its wheel really turns in the wind
function S.windpump(b, rng: Random)
	local h = 34
	for _, c in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
		b:rod(c[1] * 0.55, h / 2, c[2] * 0.55, h + 1, 0.5, Kit.Metal, M.Metal, { roll = 90 })
	end
	for y = 6, h - 4, 8 do
		b:box(0, y, 0, 6, 0.3, 6, Kit.Metal, M.Metal, { collide = false, transparency = 0 })
	end
	b:box(0, 0, 0, 7, 0.4, 7, CONCRETE, M.Concrete)
	local hub = b:rod(0, h + 1.5, -1, 1.5, 1.6, Kit.DarkMetal, M.Metal, { rot = 90 })
	b:box(0, h + 1, 3, 0.3, 4, 6, rgb(190, 60, 50), M.Metal) -- tail vane
	-- the wheel: loose parts welded together, spun by a motor
	local wheel = Instance.new("Model")
	wheel.Name = "Wheel"
	wheel.Parent = b.parent
	local center = hub.CFrame
	local core = Instance.new("Part")
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(1, 2.2, 2.2)
	core.CFrame = center * CFrame.new(-1.2, 0, 0)
	core.Color = Kit.DarkMetal
	core.Material = M.Metal
	core.CanCollide = false
	core.Parent = wheel
	for k = 0, 13 do
		local blade = Instance.new("Part")
		blade.Size = Vector3.new(0.15, 6, 1.4)
		blade.CFrame = core.CFrame
			* CFrame.Angles(math.rad(k * 360 / 14), 0, 0)
			* CFrame.new(0, 4.2, 0)
			* CFrame.Angles(0, math.rad(20), 0)
		blade.Color = rgb(225, 225, 220)
		blade.Material = M.Metal
		blade.CanCollide = false
		blade.CastShadow = false
		blade.Massless = true
		blade.Parent = wheel
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = blade
		weld.Parent = blade
	end
	S.spin(hub, core, rng:NextNumber(1.2, 2))
end

-- Make a loose part (and everything welded to it) turn around an anchored
-- part's long axis, forever
function S.spin(anchor: BasePart, rotor: BasePart, speed: number)
	local a0 = Instance.new("Attachment")
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Parent = rotor
	a1.WorldCFrame = a0.WorldCFrame
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.MotorMaxTorque = math.huge
	hinge.MotorMaxAcceleration = 2
	hinge.AngularVelocity = speed
	hinge.Parent = anchor
	rotor.Anchored = false
	for _, p in rotor:GetConnectedParts(true) do
		if p ~= anchor then
			(p :: BasePart).Anchored = false
		end
	end
	pcall(function()
		rotor:SetNetworkOwner(nil)
	end)
end

-- Water tower with the town's name on the tank
function S.waterTower(b, name: string, color: Color3?)
	local h = 46
	local c = color or rgb(170, 200, 210)
	for _, p in { { -8, -8 }, { 8, -8 }, { -8, 8 }, { 8, 8 } } do
		b:rod(p[1] * 0.9, h / 2, p[2] * 0.9, h, 1.2, Kit.Metal, M.Metal, { roll = 90 })
	end
	b:box(0, h * 0.45, 0, 16, 0.4, 0.4, Kit.Metal, M.Metal)
	b:box(0, h * 0.45, 0, 0.4, 0.4, 16, Kit.Metal, M.Metal)
	b:cyl(0, h, 0, 16, 24, c, M.Metal)
	local roof = b:ball(0, h + 16, 0, 25, c, M.Metal)
	roof.Size = Vector3.new(25, 8, 25)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = roof
	for _, rot in { 0, 180 } do
		local s = b:at(0, 0, 0, rot)
		s:sign(
			0,
			h + 5,
			-12.3,
			18,
			6,
			string.upper(name),
			{ fg = rgb(40, 50, 70), font = Enum.Font.GothamBlack, pps = 16, maxDistance = 900 }
		)
	end
end

-- Timber country ----------------------------------------------------------------------------

local function vary(rng: Random, c: Color3): Color3
	local k = 1 + rng:NextNumber(-0.08, 0.08)
	return Color3.new(math.clamp(c.R * k, 0, 1), math.clamp(c.G * k, 0, 1), math.clamp(c.B * k, 0, 1))
end

function S.logPile(b, rng: Random, len: number, rows: number)
	for r = 0, rows - 1 do
		for k = 0, rows - r - 1 do
			local d = 3.2
			b:rod(
				0,
				1.6 + r * 2.8,
				-((rows - r - 1) * d) / 2 + k * d,
				len,
				d,
				vary(rng, rgb(130, 96, 64)),
				M.Wood,
				{ rot = 0 }
			)
		end
	end
end

function S.lumberMill(b, rng: Random, name: string)
	local W, D, H = 90, 50, 20
	b:box(0, 0, 0, W + 20, 0.4, D + 40, rgb(110, 95, 75), M.Ground)
	-- open shed: posts and a long roof
	for x = -W / 2, W / 2, 15 do
		for _, z in { -D / 2, D / 2 } do
			b:box(x, 0.4, z, 1.2, H, 1.2, DARK_WOOD, M.Wood)
		end
	end
	b:box(0, H + 0.4, 0, W + 4, 0.5, D + 4, rgb(120, 120, 125), M.CorrodedMetal)
	S.gableRoof(b:at(0, 0.4, 0), W + 2, D + 2, H + 0.5, 8, rgb(120, 120, 125), M.CorrodedMetal)
	-- the saw line
	b:box(0, 0.4, 0, W - 20, 3.6, 4, Kit.DarkMetal, M.Metal)
	for x = -W / 2 + 14, W / 2 - 14, 4 do
		b:rod(x, 4.3, 0, 4.2, 0.8, Kit.Metal, M.Metal, { rot = 90 })
	end
	local blade = b:cyl(-6, 3.6, 0, 0.3, 9, rgb(200, 200, 210), M.Metal, { roll = 90, collide = false })
	blade.Name = "SawBlade"
	b:box(10, 0.4, -6, 8, 6, 6, rgb(200, 160, 40), M.Metal)
	-- stacks of cut boards and piles of logs
	for k = 0, 3 do
		b:box(-W / 2 + 10 + k * 14, 0.4, D / 2 - 8, 10, 3 + (k % 2) * 2, 6, rgb(200, 160, 110), M.WoodPlanks)
	end
	S.logPile(b:at(-W / 2 - 22, 0.4, -10, 90), rng, 34, 4)
	S.logPile(b:at(-W / 2 - 22, 0.4, 16, 90), rng, 34, 3)
	S.logPile(b:at(W / 2 + 22, 0.4, 0, 90), rng, 34, 4)
	-- smokestack and sign
	b:cyl(W / 2 - 6, 0.4, D / 2 + 8, 40, 5, rgb(120, 80, 60), M.Brick)
	b:sign(
		0,
		H - 4,
		-D / 2 - 2.6,
		40,
		5,
		string.upper(name),
		{ bg = DARK_WOOD, fg = rgb(250, 230, 190), font = Enum.Font.Merriweather, pps = 14, maxDistance = 500 }
	)
	local lamp = b:lamp(0, H, 0, { range = 60, brightness = 0.6, sx = 8 })
	lamp.Name = "MillLight"
end

function S.church(b, rng: Random, name: string)
	local W, D = 34, 56
	S.house(
		b,
		rng,
		W,
		D,
		{ height = 18, wall = WHITE, roof = rgb(70, 70, 80), porch = false, chimney = false, furnish = false, rise = 14 }
	)
	-- pews and an altar
	local i = b:at(0, 0.7, 0)
	for k = 0, 5 do
		F.bench(i, -7, -D / 2 + 12 + k * 6, 180, 10, DARK_WOOD)
		F.bench(i, 7, -D / 2 + 12 + k * 6, 180, 10, DARK_WOOD)
	end
	i:box(0, 0, D / 2 - 6, 10, 3.5, 4, rgb(230, 225, 210), M.Marble)
	-- the steeple, at the back
	local t = b:at(0, 0.4, D / 2 + 5)
	t:box(0, 0, 0, 10, 34, 10, WHITE, M.WoodPlanks)
	t:box(0, 24, -5.1, 4, 6, 0.2, rgb(40, 40, 45), M.SmoothPlastic, { collide = false })
	local spire = t:wedge(0, 34, -2.5, 10, 18, 5, rgb(70, 70, 80), M.Slate)
	t:wedge(0, 34, 2.5, 10, 18, 5, rgb(70, 70, 80), M.Slate, { rot = 180 })
	t:box(0, 52, 0, 0.6, 6, 0.6, Kit.Gold, M.Metal)
	t:box(0, 55, 0, 3, 0.6, 0.6, Kit.Gold, M.Metal)
	local _ = spire
	S.postSign(b, -W / 2 - 4, -D / 2 - 14, 0, name)
end

-- Ski chalet: a steep A-frame (solid, with big front windows)
function S.chalet(b, rng: Random, W: number?, D: number?)
	local w, d = W or 30, D or 36
	local h = w * 0.95
	b:box(0, -2, 0, w + 2, 2.6, d + 2, rgb(120, 115, 110), M.Cobblestone)
	local wood = pick(rng, { rgb(120, 80, 50), rgb(100, 66, 44), rgb(140, 96, 60) })
	-- the two roof slopes come right down to the ground (ridge along Z)
	local r = b:at(0, 0.6, 0, 90)
	S.gableRoof(r, d, w, 0, h, rgb(70, 60, 55), M.Slate)
	-- glass gable at the front, with a warm light behind
	local g = b:at(0, 0.6, -d / 2 - 0.2, 90)
	g:wedge(
		0,
		0,
		-w / 4 + 0.6,
		0.3,
		h - 3,
		w / 2 - 2,
		rgb(255, 214, 150),
		M.Glass,
		{ collide = false, transparency = 0.15 }
	)
	g:wedge(
		0,
		0,
		w / 4 - 0.6,
		0.3,
		h - 3,
		w / 2 - 2,
		rgb(255, 214, 150),
		M.Glass,
		{ collide = false, transparency = 0.15, rot = 180 }
	)
	b:box(0, 0.6, -d / 2 - 0.3, 0.6, h - 3, 0.6, DARK_WOOD, M.Wood, { collide = false })
	-- a balcony
	b:box(0, 10, -d / 2 - 3, w * 0.6, 0.6, 6, wood, M.WoodPlanks)
	b:box(0, 10.6, -d / 2 - 5.8, w * 0.6, 3, 0.4, wood, M.Wood)
	b:box(-3, 0.6, -d / 2 - 0.4, 4, 7.5, 0.3, DARK_WOOD, M.Wood)
	local glow = b:box(0, 3, -d / 2 + 2, 2, 2, 2, Kit.WarmLight, M.Neon, { collide = false, transparency = 1 })
	Kit.pointLight(glow, 24, 1, Kit.WarmLight)
end

-- Radio mast with a blinking red light at the top
function S.radioMast(b, height: number)
	b:box(0, 0, 0, 8, 1, 8, CONCRETE, M.Concrete)
	for _, c in { { -1.2, -1.2 }, { 1.2, -1.2 }, { 0, 1.2 } } do
		b:cyl(c[1], 1, c[2], height, 0.6, rgb(220, 60, 50), M.Metal)
	end
	for y = 10, height, 20 do
		b:box(0, y, 0, 3, 0.4, 3, WHITE, M.Metal, { collide = false })
	end
	local beacon = b:ball(0, height + 2, 0, 2, rgb(255, 40, 40), M.Neon, { collide = false })
	beacon.Name = "Beacon"
	Kit.pointLight(beacon, 30, 1.2, rgb(255, 40, 40))
	-- guy wires
	for k = 0, 2 do
		local a = math.rad(k * 120)
		local foot = Vector3.new(math.cos(a) * height * 0.45, 0, math.sin(a) * height * 0.45)
		local top = Vector3.new(0, height * 0.8, 0)
		local mid = (foot + top) / 2
		local len = (top - foot).Magnitude
		local cf = b.cf * CFrame.lookAt(mid, top)
		local wire = Instance.new("Part")
		wire.Anchored = true
		wire.CanCollide = false
		wire.CanQuery = false
		wire.CastShadow = false
		wire.Size = Vector3.new(0.15, 0.15, len)
		wire.CFrame = cf
		wire.Color = rgb(60, 60, 60)
		wire.Parent = b.parent
	end
end

function S.fireLookout(b)
	local h = 40
	for _, p in { { -5, -5 }, { 5, -5 }, { -5, 5 }, { 5, 5 } } do
		b:box(p[1], 0, p[2], 1, h, 1, DARK_WOOD, M.Wood)
	end
	for y = 8, h - 6, 8 do
		b:box(0, y, -5, 10, 0.6, 0.6, DARK_WOOD, M.Wood)
		b:box(0, y, 5, 10, 0.6, 0.6, DARK_WOOD, M.Wood)
	end
	b:box(0, h, 0, 16, 1, 16, WOOD, M.WoodPlanks)
	local cab = b:at(0, h + 1, 0)
	cab:wall(-6, -6, 6, -6, 9, 0.6, WOOD, M.WoodPlanks, { { from = 1, to = 11, bottom = 3, top = 8, glass = true } })
	cab:wall(-6, 6, 6, 6, 9, 0.6, WOOD, M.WoodPlanks, { { from = 1, to = 11, bottom = 3, top = 8, glass = true } })
	cab:wall(-6, -6, -6, 6, 9, 0.6, WOOD, M.WoodPlanks, { { from = 1, to = 11, bottom = 3, top = 8, glass = true } })
	cab:wall(6, -6, 6, 6, 9, 0.6, WOOD, M.WoodPlanks, { { from = 1, to = 11, bottom = 3, top = 8, glass = true } })
	S.gableRoof(cab, 14, 14, 9, 4, rgb(80, 60, 50), M.Slate)
	-- a long ladder up one side
	local truss = Instance.new("TrussPart")
	truss.Anchored = true
	truss.Size = Vector3.new(2, h + 2, 2)
	truss.CFrame = b.cf * CFrame.new(0, (h + 2) / 2, -8.6)
	truss.Color = DARK_WOOD
	truss.Parent = b.parent
end

-- Desert -------------------------------------------------------------------------------------

function S.motel(b, rng: Random, name: string)
	local rooms = 8
	local roomW, D, H = 14, 22, 11
	local W = rooms * roomW
	local wall = pick(rng, { rgb(240, 220, 190), rgb(230, 200, 160), rgb(220, 230, 225) })
	local trim = pick(rng, { rgb(40, 140, 150), rgb(200, 80, 60), rgb(90, 130, 60) })
	b:box(0, -2, 0, W + 2, 2.4, D + 12, CONCRETE, M.Concrete)
	local i = b:at(0, 0.4, 0)
	i:box(0, 0, 0, W, H, D, wall, M.Plaster)
	i:box(0, H, -3, W + 2, 0.8, D + 8, trim, M.SmoothPlastic)
	for k = 0, rooms - 1 do
		local x = -W / 2 + roomW / 2 + k * roomW
		i:box(x - 3, 0, -D / 2 - 0.1, 3.6, 8, 0.3, trim, M.Wood, { collide = false })
		i:sign(x - 3, 6.2, -D / 2 - 0.3, 1.6, 1, tostring(101 + k), { bg = Kit.White, fg = Kit.Black })
		i:box(x + 3, 3.5, -D / 2 - 0.1, 5, 4, 0.2, rgb(60, 80, 100), M.Glass, { collide = false })
		local lamp = i:box(x, 8.6, -D / 2 - 0.3, 0.8, 0.8, 0.4, Kit.WarmLight, M.Neon, { collide = false })
		if k % 2 == 0 then
			Kit.pointLight(lamp, 14, 0.8)
		end
		F.chair(i, x + 3, -D / 2 - 3, 180, rgb(240, 240, 240))
	end
	-- the walkway roof posts
	for k = 0, rooms do
		i:box(-W / 2 + k * roomW, 0, -D / 2 - 6.5, 0.6, H, 0.6, WHITE, M.Wood)
	end
	-- office with a door that opens
	local office = b:at(W / 2 + 12, 0, -2)
	S.house(
		office,
		rng,
		18,
		18,
		{ wall = wall, roof = trim, porch = false, furnish = false, chimney = false, height = 11, rise = 5 }
	)
	F.counter(office:at(0, 0.7, 0), 0, 3, 0, 8, trim, WHITE)
	-- the big neon sign on a pole
	local s = b:at(-W / 2 - 14, 0, -D / 2 - 18)
	s:cyl(0, 0, 0, 26, 1.4, Kit.DarkMetal, M.Metal)
	s:box(0, 22, 0, 16, 7, 1.2, trim, M.SmoothPlastic)
	s:sign(
		0,
		22.5,
		-0.7,
		15,
		6,
		string.upper(name),
		{ bg = trim, fg = rgb(255, 240, 200), glow = true, font = Enum.Font.Bangers, pps = 20, maxDistance = 900 }
	)
	s:sign(
		0,
		22.5,
		0.7,
		15,
		6,
		string.upper(name),
		{
			bg = trim,
			fg = rgb(255, 240, 200),
			glow = true,
			font = Enum.Font.Bangers,
			pps = 20,
			maxDistance = 900,
			rot = 180,
		}
	)
	local vacancy = s:sign(
		0,
		17.5,
		-0.4,
		10,
		3,
		"VACANCY",
		{ bg = Kit.Black, fg = rgb(255, 70, 90), glow = true, font = Enum.Font.Bangers }
	)
	Kit.pointLight(vacancy, 20, 1, rgb(255, 70, 90))
	-- a small pool out front
	local p = b:at(0, 0, -D / 2 - 26)
	p:box(0, 0, 0, 30, 0.8, 16, rgb(220, 220, 215), M.Concrete)
	p:box(0, 0.5, 0, 26, 0.4, 12, rgb(60, 170, 220), M.Glass, { transparency = 0.25, collide = false })
	for _, x in { -10, -4, 4, 10 } do
		F.lounger(p, x, 10, 180, rgb(250, 250, 250))
	end
	fence(p, -16, -9, 16, -9)
	fence(p, -16, -9, -16, 9)
	fence(p, 16, -9, 16, 9)
end

local WRECK_COLORS = { rgb(140, 80, 50), rgb(110, 110, 100), rgb(90, 70, 60), rgb(130, 120, 90), rgb(80, 90, 100) }

function S.junkyard(b, rng: Random)
	local W, D = 90, 70
	fence(b, -W / 2, -D / 2, W / 2, -D / 2, rgb(120, 110, 100))
	fence(b, -W / 2, D / 2, W / 2, D / 2, rgb(120, 110, 100))
	fence(b, -W / 2, -D / 2, -W / 2, D / 2, rgb(120, 110, 100))
	fence(b, W / 2, -D / 2, W / 2, D / 2, rgb(120, 110, 100))
	for k = 0, 9 do
		local x = -W / 2 + 10 + (k % 5) * 17
		local z = -D / 4 + math.floor(k / 5) * 26
		local stack = rng:NextInteger(1, 3)
		for s = 0, stack - 1 do
			local car = b:at(x, s * 4.6, z, rng:NextNumber(-12, 12))
			car:box(0, 0, 0, 7, 4.4, 15, pick(rng, WRECK_COLORS), M.CorrodedMetal)
			car:box(0, 4.4, 1, 6, 0.2, 7, rgb(60, 60, 60), M.Metal, { collide = false })
		end
	end
	-- a crane
	local c = b:at(W / 2 - 14, 0, D / 2 - 14)
	c:box(0, 0, 0, 8, 4, 12, rgb(220, 170, 40), M.Metal)
	c:box(0, 4, 2, 6, 6, 6, rgb(220, 170, 40), M.Metal)
	c:rod(0, 16, -8, 26, 1.4, rgb(220, 170, 40), M.Metal, { rot = 90, tilt = -35 })
	S.postSign(b, -W / 2 + 8, -D / 2 - 3, 0, "SALVAGE", rgb(80, 60, 40))
end

-- Coast and bayou ------------------------------------------------------------------------

function S.stiltHouse(b, rng: Random, water: number)
	-- stands on posts, its floor 7 studs above the water
	local W, D = 22, 20
	local floorY = 7
	for _, p in
		{
			{ -W / 2 + 1, -D / 2 + 1 },
			{ W / 2 - 1, -D / 2 + 1 },
			{ -W / 2 + 1, D / 2 - 1 },
			{ W / 2 - 1, D / 2 - 1 },
			{ 0, 0 },
		}
	do
		b:box(p[1], -water - 6, p[2], 1.4, floorY + water + 6, 1.4, DARK_WOOD, M.Wood)
	end
	b:box(0, floorY - 0.6, -D / 2 - 5, W, 0.6, 10, rgb(130, 100, 70), M.WoodPlanks) -- deck
	b:box(-W / 2 + 2, floorY, -D / 2 - 9.6, W - 4, 3, 0.4, DARK_WOOD, M.Wood)
	local h = b:at(0, floorY - 2.4, 0)
	S.house(h, rng, W, D, {
		wall = pick(rng, { rgb(150, 130, 100), rgb(120, 130, 110), rgb(160, 150, 130) }),
		roof = rgb(110, 110, 105),
		roofMaterial = M.CorrodedMetal,
		porch = false,
		height = 10,
		rise = 5,
	})
	-- steps down to a little dock
	b:box(W / 2 + 4, 0, -D / 2 - 8, 6, 0.5, 14, rgb(130, 100, 70), M.WoodPlanks)
	for k = 0, 3 do
		b:box(W / 2 + 1, k * 1.7, -D / 2 - 6 + k * 0.01, 4, 0.5, 3, rgb(130, 100, 70), M.WoodPlanks)
	end
	S.lampPost(b, W / 2 + 6, -D / 2 - 14, 8, rgb(255, 200, 120))
end

function S.dock(b, length: number, width: number?, water: number?)
	local w = width or 8
	local depth = (water or 4) + 6
	b:box(0, 0.8, -length / 2, w, 0.5, length, rgb(130, 100, 70), M.WoodPlanks)
	for z = 0, length, 10 do
		for _, x in { -w / 2 + 0.6, w / 2 - 0.6 } do
			b:cyl(x, -depth, -z, depth + 2, 1, DARK_WOOD, M.Wood)
		end
	end
end

function S.airboat(b, color: Color3)
	b:box(0, 0, 0, 7, 1.6, 16, color, M.SmoothPlastic)
	b:wedge(0, 0, -9, 7, 1.6, 2, color, M.SmoothPlastic, { rot = 180 })
	b:box(0, 1.6, 0, 1.6, 3, 1.6, Kit.DarkMetal, M.Metal)
	b:box(0, 4.6, 0, 2, 0.6, 2, Kit.Black, M.Fabric)
	b:box(0, 1.6, 5, 8, 8, 0.4, Kit.Metal, M.Metal, { transparency = 0.6, collide = false })
	b:rod(0, 5.6, 4.6, 0.3, 7.4, Kit.DarkMetal, M.Metal, { rot = 90, collide = false })
end

function S.lifeguardTower(b, color: Color3?)
	local c = color or rgb(240, 200, 60)
	for _, p in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do
		b:box(p[1], 0, p[2], 0.8, 8, 0.8, WHITE, M.Wood)
	end
	b:box(0, 8, 0, 9, 0.6, 9, WHITE, M.WoodPlanks)
	b:box(0, 8.6, 0, 7, 7, 7, c, M.WoodPlanks)
	b:box(0, 11, -3.6, 5, 3, 0.2, rgb(60, 80, 100), M.Glass, { collide = false })
	b:wedge(0, 15.6, -2, 8, 2, 4, rgb(220, 60, 50), M.WoodPlanks)
	b:wedge(0, 15.6, 2, 8, 2, 4, rgb(220, 60, 50), M.WoodPlanks, { rot = 180 })
	b:wedge(0, 0, -7, 3, 8, 6, WHITE, M.WoodPlanks, { rot = 0 }) -- ramp
	b:box(5, 9, 0, 0.3, 6, 0.3, WHITE, M.Metal)
	b:box(5.6, 13.5, 0, 1, 1.4, 0.1, rgb(220, 60, 50), M.Fabric, { collide = false })
end

function S.umbrella(b, rng: Random)
	local c =
		pick(rng, { rgb(230, 70, 60), rgb(250, 200, 50), rgb(60, 140, 220), rgb(250, 250, 250), rgb(60, 180, 120) })
	b:cyl(0, 0, 0, 8, 0.3, WHITE, M.Metal, { collide = false })
	local top = b:ball(0, 7.6, 0, 9, c, M.Fabric, { collide = false })
	top.Size = Vector3.new(9, 2, 9)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = top
	b:box(
		2.4,
		0,
		0,
		3,
		0.1,
		6,
		pick(rng, { rgb(250, 120, 160), rgb(100, 200, 230), rgb(250, 230, 120) }),
		M.Fabric,
		{ collide = false }
	)
end

function S.beachHut(b, rng: Random, label: string?)
	local c = pick(
		rng,
		{ rgb(250, 140, 120), rgb(120, 200, 220), rgb(250, 220, 120), rgb(160, 220, 160), rgb(220, 160, 230) }
	)
	b:box(0, 0, 0, 12, 0.6, 12, rgb(200, 170, 120), M.WoodPlanks)
	local i = b:at(0, 0.6, 0)
	i:wall(-6, 5.6, 6, 5.6, 9, 0.6, c, M.WoodPlanks)
	i:wall(-5.7, -5, -5.7, 5.3, 9, 0.6, c, M.WoodPlanks)
	i:wall(5.7, -5, 5.7, 5.3, 9, 0.6, c, M.WoodPlanks)
	i:box(0, 0, -5, 11, 3.8, 1.6, WHITE, M.WoodPlanks) -- counter
	S.gableRoof(i, 12, 12, 9, 3.5, WHITE, M.WoodPlanks)
	if label then
		i:sign(0, 9.2, -6.9, 10, 2.2, label, { bg = WHITE, fg = rgb(30, 90, 120), font = Enum.Font.FredokaOne })
	end
end

-- A boardwalk along the beach: planks on short posts, rails and lamps
function S.boardwalk(b, length: number, width: number)
	b:box(0, 1.4, 0, width, 0.6, length, rgb(170, 130, 90), M.WoodPlanks)
	for z = -length / 2, length / 2, 12 do
		for _, x in { -width / 2 + 0.5, width / 2 - 0.5 } do
			b:box(x, -3, z, 0.8, 4.4, 0.8, DARK_WOOD, M.Wood)
		end
	end
	b:box(width / 2 - 0.3, 2, 0, 0.3, 3.2, length, WHITE, M.Wood, { transparency = 0 })
	for z = -length / 2 + 20, length / 2 - 20, 40 do
		S.lampPost(b:at(width / 2 - 1.5, 2, 0), 0, z, 12)
	end
	for z = -length / 2 + 30, length / 2 - 30, 60 do
		F.bench(b:at(0, 2, 0), width / 2 - 3.5, z, 90, 7)
	end
end

-- A big wheel that slowly turns
function S.bigWheel(b, rng: Random)
	local R = 34
	local axleY = R + 8
	-- A-frame legs
	for _, z in { -5, 5 } do
		for _, x in { -1, 1 } do
			local foot = Vector3.new(x * 18, 0, z)
			local top = Vector3.new(0, axleY, z)
			local mid = (foot + top) / 2
			local leg = Instance.new("Part")
			leg.Anchored = true
			leg.Size = Vector3.new(1.6, 1.6, (top - foot).Magnitude)
			leg.CFrame = b.cf * CFrame.lookAt(mid, top)
			leg.Color = WHITE
			leg.Material = M.Metal
			leg.Parent = b.parent
		end
	end
	local axle = b:rod(0, axleY, 0, 14, 2.4, Kit.Metal, M.Metal, { rot = 90 })
	axle.Name = "Axle"
	local wheel = Instance.new("Model")
	wheel.Name = "BigWheel"
	wheel.Parent = b.parent
	local hubCF = axle.CFrame
	local hub = Instance.new("Part")
	hub.Shape = Enum.PartType.Cylinder
	hub.Size = Vector3.new(4, 5, 5)
	hub.CFrame = hubCF
	hub.Color = WHITE
	hub.Material = M.Metal
	hub.CanCollide = false
	hub.Parent = wheel
	local function piece(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material, glow: boolean?)
		local p = Instance.new("Part")
		p.Size = size
		p.CFrame = cf
		p.Color = color
		p.Material = material
		p.CanCollide = false
		p.Massless = true
		p.CastShadow = false
		p.Parent = wheel
		local w = Instance.new("WeldConstraint")
		w.Part0 = hub
		w.Part1 = p
		w.Parent = p
		if glow then
			p.Material = M.Neon
		end
		return p
	end
	local SPOKES = 12
	local colors = { rgb(240, 80, 80), rgb(250, 200, 60), rgb(80, 180, 240), rgb(120, 220, 120) }
	for k = 0, SPOKES - 1 do
		local a = k * 2 * math.pi / SPOKES
		-- the axle points along the builder's Z, so the wheel turns in the X-Y plane
		local spin = hubCF * CFrame.Angles(a, 0, 0)
		for _, side in { -2, 2 } do
			piece(Vector3.new(0.6, R, 0.6), spin * CFrame.new(side, R / 2, 0), WHITE, M.Metal)
		end
		-- rim, with lights along it
		local chord = 2 * R * math.sin(math.pi / SPOKES)
		for _, side in { -2, 2 } do
			piece(
				Vector3.new(0.6, 0.6, chord + 0.4),
				hubCF * CFrame.Angles(a + math.pi / SPOKES, 0, 0) * CFrame.new(side, R * math.cos(math.pi / SPOKES), 0),
				WHITE,
				M.Metal
			)
		end
		piece(
			Vector3.new(0.4, 0.5, chord),
			hubCF * CFrame.Angles(a + math.pi / SPOKES, 0, 0) * CFrame.new(2.4, R * math.cos(math.pi / SPOKES) + 0.5, 0),
			colors[k % 4 + 1],
			M.Neon,
			true
		)
		-- a gondola at the end of each spoke
		local car = piece(
			Vector3.new(5, 4.5, 5),
			spin * CFrame.new(0, R, 0) * CFrame.new(0, -3, 0),
			colors[k % 4 + 1],
			M.SmoothPlastic
		)
		car.CastShadow = true
	end
	local glow = Instance.new("PointLight")
	glow.Range = 50
	glow.Brightness = 1
	glow.Color = rgb(255, 200, 150)
	glow.Parent = hub
	S.spin(axle, hub, 0.12)
	local _ = rng
end

function S.pier(b, rng: Random, length: number)
	local W = 28
	-- deck on posts out over the water (local -Z points out to sea)
	b:box(0, 5, -length / 2, W, 1, length, rgb(160, 120, 80), M.WoodPlanks)
	for z = 6, length, 14 do
		for _, x in { -W / 2 + 1, W / 2 - 1, 0 } do
			b:cyl(x, -40, -z, 45, 1.6, DARK_WOOD, M.Wood)
		end
	end
	for _, x in { -W / 2 + 0.3, W / 2 - 0.3 } do
		b:box(x, 6, -length / 2, 0.4, 3.4, length, WHITE, M.Wood)
	end
	for z = 30, length - 20, 40 do
		S.lampPost(b:at(0, 6, 0), -W / 2 + 2, -z, 12)
		S.lampPost(b:at(0, 6, 0), W / 2 - 2, -z, 12)
		F.bench(b:at(0, 6, 0), W / 2 - 4, -z - 10, 90, 7)
	end
	-- a wide platform at the end with the wheel, food stands and a bait stall
	local endB = b:at(0, 6, -length - 30)
	endB:box(0, -1, 0, 120, 1, 60, rgb(160, 120, 80), M.WoodPlanks)
	for x = -54, 54, 18 do
		for z = -24, 24, 16 do
			endB:cyl(x, -47, z, 46, 1.6, DARK_WOOD, M.Wood)
		end
	end
	S.bigWheel(endB:at(-24, 0, 0), rng)
	S.beachHut(endB:at(26, 0, -14, 180), rng, "TACOS")
	S.beachHut(endB:at(42, 0, -14, 180), rng, "ICE CREAM")
	S.beachHut(endB:at(34, 0, 16, 0), rng, "BAIT")
	for _, x in { -60, 60 } do
		endB:box(x, 0, 0, 0.4, 3.4, 60, WHITE, M.Wood)
	end
	endB:box(0, 0, 30, 120, 3.4, 0.4, WHITE, M.Wood)
end

function S.lighthouse(b, rng: Random)
	local H = 70
	b:cyl(0, 0, 0, 3, 30, rgb(160, 155, 150), M.Cobblestone)
	local bands = 7
	for k = 0, bands - 1 do
		local d = 18 - k * 1.3
		b:cyl(
			0,
			3 + k * (H / bands),
			0,
			H / bands + 0.05,
			d,
			if k % 2 == 0 then WHITE else rgb(200, 40, 40),
			M.SmoothPlastic
		)
	end
	local top = 3 + H
	b:cyl(0, top, 0, 1, 16, Kit.DarkMetal, M.Metal) -- gallery
	b:cyl(0, top + 1, 0, 3, 16.2, Kit.DarkMetal, M.Metal, { transparency = 0.7, collide = false })
	b:cyl(0, top + 1, 0, 9, 9, rgb(255, 240, 200), M.Glass, { transparency = 0.4 })
	local ball = b:ball(0, top + 12, 0, 9.5, rgb(200, 40, 40), M.Metal)
	ball.Size = Vector3.new(9.5, 6, 9.5)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = ball
	-- the lamp: a turning beam
	local anchor = b:box(0, top + 1, 0, 1, 1, 1, Kit.DarkMetal, M.Metal, { collide = false, transparency = 1 })
	local lamp = Instance.new("Part")
	lamp.Size = Vector3.new(2.4, 2.4, 2.4)
	lamp.CFrame = anchor.CFrame * CFrame.new(0, 4, 0)
	lamp.Material = M.Neon
	lamp.Color = rgb(255, 245, 210)
	lamp.CanCollide = false
	lamp.Parent = b.parent
	local beam = Instance.new("SpotLight")
	beam.Range = 60
	beam.Angle = 25
	beam.Brightness = 6
	beam.Face = Enum.NormalId.Front
	beam.Color = rgb(255, 245, 210)
	beam.Parent = lamp
	local beam2 = beam:Clone()
	beam2.Face = Enum.NormalId.Back
	beam2.Parent = lamp
	-- turn around the upright axis: the anchor's Y axis
	local a0 = Instance.new("Attachment")
	a0.CFrame = CFrame.Angles(0, 0, math.rad(90))
	a0.Parent = anchor
	local a1 = Instance.new("Attachment")
	a1.Parent = lamp
	a1.WorldCFrame = a0.WorldCFrame
	local hinge = Instance.new("HingeConstraint")
	hinge.Attachment0 = a0
	hinge.Attachment1 = a1
	hinge.ActuatorType = Enum.ActuatorType.Motor
	hinge.MotorMaxTorque = math.huge
	hinge.AngularVelocity = 0.8
	hinge.Parent = anchor
	pcall(function()
		lamp:SetNetworkOwner(nil)
	end)
	-- keeper's cottage
	S.house(b:at(26, 0, 14, -90), rng, 20, 18, { wall = WHITE, roof = rgb(200, 40, 40), porch = true })
end

function S.observatory(b, rng: Random)
	b:box(0, 0, 0, 80, 0.4, 70, rgb(80, 80, 85), M.Asphalt)
	local drum = b:at(0, 0.4, 6)
	drum:cyl(0, 0, 0, 22, 40, rgb(235, 235, 230), M.Concrete)
	local dome = drum:ball(0, 22, 0, 40, rgb(220, 222, 228), M.Metal)
	dome.Name = "Dome"
	-- telescope peeking out of the slit
	drum:rod(0, 32, -8, 22, 5, WHITE, M.Metal, { rot = 90, tilt = 35 })
	-- the door and a sign
	drum:box(0, 0, -20.2, 6, 9, 1, rgb(60, 60, 70), M.Metal)
	S.postSign(b, -20, -30, 0, "GREYSPINE OBSERVATORY", rgb(30, 40, 70))
	-- satellite dishes
	for k, x in { -30, 30 } do
		local d = b:at(x, 0.4, -18)
		d:cyl(0, 0, 0, 6, 1.4, Kit.Metal, M.Metal)
		local dish = d:ball(0, 9, 0, 14, WHITE, M.SmoothPlastic)
		dish.Size = Vector3.new(14, 3, 14)
		dish.CFrame = dish.CFrame * CFrame.Angles(math.rad(-40), math.rad(k * 30), 0)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = dish
	end
	S.radioMast(b:at(34, 0.4, 24), 60)
	for x = -24, 24, 8 do
		b:box(x, 0.4, -30, 0.3, 0.05, 14, WHITE, M.SmoothPlastic, { collide = false })
	end
	local _ = rng
end

-- Desert spots ----------------------------------------------------------------------------

function S.headframe(b)
	local h = 46
	local steel = rgb(130, 70, 50)
	for _, p in { { -6, -6 }, { 6, -6 }, { -4, 6 }, { 4, 6 } } do
		b:box(p[1], 0, p[2], 1.4, h, 1.4, steel, M.CorrodedMetal)
	end
	for y = 10, h - 4, 10 do
		b:box(0, y, -6, 13, 0.8, 0.8, steel, M.CorrodedMetal)
		b:box(0, y, 6, 9, 0.8, 0.8, steel, M.CorrodedMetal)
	end
	b:rod(0, h + 3, 0, 1.4, 12, Kit.DarkMetal, M.Metal, { rot = 0 })
	b:rod(0, h + 3, 0, 1.6, 2, steel, M.Metal, { rot = 90 })
	b:box(0, 0, 0, 10, 2, 10, CONCRETE, M.Concrete)
	b:box(0, 2, 0, 8, 0.1, 8, Kit.Black, M.SmoothPlastic)
end

function S.mineEntrance(b)
	-- timber frame and a dark tunnel into the hillside (local +Z goes in)
	for _, x in { -7, 7 } do
		b:box(x, 0, 0, 2, 14, 2, DARK_WOOD, M.Wood)
	end
	b:box(0, 14, 0, 18, 2.4, 2.4, DARK_WOOD, M.Wood)
	b:box(0, 0, 18, 12, 13, 34, rgb(16, 14, 12), M.SmoothPlastic, { collide = false })
	b:sign(
		0,
		16.6,
		-1.4,
		14,
		3,
		"RED MESA MINE  -  KEEP OUT",
		{ bg = DARK_WOOD, fg = rgb(250, 210, 120), font = Enum.Font.Merriweather }
	)
	-- rails and a cart
	for _, x in { -2.2, 2.2 } do
		b:box(x, 0, -10, 0.4, 0.5, 40, Kit.Metal, M.Metal)
	end
	for z = -28, 8, 4 do
		b:box(0, 0, z, 7, 0.3, 1, DARK_WOOD, M.Wood)
	end
	local cart = b:at(0, 0.5, -16)
	cart:box(0, 1, 0, 5, 3.6, 7, RUST, M.CorrodedMetal)
	for _, x in { -2.2, 2.2 } do
		for _, z in { -2.2, 2.2 } do
			cart:rod(x, 1, z, 0.5, 1.6, Kit.DarkMetal, M.Metal)
		end
	end
	local lamp = b:box(-6, 10, -1.4, 1, 1.4, 1, rgb(255, 190, 110), M.Neon, { collide = false })
	Kit.pointLight(lamp, 24, 1.2, rgb(255, 190, 110))
end

function S.hangar(b, name: string)
	local W, D, H = 70, 80, 16
	b:box(0, 0, 0, W + 4, 0.4, D + 4, CONCRETE, M.Concrete)
	local i = b:at(0, 0.4, 0)
	i:wall(-W / 2 + 0.5, -D / 2, -W / 2 + 0.5, D / 2, H, 1, rgb(190, 195, 200), M.CorrodedMetal)
	i:wall(W / 2 - 0.5, -D / 2, W / 2 - 0.5, D / 2, H, 1, rgb(190, 195, 200), M.CorrodedMetal)
	i:wall(-W / 2, D / 2 - 0.5, W / 2, D / 2 - 0.5, H, 1, rgb(190, 195, 200), M.CorrodedMetal)
	-- the front is open; a low roof with its ridge running front to back
	i:box(0, H, -D / 2 + 0.5, W, 2, 1, rgb(190, 195, 200), M.CorrodedMetal)
	S.gableRoof(i:at(0, 0, 0, 90), D, W, H, 9, rgb(170, 175, 180), M.CorrodedMetal)
	i:sign(
		0,
		H - 5,
		-D / 2 - 0.3,
		40,
		4,
		string.upper(name),
		{ fg = rgb(30, 40, 60), font = Enum.Font.GothamBlack, pps = 14, maxDistance = 700 }
	)
	local l = i:lamp(0, H, 0, { range = 60, brightness = 0.8, sx = 10 })
	l.Name = "HangarLight"
	S.plane(i:at(0, 0, 6, 180), rgb(240, 240, 240), rgb(200, 50, 40))
end

-- A small propeller plane (just for show)
function S.plane(b, body: Color3, stripe: Color3)
	b:rod(0, 5, 0, 26, 4.6, body, M.SmoothPlastic, { rot = 90 })
	b:rod(0, 5, 0, 26.1, 1.2, stripe, M.SmoothPlastic, { rot = 90, collide = false })
	b:box(0, 6.4, -3, 36, 0.6, 6, body, M.SmoothPlastic)
	b:box(0, 5, 12, 12, 0.4, 3.6, body, M.SmoothPlastic)
	b:box(0, 5, 12, 0.4, 6, 3.6, stripe, M.SmoothPlastic)
	b:box(0, 6.4, -7, 3.6, 2, 4, Kit.Glass, M.Glass, { transparency = 0.3 })
	b:rod(0, 5, -13.4, 0.6, 1.4, Kit.DarkMetal, M.Metal, { rot = 90 })
	b:box(0, 5, -13.8, 0.4, 8, 0.6, Kit.DarkMetal, M.Metal)
	for _, x in { -4, 4 } do
		b:box(x, 0, -3, 0.4, 3, 0.4, Kit.DarkMetal, M.Metal)
		b:rod(x, 1.2, -3, 0.8, 2.4, Kit.Black, M.Rubber)
	end
	b:box(0, 0, 10, 0.4, 3, 0.4, Kit.DarkMetal, M.Metal)
end

function S.controlTower(b)
	b:cyl(0, 0, 0, 34, 10, rgb(225, 225, 220), M.Concrete)
	b:cyl(0, 34, 0, 1, 18, rgb(80, 80, 90), M.Metal)
	b:cyl(0, 35, 0, 7, 16, rgb(120, 170, 200), M.Glass, { transparency = 0.35 })
	b:cyl(0, 42, 0, 1, 18, rgb(80, 80, 90), M.Metal)
	local beacon = b:ball(0, 44.5, 0, 2, rgb(80, 220, 120), M.Neon, { collide = false })
	Kit.pointLight(beacon, 30, 1, rgb(80, 220, 120))
	b:box(0, 0, -5.2, 4, 8, 0.6, rgb(60, 60, 70), M.Metal)
end

function S.windsock(b)
	b:cyl(0, 0, 0, 18, 0.5, WHITE, M.Metal)
	for k = 0, 3 do
		b:box(
			0,
			16.6 - k * 0.12,
			-1.5 - k * 2.4,
			2.4 - k * 0.4,
			2.4 - k * 0.4,
			2.4,
			if k % 2 == 0 then rgb(250, 120, 40) else WHITE,
			M.Fabric,
			{ collide = false }
		)
	end
end

function S.solarRows(b, rows: number, length: number)
	for r = 0, rows - 1 do
		local z = -rows * 10 + r * 20
		b:box(0, 4, z, length, 0.4, 9, rgb(30, 50, 90), M.Glass, { tilt = -25, reflect = 0.2 })
		for x = -length / 2 + 4, length / 2 - 4, 24 do
			b:box(x, 0, z, 0.6, 4.2, 0.6, Kit.Metal, M.Metal)
		end
	end
end

-- Camping -----------------------------------------------------------------------------------

function S.tent(b, rng: Random)
	local c = pick(rng, { rgb(220, 120, 40), rgb(60, 120, 200), rgb(90, 160, 80), rgb(200, 60, 60) })
	local r = b:at(0, 0, 0, 90)
	r:wedge(0, 0, -2.5, 10, 6, 5, c, M.Fabric)
	r:wedge(0, 0, 2.5, 10, 6, 5, c, M.Fabric, { rot = 180 })
end

function S.campfire(b)
	for k = 0, 7 do
		local a = k * math.pi / 4
		b:ball(math.cos(a) * 2.6, 0.4, math.sin(a) * 2.6, 1.4, rgb(120, 116, 110), M.Rock)
	end
	b:rod(0, 0.6, 0, 3.6, 0.7, DARK_WOOD, M.Wood, { rot = 30 })
	b:rod(0, 0.8, 0, 3.6, 0.7, DARK_WOOD, M.Wood, { rot = -40 })
	local embers = b:box(0, 0, 0, 1.6, 0.6, 1.6, rgb(255, 120, 40), M.Neon, { collide = false })
	local fire = Instance.new("Fire")
	fire.Size = 4
	fire.Heat = 6
	fire.Parent = embers
	Kit.pointLight(embers, 26, 1.4, rgb(255, 150, 70))
end

function S.picnicTable(b)
	b:box(0, 2.6, 0, 8, 0.5, 3.6, WOOD, M.WoodPlanks)
	b:box(0, 1.4, -3, 8, 0.4, 1.4, WOOD, M.WoodPlanks)
	b:box(0, 1.4, 3, 8, 0.4, 1.4, WOOD, M.WoodPlanks)
	for _, x in { -3, 3 } do
		b:box(x, 0, 0, 0.5, 2.6, 6.6, DARK_WOOD, M.Wood)
	end
end

function S.camper(b, rng: Random)
	local c = pick(rng, { rgb(240, 240, 235), rgb(230, 220, 190) })
	local stripe = pick(rng, { rgb(60, 120, 180), rgb(200, 90, 50), rgb(80, 140, 90) })
	b:box(0, 1.6, 0, 9, 9, 22, c, M.SmoothPlastic)
	b:box(0, 5, 0, 9.05, 1, 22.05, stripe, M.SmoothPlastic, { collide = false })
	for _, z in { -6, 5 } do
		b:box(-4.55, 6.4, z, 0.2, 2.4, 4, rgb(60, 80, 100), M.Glass, { collide = false })
	end
	b:box(4.55, 1.6, 3, 0.2, 7, 2.6, rgb(180, 180, 175), M.SmoothPlastic, { collide = false })
	for _, z in { -4, 4 } do
		b:rod(-4.6, 1.6, z, 1, 3.2, Kit.Black, M.Rubber)
		b:rod(4.6, 1.6, z, 1, 3.2, Kit.Black, M.Rubber)
	end
	b:box(0, 1.2, -12, 1, 0.6, 4, Kit.DarkMetal, M.Metal)
end

return S
