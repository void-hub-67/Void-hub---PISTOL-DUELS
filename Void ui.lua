local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local MarketplaceService = game:GetService("MarketplaceService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

local REQUIRE_TARGET_GAME = true

local function notify(text)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = "void hub | PISTOL DUELS",
			Text = text,
			Duration = 3,
		})
	end)
end

local function nameMatches(str)
	if type(str) ~= "string" then return false end
	local s = string.lower(str)
	if string.find(s, "pistol duels [akimbo]", 1, true) then
		return true
	end
	if string.find(s, "pistol duels", 1, true) then
		return true
	end
	if string.find(s, "pistol", 1, true) and string.find(s, "duel", 1, true) then
		return true
	end
	return false
end

local function isTargetGame()
	if not REQUIRE_TARGET_GAME then
		return true
	end

	if nameMatches(game.Name) then
		return true
	end

	local okPlace, placeInfo = pcall(function()
		return MarketplaceService:GetProductInfo(game.PlaceId)
	end)
	if okPlace and placeInfo and nameMatches(placeInfo.Name) then
		return true
	end

	local okGame, gameInfo = pcall(function()
		return MarketplaceService:GetProductInfo(game.GameId)
	end)
	if okGame and gameInfo and nameMatches(gameInfo.Name) then
		return true
	end

	return false
end

if not isTargetGame() then
	notify("Place check failed (PlaceId: " .. tostring(game.PlaceId) .. "). Only runs in PISTOL DUELS [AKIMBO].")
	return
end

local Settings = {
	MenuOpen = true,
	AimbotEnabled = false,
	ShowFOV = true,
	AimbotSmooth = 0.60,
	AimbotFOV = 40,
	AimPart = "Head",
	WallCheck = true,
	TeamCheck = false,
	ESPEnabled = false,
	ShowBoxes = true,
	ShowNameHP = true,
	ShowDistance = true,
	ShowTracers = true,
	SpeedEnabled = false,
	WalkSpeed = 28,
	JumpEnabled = false,
	JumpPower = 75,
	FOVColor = Color3.fromRGB(255, 255, 255),
	VisibleColor = Color3.fromRGB(55, 235, 95),
	HiddenColor = Color3.fromRGB(255, 55, 55),
}

local NEUTRAL_COLORS = {
	[BrickColor.White().Color] = true,
	[BrickColor.new("Medium stone grey").Color] = true,
	[BrickColor.new("Institutional white").Color] = true,
}

-- ===================== MOVEMENT (SPEED & JUMP) =====================
local defaultWalkSpeed = nil
local defaultJumpPower = nil
local defaultJumpHeight = nil
local defaultUseJumpPower = nil

local function captureDefaultMovement(hum)
	if not hum then return end
	if defaultWalkSpeed == nil then
		defaultWalkSpeed = hum.WalkSpeed
	end
	if defaultUseJumpPower == nil then
		defaultUseJumpPower = hum.UseJumpPower
	end
	if defaultJumpPower == nil then
		defaultJumpPower = hum.JumpPower
	end
	if defaultJumpHeight == nil then
		defaultJumpHeight = hum.JumpHeight
	end
end

local function updateMovement()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end

	captureDefaultMovement(hum)

	if Settings.SpeedEnabled then
		if hum.WalkSpeed ~= Settings.WalkSpeed then
			hum.WalkSpeed = Settings.WalkSpeed
		end
	elseif defaultWalkSpeed ~= nil and hum.WalkSpeed ~= defaultWalkSpeed then
		hum.WalkSpeed = defaultWalkSpeed
	end

	if Settings.JumpEnabled then
		if hum.UseJumpPower then
			if hum.JumpPower ~= Settings.JumpPower then
				hum.JumpPower = Settings.JumpPower
			end
		else
			local scaledHeight = math.max(7.2, Settings.JumpPower * 0.144)
			if hum.JumpHeight ~= scaledHeight then
				hum.JumpHeight = scaledHeight
			end
		end
	else
		if defaultUseJumpPower ~= nil and hum.UseJumpPower ~= defaultUseJumpPower then
			hum.UseJumpPower = defaultUseJumpPower
		end
		if hum.UseJumpPower and defaultJumpPower ~= nil and hum.JumpPower ~= defaultJumpPower then
			hum.JumpPower = defaultJumpPower
		elseif not hum.UseJumpPower and defaultJumpHeight ~= nil and hum.JumpHeight ~= defaultJumpHeight then
			hum.JumpHeight = defaultJumpHeight
		end
	end
end

