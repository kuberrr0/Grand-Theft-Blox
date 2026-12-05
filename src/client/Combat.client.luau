-- Fighting, on your side: picking weapons, aiming, shooting, reloading,
-- swinging, throwing, and the on-screen bits that go with them.
--
-- Controls (on foot):
--   1-9, 0   pick a weapon (in the order on the weapon bar)
--   Q        next weapon          X   put it away (fists)
--   Left click   shoot / swing / throw (hold for automatic weapons)
--   Right click  aim (zooms in, steadier shots; scope on the sniper rifle)
--   R        reload               G   throw a grenade without switching
-- With a gun out the camera goes over your shoulder and the mouse steers
-- your aim, like most third-person shooters.
-- In a car: hold right click to aim out of the window at the mouse
-- pointer, left click to shoot.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared:WaitForChild("Weapons"))
local Fx = require(script.Parent:WaitForChild("CombatFx"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local weaponRemote = remotes:WaitForChild("Weapon") :: RemoteEvent
local hitRemote = remotes:WaitForChild("HitConfirm") :: RemoteEvent
local fxRemote = remotes:WaitForChild("CombatFx") :: RemoteEvent
local damagedRemote = remotes:WaitForChild("Damaged") :: RemoteEvent

local rgb = Color3.fromRGB
local BASE_FOV = 70
local HIP_OFFSET = Vector3.new(2.4, 0.7, 0)
local AIM_OFFSET = Vector3.new(1.7, 0.5, 0)

-- State --------------------------------------------------------------------------------

type Ammo = { mag: number, reserve: number }
local owned: { string } = { "Fists" }
local ammo: { [string]: Ammo } = {}
local equipped = "Fists"
local lastFire = 0
local reloadingUntil = 0
local reloadLength = 1
local aimHeld = false
local fireHeld = false
local bloom = 0
local recoilPitch = 0
local recoilYaw = 0
local combat = false
local fovOwned = false
local savedC0: { [Motor6D]: CFrame } = {}

local function character(): (Model?, Humanoid?, BasePart?)
	local c = player.Character
	local h = c and c:FindFirstChildOfClass("Humanoid")
	local r = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not c or not h or not r or h.Health <= 0 then
		return nil, nil, nil
	end
	return c, h, r
end

local function currentDef()
	return Weapons.get(equipped)
end

-- HUD ------------------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "CombatHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 2
gui.Parent = player:WaitForChild("PlayerGui")

local function make(class: string, parent: Instance, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function corner(parent: Instance, r: number)
	make("UICorner", parent, { CornerRadius = UDim.new(0, r) })
end

-- crosshair: four ticks that spread apart with your aim, and a dot
local cross = make("Frame", gui, {
	Name = "Crosshair",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	Visible = false,
})
local ticks = {}
for i = 1, 4 do
	local vertical = i <= 2
	local t = make("Frame", cross, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = if vertical then UDim2.fromOffset(2, 9) else UDim2.fromOffset(9, 2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	})
	make("UIStroke", t, { Color = Color3.new(0, 0, 0), Transparency = 0.5, Thickness = 1 })
	ticks[i] = t
end
local dot = make("Frame", cross, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(3, 3),
	BackgroundColor3 = Color3.new(1, 1, 1),
	BorderSizePixel = 0,
})
corner(dot, 2)

-- hit marker: an X that flashes when you hit someone
local hitMarker = make("Frame", gui, {
	Name = "HitMarker",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(26, 26),
	BackgroundTransparency = 1,
	Visible = false,
})
local hitBars = {}
for i, rot in { 45, -45 } do
	hitBars[i] = make("Frame", hitMarker, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(3, 26),
		Rotation = rot,
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
	})
end
-- the middle of the X is see-through so you can still aim
make("Frame", hitMarker, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(10, 10),
	BackgroundTransparency = 1,
})

