-- What each player carries: their weapons, the ammo for each, which one
-- is in their hand, their cash, and the money they keep in the bank.
-- All of it is saved between visits (Economy/Progress).
--
-- Your screen reads it from attributes on your player:
--   Cash      money in your pocket (the hospital and the police take from this)
--   Bank      money in the bank (safe; buying things uses it once cash runs out)
--   Loadout   a short text listing weapons and ammo (JSON)
--   Equipped  the weapon in your hand

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared:WaitForChild("Weapons"))
local WeaponModels = require(script.Parent.WeaponModels)
local Progress = require(script.Parent.Parent.Economy.Progress)

local Loadout = {}

export type State = {
	owned: { [string]: boolean },
	mag: { [string]: number },
	reserve: { [string]: number },
	equipped: string,
	cash: number,
	bank: number,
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
	player:SetAttribute("Bank", s.bank)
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

function Loadout.bank(player: Player): number
	local s = states[player]
	return if s then s.bank else 0
end

-- Cash plus the bank: what they can afford
function Loadout.wealth(player: Player): number
	local s = states[player]
	return if s then s.cash + s.bank else 0
end

-- Take money if they have enough: cash first, then the rest by card from
-- the bank. Returns true if paid.
function Loadout.spend(player: Player, amount: number): boolean
	local s = states[player]
	amount = math.max(0, math.floor(amount))
	if not s or s.cash + s.bank < amount then
		return false
	end
	local fromCash = math.min(s.cash, amount)
	s.cash -= fromCash
	s.bank -= amount - fromCash
	publish(player)
	return true
end

-- Move money between your pocket and the bank. A positive amount pays in,
-- a negative one takes out. Returns how much actually moved.
function Loadout.transfer(player: Player, amount: number): number
	local s = states[player]
	if not s then
		return 0
	end
	amount = math.floor(amount)
	if amount > 0 then
		amount = math.min(amount, s.cash)
	else
		amount = -math.min(-amount, s.bank)
	end
	s.cash -= amount
	s.bank += amount
	publish(player)
	return amount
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
		-- what they had last time (waits for their save to load)
		local saved = Progress.load(player)
		if not player.Parent then
			return
		end
		local s: State = {
			owned = { Fists = true },
			mag = {},
			reserve = {},
			equipped = "Fists",
			cash = saved.cash,
			bank = saved.bank,
		}
		for id, w in saved.weapons do
			local def = Weapons.get(id)
			if def then
				s.owned[id] = true
				if def.Class ~= "melee" then
					local most = if def.Class == "throwable" then def.Reserve else def.Mag
					s.mag[id] = math.clamp(math.floor(w.mag), 0, most)
					s.reserve[id] = math.clamp(math.floor(w.reserve), 0, def.Reserve)
				end
			end
		end
		states[player] = s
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
		task.spawn(added, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		-- copy everything into the save before it's gone
		Progress.collect(player)
		states[player] = nil
	end)

	-- what goes in the save
	Progress.onCollect(function(player, data)
		local s = states[player]
		if not s then
			return
		end
		data.cash = s.cash
		data.bank = s.bank
		local weapons = {}
		for id in s.owned do
			if id ~= "Fists" then
				weapons[id] = { mag = s.mag[id] or 0, reserve = s.reserve[id] or 0 }
			end
		end
		data.weapons = weapons
	end)
end

return Loadout
