--!strict
-- Which guns a bot brings to a round (Config/Bots.GUNS; vault/01 Design/Bots.md → Guns). Like a player with the
-- whole Locker: it sticks with a gun that is winning, tries another when it isn't, rarely brings the same one
-- back, and avoids its teammates' gun. Weak bots (low on the skill ladder) get the forgiving guns. Pure.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BotsConfig = require(ReplicatedStorage.Shared.Config.Bots)
local GunLoadout = require(ReplicatedStorage.Shared.GunLoadout)
local LoadoutConfig = require(ReplicatedStorage.Shared.Config.Loadout)

local GUNS = BotsConfig.GUNS

-- A bot's gun memory for the match.
export type History = {
	used: { [string]: boolean },
	primary: string?,
	secondary: string?,
}

local BotLoadout = {}

function BotLoadout.history(): History
	return { used = {}, primary = nil, secondary = nil }
end

-- How likely a bot of `level` is to bring `id` (before what it and its team already carry).
function BotLoadout.weight(id: string, level: number): number
	local row = GUNS.weights[id] or GUNS.default
	local t = math.clamp((level - GUNS.weakAt) / (GUNS.strongAt - GUNS.weakAt), 0, 1)
	return row[1] + (row[2] - row[1]) * t
end

local function roll(
	list: { string },
	level: number,
	history: History,
	teammates: { [string]: boolean },
	rng: Random
): string
	local weights: { number } = {}
	local total = 0
	for i, id in list do
		local w = BotLoadout.weight(id, level)
		if history.used[id] then
			w *= GUNS.repeatWeight
		end
		if teammates[id] then
			w *= GUNS.teammateWeight
		end
		weights[i] = w
		total += w
	end
	local at = rng:NextNumber() * total
	for i, id in list do
		at -= weights[i]
		if at <= 0 and weights[i] > 0 then
			return id
		end
	end
	return list[1]
end

-- The round's pair. `won`: its side won the last round (nil: the first round). `teammates`: guns its bot teammates
-- carry this round. Round 1 hands out only the secondary, so a primary rolled there is only a plan.
function BotLoadout.pick(
	history: History,
	level: number,
	won: boolean?,
	teammates: { [string]: boolean },
	rng: Random
): GunLoadout.Loadout
	local primary, secondary = history.primary, history.secondary
	local keep = if won == false then GUNS.keepLost else GUNS.keepWon
	if not primary or rng:NextNumber() >= keep then
		primary = roll(LoadoutConfig.PRIMARIES, level, history, teammates, rng)
	end
	if not secondary or rng:NextNumber() >= GUNS.keepSidearm then
		secondary = roll(LoadoutConfig.SECONDARIES, level, history, teammates, rng)
	end
	local p, s = primary :: string, secondary :: string
	history.primary, history.secondary = p, s
	history.used[p], history.used[s] = true, true
	return { owned = { [p] = true, [s] = true }, primary = p, secondary = s }
end

return BotLoadout
