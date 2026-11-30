-- Builds UI.Match.Lesson (StarterPlayerScripts.UI), the practice lane's own pieces: the step pips over the
-- notification band, the pointer over the control to press, and SKIP. The words themselves are the match's own band
-- (UI.Match.Notify). Controllers/LessonController drives it. Run in Studio edit mode; it replaces the old one.

local ui = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local Plates = require(game:GetService("ReplicatedStorage").Shared.Config.UiPlates)
local FONT = Font.new("rbxassetid://12187365977", Enum.FontWeight.Heavy)
local GOLD = Color3.fromHex("FFC83D")
local WHITE = Color3.fromHex("F4F6F9")
local INK = Color3.fromHex("10141B")

local old = ui.Match:FindFirstChild("Lesson")
if old then
	old:Destroy()
end

local function make(class: string, props: { [string]: any }, parent: Instance): any
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	i.Parent = parent
	return i
end

local gui = make("ScreenGui", {
	Name = "Lesson",
	Enabled = false,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	DisplayOrder = 24,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, ui.Match)
local root = make("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, gui)

-- four pips, left to right
local pips = make("Frame", {
	Name = "Pips",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10), -- right over the band (MatchHudController LESSON_TOP)
	Size = UDim2.fromOffset(184, 8),
	BackgroundTransparency = 1,
}, root)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Horizontal,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Center,
	Padding = UDim.new(0, 8),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, pips)
for i = 1, 4 do
	make("ImageLabel", {
		Name = "Pip" .. i,
		LayoutOrder = i,
		Size = UDim2.fromOffset(40, 8),
		BackgroundTransparency = 1,
		Image = Plates.slant.image,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Plates.slant.slice,
		SliceScale = 0.1,
		ImageColor3 = WHITE,
		ImageTransparency = 0.7,
	}, pips)
end

-- SKIP, top right: a cut-corner plate
local skip = make("TextButton", {
	Name = "Skip",
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 62),
	Size = UDim2.fromOffset(126, 44),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
}, root)
-- touch: the left column under the scoreboard row (the right side is the weapons and the thumb)
for _, family in { "Phone", "Tablet" } do
	skip:SetAttribute(family .. "AnchorPoint", Vector2.new(0, 0))
	skip:SetAttribute(family .. "Position", UDim2.new(0, 12, 0, if family == "Tablet" then 124 else 96))
	skip:SetAttribute(family .. "Size", UDim2.fromOffset(104, 44))
end
local face = make("ImageLabel", {
	Name = "Face",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = Plates.cut1.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.cut1.slice,
	SliceScale = 0.5,
	ImageColor3 = INK,
	ImageTransparency = 0.15,
}, skip)
-- touch: a smaller plate in the same 44 px hit area, in line with the round buttons over it
for _, family in { "Phone", "Tablet" } do
	face:SetAttribute(family .. "AnchorPoint", Vector2.new(0, 0))
	face:SetAttribute(family .. "Position", UDim2.fromScale(0, 0))
	face:SetAttribute(family .. "Size", UDim2.fromOffset(84, 34))
end
make("UIScale", { Name = "Pop" }, face)
make("TextLabel", {
	Name = "Label",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.48),
	Size = UDim2.new(1, -16, 0, 20),
	BackgroundTransparency = 1,
	FontFace = FONT,
	TextSize = 16,
	TextColor3 = WHITE,
	Text = "SKIP »",
}, face)

-- the pointer: a gold chip with a notch, sits over the control to press and bobs
local pointer = make("Frame", {
	Name = "Pointer",
	AnchorPoint = Vector2.new(0.5, 1),
	Size = UDim2.fromOffset(10, 34),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Visible = false,
	ZIndex = 5,
}, root)
make("UIListLayout", {
	FillDirection = Enum.FillDirection.Vertical,
	HorizontalAlignment = Enum.HorizontalAlignment.Center,
	VerticalAlignment = Enum.VerticalAlignment.Bottom,
	Padding = UDim.new(0, -3),
	SortOrder = Enum.SortOrder.LayoutOrder,
}, pointer)
local chip = make("ImageLabel", {
	Name = "Chip",
	LayoutOrder = 1,
	Size = UDim2.fromOffset(0, 24),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	Image = Plates.cut1.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.cut1.slice,
	SliceScale = 0.3,
	ImageColor3 = GOLD,
	ZIndex = 5,
}, pointer)
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, chip)
make("TextLabel", {
	Name = "Label",
	Size = UDim2.fromOffset(0, 24),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundTransparency = 1,
	FontFace = FONT,
	TextSize = 14,
	TextColor3 = INK,
	Text = "TAP",
	ZIndex = 6,
}, chip)
local tip = make("Frame", {
	Name = "Tip",
	LayoutOrder = 2,
	Size = UDim2.fromOffset(18, 10),
	BackgroundTransparency = 1,
	ClipsDescendants = true,
}, pointer)
make("Frame", {
	Name = "Diamond",
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0),
	Size = UDim2.fromOffset(12, 12),
	Rotation = 45,
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
	ZIndex = 5,
}, tip)
return "UI.Match.Lesson built"
