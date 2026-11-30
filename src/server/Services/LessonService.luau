--!strict
-- The first-join practice lane (vault/01 Design/First Session.md; numbers in Config/Lesson): one learner, one
-- passive rival and one complete play: hit it, pick Frost, slow it, finish it. It runs only in a lesson instance
-- (MatchHost.startLesson), on the same guns, hits, draft card, ability and HUD code a duel uses, but with no match
-- loop: nothing is scored, saved, paid or counted (no StatsService, MatchEndService or ProgressionService here).
--
-- The steps, published as MatchState "Lesson" { step, n, of, hint, at } (Controllers/LessonController draws them):
--   arrive  the body is being made (behind the loading cover)
--   hit     "Hit the target": one confirmed gun hit on the rival
--   pick    the real draft screen with the Frost card
--   use     the rival walks side to side; Frost slows it. A miss gets a fresh canister at once
--   finish  the rival can go down; Frost comes back if the slow runs out first
--   done    DUEL WON, then the lobby
-- The rival never shoots. The learner can leave at any time (the `Lesson` remote, "Skip").

local Context = require(script.Parent.Parent.Context) -- this match (MatchKit/Context)
local Globals =
	game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Players = Context.players
local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Lesson)
local Health = require(ReplicatedStorage.Shared.Health)
local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local LoadoutConfig = require(ReplicatedStorage.Shared.Config.Loadout)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local MatchState = require(script.Parent.Parent.MatchState)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Status = require(ReplicatedStorage.Shared.Mods.Status)
local Teams = require(ReplicatedStorage.Shared.Mods.Teams)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local BotService = require(script.Parent.BotService)
local DraftService = require(script.Parent.DraftService)
local MapService = require(script.Parent.MapService)
local ModService = require(script.Parent.ModService)
local CharacterService = require(Globals.CharacterService)
local HealthService = require(Globals.HealthService)
local MovementGuard = require(Globals.MovementGuard)
local WeaponService = require(Globals.WeaponService)
local Net = Context.net

local LessonService = {}

local STEPS = { "hit", "pick", "use", "finish" }
local SLOT = 1 -- the power slot the card fills

local limiter = RateLimit.new(Config.RATE)
local lesson: any = nil -- Context.lesson
local learner: Player? = nil
local over = false
local step = ""
local hint: string? = nil
local fighter: Model? = nil -- the learner's body in the lane
local bodyReady = false
local rivalKey: any = nil
local gunHit = false -- a confirmed gun hit this step
local lastHurt = 0
local thrownAt: number? = nil -- os.clock() of the last accepted Frost throw that hasn't landed a slow
local placed = 0
local saidReady = false
local lastSpawn = 0 -- os.clock() of the last body asked for
local loading = false -- Roblox's own load is making the learner's body (no clone was built)

local function finish(outcome: string)
	if over then
		return
	end
	over = true
	HealthLog.stage("lesson " .. outcome, learner, Context.id)
	lesson.finish(outcome)
end

local function publish()
	local n = table.find(STEPS, step)
	MatchState.set("Lesson", {
		step = step,
		n = n or 0,
		of = #STEPS,
		hint = hint,
		at = workspace:GetServerTimeNow(),
	})
end

local function setStep(name: string)
	step = name
	hint = nil
	publish()
	lesson.step(name)
end

local function setHint(name: string?)
	if hint ~= name then
		hint = name
		publish()
	end
end

local function setLocked(player: Player, locked: boolean)
	StateValues.set(player, MatchState.COMBAT_LOCKED, locked)
end

local function setPhase(phase: MatchState.Phase, seconds: number)
	MatchState.set("EndsAt", workspace:GetServerTimeNow() + seconds)
	MatchState.set("Phase", phase)
end

-- The learner's body ------------------------------------------------------------------

local function spawnPart(): SpawnLocation?
	return MapService.spawns(1)[1]
end

local function mark(body: Model, at: CFrame)
	placed += 1
	fighter = body
	bodyReady = false
	body:SetAttribute("MatchId", Context.id)
	body:SetAttribute("BodySeen", nil)
	body:SetAttribute("ArenaCFrame", at)
	body:SetAttribute("ArenaSpawn", at.Position)
	body:SetAttribute("ArenaTry", placed)
end

