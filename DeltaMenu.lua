-- Delta Menu v3 для Delta Executor

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local ok, err = pcall(function()

-- ждём полной загрузки игры, чтобы не словить ошибки при старте
if not game:IsLoaded() then
	game.Loaded:Wait()
end

-- приветственное уведомление о запуске
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {
		Title = "Delta Menu v2",
		Text = "Меню загружается...",
		Duration = 3,
	})
end)

for _, name in ipairs({ "DeltaMenuGui", "DeltaTeleportPanel" }) do
	local old = playerGui:FindFirstChild(name)
	if old then old:Destroy() end
	pcall(function()
		local cg = game:GetService("CoreGui"):FindFirstChild(name)
		if cg then cg:Destroy() end
	end)
end

--== НАСТРОЙКИ

local OPEN_SIZE = UDim2.fromOffset(560, 380)
local MENU_KEY = Enum.KeyCode.RightControl
local MAX_FLY_SPEED = 50

local TABS = { "Главная", "Полёт", "Игроки", "Телепорт", "Настройки" }

--== СОСТОЯНИЕ

local savedPosition = nil
local flyOn = false
local flySpeed = 1
local espOn = false
local themeName = "Dark"
local currentTab = nil

--== ТЕМЫ

-- предварительные объявления: определяются ниже, но нужны раньше
local selectTab
local setOpen

local THEMES = {
	Dark = {
		Background = Color3.fromRGB(18, 18, 26),
		Panel      = Color3.fromRGB(26, 26, 37),
		Panel2     = Color3.fromRGB(35, 35, 48),
		Hover      = Color3.fromRGB(48, 48, 66),
		Accent     = Color3.fromRGB(124, 92, 255),
		AccentDark = Color3.fromRGB(88, 63, 200),
		Text       = Color3.fromRGB(235, 235, 245),
		TextDim    = Color3.fromRGB(150, 150, 178),
		Stroke     = Color3.fromRGB(72, 72, 104),
	},
	Light = {
		Background = Color3.fromRGB(245, 245, 250),
		Panel      = Color3.fromRGB(255, 255, 255),
		Panel2     = Color3.fromRGB(229, 229, 240),
		Hover      = Color3.fromRGB(210, 210, 226),
		Accent     = Color3.fromRGB(108, 80, 235),
		AccentDark = Color3.fromRGB(84, 60, 190),
		Text       = Color3.fromRGB(30, 30, 42),
		TextDim    = Color3.fromRGB(110, 110, 132),
		Stroke     = Color3.fromRGB(200, 200, 216),
	},
}

local function C(key)
	return THEMES[themeName][key]
end

local themed = {}
local restyler = {}

local function themable(obj, prop, key)
	table.insert(themed, { obj = obj, prop = prop, key = key })
	obj[prop] = C(key)
end

local function addRestyler(fn)
	table.insert(restyler, fn)
end

local function applyTheme(name)
	themeName = name
	for _, t in ipairs(themed) do
		t.obj[t.prop] = C(t.key)
	end
	for _, fn in ipairs(restyler) do
		fn()
	end
	if currentTab then
		selectTab(currentTab) -- задекларирована ниже, вызовется после её определения
	end
end

--== ХЕЛПЕРЫ

local function create(class, props, parent)
	local obj = Instance.new(class)
	for k, v in pairs(props) do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end

local function round(obj, r)
	create("UICorner", { CornerRadius = UDim.new(0, r) }, obj)
end

local function outline(obj, thickness)
	local s = create("UIStroke", { Thickness = thickness or 1 }, obj)
	themable(s, "Color", "Stroke")
	return s
end

local function makeDraggable(handle, target)
	local dragging = false
	local dragStart, startPos

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = target.Position
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - dragStart
			target.Position = UDim2.new(
				startPos.X.Scale, startPos.X.Offset + delta.X,
				startPos.Y.Scale, startPos.Y.Offset + delta.Y
			)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
