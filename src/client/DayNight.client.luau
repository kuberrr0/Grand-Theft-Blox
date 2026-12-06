-- Day and night, drawn on your own screen (every player sees the same
-- time, because the clock comes from Shared/DayCycle):
--   * the sun crosses the sky smoothly and shadows follow it;
--   * the sky, haze, clouds and colours change through the day, with
--     orange sunrises, golden evenings, pink-purple dusk and blue nights;
--   * street lamps flicker on one by one at dusk and go off at dawn;
--   * office and flat windows light up through the evening, some all
--     night, some only until bedtime.
-- Car headlights and tail lights follow the same clock (VehicleVisuals).

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DayCycle = require(Shared:WaitForChild("DayCycle"))

local rgb = Color3.fromRGB

-- The look of the world at different hours ---------------------------------------
-- Between two of these the game blends smoothly. Roblox's sun rises at
-- about 6:00 and sets at about 18:00.

type Look = { [string]: any }

local NIGHT: Look = {
	Brightness = 1.1,
	Exposure = -0.05,
	Ambient = rgb(78, 80, 96), -- indoors, away from lamps
	Outdoor = rgb(62, 70, 102),
	ShiftTop = rgb(120, 140, 200), -- moonlight tint
	Softness = 0.5,
	AtmoColor = rgb(45, 52, 80),
	AtmoDecay = rgb(25, 30, 55),
	AtmoDensity = 0.33,
	AtmoHaze = 1.3,
	AtmoGlare = 0,
	Tint = rgb(200, 212, 255),
	Lift = -0.01,
	Contrast = 0.12,
	Saturation = -0.1,
	Bloom = 1,
	BloomSize = 30,
	BloomThreshold = 0.95,
	Rays = 0,
	Clouds = rgb(70, 78, 105),
}

