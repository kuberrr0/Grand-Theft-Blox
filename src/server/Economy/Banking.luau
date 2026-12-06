-- Your bank account: pay money in or take it out at a bank teller or a
-- cash machine (outside every bank and inside convenience stores).
--
-- Money in the bank is safe. The hospital bill and police fines only come
-- out of the cash you carry, so bank your money before you go looking for
-- trouble. Buying things still works: the shops take the rest by card.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local Loadout = require(script.Parent.Parent.Combat.Loadout)
local Util = require(script.Parent.Util)
local Net = require(script.Parent.Net)

local Banking = {}

local T = 1 -- wall thickness (World/Shell)
local points: { BasePart } = {}

local function add(room: Util.Room, cf: CFrame, label: string, object: string)
	local part = Util.prompt(room.model, cf, {
		action = label,
		object = object,
		distance = 9,
		shop = "Bank",
		name = "BankingSpot",
	})
	table.insert(points, part)
end

function Banking.start()
	Util.eachRoom({ "Bank" }, function(room)
		-- the teller windows (stand on the customer side of the glass)
		local len = 2 * room.hx - 10
		local cx = -room.hx + len / 2
		local counterZ = room.hz - 9
		add(room, room.cf * CFrame.new(cx, 3.2, counterZ - 1.8), "Banking", room.name)
		-- the cash machine outside the front
		add(room, room.cf * CFrame.new(room.hx + T - 4, 2.4, -(room.hz + T) - 2.6), "Use ATM", room.name .. " ATM")
	end)
	Util.eachRoom({ "Convenience", "Convenience Store" }, function(room)
		add(room, room.cf * CFrame.new(-room.hx + 3.4, 3, -room.hz + 3), "Use ATM", "ATM")
	end)

	-- deposit (positive) or withdraw (negative); 0 = everything
	Net.on("Bank", function(player, op: any, amount: any)
		if not Util.near(player, points, 16) then
			return false, "Walk up to a teller or a cash machine"
		end
		if op ~= "deposit" and op ~= "withdraw" then
			return false, "?"
		end
		if type(amount) ~= "number" or amount ~= amount or amount < 0 or amount > 1e12 then
			return false, "?"
		end
		amount = math.floor(amount)
		if op == "deposit" then
			local want = if amount == 0 then Loadout.cash(player) else amount
			if want <= 0 then
				return false, "You have no cash on you"
			end
			if Loadout.cash(player) < want then
				return false, "You don't have that much cash"
			end
			local moved = Loadout.transfer(player, want)
			return true, "Paid in " .. Economy.money(moved)
		else
			local want = if amount == 0 then Loadout.bank(player) else amount
			if want <= 0 then
				return false, "Your account is empty"
			end
			if Loadout.bank(player) < want then
				return false, "Not enough in your account"
			end
			local moved = -Loadout.transfer(player, -want)
			return true, "Took out " .. Economy.money(moved)
		end
	end)
end

return Banking
