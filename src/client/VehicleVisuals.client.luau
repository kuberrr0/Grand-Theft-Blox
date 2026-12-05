-- Makes every car near you look alive, on your own screen only:
--   * wheels roll with the road and the front ones steer;
--   * the body leans out in corners, dips its nose under braking and
--     squats when you floor it;
--   * brake lights come on when a car slows or waits at a red light,
--     reversing lights when it backs up, and headlights at night.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleTypes = require(Shared:WaitForChild("VehicleTypes"))

local RANGE = 350 -- only animate cars this close to the camera

type Wheel = { joint: Weld, base: CFrame, steer: boolean, radius: number, spin: number }
type Lamp = { part: BasePart, shown: string? }
type Car = {
	model: Model,
	chassis: BasePart,
	bodyJoint: Weld?,
	wheels: { Wheel },
	tails: { Lamp },
	reverses: { Lamp },
	beams: { SpotLight },
	beamsOn: boolean?,
	spec: any,
	lastSpeed: number,
	accel: number,
	steer: number,
	roll: number,
	pitch: number,
}

local cars: { [Model]: Car | false } = {}

local function setup(model: Model): Car?
	local chassis = model:FindFirstChild("Chassis") :: BasePart?
	if not chassis then
		return nil
	end
	local car: Car = {
		model = model,
		chassis = chassis,
		bodyJoint = nil,
		wheels = {},
		tails = {},
		reverses = {},
		beams = {},
		beamsOn = nil,
		spec = VehicleTypes.get(model:GetAttribute("Kind")),
		lastSpeed = 0,
		accel = 0,
		steer = 0,
		roll = 0,
		pitch = 0,
	}
	for _, item in model:GetDescendants() do
		if item:IsA("Weld") then
			if item.Name == "BodyJoint" then
				car.bodyJoint = item
			elseif item.Name == "WheelJoint" then
				local base = item:GetAttribute("BaseC0")
				table.insert(car.wheels, {
					joint = item,
					base = if typeof(base) == "CFrame" then base else item.C0,
					steer = item:GetAttribute("Steer") == true,
					radius = item:GetAttribute("Radius") or 1.3,
					spin = 0,
				})
			end
		elseif item:IsA("BasePart") then
			if item.Name == "Taillight" then
				table.insert(car.tails, { part = item })
			elseif item.Name == "ReverseLight" then
				table.insert(car.reverses, { part = item })
			end
		elseif item:IsA("SpotLight") and item.Name == "Beam" then
			table.insert(car.beams, item)
		end
	end
	if #car.wheels == 0 then
		return nil -- not all here yet; try again next frame
	end
	return car
end

local function setLamp(lamp: Lamp, mode: string)
	if lamp.shown == mode then
		return
	end
	lamp.shown = mode
	local part = lamp.part
	if mode == "brake" then
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(255, 35, 35)
	elseif mode == "running" then
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(150, 15, 15)
	elseif mode == "reverse" then
		part.Material = Enum.Material.Neon
		part.Color = Color3.fromRGB(245, 245, 255)
	elseif mode == "reverseOff" then
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(170, 170, 175)
	else
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(140, 25, 25)
	end
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t < 6.4 or t > 17.8
end

CollectionService:GetInstanceRemovedSignal("Vehicle"):Connect(function(model)
	cars[model :: Model] = nil
end)

local retry = 0
RunService.RenderStepped:Connect(function(dt)
	local camera = Workspace.CurrentCamera
	if not camera or dt <= 0 then
		return
	end
	local eye = camera.CFrame.Position
	local night = isNight()
	retry -= dt

	for _, item in CollectionService:GetTagged("Vehicle") do
		local model = item :: Model
		local car = cars[model]
		if car == nil or (car == false and retry <= 0) then
			car = setup(model) or false
			cars[model] = car
		end
		if not car then
			continue
		end
		local chassis = car.chassis
		local cf = chassis.CFrame
		if (cf.Position - eye).Magnitude > RANGE then
			continue
		end

		local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		if look.Magnitude < 0.1 then
			continue
		end
		local fwd = look.Unit
		local velocity = chassis.AssemblyLinearVelocity
		local speed = velocity:Dot(fwd)
		local yawRate = chassis.AssemblyAngularVelocity.Y
		local spec = car.spec

		-- acceleration, smoothed (for body pitch and brake lights)
		local a = (speed - car.lastSpeed) / dt
		car.lastSpeed = speed
		car.accel += (a - car.accel) * math.min(1, dt * 8)

		-- steering angle: the driver's own if it's our car, otherwise
		-- worked out from how the car is turning
		local localSteer = model:GetAttribute("LocalSteer")
		local steerTarget
		if typeof(localSteer) == "number" then
			steerTarget = localSteer
		elseif math.abs(speed) > 2 then
			steerTarget = math.clamp(math.atan(-yawRate * spec.Wheelbase / speed), -0.6, 0.6)
		else
			steerTarget = car.steer * 0.98
		end
		car.steer += (steerTarget - car.steer) * math.min(1, dt * 10)

		for _, wheel in car.wheels do
			wheel.spin = (wheel.spin - speed / wheel.radius * dt) % (math.pi * 2)
			local turn = if wheel.steer then -car.steer else 0
			wheel.joint.C0 = wheel.base * CFrame.Angles(0, turn, 0) * CFrame.Angles(wheel.spin, 0, 0)
		end

		-- body roll and pitch
		if car.bodyJoint then
			local rollTarget = math.clamp(-speed * yawRate * 0.0016, -0.06, 0.06)
			local pitchTarget = math.clamp(car.accel * 0.0022, -0.045, 0.03)
			car.roll += (rollTarget - car.roll) * math.min(1, dt * 5)
			car.pitch += (pitchTarget - car.pitch) * math.min(1, dt * 5)
			car.bodyJoint.C0 = CFrame.Angles(car.pitch, 0, 0) * CFrame.Angles(0, 0, car.roll)
		end

		-- lights
		local driven = model:GetAttribute("Driven") == true
		local localBraking = model:GetAttribute("LocalBraking")
		local localReverse = model:GetAttribute("LocalReverse")
		local braking, reversing
		if typeof(localBraking) == "boolean" then
			braking = localBraking
			reversing = localReverse == true
		else
			braking = driven and (car.accel < -6 or math.abs(speed) < 0.8)
			reversing = driven and speed < -1
		end
		local tailMode = if braking then "brake" elseif driven and night then "running" else "off"
		for _, lamp in car.tails do
			setLamp(lamp, tailMode)
		end
		local revMode = if reversing then "reverse" else "reverseOff"
		for _, lamp in car.reverses do
			setLamp(lamp, revMode)
		end
		local beamsOn = driven and night
		if car.beamsOn ~= beamsOn then
			car.beamsOn = beamsOn
			for _, beam in car.beams do
				beam.Enabled = beamsOn
			end
		end
	end
	if retry <= 0 then
		retry = 1
	end
end)
