-- Builds the arena's screens (vault/01 Design/Arena Mode Plan.md) under StarterPlayerScripts.UI. Studio owns them once
-- built; this is their backup. Run in Studio edit mode; it replaces the old ones. Needs the TopBar, Scoreboard and
-- DeathScreen that are already there: the pieces are cloned from them so the arena looks like the rest of the match.
--   Match.ArenaTopBar    the timer, one row of square player cards, POWER READY   <- ArenaHudController
--   Match.ArenaRespawn   who eliminated you and the count, over the power cards; the ELIMINATED card without them
--   Match.ArenaLeave     LOBBY, beside the settings button
--   Match.ArenaBoard     hold Tab: one list, best first                            <- ArenaBoardController
--   Match.ArenaKill      your kills: the multi-kill word, the edge flash, the lead changing hands
--   Match.ArenaResults   over the winners' cutscene: who won, the top three, your line
--   Templates.Arena      Card, Crown, Row, Chip
--   ServerStorage.LobbyUI.ArenaVote   the next map's vote, in the lobby            <- Lobby ArenaVoteController
--   ServerStorage.LobbyUI.PlayMenu    the JOIN hero over the duel tiles, which move into one row   <- PlayMenuController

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
-- (the duel bar's two sides stay for team deathmatch, hidden in a free-for-all)
for _, name in { "AllyTeam", "EnemyTeam" } do
	local team = bar[name]
	team.Visible = false
	for _, p in team.Body.Players:GetChildren() do
		if p:IsA("GuiObject") then
			p:Destroy()
		end
	end
end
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
-- a duel search running on while you play, under that
local queue = hint:Clone()
queue.Name = "Queue"
queue.Position = UDim2.new(0.5, 0, 0, 122)
queue.Picture:Destroy()
queue.Label.Text = "1V1"
queue.Label.TextColor3 = WHITE
queue.When.Text = "FINDING PLAYERS 0:00"
queue.Parent = root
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
-- eliminated with no power to pick: who did it, with what, and back in (or back to the lobby)
local EW = 660
local elim = make("Frame", { Name = "Elim", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -54), Size = UDim2.fromOffset(EW, 222), BackgroundTransparency = 1, Visible = false }, rc)
elim:SetAttribute("PhonePosition", UDim2.new(0.5, 0, 1, -14))
make("UIScale", { Name = "Pop" }, elim)
local eCard = make("CanvasGroup", { Name = "Card", Position = UDim2.fromOffset(0, 32), Size = UDim2.fromOffset(EW, 122), BackgroundColor3 = NAVY, BorderSizePixel = 0 }, elim)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, eCard)
local eCell = make("Frame", { Name = "Cell", Size = UDim2.fromOffset(122, 122), BackgroundColor3 = hex("8E2F36"), BorderSizePixel = 0 }, eCard)
make("ImageLabel", { Name = "Cap", Position = UDim2.fromOffset(122, 0), Size = UDim2.fromOffset(34, 122), BackgroundTransparency = 1, Image = CAP_R, ImageColor3 = hex("8E2F36") }, eCard)
make("ImageLabel", { Name = "Headshot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 8, 1, 0), Size = UDim2.fromOffset(108, 108), BackgroundTransparency = 1, ZIndex = 3 }, eCell)
text(eCard, "By", "BY", 16, MUTED, { Position = UDim2.fromOffset(170, 24), FontFace = BOLD })
text(eCard, "Killer", "PLAYER", 30, WHITE, { Position = UDim2.fromOffset(170, 42), Size = UDim2.fromOffset(240, 36), AutomaticSize = Enum.AutomaticSize.None, TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd })
text(eCard, "Lost", "YOU LOSE 1 KILL", 17, hex("FF6B57"), { Position = UDim2.fromOffset(170, 82), FontFace = BOLD, Visible = false })
local eGun = make("Frame", { Name = "Gun", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromOffset(212, 122), BackgroundColor3 = NAVY_HI, BorderSizePixel = 0 }, eCard)
make("ImageLabel", { Name = "Cap", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromOffset(1, 0), Size = UDim2.fromOffset(34, 122), Rotation = 180, BackgroundTransparency = 1, Image = CAP_R, ImageColor3 = NAVY_HI }, eGun)
make("ImageLabel", { Name = "Weapon", AnchorPoint = CENTRE, Position = UDim2.new(0.5, -8, 0, 50), Size = UDim2.fromOffset(176, 68), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 3 }, eGun)
text(eGun, "GunName", "PHANTOM", 17, WHITE, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, -8, 1, -12), FontFace = BOLD })
make("ImageLabel", { Name = "HeadIcon", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 8), Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Visible = false }, eGun)
local ribbon = make("Frame", { Name = "Ribbon", AnchorPoint = CENTRE, Position = UDim2.fromOffset(146, 30), Size = UDim2.fromOffset(306, 54), Rotation = -3, BackgroundTransparency = 1, ZIndex = 6 }, elim)
make("UIScale", { Name = "Pop" }, ribbon)
make("ImageLabel", {
	Name = "Plate",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = Plates.slant.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.slant.slice,
	SliceScale = 0.45,
	ImageColor3 = hex("FF4D5E"),
	ZIndex = 6,
}, ribbon)
make("ImageLabel", { Name = "Picture", AnchorPoint = CENTRE, Position = UDim2.new(0, 46, 0.5, -1), Size = UDim2.fromOffset(44, 44), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 7, Visible = false }, ribbon)
text(ribbon, "Label", "ELIMINATED", 31, WHITE, { AnchorPoint = CENTRE, Position = UDim2.new(0.5, 26, 0.5, -1), ZIndex = 7 })
for _, spec in { { "Lobby", 0, 204, "LOBBY" }, { "Respawn", 214, EW - 214, "RESPAWN" } } do
	local b = make("TextButton", { Name = spec[1], AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, spec[2], 1, 0), Size = UDim2.fromOffset(spec[3], 58), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, elim)
	local f = make("CanvasGroup", { Name = "Face", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = if spec[1] == "Lobby" then NAVY else hex("1A1A1D"), BorderSizePixel = 0 }, b)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, f)
	make("UIScale", { Name = "Pop" }, f)
	make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = if spec[1] == "Lobby" then NAVY_HI else GOLD, BorderSizePixel = 0, ZIndex = 1 }, f)
	local words = make("Frame", { Name = "Words", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, f)
	list(words, 12, nil, Enum.HorizontalAlignment.Center)
	make("ImageLabel", { Name = "Picture", LayoutOrder = 1, Size = UDim2.fromOffset(30, 30), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Visible = false }, words)
	text(words, "Label", spec[4], 25, WHITE, { LayoutOrder = 2 })
	local chipBox = make("Frame", { Name = "Key", LayoutOrder = 3, Size = UDim2.fromOffset(if spec[1] == "Lobby" then 34 else 84, 32), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 4 }, words)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, chipBox)
	text(chipBox, "Label", "L", 17, INK, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
	if spec[1] == "Lobby" then
		chipBox:SetAttribute("KeyAction", "RangeLeave")
	else
		chipBox:SetAttribute("KeyText", "SPACE")
		chipBox:SetAttribute("KeyGamepad", "ButtonA")
	end
end
respawn.Parent = Match

-- LOBBY, beside the settings button (desktop; a phone keeps the round one in its row)
local oldLeave = Match:FindFirstChild("ArenaLeave")
if oldLeave then
	oldLeave:Destroy()
end
local leaveGui = make("ScreenGui", {
	Name = "ArenaLeave",
	Enabled = false,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets,
	DisplayOrder = 32,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)
local lobbyBtn = make("TextButton", { Name = "Lobby", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, 0), Size = UDim2.fromOffset(134, 44), BackgroundTransparency = 1, Text = "", AutoButtonColor = false }, leaveGui)
local lobbyFace = make("CanvasGroup", { Name = "Face", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("121215"), BackgroundTransparency = 0.08, BorderSizePixel = 0 }, lobbyBtn)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, lobbyFace)
make("UIScale", { Name = "Pop" }, lobbyFace)
make("Frame", { Name = "Fill", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0, 0, 0, 4), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 5 }, lobbyFace)
local lobbyWords = make("Frame", { Name = "Words", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3 }, lobbyFace)
list(lobbyWords, 7, nil, Enum.HorizontalAlignment.Center)
make("ImageLabel", { Name = "Picture", LayoutOrder = 1, Size = UDim2.fromOffset(24, 24), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4, Visible = false }, lobbyWords)
text(lobbyWords, "Label", "LOBBY", 18, WHITE, { LayoutOrder = 2 })
local lobbyKey = make("Frame", { Name = "Key", LayoutOrder = 3, Size = UDim2.fromOffset(26, 26), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 4 }, lobbyWords)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, lobbyKey)
text(lobbyKey, "Label", "L", 16, INK, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
lobbyKey:SetAttribute("KeyAction", "RangeLeave")
leaveGui.Parent = Match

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
-- team deathmatch: each side's list has a head with its total
local teamHead = make("Frame", { Name = "TeamHead", Size = UDim2.fromOffset(W, 34), BackgroundColor3 = hex("3FE0F2"), BorderSizePixel = 0 }, T)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, teamHead)
text(teamHead, "Label", "YOUR TEAM", 18, INK, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 20, 0.5, 0) })
text(teamHead, "Score", "0", 24, INK, { AnchorPoint = CENTRE, Position = UDim2.new(0, COLS.K, 0.5, 0) })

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
-- everything that flies (sparks, the skull on its way to your card) is drawn here at run time
make("Frame", { Name = "Fx", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 6 }, kill)
-- the word over the kill pop (UI.Match.KillFeed): a dark strip wipes open, the medal slams on its left end, the letters
-- drop on one by one (the letters themselves are made at run time: Util/ArenaCombo)
local combo = make("Frame", {
	Name = "Combo",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.628),
	Size = UDim2.fromOffset(900, 110),
	BackgroundTransparency = 1,
	Visible = false,
}, kc)
make("UIScale", { Name = "Pop" }, combo)
make("ImageLabel", {
	Name = "Rays",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(760, 290),
	BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	ImageTransparency = 1,
	ZIndex = 1,
}, combo)
make("ImageLabel", {
	Name = "Strip",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(0, 66),
	BackgroundTransparency = 1,
	Image = Plates.slant.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.slant.slice,
	SliceScale = 0.6,
	ImageColor3 = NAVY,
	ImageTransparency = 0.04,
	ZIndex = 2,
}, combo)
for _, side in { "L", "R" } do
	make("ImageLabel", {
		Name = "Edge" .. side,
		AnchorPoint = CENTRE,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(26, 66),
		BackgroundTransparency = 1,
		Image = Plates.slant.image,
		ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Plates.slant.slice,
		SliceScale = 0.6,
		ImageColor3 = GOLD,
		ZIndex = 3,
	}, combo)
