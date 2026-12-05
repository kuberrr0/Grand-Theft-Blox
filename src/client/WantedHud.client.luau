-- The wanted stars in the top-right corner, short "what you did"
-- messages, and a welcome note when you join.
--
-- While the police are after you the stars are bright yellow. Once they
-- lose sight of you the stars blink grey and a bar under them fills up:
-- when it's full, you've got away.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local MAX_STARS = Config.Wanted.MaxStars
local ON_COLOR = Color3.fromRGB(255, 205, 50)
local OFF_COLOR = Color3.fromRGB(70, 70, 75)

local gui = Instance.new("ScreenGui")
gui.Name = "WantedHud"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Stars ------------------------------------------------------------------------

local panel = Instance.new("Frame")
panel.Name = "Wanted"
panel.AnchorPoint = Vector2.new(1, 0)
panel.Position = UDim2.new(1, -20, 0, 12)
panel.Size = UDim2.fromOffset(MAX_STARS * 40, 44)
panel.BackgroundTransparency = 1
panel.Parent = gui

local layout = Instance.new("UIListLayout")
layout.FillDirection = Enum.FillDirection.Horizontal
layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, 2)
layout.Parent = panel

local stars: { TextLabel } = {}
for i = 1, MAX_STARS do
	local star = Instance.new("TextLabel")
	star.Name = "Star" .. i
	star.LayoutOrder = i
	star.Size = UDim2.fromOffset(38, 44)
	star.BackgroundTransparency = 1
	star.Font = Enum.Font.GothamBlack
	star.TextSize = 38
	star.Text = "★"
	star.TextColor3 = OFF_COLOR
	star.TextStrokeTransparency = 0.2
	star.Parent = panel
	stars[i] = star
end

local notice = Instance.new("TextLabel")
notice.Name = "Notice"
notice.AnchorPoint = Vector2.new(1, 0)
notice.Position = UDim2.new(1, -20, 0, 210)
notice.Size = UDim2.fromOffset(320, 30)
notice.BackgroundTransparency = 1
notice.Font = Enum.Font.GothamBold
notice.TextSize = 20
notice.TextColor3 = Color3.fromRGB(255, 90, 90)
notice.TextStrokeTransparency = 0.3
notice.TextXAlignment = Enum.TextXAlignment.Right
notice.TextTransparency = 1
notice.TextStrokeTransparency = 1
notice.Text = ""
notice.Parent = gui

-- "getting away" bar under the stars
local evadeBack = Instance.new("Frame")
evadeBack.Name = "Evade"
evadeBack.AnchorPoint = Vector2.new(1, 0)
evadeBack.Position = UDim2.new(1, -22, 0, 54)
evadeBack.Size = UDim2.fromOffset(MAX_STARS * 40 - 6, 4)
evadeBack.BackgroundColor3 = OFF_COLOR
evadeBack.BorderSizePixel = 0
evadeBack.Visible = false
evadeBack.Parent = gui
local evadeFill = Instance.new("Frame")
evadeFill.Size = UDim2.fromScale(0, 1)
evadeFill.BackgroundColor3 = Color3.fromRGB(120, 230, 120)
evadeFill.BorderSizePixel = 0
evadeFill.Parent = evadeBack

local shownLevel = 0
local flashId = 0
local SEARCH_COLOR = Color3.fromRGB(190, 190, 200)

local function paint(level: number)
	local searching = player:GetAttribute("WantedSearch") == true
	-- while they've lost you, the stars blink grey
	local dim = searching and (os.clock() * 2) % 1 < 0.5
	for i, star in stars do
		star.TextColor3 = if i <= level then (if dim then SEARCH_COLOR else ON_COLOR) else OFF_COLOR
	end
end

local function flash(level: number)
	flashId += 1
	local myId = flashId
	task.spawn(function()
		for _ = 1, 4 do
			if flashId ~= myId then
				return
			end
			paint(level - 1)
			task.wait(0.12)
			paint(level)
			task.wait(0.12)
		end
	end)
end

local function refresh()
	local level = player:GetAttribute("WantedLevel") or 0
	paint(level)
	if level > shownLevel then
		flash(level)
	end
	shownLevel = level
end

player:GetAttributeChangedSignal("WantedLevel"):Connect(refresh)
refresh()

task.spawn(function()
	while true do
		task.wait(0.25)
		local level = player:GetAttribute("WantedLevel") or 0
		local searching = level > 0 and player:GetAttribute("WantedSearch") == true
		evadeBack.Visible = searching
		evadeFill.Size = UDim2.fromScale(math.clamp(player:GetAttribute("EvadeProgress") or 0, 0, 1), 1)
		if level > 0 then
			paint(level)
		end
	end
end)

local noticeId = 0
local function showNotice(text: string)
	noticeId += 1
	local myId = noticeId
	notice.Text = text
	-- crimes are red, getting away is green, anything else white
	notice.TextColor3 = if string.find(text, "lost the police", 1, true)
		then Color3.fromRGB(120, 230, 120)
		elseif string.sub(text, -1) == "!" then Color3.fromRGB(255, 90, 90)
		else Color3.new(1, 1, 1)
	notice.TextTransparency = 0
	notice.TextStrokeTransparency = 0.3
	task.delay(2, function()
		if noticeId == myId then
			TweenService:Create(notice, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local crimeNotice = remotes:WaitForChild("CrimeNotice") :: RemoteEvent
crimeNotice.OnClientEvent:Connect(showNotice)

-- Welcome note --------------------------------------------------------------

local welcome = Instance.new("TextLabel")
welcome.Name = "Welcome"
welcome.AnchorPoint = Vector2.new(0.5, 0)
welcome.Position = UDim2.new(0.5, 0, 0, 70)
welcome.Size = UDim2.fromOffset(900, 70)
welcome.BackgroundTransparency = 1
welcome.Font = Enum.Font.GothamBlack
welcome.TextSize = 24
welcome.TextColor3 = Color3.new(1, 1, 1)
welcome.TextStrokeTransparency = 0.3
welcome.Text = "Welcome to "
	.. Config.City.Name
	.. "\nPress E by a car to drive. Visit the gun store (W on the map) to arm up"
welcome.Parent = gui
task.delay(8, function()
	TweenService:Create(welcome, TweenInfo.new(1), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end)