-- sniper scope
local scope = make("Frame", gui, {
	Name = "Scope",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 5,
})
do
	local ring = make("Frame", scope, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.82, 0.82),
		BackgroundTransparency = 1,
		ZIndex = 5,
	})
	make("UIAspectRatioConstraint", ring, { AspectRatio = 1 })
	corner(ring, 9999)
	make("UIStroke", ring, { Color = Color3.new(0, 0, 0), Thickness = 4000, Transparency = 0 })
	make(
		"Frame",
		ring,
		{
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0, 1),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 5,
		}
	)
	make(
		"Frame",
		ring,
		{
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			ZIndex = 5,
		}
	)
	local red = make(
		"Frame",
		ring,
		{
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(4, 4),
			BackgroundColor3 = rgb(255, 40, 40),
			BorderSizePixel = 0,
			ZIndex = 6,
		}
	)
	corner(red, 2)
end

-- weapon card under the cash, top right
local card = make("Frame", gui, {
	Name = "Weapon",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -20, 0, 100),
	Size = UDim2.fromOffset(240, 62),
	BackgroundColor3 = rgb(14, 14, 18),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
})
corner(card, 10)
make("UIStroke", card, { Color = Color3.new(1, 1, 1), Transparency = 0.85, Thickness = 1 })
local weaponName = make("TextLabel", card, {
	Position = UDim2.fromOffset(14, 7),
	Size = UDim2.new(1, -28, 0, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = rgb(200, 200, 210),
	Text = "FISTS",
})
local ammoLabel = make("TextLabel", card, {
	Position = UDim2.fromOffset(14, 24),
	Size = UDim2.new(1, -28, 0, 32),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 28,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.new(1, 1, 1),
	RichText = true,
	Text = "",
})
local reloadBar = make("Frame", card, {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 0, 1, 0),
	Size = UDim2.new(0, 0, 0, 3),
	BackgroundColor3 = rgb(255, 205, 50),
	BorderSizePixel = 0,
})
local reloadText = make("TextLabel", card, {
	Position = UDim2.fromOffset(14, 28),
	Size = UDim2.fromOffset(120, 24),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = rgb(255, 205, 50),
	Text = "",
})

-- weapon bar (shows for a moment when you switch)
local strip = make("Frame", gui, {
	Name = "WeaponBar",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -20, 0, 170),
	Size = UDim2.fromOffset(240, 34),
	BackgroundTransparency = 1,
})
make("UIListLayout", strip, {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local stripToken = 0

-- red wedges pointing at whoever hurt you
local hurtRing = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
})

-- grenade throw preview
local arcDots: { Part } = {}
for i = 1, 18 do
	local p = Instance.new("Part")
	p.Name = "Arc"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.35, 0.35, 0.35)
	p.Material = Enum.Material.Neon
	p.Color = rgb(255, 230, 120)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = Fx.folder()
	arcDots[i] = p
end

-- Loadout from the server ----------------------------------------------------------------

local function showStrip()
	for _, child in strip:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	for i, id in owned do
		local def = Weapons.get(id)
		local on = id == equipped
		local slot = make("Frame", strip, {
			LayoutOrder = i,
			Size = UDim2.fromOffset(if on then 72 else 28, 30),
			BackgroundColor3 = if on then rgb(255, 205, 50) else rgb(14, 14, 18),
			BackgroundTransparency = if on then 0.05 else 0.3,
			BorderSizePixel = 0,
		})
		corner(slot, 6)
		make("TextLabel", slot, {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			TextSize = 12,
			TextColor3 = if on then rgb(20, 20, 20) else Color3.new(1, 1, 1),
			Text = if on then (if def then string.upper(def.Name) else id) else tostring(i % 10),
			TextScaled = on,
		})
	end
	strip.Visible = true
	stripToken += 1
	local token = stripToken
	task.delay(2.5, function()
		if token == stripToken then
			strip.Visible = false
		end
	end)
end

