--!strict
-- The arena on screen (vault/01 Design/Arena Mode Plan.md; server: Services/ArenaService, which decides everything):
--  * the top bar: the match clock with the stage, one row of square player cards (best first, yours marked, dim while
--    down, a crown on the leader's) and POWER READY while a pick is owed; in a team match the duel bar's two sides with
--    their totals, mine on the left
--  * the respawn strip over a power pick (the cards themselves: DraftController); without one the ELIMINATED card: who
--    did it, with what, RESPAWN (sooner when asked for) and LOBBY
--  * LOBBY beside the settings button: a click, or its key held
--  * the arena from above while you have no body in it (the way in, between two matches)
--  * the crown over the leader's head, and a faded body while its spawn shield is up
--  * the end: the top three, your line, LEAVE (the next map is voted on in the lobby: Lobby ArenaVoteController)
-- Runs only in the arena. Screens: UI.Match.ArenaTopBar / ArenaRespawn / ArenaResults (tools/studio/BuildArenaUi.luau).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local CoreUi = require(ReplicatedStorage.Shared.CoreUi)
local Fighters = require(ReplicatedStorage.Shared.Util.Fighters)
local Health = require(ReplicatedStorage.Shared.Health)
local InputGlyphs = require(ReplicatedStorage.Shared.InputGlyphs)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Net = require(ReplicatedStorage.Shared.Net)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local UiLayout = require(ReplicatedStorage.Shared.UiLayout)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiRoot = require(ReplicatedStorage.Shared.UiRoot)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)

