-- Cars can be shot up. Each car has health (the "Health" attribute on the
-- car); as it drops the engine smokes, then catches fire, and at zero the
-- car blows up, hurting anyone close. What's left is a burnt-out wreck
-- nobody can drive, which is cleared away later.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Damage = require(script.Parent.Damage)

local VehicleDamage = {}

local MAX_HEALTH = 320
local SMOKE_AT = 0.5
local FIRE_AT = 0.2

local function chassisOf(model: Model): BasePart?
	return model:FindFirstChild("Chassis") :: BasePart?
end

local function ensureHealth(model: Model): number
	local h = model:GetAttribute("Health")
	if h == nil then
		local max = model:GetAttribute("MaxHealth") or MAX_HEALTH
		model:SetAttribute("MaxHealth", max)
		model:SetAttribute("Health", max)
		return max
	end
	return h
end

local function addEffect(model: Model, name: string, make: () -> Instance)
	local chassis = chassisOf(model)
	if not chassis or chassis:FindFirstChild(name) then
		return
	end
	local fx = make()
	fx.Name = name
	fx.Parent = chassis
end

local function smoke(model: Model, thick: boolean)
	addEffect(model, if thick then "ThickSmoke" else "EngineSmoke", function()
		local s = Instance.new("Smoke")
		s.Color = if thick then Color3.fromRGB(30, 30, 30) else Color3.fromRGB(140, 140, 140)
		s.Opacity = if thick then 0.45 else 0.2
		s.RiseVelocity = if thick then 9 else 5
		s.Size = if thick then 6 else 3
		return s
	end)
end

local function fire(model: Model)
	addEffect(model, "EngineFire", function()
		local f = Instance.new("Fire")
		f.Heat = 12
		f.Size = 7
		f.Color = Color3.fromRGB(255, 140, 40)
		f.SecondaryColor = Color3.fromRGB(255, 40, 20)
		return f
	end)
end

local function nearestPlayer(pos: Vector3): number
	local best = math.huge
	for _, player in Players:GetPlayers() do
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		if r then
			best = math.min(best, (r.Position - pos).Magnitude)
		end
	end
	return best
end

local function wreck(model: Model, attacker: Player | Model | nil)
	if model:GetAttribute("Wrecked") then
		return
	end
	model:SetAttribute("Wrecked", true)
	model:SetAttribute("Health", 0)
	local chassis = chassisOf(model)
	if not chassis then
		return
	end
	local pos = chassis.Position

	-- throw everyone out
	local seat = model:FindFirstChild("DriverSeat") :: VehicleSeat?
	if seat and seat.Occupant then
		local occupant = seat.Occupant
		occupant.Sit = false
		occupant.Jump = true
	end

	-- the bang
	local blast = Instance.new("Explosion")
	blast.Position = pos + Vector3.new(0, 2, 0)
	blast.BlastRadius = 18
	blast.BlastPressure = 150000
	blast.DestroyJointRadiusPercent = 0
	blast.ExplosionType = Enum.ExplosionType.NoCraters
	blast.Parent = Workspace
	Damage.blast(pos, 20, 120, attacker)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local fx = remotes and remotes:FindFirstChild("CombatFx") :: RemoteEvent?
	if fx then
		fx:FireAllClients("Boom", pos, 20)
	end
	-- a hop into the air
	chassis:ApplyImpulse(Vector3.new(0, 45, 0) * chassis.AssemblyMass)
	chassis:ApplyAngularImpulse(Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * chassis.AssemblyMass * 60)

	-- burnt out
	local body = model:FindFirstChild("Body")
	if body then
		for _, part in body:GetDescendants() do
			if part:IsA("BasePart") then
				part.Color = part.Color:Lerp(Color3.fromRGB(20, 18, 16), 0.82)
				if part.Material == Enum.Material.Glass or part.Transparency > 0.2 then
					part.Transparency = 1
				elseif part.Material == Enum.Material.Neon then
					part.Material = Enum.Material.SmoothPlastic
				end
				part.Reflectance = 0
			end
		end
	end
	fire(model)
	smoke(model, true)

	-- the movers stop pushing; nobody can get in
	local drive = chassis:FindFirstChild("DriveVelocity") :: LinearVelocity?
	local turn = chassis:FindFirstChild("DriveTurn") :: AngularVelocity?
	task.delay(0.3, function()
		if drive then
			drive.PlaneVelocity = Vector2.zero
			drive.MaxForce = chassis.AssemblyMass * 25
		end
		if turn then
			turn.AngularVelocity = Vector3.zero
			turn.MaxTorque = chassis.AssemblyMass * 400
		end
		for _, d in model:GetDescendants() do
			if d:IsA("ProximityPrompt") then
				d.Enabled = false
			end
		end
	end)

	-- tidy away once nobody's looking
	task.spawn(function()
		task.wait(40)
		while model.Parent do
			if nearestPlayer(chassis.Position) > 160 then
				model:Destroy()
				return
			end
			task.wait(5)
		end
	end)
end

-- Damage a car (a bullet, a blast)
function VehicleDamage.hit(model: Model, amount: number, attacker: Player | Model | nil)
	if model:GetAttribute("Wrecked") or model:GetAttribute("Bulletproof") then
		return
	end
	local health = ensureHealth(model) - amount
	local max = model:GetAttribute("MaxHealth") or MAX_HEALTH
	model:SetAttribute("Health", math.max(0, health))
	if health <= 0 then
		wreck(model, attacker)
	elseif health < max * FIRE_AT then
		fire(model)
		smoke(model, true)
		-- once it's burning it goes up by itself
		if not model:GetAttribute("Burning") then
			model:SetAttribute("Burning", true)
			task.delay(6, function()
				if model.Parent and not model:GetAttribute("Wrecked") then
					wreck(model, attacker)
				end
			end)
		end
	elseif health < max * SMOKE_AT then
		smoke(model, false)
	end
end

-- Every car near an explosion takes damage
function VehicleDamage.blast(center: Vector3, radius: number, amount: number, attacker: Player | Model | nil)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local seen: { [Model]: boolean } = {}
	for _, part in Workspace:GetPartBoundsInRadius(center, radius, params) do
		if part.Name ~= "Chassis" and part.Name ~= "Hull" then
			continue
		end
		local model = part.Parent
		if model and model:IsA("Model") and model:GetAttribute("IsVehicle") and not seen[model] then
			seen[model] = true
			local d = (part.Position - center).Magnitude
			VehicleDamage.hit(model, amount * math.clamp(1.2 - d / radius, 0.2, 1), attacker)
		end
	end
end

return VehicleDamage
