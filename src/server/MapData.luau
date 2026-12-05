-- Publishes a plan of the city for the minimap. Your screen can't rely on
-- seeing every building (Roblox only sends the parts near you), so the
-- server writes a light list of shapes into ReplicatedStorage.MapData,
-- which every player always gets.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityLayout = require(script.Parent.World.CityLayout)

local MapData = {}

function MapData.publish(city)
	local old = ReplicatedStorage:FindFirstChild("MapData")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "MapData"

	local blocks = Instance.new("Folder")
	blocks.Name = "Blocks"
	blocks.Parent = root
	for _, block in city.Blocks do
		local item = Instance.new("Configuration")
		item.Name = "Block"
		item:SetAttribute("X", block.x)
		item:SetAttribute("Z", block.z)
		item:SetAttribute("District", block.district)
		local info = CityLayout.Districts[block.district]
		if info then
			item:SetAttribute("Color", info.Color)
		end
		item.Parent = blocks
	end

	local places = Instance.new("Folder")
	places.Name = "Places"
	places.Parent = root
	for _, f in city.Footprints do
		local item = Instance.new("Configuration")
		item.Name = "Place"
		item:SetAttribute("X", f.x)
		item:SetAttribute("Z", f.z)
		item:SetAttribute("W", f.w)
		item:SetAttribute("D", f.d)
		item:SetAttribute("Kind", f.kind)
		item:SetAttribute("Name", f.name)
		item.Parent = places
	end

	-- street names, in the same order the city uses them
	local roads = Instance.new("Folder")
	roads.Name = "Roads"
	roads.Parent = root
	for k, name in CityLayout.EastWestRoads do
		roads:SetAttribute("EW" .. (k - 1), name)
	end
	for k, name in CityLayout.NorthSouthRoads do
		roads:SetAttribute("NS" .. (k - 1), name)
	end

	root:SetAttribute("Ready", true)
	root.Parent = ReplicatedStorage
end

return MapData
