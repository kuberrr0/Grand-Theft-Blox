-- Your health, armor and cash on screen; the "FLATLINED" and "ARRESTED"
-- screens; the arrest bar when an officer has hold of you; little pop-ups
-- when you pick something up; and the gun store menu.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Weapons = require(Shared:WaitForChild("Weapons"))
local Config = require(Shared:WaitForChild("Config"))
local Fx = require(script.Parent:WaitForChild("CombatFx"))

local player = Players.LocalPlayer
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local lifeRemote = remotes:WaitForChild("LifeEvent") :: RemoteEvent
local toastRemote = remotes:WaitForChild("Toast") :: RemoteEvent
local shopRemote = remotes:WaitForChild("Shop") :: RemoteFunction

local rgb = Color3.fromRGB

-- Roblox's own health bar and tool bar are replaced by ours
task.spawn(function()
	for _ = 1, 20 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
		end)
		if ok then
			return
		end
		task.wait(0.5)
	end
end)

local function make(class: string, parent: Instance, props: { [string]: any }): any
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

local function money(n: number): string
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return "$" .. out
end

local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
	Name = "PlayerHud",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	DisplayOrder = 3,
})

-- Health and armor, next to the minimap ------------------------------------------------------

local bars = make("Frame", gui, {
	Name = "Vitals",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 222, 1, -36),
	Size = UDim2.fromOffset(200, 34),
	BackgroundTransparency = 1,
})
local function bar(y: number, h: number, fill: Color3, icon: string): (Frame, Frame, TextLabel)
	make("TextLabel", bars, {
		Position = UDim2.fromOffset(0, y - 2),
		Size = UDim2.fromOffset(16, h + 4),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextColor3 = fill,
		Text = icon,
	})
	local back = make("Frame", bars, {
		Position = UDim2.fromOffset(20, y),
		Size = UDim2.new(1, -20, 0, h),
		BackgroundColor3 = rgb(14, 14, 18),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
	})
	corner(back, 3)
	local trail = make("Frame", back, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = rgb(255, 255, 255),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
	})
	corner(trail, 3)
	local front = make("Frame", back, {
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = fill,
		BorderSizePixel = 0,
	})
	corner(front, 3)
	local label = make("TextLabel", back, {
		Size = UDim2.new(1, -6, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.5,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = "",
		ZIndex = 2,
	})
	return front, trail, label
end
local healthFill, healthTrail, healthText = bar(2, 12, rgb(80, 210, 110), "+")
local armorFill, armorTrail, armorText = bar(20, 9, rgb(70, 150, 255), "◆")

-- Cash, under the stars --------------------------------------------------------------------------

local cashLabel = make("TextLabel", gui, {
	Name = "Cash",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 62),
	Size = UDim2.fromOffset(240, 32),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 28,
	TextColor3 = rgb(120, 230, 120),
	TextStrokeTransparency = 0.25,
	TextXAlignment = Enum.TextXAlignment.Right,
	Text = money(Config.Combat.StartingCash),
})
local cashDelta = make("TextLabel", gui, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -22, 0, 92),
	Size = UDim2.fromOffset(240, 18),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextColor3 = rgb(120, 230, 120),
	TextXAlignment = Enum.TextXAlignment.Right,
	TextTransparency = 1,
	TextStrokeTransparency = 1,
	Text = "",
	ZIndex = 3,
})
local shownCash: number? = player:GetAttribute("Cash")
local deltaToken = 0
local function refreshCash()
	local cash = player:GetAttribute("Cash") or 0
	-- the first time (your save loading) just shows it, no "+$" pop
	local diff = if shownCash then cash - shownCash else 0
	shownCash = cash
	cashLabel.Text = money(cash)
	if diff ~= 0 then
		deltaToken += 1
		local token = deltaToken
		cashDelta.Text = (if diff > 0 then "+" else "-") .. money(math.abs(diff))
		cashDelta.TextColor3 = if diff > 0 then rgb(120, 230, 120) else rgb(255, 110, 110)
		cashDelta.TextTransparency = 0
		cashDelta.TextStrokeTransparency = 0.4
		task.delay(1.6, function()
			if token == deltaToken then
				TweenService:Create(cashDelta, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 })
					:Play()
			end
		end)
	end