end

local function hoverColor(btn, enterKey, leaveKey)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = C(enterKey) }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12), { BackgroundColor3 = C(leaveKey) }):Play()
	end)
end

--== GUI

local screenGui = create("ScreenGui", {
	Name = "DeltaMenuGui",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
-- как в классических скриптах для исполнителей: сначала пробуем CoreGui
local coreOkMain = pcall(function()
	screenGui.Parent = game:GetService("CoreGui")
end)
if not coreOkMain then
	screenGui.Parent = playerGui
end

-- КРУЖОК (виден, когда меню свёрнуто)
local circleBtn = create("TextButton", {
	Name = "ToggleButton",
	Size = UDim2.fromOffset(52, 52),
	Position = UDim2.new(0, 24, 0.5, -26),
	Text = "Δ",
	TextSize = 26,
	Font = Enum.Font.GothamBold,
	AutoButtonColor = false,
	Visible = false,
	Parent = screenGui,
})
round(circleBtn, 26)
outline(circleBtn, 2)
themable(circleBtn, "BackgroundColor3", "Accent")
themable(circleBtn, "TextColor3", "Text")

circleBtn.MouseEnter:Connect(function()
	TweenService:Create(circleBtn, TweenInfo.new(0.12), { Size = UDim2.fromOffset(58, 58) }):Play()
end)
circleBtn.MouseLeave:Connect(function()
	TweenService:Create(circleBtn, TweenInfo.new(0.12), { Size = UDim2.fromOffset(52, 52) }):Play()
end)

makeDraggable(circleBtn, circleBtn)

local pressStart = nil
circleBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		pressStart = input.Position
	end
end)
UserInputService.InputChanged:Connect(function(input)
	if pressStart and (input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch) then
		if (input.Position - pressStart).Magnitude > 8 then
			pressStart = nil
		end
	end
end)
circleBtn.InputEnded:Connect(function(input)
	if (input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch) and pressStart then
		pressStart = nil
		setOpen(true)
	end
end)

-- ГЛАВНОЕ ОКНО
local main = create("Frame", {
	Name = "Main",
	Size = OPEN_SIZE,
	Position = UDim2.new(0.5, 0, 0.5, 0),
	AnchorPoint = Vector2.new(0.5, 0.5),
	BorderSizePixel = 0,
	ClipsDescendants = true,
	Parent = screenGui,
})
round(main, 12)
outline(main, 1)
themable(main, "BackgroundColor3", "Background")

local uiScale = create("UIScale", { Scale = 1 }, main)

-- Верхняя панель
local titleBar = create("Frame", {
	Name = "TitleBar",
	Size = UDim2.new(1, 0, 0, 42),
	BorderSizePixel = 0,
	Parent = main,
})
themable(titleBar, "BackgroundColor3", "Panel")
local cover = create("Frame", {
	BackgroundColor3 = C("Panel"),
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 0.5, 0),
	Position = UDim2.new(0, 0, 0.5, 0),
	Parent = titleBar,
})
themable(cover, "BackgroundColor3", "Panel")

local titleText = create("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(16, 0),
	Size = UDim2.new(0.5, 0, 1, 0),
	Text = "Δ  Delta Menu",
	Font = Enum.Font.GothamBold,
	TextSize = 16,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = titleBar,
})
themable(titleText, "TextColor3", "Text")

local function titleButton(text, xOffset)
	local btn = create("TextButton", {
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.new(1, xOffset, 0, 6),
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		AutoButtonColor = false,
		Parent = titleBar,
	})
	round(btn, 8)
	hoverColor(btn, "Hover", "Panel2")
	themable(btn, "BackgroundColor3", "Panel2")
	themable(btn, "TextColor3", "TextDim")
	return btn
end

local minimizeBtn = titleButton("—", -76)
local closeBtn = titleButton("✕", -38)

