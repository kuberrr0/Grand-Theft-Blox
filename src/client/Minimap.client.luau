-- The minimap in the bottom-left corner, and the full city map (press M).
--
-- The minimap turns with your camera so "up" is always the way you are
-- looking, and zooms out as you drive faster. Important places have
-- icons. On the full map, click anywhere to set a waypoint: a purple
-- route then shows the way along the streets on both maps. Right-click
-- (or press M and click the marker again) to clear it.
--
-- The plan of the city comes from ReplicatedStorage.MapData, which the
-- server writes when it builds the city.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared:WaitForChild("CityGrid"))
local Config = require(Shared:WaitForChild("Config"))

local player = Players.LocalPlayer
-- the server writes the plan once the city is built (a few seconds in)
local mapData = ReplicatedStorage:FindFirstChild("MapData")
while not mapData do
	task.wait(0.5)
	mapData = ReplicatedStorage:FindFirstChild("MapData")
end

local G = Grid.Ground -- the map covers the whole grass square
local HALF_G = G / 2
local SIZE = 230 -- minimap size on screen, in pixels

local rgb = Color3.fromRGB
local COLORS = {
	Grass = rgb(62, 98, 60),
	Road = rgb(52, 54, 62),
	Sidewalk = rgb(138, 140, 150),
	Building = rgb(96, 100, 114),
	Park = rgb(78, 140, 76),
	Parking = rgb(70, 72, 82),
	Plaza = rgb(206, 196, 170),
	Line = rgb(200, 170, 70),
	Route = rgb(190, 90, 255),
	Frame = rgb(14, 14, 18),
}

-- Icons for the places people look for
local ICONS: { [string]: { text: string, color: Color3 } } = {
	Bank = { text = "$", color = rgb(60, 190, 100) },
	Hospital = { text = "H", color = rgb(230, 60, 70) },
	Police = { text = "P", color = rgb(60, 120, 240) },
	FireStation = { text = "F", color = rgb(240, 90, 40) },
	GasStation = { text = "G", color = rgb(250, 180, 40) },
	Dealership = { text = "C", color = rgb(40, 190, 200) },
	GunShop = { text = "W", color = rgb(150, 150, 160) },
	Nightclub = { text = "N", color = rgb(230, 70, 200) },
	Cinema = { text = "M", color = rgb(150, 90, 230) },
	Supermarket = { text = "S", color = rgb(110, 200, 80) },
	Hotel = { text = "Ho", color = rgb(220, 180, 90) },
	Pharmacy = { text = "Rx", color = rgb(60, 200, 160) },
}

local function u(x: number): number
	return (x + HALF_G) / G
end

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function frame(parent: Instance, props: { [string]: any }): Frame
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	return f
end

-- A world-space rectangle on a canvas (positions as fractions, so the
-- canvas can be any size)
local function rect(parent: Instance, x: number, z: number, w: number, d: number, color: Color3, z_: number?): Frame
	return frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(u(x), u(z)),
		Size = UDim2.fromScale(w / G, d / G),
		BackgroundColor3 = color,
		ZIndex = z_ or 1,
	})
end

-- A line between two world points, a fixed number of pixels thick
local function line(parent: Instance, a: Vector3, b: Vector3, thickness: number, color: Color3, z_: number): Frame?
	local delta = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local length = delta.Magnitude
	if length < 0.5 then
		return nil
	end
	local mid = (a + b) / 2
	return frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(u(mid.X), u(mid.Z)),
		Size = UDim2.new(length / G, thickness, 0, thickness),
		Rotation = math.deg(math.atan2(delta.Z, delta.X)),
		BackgroundColor3 = color,
		ZIndex = z_,
	})
end

-- Read the city plan -------------------------------------------------------------

type Block = { x: number, z: number, district: string, color: Color3? }
type Place = { x: number, z: number, w: number, d: number, kind: string, name: string }

local blocks: { Block } = {}
local places: { Place } = {}
for _, item in mapData:WaitForChild("Blocks"):GetChildren() do
	local color = item:GetAttribute("Color")
	table.insert(blocks, {
		x = item:GetAttribute("X"),
		z = item:GetAttribute("Z"),
		district = item:GetAttribute("District") or "",
		color = if typeof(color) == "Color3" then color else nil,
	})
