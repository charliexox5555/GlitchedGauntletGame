--!strict
-- AI bots (vault/01 Design/Bots.md). Difficulty profiles and behaviour
-- tuning; starting values from the 2026-11-04 research pass, tune in
-- playtests. Replicated (nothing secret): the server owns every decision.

export type Profile = {
	perception: {
		reaction: number, -- seconds an enemy must be in sight before the bot reacts
		hearing: number, -- studs: gunshots inside this give a rough position
		memory: number, -- seconds it keeps hunting a last-known position
		fov: number, -- degrees: vision cone (full width)
	},
	aim: {
		aimSmooth: number, -- seconds: the aim spring's lag (lower = snappier)
		errorStart: number, -- degrees of aim error on a fresh target
		errorFloor: number, -- degrees it settles toward while tracking
		errorSettle: number, -- seconds (time constant) for the error to settle
		trackLag: number, -- seconds behind the target's real position it aims (strafing beats it)
		firstMisses: number, -- shots at a fresh target that miss on purpose (a fair warning)
		maxHitsPerSec: number, -- damage per second a target can take from bots of this level, in rifle hits (HIT_DAMAGE)
		easeLowHealth: number, -- aim error multiplier on a target below LOW_HEALTH
		headChance: number, -- chance per target pick to aim at the head
		recoilControl: number, -- share of recoil kick it pulls back down (0..1)
		scopeHold: number, -- seconds a scoped gun stays on a target before it shoots
	},
	tactics: {
		aggression: number, -- 0..1: how readily it pushes instead of holding
		coverHealth: number, -- health + shield share that favors breaking contact
		coverPatience: number, -- seconds behind cover before re-peeking
		flankChance: number, -- biases the round's opening style toward flanking
		swapChance: number, -- chance per check that it swaps to the gun that suits the range (GUN_SWAP)
	},
	mods: {
		abilityUse: number, -- 0..1: chance a true "when to use" rule casts this think
		interval: number, -- seconds between utility evaluations
		minScore: number, -- minimum score to commit a charge
	},
	movement: {
		strafePause: number, -- chance to pause a strafe leg to shoot
		strafeLeg: number, -- strafe leg length x this (longer = easier to track)
		slideChance: number, -- chance to slide when entering a clear fight
		slideJumpChance: number, -- chance to chain a jump out of a slide
		zoneLead: number, -- seconds of lead time before rotating for the boundary
	},
}

-- Competitive but beatable is Normal. All levels use the same health,
-- movement and combat rules. Hard punishes sustained exposure while still
-- using delayed vision and aim with error.
local profiles: { [string]: Profile } = {
	Easy = {
		perception = {
			reaction = 0.42,
			hearing = 55,
			memory = 5.5,
			fov = 120,
		},
		aim = {
			aimSmooth = 0.18,
			errorStart = 5.5,
			errorFloor = 1.6,
			errorSettle = 0.45,
			trackLag = 0.16,
			firstMisses = 1,
			maxHitsPerSec = 2,
			easeLowHealth = 1.3,
			headChance = 0.06,
			recoilControl = 0.65,
			scopeHold = 0.65,
		},
		tactics = {
			aggression = 0.58,
			coverHealth = 0.24,
			coverPatience = 0.65,
			flankChance = 0.25,
			swapChance = 0.45,
		},
		mods = {
			abilityUse = 0.35,
			interval = 1.8,
			minScore = 0.68,
		},
		movement = {
			strafePause = 0.28,
			strafeLeg = 1.25,
			slideChance = 0.20,
			slideJumpChance = 0,
			zoneLead = 1.15,
		},
	},
	Normal = {
		perception = {
			reaction = 0.30,
			hearing = 50,
			memory = 5,
			fov = 140,
		},
		aim = {
			aimSmooth = 0.13,
			errorStart = 4.8,
			errorFloor = 1.2,
			errorSettle = 0.34,
			trackLag = 0.12,
			firstMisses = 0,
			maxHitsPerSec = 3,
			easeLowHealth = 1.15,
			headChance = 0.15,
			recoilControl = 0.78,
			scopeHold = 0.45,
		},
		tactics = {
			aggression = 0.68,
			coverHealth = 0.28,
			coverPatience = 0.55,
			flankChance = 0.55,
			swapChance = 0.7,
		},
		mods = {
			abilityUse = 0.6,
			interval = 1.15,
			minScore = 0.55,
		},
		movement = {
			strafePause = 0.15,
			strafeLeg = 1,
			slideChance = 0.55,
			slideJumpChance = 0.15,
			zoneLead = 1.5,
		},
	},
	Hard = {
		perception = {
			reaction = 0.18,
			hearing = 65,
			memory = 8,
			fov = 150,
		},
		aim = {
			aimSmooth = 0.095,
			errorStart = 3.4,
			errorFloor = 0.85,
			errorSettle = 0.22,
			trackLag = 0.08,
			firstMisses = 0,
			maxHitsPerSec = 5,
			easeLowHealth = 1,
			headChance = 0.42,
			recoilControl = 0.92,
			scopeHold = 0.28,
		},
		tactics = {
			aggression = 0.86,
			coverHealth = 0.32,
			coverPatience = 0.40,
			flankChance = 0.8,
			swapChance = 0.95,
		},
		mods = {
			abilityUse = 0.92,
			interval = 0.6,
			minScore = 0.64,
		},
		movement = {
			strafePause = 0.08,
			strafeLeg = 1,
			slideChance = 0.8,
			slideJumpChance = 0.35,
			zoneLead = 2,
		},
	},
}