-- Колонка вкладок
local tabColumn = create("Frame", {
	Name = "TabColumn",
	Position = UDim2.fromOffset(0, 42),
	Size = UDim2.new(0, 140, 1, -42),
	BorderSizePixel = 0,
	Parent = main,
})
themable(tabColumn, "BackgroundColor3", "Panel")

create("UIListLayout", {
	Padding = UDim.new(0, 6),
	SortOrder = Enum.SortOrder.LayoutOrder,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
}, tabColumn)
create("UIPadding", { PaddingTop = UDim.new(0, 10) }, tabColumn)

local content = create("Frame", {
	Name = "Content",
	Position = UDim2.fromOffset(140, 42),
	Size = UDim2.new(1, -140, 1, -42),
	BackgroundTransparency = 1,
	Parent = main,
})

--== ВКЛАДКИ

local pages = {}
local tabButtons = {}

function selectTab(name)
	currentTab = name
	for tabName, page in pairs(pages) do
		page.Visible = (tabName == name)
	end
	for tabName, btn in pairs(tabButtons) do
		local active = (tabName == name)
		btn.BackgroundTransparency = active and 0 or 1
		btn.TextColor3 = active and C("Text") or C("TextDim")
	end
end

for i, name in ipairs(TABS) do
	local btn = create("TextButton", {
		Size = UDim2.new(1, -16, 0, 34),
		BackgroundColor3 = C("Accent"),
		BackgroundTransparency = 1,
		Text = name,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextColor3 = C("TextDim"),
		AutoButtonColor = false,
		LayoutOrder = i,
		Parent = tabColumn,
	})
	round(btn, 8)
	themable(btn, "BackgroundColor3", "Accent")
	tabButtons[name] = btn
	btn.MouseButton1Click:Connect(function()
		selectTab(name)
	end)

	local page = create("Frame", {
		Name = name,
		Size = UDim2.new(1, -20, 1, -20),
		Position = UDim2.fromOffset(10, 10),
		BackgroundTransparency = 1,
		Visible = false,
		Parent = content,
	})
	create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	pages[name] = page
end

local function addButton(pageName, text, callback)
	local page = pages[pageName]
	if not page then return end
	local placeholder = page:FindFirstChild("Placeholder")
	if placeholder then placeholder:Destroy() end

	local btn = create("TextButton", {
		Size = UDim2.new(1, -20, 0, 34),
		Text = "  " .. text,
		Font = Enum.Font.GothamMedium,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		AutoButtonColor = false,
		Parent = page,
	})
	round(btn, 8)
	hoverColor(btn, "Hover", "Panel2")
	themable(btn, "BackgroundColor3", "Panel2")
	themable(btn, "TextColor3", "Text")

	btn.MouseButton1Click:Connect(function()
		if callback then callback() end
	end)
	return btn
end

local function addLabel(pageName, text, small)
	local page = pages[pageName]
	if not page then return end
	local label = create("TextLabel", {
		Size = UDim2.new(1, -20, 0, small and 16 or 20),
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.Gotham,
		TextSize = small and 12 or 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextWrapped = true,
		Parent = page,
	})
	themable(label, "TextColor3", "TextDim")
	return label
end

local function addToggle(pageName, text, initial, callback)
	local state = initial
	local btn
	local function restyle()
		if not btn then return end
		btn.BackgroundColor3 = state and C("Accent") or C("Panel2")
		btn.TextColor3 = state and Color3.fromRGB(255, 255, 255) or C("Text")
		btn.Text = "  " .. text .. (state and ": вкл" or ": выкл")
	end
	btn = addButton(pageName, text, function()
		state = not state
		restyle()
		if callback then
			callback(state, function(on)
				state = on
				restyle()
			end)
		end
	end)
	addRestyler(restyle)
	restyle()
	return btn
end

--== ПОЛЁТ (логика FlyGuiV3, адаптирована)

