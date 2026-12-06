-- Builds the outside of a building: a walk-in ground floor (walls,
-- shop windows, sliding doors, sign, awning, ceiling lights) with solid
-- upper floors on top, then asks the building's type to furnish the inside.

local Kit = require(script.Parent.Kit)
local Doors = require(script.Parent.Doors)

local Shell = {}

local T = 1 -- wall thickness
local FLOOR = 0.3 -- thickness of the floor slab
local UPPER_FLOOR_HEIGHT = 10
local DOOR_HEIGHT = 10

Shell.WallThickness = T

-- Holes in the front wall: the door plus shop windows or smaller windows
local function frontOpenings(W: number, doorX: number, dw: number, storefront: boolean, doorTop: number)
	local doorFrom = W / 2 + doorX - dw / 2
	local doorTo = W / 2 + doorX + dw / 2
	local holes = { { from = doorFrom, to = doorTo, bottom = 0, top = doorTop } }
	if storefront then
		if doorFrom - 1.5 - 2.5 > 2 then
			table.insert(holes, { from = 2.5, to = doorFrom - 1.5, bottom = 1.6, top = 11, glass = true })
		end
		if W - 2.5 - (doorTo + 1.5) > 2 then
			table.insert(holes, { from = doorTo + 1.5, to = W - 2.5, bottom = 1.6, top = 11, glass = true })
		end
	else
		local pos = 4
		while pos + 4 < W - 3 do
			if pos + 4 < doorFrom - 1 or pos > doorTo + 1 then
				table.insert(holes, { from = pos, to = pos + 4, bottom = 3.5, top = 10.5, glass = true })
			end
			pos += 7
		end
	end
	return holes
end

local function sideOpenings(len: number)
	local holes = {}
	local pos = 5
	while pos + 4 < len - 4 do
		table.insert(holes, { from = pos, to = pos + 4, bottom = 4, top = 10.5, glass = true })
		pos += 9
	end
	return holes
end

-- Same holes, but without glass (used for the thin inside wall lining)
local function noGlass(holes)
	local out = {}
	for _, h in holes do
		table.insert(out, { from = h.from, to = h.to, bottom = h.bottom, top = h.top })
	end
	return out
end

local function buildDoor(b, W: number, D: number, doorX: number, dw: number, frame: Color3)
	local z = -D / 2 + T + 0.3
	local half = dw / 2
	local panels = {}
	for _, side in { -1, 1 } do
		local closedX = doorX + side * half / 2
		local part = b:box(closedX, 0, z, half - 0.05, DOOR_HEIGHT - 0.1, 0.25, Color3.fromRGB(190, 220, 235), Enum.Material.Glass, {
			transparency = 0.45,
			reflect = 0.15,
			name = "DoorPanel",
		})
		part.CastShadow = false
		-- metal edge on the panel (welded so it moves with it)
		-- (slightly wider than the glass so no two faces sit in the same spot)
		local edge = b:box(closedX + side * (half / 2 - 0.13), 0, z, 0.34, DOOR_HEIGHT - 0.12, 0.34, frame, Enum.Material.Metal, {
			name = "DoorEdge",
			collide = false,
		})
		edge.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = part
		weld.Part1 = edge
		weld.Parent = edge
		local closed = part.CFrame
		local open = closed * CFrame.new(side * (half - 0.4), 0, 0)
		table.insert(panels, { part = part, closed = closed, open = open })
	end
	-- frame around the door. It pokes a little into the opening so its
	-- faces never line up exactly with the wall's (that causes flicker).
	b:box(doorX, DOOR_HEIGHT - 0.15, -D / 2 + T / 2, dw + 1.3, 0.7, T + 0.4, frame, Enum.Material.Metal)
	b:box(doorX - dw / 2 - 0.2, 0, -D / 2 + T / 2, 0.7, DOOR_HEIGHT - 0.1, T + 0.4, frame, Enum.Material.Metal)
	b:box(doorX + dw / 2 + 0.2, 0, -D / 2 + T / 2, 0.7, DOOR_HEIGHT - 0.1, T + 0.4, frame, Enum.Material.Metal)
	Doors.add(b:toWorld(doorX, 4, -D / 2), panels)