local function syncLoadout(force: boolean?)
	local raw = player:GetAttribute("Loadout")
	if type(raw) ~= "string" then
		return
	end
	local ok, list = pcall(HttpService.JSONDecode, HttpService, raw)
	if not ok or type(list) ~= "table" then
		return
	end
	local recentlyFired = os.clock() - lastFire < 0.4
	local newOwned = {}
	for _, item in list do
		table.insert(newOwned, item.id)
		local a = ammo[item.id]
		if not a or force or not recentlyFired or item.id ~= equipped then
			ammo[item.id] = { mag = item.mag, reserve = item.reserve }
		else
			-- keep our own count while shooting (it's ahead of the server's)
			a.reserve = item.reserve
			a.mag = math.min(a.mag, item.mag)
		end
	end
	local grew = #newOwned > #owned
	owned = newOwned
	if grew then
		showStrip()
	end
end
player:GetAttributeChangedSignal("Loadout"):Connect(function()
	syncLoadout(false)
end)
player:GetAttributeChangedSignal("Equipped"):Connect(function()
	local server = player:GetAttribute("Equipped")
	if type(server) == "string" and os.clock() - lastFire > 0.5 then
		equipped = server
	end
end)
syncLoadout(true)

-- Arms -------------------------------------------------------------------------------------

local function shoulder(c: Model, side: string): Motor6D?
	local upper = c:FindFirstChild(side .. "UpperArm")
	return upper and upper:FindFirstChild(side .. "Shoulder") :: Motor6D?
end

local function restoreArms()
	for joint, c0 in savedC0 do
		if joint.Parent then
			joint.C0 = c0
		end
	end
	table.clear(savedC0)
end

local function poseArms(c: Model, pitch: number, twoHanded: boolean)
	local right = shoulder(c, "Right")
	local left = shoulder(c, "Left")
	if right then
		savedC0[right] = savedC0[right] or right.C0
		right.C0 = savedC0[right] * CFrame.Angles(pitch, 0, 0)
	end
	if left and twoHanded then
		savedC0[left] = savedC0[left] or left.C0
		left.C0 = savedC0[left] * CFrame.Angles(math.rad(78) + pitch, 0, math.rad(38))
	end
end

-- Actions -----------------------------------------------------------------------------------

local function equip(id: string)
	if id == equipped or not table.find(owned, id) then
		return
	end
	local _, humanoid = character()
	if not humanoid then
		return
	end
	equipped = id
	reloadingUntil = 0
	restoreArms()
	weaponRemote:FireServer("Equip", id)
	showStrip()
end