LocalPlayer.CharacterAdded:Connect(function(newChar)
	defaultWalkSpeed = nil
	defaultJumpPower = nil
	defaultJumpHeight = nil
	defaultUseJumpPower = nil
	local hum = newChar:WaitForChild("Humanoid", 5)
	if hum then
		captureDefaultMovement(hum)
		updateMovement()
	end
end)

-- ===================== TEAM CHECK =====================
local function isTeammate(player)
	if not Settings.TeamCheck then
		return false
	end
	if not player or player == LocalPlayer then
		return true
	end

	if LocalPlayer.Team ~= nil or player.Team ~= nil then
		if LocalPlayer.Team ~= nil and player.Team ~= nil then
			return player.Team == LocalPlayer.Team
		end
		return false
	end

	if LocalPlayer.TeamColor ~= nil and player.TeamColor ~= nil then
		local myCol = LocalPlayer.TeamColor.Color
		local theirCol = player.TeamColor.Color
		if not NEUTRAL_COLORS[myCol] and not NEUTRAL_COLORS[theirCol] then
			return myCol == theirCol
		end
	end

	local myChar = LocalPlayer.Character
	local theirChar = player.Character
	if myChar and theirChar then
		local myTorso = myChar:FindFirstChild("Torso") or myChar:FindFirstChild("UpperTorso")
		local theirTorso = theirChar:FindFirstChild("Torso") or theirChar:FindFirstChild("UpperTorso")
		if myTorso and theirTorso and myTorso:IsA("BasePart") and theirTorso:IsA("BasePart") then
			if not NEUTRAL_COLORS[myTorso.Color] and not NEUTRAL_COLORS[theirTorso.Color] then
				return myTorso.Color == theirTorso.Color
			end
		end
	end

	return false
end

-- ===================== VISIBILITY CHECK =====================
local function isPartVisibleFromCamera(targetPart, targetChar)
	local cam = Workspace.CurrentCamera
	if not cam or not targetPart then
		return false
	end

	local origin = cam.CFrame.Position
	local direction = targetPart.Position - origin

	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	rayParams.FilterDescendantsInstances = {
		LocalPlayer.Character,
		targetChar,
	}

	local result = Workspace:Raycast(origin, direction, rayParams)
	return result == nil
end

local function isCharacterVisible(char)
	if not char then
		return false
	end
	local checkParts = {
		char:FindFirstChild("Head"),
		char:FindFirstChild("HumanoidRootPart"),
		char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"),
	}
	for _, part in ipairs(checkParts) do
		if part and part:IsA("BasePart") and isPartVisibleFromCamera(part, char) then
			return true
		end
	end
	return false
end

-- ===================== SNOW HELPER =====================
local rng = Random.new()

local function createSnowSystem(parentFrame, count, minY, speedMin, speedMax)
	local layer = Instance.new("Frame")
	layer.Name = "SnowflakesLayer"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundTransparency = 1
	layer.BorderSizePixel = 0
	layer.ZIndex = parentFrame.ZIndex + 1
	layer.Parent = parentFrame

	local flakes = {}
	for _ = 1, count do
		local flake = Instance.new("Frame")
		local sz = rng:NextInteger(3, 6)
		flake.Name = "Snowflake"
		flake.Size = UDim2.fromOffset(sz, sz)
		flake.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		flake.BackgroundTransparency = rng:NextNumber(0.2, 0.65)
		flake.BorderSizePixel = 0
		flake.ZIndex = layer.ZIndex
		flake.Parent = layer

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = flake

		local vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		local startX = rng:NextNumber(4, math.max(20, vp.X - 4))
		local startY = rng:NextNumber(minY, math.max(minY + 10, vp.Y - 4))
		flake.Position = UDim2.fromOffset(startX, startY)

		table.insert(flakes, {
			Frame = flake,
			X = startX,
			Y = startY,
			SpeedY = rng:NextNumber(speedMin, speedMax),
			DriftSpeed = rng:NextNumber(1.2, 3.2),
			DriftAmp = rng:NextNumber(6, 18),
			Phase = rng:NextNumber(0, math.pi * 2),
		})
	end

	local function step(dt, boundsW, boundsH)
		local t = os.clock()
		local maxW = math.max(24, boundsW - 4)
		local maxH = math.max(40, boundsH - 4)

		for _, s in ipairs(flakes) do
			s.Y += s.SpeedY * dt
			if s.Y > maxH then
				s.Y = minY
				s.X = rng:NextNumber(4, maxW)
			end
			local xOffset = math.sin(t * s.DriftSpeed + s.Phase) * s.DriftAmp
			local drawX = math.clamp(s.X + xOffset, 4, maxW)
			s.Frame.Position = UDim2.fromOffset(drawX, s.Y)
		end
	end

	return {
		Layer = layer,
		Step = step,
	}
