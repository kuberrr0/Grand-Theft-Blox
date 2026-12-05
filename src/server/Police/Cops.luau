-- Police officers on foot.
--
-- Each officer is after one player. What they do depends on that
-- player's stars (see Config.Police):
--   * low stars: run you down and arrest you (stand still near an
--     officer and the cuffs go on). They only shoot if you have a gun out,
--     or you've hurt one of them.
--   * 3+ stars: they shoot on sight.
--   * lost sight of you: they head for where you were last seen and
--     search around there.
--   * no stars any more: they lose interest and leave.
-- They find their way round buildings with Roblox's pathfinding, take
-- cover behind nothing (they're brave), and can be run over.

local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Server = script.Parent.Parent
local Wanted = require(Server.Wanted)
local Damage = require(Server.Combat.Damage)
local Guns = require(Server.Combat.Guns)
local WeaponModels = require(Server.Combat.WeaponModels)
local Pickups = require(Server.Combat.Pickups)
local Pedestrians = require(Server.Pedestrians)
local PoliceLook = require(script.Parent.PoliceLook)

local Cops = {}

local P = Config.Police

export type Cop = {
	model: Model,
	humanoid: Humanoid,
	root: BasePart,
	target: Player,
	weapon: string,
	heavy: boolean,
	seeing: boolean,
	seenSince: number, -- when they first saw the target this time
	lastShot: number,
	burst: number,
	hostile: boolean, -- the target has hurt the police
	standDown: boolean,
	leaveAt: number,
	born: number,
	guard: Vector3?, -- roadblock officers stay near here
	path: { Vector3 },
	pathIndex: number,
	pathTime: number,
	pathBusy: boolean,
	wander: Vector3?,
	wanderTime: number,
	aimPose: boolean,
	shoulderC0: CFrame?,
	leftShoulderC0: CFrame?,
	stunnedUntil: number,
}

local cops: { [Model]: Cop } = {}
local folder: Folder
local rng = Random.new()

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true

function Cops.all(): { [Model]: Cop }
	return cops
end

function Cops.folder(): Folder
	return folder
end

local function targetParts(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- Update what sight lines ignore (people, cars, effects)
function Cops.setSightIgnore(list: { Instance })
	sightParams.FilterDescendantsInstances = list
end

-- Is there a clear line between two points? (only buildings and the
-- ground block it; people and cars don't)
function Cops.clearLine(from: Vector3, to: Vector3): boolean
	local dir = to - from
	if dir.Magnitude < 1 then
		return true
	end
	local hit = Workspace:Raycast(from, dir, sightParams)
	return hit == nil
end

local function setAimPose(cop: Cop, on: boolean, pitch: number)
	local upper = cop.model:FindFirstChild("RightUpperArm")
	local shoulder = upper and upper:FindFirstChild("RightShoulder") :: Motor6D?
	if not shoulder then
		return
	end
	if not cop.shoulderC0 then
		cop.shoulderC0 = shoulder.C0
	end
	local leftUpper = cop.model:FindFirstChild("LeftUpperArm")
	local left = leftUpper and leftUpper:FindFirstChild("LeftShoulder") :: Motor6D?
	if left and not cop.leftShoulderC0 then
		cop.leftShoulderC0 = left.C0
	end
	if on then
		shoulder.C0 = (cop.shoulderC0 :: CFrame) * CFrame.Angles(math.rad(90) + pitch, 0, 0)
		if left and cop.weapon ~= "Pistol" then
			left.C0 = (cop.leftShoulderC0 :: CFrame) * CFrame.Angles(math.rad(80) + pitch, 0, math.rad(35))
		elseif left then
			left.C0 = (cop.leftShoulderC0 :: CFrame) * CFrame.Angles(math.rad(70) + pitch, 0, math.rad(40))
		end
	else
		shoulder.C0 = cop.shoulderC0 :: CFrame
		if left and cop.leftShoulderC0 then
			left.C0 = cop.leftShoulderC0
		end
	end
	cop.aimPose = on
end

local function onDied(cop: Cop)
	cops[cop.model] = nil
	CollectionService:RemoveTag(cop.model, "Cop")
	setAimPose(cop, false, 0)
	Damage.ragdoll(cop.model)
	local pos = cop.root.Position
	-- they drop their cash and spare ammo
	Pickups.drop("Cash", pos, rng:NextInteger(P.CashDrop[1], P.CashDrop[2]))
	local def = Weapons.get(cop.weapon)
	if def then
		Pickups.drop("Ammo", pos, def.AmmoPack, cop.weapon)
	end
	task.delay(30, function()
		cop.model:Destroy()
	end)
end

-- Put a new officer in the world, after `target`
function Cops.spawn(
	target: Player,
	position: Vector3,
	options: { heavy: boolean?, weapon: string?, guard: Vector3? }?
): Cop?
	local o = options or {}
	local heavy = o.heavy == true
	local model = PoliceLook.officer(rng, heavy)
	if not model then
		return nil
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.MaxHealth = P.CopHealth
	humanoid.Health = P.CopHealth
	humanoid.WalkSpeed = 20
	if heavy then
		model:SetAttribute("Armor", 60)
	end
	local weapon = o.weapon or "Pistol"
	model:PivotTo(CFrame.new(position + Vector3.new(0, 3, 0)))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = "Pedestrian"
		end
	end
	model.Parent = folder
	WeaponModels.attachToHand(model, weapon)
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	CollectionService:AddTag(model, "Cop")

	local cop: Cop = {
		model = model,
		humanoid = humanoid,
		root = root,
		target = target,
		weapon = weapon,
		heavy = heavy,
		seeing = false,
		seenSince = 0,
		lastShot = 0,
		burst = 0,
		hostile = false,
		standDown = false,
		leaveAt = 0,
		born = os.clock(),
		guard = o.guard,
		path = {},
		pathIndex = 1,
		pathTime = 0,
		pathBusy = false,
		wander = nil,
		wanderTime = 0,
		aimPose = false,
		shoulderC0 = nil,
		leftShoulderC0 = nil,
		stunnedUntil = 0,
	}
	cops[model] = cop
	humanoid.Died:Connect(function()
		onDied(cop)
	end)
	return cop
end

-- The police were attacked by this player: every officer after them gets serious
function Cops.provoked(player: Player)
	for _, cop in cops do
		if cop.target == player then
			cop.hostile = true
		end
	end
end

function Cops.standDown(player: Player)
	for _, cop in cops do
		if cop.target == player and not cop.standDown then
			cop.standDown = true
			cop.leaveAt = os.clock() + rng:NextNumber(10, 18)
			setAimPose(cop, false, 0)
		end
	end
end

-- Hit by a car
function Cops.runOver(cop: Cop, velocity: Vector3, driver: Player?)
	if os.clock() < cop.stunnedUntil then
		return
	end
	cop.stunnedUntil = os.clock() + 2.5
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local _, killed =
		Damage.apply(cop.humanoid, math.max(0, (speed - 12) * 2.2), driver, { from = cop.root.Position - velocity })
	if not killed and cop.humanoid.Health > 0 then
		cop.humanoid.PlatformStand = true
		cop.root:ApplyImpulse((velocity * 0.6 + Vector3.new(0, 30, 0)) * cop.root.AssemblyMass)
		task.delay(2.2, function()
			if cop.humanoid.Health > 0 and cop.model.Parent then
				cop.humanoid.PlatformStand = false
				cop.root.AssemblyAngularVelocity = Vector3.zero
				local p = cop.root.Position
				cop.root.CFrame = CFrame.new(p + Vector3.new(0, 2, 0))
				cop.humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
			end
		end)
	else
		cop.root:ApplyImpulse((velocity * 0.6 + Vector3.new(0, 40, 0)) * cop.root.AssemblyMass)
	end
end

-- Pathfinding (around buildings) ------------------------------------------------------

local function computePath(cop: Cop, goal: Vector3)
	if cop.pathBusy then
		return
	end
	cop.pathBusy = true
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = 2,
			AgentHeight = 5.5,
			AgentCanJump = true,
			WaypointSpacing = 6,
		})
		local ok = pcall(function()
			path:ComputeAsync(cop.root.Position, goal)
		end)
		cop.path = {}
		cop.pathIndex = 1
		if ok and path.Status == Enum.PathStatus.Success then
			for _, wp in path:GetWaypoints() do
				table.insert(cop.path, wp.Position)
			end
			cop.pathIndex = math.min(2, #cop.path)
		end
		cop.pathTime = os.clock()
		cop.pathBusy = false
	end)
end

-- Walk towards a spot: straight there if nothing's in the way, otherwise
-- follow a path round
local function moveTowards(cop: Cop, goal: Vector3, now: number)
	local from = cop.root.Position
	if Cops.clearLine(from, goal + Vector3.new(0, 1.5, 0)) then
		cop.path = {}
		cop.humanoid:MoveTo(goal)
		return
	end
	if now - cop.pathTime > 2 or #cop.path == 0 then
		computePath(cop, goal)
	end
	local wp = cop.path[cop.pathIndex]
	if wp then
		if (Vector3.new(wp.X, 0, wp.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude < 3 then
			cop.pathIndex += 1
			wp = cop.path[cop.pathIndex]
		end
		if wp then
			if wp.Y > from.Y + 1 then
				cop.humanoid.Jump = true
			end
			cop.humanoid:MoveTo(wp)
			return
		end
	end
	cop.humanoid:MoveTo(goal)
end

-- Shooting -------------------------------------------------------------------------------

local function fire(cop: Cop, targetRoot: BasePart, targetChar: Model, now: number)
	local def = Weapons.get(cop.weapon)
	if not def then
		return
	end
	local held = cop.model:FindFirstChild("HeldWeapon")
	local handle = held and held:FindFirstChild("Handle") :: BasePart?
	local muzzle = handle and handle:FindFirstChild("Muzzle") :: Attachment?
	local origin = if muzzle then muzzle.WorldPosition else cop.root.Position + Vector3.new(0, 1.5, 0)

	-- harder to hit you when you're moving fast or far away
	local speed = targetRoot.AssemblyLinearVelocity.Magnitude
	local dist = (targetRoot.Position - origin).Magnitude
	local skill = P.Accuracy * (if cop.heavy then 1.15 else 1)
	local chance = skill * (1 - math.clamp(speed / 90, 0, 0.55)) * (1 - math.clamp((dist - 30) / 300, 0, 0.6))
	local aimAt = targetRoot.Position + Vector3.new(0, rng:NextNumber(-0.6, 1.4), 0)
	if rng:NextNumber() > chance then
		-- a miss: somewhere near you
		local miss = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.5, 1), rng:NextNumber(-1, 1))
		aimAt += miss.Unit * rng:NextNumber(2.5, 6)
	end
	local pellets = def.Pellets or 1
	local results = {}
	for _ = 1, pellets do
		local dir = Weapons.spread(
			aimAt - origin,
			if pellets > 1 then def.Spread[2] else 0.4,
			rng:NextNumber(),
			rng:NextNumber()
		)
		table.insert(results, Guns.bullet(origin, dir, def, cop.model, { cop.model, folder }))
	end
	Guns.showShot(cop.model, cop.weapon, origin, results, nil)
	Pedestrians.panic(origin, 70)
	local _ = targetChar
	cop.lastShot = now
end

-- One step of thinking for one officer
local function think(cop: Cop, now: number, arrestNear: { [Player]: boolean })
	local humanoid, root = cop.humanoid, cop.root
	if humanoid.Health <= 0 or now < cop.stunnedUntil then
		return
	end
	local target = cop.target

	-- off duty: walk away and vanish
	if cop.standDown or not target.Parent then
		if cop.aimPose then
			setAimPose(cop, false, 0)
		end
		humanoid.AutoRotate = true
		if not cop.wander or (root.Position - cop.wander).Magnitude < 4 then
			local a = rng:NextNumber(0, math.pi * 2)
			cop.wander = root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 80
		end
		humanoid.WalkSpeed = 10
		humanoid:MoveTo(cop.wander :: Vector3)
		-- vanish once nobody's close enough to watch (or after a good while)
		if now > cop.leaveAt then
			local nearest = math.huge
			for _, player in game:GetService("Players"):GetPlayers() do
				local c = player.Character
				local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r then
					nearest = math.min(nearest, (r.Position - root.Position).Magnitude)
				end
			end
			if nearest > 120 or now > cop.leaveAt + 30 then
				cops[cop.model] = nil
				cop.model:Destroy()
			end
		end
		return
	end

	local character, targetHum, targetRoot = targetParts(target)
	if not character or not targetHum or not targetRoot then
		humanoid:MoveTo(root.Position)
		return
	end
	local stars = Wanted.getLevel(target)
	local toTarget = targetRoot.Position - root.Position
	local dist = toTarget.Magnitude
	local def = Weapons.get(cop.weapon)
	local range = if def then math.min(def.Range * 0.5, 170) else 120

	local targetArmed = Weapons.isGun(target:GetAttribute("Equipped"))
	local inCar = targetHum.SeatPart ~= nil
	local arrestable = stars <= P.ArrestMaxStars and not cop.hostile and not target:GetAttribute("Arrested")
	local shootMode = (P.ShootOnSight[math.clamp(stars, 1, #P.ShootOnSight)] or cop.hostile or targetArmed)
		and not target:GetAttribute("Arrested")
	-- trying to arrest an unarmed person on foot: no shooting
	if arrestable and not targetArmed and not cop.hostile then
		shootMode = false
	end

	if cop.seeing then
		if cop.seenSince == 0 then
			cop.seenSince = now
		end
	else
		cop.seenSince = 0
	end

	-- shoot?
	if shootMode and cop.seeing and dist < range then
		local def2 = def :: any
		local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
		if flat.Magnitude > 0.1 then
			humanoid.AutoRotate = false
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
		local pitch = math.asin(math.clamp(toTarget.Unit.Y, -0.9, 0.9))
		setAimPose(cop, true, pitch)
		-- keep a sensible distance: close in if far, stand if close enough
		if dist > range * 0.55 then
			humanoid.WalkSpeed = 12
			humanoid:MoveTo(targetRoot.Position)
		else
			humanoid:MoveTo(root.Position)
		end
		local rate = def2.FireRate * (if def2.Auto then 0.45 else 0.5)
		local reaction = P.ReactionTime * (if cop.heavy then 0.7 else 1)
		if now - cop.seenSince > reaction and now - cop.lastShot > 1 / rate then
			-- automatic weapons fire short bursts with pauses
			if def2.Auto then
				cop.burst += 1
				if cop.burst > 4 then
					cop.burst = 0
					cop.lastShot = now + rng:NextNumber(0.6, 1.2)
					return
				end
			end
			fire(cop, targetRoot, character, now)
		end
		return
	end

	if cop.aimPose then
		setAimPose(cop, false, 0)
	end
	humanoid.AutoRotate = true

	-- roadblock officers hold their post
	if cop.guard and (cop.guard - targetRoot.Position).Magnitude > 120 then
		humanoid:MoveTo(cop.guard)
		return
	end

	-- chase / arrest
	local lastPos, unseen = Wanted.lastKnown(target)
	if cop.seeing or dist < 25 or not lastPos then
		humanoid.WalkSpeed = if dist < 8 then 14 else 22
		if dist > 3 then
			moveTowards(cop, targetRoot.Position, now)
		else
			humanoid:MoveTo(root.Position)
			local flat = Vector3.new(toTarget.X, 0, toTarget.Z)
			if flat.Magnitude > 0.1 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
			end
		end
		if arrestable and dist < 5 then
			arrestNear[target] = true
		end
		local _ = inCar
	else
		-- search where they were last seen
		humanoid.WalkSpeed = 16
		local goal = lastPos :: Vector3
		if (root.Position - goal).Magnitude < 10 or unseen > 6 then
			if not cop.wander or now > cop.wanderTime then
				cop.wanderTime = now + rng:NextNumber(3, 6)
				cop.wander = goal + Vector3.new(rng:NextNumber(-60, 60), 0, rng:NextNumber(-60, 60))
			end
			goal = cop.wander :: Vector3
		end
		moveTowards(cop, goal, now)
	end
end

-- Can this officer see their target right now?
local function look(cop: Cop): boolean
	local _, _, targetRoot = targetParts(cop.target)
	if not targetRoot or cop.humanoid.Health <= 0 then
		return false
	end
	local eye = cop.root.Position + Vector3.new(0, 2, 0)
	local d = (targetRoot.Position - eye).Magnitude
	if d < 22 then
		return true
	end
	if d > P.SightRange then
		return false
	end
	return Cops.clearLine(eye, targetRoot.Position + Vector3.new(0, 1.5, 0))
end

function Cops.start(city)
	folder = Instance.new("Folder")
	folder.Name = "Police"
	folder.Parent = city.Folder

	-- hurting an officer makes them all fight back
	Damage.onHurt(function(model, _humanoid, _amount, attacker, _killed)
		if model:GetAttribute("NpcKind") ~= "Cop" then
			return
		end
		if typeof(attacker) == "Instance" and (attacker :: Instance):IsA("Player") then
			Cops.provoked(attacker :: Player)
		end
	end)

	-- sight checks four times a second
	task.spawn(function()
		while true do
			task.wait(0.25)
			for _, cop in cops do
				local ok, sees = pcall(look, cop)
				cop.seeing = ok and sees == true and not cop.standDown
				if cop.seeing then
					local _, _, r = targetParts(cop.target)
					Wanted.spotted(cop.target, r and r.Position)
				end
			end
		end
	end)
end

-- Run every officer's brain. Returns who is within cuffing distance of an officer.
function Cops.step(now: number): { [Player]: boolean }
	local arrestNear: { [Player]: boolean } = {}
	for model, cop in cops do
		if not model.Parent then
			cops[model] = nil
			continue
		end
		if cop.root.Position.Y < -40 then
			model:Destroy()
			cops[model] = nil
			continue
		end
		local ok, err = pcall(think, cop, now, arrestNear)
		if not ok then
			warn("[Police] officer error: " .. tostring(err))
		end
	end
	return arrestNear
end

return Cops