local function cycle(step: number)
	local i = table.find(owned, equipped) or 1
	equip(owned[(i - 1 + step) % #owned + 1])
end

local function isReloading(): boolean
	return os.clock() < reloadingUntil
end

local function startReload()
	local def = currentDef()
	local a = ammo[equipped]
	if not def or not Weapons.isGun(equipped) or not a or isReloading() then
		return
	end
	if a.mag >= def.Mag or a.reserve <= 0 then
		return
	end
	reloadLength = def.Reload
	reloadingUntil = os.clock() + def.Reload
	weaponRemote:FireServer("Reload", equipped)
	local _, _, root = character()
	if root then
		Fx.sound(Weapons.Sounds.Reload, root, 0.6, 0.9, 60)
		task.delay(def.Reload * 0.7, function()
			if isReloading() then
				Fx.sound(Weapons.Sounds.Reload, root, 0.6, 1.3, 60)
			end
		end)
	end
end

local function blocked(): boolean
	if player:GetAttribute("ShopOpen") or player:GetAttribute("Arrested") then
		return true
	end
	local pg = player:FindFirstChild("PlayerGui")
	local map = pg and pg:FindFirstChild("CityMap") :: ScreenGui?
	return map ~= nil and map.Enabled
end

local function seatedCar(humanoid: Humanoid): Model?
	local seat = humanoid.SeatPart
	return if seat and seat.Parent and seat.Parent:IsA("Model") then seat.Parent else nil
end

local function currentSpread(def, humanoid: Humanoid, root: BasePart): number
	local aiming = aimHeld
	local s = if aiming then def.Spread[2] else def.Spread[1]
	local speed = Vector3.new(root.AssemblyLinearVelocity.X, 0, root.AssemblyLinearVelocity.Z).Magnitude
	if humanoid.SeatPart then
		s += 1.2
	elseif speed > 3 then
		s += if aiming then 0.7 else 1.6
	end
	if humanoid.FloorMaterial == Enum.Material.Air and not humanoid.SeatPart then
		s += 2.5
	end
	return s + bloom * (if aiming then 0.45 else 1)
end

local function aimRay(): Ray?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	if combat then
		local vp = camera.ViewportSize
		return camera:ViewportPointToRay(vp.X / 2, vp.Y / 2)
	end
	local m = UserInputService:GetMouseLocation()
	return camera:ViewportPointToRay(m.X, m.Y)
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function shotKind(part: BasePart): string
	local node: Instance? = part
	for _ = 1, 5 do
		if not node then
			break
		end
		if node:IsA("Model") then
			if node:FindFirstChildOfClass("Humanoid") then
				return "flesh"
			end
			if node:GetAttribute("IsVehicle") then
				return "metal"
			end
		end
		node = node.Parent
	end
	return if part.Material == Enum.Material.Glass then "glass" else "wall"
end

local function fireGun(def, c: Model, humanoid: Humanoid, root: BasePart)
	local now = os.clock()
	if now - lastFire < 1 / def.FireRate or isReloading() then
		return
	end
	local a = ammo[equipped]
	if not a or a.mag <= 0 then
		lastFire = now
		Fx.uiSound(Weapons.Sounds.Empty, 0.6, 1)
		if a and a.reserve > 0 then
			startReload()
		end
		return
	end
	local ray = aimRay()
	if not ray then
		return
	end
	lastFire = now
	local ignore: { Instance } = { c, Fx.folder() }
	local car = seatedCar(humanoid)
	if car then
		table.insert(ignore, car)
	end
	local serverFx = Workspace:FindFirstChild("CombatFx")
	if serverFx then
		table.insert(ignore, serverFx)
	end
	rayParams.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * def.Range * 1.2, rayParams)
	local target = if hit then hit.Position else ray.Origin + ray.Direction * def.Range
	local muzzle = Fx.muzzleOf(c)
	local origin = if muzzle then muzzle.WorldPosition else root.Position + Vector3.new(0, 1.5, 0)
	local aimDir = target - origin
	if aimDir.Magnitude < 1.5 or aimDir.Unit:Dot(ray.Direction) < 0.2 then
		aimDir = ray.Direction
	end
	local spread = currentSpread(def, humanoid, root)
	local dirs = {}
	local points = {}
	local kinds = {}
	for i = 1, def.Pellets or 1 do
		local dir = Weapons.spread(aimDir, spread, math.random(), math.random())
		dirs[i] = dir
		local r = Workspace:Raycast(origin, dir * def.Range, rayParams)
		points[i] = if r then r.Position else origin + dir * def.Range
		kinds[i] = if r then shotKind(r.Instance) else "none"
	end
	weaponRemote:FireServer("Fire", equipped, origin, dirs)
	a.mag -= 1
	Fx.shot(c, equipped, origin, points, kinds, true)
	-- kick
	local kick = def.Recoil * (if aimHeld then 0.55 else 1)
	recoilPitch += kick
	recoilYaw += (math.random() - 0.5) * kick * 0.5
	bloom = math.min(bloom + (if def.Auto then 0.3 else 0.9), 4)
	if a.mag <= 0 and a.reserve > 0 then
		task.delay(0.3, startReload)
	end
end

local function swing(def, c: Model, humanoid: Humanoid)
	local now = os.clock()
	if now - lastFire < 1 / def.FireRate or humanoid.SeatPart then
		return
	end
	lastFire = now
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
	weaponRemote:FireServer("Melee", equipped, look)
	Fx.swing(c, equipped)
end

local function throwVelocity(def): Vector3
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
	local dir = (look + Vector3.new(0, 0.28, 0)).Unit
	return dir * def.ThrowSpeed * (if aimHeld then 1 else 0.8)
end

local function throw(c: Model, humanoid: Humanoid)
	local def = Weapons.get("Grenade")
	local a = ammo.Grenade
	local now = os.clock()
	if not def or not a or a.mag <= 0 or now - lastFire < 1 or humanoid.SeatPart then
		return
	end
	lastFire = now
	a.mag -= 1
	weaponRemote:FireServer("Throw", "Grenade", throwVelocity(def))
	Fx.swing(c, "Grenade")
end

local function attack()
	local c, humanoid, root = character()
	local def = currentDef()
	if not c or not humanoid or not root or not def or blocked() then
		return
	end
	if def.Class == "melee" then
		swing(def, c, humanoid)
	elseif def.Class == "throwable" then
		throw(c, humanoid)
	else
		-- from a car you can only shoot while aiming
		if humanoid.SeatPart and not aimHeld then
			return
		end
		fireGun(def, c, humanoid, root)
	end
end

-- Input --------------------------------------------------------------------------------------

local NUMBER_KEYS = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.Four] = 4,
	[Enum.KeyCode.Five] = 5,
	[Enum.KeyCode.Six] = 6,
	[Enum.KeyCode.Seven] = 7,
	[Enum.KeyCode.Eight] = 8,
	[Enum.KeyCode.Nine] = 9,
	[Enum.KeyCode.Zero] = 10,
}

