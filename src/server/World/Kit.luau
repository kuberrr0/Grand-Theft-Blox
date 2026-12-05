-- The building blocks every other World script uses to make parts.
--
-- A "builder" remembers a position and direction (a CFrame). Everything
-- you make with it is placed relative to that spot, so a whole room of
-- furniture can be turned or moved just by changing the builder.
--
-- Conventions (in the builder's own space):
--   * -Z is "front". For a building that is the street side.
--   * box / cyl take the BOTTOM of the part as y (y = 0 sits on the floor).
--   * ball / rod take the CENTER of the part as y.
--   * signs show their text on the side that faces -Z.

local Kit = {}

local EMPTY = {}

Kit.White = Color3.fromRGB(245, 245, 242)
Kit.Black = Color3.fromRGB(25, 25, 28)
Kit.Glass = Color3.fromRGB(170, 205, 225)
Kit.Metal = Color3.fromRGB(150, 152, 158)
Kit.DarkMetal = Color3.fromRGB(60, 62, 68)
Kit.Gold = Color3.fromRGB(212, 175, 55)
Kit.Silver = Color3.fromRGB(200, 205, 215)
Kit.Wood = Color3.fromRGB(125, 85, 55)
Kit.LightWood = Color3.fromRGB(190, 150, 105)
Kit.WarmLight = Color3.fromRGB(255, 236, 200)
Kit.CoolLight = Color3.fromRGB(225, 240, 255)

local Builder = {}
Builder.__index = Builder

export type Builder = typeof(setmetatable({} :: { parent: Instance, cf: CFrame }, Builder))

function Kit.builder(parent: Instance, cf: CFrame): Builder
	return setmetatable({ parent = parent, cf = cf }, Builder)
end

-- A new builder moved (and turned by rot degrees) from this one
function Builder.at(self: Builder, x: number, y: number, z: number, rot: number?): Builder
	return Kit.builder(self.parent, self.cf * CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(rot or 0), 0))
end

-- Same spot, but new parts go into a different folder or model
function Builder.into(self: Builder, parent: Instance): Builder
	return Kit.builder(parent, self.cf)
end

-- Make a new Model under this builder's parent and return a builder for it
function Builder.group(self: Builder, name: string): (Builder, Model)
	local model = Instance.new("Model")
	model.Name = name
	model.Parent = self.parent
	return Kit.builder(model, self.cf), model
end

function Builder.toWorld(self: Builder, x: number, y: number, z: number): Vector3
	return (self.cf * CFrame.new(x, y, z)).Position
end

local function finish(part: BasePart, size: Vector3, color: Color3, material: Enum.Material?, extra)
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanTouch = false
	-- small things do not need to cast shadows; this keeps the city fast
	if math.max(size.X, size.Y, size.Z) < 3 then
		part.CastShadow = false
	end
	if extra.collide == false then
		part.CanCollide = false
	end
	if extra.transparency then
		part.Transparency = extra.transparency
	end
	if extra.reflect then
		part.Reflectance = extra.reflect
	end
	if extra.name then
		part.Name = extra.name
	end
	if extra.shadow == false then
		part.CastShadow = false
	end
end

local function orient(cf: CFrame, extra): CFrame
	if extra.rot then
		cf *= CFrame.Angles(0, math.rad(extra.rot), 0)
	end
	if extra.tilt then
		cf *= CFrame.Angles(math.rad(extra.tilt), 0, 0)
	end
	if extra.roll then
		cf *= CFrame.Angles(0, 0, math.rad(extra.roll))
	end
	return cf
end

-- A plain block. (x, y, z) is the middle of its bottom face.
-- extra: rot (turn, degrees), tilt (lean forward/back), roll, collide,
-- transparency, reflect, name, shadow
function Builder.box(
	self: Builder,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material?,
	extra: { [string]: any }?
): Part
	local e = extra or EMPTY
	local part = Instance.new("Part")
	local size = Vector3.new(sx, sy, sz)
	part.Size = size
	part.CFrame = orient(self.cf * CFrame.new(x, y + sy / 2, z), e)
	finish(part, size, color, material, e)
	part.Parent = self.parent
	return part