local FLY_STATES = {
	Enum.HumanoidStateType.Climbing, Enum.HumanoidStateType.FallingDown,
	Enum.HumanoidStateType.Flying, Enum.HumanoidStateType.Freefall,
	Enum.HumanoidStateType.GettingUp, Enum.HumanoidStateType.Jumping,
	Enum.HumanoidStateType.Landed, Enum.HumanoidStateType.Physics,
	Enum.HumanoidStateType.PlatformStanding, Enum.HumanoidStateType.Ragdoll,
	Enum.HumanoidStateType.Running, Enum.HumanoidStateType.RunningNoPhysics,
	Enum.HumanoidStateType.Seated, Enum.HumanoidStateType.StrafingNoPhysics,
	Enum.HumanoidStateType.Swimming,
}

local tpConns = {}
local flyConn = nil
local upHeld, downHeld = false, false
local flyKeys = { f = false, b = false, l = false, r = false }

local function setTpwalking(on)
	for _, c in ipairs(tpConns) do c:Disconnect() end
	tpConns = {}
	if not on then return end
	for _ = 1, flySpeed do
		local conn
		conn = RunService.Heartbeat:Connect(function()
			local chr = player.Character
			local hum = chr and chr:FindFirstChildOfClass("Humanoid")
			if hum and hum.MoveDirection.Magnitude > 0 then
				chr:TranslateBy(hum.MoveDirection)
			end
		end)
		table.insert(tpConns, conn)
	end
end

local function stopFly()
	flyOn = false
	upHeld, downHeld = false, false
	flyKeys = { f = false, b = false, l = false, r = false }
	setTpwalking(false)
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	local chr = player.Character
	local hum = chr and chr:FindFirstChildOfClass("Humanoid")
	local root = chr and chr:FindFirstChild("HumanoidRootPart")
	if root then
		local bg = root:FindFirstChild("FlyGyro")
		if bg then bg:Destroy() end
		local bv = root:FindFirstChild("FlyVelocity")
		if bv then bv:Destroy() end
	end
	if hum then
		hum.PlatformStand = false
		for _, s in ipairs(FLY_STATES) do
			hum:SetStateEnabled(s, true)
		end
		hum:ChangeState(Enum.HumanoidStateType.RunningNoPhysics)
	end
	local anim = chr and chr:FindFirstChildOfClass("Animate")
	if anim then anim.Disabled = false end
end

local function startFly()
	local chr = player.Character
	local hum = chr and chr:FindFirstChildOfClass("Humanoid")
	local root = chr and chr:FindFirstChild("HumanoidRootPart")
	if not (chr and hum and root) then
		return false
	end

	flyOn = true

	local bg = Instance.new("BodyGyro")
	bg.Name = "FlyGyro"
	bg.P = 9e4
	bg.MaxTorque = Vector3.new(9e9, 9e9, 9e9)
	bg.CFrame = root.CFrame
	bg.Parent = root

	local bv = Instance.new("BodyVelocity")
	bv.Name = "FlyVelocity"
	bv.Velocity = Vector3.new(0, 0.1, 0)
	bv.MaxForce = Vector3.new(9e9, 9e9, 9e9)
	bv.Parent = root

	hum.PlatformStand = true
	local anim = chr:FindFirstChildOfClass("Animate")
	if anim then anim.Disabled = true end
	for _, s in ipairs(FLY_STATES) do
		hum:SetStateEnabled(s, false)
	end
	hum:ChangeState(Enum.HumanoidStateType.Swimming)

	setTpwalking(true)

	local spd = 0
	local maxs = MAX_FLY_SPEED

	flyConn = RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		local c = player.Character
		local r = c and c:FindFirstChild("HumanoidRootPart")
		local b = r and r:FindFirstChild("FlyVelocity")
		local g = r and r:FindFirstChild("FlyGyro")
		if not (cam and b and g) then return end

		local fwd = (flyKeys.f and 1 or 0) - (flyKeys.b and 1 or 0)
		local side = (flyKeys.r and 1 or 0) - (flyKeys.l and 1 or 0)

		if fwd ~= 0 or side ~= 0 or upHeld or downHeld then
			spd = math.min(spd + 1.5, maxs * flySpeed)
		else
			spd = math.max(spd - 2, 0)
		end

		local dir = cam.CFrame.LookVector * fwd + cam.CFrame.RightVector * side
		if dir.Magnitude > 0 then
			dir = dir.Unit
		end
		local vel = dir * spd
		if upHeld then vel = vel + Vector3.new(0, spd, 0) end
		if downHeld then vel = vel - Vector3.new(0, spd, 0) end
		b.Velocity = vel

		g.CFrame = cam.CFrame * CFrame.Angles(-math.rad(fwd * 12), 0, 0)
	end)

	return true
