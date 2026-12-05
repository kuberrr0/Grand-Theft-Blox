-- Furniture and fittings used inside (and outside) buildings.
--
-- Every piece takes a builder plus a spot (x, z) and a turn (rot, in
-- degrees). Unturned, a piece "faces" -Z: a chair's sitter looks toward
-- -Z, a shelf shows its goods toward -Z, a shop counter's customers stand
-- on its -Z side and the staff on its +Z side.

local Kit = require(script.Parent.Kit)

local F = {}

local Wood = Enum.Material.Wood
local Metal = Enum.Material.Metal
local Fabric = Enum.Material.Fabric
local Glass = Enum.Material.Glass
local Neon = Enum.Material.Neon
local Marble = Enum.Material.Marble
local Plastic = Enum.Material.SmoothPlastic
local Leather = Enum.Material.Leather

local PRODUCT_COLORS = {
	Color3.fromRGB(220, 60, 50),
	Color3.fromRGB(240, 190, 40),
	Color3.fromRGB(50, 120, 210),
	Color3.fromRGB(60, 170, 90),
	Color3.fromRGB(240, 240, 235),
	Color3.fromRGB(230, 120, 40),
	Color3.fromRGB(150, 80, 180),
	Color3.fromRGB(40, 40, 45),
}
F.ProductColors = PRODUCT_COLORS

local CLOTH_COLORS = {
	Color3.fromRGB(30, 30, 35),
	Color3.fromRGB(240, 240, 235),
	Color3.fromRGB(180, 40, 50),
	Color3.fromRGB(40, 70, 140),
	Color3.fromRGB(110, 130, 90),
	Color3.fromRGB(210, 180, 140),
	Color3.fromRGB(230, 150, 170),
	Color3.fromRGB(90, 160, 200),
}
F.ClothColors = CLOTH_COLORS

-- Seating -----------------------------------------------------------------------

function F.chair(b, x, z, rot, color, legColor)
	local c = b:at(x, 0, z, rot)
	local legs = legColor or Kit.DarkMetal
	for _, lx in { -0.8, 0.8 } do
		for _, lz in { -0.8, 0.8 } do
			c:box(lx, 0, lz, 0.25, 1.8, 0.25, legs, Metal)
		end
	end
	c:box(0, 1.8, 0, 2, 0.35, 2, color, Fabric)
	c:box(0, 2.15, 0.85, 2, 2.2, 0.3, color, Fabric)
end

function F.stool(b, x, z, color)
	b:cyl(x, 0, z, 2.6, 0.4, Kit.Metal, Metal)
	b:cyl(x, 0, z, 0.2, 1.4, Kit.Metal, Metal)
	b:cyl(x, 2.6, z, 0.4, 1.6, color, Leather)
end

function F.officeChair(b, x, z, rot, color)
	local c = b:at(x, 0, z, rot)
	c:cyl(0, 0, 0, 0.3, 2, Kit.Black, Plastic)
	c:cyl(0, 0.3, 0, 1.5, 0.3, Kit.Metal, Metal)
	c:box(0, 1.8, 0, 2, 0.4, 2, color or Kit.Black, Fabric)
	c:box(0, 2.2, 0.9, 2, 2.6, 0.35, color or Kit.Black, Fabric)
end

function F.sofa(b, x, z, rot, color, len)
	local c = b:at(x, 0, z, rot)
	local l = len or 7
	c:box(0, 0, 0, l, 1.8, 3, color, Fabric)
	c:box(0, 1.8, 1.1, l, 1.8, 0.8, color, Fabric)
	c:box(-l / 2 + 0.4, 1.8, 0, 0.8, 1, 3, color, Fabric)
	c:box(l / 2 - 0.4, 1.8, 0, 0.8, 1, 3, color, Fabric)
	-- cushions
	local cushion = color:Lerp(Color3.new(1, 1, 1), 0.15)
	local n = math.max(1, math.floor(l / 3))
	for i = 1, n do
		local cx = -l / 2 + 0.8 + (i - 0.5) * ((l - 1.6) / n)
		c:box(cx, 1.8, -0.2, (l - 1.6) / n - 0.2, 0.35, 2.2, cushion, Fabric)
	end
end

function F.bench(b, x, z, rot, len, color)
	local c = b:at(x, 0, z, rot)
	local l = len or 6
	local col = color or Kit.LightWood
	for _, lx in { -l / 2 + 0.6, l / 2 - 0.6 } do
		c:box(lx, 0, 0, 0.4, 1.8, 1.6, Kit.DarkMetal, Metal)
	end
	for i = 0, 2 do
		c:box(0, 1.8, -0.5 + i * 0.5, l, 0.2, 0.4, col, Wood)
	end
	c:box(0, 2.4, 0.85, l, 0.4, 0.2, col, Wood, { tilt = -10 })
	c:box(0, 3.0, 0.9, l, 0.4, 0.2, col, Wood, { tilt = -10 })
end

-- Booth: two padded benches facing each other with a table between.
-- Length runs along X; it is 8 deep along Z.
function F.booth(b, x, z, rot, seatColor, tableColor)
	local c = b:at(x, 0, z, rot)
	for _, side in { -1, 1 } do
		c:box(0, 0, side * 3.2, 6, 1.9, 2, seatColor, Leather)
		c:box(0, 1.9, side * 3.9, 6, 2.6, 0.7, seatColor, Leather)
	end
	c:box(0, 0, 0, 0.6, 3, 0.6, Kit.DarkMetal, Metal)
	c:box(0, 3, 0, 5.4, 0.3, 3.6, tableColor or Kit.White, Plastic)
end

-- Tables --------------------------------------------------------------------------

function F.table(b, x, z, rot, sx, sz, color, height)
	local c = b:at(x, 0, z, rot)
	local h = height or 3
	local col = color or Kit.LightWood
	for _, lx in { -sx / 2 + 0.3, sx / 2 - 0.3 } do
		for _, lz in { -sz / 2 + 0.3, sz / 2 - 0.3 } do
			c:box(lx, 0, lz, 0.3, h - 0.3, 0.3, col:Lerp(Color3.new(0, 0, 0), 0.3), Wood)
		end
	end
	c:box(0, h - 0.3, 0, sx, 0.3, sz, col, Wood)
