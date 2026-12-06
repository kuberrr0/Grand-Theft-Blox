-- Robbing places: the banks' vaults, the jewelry and watch stores, and the
-- tills in convenience stores.
--
-- BANK: walk behind the teller counter to the vault and hold E to start
-- the drill. The alarm goes off: three stars, the security guards come
-- running, and after a little while patrol cars block the street outside.
-- Stay near the drill until it's through. The door swings open and the
-- cash trolleys roll out: hold E on each to fill your bag. You can also
-- crack the safe deposit boxes on the back wall.
--
-- JEWELRY / WATCH STORE: hold E at a display case to smash it and grab
-- what's inside. Every section of every case can be smashed. The first
-- smash sets off the alarm.
--
-- CONVENIENCE STORE: hold E at the till to empty it (one star).
--
-- The loot goes in your bag (you can see it on your back). You only get the
-- money when the police lose you: get rid of every star. Die and half the
-- bag spills on the ground; get arrested and the police keep all of it.
-- Stay inside too long and more police come (StarsIfYouStay).
--
-- A place that's been robbed is closed for a while (Cooldown), then
-- everything is put back.
--
-- All the numbers are in Shared/Economy (Bank, Jewelry, Register).
--
-- Attributes on the player, for your screen:
--   HeistBag        value of the loot in your bag
--   HeistName       where it's from
--   HeistTask       what's going on right now ("Drilling the vault")
--   HeistProgress   0..1 for the bar under it (-1 = no bar)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Grid = require(Shared:WaitForChild("CityGrid"))
local Server = script.Parent.Parent
local Wanted = require(Server.Wanted)
local Loadout = require(Server.Combat.Loadout)
local Pickups = require(Server.Combat.Pickups)
local Health = require(Server.Combat.Health)
local Cops = require(Server.Police.Cops)
local PoliceCars = require(Server.Police.PoliceCars)
local Progress = require(script.Parent.Progress)
local Career = require(script.Parent.Career)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)

local Heists = {}

local B = Economy.Bank
local J = Economy.Jewelry
local R = Economy.Register
local SND = Economy.Sounds

local rgb = Color3.fromRGB
local rng = Random.new()

type Job = {
	kind: string, -- "Bank", "Jewelry", "Register"
	name: string,
	room: Util.Room,
	cfg: any,
	share: number, -- payout multiplier (watch stores pay less)
	state: string, -- "ready", "active", "cooldown"
	alarmAt: number,
	readyAt: number,
	endsAt: number,
	heisters: { [Player]: boolean },
	escalated: { [Player]: boolean },
	perimeter: boolean,
	alarm: Sound?,
	lights: { BasePart },
	folder: Folder, -- things added during the robbery (removed on reset)
	restore: { () -> () }, -- undo changes to the building's own parts
	loot: number, -- loot spots left
	totalLoot: number,
	-- bank only
	drill: number, -- 0..1
	drillModel: Model?,
	drillSound: Sound?,
	vaultParts: { BasePart },
	vaultHome: { [BasePart]: CFrame },
	prompts: { ProximityPrompt },
}

type Bag = { value: number, from: string, kinds: { [string]: boolean }, lastLoot: number, model: Model? }

local jobs: { Job } = {}
local bags: { [Player]: Bag } = {}

-- Little helpers --------------------------------------------------------------------------------

