--!strict
-- The arena's map vote on the lobby screen (owner 2026-11-30; server: LobbyServer ArenaVoteService, which decides
-- everything): three cards, a map and its mode on each, under the coins with the clock over them. Click, tap or 1 / 2 / 3 votes, and voting puts
-- you in the next match; the faces of who voted land on the cards; the winning map steps forward at the end. With a menu
-- open only the bar stays. Screen: ServerStorage.LobbyUI.ArenaVote (tools/studio/BuildArenaUi.luau).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local ArenaIcons = require(ReplicatedStorage.Shared.Config.ArenaIcons)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local UiLayout = require(ReplicatedStorage.Shared.UiLayout)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiSfx = require(ReplicatedStorage.Shared.UiSfx)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)

local ArmedHideController = require(script.Parent.ArmedHideController)
local Router = require(script.Parent.Parent.Util.Router)

local ArenaVoteController = {}

local ATTRIBUTE, IN = "ArenaVote", "ArenaIn"
local KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
	[Enum.KeyCode.KeypadOne] = 1,
	[Enum.KeyCode.KeypadTwo] = 2,
	[Enum.KeyCode.KeypadThree] = 3,
}
local HEAD = "rbxassetid://119185654291939"
local WHITE, GOLD, INK =
	Color3.fromHex("F4F6F9"), Color3.fromHex("FFC83D"), Color3.fromHex("1A1A1D")
local NAVY, NAVY_HI, CARD, MINE =
	Color3.fromHex("262629"),
	Color3.fromHex("39393C"),
	Color3.fromHex("2B2B2F"),
	Color3.fromHex("0D5C7A")
local MUTED, TEAM = Color3.fromHex("A9B2BF"), Color3.fromHex("3FE0F2")
local DANGER = Color3.fromHex("FF4D5E")
local URGENT = 3
local TILE_TILT = 14
-- Where a voter's face may land on a card (its middle, as a share of the card).
local SPOTS = { left = 0.12, right = 0.9, top = 0.18, foot = 0.64 }
local KEY_SPOT = Vector2.new(0.06, 0.12)
local SPOT_TRIES = 10
local rng = Random.new()
local MENU_HOME, MENU_SCALE = UDim2.new(0.5, 0, 0, 3), 0.7
local DROP = 34 -- px the panel comes down
local TICK = 0.05
local COVERED = { "LobbyTasks", "LobbyPlayerList" }

local player = Players.LocalPlayer
local need = UiWait.child
local tween = UiMotion.tween

type Voter = { id: number, portrait: number?, map: string }
type Ballot = {
	id: number,
	options: { string },
	endsAt: number,
	length: number,
	winner: string?,
	voters: { Voter },
}
type Tile = { frame: Frame, pop: UIScale, at: Vector2 } -- at: where on the card, 0 to 1
type Card = {
	button: GuiButton,
	home: UDim2,
	pop: UIScale,
	face: CanvasGroup,
	picture: ImageLabel,
	zoom: UIScale,
	flash: Frame,
	key: Frame,
	keyLabel: TextLabel,
	name: TextLabel,
	mode: TextLabel,
	foot: Frame,
	count: Frame,
	countPop: UIScale,
	countLabel: TextLabel,
	voters: Frame,
	tiles: { [number]: Tile },
	more: Tile?,
	shown: number,
}

local function mapName(id: string): string
	for _, m in Config.MAPS do
		if m.id == id then
			return string.upper(m.name)
		end
	end
	return string.upper(id)
end

local function mapPicture(id: string): string
	for _, entry in MatchConfig.MAPS do
		if entry.id == id then
			return (entry :: any).image or ""
		end
	end
	return ""
end

local function read(): Ballot?
	local raw = LobbyNet.folder:GetAttribute(ATTRIBUTE)
	if typeof(raw) ~= "string" then
		return nil
	end
	local ok, data = pcall(HttpService.JSONDecode, HttpService, raw)
	return if ok and typeof(data) == "table" then data :: any else nil
end