end

UserInputService.InputBegan:Connect(function(input)
	local k = input.KeyCode
	if k == Enum.KeyCode.W then flyKeys.f = true
	elseif k == Enum.KeyCode.S then flyKeys.b = true
	elseif k == Enum.KeyCode.A then flyKeys.l = true
	elseif k == Enum.KeyCode.D then flyKeys.r = true
	elseif k == Enum.KeyCode.Space then upHeld = true
	elseif k == Enum.KeyCode.LeftShift then downHeld = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	local k = input.KeyCode
	if k == Enum.KeyCode.W then flyKeys.f = false
	elseif k == Enum.KeyCode.S then flyKeys.b = false
	elseif k == Enum.KeyCode.A then flyKeys.l = false
	elseif k == Enum.KeyCode.D then flyKeys.r = false
	elseif k == Enum.KeyCode.Space then upHeld = false
	elseif k == Enum.KeyCode.LeftShift then downHeld = false
	end
end)

player.CharacterAdded:Connect(function()
	task.wait(0.7)
	if flyOn then
		stopFly()
		task.wait(0.2)
		startFly()
	end
end)

--== ESP (подсветка сквозь стены)

local espConns = {}

local function clearESP()
	for _, c in ipairs(espConns) do c:Disconnect() end
	espConns = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local ch = plr.Character
		if ch then
			local h = ch:FindFirstChild("DeltaESP")
			if h then h:Destroy() end
			local bb = ch:FindFirstChild("DeltaESPName")
			if bb then bb:Destroy() end
		end
	end
end

local function applyESPToCharacter(plr, ch)
	if not (ch and ch ~= player.Character) then return end
	if not ch:FindFirstChild("DeltaESP") then
		local h = Instance.new("Highlight")
		h.Name = "DeltaESP"
		h.FillColor = C("Accent")
		h.OutlineColor = Color3.fromRGB(255, 255, 255)
		h.FillTransparency = 0.5
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = ch
	end
	local head = ch:FindFirstChild("Head") or ch:FindFirstChildWhichIsA("BasePart")
	if head and not ch:FindFirstChild("DeltaESPName") then
		local bb = Instance.new("BillboardGui")
		bb.Name = "DeltaESPName"
		bb.Size = UDim2.new(0, 120, 0, 28)
		bb.StudsOffset = Vector3.new(0, 2.6, 0)
		bb.AlwaysOnTop = true
		bb.Adornee = head
		bb.Parent = ch
		local label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 1, 0)
		label.BackgroundTransparency = 1
		label.Text = plr.Name
		label.Font = Enum.Font.GothamBold
		label.TextSize = 14
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextStrokeTransparency = 0.3
		label.Parent = bb
	end
end

local function startESP()
	espOn = true
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player then
			if plr.Character then applyESPToCharacter(plr, plr.Character) end
			table.insert(espConns, plr.CharacterAdded:Connect(function(ch)
				task.wait(0.5)
				if espOn then applyESPToCharacter(plr, ch) end
			end))
		end
	end
	table.insert(espConns, Players.PlayerAdded:Connect(function(plr)
		table.insert(espConns, plr.CharacterAdded:Connect(function(ch)
			task.wait(0.5)
			if espOn then applyESPToCharacter(plr, ch) end
		end))
		if plr.Character then applyESPToCharacter(plr, plr.Character) end
	end))
