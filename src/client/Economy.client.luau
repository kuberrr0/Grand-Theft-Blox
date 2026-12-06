-- Money and progress on your screen:
--   * your bank balance and rank under your cash, and whether you're saved
--   * the heist bar (what's happening, the drill, the loot in your bag)
--   * big banners for a score and for ranking up
--   * the car dealership, the bank / cash machine, and your garage and
--     stats page (press P)
--   * a marker over your own car when it's out
--
-- The server does the real work (Server/Economy); this only shows things
-- and asks it to buy, bank or call a car.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Economy"))
local VehicleTypes = require(Shared:WaitForChild("VehicleTypes"))
local Weapons = require(Shared:WaitForChild("Weapons"))
local Fx = require(script.Parent:WaitForChild("CombatFx"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local econ = remotes:WaitForChild("Economy") :: RemoteFunction
local econEvent = remotes:WaitForChild("EconomyEvent") :: RemoteEvent

local rgb = Color3.fromRGB
local money = Economy.money

local GOLD = rgb(240, 200, 60)
local GREEN = rgb(120, 230, 120)
local BLUE = rgb(110, 170, 255)
local PANEL = rgb(16, 17, 20)
local DIM = rgb(150, 150, 162)

local function make(class: string, parent: Instance?, props: { [string]: any }): any
	local o = Instance.new(class)
	for k, v in props do
		(o :: any)[k] = v
	end
	o.Parent = parent
	return o
end

local function corner(parent: Instance, r: number)
	make("UICorner", parent, { CornerRadius = UDim.new(0, r) })
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local base = {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = "",
	}
	for k, v in props do
		base[k] = v
	end
	return make("TextLabel", parent, base)
end

local function button(parent: Instance, props: { [string]: any }): TextButton
	local base = {
		BackgroundColor3 = rgb(40, 40, 46),
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextColor3 = Color3.new(1, 1, 1),
		AutoButtonColor = true,
		Text = "",
	}
	for k, v in props do
		base[k] = v
	end
	local b = make("TextButton", parent, base)
	corner(b, 8)
	return b
end

local function click()
	Fx.uiSound(Weapons.Sounds.Buy, 0.25, 2)
end

local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
	Name = "EconomyHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 4,
})

-- Bank, rank and saving, under your cash ------------------------------------------------------------

local bankLabel = label(gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 110),
	Size = UDim2.fromOffset(260, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextColor3 = rgb(160, 210, 255),
	TextStrokeTransparency = 0.4,
	TextXAlignment = Enum.TextXAlignment.Right,
})

local rankBox = make("Frame", gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 132),
	Size = UDim2.fromOffset(190, 34),
	BackgroundColor3 = rgb(14, 14, 18),
	BackgroundTransparency = 0.3,
	BorderSizePixel = 0,
})
corner(rankBox, 8)
local rankBadge = label(rankBox, {
	Position = UDim2.fromOffset(4, 4),
	Size = UDim2.fromOffset(26, 26),
	BackgroundTransparency = 0,
	BackgroundColor3 = GOLD,
	Font = Enum.Font.GothamBlack,
	TextSize = 14,
	TextColor3 = rgb(20, 20, 24),
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "1",
})
corner(rankBadge, 13)
local rankTitle = label(rankBox, {
	Position = UDim2.fromOffset(36, 3),
	Size = UDim2.new(1, -42, 0, 16),
	Font = Enum.Font.GothamBlack,
	TextSize = 12,
	TextColor3 = GOLD,
	Text = "NOBODY",
})
local repBack = make("Frame", rankBox, {
	Position = UDim2.fromOffset(36, 22),
	Size = UDim2.new(1, -44, 0, 6),
	BackgroundColor3 = rgb(50, 50, 58),
	BorderSizePixel = 0,
})
corner(repBack, 3)
local repFill = make("Frame", repBack, {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
})
corner(repFill, 3)
local repPop = label(gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -220, 0, 140),
	Size = UDim2.fromOffset(260, 18),
	Font = Enum.Font.GothamBlack,
	TextSize = 14,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
})
local saveLabel = label(gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 170),
	Size = UDim2.fromOffset(260, 14),
	Font = Enum.Font.GothamBold,
	TextSize = 11,
	TextColor3 = DIM,
	TextStrokeTransparency = 0.6,
	TextXAlignment = Enum.TextXAlignment.Right,
})

local function refreshBank()
	local bank = player:GetAttribute("Bank")
	bankLabel.Text = if bank then "BANK  " .. money(bank) else ""
end
player:GetAttributeChangedSignal("Bank"):Connect(refreshBank)
refreshBank()

local function refreshRank()
	local rep = player:GetAttribute("Rep") or 0
	local rank = Economy.rankFor(rep)
	rankBadge.Text = tostring(rank)
	rankBadge.TextSize = if rank >= 10 then 12 else 14
	rankTitle.Text = string.upper(Economy.title(rank))
	local lo, hi = Economy.repFor(rank), Economy.repFor(rank + 1)
	local p = if rank >= Economy.Rep.MaxRank then 1 else math.clamp((rep - lo) / math.max(1, hi - lo), 0, 1)
	TweenService:Create(repFill, TweenInfo.new(0.4), { Size = UDim2.fromScale(p, 1) }):Play()
end
player:GetAttributeChangedSignal("Rep"):Connect(refreshRank)
refreshRank()

