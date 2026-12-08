--!strict
-- The thrower's catch reveal (GDD §5, Snipe frames 09–20):
--   flight: chase camera on the slowed boomerang, dim + white vortex, 5 golden
--           dice tumble in and multiply into "Luck xN", rainbow total slam,
--           zone pills as it crosses bands;
--   egg:    voxel egg with rays at the hit spot, "[1 in N]" climbing through
--           size words and the mutation, camera punch per step;
--   hatch:  shards burst, the animal appears; card types the name, rarity,
--           mutation, +$X/s, size word, confetti, TAP TO CONTINUE;
--   return: RevealDone to the server, camera swoops back over the shoulder.
-- A tap skips ahead one step. Everything here is local to the thrower.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local Layout = require(ReplicatedStorage.Shared.Layout)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)
local AnimalCatalog = require(ReplicatedStorage.Shared.AnimalCatalog)
local AnimalLook = require(ReplicatedStorage.Shared.AnimalLook)
local CatchMath = require(ReplicatedStorage.Shared.CatchMath)
local ThrowModeController = require(script.Parent.ThrowModeController)

type Phase = "Idle" | "Flight" | "Egg" | "Card" | "Return"

local RevealController = {}

local R = Config.Reveal
local localPlayer = Players.LocalPlayer

local phase: Phase = "Idle"
local result: Types.ThrowResult? = nil
local roll: Types.CatchRoll? = nil
local def: Types.AnimalDef? = nil
local boomerang: Model? = nil
local frozenAnimal: Model? = nil
local hitPoint: Vector3 = Vector3.zero
local phaseStart = 0
local lastCamera: CFrame? = nil
local savedFov = 70

local gui: ScreenGui
local dim: Frame
local luckLabel: TextLabel
local luckGradient: UIGradient
local totalLabel: TextLabel
local diceRow: { ViewportFrame } = {}
local pill: TextLabel
local cardFrame: Frame
local world: Folder
local vortex: { Attachment } = {}
local vortexCarrier: Part? = nil

-- Egg state
local egg: Model? = nil
local eggRays: BillboardGui? = nil
local oddsLabel: TextLabel? = nil
local sizeLabel: TextLabel? = nil
local stepIndex = 0
local stepStart = 0
local punchStart = -math.huge
local lastZone = 0
local typedStart = 0
local nameLabel: TextLabel? = nil
local confetti: { { Frame: Frame, V: Vector2, Spin: number } } = {}

local function smooth(k: number): number
	k = math.clamp(k, 0, 1)
	return k * k * (3 - 2 * k)
end

local function k(): number
	return UIStyle.screenScale()
end

local function shortSide(): number
	local cam = Workspace.CurrentCamera
	return if cam then math.min(cam.ViewportSize.X, cam.ViewportSize.Y) else 400
end

local function rainbow(): ColorSequence
	local keys = {}
	for i = 0, 6 do
		table.insert(keys, ColorSequenceKeypoint.new(i / 6, Color3.fromHSV(i / 6 * 0.85, 0.8, 1)))
	end
	return ColorSequence.new(keys)
end

---------------------------------------------------------------------------
-- Dice (voxel d6 in ViewportFrames)
---------------------------------------------------------------------------
local PIPS: { [number]: { Vector2 } } = {
	[1] = { Vector2.new(0, 0) },
	[2] = { Vector2.new(-1, -1), Vector2.new(1, 1) },
	[3] = { Vector2.new(-1, -1), Vector2.new(0, 0), Vector2.new(1, 1) },
	[4] = { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) },
	[5] = { Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(0, 0), Vector2.new(-1, 1), Vector2.new(1, 1) },
	[6] = { Vector2.new(-1, -1), Vector2.new(-1, 0), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(1, 0), Vector2.new(1, 1) },
}
-- Face normal for each value; FACE_TURN brings that face round to +Z (toward the camera).
local FACES: { [number]: Vector3 } = {
	[1] = Vector3.zAxis, [2] = Vector3.xAxis, [3] = Vector3.yAxis,
	[4] = -Vector3.yAxis, [5] = -Vector3.xAxis, [6] = -Vector3.zAxis,
}
local FACE_TURN: { [number]: CFrame } = {
	[1] = CFrame.identity,
	[2] = CFrame.Angles(0, -math.pi / 2, 0),
	[3] = CFrame.Angles(math.pi / 2, 0, 0),
	[4] = CFrame.Angles(-math.pi / 2, 0, 0),
	[5] = CFrame.Angles(0, math.pi / 2, 0),
	[6] = CFrame.Angles(0, math.pi, 0),
}

