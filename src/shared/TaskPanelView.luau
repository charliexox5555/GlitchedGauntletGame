--!strict
-- Draws the task Path panel (vault/01 Design/Tasks and Rewards.md) into a copy of the Studio-built
-- `LobbyTasks.TopLeft.Tasks` frame (row template `Row`, part line `Bonus`; tools/studio/BuildTaskRow.luau).
-- Client only, read only: the Path is the player's "Tasks" StringValue (Shared/PlayerData). Used by the lobby
-- (LobbyClient Controllers/TaskPanel) and the match (Controllers/MatchTasksController).

local GuiService = game:GetService("GuiService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local TaskPath = require(ReplicatedStorage.Shared.TaskPath)
local Tasks = require(ReplicatedStorage.Shared.Config.Tasks)
local UiLayout = require(ReplicatedStorage.Shared.UiLayout)

local TaskPanelView = {}

-- Where everything sits in the panel, in its 1080p design px (the screen's Fit scale brings it down). Every word has
-- a box it shrinks and wraps into, so nothing leaves the panel (owner 2026-11-29: "some of it goes outside the
-- container, especially on mobile"). A phone draws the same panel at well under half size, so its words are bigger,
-- the panel wider and higher up (off the joystick).
export type Layout = {
	width: number,
	head: number, -- the header's height
	block: number, -- the gold block's width (its slanted cap starts 4 px before the end)
	setText: number,
	partText: number,
	row: number,
	words: { number }, -- x, y, width, height, largest text
	count: { number }, -- right edge, y, width, height, largest text
	bar: { number }, -- x, y, width, height
	coin: { number }, -- x, size
	reward: { number }, -- x, width, largest text
	bonusText: number,
	bonusLine: number, -- height of each of the bonus's lines
	button: { number }, -- height, text (GO TO RANGE)
}
local DESKTOP: Layout = table.freeze({
	width = 400,
	head = 40,
	block = 190,
	setText = 16,
	partText = 11,
	row = 52,
	words = { 14, 4, 246, 30, 14 },
	count = { 318, 8, 54, 20, 13 },
	bar = { 14, 38, 304, 6 },
	coin = { 332, 22 },
	reward = { 357, 38, 14 },
	bonusText = 12,
	bonusLine = 17,
	button = { 30, 14 },
}) :: any
local PHONE: Layout = table.freeze({
	width = 470,
	head = 52,
	block = 230,
	setText = 25,
	partText = 19,
	row = 64,
	words = { 16, 2, 262, 46, 23 },
	count = { 366, 10, 84, 30, 22 },
	bar = { 16, 52, 350, 7 },
	coin = { 378, 30 },
	reward = { 412, 50, 23 },
	bonusText = 18,
	bonusLine = 24,
	button = { 46, 22 },
}) :: any
local PHONE_BOOST = 1.2 -- the panel's share of the screen on a phone (UiLayout <Family>Boost)
local PHONE_POSITION = UDim2.fromOffset(24, 160)
-- With a gun out (the Range, a match) a phone has its own buttons under Roblox's bar (scoreboard, inspect, leave,
-- settings: 34 px): the panel starts this many px below that bar, between them and the joystick (owner 2026-11-29:
-- "the tasks are over some of those buttons").
local PHONE_ARMED_DROP = 42

local GOLD = Color3.fromHex("FFC83D")
local ALLY = Color3.fromHex("3FE0F2")
local INK = Color3.fromHex("1A1A1D")
local RUBIK = "rbxassetid://12187365977"
local RANGE_KINDS: { [string]: boolean } = {
	rangeVisit = true,
	rangeTargets = true,
	rangeBots = true,
}

export type View = {
	panel: Frame,
	setLabel: TextLabel,
	partLabel: TextLabel,
	template: Frame,
	bonus: TextLabel?,
	rows: { Frame },
	rangeWrap: Frame?,
	rangeBtn: TextButton?,
	layout: Layout?, -- the one drawn now
}

local function label(parent: Instance, name: string): TextLabel?
	local l = parent:FindFirstChild(name)
	return if l and l:IsA("TextLabel") then l else nil
end

-- The panel inside a LobbyTasks ScreenGui copy, or nil when its pieces are missing.
function TaskPanelView.bind(gui: Instance): View?
	local topLeft = gui:FindFirstChild("TopLeft")
	local panel = topLeft and topLeft:FindFirstChild("Tasks")
	local head = panel and panel:FindFirstChild("Head")
	local block = head and head:FindFirstChild("Block")
	local template = panel and panel:FindFirstChild("Row")
	local setLabel = block and label(block, "Label")
	local partLabel = head and label(head, "Reset")
	if
		not panel
		or not panel:IsA("Frame")
		or not template
		or not template:IsA("Frame")
		or not setLabel
		or not partLabel
	then
		return nil
	end
	template.Visible = false
	topLeft:SetAttribute("PhoneBoost", PHONE_BOOST)
	panel:SetAttribute("PhonePosition", PHONE_POSITION)
	if gui:IsA("ScreenGui") and gui.Enabled and gui:IsDescendantOf(game) then
		UiLayout.apply(gui) -- (one that is off has no size yet: its UiLayout.watch applies it once it's shown)
	end
	return {
		panel = panel,
		setLabel = setLabel,
		partLabel = partLabel,
		template = template,
		bonus = label(panel, "Bonus"),
		rows = {},
	}
end

-- The player's Path as published (a fresh one until the save loads).
function TaskPanelView.state(player: Player): TaskPath.State
	local v = player:FindFirstChild(PlayerData.TASKS)
	if v and v:IsA("StringValue") and v.Value ~= "" then
		local ok, raw = pcall(HttpService.JSONDecode, HttpService, v.Value)
		if ok then
			return TaskPath.clean(raw)
		end
	end
	return TaskPath.new()
end

local function num(player: Player, name: string, default: number): number
	local v = StateValues.get(player, name)
	return if typeof(v) == "number" then v else default
end

-- Is there a part to show? (the save loaded, the Path open, not done)
function TaskPanelView.hasPart(player: Player): boolean
	if
		StateValues.get(player, "DataReady") ~= true or not TaskPath.open(num(player, "Matches", 0))
	then
		return false
	end
	local _, part = TaskPath.current(TaskPanelView.state(player))
	return part ~= nil
end

local function rewardText(r: Tasks.SetReward): string
	local bits: { string } = {}
	if r.tickets and r.tickets > 0 then
		table.insert(bits, if r.tickets == 1 then "1 TICKET" else `{r.tickets} TICKETS`)
	end
	if r.coins and r.coins > 0 then
		table.insert(bits, `{r.coins} COINS`)
	end
	if r.title then
		table.insert(bits, `{string.upper(r.title)} TITLE`)
	end
	return table.concat(bits, " + ")
end

-- A label in its box: it wraps and shrinks, never spills.
local function box(
	l: TextLabel?,
	x: number,
	y: number,
	w: number,
	h: number,
	largest: number,
	wrap: boolean
)
	if not l then
		return
	end
	l.AutomaticSize = Enum.AutomaticSize.None
	l.Position = UDim2.fromOffset(x, y)
	l.Size = UDim2.fromOffset(w, h)
	l.TextTruncate = Enum.TextTruncate.None
	l.TextWrapped = wrap
	l.TextScaled = true
	local bounds = l:FindFirstChildOfClass("UITextSizeConstraint")
		or Instance.new("UITextSizeConstraint")
	bounds.MinTextSize = 1
	bounds.MaxTextSize = largest
	bounds.Parent = l
end

local function layoutRow(row: Frame, o: Layout)
	row.Size = UDim2.fromOffset(o.width, o.row)
	local words = label(row, "Words")
	box(words, o.words[1], o.words[2], o.words[3], o.words[4], o.words[5], true)
	if words then
		words.TextYAlignment = Enum.TextYAlignment.Center
	end
	box(label(row, "Count"), o.count[1], o.count[2], o.count[3], o.count[4], o.count[5], false)
	local bar = row:FindFirstChild("Bar")
	if bar and bar:IsA("GuiObject") then
		bar.Position = UDim2.fromOffset(o.bar[1], o.bar[2])
		bar.Size = UDim2.fromOffset(o.bar[3], o.bar[4])
	end
	local coin = row:FindFirstChild("Coin")
	if coin and coin:IsA("GuiObject") then
		coin.Position = UDim2.fromOffset(o.coin[1], o.row / 2)
		coin.Size = UDim2.fromOffset(o.coin[2], o.coin[2])
	end
	box(label(row, "Reward"), o.reward[1], o.row / 2, o.reward[2], 34, o.reward[3], false)
end

-- Lays the panel out for this device (a tablet docking a keyboard, a resized window: again).
local function arrange(v: View)
	local o = if UiLayout.family() == "Phone" then PHONE else DESKTOP
	if v.layout == o then
		return
	end
	v.layout = o
	v.panel.Size = UDim2.fromOffset(o.width, 0)
	local head = v.panel:FindFirstChild("Head")
	if head and head:IsA("GuiObject") then
		head.Size = UDim2.fromOffset(o.width, o.head)
		local block = head:FindFirstChild("Block")
		if block and block:IsA("GuiObject") then
			block.Size = UDim2.fromOffset(o.block, o.head)
		end
		local cap = head:FindFirstChild("Cap")
		if cap and cap:IsA("GuiObject") then
			cap.Position = UDim2.fromOffset(o.block - 4, 0)
			cap.Size = UDim2.fromOffset(o.head * 0.45, o.head)
		end
	end
	v.setLabel.TextSize = o.setText
	v.partLabel.TextSize = o.partText
	layoutRow(v.template, o)
	for _, row in v.rows do
		layoutRow(row, o)
	end
	local wrap, btn = v.rangeWrap, v.rangeBtn
	if wrap and btn then
		wrap.Size = UDim2.fromOffset(o.width, o.button[1] + 10)
		btn.Size = UDim2.fromOffset(o.width - 28, o.button[1])
		btn.TextSize = o.button[2]
	end
end

-- A phone's spot: under the HUD's buttons while armed, else the lobby's.
local function place(v: View, armed: boolean)
	local at = PHONE_POSITION
	local fit = v.panel.Parent and v.panel.Parent:FindFirstChildOfClass("UIScale")
	if armed and fit and fit.Scale > 0 then
		local top = (GuiService:GetGuiInset().Y + PHONE_ARMED_DROP) / fit.Scale
		at = UDim2.fromOffset(PHONE_POSITION.X.Offset, math.max(top, PHONE_POSITION.Y.Offset))
	end
	v.panel:SetAttribute("PhonePosition", at) -- (UiLayout puts it back on a resize)
	if UiLayout.family() == "Phone" and v.panel.Position ~= at then
		v.panel.Position = at
	end
end

local function fillRow(row: Frame, task: Tasks.Task, have: number, coins: number)
	local done = have >= task.target
	local words = label(row, "Words")
	if words then
		words.Text = string.upper(TaskPath.text(task))
		words.TextTransparency = if done then 0.45 else 0
	end
	local count = label(row, "Count")
	if count then
		count.Text = if done then "DONE" else `{have} / {task.target}`
		count.TextColor3 = if done then GOLD else ALLY
	end
	local reward = label(row, "Reward")
	if reward then
		reward.Text = tostring(coins)
	end
	local bar = row:FindFirstChild("Bar")
	local fill = bar and bar:FindFirstChild("Fill")
	if fill and fill:IsA("Frame") then
		fill.Size = UDim2.fromScale(math.clamp(have / task.target, 0, 1), 1)
		fill.BackgroundColor3 = if done then GOLD else ALLY
	end
end

local function hasPendingRangeTask(s: TaskPath.State, part: Tasks.Part, level: number): boolean
	for _, task in part.tasks do
		if RANGE_KINDS[task.kind] and TaskPath.progress(s, task, level) < task.target then
			return true
		end
	end
	return false
end

-- Adds a sharp-edged GO TO RANGE button at the bottom of the lobby task panel (shown when a Range task is active).
function TaskPanelView.attachRangeButton(v: View, onClick: () -> ())
	if v.rangeWrap then
		return
	end
	local wrap = Instance.new("Frame")
	wrap.Name = "RangeAction"
	wrap.LayoutOrder = 110
	wrap.Size = UDim2.fromOffset(400, 40)
	wrap.BackgroundTransparency = 1
	wrap.Visible = false
	wrap.Parent = v.panel

	local btn = Instance.new("TextButton")
	btn.Name = "GoToRange"
	btn.Position = UDim2.fromOffset(14, 6)
	btn.Size = UDim2.fromOffset(372, 30)
	btn.BackgroundColor3 = GOLD
	btn.BorderSizePixel = 0
	btn.Text = "GO TO RANGE"
	btn.FontFace = Font.new(RUBIK, Enum.FontWeight.Heavy)
	btn.TextSize = 14
	btn.TextColor3 = INK
	btn.AutoButtonColor = true
	btn.Parent = wrap

	btn.Activated:Connect(onClick)
	v.rangeWrap = wrap
	v.rangeBtn = btn
end

-- Fills the panel and shows it when `show` and there is a part to show. Returns whether it is shown.
function TaskPanelView.render(
	v: View,
	player: Player,
	show: boolean,
	showRangeAction: boolean?
): boolean
	local s = TaskPanelView.state(player)
	local set, part = TaskPath.current(s)
	local visible = show and TaskPanelView.hasPart(player) and set ~= nil and part ~= nil
	v.panel.Visible = visible
	if not visible or not set or not part then
		if v.rangeWrap then
			v.rangeWrap.Visible = false
		end
		return false
	end
	arrange(v)
	local armed = PlayZone.isArmed(player)
	place(v, armed)
	local level = num(player, "Level", 1)
	v.setLabel.Text = set.name
	v.partLabel.Text = `PART {s.part} / {#set.parts}`
	for i, task in part.tasks do
		local row = v.rows[i]
		if not row then
			row = v.template:Clone()
			row.Name = "Task" .. i
			row.LayoutOrder = 10 + i
			row.Parent = v.panel
			v.rows[i] = row
		end
		row.Visible = true
		fillRow(row, task, TaskPath.progress(s, task, level), set.coins)
	end
	for i = #part.tasks + 1, #v.rows do
		v.rows[i].Visible = false
	end
	local bonus, o = v.bonus, v.layout
	if bonus and o then
		local text = `FINISH ALL {#part.tasks}: +{set.partBonus} COINS`
		local lines = 1
		if s.part == #set.parts then
			text ..= `\nSET REWARD: {rewardText(set.reward)}`
			lines = 2
		end
		box(bonus, 0, 0, o.width, lines * o.bonusLine, o.bonusText, true)
		local pad = bonus:FindFirstChildOfClass("UIPadding")
		if pad then
			pad.PaddingRight = UDim.new(0, 14)
		end
		bonus.Text = text
		-- armed on a phone: only the tasks, clear of the joystick
		bonus.Visible = not (armed and o == PHONE)
	end
	if v.rangeWrap then
		v.rangeWrap.Visible = (showRangeAction == true) and hasPendingRangeTask(s, part, level)
	end
	return true
end

-- Calls `fn` whenever the Path, matches played, level or the save's readiness change. Returns the connections.
function TaskPanelView.watch(player: Player, fn: () -> ()): { RBXScriptConnection }
	local conns: { RBXScriptConnection } = {}
	local function watchValue(v: Instance)
		if v.Name == PlayerData.TASKS and v:IsA("StringValue") then
			table.insert(conns, v.Changed:Connect(fn))
			fn()
		end
	end
	local existing = player:FindFirstChild(PlayerData.TASKS)
	if existing then
		watchValue(existing)
	end
	table.insert(conns, player.ChildAdded:Connect(watchValue))
	for _, name in { "Matches", "Level", "DataReady" } do
		table.insert(conns, StateValues.changed(player, name):Connect(fn))
	end
	return conns
end

return TaskPanelView