local function part(parent: Instance, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function roll(range: { number }): number
	return rng:NextInteger(range[1], range[2])
end

-- Parts of the building inside a box (local to the room)
local function partsIn(job: Job, cf: CFrame, size: Vector3): { BasePart }
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { job.room.model }
	local found = {}
	for _, p in Workspace:GetPartBoundsInBox(cf, size, params) do
		if not p:IsDescendantOf(job.folder) and p.Name ~= "Zone" then
			table.insert(found, p)
		end
	end
	return found
end

-- Hide a part of the building, and remember to show it again on reset
local function hide(job: Job, p: BasePart)
	local t, c = p.Transparency, p.CanCollide
	p.Transparency = 1
	p.CanCollide = false
	table.insert(job.restore, function()
		p.Transparency = t
		p.CanCollide = c
	end)
end

local function setTask(player: Player, text: string?, progress: number?)
	if player.Parent then
		player:SetAttribute("HeistTask", text)
		player:SetAttribute("HeistProgress", progress or -1)
	end
end

local function playersIn(job: Job, margin: number?): { Player }
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = Util.root(player)
		if root and Util.inRoom(job.room, root.Position, margin) then
			table.insert(list, player)
		end
	end
	return list
end

-- The bag on your back ---------------------------------------------------------------------------

local function bagModel(character: Model): Model?
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso or not torso:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "LootBag"
	local cf = torso.CFrame * CFrame.new(0, -0.1, 0.95)
	local main = part(model, Vector3.new(1.9, 1.3, 0.9), cf, rgb(28, 30, 34), Enum.Material.Fabric)
	main.Massless = true
	local zip =
		part(model, Vector3.new(1.95, 0.12, 0.92), cf * CFrame.new(0, 0.45, 0), rgb(180, 180, 185), Enum.Material.Metal)
	local cash = part(
		model,
		Vector3.new(0.9, 0.35, 0.5),
		cf * CFrame.new(0.3, 0.7, 0),
		rgb(90, 160, 80),
		Enum.Material.SmoothPlastic
	)
	for _, s in { -0.6, 0.6 } do
		local strap = part(
			model,
			Vector3.new(0.18, 1.6, 0.12),
			torso.CFrame * CFrame.new(s, 0.15, -0.55),
			rgb(28, 30, 34),
			Enum.Material.Fabric
		)
		strap.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = strap
		w.Parent = strap
	end
	for _, p in { main, zip, cash } do
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = p
		w.Parent = p
	end
	for _, p in model:GetChildren() do
		(p :: BasePart).Anchored = false
	end
	model.Parent = character
	return model
end

local function publishBag(player: Player)
	local bag = bags[player]
	if not player.Parent then
		return
	end
	player:SetAttribute("HeistBag", if bag then bag.value else 0)
	player:SetAttribute("HeistName", if bag then bag.from else nil)
	-- the bag on their back
	local character = player.Character
	if bag and bag.value > 0 and character then
		if not bag.model or not bag.model:IsDescendantOf(character) then
			bag.model = bagModel(character)
		end
	elseif bag and bag.model then
		bag.model:Destroy()
		bag.model = nil
	end
end

local function clearBag(player: Player)
	local bag = bags[player]
	if bag and bag.model then
		bag.model:Destroy()
	end
	bags[player] = nil
	publishBag(player)
	setTask(player, nil)
end

local function addLoot(player: Player, job: Job, amount: number)
	amount = math.floor(amount * job.share)
	local bag = bags[player]
	if not bag then
		bag = { value = 0, from = job.name, kinds = {}, lastLoot = 0, model = nil }
		bags[player] = bag
	end
	local room = Economy.BagMax - bag.value
	if room <= 0 then
		Util.toast(player, "Your bag is full", rgb(255, 200, 120))
		return
	end
	amount = math.min(amount, room)
	bag.value += amount
	bag.from = job.name
	bag.kinds[job.kind] = true
	bag.lastLoot = os.clock()
	job.heisters[player] = true
	publishBag(player)
	Util.toast(player, "+" .. Economy.money(amount) .. " in the bag", rgb(120, 230, 120))
	Net.fire(player, "Loot", amount)
end

-- Paid out once the police have lost you
local function payout(player: Player)
	local bag = bags[player]
	if not bag or bag.value <= 0 then
		return
	end
	local value = bag.value
	Loadout.addCash(player, value)
	Career.earned(player, value)
	local rep = 0
	local title = "SCORE"
	if bag.kinds.Bank then
		rep += B.Rep
		Career.addStat(player, "bankJobs")
		Career.addStat(player, "heists")
		title = "VAULT CLEANED OUT"
	end
	if bag.kinds.Jewelry then
		rep += J.Rep
		Career.addStat(player, "jewelJobs")
		Career.addStat(player, "heists")
		if not bag.kinds.Bank then
			title = "SMASH AND GRAB"
		end
	end
	if bag.kinds.Register then
		rep += R.Rep
		Career.addStat(player, "robberies")
		if not bag.kinds.Bank and not bag.kinds.Jewelry then
			title = "TILL EMPTIED"
		end
	end
	clearBag(player)
	Net.fire(player, "Score", title, bag.from, value, rep)
	Career.addRep(player, rep, title)
	Progress.saveSoon(player)
end

-- The alarm --------------------------------------------------------------------------------------

local function alarmLights(job: Job)
	local room = job.room
	for _, x in { -room.hx * 0.55, room.hx * 0.55 } do
		local light = part(
			job.folder,
			Vector3.new(1.2, 0.6, 1.2),
			room.cf * CFrame.new(x, 11.2, -room.hz + 2),
			rgb(255, 30, 30),
			Enum.Material.Neon
		)
		local pl = Instance.new("PointLight")
		pl.Color = rgb(255, 40, 30)
		pl.Range = 34
		pl.Brightness = 3
		pl.Parent = light
		table.insert(job.lights, light)
	end
end

-- Police cars parked across the street in front of the building, with
-- officers taking cover behind them
local function perimeter(job: Job, target: Player)
	if job.perimeter or not target.Parent then
		return
	end
	job.perimeter = true
	local room = job.room
	local face = room.cf.LookVector
	local flatFace = Vector3.new(face.X, 0, face.Z).Unit
	local door = (room.cf * CFrame.new(0, 0, -room.hz)).Position
	-- the middle of the street out front
	local pitch = Grid.Block + Grid.Road
	local probe = door + flatFace * (Grid.Sidewalk + Grid.Road / 2)
	local street: Vector3
	local along: Vector3
	if math.abs(flatFace.Z) > math.abs(flatFace.X) then
		local k = math.floor((probe.Z - Grid.roadCenter(0)) / pitch + 0.5)
		street = Vector3.new(door.X, Grid.RoadTop, Grid.roadCenter(math.clamp(k, 0, Grid.N)))
		along = Vector3.xAxis
	else
		local k = math.floor((probe.X - Grid.roadCenter(0)) / pitch + 0.5)
		street = Vector3.new(Grid.roadCenter(math.clamp(k, 0, Grid.N)), Grid.RoadTop, door.Z)
		along = Vector3.zAxis
	end
	if (street - door).Magnitude > 140 then
		return -- not on the city grid; the normal police response will do
	end
	local stars = math.max(Wanted.getLevel(target), 1)
	local heavy = stars >= Economy.Bank.StarsIfYouStay
	local weapon = if heavy then "SMG" else "Pistol"
	local ok, err = pcall(function()
		PoliceCars.roadblock(target, street + along * (Grid.Road / 2 + 30), along, heavy, weapon)
	end)
	if not ok then
		warn("[Heists] perimeter: " .. tostring(err))
	end
end

local function trip(job: Job, player: Player, reason: string)
	if job.state == "ready" then
		job.state = "active"
		job.alarmAt = os.clock()
		job.endsAt = os.clock() + 240
		local anchor = part(job.folder, Vector3.one, job.room.cf * CFrame.new(0, 9, 0), rgb(0, 0, 0))
		anchor.Transparency = 1
		job.alarm = Util.sound(anchor, SND.Alarm, 0.9, 0.55, true)
		alarmLights(job)
		-- security comes out of the back for a bank
		if job.kind == "Bank" then
			task.delay(2.5, function()
				for i = 1, B.GuardCount do
					local spot = job.room.cf * CFrame.new(-job.room.hx + 6 + i * 5, 0, -job.room.hz + 12)
					pcall(Cops.spawn, player, spot.Position, { weapon = "Pistol", guard = spot.Position })
				end
			end)
		end
		local arrive = job.cfg.PoliceArrive
		if arrive then
			task.delay(arrive, function()
				if job.state == "active" then
					perimeter(job, player)
				end
			end)
		end
	end
	job.heisters[player] = true
	Wanted.atLeast(player, job.cfg.Stars, reason)
end

-- Putting everything back after the cooldown
local function reset(job: Job)
	for _, undo in job.restore do
		pcall(undo)
	end
	job.restore = {}
	for p, cf in job.vaultHome do
		p.CFrame = cf
	end
	job.folder:ClearAllChildren()
	job.lights = {}
	job.alarm = nil
	job.drill = 0
	job.drillModel = nil
	job.drillSound = nil
	job.perimeter = false
	job.heisters = {}
	job.escalated = {}
	job.state = "ready"
	job.loot = job.totalLoot
	-- prompts that came with the robbery (the trolleys) are gone now
	local kept = {}
	for _, prompt in job.prompts do
		if prompt:IsDescendantOf(job.room.model) and not prompt:IsDescendantOf(job.folder) then
			prompt.Enabled = prompt:GetAttribute("StartsOn") == true
			table.insert(kept, prompt)
		end
	end
	job.prompts = kept
end

local function finish(job: Job)
	if job.state ~= "active" then
		return
	end
	job.state = "cooldown"
	job.readyAt = os.clock() + job.cfg.Cooldown
	for _, prompt in job.prompts do
		prompt.Enabled = false
	end
	-- the alarm rings on for a bit
	task.delay(25, function()
		if job.state == "cooldown" then
			if job.alarm then
				job.alarm:Stop()
			end
			for _, l in job.lights do
				l.Transparency = 1
				local pl = l:FindFirstChildOfClass("PointLight")
				if pl then
					pl.Enabled = false
				end
			end
		end
	end)
end

local function lootTaken(job: Job)
	job.loot -= 1
	if job.loot <= 0 then
		finish(job)
	end
end

local function newJob(kind: string, room: Util.Room, cfg: any, share: number): Job
	local folder = Instance.new("Folder")
	folder.Name = "Heist"
	folder.Parent = room.model
	local job: Job = {
		kind = kind,
		name = room.name,
		room = room,
		cfg = cfg,
		share = share,
		state = "ready",
		alarmAt = 0,
		readyAt = 0,
		endsAt = 0,
		heisters = {},
		escalated = {},
		perimeter = false,
		alarm = nil,
		lights = {},
		folder = folder,
		restore = {},
		loot = 0,
		totalLoot = 0,
		drill = 0,
		drillModel = nil,
		drillSound = nil,
		vaultParts = {},
		vaultHome = {},
		prompts = {},
	}
	table.insert(jobs, job)
	room.model.Destroying:Connect(function()
		local i = table.find(jobs, job)
		if i then
			table.remove(jobs, i)
		end
	end)
	return job
end

local function addPrompt(
	job: Job,
	cf: CFrame,
	action: string,
	hold: number,
	startsOn: boolean,
	parent: Instance?
): ProximityPrompt
	local _, prompt = Util.prompt(parent or job.room.model, cf, {
		action = action,
		object = job.name,
		hold = hold,
		distance = 7,
		name = "HeistSpot",
	})
	prompt:SetAttribute("StartsOn", startsOn)
	prompt.Enabled = startsOn
	table.insert(job.prompts, prompt)
	return prompt
end

-- One loot spot: hold E, the loot goes in the bag, the spot closes
local function lootSpot(
	job: Job,
	cf: CFrame,
	action: string,
	hold: number,
	onTake: (Player) -> number,
	parent: Instance?
): ProximityPrompt
	local prompt = addPrompt(job, cf, action, hold, true, parent)
	prompt.Triggered:Connect(function(player)
		if not prompt.Enabled or job.state == "cooldown" or not Util.root(player) or Health.isArrested(player) then
			return
		end
		prompt.Enabled = false
		trip(job, player, job.cfg.Reason or "Alarm!")
		local amount = onTake(player)
		addLoot(player, job, amount)
		lootTaken(job)
	end)
	return prompt
end

-- THE BANK ------------------------------------------------------------------------------------------

local function cashTrolley(job: Job, cf: CFrame): { BasePart }
	local f = job.folder
	local steel = rgb(150, 155, 162)
	part(f, Vector3.new(2.6, 0.2, 3.8), cf * CFrame.new(0, 1.0, 0), steel, Enum.Material.Metal)
	part(f, Vector3.new(2.6, 0.2, 3.8), cf * CFrame.new(0, 3.1, 0), steel, Enum.Material.Metal)
	for _, sx in { -1.2, 1.2 } do
		for _, sz in { -1.8, 1.8 } do
			part(f, Vector3.new(0.15, 3.3, 0.15), cf * CFrame.new(sx, 2.15, sz), steel, Enum.Material.Metal)
			local wheel = part(f, Vector3.new(0.25, 0.6, 0.6), cf * CFrame.new(sx, 0.3, sz), rgb(30, 30, 32))
			wheel.Shape = Enum.PartType.Cylinder
		end
	end
	part(f, Vector3.new(2.2, 0.12, 0.12), cf * CFrame.new(0, 3.9, 2.0), steel, Enum.Material.Metal)
	-- bricks of cash, two layers
	local cash = {}
	for layer = 0, 1 do
		for ix = -1, 1 do
			for iz = -2, 2 do
				local brick = part(
					f,
					Vector3.new(0.7, 0.45, 0.65),
					cf * CFrame.new(ix * 0.75, 1.35 + layer * 2.1 + 0.0, iz * 0.7),
					rgb(96, 150, 88),
					Enum.Material.SmoothPlastic
				)
				table.insert(cash, brick)
				local band = part(
					f,
					Vector3.new(0.72, 0.47, 0.14),
					brick.CFrame,
					rgb(235, 230, 210),
					Enum.Material.SmoothPlastic
				)
				table.insert(cash, band)
			end
		end
	end
	return cash
end

-- The inside of the vault, shown when the door swings open (a shallow set
-- of shelves against the wall behind it)
local function vaultInside(job: Job, vx: number)
	local room = job.room
	local f = job.folder
	local back = room.cf * CFrame.new(vx, 0, room.hz - 0.25)
	part(f, Vector3.new(11.4, 10.4, 0.3), back * CFrame.new(0, 5.4, 0), rgb(48, 50, 56), Enum.Material.DiamondPlate)
	for i = 0, 2 do
		local y = 2 + i * 3
		part(f, Vector3.new(10.6, 0.2, 1.1), back * CFrame.new(0, y, -0.6), rgb(170, 172, 178), Enum.Material.Metal)
		for k = -4, 4 do
			if (k + i) % 3 ~= 0 then
				part(
					f,
					Vector3.new(0.9, 0.45, 0.6),
					back * CFrame.new(k * 1.15, y + 0.33, -0.65),
					if i == 1 then rgb(240, 195, 60) else rgb(96, 150, 88),
					if i == 1 then Enum.Material.Foil else Enum.Material.SmoothPlastic
				)
			end
		end
	end
	local glow =
		part(f, Vector3.new(9, 0.2, 0.4), back * CFrame.new(0, 10.4, -0.4), rgb(255, 245, 220), Enum.Material.Neon)
	local pl = Instance.new("PointLight")
	pl.Range = 16
	pl.Brightness = 1.4
	pl.Color = rgb(255, 235, 200)
	pl.Parent = glow
end

local function drillRig(job: Job, vx: number)
	local room = job.room
	local f = Instance.new("Model")
	f.Name = "Drill"
	f.Parent = job.folder
	local base = room.cf * CFrame.new(vx + 2.4, 0, room.hz - 3.4)
	part(f, Vector3.new(1.8, 4.6, 1.8), base * CFrame.new(0, 2.3, 0), rgb(240, 180, 30), Enum.Material.SmoothPlastic)
	part(f, Vector3.new(2.6, 0.3, 2.6), base * CFrame.new(0, 0.15, 0), rgb(40, 40, 44), Enum.Material.Metal)
	local motor =
		part(f, Vector3.new(1.4, 1.4, 2), base * CFrame.new(0, 5.4, 0.4), rgb(40, 40, 44), Enum.Material.Metal)
	local bit = part(
		f,
		Vector3.new(0.35, 0.35, 1.3),
		motor.CFrame * CFrame.new(0, 0, 1.6),
		rgb(200, 205, 210),
		Enum.Material.Metal
	)
	local tip = Instance.new("Attachment")
	tip.Position = Vector3.new(0, 0, 0.65)
	tip.Parent = bit
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Color = ColorSequence.new(rgb(255, 220, 120), rgb(255, 120, 30))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new(0.12, 0)
	sparks.Lifetime = NumberRange.new(0.2, 0.5)
	sparks.Speed = NumberRange.new(12, 22)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Acceleration = Vector3.new(0, -60, 0)
	sparks.Rate = 90
	sparks.Parent = tip
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 190, 90)
	light.Range = 10
	light.Brightness = 2
	light.Parent = tip
	job.drillModel = f
	job.drillSound = Util.sound(motor, SND.Drill, 0.55, 2.4, true)
