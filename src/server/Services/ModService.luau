--!strict
-- Server-authoritative Mods (vault/04 Tech/Mod System.md). Owns every
-- player's 3 slots ({ id, level }), charges and cooldowns (server clock;
-- per-round charges come back only through refillCharges, Mods/Charges),
-- the held slot, and every requested Mod's validation and effect. Predicted
-- Mods (Dash) run in shared/Simulation/Abilities instead; this service only
-- hands them their slot.
--
-- Replicated as player attributes (the HUD and the simulation read them):
--   Mod<n>Id, Mod<n>Level          the loadout (nil = empty slot)
-- Owner-only (attributes on PlayerGui.ModState, which replicates to its owner
-- alone, so enemies can't read your cooldowns):
--   Mod<n>Charges, Mod<n>RechargeAt server Mods only (workspace:GetServerTimeNow())
--   Mod<n>ActiveUntil              server time a slot's effect runs until (HUD bar)
-- (Predicted Mods keep theirs on the character, which Server Authority
-- replicates to everyone: that can't be hidden.)
--   ModHeld                        0, or the slot the server has as held
--   ModUnlimitedCharges            test mode: casting spends nothing (dev panel;
--                                  on by default in Studio, Config/Dev, and in
--                                  test mode, Config/TestRange)
--   ModResetSerial                 bumped by refillCharges (the simulation
--                                  refills predicted Mods when it changes)
--   Mod<n>Serial                   bumped by setSlot (the simulation refills
--                                  that predicted slot)
--   Mod<n>Carry, Mod<n>CarryAt     predicted Mods: charges and next recharge
--                                  (simulation time()) the last life ended
--                                  with, so a respawn doesn't refill them
--   TeamId                         team until MatchService exists (Mods/Teams)
--
-- Request ladder (roblox-security): rate limit → types (finite, ranges,
-- enums) → active server, alive, owns a built server Mod in that slot, held
-- when it's a held Mod → camera origin near the server head, aim roughly
-- where the character faces → has a charge → the Mod's own validate (range,
-- line of sight, target) → spend → apply → ModFx. A refused request costs
-- nothing and tells only the caster ("Denied").

local Context = require(script.Parent.Parent.Context) -- this match (MatchKit/Context)
local Globals =
	game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Players = Context.players
-- The real service, for "is this player still in the server" (Players above is this match's stand-in, MatchKit/Context).
local PlayersService = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Authority = require(Shared.Authority)
local Charges = require(Shared.Mods.Charges)
local Combat = require(Shared.Config.Combat)
local Config = require(Shared.Config.Mods)
local Dev = require(Shared.Config.Dev)
local MatchState = require(script.Parent.Parent.MatchState)
local Mods = require(Shared.Mods)
local ModTypes = require(Shared.Mods.Types)
local Net = Context.net
local RateLimit = require(Shared.Util.RateLimit)
local HealOrb = require(Shared.Mods.HealOrb)
local SelfBuff = require(Shared.Mods.Blocks.SelfBuff)
local SmokeBlock = require(Shared.Mods.Blocks.Smoke)
local Status = require(Shared.Mods.Status)
local StatusEffects = require(Shared.Config.StatusEffects)
local Target = require(Shared.Mods.Blocks.Target)
local Teams = require(Shared.Mods.Teams)
local TestMode = require(Shared.TestMode)
local TestRange = require(Shared.Config.TestRange)
local Validate = require(Shared.Util.Validate)

local ModEntities = require(Globals.ModEntities)
local ModRecall = require(script.Parent.ModRecall)
local ModSim = require(script.Parent.ModSim)
local HeldItem = require(Globals.Weapon.HeldItem)
local Motion = require(Globals.Weapon.Motion)
local ModWalls = require(script.Parent.ModWalls)
local StatusService = require(Globals.StatusService)
local WeaponService = require(Globals.WeaponService)
local Health = require(ReplicatedStorage.Shared.Health)

type SlotState = { id: string?, level: string, charges: number, rechargeAt: number }
type PlayerState = {
	slots: { SlotState },
	held: number,
	heldAt: number,
	holdToken: number,
	lastAppliedAt: number,
}
type Heal = { target: Model, from: Player, id: string, effect: SelfBuff.Timed }

local MODES: { [string]: boolean } = { Primary = true, Alt = true }
-- The third-person clip a use of each held kind plays (Simulation/Poses).
local USE_KINDS: { [string]: string } = {
	HeldThrow = "Throw",
	HeldPlace = "Place",
	HeldTarget = "Heal",
	HeldSteer = "Cast",
	HeldCharge = "Heal", -- the launcher's shove forward
}

local ModService = {}

-- Told about every power use the server accepted (MatchService hands these to StatsService for the task Path).
local useListeners: { (player: Player, powerId: string) -> () } = {}
function ModService.onUsed(fn: (player: Player, powerId: string) -> ())
	table.insert(useListeners, fn)
end

local function notifyUsed(player: Player, modId: string)
	for _, fn in useListeners do
		local ok, err = pcall(fn, player, modId)
		if not ok then
			warn("[ModService] use listener failed:", err)
		end
	end
end

local states: { [Player]: PlayerState } = {}
local heals: { Heal } = {}
local refillListeners: { (player: Player) -> () } = {}
local limiter = RateLimit.new(Config.RATE)

local function serverNow(): number
	return workspace:GetServerTimeNow()
end

-- Mods work only where there's something to test them in: Studio and test
-- mode for now (rounds will add "in a round").
-- Behind the barrier and between rounds, no Mods (MatchService).
local function active(player: Player): boolean
	return StateValues.get(player, MatchState.COMBAT_LOCKED) ~= true
end

-- Frozen (a stun): no abilities.
local function stunned(player: Player): boolean
	return Status.stunned(player.Character, workspace:GetServerTimeNow())
end

local function liveHumanoid(model: Model?): Humanoid?
	local h = model and model:FindFirstChildOfClass("Humanoid")
	if h and Health.isAlive(h) then
		return h
	end
	return nil
end

local function prefix(slot: number): string
	return "Mod" .. slot
end

local function unlimited(player: Player): boolean
	return StateValues.get(player, "ModUnlimitedCharges") == true
end

local function newState(): PlayerState
	local slots = {}
	for i = 1, Config.SLOTS do
		slots[i] = { id = nil, level = "L1", charges = 0, rechargeAt = 0 }
	end
	return { slots = slots, held = 0, heldAt = 0, holdToken = 0, lastAppliedAt = 0 }
end

local function settle(s: SlotState, stats: ModTypes.Stats, now: number)
	s.charges, s.rechargeAt =
		Charges.settle(s.charges, s.rechargeAt, stats.charges, stats.cooldown, now)
end

-- The owner-only holder (a disabled ScreenGui in the player's PlayerGui).
local function privateState(player: Player): Instance?
	local gui = player:FindFirstChildOfClass("PlayerGui")
	if not gui then
		return nil
	end
	local existing = gui:FindFirstChild("ModState")
	if existing then
		return existing
	end
	local holder = Instance.new("ScreenGui")
	holder.Name = "ModState"
	holder.Enabled = false
	holder.ResetOnSpawn = false
	holder.Parent = gui
	return holder
end

local function publishSlot(player: Player, slot: number, s: SlotState)
	local p = prefix(slot)
	local def = s.id and Mods.def(s.id)
	StateValues.set(player, p .. "Id", s.id)
	StateValues.set(player, p .. "Level", if s.id then s.level else nil)
	local serverOwned = def ~= nil and def.authority == "Server"
	local private = privateState(player)
	if private then
		StateValues.set(private, p .. "Charges", if serverOwned then s.charges else nil)
		StateValues.set(private, p .. "RechargeAt", if serverOwned then s.rechargeAt else nil)
	end
end

-- What others see in your hand while a Mod is held: its finished model
-- (handheld / thrown Mods; clients tint its energy per viewer), with your
-- third-person gun hidden. nil puts the gun back.
local function showHeldItem(player: Player, id: string?)
	local character = player.Character
	if not character then
		return
	end
	-- The item in the hand, the gun away (shared with bots: Weapon/HeldItem).
	WeaponService.setWorldWeaponHidden(player, HeldItem.show(character, id))
end

-- Ends the hold. `busyFor`: the gun stays down this much longer (the throw /
-- heal animation the client plays after a use). `keepItemFor`: keep the held
-- third-person prop visible briefly during a throw/cast windup (even quick-cast).
local function release(player: Player, busyFor: number?, keepItemFor: number?)
	local state = states[player]
	if state then
		state.holdToken += 1
		state.held = 0
	end
	WeaponService.setHolstered(player, false, busyFor)
	StateValues.set(player, "ModHeld", 0)
	if keepItemFor and keepItemFor > 0 and state then
		local token = state.holdToken
		task.delay(keepItemFor, function()
			if states[player] == state and state.holdToken == token and state.held == 0 then
				showHeldItem(player, nil)
			end
		end)
	else
		showHeldItem(player, nil)
	end
end

local function deny(player: Player, slot: number, reason: string)
	if RunService:IsStudio() then
		StateValues.set(player, "ModReject", reason)
	end
	Net.event("ModFx"):FireClient(player, "Denied", { slot = slot, reason = reason })
end

local warnedFallback = false

local function angleBetween(a: Vector3, b: Vector3): number
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

-- The claimed aim against what the server knows: the camera the client
-- replicates (Player:GetCameraState, Server Authority), else the character's
-- facing (first person turns the character with the camera's yaw).
-- The server's copy of the player's camera look (nil if unavailable).
local function cameraLook(player: Player): Vector3?
	local ok, state = pcall(function()
		return (player :: any):GetCameraState()
	end)
	local cf = if ok and typeof(state) == "table" then state.CFrame else nil
	return if typeof(cf) == "CFrame" then cf.LookVector else nil
end

local function aimPlausible(player: Player, root: BasePart, direction: Vector3): boolean
	-- Server Authority off (Config/Combat, owner 2026-11-11): there is no
	-- camera to compare with, and the facing check refused real throws.
	if not Authority.server() then
		return true
	end
	local look = cameraLook(player)
	if look then
		return angleBetween(direction, look) <= Config.AIM_TOLERANCE
	end
	if not warnedFallback then
		warnedFallback = true
		warn("[ModService] Player:GetCameraState unavailable: checking aim against facing only")
	end
	local flatAim = direction * Vector3.new(1, 0, 1)
	local flatLook = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	if flatAim.Magnitude < 0.2 or flatLook.Magnitude < 0.2 then
		return true -- looking straight up or down: yaw says nothing
	end
	return angleBetween(flatAim, flatLook) <= Config.AIM_YAW_TOLERANCE
end

-- World-only raycast params: bodies, dummies and effects don't block a Mod's
-- line of sight or a projectile's path. Mod objects do (a Firewall stops a
-- grenade and its blast).
local function worldParams(): RaycastParams
	local exclude: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	for _, name in { "Dummies", "Effects" } do
		local f = workspace:FindFirstChild(name)
		if f then
			table.insert(exclude, f)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = exclude
	return params
end

-- The next life starts full (setSlot, refillCharges).
local function clearCarry(player: Player, slot: number)
	StateValues.set(player, prefix(slot) .. "Carry", nil)
	StateValues.set(player, prefix(slot) .. "CarryAt", nil)
end

-- Loadout API (draft later; the dev panel now) ------------------------------------

-- Puts Mod `id` at `level` in `slot` (nil id empties it), full charges.
-- Returns false for an unknown or unbuilt Mod.
function ModService.setSlot(player: Player, slot: number, id: string?, level: string): boolean
	local state = states[player]
	if not state or slot < 1 or slot > Config.SLOTS then
		return false
	end
	local stats = id and Mods.stats(id, level)
	if id and (not stats or not Mods.isBuilt(id)) then
		return false
	end
	if state.held == slot then
		ModWalls.stop(player)
		release(player)
	end
	local s = state.slots[slot]
	if s.id == "Recall" then
		ModRecall.cancel(player) -- no teleport finishing for a Mod that's gone
	end
	s.id = id
	s.level = level
	s.charges = if stats then stats.charges else 0
	s.rechargeAt = serverNow()
	clearCarry(player, slot)
	local serial = StateValues.get(player, prefix(slot) .. "Serial")
	StateValues.set(
		player,
		prefix(slot) .. "Serial",
		(if typeof(serial) == "number" then serial else 0) + 1
	)
	publishSlot(player, slot, s)
	local private = privateState(player)
	if private then
		StateValues.set(private, prefix(slot) .. "ActiveUntil", nil)
	end
	return true
end

function ModService.setLoadout(player: Player, loadout: { ModTypes.SlotLoadout })
	for slot = 1, Config.SLOTS do
		local entry = loadout[slot]
		ModService.setSlot(player, slot, entry and entry.id, if entry then entry.level else "L1")
	end
end

-- Charges ------------------------------------------------------------------------------

-- Every charge back, server and simulation Mods alike. RoundService calls this
-- at the start of each round; the dev panel's "Refill charges" too.
function ModService.refillCharges(player: Player)
	local state = states[player]
	if not state then
		return
	end
	local now = serverNow()
	for slot, s in state.slots do
		clearCarry(player, slot)
		local stats = s.id and Mods.stats(s.id, s.level)
		if stats then
			s.charges = stats.charges
			s.rechargeAt = now
			publishSlot(player, slot, s)
		end
	end
	local serial = StateValues.get(player, "ModResetSerial")
	StateValues.set(
		player,
		"ModResetSerial",
		(if typeof(serial) == "number" then serial else 0) + 1
	)
	for _, fn in refillListeners do
		task.spawn(fn, player)
	end
end

-- One charge of a slot back, nothing else touched (the arena: for kills). A predicted power's charges are the
-- simulation's: it and ModSim's count both add what the slot's Grant number went up by.
function ModService.giveCharge(player: Player, slot: number)
	local state = states[player]
	local s = state and state.slots[slot]
	local stats = s and s.id and Mods.stats(s.id, s.level)
	if not s or not stats or not s.id then
		return
	end
	local def = Mods.def(s.id)
	if def and def.authority == "Simulation" then
		local grant = StateValues.get(player, prefix(slot) .. "Grant")
		StateValues.set(
			player,
			prefix(slot) .. "Grant",
			(if typeof(grant) == "number" then grant else 0) + 1
		)
		return
	end
	s.charges = math.min(s.charges + 1, stats.charges)
	publishSlot(player, slot, s)
end

-- The slot and level `player` has Mod `id` in (nil: not slotted).
-- What a spectator's Mod row shows for `player` (SpectateService sends it to
-- their spectators only: charges stay hidden from everyone else): per slot
-- its id, level, charges and when the next charge is back (server time; nil
-- for predicted Mods, whose server count is ModSim's).
export type SlotSnapshot = { id: string?, level: string, charges: number, rechargeAt: number? }
function ModService.snapshot(player: Player): { SlotSnapshot }
	local out: { SlotSnapshot } = {}
	local state = states[player]
	if not state then
		return out
	end
	for slot, s in state.slots do
		local def = s.id and Mods.def(s.id)
		local charges: number, rechargeAt: number? = s.charges, s.rechargeAt
		if def and def.authority == "Simulation" and s.id then
			charges = ModSim.left(player, slot, s.id .. ":" .. s.level) or s.charges
			rechargeAt = nil
		end
		out[slot] = { id = s.id, level = s.level, charges = charges, rechargeAt = rechargeAt }
	end
	return out
end

function ModService.slotOf(player: Player, id: string): (number?, string?)
	local state = states[player]
	if not state then
		return nil, nil
	end
	for slot, s in state.slots do
		if s.id == id then
			return slot, s.level
		end
	end
	return nil, nil
end

-- The round is over: everything the player's Mods left running stops, fires and
-- walls and timers alike, so nothing reaches into the next round. (Inside a
-- round they outlive the caster's death.)
function ModService.clearRound(player: Player)
	ModWalls.clear(player)
	ModRecall.cancel(player)
	ModEntities.clear(player, true)
	SmokeBlock.clear(player)
	HealOrb.clearBarriersFrom(player)
	-- heals over time this player started (a Heal Zone's ticks) end with the round
	for i = #heals, 1, -1 do
		if heals[i].from == player then
			StatusService.healingEnded(heals[i].target, heals[i].id)
			table.remove(heals, i)
		end
	end
end

-- Test mode: casting spends nothing (charges stay where they are).
function ModService.setUnlimitedCharges(player: Player, on: boolean)
	StateValues.set(player, "ModUnlimitedCharges", on)
end

-- A life ends: remember the predicted Mods' charges (the simulation keeps them
-- on the character, which goes) for the next life. Only when the old life
-- applied the latest refill and setSlot and still held the current loadout;
-- otherwise refillCharges / setSlot already cleared the carry, and the next
-- life starts full.
local function carryCharges(player: Player, character: Model)
	local state = states[player]
	if state and not Authority.server() then
		-- The client simulates: the character's charge attributes never reach
		-- the server. Carry the server's own count (Services/ModSim), so the
		-- next life's simulation starts with what the server will accept. (A
		-- per-round charge only: a recharge time would be on the wrong clock.)
		for slot, s in state.slots do
			local id = s.id
			local def = id and Mods.def(id)
			if id and def and def.authority == "Simulation" then
				local left = ModSim.left(player, slot, id .. ":" .. s.level)
				if left ~= nil then
					StateValues.set(player, prefix(slot) .. "Carry", left)
					StateValues.set(player, prefix(slot) .. "CarryAt", nil)
				end
			end
		end
		return
	end
	local serial = StateValues.get(player, "ModResetSerial")
	local seen = StateValues.get(character, "ModResetSeen")
	if not state or seen ~= (if typeof(serial) == "number" then serial else 0) then
		return
	end
	for slot, s in state.slots do
		local id = s.id
		local def = id and Mods.def(id)
		if not id or not def or def.authority ~= "Simulation" then
			continue
		end
		local p = prefix(slot)
		local charges = StateValues.get(character, p .. "Charges")
		local rechargeAt = StateValues.get(character, p .. "RechargeAt")
		local slotSerial = StateValues.get(player, p .. "Serial")
		if
			StateValues.get(character, p .. "Key") == id .. ":" .. s.level
			and StateValues.get(character, p .. "SerialSeen") == (if typeof(slotSerial)
					== "number"
				then slotSerial
				else 0)
			and typeof(charges) == "number"
		then
			StateValues.set(player, p .. "Carry", charges)
			StateValues.set(
				player,
				p .. "CarryAt",
				if typeof(rechargeAt) == "number" then rechargeAt else nil
			)
		end
	end
end

-- Remote handlers --------------------------------------------------------------------

local function onHold(player: Player, slotArg: unknown)
	if not limiter:allow(player, "ModHold") then
		return
	end
	local slot = Validate.integer(slotArg, 0, Config.SLOTS)
	local state = states[player]
	if slot == nil or not state then
		return
	end
	if slot == 0 then
		-- A wall still building ends where it is: the gun only comes back
		-- once nothing is being built.
		ModWalls.stop(player)
		release(player)
		return
	end
	if ModWalls.isBuilding(player) then
		return -- no other Mod while a wall builds
	end
	if ModRecall.isWinding(player) then
		deny(player, slot, "teleporting") -- the client puts its gun back up
		return
	end
	if not active(player) or not liveHumanoid(player.Character) then
		return
	end
	if stunned(player) then
		deny(player, slot, "frozen")
		return
	end
	if state.held == slot then
		return -- already held (a repeat would re-clone the held model)
	end
	local s = state.slots[slot]
	local def = s.id and Mods.def(s.id)
	local stats = s.id and Mods.stats(s.id, s.level)
	if not def or not stats or def.activation == "Instant" then
		return
	end
	if s.id == "Recall" and ModRecall.anchor(player) then
		deny(player, slot, "Anchor already planted")
		return
	end
	settle(s, stats, serverNow())
	if s.charges < 1 and not unlimited(player) then
		deny(player, slot, "not ready")
		release(player)
		return
	end
	state.holdToken += 1
	state.held = slot
	state.heldAt = os.clock()
	WeaponService.setHolstered(player, true)
	StateValues.set(player, "ModHeld", slot)
	showHeldItem(player, s.id)
end

local function use(
	player: Player,
	slotArg: unknown,
	modeArg: unknown,
	originArg: unknown,
	directionArg: unknown,
	targetArg: unknown,
	chargeArg: unknown,
	bouncesArg: unknown
)
	local slot = Validate.integer(slotArg, 1, Config.SLOTS)
	local mode = Validate.enum(modeArg, MODES)
	local origin = Validate.vector(originArg)
	local direction = Validate.unit(directionArg)
	if not slot or not mode or not origin or not direction then
		return
	end
	local target: Model? = nil
	if targetArg ~= nil then
		local inst = Validate.instance(targetArg, "Model")
		if not inst then
			deny(player, slot, "bad target")
			return
		end
		target = inst :: Model
	end
	local state = states[player]
	if not state then
		return
	end
	local s = state.slots[slot]
	local id = s.id
	local def = id and Mods.def(id)
	local module = id and Mods.module(id)
	local stats = id and Mods.stats(id, s.level)
	if not id or not def or not module or not stats then
		deny(player, slot, "no Mod in that slot")
		return
	end
	local modId: string = id
	local apply = module.apply
	if def.authority ~= "Server" or not apply then
		deny(player, slot, "predicted Mod")
		return
	end
	if not active(player) then
		deny(player, slot, "Mods are off")
		return
	end
	if stunned(player) then
		deny(player, slot, "frozen")
		return
	end
	local character = player.Character
	local humanoid = liveHumanoid(character)
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not humanoid
		or not head
		or not head:IsA("BasePart")
		or not root
		or not root:IsA("BasePart")
	then
		deny(player, slot, "dead")
		return
	end
	if def.activation ~= "Instant" and state.held ~= slot then
		deny(player, slot, "not held")
		return
	end
	if ModRecall.isWinding(player) then
		deny(player, slot, "teleporting")
		return
	end
	local originTolerance = if Authority.server()
		then Config.ORIGIN_TOLERANCE
		else Combat.CLIENT_ORIGIN_TOLERANCE
	if (origin - head.Position).Magnitude > originTolerance then
		deny(player, slot, "origin too far from head")
		return
	end
	if not aimPlausible(player, root, direction) then
		deny(player, slot, "aim doesn't match the camera")
		return
	end

	local now = serverNow()
	settle(s, stats, now)
	local free = unlimited(player)
	if s.charges < 1 and not free then
		deny(player, slot, "not ready")
		return
	end

	local function damage(victim: Model, amount: number, at: Vector3)
		WeaponService.damage(player, victim, amount, modId, at)
	end
	local ctx: ModTypes.ServerCtx = {
		player = player,
		character = character,
		humanoid = humanoid,
		head = head,
		slot = slot,
		id = id,
		level = s.level,
		stats = stats,
		now = now,
		heldFor = if state.held == slot then os.clock() - state.heldAt else 0,
		worldParams = worldParams,
		damage = damage,
		heal = function(healTarget: Model, amount: number, duration: number)
			-- A new heal replaces what's left of an old one (no stacking).
			for i = #heals, 1, -1 do
				if heals[i].target == healTarget then
					StatusService.healingEnded(healTarget, heals[i].id)
					table.remove(heals, i)
				end
			end
			if duration <= 0 then
				WeaponService.heal(healTarget, amount)
			else
				table.insert(heals, {
					target = healTarget,
					from = player,
					id = modId,
					effect = SelfBuff.timed(os.clock(), duration, amount),
				})
				-- HEALING shows for as long as this heal over time runs.
				StatusService.healing(healTarget, modId, duration)
			end
		end,
		restore = function(healTarget: Model, amount: number)
			-- HEALING: only a tick that really healed holds the status, for one
			-- tick interval plus slack (a full-health ally shows none).
			if WeaponService.heal(healTarget, amount) > 0 then
				StatusService.healing(healTarget, modId, stats.tick + StatusEffects.healing.slack)
			end
		end,
		fx = function(kind: string, data: { [string]: any })
			data.caster = player
			data.owner = "p" .. player.UserId
			data.team = Teams.of(player)
			data.id = modId
			data.level = s.level
			Net.event("ModFx"):FireAllClients(kind, data)
		end,
		schedule = function(delay: number, fn: () -> ())
			ModEntities.schedule(player, delay, fn)
		end,
		-- World effects belong to the life that made them: a zone that opens
		-- after its caster died doesn't (ModEntities clears them on death).
		place = function(kind: string, part: BasePart, life: number, hp: number, maxActive: number)
			if player.Character ~= character or not liveHumanoid(character) then
				part:Destroy()
				return
			end
			ModEntities.place(player, kind, part, life, hp, maxActive)
		end,
		status = function(model: Model, name: string, duration: number)
			StatusService.apply(model, name, duration)
		end,
		reveal = function(targets: { Model }, duration: number, style: string?)
			local info = if style
				then { style = style, caster = player, id = modId, level = s.level }
				else nil
			for _, other in Players:GetPlayers() do
				if Teams.isAlly(player, other) then
					Net.event("ModReveal"):FireClient(other, targets, duration, info)
				end
			end
			-- Each revealed player only learns that they were spotted (their
			-- warning sound), not by whom or who else.
			for _, model in targets do
				local victim = Players:GetPlayerFromCharacter(model)
				if victim then
					Net.event("ModFx")
						:FireClient(victim, "Revealed", { duration = duration, style = style })
				end
			end
		end,
		fireRate = function(mult: number, duration: number)
			WeaponService.setFireRate(player, mult, duration)
		end,
		active = function(duration: number)
			local private = privateState(player)
			if private then
				StateValues.set(private, prefix(slot) .. "ActiveUntil", serverNow() + duration)
			end
		end,
		-- Where the server's own copy of the camera looks (Server Authority),
		-- else the claimed aim: for checks that must not stack tolerances.
		cameraLook = cameraLook(player) or direction,
		objectsNear = function(at: Vector3, radius: number): { BasePart }
			return ModEntities.objectsNear(at, radius)
		end,
		damageObject = function(part: BasePart, amount: number)
			ModEntities.damage(part, amount, player)
		end,
		-- HeldSteer (Firewall): the hold (gun down) lasts until it's built.
		wall = function(spec: ModTypes.WallSpec)
			ModWalls.build(player, root, stats, spec, {
				damage = damage,
				status = function(victim: Model, name: string, duration: number)
					StatusService.apply(victim, name, duration)
				end,
				look = function(): Vector3?
					return if player.Character == character then cameraLook(player) else nil
				end,
				built = function()
					local st = states[player]
					if st and st.held == slot then
						release(player, Config.USE_TIME)
					end
					Net.event("ModFx"):FireClient(player, "WallBuilt", { slot = slot })
				end,
			})
		end,
		anchor = function(part: BasePart)
			ModRecall.track(player, slot, part, function()
				-- Broken by enemies: the teleport goes on its full cooldown
				-- (already recharging: it starts over); then plant again.
				if s.id ~= modId or unlimited(player) then
					return
				end
				local t = serverNow()
				settle(s, stats, t)
				if s.charges >= 1 then
					s.charges, s.rechargeAt =
						Charges.spend(s.charges, s.rechargeAt, stats.charges, stats.cooldown, t)
				elseif stats.cooldown > 0 then
					s.rechargeAt = math.max(s.rechargeAt, t + stats.cooldown)
				end
				publishSlot(player, slot, s)
			end)
		end,
		anchorDown = ModRecall.anchor(player) ~= nil,
		remove = function(part: BasePart, why: string)
			ModEntities.remove(part, why)
		end,
		blind = function(model: Model, duration: number, strength: number, from: Vector3?)
			StatusService.blind(model, duration, strength, from)
		end,
		lookOf = Target.lookOf,
	}
	local req: ModTypes.Request = {
		charge = if chargeArg == nil then nil else Validate.number(chargeArg, 0, 1),
		bounces = if bouncesArg == nil then nil else Validate.integer(bouncesArg, 0, 2),
		mode = mode :: ModTypes.UseMode,
		origin = origin,
		direction = direction,
		target = target,
	}
	local validate = module.validate
	if validate then
		local ok, reason = validate(ctx, req)
		if not ok then
			deny(player, slot, reason or "invalid")
			return
		end
	end

	local spends = module.spends == nil or module.spends(ctx, req)
	if not free and spends then
		s.charges, s.rechargeAt =
			Charges.spend(s.charges, s.rechargeAt, stats.charges, stats.cooldown, now)
	end
	publishSlot(player, slot, s)
	-- Third person: the throw / place / heal clip (Simulation/Poses).
	-- A held throw's Alt is an underhand lob (Molly).
	local useKind = if def.activation == "HeldThrow" and mode == "Alt"
		then "Lob"
		else def.useKind or USE_KINDS[def.activation]
	if useKind then
		StateValues.set(player, "ModUseKind", useKind)
		StateValues.set(player, "ModUseAt", now)
	end
	state.lastAppliedAt = os.clock()
	notifyUsed(player, modId)
	apply(ctx, req)
end

-- Every use ends the hold, accepted or not: the client goes back to its gun
-- either way (a refused hold left behind would silently block its shots).
-- The gun stays down for the use animation, on the server too.
local function onUse(player: Player, ...: unknown)
	local state = states[player]
	local beforeApplied = if state then state.lastAppliedAt else 0
	if limiter:allow(player, "ModUse") then
		local ok, err = pcall(use, player, ...)
		if not ok then
			warn("[ModService] use failed:", err)
		end
	end
	-- A wall still building keeps the hold (ModWalls lets go when it's built).
	if state and state.held ~= 0 and not ModWalls.isBuilding(player) then
		local applied = state.lastAppliedAt > beforeApplied
		release(player, Config.USE_TIME, if applied then 0.16 else nil)
	end
end

-- ModRecall(slot, action): Recall with its anchor down ("Teleport", or
-- "PickUp" after holding the key next to it). Services/ModRecall runs it;
-- the slot, the charge and the request checks are here.
local RECALL_ACTIONS: { [string]: boolean } = { Teleport = true, PickUp = true }

-- ModTrigger(slot): the key of a Mod with something already out, pressed
-- again (the Roller's Remote). The Mod's `trigger` decides from its own
-- server state; no hold, no charge. Checks: rate, slot, a built Mod with a
-- trigger, Mods on, alive, not stunned.
local function onTrigger(player: Player, slotArg: unknown)
	if not limiter:allow(player, "ModTrigger") then
		return
	end
	local slot = Validate.integer(slotArg, 1, Config.SLOTS)
	local state = states[player]
	if not slot or not state then
		return
	end
	local s = state.slots[slot]
	local module = s.id and Mods.module(s.id)
	local trigger = module and module.trigger
	if not s.id or not trigger then
		return
	end
	if not active(player) or not liveHumanoid(player.Character) or stunned(player) then
		return
	end
	if not trigger(player, s.level) then
		deny(player, slot, "nothing to trigger")
	end
end

local function onRecall(player: Player, slotArg: unknown, actionArg: unknown)
	if not limiter:allow(player, "ModRecall") then
		return
	end
	local slot = Validate.integer(slotArg, 1, Config.SLOTS)
	local action = Validate.enum(actionArg, RECALL_ACTIONS)
	local state = states[player]
	if not slot or not action or not state then
		return
	end
	local s = state.slots[slot]
	local stats = s.id == "Recall" and Mods.stats(s.id, s.level)
	if not stats then
		deny(player, slot, "no Recall in that slot")
		return
	end
	if not active(player) or not liveHumanoid(player.Character) then
		return
	end
	if stunned(player) then
		deny(player, slot, "frozen")
		return
	end
	if state.held ~= 0 or ModWalls.isBuilding(player) then
		deny(player, slot, "busy")
		return
	end
	local hooks: ModRecall.Hooks = {
		ready = function(): boolean
			settle(s, stats, serverNow())
			return s.charges >= 1 or unlimited(player)
		end,
		spend = function()
			-- The slot may have changed during the wind-up (dev panel): only
			-- Recall's own charge, and never below 0.
			if s.id ~= "Recall" then
				return
			end
			local now = serverNow()
			settle(s, stats, now)
			if not unlimited(player) and s.charges >= 1 then
				s.charges, s.rechargeAt =
					Charges.spend(s.charges, s.rechargeAt, stats.charges, stats.cooldown, now)
			end
			publishSlot(player, slot, s)
		end,
		deny = function(reason: string)
			deny(player, slot, reason)
		end,
		fx = function(kind: string, data: { [string]: any })
			data.caster = player
			data.team = Teams.of(player)
			data.id = "Recall"
			data.level = s.level
			Net.event("ModFx"):FireAllClients(kind, data)
		end,
		pose = function(kind: string)
			StateValues.set(player, "ModUseKind", kind)
			StateValues.set(player, "ModUseAt", serverNow())
		end,
	}
	if action == "Teleport" then
		ModRecall.teleport(player, slot, stats, hooks)
	else
		ModRecall.pickUp(player, slot, stats, hooks)
	end
end

-- ModSteer(slot, lookX, lookZ, stop): the Firewall's steering stream while
-- LMB is held (the server prefers its own copy of the camera), and the
-- release that locks it straight for the rest of its length (tap = straight).
local function onSteer(
	player: Player,
	slotArg: unknown,
	xArg: unknown,
	zArg: unknown,
	stopArg: unknown
)
	if not limiter:allow(player, "ModSteer") then
		return
	end
	local slot = Validate.integer(slotArg, 1, Config.SLOTS)
	local x = Validate.number(xArg, -1.01, 1.01)
	local z = Validate.number(zArg, -1.01, 1.01)
	local stop = Validate.boolean(stopArg)
	local state = states[player]
	if not slot or not x or not z or stop == nil or not state or state.held ~= slot then
		return
	end
	if stop then
		ModWalls.lockStraight(player)
		return
	end
	local look = Vector3.new(x, 0, z)
	if look.Magnitude > 0.05 then
		ModWalls.steer(player, look.Unit)
	end
end

-- Heals over time ---------------------------------------------------------------------

local function stepHeals()
	local now = os.clock()
	for i = #heals, 1, -1 do
		local h = heals[i]
		if not liveHumanoid(h.target) or h.target.Parent == nil then
			StatusService.healingEnded(h.target, h.id)
			table.remove(heals, i)
			continue
		end
		local amount = SelfBuff.take(h.effect, now)
		if amount > 0 then
			WeaponService.heal(h.target, amount)
		end
		if SelfBuff.done(h.effect, now) then
			StatusService.healingEnded(h.target, h.id)
			table.remove(heals, i)
		end
	end
end

-- Lifecycle ----------------------------------------------------------------------------

-- Two teams by join order (fewest players first), until MatchService.
local function assignTeam(player: Player)
	if Context.arena then
		return -- every fighter is their own team (ArenaService)
	end
	local counts = { 0, 0 }
	for _, other in Players:GetPlayers() do
		local t = Teams.of(other)
		if other ~= player and (t == 1 or t == 2) then
			counts[t] += 1
		end
	end
	StateValues.set(player, Teams.ATTRIBUTE, if counts[2] < counts[1] then 2 else 1)
end

-- Connections that belong to one life (dropped when the character goes).
local lifeConnections: { [Player]: { RBXScriptConnection } } = {}
local characterConnections: { [Player]: { RBXScriptConnection } } = {}

local function dropLife(player: Player)
	local list = lifeConnections[player]
	if list then
		for _, c in list do
			c:Disconnect()
		end
	end
	lifeConnections[player] = nil
end

local function holdLife(player: Player, c: RBXScriptConnection)
	local list = lifeConnections[player]
	if not list then
		list = {}
		lifeConnections[player] = list
	end
	table.insert(list, c)
end

local function onCharacter(player: Player, character: Model)
	local state = states[player]
	if not state or player.Character ~= character then
		return
	end
	ModWalls.stop(player)
	ModRecall.cancel(player)
	release(player)
	-- A new life: what the last one left in the world goes.
	ModEntities.clear(player)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if
		states[player] ~= state
		or player.Parent ~= PlayersService
		or player.Character ~= character
	then
		return -- left (or respawned) while we waited
	end
	if humanoid and humanoid:IsA("Humanoid") then
		holdLife(
			player,
			Health.onDowned(humanoid, function()
				ModWalls.stop(player) -- a wall stops growing (it keeps burning)
				ModRecall.cancel(player) -- dying cancels a teleport
				release(player)
				ModEntities.clear(player)
			end)
		)
	end
end

local function onPlayer(player: Player)
	assignTeam(player)
	local state = newState()
	states[player] = state
	player:WaitForChild("PlayerGui", 10)
	if states[player] ~= state then
		return
	end
	StateValues.set(player, "ModHeld", 0)
	-- Test mode only, never in a match. Studio follows Config/Dev; a published
	-- test-mode server, Config/TestRange.
	local startUnlimited = TestMode.isOn()
		and (
			if RunService:IsStudio()
				then Dev.UNLIMITED_CHARGES
				else TestRange.TESTER_UNLIMITED_CHARGES
		)
	if startUnlimited then
		ModService.setUnlimitedCharges(player, true)
	end
	-- In a match the draft fills the slots.
	if TestMode.isOn() then
		ModService.setLoadout(player, Config.TEST_LOADOUT)
	end
	characterConnections[player] = {
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end),
		player.CharacterRemoving:Connect(function(character)
			carryCharges(player, character)
			dropLife(player)
		end),
	}
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

-- Leave this context before the next zone can read the Player's Mod state.
function ModService.removePlayer(player: Player)
	if not states[player] then
		return
	end
	for _, connection in characterConnections[player] or {} do
		connection:Disconnect()
	end
	characterConnections[player] = nil
	dropLife(player)
	ModService.clearRound(player)
	-- off everybody else's screen too (ModFxController)
	Net.event("ModFx"):FireAllClients("OwnerClear", { owner = "p" .. player.UserId })
	ModRecall.removePlayer(player)
	release(player)
	ModService.setLoadout(player, {})
	StateValues.set(player, Teams.ATTRIBUTE, nil)
	StateValues.set(player, "ModUnlimitedCharges", nil)
	states[player] = nil
	limiter:forget(player)
	for i = #heals, 1, -1 do
		if heals[i].from == player then
			StatusService.healingEnded(heals[i].target, heals[i].id)
			table.remove(heals, i)
		end
	end
end

function ModService.init()
	Net.event("ModHold").OnServerEvent:Connect(onHold)
	Net.event("ModUse").OnServerEvent:Connect(onUse)
	Net.event("ModSteer").OnServerEvent:Connect(onSteer)
	Net.event("ModRecall").OnServerEvent:Connect(onRecall)
	Net.event("ModTrigger").OnServerEvent:Connect(onTrigger)
end

function ModService.start()
	Players.PlayerRemoving:Connect(ModService.removePlayer)
	RunService.Heartbeat:Connect(stepHeals)
	-- Mods' own server hooks (passives, damage rules, simulation landings).
	local api: ModTypes.ServerApi = {
		matchId = Context.id,
		slotOf = ModService.slotOf,
		damage = function(attacker: Player, victim: Model, amount: number, at: Vector3, id: string)
			WeaponService.damage(attacker, victim, amount, id, at)
		end,
		status = function(model: Model, name: string, duration: number)
			StatusService.apply(model, name, duration)
		end,
		fx = function(caster: Player | Model, id: string, kind: string, data: { [string]: any })
			if caster:IsA("Player") then
				local _, level = ModService.slotOf(caster, id)
				data.level = level
				data.owner = "p" .. caster.UserId
			else
				local botId = StateValues.get(caster, "BotId")
				if typeof(botId) ~= "number" then
					return
				end
				data.owner = "b" .. tostring(botId)
			end
			data.caster = caster
			data.team = Teams.of(caster)
			data.id = id
			Net.event("ModFx"):FireAllClients(kind, data)
		end,
		-- Shared damage hooks hear every fight in the server: only this match's (MatchKit/Context).
		guard = function(fn)
			WeaponService.addDamageGuard(Context.filtered(1, fn) :: any)
		end,
		modifier = function(fn)
			WeaponService.addDamageModifier(Context.filtered(1, fn) :: any)
		end,
		onRefill = function(fn: (player: Player) -> ())
			table.insert(refillListeners, fn)
		end,
		worldParams = worldParams,
		now = serverNow,
		gunDown = Motion.gunDown,
	}
	for _, id in Config.ORDER do
		local module = Mods.module(id)
		local hook = module and module.server
		if hook then
			hook(api)
		end
	end
	-- Server Authority off: the predicted Mods' reports from their owners.
	ModSim.bind(api, limiter, notifyUsed)
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return ModService