end

function F.roundTable(b, x, z, diameter, color, height)
	local h = height or 3
	b:cyl(x, 0, z, 0.2, 1.6, Kit.DarkMetal, Metal)
	b:cyl(x, 0, z, h - 0.3, 0.35, Kit.DarkMetal, Metal)
	b:cyl(x, h - 0.3, z, 0.3, diameter, color or Kit.White, Marble)
end

-- A table with chairs around it. seats = 2 or 4.
function F.diningSet(b, x, z, rot, seats, tableColor, chairColor, cloth)
	local c = b:at(x, 0, z, rot)
	F.table(c, 0, 0, 0, 4, 4, tableColor)
	if cloth then
		c:box(0, 3, 0, 4.4, 0.06, 4.4, cloth, Fabric, { collide = false })
	end
	F.chair(c, 0, 3.2, 0, chairColor)
	F.chair(c, 0, -3.2, 180, chairColor)
	if seats and seats >= 4 then
		F.chair(c, 3.2, 0, 90, chairColor)
		F.chair(c, -3.2, 0, -90, chairColor)
	end
end

-- Counters and shop fittings ------------------------------------------------------------

-- A long service counter. Customers are on the -Z side.
function F.counter(b, x, z, rot, len, color, topColor, depth)
	local c = b:at(x, 0, z, rot)
	local d = depth or 2.6
	c:box(0, 0, 0, len, 3.4, d, color, Wood)
	c:box(0, 3.4, 0, len + 0.3, 0.3, d + 0.4, topColor or Kit.White, Marble)
	c:box(0, 0, -d / 2 - 0.05, len, 0.4, 0.1, Kit.DarkMetal, Metal, { collide = false })
	return c
end

function F.register(b, x, y, z, rot)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0, 1.6, 0.5, 1.4, Kit.DarkMetal, Plastic)
	c:box(0, 0.5, 0.2, 1.4, 1, 0.2, Kit.Black, Plastic, { tilt = 15 })
	c:box(0, 0.6, 0.12, 1.1, 0.7, 0.05, Color3.fromRGB(80, 200, 140), Neon, { tilt = 15, collide = false })
end

function F.computer(b, x, y, z, rot)
	local c = b:at(x, y, z, rot)
	-- the screen faces +Z (toward the person sitting at the desk)
	c:box(0, 0, 0, 0.8, 0.1, 0.6, Kit.Black, Plastic)
	c:box(0, 0.1, 0, 0.2, 0.7, 0.2, Kit.Black, Plastic)
	c:box(0, 0.6, 0, 2.6, 1.6, 0.15, Kit.Black, Plastic)
	c:box(0, 0.7, 0.09, 2.4, 1.4, 0.03, Color3.fromRGB(90, 150, 230), Neon, { collide = false })
	c:box(0, 0, 1.1, 2, 0.08, 0.7, Kit.DarkMetal, Plastic, { collide = false })
end

-- A desk with a computer and a chair; the worker sits on the +Z side.
function F.desk(b, x, z, rot, color, chairColor)
	local c = b:at(x, 0, z, rot)
	local col = color or Kit.LightWood
	c:box(-2.2, 0, 0, 0.3, 2.8, 2.6, col, Wood)
	c:box(2.2, 0, 0, 0.3, 2.8, 2.6, col, Wood)
	c:box(0, 0, -1.1, 4.4, 2.2, 0.2, col, Wood)
	c:box(0, 2.8, 0, 5, 0.25, 2.8, col, Wood)
	F.computer(c, 0, 3.05, -0.6, 0)
	c:box(1.7, 3.05, 0.4, 0.8, 0.1, 1, Kit.White, Plastic, { collide = false })
	F.officeChair(c, 0, 2.6, 180, chairColor)
end

-- A cubicle: desk with a low partition behind and beside it
function F.cubicle(b, x, z, rot, wallColor, deskColor)
	local c = b:at(x, 0, z, rot)
	F.desk(c, 0, 0, 0, deskColor)
	c:box(0, 0, -1.8, 6.4, 4.6, 0.3, wallColor, Fabric)
	c:box(-3.2, 0, 0.4, 0.3, 4.6, 4.7, wallColor, Fabric)
end

-- Shelving unit full of goods. Goods face -Z.
function F.shelf(b, x, z, rot, len, height, rng, color, colors)
	local c = b:at(x, 0, z, rot)
	local h = height or 7
	local col = color or Kit.White
	c:box(0, 0, 0.7, len, h, 0.2, col, Plastic)
	c:box(-len / 2, 0, 0, 0.2, h, 1.6, col, Plastic)
	c:box(len / 2, 0, 0, 0.2, h, 1.6, col, Plastic)
	local levels = math.max(2, math.floor(h / 1.8))
	local palette = colors or PRODUCT_COLORS
	for i = 0, levels - 1 do
		local y = 0.3 + i * (h - 0.6) / levels
		c:box(0, y, 0, len, 0.15, 1.6, col, Plastic)
		-- products along this level
		local px = -len / 2 + 0.5
		while px < len / 2 - 0.6 do
			local w = rng:NextNumber(0.5, 1)
			local ph = rng:NextNumber(0.6, 1.2)
			c:box(px + w / 2, y + 0.15, 0, w * 0.85, ph, 1.1, Kit.pick(rng, palette), Plastic, { collide = false })
			px += w
		end
	end
end

-- A shop aisle: two shelves back to back
function F.aisle(b, x, z, rot, len, height, rng, color)
	local c = b:at(x, 0, z, rot)
	F.shelf(c, 0, -0.9, 0, len, height, rng, color)
	F.shelf(c, 0, 0.9, 180, len, height, rng, color)
