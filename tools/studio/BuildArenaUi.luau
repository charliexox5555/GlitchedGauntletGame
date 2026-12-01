-- Builds the arena's screens (vault/01 Design/Arena Mode Plan.md) under StarterPlayerScripts.UI. Studio owns them once
-- built; this is their backup. Run in Studio edit mode; it replaces the old ones. Needs the TopBar, Scoreboard and
-- DeathScreen that are already there: the pieces are cloned from them so the arena looks like the rest of the match.
--   Match.ArenaTopBar    the timer, one row of square player cards, POWER READY   <- ArenaHudController
--   Match.ArenaRespawn   who eliminated you and the count, over the death camera and the power cards
--   Match.ArenaBoard     hold Tab: one list, best first                            <- ArenaBoardController
--   Match.ArenaKill      your kills: the multi-kill word, the edge flash, the lead changing hands
--   Match.ArenaResults   over the winners' cutscene: who won, the top three, your line; then the next map
--   Templates.Arena      Card, Crown, Row, Chip, MapCard

local UI = game:GetService("StarterPlayer").StarterPlayerScripts.UI
local Plates = require(game:GetService("ReplicatedStorage").Shared.Config.UiPlates)
local Match, Templates = UI.Match, UI.Templates

local RUBIK = "rbxassetid://12187365977"
local HEAVY = Font.new(RUBIK, Enum.FontWeight.Heavy)
local BOLD = Font.new(RUBIK, Enum.FontWeight.Bold)
local function hex(h: string): Color3
	return Color3.fromHex(h)
end
local WHITE, GOLD, MUTED, INK = hex("F4F6F9"), hex("FFC83D"), hex("A9B2BF"), hex("1A1A1D")
local NAVY, NAVY_HI, CARD = hex("262629"), hex("39393C"), hex("2B2B2F")
local SILVER, BRONZE = hex("C9D2DE"), hex("D9935A")
local CAP_R = "rbxassetid://130377997107460"
local SHADOW = "rbxassetid://121253415859134"
-- Pictures come from Shared/Config/ArenaIcons at run time (Util/ArenaArt): every "Picture" / "Medal" / "Badge" slot here
-- is hidden until its id is in.
local CENTRE = Vector2.new(0.5, 0.5)

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local i = Instance.new(class)
	for k, v in props do
		(i :: any)[k] = v
	end
	if parent then
		i.Parent = parent
	end
	return i
end

local function text(parent: Instance, name: string, s: string, size: number, color: Color3, props: { [string]: any }?): TextLabel
	local t = make("TextLabel", {
		Name = name,
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size + 6),
		Text = s,
		FontFace = HEAVY,
		TextSize = size,
		TextColor3 = color,
		ZIndex = 4,
	}, parent)
	for k, v in props or {} do
		(t :: any)[k] = v
	end
	return t
end

local function list(parent: Instance, gap: number, dir: Enum.FillDirection?, h: Enum.HorizontalAlignment?): UIListLayout
	return make("UIListLayout", {
		FillDirection = dir or Enum.FillDirection.Horizontal,
		HorizontalAlignment = h or Enum.HorizontalAlignment.Left,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, gap),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, parent)
end

for _, name in { "ArenaTopBar", "ArenaRespawn", "ArenaBoard", "ArenaKill", "ArenaResults" } do
	local old = Match:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
local oldTemplates = Templates:FindFirstChild("Arena")
if oldTemplates then
	oldTemplates:Destroy()
end
local T = make("Folder", { Name = "Arena" }, Templates)

-- The crown: a base and three points, flat gold -----------------------------------------------
local crown = make("Frame", { Name = "Crown", AnchorPoint = CENTRE, Size = UDim2.fromOffset(26, 20), BackgroundTransparency = 1, ZIndex = 8 }, T)
make("UIAspectRatioConstraint", { AspectRatio = 1.3 }, crown)
make("ImageLabel", { Name = "Picture", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 8, Visible = false }, crown)
make("Frame", {
	Name = "Base",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.fromScale(0.5, 1),
	Size = UDim2.fromScale(0.82, 0.36),
	BackgroundColor3 = GOLD,
	BorderSizePixel = 0,
	ZIndex = 8,
}, crown)
for i, x in { 0.16, 0.5, 0.84 } do
	local mid = i == 2
	make("UIAspectRatioConstraint", {}, make("Frame", {
		Name = "Point" .. i,
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(x, if mid then 0.46 else 0.54),
		Size = UDim2.fromScale(1, if mid then 0.62 else 0.46),
		SizeConstraint = Enum.SizeConstraint.RelativeYY,
		Rotation = 45,
		BackgroundColor3 = GOLD,
		BorderSizePixel = 0,
		ZIndex = 8,
	}, crown))