UserInputService.InputBegan:Connect(function(input, processed)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
		if processed and not combat then
			return
		end
		fireHeld = true
		attack()
		return
	end
	if t == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		aimHeld = true
		return
	end
	if processed then
		return
	end
	local n = NUMBER_KEYS[input.KeyCode]
	if n and owned[n] then
		equip(owned[n])
	elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.DPadRight then
		cycle(1)
	elseif input.KeyCode == Enum.KeyCode.DPadLeft then
		cycle(-1)
	elseif input.KeyCode == Enum.KeyCode.X then
		equip("Fists")
	elseif input.KeyCode == Enum.KeyCode.R then
		startReload()
	elseif input.KeyCode == Enum.KeyCode.G then
		local c, humanoid = character()
		if c and humanoid and not blocked() then
			throw(c, humanoid)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
		fireHeld = false
	elseif t == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
		aimHeld = false
	end
end)

-- Hits and hurts -------------------------------------------------------------------------------

local hitToken = 0
hitRemote.OnClientEvent:Connect(function(killed: boolean, headshot: boolean)
	hitToken += 1
	local token = hitToken
	local color = if killed then rgb(255, 60, 60) elseif headshot then rgb(255, 205, 50) else Color3.new(1, 1, 1)
	for _, bar in hitBars do
		bar.BackgroundColor3 = color
	end
	hitMarker.Size = UDim2.fromOffset(if killed then 34 else 24, if killed then 34 else 24)
	hitMarker.Visible = true
	Fx.uiSound(Weapons.Sounds.Hit, if killed then 0.7 else 0.4, if killed then 0.8 else 1.4)
	task.delay(if killed then 0.35 else 0.15, function()
		if token == hitToken then
			hitMarker.Visible = false
		end
	end)
end)

damagedRemote.OnClientEvent:Connect(function(from: Vector3?, amount: number)
	local camera = Workspace.CurrentCamera
	local _, _, root = character()
	if not from or not camera or not root or (amount or 0) <= 0 then
		return
	end
	local to = from - root.Position
	local look = camera.CFrame.LookVector
	local angle = math.atan2(to.X, -to.Z) - math.atan2(look.X, -look.Z)
	local wedge = make("Frame", hurtRing, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(70, 10),
		BackgroundColor3 = rgb(230, 30, 30),
		BorderSizePixel = 0,
		Rotation = math.deg(angle),
		Position = UDim2.fromOffset(math.sin(angle) * 120, -math.cos(angle) * 120),
	})
	corner(wedge, 5)
	TweenService:Create(wedge, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	task.delay(1.3, function()
		wedge:Destroy()
	end)
end)