end

local function buildRoof(b, W: number, D: number, top: number, spec, rng: Random)
	local trim = spec.trim
	-- parapet
	b:box(0, top, -D / 2 + 0.4, W, 2, 0.8, trim, Enum.Material.Concrete)
	b:box(0, top, D / 2 - 0.4, W, 2, 0.8, trim, Enum.Material.Concrete)
	b:box(-W / 2 + 0.4, top, 0, 0.8, 2, D - 1.6, trim, Enum.Material.Concrete)
	b:box(W / 2 - 0.4, top, 0, 0.8, 2, D - 1.6, trim, Enum.Material.Concrete)
	b:box(0, top, 0, W - 1.6, 0.2, D - 1.6, Color3.fromRGB(95, 95, 100), Enum.Material.Slate)

	local kind = spec.roof or "ac"
	if kind == "helipad" then
		b:cyl(0, top + 0.2, 0, 0.4, math.min(W, D) - 6, Color3.fromRGB(60, 62, 66), Enum.Material.Asphalt)
		local h = b:sign(0, top + 0.61, 0, 10, 10, "H", {
			bg = Color3.fromRGB(60, 62, 66),
			fg = Kit.White,
			font = Enum.Font.GothamBlack,
			depth = 0.05,
		})
		-- lay the letter flat, facing the sky
		h.CFrame = b.cf * CFrame.new(0, top + 0.64, 0) * CFrame.Angles(math.rad(90), 0, 0)
		for i = 0, 7 do
			local a = math.rad(i * 45)
			local r = (math.min(W, D) - 7) / 2
			b:box(math.cos(a) * r, top + 0.6, math.sin(a) * r, 0.6, 0.3, 0.6, Color3.fromRGB(255, 200, 60), Enum.Material.Neon, { collide = false })
		end
	elseif kind == "antenna" then
		b:box(0, top + 0.2, 0, 8, 4, 8, Color3.fromRGB(130, 130, 135), Enum.Material.DiamondPlate)
		b:cyl(0, top + 4.2, 0, 22, 0.6, Kit.Metal, Enum.Material.Metal)
		b:ball(0, top + 26.4, 0, 1, Color3.fromRGB(255, 40, 40), Enum.Material.Neon, { collide = false })
	elseif kind == "watertower" then
		local tx, tz = W / 4, D / 4
		for _, lx in { -1.6, 1.6 } do
			for _, lz in { -1.6, 1.6 } do
				b:box(tx + lx, top + 0.2, tz + lz, 0.4, 5, 0.4, Kit.DarkMetal, Enum.Material.Metal)
			end
		end
		b:cyl(tx, top + 5.2, tz, 6, 5.6, Color3.fromRGB(140, 100, 70), Enum.Material.WoodPlanks)
		b:cyl(tx, top + 11.2, tz, 1.2, 6, Color3.fromRGB(80, 80, 85), Enum.Material.Metal)
		b:box(-W / 4, top + 0.2, -D / 5, 6, 3, 5, Color3.fromRGB(150, 150, 155), Enum.Material.DiamondPlate)
	elseif kind == "garden" then
		for i = 0, 3 do
			local px = -W / 2 + 4 + i * (W - 8) / 3
			b:box(px, top + 0.2, D / 2 - 4, 5, 1.2, 3, Kit.Wood, Enum.Material.WoodPlanks)
			b:ball(px, top + 2.2, D / 2 - 4, 3, Color3.fromRGB(70, 150, 70), Enum.Material.Grass, { collide = false })
		end
		b:box(0, top + 0.2, -D / 6, W / 2, 0.3, D / 3, Color3.fromRGB(80, 140, 70), Enum.Material.Grass)
	end
	-- air-con units on most roofs
	if kind ~= "helipad" then
		local units = rng:NextInteger(1, 3)
		for i = 1, units do
			local ux = rng:NextNumber(-W / 2 + 6, W / 2 - 6)
			local uz = rng:NextNumber(-D / 2 + 6, D / 2 - 6)
			b:box(ux, top + 0.2, uz, 5, 3, 4, Color3.fromRGB(175, 175, 180), Enum.Material.DiamondPlate)
			b:cyl(ux, top + 3.2, uz, 0.3, 3, Kit.DarkMetal, Enum.Material.Metal, { collide = false })
		end
	end