end

-- Glass-door drinks fridges against a wall. Doors face -Z.
function F.fridges(b, x, z, rot, doors, rng)
	local c = b:at(x, 0, z, rot)
	local w = 3
	local len = doors * w
	c:box(0, 0, 0.6, len + 0.4, 8, 2.4, Kit.White, Plastic)
	for i = 0, doors - 1 do
		local dx = -len / 2 + w / 2 + i * w
		for level = 0, 3 do
			local y = 0.8 + level * 1.7
			c:box(dx, y, -0.2, w - 0.3, 0.1, 1.4, Kit.Metal, Metal, { collide = false })
			for k = -1, 1 do
				c:cyl(dx + k * 0.8, y + 0.1, -0.3, 1.2, 0.5, Kit.pick(rng, PRODUCT_COLORS), Plastic, { collide = false })
			end
		end
		c:box(dx, 0.4, -0.7, w - 0.15, 7.2, 0.15, Kit.Glass, Glass, { transparency = 0.6, reflect = 0.1 })
		c:box(dx + w / 2 - 0.35, 3, -0.85, 0.15, 2, 0.15, Kit.Metal, Metal, { collide = false })
	end
	c:box(0, 7.4, -0.75, len, 0.6, 0.1, Color3.fromRGB(210, 235, 255), Neon, { collide = false })
end

-- Glass display case on a base. Items: "jewel", "watch", "gun", "pastry",
-- "phone" or "none". Customers stand on the -Z side.
function F.displayCase(b, x, z, rot, len, items, rng, baseColor)
	local c = b:at(x, 0, z, rot)
	local base = baseColor or Kit.White
	c:box(0, 0, 0, len, 2.6, 2.4, base, Wood)
	c:box(0, 2.6, 0, len, 0.1, 2.4, Color3.fromRGB(60, 20, 30), Fabric)
	c:box(0, 2.7, 0, len, 1.3, 2.4, Kit.Glass, Glass, { transparency = 0.75, reflect = 0.2 })
	c:box(0, 4, 0, len + 0.1, 0.1, 2.5, Kit.Silver, Metal, { collide = false })
	if items == "none" then
		return
	end
	local count = math.floor(len / 1.1)
	for i = 0, count - 1 do
		local ix = -len / 2 + 0.6 + i * ((len - 1.2) / math.max(1, count - 1))
		if items == "jewel" then
			local gem = Kit.pick(rng, {
				Color3.fromRGB(240, 50, 70),
				Color3.fromRGB(60, 140, 255),
				Color3.fromRGB(80, 220, 130),
				Color3.fromRGB(240, 240, 255),
			})
			c:box(ix, 2.7, 0, 0.5, 0.6, 0.15, Color3.fromRGB(240, 235, 225), Fabric, { collide = false })
			c:rod(ix, 3.45, 0, 0.12, 0.6, Kit.Gold, Metal, { rot = 90, collide = false })
			c:ball(ix, 3.25, -0.05, 0.25, gem, Glass, { collide = false })
		elseif items == "watch" then
			c:cyl(ix, 2.7, 0, 0.5, 0.35, Kit.Black, Leather, { collide = false })
			c:rod(ix, 3.35, -0.05, 0.12, 0.55, if i % 2 == 0 then Kit.Gold else Kit.Silver, Metal, {
				rot = 90,
				collide = false,
			})
		elseif items == "gun" then
			c:box(ix, 2.75, 0, 0.9, 0.18, 0.3, Kit.Black, Metal, { collide = false })
			c:box(ix + 0.3, 2.75, 0.05, 0.22, 0.18, 0.5, Kit.DarkMetal, Plastic, { rot = 15, collide = false })
		elseif items == "pastry" then
			c:box(ix, 2.7, 0, 0.9, 0.08, 0.9, Kit.White, Plastic, { collide = false })
			c:ball(ix, 3.0, 0, 0.6, Kit.pick(rng, {
				Color3.fromRGB(210, 150, 80),
				Color3.fromRGB(120, 70, 40),
				Color3.fromRGB(240, 200, 210),
				Color3.fromRGB(230, 190, 120),
			}), Plastic, { collide = false })
		elseif items == "phone" then
			c:box(ix, 2.7, 0.2, 0.5, 0.9, 0.08, Kit.Black, Glass, { tilt = -15, collide = false })
			c:box(ix, 2.8, 0.12, 0.4, 0.7, 0.03, Kit.pick(rng, PRODUCT_COLORS), Neon, { tilt = -15, collide = false })
		end
	end
end

-- Clothes rail with hanging shirts. Runs along X.
function F.rack(b, x, z, rot, len, rng)
	local c = b:at(x, 0, z, rot)
	for _, lx in { -len / 2, len / 2 } do
		c:box(lx, 0, 0, 0.2, 5.6, 0.2, Kit.Metal, Metal)
		c:box(lx, 0, 0, 0.2, 0.2, 1.6, Kit.Metal, Metal)
	end
	c:rod(0, 5.5, 0, len, 0.15, Kit.Metal, Metal, { collide = false })
	local hx = -len / 2 + 0.5
	while hx < len / 2 - 0.3 do
		c:box(hx, 2.6, 0, 0.25, 2.8, 1.8, Kit.pick(rng, CLOTH_COLORS), Fabric, { collide = false })
		hx += 0.45
	end
end

-- A clothes shop wall unit with folded stacks and hanging items
function F.clothesWall(b, x, z, rot, len, rng)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0.5, len, 9, 0.3, Kit.LightWood, Wood)
	for _, y in { 1.2, 3 } do
		c:box(0, y, 0, len, 0.2, 1.2, Kit.LightWood, Wood)
		local sx = -len / 2 + 0.8
		while sx < len / 2 - 0.8 do
			c:box(sx, y + 0.2, 0, 1.2, 0.9, 1, Kit.pick(rng, CLOTH_COLORS), Fabric, { collide = false })
			sx += 1.5
		end
	end
	c:rod(0, 7.6, -0.1, len - 0.4, 0.15, Kit.Metal, Metal, { collide = false })
	local hx = -len / 2 + 0.6
	while hx < len / 2 - 0.4 do
		c:box(hx, 5, -0.1, 0.25, 2.5, 1.6, Kit.pick(rng, CLOTH_COLORS), Fabric, { collide = false })
		hx += 0.5
	end