end
for _, item in mapData:WaitForChild("Places"):GetChildren() do
	table.insert(places, {
		x = item:GetAttribute("X"),
		z = item:GetAttribute("Z"),
		w = item:GetAttribute("W"),
		d = item:GetAttribute("D"),
		kind = item:GetAttribute("Kind") or "",
		name = item:GetAttribute("Name") or "",
	})
end
local roadNames = mapData:WaitForChild("Roads")

local function blockAt(x: number, z: number): Block?
	local best, bestD = nil, math.huge
	for _, block in blocks do
		local d = math.max(math.abs(block.x - x), math.abs(block.z - z))
		if d < bestD then
			best, bestD = block, d
		end
	end
	return best
end

-- Draw a map onto a canvas ----------------------------------------------------------

type Canvas = {
	root: Frame,
	icons: { GuiObject },
	route: Frame,
	marker: Frame,
}

local function buildCanvas(parent: Instance, big: boolean): Canvas
	local root = frame(parent, {
		Name = "Canvas",
		BackgroundColor3 = COLORS.Grass,
		Size = UDim2.fromScale(1, 1),
	})
	-- all the roads are one big dark square; blocks go on top
	rect(root, 0, 0, Grid.Span, Grid.Span, COLORS.Road, 1)
	-- the yellow middle line of every road
	for k = 0, Grid.N do
		local c = Grid.roadCenter(k)
		line(root, Vector3.new(-Grid.Half, 0, c), Vector3.new(Grid.Half, 0, c), 1, COLORS.Line, 2)
		line(root, Vector3.new(c, 0, -Grid.Half), Vector3.new(c, 0, Grid.Half), 1, COLORS.Line, 2)
	end
	for _, block in blocks do
		local tint = if block.color then COLORS.Sidewalk:Lerp(block.color, 0.18) else COLORS.Sidewalk
		local f = rect(root, block.x, block.z, Grid.Block, Grid.Block, tint, 3)
		corner(f, UDim.new(0.04, 0))
	end
	local icons = {}
	for _, place in places do
		local color
		if place.kind == "Park" then
			color = COLORS.Park
		elseif place.kind == "Parking" then
			color = COLORS.Parking
		elseif place.kind == "Plaza" then
			color = COLORS.Plaza
		else
			local block = blockAt(place.x, place.z)
			color = if block and block.color then COLORS.Building:Lerp(block.color, 0.3) else COLORS.Building
		end
		local f = rect(root, place.x, place.z, place.w, place.d, color, 4)
		corner(f, UDim.new(0.06, 0))

		local icon = ICONS[place.kind]
		if icon then
			local size = if big then 24 else 17
			local badge = Instance.new("TextLabel")
			badge.AnchorPoint = Vector2.new(0.5, 0.5)
			badge.Position = UDim2.fromScale(u(place.x), u(place.z))
			badge.Size = UDim2.fromOffset(size, size)
			badge.BackgroundColor3 = icon.color
			badge.TextColor3 = Color3.new(1, 1, 1)
			badge.Font = Enum.Font.GothamBlack
			badge.TextScaled = true
			badge.Text = icon.text
			badge.ZIndex = 8
			badge.Parent = root
			corner(badge, UDim.new(1, 0))
			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0.18, 0)
			pad.PaddingBottom = UDim.new(0.18, 0)
			pad.PaddingLeft = UDim.new(0.12, 0)
			pad.PaddingRight = UDim.new(0.12, 0)
			pad.Parent = badge
			local ring = Instance.new("UIStroke")
			ring.Color = Color3.new(1, 1, 1)
			ring.Thickness = 1.5
			ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			ring.Parent = badge
			table.insert(icons, badge)
		end
	end
	if big then
		-- street names along the roads
		for k = 0, Grid.N do
			local c = Grid.roadCenter(k)
			for j = 0, Grid.N - 1, 2 do
				local b = Grid.blockCenter(j)
				local ew = roadNames:GetAttribute("EW" .. k)
				local ns = roadNames:GetAttribute("NS" .. k)
				for _, item in { { ew, b, c, 0 }, { ns, c, b, 90 } } do
					if item[1] then
						local t = Instance.new("TextLabel")
						t.AnchorPoint = Vector2.new(0.5, 0.5)
						t.Position = UDim2.fromScale(u(item[2]), u(item[3]))
						t.Size = UDim2.fromScale(Grid.Block * 0.8 / G, Grid.Road * 0.5 / G)
						t.Rotation = item[4]
						t.BackgroundTransparency = 1
						t.TextScaled = true
						t.Font = Enum.Font.GothamBold
						t.TextColor3 = rgb(230, 230, 235)
						t.TextTransparency = 0.15
						t.Text = string.upper(item[1])
						t.ZIndex = 5
						t.Parent = root
					end
				end
			end
		end
	end

	local route = frame(root, { Name = "Route", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 6 })
	local marker = frame(root, {
		Name = "Waypoint",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(if big then 20 else 14, if big then 20 else 14),
		BackgroundColor3 = COLORS.Route,
		Visible = false,
		ZIndex = 9,
	})
	corner(marker, UDim.new(1, 0))
	local mStroke = Instance.new("UIStroke")
	mStroke.Color = Color3.new(1, 1, 1)
	mStroke.Thickness = 2
	mStroke.Parent = marker
	return { root = root, icons = icons, route = route, marker = marker }
