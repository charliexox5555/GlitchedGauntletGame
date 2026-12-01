--!nocheck
-- The arena portal, "The Deck" (vault/02 Art/Arena Portal.md). Placement record run through the Studio MCP; rebuilds
-- Workspace.LobbyV5.Shell.Duels.ArenaGate from ServerStorage.V5Kit.ArenaPortalKit (asset 95851763974683, Blender
-- tools/blender/arena_portal/gate.py). Owner 2026-11-30: it stands over the chasm where the two middle 1v1 bays were;
-- they and the gantry line at x 0 go to ServerStorage.V5Retired (tags off), six bays stay.
-- The motion is LobbyClient/Controllers/ArenaPortalFx, which finds the model by the tag `ArenaPortalGate`.
-- Local axes of the gate frame Gf: x = world -x, y = up from the floor, z = into the chasm.

local CS = game:GetService("CollectionService")
local SS = game:GetService("ServerStorage")
assert(game.PlaceId == 71551303511506)
local S = require(SS.V5Kit.LobbySigns:Clone())
local K = S.K
local V = Vector3.new
local L = K.L
local duels = workspace.LobbyV5.Shell.Duels
local kit = SS.V5Kit.ArenaPortalKit

local GOLD = Color3.fromHex("FFB627")
local LOOK = {
	hull = L.dark,
	hull2 = K.look("Metal 2022", Color3.fromRGB(78, 80, 86)),
	steel = K.look("Metal 2022", Color3.fromRGB(112, 113, 117)),
	bone = K.look("Concrete-02a", Color3.fromRGB(196, 193, 185)),
	ink = K.look(nil, Color3.fromRGB(22, 23, 26), Enum.Material.SmoothPlastic),
	glow = K.neon(Color3.fromRGB(206, 138, 40)),
}
local TEX = {
	flow = "rbxassetid://83661732626758",
	deal = "rbxassetid://105166439140433",
	mini = "rbxassetid://130747401601290",
}

-- ---------------------------------------------------------------- what makes room
local retired = SS:FindFirstChild("V5Retired") or Instance.new("Folder")
retired.Name = "V5Retired"
retired.Parent = SS
local function retire(inst)
	if not inst then
		return
	end
	for _, d in inst:GetDescendants() do
		for _, t in CS:GetTags(d) do
			CS:RemoveTag(d, t)
		end
	end
	inst.Parent = retired
end
retire(duels.QueueBays:FindFirstChild("Bay_04_1v1"))
retire(duels.QueueBays:FindFirstChild("Bay_05_1v1"))
retire(duels.Gantry:FindFirstChild("Line_0"))
for _, b in duels.Decor:GetChildren() do
	if b.Name == "Bollard" and math.abs(b:GetPivot().Position.X) < 1 then
		retire(b)
	end
end

local old = duels:FindFirstChild("ArenaGate")
if old then
	old:Destroy()
end
local root = K.model(nil, "ArenaGate")
root.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

-- ---------------------------------------------------------------- frames and meshes
local FRONT_Z = -104 -- hub-local z of the gate's front face
local Gf = CFrame.new(K.O + V(0, -1, FRONT_Z)) * CFrame.Angles(0, math.pi, 0)
local tpl = {}
for _, d in kit:GetDescendants() do
	if d:IsA("MeshPart") then
		tpl[d.Name] = d
	end
end
-- clones every <piece>_<role> mesh into `parent` in frame F, scaled about the frame's origin
local function piece(parent, name, F, scale, looks)
	local out = {}
	for n, t in tpl do
		local pc, role = string.match(n, "^(%a+)_(%w+)$")
		if pc == name then
			local p = t:Clone()
			p.Name = role
			p.Anchored = true
			p.Size = t.Size * scale
			p.CFrame = F * CFrame.new(t.Position * scale)
			local lk = (looks and looks[role]) or LOOK[role]
			p.Material = lk.mat
			p.MaterialVariant = lk.var or ""
			p.Color = lk.col
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CollisionFidelity = Enum.CollisionFidelity.Box
			p.RenderFidelity = Enum.RenderFidelity.Automatic
			p.CastShadow = role ~= "glow"
			p.Parent = parent
			out[role] = p
		end
	end
	return out
