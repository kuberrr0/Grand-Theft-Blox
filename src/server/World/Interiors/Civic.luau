-- Insides of public service buildings. See Commerce.luau for what the
-- arguments mean. Hospital and police station are built on half a block
-- (about twice as wide as a normal shop).

local Kit = require(script.Parent.Parent.Kit)
local F = require(script.Parent.Parent.Furniture)
local Commerce = require(script.Parent.Commerce)

local M = {}

local Metal = Enum.Material.Metal
local Neon = Enum.Material.Neon
local Plastic = Enum.Material.SmoothPlastic
local Glass = Enum.Material.Glass
local Fabric = Enum.Material.Fabric

local hangingSign = Commerce.hangingSign

-- HOSPITAL ------------------------------------------------------------------------------------

function M.Hospital(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local teal = Color3.fromRGB(40, 150, 160)
	local curtain = Color3.fromRGB(120, 190, 200)
	-- floor guide stripes
	b:box(0, 0, -hz + 9, 2 * hx - 4, 0.04, 0.6, teal, Plastic, { collide = false })
	b:box(0, 0, -hz + 10, 2 * hx - 4, 0.04, 0.6, Color3.fromRGB(230, 80, 80), Plastic, { collide = false })
	-- reception / nurses' station in the middle
	F.counter(b, 0, -2, 0, 14, teal, Kit.White)
	F.counter(b:at(-7, 0, 1.5, 90), 0, 0, 0, 5, teal, Kit.White)
	F.counter(b:at(7, 0, 1.5, -90), 0, 0, 0, 5, teal, Kit.White)
	F.computer(b, -3, 3.7, -1.7, 0)
	F.computer(b, 3, 3.7, -1.7, 0)
	F.officeChair(b, -3, 1, 180, teal)
	F.officeChair(b, 3, 1, 180, teal)
	hangingSign(b, 0, ceil - 3, -3, 10, "RECEPTION", teal, Kit.White)
	-- waiting room on the left
	for row = 0, 2 do
		for i = 0, 5 do
			F.chair(b, -hx + 6 + i * 2.6, -hz + 4 + row * 5, 0, Color3.fromRGB(60, 120, 180))
		end
	end
	F.tv(b, -hx + 13, 7, -hz + 0.5, 180, 7, 4, Color3.fromRGB(80, 170, 120))
	b:box(-hx + 1.5, 0, 2, 3, 6.5, 2.4, Color3.fromRGB(200, 40, 40), Plastic)
	b:box(-hx + 1.4, 1.5, 2, 2.2, 4, 0.05, Kit.Glass, Glass, { rot = 90, transparency = 0.4, collide = false })
	F.plant(b, -hx + 2.5, -hz + 2.5)
	F.wheelchair(b, -10, -hz + 4, 180)
	F.wheelchair(b, -12.5, -hz + 4, 180)
	hangingSign(b, -hx + 14, ceil - 3, -hz + 12, 10, "WAITING AREA", teal, Kit.White)
	-- emergency bays with curtains on the right
	local bays = math.max(2, math.floor((hx - 12) / 8))
	for i = 0, bays - 1 do
		local x = 12 + i * 8 + 4
		F.hospitalBed(b, x, hz - 6, 180, curtain)
	end
	hangingSign(b, hx / 2 + 6, ceil - 3, hz - 13, 12, "EMERGENCY", Color3.fromRGB(200, 30, 30), Kit.White)
	-- a couple of beds along the left back wall too (observation)
	for i = 0, 2 do
		F.hospitalBed(b, -hx + 6 + i * 8, hz - 6, 180, curtain)
	end
	hangingSign(b, -hx + 14, ceil - 3, hz - 13, 12, "OBSERVATION", teal, Kit.White)
	-- supply cabinets and a crash cart
	F.lockers(b, 2, hz - 1.4, 0, 5, Kit.White)
	local cart = b:at(7, 0, 8, 0)
	cart:box(0, 0.5, 0, 2.4, 3, 1.6, Color3.fromRGB(200, 40, 40), Metal)
	cart:box(0, 3.5, 0, 1.6, 0.8, 1.2, Kit.Black, Plastic)
	cart:box(0, 3.6, -0.61, 1.3, 0.6, 0.02, Color3.fromRGB(80, 255, 120), Neon, { collide = false })
	-- red cross on the outside
	local o = ctx.outside
	o:box(W / 2 - 8, 13, -D / 2 - 0.4, 6, 1.8, 0.4, Color3.fromRGB(230, 30, 40), Neon, { collide = false })
	o:box(W / 2 - 8, 11.1, -D / 2 - 0.4, 1.8, 5.6, 0.4, Color3.fromRGB(230, 30, 40), Neon, { collide = false })
	o:sign(-W / 2 + 12, 11.4, -D / 2 - 0.4, 14, 3, "EMERGENCY", { bg = Color3.fromRGB(200, 30, 30), fg = Kit.White, glow = true })
	local _ = rng
end

-- POLICE STATION -------------------------------------------------------------------------------

function M.Police(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local navy = Color3.fromRGB(25, 45, 90)
	-- front desk with a glass screen
	F.counter(b, 0, -hz + 10, 0, 14, navy, Kit.White)
	b:box(0, 3.7, -hz + 9.4, 14, 4, 0.15, Kit.Glass, Glass, { transparency = 0.6, reflect = 0.2 })
	F.computer(b, -3, 3.7, -hz + 10.3, 0)
	F.computer(b, 3, 3.7, -hz + 10.3, 0)
	F.officeChair(b, -3, -hz + 13, 180, navy)
	F.officeChair(b, 3, -hz + 13, 180, navy)
	b:sign(0, 8.4, -hz + 9.4, 12, 1.6, "FRONT DESK", { bg = navy, fg = Kit.White, glow = true, rot = 0 })
	-- low wall separating the public area
	b:box(-12, 0, -hz + 11, 10, 3.6, 0.4, navy, Plastic)
	b:box(12, 0, -hz + 11, 10, 3.6, 0.4, navy, Plastic)
	-- waiting bench and notice board
	F.bench(b, -hx + 8, -hz + 3, 180, 8, Kit.LightWood)
	F.bench(b, hx - 8, -hz + 3, 180, 8, Kit.LightWood)
	local nb = b:at(-hx + 0.3, 3.5, -hz + 6, -90)
	nb:box(0, 0, 0, 8, 5, 0.2, Color3.fromRGB(170, 130, 90), Enum.Material.Cardboard, { collide = false })
	for i = 0, 5 do
		nb:box(-3 + (i % 3) * 3, 0.5 + math.floor(i / 3) * 2.3, -0.12, 2, 1.8, 0.02, Kit.White, Plastic, { collide = false })
	end
	nb:sign(0, 5.2, 0, 8, 1, "MOST WANTED", { bg = Color3.fromRGB(180, 30, 30), fg = Kit.White })
	-- bullpen desks
	for i = 0, 3 do
		for j = 0, 1 do
			local x = -hx + 8 + i * 8
			local z = -2 + j * 7
			F.desk(b, x, z, 180, Kit.Metal, navy)
		end
	end
	-- chief's glass office
	local ox, oz = -hx + 7, hz - 5
	b:box(ox + 6, 0, oz, 0.3, 10, 9, Kit.Glass, Glass, { transparency = 0.6 })
	b:box(ox + 6, 10, oz, 0.3, ceil - 10, 9, Kit.White, Plastic)
	F.desk(b, ox - 1, oz + 1.5, 0, Color3.fromRGB(80, 55, 40), Kit.Black)
	F.filingCabinet(b, ox + 4, oz + 3, 0)
	-- flag on a pole
	b:cyl(ox + 4, 0, oz - 3, 9, 0.3, Kit.Gold, Metal)
	b:box(ox + 5.6, 6, oz - 3, 3, 2.4, 0.1, navy, Fabric, { collide = false })
	-- holding cells along the back right
	local cells = math.max(2, math.floor((hx - 6) / 8))
	for i = 0, cells - 1 do
		local x = hx - 4 - i * 8
		F.cell(b, x, hz - 4.5, 0, 8, 9, ceil)
	end
	hangingSign(b, hx - 4 - (cells - 1) * 4, ceil - 3, hz - 11, 10, "HOLDING", Color3.fromRGB(180, 30, 30), Kit.White)
	-- lockers and evidence shelf
	F.lockers(b, hx - 0.9 - 0.1, -4, 90, 6, navy)
	F.shelf(b, 2, hz - 0.9, 0, 8, 7, rng, Kit.Metal, { Color3.fromRGB(200, 170, 120), Kit.White, Color3.fromRGB(120, 120, 120) })
	-- a police car parked out front
	F.car(ctx.outside, W / 2 - 12, -D / 2 - 4.2, 90, Kit.White, "sedan")
	local o = ctx.outside
	o:box(W / 2 - 12, 5.9, -D / 2 - 4.2, 1.2, 0.4, 2.4, Color3.fromRGB(40, 60, 255), Neon, { rot = 90, collide = false })
	o:box(W / 2 - 12, 5.9, -D / 2 - 4.2 + 1.3, 1.2, 0.4, 0.2, Color3.fromRGB(255, 40, 40), Neon, { collide = false })
	o:box(W / 2 - 12, 2.2, -D / 2 - 7.75, 12, 0.6, 0.1, navy, Plastic, { collide = false })
	o:box(W / 2 - 12, 2.2, -D / 2 - 0.65, 12, 0.6, 0.1, navy, Plastic, { collide = false })
end

-- FIRE STATION ------------------------------------------------------------------------------

local function fireTruck(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	local red = Color3.fromRGB(200, 25, 25)
	c:box(0, 1, 0, 8, 4.4, 22, red, Plastic, { reflect = 0.1 })
	c:box(0, 5.4, -7.5, 7.6, 3, 6, red, Plastic)
	c:box(0, 5.6, -10.55, 7, 2.2, 0.1, Color3.fromRGB(40, 50, 60), Glass, { transparency = 0.2, collide = false })
	c:box(0, 2, -11.05, 8, 0.6, 0.2, Kit.Silver, Metal)
	c:box(0, 3.2, 0, 8.05, 0.6, 22.05, Kit.White, Plastic, { collide = false })
	-- ladder on top
	for _, sx in { -1.2, 1.2 } do
		c:box(sx, 6.6, 3, 0.3, 0.3, 15, Kit.Silver, Metal)
	end
	for i = 0, 9 do
		c:box(0, 6.6, -4 + i * 1.5, 2.4, 0.2, 0.2, Kit.Silver, Metal, { collide = false })
	end
	-- lights
	c:box(-2.5, 8.4, -8, 1.6, 0.5, 0.8, Color3.fromRGB(255, 30, 30), Neon, { collide = false })
	c:box(2.5, 8.4, -8, 1.6, 0.5, 0.8, Color3.fromRGB(255, 30, 30), Neon, { collide = false })
	for _, wx in { -3.8, 3.8 } do
		for _, wz in { -7, 4, 8 } do
			c:rod(wx, 1.5, wz, 1, 3, Kit.Black, Plastic)
		end
	end
	-- hose reel on the side
	c:rod(4.1, 3, -2, 0.3, 2.2, Color3.fromRGB(240, 200, 40), Plastic, { collide = false })
end

function M.FireStation(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	b:box(0, 0, 0, 2 * hx, 0.04, 2 * hz, Color3.fromRGB(150, 150, 150), Enum.Material.Concrete, { collide = false })
	-- the truck in the bay, facing the street
	fireTruck(b, ctx.doorX or 0, -hz + 14, 0)
	-- gear lockers along the left
	for i = 0, 4 do
		local z = -hz + 5 + i * 4
		local c = b:at(-hx + 1.5, 0, z, -90)
		c:box(0, 0, 0, 3.4, 8, 2, Color3.fromRGB(150, 30, 30), Metal)
		c:box(0, 3, -0.6, 2, 3.6, 1, Color3.fromRGB(200, 170, 80), Fabric, { collide = false })
		c:ball(0, 7.2, -0.4, 1.4, Color3.fromRGB(240, 200, 40), Plastic, { collide = false })
	end
	-- fire pole coming down from above
	b:cyl(hx - 4, 0, -hz + 6, ceil, 0.5, Kit.Silver, Metal)
	b:cyl(hx - 4, 0, -hz + 6, 0.3, 4, Color3.fromRGB(40, 40, 40), Enum.Material.Rubber)
	-- kitchen table at the back right
	F.diningSet(b, hx - 6, hz - 8, 0, 4, Kit.Wood, Color3.fromRGB(150, 30, 30))
	F.counter(b, hx - 6, hz - 1.6, 0, 8, Kit.White, Kit.DarkMetal)
	F.coffeeMachine(b, hx - 8, 3.7, hz - 1.4, 180)
	F.tv(b, hx - 0.5, 7, hz - 12, 90, 5, 3)
	-- hoses on the back wall
	for i = 0, 2 do
		b:rod(-6 + i * 4, 5, hz - 0.8, 1, 3, Color3.fromRGB(240, 200, 40), Plastic, { rot = 90 })
	end
	b:sign(0, 9, hz - 0.4, 14, 2.4, "ALWAYS READY", { fg = Color3.fromRGB(200, 30, 30), font = Enum.Font.GothamBlack })
	local _ = rng
end

return M
