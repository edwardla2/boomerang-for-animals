--!strict
-- Throw mode on the client (GDD §1c).
--   Free:     walking around. Standing on your throwing spot shows a big THROW
--             button (and its key on PC). Pressing it asks the server to enter.
--   Entering: the server said yes ("InThrowMode" attribute). The camera swoops
--             to an over-the-shoulder view and "THROW AN ANIMAL!" slams in.
--   Ready:    locked on the spot, camera over the shoulder; aiming is allowed.
--             A red LEAVE button (and its key) leaves.
--   Leaving:  quick reverse swoop back to the normal camera, then Free.
-- The server owns the lock (walk speed, jump); this side drives the camera,
-- hides the movement controls and shows the buttons.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)
local Types = require(ReplicatedStorage.Shared.Types)
local CatchFX = require(script.Parent.CatchFX)

type Mode = "Free" | "Entering" | "Ready" | "Leaving"

type Ui = {
	Gui: ScreenGui,
	ThrowButton: TextButton,
	ThrowScale: UIScale,
	LeaveButton: TextButton,
	Banner: TextLabel,
	BannerScale: UIScale,
	BannerStroke: UIStroke,
}

local ThrowModeController = {}

local ATTRIBUTE = "InThrowMode"

local localPlayer = Players.LocalPlayer
local mode: Mode = "Free"
local modeStart = 0 -- os.clock() when the current mode began
local swoopFrom = CFrame.identity
local swoopTo = CFrame.identity
local bannerStart: number? = nil
local requestPending = false
local savedFieldOfView = 70
local remote: RemoteEvent
local ui: Ui

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function easeInOutCubic(k: number): number
	k = math.clamp(k, 0, 1)
	return if k < 0.5 then 4 * k * k * k else 1 - (-2 * k + 2) ^ 3 / 2
end

-- Overshoot ease for the banner slam.
local function easeOutBack(k: number): number
	k = math.clamp(k, 0, 1)
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
end

local function plotIndex(): number?
	local index = localPlayer:GetAttribute("PlotIndex")
	return if typeof(index) == "number" then index else nil
end

local function rootPart(): BasePart?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The chosen throw-mode framing (Config.ThrowMode.Framing).
function ThrowModeController.framing(): Types.Framing
	local tm = Config.ThrowMode
	return tm.Framings[tm.Framing] or tm.Framings.C
end

-- Throw-mode camera for this plot's spot (optionally for a given framing).
function ThrowModeController.shoulderCFrame(index: number, framing: Types.Framing?): CFrame
	local f = framing or ThrowModeController.framing()
	local spot = Layout.throwSpot(index)
	-- Spot frame: +X local is the character's right, +Z local is behind it.
	local eye = spot:PointToWorldSpace(Vector3.new(f.Right, f.Up, f.Back))
	local target = spot:PointToWorldSpace(Vector3.new(f.LookRight, 0, -f.LookAhead))
		- Vector3.new(0, spot.Y - Config.World.GroundY, 0)
	return CFrame.lookAt(eye, target)
end

-- Normal camera after leaving: behind the character, looking out over the field.
local function normalCFrame(root: BasePart): CFrame
	local c = Config.Camera
	local eye = root.Position + Vector3.new(0, c.SpawnHeight, -c.SpawnBackDistance)
	return CFrame.lookAt(eye, root.Position + Vector3.new(0, 0, c.SpawnLookAhead))
end

-- True once the entry cinematic is over and the player may aim and throw.
function ThrowModeController.canAim(): boolean
	return mode == "Ready"
end

function ThrowModeController.isActive(): boolean
	return mode ~= "Free"
end

local function setMovementControls(enabled: boolean)
	local playerScripts = localPlayer:FindFirstChildOfClass("PlayerScripts")
	local playerModule = playerScripts and playerScripts:FindFirstChild("PlayerModule")
	if playerModule then
		local ok, controls = pcall(function()
			return (require(playerModule :: ModuleScript) :: any):GetControls()
		end)
		if ok and controls then
			if enabled then
				controls:Enable()
			else
				controls:Disable()
			end
		end
	end
	GuiService.TouchControlsEnabled = enabled
end

local function setMode(newMode: Mode)
	mode = newMode
	modeStart = os.clock()
end

local function beginEnter()
	local camera = Workspace.CurrentCamera
	local index = plotIndex()
	if not camera or not index then
		return
	end
	setMode("Entering")
	swoopFrom = camera.CFrame
	swoopTo = ThrowModeController.shoulderCFrame(index)
	savedFieldOfView = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	setMovementControls(false)
	bannerStart = nil
	ui.ThrowButton.Visible = false
