-- Every kind of building in the city: how it looks from outside, what
-- it is called, and which inside it gets. To add a new kind, copy an
-- entry, change the look, and point "interior" at a furnishing function.

local Commerce = require(script.Parent.Interiors.Commerce)
local Food = require(script.Parent.Interiors.Food)
local Leisure = require(script.Parent.Interiors.Leisure)
local Civic = require(script.Parent.Interiors.Civic)

local rgb = Color3.fromRGB
local M = Enum.Material

local Types = {}

local function def(kind: string, spec)
	spec.kind = kind
	spec.label = spec.label or kind
	spec.floors = spec.floors or { 0, 0 }
	spec.trim = spec.trim or rgb(235, 232, 225)
	spec.wallMaterial = spec.wallMaterial or M.Concrete
	Types[kind] = spec
end

-- Money and business ----------------------------------------------------------------------------

def("Bank", {
	label = "Bank",
	names = { "Palmhaven Savings & Trust", "Coastal Credit Union" },
	interior = Commerce.Bank,
	floors = { 3, 5 },
	wall = rgb(225, 215, 195),
	wallMaterial = M.Limestone,
	trim = rgb(245, 240, 230),
	facade = "punched",
	storefront = false,
	signBg = rgb(20, 40, 70),
	signFg = rgb(230, 195, 90),
	signFont = Enum.Font.Garamond,
	floorColor = rgb(235, 232, 225),
	floorMaterial = M.Marble,
	inWall = rgb(240, 232, 215),
	doorFrame = rgb(190, 160, 70),
})

def("Office", {
	label = "Offices",
	names = { "Meridian Tower", "Harborview Plaza", "Sunset Exchange", "Coral Point Offices", "Bayline Center" },
	interior = Commerce.Office,
	floors = { 8, 14 },
	wall = rgb(80, 110, 140),
	trim = rgb(200, 205, 210),
	glass = rgb(70, 110, 150),
	facade = "curtain",
	roof = "antenna",
	signFg = rgb(255, 255, 255),
	signBg = rgb(30, 40, 55),
	floorColor = rgb(200, 200, 205),
	floorMaterial = M.Marble,
	inWall = rgb(230, 232, 235),
	lightColor = rgb(235, 245, 255),
	accent = rgb(40, 110, 160),
})

def("SmallOffice", {
	label = "Offices",
	names = { "Harper & Lane Law", "Seaside Realty", "Bright Shield Insurance", "Palmhaven Dental" },
	interior = Commerce.SmallOffice,
	floors = { 2, 4 },
	wall = rgb(170, 120, 95),
	wallMaterial = M.Brick,
	trim = rgb(230, 225, 210),
	facade = "punched",
	storefront = false,
	signBg = rgb(40, 50, 45),
	signFg = rgb(230, 210, 150),
	signFont = Enum.Font.Garamond,
	floorColor = rgb(120, 85, 60),
	floorMaterial = M.WoodPlanks,
	inWall = rgb(235, 228, 210),
})

def("Hotel", {
	label = "Hotel",
	names = { "Hotel Azure", "The Grand Palm Hotel" },
	interior = Leisure.Hotel,
	floors = { 10, 16 },
	wall = rgb(240, 236, 225),
	trim = rgb(200, 170, 90),
	glass = rgb(60, 90, 120),
	facade = "punched",
	balconies = true,
	roof = "garden",
	signBg = rgb(20, 30, 60),
	signFg = rgb(230, 195, 90),
	signFont = Enum.Font.Garamond,
	signGlow = true,
	awning = rgb(20, 30, 60),
	floorColor = rgb(230, 225, 215),
	floorMaterial = M.Marble,
	inWall = rgb(245, 238, 220),
	doorFrame = rgb(200, 170, 90),
})

-- Shops ------------------------------------------------------------------------------------------