local function buildDie(): Model
	local model = Instance.new("Model")
	local body = Instance.new("Part")
	body.Size = Vector3.one * 2
	body.Color = R.DiceColor
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.Parent = model
	model.PrimaryPart = body
	-- Darker bevel blocks on the edges for a chunky voxel look.
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		local edge = Instance.new("Part")
		edge.Size = Vector3.one * 2.08 - axis * 0.5
		edge.Color = R.DiceDarkColor
		edge.Anchored = true
		edge.Transparency = 0
		edge.Parent = model
		edge.Size = (Vector3.one * 1.9) + axis * 0.18
	end
	for value, normal in FACES do
		local right = if math.abs(normal.Y) > 0.5 then Vector3.xAxis else normal:Cross(Vector3.yAxis).Unit
		local up = right:Cross(normal).Unit
		for _, p in PIPS[value] do
			local pip = Instance.new("Part")
			pip.Size = Vector3.one * 0.36
			pip.Color = R.PipColor
			pip.Anchored = true
			pip.CFrame = CFrame.new(normal * 1.02 + right * p.X * 0.55 + up * p.Y * 0.55)
			pip.Parent = model
		end
	end
	return model
end

local function newDiceViewport(index: number, count: number): ViewportFrame
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Die" .. index
	vp.BackgroundTransparency = 1
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Ambient = Color3.fromRGB(200, 200, 200)
	vp.LightColor = Color3.new(1, 1, 1)
	vp.LightDirection = Vector3.new(-0.4, -1, -0.6)
	vp.ZIndex = 5
	local cam = Instance.new("Camera")
	cam.FieldOfView = 30
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, 8), Vector3.zero)
	cam.Parent = vp
	vp.CurrentCamera = cam
	local die = buildDie()
	die.Parent = vp
	vp.Visible = false
	vp.Parent = gui
	local _ = count
	return vp
end

local function layoutDice()
	local side = shortSide() * R.DiceSize
	local gap = shortSide() * R.DiceGap
	local n = Config.Luck.DiceCount
	local cam = Workspace.CurrentCamera
	local width = cam and cam.ViewportSize.X or 800
	local height = cam and cam.ViewportSize.Y or 400
	for i, vp in diceRow do
		local x = width / 2 + (i - (n + 1) / 2) * (side + gap)
		vp.Size = UDim2.fromOffset(side, side)
		vp.Position = UDim2.fromOffset(x, height * R.DiceRowY)
	end
end

local function setDie(vp: ViewportFrame, cframe: CFrame)
	local die = vp:FindFirstChildWhichIsA("Model")
	if die then
		die:PivotTo(cframe)
	end
end