end

-- Top bar ---------------------------------------------------------------------------------------
local topBar = Match.TopBar:Clone()
topBar.Name = "ArenaTopBar"
topBar.Enabled = false -- (every match mounts these screens; the arena's controllers switch them on)
local root = topBar.Root
root.Shadow:Destroy()
local bar = root.Bar
bar.AllyTeam:Destroy()
bar.EnemyTeam:Destroy()
bar.UIListLayout.Padding = UDim.new(0, 8)
bar.Centre.LayoutOrder = 2
local timer = bar.Centre.Timer
timer.Clock.Time.Text = "6:00"
timer.Info.Text = "STAGE 1"
for order, name in { "Left", "", "Right" } do
	if name ~= "" then
		local side = make("Frame", {
			Name = name,
			LayoutOrder = order,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, 80),
			BackgroundTransparency = 1,
		}, bar)
		list(side, 6, nil, if name == "Left" then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left)
	end
end
-- POWER READY: a small plate hanging under the clock
local hint = make("CanvasGroup", {
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 86),
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.fromOffset(0, 30),
	BackgroundColor3 = NAVY,
	BackgroundTransparency = 0.08,
	BorderSizePixel = 0,
	Visible = false,
}, root)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, hint)
make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, hint)
list(hint, 8)
make("UIScale", { Name = "Pop" }, hint)
make("ImageLabel", { Name = "Picture", LayoutOrder = 0, Size = UDim2.fromOffset(22, 22), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Visible = false }, hint)
text(hint, "Label", "POWER READY", 15, GOLD, { LayoutOrder = 1 })
text(hint, "When", "ON RESPAWN", 15, MUTED, { LayoutOrder = 2, FontFace = BOLD })
topBar.Parent = Match

local card = Templates.TopBar.Player:Clone()
card.Name = "Card"
card.Size = UDim2.fromOffset(70, 70)
card.Cell.BackgroundColor3 = CARD
card.Cell.Headshot.Size = UDim2.fromOffset(62, 62)
card.Cell.Headshot.Position = UDim2.new(0.5, 0, 1, -6)
-- the kills, on a dark foot
local foot = make("Frame", {
	Name = "Foot",
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 24),
	BackgroundColor3 = hex("06080C"),
	BackgroundTransparency = 0.25,
	BorderSizePixel = 0,
	ZIndex = 3,
}, card.Cell)
make("UIScale", { Name = "Pop" }, text(foot, "Kills", "0", 19, WHITE, { Size = UDim2.fromScale(1, 1), AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), AutomaticSize = Enum.AutomaticSize.None, ZIndex = 4 }))
-- yours: a bright strip over the cell
make("Frame", {
	Name = "Mine",
	Size = UDim2.new(1, 0, 0, 5),
	BackgroundColor3 = hex("3FE0F2"),
	BorderSizePixel = 0,
	ZIndex = 5,
	Visible = false,
}, card.Cell)
local cardCrown = crown:Clone()
cardCrown.Position = UDim2.new(0.5, 0, 0, -6)
cardCrown.Visible = false
cardCrown.Parent = card
card.Parent = T