-- A body on the learner's spot (the same clone a match spawns), its gun in hand.
local function spawnLearner(player: Player)
	local spot = spawnPart()
	if not spot then
		return
	end
	local at = spot.CFrame + Vector3.new(0, spot.Size.Y / 2 + 3, 0)
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, spot.Position, 6)
	end)
	local body = CharacterService.spawnBody(
		player,
		at,
		MatchConfig.ARENA_SPAWN.ownWait,
		function(new)
			mark(new, at)
		end
	)
	if not body then
		loading = true
		local ok, err = pcall(CharacterService.loadCharacter, player, false)
		loading = false
		body = player.Character
		if not ok or not body then
			HealthLog.problem("lesson spawn failed", player, tostring(err))
			return
		end
		body:PivotTo(at)
		mark(body, at)
	end
	local map = MapService.map()
	if map then
		MovementGuard.bind(player, map, at)
	end
	WeaponService.setMatchLoadout(player, {
		Primary = LoadoutConfig.STARTER.Primary,
		Secondary = LoadoutConfig.STARTER.Secondary,
		Melee = Weapons.DEFAULT_LOADOUT.Melee,
	})
	local humanoid = (body :: Model):FindFirstChildOfClass("Humanoid")
	local by = os.clock() + 2
	while
		humanoid
		and (body :: Model).Parent
		and not Health.isAlive(humanoid)
		and os.clock() < by
	do
		task.wait()
	end
	if player.Parent == PlayersService and (body :: Model).Parent then
		WeaponService.giveLoadout(player)
	end
end

local function finiteVector(v: Vector3): boolean
	for _, n in { v.X, v.Y, v.Z } do
		if n ~= n or n == math.huge or n == -math.huge then
			return false
		end
	end
	return true
end

-- The learner's own screen shows their body with floor under it (Controllers/FloorHoldController).
local function onBodyReady(player: Player, body: unknown, at: unknown)
	if not limiter:allow(player, "BodyReady") or player ~= learner then
		return
	end
	if typeof(body) ~= "Instance" or not body:IsA("Model") or body ~= player.Character then
		return
	end
	local spot = body:GetAttribute("ArenaSpawn")
	if
		typeof(spot) ~= "Vector3"
		or typeof(at) ~= "Vector3"
		or not finiteVector(at)
		or (at - spot).Magnitude > 1
		or body ~= fighter
	then
		return
	end
	local root = body:FindFirstChild("HumanoidRootPart")
	if
		not (root and root:IsA("BasePart"))
		or (root.Position - spot).Magnitude > MatchConfig.ARENA_SPAWN.drift * 2
	then
		return
	end
	body:SetAttribute("BodySeen", true)
	bodyReady = true
end

local function learnerAlive(player: Player): boolean
	local body = player.Character
	return body ~= nil
		and body == fighter
		and body.Parent ~= nil
		and Health.isAlive(body:FindFirstChildOfClass("Humanoid"))
end

-- The rival ----------------------------------------------------------------------------

local function rival(): (Model?, Humanoid?)
	local model = rivalKey and BotService.modelOf(rivalKey)
	local humanoid = model and model:FindFirstChildOfClass("Humanoid")
	return model, humanoid
end

local function spawnRival()
	local spot = MapService.spawns(2)[1]
	if spot and rivalKey then
		BotService.spawnOne(rivalKey, spot.CFrame)
	end
end

