-- What each weapon looks like, built from parts (no imported meshes, so
-- it's all ours). Every weapon has an invisible "Handle" where your hand
-- holds it; the barrel points along -Z (forward) and +Y is up. A
-- "Muzzle" attachment marks the end of the barrel, where shots come from.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Weapons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Weapons"))

local WeaponModels = {}

local rgb = Color3.fromRGB
local METAL = Enum.Material.Metal
local PLASTIC = Enum.Material.SmoothPlastic
local WOOD = Enum.Material.Wood
local GUNMETAL = rgb(42, 44, 48)
local BLACK = rgb(24, 24, 27)
local STEEL = rgb(150, 155, 162)
local WALNUT = rgb(105, 66, 38)
local OLIVE = rgb(78, 86, 58)
local TAN = rgb(176, 150, 110)

local rad = math.rad

type Maker = {
	box: (self: Maker, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, name: string?) -> Part,
	cyl: (self: Maker, length: number, diameter: number, at: CFrame, color: Color3, material: Enum.Material?) -> Part,
	ball: (self: Maker, diameter: number, at: CFrame, color: Color3, material: Enum.Material?) -> Part,
	muzzle: (self: Maker, at: Vector3) -> (),
}

local function newMaker(model: Model, handle: BasePart): Maker
	local origin = handle.CFrame
	local function finish(p: BasePart, at: CFrame, color: Color3, material: Enum.Material?)
		p.CFrame = origin * at
		p.Color = color
		p.Material = material or PLASTIC
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Massless = true
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
	end
	local m = {}
	function m.box(_, size: Vector3, at: CFrame, color: Color3, material: Enum.Material?, name: string?): Part
		local p = Instance.new("Part")
		p.Size = size
		if name then
			p.Name = name
		end
		finish(p, at, color, material)
		return p
	end
	-- a cylinder lying along Z (like a barrel)
	function m.cyl(_, length: number, diameter: number, at: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(length, diameter, diameter)
		finish(p, at * CFrame.Angles(0, rad(90), 0), color, material)
		return p
	end
	function m.ball(_, diameter: number, at: CFrame, color: Color3, material: Enum.Material?): Part
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(diameter, diameter, diameter)
		finish(p, at, color, material)
		return p
	end
	function m.muzzle(_, at: Vector3)
		local a = Instance.new("Attachment")
		a.Name = "Muzzle"
		a.Position = at
		a.Parent = handle
	end
	return (m :: any) :: Maker
end

local P = CFrame.new

local BUILDERS: { [string]: (m: Maker) -> () } = {}

BUILDERS.Pistol = function(m)
	m:box(Vector3.new(0.3, 0.95, 0.5), P(0, -0.05, 0.08) * CFrame.Angles(rad(14), 0, 0), BLACK)
	m:box(Vector3.new(0.34, 0.36, 1.5), P(0, 0.56, -0.38), GUNMETAL, METAL)
	m:box(Vector3.new(0.3, 0.22, 1.2), P(0, 0.3, -0.45), BLACK)
	m:box(Vector3.new(0.08, 0.3, 0.42), P(0, 0.12, -0.3), BLACK)
	m:cyl(0.12, 0.16, P(0, 0.58, -1.16), STEEL, METAL)
	m:box(Vector3.new(0.08, 0.1, 0.08), P(0, 0.78, -1), BLACK)
	m:muzzle(Vector3.new(0, 0.58, -1.25))
end

BUILDERS.Revolver = function(m)
	m:box(Vector3.new(0.3, 0.95, 0.48), P(0, -0.08, 0.14) * CFrame.Angles(rad(18), 0, 0), WALNUT, WOOD)
	m:box(Vector3.new(0.3, 0.46, 0.75), P(0, 0.5, -0.15), STEEL, METAL)
	m:cyl(0.55, 0.5, P(0, 0.5, -0.32), STEEL, METAL)
	m:cyl(1.3, 0.24, P(0, 0.64, -1.1), STEEL, METAL)
	m:box(Vector3.new(0.1, 0.2, 0.36), P(0, 0.2, -0.25), STEEL, METAL)
	m:box(Vector3.new(0.06, 0.12, 0.08), P(0, 0.82, -1.65), STEEL, METAL)
	m:muzzle(Vector3.new(0, 0.64, -1.78))
end

BUILDERS.SMG = function(m)
	m:box(Vector3.new(0.3, 0.8, 0.42), P(0, -0.05, 0.06) * CFrame.Angles(rad(12), 0, 0), BLACK)
	m:box(Vector3.new(0.38, 0.55, 1.75), P(0, 0.5, -0.4), GUNMETAL, METAL)
	m:box(Vector3.new(0.26, 1.05, 0.36), P(0, -0.15, -0.7), BLACK)
	m:cyl(0.55, 0.2, P(0, 0.6, -1.5), BLACK, METAL)
	m:box(Vector3.new(0.18, 0.34, 0.9), P(0, 0.45, 0.85), BLACK)
	m:box(Vector3.new(0.12, 0.18, 0.4), P(0, 0.86, -0.3), BLACK)
	m:muzzle(Vector3.new(0, 0.6, -1.8))
end

BUILDERS.Shotgun = function(m)
	m:box(Vector3.new(0.3, 0.7, 0.4), P(0, -0.08, 0.2) * CFrame.Angles(rad(16), 0, 0), WALNUT, WOOD)
	m:box(Vector3.new(0.32, 0.6, 1.4), P(0, 0.28, 1.0) * CFrame.Angles(rad(-6), 0, 0), WALNUT, WOOD)
	m:box(Vector3.new(0.36, 0.52, 1.1), P(0, 0.5, -0.25), GUNMETAL, METAL)
	m:cyl(2.7, 0.24, P(0, 0.74, -2.1), GUNMETAL, METAL)
	m:cyl(2.2, 0.2, P(0, 0.48, -1.9), BLACK, METAL)
	m:box(Vector3.new(0.34, 0.32, 0.95), P(0, 0.48, -1.55), WALNUT, WOOD)
	m:box(Vector3.new(0.08, 0.1, 0.08), P(0, 0.9, -3.35), STEEL, METAL)
	m:muzzle(Vector3.new(0, 0.74, -3.5))
end

BUILDERS.Rifle = function(m)
	m:box(Vector3.new(0.28, 0.75, 0.4), P(0, -0.05, 0.05) * CFrame.Angles(rad(14), 0, 0), BLACK)
	m:box(Vector3.new(0.36, 0.6, 2.0), P(0, 0.5, -0.55), TAN)
	m:box(Vector3.new(0.34, 0.44, 1.3), P(0, 0.55, -2.15), BLACK)
	m:cyl(0.7, 0.16, P(0, 0.6, -3.1), BLACK, METAL)
	m:box(Vector3.new(0.24, 1.0, 0.4), P(0, -0.15, -0.85) * CFrame.Angles(rad(-12), 0, 0), BLACK)
	m:box(Vector3.new(0.28, 0.6, 1.15), P(0, 0.4, 1.0), TAN)
	m:box(Vector3.new(0.18, 0.24, 0.55), P(0, 0.92, -0.45), BLACK)
	m:box(Vector3.new(0.05, 0.12, 0.05), P(0, 1.08, -0.45), rgb(255, 60, 60), Enum.Material.Neon)
	m:muzzle(Vector3.new(0, 0.6, -3.5))
end

BUILDERS.Sniper = function(m)
	m:box(Vector3.new(0.28, 0.75, 0.4), P(0, -0.05, 0.1) * CFrame.Angles(rad(16), 0, 0), OLIVE)
	m:box(Vector3.new(0.32, 0.62, 1.5), P(0, 0.32, 1.0) * CFrame.Angles(rad(-5), 0, 0), OLIVE)
	m:box(Vector3.new(0.34, 0.5, 1.7), P(0, 0.5, -0.45), OLIVE)
	m:cyl(3.1, 0.2, P(0, 0.6, -2.8), BLACK, METAL)
	m:cyl(0.4, 0.3, P(0, 0.6, -4.3), BLACK, METAL)
	m:cyl(1.7, 0.32, P(0, 1.05, -0.45), BLACK, METAL)
	m:cyl(0.12, 0.44, P(0, 1.05, -1.3), BLACK, METAL)
	m:cyl(0.12, 0.4, P(0, 1.05, 0.4), BLACK, METAL)
	m:box(Vector3.new(0.4, 0.12, 0.12), P(0.22, 0.6, 0.1), STEEL, METAL)
	m:box(Vector3.new(0.22, 0.55, 0.3), P(0, -0.05, -0.75), BLACK)
	m:muzzle(Vector3.new(0, 0.6, -4.55))
end

BUILDERS.Bat = function(m)
	-- stands up out of your fist (+Y)
	m:cyl(0.2, 0.42, P(0, -0.55, 0) * CFrame.Angles(rad(90), 0, 0), rgb(30, 30, 34), PLASTIC)
	m:cyl(1.4, 0.26, P(0, 0.2, 0) * CFrame.Angles(rad(90), 0, 0), rgb(30, 30, 34), Enum.Material.Fabric)
	m:cyl(1.3, 0.34, P(0, 1.5, 0) * CFrame.Angles(rad(90), 0, 0), STEEL, METAL)
	m:cyl(1.4, 0.44, P(0, 2.8, 0) * CFrame.Angles(rad(90), 0, 0), rgb(200, 40, 40), METAL)
	m:ball(0.44, P(0, 3.5, 0), rgb(200, 40, 40), METAL)
	m:muzzle(Vector3.new(0, 3, 0))
end

BUILDERS.Knife = function(m)
	m:box(Vector3.new(0.2, 0.3, 0.75), P(0, 0, 0.1), BLACK, Enum.Material.Rubber)
	m:box(Vector3.new(0.18, 0.5, 0.1), P(0, 0.02, -0.3), STEEL, METAL)
	local blade = m:box(Vector3.new(0.05, 0.3, 1.1), P(0, 0.06, -0.88), rgb(215, 220, 228), METAL)
	blade.Reflectance = 0.35
	m:box(Vector3.new(0.05, 0.14, 0.3), P(0, 0.13, -1.5) * CFrame.Angles(rad(-25), 0, 0), rgb(215, 220, 228), METAL)
	m:muzzle(Vector3.new(0, 0, -1.4))
end

BUILDERS.Grenade = function(m)
	m:ball(0.62, P(0, 0.25, 0), OLIVE, METAL)
	m:cyl(0.2, 0.3, P(0, 0.6, 0) * CFrame.Angles(rad(90), 0, 0), STEEL, METAL)
	m:box(Vector3.new(0.08, 0.5, 0.12), P(0, 0.4, 0.28), STEEL, METAL)
	m:cyl(0.04, 0.2, P(0.2, 0.68, 0) * CFrame.Angles(0, rad(90), 0), STEEL, METAL)
	m:muzzle(Vector3.new(0, 0.4, 0))
end

-- Just the model (an invisible Handle part with the weapon glued to it)
function WeaponModels.model(id: string): Model
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.3, 0.3, 0.3)
	handle.Transparency = 1
	handle.CanCollide = false
	handle.CanQuery = false
	handle.CanTouch = false
	handle.Massless = true
	handle.CFrame = CFrame.new()
	handle.Parent = model
	model.PrimaryPart = handle
	local build = BUILDERS[id]
	if build then
		build(newMaker(model, handle))
	end
	return model
end

-- A Tool you can hold. Nothing happens when it's "activated": the combat
-- scripts handle firing themselves.
function WeaponModels.tool(id: string): Tool
	local def = Weapons.get(id)
	local tool = Instance.new("Tool")
	tool.Name = id
	tool.ToolTip = if def then def.Name else id
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.RequiresHandle = true
	tool:SetAttribute("WeaponId", id)
	local model = WeaponModels.model(id)
	for _, child in model:GetChildren() do
		child.Parent = tool
	end
	model:Destroy()
	return tool
end

-- Glue a weapon straight into an NPC's right hand (no Tool needed)
function WeaponModels.attachToHand(character: Model, id: string): Model?
	local hand = character:FindFirstChild("RightHand") :: BasePart?
	if not hand then
		return nil
	end
	local model = WeaponModels.model(id)
	local handle = model.PrimaryPart :: BasePart
	local grip = hand:FindFirstChild("RightGripAttachment") :: Attachment?
	model:PivotTo(hand.CFrame * (if grip then grip.CFrame else CFrame.new(0, -0.3, 0) * CFrame.Angles(rad(-90), 0, 0)))
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
		end
	end
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = handle
	weld.C0 = if grip then grip.CFrame else CFrame.new(0, -0.3, 0) * CFrame.Angles(rad(-90), 0, 0)
	weld.C1 = CFrame.new()
	weld.Parent = handle
	model.Name = "HeldWeapon"
	model.Parent = character
	return model
end

return WeaponModels
