-- Owning cars: the car dealership and your garage.
--
-- At a dealership, walk up to a sales desk and press E to browse. Pick a
-- car and a paint colour and buy it: it's parked outside, ready to go, and
-- it's yours for good (it's saved). Better cars need a higher rank
-- (Shared/Economy.Cars).
--
-- Press P anywhere to open your garage and call any car you own: it's
-- dropped off on a road near you. One of your cars can be out at a time.
-- Only you can drive your own cars. If one gets blown up, the insurance
-- brings it back for a fee. Sell cars back at a dealership for half what
-- you paid.
--
-- The dealership menu shows a turning 3D preview of each car: the server
-- builds one of each into ReplicatedStorage.CarPreviews, with the painted
-- parts marked (attribute Paint = base / dark / light) so your screen can
-- recolour them.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local VehicleTypes = require(Shared:WaitForChild("VehicleTypes"))
local Server = script.Parent.Parent
local Vehicles = require(Server.Vehicles)
local VehicleModels = require(Server.VehicleModels)
local Loadout = require(Server.Combat.Loadout)
local Health = require(Server.Combat.Health)
local Progress = require(script.Parent.Progress)
local Career = require(script.Parent.Career)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)

local Garage = {}

local G = Economy.Garage

type Out = { model: Model, id: string }

local out: { [Player]: Out } = {}
local lastCall: { [Player]: number } = {}
local dealerships: { Util.Room } = {}
local rng = Random.new()

-- Car previews for the dealership menu --------------------------------------------------------

local SENTINEL = Color3.fromRGB(255, 0, 255)

local function close(a: Color3, b: Color3): boolean
	return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < 0.02
end

local function buildPreviews()
	local folder = Instance.new("Folder")
	folder.Name = "CarPreviews"
	local scratch = Instance.new("Folder")
	scratch.Name = "PreviewScratch"
	scratch.Parent = ServerStorage
	local darker = SENTINEL:Lerp(Color3.new(0, 0, 0), 0.25)
	local lighter = SENTINEL:Lerp(Color3.new(1, 1, 1), 0.12)
	for _, entry in Economy.Cars do
		local ok, err = pcall(function()
			local built = VehicleModels.build(entry.Kind, CFrame.new(), SENTINEL, Random.new(7), scratch)
			local model = built.model
			CollectionService:RemoveTag(model, "Vehicle")
			for _, d in model:GetDescendants() do
				if
					d:IsA("ProximityPrompt")
					or d:IsA("Constraint")
					or d:IsA("VehicleSeat")
					or d:IsA("Script")
					or d:IsA("LocalScript")
				then
					d:Destroy()
				end
			end
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					if close(d.Color, SENTINEL) then
						d:SetAttribute("Paint", "base")
					elseif close(d.Color, darker) then
						d:SetAttribute("Paint", "dark")
					elseif close(d.Color, lighter) then
						d:SetAttribute("Paint", "light")
					end
				end
			end
			model.Name = entry.Kind
			model.Parent = folder
		end)
		if not ok then
			warn("[Garage] preview for " .. entry.Kind .. " failed: " .. tostring(err))
		end
	end
	scratch:Destroy()
	folder.Parent = ReplicatedStorage
end

-- Finding somewhere to put a car ----------------------------------------------------------------

local function ignoreList(): { Instance }
	local list: { Instance } = {}
	local vf = Vehicles.folder()
	if vf then
		table.insert(list, vf)
	end
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(list, p.Character)
		end
	end
	return list
end