def("Jewelry", {
	label = "Jewelry Store",
	names = { "Gilded Hour Jewelers", "Diamond Coast Jewelry" },
	interior = Commerce.Jewelry,
	floors = { 1, 2 },
	wall = rgb(30, 30, 35),
	wallMaterial = M.Marble,
	trim = rgb(212, 175, 55),
	facade = "bands",
	signFg = rgb(212, 175, 55),
	signFont = Enum.Font.Garamond,
	signBg = rgb(20, 20, 22),
	signGlow = true,
	floorColor = rgb(240, 238, 232),
	floorMaterial = M.Marble,
	inWall = rgb(245, 240, 230),
	doorFrame = rgb(212, 175, 55),
	focus = "jewel",
})

def("Watch", {
	label = "Watch Store",
	names = { "Tempo Watch Boutique", "Second Hand Luxury Watches" },
	interior = Commerce.Jewelry,
	floors = { 1, 3 },
	wall = rgb(45, 50, 60),
	wallMaterial = M.Slate,
	trim = rgb(200, 205, 215),
	facade = "bands",
	signFg = rgb(220, 225, 235),
	signBg = rgb(25, 28, 35),
	signFont = Enum.Font.GothamMedium,
	signGlow = true,
	floorColor = rgb(60, 60, 65),
	floorMaterial = M.Marble,
	inWall = rgb(225, 225, 228),
	doorFrame = rgb(200, 205, 215),
	focus = "watch",
})

def("Clothing", {
	label = "Clothing Store",
	names = { "Thread & Co.", "Urban Drift Apparel", "Palm Street Fashion" },
	interior = Commerce.Clothing,
	floors = { 1, 3 },
	wall = rgb(240, 240, 238),
	trim = rgb(30, 30, 30),
	facade = "bands",
	signFg = rgb(25, 25, 28),
	signFont = Enum.Font.GothamMedium,
	floorColor = rgb(190, 160, 120),
	floorMaterial = M.WoodPlanks,
	inWall = rgb(250, 250, 248),
	awning = rgb(30, 30, 30),
})

def("Shoes", {
	label = "Shoe Store",
	names = { "Stride Sneakers" },
	interior = Commerce.Clothing,
	focus = "shoes",
	floors = { 1, 2 },
	wall = rgb(230, 90, 60),
	wallMaterial = M.SmoothPlastic,
	trim = rgb(250, 250, 250),
	facade = "bands",
	signFg = rgb(255, 255, 255),
	signBg = rgb(30, 30, 35),
	floorColor = rgb(80, 80, 85),
	inWall = rgb(245, 245, 245),
})

def("GunShop", {
	label = "Gun Store & Range",
	names = { "Iron Ridge Outfitters" },
	interior = Commerce.GunShop,
	floors = { 0, 1 },
	wall = rgb(110, 100, 80),
	wallMaterial = M.Brick,
	trim = rgb(60, 60, 55),
	facade = "punched",
	storefront = false,
	signBg = rgb(40, 45, 35),
	signFg = rgb(240, 200, 60),
	signFont = Enum.Font.Michroma,
	floorColor = rgb(120, 115, 105),
	floorMaterial = M.Concrete,
	inWall = rgb(200, 195, 180),
	sideWindows = false,
})

def("Convenience", {
	label = "Convenience Store",
	names = { "QuickMart 24", "Corner Stop", "Night Owl Market" },
	interior = Commerce.Convenience,
	floors = { 0, 3 },
	wall = rgb(235, 225, 205),
	trim = rgb(200, 40, 40),
	facade = "punched",
	signBg = rgb(200, 40, 40),
	signFg = rgb(255, 255, 255),
	signGlow = true,
	awning = rgb(200, 40, 40),
	floorColor = rgb(230, 230, 225),
	lightColor = rgb(240, 250, 255),
})

def("GasStation", {
	label = "Gas Station",
	names = { "PalmFuel", "Sunrise Gas" },
	short = "FUEL",
	interior = Commerce.GasStation,
	floors = { 0, 0 },
	shell = Vector2.new(28, 20), -- a small shop at the back of the lot
	wall = rgb(245, 245, 245),
	trim = rgb(230, 60, 40),
	accent = rgb(230, 60, 40),
	signBg = rgb(230, 60, 40),
	signFg = rgb(255, 255, 255),
	signGlow = true,
	floorColor = rgb(230, 230, 225),
	lightColor = rgb(240, 250, 255),
	sideWindows = false,
})

