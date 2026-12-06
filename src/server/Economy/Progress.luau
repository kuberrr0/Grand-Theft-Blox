-- Saving your progress between visits: cash, money in the bank, weapons
-- and ammo, the cars you own, your rank and your career stats.
--
-- It uses Roblox's DataStores. Your save is loaded when you join, saved
-- every 90 seconds while you play (Shared/Economy.Save), when you leave,
-- and when the server shuts down.
--
-- TESTING IN STUDIO: Studio can only reach the save files if the game is
-- published to Roblox and "Enable Studio Access to API Services" is on
-- (Home > Game Settings > Security). Without it the game still works, but
-- nothing is kept when you stop (the screen says "Saving off").
--
-- Other scripts read and change the save through Progress.get(player).
-- Scripts that keep their own copy of something (Combat/Loadout keeps
-- your weapons) add a "collector" with Progress.onCollect, which copies it
-- into the save just before it's written.
--
-- The player's SaveStatus attribute tells your screen what's going on:
--   loading, ready, saving, saved, off (Studio, no access), failed

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Economy = require(Shared:WaitForChild("Economy"))

local Progress = {}

local S = Economy.Save
local VERSION = 1

export type Stats = {
	earned: number, -- all money ever made from crime
	heists: number, -- bank jobs and jewelry jobs you got away with
	bankJobs: number,
	jewelJobs: number,
	robberies: number, -- tills emptied
	bestScore: number, -- the biggest single take
	carsBought: number,
	deaths: number,
	arrests: number,
	escapes: number, -- times you lost the police
	playTime: number, -- seconds
}

export type OwnedCar = {
	id: string,
	kind: string,
	color: { number },
	paid: number,
	bought: number,
	wrecked: boolean?, -- blown up: costs the insurance fee to get back
}

export type Data = {
	version: number,
	cash: number,
	bank: number,
	weapons: { [string]: { mag: number, reserve: number } },
	cars: { OwnedCar },
	rep: number,
	stats: Stats,
	created: number,
	lastPlayed: number,
}

type Session = {
	data: Data,
	loaded: boolean,
	canSave: boolean, -- false if loading failed: never overwrite a save we couldn't read
	joined: number,
	saving: boolean,
	lastSave: number,
}

local store: DataStore? = nil
local apiOff = false -- Studio without API access: play on without saving
local sessions: { [Player]: Session } = {}
local loading: { [Player]: boolean } = {}
local collectors: { (Player, Data) -> () } = {}
local loadedHandlers: { (Player, Data) -> () } = {}

local function defaultData(): Data
	return {
		version = VERSION,
		cash = Config.Combat.StartingCash,
		bank = 0,
		weapons = {},
		cars = {},
		rep = 0,
		stats = {
			earned = 0,
			heists = 0,
			bankJobs = 0,
			jewelJobs = 0,
			robberies = 0,
			bestScore = 0,
			carsBought = 0,
			deaths = 0,
			arrests = 0,
			escapes = 0,
			playTime = 0,
		},
		created = os.time(),
		lastPlayed = os.time(),
	}
end

local function num(v: any, fallback: number): number
	if type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge then
		return v
	end
	return fallback
end

-- Fill in anything missing or broken in a save read from the store, so a
-- save from an older version of the game still loads
local function clean(raw: any): Data
	local data = defaultData()
	if type(raw) ~= "table" then
		return data
	end
	data.cash = math.max(0, math.floor(num(raw.cash, data.cash)))
	data.bank = math.max(0, math.floor(num(raw.bank, 0)))
	data.rep = math.max(0, math.floor(num(raw.rep, 0)))
	data.created = num(raw.created, data.created)
	data.lastPlayed = num(raw.lastPlayed, data.lastPlayed)
	if type(raw.weapons) == "table" then
		for id, w in raw.weapons do
			if type(id) == "string" and type(w) == "table" then
				data.weapons[id] = { mag = math.max(0, num(w.mag, 0)), reserve = math.max(0, num(w.reserve, 0)) }
			end
		end
	end
	if type(raw.cars) == "table" then
		for _, c in raw.cars do
			if type(c) == "table" and type(c.kind) == "string" and Economy.car(c.kind) then
				local col = if type(c.color) == "table" then c.color else { 236, 234, 228 }
				table.insert(data.cars, {
					id = if type(c.id) == "string" then c.id else HttpService:GenerateGUID(false),
					kind = c.kind,
					color = { num(col[1], 236), num(col[2], 234), num(col[3], 228) },
					paid = num(c.paid, 0),
					bought = num(c.bought, os.time()),
					wrecked = c.wrecked == true,
				})
			end
		end
	end
	if type(raw.stats) == "table" then
		for k, v in data.stats :: any do
			(data.stats :: any)[k] = math.max(0, num(raw.stats[k], v))
		end
	end
	return data
