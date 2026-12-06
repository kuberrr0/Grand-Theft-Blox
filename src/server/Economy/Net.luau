-- The messages between the money scripts and your screen.
--
--   Remotes.Economy       (RemoteFunction) your screen asks: buy a car,
--                         call your car, bank money...
--   Remotes.EconomyEvent  (RemoteEvent) the server tells your screen:
--                         a rank up, a big score, open the dealership...

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

type Handler = (Player, ...any) -> (boolean, string?)

local handlers: { [string]: Handler } = {}
local event: RemoteEvent
local lastCall: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any

function Net.start()
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	event = Instance.new("RemoteEvent")
	event.Name = "EconomyEvent"
	event.Parent = remotes

	local fn = Instance.new("RemoteFunction")
	fn.Name = "Economy"
	fn.OnServerInvoke = function(player: Player, action: any, ...)
		if type(action) ~= "string" or not handlers[action] then
			return false, "?"
		end
		-- no hammering the button
		local now = os.clock()
		if now - (lastCall[player] or 0) < 0.15 then
			return false, "Slow down"
		end
		lastCall[player] = now
		local ok, a, b = pcall(handlers[action], player, ...)
		if not ok then
			warn("[Economy] " .. action .. ": " .. tostring(a))
			return false, "Something went wrong"
		end
		return a, b
	end
	fn.Parent = remotes
end

-- Answer a request from a player's screen
function Net.on(action: string, handler: Handler)
	handlers[action] = handler
end

-- Tell one player's screen something
function Net.fire(player: Player, kind: string, ...)
	if event and player.Parent then
		event:FireClient(player, kind, ...)
	end
end

function Net.fireAll(kind: string, ...)
	if event then
		event:FireAllClients(kind, ...)
	end
end

return Net
