--!strict
-- The arena (vault/01 Design/Arena Mode Plan.md): a drop-in free-for-all in the lobby server where powers are drafted
-- on respawn. Numbers only; the rules are Shared/ArenaRules, the loop Server/Services/ArenaService.
-- On in every public lobby server (Config/Release ARENA_OPEN).

export type MapEntry = {
	id: string, -- Config/Match MAPS / ServerStorage.Maps
	name: string,
	-- Spawn spots and the overview camera (the way in, the intermission), in the map's own space (from its pivot).
	spawns: { Vector3 },
	patrol: { Vector3 }, -- where a bot with nobody in sight heads; 3 to 5 are the first after a spawn
	view: { from: Vector3, to: Vector3 },
}

local BIG_ARENA: MapEntry = {
	id = "BigArena",
	name = "Big Arena",
	-- 2026-11-30: the 16 clear floor spots furthest from each other (44 studs or more), few in sight of another
	spawns = {
		Vector3.new(0, 0, 92),
		Vector3.new(-28, 0, -100),
		Vector3.new(100, 0, -20),
		Vector3.new(-100, 0, 8),
		Vector3.new(4, 0, -20),
		Vector3.new(80, 0, 64),
		Vector3.new(56, 0, -84),
		Vector3.new(-68, 0, 76),
		Vector3.new(-80, 0, -56),
		Vector3.new(-40, 0, 20),
		Vector3.new(28, 0, 36),
		Vector3.new(52, 0, -8),
		Vector3.new(-32, 0, -52),
		Vector3.new(12, 0, -68),
		Vector3.new(44, 0, 92),
		Vector3.new(100, 0, 24),
	},
	patrol = {
		Vector3.new(0, 0, 92),
		Vector3.new(-28, 0, -100),
		Vector3.new(4, 0, -20),
		Vector3.new(-40, 0, 20),
		Vector3.new(28, 0, 36),
		Vector3.new(52, 0, -8),
		Vector3.new(-32, 0, -52),
		Vector3.new(80, 0, 64),
		Vector3.new(-68, 0, 76),
		Vector3.new(-80, 0, -56),
		Vector3.new(56, 0, -84),
		Vector3.new(100, 0, -20),
		Vector3.new(-100, 0, 8),
	},
	view = { from = Vector3.new(0, 62, 128), to = Vector3.zero },
}

local DOCKYARD: MapEntry = {
	id = "Dockyard",
	name = "Dockyard",
	-- 2026-11-30: clear floor spots furthest from each other, a path from every one to the rest
	spawns = {
		Vector3.new(1, 0, 106),
		Vector3.new(-94, 0, -109),
		Vector3.new(91, 0, -64),
		Vector3.new(-94, 0, 21),
		Vector3.new(91, 0, 46),
		Vector3.new(-14, 0, -44),
		Vector3.new(-89, 0, 106),
		Vector3.new(16, 0, 31),
		Vector3.new(26, 0, -109),
		Vector3.new(-84, 0, -44),
		Vector3.new(66, 0, 106),
		Vector3.new(-44, 0, 61),
		Vector3.new(66, 0, -9),
		Vector3.new(-34, 0, -104),
		Vector3.new(-34, 0, 6),
		Vector3.new(36, 0, -59),
	},
	patrol = {
		Vector3.new(1, 0, 106),
		Vector3.new(-94, 0, -109),
		Vector3.new(-34, 0, 6),
		Vector3.new(16, 0, 31),
		Vector3.new(-14, 0, -44),
		Vector3.new(91, 0, -64),
		Vector3.new(-94, 0, 21),
		Vector3.new(91, 0, 46),
		Vector3.new(-89, 0, 106),
		Vector3.new(26, 0, -109),
		Vector3.new(-84, 0, -44),
		Vector3.new(66, 0, 106),
		Vector3.new(-44, 0, 61),
		Vector3.new(66, 0, -9),
		Vector3.new(-34, 0, -104),
		Vector3.new(36, 0, -59),
	},
	view = { from = Vector3.new(0, 66, 150), to = Vector3.zero },
}

