-- Tracks how much trouble each player is in.
-- Crimes add "heat". Enough heat gives a star (up to 5).
-- Stay out of trouble for a while and the heat cools off again.
-- The star count is stored on the player as the "WantedLevel" attribute,
-- which the on-screen stars read.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Wanted = {}

local state: { [Player]: { heat: number, lastCrime: number } } = {}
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

local function publish(player: Player)
	local s = state[player]
	if not s then
		return
	end
	player:SetAttribute("WantedLevel", starsFor(s.heat))
	player:SetAttribute("WantedHeat", math.floor(s.heat))
end

function Wanted.addHeat(player: Player, amount: number, reason: string)
	local s = state[player]
	if not s then
		return
	end
	s.heat = math.min(s.heat + amount, MAX_HEAT)
	s.lastCrime = os.clock()
	publish(player)
	noticeEvent:FireClient(player, reason)
end

function Wanted.clear(player: Player)
	local s = state[player]
	if s then
		s.heat = 0
		publish(player)
	end
end

function Wanted.getLevel(player: Player): number
	return player:GetAttribute("WantedLevel") or 0
end

local function onPlayerAdded(player: Player)
	state[player] = { heat = 0, lastCrime = 0 }
	publish(player)
	-- Getting knocked out wipes the slate clean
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

	-- Cool down over time
	task.spawn(function()
		while true do
			local dt = task.wait(0.5)
			local now = os.clock()
			for player, s in state do
				if s.heat > 0 and now - s.lastCrime > Config.Wanted.CalmDownDelay then
					s.heat = math.max(0, s.heat - Config.Wanted.CoolRate * dt)
					publish(player)
				end
			end
		end
	end)
end

return Wanted