end
make("Frame", { Name = "Letters", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 5 }, combo)
local medal = make("ImageLabel", {
	Name = "Medal",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(118, 118),
	BackgroundTransparency = 1,
	ScaleType = Enum.ScaleType.Fit,
	ImageTransparency = 1,
	ZIndex = 7,
	Visible = false,
}, combo)
make("UIScale", { Name = "Pop" }, medal)
make("ImageLabel", { Name = "Wave", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, ImageTransparency = 1, ZIndex = 4 }, combo)
-- the run you are on: a flame, how many, and the time left for the next kill, beside the kill pop
local run = make("Frame", {
	Name = "Run",
	AnchorPoint = CENTRE,
	Position = UDim2.new(0.5, 158, 0.7315, 0),
	Size = UDim2.fromOffset(136, 58),
	BackgroundTransparency = 1,
	Visible = false,
}, kc)
make("UIScale", { Name = "Pop" }, run)
make("ImageLabel", {
	Name = "Plate",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = Plates.slant.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.slant.slice,
	SliceScale = 0.5,
	ImageColor3 = NAVY,
	ImageTransparency = 0.04,
}, run)
make("ImageLabel", { Name = "Flame", AnchorPoint = CENTRE, Position = UDim2.new(0, 34, 0.5, -3), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 3 }, run)
local times = text(run, "Times", "×2", 34, GOLD, { AnchorPoint = CENTRE, Position = UDim2.new(0, 90, 0.5, -3), ZIndex = 4 })
make("UIScale", { Name = "Pop" }, times)
local runTrack = make("Frame", { Name = "Track", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.fromOffset(98, 6), BackgroundColor3 = hex("06080C"), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 4 }, run)
make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("FF6B57"), BorderSizePixel = 0, ZIndex = 5 }, runTrack)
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

