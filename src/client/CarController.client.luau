-- Drives the vehicle you are sitting in, and shows the dashboard.
--   W / S (or Up / Down): gas, and brake / reverse
--   A / D (or Left / Right): steer
--   Space: handbrake (lock the back wheels to slide round corners)
--   F: get out
-- How the car behaves is worked out in Shared/VehicleDynamics, with the
-- numbers for each kind of car in Shared/VehicleTypes.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local VehicleTypes = require(Shared:WaitForChild("VehicleTypes"))
local VehicleDynamics = require(Shared:WaitForChild("VehicleDynamics"))

local player = Players.LocalPlayer

-- 1 stud is about 33 cm, so studs per second x 0.74 is about mph
local MPH = 0.74

-- Dashboard ---------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DriveHud"
gui.ResetOnSpawn = false
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.TextColor3 = Color3.new(1, 1, 1)
	l.Font = Enum.Font.GothamBold
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

local panel = Instance.new("Frame")
panel.Name = "Dash"
panel.AnchorPoint = Vector2.new(1, 1)
panel.Position = UDim2.new(1, -24, 1, -24)
panel.Size = UDim2.fromOffset(250, 132)
panel.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
panel.BackgroundTransparency = 0.25
panel.Parent = gui
corner(panel, 12)
local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(255, 255, 255)
stroke.Transparency = 0.85
stroke.Thickness = 1.5
stroke.Parent = panel

local nameLabel = label(panel, {
	Position = UDim2.fromOffset(16, 8),
	Size = UDim2.new(1, -32, 0, 18),
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(190, 195, 210),
	Font = Enum.Font.GothamMedium,
	Text = "",
})

local speedLabel = label(panel, {
	Position = UDim2.fromOffset(16, 22),
	Size = UDim2.fromOffset(150, 64),
	TextSize = 60,
	Font = Enum.Font.GothamBlack,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "0",
})

label(panel, {
	Position = UDim2.fromOffset(16, 78),
	Size = UDim2.fromOffset(60, 16),
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(150, 155, 170),
	Text = "MPH",
})

local gearChip = Instance.new("Frame")
gearChip.AnchorPoint = Vector2.new(1, 0)
gearChip.Position = UDim2.new(1, -16, 0, 32)
gearChip.Size = UDim2.fromOffset(50, 50)
gearChip.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
gearChip.BackgroundTransparency = 0.88
gearChip.Parent = panel
corner(gearChip, 10)
local gearLabel = label(gearChip, {
	Size = UDim2.fromScale(1, 1),
	TextSize = 30,
	Font = Enum.Font.GothamBlack,
	Text = "1",
})
label(panel, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 84),
	Size = UDim2.fromOffset(50, 14),
	TextSize = 11,
	TextColor3 = Color3.fromRGB(150, 155, 170),
	Text = "GEAR",
})

-- rev counter: a row of segments that light up green, then amber, then red
local revRow = Instance.new("Frame")
revRow.Position = UDim2.new(0, 16, 1, -26)
revRow.Size = UDim2.new(1, -32, 0, 12)
revRow.BackgroundTransparency = 1
revRow.Parent = panel
local SEGMENTS = 20
local segments: { Frame } = {}
for i = 1, SEGMENTS do
	local seg = Instance.new("Frame")
	seg.Size = UDim2.new(1 / SEGMENTS, -2, 1, 0)
	seg.Position = UDim2.new((i - 1) / SEGMENTS, 0, 0, 0)
	seg.BorderSizePixel = 0
	seg.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
	seg.Parent = revRow
	corner(seg, 2)
	segments[i] = seg
end
local function segColor(i: number): Color3
	local f = i / SEGMENTS
	if f > 0.85 then
		return Color3.fromRGB(255, 60, 60)
	elseif f > 0.65 then
		return Color3.fromRGB(255, 190, 50)
	end
	return Color3.fromRGB(80, 230, 140)
end

local handbrakeTag = label(panel, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 8),
	Size = UDim2.fromOffset(110, 18),
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = Color3.fromRGB(255, 150, 60),
	Font = Enum.Font.GothamBlack,
	Text = "HANDBRAKE",
	Visible = false,
})

local hint = label(gui, {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -28),
	Size = UDim2.fromOffset(640, 28),
	TextSize = 17,
	Font = Enum.Font.GothamMedium,
	TextStrokeTransparency = 0.5,
	Text = "W / S  gas & brake     A / D  steer     SPACE  handbrake     F  get out",
})

-- Driving ----------------------------------------------------------------------

type Driving = {
	seat: VehicleSeat,
	model: Model,
	chassis: BasePart,
	drive: LinearVelocity,
	turn: AngularVelocity,
	spec: any,
	state: VehicleDynamics.State,
}

local current: Driving? = nil
local handbrake = false
local baseFov = 70
local hintToken = 0
local flippedFor = 0

local function onHandbrake(_, inputState: Enum.UserInputState)
	handbrake = inputState == Enum.UserInputState.Begin or inputState == Enum.UserInputState.Change
	return Enum.ContextActionResult.Sink
end

local function stopDriving()
	local d = current
	current = nil
	handbrake = false
	ContextActionService:UnbindAction("CarHandbrake")
	gui.Enabled = false
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = baseFov
	end
	if d then
		-- let the car roll to a stop (the server takes it back in a moment)
		local mass = d.chassis.AssemblyMass
		d.drive.PlaneVelocity = Vector2.zero
		d.drive.MaxForce = mass * 45
		d.turn.AngularVelocity = Vector3.zero
		d.turn.MaxTorque = mass * 2500
		d.model:SetAttribute("LocalSteer", nil)
		d.model:SetAttribute("LocalBraking", nil)
		d.model:SetAttribute("LocalReverse", nil)
	end
