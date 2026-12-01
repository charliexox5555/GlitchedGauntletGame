--!strict
-- The arena on screen (vault/01 Design/Arena Mode Plan.md; server: Services/ArenaService, which decides everything):
--  * the top bar: the match clock with the stage, one row of square player cards (best first, yours marked, dim while
--    down, a crown on the leader's) and POWER READY while a pick is owed
--  * the respawn strip: who eliminated you with what, and the count (the power cards themselves: DraftController)
--  * the arena from above while you have no body in it (the way in, between two matches)
--  * the crown over the leader's head, and a faded body while its spawn shield is up
--  * the intermission: the top three, your line, the next map, LEAVE
-- Runs only in the arena. Screens: UI.Match.ArenaTopBar / ArenaRespawn / ArenaResults (tools/studio/BuildArenaUi.luau).

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local CoreUi = require(ReplicatedStorage.Shared.CoreUi)
local Fighters = require(ReplicatedStorage.Shared.Util.Fighters)
local Health = require(ReplicatedStorage.Shared.Health)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Net = require(ReplicatedStorage.Shared.Net)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local UiLayout = require(ReplicatedStorage.Shared.UiLayout)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiRoot = require(ReplicatedStorage.Shared.UiRoot)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)

local CameraController = require(script.Parent.CameraController)
local DraftController = require(script.Parent.DraftController)
local HudController = require(script.Parent.HudController)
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
local WHITE = Color3.new(1, 1, 1)
local DANGER = Color3.fromHex("FF4D5E")
local GOLD = Color3.fromHex("FFC83D")
local NAVY = Color3.fromHex("262629")
local MINE_CELL, CELL, CELL_DOWN =
	Color3.fromHex("0D5C7A"), Color3.fromHex("2B2B2F"), Color3.fromHex("3F3F42")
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
		}
	end

	local function setUp(c: Card, up: boolean, mine: boolean)
		if c.up == up then
			return
		end
		local first = c.up == nil
		c.up = up
		c.dead.Visible = not up and skull ~= ""
		local t = if first then 0 else 0.3
		tween(c.cell, t, {
			BackgroundColor3 = if not up then CELL_DOWN elseif mine then MINE_CELL else CELL,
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

	local function sync()
		local rows = ArenaState.rows()
		local limit = if UiLayout.family() == "Phone" then PHONE_CARDS else Config.TOP_CARDS
		local shown = ArenaRules.shown(rows, ArenaState.myId(), limit)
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
				c.kills.Text = tostring(row.kills)
				if c.shownKills >= 0 and row.kills > c.shownKills then
					-- a kill: the number jumps and the card lights up
					c.killsPop.Scale = if mine then 1.9 else 1.45
					tween(c.killsPop, 0.45, { Scale = 1 })
					c.cell.BackgroundColor3 = if mine then GOLD else KILL_LIT
					tween(c.cell, 0.5, {
						BackgroundColor3 = if not row.alive
							then CELL_DOWN
							elseif mine then MINE_CELL
							else CELL,
					})
					c.pop.Scale = if mine then 1.22 else 1.1
					tween(c.pop, 0.34, { Scale = 1 })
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
			setUp(c, row.alive, mine)
			c.holder.LayoutOrder = i
			local side = sides[if i <= half then 1 else 2]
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
		local owed = StateValues.get(player, "ArenaOwed")
		local n = if typeof(owed) == "number" then owed else 0
		hint.Visible = n > 0 and Health.isAlive(myBody())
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

	local function refresh()
		local body = myBody()
		local down = body ~= nil and Health.isDowned(body)
		local picking = DraftController.isOpen()
		local live = MatchState.phase() == "Live"
		local entering = body == nil
		local on = (down and live) or picking
		if on and down and not killedBy then
			killedBy = SpectateController.killedBy()
		elseif not down then
			killedBy = nil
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
					gui.Enabled = false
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
	local shades = { need(gui, "ShadeTop") :: Frame, need(gui, "ShadeFoot") :: Frame }
	local dim = need(gui, "Dim") :: Frame
	local nextUp = need(canvas, "NextMap") :: Frame
	local maps = need(nextUp, "Maps") :: Frame
	local foot = need(canvas, "Foot") :: Frame
	local nextLabel = need(foot, "Next") :: TextLabel
	local leave = need(foot, "Leave") :: GuiButton
	local leaveFace = need(leave, "Face") :: GuiObject
	local mapTemplate = need(need(UiRoot.templates(), "Arena"), "MapCard") :: ImageButton
	local shownPart: string? = nil
	gui.Enabled = false

	ArenaArt.crown(need(headline, "Crown"))
	ArenaArt.set(need(page, "Rays") :: ImageLabel, "WinnerRays")
	for place = 1, Config.TOP_FACES do
		local block = need(need(three, "Place" .. place), "Block")
		local number = need(block, "Place") :: TextLabel
		number.Visible = not ArenaArt.set(need(block, "Badge") :: ImageLabel, "Place" .. place)
	end
	local left = false
	UiMotion.button(leave, need(leaveFace, "Pop") :: UIScale, function()
		if not left then
			left = true
			UiSound.play("Back")
			Net.event("Arena"):FireServer("Leave")
			task.delay(3, function()
				left = false
			end)
		end
	end)

	-- The headline slams in, the plates come up one after another, the winner's last.
	local function showResults(rows: { ArenaState.Row })
		local first = rows[1]
		if first then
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
		for place, row in rows do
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

	local function showVote(options: { string })
		for _, c in maps:GetChildren() do
			if c:IsA("ImageButton") then
				c:Destroy()
			end
		end
		for i, id in options do
			local card = mapTemplate:Clone()
			card.Name = id
			card.LayoutOrder = i
			local picture = need(card, "Picture") :: ImageLabel
			local map = ArenaState.map(id)
			local mapName = need(card, "MapName") :: TextLabel
			mapName.Text = string.upper(if map then map.name else id)
			for _, entry in MatchConfig.MAPS do
				if entry.id == id then
					picture.Image = (entry :: any).image or ""
				end
			end
			UiMotion.button(card, need(card, "Pop") :: UIScale, function()
				UiSound.play("Select")
				card.ImageColor3 = GOLD
				for _, other in maps:GetChildren() do
					if other:IsA("ImageButton") and other ~= card then
						other.ImageColor3 = NAVY
					end
				end
				Net.event("Arena"):FireServer("Vote", id)
			end)
			card.Parent = maps
		end
	end

	local function refresh()
		local arena = ArenaState.get()
		local between = MatchState.phase() == Config.PHASE_BREAK
		-- the last part is the next match's first cards (DraftController): this steps aside
		local shownNow = if between
				and arena
				and (arena.part == "results" or arena.part == "vote")
			then arena.part
			else nil
		if arena and shownNow ~= shownPart then
			local was = shownPart
			shownPart = shownNow
			-- the results come in over the last pose of the winners' cutscene (ArenaFinale says when)
			gui.Enabled = shownNow == "vote"
			if was == "results" then
				ArenaFinale.stop() -- (it puts the cursor away)
				CameraController.setCursorVisible(shownNow ~= nil)
			end
			if (was == nil) ~= (shownNow == nil) then
				CameraController.setCursorVisible(shownNow ~= nil)
				CoreUi.menuMode(shownNow ~= nil)
			end
			page.Visible = shownNow == "results"
			nextUp.Visible = shownNow == "vote"
			dim.Visible = shownNow == "vote"
			for _, shade in shades do
				shade.Visible = shownNow == "results"
			end
			if shownNow == "results" then
				setWatching(false)
				local rows = arena.results or {}
				ArenaFinale.play(rows, function()
					gui.Enabled = true
					showResults(rows)
				end)
			elseif shownNow == "vote" then
				UiSound.play("Open")
				showVote(arena.options or {})
			end
		end
		if shownNow then
			nextLabel.Text = `NEXT MATCH IN {math.max(math.ceil(MatchState.timeLeft()), 0)}`
		end
	end
	RunService.Heartbeat:Connect(refresh)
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
