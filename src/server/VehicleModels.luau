-- Builds the look of every vehicle out of parts: body, glass, lights,
-- bumpers, number plates, seats you can see through the windows, and
-- wheels that really turn and spin (your screen animates them, see
-- VehicleVisuals). Shapes and sizes come from Shared/VehicleTypes.
--
-- How a vehicle is put together:
--   Chassis   invisible slab the car slides on; the movers push it
--   Hull      invisible box the size of the body, for bumping into things
--   BodyRoot  every body part is glued to this, and it is joined to the
--             chassis with a joint your screen tilts for body roll
--   Wheel     one model per wheel; the tyre is joined to the chassis with
--             a joint your screen turns (steering) and spins (rolling)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleTypes = require(Shared:WaitForChild("VehicleTypes"))
local Kit = require(script.Parent.World.Kit)

local VehicleModels = {}

local rgb = Color3.fromRGB
local Glass = Enum.Material.Glass
local Neon = Enum.Material.Neon
local Metal = Enum.Material.Metal
local Plastic = Enum.Material.SmoothPlastic
local Fabric = Enum.Material.Fabric

local GLASS = rgb(28, 38, 48)
local TRIM = rgb(28, 28, 32)
local CHROME = rgb(205, 210, 218)
local INTERIOR = rgb(42, 40, 44)
local TYRE = rgb(30, 30, 32)
local GLASS_LOOK = { transparency = 0.32, reflect = 0.25 }

local function glassOpts(extra: { [string]: any }?)
	local o = table.clone(GLASS_LOOK)
	if extra then
		for k, v in extra do
			o[k] = v
		end
	end
	return o
end

-- Where the driver sits, in the car's own space
function VehicleModels.seatPosition(spec): (number, number, number)
	local seatTop = VehicleTypes.roofTop(spec) - 3.5
	local x = -spec.Width * 0.21
	local z = spec.HoodEnd + spec.Windshield + 1.2
	return x, seatTop, z
end

