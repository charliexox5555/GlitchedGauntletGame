--!strict
-- AI bots (vault/01 Design/Bots.md). Owns every bot: its seat key for the
-- draft, its owner stand-in (a server-only Configuration holding the
-- attributes and PlayContext a Player would, so the shared movement, Mod and
-- pose simulations drive it like a player: Simulation/Pawns), its R15 rig in
-- Workspace.Dummies, and the loop: a staggered think at Config/Bots
-- THINK_RATE (Bots/Brain) and a cheap act every frame. MatchService asks
-- for bots, spawns them, and counts them for round results.

local Context = require(script.Parent.Parent.Context) -- this match (MatchKit/Context)
local Globals =
	game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Players = Context.players
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BotsConfig = require(Shared.Config.Bots)
local Ammo = require(Shared.Util.Ammo)
local Combat = require(Shared.Config.Combat)
local GunLoadout = require(Shared.GunLoadout)
local Health = require(Shared.Health)
local HealOrb = require(ReplicatedStorage.Shared.Mods.HealOrb)
local Locker = require(Shared.Locker)
local MatchBody = require(Shared.MatchBody)
local MatchState = require(script.Parent.Parent.MatchState)
local InputConfig = require(Shared.Config.Input)
local Pawns = require(Shared.Simulation.Pawns)
local SkinPreview = require(Shared.SkinPreview)
local Teams = require(Shared.Mods.Teams)
local Zone = require(script.Parent.Parent.Zone)

local Bots = script.Parent.Parent.Bots
local Aim = require(Bots.Aim)
local AutoDifficulty = require(Bots.AutoDifficulty)
local BotDraft = require(Bots.BotDraft)
local BotGun = require(Bots.BotGun)
local BotLoadout = require(Bots.BotLoadout)
local BotMods = require(Bots.BotMods)
local BotTypes = require(Bots.Types)
local Brain = require(Bots.Brain)
local Nav = require(Bots.Nav)
local Identity = require(Bots.Identity)
local Perception = require(Bots.Perception)
local Tactics = require(Bots.Tactics)

local CharacterService = require(Globals.CharacterService)
local ModWalls = require(script.Parent.ModWalls)
local WeaponService = require(Globals.WeaponService)
local HeldItem = require(Globals.Weapon.HeldItem)
local HealthLog = require(Shared.HealthLog)
local Telemetry = require(game:GetService("ServerScriptService").LobbyServer.Telemetry)

type Bot = BotTypes.Bot

local BotService = {}

local bots: { Bot } = {}
local byKey: { [any]: Bot } = {}
local aligns: { [Bot]: AlignOrientation } = {}
local usedNames: { [string]: boolean } = {}
local rng = Random.new()
-- Owner attributes clients need too, copied onto the bot's model.
local MIRRORED: { [string]: boolean } = {
	ReloadAt = true,
	ReloadFor = true,
	ReloadEmpty = true, -- the reload's kind, for spectators' viewmodel (BotGun.reload)
	ReloadShells = true,
	ModHeld = true,
	ModUseAt = true,
	-- its kit, for the spectator's Mod row (BotMods.setKit)
	Mod1Id = true,
	Mod1Level = true,
	Mod2Id = true,
	Mod2Level = true,
	Mod3Id = true,
	Mod3Level = true,
	AimPitch = true, -- its intended pitch (Target.lookOf, Poses, the replay)
	AimGunYaw = true, -- where its gun points, only while spectated (Bots/Brain publishAim)
	AimGunPitch = true,
	Aiming = true,
}

-- Per-think scratch, reused (no allocations per frame).
local enemyScratch: { Model } = {}
local allyScratch: { Model } = {}
local focusScratch: { [Model]: number } = {}

local function dummyFolder(): Instance
	local folder = workspace:FindFirstChild("Dummies")
	if folder then
		return folder
	end
	-- WeaponService's wall checks skip Workspace.Dummies (bodies aren't walls),
	-- and clients treat what's in it as combatants.
	local made = Instance.new("Folder")
	made.Name = "Dummies"
	made.Parent = workspace
	return made
end

local function ownerFolder(): Instance
	local folder = ServerStorage:FindFirstChild("BotOwners")
	if folder then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = "BotOwners"
	made.Parent = ServerStorage
	return made
end

-- Health counters for this match (2026-11-27 bot fixes): published on ServerStorage.BotOwners so a Studio run
-- can read them (BotErrors, OwnerDrift, StuckMove, StuckTurn).
local counters: { [string]: number } = {}
local function bump(name: string)
	local n = (counters[name] or 0) + 1
	counters[name] = n
	StateValues.set(ownerFolder(), name, n)
end

-- Network ownership (2026-11-27 bot fixes). The server moves and turns a bot (Humanoid:Move, its
-- AlignOrientation), so its body must stay server-owned. Roblox resets a pinned owner to automatic whenever the
-- assembly changes (measured: one welded Part is enough), and every gun equip and held Mod welds parts on. With
-- automatic ownership the nearest player's client takes the body over, and the server's move and turn inputs stop
-- reaching it: the bot that "doesn't turn and doesn't move well". Returns true when it had to pin it again.
local function pinOwner(root: BasePart): boolean
	local ok, repinned = pcall(function(): boolean
		if root:GetNetworkOwner() == nil and not root:GetNetworkOwnershipAuto() then
			return false
		end
		root:SetNetworkOwner(nil)
		return true
	end)
	return ok and repinned
end

-- This match's bot level per side on the skill ladder (BotService.setAuto from MatchService, Bots/AutoDifficulty).
local autoLevels: { number }? = nil
-- The arena's: one level for every bot, whatever its team (BotService.setLevel).
local sharedLevel: number? = nil

-- A whole profile between two others: 0 = a, 1 = b, every number on the way.
local function mixProfiles(a: any, b: any, t: number): any
	local out: any = {}
	for key, value in a do
		out[key] = if typeof(value) == "table"
			then mixProfiles(value, b[key], t)
			else value + (b[key] - value) * t
	end
	return out
end