end

-- ---------------------------------------------------------------- the platform (Parts, hub-local)
local plat = K.model(root, "Platform")
local slab = K.look("Concrete-02a", Color3.fromRGB(150, 148, 144))
local rim = K.look("Concrete-02a", Color3.fromRGB(176, 174, 170))
local TOP = -1
K.box(plat, "SlabFront", V(-23.4, -2.6, -97), V(23.4, TOP, -103.2), slab)
K.box(plat, "SlabW", V(-23.4, -2.6, -103.2), V(-15.6, TOP, -112), slab)
K.box(plat, "SlabE", V(11.2, -2.6, -103.2), V(23.4, TOP, -112), slab)
-- a dark inlay road up to the threshold, its edges lit
K.box(plat, "Road", V(-7.4, -1.12, -97.05), V(7.4, TOP + 0.04, -103.15), L.plate)
for _, s in { -1, 1 } do
	K.box(plat, "RoadEdge", V(s * 7.4, -1.1, -97.1), V(s * 8.1, TOP + 0.12, -103.1), rim)
	K.ghost(
		K.box(
			plat,
			"RoadLight",
			V(s * 7.0, -1.05, -97.2),
			V(s * 7.2, TOP + 0.07, -103.0),
			LOOK.glow
		)
	).Name =
		"RoadLight"
end
-- kerbs along the outside, sloped inward
for _, s in { -1, 1 } do
	K.box(plat, "Kerb", V(s * 22.2, -1.0, -97), V(s * 23.4, -0.5, -112), rim)
	K.tri(
		plat,
		"KerbSlope",
		V(s * 22.2, -1.0, -104.5),
		V(0, 1, 0),
		0.5,
		V(-s, 0, 0),
		0.9,
		V(0, 0, 1),
		15,
		rim
	)
end
-- under-frame: edge beams, joists, and the two girders the stack runs out on, let into the rock
K.box(plat, "EdgeBeam", V(-23.2, -4.2, -97.3), V(23.2, -2.6, -98.5), L.dark)
K.box(plat, "BackBeamW", V(-23.2, -4.2, -110.8), V(-13.2, -2.6, -111.8), L.dark)
K.box(plat, "BackBeamE", V(9.4, -4.2, -110.8), V(23.2, -2.6, -111.8), L.dark)
for _, x in { -22.4, -16.6, 13.0, 22.4 } do
	K.box(plat, "Joist", V(x - 0.4, -4.1, -98.5), V(x + 0.4, -2.6, -110.8), L.dark)
end
for _, s in { -1, 1 } do
	local x = s * 5.2
	K.box(plat, "Girder", V(x - 0.7, -8.6, -97.6), V(x + 0.7, -6.4, -143), L.steel)
	K.box(plat, "GirderTop", V(x - 1.2, -6.4, -97.5), V(x + 1.2, -6.0, -143), L.dark)
	K.box(plat, "GirderFoot", V(x - 1.2, -9.0, -97.5), V(x + 1.2, -8.6, -143), L.dark)
	for _, z in { -101, -108, -115, -122, -129 } do
		K.box(plat, "Stiffener", V(x - 1.05, -8.6, z - 0.15), V(x + 1.05, -6.4, z + 0.15), L.dark)
	end
	-- corbel into the far rock
	K.box(plat, "Corbel", V(x - 2.0, -11.4, -134.5), V(x + 2.0, -9.0, -144), rim)
	K.tri(
		plat,
		"CorbelCut",
		V(x, -11.4, -134.5),
		V(0, 1, 0),
		2.4,
		V(0, 0, 1),
		2.6,
		V(1, 0, 0),
		4.0,
		rim
	)