end

local function finishLeave()
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		camera.FieldOfView = savedFieldOfView
		local root = rootPart()
		if root then
			camera.CFrame = normalCFrame(root)
		end
	end
	setMovementControls(true)
	ui.LeaveButton.Visible = false
	setMode("Free")
end

local function beginLeave()
	if mode ~= "Ready" and mode ~= "Entering" then
		return
	end
	local camera = Workspace.CurrentCamera
	local root = rootPart()
	ui.LeaveButton.Visible = false
	ui.Banner.Visible = false
	if localPlayer:GetAttribute(ATTRIBUTE) == true then
		remote:FireServer(false)
	end
	if not camera or not root then
		finishLeave()
		return
	end
	swoopFrom = camera.CFrame
	swoopTo = normalCFrame(root)
	setMode("Leaving")
end

local function requestEnter()
	if mode ~= "Free" or requestPending then
		return
	end
	requestPending = true
	remote:FireServer(true)
	-- If the server says no (e.g. we stepped off), allow another try shortly.
	task.delay(1, function()
		requestPending = false
	end)
end

-- Hard reset (character removed): no cinematic.
local function reset()
	if mode ~= "Free" then
		finishLeave()
	end
	ui.ThrowButton.Visible = false
	ui.Banner.Visible = false
end

---------------------------------------------------------------------------
-- UI
---------------------------------------------------------------------------
-- Red primary pill button with a small blue key pill on its top-right corner
-- (keyboard players only).
local function bigButton(name: string, text: string, size: UDim2, key: Enum.KeyCode): TextButton
	local tm = Config.ThrowMode
	local button = UIStyle.button("Primary", text, size).Button
	button.Name = name
	button.Visible = false

	if UserInputService.KeyboardEnabled then
		local hint = UIStyle.pill("Secondary", key.Name, tm.KeyHintSize).Root
		hint.Name = "KeyHint"
		hint.AnchorPoint = Vector2.new(0.5, 0.5)
		hint.Position = UDim2.new(1, -10, 0, 4)
		hint.ZIndex = 4 -- above the big button's lip and face (siblings in Content)
		hint.Parent = button:FindFirstChild("Content")
	end
	return button
end

local function buildUi(): Ui
	local tm = Config.ThrowMode
	local gui = Instance.new("ScreenGui")
	gui.Name = "ThrowMode"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5

	local throwButton = bigButton("ThrowButton", tm.ThrowButtonText, tm.ThrowButtonSize, tm.EnterKey)
	throwButton.AnchorPoint = Vector2.new(0.5, 1)
	throwButton.Position = UDim2.fromScale(0.5, 1 - tm.ThrowButtonBottom)
	throwButton.Parent = gui
	local throwScale = Instance.new("UIScale")
	throwScale.Parent = throwButton

	local leaveButton = bigButton("LeaveButton", tm.LeaveButtonText, tm.LeaveButtonSize, tm.LeaveKey)
	leaveButton.AnchorPoint = Vector2.new(1, 1)
	leaveButton.Parent = gui
	local leaveScale = Instance.new("UIScale")
	leaveScale.Parent = leaveButton
	-- Small screens: LEAVE (and THROW, via screenScale in its pulse) shrink with the HUD.
	UIStyle.onScreenScale(function(k)
		leaveScale.Scale = k
		leaveButton.Position = UDim2.new(1, -tm.LeaveButtonMargin * k, 1, -tm.LeaveButtonMargin * k)
	end)

	-- Big white text with a heavy black outline, straight, centred at the top.
	local banner = UIStyle.label(tm.BannerText)
	banner.Name = "Banner"
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, tm.BannerTopScale)
	banner.Size = tm.BannerSize
	banner.Visible = false
	banner.Parent = gui
	local bannerStroke = banner:FindFirstChild("TextOutline") :: UIStroke
	local bannerScale = Instance.new("UIScale")
	bannerScale.Parent = banner

	throwButton.Activated:Connect(requestEnter)
	leaveButton.Activated:Connect(beginLeave)

	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	return {
		Gui = gui,
		ThrowButton = throwButton,
		ThrowScale = throwScale,
		LeaveButton = leaveButton,
		Banner = banner,
		BannerScale = bannerScale,
		BannerStroke = bannerStroke,
	}
end

