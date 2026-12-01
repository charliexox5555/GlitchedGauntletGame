--!strict
-- The arena (vault/01 Design/Arena Mode Plan.md): a drop-in free-for-all in the lobby server where powers are drafted
-- on respawn. Numbers only; the rules are Shared/ArenaRules, the loop Server/Services/ArenaService.
-- Step 1 (first playable): Studio only, behind the Workspace attribute `ArenaTest`.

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

return table.freeze({
	TEST_ATTRIBUTE = "ArenaTest", -- Workspace, Studio only
	NO_IDLE_ATTRIBUTE = "ArenaNoIdle", -- Workspace, Studio only: nobody is sent home for standing still
	FIGHTERS_ATTRIBUTE = "ArenaFighters", -- Workspace, Studio only: fill to this many instead (load tests)
	STAGE_ATTRIBUTE = "ArenaStageTime", -- Workspace, Studio only: seconds a stage lasts
	ID = "arena", -- its match id (PlayZone MatchId, ReplicatedStorage.Matches)
	MODE = "arena", -- MatchState "Mode"
	PHASE_BREAK = "Intermission", -- MatchState "Phase" between two matches ("Live" in one, "Waiting" with nobody here)

	MAX_FIGHTERS = 16,
	FILL_TO = 10, -- bots fill up to this many
	TEAM_FIRST = 101, -- fighters' TeamIds count up from here (1 and 2 are a duel's sides)

	STAGES = 6,
	STAGE_TIME = 60,
	-- Most kills wins (owner 2026-11-30: a deathmatch, no points). Assists are shown and decide nothing; a kill heals
	-- nothing (owner 2026-11-30).
	FALL_COST = 1, -- kills you lose for falling off the map
	KNIFE_COST = 1, -- kills you lose for being killed with a knife (owner 2026-11-30)

	-- A power that has been used up comes back for kills in the same life: this many at level 1, 2, 3 (so an upgrade
	-- also brings it back sooner). A respawn fills everything anyway. From `assistFrom` on, an assist counts as a kill.
	POWER_KILLS = table.freeze({ 2, 1, 1 }),
	POWER_ASSIST_FROM = 3,
	-- Magazines a kill puts into the reserve of the gun that made it (a knife or a power: the primary), never past a full
	-- reserve. The magazine in the gun is left as it is (owner 2026-11-30).
	KILL_AMMO_MAGS = 1,

	-- Kills in a row on this client's own screen (ArenaKillFx): the window, the words, the streak of one life.
	MULTI = table.freeze({
		window = 4.5,
		names = table.freeze({ "DOUBLE", "TRIPLE", "QUAD", "RAMPAGE" }),
	}),
	STREAK = table.freeze({ 5, 10, 15 }), -- kills in one life worth saying

	RESPAWN = 3,
	PICK_DELAY = 0.9, -- seconds of the death camera before the cards open
	PICK_TIME = 8,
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

	-- The winners' cutscene and the results over its last pose, the next map's vote, the next match's first cards.
	INTERMISSION = table.freeze({ results = 14, vote = 6, load = 9 }),

	TABLE_EVERY = 0.3, -- seconds between two table sends, at most
	POLL = 0.1,
	TOP_CARDS = 10, -- square cards in the top bar
	TOP_FACES = 3, -- on the results screen

	RATE = table.freeze({
		Arena = { 4, 8 },
		BodyReady = { 4, 8 },
		ArenaTravel = { 1, 2 },
	}) :: { [string]: { number } },

	MAPS = table.freeze({ BIG_ARENA }) :: { MapEntry },
})
