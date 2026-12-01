--!strict
-- Where an arena fighter comes back (vault/01 Design/Arena Mode Plan.md §3): each spot is scored by how far the nearest
-- enemy is, whether one has it in sight and how recently it was used (ArenaRules.spawnScore). Only the best spots by
-- distance get sight lines (Config/Arena SPAWN.checks), so a spawn costs some tens of rays.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Config = require(ReplicatedStorage.Shared.Config.Arena)

local ArenaSpawns = {}

export type Enemy = { position: Vector3, look: Vector3? }

type Spot = { at: CFrame, usedAt: number }

local RULE = Config.SPAWN
local EYE = Vector3.new(0, 4.5, 0)
local rng = Random.new()
local spots: { Spot } = {}
local ignored: { Instance } = {}

-- This map's spots (world space), facing its middle.
function ArenaSpawns.load(pivot: CFrame, points: { Vector3 })
	table.clear(spots)
	local middle = pivot.Position
	for _, p in points do
		local at = pivot:PointToWorldSpace(p)
		local flat = Vector3.new(middle.X, at.Y, middle.Z)
		local away = flat - at
		table.insert(spots, {
			at = if away.Magnitude > 4 then CFrame.lookAt(at, flat) else CFrame.new(at),
			usedAt = -math.huge,
		})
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
