--!strict
-- A player's skill against bots (vault/01 Design/Bots.md → Skill ladder), on the bot level scale of
-- Config/Bots.SKILL: the level they do a little better than even against. Saved as `prog.bot` (Shared/Progress)
-- and folded once per match. Pure functions, run inside PlayerDataService changes. It only picks bots: nothing
-- the player is paid or shown reads it.

local Config = require(script.Parent.Config.Bots)

export type Saved = { skill: number, n: number } -- n = matches it was measured over

-- What one match showed (MatchService, from the server's own round records).
export type Match = {
	from: number, -- the skill the match started from (the saved one, or the guess)
	seen: number, -- the skill its rounds showed
}

local BotSkill = {}

local MAX_N = 1000

local function finite(n: unknown): number?
	if typeof(n) ~= "number" or n ~= n or math.abs(n) == math.huge then
		return nil
	end
	return n
end

local function clampSkill(n: number): number
	return math.clamp(n, Config.SKILL.floor, #Config.SKILL.ladder - 1)
end

-- Two decimals: enough for a rating, and short in the save.
local function round(n: number): number
	return math.round(n * 100) / 100
end

-- Any stored value to a valid rating, nil when there is none (a save from before it existed).
function BotSkill.clean(raw: unknown): Saved?
	if typeof(raw) ~= "table" then
		return nil
	end
	local t = raw :: { [string]: unknown }
	local skill, n = finite(t.skill), finite(t.n)
	if not skill or not n or n < 1 then
		return nil
	end
	return { skill = round(clampSkill(skill)), n = math.clamp(math.floor(n), 1, MAX_N) }
end

function BotSkill.cleanMatch(raw: unknown): Match?
	if typeof(raw) ~= "table" then
		return nil
	end
	local t = raw :: { [string]: unknown }
	local from, seen = finite(t.from), finite(t.seen)
	if not from or not seen then
		return nil
	end
	return { from = clampSkill(from), seen = clampSkill(seen) }
end

-- The saved rating after a match: big steps while it's new, small ones once it's known.
function BotSkill.fold(saved: Saved?, match: Match): Saved
	local S = Config.SKILL.saved
	local n = if saved then saved.n else 0
	local from = if saved then saved.skill else match.from
	local share = math.max(S.first - S.fade * n, S.least)
	return {
		skill = round(clampSkill(from + (match.seen - from) * share)),
		n = math.min(n + 1, MAX_N),
	}
end

return BotSkill
