--!strict
-- Prepares every combatant (player characters and test dummies): the standard
-- match body (shared/MatchBody: same parts and scales for everyone, drawn as blocks,
-- vault/01 Design/Match Avatar.md), full health with no natural regen (the
-- game's own HP, HealthService: nobody truly dies), standard jump, hats that
-- bullets ignore, hitbox history. In test mode (characters auto-load) a
-- downed player comes back after RESPAWN_TIME.

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Animations = require(ReplicatedStorage.Shared.Config.Animations)
local Collision = require(ReplicatedStorage.Shared.Config.Collision)
local Combat = require(ReplicatedStorage.Shared.Config.Combat)
local Health = require(ReplicatedStorage.Shared.Health)
local MatchBody = require(ReplicatedStorage.Shared.MatchBody)
local Avatar = require(ReplicatedStorage.Shared.Config.Avatar)
local Movement = require(ReplicatedStorage.Shared.Config.Movement)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local SimulationFields = require(ReplicatedStorage.Shared.Simulation.Fields)
local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local HitboxHistory = require(script.Parent.HitboxHistory)
local HealthService = require(script.Parent.HealthService)

local CharacterService = {}

-- Each player's own avatar description (only what Config/Avatar keeps is
-- copied from it), fetched once by userId on join. false = the fetch failed.
local ownDescriptions: { [Player]: HumanoidDescription | false } = {}
-- Characters spawned already wearing the standard body (loadCharacter).
local spawnedStandard: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- Serialize LoadCharacter per player so Lobby and Match spawns cannot collide.
-- A load in progress per player: its token, start and when its body arrived (Avatar.LOAD_STALE).
local loadingPlayers: { [Player]: { token: number, at: number, added: number? } } = {}
local loadToken = 0
local ADDED_GRACE = 2 -- seconds after the body arrives before a load that hasn't returned stops blocking

local function loadBusy(player: Player): boolean
	local busy = loadingPlayers[player]
	if not busy then
		return false
	end
	local now = os.clock()
	-- Measured 2026-11-26: Roblox's load call can hang after the body is already in (the lobby respawn back
	-- from a match), which then blocked the next match's spawn.
	if busy.added and now - busy.added > ADDED_GRACE then
		return false
	end
	return now - busy.at < Avatar.LOAD_STALE
end

local function fetchOwn(player: Player)
	local ok, desc = pcall(function(): HumanoidDescription
		local api = Players :: any
		if api.GetHumanoidDescriptionFromUserIdAsync then
			return api:GetHumanoidDescriptionFromUserIdAsync(player.UserId)
		end
		return api:GetHumanoidDescriptionFromUserId(player.UserId)
	end)
	if player.Parent == Players then
		ownDescriptions[player] = if ok and desc then desc else false
	end
end

-- The standard body for `player`, keeping what Config/Avatar keeps from
-- their own avatar (waits up to FETCH_TIMEOUT for the fetch).
function CharacterService.standardDescription(player: Player): HumanoidDescription
	local started = os.clock()
	while ownDescriptions[player] == nil and os.clock() - started < Avatar.FETCH_TIMEOUT do
		task.wait(0.1)
	end
	local own = ownDescriptions[player]
	return MatchBody.description(if own then own else nil)
end

-- Studio test switch (Workspace attribute LoadTest): stand-ins for Roblox's avatar service being slow or down live.
-- "late:8" = a player's own body takes 8 s more to build; "none:30" = it isn't built for 30 s.
local function loadTest(): number
	if not RunService:IsStudio() then
		return 0
	end
	local raw = workspace:GetAttribute("LoadTest")
	local seconds = string.match(if typeof(raw) == "string" then raw else "", "^%a+:(%d+)$")
	return tonumber(seconds) or 0
end

