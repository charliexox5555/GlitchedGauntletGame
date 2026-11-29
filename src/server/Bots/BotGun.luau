--!strict
-- A bot's guns (vault/01 Design/Bots.md → "How bots plug into the game").
-- The same rules a player's guns follow on the server (WeaponService), from
-- the same data and shared code: Config/Weapons, FireRate (intervals, burst,
-- spin-up), Accuracy (spray heat, movement and ADS cone), Spread (pellets),
-- Damage (zones, falloff). Shots are real raycasts from the head; walls use
-- WeaponService's own check and hits go through its damage path. There is
-- no client claim to validate: the server is the shooter.
--
-- One GunState per bot, no allocations per shot beyond the hit list.

local Context = require(script.Parent.Parent.Context) -- this match (MatchKit/Context)
local Globals =
	game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Accuracy = require(Shared.Util.Accuracy)
local Ammo = require(Shared.Util.Ammo)
local BallisticGlass = require(Shared.Util.BallisticGlass)
local Penetration = require(Shared.Util.Penetration)
local PlayZone = require(Shared.PlayZone)
local Combat = require(Shared.Config.Combat)
local Damage = require(Shared.Util.Damage)
local FireRate = require(Shared.Util.FireRate)
local Net = Context.net
local Spread = require(Shared.Util.Spread)
local Status = require(Shared.Mods.Status)
local Teams = require(Shared.Mods.Teams)
local Types = require(Shared.Types)
local Weapons = require(Shared.Config.Weapons)
local Health = require(Shared.Health)

local MapGlass = require(Globals.MapGlass)
local ModEntities = require(Globals.ModEntities)
local WeaponService = require(Globals.WeaponService)

type Slot = Types.Slot
type WeaponConfig = Types.WeaponConfig

type SlotState = {
	id: string,
	config: WeaponConfig,
	ammo: number,
	reserve: number,
	reloadEnd: number?, -- os.clock() a reload finishes
	lastFire: number,
	spinStart: number?,
	burstShots: number,
	heat: number,
	lastShotAt: number,
	altReadyAt: number,
	sprayShots: number, -- shots in the current spray (recoil)
}

export type GunState = {
	slots: { [Slot]: SlotState },
	equipped: Slot?,
	equipReadyAt: number,
	busyUntil: number, -- a Mod use holds the gun down
	aim: number, -- ADS blend 0..1 (like WeaponController's)
	aimHeld: boolean,
	lastState: string,
	landedAt: number,
	rng: Random,
	shownAmmo: number?, -- what the model's `Ammo` says (spectators' HUD), to write only changes
	shownReserve: number?,
}

local BotGun = {}

local SLOTS: { Slot } = { "Primary", "Secondary", "Melee" }
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

function BotGun.new(): GunState
	return {
		slots = {},
		equipped = nil,
		equipReadyAt = 0,
		busyUntil = 0,
		aim = 0,
		aimHeld = false,
		lastState = "Idle",
		landedAt = -math.huge,
		rng = Random.new(),
	}
end

local function newSlot(id: string): SlotState?
	local config = Weapons.get(id)
	if not config then
		return nil
	end
	return {
		id = id,
		config = config,
		ammo = config.magSize,
		reserve = Ammo.roundReserve(config),
		reloadEnd = nil,
		lastFire = -math.huge,
		spinStart = nil,
		burstShots = 0,
		heat = 0,
		lastShotAt = -math.huge,
		altReadyAt = -math.huge,
		sprayShots = 0,
	}
end

-- Fresh guns, full mags (a new life or a new draft).
function BotGun.setLoadout(gun: GunState, loadout: { [Slot]: string })
	table.clear(gun.slots)
	for _, slot in SLOTS do
		local id = loadout[slot]
		local s = if id then newSlot(id) else nil
		if s then
			gun.slots[slot] = s
		end
	end
	gun.equipped = nil
end

local function mults(character: Model): Status.Mults
	return Status.mults(character, workspace:GetServerTimeNow())
