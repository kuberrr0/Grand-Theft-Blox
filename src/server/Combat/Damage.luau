-- Everything that hurts anyone goes through here: bullets, fists,
-- explosions, police fire. It knows about body armor, who hit whom (for
-- wanted stars and for "who gets the blame"), and makes bodies go limp.
--
-- Who is who:
--   * players: armor (the "Armor" attribute) soaks up damage first
--   * police officers: models with the attribute NpcKind = "Cop"
--   * people on the street: models named "Pedestrian"

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Wanted = require(script.Parent.Parent.Wanted)

local Damage = {}

export type Attacker = Player | Model | nil

local C = Config.Combat

-- who hit a model last (so whoever handles its death knows who did it)
local lastAttacker: { [Model]: { who: Attacker, at: number } } = setmetatable({}, { __mode = "k" }) :: any
-- last time each player was hurt (health only comes back after a pause)
local lastHurt: { [Player]: number } = {}
-- don't pile on assault heat every bullet
local assaultCooldown: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

local listeners: { (model: Model, humanoid: Humanoid, amount: number, attacker: Attacker, killed: boolean) -> () } = {}

local damagedRemote: RemoteEvent

function Damage.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	damagedRemote = Instance.new("RemoteEvent")
	damagedRemote.Name = "Damaged"
	damagedRemote.Parent = remotes
	Players.PlayerRemoving:Connect(function(player)
		lastHurt[player] = nil
	end)
end

-- Call fn whenever anyone (not a player) is hurt
function Damage.onHurt(
	fn: (
		model: Model,
		humanoid: Humanoid,
		amount: number,
		attacker: Attacker,
		killed: boolean
	) -> ()
)
	table.insert(listeners, fn)
end

function Damage.kindOf(model: Model): string
	if Players:GetPlayerFromCharacter(model) then
		return "Player"
	end
	local kind = model:GetAttribute("NpcKind")
	if kind then
		return kind
	end
	if model.Name == "Pedestrian" then
		return "Pedestrian"
	end
	return "Other"
end

function Damage.lastHurt(player: Player): number
	return lastHurt[player] or 0
end

function Damage.lastAttacker(model: Model): Attacker
	local rec = lastAttacker[model]
	if rec and os.clock() - rec.at < 20 then
		return rec.who
	end
	return nil
end

-- The character model and humanoid a part belongs to, if any
function Damage.humanoidFromPart(part: Instance?): (Model?, Humanoid?)
	local node = part
	for _ = 1, 6 do
		if not node then
			return nil, nil
		end
		local parent = node.Parent
		if node:IsA("Model") then
			local humanoid = node:FindFirstChildOfClass("Humanoid")
			if humanoid then
				return node, humanoid
			end
		end
		node = parent
	end
	return nil, nil
end

local function playerOf(attacker: Attacker): Player?
	if typeof(attacker) == "Instance" and (attacker :: Instance):IsA("Player") then
		return attacker :: Player
	end
	return nil
end

-- Make a body go limp: every joint becomes a loose ball joint
function Damage.ragdoll(model: Model)
	if model:GetAttribute("Ragdolled") then
		return
	end
	model:SetAttribute("Ragdolled", true)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
	end
	for _, joint in model:GetDescendants() do
		if joint:IsA("Motor6D") and joint.Part0 and joint.Part1 then
			local a0 = Instance.new("Attachment")
			a0.Name = "RagdollA"
			a0.CFrame = joint.C0
			a0.Parent = joint.Part0
			local a1 = Instance.new("Attachment")
			a1.Name = "RagdollB"
			a1.CFrame = joint.C1
			a1.Parent = joint.Part1
			local socket = Instance.new("BallSocketConstraint")
			socket.Attachment0 = a0
			socket.Attachment1 = a1
			socket.LimitsEnabled = true
			socket.UpperAngle = if joint.Name == "Neck" then 35 else 70
			socket.TwistLimitsEnabled = true
			socket.TwistLowerAngle = -40
			socket.TwistUpperAngle = 40
			socket.Parent = joint.Part0
			joint.Enabled = false
			-- limbs need to bump the ground or they sink through it
			if joint.Part1:IsA("BasePart") and joint.Part1.Name ~= "HumanoidRootPart" then
				joint.Part1.CanCollide = true
			end
		end
	end
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CanCollide = false
	end