local function updateBanner(now: number)
	local start = bannerStart
	if not start then
		return
	end
	local feel = Config.Feel
	local t = now - start
	local banner = ui.Banner
	if t < 0 then
		banner.Visible = false
		return
	end
	local fadeAt = feel.BannerSlamSeconds + feel.BannerHoldSeconds
	if t >= fadeAt + feel.BannerFadeSeconds then
		banner.Visible = false
		bannerStart = nil
		return
	end
	banner.Visible = true
	local k = t / feel.BannerSlamSeconds
	ui.BannerScale.Scale = feel.BannerStartScale + (1 - feel.BannerStartScale) * easeOutBack(k)
	local fade = if t > fadeAt then (t - fadeAt) / feel.BannerFadeSeconds else 0
	banner.TextTransparency = fade
	ui.BannerStroke.Transparency = fade
end

local spotLabels: { [number]: BillboardGui } = {}

local function spotLabel(index: number): BillboardGui?
	local cached = spotLabels[index]
	if cached and cached.Parent then
		return cached
	end
	local world = Workspace:FindFirstChild("World")
	local plot = world and world:FindFirstChild("Plots") and (world :: any).Plots:FindFirstChild("Plot" .. index)
	local anchor = plot and plot:FindFirstChild("SpotLabelAnchor")
	local label = anchor and anchor:FindFirstChild("SpotLabel")
	if label and label:IsA("BillboardGui") then
		spotLabels[index] = label
		return label
	end
	return nil
end

---------------------------------------------------------------------------
-- Per frame
---------------------------------------------------------------------------
local function update()
	local now = os.clock()
	local feel = Config.Feel
	local tm = Config.ThrowMode
	local camera = Workspace.CurrentCamera
	local index = plotIndex()

	local onSpot = false
	if mode == "Free" then
		local root = rootPart()
		onSpot = root ~= nil and index ~= nil and Layout.isOnThrowSpot(index, root.Position, 0)
		ui.ThrowButton.Visible = onSpot
		if onSpot then
			ui.ThrowScale.Scale = UIStyle.screenScale()
				* (1 + (tm.PulseScale - 1) * (0.5 + 0.5 * math.sin(now * tm.PulseSpeed)))
		end
	elseif mode == "Entering" then
		local k = (now - modeStart) / feel.EnterSwoopSeconds
		if not bannerStart and now - modeStart >= feel.BannerAtSeconds then
			bannerStart = now
			CatchFX.shake(feel.BannerShakeMagnitude, feel.BannerShakeSeconds)
		end
		if camera then
			local e = easeInOutCubic(k)
			camera.CFrame = swoopFrom:Lerp(swoopTo, e) + Vector3.new(0, feel.EnterSwoopArc * math.sin(math.pi * e), 0)
			camera.FieldOfView = savedFieldOfView + (ThrowModeController.framing().FieldOfView - savedFieldOfView) * e
		end
		if k >= 1 then
			setMode("Ready")
			ui.LeaveButton.Visible = true
		end
	elseif mode == "Ready" then
		if camera and index then
			camera.CFrame = ThrowModeController.shoulderCFrame(index)
		end
	elseif mode == "Leaving" then
		local k = (now - modeStart) / feel.LeaveSwoopSeconds
		if camera then
			local e = smooth(k)
			camera.CFrame = swoopFrom:Lerp(swoopTo, e)
			local fov = ThrowModeController.framing().FieldOfView
			camera.FieldOfView = fov + (savedFieldOfView - fov) * e
		end
		if k >= 1 then
			finishLeave()
		end
	end
	updateBanner(now)
	-- Our own floating THROW label is in the way once we're on the spot.
	local label = if index then spotLabel(index) else nil
	if label then
		label.Enabled = mode == "Free" and not onSpot
	end
end

function ThrowModeController.start()
	remote = Remotes.event("ThrowMode")
	ui = buildUi()

	localPlayer:GetAttributeChangedSignal(ATTRIBUTE):Connect(function()
		local inMode = localPlayer:GetAttribute(ATTRIBUTE) == true
		requestPending = false
		if inMode and mode == "Free" then
			beginEnter()
		elseif not inMode and (mode == "Entering" or mode == "Ready") then
			beginLeave() -- server ended it (e.g. reset): swoop back out
		end
	end)

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		local tm = Config.ThrowMode
		if input.KeyCode == tm.EnterKey and ui.ThrowButton.Visible then
			requestEnter()
		elseif input.KeyCode == tm.LeaveKey and mode == "Ready" then
			beginLeave()
		end
	end)

	localPlayer.CharacterRemoving:Connect(reset)

	-- Camera writes run at camera priority: after CatchFX restores its offset
	-- and before CatchFX applies the next one.
	RunService:BindToRenderStep("ThrowModeCamera", Enum.RenderPriority.Camera.Value, update)
end

return ThrowModeController
