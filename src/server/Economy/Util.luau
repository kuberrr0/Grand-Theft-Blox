-- Small helpers the money scripts share: finding the rooms of a kind of
-- building, putting an "E" prompt somewhere, and checking where a player is.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Places = require(script.Parent.Parent.Combat.Places)

local Util = {}

export type Room = Places.Room

-- Every room of these kinds of building. Each kind is given by both its
-- label and its short name (Zone parts carry the label, e.g. "Car Dealership").
function Util.rooms(kinds: { string }): { Room }
	local out, seen = {}, {}
	for _, kind in kinds do
		for _, room in Places.rooms(kind) do
			if not seen[room.model] then
				seen[room.model] = true
				table.insert(out, room)
			end
		end
	end
	return out
end

-- An invisible spot with an "E" prompt on it
function Util.prompt(
	parent: Instance,
	cf: CFrame,
	options: {
		action: string,
		object: string?,
		hold: number?,
		distance: number?,
		shop: string?,
		name: string?,
	}
): (Part, ProximityPrompt)
	local part = Instance.new("Part")
	part.Name = options.name or "EconomySpot"
	part.Size = Vector3.new(1, 1, 1)
	part.CFrame = cf
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Parent = parent
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = options.action
	prompt.ObjectText = options.object or ""
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = options.hold or 0
	prompt.MaxActivationDistance = options.distance or 9
	prompt.RequiresLineOfSight = false
	if options.shop then
		prompt:SetAttribute("Shop", options.shop)
	end
	prompt.Parent = part
	return part, prompt
end

function Util.root(player: Player): (BasePart?, Humanoid?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil, nil
	end
	return root, humanoid
end

-- Is the player within `range` studs of any of these parts?
function Util.near(player: Player, parts: { BasePart }, range: number): BasePart?
	local root = Util.root(player)
	if not root then
		return nil
	end
	for _, part in parts do
		if part.Parent and (part.Position - root.Position).Magnitude <= range then
			return part
		end
	end
	return nil
end

-- Is a point inside a room (with a little margin)?
function Util.inRoom(room: Room, pos: Vector3, margin: number?): boolean
	local m = margin or 0
	local p = room.cf:PointToObjectSpace(pos)
	return math.abs(p.X) <= room.hx + m and math.abs(p.Z) <= room.hz + m and p.Y > -4 and p.Y < 30
end

-- The little pop-up in the corner (same as picking things up)
function Util.toast(player: Player, text: string, color: Color3?)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local toast = remotes and remotes:FindFirstChild("Toast") :: RemoteEvent?
	if toast and player.Parent then
		toast:FireClient(player, text, color)
	end
end

function Util.sound(parent: Instance, id: string, volume: number, speed: number?, looped: boolean?): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = speed or 1
	s.Looped = looped == true
	s.RollOffMaxDistance = 260
	s.RollOffMinDistance = 12
	s.Parent = parent
	s:Play()
	return s
end

return Util