---------------------------------------------------------------------------
-- GUI
---------------------------------------------------------------------------
local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "CatchReveal"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Enabled = false

	dim = Instance.new("Frame")
	dim.Size = UDim2.fromScale(1, 1)
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = 1
	dim.BorderSizePixel = 0
	dim.Parent = gui

	luckLabel = UIStyle.label("🍀 Luck x1 🍀", { Color = Color3.new(1, 1, 1) })
	luckLabel.AnchorPoint = Vector2.new(0.5, 0)
	luckLabel.Position = UDim2.fromScale(0.5, R.LuckTopScale)
	luckLabel.ZIndex = 6
	luckLabel.Parent = gui
	luckGradient = Instance.new("UIGradient")
	luckGradient.Color = ColorSequence.new(R.LuckColor)
	luckGradient.Parent = luckLabel

	totalLabel = UIStyle.label("x1", { Color = Color3.new(1, 1, 1) })
	totalLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	totalLabel.Position = UDim2.fromScale(0.5, 0.36)
	totalLabel.Visible = false
	totalLabel.ZIndex = 7
	totalLabel.Parent = gui
	local tg = Instance.new("UIGradient")
	tg.Color = rainbow()
	tg.Parent = totalLabel
	local ts = Instance.new("UIScale")
	ts.Parent = totalLabel

	for i = 1, Config.Luck.DiceCount do
		diceRow[i] = newDiceViewport(i, Config.Luck.DiceCount)
	end

	pill = UIStyle.label("", { Color = Color3.new(1, 1, 1) })
	pill.AnchorPoint = Vector2.new(0.5, 0)
	pill.Position = UDim2.fromScale(0.5, R.LuckTopScale + 0.13)
	pill.BackgroundColor3 = Color3.new(0, 0, 0)
	pill.BackgroundTransparency = 1
	pill.TextTransparency = 1
	pill.ZIndex = 6
	pill.Parent = gui
	local pc = Instance.new("UICorner")
	pc.CornerRadius = UDim.new(0.5, 0)
	pc.Parent = pill

	cardFrame = Instance.new("Frame")
	cardFrame.Size = UDim2.fromScale(1, 1)
	cardFrame.BackgroundTransparency = 1
	cardFrame.Visible = false
	cardFrame.ZIndex = 8
	cardFrame.Parent = gui

	UIStyle.onScreenScale(function(s)
		luckLabel.Size = UDim2.fromOffset(R.LuckTextHeight * 9 * s, R.LuckTextHeight * s)
		totalLabel.Size = UDim2.fromOffset(R.TotalTextHeight * 4 * s, R.TotalTextHeight * s)
		pill.Size = UDim2.fromOffset(R.ZonePillSize.X * s, R.ZonePillSize.Y * s)
		layoutDice()
	end)

	world = Instance.new("Folder")
	world.Name = "CatchReveal"
	world.Parent = Workspace
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
end

local function setLuckText(value: number, final: boolean)
	luckLabel.Text = "🍀 Luck x" .. CatchMath.commas(value) .. " 🍀"
	luckGradient.Color = if final then rainbow() else ColorSequence.new(R.LuckColor)
end

local function flyPopup(text: string, from: UDim2)
	local label = UIStyle.label(text, { Color = R.LuckColor })
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(110 * k(), 56 * k())
	label.Position = from
	label.ZIndex = 9
	label.Parent = gui
	local info = TweenInfo.new(R.MultiplierFlySeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	TweenService:Create(label, info, { Position = luckLabel.Position + UDim2.fromOffset(0, luckLabel.AbsoluteSize.Y / 2) }):Play()
	task.delay(R.MultiplierFlySeconds, function()
		label:Destroy()
	end)
end

local function showPill(text: string, color: Color3)
	pill.Text = text
	pill.TextColor3 = color
	pill.BackgroundTransparency = 0.45
	pill.TextTransparency = 0
	local info = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, R.ZonePillSeconds)
	TweenService:Create(pill, info, { BackgroundTransparency = 1, TextTransparency = 1 }):Play()
end

---------------------------------------------------------------------------
-- Vortex: white spiral trails round the slowed boomerang
---------------------------------------------------------------------------
local function buildVortex()
	local carrier = Instance.new("Part")
	carrier.Anchored = true
	carrier.CanCollide = false
	carrier.CanQuery = false
	carrier.Transparency = 1
	carrier.Size = Vector3.one * 0.2
	carrier.Parent = world
	vortexCarrier = carrier
	vortex = {}
	for i = 1, R.VortexTrails do
		local a0 = Instance.new("Attachment")
		local a1 = Instance.new("Attachment")
		a0.Parent = carrier
		a1.Parent = carrier
		local trail = Instance.new("Trail")
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Lifetime = 0.45
		trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
		trail.Transparency = NumberSequence.new(R.VortexTransparency, 1)
		trail.LightEmission = 1
		trail.FaceCamera = true
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Parent = carrier
		vortex[i * 2 - 1] = a0
		vortex[i * 2] = a1
	end
end

local function updateVortex(pos: Vector3, forward: Vector3, now: number)
	local carrier = vortexCarrier
	if not carrier then
		return
	end
	carrier.CFrame = CFrame.lookAt(pos, pos + forward)
	for i = 1, R.VortexTrails do
		local angle = now * R.VortexSpin + i / R.VortexTrails * math.pi * 2
		local offset = Vector3.new(math.cos(angle), math.sin(angle), 0) * R.VortexRadius
		vortex[i * 2 - 1].Position = offset * 0.92
		vortex[i * 2].Position = offset * 1.08
	end