end

local function openVault(job: Job, vx: number)
	local room = job.room
	-- the drill is done: take it away so the door can swing
	if job.drillModel then
		job.drillModel:Destroy()
	end
	job.drillSound = nil
	vaultInside(job, vx)
	Util.sound(job.folder, SND.VaultOpen, 1, 0.5)
	-- swing the door open on its right-hand hinge
	local hinge = room.cf * CFrame.new(vx + 6, 0, room.hz - 1.3)
	local rel = {}
	for _, p in job.vaultParts do
		rel[p] = hinge:ToObjectSpace(job.vaultHome[p])
	end
	task.spawn(function()
		local t = 0
		while t < 1 do
			t = math.min(1, t + RunService.Heartbeat:Wait() / 3)
			local a = math.rad(-82) * (1 - (1 - t) ^ 3)
			local turned = hinge * CFrame.Angles(0, a, 0)
			for p, r in rel do
				p.CFrame = turned * r
			end
		end
	end)
	-- the trolleys roll out once the door is clear
	task.delay(2.6, function()
		if job.state ~= "active" then
			return
		end
		for i = 1, B.Trolleys do
			local x = vx - 5 + (i - 1) * 3.4
			local cf = room.cf * CFrame.new(x, 0, room.hz - 3.6) * CFrame.Angles(0, math.rad(rng:NextNumber(-8, 8)), 0)
			local cash = cashTrolley(job, cf)
			local prompt = lootSpot(job, cf * CFrame.new(0, 3.4, -2.4), "Grab the cash", B.GrabTime, function()
				for _, p in cash do
					p.Transparency = 1
				end
				Util.sound(job.folder, SND.Grab, 0.8, 0.8)
				return roll(B.TrolleyCash)
			end, job.folder)
			prompt.MaxActivationDistance = 6
		end
		for _, player in playersIn(job, 4) do
			setTask(player, "The vault is open. Grab the cash!", -1)
		end
	end)