end
for _, z in { -112.5, -119.5, -126.5, -133.0 } do
	K.box(plat, "CrossTie", V(-4.5, -8.0, z - 0.35), V(4.5, -7.0, z + 0.35), L.steel)
end
for _, s in { -1, 1 } do
	K.box(plat, "Bracket", V(s * 23.2, -4.0, -97.6), V(s * 25.2, -2.9, -98.5), L.dark)
end
-- rails: the bays' own pattern
local railSteel = K.look("Metal 2022", Color3.fromRGB(150, 152, 156))
local function rail(name, a, b, n, first)
	local m = K.model(plat, name)
	local dir = b - a
	for i = first or 0, n do
		local p = a + dir * (i / n)
		K.box(m, "Post", p + V(-0.25, 0, -0.25), p + V(0.25, 3.6, 0.25), L.dark)
	end
	local u = dir.Unit
	local side = V(math.abs(u.Z), 0, math.abs(u.X))
	for _, t in { { "TopRail", 3.2, 0.2 }, { "MidRail", 1.7, 0.14 } } do
		K.box(
			m,
			t[1],
			a + V(0, t[2] - t[3], 0) - side * t[3],
			b + V(0, t[2] + t[3], 0) + side * t[3],
			railSteel
		)
	end
	local c = K.box(m, "Collider", a - side * 0.1, b + side * 0.1 + V(0, 14, 0), railSteel)
	c.Transparency = 1
	c.CastShadow = false
end
rail("Rail_W", V(-22.8, -1, -97.6), V(-22.8, -1, -111.5), 3)
rail("Rail_E", V(22.8, -1, -97.6), V(22.8, -1, -111.5), 3)
rail("Rail_BackW", V(-22.8, -1, -111.5), V(-16.2, -1, -111.5), 1, 1)
rail("Rail_BackE", V(22.8, -1, -111.5), V(20.6, -1, -111.5), 1, 1)
-- knee braces: the runways now span 52 between the lines at +/-26
for _, s in { -1, 1 } do
	do
		local z = -124
		local A, B = K.O + V(s * 25.4, 19.6, z), K.O + V(s * 18.8, 26.2, z)
		K.part(plat, "Knee", V(1.0, 1.0, (B - A).Magnitude), CFrame.lookAt((A + B) / 2, B), L.steel)
		K.box(plat, "KneeShoe", V(s * 24.6, 18.6, z - 0.8), V(s * 25.6, 21.0, z + 0.8), L.dark)
		K.box(plat, "KneeHead", V(s * 17.6, 25.5, z - 0.8), V(s * 20.2, 26.2, z + 0.8), L.dark)
	end
	-- in front the signs hang there: a short gusset instead
	K.tri(
		plat,
		"Gusset",
		V(s * 25.05, 26.15, -98),
		V(0, -1, 0),
		2.6,
		V(-s, 0, 0),
		2.6,
		V(0, 0, 1),
		0.9,
		L.steel
	)
end
-- the floor runners on the deck: chevrons from the tunnel to the threshold (ArenaPortalFx runs light along them)
local chev = K.model(root, "Chevrons")
for i = 1, 7 do
	local z = -64 - (i - 1) * 4.6
	local pair = K.model(chev, "Chevron_" .. i)
	for _, s in { -1, 1 } do
		local A, B = K.O + V(0, -0.94, z - 0.9), K.O + V(s * 2.5, -0.94, z + 0.3)
		local p = K.part(
			pair,
			"Arm",
			V(0.36, 0.05, (B - A).Magnitude),
			CFrame.lookAt((A + B) / 2, B),
			LOOK.glow
		)
		K.ghost(p)
	end
end

