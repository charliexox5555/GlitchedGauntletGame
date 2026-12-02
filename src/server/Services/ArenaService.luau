--!strict
-- The arena (vault/01 Design/Arena Mode Plan.md; rules Shared/ArenaRules, numbers Config/Arena): a drop-in deathmatch
-- in the lobby server. It runs only in the arena's own instance (MatchHost.startArena), on the same guns, hits, draft
-- cards, powers and bots a duel uses, with its own loop: no MatchService, StatsService or duel results.
--
-- A match is STAGES stages of STAGE_TIME seconds with no stop. Free-for-all: every fighter is their own team. Team
-- deathmatch (`mode` "tdm", Config TEAM): two sides, filled and evened, each at its own end of the map. Each stage that
-- starts
-- owes one power pick; it is given on the next death after that, on the respawn screen (one per death, they add up).
-- People join and leave while it runs: what they hold is kept by UserId until the match ends (`kept`), bots fill the
-- empty seats and give one up (on its next death, never mid-fight) for each person who joins.
--
-- MatchState: Mode "arena"; Phase "Live" in a match, "Intermission" between two, "Waiting" with nobody here; EndsAt the
-- match's end (or the intermission's); `Arena` the rest. Between two matches everybody is in the lobby, where the next
-- map is voted on (LobbyServer ArenaVoteService); the bots stay here. Per player: ArenaOwed (picks owed), ArenaPick (the open pick's
-- number, 0 none), ArenaPower1 to 3 (kills so far towards a power's next charge). Remote `Arena`: "Ready" | "Sync" | "Leave" | "Respawn" (client -> server); "Table" | "Down" (server ->
-- its players). Picks themselves are DraftService's (`DraftPick` / `DraftOffer`).

local Context = require(script.Parent.Parent.Context) -- this match (MatchKit/Context)
local Globals =
	game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Players = Context.players
local HttpService = game:GetService("HttpService")
local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ArenaPay = require(ReplicatedStorage.Shared.ArenaPay)
local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local GunLoadout = require(ReplicatedStorage.Shared.GunLoadout)
local Health = require(ReplicatedStorage.Shared.Health)
local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local MatchState = require(script.Parent.Parent.MatchState)
local Mods = require(ReplicatedStorage.Shared.Mods)
local ModsConfig = require(ReplicatedStorage.Shared.Config.Mods)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Teams = require(ReplicatedStorage.Shared.Mods.Teams)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local ArenaSpawns = require(script.Parent.ArenaSpawns)
local AutoDifficulty = require(script.Parent.Parent.Bots.AutoDifficulty)
local BotService = require(script.Parent.BotService)
local ArenaStats = require(Globals.ArenaStats)
local CharacterService = require(Globals.CharacterService)
local DraftService = require(script.Parent.DraftService)
local HealthService = require(Globals.HealthService)
local MapService = require(script.Parent.MapService)
local ModService = require(script.Parent.ModService)
local GunXp = require(ReplicatedStorage.Shared.Config.GunLevels).XP
local MovementGuard = require(Globals.MovementGuard)
local WeaponService = require(Globals.WeaponService)
local PlayerDataService = require(
	game:GetService("ServerScriptService")
		:WaitForChild("LobbyServer")
		:WaitForChild("Services")
		:WaitForChild("PlayerDataService") :: ModuleScript
) :: any
local ArenaVoteService = require(
	game:GetService("ServerScriptService")
		:WaitForChild("LobbyServer")
		:WaitForChild("Services")
		:WaitForChild("ArenaVoteService") :: ModuleScript
) :: any
local LobbyServer = game:GetService("ServerScriptService"):WaitForChild("LobbyServer")
local ArenaDoorService = require(LobbyServer.Services.ArenaDoorService :: ModuleScript) :: any
local Parties = require(LobbyServer.Matchmaking.Parties :: ModuleScript) :: any
local ProgressionService = require(LobbyServer.Services.ProgressionService :: ModuleScript) :: any
local Net = Context.net

local ArenaService = {}

-- "entering": on the way in (cards, then a body). "up": fighting. "down": dead, coming back.
type State = "entering" | "up" | "down"