local LobbyConfig = require(ReplicatedStorage.Lobby.Config)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local Progression = require(ReplicatedStorage.Shared.Config.Progression)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local CameraController = require(script.Parent.CameraController)
local DraftController = require(script.Parent.DraftController)
local HudController = require(script.Parent.HudController)
local MatchHudController = require(script.Parent.MatchHudController)
local InputController = require(script.Parent.InputController)
local SpectateController = require(script.Parent.SpectateController)
local TopBarController = require(script.Parent.TopBarController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local ArenaArt = require(script.Parent.Parent.Util.ArenaArt)
local ArenaFinale = require(script.Parent.Parent.Util.ArenaFinale)
local ArenaKillFx = require(script.Parent.Parent.Util.ArenaKillFx)
local ArenaState = require(script.Parent.Parent.Util.ArenaState)
local PlayerTags = require(script.Parent.Parent.Util.PlayerTags)
local UiSound = require(script.Parent.Parent.Util.UiSound)
local WaitGui = require(script.Parent.Parent.Util.WaitGui)

local ArenaHudController = {}

local player = Players.LocalPlayer
local need = UiWait.child

local HEAD = "rbxassetid://119185654291939"
local COIN = "rbxassetid://126250416946442"
local WHITE = Color3.new(1, 1, 1)
local DANGER = Color3.fromHex("FF4D5E")
local GOLD = Color3.fromHex("FFC83D")
local INK = Color3.fromHex("1A1A1D")
local MINE_CELL, CELL, CELL_DOWN =
	Color3.fromHex("0D5C7A"), Color3.fromHex("2B2B2F"), Color3.fromHex("3F3F42")
local FOE_CELL = Color3.fromHex("6E2A24")
local KILL_LIT = Color3.fromHex("6B6B72")
local DOWN_TINT = Color3.fromRGB(120, 124, 132)
local BAR_H, DESIGN_H = 80, 1080
local PHONE_CARDS = 6 -- a phone's row
local URGENT = 10 -- the clock turns red this many seconds from the end
local MIN_TEXT = 11 -- drawn px: smaller words hide
local FACE_FRAMES = 4
local GHOST = 0.55 -- a shielded body
local TICK = 0.1
local TURN = math.rad(3) -- the overview camera, per second

local tween = UiMotion.tween

local function ordinal(n: number): string
	local last, teen = n % 10, n % 100
	if teen >= 11 and teen <= 13 then
		return n .. "TH"
	end
	return n
		.. (if last == 1 then "ST" elseif last == 2 then "ND" elseif last == 3 then "RD" else "TH")
end

local function counted(n: number, word: string): string
	return if n == 1 then `1 {word}` else `{n} {word}S`
end

local function killsText(n: number): string
	return counted(n, "KILL")
end

local function clockText(seconds: number): string
	local whole = math.max(math.ceil(seconds), 0)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- My body in the arena (nil on the way in and between two matches).
local function myBody(): Model?
	local body = player.Character
	return if body and body:GetAttribute("MatchId") == Config.ID then body else nil
end

local function bodyOf(row: ArenaState.Row): Model?
	if row.userId then
		local p = Players:GetPlayerByUserId(row.userId)
		return p and p.Character
	end
	return Fighters.botBody(row.id)
end

-- The arena from above --------------------------------------------------------------------

local watching = false
local watchFrom = 0

local function overview(cam: Camera)
	local model = ArenaState.model()
	local arena = ArenaState.get()
	local map = if arena then ArenaState.map(arena.map) else nil
	if not model or not map then
		return
	end
	local pivot = model:GetPivot()
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local to = pivot:PointToWorldSpace(map.view.to)
	local away = map.view.from - map.view.to
	local turned = CFrame.Angles(0, (os.clock() - watchFrom) * TURN, 0) * away
	cam.CFrame = CFrame.lookAt(to + turned, to)
end

-- Your own HUD goes while there is no body to read it for.
local OWN_HUD = { "BottomHud", "KillFeed", "StatusTray" }
local hidden: { ScreenGui } = {}
local function hideHud(on: boolean)
	for _, gui in hidden do
		gui.Enabled = true
	end
	table.clear(hidden)
	if not on then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	for _, name in OWN_HUD do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
end

local function setWatching(on: boolean)
	if watching == on then
		return
	end
	watching = on
	hideHud(on)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	if on then
		SpectateController.stop()
		watchFrom = os.clock()
		WeaponController.setSpectating(true)
		ViewmodelController.unequip()
		cam.CameraType = Enum.CameraType.Scriptable
		CameraController.setOverride(function(c: Camera)
			overview(c)
		end)
		HudController.setSpectating(true)
		HudController.setCrosshairVisible(false)
	else
		CameraController.setOverride(nil)
		CameraController.setZoom(nil, 0)
		HudController.setSpectating(false)
		HudController.setCrosshairVisible(true)
		ViewmodelController.setHidden(false)
		ViewmodelController.setLowered(false)
		WeaponController.setSpectating(false)
		cam.CameraType = Enum.CameraType.Custom
		local body = player.Character
		local humanoid = body and body:FindFirstChildOfClass("Humanoid")
		if humanoid then
			cam.CameraSubject = humanoid
		end
	end
end

-- A new life looks the way its spawn faces (the first-person camera keeps the last one's).
local function face(body: Model)
	local at = body:GetAttribute("ArenaCFrame")
	if typeof(at) ~= "CFrame" then
		return
	end
	local look = at.LookVector
	for _ = 1, FACE_FRAMES do
		RunService.RenderStepped:Wait()
		local cam = Workspace.CurrentCamera
		if not cam or player.Character ~= body or cam.CameraType == Enum.CameraType.Scriptable then
			continue
		end
		cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + look)
	end
end

-- Top bar ---------------------------------------------------------------------------------------

type Card = {
	holder: Frame,
	cell: CanvasGroup,
	head: ImageLabel,
	dead: ImageLabel,
	pop: UIScale,
	kills: TextLabel,
	killsPop: UIScale,
	shownKills: number,
	place: number,
	foot: Frame,
	mine: Frame,
	crown: Frame,
	up: boolean?,
	foe: boolean?,
}

local function startTopBar()
	local gui = WaitGui("ArenaTopBar") :: ScreenGui
	gui.Enabled = true
	local root = need(gui, "Root") :: Frame
	local fit = need(root, "Fit") :: UIScale
	fit:SetAttribute("CustomFit", true) -- this sets it (like the duel bar): Shared/UiLayout must not write it too
	local bar = need(root, "Bar") :: Frame
	local timer = need(need(bar, "Centre"), "Timer") :: Frame
	local clock = need(timer, "Clock") :: Frame
	local time = need(clock, "Time") :: TextLabel
	local icon = need(clock, "Icon") :: ImageLabel
	local info = need(timer, "Info") :: TextLabel
	local hint = need(root, "Hint") :: CanvasGroup
	local hintPop = need(hint, "Pop") :: UIScale
	local hintLabel = need(hint, "Label") :: TextLabel
	local hintWhen = need(hint, "When") :: TextLabel
	local timerPop = need(timer, "Pop") :: UIScale
	ArenaArt.replace(icon, "Stopwatch")
	ArenaArt.set(need(hint, "Picture") :: ImageLabel, "PowerReady")
	local skull = ArenaArt.id("Skull")
	local sides = { need(bar, "Left") :: Frame, need(bar, "Right") :: Frame }
	-- team match: the duel bar's two sides, mine on the left
	local ally, enemy = need(bar, "AllyTeam") :: Frame, need(bar, "EnemyTeam") :: Frame
	local teamPlayers = {
		need(need(ally, "Body"), "Players") :: Frame,
		need(need(enemy, "Body"), "Players") :: Frame,
	}
	local teamScores: { { value: TextLabel, shadow: TextLabel, pop: UIScale, shown: number } } = {}
	for i, team in { ally, enemy } do
		local inner = need(need(need(team, "Body"), "Score"), "Inner")
		teamScores[i] = {
			value = need(inner, "Value") :: TextLabel,
			shadow = need(inner, "Shadow") :: TextLabel,
			pop = need(inner, "Pop") :: UIScale,
			shown = -1,
		}
	end
	local queue = need(root, "Queue") :: CanvasGroup
	local queueLabel = need(queue, "Label") :: TextLabel
	local queueWhen = need(queue, "When") :: TextLabel
	local template = need(need(UiRoot.templates(), "Arena"), "Card") :: Frame
	local home = root.Position
	local cards: { [string]: Card } = {}
	local lastStage, lastMatch = 0, 0
	local lastSecond = -1
	local wasOwed = 0

	local function newCard(): Card
		local holder = template:Clone()
		local cell = need(holder, "Cell") :: CanvasGroup
		local foot = need(cell, "Foot") :: Frame
		local dead = Instance.new("ImageLabel")
		dead.Name = "Dead"
		dead.AnchorPoint = Vector2.new(0.5, 0.5)
		dead.Position = UDim2.fromScale(0.5, 0.42)
		dead.Size = UDim2.fromOffset(26, 26)
		dead.BackgroundTransparency = 1
		dead.ScaleType = Enum.ScaleType.Fit
		dead.ZIndex = foot.ZIndex + 1
		dead.Image = skull
		dead.Visible = false
		dead.Parent = cell
		local pop = need(cell, "Pop") :: UIScale
		pop.Scale = 0.6
		tween(pop, 0.3, { Scale = 1 })
		ArenaArt.crown(need(holder, "Crown"))
		return {
			holder = holder,
			cell = cell,
			head = need(cell, "Headshot") :: ImageLabel,
			dead = dead,
			pop = pop,
			kills = need(foot, "Kills") :: TextLabel,
			killsPop = need(need(foot, "Kills"), "Pop") :: UIScale,
			shownKills = -1,
			place = 0,
			foot = foot,
			mine = need(cell, "Mine") :: Frame,
			crown = need(holder, "Crown") :: Frame,
			up = nil,
			foe = nil,
		}
	end

	local function cellColor(mine: boolean, foe: boolean): Color3
		return if mine then MINE_CELL elseif foe then FOE_CELL else CELL
	end

	local function setUp(c: Card, up: boolean, mine: boolean, foe: boolean)
		if c.up == up then
			return
		end
		local first = c.up == nil
		c.up = up
		c.dead.Visible = not up and skull ~= ""
		local t = if first then 0 else 0.3
		tween(c.cell, t, {
			BackgroundColor3 = if not up then CELL_DOWN else cellColor(mine, foe),
		})
		tween(c.head, t, {
			ImageColor3 = if up then WHITE else DOWN_TINT,
			ImageTransparency = if up then 0 else 0.5,
		})
		if not first then
			c.pop.Scale = if up then 1.12 else 0.88
			tween(c.pop, 0.3, { Scale = 1 })
		end
	end

	-- my kills land with the skull that flies to the card (Util/ArenaCombo)
	local holding = false
	local function bump(c: Card, row: ArenaState.Row, mine: boolean)
		c.kills.Text = tostring(row.kills)
		c.killsPop.Scale = if mine then 1.9 else 1.45
		tween(c.killsPop, 0.45, { Scale = 1 })
		c.cell.BackgroundColor3 = if mine then GOLD else KILL_LIT
		local side = ArenaState.mySide()
		local foe = row.side ~= nil and row.side ~= side
		tween(c.cell, 0.5, {
			BackgroundColor3 = if not row.alive then CELL_DOWN else cellColor(mine, foe),
		})
		c.pop.Scale = if mine then 1.26 else 1.1
		tween(c.pop, 0.34, { Scale = 1 })
	end
	ArenaKillFx.setCard(function(): GuiObject?
		local c = cards[ArenaState.myId()]
		return if c and root.Visible and gui.Enabled then c.cell else nil
	end, function()
		holding = false
		local c = cards[ArenaState.myId()]
		for _, row in ArenaState.rows() do
			if c and row.id == ArenaState.myId() and row.kills >= c.shownKills then
				c.shownKills = row.kills
				bump(c, row, true)
			end
		end
	end)

	local function sync()
		local rows = ArenaState.rows()
		local limit = if UiLayout.family() == "Phone" then PHONE_CARDS else Config.TOP_CARDS
		local mySide = ArenaState.mySide()
		local asTeams = ArenaState.teams() and mySide ~= nil
		for i, frame in { ally, enemy } do
			frame.Visible = asTeams
			sides[i].Visible = not asTeams
		end
		local shown: { any } = {}
		if asTeams then
			-- each side on its own end, best nearest the clock
			for side = 1, 2 do
				local own: { any } = {}
				for _, row in rows do
					if (row.side == mySide) == (side == 1) then
						table.insert(own, row)
					end
				end
				for _, row in ArenaRules.shown(own, ArenaState.myId(), limit // 2) do
					table.insert(shown, row)
				end
			end
			local arena = ArenaState.get()
			local totals = arena and arena.score
			if totals then
				for i, t in teamScores do
					local n = totals[if i == 1 then mySide :: number else 3 - (mySide :: number)]
						or 0
					if n ~= t.shown then
						t.value.Text, t.shadow.Text = tostring(n), tostring(n)
						if t.shown >= 0 and n > t.shown then
							t.pop.Scale = 1.25
							tween(t.pop, 0.34, { Scale = 1 })
						end
						t.shown = n
					end
				end
			end
		else
			shown = ArenaRules.shown(rows, ArenaState.myId(), limit)
		end
		local leader = ArenaState.leader()
		local seen: { [string]: boolean } = {}
		local half = math.ceil(#shown / 2)
		for i, row in shown :: { ArenaState.Row } do
			seen[row.id] = true
			local c = cards[row.id]
			if not c then
				c = newCard()
				cards[row.id] = c
			end
			local mine = row.id == ArenaState.myId()
			c.mine.Visible = mine
			c.crown.Visible = row.id == leader
			if c.shownKills ~= row.kills then
				local rose = c.shownKills >= 0 and row.kills > c.shownKills
				holding = mine and rose and ArenaKillFx.landsIn() > 0
				if rose and not holding then
					bump(c, row, mine) -- a kill: the number jumps and the card lights up
				elseif not holding then
					c.kills.Text = tostring(row.kills)
				end
				if c.shownKills > row.kills then
					-- a kill lost (a knife, a fall): red, and the number drops
					c.killsPop.Scale = 0.5
					tween(c.killsPop, 0.45, { Scale = 1 })
					c.kills.TextColor3 = DANGER
					tween(c.kills, 1.2, { TextColor3 = WHITE })
				end
				c.shownKills = row.kills
			end
			if c.place > i and c.place ~= 0 then -- moved up
				c.pop.Scale = math.max(c.pop.Scale, 1.12)
				tween(c.pop, 0.3, { Scale = 1 })
			end
			c.place = i
			c.foot.Visible = c.kills.TextSize * fit.Scale >= MIN_TEXT - 2
			PlayerTags.loadHeadshot(c.head, row.portrait, HEAD)
			local foe = asTeams and row.side ~= mySide
			if c.foe ~= foe then
				c.foe = foe
				c.up = nil
			end
			setUp(c, row.alive, mine, foe)
			-- (an ally row is read towards the clock: its best stands last)
			c.holder.LayoutOrder = if asTeams and not foe then -i else i
			local side = if asTeams
				then teamPlayers[if foe then 2 else 1]
				else sides[if i <= half then 1 else 2]
			if c.holder.Parent ~= side then
				c.holder.Parent = side
			end
		end
		for id, c in cards do
			if not seen[id] then
				c.holder:Destroy()
				cards[id] = nil
			end
		end
	end

	-- Like the duel's bar (TopBarController): the screen height sets it, then whatever is beside it in its row, else it
	-- drops under Roblox's buttons.
	local function refit()
		local size = gui.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local phone = UiLayout.family() == "Phone"
		local width = math.max(bar.AbsoluteSize.X / math.max(fit.Scale, 0.01), 1)
		local natural = math.min(
			if phone then 0.115 * size.Y / BAR_H else size.Y / DESIGN_H,
			size.X * 0.96 / width
		)
		local scale, newHome, foot = TopBarController.place(gui, home, natural, width)
		if root.Position ~= newHome then
			root.Position = newHome
		end
		if math.abs(scale - fit.Scale) > 0.01 * fit.Scale then
			fit.Scale = math.max(scale, 0.05)
		end
		if gui:GetAttribute("BarFoot") ~= foot then
			gui:SetAttribute("BarFoot", foot)
		end
		-- the stage and the hint keep a readable size, whatever the bar shrank to
		local small = math.max(15, math.ceil(MIN_TEXT / math.max(fit.Scale, 0.05)))
		hintLabel.TextSize, hintWhen.TextSize = small, small
		hint.Size = UDim2.fromOffset(0, small + 15)
		queueLabel.TextSize, queueWhen.TextSize = small, small
		queue.Size = UDim2.fromOffset(0, small + 15)
		info.TextSize = math.min(small, 26)
	end

	local function refresh()
		local phase = MatchState.phase()
		-- over a phone's power cards there is room for the respawn strip only
		local cover = DraftController.isOpen() and UiLayout.family() == "Phone"
		root.Visible = phase == "Live" and not cover
		if not root.Visible then
			return
		end
		local left = MatchState.timeLeft()
		local second = math.ceil(left)
		time.Text = clockText(left)
		local urgent = second <= URGENT
		time.TextColor3 = if urgent then DANGER else WHITE
		icon.ImageColor3 = time.TextColor3
		if urgent and second ~= lastSecond and second >= 1 then
			timerPop.Scale = 1.08
			tween(timerPop, 0.3, { Scale = 1 })
			UiSound.play(if second == 1 then "TickFinal" else "Tick")
		end
		lastSecond = second
		local arena = ArenaState.get()
		if arena then
			info.Text = `STAGE {arena.stage}`
			if arena.stage ~= lastStage or arena.id ~= lastMatch then
				if lastStage ~= 0 and arena.id == lastMatch then
					UiSound.play("Fight")
					timerPop.Scale = 1.12
					tween(timerPop, 0.36, { Scale = 1 })
				end
				if arena.id ~= lastMatch then
					ArenaKillFx.reset()
				end
				lastStage, lastMatch = arena.stage, arena.id
			end
		end
		local searching = StateValues.get(player, "QueueStatus") == "searching"
		queue.Visible = searching
		if searching then
			local duel = LobbyConfig.MODE_BY_ID[StateValues.get(player, "QueueMode") or ""]
			local since = StateValues.get(player, "QueueSince")
			queueLabel.Text = if duel then duel.title else "DUEL"
			queueWhen.Text = "FINDING PLAYERS "
				.. clockText(
					if typeof(since) == "number" then Workspace:GetServerTimeNow() - since else 0
				)
			queue.Position =
				UDim2.new(0.5, 0, 0, if hint.Visible then 90 + hint.Size.Y.Offset else 86)
		end
		local owed = StateValues.get(player, "ArenaOwed")
		local n = if typeof(owed) == "number" then owed else 0
		hint.Visible = n > 0 and Health.isAlive(myBody()) and not MatchHudController.cueUp()
		hintLabel.Text = if n > 1 then `{n} POWERS READY` else "POWER READY"
		if n > wasOwed and hint.Visible then
			hint.GroupTransparency = 1
			hintPop.Scale = 1.25
			tween(hint, 0.24, { GroupTransparency = 0 })
			tween(hintPop, 0.36, { Scale = 1 })
		end
		wasOwed = n
	end

	ArenaState.changed:Connect(function()
		sync()
		if MatchState.phase() == "Live" then
			ArenaKillFx.leader(ArenaState.leader())
		end
	end)
	sync()
	local since = 0
	RunService.Heartbeat:Connect(function(dt: number)
		since += dt
		if since >= TICK then
			since = 0
			refresh()
		end
	end)
	task.spawn(function()
		while true do
			refit()
			task.wait(0.5)
		end
	end)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refit)
end

-- Respawn strip ------------------------------------------------------------------------------------

local respawnAt = 0
local lostNow = 0 -- kills my last death cost
local pickNext = false -- it gives a power pick

local leaving = false
local function leaveNow()
	if leaving then
		return
	end
	leaving = true
	UiSound.play("Back")
	Net.event("Arena"):FireServer("Leave")
	task.delay(3, function()
		leaving = false
	end)
end

local function startRespawn()
	local gui = WaitGui("ArenaRespawn") :: ScreenGui
	local canvas = need(gui, "Canvas") :: Frame
	local holder = need(canvas, "Holder") :: Frame
	local pop = need(holder, "Pop") :: UIScale
	local strip = need(holder, "Strip") :: CanvasGroup
	local cell = need(strip, "Cell") :: Frame
	local headshot = need(cell, "Headshot") :: ImageLabel
	local team = need(strip, "Team") :: Frame
	local name = need(team, "Label") :: TextLabel
	local cap = need(strip, "Cap") :: ImageLabel
	local weapon = need(strip, "Weapon") :: ImageLabel
	local gunInfo = need(strip, "Info") :: Frame
	local gunName = need(gunInfo, "Gun") :: TextLabel
	local gunHead = need(gunInfo, "Head") :: TextLabel
	local headWord = gunHead.Text
	local title = need(strip, "Title") :: Frame
	local titleLabel = need(title, "Label") :: TextLabel
	local count = need(strip, "Count") :: Frame
	local value = need(count, "Value") :: TextLabel
	local unit = need(count, "Unit") :: TextLabel
	local gaps = { need(strip, "Gap1"), need(strip, "Gap2"), need(strip, "Gap3") }
	local elim = need(canvas, "Elim") :: Frame
	local elimPop = need(elim, "Pop") :: UIScale
	local eCard = need(elim, "Card") :: CanvasGroup
	local eHead = need(need(eCard, "Cell"), "Headshot") :: ImageLabel
	local eBy = need(eCard, "By") :: TextLabel
	local eName = need(eCard, "Killer") :: TextLabel
	local eLost = need(eCard, "Lost") :: TextLabel
	local eGun = need(eCard, "Gun") :: Frame
	local eWeapon = need(eGun, "Weapon") :: ImageLabel
	local eGunName = need(eGun, "GunName") :: TextLabel
	local eHeadIcon = need(eGun, "HeadIcon") :: ImageLabel
	local ribbon = need(elim, "Ribbon") :: Frame
	local ribbonPop = need(ribbon, "Pop") :: UIScale
	local lobby = need(elim, "Lobby") :: GuiButton
	local again = need(elim, "Respawn") :: GuiButton
	local againFace = need(again, "Face") :: CanvasGroup
	local againPop = need(againFace, "Pop") :: UIScale
	local againFill = need(againFace, "Fill") :: Frame
	local againWords = need(againFace, "Words")
	local againLabel = need(againWords, "Label") :: TextLabel
	local againKey = need(againWords, "Key") :: Frame
	ArenaArt.set(need(ribbon, "Picture") :: ImageLabel, "Skull")
	ArenaArt.set(eHeadIcon, "Headshot")
	eHeadIcon.Visible = false
	ArenaArt.set(need(need(need(lobby, "Face"), "Words"), "Picture") :: ImageLabel, "Leave")
	local elimShown, asked, lit, picked = false, false, false, false
	local bottom: ScreenGui? = nil
	local shown = false
	local killedBy: any = nil
	local coveredSettings: ScreenGui? = nil

	gui.Enabled = false
	local titlePicture = need(title, "Picture") :: ImageLabel
	local function fill(k: any, picking: boolean, entering: boolean)
		local known = k ~= nil
		cell.Visible, team.Visible, cap.Visible = known, known, known
		weapon.Visible = known and k.weapon ~= ""
		gunInfo.Visible = known
		for _, gap in gaps do
			(gap :: Frame).Visible = known
		end
		title.Visible = not known
		if not known then
			ArenaArt.set(titlePicture, if entering then "PowerReady" else "Eliminated")
		end
		titleLabel.Text = if lostNow > 0 and not entering
			then `YOU LOSE {counted(lostNow, "KILL")}`
			elseif entering and not picking then "JOINING"
			elseif entering then "PICK A POWER"
			else "ELIMINATED"
		if known then
			headshot.Image = k.image
			name.Text = string.upper(k.name)
			weapon.Image = k.weapon
			weapon.Size = if k.isMod then UDim2.fromOffset(44, 44) else UDim2.fromOffset(120, 44)
			gunName.Text = string.upper(k.gun)
			gunHead.Visible = k.head or lostNow > 0
			gunHead.Text = if lostNow > 0 then `YOU LOSE {counted(lostNow, "KILL")}` else headWord
		end
	end

	-- Back in now, not at the end of the count (the server has the last word on how soon).
	local function ask()
		if elimShown and not asked and not pickNext then
			asked = true
			UiSound.play("Confirm")
			UiMotion.confirmPress(againFace)
			Net.event("Arena"):FireServer("Respawn")
		end
	end
	UiMotion.button(again, againPop, ask, {
		enabled = function(): boolean
			return not pickNext
		end,
	})
	UiMotion.button(lobby, need(need(lobby, "Face"), "Pop") :: UIScale, leaveNow)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if
			(input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonA)
			and elimShown
			and not GuiService.MenuIsOpen
			and UserInputService:GetFocusedTextBox() == nil
		then
			ask()
		end
	end)

	local function fillElim(k: any)
		local known = k ~= nil
		eBy.Visible = known
		eName.Text = if known
			then string.upper(k.name)
			elseif lostNow > 0 then "YOU FELL"
			else "NOBODY"
		eHead.Image = if known then k.image else ArenaArt.id("Eliminated")
		eLost.Visible = lostNow > 0
		eLost.Text = `YOU LOSE {counted(lostNow, "KILL")}`
		eGun.Visible = known and k.gun ~= ""
		if known then
			eWeapon.Image = k.weapon
			eWeapon.Size = if k.isMod then UDim2.fromOffset(72, 72) else UDim2.fromOffset(176, 68)
			eGunName.Text = string.upper(k.gun)
			eHeadIcon.Visible = k.head == true
		end
	end

	local function showElim(on: boolean)
		if elimShown == on then
			return
		end
		elimShown = on
		asked, lit = false, false
		elim.Visible = on
		CameraController.freeMouse("ArenaElim", on)
		local hud = player.PlayerGui:FindFirstChild("BottomHud")
		if on then
			ArenaKillFx.over()
		end
		if on and hud and hud:IsA("ScreenGui") and hud.Enabled then
			hud.Enabled = false -- nothing on it counts while down, and the card stands there
			bottom = hud
		elseif not on and bottom then
			bottom.Enabled = true
			bottom = nil
		end
		if not on then
			return
		end
		-- the card comes up, the ribbon slams onto it
		eCard.GroupTransparency = 1
		tween(eCard, 0.18, { GroupTransparency = 0 })
		elimPop.Scale = 0.9
		tween(elimPop, 0.26, { Scale = 1 })
		ribbonPop.Scale = 1.9
		ribbon.Rotation = -14
		tween(ribbonPop, 0.16, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(ribbon, 0.16, { Rotation = -3 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end

	local function stepElim()
		local feed = player.PlayerGui:FindFirstChild("KillFeed")
		local killPop = feed and feed:FindFirstChild("KillPop", true)
		if killPop and killPop:IsA("GuiObject") and killPop.Visible then
			killPop.Visible = false -- (the last kill of this life: the card stands there)
		end
		local left = math.max(respawnAt - Workspace:GetServerTimeNow(), 0)
		local done = 1 - math.clamp(left / Config.RESPAWN, 0, 1)
		againFill.Size = UDim2.fromScale(if pickNext then 0 else done, 1)
		local soon = Config.RESPAWN - left >= Config.RESPAWN_EARLY and not pickNext
		againLabel.Text = if pickNext then "POWER PICK" elseif asked then "RESPAWNING" else "RESPAWN"
		againKey.Visible = InputGlyphs.shows(againKey) and not pickNext and not asked
		-- the words go dark as the gold passes under them
		againLabel.TextColor3 = if not pickNext and done > 0.5 then INK else WHITE
		if soon and not lit then
			lit = true
			againPop.Scale = 1.05
			tween(againPop, 0.3, { Scale = 1 })
		end
	end

	local function refresh()
		local body = myBody()
		local down = body ~= nil and Health.isDowned(body)
		local picking = DraftController.isOpen()
		local live = MatchState.phase() == "Live"
		local entering = body == nil
		local on = picking
		-- (once this death's power is picked only the way back in is left: the card stays away)
		picked = down and (picked or picking)
		local card = down and live and not picked
		if (on or card) and down and not killedBy then
			killedBy = SpectateController.killedBy()
		elseif not down then
			killedBy = nil
		end
		if card then
			fillElim(killedBy)
			gui.Enabled = true
		end
		showElim(card)
		if card then
			stepElim()
		end
		if on then
			fill(if down then killedBy else nil, picking, entering)
			local left = if picking
				then DraftController.timeLeft()
				else respawnAt - Workspace:GetServerTimeNow()
			value.Text = tostring(math.max(math.ceil(left), 0))
			value.TextColor3 = if picking and left <= 3 then GOLD else WHITE
			unit.Text = if picking then "TO PICK" else "RESPAWN"
			-- a phone's cards start under this strip (Util/DraftScreen)
			local settings = player.PlayerGui:FindFirstChild("MatchSettingsTopbar")
			if
				picking
				and settings
				and settings:IsA("ScreenGui")
				and settings.Enabled
				and UiLayout.family() == "Phone"
			then
				settings.Enabled = false -- its buttons stand on the cards there
				coveredSettings = settings
			end
			local foot = math.round(
				holder.AbsolutePosition.Y + GuiService:GetGuiInset().Y + holder.AbsoluteSize.Y
			)
			if gui:GetAttribute("BarFoot") ~= foot then
				gui:SetAttribute("BarFoot", foot)
			end
		end
		if not picking and coveredSettings then
			coveredSettings.Enabled = true
			coveredSettings = nil
		end
		if on == shown then
			return
		end
		shown = on
		holder.Visible = true
		if on then
			gui.Enabled = true
			pop.Scale = 0.92
			strip.GroupTransparency = 1
			tween(pop, 0.24, { Scale = 1 })
			tween(strip, 0.24, { GroupTransparency = 0 })
		else
			tween(strip, 0.14, { GroupTransparency = 1 })
			task.delay(0.16, function()
				if not shown then
					holder.Visible = false
					gui.Enabled = elimShown
				end
			end)
		end
	end
	Net.event("Arena").OnClientEvent:Connect(function(kind: unknown, data: unknown)
		if kind == "Down" and typeof(data) == "table" then
			local at = (data :: any).respawnAt
			respawnAt = if typeof(at) == "number" then at else 0
			local lost = (data :: any).lost
			lostNow = if typeof(lost) == "number" then lost else 0
			pickNext = (data :: any).pick == true
		elseif kind == "KillHeal" and typeof(data) == "number" and data > 0 then
			ArenaKillFx.healed(data)
		elseif kind == "Moved" then
			ArenaKillFx.moved()
		end
	end)
	RunService.Heartbeat:Connect(refresh)
end

-- The crown and the spawn shield -------------------------------------------------------------------------

local function startWorld()
	local template = need(need(UiRoot.templates(), "Arena"), "Crown") :: Frame
	local board = Instance.new("BillboardGui")
	board.Name = "ArenaCrown"
	board.Size = UDim2.fromScale(1.5, 1.15)
	board.StudsOffsetWorldSpace = Vector3.new(0, 1.9, 0)
	board.MaxDistance = 260
	board.LightInfluence = 0
	board.ResetOnSpawn = false
	board.Enabled = false
	local crown = template:Clone()
	crown.Position = UDim2.fromScale(0.5, 0.5)
	crown.Size = UDim2.fromScale(1, 1)
	crown.Visible = true
	ArenaArt.crown(crown)
	crown.Parent = board
	board.Parent = player:WaitForChild("PlayerGui")

	local ghosts: { [BasePart]: boolean } = {}
	local function ghost(body: Model, on: boolean)
		for _, d in body:GetDescendants() do
			if not d:IsA("BasePart") then
				continue
			end
			if on and not ghosts[d] and d.LocalTransparencyModifier < GHOST then
				d.LocalTransparencyModifier = GHOST
				ghosts[d] = true
			elseif not on and ghosts[d] then
				ghosts[d] = nil
				if math.abs(d.LocalTransparencyModifier - GHOST) < 1e-3 then
					d.LocalTransparencyModifier = 0
				end
			end
		end
	end
	local shielded: { [Model]: boolean } = {}

	while true do
		local leader = ArenaState.leader()
		local head: BasePart? = nil
		for _, row in ArenaState.rows() do
			if row.id == leader and row.id ~= ArenaState.myId() then
				local body = bodyOf(row)
				local part = body and Health.isAlive(body) and body:FindFirstChild("Head")
				head = if part and part:IsA("BasePart") then part else nil
			end
		end
		board.Adornee = head
		board.Enabled = head ~= nil
		board.StudsOffsetWorldSpace = Vector3.new(0, 1.9 + math.sin(os.clock() * 2.6) * 0.12, 0)
		local now = Workspace:GetServerTimeNow()
		for _, body in Fighters.bodies() do
			local untilT = body:GetAttribute("SpawnShield")
			local on = typeof(untilT) == "number" and untilT > now and body ~= player.Character
			if on or shielded[body] then
				ghost(body, on)
				shielded[body] = if on then true else nil
			end
		end
		for body in shielded do
			if not body.Parent then
				shielded[body] = nil
			end
		end
		task.wait(TICK)
	end
end

-- Between two matches --------------------------------------------------------------------------------------

local function startResults()
	local gui = WaitGui("ArenaResults") :: ScreenGui
	local canvas = need(gui, "Canvas") :: Frame
	local page = need(canvas, "Results") :: Frame
	local headline = need(page, "Headline") :: CanvasGroup
	local headPop = need(headline, "Pop") :: UIScale
	local title = need(headline, "Title") :: TextLabel
	local titleKills = need(headline, "Kills") :: TextLabel
	local three = need(page, "Three") :: Frame
	local you = need(page, "You") :: Frame
	local youLabel = need(you, "Label") :: TextLabel
	local youLine = need(you, "Line") :: TextLabel
	local foot = need(canvas, "Foot") :: Frame
	local nextLabel = need(foot, "Next") :: TextLabel
	local leave = need(foot, "Leave") :: GuiButton
	local leaveFace = need(leave, "Face") :: GuiObject
	local shownNow = false
	gui.Enabled = false

	ArenaArt.crown(need(headline, "Crown"))
	ArenaArt.set(need(page, "Rays") :: ImageLabel, "WinnerRays")
	for place = 1, Config.TOP_FACES do
		local block = need(need(three, "Place" .. place), "Block")
		local number = need(block, "Place") :: TextLabel
		number.Visible = not ArenaArt.set(need(block, "Badge") :: ImageLabel, "Place" .. place)
	end
	UiMotion.button(leave, need(leaveFace, "Pop") :: UIScale, leaveNow)

	-- What the match paid (ProgressEvent, a moment after it ends): coins, the level bar, then whatever is worth a word:
	-- a level up, a gun that levelled, the First Win, a pack. It waits for the results and never moves the rest.
	local pay = need(page, "Pay") :: CanvasGroup
	local payPop = need(pay, "Pop") :: UIScale
	local payCoins = need(pay, "Coins") :: TextLabel
	local payLevel = need(pay, "Level") :: TextLabel
	local payFill = need(need(pay, "Track"), "Fill") :: Frame
	local payXp = need(pay, "Xp") :: TextLabel
	local payExtra = need(pay, "Extra") :: TextLabel;
	(need(pay, "Coin") :: ImageLabel).Image = COIN
	local gain: any = nil
	local function showPay()
		local g = gain
		local arena = ArenaState.get()
		if
			not g
			or not gui.Enabled
			or not arena
			or arena.part ~= "results"
			or g.arenaResult ~= arena.id
		then
			return
		end
		gain = nil
		payCoins.Text = `+{g.arenaCoins or 0}`
		payXp.Text = `+{g.arenaXp or 0} XP`
		payLevel.Text = `LV {g.levelTo or 1}`
		local toNext = Progression.xpToNext(if typeof(g.levelTo) == "number" then g.levelTo else 1)
		local shown = StateValues.get(player, "XpShare")
		local share = if typeof(shown) == "number" then math.clamp(shown, 0, 1) else 0
		local before = math.clamp(share - (g.xp or 0) / toNext, 0, 1)
		payFill.Size = UDim2.fromScale(if g.levelTo ~= g.levelFrom then 0 else before, 1)
		tween(payFill, 0.8, { Size = UDim2.fromScale(share, 1) })
		local words: { string } = {}
		if g.levelTo ~= g.levelFrom then
			table.insert(words, "LEVEL UP")
		end
		for _, gun in g.guns or {} do
			if gun.to > gun.from then
				local w = Weapons.get(gun.id)
				table.insert(
					words,
					`{string.upper(if w then w.displayName else gun.id)} LV {gun.to}`
				)
				break
			end
		end
		if g.welcome then
			table.insert(words, 1, `WELCOME BONUS +{g.welcome}`)
		end
		if g.firstWin then
			table.insert(words, "FIRST WIN")
		end
		if g.streakTo and g.streakTo > (g.streakFrom or 0) and g.streakTo >= 2 then
			table.insert(words, `{g.streakTo} WINS IN A ROW`)
		end
		if g.packGift then
			table.insert(words, "FREE PACK")
		end
		if g.arenaDailyCapped then
			table.insert(words, 1, "DAILY COIN LIMIT")
		end
		payExtra.Text = table.concat(words, "  ·  ", 1, math.min(#words, 2))
		pay.Visible = true
		pay.GroupTransparency = 1
		tween(pay, 0.2, { GroupTransparency = 0 })
		payPop.Scale = 1.12
		tween(payPop, 0.36, { Scale = 1 })
	end
	LobbyNet.event("ProgressEvent").OnClientEvent:Connect(function(payload: any)
		local arena = ArenaState.get()
		if
			typeof(payload) == "table"
			and payload.kind == "gain"
			and arena
			and payload.arenaResult == arena.id
		then
			gain = payload
			showPay()
		end
	end)

	-- The headline slams in, the plates come up one after another, the winner's last.
	local function showResults(all: { ArenaState.Row }, arena: ArenaState.State)
		local rows = all
		local side = if arena.mode == "tdm" then arena.winner else nil
		local mySide: number? = nil
		for _, row in all do
			if row.id == ArenaState.myId() then
				mySide = row.side
			end
		end
		if side then
			rows = {}
			for _, row in all do
				if row.side == side then
					table.insert(rows, row)
				end
			end
			local totals = arena.score or { 0, 0 }
			local won = side ~= 0 and side == mySide
			title.Text = if side == 0
				then "NO WINNER"
				elseif won then "YOUR TEAM WINS"
				else "ENEMY TEAM WINS"
			local mine = mySide or 1
			titleKills.Text = `{totals[mine] or 0} - {totals[3 - mine] or 0}`
		end
		local first = rows[1]
		if first and not side then
			local mine = first.id == ArenaState.myId()
			title.Text = if mine then "YOU WIN" else `{string.upper(first.name)} WINS`
			titleKills.Text = killsText(first.kills)
		end
		headline.GroupTransparency = 1
		headPop.Scale = 1.5
		tween(headline, 0.18, { GroupTransparency = 0 })
		tween(headPop, 0.36, { Scale = 1 })
		for place = 1, Config.TOP_FACES do
			local f = need(three, "Place" .. place) :: CanvasGroup
			local row = rows[place]
			f.Visible = row ~= nil
			if row then
				local portrait = need(f, "Portrait") :: ImageLabel
				portrait.Image = PlayerTags.headshot(row.portrait, HEAD)
				local rowName = need(f, "PlayerName") :: TextLabel
				rowName.Text = string.upper(row.name)
				local kills = need(f, "Kills") :: TextLabel
				kills.Text = killsText(row.kills)
				UiMotion.popIn(need(f, "Pop") :: UIScale, (Config.TOP_FACES - place) * 0.12)
			end
		end
		for place, row in all do
			if row.id == ArenaState.myId() then
				youLabel.Text = if place == 1 then "YOU CAME FIRST" else `YOU CAME {ordinal(place)}`
				youLabel.TextColor3 = if place == 1 then GOLD else WHITE
				youLine.Text = string.format(
					"%s  ·  %s  ·  %s",
					killsText(row.kills),
					counted(row.deaths, "DEATH"),
					counted(row.assists, "ASSIST")
				)
			end
		end
	end

	local function refresh()
		local arena = ArenaState.get()
		-- (the vote is the lobby's; the last part is the next match's first cards: DraftController)
		local on = MatchState.phase() == Config.PHASE_BREAK
			and arena ~= nil
			and arena.part == "results"
		if arena and on ~= shownNow then
			shownNow = on
			pay.Visible = false
			gui.Enabled = false -- they come in over the last pose of the winners' cutscene (ArenaFinale says when)
			if not on then
				ArenaFinale.stop() -- (it puts the cursor away)
			end
			CameraController.setCursorVisible(on)
			CoreUi.menuMode(on)
			if on then
				setWatching(false)
				local rows = arena.results or {}
				ArenaFinale.play(rows, if arena.mode == "tdm" then arena.winner else nil, function()
					gui.Enabled = true
					showResults(rows, arena)
					task.delay(0.5, showPay)
				end)
			end
		end
		if on then
			nextLabel.Text = `MAP VOTE IN {math.max(math.ceil(MatchState.timeLeft()), 0)}`
		end
	end
	RunService.Heartbeat:Connect(refresh)
end

-- LOBBY beside the settings button: a click, or its key held a moment (a tap is too easy to make in a fight).
local function startLeave()
	local gui = WaitGui("ArenaLeave") :: ScreenGui
	local button = need(gui, "Lobby") :: GuiButton
	local plate = need(button, "Face") :: CanvasGroup
	local fill = need(plate, "Fill") :: Frame
	ArenaArt.set(need(need(plate, "Words"), "Picture") :: ImageLabel, "Leave")
	UiMotion.button(button, need(plate, "Pop") :: UIScale, leaveNow)
	local held = 0
	RunService.Heartbeat:Connect(function(dt: number)
		local family = UiLayout.family()
		gui.Enabled = family ~= "Phone"
			and family ~= "Tablet"
			and not DraftController.isOpen()
			and MatchState.phase() == "Live"
		local down = InputController.isDown("RangeLeave")
			and UserInputService:GetFocusedTextBox() == nil
			and not DraftController.isOpen() -- (the D-pad moves between the cards there)
			and not GuiService.MenuIsOpen
		held = if down then held + dt else math.max(held - dt * 4, 0)
		fill.Size = UDim2.new(math.clamp(held / Config.LEAVE_HOLD, 0, 1), 0, 0, 4)
		if held >= Config.LEAVE_HOLD then
			held = 0
			leaveNow()
		end
	end)
end

-- The server deals the first cards once these screens are up and no cover is over them.
local function sayReady()
	while ArenaState.model() == nil do
		task.wait(TICK)
	end
	task.wait(0.2)
	while
		player:GetAttribute("DuelLoading") == true
		or player:GetAttribute("LoadingScreen") == true
	do
		task.wait(TICK)
	end
	Net.event("Arena"):FireServer("Ready")
end

function ArenaHudController.start()
	if not ArenaState.on() then
		return
	end
	ArenaState.listen()
	task.spawn(ArenaArt.preload)
	task.spawn(startTopBar)
	task.spawn(startRespawn)
	task.spawn(startResults)
	task.spawn(startLeave)
	task.spawn(startWorld)
	task.spawn(ArenaKillFx.start)
	task.spawn(sayReady)
	player.CharacterAdded:Connect(function(body: Model)
		setWatching(false)
		task.spawn(face, body)
	end)
	while true do
		setWatching(myBody() == nil and ArenaState.model() ~= nil and not ArenaFinale.active())
		task.wait(TICK)
	end
end

return ArenaHudController