-- ---------------------------------------------------------------- the gate
local gate = K.model(root, "Gate")
piece(gate, "Gate", Gf, 1)
local feet = K.model(root, "Feet")
for _, n in { "FootL", "FootR", "Brace" } do
	piece(K.model(feet, n), n, Gf, 1)
end
-- colliders: the two legs, the feet, the floor in the throat and the wall behind it (nobody falls into the stack)
local col = K.model(root, "Colliders")
local function solid(name, a, b)
	local p = K.box(col, name, a, b, L.dark)
	p.Transparency = 1
	p.CastShadow = false
	return p
end
solid("Throat", V(-12.5, -3, -103.1), V(9.5, -1, -113))
solid("Back", V(-14, -1, -112), V(16, 24, -112.8))
solid("FootW", V(-20.7, -1, -101.4), V(-12.9, 0.6, -111.4))
solid("FootW2", V(-19.2, -1, -102.5), V(-12.4, 4.6, -110.4))
solid("FootE", V(8.4, -1, -101.4), V(20.4, 0.6, -111.4))
solid("FootE2", V(8.9, -1, -102.5), V(15.0, 2.4, -110.4))
for _, s in { -1, 1 } do
	-- a leaning leg is three steps of box
	for i = 0, 2 do
		local y = -1 + i * 7.2
		local lean = math.tan(math.rad(12)) * (y + 1 + 3.6 - 10.75)
		local x = s * 10.3 + lean
		solid("Leg", V(x - 1.6, y, -103.6), V(x + 1.6, y + 7.2, -109.2))
	end
end

-- the walk-in part (server: ArenaDoorService; state attributes land on it)
local door = K.box(root, "Door", V(-7.6, -1, -108.6), V(7.6, 17, -111), L.dark)
door.Transparency = 1
door.CanCollide = false
door.CanQuery = false
door.CastShadow = false
CS:AddTag(door, "ArenaPortal")

-- ---------------------------------------------------------------- the stack
local stack = K.model(root, "Stack")
local LEAVES, FOCUS = 8, 9.2
for i = 1, LEAVES do
	local t = (i - 1) / (LEAVES - 1)
	local s = 0.955 - 0.40 * t
	local depth = 6.5 + (i - 1) * 3
	local m = K.model(stack, "Leaf_" .. i)
	m:SetAttribute("Scale", s)
	m:SetAttribute("Depth", depth)
	local glowCol = Color3.fromRGB(190, 104, 12):Lerp(Color3.fromRGB(222, 164, 106), t)
	piece(m, "Leaf", Gf * CFrame.new(0, FOCUS * (1 - s), depth), s, {
		hull = i % 2 == 0 and LOOK.hull2 or LOOK.hull,
		hull2 = i % 2 == 0 and LOOK.steel or LOOK.hull2,
		glow = K.neon(glowCol),
	})
end
root:SetAttribute("Focus", FOCUS)

-- the end card: at the bottom of the stack it carries the map's picture; it comes forward and shuts the mouth
local ec = K.model(root, "EndCard")
local ES, ED = 0.47, 30.2
ec:SetAttribute("Scale", ES)
ec:SetAttribute("Depth", ED)
local ecF = Gf * CFrame.new(0, FOCUS * (1 - ES), ED)
piece(ec, "Card", ecF, ES)
local pic = K.part(
	ec,
	"Pic",
	V(13.9, 15.98, 0.05) * ES,
	ecF * CFrame.new(0.062 * ES, 10.75 * ES, 0.16 * ES),
	K.paint(Color3.new(0, 0, 0))
)
pic.Size = V(13.9 * ES, 15.98 * ES, 0.05)
pic.Transparency = 1
K.ghost(pic)
local g = Instance.new("SurfaceGui")
g.Name = "Gui"
g.Face = Enum.NormalId.Front
g.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
g.CanvasSize = Vector2.new(556, 640)
g.LightInfluence = 0
g.Brightness = 1.15
g.Parent = pic
for _, n in { "Under", "Over" } do
	local im = Instance.new("ImageLabel")
	im.Name = n
	im.BackgroundTransparency = 1
	im.Size = UDim2.fromScale(1, 1)
	im.ImageTransparency = 1
	im.ZIndex = n == "Over" and 2 or 1
	im.Parent = g