end

-- Minimap ------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "Minimap"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = player:WaitForChild("PlayerGui")

local holder = frame(gui, {
	Name = "Minimap",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 20, 1, -34),
	Size = UDim2.fromOffset(SIZE, SIZE),
	BackgroundColor3 = COLORS.Frame,
	BackgroundTransparency = 0.1,
})
corner(holder, UDim.new(1, 0))
local holderStroke = Instance.new("UIStroke")
holderStroke.Color = rgb(255, 255, 255)
holderStroke.Transparency = 0.6
holderStroke.Thickness = 2
holderStroke.Parent = holder

-- the round window the map shows through
local mask = Instance.new("CanvasGroup")
mask.Name = "Mask"
mask.AnchorPoint = Vector2.new(0.5, 0.5)
mask.Position = UDim2.fromScale(0.5, 0.5)
mask.Size = UDim2.new(1, -8, 1, -8)
mask.BackgroundColor3 = COLORS.Grass
mask.Parent = holder
corner(mask, UDim.new(1, 0))

local pivot = frame(mask, {
	Name = "Pivot",
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
})
local mini = buildCanvas(pivot, false)
mini.root.Size = UDim2.fromOffset(G * 0.5, G * 0.5)

-- you: a pointer in the middle (a dot with a nose showing which way you face)
local function makePointer(size: number): Frame
	local pointer = frame(holder, {
		Name = "You",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 20,
	})
	local nose = frame(pointer, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.2),
		Size = UDim2.fromScale(0.42, 0.42),
		Rotation = 45,
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 20,
	})
	local noseStroke = Instance.new("UIStroke")
	noseStroke.Color = rgb(20, 20, 30)
	noseStroke.Thickness = 1.5
	noseStroke.Parent = nose
	local dot = frame(pointer, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.fromScale(0.62, 0.62),
		BackgroundColor3 = Color3.new(1, 1, 1),
		ZIndex = 21,
	})
	corner(dot, UDim.new(1, 0))
	local dotStroke = Instance.new("UIStroke")
	dotStroke.Color = rgb(40, 120, 255)
	dotStroke.Thickness = 3
	dotStroke.Parent = dot
	return pointer
end
local arrow = makePointer(24)

local north = Instance.new("TextLabel")
north.AnchorPoint = Vector2.new(0.5, 0.5)
north.Size = UDim2.fromOffset(22, 22)
north.BackgroundColor3 = COLORS.Frame
north.TextColor3 = Color3.new(1, 1, 1)
north.Font = Enum.Font.GothamBlack
north.TextSize = 13
north.Text = "N"
north.ZIndex = 21
north.Parent = holder
corner(north, UDim.new(1, 0))

-- a waypoint off the edge of the minimap sits on the rim
local edgeMarker = frame(holder, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(14, 14),
	BackgroundColor3 = COLORS.Route,
	Visible = false,
	ZIndex = 22,
})
corner(edgeMarker, UDim.new(1, 0))
local edgeStroke = Instance.new("UIStroke")
edgeStroke.Color = Color3.new(1, 1, 1)
edgeStroke.Thickness = 2
edgeStroke.Parent = edgeMarker

local distanceLabel = Instance.new("TextLabel")
distanceLabel.AnchorPoint = Vector2.new(0.5, 0)
distanceLabel.Position = UDim2.new(0.5, 0, 1, 4)
distanceLabel.Size = UDim2.fromOffset(SIZE, 18)
distanceLabel.BackgroundTransparency = 1
distanceLabel.Font = Enum.Font.GothamBold
distanceLabel.TextSize = 14
distanceLabel.TextColor3 = Color3.new(1, 1, 1)
distanceLabel.TextStrokeTransparency = 0.4
distanceLabel.Text = ""
distanceLabel.Parent = holder