-- The end: over the winners' cutscene ------------------------------------------------------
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
local three = make("Frame", { Name = "Three", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -236), Size = UDim2.fromOffset(1400, 130), BackgroundTransparency = 1 }, page)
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
	Position = UDim2.new(0.5, 0, 1, -172),
	Size = UDim2.fromOffset(760, 52),
	BackgroundColor3 = NAVY,
	BorderSizePixel = 0,
}, page)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, you)
make("Frame", { Name = "Mine", Size = UDim2.new(0, 6, 1, 0), BackgroundColor3 = hex("3FE0F2"), BorderSizePixel = 0, ZIndex = 3 }, you)
text(you, "Label", "YOU CAME 4TH", 22, WHITE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 26, 0.5, 0) })
text(you, "Line", "0 KILLS  ·  0 DEATHS  ·  0 ASSISTS", 17, MUTED, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -24, 0.5, 0), FontFace = BOLD })

-- what the match paid: coins, the level bar, the gun that gained most (server: ArenaPayService; hidden until it lands)
local pay = make("CanvasGroup", {
	Name = "Pay",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -106),
	Size = UDim2.fromOffset(760, 56),
	BackgroundColor3 = NAVY,
	BorderSizePixel = 0,
	Visible = false,
}, page)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, pay)
make("UIScale", { Name = "Pop" }, pay)
make("ImageLabel", { Name = "Coin", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 22, 0.5, 0), Size = UDim2.fromOffset(34, 34), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4 }, pay)
text(pay, "Coins", "+0", 26, GOLD, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 64, 0.5, 0) })
text(pay, "Level", "LV 1", 18, WHITE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 178, 0.5, 0) })
local payTrack = make("Frame", { Name = "Track", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 246, 0.5, 0), Size = UDim2.fromOffset(176, 10), BackgroundColor3 = hex("06080C"), BackgroundTransparency = 0.3, BorderSizePixel = 0, ZIndex = 4 }, pay)
make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = hex("3FE0F2"), BorderSizePixel = 0, ZIndex = 5 }, payTrack)
text(pay, "Xp", "+0 XP", 18, WHITE, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 434, 0.5, 0) })
text(pay, "Extra", "", 16, GOLD, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -22, 0.5, 0), FontFace = BOLD })

