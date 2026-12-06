-- Buying things: the gun store counter (weapons, ammo, body armor) and
-- the hospital front desk (get patched up).
--
-- Walk up to the gun store counter and press E: the shop menu opens on
-- your screen. Buying asks the server, which checks you're still at the
-- counter and can afford it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared:WaitForChild("Weapons"))
local Loadout = require(script.Parent.Loadout)
local Places = require(script.Parent.Places)
local Health = require(script.Parent.Health)
local Wanted = require(script.Parent.Parent.Wanted)

local Shops = {}

local counters: { BasePart } = {}

local function promptPart(parent: Instance, cf: CFrame, name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function nearCounter(player: Player): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	for _, counter in counters do
		if (counter.Position - root.Position).Magnitude < 24 then
			return true
		end
	end
	return false
end

local function buy(player: Player, what: string, id: string?): (boolean, string)
	if not nearCounter(player) then
		return false, "Walk up to the counter first"
	end
	if what == "Armor" then
		local armor = player:GetAttribute("Armor") or 0
		if armor >= 100 then
			return false, "You're already wearing full armor"
		end
		if not Loadout.spend(player, Weapons.ArmorPrice) then
			return false, "Not enough cash"
		end
		player:SetAttribute("Armor", 100)
		return true, "Body armor on"
	end
	local def = Weapons.get(id)
	local s = Loadout.get(player)
	if not def or not s or def.Price <= 0 then
		return false, "Not for sale"
	end
	if what == "Weapon" then
		if s.owned[id :: string] and def.Class ~= "throwable" then
			return false, "You already have one"
		end
		if def.Class == "throwable" and Loadout.isFull(player, id :: string) then
			return false, "You can't carry any more"
		end
		if not Loadout.spend(player, def.Price) then
			return false, "Not enough cash"
		end
		Loadout.give(player, id :: string)
		Loadout.equip(player, id :: string)
		return true, def.Name .. " bought"
	elseif what == "Ammo" then
		if not s.owned[id :: string] or def.Class == "melee" then
			return false, "Buy the weapon first"
		end
		if Loadout.isFull(player, id :: string) then
			return false, "Ammo is full"
		end
		if not Loadout.spend(player, def.AmmoPrice) then
			return false, "Not enough cash"
		end
		Loadout.addAmmo(player, id :: string, def.AmmoPack)
		return true, "+" .. def.AmmoPack .. " rounds"
	end
	return false, "?"
end

function Shops.start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local shopRemote = Instance.new("RemoteFunction")
	shopRemote.Name = "Shop"
	shopRemote.Parent = remotes
	shopRemote.OnServerInvoke = function(player, what, id)
		if type(what) ~= "string" or (id ~= nil and type(id) ~= "string") then
			return false, "?"
		end
		local ok, a, b = pcall(buy, player, what, id)
		if not ok then
			warn("[Shops] " .. tostring(a))
			return false, "Something went wrong"
		end
		return a, b
	end

	-- the gun store counter (in the city and in the towns out on the island)
	Places.onRoom("GunShop", function(room)
		local part = promptPart(room.model, room.cf * CFrame.new(-3, 3.2, -7.4), "ShopCounter")
		table.insert(counters, part)
		part.Destroying:Connect(function()
			local i = table.find(counters, part)
			if i then
				table.remove(counters, i)
			end
		end)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Browse guns"
		prompt.ObjectText = room.name
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("Shop", "Guns")
		prompt.Parent = part
	end)

	-- the hospital front desk
	Places.onRoom("Hospital", function(room)
		local part = promptPart(room.model, room.cf * CFrame.new(0, 3.2, -4.6), "FrontDesk")
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Get treated ($" .. Weapons.HealPrice .. ")"
		prompt.ObjectText = "Front desk"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0.6
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
		prompt.Triggered:Connect(function(player)
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if not humanoid or humanoid.Health <= 0 then
				return
			end
			if humanoid.Health >= humanoid.MaxHealth - 0.5 then
				Wanted.notify(player, "You're in perfect health")
				return
			end
			if Loadout.spend(player, Weapons.HealPrice) then
				Health.heal(player)
				Wanted.notify(player, "Patched up")
			else
				Wanted.notify(player, "Not enough cash")
			end
		end)
	end)
end

return Shops