end

-- при смене темы перекрашиваем существующую подсветку игроков
addRestyler(function()
	if not espOn then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		local ch = plr.Character
		local h = ch and ch:FindFirstChild("DeltaESP")
		if h then h.FillColor = C("Accent") end
	end
end)

--== ТЕЛЕПОРТ

local tabStatusLabel = nil
local panelStatusLabel = nil

local function posText()
	if not savedPosition then return "точка не сохранена" end
	local p = savedPosition.Position
	return string.format("%d, %d, %d", math.floor(p.X), math.floor(p.Y), math.floor(p.Z))
end

local function refreshTeleportStatus()
	local t = "Точка: " .. posText()
	if tabStatusLabel then tabStatusLabel.Text = t end
	if panelStatusLabel then panelStatusLabel.Text = t end
end

local function savePoint()
	local chr = player.Character
	local root = chr and chr:FindFirstChild("HumanoidRootPart")
	if root then
		savedPosition = root.CFrame
		refreshTeleportStatus()
		return true
	end
	return false
end

local function goToPoint()
	if savedPosition then
		local chr = player.Character
		local root = chr and chr:FindFirstChild("HumanoidRootPart")
		if root then
			root.CFrame = savedPosition
			return true
		end
	end
	return false
end

--== МАНИ-ПАНЕЛЬ ТЕЛЕПОРТА

local panelGui = Instance.new("ScreenGui")
panelGui.Name = "DeltaTeleportPanel"
panelGui.ResetOnSpawn = false
panelGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local coreOk = pcall(function()
	panelGui.Parent = game:GetService("CoreGui")
end)
if not coreOk then
	panelGui.Parent = playerGui
end

local panel = create("Frame", {
	Name = "Panel",
	Size = UDim2.fromOffset(240, 150),
	Position = UDim2.new(0, 30, 0.6, 0),
	BackgroundColor3 = C("Background"),
	BorderSizePixel = 0,
	Parent = panelGui,
})
round(panel, 10)
outline(panel, 1)
themable(panel, "BackgroundColor3", "Background")

local panelBar = create("Frame", {
	Size = UDim2.new(1, 0, 0, 30),
	BackgroundColor3 = C("Accent"),
	BorderSizePixel = 0,
	Parent = panel,
})
round(panelBar, 10)
local panelCover = create("Frame", {
	BackgroundColor3 = C("Accent"),
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 0.5, 0),
	Position = UDim2.new(0, 0, 0.5, 0),
	Parent = panelBar,
})
themable(panelBar, "BackgroundColor3", "Accent")
themable(panelCover, "BackgroundColor3", "Accent")

create("TextLabel", {
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(10, 0),
	Size = UDim2.new(0.6, 0, 1, 0),
	Text = "Точка телепорта",
	Font = Enum.Font.GothamBold,
	TextSize = 13,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	Parent = panelBar,
})

local panelMinBtn = create("TextButton", {
	Size = UDim2.fromOffset(24, 24),
	Position = UDim2.new(1, -54, 0, 3),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.25,
	Text = "—",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	AutoButtonColor = false,
	Parent = panelBar,
})
round(panelMinBtn, 6)

local panelCloseBtn = create("TextButton", {
	Size = UDim2.fromOffset(24, 24),
	Position = UDim2.new(1, -26, 0, 3),
	BackgroundColor3 = Color3.fromRGB(255, 255, 255),
	BackgroundTransparency = 0.25,
	Text = "✕",
	Font = Enum.Font.GothamBold,
	TextSize = 14,
	TextColor3 = Color3.fromRGB(255, 255, 255),
	AutoButtonColor = false,
	Parent = panelBar,
})
round(panelCloseBtn, 6)