type Fighter = {
	id: string, -- "p<UserId>" or "b<BotId>"
	key: any, -- DraftService's seat: the Player or the bot's key
	player: Player?,
	bot: any?,
	solo: number, -- their own TeamId (free-for-all)
	side: number, -- 1 or 2 in a team match, else 0
	joined: number, -- os.clock() they came in (people; the newest one changes sides)
	name: string,
	userId: number?,
	level: number,
	order: number,
	kills: number,
	elims: number, -- all credited eliminations; ranking penalties only affect kills on the board
	reachedAt: number,
	deaths: number,
	assists: number,
	powerKills: { number }, -- per slot: kills this life towards its power's next charge
	lost: number, -- kills this death cost
	gunKills: { [string]: number }, -- weapon id -> kills with it (the cutscene's gun)
	taken: number, -- picks taken this match
	glitchDue: boolean, -- a Glitched card for certain on the next pick that can have one
	state: State,
	life: number, -- every enter, death and leave bumps it: an older flow stops
	body: Model?,
	hurtBy: { [string]: number },
	shieldUntil: number,
	owedNow: boolean, -- this death gives a pick
	sooner: boolean, -- they asked to be back before the full wait
	credited: boolean, -- this life's end was somebody's elimination
	retiring: boolean, -- a bot that leaves on its next death
	ready: boolean, -- their screens are up
	waited: boolean, -- their own avatar was already waited for once
	offSince: number?, -- os.clock() they were first seen on a body that isn't theirs
	leftAt: number,
	activeAt: number,
	seenAt: CFrame?,
	upAt: number, -- os.clock() of this life's start
	tally: Tally,
	seconds: number, -- played in this match, up to `since`
	since: number?, -- os.clock() they came into the running match
	lifeKills: number,
	chain: number, -- kills inside Config MULTI.window of each other
	lastKill: number,
	met: { [number]: boolean }, -- the other real people this match, by UserId
	paidSeconds: number, -- of `seconds`, paid for already
	serial: number, -- payments of this match so far
	streakDone: boolean, -- this match moved the win streak already
	counted: boolean, -- it counts as a match played already
	lossOnQuit: boolean, -- a duel took them out of it past half: leaving the server before the trip is a loss
	stagesPaid: { [number]: boolean }, -- stages whose kill was counted in an earlier payment
	gunsPaid: { [string]: number }, -- kills with each gun paid for already
	foes: { [number]: boolean }, -- of `met`, the ones against them
	joinedStage: number,
	onbSeq: number?, -- a replay starts with a fresh seat even in the same live match
}

local ACTIONS = { Ready = true, Sync = true, Leave = true, Respawn = true }
local BODY_WAIT = 2 -- seconds a fresh body may take to be prepared
local STREAM_WAIT = 6

local limiter = RateLimit.new(Config.RATE)
local rng = Random.new()
local remote: any = nil

local fighters: { [string]: Fighter } = {}
local kept: { [number]: Fighter } = {} -- who left this match, by UserId
local teamSerial = 0
local orderSerial = 0
local pickSerial = 0
local spawnSerial = 0
local joinsDue: { [number]: number } = {} -- bots on their way in, per side (0: free-for-all)

local map: Config.MapEntry = Config.MAPS[1]
local mode = "ffa"
local score: { ArenaRules.Score } = { { kills = 0, reachedAt = 0 }, { kills = 0, reachedAt = 0 } } -- the two sides' (team match)
local lastHadTeams = false -- the last vote had a team card
local matchNo = 0
local matchKey = "" -- names this match's payments
local live = false
local started = 0 -- os.clock() this match went live
local liveStageTime = Config.STAGE_TIME
local liveEndsAt = 0 -- server time shared by the match and the lobby
local stage = 0
local part: string? = nil -- of the intermission: "results" | "vote" | "load"
local partEnds = 0
local results: { any } = {}
local winner = 0 -- the side that won (team match; 0: nobody)

local dirty = false
local sentAt = 0

local where: () -> ArenaStats.Where
local meet: () -> ()
local countKill: (a: Fighter, sourceId: string?, headshot: boolean, king: boolean) -> ()

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

local function stageTime(): number
	local test = if RunService:IsStudio()
		then workspace:GetAttribute(Config.STAGE_ATTRIBUTE)
		else nil
	return if typeof(test) == "number" and test >= 5 then test else Config.STAGE_TIME
end

local function fillTo(): number
	local test = if RunService:IsStudio()
		then workspace:GetAttribute(Config.FIGHTERS_ATTRIBUTE)
		else nil
	return if typeof(test) == "number"
		then math.clamp(math.floor(test), 1, Config.MAX_FIGHTERS)
		else Config.FILL_TO
end

local function between(range: { number }): number
	return rng:NextNumber(range[1], range[2])
end

-- What somebody did since they were last paid for this match (the task Path, gun levels, the lifetime kills).
export type Tally = {
	kills: number,
	heads: number,
	slots: { Primary: number, Secondary: number },
	doubles: number,
	triples: number,
	drafted: number,
	levels: { number }, -- powers taken to level 1, 2, 3
	uses: number,
	used: { [string]: boolean },
	guns: { [string]: number },
	bestLife: number,
	stages: { [number]: boolean }, -- stages with a kill
	powerKills: number, -- kills with a power
	leaders: number, -- the leader taken down
	knives: number,
	falls: number,
	spawnDeaths: number, -- eliminated within Config SPAWN_DEATH seconds of coming back
}

local function newTally(): Tally
	return {
		kills = 0,
		heads = 0,
		slots = { Primary = 0, Secondary = 0 },
		doubles = 0,
		triples = 0,
		drafted = 0,
		levels = { 0, 0, 0 },
		uses = 0,
		used = {},
		guns = {},
		bestLife = 0,
		stages = {},
		powerKills = 0,
		leaders = 0,
		knives = 0,
		falls = 0,
		spawnDeaths = 0,
	}
end

-- Who is here --------------------------------------------------------------------------

local function list(): { Fighter }
	local out: { Fighter } = {}
	for _, f in fighters do
		table.insert(out, f)
	end
	return out
end

local function people(): number
	local n = 0
	for _, f in fighters do
		if f.player then
			n += 1
		end
	end
	return n
end

local function teams(): boolean
	return mode == "tdm"
end

local function teamOf(f: Fighter): number
	return if teams() and f.side > 0 then Config.TEAM.ids[f.side] else f.solo
end

-- Their TeamId on whatever carries it.
local function wearTeam(f: Fighter)
	if f.player then
		StateValues.set(f.player, Teams.ATTRIBUTE, teamOf(f))
	elseif f.bot then
		BotService.setTeam(f.bot, teamOf(f))
	end
end

local function sideInfo(side: number): ArenaRules.Side
	local info = { people = 0, total = 0, kills = score[side].kills }
	for _, f in fighters do
		if f.side == side and not f.retiring then
			info.total += 1
			if f.player then
				info.people += 1
			end
		end
	end
	return info
end

local function fighterOf(body: Instance?): Fighter?
	if not body then
		return nil
	end
	local owner: Player? = if body:IsA("Player")
		then body
		elseif body:IsA("Model") then PlayersService:GetPlayerFromCharacter(body)
		else nil
	if owner then
		return fighters["p" .. owner.UserId]
	end
	local botId = StateValues.get(body, "BotId")
	return if botId ~= nil then fighters["b" .. tostring(botId)] else nil
end

local function bodyOf(f: Fighter): Model?
	local player = f.player
	if player then
		return if player.Character == f.body then f.body else nil
	end
	return if f.bot then BotService.modelOf(f.bot) else nil
end

local function isUp(f: Fighter): boolean
	local body = bodyOf(f)
	return f.state == "up" and body ~= nil and body.Parent ~= nil and Health.isAlive(body)
end

local function setLocked(player: Player, locked: boolean)
	StateValues.set(player, MatchState.COMBAT_LOCKED, locked)
end

local function publishOwed(f: Fighter)
	local player = f.player
	if player then
		local owed = if live then ArenaRules.owed(stage, f.taken) else 0
		StateValues.set(player, "ArenaOwed", owed)
	end
end

-- The table and the state ------------------------------------------------------------------

local function ranked(): { Fighter }
	return ArenaRules.ranked(list()) :: any
end

-- The gun with the most kills (nil: none).
local function topGun(f: Fighter): string?
	local best: string?, most = nil, 0
	for id, n in f.gunKills do
		if n > most then
			best, most = id, n
		end
	end
	return best
end

local function rows(): { any }
	local out: { any } = {}
	for _, f in ranked() do
		local level = if f.player then StateValues.get(f.player, "Level") else f.level
		local info = if f.bot then BotService.infoOf(f.bot) else nil
		table.insert(out, {
			id = f.id,
			name = f.name,
			userId = f.userId,
			portrait = f.userId or (if info then info.portraitUserId else nil),
			level = if typeof(level) == "number" then level else f.level,
			kills = f.kills,
			deaths = f.deaths,
			assists = f.assists,
			alive = f.state ~= "down", -- (on the way in is not a death)
			weapon = topGun(f),
			kit = DraftService.kitOf(f.key),
			side = if teams() then f.side else nil,
		})
	end
	return out
end

-- What the lobby's way in shows (PLAY, the portal).
local function showDoor()
	local n = 0
	for _ in fighters do
		n += 1
	end
	ArenaDoorService.show({
		ArenaState = if part == "results" or part == "vote"
			then "vote"
			elseif live then "live"
			else "load",
		ArenaMode = mode,
		ArenaMap = map.id,
		ArenaMapName = map.name,
		ArenaCount = if n > 0 and part ~= "results" and part ~= "vote" then n else nil,
		ArenaEndsAt = if live
			then liveEndsAt
			elseif part == "results" then partEnds + Config.INTERMISSION.vote
			else partEnds,
	})
end

local function publish()
	showDoor()
	MatchState.set("Arena", {
		id = matchNo,
		mode = mode,
		score = if teams() then { score[1].kills, score[2].kills } else nil,
		winner = if teams() and part then winner else nil,
		stage = stage,
		of = Config.STAGES,
		map = map.id,
		part = part,
		partEnds = partEnds,
		results = if part then results else nil,
	})
end

local function setPhase(phase: MatchState.Phase, seconds: number)
	MatchState.set("EndsAt", serverNow() + seconds)
	MatchState.set("Phase", phase)
end

local function sendTable(player: Player?)
	if player then
		remote:FireClient(player, "Table", rows())
	else
		dirty = false
		sentAt = os.clock()
		remote:FireAllClients("Table", rows())
		if teams() and live then
			publish() -- (the sides' totals)
		else
			showDoor()
		end
	end
end

local function setKills(f: Fighter, kills: number)
	f.kills = kills
	f.reachedAt = os.clock()
	dirty = true
end

local function loseKills(f: Fighter, cost: number)
	local left = ArenaRules.lose(f.kills, cost)
	f.lost = f.kills - left
	if teams() and f.side > 0 then
		local s = score[f.side]
		local now = ArenaRules.lose(s.kills, cost)
		if now ~= s.kills then
			score[f.side] = { kills = now, reachedAt = os.clock() }
			dirty = true
		end
	end
	if f.lost > 0 then
		setKills(f, left)
	end
end

-- Bodies ---------------------------------------------------------------------------------

local function enemiesOf(f: Fighter): { ArenaSpawns.Enemy }
	local out: { ArenaSpawns.Enemy } = {}
	for _, other in fighters do
		if other ~= f and teamOf(other) ~= teamOf(f) and isUp(other) then
			local body = bodyOf(other)
			local root = body and body:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				table.insert(out, { position = root.Position })
			end
		end
	end
	return out
end

local function chooseSpot(f: Fighter): CFrame?
	local ignore: { Instance } = {}
	for _, p in PlayersService:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	for _, name in { "Dummies", "GGBodyLimbs", "Effects" } do
		local holder = workspace:FindFirstChild(name)
		if holder then
			table.insert(ignore, holder)
		end
	end
	ArenaSpawns.ignore(ignore)
	local arena = MapService.map()
	if teams() and f.side > 0 and arena then
		local at = ArenaSpawns.chooseFor(f.side, enemiesOf(f), arena:GetPivot())
		if at then
			return at
		end
	end
	return ArenaSpawns.choose(enemiesOf(f))
end

-- Their own Locker guns, as saved now.
local function gunsOf(player: Player): { [any]: string }
	local primary, secondary =
		GunLoadout.forRound(PlayerData.guns(player), MatchConfig.ROUNDS_TO_WIN)
	return {
		Primary = primary :: string,
		Secondary = secondary,
		Melee = Weapons.DEFAULT_LOADOUT.Melee,
	}
end

local function shieldOf(loadout: { [any]: string }): number
	return MatchState.shieldFor(MatchState.phaseFor(1).name, loadout.Primary or loadout.Secondary)
end

-- The powers they hold, in their slots.
local function giveKit(f: Fighter)
	local seat = DraftService.seat(f.key)
	if f.bot then
		local guns = seat.botGuns or GunLoadout.random(rng)
		seat.botGuns = guns
		BotService.applyDraft(f.bot, {
			Primary = guns.primary,
			Secondary = guns.secondary,
			Melee = Weapons.DEFAULT_LOADOUT.Melee,
		}, seat.kit, seat.levels, true)
		return
	end
	local player = f.player
	if not player then
		return
	end
	for slot = 1, ModsConfig.SLOTS do
		local id, level = seat.kit[slot], seat.levels[slot]
		ModService.setSlot(
			player,
			slot,
			if id ~= "" then id else nil,
			if level ~= "" then level else MatchConfig.ABILITY_LEVEL
		)
	end
end

local function mark(f: Fighter, body: Model, at: CFrame)
	spawnSerial += 1
	f.body = body
	body:SetAttribute("MatchId", Context.id)
	body:SetAttribute("BodySeen", nil)
	body:SetAttribute("ArenaCFrame", at)
	body:SetAttribute("ArenaSpawn", at.Position)
	body:SetAttribute("ArenaTry", spawnSerial)
end

local function shield(f: Fighter, body: Model?)
	f.shieldUntil = os.clock() + Config.SHIELD_TIME
	if body then
		body:SetAttribute("SpawnShield", serverNow() + Config.SHIELD_TIME)
	end
end

local function dropShield(f: Fighter)
	if f.shieldUntil > os.clock() then
		f.shieldUntil = 0
		local body = bodyOf(f)
		if body then
			body:SetAttribute("SpawnShield", nil)
		end
	end
end

-- A kill (or, for a level 3 power, an assist): each power with a charge missing is that much nearer to its next one
-- (Config POWER_KILLS; powers that recharge by time are left to their own clock).
local function chargePowers(f: Fighter, assist: boolean)
	local rowsNow = if f.bot
		then (if f.body then BotService.modsOf(f.body) else {})
		elseif f.player then ModService.snapshot(f.player)
		else {}
	for slot = 1, ModsConfig.SLOTS do
		local row = rowsNow[slot] :: any
		local stats = row and row.id and Mods.stats(row.id, row.level)
		local need = if stats
			then ArenaRules.killsFor(row.id, row.level, stats.cooldown, Config.POWER_KILLS :: any)
			else nil
		if not stats or not need or row.charges >= stats.charges then
			f.powerKills[slot] = 0
		elseif not assist or ArenaRules.levelOf(row.level) >= Config.POWER_KILLS.assistFrom then
			f.powerKills[slot] += 1
			if f.powerKills[slot] >= need then
				f.powerKills[slot] = 0
				if f.bot then
					BotService.giveCharge(f.bot, slot)
				elseif f.player then
					ModService.giveCharge(f.player, slot)
				end
			end
		end
		if f.player then
			StateValues.set(f.player, "ArenaPower" .. slot, f.powerKills[slot])
		end
	end
end

local function forgetPowers(f: Fighter)
	for slot = 1, ModsConfig.SLOTS do
		f.powerKills[slot] = 0
		if f.player then
			StateValues.set(f.player, "ArenaPower" .. slot, 0)
		end
	end
end

local function up(f: Fighter, body: Model?)
	f.state = "up"
	forgetPowers(f)
	f.credited = false
	table.clear(f.hurtBy)
	f.seenAt = nil
	f.upAt = os.clock()
	f.lifeKills, f.chain = 0, 0
	if f.player then
		ArenaStats.up(f.player, f.deaths, where())
	end
	shield(f, body)
	dirty = true
end

-- Whether the flow that began with `life` is still this fighter's.
local function current(f: Fighter, life: number): boolean
	return Context.alive and f.life == life and fighters[f.id] == f
end

local function spawnPerson(f: Fighter, life: number)
	local player = f.player
	if not player then
		return
	end
	local loadout = gunsOf(player)
	while current(f, life) and live and player.Parent == PlayersService do
		local spot = chooseSpot(f)
		if not spot then
			return
		end
		local at = spot + Vector3.new(0, 3, 0)
		WeaponService.setMatchLoadout(player, loadout)
		task.spawn(function()
			pcall(player.RequestStreamAroundAsync, player, spot.Position, STREAM_WAIT)
		end)
		player.ReplicationFocus = nil
		local waitFor = if f.waited then 0 else MatchConfig.ARENA_SPAWN.ownWait
		f.waited = true
		local body = CharacterService.spawnBody(player, at, waitFor, function(new)
			mark(f, new, at)
		end, function(): boolean
			return current(f, life) and live and player.Parent == PlayersService
		end)
		if not body and current(f, life) and live then
			local ok, err = pcall(CharacterService.loadCharacter, player, false)
			if not current(f, life) then
				return
			end
			body = player.Character
			if ok and body then
				body:PivotTo(at)
				mark(f, body, at)
			else
				HealthLog.problem("arena spawn failed", player, tostring(err))
			end
		end
		if not current(f, life) then
			return
		end
		if body then
			local humanoid = body:FindFirstChildOfClass("Humanoid")
			local by = os.clock() + BODY_WAIT
			while humanoid and body.Parent and not Health.isAlive(humanoid) and os.clock() < by do
				task.wait()
			end
			if not current(f, life) then
				return
			end
			if
				humanoid
				and body.Parent
				and Health.isAlive(humanoid)
				and player.Character == body
			then
				local arena = MapService.map()
				if arena then
					MovementGuard.bind(player, arena, at)
				end
				StateValues.set(humanoid, Combat.SHIELD_ATTRIBUTE, shieldOf(loadout))
				WeaponService.giveLoadout(player)
				ModService.refillCharges(player)
				setLocked(player, not live)
				up(f, body)
				return
			end
		end
		task.wait(1)
	end
end

-- Once: false when no body came in time (spawnFighter tries again).
local function spawnBotBody(f: Fighter, life: number)
	local spot = chooseSpot(f)
	if not spot or not f.bot then
		return
	end
	local before = BotService.modelOf(f.bot)
	BotService.refillOne(f.bot)
	BotService.spawnOne(f.bot, spot)
	local by = os.clock() + Config.SPAWN_RETRY
	local body = BotService.modelOf(f.bot)
	while (not body or body == before or body.Parent == nil) and os.clock() < by do
		task.wait()
		if not current(f, life) then
			return
		end
		body = BotService.modelOf(f.bot)
	end
	if not body or body == before or not body.Parent or not current(f, life) then
		return
	end
	local guns = DraftService.seat(f.key).botGuns
	BotService.giveShield(f.bot, if guns then shieldOf({ Primary = guns.primary }) else 0)
	f.body = body
	up(f, body)
end

local function spawnFighter(f: Fighter, life: number)
	if f.bot then
		while current(f, life) and live and f.state ~= "up" do
			spawnBotBody(f, life)
			task.wait(0.5)
		end
	else
		spawnPerson(f, life)
	end
end

-- Picks ----------------------------------------------------------------------------------

-- The open pick's card goes on, and the pick is spent.
local function landPick(f: Fighter): string?
	local certain = DraftService.seat(f.key).glitchReason == "underdog"
	local id = DraftService.closeOne(f.key)
	if id then
		f.taken += 1
		if f.player then
			local seat = DraftService.seat(f.key)
			f.tally.drafted += 1
			for slot = 1, ModsConfig.SLOTS do
				if seat.kit[slot] == id and seat.levels[slot] ~= "" then
					local n = math.clamp(ArenaRules.levelOf(seat.levels[slot]), 1, 3)
					f.tally.levels[n] += 1
					ArenaStats.picked(f.player, id, seat.levels[slot], where())
				end
			end
		end
		if certain then
			f.glitchDue = false
		end
		giveKit(f)
		publishOwed(f)
		dirty = true
	end
	return id
end

-- One pick, start to end: cards dealt, locked in or the clock out, the power in its slot. Returns when it is over.
local function runPick(f: Fighter, life: number): boolean
	pickSerial += 1
	local atStage = math.max(stage, 1)
	local certain = f.glitchDue and atStage >= Config.UNDERDOG_STAGE
	local endsAt = serverNow() + Config.PICK_TIME
	local serial = pickSerial
	local offered = DraftService.dealOne(f.key, {
		id = serial,
		endsAt = endsAt,
		kind = ArenaRules.pickKind(f.taken + 1, Config.NEW_PICKS),
		cards = Config.CARDS,
		glitch = atStage >= Config.GLITCH_STAGE,
		certain = certain,
	})
	if not offered then
		return false
	end
	local seat = DraftService.seat(f.key)
	if f.bot then
		BotService.draft(f.bot, seat, nil)
		task.wait(between(Config.BOT.pick))
	else
		local player = f.player :: Player
		StateValues.set(player, "ArenaPick", serial)
		local by = os.clock() + Config.PICK_TIME
		while current(f, life) and not seat.locked and os.clock() < by do
			task.wait(Config.POLL)
		end
		if seat.locked then
			f.activeAt = os.clock()
		end
		if player.Parent == PlayersService and current(f, life) then
			StateValues.set(player, "ArenaPick", 0)
		end
	end
	if not current(f, life) then
		return false -- (whoever ended this flow closed the pick)
	end
	return landPick(f) ~= nil
end

local function dropPick(f: Fighter)
	DraftService.closeOne(f.key, true)
	local player = f.player
	if player and player.Parent == PlayersService then
		StateValues.set(player, "ArenaPick", 0)
	end
end

-- Life ------------------------------------------------------------------------------------

-- In through the door: the first cards (none for somebody coming back), then a body once the match is on.
local function enter(f: Fighter)
	f.life += 1
	local life = f.life
	f.state = "entering"
	f.body = nil
	local player = f.player
	if player then
		setLocked(player, true)
		StateValues.set(player, "ArenaPick", 0)
		StateValues.set(player, "DraftLocked", true)
	end
	publishOwed(f)
	dirty = true
	task.spawn(function()
		if player then
			local by = os.clock() + Config.READY_WAIT
			while current(f, life) and not f.ready and os.clock() < by do
				task.wait(Config.POLL)
			end
		else
			task.wait(between(Config.BOT.enter))
		end
		-- (somebody who walks out and straight back in waits as long as a respawn)
		local since = os.clock() - f.leftAt
		if since < Config.RESPAWN then
			task.wait(Config.RESPAWN - since)
		end
		while current(f, life) and part ~= nil and part ~= "load" do
			task.wait(Config.POLL) -- between two matches: the cards come as the next map loads
		end
		if not current(f, life) then
			return
		end
		if player then
			ArenaStats.entered(player, live, where())
		end
		for _ = 1, ArenaRules.entryPicks(stage, f.taken, Config.ENTRY_PICKS_LATE) do
			if not current(f, life) or not runPick(f, life) then
				break
			end
		end
		while current(f, life) and not live do
			task.wait(Config.POLL)
		end
		if current(f, life) then
			giveKit(f)
			spawnFighter(f, life)
		end
	end)
end

-- Down: the death camera, the pick this death gives (if one is owed), back in.
local function comeBack(f: Fighter, life: number)
	local downAt = os.clock()
	local wait = Config.RESPAWN + (if f.bot then between(Config.BOT.respawn) else 0)
	if f.owedNow then
		task.wait(Config.PICK_DELAY)
		if not current(f, life) then
			return
		end
		runPick(f, life)
	end
	while current(f, life) and os.clock() - downAt < wait do
		if f.sooner and os.clock() - downAt >= Config.RESPAWN_EARLY then
			break
		end
		task.wait(Config.POLL / 2)
	end
	if current(f, life) and live then
		spawnFighter(f, life)
	end
end

local removeBot: (f: Fighter) -> ()
local balanceBots: (now: boolean?) -> ()

-- Parties stay together: somebody of theirs is on this side.
local function withFriend(f: Fighter, side: number): boolean
	if not f.player then
		return false
	end
	for _, member in Parties.members(f.player) do
		local other = fighters["p" .. member.UserId]
		if other and other ~= f and other.side == side then
			return true
		end
	end
	return false
end

-- A side has become two people short: the other's newest joiner (never out of a party) changes sides as they go down.
local function changeSides(f: Fighter)
	if not teams() or not f.player then
		return
	end
	local a, b = sideInfo(1).people, sideInfo(2).people
	local short = ArenaRules.shortSide(a, b, Config.TEAM.moveGap)
	if not short or f.side == short or withFriend(f, f.side) then
		return
	end
	for _, other in fighters do
		if
			other.player
			and other ~= f
			and other.side == f.side
			and other.joined > f.joined
			and not withFriend(other, other.side)
		then
			return
		end
	end
	f.side = short
	wearTeam(f)
	meet()
	remote:FireClient(f.player, "Moved", nil)
	balanceBots()
	dirty = true
end

local function onDowned(humanoid: Humanoid)
	local body = humanoid.Parent
	local f = body and fighterOf(body)
	if not f or not body or not live or f.state ~= "up" or bodyOf(f) ~= body then
		return
	end
	f.life += 1
	local life = f.life
	f.state = "down"
	f.deaths += 1
	f.lifeKills = 0
	if f.player then
		ArenaStats.death(f.player, where())
	end
	if f.player and os.clock() - f.upAt < Config.SPAWN_DEATH then
		f.tally.spawnDeaths += 1
		ArenaStats.simple(f.player, "SpawnDeath", 1, where())
	end
	f.lost = 0
	f.owedNow = ArenaRules.owed(stage, f.taken) > 0
	f.sooner = false
	f.credited = false
	dirty = true
	if f.player then
		setLocked(f.player, true)
	end
	-- after the hit's own listeners (onHit): whose elimination it was
	task.defer(function()
		if not live or not current(f, life) then
			return
		end
		if not f.credited then
			local root = body:FindFirstChild("HumanoidRootPart")
			local arena = MapService.map()
			local depth = arena and StateValues.get(arena, "KillDepth")
			local killY = if arena
				then arena:GetPivot().Position.Y - (if typeof(depth) == "number"
					then depth
					else MatchConfig.KILL_DEPTH)
				else -math.huge
			if root and root:IsA("BasePart") and root.Position.Y < killY then
				loseKills(f, Config.FALL_COST)
				f.tally.falls += 1
				if f.player then
					ArenaStats.simple(f.player, "Fall", 1, where())
				end
			end
		end
		changeSides(f)
		if f.player then
			remote:FireClient(f.player, "Down", {
				respawnAt = serverNow() + Config.RESPAWN,
				pick = f.owedNow,
				lost = f.lost,
			})
		end
		if f.retiring then
			task.wait(Config.RESPAWN)
			if not current(f, life) then
				return
			elseif f.retiring then
				removeBot(f)
				return
			end
			-- (somebody left meanwhile: it stays)
		end
		comeBack(f, life)
	end)
end

-- A kill on the record: streaks, gun or power, stage (bots keep none).
function countKill(a: Fighter, sourceId: string?, headshot: boolean, king: boolean)
	if not a.player then
		return
	end
	local t = a.tally
	local now = os.clock()
	a.lifeKills += 1
	a.chain = if now - a.lastKill <= Config.MULTI.window then a.chain + 1 else 1
	a.lastKill = now
	t.kills += 1
	a.elims += 1
	t.bestLife = math.max(t.bestLife, a.lifeKills)
	t.stages[stage] = true
	t.heads += if headshot then 1 else 0
	t.leaders += if king then 1 else 0
	if a.chain == 2 then
		t.doubles += 1
	elseif a.chain == 3 then
		t.triples += 1
	end
	local gun = if sourceId then Weapons.get(sourceId) else nil
	if gun and gun.fireMode == "Melee" then
		t.knives += 1
	elseif gun and sourceId then
		t.guns[sourceId] = (t.guns[sourceId] or 0) + 1
		if gun.slot == "Primary" or gun.slot == "Secondary" then
			t.slots[gun.slot] += 1
		end
	elseif sourceId then
		t.powerKills += 1
	end
	if a.chain >= 2 then
		ArenaStats.multi(a.player, a.chain, where())
	end
	if gun and gun.fireMode == "Melee" then
		ArenaStats.simple(a.player, "KnifeKill", 1, where())
	end
end

-- Every hit: assists, kills. Returns the assisters (the kill feed).
local function onHit(
	attacker: Instance,
	victim: Model,
	dealt: number,
	killed: boolean,
	headshot: boolean?,
	sourceId: string?
): { number }?
	local a, v = fighterOf(attacker), fighterOf(victim)
	if not live or not v then
		return nil
	end
	if a then
		dropShield(a)
		a.activeAt = os.clock()
	end
	if not a or a == v then
		return nil
	end
	if dealt > 0 then
		v.hurtBy[a.id] = os.clock()
	end
	if not killed or v.credited then
		return nil
	end
	v.credited = true
	local king = a.player ~= nil and not teams() and ArenaRules.leader(ranked()) == v.id
	setKills(a, a.kills + 1)
	countKill(a, sourceId, headshot == true, king)
	if teams() and a.side > 0 then
		score[a.side] = { kills = score[a.side].kills + 1, reachedAt = os.clock() }
	end
	local gun = if sourceId then Weapons.get(sourceId) else nil
	if gun and gun.fireMode == "Melee" then
		loseKills(v, Config.KNIFE_COST)
	elseif gun and sourceId then
		a.gunKills[sourceId] = (a.gunKills[sourceId] or 0) + 1
	end
	if a.player then
		ArenaStats.kill(a.player, where())
	end
	if isUp(a) then
		chargePowers(a, false)
		if a.bot then
			BotService.addReserve(a.bot, Config.KILL_AMMO_MAGS)
		elseif a.player then
			local body = bodyOf(a)
			local humanoid = body and body:FindFirstChildOfClass("Humanoid")
			if humanoid and teamOf(a) ~= teamOf(v) then
				local healed = HealthService.heal(humanoid, Config.KILL_HEAL)
				if healed > 0 then
					remote:FireClient(a.player, "KillHeal", healed)
				end
			end
			local own = gun ~= nil and WeaponService.getLoadout(a.player)[gun.slot] == sourceId
			WeaponService.addReserve(
				a.player,
				if gun and own and gun.slot ~= "Melee" then gun.slot else "Primary",
				Config.KILL_AMMO_MAGS
			)
		end
	end
	local assists: { number } = {}
	for id, at in v.hurtBy do
		local helper = fighters[id]
		if
			helper
			and helper ~= a
			and teamOf(helper) ~= teamOf(v)
			and os.clock() - at <= MatchConfig.ASSIST_WINDOW
		then
			helper.assists += 1
			if isUp(helper) then
				chargePowers(helper, true)
			end
			table.insert(assists, helper.userId or 0)
		end
	end
	table.clear(v.hurtBy)
	return if #assists > 0 then assists else nil
end

-- Nothing hurts a fresh body, and nothing hurts anybody outside a match.
local function damageGuard(victim: Model, _humanoid: Humanoid, amount: number): number
	local f = fighterOf(victim)
	if not live or (f and f.shieldUntil > os.clock()) then
		return 0
	end
	return amount
end

-- Bots --------------------------------------------------------------------------------------

local function newFighter(id: string, key: any, name: string): Fighter
	teamSerial += 1
	orderSerial += 1
	return {
		id = id,
		key = key,
		player = nil,
		bot = nil,
		solo = Config.TEAM_FIRST + teamSerial,
		side = 0,
		joined = os.clock(),
		name = name,
		userId = nil,
		level = 1,
		order = orderSerial,
		kills = 0,
		elims = 0,
		reachedAt = 0,
		deaths = 0,
		assists = 0,
		powerKills = { 0, 0, 0 },
		lost = 0,
		gunKills = {},
		taken = 0,
		glitchDue = false,
		state = "entering",
		life = 0,
		body = nil,
		hurtBy = {},
		shieldUntil = 0,
		owedNow = false,
		sooner = false,
		credited = false,
		retiring = false,
		ready = false,
		waited = false,
		offSince = nil,
		leftAt = -math.huge,
		activeAt = os.clock(),
		seenAt = nil,
		upAt = 0,
		tally = newTally(),
		seconds = 0,
		since = nil,
		lifeKills = 0,
		chain = 0,
		lastKill = -math.huge,
		met = {},
		paidSeconds = 0,
		serial = 0,
		streakDone = false,
		counted = false,
		lossOnQuit = false,
		stagesPaid = {},
		gunsPaid = {},
		foes = {},
		joinedStage = 1,
	}
end

-- Snapshot the public server's roster once per match, including people still in the hub.
local function setBotLevel()
	local sum, n, mobile = 0, 0, 0
	for _, player in PlayersService:GetPlayers() do
		local data = PlayerDataService.get(player)
		local prog = data and data.prog
		local saved = prog and prog.bot
		local device = StateValues.get(player, "Device")
		if device == "Mobile" then
			mobile += 1
		end
		if prog and prog.matches == 0 then -- somebody's first match: the easiest they come
			sum += AutoDifficulty.limits({ mobile = 0, players = 1, onboarding = true }).min
		else
			sum += AutoDifficulty.prior({
				saved = saved and saved.skill,
				level = if prog then prog.level else 1,
				device = if typeof(device) == "string" then device else nil,
				matches = if prog then prog.matches else 0,
				wins = if prog then prog.wins else 0,
			})
		end
		n += 1
	end
	if n == 0 then
		return
	end
	local limits = AutoDifficulty.limits({ mobile = mobile, players = n })
	BotService.setLevel(math.clamp(sum / n, limits.min, limits.max))
end

-- `side`: 0 in a free-for-all.
local function addBot(side: number)
	local n = 0
	for _ in fighters do
		n += 1
	end
	if n >= Config.MAX_FIGHTERS then
		return
	end
	local team = if side > 0 then Config.TEAM.ids[side] else Config.TEAM_FIRST + teamSerial + 1
	local key = BotService.add(team, 1)[1]
	local info = BotService.infoOf(key)
	if not info then
		return
	end
	local f = newFighter(info.id, key, info.name)
	f.bot = key
	f.side = side
	f.level = info.level
	fighters[f.id] = f
	DraftService.seat(key)
	BotService.setFighting(live)
	enter(f)
end

function removeBot(f: Fighter)
	f.retiring = true
	f.life += 1
	DraftService.closeOne(f.key, true)
	DraftService.forget(f.key)
	fighters[f.id] = nil
	if f.bot then
		BotService.releaseLook(f.bot)
		BotService.remove(f.bot)
	end
	dirty = true
end

-- Bots up to the fill, one fewer for each person (team match: on each side). A bot too many leaves on its next death;
-- one that is already down or not in yet goes at once.
local function groupBots(side: number): number
	if side == 0 then
		return ArenaRules.bots(people(), fillTo())
	end
	local a, b = sideInfo(1).people, sideInfo(2).people
	local size = ArenaRules.sideSize(
		a,
		b,
		if fillTo() == Config.FILL_TO then Config.TEAM.size else fillTo() // 2
	)
	local room = Config.MAX_FIGHTERS - math.max(a, b)
	return math.max(math.min(size, room) - (if side == 1 then a else b), 0)
end

local function balanceGroup(side: number, now: boolean?)
	local here: { Fighter } = {}
	local staying = 0
	for _, f in ranked() do
		if f.bot and f.side == side then
			table.insert(here, f)
			if not f.retiring then
				staying += 1
			end
		end
	end
	local wanted = groupBots(side)
	-- somebody left again: a bot about to go stays
	for _, f in here do
		if staying < wanted and f.retiring then
			f.retiring = false
			staying += 1
		end
	end
	for _ = 1, wanted - staying - (joinsDue[side] or 0) do
		if now then
			addBot(side)
		else
			local match = matchNo
			joinsDue[side] = (joinsDue[side] or 0) + 1
			task.delay(between(Config.BOT.join), function()
				if not Context.alive or matchNo ~= match or stage == 0 then
					return
				end
				joinsDue[side] = math.max((joinsDue[side] or 0) - 1, 0)
				if (not live and part ~= "load") or (side > 0) ~= teams() then
					return
				end
				local n = 0
				for _, f in fighters do
					if f.bot and f.side == side and not f.retiring then
						n += 1
					end
				end
				if n < groupBots(side) then
					addBot(side)
				end
			end)
		end
	end
	-- too many: the lowest in the table first
	for i = #here, 1, -1 do
		if staying <= wanted then
			break
		end
		local f = here[i]
		if not f.retiring then
			staying -= 1
			if f.state == "up" and live then
				f.retiring = true
			else
				removeBot(f)
			end
		end
	end
end

function balanceBots(now: boolean?)
	if teams() then
		balanceGroup(1, now)
		balanceGroup(2, now)
	else
		balanceGroup(0, now)
	end
end

-- A bot usually gives up its seat on death. Under a burst of joins the hard arena cap takes priority.
local function trimOverflowBots()
	local roster = list()
	local extra = #roster - Config.MAX_FIGHTERS
	if extra <= 0 then
		return
	end
	roster = ArenaRules.ranked(roster) :: any
	for i = #roster, 1, -1 do
		local f = roster[i]
		if f.bot and f.retiring then
			removeBot(f)
			extra -= 1
			if extra <= 0 then
				return
			end
		end
	end
end

-- Somebody new in a team match: their side.
local function takeSide(f: Fighter)
	if not teams() then
		f.side = 0
	elseif f.side == 0 then
		local friend: number? = nil
		for side = 1, 2 do
			if withFriend(f, side) then
				friend = side
			end
		end
		f.side = ArenaRules.sideFor(sideInfo(1), sideInfo(2), friend, Config.TEAM.size)
	end
end

-- People ---------------------------------------------------------------------------------------

-- Where things happen, for the stats.
function where(): ArenaStats.Where
	return { teams = teams(), map = map.id, stage = stage, id = matchKey }
end

local function paymentKey(f: Fighter): string
	return if f.onbSeq then `{matchKey}:{f.onbSeq}` else matchKey
end

-- The total entitlement when a fighter leaves or finishes. The progression write settles only the unpaid balance.
local function payOut(f: Fighter, finished: boolean, place: number, why: string?)
	local userId = f.userId
	if not userId then
		return
	end
	local since = f.since
	if since then
		f.seconds += math.max(
			math.min(os.clock(), started + liveStageTime * Config.STAGES) - since,
			0
		)
		f.since = nil
	end
	local others: { number } = {}
	for id in f.met do
		table.insert(others, id)
	end
	local n = 0
	for _ in fighters do
		n += 1
	end
	local m: ArenaPay.Match = {
		teams = teams(),
		seconds = f.seconds,
		length = liveStageTime * Config.STAGES,
		kills = f.elims,
		assists = f.assists,
		finished = finished,
		place = place,
		fighters = n,
		won = teams() and f.side == winner,
		botsOnly = #others == 0,
	}
	local owed = math.max(ArenaRules.owed(stage, f.taken), 0)
	if f.player then
		ArenaStats.played(f.player, matchKey, m.seconds)
		if finished then
			ArenaStats.matchEnd(f.player, m, f.joinedStage, owed, where())
		else
			ArenaStats.quit(f.player, m, f.state == "up", why, where())
		end
	end
	if f.seconds < ArenaPay.MIN_SECONDS then
		return
	end
	local total = ArenaPay.total(m)
	local won = ArenaPay.won(m)
	local pulled = why == "duel" or why == "shutdown"
	local streak = if f.streakDone then nil else ArenaPay.streak(m, won, pulled)
	f.lossOnQuit = why == "duel" and not f.streakDone and ArenaPay.streak(m, won, false) == "loss"
	if streak then
		f.streakDone = true
	end
	local matched = not f.counted and ArenaPay.counts(m)
	f.counted = f.counted or matched
	local foes: { number } = {}
	for id in f.foes do
		table.insert(foes, id)
	end
	local t = f.tally
	local guns = {}
	for gun, kills in t.guns do
		-- (one match's cap over all its payments)
		local before = f.gunsPaid[gun] or 0
		local now = math.min(before + kills, GunXp.killMax)
		f.gunsPaid[gun] = now
		if now > before then
			guns[gun] = { kills = now - before, rounds = 0, roundsWon = 0 }
		end
	end
	local used: { string } = {}
	for id in t.used do
		table.insert(used, id)
	end
	local stagesWithKill = 0
	for at in t.stages do
		if not f.stagesPaid[at] then
			f.stagesPaid[at] = true
			stagesWithKill += 1
		end
	end
	f.serial += 1
	f.tally = newTally()
	local secondsNow = f.seconds
	local at = where()
	local ok, err = pcall(ProgressionService.reportArena, userId, {
		matchKey = paymentKey(f),
		serial = f.serial,
		result = if finished then matchNo else nil,
		coins = total.coins,
		progress = {
			xp = total.xp,
			kills = t.kills,
			matched = matched,
			won = won,
			streak = streak,
			opponents = if #others == 1 then foes else {},
		},
		botsOnly = m.botsOnly,
		liveSeconds = math.floor(secondsNow - f.paidSeconds),
		tasks = {
			arena = true,
			teams = m.teams,
			played = finished and ArenaPay.counts(m),
			won = won,
			top3 = finished and not m.teams and place <= 3,
			map = at.map,
			elims = t.kills,
			headshotElims = t.heads,
			doubles = t.doubles,
			triples = t.triples,
			slotElims = t.slots,
			drafted = t.drafted,
			uses = t.uses,
			powersUsed = used,
			powerLevels = { t.levels[1], t.levels[2], t.levels[3] },
			bestLife = t.bestLife,
			stageKills = stagesWithKill,
			powerKills = t.powerKills,
			leaders = t.leaders,
		},
		guns = guns,
		after = function(player: Player, gain: any, coins: number)
			ArenaStats.paid(player, coins, gain.xp, at)
			if matched then
				ArenaStats.saved(player)
			end
		end,
	})
	f.paidSeconds = secondsNow
	if not ok then
		warn("[ArenaService] progression report failed:", err)
	end
end

local function seatName(userId: number): string
	return "kept:" .. userId
end

local function syncBotActivity()
	local active = live and people() > 0
	BotService.setPaused(not active)
	BotService.setFighting(active)
end

local function onJoin(player: Player)
	local id = "p" .. player.UserId
	if fighters[id] or not Context.has(player) or player.Parent ~= PlayersService then
		return
	end
	-- no body until they are in (their screen shows the arena from above behind the cards)
	setLocked(player, true)
	WeaponService.setMatchLoadout(player, gunsOf(player))
	local old = player.Character
	player.Character = nil
	if old then
		old:Destroy()
	end
	local seq = StateValues.get(player, "OnbResetSeq")
	local onbSeq = if typeof(seq) == "number" then seq else nil
	local f = kept[player.UserId]
	kept[player.UserId] = nil
	local previousPayment = if f then f.serial else 0
	if f and f.onbSeq ~= onbSeq then
		DraftService.forget(seatName(player.UserId))
		f = nil
	end
	if f then
		DraftService.move(seatName(player.UserId), player)
	else
		f = newFighter(id, player, player.DisplayName)
		f.serial = previousPayment
		f.onbSeq = onbSeq
		DraftService.seat(player)
	end
	f.key = player
	f.player = player
	f.userId = player.UserId
	f.name = player.DisplayName
	f.ready = false
	f.activeAt = os.clock()
	f.joined = os.clock()
	f.since = if live then os.clock() else nil
	if f.seconds == 0 then
		f.joinedStage = math.max(stage, 1)
	end
	takeSide(f)
	fighters[id] = f
	wearTeam(f)
	if live then
		meet()
	end
	if stage > 0 then -- (the first one here: the match brings its bots with it)
		balanceBots()
		trimOverflowBots()
	end
	syncBotActivity()
	enter(f)
	dirty = true
	-- ModService takes a moment to know them; the team is ours
	task.defer(function()
		if fighters[id] == f and f.player == player then
			wearTeam(f)
		end
	end)
end

local function onLeave(player: Player)
	limiter:forget(player)
	local why = Context.leaving[player]
	Context.leaving[player] = nil
	local f = fighters["p" .. player.UserId]
	if not f or f.player ~= player then
		return
	end
	f.life += 1
	-- cards that were open are taken as they stand: walking out and back in never deals them again
	if live and DraftService.seat(f.key).solo then
		landPick(f)
	else
		dropPick(f)
	end
	if live then
		payOut(f, false, 0, why)
	end
	fighters[f.id] = nil
	f.player = nil
	f.body = nil
	f.leftAt = os.clock()
	table.clear(f.hurtBy)
	if player.Parent == PlayersService then
		StateValues.set(player, "ArenaOwed", nil)
		StateValues.set(player, "ArenaPick", nil)
		for slot = 1, ModsConfig.SLOTS do
			StateValues.set(player, "ArenaPower" .. slot, nil)
		end
		StateValues.set(player, "DraftLocked", nil)
	end
	-- kept for this match: their powers and score, and what they are owed meanwhile
	kept[player.UserId] = f
	DraftService.move(player, seatName(player.UserId))
	if part ~= "results" and part ~= "vote" then -- (between two matches the bots stay as they are)
		balanceBots()
	end
	syncBotActivity()
	dirty = true
end

local function finiteVector(v: Vector3): boolean
	return Validate.vector(v) ~= nil
end

-- The player's own screen shows their body with floor under it (Controllers/FloorHoldController).
local function onBodyReady(player: Player, body: unknown, at: unknown)
	if not limiter:allow(player, "BodyReady") then
		return
	end
	local f = fighters["p" .. player.UserId]
	if not f or typeof(body) ~= "Instance" or not body:IsA("Model") or body ~= f.body then
		return
	end
	local spot = body:GetAttribute("ArenaSpawn")
	if
		typeof(spot) ~= "Vector3"
		or typeof(at) ~= "Vector3"
		or not finiteVector(at)
		or (at - spot).Magnitude > 1
	then
		return
	end
	body:SetAttribute("BodySeen", true)
end

local function onRequest(player: Player, actionArg: unknown)
	if not limiter:allow(player, "Arena") then
		return
	end
	local action = Validate.enum(actionArg, ACTIONS)
	local f = fighters["p" .. player.UserId]
	if not action or not f then
		return
	end
	if action == "Ready" then
		f.ready = true
		sendTable(player)
	elseif action == "Respawn" then
		f.sooner = f.state == "down"
	elseif action == "Sync" then
		sendTable(player)
	elseif action == "Leave" then
		ArenaVoteService.decline(player) -- (a party's leader doesn't pull them straight back)
		local home = Context.sendHome
		if home then
			home(player, "left")
		end
	end
end

-- Standing still for too long: back to the lobby.
local SETTLE = 2
local function checkIdle()
	if RunService:IsStudio() and workspace:GetAttribute(Config.NO_IDLE_ATTRIBUTE) == true then
		return
	end
	local now = os.clock()
	for _, f in fighters do
		local player = f.player
		if not player then
			continue
		end
		local body = if f.state == "up" then bodyOf(f) else nil
		local root = body and body:FindFirstChild("HumanoidRootPart")
		if not (root and root:IsA("BasePart")) then
			continue -- (dying and coming back is nothing they did)
		end
		if now - f.upAt < SETTLE then
			continue -- (nor is landing on the spot)
		end
		local seen = f.seenAt
		if not seen then
			f.seenAt = root.CFrame
			seen = root.CFrame
		end
		if
			(root.Position - seen.Position).Magnitude > 0.5
			or root.CFrame.LookVector:Dot(seen.LookVector) < 0.999
		then
			f.seenAt = root.CFrame
			f.activeAt = now
		elseif now - f.activeAt >= Config.IDLE_KICK then
			local home = Context.sendHome
			if home then
				HealthLog.stage("arena idle", player, Context.id)
				home(player, "idle")
			end
		end
	end
end

-- A body this arena didn't make (Roblox finishing an old load) replaced a fighter's, or theirs is gone: a new one.
local OFF_FOR = 0.5
local function checkBodies(now: number)
	for _, f in fighters do
		local player = f.player
		if player and f.since then
			ArenaStats.played(player, matchKey, f.seconds + now - f.since)
		end
		if not player or f.state ~= "up" then
			f.offSince = nil
			continue
		end
		local body = f.body
		if body and body.Parent and player.Character == body then
			f.offSince = nil
			continue
		end
		local since = f.offSince or now
		f.offSince = since
		if now - since >= OFF_FOR then
			f.offSince = nil
			f.life += 1
			f.state = "down"
			HealthLog.problem("arena body replaced", player, Context.id)
			task.spawn(spawnFighter, f, f.life)
		end
	end
end

-- The match ------------------------------------------------------------------------------------

local function newMatchFor(f: Fighter)
	f.tally = newTally()
	f.seconds, f.since = 0, nil
	f.lifeKills, f.chain, f.lastKill = 0, 0, -math.huge
	f.met = {}
	f.elims = 0
	f.paidSeconds, f.serial, f.streakDone = 0, 0, false
	f.counted, f.lossOnQuit = false, false
	f.stagesPaid, f.gunsPaid, f.foes = {}, {}, {}
	f.joinedStage = 1
end

-- Nothing of a match is left in the world: what everybody put down, threw or lit (timers and fuses in flight too), and
-- on every screen here that and the holes, casings and bodies.
local function clearField()
	for _, f in fighters do
		if f.player then
			ModService.clearRound(f.player)
		end
	end
	BotService.clearRound()
	Net.event("ModFx"):FireAllClients("RoundClear", { match = true })
end

-- The next match's map, empty table and first cards. Empty rounds can reuse the loaded map.
local function prepare(nextMap: Config.MapEntry, nextMode: string, reuseMap: boolean?): boolean
	for _, f in fighters do
		f.life += 1
		dropPick(f)
	end
	if reuseMap and MapService.map() then
		MapService.resetGlass()
	elseif not MapService.load(nextMap.id) then
		return false
	end
	map = nextMap
	local arena = MapService.map() :: Model
	local pivot = arena:GetPivot()
	local ends: { { Vector3 } } = { {}, {} }
	for side = 1, 2 do
		for _, spot in MapService.spawns(side) do
			table.insert(ends[side], spot.Position)
		end
	end
	ArenaSpawns.load(pivot, map.spawns, ends)
	local points: { Vector3 } = {}
	for _, p in map.patrol do
		table.insert(points, pivot:PointToWorldSpace(p))
	end
	BotService.setPatrol(arena, points)
	table.clear(kept)
	clearField()
	BotService.dropBodies()
	DraftService.reset()
	matchNo += 1
	table.clear(joinsDue)
	matchKey = string.sub(HttpService:GenerateGUID(false), 1, 13) .. matchNo
	results = {}
	stage = 1
	mode = nextMode
	for side = 1, 2 do
		score[side] = { kills = 0, reachedAt = 0 }
	end
	-- the sides are drawn new each match (people first, then the bots up to a side each)
	for _, f in fighters do
		f.side = 0
	end
	for _, f in fighters do
		if f.player then
			takeSide(f)
		end
	end
	for _, f in fighters do
		if f.bot and teams() then
			local a, b = sideInfo(1).total, sideInfo(2).total
			f.side = if a <= b then 1 else 2
		end
		wearTeam(f)
	end
	for _, f in fighters do
		f.kills, f.reachedAt = 0, 0
		f.deaths, f.assists = 0, 0
		table.clear(f.gunKills)
		f.taken, f.glitchDue = 0, false
		newMatchFor(f)
		f.activeAt = os.clock()
		f.leftAt = -math.huge
		DraftService.seat(f.key)
		giveKit(f) -- empty slots
	end
	return true
end

local function startStage(n: number)
	stage = n
	if n == Config.UNDERDOG_STAGE then
		local low = ArenaRules.bottomThird(ranked())
		for _, f in fighters do
			f.glitchDue = low[f.id] == true
		end
	end
	for _, f in fighters do
		publishOwed(f)
	end
	publish()
	dirty = true
end

local function stepTable()
	if not dirty or os.clock() - sentAt < Config.TABLE_EVERY then
		return
	end
	sendTable()
end

-- One match, start to end.
local function runMatch()
	live = true
	part = nil
	started = os.clock()
	liveStageTime = stageTime()
	local length = liveStageTime * Config.STAGES
	liveEndsAt = serverNow() + length
	for _, f in fighters do
		if f.player then
			f.since = started
		end
	end
	MatchState.set("Round", matchNo)
	MatchState.set("EndsAt", liveEndsAt)
	MatchState.set("Phase", "Live")
	syncBotActivity()
	meet()
	startStage(1)
	while Context.alive do
		local now = os.clock()
		local elapsed = now - started
		if elapsed >= length then
			break
		end
		local n = ArenaRules.stageAt(elapsed, liveStageTime, Config.STAGES)
		if n ~= stage then
			startStage(n)
		end
		checkIdle()
		checkBodies(now)
		stepTable()
		task.wait(Config.POLL)
	end
end

-- Who has been in this match with whom (real people). Only the start, a join or a side change adds pairs.
function meet()
	for _, f in fighters do
		if f.player then
			for _, other in fighters do
				local id = if other ~= f and other.player then other.userId else nil
				if id then
					f.met[id] = true
					if teamOf(other) ~= teamOf(f) then
						f.foes[id] = true
					end
				end
			end
		end
	end
end

local function takeResults(): { any }
	local out: { any } = {}
	for place, row in rows() do
		row.place = place
		table.insert(out, row)
	end
	return out
end

local function setPart(name: string, seconds: number)
	part = name
	partEnds = serverNow() + seconds
	publish()
end

local function waitOut(seconds: number)
	local by = os.clock() + seconds
	while Context.alive and os.clock() < by do
		stepTable()
		task.wait(Config.POLL)
	end
end

-- Give people time for their first pick. In an empty arena, wait only for the bots' opening drafts.
local function firstPicks()
	local I = Config.INTERMISSION
	local by = os.clock() + I.load
	local settled: number? = nil
	while Context.alive and os.clock() < by do
		local hasPeople, waitingForPeople, waitingForBots = false, false, false
		for _, f in fighters do
			if f.player then
				hasPeople = true
				if f.taken < 1 then
					waitingForPeople = true
					break
				end
			elseif f.bot and not f.retiring and f.taken < 1 then
				waitingForBots = true
			end
		end
		local waiting = if hasPeople then waitingForPeople else waitingForBots
		if waiting then
			settled = nil
		else
			settled = settled or os.clock()
			if os.clock() - settled >= I.settle then
				return
			end
		end
		stepTable()
		task.wait(Config.POLL)
	end
end

local function mapOf(id: string?): Config.MapEntry
	for _, m in Config.MAPS do
		if m.id == id then
			return m
		end
	end
	return Config.MAPS[rng:NextInteger(1, #Config.MAPS)]
end

local function modeOf(id: string?): string
	return if id and Config.MODES[id] then id else "ffa"
end

local function firstMode(): string
	local test = if RunService:IsStudio()
		then workspace:GetAttribute(Config.MODE_ATTRIBUTE)
		else nil
	return modeOf(if typeof(test) == "string" then test else nil)
end

local function firstMap(): Config.MapEntry
	local test = if RunService:IsStudio() then workspace:GetAttribute(Config.MAP_ATTRIBUTE) else nil
	return mapOf(if typeof(test) == "string" then test else nil)
end

-- What the vote is between: never the map just played; sometimes one card is the team mode.
local function ballot(): { string }
	local ids: { string } = {}
	for _, m in Config.MAPS do
		table.insert(ids, rng:NextInteger(1, #ids + 1), m.id)
	end
	local withTeams = ArenaRules.teamCard(lastHadTeams, rng:NextNumber(), Config.TEAM.voteOdds)
	lastHadTeams = withTeams
	local options = ArenaRules.ballot(ids, map.id, withTeams, Config.VOTE_MAPS)
	for i = #options, 2, -1 do -- (the team card stands anywhere)
		local j = rng:NextInteger(1, i)
		options[i], options[j] = options[j], options[i]
	end
	return options
end

-- The bots vote like anybody else, over the vote's length.
local function botVotes(options: { string }, seconds: number)
	local B = Config.BOT_VOTE
	local ballotId = matchNo
	for _, f in fighters do
		local info = if f.bot then BotService.infoOf(f.bot) else nil
		if info and info.portraitUserId and rng:NextNumber() < B.chance then
			local id, pick = f.id, options[rng:NextInteger(1, #options)]
			task.delay(seconds * rng:NextNumber(B.from, B.to), function()
				if Context.alive and fighters[id] then
					ArenaVoteService.cast(ballotId, id, info.portraitUserId, pick)
				end
			end)
		end
	end
end

-- The top three's (team match: the winners') bodies on every screen here, wherever they stand (the cutscene copies them: Util/WinCutscene).
local function showWinners()
	local place = 0
	for _, f in ranked() do
		if teams() and f.side ~= winner then
			continue
		end
		place += 1
		if place > Config.TOP_FACES then
			return
		end
		local body = bodyOf(f)
		if not body then
			continue
		end
		body.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		for _, other in Players:GetPlayers() do
			pcall(body.AddPersistentPlayer, body, other)
		end
	end
end

local function nextRound(
	nextMap: Config.MapEntry,
	nextMode: string,
	reuseMap: boolean?,
	revealed: number?
): boolean
	if not Context.alive or not prepare(nextMap, nextMode, reuseMap) then
		return false
	end
	setBotLevel()
	for _, f in list() do
		if f.retiring then
			removeBot(f)
		end
	end
	BotService.spreadLooks()
	if revealed then
		waitOut(revealed - os.clock())
		if not Context.alive then
			return false
		end
	end
	local loadTime = Config.INTERMISSION.load
	setPhase(Config.PHASE_BREAK :: any, loadTime)
	setPart("load", loadTime)
	for _, f in list() do
		enter(f)
	end
	balanceBots(true) -- new bots start their own entry
	if ArenaVoteService.between() then
		ArenaVoteService.finish(true)
	end
	firstPicks()
	return Context.alive
end

-- Between two matches: the top three and your own line; then everybody is in the lobby for the next map's vote; then
-- whoever is going comes in again, with the first cards.
local function intermission(): boolean
	local I = Config.INTERMISSION
	live = false
	local audience = people()
	if audience == 0 then
		BotService.setPaused(true)
		BotService.setFighting(false)
		return nextRound(map, "ffa", true)
	end
	winner = if teams() then ArenaRules.teamWinner(score[1], score[2]) else 0
	results = takeResults()
	for place, f in ranked() do
		if f.player then
			local ok, err = pcall(payOut, f, true, place)
			if not ok then
				HealthLog.problem("arena pay failed", f.player, tostring(err))
			end
		end
	end
	ArenaStats.mapPlayed(where(), audience)
	for _, f in fighters do
		f.life += 1
		f.state = "entering"
		dropPick(f)
		local player = f.player
		if player then
			setLocked(player, true)
			publishOwed(f)
		end
	end
	BotService.setPaused(true)
	BotService.setFighting(false)
	clearField() -- (nothing burns or pops over the winners)
	setPhase(Config.PHASE_BREAK :: any, I.results)
	showWinners()
	ArenaVoteService.begin()
	setPart("results", I.results)
	sendTable()
	waitOut(I.results)
	if not Context.alive or people() == 0 then
		return nextRound(map, "ffa", true)
	end
	local options = ballot()
	ArenaVoteService.open(matchNo, options, I.vote)
	setPart("vote", I.vote)
	local home = Context.sendHome
	for _, f in list() do
		local player = f.player
		if player and home then
			ArenaVoteService.join(player)
			home(player)
		end
		f.body = nil
	end
	botVotes(options, I.vote)
	waitOut(I.vote)
	local picked = ArenaVoteService.close()
	local revealed = os.clock() + I.reveal
	local pickedMode, pickedMap = ArenaRules.parse(picked or "")
	return nextRound(mapOf(pickedMap), modeOf(pickedMode), false, revealed)
end

local function payEverybody(why: string)
	for _, f in fighters do
		if f.player then
			local ok, err = pcall(payOut, f, false, 0, why)
			if not ok then
				HealthLog.problem("arena pay failed", f.player, tostring(err))
			end
		end
	end
end

local function clearOut()
	if live then -- (after an error in a match: what was played is paid, nobody loses a streak)
		payEverybody("shutdown")
	end
	clearField()
	for _, f in list() do
		if f.bot then
			removeBot(f)
		end
	end
	BotService.setPaused(true)
	BotService.setFighting(false)
	BotService.clear()
	table.clear(kept)
	table.clear(joinsDue)
	-- (after an error: whoever is here comes in again with the next match)
	for _, f in fighters do
		f.life += 1
		f.state = "entering"
		f.body = nil
		dropPick(f)
		local player = f.player
		if player then
			setLocked(player, true)
			local body = player.Character
			if body then
				player.Character = nil
				body:Destroy()
			end
		end
	end
	if ArenaVoteService.between() then -- (after an error in the middle of one)
		ArenaVoteService.finish(false)
	end
	live = false
	part = nil
	results = {}
	stage = 0
	map, mode = firstMap(), firstMode() -- (what the next one will be: the way in shows it)
	partEnds = 0
	publish()
	setPhase("Waiting", 0)
end

local function loop()
	MatchState.set("Mode", Config.MODE)
	MatchState.set("RoundsToWin", 1)
	MatchState.set("OnboardingMatch", 0)
	MatchState.set("Score1", 0)
	MatchState.set("Score2", 0)
	MatchState.set("WeaponPhase", MatchState.phaseFor(1).name)
	clearOut()
	while Context.alive do
		local ready = nextRound(map, mode)
		while ready and Context.alive do
			runMatch()
			ready = Context.alive and intermission()
		end
		clearOut()
		if Context.alive then
			task.wait(Config.SPAWN_RETRY)
		end
	end
end

function ArenaService.start()
	if not Context.arena then
		return -- a duel, the practice lane
	end
	remote = Net.event("Arena")
	remote.OnServerEvent:Connect(onRequest)
	Net.event("BodyReady").OnServerEvent:Connect(onBodyReady)
	WeaponService.addDamageGuard(Context.filtered(1, damageGuard) :: any)
	WeaponService.onHit(Context.filtered(2, onHit))
	HealthService.onDowned(Context.filtered(1, onDowned))
	WeaponService.onShot(Context.filtered(1, function(player: Player)
		local f = fighters["p" .. player.UserId]
		if f then
			dropShield(f)
			f.activeAt = os.clock()
		end
	end))
	BotService.onFired(function(key: any)
		for _, f in fighters do
			if f.bot == key then
				dropShield(f)
				break
			end
		end
	end)
	ModService.onUsed(function(player: Player, modId: string?)
		local f = fighters["p" .. player.UserId]
		if f then
			dropShield(f)
			f.activeAt = os.clock()
			if live and modId then
				f.tally.uses += 1
				if not f.tally.used[modId] then
					f.tally.used[modId] = true
					ArenaStats.used(player, modId, where())
				end
			end
		end
	end)
	-- The server is closing: what everybody played is paid (no streak lost), and the writes get their time.
	game:BindToClose(function()
		if Context.alive and live then
			live = false
			payEverybody("shutdown")
			ProgressionService.waitForWrites(25)
		end
	end)
	-- Pulled out of a match past half by a duel and gone from the server before the trip: that was a loss.
	PlayersService.PlayerRemoving:Connect(function(player: Player)
		local f = kept[player.UserId]
		if f and f.lossOnQuit and StateValues.get(player, "QueueStatus") ~= "teleporting" then
			f.lossOnQuit = false
			f.streakDone = true
			f.serial += 1
			local ok, err = pcall(ProgressionService.reportArena, player.UserId, {
				matchKey = paymentKey(f),
				serial = f.serial,
				coins = 0,
				progress = {
					xp = 0,
					kills = 0,
					matched = false,
					won = false,
					streak = "loss",
					opponents = {},
				},
				botsOnly = false,
				liveSeconds = 0,
				tasks = nil,
				guns = nil,
			})
			if not ok then
				warn("[ArenaService] progression quit report failed:", err)
			end
		end
	end)
	Players.PlayerAdded:Connect(function(player: Player)
		task.defer(onJoin, player) -- after ModService has seen them
	end)
	Players.PlayerRemoving:Connect(onLeave)
	for _, player in Players:GetPlayers() do
		task.defer(onJoin, player)
	end
	while Context.alive do
		local ok, err = xpcall(loop, debug.traceback)
		if not ok then
			HealthLog.problem("arena error", nil, tostring(err))
			task.wait(3)
		end
	end
end

return ArenaService