-- Everyone else's shots and swings
fxRemote.OnClientEvent:Connect(function(kind: string, a, b, c, d, e)
	if kind == "Shot" then
		if a == player.Character then
			return
		end
		Fx.shot(a, b, c, d or {}, e or {}, false)
	elseif kind == "Reload" then
		local root = a and a:FindFirstChild("HumanoidRootPart")
		if root then
			Fx.sound(Weapons.Sounds.Reload, root, 0.5, 1, 60)
		end
	elseif kind == "Swing" then
		if a ~= player.Character then
			Fx.swing(a, b)
		end
	elseif kind == "Boom" then
		Fx.boom(a, b)
	end
end)

-- Every frame ------------------------------------------------------------------------------------

local function setCombat(on: boolean, humanoid: Humanoid?)
	if on == combat then
		return
	end
	combat = on
	if not on then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		if humanoid then
			humanoid.AutoRotate = true
			humanoid.CameraOffset = Vector3.zero
		end
		restoreArms()
	end
end

local function fmt(n: number): string
	return tostring(math.max(0, math.floor(n)))
end

local function updateHud(def, humanoid: Humanoid?, root: BasePart?, dt: number)
	-- weapon card
	weaponName.Text = if def then string.upper(def.Name) else "FISTS"
	local a = ammo[equipped]
	if not def or def.Class == "melee" then
		ammoLabel.Text = ""
	elseif def.Class == "throwable" then
		ammoLabel.Text = "x" .. fmt(a and a.mag or 0)
	else
		local mag = a and a.mag or 0
		local low = mag <= math.max(1, math.floor(def.Mag * 0.25))
		ammoLabel.Text = string.format(
			'<font color="%s">%s</font><font size="18" color="#9a9aa6">  /  %s</font>',
			if low then "#ff5a5a" else "#ffffff",
			fmt(mag),
			fmt(a and a.reserve or 0)
		)
	end
	card.Visible = #owned > 1 or equipped ~= "Fists"
	if isReloading() then
		local p = 1 - (reloadingUntil - os.clock()) / reloadLength
		reloadBar.Size = UDim2.new(math.clamp(p, 0, 1), 0, 0, 3)
		reloadText.Text = "RELOADING"
	else
		reloadBar.Size = UDim2.new(0, 0, 0, 3)
		local empty = def and Weapons.isGun(equipped) and a and a.mag <= 0
		reloadText.Text = if empty then (if a and a.reserve > 0 then "PRESS R" else "NO AMMO") else ""
	end

	-- crosshair
	local camera = Workspace.CurrentCamera
	local showCross = def ~= nil
		and humanoid ~= nil
		and (combat or (humanoid.SeatPart ~= nil and aimHeld and Weapons.isGun(equipped)))
	local scoped = combat and aimHeld and def ~= nil and def.Scope == true
	scope.Visible = scoped
	cross.Visible = showCross and not scoped and (def :: any).Class ~= "throwable"
	if cross.Visible and camera and humanoid and root then
		if not combat then
			local m = UserInputService:GetMouseLocation()
			cross.Position = UDim2.fromOffset(m.X, m.Y)
		else
			cross.Position = UDim2.fromScale(0.5, 0.5)
		end
		local spread = currentSpread(def, humanoid, root)
		local px = math.tan(math.rad(spread)) * camera.ViewportSize.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)))
		local gap = math.clamp(px, 4, 120) + 3
		ticks[1].Position = UDim2.fromOffset(0, -gap)
		ticks[2].Position = UDim2.fromOffset(0, gap)
		ticks[3].Position = UDim2.fromOffset(-gap, 0)
		ticks[4].Position = UDim2.fromOffset(gap, 0)
	end
	hitMarker.Position = cross.Position
	bloom = math.max(0, bloom - dt * (if fireHeld then 1.2 else 4))