end

-- Equips `slot` (the full draw time, like a player's swap) and shows the gun.
function BotGun.equip(gun: GunState, character: Model, owner: Instance, slot: Slot)
	local target = gun.slots[slot]
	if not target or gun.equipped == slot then
		return
	end
	local current = gun.equipped and gun.slots[gun.equipped]
	if current then
		current.reloadEnd = nil -- a swap cancels the reload
	end
	gun.equipped = slot
	local config = target.config
	gun.equipReadyAt = os.clock()
		+ (config.drawTime or config.equipTime) / math.max(mults(character).equip, 0.05)
	WeaponService.attachWorldModel(character, target.id)
	-- What the simulations read off a Player (Simulation/Movement, Poses).
	StateValues.set(owner, "WeaponId", target.id)
	StateValues.set(owner, "MoveMult", config.moveMultiplier)
	StateValues.set(owner, "AdsMult", config.adsMoveMultiplier)
end

function BotGun.current(gun: GunState): SlotState?
	return if gun.equipped then gun.slots[gun.equipped] else nil
end

function BotGun.config(gun: GunState): WeaponConfig?
	local s = BotGun.current(gun)
	return s and s.config
end

function BotGun.reloading(gun: GunState): boolean
	local s = BotGun.current(gun)
	return s ~= nil and s.reloadEnd ~= nil
end

-- Share of the magazine left (1 for guns with no magazine).
function BotGun.ammoShare(gun: GunState): number
	local s = BotGun.current(gun)
	if not s or s.config.magSize <= 0 then
		return 1
	end
	return s.ammo / s.config.magSize
end

-- Starts a reload (whole mag; shell guns load every shell, the same total
-- time the player's shell reload takes). Others see it (Poses: ReloadAt).
function BotGun.reload(gun: GunState, character: Model, owner: Instance): boolean
	local s = BotGun.current(gun)
	if not s or s.reloadEnd then
		return false
	end
	local needed = Ammo.toLoad(s.config.magSize, s.ammo, s.reserve)
	if needed == 0 then
		return false
	end
	if Status.stunned(character, workspace:GetServerTimeNow()) or os.clock() < gun.busyUntil then
		return false
	end
	local config = s.config
	local slow = 1 / math.max(mults(character).reload, 0.05)
	local shell = config.shellReload
	local duration = if shell
		then (shell.start + shell.insert * needed + shell.finish) * slow
		else (if s.ammo == 0 then config.emptyReloadTime else config.reloadTime) * slow
	s.reloadEnd = os.clock() + duration
	-- Its kind first (spectators read it when ReloadAt changes): an empty
	-- reload's clip, or the shell count of a shell-by-shell one.
	StateValues.set(owner, "ReloadEmpty", s.ammo == 0)
	StateValues.set(owner, "ReloadShells", if shell then needed else 0)
	StateValues.set(owner, "ReloadFor", duration)
	StateValues.set(owner, "ReloadAt", workspace:GetServerTimeNow())
	return true
end

-- Per frame: finishes reloads and runs the ADS blend and landing clock (what
-- WeaponService samples for players).
function BotGun.step(gun: GunState, character: Model, dt: number)
	local now = os.clock()
	local s = BotGun.current(gun)
	if s and s.reloadEnd and now >= s.reloadEnd then
		s.reloadEnd = nil
		local count = Ammo.toLoad(s.config.magSize, s.ammo, s.reserve)
		s.ammo += count
		s.reserve -= count
	end
	-- The equipped gun's rounds on the model, for the people spectating it
	-- (like WeaponService's `Ammo` / `AmmoReserve` for players).
	local ammo = if s then s.ammo else nil
	local reserve = if s then s.reserve else nil
	if ammo ~= gun.shownAmmo or reserve ~= gun.shownReserve then
		gun.shownAmmo, gun.shownReserve = ammo, reserve
		StateValues.set(character, "Ammo", ammo)
		StateValues.set(character, "AmmoReserve", reserve)
	end
	local state = (StateValues.get(character, "MoveState") :: string?) or "Idle"
	if gun.lastState == "Air" and state ~= "Air" then
		gun.landedAt = now
	end
	gun.lastState = state
	local config = s and s.config
	local canAim = config ~= nil and config.fireMode ~= "Melee" and not config.noAds
	local rate = 1 / math.max(if config then config.adsTime else 0.2, 0.05)
	local held = canAim and gun.aimHeld and state ~= "Sprint"
	gun.aim = math.clamp(gun.aim + (if held then rate else -rate) * dt, 0, 1)
end

-- The cone (degrees) the next shot would have right now.
function BotGun.cone(gun: GunState, root: BasePart): number
	local s = BotGun.current(gun)
	if not s then
		return 0
	end
	local now = os.clock()
	local heat = Accuracy.cool(s.config, s.heat, now - s.lastShotAt)
	local cone = Accuracy.cone(s.config, heat, {
		state = gun.lastState,
		speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude,
		aim = gun.aim,
		sinceLanding = now - gun.landedAt,
	})
	return cone
end

-- Whether a shot would be accepted now (the same gates as WeaponService).
function BotGun.ready(gun: GunState, character: Model): boolean
	local s = BotGun.current(gun)
	if not s then
		return false
	end
	local now = os.clock()
	if now < gun.equipReadyAt or now < gun.busyUntil or s.reloadEnd then
		return false
	end
	if s.config.magSize > 0 and s.ammo < 1 then
		return false
	end
	if StateValues.get(character, "Dashing") == true then
		return false
	end
	if Status.stunned(character, workspace:GetServerTimeNow()) then
		return false
	end
	local m = mults(character)
	local boost = FireRate.boost(character :: any) -- FireRateMult from a Mod
	local interval = FireRate.interval(s.config, s.spinStart, s.lastFire, now, s.burstShots)
		/ (boost * m.fireRate)
	return now >= s.lastFire + interval and now >= s.altReadyAt
end

local function bodyOwner(part: Instance): Model?
	if not Combat.BODY_PARTS[part.Name] then
		return nil
	end
	local model = part.Parent
	if model and model:IsA("Model") and model:FindFirstChildOfClass("Humanoid") then
		return model
	end
	return nil
end

local function combatantOf(part: Instance): Model?
	local node: Instance? = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then
			return node
		end
		node = node.Parent
	end
	return nil
end

type Tally = { amount: number, zone: Types.HitZone, position: Vector3 }

-- One pellet: walks the ray through thin walls (when the gun can) and
-- non-hitbox parts of characters, until a body part, a Mod object or a wall.
-- Body hits go into `tally`; returns where the tracer ends.
local function tracePellet(
	shooter: Model,
	config: WeaponConfig,
	origin: Vector3,
	dir: Vector3,
	tally: { [Model]: Tally },
	objects: { [BasePart]: number }
): Vector3
	local limbs = workspace:FindFirstChild("GGBodyLimbs")
	if limbs then
		rayParams.FilterDescendantsInstances = { shooter, limbs }
	else
		rayParams.FilterDescendantsInstances = { shooter }
	end
	local from = origin
	local remaining = config.range
	local pierced = 0
	local budget = Penetration.budget(config.penetration)
	for _ = 1, 8 do
		local result = BallisticGlass.raycast(from, dir * remaining, rayParams, MapGlass.shatter)
		if not result then
			return from + dir * remaining
		end
		local part = result.Instance
		local at = result.Position
		remaining -= (at - from).Magnitude
		if ModEntities.isObject(part) and part:IsA("BasePart") then
			objects[part] = (objects[part] or 0)
				+ Damage.compute(config, "Body", (at - origin).Magnitude)
			return at
		end
		local model = bodyOwner(part)
		if model then
			if
				not Teams.isAlly(shooter, model)
				and Health.isAlive(model:FindFirstChildOfClass("Humanoid"))
			then
				local zone = Damage.zoneOf(part.Name)
				local amount = Damage.compute(config, zone, (at - origin).Magnitude) * budget.mult
				local t = tally[model]
				if t then
					t.amount += amount
					if zone == "Head" then
						t.zone = "Head"
					end
				else
					tally[model] = { amount = amount, zone = zone, position = at }
				end
				pierced += 1
				if not config.pierceCharacters or pierced >= 4 then
					return at
				end
			end
			rayParams:AddToFilter(model)
		elseif
			-- A hat or held gun (not a hitbox, not a wall), or a wall this gun goes through.
			combatantOf(part) or Penetration.pass(budget, part, at, dir)
		then
			rayParams:AddToFilter(part)
		else
			return at
		end
		from = at
		if remaining <= 0.5 then
			return at
		end
	end
	return from
end

-- Pulls the trigger along `aim` (a unit vector from the head). Returns
-- whether a shot went off, the recoil kick (degrees up, degrees side) and
-- the damage it landed.
function BotGun.fire(
	gun: GunState,
	character: Model,
	aim: Vector3
): (boolean, number, number, number)
	local s = BotGun.current(gun)
	local head = character:FindFirstChild("Head")
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not s
		or not head
		or not head:IsA("BasePart")
		or not root
		or not root:IsA("BasePart")
		or not BotGun.ready(gun, character)
	then
		return false, 0, 0, 0
	end
	local config = s.config
	if config.melee then
		return false, 0, 0, 0 -- bots don't knife yet
	end
	local now = os.clock()
	local cone = BotGun.cone(gun, root)
	local heat = Accuracy.cool(config, s.heat, now - s.lastShotAt)
	local m = mults(character)
	local interval = FireRate.interval(config, s.spinStart, s.lastFire, now, s.burstShots)
		/ (FireRate.boost(character :: any) * m.fireRate)

	-- Accept.
	if not s.spinStart or now - s.lastFire > FireRate.SPIN_RESET then
		s.spinStart = now
	end
	if now - s.lastShotAt > config.fireInterval * 2.5 then
		s.sprayShots = 0
	end
	s.sprayShots += 1
	s.burstShots = FireRate.nextBurstCount(config, s.burstShots, s.lastFire, now)
	s.lastFire = math.max(now, s.lastFire + interval)
	s.heat = heat + 1
	s.lastShotAt = now
	if config.magSize > 0 then
		s.ammo -= 1
	end

	local origin = head.Position
	local dirs = Spread.shot(
		aim.Unit,
		gun.rng:NextInteger(1, 2147483646),
		config.pellets,
		cone,
		config.pelletSpread,
		Accuracy.movement(config, {
			state = gun.lastState,
			speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude,
			aim = gun.aim,
			sinceLanding = now - gun.landedAt,
		}) <= 0
	)
	local tally: { [Model]: Tally } = {}
	local objects: { [BasePart]: number } = {}
	local ends = table.create(#dirs)
	for i, dir in dirs do
		ends[i] = tracePellet(character, config, origin, dir, tally, objects)
	end
	local shotFx = Net.unreliable("ShotFx")
	for _, other in Players:GetPlayers() do
		if PlayZone.get(other) ~= "Lobby" and PlayZone.inSameScope(other, character) then
			shotFx:FireClient(other, character, config.id, origin, ends)
		end
	end
	local landed = 0
	for model, t in tally do
		landed += t.amount
		WeaponService.damageBy(character, model, t.amount, t.zone, config.id, t.position)
	end
	for part, amount in objects do
		ModEntities.damage(part, amount, nil)
	end

	-- Recoil: the gun's kick for this shot (the Aim model takes it back partly).
	local r = config.recoil
	local up = if s.sprayShots <= r.protected then r.up else r.upAfter
	local side = (gun.rng:NextNumber() * 2 - 1) * r.side
	return true, up * m.recoil, side * m.recoil, landed
end

return BotGun