local LOOKS: { { hour: number, look: Look } } = {
	{ hour = 0, look = NIGHT },
	{ hour = 4.6, look = NIGHT },
	{
		hour = 5.5, -- first light: deep blue
		look = {
			Brightness = 1.2,
			Exposure = -0.1,
			Ambient = rgb(82, 84, 100),
			Outdoor = rgb(85, 92, 128),
			ShiftTop = rgb(150, 160, 210),
			Softness = 0.5,
			AtmoColor = rgb(110, 120, 165),
			AtmoDecay = rgb(120, 95, 130),
			AtmoDensity = 0.34,
			AtmoHaze = 1.6,
			AtmoGlare = 0.1,
			Tint = rgb(215, 220, 255),
			Lift = 0,
			Contrast = 0.1,
			Saturation = -0.02,
			Bloom = 0.9,
			BloomSize = 28,
			BloomThreshold = 1,
			Rays = 0,
			Clouds = rgb(150, 140, 175),
		},
	},
	{
		hour = 6.3, -- sunrise: orange and pink
		look = {
			Brightness = 2,
			Exposure = 0,
			Ambient = rgb(92, 90, 100),
			Outdoor = rgb(150, 128, 128),
			ShiftTop = rgb(255, 170, 120),
			Softness = 0.35,
			AtmoColor = rgb(255, 188, 150),
			AtmoDecay = rgb(205, 110, 95),
			AtmoDensity = 0.35,
			AtmoHaze = 2,
			AtmoGlare = 0.7,
			Tint = rgb(255, 228, 205),
			Lift = 0.01,
			Contrast = 0.07,
			Saturation = 0.14,
			Bloom = 0.7,
			BloomSize = 26,
			BloomThreshold = 1.2,
			Rays = 0.13,
			Clouds = rgb(255, 200, 185),
		},
	},
	{
		hour = 7.8, -- morning
		look = {
			Brightness = 2.5,
			Exposure = 0,
			Ambient = rgb(95, 95, 105),
			Outdoor = rgb(140, 140, 150),
			ShiftTop = rgb(255, 230, 200),
			Softness = 0.22,
			AtmoColor = rgb(222, 208, 192),
			AtmoDecay = rgb(140, 125, 110),
			AtmoDensity = 0.3,
			AtmoHaze = 1.2,
			AtmoGlare = 0.25,
			Tint = rgb(255, 248, 238),
			Lift = 0,
			Contrast = 0.05,
			Saturation = 0.09,
			Bloom = 0.5,
			BloomSize = 24,
			BloomThreshold = 1.4,
			Rays = 0.06,
			Clouds = rgb(255, 250, 245),
		},
	},
	{
		hour = 12.5, -- midday: bright and clear
		look = {
			Brightness = 2.8,
			Exposure = 0,
			Ambient = rgb(95, 95, 105),
			Outdoor = rgb(145, 145, 155),
			ShiftTop = rgb(255, 245, 230),
			Softness = 0.15,
			AtmoColor = rgb(215, 210, 200),
			AtmoDecay = rgb(120, 115, 105),
			AtmoDensity = 0.28,
			AtmoHaze = 1,
			AtmoGlare = 0.15,
			Tint = rgb(255, 255, 255),
			Lift = 0,
			Contrast = 0.05,
			Saturation = 0.08,
			Bloom = 0.5,
			BloomSize = 24,
			BloomThreshold = 1.4,
			Rays = 0.05,
			Clouds = rgb(255, 255, 255),
		},
	},
	{
		hour = 16.4, -- afternoon
		look = {
			Brightness = 2.6,
			Exposure = 0,
			Ambient = rgb(95, 95, 105),
			Outdoor = rgb(148, 142, 145),
			ShiftTop = rgb(255, 235, 205),
			Softness = 0.2,
			AtmoColor = rgb(228, 205, 180),
			AtmoDecay = rgb(150, 115, 90),
			AtmoDensity = 0.3,
			AtmoHaze = 1.2,
			AtmoGlare = 0.3,
			Tint = rgb(255, 245, 230),
			Lift = 0,
			Contrast = 0.06,
			Saturation = 0.1,
			Bloom = 0.5,
			BloomSize = 24,
			BloomThreshold = 1.35,
			Rays = 0.07,
			Clouds = rgb(255, 245, 230),
		},
	},
	{
		hour = 17.5, -- golden hour
		look = {
			Brightness = 2.4,
			Exposure = 0.05,
			Ambient = rgb(98, 92, 100),
			Outdoor = rgb(165, 135, 118),
			ShiftTop = rgb(255, 190, 120),
			Softness = 0.3,
			AtmoColor = rgb(255, 198, 145),
			AtmoDecay = rgb(215, 120, 80),
			AtmoDensity = 0.33,
			AtmoHaze = 1.9,
			AtmoGlare = 0.9,
			Tint = rgb(255, 228, 195),
			Lift = 0.01,
			Contrast = 0.08,
			Saturation = 0.16,
			Bloom = 0.65,
			BloomSize = 26,
			BloomThreshold = 1.2,
			Rays = 0.15,
			Clouds = rgb(255, 212, 175),
		},
	},
	{
		hour = 18.2, -- sunset: the sun touches the horizon
		look = {
			Brightness = 1.8,
			Exposure = 0.05,
			Ambient = rgb(96, 86, 100),
			Outdoor = rgb(152, 108, 112),
			ShiftTop = rgb(255, 140, 95),
			Softness = 0.4,
			AtmoColor = rgb(255, 158, 118),
			AtmoDecay = rgb(220, 88, 85),
			AtmoDensity = 0.36,
			AtmoHaze = 2.4,
			AtmoGlare = 1.3,
			Tint = rgb(255, 208, 185),
			Lift = 0.01,
			Contrast = 0.09,
			Saturation = 0.2,
			Bloom = 0.8,
			BloomSize = 28,
			BloomThreshold = 1.1,
			Rays = 0.2,
			Clouds = rgb(255, 165, 140),
		},
	},
	{
		hour = 18.9, -- dusk: pink and purple
		look = {
			Brightness = 1.35,
			Exposure = 0,
			Ambient = rgb(86, 82, 100),
			Outdoor = rgb(102, 90, 125),
			ShiftTop = rgb(200, 140, 190),
			Softness = 0.45,
			AtmoColor = rgb(170, 118, 150),
			AtmoDecay = rgb(125, 68, 112),
			AtmoDensity = 0.35,
			AtmoHaze = 1.9,
			AtmoGlare = 0.35,
			Tint = rgb(225, 205, 245),
			Lift = 0,
			Contrast = 0.1,
			Saturation = 0.06,
			Bloom = 0.9,
			BloomSize = 30,
			BloomThreshold = 1,
			Rays = 0.02,
			Clouds = rgb(185, 140, 170),
		},
	},
	{
		hour = 19.7, -- blue hour
		look = {
			Brightness = 1.15,
			Exposure = -0.08,
			Ambient = rgb(80, 80, 98),
			Outdoor = rgb(72, 78, 112),
			ShiftTop = rgb(130, 145, 210),
			Softness = 0.5,
			AtmoColor = rgb(78, 84, 128),
			AtmoDecay = rgb(48, 48, 90),
			AtmoDensity = 0.34,
			AtmoHaze = 1.5,
			AtmoGlare = 0.05,
			Tint = rgb(205, 212, 255),
			Lift = -0.01,
			Contrast = 0.11,
			Saturation = -0.05,
			Bloom = 1,
			BloomSize = 30,
			BloomThreshold = 0.95,
			Rays = 0,
			Clouds = rgb(105, 110, 145),
		},
	},
	{ hour = 20.8, look = NIGHT },
	{ hour = 24, look = NIGHT },
}