end
player:GetAttributeChangedSignal("Cash"):Connect(refreshCash)
refreshCash()

-- Red edges when hurt ----------------------------------------------------------------------------

local vignette = make("Frame", gui, {
	Name = "Hurt",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	ZIndex = 0,
})
local edges = {}
for i, spec in
	{
		{ UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0), 90 },
		{ UDim2.new(1, 0, 0.22, 0), UDim2.fromScale(0, 0.78), -90 },
		{ UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0, 0), 0 },
		{ UDim2.new(0.16, 0, 1, 0), UDim2.fromScale(0.84, 0), 180 },
	}
do
	local f = make("Frame", vignette, {
		Size = spec[1],
		Position = spec[2],
		BackgroundColor3 = rgb(170, 0, 0),
		BorderSizePixel = 0,
		BackgroundTransparency = 0,
	})
	make("UIGradient", f, {
		Rotation = spec[3],
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
	})
	edges[i] = f
end
local hurtFlash = 0
local lastHealth = 100

-- Arrest bar ----------------------------------------------------------------------------------------

local arrestPanel = make("Frame", gui, {
	Name = "Arrest",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -150),
	Size = UDim2.fromOffset(320, 44),
	BackgroundColor3 = rgb(14, 14, 18),
	BackgroundTransparency = 0.2,
	BorderSizePixel = 0,
	Visible = false,
})
corner(arrestPanel, 8)
make("TextLabel", arrestPanel, {
	Position = UDim2.fromOffset(0, 4),
	Size = UDim2.new(1, 0, 0, 20),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 15,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "BEING ARRESTED - MOVE!",
})
local arrestBack = make("Frame", arrestPanel, {
	Position = UDim2.fromOffset(12, 28),
	Size = UDim2.new(1, -24, 0, 8),
	BackgroundColor3 = rgb(50, 50, 60),
	BorderSizePixel = 0,
})
corner(arrestBack, 4)
local arrestFill = make("Frame", arrestBack, {
	Size = UDim2.fromScale(0, 1),
	BackgroundColor3 = rgb(70, 130, 255),
	BorderSizePixel = 0,
})
corner(arrestFill, 4)
player:GetAttributeChangedSignal("ArrestProgress"):Connect(function()
	local p = player:GetAttribute("ArrestProgress") or 0
	arrestPanel.Visible = p > 0.02
	TweenService:Create(arrestFill, TweenInfo.new(0.1), { Size = UDim2.fromScale(math.clamp(p, 0, 1), 1) }):Play()
end)

-- Pick-up messages ------------------------------------------------------------------------------------

