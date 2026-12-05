-- The minimap in the bottom-left corner, and the full city map (press M).
--
-- North is always up on the minimap (the arrow in the middle is you and
-- points the way you face), and it zooms out as you drive faster. Important places have
-- icons. On the full map, click anywhere to set a waypoint: a purple
-- route then shows the way along the streets on both maps. Right-click
-- (or press M and click the marker again) to clear it.
--
-- The plan of the city comes from ReplicatedStorage.MapData, which the
-- server writes when it builds the city. The land outside the city (the
-- biomes, towns and country roads) comes from WorldAtlas, which works it
-- out from the same maths the server builds the land with. On the full
-- map, scroll to zoom and drag to look around.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared:WaitForChild("CityGrid"))
local Config = require(Shared:WaitForChild("Config"))
local WORLD = Config.World ~= nil and Config.World.Enabled == true
local Atlas = if WORLD then require(Shared:WaitForChild("WorldAtlas")) :: any else nil

local player = Players.LocalPlayer
-- the server writes the plan once the city is built (a few seconds in)
local mapData = ReplicatedStorage:FindFirstChild("MapData")
while not mapData do
	task.wait(0.5)
	mapData = ReplicatedStorage:FindFirstChild("MapData")
end

-- the map covers the whole grass square (or the whole world around it)
local G = if Atlas then Atlas.Size else Grid.Ground
local HALF_G = G / 2
local SIZE = 190 -- minimap size on screen, in pixels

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
	Highway = rgb(236, 196, 84),
	Country = rgb(58, 60, 68),
	Track = rgb(150, 112, 74),
	Bridge = rgb(120, 124, 136),
	Tunnel = rgb(34, 34, 40),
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

-- A straight north-south or east-west line between two world points, a
-- fixed number of pixels thick. (Lines are never turned at an angle:
-- turned frames are not clipped to the minimap's window.)
local function line(parent: Instance, a: Vector3, b: Vector3, thickness: number, color: Color3, z_: number): Frame?
	local dx, dz = math.abs(b.X - a.X), math.abs(b.Z - a.Z)
	if dx < 0.5 and dz < 0.5 then
		return nil
	end
	local mid = (a + b) / 2
	return frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(u(mid.X), u(mid.Z)),
		Size = if dx >= dz then UDim2.new(dx / G, thickness, 0, thickness) else UDim2.new(0, thickness, dz / G, thickness),
		BackgroundColor3 = color,
		ZIndex = z_,
	})
end

