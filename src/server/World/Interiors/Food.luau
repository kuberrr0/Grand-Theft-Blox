-- Insides of places to eat and drink. See Commerce.luau for what the
-- arguments mean.

local Kit = require(script.Parent.Parent.Kit)
local F = require(script.Parent.Parent.Furniture)

local M = {}

local Metal = Enum.Material.Metal
local Neon = Enum.Material.Neon
local Plastic = Enum.Material.SmoothPlastic
local Brick = Enum.Material.Brick
local Wood = Enum.Material.Wood

-- Checkerboard floor tiles (only the dark squares are added)
local function checkerFloor(b, hx, hz, size, color)
	local nx = math.floor((2 * hx) / size)
	local nz = math.floor((2 * hz) / size)
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			if (i + j) % 2 == 0 then
				b:box(-hx + size / 2 + i * size, 0, -hz + size / 2 + j * size, size, 0.03, size, color, Plastic, {
					collide = false,
				})
			end
		end
	end
end

-- Kitchen line against the back wall: grill, fryers, fridge, extractor hood
local function kitchen(b, x, z, len, rng)
	local c = b:at(x, 0, z, 0)
	c:box(0, 0, 0, len, 3.4, 2.6, Kit.Silver, Metal)
	c:box(-len / 4, 3.4, 0, len / 3, 0.2, 2.2, Kit.Black, Metal, { collide = false })
	F.fryer(c, len / 4, 0, 0)
	c:box(0, 7, 0.2, len, 2, 2.8, Kit.Silver, Metal, { collide = false })
	c:box(len / 2 - 1.5, 0, 0, 3, 7, 2.6, Kit.White, Metal)
	for i = 0, 2 do
		c:cyl(-len / 2 + 1 + i * 1.2, 3.4, -0.3, 0.6, 1, Kit.Silver, Metal, { collide = false })
	end
	local _ = rng
end

-- DINER ------------------------------------------------------------------------------------

