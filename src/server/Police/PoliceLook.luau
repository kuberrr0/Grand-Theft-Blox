-- How the police look: officers in navy uniforms with caps and badges
-- (tactical vests and helmets at 4+ stars), and the patrol cars' paint
-- job, light bar and push bar. The light bars flash on your screen (see
-- Client/CombatFx).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local VehicleTypes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("VehicleTypes"))

local PoliceLook = {}

local rgb = Color3.fromRGB
local NAVY = rgb(28, 40, 72)
local DARK_NAVY = rgb(20, 24, 38)
local TACTICAL = rgb(34, 37, 42)
local GOLD = rgb(212, 175, 55)
local BLACK = rgb(22, 22, 25)
local PLASTIC = Enum.Material.SmoothPlastic

local SKIN = {
	rgb(255, 220, 185),
	rgb(234, 184, 146),
	rgb(198, 134, 96),
	rgb(141, 85, 54),
	rgb(94, 60, 40),
}

local function glue(
	model: Model,
	to: BasePart,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?,
	name: string?
): Part
	local p = Instance.new("Part")
	p.Name = name or "Gear"
	p.Size = size
	p.CFrame = to.CFrame * offset
	p.Color = color
	p.Material = material or PLASTIC
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = to
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

-- A police officer (not yet in the world). heavy = riot gear.
function PoliceLook.officer(rng: Random, heavy: boolean): Model?
	local desc = Instance.new("HumanoidDescription")
	local skin = SKIN[rng:NextInteger(1, #SKIN)]
	local top = if heavy then TACTICAL else NAVY
	desc.HeadColor = skin
	desc.LeftArmColor = top
	desc.RightArmColor = top
	desc.TorsoColor = top
	desc.LeftLegColor = DARK_NAVY
	desc.RightLegColor = DARK_NAVY
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[Police] could not make an officer:", model)
		return nil
	end
	-- hands are skin coloured
	for _, name in { "LeftHand", "RightHand" } do
		local hand = model:FindFirstChild(name) :: BasePart?
		if hand then
			hand.Color = skin
		end
	end

	local head = model:FindFirstChild("Head") :: BasePart?
	local upper = model:FindFirstChild("UpperTorso") :: BasePart?
	local lower = model:FindFirstChild("LowerTorso") :: BasePart?
	if head then
		local hy = head.Size.Y / 2
		if heavy then
			glue(
				model,
				head,
				Vector3.new(1.4, 0.75, 1.45),
				CFrame.new(0, hy - 0.05, 0.05),
				BLACK,
				Enum.Material.Plastic,
				"Helmet"
			)
			glue(
				model,
				head,
				Vector3.new(1.2, 0.35, 0.08),
				CFrame.new(0, hy - 0.45, -0.7),
				rgb(40, 50, 60),
				Enum.Material.Glass,
				"Visor"
			).Transparency =
				0.4
		else
			glue(model, head, Vector3.new(1.3, 0.45, 1.3), CFrame.new(0, hy + 0.12, 0), NAVY, PLASTIC, "Cap")
			glue(
				model,
				head,
				Vector3.new(1.25, 0.08, 0.7),
				CFrame.new(0, hy - 0.05, -0.75) * CFrame.Angles(math.rad(-8), 0, 0),
				BLACK,
				PLASTIC,
				"Brim"
			)
			glue(
				model,
				head,
				Vector3.new(0.3, 0.25, 0.06),
				CFrame.new(0, hy + 0.15, -0.66),
				GOLD,
				Enum.Material.Metal,
				"CapBadge"
			)
		end
	end
	if upper then
		local s = upper.Size
		if heavy then
			local vest = glue(
				model,
				upper,
				s + Vector3.new(0.2, -0.15, 0.3),
				CFrame.new(0, -0.05, 0),
				rgb(48, 54, 44),
				Enum.Material.Fabric,
				"Vest"
			)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Back
			gui.PixelsPerStud = 40
			gui.LightInfluence = 0.6
			gui.Parent = vest
			local label = Instance.new("TextLabel")
			label.Size = UDim2.fromScale(1, 0.5)
			label.Position = UDim2.fromScale(0, 0.2)
			label.BackgroundTransparency = 1
			label.Text = "POLICE"
			label.TextScaled = true
			label.Font = Enum.Font.GothamBlack
			label.TextColor3 = rgb(235, 235, 235)
			label.Parent = gui
		else
			glue(
				model,
				upper,
				Vector3.new(0.3, 0.36, 0.06),
				CFrame.new(-0.45, 0.25, -s.Z / 2 - 0.03),
				GOLD,
				Enum.Material.Metal,
				"Badge"
			)
			glue(
				model,
				upper,
				Vector3.new(0.5, 0.12, 0.06),
				CFrame.new(0.45, 0.35, -s.Z / 2 - 0.03),
				rgb(200, 200, 205),
				PLASTIC,
				"NameTag"
			)
		end
	end
	if lower then
		local s = lower.Size
		glue(
			model,
			lower,
			Vector3.new(s.X + 0.12, 0.3, s.Z + 0.12),
			CFrame.new(0, s.Y / 2 - 0.15, 0),
			BLACK,
			Enum.Material.Leather,
			"Belt"
		)
		glue(
			model,
			lower,
			Vector3.new(0.3, 0.5, 0.45),
			CFrame.new(s.X / 2 + 0.12, 0, 0),
			BLACK,
			Enum.Material.Leather,
			"Holster"
		)
	end

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.BreakJointsOnDeath = false
	end
	model.Name = "Officer"
	model:SetAttribute("NpcKind", "Cop")
	return model
end

-- Two officers sitting in a patrol car (just for looks)
function PoliceLook.crew(model: Model, chassis: BasePart, spec, rng: Random): Model
	local crew = Instance.new("Model")
	crew.Name = "Crew"
	local seatTop = VehicleTypes.roofTop(spec) - 3.5
	local sz = spec.HoodEnd + spec.Windshield + 1.2
	local base = chassis.CFrame * CFrame.new(0, -0.55, 0)
	for _, x in { -spec.Width * 0.21, spec.Width * 0.21 } do
		local skin = SKIN[rng:NextInteger(1, #SKIN)]
		local function box(size: Vector3, at: Vector3, color: Color3)
			local p = Instance.new("Part")
			p.Size = size
			p.CFrame = base * CFrame.new(at)
			p.Color = color
			p.Material = PLASTIC
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			p.CollisionGroup = "Car"
			p.Anchored = true
			p.Parent = crew
		end
		box(Vector3.new(1.9, 2, 1), Vector3.new(x, seatTop + 1, sz + 0.2), NAVY)
		box(Vector3.new(1.15, 1.15, 1.15), Vector3.new(x, seatTop + 2.78, sz + 0.2), skin)
		box(Vector3.new(1.25, 0.35, 1.25), Vector3.new(x, seatTop + 3.5, sz + 0.2), NAVY)
		box(Vector3.new(1.2, 0.08, 0.6), Vector3.new(x, seatTop + 3.35, sz - 0.5), BLACK)
		for _, ax in { -1.2, 1.2 } do
			box(Vector3.new(0.6, 0.6, 2), Vector3.new(x + ax, seatTop + 1.2, sz - 0.6), NAVY)
		end
	end
	for _, p in crew:GetChildren() do
		if p:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = chassis
			weld.Part1 = p
			weld.Parent = p
		end
	end
	crew.Parent = model
	for _, p in crew:GetChildren() do
		if p:IsA("BasePart") then
			p.Anchored = false
		end
	end
	return crew
end

-- Paint job, light bar, push bar and "POLICE" on the doors
function PoliceLook.decorateCar(model: Model, chassis: BasePart, spec)
	local bodyRoot = model:FindFirstChild("BodyRoot") :: BasePart?
	local anchor = bodyRoot or chassis
	local base = chassis.CFrame * CFrame.new(0, -0.55, 0)
	local L, W = spec.Length, spec.Width
	local rh, bh = spec.RideHeight, spec.BodyHeight
	local roofTop = VehicleTypes.roofTop(spec)
	local roofStart = spec.HoodEnd + spec.Windshield
	local roofMid = (roofStart + spec.RoofEnd) / 2
	local parts = Instance.new("Model")
	parts.Name = "Livery"
	parts.Parent = model

	local function box(name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = base * at
		p.Color = color
		p.Material = material or PLASTIC
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.CollisionGroup = "Car"
		p.Anchored = true
		p.Parent = parts
		return p
	end

	-- black doors with the word POLICE
	local doorLen = (spec.RoofEnd - spec.HoodEnd) * 0.95
	local doorZ = (spec.HoodEnd + spec.RoofEnd) / 2
	for _, side in { -1, 1 } do
		local door = box(
			"Door",
			Vector3.new(0.08, bh * 0.82, doorLen),
			CFrame.new(side * (W / 2 + 0.03), rh + bh * 0.5, doorZ),
			BLACK
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = if side > 0 then Enum.NormalId.Right else Enum.NormalId.Left
		gui.PixelsPerStud = 30
		gui.LightInfluence = 0.5
		gui.Parent = door
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(0.9, 0.6)
		label.Position = UDim2.fromScale(0.05, 0.2)
		label.BackgroundTransparency = 1
		label.Text = "POLICE"
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = rgb(245, 245, 245)
		label.Parent = gui
		-- a gold star on the front wing
		box(
			"Star",
			Vector3.new(0.06, 0.8, 0.8),
			CFrame.new(side * (W / 2 + 0.04), rh + bh * 0.55, spec.HoodEnd - 1.6) * CFrame.Angles(math.rad(45), 0, 0),
			GOLD,
			Enum.Material.Metal
		)
	end
	-- black hood stripe front and back
	box("Nose", Vector3.new(W * 0.98, 0.08, 0.9), CFrame.new(0, rh + bh + 0.02, -L / 2 + 1.1), BLACK)

	-- light bar
	local barY = roofTop + 0.05
	box("LightBarBase", Vector3.new(W * 0.72, 0.28, 1.05), CFrame.new(0, barY + 0.14, roofMid), BLACK)
	local red = box(
		"LightRed",
		Vector3.new(W * 0.33, 0.36, 0.85),
		CFrame.new(-W * 0.18, barY + 0.46, roofMid),
		rgb(255, 40, 40),
		Enum.Material.Neon
	)
	local blue = box(
		"LightBlue",
		Vector3.new(W * 0.33, 0.36, 0.85),
		CFrame.new(W * 0.18, barY + 0.46, roofMid),
		rgb(40, 90, 255),
		Enum.Material.Neon
	)
	for _, p in { red, blue } do
		local light = Instance.new("PointLight")
		light.Color = p.Color
		light.Range = 22
		light.Brightness = 0
		light.Shadows = false
		light.Parent = p
	end
	-- push bar
	box("PushBar", Vector3.new(W * 0.6, 1.1, 0.35), CFrame.new(0, rh + 0.75, -L / 2 - 0.25), BLACK, Enum.Material.Metal)
	for _, x in { -W * 0.22, W * 0.22 } do
		box(
			"PushBarUpright",
			Vector3.new(0.3, 1.5, 0.35),
			CFrame.new(x, rh + 0.9, -L / 2 - 0.25),
			BLACK,
			Enum.Material.Metal
		)
	end

	for _, p in parts:GetChildren() do
		if p:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = anchor
			weld.Part1 = p
			weld.Parent = p
			p.Anchored = false
		end
	end
	model:SetAttribute("Police", true)
	CollectionService:AddTag(model, "PoliceCar")
	CollectionService:AddTag(model, "PoliceLights")
end

return PoliceLook