local mapHint = Instance.new("TextLabel")
mapHint.AnchorPoint = Vector2.new(1, 0)
mapHint.Position = UDim2.new(1, 4, 0, -4)
mapHint.Size = UDim2.fromOffset(28, 22)
mapHint.BackgroundColor3 = COLORS.Frame
mapHint.TextColor3 = Color3.new(1, 1, 1)
mapHint.Font = Enum.Font.GothamBlack
mapHint.TextSize = 13
mapHint.Text = "M"
mapHint.ZIndex = 21
mapHint.Parent = holder
corner(mapHint, UDim.new(0, 6))

-- Full map -----------------------------------------------------------------------

local bigGui = Instance.new("ScreenGui")
bigGui.Name = "CityMap"
bigGui.ResetOnSpawn = false
bigGui.IgnoreGuiInset = true
bigGui.Enabled = false
bigGui.DisplayOrder = 10
bigGui.Parent = player:WaitForChild("PlayerGui")

local shade = frame(bigGui, {
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 0.35,
})
local bigFrame = frame(shade, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.52),
	Size = UDim2.fromScale(0.86, 0.86),
	BackgroundColor3 = COLORS.Frame,
})
local aspect = Instance.new("UIAspectRatioConstraint")
aspect.AspectRatio = 1
aspect.DominantAxis = Enum.DominantAxis.Height
aspect.Parent = bigFrame
corner(bigFrame, UDim.new(0, 14))
local bigClip = frame(bigFrame, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -12, 1, -12),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
})
corner(bigClip, UDim.new(0, 10))
local big = buildCanvas(bigClip, true)

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 1)
title.Position = UDim2.new(0.5, 0, 0, -6)
title.Size = UDim2.new(1, 0, 0, 34)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextSize = 30
title.TextColor3 = Color3.new(1, 1, 1)
title.Text = string.upper(Config.City.Name)
title.Parent = bigFrame

local help = Instance.new("TextLabel")
help.AnchorPoint = Vector2.new(0.5, 0)
help.Position = UDim2.new(0.5, 0, 1, 6)
help.Size = UDim2.new(1, 0, 0, 20)
help.BackgroundTransparency = 1
help.Font = Enum.Font.GothamMedium
help.TextSize = 15
help.TextColor3 = rgb(220, 220, 230)
help.Text = "Click to set a waypoint     Right-click to clear it     M to close"
help.Parent = bigFrame

-- district key down the left side
local legend = frame(bigFrame, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(0, -14, 0, 0),
	Size = UDim2.fromOffset(170, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundColor3 = COLORS.Frame,
	BackgroundTransparency = 0.1,
})
corner(legend, UDim.new(0, 10))
local legendPad = Instance.new("UIPadding")
legendPad.PaddingTop = UDim.new(0, 10)
legendPad.PaddingBottom = UDim.new(0, 10)
legendPad.PaddingLeft = UDim.new(0, 12)
legendPad.PaddingRight = UDim.new(0, 12)
legendPad.Parent = legend
local legendList = Instance.new("UIListLayout")
legendList.Padding = UDim.new(0, 6)
legendList.SortOrder = Enum.SortOrder.LayoutOrder
legendList.Parent = legend
do
	local seen = {}
	local order = 0
	for _, block in blocks do
		if not seen[block.district] and block.color then
			seen[block.district] = true
			order += 1
			local row = frame(legend, { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = order })
			local swatch = frame(row, { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(0, 2), BackgroundColor3 = block.color :: Color3 })
			corner(swatch, UDim.new(0, 3))
			local name = Instance.new("TextLabel")
			name.Position = UDim2.fromOffset(22, 0)
			name.Size = UDim2.new(1, -22, 1, 0)
			name.BackgroundTransparency = 1
			name.Font = Enum.Font.GothamMedium
			name.TextSize = 14
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextColor3 = Color3.new(1, 1, 1)
			name.Text = block.district
			name.Parent = row
		end
	end
end

local bigArrow = arrow:Clone()
bigArrow.Size = UDim2.fromOffset(28, 28)
bigArrow.Parent = big.root

-- clicks on the big map
local clicker = Instance.new("TextButton")
clicker.Size = UDim2.fromScale(1, 1)
clicker.BackgroundTransparency = 1
clicker.Text = ""
clicker.Modal = true -- frees the mouse while the map is open
clicker.ZIndex = 30
clicker.Parent = big.root