local CANYON: MapEntry = {
	id = "CanyonOutpost",
	name = "Canyon",
	-- 2026-11-30: clear floor spots furthest from each other, a path from every one to the rest
	spawns = {
		Vector3.new(0, 0, 84),
		Vector3.new(-64, 0, -90),
		Vector3.new(60, 0, -40),
		Vector3.new(-59, 0, 9),
		Vector3.new(60, 0, 39),
		Vector3.new(10, 0, -90),
		Vector3.new(5, 0, 0),
		Vector3.new(-64, 0, 74),
		Vector3.new(-34, 0, -35),
		Vector3.new(50, 0, 89),
		Vector3.new(60, 0, -90),
		Vector3.new(10, 0, -45),
		Vector3.new(10, 0, 44),
		Vector3.new(45, 0, 0),
		Vector3.new(-29, 0, -75),
	},
	patrol = {
		Vector3.new(0, 0, 84),
		Vector3.new(-64, 0, -90),
		Vector3.new(5, 0, 0),
		Vector3.new(10, 0, 44),
		Vector3.new(10, 0, -45),
		Vector3.new(60, 0, -40),
		Vector3.new(-59, 0, 9),
		Vector3.new(60, 0, 39),
		Vector3.new(10, 0, -90),
		Vector3.new(-64, 0, 74),
		Vector3.new(-34, 0, -35),
		Vector3.new(50, 0, 89),
		Vector3.new(60, 0, -90),
		Vector3.new(45, 0, 0),
		Vector3.new(-29, 0, -75),
	},
	view = { from = Vector3.new(0, 58, 112), to = Vector3.zero },
}

local FOUNDRY: MapEntry = {
	id = "Foundry4",
	name = "Foundry",
	-- 2026-11-30: clear floor spots furthest from each other, a path from every one to the rest
	spawns = {
		Vector3.new(1, 0, 85),
		Vector3.new(-69, 0, -90),
		Vector3.new(66, 0, -60),
		Vector3.new(-69, 0, 20),
		Vector3.new(66, 0, 30),
		Vector3.new(-4, 0, -25),
		Vector3.new(-69, 0, 90),
		Vector3.new(6, 0, -90),
		Vector3.new(61, 0, 90),
		Vector3.new(-64, 0, -35),
		Vector3.new(6, 0, 30),
		Vector3.new(46, 0, -15),
		Vector3.new(-39, 0, 55),
		Vector3.new(-34, 0, -65),
		Vector3.new(-29, 0, 10),
		Vector3.new(31, 0, 60),
	},
	patrol = {
		Vector3.new(1, 0, 85),
		Vector3.new(-69, 0, -90),
		Vector3.new(-29, 0, 10),
		Vector3.new(6, 0, 30),
		Vector3.new(-4, 0, -25),
		Vector3.new(66, 0, -60),
		Vector3.new(-69, 0, 20),
		Vector3.new(66, 0, 30),
		Vector3.new(-69, 0, 90),
		Vector3.new(6, 0, -90),
		Vector3.new(61, 0, 90),
		Vector3.new(-64, 0, -35),
		Vector3.new(46, 0, -15),
		Vector3.new(-39, 0, 55),
		Vector3.new(-34, 0, -65),
		Vector3.new(31, 0, 60),
	},
	view = { from = Vector3.new(0, 48, 108), to = Vector3.zero },
}

local OLD_TOWN: MapEntry = {
	id = "OldTown4",
	name = "Old Town",
	-- Matched floor positions around the lower streets, raised piazza, and loggia terraces.
	-- The map's tagged end spawns still anchor TDM's two sides.
	spawns = {
		Vector3.new(-86, 0, 12),
		Vector3.new(86, 0, -12),
		Vector3.new(62, 0, 24),
		Vector3.new(-62, 0, -24),
		Vector3.new(-48, 0, 24),
		Vector3.new(48, 0, -24),
		Vector3.new(24, 7, 12),
		Vector3.new(-24, 7, -12),
		Vector3.new(-62, 12, 48),
		Vector3.new(62, 12, -48),
		Vector3.new(12, 0, 60),
		Vector3.new(-12, 0, -60),
		Vector3.new(-36, 0, 84),
		Vector3.new(36, 0, -84),
		Vector3.new(48, 0, 84),
		Vector3.new(-48, 0, -84),
	},
	patrol = {
		Vector3.new(-48, 0, 24),
		Vector3.new(48, 0, -24),
		Vector3.new(62, 0, 24),
		Vector3.new(-62, 0, -24),
		Vector3.new(24, 7, 12),
		Vector3.new(-24, 7, -12),
		Vector3.new(-62, 12, 48),
		Vector3.new(62, 12, -48),
		Vector3.new(12, 0, 60),
		Vector3.new(-12, 0, -60),
		Vector3.new(-86, 0, 12),
		Vector3.new(86, 0, -12),
	},
	view = { from = Vector3.new(109, 69, 137), to = Vector3.new(0, 8, 0) },
}

