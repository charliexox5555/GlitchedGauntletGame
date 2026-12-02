--!strict
-- Shared type definitions. Types that cross the client/server boundary
-- (remote payloads, profile schema, config shapes) live here so both sides agree.

export type PlayerProfile = {
	version: number,
	level: number,
	xp: number,
}

-- Weapons ------------------------------------------------------------------

export type Slot = "Primary" | "Secondary" | "Melee"
export type FireMode = "Semi" | "Auto" | "Burst" | "Pump" | "Bolt" | "Melee"
export type WeaponClass =
	"Sidearm"
	| "SMG"
	| "Shotgun"
	| "Rifle"
	| "Sniper"
	| "MachineGun"
	| "Wildcard"
	| "Melee"
-- Config/Combat PENETRATION: how much wall a round gets through (Util/Penetration).
export type Penetration = "None" | "Light" | "Heavy"
export type HitZone = "Head" | "Body" | "Legs"

-- Damage falloff in steps (Gunplay.md §3): from `from` studs on, damage is
-- multiplied by `multiplier`. Sorted by distance; the last step that applies wins.
export type FalloffStep = { from: number, multiplier: number }

-- Spread (Gunplay.md §2, v2), degrees. A spray builds "heat" (+1 per shot,
-- cooling to 0 over `recoveryTime` without firing); the first `protected`
-- shots add `protectedGrowth` each, later ones `growth`, up to `max`.
export type SpreadStats = {
	first: number, -- first-shot cone, standing, hip
	adsMultiplier: number, -- fully aimed
	protected: number,
	protectedGrowth: number,
	growth: number,
	-- first + growth stays between `first` and this (movement adds on top).
	-- Below `first` with a negative growth: the gun tightens as it fires (Ares).
	max: number,
	recoveryTime: number,
}

-- Camera recoil with a learnable pattern (Gunplay.md §2, v2), degrees per shot:
-- `up` for the first `protected` shots of a spray (pure vertical), then
-- `upAfter` plus `side` in one direction, which swaps with `switchChance` per
-- shot (at least `switchMinTime` apart). Once you stop, `recover` of the climb
-- returns over `recoverTime`.
export type Recoil = {
	up: number,
	protected: number,
	upAfter: number,
	side: number,
	switchChance: number,
	switchMinTime: number,
	recover: number,
	recoverTime: number,
}

-- Alt-fire on the Aim input, for guns with no ADS (Valorant's Classic: a
-- 3-pellet close-range burst). Each pellet does the gun's normal damage.
export type AltFire = {
	pellets: number,
	pelletSpread: number, -- degrees, cone for the pellets
	fireInterval: number, -- no shot of either kind until this long after an alt shot
	ammo: number, -- rounds one alt shot uses
}

-- Shell-by-shell reload (pump shotguns): a start into the loading pose, one
-- insert per shell (the game loops the gun's ReloadInsert clip), then a
-- finish back to the hold. Firing mid-reload stops it and keeps the shells
-- loaded so far. Seconds.
export type ShellReload = { start: number, insert: number, finish: number }

export type SpinUp = { startInterval: number, endInterval: number, time: number }

-- Melee. Light attacks (Primary) chain Slash1 -> 2 -> 3 while each comes within
-- `comboWindow` seconds of the last one's cooldown (cosmetic: every slash hits
-- the same). `heavy`: the alt attack (Aim input, needs altFire for its
-- cooldown), a two-handed stab.
export type MeleeHeavy = { damage: number, backDamage: number, lunge: number }
export type MeleeStats = {
	range: number,
	backDamage: number,
	lunge: number,
	comboWindow: number?,
	heavy: MeleeHeavy?,
}

-- Burst guns: `count` shots `interval` apart, then the gun's fireInterval.
export type BurstStats = { count: number, interval: number, singleWhenAiming: boolean? }

-- A holographic sight added to the viewmodel gun: a glass pane with a dot and
-- ring, centred at `center` (gun space, world-size studs). Aiming looks through
-- it. `frame = false` draws only the reticle (inside a low-power optic whose
-- own lens is hidden while aiming).
export type Reticle = { center: Vector3, size: Vector2, color: Color3, frame: boolean? }

-- Snipers: aiming past Viewmodel.SCOPE_AT swaps the gun for a scope overlay
-- at `zoom`x magnification of the player's own FOV (replaces adsFov).
export type Scope = { zoom: number }