end

local function updateArc(show: boolean, root: BasePart?)
	local def = Weapons.get("Grenade")
	if not show or not root or not def then
		for _, p in arcDots do
			p.Transparency = 1
		end
		return
	end
	local v = throwVelocity(def)
	local start = root.Position + Vector3.new(0, 2, 0) + Vector3.new(v.X, 0, v.Z).Unit * 2
	local g = Vector3.new(0, -Workspace.Gravity, 0)
	for i, p in arcDots do
		local t = i * 0.07
		p.Position = start + v * t + 0.5 * g * t * t
		p.Transparency = 0.15 + i * 0.04
	end
end

RunService:BindToRenderStep("CombatCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = Workspace.CurrentCamera
	local c, humanoid, root = character()
	local def = currentDef()
	local wantCombat = c ~= nil
		and humanoid ~= nil
		and humanoid.SeatPart == nil
		and def ~= nil
		and def.Class ~= "melee"
		and not blocked()
	setCombat(wantCombat, humanoid)

	if combat and camera and humanoid and root and c then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		humanoid.AutoRotate = false
		local look = camera.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		if flat.Magnitude > 0.05 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat.Unit)
		end
		local scoped = aimHeld and def and def.Scope
		local offsetGoal = if scoped then Vector3.new(0, 0.5, 0) elseif aimHeld then AIM_OFFSET else HIP_OFFSET
		humanoid.CameraOffset = humanoid.CameraOffset:Lerp(offsetGoal, math.min(1, dt * 12))
		local fovGoal = if aimHeld and def then (def.AimFov or 55) else BASE_FOV
		camera.FieldOfView += (fovGoal - camera.FieldOfView) * math.min(1, dt * 14)
		fovOwned = true
		-- arms follow your aim up and down
		if Weapons.isGun(equipped) then
			poseArms(c, math.asin(math.clamp(look.Y, -0.95, 0.95)), def.Class ~= "pistol")
		end
		-- slower while aiming
		humanoid.WalkSpeed = if aimHeld then 10 else 16
	else
		if fovOwned and camera then
			camera.FieldOfView += (BASE_FOV - camera.FieldOfView) * math.min(1, dt * 14)
			if math.abs(camera.FieldOfView - BASE_FOV) < 0.3 then
				camera.FieldOfView = BASE_FOV
				fovOwned = false
			end
		end
		if
			humanoid
			and humanoid.WalkSpeed == 10
			and humanoid.SeatPart == nil
			and not player:GetAttribute("Arrested")
		then
			humanoid.WalkSpeed = 16
		end
	end

	-- recoil: nudge the camera up a bit at a time
	if camera and (recoilPitch > 0.01 or math.abs(recoilYaw) > 0.01) then
		local k = math.min(1, dt * 22)
		local p, y = recoilPitch * k, recoilYaw * k
		recoilPitch -= p
		recoilYaw -= y
		camera.CFrame *= CFrame.Angles(math.rad(p), math.rad(y), 0)
	end
	if camera then
		Fx.stepShake(dt, camera)
	end

	-- automatic fire while the button is held
	if fireHeld and def and def.Auto then
		attack()
	end

	updateArc(combat and aimHeld and equipped == "Grenade", root)
	updateHud(def, humanoid, root, dt)
end)

-- Start fresh after a respawn
player.CharacterAdded:Connect(function(c)
	table.clear(savedC0)
	equipped = "Fists"
	reloadingUntil = 0
	fireHeld = false
	aimHeld = false
	combat = false
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local humanoid = c:WaitForChild("Humanoid") :: Humanoid
	humanoid.Died:Connect(function()
		fireHeld = false
		aimHeld = false
	end)
	syncLoadout(true)
end)
