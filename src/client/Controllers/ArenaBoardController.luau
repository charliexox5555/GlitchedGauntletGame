--!strict
-- The arena's leaderboard (vault/01 Design/Arena Mode Plan.md §4 Screens): hold Tab (or the touch scoreboard button):
-- one list, best first: place, crown, portrait, name, level, kills, deaths, assists, the powers held (a team match: two
-- lists, mine first). Screen: UI.Match.ArenaBoard, rows UI.Templates.Arena (tools/studio/BuildArenaUi.luau). Duels keep
-- ScoreboardController.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Mods = require(ReplicatedStorage.Shared.Mods)
local SettingsApply = require(ReplicatedStorage.Shared.SettingsApply)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UiRoot = require(ReplicatedStorage.Shared.UiRoot)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)

local DraftController = require(script.Parent.DraftController)
local ArenaArt = require(script.Parent.Parent.Util.ArenaArt)
local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local PlayerTags = require(script.Parent.Parent.Util.PlayerTags)
local TeamColor = require(script.Parent.Parent.Util.TeamColor)
local WaitGui = require(script.Parent.Parent.Util.WaitGui)

local ArenaBoardController = {}

local NAVY, NAVY_HI = Color3.fromHex("262629"), Color3.fromHex("39393C")
local WHITE, INK = Color3.fromHex("F4F6F9"), Color3.fromHex("1A1A1D")
local PLACE = { Color3.fromHex("FFC83D"), Color3.fromHex("C9D2DE"), Color3.fromHex("D9935A") }
local HEAD = "rbxassetid://119185654291939"
local OWN = { Top = true, TopGap = true, Head = true } -- the panel's own pieces; the rest are rows

type State = {
	gui: ScreenGui,
	canvas: Frame,
	fit: UIScale,
	panel: Frame,
	pop: UIScale,
	stage: TextLabel,
	map: TextLabel,
	templates: Folder,
}

local state: State? = nil
local open = false

local function child<T>(parent: Instance, name: string): T
	return UiWait.child(parent, name) :: T
end

local function addRow(s: State, place: number, line: ArenaState.Row, leader: string?, order: number)
	local holder = (child(s.templates, "Row") :: Frame):Clone()
	holder.LayoutOrder = order
	local mine = line.id == ArenaState.myId()
	local body = child(holder, "Body") :: CanvasGroup
	body.BackgroundColor3 = if mine then NAVY_HI else NAVY
	body.GroupTransparency = if line.alive then 0 else 0.3
	local number = child(body, "Place") :: TextLabel
	number.Text = tostring(place)
	local color = PLACE[place] or NAVY_HI
	local block = child(body, "Block") :: Frame
	block.BackgroundColor3 = color
	local cap = child(body, "BlockCap") :: ImageLabel
	cap.ImageColor3 = color
	number.TextColor3 = if PLACE[place] then INK else WHITE
	local crown = child(body, "Crown") :: Frame
	crown.Visible = line.id == leader
	ArenaArt.crown(crown)
	local mark = child(body, "Mine") :: Frame
	mark.Visible = mine
	local cell = child(body, "Cell") :: Frame
	local headshot = child(cell, "Headshot") :: ImageLabel
	headshot.Image = PlayerTags.headshot(line.portrait, HEAD)
	local nameLine = child(body, "NameLine") :: Frame
	local name = child(nameLine, "PlayerName") :: TextLabel
	name.Text = string.upper(line.name)
	name.TextColor3 = WHITE
	name.LayoutOrder = 1
	local who = if line.userId then Players:GetPlayerByUserId(line.userId) else nil
	PlayerTags.level(nameLine, who, 12, name.ZIndex, line.level).LayoutOrder = 2
	local dead = child(nameLine, "Dead") :: ImageLabel
	ArenaArt.replace(dead, "Skull", Color3.new(1, 1, 1))
	dead.Visible = not line.alive
	dead.LayoutOrder = 3
	for i, v in { line.kills, line.deaths, line.assists } do
		local stat = child(body, "Stat" .. i) :: TextLabel
		stat.Text = tostring(v)
	end
	local build = child(body, "Build") :: Frame
	for i, entry in line.kit do
		local id, level = string.match(entry, "^(%w+):(%w+)$")
		local def = id and Mods.def(id)
		if def and level then
			local chip = (child(s.templates, "Chip") :: Frame):Clone()
			chip.LayoutOrder = i
			chip.BackgroundColor3 = if string.sub(level, 1, 1) == "G"
				then Color3.fromHex("E0249F")
				else Theme.ROLE[def.role] or NAVY_HI
			local icon = child(chip, "Icon") :: ImageLabel
			icon.Image = def.icon
			local lv = child(chip, "Level") :: TextLabel
			lv.Text = tostring(tonumber(string.sub(level, 2, 2)) or 1)
			chip.Parent = build
		end
	end
	holder.Parent = s.panel