export type WeaponConfig = {
	id: string,
	displayName: string,
	class: WeaponClass,
	tier: number, -- 1..4, 0 = melee
	slot: Slot,
	shield: number?, -- shield you get for choosing this gun, in phases without a flat shield
	fireMode: FireMode,
	damage: { body: number, head: number?, legs: number? }, -- head/legs default: Weapons multipliers
	pellets: number,
	pelletSpread: number, -- degrees, cone for pellets
	fireInterval: number, -- seconds between shots
	burst: BurstStats?,
	altFire: AltFire?, -- needs noAds (it uses the Aim input)
	shellReload: ShellReload?, -- else the whole mag at once (reloadTime / emptyReloadTime)
	-- Muzzle attachments the shots come from in turn, by round in the mag
	-- (a double barrel: { "Muzzle", "MuzzleLower" }). Default { "Muzzle" }.
	muzzles: { string }?,
	-- false: no casing per shot (break-action, revolver); the reload clip
	-- shows the spent shells instead. Default true.
	shellsOnFire: boolean?,
	-- Viewmodel props hidden once their rig joint is this far (studs, model
	-- size) from rest: a spent shell vanishes as it's pulled clear of the gun
	-- and the fresh one appears as it nears the chamber.
	hideBeyond: { [string]: number }?,
	-- Rounds the support hand carries in during Reload / ReloadEmpty
	-- (Util/RoundCarry): `show` "both" (the spent one out, then the fresh one
	-- in) or "in" (only the fresh one); `follow`: the left hand carries it.
	-- carryHideAtRest: those parts are hidden outside the reload (a revolver's
	-- rounds and speedloader).
	carry: { { joint: string, show: string, follow: boolean? } }?,
	carryHideAtRest: boolean?,
	-- After the last round the action stays open (a pistol's slide locked
	-- back: the first frame of its ReloadEmpty clip) until the reload.
	lockOnEmpty: boolean?,
	spinUp: SpinUp?,
	magSize: number,
	reloadTime: number,
	emptyReloadTime: number,
	equipTime: number,
	-- Every draw (raises and racks the action, the Draw clip); default equipTime.
	drawTime: number?,
	range: number,
	falloff: { FalloffStep }?, -- nil = no falloff
	spread: SpreadStats,
	recoil: Recoil,
	adsFov: number,
	adsTime: number,
	-- set by Shared/GunLevels.apply on a levelled copy (nil = the base config, level 1)
	gunLevel: number?,
	moveMultiplier: number,
	adsMoveMultiplier: number,
	penetration: Penetration,
	pierceCharacters: boolean?,
	suppressed: boolean?,
	muzzleDevice: boolean?, -- brake/compensator: a grey puff, no flare (like suppressed)
	melee: MeleeStats?,
	-- Row of Config/Combat MOVE_PENALTY (default: the gun's class).
	moveClass: string?,
	noAds: boolean?, -- akimbo guns
	-- Models to hold: by default the model named like the id. Akimbo guns hold two.
	models: { right: string, left: string? }?,
	-- Sounds live in Config/GunSounds (one entry per gun id).
	-- Viewmodel placement at the hip, camera space: long guns put their sight
	-- height at this point at their grip's depth; sidearms, melee and akimbo guns
	-- put their grip here. Optional cant in degrees (default none: the barrel
	-- points straight down the view).
	viewmodelOffset: Vector3,
	viewmodelRotation: Vector3?,
	viewmodelScale: number?, -- default Viewmodel.SCALE
	hipShift: Vector3?, -- default Viewmodel.HIP_SHIFT (added to viewmodelOffset at the hip)
	viewmodelKick: number?, -- first-person kick multiplier on each shot (default 1)
	-- Extra camera-space lift per track slot ("Reload", "Inspect", "Equip"),
	-- eased in and out: e.g. a bullpup raised and pushed out so its reload reads.
	trackLift: { [string]: { pos: Vector3, rot: Vector3? } }?,
	-- Shell-by-shell loading: the hand that feeds each round (default by the
	-- gate's side; the Marshal's right hand loads its side gate).
	shellHand: ("Right" | "Left")?,
	-- Long guns: a gun-space nudge for the support hand from
	-- Viewmodel.RIFLE_LEFT_HAND (e.g. a mag close ahead of the handguard).
	leftHandOffset: Vector3?,
	-- Sight picture: camera-to-AimPoint distance (default Viewmodel.ADS_DISTANCE),
	-- a camera-space nudge, and parts faded out while aiming so they don't block the sight.
	adsDistance: number?,
	adsOffset: Vector3?,
	adsHide: { string }?,
	adsReticle: Reticle?,
	scope: Scope?,
	tracerColor: Color3,
}

-- Remote payloads ----------------------------------------------------------

export type HitClaim = {
	part: BasePart,
	position: Vector3,
	pellet: number,
}

-- `level`: the gun level the server built the slot at (Shared/GunLevels; nil = 1): the client builds the same config
export type WeaponSlotState = { id: string, ammo: number, reserve: number?, level: number? }

export type WeaponState = {
	slots: { [Slot]: WeaponSlotState },
	bodyId: number?, -- identifies the character whose armed state this describes
	equipped: Slot?,
	seedBase: number, -- spread seeds come from this + the shot counter
	shotIndex: number, -- last shot counter the server accepted
	resync: boolean?, -- take shotIndex as it is, even if it's lower than yours
	-- Only this much more reserve for these slots, everything else left to your own count (WeaponService.addReserve)
	reserveAdd: { [Slot]: number }?,
}

export type HitConfirm = {
	damage: number,
	zone: HitZone,
	killed: boolean,
	position: Vector3,
	blocked: boolean?, -- a damage guard took it all (a Barrier, a Ghost dash)
	source: string?, -- the Mod id when a Mod dealt it (nil: a gun or the knife); server-set
	victim: Model?, -- who was hit (nil on the client when it isn't streamed in)
}

return nil