end

-- ---------------------------------------------------------------- the fan behind the gate
local fan = K.model(root, "Fan")
for i, f in
	{
		{ x = -15.8, z = 8.2, a = -8, s = 0.74 },
		{ x = -16.8, z = 10.2, a = -17, s = 0.67 },
		{ x = 16.2, z = 8.2, a = 3, s = 0.63 },
		{ x = 16.6, z = 10.2, a = 13, s = 0.58 },
	}
do
	local m = K.model(fan, "Card_" .. i)
	-- world x = -local x, and a turn to the right in the world is a turn to the left here
	local F = Gf * CFrame.new(-f.x, -1.2, f.z) * CFrame.Angles(0, 0, math.rad(f.a))
	m:SetAttribute("Home", F)
	m:SetAttribute("Turn", f.a)
	piece(m, "Card", F, f.s)
end

-- ---------------------------------------------------------------- loose power cards in the mouth
local minis = K.model(root, "Minis")
for i, c in
	{
		{ p = V(5.1, 14.4, 3.4), r = V(6, 14, -8), s = 1.05 },
		{ p = V(-6.2, 16.6, 8.2), r = V(-8, -18, 10), s = 1.0 },
		{ p = V(3.2, 17.4, 11.2), r = V(4, 20, 6), s = 0.95 },
		{ p = V(-4.8, 11.4, 14.2), r = V(-4, -22, -12), s = 0.95 },
		{ p = V(4.0, 10.6, 17.2), r = V(6, 18, 14), s = 0.9 },
	}
do
	local m = K.model(minis, "Mini_" .. i)
	local F = Gf
		* CFrame.new(c.p)
		* CFrame.Angles(math.rad(c.r.X), math.rad(c.r.Y), math.rad(c.r.Z))
	m:SetAttribute("Home", F)
	local parts = piece(m, "Mini", F, c.s)
	local face = K.part(
		m,
		"Face",
		V(1.5, 1.5, 0.02) * c.s,
		F * CFrame.new(0, 0, 0.0),
		K.paint(Color3.new(0, 0, 0))
	)
	face.Size = V(1.5 * c.s, 1.5 * c.s, 0.02)
	face.Transparency = 1
	K.ghost(face)
	local d = Instance.new("Decal")
	d.Name = "Icon"
	d.Face = Enum.NormalId.Front
	d.Parent = face
	parts.bone.CastShadow = false
end

-- ---------------------------------------------------------------- effect anchors (the controller drives them)
local fx = K.model(root, "Fx")
local function anchor(name, cf, size)
	local p = K.part(fx, name, size or V(0.4, 0.4, 0.4), cf, K.paint(Color3.new(0, 0, 0)))
	p.Transparency = 1
	K.ghost(p)
	return p
end
-- the surface: three beams filling the slanted opening, at three depths, each drifting its own way
local lean = math.tan(math.rad(12))
local function sheet(name, depth, scale, texture, speed, length, transp, colour, light)
	local p = anchor(name, Gf * CFrame.new(0, 0, depth))
	local function att(n, h)
		local a = Instance.new("Attachment")
		a.Name = n
		-- local x is mirrored: leaning to the world's right is -x here
		local y = FOCUS + (h - FOCUS) * scale
		a.CFrame = CFrame.new(-(h - 10.75) * lean * scale, y, 0)
			* CFrame.Angles(0, 0, math.rad(90 + 12))
		a.Parent = p
		return a
	end
	local b = Instance.new("Beam")
	b.Name = "Sheet"
	b.Attachment0 = att("A0", -1.6)
	b.Attachment1 = att("A1", 23.0)
	b.Width0 = 16.6 * scale
	b.Width1 = 16.6 * scale
	b.FaceCamera = false
	b.Segments = 1
	b.Texture = texture
	b.TextureMode = Enum.TextureMode.Static
	b.TextureLength = length
	b.TextureSpeed = speed
	b.Color = ColorSequence.new(colour)
	b.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.16, transp),
		NumberSequenceKeypoint.new(0.8, transp),
		NumberSequenceKeypoint.new(1, 1),
	})
	b.LightEmission = light
	b.LightInfluence = 0
	b.Brightness = 1
	b.Parent = p
	return b
