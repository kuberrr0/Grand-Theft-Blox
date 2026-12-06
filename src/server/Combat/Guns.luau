-- The server side of fighting: switching weapons, shooting, reloading,
-- swinging a bat and throwing grenades.
--
-- Your screen does the aiming and tells the server "I fired this way".
-- The server checks it makes sense (you have the gun, the ammo, you're not
-- firing faster than the gun can, the shot starts near you), then works
-- out what the bullet hit and hands out the damage. Everyone else's
-- screen is told to draw the tracer and play the bang.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Loadout = require(script.Parent.Loadout)
local Damage = require(script.Parent.Damage)
local VehicleDamage = require(script.Parent.VehicleDamage)
local Wanted = require(script.Parent.Parent.Wanted)
local Pedestrians = require(script.Parent.Parent.Pedestrians)
local Places = require(script.Parent.Places)

local Guns = {}

local weaponRemote: RemoteEvent
local fxRemote: RemoteEvent
local hitRemote: RemoteEvent

local lastShot: { [Player]: number } = {}
local reloadingUntil: { [Player]: number } = {}
local lastShotsHeat: { [Player]: number } = {}
local rangeZones: { BasePart } = {}
local fxFolder: Folder

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function isInRange(pos: Vector3): boolean
	for _, zone in rangeZones do
		local p = zone.CFrame:PointToObjectSpace(pos)
		local h = zone.Size / 2
		if math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y + 2 and math.abs(p.Z) <= h.Z then
			return true
		end
	end
	return false
end
Guns.isInRange = isInRange

-- Was anyone close enough to see or hear it?
local function witnessed(pos: Vector3, shooter: Player): boolean
	local range = Config.Combat.WitnessRange
	for _, data in Pedestrians.all() do
		if data.humanoid.Health > 0 and (data.root.Position - pos).Magnitude < range then
			return true
		end
	end
	for _, cop in CollectionService:GetTagged("Cop") do
		local root = cop:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - pos).Magnitude < range * 1.5 then
			return true
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= shooter then
			local c = other.Character
			local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
			if r and (r.Position - pos).Magnitude < range then
				return true
			end
		end
	end
	return false
end

-- Somebody fired a gun here: people panic, and it may be a crime
function Guns.noise(pos: Vector3, shooter: Player?)
	if isInRange(pos) then
		return
	end
	Pedestrians.panic(pos, 90)
	if shooter then
		local now = os.clock()
		if (lastShotsHeat[shooter] or 0) < now and witnessed(pos, shooter) then
			lastShotsHeat[shooter] = now + 2.5
			Wanted.addHeat(shooter, Config.Combat.ShotsFiredHeat, "Shots fired!")
		end
	end
end