end

-- ===================== GUI & FOV CIRCLE =====================
local function getGuiParent()
	local ok, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if ok and coreGui then
		local testOk = pcall(function()
			local f = Instance.new("Folder")
			f.Parent = coreGui
			f:Destroy()
		end)
		if testOk then
			return coreGui
		end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local guiParent = getGuiParent()

-- ===================== LOADING SCREEN (10s + SNOW) =====================
local LoaderGui = Instance.new("ScreenGui")
LoaderGui.Name = "VoidHubLoadingScreen"
LoaderGui.ResetOnSpawn = false
LoaderGui.IgnoreGuiInset = true
LoaderGui.DisplayOrder = 2000
LoaderGui.Parent = guiParent

local LoaderBg = Instance.new("Frame")
LoaderBg.Name = "LoaderBackground"
LoaderBg.Size = UDim2.fromScale(1, 1)
LoaderBg.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
LoaderBg.BackgroundTransparency = 0.45
LoaderBg.BorderSizePixel = 0
LoaderBg.ZIndex = 1
LoaderBg.Parent = LoaderGui

local loaderSnow = createSnowSystem(LoaderBg, 48, 0, 32, 78)

local LoaderTitle = Instance.new("TextLabel")
LoaderTitle.Name = "LoaderTitle"
LoaderTitle.AnchorPoint = Vector2.new(0.5, 0.5)
LoaderTitle.Position = UDim2.fromScale(0.5, 0.45)
LoaderTitle.Size = UDim2.fromOffset(420, 42)
LoaderTitle.BackgroundTransparency = 1
LoaderTitle.Font = Enum.Font.GothamBold
LoaderTitle.TextSize = 24
LoaderTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
LoaderTitle.Text = "void hub | 1 game support"
LoaderTitle.ZIndex = 3
LoaderTitle.Parent = LoaderBg

local BarContainer = Instance.new("Frame")
BarContainer.Name = "BarContainer"
BarContainer.AnchorPoint = Vector2.new(0.5, 0.5)
BarContainer.Position = UDim2.fromScale(0.5, 0.55)
BarContainer.Size = UDim2.fromOffset(340, 34)
BarContainer.BackgroundTransparency = 1
BarContainer.BorderSizePixel = 0
BarContainer.ZIndex = 3
BarContainer.Parent = LoaderBg

local PercentLabel = Instance.new("TextLabel")
PercentLabel.Name = "PercentLabel"
PercentLabel.AnchorPoint = Vector2.new(1, 0)
PercentLabel.Position = UDim2.new(1, 0, 0, 0)
PercentLabel.Size = UDim2.fromOffset(120, 18)
PercentLabel.BackgroundTransparency = 1
PercentLabel.Font = Enum.Font.GothamBold
PercentLabel.TextSize = 13
PercentLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
PercentLabel.TextXAlignment = Enum.TextXAlignment.Right
PercentLabel.Text = "0%/100%"
PercentLabel.ZIndex = 4
PercentLabel.Parent = BarContainer

local BarTrack = Instance.new("Frame")
BarTrack.Name = "BarTrack"
BarTrack.Position = UDim2.new(0, 0, 0, 20)
BarTrack.Size = UDim2.new(1, 0, 0, 12)
BarTrack.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
BarTrack.BorderSizePixel = 0
BarTrack.ZIndex = 3
BarTrack.Parent = BarContainer

local BarTrackCorner = Instance.new("UICorner")
BarTrackCorner.CornerRadius = UDim.new(1, 0)
BarTrackCorner.Parent = BarTrack

local BarFill = Instance.new("Frame")
BarFill.Name = "BarFill"
BarFill.Size = UDim2.fromScale(0, 1)
BarFill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
BarFill.BorderSizePixel = 0
BarFill.ZIndex = 4
BarFill.Parent = BarTrack

local BarFillCorner = Instance.new("UICorner")
BarFillCorner.CornerRadius = UDim.new(1, 0)
BarFillCorner.Parent = BarFill

do
	local duration = 10
	local startTime = os.clock()
	local lastClock = startTime
	while true do
		local now = os.clock()
		local dt = math.clamp(now - lastClock, 0, 0.1)
		lastClock = now

		local vp = LoaderBg.AbsoluteSize
		if vp.X <= 0 or vp.Y <= 0 then
			vp = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
		end
		loaderSnow.Step(dt, vp.X, vp.Y)

		local elapsed = now - startTime
		local alpha = math.clamp(elapsed / duration, 0, 1)
		local pct = math.floor(alpha * 100 + 0.5)
		BarFill.Size = UDim2.fromScale(alpha, 1)
		PercentLabel.Text = string.format("%d%%/100%%", pct)
		if alpha >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	task.wait(0.15)
	LoaderGui:Destroy()