-- Country roads, as overlapping dots along each road
local function roadDot(parent: Instance, dot: any, ox: number, oz: number, scale: number, minPx: number)
	local color = if dot.tunnel
		then COLORS.Tunnel
		elseif dot.bridge then COLORS.Bridge
		elseif dot.kind == "highway" then COLORS.Highway
		elseif dot.kind == "track" then COLORS.Track
		else COLORS.Country
	local w = dot.w * scale
	return frame(parent, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale((dot.x - ox) * scale, (dot.z - oz) * scale),
		Size = UDim2.new(w, minPx, w, minPx),
		BackgroundColor3 = color,
		ZIndex = 2,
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
	streetLabels: { GuiObject },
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

	local streetLabels = {}
	if big then
		for _, child in root:GetChildren() do
			if child:IsA("TextLabel") and child.ZIndex == 5 then
				table.insert(streetLabels, child)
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
	return { root = root, icons = icons, route = route, marker = marker, streetLabels = streetLabels }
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
corner(holder, UDim.new(0, 10))
local holderStroke = Instance.new("UIStroke")
holderStroke.Color = rgb(255, 255, 255)
holderStroke.Transparency = 0.6
holderStroke.Thickness = 2
holderStroke.Parent = holder

-- the window the map shows through (a plain frame that clips)
local mask = frame(holder, {
	Name = "Mask",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.new(1, -8, 1, -8),
	BackgroundColor3 = COLORS.Grass,
	ClipsDescendants = true,
})

local pivot = frame(mask, {
	Name = "Pivot",
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
})
local mini = buildCanvas(pivot, false)
mini.root.Size = UDim2.fromOffset(G * 0.5, G * 0.5)

-- The land around you on the minimap, drawn in tiles as you travel (the
-- whole world at this zoom would be far too many frames)
local TILE = 768
local TILE_CELLS = 32
if Atlas then
	mask.BackgroundColor3 = Atlas.WaterColor -- past the edge of the world is open sea
	local tiles: { [string]: Frame } = {}
	local dotsByTile: { [string]: { any } } = {}
	local function buildTile(i: number, j: number): Frame
		local x0, z0 = i * TILE, j * TILE
		local tile = frame(mini.root, {
			Name = "Land",
			BackgroundTransparency = 1,
			Position = UDim2.fromScale(u(x0), u(z0)),
			Size = UDim2.fromScale(TILE / G, TILE / G),
			ZIndex = 1,
		})
		local inv = 1 / TILE
		for _, r in Atlas.rects(x0, z0, TILE, TILE_CELLS, function()
			task.wait()
		end) do
			frame(tile, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale((r.x - x0) * inv, (r.z - z0) * inv),
				Size = UDim2.new(r.w * inv, 1, r.d * inv, 1),
				BackgroundColor3 = r.color,
				ZIndex = 1,
			})
		end
		for _, dot in dotsByTile[i .. "," .. j] or {} do
			roadDot(tile, dot, x0, z0, inv, 2)
		end
		return tile
	end
	task.spawn(function()
		dotsByTile = Atlas.dotTiles(10, TILE)
		local limit = G / 2
		while true do
			local busy = false
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local pos = root.Position
				-- everything the window can show at its widest zoom, and a bit more
				local reach = SIZE / 2 / 0.25 + 250
				local needed = {}
				local missing: { { number } } = {}
				for i = math.floor((pos.X - reach) / TILE), math.floor((pos.X + reach) / TILE) do
					for j = math.floor((pos.Z - reach) / TILE), math.floor((pos.Z + reach) / TILE) do
						if i * TILE < limit and (i + 1) * TILE > -limit and j * TILE < limit and (j + 1) * TILE > -limit then
							local key = i .. "," .. j
							needed[key] = true
							if not tiles[key] then
								local cx, cz = (i + 0.5) * TILE - pos.X, (j + 0.5) * TILE - pos.Z
								table.insert(missing, { i, j, cx * cx + cz * cz })
							end
						end
					end
				end
				-- nearest first
				table.sort(missing, function(a, b)
					return a[3] < b[3]
				end)
				if missing[1] then
					busy = true
					local i, j = missing[1][1], missing[1][2]
					tiles[i .. "," .. j] = buildTile(i, j)
				end
				local count = 0
				for key, tile in tiles do
					tile.Visible = needed[key] == true
					count += 1
				end
				-- forget tiles far behind you
				if count > 24 then
					for key, tile in tiles do
						if not needed[key] then
							tile:Destroy()
							tiles[key] = nil
						end
					end
				end
			end
			task.wait(if busy then 0 else 0.3)
		end
	end)
end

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
north.Position = UDim2.new(0.5, 0, 0, 0)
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