end

-- Marks glass that lights up after dark (Client/DayNight does the lighting):
--   single  = one window pane, lit or dark as a whole
--   band    = a strip of glass around a floor; offices along it light up
--   curtain = a whole glass tower; window by window, floor by floor
-- faces says which sides show (F/B = front/back, L/R = left/right).
local function nightWindow(part: BasePart, kind: string, faces: string?)
	part:SetAttribute("Kind", kind)
	if faces then
		part:SetAttribute("Faces", faces)
	end
	if kind == "curtain" then
		part:SetAttribute("FloorHeight", UPPER_FLOOR_HEIGHT)
	end
	part:AddTag("NightWindow")
end

local function buildUpper(b, W: number, D: number, GH: number, floors: number, spec, rng: Random)
	if floors <= 0 then
		b:box(0, GH, 0, W, 0.6, D, spec.trim, Enum.Material.Concrete)
		buildRoof(b, W, D, GH + 0.6, spec, rng)
		return
	end
	local upperH = floors * UPPER_FLOOR_HEIGHT
	local style = spec.facade or "bands"
	local glass = spec.glass or Color3.fromRGB(70, 100, 130)

	if style == "curtain" then
		-- a glass tower with thin floor lines
		local tower = b:box(0, GH, 0, W, upperH, D, glass, Enum.Material.Glass, { reflect = 0.25 })
		nightWindow(tower, "curtain", "FBLR")
		for f = 0, floors do
			b:box(0, GH + f * UPPER_FLOOR_HEIGHT - 0.3, 0, W + 0.3, 0.6, D + 0.3, spec.trim, Enum.Material.Metal, { collide = false })
		end
		for _, x in { -W / 2, W / 2 } do
			for _, z in { -D / 2, D / 2 } do
				b:box(x, GH, z, 1.4, upperH, 1.4, spec.trim, Enum.Material.Metal)
			end
		end
	else
		b:box(0, GH, 0, W, upperH, D, spec.wall, spec.wallMaterial)
		for f = 0, floors - 1 do
			local y = GH + f * UPPER_FLOOR_HEIGHT + 3
			if style == "bands" then
				local frontBand = b:box(0, y, 0, W - 3, 4.6, D + 0.3, glass, Enum.Material.Glass, { reflect = 0.2, collide = false })
				local sideBand = b:box(0, y, 0, W + 0.3, 4.6, D - 3, glass, Enum.Material.Glass, { reflect = 0.2, collide = false })
				nightWindow(frontBand, "band", "FB")
				nightWindow(sideBand, "band", "LR")
			else
				-- separate windows on the front and both sides
				local px = -W / 2 + 4
				while px + 2 < W / 2 - 2 do
					local pane = b:box(px + 1.6, y, -D / 2 - 0.1, 3.2, 5, 0.4, glass, Enum.Material.Glass, { reflect = 0.2, collide = false })
					nightWindow(pane, "single")
					b:box(px + 1.6, y - 0.3, -D / 2 - 0.3, 3.8, 0.3, 0.6, spec.trim, Enum.Material.Concrete, { collide = false })
					px += 6
				end
				local pz = -D / 2 + 4
				while pz + 2 < D / 2 - 2 do
					for _, side in { -1, 1 } do
						local pane =
							b:box(side * (W / 2 + 0.1), y, pz + 1.6, 0.4, 5, 3.2, glass, Enum.Material.Glass, { reflect = 0.2, collide = false })
						nightWindow(pane, "single")
					end
					pz += 7
				end
				if spec.balconies then
					for _, bx in { -W / 4, W / 4 } do
						b:box(bx, y - 1.4, -D / 2 - 1.5, 8, 0.4, 3, spec.trim, Enum.Material.Concrete)
						b:box(bx, y - 1, -D / 2 - 2.9, 8, 2.4, 0.2, Kit.Glass, Enum.Material.Glass, { transparency = 0.5, collide = false })
					end
				end
			end
		end
	end
	-- line between the shop floor and the floors above
	b:box(0, GH - 0.8, 0, W + 1, 1, D + 1, spec.trim, Enum.Material.Concrete)
	b:box(0, GH + upperH, 0, W + 0.6, 0.6, D + 0.6, spec.trim, Enum.Material.Concrete)
	buildRoof(b, W, D, GH + upperH + 0.6, spec, rng)