local panelBody = create("Frame", {
	Position = UDim2.fromOffset(10, 38),
	Size = UDim2.new(1, -20, 1, -46),
	BackgroundTransparency = 1,
	Parent = panel,
})

local function panelButton(text, y, callback)
	local btn = create("TextButton", {
		Size = UDim2.new(1, 0, 0, 34),
		Position = UDim2.new(0, 0, 0, y),
		BackgroundColor3 = C("Panel2"),
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		TextColor3 = C("Text"),
		AutoButtonColor = false,
		Parent = panelBody,
	})
	round(btn, 8)
	hoverColor(btn, "Hover", "Panel2")
	themable(btn, "BackgroundColor3", "Panel2")
	themable(btn, "TextColor3", "Text")
	btn.MouseButton1Click:Connect(callback)
	return btn
end

panelButton("Сохранить точку", 0, function()
	savePoint()
end)
panelButton("Лететь к точке", 42, function()
	goToPoint()
end)

panelStatusLabel = create("TextLabel", {
	Position = UDim2.new(0, 0, 0, 80),
	Size = UDim2.new(1, 0, 0, 16),
	BackgroundTransparency = 1,
	Text = "Точка: не сохранена",
	Font = Enum.Font.Gotham,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	Parent = panelBody,
})
themable(panelStatusLabel, "TextColor3", "TextDim")

panelMinBtn.MouseButton1Click:Connect(function()
	local minimized = panelBody.Visible
	panelBody.Visible = not minimized
	panel.Size = minimized and UDim2.fromOffset(240, 30) or UDim2.fromOffset(240, 150)
	panelMinBtn.Text = minimized and "+" or "—"
end)

panelCloseBtn.MouseButton1Click:Connect(function()
	panelGui.Enabled = false
end)

makeDraggable(panelBar, panel)

--== ЗАПОЛНЕНИЕ ВКЛАДОК

-- Главная
local pingLabel = addLabel("Главная", "Пинг: ...")
addLabel("Главная", "Меню: Delta Menu v2")
addLabel("Главная", "RightControl — открыть/закрыть меню")
addLabel("Главная", "Кружок — свёрнутое меню, его можно тащить")

-- Полёт
addToggle("Полёт", "Полёт", false, function(state, setVisual)
	if state then
		if not startFly() then
			stopFly()
			setVisual(false)
		end
	else
		stopFly()
	end
end)
addLabel("Полёт", "Включает/выключает полёт. Летишь, куда смотрит камера", true)

local speedLabel = addLabel("Полёт", "Скорость: 1")

addButton("Полёт", "Скорость +", function()
	flySpeed = flySpeed + 1
	speedLabel.Text = "Скорость: " .. flySpeed
	if flyOn then setTpwalking(false); setTpwalking(true) end
end)
addLabel("Полёт", "Увеличивает скорость полёта", true)

addButton("Полёт", "Скорость −", function()
	if flySpeed > 1 then
		flySpeed = flySpeed - 1
		speedLabel.Text = "Скорость: " .. flySpeed
		if flyOn then setTpwalking(false); setTpwalking(true) end
	end
end)
addLabel("Полёт", "Уменьшает скорость (минимум 1)", true)

local function holdButton(pageName, text, setter)
	local btn = addButton(pageName, text, function() end)
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			setter(true)
		end
	end)
	btn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			setter(false)
		end
	end)
	return btn
end

holdButton("Полёт", "Вверх (удерживай)", function(v) upHeld = v end)
addLabel("Полёт", "Держи нажатой — поднимаешься вверх", true)
holdButton("Полёт", "Вниз (удерживай)", function(v) downHeld = v end)
addLabel("Полёт", "Держи нажатой — опускаешься вниз", true)
addLabel("Полёт", "На ПК: WASD — лететь, Пробел — вверх, Shift — вниз", true)

