--!strict
-- Top-center reward notification banner (coins, tasks, tickets, cases/packs, guns, powers, skins, titles).
-- Queues incoming rewards sequentially so multiple gains from one action play cleanly with UI SFX
-- and pause automatically during live combat rounds.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local UiLayout = require(script.Parent:WaitForChild("UiLayout") :: ModuleScript)
local UiMotion = require(script.Parent:WaitForChild("UiMotion") :: ModuleScript)
local UiSfx = require(script.Parent:WaitForChild("UiSfx") :: ModuleScript)
local UiStyle =
	require(script.Parent:WaitForChild("Config"):WaitForChild("UiStyle") :: ModuleScript)

export type Entry = {
	title: string,
	subtitle: string,
	icon: string?,
	leftIcon: string?,
	badge: string?,
	accent: Color3?,
	sound: string?,
}

local RewardToast = {}

local CARD_W = 448
local CARD_H = 72
local PAD_X = 14
local PAD_Y = 14
local GROUP_W = CARD_W + PAD_X * 2
local GROUP_H = CARD_H + PAD_Y * 2
local MAX_QUEUE = 8
local HOLD_TIME = 2.5
local IN_TIME = 0.25
local OUT_TIME = 0.20
local GAP_TIME = 0.08

local queue: { Entry } = {}
local running = false
local paused = false

type Refs = {
	gui: ScreenGui,
	group: CanvasGroup,
	scale: UIScale,
	accentBar: Frame,
	accentWash: Frame,
	wellStroke: UIStroke,
	leftIcon: ImageLabel,
	leftGlyph: TextLabel,
	center: Frame,
	title: TextLabel,
	subtitle: TextLabel,
	chip: Frame,
	chipStroke: UIStroke,
	rightIcon: ImageLabel,
	rightGlyph: TextLabel,
	badge: TextLabel,
	sheen: Frame,
}

local refs: Refs? = nil

