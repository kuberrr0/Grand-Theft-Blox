-- Every kind of vehicle: how big it is, how it looks and how it drives.
-- The server builds cars from these numbers and your screen drives them
-- with the same numbers, so change one here and both follow.
--
-- Sizes are in studs (a person is about 5.5 studs tall, 1 stud is
-- about 33 cm). Speeds are in studs per second: multiply by 0.74 for mph.
--
-- Shape (all measured along the car, front of the car = negative):
--   HoodEnd    where the windscreen starts
--   Windshield how long the sloping windscreen is
--   RoofEnd    where the roof stops and the back window starts
--   RearGlass  how long the sloping back window is (0 = upright)
--
-- Driving:
--   TopSpeed      flat-out speed
--   Accel         push in first gear (studs/s each second)
--   Brake         how hard the brakes stop you
--   Grip          how much sideways force the tyres take before sliding
--   SteerLock     how far the front wheels turn at walking pace (degrees)
--   Gears         number of gears in the automatic gearbox
--   LateralGrip   how fast a slide straightens out (lower = driftier)
--   DriftGrip     the same, with the handbrake on
--   YawResponse   how quickly the car answers the steering

local VehicleTypes = {}

local rgb = Color3.fromRGB

-- Colours people actually buy
local EVERYDAY = {
	rgb(235, 235, 235),
	rgb(25, 25, 28),
	rgb(150, 152, 158),
	rgb(90, 92, 98),
	rgb(160, 30, 35),
	rgb(30, 60, 130),
	rgb(70, 110, 160),
	rgb(40, 85, 60),
	rgb(200, 190, 170),
	rgb(120, 40, 50),
}
local LOUD = {
	rgb(220, 30, 40),
	rgb(255, 200, 30),
	rgb(255, 120, 20),
	rgb(40, 200, 120),
	rgb(40, 120, 255),
	rgb(240, 240, 245),
	rgb(20, 20, 24),
	rgb(170, 60, 220),
}

VehicleTypes.Compact = {
	Label = "Pip Compact",
	Length = 12.6,
	Width = 6.4,
	Wheelbase = 8.2,
	WheelRadius = 1.1,
	WheelWidth = 1,
	RideHeight = 0.8,
	BodyHeight = 2,
	CabinHeight = 2.7,
	HoodEnd = -3.4,
	Windshield = 2.4,
	RoofEnd = 4.4,
	RearGlass = 1.2,
	Style = "hatch",
	TopSpeed = 100,
	Accel = 28,
	Brake = 64,
	Grip = 80,
	SteerLock = 37,
	Gears = 5,
	ReverseSpeed = 26,
	LateralGrip = 10,
	DriftGrip = 1.5,
	YawResponse = 10,
	Colors = { rgb(240, 120, 150), rgb(120, 200, 230), rgb(250, 210, 80), rgb(235, 235, 235), rgb(150, 200, 120), rgb(220, 60, 60) },
	TrafficWeight = 4,
}

VehicleTypes.Sedan = {
	Label = "Meridian Sedan",
	Length = 14.6,
	Width = 6.8,
	Wheelbase = 9.2,
	WheelRadius = 1.15,
	WheelWidth = 1.05,
	RideHeight = 0.75,
	BodyHeight = 1.95,
	CabinHeight = 2.65,
	HoodEnd = -2.6,
	Windshield = 2.6,
	RoofEnd = 3,
	RearGlass = 2,
	Style = "sedan",
	TopSpeed = 115,
	Accel = 30,
	Brake = 66,
	Grip = 82,
	SteerLock = 35,
	Gears = 6,
	ReverseSpeed = 28,
	LateralGrip = 9,
	DriftGrip = 1.3,
	YawResponse = 9,
	Colors = EVERYDAY,
	TrafficWeight = 6,
}

VehicleTypes.Taxi = {
	Label = "Palmhaven Cab",
	Length = 14.8,
	Width = 6.8,
	Wheelbase = 9.3,
	WheelRadius = 1.15,
	WheelWidth = 1.05,
	RideHeight = 0.75,
	BodyHeight = 1.95,
	CabinHeight = 2.65,
	HoodEnd = -2.6,
	Windshield = 2.6,
	RoofEnd = 3.1,
	RearGlass = 2,
	Style = "taxi",
	TopSpeed = 110,
	Accel = 29,
	Brake = 66,
	Grip = 80,
	SteerLock = 35,
	Gears = 5,
	ReverseSpeed = 28,
	LateralGrip = 9,
	DriftGrip = 1.3,
	YawResponse = 9,
	Colors = { rgb(250, 195, 20) },
	TrafficWeight = 2,
}

VehicleTypes.Sports = {
	Label = "Vireo GT",
	Length = 14.4,
	Width = 7,
	Wheelbase = 9,
	WheelRadius = 1.2,
	WheelWidth = 1.25,
	RideHeight = 0.6,
	BodyHeight = 1.7,
	CabinHeight = 2.55,
	HoodEnd = -1.8,
	Windshield = 3.2,
	RoofEnd = 2.8,
	RearGlass = 2.8,
	Style = "sports",
	TopSpeed = 160,
	Accel = 46,
	Brake = 80,
	Grip = 100,
	SteerLock = 34,
	Gears = 7,
	ReverseSpeed = 30,
	LateralGrip = 10,
	DriftGrip = 1.6,
	YawResponse = 12,
	Colors = LOUD,
	TrafficWeight = 1,
}

