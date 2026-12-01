--!strict
-- The predicted half of the Mod system (vault/04 Tech/Mod System.md → "The
-- core split"). Runs inside the movement simulation (Simulation/Movement
-- calls stepCharacter first in every step), on the server for every player
-- and on the client for its own character. Only simulation-safe reads and
-- writes, time() for time, and state in character attributes written only
-- here. No remote is involved: the server's run is the truth.
--
-- Reads (player attributes, written by ModService outside the simulation):
--   Mod<n>Id, Mod<n>Level   the loadout
--   ModUnlimitedCharges     test mode: casting spends nothing
--   ModResetSerial          bumped to refill every charge (ModService.refillCharges)
--   Mod<n>Serial            bumped by ModService.setSlot: that slot starts full
--   Mod<n>Carry, Mod<n>CarryAt   charges and next recharge the last life ended
--                           with (a new character starts with these, so dying
--                           doesn't refill)
-- Writes (character attributes):
--   Mod<n>In                last step's Mod<n> input (to detect presses)
--   Mod<n>Key               "id:level" the charges below belong to
--   Mod<n>Charges, Mod<n>RechargeAt   simulation Mods' charges (time() clock)
--   Mod<n>CastAt            time() of the last cast (the client's "just cast")
--   Mod<n>SerialSeen        last Mod<n>Serial applied
--   ModResetSeen            last ModResetSerial applied
--   Dashing + the Dash* attributes of Mods/Dash, RecallSeen / RecallAt
--   (Mods/Recall: the server's teleport, from the player's RecallTo /
--   RecallSerial), UpdraftAt / UpdraftLaunch / Updrafting (Mods/Updraft);
--   SlideJumpSpeed carries an Updraft's running speed through the air like a
--   slide-jump (Movement)

local StateValues = require(game:GetService("ReplicatedStorage").Shared.StateValues)

local Health = require(script.Parent.Parent.Health)
local Charges = require(script.Parent.Parent.Mods.Charges)
local Config = require(script.Parent.Parent.Config.Mods)
local Mods = require(script.Parent.Parent.Mods)
local Recall = require(script.Parent.Parent.Mods.Recall)
local Types = require(script.Parent.Parent.Mods.Types)
local Updraft = require(script.Parent.Parent.Mods.Updraft)

local AbilitiesSim = {}

-- State field names per slot, built once (the step runs 60 times a second for
-- every character).
type SlotNames = {
	input: string,
	inAttr: string,
	id: string,
	level: string,
	key: string,
	charges: string,
	rechargeAt: string,
	castAt: string,
	carry: string,
	carryAt: string,
	serial: string,
	serialSeen: string,
	grant: string,
	grantSeen: string,
}
local NAMES: { SlotNames } = {}
for slot = 1, Config.SLOTS do
	local p = "Mod" .. slot
	NAMES[slot] = {
		input = p,
		inAttr = p .. "In",
		id = p .. "Id",
		level = p .. "Level",
		key = p .. "Key",
		charges = p .. "Charges",
		rechargeAt = p .. "RechargeAt",
		castAt = p .. "CastAt",
		carry = p .. "Carry",
		carryAt = p .. "CarryAt",
		serial = p .. "Serial",
		serialSeen = p .. "SerialSeen",
		grant = p .. "Grant",
		grantSeen = p .. "GrantSeen",
	}
end

local function set(model: Model, name: string, value: any)
	if StateValues.get(model, name) ~= value then
		StateValues.set(model, name, value)
	end
end

local function actionDown(context: Instance?, name: string): boolean
	local action = context and context:FindFirstChild(name)
	if action and action:IsA("InputAction") then
		return action:GetState() == true
	end
	return false
end

local function number(model: Instance, name: string, default: number): number
	local v = StateValues.get(model, name)
	return if typeof(v) == "number" then v else default
end

-- While a dash lasts, hold its horizontal velocity (keeping vertical speed);
-- when it ends, cap the speed carried out of it.
local function stepDash(character: Model, root: BasePart, now: number)
	local untilT = number(character, "DashUntil", 0)
	if now < untilT then
		local v = StateValues.get(character, "DashVelocity")
		if typeof(v) == "Vector3" then
			root.AssemblyLinearVelocity = Vector3.new(v.X, root.AssemblyLinearVelocity.Y, v.Z)
		end
		set(character, "Dashing", true)
	elseif StateValues.get(character, "Dashing") == true then
		local vel = root.AssemblyLinearVelocity
		local flat = vel * Vector3.new(1, 0, 1)
		local tune = StateValues.get(character, "DashTune")
		local exit = if typeof(tune) == "Vector3" then tune.X else 16
		if flat.Magnitude > exit then
			flat = flat.Unit * exit
			root.AssemblyLinearVelocity = Vector3.new(flat.X, vel.Y, flat.Z)
		end
		-- An air speed carried from mid-dash (an Updraft) can't beat the exit.
		if number(character, "SlideJumpSpeed", 0) > exit then
			set(character, "SlideJumpSpeed", exit)
		end
		set(character, "Dashing", nil)
	end
end

-- Movement asks this for the walk speed while a dash runs, so the Humanoid
-- doesn't brake against it.
function AbilitiesSim.speedOverride(character: Model, now: number): number?
	if now < number(character, "DashUntil", 0) then
		local v = StateValues.get(character, "DashVelocity")
		if typeof(v) == "Vector3" then
			return v.Magnitude
		end
	end
	return nil
end

function AbilitiesSim.stepCharacter(
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	context: Instance?,
	now: number
)
	local unlimited = StateValues.get(player, "ModUnlimitedCharges") == true
	local resetSerial = number(player, "ModResetSerial", 0)
	-- A new character hasn't seen a refill yet: it starts from the carry.
	local seen = StateValues.get(character, "ModResetSeen")
	local reset = typeof(seen) == "number" and seen ~= resetSerial

	-- An Updraft in progress: hold its rise, end it on landing.
	Updraft.step(player, character, humanoid, root, context, now)
	-- A Recall teleport the server published.
	Recall.step(player, character, root, now)

	for slot, names in NAMES do
		local input = actionDown(context, names.input)
		local pressed = input and StateValues.get(character, names.inAttr) ~= true
		set(character, names.inAttr, if input then true else nil)

		local id = StateValues.get(player, names.id)
		local level = StateValues.get(player, names.level)
		if typeof(id) ~= "string" or typeof(level) ~= "string" then
			continue
		end
		local def = Mods.def(id)
		local module = Mods.module(id)
		local stats = Mods.stats(id, level)
		if not def or def.authority ~= "Simulation" or not module or not stats then
			continue
		end
		local cast = module.simCast
		if not cast then
			continue
		end

		local key = id .. ":" .. level
		local max: number = stats.charges
		local cooldown: number = stats.cooldown
		local charges = number(character, names.charges, max)
		local rechargeAt = number(character, names.rechargeAt, now)
		local storedKey = StateValues.get(character, names.key)
		local slotSerial = number(player, names.serial, 0)
		local slotSeen = StateValues.get(character, names.serialSeen)
		local refill = reset or (typeof(slotSeen) == "number" and slotSeen ~= slotSerial)
		if refill or storedKey ~= key then
			charges, rechargeAt = max, now
			-- A new life keeps what the last one had left this round.
			local carried = StateValues.get(player, names.carry)
			if not refill and storedKey == nil and typeof(carried) == "number" then
				charges = math.clamp(math.floor(carried), 0, max)
				local carriedAt = StateValues.get(player, names.carryAt)
				if typeof(carriedAt) == "number" then
					rechargeAt = carriedAt
				end
			end
		end
		-- Charges the server gave one at a time (ModService.giveCharge).
		local grant = number(player, names.grant, 0)
		local grantSeen = StateValues.get(character, names.grantSeen)
		if not refill and typeof(grantSeen) == "number" and grant > grantSeen then
			charges = math.min(charges + grant - grantSeen, max)
		end
		set(character, names.grantSeen, grant)
		charges, rechargeAt = Charges.settle(charges, rechargeAt, max, cooldown, now)

		-- Frozen (StatusStunned, published by the server's StatusService): no casts.
		if
			pressed
			and Health.isAlive(humanoid)
			and StateValues.get(player, "StatusStunned") ~= true
		then
			local ctx: Types.SimCtx = {
				player = player,
				character = character,
				humanoid = humanoid,
				root = root,
				stats = stats,
				slot = slot,
				now = now,
			}
			-- A press the Mod uses itself (Updraft's Crash Down) is never a
			-- cast, so it can't spend a charge, with or without one left.
			local press = module.simPress
			local used = press ~= nil and press(ctx)
			if not used and (charges >= 1 or unlimited) and cast(ctx) then
				set(character, names.castAt, now)
				if not unlimited then
					charges, rechargeAt = Charges.spend(charges, rechargeAt, max, cooldown, now)
				end
			end
		end
		set(character, names.key, key)
		set(character, names.serialSeen, slotSerial)
		set(character, names.charges, charges)
		set(character, names.rechargeAt, rechargeAt)
	end
	set(character, "ModResetSeen", resetSerial)

	stepDash(character, root, now)
end

-- Call once per side (MovementSim.initialize does).
function AbilitiesSim.initialize() end

return AbilitiesSim