def("Pharmacy", {
	label = "Pharmacy",
	names = { "WellPoint Pharmacy", "Harbor Drugs" },
	interior = Commerce.Pharmacy,
	floors = { 0, 2 },
	wall = rgb(245, 245, 245),
	trim = rgb(40, 160, 110),
	facade = "bands",
	signBg = rgb(40, 160, 110),
	signFg = rgb(255, 255, 255),
	signGlow = true,
	floorColor = rgb(235, 238, 240),
	lightColor = rgb(240, 250, 255),
})

def("Electronics", {
	label = "Electronics Store",
	names = { "Voltage Electronics", "Pixel Planet Tech" },
	interior = Commerce.Electronics,
	floors = { 1, 3 },
	wall = rgb(35, 40, 50),
	wallMaterial = M.Metal,
	trim = rgb(80, 200, 255),
	facade = "bands",
	glass = rgb(40, 60, 90),
	signFg = rgb(80, 200, 255),
	signBg = rgb(20, 22, 28),
	signGlow = true,
	floorColor = rgb(225, 228, 232),
	lightColor = rgb(235, 245, 255),
})

def("Supermarket", {
	label = "Supermarket",
	names = { "FreshCo Market" },
	interior = Commerce.Supermarket,
	size = "half",
	floors = { 0, 1 },
	wall = rgb(230, 225, 210),
	trim = rgb(60, 120, 60),
	facade = "bands",
	signBg = rgb(60, 120, 60),
	signFg = rgb(255, 255, 255),
	signGlow = true,
	awning = rgb(60, 120, 60),
	awningStripe = rgb(240, 240, 235),
	floorColor = rgb(235, 235, 230),
	lightColor = rgb(240, 250, 255),
	doorWidth = 10,
})

def("Bookstore", {
	label = "Bookstore",
	names = { "Paper Lantern Books" },
	interior = Commerce.Bookstore,
	floors = { 1, 3 },
	wall = rgb(60, 80, 70),
	wallMaterial = M.Brick,
	trim = rgb(220, 210, 180),
	facade = "punched",
	signFg = rgb(240, 225, 180),
	signBg = rgb(40, 55, 48),
	signFont = Enum.Font.Garamond,
	awning = rgb(40, 55, 48),
	floorColor = rgb(140, 100, 70),
	floorMaterial = M.WoodPlanks,
	inWall = rgb(235, 225, 200),
})

def("Pawn", {
	label = "Pawn Shop",
	names = { "Lucky Seven Pawn" },
	interior = Commerce.Pawn,
	floors = { 1, 2 },
	wall = rgb(180, 150, 110),
	wallMaterial = M.Brick,
	trim = rgb(90, 70, 50),
	facade = "punched",
	storefront = false,
	signBg = rgb(240, 200, 40),
	signFg = rgb(20, 20, 20),
	signGlow = true,
	floorColor = rgb(150, 140, 120),
	floorMaterial = M.Concrete,
	inWall = rgb(210, 200, 180),
})

def("Hardware", {
	label = "Hardware Store",
	names = { "Bolt & Board Hardware" },
	interior = Commerce.Hardware,
	floors = { 0, 1 },
	wall = rgb(200, 190, 175),
	wallMaterial = M.Brick,
	trim = rgb(230, 110, 30),
	facade = "punched",
	signBg = rgb(230, 110, 30),
	signFg = rgb(255, 255, 255),
	awning = rgb(230, 110, 30),
	floorColor = rgb(170, 170, 165),
	floorMaterial = M.Concrete,
})

def("Florist", {
	label = "Flower Shop",
	names = { "Petal & Stem" },
	interior = Commerce.Florist,
	floors = { 1, 2 },
	wall = rgb(250, 220, 225),
	wallMaterial = M.Plaster,
	trim = rgb(255, 255, 255),
	facade = "punched",
	signFg = rgb(200, 70, 110),
	signFont = Enum.Font.Fondamento,
	awning = rgb(240, 150, 170),
	awningStripe = rgb(255, 255, 255),
	floorColor = rgb(230, 225, 215),
	floorMaterial = M.Slate,
})