local saveToken = 0
local function refreshSave()
	local status = player:GetAttribute("SaveStatus")
	saveToken += 1
	local token = saveToken
	saveLabel.TextTransparency = 0
	saveLabel.TextStrokeTransparency = 0.6
	if status == "loading" then
		saveLabel.Text = "Loading your progress..."
		saveLabel.TextColor3 = DIM
	elseif status == "saving" then
		saveLabel.Text = "Saving..."
		saveLabel.TextColor3 = DIM
	elseif status == "saved" or status == "ready" then
		saveLabel.Text = if status == "saved" then "✓ Progress saved" else "✓ Progress loaded"
		saveLabel.TextColor3 = GREEN
		task.delay(3, function()
			if token == saveToken then
				TweenService:Create(saveLabel, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	elseif status == "off" then
		saveLabel.Text = "Saving off (Studio: turn on API access)"
		saveLabel.TextColor3 = rgb(240, 180, 80)
	elseif status == "failed" then
		saveLabel.Text = "Couldn't reach the save server"
		saveLabel.TextColor3 = rgb(255, 120, 120)
	else
		saveLabel.Text = ""
	end
end
player:GetAttributeChangedSignal("SaveStatus"):Connect(refreshSave)
refreshSave()

-- The heist bar, top middle ----------------------------------------------------------------------------

local heist = make("Frame", gui, {
	Name = "Heist",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 58),
	Size = UDim2.fromOffset(380, 74),
	BackgroundColor3 = rgb(14, 14, 18),
	BackgroundTransparency = 0.18,
	BorderSizePixel = 0,
	Visible = false,
})
corner(heist, 10)
make("UIStroke", heist, { Color = GOLD, Transparency = 0.55, Thickness = 1.5 })
local heistName = label(heist, {
	Position = UDim2.fromOffset(14, 8),
	Size = UDim2.new(0.6, -14, 0, 16),
	Font = Enum.Font.GothamBlack,
	TextSize = 12,
	TextColor3 = GOLD,
})
local heistLoot = label(heist, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -14, 0, 5),
	Size = UDim2.fromOffset(170, 22),
	Font = Enum.Font.GothamBlack,
	TextSize = 20,
	TextColor3 = GREEN,
	TextXAlignment = Enum.TextXAlignment.Right,
})
local heistTask = label(heist, {
	Position = UDim2.fromOffset(14, 30),
	Size = UDim2.new(1, -28, 0, 18),
	Font = Enum.Font.GothamBold,
	TextSize = 15,
})
local heistBarBack = make("Frame", heist, {
	Position = UDim2.fromOffset(14, 56),
	Size = UDim2.new(1, -28, 0, 7),
	BackgroundColor3 = rgb(50, 50, 58),
	BorderSizePixel = 0,
})
corner(heistBarBack, 4)
local heistBar = make("Frame", heistBarBack, {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
})
corner(heistBar, 4)

local function refreshHeist()
	local bag = player:GetAttribute("HeistBag") or 0
	local taskText = player:GetAttribute("HeistTask")
	local progress = player:GetAttribute("HeistProgress") or -1
	local show = bag > 0 or (taskText ~= nil and taskText ~= "")
	heist.Visible = show
	if not show then
		return
	end
	heistName.Text = string.upper(player:GetAttribute("HeistName") or "Robbery")
	heistLoot.Text = if bag > 0 then money(bag) else ""
	heistTask.Text = taskText or (if bag > 0 then "Lose the police to get paid" else "")
	heistBarBack.Visible = progress >= 0
	heist.Size = UDim2.fromOffset(380, if progress >= 0 then 74 else 58)
	TweenService:Create(heistBar, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(progress, 0, 1), 1) }):Play()
end
for _, attr in { "HeistBag", "HeistTask", "HeistProgress", "HeistName" } do
	player:GetAttributeChangedSignal(attr):Connect(refreshHeist)
end
refreshHeist()

-- Big banners --------------------------------------------------------------------------------------------

