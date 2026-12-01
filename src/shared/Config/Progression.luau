--!strict
-- Levels, XP, the win streak and the coin streak save (vault/01 Design/Progression.md,
-- owner's answers 2026-11-22). Data only: PlayerData stores, ProgressionService (match end)
-- and StreakSaveService (lobby) read these. Coin prices get their release pass with the Shop.

local XP = table.freeze({
	finish = 20, -- played the match to the end (leavers get nothing)
	win = 30, -- on top, for the winning side
	roundWon = 4, -- per round your side took
	roundWonMax = 20,
	kill = 2,
	killMax = 20,
	botsOnlyScale = 0.5, -- no real player on the other side: half XP
})

-- The arena, both modes (vault/01 Design/Arena Release Build.md §4; Shared/ArenaPay). `time` x the share of the match
-- played; nothing under minSeconds. Bots only: XP.botsOnlyScale, as in duels.
local ARENA_XP = table.freeze({
	minSeconds = 60,
	time = 40,
	kill = 2,
	assist = 1, -- inside killMax
	killMax = 40,
	place = table.freeze({ 30, 20, 12 }), -- free-for-all
	half = 6, -- the rest of the top half
	win = 24, -- the winning team
	matchSeconds = 180, -- it counts as a match played after this long, finished or not (or finished with half played)
	streakShare = 0.5, -- of a match played before it is a win, a loss or (left) a loss
})

-- XP to go from `level` to the next: 100, 120, 140 ... flat from FLAT_FROM.
local CURVE = table.freeze({
	base = 100,
	step = 20,
	cap = 1000,
})

local function xpToNext(level: number): number
	return math.min(CURVE.base + CURVE.step * (math.max(level, 1) - 1), CURVE.cap)
end

local STREAK = table.freeze({
	-- A win against the same real opponent counts for the streak at most this
	-- many times per UTC day (stops two friends trading wins). XP still counts.
	sameOpponentPerDay = 3,
	opponentMemory = 40, -- opponents remembered per day (oldest dropped)
	max = 1_000_000,
})

local SAVE = table.freeze({
	minStreak = 2, -- smaller lost streaks aren't offered (3 until the arena: a free-for-all win is first place only)
	seconds = 15 * 60, -- the offer lasts this long (real time, keeps counting offline)
	basePrice = 150, -- coins; doubles with each save in a row (owner 2026-11-30: dearer, a deathmatch win is harder)
	maxPrice = 2400,
	confirmRate = 1.0, -- seconds between SaveStreak requests per player
})

local function savePrice(savesInRow: number): number
	return math.min(SAVE.basePrice * 2 ^ math.max(savesInRow, 0), SAVE.maxPrice)
end

-- A reward on every level-up (vault/01 Design/Level Rewards.md, owner 2026-11-28: "just give coins, rarely
-- tickets and maybe charm case"). Shared/LevelRewards reads it; ProgressionService pays it in the match write.
-- Coins: min(coinsBase + coinsPerLevel x level, coinsMax). On top, one extra (the first that fits): every
-- bigBoxEvery levels the bigBox, else every boxEvery levels the box, else every ticketEvery levels one Ticket.
local LEVEL_REWARDS = table.freeze({
	coinsBase = 40,
	coinsPerLevel = 10, -- level 2: 60, level 10: 140, level 16+: 200
	coinsMax = 200,
	firstTicketLevel = 2, -- welcome Ticket at level 2 so new players experience a 3D Case Opening early
	ticketEvery = 5, -- 5, 15, 25 ... (the tens give a box instead)
	boxEvery = 10,
	box = "CaseStrikeBox",
	bigBoxEvery = 50,
	bigBox = "CaseOverdriveBox",
	maxPerWrite = 50, -- level-ups paid in one write (an admin jump can't loop for ever)
})

return table.freeze({
	XP = XP,
	ARENA_XP = ARENA_XP,
	CURVE = CURVE,
	xpToNext = xpToNext,
	MAX_LEVEL = 100_000,
	STREAK = STREAK,
	SAVE = SAVE,
	savePrice = savePrice,
	LEVEL_REWARDS = LEVEL_REWARDS,
})