end

-- ===================== OVERLAY & MENU GUI =====================
local OverlayGui = Instance.new("ScreenGui")
OverlayGui.Name = "VoidHubPistolDuelsOverlayGui"
OverlayGui.ResetOnSpawn = false
OverlayGui.IgnoreGuiInset = true
OverlayGui.DisplayOrder = 998
OverlayGui.Parent = guiParent

local ESPFolder = Instance.new("Frame")
ESPFolder.Name = "ESPVisuals"
ESPFolder.Size = UDim2.fromScale(1, 1)
ESPFolder.BackgroundTransparency = 1
ESPFolder.BorderSizePixel = 0
ESPFolder.ZIndex = 2
ESPFolder.Parent = OverlayGui

local FOVGuiCircle = Instance.new("Frame")
FOVGuiCircle.Name = "FOVCircleUI"
FOVGuiCircle.AnchorPoint = Vector2.new(0.5, 0.5)
FOVGuiCircle.BackgroundTransparency = 1
FOVGuiCircle.BorderSizePixel = 0
FOVGuiCircle.ZIndex = 3
FOVGuiCircle.Parent = OverlayGui

local FOVStroke = Instance.new("UIStroke")
FOVStroke.Color = Settings.FOVColor
FOVStroke.Thickness = 2
FOVStroke.Transparency = 0
FOVStroke.Parent = FOVGuiCircle

local FOVUICorner = Instance.new("UICorner")
FOVUICorner.CornerRadius = UDim.new(1, 0)
FOVUICorner.Parent = FOVGuiCircle

local MenuGui = Instance.new("ScreenGui")
MenuGui.Name = "VoidHubPistolDuelsMenuGui"
MenuGui.ResetOnSpawn = false
MenuGui.IgnoreGuiInset = false
MenuGui.DisplayOrder = 1000
MenuGui.Parent = guiParent

local function getScreenCenter()
	local cam = Workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return Vector2.new(vp.X * 0.5, vp.Y * 0.5)
end

local function updateFOVVisual(centerPos, visible)
	local show = visible and Settings.ShowFOV
	FOVGuiCircle.Visible = show
	FOVStroke.Color = Settings.FOVColor
	if show then
		local diameter = math.max(10, Settings.AimbotFOV * 2)
		FOVGuiCircle.Size = UDim2.fromOffset(diameter, diameter)
		FOVGuiCircle.Position = UDim2.fromOffset(centerPos.X, centerPos.Y)
	end
end

-- ===================== ESP =====================
local Highlights = {}
local CharacterConns = {}
local PlayerVisuals = {}

local function createVisualEntry()
	local box = Instance.new("Frame")
	box.Name = "ESPBox"
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Visible = false
	box.ZIndex = 2
	box.Parent = ESPFolder

	local boxStroke = Instance.new("UIStroke")
	boxStroke.Color = Settings.HiddenColor
	boxStroke.Thickness = 1.6
	boxStroke.Transparency = 0
	boxStroke.Parent = box

	local infoLabel = Instance.new("TextLabel")
	infoLabel.Name = "ESPInfo"
	infoLabel.AnchorPoint = Vector2.new(0.5, 1)
	infoLabel.BackgroundTransparency = 1
	infoLabel.BorderSizePixel = 0
	infoLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	infoLabel.TextStrokeTransparency = 0.25
	infoLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	infoLabel.Font = Enum.Font.GothamBold
	infoLabel.TextSize = 12
	infoLabel.TextWrapped = true
	infoLabel.Visible = false
	infoLabel.ZIndex = 3
	infoLabel.Parent = ESPFolder

	local tracer = Instance.new("Frame")
	tracer.Name = "ESPTracer"
	tracer.AnchorPoint = Vector2.new(0.5, 0.5)
	tracer.BorderSizePixel = 0
	tracer.BackgroundColor3 = Settings.HiddenColor
	tracer.Visible = false
	tracer.ZIndex = 2
	tracer.Parent = ESPFolder

	return {
		Box = box,
		BoxStroke = boxStroke,
		Info = infoLabel,
		Tracer = tracer,
	}
end

local function hideVisualEntry(entry)
	if not entry then return end
	entry.Box.Visible = false
	entry.Info.Visible = false
	entry.Tracer.Visible = false
end

