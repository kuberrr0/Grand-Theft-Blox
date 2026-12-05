-- The city plan: which district each block belongs to and which
-- buildings stand on it. Blocks are counted from the north-west corner:
-- column 1 is the far west (x), row 1 is the far north (z).
--
-- Each block has four corner lots: NW, NE, SW, SE. "N" and "S" mean the
-- whole north or south half (used by big buildings like the hospital).
-- Lots on the north side face the road to the north, and so on.
--
-- Change a kind here (see BuildingTypes.luau for the list) and press
-- Play to see the new building. Add name = "..." to rename one.

local Layout = {}

Layout.Districts = {
	Downtown = { Color = Color3.fromRGB(80, 160, 230), Blurb = "Financial district" },
	["Palm Heights"] = { Color = Color3.fromRGB(110, 200, 120), Blurb = "Residential" },
	["Neon Row"] = { Color = Color3.fromRGB(255, 70, 180), Blurb = "Nightlife" },
	["Market Square"] = { Color = Color3.fromRGB(255, 190, 60), Blurb = "Shopping" },
	["Civic Center"] = { Color = Color3.fromRGB(90, 140, 255), Blurb = "Public services" },
	["Ironworks"] = { Color = Color3.fromRGB(230, 120, 50), Blurb = "Workshops and services" },
	["Auto Row"] = { Color = Color3.fromRGB(200, 200, 210), Blurb = "Cars and fuel" },
	["Central Plaza"] = { Color = Color3.fromRGB(250, 220, 120), Blurb = "Heart of Palmhaven" },
}

-- Street names (east-west roads from north to south, north-south roads
-- from west to east)
Layout.EastWestRoads = { "Ocean Ave", "Palm St", "Harbor Blvd", "Sunset Ave", "Bay St", "Coral Way", "Shell Rd", "Tide St" }
Layout.NorthSouthRoads = { "Marina Dr", "Grove St", "Main St", "Vista Rd", "Cypress Ave", "Lagoon Dr", "Reef Rd", "Dune St" }

local function lots(list)
	local out = {}
	for _, item in list do
		table.insert(out, { kind = item[1], at = item[2], name = item.name })
	end
	return out
end

