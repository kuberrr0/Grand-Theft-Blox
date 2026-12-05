-- The street grid's maths, shared by the server (city, traffic) and your
-- screen (minimap). Roads run north-south and east-west; every place two
-- roads meet is a "node", numbered (a, b) from the north-west corner:
-- a counts columns of north-south roads going east, b counts rows of
-- east-west roads going south. North is -Z and east is +X.

local Config = require(script.Parent.Config)

local Grid = {}

Grid.N = Config.City.BlocksPerSide
Grid.Block = Config.City.BlockSize
Grid.Road = Config.City.RoadWidth
Grid.Sidewalk = Config.City.SidewalkWidth
Grid.Span = Grid.N * Grid.Block + (Grid.N + 1) * Grid.Road
Grid.Half = Grid.Span / 2
Grid.Ground = Grid.Span + 240 -- the grass square the whole city sits on
Grid.RoadTop = 0.2

-- Lanes: two each way. Traffic keeps right, in the inner lane (the outer
-- lane is where cars park).
Grid.InnerLane = Grid.Road / 8 -- 7 studs from the middle of the road
Grid.OuterLane = Grid.Road * 5 / 14 -- 20 studs from the middle
-- The white stop line is this far before the middle of a crossing
Grid.StopLine = Grid.Road / 2 + 9

-- Travel directions, clockwise: 1 north, 2 east, 3 south, 4 west
Grid.Dirs = {
	Vector3.new(0, 0, -1),
	Vector3.new(1, 0, 0),
	Vector3.new(0, 0, 1),
	Vector3.new(-1, 0, 0),
}
Grid.Steps = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
Grid.DirNames = { "N", "E", "S", "W" }

function Grid.roadCenter(k: number): number
	return -Grid.Half + Grid.Road / 2 + k * (Grid.Block + Grid.Road)
end

function Grid.blockCenter(j: number): number
	return -Grid.Half + Grid.Road + Grid.Block / 2 + j * (Grid.Block + Grid.Road)
end

function Grid.inRange(a: number, b: number): boolean
	return a >= 0 and b >= 0 and a <= Grid.N and b <= Grid.N
end

-- Middle of a crossing, at road level
function Grid.node(a: number, b: number): Vector3
	return Vector3.new(Grid.roadCenter(a), Grid.RoadTop, Grid.roadCenter(b))
end

-- The right-hand side of someone travelling along d (flat)
function Grid.right(d: Vector3): Vector3
	return Vector3.new(-d.Z, 0, d.X)
end

-- Which set of traffic lights a direction obeys
function Grid.axis(dir: number): string
	return if dir == 1 or dir == 3 then "NS" else "EW"
end

-- Nearest crossing to a point
function Grid.nearestNode(pos: Vector3): (number, number)
	local pitch = Grid.Block + Grid.Road
	local a = math.clamp(math.floor((pos.X - Grid.roadCenter(0)) / pitch + 0.5), 0, Grid.N)
	local b = math.clamp(math.floor((pos.Z - Grid.roadCenter(0)) / pitch + 0.5), 0, Grid.N)
	return a, b
end

return Grid