end

local function setupBank(room: Util.Room)
	local job = newJob("Bank", room, B, 1)
	job.cfg = setmetatable({ Reason = "Bank alarm! The police are on their way" }, { __index = B })
	local vx = room.hx - 9
	-- the vault door's parts (Furniture.vaultDoor), to swing open later
	local doorBox = room.cf * CFrame.new(vx, 5.6, room.hz - 1.2)
	for _, p in partsIn(job, doorBox, Vector3.new(12.4, 10.8, 3.4)) do
		local localPos = room.cf:PointToObjectSpace(p.Position)
		if localPos.Y > 1 and p.Size.X <= 12.5 and p.Size.Y <= 11.5 then
			table.insert(job.vaultParts, p)
			job.vaultHome[p] = p.CFrame
		end
	end

	-- the drill
	local drillPrompt = addPrompt(job, room.cf * CFrame.new(vx, 4, room.hz - 3.6), "Drill the vault", 1.2, true)
	drillPrompt.Triggered:Connect(function(player)
		if job.state ~= "ready" or job.drillModel or not Util.root(player) then
			return
		end
		drillPrompt.Enabled = false
		trip(job, player, job.cfg.Reason)
		drillRig(job, vx)
		job.drill = 0
		setTask(player, "Drilling the vault: stay close", 0)
	end)
	job.loot += B.Trolleys

	-- safe deposit boxes (Furniture.depositBoxes, on the back wall)
	local len = math.min(14, room.hx)
	for i = 1, B.DepositBoxes do
		local x = -room.hx / 2 - len / 2 + (i - 0.5) * len / B.DepositBoxes
		local cf = room.cf * CFrame.new(x, 3.6, room.hz - 2.4)
		lootSpot(job, cf, "Crack the deposit boxes", B.CrackTime, function()
			-- a few little doors hanging open
			local wall = room.cf * CFrame.new(x, 0, room.hz - 1.3)
			for _ = 1, 7 do
				local dx = rng:NextNumber(-len / B.DepositBoxes / 2 + 0.5, len / B.DepositBoxes / 2 - 0.5)
				local y = rng:NextInteger(1, 6) * 1.1 + 0.3
				part(job.folder, Vector3.new(0.9, 0.9, 0.12), wall * CFrame.new(dx, y, 0.05), rgb(10, 10, 12))
				part(
					job.folder,
					Vector3.new(0.9, 0.9, 0.08),
					wall * CFrame.new(dx - 0.45, y, -0.4) * CFrame.Angles(0, math.rad(80), 0) * CFrame.new(0.45, 0, 0),
					rgb(170, 150, 95),
					Enum.Material.Metal
				)
			end
			Util.sound(job.folder, SND.Grab, 0.8, 1.1)
			return roll(B.DepositCash)
		end)
		job.loot += 1
	end
	job.totalLoot = job.loot