-- Respawn ------------------------------------------------------------------------------------------
local respawn = make("ScreenGui", {
	Name = "ArenaRespawn",
	Enabled = false,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	DisplayOrder = 12,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)
respawn:SetAttribute("FitCanvas", "Canvas")
local rc = make("Frame", { Name = "Canvas", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, respawn)
rc:SetAttribute("FitCanvas", true)
rc:SetAttribute("PhoneBoost", 1.6)
rc:SetAttribute("TabletBoost", 1.2)
make("UIScale", { Name = "Fit" }, rc)
local holder = make("Frame", {
	Name = "Holder",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 126),
	Size = UDim2.fromOffset(900, 72),
	BackgroundTransparency = 1,
}, rc)
holder:SetAttribute("PhonePosition", UDim2.new(0.5, 0, 0, 8))
holder:SetAttribute("TabletPosition", UDim2.new(0.5, 0, 0, 116))
make("UIScale", { Name = "Pop" }, holder)
local strip = Match.DeathScreen.Canvas.KilledBy.Strip:Clone()
strip.Position = UDim2.fromScale(0.5, 0.5)
strip.HP:Destroy()
strip.Gap3.Size = UDim2.fromOffset(22, 2)
strip.Team.Kicker.Text = "ELIMINATED BY"
-- the way in has nobody to name
local title = make("Frame", { Name = "Title", AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 72), BackgroundTransparency = 1, LayoutOrder = -1, Visible = false }, strip)
make("UIPadding", { PaddingLeft = UDim.new(0, 26), PaddingRight = UDim.new(0, 26) }, title)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, title)
make("ImageLabel", { Name = "Picture", Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, Visible = false }, title)
text(title, "Label", "PICK A POWER", 28, WHITE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
local count = make("Frame", { Name = "Count", Size = UDim2.fromOffset(112, 72), BackgroundColor3 = NAVY_HI, BorderSizePixel = 0, LayoutOrder = 999 }, strip)
text(count, "Value", "3", 34, WHITE, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), AutomaticSize = Enum.AutomaticSize.X })
text(count, "Unit", "RESPAWN", 13, MUTED, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 46), FontFace = BOLD })
strip.Parent = holder
respawn.Parent = Match

-- Leaderboard ----------------------------------------------------------------------------------------
local W = 1120
local ROW_H = 42
local COLS = { K = 600, D = 690, A = 770 }
local BUILD_X = 860
local board = Match.Scoreboard:Clone()
board.Name = "ArenaBoard"
board.Enabled = false
local panel = board.Canvas.Panel
panel.Size = UDim2.fromOffset(W, 0)
local top = panel.Top
top.Size = UDim2.fromOffset(W, 56)
top.Title.Text = "LEADERBOARD"
top.Round.Text = "STAGE 1 OF 6"
top.Score:Destroy()
text(top, "Map", "BIG ARENA", 15, MUTED, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -20, 0.5, 2), FontFace = BOLD })
local head = make("Frame", { Name = "Head", LayoutOrder = 1, Size = UDim2.fromOffset(W, 24), BackgroundTransparency = 1 }, panel)
for label, x in { KILLS = COLS.K, DEATHS = COLS.D, ASSISTS = COLS.A } do
	text(head, label, label, 12, MUTED, { AnchorPoint = CENTRE, Position = UDim2.new(0, x, 0.5, 0), FontFace = BOLD })
end
text(head, "POWERS", "POWERS", 12, MUTED, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, BUILD_X, 0.5, 0), FontFace = BOLD })
board.Parent = Match

local row = Templates.Scoreboard.Row:Clone()
row.Name = "Row"
row.Size = UDim2.fromOffset(W, ROW_H)
local body = row.Body
body.Cell.Position = UDim2.fromOffset(108, 0)
body.Cell.Size = UDim2.fromOffset(ROW_H, ROW_H)
body.Cell.BackgroundColor3 = CARD
body.NameLine.Position = UDim2.new(0, 108 + ROW_H + 14, 0.5, 0)
body.NameLine.Shard:Destroy()
-- the place on a slanted block, like the top bar's: gold, silver, bronze, then plain
make("Frame", { Name = "Block", Size = UDim2.fromOffset(52, ROW_H), BackgroundColor3 = NAVY_HI, BorderSizePixel = 0, ZIndex = 2 }, body)
make("ImageLabel", { Name = "BlockCap", Position = UDim2.fromOffset(52, 0), Size = UDim2.fromOffset(15, ROW_H), BackgroundTransparency = 1, Image = CAP_R, ImageColor3 = NAVY_HI, ZIndex = 2 }, body)
text(body, "Place", "1", 18, WHITE, { AnchorPoint = CENTRE, Position = UDim2.new(0, 30, 0.5, 0), ZIndex = 4 })
local rowCrown = crown:Clone()
rowCrown.Position = UDim2.new(0, 84, 0.5, 0)
rowCrown.Visible = false
rowCrown.Parent = body
local mine = make("Frame", { Name = "Mine", Size = UDim2.new(0, 5, 1, 0), BackgroundColor3 = hex("3FE0F2"), BorderSizePixel = 0, ZIndex = 5, Visible = false }, body)
mine.Position = UDim2.fromOffset(0, 0)
for i, x in { COLS.K, COLS.D, COLS.A } do
	body["Stat" .. i].Position = UDim2.new(0, x, 0.5, 0)
