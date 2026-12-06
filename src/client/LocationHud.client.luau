-- Shows where you are: the district name in the bottom-left corner, and
-- the name of a building in the middle of the screen when you walk in.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local WorldMap = require(Shared:WaitForChild("WorldMap"))
local DayCycle = require(Shared:WaitForChild("DayCycle"))

local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "LocationHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

-- District card -------------------------------------------------------------------

local card = Instance.new("Frame")
card.Name = "District"
card.AnchorPoint = Vector2.new(0, 1)
card.Position = UDim2.new(0, 20, 1, -240) -- just above the minimap
card.Size = UDim2.fromOffset(300, 58)
card.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
card.BackgroundTransparency = 0.35
card.Parent = gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = card

local stripe = Instance.new("Frame")
stripe.Size = UDim2.new(0, 5, 1, -16)
stripe.Position = UDim2.fromOffset(10, 8)
stripe.BorderSizePixel = 0
stripe.BackgroundColor3 = Color3.fromRGB(250, 220, 120)
stripe.Parent = card

local districtLabel = Instance.new("TextLabel")
districtLabel.BackgroundTransparency = 1
districtLabel.Position = UDim2.fromOffset(24, 6)
districtLabel.Size = UDim2.new(1, -120, 0, 28)
districtLabel.Font = Enum.Font.GothamBlack
districtLabel.TextSize = 24
districtLabel.TextXAlignment = Enum.TextXAlignment.Left
districtLabel.TextColor3 = Color3.new(1, 1, 1)
districtLabel.Text = ""
districtLabel.Parent = card

local blurbLabel = Instance.new("TextLabel")
blurbLabel.BackgroundTransparency = 1
blurbLabel.Position = UDim2.fromOffset(24, 32)
blurbLabel.Size = UDim2.new(1, -30, 0, 18)
blurbLabel.Font = Enum.Font.Gotham
blurbLabel.TextSize = 15
blurbLabel.TextXAlignment = Enum.TextXAlignment.Left
blurbLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
blurbLabel.Text = ""
blurbLabel.Parent = card

-- The time of day, in the top right of the card
local clockLabel = Instance.new("TextLabel")
clockLabel.Name = "Clock"
clockLabel.BackgroundTransparency = 1
clockLabel.AnchorPoint = Vector2.new(1, 0)
clockLabel.Position = UDim2.new(1, -12, 0, 8)
clockLabel.Size = UDim2.fromOffset(92, 24)
clockLabel.Font = Enum.Font.GothamBold
clockLabel.TextSize = 18
clockLabel.TextXAlignment = Enum.TextXAlignment.Right
clockLabel.TextColor3 = Color3.fromRGB(255, 235, 190)
clockLabel.Text = ""
clockLabel.Visible = Config.Time.ShowClock ~= false
clockLabel.Parent = card

task.spawn(function()
	while true do
		local hour = DayCycle.now()
		clockLabel.Text = DayCycle.format(hour)
		-- warm by day, cool blue at night
		clockLabel.TextColor3 = if DayCycle.isNight(hour) then Color3.fromRGB(170, 200, 255) else Color3.fromRGB(255, 235, 190)
		task.wait(0.5)
	end
end)

-- Building banner -------------------------------------------------------------------

local banner = Instance.new("Frame")
banner.Name = "Place"
banner.AnchorPoint = Vector2.new(0.5, 0)
banner.Position = UDim2.new(0.5, 0, 0, 120)
banner.Size = UDim2.fromOffset(460, 70)
banner.BackgroundTransparency = 1
banner.Parent = gui

local placeLabel = Instance.new("TextLabel")
placeLabel.BackgroundTransparency = 1
placeLabel.Size = UDim2.new(1, 0, 0, 42)
placeLabel.Font = Enum.Font.GothamBlack
placeLabel.TextSize = 34
placeLabel.TextColor3 = Color3.new(1, 1, 1)
placeLabel.TextStrokeTransparency = 0.4
placeLabel.TextTransparency = 1
placeLabel.TextStrokeColor3 = Color3.new(0, 0, 0)
placeLabel.Parent = banner