-- the land, roads and towns outside the city on the full map
local worldLabels: { GuiObject } = {}
local regionLabels: { GuiObject } = {}
if Atlas then
	bigClip.BackgroundTransparency = 0
	bigClip.BackgroundColor3 = Atlas.WaterColor
	local land = frame(big.root, { Name = "Land", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 1 })
	local roadsLayer = frame(big.root, { Name = "CountryRoads", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 2 })
	local labels = frame(big.root, { Name = "Towns", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 8 })

	local function label(parent: Instance, text: string, x: number, z: number, size: number, color: Color3, font: Enum.Font): TextLabel
		local t = Instance.new("TextLabel")
		t.AnchorPoint = Vector2.new(0.5, 0.5)
		t.Position = UDim2.fromScale(u(x), u(z))
		t.Size = UDim2.fromOffset(0, 0)
		t.AutomaticSize = Enum.AutomaticSize.XY
		t.BackgroundTransparency = 1
		t.Font = font
		t.TextSize = size
		t.TextColor3 = color
		t.TextStrokeTransparency = 0.35
		t.TextStrokeColor3 = rgb(10, 10, 14)
		t.Text = text
		t.ZIndex = 8
		t.Parent = parent
		return t
	end
	for _, region in Atlas.regions() do
		local t = label(labels, string.upper(region.name), region.x, region.z, 20, Color3.new(1, 1, 1), Enum.Font.GothamBlack)
		t.TextTransparency = 0.45
		t.TextStrokeTransparency = 0.8
		table.insert(regionLabels, t)
	end
	for _, place in Atlas.labels() do
		if place.kind ~= "Lake" then
			local pin = frame(labels, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(u(place.x), u(place.z)),
				Size = UDim2.fromOffset(if place.big then 10 else 7, if place.big then 10 else 7),
				BackgroundColor3 = Color3.new(1, 1, 1),
				ZIndex = 8,
			})
			corner(pin, UDim.new(1, 0))
			local ring = Instance.new("UIStroke")
			ring.Color = place.color
			ring.Thickness = 2
			ring.Parent = pin
		end
		local t = label(
			labels,
			place.name,
			place.x,
			place.z,
			if place.big then 15 else 12,
			if place.kind == "Lake" then rgb(200, 230, 255) else Color3.new(1, 1, 1),
			if place.big then Enum.Font.GothamBlack else Enum.Font.GothamBold
		)
		t.AnchorPoint = Vector2.new(0.5, if place.kind == "Lake" then 0.5 else 1.3)
		t.TextTransparency = if place.kind == "Lake" then 0.25 else 0
		t:SetAttribute("Small", not place.big)
		table.insert(worldLabels, t)
	end
	-- the slow parts (thousands of shapes) are drawn in the background
	task.spawn(function()
		task.wait(2)
		local inv = 1 / G
		for _, r in Atlas.rects(-G / 2, -G / 2, G, 170, function()
			task.wait()
		end) do
			frame(land, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(u(r.x), u(r.z)),
				Size = UDim2.new(r.w * inv, 1, r.d * inv, 1),
				BackgroundColor3 = r.color,
				ZIndex = 1,
			})
		end
		for k, dot in Atlas.roadDots(36) do
			roadDot(roadsLayer, dot, -G / 2, -G / 2, inv, 2)
			if k % 200 == 0 then
				task.wait()
			end
		end
		for _, j in Atlas.junctions() do
			frame(roadsLayer, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(u(j.x), u(j.z)),
				Size = UDim2.new(j.size / G, 2, j.size / G, 2),
				BackgroundColor3 = COLORS.Country,
				ZIndex = 2,
			})
		end
	end)
end

local title = Instance.new("TextLabel")
title.AnchorPoint = Vector2.new(0.5, 1)
title.Position = UDim2.new(0.5, 0, 0, -6)
title.Size = UDim2.new(1, 0, 0, 34)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBlack
title.TextSize = 30
title.TextColor3 = Color3.new(1, 1, 1)
title.Text = if Atlas then string.upper(Config.City.Name) .. " COUNTY" else string.upper(Config.City.Name)
title.Parent = bigFrame

local help = Instance.new("TextLabel")
help.AnchorPoint = Vector2.new(0.5, 0)
help.Position = UDim2.new(0.5, 0, 1, 6)
help.Size = UDim2.new(1, 0, 0, 20)
help.BackgroundTransparency = 1
help.Font = Enum.Font.GothamMedium
help.TextSize = 15
help.TextColor3 = rgb(220, 220, 230)
help.Text = if Atlas
	then "Click to set a waypoint     Right-click to clear it     Scroll or + / - to zoom     Drag to look around     M to close"
	else "Click to set a waypoint     Right-click to clear it     M to close"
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

if Atlas then
	local order = 100
	local head = Instance.new("TextLabel")
	head.Size = UDim2.new(1, 0, 0, 22)
	head.BackgroundTransparency = 1
	head.Font = Enum.Font.GothamBlack
	head.TextSize = 13
	head.TextXAlignment = Enum.TextXAlignment.Left
	head.TextYAlignment = Enum.TextYAlignment.Bottom
	head.TextColor3 = rgb(200, 200, 210)
	head.Text = "THE COUNTY"
	head.LayoutOrder = order
	head.Parent = legend
	for _, row in Atlas.legend() do
		order += 1
		local r = frame(legend, { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, LayoutOrder = order })
		local swatch = frame(r, { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(0, 2), BackgroundColor3 = row.color })
		corner(swatch, UDim.new(0, 3))
		local name = Instance.new("TextLabel")
		name.Position = UDim2.fromOffset(22, 0)
		name.Size = UDim2.new(1, -22, 1, 0)
		name.BackgroundTransparency = 1
		name.Font = Enum.Font.GothamMedium
		name.TextSize = 14
		name.TextXAlignment = Enum.TextXAlignment.Left
		name.TextColor3 = Color3.new(1, 1, 1)
		name.Text = row.name
		name.Parent = r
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

