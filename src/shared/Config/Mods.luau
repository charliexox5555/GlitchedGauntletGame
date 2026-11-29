--!strict
-- All Mod (ability) data (vault/01 Design/Mods.md, numbers are starting points
-- for playtesting). Code reads stats only through Mods.stats(id, level), which
-- resolves L1 → A2 → A3 (or B2 → B3, G2 → G3): each level lists only what
-- changes. Behaviour switches (e.g. `behaviour = "Slam"`) are how later
-- levels change what a Mod does; each Mod module dispatches on them. The
-- upgrade paths: vault/01 Design/Abilities/Upgrade Paths.md (2026-11-03).
--
-- Slots follow draft order (vault/01 Design/Loadout and Power Deck.md, 2026-11-26): a match's 1st power
-- goes on slot 1 (Q), the 2nd on slot 2 (E), the 3rd on slot 3 (T); players rebind the slots in Settings
-- (kMod1-3). No power owns a key. `free`: in every draft without being owned or equipped (none since the
-- power deck: every save owns STARTER_DECK, the rest are unlocks). `paths`: path A, path B and the glitch path.
--
-- Charges (vault/01 Design/Abilities/00 Abilities.md → Charges): every L1 has
-- `charges`, how many uses a round starts with (RoundService refills them:
-- ModService.refillCharges), and `cooldown`, the seconds one spent charge
-- takes to come back; 0 = no recharge, it's gone until the next round. The
-- dev panel's "Test mode: unlimited charges" makes casting free.
--
-- Shared by the server (authoritative) and the client (HUD, previews):
-- nothing secret here, and the server never trusts a client-sent number.

local Types = require(script.Parent.Parent.Mods.Types)

type ModDef = Types.ModDef

