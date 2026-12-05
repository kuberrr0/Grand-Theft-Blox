-- The police helicopter (4+ stars). It circles above you with a
-- searchlight, so it's hard to lose: it can see you anywhere outdoors.
-- Get under a roof (a building, a tunnel of trees won't do) to hide from
-- it. At 5 stars a marksman on board shoots at you. It can be shot down.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Server = script.Parent.Parent
local Wanted = require(Server.Wanted)
local Guns = require(Server.Combat.Guns)
local Cops = require(script.Parent.Cops)

local Helicopter = {}

local P = Config.Police
local rgb = Color3.fromRGB
local ALTITUDE = 95
local ORBIT = 70
local MAX_SPEED = 85

export type Heli = {
	model: Model,
	root: Part,
	parts: { { part: BasePart, offset: CFrame, rotor: string? } },
	target: Player,
	pos: Vector3,
	vel: Vector3,
	yaw: number,
	angle: number,
	spin: number,
	lastShot: number,
	seeing: boolean,
	standDown: boolean,
	crashing: boolean,
	beamEnd: Part,
	light: SpotLight,
	lamp: Part,
}

local helis: { [Player]: Heli } = {}
local folder: Folder
local rng = Random.new()

local roofParams = RaycastParams.new()
roofParams.FilterType = Enum.RaycastFilterType.Exclude

local function build(
	pos: Vector3
): (Model, Part, { { part: BasePart, offset: CFrame, rotor: string? } }, Part, SpotLight, Part)
	local model = Instance.new("Model")
	model.Name = "Police Helicopter"
	model:SetAttribute("IsVehicle", true)
	model:SetAttribute("MaxHealth", 900)
	model:SetAttribute("Health", 900)
	model:SetAttribute("Bulletproof", false)
	local list = {}
	local root: Part
	local function add(
		name: string,
		size: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material?,
		rotor: string?,
		shape: Enum.PartType?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		if shape then
			p.Shape = shape
		end
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = name == "Hull"
		p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = CFrame.new(pos) * offset
		p.Parent = model
		table.insert(list, { part = p, offset = offset, rotor = rotor })
		return p
	end
	local navy = rgb(28, 40, 72)
	local white = rgb(236, 236, 240)
	-- body
	root = add("Hull", Vector3.new(6, 5, 11), CFrame.new(), navy, Enum.Material.SmoothPlastic)
	add("Nose", Vector3.new(5.6, 4, 3), CFrame.new(0, -0.3, -6.6), navy)
	add(
		"Windscreen",
		Vector3.new(5.2, 3.2, 3.2),
		CFrame.new(0, 0.5, -6.4) * CFrame.Angles(math.rad(-25), 0, 0),
		rgb(40, 60, 80),
		Enum.Material.Glass
	).Transparency =
		0.3
	add("Stripe", Vector3.new(6.05, 1, 10), CFrame.new(0, -0.6, 0.2), white)
	add("Tail", Vector3.new(1.6, 1.6, 13), CFrame.new(0, 1, 11.5), navy)
	add("Fin", Vector3.new(0.4, 4, 2.4), CFrame.new(0, 3, 17.4), navy)
	add("TailWing", Vector3.new(5, 0.3, 1.6), CFrame.new(0, 1.2, 16.4), navy)
	add("Mast", Vector3.new(1.2, 1.4, 1.2), CFrame.new(0, 3.2, -0.5), rgb(40, 40, 44), Enum.Material.Metal)
	for _, x in { -2.8, 2.8 } do
		add("Skid", Vector3.new(0.4, 0.4, 12), CFrame.new(x, -3.8, -0.5), rgb(40, 40, 44), Enum.Material.Metal)
		add("Strut", Vector3.new(0.3, 1.6, 0.3), CFrame.new(x * 0.85, -3, -3), rgb(40, 40, 44), Enum.Material.Metal)
		add("Strut", Vector3.new(0.3, 1.6, 0.3), CFrame.new(x * 0.85, -3, 2.5), rgb(40, 40, 44), Enum.Material.Metal)
	end
	-- rotors (spun every frame)
	for i = 0, 3 do
		add(
			"Blade",
			Vector3.new(0.9, 0.15, 15),
			CFrame.Angles(0, i * math.pi / 2, 0) * CFrame.new(0, 0, 7.5),
			rgb(30, 30, 32),
			Enum.Material.Metal,
			"main"
		)
	end
	for i = 0, 1 do
		add(
			"TailBlade",
			Vector3.new(0.15, 4.5, 0.5),
			CFrame.Angles(i * math.pi / 2, 0, 0),
			rgb(30, 30, 32),
			Enum.Material.Metal,
			"tail"
		)
	end
	-- POLICE on the sides
	for _, side in { -1, 1 } do
		local panel = add("Label", Vector3.new(0.05, 1.4, 6), CFrame.new(side * 3.03, 1, 0.5), navy)
		local gui = Instance.new("SurfaceGui")
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.PixelsPerStud = 25
		gui.Parent = panel
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = "POLICE"
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = white
		label.Parent = gui
	end
	-- flashing beacons
	local red =
		add("BeaconRed", Vector3.new(0.5, 0.5, 0.5), CFrame.new(-1.5, 2.6, 3), rgb(255, 40, 40), Enum.Material.Neon)
	local blue =
		add("BeaconBlue", Vector3.new(0.5, 0.5, 0.5), CFrame.new(1.5, 2.6, 3), rgb(40, 90, 255), Enum.Material.Neon)
	red.Name = "LightRed"
	blue.Name = "LightBlue"
	-- searchlight under the nose
	local lamp = add(
		"Searchlight",
		Vector3.new(1.2, 1.2, 1.2),
		CFrame.new(0, -2.8, -5),
		rgb(255, 250, 220),
		Enum.Material.Neon,
		nil,
		Enum.PartType.Ball
	)
	local light = Instance.new("SpotLight")
	light.Brightness = 6
	light.Range = 60
	light.Angle = 30
	light.Color = rgb(255, 248, 225)
	light.Face = Enum.NormalId.Front
	light.Shadows = true
	light.Parent = lamp
	-- a visible beam down to the ground
	local beamEnd = Instance.new("Part")
	beamEnd.Name = "BeamEnd"
	beamEnd.Size = Vector3.new(0.2, 0.2, 0.2)
	beamEnd.Transparency = 1
	beamEnd.Anchored = true
	beamEnd.CanCollide = false
	beamEnd.CanQuery = false
	beamEnd.CanTouch = false
	beamEnd.Parent = model
	local a0 = Instance.new("Attachment")
	a0.Parent = lamp
	local a1 = Instance.new("Attachment")
	a1.Parent = beamEnd
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.5
	beam.Width1 = 22
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Color = ColorSequence.new(rgb(255, 248, 220))
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	beam.Segments = 1
	beam.Parent = lamp
	model.PrimaryPart = root
	model:SetAttribute("Siren", true)
	game:GetService("CollectionService"):AddTag(model, "PoliceLights")
	model.Parent = folder
	return model, root, list, beamEnd, light, lamp
end

local function targetRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if humanoid and root and humanoid.Health > 0 then
		return root
	end
	return nil
end

-- Outdoors? (nothing over their head)
local function underSky(pos: Vector3, ignore: { Instance }): boolean
	roofParams.FilterDescendantsInstances = ignore
	return Workspace:Raycast(pos + Vector3.new(0, 3, 0), Vector3.new(0, 150, 0), roofParams) == nil
end

function Helicopter.has(player: Player): boolean
	return helis[player] ~= nil
end

function Helicopter.spawn(player: Player)
	if helis[player] then
		return
	end
	local root = targetRoot(player)
	if not root then
		return
	end
	local a = rng:NextNumber(0, math.pi * 2)
	local start = root.Position + Vector3.new(math.cos(a) * 400, ALTITUDE + 30, math.sin(a) * 400)
	local model, hull, list, beamEnd, light, lamp = build(start)
	helis[player] = {
		model = model,
		root = hull,
		parts = list,
		target = player,
		pos = start,
		vel = Vector3.zero,
		yaw = a,
		angle = a,
		spin = 0,
		lastShot = 0,
		seeing = false,
		standDown = false,
		crashing = false,
		beamEnd = beamEnd,
		light = light,
		lamp = lamp,
	}
end

function Helicopter.standDown(player: Player)
	local h = helis[player]
	if h then
		h.standDown = true
	end
end

local function place(h: Heli, cf: CFrame, lampAim: Vector3?)
	local parts = {}
	local frames = {}
	local mainSpin = CFrame.new(0, 3.9, -0.5) * CFrame.Angles(0, h.spin, 0)
	local tailSpin = CFrame.new(1, 1.4, 17.4) * CFrame.Angles(h.spin * 1.6, 0, 0)
	for _, item in h.parts do
		local frame
		if item.rotor == "main" then
			frame = cf * mainSpin * item.offset
		elseif item.rotor == "tail" then
			frame = cf * tailSpin * item.offset
		elseif item.part == h.lamp and lampAim then
			local p = (cf * item.offset).Position
			frame = CFrame.lookAt(p, lampAim)
		else
			frame = cf * item.offset
		end
		table.insert(parts, item.part)
		table.insert(frames, frame)
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function crash(h: Heli)
	h.crashing = true
	h.model:SetAttribute("Siren", false)
	local start = os.clock()
	local fall = h.pos
	local cf = h.root.CFrame
	task.spawn(function()
		local vy = 0
		while os.clock() - start < 6 do
			local dt = task.wait()
			vy -= 60 * dt
			fall += Vector3.new(0, vy * dt, 0) + h.vel * dt
			h.spin += dt * 10
			cf = CFrame.new(fall) * (cf - cf.Position) * CFrame.Angles(0, dt * 4, 0)
			place(h, cf, nil)
			local hit = Workspace:Raycast(fall, Vector3.new(0, -4, 0), roofParams)
			if hit or fall.Y < 0 then
				break
			end
		end
		Guns.explode(fall, 30, 160, nil)
		for _, item in h.parts do
			item.part.Color = item.part.Color:Lerp(rgb(20, 20, 20), 0.8)
		end
		local fire = Instance.new("Fire")
		fire.Size = 14
		fire.Heat = 15
		fire.Parent = h.root
		task.wait(25)
		h.model:Destroy()
	end)
end

local function update(h: Heli, dt: number, now: number)
	if h.crashing then
		return
	end
	if h.model:GetAttribute("Wrecked") or (h.model:GetAttribute("Health") or 1) <= 0 then
		helis[h.target] = nil
		crash(h)
		return
	end
	local root = targetRoot(h.target)
	local goal: Vector3
	if h.standDown or not root or not h.target.Parent then
		-- fly away and vanish
		local away = Vector3.new(math.cos(h.yaw), 0, math.sin(h.yaw))
		goal = h.pos + away * 300 + Vector3.new(0, 40, 0)
		if not h.standDown then
			h.standDown = true
		end
		h.model:SetAttribute("Siren", false)
	else
		local lastKnown, unseen = Wanted.lastKnown(h.target)
		local center = if h.seeing or not lastKnown or unseen < 2 then root.Position else lastKnown :: Vector3
		h.angle += dt * 0.28
		goal = Vector3.new(center.X, 0, center.Z)
			+ Vector3.new(math.cos(h.angle) * ORBIT, ALTITUDE, math.sin(h.angle) * ORBIT)
	end
	-- smooth flying
	local to = goal - h.pos
	local desired = if to.Magnitude > 1 then to.Unit * math.min(MAX_SPEED, to.Magnitude * 0.9) else Vector3.zero
	h.vel += (desired - h.vel) * math.min(1, dt * 1.2)
	h.pos += h.vel * dt
	h.spin += dt * 22
	-- face the player (or the way it's going), lean into the motion
	local facePoint = if root and not h.standDown then root.Position else h.pos + h.vel
	local look = Vector3.new(facePoint.X - h.pos.X, 0, facePoint.Z - h.pos.Z)
	if look.Magnitude > 1 then
		local targetYaw = math.atan2(-look.X, -look.Z)
		local diff = (targetYaw - h.yaw + math.pi) % (2 * math.pi) - math.pi
		h.yaw += diff * math.min(1, dt * 1.5)
	end
	local localVel = CFrame.Angles(0, h.yaw, 0):VectorToObjectSpace(h.vel)
	local pitch = math.clamp(-localVel.Z / MAX_SPEED, -1, 1) * math.rad(-14)
	local roll = math.clamp(localVel.X / MAX_SPEED, -1, 1) * math.rad(-12)
	local cf = CFrame.new(h.pos) * CFrame.Angles(0, h.yaw, 0) * CFrame.Angles(pitch, 0, roll)

	-- searchlight on the player (or where they were)
	local aim = if root and not h.standDown then root.Position else h.pos + Vector3.new(0, -ALTITUDE, 0)
	place(h, cf, aim)
	h.beamEnd.CFrame = CFrame.new(aim - Vector3.new(0, 2, 0))
	h.light.Range = math.clamp((aim - h.pos).Magnitude + 20, 60, 160)

	if h.standDown then
		if (h.pos - (if root then root.Position else h.pos)).Magnitude > 450 or not root then
			helis[h.target] = nil
			h.model:Destroy()
		end
		return
	end

	-- spotting: anywhere outdoors within range
	local character = h.target.Character
	local d = if root then (root.Position - h.pos).Magnitude else math.huge
	h.seeing = root ~= nil
		and d < P.HeliSightRange
		and underSky(root.Position, { character :: Instance, h.model, Cops.folder() })
	if h.seeing and root then
		Wanted.spotted(h.target, root.Position)
	end

	-- the marksman (5 stars)
	if h.seeing and root and Wanted.getLevel(h.target) >= 5 and now - h.lastShot > 1.1 then
		h.lastShot = now
		local def = Weapons.get("Rifle")
		local origin = (cf * CFrame.new(2.5, -1.5, -2)).Position
		local miss = rng:NextNumber() > P.Accuracy * 0.6
		local aimAt = root.Position
			+ (if miss then Vector3.new(rng:NextNumber(-5, 5), 0, rng:NextNumber(-5, 5)) else Vector3.zero)
		local r = Guns.bullet(origin, aimAt - origin, def, h.model, { h.model })
		Guns.showShot(h.model, "Rifle", origin, { r }, nil)
	end
end

function Helicopter.start(city)
	folder = Instance.new("Folder")
	folder.Name = "Helicopters"
	folder.Parent = city.Folder
	roofParams.FilterDescendantsInstances = { folder }
	Players.PlayerRemoving:Connect(function(player)
		local h = helis[player]
		if h then
			h.standDown = true
		end
	end)
end

function Helicopter.step(dt: number, now: number)
	for _, h in helis do
		local ok, err = pcall(update, h, dt, now)
		if not ok then
			warn("[Police] helicopter error: " .. tostring(err))
		end
	end
end

return Helicopter