def("Dealership", {
	label = "Car Dealership",
	names = { "Coastline Motors" },
	interior = Commerce.Dealership,
	size = "half",
	floors = { 0, 0 },
	groundHeight = 20,
	wall = rgb(235, 238, 242),
	wallMaterial = M.Metal,
	trim = rgb(30, 30, 35),
	glass = rgb(120, 160, 190),
	signFg = rgb(30, 30, 35),
	signFont = Enum.Font.GothamBlack,
	floorColor = rgb(240, 240, 242),
	floorMaterial = M.Marble,
	lightColor = rgb(245, 250, 255),
	lightBrightness = 1.8,
	doorWidth = 12,
})

-- Food and drink ------------------------------------------------------------------------------

def("Diner", {
	label = "Diner",
	names = { "Sunny Side Diner", "Route 9 Diner" },
	interior = Food.Diner,
	floors = { 0, 0 },
	wall = rgb(240, 240, 235),
	wallMaterial = M.Metal,
	trim = rgb(200, 40, 45),
	signBg = rgb(200, 40, 45),
	signFg = rgb(255, 255, 255),
	signFont = Enum.Font.FredokaOne,
	signGlow = true,
	awning = rgb(200, 40, 45),
	awningStripe = rgb(255, 255, 255),
	floorColor = rgb(245, 245, 240),
	inWall = rgb(250, 240, 220),
})

def("Cafe", {
	label = "Coffee Shop",
	names = { "Bean There Cafe", "Morning Tide Coffee", "Daily Grind" },
	interior = Food.Cafe,
	floors = { 1, 3 },
	wall = rgb(110, 75, 55),
	wallMaterial = M.Brick,
	trim = rgb(235, 225, 205),
	facade = "punched",
	signFg = rgb(245, 230, 200),
	signBg = rgb(60, 40, 30),
	signFont = Enum.Font.Fondamento,
	awning = rgb(40, 90, 60),
	floorColor = rgb(150, 105, 70),
	floorMaterial = M.WoodPlanks,
	inWall = rgb(240, 228, 210),
})

def("Pizzeria", {
	label = "Pizzeria",
	names = { "Slice of Haven" },
	interior = Food.Pizzeria,
	floors = { 1, 2 },
	wall = rgb(220, 200, 170),
	wallMaterial = M.Plaster,
	trim = rgb(40, 130, 60),
	facade = "punched",
	signBg = rgb(40, 130, 60),
	signFg = rgb(255, 255, 255),
	signFont = Enum.Font.FredokaOne,
	awning = rgb(190, 40, 35),
	awningStripe = rgb(255, 255, 255),
	floorColor = rgb(170, 90, 60),
	floorMaterial = M.Slate,
	inWall = rgb(245, 230, 200),
})

def("Burger", {
	label = "Burger Restaurant",
	names = { "Patty Palace" },
	interior = Food.Burger,
	floors = { 0, 0 },
	wall = rgb(250, 195, 40),
	wallMaterial = M.SmoothPlastic,
	trim = rgb(210, 40, 35),
	signBg = rgb(210, 40, 35),
	signFg = rgb(250, 195, 40),
	signFont = Enum.Font.FredokaOne,
	signGlow = true,
	floorColor = rgb(235, 225, 210),
	inWall = rgb(255, 245, 220),
})

def("Bakery", {
	label = "Bakery",
	names = { "Golden Crust Bakery" },
	interior = Food.Bakery,
	floors = { 1, 2 },
	wall = rgb(245, 230, 200),
	wallMaterial = M.Plaster,
	trim = rgb(160, 110, 70),
	facade = "punched",
	signFg = rgb(130, 80, 40),
	signFont = Enum.Font.Fondamento,
	awning = rgb(220, 160, 170),
	awningStripe = rgb(255, 250, 240),
	floorColor = rgb(230, 210, 180),
	floorMaterial = M.Slate,
	inWall = rgb(255, 245, 230),
})