end

-- JEWELRY AND WATCH STORES ---------------------------------------------------------------------------

local function shatter(job: Job, cf: CFrame)
	Util.sound(job.folder, SND.Smash, 1, 0.65)
	for _ = 1, 10 do
		local shard = Instance.new("Part")
		shard.Size = Vector3.new(rng:NextNumber(0.15, 0.5), 0.05, rng:NextNumber(0.15, 0.5))
		shard.CFrame = cf
			* CFrame.new(rng:NextNumber(-1, 1), rng:NextNumber(0, 0.5), rng:NextNumber(-0.8, 0.8))
			* CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		shard.Color = rgb(200, 225, 235)
		shard.Material = Enum.Material.Glass
		shard.Transparency = 0.35
		shard.CanCollide = true
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CollisionGroup = "Prop"
		shard.Parent = job.folder
		shard.AssemblyLinearVelocity =
			Vector3.new(rng:NextNumber(-10, 10), rng:NextNumber(6, 14), rng:NextNumber(-10, 10))
		task.delay(6, function()
			shard:Destroy()
		end)
	end
end

local function setupJewelry(room: Util.Room, share: number)
	local job = newJob("Jewelry", room, J, share)
	job.cfg = setmetatable({ Reason = "Jewelry store alarm!" }, { __index = J })
	local hx, hz = room.hx, room.hz
	-- the display cases, as laid out by World/Interiors/Commerce.Jewelry
	local cases = {
		{ 0, hz - 7, 0, 2 * hx - 16 },
		{ -hx + 2.4, -2, -90, 14 },
		{ hx - 2.4, -2, 90, 14 },
		{ -4, 0, 0, 7 },
		{ 4, 0, 180, 7 },
	}
	for _, c in cases do
		local caseCf = room.cf * CFrame.new(c[1], 0, c[2]) * CFrame.Angles(0, math.rad(c[3]), 0)
		local len = c[4]
		local count = math.max(1, math.floor(len / 3.6))
		local seg = len / count
		for i = 1, count do
			local along = -len / 2 + (i - 0.5) * seg
			local segCf = caseCf * CFrame.new(along, 3.3, 0)
			lootSpot(job, segCf, "Smash the case", J.SmashTime, function()
				-- the glass top goes, and whatever was on display here
				for _, p in partsIn(job, segCf, Vector3.new(seg - 0.2, 1.4, 2.2)) do
					if p.Transparency >= 1 then
						continue
					end
					-- the case's glass top (one piece for the whole case), or
					-- something small on display
					local isGlassTop = p.Material == Enum.Material.Glass and p.Size.Y > 1 and p.Size.Y < 1.6
					if isGlassTop or p.Size.Magnitude < 2 then
						hide(job, p)
					end
				end
				shatter(job, segCf)
				return roll(J.CaseCash)
			end)
			job.loot += 1
		end
	end
	job.totalLoot = job.loot