local toasts = make("Frame", gui, {
	Name = "Toasts",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 222, 1, -84),
	Size = UDim2.fromOffset(260, 160),
	BackgroundTransparency = 1,
})
make("UIListLayout", toasts, {
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, 4),
	SortOrder = Enum.SortOrder.LayoutOrder,
})
local toastOrder = 0
local function toast(text: string, color: Color3?)
	toastOrder += 1
	local item = make("TextLabel", toasts, {
		LayoutOrder = toastOrder,
		Size = UDim2.fromOffset(240, 26),
		BackgroundColor3 = rgb(14, 14, 18),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Font = Enum.Font.GothamBold,
		TextSize = 15,
		TextColor3 = color or Color3.new(1, 1, 1),
		Text = "  " .. text,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	corner(item, 6)
	Fx.uiSound(Weapons.Sounds.Buy, 0.35, 1.6)
	task.delay(2.5, function()
		TweenService:Create(item, TweenInfo.new(0.4), { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
		task.wait(0.45)
		item:Destroy()
	end)
end
toastRemote.OnClientEvent:Connect(toast)

-- Big screens (death, arrest) --------------------------------------------------------------------------

local grade = make("ColorCorrectionEffect", Lighting, {
	Name = "LifeGrade",
	Enabled = false,
})
local screen = make("Frame", gui, {
	Name = "LifeScreen",
	Size = UDim2.fromScale(1, 1),
	BackgroundColor3 = Color3.new(0, 0, 0),
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 20,
})
local bigText = make("TextLabel", screen, {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.45),
	Size = UDim2.new(1, 0, 0, 90),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 80,
	TextColor3 = rgb(220, 40, 50),
	TextStrokeTransparency = 0.2,
	Text = "",
	ZIndex = 21,
})
local subText = make("TextLabel", screen, {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.fromScale(0.5, 0.53),
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 22,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0.4,
	Text = "",
	ZIndex = 21,
})

local screenToken = 0
local function showScreen(title: string, color: Color3, sub: string, tint: Color3, seconds: number)
	screenToken += 1
	local token = screenToken
	screen.Visible = true
	screen.BackgroundTransparency = 1
	bigText.Text = title
	bigText.TextColor3 = color
	bigText.TextTransparency = 1
	bigText.Size = UDim2.new(1, 0, 0, 130)
	subText.Text = sub
	subText.TextTransparency = 1
	grade.Enabled = true
	grade.Saturation = 0
	grade.TintColor = Color3.new(1, 1, 1)
	TweenService:Create(grade, TweenInfo.new(1.2), { Saturation = -0.85, Contrast = 0.15, TintColor = tint }):Play()
	TweenService
		:Create(
			bigText,
			TweenInfo.new(0.5, Enum.EasingStyle.Back),
			{ TextTransparency = 0, Size = UDim2.new(1, 0, 0, 90) }
		)
		:Play()
	TweenService:Create(subText, TweenInfo.new(0.8), { TextTransparency = 0 }):Play()
	TweenService:Create(screen, TweenInfo.new(seconds), { BackgroundTransparency = 0.35 }):Play()
	task.delay(seconds, function()
		if token == screenToken then
			TweenService:Create(screen, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
		end
	end)
end

local function hideScreen()
	screenToken += 1
	local token = screenToken
	TweenService:Create(screen, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(bigText, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
	TweenService:Create(subText, TweenInfo.new(0.5), { TextTransparency = 1 }):Play()
	TweenService:Create(grade, TweenInfo.new(1), { Saturation = 0, Contrast = 0, TintColor = Color3.new(1, 1, 1) })
		:Play()
	task.delay(1, function()
		if token == screenToken then
			screen.Visible = false
			grade.Enabled = false
		end
	end)
end

local function banner(text: string, color: Color3)
	toast(text, color)
end

lifeRemote.OnClientEvent:Connect(function(kind: string, a, b)
	if kind == "Died" then
		showScreen(
			"FLATLINED",
			rgb(220, 40, 50),
			"You'll wake up at the hospital",
			rgb(255, 210, 210),
			Config.Combat.RespawnTime - 0.5
		)
	elseif kind == "Hospital" then
		hideScreen()
		banner(if (a or 0) > 0 then "Hospital bill: " .. money(a) else "Patched up for free", rgb(255, 150, 150))
	elseif kind == "Arrested" then
		showScreen("ARRESTED", rgb(90, 150, 255), "Hands where we can see them", rgb(200, 215, 255), 3.3)
	elseif kind == "Released" then
		hideScreen()
		banner("Released. Fine: " .. money(a or 0), rgb(140, 180, 255))
		if b then
			banner("Your weapons were confiscated", rgb(255, 150, 150))
		end
	end
end)

-- The gun store ---------------------------------------------------------------------------------------

local shop = make("Frame", gui, {
	Name = "GunShop",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(760, 520),
	BackgroundColor3 = rgb(16, 17, 20),
	BackgroundTransparency = 0.04,
	BorderSizePixel = 0,
	Visible = false,
	ZIndex = 10,
})
corner(shop, 14)
make("UIStroke", shop, { Color = rgb(240, 200, 60), Transparency = 0.5, Thickness = 2 })
make("UISizeConstraint", shop, { MaxSize = Vector2.new(760, 520) })
local shopTitle = make("TextLabel", shop, {
	Position = UDim2.fromOffset(24, 16),
	Size = UDim2.fromOffset(470, 34),
	TextScaled = true,
	BackgroundTransparency = 1,
	Font = Enum.Font.Michroma,
	TextSize = 24,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = rgb(240, 200, 60),
	Text = "IRON RIDGE OUTFITTERS",
	ZIndex = 11,
})
make("UITextSizeConstraint", shopTitle, { MaxTextSize = 24 })
local shopCash = make("TextLabel", shop, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -64, 0, 18),
	Size = UDim2.fromOffset(200, 30),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBlack,
	TextSize = 22,
	TextXAlignment = Enum.TextXAlignment.Right,
	TextColor3 = rgb(120, 230, 120),
	Text = "",
	ZIndex = 11,
})
local closeButton = make("TextButton", shop, {
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 16),
	Size = UDim2.fromOffset(34, 34),
	BackgroundColor3 = rgb(40, 40, 46),
	Font = Enum.Font.GothamBlack,
	TextSize = 18,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "X",
	AutoButtonColor = true,
	ZIndex = 11,
})
corner(closeButton, 8)
-- frees the mouse while the menu is open, even in first person
make("TextButton", shop, {
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Text = "",
	Modal = true,
	AutoButtonColor = false,
	ZIndex = 10,
})
local shopStatus = make("TextLabel", shop, {
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.new(0, 24, 1, -12),
	Size = UDim2.new(1, -48, 0, 22),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = rgb(200, 200, 210),
	Text = "Click Buy. Ammo boxes top up a weapon you already own.   E or Esc to close.",
	ZIndex = 11,
})
local list = make("ScrollingFrame", shop, {
	Position = UDim2.fromOffset(16, 62),
	Size = UDim2.new(1, -32, 1, -104),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 6,
	CanvasSize = UDim2.fromOffset(0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ZIndex = 11,
})
make("UIListLayout", list, { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder })

local CLASS_NAMES = {
	melee = "MELEE",
	pistol = "HANDGUN",
	smg = "SMG",
	shotgun = "SHOTGUN",
	rifle = "RIFLE",
	sniper = "SNIPER",
	throwable = "THROWN",
}

local rows: { () -> () } = {}

local function statBar(parent: Instance, x: number, label: string, value: number)
	make("TextLabel", parent, {
		Position = UDim2.fromOffset(x, 34),
		Size = UDim2.fromOffset(60, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = rgb(150, 150, 160),
		Text = label,
		ZIndex = 12,
	})
	local back = make("Frame", parent, {
		Position = UDim2.fromOffset(x, 50),
		Size = UDim2.fromOffset(80, 5),
		BackgroundColor3 = rgb(45, 45, 52),
		BorderSizePixel = 0,
		ZIndex = 12,
	})
	make("Frame", back, {
		Size = UDim2.fromScale(math.clamp(value, 0.04, 1), 1),
		BackgroundColor3 = rgb(240, 200, 60),
		BorderSizePixel = 0,
		ZIndex = 13,
	})
end

local function ownedNow(): { [string]: { mag: number, reserve: number } }
	local out = {}
	local raw = player:GetAttribute("Loadout")
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return game:GetService("HttpService"):JSONDecode(raw)
		end)
		if ok and type(decoded) == "table" then
			for _, item in decoded do
				out[item.id] = item
			end
		end
	end
	return out
end

local busy = false
local function buy(what: string, id: string?)
	if busy then
		return
	end
	busy = true
	local ok, success, message = pcall(function()
		return shopRemote:InvokeServer(what, id)
	end)
	busy = false
	if ok then
		shopStatus.Text = message or ""
		shopStatus.TextColor3 = if success then rgb(120, 230, 120) else rgb(255, 120, 120)
		if success then
			Fx.uiSound(Weapons.Sounds.Buy, 0.5, 1.2)
		end
	end
	for _, refresh in rows do
		refresh()
	end
end

local function button(parent: Instance, x: number, w: number, text: string, onClick: () -> ()): TextButton
	local b = make("TextButton", parent, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, x, 0.5, 0),
		Size = UDim2.fromOffset(w, 34),
		BackgroundColor3 = rgb(240, 200, 60),
		Font = Enum.Font.GothamBlack,
		TextSize = 13,
		TextColor3 = rgb(20, 20, 20),
		Text = text,
		AutoButtonColor = true,
		ZIndex = 12,
	})
	corner(b, 6)
	b.MouseButton1Click:Connect(onClick)
	return b
end

local function buildShop()
	local maxDamage, maxRate, maxRange = 0, 0, 0
	for _, id in Weapons.Order do
		local def = Weapons.get(id)
		if def and def.Class ~= "melee" and def.Class ~= "throwable" then
			maxDamage = math.max(maxDamage, def.Damage * (def.Pellets or 1))
			maxRate = math.max(maxRate, def.FireRate)
			maxRange = math.max(maxRange, def.Range)
		end
	end
	local order = 0
	for _, id in Weapons.Order do
		local def = Weapons.get(id)
		if not def or def.Price <= 0 then
			continue
		end
		order += 1
		local row = make("Frame", list, {
			LayoutOrder = order,
			Size = UDim2.new(1, -10, 0, 64),
			BackgroundColor3 = rgb(28, 29, 34),
			BorderSizePixel = 0,
			ZIndex = 11,
		})
		corner(row, 8)
		make("TextLabel", row, {
			Position = UDim2.fromOffset(14, 8),
			Size = UDim2.fromOffset(240, 22),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBlack,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Color3.new(1, 1, 1),
			Text = def.Name,
			ZIndex = 12,
		})
		make("TextLabel", row, {
			Position = UDim2.fromOffset(14, 32),
			Size = UDim2.fromOffset(230, 28),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			TextSize = 11,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextColor3 = rgb(160, 160, 170),
			Text = CLASS_NAMES[def.Class] .. " - " .. (def.Description or ""),
			ZIndex = 12,
		})
		if def.Class == "melee" then
			statBar(row, 260, "DAMAGE", def.Damage / 60)
			statBar(row, 350, "SPEED", def.FireRate / 2.5)
		elseif def.Class == "throwable" then
			statBar(row, 260, "DAMAGE", 1)
			statBar(row, 350, "BLAST", def.Radius / 30)
		else
			statBar(row, 260, "DAMAGE", def.Damage * (def.Pellets or 1) / maxDamage)
			statBar(row, 350, "FIRE RATE", def.FireRate / maxRate)
			statBar(row, 440, "RANGE", def.Range / maxRange)
		end
		local buyButton = button(row, -12, 110, "", function()
			buy("Weapon", id)
		end)
		local ammoButton = if def.Class ~= "melee" and def.Class ~= "throwable"
			then button(row, -130, 110, "", function()
				buy("Ammo", id)
			end)
			else nil
		table.insert(rows, function()
			local have = ownedNow()[id]
			if def.Class == "throwable" then
				buyButton.Text = "+" .. def.AmmoPack .. "  " .. money(def.AmmoPrice)
				buyButton.BackgroundColor3 = rgb(240, 200, 60)
			elseif have then
				buyButton.Text = "OWNED"
				buyButton.BackgroundColor3 = rgb(70, 72, 80)
			else
				buyButton.Text = "BUY  " .. money(def.Price)
				buyButton.BackgroundColor3 = rgb(240, 200, 60)
			end
			if ammoButton then
				ammoButton.Visible = have ~= nil
				ammoButton.Text = "AMMO +" .. def.AmmoPack .. "  " .. money(def.AmmoPrice)
				ammoButton.BackgroundColor3 = rgb(200, 205, 215)
			end
		end)
	end
	-- body armor
	order += 1
	local row = make("Frame", list, {
		LayoutOrder = order,
		Size = UDim2.new(1, -10, 0, 64),
		BackgroundColor3 = rgb(24, 30, 44),
		BorderSizePixel = 0,
		ZIndex = 11,
	})
	corner(row, 8)
	make("TextLabel", row, {
		Position = UDim2.fromOffset(14, 8),
		Size = UDim2.fromOffset(300, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBlack,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = rgb(120, 180, 255),
		Text = "Body Armor",
		ZIndex = 12,
	})
	make("TextLabel", row, {
		Position = UDim2.fromOffset(14, 32),
		Size = UDim2.fromOffset(400, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = rgb(160, 160, 170),
		Text = "Kevlar vest. Soaks up 100 damage before you get hurt.",
		ZIndex = 12,
	})
	local armorButton = button(row, -12, 110, "BUY  " .. money(Weapons.ArmorPrice), function()
		buy("Armor", nil)
	end)
	table.insert(rows, function()
		local full = (player:GetAttribute("Armor") or 0) >= 100
		armorButton.Text = if full then "FULL" else "BUY  " .. money(Weapons.ArmorPrice)
		armorButton.BackgroundColor3 = if full then rgb(70, 72, 80) else rgb(120, 180, 255)
	end)
end
buildShop()

local shopOpenedAt = 0
local shopCounter: BasePart? = nil
local shopPrompt: ProximityPrompt? = nil

local function setShop(open: boolean, prompt: ProximityPrompt?)
	shop.Visible = open
	player:SetAttribute("ShopOpen", open)
	if open then
		shopOpenedAt = os.clock()
		local at = prompt and prompt.Parent
		shopCounter = if at and at:IsA("BasePart") then at else nil
		-- hide the "Browse" bubble while the menu is up (only on this screen)
		if prompt then
			prompt.Enabled = false
			shopPrompt = prompt
		end
		shopTitle.Text = string.upper(if prompt and prompt.ObjectText ~= "" then prompt.ObjectText else "Gun Store")
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		shopStatus.Text = "Click Buy. Ammo boxes top up a weapon you already own.   E or Esc to close."
		shopStatus.TextColor3 = rgb(200, 200, 210)
		for _, refresh in rows do
			refresh()
		end
	else
		shopCounter = nil
		if shopPrompt then
			shopPrompt.Enabled = true
			shopPrompt = nil
		end
	end
end
closeButton.MouseButton1Click:Connect(function()
	setShop(false)
end)
ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
	if (who == nil or who == player) and prompt:GetAttribute("Shop") == "Guns" then
		setShop(true, prompt)
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if not shop.Visible then
		return
	end
	-- the same E press that opened the menu must not close it again
	local justOpened = os.clock() - shopOpenedAt < 0.35
	if
		input.KeyCode == Enum.KeyCode.Escape
		or input.KeyCode == Enum.KeyCode.ButtonB
		or (input.KeyCode == Enum.KeyCode.E and not processed and not justOpened)
	then
		setShop(false)
	end
end)
-- walking away from the counter closes the menu
RunService.Heartbeat:Connect(function()
	if not shop.Visible then
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root or (shopCounter and (not shopCounter.Parent or (shopCounter.Position - root.Position).Magnitude > 20)) then
		setShop(false)
	end
end)
player:GetAttributeChangedSignal("Cash"):Connect(function()
	shopCash.Text = money(player:GetAttribute("Cash") or 0)
end)
shopCash.Text = money(player:GetAttribute("Cash") or 0)

-- Every frame ---------------------------------------------------------------------------------------------

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local health = if humanoid then humanoid.Health else 0
	local maxHealth = if humanoid then humanoid.MaxHealth else 100
	local hp = math.clamp(health / maxHealth, 0, 1)
	healthFill.Size = UDim2.fromScale(hp, 1)
	local trail = healthTrail.Size.X.Scale
	healthTrail.Size = UDim2.fromScale(if trail > hp then math.max(hp, trail - dt * 0.35) else hp, 1)
	healthFill.BackgroundColor3 = if hp < 0.25
		then rgb(230, 60, 60)
		elseif hp < 0.5 then rgb(240, 180, 50)
		else rgb(80, 210, 110)
	healthText.Text = tostring(math.ceil(health))
	local armor = (player:GetAttribute("Armor") or 0) / 100
	armorFill.Size = UDim2.fromScale(math.clamp(armor, 0, 1), 1)
	local at = armorTrail.Size.X.Scale
	armorTrail.Size = UDim2.fromScale(if at > armor then math.max(armor, at - dt * 0.35) else armor, 1)
	armorText.Text = if armor > 0 then tostring(math.ceil(armor * 100)) else ""

	-- red edges: a flash when hurt, a steady pulse when low
	if health < lastHealth - 0.5 then
		hurtFlash = math.min(1, hurtFlash + (lastHealth - health) / 30 + 0.2)
	end
	lastHealth = health
	hurtFlash = math.max(0, hurtFlash - dt * 1.4)
	local low = if hp < 0.3 and health > 0 then (0.35 + 0.15 * math.sin(os.clock() * 6)) * (1 - hp / 0.3) else 0
	local strength = math.clamp(math.max(hurtFlash * 0.7, low), 0, 0.85)
	for _, f in edges do
		f.BackgroundTransparency = 1 - strength
	end
end)

player.CharacterAdded:Connect(function(character)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	lastHealth = humanoid.Health
	setShop(false)
end)
