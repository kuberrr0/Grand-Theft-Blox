-- Automatic sliding glass doors. Every building's front door slides open
-- when someone walks up to it and closes again after they leave.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Doors = {}

local OPEN_DISTANCE = 11
local CHECK_EVERY = 0.2
local TWEEN = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Door = {
	center: Vector3,
	panels: { { part: BasePart, closed: CFrame, open: CFrame } },
	isOpen: boolean,
}

local doors: { Door } = {}

-- panels: list of { part, closed CFrame, open CFrame }
function Doors.add(center: Vector3, panels: { { part: BasePart, closed: CFrame, open: CFrame } })
	table.insert(doors, { center = center, panels = panels, isOpen = false })
end

local function setOpen(door: Door, open: boolean)
	door.isOpen = open
	for _, panel in door.panels do
		TweenService:Create(panel.part, TWEEN, { CFrame = if open then panel.open else panel.closed }):Play()
	end
end

function Doors.start()
	task.spawn(function()
		while true do
			task.wait(CHECK_EVERY)
			local spots = {}
			for _, player in Players:GetPlayers() do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root then
					table.insert(spots, root.Position)
				end
			end
			for _, door in doors do
				local near = false
				for _, pos in spots do
					local offset = pos - door.center
					if math.abs(offset.Y) < 12 and Vector3.new(offset.X, 0, offset.Z).Magnitude < OPEN_DISTANCE then
						near = true
						break
					end
				end
				if near ~= door.isOpen then
					setOpen(door, near)
				end
			end
		end
	end)
end

return Doors
