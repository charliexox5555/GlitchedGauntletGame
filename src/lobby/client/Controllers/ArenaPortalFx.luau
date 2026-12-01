--!strict
-- The arena portal's effects, "The Deck" (vault/02 Art/Arena Portal.md). Studio-built (tools/studio/lobby_v5/
-- BuildArenaGate.luau): a Model tagged `ArenaPortalGate` holding the card gate, the eight card frames behind it
-- (Stack), the end card with the map's picture, the fan, the loose power cards, the sheets, lights and signs, and the
-- walk-in part tagged `ArenaPortal` (server: ArenaDoorService, which stamps ArenaState / ArenaMode / ArenaMap /
-- ArenaMapName / ArenaCount / ArenaEndsAt on it and on the LobbyRemotes folder). This client, and only while the local
-- player is in the lobby and near:
--   * idle: a riffle runs down the stack (frames roll and sway, their light runs away from you), card outlines are
--     drawn in, the fan breathes, the loose cards turn over to another power now and then;
--   * near: the stack squares up and comes closer, the riffle quickens, the fan opens, the loose cards make way and
--     face you, the floor runners quicken, the hum comes up;
--   * state: live (and an arena nobody is in) = the stack open down to the map's picture; vote = the end card comes half
--     way up and the maps flip by, the light runs outward; load = it stands close behind the mouth with the next map on
--     it; the arena switched off = it shuts the mouth. The plate says how many and how long;
--   * walking in: cards riffle past the edges of your screen and the last one covers it (under 0.5 s, the camera is
--     left alone), held until the loading cover is up; if the arena says no it lifts again.
-- Optimized VFX / low graphics: 30 Hz, fewer outlines, cards and sheets. Reduced motion: nothing sways or riffles, the
-- walk-in is a plain fade. Nothing here moves the player or decides anything.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage.Shared
local ArenaConfig = require(Shared.Config.Arena)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local MatchConfig = require(Shared.Config.Match)
local Mods = require(Shared.Config.Mods)
local PlayZone = require(Shared.PlayZone)
local SettingsApply = require(Shared.SettingsApply)
local SharedSoundAssets = require(Shared.Config.SharedSoundAssets)
local StateValues = require(Shared.StateValues)
local UiMotion = require(Shared.UiMotion)
local UiSfx = require(Shared.UiSfx)
local VfxTextures = require(Shared.Config.VfxTextures)

local ArenaPortalFx = {}

local GATE_TAG = "ArenaPortalGate"
local player = Players.LocalPlayer

local RANGE = 170 -- studs from the camera: further and everything holds still
local NEAR_FROM, NEAR_TO = 46, 15 -- studs from the body: where the reaction starts and is whole
local LOW_HZ = 1 / 30
local ECHOES, ECHOES_LOW = 5, 3
local MINIS_LOW = 3
local FLIP_EVERY, FLIP_TIME = 3.2, 0.42 -- a loose card turns over
local VOTE_FLIP = 1.1 -- a map a second while people vote
local OUTLINE_IN = 1.0 -- gate depth an outline starts at
local OUTLINE_OUT = 27
local FIRST_DEPTH = 6.5 -- the first card frame stands here (BuildArenaGate)
local DEPTH_SCALE = 0.40 / 21 -- how much smaller the opening gets a stud deeper (BuildArenaGate)
local MOUTH_DEPTH = 2.6 -- where the end card stands when it shuts the mouth
local CARD_FIT = 0.955
local VOTE_OUT, LOAD_OUT = 0.5, 0.74 -- share of the way to the mouth during a vote / while a match gets ready