def("Bar", {
	label = "Bar",
	names = { "The Rusty Anchor", "Low Tide Tavern" },
	interior = Food.Bar,
	floors = { 1, 2 },
	wall = rgb(70, 50, 40),
	wallMaterial = M.Brick,
	trim = rgb(40, 30, 25),
	facade = "punched",
	storefront = false,
	signFg = rgb(255, 180, 80),
	signBg = rgb(30, 22, 18),
	signFont = Enum.Font.Fondamento,
	signGlow = true,
	floorColor = rgb(70, 45, 30),
	floorMaterial = M.WoodPlanks,
	inWall = rgb(110, 70, 50),
	inWallMaterial = M.Wood,
	ceilingColor = rgb(60, 40, 30),
	lightColor = rgb(255, 200, 140),
	lightBrightness = 0.8,
	ceilingPanels = false,
})

-- Nightlife and fun -------------------------------------------------------------------------------

def("Nightclub", {
	label = "Nightclub",
	names = { "PULSE", "VELVET" },
	interior = Leisure.Nightclub,
	floors = { 1, 2 },
	wall = rgb(25, 25, 30),
	wallMaterial = M.Metal,
	trim = rgb(255, 40, 150),
	facade = "bands",
	glass = rgb(60, 20, 70),
	storefront = false,
	sideWindows = false,
	signFg = rgb(255, 60, 180),
	signFont = Enum.Font.GothamBlack,
	signGlow = true,
	floorColor = rgb(20, 20, 25),
	inWall = rgb(30, 25, 40),
	ceilingColor = rgb(15, 15, 20),
	lightColor = rgb(170, 80, 255),
	lightBrightness = 0.5,
	ceilingPanels = false,
})

def("Arcade", {
	label = "Arcade",
	names = { "Pixel Palace Arcade" },
	interior = Leisure.Arcade,
	floors = { 0, 1 },
	wall = rgb(60, 30, 110),
	trim = rgb(80, 220, 255),
	facade = "bands",
	glass = rgb(80, 40, 120),
	storefront = false,
	sideWindows = false,
	signFg = rgb(80, 255, 220),
	signFont = Enum.Font.Arcade,
	signGlow = true,
	inWall = rgb(30, 20, 60),
	ceilingColor = rgb(20, 15, 40),
	lightColor = rgb(200, 150, 255),
	lightBrightness = 0.7,
	ceilingPanels = false,
})

def("Cinema", {
	label = "Movie Theater",
	names = { "Starlight Cinema" },
	interior = Leisure.Cinema,
	size = "half",
	floors = { 0, 1 },
	groundHeight = 18,
	wall = rgb(120, 25, 35),
	wallMaterial = M.SmoothPlastic,
	trim = rgb(230, 190, 80),
	facade = "bands",
	storefront = false,
	sideWindows = false,
	signBg = rgb(20, 20, 25),
	signFg = rgb(255, 215, 90),
	signFont = Enum.Font.Bangers,
	signGlow = true,
	floorColor = rgb(60, 20, 25),
	inWall = rgb(70, 25, 35),
	ceilingColor = rgb(30, 15, 20),
	lightBrightness = 0.9,
	doorX = -18,
	doorWidth = 10,
})

def("Gym", {
	label = "Gym",
	names = { "Forge Fitness" },
	interior = Leisure.Gym,
	floors = { 1, 2 },
	wall = rgb(50, 50, 55),
	wallMaterial = M.Concrete,
	trim = rgb(240, 200, 40),
	facade = "bands",
	signFg = rgb(240, 200, 40),
	signBg = rgb(25, 25, 28),
	signFont = Enum.Font.GothamBlack,
	inWall = rgb(220, 220, 220),
	lightColor = rgb(240, 250, 255),
})

def("Barber", {
	label = "Barber Shop",
	names = { "Fade Street Barbers", "Sharp Edge Barbers" },
	interior = Leisure.Barber,
	floors = { 1, 2 },
	wall = rgb(40, 60, 100),
	wallMaterial = M.Brick,
	trim = rgb(240, 240, 240),
	facade = "punched",
	signFg = rgb(255, 255, 255),
	signBg = rgb(30, 30, 35),
	signFont = Enum.Font.Fondamento,
	awning = rgb(220, 30, 40),
	awningStripe = rgb(255, 255, 255),
	floorColor = rgb(240, 240, 240),
	inWall = rgb(235, 235, 230),
	doorX = -6,
})

