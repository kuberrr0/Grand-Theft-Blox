-- The look and sound of fighting, drawn on your screen only: bullet
-- tracers, muzzle flashes, sparks and dust where bullets land, the bang of
-- each gun, arm swings, and the shake when something blows up.
-- Used by Combat.client for your own shots and for everyone else's.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Weapons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Weapons"))

local Fx = {}

local rgb = Color3.fromRGB
local folder = Instance.new("Folder")
folder.Name = "LocalCombatFx"
folder.Parent = Workspace

local SPARK_TEXTURE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE_TEXTURE = "rbxasset://textures/particles/smoke_main.dds"

function Fx.folder(): Folder
	return folder
end

-- Play a sound at a point in the world (or attached to a part)
function Fx.sound(id: string?, at: Vector3 | BasePart, volume: number?, pitch: number?, maxDistance: number?)
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume or 1
	sound.PlaybackSpeed = (pitch or 1) * (0.94 + math.random() * 0.12)
	sound.RollOffMaxDistance = maxDistance or 600
	sound.RollOffMinDistance = 12
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	if typeof(at) == "Vector3" then
		local holder = Instance.new("Attachment")
		holder.WorldPosition = at
		holder.Parent = Workspace.Terrain
		sound.Parent = holder
		Debris:AddItem(holder, 4)
	else
		sound.Parent = at
		Debris:AddItem(sound, 4)
	end
	sound:Play()
end

-- A sound that isn't anywhere in particular (hit markers, clicks)
function Fx.uiSound(id: string?, volume: number?, pitch: number?)
	if not id or id == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume or 0.5
	sound.PlaybackSpeed = pitch or 1
	sound.Parent = Workspace.CurrentCamera
	sound:Play()
	Debris:AddItem(sound, 3)
end

local function neon(size: Vector3, cf: CFrame, color: Color3, transparency: number?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Size = size
	p.CFrame = cf
	p.Transparency = transparency or 0
	p.Parent = folder
	return p
end

function Fx.tracer(from: Vector3, to: Vector3, color: Color3?, width: number?)
	local dir = to - from
	local len = dir.Magnitude
	if len < 1 then
		return
	end
	-- a short bright streak that flies along the shot, plus a faint line
	local w = width or 0.09
	local line = neon(Vector3.new(w, w, len), CFrame.lookAt(from + dir / 2, to), color or rgb(255, 230, 160), 0.55)
	TweenService:Create(line, TweenInfo.new(0.12), { Transparency = 1 }):Play()
	Debris:AddItem(line, 0.15)
	local streakLen = math.min(len, 9)
	local streak = neon(
		Vector3.new(w * 1.6, w * 1.6, streakLen),
		CFrame.lookAt(from, to) * CFrame.new(0, 0, -streakLen / 2),
		rgb(255, 245, 210),
		0.1
	)
	local travel = math.max(0.03, len / 1400)
	TweenService:Create(streak, TweenInfo.new(travel, Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -(len - streakLen / 2)),
	}):Play()
	Debris:AddItem(streak, travel + 0.02)
end

function Fx.flash(at: Vector3, look: Vector3, scale: number?)
	local s = scale or 1
	local cf = CFrame.lookAt(at, at + look)
	local core = neon(Vector3.new(0.5 * s, 0.5 * s, 0.9 * s), cf * CFrame.new(0, 0, -0.35 * s), rgb(255, 220, 120), 0.1)
	core.Shape = Enum.PartType.Ball
	local petals = neon(
		Vector3.new(1.1 * s, 0.12 * s, 0.5 * s),
		cf * CFrame.Angles(0, 0, math.random() * math.pi),
		rgb(255, 190, 90),
		0.25
	)
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 200, 120)
	light.Range = 14 * s
	light.Brightness = 4
	light.Shadows = false
	light.Parent = core
	Debris:AddItem(core, 0.05)
	Debris:AddItem(petals, 0.04)
end

local function burst(
	at: Vector3,
	normal: Vector3?,
	color: ColorSequence,
	texture: string,
	count: number,
	speed: NumberRange,
	size: number,
	life: number,
	light: Color3?
)
	local holder = Instance.new("Attachment")
	holder.WorldCFrame = CFrame.lookAt(at, at + (normal or Vector3.yAxis))
	holder.Parent = Workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Color = color
	e.LightEmission = if light then 1 else 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, size * 0.2) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(life * 0.5, life)
	e.Speed = speed
	e.SpreadAngle = Vector2.new(50, 50)
	e.EmissionDirection = Enum.NormalId.Front
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Drag = 3
	e.Rate = 0
	e.Parent = holder
	e:Emit(count)
	Debris:AddItem(holder, life + 0.2)
end

-- Where a bullet lands: kind is "flesh", "metal", "glass", "wall" or "none"
function Fx.impact(at: Vector3, from: Vector3, kind: string)
	if kind == "none" then
		return
	end
	local normal = (from - at)
	normal = if normal.Magnitude > 0.01 then normal.Unit else Vector3.yAxis
	if kind == "flesh" then
		burst(at, normal, ColorSequence.new(rgb(140, 10, 10)), SMOKE_TEXTURE, 8, NumberRange.new(4, 10), 0.6, 0.35)
	elseif kind == "metal" then
		burst(
			at,
			normal,
			ColorSequence.new(rgb(255, 210, 120)),
			SPARK_TEXTURE,
			10,
			NumberRange.new(15, 30),
			0.35,
			0.25,
			rgb(255, 200, 120)
		)
		Fx.sound(Weapons.Sounds.Impact, at, 0.35, 2.2, 120)
	else
		burst(at, normal, ColorSequence.new(rgb(170, 160, 145)), SMOKE_TEXTURE, 6, NumberRange.new(3, 9), 0.9, 0.5)
		burst(
			at,
			normal,
			ColorSequence.new(rgb(255, 220, 150)),
			SPARK_TEXTURE,
			4,
			NumberRange.new(10, 20),
			0.25,
			0.15,
			rgb(255, 200, 120)
		)
		if kind == "glass" then
			Fx.sound(Weapons.Sounds.Impact, at, 0.4, 3, 120)
		end
	end