-- A purple line between two points: a plain bar when it runs straight
-- north-south or east-west, otherwise a row of dots (bars can't be turned)
local function routeLeg(parent: Instance, a: Vector3, b: Vector3, px: number, spacing: number)
	local dx, dz = b.X - a.X, b.Z - a.Z
	if math.abs(dx) < 1 or math.abs(dz) < 1 then
		line(parent, a, b, px, COLORS.Route, 7)
		return
	end
	local len = math.sqrt(dx * dx + dz * dz)
	local n = math.max(1, math.ceil(len / spacing))
	local grow = spacing * 0.75 / G -- dots grow as the map zooms in, so they stay joined
	for k = 0, n do
		local f = k / n
		frame(parent, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(u(a.X + dx * f), u(a.Z + dz * f)),
			Size = UDim2.new(grow, px, grow, px),
			BackgroundColor3 = COLORS.Route,
			ZIndex = 7,
		})
	end
end

-- Out in the county: along the roads, found by the sat-nav
local function drawWorldRoute(from: Vector3, target: Vector3)
	local key = Atlas.nodeAt(from.X, from.Z) .. ">" .. Atlas.nodeAt(target.X, target.Z)
	if key == routeKey then
		return
	end
	clearRoute()
	routeKey = key
	local points = Atlas.route(from, target)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		routeLeg(big.route, a, b, 5, 24)
		-- the minimap only needs the part near you
		local near = 1800
		if math.abs(a.X - from.X) < near and math.abs(a.Z - from.Z) < near then
			routeLeg(mini.route, a, b, 4, 9)
		end
	end
end

-- along the streets: to the nearest crossing, along one road, along the
-- other, then to the waypoint
local function drawRoute(from: Vector3)
	local target = waypoint
	if not target then
		return
	end
	if Atlas then
		drawWorldRoute(from, target)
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
	local startNode, endNode = Grid.node(pa, pb), Grid.node(ta, tb)
	local points = {
		Vector3.new(from.X, 0, from.Z),
		Vector3.new(from.X, 0, startNode.Z),
		startNode,
		Grid.node(ta, pb),
		endNode,
		Vector3.new(target.X, 0, endNode.Z),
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

-- Zoom and pan the full map -------------------------------------------------------

local MAX_ZOOM = if Atlas then 22 else 4
local bigZoom = 1
local bigCenter = Vector2.new(0.5, 0.5) -- the part of the map in the middle of the window, 0..1

local function applyBigView()
	bigZoom = math.clamp(bigZoom, 1, MAX_ZOOM)
	local halfView = 0.5 / bigZoom
	bigCenter = Vector2.new(math.clamp(bigCenter.X, halfView, 1 - halfView), math.clamp(bigCenter.Y, halfView, 1 - halfView))
	big.root.Size = UDim2.fromScale(bigZoom, bigZoom)
	big.root.Position = UDim2.fromScale(0.5 - bigCenter.X * bigZoom, 0.5 - bigCenter.Y * bigZoom)
	-- more detail shows as you zoom in
	local cityPx = Grid.Span / G * bigZoom * math.max(bigClip.AbsoluteSize.X, 1)
	for _, icon in big.icons do
		icon.Visible = cityPx > 220
	end
	for _, t in big.streetLabels do
		t.Visible = cityPx > 700
	end
	for _, t in regionLabels do
		t.Visible = bigZoom < 5
	end
	for _, t in worldLabels do
		t.Visible = bigZoom >= 1.6 or not t:GetAttribute("Small")
	end
end

-- zoom by `factor`, keeping the point under `screen` (pixels) where it is
local function zoomAt(factor: number, screen: Vector2?)
	local pos, size = bigClip.AbsolutePosition, bigClip.AbsoluteSize
	if size.X <= 0 then
		return
	end
	local sx = if screen then (screen.X - pos.X) / size.X else 0.5
	local sy = if screen then (screen.Y - pos.Y) / size.Y else 0.5
	-- the map fraction under that spot now
	local mx = (sx - (0.5 - bigCenter.X * bigZoom)) / bigZoom
	local my = (sy - (0.5 - bigCenter.Y * bigZoom)) / bigZoom
	bigZoom = math.clamp(bigZoom * factor, 1, MAX_ZOOM)
	bigCenter = Vector2.new((0.5 - sx) / bigZoom + mx, (0.5 - sy) / bigZoom + my)
	applyBigView()
end

local function centreOnMe()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		bigCenter = Vector2.new(u(root.Position.X), u(root.Position.Z))
	end
	applyBigView()
end

-- + and - buttons, for trackpads and anyone without a scroll wheel
local function zoomButton(text: string, y: number, factor: number)
	local b = Instance.new("TextButton")
	b.AnchorPoint = Vector2.new(0, 0)
	b.Position = UDim2.new(1, 12, 0, y)
	b.Size = UDim2.fromOffset(36, 36)
	b.BackgroundColor3 = COLORS.Frame
	b.TextColor3 = Color3.new(1, 1, 1)
	b.Font = Enum.Font.GothamBlack
	b.TextSize = 22
	b.Text = text
	b.AutoButtonColor = true
	b.Parent = bigFrame
	corner(b, UDim.new(0, 8))
	b.MouseButton1Click:Connect(function()
		if factor > 0 then
			zoomAt(factor, nil)
		else
			centreOnMe()
		end
	end)
	return b
end
if Atlas then
	zoomButton("+", 0, 1.6)
	zoomButton("-", 44, 1 / 1.6)
	local me = zoomButton("", 88, 0)
	me.Text = "ME"
	me.TextSize = 12
end

-- click to set a waypoint; drag to move the map
local pressAt: Vector2? = nil
local pressCenter = bigCenter
local dragged = false
clicker.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		pressAt = Vector2.new(input.Position.X, input.Position.Y)
		pressCenter = bigCenter
		dragged = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		setWaypoint(nil)
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if not bigGui.Enabled then
		return
	end
	if pressAt and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
		local now = Vector2.new(input.Position.X, input.Position.Y)
		local moved = now - pressAt
		if moved.Magnitude > 6 then
			dragged = true
		end
		if dragged and bigZoom > 1 then
			local size = bigClip.AbsoluteSize
			bigCenter = pressCenter - Vector2.new(moved.X / size.X, moved.Y / size.Y) / bigZoom
			applyBigView()
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and Atlas then
		zoomAt(if input.Position.Z > 0 then 1.25 else 1 / 1.25, UserInputService:GetMouseLocation())
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if not pressAt then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if not dragged and bigGui.Enabled then
			local pos = worldFromMouse()
			if pos then
				setWaypoint(pos)
			end
		end
		pressAt = nil
	end
end)

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	if input.KeyCode == Enum.KeyCode.M or input.KeyCode == Enum.KeyCode.ButtonSelect then
		bigGui.Enabled = not bigGui.Enabled
		if bigGui.Enabled then
			if bigZoom > 1 then
				centreOnMe() -- you're probably looking for yourself
			else
				applyBigView()
			end
		end
	elseif bigGui.Enabled and Atlas and (input.KeyCode == Enum.KeyCode.Equals or input.KeyCode == Enum.KeyCode.KeypadPlus) then
		zoomAt(1.6, nil)
	elseif bigGui.Enabled and Atlas and (input.KeyCode == Enum.KeyCode.Minus or input.KeyCode == Enum.KeyCode.KeypadMinus) then
		zoomAt(1 / 1.6, nil)
	end
