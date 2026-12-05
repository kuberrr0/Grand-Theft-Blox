-- Insides of places to have fun, look good, or live. See Commerce.luau
-- for what the arguments mean.

local CollectionService = game:GetService("CollectionService")

local Kit = require(script.Parent.Parent.Kit)
local F = require(script.Parent.Parent.Furniture)
local Commerce = require(script.Parent.Commerce)

local M = {}

local Metal = Enum.Material.Metal
local Neon = Enum.Material.Neon
local Plastic = Enum.Material.SmoothPlastic
local Fabric = Enum.Material.Fabric
local Wood = Enum.Material.Wood
local Glass = Enum.Material.Glass

local PARTY = {
	Color3.fromRGB(255, 40, 150),
	Color3.fromRGB(60, 200, 255),
	Color3.fromRGB(160, 60, 255),
	Color3.fromRGB(255, 200, 40),
	Color3.fromRGB(60, 255, 140),
}

-- NIGHTCLUB ----------------------------------------------------------------------------------

function M.Nightclub(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	-- dark floor
	b:box(0, 0, 0, 2 * hx, 0.04, 2 * hz, Color3.fromRGB(20, 20, 25), Plastic, { collide = false })
	-- dance floor of glowing tiles (the colours cycle, see Ambience on the client)
	local size = 3
	local nx = math.floor(math.min(2 * hx - 20, 24) / size)
	local nz = math.floor(math.min(2 * hz - 16, 18) / size)
	local fx, fz = 0, 2
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local tile = b:box(fx - nx * size / 2 + size / 2 + i * size, 0, fz - nz * size / 2 + size / 2 + j * size, size - 0.15, 0.1, size - 0.15, Kit.pick(rng, PARTY), Neon, {
				collide = false,
			})
			tile:SetAttribute("Phase", i + j)
			CollectionService:AddTag(tile, "DanceTile")
		end
	end
	-- DJ stage at the back
	local sz = hz - 3
	b:box(0, 0, sz, 16, 1.4, 6, Color3.fromRGB(30, 30, 35), Metal)
	b:box(0, 1.4, sz - 1, 7, 3, 2, Kit.Black, Metal)
	b:box(0, 4.4, sz - 1, 7, 0.2, 2.2, Color3.fromRGB(60, 200, 255), Neon, { collide = false })
	for _, x in { -2, 2 } do
		b:cyl(x, 4.4, sz - 1, 0.25, 1.6, Kit.DarkMetal, Metal, { collide = false })
	end
	for _, x in { -6.5, 6.5 } do
		b:box(x, 1.4, sz, 3, 7, 3, Kit.Black, Plastic)
		b:rod(x, 6.5, sz - 1.55, 0.2, 2.2, Kit.DarkMetal, Metal, { rot = 90, collide = false })
		b:rod(x, 3.5, sz - 1.55, 0.2, 2.6, Kit.DarkMetal, Metal, { rot = 90, collide = false })
	end
	b:sign(0, 8, hz - 0.5, 16, 4, ctx.name, { fg = Color3.fromRGB(255, 60, 180), glow = true, font = Enum.Font.GothamBlack })
	-- disco ball and coloured spotlights
	b:box(0, ceil - 2, fz, 0.1, 2, 0.1, Kit.Silver, Metal, { collide = false })
	local ball = b:ball(0, ceil - 3, fz, 2.4, Kit.Silver, Enum.Material.Foil, { collide = false, reflect = 0.8 })
	CollectionService:AddTag(ball, "DiscoBall")
	for i, p in { { -8, -4 }, { 8, -4 }, { -8, 8 }, { 8, 8 } } do
		local spot = b:box(p[1], ceil - 1, p[2], 1, 1, 1, PARTY[i], Neon, { collide = false })
		local light = Kit.pointLight(spot, 18, 2.2, PARTY[i])
		light:SetAttribute("Phase", i)
		CollectionService:AddTag(spot, "DiscoLight")
	end
	-- bar along the left wall
	F.counter(b:at(-hx + 6, 0, 0, -90), 0, 0, 0, 2 * hz - 14, Kit.Black, Color3.fromRGB(40, 40, 50))
	b:box(-hx + 4.6, 0.3, 0, 0.1, 0.3, 2 * hz - 14, Color3.fromRGB(255, 40, 150), Neon, { collide = false })
	F.backBar(b, -hx + 1.4, 0, -90, 2 * hz - 14, rng, Color3.fromRGB(160, 60, 255))
	for z = -hz + 8, hz - 8, 3 do
		F.stool(b, -hx + 8.8, z, Color3.fromRGB(160, 60, 255))
	end
	-- VIP booths on the right
	local vx = hx - 4
	b:box(vx, 0, 2, 7, 1, 2 * hz - 12, Color3.fromRGB(40, 20, 40), Fabric)
	for _, z in { -hz + 9, 2, hz - 9 } do
		F.sofa(b:at(0, 1, 0), vx + 1, z, 90, Color3.fromRGB(120, 20, 60), 7)
		F.roundTable(b:at(0, 1, 0), vx - 2.5, z, 2.4, Kit.Black, 1.8)
	end
	F.stanchions(b, vx - 4.2, 2, 90, 2 * hz - 16, Color3.fromRGB(150, 20, 60))
	b:sign(vx, 9, hz - 0.5, 6, 1.6, "VIP", { fg = Kit.Gold, glow = true, font = Enum.Font.GothamBlack })
	-- neon strips on the walls
	for _, x in { -hx + 0.3, hx - 0.3 } do
		b:box(x, ceil - 1.2, 0, 0.1, 0.25, 2 * hz - 2, Color3.fromRGB(60, 200, 255), Neon, { collide = false })
	end
	b:box(0, ceil - 1.2, -hz + 0.3, 2 * hx - 2, 0.25, 0.1, Color3.fromRGB(255, 40, 150), Neon, { collide = false })
	-- bouncer rope outside
	F.stanchions(ctx.outside, -W / 4, -D / 2 - 2.5, 0, 10, Color3.fromRGB(150, 20, 60))
end

-- ARCADE --------------------------------------------------------------------------------------

function M.Arcade(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	b:box(0, 0, 0, 2 * hx, 0.04, 2 * hz, Color3.fromRGB(30, 20, 60), Fabric, { collide = false })
	-- confetti dots in the carpet
	for _ = 1, 40 do
		b:box(rng:NextNumber(-hx + 1, hx - 1), 0.04, rng:NextNumber(-hz + 1, hz - 1), 0.6, 0.02, 0.6, Kit.pick(rng, PARTY), Neon, {
			collide = false,
		})
	end
	-- rows of cabinets
	for _, z in { -6, 2 } do
		for x = -hx + 6, hx - 10, 3 do
			F.arcade(b, x, z - 1.4, 0, Kit.pick(rng, PARTY))
			F.arcade(b, x, z + 1.4, 180, Kit.pick(rng, PARTY))
		end
	end
	-- along the left wall
	for z = -hz + 6, hz - 8, 3 do
		F.arcade(b, -hx + 1.4, z, -90, Kit.pick(rng, PARTY))
	end
	-- claw machines
	for i = 0, 1 do
		local c = b:at(hx - 3, 0, -hz + 6 + i * 5, 90)
		c:box(0, 0, 0, 4, 3, 4, Color3.fromRGB(240, 60, 150), Plastic)
		c:box(0, 3, 0, 4, 4, 4, Kit.Glass, Glass, { transparency = 0.6 })
		c:box(0, 7, 0, 4, 1, 4, Color3.fromRGB(240, 60, 150), Plastic)
		for _ = 1, 8 do
			c:ball(rng:NextNumber(-1.4, 1.4), 3.5, rng:NextNumber(-1.4, 1.4), 1, Kit.pick(rng, PARTY), Fabric, { collide = false })
		end
	end
	-- prize counter
	F.counter(b, 4, hz - 5, 0, 14, Color3.fromRGB(40, 30, 80), Color3.fromRGB(240, 60, 150))
	F.shelf(b, 4, hz - 0.9, 0, 14, 8, rng, Color3.fromRGB(40, 30, 80))
	b:sign(4, ceil - 3.2, hz - 0.4, 12, 2, "PRIZES", { fg = Color3.fromRGB(255, 220, 60), glow = true, font = Enum.Font.Arcade })
	for _, x in { -hx + 0.3, hx - 0.3 } do
		b:box(x, ceil - 1.4, 0, 0.1, 0.3, 2 * hz - 2, Color3.fromRGB(160, 60, 255), Neon, { collide = false })
	end
end

-- CINEMA ---------------------------------------------------------------------------------------

function M.Cinema(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local red = Color3.fromRGB(150, 20, 30)
	-- the lobby is on the left, the screen room on the right
	local wallX = 6
	b:wall(wallX, -hz, wallX, hz, ceil, 0.8, Color3.fromRGB(40, 20, 25), Plastic, {
		{ from = 2, to = 8, bottom = 0, top = 10 },
	})
	-- lobby
	F.rug(b, -hx / 2 + 3, 0, hx - 8, 2 * hz - 6, red, Kit.Gold)
	F.counter(b, -hx / 2, hz - 6, 0, 18, red, Kit.Gold)
	-- popcorn machine
	local p = b:at(-hx / 2 - 6, 3.7, hz - 6, 0)
	p:box(0, 0, 0, 2.4, 0.6, 2, red, Metal)
	p:box(0, 0.6, 0, 2.4, 2.6, 2, Kit.Glass, Glass, { transparency = 0.4 })
	p:box(0, 0.6, 0, 2.2, 1.6, 1.8, Color3.fromRGB(255, 240, 190), Plastic, { collide = false })
	p:box(0, 3.2, 0, 2.6, 0.4, 2.2, red, Metal)
	F.register(b, -hx / 2 + 2, 3.7, hz - 6, 180)
	F.register(b, -hx / 2 + 6, 3.7, hz - 6, 180)
	F.menuBoard(b, -hx / 2, 9.4, hz - 0.5, 0, 16, "SNACKS", "Popcorn 6  Nachos 5  Soda 4  Candy 3", red, Kit.Gold)
	-- film posters along the front wall (inside)
	local titles = { "STAR DRIFT", "NEON NIGHTS", "THE LAST HEIST", "OCEAN ROAD" }
	for i, title in titles do
		local x = -hx + 4 + (i - 1) * 7
		if x < wallX - 4 and math.abs(x - (ctx.doorX or 0)) > 9 then
			b:box(x, 4, -hz + 0.35, 5, 7, 0.2, Kit.Black, Plastic, { collide = false })
			b:sign(x, 4.3, -hz + 0.6, 4.4, 6.4, title, {
				bg = Kit.pick(rng, PARTY):Lerp(Color3.new(0, 0, 0), 0.4),
				fg = Kit.White,
				rot = 180,
				font = Enum.Font.Bangers,
			})
		end
	end
	F.sofa(b, -hx + 2.4, -2, -90, red, 8)
	-- ticket booth near the door
	F.counter(b, -12, -hz + 9, 0, 6, Kit.Gold, red)
	F.register(b, -12, 3.7, -hz + 9, 180)
	b:sign(-12, ceil - 3.2, -hz + 9, 6, 1.4, "TICKETS", { bg = red, fg = Kit.Gold, glow = true })
	-- screen room
	local roomW = hx - wallX
	local rx = wallX + roomW / 2
	local screen = b:box(rx, 3, hz - 0.6, roomW - 4, ceil - 5, 0.2, Color3.fromRGB(200, 220, 255), Neon, { collide = false })
	Kit.pointLight(screen, 30, 0.6, Color3.fromRGB(180, 200, 255))
	b:box(rx, 2.6, hz - 0.5, roomW - 3, ceil - 4.2, 0.1, Kit.Black, Plastic, { collide = false })
	for row = 0, 4 do
		local z = -hz + 6 + row * 5
		local rise = row * 0.6
		if rise > 0 then
			b:box(rx, 0, z, roomW - 1, rise, 5, Color3.fromRGB(50, 20, 25), Fabric)
		end
		for x = wallX + 3, hx - 3, 3.2 do
			F.chair(b:at(0, rise, 0), x, z, 180, red)
		end
	end
	b:box(rx, 0, 0, roomW - 1, 0.04, 2 * hz, Color3.fromRGB(40, 15, 20), Fabric, { collide = false })
	-- dim the screen room
	for _, z in { -hz + 4, 0, hz - 4 } do
		b:box(hx - 0.3, 6, z, 0.1, 1, 1, Kit.WarmLight, Neon, { collide = false })
	end
	-- poster boxes outside
	local o = ctx.outside
	for _, x in { -W / 2 + 6, W / 2 - 6 } do
		o:box(x, 1, -D / 2 - 0.4, 6, 8, 0.6, Kit.Gold, Metal)
		o:sign(x, 1.4, -D / 2 - 0.75, 5.2, 7.2, Kit.pick(rng, titles), {
			bg = Color3.fromRGB(30, 20, 60),
			fg = Kit.White,
			glow = true,
			font = Enum.Font.Bangers,
		})
	end
end

-- GYM ---------------------------------------------------------------------------------------------

function M.Gym(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	b:box(0, 0, 0, 2 * hx, 0.05, 2 * hz, Color3.fromRGB(40, 40, 45), Enum.Material.Rubber, { collide = false })
	-- treadmills facing the front windows
	for x = -hx + 4, -2, 4 do
		F.treadmill(b, x, -hz + 6, 0)
	end
	-- weights area with a mirror wall
	F.mirror(b, hx / 2, 0.5, hz - 0.4, 0, hx - 4, 9, Kit.DarkMetal)
	F.dumbbellRack(b, hx / 2, hz - 2.5, 0, hx - 6)
	for _, x in { 4, 12 } do
		F.weightBench(b, x, 4, 0)
	end
	-- stretching mats
	for i = 0, 3 do
		b:box(-hx + 4 + i * 4, 0.05, hz - 6, 3, 0.2, 6, Kit.pick(rng, { Color3.fromRGB(60, 160, 220), Color3.fromRGB(230, 90, 120) }), Enum.Material.Rubber, {
			collide = false,
		})
	end
	F.lockers(b, -hx + 1, 2, -90, 6, Color3.fromRGB(60, 110, 170))
	-- front desk
	F.counter(b, hx - 7, -hz + 7, 90, 7, Kit.Black, Color3.fromRGB(240, 200, 40))
	F.computer(b, hx - 7, 3.7, -hz + 7, 90)
	F.waterCooler(b, hx - 1.6, -2, 90)
	b:sign(-hx / 2, 9.5, hz - 0.4, 14, 2.4, "NO PAIN  NO GAIN", { fg = Color3.fromRGB(240, 200, 40), glow = true, font = Enum.Font.GothamBlack })
end

-- BARBER ------------------------------------------------------------------------------------------

function M.Barber(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local count = math.max(2, math.floor((2 * hz - 12) / 7))
	for i = 0, count - 1 do
		local z = -hz + 8 + i * 7
		F.mirror(b, -hx + 0.4, 3, z, -90, 4, 5)
		b:box(-hx + 1.2, 0, z, 1.8, 3.4, 5, Kit.White, Wood)
		for k = -1, 1 do
			b:cyl(-hx + 1.2, 3.4, z + k * 1.2, 0.8, 0.4, Kit.pick(rng, F.ProductColors), Plastic, { collide = false })
		end
		F.barberChair(b, -hx + 5.5, z, 90, Color3.fromRGB(150, 30, 30))
	end
	-- waiting bench and magazines
	for i = 0, 2 do
		F.chair(b, hx - 2, -hz + 6 + i * 2.6, 90, Kit.Black)
	end
	F.sideTable(b, hx - 2, -hz + 13.5, Kit.Wood)
	F.tv(b, hx - 0.5, 7, -hz + 9, 90, 5, 3)
	-- counter and product shelf
	F.counter(b, hx - 7, hz - 5, 0, 7, Kit.Wood, Kit.White)
	F.register(b, hx - 7, 3.7, hz - 5, 180)
	F.shelf(b, hx - 7, hz - 0.9, 0, 8, 6, rng, Kit.Wood)
	b:box(0, 0, 0, 2 * hx, 0.03, 2 * hz, Color3.fromRGB(240, 240, 240), Plastic, { collide = false })
	for i = 0, 10 do
		b:box(-hx + 2 + i * 4, 0.03, 0, 2, 0.02, 2 * hz, Kit.Black, Plastic, { collide = false })
	end
	F.barberPole(ctx.outside, (ctx.doorX or 0) + 7, 4, -D / 2 - 0.6)
end

-- TATTOO PARLOUR -----------------------------------------------------------------------------------

function M.Tattoo(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	b:box(0, 0, 0, 2 * hx, 0.03, 2 * hz, Color3.fromRGB(30, 30, 35), Plastic, { collide = false })
	for i = 0, 2 do
		local z = -hz + 9 + i * 8
		F.lounger(b, hx - 5, z, 90, Kit.Black)
		F.sideTable(b, hx - 2, z - 2.5, Kit.Silver)
		b:lamp(hx - 5, ceil, z, { sx = 2, sz = 2, color = Kit.CoolLight, range = 10 })
	end
	-- flash art on the walls
	for i = 0, 8 do
		F.picture(b, -hx + 0.3, 4 + (i % 3) * 3, -hz + 6 + math.floor(i / 3) * 5, -90, 2.4, 2.4, Kit.pick(rng, PARTY), Kit.Black)
	end
	F.sofa(b, -hx + 6, hz - 3, 180, Color3.fromRGB(120, 20, 30), 8)
	F.counter(b, 0, hz - 10, 0, 8, Kit.Black, Color3.fromRGB(120, 20, 30))
	F.register(b, 0, 3.7, hz - 10, 180)
	b:sign(0, 8, hz - 0.4, 12, 3, "INK", { fg = Color3.fromRGB(255, 60, 90), glow = true, font = Enum.Font.Creepster })
end

-- LAUNDROMAT ----------------------------------------------------------------------------------

function M.Laundromat(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	for z = -hz + 5, hz - 4, 3.6 do
		F.washer(b, -hx + 2, z, -90, false)
		F.washer(b, hx - 2, z, 90, true)
	end
	-- folding tables
	for _, z in { -4, 6 } do
		F.table(b, 0, z, 0, 4, 8, Kit.White, 3.4)
	end
	for i = 0, 3 do
		F.chair(b, -8 + (i % 2) * 16, -hz + 4 + math.floor(i / 2) * 2.6, if i % 2 == 0 then 90 else -90, Color3.fromRGB(60, 120, 200))
	end
	-- change machine and soap vending
	b:box(0, 0, hz - 1.4, 3, 6, 2, Color3.fromRGB(60, 120, 200), Metal)
	b:sign(0, 4, hz - 2.45, 2.6, 1.2, "CHANGE", { bg = Kit.Black, fg = Color3.fromRGB(80, 255, 140), glow = true })
	b:box(4, 0, hz - 1.4, 3, 6, 2, Color3.fromRGB(240, 120, 40), Metal)
	b:sign(4, 4, hz - 2.45, 2.6, 1.2, "SOAP", { bg = Kit.Black, fg = Kit.White, glow = true })
	F.tv(b, -6, 8, hz - 0.5, 0, 5, 3)
	b:box(0, 0, 0, 2 * hx, 0.03, 2 * hz, Color3.fromRGB(230, 235, 240), Plastic, { collide = false })
	local _ = rng
end

-- HOTEL LOBBY ------------------------------------------------------------------------------------

function M.Hotel(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local gold = Kit.Gold
	F.rug(b, 0, -2, 14, 2 * hz - 10, Color3.fromRGB(30, 50, 90), gold)
	-- reception
	F.counter(b, -hx / 2, hz - 7, 0, 14, Color3.fromRGB(60, 40, 30), Kit.White)
	F.computer(b, -hx / 2 - 3, 3.7, hz - 6.8, 0)
	F.computer(b, -hx / 2 + 3, 3.7, hz - 6.8, 0)
	b:box(-hx / 2, 0, hz - 0.8, 16, ceil, 0.4, Color3.fromRGB(60, 40, 30), Wood)
	b:sign(-hx / 2, 8, hz - 1.1, 14, 2.4, ctx.name, { fg = gold, font = Enum.Font.Garamond, pps = 40 })
	b:box(-hx / 2 + 6, 0, hz - 2.5, 0.2, 5, 0.2, gold, Metal)
	b:cyl(-hx / 2 + 6, 5, hz - 2.5, 0.5, 1, gold, Metal)
	-- elevators
	F.elevator(b, hx / 2 - 4, hz - 0.4, 0, gold)
	F.elevator(b, hx / 2 + 4, hz - 0.4, 0, gold)
	-- columns and palms
	for _, x in { -8, 8 } do
		for _, z in { -hz + 6, 4 } do
			F.column(b, x, z, ceil, Color3.fromRGB(235, 230, 220))
		end
	end
	F.palm(b, -hx + 3, -hz + 3, 10)
	F.palm(b, hx - 3, -hz + 3, 10)
	-- seating
	F.sofa(b, -hx + 2.4, -4, -90, Color3.fromRGB(150, 120, 80), 8)
	F.sofa(b, hx - 2.4, -4, 90, Color3.fromRGB(150, 120, 80), 8)
	F.table(b, -hx + 6.5, -4, 0, 3, 5, Color3.fromRGB(60, 40, 30), 1.6)
	F.table(b, hx - 6.5, -4, 0, 3, 5, Color3.fromRGB(60, 40, 30), 1.6)
	-- luggage cart
	local c = b:at(4, 0, hz - 9, 20)
	c:box(0, 0.6, 0, 3, 0.3, 5, gold, Metal)
	c:box(-1.4, 0.9, 0, 0.15, 5, 0.15, gold, Metal)
	c:box(1.4, 0.9, 0, 0.15, 5, 0.15, gold, Metal)
	c:rod(0, 5.9, 0, 3, 0.2, gold, Metal)
	c:box(0, 0.9, 0.8, 2.4, 2, 1.6, Color3.fromRGB(90, 40, 40), Enum.Material.Leather)
	c:box(0, 0.9, -1.2, 2, 1.4, 1.4, Color3.fromRGB(40, 60, 90), Enum.Material.Leather)
	-- big chandelier
	local glow = b:ball(0, ceil - 3, -2, 1.6, Kit.WarmLight, Neon, { collide = false })
	Kit.pointLight(glow, 26, 1.2)
	b:cyl(0, ceil - 3.4, -2, 0.5, 6, gold, Metal, { collide = false })
	for i = 0, 9 do
		local a = math.rad(i * 36)
		b:ball(math.cos(a) * 2.6, ceil - 3.9, -2 + math.sin(a) * 2.6, 0.6, Color3.fromRGB(255, 250, 240), Glass, { collide = false })
	end
	local _ = rng
end

-- APARTMENT LOBBY ---------------------------------------------------------------------------------

function M.Apartments(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	-- mailboxes
	local mb = b:at(-hx + 0.8, 2, -4, -90)
	mb:box(0, 0, 0, 12, 6, 1.2, Color3.fromRGB(160, 140, 90), Metal)
	for i = 0, 7 do
		for j = 0, 3 do
			mb:box(-5.25 + i * 1.5, 0.4 + j * 1.4, -0.62, 1.3, 1.2, 0.05, Color3.fromRGB(190, 170, 110), Metal, { collide = false })
		end
	end
	-- elevator and stairs door
	F.elevator(b, 4, hz - 0.4, 0)
	F.elevator(b, 12, hz - 0.4, 0)
	b:box(-8, 0, hz - 0.5, 5, 9, 0.3, Color3.fromRGB(120, 80, 50), Wood)
	b:box(-6.2, 4.4, hz - 0.75, 0.3, 0.3, 0.3, Kit.Silver, Metal, { collide = false })
	b:sign(-8, 9.4, hz - 0.5, 5, 1.2, "STAIRS", { bg = Color3.fromRGB(30, 120, 60), fg = Kit.White, glow = true })
	-- concierge
	F.counter(b, hx - 6, -hz + 9, 90, 7, Color3.fromRGB(70, 50, 40), Kit.White)
	F.computer(b, hx - 6, 3.7, -hz + 9, 90)
	F.officeChair(b, hx - 3.4, -hz + 9, 90)
	-- seating
	F.rug(b, -6, 4, 12, 9, Color3.fromRGB(90, 110, 90))
	F.sofa(b, -6, 7.5, 0, Color3.fromRGB(70, 90, 110), 8)
	F.chair(b, -11, 4, -90, Color3.fromRGB(150, 110, 80))
	F.table(b, -6, 3.5, 0, 5, 3, Kit.Wood, 1.6)
	F.plant(b, -hx + 2.5, -hz + 2.5)
	F.plant(b, hx - 2.5, hz - 2.5)
	F.picture(b, hx - 0.3, 5, 4, 90, 5, 3.5, Color3.fromRGB(90, 140, 180))
	local _ = rng
end

local _ = Commerce

return M