return table.freeze({
	NO_IDLE_ATTRIBUTE = "ArenaNoIdle", -- Workspace, Studio only: nobody is sent home for standing still
	FIGHTERS_ATTRIBUTE = "ArenaFighters", -- Workspace, Studio only: fill to this many instead (load tests)
	STAGE_ATTRIBUTE = "ArenaStageTime", -- Workspace, Studio only: seconds a stage lasts
	MAP_ATTRIBUTE = "ArenaMap", -- Workspace, Studio only: the first match's map (a map id)
	MODE_ATTRIBUTE = "ArenaMode", -- Workspace, Studio only: the first match's mode ("ffa" / "tdm")
	ID = "arena", -- its match id (PlayZone MatchId, ReplicatedStorage.Matches)
	MODE = "arena", -- MatchState "Mode"
	CLOSED_PORTAL_COLOR = Color3.fromHex("2B2B30"),
	PHASE_BREAK = "Intermission", -- MatchState "Phase" between two matches ("Live" in one, "Waiting" with nobody here)

	-- Free-for-all, or two teams (owner 2026-11-30). `goal`: how FIGHT says what wins.
	MODES = table.freeze({
		ffa = table.freeze({ id = "ffa", name = "FREE FOR ALL", goal = "MOST KILLS WINS" }),
		tdm = table.freeze({ id = "tdm", name = "TEAM DEATHMATCH", goal = "MOST TEAM KILLS WINS" }),
	}) :: { [string]: { id: string, name: string, goal: string } },
	TEAM = table.freeze({
		allyColor = Color3.fromHex("55BFFF"),
		allyOutlineTransparency = 0,
		allyFillTransparency = 0.68,
		allyMarkerDistance = 120,
		enemyColor = Color3.fromHex("FF5A51"),
		enemyOutlineTransparency = 0.24,
		enemyFillTransparency = 0.94,
		ids = table.freeze({ 91, 92 }), -- the two sides' TeamIds (1 and 2 are a duel's, TEAM_FIRST and up a fighter's own)
		size = 5, -- a side, filled with bots
		voteOdds = 0.5, -- a vote after one without the team mode has it at this chance, so about one vote in three does
		moveGap = 2, -- people a side may be short before the newest joiner of the other changes sides on their next death
		endFrom = 55, -- studs from the map's middle where a side's end starts (Config spawns past it are theirs)
	}),

	MAX_FIGHTERS = 16,
	FILL_TO = 10, -- bots fill up to this many
	TEAM_FIRST = 101, -- fighters' TeamIds count up from here (1 and 2 are a duel's sides)

	STAGES = 6,
	STAGE_TIME = 60,
	-- Most kills wins (owner 2026-11-30: a deathmatch, no points). Assists are shown and decide nothing; a kill heals
	-- nothing (owner 2026-11-30).
	FALL_COST = 1, -- kills you lose for falling off the map
	KNIFE_COST = 1, -- kills you lose for being killed with a knife (owner 2026-11-30)

	-- How a used power comes back in the same life (owner 2026-11-30: not everything by kills, and not all the same):
	-- a power whose level has a cooldown (Recon, Recall, every "Recharge" upgrade) comes back by time, as in a duel, and
	-- kills do nothing for it. Any other: one charge for each `of` kills, less `levelOff` at level 1, 2, 3, at least 1.
	-- A respawn fills everything. From `assistFrom` on, an assist counts as a kill.
	POWER_KILLS = table.freeze({
		default = 2,
		levelOff = table.freeze({ 0, 0, 1 }),
		assistFrom = 3,
		of = table.freeze({
			-- moves and cover: one kill
			Dash = 1,
			Updraft = 1,
			Flash = 1,
			Smoke = 1,
			-- damage, area and healing: two
			Molly = 2,
			Firewall = 2,
			Frost = 2,
			ShockDart = 2,
			HealOrb = 2,
			Stim = 2,
			-- nearly a kill by itself: three
			Roller = 3,
			ElectricShock = 3,
		}),
	}),
	-- Magazines a kill puts into the reserve of the gun that made it (a knife or a power: the primary), never past a full
	-- reserve. The magazine in the gun is left as it is (owner 2026-11-30).
	KILL_AMMO_MAGS = 1,
	KILL_HEAL = 15, -- up to this much HP on a credited elimination by a living player

	-- Kills in a row on this client's own screen (ArenaKillFx): the window, the words, the streak of one life.
	MULTI = table.freeze({
		window = 4.5,
		names = table.freeze({ "DOUBLE", "TRIPLE", "QUAD", "RAMPAGE" }),
	}),
	STREAK = table.freeze({ 5, 10, 15 }), -- kills in one life worth saying

	RESPAWN = 3,
	RESPAWN_EARLY = 1.2, -- ...or this soon for whoever asks (RESPAWN on the eliminated card)
	LEAVE_HOLD = 0.5, -- seconds the LOBBY key is held
	PICK_DELAY = 0.9, -- seconds of the death camera before the cards open
	PICK_TIME = 8,
	SPAWN_DEATH = 3, -- seconds: an elimination this soon after a respawn is counted as a spawn kill (stats)
	SHIELD_TIME = 1.5, -- nothing hurts a fresh body for this long, or until it shoots or uses a power
	ENTRY_PICKS_LATE = 2, -- picks on the way in for somebody who joins after stage 1
	READY_WAIT = 12, -- seconds the way in waits for the player's screens before the first cards anyway
	NEW_PICKS = 3, -- the first picks are new powers, then upgrades
	CARDS = 3,
	GLITCH_STAGE = 3, -- Glitched cards at their usual chance from here
	UNDERDOG_STAGE = 4, -- ...and one for certain for the bottom third of the table as this stage starts
	SPAWN_RETRY = 4, -- seconds a body may take before another one is made
	IDLE_KICK = 45, -- seconds without moving, turning or shooting: back to the lobby

	-- A bot's pick and respawn take as long as a person's. It only ever leaves while it is down.
	BOT = table.freeze({
		pick = table.freeze({ 1.6, 4.5 }),
		respawn = table.freeze({ 0, 1.2 }), -- on top of RESPAWN
		join = table.freeze({ 2, 6 }), -- seconds after a seat opens
		enter = table.freeze({ 0.4, 3 }), -- the start of a match
	}),

	-- Where a fighter comes back (ArenaRules.spawnScore).
	SPAWN = table.freeze({
		far = 110, -- an enemy further than this is far enough
		seen = 70, -- studs a spot in an enemy's sight is marked down
		seenRange = 170,
		recent = 45, -- ...and one used in the last `recentFor` seconds
		recentFor = 5,
		jitter = 10,
		tight = 14, -- no spot this near anybody
		checks = 6, -- the best spots by distance whose sight lines are checked
	}),

	-- The winners' cutscene and the results over its last pose; then everybody is in the lobby for the next map's vote
	-- (Lobby ArenaVoteService) and its answer; then the first cards of the next match, which starts once everybody here
	-- has picked (`load` at most), so nobody walks into a fight that began without them.
	INTERMISSION = table.freeze({ results = 12, vote = 12, reveal = 2.5, load = 16, settle = 1.2 }),
	VOTE_MAPS = 3, -- on the ballot (never the one just played)
	PARTY_AGAIN = 60, -- seconds a party's leader leaves somebody who said no, or was just taken along, alone
	VOTE_FACES = 12, -- voters shown on one map's card
	BOT_VOTE = table.freeze({ chance = 0.85, from = 0.12, to = 0.8 }), -- share of the vote a bot's comes in

	TABLE_EVERY = 0.3, -- seconds between two table sends, at most
	POLL = 0.1,
	MATCH_STAT_MARKS = table.freeze({ 60, 180 }), -- seconds of play for the per-match funnels
	TOP_CARDS = 10, -- square cards in the top bar
	TOP_FACES = 3, -- on the results screen

	RATE = table.freeze({
		Arena = { 4, 8 },
		BodyReady = { 4, 8 },
		ArenaTravel = { 1, 2 },
		ArenaVote = { 1.5, 4 },
	}) :: { [string]: { number } },

	MAPS = table.freeze({ BIG_ARENA, DOCKYARD, CANYON, FOUNDRY, OLD_TOWN }) :: { MapEntry },
})