-- Waypoint and route -------------------------------------------------------------

local waypoint: Vector3? = nil
local routeKey = ""

local function clearRoute()
	for _, c in { mini.route, big.route } do
		c:ClearAllChildren()
	end
	routeKey = ""
end

local function setWaypoint(pos: Vector3?)
	waypoint = pos
	clearRoute()
	for _, c in { mini, big } do
		c.marker.Visible = pos ~= nil
		if pos then
			c.marker.Position = UDim2.fromScale(u(pos.X), u(pos.Z))
		end
	end
	edgeMarker.Visible = false
	distanceLabel.Text = ""
end

-- along the streets: to the nearest crossing, along one road, along the
-- other, then to the waypoint
local function drawRoute(from: Vector3)
	local target = waypoint
	if not target then
		return
	end
	local pa, pb = Grid.nearestNode(from)
	local ta, tb = Grid.nearestNode(target)
	local key = pa .. "," .. pb
	if key == routeKey then
		return
	end
	clearRoute()
	routeKey = key
	local points = {
		Vector3.new(from.X, 0, from.Z),
		Grid.node(pa, pb),
		Grid.node(ta, pb),
		Grid.node(ta, tb),
		Vector3.new(target.X, 0, target.Z),
	}
	for i = 1, #points - 1 do
		line(mini.route, points[i], points[i + 1], 4, COLORS.Route, 7)
		line(big.route, points[i], points[i + 1], 5, COLORS.Route, 7)
	end
end

local function worldFromMouse(): Vector3?
	local mouse = UserInputService:GetMouseLocation()
	local pos, size = big.root.AbsolutePosition, big.root.AbsoluteSize
	if size.X <= 0 then
		return nil
	end
	local rx, rz = (mouse.X - pos.X) / size.X, (mouse.Y - pos.Y) / size.Y
	if rx < 0 or rx > 1 or rz < 0 or rz > 1 then
		return nil
	end
	return Vector3.new(rx * G - HALF_G, Grid.RoadTop, rz * G - HALF_G)
end

clicker.MouseButton1Click:Connect(function()
	local pos = worldFromMouse()
	if pos then
		setWaypoint(pos)
	end
end)
clicker.MouseButton2Click:Connect(function()
	setWaypoint(nil)
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	if input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
		bigGui.Enabled = not bigGui.Enabled
	end
end)

-- Every frame ----------------------------------------------------------------------

local zoom = 0.6 -- pixels per stud on the minimap
local otherBlips: { [Player]: Frame } = {}

local function blipFor(other: Player): Frame
	local blip = otherBlips[other]
	if not blip then
		blip = frame(holder, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(9, 9),
			BackgroundColor3 = rgb(90, 200, 255),
			ZIndex = 19,
		})
		corner(blip, UDim.new(1, 0))
		otherBlips[other] = blip
	end
	return blip
end
Players.PlayerRemoving:Connect(function(other)
	local blip = otherBlips[other]
	if blip then
		blip:Destroy()
		otherBlips[other] = nil
	end
end)

-- police on your tail: flashing red/blue dots (officers small, cars bigger)
local policeBlips: { Frame } = {}
local function policeBlip(i: number): Frame
	local blip = policeBlips[i]
	if not blip then
		blip = frame(holder, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = rgb(255, 50, 50),
			ZIndex = 19,
		})
		corner(blip, UDim.new(1, 0))
		local stroke = Instance.new("UIStroke")
		stroke.Color = rgb(10, 10, 14)
		stroke.Thickness = 1.5
		stroke.Parent = blip
		policeBlips[i] = blip
	end
	return blip
end

-- turn a world offset into a minimap offset (pixels from the middle)
local function toScreen(dx: number, dz: number, phi: number): (number, number)
	local x, y = dx * zoom, dz * zoom
	local c, s = math.cos(phi), math.sin(phi)
	return x * c - y * s, x * s + y * c
end

