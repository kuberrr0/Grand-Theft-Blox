-- Drives the car you are sitting in.
-- W / S (or Up / Down): gas and brake/reverse
-- A / D (or Left / Right): steer
-- F or Space: get out

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local CAR = Config.Car

local player = Players.LocalPlayer

-- Speedometer and controls hint -------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "DriveHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local speedLabel = Instance.new("TextLabel")
speedLabel.Name = "Speed"
speedLabel.AnchorPoint = Vector2.new(1, 1)
speedLabel.Position = UDim2.new(1, -24, 1, -24)
speedLabel.Size = UDim2.fromOffset(180, 60)
speedLabel.BackgroundTransparency = 1
speedLabel.Font = Enum.Font.GothamBlack
speedLabel.TextSize = 40
speedLabel.TextColor3 = Color3.new(1, 1, 1)
speedLabel.TextStrokeTransparency = 0.4
speedLabel.TextXAlignment = Enum.TextXAlignment.Right
speedLabel.Visible = false
speedLabel.Parent = gui

local hint = Instance.new("TextLabel")
hint.Name = "Hint"
hint.AnchorPoint = Vector2.new(0.5, 1)
hint.Position = UDim2.new(0.5, 0, 1, -24)
hint.Size = UDim2.fromOffset(520, 30)
hint.BackgroundTransparency = 1
hint.Font = Enum.Font.GothamMedium
hint.TextSize = 18
hint.TextColor3 = Color3.new(1, 1, 1)
hint.TextStrokeTransparency = 0.5
hint.Text = "W/S: gas and brake   A/D: steer   F: get out"
hint.Visible = false
hint.Parent = gui

-- Driving ----------------------------------------------------------------------

type Driving = {
	seat: VehicleSeat,
	chassis: BasePart,
	drive: LinearVelocity,
	turn: AngularVelocity,
}

local current: Driving? = nil

local function stopDriving()
	if current then
		current.drive.PlaneVelocity = Vector2.zero
		current.turn.AngularVelocity = Vector3.zero
	end
	current = nil
	speedLabel.Visible = false
	hint.Visible = false
end

local function onSeated(active: boolean, seat: BasePart?)
	if active and seat and seat:IsA("VehicleSeat") and seat:GetAttribute("IsCar") then
		local car = seat.Parent :: Model
		local chassis = car:WaitForChild("Chassis") :: BasePart
		current = {
			seat = seat,
			chassis = chassis,
			drive = chassis:WaitForChild("DriveVelocity") :: LinearVelocity,
			turn = chassis:WaitForChild("DriveTurn") :: AngularVelocity,
		}
		speedLabel.Visible = true
		hint.Visible = true
	else
		stopDriving()
	end
end

local function onCharacter(character: Model)
	stopDriving()
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid.Seated:Connect(onSeated)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	task.spawn(onCharacter, player.Character)
end

UserInputService.InputBegan:Connect(function(input, typing)
	if typing or not current then
		return
	end
	if input.KeyCode == Enum.KeyCode.F then
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.Jump = true -- jumping is how you leave a seat
		end
	end
end)

local function approachZero(value: number, amount: number): number
	if math.abs(value) <= amount then
		return 0
	end
	return value - math.sign(value) * amount
end

RunService.Heartbeat:Connect(function(dt)
	local d = current
	if not d then
		return
	end
	local chassis = d.chassis

	local look = chassis.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.01 then
		return
	end
	forward = forward.Unit

	local throttle = d.seat.ThrottleFloat
	local steer = d.seat.SteerFloat
	-- Start from how fast the car is really going, so crashes slow you down
	local speed = chassis.AssemblyLinearVelocity:Dot(forward)

	if throttle > 0 then
		if speed < -1 then
			speed += CAR.BrakeForce * dt
		else
			speed = math.min(speed + CAR.Acceleration * throttle * dt, CAR.MaxSpeed)
		end
	elseif throttle < 0 then
		if speed > 1 then
			speed -= CAR.BrakeForce * dt
		else
			speed = math.max(speed - CAR.Acceleration * 0.6 * dt, -CAR.ReverseSpeed)
		end
	else
		speed = approachZero(speed, CAR.Coast * dt)
	end

	-- Steering: no turning while stopped, a bit less at top speed,
	-- and flipped when reversing (like a real car)
	local grip = math.clamp(math.abs(speed) / 15, 0, 1)
	local highSpeedDamping = 1 - 0.35 * math.clamp(math.abs(speed) / CAR.MaxSpeed, 0, 1)
	local direction = speed >= 0 and 1 or -1
	local turnRate = -steer * CAR.TurnSpeed * grip * highSpeedDamping * direction

	local velocity = forward * speed
	d.drive.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	d.turn.AngularVelocity = Vector3.new(0, turnRate, 0)

	-- 1 stud is roughly 0.28 m, so studs per second x 0.63 is about mph
	speedLabel.Text = string.format("%d mph", math.floor(math.abs(speed) * 0.63 + 0.5))
end)