end)

-- while the map is open, the scroll wheel zooms the map, not the camera
local ContextActionService = game:GetService("ContextActionService")
bigGui:GetPropertyChangedSignal("Enabled"):Connect(function()
	if bigGui.Enabled and Atlas then
		ContextActionService:BindActionAtPriority("MapScroll", function()
			return Enum.ContextActionResult.Sink
		end, false, 3000, Enum.UserInputType.MouseWheel)
	else
		ContextActionService:UnbindAction("MapScroll")
		pressAt = nil
	end
end)

-- Every frame ----------------------------------------------------------------------

local zoom = 0.42 -- pixels per stud on the minimap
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
	local targetZoom = 0.42 - 0.17 * math.clamp(speed / 100, 0, 1)
	zoom += (targetZoom - zoom) * math.min(1, dt * 2)

	-- north is always up
	local phi = 0
	mini.root.Size = UDim2.fromOffset(G * zoom, G * zoom)
	mini.root.Position = UDim2.fromOffset(-(pos.X + HALF_G) * zoom, -(pos.Z + HALF_G) * zoom)

	local facing = body.CFrame.LookVector
	local myHeading = math.atan2(facing.X, -facing.Z)
	arrow.Rotation = math.deg(myHeading)

	local radius = SIZE / 2

	-- other players
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local oc = other.Character
			local oroot = oc and oc:FindFirstChild("HumanoidRootPart") :: BasePart?
			local blip = blipFor(other)
			if oroot then
				local sx, sy = toScreen(oroot.Position.X - pos.X, oroot.Position.Z - pos.Z, phi)
				blip.Visible = math.max(math.abs(sx), math.abs(sy)) < radius - 8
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
		-- off the edge of the square window? pin it to the border
		local d = math.max(math.abs(sx), math.abs(sy))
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