local function destroyVisualEntry(player)
	local entry = PlayerVisuals[player]
	if entry then
		if entry.Box then entry.Box:Destroy() end
		if entry.Info then entry.Info:Destroy() end
		if entry.Tracer then entry.Tracer:Destroy() end
		PlayerVisuals[player] = nil
	end
end

local function removePlayerESP(player)
	if Highlights[player] then
		Highlights[player]:Destroy()
		Highlights[player] = nil
	end
	hideVisualEntry(PlayerVisuals[player])
end

local function clearAllESP()
	for player in pairs(Highlights) do
		removePlayerESP(player)
	end
	for _, entry in pairs(PlayerVisuals) do
		hideVisualEntry(entry)
	end
end

local function attachHighlight(player, char, color)
	if not Settings.ESPEnabled or not char or player == LocalPlayer or isTeammate(player) then
		if Highlights[player] then
			Highlights[player]:Destroy()
			Highlights[player] = nil
		end
		return
	end

	local hl = Highlights[player]
	if not hl or not hl.Parent then
		hl = Instance.new("Highlight")
		hl.Name = "VoidHubESP"
		hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		hl.FillTransparency = 0.65
		Highlights[player] = hl
	end

	hl.FillColor = color
	hl.OutlineTransparency = 1
	if hl.Adornee ~= char then
		hl.Adornee = char
	end
	if hl.Parent ~= char then
		hl.Parent = char
	end
end

local function watchPlayer(player)
	if player == LocalPlayer then return end
	if CharacterConns[player] then
		CharacterConns[player]:Disconnect()
		CharacterConns[player] = nil
	end

	if not PlayerVisuals[player] then
		PlayerVisuals[player] = createVisualEntry()
	end

	if player.Character then
		attachHighlight(player, player.Character, Settings.HiddenColor)
	end

	CharacterConns[player] = player.CharacterAdded:Connect(function(newChar)
		if Highlights[player] then
			Highlights[player]:Destroy()
			Highlights[player] = nil
		end
		local hum = newChar:WaitForChild("Humanoid", 5)
		if hum and Settings.ESPEnabled then
			attachHighlight(player, newChar, Settings.HiddenColor)
		end
	end)
end

local function getDistanceStuds(targetPart, cam)
	if not targetPart then return nil end
	local myChar = LocalPlayer.Character
	local myRoot = myChar and (myChar:FindFirstChild("HumanoidRootPart") or myChar:FindFirstChild("Head"))
	if myRoot and myRoot:IsA("BasePart") then
		return (targetPart.Position - myRoot.Position).Magnitude
	end
	if cam then
		return (targetPart.Position - cam.CFrame.Position).Magnitude
	end
	return nil
end

local function getCharacterBounds(char, cam)
	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
	if not root or not root:IsA("BasePart") then
		return nil
	end

	local rootPos, onScreen = cam:WorldToViewportPoint(root.Position)
	if not onScreen or rootPos.Z <= 0 then
		return nil
	end

	local head = char:FindFirstChild("Head")
	local topWorld = head and head:IsA("BasePart")
		and (head.Position + Vector3.new(0, head.Size.Y * 0.5 + 0.35, 0))
		or (root.Position + Vector3.new(0, 2.7, 0))
	local bottomWorld = root.Position - Vector3.new(0, 3.0, 0)

	local topScreen = cam:WorldToViewportPoint(topWorld)
	local bottomScreen = cam:WorldToViewportPoint(bottomWorld)

	local topY = math.min(topScreen.Y, bottomScreen.Y)
	local bottomY = math.max(topScreen.Y, bottomScreen.Y)
	local height = math.max(18, bottomY - topY)
	local width = math.max(12, height * 0.56)
	local centerX = rootPos.X
	local centerY = (topY + bottomY) * 0.5

	return centerX, centerY, width, height, topY, root
end

local function positionLineBetween(frame, startPos, endPos, thickness)
	local delta = endPos - startPos
	local length = delta.Magnitude
	if length < 1 then
		frame.Visible = false
		return
	end
	local mid = (startPos + endPos) * 0.5
	local angleDeg = math.deg(math.atan2(delta.Y, delta.X))
	frame.Size = UDim2.fromOffset(length, thickness)
	frame.Position = UDim2.fromOffset(mid.X, mid.Y)
	frame.Rotation = angleDeg
	frame.Visible = true
end

local function updateESP()
	if not Settings.ESPEnabled then
		clearAllESP()
		return
	end

	local cam = Workspace.CurrentCamera
	if not cam then return end

	local screenCenter = getScreenCenter()

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			if not PlayerVisuals[player] then
				PlayerVisuals[player] = createVi