end
sheet("SheetNear", 5.6, 1, TEX.deal, -0.05, 15, 0.55, Color3.fromRGB(255, 190, 84), 0.7)
sheet("SheetMid", 14.6, 0.83, TEX.flow, 0.22, 20, 0.35, Color3.fromRGB(255, 206, 120), 0.8)
sheet("SheetFar", 24.4, 0.63, TEX.deal, 0.12, 6, 0.3, Color3.fromRGB(255, 226, 170), 0.8)
-- lights: two in the stack, one over the road
local function light(name, pos, col, b, r)
	local p = anchor(name, Gf * CFrame.new(pos))
	local l = K.point(p, col, b, r)
	return p
end
light("LightNear", V(0, 10, 6.5), Color3.fromRGB(255, 178, 74), 1.6, 20)
light("LightDeep", V(0, 9, 19), Color3.fromRGB(255, 206, 130), 1.6, 18)
do
	local p = anchor("LightRoad", Gf * CFrame.new(0, 19, -1.2) * CFrame.Angles(math.rad(-22), 0, 0))
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Bottom
	s.Color = Color3.fromRGB(255, 190, 96)
	s.Brightness = 2.2
	s.Range = 30
	s.Angle = 80
	s.Shadows = false
	s.Parent = p
end
-- cards drawn in from the room toward the mouth, and the burst when somebody goes through
local function emitter(parent, name, props)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
	return e
end
local mouth = anchor("Mouth", Gf * CFrame.new(0, 10.5, 1.0), V(15, 18, 1))
emitter(mouth, "Draw", {
	Texture = TEX.mini,
	Color = ColorSequence.new(Color3.fromRGB(255, 190, 84), Color3.fromRGB(255, 232, 180)),
	LightEmission = 0.5,
	LightInfluence = 0,
	Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.15, 0.62),
		NumberSequenceKeypoint.new(1, 0.16),
	}),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.15),
		NumberSequenceKeypoint.new(0.85, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Lifetime = NumberRange.new(2.2, 3.2),
	Rate = 9,
	Speed = NumberRange.new(6, 9.5),
	EmissionDirection = Enum.NormalId.Back,
	SpreadAngle = Vector2.new(3, 3),
	Rotation = NumberRange.new(-25, 25),
	RotSpeed = NumberRange.new(-40, 40),
	Shape = Enum.ParticleEmitterShape.Box,
	ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
})
emitter(mouth, "Burst", {
	Texture = TEX.mini,
	Color = ColorSequence.new(Color3.fromRGB(255, 216, 140)),
	LightEmission = 0.6,
	LightInfluence = 0,
	Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(1, 0.2),
	}),
	Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	}),
	Lifetime = NumberRange.new(0.45, 0.9),
	Enabled = false,
	Rate = 0,
	Speed = NumberRange.new(10, 24),
	Drag = 3,
	EmissionDirection = Enum.NormalId.Front,
	SpreadAngle = Vector2.new(60, 60),
	Rotation = NumberRange.new(-180, 180),
	RotSpeed = NumberRange.new(-260, 260),
})
anchor("Sound", Gf * CFrame.new(0, 10, 3))