local function ensureGui(): Refs?
	if refs and refs.gui.Parent then
		return refs
	end
	local player = Players.LocalPlayer
	if not player then
		return nil
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
		or player:WaitForChild("PlayerGui", 10)
	if not playerGui then
		return nil
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "RewardToastGui"
	gui.DisplayOrder = 30
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	gui.Parent = playerGui

	-- Keep all shadows, strokes, and rounded plates inside the CanvasGroup so GroupTransparency fades everything cleanly.
	local group = Instance.new("CanvasGroup")
	group.Name = "BannerGroup"
	group.AnchorPoint = Vector2.new(0.5, 0)
	group.Position = UDim2.new(0.5, 0, 0, 16)
	group.Size = UDim2.fromOffset(GROUP_W, GROUP_H)
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	group.Visible = false
	group.Parent = gui

	local scale = Instance.new("UIScale")
	scale.Name = "Pop"
	scale.Scale = 1
	scale.Parent = group

	local shadowFar = Instance.new("Frame")
	shadowFar.Name = "ShadowFar"
	shadowFar.AnchorPoint = Vector2.new(0.5, 0.5)
	shadowFar.Position = UDim2.new(0.5, 0, 0.5, 6)
	shadowFar.Size = UDim2.fromOffset(CARD_W + 8, CARD_H + 8)
	shadowFar.BackgroundColor3 = Color3.new(0, 0, 0)
	shadowFar.BackgroundTransparency = 0.82
	shadowFar.BorderSizePixel = 0
	shadowFar.ZIndex = 1
	shadowFar.Parent = group
	local shadowFarCorner = Instance.new("UICorner")
	shadowFarCorner.CornerRadius = UDim.new(0, 17)
	shadowFarCorner.Parent = shadowFar

	local shadowNear = Instance.new("Frame")
	shadowNear.Name = "ShadowNear"
	shadowNear.AnchorPoint = Vector2.new(0.5, 0.5)
	shadowNear.Position = UDim2.new(0.5, 0, 0.5, 3)
	shadowNear.Size = UDim2.fromOffset(CARD_W + 2, CARD_H + 2)
	shadowNear.BackgroundColor3 = Color3.new(0, 0, 0)
	shadowNear.BackgroundTransparency = 0.62
	shadowNear.BorderSizePixel = 0
	shadowNear.ZIndex = 1
	shadowNear.Parent = group
	local shadowNearCorner = Instance.new("UICorner")
	shadowNearCorner.CornerRadius = UDim.new(0, 15)
	shadowNearCorner.Parent = shadowNear

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(CARD_W, CARD_H)
	card.BackgroundColor3 = Color3.fromHex("17181E")
	card.BackgroundTransparency = 0.03
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.ZIndex = 2
	card.Parent = group

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 14)
	cardCorner.Parent = card

	local cardGrad = Instance.new("UIGradient")
	cardGrad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromHex("FFFFFF")),
		ColorSequenceKeypoint.new(1, Color3.fromHex("C0C2CC")),
	})
	cardGrad.Rotation = 90
	cardGrad.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Thickness = 1.5
	cardStroke.Color = Color3.new(1, 1, 1)
	cardStroke.Transparency = 0.84
	cardStroke.Parent = card

	local topRim = Instance.new("Frame")
	topRim.Name = "TopRim"
	topRim.Position = UDim2.fromOffset(12, 0)
	topRim.Size = UDim2.new(1, -24, 0, 1)
	topRim.BackgroundColor3 = Color3.new(1, 1, 1)
	topRim.BackgroundTransparency = 0.88
	topRim.BorderSizePixel = 0
	topRim.ZIndex = 3
	topRim.Parent = card

	local accentWash = Instance.new("Frame")
	accentWash.Name = "AccentWash"
	accentWash.Size = UDim2.new(0.45, 0, 1, 0)
	accentWash.BackgroundColor3 = UiStyle.COLOR.primary
	accentWash.BackgroundTransparency = 0
	accentWash.BorderSizePixel = 0
	accentWash.ZIndex = 2
	accentWash.Parent = card
	local washGrad = Instance.new("UIGradient")
	washGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.86),
		NumberSequenceKeypoint.new(1, 1),
	})
	washGrad.Parent = accentWash

	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.AnchorPoint = Vector2.new(0.5, 0.5)
	sheen.Position = UDim2.new(-0.3, 0, 0.5, 0)
	sheen.Size = UDim2.fromOffset(90, CARD_H * 2)
	sheen.Rotation = 20
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0
	sheen.BorderSizePixel = 0
	sheen.ZIndex = 3
	sheen.Parent = card
	local sheenGrad = Instance.new("UIGradient")
	sheenGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.88),
		NumberSequenceKeypoint.new(1, 1),
	})
	sheenGrad.Parent = sheen

	local accentBar = Instance.new("Frame")
	accentBar.Name = "AccentBar"
	accentBar.AnchorPoint = Vector2.new(0, 0.5)
	accentBar.Position = UDim2.new(0, 10, 0.5, 0)
	accentBar.Size = UDim2.new(0, 4, 1, -22)
	accentBar.BackgroundColor3 = UiStyle.COLOR.primary
	accentBar.BorderSizePixel = 0
	accentBar.ZIndex = 4
	accentBar.Parent = card
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0, 2)
	barCorner.Parent = accentBar

	local well = Instance.new("Frame")
	well.Name = "LeftWell"
	well.AnchorPoint = Vector2.new(0, 0.5)
	well.Position = UDim2.new(0, 22, 0.5, 0)
	well.Size = UDim2.fromOffset(44, 44)
	well.BackgroundColor3 = Color3.fromHex("0D0E13")
	well.BackgroundTransparency = 0.08
	well.BorderSizePixel = 0
	well.ZIndex = 4
	well.Parent = card
	local wellCorner = Instance.new("UICorner")
	wellCorner.CornerRadius = UDim.new(0, 10)
	wellCorner.Parent = well
	local wellStroke = Instance.new("UIStroke")
	wellStroke.Thickness = 1.2
	wellStroke.Color = UiStyle.COLOR.primary
	wellStroke.Transparency = 0.62
	wellStroke.Parent = well

	local leftIcon = Instance.new("ImageLabel")
	leftIcon.Name = "LeftIcon"
	leftIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	leftIcon.Position = UDim2.fromScale(0.5, 0.5)
	leftIcon.Size = UDim2.fromOffset(30, 30)
	leftIcon.BackgroundTransparency = 1
	leftIcon.ScaleType = Enum.ScaleType.Fit
	leftIcon.ZIndex = 5
	leftIcon.Parent = well

	local leftGlyph = Instance.new("TextLabel")
	leftGlyph.Name = "LeftGlyph"
	leftGlyph.AnchorPoint = Vector2.new(0.5, 0.5)
	leftGlyph.Position = UDim2.fromScale(0.5, 0.5)
	leftGlyph.Size = UDim2.fromOffset(26, 26)
	leftGlyph.BackgroundTransparency = 1
	leftGlyph.FontFace = UiStyle.FONT.display
	leftGlyph.Text = "★"
	leftGlyph.TextScaled = true
	leftGlyph.TextColor3 = UiStyle.COLOR.primary
	leftGlyph.Visible = false
	leftGlyph.ZIndex = 5
	leftGlyph.Parent = well

	local center = Instance.new("Frame")
	center.Name = "Center"
	center.Position = UDim2.new(0, 78, 0, 12)
	center.Size = UDim2.new(1, -198, 1, -24)
	center.BackgroundTransparency = 1
	center.ZIndex = 4
	center.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(0, 0)
	title.Size = UDim2.new(1, 0, 0, 26)
	title.BackgroundTransparency = 1
	title.FontFace = UiStyle.FONT.display
	title.Text = ""
	title.TextSize = 20
	title.TextScaled = true
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Center
	title.TextTruncate = Enum.TextTruncate.AtEnd
	title.ZIndex = 5
	title.Parent = center
	local titleBounds = Instance.new("UITextSizeConstraint")
	titleBounds.MinTextSize = 12
	titleBounds.MaxTextSize = 20
	titleBounds.Parent = title

	local subtitle = Instance.new("TextLabel")
	subtitle.Name = "Subtitle"
	subtitle.Position = UDim2.fromOffset(0, 26)
	subtitle.Size = UDim2.new(1, 0, 0, 20)
	subtitle.BackgroundTransparency = 1
	subtitle.FontFace = UiStyle.FONT.label
	subtitle.Text = ""
	subtitle.TextSize = 14
	subtitle.TextScaled = true
	subtitle.TextColor3 = UiStyle.COLOR.textSecondary
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.TextYAlignment = Enum.TextYAlignment.Center
	subtitle.TextTruncate = Enum.TextTruncate.AtEnd
	subtitle.ZIndex = 5
	subtitle.Parent = center
	local subBounds = Instance.new("UITextSizeConstraint")
	subBounds.MinTextSize = 10
	subBounds.MaxTextSize = 14
	subBounds.Parent = subtitle

	local chip = Instance.new("Frame")
	chip.Name = "RewardChip"
	chip.AnchorPoint = Vector2.new(1, 0.5)
	chip.Position = UDim2.new(1, -14, 0.5, 0)
	chip.AutomaticSize = Enum.AutomaticSize.X
	chip.Size = UDim2.fromOffset(0, 38)
	chip.BackgroundColor3 = Color3.fromHex("0D0E13")
	chip.BackgroundTransparency = 0.08
	chip.BorderSizePixel = 0
	chip.ZIndex = 4
	chip.Parent = card
	local chipCorner = Instance.new("UICorner")
	chipCorner.CornerRadius = UDim.new(0, 10)
	chipCorner.Parent = chip
	local chipStroke = Instance.new("UIStroke")
	chipStroke.Thickness = 1.5
	chipStroke.Color = UiStyle.COLOR.primary
	chipStroke.Transparency = 0.45
	chipStroke.Parent = chip
	local chipPad = Instance.new("UIPadding")
	chipPad.PaddingLeft = UDim.new(0, 10)
	chipPad.PaddingRight = UDim.new(0, 10)
	chipPad.Parent = chip
	local chipList = Instance.new("UIListLayout")
	chipList.FillDirection = Enum.FillDirection.Horizontal
	chipList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	chipList.VerticalAlignment = Enum.VerticalAlignment.Center
	chipList.Padding = UDim.new(0, 6)
	chipList.SortOrder = Enum.SortOrder.LayoutOrder
	chipList.Parent = chip

	local rightIcon = Instance.new("ImageLabel")
	rightIcon.Name = "RightIcon"
	rightIcon.LayoutOrder = 1
	rightIcon.Size = UDim2.fromOffset(22, 22)
	rightIcon.BackgroundTransparency = 1
	rightIcon.ScaleType = Enum.ScaleType.Fit
	rightIcon.ZIndex = 5
	rightIcon.Parent = chip

	local rightGlyph = Instance.new("TextLabel")
	rightGlyph.Name = "RightGlyph"
	rightGlyph.LayoutOrder = 1
	rightGlyph.Size = UDim2.fromOffset(18, 18)
	rightGlyph.BackgroundTransparency = 1
	rightGlyph.FontFace = UiStyle.FONT.display
	rightGlyph.Text = "★"
	rightGlyph.TextScaled = true
	rightGlyph.TextColor3 = UiStyle.COLOR.primary
	rightGlyph.Visible = false
	rightGlyph.ZIndex = 5
	rightGlyph.Parent = chip

	local badge = Instance.new("TextLabel")
	badge.Name = "Badge"
	badge.LayoutOrder = 2
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.Size = UDim2.fromOffset(0, 22)
	badge.BackgroundTransparency = 1
	badge.FontFace = UiStyle.FONT.display
	badge.Text = ""
	badge.TextSize = 15
	badge.TextColor3 = UiStyle.COLOR.primary
	badge.TextXAlignment = Enum.TextXAlignment.Center
	badge.TextYAlignment = Enum.TextYAlignment.Center
	badge.ZIndex = 5
	badge.Parent = chip

	local built: Refs = {
		gui = gui,
		group = group,
		scale = scale,
		accentBar = accentBar,
		accentWash = accentWash,
		wellStroke = wellStroke,
		leftIcon = leftIcon,
		leftGlyph = leftGlyph,
		center = center,
		title = title,
		subtitle = subtitle,
		chip = chip,
		chipStroke = chipStroke,
		rightIcon = rightIcon,
		rightGlyph = rightGlyph,
		badge = badge,
		sheen = sheen,
	}
	refs = built
	return built