-- The profile at a level on Config/Bots SKILL.ladder (Bots/AutoDifficulty).
local function ladderProfile(level: number): BotsConfig.Profile
	local ladder = BotsConfig.SKILL.ladder
	local at = math.clamp(level, 0, #ladder - 1)
	local low = math.min(math.floor(at), #ladder - 2)
	return mixProfiles(
		BotsConfig.PROFILES[ladder[low + 1]],
		BotsConfig.PROFILES[ladder[low + 2]],
		at - low
	)
end

-- A bot's level: its side's, a little up or down so bots differ (bot.persona).
local function botLevel(team: number, persona: number): number?
	local levels = autoLevels
	local level = (levels and levels[team]) or sharedLevel
	return if level
		then math.clamp(level + persona, BotsConfig.SKILL.floor, #BotsConfig.SKILL.ladder - 1)
		else nil
end

-- The difficulty a new bot starts on: the admin panel's server-wide pick
-- (Workspace "AdminBotDifficulty", set only by the server's AdminService), else
-- Studio's BotDifficulty, else the match's dynamic level, else Config/Bots.DIFFICULTY.
-- Returns the profile, its name and its level on the skill ladder.
local function fixedName(): string?
	local admin = StateValues.get(workspace, "AdminBotDifficulty")
	if typeof(admin) == "string" and BotsConfig.PROFILES[admin] then
		return admin
	end
	local wanted = workspace:GetAttribute("BotDifficulty")
		or StateValues.get(workspace, "BotDifficulty")
	if RunService:IsStudio() and typeof(wanted) == "string" and BotsConfig.PROFILES[wanted] then
		return wanted
	end
	return nil
end

local function levelOf(name: string): number
	return (table.find(BotsConfig.SKILL.ladder, name) or #BotsConfig.SKILL.ladder) - 1
end

local function profile(team: number, persona: number): (BotsConfig.Profile, string, number)
	local fixed = fixedName()
	local level = botLevel(team, persona)
	if not fixed and level then
		return ladderProfile(level), AutoDifficulty.name(level), level
	end
	local name = fixed or BotsConfig.DIFFICULTY
	return BotsConfig.PROFILES[name], name, levelOf(name)
end

-- Admin panel (Services/AdminService in the lobby code, owner only): it writes
-- "AdminDifficulty" / "AdminLevel" on a bot's owner Configuration; the bot picks
-- them up here at once (its brain reads bot.profile on every think). The seat
-- shows the current difficulty ("Difficulty") so the panel can list it.
local function watchAdmin(bot: Bot)
	StateValues.changed(bot.owner, "AdminDifficulty"):Connect(function()
		local name = StateValues.get(bot.owner, "AdminDifficulty")
		local p = if typeof(name) == "string" then BotsConfig.PROFILES[name] else nil
		if p and byKey[bot.key] == bot then
			bot.baseProfile = p
			bot.botDuelAlpha = 0
			bot.profile = p
			bot.level = levelOf(name)
			StateValues.set(bot.seat, "Difficulty", name)
		end
	end)
	StateValues.changed(bot.owner, "AdminLevel"):Connect(function()
		local level = StateValues.get(bot.owner, "AdminLevel")
		if typeof(level) ~= "number" or byKey[bot.key] ~= bot then
			return
		end
		StateValues.set(bot.owner, "Level", level)
		StateValues.set(bot.seat, "Level", level)
		if bot.model then
			StateValues.set(bot.model, "Level", level)
		end
	end)
end

-- The owner's PlayContext: the same actions a player's has (Config/Input),
-- driven by the brain through InputAction:Fire.
local function buildInputs(owner: Instance): { [string]: InputAction }
	local ctx = Instance.new("InputContext")
	ctx.Name = "PlayContext"
	local inputs: { [string]: InputAction } = {}
	for name, b in InputConfig do
		local action = Instance.new("InputAction")
		action.Name = name
		action.Type = if b.kind == "Direction1D"
			then Enum.InputActionType.Direction1D
			else Enum.InputActionType.Bool
		action.Parent = ctx
		inputs[name] = action
	end
	ctx.Parent = owner
	return inputs
end

local nextBotId = 0

-- A bot that isn't a stand-in for a player (the practice lane's rival): its own name, no skins, the bundled body.
export type BotOptions = { name: string, level: number, plain: boolean? }

local function newBot(team: number, options: BotOptions?): Bot
	local name = if options then options.name else Identity.name(usedNames)
	usedNames[name] = true
	local level, skins, starterSkin, device = Identity.profile()
	if options then
		level, skins, starterSkin = options.level, {}, false
	end
	local owner = Instance.new("Configuration")
	owner.Name = name
	nextBotId += 1
	StateValues.set(owner, "BotId", nextBotId) -- stats key (names are reused)
	StateValues.set(owner, Teams.ATTRIBUTE, team)
	StateValues.set(owner, "ModHeld", 0)
	StateValues.set(owner, "IsBot", true)
	StateValues.set(owner, "Level", level)
	-- Which match this bot plays in (several can run in a lobby server: MatchKit/Context).
	if not Context.ownsServer then
		owner:SetAttribute("MatchId", Context.id)
	end
	local seatsParent = MatchState.seatsParent()
	local folder = seatsParent:FindFirstChild(MatchState.BOT_SEATS)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = MatchState.BOT_SEATS
		folder.Parent = seatsParent
	end
	local seat = Instance.new("Configuration")
	seat.Name = name
	StateValues.set(seat, "BotId", nextBotId)
	StateValues.set(seat, "Level", level)
	StateValues.set(seat, "Device", device)
	StateValues.set(seat, Teams.ATTRIBUTE, team)
	seat.Parent = folder
	local inputs = buildInputs(owner)
	owner.Parent = ownerFolder()
	local persona = rng:NextNumber(-1, 1) * BotsConfig.SKILL.persona
	local startProfile, startName, startLevel = profile(team, persona)
	StateValues.set(seat, "Difficulty", startName)
	local bot: Bot = {
		key = table.freeze({ name = name }),
		name = name,
		team = team,
		profile = startProfile,
		baseProfile = startProfile,
		level = startLevel,
		persona = persona,
		guns = BotLoadout.history(),
		scopedSince = nil,
		swapCheckAt = 0,
		botDuelAlpha = 0,
		avatar = nil,
		avatarPending = true,
		seat = seat,
		portraitUserId = nil,
		skins = skins,
		starterSkin = starterSkin,
		owner = owner,
		inputs = inputs,
		model = nil,
		humanoid = nil,
		root = nil,
		head = nil,
		life = 0,
		fighting = false,
		postRound = false,
		idleUntil = 0,
		gun = BotGun.new(),
		loadout = {},
		memory = {},
		sightCursor = 0,
		target = nil,
		targetSince = 0,
		goal = "Roam",
		goalSince = 0,
		openingLane = nil,
		openingStyle = "Controller",
		openingOffset = Vector3.zero,
		nextThink = 0,
		strafeDir = 0,
		strafeUntil = 0,
		crouchUntil = 0,
		moveDir = Vector3.zero,
		steerInput = Vector3.zero,
		crowd = Vector3.zero,
		wantSprint = false,
		wantCrouch = false,
		lookAt = nil,
		roamGoal = nil,
		lastRoam = nil,
		roamBlocked = {},
		coverGoal = nil,
		peekGoal = nil,
		coverAt = 0,
		coverUntil = 0,
		peekUntil = 0,
		zone = nil,
		slideCheckAt = 0,
		yaw = 0,
		pitch = 0,
		yawVel = 0,
		pitchVel = 0,
		aimError = Vector2.zero,
		aimWobble = Vector2.zero,
		recoil = Vector2.zero,
		triggerAt = 0,
		missLeft = 0,
		burstLeft = 4,
		burstRestUntil = 0,
		kit = { "", "", "" },
		levels = { "", "", "" },
		modReadyAt = { 0, 0, 0 },
		modCharges = { 0, 0, 0 },
		modRetryAt = { 0, 0, 0 },
		nextModTry = 0,
		lastHurtAt = -math.huge,
		lastHealth = 0,
		nav = Nav.new(),
		connections = {},
	}
	return bot
end

-- `again`: it is coming back in the same match (the arena): what it threw runs on.
local function dropLife(bot: Bot, again: boolean?)
	bot.life += 1
	for _, c in bot.connections do
		c:Disconnect()
	end
	table.clear(bot.connections)
	local align = aligns[bot]
	if align then
		align:Destroy()
		aligns[bot] = nil
	end
	if again then
		BotMods.newLife(bot, bot.model)
	else
		BotMods.clear(bot, bot.model)
	end
	if bot.model then
		Pawns.remove(bot.model)
		bot.model:Destroy()
	end
	bot.model, bot.humanoid, bot.root, bot.head = nil, nil, nil, nil
	bot.target = nil
	table.clear(bot.memory)
	Nav.clear(bot.nav)
	for _, action in bot.inputs do
		if action.Type == Enum.InputActionType.Bool then
			if action:GetState() == true then
				action:Fire(false)
			end
		elseif action:GetState() ~= 0 then
			action:Fire(0)
		end
	end
end

local function removeBot(bot: Bot)
	dropLife(bot)
	if bot.avatar then
		bot.avatar:Destroy()
	end
	usedNames[bot.name] = nil
	byKey[bot.key] = nil
	aligns[bot] = nil
	bot.seat:Destroy()
	bot.owner:Destroy()
	local i = table.find(bots, bot)
	if i then
		table.remove(bots, i)
	end
end

local function setAvatar(bot: Bot, base: Model?, appearance: string, portraitUserId: number?)
	bot.avatar = base
	bot.portraitUserId = portraitUserId
	StateValues.set(bot.seat, "PortraitUserId", portraitUserId)
	if RunService:IsStudio() then
		StateValues.set(bot.owner, "AvatarSource", appearance)
		local ready, attempts, pending = Identity.poolStatus()
		StateValues.set(bot.owner, "AvatarPoolReady", ready)
		StateValues.set(bot.owner, "AvatarPoolAttempts", attempts)
		StateValues.set(bot.owner, "AvatarPoolPending", pending)
	end
end

local function prepareAvatar(bot: Bot, plain: boolean?)
	local base, appearance, portraitUserId
	if plain then
		base, appearance = Identity.plain(), "Plain"
	else
		base, appearance, portraitUserId = Identity.avatar(bot.name, function()
			return byKey[bot.key] == bot
		end)
	end
	bot.avatarPending = false
	if not byKey[bot.key] then
		if base then
			base:Destroy()
		end
		return
	end
	setAvatar(bot, base, appearance, portraitUserId)
end

-- Spawns (or respawns) a bot at `at`, guns from its loadout.
local function spawnBot(bot: Bot, at: CFrame)
	dropLife(bot, Context.arena)
	local life = bot.life
	while bot.avatarPending and bot.life == life and byKey[bot.key] do
		task.wait()
	end
	if bot.life ~= life or not byKey[bot.key] then
		return
	end
	local base = bot.avatar
	if not base then
		warn("[BotService] Could not build a bot avatar")
		return
	end
	local model = base:Clone()
	model.Name = bot.name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	StateValues.set(model, Teams.ATTRIBUTE, bot.team)
	StateValues.set(model, "IsBot", true)
	StateValues.set(model, "BotId", StateValues.get(bot.owner, "BotId"))
	StateValues.set(model, "Level", StateValues.get(bot.owner, "Level"))
	StateValues.set(model, "Device", StateValues.get(bot.seat, "Device"))
	StateValues.set(model, "PortraitUserId", bot.portraitUserId)
	Locker.publish(model, bot.skins, SkinPreview.BOT_LOCKER)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	if
		not humanoid
		or not root
		or not root:IsA("BasePart")
		or not head
		or not head:IsA("BasePart")
	then
		model:Destroy()
		return
	end
	humanoid.DisplayName = bot.name
	humanoid.AutoRotate = false
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.BreakJointsOnDeath = false
	-- States a bot never needs (LihFolk Physics Performance: cheaper
	-- humanoids, and no tripping into FallingDown mid-fight).
	for _, state in
		{
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Seated,
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.Flying,
		}
	do
		humanoid:SetStateEnabled(state, false)
	end
	model:PivotTo(at + Vector3.new(0, 3, 0))
	local _, yaw = at:ToOrientation()
	bot.yaw, bot.pitch, bot.yawVel, bot.pitchVel = yaw, 0, 0, 0
	-- Turning: an AlignOrientation on yaw (physics-friendly, unlike setting CFrame).
	local attachment = Instance.new("Attachment")
	attachment.Name = "BotAim"
	attachment.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "BotAim"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.Responsiveness = 60
	align.MaxTorque = math.huge
	align.CFrame = CFrame.Angles(0, yaw, 0)
	align.Parent = root
	aligns[bot] = align

	if not Context.ownsServer then
		model:SetAttribute("MatchId", Context.id)
	end
	model.Parent = dummyFolder()
	-- The block body, this bot's own (its skinned limbs live in
	-- Workspace.GGBodyLimbs and go with its parts).
	MatchBody.dress(model)
	CharacterService.prepare(model)
	CharacterService.useOurAnimations(model)
	-- The server simulates bots: pin the body, and pin it again after anything joins or leaves its
	-- assembly (the world gun, a held Mod), once per frame at most (pinOwner).
	pinOwner(root)
	local pinQueued = false
	local function assemblyChanged(d: Instance)
		if
			pinQueued
			or not (d:IsA("BasePart") or d:IsA("JointInstance") or d:IsA("WeldConstraint"))
		then
			return
		end
		pinQueued = true
		task.defer(function()
			pinQueued = false
			if bot.life == life and model.Parent then
				pinOwner(root)
			end
		end)
	end
	table.insert(bot.connections, model.DescendantAdded:Connect(assemblyChanged))
	table.insert(bot.connections, model.DescendantRemoving:Connect(assemblyChanged))
	bot.model, bot.humanoid, bot.root, bot.head = model, humanoid, root, head
	bot.lastHealth = Health.get(humanoid)
	bot.aimError, bot.recoil = Vector2.zero, Vector2.zero
	bot.goal, bot.goalSince = "Roam", 0
	bot.sightCursor, bot.steerInput, bot.crowd = 0, Vector3.zero, Vector3.zero
	bot.moveDir = Vector3.zero
	bot.lookAt = nil
	bot.wantSprint, bot.wantCrouch = false, false
	bot.strafeUntil, bot.crouchUntil = 0, 0
	bot.roamGoal = nil
	bot.lastRoam = nil
	table.clear(bot.roamBlocked)
	bot.coverGoal, bot.peekGoal = nil, nil
	bot.coverAt, bot.coverUntil, bot.peekUntil = 0, 0, 0
	bot.zone, bot.slideCheckAt = nil, 0
	Nav.updateFilter(bot)
	bot.nextThink = os.clock() + rng:NextNumber() / BotsConfig.THINK_RATE
	Pawns.add(bot.owner, model)

	-- The owner lives in ServerStorage; clients read these off the model
	-- (lane D's GripController lets go of the gun during reloads and Mods).
	for name in MIRRORED do
		StateValues.set(model, name, StateValues.get(bot.owner, name))
	end
	table.insert(
		bot.connections,
		StateValues.anyChanged(bot.owner):Connect(function(name: string)
			if MIRRORED[name] then
				StateValues.set(model, name, StateValues.get(bot.owner, name))
			end
			-- Like a player's (ModService): the Mod comes out in its right
			-- hand in third person and the gun goes away while it's held.
			if name == "ModHeld" and model.Parent then
				local slot = StateValues.get(bot.owner, "ModHeld")
				local id = if typeof(slot) == "number" and slot ~= 0 then bot.kit[slot] else nil
				local shown = HeldItem.show(model, if id and id ~= "" then id else nil)
				WeaponService.setCharacterGunHidden(model, shown)
			end
		end)
	)

	-- Hurt: the flinch others see (Poses: HitAt) and the brain's "under fire".
	local changed = Health.changed(humanoid)
	if changed then
		table.insert(
			bot.connections,
			changed:Connect(function()
				local h = Health.get(humanoid)
				if h < bot.lastHealth then
					bot.lastHurtAt = os.clock()
					StateValues.set(bot.owner, "HitAt", workspace:GetServerTimeNow())
					Aim.disturb(bot, 0.25)
				end
				bot.lastHealth = h
			end)
		)
	end
	local downed = Health.onDowned(humanoid, function()
		Pawns.remove(model)
		ModWalls.stop(model)
		humanoid:Move(Vector3.zero, false)
		local a = aligns[bot]
		if a then
			a.Enabled = false
		end
	end)
	if downed then
		table.insert(bot.connections, downed)
	end

	BotGun.setLoadout(bot.gun, bot.loadout :: any)
	task.defer(function()
		if bot.life == life and model.Parent then
			BotGun.equip(
				bot.gun,
				model,
				bot.owner,
				if bot.gun.slots.Primary then "Primary" else "Secondary"
			)
		end
	end)
	BotMods.onSpawn(bot)
end

-- The loop ----------------------------------------------------------------------

-- Roam targets per team and the patrol points (BotService.setRoamPoints).
local roamPoints: { [number]: Vector3 } = {}
local patrol: { Vector3 } = {}

-- Per-think scratch, reused (no allocations per frame).
local botOnlySince: number? = nil
local currentBotDuel = 0

local function lowerBetter(base: number, target: number): number
	return math.min(base, target)
end

local function higherBetter(base: number, target: number): number
	return math.max(base, target)
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Smoothly escalates weaker bots toward `target` (monotonically: Hard/Insane/Ultra
-- bots are never weakened during bot-only end-of-round cleanups).
local function blendProfile(
	base: BotsConfig.Profile,
	target: BotsConfig.Profile,
	alpha: number
): BotsConfig.Profile
	if alpha <= 0 then
		return base
	end
	local bp, tp = base.perception, target.perception
	local ba, ta = base.aim, target.aim
	local bt, tt = base.tactics, target.tactics
	local bm, tm = base.mods, target.mods
	local bv, tv = base.movement, target.movement
	return {
		perception = {
			reaction = lerp(bp.reaction, lowerBetter(bp.reaction, tp.reaction), alpha),
			hearing = lerp(bp.hearing, higherBetter(bp.hearing, tp.hearing), alpha),
			memory = lerp(bp.memory, higherBetter(bp.memory, tp.memory), alpha),
			fov = lerp(bp.fov, higherBetter(bp.fov, tp.fov), alpha),
		},
		aim = {
			aimSmooth = lerp(ba.aimSmooth, lowerBetter(ba.aimSmooth, ta.aimSmooth), alpha),
			errorStart = lerp(ba.errorStart, lowerBetter(ba.errorStart, ta.errorStart), alpha),
			errorFloor = lerp(ba.errorFloor, lowerBetter(ba.errorFloor, ta.errorFloor), alpha),
			errorSettle = lerp(ba.errorSettle, lowerBetter(ba.errorSettle, ta.errorSettle), alpha),
			trackLag = lerp(ba.trackLag, lowerBetter(ba.trackLag, ta.trackLag), alpha),
			firstMisses = lerp(ba.firstMisses, lowerBetter(ba.firstMisses, ta.firstMisses), alpha),
			maxHitsPerSec = lerp(
				ba.maxHitsPerSec,
				higherBetter(ba.maxHitsPerSec, ta.maxHitsPerSec),
				alpha
			),
			easeLowHealth = lerp(
				ba.easeLowHealth,
				lowerBetter(ba.easeLowHealth, ta.easeLowHealth),
				alpha
			),
			headChance = lerp(ba.headChance, higherBetter(ba.headChance, ta.headChance), alpha),
			recoilControl = lerp(
				ba.recoilControl,
				higherBetter(ba.recoilControl, ta.recoilControl),
				alpha
			),
			scopeHold = lerp(ba.scopeHold, lowerBetter(ba.scopeHold, ta.scopeHold), alpha),
		},
		tactics = {
			aggression = lerp(bt.aggression, higherBetter(bt.aggression, tt.aggression), alpha),
			coverHealth = lerp(bt.coverHealth, lowerBetter(bt.coverHealth, tt.coverHealth), alpha),
			coverPatience = lerp(
				bt.coverPatience,
				lowerBetter(bt.coverPatience, tt.coverPatience),
				alpha
			),
			flankChance = lerp(bt.flankChance, higherBetter(bt.flankChance, tt.flankChance), alpha),
			swapChance = lerp(bt.swapChance, higherBetter(bt.swapChance, tt.swapChance), alpha),
		},
		mods = {
			abilityUse = lerp(bm.abilityUse, higherBetter(bm.abilityUse, tm.abilityUse), alpha),
			interval = lerp(bm.interval, lowerBetter(bm.interval, tm.interval), alpha),
			minScore = lerp(bm.minScore, lowerBetter(bm.minScore, tm.minScore), alpha),
		},
		movement = {
			strafePause = lerp(bv.strafePause, lowerBetter(bv.strafePause, tv.strafePause), alpha),
			strafeLeg = lerp(bv.strafeLeg, lowerBetter(bv.strafeLeg, tv.strafeLeg), alpha),
			slideChance = lerp(bv.slideChance, higherBetter(bv.slideChance, tv.slideChance), alpha),
			slideJumpChance = lerp(
				bv.slideJumpChance,
				higherBetter(bv.slideJumpChance, tv.slideJumpChance),
				alpha
			),
			zoneLead = lerp(bv.zoneLead, higherBetter(bv.zoneLead, tv.zoneLead), alpha),
		},
	}
end

local function worldFor(bot: Bot): Brain.World
	local zone = Zone.read()
	table.clear(enemyScratch)
	table.clear(allyScratch)
	table.clear(focusScratch)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local t = Teams.of(player)
		if character and t and Health.isAlive(character:FindFirstChildOfClass("Humanoid")) then
			if t ~= bot.team then
				table.insert(enemyScratch, character)
			else
				table.insert(allyScratch, character)
			end
		end
	end
	local folder = workspace:FindFirstChild("Dummies")
	if folder then
		for _, model in folder:GetChildren() do
			local t = StateValues.get(model, Teams.ATTRIBUTE)
			if
				model ~= bot.model
				and model:IsA("Model")
				and Context.owns(model)
				and typeof(t) == "number"
			then
				if Health.isAlive(model:FindFirstChildOfClass("Humanoid")) then
					table.insert(if t ~= bot.team then enemyScratch else allyScratch, model)
				end
			end
		end
	end
	for _, other in bots do
		if
			other ~= bot
			and other.team == bot.team
			and other.fighting
			and other.target
			and other.target.visible
			and Health.isAlive(other.humanoid)
		then
			focusScratch[other.target.model] = (focusScratch[other.target.model] or 0) + 1
		end
	end
	return {
		enemies = enemyScratch,
		allies = allyScratch,
		focus = focusScratch,
		roam = BotService.roamPoint(bot.team),
		patrol = patrol,
		zone = zone,
		botDuel = currentBotDuel,
	}
end

-- Where a bot with no information heads: the enemy side (set by
-- MatchService per map), else the middle of the map.
function BotService.setRoamPoints(map: Model?, forTeam1: Vector3?, forTeam2: Vector3?)
	Nav.setMap(map)
	table.clear(roamPoints)
	table.clear(patrol)
	if forTeam1 then
		roamPoints[1] = forTeam1
		table.insert(patrol, forTeam1)
	end
	if forTeam2 then
		roamPoints[2] = forTeam2
		table.insert(patrol, forTeam2)
	end
	-- The middle and both flanks between the two ends.
	if forTeam1 and forTeam2 then
		local mid = (forTeam1 + forTeam2) / 2
		local axis = (forTeam1 - forTeam2) * Vector3.new(1, 0, 1)
		local side = Vector3.new(-axis.Z, 0, axis.X) * 0.3
		table.insert(patrol, mid)
		table.insert(patrol, mid + side)
		table.insert(patrol, mid - side)
	end
end

-- The arena: no ends to head for, just points to go round.
function BotService.setPatrol(map: Model?, points: { Vector3 })
	Nav.setMap(map)
	table.clear(roamPoints)
	table.clear(patrol)
	for _, point in points do
		table.insert(patrol, point)
	end
end

function BotService.roamPoint(team: number): Vector3?
	return roamPoints[team]
end

local function hearShot(shooter: Model, at: Vector3)
	local now = os.clock()
	for _, bot in bots do
		if
			bot.model
			and bot.model ~= shooter
			and bot.fighting
			and Teams.of(shooter) ~= bot.team
		then
			Perception.hear(bot, shooter, at, now)
		end
	end
end

-- Cost of the bots on the server (LihFolk: Script Performance, MicroProfiler
-- Guide): MicroProfiler labels on think and act, and in Studio a rolling
-- average / worst step in ms on ServerStorage.BotOwners (StepMsAvg,
-- StepMsMax), with a warning when the average goes over BUDGET_MS.
local STUDIO = RunService:IsStudio()
local statFrames, statSum, statMax, budgetWarned = 0, 0, 0, false

-- Studio only: with the Workspace attribute BotDebug on, a label over each
-- bot shows its goal, target, health and hits/shots (LihFolk: Visual AI
-- Debugging - State Labels, Path Lines and Perception Gizmos).
local function debugLabel(bot: Bot)
	local head = bot.head
	if not head then
		return
	end
	local gui = head:FindFirstChild("BotDebug")
	if StateValues.get(workspace, "BotDebug") ~= true then
		if gui then
			gui:Destroy()
		end
		return
	end
	local text: TextLabel
	if gui and gui:IsA("BillboardGui") then
		text = gui:FindFirstChildOfClass("TextLabel") :: TextLabel
	else
		local board = Instance.new("BillboardGui")
		board.Name = "BotDebug"
		board.Size = UDim2.fromOffset(220, 40)
		board.StudsOffset = Vector3.new(0, 2.6, 0)
		board.AlwaysOnTop = true
		board.LightInfluence = 0
		text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0.3
		text.Font = Enum.Font.Code
		text.TextScaled = true
		text.Parent = board
		board.Parent = head
	end
	if not text then
		return
	end
	local o = bot.owner
	text.Text = string.format(
		"%s %s>%s\nhp %d  %s/%s",
		bot.name,
		bot.goal,
		if bot.target then bot.target.model.Name else "-",
		math.floor(Brain.healthShare(bot) * 100),
		tostring(StateValues.get(o, "BotHits") or 0),
		tostring(StateValues.get(o, "BotShots") or 0)
	)
end

-- Errors and the stuck watchdog (2026-11-27 bot fixes) -------------------------------------------------

local WATCHDOG = BotsConfig.WATCHDOG
local FLAT = Vector3.new(1, 0, 1)

-- One bot's think or act raising an error must not stop the rest: each runs protected, and a failing bot drops
-- its half-made plan and inputs so the next frame starts clean.
local errorLoggedAt: { [Bot]: number } = setmetatable({}, { __mode = "k" }) :: any
local function traceback(message: any): string
	return debug.traceback(tostring(message), 2)
end

local function releaseInputs(bot: Bot)
	for _, action in bot.inputs do
		if action.Type == Enum.InputActionType.Bool then
			if action:GetState() == true then
				action:Fire(false)
			end
		elseif action:GetState() ~= 0 then
			action:Fire(0)
		end
	end
end

local function reportTelemetry(name: string, value: number, label: string)
	local player = Players:GetPlayers()[1]
	if player then
		Telemetry.event(player, name, value, label)
	end
end

local function botFailed(bot: Bot, where: string, err: string)
	bump("BotErrors")
	Nav.clear(bot.nav)
	bot.moveDir, bot.steerInput = Vector3.zero, Vector3.zero
	pcall(releaseInputs, bot)
	local humanoid = bot.humanoid
	if humanoid then
		humanoid:Move(Vector3.zero, false)
	end
	local now = os.clock()
	local last = errorLoggedAt[bot]
	if not last or now - last >= WATCHDOG.errorLogEvery then
		errorLoggedAt[bot] = now
		HealthLog.problem("bot error", nil, string.format("%s %s: %s", bot.name, where, err))
		reportTelemetry("BotError", 1, where)
	end
end

-- The watchdog: a live bot that keeps asking to move but goes nowhere, or whose body stops following its aim
-- (the body's yaw lags the aim spring), is recovered: the body is pinned to the server again, the route and
-- cover plan are dropped (the stalled patrol point is skipped for a while), the aim spring is re-seated on the
-- body, its turn constraint is switched back on and the humanoid leaves any odd state. No teleports: it walks on
-- from where it stands. Each trip is logged (Output and, live, Analytics "BotStuck").
type Watch = {
	life: number,
	at: number,
	anchor: Vector3,
	anchorAt: number,
	turnSince: number?,
	quietUntil: number,
}
local watches: { [Bot]: Watch } = setmetatable({}, { __mode = "k" }) :: any

local GOOD_STATES: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
}

local function recover(bot: Bot, kind: string, seconds: number, now: number)
	local root, humanoid = bot.root, bot.humanoid
	if not root or not humanoid then
		return
	end
	bump(if kind == "turn" then "StuckTurn" else "StuckMove")
	local okOwner, owner = pcall(root.GetNetworkOwner, root)
	if not okOwner then
		owner = nil
	end
	local repinned = pinOwner(root)
	local state = humanoid:GetState()
	local nav = bot.nav
	local pos = root.Position
	local detail = string.format(
		"%s %s %.1fs goal=%s owner=%s%s state=%s/%s ws=%.1f at=%d,%d,%d steer=%.2f out=%.2f path=%s %d/%d to=%.0f",
		bot.name,
		kind,
		seconds,
		bot.goal,
		if owner then owner.Name else "server",
		if repinned then " (re-pinned)" else "",
		state.Name,
		tostring(StateValues.get(bot.model :: Model, "MoveState")),
		humanoid.WalkSpeed,
		pos.X,
		pos.Y,
		pos.Z,
		bot.steerInput.Magnitude,
		nav.steerDir.Magnitude,
		if nav.computing then "computing" elseif nav.failedFor then "failed" else "ok",
		nav.index,
		#nav.waypoints,
		if nav.goal then ((nav.goal - pos) * FLAT).Magnitude else -1
	)
	if bot.goal == "Roam" and bot.roamGoal then
		bot.roamBlocked[bot.roamGoal] = now + BotsConfig.ROAM_RETRY
	end
	bot.roamGoal = nil
	bot.coverGoal, bot.peekGoal = nil, nil
	bot.coverUntil, bot.peekUntil = 0, 0
	bot.coverAt = now + BotsConfig.COVER_RETRY
	Nav.clear(bot.nav)
	bot.nav.computing = false
	bot.moveDir, bot.steerInput = Vector3.zero, Vector3.zero
	bot.goal, bot.goalSince = "Roam", now
	-- The aim spring sits on the body again (and loses a NaN, if one got in).
	local _, bodyYaw = root.CFrame:ToOrientation()
	bot.yaw = if bodyYaw == bodyYaw then bodyYaw else 0
	if bot.pitch ~= bot.pitch then
		bot.pitch = 0
	end
	bot.yawVel, bot.pitchVel = 0, 0
	local align = aligns[bot]
	if align then
		align.Enabled = true
		align.CFrame = CFrame.Angles(0, bot.yaw, 0)
	end
	if not GOOD_STATES[state] then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
	HealthLog.problem("bot stuck", nil, detail)
	reportTelemetry("BotStuck", math.round(seconds * 10) / 10, kind)
end

local function watchdog(bot: Bot, now: number)
	local root, humanoid = bot.root, bot.humanoid
	-- An anchored body (held in place by the match) isn't stuck, and its ownership can't be read.
	if
		not root
		or not humanoid
		or not bot.fighting
		or root.Anchored
		or not Health.isAlive(humanoid)
	then
		watches[bot] = nil
		return
	end
	local w = watches[bot]
	local pos = root.Position
	if not w or w.life ~= bot.life then
		watches[bot] = {
			life = bot.life,
			at = now,
			anchor = pos,
			anchorAt = now,
			turnSince = nil,
			quietUntil = now + WATCHDOG.cooldown,
		}
		return
	end
	if now - w.at < WATCHDOG.check then
		return
	end
	w.at = now
	-- Ownership slipping without an assembly change would show up here.
	if pinOwner(root) then
		bump("OwnerDrift")
	end
	if now < w.quietUntil then
		w.anchor, w.anchorAt, w.turnSince = pos, now, nil
		return
	end
	-- Turning: the body follows the aim spring through its AlignOrientation within a few frames.
	local _, bodyYaw = root.CFrame:ToOrientation()
	local lag = math.abs(math.deg((bodyYaw - bot.yaw + math.pi) % (2 * math.pi) - math.pi))
	if bot.yaw ~= bot.yaw or lag ~= lag then
		lag = math.huge
	end
	if lag > WATCHDOG.turnDegrees then
		w.turnSince = w.turnSince or now
	else
		w.turnSince = nil
	end
	-- Moving: it asks to move (its eased steering input), isn't slowed to a crawl by a Mod, and covers ground.
	local moveMult = StateValues.get(bot.owner, "MoveMult")
	local wants = bot.steerInput.Magnitude > 0.3
		and not (typeof(moveMult) == "number" and moveMult < 0.35)
	if not wants or ((pos - w.anchor) * FLAT).Magnitude >= WATCHDOG.moveStuds then
		w.anchor, w.anchorAt = pos, now
	end
	local turnFor = if w.turnSince then now - w.turnSince else 0
	if turnFor >= WATCHDOG.turnAfter then
		recover(bot, "turn", turnFor, now)
	elseif now - w.anchorAt >= WATCHDOG.moveAfter then
		recover(bot, "move", now - w.anchorAt, now)
	else
		return
	end
	w.quietUntil = now + WATCHDOG.cooldown
	w.anchor, w.anchorAt, w.turnSince = pos, now, nil
end

local firedHook: ((key: any) -> ())? = nil -- BotService.onFired
local paused = false

function BotService.setPaused(on: boolean)
	if paused == on then
		return
	end
	paused = on
	if on then
		for _, bot in bots do
			if bot.humanoid then
				bot.humanoid:Move(Vector3.zero)
			end
		end
	else
		local now = os.clock()
		for _, bot in bots do
			bot.nextThink = now
		end
	end
end

local function think(bot: Bot, now: number)
	Brain.think(bot, worldFor(bot), now)
end

local function step(dt: number)
	if paused or #bots == 0 then
		return
	end
	local started = os.clock()
	local now = started
	local humanCount, aliveHumans = 0, 0
	for _, player in Players:GetPlayers() do
		local t = Teams.of(player)
		if t == 1 or t == 2 then
			humanCount += 1
			local character = player.Character
			if character and Health.isAlive(character:FindFirstChildOfClass("Humanoid")) then
				aliveHumans += 1
			end
		end
	end
	local team1Bot, team2Bot = false, false
	for _, bot in bots do
		if bot.fighting and Health.isAlive(bot.humanoid) then
			if bot.team == 1 then
				team1Bot = true
			elseif bot.team == 2 then
				team2Bot = true
			end
		end
	end
	if humanCount > 0 and aliveHumans == 0 and team1Bot and team2Bot then
		botOnlySince = botOnlySince or now
		currentBotDuel = math.clamp(
			(now - (botOnlySince :: number) - BotsConfig.BOT_DUEL.grace) / BotsConfig.BOT_DUEL.ramp,
			0,
			1
		)
		for _, bot in bots do
			if
				math.abs(currentBotDuel - bot.botDuelAlpha) >= 0.05
				or (currentBotDuel == 1 and bot.botDuelAlpha < 1)
			then
				bot.profile =
					blendProfile(bot.baseProfile, BotsConfig.BOT_DUEL.target, currentBotDuel)
				bot.botDuelAlpha = currentBotDuel
			end
		end
	else
		botOnlySince = nil
		currentBotDuel = 0
		for _, bot in bots do
			if bot.botDuelAlpha > 0 then
				bot.profile = bot.baseProfile
				bot.botDuelAlpha = 0
			end
		end
	end

	for _, bot in bots do
		local model = bot.model
		if not model or not model.Parent then
			continue
		end
		if now >= bot.nextThink then
			bot.nextThink = now + 1 / BotsConfig.THINK_RATE
			debug.profilebegin("BotThink")
			local ok, err = xpcall(think, traceback, bot, now)
			debug.profileend()
			if not ok then
				botFailed(bot, "think", err)
			end
			if STUDIO then
				debugLabel(bot)
			end
		end
		debug.profilebegin("BotAct")
		local ok, result = xpcall(Brain.act, traceback, bot, dt, aligns[bot])
		debug.profileend()
		local fired = ok and result == true
		if not ok then
			botFailed(bot, "act", result)
		end
		local watched, watchErr = xpcall(watchdog, traceback, bot, now)
		if not watched then
			botFailed(bot, "watchdog", watchErr)
		end
		if fired then
			local head = bot.head
			if head then
				hearShot(model, head.Position)
			end
			if firedHook then
				firedHook(bot.key)
			end
		end
	end
	if STUDIO and #bots > 0 then
		local ms = (os.clock() - started) * 1000
		statFrames += 1
		statSum += ms
		statMax = math.max(statMax, ms)
		if statFrames >= 120 then
			local avg = statSum / statFrames
			local folder = ownerFolder()
			StateValues.set(folder, "StepMsAvg", math.round(avg * 1000) / 1000)
			StateValues.set(folder, "StepMsMax", math.round(statMax * 1000) / 1000)
			StateValues.set(folder, "BotCount", #bots)
			if avg > BotsConfig.BUDGET_MS and not budgetWarned then
				budgetWarned = true
				warn(
					string.format(
						"[BotService] %d bots average %.2f ms per step (budget %.2f)",
						#bots,
						avg,
						BotsConfig.BUDGET_MS
					)
				)
			end
			statFrames, statSum, statMax = 0, 0, 0
		end
	end
end

-- The match's API -----------------------------------------------------------------

-- Adds `count` bots to `team`. Returns their keys.
-- The match's dynamic difficulty (MatchService, Bots/AutoDifficulty): { team 1's level, team 2's } on the skill
-- ladder. Every bot the admin panel hasn't set by hand, and bots made later, play at it. An admin "all bots" pick
-- (Workspace AdminBotDifficulty) and Studio's BotDifficulty win over it.
function BotService.setAuto(levels: { number })
	autoLevels = { levels[1], levels[2] }
	for _, bot in bots do
		if StateValues.get(bot.owner, "AdminDifficulty") == nil then
			local nextProfile, name, level = profile(bot.team, bot.persona)
			bot.level = level
			bot.baseProfile = nextProfile
			bot.profile = if currentBotDuel > 0
				then blendProfile(nextProfile, BotsConfig.BOT_DUEL.target, currentBotDuel)
				else nextProfile
			bot.botDuelAlpha = currentBotDuel
			StateValues.set(bot.seat, "Difficulty", name)
			if STUDIO then
				StateValues.set(bot.owner, "BotLevel", math.round(level * 100) / 100)
			end
		end
	end
end

-- One level for every bot (the arena: there are no sides). Bots made later play at it too.
function BotService.setLevel(level: number)
	sharedLevel = level
	for _, bot in bots do
		if StateValues.get(bot.owner, "AdminDifficulty") == nil then
			local nextProfile, name, at = profile(bot.team, bot.persona)
			bot.level, bot.baseProfile, bot.profile = at, nextProfile, nextProfile
			StateValues.set(bot.seat, "Difficulty", name)
		end
	end
end

-- Told when a bot fires (the arena: its spawn shield ends).
function BotService.onFired(fn: (key: any) -> ())
	firedHook = fn
end

-- Between arena matches, improve the mix using fitted models already in the cache.
function BotService.spreadLooks()
	local worn: { [number]: number } = {}
	for _, bot in bots do
		local id = bot.portraitUserId
		if id then
			worn[id] = (worn[id] or 0) + 1
		end
	end
	for _, bot in bots do
		if bot.avatarPending then
			continue
		end
		local id = bot.portraitUserId
		local base, appearance, portrait =
			Identity.refreshAvatar(bot.name, id, id ~= nil and worn[id] > 1)
		if base and appearance and portrait then
			if id then
				worn[id] -= 1
				if worn[id] == 0 then
					Identity.release(id)
				end
			end
			local old = bot.avatar
			if old then
				old:Destroy()
			end
			setAvatar(bot, base, appearance, portrait)
			worn[portrait] = 1
		end
	end
end

-- A bot that leaves for good gives its look back (the arena's bots come and go for hours).
function BotService.releaseLook(key: any)
	local bot = byKey[key]
	local id = bot and bot.portraitUserId
	if not id then
		return
	end
	for _, other in bots do
		if other ~= bot and other.portraitUserId == id then
			return
		end
	end
	Identity.release(id)
end

-- What the arena's table shows of a bot.
function BotService.infoOf(
	key: any
): { id: string, name: string, level: number, portraitUserId: number? }?
	local bot = byKey[key]
	if not bot then
		return nil
	end
	local level = StateValues.get(bot.owner, "Level")
	return {
		id = "b" .. tostring(StateValues.get(bot.owner, "BotId")),
		name = bot.name,
		level = if typeof(level) == "number" then level else 1,
		portraitUserId = bot.portraitUserId,
	}
end

function BotService.add(team: number, count: number, options: BotOptions?): { any }
	local keys = {}
	for _ = 1, count do
		local bot = newBot(team, options)
		table.insert(bots, bot)
		byKey[bot.key] = bot
		watchAdmin(bot)
		table.insert(keys, bot.key)
		task.spawn(prepareAvatar, bot, options ~= nil and options.plain == true)
	end
	return keys
end

-- Puts a bot on another side (the arena changing its mode); the body it has now keeps the old one's until the next.
function BotService.setTeam(key: any, team: number)
	local bot = byKey[key]
	if bot and bot.team ~= team then
		bot.team = team
		StateValues.set(bot.owner, Teams.ATTRIBUTE, team)
		StateValues.set(bot.seat, Teams.ATTRIBUTE, team)
	end
end

-- A bot that only stands or walks its line (Bots/Types Passive); it stays out of fights.
function BotService.setPassive(key: any, passive: BotTypes.Passive?)
	local bot = byKey[key]
	if bot then
		bot.passive = passive
		bot.fighting = false
	end
end

-- Spawns one bot at `at` (a bot that took a leaver's seat mid-select).
function BotService.spawnOne(key: any, at: CFrame)
	local bot = byKey[key]
	if bot then
		local taken = {}
		for _, other in bots do
			if other ~= bot and other.team == bot.team and other.openingLane then
				taken[other.openingLane] = true
			end
		end
		Tactics.assignOpening(bot, taken)
		task.spawn(spawnBot, bot, at)
	end
end

-- Takes one bot out (a late player took its seat).
function BotService.remove(key: any)
	local bot = byKey[key]
	if bot then
		removeBot(bot)
	end
end

function BotService.clear()
	botOnlySince = nil
	currentBotDuel = 0
	for i = #bots, 1, -1 do
		removeBot(bots[i])
	end
	Identity.releaseLooks()
end

function BotService.keys(): { any }
	local keys = {}
	for _, bot in bots do
		table.insert(keys, bot.key)
	end
	return keys
end

function BotService.isBot(key: any): boolean
	return byKey[key] ~= nil
end

function BotService.teamOf(key: any): number?
	local bot = byKey[key]
	return bot and bot.team
end

function BotService.count(team: number): number
	local n = 0
	for _, bot in bots do
		if bot.team == team then
			n += 1
		end
	end
	return n
end

-- A bot's Mod row for its spectators (ModService.snapshot's shape), by model.
function BotService.modsOf(model: Model): { { [string]: any } }
	local out: { { [string]: any } } = {}
	for _, bot in bots do
		if bot.model == model then
			for slot, id in bot.kit do
				out[slot] = {
					id = if id ~= "" then id else nil,
					level = bot.levels[slot] or "L1",
					charges = bot.modCharges[slot] or 0,
					rechargeAt = bot.modReadyAt[slot],
				}
			end
			break
		end
	end
	return out
end

function BotService.modelOf(key: any): Model?
	local bot = byKey[key]
	return bot and bot.model
end

-- Spawns every bot on `team` on the spawns given, from `startIndex` on
-- (players take the first ones).
function BotService.spawnTeam(team: number, spawns: { SpawnLocation }, startIndex: number)
	local i = startIndex
	local taken = {}
	for _, bot in bots do
		if bot.team == team then
			local spot = spawns[(i - 1) % math.max(#spawns, 1) + 1]
			i += 1
			if spot then
				Tactics.assignOpening(bot, taken)
				if STUDIO then
					StateValues.set(bot.owner, "OpeningStyle", bot.openingStyle)
					StateValues.set(bot.owner, "OpeningLane", bot.openingLane)
				end
				task.spawn(spawnBot, bot, spot.CFrame)
			end
		end
	end
end

-- Alive count and health + shield on `team` (round results).
function BotService.teamState(team: number): (number, number)
	local alive, health = 0, 0
	for _, bot in bots do
		local humanoid = bot.humanoid
		if bot.team == team and humanoid and Health.isAlive(humanoid) then
			alive += 1
			local shield = StateValues.get(humanoid, Combat.SHIELD_ATTRIBUTE)
			health += Health.get(humanoid) + (if typeof(shield) == "number" then shield else 0)
		end
	end
	return alive, health
end

function BotService.isAlive(key: any): boolean
	local bot = byKey[key]
	return bot ~= nil and Health.isAlive(bot.humanoid)
end

-- Only fights during live rounds. Survivors can move during RoundEnd.
function BotService.setFighting(on: boolean, postRound: boolean?)
	if not on then
		botOnlySince = nil
		currentBotDuel = 0
	end
	for _, bot in bots do
		bot.fighting = on
		bot.postRound = postRound == true
		if not on then
			if bot.botDuelAlpha > 0 then
				bot.profile = bot.baseProfile
				bot.botDuelAlpha = 0
			end
			bot.target = nil
			bot.zone = nil
			bot.idleUntil = 0
			Nav.clear(bot.nav)
		end
	end
end

-- The round is over (MatchService.closeRound): what every bot threw goes,
-- like ModService.clearRound for players, and its pending fuses stop.
function BotService.clearRound()
	for _, bot in bots do
		local model = bot.model
		BotMods.clear(bot, model)
		if model then
			HealOrb.clearBarriersFrom(model)
		end
	end
end

-- The draft: picks from the seat's offers (DraftService's seat table), and the guns it brings this round
-- (Bots/BotLoadout). `won`: its side won the last round (nil: the first one).
function BotService.draft(key: any, seat: any, won: boolean?)
	local bot = byKey[key]
	BotDraft.pick(
		seat :: BotDraft.SeatView,
		if bot then bot.profile.tactics.aggression else 0.5,
		rng
	)
	if bot then
		local mates: { [string]: boolean } = {}
		for _, other in bots do
			if other ~= bot and other.team == bot.team then
				local p, s = other.guns.primary, other.guns.secondary
				if p then
					mates[p] = true
				end
				if s then
					mates[s] = true
				end
			end
		end
		local loadout = BotLoadout.pick(bot.guns, bot.level, won, mates, rng)
		-- Studio test switch: Workspace attribute BotGuns = "Operator,Classic" (primary,secondary)
		local forced = if STUDIO then workspace:GetAttribute("BotGuns") else nil
		if typeof(forced) == "string" then
			local ids = string.split(forced, ",")
			if GunLoadout.slotOf(ids[1] or "") == "Primary" then
				loadout.primary = ids[1]
			end
			if GunLoadout.slotOf(ids[2] or "") == "Secondary" then
				loadout.secondary = ids[2]
			end
		end
		seat.botGuns = loadout
	end
end

-- A new match: bots forget the guns they brought to the last one.
function BotService.forgetGuns()
	for _, bot in bots do
		bot.guns = BotLoadout.history()
	end
end

-- The average level of `team`'s bots (nil: none), for the skill the other side showed.
function BotService.averageLevel(team: number): number?
	local sum, n = 0, 0
	for _, bot in bots do
		if bot.team == team then
			sum += bot.level
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

-- What the draft decided: guns and Mods, applied at the next spawn (and now
-- when alive).
function BotService.applyDraft(
	key: any,
	loadout: { [any]: string },
	kit: { string },
	levels: { string },
	drafted: boolean?
)
	local bot = byKey[key]
	if not bot then
		return
	end
	bot.loadout = loadout
	local sidearm = loadout.Secondary
	if drafted and bot.starterSkin and typeof(sidearm) == "string" then
		bot.starterSkin = false
		local line = Identity.starterSkin(sidearm)
		if line then
			bot.skins[sidearm] = line
			if bot.model then
				Locker.publish(bot.model, bot.skins, SkinPreview.BOT_LOCKER)
			end
		end
	end
	BotMods.setKit(bot, kit, levels)
	local model = bot.model
	if model and Health.isAlive(bot.humanoid) then
		BotGun.setLoadout(bot.gun, loadout :: any)
		BotGun.equip(
			bot.gun,
			model,
			bot.owner,
			if bot.gun.slots.Primary then "Primary" else "Secondary"
		)
	end
end

function BotService.giveShield(key: any, amount: number)
	local bot = byKey[key]
	local humanoid = bot and bot.humanoid
	if humanoid then
		StateValues.set(humanoid, Combat.SHIELD_ATTRIBUTE, amount)
	end
end

-- Every bot's body goes (the arena: the next match's map must be empty until it starts).
function BotService.dropBodies()
	for _, bot in bots do
		dropLife(bot)
	end
end

-- One bot's charges (an arena respawn).
function BotService.refillOne(key: any)
	local bot = byKey[key]
	if bot then
		BotMods.refill(bot)
	end
end

-- Magazines into the reserve of the gun in a bot's hand (the arena: for a kill).
function BotService.addReserve(key: any, mags: number)
	local bot = byKey[key]
	local s = bot and bot.gun.equipped and bot.gun.slots[bot.gun.equipped]
	if s then
		s.reserve =
			math.min(s.reserve + math.floor(s.config.magSize * mags), Ammo.roundReserve(s.config))
	end
end

function BotService.giveCharge(key: any, slot: number)
	local bot = byKey[key]
	if bot then
		BotMods.giveCharge(bot, slot)
	end
end

function BotService.refillCharges()
	for _, bot in bots do
		BotMods.refill(bot)
	end
end

-- Config/Bots is consistent (LihFolk system builder: assert config at
-- startup). A bad edit fails loudly here, not as odd behaviour mid-match.
local function checkConfig()
	assert(BotsConfig.PROFILES[BotsConfig.DIFFICULTY], "Config/Bots DIFFICULTY names no profile")
	for name, level in BotsConfig.PROFILES do
		for category, knobs in level :: any do
			for field, value in knobs do
				assert(
					typeof(value) == "number" and value < math.huge and value >= 0,
					`Config/Bots {name}.{category}.{field} must be finite and >= 0`
				)
			end
		end
		local aim = level.aim
		assert(
			aim.aimSmooth > 0 and aim.errorSettle > 0 and aim.errorFloor <= aim.errorStart,
			`Config/Bots {name}.aim has invalid settling or error bounds`
		)
		local probabilities = {
			headChance = aim.headChance,
			recoilControl = aim.recoilControl,
			abilityUse = level.mods.abilityUse,
			minScore = level.mods.minScore,
			flankChance = level.tactics.flankChance,
			swapChance = level.tactics.swapChance,
			aggression = level.tactics.aggression,
			strafePause = level.movement.strafePause,
			slideChance = level.movement.slideChance,
			slideJumpChance = level.movement.slideJumpChance,
		}
		for field, value in probabilities do
			assert(value <= 1, `Config/Bots {name}.{field} must be between 0 and 1`)
		end
		assert(level.mods.interval > 0, `Config/Bots {name}.mods.interval must be positive`)
		assert(level.perception.fov <= 360, `Config/Bots {name}.perception.fov exceeds 360°`)
	end
	for _, name in BotsConfig.SKILL.ladder do
		assert(BotsConfig.PROFILES[name], `Config/Bots SKILL.ladder {name} names no profile`)
	end
	for _, class in { "Sidearm", "SMG", "Shotgun", "Rifle", "Sniper", "MachineGun", "Melee" } do
		local band = BotsConfig.RANGE[class]
		assert(band and band[1] <= band[2], `Config/Bots RANGE.{class} missing or reversed`)
	end
	assert(
		BotsConfig.THINK_RATE > 0 and BotsConfig.THINK_RATE <= 30,
		"Config/Bots THINK_RATE out of range"
	)
end

function BotService.init()
	checkConfig()
end

function BotService.start()
	if not Context.lesson then -- the practice lane's rival wears the bundled body: no avatar lookups
		-- (the arena: everybody in the server, so the looks are built before anybody joins)
		local from = if Context.arena then game:GetService("Players") else Players
		from.PlayerAdded:Connect(Identity.collect)
		for _, player in from:GetPlayers() do
			Identity.collect(player)
		end
		Identity.prefetch()
	end
	WeaponService.onShot(Context.filtered(1, function(player: Player)
		local character = player.Character
		local head = character and character:FindFirstChild("Head")
		if character and head and head:IsA("BasePart") then
			hearShot(character, head.Position)
		end
	end))
	RunService.Heartbeat:Connect(step)
	-- A teammate's Recon: every bot on that team learns where they are.
	BotMods.setRevealListener(function(team: number, targets: { Model })
		local now = os.clock()
		for _, bot in bots do
			if bot.team == team and bot.model then
				for _, model in targets do
					local root = model:FindFirstChild("HumanoidRootPart")
					if root and root:IsA("BasePart") then
						Perception.reveal(bot, model, root.Position, now)
					end
				end
			end
		end
	end)
end

return BotService