end

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function setStatus(player: Player, status: string)
	if player.Parent then
		player:SetAttribute("SaveStatus", status)
	end
end

local function isAccessError(err: any): boolean
	local e = tostring(err)
	return e:find("API Services", 1, true) ~= nil
		or e:find("StudioAccessToApisNotAllowed", 1, true) ~= nil
		or e:find("403", 1, true) ~= nil
		or e:find("must publish", 1, true) ~= nil
end

local function getStore(): DataStore?
	if store or apiOff then
		return store
	end
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(S.StoreName, S.Scope)
	end)
	if ok then
		store = result
	else
		warn("[Save] DataStores unavailable: " .. tostring(result))
		apiOff = true
	end
	return store
end

-- Wait until a request of this kind is allowed, so a busy server doesn't
-- get its saves throttled
local function waitForBudget(kind: Enum.DataStoreRequestType, maxWait: number)
	local waited = 0
	while waited < maxWait do
		local ok, budget = pcall(function()
			return DataStoreService:GetRequestBudgetForRequestType(kind)
		end)
		if not ok or budget > 0 then
			return
		end
		waited += task.wait(0.5)
	end
end

local function lockIsFresh(raw: any): boolean
	local lock = type(raw) == "table" and raw.lock
	return type(lock) == "table"
		and lock.job ~= game.JobId
		and type(lock.time) == "number"
		and os.time() - lock.time < S.LockTimeout
end

-- Copy everything other scripts keep into the save
function Progress.collect(player: Player)
	local session = sessions[player]
	if not session or not session.loaded then
		return
	end
	local data = session.data
	for _, fn in collectors do
		local ok, err = pcall(fn, player, data)
		if not ok then
			warn("[Save] collector failed: " .. tostring(err))
		end
	end
	data.stats.playTime += os.clock() - session.joined
	session.joined = os.clock()
	data.lastPlayed = os.time()
end

local function serialise(data: Data, release: boolean): any
	-- a plain copy, plus the lock that keeps other servers off it
	local out = HttpService:JSONDecode(HttpService:JSONEncode(data))
	out.lock = if release then nil else { job = game.JobId, time = os.time() }
	return out
end

local function write(player: Player, release: boolean): boolean
	local session = sessions[player]
	local ds = getStore()
	if not session or not session.canSave or not ds then
		return false
	end
	while session.saving do
		task.wait(0.2)
	end
	session.saving = true
	setStatus(player, "saving")
	Progress.collect(player)
	local payload = serialise(session.data, release)
	local saved = false
	for attempt = 1, 4 do
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync, 6)
		local stolen = false
		local ok, err = pcall(function()
			ds:UpdateAsync(keyFor(player), function(old)
				-- another server has taken over this save (they rejoined
				-- somewhere else): don't overwrite their newer progress
				if lockIsFresh(old) then
					stolen = true
					return nil
				end
				return payload
			end)
		end)
		if ok then
			saved = not stolen
			if stolen then
				session.canSave = false
				warn("[Save] " .. player.Name .. "'s save is now owned by another server")
			end
			break
		end
		warn(("[Save] saving %s failed (try %d): %s"):format(player.Name, attempt, tostring(err)))
		task.wait(attempt * 1.5)
	end
	session.saving = false
	session.lastSave = os.clock()
	setStatus(player, if saved then "saved" else "failed")
	return saved
end

-- Save now (yields). Returns true if it worked.
function Progress.save(player: Player): boolean
	return write(player, false)
end

-- Save soon, without waiting (after something big: a heist, buying a car)
function Progress.saveSoon(player: Player)
	task.spawn(write, player, false)
