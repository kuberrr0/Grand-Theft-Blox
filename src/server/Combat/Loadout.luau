-- What each player carries: their weapons, the ammo for each, which one
-- is in their hand, and their cash.
--
-- Your screen reads it from attributes on your player:
--   Cash      money
--   Loadout   a short text listing weapons and ammo (JSON)
--   Equipped  the weapon in your hand

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local WeaponModels = require(script.Parent.WeaponModels)

local Loadout = {}

export type State = {
	owned: { [string]: boolean },
	mag: { [string]: number },
	reserve: { [string]: number },
	equipped: string,
	cash: number,
}

local states: { [Player]: State } = {}

local function publish(player: Player)
	local s = states[player]
	if not s then
		return
	end
	local list = {}
	for _, id in Weapons.Order do
		if s.owned[id] then
			table.insert(list, { id = id, mag = s.mag[id] or 0, reserve = s.reserve[id] or 0 })
		end
	end
	player:SetAttribute("Loadout", HttpService:JSONEncode(list))
	player:SetAttribute("Equipped", s.equipped)
	player:SetAttribute("Cash", s.cash)
end
Loadout.publish = publish

function Loadout.get(player: Player): State?
	return states[player]
end

function Loadout.cash(player: Player): number
	local s = states[player]
	return if s then s.cash else 0
end

function Loadout.addCash(player: Player, amount: number)
	local s = states[player]
	if s then
		s.cash = math.max(0, math.floor(s.cash + amount))
		publish(player)
	end
end

-- Take money if they have enough. Returns true if paid.
function Loadout.spend(player: Player, amount: number): boolean
	local s = states[player]
	if not s or s.cash < amount then
		return false
	end
	s.cash -= amount
	publish(player)
	return true
end

-- Make sure the Tool for a weapon is in their backpack (or hand)
local function ensureTool(player: Player, id: string)
	if id == "Fists" then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	local character = player.Character
	if not backpack then
		return
	end
	if backpack:FindFirstChild(id) or (character and character:FindFirstChild(id)) then
		return
	end
	WeaponModels.tool(id).Parent = backpack
end

-- Give a weapon (and some ammo). Returns false if they can't carry more.
function Loadout.give(player: Player, id: string, ammo: number?): boolean
	local s = states[player]
	local def = Weapons.get(id)
	if not s or not def then
		return false
	end
	local fresh = not s.owned[id]
	s.owned[id] = true
	if def.Class ~= "melee" then
		local add = ammo or def.AmmoPack or 0
		if def.Class == "throwable" then
			-- grenades: all in the "magazine"
			local total = (s.mag[id] or 0) + add
			s.mag[id] = math.min(total, def.Reserve)
			s.reserve[id] = 0
		else
			if fresh then
				local into = math.min(def.Mag, add)
				s.mag[id] = into
				add -= into
			end
			s.reserve[id] = math.min(def.Reserve, (s.reserve[id] or 0) + add)
		end
	end
	ensureTool(player, id)
	publish(player)
	return true
end

-- Spare ammo for a weapon they own. Returns how much fitted.
function Loadout.addAmmo(player: Player, id: string, amount: number): number
	local s = states[player]
	local def = Weapons.get(id)
	if not s or not def or not s.owned[id] or def.Class == "melee" then
		return 0
	end
	if def.Class == "throwable" then
		local before = s.mag[id] or 0
		s.mag[id] = math.min(def.Reserve, before + amount)
		publish(player)
		return s.mag[id] - before
	end
	local before = s.reserve[id] or 0
	s.reserve[id] = math.min(def.Reserve, before + amount)
	publish(player)
	return s.reserve[id] - before
end

function Loadout.isFull(player: Player, id: string): boolean
	local s = states[player]
	local def = Weapons.get(id)
	if not s or not def or def.Class == "melee" then
		return true
	end
	if def.Class == "throwable" then
		return (s.mag[id] or 0) >= def.Reserve
	end
	return (s.reserve[id] or 0) >= def.Reserve
end

-- Put a weapon in their hand ("Fists" = empty hands)
function Loadout.equip(player: Player, id: string)
	local s = states[player]
	if not s or not s.owned[id] then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	s.equipped = id
	humanoid:UnequipTools()
	if id ~= "Fists" then
		ensureTool(player, id)
		local backpack = player:FindFirstChildOfClass("Backpack")
		local tool = backpack and backpack:FindFirstChild(id)
		if tool and tool:IsA("Tool") then
			humanoid:EquipTool(tool)
		end
	end
	publish(player)
end

-- Remove every weapon but fists (arrests)
function Loadout.strip(player: Player)
	local s = states[player]
	if not s then
		return
	end
	for id in s.owned do
		if id ~= "Fists" then
			s.owned[id] = nil
			s.mag[id] = nil
			s.reserve[id] = nil
		end
	end
	s.equipped = "Fists"
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools()
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		backpack:ClearAllChildren()
	end
	publish(player)
end

-- Used by the guns: take one round from the magazine
function Loadout.useRound(player: Player, id: string, count: number?): boolean
	local s = states[player]
	if not s then
		return false
	end
	local n = count or 1
	local have = s.mag[id] or 0
	if have < n then
		return false
	end
	s.mag[id] = have - n
	publish(player)
	return true
end

function Loadout.reload(player: Player, id: string): boolean
	local s = states[player]
	local def = Weapons.get(id)
	if not s or not def or not s.owned[id] or not Weapons.isGun(id) then
		return false
	end
	local need = def.Mag - (s.mag[id] or 0)
	local spare = s.reserve[id] or 0
	if need <= 0 or spare <= 0 then
		return false
	end
	local take = math.min(need, spare)
	s.mag[id] = (s.mag[id] or 0) + take
	s.reserve[id] = spare - take
	publish(player)
	return true
end

local function onCharacter(player: Player, character: Model)
	local s = states[player]
	if not s then
		return
	end
	-- the backpack starts empty after every respawn: put the weapons back
	local backpack = player:WaitForChild("Backpack", 10)
	if not backpack or character ~= player.Character then
		return
	end
	for id in s.owned do
		ensureTool(player, id)
	end
	s.equipped = "Fists"
	publish(player)
end

function Loadout.start()
	local function added(player: Player)
		states[player] = {
			owned = { Fists = true },
			mag = {},
			reserve = {},
			equipped = "Fists",
			cash = Config.Combat.StartingCash,
		}
		publish(player)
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
		states[player] = nil
	end)
end

return Loadout