local bannerFrame = make("Frame", gui, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.36),
	Size = UDim2.new(1, 0, 0, 150),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 15,
})
make("UIGradient", bannerFrame, {
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.35),
		NumberSequenceKeypoint.new(0.75, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	}),
})
local bannerTitle = label(bannerFrame, {
	Position = UDim2.fromOffset(0, 16),
	Size = UDim2.new(1, 0, 0, 56),
	Font = Enum.Font.GothamBlack,
	TextSize = 50,
	TextColor3 = GOLD,
	TextStrokeTransparency = 0.3,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 16,
})
local bannerSub = label(bannerFrame, {
	Position = UDim2.fromOffset(0, 74),
	Size = UDim2.new(1, 0, 0, 26),
	Font = Enum.Font.GothamBold,
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 16,
})
local bannerLine = label(bannerFrame, {
	Position = UDim2.fromOffset(0, 104),
	Size = UDim2.new(1, 0, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 26,
	TextColor3 = GREEN,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 16,
})

local bannerQueue: { { string } } = {}
local bannerBusy = false
local function runBanners()
	if bannerBusy then
		return
	end
	bannerBusy = true
	while #bannerQueue > 0 do
		local b = table.remove(bannerQueue, 1) :: { any }
		bannerTitle.Text = b[1]
		bannerTitle.TextColor3 = b[4] or GOLD
		bannerSub.Text = b[2]
		bannerLine.Text = b[3]
		bannerFrame.Visible = true
		bannerFrame.BackgroundTransparency = 1
		for _, l in { bannerTitle, bannerSub, bannerLine } do
			l.TextTransparency = 1
			l.TextStrokeTransparency = 1
		end
		bannerTitle.Size = UDim2.new(1, 0, 0, 90)
		Fx.uiSound(Weapons.Sounds.Buy, 0.6, 0.8)
		task.delay(0.12, function()
			Fx.uiSound(Weapons.Sounds.Buy, 0.5, 1.2)
		end)
		TweenService:Create(bannerFrame, TweenInfo.new(0.35), { BackgroundTransparency = 0 }):Play()
		TweenService:Create(
			bannerTitle,
			TweenInfo.new(0.5, Enum.EasingStyle.Back),
			{ TextTransparency = 0, TextStrokeTransparency = 0.3, Size = UDim2.new(1, 0, 0, 56) }
		):Play()
		task.wait(0.35)
		for _, l in { bannerSub, bannerLine } do
			TweenService:Create(l, TweenInfo.new(0.4), { TextTransparency = 0, TextStrokeTransparency = 0.5 }):Play()
		end
		task.wait(3.6)
		TweenService:Create(bannerFrame, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
		for _, l in { bannerTitle, bannerSub, bannerLine } do
			TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
		task.wait(0.6)
		bannerFrame.Visible = false
	end
	bannerBusy = false
end
local function banner(title: string, sub: string, line: string, color: Color3?)
	table.insert(bannerQueue, { title, sub, line, color } :: any)
	task.spawn(runBanners)
end

-- little notes in the corner (same place as the pick-up messages)
local notes = make("Frame", gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 248),
	Size = UDim2.fromOffset(300, 200),
	BackgroundTransparency = 1,
})
make("UIListLayout", notes, {
	HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local noteOrder = 0
local function note(text: string, color: Color3?)
	noteOrder += 1
	local item = label(notes, {
		LayoutOrder = noteOrder,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
		BackgroundColor3 = rgb(14, 14, 18),
		BackgroundTransparency = 0.25,
		TextSize = 14,
		TextColor3 = color or Color3.new(1, 1, 1),
		Text = text,
	})
	make("UIPadding", item, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) })
	corner(item, 6)
	task.delay(4, function()
		TweenService:Create(item, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		task.wait(0.45)
		item:Destroy()
	end)
end

local repToken = 0
econEvent.OnClientEvent:Connect(function(kind: string, a, b, c, d)
	if kind == "Rep" then
		repToken += 1
		local token = repToken
		repPop.Text = "+" .. tostring(a) .. " REP" .. (if b ~= "" then "  " .. string.upper(b) else "")
		repPop.TextTransparency = 0
		repPop.TextStrokeTransparency = 0.4
		task.delay(2.5, function()
			if token == repToken then
				TweenService:Create(repPop, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	elseif kind == "RankUp" then
		banner(
			"RANK UP",
			"You're now rank " .. tostring(a),
			if c then "NEW TITLE: " .. string.upper(b) else string.upper(b)
		)
	elseif kind == "Score" then
		banner(a, b, "+" .. money(c) .. (if (d or 0) > 0 then "     +" .. tostring(d) .. " REP" else ""))
	elseif kind == "CarBought" then
		banner("NEW CAR", a .. "  ·  " .. b, if c then "Parked outside, ready to go" else "Press P to call it", BLUE)
	elseif kind == "Loot" then
		Fx.uiSound(Weapons.Sounds.Buy, 0.3, 1.4)
	end
end)

-- Menus: shared bits ---------------------------------------------------------------------------------------

local openMenu: Frame? = nil
local openedAt: Vector3? = nil -- where the shop menu was opened from

local function panel(name: string, w: number, h: number, title: string, accent: Color3): (Frame, TextLabel, TextLabel)
	local frame = make("Frame", gui, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 10,
	})
	corner(frame, 14)
	make("UIStroke", frame, { Color = accent, Transparency = 0.5, Thickness = 2 })
	make("UIScale", frame, { Name = "Fit" })
	label(frame, {
		Position = UDim2.fromOffset(24, 16),
		Size = UDim2.fromOffset(w - 300, 34),
		Font = Enum.Font.Michroma,
		TextSize = 22,
		TextColor3 = accent,
		Text = title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 11,
	})
	local wallet = label(frame, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -64, 0, 14),
		Size = UDim2.fromOffset(240, 36),
		Font = Enum.Font.GothamBlack,
		TextSize = 15,
		TextColor3 = GREEN,
		TextXAlignment = Enum.TextXAlignment.Right,
		RichText = true,
		ZIndex = 11,
	})
	local closeB = button(frame, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(34, 34),
		TextSize = 18,
		Text = "X",
		ZIndex = 11,
	})
	local status = label(frame, {
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 24, 1, -12),
		Size = UDim2.new(1, -48, 0, 22),
		TextSize = 15,
		TextColor3 = rgb(200, 200, 210),
		ZIndex = 11,
	})
	closeB.MouseButton1Click:Connect(function()
		frame.Visible = false
		if openMenu == frame then
			openMenu = nil
			player:SetAttribute("ShopOpen", false)
		end
	end)
	return frame, wallet, status
end

local function walletText(): string
	return ('CASH %s   <font color="#A0D2FF">BANK %s</font>'):format(
		money(player:GetAttribute("Cash") or 0),
		money(player:GetAttribute("Bank") or 0)
	)
end

local function fit(frame: Frame)
	local cam = Workspace.CurrentCamera
	local scale = frame:FindFirstChild("Fit") :: UIScale?
	if cam and scale then
		local vp = cam.ViewportSize
		local s = math.min(1, (vp.X - 20) / frame.Size.X.Offset, (vp.Y - 20) / frame.Size.Y.Offset)
		scale.Scale = math.max(0.5, s)
	end
end

local refreshers: { [Frame]: () -> () } = {}

local function closeMenus()
	if openMenu then
		openMenu.Visible = false
		openMenu = nil
		player:SetAttribute("ShopOpen", false)
	end
end

local function open(frame: Frame)
	if openMenu and openMenu ~= frame then
		openMenu.Visible = false
	end
	openMenu = frame
	fit(frame)
	frame.Visible = true
	player:SetAttribute("ShopOpen", true)
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local r = refreshers[frame]
	if r then
		r()
	end
end

local function ask(status: TextLabel, ...): boolean
	local ok, result, message = pcall(function(...)
		return econ:InvokeServer(...)
	end, ...)
	if not ok then
		status.Text = "Couldn't reach the server"
		status.TextColor3 = rgb(255, 120, 120)
		return false
	end
	status.Text = message or ""
	status.TextColor3 = if result then GREEN else rgb(255, 120, 120)
	if result then
		click()
	end
	return result == true