end

-- An upright cylinder (like a pillar or a stool). y is its bottom.
function Builder.cyl(
	self: Builder,
	x: number,
	y: number,
	z: number,
	height: number,
	diameter: number,
	color: Color3,
	material: Enum.Material?,
	extra: { [string]: any }?
): Part
	local e = extra or EMPTY
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local size = Vector3.new(height, diameter, diameter)
	part.Size = size
	part.CFrame = orient(self.cf * CFrame.new(x, y + height / 2, z), e) * CFrame.Angles(0, 0, math.rad(90))
	finish(part, size, color, material, e)
	part.Parent = self.parent
	return part
end

-- A lying-down cylinder along the builder's X axis (use extra.rot = 90
-- to point it along Z). (x, y, z) is its center.
function Builder.rod(
	self: Builder,
	x: number,
	y: number,
	z: number,
	length: number,
	diameter: number,
	color: Color3,
	material: Enum.Material?,
	extra: { [string]: any }?
): Part
	local e = extra or EMPTY
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	local size = Vector3.new(length, diameter, diameter)
	part.Size = size
	part.CFrame = orient(self.cf * CFrame.new(x, y, z), e)
	finish(part, size, color, material, e)
	part.Parent = self.parent
	return part
end

-- A ball. (x, y, z) is its center.
function Builder.ball(
	self: Builder,
	x: number,
	y: number,
	z: number,
	diameter: number,
	color: Color3,
	material: Enum.Material?,
	extra: { [string]: any }?
): Part
	local e = extra or EMPTY
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	local size = Vector3.new(diameter, diameter, diameter)
	part.Size = size
	part.CFrame = self.cf * CFrame.new(x, y, z)
	finish(part, size, color, material, e)
	part.Parent = self.parent
	return part
end

-- A ramp shape. The tall side is at +Z, the slope faces -Z. y is its bottom.
function Builder.wedge(
	self: Builder,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	sz: number,
	color: Color3,
	material: Enum.Material?,
	extra: { [string]: any }?
): WedgePart
	local e = extra or EMPTY
	local part = Instance.new("WedgePart")
	local size = Vector3.new(sx, sy, sz)
	part.Size = size
	part.CFrame = orient(self.cf * CFrame.new(x, y + sy / 2, z), e)
	finish(part, size, color, material, e)
	part.Parent = self.parent
	return part
end