end

local function loadFromStore(player: Player): (any, boolean)
	local ds = getStore()
	if not ds then
		return nil, false
	end
	local result: any = nil
	local claimed = false
	for attempt = 1, 8 do
		if not player.Parent then
			return nil, false
		end
		waitForBudget(Enum.DataStoreRequestType.UpdateAsync, 6)
		local locked = false
		local ok, err = pcall(function()
			ds:UpdateAsync(keyFor(player), function(old)
				-- still open on another server (they only just left it):
				-- give that server a few seconds to finish saving. After
				-- a few tries the lock is taken anyway.
				if lockIsFresh(old) and attempt < 6 then
					locked = true
					return nil
				end
				result = old
				local claim = if type(old) == "table" then table.clone(old) else serialise(defaultData(), false)
				claim.lock = { job = game.JobId, time = os.time() }
				return claim
			end)
		end)
		if ok and not locked then
			claimed = true
			break
		end
		if not ok then
			if isAccessError(err) then
				apiOff = true
				warn(
					"[Save] Studio can't reach the save files. Turn on Game Settings > Security > "
						.. "Enable Studio Access to API Services to test saving."
				)
				return nil, false
			end
			warn(("[Save] loading %s failed (try %d): %s"):format(player.Name, attempt, tostring(err)))
		end
		task.wait(if locked then 4 else attempt * 1.5)
	end
	return result, claimed
end

-- Load a player's save (yields the first time). Always returns data: a
-- fresh start if there's no save or it couldn't be read.
function Progress.load(player: Player): Data
	local existing = sessions[player]
	if existing and existing.loaded then
		return existing.data
	end
	if loading[player] then
		while loading[player] and player.Parent do
			task.wait(0.1)
		end
		local s = sessions[player]
		return if s then s.data else defaultData()
	end
	loading[player] = true
	setStatus(player, "loading")
	local raw, claimed = loadFromStore(player)
	local data = clean(raw)
	local session: Session = {
		data = data,
		loaded = true,
		canSave = claimed,
		joined = os.clock(),
		saving = false,
		lastSave = os.clock(),
	}
	sessions[player] = session
	loading[player] = nil
	if apiOff then
		setStatus(player, "off")
	elseif not claimed then
		setStatus(player, "failed")
	else
		setStatus(player, "ready")
	end
	player:SetAttribute("Returning", raw ~= nil)
	for _, fn in loadedHandlers do
		task.spawn(fn, player, data)
	end
	return data
end

-- The live save of someone who has loaded in (nil before that)
function Progress.get(player: Player): Data?
	local s = sessions[player]
	return if s and s.loaded then s.data else nil
end

function Progress.onCollect(fn: (Player, Data) -> ())
	table.insert(collectors, fn)
end

function Progress.onLoaded(fn: (Player, Data) -> ())
	table.insert(loadedHandlers, fn)
	for player, s in sessions do
		if s.loaded then
			task.spawn(fn, player, s.data)
		end
	end
end

function Progress.addStat(player: Player, stat: string, amount: number?)
	local data = Progress.get(player)
	if data and (data.stats :: any)[stat] ~= nil then
		(data.stats :: any)[stat] += amount or 1
	end
end

function Progress.isSaving(): boolean
	return not apiOff
end

function Progress.start()
	getStore()
	local function added(player: Player)
		task.spawn(Progress.load, player)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do
		added(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		-- wait out a load that's still going, then write one last time and
		-- let go of the lock so the next server can have it straight away
		while loading[player] do
			task.wait(0.2)
		end
		write(player, true)
		sessions[player] = nil
	end)

	-- autosave
	task.spawn(function()
		while true do
			task.wait(5)
			for player, session in sessions do
				if session.loaded and session.canSave and os.clock() - session.lastSave > S.AutosaveEvery then
					task.spawn(write, player, false)
				end
			end
		end
	end)

	-- the server is shutting down: save everyone at once
	game:BindToClose(function()
		if RunService:IsStudio() and apiOff then
			return
		end
		local pending = 0
		for player in sessions do
			pending += 1
			task.spawn(function()
				write(player, true)
				pending -= 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.2)
		end
	end)
end

return Progress