end

local function onSeated(active: boolean, seat: BasePart?)
	if active and seat and seat:IsA("VehicleSeat") and seat:GetAttribute("IsCar") then
		local model = seat.Parent :: Model
		local chassis = model:WaitForChild("Chassis") :: BasePart
		local spec = VehicleTypes.get(model:GetAttribute("Kind"))
		current = {
			seat = seat,
			model = model,
			chassis = chassis,
			drive = chassis:WaitForChild("DriveVelocity") :: LinearVelocity,
			turn = chassis:WaitForChild("DriveTurn") :: AngularVelocity,
			spec = spec,
			state = VehicleDynamics.newState(),
		}
		nameLabel.Text = string.upper(spec.Label)
		gui.Enabled = true
		local camera = Workspace.CurrentCamera
		if camera then
			baseFov = camera.FieldOfView
		end
		-- the handbrake takes over Space (normally jump) while you drive
		ContextActionService:BindActionAtPriority(
			"CarHandbrake",
			onHandbrake,
			true,
			Enum.ContextActionPriority.High.Value,
			Enum.KeyCode.Space,
			Enum.KeyCode.ButtonX
		)
		ContextActionService:SetTitle("CarHandbrake", "Brake")
		-- show the controls for a few seconds
		hintToken += 1
		local token = hintToken
		hint.TextTransparency = 0
		hint.TextStrokeTransparency = 0.5
		task.delay(7, function()
			if token == hintToken then
				TweenService:Create(hint, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end)
	else
		stopDriving()
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health > 0 and humanoid:GetState() == Enum.HumanoidStateType.Seated then
			humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		end
	end
end

local function onCharacter(character: Model)
	stopDriving()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(onSeated)
	humanoid.Died:Connect(stopDriving)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

-- Getting out: the server lifts you out of the seat (see Server/Seats).
-- If that doesn't arrive for some reason, leave the seat from here too.
local exitRemote: RemoteEvent? = nil
local exitRequested = 0

local function getOut()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or not humanoid.SeatPart or os.clock() - exitRequested < 0.4 then
		return
	end
	exitRequested = os.clock()
	if not exitRemote then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		exitRemote = remotes and remotes:FindFirstChild("ExitVehicle") :: RemoteEvent?
	end
	if exitRemote then
		exitRemote:FireServer()
	end
	task.delay(0.6, function()
		if humanoid.Parent and humanoid.SeatPart and os.clock() - exitRequested < 1 then
			humanoid.Sit = false
			humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, typing)
	if typing then
		return
	end
	-- works in any seat we put you in, even if the dashboard didn't start
	if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonY then
		getOut()
	end
end)

RunService.Heartbeat:Connect(function(dt)
	local d = current
	if not d then
		return
	end
	if not d.chassis.Parent then
		stopDriving()
		return
	end
	local chassis = d.chassis
	local cf = chassis.CFrame

	-- ended up on the side or roof? put it back on its wheels after a moment
	if cf.UpVector.Y < 0.4 then
		flippedFor += dt
		if flippedFor > 1.5 then
			flippedFor = 0
			local flatLook = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			if flatLook.Magnitude < 0.1 then
				flatLook = Vector3.zAxis
			end
			local up = cf.Position + Vector3.new(0, 3, 0)
			chassis.AssemblyLinearVelocity = Vector3.zero
			chassis.AssemblyAngularVelocity = Vector3.zero
			d.model:PivotTo(CFrame.lookAt(up, up + flatLook.Unit))
			return
		end
	else
		flippedFor = 0
	end
	local velocity = chassis.AssemblyLinearVelocity
	local input = {
		throttle = d.seat.ThrottleFloat,
		steer = d.seat.SteerFloat,
		handbrake = handbrake,
	}
	local planar, yaw = VehicleDynamics.step(d.state, d.spec, input, cf, velocity, chassis.AssemblyAngularVelocity.Y, dt)

	local mass = chassis.AssemblyMass
	d.drive.MaxForce = mass * 400
	d.drive.PlaneVelocity = Vector2.new(planar.X, planar.Z)
	d.turn.MaxTorque = mass * 20000
	d.turn.AngularVelocity = Vector3.new(0, yaw, 0)

	-- tell the wheel and light animations what we're doing
	d.model:SetAttribute("LocalSteer", d.state.steer)
	d.model:SetAttribute("LocalBraking", d.state.braking or (math.abs(d.state.speed) < 0.5 and input.throttle <= 0))
	d.model:SetAttribute("LocalReverse", d.state.reversing)

	-- dashboard
	local speed = math.abs(d.state.speed)
	speedLabel.Text = tostring(math.floor(speed * MPH + 0.5))
	gearLabel.Text = if d.state.gear == 0 then "R" elseif speed < 0.5 and input.throttle == 0 then "N" else tostring(d.state.gear)
	local lit = math.floor(d.state.rpm * SEGMENTS + 0.5)
	for i, seg in segments do
		seg.BackgroundColor3 = if i <= lit then segColor(i) else Color3.fromRGB(60, 60, 70)
	end
	handbrakeTag.Visible = handbrake

	-- a wider view the faster you go
	local camera = Workspace.CurrentCamera
	if camera then
		local top = d.spec.TopSpeed * Config.Car.SpeedScale
		local target = baseFov + math.clamp(speed / top, 0, 1) * 14
		camera.FieldOfView += (target - camera.FieldOfView) * math.min(1, dt * 3)
	end
end)