-- The hand-made plan for the standard 5 x 5 city. [column][row]
local PLAN_5 = {
	-- column 1 (west)
	{
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Laundromat", "NE" }, { "Convenience", "SW" }, { "Apartments", "SE" } }) },
		{ district = "Neon Row", lots = lots({ { "Nightclub", "NW", name = "PULSE" }, { "Arcade", "NE" }, { "Bar", "SW" }, { "Burger", "SE" } }) },
		{ district = "Neon Row", lots = lots({ { "Cinema", "N" }, { "Nightclub", "SW", name = "VELVET" }, { "Pizzeria", "SE" } }) },
		{ district = "Neon Row", lots = lots({ { "Bar", "NW", name = "Low Tide Tavern" }, { "Tattoo", "NE" }, { "Apartments", "SW" }, { "Convenience", "SE", name = "Night Owl Market" } }) },
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Park", "NE" }, { "Apartments", "SW" }, { "Barber", "SE", name = "Sharp Edge Barbers" } }) },
	},
	-- column 2
	{
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Barber", "NE" }, { "Bakery", "SW" }, { "Apartments", "SE" } }) },
		{ district = "Downtown", lots = lots({ { "Bank", "NW" }, { "Office", "NE" }, { "Jewelry", "SW" }, { "Watch", "SE" } }) },
		{ district = "Downtown", lots = lots({ { "SmallOffice", "NW" }, { "Office", "NE" }, { "Diner", "SW" }, { "Cafe", "SE" } }) },
		{ district = "Civic Center", lots = lots({ { "Hospital", "N" }, { "Pharmacy", "SW", name = "Harbor Drugs" }, { "Florist", "SE" } }) },
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Gym", "NE" }, { "Park", "SW" }, { "Apartments", "SE" } }) },
	},
	-- column 3 (middle)
	{
		{ district = "Civic Center", lots = lots({ { "FireStation", "NW" }, { "Bookstore", "NE" }, { "Police", "S" } }) },
		{ district = "Downtown", lots = lots({ { "Hotel", "NW" }, { "Office", "NE" }, { "Cafe", "SW" }, { "SmallOffice", "SE" } }) },
		{ district = "Central Plaza", plaza = true },
		{ district = "Market Square", lots = lots({ { "Supermarket", "N" }, { "Clothing", "SW", name = "Palm Street Fashion" }, { "Cafe", "SE", name = "Daily Grind" } }) },
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Pharmacy", "NE" }, { "Apartments", "SW" }, { "Parking", "SE" } }) },
	},
	-- column 4
	{
		{ district = "Ironworks", lots = lots({ { "GasStation", "NW" }, { "Hardware", "NE" }, { "Pawn", "SW" }, { "GunShop", "SE" } }) },
		{ district = "Downtown", lots = lots({ { "Office", "NW" }, { "Bank", "NE", name = "Coastal Credit Union" }, { "Electronics", "SW" }, { "Office", "SE" } }) },
		{ district = "Market Square", lots = lots({ { "Clothing", "NW" }, { "Jewelry", "NE", name = "Diamond Coast Jewelry" }, { "Watch", "SW", name = "Second Hand Luxury Watches" }, { "Bookstore", "SE" } }) },
		{ district = "Market Square", lots = lots({ { "Electronics", "NW", name = "Pixel Planet Tech" }, { "Convenience", "NE", name = "Corner Stop" }, { "Apartments", "SW" }, { "Apartments", "SE" } }) },
		{ district = "Ironworks", lots = lots({ { "Hardware", "NW" }, { "GasStation", "NE", name = "Sunrise Gas" }, { "Pawn", "SW" }, { "Bar", "SE" } }) },
	},
	-- column 5 (east)
	{
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Gym", "NE" }, { "Pharmacy", "SW" }, { "Apartments", "SE" } }) },
		{ district = "Market Square", lots = lots({ { "Clothing", "NW", name = "Urban Drift Apparel" }, { "Shoes", "NE" }, { "Florist", "SW" }, { "Cafe", "SE", name = "Morning Tide Coffee" } }) },
		{ district = "Auto Row", lots = lots({ { "Dealership", "N" }, { "GasStation", "SW" }, { "Diner", "SE", name = "Route 9 Diner" } }) },
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Apartments", "NE" }, { "Convenience", "SW" }, { "Apartments", "SE" } }) },
		{ district = "Palm Heights", lots = lots({ { "Apartments", "NW" }, { "Apartments", "NE" }, { "Parking", "SW" }, { "Apartments", "SE" } }) },
	},
}

-- For other city sizes: make a plan from the distance to the middle
local POOLS = {
	Downtown = { "Bank", "Office", "Jewelry", "Watch", "Office", "Cafe", "SmallOffice", "Hotel", "Electronics" },
	["Market Square"] = { "Clothing", "Shoes", "Florist", "Cafe", "Bookstore", "Electronics", "Bakery", "Pizzeria" },
	["Neon Row"] = { "Nightclub", "Bar", "Arcade", "Burger", "Tattoo", "Diner" },
	["Palm Heights"] = { "Apartments", "Apartments", "Apartments", "Laundromat", "Convenience", "Barber", "Gym", "Pharmacy", "Park" },
	["Ironworks"] = { "GasStation", "Hardware", "Pawn", "GunShop", "Parking" },
}

local function generated(n: number, i: number, j: number, rng: Random)
	local mid = math.floor(n / 2)
	if i == mid and j == mid then
		return { district = "Central Plaza", plaza = true }
	end
	local dist = math.max(math.abs(i - mid), math.abs(j - mid))
	local district
	if dist <= 1 then
		district = if (i + j) % 3 == 0 then "Market Square" else "Downtown"
	elseif dist == 2 then
		district = ({ "Neon Row", "Market Square", "Ironworks", "Palm Heights" })[rng:NextInteger(1, 4)]
	else
		district = if rng:NextNumber() < 0.25 then "Ironworks" else "Palm Heights"
	end
	local pool = POOLS[district]
	local list = {}
	for _, at in { "NW", "NE", "SW", "SE" } do
		table.insert(list, { kind = pool[rng:NextInteger(1, #pool)], at = at })
	end
	return { district = district, lots = list }
end

-- Plan for the block in column i, row j (both counted from 0)
function Layout.block(n: number, i: number, j: number, rng: Random)
	if n == 5 then
		local plan = PLAN_5[i + 1][j + 1]
		-- the 5 x 5 plan always puts the plaza in the middle
		return plan
	end
	return generated(n, i, j, rng)
end

return Layout