function ArenaVoteController.start()
	local found = player:WaitForChild("PlayerGui"):WaitForChild("ArenaVote", 20)
	if not found or not found:IsA("ScreenGui") then
		return
	end
	local gui = found
	local canvas = need(gui, "Canvas") :: Frame
	local panel = need(canvas, "Panel") :: Frame
	local panelPop = need(panel, "Pop") :: UIScale
	local panelHome = panel.Position
	local bar = need(panel, "Bar") :: CanvasGroup
	local title = need(need(bar, "Tab"), "Title") :: TextLabel
	local clock = need(bar, "Clock") :: Frame
	local clockPop = need(clock, "Pop") :: UIScale
	local clockIcon = need(clock, "Icon") :: ImageLabel
	local time = need(clock, "Time") :: TextLabel
	local state = need(bar, "State") :: TextLabel
	local going = need(bar, "Going") :: GuiButton
	local goingFace = need(going, "Face") :: ImageLabel
	local goingLabel = need(goingFace, "Label") :: TextLabel
	local fill = need(need(bar, "Track"), "Fill") :: Frame
	local row = need(panel, "Cards") :: Frame
	local tileTemplate = need(panel, "VoterTile") :: Frame
	local remote = LobbyNet.event("ArenaVote")
	clockIcon.Image = ArenaIcons.Stopwatch

	local ballot: Ballot? = nil
	local cards: { Card } = {}
	local shown = false
	local shownId = -1
	local shownWinner: string? = nil
	local lastSecond = -1
	local hiddenAt = -math.huge
	local overMenu = false
	local myNumber = 0 -- my voter id in this ballot

	local function open(): boolean
		return shown
			and ballot ~= nil
			and ballot.winner == nil
			and Workspace:GetServerTimeNow() < ballot.endsAt
	end

	local function cast(i: number)
		local b = ballot
		local id = b and b.options[i]
		if not b or not id or not open() then
			return
		end
		local c = cards[i]
		UiSfx.play("Select")
		c.flash.BackgroundTransparency = 0.45
		tween(c.flash, 0.35, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
		c.zoom.Scale = 1.12
		tween(c.zoom, 0.4, { Scale = 1 })
		remote:FireServer("vote", id, b.id)
	end

	for i = 1, 3 do
		local button = need(row, "Card" .. i) :: GuiButton
		local face = need(button, "Face") :: CanvasGroup
		local key = need(face, "Key") :: Frame
		local count = need(face, "Count") :: Frame
		local picture = need(face, "Picture") :: ImageLabel
		local c: Card = {
			button = button,
			home = button.Position,
			pop = need(button, "Pop") :: UIScale,
			face = face,
			picture = picture,
			zoom = need(picture, "Zoom") :: UIScale,
			flash = need(face, "Flash") :: Frame,
			key = key,
			keyLabel = need(key, "Label") :: TextLabel,
			name = need(face, "MapName") :: TextLabel,
			mode = need(face, "Mode") :: TextLabel,
			foot = need(face, "FootBar") :: Frame,
			count = count,
			countPop = need(count, "Pop") :: UIScale,
			countLabel = need(count, "Label") :: TextLabel,
			voters = need(button, "Voters") :: Frame,
			tiles = {},
			more = nil,
			shown = -1,
		}
		cards[i] = c
		UiMotion.button(button, c.pop, function()
			cast(i)
		end, { card = true, enabled = open })
	end
	UiMotion.button(going, need(goingFace, "Pop") :: UIScale, function()
		local b = ballot
		if not b or not open() then
			return
		end
		local on = player:GetAttribute(IN) ~= true
		UiSfx.play(if on then "ToggleOn" else "ToggleOff")
		remote:FireServer("in", on, b.id)
	end, { enabled = open })

	local function newTile(c: Card, id: number, at: Vector2): Tile
		local frame = tileTemplate:Clone()
		frame.Name = "Voter" .. id
		frame.Visible = true
		frame.Parent = c.voters
		return { frame = frame, pop = need(frame, "Pop") :: UIScale, at = at }
	end

	-- A random spot on the card's picture: the one with the most room out of a few, clear of the key and the name.
	local function freeSpot(c: Card): Vector2
		local best, room = Vector2.new(0.5, 0.4), -1
		for _ = 1, SPOT_TRIES do
			local at = Vector2.new(
				rng:NextNumber(SPOTS.left, SPOTS.right),
				rng:NextNumber(SPOTS.top, SPOTS.foot)
			)
			local near = (at - KEY_SPOT).Magnitude
			for _, t in c.tiles do
				near = math.min(near, (at - t.at).Magnitude)
			end
			if near > room then
				best, room = at, near
			end
		end
		return best
	end

	-- The faces on one card: a new one drops on with a thump and stays where it landed.
	local function showVoters(c: Card, voters: { Voter }, quiet: boolean)
		local seen: { [number]: boolean } = {}
		for i = math.max(#voters - Config.VOTE_FACES + 1, 1), #voters do
			local v = voters[i]
			seen[v.id] = true
			local t = c.tiles[v.id]
			if not t then
				local at = freeSpot(c)
				t = newTile(c, v.id, at)
				c.tiles[v.id] = t
				local portrait = need(t.frame, "Portrait") :: ImageLabel
				portrait.Image = if v.portrait and v.portrait > 0
					then string.format(
						"rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150",
						v.portrait
					)
					else HEAD
				local turn = rng:NextNumber(-TILE_TILT, TILE_TILT)
				t.frame.Rotation = turn
				t.frame.Position = UDim2.fromScale(at.X, at.Y)
				if not quiet then
					local from = rng:NextNumber(-90, 90)
					t.frame.Position += UDim2.fromOffset(from, -70)
					t.frame.Rotation = turn - from * 0.5
					t.pop.Scale = 1.9
					tween(
						t.frame,
						0.22,
						{ Position = UDim2.fromScale(at.X, at.Y), Rotation = turn },
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.In
					)
					tween(
						t.pop,
						0.22,
						{ Scale = 0.86 },
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.In
					)
					task.delay(0.22, function()
						if not shown then
							return
						end
						-- it lands: a squash, and the card takes the knock
						tween(t.pop, 0.26, { Scale = 1 }, Enum.EasingStyle.Back)
						c.zoom.Scale = math.max(c.zoom.Scale, 1.05)
						tween(c.zoom, 0.3, { Scale = 1 })
						UiSfx.play("Click", 0.94 + 0.05 * math.min(#voters, 6))
					end)
				end
			end
			t.frame.BackgroundColor3 = if v.id == myNumber then MINE else CARD
			t.frame.ZIndex = 9 + i
		end
		for id, t in c.tiles do
			if not seen[id] then
				c.tiles[id] = nil
				tween(t.pop, 0.14, { Scale = 0 })
				task.delay(0.15, t.frame.Destroy, t.frame)
			end
		end
		if c.shown ~= #voters then
			if #voters > c.shown and not quiet then
				c.countPop.Scale = 1.35
				tween(c.countPop, 0.3, { Scale = 1 })
			end
			c.shown = #voters
			c.countLabel.Text = tostring(#voters)
		end
	end

	local function clearVoters()
		for _, c in cards do
			for _, t in c.tiles do
				t.frame:Destroy()
			end
			table.clear(c.tiles)
			c.shown = -1
		end
	end

	local function showIn()
		local isIn = player:GetAttribute(IN) == true
		state.Text = if isIn then "YOU'RE IN" else "VOTE TO PLAY"
		state.TextColor3 = if isIn then GOLD else WHITE
		goingLabel.Text = if isIn then "SIT OUT" else "JOIN"
		goingLabel.TextColor3 = if isIn then WHITE else INK
		goingFace.ImageColor3 = if isIn then NAVY_HI else GOLD
	end

	local function sync(quiet: boolean)
		local b = ballot
		if not b then
			return
		end
		local mine: string? = nil
		local byMap: { [string]: { Voter } } = {}
		local most = 0
		for _, v in b.voters do
			local l = byMap[v.map] or {}
			byMap[v.map] = l
			table.insert(l, v)
			most = math.max(most, #l)
			if v.id == myNumber then
				mine = v.map
			end
		end
		for i, c in cards do
			local id = b.options[i]
			c.button.Visible = id ~= nil
			if not id then
				continue
			end
			local voters = byMap[id] or {}
			local modeId, mapId = ArenaRules.parse(id)
			local modeInfo = Config.MODES[modeId] or Config.MODES.ffa
			c.name.Text = mapName(mapId)
			c.mode.Text = modeInfo.name
			c.mode.TextColor3 = if modeId == "tdm" then TEAM else MUTED
			c.picture.Image = mapPicture(mapId)
			showVoters(c, voters, quiet)
			local chosen = id == mine
			tween(c.key, 0.16, { BackgroundColor3 = if chosen then GOLD else NAVY })
			c.keyLabel.TextColor3 = if chosen then INK else WHITE
			-- the bar along the foot: its share of the votes, gold on yours
			tween(c.foot, 0.3, {
				Size = UDim2.new(if #b.voters > 0 then #voters / #b.voters else 0, 0, 0, 7),
				BackgroundColor3 = if chosen or #voters == most then GOLD else WHITE,
			})
		end
	end

	-- The vote is in: the map steps forward, the others fall back.
	local function reveal(winner: string)
		local b = ballot
		if not b then
			return
		end
		UiSfx.play("MatchFound")
		local _, wonMap = ArenaRules.parse(winner)
		title.Text = mapName(wonMap)
		time.Text = "NEXT"
		clockIcon.Visible = false
		going.Visible = false
		time.TextColor3, clockIcon.ImageColor3 = GOLD, GOLD
		for i, c in cards do
			if b.options[i] == winner then
				c.flash.BackgroundTransparency = 0.2
				tween(c.face, 0.2, { GroupTransparency = 0 })
				c.zoom.Scale = 1
				tween(c.flash, 0.5, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
				c.pop.Scale = 1.16
				tween(c.pop, 0.4, { Scale = 1.06 })
				tween(c.foot, 0.3, { Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = GOLD })
			else
				tween(c.face, 0.3, { GroupTransparency = 0.65 })
				tween(c.pop, 0.3, { Scale = 0.92 })
				for _, t in c.tiles do
					tween(t.pop, 0.2, { Scale = 0 })
				end
			end
		end
	end

	-- A phone or a tablet has no room for what stands beside it. (Not under a menu: the Locker switches the same screens itself.)
	local covered: { ScreenGui } = {}
	local function makeRoom()
		if Router.current() ~= nil then
			return
		end
		if not shown then
			if #covered > 0 then
				for _, other in covered do
					other.Enabled = true
				end
				table.clear(covered)
				ArmedHideController.refresh() -- (in a match by now: its to hide)
			end
			return
		elseif UiLayout.family() ~= "Phone" and UiLayout.family() ~= "Tablet" then
			return
		end
		for _, name in COVERED do
			local other = player.PlayerGui:FindFirstChild(name)
			if other and other:IsA("ScreenGui") and other.Enabled then
				other.Enabled = false
				if not table.find(covered, other) then
					table.insert(covered, other)
				end
			end
		end
	end

	local function setShown(on: boolean)
		if shown == on then
			return
		end
		shown = on
		hiddenAt = os.clock()
		if on then
			gui.Enabled = true
			shownWinner = nil
			lastSecond = -1
			title.Text = "VOTE NEXT MAP"
			clockIcon.Visible = true
			going.Visible = true
			clearVoters()
			UiSfx.play("Open")
			bar.GroupTransparency = 1
			tween(bar, 0.2, { GroupTransparency = 0 })
			panel.Position = panelHome - UDim2.fromOffset(0, DROP)
			tween(panel, 0.32, { Position = panelHome })
			panelPop.Scale = 1
			overMenu = false
			for i, c in cards do
				c.face.GroupTransparency = 1
				c.pop.Scale = 0.8
				c.zoom.Scale = 1.25
				c.foot.Size = UDim2.new(0, 0, 0, 7)
				task.delay(0.08 + (i - 1) * 0.07, function()
					if shown and not (ballot and ballot.winner) then
						tween(c.face, 0.2, { GroupTransparency = 0 })
						tween(c.pop, 0.3, { Scale = 1 })
						tween(c.zoom, 0.6, { Scale = 1 })
						UiSfx.play("CardIn")
					end
				end)
			end
			sync(true)
			showIn()
		else
			tween(bar, 0.14, { GroupTransparency = 1 })
			tween(panel, 0.16, { Position = panelHome - UDim2.fromOffset(0, DROP) })
			for _, c in cards do
				tween(c.face, 0.14, { GroupTransparency = 1 })
			end
			task.delay(0.17, function()
				if not shown then
					gui.Enabled = false
					clearVoters()
				end
			end)
		end
	end

	local function refresh()
		local b = ballot
		-- (a new player waits for their first match behind a cover, with the vote over it)
		local waiting = player:GetAttribute("FirstWait") == true
		local loading = (player:GetAttribute("DuelLoading") == true and not waiting)
			or player:GetAttribute("LoadingScreen") == true
		local on = b ~= nil and PlayZone.get(player) == "Lobby" and not loading
		if b and on and b.id ~= shownId and shown then
			setShown(false) -- another vote: from the start
			return
		end
		if b and on then
			if shownId ~= b.id then
				myNumber = 0
			end
			shownId = b.id
		end
		setShown(on)
		makeRoom()
		if not b or not shown then
			if gui.Enabled and os.clock() - hiddenAt > 0.3 then
				gui.Enabled = false -- (ArmedHideController brought it back with the lobby's screens)
			end
			return
		end
		-- over a menu only the bar is left, small, at the very top
		local menu = Router.current() ~= nil
		row.Visible = not menu
		if menu ~= overMenu then
			overMenu = menu
			tween(panel, 0.24, { Position = if menu then MENU_HOME else panelHome })
			tween(panelPop, 0.24, { Scale = if menu then MENU_SCALE else 1 })
		end
		if b.winner then
			if shownWinner ~= b.winner then
				shownWinner = b.winner
				reveal(b.winner)
			end
			fill.Size = UDim2.fromScale(0, 1)
			return
		end
		local left = math.max(b.endsAt - Workspace:GetServerTimeNow(), 0)
		local second = math.ceil(left)
		fill.Size = UDim2.fromScale(math.clamp(left / math.max(b.length, 0.1), 0, 1), 1)
		if second ~= lastSecond then
			lastSecond = second
			time.Text = tostring(second)
			local urgent = second <= URGENT
			time.TextColor3 = if urgent then DANGER else GOLD
			clockIcon.ImageColor3 = time.TextColor3
			fill.BackgroundColor3 = time.TextColor3
			if urgent and second >= 1 then
				clockPop.Scale = 1.2
				tween(clockPop, 0.3, { Scale = 1 })
				UiSfx.play(if second == 1 then "TickFinal" else "Tick")
			end
		end
	end

	local function take()
		ballot = read()
		if shown and ballot and ballot.id == shownId and not ballot.winner then
			sync(false)
		end
	end
	LobbyNet.folder:GetAttributeChangedSignal(ATTRIBUTE):Connect(take)
	take()
	remote.OnClientEvent:Connect(function(id: unknown, ballotId: unknown)
		if typeof(id) == "number" and ballot and ballot.id == ballotId then
			myNumber = id
			take()
		end
	end)
	player:GetAttributeChangedSignal(IN):Connect(function()
		if shown then
			showIn()
			goingFace.Size = UDim2.fromScale(1.08, 1.08)
			tween(goingFace, 0.28, { Size = UDim2.fromScale(1, 1) })
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local i = KEYS[input.KeyCode]
		if
			i
			and not processed
			and open()
			and Router.current() == nil
			and UserInputService:GetFocusedTextBox() == nil
		then
			cast(i)
		end
	end)
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since >= TICK then
			since = 0
			refresh()
		end
	end)
end

return ArenaVoteController
