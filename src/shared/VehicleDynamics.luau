-- How a player-driven car moves. Runs on the driver's own computer every
-- frame and works out the velocity and turn rate the car's movers should
-- aim for.
--
-- It is a simple "bicycle" model of a car:
--   * the engine pushes through an automatic gearbox, so you feel each gear
--     and the push fades as you near top speed;
--   * the front wheels steer, and the faster you go the less they turn;
--   * the tyres can only grip so hard: ask for too sharp a turn at speed
--     and the car runs wide (understeer);
--   * sideways speed is bled off by the tyres. Pull the handbrake and the
--     rear lets go, so the car slides and you can drift.

local Config = require(script.Parent.Config)

local VehicleDynamics = {}

export type State = {
	steer: number, -- current front-wheel angle in radians (+ = right)
	gear: number, -- 0 = reverse, 1.. = forward gears
	rpm: number, -- 0..1 of the rev range
	shiftTimer: number,
	speed: number, -- forward speed after this step
	slip: number, -- how much the car is sliding sideways (studs/s)
	braking: boolean,
	reversing: boolean,
}

export type Input = {
	throttle: number, -- -1 (brake / reverse) .. 1 (gas)
	steer: number, -- -1 (left) .. 1 (right)
	handbrake: boolean,
}

function VehicleDynamics.newState(): State
	return {
		steer = 0,
		gear = 1,
		rpm = 0,
		shiftTimer = 0,
		speed = 0,
		slip = 0,
		braking = false,
		reversing = false,
	}
end

local function approach(value: number, target: number, amount: number): number
	if value < target then
		return math.min(value + amount, target)
	end
	return math.max(value - amount, target)
end

-- Highest speed each gear reaches (gears get longer as they go up)
local function gearTop(spec, gear: number): number
	local top = spec.TopSpeed * Config.Car.SpeedScale
	return top * (gear / spec.Gears) ^ 0.75
end

local SHIFT_TIME = 0.18

-- One step. cf: the chassis CFrame. velocity / yawRate: what the physics
-- says the car is really doing right now (so crashes slow you down).
-- Returns the flat velocity and yaw rate (radians/s, + = turning left)
-- the movers should aim for.
function VehicleDynamics.step(state: State, spec, input: Input, cf: CFrame, velocity: Vector3, yawRate: number, dt: number): (Vector3, number)
	local look = cf.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.05 then
		return Vector3.zero, 0
	end
	forward = forward.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)

	local top = spec.TopSpeed * Config.Car.SpeedScale
	local grip = spec.Grip * Config.Car.GripScale
	local vf = velocity:Dot(forward)
	local vl = velocity:Dot(right)
	local throttle, handbrake = input.throttle, input.handbrake

	-- Steering: the wheels take a moment to turn, return faster than they
	-- go out, and turn less the faster you are going
	local lock = math.rad(spec.SteerLock) / (1 + math.abs(vf) / 55)
	local target = input.steer * lock
	local rate = if math.abs(target) < math.abs(state.steer) then 4.5 else 2.6
	state.steer = approach(state.steer, target, rate * dt)

	-- Engine, brakes and gearbox ----------------------------------------------
	state.braking = false
	state.reversing = false
	local accel = 0
	if throttle > 0.05 then
		if vf < -1.5 then
			accel = spec.Brake -- stopping a reversing car
			state.braking = true
		else
			if state.gear == 0 then
				state.gear = 1
			end
			if state.shiftTimer <= 0 then
				-- lower gears pull harder; the push fades near top speed
				local gearPull = 1.25 - 0.45 * ((state.gear - 1) / math.max(1, spec.Gears - 1))
				local fade = math.max(0, 1 - (math.max(vf, 0) / top) ^ 2.6)
				accel = spec.Accel * gearPull * fade * throttle
			end
		end
	elseif throttle < -0.05 then
		if vf > 1.5 then
			accel = -spec.Brake * -throttle
			state.braking = true
		else
			-- reverse
			state.gear = 0
			state.reversing = true
			local fade = math.max(0, 1 - (math.max(-vf, 0) / spec.ReverseSpeed) ^ 2)
			accel = -spec.Accel * 0.6 * fade * -throttle
		end
	end

	-- rolling resistance, air drag and engine braking
	local drag = 3 + 0.0011 * vf * vf
	if math.abs(throttle) < 0.05 then
		drag += 7
	end
	if handbrake then
		drag += 22
		state.braking = true
	end
	vf += accel * dt
	if math.abs(vf) > 0 then
		local slow = math.min(math.abs(vf), drag * dt)
		vf -= math.sign(vf) * slow
	end
	vf = math.clamp(vf, -spec.ReverseSpeed - 2, top + 4)

	-- automatic gearbox (for the speedo and the feel of each shift)
	if state.gear > 0 then
		state.shiftTimer = math.max(0, state.shiftTimer - dt)
		local gTop = gearTop(spec, state.gear)
		local gLow = if state.gear > 1 then gearTop(spec, state.gear - 1) else 0
		state.rpm = math.clamp(0.18 + 0.82 * (math.max(vf, 0) / gTop), 0, 1.02)
		if state.rpm > 0.96 and state.gear < spec.Gears and throttle > 0.05 then
			state.gear += 1
			state.shiftTimer = SHIFT_TIME
		elseif state.gear > 1 and math.max(vf, 0) < gLow * 0.72 then
			state.gear -= 1
		end
	else
		state.rpm = math.clamp(0.18 + 0.82 * (math.max(-vf, 0) / spec.ReverseSpeed), 0, 1)
		if throttle >= 0 and vf > -0.5 then
			state.gear = 1
		end
	end

	-- Turning -------------------------------------------------------------------
	-- the turn the front wheels ask for...
	local wanted = -vf * math.tan(state.steer) / spec.Wheelbase
	-- ...and the most the tyres can manage at this speed
	local maxYaw = grip / math.max(math.abs(vf), 6)
	if handbrake then
		-- rear wheels locked: the back steps out
		wanted *= 1.45
		maxYaw *= 1.9
	end
	local overdriven = math.abs(wanted) > maxYaw
	wanted = math.clamp(wanted, -maxYaw, maxYaw)
	local response = if handbrake then spec.YawResponse * 0.7 else spec.YawResponse
	local yaw = yawRate + (wanted - yawRate) * (1 - math.exp(-response * dt))
	if math.abs(vf) < 0.5 and math.abs(throttle) < 0.05 then
		yaw *= math.exp(-10 * dt)
	end

	-- Sideways sliding: the tyres pull the car back in line. Less grip with
	-- the handbrake on, and a little less when you are asking too much.
	local lateralGrip = if handbrake then spec.DriftGrip else spec.LateralGrip
	if overdriven and not handbrake then
		lateralGrip *= 0.75
	end
	vl *= math.exp(-lateralGrip * dt)
	if math.abs(vl) < 0.05 then
		vl = 0
	end
	-- sliding scrubs off speed
	local scrub = math.min(math.abs(vf), math.abs(vl) * 0.55 * dt)
	vf -= math.sign(vf) * scrub

	state.speed = vf
	state.slip = math.abs(vl)

	return forward * vf + right * vl, yaw
end

return VehicleDynamics