end

-- The car dealership ------------------------------------------------------------------------------------------

local dealer, dealerWallet, dealerStatus = panel("Dealership", 860, 560, "PALMHAVEN MOTORS", BLUE)

local carList = make("ScrollingFrame", dealer, {
	Position = UDim2.fromOffset(16, 62),
	Size = UDim2.new(0, 290, 1, -104),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.fromOffset(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 11,
})
make("UIListLayout", carList, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })

local detail = make("Frame", dealer, {
	Position = UDim2.fromOffset(318, 62),
	Size = UDim2.new(1, -334, 1, -104),
	BackgroundColor3 = rgb(24, 25, 30),
	BorderSizePixel = 0,
	ZIndex = 11,
})
corner(detail, 10)
local viewport = make("ViewportFrame", detail, {
	Position = UDim2.fromOffset(10, 10),
	Size = UDim2.new(1, -20, 0, 210),
	BackgroundColor3 = rgb(34, 36, 44),
	Ambient = rgb(150, 150, 160),
	LightColor = rgb(255, 250, 240),
	LightDirection = Vector3.new(-1, -1.4, -0.6),
	ZIndex = 12,
})
corner(viewport, 8)
make("UIGradient", viewport, {
	Rotation = 90,
	Color = ColorSequence.new(rgb(255, 255, 255), rgb(150, 150, 170)),
})
local vpCam = make("Camera", viewport, { FieldOfView = 32 })
viewport.CurrentCamera = vpCam
local carName = label(detail, {
	Position = UDim2.fromOffset(16, 228),
	Size = UDim2.new(1, -170, 0, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	ZIndex = 12,
})
local carPrice = label(detail, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 228),
	Size = UDim2.fromOffset(150, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = GREEN,
	TextXAlignment = Enum.TextXAlignment.Right,
	ZIndex = 12,
})
local carBlurb = label(detail, {
	Position = UDim2.fromOffset(16, 258),
	Size = UDim2.new(1, -32, 0, 20),
	TextSize = 13,
	TextColor3 = DIM,
	TextWrapped = true,
	ZIndex = 12,
})
local statsFrame = make("Frame", detail, {
	Position = UDim2.fromOffset(16, 284),
	Size = UDim2.new(1, -32, 0, 70),
	BackgroundTransparency = 1,
	ZIndex = 12,
})
local statBars: { [string]: Frame } = {}
local statValues: { [string]: TextLabel } = {}
for i, name in { "TOP SPEED", "ACCELERATION", "GRIP", "HANDLING" } do
	local y = (i - 1) * 17
	label(statsFrame, {
		Position = UDim2.fromOffset(0, y),
		Size = UDim2.fromOffset(110, 14),
		TextSize = 11,
		TextColor3 = DIM,
		Text = name,
		ZIndex = 12,
	})
	local back = make("Frame", statsFrame, {
		Position = UDim2.fromOffset(112, y + 4),
		Size = UDim2.new(1, -190, 0, 6),
		BackgroundColor3 = rgb(50, 50, 58),
		BorderSizePixel = 0,
		ZIndex = 12,
	})
	corner(back, 3)
	statBars[name] = make("Frame", back, {
		Size = UDim2.fromScale(0.5, 1),
		BackgroundColor3 = BLUE,
		BorderSizePixel = 0,
		ZIndex = 13,
	})
	corner(statBars[name], 3)
	statValues[name] = label(statsFrame, {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, y),
		Size = UDim2.fromOffset(70, 14),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 12,
	})
end
label(detail, {
	Position = UDim2.fromOffset(16, 358),
	Size = UDim2.fromOffset(200, 14),
	TextSize = 11,
	TextColor3 = DIM,
	Text = "PAINT",
	ZIndex = 12,
})
local paintName = label(detail, {
	Position = UDim2.fromOffset(60, 358),
	Size = UDim2.fromOffset(200, 14),
	TextSize = 11,
	Text = "",
	ZIndex = 12,
})
local swatches = make("Frame", detail, {
	Position = UDim2.fromOffset(16, 376),
	Size = UDim2.new(1, -32, 0, 28),
	BackgroundTransparency = 1,
	ZIndex = 12,
})
make("UIListLayout", swatches, {
	FillDirection = Enum.FillDirection.Horizontal,
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local buyButton = button(detail, {
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -16, 1, -14),
	Size = UDim2.fromOffset(200, 40),
	BackgroundColor3 = BLUE,
	TextSize = 16,
	TextColor3 = rgb(10, 20, 40),
	Text = "BUY",
	ZIndex = 12,
})
local ownedNote = label(detail, {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 16, 1, -22),
	Size = UDim2.new(1, -240, 0, 20),
	TextSize = 13,
	TextColor3 = DIM,
	ZIndex = 12,
})

-- the numbers the bars are measured against
local maxSpeed, maxAccel, maxGrip, maxLock = 1, 1, 1, 1
for _, c in Economy.Cars do
	local spec = VehicleTypes.get(c.Kind)
	maxSpeed = math.max(maxSpeed, spec.TopSpeed)
	maxAccel = math.max(maxAccel, spec.Accel)
	maxGrip = math.max(maxGrip, spec.Grip)
	maxLock = math.max(maxLock, spec.YawResponse or spec.SteerLock or 1)
end

local selectedKind = Economy.Cars[1].Kind
local selectedPaint = 1
local previewModel: Model? = nil
local carRows: { [string]: TextButton } = {}

local function paintModel(model: Model, color: Color3)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local kind = p:GetAttribute("Paint")
			if kind == "base" then
				p.Color = color
			elseif kind == "dark" then
				p.Color = color:Lerp(Color3.new(0, 0, 0), 0.25)
			elseif kind == "light" then
				p.Color = color:Lerp(Color3.new(1, 1, 1), 0.12)
			end
		end
	end