local kindLabel = Instance.new("TextLabel")
kindLabel.BackgroundTransparency = 1
kindLabel.Position = UDim2.fromOffset(0, 42)
kindLabel.Size = UDim2.new(1, 0, 0, 22)
kindLabel.Font = Enum.Font.GothamMedium
kindLabel.TextSize = 18
kindLabel.TextColor3 = Color3.fromRGB(255, 215, 120)
kindLabel.TextStrokeTransparency = 0.5
kindLabel.TextTransparency = 1
kindLabel.Parent = banner

local FADE = TweenInfo.new(0.4)
local showToken = 0

local function showPlace(name: string, kind: string)
	showToken += 1
	local token = showToken
	placeLabel.Text = name
	kindLabel.Text = string.upper(kind)
	TweenService:Create(placeLabel, FADE, { TextTransparency = 0, TextStrokeTransparency = 0.4 }):Play()
	TweenService:Create(kindLabel, FADE, { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
	task.delay(3, function()
		if token == showToken then
			TweenService:Create(placeLabel, FADE, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			TweenService:Create(kindLabel, FADE, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

-- Zones -----------------------------------------------------------------------------

local placeZones: { BasePart } = {}
local districtZones: { BasePart } = {}

local function consider(item: Instance)
	if not item:IsA("BasePart") then
		return
	end
	if item.Name == "Zone" and item:GetAttribute("Place") then
		table.insert(placeZones, item)
	elseif item.Name == "DistrictZone" then
		table.insert(districtZones, item)
	end
end

local function inside(zone: BasePart, pos: Vector3): boolean
	local p = zone.CFrame:PointToObjectSpace(pos)
	local h = zone.Size / 2
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

local city = Workspace:WaitForChild("City")
for _, item in city:GetDescendants() do
	consider(item)
end
city.DescendantAdded:Connect(consider)

-- shops in the towns out in the country have the same kind of zones
local function watchWorld(world: Instance)
	for _, item in world:GetDescendants() do
		consider(item)
	end
	world.DescendantAdded:Connect(consider)
end
if Workspace:FindFirstChild("World") then
	watchWorld(Workspace.World)
end
Workspace.ChildAdded:Connect(function(child)
	if child.Name == "World" then
		watchWorld(child)
	end
end)

local currentDistrict: string? = nil
local currentPlace: BasePart? = nil

while true do
	task.wait(0.25)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		continue
	end
	local pos = root.Position

	local district: BasePart? = nil
	for _, zone in districtZones do
		if zone.Parent and inside(zone, pos) then
			district = zone
			break
		end
	end
	local name = if district then district:GetAttribute("District") else (city:GetAttribute("CityName") or "Outskirts")
	local blurb = if district then tostring(district:GetAttribute("Blurb") or "") else "Outskirts"
	local color = district and district:GetAttribute("Color")
	-- out past the city: the town or wild area you're in
	if not district and Config.World and Config.World.Enabled and math.max(math.abs(pos.X), math.abs(pos.Z)) > WorldMap.CityGroundHalf then
		local wildName, wildBlurb, wildColor = WorldMap.describe(pos.X, pos.Z)
		name, blurb, color = wildName, wildBlurb, wildColor
	end
	if name ~= currentDistrict then
		currentDistrict = name
		districtLabel.Text = string.upper(tostring(name))
		blurbLabel.Text = blurb
		if typeof(color) == "Color3" then
			stripe.BackgroundColor3 = color
		end
		card.BackgroundTransparency = 0.1
		TweenService:Create(card, TweenInfo.new(1), { BackgroundTransparency = 0.35 }):Play()
	end

	local place: BasePart? = nil
	for _, zone in placeZones do
		if zone.Parent and inside(zone, pos) then
			place = zone
			break
		end
	end
	if place ~= currentPlace then
		currentPlace = place
		if place then
			showPlace(tostring(place:GetAttribute("Place")), tostring(place:GetAttribute("Kind") or ""))
		end
	end
end