local defs: { [string]: ModDef } = {
	Dash = {
		id = "Dash",
		name = "Dash",
		free = false,
		role = "Mobility",
		paths = { A = "Long Dash", B = "Ghost", G = "Desync" },
		block = "Dash",
		activation = "Instant",
		authority = "Simulation",
		icon = "rbxassetid://140468016168978", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "»",
		hint = {},
		levels = {
			L1 = {
				note = "Dash 16 studs in your move direction",
				cooldown = 0, -- Dash: 1 per round, no recharge
				charges = 1,
				-- 16 (was 12; owner 2026-11-15: a quick dodge that earns its slot
				-- beside sliding). Trial 12 / 16 / 18 at the same 0.15 s: the gun
				-- is back at the same moment for all three (+0.23 s), 18 mostly
				-- bought more wall stops in a lane (vault/05 Production/Ability
				-- Rework 2026-11-15.md → Dash trial). Open to the owner's feel check.
				distance = 16,
				duration = 0.15, -- seconds the dash lasts
				exitSpeed = 22, -- horizontal speed kept when the dash ends
				radius = 1.4, -- spherecast radius: stops short of walls
				fireDelay = 0.1, -- the gun is down while dashing and this long after
				focusWindow = 0.6, -- Dash Focus: the first shot this soon after has no move/air spread
			},
			-- Long Dash keeps its +6 steps over the new L1.
			A2 = { note = "Long Dash: dash 22 studs (was 16) at the same speed", distance = 22 },
			A3 = {
				note = "Long Dash: dash 28 studs at the same speed, plus 2 charges per round",
				card = "DISTANCE 22 → 28 STUDS · 2 CHARGES",
				distance = 28,
				charges = 2,
			},
			B2 = {
				note = "Ghost: turn ghostly and block all hits for 0.35 s from cast",
				card = "BULLETPROOF FOR 0.35 S",
				dodgeWindow = 0.35, -- seconds from the press: every hit on you is blocked
				ghostAlpha = 0.55, -- how see-through everyone sees you meanwhile (0..1)
			},
			B3 = {
				note = "Ghost: vanish for 1 s after dashing (faint shimmer up close), plus 2 charges",
				card = "CLOAK 1 S · 2 CHARGES",
				cloakAfter = 1, -- seconds after the dash ends
				cloakShimmer = 10, -- enemies this close still see a shimmer
				cloakAlpha = 0.95, -- how see-through enemies further away see you
				cloakShimmerAlpha = 0.75, -- ... and close enemies (it flickers around this)
				cloakAllyAlpha = 0.5, -- ... and your team
				charges = 2,
			},
			G2 = {
				note = "Desync: 2 charges, 20-stud dash, leaves a running decoy for 2.2 s",
				card = "2 CHARGES · 20 STUDS · DECOY 2.2 S",
				behaviour = "Desync",
				decoyTime = 2.2, -- seconds the decoy runs before it glitches out
				decoyMinSpeed = 16, -- its run speed: yours before the dash, kept in this range
				decoyMaxSpeed = 22,
				distance = 20,
				charges = 2,
				fireDelay = 0.12,
			},
			G3 = {
				note = "Desync: decoy fires fake shots while you vanish for 2.5 s",
				card = "DECOY SHOOTS · VANISH 2.5 S",
				decoyTime = 2.5,
				decoyFires = true,
				decoyShotRange = 150, -- it shoots at the nearest enemy this close, in sight
				decoyShotDelay = 0.2, -- seconds after the dash before the first fake shot
				decoyShotMinGap = 0.12, -- never faster than this, whatever the gun
				decoyShotSpread = 2.5, -- degrees: the fake shots miss a little
				decoyCloak = true, -- you're invisible for decoyTime from the press
				cloakShimmer = 10,
				cloakAlpha = 0.95,
				cloakShimmerAlpha = 0.75,
				cloakAllyAlpha = 0.5,
			},
		},
	},
	Updraft = {
		id = "Updraft",
		name = "Updraft",
		free = false,
		role = "Mobility",
		-- Upgrade Paths.md calls them Height / Charges / Slam.
		paths = { A = "High Rise", B = "Second Wind", G = "Crash Down" },
		block = "Launch",
		activation = "Instant",
		authority = "Simulation",
		icon = "rbxassetid://109401404845816", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "^",
		hint = {},
		levels = {
			L1 = {
				note = "Launch straight up ~16 studs (works mid-air)",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				peak = 16, -- studs above where you used it (speed from Workspace.Gravity)
				maxCarry = 24, -- most running speed carried into the air (a slide-jump's)
				gunDown = 0.22, -- seconds the gun is down after the launch (the cost, not height-scaled)
			},
			A2 = { note = "High Rise: launch 50% higher (21 studs)", peak = 21 },
			A3 = { note = "High Rise: launch twice as high (28 studs)", peak = 28 },
			B2 = { note = "Second Wind: 2 Updraft charges every round", charges = 2 },
			B3 = { note = "Second Wind: 3 Updraft charges every round", charges = 3 },
			G2 = {
				-- Owner 2026-11-15: a second press of the Updraft key, not Crouch.
				note = "Crash Down: press again mid-air to slam for 55 damage + Hinder in 11 studs",
				card = "SLAM 55 DMG + HINDER · 11 STUDS",
				behaviour = "Slam",
				slamDamage = 55, -- enemies in sight of the landing (no self or team damage)
				slamRadius = 11, -- studs from your root where you land
				slamHinder = 0.8,
				slamSpeed = 90, -- studs/s down
				slamCarry = 16, -- most horizontal studs/s the dive keeps (walk speed: a nudge, not a glide)
				slamArm = 0.15, -- seconds after the launch before a slam starts (a press waits)
			},
			G3 = {
				note = "Crash Down: 75 slam damage, 1.5 s Hinder in 13 studs, and 2 charges",
				card = "SLAM 75 DMG + 1.5 S HINDER · 2 CHARGES",
				slamDamage = 75,
				slamRadius = 13,
				slamHinder = 1.5, -- seconds of Hinder on everyone it hits
				charges = 2,
			},
		},
	},
	Molly = {
		id = "Molly",
		name = "Molly",
		free = false,
		role = "Damage",
		paths = { A = "Recharge", B = "Bigger Fire", G = "Fork Fire" },
		block = "Projectile",
		activation = "HeldThrow",
		authority = "Server",
		icon = "rbxassetid://115604306101761", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "●",
		hint = { primary = "Throw", alt = "Lob" },
		quickCast = "Primary",
		levels = {
			L1 = {
				note = "Incendiary: a 9-stud fire patch for 4 s, 52 damage/s",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				throwSpeed = 88, -- LMB, overhand: ~82 studs at most on flat ground (was 72: ~54)
				lobSpeed = 24, -- RMB, underhand: a few studs in front of you
				throwLift = 0.12, -- added to the aim's up component before scaling
				lobLift = 0.3,
				gravity = 100, -- studs/s², lighter than the world's for readable arcs
				bounces = 4, -- wall bounces (it bursts on the first floor it touches)
				restitution = 0.45, -- speed kept on a wall bounce
				friction = 0.7, -- along-surface speed kept on a wall bounce
				size = 0.3, -- projectile radius
				dropTime = 1.3, -- seconds in the air before it drops straight down (was 0.9)
				maxFlight = 4, -- seconds simulated; still flying then = no fire
				radius = 9, -- fire patch (studs)
				height = 5, -- studs above the floor the fire reaches
				duration = 4,
				dps = 52, -- to enemies; FRIENDLY_FIRE of it to you and your team
				tick = 0.25,
			},
			-- Recharge / Bigger Fire are numbers only (Mods/Charges, Util/MollyFx
			-- scales the fire's look and sound to `radius` and `duration`).
			A2 = { note = "Recharge: used Molly comes back after 15 s", cooldown = 15 },
			A3 = { note = "Recharge: Molly comes back after just 10 s", cooldown = 10 },
			B2 = { note = "Bigger Fire: fire patch expands to 12 studs", radius = 12 },
			B3 = {
				note = "Bigger Fire: 14-stud fire patch that burns for 6 s",
				card = "RADIUS 12 → 14 STUDS · DURATION 4 → 6 S",
				radius = 14,
				duration = 6,
			},
			-- Fork Fire (Mods/Molly → Fork): no big fire; where the canister comes
			-- to rest it splits into `forks` bomblets (server RNG) that scatter,
			-- hop off the floor and burst into small fires (same dps / duration).
			G2 = {
				note = "Fork Fire: splits into 4 bouncing 6.5-stud firebombs",
				card = "4 BOUNCING FIREBOMBS · 6.5 STUDS",
				behaviour = "Fork",
				forks = 4,
				forkRadius = 6.5,
				forkSpeed = 30, -- studs/s the bomblets scatter at
				forkSpeedJitter = 0.25, -- each one's speed is ± this share of forkSpeed
				forkLift = 0.8, -- up component of the scatter (before scaling), ± forkLiftJitter
				forkLiftJitter = 0.3,
				forkHops = 1, -- floor bounces before a bomblet bursts
				forkBounces = 2, -- wall bounces
				forkSize = 0.25, -- bomblet radius
				forkFlight = 2.5, -- seconds simulated; still flying then = no fire
				selfFire = 0.5, -- share of the damage to you and your team
			},
			-- `hops`: the canister skips off the floor this many times before it
			-- splits (the "bounces once more"); `bounces` 5 is one more wall bounce.
			G3 = {
				note = "Fork Fire: 2 charges, splits into 6 firebombs and hops once first",
				card = "6 FIREBOMBS · 2 CHARGES · +1 BOUNCE",
				forks = 6,
				forkRadius = 7,
				charges = 2,
				bounces = 5,
				hops = 1,
			},
		},
	},
	Firewall = {
		id = "Firewall",
		name = "Firewall",
		free = false,
		role = "Control",
		paths = { A = "Short Wall", B = "Long Wall", G = "Frost Wall" },
		block = "Wall",
		activation = "HeldSteer",
		authority = "Server",
		icon = "rbxassetid://75501045250826", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "▮",
		hint = { primary = "Tap: straight · Hold: curve", alt = "Straight" },
		quickCast = "Alt",
		levels = {
			L1 = {
				note = "Steerable fire wall, 40 x 10: blocks vision, 30 damage/s",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				speed = 40, -- studs/s it builds forward
				maxLength = 40,
				turnRate = 110, -- degrees/s it may curve while you steer
				height = 10, -- fully blocks sight
				thickness = 1.5,
				segment = 4, -- studs per wall piece (the server's parts)
				duration = 6, -- seconds after it finishes building
				dps = 30, -- to enemies; FRIENDLY_FIRE of it to your team; none to you
				tick = 0.25,
			},
			A2 = {
				note = "Short Wall: shorter 20-stud wall that recharges after 15 s",
				card = "LENGTH 40 → 20 STUDS · RECHARGE 15 S",
				cooldown = 15,
				maxLength = 20,
			},
			A3 = { note = "Short Wall: recharges after just 6 s", cooldown = 6 },
			B2 = { note = "Long Wall: extends 50% farther to 60 studs", maxLength = 60 },
			B3 = { note = "Long Wall: 2 long walls per round", charges = 2 },
			-- Ice instead of fire (Services/ModWalls, Util/FrostWallFx).
			G2 = {
				note = "Frost Wall: 60-stud ice wall for 8 s; Hinders touching enemies 2.5 s",
				card = "60-STUD ICE WALL (8 S) · HINDER 2.5 S",
				behaviour = "Frost",
				hinder = 2.5, -- seconds of Hinder (Config/StatusEffects), refreshed while they touch it
				duration = 8,
				maxLength = 60,
			},
			G3 = {
				note = "Frost Wall: 2 Frost Walls per round, 3.5 s Hinder",
				card = "2 FROST WALLS · HINDER 3.5 S",
				charges = 2,
				hinder = 3.5,
			},
		},
	},
	Frost = {
		id = "Frost",
		name = "Frost",
		free = false,
		role = "Control",
		paths = { A = "Stockpile", B = "Big Burst", G = "Freeze Frame" },
		block = "Projectile",
		activation = "HeldThrow",
		authority = "Server",
		icon = "rbxassetid://104088410327059", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "❄",
		hint = { primary = "Throw", alt = "Lob" },
		quickCast = "Primary",
		levels = {
			L1 = {
				note = "Frost burst: everyone within 11 studs is Hindered for 3.5 s",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				throwSpeed = 108, -- LMB, javelin: flatter and faster than the Molly, ~115 studs at most (was 92: ~74)
				lobSpeed = 24, -- RMB, underhand
				throwLift = 0.06,
				lobLift = 0.3,
				gravity = 100,
				bounces = 4, -- wall bounces (it bursts on the first floor it touches)
				restitution = 0.45,
				friction = 0.7,
				size = 0.3,
				dropTime = 1.3, -- seconds in the air before it drops straight down (was 0.9)
				maxFlight = 4, -- still flying then: no burst
				radius = 11,
				hinder = 3.5, -- seconds of Hinder (Config/StatusEffects)
			},
			A2 = { note = "Stockpile: 2 Frost canisters per round", charges = 2 },
			A3 = { note = "Stockpile: 3 Frost canisters per round", charges = 3 },
			B2 = { note = "Big Burst: 14-stud burst radius (double the area)", radius = 14 },
			B3 = { note = "Big Burst: 17-stud burst radius (triple the area)", radius = 17 },
			G2 = {
				note = "Freeze Frame: freezes everyone in 12 studs solid for 1.8 s",
				card = "FREEZE SOLID 1.8 S · 12 STUDS",
				behaviour = "Freeze", -- Frozen (Config/StatusEffects) instead of Hinder
				radius = 12,
				freeze = 1.8, -- seconds frozen
			},
			G3 = {
				note = "Freeze Frame: 2 charges, freezes 14 studs solid for 2.6 s",
				card = "FREEZE 2.6 S · 14 STUDS · 2 CHARGES",
				radius = 14,
				freeze = 2.6,
				charges = 2,
			},
		},
	},
	Recon = {
		id = "Recon",
		name = "Recon",
		free = false,
		role = "Info",
		paths = { A = "Recharge", B = "More Pulses", G = "Ping Spike" },
		block = "Reveal",
		activation = "HeldCharge",
		authority = "Server",
		icon = "rbxassetid://72076959811852", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "◉",
		hint = { primary = "Hold: charge", alt = "Bounces" },
		levels = {
			L1 = {
				note = "Recon dart: sticks, pulses twice, reveals enemies (40 studs, 20 s cd)",
				cooldown = 20, -- 1 charge, back 20 s after use
				charges = 1,
				chargeTime = 0.65, -- seconds of LMB to full power
				minSpeed = 75, -- a tap
				maxSpeed = 130, -- full charge
				lift = 0.04, -- added to the aim's up component (a slight arc)
				gravity = 45,
				size = 0.15,
				restitution = 0.85, -- a dart keeps most of its speed off a wall
				friction = 0.9,
				maxBounces = 2,
				maxFlight = 3,
				pulseDelay = 0.5, -- first pulse after sticking
				pulseGap = 1.5,
				pulses = 2,
				radius = 40, -- reveal range (enemies the dart can see)
				reveal = 2.5, -- seconds the outline lasts
				hp = 1, -- any bullet destroys it
			},
			-- Upgrades (Upgrade Paths.md → 6. Recon; built in Mods/Recon and
			-- client Util/UpgradeFx/Recon). The dart lives pulseDelay +
			-- pulseGap * (pulses - 1) + 0.6 s, so More Pulses keeps it up longer.
			A2 = { note = "Recharge: dart recharges in 14 s (was 20 s)", cooldown = 14 },
			A3 = { note = "Recharge: dart recharges in just 8 s", cooldown = 8 },
			B2 = {
				note = "More Pulses: pulses 3 times (1.5 s apart) and stays active longer",
				pulses = 3,
			},
			B3 = {
				note = "More Pulses: pulses 5 times (1.5 s apart) for long area recon",
				pulses = 5,
			},
			-- Spike: one pulse `pulseDelay` after sticking, every enemy within
			-- `radius`, no line-of-sight check (it can still be shot down first).
			G2 = {
				note = "Ping Spike: reveals all enemies in 80 studs through walls for 5 s (+15% dmg)",
				card = "80-STUD WALLHACK (5 S) · +15% DMG",
				behaviour = "Spike",
				radius = 80,
				reveal = 5,
				pulses = 1,
				bonusDamage = 0.15,
			},
			-- The caster's damage (guns and Mods) to enemies it revealed, while
			-- the reveal lasts.
			G3 = {
				note = "Ping Spike: +30% damage to revealed enemies, 15 s recharge",
				card = "+30% DMG TO REVEALED · 15 S CD",
				bonusDamage = 0.30,
				cooldown = 15,
			},
		},
	},
	HealOrb = {
		id = "HealOrb",
		name = "Heal Orb",
		free = false,
		role = "Sustain",
		paths = { A = "Charges", B = "Long Heal", G = "Barrier" },
		block = "Target",
		activation = "HeldTarget",
		authority = "Server",
		icon = "rbxassetid://133509365622988", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "+",
		hint = { primary = "Heal ally", alt = "Heal self" },
		quickCast = "Alt",
		levels = {
			L1 = {
				note = "Heal orb: an ally 60 HP over 3 s, or yourself 45 HP",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				heal = 60, -- to an ally
				selfHeal = 45, -- to yourself
				duration = 3, -- seconds the heal runs (it keeps going under fire)
				range = 30,
				aimAngle = 18, -- degrees from the crosshair an ally may be
			},
			A2 = { note = "Charges: 2 Heal Orbs per round", charges = 2 },
			A3 = { note = "Charges: 3 Heal Orbs per round", charges = 3 },
			B2 = {
				note = "Long Heal: twice as long (6 s) — 120 HP to an ally, 60 HP to yourself",
				card = "HEAL 60 → 120 HP · 6 S",
				duration = 6,
				heal = 120,
				selfHeal = 60,
			},
			B3 = {
				note = "Long Heal: 3x longer (9 s) — 180 HP to an ally, 90 HP to yourself",
				card = "HEAL 120 → 180 HP · 9 S",
				duration = 9,
				heal = 180,
				selfHeal = 90,
			},
			G2 = {
				-- No heal: a hex bubble on the target that takes whole enemy hits
				-- (Mods/HealOrb). Lasts until used up, death or the next round.
				note = "Barrier: hex bubble (usable at full HP) blocks the next 2 enemy hits",
				card = "HEX BARRIER · BLOCKS 2 HITS",
				behaviour = "Barrier",
				barrierHits = 2,
			},
			G3 = {
				note = "Barrier: blocks 3 enemy hits, 2 charges per round",
				card = "BLOCKS 3 HITS · 2 CHARGES",
				barrierHits = 3,
				charges = 2,
			},
		},
	},
	Stim = {
		id = "Stim",
		name = "Stim",
		free = false,
		role = "Team buff",
		paths = { A = "Quick Stims", B = "Strong Stim", G = "Heal Zone" },
		block = "Zone",
		activation = "Instant",
		authority = "Server",
		icon = "rbxassetid://138755716535424", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "⚡",
		hint = {},
		useKind = "Lob", -- third person: the underhand toss
		levels = {
			L1 = {
				note = "Toss a stim beacon: +15% fire & move speed, faster swap/reload",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				radius = 12, -- studs (the zone, around the beacon)
				height = 8, -- studs up from the floor that still count
				duration = 8, -- seconds the zone lasts
				linger = 4, -- seconds you stay Stimmed after leaving it
				tossDistance = 8, -- studs ahead it lands (short of a wall); 5 until 2026-11-16
				tossRelease = 0.2, -- seconds from the press to leaving the hand (StimToss)
				tossTime = 0.4, -- seconds in the air
				deployTime = 0.25, -- seconds from landing to the zone switching on
				tick = 0.1, -- seconds between zone checks
				-- The status the zone gives (Config/StatusEffects); path B
				-- swaps it for "StimStrong" (one or the other, never both).
				status = "Stimmed",
			},
			A2 = {
				note = "Quick Stims: 2 charges; each zone lasts 4 s and lingers 2 s after leaving",
				card = "CHARGES 1 → 2 · DURATION 8 → 4 S",
				charges = 2,
				duration = 4,
				linger = 2,
			},
			A3 = { note = "Quick Stims: 4 charges of the quick 4 s stim zone", charges = 4 },
			B2 = {
				note = "Strong Stim: +25% fire rate & move speed, much faster swaps and reloads",
				card = "BOOST  15 → 25%",
				status = "StimStrong",
			},
			B3 = {
				note = "Strong Stim: zone lasts twice as long (16 s, lingers 4 s after leaving)",
				duration = 16,
			},
			G2 = {
				note = "Heal Zone: heals you and allies 96 HP over 8 s (12 HP/s) in 13 studs",
				card = "HEALS TEAM 96 HP / 8 S · 13 STUDS",
				behaviour = "Heal", -- Mods/Stim: heals friendlies inside instead of a stim
				healPerSecond = 12, -- via ctx.restore each tick (a Heal Orb's heal keeps running)
				radius = 13,
			},
			G3 = {
				note = "Heal Zone: 2 Heal Zones per round at 16 HP/s",
				card = "2 HEAL ZONES · 16 HP/S",
				charges = 2,
				healPerSecond = 16,
			},
		},
	},
	Recall = {
		id = "Recall",
		name = "Recall",
		free = false,
		role = "Escape",
		paths = { A = "Recharge", B = "Long Range", G = "Crash Recovery" },
		block = "Placeable",
		activation = "HeldPlace",
		authority = "Server",
		icon = "rbxassetid://92035047423292", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "↺",
		hint = { primary = "Plant" },
		levels = {
			L1 = {
				note = "Plant an anchor; teleport back from 50 studs (14 s cooldown)",
				cooldown = 14, -- seconds between teleports; the anchor stays (planting is free)
				charges = 1,
				placeRange = 10, -- studs from the head to where it's planted
				size = 1.2, -- the anchor's box across (studs)
				height = 1.6, -- and up
				range = 50, -- studs from the anchor you can teleport from
				windup = 0.45, -- seconds from the press to arriving (no shooting)
				pickupRange = 6, -- studs from the anchor you can pick it up
				pickupHold = 0.5, -- seconds the key is held to pick it up
				roomWidth = 2.5, -- studs: the space a spot needs for you to arrive
				roomHeight = 5,
				hp = 2, -- bullet hits that destroy it
				life = 600, -- seconds (all round, until rounds exist)
			},
			-- Card text (`note`) stays under ~70 characters (the draft cards).
			A2 = { note = "Recharge: teleport recharges in 8 s (was 14 s)", cooldown = 8 },
			A3 = { note = "Recharge: teleport recharges in just 4 s", cooldown = 4 },
			B2 = { note = "Long Range: teleport back from up to 60 studs away", range = 60 },
			B3 = { note = "Long Range: teleport back from up to 80 studs away", range = 80 },
			-- Crash Recovery: a passive on top of the normal Recall (Services/
			-- ModRecall.rescue): once a round, the hit that would kill you within
			-- `range` of your standing anchor pulls you onto it instead, at
			-- `rescueHealth`; the anchor breaks (no charge lost, plant again).
			G2 = {
				note = "Crash Recovery: lethal damage within 60 studs rescues you at 30 HP",
				card = "CHEAT DEATH · RETURN AT 30 HP (60 STUDS)",
				behaviour = "Crash",
				rescueHealth = 30,
				range = 60,
				rescueGrace = 0.25, -- seconds nothing lands after a rescue (the trip; shots already fired)
			},
			G3 = {
				note = "Crash Recovery: rescue pulls you back with 70 HP and 8 s recharge",
				card = "COMEBACK HP 70 · 8 S RECHARGE",
				rescueHealth = 70,
				cooldown = 8,
			},
		},
	},
	-- The free pack (vault/04 Tech/Prompts/2026-11-17 New Abilities (Free Pack).md,
	-- spec locked 2026-11-17; spec notes in vault/01 Design/Abilities/).
	-- Shock Dart: Recon's bow and flight, but the bolt explodes where it lands
	-- (Mods/ShockDart). Damage falls from `damage` at the centre to
	-- `edgeDamage` at `radius`; line of sight from the impact; none to you,
	-- FRIENDLY_FIRE of it to your team.
	-- Smoke (battle pass, free tier 10; vault/01 Design/Abilities/Smoke.md): a held throw like the Molly (same
	-- flight). Where it rests it pops after `popDelay` into a big, solid dome of `radius` for `duration` s, like a
	-- Valorant smoke (owner 2026-11-27: "much larger ... not see-through"), that blocks sight both ways (players,
	-- bots, aim assist and auto shoot: Mods/Blocks/Smoke); bullets pass through.
	Smoke = {
		id = "Smoke",
		name = "Smoke",
		free = false,
		role = "Control",
		paths = { A = "Double Smoke", B = "Long Smoke", G = "Toxic Cloud" },
		block = "Projectile",
		activation = "HeldThrow",
		authority = "Server",
		icon = "rbxassetid://87413779436618", -- ChatGPT icon (art-source/ui/chatgpt/icons/Smoke.png; UI Art Brief (ChatGPT) → Result 2026-11-27)
		glyph = "SM",
		hint = { primary = "Throw", alt = "Lob" },
		quickCast = "Primary",
		levels = {
			L1 = {
				note = "Smoke: a 22-stud dome that blocks sight for 14 s",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				throwSpeed = 84, -- LMB, overhand
				lobSpeed = 24, -- RMB, underhand
				throwLift = 0.12,
				lobLift = 0.3,
				gravity = 100,
				bounces = 4,
				restitution = 0.45,
				friction = 0.7,
				size = 0.3,
				dropTime = 1.3,
				maxFlight = 4, -- still flying then: no smoke
				popDelay = 0.3, -- s from rest to the pop
				radius = 11, -- the dome: 22 studs across (about a Valorant smoke at our scale)
				duration = 14, -- s it stands, growth and fade included
				grow = 0.8, -- s to full size
				fade = 1.5, -- s it thins out at the end (still blocks until the last 0.4 s)
				tick = 0.5, -- Toxic Cloud: how often the smoke checks who's inside
			},
			A2 = {
				note = "Double Smoke: 2 smokes per round",
				card = "2 SMOKES A ROUND",
				charges = 2,
			},
			A3 = { note = "Double Smoke: 3 smokes per round", card = "SMOKES 2 → 3", charges = 3 },
			B2 = {
				note = "Long Smoke: the dome stands for 20 s",
				card = "DURATION 14 → 20 S",
				duration = 20,
			},
			B3 = {
				note = "Long Smoke: a 26-stud dome that stands for 26 s",
				card = "DURATION 20 → 26 S · 22 → 26 STUDS",
				duration = 26,
				radius = 13,
			},
			-- Toxic Cloud (glitched; Mods/Smoke → Toxic): a glitched green-magenta smoke. Enemies inside are Hindered
			-- and burned every `tick`; G3 also shows them to your team while they're inside (you see in, they can't).
			G2 = {
				note = "Toxic Cloud: enemies inside are Hindered and take 18 damage/s",
				card = "HINDER + 18 DMG/S INSIDE",
				behaviour = "Toxic",
				hinder = 1.5, -- s, refreshed every tick they stay in
				dps = 18,
				reveal = false,
			},
			G3 = {
				note = "Toxic Cloud: 2 charges, 28 damage/s, and your team sees enemies inside",
				card = "2 CHARGES · 28 DMG/S · WALLHACK INSIDE",
				dps = 28,
				charges = 2,
				reveal = true,
			},
		},
	},
	-- Electric Shock (battle pass, premium tier 20, LEGENDARY; vault/01 Design/Abilities/Electric Shock.md; owner
	-- 2026-11-27: "a big lightning strike down, like a smite ... an OP utility, but it's fine"). A thrown orb that
	-- latches onto the first enemy it passes within `lockRange`, or, once it lands, any enemy who comes within
	-- `beaconRange` for `beacon` s. A `warning` s marked ring, then a smite on them wherever they are: `damage`,
	-- `hinder` s of Hinder, and `splashDamage` to other enemies within `splashRadius`.
	ElectricShock = {
		id = "ElectricShock",
		name = "Electric Shock",
		free = false,
		role = "Damage",
		paths = { A = "Recharge", B = "Chain Lightning", G = "Storm Call" },
		block = "Projectile",
		activation = "HeldThrow",
		authority = "Server",
		icon = "rbxassetid://117234325736326", -- ChatGPT icon (art-source/ui/chatgpt/icons/ElectricShock.png)
		glyph = "ES",
		hint = { primary = "Throw", alt = "Lob" },
		quickCast = "Primary",
		levels = {
			L1 = {
				note = "Electric Shock: latches onto an enemy and smites them for 90 + Hinder",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				throwSpeed = 96, -- LMB: fast and flat
				lobSpeed = 26, -- RMB: a short lob
				throwLift = 0.05,
				lobLift = 0.3,
				gravity = 60, -- floatier than a canister: it hunts for a target
				bounces = 3,
				restitution = 0.5,
				friction = 0.75,
				size = 0.3,
				dropTime = 1.6,
				maxFlight = 3,
				lockRange = 7, -- studs from the orb to a body that latches it in flight
				beacon = 2, -- s it waits on the floor, charged, after it lands without a target
				beaconRange = 9, -- studs around the landed orb that latch it
				scan = 0.05, -- s between latch checks
				warning = 0.6, -- s the marked ring shows before the smite
				damage = 90,
				hinder = 2, -- s of Hinder (Config/StatusEffects)
				splashRadius = 6, -- other enemies this close to the target...
				splashDamage = 40, -- ...take this
			},
			A2 = {
				note = "Recharge: Electric Shock comes back 35 s after it's thrown",
				cooldown = 35,
			},
			A3 = { note = "Recharge: Electric Shock comes back after 20 s", cooldown = 20 },
			-- Chain Lightning (Mods/ElectricShock → chain): after the smite it arcs to the nearest other enemy within
			-- `chainRange` (clear line), `chains` times, `chainDamage` each.
			B2 = {
				note = "Chain Lightning: the smite arcs to 1 more enemy within 16 studs for 60",
				card = "+1 ARC · 60 DAMAGE",
				behaviour = "Chain",
				chains = 1,
				chainRange = 16,
				chainDamage = 60,
			},
			B3 = {
				note = "Chain Lightning: the smite arcs to 2 more enemies",
				card = "ARCS 1 → 2",
				chains = 2,
			},
			-- Storm Call (glitched): a glitched violet storm cell stays over the smite and strikes `bolts` more times
			-- over `storm` s, each at a random spot within `stormRadius`, `boltDamage` to enemies within `boltRadius`.
			G2 = {
				note = "Storm Call: glitched storm strikes 4 more times over 3 s (42 each)",
				card = "+4 STORM BOLTS · 42 EACH",
				behaviour = "Storm",
				bolts = 4,
				storm = 3,
				stormRadius = 8,
				boltRadius = 4,
				boltDamage = 42,
			},
			G3 = {
				note = "Storm Call: 6 storm bolts over 4 s, 55 damage each",
				card = "BOLTS 4 → 6 · 55 EACH",
				bolts = 6,
				storm = 4,
				boltDamage = 55,
			},
		},
	},
	ShockDart = {
		id = "ShockDart",
		name = "Shock Dart",
		free = false,
		role = "Damage",
		paths = { A = "Recharge", B = "More Darts", G = "Static" },
		block = "Projectile",
		activation = "HeldCharge",
		authority = "Server",
		icon = "rbxassetid://97380674672036", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "SD",
		hint = { primary = "Hold: charge", alt = "Bounces" },
		levels = {
			L1 = {
				note = "Shock dart: bouncing bolt explodes on hit, 65 → 35 over 9.5 studs",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				chargeTime = 0.65, -- Recon's flight from here to maxFlight
				minSpeed = 75,
				maxSpeed = 130,
				lift = 0.04,
				gravity = 45,
				size = 0.15,
				restitution = 0.85,
				friction = 0.9,
				maxBounces = 2,
				maxFlight = 3,
				radius = 9.5,
				damage = 65, -- at the centre
				edgeDamage = 35, -- at `radius`
			},
			A2 = { note = "Recharge: dart comes back 15 s after firing", cooldown = 15 },
			A3 = { note = "Recharge: dart comes back in just 6 s", cooldown = 6 },
			B2 = {
				note = "More Darts: 2 darts per round; slightly lower blast damage (42 → 21)",
				card = "2 DARTS · DAMAGE 50 → 42",
				charges = 2,
				damage = 42,
				edgeDamage = 21,
			},
			B3 = {
				note = "More Darts: 4 darts per round; lower per-dart damage (36 → 18)",
				card = "4 DARTS · DAMAGE 42 → 36",
				charges = 4,
				damage = 36,
				edgeDamage = 18,
			},
			-- No damage: Hinder (Config/StatusEffects) on everyone in the radius
			-- the impact can see, but you.
			G2 = {
				note = "Static: Hinders everyone in 11 studs for 2.8 s, recharges in 12 s",
				card = "HINDER 2.8 S (11 STUDS) · 12 S CD",
				behaviour = "Static",
				hinder = 2.8,
				radius = 11,
				cooldown = 12,
			},
			G3 = {
				note = "Static: 2 charges, 3.8 s Hinder over 14 studs",
				card = "2 CHARGES · HINDER 3.8 S · 14 STUDS",
				hinder = 3.8,
				radius = 14,
				charges = 2,
			},
		},
	},
	-- Flash: a held throw (Mods/Flash). LMB throws it (it pops `fuse` s after
	-- leaving the hand, wherever it is), RMB pops it from the hand after
	-- `quickFuse` s (a short toss). Everyone facing the pop with a clear line,
	-- within `range`, is Blinded (StatusService.blind): `blindMax` s looking
	-- straight at it, down to `blindSide` at `sideAngle`, none past `maxAngle`.
	-- Enemies, teammates and you alike.
	Flash = {
		id = "Flash",
		name = "Flash",
		free = false,
		role = "Control",
		paths = { A = "More Flashes", B = "Recharge", G = "Exposure" },
		block = "Projectile",
		activation = "HeldThrow",
		authority = "Server",
		icon = "rbxassetid://93044821674912", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "FL",
		hint = { primary = "Throw", alt = "Quick pop" },
		quickCast = "Primary",
		levels = {
			L1 = {
				note = "Flash: pops after throw; blinds everyone facing it up to 1.75 s",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				throwSpeed = 75, -- LMB
				throwLift = 0.08,
				lobSpeed = 14, -- RMB: a short toss that pops just ahead
				lobLift = 0.2,
				gravity = 55,
				bounces = 3, -- off walls (it pops in the air or on the floor)
				restitution = 0.45,
				friction = 0.7,
				size = 0.25,
				fuse = 0.9, -- seconds after the throw it pops
				quickFuse = 0.3, -- RMB
				-- No range (owner 2026-11-17: "there's no radius to the flash... if
				-- it's in the person's line of sight, they get flashed"): a clear
				-- line to their head is the rule; `range` only bounds the search.
				range = 500,
				-- Where it pops on their screen (the default 80° camera: ±screenX
				-- across, ±screenY up and down from their look), as a share of
				-- the way to the edge (0 middle, 1 edge). Inside `edgeBand`: the
				-- full flash, blindMax in the middle to blindEdge at the band.
				-- From there to `glanceEdge`: a short glance that goes away right
				-- away (Valorant's flash at the edge of your view). Past it, or
				-- behind them: nothing.
				screenX = 56,
				screenY = 40,
				edgeBand = 0.8,
				glanceEdge = 1.3,
				blindMax = 1.75,
				blindEdge = 1.5,
				glance = 0.35,
				glanceStrength = 0.55,
				walls = 0, -- walls the flash reaches through
			},
			A2 = { note = "More Flashes: 2 Flashes per round", charges = 2 },
			A3 = { note = "More Flashes: 3 Flashes per round", charges = 3 },
			B2 = { note = "Recharge: Flash comes back 15 s after use", cooldown = 15 },
			B3 = { note = "Recharge: Flash comes back in just 6 s", cooldown = 6 },
			-- No blind: every enemy who would have been blinded is revealed
			-- (Recon's outline for your team, DETECTED for them).
			G2 = {
				note = "Exposure: enemies who see the pop are revealed 4.5 s, 10 s recharge",
				card = "REVEAL 4.5 S · 10 S RECHARGE",
				behaviour = "Exposure",
				reveal = 4.5,
				cooldown = 10,
			},
			G3 = {
				note = "Exposure: 2 charges, reveals for 6 s through 1 wall",
				card = "2 CHARGES · REVEAL 6 S · THROUGH WALL",
				reveal = 6,
				charges = 2,
				walls = 1,
			},
		},
	},
	-- Roller: a held placement (Mods/Roller). LMB sets the bot down just ahead;
	-- it rolls at `speed` for `life` s, turns at walls and ledges, and locks on
	-- to the first enemy in sight within `lockRange` inside a `lockAngle` cone
	-- ahead. Locked, it chases at `lockSpeed`; within `trigger` studs (or
	-- `chase` s after the lock) it chirps for `warn` s and explodes: `damage`
	-- at the centre to `edgeDamage` at `radius`, line of sight, none to you,
	-- FRIENDLY_FIRE to your team. `hp`: it can be shot. Nobody locked by the
	-- end: it fizzles.
	Roller = {
		id = "Roller",
		name = "Roller",
		free = false,
		role = "Damage",
		paths = { A = "More Bots", B = "Faster", G = "Remote" },
		block = "Placeable",
		activation = "HeldPlace",
		authority = "Server",
		icon = "rbxassetid://94477150756855", -- ChatGPT icon (art-source/ui/chatgpt, vault/02 Art/UI Art Brief (ChatGPT).md)
		glyph = "RB",
		hint = { primary = "Set down" },
		quickCast = "Primary",
		levels = {
			L1 = {
				note = "Roller: fast rolling bot seeks enemies & explodes, 75 → 40",
				cooldown = 0, -- 1 per round, no recharge
				charges = 1,
				placeRange = 9, -- studs ahead it can be set down
				width = 1.7, -- its box (studs)
				height = 1.2,
				length = 2,
				speed = 17, -- studs/s
				lockSpeed = 26, -- once locked on
				life = 5, -- seconds rolling
				lockRange = 25,
				lockAngle = 60, -- the cone ahead (full angle)
				trigger = 4, -- studs from the target: the warning starts
				chase = 2.5, -- seconds locked before it warns anyway
				warn = 0.4, -- the chirp before it explodes
				radius = 8,
				damage = 75,
				edgeDamage = 40,
				hp = 25,
				maxActive = 1,
				stepUp = 1.6, -- highest step it climbs
				dropDown = 6, -- deepest drop it rolls off (deeper: it turns)
			},
			A2 = {
				note = "More Bots: 2 bots per round, up to 2 rolling at once",
				card = "2 BOTS PER ROUND · 2 ACTIVE AT ONCE",
				charges = 2,
				maxActive = 2,
			},
			A3 = {
				note = "More Bots: 4 bots per round (still up to 2 active at once)",
				charges = 4,
				maxActive = 2,
			},
			B2 = {
				note = "Faster: rolls and chases 25% faster and patrols for 7 s",
				card = "+25% SPEED · 7 S ROLL",
				speed = 17.5,
				lockSpeed = 27.5,
				life = 7,
			},
			B3 = {
				note = "Faster: rolls and chases 50% faster and patrols for 10 s",
				card = "+50% SPEED · 10 S ROLL",
				speed = 21,
				lockSpeed = 33,
				life = 10,
			},
			-- Remote: press the key again while it rolls to blow it up there
			-- (no charge spent: ModTrigger). It still seeks on its own.
			G2 = {
				note = "Remote: press again to detonate early; 10-stud blast (85 → 45)",
				card = "REMOTE DETONATE · 85 DMG (10 STUDS)",
				behaviour = "Remote",
				radius = 10,
				damage = 85,
				edgeDamage = 45,
			},
			G3 = {
				note = "Remote: 2 charges, 7 s recharge, faster 8 s patrol",
				card = "2 CHARGES · 7 S CD · FAST 8 S ROLL",
				charges = 2,
				cooldown = 7,
				speed = 21,
				lockSpeed = 32,
				life = 8,
			},
		},
	},
}

-- The order Mods are listed in (dev panel, draft later).
local ORDER = {
	"Dash",
	"Updraft",
	"Molly",
	"Firewall",
	"Frost",
	"Recon",
	"HealOrb",
	"Stim",
	"Recall",
	"ShockDart",
	"Flash",
	"Roller",
	"Smoke", -- battle pass (Config/Season.POWER_UNLOCKS)
	"ElectricShock",
}

-- One wind stroke on the screen (WIND_FEEL).
type WindStroke = {
	x: number, -- where the head starts: share of the screen width
	y: number, -- ... and of its height (0 = top)
	size: number, -- index into WIND_FEEL.sizes
	at: number?, -- Updraft: share of the rise when it starts
	ahead: boolean?, -- Dash: only when dashing forward or back
	slide: boolean?, -- Dash: also drawn for a slide
}

return table.freeze({
	defs = defs,
	ORDER = ORDER,
	SLOTS = 3,
	-- The power deck (vault/01 Design/Loadout and Power Deck.md, owner 2026-11-26): the draft deals only the
	-- powers a player owns and has equipped, at most DECK_SIZE of them (owner: 10, room for more powers and
	-- power cases). Every save owns and equips STARTER_DECK (Shared/ModLoadout migrates older saves);
	-- the rest come from power cases and the battle pass. Bump STARTER_VERSION when the starter list changes
	-- so saves get the new starters once.
	DECK_SIZE = 10,
	DECK_MIN = 3, -- never fewer equipped than this (Claude's pick: a match can always fill Q, E and T)
	STARTER_DECK = { "Dash", "Updraft", "Molly", "Frost" },
	STARTER_VERSION = 1,
	-- Every level, and the levels each one builds on (in order).
	LEVELS = { "L1", "A2", "A3", "B2", "B3", "G2", "G3" },
	CHAIN = {
		L1 = { "L1" },
		A2 = { "L1", "A2" },
		A3 = { "L1", "A2", "A3" },
		B2 = { "L1", "B2" },
		B3 = { "L1", "B2", "B3" },
		G2 = { "L1", "G2" },
		G3 = { "L1", "G2", "G3" },
	} :: { [string]: { string } },
	-- Levels whose behaviour is built (the rest resolve, but only their
	-- numbers apply). The dev panel marks the others.
	BUILT = {
		L1 = true,
		A2 = true,
		A3 = true,
		B2 = true,
		B3 = true,
		G2 = true,
		G3 = true,
	} :: { [string]: boolean },

	-- Held Mods (Mods.md → Rules for held Mods).
	EQUIP_TIME = 0.18, -- snappy raise before a held Mod can be used
	USE_TIME = 0.25, -- throw / heal animation before the gun comes back
	-- A held throw is sent this long after the click, when the first-person
	-- hand lets the item go (owner, 2026-11-21: "release ~0.2 s after click";
	-- RIVALS spawns at its throw clip's release, 0.25 s). Keep each one equal
	-- to its Config/Viewmodel ITEM_ACTIONS move's length × hideAt. USE_TIME
	-- then runs from the send, on both sides.
	THROW_RELEASE = table.freeze({
		Throw = 0.16,
		Lob = 0.16,
		Javelin = 0.14,
		Place = 0.10,
	}) :: { [string]: number },
	-- The view at a throw's release (first person): a small roll toward the
	-- throwing arm and an FOV punch, so the let-go has weight (blind review,
	-- round 3). Degrees, seconds. Visual only: the aim doesn't move.
	THROW_KICK = table.freeze({ roll = -1.2, rollTime = 0.28, fov = 1.5, fovTime = 0.2 }),

	-- Molly in first person: the pin pull starts this long after the raise,
	-- and the pin leaves the canister this far into it (seconds).
	MOLLY_PIN_AT = 0.12,
	MOLLY_PIN_GONE = 0.3, -- 0.2 until 2026-11-16: hid it before the yank (Viewmodel ITEM_PART_MOVES)

	-- Damage from your own Mods to you and your team, as a share of the
	-- enemy damage (00 Abilities.md → Friendly fire). Exceptions per Mod.
	FRIENDLY_FIRE = 0.5,

	-- Dash feel (vault/01 Design/Abilities/Dash.md → First person, What
	-- others see, Sound). Client-only look; the rules are in the Dash stats.
	DASH_FEEL = {
		fov = 11, -- FOV punch (degrees), eased back over fovTime
		fovTime = 0.25,
		roll = 4, -- camera roll toward a sideways dash (degrees)
		rollTime = 0.3,
		lunge = 0.35, -- studs the camera leads the dash, then settles back
		lungeTime = 0.3,
		shake = 0.12,
		trailTime = 0.35, -- the wind trail others see lingers this long
		crackle = true, -- play the Dash_Crackle layer (on/off to try the classic feel)
		-- Ghost (B2/B3) afterimages others see (client/Util/UpgradeFx/DashGhost).
		-- 2026-11-27 (movement feel pass, measured): each image cloned the whole
		-- visible body (36 parts), about 600 parts/s per dasher while the dodge
		-- window ran. The copies are now pooled per dasher and moved with
		-- BulkMoveTo (no clones after a dasher's first dash), and capped.
		ghostTrail = {
			every = 0.06, -- seconds between images
			life = 0.3, -- seconds each fades over
			alpha = 0.55, -- transparency at birth
			maxImages = 12, -- live images across every dasher (one dasher uses about 6)
			keep = 3, -- seconds a dasher's pooled copies are kept after their last image
		},
	},

	-- Updraft feel (vault/01 Design/Abilities/Updraft.md → First person, What
	-- others see). Client-only look.
	UPDRAFT_FEEL = {
		fov = 6, -- FOV punch (degrees) over fovTime
		fovTime = 0.3,
		lurch = 0.4, -- studs the camera leads upward, then settles
		lurchTime = 0.3,
		shake = 0.1,
		trailTime = 0.3, -- the wind trail under you while rising
	},

	-- Wind strokes: what Dash and Updraft put on your own screen (vault/02 Art/
	-- Ability VFX Direction.md → Wind; drawn by client/Util/WindStrokes). One
	-- tapered stroke (VfxTextures.WIND_STROKE) in a few sizes, on the screen
	-- edges only: it snaps in, moves along the move on held frames and goes by
	-- closing from the tail. No blur, no fade. Places are shares of the screen
	-- (x across, y down); lengths are shares of the screen height.
	WIND_FEEL = {
		color = Color3.fromHex("EAF4FF"), -- off-white, a faint cool tint
		alpha = 0.08, -- ImageTransparency of a stroke (flat: it never fades)
		-- The dark edge: a bigger copy of the shape under each stroke, so the
		-- white reads on a bright sky or a pale floor.
		ink = Color3.fromHex("1B2838"),
		inkAlpha = 0.5, -- its ImageTransparency
		inkThick = 1.6, -- its thickness (x the stroke's)
		inkLength = 1.035, -- ... and its length
		fps = 14, -- held frames a second (the stepped motion)
		onset = 0.05, -- seconds a stroke takes to shoot out to its full length
		onsetLength = 0.45, -- its length on the first frame (share of the full one)
		hold = 0.3, -- share of a stroke's life at full length before the tail closes
		thin = 0.55, -- thickness left once the tail has closed (share)
		clear = 0.4, -- the aim area: the middle share of the screen no stroke enters
		clearPad = 0.015, -- extra gap kept round it (share of the screen height)
		sizes = { -- { length, thickness }
			{ 0.46, 0.028 },
			{ 0.34, 0.021 },
			{ 0.24, 0.015 },
			{ 0.15, 0.01 },
		},
		-- Dash: every stroke at once, pointing the way you dash. Forward they
		-- converge on the centre, back they leave it, sideways they lie flat on
		-- the leading and trailing edges. x, y: where the head starts.
		dash = {
			time = 0.25, -- seconds from the dash to the last stroke gone
			travel = 0.09, -- how far a head moves (share of the screen height)
			-- A slide draws only the `slide` strokes, lighter: at strength 0 they
			-- keep this share of the length, travel and opacity (1 = a dash's).
			light = 0.5,
			strokes = {
				{ x = 0.13, y = 0.25, size = 1 },
				{ x = 0.88, y = 0.29, size = 1 },
				{ x = 0.09, y = 0.58, size = 2, slide = true },
				{ x = 0.91, y = 0.54, size = 2, slide = true },
				{ x = 0.17, y = 0.85, size = 2, slide = true },
				{ x = 0.84, y = 0.82, size = 3, slide = true },
				{ x = 0.37, y = 0.1, size = 3, ahead = true }, -- top and bottom:
				{ x = 0.65, y = 0.93, size = 4, ahead = true }, -- not for a side dash
			} :: { WindStroke },
		},
		-- Updraft: the same strokes straight up, in waves over the rise: the
		-- bottom corners on the launch, then up the sides. `at`: share of the
		-- rise when a stroke starts (0.25 is about the hand's downward flick).
		-- Three waves and a short life, so at most five are up at once (the
		-- rise is only about 0.4 s: nine strokes in four waves all overlapped).
		updraft = {
			life = 0.18, -- seconds one stroke lasts
			endBy = 0.88, -- every stroke is gone by this share of the rise
			travel = 0.2, -- how far a head runs up (share of the screen height)
			strokes = {
				{ x = 0.07, y = 0.84, size = 1, at = 0 },
				{ x = 0.93, y = 0.8, size = 1, at = 0 },
				{ x = 0.18, y = 0.97, size = 2, at = 0 },
				{ x = 0.84, y = 0.62, size = 2, at = 0.25 },
				{ x = 0.14, y = 0.56, size = 2, at = 0.25 },
				{ x = 0.06, y = 0.3, size = 3, at = 0.5 },
				{ x = 0.94, y = 0.26, size = 3, at = 0.5 },
			} :: { WindStroke },
		},
		-- Ghost (Dash B2/B3): while the dodge window is open, short thin strokes
		-- jump along both side edges on held frames; gone the frame it closes.
		-- The cloak (B3, G3) is one long thin line down each side, and the world
		-- a little greyer; both come off over the cloak's fade-out.
		ghost = {
			color = Color3.fromHex("D8F0FF"),
			alpha = 0.15,
			fps = 12, -- the shimmer's held frames a second
			inset = 0.02, -- from the side edge (share of the screen width)
			strokes = { -- per side (the right side is the left one upside down)
				{ y = 0.34, length = 0.26, thick = 0.014 },
				{ y = 0.56, length = 0.14, thick = 0.012 },
				{ y = 0.72, length = 0.2, thick = 0.012 },
			},
			jump = { 0, 0.05, -0.03, 0.07, -0.05 }, -- y steps a stroke cycles through
			blink = 3, -- each stroke is dark one held frame in this many
			cloak = {
				alpha = 0.45,
				length = 0.5,
				thick = 0.006,
				fps = 5,
				jump = 0.012, -- the line steps up and down by this (share of the height)
				fadeIn = 0.15, -- seconds
				saturation = -0.2, -- ColorCorrection while cloaked (no tint, no flash)
			},
		},
	},

	-- Colours by viewer: you and your team / enemies / glitch static.
	COLORS = {
		ally = Color3.fromHex("00E5FF"),
		enemy = Color3.fromHex("FF5A36"),
		glitch = Color3.fromHex("FF3DCB"),
	},

	-- Requests are checked against the server's own head and camera.
	ORIGIN_TOLERANCE = 5, -- studs from the claimed camera origin to the server head
	AIM_TOLERANCE = 30, -- degrees between the aim and the server's copy of the camera
	AIM_YAW_TOLERANCE = 50, -- fallback: degrees between the aim and the character's facing

	-- Test-mode servers start everyone with these (a match drafts them).
	TEST_LOADOUT = {
		{ id = "Updraft", level = "L1" }, -- slot 1 (Q): slots follow this order
		{ id = "Dash", level = "L1" }, -- slot 2 (E)
		{ id = "Firewall", level = "L1" }, -- slot 3 (T)
	} :: { Types.SlotLoadout },

	-- The Flash's white-out on the blinded player's screen (Util/FlashFx,
	-- vault/01 Design/Abilities/Flash.md). Valorant's recipe, our colours: a
	-- fast ramp in, a near-white peak (a hair under full), held, then the
	-- fill clears from the edges inward while a glow on the flash's spot
	-- shrinks into it, tinted in the Flash's colour as it fades.
	FLASH_FEEL = {
		-- v4 2026-11-17 (owner: "looks a little sloppy", "where it came from
		-- shouldn't move as you move", "some pulsing, not fully"): the whole
		-- screen covered in a deep cool wash; a burst fixed on the screen where
		-- the flash went off, built from clean layers (wide soft beams, fine
		-- streaks, a soft halo, the hot core) that turn against each other and
		-- breathe softly; held, then it clears, the burst shrinking away.
		fill = Color3.fromHex("2C4F53"), -- the wash (covers the screen at full strength)
		beams = Color3.fromHex("BFE6D6"), -- the wide soft beams (cool, pale)
		streaks = Color3.fromHex("FFF0B8"), -- the fine streaks and the halo (warm gold)
		core = Color3.fromHex("FFF8E2"), -- the hot core
		beamsSize = 4.6, -- screen heights (the textures fade out before their edges)
		streaksSize = 2.6,
		haloSize = 1.1,
		coreSize = 0.5,
		spin = 3, -- degrees a second the beams turn (the streaks turn the other way, faster)
		pulse = {
			rate = 2.4, -- beats a second
			core = 0.07, -- the core's size swing (share)
			halo = 0.05,
			streaks = 0.03,
			beams = 0.08, -- the beams' brightness shimmer
		},
		rampIn = 0.05, -- seconds to full
		fadeShare = 0.35, -- the last share of the blind spent clearing
		minFade = 0.3,
		muffle = 0.6, -- 0..1 of the full sound muffle
		-- On the flashed player's head, for everyone else: a small burst of the
		-- streaks with a white core over the face (you can see who you flashed).
		headSize = 4.2, -- studs
		headColor = Color3.fromHex("FFF0B8"),
	},

	-- Remote budgets (per player): rate per second, burst.
	RATE = {
		ModHold = { 8, 10 },
		ModUse = { 6, 8 },
		ModSteer = { 30, 40 }, -- the Firewall's steering stream (~20 a second)
		ModRecall = { 4, 6 }, -- Recall's teleport / pick-up
		ModTrigger = { 4, 6 }, -- a second press on a Mod already out (Roller's Remote)
		ModSim = { 10, 14 }, -- predicted Mods' reports with Server Authority off (dash, launch, slam, landing)
		DevMod = { 6, 10 },
		DevDummy = { 0.5, 3 }, -- SpawnDummy on top of DevMod: one every 2 s, burst 3
	},

	-- Server Authority off (Services/ModSim): each client simulates its own
	-- Dash and Updraft and reports them; the server checks the reports against
	-- its own charge count and its own view of the character.
	SIM_REPORT = {
		grace = 0.25, -- seconds of slack on a recharge (two clocks, latency)
		flightLife = 8, -- seconds an Updraft can stay in the air before its reports are dropped
		-- Crash Down, from the server's view of the root:
		armSlack = 0.05, -- seconds of jitter allowed under slamArm (must stay below it)
		slamMinRise = 1, -- studs the root must have risen above the launch before a dive counts
		slamMinDive = 0.03, -- seconds a dive must last (two steps: no launch-and-land in one burst)
		slamFloorReach = 8, -- studs above the floor the server may still see a landed root (it sees it late)
		slamTravelSlack = 8, -- studs on top of maxCarry x the flight's time a slam may land from its launch
		slamMaxTravel = 70, -- ... and never further than this
		slamMaxDrop = 60, -- studs below the launch a slam may land
	},

	-- Dev test panel (DevModService): who may use it outside Studio and test
	-- mode (Config/TestRange TESTER_DEV_PANEL opens it to every tester).
	DEV_GROUP = 11116787,
	DEV_RANK = 255,
	DEV_DUMMY_DISTANCE = 12, -- studs in front of you a dummy spawns
	DEV_MAX_DUMMIES = 6, -- per player
	DEV_MAX_DUMMIES_TOTAL = 18, -- per server (several testers)
	DEV_HURT = 50, -- "Hurt me": a hit from nobody through the damage guards (can kill)
})