end

-- The whole list fits the screen, however many are in it.
local function targetScale(s: State): number
	local fit = math.max(s.fit.Scale, 1e-3)
	local w = s.canvas.AbsoluteSize.X / fit - 24
	local h = s.canvas.AbsoluteSize.Y / fit - 24
	if w <= 0 or h <= 0 then
		return 1
	end
	local layout = s.panel:FindFirstChildOfClass("UIListLayout")
	local gap = if layout then layout.Padding.Offset else 4
	local height = 0
	for _, c in s.panel:GetChildren() do
		if c:IsA("GuiObject") and c.Visible then
			height += c.Size.Y.Offset + gap
		end
	end
	return math.clamp(math.min(1, w / s.panel.Size.X.Offset, h / math.max(height, 1)), 0.4, 1)
end

local function render()
	local s = state
	if not s then
		return
	end
	for _, c in s.panel:GetChildren() do
		if c:IsA("GuiObject") and not OWN[c.Name] then
			c:Destroy()
		end
	end
	local arena = ArenaState.get()
	if arena then
		s.stage.Text = `STAGE {arena.stage} OF {arena.of}`
		local map = ArenaState.map(arena.map)
		s.map.Text = string.upper(if map then map.name else "")
	end
	local leader = ArenaState.leader()
	local mySide = ArenaState.mySide()
	if arena and ArenaState.teams() and mySide then
		-- two lists, my side's first
		local order = 1
		for _, side in { mySide, 3 - mySide } do
			local head = (child(s.templates, "TeamHead") :: Frame):Clone()
			head.BackgroundColor3 = if side == mySide then TeamColor.ALLY else TeamColor.ENEMY
			order += 1
			head.LayoutOrder = order
			local label = child(head, "Label") :: TextLabel
			label.Text = if side == mySide then "YOUR TEAM" else "ENEMY TEAM"
			local total = child(head, "Score") :: TextLabel
			total.Text = tostring(arena.score and arena.score[side] or 0)
			head.Parent = s.panel
			local place = 0
			for _, line in ArenaState.rows() do
				if line.side == side then
					place += 1
					order += 1
					addRow(s, place, line, leader, order)
				end
			end
		end
	else
		for place, line in ArenaState.rows() do
			addRow(s, place, line, leader, place + 1)
		end
	end
	s.pop.Scale = targetScale(s)
end

local function setOpen(on: boolean)
	local s = state
	if not s or open == on then
		return
	end
	if on and (not ArenaState.on() or MatchState.phase() ~= "Live" or DraftController.isOpen()) then
		return
	end
	open = on
	s.gui.Enabled = on
	if on then
		render()
		local target = s.pop.Scale
		s.pop.Scale = target * 0.96
		TweenService:Create(s.pop, TweenInfo.new(0.18, Enum.EasingStyle.Quint), { Scale = target })
			:Play()
	end
end

-- Touch: the scoreboard button, held like Tab (ScoreboardController hands it over).
function ArenaBoardController.setHeld(on: boolean)
	setOpen(on)
end

function ArenaBoardController.start()
	if not ArenaState.on() then
		return
	end
	local gui = WaitGui("ArenaBoard") :: ScreenGui
	local canvas = child(gui, "Canvas") :: Frame
	local panel = child(canvas, "Panel") :: Frame
	local top = child(panel, "Top") :: Frame
	gui.Enabled = false
	state = {
		gui = gui,
		canvas = canvas,
		fit = child(canvas, "Fit"),
		panel = panel,
		pop = child(panel, "Pop"),
		stage = child(top, "Round"),
		map = child(top, "Map"),
		templates = UiWait.child(UiRoot.templates(), "Arena") :: Folder,
	}
	ArenaState.changed:Connect(function()
		if open then
			render()
		end
	end)
	local function isKey(key: Enum.KeyCode): boolean
		return key.Value ~= 0 and SettingsApply.keyIs("kScoreboard", key)
	end
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if isKey(input.KeyCode) and not UserInputService:GetFocusedTextBox() then
			setOpen(true)
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isKey(input.KeyCode) then
			setOpen(false)
		end
	end)
	MatchState.changed("Phase"):Connect(function()
		if MatchState.phase() == Config.PHASE_BREAK then
			setOpen(false)
		end
	end)
end

return ArenaBoardController