local WALK = table.freeze({
	again = 2.2, -- s between two goes (the server's PORTAL_AGAIN is 2)
	frames = 6,
	stagger = 0.05,
	time = 0.27,
	cover = 0.44, -- when the screen is covered
	giveUp = 1.7, -- s covered with nothing happening: lift again
	reveal = 0.25,
	handOver = 0.18, -- off the loading cover underneath
	plain = 0.2, -- reduced motion
})

local MOUTH = table.freeze({ x = 7.4, y = 18, from = -3, to = 7.5, speed = 6 }) -- gate space, studs (a second)

local GOLD = Color3.fromRGB(255, 190, 84)
local HOT = Color3.fromRGB(238, 190, 140)
local INK = Color3.fromRGB(2, 3, 5) -- the loading cover's own dark
local CHEV_DIM = Color3.fromRGB(104, 78, 44)
local CHEV_HOT = Color3.fromRGB(206, 148, 70)

local PICS: { [string]: string } = {
	BigArena = VfxTextures.PORTAL_PIC_BIG_ARENA,
	Dockyard = VfxTextures.PORTAL_PIC_DOCKYARD,
	CanyonOutpost = VfxTextures.PORTAL_PIC_CANYON,
	Foundry4 = VfxTextures.PORTAL_PIC_FOUNDRY,
}

type Part = { part: BasePart, offset: CFrame, unit: Vector3 } -- offset from the piece's origin at scale 1
type Leaf = {
	parts: { Part },
	glow: BasePart?,
	base: Color3,
	scale: number,
	depth: number,
	phase: number,
}
type Card = { parts: { Part }, home: CFrame, turn: number }
type Mini = {
	parts: { Part },
	home: CFrame,
	icon: Decal?,
	flipAt: number,
	flipping: number?,
	on: boolean,
}
type Echo = { part: BasePart, offset: Vector3, unit: Vector3 }
type Gate = {
	model: Model,
	frame: CFrame, -- x = world -x, y = up from the floor, z = into the chasm
	focus: number,
	leaves: { Leaf },
	fan: { Card },
	minis: { Mini },
	echoes: { Echo },
	endCard: {
		parts: { Part },
		scale: number,
		depth: number,
		pic: BasePart?,
		picOffset: CFrame,
		picUnit: Vector3,
	}?,
	under: ImageLabel?,
	over: ImageLabel?,
	chevrons: { { BasePart } },
	lights: { [string]: Light },
	sheets: { [string]: Beam },
	sheetSpeed: { [string]: number },
	draw: ParticleEmitter?,
	burst: ParticleEmitter?,
	top: TextLabel?,
	bottom: TextLabel?,
	hum: Sound?,
	scratch: Folder,
	-- motion
	near: number,
	out: number, -- the end card: 0 at the bottom of the stack, 1 in the mouth
	outV: number,
	kick: number,
	run: number, -- the riffle's own clock
	echoRun: number,
	shownOut: number,
	shownPic: string?,
	nextFlip: number,
	flipIndex: number,
	flipIcon: number,
	partsOut: { BasePart },
	frames: { CFrame },
	low: boolean,
	lastText: string,
	awake: boolean,
}

local gates: { [Model]: Gate } = {}
local stepConn: RBXScriptConnection? = nil
local acc = 0
local lastWalk = -math.huge
local iconList: { string } = {}

local function state(name: string): any
	return LobbyNet.folder:GetAttribute(name)
end

local function arenaOpen(): boolean
	return state("ArenaOpen") == true
end

-- What the gate shows: "off" = the arena isn't on here. Nobody in yet (the server says load, no count) is open too.
local function phase(): "live" | "vote" | "load" | "off"
	if not arenaOpen() then
		return "off"
	end
	local st = state("ArenaState")
	if st == "vote" then
		return "vote"
	elseif st == "load" and typeof(state("ArenaCount")) == "number" then
		return "load"
	elseif st == "live" or st == "load" then
		return "live"
	end
	return "off"
end

-- Studio-only test switches, on Workspace: PortalLow, PortalStill.
local function forced(name: string): boolean
	return RunService:IsStudio() and workspace:GetAttribute(name) == true
end

local function reduced(): boolean
	return UiMotion.reduced() or forced("PortalStill")
end

local function lowQuality(): boolean
	if SettingsApply.lowVfx() or forced("PortalLow") then
		return true
	end
	local ok, level = pcall(function()
		return UserSettings():GetService("UserGameSettings").SavedQualityLevel.Value
	end)
	return ok and typeof(level) == "number" and level > 0 and level <= 3
end

-- ------------------------------------------------------------------ binding

local function partsOf(model: Instance, origin: CFrame, scale: number): { Part }
	local list: { Part } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local rel = origin:ToObjectSpace(d.CFrame)
			table.insert(list, {
				part = d,
				offset = rel.Rotation + rel.Position / scale,
				unit = d.Size / scale,
			})
		end
	end
	return list
end

local function numAttr(inst: Instance, name: string, default: number): number
	local v = inst:GetAttribute(name)
	return if typeof(v) == "number" then v else default
end

local function pieceFrame(g: CFrame, focus: number, scale: number, depth: number): CFrame
	return g * CFrame.new(0, focus * (1 - scale), depth)
end

local function build(model: Model): Gate?
	local stack, fan, minis, fx =
		model:FindFirstChild("Stack"),
		model:FindFirstChild("Fan"),
		model:FindFirstChild("Minis"),
		model:FindFirstChild("Fx")
	if not (stack and fan and minis and fx) then
		return nil
	end
	local frame = model.WorldPivot
	local focus = numAttr(model, "Focus", 9.2)
	local scratch = Instance.new("Folder")
	scratch.Name = "ArenaPortalFx"
	scratch.Parent = workspace
	local g: Gate = {
		model = model,
		frame = frame,
		focus = focus,
		leaves = {},
		fan = {},
		minis = {},
		echoes = {},
		endCard = nil,
		under = nil,
		over = nil,
		chevrons = {},
		lights = {},
		sheets = {},
		sheetSpeed = {},
		draw = nil,
		burst = nil,
		top = nil,
		bottom = nil,
		hum = nil,
		scratch = scratch,
		near = 0,
		out = 0,
		outV = 0,
		kick = 0,
		run = 0,
		echoRun = 0,
		shownOut = -1,
		shownPic = nil,
		nextFlip = 0,
		flipIndex = 0,
		flipIcon = 5,
		partsOut = {},
		frames = {},
		low = lowQuality(),
		lastText = "",
		awake = false,
	}
	for i = 1, #stack:GetChildren() do
		local m = stack:FindFirstChild("Leaf_" .. i)
		if m then
			local s, d = numAttr(m, "Scale", 1), numAttr(m, "Depth", 0)
			local glow = m:FindFirstChild("glow")
			table.insert(g.leaves, {
				parts = partsOf(m, pieceFrame(frame, focus, s, d), s),
				glow = if glow and glow:IsA("BasePart") then glow else nil,
				base = if glow and glow:IsA("BasePart") then glow.Color else GOLD,
				scale = s,
				depth = d,
				phase = i,
			})
		end
	end
	for _, m in fan:GetChildren() do
		local home = m:GetAttribute("Home")
		if typeof(home) == "CFrame" then
			-- low: the two outer cards go
			local shown = not (g.low and (m.Name == "Card_2" or m.Name == "Card_4"))
			local parts = partsOf(m, home, 1)
			for _, p in parts do
				p.part.LocalTransparencyModifier = if shown then 0 else 1
			end
			if shown then
				table.insert(g.fan, { parts = parts, home = home, turn = numAttr(m, "Turn", 0) })
			end
		end
	end
	for i, m in minis:GetChildren() do
		local home = m:GetAttribute("Home")
		if typeof(home) == "CFrame" then
			local icon = m:FindFirstChild("Icon", true)
			local mini: Mini = {
				parts = partsOf(m, home, 1),
				home = home,
				icon = if icon and icon:IsA("Decal") then icon else nil,
				flipAt = os.clock() + i * FLIP_EVERY / 4,
				flipping = nil,
				on = not (g.low and i > MINIS_LOW),
			}
			if mini.icon and #iconList > 0 then
				mini.icon.Texture = iconList[(i - 1) % #iconList + 1]
				-- selene: allow(roblox_incorrect_color3_new_bounds)
				mini.icon.Color3 = Color3.new(1.5, 1.5, 1.5) -- over 1 on purpose: it reads in the dark throat
			end
			for _, p in mini.parts do
				p.part.LocalTransparencyModifier = if mini.on then 0 else 1
			end
			if mini.icon then
				mini.icon.LocalTransparencyModifier = if mini.on then 0 else 1
			end
			table.insert(g.minis, mini)
		end
	end
	local ec = model:FindFirstChild("EndCard")
	if ec then
		local s, d = numAttr(ec, "Scale", 0.48), numAttr(ec, "Depth", 30)
		local pic = ec:FindFirstChild("Pic")
		local origin = pieceFrame(frame, focus, s, d)
		local parts = partsOf(ec, origin, s)
		local card = {
			parts = {} :: { Part },
			scale = s,
			depth = d,
			pic = nil :: BasePart?,
			picOffset = CFrame.new(),
			picUnit = Vector3.one,
		}
		for _, p in parts do
			if p.part == pic then
				card.pic = p.part
				card.picOffset = p.offset
				card.picUnit = p.unit
			else
				table.insert(card.parts, p)
			end
		end
		g.endCard = card
		local gui = pic and pic:FindFirstChildWhichIsA("SurfaceGui")
		if gui then
			g.under = gui:FindFirstChild("Under") :: ImageLabel?
			g.over = gui:FindFirstChild("Over") :: ImageLabel?
		end
	end
	local chevs = model:FindFirstChild("Chevrons")
	if chevs then
		for i = 1, #chevs:GetChildren() do
			local m = chevs:FindFirstChild("Chevron_" .. i)
			local list: { BasePart } = {}
			if m then
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") then
						table.insert(list, p)
					end
				end
			end
			table.insert(g.chevrons, list)
		end
	end
	for _, d in fx:GetDescendants() do
		if d:IsA("Light") and d.Parent then
			g.lights[d.Parent.Name] = d
		elseif d:IsA("Beam") and d.Parent then
			g.sheets[d.Parent.Name] = d
			g.sheetSpeed[d.Parent.Name] = d.TextureSpeed
			d.Enabled = not (g.low and d.Parent.Name == "SheetNear")
		elseif d:IsA("ParticleEmitter") then
			if d.Name == "Draw" then
				g.draw = d
				d.Rate = SettingsApply.vfxCount(if g.low then 4 else 9)
			elseif d.Name == "Burst" then
				g.burst = d
			end
		end
	end
	local status = model:FindFirstChild("Status", true)
	local gui = status and status:FindFirstChild("Gui", true)
	if gui then
		g.top = gui:FindFirstChild("Top") :: TextLabel?
		g.bottom = gui:FindFirstChild("Bottom") :: TextLabel?
	end
	-- the outlines drawn down the stack: the gate's own inner light, thin, copied here
	local first = g.leaves[1]
	if first and first.glow then
		for _, p in first.parts do
			if p.part == first.glow then
				for _ = 1, if g.low then ECHOES_LOW else ECHOES do
					local e = p.part:Clone()
					e.Name = "Outline"
					e.Color = HOT
					e.Transparency = 1
					e.Parent = scratch
					table.insert(g.echoes, { part = e, offset = p.offset.Position, unit = p.unit })
				end
				break
			end
		end
	end
	local soundPart = fx:FindFirstChild("Sound")
	local take = SharedSoundAssets.AmbHum and SharedSoundAssets.AmbHum[1]
	if soundPart and take then
		local s = Instance.new("Sound")
		s.Name = "Hum"
		s.SoundId = take.asset
		s.Looped = true
		s.Volume = 0
		s.RollOffMode = Enum.RollOffMode.InverseTapered
		s.RollOffMinDistance = 10
		s.RollOffMaxDistance = 70
		s.Parent = soundPart
		g.hum = s
	end
	return g
end

-- ------------------------------------------------------------------ state: the plate and the picture

local function clock(ends: any): string
	local left = if typeof(ends) == "number"
		then math.max(math.ceil(ends - workspace:GetServerTimeNow()), 0)
		else 0
	return string.format("%d:%02d", left // 60, left % 60)
end

local function picOf(id: any): string
	if typeof(id) ~= "string" then
		return ""
	end
	local pic = PICS[id]
	if pic then
		return pic
	end
	for _, entry in MatchConfig.MAPS do
		if entry.id == id then
			return entry.image or ""
		end
	end
	return ""
end

local function showPicture(g: Gate, image: string, time: number)
	local under, over = g.under, g.over
	if not (under and over) or g.shownPic == image then
		return
	end
	g.shownPic = image
	-- the new one slides over the old, then becomes the one underneath
	under.Image = over.Image
	under.ImageTransparency = if over.Image == "" then 1 else 0
	over.Image = image
	over.ImageTransparency = 1
	if image ~= "" then
		TweenService:Create(
			over,
			TweenInfo.new(time, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ ImageTransparency = 0 }
		):Play()
	end
	if image == "" then
		under.ImageTransparency = 1
	end
end

local function refresh(g: Gate, now: number)
	local st = phase()
	local mapName = state("ArenaMapName")
	local map = if typeof(mapName) == "string" then string.upper(mapName) else ""
	local top, bottom = "ARENA", ""
	if st == "live" then
		local count = state("ArenaCount")
		local modes = ArenaConfig.MODES :: any
		local mode = modes[state("ArenaMode")]
		local n = if typeof(count) == "number" then count else 0
		local slot = math.floor(now / 4) % 2
		top = if slot == 0 or not mode
			then (if n > 0 then `{n} PLAYING` else "OPEN NOW")
			else mode.name
		local ends = state("ArenaEndsAt")
		local left = if typeof(ends) == "number" and ends > 0 then clock(ends) else ""
		bottom = if left ~= "" then `{map}  {left}` else map
	elseif st == "vote" then
		top = "MAP VOTE"
		bottom = `JOIN NEXT  {clock(state("ArenaEndsAt"))}`
	elseif st == "load" then
		top = "STARTING"
		bottom = map
	end
	local text = top .. "|" .. bottom
	if text ~= g.lastText then
		g.lastText = text
		if g.top then
			g.top.Text = top
			g.top.TextSize = if #top > 11 then 30 else 46
		end
		if g.bottom then
			g.bottom.Text = bottom
		end
	end
	if st == "vote" then
		if now >= g.nextFlip then
			g.nextFlip = now + VOTE_FLIP
			g.flipIndex = g.flipIndex % #ArenaConfig.MAPS + 1
			showPicture(g, picOf(ArenaConfig.MAPS[g.flipIndex].id), 0.25)
			g.kick = math.max(g.kick, 0.35)
		end
	else
		showPicture(g, picOf(state("ArenaMap")), 0.5)
	end
end

local function outGoal(): number
	local st = phase()
	return if st == "vote"
		then VOTE_OUT
		elseif st == "load" then LOAD_OUT
		elseif st == "off" then 1
		else 0
end

-- ------------------------------------------------------------------ each frame

local function put(g: Gate, part: BasePart, cf: CFrame)
	table.insert(g.partsOut, part)
	table.insert(g.frames, cf)
end

local function openingScale(depth: number): number
	return 0.955 - DEPTH_SCALE * (depth - FIRST_DEPTH)
end

local function poseEndCard(g: Gate)
	local card = g.endCard
	if not card then
		return
	end
	local depth = card.depth + (MOUTH_DEPTH - card.depth) * g.out
	local scale = math.min(openingScale(depth) * CARD_FIT, CARD_FIT)
	scale = card.scale + (scale - card.scale) * math.min(g.out * 8, 1)
	local origin = pieceFrame(g.frame, g.focus, scale, depth)
	-- sizes only change while it moves
	local resize = math.abs(g.out - g.shownOut) > 0.0005
	for _, p in card.parts do
		if resize then
			p.part.Size = p.unit * scale
		end
		put(g, p.part, origin * (p.offset.Rotation + p.offset.Position * scale))
	end
	if card.pic then
		if resize then
			card.pic.Size = Vector3.new(card.picUnit.X * scale, card.picUnit.Y * scale, 0.05)
		end
		put(g, card.pic, origin * (card.picOffset.Rotation + card.picOffset.Position * scale))
	end
	if resize then
		g.shownOut = g.out
	end
end

local function step(g: Gate, dt: number, now: number, root: BasePart?, still: boolean)
	local parts, frames = g.partsOut, g.frames
	table.clear(parts)
	table.clear(frames)

	local goal = 0
	if root then
		local d = (root.Position - (g.frame * Vector3.new(0, 4, 1))).Magnitude
		goal = math.clamp((NEAR_FROM - d) / (NEAR_FROM - NEAR_TO), 0, 1)
		goal = goal * goal * (3 - 2 * goal)
	end
	g.near += (goal - g.near) * (1 - math.exp(-dt * 5))
	local n = g.near
	g.kick = math.max(g.kick - dt * 1.8, 0)
	local st = phase()
	local outward = st == "vote"
	local speed = (1.1 + 1.5 * n + g.kick * 3) * (if outward then -1 else 1)
	g.run += dt * speed
	g.echoRun += dt * (0.16 + 0.14 * n + g.kick * 0.5) * (if outward then -1 else 1)

	-- the end card: critically damped, so it never overshoots into the gate
	local target = outGoal()
	if still then
		g.out, g.outV = target, 0
	else
		local w = 5.2
		local x = g.out - target
		local a = -2 * w * g.outV - w * w * x
		g.outV += a * dt
		g.out += g.outV * dt
		if math.abs(g.out - target) < 0.0004 and math.abs(g.outV) < 0.002 then
			g.out, g.outV = target, 0
		end
	end
	if g.out ~= g.shownOut then
		poseEndCard(g)
	end

	-- the stack
	local count = #g.leaves
	for i, leaf in g.leaves do
		local ph = g.run * 1.35 - i * 0.62
		local sway = if still then 0 else 1 - 0.75 * n
		local roll = math.sin(ph) * 1.7 * sway
		local dx = math.sin(ph * 0.8 + 1) * 0.42 * sway * leaf.scale
		local dy = math.cos(ph * 0.63) * 0.24 * sway * leaf.scale
		local dz = if still then 0 else math.sin(g.run * 0.9 - i * 0.4) * 0.3
		-- near: the whole stack comes a little closer; a kick pushes it back like a riffled deck
		dz += -0.07 * n * leaf.depth + g.kick * 1.4 * math.sin(i * 1.3 + now * 18)
		local scale = leaf.scale
		local origin = pieceFrame(g.frame, g.focus, scale, leaf.depth + dz)
			* CFrame.new(dx, g.focus * scale + dy, 0)
			* CFrame.Angles(0, 0, math.rad(roll))
			* CFrame.new(0, -g.focus * scale, 0)
		for _, p in leaf.parts do
			put(g, p.part, origin * (p.offset.Rotation + p.offset.Position * scale))
		end
		if leaf.glow then
			-- a pulse of light running down the stack
			local u = (g.run * 0.34 - (i - 1) / count) % 1
			local pulse = math.max(1 - u * 3.2, 0)
			pulse = if still then 0.35 else pulse * pulse
			leaf.glow.Color =
				leaf.base:Lerp(HOT, math.min(pulse * (0.75 + 0.25 * n) + g.kick * 0.5, 1))
		end
	end

	-- outlines drawn down it
	local shut = g.out > 0.8
	for i, e in g.echoes do
		local u = (g.echoRun + i / #g.echoes) % 1
		local depth = OUTLINE_IN + (OUTLINE_OUT - OUTLINE_IN) * u
		local scale = math.min(openingScale(depth), 1) * 0.94
		local t = 1 - math.clamp(math.min(u * 6, (1 - u) * 4), 0, 1) * 0.72
		e.part.Transparency = if shut or still then 1 else t
		if not (shut or still) then
			e.part.Size = e.unit * scale
			put(
				g,
				e.part,
				pieceFrame(g.frame, g.focus, scale, depth) * CFrame.new(e.offset * scale)
			)
		end
	end

	-- the fan opens
	for i, card in g.fan do
		local breathe = if still then 0 else math.sin(now * 0.7 + i * 1.1) * 0.7
		local turn = card.turn * 0.22 * n + breathe + card.turn * 0.1 * g.kick
		local cf = card.home * CFrame.Angles(0, 0, math.rad(turn))
		for _, p in card.parts do
			put(g, p.part, cf * p.offset)
		end
	end

	-- the loose cards
	local eye = root and root.Position + Vector3.new(0, 2, 0)
	for i, mini in g.minis do
		if not mini.on then
			continue
		end
		local home = mini.home
		local bob = if still then 0 else math.sin(now * 1.1 + i * 1.9) * 0.35
		local rel = g.frame:PointToObjectSpace(home.Position)
		local away = Vector3.new(if rel.X > 0 then 1 else -1, 0, 0) * (0.35 * n)
		-- shut: they go back against the gate's own sides, out of the card's way
		local pos = g.frame * (rel + away + Vector3.new(0, bob, 0))
		local cf = CFrame.new(pos) * home.Rotation
		if not still then
			cf *= CFrame.Angles(
				math.sin(now * 0.8 + i) * 0.12,
				math.sin(now * 0.6 + i * 2) * 0.2,
				0
			)
		end
		if eye and n > 0.02 then
			-- the model's front is local -z
			local look = CFrame.lookAt(pos, eye)
			cf = cf:Lerp(look, n * 0.8)
		end
		if mini.flipping then
			local k = (now - mini.flipping) / FLIP_TIME
			if k >= 1 then
				mini.flipping = nil
			else
				if k >= 0.5 and mini.flipAt ~= math.huge then
					mini.flipAt = math.huge
					if mini.icon and #iconList > 0 then
						-- in turn, so two cards never show the same power
						g.flipIcon = g.flipIcon % #iconList + 1
						mini.icon.Texture = iconList[g.flipIcon]
					end
				end
				-- edge on at half way, where the face changes
				local e = k * k * (3 - 2 * k)
				cf *= CFrame.Angles(0, if e < 0.5 then e * math.pi else (e - 1) * math.pi, 0)
			end
			if not mini.flipping then
				mini.flipAt = now + FLIP_EVERY * (0.8 + math.random() * 1.2)
			end
		elseif now >= mini.flipAt and not still then
			mini.flipping = now
		end
		local scale = math.clamp(1 - g.out * 2.6, 0, 1)
		for _, p in mini.parts do
			p.part.LocalTransparencyModifier = 1 - scale
			put(g, p.part, cf * p.offset)
		end
		if mini.icon then
			mini.icon.LocalTransparencyModifier = 1 - scale
		end
	end

	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)

	-- the floor runners
	local rows = #g.chevrons
	for i, row in g.chevrons do
		local u = (now * (0.55 + 0.6 * n) - (i - 1) / rows) % 1
		local k = if still then 0.5 else math.max(1 - u * 1.7, 0)
		k = if outward or st == "off" then k * 0.45 else k
		local c = CHEV_DIM:Lerp(CHEV_HOT, k)
		for _, p in row do
			p.Color = c
		end
	end

	-- lights, sheets, hum
	local breathe = if still then 0 else math.sin(now * 1.7) * 0.12
	local near = g.lights.LightNear
	if near then
		near.Brightness = 1.3 + breathe + 0.4 * n + g.kick * 1.3
	end
	local deep = g.lights.LightDeep
	if deep then
		deep.Brightness = (1.5 + breathe + g.kick * 1.2) * (1 - 0.8 * g.out)
	end
	local road = g.lights.LightRoad
	if road then
		road.Brightness = 1.8 + 0.5 * n + g.kick * 0.8
	end
	for name, sheet in g.sheets do
		local k = if still then 0.25 else 1 + 1.6 * n
		sheet.TextureSpeed = g.sheetSpeed[name] * k * (if outward then -1 else 1)
		sheet.Enabled = not (g.low and name == "SheetNear") and not (shut and name ~= "SheetNear")
	end
	if g.draw then
		g.draw.Enabled = not shut and not still
	end
	local hum = g.hum
	if hum then
		hum.Volume = 0.1 + 0.2 * n + g.kick * 0.15
		hum.PlaybackSpeed = 0.82 + 0.16 * n
	end
end

-- ------------------------------------------------------------------ walking in

local function pulse(g: Gate, strength: number)
	g.kick = math.max(g.kick, strength)
	if g.burst then
		g.burst:Emit(math.max(SettingsApply.vfxCount(if g.low then 12 else 26), 6))
	end
end

-- Cards riffle past the edges of the screen; the last covers it. The camera is never touched.
local function walkIn(still: boolean)
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ArenaWalkIn"
	gui.DisplayOrder = 1010 -- over the loading cover (DuelsLoading 1000), which can be up before the last card is
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui:SetAttribute("KeepGui", true)
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = INK
	back.BackgroundTransparency = 1
	back.BorderSizePixel = 0
	back.ZIndex = 5
	back.Parent = gui
	gui.Parent = playerGui
	if still then
		TweenService:Create(back, TweenInfo.new(WALK.plain), { BackgroundTransparency = 0 }):Play()
	else
		local function sheet(image: string, colour: Color3, z: number): (ImageLabel, UIScale)
			local im = Instance.new("ImageLabel")
			im.BackgroundTransparency = 1
			im.AnchorPoint = Vector2.new(0.5, 0.5)
			im.Position = UDim2.fromScale(0.5, 0.5)
			-- as tall as the screen at scale 1 (820 x 1024 art)
			im.Size = UDim2.fromScale(0.8, 1)
			im.SizeConstraint = Enum.SizeConstraint.RelativeYY
			im.Image = image
			im.ImageColor3 = colour
			im.ImageTransparency = 1
			im.ZIndex = z
			local scale = Instance.new("UIScale")
			scale.Scale = 0.26
			scale.Parent = im
			im.Parent = gui
			return im, scale
		end
		for i = 1, WALK.frames do
			local im, scale = sheet(
				VfxTextures.PORTAL_FRAME,
				GOLD:Lerp(Color3.new(1, 1, 1), i / WALK.frames * 0.75),
				i
			)
			im.Rotation = (i % 2 == 0 and 1 or -1) * (3 - i * 0.4)
			task.delay((i - 1) * WALK.stagger, function()
				local info =
					TweenInfo.new(WALK.time, Enum.EasingStyle.Cubic, Enum.EasingDirection.In)
				TweenService:Create(scale, info, { Scale = 4.4 }):Play()
				TweenService:Create(im, TweenInfo.new(0.07), { ImageTransparency = 0.05 }):Play()
				TweenService:Create(im, info, { Rotation = 0 }):Play()
			end)
		end
		local at = WALK.cover - 0.24
		local lastCard, lastScale = sheet(VfxTextures.PORTAL_CARD, INK, 6)
		local lastRim, rimScale = sheet(VfxTextures.PORTAL_FRAME, GOLD, 7)
		task.delay(at, function()
			local info = TweenInfo.new(0.24, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
			lastCard.ImageTransparency = 0
			lastRim.ImageTransparency = 0
			TweenService:Create(lastScale, info, { Scale = 4.6 }):Play()
			TweenService:Create(rimScale, info, { Scale = 4.6 }):Play()
		end)
		task.delay(WALK.cover, function()
			back.BackgroundTransparency = 0
			for _, d in gui:GetChildren() do
				if d:IsA("ImageLabel") then
					d:Destroy()
				end
			end
		end)
		for i = 1, 5 do
			task.delay((i - 1) * 0.055, function()
				UiSfx.play("CardIn", 0.9 + i * 0.09)
			end)
		end
	end
	UiSfx.play("Open", 0.92)
	-- covered, then: off the loading cover once that is up, or lifted if nothing came of it
	task.spawn(function()
		local began = os.clock()
		local full = if still then WALK.plain else WALK.cover + 0.06
		local took = false
		while gui.Parent do
			local t = os.clock() - began
			took = took
				or player:GetAttribute("DuelLoading") == true
				or PlayZone.get(player) == "Match"
			if t >= full and (took or t >= full + WALK.giveUp) then
				break
			end
			task.wait()
		end
		local lift = TweenService:Create(
			back,
			TweenInfo.new(if took then WALK.handOver else WALK.reveal),
			{ BackgroundTransparency = 1 }
		)
		lift:Play()
		lift.Completed:Wait()
		gui:Destroy()
	end)
end

-- In the gate's mouth: the cards start here, the walk-in part is deeper, so they are running when the server has you.
local function inMouth(g: Gate, at: Vector3): boolean
	local rel = g.frame:PointToObjectSpace(at)
	return math.abs(rel.X) <= MOUTH.x
		and rel.Y >= 0
		and rel.Y <= MOUTH.y
		and rel.Z >= MOUTH.from
		and rel.Z <= MOUTH.to
end

local function enter(g: Gate, now: number, still: boolean)
	lastWalk = now
	if phase() ~= "vote" then
		pulse(g, 1)
		walkIn(still)
	else
		-- between two matches the door puts you down for the next one: the gate answers, the screen stays yours
		pulse(g, 0.7)
		UiSfx.play("CardIn", 1)
	end
end

local function checkDoor(g: Gate, root: BasePart?, now: number, still: boolean)
	if
		not root
		or now - lastWalk < WALK.again
		or phase() == "off"
		or not inMouth(g, root.Position)
	then
		return
	end
	-- only going in: somebody standing in the mouth or stepping out isn't
	if root.AssemblyLinearVelocity:Dot(g.frame.ZVector) < MOUTH.speed then
		return
	end
	local status = StateValues.get(player, "QueueStatus")
	if status ~= nil and status ~= "idle" and status ~= "searching" then
		return
	end
	enter(g, now, still)
end

-- ------------------------------------------------------------------ the loop

local function rootOf(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function sleep(g: Gate)
	if g.awake then
		g.awake = false
		if g.hum then
			g.hum:Stop()
		end
		if g.draw then
			g.draw.Enabled = false
		end
		for _, e in g.echoes do
			e.part.Transparency = 1
		end
	end
end

local lastRefresh = 0
local function onFrame(dt: number)
	if PlayZone.get(player) ~= "Lobby" then
		for _, g in gates do
			sleep(g)
		end
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local now = os.clock()
	acc += dt
	local still = reduced()
	local root = rootOf()
	local due = now - lastRefresh >= 0.2
	if due then
		lastRefresh = now
	end
	local stepped = false
	for _, g in gates do
		if (camera.CFrame.Position - g.frame.Position).Magnitude > RANGE then
			sleep(g)
			continue
		end
		if not g.awake then
			g.awake = true
			if g.hum then
				g.hum:Play()
			end
		end
		if due then
			refresh(g, now)
		end
		checkDoor(g, root, now, still)
		if not g.low or acc >= LOW_HZ then
			debug.profilebegin("ArenaPortalFx")
			step(g, math.min(if g.low then acc else dt, 0.1), now, root, still)
			debug.profileend()
			stepped = true
		end
	end
	if stepped or acc > 1 then
		acc = 0
	end
end

local function add(inst: Instance)
	if not inst:IsA("Model") or gates[inst] then
		return
	end
	task.defer(function()
		if gates[inst] or not inst:IsDescendantOf(workspace) then
			return
		end
		local g = build(inst)
		if not g then
			return
		end
		gates[inst] = g
		if not stepConn then
			stepConn = RunService.RenderStepped:Connect(onFrame)
		end
	end)
end

local function remove(inst: Instance)
	local g = gates[inst :: Model]
	if not g then
		return
	end
	gates[inst :: Model] = nil
	g.scratch:Destroy()
	if g.hum then
		g.hum:Destroy()
	end
	if next(gates) == nil and stepConn then
		stepConn:Disconnect()
		stepConn = nil
	end
end

-- Somebody else went in: the gate answers for everybody who can see it.
local function watchPlayer(other: Player)
	if other == player then
		return
	end
	other:GetAttributeChangedSignal(PlayZone.ATTRIBUTE):Connect(function()
		if PlayZone.get(other) ~= "Match" or PlayZone.matchId(other) ~= ArenaConfig.ID then
			return
		end
		for _, g in gates do
			if g.awake then
				pulse(g, 0.6)
			end
		end
	end)
end

function ArenaPortalFx.start()
	for _, id in Mods.ORDER do
		local def = Mods.defs[id]
		if def and def.icon then
			table.insert(iconList, def.icon)
		end
	end
	-- the walk-in's art has to be there the moment it is wanted
	task.delay(6, function()
		local art: { any } = { VfxTextures.PORTAL_FRAME, VfxTextures.PORTAL_CARD }
		for _, pic in PICS do
			table.insert(art, pic)
		end
		pcall(function()
			ContentProvider:PreloadAsync(art)
		end)
	end)
	-- the server had you before the cards started (a run at it, a slow frame): they start now
	PlayZone.onLocalChanged(function(zone)
		local now = os.clock()
		local root = rootOf()
		if
			zone ~= "Match"
			or PlayZone.matchId(player) ~= ArenaConfig.ID
			or now - lastWalk < WALK.again
			or not root
		then
			return
		end
		for _, g in gates do
			if g.awake and (root.Position - g.frame.Position).Magnitude < 16 then
				enter(g, now, reduced())
				break
			end
		end
	end)
	for _, inst in CollectionService:GetTagged(GATE_TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(GATE_TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(GATE_TAG):Connect(remove)
	for _, other in Players:GetPlayers() do
		watchPlayer(other)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	-- a changed quality setting: rebuild what depends on it
	SettingsApply.changed:Connect(function()
		local low = lowQuality()
		for inst, g in gates do
			if g.low ~= low then
				remove(inst)
				add(inst)
			end
		end
	end)
end

return ArenaPortalFx