-- A flat panel with writing on it, readable from the -Z side.
-- opts: bg (panel colour; leave out for letters only), fg (text colour),
-- font, glow (bright, ignores shadows), rot, depth, material, pps
function Builder.sign(
	self: Builder,
	x: number,
	y: number,
	z: number,
	sx: number,
	sy: number,
	text: string,
	opts: { [string]: any }?
): Part
	local o = opts or EMPTY
	local depth = o.depth or 0.3
	local part = self:box(x, y, z, sx, sy, depth, o.bg or Kit.White, o.material, { rot = o.rot, collide = false })
	part.Name = "Sign"
	if not o.bg then
		part.Transparency = 1
	end
	part.CastShadow = false

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = o.pps or 30
	gui.MaxDistance = o.maxDistance or 260
	if o.glow then
		gui.LightInfluence = 0
		gui.Brightness = 1.6
	else
		gui.LightInfluence = 1
	end

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = o.fg or Kit.Black
	label.Font = o.font or Enum.Font.GothamBold
	if o.stroke then
		label.TextStrokeColor3 = o.stroke
		label.TextStrokeTransparency = 0.3
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.04, 0)
	pad.PaddingRight = UDim.new(0.04, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = label
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 400
	limit.Parent = label
	label.Parent = gui
	gui.Parent = part
	return part
end

-- A glowing ceiling fixture hanging from height y. Purely for looks
-- unless opts.range is given, which adds a real light.
function Builder.lamp(self: Builder, x: number, y: number, z: number, opts: { [string]: any }?): Part
	local o = opts or EMPTY
	local sx, sz = o.sx or 4, o.sz or 1.2
	local fixture = self:box(x, y - 0.25, z, sx, 0.25, sz, o.color or Kit.WarmLight, Enum.Material.Neon, { collide = false })
	fixture.Name = "Light"
	if o.range then
		local light = Instance.new("PointLight")
		light.Range = o.range
		light.Brightness = o.brightness or 1
		light.Color = o.lightColor or o.color or Kit.WarmLight
		light.Shadows = false
		light.Parent = fixture
	end
	return fixture
end

-- A real light with no visible part (put it on an existing part)
function Kit.pointLight(part: BasePart, range: number, brightness: number, color: Color3?)
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color or Kit.WarmLight
	light.Shadows = false
	light.Parent = part
	return light
end

-- A straight wall from (ax, az) to (bx, bz) along X or along Z, starting
-- at y = 0. Openings are cut out of it:
--   { from = 4, to = 10, bottom = 0, top = 9, glass = true }
-- "from" and "to" are distances along the wall from its start point.
-- With glass = true the hole gets a window pane; otherwise it stays open.
function Builder.wall(
	self: Builder,
	ax: number,
	az: number,
	bx: number,
	bz: number,
	height: number,
	thick: number,
	color: Color3,
	material: Enum.Material?,
	openings: { { [string]: any } }?,
	glassColor: Color3?
): { BasePart }
	local made = {}
	local dx, dz = bx - ax, bz - az
	local len = math.sqrt(dx * dx + dz * dz)
	if len < 0.05 then
		return made
	end
	local dirX, dirZ = dx / len, dz / len
	local alongX = math.abs(dirX) > math.abs(dirZ)
	local holes = openings or {}

	local cuts = { 0, len }
	for _, o in holes do
		table.insert(cuts, math.clamp(o.from, 0, len))
		table.insert(cuts, math.clamp(o.to, 0, len))
	end
	table.sort(cuts)

	local function piece(s: number, e: number, y0: number, y1: number, isGlass: boolean)
		if y1 - y0 < 0.05 then
			return
		end
		local mid = (s + e) / 2
		local px, pz = ax + dirX * mid, az + dirZ * mid
		local l = e - s
		local sx, sz = thick, l
		if alongX then
			sx, sz = l, thick
		end
		local part
		if isGlass then
			-- a hair shorter than the hole so its ends don't sit on the wall's faces
			local gx, gz = 0.3, l - 0.04
			if alongX then
				gx, gz = l - 0.04, 0.3
			end
			part = self:box(px, y0, pz, gx, y1 - y0, gz, glassColor or Kit.Glass, Enum.Material.Glass, {
				transparency = 0.55,
				reflect = 0.15,
				name = "Window",
			})
			-- frame along the bottom and top of the pane
			local fx, fz = thick + 0.1, l - 0.02
			if alongX then
				fx, fz = l - 0.02, thick + 0.1
			end
			self:box(px, y0 - 0.25, pz, fx, 0.3, fz, Kit.DarkMetal, Enum.Material.Metal, { collide = false })
			self:box(px, y1 - 0.05, pz, fx, 0.3, fz, Kit.DarkMetal, Enum.Material.Metal, { collide = false })
		else
			part = self:box(px, y0, pz, sx, y1 - y0, sz, color, material, { name = "Wall" })
		end
		table.insert(made, part)
	end

	for i = 1, #cuts - 1 do
		local s, e = cuts[i], cuts[i + 1]
		if e - s < 0.05 then
			continue
		end
		local over = {}
		for _, o in holes do
			if o.from <= s + 0.01 and o.to >= e - 0.01 then
				table.insert(over, o)
			end
		end
		table.sort(over, function(a, b)
			return a.bottom < b.bottom
		end)
		local y = 0
		for _, o in over do
			if o.bottom > y then
				piece(s, e, y, o.bottom, false)
			end
			if o.glass then
				piece(s, e, math.max(o.bottom, y), o.top, true)
			end
			y = math.max(y, o.top)
		end
		if y < height then
			piece(s, e, y, height, false)
		end
	end
	return made
end

function Kit.pick(rng: Random, list: { any }): any
	return list[rng:NextInteger(1, #list)]
end

return Kit