-- Игроки
addToggle("Игроки", "Подсветка сквозь стены", false, function(state)
	if state then
		startESP()
	else
		espOn = false
		clearESP()
	end
end)
addLabel("Игроки", "Включает подсветку игроков и их имена — видно сквозь стены", true)
addLabel("Игроки", "Новые игроки и респауны подхватываются автоматически", true)

-- Телепорт
addButton("Телепорт", "Сохранить точку", function()
	savePoint()
end)
addLabel("Телепорт", "Запоминает место, где ты сейчас стоишь", true)
addButton("Телепорт", "Телепортироваться к точке", function()
	goToPoint()
end)
addLabel("Телепорт", "Переносит тебя в сохранённую точку", true)
addButton("Телепорт", "Показать мини-панель", function()
	panelGui.Enabled = true
end)
addLabel("Телепорт", "Маленькое окно с теми же кнопками — его можно таскать, сворачивать и убирать", true)
tabStatusLabel = addLabel("Телепорт", "Точка: не сохранена")

-- Настройки
local themeButtons = {}
local function refreshThemeButtons()
	for name, btn in pairs(themeButtons) do
		btn.BackgroundColor3 = (name == themeName) and C("Accent") or C("Panel2")
	end
end

themeButtons["Dark"] = addButton("Настройки", "Тёмная тема", function()
	applyTheme("Dark")
	refreshThemeButtons()
end)
addLabel("Настройки", "Перекрашивает всё меню в тёмный цвет", true)
themeButtons["Light"] = addButton("Настройки", "Светлая тема", function()
	applyTheme("Light")
	refreshThemeButtons()
end)
addLabel("Настройки", "Перекрашивает всё меню в светлый цвет", true)

addLabel("Настройки", "RightControl — скрыть/показать меню")
addLabel("Настройки", "Полёт: WASD + Пробел / Shift")
addLabel("Настройки", "ESP и телепорт — во вкладках выше")

refreshThemeButtons()
addRestyler(refreshThemeButtons)

--== ОТКРЫТИЕ / ЗАКРЫТИЕ

local isOpen = true

function setOpen(open)
	isOpen = open
	if open then
		main.Visible = true
		circleBtn.Visible = false
		uiScale.Scale = 0.7
		TweenService:Create(uiScale,
			TweenInfo.new(0.25, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Scale = 1 }):Play()
	else
		local tw = TweenService:Create(uiScale,
			TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.In),
			{ Scale = 0.7 })
		local closed = false
		tw.Completed:Connect(function()
			if closed then return end
			closed = true
			if not isOpen then
				main.Visible = false
				circleBtn.Visible = true
			end
		end)
		tw:Play()
	end
end

makeDraggable(titleBar, main)

minimizeBtn.MouseButton1Click:Connect(function()
	setOpen(false)
end)
closeBtn.MouseButton1Click:Connect(function()
	setOpen(false)
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.KeyCode == MENU_KEY then
		setOpen(not isOpen)
	end
end)

--== ПИНГ

task.spawn(function()
	while screenGui.Parent do
		if pingLabel then
			local ms = math.floor(player:GetNetworkPing() * 1000 + 0.5)
			pingLabel.Text = "Пинг: " .. ms .. " мс"
		end
		task.wait(1)
	end
end)

--== СТАРТ

selectTab(TABS[1])
refreshTeleportStatus()

-- уведомление о готовности
pcall(function()
	game:GetService("StarterGui"):SetCore("SendNotification", {
		Title = "Delta Menu v2",
		Text = "Меню готово! RightControl — открыть/закрыть.",
		Duration = 5,
	})
end)

end)

if not ok then
	warn("[Delta Menu] ОШИБКА ЗАПУСКА: " .. tostring(err))
else
	print("[Delta Menu] загружен. RightControl — открыть/закрыть меню.")
end