-- ---------------------------------------------------------------- the two signs, hung like the bays' own
local signs = K.model(root, "Signs")
S.EMBLEM.deck = function(F, m, u, t, lk, dark)
	-- two slanted cards, one behind the other
	S.slant(
		F * CFrame.new(0.34 * u, 0.2 * u, 0),
		m,
		"CardBack",
		1.0 * u,
		1.5 * u,
		0.18 * u,
		0,
		t * 0.5,
		K.paint(K.dim(GOLD, 0.45))
	)
	S.slant(
		F * CFrame.new(-0.22 * u, -0.1 * u, 0),
		m,
		"CardFront",
		1.0 * u,
		1.5 * u,
		0.18 * u,
		0,
		t,
		lk
	)
end
S.sign(K.frame(V(-17.6, 24.1, -97.8), V(0, 0, 1)), signs, {
	name = "Sign",
	word = "ARENA",
	sub = "WALK IN",
	col = GOLD,
	emblem = "deck",
	h = 3.2,
	hang = 2.0,
})
-- the status plate: two lines only, text set by the controller
local Fp = K.frame(V(20.0, 24.1, -97.8), V(0, 0, 1))
	* CFrame.Angles(math.rad(12), 0, 0)
	* CFrame.new(0, -1.9, 0)
local sp = K.model(signs, "Status")
S.slant(Fp, sp, "Frame", 8.4, 3.8, 0.75, -0.5, 0.05, L.steel)
S.slant(Fp, sp, "Plate", 7.8, 3.2, 0.64, -0.3, 0.4, L.plate)
K.ghost(K.lpart(Fp, sp, "InlayTop", V(-3.2, 1.22, 0.4), V(3.6, 1.34, 0.45), LOOK.glow))
K.ghost(K.lpart(Fp, sp, "InlayBottom", V(-3.6, -1.34, 0.4), V(3.2, -1.22, 0.45), LOOK.glow))
for _, x in { -2.6, 2.6 } do
	local Fh = K.frame(V(20.0, 24.1, -97.8), V(0, 0, 1))
	K.lpart(Fh, sp, "Rod", V(x - 0.09, 0, -0.29), V(x + 0.09, 2.0, -0.11), L.steel)
	K.lpart(Fh, sp, "Clamp", V(x - 0.3, -0.25, -0.5), V(x + 0.3, 0.3, 0.1), L.dark)
	K.lpart(Fh, sp, "Plate2", V(x - 0.45, 2.0, -0.65), V(x + 0.45, 2.15, 0.25), L.dark)
end
local face = K.part(
	sp,
	"Face",
	V(6.6, 2.4, 0.02),
	Fp * CFrame.new(0, 0, 0.43) * CFrame.Angles(0, math.pi, 0),
	K.paint(Color3.new(0, 0, 0))
)
face.Transparency = 1
K.ghost(face)
local sg = Instance.new("SurfaceGui")
sg.Name = "Gui"
sg.Face = Enum.NormalId.Front
sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
sg.PixelsPerStud = 40
sg.LightInfluence = 0.1
sg.Parent = face
local function label(name, font, size, y, h, col)
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0, 0)
	t.Position = UDim2.fromScale(0, y)
	t.Size = UDim2.fromScale(1, h)
	t.FontFace = font
	t.TextSize = size
	t.TextScaled = false
	t.TextColor3 = col
	t.Text = ""
	t.Parent = sg
end
label("Top", K.RUBIK_HI, 46, 0.02, 0.54, Color3.fromRGB(246, 243, 236))
label("Bottom", K.RUBIK_B, 26, 0.58, 0.38, GOLD)

for _, m in { stack, ec, fan, minis } do -- inside or behind the gate: no shadow anybody sees
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
end
root.Parent = duels
root.WorldPivot = Gf
CS:AddTag(root, "ArenaPortalGate")
local n = 0
for _, d in root:GetDescendants() do
	if d:IsA("BasePart") then
		n += 1
	end
end
return "ArenaGate " .. n .. " parts"
