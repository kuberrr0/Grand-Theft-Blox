-- Life and death: health coming back slowly, body armor, dying (you wake
-- up at the hospital, minus a bill), and being arrested (you're let out
-- at the police station, minus a fine).
--
-- Roblox's own "health comes back by itself" script is switched off (see
-- src/character/Health.server.luau); this one only heals you up to half
-- (Config.Combat.RegenUpTo) and only after a few seconds without damage.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Loadout = require(script.Parent.Loadout)
local Damage = require(script.Parent.Damage)
local Places = require(script.Parent.Places)
local Wanted = require(script.Parent.Parent.Wanted)
local Seats = require(script.Parent.Parent.Seats)

local Health = {}

local C = Config.Combat
local lifeRemote: RemoteEvent

-- where each player wakes up next time: "Hospital" or nil (the plaza)
local wakeAt: { [Player]: string? } = {}
local arresting: { [Player]: boolean } = {}

local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return "$" .. out
end

-- A spot inside a building, facing the way out
local function roomSpot(kind: string, x: number, z: number, near: Vector3?): CFrame?
	local room = Places.nearest(kind, near)
	if not room then
		return nil
	end
	local zz = if z < 0 then -room.hz + -z else z
	local spot = room.cf * CFrame.new(x, 3.2, zz)
	return CFrame.lookAt(spot.Position, spot.Position + room.cf.LookVector)
end

local function shield(character: Model, seconds: number)
	local ff = Instance.new("ForceField")
	ff.Visible = false
	ff.Parent = character
	task.delay(seconds, function()
		ff:Destroy()
	end)
end

local function onCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	player:SetAttribute("Armor", 0)
	humanoid.BreakJointsOnDeath = false
	humanoid.Died:Connect(function()
		wakeAt[player] = "Hospital"
		Damage.ragdoll(character)
		-- the body flops over
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root:ApplyAngularImpulse(Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * root.AssemblyMass * 25)
		end
		lifeRemote:FireClient(player, "Died")
	end)

	local where = wakeAt[player]
	wakeAt[player] = nil
	if where == "Hospital" then
		local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
		local spot = roomSpot("Hospital", math.random(-6, 6), -14, root and root.Position)
		if root and spot then
			task.defer(function()
				character:PivotTo(spot)
			end)
		end
		shield(character, 4)
		local cash = Loadout.cash(player)
		local bill = math.min(math.floor(cash * C.HospitalBill), C.HospitalBillMax)
		if bill > 0 then
			Loadout.addCash(player, -bill)
		end
		task.delay(0.8, function()
			lifeRemote:FireClient(player, "Hospital", bill)
		end)
	end
end

-- Taken in by the police
function Health.arrest(player: Player)
	if arresting[player] then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not character or not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	arresting[player] = true
	player:SetAttribute("Arrested", true)
	if humanoid.SeatPart then
		Seats.eject(humanoid)
		task.wait(0.3)
	end
	humanoid:UnequipTools()
	local speed, jump = humanoid.WalkSpeed, humanoid.JumpPower
	humanoid.WalkSpeed = 0
	humanoid.JumpPower = 0
	humanoid.UseJumpPower = true
	lifeRemote:FireClient(player, "Arrested")
	-- hands up while the cuffs go on
	task.wait(3.5)

	local cash = Loadout.cash(player)
	local fine = math.min(math.floor(cash * C.ArrestFine), C.ArrestFineMax)
	if fine > 0 then
		Loadout.addCash(player, -fine)
	end
	if C.LoseWeaponsOnArrest then
		Loadout.strip(player)
	else
		Loadout.equip(player, "Fists")
	end
	Wanted.clear(player)
	if character.Parent and humanoid.Health > 0 then
		local spot = roomSpot("Police", math.random(-4, 4), -5, root.Position)
		if spot then
			character:PivotTo(spot)
		end
		humanoid.Health = humanoid.MaxHealth
		shield(character, 4)
	end
	humanoid.WalkSpeed = if speed > 0 then speed else 16
	humanoid.JumpPower = if jump > 0 then jump else 50
	player:SetAttribute("Arrested", false)
	arresting[player] = nil
	lifeRemote:FireClient(player, "Released", fine, C.LoseWeaponsOnArrest)
	Wanted.notify(player, "Fined " .. money(fine))
end

function Health.isArrested(player: Player): boolean
	return arresting[player] == true
end

-- Hospital reception: back to full health
function Health.heal(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = humanoid.MaxHealth
	end
end

function Health.start()
	Players.RespawnTime = C.RespawnTime
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	lifeRemote = Instance.new("RemoteEvent")
	lifeRemote.Name = "LifeEvent"
	lifeRemote.Parent = remotes

	local function added(player: Player)
		player:SetAttribute("Armor", 0)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		wakeAt[player] = nil
		arresting[player] = nil
	end)

	-- health slowly comes back after a quiet spell
	task.spawn(function()
		while true do
			local dt = task.wait(0.5)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local humanoid = character and character:FindFirstChildOfClass("Humanoid")
				if humanoid and humanoid.Health > 0 then
					local cap = humanoid.MaxHealth * C.RegenUpTo
					if humanoid.Health < cap and now - Damage.lastHurt(player) > C.RegenDelay then
						humanoid.Health = math.min(cap, humanoid.Health + C.RegenRate * dt)
					end
				end
			end
		end
	end)
end

return Health
