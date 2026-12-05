-- Insides of shops, banks and offices.
--
-- Each function gets a builder whose y = 0 is the shop floor, the
-- building's width W and depth D, and ctx with:
--   hx, hz   half the room size (inner walls are at x = +-hx, z = +-hz)
--   ceiling  height of the ceiling
--   rng      random numbers (same every time for the same city seed)
--   outside  a builder at pavement level for things outside the front
-- The front door is at x = ctx.doorX on the -Z wall; keep that path clear.

local Kit = require(script.Parent.Parent.Kit)
local F = require(script.Parent.Parent.Furniture)

local M = {}

local Marble = Enum.Material.Marble
local Wood = Enum.Material.Wood
local Metal = Enum.Material.Metal
local Glass = Enum.Material.Glass
local Neon = Enum.Material.Neon
local Fabric = Enum.Material.Fabric
local Plastic = Enum.Material.SmoothPlastic

local function hangingSign(b, x, y, z, w, text, bg, fg, rot)
	local c = b:at(x, y, z, rot or 0)
	c:box(-w / 2 + 0.5, 1.2, 0, 0.08, 3, 0.08, Kit.Black, Metal, { collide = false })
	c:box(w / 2 - 0.5, 1.2, 0, 0.08, 3, 0.08, Kit.Black, Metal, { collide = false })
	c:sign(0, 0, 0, w, 1.3, text, { bg = bg, fg = fg })
end
M.hangingSign = hangingSign

-- BANK -------------------------------------------------------------------------------