end

-- Shop dummy wearing an outfit
function F.mannequin(b, x, z, rot, top, bottom)
	local c = b:at(x, 0, z, rot)
	local skin = Color3.fromRGB(235, 235, 230)
	c:cyl(0, 0, 0, 0.2, 1.6, Kit.DarkMetal, Metal)
	c:box(0, 0.2, 0, 0.2, 0.6, 0.2, Kit.DarkMetal, Metal)
	c:box(-0.35, 0.8, 0, 0.6, 2.2, 0.7, bottom, Fabric)
	c:box(0.35, 0.8, 0, 0.6, 2.2, 0.7, bottom, Fabric)
	c:box(0, 3, 0, 1.6, 2, 0.8, top, Fabric)
	c:box(-1.05, 3.1, 0, 0.45, 1.9, 0.6, top, Fabric)
	c:box(1.05, 3.1, 0, 0.45, 1.9, 0.6, top, Fabric)
	c:ball(0, 5.6, 0, 1.1, skin, Plastic)
end

-- A tall mirror on a frame
function F.mirror(b, x, y, z, rot, w, h, frame)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0, w + 0.4, h + 0.4, 0.2, frame or Kit.Gold, Metal, { collide = false })
	c:box(0, 0.2, -0.12, w, h, 0.05, Color3.fromRGB(210, 225, 235), Glass, { reflect = 0.6, collide = false })
end

-- Wall art
function F.picture(b, x, y, z, rot, w, h, color, frame)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0, w + 0.3, h + 0.3, 0.15, frame or Kit.Black, Wood, { collide = false })
	c:box(0, 0.15, -0.09, w, h, 0.03, color, Plastic, { collide = false })
	c:box(-w / 4, 0.15 + h * 0.2, -0.11, w / 3, h / 3, 0.02, color:Lerp(Color3.new(1, 1, 1), 0.4), Plastic, {
		collide = false,
	})
end

-- A flat screen TV. Screen faces -Z.
function F.tv(b, x, y, z, rot, w, h, screen)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0, w, h, 0.25, Kit.Black, Plastic, { collide = false })
	c:box(0, 0.15, -0.14, w - 0.3, h - 0.3, 0.03, screen or Color3.fromRGB(70, 140, 220), Neon, { collide = false })
end

function F.rug(b, x, z, sx, sz, color, border)
	b:box(x, 0, z, sx, 0.06, sz, border or color:Lerp(Color3.new(0, 0, 0), 0.3), Fabric, { collide = false })
	b:box(x, 0.06, z, sx - 0.8, 0.02, sz - 0.8, color, Fabric, { collide = false })
end

function F.plant(b, x, z, size)
	local s = size or 1
	b:cyl(x, 0, z, 1.6 * s, 1.6 * s, Color3.fromRGB(190, 110, 70), Enum.Material.Slate)
	b:cyl(x, 1.6 * s, z, 0.15, 1.4 * s, Color3.fromRGB(70, 50, 35), Enum.Material.Ground, { collide = false })
	b:ball(x, 3.2 * s, z, 2.6 * s, Color3.fromRGB(60, 140, 70), Enum.Material.Grass, { collide = false })
	b:ball(x + 0.5 * s, 4.2 * s, z - 0.3 * s, 1.8 * s, Color3.fromRGB(80, 160, 80), Enum.Material.Grass, { collide = false })
end

-- Tall indoor palm in a big pot
function F.palm(b, x, z, height)
	local h = height or 8
	b:cyl(x, 0, z, 1.8, 2.2, Kit.White, Marble)
	b:cyl(x, 1.8, z, h - 2, 0.5, Color3.fromRGB(130, 100, 70), Wood)
	for i = 0, 5 do
		local a = math.rad(i * 60)
		b:box(x + math.cos(a) * 1.6, h - 0.4, z + math.sin(a) * 1.6, 3.6, 0.15, 0.9, Color3.fromRGB(60, 150, 70), Enum.Material.Grass, {
			rot = -i * 60,
			roll = -20,
			collide = false,
		})
	end
end

function F.column(b, x, z, height, color)
	b:box(x, 0, z, 2.6, 0.6, 2.6, color, Marble)
	b:cyl(x, 0.6, z, height - 1.2, 2, color, Marble)
	b:box(x, height - 0.6, z, 2.6, 0.6, 2.6, color, Marble)
end

-- Elevator doors on a wall. Doors face -Z.
function F.elevator(b, x, z, rot, frame)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 6, 10, 0.4, frame or Kit.DarkMetal, Metal)
	c:box(-1.2, 0, -0.25, 2.3, 8.4, 0.2, Kit.Silver, Metal, { reflect = 0.2 })
	c:box(1.2, 0, -0.25, 2.3, 8.4, 0.2, Kit.Silver, Metal, { reflect = 0.2 })
	c:box(3.6, 4, -0.25, 0.4, 0.8, 0.1, Kit.DarkMetal, Metal, { collide = false })
	c:ball(3.6, 4.4, -0.32, 0.25, Color3.fromRGB(255, 200, 80), Neon, { collide = false })
	c:box(0, 8.8, -0.25, 1.6, 0.7, 0.1, Kit.Black, Plastic, { collide = false })
	c:box(0, 8.9, -0.31, 0.8, 0.5, 0.02, Color3.fromRGB(255, 120, 40), Neon, { collide = false })
end

