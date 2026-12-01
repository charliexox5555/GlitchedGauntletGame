--!strict
-- What your own kills feel like in the arena, on top of the kill pop and the rising kill tone every match has
-- (Controllers/KillFeedController, Util/KillFeed): the body bursts into shards, gold pieces fly back to you (while a
-- used-up power is coming back for kills), the screen's edges flash, kills close together get their word and a higher
-- chime, taking the leader down its own, and the lead changing hands a strip under the top bar.
-- Screen: UI.Match.ArenaKill (tools/studio/BuildArenaUi.luau). No hit-stop, no camera turn (Style Bible).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local Health = require(ReplicatedStorage.Shared.Health)
local ModsConfig = require(ReplicatedStorage.Shared.Config.Mods)
local Net = require(ReplicatedStorage.Shared.Net)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local ModController = require(script.Parent.Parent.Controllers.ModController)
local ArenaArt = require(script.Parent.ArenaArt)
local ArenaState = require(script.Parent.ArenaState)
local UiSound = require(script.Parent.UiSound)
local WaitGui = require(script.Parent.WaitGui)

local ArenaKillFx = {}

local player = Players.LocalPlayer
local need = UiWait.child
local tween = UiMotion.tween

local GOLD, CORAL, WHITE =
	Color3.fromHex("FFC83D"), Color3.fromHex("FF6B57"), Color3.fromHex("F4F6F9")
local LOST = Color3.fromHex("A9B2BF")

local SHARDS = 12
local SHARD_LIFE = { 0.4, 0.75 }
local SHARD_SPEED = { 16, 34 }
local GRAVITY = 70
local PIECES = 6 -- the gold pieces that fly back
local PIECE_TIME = { 0.38, 0.62 }
local EDGE_FADE = 0.45
local WORD_HOLD = 1.15
local LEAD_HOLD = 1.8
local REDUCED_SHARDS = 5
local MEDAL: { [string]: string } =
	{ DOUBLE = "Double", TRIPLE = "Triple", QUAD = "Quad", RAMPAGE = "Rampage" }

type Screen = {
	edges: { Frame },
	word: CanvasGroup,
	wordPop: UIScale,
	wordLabel: TextLabel,
	slashes: { ImageLabel },
	medal: ImageLabel,
	medalPop: UIScale,
	lead: CanvasGroup,
	leadPop: UIScale,
	leadLabel: TextLabel,
	leadBlock: Frame,
	leadCap: ImageLabel,
}

local screen: Screen? = nil
local wordToken, leadToken = 0, 0
local lifeKills, chain, lastKill = 0, 0, -math.huge

-- The world ----------------------------------------------------------------------------------

type Bit = {
	part: BasePart,
	at: Vector3,
	velocity: Vector3,
	spin: Vector3,
	born: number,
	life: number,
	size: Vector3,
	home: boolean, -- flies back to you instead of falling
	from: Vector3,
	bend: Vector3,
}

local bits: { Bit } = {}
local spare: { BasePart } = {}
local rng = Random.new()
local stepping: RBXScriptConnection? = nil

local function folder(): Instance
	local found = Workspace:FindFirstChild("Effects")
	if found then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = "Effects"
	made.Parent = Workspace
	return made
end

local function takePart(color: Color3): BasePart
	local p = table.remove(spare)
	if not p or not p.Parent then
		local made = Instance.new("WedgePart")
		made.Anchored = true
		made.CanCollide, made.CanQuery, made.CanTouch = false, false, false
		made.CastShadow = false
		made.Material = Enum.Material.Neon
		made.Name = "ArenaShard"
		p = made
	end
	local part = p :: BasePart
	part.Color = color
	part.Transparency = 0
	part.Parent = folder()
	return part
end

local function giveBack(p: BasePart)
	p.Transparency = 1
	p.CFrame = CFrame.new(0, -500, 0)
	table.insert(spare, p)
end

-- Where the gold pieces go: low in the middle of your view.
local function homeSpot(): Vector3
	local cam = Workspace.CurrentCamera
	return if cam then (cam.CFrame * CFrame.new(0, -1.5, -2.2)).Position else Vector3.zero
end

local function step(dt: number)
	local now = os.clock()
	for i = #bits, 1, -1 do
		local b = bits[i]
		local t = (now - b.born) / b.life
		if t >= 1 then
			giveBack(b.part)
			table.remove(bits, i)
			continue
		end
		if t < 0 then
			continue
		end
		if b.home then
			-- out a little, then in faster and faster
			local ease = t * t * (2.2 * t - 1.2)
			local line = b.from:Lerp(homeSpot(), math.max(ease, 0))
			b.part.CFrame = CFrame.new(line + b.bend * math.sin(t * math.pi))
				* CFrame.Angles(now * 9, now * 7, 0)
			b.part.Size = b.size * (1 - 0.6 * t)
		else
			b.velocity += Vector3.new(0, -GRAVITY * dt, 0)
			b.at += b.velocity * dt
			local s = b.spin * (now - b.born)
			b.part.CFrame = CFrame.new(b.at) * CFrame.Angles(s.X, s.Y, s.Z)
			b.part.Size = b.size * (1 - t * t)
		end
	end
	if #bits == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