-- Faces the learner; "Strafe" walks side to side of its spot.
local function setRival(moving: boolean)
	local spot = MapService.spawns(2)[1]
	if not spot or not rivalKey then
		return
	end
	-- it waits to one side (a phone's AUTO SHOOT would hit it before the learner aimed) and walks the middle
	local middle = MapService.toWorld(Vector3.zero)
	local home = spot.Position
	if moving and middle then
		home = Vector3.new(middle.X, home.Y, home.Z)
	end
	BotService.setPassive(rivalKey, {
		home = home,
		axis = spot.CFrame.RightVector,
		sway = if moving then Config.STRAFE.sway else 0,
		speed = Config.STRAFE.speed,
		rest = Config.STRAFE.rest,
		look = function(): Vector3?
			local body = fighter
			local head = body and body:FindFirstChild("Head")
			return if head and head:IsA("BasePart") then head.Position else nil
		end,
	})
end

local function hindered(): boolean
	local model = rival()
	return model ~= nil and Status.active(model, "Hinder", workspace:GetServerTimeNow())
end

-- Nothing takes the rival down before the last step (full numbers show, and it heals back).
local function damageGuard(victim: Model, humanoid: Humanoid, amount: number): number
	local model = rival()
	if victim ~= model or step == "finish" then
		return amount
	end
	lastHurt = os.clock()
	if Health.get(humanoid) - amount < Config.RIVAL_FLOOR then
		HealthService.set(humanoid, Health.max(humanoid)) -- held fire never wears it down to the floor
	end
	return math.min(amount, math.max(Health.get(humanoid) - Config.RIVAL_FLOOR, 1))
end

local function stepRival()
	local _, humanoid = rival()
	if
		humanoid
		and step ~= "finish"
		and step ~= "done"
		and Health.isAlive(humanoid)
		and Health.get(humanoid) < Health.max(humanoid)
		and os.clock() - lastHurt >= Config.HEAL_AFTER
	then
		HealthService.set(humanoid, Health.max(humanoid))
	end
end

-- The steps ------------------------------------------------------------------------------

-- Waits until `done` (or the lesson is over), keeping the learner's body and the rival there. Returns false when it
-- is over.

local function waitUntil(player: Player, done: () -> boolean): boolean
	while not over do
		if player.Parent ~= PlayersService or not Context.has(player) then
			return false
		end
		if done() then
			return true
		end
		local now = os.clock()
		if not learnerAlive(player) and now - lastSpawn > 4 then
			lastSpawn = now
			task.spawn(spawnLearner, player)
		end
		local model, humanoid = rival()
		if step ~= "finish" and step ~= "done" and model and not Health.isAlive(humanoid) then
			spawnRival()
			task.wait(0.5)
		end
		stepRival()
		task.wait(Config.POLL)
	end
	return false
end

local function runHit(player: Player): boolean
	gunHit = false
	setStep("hit")
	setPhase("Live", 3600)
	setLocked(player, false)
	return waitUntil(player, function()
		return gunHit
	end)
end

local function runPick(player: Player): boolean
	setHint("landed")
	task.wait(Config.PICK_BEAT)
	setLocked(player, true)
	MatchState.set("Round", 2)
	setStep("pick")
	while not over do
		local endsAt = workspace:GetServerTimeNow() + Config.PICK_TIME
		DraftService.open({ player }, 2, endsAt, function()
			return {}
		end)
		setPhase("Draft", Config.PICK_TIME)
		local by = os.clock() + Config.PICK_TIME
		local picked = waitUntil(player, function()
			return DraftService.allLocked({ player }) or os.clock() >= by
		end)
		DraftService.close({ player })
		if not picked then
			return false
		end
		local seat = DraftService.seat(player)
		if seat.kit[SLOT] == Config.MOD then
			ModService.setSlot(player, SLOT, Config.MOD, seat.levels[SLOT])
			ModService.refillCharges(player)
			return true
		end
		task.wait(0.2) -- nothing dealt (never with the script on): deal again
	end
	return false
end

local function runUse(player: Player): boolean
	thrownAt = nil
	WeaponService.refill(player)
	setRival(true)
	setStep("use")
	setPhase("Live", 3600)
	setLocked(player, false)
	local emptySince: number? = nil
	return waitUntil(player, function()
		if hindered() then
			thrownAt = nil
			return true
		end
		local now = os.clock()
		local thrown = thrownAt
		local slots = ModService.snapshot(player)
		local left = if slots[SLOT] then slots[SLOT].charges else 0
		if left > 0 then
			emptySince = nil
		else
			emptySince = emptySince or now
		end
		if
			(thrown and now - thrown >= Config.MISS_AFTER)
			or (emptySince and now - emptySince >= Config.STUCK_AFTER)
		then
			thrownAt, emptySince = nil, nil
			ModService.refillCharges(player)
			setHint("miss")
		end
		return false
	end)
end

local function runFinish(player: Player): boolean
	local _, humanoid = rival()
	if humanoid and Health.isAlive(humanoid) then
		HealthService.set(humanoid, Health.max(humanoid))
	end
	setStep("finish")
	local slowedAt = os.clock()
	return waitUntil(player, function()
		local model, h = rival()
		if model and h and not Health.isAlive(h) then
			return true
		end
		local now = os.clock()
		if hindered() then
			slowedAt = now
			setHint(nil)
		elseif now - slowedAt >= Config.AGAIN_AFTER then
			-- the slow ran out: the power comes back, and the rival can still be shot without it
			local slots = ModService.snapshot(player)
			local left = if slots[SLOT] then slots[SLOT].charges else 0
			local thrown = thrownAt
			if left < 1 and not (thrown and now - thrown < Config.MISS_AFTER) then
				thrownAt = nil
				ModService.refillCharges(player)
			end
			setHint("again")
		end
		return false
	end)
end

local function run(player: Player)
	if not MapService.load(Config.MAP) then
		finish("failed")
		return
	end
	setLocked(player, true)
	MatchState.set("Mode", Config.MODE)
	MatchState.set("RoundsToWin", 1)
	MatchState.set("OnboardingMatch", 0)
	MatchState.set("Round", 1)
	MatchState.set("Score1", 0)
	MatchState.set("Score2", 0)
	MatchState.set("WeaponPhase", MatchState.phaseFor(1).name)
	StateValues.set(player, Teams.ATTRIBUTE, 1)
	WeaponService.setEndless(player, true)
	rivalKey = BotService.add(2, 1, {
		name = Config.RIVAL_NAME,
		level = Config.RIVAL_LEVEL,
		plain = true,
	})[1]
	BotService.applyDraft(rivalKey, {
		Primary = LoadoutConfig.STARTER.Primary,
		Secondary = LoadoutConfig.STARTER.Secondary,
	}, { "", "", "" }, { "", "", "" })
	setRival(false)
	spawnRival()

	-- behind the loading cover: a hidden pick holds the body at its spot like a match's first round
	step = "arrive"
	publish()
	DraftService.setScript({
		roundsToWin = 1,
		rounds = {
			[1] = { select = "none" },
			[2] = { offer = { Config.MOD }, any = true },
		},
	})
	DraftService.open({ player }, 1, workspace:GetServerTimeNow() + Config.BODY_GIVE_UP, function()
		return {}
	end)
	setPhase("Draft", Config.BODY_GIVE_UP)
	local started = os.clock()
	lastSpawn = started
	task.spawn(spawnLearner, player)
	local retried = false
	local there = waitUntil(player, function()
		local waited = os.clock() - started
		if waited >= Config.BODY_GIVE_UP then
			HealthLog.problem("lesson body never ready", player, Context.id)
			finish("failed")
			return true
		end
		if not retried and not bodyReady and waited >= Config.BODY_RETRY then
			retried = true
			lastSpawn = os.clock()
			task.spawn(spawnLearner, player)
		end
		local model = rival()
		return bodyReady and learnerAlive(player) and model ~= nil and model.Parent ~= nil
	end)
	DraftService.close({ player })
	if not there or over then
		return
	end
	if not runHit(player) or not runPick(player) or not runUse(player) or not runFinish(player) then
		return
	end
	setStep("done")
	MatchState.set("Score1", 1)
	MatchState.set("RoundWinner", 1)
	setPhase("RoundEnd", Config.END_TIME)
	task.wait(Config.END_TIME)
	finish("done")
end

-- The learner leaves the lane ("Skip", any time).
local function onRequest(player: Player, action: unknown)
	if not limiter:allow(player, "Lesson") or player ~= learner then
		return
	end
	if typeof(action) ~= "string" then
		return
	end
	if action == "Skip" then
		finish(if step == "done" then "done" else "skip")
	elseif action == "Ready" and step == "hit" and not saidReady then
		-- their screen shows the first cue with no cover on it (a funnel step only)
		saidReady = true
		lesson.step("ready")
	end
end

function LessonService.start()
	lesson = Context.lesson
	if not lesson then
		return -- a real match
	end
	local player = Players:GetPlayers()[1]
	if not player then
		lesson.finish("left")
		return
	end
	learner = player
	-- A body this lane didn't make (the lobby's own load finishing late on a first join) replaced the learner's: a new
	-- one at once, so they are never left standing in the lobby with the lane's cues up.
	player.CharacterAdded:Connect(function(character)
		task.defer(function()
			if
				not over
				and not loading
				and character ~= fighter
				and player.Character == character
			then
				HealthLog.problem("lesson body replaced", player, Context.id)
				lastSpawn = os.clock()
				spawnLearner(player)
			end
		end)
	end)
	Net.event("BodyReady").OnServerEvent:Connect(onBodyReady)
	Net.event("Lesson").OnServerEvent:Connect(onRequest)
	WeaponService.addDamageGuard(Context.filtered(1, damageGuard) :: any)
	WeaponService.onHit(
		Context.filtered(2, function(attacker: Instance, victim: Model, dealt: number)
			-- (Frost deals no damage, so any damage the rival takes from the learner is the gun's)
			if attacker == learner and victim == (rival()) and dealt > 0 then
				gunHit = true
			end
			return nil
		end)
	)
	ModService.onUsed(function(who: Player, id: string)
		if who == learner and id == Config.MOD then
			thrownAt = os.clock()
		end
	end)
	Players.PlayerRemoving:Connect(function(who: Player)
		limiter:forget(who)
		if who == learner then
			finish("left")
		end
	end)
	local ok, err = xpcall(run, debug.traceback, player)
	if not ok then
		HealthLog.problem("lesson error", player, tostring(err))
		finish("failed")
	end
end

return LessonService
