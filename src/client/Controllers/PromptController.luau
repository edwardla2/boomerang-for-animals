--!strict
-- Draws ProximityPrompts with Style = Custom (Place, Buy cube) in UIStyle:
-- the object text above, a red action pill and a blue key pill. On touch the
-- whole prompt is a tap target. A yellow hold bar fills for prompts with a
-- HoldDuration. The billboard is a WorldLabel ("Prompt", top priority).

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local UIStyle = require(ReplicatedStorage.Shared.UIStyle)

local C = Config.Prompt
local localPlayer = Players.LocalPlayer

local PromptController = {}

local shown: { [ProximityPrompt]: BillboardGui } = {}

local function keyName(prompt: ProximityPrompt): string
	local key = prompt.KeyboardKeyCode
	return key.Name
end

local function build(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): BillboardGui
	local s = UIStyle.screenScale()
	local touch = inputType == Enum.ProximityPromptInputType.Touch
	local w, h = C.Size.X * s, C.Size.Y * s
	local objH = if prompt.ObjectText ~= "" then C.ObjectTextHeight * s else 0
	local bb = Instance.new("BillboardGui")
	bb.Name = "Prompt"
	bb.Adornee = prompt.Parent :: Instance
	bb.AlwaysOnTop = true
	bb.Active = touch
	bb.Size = UDim2.fromOffset(w, h + objH)
	bb.StudsOffset = C.StudsOffset
	bb.MaxDistance = prompt.MaxActivationDistance * 2
	bb.ResetOnSpawn = false
	bb:SetAttribute("LabelKind", "Prompt")

	if objH > 0 then
		local obj = UIStyle.label(prompt.ObjectText)
		obj.Size = UDim2.new(1, 0, 0, objH)
		obj.Parent = bb
	end
	local keyW = if touch then 0 else C.KeyWidth * s
	local action = UIStyle.pill("Primary", prompt.ActionText, UDim2.fromOffset(w - keyW - (if touch then 0 else 6), h))
	action.Root.Position = UDim2.fromOffset(keyW + (if touch then 0 else 6), objH)
	action.Root.Parent = bb
	if not touch then
		local key = UIStyle.pill("Secondary", keyName(prompt), UDim2.fromOffset(keyW, h))
		key.Root.Position = UDim2.fromOffset(0, objH)
		key.Root.Parent = bb
	end

	if prompt.HoldDuration > 0 then
		local bar = Instance.new("Frame")
		bar.Name = "HoldBar"
		bar.BackgroundColor3 = C.HoldBarColor
		bar.BorderSizePixel = 0
		bar.Position = UDim2.new(0, 0, 1, 2)
		bar.Size = UDim2.new(0, 0, 0, 5 * s)
		bar.Parent = bb
		prompt.PromptButtonHoldBegan:Connect(function()
			TweenService:Create(bar, TweenInfo.new(prompt.HoldDuration), { Size = UDim2.new(1, 0, 0, 5 * s) }):Play()
		end)
		prompt.PromptButtonHoldEnded:Connect(function()
			bar.Size = UDim2.new(0, 0, 0, 5 * s)
		end)
	end

	if touch then
		local tap = Instance.new("TextButton")
		tap.Name = "Tap"
		tap.Text = ""
		tap.BackgroundTransparency = 1
		tap.Size = UDim2.fromScale(1, 1)
		tap.ZIndex = 10
		tap.Parent = bb
		tap.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldBegin()
			end
		end)
		tap.InputEnded:Connect(function(input)
			local t = input.UserInputType
			if t == Enum.UserInputType.Touch or t == Enum.UserInputType.MouseButton1 then
				prompt:InputHoldEnd()
			end
		end)
	end
	CollectionService:AddTag(bb, Config.WorldLabels.Tag)
	bb.Parent = localPlayer:WaitForChild("PlayerGui")
	return bb
end

function PromptController.start()
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		local old = shown[prompt]
		if old then
			old:Destroy()
		end
		shown[prompt] = build(prompt, inputType)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		local bb = shown[prompt]
		if bb then
			bb:Destroy()
			shown[prompt] = nil
		end
	end)
end

return PromptController