-- Queue posts with a rope. Runs along X.
function F.stanchions(b, x, z, rot, len, ropeColor)
	local c = b:at(x, 0, z, rot)
	local posts = math.max(2, math.floor(len / 4) + 1)
	for i = 0, posts - 1 do
		local px = -len / 2 + i * len / (posts - 1)
		c:cyl(px, 0, 0, 0.2, 1, Kit.Gold, Metal)
		c:cyl(px, 0, 0, 3.2, 0.3, Kit.Gold, Metal)
	end
	c:rod(0, 2.8, 0, len, 0.2, ropeColor or Color3.fromRGB(150, 20, 40), Fabric, { collide = false })
end

function F.atm(b, x, z, rot, brand)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 2.6, 6, 2, Color3.fromRGB(40, 60, 90), Metal)
	c:box(0, 3, -1.05, 1.8, 1.4, 0.1, Color3.fromRGB(90, 170, 240), Neon, { collide = false })
	c:box(0, 2.2, -1.2, 1.8, 0.6, 0.4, Kit.DarkMetal, Metal, { collide = false })
	c:sign(0, 4.8, -1.06, 2.4, 0.9, brand or "ATM", { bg = Color3.fromRGB(240, 190, 40), fg = Kit.Black })
end

-- A simple parked car for showrooms and garages. Front faces -Z.
function F.car(b, x, z, rot, color, style)
	local c = b:at(x, 0, z, rot)
	local tall = style == "suv"
	local low = style == "sport"
	local bodyH = if tall then 2.4 elseif low then 1.4 else 1.8
	local base = 0.9
	c:box(0, base, 0, 7, bodyH, 14, color, Enum.Material.SmoothPlastic, { reflect = 0.15 })
	local cabinH = if low then 2.2 elseif tall then 3.2 else 2.8
	c:box(0, base + bodyH, 1, 6.4, cabinH, if low then 5.5 else 7, Color3.fromRGB(40, 50, 60), Glass, {
		transparency = 0.25,
		reflect = 0.3,
	})
	c:box(0, base + bodyH + cabinH, 1, 6.5, 0.25, if low then 5.4 else 6.8, color, Plastic)
	for _, sx in { -2.4, 2.4 } do
		c:box(sx, base + bodyH - 0.8, -7.05, 1.4, 0.5, 0.15, Color3.fromRGB(255, 250, 220), Neon, { collide = false })
		c:box(sx, base + bodyH - 0.8, 7.05, 1.4, 0.5, 0.15, Color3.fromRGB(220, 30, 30), Neon, { collide = false })
	end
	for _, wx in { -3.3, 3.3 } do
		for _, wz in { -4.5, 4.5 } do
			c:rod(wx, 1.4, wz, 1, 2.8, Kit.Black, Plastic)
			c:rod(wx + (if wx > 0 then 0.06 else -0.06), 1.4, wz, 1, 1.6, Kit.Silver, Metal, { collide = false })
		end
	end
end

-- Round turntable stage for showroom cars
function F.podium(b, x, z, diameter, color)
	b:cyl(x, 0, z, 0.6, diameter, color or Kit.White, Marble)
	b:cyl(x, 0.6, z, 0.05, diameter - 0.6, Color3.fromRGB(200, 230, 255), Neon, { collide = false })
end

-- Laundry machines. Door faces -Z.
function F.washer(b, x, z, rot, stacked)
	local c = b:at(x, 0, z, rot)
	local h = if stacked then 7.6 else 3.8
	c:box(0, 0, 0, 3.4, h, 3, Kit.White, Plastic)
	local levels = if stacked then 2 else 1
	for i = 0, levels - 1 do
		c:rod(0, 1.9 + i * 3.8, -1.55, 0.2, 2.2, Kit.Metal, Metal, { rot = 90, collide = false })
		c:rod(0, 1.9 + i * 3.8, -1.6, 0.1, 1.8, Color3.fromRGB(150, 190, 220), Glass, { rot = 90, collide = false })
		c:box(1.1, 3.2 + i * 3.8, -1.52, 0.6, 0.3, 0.05, Color3.fromRGB(80, 220, 120), Neon, { collide = false })
	end
end

-- Arcade cabinet; screen faces -Z
function F.arcade(b, x, z, rot, color)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 2.6, 6.4, 2.4, color, Plastic)
	c:box(0, 3.2, -1.3, 2.4, 0.4, 1, Kit.Black, Plastic, { tilt = 15 })
	c:ball(-0.5, 3.75, -1.5, 0.35, Color3.fromRGB(240, 40, 40), Plastic, { collide = false })
	c:ball(0.3, 3.7, -1.4, 0.25, Color3.fromRGB(60, 200, 255), Plastic, { collide = false })
	c:box(0, 3.8, -1.21, 2.1, 1.8, 0.05, Color3.fromRGB(90, 255, 200), Neon, { collide = false })
	c:box(0, 5.8, -1.21, 2.3, 0.5, 0.05, color:Lerp(Color3.new(1, 1, 1), 0.5), Neon, { collide = false })
end

-- Gym equipment ---------------------------------------------------------------------------

function F.treadmill(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0.5, 2.6, 0.7, 6, Kit.DarkMetal, Metal)
	c:box(0, 0.7, 0.5, 2.2, 0.05, 5.6, Kit.Black, Fabric, { collide = false })
	for _, sx in { -1.2, 1.2 } do
		c:box(sx, 0.7, -2.2, 0.2, 4, 0.2, Kit.Metal, Metal)
	end
	c:box(0, 4.4, -2.3, 2.6, 0.8, 0.6, Kit.Black, Plastic)
	c:box(0, 4.6, -2.0, 1.4, 0.5, 0.05, Color3.fromRGB(80, 200, 255), Neon, { collide = false })
end

function F.weightBench(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 1.6, 1.8, 6, Kit.DarkMetal, Metal)
	c:box(0, 1.8, 0, 1.4, 0.4, 5.6, Kit.Black, Leather)
	for _, sx in { -1.8, 1.8 } do
		c:box(sx, 0, -2, 0.3, 4.6, 0.3, Kit.Metal, Metal)
	end
	c:rod(0, 4.5, -2, 8, 0.25, Kit.Silver, Metal, { collide = false })
	for _, sx in { -3.4, 3.4 } do
		c:rod(sx, 4.5, -2, 0.5, 2.2, Kit.Black, Metal, { collide = false })
	end
