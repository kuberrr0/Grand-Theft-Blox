-- Tracks how much trouble each player is in.
-- Crimes add "heat". Enough heat gives a star (up to 5).
--
-- Once you have a star, the police are after you, and the stars only go
-- away when they lose you: get out of sight of every officer, patrol car
-- and the helicopter, and stay hidden for a while (longer with more stars,
-- see Config.Wanted.EvadeTime). Any officer who sees you resets the clock.
-- Below one star, heat simply fades after a quiet spell.
--
-- Attributes on the player, read by the on-screen stars:
--   WantedLevel    stars (0-5)
--   WantedHeat     heat
--   WantedSearch   true while the police have lost sight of you
--   EvadeProgress  0..1, how close you are to losing them

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Wanted = {}

type State = { heat: number, lastCrime: number, lastSeen: number, seenAt: Vector3? }

local state: { [Player]: State } = {}
local noticeEvent: RemoteEvent

local thresholds = Config.Wanted.StarThresholds
local MAX_HEAT = thresholds[#thresholds] + 60

local function starsFor(heat: number): number
	local stars = 0
	for i, needed in thresholds do
		if heat >= needed then
			stars = i
		end
	end
	return math.min(stars, Config.Wanted.MaxStars)
end

local function rootPos(player: Player): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root and root.Position
end

local function publish(player: Player)
	local s = state[player]
	if not s then
		return
	end
	local stars = starsFor(s.heat)
	player:SetAttribute("WantedLevel", stars)
	player:SetAttribute("WantedHeat", math.floor(s.heat))
	local unseen = os.clock() - s.lastSeen
	local evade = Config.Wanted.EvadeTime[math.max(stars, 1)] or 15
	player:SetAttribute("WantedSearch", stars > 0 and unseen > 2)
	player:SetAttribute("EvadeProgress", if stars > 0 then math.clamp(unseen / evade, 0, 1) else 0)
end

function Wanted.addHeat(player: Player, amount: number, reason: string)
	local s = state[player]
	if not s then
		return
	end
	s.heat = math.min(s.heat + amount, MAX_HEAT)
	s.lastCrime = os.clock()
	-- committing a crime gives your position away
	s.lastSeen = os.clock()
	s.seenAt = rootPos(player)
	publish(player)
	noticeEvent:FireClient(player, reason)
end

-- Make sure they have at least this many stars
function Wanted.atLeast(player: Player, stars: number, reason: string)
	local s = state[player]
	if not s then
		return
	end
	local need = thresholds[math.clamp(stars, 1, #thresholds)]
	if s.heat < need then
		Wanted.addHeat(player, need - s.heat, reason)
	end
end

-- An officer (or the helicopter) can see them right now
function Wanted.spotted(player: Player, position: Vector3?)
	local s = state[player]
	if not s then
		return
	end
	s.lastSeen = os.clock()
	s.seenAt = position or rootPos(player)
end

-- Where the police last saw them, and how many seconds ago
function Wanted.lastKnown(player: Player): (Vector3?, number)
	local s = state[player]
	if not s then
		return nil, math.huge
	end
	return s.seenAt, os.clock() - s.lastSeen
end

function Wanted.clear(player: Player)
	local s = state[player]
	if s then
		s.heat = 0
		s.seenAt = nil
		publish(player)
	end
end

function Wanted.getLevel(player: Player): number
	return player:GetAttribute("WantedLevel") or 0
end

-- Tell a player something (the red text under the stars)
function Wanted.notify(player: Player, text: string)
	if noticeEvent then
		noticeEvent:FireClient(player, text)
	end
end

local function onPlayerAdded(player: Player)
	state[player] = { heat = 0, lastCrime = 0, lastSeen = 0, seenAt = nil }
	publish(player)
	-- Dying (or being arrested) wipes the slate clean
	player.CharacterAdded:Connect(function()
		Wanted.clear(player)
	end)
end

function Wanted.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	noticeEvent = Instance.new("RemoteEvent")
	noticeEvent.Name = "CrimeNotice"
	noticeEvent.Parent = remotes

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)

	task.spawn(function()
		while true do
			local dt = task.wait(0.25)
			local now = os.clock()
			for player, s in state do
				local stars = starsFor(s.heat)
				if stars == 0 then
					-- small stuff fades on its own
					if s.heat > 0 and now - s.lastCrime > Config.Wanted.CalmDownDelay then
						s.heat = math.max(0, s.heat - Config.Wanted.CoolRate * dt)
					end
				else
					local evade = Config.Wanted.EvadeTime[stars] or 15
					if now - s.lastSeen > evade then
						s.heat = 0
						s.seenAt = nil
						noticeEvent:FireClient(player, "You lost the police")
					end
				end
				publish(player)
			end
		end
	end)
end

return Wanted