local function add(b: Bit)
	table.insert(bits, b)
	if not stepping then
		stepping = RunService.RenderStepped:Connect(step)
	end
end

local function unit(): Vector3
	return rng:NextUnitVector()
end

-- A ring that opens round the body, always facing you.
local function ring(at: Vector3, color: Color3)
	local holder = Instance.new("Attachment")
	holder.Name = "ArenaRing"
	holder.Parent = Workspace.Terrain
	holder.WorldPosition = at
	local board = Instance.new("BillboardGui")
	board.Adornee = holder
	board.Size = UDim2.fromScale(2, 2)
	board.LightInfluence = 0
	board.AlwaysOnTop = false
	local image = Instance.new("ImageLabel")
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = VfxTextures.MOD_RING
	image.ImageColor3 = color
	image.Parent = board
	board.Parent = holder
	tween(board, 0.42, { Size = UDim2.fromScale(11, 11) })
	TweenService:Create(
		image,
		TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ ImageTransparency = 1 }
	):Play()
	task.delay(0.45, holder.Destroy, holder)
end

local function burst(at: Vector3, color: Color3, charging: boolean)
	local now = os.clock()
	local reduced = UiMotion.reduced()
	for _ = 1, if reduced then REDUCED_SHARDS else SHARDS do
		local away = unit()
		away = Vector3.new(away.X, math.abs(away.Y) * 0.9 + 0.25, away.Z).Unit
		add({
			part = takePart(if rng:NextNumber() < 0.3 then WHITE else color),
			at = at + away * 0.6,
			velocity = away * rng:NextNumber(SHARD_SPEED[1], SHARD_SPEED[2]),
			spin = unit() * 14,
			born = now,
			life = rng:NextNumber(SHARD_LIFE[1], SHARD_LIFE[2]),
			size = Vector3.new(
				rng:NextNumber(0.12, 0.3),
				rng:NextNumber(0.4, 0.95),
				rng:NextNumber(0.2, 0.4)
			),
			home = false,
			from = at,
			bend = Vector3.zero,
		})
	end
	ring(at, color)
	if not charging then
		return
	end
	for i = 1, PIECES do
		local out = at + unit() * 1.6
		add({
			part = takePart(GOLD),
			at = out,
			velocity = Vector3.zero,
			spin = Vector3.zero,
			born = now + 0.05 + i * 0.03,
			life = rng:NextNumber(PIECE_TIME[1], PIECE_TIME[2]),
			size = Vector3.one * rng:NextNumber(0.18, 0.28),
			home = true,
			from = out,
			bend = unit() * Vector3.new(3, 0, 3) + Vector3.new(0, rng:NextNumber(1, 3), 0),
		})
	end
end

-- The screen -----------------------------------------------------------------------------------

local function flashEdges(color: Color3, peak: number)
	local s = screen
	if not s then
		return
	end
	for _, edge in s.edges do
		edge.BackgroundColor3 = color
		edge.BackgroundTransparency = 1 - peak
		tween(edge, EDGE_FADE, { BackgroundTransparency = 1 }, Enum.EasingStyle.Quad)
	end
end