end

-- Where a character's gun barrel is (or nil)
function Fx.muzzleOf(character: Instance?): Attachment?
	if not character then
		return nil
	end
	local holder = character:FindFirstChildOfClass("Tool") or character:FindFirstChild("HeldWeapon")
	local handle = holder and holder:FindFirstChild("Handle")
	return handle and handle:FindFirstChild("Muzzle") :: Attachment?
end

-- A whole shot: flash, bang, tracers and impacts
function Fx.shot(
	shooter: Instance?,
	weaponId: string,
	origin: Vector3,
	points: { Vector3 },
	kinds: { string },
	isMine: boolean?
)
	local def = Weapons.get(weaponId)
	local muzzle = Fx.muzzleOf(shooter)
	local from = if muzzle then muzzle.WorldPosition else origin
	local first = points[1] or (from + Vector3.new(0, 0, -1))
	local look = first - from
	Fx.flash(
		from,
		if look.Magnitude > 0.01 then look.Unit else Vector3.zAxis,
		if def and def.Class == "shotgun" then 1.5 else 1
	)
	if def then
		Fx.sound(
			def.Sound,
			muzzle and (muzzle.Parent :: BasePart) or from,
			(def.Volume or 1) * (if isMine then 0.8 else 1),
			def.Pitch,
			900
		)
	end
	for i, p in points do
		-- not every pellet gets a tracer
		if i <= 4 then
			Fx.tracer(from, p, nil, if def and def.Class == "sniper" then 0.14 else nil)
		end
		Fx.impact(p, from, kinds[i] or "wall")
	end
end

-- Swing an arm (punches, bats). Works on anyone's character, on your screen.
local swinging: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function Fx.swing(character: Instance?, weaponId: string)
	if not character or swinging[character] then
		return
	end
	local def = Weapons.get(weaponId)
	local leftHand = weaponId == "Fists" and math.random() < 0.5
	local upper = character:FindFirstChild(if leftHand then "LeftUpperArm" else "RightUpperArm")
	local joint = upper and upper:FindFirstChild(if leftHand then "LeftShoulder" else "RightShoulder") :: Motor6D?
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if def and root then
		Fx.sound(def.Sound, root, 0.7, def.Pitch, 80)
	end
	if not joint then
		return
	end
	swinging[character] = true
	local base = joint.C0
	local side = if leftHand then -1 else 1
	local windUp, strike
	if weaponId == "Bat" then
		windUp = base * CFrame.Angles(math.rad(40), 0, math.rad(60 * side))
		strike = base * CFrame.Angles(math.rad(70), 0, math.rad(-70 * side))
	elseif weaponId == "Grenade" then
		windUp = base * CFrame.Angles(math.rad(150), 0, 0)
		strike = base * CFrame.Angles(math.rad(60), 0, 0)
	else
		windUp = base * CFrame.Angles(math.rad(50), 0, math.rad(20 * side))
		strike = base * CFrame.Angles(math.rad(95), 0, math.rad(-10 * side))
	end
	task.spawn(function()
		local t1 = TweenService:Create(joint, TweenInfo.new(0.08, Enum.EasingStyle.Quad), { C0 = windUp })
		t1:Play()
		t1.Completed:Wait()
		local t2 = TweenService:Create(
			joint,
			TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ C0 = strike }
		)
		t2:Play()
		t2.Completed:Wait()
		local t3 = TweenService:Create(joint, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { C0 = base })
		t3:Play()
		t3.Completed:Wait()
		swinging[character] = nil
	end)
end

-- A big bang: flash of light, and the camera shakes if you're close
local shake = 0
function Fx.boom(at: Vector3, radius: number)
	local light = Instance.new("Part")
	light.Anchored = true
	light.CanCollide = false
	light.CanQuery = false
	light.CanTouch = false
	light.Transparency = 1
	light.Position = at
	light.Parent = folder
	local pl = Instance.new("PointLight")
	pl.Color = rgb(255, 170, 80)
	pl.Range = radius * 3
	pl.Brightness = 8
	pl.Parent = light
	TweenService:Create(pl, TweenInfo.new(0.6), { Brightness = 0 }):Play()
	Debris:AddItem(light, 0.7)
	burst(at, Vector3.yAxis, ColorSequence.new(rgb(60, 55, 50)), SMOKE_TEXTURE, 25, NumberRange.new(8, 25), 6, 2.5)
	local camera = Workspace.CurrentCamera
	if camera then
		local d = (camera.CFrame.Position - at).Magnitude
		if d < radius * 6 then
			shake = math.max(shake, math.clamp(1 - d / (radius * 6), 0, 1) * 1.2)
		end
	end
end

-- Called every frame by Combat.client: applies any camera shake
function Fx.stepShake(dt: number, camera: Camera)
	if shake <= 0.01 then
		shake = 0
		return
	end
	local s = shake
	camera.CFrame *= CFrame.Angles(
		math.rad((math.random() - 0.5) * 3 * s),
		math.rad((math.random() - 0.5) * 3 * s),
		math.rad((math.random() - 0.5) * 2 * s)
	)
	shake = math.max(0, shake - dt * 1.8)
end

return Fx
