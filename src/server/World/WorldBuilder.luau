--!strict
-- Builds the greybox world from Config at server start: ground, and per plot
-- a throwing platform, a pen and a lane split into zone strips.

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Layout = require(ReplicatedStorage.Shared.Layout)

local WorldBuilder = {}

export type PlotParts = {
	Model: Model,
	Platform: BasePart,
	PenFloor: BasePart,
	Spawn: SpawnLocation,
	OwnerLabel: TextLabel,
}

local function part(props: { [string]: any }): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in props do
		(p :: any)[k] = v
	end
	return p
end

local function textLabel(text: string): TextLabel
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Config.WorldStyle.SignTextColor
	label.TextStrokeTransparency = 0.4
	return label
end

local function laneLength(): number
	return Layout.zoneEnd(Config.World.ZoneCount)
end

local function buildGround(parent: Instance)
	local w, s = Config.World, Config.WorldStyle
	local minX = Layout.plotOrigin(1).X - w.PlotSpacing / 2 - s.GroundMargin
	local maxX = Layout.plotOrigin(w.PlotCount).X + w.PlotSpacing / 2 + s.GroundMargin
	local backZ = w.OriginZ - w.PlatformSize.Z - w.PenGap - w.PenSize.Z - s.GroundMargin
	local frontZ = w.OriginZ + laneLength() + s.GroundMargin
	local top = w.GroundY - s.GroundDrop
	part({
		Name = "Ground",
		Size = Vector3.new(maxX - minX, w.GroundThickness, frontZ - backZ),
		Position = Vector3.new((minX + maxX) / 2, top - w.GroundThickness / 2, (backZ + frontZ) / 2),
		Color = s.GroundColor,
		Material = Enum.Material.Grass,
		Parent = parent,
	})
end

local function buildLane(plotIndex: number, parent: Instance)
	local w, s = Config.World, Config.WorldStyle
	local origin = Layout.plotOrigin(plotIndex)

	for zoneIndex = 1, w.ZoneCount do
		local zone = Config.Zones[zoneIndex]
		local z0, z1 = Layout.zoneStart(zoneIndex), Layout.zoneEnd(zoneIndex)
		part({
			Name = zone.Id,
			Size = Vector3.new(w.LaneWidth, s.StripThickness, z1 - z0),
			Position = origin + Vector3.new(0, -s.StripThickness / 2, (z0 + z1) / 2),
			Color = zone.GroundColor,
			Parent = parent,
		})

		-- Zone sign at the near edge of the zone, facing the platform (-Z).
		local sign = part({
			Name = zone.Id .. "Sign",
			Size = s.SignSize,
			Position = origin + Vector3.new(-w.LaneWidth / 2 - s.SignSize.X / 2, w.ZoneSignHeight, z0),
			Color = s.SignColor,
			CanCollide = false,
			Parent = parent,
		})
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.Parent = sign
		textLabel(string.upper(zone.DisplayName)).Parent = gui
	end

	-- Side rails for the full lane length.
	local length = laneLength()
	for _, side in { -1, 1 } do
		part({
			Name = "Rail",
			Size = Vector3.new(w.LaneEdgeWidth, w.LaneEdgeHeight, length),
			Position = origin
				+ Vector3.new(side * (w.LaneWidth / 2 + w.LaneEdgeWidth / 2), w.LaneEdgeHeight / 2, length / 2),
			Color = s.RailColor,
			Parent = parent,
		})
	end
end

local function buildPen(origin: Vector3, parent: Instance): BasePart
	local w, s = Config.World, Config.WorldStyle
	local centerZ = origin.Z - w.PlatformSize.Z - w.PenGap - w.PenSize.Z / 2
	local floor = part({
		Name = "PenFloor",
		Size = w.PenSize,
		Position = Vector3.new(origin.X, w.GroundY + w.PenSize.Y / 2 - s.GroundDrop, centerZ),
		Color = s.PenFloorColor,
		Parent = parent,
	})
	local h, t = s.PenFenceHeight, s.PenFenceThickness
	local fenceY = w.GroundY + h / 2
	local hx, hz = w.PenSize.X / 2, w.PenSize.Z / 2
	local fences = {
		{ Vector3.new(w.PenSize.X, h, t), Vector3.new(0, 0, -hz) },
		{ Vector3.new(w.PenSize.X, h, t), Vector3.new(0, 0, hz) },
		{ Vector3.new(t, h, w.PenSize.Z), Vector3.new(-hx, 0, 0) },
		{ Vector3.new(t, h, w.PenSize.Z), Vector3.new(hx, 0, 0) },
	}
	for _, f in fences do
		part({
			Name = "Fence",
			Size = f[1],
			Position = Vector3.new(origin.X, fenceY, centerZ) + f[2],
			Color = s.PenFenceColor,
			Material = Enum.Material.Wood,
			Parent = parent,
		})
	end
	return floor
end

local function buildPlot(plotIndex: number, parent: Instance): PlotParts
	local w, s = Config.World, Config.WorldStyle
	local origin = Layout.plotOrigin(plotIndex)

	local model = Instance.new("Model")
	model.Name = "Plot" .. plotIndex

	local platform = part({
		Name = "Platform",
		Size = w.PlatformSize,
		Position = origin + Vector3.new(0, w.PlatformSize.Y / 2, -w.PlatformSize.Z / 2),
		Color = s.PlatformColor,
		Material = Enum.Material.WoodPlanks,
		Parent = model,
	})

	local penFloor = buildPen(origin, model)

	-- Per-plot spawn on the platform, facing down the lane (+Z). PlotService
	-- points player.RespawnLocation here so character and camera start aligned.
	local spawnTop = platform.Position + Vector3.new(0, platform.Size.Y / 2, 0)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.CanQuery = false
	spawn.Transparency = 1
	spawn.Duration = 0
	spawn.Neutral = true
	spawn.Size = s.SpawnPadSize
	spawn.CFrame = CFrame.lookAt(spawnTop, spawnTop + Vector3.zAxis)
	local decal = spawn:FindFirstChildOfClass("Decal")
	if decal then
		decal:Destroy()
	end
	spawn.Parent = model

	local lane = Instance.new("Folder")
	lane.Name = "Lane"
	lane.Parent = model
	buildLane(plotIndex, lane)

	-- Owner name floating over the pen.
	local anchor = part({
		Name = "OwnerSign",
		Size = Vector3.one,
		Position = penFloor.Position + Vector3.new(0, s.OwnerSignHeight, 0),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		Parent = model,
	})
	local billboard = Instance.new("BillboardGui")
	billboard.Size = s.OwnerSignSize
	billboard.AlwaysOnTop = false
	billboard.Parent = anchor
	local label = textLabel("")
	label.Parent = billboard

	model.PrimaryPart = platform
	model.Parent = parent
	return {
		Model = model,
		Platform = platform,
		PenFloor = penFloor,
		Spawn = spawn,
		OwnerLabel = label,
	}
end

-- Removes the default template baseplate/spawn so the code-built world is the only ground.
local function removeTemplateParts()
	for _, name in { "Baseplate", "SpawnLocation" } do
		local existing = Workspace:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
	end
end

function WorldBuilder.build(): { PlotParts }
	removeTemplateParts()
	local world = Instance.new("Folder")
	world.Name = "World"
	buildGround(world)
	local plotsFolder = Instance.new("Folder")
	plotsFolder.Name = "Plots"
	plotsFolder.Parent = world
	local plots = {}
	for i = 1, Config.World.PlotCount do
		plots[i] = buildPlot(i, plotsFolder)
	end
	world.Parent = Workspace
	return plots
end

return WorldBuilder