local footBar = make("Frame", { Name = "Foot", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(700, 60), BackgroundTransparency = 1 }, c)
list(footBar, 26, nil, Enum.HorizontalAlignment.Center)
text(footBar, "Next", "MAP VOTE IN 12", 22, MUTED, { LayoutOrder = 1, FontFace = BOLD })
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

-- The map vote, in the lobby ------------------------------------------------------------------------------------
local LobbyUI = game:GetService("ServerStorage").LobbyUI
local oldVote = LobbyUI:FindFirstChild("ArenaVote")
if oldVote then
	oldVote:Destroy()
end
local vote = make("ScreenGui", {
	Name = "ArenaVote",
	Enabled = false,
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	DisplayOrder = 32,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, nil)
vote:SetAttribute("FitCanvas", "Canvas")
local vc = make("Frame", { Name = "Canvas", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, vote)
vc:SetAttribute("FitCanvas", true)
vc:SetAttribute("DesktopBoost", 1.15)
vc:SetAttribute("PhoneBoost", 1.5)
vc:SetAttribute("TabletBoost", 1.25)
make("UIScale", { Name = "Fit" }, vc)
local VW, BAR = 1030, 54
local vPanel = make("Frame", {
	Name = "Panel",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 76),
	Size = UDim2.fromOffset(VW, 280),
	BackgroundTransparency = 1,
}, vc)
make("UIScale", { Name = "Pop" }, vPanel)
-- the bar: a gold slanted tab, the clock, and whether you are going
local vBar = make("CanvasGroup", { Name = "Bar", Size = UDim2.fromOffset(VW, BAR), BackgroundColor3 = NAVY, BorderSizePixel = 0 }, vPanel)
make("UICorner", { CornerRadius = UDim.new(0, 8) }, vBar)
local tab = make("Frame", { Name = "Tab", Size = UDim2.fromOffset(280, BAR), BackgroundColor3 = GOLD, BorderSizePixel = 0 }, vBar)
make("ImageLabel", { Name = "Cap", Position = UDim2.fromOffset(280, 0), Size = UDim2.fromOffset(20, BAR), BackgroundTransparency = 1, Image = CAP_R, ImageColor3 = GOLD }, vBar)
text(tab, "Title", "VOTE NEXT MAP", 27, INK, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 22, 0.5, 0) })
local vClock = make("Frame", { Name = "Clock", AnchorPoint = CENTRE, Position = UDim2.new(0.5, 10, 0.5, 0), Size = UDim2.fromOffset(120, BAR), BackgroundTransparency = 1 }, vBar)
make("UIScale", { Name = "Pop" }, vClock)
list(vClock, 8, nil, Enum.HorizontalAlignment.Center)
make("ImageLabel", { Name = "Icon", LayoutOrder = 1, Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ImageColor3 = GOLD }, vClock)
text(vClock, "Time", "12", 32, GOLD, { LayoutOrder = 2 })
text(vBar, "State", "YOU'RE IN", 19, WHITE, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -176, 0.5, 0) })
local going = make("TextButton", { Name = "Going", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(150, 42), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 3 }, vBar)
local goingFace = make("ImageLabel", {
	Name = "Face",
	AnchorPoint = CENTRE,
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	Image = Plates.cut1.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.cut1.slice,
	SliceScale = 0.45,
	ImageColor3 = NAVY_HI,
	ZIndex = 3,
}, going)
make("UIScale", { Name = "Pop" }, goingFace)
text(goingFace, "Label", "SIT OUT", 19, WHITE, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.48), ZIndex = 5 })
-- the time left
local track = make("Frame", { Name = "Track", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = hex("06080C"), BackgroundTransparency = 0.4, BorderSizePixel = 0, ZIndex = 6 }, vBar)
make("Frame", { Name = "Fill", Size = UDim2.fromScale(1, 1), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 6 }, track)
-- three maps
local vCards = make("Frame", { Name = "Cards", Position = UDim2.fromOffset(0, BAR + 14), Size = UDim2.fromOffset(VW, 206), BackgroundTransparency = 1 }, vPanel)
local CW, CH = 328, 196
for i = 1, 3 do
	local mapBtn = make("TextButton", {
		Name = "Card" .. i,
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(CW / 2 + (i - 1) * (CW + 23), CH / 2),
		Size = UDim2.fromOffset(CW, CH),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		SelectionOrder = i,
	}, vCards)
	make("UIScale", { Name = "Pop" }, mapBtn)
	local mapFace = make("CanvasGroup", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NAVY, BorderSizePixel = 0 }, mapBtn)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, mapFace)
	local picture = make("ImageLabel", { Name = "Picture", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop }, mapFace)
	make("UIScale", { Name = "Zoom" }, picture)
	local shade = make("Frame", { Name = "Shade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.62), BackgroundColor3 = hex("06080C"), BorderSizePixel = 0, ZIndex = 2 }, mapFace)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.12) }, shade)
	local flash = make("Frame", { Name = "Flash", Size = UDim2.fromScale(1, 1), BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 8 }, mapFace)
	flash.Active = false
	local key = make("Frame", { Name = "Key", Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(32, 32), BackgroundColor3 = NAVY, BackgroundTransparency = 0.05, BorderSizePixel = 0, ZIndex = 4 }, mapFace)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, key)
	key:SetAttribute("KeyText", tostring(i))
	text(key, "Label", tostring(i), 20, WHITE, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
	text(mapFace, "Mode", "FREE FOR ALL", 15, MUTED, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -46), ZIndex = 4 })
	text(mapFace, "MapName", "BIG ARENA", 28, WHITE, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 16, 1, -14), ZIndex = 4 })
	-- how many, beside the name; the voters land anywhere on the picture
	make("Frame", { Name = "FootBar", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(0, 0, 0, 7), BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 5 }, mapFace)
	local voters = make("Frame", { Name = "Voters", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 9 }, mapBtn)
	voters.Active = false
	local count = make("Frame", { Name = "Count", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -14), Size = UDim2.fromOffset(44, 36), BackgroundColor3 = NAVY, BorderSizePixel = 0, ZIndex = 4 }, mapFace)
	make("UICorner", { CornerRadius = UDim.new(0, 6) }, count)
	make("UIScale", { Name = "Pop" }, count)
	text(count, "Label", "0", 24, WHITE, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5 })