end

-- CONVENIENCE STORE TILLS -----------------------------------------------------------------------------

local function setupRegister(room: Util.Room)
	local job = newJob("Register", room, R, 1)
	job.cfg = setmetatable({ Reason = "Store robbery!", Stars = R.Stars }, { __index = R })
	local cf = room.cf * CFrame.new(room.hx - 7, 4.2, -room.hz + 7)
	lootSpot(job, cf, "Empty the till", R.Time, function()
		-- the cash drawer hangs open
		part(
			job.folder,
			Vector3.new(1.4, 0.3, 1.2),
			cf * CFrame.new(-1, -0.35, 0),
			rgb(40, 40, 44),
			Enum.Material.Metal
		)
		Util.sound(job.folder, SND.Grab, 0.7, 1.2)
		return roll(R.Cash)
	end)
	job.loot = 1
	job.totalLoot = 1
end

-- Every tick --------------------------------------------------------------------------------------------

local function step(dt: number, now: number)
	for _, job in jobs do
		if job.state == "active" then
			-- blinking alarm lights
			local on = math.floor(now * 3) % 2 == 0
			for _, l in job.lights do
				l.Transparency = if on then 0 else 0.85
				local pl = l:FindFirstChildOfClass("PointLight")
				if pl then
					pl.Enabled = on
				end
			end
			-- the drill: works while somebody stays close
			if job.drillModel and job.drill < 1 then
				local vault = job.room.cf * CFrame.new(job.room.hx - 9, 3, job.room.hz - 3)
				local close = {}
				for _, player in Players:GetPlayers() do
					local root = Util.root(player)
					if root and (root.Position - vault.Position).Magnitude <= B.DrillRange then
						table.insert(close, player)
					end
				end
				local sparks = job.drillModel:FindFirstChild("Sparks", true) :: ParticleEmitter?
				if #close > 0 then
					job.drill = math.min(1, job.drill + dt / B.DrillTime)
					if sparks then
						sparks.Enabled = true
					end
					if job.drillSound and not job.drillSound.IsPlaying then
						job.drillSound:Play()
					end
				else
					if sparks then
						sparks.Enabled = false
					end
					if job.drillSound then
						job.drillSound:Pause()
					end
				end
				for _, player in playersIn(job, 4) do
					if #close > 0 then
						setTask(player, "Drilling the vault: stay close", job.drill)
					else
						setTask(player, "The drill stopped: get back to the vault", job.drill)
					end
				end
				if job.drill >= 1 then
					openVault(job, job.room.hx - 9)
				end
			end
			-- staying too long brings the heavy squad
			if job.cfg.StarsIfYouStay and now - job.alarmAt > job.cfg.StayTime then
				for player in job.heisters do
					local root = Util.root(player)
					if root and not job.escalated[player] and Util.inRoom(job.room, root.Position, 6) then
						job.escalated[player] = true
						Wanted.atLeast(player, job.cfg.StarsIfYouStay, "SWAT is on the way!")
					end
				end
			end
			if now > job.endsAt then
				finish(job)
			end
		elseif job.state == "cooldown" and now > job.readyAt then
			reset(job)
		end
	end

	-- loot gets paid out once the police lose you
	for _, player in Players:GetPlayers() do
		local bag = bags[player]
		local root = Util.root(player)
		local stars = Wanted.getLevel(player)
		local inside = false
		if root then
			for _, job in jobs do
				if job.state == "active" and Util.inRoom(job.room, root.Position, 4) then
					inside = true
				end
			end
		end
		if bag and bag.value > 0 then
			if stars == 0 and root and now - bag.lastLoot > 2 and not Health.isArrested(player) then
				payout(player)
			elseif not inside then
				setTask(player, "Lose the police to get paid", -1)
			end
		elseif not inside and player:GetAttribute("HeistTask") ~= nil then
			setTask(player, nil)
		end
	end