local function characterOf(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return nil, nil, nil
	end
	return character, humanoid, root
end

local function vehicleOf(part: Instance): Model?
	local node: Instance? = part
	for _ = 1, 5 do
		if not node then
			return nil
		end
		if node:IsA("Model") and node:GetAttribute("IsVehicle") then
			return node
		end
		node = node.Parent
	end
	return nil
end

export type ShotResult = { point: Vector3, kind: string, hitHumanoid: boolean, killed: boolean, headshot: boolean }

-- Fire one bullet. Used by players and by the police.
-- ignore: things the bullet passes through (the shooter)
function Guns.bullet(
	origin: Vector3,
	direction: Vector3,
	def,
	attacker: Player | Model | nil,
	ignore: { Instance }
): ShotResult
	local exclude = table.clone(ignore)
	table.insert(exclude, fxFolder)
	rayParams.FilterDescendantsInstances = exclude
	local result = Workspace:Raycast(origin, direction.Unit * def.Range, rayParams)
	if not result then
		return {
			point = origin + direction.Unit * def.Range,
			kind = "none",
			hitHumanoid = false,
			killed = false,
			headshot = false,
		}
	end
	local part = result.Instance
	local model, humanoid = Damage.humanoidFromPart(part)
	if model and humanoid then
		local headshot = part.Name == "Head"
		local amount = def.Damage * (if headshot then (def.Headshot or 1.5) else 1)
		-- shotgun pellets lose power with distance
		if def.Pellets then
			amount *= math.clamp(1.15 - result.Distance / def.Range, 0.25, 1)
		end
		if typeof(attacker) == "Instance" and (attacker :: Instance):IsA("Model") then
			amount *= Config.Police.DamageScale or 1
		end
		local dealt, killed =
			Damage.apply(humanoid, amount, attacker, { headshot = headshot, from = origin, weapon = def.Name })
		-- a shove where they were hit
		if killed and part:IsA("BasePart") then
			task.defer(function()
				if part.Parent then
					part:ApplyImpulse(direction.Unit * part.AssemblyMass * 40)
				end
			end)
		end
		return {
			point = result.Position,
			kind = "flesh",
			hitHumanoid = dealt > 0 or killed,
			killed = killed,
			headshot = headshot,
		}
	end
	local vehicle = vehicleOf(part)
	if vehicle then
		VehicleDamage.hit(vehicle, def.Damage * (def.Pellets and 0.6 or 1), attacker)
		return { point = result.Position, kind = "metal", hitHumanoid = false, killed = false, headshot = false }
	end
	-- loose things get knocked about
	if part:IsA("BasePart") and not part.Anchored and part.AssemblyMass < 60 then
		part:ApplyImpulse(direction.Unit * math.min(part.AssemblyMass, 20) * 25)
	end
	local kind = if part.Material == Enum.Material.Glass then "glass" else "wall"
	return { point = result.Position, kind = kind, hitHumanoid = false, killed = false, headshot = false }
end

-- Tell everyone's screen to show a shot
function Guns.showShot(shooter: Model?, weaponId: string, origin: Vector3, results: { ShotResult }, except: Player?)
	local points = {}
	local kinds = {}
	for _, r in results do
		table.insert(points, r.point)
		table.insert(kinds, r.kind)
	end
	for _, player in Players:GetPlayers() do
		if player ~= except then
			fxRemote:FireClient(player, "Shot", shooter, weaponId, origin, points, kinds)
		end
	end
end

local function onFire(player: Player, id: string, origin: Vector3, dirs: { Vector3 })
	local character, _, root = characterOf(player)
	local def = Weapons.get(id)
	local s = Loadout.get(player)
	if not character or not root or not def or not s or not s.owned[id] or not Weapons.isGun(id) then
		return
	end
	if typeof(origin) ~= "Vector3" or type(dirs) ~= "table" then
		return
	end
	local now = os.clock()
	if now < (reloadingUntil[player] or 0) then
		return
	end
	-- not faster than the gun allows (a little slack for lag)
	if now - (lastShot[player] or 0) < (1 / def.FireRate) * 0.7 then
		return
	end
	if (origin - root.Position).Magnitude > 14 then
		origin = root.Position + Vector3.new(0, 1.5, 0)
	end
	if not Loadout.useRound(player, id) then
		return
	end
	lastShot[player] = now

	local pellets = def.Pellets or 1
	local results = {}
	-- shooting out of a car window: don't hit your own car
	local ignore: { Instance } = { character }
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if seat and seat.Parent then
		table.insert(ignore, seat.Parent)
	end
	local anyHit, anyKill, anyHead = false, false, false
	for i = 1, math.min(#dirs, pellets) do
		local dir = dirs[i]
		if typeof(dir) == "Vector3" and dir.Magnitude > 0.01 then
			local r = Guns.bullet(origin, dir, def, player, ignore)
			table.insert(results, r)
			anyHit = anyHit or r.hitHumanoid
			anyKill = anyKill or r.killed
			anyHead = anyHead or (r.headshot and r.hitHumanoid)
		end
	end
	Guns.showShot(character, id, origin, results, player)
	if anyHit then
		hitRemote:FireClient(player, anyKill, anyHead)
	end
	Guns.noise(origin, player)
end

local function onReload(player: Player, id: string)
	local def = Weapons.get(id)
	if not def or not Weapons.isGun(id) then
		return
	end
	if Loadout.reload(player, id) then
		reloadingUntil[player] = os.clock() + def.Reload * 0.85
		local character = player.Character
		for _, other in Players:GetPlayers() do
			if other ~= player then
				fxRemote:FireClient(other, "Reload", character, id)
			end
		end
	end
end

-- Fists, bat, knife: hit whoever is in front of you
local function onMelee(player: Player, id: string, look: Vector3)
	local character, humanoid, root = characterOf(player)
	local def = Weapons.get(id)
	local s = Loadout.get(player)
	if not character or not humanoid or not root or not def or def.Class ~= "melee" or not s or not s.owned[id] then
		return
	end
	if humanoid.SeatPart then
		return
	end
	local now = os.clock()
	if now - (lastShot[player] or 0) < (1 / def.FireRate) * 0.7 then
		return
	end
	lastShot[player] = now
	local forward = if typeof(look) == "Vector3" and look.Magnitude > 0.1
		then Vector3.new(look.X, 0, look.Z).Unit
		else root.CFrame.LookVector
	local center = root.Position + forward * (def.Range * 0.55)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local struck: { [Humanoid]: boolean } = {}
	local hitSomeone, killedSomeone = false, false
	for _, part in Workspace:GetPartBoundsInRadius(center, def.Range * 0.6 + 1, params) do
		local model, target = Damage.humanoidFromPart(part)
		if model and target and not struck[target] and target.Health > 0 then
			struck[target] = true
			local troot = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			if troot then
				local to = troot.Position - root.Position
				local flat = Vector3.new(to.X, 0, to.Z)
				if flat.Magnitude > 0.1 and flat.Unit:Dot(forward) < 0.25 then
					continue
				end
			end
			local _, killed = Damage.apply(target, def.Damage, player, { from = root.Position, weapon = def.Name })
			hitSomeone = true
			killedSomeone = killedSomeone or killed
			if troot then
				-- a good hit with a bat knocks people over
				local ped = Pedestrians.getFromPart(troot)
				if ped and def.Knockback >= 30 and target.Health > 0 then
					Pedestrians.knockDown(ped, forward * def.Knockback)
				else
					troot:ApplyImpulse(
						(forward * def.Knockback + Vector3.new(0, def.Knockback * 0.3, 0)) * troot.AssemblyMass
					)
				end
			end
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			fxRemote:FireClient(other, "Swing", character, id)
		end
	end
	if hitSomeone then
		hitRemote:FireClient(player, killedSomeone, false)
		Pedestrians.panic(root.Position, 40)
	end
end

-- Grenades -------------------------------------------------------------------------------

function Guns.explode(position: Vector3, radius: number, damage: number, attacker: Player | Model | nil)
	local blast = Instance.new("Explosion")
	blast.Position = position
	blast.BlastRadius = radius
	blast.BlastPressure = 220000
	blast.DestroyJointRadiusPercent = 0 -- we do the damage ourselves
	blast.ExplosionType = Enum.ExplosionType.NoCraters
	blast.Parent = Workspace
	Damage.blast(position, radius, damage, attacker)
	VehicleDamage.blast(position, radius, damage * 1.6, attacker)
	fxRemote:FireAllClients("Boom", position, radius)
	Pedestrians.panic(position, 160)
	local player = if typeof(attacker) == "Instance" and (attacker :: Instance):IsA("Player")
		then attacker :: Player
		else nil
	if player and not isInRange(position) then
		Wanted.addHeat(player, Config.Combat.ShotsFiredHeat * 3, "Explosion!")
	end
end

local function onThrow(player: Player, id: string, velocity: Vector3)
	local character, humanoid, root = characterOf(player)
	local def = Weapons.get(id)
	local s = Loadout.get(player)
	if not character or not humanoid or not root or not def or def.Class ~= "throwable" or not s or not s.owned[id] then
		return
	end
	local now = os.clock()
	if now - (lastShot[player] or 0) < 0.8 then
		return
	end
	if typeof(velocity) ~= "Vector3" then
		return
	end
	if not Loadout.useRound(player, id) then
		return
	end
	lastShot[player] = now
	if velocity.Magnitude > def.ThrowSpeed * 1.2 then
		velocity = velocity.Unit * def.ThrowSpeed
	end
	local grenade = Instance.new("Part")
	grenade.Name = "Grenade"
	grenade.Shape = Enum.PartType.Ball
	grenade.Size = Vector3.new(0.8, 0.8, 0.8)
	grenade.Color = Color3.fromRGB(78, 86, 58)
	grenade.Material = Enum.Material.Metal
	grenade.CustomPhysicalProperties = PhysicalProperties.new(2, 0.6, 0.35, 1, 1)
	grenade.CFrame = CFrame.new(root.Position + Vector3.new(0, 2, 0) + Vector3.new(velocity.X, 0, velocity.Z).Unit * 2)
	grenade.CanQuery = false
	grenade.CollisionGroup = "Default"
	local blink = Instance.new("PointLight")
	blink.Color = Color3.fromRGB(255, 60, 40)
	blink.Range = 6
	blink.Brightness = 3
	blink.Parent = grenade
	grenade.Parent = fxFolder
	grenade:SetNetworkOwner(nil)
	grenade.AssemblyLinearVelocity = velocity + root.AssemblyLinearVelocity * 0.5
	grenade.AssemblyAngularVelocity = Vector3.new(8, 3, 5)
	-- keep the pin out (current owner) and let it fall where it may
	for _, other in Players:GetPlayers() do
		if other ~= player then
			fxRemote:FireClient(other, "Swing", character, id)
		end
	end
	task.delay(def.Fuse, function()
		if grenade.Parent then
			local pos = grenade.Position
			grenade:Destroy()
			Guns.explode(pos, def.Radius, def.Damage, player)
		end
	end)
	Debris:AddItem(grenade, def.Fuse + 1)
end

function Guns.start(_city)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	weaponRemote = Instance.new("RemoteEvent")
	weaponRemote.Name = "Weapon"
	weaponRemote.Parent = remotes
	fxRemote = Instance.new("RemoteEvent")
	fxRemote.Name = "CombatFx"
	fxRemote.Parent = remotes
	hitRemote = Instance.new("RemoteEvent")
	hitRemote.Name = "HitConfirm"
	hitRemote.Parent = remotes

	fxFolder = Instance.new("Folder")
	fxFolder.Name = "CombatFx"
	fxFolder.Parent = Workspace

	-- the shooting range in the gun store: firing there is no crime
	Places.onRoom("GunShop", function(room)
		local zone = room.model:FindFirstChild("Zone") :: BasePart?
		if zone and not table.find(rangeZones, zone) then
			table.insert(rangeZones, zone)
		end
	end)

	weaponRemote.OnServerEvent:Connect(function(player, action, a, b, c)
		local ok, err = pcall(function()
			if action == "Fire" then
				onFire(player, a, b, c)
			elseif action == "Equip" then
				if type(a) == "string" then
					Loadout.equip(player, a)
				end
			elseif action == "Reload" then
				if type(a) == "string" then
					onReload(player, a)
				end
			elseif action == "Melee" then
				if type(a) == "string" then
					onMelee(player, a, b)
				end
			elseif action == "Throw" then
				if type(a) == "string" then
					onThrow(player, a, b)
				end
			end
		end)
		if not ok then
			warn("[Guns] " .. tostring(err))
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastShot[player] = nil
		reloadingUntil[player] = nil
		lastShotsHeat[player] = nil
	end)
end

function Guns.fxFolder(): Folder
	return fxFolder
end

return Guns