end

function F.dumbbellRack(b, x, z, rot, len)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, len, 2.2, 1.8, Kit.DarkMetal, Metal)
	local n = math.floor(len / 1.2)
	for i = 0, n - 1 do
		local dx = -len / 2 + 0.6 + i * 1.2
		c:rod(dx, 2.6, 0, 0.9, 0.2, Kit.Silver, Metal, { rot = 90, collide = false })
		c:rod(dx, 2.6, -0.5, 0.3, 0.7, Kit.Black, Metal, { rot = 90, collide = false })
		c:rod(dx, 2.6, 0.5, 0.3, 0.7, Kit.Black, Metal, { rot = 90, collide = false })
	end
end

-- Medical --------------------------------------------------------------------------------

function F.hospitalBed(b, x, z, rot, curtainColor)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 3.4, 2.4, 7, Kit.Metal, Metal)
	c:box(0, 2.4, 0, 3.2, 0.6, 6.8, Kit.White, Fabric)
	c:box(0, 3, 2.6, 2.4, 0.5, 1.4, Kit.White, Fabric)
	c:box(0, 3, -0.5, 3.1, 0.2, 4, Color3.fromRGB(150, 190, 220), Fabric, { collide = false })
	c:box(0, 2.4, 3.5, 3.4, 2.4, 0.3, Kit.Metal, Metal)
	-- drip stand and monitor
	c:cyl(2.3, 0, 2.8, 7, 0.15, Kit.Metal, Metal, { collide = false })
	c:box(2.3, 6, 2.8, 0.6, 1, 0.3, Color3.fromRGB(220, 240, 255), Glass, { transparency = 0.3, collide = false })
	c:box(-2.4, 0, 3, 1.2, 5, 1.2, Kit.White, Plastic)
	c:box(-2.4, 5, 3, 1.6, 1.2, 0.3, Kit.Black, Plastic, { collide = false })
	c:box(-2.4, 5.2, 2.83, 1.3, 0.8, 0.05, Color3.fromRGB(70, 230, 120), Neon, { collide = false })
	if curtainColor then
		c:box(-3.4, 0.8, 0, 0.15, 7.4, 8, curtainColor, Fabric, { transparency = 0.05 })
		c:rod(-3.4, 8.4, 0, 8, 0.15, Kit.Metal, Metal, { rot = 90, collide = false })
	end
end

function F.wheelchair(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 1.6, 0, 2, 0.3, 2, Kit.Black, Fabric)
	c:box(0, 1.9, 0.9, 2, 2, 0.2, Kit.Black, Fabric)
	for _, sx in { -1.15, 1.15 } do
		c:rod(sx, 1.4, 0.3, 0.15, 2.6, Kit.Metal, Metal, { collide = false })
	end
end

-- Lockers along X, doors facing -Z
function F.lockers(b, x, z, rot, count, color)
	local c = b:at(x, 0, z, rot)
	local w = 1.6
	for i = 0, count - 1 do
		local lx = -(count * w) / 2 + w / 2 + i * w
		c:box(lx, 0, 0, w - 0.08, 7, 1.8, color, Metal)
		c:box(lx + 0.4, 3.4, -0.92, 0.12, 0.8, 0.08, Kit.Silver, Metal, { collide = false })
		for v = 0, 2 do
			c:box(lx, 5.6 + v * 0.3, -0.92, 0.8, 0.08, 0.06, Kit.DarkMetal, Metal, { collide = false })
		end
	end
end

-- Jail cell: a box of bars with a bunk. Open side (bars) faces -Z.
function F.cell(b, x, z, rot, w, d, height)
	local c = b:at(x, 0, z, rot)
	local h = height or 10
	local bar = Color3.fromRGB(90, 95, 100)
	-- front bars
	local n = math.floor(w / 0.8)
	for i = 0, n do
		c:cyl(-w / 2 + i * (w / n), 0, -d / 2, h, 0.25, bar, Metal)
	end
	c:box(0, h - 0.4, -d / 2, w, 0.4, 0.4, bar, Metal)
	c:box(0, 3.5, -d / 2, w, 0.3, 0.3, bar, Metal, { collide = false })
	-- side walls
	c:box(-w / 2, 0, 0, 0.5, h, d, Color3.fromRGB(170, 170, 165), Enum.Material.Concrete)
	c:box(w / 2, 0, 0, 0.5, h, d, Color3.fromRGB(170, 170, 165), Enum.Material.Concrete)
	-- bunk and toilet
	c:box(0, 1.8, d / 2 - 1.6, w - 1, 0.4, 2.8, Kit.Metal, Metal)
	c:box(0, 2.2, d / 2 - 1.6, w - 1.4, 0.3, 2.4, Color3.fromRGB(200, 160, 110), Fabric)
	c:box(-w / 2 + 1, 0, -0.5, 1.2, 1.6, 1.6, Kit.Silver, Metal)
end

-- Fast-food fittings ---------------------------------------------------------------------

function F.menuBoard(b, x, y, z, rot, w, title, lines, bg, fg)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0.2, w + 0.4, 4.4, 0.2, Kit.Black, Plastic, { collide = false })
	c:sign(0, 3.2, 0, w, 1.1, title, { bg = bg, fg = fg, glow = true, font = Enum.Font.GothamBlack })
	c:sign(0, 0.2, 0, w, 3, lines, { bg = Kit.Black, fg = Kit.White, glow = true, font = Enum.Font.Gotham })
end

function F.fryer(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 3, 3.4, 2.4, Kit.Silver, Metal)
	c:box(-0.7, 3.4, 0, 1.2, 0.1, 1.8, Color3.fromRGB(200, 150, 40), Glass, { collide = false })
	c:box(0.7, 3.4, 0, 1.2, 0.1, 1.8, Color3.fromRGB(200, 150, 40), Glass, { collide = false })