end
body.Stat1.TextColor3 = GOLD
body.Stat1.TextSize = 24
body.Stat4:Destroy()
body.Build.Position = UDim2.new(0, BUILD_X, 0.5, 0)
row.Parent = T
local chip = Templates.Scoreboard.Chip:Clone()
chip.Size = UDim2.fromOffset(34, 34)
chip.Parent = T

-- Your kills ----------------------------------------------------------------------------------------
local kill = make("ScreenGui", {
	Name = "ArenaKill",
	Enabled = false,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.None,
	DisplayOrder = 7,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)
kill:SetAttribute("FitCanvas", "Canvas")
-- two soft edges that flash on a kill
for _, side in { "Left", "Right" } do
	local left = side == "Left"
	local edge = make("Frame", {
		Name = "Edge" .. side,
		AnchorPoint = Vector2.new(if left then 0 else 1, 0),
		Position = UDim2.fromScale(if left then 0 else 1, 0),
		Size = UDim2.fromScale(0.16, 1),
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, kill)
	make("UIGradient", {
		Transparency = NumberSequence.new(if left then 0 else 1, if left then 1 else 0),
	}, edge)
end
local kc = make("Frame", { Name = "Canvas", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, kill)
kc:SetAttribute("FitCanvas", true)
kc:SetAttribute("PhoneBoost", 1.5)
kc:SetAttribute("TabletBoost", 1.2)
make("UIScale", { Name = "Fit" }, kc)
-- the word over the kill pop (UI.Match.KillFeed): DOUBLE, TRIPLE ... with a slash either side
local word = make("CanvasGroup", {
	Name = "Word",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.632),
	Size = UDim2.fromOffset(700, 70),
	BackgroundTransparency = 1,
	GroupTransparency = 1,
	Visible = false,
}, kc)
make("UIScale", { Name = "Pop" }, word)
list(word, 16, nil, Enum.HorizontalAlignment.Center)
for order, name in { "SlashL", "", "SlashR" } do
	if name ~= "" then
		local slash = make("ImageLabel", {
			Name = name,
			LayoutOrder = order,
			Size = UDim2.fromOffset(46, 18),
			BackgroundTransparency = 1,
			Image = Plates.slant.image,
			ScaleType = Enum.ScaleType.Slice,
			SliceCenter = Plates.slant.slice,
			SliceScale = 0.2,
			ImageColor3 = GOLD,
		}, word)
		slash.Rotation = 0
	end
end
text(word, "Label", "DOUBLE", 46, WHITE, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 56) })
make("UIStroke", { Color = hex("06080C"), Thickness = 2.5, Transparency = 0.25 }, word.Label)
make("ImageLabel", {
	Name = "Medal",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 0.632, -34),
	Size = UDim2.fromOffset(128, 128),
	BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	ImageTransparency = 1,
	Visible = false,
}, kc)
make("UIScale", { Name = "Pop" }, kc.Medal)
-- the lead changing hands: a strip under the top bar
local lead = make("CanvasGroup", {
	Name = "Lead",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 132),
	AutomaticSize = Enum.AutomaticSize.X,
	Size = UDim2.fromOffset(0, 56),
	BackgroundColor3 = NAVY,
	BorderSizePixel = 0,
	GroupTransparency = 1,
	Visible = false,
}, kc)
lead:SetAttribute("PhonePosition", UDim2.new(0.5, 0, 0, 150))
make("UICorner", { CornerRadius = UDim.new(0, 8) }, lead)
make("UIScale", { Name = "Pop" }, lead)
list(lead, 0)
local leadBlock = make("Frame", { Name = "Block", LayoutOrder = 1, Size = UDim2.fromOffset(78, 56), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, lead)
local leadCrown = crown:Clone()
leadCrown.Size = UDim2.fromOffset(38, 30)
leadCrown.Position = UDim2.fromScale(0.5, 0.5)
for _, d in leadCrown:GetDescendants() do
	if d:IsA("Frame") then
		d.BackgroundColor3 = INK
	end
end
leadCrown.Parent = leadBlock
make("ImageLabel", { Name = "Cap", LayoutOrder = 2, Size = UDim2.fromOffset(22, 56), BackgroundTransparency = 1, Image = CAP_R, ImageColor3 = GOLD }, lead)
local leadText = make("Frame", { Name = "Text", LayoutOrder = 3, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 56), BackgroundTransparency = 1 }, lead)
make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 24) }, leadText)
text(leadText, "Label", "YOU LEAD", 24, WHITE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5) })
kill.Parent = Match