end

function Heists.start()
	-- (towns out on the island appear a little later; they're picked up too)
	Util.eachRoom({ "Bank" }, setupBank)
	Util.eachRoom({ "Jewelry", "Jewelry Store" }, function(room)
		setupJewelry(room, 1)
	end)
	Util.eachRoom({ "Watch", "Watch Store" }, function(room)
		setupJewelry(room, J.WatchShare)
	end)
	Util.eachRoom({ "Convenience", "Convenience Store" }, setupRegister)
	task.delay(5, function()
		print(("[Heists] %d places to rob"):format(#jobs))
	end)

	-- dying spills the bag; getting arrested loses it
	local function onCharacter(player: Player, character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if not humanoid then
			return
		end
		humanoid.Died:Connect(function()
			local bag = bags[player]
			local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if bag and bag.value > 0 then
				local spill = math.floor(bag.value * Economy.SpillOnDeath)
				if root and spill > 0 then
					local piles = math.clamp(math.floor(spill / 2500), 1, 6)
					for _ = 1, piles do
						Pickups.drop("Cash", root.Position, math.floor(spill / piles))
					end
				end
				clearBag(player)
				Util.toast(player, "You dropped the loot", rgb(255, 150, 150))
			end
			setTask(player, nil)
		end)
	end
	local function hook(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
		player:GetAttributeChangedSignal("Arrested"):Connect(function()
			if player:GetAttribute("Arrested") then
				local bag = bags[player]
				if bag and bag.value > 0 then
					Util.toast(
						player,
						"The police took the loot (" .. Economy.money(bag.value) .. ")",
						rgb(140, 180, 255)
					)
				end
				clearBag(player)
			end
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, player in Players:GetPlayers() do
		hook(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		bags[player] = nil
		for _, job in jobs do
			job.heisters[player] = nil
		end
	end)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.1)
			local now = os.clock()
			local ok, err = pcall(step, now - last, now)
			last = now
			if not ok then
				warn("[Heists] " .. tostring(err))
			end
		end
	end)
end

return Heists