-- Match bodies, built once and cloned for every spawn (owner 2026-11-28: voids, and being put back at the spawn
-- mid-fight). Roblox's own load call took 2-20 s a round live, and one that finished late swapped the body in the
-- middle of a fight. A clone is instant, can't arrive twice, and is in place and turned the right way before any
-- client sees it. `plain` (nothing of the player's own) is for a player whose own body isn't built yet.
local ownBodies: { [Player]: Model } = {}
local plainBody: Model? = nil

-- The stand-in rig shipped in the place (Server/Bots/FallbackRig, plain blocks, no assets to download): a body for a
-- first spawn when neither the player's own nor the plain one is built yet (Avatar.FIRST_BODY_WAIT).
local STAND_IN = "StandInBody"
local function standInRig(): Model?
	local server = script.Parent.Parent
	local bots = server:FindFirstChild("Bots")
	local rig = bots and bots:FindFirstChild("FallbackRig")
	return if rig and rig:IsA("Model") then rig else nil
end

-- A whole body (every skinned part really loaded), or nil after Avatar.BUILD_TRIES tries. A broken one is never
-- kept: each spawn's clone of it would be re-dressed for seconds (verifyBody).
local function buildBody(desc: HumanoidDescription): Model?
	for attempt = 1, Avatar.BUILD_TRIES do
		local ok, result = pcall(function(): Model
			local api = Players :: any
			if api.CreateHumanoidModelFromDescriptionAsync then
				return api:CreateHumanoidModelFromDescriptionAsync(desc, Enum.HumanoidRigType.R15)
			end
			return api:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if ok and typeof(result) == "Instance" then
			if #MatchBody.missingParts(result) == 0 then
				MatchBody.clearTextures(result)
				return result
			end
			result:Destroy() -- a body-part asset that failed comes back as a default limb
		elseif not ok then
			HealthLog.problem("body build failed", nil, `try {attempt}: {result}`)
		end
		task.wait(attempt)
	end
	return nil
end

-- Tried until it's there: with neither body built, every spawn would wait on Roblox's own load.
local function keepPlainBody()
	local attempt = 0
	while not plainBody do
		plainBody = buildBody(MatchBody.description(nil))
		if not plainBody then
			attempt += 1
			HealthLog.problem("plain body not built", nil, `go {attempt}`)
			task.wait(Avatar.OWN_RETRY[math.min(attempt, #Avatar.OWN_RETRY)])
		end
	end
end

-- A copy of the plain standard body (the same rig and arms every fighter has), or nil while it isn't built.
function CharacterService.plainClone(): Model?
	local body = plainBody
	return if body then body:Clone() else nil
end

-- How many hats and hair pieces `body` is short of its description: some assets didn't come.
local function accessoriesMissing(body: Model, desc: HumanoidDescription): number
	local ok, wanted = pcall(function()
		return #desc:GetAccessories(true)
	end)
	local worn = 0
	for _, child in body:GetChildren() do
		if child:IsA("Accessory") then
			worn += 1
		end
	end
	return if ok then math.max(wanted - worn, 0) else 0
end

-- The player's own body, kept for every spawn. Roblox's avatar service can be slow or fail: until it's whole it is
-- tried again in the background (Avatar.OWN_RETRY), and a better one replaces the kept one for the next spawn. It
-- used to be one go: a slow join meant the plain body, and the spawn's wait for it, for the whole session.
local function keepOwnBody(player: Player)
	local started = os.clock()
	task.wait(loadTest())
	for attempt = 1, #Avatar.OWN_RETRY + 1 do
		local desc = CharacterService.standardDescription(player)
		if player.Parent ~= Players then
			return
		end
		local known = ownDescriptions[player]
		local body = buildBody(desc)
		-- An oversized own head is swapped here, once, not on every clone (MatchBody.dress).
		local swap = if body then MatchBody.standardHead(body, desc) else nil
		if body and swap then
			local plainHeaded = buildBody(swap)
			if plainHeaded then
				body:Destroy()
				body, desc = plainHeaded, swap
			end
		end
		if player.Parent ~= Players then
			if body then
				body:Destroy()
			end
			return
		end
		if body then
			local missing = accessoriesMissing(body, desc)
			local old = ownBodies[player]
			ownBodies[player] = body
			if old then
				old:Destroy()
			end
			-- Standing in the lobby on a stand-in (plain or the shipped rig): their own body now, where they stand.
			local current = player.Character
			local root = current and current:FindFirstChild("HumanoidRootPart")
			local humanoid = current and current:FindFirstChildOfClass("Humanoid")
			local queue = StateValues.get(player, "QueueStatus")
			if
				current
				and current:GetAttribute(STAND_IN) == true
				and root
				and root:IsA("BasePart")
				and humanoid
				and humanoid.Health > 0
				and PlayZone.get(player) == "Lobby"
				and (queue == nil or queue == "idle" or queue == "searching")
			then
				CharacterService.spawnBody(player, root.CFrame, 0)
			end
			HealthLog.stage(
				"own body built",
				player,
				string.format(
					"%.1fs try %d%s%s",
					os.clock() - started,
					attempt,
					if known then "" else ", avatar not fetched",
					if missing > 0 then `, {missing} accessories missing` else ""
				)
			)
			if known and missing == 0 then
				return
			end
		else
			HealthLog.problem("own body not built", player, `try {attempt}`)
		end
		local pause = Avatar.OWN_RETRY[attempt]
		if not pause then
			return
		end
		task.wait(pause)
		if player.Parent ~= Players then
			return
		end
		if not ownDescriptions[player] then
			fetchOwn(player)
		end
	end
end

-- A new body for `player` standing at `at`, at once (nil: none is built yet, after waiting `waitFor` seconds for
-- the player's own). `mark` sets what its client reads on it before anyone sees it.
function CharacterService.spawnBody(
	player: Player,
	at: CFrame,
	waitFor: number,
	mark: ((body: Model) -> ())?,
	still: (() -> boolean)? -- asked after the wait: false makes no body (they left, or another spawn took over)
): Model?
	local deadline = os.clock() + waitFor
	while not ownBodies[player] and os.clock() < deadline and player.Parent == Players do
		task.wait()
	end
	if still and not still() then
		return nil
	end
	local source = ownBodies[player] or plainBody or standInRig()
	if not source or player.Parent ~= Players then
		return nil
	end
	local body = source:Clone()
	body:SetAttribute(STAND_IN, if ownBodies[player] then nil else true)
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local root = body:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and root:IsA("BasePart")) then
		body:Destroy()
		return nil
	end
	body.Name = player.Name
	-- Always on its own player's screen, whatever is still streaming in; whole or not at all on everyone else's.
	body.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	body:AddPersistentPlayer(player)
	humanoid.DisplayName = player.DisplayName
	spawnedStandard[body] = true
	body:PivotTo(at)
	if mark then
		mark(body)
	end
	local old = player.Character
	player.Character = body
	body.Parent = workspace
	if old and old ~= body then
		old:Destroy()
	end
	return body
end

-- Spawns `player` already wearing the standard body (no flash of their own
-- avatar). Errors like LoadCharacterAsync does, for the caller's retry loop.
function CharacterService.loadCharacter(player: Player, fallback: boolean?)
	local waitDeadline = os.clock() + 8
	while loadBusy(player) and player.Parent == Players and os.clock() < waitDeadline do
		task.wait(0.1)
	end
	if player.Parent ~= Players then
		return nil
	end
	if loadBusy(player) then
		error("LoadCharacter already in progress")
	end
	local stale = loadingPlayers[player]
	if stale then
		-- the earlier load hung: take over (its late return won't clear this one: tokens)
		HealthLog.problem(
			"character load hung",
			player,
			if stale.added
				then "body in, call never returned; taking over"
				else "no body; taking over"
		)
	end
	loadToken += 1
	local mine = loadToken
	loadingPlayers[player] = { token = mine, at = os.clock() }
	local function done()
		local busy = loadingPlayers[player]
		if busy and busy.token == mine then
			loadingPlayers[player] = nil
		end
	end
	local desc = CharacterService.standardDescription(player)
	if player.Parent ~= Players then
		done()
		return nil
	end
	local api = player :: any
	local loaded: Model? = nil
	local connection = player.CharacterAdded:Connect(function(character)
		spawnedStandard[character] = true
		loaded = character
		local busy = loadingPlayers[player]
		if busy and busy.token == mine then
			busy.added = os.clock()
		end
	end)
	local ok, err = pcall(function()
		if api.LoadCharacterWithHumanoidDescriptionAsync then
			api:LoadCharacterWithHumanoidDescriptionAsync(desc)
		else
			api:LoadCharacterWithHumanoidDescription(desc)
		end
	end)
	connection:Disconnect()
	if not ok and fallback == true and player.Parent == Players then
		loaded = nil
		local fallbackConn = player.CharacterAdded:Connect(function(character)
			loaded = character
		end)
		local fbOk, fbErr = pcall(function()
			if api.LoadCharacterAsync then
				api:LoadCharacterAsync()
			else
				player:LoadCharacter()
			end
		end)
		fallbackConn:Disconnect()
		if fbOk and (loaded or player.Character) then
			done()
			return loaded or player.Character
		end
		err = fbErr or err
	end
	done()
	if not ok then
		error(err)
	end
	return loaded
end

-- Gives a character that spawned some other way (test mode, the range,
-- dev tools) the standard body. Yields.
local function applyStandard(player: Player, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local desc = CharacterService.standardDescription(player)
	if not character.Parent then
		return
	end
	local ok, err = pcall(function()
		local api = humanoid :: any
		if api.ApplyDescriptionAsync then
			api:ApplyDescriptionAsync(desc)
		else
			api:ApplyDescription(desc)
		end
	end)
	if not ok then
		warn("[CharacterService] couldn't apply the match body:", err)
	end
end

-- Every skinned-body part really loaded? A part asset that fails comes back as a default limb with no error
-- (MatchBody.missingParts): apply the body again a couple of times. Yields only when something is missing.
local function verifyBody(player: Player, character: Model)
	if not MatchBody.usesSkinnedBody() then
		return
	end
	local missing = MatchBody.missingParts(character)
	if #missing == 0 then
		HealthLog.stage("character", player, "body ok")
		return
	end
	for attempt, wait in Avatar.BODY_RETRY do
		HealthLog.problem(
			"body parts missing",
			player,
			`{table.concat(missing, ",")}, retry {attempt}`
		)
		task.wait(wait)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if
			not character.Parent
			or player.Character ~= character
			or not humanoid
			or humanoid.Health <= 0
		then
			return
		end
		applyStandard(player, character)
		-- Dressed already (MatchBody.dress runs once per model, marked BodyS15): the re-apply brings back the
		-- player's own head, so the oversized-head swap and head hitbox run again.
		character:SetAttribute("BodyS15", nil)
		MatchBody.dress(character)
		-- The body is already hittable (prepare ran first); a rebuilt root would leave the rewind on the old one.
		if HitboxHistory.isTracked(character) then
			HitboxHistory.track(character)
		end
		missing = MatchBody.missingParts(character)
		if #missing == 0 then
			HealthLog.stage("character", player, `body ok after retry {attempt}`)
			return
		end
	end
	HealthLog.problem("body parts failed", player, table.concat(missing, ","))
end

-- An accessory on a combatant: the rule in Config/Avatar decides whether it
-- stays (size, type, no layered clothing) and strips its effects
-- (MatchBody.filterAccessory); one that stays is never part of a hit.
local function ignoreAccessory(accessory: Instance)
	if accessory:IsA("Accessory") and MatchBody.filterAccessory(accessory) then
		for _, d in accessory:GetDescendants() do
			if d:IsA("BasePart") then
				d.CanCollide = false
				d.CanQuery = false
				d.CanTouch = false
			end
		end
	end
end

-- Registers the Bodies group once (idempotent): no collision with itself,
-- collision with Default kept so walls, floors and raycasts still work. Also the
-- MapBlockers group: invisible map blockers that stop bodies but not shots.
local function registerCollision()
	local ok, err = pcall(function()
		if not PhysicsService:IsCollisionGroupRegistered(Collision.BODIES) then
			PhysicsService:RegisterCollisionGroup(Collision.BODIES)
		end
		PhysicsService:CollisionGroupSetCollidable(Collision.BODIES, Collision.BODIES, false)
		PhysicsService:CollisionGroupSetCollidable(Collision.BODIES, Collision.DEFAULT, true)
		if not PhysicsService:IsCollisionGroupRegistered(Collision.MAP_BLOCKERS) then
			PhysicsService:RegisterCollisionGroup(Collision.MAP_BLOCKERS)
		end
		PhysicsService:CollisionGroupSetCollidable(Collision.MAP_BLOCKERS, Collision.DEFAULT, false)
		PhysicsService:CollisionGroupSetCollidable(
			Collision.MAP_BLOCKERS,
			Collision.MAP_BLOCKERS,
			false
		)
		PhysicsService:CollisionGroupSetCollidable(Collision.MAP_BLOCKERS, Collision.BODIES, true)
	end)
	if not ok then
		warn("[CharacterService] couldn't set up the Bodies collision group:", err)
	end
end

local function setBodyGroup(part: Instance)
	if part:IsA("BasePart") and part.CollisionGroup ~= Collision.BODIES then
		part.CollisionGroup = Collision.BODIES
	end
end

-- Characters already tracked, and their connections (dropped with the model).
local bodyTracked: { [Model]: RBXScriptConnection } = {}

-- Puts a combatant in the Bodies group: every part now and every part added
-- later (accessories, a rebuilt body, held props, respawned limbs).
-- Idempotent; the connection goes when the model leaves the world.
local function trackBody(model: Model)
	if bodyTracked[model] then
		return
	end
	for _, d in model:GetDescendants() do
		setBodyGroup(d)
	end
	local added = model.DescendantAdded:Connect(setBodyGroup)
	bodyTracked[model] = added
	local ancestry: RBXScriptConnection? = nil
	ancestry = model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			added:Disconnect()
			bodyTracked[model] = nil
			if ancestry then
				ancestry:Disconnect()
			end
		end
	end)
end
CharacterService.trackBody = trackBody

-- Shared setup for anything that can be shot.
function CharacterService.prepare(model: Model)
	SimulationFields.prepare(model)
	trackBody(model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	HealthService.prepare(humanoid)
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Movement.JUMP_HEIGHT

	-- No natural regen (Gunplay.md §3): heals only come from Mods.
	local regen = model:FindFirstChild("Health")
	if regen and regen:IsA("Script") then
		regen:Destroy()
	end

	for _, child in model:GetChildren() do
		ignoreAccessory(child)
	end
	model.ChildAdded:Connect(function(child)
		-- Deferred: an instance can't be removed while it is still being added.
		task.defer(function()
			if child.Parent == model then
				ignoreAccessory(child)
			end
		end)
	end)

	-- Lost its root (the engine deleted it in the void, or a script did):
	-- down it, since a Humanoid doesn't die on its own any more.
	local root = model:FindFirstChild("HumanoidRootPart")
	if root then
		root.AncestryChanged:Connect(function()
			if not root:IsDescendantOf(model) and model.Parent and Health.isAlive(humanoid) then
				HealthService.down(humanoid)
			end
		end)
	end

	HitboxHistory.track(model)
	model.Destroying:Connect(function()
		HitboxHistory.untrack(model)
	end)
end

-- Roblox's Animate plays our idle / jump / fall, and an empty walk / run (the
-- direction-blended run set in Simulation/Poses carries the legs). Animate
-- reloads a set when one of its Animation ids changes.
function CharacterService.useOurAnimations(character: Model)
	local animate = character:FindFirstChild("Animate")
	if not animate then
		return
	end
	for name, animationId in Animations.ANIMATE do
		local holder = animate:FindFirstChild(name)
		if holder then
			for _, a in holder:GetChildren() do
				if a:IsA("Animation") and a.AnimationId ~= animationId then
					a.AnimationId = animationId
				end
			end
		end
	end
end

local function onCharacter(character: Model)
	-- Everyone wears the match body, lobby players too (owner 2026-11-21: the
	-- lobby runs and slides like a match); only armed players get guns
	-- (WeaponService, PlayZone).
	-- Non-solid to other bodies from the first frame (prepare runs later).
	trackBody(character)
	-- No name or health tags over players (owner, 2026-11-08); bots and
	-- dummies already hide theirs.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
		or character:WaitForChild("Humanoid", 5)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	-- The Health script and accessories arrive with the character; wait a frame.
	task.defer(function()
		if character.Parent then
			character:WaitForChild("HumanoidRootPart", 5)
			-- The standard body first: applying a description rebuilds the
			-- body parts, so it has to come before hitbox history and health.
			local player = Players:GetPlayerFromCharacter(character)
			if player and not spawnedStandard[character] then
				applyStandard(player, character)
				if not character.Parent then
					return
				end
			end
			MatchBody.dress(character)
			CharacterService.prepare(character)
			-- The body check runs beside the rest, after prepare: a missing part's re-apply waits up to ~4 s
			-- (Config/Avatar BODY_RETRY), and the fighter used to be unhittable for all of it (code audit 2026-11-27).
			-- A re-apply is safe here: the head hitbox, smoothing and collision group follow rebuilt parts.
			if player then
				task.spawn(verifyBody, player, character)
			end
			character:WaitForChild("Animate", 5)
			CharacterService.useOurAnimations(character)
		end
	end)
end

local function onPlayer(player: Player)
	HealthLog.joined(player)
	task.spawn(fetchOwn, player)
	task.spawn(keepOwnBody, player)
	local function spawned(character: Model)
		character:SetAttribute("SpawnZone", PlayZone.get(player))
		onCharacter(character)
	end
	player.CharacterAdded:Connect(spawned)
	if player.Character then
		spawned(player.Character)
	end
end

function CharacterService.init()
	Players.RespawnTime = Combat.RESPAWN_TIME
	registerCollision()
	-- Skinned limb meshes live in Workspace.GGBodyLimbs, outside the character.
	local function onLimb(limb: Instance)
		setBodyGroup(limb)
	end
	for _, limb in CollectionService:GetTagged(Avatar.LIMB_TAG) do
		onLimb(limb)
	end
	CollectionService:GetInstanceAddedSignal(Avatar.LIMB_TAG):Connect(onLimb)
	-- The body blocks' meshes, ahead of the first spawn.
	task.spawn(MatchBody.preload)
	HealthService.onDowned(function(humanoid)
		local character = humanoid.Parent
		local player = character and Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		if ServerRole.isLobby() then
			-- The lobby and the range bring a downed player straight back (a
			-- fall into the void); a pad duel respawns its own at each round.
			if PlayZone.get(player) == "Match" then
				return
			end
			task.delay(Combat.RESPAWN_TIME, function()
				if player.Parent == Players and player.Character == character then
					CharacterService.spawn(player)
				end
			end)
			return
		end
		if not Players.CharacterAutoLoads then
			return -- a match respawns everyone at the next round
		end
		task.delay(Combat.RESPAWN_TIME, function()
			if player.Parent == Players and player.Character == character then
				player:LoadCharacter()
			end
		end)
	end)
end

local function abortedLobbySpawn(player: Player): boolean
	return player.Parent ~= Players or PlayZone.get(player) == "Match"
end

-- Spawns `player` in the match body, retrying a failed load a few times
-- (lobby servers: everyone, on join and whenever they come back to the lobby).
function CharacterService.spawn(player: Player)
	if abortedLobbySpawn(player) then
		return
	end
	-- The lobby's own spawn first (LobbySpawnService sets this when its spawn
	-- is up), so nobody lands in an older lobby kept in the place.
	local started = os.clock()
	while
		ServerRole.isLobby()
		and ReplicatedStorage:GetAttribute("LobbySpawnReady") ~= true
		and not abortedLobbySpawn(player)
		and os.clock() - started < 5
	do
		task.wait(0.1)
	end
	-- With CharacterAutoLoads off a player whose every try fails never gets a character (a join that "doesn't
	-- load"), so the tries back off and the last failure is logged.
	-- Back from a match, or a respawn: their own body, else the plain one at once (a first join, with no body yet,
	-- loads one). Roblox's own load took 2-20 s here live, behind the going-home cover.
	local lobby = workspace:FindFirstChild("LobbyV5")
	local pad = lobby and lobby:FindFirstChild("LobbyV5Spawn")
	if ServerRole.isLobby() and pad and pad:IsA("BasePart") and not ownBodies[player] then
		-- A first join: a moment for their own body, then whatever is built (never Roblox's own load, which took up
		-- to 59 s live with a heavy avatar).
		local waitUntil = os.clock() + Avatar.FIRST_BODY_WAIT
		while not ownBodies[player] and os.clock() < waitUntil and not abortedLobbySpawn(player) do
			task.wait(0.1)
		end
	end
	if ServerRole.isLobby() and pad and pad:IsA("BasePart") and not abortedLobbySpawn(player) then
		local spread = Avatar.LOBBY_SPREAD
		local offset = Vector3.new(
			(math.random() * 2 - 1) * pad.Size.X * spread,
			pad.Size.Y / 2 + 3,
			(math.random() * 2 - 1) * pad.Size.Z * spread
		)
		if CharacterService.spawnBody(player, pad.CFrame + offset, 0) then
			return
		end
	end
	for attempt, wait in Avatar.SPAWN_RETRY do
		if abortedLobbySpawn(player) then
			return
		end
		local ok, err =
			pcall(CharacterService.loadCharacter, player, attempt == #Avatar.SPAWN_RETRY)
		if ok then
			return
		end
		HealthLog.problem("spawn failed", player, `try {attempt}: {err}`)
		task.wait(wait)
	end
	if not abortedLobbySpawn(player) then
		HealthLog.problem("spawn gave up", player, `{#Avatar.SPAWN_RETRY} tries`)
	end
end

-- A join: the save first (at most FIRST_SPAWN_WAIT), because a brand-new one goes straight into the practice lane, which
-- makes its own body (Services/FirstSessionService). Both loading at once made every new player's fighter twice, and
-- streamed them the whole lobby first (live 2026-11-30, 614 of 625).
local FIRST_SPAWN_WAIT = 2.5
local function firstSpawn(player: Player)
	local by = os.clock() + FIRST_SPAWN_WAIT
	while
		StateValues.get(player, "DataReady") ~= true
		and os.clock() < by
		and not abortedLobbySpawn(player)
	do
		task.wait()
	end
	task.wait() -- the lane's start, on the same signal
	CharacterService.spawn(player)
end

function CharacterService.start()
	task.spawn(keepPlainBody)
	-- A lobby server spawns everyone itself, already in the match body (no
	-- flash of their own avatar first); a match server's MatchService does.
	local lobby = ServerRole.isLobby()
	local hosted = ServerRole.isHosted()
	if lobby then
		Players.CharacterAutoLoads = false
	end
	local function joined(player: Player)
		onPlayer(player)
		-- A character here already was auto-loaded before CharacterAutoLoads went off: spawned with no
		-- SpawnLocation in the world, so it's nowhere. It gets a real spawn like everyone else.
		if lobby then
			local early = player.Character
			if hosted then
				task.delay(0.25, function()
					if not abortedLobbySpawn(player) and player.Character == early then
						CharacterService.spawn(player)
					end
				end)
			else
				task.spawn(firstSpawn, player)
			end
		end
	end
	Players.PlayerAdded:Connect(joined)
	Players.PlayerRemoving:Connect(function(player)
		ownDescriptions[player] = nil
		loadingPlayers[player] = nil
		local body = ownBodies[player]
		ownBodies[player] = nil
		if body then
			body:Destroy()
		end
	end)
	for _, player in Players:GetPlayers() do
		joined(player)
	end
end

return CharacterService