-- Beyond Hard, for the owner's admin panel (owner 2026-11-22: "even past hard ... ultra hard").
-- Not used by matchmaking. Reaction can't go under REACTION_FLOOR (0.15 s) whatever the profile says.
profiles.Insane = {
	perception = { reaction = 0.16, hearing = 80, memory = 10, fov = 170 },
	aim = {
		aimSmooth = 0.07,
		errorStart = 2.2,
		errorFloor = 0.5,
		errorSettle = 0.15,
		trackLag = 0.04,
		firstMisses = 0,
		maxHitsPerSec = 8,
		easeLowHealth = 1,
		headChance = 0.55,
		recoilControl = 0.97,
		scopeHold = 0.2,
	},
	tactics = {
		aggression = 0.92,
		coverHealth = 0.5,
		coverPatience = 0.35,
		flankChance = 0.85,
		swapChance = 1,
	},
	mods = { abilityUse = 0.96, interval = 0.45, minScore = 0.6 },
	movement = {
		strafePause = 0.05,
		strafeLeg = 1,
		slideChance = 0.88,
		slideJumpChance = 0.5,
		zoneLead = 2.2,
	},
}
profiles.Ultra = {
	perception = { reaction = 0.15, hearing = 100, memory = 14, fov = 200 },
	aim = {
		aimSmooth = 0.045,
		errorStart = 1.2,
		errorFloor = 0.2,
		errorSettle = 0.09,
		trackLag = 0.01,
		firstMisses = 0,
		maxHitsPerSec = 15,
		easeLowHealth = 0.9,
		headChance = 0.75,
		recoilControl = 1,
		scopeHold = 0.12,
	},
	tactics = {
		aggression = 1,
		coverHealth = 0.5,
		coverPatience = 0.25,
		flankChance = 0.9,
		swapChance = 1,
	},
	mods = { abilityUse = 1, interval = 0.3, minScore = 0.55 },
	movement = {
		strafePause = 0.02,
		strafeLeg = 1,
		slideChance = 0.95,
		slideJumpChance = 0.65,
		zoneLead = 2.5,
	},
}

-- Rookie: onboarding matches only (AUTO.onboarding; owner 2026-11-25, 17% of new players quit during match 1's
-- first fight). Easy with slower eyes, wider aim and more warning shots, so a new player's first two matches are
-- likely wins while the bots still fight back. Not an admin button.
do
	local easy = profiles.Easy
	profiles.Rookie = {
		perception = table.clone(easy.perception),
		aim = table.clone(easy.aim),
		tactics = table.clone(easy.tactics),
		mods = table.clone(easy.mods),
		movement = table.clone(easy.movement),
	}
	local r = profiles.Rookie
	r.perception.reaction = 0.6
	r.perception.fov = 100
	r.aim.errorStart = 7
	r.aim.errorFloor = 2.2
	r.aim.firstMisses = 3
	r.aim.maxHitsPerSec = 1.5
	r.aim.headChance = 0.03
	r.aim.recoilControl = 0.5
	r.tactics.aggression = 0.45
	r.mods.abilityUse = 0.25
	r.movement.slideChance = 0.1
	r.aim.scopeHold = 0.8
	r.tactics.swapChance = 0.3
	r.movement.strafeLeg = 1.4