end

function F.coffeeMachine(b, x, y, z, rot)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0, 2.6, 1.8, 1.4, Kit.Silver, Metal, { reflect = 0.2 })
	c:box(0, 1.8, 0, 2.6, 0.3, 1.4, Kit.Black, Metal)
	c:box(-0.6, 0.5, -0.75, 0.3, 0.5, 0.3, Kit.Black, Metal, { collide = false })
	c:box(0.6, 0.5, -0.75, 0.3, 0.5, 0.3, Kit.Black, Metal, { collide = false })
	c:cyl(-0.6, 0, -0.75, 0.4, 0.35, Kit.White, Plastic, { collide = false })
end

-- Bar fittings: a back bar with shelves of bottles. Faces -Z.
function F.backBar(b, x, z, rot, len, rng, light)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0.4, len, 3.4, 1.6, Kit.Wood, Wood)
	c:box(0, 3.4, 1.1, len, 6, 0.2, Color3.fromRGB(40, 30, 25), Wood)
	c:box(0, 3.45, 1.0, len, 6, 0.05, Color3.fromRGB(200, 210, 220), Glass, { reflect = 0.4, collide = false })
	local bottleColors = {
		Color3.fromRGB(150, 90, 30),
		Color3.fromRGB(60, 130, 70),
		Color3.fromRGB(220, 220, 230),
		Color3.fromRGB(120, 30, 40),
		Color3.fromRGB(200, 160, 60),
	}
	for _, y in { 4.4, 6.4 } do
		c:box(0, y, 0.7, len, 0.15, 0.9, light or Color3.fromRGB(255, 180, 90), Neon, { collide = false })
		local bx = -len / 2 + 0.4
		while bx < len / 2 - 0.3 do
			local h = rng:NextNumber(1, 1.5)
			c:cyl(bx, y + 0.15, 0.7, h, 0.35, Kit.pick(rng, bottleColors), Glass, { transparency = 0.15, collide = false })
			bx += 0.55
		end
	end
end

function F.poolTable(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	for _, lx in { -2.6, 2.6 } do
		for _, lz in { -4.6, 4.6 } do
			c:box(lx, 0, lz, 0.7, 2.6, 0.7, Kit.Wood, Wood)
		end
	end
	c:box(0, 2.6, 0, 6.4, 0.6, 11, Kit.Wood, Wood)
	c:box(0, 3.2, 0, 5.4, 0.1, 10, Color3.fromRGB(30, 120, 70), Fabric, { collide = false })
	local ballColors = { Kit.White, Color3.fromRGB(240, 200, 40), Color3.fromRGB(40, 70, 200), Color3.fromRGB(200, 40, 40), Kit.Black }
	for i, color in ballColors do
		c:ball(-1 + (i % 3) * 0.5, 3.55, -2 + i * 0.4, 0.4, color, Plastic, { collide = false })
	end
	c:box(0, 3.9, 0, 0.12, 0.12, 6, Color3.fromRGB(200, 170, 120), Wood, { rot = 25, collide = false })
end

-- Hanging lamp over a table or bar
function F.pendant(b, x, ceiling, z, drop, color)
	b:box(x, ceiling - drop, z, 0.08, drop, 0.08, Kit.Black, Plastic, { collide = false })
	local shade = b:cyl(x, ceiling - drop - 0.8, z, 0.8, 1.4, Kit.Black, Metal, { collide = false })
	local bulb = b:ball(x, ceiling - drop - 0.85, z, 0.7, color or Kit.WarmLight, Neon, { collide = false })
	return shade, bulb
end

function F.waterCooler(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 1.4, 3.4, 1.4, Kit.White, Plastic)
	c:cyl(0, 3.4, 0, 1.8, 1.2, Color3.fromRGB(140, 200, 240), Glass, { transparency = 0.3 })
end

function F.filingCabinet(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 1.8, 4.4, 2.2, Color3.fromRGB(120, 125, 130), Metal)
	for i = 0, 2 do
		c:box(0, 0.7 + i * 1.4, -1.12, 0.8, 0.15, 0.08, Kit.Silver, Metal, { collide = false })
	end
end

function F.bookcase(b, x, z, rot, len, rng, color)
	local c = b:at(x, 0, z, rot)
	local col = color or Kit.Wood
	local h = 8
	c:box(0, 0, 0.6, len, h, 0.2, col, Wood)
	c:box(-len / 2, 0, 0, 0.3, h, 1.4, col, Wood)
	c:box(len / 2, 0, 0, 0.3, h, 1.4, col, Wood)
	local bookColors = {
		Color3.fromRGB(150, 40, 40),
		Color3.fromRGB(40, 70, 130),
		Color3.fromRGB(50, 110, 70),
		Color3.fromRGB(200, 170, 90),
		Color3.fromRGB(90, 60, 40),
		Color3.fromRGB(220, 210, 190),
	}
	for level = 0, 4 do
		local y = 0.2 + level * 1.6
		c:box(0, y, 0, len, 0.15, 1.4, col, Wood)
		local bx = -len / 2 + 0.3
		while bx < len / 2 - 0.4 do
			local w = rng:NextNumber(0.2, 0.4)
			local bh = rng:NextNumber(0.9, 1.3)
			c:box(bx + w / 2, y + 0.15, 0.05, w, bh, 1.1, Kit.pick(rng, bookColors), Plastic, { collide = false })
			bx += w + 0.02
		end
	end
end

-- Barber chair, faces -Z (toward a mirror)
function F.barberChair(b, x, z, rot, color)
	local c = b:at(x, 0, z, rot)
	c:cyl(0, 0, 0, 0.3, 2.2, Kit.Silver, Metal)
	c:cyl(0, 0.3, 0, 1.4, 0.6, Kit.Silver, Metal)
	c:box(0, 1.7, 0, 2.4, 0.7, 2.4, color, Leather)
	c:box(0, 2.4, 1.1, 2.4, 3, 0.5, color, Leather)
	c:box(-1.3, 2.4, 0, 0.3, 0.8, 2.2, color, Leather)
	c:box(1.3, 2.4, 0, 0.3, 0.8, 2.2, color, Leather)
	c:box(0, 0.5, -1.6, 1.6, 0.2, 1, Kit.Silver, Metal, { tilt = 20 })
end

-- Spinning-stripe barber pole for outside the shop
function F.barberPole(b, x, y, z)
	b:cyl(x, y, z, 0.3, 1.1, Kit.Silver, Metal)
	b:cyl(x, y + 0.3, z, 3, 0.8, Kit.White, Glass)
	for i = 0, 3 do
		b:cyl(x, y + 0.4 + i * 0.7, z, 0.25, 0.85, if i % 2 == 0 then Color3.fromRGB(220, 30, 40) else Color3.fromRGB(40, 70, 200), Plastic, {
			collide = false,
		})
	end
	b:ball(x, y + 3.6, z, 0.9, Kit.Silver, Metal)
end

-- Bank vault door (round) on a wall, facing -Z
function F.vaultDoor(b, x, z, rot)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0.3, 12, 11, 1.4, Color3.fromRGB(110, 112, 118), Metal)
	c:rod(0, 5.4, -0.5, 1, 9, Kit.Silver, Metal, { rot = 90, reflect = 0.2 })
	c:rod(0, 5.4, -1.1, 0.4, 7, Color3.fromRGB(170, 175, 185), Metal, { rot = 90, collide = false })
	c:rod(0, 5.4, -1.4, 0.5, 1.4, Kit.DarkMetal, Metal, { rot = 90, collide = false })
	for i = 0, 2 do
		c:box(0, 5.4, -1.6, 4, 0.3, 0.3, Kit.Silver, Metal, { roll = i * 60, collide = false })
	end
	c:box(0, 0, -1.4, 9, 0.6, 1.2, Kit.DarkMetal, Metal)