end

---------------------------------------------------------------------------
-- Egg
---------------------------------------------------------------------------
local function eggColors(): (Color3, Color3)
	local zone = def and Config.Zones[def.Zone]
	if zone then
		return zone.Palette.TileA, zone.Palette.TileB
	end
	return Color3.fromRGB(120, 200, 255), Color3.fromRGB(240, 230, 200)
end

local function buildEgg(at: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "MysteryEgg"
	local h = R.EggHeight
	local layers = 9
	local a, b = eggColors()
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CFrame = CFrame.new(at + Vector3.new(0, h / 2, 0))
	root.Parent = model
	model.PrimaryPart = root
	for i = 0, layers - 1 do
		local y = (i + 0.5) / layers -- 0..1 bottom to top
		-- Egg profile: wider low, narrower high.
		local r = math.sqrt(math.max(0, 1 - ((y - 0.42) / (if y < 0.42 then 0.42 else 0.58)) ^ 2)) * h * 0.36
		for j, size in { Vector3.new(r * 2, h / layers, r * 1.4), Vector3.new(r * 1.4, h / layers, r * 2) } do
			local p = Instance.new("Part")
			p.Name = "Shell"
			p.Size = Vector3.new(math.max(size.X, 0.3), size.Y + 0.02, math.max(size.Z, 0.3))
			p.CFrame = root.CFrame * CFrame.new(0, (y - 0.5) * h, 0)
			p.Color = if (i + j) % 3 == 0 then b else a
			p.Material = Enum.Material.SmoothPlastic
			p.Anchored = true
			p.CanCollide = false
			p.CanQuery = false
			p.Parent = model
		end
	end
	return model
end

local function billboard(parent: BasePart, height: number, offsetY: number, alwaysOnTop: boolean): (BillboardGui, TextLabel)
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(height * 8 * k(), height * k())
	bb.StudsOffsetWorldSpace = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = alwaysOnTop
	bb.LightInfluence = 0
	bb.Parent = parent
	local label = UIStyle.label("", { Color = Color3.new(1, 1, 1) })
	label.Parent = bb
	return bb, label
end

local function buildRays(parent: BasePart): BillboardGui
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromScale(R.EggHeight * 4, R.EggHeight * 4)
	bb.AlwaysOnTop = false
	bb.LightInfluence = 0
	bb.Parent = parent
	local holder = Instance.new("Frame")
	holder.Name = "Rays"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	holder.Parent = bb
	for i = 1, R.EggRayCount do
		local ray = Instance.new("Frame")
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromScale(1, 0.07)
		ray.Rotation = i / R.EggRayCount * 180
		ray.BackgroundColor3 = Color3.new(1, 1, 1)
		ray.BorderSizePixel = 0
		local g = Instance.new("UIGradient")
		g.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		g.Parent = ray
		ray.Parent = holder
	end
	return bb
end

local function applyStep(step: Types.RevealStep, index: number)
	local colors = R.OddsColors
	local color = colors[((index - 1) % #colors) + 1]
	if oddsLabel then
		oddsLabel.Text = "[1 in " .. CatchMath.commas(step.Odds) .. "]"
		oddsLabel.TextColor3 = color
	end
	local e = egg
	if not e then
		return
	end
	if step.Size then
		local tier = Config.Sizes[step.Size]
		if sizeLabel then
			sizeLabel.Text = tier.Word
			sizeLabel.TextColor3 = tier.Color
		end
		-- Grow the egg and stripe it in the size colour.
		local sizeIndex = table.find(Config.SizeOrder, step.Size :: any) or 1
		e:ScaleTo(1 + (sizeIndex - 1) * R.EggGrowPerStep)
		for i, p in e:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Shell" and i % (6 - math.min(sizeIndex, 4)) == 0 then
				p.Color = tier.Color
			end
		end
	end
	if step.Mutation then
		AnimalLook.applyMutation(e, step.Mutation)
	end
	if index > 1 then
		punchStart = os.clock()
	end
end

local function hatch()
	local e = egg
	local d = def
	local r = roll
	if not (e and d and r) then
		return
	end
	-- Shards burst outward.
	for _, p in e:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Shell" then
			p.Anchored = false
			p.Parent = world
			p.AssemblyLinearVelocity = Vector3.new(math.random() - 0.5, 1, math.random() - 0.5).Unit * 30
			task.delay(1.2, function()
				p:Destroy()
			end)
		end
	end
	local root = e.PrimaryPart
	if root then
		root.Transparency = 1
	end
	if oddsLabel then
		(oddsLabel.Parent :: BillboardGui).StudsOffsetWorldSpace += Vector3.new(0, 2, 0)
	end
	local animal = AnimalLook.build(d, r.Size, r.Mutation)
	local ext = AnimalLook.extents(d, r.Size)
	local cam = Workspace.CurrentCamera
	local facing = if cam then (cam.CFrame.Position - hitPoint) * Vector3.new(1, 0, 1) else Vector3.zAxis
	animal:PivotTo(CFrame.lookAt(hitPoint + Vector3.new(0, ext.Y / 2, 0), hitPoint + Vector3.new(0, ext.Y / 2, 0) - facing))
	animal.Parent = world
	local scale = animal:GetScale()
	animal:ScaleTo(scale * 0.2)
	task.spawn(function()
		local t0 = os.clock()
		while os.clock() - t0 < R.HatchSeconds and animal.Parent do
			local t = (os.clock() - t0) / R.HatchSeconds
			animal:ScaleTo(scale * (0.2 + 0.8 * (1 + 0.25 * math.sin(math.pi * t)) * t))
			RunService.RenderStepped:Wait()
		end
		if animal.Parent then
			animal:ScaleTo(scale)
		end
	end)
end

---------------------------------------------------------------------------
-- Card
---------------------------------------------------------------------------
local function cardText(text: string, color: Color3, height: number, y: number): TextLabel
	local label = UIStyle.label(text, { Color = color })
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.fromOffset(height * 9 * k(), height * k())
	label.ZIndex = 9
	label.Parent = cardFrame
	return label
end

local function showCard()
	local d, r = def, roll
	if not (d and r) then
		return
	end
	cardFrame:ClearAllChildren()
	cardFrame.Visible = true
	if oddsLabel then
		(oddsLabel.Parent :: BillboardGui).Enabled = false
	end
	if sizeLabel then
		(sizeLabel.Parent :: BillboardGui).Enabled = false
	end
	local mutation = Config.Mutations[r.Mutation]
	if mutation and mutation.Word ~= "" then
		cardText(mutation.Word, mutation.Color, R.RarityTextHeight * 0.8, 0.07)
	end
	nameLabel = cardText("", Color3.new(1, 1, 1), R.NameTextHeight, 0.16)
	typedStart = os.clock()
	local rarityColor = Config.UIStyle.RarityColors[d.Rarity] or R.RarityWordColors[d.Rarity] or Color3.new(1, 1, 1)
	cardText(d.Rarity, rarityColor, R.RarityTextHeight, 0.27)
	cardText("+$" .. CatchMath.short(r.Income) .. "/s", R.IncomeColor, R.IncomeTextHeight, 0.72)
	local size = Config.Sizes[r.Size]
	if size.Word ~= "" then
		cardText(size.Word, size.Color, R.CardSizeWordHeight, 0.84)
	end
	local cont = cardText(R.ContinueText, Color3.new(1, 1, 1), 26, 0.95)
	cont.TextTransparency = 1
	TweenService:Create(cont, TweenInfo.new(0.3, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, R.ContinueDelay), { TextTransparency = 0 }):Play()
	-- Confetti
	confetti = {}
	local cam = Workspace.CurrentCamera
	local width = cam and cam.ViewportSize.X or 800
	for _ = 1, R.ConfettiCount do
		local f = Instance.new("Frame")
		local s = math.random(6, 12) * k()
		f.Size = UDim2.fromOffset(s, s)
		f.Position = UDim2.fromOffset(math.random() * width, -math.random() * 300)
		f.BackgroundColor3 = R.ConfettiColors[math.random(1, #R.ConfettiColors)]
		f.BorderSizePixel = 0
		f.ZIndex = 8
		f.Parent = cardFrame
		table.insert(confetti, { Frame = f, V = Vector2.new((math.random() - 0.5) * 60, 120 + math.random() * 120), Spin = (math.random() - 0.5) * 400 })
	end
end

---------------------------------------------------------------------------
-- Flow
---------------------------------------------------------------------------
local function clearWorld()
	world:ClearAllChildren()
	egg, eggRays, oddsLabel, sizeLabel, vortexCarrier = nil, nil, nil, nil, nil
end

local function setPhase(p: Phase)
	phase = p
	phaseStart = os.clock()
end

function RevealController.isActive(): boolean
	return phase ~= "Idle"
end

-- Own catch accepted: start the flight part. `model` = the flying boomerang,
-- `animal` = the field animal's model (frozen where it was caught, or nil).
function RevealController.begin(res: Types.ThrowResult, model: Model, animal: Model?)
	local catch = res.Catch
	if not (catch and catch.Roll) then
		return
	end
	result, roll, def = res, catch.Roll, AnimalCatalog.get(catch.Kind)
	boomerang = model
	clearWorld()
	frozenAnimal = animal
	if animal then
		animal.Parent = world
	end
	lastZone = 0
	stepIndex = 0
	setPhase("Flight")
	gui.Enabled = true
	cardFrame.Visible = false
	totalLabel.Visible = false
	setLuckText(1, false)
	for _, vp in diceRow do
		vp.Visible = false
	end
	layoutDice()
	buildVortex()
	local tm = localPlayer.PlayerGui:FindFirstChild("ThrowMode")
	if tm and tm:IsA("ScreenGui") then
		tm.Enabled = false
	end
	local cam = Workspace.CurrentCamera
	savedFov = if cam then cam.FieldOfView else 70
end

-- The slowed boomerang reached the catch point.
function RevealController.hit(point: Vector3)
	if phase ~= "Flight" then
		return
	end
	hitPoint = Vector3.new(point.X, Config.World.GroundY, point.Z)
	if frozenAnimal then
		frozenAnimal:Destroy()
		frozenAnimal = nil
	end
	if vortexCarrier then
		vortexCarrier:Destroy()
		vortexCarrier = nil
	end
	for _, vp in diceRow do
		vp.Visible = false
	end
	totalLabel.Visible = false
	local e = buildEgg(hitPoint)
	e.Parent = world
	egg = e
	local root = e.PrimaryPart :: BasePart
	eggRays = buildRays(root)
	local _, odds = billboard(root, R.OddsTextHeight, R.EggHeight * 0.95, true)
	local _, sizeWord = billboard(root, R.SizeWordHeight, -R.EggHeight * 0.75, true)
	oddsLabel, sizeLabel = odds, sizeWord
	stepIndex = 1
	stepStart = os.clock()
	local r = roll
	if r then
		applyStep(r.Steps[1], 1)
	end
	setPhase("Egg")
end

local function finish()
	local res = result
	if res then
		Remotes.event("RevealDone"):FireServer(res.ThrowId)
	end
	cardFrame.Visible = false
	setPhase("Return")
end

local function advance()
	if phase == "Egg" then
		stepStart = -math.huge -- next update moves on
	elseif phase == "Card" and os.clock() - phaseStart >= R.ContinueDelay then
		finish()
	end
end

local function updateFlight(now: number)
	local t = now - phaseStart
	dim.BackgroundTransparency = 1 - (1 - R.DimTransparency) * smooth(t / R.DimSeconds)
	local r = roll
	if not r then
		return
	end
	-- Dice tumble in one at a time and multiply into the counter.
	local luck = 1
	for i, vp in diceRow do
		local start = R.DiceStartDelay + (i - 1) * R.DiceInterval
		local dt = t - start
		vp.Visible = dt >= 0
		if dt >= 0 then
			local value = r.Dice[i]
			local land = math.clamp(dt / R.DiceTumbleSeconds, 0, 1)
			local tumble = (1 - land) * 10
			setDie(vp, FACE_TURN[value]:Inverse() * CFrame.Angles(tumble * 1.3, tumble, tumble * 0.7))
			local grow = 1 + (1 - smooth(land)) * 1.6
			local side = shortSide() * R.DiceSize * grow
			vp.Size = UDim2.fromOffset(side, side)
			if dt >= R.DiceTumbleSeconds then
				luck *= value
				if dt - now + now < R.DiceTumbleSeconds + 1 / 30 and vp:GetAttribute("Popped") ~= true then
					vp:SetAttribute("Popped", true)
					flyPopup("x" .. value, vp.Position)
				end
			end
		else
			vp:SetAttribute("Popped", false)
		end
	end
	local diceEnd = R.DiceStartDelay + (#diceRow - 1) * R.DiceInterval + R.DiceTumbleSeconds
	local slam = t - diceEnd - 0.1
	if slam < 0 then
		setLuckText(luck, false)
	else
		local total = r.Luck
		local scale = totalLabel:FindFirstChildWhichIsA("UIScale") :: UIScale
		local grad = totalLabel:FindFirstChildWhichIsA("UIGradient") :: UIGradient
		grad.Rotation = (now * R.RainbowSpeed * 360) % 360
		if slam < R.TotalSlamSeconds + R.TotalHoldSeconds + R.TotalShrinkSeconds then
			totalLabel.Visible = true
			totalLabel.Text = "x" .. CatchMath.commas(total)
			if slam < R.TotalSlamSeconds then
				scale.Scale = 2.5 - 1.5 * smooth(slam / R.TotalSlamSeconds)
			elseif slam < R.TotalSlamSeconds + R.TotalHoldSeconds then
				scale.Scale = 1
			else
				local s = (slam - R.TotalSlamSeconds - R.TotalHoldSeconds) / R.TotalShrinkSeconds
				scale.Scale = 1 - 0.8 * smooth(s)
				totalLabel.Position = UDim2.fromScale(0.5, 0.36 - 0.24 * smooth(s))
			end
		else
			totalLabel.Visible = false
			totalLabel.Position = UDim2.fromScale(0.5, 0.36)
			setLuckText(total, true)
			for _, vp in diceRow do
				vp.Visible = false
			end
		end
	end
end

local function updateCameraFlight(now: number)
	local cam = Workspace.CurrentCamera
	local b = boomerang
	if not (cam and b and b.Parent) then
		return
	end
	local pos = b:GetPivot().Position
	local index = localPlayer:GetAttribute("PlotIndex")
	local launch = if typeof(index) == "number" then Layout.launchPoint(index) else pos - Vector3.zAxis
	local forward = ((hitPoint - pos) * Vector3.new(1, 0, 1))
	if forward.Magnitude < 1 or phase == "Flight" then
		forward = (pos - launch) * Vector3.new(1, 0, 1)
	end
	forward = if forward.Magnitude > 1e-3 then forward.Unit else Vector3.zAxis
	local eye = pos - forward * R.ChaseBack + Vector3.new(0, R.ChaseUp, 0)
	local target = CFrame.lookAt(eye, pos + forward * R.ChaseLookAhead)
	local blend = smooth((now - phaseStart) / R.ChaseBlendSeconds)
	cam.CFrame = (lastCamera or cam.CFrame):Lerp(target, blend)
	cam.FieldOfView = savedFov + (R.ChaseFieldOfView - savedFov) * blend
	updateVortex(pos, forward, now)
	-- Zone pills as it crosses bands.
	if typeof(index) == "number" then
		local z = pos.Z - Layout.plotOrigin(index).Z
		for i = 1, Config.World.ZoneCount do
			if z >= Layout.zoneStart(i) and z < Layout.zoneEnd(i) and i ~= lastZone then
				lastZone = i
				local zone = Config.Zones[i]
				if zone then
					showPill(zone.DisplayName, zone.Palette.SignText)
				end
			end
		end
	end
end

local function updateEggCamera(now: number, backFromShoulder: boolean)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local index = localPlayer:GetAttribute("PlotIndex")
	local launch = if typeof(index) == "number" then Layout.launchPoint(index) else hitPoint - Vector3.zAxis * 20
	local toward = (launch - hitPoint) * Vector3.new(1, 0, 1)
	toward = if toward.Magnitude > 1e-3 then toward.Unit else -Vector3.zAxis
	local scale = egg and egg:GetScale() or 1
	local centre = hitPoint + Vector3.new(0, R.EggHeight * 0.55 * scale, 0)
	local punch = now - punchStart
	local closer = if punch < R.EggPunchSeconds then R.EggPunchStuds * math.sin(math.pi * punch / R.EggPunchSeconds) else 0
	local eye = centre + toward * (R.EggCameraDistance * math.max(scale, 1) - closer) + Vector3.new(0, R.EggCameraUp, 0)
	local target = CFrame.lookAt(eye, centre)
	local _ = backFromShoulder
	local blend = smooth((now - phaseStart) / R.ChaseBlendSeconds)
	cam.CFrame = if phase == "Egg" and stepIndex == 1 then (lastCamera or target):Lerp(target, blend) else target
end

local function update()
	if phase == "Idle" then
		return
	end
	local now = os.clock()
	local cam = Workspace.CurrentCamera
	if phase == "Flight" then
		updateFlight(now)
		updateCameraFlight(now)
	elseif phase == "Egg" then
		updateEggCamera(now, false)
		local r = roll
		if eggRays then
			local rays = eggRays:FindFirstChild("Rays") :: Frame?
			if rays then
				rays.Rotation = math.deg(now * R.EggRaySpin)
			end
		end
		if r then
			local wait = if stepIndex == 1 then R.EggFirstSeconds else R.EggStepSeconds
			if now - stepStart >= wait then
				if stepIndex < #r.Steps then
					stepIndex += 1
					stepStart = now
					applyStep(r.Steps[stepIndex], stepIndex)
				else
					hatch()
					setPhase("Card")
					task.delay(R.HatchSeconds * 0.6, function()
						if phase == "Card" then
							showCard()
						end
					end)
				end
			end
		end
	elseif phase == "Card" then
		updateEggCamera(now, false)
		if eggRays then
			local rays = eggRays:FindFirstChild("Rays") :: Frame?
			if rays then
				rays.Rotation = math.deg(now * R.EggRaySpin)
			end
		end
		local label = nameLabel
		local d = def
		if label and d then
			local n = math.floor((now - typedStart) * R.TypeCharsPerSecond)
			label.Text = string.upper(string.sub(d.DisplayName, 1, n))
		end
		local dt = 1 / 60
		for _, c in confetti do
			local p = c.Frame.Position
			c.Frame.Position = UDim2.fromOffset(p.X.Offset + c.V.X * dt, p.Y.Offset + c.V.Y * dt)
			c.Frame.Rotation += c.Spin * dt
		end
	elseif phase == "Return" then
		local t = (now - phaseStart) / R.ReturnSwoopSeconds
		local index = localPlayer:GetAttribute("PlotIndex")
		if cam and typeof(index) == "number" then
			local to = ThrowModeController.shoulderCFrame(index)
			cam.CFrame = (lastCamera or to):Lerp(to, smooth(t))
			cam.FieldOfView = cam.FieldOfView + (ThrowModeController.framing().FieldOfView - cam.FieldOfView) * smooth(t)
		end
		dim.BackgroundTransparency = R.DimTransparency + (1 - R.DimTransparency) * smooth(t)
		luckLabel.TextTransparency = smooth(t)
		if t >= 1 then
			phase = "Idle"
			gui.Enabled = false
			luckLabel.TextTransparency = 0
			clearWorld()
			confetti = {}
			local tm = localPlayer.PlayerGui:FindFirstChild("ThrowMode")
			if tm and tm:IsA("ScreenGui") then
				tm.Enabled = true
			end
			return
		end
	end
	if cam then
		lastCamera = cam.CFrame
	end
end

function RevealController.start()
	buildGui()
	-- After ThrowModeController and CatchFX have set the camera.
	RunService:BindToRenderStep("CatchReveal", Enum.RenderPriority.Camera.Value + 5, update)
	UserInputService.InputBegan:Connect(function(input)
		if phase == "Idle" then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.Space then
			advance()
		end
	end)
	localPlayer.CharacterAdded:Connect(function()
		if phase ~= "Idle" then
			finish()
		end
	end)
end

return RevealController