-- The end: over the winners' cutscene, then the next map ------------------------------------------------------
local res = make("ScreenGui", {
	Name = "ArenaResults",
	Enabled = false,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	DisplayOrder = 16,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)
res:SetAttribute("FitCanvas", "Canvas")
local dim = make("Frame", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("06080C"), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 0 }, res)
dim:SetAttribute("Bleed", true)
-- the winners stay bright; only the top and the foot darken behind the words
for _, side in { "ShadeTop", "ShadeFoot" } do
	local atTop = side == "ShadeTop"
	local shade = make("Frame", {
		Name = side,
		AnchorPoint = Vector2.new(0, if atTop then 0 else 1),
		Position = UDim2.fromScale(0, if atTop then 0 else 1),
		Size = UDim2.fromScale(1, if atTop then 0.3 else 0.42),
		BackgroundColor3 = hex("06080C"),
		BorderSizePixel = 0,
		ZIndex = 0,
	}, res)
	make("UIGradient", {
		Rotation = 90,
		Transparency = NumberSequence.new(if atTop then 0.25 else 1, if atTop then 1 else 0.1),
	}, shade)
end
local c = make("Frame", { Name = "Canvas", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, res)
c:SetAttribute("FitCanvas", true)
c:SetAttribute("PhoneBoost", 1.3)
c:SetAttribute("TabletBoost", 1.15)
make("UIScale", { Name = "Fit" }, c)

local page = make("Frame", { Name = "Results", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, c)
-- the headline: a crown, who won, with how many
local headline = make("CanvasGroup", { Name = "Headline", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 34), Size = UDim2.fromOffset(1300, 170), BackgroundTransparency = 1 }, page)
make("UIScale", { Name = "Pop" }, headline)
make("ImageLabel", {
	Name = "Rays",
	AnchorPoint = CENTRE,
	Position = UDim2.new(0.5, 0, 0, 100),
	Size = UDim2.fromOffset(1100, 420),
	BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	ZIndex = 0,
	Visible = false,
}, page)
local bigCrown = crown:Clone()
bigCrown.Size = UDim2.fromOffset(70, 54)
bigCrown.Position = UDim2.new(0.5, 0, 0, 32)
bigCrown.Parent = headline
local title = text(headline, "Title", "PLAYER WINS", 72, GOLD, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64) })
make("UIStroke", { Color = hex("06080C"), Thickness = 3, Transparency = 0.3 }, title)
text(headline, "Kills", "12 KILLS", 24, WHITE, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 140) })