function M.Bank(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local wood = Color3.fromRGB(95, 60, 40)
	-- teller counter with glass screens
	local counterZ = hz - 9
	local len = 2 * hx - 10
	local cx = -hx + len / 2
	F.counter(b, cx, counterZ, 0, len, wood, Color3.fromRGB(235, 230, 220))
	b:box(cx, 3.7, counterZ - 0.6, len, 4.5, 0.15, Kit.Glass, Glass, { transparency = 0.7, reflect = 0.2 })
	local windows = math.max(2, math.floor(len / 7))
	for i = 1, windows do
		local tx = -hx + i * len / (windows + 1)
		F.computer(b, tx, 3.7, counterZ + 0.3, 0)
		F.officeChair(b, tx, counterZ + 3, 180, Color3.fromRGB(40, 40, 50))
		b:box(tx - 3.4, 3.7, counterZ - 0.6, 0.3, 4.5, 0.4, Kit.Gold, Metal)
		hangingSign(b, tx, ceil - 3.2, counterZ - 1.2, 4.5, "TELLER " .. i, Color3.fromRGB(20, 40, 70), Kit.Gold)
	end
	-- vault and safe deposit boxes behind the counter
	F.vaultDoor(b, hx - 9, hz - 0.9, 0)
	F.depositBoxes(b, -hx / 2, hz - 0.7, 0, math.min(14, hx), 8)
	-- queue
	F.stanchions(b, cx, counterZ - 7, 0, math.min(16, len - 4))
	F.stanchions(b, cx, counterZ - 11, 0, math.min(16, len - 4))
	-- manager desks on the left
	for _, z in { -hz + 9, -hz + 17 } do
		F.desk(b, -hx + 4.5, z, -90, wood, Color3.fromRGB(40, 40, 50))
		F.chair(b, -hx + 8.8, z - 1.2, 90, Color3.fromRGB(120, 30, 40))
		F.chair(b, -hx + 8.8, z + 1.2, 90, Color3.fromRGB(120, 30, 40))
	end
	-- waiting area on the right
	F.sofa(b, hx - 2.2, -hz + 9, 90, Color3.fromRGB(120, 30, 40), 8)
	F.table(b, hx - 6.5, -hz + 9, 0, 3, 5, wood, 1.6)
	F.plant(b, hx - 2.5, -hz + 3)
	F.plant(b, -hx + 2.5, -hz + 3)
	F.rug(b, 0, -hz + 9, 10, 10, Color3.fromRGB(130, 30, 40))
	b:sign(0, ceil - 3.4, hz - 0.5, 16, 2, ctx.name, { fg = Kit.Gold, font = Enum.Font.Garamond, pps = 40 })
	-- chandelier
	b:box(0, ceil - 1.2, -hz + 9, 0.15, 1.2, 0.15, Kit.Gold, Metal, { collide = false })
	b:cyl(0, ceil - 1.8, -hz + 9, 0.6, 3.6, Kit.Gold, Metal, { collide = false })
	for i = 0, 5 do
		local a = math.rad(i * 60)
		b:ball(math.cos(a) * 1.6, ceil - 2.1, -hz + 9 + math.sin(a) * 1.6, 0.6, Kit.WarmLight, Neon, { collide = false })
	end
	-- cash machine outside
	F.atm(ctx.outside, W / 2 - 4, -D / 2 - 1.1, 0, "CASH")
	-- a couple of security cameras
	for _, x in { -hx + 0.6, hx - 0.6 } do
		b:box(x, ceil - 1.5, -hz + 0.6, 0.6, 0.6, 1.2, Kit.White, Plastic, { collide = false })
	end
	local _ = rng
end

-- OFFICE LOBBY ---------------------------------------------------------------------------

function M.Office(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local accent = ctx.spec.accent or Color3.fromRGB(40, 110, 160)
	-- feature wall with the company name, elevators behind it
	b:box(0, 0, 6, 18, 11, 0.8, accent, Plastic)
	b:sign(0, 6.5, 5.5, 16, 2.6, ctx.name, { fg = Kit.White, font = Enum.Font.GothamBlack, pps = 40 })
	b:lamp(0, ceil, 4, { sx = 16, sz = 0.6, color = Kit.CoolLight })
	for _, x in { -10, 0, 10 } do
		if math.abs(x) + 4 < hx then
			F.elevator(b, x, hz - 0.4, 0)
		end
	end
	-- reception
	F.counter(b, 0, 1, 0, 11, Kit.White, Color3.fromRGB(40, 40, 45))
	F.computer(b, -2.5, 3.7, 1.4, 0)
	F.computer(b, 2.5, 3.7, 1.4, 0)
	F.officeChair(b, -2.5, 3.6, 180)
	F.officeChair(b, 2.5, 3.6, 180)
	-- security gates
	for _, x in { -hx + 4, -hx + 8, hx - 8, hx - 4 } do
		if math.abs(x) > 10 then
			b:box(x, 0, 6, 0.8, 3.4, 3, Kit.Silver, Metal)
			b:box(x, 3.2, 4.4, 0.6, 0.2, 0.4, Color3.fromRGB(60, 220, 120), Neon, { collide = false })
		end
	end
	-- waiting area (left)
	F.rug(b, -hx + 8, -hz + 10, 12, 10, Color3.fromRGB(70, 75, 85))
	F.sofa(b, -hx + 2.2, -hz + 10, -90, Color3.fromRGB(60, 60, 70), 8)
	F.sofa(b, -hx + 8, -hz + 5, 180, Color3.fromRGB(60, 60, 70), 6)
	F.table(b, -hx + 8, -hz + 10, 0, 4, 4, Color3.fromRGB(30, 30, 30), 1.6)
	F.palm(b, -hx + 2.6, -hz + 2.6, 9)
	-- glass meeting room (right)
	local mx, mz = hx - 8, -hz + 10
	b:box(mx - 7, 0, mz, 0.3, 10, 14, Kit.Glass, Glass, { transparency = 0.6, reflect = 0.15 })
	b:box(mx, 0, mz + 7, 14, 10, 0.3, Kit.Glass, Glass, { transparency = 0.6, reflect = 0.15 })
	b:box(mx - 7, 10, mz, 0.4, ceil - 10, 14, Kit.White, Plastic)
	b:box(mx, 10, mz + 7, 14, ceil - 10, 0.4, Kit.White, Plastic)
	F.table(b, mx + 0.5, mz, 0, 4, 8, Color3.fromRGB(60, 45, 35))
	for _, z in { -2, 2 } do
		F.officeChair(b, mx - 2.5, mz + z, -90)
		F.officeChair(b, mx + 3.5, mz + z, 90)
	end
	F.tv(b, mx + 6.8, 4, mz, 90, 6, 3.5)
	F.waterCooler(b, hx - 2, 6, 0)
	F.palm(b, 10, 9, 8)
	F.palm(b, -10, 9, 8)
	local _ = rng
end

-- Small professional office (law firm, real estate, insurance)
function M.SmallOffice(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local wood = Color3.fromRGB(90, 60, 40)
	F.counter(b, 0, -hz + 12, 0, 10, wood, Kit.White)
	F.computer(b, 0, 3.7, -hz + 12.3, 0)
	F.officeChair(b, 0, -hz + 14.8, 180)
	b:sign(0, 7.5, -hz + 13.8, 12, 2, ctx.name, { fg = Kit.Gold, font = Enum.Font.Garamond, pps = 40 })
	b:box(0, 0, -hz + 14.2, 14, 11, 0.4, Color3.fromRGB(70, 45, 35), Wood)
	-- waiting chairs
	for i = 0, 2 do
		F.chair(b, -hx + 2, -hz + 4 + i * 2.6, -90, Color3.fromRGB(40, 60, 90))
	end
	F.plant(b, hx - 2.5, -hz + 2.5)
	-- private offices behind
	for _, side in { -1, 1 } do
		local ox = side * hx / 2
		F.desk(b, ox, hz - 5, 0, wood)
		F.chair(b, ox - 1.5, hz - 10, 0, Color3.fromRGB(90, 30, 35))
		F.chair(b, ox + 1.5, hz - 10, 0, Color3.fromRGB(90, 30, 35))
		F.bookcase(b, ox, hz - 0.9, 0, math.min(10, hx - 4), rng, wood)
		F.picture(b, side * (hx - 0.3), 5, hz - 8, side * 90, 4, 3, Color3.fromRGB(70, 110, 150))
	end
	F.filingCabinet(b, -hx + 1.5, -hz + 14, -90)
	F.filingCabinet(b, -hx + 1.5, -hz + 16.5, -90)
	F.waterCooler(b, hx - 1.5, -hz + 12, 90)
	local _ = ceil
end

-- JEWELLERY & WATCH SHOP -------------------------------------------------------------------

function M.Jewelry(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local focus = ctx.spec.focus or "jewel"
	local other = if focus == "watch" then "jewel" else "watch"
	local base = Color3.fromRGB(30, 30, 35)
	-- back row of cases with staff behind
	F.displayCase(b, 0, hz - 7, 0, 2 * hx - 16, focus, rng, base)
	-- side cases
	F.displayCase(b, -hx + 2.4, -2, -90, 14, other, rng, base)
	F.displayCase(b, hx - 2.4, -2, 90, 14, focus, rng, base)
	-- centre island
	F.displayCase(b, -4, 0, 0, 7, focus, rng, base)
	F.displayCase(b, 4, 0, 180, 7, other, rng, base)
	-- lit wall cabinets on the back wall
	for i = -2, 2 do
		local x = i * 6
		if math.abs(x) + 3 < hx then
			b:box(x, 3, hz - 0.9, 4.6, 7, 1.2, base, Wood)
			b:box(x, 3.4, hz - 1.45, 4.2, 6.2, 0.1, Kit.Glass, Glass, { transparency = 0.7, collide = false })
			for level = 0, 2 do
				b:box(x, 4 + level * 2, hz - 1, 4, 0.1, 0.8, Kit.WarmLight, Neon, { collide = false })
				b:rod(x - 1, 4.5 + level * 2, hz - 1.1, 0.12, 0.6, Kit.Gold, Metal, { rot = 90, collide = false })
				b:rod(x + 1, 4.5 + level * 2, hz - 1.1, 0.12, 0.6, Kit.Silver, Metal, { rot = 90, collide = false })
			end
		end
	end
	-- seating and a mirror for trying things on
	F.sofa(b, -hx + 3, -hz + 6, -90, Color3.fromRGB(90, 20, 50), 6)
	F.mirror(b, hx - 0.4, 2, -hz + 7, 90, 3, 7)
	F.rug(b, 0, -6, 12, 8, Color3.fromRGB(90, 20, 50))
	-- staff stools
	F.stool(b, -6, hz - 3.5, Kit.Black)
	F.stool(b, 6, hz - 3.5, Kit.Black)
	-- chandelier
	local cz = -6
	b:cyl(0, ceil - 2.2, cz, 0.4, 5, Kit.Gold, Metal, { collide = false })
	for i = 0, 7 do
		local a = math.rad(i * 45)
		b:ball(math.cos(a) * 2.2, ceil - 2.6, cz + math.sin(a) * 2.2, 0.7, Color3.fromRGB(255, 250, 235), Glass, { collide = false })
	end
	local glow = b:ball(0, ceil - 2.8, cz, 1, Kit.WarmLight, Neon, { collide = false })
	Kit.pointLight(glow, 22, 1.2)
	-- security
	b:box(-hx + 0.6, ceil - 1.5, -hz + 0.6, 0.6, 0.6, 1.2, Kit.White, Plastic, { collide = false })
	b:box(hx - 0.6, ceil - 1.5, hz - 0.6, 0.6, 0.6, 1.2, Kit.White, Plastic, { collide = false })
end

-- CLOTHING STORE ---------------------------------------------------------------------------

function M.Clothing(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local shoes = ctx.spec.focus == "shoes"
	-- wall units
	F.clothesWall(b, -hx + 0.9, 0, -90, 2 * hz - 12, rng)
	if shoes then
		for level = 0, 4 do
			b:box(hx - 1, 1 + level * 1.6, 0, 1.6, 0.15, 2 * hz - 12, Kit.LightWood, Wood)
			for z = -hz + 7, hz - 7, 2 do
				b:box(hx - 1, 1.15 + level * 1.6, z, 1.2, 0.6, 1.6, Kit.pick(rng, F.ClothColors), Plastic, { collide = false })
			end
		end
	else
		F.clothesWall(b, hx - 0.9, 0, 90, 2 * hz - 12, rng)
	end
	-- racks or shoe tables in the middle
	for _, x in { -8, 8 } do
		for _, z in { -6, 3 } do
			if shoes then
				F.table(b, x, z, 0, 6, 3, Kit.White, 2.6)
				for i = -1, 1 do
					b:box(x + i * 1.8, 2.6, z, 1.2, 0.6, 1.6, Kit.pick(rng, F.ClothColors), Plastic)
				end
			else
				F.rack(b, x, z, 0, 6, rng)
			end
		end
	end
	-- window mannequins
	for _, x in { -hx + 5, hx - 5 } do
		b:box(x, 0, -hz + 3, 6, 0.6, 3, Kit.White, Plastic)
		F.mannequin(b, x - 1.3, -hz + 3, 0, Kit.pick(rng, F.ClothColors), Kit.pick(rng, F.ClothColors))
		F.mannequin(b, x + 1.3, -hz + 3, 0, Kit.pick(rng, F.ClothColors), Kit.pick(rng, F.ClothColors))
	end
	-- fitting rooms at the back left
	for i = 0, 2 do
		local fx = -hx + 3 + i * 4.4
		b:box(fx - 2.2, 0, hz - 3, 0.3, 9, 6, Kit.White, Plastic)
		b:box(fx, 1, hz - 6, 4, 8, 0.15, Color3.fromRGB(150, 40, 60), Fabric, { collide = false })
		b:rod(fx, 9.2, hz - 6, 4.2, 0.15, Kit.Metal, Metal, { collide = false })
	end
	b:box(-hx + 3 + 2 * 4.4 + 2.2, 0, hz - 3, 0.3, 9, 6, Kit.White, Plastic)
	hangingSign(b, -hx + 7.4, ceil - 3, hz - 7, 8, "FITTING ROOMS", Kit.Black, Kit.White)
	-- checkout
	F.counter(b, hx - 8, hz - 5, 0, 8, Kit.White, Kit.LightWood)
	F.register(b, hx - 8, 3.7, hz - 5, 180)
	F.mirror(b, 0, 0.5, hz - 0.4, 0, 3, 8)
	F.bench(b, 0, -2, 0, 6, Color3.fromRGB(60, 60, 65))
	F.plant(b, 3.5, hz - 2)
end

-- GUN SHOP + RANGE -------------------------------------------------------------------------

function M.GunShop(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local olive = Color3.fromRGB(80, 85, 60)
	-- glass partition to the range at the back
	local pz = 2
	b:box(-hx / 2 - 2, 0, pz, hx - 4, ceil, 0.4, Kit.Glass, Glass, { transparency = 0.5, reflect = 0.2 })
	b:box(hx / 2 + 2, 0, pz, hx - 4, ceil, 0.4, Kit.Glass, Glass, { transparency = 0.5, reflect = 0.2 })
	b:box(0, 9, pz, 8, ceil - 9, 0.4, Color3.fromRGB(60, 60, 55), Metal)
	hangingSign(b, 0, ceil - 3, pz - 0.6, 8, "RANGE", Color3.fromRGB(200, 40, 30), Kit.White)
	-- shooting lanes
	local lanes = math.max(2, math.floor((2 * hx - 4) / 6))
	for i = 0, lanes - 1 do
		local lx = -hx + 3 + i * ((2 * hx - 6) / math.max(1, lanes - 1))
		F.rangeLane(b, lx, pz + 3, 0, hz - pz - 3.5)
	end
	b:box(0, 0, hz - 0.8, 2 * hx, ceil, 0.8, Color3.fromRGB(90, 80, 60), Enum.Material.WoodPlanks)
	-- L-shaped counter with handguns
	F.displayCase(b, -3, -6, 0, 18, "gun", rng, Color3.fromRGB(50, 45, 40))
	F.displayCase(b, -hx + 7.5, -11, -90, 8, "gun", rng, Color3.fromRGB(50, 45, 40))
	F.register(b, 4, 2.65, -6, 180)
	-- long guns on the walls
	F.gunRack(b, -hx + 0.5, 2.5, -9, -90, 14)
	F.gunRack(b, hx - 0.5, 2.5, -9, 90, 14)
	F.gunRack(b, -6, 2.5, pz - 0.6, 0, 10)
	-- ammo shelves
	F.shelf(b, hx - 6, -hz + 3, 180, 8, 6, rng, olive, {
		Color3.fromRGB(150, 120, 60),
		Color3.fromRGB(60, 80, 50),
		Color3.fromRGB(180, 50, 40),
		Color3.fromRGB(40, 40, 40),
	})
	-- staff stool and a flag-like banner
	F.stool(b, -6, -3.5, Kit.Black)
	b:sign(hx - 0.4, 9, -2, 8, 3, "SAFETY FIRST", { bg = Color3.fromRGB(240, 200, 40), fg = Kit.Black, rot = 90 })
	b:box(0, 0, -14, 6, 0.05, 4, olive, Fabric, { collide = false })
end

-- CONVENIENCE STORE ------------------------------------------------------------------------

function M.Convenience(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	-- aisles
	local aisleLen = math.min(14, 2 * hz - 20)
	for i, x in { -hx + 7, -hx + 13, -hx + 19 } do
		if x < hx - 12 then
			F.aisle(b, x, 2, 90, aisleLen, 6, rng)
			hangingSign(b, x, ceil - 3, 2, 5, "AISLE " .. i, Color3.fromRGB(200, 40, 40), Kit.White, 90)
		end
	end
	-- fridges along the back
	F.fridges(b, -hx / 2, hz - 1.4, 0, math.floor(hx / 3), rng)
	-- counter at the front right
	F.counter(b, hx - 7, -hz + 9, 90, 9, Color3.fromRGB(200, 40, 40), Kit.White)
	F.register(b, hx - 7, 3.7, -hz + 7, 90)
	F.shelf(b, hx - 0.9, -hz + 9, 90, 9, 7, rng)
	-- drinks machine and snacks
	b:box(hx - 2, 0, hz - 6, 3, 6.5, 2.4, Color3.fromRGB(40, 120, 200), Plastic)
	for i = 0, 2 do
		b:cyl(hx - 2.8 + i * 0.9, 6.5, hz - 6.4, 1.6, 0.8, Color3.fromRGB(240, 60 + i * 60, 80), Glass, { transparency = 0.2 })
	end
	b:sign(hx - 2, 4, hz - 7.25, 2.8, 1.2, "SLUSH", { bg = Color3.fromRGB(40, 120, 200), fg = Kit.White, glow = true })
	F.trashCan(b, -6, -hz + 2)
	-- coffee station
	b:box(hx - 2, 0, hz - 12, 3, 3.4, 4, Kit.White, Plastic)
	F.coffeeMachine(b, hx - 2, 3.4, hz - 12, 90)
	F.atm(b, -hx + 2, -hz + 3, -90)
end

-- GAS STATION (the shop is the building; pumps go out front) ----------------------------------

function M.GasStation(b, W, D, ctx)
	local hx, hz, rng = ctx.hx, ctx.hz, ctx.rng
	-- a small shop: one aisle, fridges, a counter
	F.aisle(b, -4, 2, 0, 10, 6, rng)
	F.fridges(b, -hx / 2 + 1, hz - 1.4, 0, math.max(2, math.floor(hx / 3)), rng)
	F.counter(b, hx - 5, -2, 90, 6, Color3.fromRGB(200, 40, 40), Kit.White)
	F.register(b, hx - 5, 3.7, -3, 90)
	F.shelf(b, hx - 0.9, -2, 90, 6, 7, rng)
	b:box(hx - 3, 0, hz - 2.5, 3, 6.5, 2.4, Color3.fromRGB(40, 120, 200), Plastic)
	b:sign(hx - 3, 4, hz - 3.75, 2.8, 1.2, "SLUSH", { bg = Color3.fromRGB(40, 120, 200), fg = Kit.White, glow = true })
	F.trashCan(b, -hx + 2, -hz + 2)
	local o = ctx.outside
	local brand = ctx.spec.accent or Color3.fromRGB(230, 60, 40)
	-- canopy in front of the shop
	local cz = -D / 2 - 22
	local cw = W + 4
	for _, x in { -cw / 2 + 2, cw / 2 - 2 } do
		for _, z in { cz - 5, cz + 5 } do
			o:box(x, 0, z, 1.2, 11, 1.2, Kit.White, Metal)
		end
	end
	o:box(0, 11, cz, cw, 1.6, 14, Kit.White, Metal)
	o:box(0, 11.4, cz - 7.05, cw, 0.8, 0.1, brand, Neon, { collide = false })
	o:box(0, 11.4, cz + 7.05, cw, 0.8, 0.1, brand, Neon, { collide = false })
	for _, x in { -cw / 4, cw / 4 } do
		local l = o:box(x, 10.8, cz, 6, 0.2, 2, Kit.CoolLight, Neon, { collide = false })
		Kit.pointLight(l, 18, 1, Kit.CoolLight)
	end
	-- pump islands
	for _, x in { -cw / 4, cw / 4 } do
		o:box(x, 0, cz, 3, 0.6, 10, Color3.fromRGB(200, 200, 195), Enum.Material.Concrete)
		for _, z in { cz - 2.5, cz + 2.5 } do
			o:box(x, 0.6, z, 2, 5.4, 1.6, Kit.White, Plastic)
			o:box(x, 4, z, 2.05, 1.2, 1.65, brand, Plastic, { collide = false })
			o:box(x, 2.6, z, 2.1, 1, 1, Color3.fromRGB(30, 30, 30), Plastic, { collide = false })
			o:box(x - 1.06, 3.3, z, 0.05, 0.6, 0.8, Color3.fromRGB(80, 230, 120), Neon, { collide = false })
			o:box(x + 1.06, 3.3, z, 0.05, 0.6, 0.8, Color3.fromRGB(80, 230, 120), Neon, { collide = false })
			o:rod(x + 1.2, 2.4, z, 0.2, 0.3, Kit.Black, Plastic, { rot = 90, collide = false })
		end
		o:cyl(x, 0.6, cz - 4.6, 3, 0.7, Color3.fromRGB(240, 200, 40), Metal)
		o:cyl(x, 0.6, cz + 4.6, 3, 0.7, Color3.fromRGB(240, 200, 40), Metal)
	end
	-- tall price sign at the corner
	local px = cw / 2 + 2
	local pz = -D / 2 - 46
	o:box(px, 0, pz, 1.2, 14, 1.2, Kit.DarkMetal, Metal)
	o:box(px, 14, pz, 7, 8, 1.2, brand, Plastic)
	o:sign(px, 18.6, pz - 0.65, 6.4, 2.8, ctx.spec.short or "FUEL", { bg = brand, fg = Kit.White, glow = true, font = Enum.Font.GothamBlack })
	o:sign(px, 14.4, pz - 0.65, 6.4, 3.8, "REG  3.49\nPREM 3.89", {
		bg = Kit.Black,
		fg = Color3.fromRGB(255, 200, 60),
		glow = true,
		font = Enum.Font.Code,
	})
	-- air and water, ice chest
	o:box(-W / 2 + 1, 0, -D / 2 - 1.2, 3, 3, 2, Color3.fromRGB(40, 120, 200), Plastic)
	o:sign(-W / 2 + 1, 1.6, -D / 2 - 2.25, 2.8, 1, "ICE", { bg = Color3.fromRGB(40, 120, 200), fg = Kit.White })
	o:box(W / 2 - 1.5, 0, -D / 2 - 1, 1.6, 4, 1.4, Color3.fromRGB(200, 40, 40), Metal)
end

-- PHARMACY -----------------------------------------------------------------------------

function M.Pharmacy(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local green = Color3.fromRGB(40, 160, 110)
	local meds = { Kit.White, Color3.fromRGB(230, 240, 250), green, Color3.fromRGB(240, 120, 120), Color3.fromRGB(120, 170, 230) }
	for _, x in { -hx + 7, -hx + 13 } do
		F.aisle(b, x, -2, 90, 14, 6, rng, Kit.White)
	end
	-- prescription counter at the back
	F.counter(b, hx / 2 - 2, hz - 7, 0, hx, Kit.White, green)
	F.computer(b, hx / 2 - 4, 3.7, hz - 6.8, 0)
	F.register(b, hx / 2 + 2, 3.7, hz - 7, 180)
	F.shelf(b, hx / 2 - 2, hz - 1, 0, hx, 8, rng, Kit.White, meds)
	b:sign(hx / 2 - 2, ceil - 3, hz - 7.6, 14, 1.8, "PRESCRIPTIONS", { bg = green, fg = Kit.White, glow = true })
	-- waiting chairs
	for i = 0, 3 do
		F.chair(b, hx - 2, -hz + 5 + i * 2.6, 90, green)
	end
	-- blood pressure kiosk and baskets
	b:box(hx - 2.5, 0, 0, 3, 4, 3, Kit.White, Plastic)
	b:box(hx - 2.5, 4, 0.8, 3, 2.2, 0.4, Kit.Black, Plastic)
	b:box(hx - 2.5, 4.3, 0.55, 2.4, 1.6, 0.05, Color3.fromRGB(80, 220, 160), Neon, { collide = false })
	b:box(-hx + 2.5, 0, -hz + 3, 2.6, 2, 2, Color3.fromRGB(200, 40, 40), Plastic)
	F.shelf(b, -hx + 0.9, hz - 8, -90, 10, 7, rng, Kit.White, meds)
end

-- ELECTRONICS STORE ----------------------------------------------------------------------

function M.Electronics(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local screens = {
		Color3.fromRGB(70, 140, 230),
		Color3.fromRGB(240, 120, 60),
		Color3.fromRGB(80, 220, 140),
		Color3.fromRGB(200, 80, 220),
		Color3.fromRGB(240, 220, 80),
	}
	-- wall of TVs
	for row = 0, 1 do
		for i = -3, 3 do
			local x = i * 5.6
			if math.abs(x) + 3 < hx then
				F.tv(b, x, 3.5 + row * 4, hz - 0.6, 0, 5, 3, Kit.pick(rng, screens))
			end
		end
	end
	b:box(0, 0, hz - 2, 2 * hx - 4, 2.4, 2.4, Kit.Black, Plastic)
	-- laptop tables
	for _, x in { -8, 8 } do
		for _, z in { -7, 2 } do
			F.table(b, x, z, 0, 7, 4, Kit.White, 3)
			for i = -1, 1 do
				b:box(x + i * 2.2, 3, z + 0.3, 1.8, 0.1, 1.2, Kit.Silver, Metal, { collide = false })
				b:box(x + i * 2.2, 3.1, z + 0.85, 1.8, 1.2, 0.08, Kit.Silver, Metal, { tilt = -15, collide = false })
				b:box(x + i * 2.2, 3.15, z + 0.8, 1.6, 1, 0.02, Kit.pick(rng, screens), Neon, { tilt = -15, collide = false })
			end
		end
	end
	-- phones along the side
	F.displayCase(b, -hx + 2.4, 0, -90, 12, "phone", rng, Kit.White)
	-- headphones / accessories wall
	F.shelf(b, hx - 0.9, -4, 90, 14, 7, rng, Kit.Black)
	-- gaming corner
	F.sofa(b, -hx + 8, hz - 10, 180, Color3.fromRGB(40, 40, 45), 6)
	-- checkout
	F.counter(b, hx - 6, -hz + 6, 90, 6, Kit.Black, Kit.White)
	F.register(b, hx - 6, 3.7, -hz + 6, 90)
	b:sign(0, ceil - 2.4, -hz + 0.5, 20, 1.6, "LATEST TECH  -  BEST PRICES", { bg = Color3.fromRGB(20, 20, 25), fg = Color3.fromRGB(80, 200, 255), glow = true, rot = 180 })
end

-- SUPERMARKET -------------------------------------------------------------------------------

function M.Supermarket(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	-- checkouts near the front
	for i = 0, 3 do
		local x = -hx + 8 + i * 8
		b:box(x, 0, -hz + 9, 2.4, 3.2, 8, Color3.fromRGB(60, 120, 60), Plastic)
		b:box(x, 3.2, -hz + 9, 2, 0.1, 7, Kit.Black, Fabric, { collide = false })
		F.register(b, x, 3.3, -hz + 6.5, -90)
		b:cyl(x - 0.4, 0, -hz + 9, 6.5, 0.2, Kit.Metal, Metal, { collide = false })
		b:sign(x - 0.4, 6.5, -hz + 9, 1.4, 1.4, tostring(i + 1), { bg = Color3.fromRGB(240, 200, 40), fg = Kit.Black, glow = true })
	end
	-- produce on the right of the entrance
	for i = 0, 3 do
		local x = hx - 6 - (i % 2) * 8
		local z = -hz + 6 + math.floor(i / 2) * 7
		b:box(x, 0, z, 6, 2.6, 4, Kit.LightWood, Wood, { tilt = 0 })
		local fruit = Kit.pick(rng, {
			Color3.fromRGB(220, 40, 40),
			Color3.fromRGB(240, 200, 40),
			Color3.fromRGB(240, 140, 40),
			Color3.fromRGB(80, 170, 60),
		})
		for fx = -2, 2 do
			for fz = -1, 1 do
				b:ball(x + fx * 1.1, 3, z + fz * 1.1, 1, fruit, Plastic, { collide = false })
			end
		end
	end
	-- aisles
	local aisleLen = 2 * hz - 24
	for i = 0, 20 do
		local x = -hx + 8 + i * 9
		if x < hx - 20 then
			F.aisle(b, x, 4, 90, aisleLen, 7, rng)
			hangingSign(b, x, ceil - 3, 4, 6, "AISLE " .. (i + 1), Color3.fromRGB(60, 120, 60), Kit.White, 90)
		end
	end
	-- fridges along the back wall
	F.fridges(b, -hx / 2, hz - 1.4, 0, math.floor(hx / 4), rng)
	-- deli counter back right
	F.displayCase(b, hx - 12, hz - 6, 0, 14, "none", rng, Kit.White)
	for i = 0, 5 do
		b:box(hx - 18 + i * 2.2, 2.7, hz - 6, 1.6, 0.6, 1.4, Kit.pick(rng, {
			Color3.fromRGB(200, 90, 90),
			Color3.fromRGB(240, 220, 180),
			Color3.fromRGB(230, 180, 100),
		}), Plastic, { collide = false })
	end
	b:sign(hx - 12, ceil - 3, hz - 0.6, 10, 2, "DELI", { bg = Color3.fromRGB(60, 120, 60), fg = Kit.White, glow = true })
	-- trolleys
	for i = 0, 3 do
		local x = -hx + 3
		local z = -hz + 3 + i * 1.4
		b:box(x, 1, z, 2.4, 2, 1.2, Kit.Metal, Metal, { transparency = 0.3 })
	end
end

-- BOOKSTORE -------------------------------------------------------------------------------

function M.Bookstore(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	F.bookcase(b, -hx + 0.8, 0, -90, 2 * hz - 10, rng)
	F.bookcase(b, hx - 0.8, 4, 90, 2 * hz - 18, rng)
	F.bookcase(b, 0, hz - 0.8, 0, 2 * hx - 8, rng)
	for _, x in { -6, 6 } do
		F.bookcase(b, x, 2, 90, 10, rng)
		F.bookcase(b, x + 1.6, 2, -90, 10, rng)
	end
	-- display tables with stacks of books
	for _, x in { -8, 8 } do
		F.table(b, x, -9, 0, 5, 3, Kit.LightWood, 3)
		for i = -1, 1 do
			b:box(x + i * 1.5, 3, -9, 1.1, 0.4 + (i + 1) * 0.3, 1.4, Kit.pick(rng, F.ProductColors), Plastic)
		end
	end
	-- reading nook
	F.rug(b, 0, hz - 8, 10, 7, Color3.fromRGB(150, 60, 50))
	F.chair(b, -2.5, hz - 7, 180, Color3.fromRGB(120, 80, 50))
	F.chair(b, 2.5, hz - 7, 180, Color3.fromRGB(120, 80, 50))
	F.sideTable(b, 0, hz - 6, Kit.Wood)
	F.pendant(b, 0, ceil, hz - 7, 3)
	F.counter(b, hx - 6, -hz + 6, 90, 7, Kit.Wood, Kit.LightWood)
	F.register(b, hx - 6, 3.7, -hz + 6, 90)
end

-- PAWN SHOP --------------------------------------------------------------------------------

function M.Pawn(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	-- counter with security bars
	F.displayCase(b, 0, hz - 8, 0, 2 * hx - 10, "jewel", rng, Color3.fromRGB(80, 60, 40))
	for x = -hx + 6, hx - 6, 1.2 do
		b:cyl(x, 4, hz - 8.6, ceil - 4, 0.2, Kit.DarkMetal, Metal)
	end
	F.register(b, hx - 8, 4.05, hz - 8, 180)
	-- guitars on the wall
	for i = 0, 4 do
		local gx = -hx + 4 + i * 3
		local c = b:at(gx, 6, hz - 0.6, 0)
		c:box(0, 0, 0, 1.8, 2.2, 0.5, Kit.pick(rng, { Color3.fromRGB(180, 40, 30), Kit.Black, Kit.LightWood, Color3.fromRGB(40, 80, 160) }), Wood)
		c:box(0, 2.2, 0, 0.4, 3, 0.3, Kit.Wood, Wood)
	end
	-- shelves of random stuff
	F.shelf(b, -hx + 0.9, -4, -90, 14, 7, rng, Color3.fromRGB(80, 60, 40))
	F.shelf(b, hx - 0.9, -4, 90, 14, 7, rng, Color3.fromRGB(80, 60, 40))
	-- old TVs stacked
	for i = 0, 2 do
		b:box(hx - 6, i * 2.2, 4, 3, 2.2, 2.4, Color3.fromRGB(60, 55, 50), Plastic)
		b:box(hx - 6, i * 2.2 + 0.3, 2.75, 2.4, 1.6, 0.1, Color3.fromRGB(120, 160, 140), Glass, { collide = false })
	end
	F.displayCase(b, -6, -6, 0, 8, "watch", rng, Color3.fromRGB(80, 60, 40))
	b:sign(0, ceil - 3, hz - 0.5, 14, 2, "WE BUY GOLD", { bg = Color3.fromRGB(240, 200, 40), fg = Kit.Black, glow = true })
	b:box(-hx + 3, 0, hz - 3, 3, 4, 3, Color3.fromRGB(60, 60, 60), Metal)
end

-- HARDWARE STORE -------------------------------------------------------------------------

function M.Hardware(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local orange = Color3.fromRGB(230, 110, 30)
	for i, x in { -hx + 7, -hx + 14, -hx + 21 } do
		if x < hx - 10 then
			F.aisle(b, x, 2, 90, 16, 9, rng, orange)
			hangingSign(b, x, ceil - 3, 2, 5, ({ "TOOLS", "PAINT", "GARDEN" })[i], orange, Kit.White, 90)
		end
	end
	-- pegboard tool wall
	b:box(0, 0.5, hz - 0.5, 2 * hx - 4, 9, 0.3, Color3.fromRGB(190, 160, 120), Wood)
	for x = -hx + 3, hx - 3, 1.6 do
		for y = 2, 8, 2 do
			b:box(x, y, hz - 0.8, 0.3, 1.2, 0.3, Kit.pick(rng, { orange, Kit.DarkMetal, Color3.fromRGB(200, 30, 30), Color3.fromRGB(240, 200, 40) }), Metal, {
				collide = false,
			})
		end
	end
	-- paint cans
	for i = 0, 5 do
		for j = 0, 2 do
			b:cyl(hx - 2 - j * 1.4, 0, -4 + i * 1.4, 1.4, 1.2, Kit.pick(rng, F.ProductColors), Metal)
		end
	end
	-- lumber rack
	for i = 0, 4 do
		b:box(hx - 3, 0.6 + i * 0.5, 11, 2, 0.4, 10, Color3.fromRGB(210, 180, 130), Enum.Material.WoodPlanks)
	end
	F.counter(b, -hx + 6, -hz + 6, -90, 7, orange, Kit.White)
	F.register(b, -hx + 6, 3.7, -hz + 6, -90)
end

-- FLOWER SHOP ----------------------------------------------------------------------------

function M.Florist(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	for x = -hx + 3, hx - 3, 3 do
		F.flowerBucket(b, x, hz - 2, rng)
	end
	for z = -hz + 6, hz - 6, 3 do
		F.flowerBucket(b, -hx + 2, z, rng)
	end
	for _, x in { -6, 6 } do
		F.table(b, x, -2, 0, 6, 4, Kit.LightWood, 3)
		for i = -1, 1 do
			F.flowerBucket(b:at(0, 3, 0), x + i * 1.8, -2, rng)
		end
	end
	F.fridges(b, hx - 1.4, 4, 90, 4, rng)
	F.counter(b, hx - 8, -hz + 6, 0, 8, Kit.White, Kit.LightWood)
	F.register(b, hx - 8, 3.7, -hz + 6, 180)
	for i = 0, 3 do
		local x = -9 + i * 6
		b:box(x, ceil - 3, 6, 0.08, 3, 0.08, Kit.Black, Plastic, { collide = false })
		b:ball(x, ceil - 3.4, 6, 2, Color3.fromRGB(70, 150, 70), Enum.Material.Grass, { collide = false })
	end
	-- buckets outside too
	local o = ctx.outside
	for _, x in { -W / 2 + 3, -W / 2 + 5.5, W / 2 - 3, W / 2 - 5.5 } do
		F.flowerBucket(o, x, -D / 2 - 1.2, rng)
	end
end

-- CAR DEALERSHIP ----------------------------------------------------------------------------

function M.Dealership(b, W, D, ctx)
	local hx, hz, rng, ceil = ctx.hx, ctx.hz, ctx.rng, ctx.ceiling
	local carColors = {
		Color3.fromRGB(200, 20, 30),
		Color3.fromRGB(20, 20, 25),
		Color3.fromRGB(240, 240, 240),
		Color3.fromRGB(30, 80, 180),
		Color3.fromRGB(240, 180, 20),
	}
	local styles = { "sport", "sedan", "suv" }
	local count = math.max(2, math.floor((2 * hx) / 22))
	for i = 1, count do
		local x = -hx + i * (2 * hx) / (count + 1)
		F.podium(b, x, -2, 18)
		F.car(b:at(0, 0.6, 0), x, -2, 30 - (i % 2) * 60, Kit.pick(rng, carColors), styles[(i - 1) % #styles + 1])
	end
	-- sales desks at the back
	for i = -1, 1 do
		local x = i * 14
		if math.abs(x) + 4 < hx then
			F.desk(b, x, hz - 5, 0, Kit.White)
			F.chair(b, x - 1.3, hz - 9.5, 0, Kit.Black)
			F.chair(b, x + 1.3, hz - 9.5, 0, Kit.Black)
		end
	end
	b:sign(0, ceil - 4, hz - 0.5, 24, 3, ctx.name, { fg = Kit.Black, font = Enum.Font.GothamBlack, pps = 30 })
	-- coffee corner
	F.counter(b, -hx + 4, hz - 4, -90, 6, Kit.Black, Kit.White)
	F.coffeeMachine(b, -hx + 4, 3.7, hz - 4, -90)
	F.sofa(b, hx - 2.4, hz - 10, 90, Kit.Black, 7)
	F.palm(b, hx - 3, -hz + 3, 9)
	F.palm(b, -hx + 3, -hz + 3, 9)
end

return M