VehicleTypes.Muscle = {
	Label = "Thunderhead",
	Length = 15.4,
	Width = 7,
	Wheelbase = 9.8,
	WheelRadius = 1.25,
	WheelWidth = 1.25,
	RideHeight = 0.7,
	BodyHeight = 2,
	CabinHeight = 2.5,
	HoodEnd = -1.2,
	Windshield = 2.6,
	RoofEnd = 3.6,
	RearGlass = 2,
	Style = "muscle",
	TopSpeed = 145,
	Accel = 42,
	Brake = 68,
	Grip = 84,
	SteerLock = 33,
	Gears = 5,
	ReverseSpeed = 30,
	-- big engine, loose rear: slides easily
	LateralGrip = 7,
	DriftGrip = 1.1,
	YawResponse = 9,
	Colors = { rgb(25, 25, 28), rgb(200, 30, 35), rgb(255, 140, 0), rgb(30, 70, 160), rgb(235, 235, 235), rgb(60, 120, 70) },
	TrafficWeight = 1,
}

VehicleTypes.SUV = {
	Label = "Summit XL",
	Length = 15.6,
	Width = 7.4,
	Wheelbase = 10,
	WheelRadius = 1.45,
	WheelWidth = 1.2,
	RideHeight = 1.25,
	BodyHeight = 2.5,
	CabinHeight = 2.8,
	HoodEnd = -3.6,
	Windshield = 2.4,
	RoofEnd = 7.3,
	RearGlass = 0.4,
	Style = "suv",
	TopSpeed = 108,
	Accel = 27,
	Brake = 60,
	Grip = 72,
	SteerLock = 34,
	Gears = 6,
	ReverseSpeed = 26,
	LateralGrip = 9,
	DriftGrip = 1.4,
	YawResponse = 7,
	Colors = EVERYDAY,
	TrafficWeight = 4,
}

VehicleTypes.Pickup = {
	Label = "Ranchhand",
	Length = 17.2,
	Width = 7.4,
	Wheelbase = 11,
	WheelRadius = 1.5,
	WheelWidth = 1.2,
	RideHeight = 1.25,
	BodyHeight = 2.5,
	CabinHeight = 2.8,
	HoodEnd = -3.8,
	Windshield = 2.2,
	RoofEnd = 1.8,
	RearGlass = 0.3,
	Style = "pickup",
	TopSpeed = 105,
	Accel = 27,
	Brake = 58,
	Grip = 70,
	SteerLock = 34,
	Gears = 5,
	ReverseSpeed = 26,
	LateralGrip = 8,
	DriftGrip = 1.3,
	YawResponse = 7,
	Colors = { rgb(235, 235, 235), rgb(25, 25, 28), rgb(150, 30, 30), rgb(40, 70, 120), rgb(110, 100, 80), rgb(70, 90, 60) },
	TrafficWeight = 3,
}

VehicleTypes.Van = {
	Label = "Courier Van",
	Length = 16.6,
	Width = 7.4,
	Wheelbase = 10.6,
	WheelRadius = 1.3,
	WheelWidth = 1.15,
	RideHeight = 1,
	BodyHeight = 2.2,
	CabinHeight = 4.4,
	HoodEnd = -5.6,
	Windshield = 2.2,
	RoofEnd = 8.3,
	RearGlass = 0,
	Style = "van",
	TopSpeed = 92,
	Accel = 21,
	Brake = 54,
	Grip = 64,
	SteerLock = 36,
	Gears = 5,
	ReverseSpeed = 24,
	LateralGrip = 9,
	DriftGrip = 1.5,
	YawResponse = 6,
	Colors = { rgb(240, 240, 240), rgb(240, 240, 240), rgb(200, 205, 210), rgb(40, 90, 160), rgb(200, 60, 40) },
	TrafficWeight = 2,
}

-- Police patrol car: a tuned-up sedan. Never in normal traffic; the
-- police bring their own (see Server/Police). You can steal one.
VehicleTypes.Police = {
	Label = "Palmhaven PD Cruiser",
	Length = 15,
	Width = 7,
	Wheelbase = 9.4,
	WheelRadius = 1.2,
	WheelWidth = 1.1,
	RideHeight = 0.8,
	BodyHeight = 1.95,
	CabinHeight = 2.65,
	HoodEnd = -2.8,
	Windshield = 2.6,
	RoofEnd = 3,
	RearGlass = 2,
	Style = "sedan",
	TopSpeed = 128,
	Accel = 36,
	Brake = 72,
	Grip = 88,
	SteerLock = 36,
	Gears = 6,
	ReverseSpeed = 30,
	LateralGrip = 10,
	DriftGrip = 1.3,
	YawResponse = 10,
	Colors = { rgb(240, 240, 242) },
	TrafficWeight = 0,
}

VehicleTypes.Order = { "Compact", "Sedan", "Taxi", "Sports", "Muscle", "SUV", "Pickup", "Van" }

-- Where the driver sits (left-hand drive: traffic keeps right)
function VehicleTypes.roofTop(spec): number
	return spec.RideHeight + spec.BodyHeight + spec.CabinHeight
end

function VehicleTypes.get(kind: string?)
	return VehicleTypes[kind or "Sedan"] or VehicleTypes.Sedan
end

return VehicleTypes