end

export type BuildResult = {
	model: Model,
	interior: any,
	width: number,
	depth: number,
	ceiling: number,
}

-- cf: centre of the building's footprint at pavement level, -Z = street.
-- W, D: width along the street and depth.
function Shell.build(parent: Instance, cf: CFrame, W: number, D: number, spec, rng: Random, name: string, district: string): BuildResult
	-- some kinds come in a few colours
	if spec.colors then
		spec = table.clone(spec)
		spec.wall = Kit.pick(rng, spec.colors)
	end
	local model = Instance.new("Model")
	model.Name = name
	model:SetAttribute("Kind", spec.kind)
	model:SetAttribute("District", district)
	local b = Kit.builder(model, cf)

	local GH = spec.groundHeight or 16
	local floors = rng:NextInteger(spec.floors[1], spec.floors[2])
	local doorX = spec.doorX or 0
	local dw = spec.doorWidth or 8
	local storefront = spec.storefront ~= false
	local wall, wallMat = spec.wall, spec.wallMaterial or Enum.Material.Concrete
	local inWall = spec.inWall or Color3.fromRGB(235, 232, 225)

	-- Floor slab (the whole footprint)
	b:box(0, 0, 0, W, FLOOR, D, spec.floorColor or Color3.fromRGB(200, 200, 195), spec.floorMaterial or Enum.Material.SmoothPlastic, {
		name = "Floor",
	})
	local ib = b:at(0, FLOOR, 0) -- inside builder: y = 0 is the floor
	local wallH = GH - FLOOR

	-- The shop floor ("room") sits at the front. Big buildings keep it to a
	-- sensible size and close off the rest as back rooms.
	local roomW = math.min(W, spec.roomWidth or 52)
	local roomD = math.min(D, spec.roomDepth or 46)
	local fullW = roomW >= W - 0.01
	local fullD = roomD >= D - 0.01
	local hx = roomW / 2 - T
	local hz = roomD / 2 - T
	local zc = -D / 2 + roomD / 2 -- middle of the room
	local roomBack = -D / 2 + roomD - T -- inside face of the room's back wall

	-- Outer walls
	local garage = spec.garage == true
	local doorTop = if garage then 12 else DOOR_HEIGHT
	local front = {}
	local shift = (W - roomW) / 2
	for _, h in frontOpenings(roomW, doorX, dw, storefront, doorTop) do
		table.insert(front, { from = h.from + shift, to = h.to + shift, bottom = h.bottom, top = h.top, glass = h.glass })
	end
	ib:wall(-W / 2, -D / 2 + T / 2, W / 2, -D / 2 + T / 2, wallH, T, wall, wallMat, front, spec.glass)
	local sideLen = D - 2 * T
	local side = if spec.sideWindows == false then {} else sideOpenings(sideLen)
	ib:wall(-W / 2 + T / 2, -D / 2 + T, -W / 2 + T / 2, D / 2 - T, wallH, T, wall, wallMat, side, spec.glass)
	ib:wall(W / 2 - T / 2, -D / 2 + T, W / 2 - T / 2, D / 2 - T, wallH, T, wall, wallMat, side, spec.glass)
	ib:wall(-W / 2, D / 2 - T / 2, W / 2, D / 2 - T / 2, wallH, T, wall, wallMat, nil)

	-- Walls closing off the back rooms
	local inMat = spec.inWallMaterial or Enum.Material.SmoothPlastic
	if not fullW then
		for _, sx in { -1, 1 } do
			local x = sx * (roomW / 2 - T / 2)
			ib:wall(x, -D / 2 + T, x, roomBack + (if fullD then 0 else T), wallH, T, inWall, inMat, nil)
		end
	end
	if not fullD then
		ib:wall(-hx - (if fullW then 0 else T), roomBack + T / 2, hx + (if fullW then 0 else T), roomBack + T / 2, wallH, T, inWall, inMat, nil)
		-- a staff door into the back
		ib:box(hx - 4, 0, roomBack - 0.08, 4, 8.5, 0.2, Color3.fromRGB(120, 110, 100), Enum.Material.Wood, { collide = false })
		ib:sign(hx - 4, 8.8, roomBack - 0.15, 4, 0.9, "STAFF ONLY", { bg = Kit.Black, fg = Kit.White })
	end

	-- Inside lining so the room has its own wall colour
	local lin = 0.12
	local lining = {}
	for _, h in noGlass(front) do
		-- the lining starts further in than the outer wall, so shift the holes
		table.insert(lining, { from = h.from - (W / 2 - hx), to = h.to - (W / 2 - hx), bottom = h.bottom, top = h.top })
	end
	ib:wall(-hx, -D / 2 + T + lin / 2, hx, -D / 2 + T + lin / 2, wallH - 0.7, lin, inWall, inMat, lining)
	if fullW then
		ib:wall(-hx + lin / 2, -D / 2 + T + lin, -hx + lin / 2, roomBack, wallH - 0.7, lin, inWall, inMat, noGlass(side))
		ib:wall(hx - lin / 2, -D / 2 + T + lin, hx - lin / 2, roomBack, wallH - 0.7, lin, inWall, inMat, noGlass(side))
	end
	if fullD then
		ib:wall(-hx, roomBack - lin / 2, hx, roomBack - lin / 2, wallH - 0.7, lin, inWall, inMat, nil)
	end
	-- skirting board
	ib:box(0, 0, roomBack - 0.2, 2 * hx, 0.6, 0.15, spec.trim, Enum.Material.SmoothPlastic, { collide = false })

	-- Ceiling with an even light over the whole room
	local ceiling = ib:box(0, wallH - 0.7, zc, 2 * hx, 0.7, 2 * hz, spec.ceilingColor or Kit.White, Enum.Material.SmoothPlastic, {
		name = "Ceiling",
	})
	local light = Instance.new("SurfaceLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = 90
	light.Range = GH
	light.Brightness = spec.lightBrightness or 1.4
	light.Color = spec.lightColor or Kit.WarmLight
	light.Shadows = false
	light.Parent = ceiling
	local ceilY = wallH - 0.7
	-- visible light panels
	if spec.ceilingPanels ~= false then
		local cols = math.max(1, math.floor(roomW / 14))
		local rows = math.max(1, math.floor(roomD / 14))
		for i = 1, cols do
			for j = 1, rows do
				local lx = -roomW / 2 + i * roomW / (cols + 1)
				local lz = -D / 2 + j * roomD / (rows + 1)
				ib:lamp(lx, ceilY, lz, { sx = 4, sz = 4, color = spec.lightColor or Kit.WarmLight })
			end
		end
	end

	-- Doors (a garage has a rolled-up shutter instead of glass doors)
	if garage then
		ib:box(doorX, doorTop, -D / 2 + T + 0.8, dw, 1.6, 1.6, Kit.DarkMetal, Enum.Material.Metal, { collide = false })
		ib:box(doorX, 0, -D / 2 + T / 2, dw + 1.2, 0.05, T + 0.2, Color3.fromRGB(240, 200, 40), Enum.Material.SmoothPlastic, {
			collide = false,
		})
	else
		buildDoor(ib, W, D, doorX, dw, spec.doorFrame or Kit.DarkMetal)
	end
	-- Doormat outside and a step
	b:box(doorX, 0, -D / 2 - 1.4, dw + 1, FLOOR, 2.8, Color3.fromRGB(120, 120, 118), Enum.Material.Concrete)
	b:box(doorX, FLOOR, -D / 2 + T + 2, dw - 1, 0.05, 3, Color3.fromRGB(60, 55, 50), Enum.Material.Fabric, { collide = false })

	-- Sign above the door
	local signW = math.min(W - 6, spec.signWidth or math.max(18, #name * 1.5))
	b:sign(spec.signX or 0, GH - 4.4, -D / 2 - 0.25, signW, 3.3, name, {
		bg = spec.signBg,
		fg = spec.signFg or Kit.White,
		font = spec.signFont or Enum.Font.GothamBlack,
		glow = spec.signGlow,
		pps = 24,
		maxDistance = 400,
	})
	if spec.signBg and spec.signGlow then
		local glowPart = b:box(spec.signX or 0, GH - 4.4, -D / 2 - 0.45, signW, 0.1, 0.1, spec.signFg or Kit.White, Enum.Material.Neon, {
			collide = false,
		})
		Kit.pointLight(glowPart, 10, 0.8, spec.signFg)
	end

	-- Awning over the shop windows
	if spec.awning then
		local segments = math.max(1, math.floor((W - 4) / 3))
		local segW = (W - 4) / segments
		for i = 0, segments - 1 do
			local color = spec.awning
			if spec.awningStripe and i % 2 == 1 then
				color = spec.awningStripe
			end
			b:box(-W / 2 + 2 + segW * (i + 0.5), 10.6, -D / 2 - 2.3, segW, 0.25, 4.6, color, Enum.Material.Fabric, {
				tilt = -18,
				collide = false,
			})
		end
	end

	-- Lamps either side of the door
	for _, s in { -1, 1 } do
		local lampPart = b:box(doorX + s * (dw / 2 + 1.6), 7.2, -D / 2 - 0.3, 0.7, 1.2, 0.6, Kit.WarmLight, Enum.Material.Neon, {
			collide = false,
		})
		lampPart.CastShadow = false
		b:box(doorX + s * (dw / 2 + 1.6), 6.9, -D / 2 - 0.25, 0.9, 0.3, 0.7, Kit.DarkMetal, Enum.Material.Metal, { collide = false })
	end

	-- Back door
	b:box(0, FLOOR, D / 2 + 0.05, 4, 8, 0.3, Color3.fromRGB(90, 95, 100), Enum.Material.Metal)
	b:box(0, 8.6, D / 2 + 0.6, 1, 0.6, 1, Kit.WarmLight, Enum.Material.Neon, { collide = false })

	-- Upper floors and roof
	buildUpper(b, W, D, GH, floors, spec, rng)

	-- Fill the room
	if spec.interior then
		-- the furnishing code works around the middle of the room
		local ok, err = pcall(spec.interior, ib:at(0, 0, zc), roomW, roomD, {
			rng = rng,
			spec = spec,
			ceiling = ceilY,
			doorX = doorX,
			hx = hx,
			hz = hz,
			name = name,
			outside = b:at(0, 0, zc),
		})
		if not ok then
			warn("[City] could not furnish " .. name .. ": " .. tostring(err))
		end
	end

	-- Invisible box the location display uses to show where you are
	local zone = Instance.new("Part")
	zone.Name = "Zone"
	zone.Anchored = true
	zone.CanCollide = false
	zone.CanQuery = false
	zone.CanTouch = false
	zone.Transparency = 1
	zone.Size = Vector3.new(2 * hx, GH, 2 * hz)
	zone.CFrame = cf * CFrame.new(0, GH / 2, zc)
	zone:SetAttribute("Place", name)
	zone:SetAttribute("Kind", spec.label or spec.kind)
	zone.Parent = model

	model.Parent = parent
	return { model = model, interior = ib, width = W, depth = D, ceiling = ceilY }
end

return Shell
