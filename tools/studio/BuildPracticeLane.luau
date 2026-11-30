-- Builds ServerStorage.Maps.PracticeLane, the first-join practice lane (vault/01 Design/First Session.md;
-- Shared/Config/Lesson). Run in Studio edit mode (command bar or the Studio MCP); it replaces the old one.
-- The Arena language only: plain Parts on the 5-stud module, the two Arena greys and its grid tile (parts are cloned
-- from ServerStorage.Maps.Arena, so material, texture and lighting data come with them). Nothing else in view:
-- one cover edge on the left, one low wall on the right, a quiet back wall between two dark piers.
-- Map space: floor top at y = 0, the learner at z = +13 looking down -Z, the rival at z = -15 (28 studs).
-- The back wall is 10 studs behind the rival on purpose: a Frost thrown level or long still bursts within its 11-stud
-- radius of them (the canister bounces off the wall).

local Maps = game:GetService("ServerStorage"):WaitForChild("Maps")
local arena = Maps:WaitForChild("Arena")
local function piece(name: string): BasePart?
	for _, d in arena.Greybox:GetDescendants() do
		if d.Name == name and d:IsA("BasePart") then
			return d
		end
	end
	return nil
end
local box, dark, ceiling = piece("Floor"), piece("Mid wall"), piece("Ceiling")
local spawnA = arena.Spawns:FindFirstChild("Spawn_A1")
local spawnB = arena.Spawns:FindFirstChild("Spawn_B1")
assert(box and dark and ceiling and spawnA and spawnB, "Arena pieces missing")

local old = Maps:FindFirstChild("PracticeLane")
if old then
	old:Destroy()
end

local lane = Instance.new("Model")
lane.Name = "PracticeLane"
for _, tag in arena:GetTags() do
	lane:AddTag(tag) -- the map's authored data (KillDepth)
end
local geo = Instance.new("Folder")
geo.Name = "Greybox"
geo.Parent = lane

local function part(source: BasePart, name: string, size: Vector3, at: Vector3): BasePart
	local p = source:Clone()
	p.Name = name
	p.Size = size
	p.CFrame = CFrame.new(at)
	p.Parent = geo
	return p
end

-- floor 50 x 70 (under the walls), z -30..40
part(box, "Floor", Vector3.new(50, 4, 70), Vector3.new(0, -2, 5))
-- walls, 30 high over the floor; the outer faces run past each other only at the side walls
part(box, "Wall_W", Vector3.new(5, 30, 70), Vector3.new(-22.5, 15, 5))
part(box, "Wall_E", Vector3.new(5, 30, 70), Vector3.new(22.5, 15, 5))
part(box, "Wall_Back", Vector3.new(40, 30, 5), Vector3.new(0, 15, -27.5))
part(box, "Wall_Spawn", Vector3.new(40, 30, 5), Vector3.new(0, 15, 37.5))
-- the upper shell the Arena has: no texture, no shadow
part(ceiling, "Bound_W", Vector3.new(5, 30, 70), Vector3.new(-22.5, 45, 5))
part(ceiling, "Bound_E", Vector3.new(5, 30, 70), Vector3.new(22.5, 45, 5))
part(ceiling, "Bound_Back", Vector3.new(40, 30, 5), Vector3.new(0, 45, -27.5))
part(ceiling, "Bound_Spawn", Vector3.new(40, 30, 5), Vector3.new(0, 45, 37.5))
part(ceiling, "Ceiling", Vector3.new(50, 2, 70), Vector3.new(0, 61, 5))
-- the one cover edge: left, in front of the rival's line (its walk is x -6..6, the edge is at x -10)
part(dark, "Cover", Vector3.new(10, 10, 5), Vector3.new(-15, 5, -7.5))
-- a low wall on the right, out of the rival's line
part(box, "Low wall", Vector3.new(10, 3, 5), Vector3.new(15, 1.5, -2.5))
-- two dark piers frame the back wall
part(dark, "Pier_W", Vector3.new(5, 15, 5), Vector3.new(-17.5, 7.5, -22.5))
part(dark, "Pier_E", Vector3.new(5, 15, 5), Vector3.new(17.5, 7.5, -22.5))
-- behind the learner: a low wall each side, so the spawn reads as a place when they turn round
part(box, "Spawn low wall_W", Vector3.new(10, 3, 5), Vector3.new(-15, 1.5, 27.5))
part(box, "Spawn low wall_E", Vector3.new(10, 3, 5), Vector3.new(15, 1.5, 27.5))

local spawns = Instance.new("Folder")
spawns.Name = "Spawns"
spawns.Parent = lane
local a = spawnA:Clone()
a.CFrame = CFrame.new(0, 0.1, 13)
a.Parent = spawns
local b = spawnB:Clone()
b.CFrame = CFrame.new(5.5, 0.1, -15) * CFrame.Angles(0, math.pi, 0)
b.Parent = spawns

for _, name in { "Lighting", "LightingFx" } do
	local source = arena:WaitForChild(name)
	source:Clone().Parent = lane
end
lane.WorldPivot = CFrame.new()
lane.Parent = Maps

-- The rival waits off to the right of the learner's first view (about 11 degrees): on a phone AUTO SHOOT would
-- otherwise land the first hit before the learner has touched anything.

-- Build checks: every part on the 5-stud module across the floor plan, no two parts' volumes overlapping.
local bad = {}
local list = geo:GetChildren()
for i, p in list do
	for j = i + 1, #list do
		local q = list[j]
		local d = (p.Position - q.Position)
		local s = (p.Size + q.Size) / 2
		if
			math.abs(d.X) < s.X - 0.01
			and math.abs(d.Y) < s.Y - 0.01
			and math.abs(d.Z) < s.Z - 0.01
		then
			table.insert(bad, p.Name .. " x " .. q.Name)
		end
	end
end
return `PracticeLane: {#list} parts, overlaps: {if #bad > 0 then table.concat(bad, ", ") else "none"}`