function M.Diner(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local red = Color3.fromRGB(200, 40, 45)
	local chrome = Kit.Silver
	checkerFloor(b, hx, hz, 4, Kit.Black)
	-- long counter with stools
	local cz = hz - 8
	local len = 2 * hx - 12
	F.counter(b, -hx + 2 + len / 2, cz, 0, len, red, Kit.White)
	b:box(-hx + 2 + len / 2, 3, cz - 1.35, len, 0.4, 0.1, chrome, Metal, { collide = false })
	for x = -hx + 4, -hx + 2 + len - 2, 3 do
		F.stool(b, x, cz - 3, red)
	end
	-- pie stand and milkshake machine on the counter
	b:cyl(-6, 3.7, cz, 0.2, 2, Kit.White, Plastic)
	b:cyl(-6, 3.9, cz, 1.4, 1.8, Kit.Glass, Enum.Material.Glass, { transparency = 0.5 })
	b:cyl(-6, 3.9, cz, 0.4, 1.4, Color3.fromRGB(220, 160, 90), Plastic, { collide = false })
	b:box(2, 3.7, cz + 0.4, 1.2, 2.2, 1, chrome, Metal)
	F.register(b, -hx + 4, 3.7, cz, 180)
	-- kitchen behind the counter
	kitchen(b, -4, hz - 1.6, 2 * hx - 16, rng)
	-- booths along both side walls
	for _, side in { -1, 1 } do
		for _, z in { -hz + 6, -hz + 14.5 } do
			F.booth(b, side * (hx - 3.2), z, 0, red, Kit.White)
			F.pendant(b, side * (hx - 3.2), ceil, z, 4)
		end
	end
	-- jukebox
	local j = b:at(hx - 2.2, 0, cz + 1, 90)
	j:box(0, 0, 0, 3.2, 5.4, 2, Color3.fromRGB(160, 40, 30), Wood)
	j:box(0, 2.6, -1.05, 2.6, 2.4, 0.1, Color3.fromRGB(255, 180, 60), Neon, { collide = false })
	j:cyl(0, 5.4, 0, 0.6, 3.2, Color3.fromRGB(255, 120, 200), Neon, { collide = false })
	-- menu boards
	F.menuBoard(b, -hx / 2, 9.2, hz - 0.5, 0, 8, "BREAKFAST", "Pancakes .... 6\nEggs & Toast .... 5\nWaffles .... 7", red, Kit.White)
	F.menuBoard(b, hx / 2 - 4, 9.2, hz - 0.5, 0, 8, "ALL DAY", "Burger .... 9\nShake .... 4\nPie .... 3", red, Kit.White)
	-- chrome strip around the room
	b:box(0, 3.4, -hz + 0.2, 2 * hx, 0.3, 0.1, chrome, Metal, { collide = false })
end

-- COFFEE SHOP ---------------------------------------------------------------------------------

function M.Cafe(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local brown = Color3.fromRGB(90, 60, 40)
	-- counter with espresso machines and pastries
	F.counter(b, 2, hz - 7, 0, 2 * hx - 14, brown, Color3.fromRGB(230, 225, 215))
	F.coffeeMachine(b, 8, 3.7, hz - 6.8, 180)
	F.coffeeMachine(b, 12, 3.7, hz - 6.8, 180)
	F.register(b, -2, 3.7, hz - 7, 180)
	F.displayCase(b, -hx + 6, hz - 7, 0, 6, "pastry", rng, brown)
	F.shelf(b, 0, hz - 0.9, 0, 2 * hx - 6, 5, rng, brown, {
		Color3.fromRGB(120, 80, 50),
		Color3.fromRGB(240, 230, 215),
		Color3.fromRGB(60, 40, 30),
	})
	F.menuBoard(b, 0, 9.5, hz - 0.5, 0, 14, "COFFEE", "Espresso 3  Latte 4  Cold Brew 4\nCappuccino 4  Tea 3  Mocha 5", Color3.fromRGB(40, 30, 25), Color3.fromRGB(240, 220, 180))
	-- little round tables
	for _, p in { { -10, -6 }, { -10, 2 }, { 10, -6 }, { 10, 2 }, { 0, 2 } } do
		F.roundTable(b, p[1], p[2], 3, Kit.White)
		F.chair(b, p[1], p[2] + 2.4, 0, Color3.fromRGB(60, 40, 30), Kit.Black)
		F.chair(b, p[1], p[2] - 2.4, 180, Color3.fromRGB(60, 40, 30), Kit.Black)
		F.pendant(b, p[1], ceil, p[2], 5)
	end
	-- window bar with stools
	for _, side in { -1, 1 } do
		b:box(side * (hx / 2 + 3), 3.2, -hz + 1.5, hx - 8, 0.3, 1.8, Kit.LightWood, Wood)
		for i = 0, 2 do
			F.stool(b, side * (hx / 2 + 3) - 4 + i * 4, -hz + 3.6, Color3.fromRGB(60, 40, 30))
		end
	end
	-- armchairs corner
	F.rug(b, -hx + 5, hz - 13, 7, 5, Color3.fromRGB(150, 90, 50))
	F.chair(b, -hx + 3, hz - 13, -90, Color3.fromRGB(110, 70, 45))
	F.plant(b, hx - 2.5, -hz + 6)
	F.plant(b, -hx + 2.5, -hz + 6)
end

-- PIZZERIA ----------------------------------------------------------------------------------

function M.Pizzeria(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local red = Color3.fromRGB(190, 40, 35)
	local green = Color3.fromRGB(40, 130, 60)
	-- brick pizza oven in the back corner
	local ox, oz = hx - 6, hz - 5
	b:box(ox, 0, oz, 8, 4, 7, Color3.fromRGB(150, 80, 60), Brick)
	b:ball(ox, 4, oz, 7.5, Color3.fromRGB(160, 85, 60), Brick)
	b:box(ox, 4, oz - 3.6, 3, 2, 0.4, Kit.Black, Plastic, { collide = false })
	local fire = b:box(ox, 4.2, oz - 3.3, 2.4, 1.2, 0.3, Color3.fromRGB(255, 120, 30), Neon, { collide = false })
	Kit.pointLight(fire, 10, 1.5, Color3.fromRGB(255, 140, 60))
	b:cyl(ox, 7.5, oz + 1, ceil - 7.5, 1.4, Color3.fromRGB(120, 60, 45), Brick)
	-- counter with pizza slices under glass
	F.counter(b, 2, hz - 8, 0, 10, Kit.White, red)
	F.displayCase(b, -9, hz - 8, 0, 10, "none", rng, Kit.White)
	for i = 0, 2 do
		b:cyl(-10 + i * 2, 2.7, hz - 8, 0.15, 1.8, Color3.fromRGB(240, 190, 90), Plastic, { collide = false })
		b:cyl(-10 + i * 2, 2.85, hz - 8, 0.05, 1.5, red, Plastic, { collide = false })
	end
	F.register(b, 2, 3.7, hz - 8, 180)
	-- pizza boxes
	for i = 0, 5 do
		b:box(-hx + 3, i * 0.4, hz - 3, 3, 0.4, 3, Color3.fromRGB(220, 200, 160), Plastic)
	end
	F.menuBoard(b, -4, 9.5, hz - 0.5, 0, 12, "PIZZA", "Margherita 10  Pepperoni 12\nVeggie 11  Slice 3", green, Kit.White)
	-- tables with checked cloths
	for _, p in { { -10, -10 }, { 0, -4 }, { 10, -10 }, { -10, 0 }, { 10, 0 } } do
		F.diningSet(b, p[1], p[2], 0, 4, Kit.Wood, Color3.fromRGB(70, 40, 30), red)
		F.pendant(b, p[1], ceil, p[2], 5)
	end
	b:box(0, 3.5, hz - 0.3, 2 * hx, 0.6, 0.1, green, Plastic, { collide = false })
	b:box(0, 4.1, hz - 0.3, 2 * hx, 0.6, 0.1, Kit.White, Plastic, { collide = false })
	b:box(0, 4.7, hz - 0.3, 2 * hx, 0.6, 0.1, red, Plastic, { collide = false })
end

-- BURGER RESTAURANT ------------------------------------------------------------------------------

function M.Burger(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local yellow = Color3.fromRGB(250, 195, 40)
	local red = Color3.fromRGB(210, 40, 35)
	F.counter(b, 0, hz - 8, 0, 2 * hx - 10, red, Kit.White)
	for _, x in { -6, 0, 6 } do
		F.register(b, x, 3.7, hz - 8.4, 180)
	end
	kitchen(b, 0, hz - 1.6, 2 * hx - 6, rng)
	for i, x in { -10, 0, 10 } do
		local titles = { "BURGERS", "COMBOS", "DRINKS" }
		local lines = {
			"Classic 5\nDouble 7\nChicken 6",
			"Meal 1 .... 9\nMeal 2 .... 10\nKids .... 5",
			"Soda 2\nShake 4\nCoffee 2",
		}
		F.menuBoard(b, x, 9.5, hz - 4.2, 0, 8, titles[i], lines[i], red, yellow)
	end
	-- soda fountain
	b:box(hx - 3, 0, 0, 3, 3.4, 6, Kit.Silver, Metal)
	b:box(hx - 2.8, 3.4, 0, 1.6, 2.6, 5, red, Plastic)
	-- seating
	for _, p in { { -10, -10 }, { -10, -2 }, { 8, -10 }, { 8, -2 } } do
		F.booth(b, p[1], p[2], 90, yellow, Kit.White)
	end
	F.trashCan(b, -hx + 2, -hz + 2, red)
	b:box(0, 3, -hz + 0.2, 2 * hx, 1, 0.1, yellow, Plastic, { collide = false })
end

-- BAKERY ----------------------------------------------------------------------------------------

function M.Bakery(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local cream = Color3.fromRGB(245, 230, 200)
	F.displayCase(b, -4, hz - 9, 0, 14, "pastry", rng, cream)
	F.displayCase(b, 8, hz - 9, 0, 6, "pastry", rng, cream)
	F.counter(b, 14.5, hz - 9, 0, 5, cream, Kit.White)
	F.register(b, 14.5, 3.7, hz - 9, 180)
	-- bread racks on the back wall
	local r = b:at(0, 0, hz - 1.2, 0)
	r:box(0, 0, 0, 2 * hx - 4, 9, 1.6, Kit.Wood, Wood)
	for _, y in { 2, 4, 6, 8 } do
		r:box(0, y, -0.8, 2 * hx - 4, 0.15, 0.6, Kit.LightWood, Wood)
		for x = -hx + 3, hx - 3, 1.6 do
			r:rod(x, y + 0.45, -0.9, 1.2, 0.7, Color3.fromRGB(200, 140, 70), Plastic, { collide = false })
		end
	end
	-- ovens
	b:box(-hx + 3, 0, hz - 5, 4, 7, 3, Kit.Silver, Metal)
	b:box(-hx + 3, 2, hz - 6.55, 3, 2.5, 0.1, Color3.fromRGB(255, 140, 50), Neon, { collide = false })
	-- tables
	for _, p in { { -10, -8 }, { 10, -8 }, { -10, 0 }, { 10, 0 } } do
		F.roundTable(b, p[1], p[2], 3, Kit.White)
		F.chair(b, p[1] + 2.4, p[2], 90, Color3.fromRGB(220, 160, 170))
		F.chair(b, p[1] - 2.4, p[2], -90, Color3.fromRGB(220, 160, 170))
	end
	F.pendant(b, -4, ceil, hz - 9, 4)
	F.pendant(b, 4, ceil, hz - 9, 4)
end

-- BAR / PUB -------------------------------------------------------------------------------------

function M.Bar(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local wood = Color3.fromRGB(80, 50, 30)
	-- bar along the right wall
	local bx = hx - 7
	F.counter(b:at(bx, 0, 2, 90), 0, 0, 0, 2 * hz - 12, wood, Color3.fromRGB(50, 35, 25))
	F.backBar(b, hx - 1.4, 2, 90, 2 * hz - 12, rng)
	for z = -hz + 7, hz - 7, 3 do
		F.stool(b, bx - 2.8, z, Color3.fromRGB(120, 30, 30))
	end
	for z = -hz + 8, hz - 8, 6 do
		F.pendant(b, bx, ceil, z, 5, Color3.fromRGB(255, 190, 120))
	end
	-- booths on the left
	for _, z in { -hz + 6, -hz + 15 } do
		F.booth(b, -hx + 3.2, z, 0, Color3.fromRGB(110, 30, 30), wood)
	end
	-- pool table and darts
	F.poolTable(b, -4, 6, 90)
	F.pendant(b, -4, ceil, 6, 5, Color3.fromRGB(255, 230, 180))
	local d = b:at(-hx + 0.3, 5.5, hz - 4, -90)
	d:rod(0, 0, 0, 0.2, 2.2, Kit.Black, Plastic, { rot = 90 })
	d:rod(0, 0, -0.12, 0.05, 1.6, Color3.fromRGB(200, 40, 40), Plastic, { rot = 90, collide = false })
	-- neon signs
	b:sign(-6, 9, hz - 0.4, 10, 2.4, "COLD DRINKS", { fg = Color3.fromRGB(255, 80, 160), glow = true, font = Enum.Font.Fondamento })
	b:sign(-hx + 0.4, 9, 0, 8, 2, "OPEN LATE", { fg = Color3.fromRGB(80, 220, 255), glow = true, rot = -90, font = Enum.Font.Fondamento })
	F.tv(b, hx - 0.6, 8, -hz + 4, 90, 5, 3, Color3.fromRGB(60, 160, 80))
	b:box(0, 0, 0, 2 * hx, 0.04, 2 * hz, Color3.fromRGB(70, 45, 30), Enum.Material.WoodPlanks, { collide = false })
end

return M