end

local function showPreview()
	if previewModel then
		previewModel:Destroy()
		previewModel = nil
	end
	local folder = ReplicatedStorage:FindFirstChild("CarPreviews")
	local source = folder and folder:FindFirstChild(selectedKind)
	if not source then
		return
	end
	local model = source:Clone() :: Model
	paintModel(model, Economy.Paints[selectedPaint].Color)
	model.Parent = viewport
	previewModel = model
	local _, size = model:GetBoundingBox()
	local dist = math.max(size.X, size.Z) * 1.9 + 4
	vpCam.CFrame = CFrame.lookAt(Vector3.new(0, size.Y * 0.9 + 2, -dist), Vector3.new(0, size.Y * 0.35, 0))
end

local function rankNow(): number
	return Economy.rankFor(player:GetAttribute("Rep") or 0)
end

local function ownedCount(kind: string?): number
	local raw = player:GetAttribute("Cars")
	local ok, cars = pcall(function()
		return HttpService:JSONDecode(raw or "[]")
	end)
	if not ok or type(cars) ~= "table" then
		return 0
	end
	local n = 0
	for _, c in cars do
		if kind == nil or c.kind == kind then
			n += 1
		end
	end
	return n
end

local function refreshDealer()
	dealerWallet.Text = walletText()
	local entry = Economy.car(selectedKind)
	if not entry then
		return
	end
	local spec = VehicleTypes.get(entry.Kind)
	carName.Text = spec.Label
	carPrice.Text = money(entry.Price)
	carBlurb.Text = entry.Blurb
	local values = {
		["TOP SPEED"] = { spec.TopSpeed / maxSpeed, math.floor(spec.TopSpeed * 0.74) .. " mph" },
		ACCELERATION = { spec.Accel / maxAccel, tostring(spec.Accel) },
		GRIP = { spec.Grip / maxGrip, tostring(spec.Grip) },
		HANDLING = {
			(spec.YawResponse or spec.SteerLock or 1) / maxLock,
			tostring(math.floor((spec.YawResponse or spec.SteerLock or 1) * 10) / 10),
		},
	}
	for name, v in values do
		TweenService
			:Create(statBars[name], TweenInfo.new(0.25), { Size = UDim2.fromScale(math.clamp(v[1], 0.05, 1), 1) })
			:Play()
		statValues[name].Text = v[2]
	end
	paintName.Text = Economy.Paints[selectedPaint].Name
	local locked = rankNow() < entry.Rank
	local poor = (player:GetAttribute("Cash") or 0) + (player:GetAttribute("Bank") or 0) < entry.Price
	buyButton.Text = if locked
		then "RANK " .. entry.Rank .. " NEEDED"
		elseif poor then "NOT ENOUGH MONEY"
		else "BUY  " .. money(entry.Price)
	buyButton.BackgroundColor3 = if locked or poor then rgb(70, 72, 80) else BLUE
	buyButton.TextColor3 = if locked or poor then rgb(190, 190, 200) else rgb(10, 20, 40)
	local owned = ownedCount(entry.Kind)
	ownedNote.Text = if owned > 0 then ("You own %d of these"):format(owned) else ""
	for kind, row in carRows do
		local sel = kind == selectedKind
		row.BackgroundColor3 = if sel then rgb(36, 52, 80) else rgb(26, 27, 32)
		local stroke = row:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = if sel then 0.2 else 1
		end
		local e = Economy.car(kind)
		local lock = row:FindFirstChild("Lock") :: TextLabel?
		if e and lock then
			lock.Text = if rankNow() < e.Rank then "🔒 RANK " .. e.Rank else money(e.Price)
			lock.TextColor3 = if rankNow() < e.Rank then rgb(240, 160, 90) else GREEN
		end
	end
end
refreshers[dealer] = function()
	refreshDealer()
	showPreview()
end

for i, entry in Economy.Cars do
	local spec = VehicleTypes.get(entry.Kind)
	local row = make("TextButton", carList, {
		LayoutOrder = i,
		Size = UDim2.new(1, -10, 0, 52),
		BackgroundColor3 = rgb(26, 27, 32),
		AutoButtonColor = true,
		Text = "",
		ZIndex = 12,
	})
	corner(row, 8)
	make("UIStroke", row, { Color = BLUE, Transparency = 1, Thickness = 1.5 })
	label(row, {
		Position = UDim2.fromOffset(12, 7),
		Size = UDim2.new(1, -24, 0, 20),
		Font = Enum.Font.GothamBlack,
		TextSize = 16,
		Text = spec.Label,
		ZIndex = 13,
	})
	label(row, {
		Position = UDim2.fromOffset(12, 28),
		Size = UDim2.new(0.5, 0, 0, 16),
		TextSize = 12,
		TextColor3 = DIM,
		Text = string.upper(spec.Style or entry.Kind),
		ZIndex = 13,
	})
	label(row, {
		Name = "Lock",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 26),
		Size = UDim2.fromOffset(140, 18),
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 13,
	})
	carRows[entry.Kind] = row
	row.MouseButton1Click:Connect(function()
		selectedKind = entry.Kind
		click()
		refreshDealer()
		showPreview()
	end)
end

local swatchButtons = {}
for i, paint in Economy.Paints do
	local s = make("TextButton", swatches, {
		LayoutOrder = i,
		Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = paint.Color,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 13,
	})
	corner(s, 14)
	local stroke = make("UIStroke", s, { Color = Color3.new(1, 1, 1), Thickness = 2, Transparency = 1 })
	swatchButtons[i] = stroke
	s.MouseButton1Click:Connect(function()
		selectedPaint = i
		for j, st in swatchButtons do
			st.Transparency = if j == i then 0 else 1
		end
		if previewModel then
			paintModel(previewModel, paint.Color)
		end
		paintName.Text = paint.Name
	end)
