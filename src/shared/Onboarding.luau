--!strict
-- New-player onboarding state and rules (vault/05 Production/Handoff - Onboarding and
-- Bots.md; numbers in Config/Onboarding). Pure: no services, both sides use it.
--
-- Saved in PlayerData as `onb` (2026-11-22, no version bump: older saves get new()):
--   fav      favorite prompts shown so far (0..FAV_MAX_ASKS)
--   favDone  the player favorited the game (or already had): never ask again
--   seen     bitset of the HUD unlock "NEW" pops already seen (Config UNLOCKS bits) and the first-unlock
--            callout (Config FIRST_UNLOCK bit)
-- Published on the player as StateValues "OnbFav", "OnbFavDone", "OnbSeen".
-- Matches played is the saved prog.matches (published "Matches").

local Config = require(script.Parent.Config.Onboarding)
local Loadout = require(script.Parent.Config.Loadout)

export type Onb = {
	fav: number,
	favDone: boolean,
	seen: number,
	analytics: boolean?,
	caseGift: boolean?,
	caseOpened: boolean?,
	skinEquipped: boolean?,
	-- the first-join practice lane (Config/Lesson): "new" = a brand-new save that hasn't been through it, "done",
	-- "skip"; nil = a save from before it existed (never sent there on its own)
	lesson: string?,
	-- which way a new player went first (Config SIDES): "duel" (since 2026-12-03), "practice" or "straight"; nil = a save
	-- from before 2026-11-30, or
	-- the test off. `sideAt` is when (os.time), `visits` how many times they have come in the first week.
	bonus: boolean?, -- the welcome bonus was decided (paid, or not due)
	side: string?,
	sideAt: number?,
	visits: number?,
}

local SIDES: { [string]: boolean } = { duel = true, practice = true, straight = true }
local LESSONS: { [string]: boolean } = { new = true, done = true, skip = true }

local Onboarding = {}

function Onboarding.new(): Onb
	return { fav = 0, favDone = false, seen = 0 }
end

local function whole(n: unknown, max: number): number?
	if typeof(n) == "number" and n == n and n == math.floor(n) and n >= 0 and n <= max then
		return n
	end
	return nil
end

-- Any stored value to a valid Onb (bad fields fall back to their defaults).
function Onboarding.clean(raw: unknown): Onb
	local o = Onboarding.new()
	if typeof(raw) ~= "table" then
		return o
	end
	local t = raw :: { [string]: unknown }
	o.fav = whole(t.fav, Config.FAV_MAX_ASKS) or 0
	o.favDone = t.favDone == true
	o.seen = whole(t.seen, Config.SEEN_MAX) or 0
	o.analytics = if t.analytics == true then true else nil
	o.caseGift = if t.caseGift == true then true else nil
	o.caseOpened = if t.caseOpened == true then true else nil
	o.skinEquipped = if t.skinEquipped == true then true else nil
	o.lesson = if typeof(t.lesson) == "string" and LESSONS[t.lesson] then t.lesson else nil
	o.bonus = if t.bonus == true then true else nil
	o.side = if typeof(t.side) == "string" and SIDES[t.side] then t.side else nil
	o.sideAt = whole(t.sideAt, 2 ^ 40)
	o.visits = whole(t.visits, 10000)
	return o
end

function Onboarding.valid(o: Onb): boolean
	return whole(o.fav, Config.FAV_MAX_ASKS) ~= nil
		and typeof(o.favDone) == "boolean"
		and whole(o.seen, Config.SEEN_MAX) ~= nil
		and (o.analytics == nil or typeof(o.analytics) == "boolean")
		and (o.caseGift == nil or typeof(o.caseGift) == "boolean")
		and (o.caseOpened == nil or typeof(o.caseOpened) == "boolean")
		and (o.skinEquipped == nil or typeof(o.skinEquipped) == "boolean")
		and (o.lesson == nil or LESSONS[o.lesson] == true)
		and (o.bonus == nil or typeof(o.bonus) == "boolean")
		and (o.side == nil or SIDES[o.side] == true)
		and (o.sideAt == nil or whole(o.sideAt, 2 ^ 40) ~= nil)
		and (o.visits == nil or whole(o.visits, 10000) ~= nil)
end

-- Rules ---------------------------------------------------------------------------

-- Beginner 2v2 is offered at this level.
function Onboarding.beginnerOpen(level: number): boolean
	return level < Config.BEGINNER_MAX_LEVEL
end

-- This save goes through the practice lane on joining (Config/Lesson): brand new, not done or skipped, no match yet.
function Onboarding.lessonDue(o: Onb, matches: number): boolean
	return o.lesson == "new" and matches == 0
end

-- The side a brand-new save goes to, by UserId (nil: the test is off).
function Onboarding.sideFor(userId: number): string?
	local S = Config.SIDES
	if not S.on then
		return nil
	end
	local roll = ((userId % 9973) * 7919 + 4253) % 10007 / 10007
	local duel = S.duel or 0
	if roll < duel then
		return "duel"
	end
	return if roll < duel + S.practice then "practice" else "straight"
end

-- Whether this player is guided in the lobby (callouts, spotlights, the goal). The straight side never is.
function Onboarding.guided(side: unknown): boolean
	return side ~= "straight"
end