local function plateText(rng: Random): string
	local letters = "ABCDEFGHJKLMNPRSTUVWXYZ"
	local function letter()
		local i = rng:NextInteger(1, #letters)
		return string.sub(letters, i, i)
	end
	return string.format("%s%s%s %03d", letter(), letter(), letter(), rng:NextInteger(0, 999))
end

-- Body ------------------------------------------------------------------------------

local function buildBody(b, spec, color: Color3, rng: Random)
	local L, W = spec.Length, spec.Width
	local rh, bh, ch = spec.RideHeight, spec.BodyHeight, spec.CabinHeight
	local front, rear = -L / 2, L / 2
	local bodyTop = rh + bh
	local roofY = bodyTop + ch
	local hoodEnd, ws, roofEnd, rg = spec.HoodEnd, spec.Windshield, spec.RoofEnd, spec.RearGlass
	local roofStart = hoodEnd + ws
	local style = spec.Style
	local darker = color:Lerp(Color3.new(0, 0, 0), 0.25)
	local lighter = color:Lerp(Color3.new(1, 1, 1), 0.12)
	local paint = { reflect = 0.12 }

	-- main body
	if style == "pickup" then
		local cabEnd = roofEnd + rg
		local low = bh * 0.55
		b:box(0, rh, 0, W, low, L - 0.8, color, Plastic, paint)
		-- front half (bonnet and cab) at full height
		local fz0, fz1 = front + 0.4, cabEnd
		b:box(0, rh + low, (fz0 + fz1) / 2, W, bh - low, fz1 - fz0, color, Plastic, paint)
		-- the load bed: sides, tailgate and a dark liner
		local bz0, bz1 = cabEnd + 0.3, rear - 0.4
		local bedMid, bedLen = (bz0 + bz1) / 2, bz1 - bz0
		for _, sx in { -1, 1 } do
			b:box(sx * (W / 2 - 0.2), rh + low, bedMid, 0.4, bh - low + 0.25, bedLen, color, Plastic, paint)
			b:box(sx * (W / 2 - 0.2), bodyTop + 0.25, bedMid, 0.5, 0.12, bedLen, TRIM, Plastic)
		end
		b:box(0, rh + low, rear - 0.6, W - 0.8, bh - low + 0.25, 0.4, color, Plastic, paint)
		b:box(0, rh + low, cabEnd + 0.15, W - 0.8, bh - low + 0.25, 0.3, color, Plastic, paint)
		b:box(0, rh + low, bedMid, W - 0.8, 0.06, bedLen - 0.4, rgb(35, 35, 38), Enum.Material.DiamondPlate)
	else
		b:box(0, rh, 0, W, bh, L - 0.8, color, Plastic, paint)
	end
	-- a panel line on the bonnet
	b:box(0, bodyTop, (front + 0.6 + hoodEnd) / 2, W - 1.4, 0.05, hoodEnd - front - 1.2, lighter, Plastic, paint)

	-- glass, pillars and roof
	if style == "van" then
		-- tall load box behind a short bonnet
		b:wedge(0, bodyTop, hoodEnd + ws / 2, W - 0.6, ch, ws, GLASS, Glass, glassOpts())
		local boxLen = rear - 0.4 - roofStart
		b:box(0, bodyTop, roofStart + boxLen / 2, W, ch, boxLen, color, Plastic, paint)
		b:box(0, roofY, roofStart + boxLen / 2, W - 0.3, 0.2, boxLen - 0.2, lighter, Plastic)
		for _, sx in { -1, 1 } do
			-- cab side windows
			b:box(sx * (W / 2 + 0.02), bodyTop + 0.5, roofStart + 1.5, 0.05, ch - 1.3, 2.6, GLASS, Glass, glassOpts())
			-- sliding door seam and rail
			b:box(sx * (W / 2 + 0.02), rh + 0.3, roofStart + 6.4, 0.05, bh + ch - 0.8, 0.07, darker, Plastic)
			b:box(sx * (W / 2 + 0.03), bodyTop + ch * 0.55, roofStart + 6.6, 0.06, 0.12, 6, TRIM, Plastic)
			-- company name on the side
			local r = if sx < 0 then 90 else -90
			b:sign(sx * (W / 2 + 0.05), bodyTop + 0.6, roofStart + 6.8, 6.5, 1.8, "PALM EXPRESS", {
				fg = rgb(30, 90, 160),
				font = Enum.Font.GothamBlack,
				rot = r,
				depth = 0.04,
				maxDistance = 120,
			})
		end
		-- back doors
		b:box(0, rh + 0.3, rear - 0.37, 0.06, bh + ch - 0.8, 0.05, darker, Plastic)
		for _, sx in { -1, 1 } do
			b:box(sx * 1.6, bodyTop + 1.2, rear - 0.37, 2.4, 1.6, 0.05, GLASS, Glass, glassOpts())
		end
	else
		b:wedge(0, bodyTop, hoodEnd + ws / 2, W - 0.7, ch, ws, GLASS, Glass, glassOpts())
		local roofLen = roofEnd - roofStart
		b:box(0, bodyTop, roofStart + roofLen / 2, W - 0.6, ch, roofLen, GLASS, Glass, glassOpts())
		if rg > 0.6 then
			b:wedge(0, bodyTop, roofEnd + rg / 2, W - 0.7, ch, rg, GLASS, Glass, glassOpts({ rot = 180 }))
		end
		b:box(0, roofY, roofStart + roofLen / 2 - 0.05, W - 0.45, 0.28, roofLen + 0.4, color, Plastic, paint)

		-- pillars
		local aLen = math.sqrt(ws * ws + ch * ch)
		local aTilt = -math.deg(math.atan2(ch, ws))
		for _, sx in { -1, 1 } do
			local px = sx * (W / 2 - 0.3)
			b:box(px, bodyTop + ch / 2 - 0.15, hoodEnd + ws / 2, 0.32, 0.3, aLen, color, Plastic, { tilt = aTilt })
			b:box(sx * (W / 2 - 0.27), bodyTop, roofStart + roofLen * 0.45, 0.3, ch, 0.4, color, Plastic)
			if rg > 0.6 then
				local cLen = math.sqrt(rg * rg + ch * ch)
				local cTilt = math.deg(math.atan2(ch, rg))
				b:box(px, bodyTop + ch / 2 - 0.15, roofEnd + rg / 2, 0.32, 0.3, cLen, color, Plastic, { tilt = cTilt })
			else
				b:box(sx * (W / 2 - 0.27), bodyTop, roofEnd - 0.2, 0.3, ch, 0.4, color, Plastic)
			end
		end
	end

	-- bumpers, grille, lights and number plates ------------------------------------
	local bumperColor = if style == "sports" or style == "taxi" then darker else rgb(45, 45, 50)
	if style == "suv" or style == "pickup" or style == "van" then
		bumperColor = rgb(55, 55, 60)
	end
	b:box(0, rh - 0.15, front + 0.45, W + 0.12, 0.85, 0.9, bumperColor, Plastic)
	b:box(0, rh - 0.15, rear - 0.45, W + 0.12, 0.85, 0.9, bumperColor, Plastic)
	local grilleW = if style == "sports" then W * 0.6 else W * 0.46
	local grilleH = if style == "sports" then 0.4 else bh * 0.42
	local grilleY = if style == "sports" then rh + 0.05 else rh + 0.78
	b:box(0, grilleY, front + 0.36, grilleW, grilleH, 0.1, TRIM, Plastic)
	if style == "sedan" or style == "taxi" or style == "suv" or style == "pickup" then
		b:box(0, grilleY + grilleH - 0.12, front + 0.34, grilleW + 0.1, 0.1, 0.1, CHROME, Metal)
		b:box(0, grilleY + 0.05, front + 0.34, grilleW + 0.1, 0.1, 0.1, CHROME, Metal)
	end

	local lightY = bodyTop - 0.75
	for _, sx in { -1, 1 } do
		local head = b:box(sx * (W / 2 - 1.05), lightY, front + 0.36, 1.5, 0.5, 0.1, rgb(255, 250, 225), Neon)
		head.Name = "Headlight"
		-- one real light per car is plenty (lights are costly)
		local beam = if sx < 0 then Instance.new("SpotLight") else nil
		if beam then
			beam.Name = "Beam"
			beam.Face = Enum.NormalId.Front
			beam.Range = 70
			beam.Brightness = 4
			beam.Color = rgb(255, 245, 220)
			beam.Shadows = false
			beam.Enabled = false
			beam.Angle = 80
			beam.Parent = head
		end
		-- small orange indicator beside each headlight
		b:box(sx * (W / 2 - 0.15), lightY, front + 0.36, 0.3, 0.5, 0.1, rgb(255, 150, 40), Plastic)

		local tail = b:box(sx * (W / 2 - 1), lightY, rear - 0.36, 1.4, 0.5, 0.1, rgb(140, 25, 25), Plastic)
		tail.Name = "Taillight"
		tail:SetAttribute("IsLamp", true)
		local rev = b:box(sx * (W / 2 - 2.05), lightY, rear - 0.36, 0.6, 0.5, 0.1, rgb(170, 170, 175), Plastic)
		rev.Name = "ReverseLight"
		-- mirrors
		if style ~= "van" then
			b:box(sx * (W / 2 + 0.3), bodyTop + 0.05, hoodEnd + 0.55, 0.6, 0.45, 0.35, color, Plastic)
		else
			b:box(sx * (W / 2 + 0.35), bodyTop + 0.6, hoodEnd + ws + 0.2, 0.35, 1, 0.25, TRIM, Plastic)
		end
		-- dark sill between the wheels
		b:box(sx * (W / 2 + 0.03), rh + 0.02, 0, 0.06, 0.3, spec.Wheelbase - 2 * spec.WheelRadius - 0.8, TRIM, Plastic)
		-- door seams and handles
		local doorFront = roofStart + 0.2
		local doorMid = roofStart + (roofEnd - roofStart) * 0.45
		if style ~= "van" then
			b:box(sx * (W / 2 + 0.02), rh + 0.3, doorFront, 0.05, bh - 0.5, 0.07, darker, Plastic)
			b:box(sx * (W / 2 + 0.02), rh + 0.3, doorMid, 0.05, bh - 0.5, 0.07, darker, Plastic)
			b:box(sx * (W / 2 + 0.06), bodyTop - 0.6, doorMid - 0.7, 0.1, 0.18, 0.7, CHROME, Metal)
			if style == "sedan" or style == "taxi" or style == "suv" then
				b:box(sx * (W / 2 + 0.02), rh + 0.3, roofEnd - 0.1, 0.05, bh - 0.5, 0.07, darker, Plastic)
				b:box(sx * (W / 2 + 0.06), bodyTop - 0.6, roofEnd - 0.8, 0.1, 0.18, 0.7, CHROME, Metal)
			end
		end
	end
	-- number plates
	local plate = plateText(rng)
	b:sign(
		0,
		rh + 0.02,
		front - 0.05,
		2.3,
		0.75,
		plate,
		{ bg = rgb(240, 240, 235), fg = rgb(30, 50, 120), depth = 0.08, maxDistance = 60, pps = 40 }
	)
	b:sign(
		0,
		rh + 0.02,
		rear + 0.05,
		2.3,
		0.75,
		plate,
		{ bg = rgb(240, 240, 235), fg = rgb(30, 50, 120), depth = 0.08, maxDistance = 60, pps = 40, rot = 180 }
	)
	-- exhaust
	b:rod(W / 2 - 1.4, rh + 0.05, rear - 0.1, 0.8, 0.35, rgb(120, 120, 125), Metal, { rot = 90 })

	-- style extras ----------------------------------------------------------------------
	if style == "taxi" then
		-- roof light
		local zr = roofStart + (roofEnd - roofStart) / 2
		b:box(0, roofY + 0.28, zr, 3.4, 0.15, 1.2, TRIM, Plastic)
		b:box(0, roofY + 0.43, zr, 3.2, 0.8, 1, rgb(255, 245, 200), Neon)
		b:sign(
			0,
			roofY + 0.48,
			zr - 0.52,
			3,
			0.7,
			"TAXI",
			{ fg = rgb(30, 30, 30), font = Enum.Font.GothamBlack, depth = 0.02, maxDistance = 150 }
		)
		b:sign(
			0,
			roofY + 0.48,
			zr + 0.52,
			3,
			0.7,
			"TAXI",
			{ fg = rgb(30, 30, 30), font = Enum.Font.GothamBlack, depth = 0.02, maxDistance = 150, rot = 180 }
		)
		-- checker band and the company name on the doors
		for _, sx in { -1, 1 } do
			b:box(sx * (W / 2 + 0.025), bodyTop - 0.5, 0.2, 0.05, 0.3, L - 3, TRIM, Plastic)
			b:sign(sx * (W / 2 + 0.05), rh + 0.35, roofStart + 1.2, 4.2, 0.8, "PALMHAVEN CAB", {
				fg = TRIM,
				font = Enum.Font.GothamBlack,
				rot = if sx < 0 then 90 else -90,
				depth = 0.03,
				maxDistance = 90,
			})
		end
	elseif style == "sports" then
		-- rear wing on two stands
		for _, sx in { -1, 1 } do
			b:box(sx * (W / 2 - 1.3), bodyTop, rear - 1.3, 0.25, 0.9, 0.5, TRIM, Plastic)
			-- side air intakes behind the doors
			b:box(sx * (W / 2 + 0.03), rh + 0.5, roofEnd + 0.4, 0.06, bh - 0.9, 1.8, TRIM, Plastic)
		end
		b:box(0, bodyTop + 0.9, rear - 1.3, W - 0.6, 0.15, 1.4, color, Plastic, paint)
		-- diffuser and twin exhausts
		b:box(0, rh - 0.3, rear - 0.6, W * 0.6, 0.3, 0.5, TRIM, Plastic)
		b:rod(-0.8, rh - 0.05, rear - 0.1, 0.8, 0.45, rgb(150, 150, 155), Metal, { rot = 90 })
		b:rod(0.8, rh - 0.05, rear - 0.1, 0.8, 0.45, rgb(150, 150, 155), Metal, { rot = 90 })
		-- haunches over the back wheels
		local hz0, hz1 = roofEnd + rg / 2 + 0.6, rear - 0.4
		b:box(0, bodyTop, (hz0 + hz1) / 2, W, 0.3, hz1 - hz0, color, Plastic, paint)
	elseif style == "muscle" then
		-- bonnet scoop and racing stripes
		b:box(0, bodyTop, (front + hoodEnd) / 2 + 0.6, 2.2, 0.45, 2.6, darker, Plastic)
		b:box(0, bodyTop + 0.1, (front + hoodEnd) / 2 - 0.71, 1.8, 0.25, 0.05, TRIM, Plastic)
		local stripe = if color.R + color.G + color.B > 1.8 then rgb(25, 25, 28) else rgb(240, 240, 240)
		for _, sx in { -0.55, 0.55 } do
			b:box(
				sx,
				bodyTop,
				(front + 0.6 + (front + hoodEnd) / 2 - 0.7) / 2,
				0.5,
				0.06,
				(front + hoodEnd) / 2 - 0.7 - front - 0.6,
				stripe,
				Plastic
			)
			b:box(
				sx,
				roofY + 0.28,
				roofStart + (roofEnd - roofStart) / 2,
				0.5,
				0.04,
				roofEnd - roofStart,
				stripe,
				Plastic
			)
			b:box(
				sx,
				bodyTop,
				(roofEnd + rg + rear - 0.4) / 2,
				0.5,
				0.06,
				rear - 0.4 - roofEnd - rg - 0.2,
				stripe,
				Plastic
			)
		end
		b:box(0, bodyTop, rear - 0.6, W - 0.4, 0.3, 0.3, darker, Plastic)
	elseif style == "suv" then
		for _, sx in { -1, 1 } do
			-- roof rails
			b:box(
				sx * (W / 2 - 0.7),
				roofY + 0.28,
				roofStart + (roofEnd - roofStart) / 2,
				0.2,
				0.25,
				roofEnd - roofStart - 1,
				TRIM,
				Plastic
			)
			-- chunky black arches
			for _, z in { -spec.Wheelbase / 2, spec.Wheelbase / 2 } do
				b:box(sx * (W / 2 + 0.06), rh + 0.6, z, 0.12, 0.5, 2 * spec.WheelRadius + 1, TRIM, Plastic)
			end
		end
		-- spare wheel on the back door
		b:rod(0, rh + bh * 0.8, rear - 0.1, 0.7, 2.2, TYRE, Plastic, { rot = 90 })
		b:rod(0, rh + bh * 0.8, rear - 0.1, 0.74, 1.2, CHROME, Metal, { rot = 90 })
	elseif style == "hatch" then
		-- little roof spoiler
		b:box(0, roofY - 0.1, roofEnd + 0.3, W - 0.8, 0.18, 0.7, color, Plastic, { tilt = 8 })
	elseif style == "pickup" then
		-- roll bar behind the cab
		for _, sx in { -1, 1 } do
			b:box(sx * (W / 2 - 0.4), bodyTop + 0.25, roofEnd + rg + 0.7, 0.25, 2, 0.25, TRIM, Metal)
		end
		b:box(0, bodyTop + 2.25, roofEnd + rg + 0.7, W - 0.6, 0.25, 0.25, TRIM, Metal)
	end

	-- inside: dashboard, seats and steering wheel (you can see them through the glass)
	local dx, seatTop, sz = VehicleModels.seatPosition(spec)
	b:box(0, bodyTop - 0.4, roofStart - 0.1, W - 1, 0.7, 1.3, INTERIOR, Plastic)
	for _, x in { dx, -dx } do
		b:box(x, seatTop - 0.55, sz, 1.9, 0.5, 1.9, INTERIOR, Fabric)
		b:box(x, seatTop - 0.1, sz + 1.05, 1.9, 2.5, 0.45, INTERIOR, Fabric, { tilt = 10 })
	end
	if style == "sedan" or style == "taxi" or style == "suv" or style == "hatch" then
		b:box(0, seatTop - 0.55, sz + 2.6, W - 1.4, 0.5, 1.6, INTERIOR, Fabric)
	end
	b:rod(dx, seatTop + 1.25, sz - 1.85, 0.2, 1.4, TRIM, Plastic, { rot = 90, tilt = 20 })
end

-- Wheels ------------------------------------------------------------------------------

local function buildWheel(
	model: Model,
	spot: CFrame,
	spec,
	x: number,
	z: number,
	rimColor: Color3,
	name: string
): BasePart
	local wheelModel = Instance.new("Model")
	wheelModel.Name = name
	wheelModel.Parent = model
	local w = Kit.builder(wheelModel, spot)
	local r, ww = spec.WheelRadius, spec.WheelWidth
	local sx = math.sign(x)
	local tyre = w:rod(x, r, z, ww, 2 * r, TYRE, Plastic)
	tyre.Name = "Tyre"
	w:rod(x, r, z, ww + 0.06, 2 * r * 0.62, rimColor, Metal)
	local face = x + sx * (ww / 2 + 0.05)
	-- spokes, so you can see the wheel turning
	w:box(face, r - r * 0.58, z, 0.06, 2 * r * 0.58, 0.28, rimColor:Lerp(Color3.new(0, 0, 0), 0.3), Metal)
	w:box(face, r - 0.14, z, 0.06, 0.28, 2 * r * 0.58, rimColor:Lerp(Color3.new(0, 0, 0), 0.3), Metal)
	w:rod(face + sx * 0.02, r, z, 0.08, 0.5, CHROME, Metal)
	return tyre
end

-- Driver you can see in traffic cars --------------------------------------------------

local SKIN = { rgb(255, 220, 185), rgb(234, 184, 146), rgb(198, 134, 96), rgb(141, 85, 54), rgb(94, 60, 40) }
local SHIRTS = {
	rgb(200, 60, 60),
	rgb(60, 110, 200),
	rgb(240, 240, 240),
	rgb(40, 40, 45),
	rgb(70, 160, 90),
	rgb(230, 120, 170),
	rgb(240, 200, 60),
}

function VehicleModels.addDriver(model: Model, chassis: BasePart, spec, rng: Random): Model
	local dx, seatTop, sz = VehicleModels.seatPosition(spec)
	local base = chassis.CFrame * CFrame.new(0, -0.55, 0) -- road level under the car
	local dummy = Instance.new("Model")
	dummy.Name = "DriverDummy"
	local b = Kit.builder(dummy, base)
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local shirt = SHIRTS[rng:NextInteger(1, #SHIRTS)]
	b:box(dx, seatTop, sz + 0.2, 1.9, 2, 1, shirt, Plastic)
	b:box(dx, seatTop + 2, sz + 0.2, 0.7, 0.25, 0.6, skin, Plastic)
	b:box(dx, seatTop + 2.2, sz + 0.2, 1.15, 1.15, 1.15, skin, Plastic)
	b:box(dx, seatTop + 3.2, sz + 0.25, 1.2, 0.3, 1.2, rgb(40, 30, 25), Plastic)
	for _, ax in { -1.2, 1.2 } do
		b:box(dx + ax, seatTop + 0.9, sz - 0.6, 0.6, 0.6, 2, shirt, Plastic)
	end
	for _, part in dummy:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CastShadow = false
			part.CollisionGroup = "Car"
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = part
			weld.Parent = part
		end
	end
	dummy.Parent = model
	for _, part in dummy:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	return dummy
end

-- The whole vehicle -----------------------------------------------------------------

export type Built = {
	model: Model,
	chassis: BasePart,
	hull: BasePart,
	seat: VehicleSeat,
	prompt: ProximityPrompt,
	drive: LinearVelocity,
	turn: AngularVelocity,
	spec: any,
	kind: string,
}

-- spot: a point on the road under the middle of the car, facing the way it
-- should point. parent: the folder to put it in.
function VehicleModels.build(kind: string, spot: CFrame, color: Color3?, rng: Random, parent: Instance): Built
	local spec = VehicleTypes.get(kind)
	local L, W = spec.Length, spec.Width
	local paint = color or spec.Colors[rng:NextInteger(1, #spec.Colors)]

	local model = Instance.new("Model")
	model.Name = spec.Label
	model:SetAttribute("Kind", kind)
	model:SetAttribute("IsVehicle", true)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local function plain(name: string, size: Vector3, cf: CFrame): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cf
		p.Anchored = true
		p.Transparency = 1
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		return p
	end

	local chassis = plain("Chassis", Vector3.new(W - 0.4, 1, L - 1), spot * CFrame.new(0, 0.55, 0))
	chassis.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
	chassis.RootPriority = 100
	chassis.CanQuery = true

	local hullH = spec.BodyHeight + spec.CabinHeight * 0.85
	local hull =
		plain("Hull", Vector3.new(W - 0.1, hullH, L - 0.5), spot * CFrame.new(0, spec.RideHeight + hullH / 2, 0))
	hull.Massless = true
	hull.CanTouch = false

	local bodyRoot = plain("BodyRoot", Vector3.new(1, 1, 1), chassis.CFrame)
	bodyRoot.CanCollide = false
	bodyRoot.CanQuery = false
	bodyRoot.CanTouch = false
	bodyRoot.Massless = true

	-- everything you see
	local bodyModel = Instance.new("Model")
	bodyModel.Name = "Body"
	bodyModel.Parent = model
	buildBody(Kit.builder(bodyModel, spot), spec, paint, rng)

	local rimColor = if spec.Style == "sports" or spec.Style == "muscle" then rgb(40, 40, 44) else CHROME
	if spec.Style == "suv" or spec.Style == "pickup" then
		rimColor = rgb(170, 172, 178)
	end
	local tyres = {}
	local wx = W / 2 - spec.WheelWidth / 2 + 0.12
	for _, w in
		{
			{ "WheelFL", -wx, -spec.Wheelbase / 2, true },
			{ "WheelFR", wx, -spec.Wheelbase / 2, true },
			{ "WheelRL", -wx, spec.Wheelbase / 2, false },
			{ "WheelRR", wx, spec.Wheelbase / 2, false },
		}
	do
		local tyre = buildWheel(model, spot, spec, w[2], w[3], rimColor, w[1])
		table.insert(tyres, { tyre = tyre, steer = w[4] })
	end

	-- driver's seat
	local dx, seatTop, sz = VehicleModels.seatPosition(spec)
	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(1.8, 0.4, 1.8)
	seat.CFrame = spot * CFrame.new(dx, seatTop - 0.2, sz)
	seat.Transparency = 1
	seat.CanCollide = false
	seat.Anchored = true
	seat.HeadsUpDisplay = false
	-- only the "E" prompt seats you (no sitting down by brushing past)
	seat.CanTouch = false
	seat.MaxSpeed = 0 -- our own scripts do the driving
	seat.Torque = 0
	seat.Massless = true
	seat:SetAttribute("IsCar", true)
	seat.Parent = model

	-- Tidy up every visible part: no collisions, no weight, glued in place
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Car"
			if part ~= chassis and part ~= hull and part ~= seat then
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.Massless = true
			end
		end
	end
	for _, part in bodyModel:GetDescendants() do
		if part:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = bodyRoot
			weld.Part1 = part
			weld.Parent = part
		end
	end
	local bodyJoint = Instance.new("Weld")
	bodyJoint.Name = "BodyJoint"
	bodyJoint.Part0 = chassis
	bodyJoint.Part1 = bodyRoot
	bodyJoint.C0 = CFrame.new()
	bodyJoint.C1 = CFrame.new()
	bodyJoint.Parent = bodyRoot

	for _, w in tyres do
		local tyre = w.tyre
		for _, part in (tyre.Parent :: Instance):GetChildren() do
			if part:IsA("BasePart") and part ~= tyre then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = tyre
				weld.Part1 = part
				weld.Parent = part
			end
		end
		local joint = Instance.new("Weld")
		joint.Name = "WheelJoint"
		joint.Part0 = chassis
		joint.Part1 = tyre
		joint.C0 = chassis.CFrame:ToObjectSpace(tyre.CFrame)
		joint.C1 = CFrame.new()
		joint:SetAttribute("BaseC0", joint.C0)
		joint:SetAttribute("Steer", w.steer)
		joint:SetAttribute("Radius", spec.WheelRadius)
		joint.Parent = tyre
	end
	for _, part in { hull, seat } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chassis
		weld.Part1 = part
		weld.Parent = part
	end

	-- the movers (see CarController and Traffic)
	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = chassis

	local drive = Instance.new("LinearVelocity")
	drive.Name = "DriveVelocity"
	drive.Attachment0 = center
	drive.RelativeTo = Enum.ActuatorRelativeTo.World
	drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	drive.PrimaryTangentAxis = Vector3.xAxis
	drive.SecondaryTangentAxis = Vector3.zAxis
	drive.PlaneVelocity = Vector2.zero
	drive.MaxForce = 0
	drive.Parent = chassis

	-- also keeps the car from ever tipping over
	local turn = Instance.new("AngularVelocity")
	turn.Name = "DriveTurn"
	turn.Attachment0 = center
	turn.RelativeTo = Enum.ActuatorRelativeTo.World
	turn.AngularVelocity = Vector3.zero
	turn.MaxTorque = 0
	turn.Parent = chassis

	-- "Press E"
	local promptPoint = Instance.new("Attachment")
	promptPoint.Name = "PromptPoint"
	promptPoint.Position = Vector3.new(-(W / 2 + 0.8), 1.6, sz)
	promptPoint.Parent = chassis
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Drive"
	prompt.ObjectText = spec.Label
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptPoint

	model.PrimaryPart = chassis
	model.Parent = parent
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	CollectionService:AddTag(model, "Vehicle")

	return {
		model = model,
		chassis = chassis,
		hull = hull,
		seat = seat,
		prompt = prompt,
		drive = drive,
		turn = turn,
		spec = spec,
		kind = kind,
	}
end

return VehicleModels