local function blend(a: any, b: any, t: number): any
	if typeof(a) == "Color3" then
		return (a :: Color3):Lerp(b, t)
	end
	return a + (b - a) * t
end

local function lookAt(hour: number): Look
	for i = 1, #LOOKS - 1 do
		local a, b = LOOKS[i], LOOKS[i + 1]
		if hour >= a.hour and hour < b.hour then
			local t = (hour - a.hour) / (b.hour - a.hour)
			t = t * t * (3 - 2 * t) -- ease in and out
			local out = {}
			for key, value in a.look do
				out[key] = blend(value, b.look[key], t)
			end
			return out
		end
	end
	return NIGHT
end

-- The effects CityBuilder made (looked up by name so we never touch the
-- red "hurt" filter or anything else another script adds)
local found: { [string]: Instance? } = {}
local function effect(key: string, finder: () -> Instance?): any
	local item = found[key]
	if item and item.Parent then
		return item
	end
	item = finder()
	found[key] = item
	return item
end

local function applyLook(v: Look)
	Lighting.Brightness = v.Brightness
	Lighting.ExposureCompensation = v.Exposure
	Lighting.Ambient = v.Ambient
	Lighting.OutdoorAmbient = v.Outdoor
	Lighting.ColorShift_Top = v.ShiftTop
	Lighting.ShadowSoftness = v.Softness

	local atmosphere = effect("Atmosphere", function()
		return Lighting:FindFirstChildOfClass("Atmosphere")
	end)
	if atmosphere then
		atmosphere.Color = v.AtmoColor
		atmosphere.Decay = v.AtmoDecay
		atmosphere.Density = v.AtmoDensity
		atmosphere.Haze = v.AtmoHaze
		atmosphere.Glare = v.AtmoGlare
	end
	local grade = effect("Grade", function()
		return Lighting:FindFirstChild("CityColor")
	end)
	if grade and grade:IsA("ColorCorrectionEffect") then
		grade.TintColor = v.Tint
		grade.Brightness = v.Lift
		grade.Contrast = v.Contrast
		grade.Saturation = v.Saturation
	end
	local bloom = effect("Bloom", function()
		return Lighting:FindFirstChild("CityBloom")
	end)
	if bloom and bloom:IsA("BloomEffect") then
		bloom.Intensity = v.Bloom
		bloom.Size = v.BloomSize
		bloom.Threshold = v.BloomThreshold
	end
	local rays = effect("Rays", function()
		return Lighting:FindFirstChildOfClass("SunRaysEffect")
	end)
	if rays then
		rays.Intensity = v.Rays
	end
	local clouds = effect("Clouds", function()
		return Workspace.Terrain:FindFirstChildOfClass("Clouds")
	end)
	if clouds then
		clouds.Color = v.Clouds
	end
end

-- Little helpers ----------------------------------------------------------------------

-- The same "random" numbers for a part on every screen, from where it stands
local function rngFor(part: BasePart, salt: number?): Random
	local p = part.Position
	local seed = math.floor(p.X * 7.31 + p.Y * 13.7 + p.Z * 3.17) + (salt or 0) * 7919
	return Random.new(seed)
end

local function scaled(color: Color3, k: number): Color3
	return Color3.new(color.R * k, color.G * k, color.B * k)
end