end

local function crime(player: Player, model: Model, kind: string, killed: boolean)
	if kind == "Cop" then
		if killed then
			Wanted.addHeat(player, C.CopKillHeat, "Officer down!")
		elseif (assaultCooldown[model] or 0) < os.clock() then
			assaultCooldown[model] = os.clock() + 4
			Wanted.addHeat(player, C.CopAssaultHeat, "Assaulting an officer!")
		end
	elseif kind == "Pedestrian" or kind == "Player" then
		if killed then
			Wanted.addHeat(player, C.MurderHeat, "Murder!")
		elseif (assaultCooldown[model] or 0) < os.clock() then
			assaultCooldown[model] = os.clock() + 4
			Wanted.addHeat(player, C.AssaultHeat, "Assault!")
		end
	end
end

export type Options = {
	headshot: boolean?,
	from: Vector3?, -- where it came from (for the red arrow on the victim's screen)
	explosion: boolean?,
	weapon: string?,
}

-- Hurt someone. Returns how much got through and whether it killed them.
function Damage.apply(humanoid: Humanoid, amount: number, attacker: Attacker, options: Options?): (number, boolean)
	local o = options or {}
	if humanoid.Health <= 0 or amount <= 0 then
		return 0, false
	end
	local model = humanoid.Parent :: Model
	if not model then
		return 0, false
	end
	local victim = Players:GetPlayerFromCharacter(model)
	local by = playerOf(attacker)

	if victim then
		if by and by ~= victim and not C.PvP then
			return 0, false
		end
		if model:FindFirstChildOfClass("ForceField") then
			return 0, false
		end
		-- armor soaks it up first (a headshot partly goes around it)
		local armor = victim:GetAttribute("Armor") or 0
		if armor > 0 then
			local soak = if o.headshot then 0.5 else 1
			local absorbed = math.min(armor, amount * soak)
			victim:SetAttribute("Armor", math.floor(armor - absorbed + 0.5))
			amount -= absorbed
		end
		lastHurt[victim] = os.clock()
		if damagedRemote then
			damagedRemote:FireClient(victim, o.from, amount)
		end
	else
		-- officers can wear armor too (attribute on the model)
		local armor = model:GetAttribute("Armor") or 0
		if armor > 0 then
			local absorbed = math.min(armor, amount * (if o.headshot then 0.4 else 0.8))
			model:SetAttribute("Armor", armor - absorbed)
			amount -= absorbed
		end
	end

	lastAttacker[model] = { who = attacker, at = os.clock() }
	local before = humanoid.Health
	humanoid.Health = math.max(0, before - amount)
	local killed = before > 0 and humanoid.Health <= 0
	local dealt = before - humanoid.Health

	local kind = Damage.kindOf(model)
	if by and victim ~= by then
		crime(by, model, kind, killed)
	end
	if killed and kind ~= "Player" then
		Damage.ragdoll(model)
	end
	if not victim then
		for _, fn in listeners do
			task.spawn(fn, model, humanoid, dealt, attacker, killed)
		end
	end
	return dealt, killed
end

-- Hurt everyone near a point (explosions). Falls off towards the edge.
function Damage.blast(center: Vector3, radius: number, maxDamage: number, attacker: Attacker)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit: { [Humanoid]: boolean } = {}
	for _, part in workspace:GetPartBoundsInRadius(center, radius, params) do
		local model, humanoid = Damage.humanoidFromPart(part)
		if model and humanoid and not hit[humanoid] then
			hit[humanoid] = true
			local root = model:FindFirstChild("HumanoidRootPart") :: BasePart?
			local pos = if root then root.Position else part.Position
			local d = (pos - center).Magnitude
			local falloff = math.clamp(1 - d / radius, 0, 1)
			local amount = maxDamage * (0.25 + 0.75 * falloff)
			Damage.apply(humanoid, amount, attacker, { from = center, explosion = true })
			if root and humanoid.Health <= 0 then
				local push = (pos - center)
				push = if push.Magnitude > 0.1 then push.Unit else Vector3.yAxis
				root:ApplyImpulse((push * 60 + Vector3.new(0, 70, 0)) * root.AssemblyMass * falloff)
			end
		end
	end
end

return Damage