local routeTimer = 0
RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local camera = Workspace.CurrentCamera
	if not root or not camera then
		return
	end
	local pos = root.Position
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local body: BasePart = if seat and seat.Parent and seat.Parent:FindFirstChild("Chassis") then seat.Parent.Chassis :: BasePart else root

	-- zoom out as you speed up
	local speed = Vector3.new(body.AssemblyLinearVelocity.X, 0, body.AssemblyLinearVelocity.Z).Magnitude
	local targetZoom = 0.62 - 0.27 * math.clamp(speed / 100, 0, 1)
	zoom += (targetZoom - zoom) * math.min(1, dt * 2)

	-- turn so the camera's direction is up
	local look = camera.CFrame.LookVector
	local heading = math.atan2(look.X, -look.Z)
	local phi = -heading
	pivot.Rotation = math.deg(phi)
	mini.root.Size = UDim2.fromOffset(G * zoom, G * zoom)
	mini.root.Position = UDim2.fromOffset(-(pos.X + HALF_G) * zoom, -(pos.Z + HALF_G) * zoom)
	for _, icon in mini.icons do
		icon.Rotation = -math.deg(phi)
	end

	local facing = body.CFrame.LookVector
	local myHeading = math.atan2(facing.X, -facing.Z)
	arrow.Rotation = math.deg(myHeading - heading)

	local radius = SIZE / 2
	local nx, ny = toScreen(0, -1, phi)
	local len = math.sqrt(nx * nx + ny * ny)
	north.Position = UDim2.fromOffset(radius + nx / len * (radius - 2), radius + ny / len * (radius - 2))

	-- other players
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local oc = other.Character
			local oroot = oc and oc:FindFirstChild("HumanoidRootPart") :: BasePart?
			local blip = blipFor(other)
			if oroot then
				local sx, sy = toScreen(oroot.Position.X - pos.X, oroot.Position.Z - pos.Z, phi)
				local d = math.sqrt(sx * sx + sy * sy)
				blip.Visible = d < radius - 8
				blip.Position = UDim2.fromOffset(radius + sx, radius + sy)
			else
				blip.Visible = false
			end
		end
	end

	-- the police (only while you're wanted, so the map stays calm otherwise)
	local used = 0
	if (player:GetAttribute("WantedLevel") or 0) > 0 then
		local flash = (os.clock() * 4) % 1 < 0.5
		local function show(p: Vector3, size: number)
			local sx, sy = toScreen(p.X - pos.X, p.Z - pos.Z, phi)
			local d = math.sqrt(sx * sx + sy * sy)
			if d > radius - 6 then
				-- off the edge: pin it to the rim
				sx, sy = sx / d * (radius - 6), sy / d * (radius - 6)
			end
			used += 1
			local blip = policeBlip(used)
			blip.Visible = true
			blip.Size = UDim2.fromOffset(size, size)
			blip.Position = UDim2.fromOffset(radius + sx, radius + sy)
			blip.BackgroundColor3 = if flash then rgb(255, 50, 50) else rgb(60, 110, 255)
		end
		for _, cop in CollectionService:GetTagged("Cop") do
			local r = cop:FindFirstChild("HumanoidRootPart")
			if r and r:IsA("BasePart") then
				show(r.Position, 7)
			end
		end
		for _, unit in CollectionService:GetTagged("PoliceLights") do
			if unit:IsA("Model") and unit:GetAttribute("Siren") then
				show(unit:GetPivot().Position, 11)
			end
		end
	end
	for i = used + 1, #policeBlips do
		policeBlips[i].Visible = false
	end

	-- big map: where you are
	if bigGui.Enabled then
		bigArrow.Position = UDim2.fromScale(u(pos.X), u(pos.Z))
		bigArrow.Rotation = math.deg(myHeading)
	end

	-- waypoint
	local target = waypoint
	if target then
		local dx, dz = target.X - pos.X, target.Z - pos.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist < 25 then
			setWaypoint(nil)
			distanceLabel.Text = "You have arrived"
			task.delay(3, function()
				if not waypoint then
					distanceLabel.Text = ""
				end
			end)
			return
		end
		local sx, sy = toScreen(dx, dz, phi)
		local d = math.sqrt(sx * sx + sy * sy)
		if d > radius - 12 then
			edgeMarker.Visible = true
			edgeMarker.Position = UDim2.fromOffset(radius + sx / d * (radius - 12), radius + sy / d * (radius - 12))
		else
			edgeMarker.Visible = false
		end
		-- about 33 cm a stud
		local metres = dist * 0.33
		distanceLabel.Text = if metres >= 1000 then string.format("%.1f km", metres / 1000) else string.format("%d m", math.floor(metres / 10 + 0.5) * 10)
		routeTimer -= dt
		if routeTimer <= 0 then
			routeTimer = 0.5
			drawRoute(pos)
		end
	end
end)