end
swatchButtons[1].Transparency = 0

buyButton.MouseButton1Click:Connect(function()
	dealerStatus.Text = "..."
	if ask(dealerStatus, "BuyCar", selectedKind, selectedPaint) then
		task.delay(0.4, closeMenus)
	end
	refreshDealer()
end)

-- spin the car
RunService.RenderStepped:Connect(function()
	if dealer.Visible and previewModel then
		previewModel:PivotTo(CFrame.Angles(0, os.clock() * 0.5, 0))
	end
end)

-- The bank and cash machines -------------------------------------------------------------------------------------

local bankMenu, bankWallet, bankStatus = panel("Banking", 520, 360, "FLEECEWOOD SAVINGS", GREEN)
local bigCash = label(bankMenu, {
	Position = UDim2.fromOffset(24, 70),
	Size = UDim2.new(0.5, -30, 0, 60),
	BackgroundTransparency = 0,
	BackgroundColor3 = rgb(24, 25, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = GREEN,
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 11,
})
corner(bigCash, 10)
local bigBank = label(bankMenu, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -24, 0, 70),
	Size = UDim2.new(0.5, -30, 0, 60),
	BackgroundTransparency = 0,
	BackgroundColor3 = rgb(24, 25, 30),
	Font = Enum.Font.GothamBlack,
	TextSize = 24,
	TextColor3 = rgb(160, 210, 255),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 11,
})
corner(bigBank, 10)
label(bankMenu, {
	Position = UDim2.fromOffset(24, 134),
	Size = UDim2.new(0.5, -30, 0, 16),
	TextSize = 11,
	TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "ON YOU (can be lost)",
	ZIndex = 11,
})
label(bankMenu, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -24, 0, 134),
	Size = UDim2.new(0.5, -30, 0, 16),
	TextSize = 11,
	TextColor3 = DIM,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "IN THE BANK (safe)",
	ZIndex = 11,
})
local function bankRow(y: number, text: string, color: Color3, amounts: { number }, op: string)
	label(bankMenu, {
		Position = UDim2.fromOffset(24, y),
		Size = UDim2.fromOffset(120, 36),
		Font = Enum.Font.GothamBlack,
		TextSize = 14,
		TextColor3 = color,
		Text = text,
		ZIndex = 11,
	})
	for i, amount in amounts do
		local b = button(bankMenu, {
			Position = UDim2.fromOffset(130 + (i - 1) * 92, y),
			Size = UDim2.fromOffset(86, 36),
			BackgroundColor3 = rgb(34, 36, 42),
			TextSize = 13,
			Text = if amount == 0 then "ALL" else money(amount),
			ZIndex = 11,
		})
		b.MouseButton1Click:Connect(function()
			ask(bankStatus, "Bank", op, amount)
		end)
	end
end
bankRow(170, "PAY IN", GREEN, { 100, 1000, 10000, 0 }, "deposit")
bankRow(216, "TAKE OUT", rgb(160, 210, 255), { 100, 1000, 10000, 0 }, "withdraw")
label(bankMenu, {
	Position = UDim2.fromOffset(24, 262),
	Size = UDim2.new(1, -48, 0, 40),
	TextSize = 12,
	TextColor3 = DIM,
	TextWrapped = true,
	Text = "The hospital bill and police fines only come out of the cash you carry. "
		.. "Shops take the rest by card when you run short.",
	ZIndex = 11,
})
local function refreshBankMenu()
	bankWallet.Text = ""
	bigCash.Text = money(player:GetAttribute("Cash") or 0)
	bigBank.Text = money(player:GetAttribute("Bank") or 0)
end
refreshers[bankMenu] = function()
	bankStatus.Text = "Choose an amount."
	bankStatus.TextColor3 = rgb(200, 200, 210)
	refreshBankMenu()
end

-- Your garage and stats (P) ---------------------------------------------------------------------------------------------

local profile, profileWallet, profileStatus = panel("Profile", 860, 540, "", GOLD)
local profileName = label(profile, {
	Position = UDim2.fromOffset(24, 16),
	Size = UDim2.fromOffset(380, 34),
	Font = Enum.Font.Michroma,
	TextSize = 22,
	TextColor3 = GOLD,
	Text = string.upper(player.DisplayName),
	ZIndex = 11,
})
local left = make("Frame", profile, {
	Position = UDim2.fromOffset(16, 62),
	Size = UDim2.new(0, 330, 1, -104),
	BackgroundColor3 = rgb(24, 25, 30),
	BorderSizePixel = 0,
	ZIndex = 11,
})
corner(left, 10)
local bigRank = label(left, {
	Position = UDim2.fromOffset(16, 14),
	Size = UDim2.fromOffset(64, 64),
	BackgroundTransparency = 0,
	BackgroundColor3 = GOLD,
	Font = Enum.Font.GothamBlack,
	TextSize = 30,
	TextColor3 = rgb(20, 20, 24),
	TextXAlignment = Enum.TextXAlignment.Center,
	ZIndex = 12,
})
corner(bigRank, 32)
local bigTitle = label(left, {
	Position = UDim2.fromOffset(92, 18),
	Size = UDim2.new(1, -104, 0, 24),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = GOLD,
	ZIndex = 12,
})
local repText = label(left, {
	Position = UDim2.fromOffset(92, 44),
	Size = UDim2.new(1, -104, 0, 16),
	TextSize = 12,
	TextColor3 = DIM,
	ZIndex = 12,
})
local bigRepBack = make("Frame", left, {
	Position = UDim2.fromOffset(92, 64),
	Size = UDim2.new(1, -108, 0, 8),
	BackgroundColor3 = rgb(50, 50, 58),
	BorderSizePixel = 0,
	ZIndex = 12,
})
corner(bigRepBack, 4)
local bigRepFill = make("Frame", bigRepBack, {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
	ZIndex = 13,
})
corner(bigRepFill, 4)
local statsList = make("Frame", left, {
	Position = UDim2.fromOffset(16, 92),
	Size = UDim2.new(1, -32, 1, -104),
	BackgroundTransparency = 1,
	ZIndex = 12,
})
make("UIListLayout", statsList, { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder })

local right = make("Frame", profile, {
	Position = UDim2.fromOffset(358, 62),
	Size = UDim2.new(1, -374, 1, -104),
	BackgroundTransparency = 1,
	ZIndex = 11,
})
local garageTitle = label(right, {
	Size = UDim2.new(1, -150, 0, 22),
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	Text = "YOUR GARAGE",
	ZIndex = 12,
})
local returnButton = button(right, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, 0, 0, -2),
	Size = UDim2.fromOffset(140, 26),
	BackgroundColor3 = rgb(40, 40, 46),
	TextSize = 12,
	Text = "PUT CAR AWAY",
	ZIndex = 12,
})
local garageList = make("ScrollingFrame", right, {
	Position = UDim2.fromOffset(0, 30),
	Size = UDim2.new(1, 0, 1, -30),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.fromOffset(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 12,
})
make("UIListLayout", garageList, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })

local STAT_ROWS = {
	{ "earned", "Money made from crime", true },
	{ "bestScore", "Biggest single score", true },
	{ "heists", "Heists pulled off" },
	{ "bankJobs", "Bank vaults emptied" },
	{ "jewelJobs", "Jewelry stores hit" },
	{ "robberies", "Tills emptied" },
	{ "escapes", "Times you lost the police" },
	{ "arrests", "Times arrested" },
	{ "deaths", "Times flatlined" },
	{ "carsBought", "Cars bought" },
	{ "playTime", "Time on the streets", false, true },
}

local function refreshProfile()
	profileWallet.Text = walletText()
	local rep = player:GetAttribute("Rep") or 0
	local rank = Economy.rankFor(rep)
	bigRank.Text = tostring(rank)
	bigTitle.Text = string.upper(Economy.title(rank))
	local lo, hi = Economy.repFor(rank), Economy.repFor(rank + 1)
	if rank >= Economy.Rep.MaxRank then
		repText.Text = rep .. " REP  ·  top rank"
		bigRepFill.Size = UDim2.fromScale(1, 1)
	else
		repText.Text = ("%d / %d REP to rank %d"):format(rep, hi, rank + 1)
		bigRepFill.Size = UDim2.fromScale(math.clamp((rep - lo) / math.max(1, hi - lo), 0, 1), 1)
	end
	-- stats
	for _, c in statsList:GetChildren() do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	local ok, stats = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Stats") or "{}")
	end)
	stats = if ok and type(stats) == "table" then stats else {}
	for i, row in STAT_ROWS do
		local value = stats[row[1]] or 0
		local text
		if row[3] then
			text = money(value)
		elseif row[4] then
			local mins = math.floor(value / 60)
			text = if mins >= 60 then ("%dh %02dm"):format(mins // 60, mins % 60) else mins .. " min"
		else
			text = tostring(math.floor(value))
		end
		local f = make("Frame", statsList, {
			LayoutOrder = i,
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundTransparency = 1,
			ZIndex = 12,
		})
		label(f, { Size = UDim2.new(1, -100, 1, 0), TextSize = 13, TextColor3 = DIM, Text = row[2], ZIndex = 12 })
		label(f, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(100, 22),
			Font = Enum.Font.GothamBlack,
			TextSize = 13,
			TextColor3 = if row[3] then GREEN else Color3.new(1, 1, 1),
			TextXAlignment = Enum.TextXAlignment.Right,
			Text = text,
			ZIndex = 12,
		})
	end
	-- cars
	for _, c in garageList:GetChildren() do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local okCars, cars = pcall(function()
		return HttpService:JSONDecode(player:GetAttribute("Cars") or "[]")
	end)
	cars = if okCars and type(cars) == "table" then cars else {}
	garageTitle.Text = ("YOUR GARAGE  %d/%d"):format(#cars, Economy.Garage.Slots)
	local outId = player:GetAttribute("CarOut")
	returnButton.Visible = outId ~= nil
	if #cars == 0 then
		label(garageList, {
			Size = UDim2.new(1, -10, 0, 80),
			TextSize = 14,
			TextColor3 = DIM,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			Text = "You don't own a car yet. Buy one at the car dealership on Auto Row "
				.. "and it'll be saved here. Then you can call it from anywhere.",
			ZIndex = 12,
		})
	end
	for i, car in cars do
		local spec = VehicleTypes.get(car.kind)
		local entry = Economy.car(car.kind)
		local row = make("Frame", garageList, {
			LayoutOrder = i,
			Size = UDim2.new(1, -10, 0, 56),
			BackgroundColor3 = rgb(26, 27, 32),
			BorderSizePixel = 0,
			ZIndex = 12,
		})
		corner(row, 8)
		local color = rgb(car.color[1] or 200, car.color[2] or 200, car.color[3] or 200)
		local chip = make("Frame", row, {
			Position = UDim2.fromOffset(12, 14),
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			ZIndex = 13,
		})
		corner(chip, 14)
		label(row, {
			Position = UDim2.fromOffset(52, 8),
			Size = UDim2.new(1, -250, 0, 20),
			Font = Enum.Font.GothamBlack,
			TextSize = 15,
			Text = spec.Label,
			ZIndex = 13,
		})
		local state = if car.id == outId
			then "OUT NOW"
			elseif car.wrecked then "WRECKED · insurance " .. money(Economy.Garage.InsuranceFee)
			else "IN THE GARAGE"
		label(row, {
			Position = UDim2.fromOffset(52, 30),
			Size = UDim2.new(1, -250, 0, 16),
			TextSize = 11,
			TextColor3 = if car.wrecked then rgb(255, 140, 120) elseif car.id == outId then GREEN else DIM,
			Text = state,
			ZIndex = 13,
		})
		local callB = button(row, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -96, 0.5, 0),
			Size = UDim2.fromOffset(88, 32),
			BackgroundColor3 = GOLD,
			TextColor3 = rgb(25, 20, 5),
			TextSize = 12,
			Text = if car.id == outId then "BRING HERE" else "CALL",
			ZIndex = 13,
		})
		local sellValue = math.floor((car.paid or (entry and entry.Price) or 0) * Economy.Garage.SellBack)
		if car.wrecked then
			sellValue = math.floor(sellValue / 2)
		end
		local sellB = button(row, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(82, 32),
			BackgroundColor3 = rgb(40, 40, 46),
			TextSize = 11,
			Text = "SELL " .. money(sellValue),
			ZIndex = 13,
		})
		callB.MouseButton1Click:Connect(function()
			if ask(profileStatus, "CallCar", car.id) then
				task.delay(0.6, closeMenus)
			end
		end)
		local armed = false
		sellB.MouseButton1Click:Connect(function()
			if not armed then
				armed = true
				sellB.Text = "SURE?"
				sellB.BackgroundColor3 = rgb(170, 50, 50)
				task.delay(3, function()
					if sellB.Parent then
						armed = false
						sellB.Text = "SELL " .. money(sellValue)
						sellB.BackgroundColor3 = rgb(40, 40, 46)
					end
				end)
				return
			end
			ask(profileStatus, "SellCar", car.id)
		end)
	end