local function cameraPos(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

-- Street lamps --------------------------------------------------------------------------

local LAMP_ON = rgb(255, 214, 160)
local LAMP_OFF = rgb(205, 205, 195)
local LIGHT_RANGE = 650 -- real light pools only this close to you (the glow shows from anywhere)

type Lamp = { on: number, off: number, lit: boolean?, near: boolean?, token: number }
local lamps: { [BasePart]: Lamp } = setmetatable({}, { __mode = "k" }) :: any

local function lampInfo(part: BasePart): Lamp
	local info = lamps[part]
	if not info then
		local rng = rngFor(part)
		-- each street switches on a little apart from the next
		info = { on = 18.35 + rng:NextNumber() * 0.55, off = 5.9 + rng:NextNumber() * 0.5, token = 0 }
		lamps[part] = info
	end
	return info
end

local function setLampGlow(part: BasePart, on: boolean, withLight: boolean)
	part.Material = if on then Enum.Material.Neon else Enum.Material.Glass
	part.Color = if on then LAMP_ON else LAMP_OFF
	for _, light in part:GetChildren() do
		if light:IsA("Light") then
			light.Enabled = on and withLight
		end
	end
end

local function updateLamps(hour: number)
	local here = cameraPos()
	for _, part in CollectionService:GetTagged("StreetLight") do
		if not part:IsA("BasePart") then
			continue
		end
		local info = lampInfo(part)
		local model = part.Parent
		local broken = model ~= nil and model:GetAttribute("Broken") == true
		local lit = not broken and DayCycle.between(hour, info.on, info.off)
		local near = (part.Position - here).Magnitude < LIGHT_RANGE
		if lit == info.lit and near == info.near then
			continue
		end
		local wasLit = info.lit
		info.lit = lit
		info.near = near
		info.token += 1
		if lit and wasLit == false and not broken then
			-- warming up: a few quick flickers before it settles
			local token = info.token
			task.spawn(function()
				for i = 1, 3 do
					setLampGlow(part, true, near)
					task.wait(0.05 + math.random() * 0.12)
					if info.token ~= token then
						return
					end
					setLampGlow(part, false, near)
					task.wait(0.08 + math.random() * 0.2 * i)
					if info.token ~= token then
						return
					end
				end
				setLampGlow(part, true, info.near == true)
			end)
		else
			setLampGlow(part, lit, near)
		end
	end
end

-- Windows -------------------------------------------------------------------------------

-- When groups of lights come on and go off (hours). Each window or floor
-- gets one of these, nudged a little so they don't all switch together.
local WAVES = {
	{ on = 17.6, off = 6.3, spread = 0.9, weight = 0.3 }, -- left on all night
	{ on = 18.2, off = 22.8, spread = 1.4, weight = 0.45 }, -- the evening
	{ on = 19.0, off = 0.7, spread = 1.6, weight = 0.25 }, -- night owls
}

local GLOWS = {
	{ color = rgb(255, 194, 118), weight = 0.42 }, -- warm lamps
	{ color = rgb(255, 222, 170), weight = 0.3 }, -- soft white
	{ color = rgb(214, 232, 255), weight = 0.2 }, -- office strip lights
	{ color = rgb(125, 160, 255), weight = 0.08 }, -- a TV
}

local function pick(list: { any }, rng: Random): any
	local r = rng:NextNumber()
	for _, item in list do
		r -= item.weight
		if r <= 0 then
			return item
		end
	end
	return list[#list]
end

type Window = {
	lit: boolean?,
	glow: Color3?, -- nil = this one stays dark
	on: number,
	off: number,
	color: Color3,
	material: Enum.Material,
	reflect: number,
}
local panes: { [BasePart]: Window } = setmetatable({}, { __mode = "k" }) :: any

local function paneInfo(part: BasePart): Window
	local info = panes[part]
	if not info then
		local rng = rngFor(part, 1)
		local wave = pick(WAVES, rng)
		local glow = if rng:NextNumber() < 0.55 then scaled(pick(GLOWS, rng).color, 0.55 + rng:NextNumber() * 0.2) else nil
		info = {
			glow = glow,
			on = wave.on + rng:NextNumber() * wave.spread,
			off = wave.off + rng:NextNumber() * wave.spread,
			color = part.Color,
			material = part.Material,
			reflect = part.Reflectance,
		}
		panes[part] = info
	end
	return info
end

local function updatePane(part: BasePart, hour: number)
	local info = paneInfo(part)
	local lit = info.glow ~= nil and DayCycle.between(hour, info.on, info.off)
	if lit == info.lit then
		return
	end
	info.lit = lit
	if lit then
		part.Material = Enum.Material.Neon
		part.Color = info.glow :: Color3
		part.Reflectance = 0
	else
		part.Material = info.material
		part.Color = info.color
		part.Reflectance = info.reflect
	end
end

-- Strip windows and glass towers get their lit rooms painted on the glass
-- (one picture per side and per group of lights; much lighter than parts).
local FACES = {
	F = Enum.NormalId.Front,
	B = Enum.NormalId.Back,
	L = Enum.NormalId.Left,
	R = Enum.NormalId.Right,
}

type Layer = { gui: SurfaceGui, on: number, off: number, lit: boolean? }
local layers: { [BasePart]: { Layer } } = setmetatable({}, { __mode = "k" }) :: any

local function addRoom(gui: SurfaceGui, x: number, y: number, w: number, h: number, color: Color3, dim: number)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = dim
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(w, h)
	frame.Parent = gui
end

local function paintFace(part: BasePart, face: string, out: { Layer })
	local kind = part:GetAttribute("Kind")
	local normal = FACES[face]
	if not normal then
		return
	end
	local width = if face == "F" or face == "B" then part.Size.X else part.Size.Z
	local height = part.Size.Y
	local rng = rngFor(part, string.byte(face))

	-- one picture per wave of lights on this side of the building
	local guis: { SurfaceGui } = {}
	for i, wave in WAVES do
		local gui = Instance.new("SurfaceGui")
		gui.Name = "NightRooms"
		gui.Face = normal
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 4
		gui.LightInfluence = 0
		gui.Brightness = 1.4
		gui.ClipsDescendants = true
		gui.Enabled = false
		guis[i] = gui
		table.insert(out, {
			gui = gui,
			on = wave.on + rng:NextNumber() * wave.spread,
			off = wave.off + rng:NextNumber() * wave.spread,
		})
	end

	if kind == "curtain" then
		-- a grid of rooms, floor by floor
		local floorHeight = part:GetAttribute("FloorHeight") or 10
		local floors = math.max(1, math.floor(height / floorHeight + 0.5))
		local cols = math.max(1, math.floor(width / 6))
		local rowH = 1 / floors
		local colW = 1 / cols
		local gapX = math.min(0.4 / width, colW * 0.2)
		for row = 0, floors - 1 do
			-- a whole office floor sometimes stays lit together
			local busyFloor = rng:NextNumber() < 0.15
			local floorWave = rng:NextInteger(1, #WAVES)
			local floorGlow = pick(GLOWS, rng).color
			for col = 0, cols - 1 do
				local litChance = if busyFloor then 0.9 else 0.4
				if rng:NextNumber() < litChance then
					local wave = if busyFloor then floorWave else rng:NextInteger(1, #WAVES)
					local color = if busyFloor then floorGlow else pick(GLOWS, rng).color
					addRoom(
						guis[wave],
						col * colW + gapX,
						row * rowH + rowH * 0.14,
						colW - 2 * gapX,
						rowH * 0.7,
						scaled(color, 0.8 + rng:NextNumber() * 0.2),
						rng:NextNumber() * 0.15
					)
				end
			end
		end
	else
		-- a strip of glass: rooms of different widths along it
		local x = 0
		while x < width do
			local roomW = math.min(4 + rng:NextNumber() * 8, width - x)
			if rng:NextNumber() < 0.55 then
				local wave = rng:NextInteger(1, #WAVES)
				local color = pick(GLOWS, rng).color
				addRoom(
					guis[wave],
					(x + 0.15) / width,
					0.08,
					math.max(roomW - 0.3, 0.1) / width,
					0.84,
					scaled(color, 0.8 + rng:NextNumber() * 0.2),
					rng:NextNumber() * 0.15
				)
			end
			x += roomW
		end
	end

	for _, gui in guis do
		gui.Parent = part
	end
end

local function layersFor(part: BasePart): { Layer }
	local list = layers[part]
	if not list then
		list = {}
		local faces = tostring(part:GetAttribute("Faces") or "FBLR")
		for i = 1, #faces do
			paintFace(part, string.sub(faces, i, i), list)
		end
		layers[part] = list
	end
	return list
end

local function updateLayers(part: BasePart, hour: number)
	for _, layer in layersFor(part) do
		local lit = DayCycle.between(hour, layer.on, layer.off)
		if lit ~= layer.lit then
			layer.lit = lit
			layer.gui.Enabled = lit
		end
	end
end

local function updateWindows(hour: number)
	local count = 0
	for _, part in CollectionService:GetTagged("NightWindow") do
		if not part:IsA("BasePart") then
			continue
		end
		local kind = part:GetAttribute("Kind")
		if kind == "single" then
			updatePane(part, hour)
		else
			local fresh = layers[part] == nil
			updateLayers(part, hour)
			if fresh then
				-- painting a building's rooms is the slow part: spread it out
				count += 1
				if count % 12 == 0 then
					task.wait()
				end
			end
		end
	end
end

-- Running it ----------------------------------------------------------------------------

local lastLook = -1
RunService.RenderStepped:Connect(function()
	local hour = DayCycle.now()
	-- the sun moves every frame so shadows glide instead of jumping
	Lighting.ClockTime = hour
	local stamp = os.clock()
	if stamp - lastLook > 0.1 then
		lastLook = stamp
		applyLook(lookAt(hour))
	end
end)

task.spawn(function()
	local round = 0
	while true do
		local hour = DayCycle.now()
		updateLamps(hour)
		-- there are thousands of windows: check them half as often
		if round % 2 == 0 then
			updateWindows(hour)
		end
		round += 1
		task.wait(0.5)
	end
end)