-- A clear, flat bit of open ground (not indoors) big enough for the car
local function spotAt(pos: Vector3, look: Vector3, spec, params: RaycastParams): (CFrame?, Enum.Material?)
	local hit = Workspace:Raycast(pos + Vector3.new(0, 60, 0), Vector3.new(0, -160, 0), params)
	if not hit or hit.Normal.Y < 0.9 then
		return nil
	end
	local ground = hit.Position
	-- open sky above (not inside a building or under a bridge)
	if Workspace:Raycast(ground + Vector3.new(0, 1.5, 0), Vector3.new(0, 70, 0), params) then
		return nil
	end
	-- not in water
	if hit.Material == Enum.Material.Water then
		return nil
	end
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.1 then
		flat = Vector3.zAxis
	end
	local cf = CFrame.lookAt(ground, ground + flat.Unit)
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	local size = Vector3.new(spec.Width + 2, 6, spec.Length + 3)
	for _, part in Workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3.8, 0), size, overlap) do
		if part.CanCollide and part.Transparency < 1 and not part:IsA("Terrain") then
			return nil
		end
	end
	-- other cars nearby (they're excluded from the ray checks above)
	for _, v in Vehicles.all() do
		if (v.chassis.Position - ground).Magnitude < spec.Length + 4 then
			return nil
		end
	end
	return cf, hit.Material
end

-- Line a direction up with the nearest compass direction (city streets
-- run north-south and east-west)
local function snap(look: Vector3): Vector3
	if math.abs(look.X) > math.abs(look.Z) then
		return Vector3.new(math.sign(look.X), 0, 0)
	end
	return Vector3.new(0, 0, if look.Z >= 0 then 1 else -1)
end

-- Search rings around a point for the best place: roads beat grass
local function findSpot(center: Vector3, look: Vector3, kind: string, minR: number, maxR: number): CFrame?
	local spec = VehicleTypes.get(kind)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignoreList()
	params.IgnoreWater = false
	local best, bestScore = nil, math.huge
	local r = minR
	while r <= maxR do
		local steps = math.max(8, math.floor(2 * math.pi * r / 10))
		local offset = rng:NextNumber(0, 2 * math.pi)
		for i = 1, steps do
			local a = offset + i * 2 * math.pi / steps
			local pos = center + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local cf, material = spotAt(pos, snap(look), spec, params)
			if cf then
				local score = r
				if material ~= Enum.Material.Asphalt and material ~= Enum.Material.Concrete then
					score += 25
				end
				if score < bestScore then
					best, bestScore = cf, score
				end
			end
		end
		if best and bestScore <= r + 8 then
			break -- good enough
		end
		r += 8
	end
	return best
end

-- Your cars -----------------------------------------------------------------------------------------

local function findCar(data: Progress.Data, id: any): (Progress.OwnedCar?, number?)
	for i, c in data.cars do
		if c.id == id then
			return c, i
		end
	end
	return nil, nil
end

local function colorOf(c: Progress.OwnedCar): Color3
	return Color3.fromRGB(c.color[1], c.color[2], c.color[3])
end

local function putAway(player: Player)
	local o = out[player]
	out[player] = nil
	if o and o.model.Parent then
		local v = Vehicles.fromModel(o.model)
		local occupant = v and v.seat.Occupant
		if occupant then
			occupant.Sit = false
		end
		o.model:Destroy()
	end
	player:SetAttribute("CarOut", nil)
end

local function publishCars(player: Player)
	local data = Progress.get(player)
	if data and player.Parent then
		player:SetAttribute("Cars", HttpService:JSONEncode(data.cars))
	end
end

local function spawnOwned(player: Player, c: Progress.OwnedCar, spot: CFrame): Model
	putAway(player)
	local v = Vehicles.spawn(c.kind, spot, { color = colorOf(c), permanent = true })
	v.model:SetAttribute("OwnerId", player.UserId)
	v.model:SetAttribute("OwnerName", player.DisplayName)
	v.model:SetAttribute("CarId", c.id)
	v.prompt.ObjectText = player.DisplayName .. "'s " .. v.spec.Label
	out[player] = { model = v.model, id = c.id }
	player:SetAttribute("CarOut", c.id)
	v.model:GetAttributeChangedSignal("Wrecked"):Connect(function()
		if not v.model:GetAttribute("Wrecked") then
			return
		end
		local data = Progress.get(player)
		local owned = data and findCar(data, c.id)
		if owned then
			owned.wrecked = true
			publishCars(player)
		end
		Util.toast(
			player,
			"Your " .. v.spec.Label .. " was wrecked. Insurance: " .. Economy.money(G.InsuranceFee),
			Color3.fromRGB(255, 150, 150)
		)
		-- the wreck burns out and gets cleared away by VehicleDamage
		local o = out[player]
		if o and o.model == v.model then
			out[player] = nil
			player:SetAttribute("CarOut", nil)
		end
	end)
	v.model.Destroying:Connect(function()
		local o = out[player]
		if o and o.model == v.model then
			out[player] = nil
			if player.Parent then
				player:SetAttribute("CarOut", nil)
			end
		end
	end)
	return v.model
end

local function inDealership(player: Player): Util.Room?
	local root = Util.root(player)
	if not root then
		return nil
	end
	for _, room in dealerships do
		if Util.inRoom(room, root.Position, 6) then
			return room
		end
	end
	return nil
end

-- Right outside the dealership's front door, on the street
local function dealershipSpot(room: Util.Room, kind: string): CFrame?
	local front = room.cf * CFrame.new(0, 0, -room.hz - 34)
	return findSpot(front.Position, room.cf.RightVector, kind, 0, 60)
end

local function buy(player: Player, kind: any, paint: any): (boolean, string?)
	local room = inDealership(player)
	if not room then
		return false, "Visit a car dealership to buy cars"
	end
	local entry = type(kind) == "string" and Economy.car(kind)
	if not entry then
		return false, "Not for sale"
	end
	local swatch = type(paint) == "number" and Economy.Paints[math.floor(paint)]
	if not swatch then
		swatch = Economy.Paints[1]
	end
	local data = Progress.get(player)
	if not data then
		return false, "Still loading your save..."
	end
	if Career.rank(player) < entry.Rank then
		return false, "You need to be rank " .. entry.Rank
	end
	if #data.cars >= G.Slots then
		return false, "Your garage is full (" .. G.Slots .. " cars). Sell one first"
	end
	if not Loadout.spend(player, entry.Price) then
		return false, "Not enough money"
	end
	local c: Progress.OwnedCar = {
		id = HttpService:GenerateGUID(false),
		kind = entry.Kind,
		color = {
			math.floor(swatch.Color.R * 255 + 0.5),
			math.floor(swatch.Color.G * 255 + 0.5),
			math.floor(swatch.Color.B * 255 + 0.5),
		},
		paid = entry.Price,
		bought = os.time(),
		wrecked = false,
	}
	table.insert(data.cars, c)
	Career.addStat(player, "carsBought")
	publishCars(player)
	Progress.saveSoon(player)
	local label = VehicleTypes.get(entry.Kind).Label
	-- parked outside, ready to go
	local spot = dealershipSpot(room, entry.Kind)
	if spot then
		spawnOwned(player, c, spot)
		lastCall[player] = os.clock()
		Net.fire(player, "CarBought", label, swatch.Name, true)
		return true, label .. " bought! It's parked outside"
	end
	Net.fire(player, "CarBought", label, swatch.Name, false)
	return true, label .. " bought! Press P to call it"
end

local function call(player: Player, id: any): (boolean, string?)
	local data = Progress.get(player)
	local c = data and findCar(data, id)
	if not data or not c then
		return false, "?"
	end
	local root, humanoid = Util.root(player)
	if not root or not humanoid or Health.isArrested(player) then
		return false, "Not right now"
	end
	if humanoid.SeatPart then
		return false, "Get out of the car you're in first"
	end
	local o = out[player]
	if o and o.id == c.id and o.model.Parent then
		local v = Vehicles.fromModel(o.model)
		if v and v.seat.Occupant then
			return false, "Someone's driving it"
		end
	end
	local wait = G.DeliverCooldown - (os.clock() - (lastCall[player] or -999))
	if wait > 0 then
		return false, ("Your mechanic needs %d more seconds"):format(math.ceil(wait))
	end
	if c.wrecked then
		if not Loadout.spend(player, G.InsuranceFee) then
			return false, "The insurance costs " .. Economy.money(G.InsuranceFee)
		end
		c.wrecked = false
		publishCars(player)
	end
	local spot = findSpot(root.Position, root.CFrame.LookVector, c.kind, G.DeliverDistance[1], G.DeliverDistance[2])
	if not spot then
		return false, "There's nowhere to drop it off here. Try out in the open"
	end
	lastCall[player] = os.clock()
	spawnOwned(player, c, spot)
	Progress.saveSoon(player)
	return true, VehicleTypes.get(c.kind).Label .. " delivered nearby"
end

local function sell(player: Player, id: any): (boolean, string?)
	if not inDealership(player) then
		return false, "Sell cars back at a car dealership"
	end
	local data = Progress.get(player)
	local c, index = nil, nil
	if data then
		c, index = findCar(data, id)
	end
	if not data or not c or not index then
		return false, "?"
	end
	local o = out[player]
	if o and o.id == c.id then
		putAway(player)
	end
	table.remove(data.cars, index)
	local value = math.floor(c.paid * G.SellBack * (if c.wrecked then 0.5 else 1))
	Loadout.addCash(player, value)
	publishCars(player)
	Progress.saveSoon(player)
	return true, VehicleTypes.get(c.kind).Label .. " sold for " .. Economy.money(value)
end

function Garage.start()
	buildPreviews()

	-- the sales desks
	Util.eachRoom({ "Dealership", "Car Dealership" }, function(room)
		table.insert(dealerships, room)
		Util.prompt(room.model, room.cf * CFrame.new(0, 3.2, room.hz - 8), {
			action = "Browse cars",
			object = room.name,
			distance = 10,
			shop = "Cars",
			name = "SalesDesk",
		})
		-- and on the showroom floor by the turntables
		Util.prompt(room.model, room.cf * CFrame.new(0, 3, -room.hz + 8), {
			action = "Browse cars",
			object = room.name,
			distance = 10,
			shop = "Cars",
			name = "ShowroomPrompt",
		})
	end)
	Net.on("BuyCar", buy)
	Net.on("CallCar", call)
	Net.on("SellCar", sell)
	Net.on("ReturnCar", function(player)
		if not out[player] then
			return false, "None of your cars is out"
		end
		local v = Vehicles.fromModel(out[player].model)
		if v and v.seat.Occupant then
			return false, "Get out of it first"
		end
		putAway(player)
		return true, "Your mechanic picked it up"
	end)

	Progress.onLoaded(function(player)
		publishCars(player)
	end)
	Players.PlayerRemoving:Connect(function(player)
		putAway(player)
		lastCall[player] = nil
	end)
end

return Garage
