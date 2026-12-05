-- Little things that move on your screen only: police light bars
-- flashing red and blue (and the siren, if a siren sound is set in
-- Shared/Weapons), and pickups spinning and bobbing so they catch your eye.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Weapons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Weapons"))

local rgb = Color3.fromRGB
local RED_ON, RED_OFF = rgb(255, 40, 40), rgb(90, 20, 20)
local BLUE_ON, BLUE_OFF = rgb(40, 90, 255), rgb(20, 30, 90)

type Lights = { red: BasePart?, blue: BasePart?, siren: Sound?, model: Model }
local lights: { [Model]: Lights } = {}

local function find(model: Model, name: string): BasePart?
	local p = model:FindFirstChild(name, true)
	return if p and p:IsA("BasePart") then p else nil
end

local function track(model: Instance)
	if not model:IsA("Model") then
		return
	end
	local entry: Lights = { red = find(model, "LightRed"), blue = find(model, "LightBlue"), siren = nil, model = model }
	if Weapons.Sounds.Siren ~= "" then
		local holder = find(model, "LightBarBase") or entry.red
		if holder then
			local s = Instance.new("Sound")
			s.SoundId = Weapons.Sounds.Siren
			s.Looped = true
			s.Volume = 0.7
			s.RollOffMaxDistance = 500
			s.RollOffMinDistance = 20
			s.Parent = holder
			entry.siren = s
		end
	end
	lights[model] = entry
end

for _, model in CollectionService:GetTagged("PoliceLights") do
	track(model)
end
CollectionService:GetInstanceAddedSignal("PoliceLights"):Connect(track)
CollectionService:GetInstanceRemovedSignal("PoliceLights"):Connect(function(model)
	local entry = lights[model :: Model]
	if entry and entry.siren then
		entry.siren:Destroy()
	end
	lights[model :: Model] = nil
end)

local function setLamp(part: BasePart?, on: boolean, onColor: Color3, offColor: Color3)
	if not part then
		return
	end
	part.Color = if on then onColor else offColor
	part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	local light = part:FindFirstChildOfClass("PointLight")
	if light then
		light.Brightness = if on then 3 else 0
	end
end

-- pickups: remember where each one started
local pickupHome: { [Model]: CFrame } = {}
local function addPickup(model: Instance)
	if model:IsA("Model") then
		local item = model:FindFirstChild("Item")
		if item and item:IsA("Model") then
			pickupHome[item] = item:GetPivot()
		end
	end
end
for _, m in CollectionService:GetTagged("Pickup") do
	addPickup(m)
end
CollectionService:GetInstanceAddedSignal("Pickup"):Connect(addPickup)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	-- a double flash: red twice, then blue twice
	local phase = (t * 3) % 1
	local redOn = (phase < 0.12) or (phase > 0.2 and phase < 0.32)
	local blueOn = (phase > 0.5 and phase < 0.62) or (phase > 0.7 and phase < 0.82)
	for model, entry in lights do
		if not model.Parent then
			lights[model] = nil
			continue
		end
		local active = model:GetAttribute("Siren") == true and not model:GetAttribute("Wrecked")
		setLamp(entry.red, active and redOn, RED_ON, RED_OFF)
		setLamp(entry.blue, active and blueOn, BLUE_ON, BLUE_OFF)
		if entry.siren then
			if active and not entry.siren.IsPlaying then
				entry.siren:Play()
			elseif not active and entry.siren.IsPlaying then
				entry.siren:Stop()
			end
		end
	end
	for item, home in pickupHome do
		if not item.Parent then
			pickupHome[item] = nil
			continue
		end
		item:PivotTo(home * CFrame.new(0, math.sin(t * 2.2) * 0.35, 0) * CFrame.Angles(0, t * 1.8 % (math.pi * 2), 0))
	end
end)
