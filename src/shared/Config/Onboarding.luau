--!strict
-- New-player onboarding numbers (vault/05 Production/Handoff - Onboarding and Bots.md,
-- owner's decisions 2026-11-22). Data only: Shared/Onboarding reads these, the lobby's
-- OnboardingService / QueueService and the OnboardingController act on them.
-- "Matches" = the saved matches played (PlayerData prog.matches, published "Matches").

export type Round = {
	select: string?, -- "none" hides the pick screen
	kit: { string }?, -- powers already on when the round starts
	offer: any?, -- { ids }, "glitch", or { glitch = { ids } }: those held powers' Glitched cards
	any: boolean?, -- the named powers are dealt whatever is in the player's deck (the practice lane)
}
export type Script = { roundsToWin: number, rounds: { [number]: Round } }

return table.freeze({
	-- The mode new players go to (Lobby Config.MODES id). Their first match goes through the same cross-server queue
	-- as everyone's (owner 2026-11-29: real people first; it used to skip the queue for a match against bots).
	BEGINNER_MODE = "beginner",
	-- Beginner 2v2 is offered (Play menu tile, the server accepts it) below this level.
	BEGINNER_MAX_LEVEL = 5,

	-- New players, two ways (owner 2026-11-30, vault/01 Design/Arena Release Build.md §7): half get the practice lane and
	-- then the arena, half go straight into the arena with its cues on the real fight. By UserId, kept in the save
	-- (Shared/Onboarding.sideFor); only brand-new saves. on = false: everybody gets the practice first.
	-- Since 2026-12-03 (owner: duels are the main mode, vault/05 Production/Analytics Review 2026-12-03.md) a brand-new
	-- save goes on the "duel" side: straight into the Beginner 2v2 queue as soon as its save loads, no lane, no arena
	-- first. The shares are of all new saves, in this order: duel, then practice, the rest straight.
	SIDES = table.freeze({ on = true, duel = 1, practice = 0 }),
	-- Analytics only: a save put on its side at or after `from` (os.time) reports Field 3 as the side plus `suffix`
	-- ("practice2" / "straight2"), so the December 2 release's new players read apart from the Dec 1 cohort.
	-- Game logic keeps the plain side. 1796192949 = 2026-12-02 06:29 UTC.
	SIDE_RUN = table.freeze({ from = 1796192949, suffix = "2" }),
	-- Cues on a first arena fight (client ArenaCueController). Off (owner 2026-11-30: the straight side is plain, nothing
	-- is instructed).
	CUES = table.freeze({
		on = false,
		-- A duel-side player's first duel (2026-12-03): only USE YOUR POWER, because Frost comes already on in round 1
		-- (SCRIPT below) and nothing else has shown them the key.
		duel = true,
		moveStuds = 8,
		longest = 14, -- seconds one stays up, whatever happens
		beat = 0.8, -- between two
	}),
	-- The practice side's guides in the lobby: after the second match the next gun as a goal under the Locker, up to this
	-- many matches; a seat in the next arena match is held while a page is open, for the first `holdMatches` votes, at
	-- most `holdMax` seconds.
	GUIDE = table.freeze({ goalFrom = 2, goalUntil = 10, holdMatches = 2, holdMax = 90 }),
	-- Seconds a first-timer is covered at most while the arena is between two matches.
	FIRST_WAIT_MAX = 60,
	FIRST_ENTRY = table.freeze({ waitForLaneOrSeat = 40, retry = 3, poll = 0.1, ballotPoll = 0.25 }),

	-- PLAY goes straight into the Beginner queue (no menu) while matches played is below this: the first match only.
	-- The player presses it themselves (owner 2026-11-29: no auto-queue on arrival, so they learn where PLAY is);
	-- from the second match on it opens the full mode menu. Was 2 (2026-11-28).
	-- 0 from 2026-11-30 to 2026-12-03 (the arena was first). 1 again since 2026-12-03: duels first, and a new player who
	-- cancelled their first search gets it back with one press.
	PLAY_SHORTCUT_BELOW = 1,

	-- HUD unlocks by matches played. Items not listed are always shown (Locker =
	-- "Weapons", Settings, PLAY). Each unlock gets one NEW pop (bit in `seen`).
	-- These lobby menus are available immediately. The bits still track their NEW callouts.
	UNLOCKS = table.freeze({
		{ id = "BattlePass", at = 0, bit = 16 },
		{ id = "Backpack", at = 0, bit = 4 },
		{ id = "Shop", at = 0, bit = 2 }, -- open from the first visit (2026-11-30)
		{ id = "Party", at = 0, bit = 1 },
	}),
	SEEN_MAX = 31, -- all bits above and FIRST_UNLOCK's set
	-- A NEW pop only shows within this many matches of its unlock (players who were
	-- past it before onboarding shipped never get a pile of old NEW pops).
	NEW_WINDOW = 3,
	NEW_TEXT = "NEW",

	-- The first gun unlock (vault/01 Design/First Session.md): back in the lobby after `fromMatches` matches, owning
	-- only the starter guns and with coins for the cheapest locked one, the Locker icon pulses with `text` and opens
	-- on that gun with its price, the player's coins, UNLOCK and KEEP HAVOC. It stays until one of those is picked
	-- (KEEP sets its `bit` in `seen`, a bought gun ends it by itself) or `untilMatches` matches are played.
	FIRST_UNLOCK = table.freeze({
		fromMatches = 1,
		untilMatches = 4, -- (2 until 2026-11-30: an arena match leads straight into the next one)
		bit = 8,
		text = "NEW GUN",
		keep = "KEEP HAVOC",
	}),

	-- Free SURGE Power Pack granted after completing Match 2.
	PACK_GIFT = table.freeze({ item = "CasePower", afterMatches = 2 }),
	DAILY_NOTICE_MATCHES = 2, -- the daily reward reminder starts after the second match

	-- The old free case for finishing Match 1 (the Starter Case, Config/Skins CASES.Starter). No longer granted
	-- (owner 2026-11-27: too strong, RIVALS doesn't); saves that still hold one keep it and open it from the
	-- Backpack like any case. Only the admin "start full onboarding" reset still clears it.
	FIRST_MATCH_CASE = "CaseStarter",

	-- The bouncing "Join the queue to start playing!" bubble over PLAY: shown while
	-- idle in the lobby with fewer matches played than this (RIVALS: ≤ 3 duels).
	BUBBLE_BELOW = 4,
	BUBBLE_TEXT = "Play a duel!",
	BUBBLE_TEXT_FIRST = "Play your first duel!", -- before the first match: the one thing to do
	PLAY_SUB_NEW = "BEGINNER 2V2", -- PLAY's sub-line while it goes straight to Beginner

	-- Favorite prompts (AvatarEditorService:PromptSetFavorite): at most this many asks
	-- per player ever; the first back in the lobby after match 3, the second back in
	-- the lobby after match 4 if the first was declined (never mid-match).
	FAV_MAX_ASKS = 2,
	FAV_LOBBY_AFTER = 3, -- matches played before the first lobby ask
	FAV_LOBBY_SECOND_AFTER = 4, -- matches played before the second lobby ask
	FAV_LOBBY_DELAY = 2.5, -- seconds after the lobby is ready (after the HUD entrance)

	-- Beginner 2v2: every enemy drawn solid red on your screen until YOU first hit them (owner 2026-11-22;
	-- RIVALS' red figures). Per viewer, for the whole match (a hit enemy stays plain after respawning).
	RED_ENEMY = table.freeze({
		-- neon (owner 2026-11-23: "more neon and pulsing a bit ... seen through walls")
		fill = Color3.fromRGB(255, 28, 52),
		outline = Color3.fromRGB(255, 120, 135),
		outlineTransparency = 0,
		fillLow = 0.05, -- fill transparency at the pulse's strongest
		fillHigh = 0.4, -- ...and at its softest
		pulseTime = 1.1, -- seconds per pulse
		throughWalls = true, -- AlwaysOnTop: shown behind cover too
		scan = 0.25, -- seconds between passes that pick up spawns, respawns and the watched view
	}),

	-- A Beginner match with a new player in it, round by round (vault/01 Design/First Session.md): the real loadout
	-- and rules from round 1, only the draft scripted, and the same script for everyone in the match (mixed groups
	-- play one sequence; MatchService sets the index from its least experienced player). Index 1 = someone's very
	-- first match, 2 = someone's second. DraftService deals from it, MatchService hides a `select = "none"` round's
	-- pick screen and reads `roundsToWin`. A named power not in a player's deck is left out of their cards.
	--   roundsToWin: first to this (keep 4 so Onboarding_v3 funnel step indices stay unchanged).
	--   select = "none": no pick screen; the round starts with `kit` already on (just the 3-2-1).
	--   offer = { ids }: only these new powers; "glitch": only the Glitched card (on the first level-1 power).
	--   Rounds not listed deal the normal power cards (still focused: no empty columns).
	-- Empty from 2026-11-29 (owner: "Beginner 2v2 is just like a regular game") while the practice lane taught the
	-- powers. Since 2026-12-03 (duels first, no lane): someone's very first match starts fighting at once, Frost
	-- already on and no pick screen in round 1, so the first card pick comes after a fight (as a reward, not homework).
	-- Every later round deals the normal cards. The practice lane has its own script (LessonService).
	SCRIPT = table.freeze({
		table.freeze({
			roundsToWin = 4,
			rounds = table.freeze({
				[1] = table.freeze({ select = "none", kit = { "Frost" } }),
			}),
		}),
	}) :: { Script },
	-- A `select = "none"` round: seconds before its 3-2-1 (time for everyone to spawn behind the barrier).
	HIDDEN_SELECT_TIME = 1.5,

	-- OnboardingRequest token bucket { perSecond, burst }.
	RATE = { 0.5, 4 },
})