end
local tile = make("Frame", { Name = "VoterTile", AnchorPoint = CENTRE, Size = UDim2.fromOffset(52, 52), BackgroundColor3 = CARD, BorderSizePixel = 0, ZIndex = 9, Visible = false }, vPanel)
make("UICorner", { CornerRadius = UDim.new(0, 7) }, tile)
make("UIScale", { Name = "Pop" }, tile)
local tileFace = make("ImageLabel", { Name = "Portrait", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(48, 48), BackgroundTransparency = 1, ZIndex = 10 }, tile)
make("UICorner", { CornerRadius = UDim.new(0, 6) }, tileFace)
vote.Parent = LobbyUI

-- PLAY: the arena's hero, the duels in one row under it ----------------------------------------------------------
local modes = LobbyUI.PlayMenu.Canvas.Modes
for _, name in { "ArenaHero", "DuelsTitle" } do
	local old = modes:FindFirstChild(name)
	if old then
		old:Destroy()
	end
end
LobbyUI.PlayMenu.Canvas.Hint.Visible = false
modes:SetAttribute("PhonePosition", UDim2.new(0.5, 0, 0.5, 64)) -- (clear of the title)
local X0, X1, GAP = 264, 1656, 14
local hero = make("TextButton", {
	Name = "ArenaHero",
	AnchorPoint = CENTRE,
	Position = UDim2.fromOffset((X0 + X1) / 2, 314),
	Size = UDim2.fromOffset(X1 - X0, 324),
	BackgroundTransparency = 1,
	Text = "",
	AutoButtonColor = false,
	ZIndex = 2,
	SelectionOrder = -1,
}, modes)
make("UIScale", { Name = "Pop" }, hero)
local heroFace = make("CanvasGroup", { Name = "Face", Size = UDim2.fromScale(1, 1), BackgroundColor3 = NAVY, BorderSizePixel = 0, ZIndex = 2 }, hero)
local tileCorner = modes["1v1"]:FindFirstChildOfClass("UICorner")
make("UICorner", { CornerRadius = if tileCorner then tileCorner.CornerRadius else UDim.new(0, 10) }, heroFace)
local heroPicture = make("ImageLabel", { Name = "Picture", AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop }, heroFace)
make("UIScale", { Name = "Zoom" }, heroPicture)
local heroShade = make("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = hex("06080C"), BorderSizePixel = 0, ZIndex = 2 }, heroFace)
make("UIGradient", { Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.1),
	NumberSequenceKeypoint.new(0.45, 0.45),
	NumberSequenceKeypoint.new(0.75, 0.75),
	NumberSequenceKeypoint.new(1, 0.35),
}) }, heroShade)
text(heroFace, "Mode", "FREE FOR ALL", 28, MUTED, { Position = UDim2.fromOffset(44, 46) })
text(heroFace, "MapName", "BIG ARENA", 92, WHITE, { Position = UDim2.fromOffset(40, 82), ZIndex = 5 })
local heroInfo = make("Frame", { Name = "Info", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 44, 1, -40), AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 40), BackgroundTransparency = 1, ZIndex = 4 }, heroFace)
list(heroInfo, 10)
make("ImageLabel", { Name = "Clock", LayoutOrder = 1, Size = UDim2.fromOffset(32, 32), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Fit, ZIndex = 4 }, heroInfo)
text(heroInfo, "Time", "3:12 LEFT", 28, WHITE, { LayoutOrder = 2 })
text(heroInfo, "Gap", "", 8, WHITE, { LayoutOrder = 3, AutomaticSize = Enum.AutomaticSize.None, Size = UDim2.fromOffset(22, 8) })
text(heroInfo, "Count", "10 PLAYING", 28, WHITE, { LayoutOrder = 4 })
local join = make("ImageLabel", {
	Name = "Join",
	AnchorPoint = Vector2.new(1, 1),
	Position = UDim2.new(1, -40, 1, -38),
	Size = UDim2.fromOffset(350, 112),
	BackgroundTransparency = 1,
	Image = Plates.cut1.image,
	ScaleType = Enum.ScaleType.Slice,
	SliceCenter = Plates.cut1.slice,
	SliceScale = 0.8,
	ImageColor3 = GOLD,
	ZIndex = 5,
}, heroFace)
make("UIScale", { Name = "Pop" }, join)
text(join, "Label", "JOIN", 52, INK, { AnchorPoint = CENTRE, Position = UDim2.fromScale(0.5, 0.48), ZIndex = 6 })
text(modes, "DuelsTitle", "DUELS", 34, WHITE, { Position = UDim2.fromOffset(X0 + 4, 494), ZIndex = 4 })
local TILE_W = (X1 - X0 - 3 * GAP) / 4
for i, name in { "Beginner2v2", "1v1", "2v2", "3v3" } do
	local t = modes[name]
	t.Position = UDim2.fromOffset(X0 + (i - 0.5) * TILE_W + (i - 1) * GAP, 704)
	t.Size = UDim2.fromOffset(TILE_W, 300)
end
for _, name in { "4v4", "5v5" } do
	modes[name].Visible = false
end
local beginner = modes.Beginner2v2
beginner.Mode.TextSize, beginner.Mode.Size, beginner.Mode.Position = 34, UDim2.fromOffset(0, 40), UDim2.fromScale(0.5, 0.3)
beginner.Big.TextSize, beginner.Big.Size, beginner.Big.Position = 88, UDim2.fromOffset(0, 96), UDim2.new(0.5, 0, 0.3, 18)

return "arena ui built"