def("Tattoo", {
	label = "Tattoo Parlor",
	names = { "Ink Tide Tattoo" },
	interior = Leisure.Tattoo,
	floors = { 1, 2 },
	wall = rgb(30, 30, 35),
	wallMaterial = M.Brick,
	trim = rgb(200, 40, 60),
	facade = "punched",
	signFg = rgb(255, 60, 90),
	signFont = Enum.Font.Creepster,
	signGlow = true,
	inWall = rgb(40, 35, 40),
	ceilingColor = rgb(30, 30, 30),
	lightBrightness = 0.9,
})

def("Laundromat", {
	label = "Laundromat",
	names = { "Suds City Laundromat" },
	interior = Leisure.Laundromat,
	floors = { 1, 3 },
	wall = rgb(150, 200, 230),
	wallMaterial = M.SmoothPlastic,
	trim = rgb(255, 255, 255),
	facade = "punched",
	signBg = rgb(40, 110, 190),
	signFg = rgb(255, 255, 255),
	signFont = Enum.Font.FredokaOne,
	floorColor = rgb(225, 230, 235),
	lightColor = rgb(240, 250, 255),
})

-- Homes ----------------------------------------------------------------------------------------

def("Apartments", {
	label = "Apartments",
	names = { "The Palms Residences", "Bayview Lofts", "Coral Court", "Seabreeze Towers", "Marina Heights" },
	interior = Leisure.Apartments,
	floors = { 4, 9 },
	wall = rgb(230, 200, 170),
	wallMaterial = M.Plaster,
	trim = rgb(250, 245, 235),
	facade = "punched",
	balconies = true,
	roof = "watertower",
	storefront = false,
	signFg = rgb(60, 50, 40),
	signFont = Enum.Font.Garamond,
	floorColor = rgb(190, 180, 160),
	floorMaterial = M.Slate,
	inWall = rgb(245, 238, 225),
	colors = { rgb(230, 200, 170), rgb(200, 220, 230), rgb(240, 225, 190), rgb(215, 195, 215), rgb(190, 210, 180) },
})

-- Public services --------------------------------------------------------------------------------

def("Hospital", {
	label = "Hospital",
	names = { "Palmhaven General Hospital" },
	interior = Civic.Hospital,
	size = "half",
	floors = { 5, 6 },
	wall = rgb(240, 242, 245),
	trim = rgb(40, 150, 160),
	glass = rgb(90, 140, 170),
	facade = "bands",
	roof = "helipad",
	storefront = false,
	signFg = rgb(40, 150, 160),
	signFont = Enum.Font.GothamBlack,
	floorColor = rgb(235, 240, 242),
	inWall = rgb(240, 245, 245),
	lightColor = rgb(240, 250, 255),
	lightBrightness = 1.7,
	doorWidth = 12,
})

def("Police", {
	label = "Police Station",
	names = { "Palmhaven Police Dept." },
	interior = Civic.Police,
	size = "half",
	floors = { 2, 3 },
	wall = rgb(175, 170, 160),
	wallMaterial = M.Concrete,
	trim = rgb(25, 45, 90),
	facade = "punched",
	storefront = false,
	signBg = rgb(25, 45, 90),
	signFg = rgb(255, 255, 255),
	signFont = Enum.Font.GothamBlack,
	signGlow = true,
	floorColor = rgb(190, 195, 200),
	inWall = rgb(225, 228, 232),
	lightColor = rgb(240, 250, 255),
	doorWidth = 10,
})

def("FireStation", {
	label = "Fire Station",
	names = { "Fire Station 7" },
	interior = Civic.FireStation,
	floors = { 1, 1 },
	groundHeight = 18,
	wall = rgb(170, 50, 40),
	wallMaterial = M.Brick,
	trim = rgb(240, 235, 225),
	facade = "punched",
	storefront = false,
	garage = true,
	doorWidth = 16,
	signBg = rgb(240, 235, 225),
	signFg = rgb(170, 30, 30),
	signFont = Enum.Font.GothamBlack,
	floorColor = rgb(150, 150, 150),
	floorMaterial = M.Concrete,
	inWall = rgb(220, 215, 205),
})

return Types