end

-- Gentle: the bottom of the skill ladder (SKILL; owner 2026-11-28, "too hard for some mobile players", a young kid
-- on a phone). It walks at you, pauses to shoot, hits rarely and almost never finishes a fight fast.
profiles.Gentle = {
	perception = { reaction = 0.85, hearing = 40, memory = 4, fov = 90 },
	aim = {
		aimSmooth = 0.26,
		errorStart = 9,
		errorFloor = 3.4,
		errorSettle = 0.7,
		trackLag = 0.24,
		firstMisses = 4,
		maxHitsPerSec = 0.9,
		easeLowHealth = 1.5,
		headChance = 0.01,
		recoilControl = 0.4,
		scopeHold = 1.1,
	},
	tactics = {
		aggression = 0.4,
		coverHealth = 0.1,
		coverPatience = 0.8,
		flankChance = 0.15,
		swapChance = 0.2,
	},
	mods = { abilityUse = 0.12, interval = 2.4, minScore = 0.75 },
	movement = {
		strafePause = 0.5,
		strafeLeg = 1.6,
		slideChance = 0.04,
		slideJumpChance = 0,
		zoneLead = 1.15,
	},
}

-- Easiest to hardest (the admin panel's buttons).
local ORDER = { "Easy", "Normal", "Hard", "Insane", "Ultra" }

return table.freeze({
	ARENA_LOOKS = table.freeze({ perPlayer = 6, backups = 4 }),
	PROFILES = profiles,
	ORDER = table.freeze(ORDER),
	-- Dynamic difficulty (Bots/AutoDifficulty, Bots/SkillTrack; owner 2026-11-28: "look at the performance of a player,
	-- and then get the right bots based off that"; vault/01 Design/Bots.md -> Skill ladder). A bot's level is a number on
	-- `ladder`: 0 = the first name, 1 = the second...; anything between blends the two profiles. A player's skill is on
	-- the same scale: the bot level they do a little better than even against (`target`).
	SKILL = table.freeze({
		ladder = table.freeze({ "Gentle", "Rookie", "Easy", "Normal", "Hard", "Insane" }),
		floor = 0,
		ceiling = 5, -- Insane: a strong PC player only (measured 2026-11-28: a simulated strong player still wins there)
		mobileCeiling = 4, -- mostly phones and tablets: never above Hard
		mobileShare = 0.5,
		beginnerMax = 2, -- Beginner 2v2 never goes above Easy
		-- a new player's first matches (Config/Match ONBOARDING_MATCHES): from Rookie, up to Easy for one who is winning
		-- everything (owner 2026-11-29: "competitive ... they gotta also die a couple times"; was 1.5)
		onboarding = table.freeze({ start = 1, min = 0, max = 2 }),
		-- The starting guess, until the player has a saved skill: account level, device, record.
		prior = table.freeze({
			levels = table.freeze({
				table.freeze({ below = 5, skill = 1.6 }),
				table.freeze({ below = 12, skill = 2.2 }),
				table.freeze({ below = 20, skill = 2.7 }),
			}),
			top = 3.2, -- above every row
			device = table.freeze({ Mobile = -0.7, Console = -0.2 }) :: { [string]: number },
			recordMatches = 5, -- from this many matches the win share counts...
			record = 1, -- ...this much per win share over / under a half
		}),
		-- One round's performance, 0..1 (0.5 = even): what each part is worth.
		weights = table.freeze({ win = 0.4, damage = 0.35, kills = 0.25 }),
		target = 0.56, -- where the bots settle: the player does a little better than even
		-- Between rounds: the recent performance (`recent` = the last round's share of it) past `deadBand` moves the
		-- level by `gain` per 1.0, at most `up` / `down`, and never further than `travel` from the match's start.
		round = table.freeze({
			recent = 0.5,
			deadBand = 0.1,
			gain = 1.4,
			up = 0.35,
			down = 0.45,
			travelNew = 2, -- a player with fewer than `knownAfter` saved matches
			travelKnown = 1.25,
			knownAfter = 4,
		}),
		-- After a match: the saved skill moves toward what the match showed.
		saved = table.freeze({
			gain = 2.4, -- skill per 1.0 of performance over / under `target`
			first = 0.6, -- the first match's share...
			fade = 0.1, -- ...less this each match...
			least = 0.22, -- ...down to this
			minRounds = 2, -- fewer rounds than this say nothing
		}),
		-- A player's bot teammates play at the enemy bots' level, but never under this (a weak player isn't alone).
		allyMin = 1.5,
		persona = 0.2, -- each bot is at most this much easier or harder than the level, so bots differ
	}),
	DIFFICULTY = "Normal", -- a bot made before the match's pick (Bots/AutoDifficulty)

	-- Lobby → Match (vault/05 Production/Overnight 2026-11-04.md → contracts).
	-- "beginner" = Beginner 2v2 (new players; vault/05 Production/Handoff - Onboarding and Bots.md)
	MODES = { ["1v1"] = 1, ["2v2"] = 2, ["3v3"] = 3, beginner = 2 } :: { [string]: number },
	-- Seconds from the first arrival to wait for an absent teleport seat before a bot fills in (20 until 2026-11-22:
	-- a phone teleport can take longer; LihFolk Parties and Group Teleports uses 45).
	JOIN_GRACE = 15,
	JOIN_GRACE_STUDIO = 3,
	-- Seconds a seat that is here may go without its client's ready signal before the match starts anyway (a client
	-- that broke while loading must not hold everyone on the loading screen; it is dealt in when it catches up).
	READY_TIMEOUT = 12,
	READY_TIMEOUT_STUDIO = 15,
	-- Seconds before a match where NO client has sent its ready signal is cancelled and everyone requeued
	-- (MatchPlan.allWaived). A lone player on a phone is "every client": at READY_TIMEOUT (12 s) their match was
	-- cancelled while they were still loading (live log 2026-11-24/25: "match load cancelled 12.5s ... all present
	-- clients timed out waiting for MatchReady"). A client that is here is loading, not broken: give it time.
	ALL_LOADING_TIMEOUT = 45,
	-- Studio with no BotMatch attribute: a lone player still gets one bot.
	STUDIO_SOLO_BOT = true,

	-- Timing. Thinks are staggered so bots don't all think on one frame.
	THINK_RATE = 10, -- decisions per second
	-- Server ms per Heartbeat for every bot together (think + act). Studio
	-- warns past it (LihFolk Script Performance: server scripts under ~5 ms
	-- per heartbeat in total; bots get a fifth of that).
	BUDGET_MS = 1,
	MAX_RAYS_PER_THINK = 6, -- torso and head for up to three opponents
	SIGHT_FRESHNESS = 0.22,

	-- Perception.
	NEAR_SENSE = 8, -- studs: felt even outside the vision cone
	REACQUIRE_WINDOW = 1, -- seconds: re-seeing someone this soon halves the reaction
	REACTION_FLOOR = 0.15, -- seconds: no reaction is ever faster (LihFolk AI Difficulty Tuning)
	TRAIL = 12, -- position samples kept per enemy (at THINK_RATE: 1.2 s, for trackLag)
	HEAR_ERROR = 6, -- studs of noise on a heard position

	-- Choosing goals (utility): a new goal must beat the current one by this,
	-- and a goal is kept at least this long.
	SWITCH_MARGIN = 0.15,
	COMMIT_TIME = 0.6,
	COVER_RADIUS = 9,
	COVER_RETRY = 3.5,
	PEEK_TIME = 0.85,
	HUNT_MEMORY = 3.5,
	MOD_RETRY = 3, -- pause before retrying a Mod whose plan failed at release
	ZONE_MARGIN = 4,
	ZONE_RUN_SPEED = 15, -- conservative travel estimate for the shrinking circle
	TARGET_COMMIT = 0.35, -- brief extra preference for the current threat
	THREAT_NEAR = 12, -- a nearby enemy can override squad focus
	MAX_ON_TARGET = 2, -- above this, favor an available alternative
	SHOT_ATTENTION_TIME = 1.2,
	LOW_HEALTH = 0.3, -- target health share below which aim eases (easeLowHealth)
	FAIR_MISS_ANGLE = 1.5, -- degrees past the target's edge a fair miss goes

	-- Range band by gun class (studs): where it likes to fight.
	RANGE = {
		Sidearm = { 12, 35 },
		SMG = { 8, 28 },
		Shotgun = { 4, 9 },
		Rifle = { 18, 55 },
		Sniper = { 40, 110 },
		MachineGun = { 15, 50 },
		Melee = { 0, 4 },
	} :: { [string]: { number } },
	-- ...and by gun where it differs from its class (Config/Weapons ids).
	RANGE_BY_GUN = {
		Shorty = { 3, 8 }, -- a pocket shotgun
		Stinger = { 6, 22 },
		Spectre = { 8, 30 },
		Bulldog = { 15, 45 },
		Guardian = { 24, 70 },
		Marshal = { 26, 75 },
		Operator = { 40, 110 },
		Sheriff = { 12, 40 },
	} :: { [string]: { number } },
	PELLET_REACH = 1.6, -- shotguns don't shoot past their range band x this

	-- Which guns a bot brings (Bots/BotLoadout; owner 2026-11-28: "not just the Havoc ... have the shotgun and other
	-- guns"). Weights at the bottom and the top of the ladder: weak bots get the forgiving guns.
	GUNS = table.freeze({
		weakAt = 1, -- at this level and under: the first weight
		strongAt = 4, -- at this level and over: the second
		weights = table.freeze({
			Vandal = { 0.8, 1 },
			Spectre = { 1.2, 1 },
			Stinger = { 1.1, 0.9 },
			Bucky = { 1.1, 1.1 },
			Bulldog = { 1, 1 },
			Guardian = { 0.5, 1 },
			Marshal = { 0.3, 1 },
			Phantom = { 0.8, 1 },
			Odin = { 1, 0.9 },
			Operator = { 0, 0.9 },
			Classic = { 1.2, 1 },
			Sheriff = { 0.4, 1 },
			Shorty = { 0.8, 1 },
			Ghost = { 1, 1 },
		}) :: { [string]: { number } },
		default = table.freeze({ 0.5, 0.5 }) :: { number }, -- a gun with no row
		keepWon = 0.5, -- chance it keeps its primary after a round its side won...
		keepLost = 0.2, -- ...and lost
		keepSidearm = 0.5,
		repeatWeight = 0.15, -- a gun it already brought this match
		teammateWeight = 0.3, -- a gun a bot teammate has this round
	}),

	-- Swapping to the gun that suits the fight (Bots/Brain).
	GUN_SWAP = table.freeze({
		better = 10, -- studs: how much further out of its range band the held gun must be than the other one
		every = 2.5, -- seconds between checks
		dryShare = 0.15, -- a magazine under this counts as dry with an enemy inside dryRange
		dryRange = 18, -- studs
		rush = 0.3, -- a shotgun out of range swaps this much less often: it mostly runs at them
		shotgunFlank = 0.25, -- + chance a round opens as a flanker with a shotgun...
		sniperFlank = 0.4, -- ...and x with a sniper (it holds)
	}),
	SCOPE_AIM = 0.9, -- a scoped gun shoots only this far aimed (0..1)...
	SCOPE_POINT_BLANK = 14, -- ...unless the target is this close (studs)
	HIT_DAMAGE = 18, -- damage one `maxHitsPerSec` hit stands for (a rifle body hit)

	-- Movement in a fight.
	STRAFE_MIN = 0.34, -- seconds per strafe leg
	STRAFE_MAX = 0.9,
	MOVE_RESPONSE = 0.065, -- seconds: ramp movement intent before clearance checks
	CROUCH_AT = 40, -- studs: beyond this it may crouch for steadier shots
	CROUCH_CHANCE = 0.35,
	SLIDE_RANGE = { 10, 26 }, -- studs to the target: slide in when sprinting into this
	TEAM_SPACING = 8, -- studs between teammates (soft push apart)
	-- Personal space from enemies (2026-12-03 playtest: bots walked chest-to-chest with their target, a bot tell): inside
	-- `ENEMY_GAP` studs a bot steps back, at up to `ENEMY_GAP_PUSH` times its move over any route it follows. Not for a
	-- bot with a knife out, and a shotgun's band (Shorty 3) still sits outside it.
	ENEMY_GAP = 4.5,
	ENEMY_GAP_PUSH = 1.4,

	-- Navigation (PathfindingService).
	OPENING_JITTER = 4, -- studs of offset sampled once for the whole opening
	OPENING_REPEAT_WEIGHT = 0.3, -- weight applied to the previous round's lane
	AGENT = { radius = 2.5, height = 5, canJump = true, spacing = 4 },
	STEER_EVERY = 0.075,
	STEER_LOOKAHEAD = 4,
	MAX_STEP_DOWN = 5,
	-- Walking up a flight of steps (Bots/Nav canMove): the rise ahead must climb evenly, each half of the
	-- look-ahead rising at most (half length x slope + step) studs (a sheer ledge fails), and the body box,
	-- raised by (rise - clearance) studs to ride the steps (its bottom 1.7 studs over the feet), must clear it.
	STAIRS = table.freeze({ minRise = 0.4, slope = 0.75, step = 0.3, clearance = 1.3 }),
	-- Every step toward the goal blocked (a corner of an obstacle): a wide step out, then a new route (Nav.avoid).
	ESCAPE = table.freeze({
		after = 0.3, -- seconds blocked before it
		hold = 0.55, -- seconds it keeps that step
		reach = 4, -- studs of room it looks for (half of that if there is none)
	}),
	SLIDE_CLEARANCE = 10,
	REPATH_EVERY = 0.8, -- seconds between path computes at most
	REPATH_MOVE = 3, -- studs the goal must move to force a recompute (at least)...
	REPATH_SHARE = 0.2, -- ...or this share of the distance left (LihFolk Pathfinding)
	PROGRESS_WINDOW = 1.5, -- seconds without getting 1 stud closer to the waypoint = stuck
	WAYPOINT_REACHED = 1.4,
	STUCK_CHECK = 0.5, -- seconds between stuck samples
	STUCK_DISTANCE = 1, -- studs moved below which a sample counts as stuck
	ROAM_RETRY = 9, -- don't retry a patrol point that just stalled

	-- The stuck watchdog (Services/BotService, vault/05 Production/Playtests/2026-11-27 Bot Fixes.md): a live
	-- bot that asks to move but stays put, or whose body stops following its aim, is recovered and logged.
	WATCHDOG = table.freeze({
		check = 0.5, -- seconds between samples
		moveAfter = 4, -- seconds of asking to move without covering `moveStuds`
		moveStuds = 2, -- studs it has to cover in that window
		turnAfter = 1.5, -- seconds the body's yaw may lag the bot's aim by more than `turnDegrees`
		turnDegrees = 35,
		cooldown = 3, -- seconds after a recovery before the next one
		errorLogEvery = 10, -- seconds between repeated error lines for the same bot
	}),

	-- Firing discipline.
	FIRE_CONE_SLACK = 2.2, -- fires when aim error is under (gun cone + this) degrees
	TAP_RANGE = 45, -- studs: beyond this auto guns fire short bursts
	BURST_SHOTS = { 3, 6 },
	BURST_REST = { 0.18, 0.35 },
	TRIGGER_DELAY = { 0.04, 0.12 }, -- seconds between "on target" and the first shot
	AIM_TURN_SPEED = 480, -- degrees per second, including when swapping targets

	-- Bot-only escalation (Services/BotService): when every real player in a round is dead
	-- and bots remain on both teams, weaker bots ramp up cleanly after `grace` seconds so
	-- spectators aren't stuck watching slow bot-vs-bot stalemates.
	BOT_DUEL = table.freeze({
		grace = 0.5, -- seconds before ramping begins
		ramp = 3.5, -- seconds to reach full target stats
		seekJitter = 12, -- studs of offset when hunting an unseen enemy bot
		target = table.freeze({
			perception = table.freeze({ reaction = 0.22, hearing = 90, memory = 10, fov = 165 }),
			aim = table.freeze({
				aimSmooth = 0.12,
				errorStart = 4.0,
				errorFloor = 1.1,
				errorSettle = 0.28,
				trackLag = 0.10,
				firstMisses = 0,
				maxHitsPerSec = 4,
				easeLowHealth = 1.0,
				headChance = 0.25,
				recoilControl = 0.85,
				scopeHold = 0.35,
			}),
			tactics = table.freeze({
				aggression = 0.88,
				coverHealth = 0.14,
				coverPatience = 0.40,
				flankChance = 0.70,
				swapChance = 0.8,
			}),
			mods = table.freeze({ abilityUse = 0.75, interval = 0.80, minScore = 0.55 }),
			movement = table.freeze({
				strafePause = 0.12,
				strafeLeg = 1,
				slideChance = 0.65,
				slideJumpChance = 0.20,
				zoneLead = 1.5,
			}),
		}) :: Profile,
	}),
})