-- Nothing but the starter guns.
function Onboarding.startersOnly(owned: { [string]: boolean }): boolean
	for _, list in { Loadout.PRIMARIES, Loadout.SECONDARIES } do
		for _, id in list do
			if owned[id] and id ~= Loadout.STARTER.Primary and id ~= Loadout.STARTER.Secondary then
				return false
			end
		end
	end
	return true
end

-- What the welcome bonus tops a new player's coins up to: the cheapest gun.
function Onboarding.welcomeCoins(): number
	local best = math.huge
	for _, price in Loadout.PRICES do
		best = math.min(best, price)
	end
	return if best < math.huge then best else 0
end

-- The cheapest gun they don't own and its price (the goal after the first gun).
function Onboarding.nextGun(owned: { [string]: boolean }): (string?, number)
	local best: string?, price = nil, math.huge
	for _, list in { Loadout.PRIMARIES, Loadout.SECONDARIES } do
		for _, id in list do
			local p = Loadout.PRICES[id]
			if p and not owned[id] and p < price then
				best, price = id, p
			end
		end
	end
	return best, price
end

function Onboarding.isSide(side: unknown): boolean
	return typeof(side) == "string" and SIDES[side] == true
end

-- A new player with no match yet whose next step is the arena: straight in, or the practice behind them.
function Onboarding.firstArenaDue(o: Onb, matches: number): boolean
	return matches == 0
		and o.side ~= nil
		and o.side ~= "duel"
		and (o.side == "straight" or o.lesson ~= "new")
end

-- PLAY skips the menu and queues Beginner 2v2.
function Onboarding.playShortcut(matches: number, level: number): boolean
	return matches < Config.PLAY_SHORTCUT_BELOW and Onboarding.beginnerOpen(level)
end

-- A HUD item is shown (items not in UNLOCKS always are).
function Onboarding.unlocked(id: string, matches: number): boolean
	for _, u in Config.UNLOCKS do
		if u.id == id then
			return matches >= u.at
		end
	end
	return true
end

-- The unlock's bit, or nil for an item that is never locked.
function Onboarding.bitOf(id: string): number?
	for _, u in Config.UNLOCKS do
		if u.id == id then
			return u.bit
		end
	end
	return nil
end

-- A known unlock bit (the server accepts only these).
function Onboarding.isBit(bit: number): boolean
	if bit == Config.FIRST_UNLOCK.bit then
		return true
	end
	for _, u in Config.UNLOCKS do
		if u.bit == bit then
			return true
		end
	end
	return false
end

-- The bit may be marked seen at `matches` played (its menu or callout has appeared by then).
function Onboarding.bitAllowed(bit: number, matches: number): boolean
	if bit == Config.FIRST_UNLOCK.bit then
		return matches >= Config.FIRST_UNLOCK.fromMatches
	end
	for _, u in Config.UNLOCKS do
		if u.bit == bit then
			return Onboarding.unlocked(u.id, matches)
		end
	end
	return false
end

-- The first gun unlock (vault/01 Design/First Ten Minutes.md §13): the gun the Locker callout points at, or nil.
-- Due after FIRST_UNLOCK.fromMatches matches while the player owns only the starter guns, hasn't seen the
-- callout and has the coins for a locked gun: the cheapest one (Locker order on a tie).
function Onboarding.firstUnlock(
	matches: number,
	seen: number,
	owned: { [string]: boolean },
	coins: number
): string?
	local f = Config.FIRST_UNLOCK
	if matches < f.fromMatches or matches >= f.untilMatches or bit32.band(seen, f.bit) ~= 0 then
		return nil
	end
	local best: string? = nil
	for _, list in { Loadout.PRIMARIES, Loadout.SECONDARIES } do
		for _, id in list do
			local starter = id == Loadout.STARTER.Primary or id == Loadout.STARTER.Secondary
			if owned[id] and not starter then
				return nil -- they've bought a gun already
			end
			local price = Loadout.PRICES[id]
			if
				not owned[id]
				and price
				and price <= coins
				and (best == nil or price < (Loadout.PRICES[best] :: number))
			then
				best = id
			end
		end
	end
	return best
end

-- The NEW pop for this unlock is due (unlocked recently, not seen yet).
function Onboarding.newPop(id: string, matches: number, seen: number): boolean
	for _, u in Config.UNLOCKS do
		if u.id == id then
			return matches >= u.at
				and matches < u.at + Config.NEW_WINDOW
				and bit32.band(seen, u.bit) == 0
		end
	end
	return false
end

-- The bit is set in `seen`.
function Onboarding.hasBit(seen: number, bit: number): boolean
	return bit32.band(seen, bit) ~= 0
end

-- The bubble over PLAY (while idle in the lobby).
function Onboarding.bubble(matches: number): boolean
	return matches < Config.BUBBLE_BELOW
end

-- Ask to favorite now? `where`: "lobby" (back in the lobby) or "match" (disabled).
function Onboarding.favAsk(o: Onb, matches: number, where: string): boolean
	if o.favDone or o.fav >= Config.FAV_MAX_ASKS then
		return false
	end
	if where == "lobby" then
		return (o.fav == 0 and matches >= Config.FAV_LOBBY_AFTER)
			or (o.fav == 1 and matches >= Config.FAV_LOBBY_SECOND_AFTER)
	end
	return false
end

return Onboarding
