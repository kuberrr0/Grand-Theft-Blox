-- Things lying around to pick up by walking over them: weapons in the
-- parks, body armor in the car parks, first aid kits on street corners,
-- and whatever people drop when they go down (cash, a cop's ammo).
-- Pickups in fixed places come back a while after you take them.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Grid = require(Shared:WaitForChild("CityGrid"))
local Loadout = require(script.Parent.Loadout)
local WeaponModels = require(script.Parent.WeaponModels)

local Pickups = {}

type Pickup = {
	kind: string, -- "Weapon", "Health", "Armor", "Cash", "Ammo"
	id: string?, -- weapon id
	amount: number,
	pos: Vector3,
	model: Model?,
	respawn: number?, -- seconds until it comes back (nil = one-off drop)
	expires: number?,
}

local pickups: { Pickup } = {}
local folder: Folder
local toastRemote: RemoteEvent
local rng = Random.new(Config.City.Seed + 9)

local rgb = Color3.fromRGB
local COLORS = {
	Weapon = rgb(255, 200, 60),
	Ammo = rgb(255, 170, 60),
	Health = rgb(90, 230, 120),
	Armor = rgb(80, 160, 255),
	Cash = rgb(110, 230, 110),
}

local function part(model: Model, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

local function buildLook(p: Pickup): Model
	local model = Instance.new("Model")
	model.Name = "Pickup"
	local base = CFrame.new(p.pos)
	local color = COLORS[p.kind] or Color3.new(1, 1, 1)
	-- a glowing ring on the ground
	local ring = part(
		model,
		Vector3.new(0.12, 4.2, 4.2),
		base * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.45
	ring.Name = "Ring"
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 10
	light.Brightness = 1.2
	light.Parent = ring

	-- the thing itself, floating
	local item = Instance.new("Model")
	item.Name = "Item"
	item.Parent = model
	local at = base * CFrame.new(0, 2.6, 0)
	if p.kind == "Weapon" or p.kind == "Ammo" then
		if p.kind == "Ammo" then
			part(item, Vector3.new(1.2, 0.9, 0.8), at, rgb(80, 86, 58), Enum.Material.Metal)
			part(item, Vector3.new(1.22, 0.2, 0.82), at * CFrame.new(0, 0.2, 0), rgb(220, 180, 60), Enum.Material.Metal)
		else
			local look = WeaponModels.model(p.id or "Pistol")
			look:PivotTo(at * CFrame.Angles(0, 0, math.rad(if p.id == "Bat" then 70 else 0)))
			for _, d in look:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.Parent = item
				end
			end
			look:Destroy()
		end
	elseif p.kind == "Health" then
		part(item, Vector3.new(1.6, 1.2, 1), at, Color3.new(1, 1, 1))
		part(item, Vector3.new(0.9, 0.25, 1.04), at, rgb(220, 40, 40))
		part(item, Vector3.new(0.25, 0.9, 1.04), at, rgb(220, 40, 40))
	elseif p.kind == "Armor" then
		part(item, Vector3.new(1.8, 2, 0.6), at, rgb(40, 60, 100), Enum.Material.Fabric)
		part(item, Vector3.new(1.2, 0.35, 0.64), at * CFrame.new(0, 0.3, 0), rgb(220, 220, 225))
	elseif p.kind == "Cash" then
		for i = 0, 2 do
			part(
				item,
				Vector3.new(1.3, 0.22, 0.65),
				at * CFrame.new(0, -0.3 + i * 0.24, 0) * CFrame.Angles(0, i * 0.4, 0),
				rgb(90, 170, 90)
			)
		end
		part(item, Vector3.new(0.3, 0.75, 0.68), at * CFrame.new(0, -0.05, 0), rgb(240, 230, 200))
	end
	model:SetAttribute("Kind", p.kind)
	CollectionService:AddTag(model, "Pickup")
	model.Parent = folder
	return model
end

local function describe(p: Pickup): string
	if p.kind == "Weapon" then
		local def = Weapons.get(p.id)
		return if def then def.Name else "Weapon"
	elseif p.kind == "Ammo" then
		local def = Weapons.get(p.id)
		return "+" .. p.amount .. " " .. (if def then def.Name else "") .. " ammo"
	elseif p.kind == "Health" then
		return "+" .. p.amount .. " health"
	elseif p.kind == "Armor" then
		return "+" .. p.amount .. " armor"
	else
		return "+$" .. p.amount
	end
end

-- Try to hand a pickup to a player. Returns true if they took it.
local function collect(player: Player, p: Pickup): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false
	end
	if p.kind == "Weapon" then
		local s = Loadout.get(player)
		local def = Weapons.get(p.id)
		if not s or not def then
			return false
		end
		if s.owned[p.id :: string] then
			if def.Class == "melee" or Loadout.isFull(player, p.id :: string) then
				return false
			end
			Loadout.addAmmo(player, p.id :: string, def.AmmoPack or 0)
		else
			Loadout.give(player, p.id :: string, def.AmmoPack)
		end
	elseif p.kind == "Ammo" then
		local s = Loadout.get(player)
		if not s or not s.owned[p.id :: string] or Loadout.isFull(player, p.id :: string) then
			return false
		end
		Loadout.addAmmo(player, p.id :: string, p.amount)
	elseif p.kind == "Health" then
		if humanoid.Health >= humanoid.MaxHealth - 0.5 then
			return false
		end
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + p.amount)
	elseif p.kind == "Armor" then
		local armor = player:GetAttribute("Armor") or 0
		if armor >= 100 then
			return false
		end
		player:SetAttribute("Armor", math.min(100, armor + p.amount))
	elseif p.kind == "Cash" then
		Loadout.addCash(player, p.amount)
	end
	toastRemote:FireClient(player, describe(p), COLORS[p.kind])
	return true
end

local function add(p: Pickup)
	p.model = buildLook(p)
	table.insert(pickups, p)
end

-- Drop something where someone fell (lasts 40 seconds)
function Pickups.drop(kind: string, pos: Vector3, amount: number, id: string?)
	local offset = Vector3.new(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
	local p: Pickup = {
		kind = kind,
		id = id,
		amount = amount,
		pos = Vector3.new(pos.X, Grid.RoadTop + 0.2, pos.Z) + offset,
		respawn = nil,
		expires = os.clock() + 40,
	}
	-- on the ground under them, wherever that is (a floor inside, a road)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder }
	local hit = workspace:Raycast(pos + Vector3.new(0, 2, 0), Vector3.new(0, -12, 0), params)
	if hit then
		p.pos = hit.Position + Vector3.new(0, 0.1, 0) + offset
	end
	add(p)
end

local function placeAround(city)
	local weaponCycle = { "Pistol", "Bat", "SMG", "Knife", "Shotgun", "Grenade", "Revolver", "Rifle" }
	local w = 0
	for _, f in city.Footprints do
		local center = Vector3.new(f.x, Grid.RoadTop + 0.3, f.z)
		if f.kind == "Park" then
			w += 1
			add({
				kind = "Weapon",
				id = weaponCycle[(w - 1) % #weaponCycle + 1],
				amount = 1,
				pos = center,
				respawn = 60,
			})
		elseif f.kind == "Parking" then
			add({ kind = "Armor", amount = 50, pos = center, respawn = 90 })
		end
	end
	-- first aid on a few street corners (on the pavement, out of traffic)
	local corners = {}
	for _, block in city.Blocks do
		local e = Grid.Block / 2 - Grid.Sidewalk / 2
		table.insert(corners, Vector3.new(block.x - e, Grid.RoadTop + 0.3, block.z - e))
		table.insert(corners, Vector3.new(block.x + e, Grid.RoadTop + 0.3, block.z + e))
	end
	for _ = 1, math.min(10, #corners) do
		local pos = table.remove(corners, rng:NextInteger(1, #corners)) :: Vector3
		add({ kind = "Health", amount = 50, pos = pos, respawn = 45 })
	end
	-- a couple of rarer finds
	for _ = 1, math.min(3, #corners) do
		local pos = table.remove(corners, rng:NextInteger(1, #corners)) :: Vector3
		add({ kind = "Cash", amount = rng:NextInteger(150, 400), pos = pos, respawn = 120 })
	end
end

function Pickups.start(city)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	toastRemote = Instance.new("RemoteEvent")
	toastRemote.Name = "Toast"
	toastRemote.Parent = remotes

	folder = Instance.new("Folder")
	folder.Name = "Pickups"
	folder.Parent = city.Folder

	placeAround(city)

	task.spawn(function()
		while true do
			task.wait(0.15)
			local now = os.clock()
			local roots = {}
			for _, player in Players:GetPlayers() do
				local c = player.Character
				local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r then
					roots[player] = r.Position
				end
			end
			for i = #pickups, 1, -1 do
				local p = pickups[i]
				if p.model then
					for player, pos in roots do
						local d = pos - p.pos
						if math.abs(d.Y) < 6 and Vector2.new(d.X, d.Z).Magnitude < 4 and collect(player, p) then
							p.model:Destroy()
							p.model = nil
							if p.respawn then
								local back = p
								task.delay(p.respawn, function()
									back.model = buildLook(back)
								end)
							else
								table.remove(pickups, i)
							end
							break
						end
					end
				end
				if p.expires and now > p.expires and pickups[i] == p then
					if p.model then
						p.model:Destroy()
					end
					table.remove(pickups, i)
				end
			end
		end
	end)
end

return Pickups