-- The word slams in over the kill pop, the slashes run out from it, and it goes.
local function showWord(text: string, color: Color3, big: boolean, medal: string)
	local s = screen
	if not s then
		return
	end
	wordToken += 1
	local token = wordToken
	-- its medal, once the pictures are in
	if ArenaArt.set(s.medal, medal) then
		s.medal.ImageTransparency = 0
		s.medal.Rotation = -14
		s.medalPop.Scale = 2
		tween(s.medal, 0.3, { Rotation = 0 }, Enum.EasingStyle.Back)
		tween(s.medalPop, 0.14, { Scale = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	end
	s.wordLabel.Text = text
	s.wordLabel.TextColor3 = color
	s.word.Visible = true
	s.word.GroupTransparency = 0
	s.wordPop.Scale = if big then 1.75 else 1.45
	tween(s.wordPop, 0.09, { Scale = 0.94 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	for _, slash in s.slashes do
		slash.ImageColor3 = color
		slash.Size = UDim2.fromOffset(8, 18)
		tween(slash, 0.34, { Size = UDim2.fromOffset(if big then 90 else 46, 18) })
	end
	task.delay(0.09, function()
		if token == wordToken then
			tween(s.wordPop, 0.2, { Scale = if big then 1.12 else 1 })
		end
	end)
	task.delay(WORD_HOLD, function()
		if token ~= wordToken then
			return
		end
		tween(s.word, 0.2, { GroupTransparency = 1 })
		tween(s.medal, 0.2, { ImageTransparency = 1 })
		task.delay(0.21, function()
			if token == wordToken then
				s.word.Visible = false
				s.medal.Visible = false
			end
		end)
	end)
end

local function showLead(text: string, color: Color3)
	local s = screen
	if not s then
		return
	end
	leadToken += 1
	local token = leadToken
	s.leadLabel.Text = text
	s.leadBlock.BackgroundColor3 = color
	s.leadCap.ImageColor3 = color
	s.lead.Visible = true
	s.lead.GroupTransparency = 1
	s.leadPop.Scale = 0.86
	tween(s.lead, 0.2, { GroupTransparency = 0 })
	tween(s.leadPop, 0.28, { Scale = 1 })
	task.delay(LEAD_HOLD, function()
		if token ~= leadToken then
			return
		end
		tween(s.lead, 0.2, { GroupTransparency = 1 })
		task.delay(0.21, function()
			if token == leadToken then
				s.lead.Visible = false
			end
		end)
	end)
end

local function idOf(victim: Model): string?
	local owner = Players:GetPlayerFromCharacter(victim)
	if owner then
		return "p" .. owner.UserId
	end
	for _, row in ArenaState.rows() do
		if row.userId == nil and row.name == victim.Name then
			return row.id
		end
	end
	return nil
end

-- A power of mine is used up (its kills are being counted).
local function powerSpent(): boolean
	for slot = 1, ModsConfig.SLOTS do
		local view = ModController.slot(slot)
		if view.id ~= nil and view.charges < 1 then
			return true
		end
	end
	return false
end

local function onKill(victim: Model, sourceId: string)
	local now = os.clock()
	lifeKills += 1
	chain = if now - lastKill <= Config.MULTI.window then chain + 1 else 1
	lastKill = now
	local id = idOf(victim)
	local king = id ~= nil and id == ArenaState.leader()
	local color = if king then GOLD else CORAL
	local torso = victim:FindFirstChild("UpperTorso") or victim:FindFirstChild("HumanoidRootPart")
	if torso and torso:IsA("BasePart") then
		burst(torso.Position, color, Health.isAlive(player.Character) and powerSpent())
	end
	flashEdges(
		if king then GOLD else WHITE,
		if king then 0.34 else 0.16 + math.min(chain, 4) * 0.04
	)
	local word = ArenaRules.multiName(chain, Config.MULTI.names)
	local gun = Weapons.get(sourceId)
	local knife = gun ~= nil and gun.fireMode == "Melee"
	if king then
		showWord("LEADER DOWN", GOLD, true, "LeaderDown")
		UiSound.play("RoundWon")
	elseif knife then -- (it took a kill off them)
		showWord("KNIFED", GOLD, true, "")
		UiSound.play("RoundWon")
	elseif word ~= "" then
		showWord(word, if chain >= 3 then GOLD else WHITE, chain >= 4, MEDAL[word] or "")
		UiSound.play("Score", 0.9 + 0.12 * math.min(chain, 5))
	elseif table.find(Config.STREAK, lifeKills) then
		showWord(`{lifeKills} IN A ROW`, GOLD, false, "Streak")
		UiSound.play("Score", 1.1)
	end
end

-- The lead changing hands (ArenaHudController tells every new table).
local wasMine = false
function ArenaKillFx.leader(id: string?)
	local mine = id ~= nil and id == ArenaState.myId()
	if mine == wasMine then
		return
	end
	wasMine = mine
	if mine then
		showLead("YOU LEAD", GOLD)
		UiSound.play("Banner")
	elseif id ~= nil then
		showLead("LEAD LOST", LOST)
	end
end

-- A new match: nobody leads, no streak.
function ArenaKillFx.reset()
	wasMine = false
	lifeKills, chain, lastKill = 0, 0, -math.huge
end

function ArenaKillFx.start()
	local gui = WaitGui("ArenaKill") :: ScreenGui
	gui.Enabled = true
	local canvas = need(gui, "Canvas") :: Frame
	local word = need(canvas, "Word") :: CanvasGroup
	local lead = need(canvas, "Lead") :: CanvasGroup
	ArenaArt.crown(need(need(lead, "Block"), "Crown"))
	screen = {
		edges = { need(gui, "EdgeLeft") :: Frame, need(gui, "EdgeRight") :: Frame },
		word = word,
		wordPop = need(word, "Pop") :: UIScale,
		wordLabel = need(word, "Label") :: TextLabel,
		slashes = { need(word, "SlashL") :: ImageLabel, need(word, "SlashR") :: ImageLabel },
		medal = need(canvas, "Medal") :: ImageLabel,
		medalPop = need(need(canvas, "Medal"), "Pop") :: UIScale,
		lead = lead,
		leadPop = need(lead, "Pop") :: UIScale,
		leadLabel = need(need(lead, "Text"), "Label") :: TextLabel,
		leadBlock = need(lead, "Block") :: Frame,
		leadCap = need(lead, "Cap") :: ImageLabel,
	}
	Net.event("Killed").OnClientEvent
		:Connect(function(victim: unknown, attacker: unknown, sourceId: unknown)
			if
				attacker == player
				and typeof(victim) == "Instance"
				and victim:IsA("Model")
				and victim ~= player.Character
			then
				onKill(victim, if typeof(sourceId) == "string" then sourceId else "")
			end
		end)
	player.CharacterAdded:Connect(function()
		lifeKills, chain, lastKill = 0, 0, -math.huge
	end)
end

return ArenaKillFx