end
refreshers[profile] = function()
	profileStatus.Text = "Call a car to have it dropped off near you. Sell cars at a dealership."
	profileStatus.TextColor3 = rgb(200, 200, 210)
	refreshProfile()
end
returnButton.MouseButton1Click:Connect(function()
	ask(profileStatus, "ReturnCar")
end)
profileName.Text = string.upper(player.DisplayName)

-- Keeping open menus up to date ---------------------------------------------------------------------------------------------

for _, attr in { "Cash", "Bank" } do
	player:GetAttributeChangedSignal(attr):Connect(function()
		if dealer.Visible then
			refreshDealer()
		elseif bankMenu.Visible then
			refreshBankMenu()
		elseif profile.Visible then
			profileWallet.Text = walletText()
		end
	end)
end
for _, attr in { "Cars", "CarOut", "Rep", "Stats" } do
	player:GetAttributeChangedSignal(attr):Connect(function()
		if profile.Visible then
			refreshProfile()
		elseif dealer.Visible then
			refreshDealer()
		end
	end)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if who ~= player then
		return
	end
	local shop = prompt:GetAttribute("Shop")
	local spot = prompt.Parent
	if shop == "Cars" or shop == "Bank" then
		openedAt = if spot and spot:IsA("BasePart") then spot.Position else nil
		open(if shop == "Cars" then dealer else bankMenu)
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if openMenu and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
		closeMenus()
		return
	end
	if processed or UserInputService:GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.P then
		if openMenu == profile then
			closeMenus()
		else
			open(profile)
		end
	elseif input.KeyCode == Enum.KeyCode.E and openMenu then
		closeMenus()
	end
end)

-- walking away closes a shop menu
task.spawn(function()
	while true do
		task.wait(0.5)
		if openMenu and openMenu ~= profile then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if not root or not openedAt or (root.Position - openedAt).Magnitude > 18 then
				closeMenus()
			end
		end
	end
end)

player.CharacterAdded:Connect(function()
	closeMenus()
end)

-- A marker over your own car ---------------------------------------------------------------------------------------------

local marker = make("BillboardGui", nil, {
	Name = "YourCar",
	Size = UDim2.fromOffset(90, 34),
	StudsOffsetWorldSpace = Vector3.new(0, 7, 0),
	AlwaysOnTop = true,
	MaxDistance = 2500,
	LightInfluence = 0,
})
local markerText = label(marker, {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 0.25,
	BackgroundColor3 = rgb(14, 14, 18),
	Font = Enum.Font.GothamBlack,
	TextSize = 12,
	TextColor3 = GOLD,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "YOUR CAR",
})
corner(markerText, 8)
make("UIStroke", markerText, { Color = GOLD, Transparency = 0.4, Thickness = 1.5 })

task.spawn(function()
	while true do
		task.wait(0.5)
		local outId = player:GetAttribute("CarOut")
		local target: Model? = nil
		if outId then
			for _, m in CollectionService:GetTagged("Vehicle") do
				if m:IsA("Model") and m:GetAttribute("CarId") == outId then
					target = m
					break
				end
			end
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local inIt = humanoid and humanoid.SeatPart and target and humanoid.SeatPart:IsDescendantOf(target)
		if target and not inIt and target.PrimaryPart then
			marker.Adornee = target.PrimaryPart
			marker.Parent = gui
			local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local d = (target.PrimaryPart.Position - root.Position).Magnitude
				markerText.Text = if d > 40 then ("YOUR CAR  %dm"):format(math.floor(d * 0.33)) else "YOUR CAR"
			end
		else
			marker.Adornee = nil
			marker.Parent = nil
		end
	end
end)

-- Welcome back ---------------------------------------------------------------------------------------------

task.spawn(function()
	for _ = 1, 120 do
		local status = player:GetAttribute("SaveStatus")
		if status == "ready" then
			if player:GetAttribute("Returning") then
				note("Welcome back. Your progress is loaded", GREEN)
			end
			return
		elseif status == "off" then
			note("Saving is off in Studio (see the README)", rgb(240, 180, 80))
			return
		end
		task.wait(0.5)
	end
end)
note("Press P for your garage and stats", GOLD)
