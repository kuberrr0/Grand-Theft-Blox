-- Your rank and your career record.
--
-- Rank points ("rep") come from heists, robberies and losing the police.
-- Enough rep and you go up a rank (Shared/Economy.repFor); better cars at
-- the dealership need a higher rank.
--
-- It also keeps count of things for the stats page (press P): deaths,
-- arrests, escapes, money made, the biggest score...
--
-- Attributes on the player, for your screen:
--   Rep    rank points so far
--   Rank   your rank (1-50)
--   Stats  your career numbers (JSON)

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Progress = require(script.Parent.Progress)
local Net = require(script.Parent.Net)

local Career = {}

type Watch = { stars: number, peak: number, died: number, arrested: number }

local watches: { [Player]: Watch } = {}

local function publish(player: Player)
	local data = Progress.get(player)
	if not data or not player.Parent then
		return
	end
	player:SetAttribute("Rep", data.rep)
	player:SetAttribute("Rank", Economy.rankFor(data.rep))
	player:SetAttribute("Stats", HttpService:JSONEncode(data.stats))
end
Career.publish = publish

function Career.rank(player: Player): number
	local data = Progress.get(player)
	return if data then Economy.rankFor(data.rep) else 1
end

-- Give rank points, with a reason shown on screen
function Career.addRep(player: Player, amount: number, reason: string?)
	local data = Progress.get(player)
	if not data or amount <= 0 then
		return
	end
	local before = Economy.rankFor(data.rep)
	data.rep += math.floor(amount)
	local after = Economy.rankFor(data.rep)
	publish(player)
	Net.fire(player, "Rep", math.floor(amount), reason or "")
	if after > before then
		Net.fire(player, "RankUp", after, Economy.title(after), Economy.title(after) ~= Economy.title(before))
		Progress.saveSoon(player)
	end
end

function Career.addStat(player: Player, stat: string, amount: number?)
	Progress.addStat(player, stat, amount)
	publish(player)
end

-- Money made from crime (for the stats page)
function Career.earned(player: Player, amount: number)
	local data = Progress.get(player)
	if data then
		data.stats.earned += math.floor(amount)
		data.stats.bestScore = math.max(data.stats.bestScore, math.floor(amount))
		publish(player)
	end
end

local function hookCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	humanoid.Died:Connect(function()
		local w = watches[player]
		if w then
			w.died = os.clock()
		end
		Career.addStat(player, "deaths")
	end)
end

function Career.start()
	Progress.onLoaded(function(player)
		publish(player)
	end)

	local function added(player: Player)
		watches[player] = { stars = 0, peak = 0, died = -100, arrested = -100 }
		player.CharacterAdded:Connect(function(character)
			hookCharacter(player, character)
		end)
		if player.Character then
			task.spawn(hookCharacter, player, player.Character)
		end
		player:GetAttributeChangedSignal("Arrested"):Connect(function()
			if player:GetAttribute("Arrested") then
				local w = watches[player]
				if w then
					w.arrested = os.clock()
				end
				Career.addStat(player, "arrests")
			end
		end)
		-- losing the police: the stars went away without dying or being
		-- arrested first
		player:GetAttributeChangedSignal("WantedLevel"):Connect(function()
			local w = watches[player]
			if not w then
				return
			end
			local stars = player:GetAttribute("WantedLevel") or 0
			if stars > 0 then
				w.peak = math.max(w.peak, stars)
			elseif w.stars > 0 then
				local now = os.clock()
				if now - w.died > 12 and now - w.arrested > 12 and not player:GetAttribute("Arrested") then
					Career.addStat(player, "escapes")
					Career.addRep(player, w.peak * Economy.Rep.EvadePerStar, "Lost the police")
				end
				w.peak = 0
			end
			w.stars = stars
		end)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		watches[player] = nil
	end)
end

return Career