end

-- Wall of safe deposit boxes facing -Z
function F.depositBoxes(b, x, z, rot, len, height)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, len, height, 1, Color3.fromRGB(160, 140, 90), Metal, { reflect = 0.1 })
	local cols = math.floor(len / 1.4)
	local rows = math.floor(height / 1.1)
	for i = 0, cols - 1 do
		for j = 0, rows - 1 do
			c:box(-len / 2 + 0.7 + i * 1.4, 0.3 + j * 1.1, -0.52, 0.2, 0.2, 0.06, Kit.DarkMetal, Metal, { collide = false })
		end
	end
end

-- Gun shop wall rack with long guns, faces -Z
function F.gunRack(b, x, y, z, rot, len)
	local c = b:at(x, y, z, rot)
	c:box(0, 0, 0.2, len, 5, 0.3, Color3.fromRGB(70, 75, 60), Fabric, { collide = false })
	local n = math.floor(len / 1.3)
	for i = 0, n - 1 do
		local gx = -len / 2 + 0.7 + i * 1.3
		c:box(gx, 0.4, 0, 0.25, 4.2, 0.2, Kit.Black, Metal, { collide = false })
		c:box(gx, 0.4, -0.05, 0.4, 1.4, 0.25, Color3.fromRGB(110, 75, 45), Wood, { collide = false })
	end
end

-- Shooting lane with a paper target at the far end (+Z)
function F.rangeLane(b, x, z, rot, len)
	local c = b:at(x, 0, z, rot)
	c:box(-2.4, 0, len / 2, 0.3, 7, len, Color3.fromRGB(120, 120, 115), Enum.Material.Concrete)
	c:box(0, 0, 0, 4.4, 3.2, 1.2, Color3.fromRGB(90, 95, 80), Wood)
	c:box(0, 7.6, len / 2, 0.1, 0.1, len, Kit.Metal, Metal, { collide = false })
	c:box(0, 3, len - 1, 2.2, 3, 0.05, Kit.White, Plastic, { collide = false })
	c:rod(0, 4.5, len - 1.04, 0.03, 1.6, Kit.Black, Plastic, { rot = 90, collide = false })
	c:box(0, 4.3, len - 1.05, 0.5, 0.5, 0.02, Color3.fromRGB(200, 30, 30), Plastic, { collide = false })
end

-- Tattoo chair (tilted lounge chair) facing -Z
function F.lounger(b, x, z, rot, color)
	local c = b:at(x, 0, z, rot)
	c:box(0, 0, 0, 1.6, 1.8, 3, Kit.DarkMetal, Metal)
	c:box(0, 1.8, -0.5, 2.6, 0.5, 4, color, Leather)
	c:box(0, 2.4, 1.9, 2.6, 0.5, 3, color, Leather, { tilt = 40 })
end

-- Small rolling cart / side table
function F.sideTable(b, x, z, color)
	b:box(x, 0, z, 1.6, 2.4, 1.6, color or Kit.White, Plastic)
end

function F.trashCan(b, x, z, color)
	b:cyl(x, 0, z, 2.2, 1.4, color or Kit.DarkMetal, Metal)
	b:cyl(x, 2.2, z, 0.2, 1.5, Kit.Black, Metal, { collide = false })
end

function F.flowerBucket(b, x, z, rng)
	b:cyl(x, 0, z, 1.4, 1.2, Kit.Silver, Metal)
	for i = 1, 5 do
		local a = math.rad(i * 72)
		b:ball(x + math.cos(a) * 0.35, 1.9 + rng:NextNumber(0, 0.4), z + math.sin(a) * 0.35, 0.6, Kit.pick(rng, {
			Color3.fromRGB(240, 70, 100),
			Color3.fromRGB(250, 200, 60),
			Color3.fromRGB(250, 250, 250),
			Color3.fromRGB(180, 90, 220),
			Color3.fromRGB(250, 130, 60),
		}), Plastic, { collide = false })
	end
end

return F
