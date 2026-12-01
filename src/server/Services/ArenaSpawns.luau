--!strict
-- Where an arena fighter comes back (vault/01 Design/Arena Mode Plan.md §3): each spot is scored by how far the nearest
-- enemy is, whether one has it in sight and how recently it was used (ArenaRules.spawnScore). Only the best spots by
-- distance get sight lines (Config/Arena SPAWN.checks), so a spawn costs some tens of rays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Config = require(ReplicatedStorage.Shared.Config.Arena)

local ArenaSpawns = {}

export type Enemy = { position: Vector3, look: Vector3? }

type Spot = { at: CFrame, usedAt: number, side: number, home: boolean }

local RULE = Config.SPAWN
local EYE = Vector3.new(0, 4.5, 0)
local rng = Random.new()
local spots: { Spot } = {}
local teamSpots: { Spot } = {} -- with the two sides' own (team deathmatch)
local endsAt: { Vector3 } = {} -- the middle of each side's end
local ignored: { Instance } = {}

-- This map's spots (world space), facing its middle. `ends`: the map's own spawns for side 1 and side 2 (its A and B
-- ends); a spot past Config TEAM.endFrom on a side's half is that side's end too.
function ArenaSpawns.load(pivot: CFrame, points: { Vector3 }, ends: { { Vector3 } })
	table.clear(spots)
	table.clear(teamSpots)
	table.clear(endsAt)
	local middle = pivot.Position
	local function facing(at: Vector3): CFrame
		local flat = Vector3.new(middle.X, at.Y, middle.Z)
		return if (flat - at).Magnitude > 4 then CFrame.lookAt(at, flat) else CFrame.new(at)
	end
	for side, list in ends do
		local sum = Vector3.zero
		for _, at in list do
			sum += at
			table.insert(
				teamSpots,
				{ at = facing(at), usedAt = -math.huge, side = side, home = true }
			)
		end
		endsAt[side] = if #list > 0 then sum / #list else middle
	end
	for _, p in points do
		local at = pivot:PointToWorldSpace(p)
		table.insert(spots, { at = facing(at), usedAt = -math.huge, side = 0, home = false })
		for side, centre in endsAt do
			local axis = (centre - middle) * Vector3.new(1, 0, 1)
			if axis.Magnitude > 1 then
				local along = (at - middle):Dot(axis.Unit)
				if along > 0 then
					table.insert(teamSpots, {
						at = facing(at),
						usedAt = -math.huge,
						side = side,
						home = along >= Config.TEAM.endFrom,
					})
				end
			end
		end
	end
end

-- What sight lines go through (bodies, effects).
function ArenaSpawns.ignore(list: { Instance })
	ignored = list
end

local function inSight(at: Vector3, enemies: { Enemy }): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.RespectCanCollide = true
	for _, e in enemies do
		local way = e.position - at
		if
			way.Magnitude <= RULE.seenRange
			and workspace:Raycast(at + EYE, way - EYE + Vector3.yAxis * 1.5, params) == nil
		then
			return true
		end
	end
	return false
end

-- Whether `at` is in `side`'s end.
local function inEnd(side: number, at: Vector3, middle: Vector3): boolean
	local axis = (endsAt[side] - middle) * Vector3.new(1, 0, 1)
	return axis.Magnitude > 1 and (at - middle):Dot(axis.Unit) >= Config.TEAM.endFrom
end

-- The best spot on a side's own half now (team deathmatch: ArenaRules.teamSpot), marked as used.
function ArenaSpawns.chooseFor(side: number, enemies: { Enemy }, pivot: CFrame): CFrame?
	local now = os.clock()
	local intruders: { Enemy } = {}
	for _, e in enemies do
		if inEnd(side, e.position, pivot.Position) then
			table.insert(intruders, e)
		end
	end
	local list: { ArenaRules.TeamSpot } = {}
	local of: { Spot } = {}
	for _, spot in teamSpots do
		if spot.side ~= side then
			continue
		end
		local at = spot.at.Position
		local nearest, intruder = math.huge, math.huge
		for _, e in enemies do
			nearest = math.min(nearest, (e.position - at).Magnitude)
		end
		for _, e in intruders do
			intruder = math.min(intruder, (e.position - at).Magnitude)
		end
		table.insert(
			list,
			{ nearest = nearest, since = now - spot.usedAt, intruder = intruder, home = spot.home }
		)
		table.insert(of, spot)
	end
	local i = ArenaRules.teamSpot(RULE :: any, list, function(): number
		return rng:NextNumber() * RULE.jitter
	end)
	local best = i and of[i]
	if not best then
		return nil
	end
	best.usedAt = now
	return best.at
end

-- The best spot now, marked as used. Nil only when no map is loaded.
function ArenaSpawns.choose(enemies: { Enemy }): CFrame?
	local now = os.clock()
	local list: { { spot: Spot, nearest: number, rough: number } } = {}
	for _, spot in spots do
		local nearest = math.huge
		for _, e in enemies do
			nearest = math.min(nearest, (e.position - spot.at.Position).Magnitude)
		end
		table.insert(list, {
			spot = spot,
			nearest = nearest,
			rough = ArenaRules.spawnScore(RULE, nearest, false, now - spot.usedAt)
				+ rng:NextNumber() * RULE.jitter,
		})
	end
	table.sort(list, function(a, b)
		return a.rough > b.rough
	end)
	local best: Spot? = nil
	local bestScore = -math.huge
	for i, entry in list do
		if i > RULE.checks and best then
			break
		end
		local score = entry.rough
			- (if inSight(entry.spot.at.Position, enemies) then RULE.seen else 0)
		if score > bestScore then
			best, bestScore = entry.spot, score
		end
	end
	if not best then
		return nil
	end
	best.usedAt = now
	return best.at
end

return ArenaSpawns