end

local function layoutMetrics(): (number, number)
	local family = UiLayout.family()
	local baseScale = if family == "Phone"
		then 0.82
		elseif family == "Tablet" then 0.94
		elseif family == "Console" then 1.08
		else 1.0
	local cam = Workspace.CurrentCamera
	local vw = if cam then cam.ViewportSize.X else 1920
	if vw > 100 then
		baseScale = math.min(baseScale, (vw - 24) / GROUP_W)
	end
	local topInset = GuiService.TopbarInset.Max.Y
	-- Offset up by PAD_Y * baseScale so the visual card top sits cleanly below the Coins topbar pill.
	local cardY = math.max(topInset, 36) + (if family == "Phone" then 56 else 74)
	return baseScale, cardY - PAD_Y * baseScale
end

local function runLoop()
	while #queue > 0 do
		while paused do
			task.wait(0.2)
		end
		if #queue == 0 then
			break
		end
		local entry = table.remove(queue, 1) :: Entry
		local r = ensureGui()
		if not r then
			continue
		end

		local targetScale, restY = layoutMetrics()
		local accent = entry.accent or UiStyle.COLOR.primary
		r.accentBar.BackgroundColor3 = accent
		r.accentWash.BackgroundColor3 = accent
		r.wellStroke.Color = accent
		r.chipStroke.Color = accent
		r.badge.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.15)
		r.title.Text = entry.title
		r.subtitle.Text = entry.subtitle

		local leftImg = entry.leftIcon or entry.icon
		if leftImg and leftImg ~= "" then
			r.leftIcon.Image = leftImg
			r.leftIcon.Visible = true
			r.leftGlyph.Visible = false
		else
			r.leftIcon.Visible = false
			r.leftGlyph.TextColor3 = accent
			r.leftGlyph.Visible = true
		end

		local rightImg = entry.icon
		local badgeText = entry.badge or ""
		local hasRightImg = rightImg ~= nil and rightImg ~= ""
		local hasBadge = badgeText ~= ""
		r.chip.Visible = hasRightImg or hasBadge
		r.center.Size = UDim2.new(1, if r.chip.Visible then -198 else -92, 1, -24)

		if hasRightImg then
			r.rightIcon.Image = rightImg :: string
			r.rightIcon.Visible = true
			r.rightGlyph.Visible = false
		elseif hasBadge then
			r.rightIcon.Visible = false
			r.rightGlyph.TextColor3 = accent
			r.rightGlyph.Visible = true
		else
			r.rightIcon.Visible = false
			r.rightGlyph.Visible = false
		end

		r.badge.Text = badgeText
		r.badge.Visible = hasBadge

		r.sheen.Position = UDim2.new(-0.3, 0, 0.5, 0)
		r.group.Position = UDim2.new(0.5, 0, 0, restY - 40)
		r.group.GroupTransparency = 1
		r.group.Visible = true
		r.scale.Scale = targetScale * 0.94
		r.gui.Enabled = true

		UiSfx.play(entry.sound or "RewardCollect")
		UiMotion.tween(r.group, IN_TIME, {
			Position = UDim2.new(0.5, 0, 0, restY),
			GroupTransparency = 0,
		})
		UiMotion.tween(r.scale, IN_TIME, { Scale = targetScale })
		UiMotion.tween(r.sheen, 0.55, { Position = UDim2.new(1.3, 0, 0.5, 0) })

		local held = 0
		while held < HOLD_TIME and not paused do
			held += task.wait(0.1)
		end

		local outTween = UiMotion.out(r.group, {
			Position = UDim2.new(0.5, 0, 0, restY - 22),
			GroupTransparency = 1,
		}, OUT_TIME)
		outTween.Completed:Wait()
		r.group.Visible = false
		r.gui.Enabled = false
		task.wait(GAP_TIME)
	end
	running = false
end

function RewardToast.setPaused(value: boolean)
	paused = value == true
	if not paused and #queue > 0 and not running then
		running = true
		task.spawn(runLoop)
	end
end

function RewardToast.push(entry: Entry)
	if #queue >= MAX_QUEUE then
		table.remove(queue, 1)
	end
	table.insert(queue, entry)
	if not running and not paused then
		running = true
		task.spawn(runLoop)
	end
end

return RewardToast