-- the three plates under them: second, first (bigger), third
local three = make("Frame", { Name = "Three", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -172), Size = UDim2.fromOffset(1400, 130), BackgroundTransparency = 1 }, page)
for _, spec in { { 1, 0.5, 460, 118, GOLD }, { 2, 0.155, 390, 96, SILVER }, { 3, 0.845, 390, 96, BRONZE } } do
	local place, x, w, h, color = spec[1], spec[2], spec[3], spec[4], spec[5]
	local f = make("CanvasGroup", {
		Name = "Place" .. place,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(x, 1),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = NAVY,
		BorderSizePixel = 0,
		Visible = false,
	}, three)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, f)
	make("UIScale", { Name = "Pop" }, f)
	local block = make("Frame", { Name = "Block", Size = UDim2.fromOffset(h * 0.72, h), BackgroundColor3 = color, BorderSizePixel = 0 }, f)
	text(block, "Place", tostring(place), if place == 1 then 54 else 42, INK, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5) })
	make("ImageLabel", { Name = "Badge", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 5, Visible = false }, block)
	make("ImageLabel", { Name = "Cap", Position = UDim2.fromOffset(h * 0.72, 0), Size = UDim2.fromOffset(h * 0.34, h), BackgroundTransparency = 1, Image = CAP_R, ImageColor3 = color, ZIndex = 2 }, f)
	local portrait = make("ImageLabel", {
		Name = "Portrait",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, h * 0.95, 1, 0),
		Size = UDim2.fromOffset(h - 8, h - 8),
		BackgroundTransparency = 1,
		ZIndex = 1,
	}, f)
	portrait.Image = ""
	local textX = h * 0.95 + h + 4
	text(f, "PlayerName", "PLAYER", if place == 1 then 28 else 22, WHITE, {
		Position = UDim2.new(0, textX, 0.5, if place == 1 then -38 else -31),
		Size = UDim2.new(1, -textX - 12, 0, 32),
		AutomaticSize = Enum.AutomaticSize.None,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	text(f, "Kills", "0 KILLS", if place == 1 then 24 else 19, color, {
		Position = UDim2.new(0, textX, 0.5, 2),
	})
end
local you = make("Frame", {
	Name = "You",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -106),
	Size = UDim2.fromOffset(760, 52),
	BackgroundColor3 = NAVY,
	BorderSizePixel = 0,
}, page)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, you)
make("Frame", { Name = "Mine", Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = hex("3FE0F2"), BorderSizePixel = 0, ZIndex = 3 }, you)
text(you, "Label", "YOU CAME 4TH", 22, WHITE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 26, 0.5, 0) })
text(you, "Line", "0 KILLS  ·  0 DEATHS  ·  0 ASSISTS", 17, MUTED, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), FontFace = BOLD })

local nextUp = make("Frame", { Name = "NextMap", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.46), Size = UDim2.fromOffset(1200, 620), BackgroundTransparency = 1, Visible = false }, c)
text(nextUp, "Title", "NEXT MAP", 54, WHITE, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0) })
local maps = make("Frame", { Name = "Maps", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 100), Size = UDim2.fromOffset(1100, 400), BackgroundTransparency = 1 }, nextUp)
list(maps, 28, nil, Enum.HorizontalAlignment.Center)
local mapCard = make("ImageButton", {
	Name = "MapCard",
	Size = UDim2.fromOffset(520, 350),
	BackgroundTransparency = 1,
	AutoButtonColor = false,
	Image = Plates.cut1.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.cut1.slice,
	SliceScale = 0.6,
	ImageColor3 = NAVY,
}, T)
make("UIScale", { Name = "Pop" }, mapCard)
local pic = make("ImageLabel", { Name = "Picture", Position = UDim2.fromOffset(10, 10), Size = UDim2.new(1, -20, 1, -80), BackgroundColor3 = NAVY_HI, BorderSizePixel = 0, ScaleType = Enum.ScaleType.Crop, ZIndex = 2 }, mapCard)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, pic)
text(mapCard, "MapName", "BIG ARENA", 28, WHITE, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 22, 1, -18) })
text(mapCard, "Mode", "FREE FOR ALL", 16, MUTED, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -22, 1, -22), FontFace = BOLD })

local footBar = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(700, 60), BackgroundTransparency = 1 }, c)
list(footBar, 26, nil, Enum.HorizontalAlignment.Center)
text(footBar, "Next", "NEXT MATCH IN 25", 22, MUTED, { LayoutOrder = 1, FontFace = BOLD })
local leave = make("TextButton", { Name = "Leave", LayoutOrder = 2, Size = UDim2.fromOffset(170, 56), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, footBar)
local face = make("ImageLabel", {
	Name = "Face",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = Plates.cut1.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.cut1.slice,
	SliceScale = 0.5,
	ImageColor3 = NAVY_HI,
}, leave)
make("UIScale", { Name = "Pop" }, face)
text(face, "Label", "LEAVE", 22, WHITE, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.48) })
res.Parent = Match

return "arena ui built"
