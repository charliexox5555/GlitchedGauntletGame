--!strict
-- World effects of Mods for everyone (ModFx events from ModService), coloured
-- per viewer (Util/TeamColor): cyan for you and your team, orange-red for
-- enemies. Cosmetic only: the server already decided every result. Shapes
-- come from Util/ModVfx (pooled, stylized textures: rings, scans, hexes,
-- chevrons, sparkles), held / thrown models from Util/ModProps.
--
--   MollyThrow   the canister flying its server path (Blocks/Projectile
--                replay), spinning, fuse sparks, hiss, a clink per wall bounce
--   MollyBurst / MollyFizzle   the fire patch (Util/MollyFx), or nothing to
--                burn on
--   Heal         a beam from the healer to the ally, +HP over the target
--   FrostThrow / FrostBurst / FrostFizzle   the frost canister's flight (as
--                the Molly's), its burst (Util/FrostFx; Hinder is shown there)
--   ReconThrow / ReconStick / ReconPulse   the dart's flight (pointing along
--                its path, a light trail, a whistle, ricochet ticks), it
--                sticking (the stuck dart is a Mod object), and each pulse:
--                a scan wave everyone sees, the dart's light flashing
--   StimDrop     the beacon tossed just ahead of the caster and its zone (Util/StimFx;
--                the stimmed players' crackle and screen are there too)
--   Placed / ObjectGone  a pop when a Mod object goes up / breaks or expires
--   FirewallCast  the cast whoosh; the wall itself is Util/WallFx (it dresses
--                the server's pieces in workspace.ModWalls)
-- Also: ModReveal (sent to your team only) outlines revealed enemies through
-- walls; Mod objects in workspace.ModObjects are coloured per viewer and
-- flash when hit.
--   RecallPlaced / RecallWindup / RecallArrive / RecallPickedUp   the anchor
--                planted, the teleport's wind-up, the pop out and the flash
--                in, the anchor picked up (Util/RecallFx; the anchors' glow
--                and hum and the wind-up shimmer are there too)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Health = require(ReplicatedStorage.Shared.Health)
local Net = require(Shared.Net)
local PlayZone = require(Shared.PlayZone)
local Projectile = require(Shared.Mods.Blocks.Projectile)
local ServerRole = require(Shared.ServerRole)
local Tex = require(Shared.Config.VfxTextures)
local ModSounds = require(Shared.Config.ModSounds)

local ModAudio = require(script.Parent.Parent.Util.ModAudio)
local BlastFx = require(script.Parent.Parent.Util.BlastFx)
local DeathFxController = require(script.Parent.DeathFxController)
local FxOwner = require(script.Parent.Parent.Util.FxOwner)
local ImpactFx = require(script.Parent.Parent.Util.ImpactFx)
local MagDrop = require(script.Parent.Parent.Util.MagDrop)
local ShellFx = require(script.Parent.Parent.Util.ShellFx)
local FlashFx = require(script.Parent.Parent.Util.FlashFx)
local RollerFx = require(script.Parent.Parent.Util.RollerFx)
local FrostFx = require(script.Parent.Parent.Util.FrostFx)
local HealFx = require(script.Parent.Parent.Util.HealFx)
local LimbHold = require(script.Parent.Parent.Util.LimbHold)
local RecallFx = require(script.Parent.Parent.Util.RecallFx)
local ReworkVfx = require(script.Parent.Parent.Util.ReworkVfx)
local StimFx = require(script.Parent.Parent.Util.StimFx)
local MollyFx = require(script.Parent.Parent.Util.MollyFx)
local SmokeFx = require(script.Parent.Parent.Util.SmokeFx)
local ShockStrikeFx = require(script.Parent.Parent.Util.ShockStrikeFx)
local WallFx = require(script.Parent.Parent.Util.WallFx)
local ModProps = require(script.Parent.Parent.Util.ModProps)
local UpgradeFx = require(script.Parent.Parent.Util.UpgradeFx)
local ModVfx = require(script.Parent.Parent.Util.ModVfx)
local TeamColor = require(script.Parent.Parent.Util.TeamColor)
local CameraController = require(script.Parent.CameraController)
local HudController = require(script.Parent.HudController)

local ModFxController = {}

local S = ModAudio.SOUNDS

local player = Players.LocalPlayer

type Flight = {
	blink: boolean, -- a fuse blink
	model: Model,
	glow: { BasePart },
	path: Projectile.Path,
	start: number,
	fuse: number, -- when it lands (it goes back to the pool)
	color: Color3,
	key: string,
	spin: number?, -- tumble speed (default 9)
	hum: ModAudio.Hum?, -- a sound riding it (stopped when it lands)
	sparks: ParticleEmitter?, -- turned off when it lands
	streak: Trail?, -- the Recon dart's light streak (off when it lands)
	pointed: boolean?, -- points along its path (a dart) instead of tumbling
	-- Our own throw: where it left our first-person hand, off its path then
	-- (blended out over OWN_RELEASE_BLEND from flight time `fromAt`).
	from: Vector3?,
	fromAt: number?,
	owner: string?, -- FxOwner
}

-- Our own canister starts at the first-person hand that let it go and joins
-- its path over this long (seconds): it appeared at the eye while the hand
-- released it low right (blind review, round 3; RIVALS draws it out of the fist).
local OWN_RELEASE_BLEND = 0.15

type Floater = { gui: BillboardGui, label: TextLabel, born: number }

local FLOATER_TIME = 1.1

local folder: Folder? = nil
local flights: { Flight } = {}
local floaters: { Floater } = {}
local grenadeFree: { [string]: { Model } } = {}
local floaterFree: { Floater } = {}

local function fxFolder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local made = Instance.new("Folder")
	made.Name = "ModFx"
	made.Parent = Workspace
	folder = made
	table.clear(grenadeFree)
	return made
end

local function rootOf(model: Model?): BasePart?
	local r = model and model:FindFirstChild("HumanoidRootPart")
	if r and r:IsA("BasePart") then
		return r
	end
	return nil
end

local function teamColor(data: { [string]: any }): Color3
	if data.caster == player then
		return TeamColor.ALLY
	end
	return TeamColor.forTeam(if typeof(data.team) == "number" then data.team else nil)
end

-- Molly -----------------------------------------------------------------------------

local function takeGrenade(id: string, color: Color3): (Model?, string)
	local key = id .. color:ToHex()
	local free = grenadeFree[key]
	local model = free and table.remove(free)
	if not model then
		local template = ModProps.get(id, color)
		if not template then
			return nil, key
		end
		model = template:Clone()
	end
	(model :: Model).Parent = fxFolder()
	return model, key
end

-- A thrown canister's trail, made once per pooled model: the Molly's fuse
-- sparks, the Frost's cold vapour.
type TrailSpec = { name: string, texture: string, color: Color3, size: number, rate: number }
local TRAILS: { [string]: TrailSpec } = {
	Molly = {
		name = "MollySparks",
		texture = Tex.MOLLY_EMBER,
		color = Color3.fromRGB(255, 190, 110),
		size = 0.12,
		rate = 40,
	},
	ReconDart = {
		name = "ReconTrail",
		texture = Tex.RECON_GLOW,
		color = Color3.fromHex("9BE7FF"),
		size = 0.5,
		rate = 80,
	},
	ShockBolt = {
		name = "ShockTrail",
		texture = Tex.RECON_GLOW,
		color = Color3.fromHex("CFEBFF"),
		size = 0.45,
		rate = 80,
	},
	Smoke = {
		name = "SmokeWisp",
		texture = Tex.FROST_VAPOR,
		color = Color3.fromHex("9EA2AA"),
		size = 0.45,
		rate = 24,
	},
	ElectricShock = {
		name = "ShockOrbGlow",
		texture = Tex.RECON_GLOW,
		color = Color3.fromHex("CFEBFF"),
		size = 0.4,
		rate = 60,
	},
	Frost = {
		name = "FrostVapor",
		texture = Tex.FROST_VAPOR,
		color = Color3.fromHex("BFE8FF"),
		size = 0.4,
		rate = 30,
	},
}

local function sparksOf(model: Model, trail: TrailSpec): ParticleEmitter?
	local existing = model:FindFirstChild(trail.name, true)
	if existing and existing:IsA("ParticleEmitter") then
		return existing
	end
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return nil
	end
	local fuse = root:FindFirstChild("Fuse")
	local e = Instance.new("ParticleEmitter")
	e.Name = trail.name
	e.Texture = trail.texture
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.25, 0.45)
	e.Speed = NumberRange.new(1, 3)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Size = NumberSequence.new(trail.size, trail.size * 0.25)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Color = ColorSequence.new(trail.color)
	e.Parent = if fuse and fuse:IsA("Attachment") then fuse else root
	return e
end

-- The Recon dart's flight streak (made once per pooled model): a bright
-- light trail that faces the camera, and a light, so the dart reads in flight.
local function streakOf(model: Model, color: Color3): (Trail?, PointLight?)
	local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not root then
		return nil, nil
	end
	local existing = root:FindFirstChild("ReconStreak")
	local light = root:FindFirstChild("ReconLight")
	if existing and existing:IsA("Trail") and light and light:IsA("PointLight") then
		return existing, light
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "StreakA"
	a0.Position = Vector3.new(0.14, 0, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Name = "StreakB"
	a1.Position = Vector3.new(-0.14, 0, 0)
	a1.Parent = root
	local t = Instance.new("Trail")
	t.Name = "ReconStreak"
	t.Attachment0 = a0
	t.Attachment1 = a1
	t.Texture = Tex.RECON_TRAIL
	t.TextureMode = Enum.TextureMode.Stretch
	t.FaceCamera = true
	t.LightEmission = 1
	t.LightInfluence = 0
	t.Lifetime = 0.3
	t.MinLength = 0.05
	t.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	t.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	t.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0.2),
	})
	t.Enabled = false
	t.Parent = root
	local l = Instance.new("PointLight")
	l.Name = "ReconLight"
	l.Color = color
	l.Brightness = 3
	l.Range = 8
	l.Shadows = false
	l.Enabled = false
	l.Parent = root
	return t, l
end

-- A thrown canister (Molly, Frost) flying its server path: spinning, its
-- trail, a hiss, a clink off each wall.
type CanisterSounds = {
	throw: ModSounds.Cue,
	throwLob: ModSounds.Cue,
	bounce: ModSounds.Cue,
	flight: ModSounds.Cue,
}

local function onCanisterThrow(id: string, sounds: CanisterSounds, data: { [string]: any })
	local path = Projectile.unpack(data.path)
	local start, land = data.start, data.land
	if not path or typeof(start) ~= "number" or typeof(land) ~= "number" then
		return
	end
	local color = teamColor(data)
	local model, key = takeGrenade(id, color)
	if not model then
		return
	end
	local elapsed = Workspace:GetServerTimeNow() - start
	local from: Vector3? = nil
	local dartLike = id == "ReconDart" or id == "ShockBolt"
	if data.caster == player and not dartLike then
		local cam = Workspace.CurrentCamera
		local held = cam and cam:FindFirstChild("ViewmodelItem")
		local heldModel = held and held:FindFirstChildOfClass("Model")
		if heldModel then
			from = heldModel:GetPivot().Position - Projectile.positionAt(path, math.max(elapsed, 0))
		end
	end
	-- Start it where it is first drawn, its trails cleared, so no streak runs
	-- in from where the pooled model was last.
	model:PivotTo(
		CFrame.new(Projectile.positionAt(path, math.max(elapsed, 0)) + (from or Vector3.zero))
	)
	for _, d in model:GetDescendants() do
		if d:IsA("Trail") then
			d:Clear()
		end
	end
	ModAudio.play(
		if data.lob == true then sounds.throwLob else sounds.throw,
		Projectile.positionAt(path, math.max(elapsed, 0))
	)
	-- A metal clink off each wall it bounces from (a drop isn't a bounce: it
	-- has no sideways speed; the last segment is the landing).
	for i = 2, #path.segments - 1 do
		local seg = path.segments[i]
		local sideways = seg.v * Vector3.new(1, 0, 1)
		if sideways.Magnitude > 0.5 and seg.t > elapsed then
			task.delay(seg.t - elapsed, function()
				ModAudio.play(sounds.bounce, seg.p)
			end)
		end
	end
	local trail = TRAILS[id]
	local sparks = if trail then sparksOf(model, trail) else nil
	if sparks and trail then
		sparks.Rate = trail.rate
	end
	local streak: Trail? = nil
	local dart = id == "ReconDart" or id == "ShockBolt"
	if dart then
		local light: PointLight?
		streak, light = streakOf(model, color:Lerp(Color3.new(1, 1, 1), 0.3))
		-- Start the streak from where it is now (a pooled model was elsewhere).
		model:PivotTo(CFrame.new(Projectile.positionAt(path, math.max(elapsed, 0))))
		if streak then
			streak:Clear()
			streak.Enabled = true
		end
		if light then
			light.Enabled = true
		end
	end
	table.insert(flights, {
		owner = FxOwner.current,
		blink = false,
		model = model,
		glow = {},
		path = path,
		start = start,
		fuse = land,
		color = color,
		key = key,
		spin = 11,
		pointed = dart,
		hum = ModAudio.hum(
			sounds.flight,
			model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		),
		sparks = sparks,
		streak = streak,
		from = from,
		fromAt = math.max(elapsed, 0),
	})
end

local function onMollyBurst(data: { [string]: any })
	local at, radius, duration, start = data.at, data.radius, data.duration, data.start
	if
		typeof(at) ~= "Vector3"
		or typeof(radius) ~= "number"
		or typeof(duration) ~= "number"
		or typeof(start) ~= "number"
	then
		return
	end
	MollyFx.ignite(at, radius, duration, start, nil, teamColor(data))
	local cam = Workspace.CurrentCamera
	if cam then
		local away = (cam.CFrame.Position - at).Magnitude
		if away < radius * 3 then
			CameraController.shake(0.6 * (1 - away / (radius * 3)))
		end
	end
end

-- Heal Orb (was Patch Up) --------------------------------------------------------------------------

local function floater(target: Model, text: string, color: Color3)
	local head = target:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return
	end
	local f = table.remove(floaterFree)
	if not f then
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(120, 40)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.ResetOnSpawn = false
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.FontFace = Font.new("rbxassetid://12187365977", Enum.FontWeight.Heavy)
		label.TextSize = 26
		label.TextStrokeTransparency = 0.4
		label.Parent = gui
		f = { gui = gui, label = label, born = 0 }
	end
	local fl = f :: Floater
	fl.label.Text = text
	fl.label.TextColor3 = color
	fl.gui.Adornee = head
	fl.gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	fl.gui.Parent = player:FindFirstChild("PlayerGui")
	fl.born = os.clock()
	table.insert(floaters, fl)
end

-- +HP numbers as the heal ticks in (the server heals in steps): every
-- HEAL_NUMBER_STEP seconds, what came in since the last number.
local HEAL_NUMBER_STEP = 0.4

-- The heal running on each target (one at a time: a new orb replaces the
-- rest of the old heal, as on the server). A stale delay or number loop sees
-- that its record is no longer the target's.
type HealRecord = { hum: ModAudio.Hum?, conns: { RBXScriptConnection } }
local activeHeals: { [Model]: HealRecord } = {}

local function endHeal(target: Model, record: HealRecord)
	if activeHeals[target] == record then
		activeHeals[target] = nil
	end
	ModAudio.stopHum(record.hum)
	record.hum = nil
	for _, c in record.conns do
		c:Disconnect()
	end
	table.clear(record.conns)
end

local function healNumbers(target: Model, record: HealRecord, duration: number, color: Color3)
	local humanoid = target:FindFirstChildOfClass("Humanoid")
	if not humanoid or duration <= 0 then
		return
	end
	local last = Health.get(humanoid)
	local pending = 0
	table.insert(
		record.conns,
		StateValues.changed(humanoid, Health.HP):Connect(function()
			local health = Health.get(humanoid)
			if health > last then
				pending += health - last
			end
			last = health
		end)
	)
	task.spawn(function()
		local untilT = os.clock() + duration + 0.3
		while os.clock() < untilT and target.Parent do
			task.wait(HEAL_NUMBER_STEP)
			if pending >= 1 then
				floater(target, "+" .. tostring(math.floor(pending + 0.5)), color)
				pending = 0
			end
			if activeHeals[target] ~= record then
				return -- replaced (the new heal shows its own numbers) or ended
			end
		end
	end)
end

local function onHeal(data: { [string]: any })
	local target, caster = data.target, data.caster
	local duration, amount = data.duration, data.amount
	if typeof(duration) ~= "number" or typeof(amount) ~= "number" then
		return
	end
	if typeof(target) ~= "Instance" or not (target :: Instance):IsA("Model") then
		return -- streamed out: nothing to draw on
	end
	local targetModel = target :: Model
	local friendly = data.caster == player
		or TeamColor.isFriendly(if typeof(data.team) == "number" then data.team else nil)
	local color = if friendly then TeamColor.ALLY else TeamColor.ENEMY
	local casterModel = if typeof(caster) == "Instance" and (caster :: Instance):IsA("Player")
		then (caster :: Player).Character
		else nil
	-- The ribbon (or the self-heal burst) and the glow on the healed player:
	-- everyone sees who's being healed (Util/HealFx).
	HealFx.start(targetModel, casterModel, duration)
	-- A new orb replaces the heal already running (no Complete for that one).
	local old = activeHeals[targetModel]
	if old then
		endHeal(targetModel, old)
	end
	local record: HealRecord = { hum = nil, conns = {} }
	activeHeals[targetModel] = record
	local targetRoot = rootOf(targetModel)
	if targetRoot then
		record.hum = ModAudio.hum(S.HealOrb.healLoop, targetRoot)
	end
	-- Dying cuts the heal short on the server: the loop and glow stop, no Complete.
	local humanoid = targetModel:FindFirstChildOfClass("Humanoid")
	if humanoid then
		table.insert(
			record.conns,
			StateValues.changed(humanoid, Health.DOWNED):Connect(function()
				if Health.isDowned(humanoid) then
					HealFx.stop(targetModel)
					endHeal(targetModel, record)
				end
			end)
		)
	end
	table.insert(
		record.conns,
		targetModel.AncestryChanged:Connect(function()
			if not targetModel:IsDescendantOf(workspace) then
				endHeal(targetModel, record)
			end
		end)
	)
	local involved = caster == player or targetModel == player.Character
	task.delay(math.max(duration, 0.3), function()
		if activeHeals[targetModel] ~= record then
			return -- replaced, or cut short
		end
		-- The numbers loop still collects the last tick (it ends on its own).
		activeHeals[targetModel] = nil
		ModAudio.stopHum(record.hum)
		record.hum = nil
		task.delay(0.4, function()
			for _, c in record.conns do
				c:Disconnect()
			end
			table.clear(record.conns)
		end)
		if involved then
			ModAudio.play(S.HealOrb.complete)
		end
	end)
	if friendly then
		healNumbers(targetModel, record, duration, color)
	end
end

-- Frost ------------------------------------------------------------------------------

local function onFrostBurst(data: { [string]: any })
	local at, radius = data.at, data.radius
	if typeof(at) ~= "Vector3" or typeof(radius) ~= "number" then
		return
	end
	FrostFx.burst(at, radius)
	local cam = Workspace.CurrentCamera
	if cam then
		local away = (cam.CFrame.Position - at).Magnitude
		if away < radius * 3 then
			CameraController.shake(0.5 * (1 - away / (radius * 3)))
		end
	end
end

-- Recon ------------------------------------------------------------------------------

-- Recent pulses (where, os.clock()): the stuck dart there flashes its light.
type Pulse = { at: Vector3, t: number }
local recentPulses: { Pulse } = {}

local function onReconPulse(data: { [string]: any })
	local at, radius = data.at, data.radius
	if typeof(at) ~= "Vector3" or typeof(radius) ~= "number" then
		return
	end
	local color = teamColor(data)
	local d = radius * 2
	ModAudio.play(S.Recon.pulse, at)
	table.insert(recentPulses, { at = at, t = os.clock() })
	-- The ground wave sits on the floor under the dart (or at the dart, if
	-- it's high on a wall or a ceiling).
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { fxFolder() }
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(exclude, other.Character)
		end
	end
	local objects = Workspace:FindFirstChild("ModObjects")
	if objects then
		table.insert(exclude, objects)
	end
	params.FilterDescendantsInstances = exclude
	local down = Workspace:Raycast(at, Vector3.new(0, -8, 0), params)
	local floor = if down then down.Position + Vector3.new(0, 0.05, 0) else at
	ModVfx.quad({
		texture = Tex.RECON_SCAN_RING,
		cframe = CFrame.new(at),
		from = 1,
		to = d,
		color = color,
		life = 0.8,
		alpha0 = 0,
	})
	-- A scan wave across the ground and a thin bubble sweeping out.
	ModVfx.quad({
		texture = Tex.MOD_SCAN,
		cframe = CFrame.new(floor),
		from = 2,
		to = d,
		color = color,
		life = 0.7,
		alpha0 = 0,
	})
	-- Neon draws a step brighter than its colour: the band at full team
	-- colour bloomed into a soft glow. Darker, a little more see-through.
	local band = ModVfx.mesh({
		name = "ScanRing",
		cframe = CFrame.new(floor),
		from = Vector3.new(2, 2.5, 2),
		to = Vector3.new(d, 1, d),
		color = color:Lerp(Color3.new(0, 0, 0), 0.35),
		life = 0.7,
		alpha0 = 0.35,
	})
	-- The front (Ability VFX Direction S1): a faint faceted dome sweeping out
	-- at a constant speed from the dart, fading over the last 15% and when it
	-- reaches the camera, so the scan reads as passing through the space.
	local shell = ReworkVfx.take("Scan_Shell")
	if shell then
		local SHELL_LIFE, SHELL_ALPHA = 0.7, 0.82
		shell.Color = color:Lerp(Color3.new(0, 0, 0), 0.3)
		shell.Material = Enum.Material.Neon
		local born = ReworkVfx.now()
		local conn: RBXScriptConnection? = nil
		conn = RunService.RenderStepped:Connect(function()
			local k = (ReworkVfx.now() - born) / SHELL_LIFE
			if k >= 1 or not shell.Parent then
				if conn then
					conn:Disconnect()
				end
				ReworkVfx.give("Scan_Shell", shell)
				return
			end
			local r = 2 + (d - 2) * k
			local fade = math.clamp((k - 0.85) / 0.15, 0, 1)
			local cam = Workspace.CurrentCamera
			if cam and (cam.CFrame.Position - at).Magnitude < r * 0.5 + 6 then
				fade = math.max(fade, 0.85) -- the camera is at the front: keep the view clear
			end
			shell.Transparency = SHELL_ALPHA + (1 - SHELL_ALPHA) * fade
			ReworkVfx.place(shell, "Scan_Shell", CFrame.new(at), Vector3.one * r)
			ReworkVfx.flush()
		end)
	end
	if not band then
		ModVfx.shell({
			shape = Enum.PartType.Ball,
			cframe = CFrame.new(at),
			from = Vector3.one * 2,
			to = Vector3.one * d,
			color = color,
			life = 0.7,
			alpha0 = 0.75,
		})
	end
end

-- Revealed enemies: an orange-red outline through walls (your team only).
-- One Highlight on the character. Its skinned arms, legs and torso live
-- outside the character, so they're held inside it while it's outlined
-- (Util/LimbHold): the outline is the whole posed body, one silhouette.
type RevealMark = { highlight: Highlight, untilT: number }
local reveals: { [Model]: RevealMark } = {}

local function onReveal(targets: unknown, duration: unknown, info: unknown)
	if typeof(targets) ~= "table" or typeof(duration) ~= "number" then
		return
	end
	-- An upgrade's own look (Recon's Ping Spike) may replace the outline.
	if typeof(info) == "table" then
		local d = table.clone(info :: { [string]: any })
		d.targets = targets
		d.duration = duration
		if UpgradeFx.onFx("Reveal", d) then
			return
		end
	end
	local untilT = os.clock() + math.clamp(duration :: number, 0, 10)
	-- pairs, not ipairs: a model that isn't streamed in arrives as a hole.
	for _, target in pairs(targets :: { [any]: any }) do
		if typeof(target) == "Instance" and (target :: Instance):IsA("Model") then
			local model = target :: Model
			local mark = reveals[model]
			if mark then
				mark.untilT = untilT
			else
				local h = Instance.new("Highlight")
				h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
				h.FillColor = TeamColor.ENEMY
				h.OutlineColor = TeamColor.ENEMY
				h.FillTransparency = 0.55
				h.OutlineTransparency = 0
				h.Adornee = model
				h.Parent = fxFolder()
				LimbHold.take(model)
				reveals[model] = { highlight = h, untilT = untilT }
			end
		end
	end
end

-- Placed objects ---------------------------------------------------------------------

-- Mod objects are dressed per viewer: a placed pad is a charcoal plate with
-- team-coloured chevrons scrolling toward the launch, a Firewall a team-
-- coloured shimmer with hex panels on both faces. They flash white when hit.
local objectFlash: { [BasePart]: number } = {}
local skins: { [BasePart]: { Texture } } = {}
-- Placed objects wearing their finished model (ModProps.dress): the server
-- part is the hitbox, hidden on this client; the model is the look.
type Dressed = { model: Model, energy: { BasePart }, arrows: { BasePart }, flashing: boolean }
local dressed: { [BasePart]: Dressed } = {}
local ARROW_CHASE = 1.6 -- cycles per second of a finished pad's arrow chase

local function objectColor(part: BasePart): Color3
	local team = StateValues.get(part, "TeamId")
	return TeamColor.forTeam(if typeof(team) == "number" then team else nil)
end

-- The part's own colour at rest.
local function restColor(part: BasePart): Color3
	return objectColor(part)
end

local function undress(part: BasePart)
	local d = dressed[part]
	if d then
		dressed[part] = nil
		d.model:Destroy()
	end
end

-- The finished model on a placed part, when it's installed. Returns true
-- when it dressed the part.
local function dress(part: BasePart): boolean
	local model = ModProps.dress(part, objectColor(part))
	if not model then
		return false
	end
	local energy, arrows = {}, {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and StateValues.get(d, "Energy") == true then
			table.insert(energy, d)
			if string.match(d.Name, "^Arrow%d") then
				table.insert(arrows, d)
			end
		end
	end
	table.sort(arrows, function(a, b)
		return a.Name < b.Name
	end)
	model.Parent = fxFolder()
	part.LocalTransparencyModifier = 1
	dressed[part] = { model = model, energy = energy, arrows = arrows, flashing = false }
	part.AncestryChanged:Connect(function()
		if not part:IsDescendantOf(workspace) then
			undress(part)
		end
	end)
	return true
end

-- Parts already dressed: StreamingEnabled parents a part to nil and back,
-- and it must not get a second set of skins and connections.
local known: { [BasePart]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- The stuck Recon dart: the thrown dart model at the part's tip (the part's
-- -Z is the way it flew in).
local function dressDart(part: BasePart)
	local template = ModProps.get("ReconDart", objectColor(part))
	if not template then
		return
	end
	local model = template:Clone()
	model:PivotTo(part.CFrame * CFrame.new(0, 0, -part.Size.Z / 2))
	local energy = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
			table.insert(energy, d)
		end
	end
	model.Parent = fxFolder()
	part.LocalTransparencyModifier = 1
	dressed[part] = { model = model, energy = energy, arrows = {}, flashing = false }
	part.AncestryChanged:Connect(function()
		if not part:IsDescendantOf(workspace) then
			undress(part)
		end
	end)
end

local function sameScopeObject(part: BasePart): boolean
	if ServerRole.isMatch() then
		return true
	end
	local matchAttr = part:GetAttribute("ReplayMatchId") or part:GetAttribute(PlayZone.MATCH_ID)
	if typeof(matchAttr) == "string" then
		return PlayZone.get(player) == "Match" and PlayZone.matchId(player) == matchAttr
	end
	local ownerId = StateValues.get(part, "OwnerId")
	if typeof(ownerId) == "number" and ownerId > 0 then
		local owner = Players:GetPlayerByUserId(ownerId)
		return owner ~= nil and PlayZone.inSameScope(player, owner)
	end
	if PlayZone.get(player) == "Range" then
		return false
	end
	local cam = Workspace.CurrentCamera
	return not cam or (cam.CFrame.Position - part.Position).Magnitude <= 800
end

local function colourObject(part: Instance)
	if not part:IsA("BasePart") or not sameScopeObject(part) then
		return
	end
	if known[part] then
		if not dressed[part] and not skins[part] then
			-- Streamed back in: put the model back.
			if StateValues.get(part, "Kind") == "ReconDart" then
				dressDart(part)
			else
				dress(part)
			end
		end
		return
	end
	if StateValues.get(part, "Kind") == "Roller" then
		-- The bot is drawn and moved by RollerFx (it follows the server part).
		RollerFx.track(part, objectColor(part))
		return
	end
	known[part] = true
	if StateValues.get(part, "Kind") == "ReconDart" then
		dressDart(part)
	else
		dress(part) -- the finished model carries the look, if there is one
	end
	part.Color = restColor(part)
	part.Destroying:Connect(function()
		skins[part] = nil
	end)
	local lastHp = StateValues.get(part, "Hp")
	StateValues.changed(part, "Hp"):Connect(function()
		local hp = StateValues.get(part, "Hp")
		if typeof(hp) == "number" and typeof(lastHp) == "number" and hp < lastHp then
			objectFlash[part] = os.clock()
		end
		lastHp = hp
	end)
end

local function onPlaced(data: { [string]: any })
	local at = data.at
	if typeof(at) ~= "Vector3" then
		return
	end
	local color = teamColor(data)
	ModVfx.quad({
		texture = Tex.MOD_RING,
		cframe = CFrame.new(at),
		from = 1,
		to = 10,
		color = color,
		life = 0.35,
	})
	ModVfx.burst(at, color, 14, "Sparkle")
end

local function onObjectGone(data: { [string]: any })
	local at, size = data.at, data.size
	if typeof(at) ~= "Vector3" or typeof(size) ~= "Vector3" then
		return
	end
	local color = TeamColor.forTeam(if typeof(data.team) == "number" then data.team else nil)
	local broken = data.why == "Broken"
	if data.kind == "Recall" and (data.why == "Used" or data.why == "PickedUp") then
		return -- the teleport / pick-up has its own effects (RecallFx)
	end
	if data.kind == "Recall" and broken then
		ModAudio.play(S.Recall.destroyed, at)
		ModAudio.play(S.Recall.destroyedBreak, at)
		ModVfx.burst(at, Color3.fromHex("9B6BFF"), 16, "Sparkle")
	end
	if data.kind == "Roller" then
		if broken then
			ModAudio.play(S.Roller.destroyed, at)
			ModAudio.play(S.Roller.destroyedBreak, at)
			ModVfx.burst(at, color, 24, "Sparkle")
		end
		return -- a blast or a fizzle has its own effects
	end
	if data.kind == "ReconDart" and broken then
		ModAudio.play(S.Recon.destroyed, at)
		ModAudio.play(S.Recon.destroyedBreak, at)
		ModVfx.burst(at, Color3.fromHex("9BE7FF"), 16, "Sparkle")
	end
	ModVfx.shell({
		shape = Enum.PartType.Block,
		cframe = CFrame.new(at),
		from = size,
		to = size * (if broken then 1.4 else 1.05),
		color = color,
		life = if broken then 0.3 else 0.25,
		alpha0 = 0.3,
		material = Enum.Material.Neon,
	})
	ModVfx.burst(at, color, if broken then 30 else 10, "Sparkle")
end

-- The free pack -----------------------------------------------------------------------

-- A camera shake that falls off with distance (`reach`: radii it's felt in).
local function blastShake(at: Vector3, radius: number, strength: number, reach: number)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local away = (cam.CFrame.Position - at).Magnitude
	local far = radius * reach
	if away < far then
		CameraController.shake(strength * (1 - away / far))
	end
end

local function onShockBurst(data: { [string]: any })
	local at, radius = data.at, data.radius
	if typeof(at) ~= "Vector3" or typeof(radius) ~= "number" then
		return
	end
	local normal = if typeof(data.normal) == "Vector3" then data.normal else Vector3.yAxis
	local static = data.static == true
	local struck: { Vector3 } = {}
	if typeof(data.struck) == "table" then
		for _, p in data.struck do
			if typeof(p) == "Vector3" and #struck < 6 then
				table.insert(struck, p)
			end
		end
	end
	BlastFx.shock(at, normal, radius, teamColor(data), static, struck)
	ModAudio.play(if static then S.ShockDart.static else S.ShockDart.burst, at)
	ModAudio.play(S.ShockDart.burstCrack, at)
	ModAudio.play(S.ShockDart.crackle, at)
	blastShake(at, radius, 0.4, 3)
end

-- Battle pass powers --------------------------------------------------------------------

-- Ends the flying orb of the throw that started at `start` now (it latched or died).
local function cutFlight(id: string, start: unknown)
	if typeof(start) ~= "number" then
		return
	end
	local serverNow = Workspace:GetServerTimeNow()
	for _, f in flights do
		if f.start == start and string.sub(f.key, 1, #id) == id then
			f.fuse = math.min(f.fuse, serverNow - f.start)
		end
	end
end

local function onSmokePop(data: { [string]: any })
	local at, radius, duration, start = data.at, data.radius, data.duration, data.start
	if
		typeof(at) ~= "Vector3"
		or typeof(radius) ~= "number"
		or typeof(duration) ~= "number"
		or typeof(start) ~= "number"
	then
		return
	end
	local grow = if typeof(data.grow) == "number" then data.grow else 0.6
	local fade = if typeof(data.fade) == "number" then data.fade else 1
	SmokeFx.pop(at, radius, duration, grow, fade, start, data.toxic == true)
	blastShake(at, radius, 0.25, 3)
end

local function onShockLatch(data: { [string]: any })
	local target, at = data.target, data.at
	cutFlight("ElectricShock", data.start)
	ShockStrikeFx.endBeacon(data.start)
	if typeof(at) ~= "Vector3" or typeof(target) ~= "Instance" or not target:IsA("Model") then
		return
	end
	local warning = if typeof(data.warning) == "number" then data.warning else 0.5
	ShockStrikeFx.latch(target, at, warning, teamColor(data))
end

local function onShockStrike(data: { [string]: any })
	local at = data.at
	if typeof(at) ~= "Vector3" then
		return
	end
	local function points(list: unknown): { Vector3 }
		local out = {}
		if typeof(list) == "table" then
			for _, p in list :: { any } do
				if typeof(p) == "Vector3" and #out < 6 then
					table.insert(out, p)
				end
			end
		end
		return out
	end
	local target = data.target
	ShockStrikeFx.strike(
		at,
		teamColor(data),
		points(data.chain),
		points(data.splash),
		if typeof(target) == "Instance" and target:IsA("Model") then target else nil,
		data.storm == true
	)
	blastShake(at, 12, 1.3, 6) -- a smite: a big shake for anyone near
	-- your own smite: hit markers and damage numbers like a gun hit (owner 2026-11-27)
	if data.caster == player then
		local hitTarget = if typeof(target) == "Instance" then target else nil
		local damage = if typeof(data.damage) == "number" then data.damage else 0
		local killed = data.killed == true
		HudController.hitMarker(true) -- the red, emphasised marker
		if killed then
			HudController.killMarker()
		end
		if damage > 0 then
			HudController.damageNumber(damage, true, at, killed, hitTarget)
		end
		local chainDamage = if typeof(data.chainDamage) == "number" then data.chainDamage else 0
		for i, p in points(data.chain) do
			task.delay(0.1 * i, function()
				HudController.hitMarker(false)
				HudController.damageNumber(chainDamage, false, p, false, nil)
			end)
		end
		local splashDamage = if typeof(data.splashDamage) == "number" then data.splashDamage else 0
		for _, p in points(data.splash) do
			HudController.damageNumber(splashDamage, false, p, false, nil)
		end
	end
end

local function onFlashPop(data: { [string]: any })
	local at = data.at
	if typeof(at) ~= "Vector3" then
		return
	end
	local exposure = data.exposure == true
	local range = if typeof(data.range) == "number" then data.range else 30
	BlastFx.flashPop(at, teamColor(data), exposure, range)
	ModAudio.play(if exposure then S.Flash.exposure else S.Flash.pop, at)
	if not exposure then
		ModAudio.play(S.Flash.popThump, at)
		ModAudio.play(S.Flash.popFlash, at)
		ModAudio.play(S.Flash.popZap, at)
	end
end

local function onRollerBoom(data: { [string]: any })
	local at, radius = data.at, data.radius
	if typeof(at) ~= "Vector3" or typeof(radius) ~= "number" then
		return
	end
	BlastFx.roller(at, radius, teamColor(data))
	ModAudio.play(S.Roller.boom, at)
	ModAudio.play(S.Roller.boomBlast, at)
	blastShake(at, radius, 0.8, 4)
end

-- Round over ------------------------------------------------------------------------

-- Every timed Mod effect this client still draws or plays goes (a short fade,
-- no pop): the server's "RoundClear" (MatchService.closeRound, at a round's
-- and a match's end) and leaving the match zone. One module failing mustn't
-- keep the rest on screen.
local CLEARERS: { [string]: (who: string?) -> () } = {
	SmokeFx = SmokeFx.clearAll,
	StimFx = StimFx.clearAll,
	HealFx = HealFx.clearAll,
	MollyFx = MollyFx.clearAll,
	WallFx = WallFx.clearAll,
	FrostFx = FrostFx.clearAll,
	RecallFx = RecallFx.clearAll,
	ShockStrikeFx = ShockStrikeFx.clearAll,
	RollerFx = RollerFx.clearAll,
	FlashFx = FlashFx.clearAll,
	BlastFx = BlastFx.clearAll,
	ModVfx = ModVfx.clearAll,
	UpgradeFx = UpgradeFx.clearAll,
}

-- One caster's lasting effects, when they leave a match that goes on (FxOwner): the clearers that know whose theirs are.
local OWNED = { "SmokeFx", "StimFx", "MollyFx", "ShockStrikeFx", "ModVfx" }
local function clearOwner(who: string)
	for _, f in flights do
		if f.owner == who then
			f.fuse = -math.huge
		end
	end
	for _, name in OWNED do
		local ok, err = pcall(CLEARERS[name], who)
		if not ok then
			warn(`[ModFxController] {name}.clearAll failed:`, err)
		end
	end
end

-- What is left of a whole match on this screen, powers and all (the arena's end; a match client going away): bullet
-- holes, gouges, casings, dropped magazines and the bodies lying about.
function ModFxController.clearMatch()
	ModFxController.clearRound()
	for name, clear in
		{ ImpactFx = ImpactFx.clearAll, ShellFx = ShellFx.clearAll, MagDrop = MagDrop.clearAll }
	do
		local ok, err = pcall(clear)
		if not ok then
			warn(`[ModFxController] {name}.clearAll failed:`, err)
		end
	end
	for _, copy in CollectionService:GetTagged(DeathFxController.COPY_TAG) do
		copy:Destroy()
	end
end

function ModFxController.clearRound()
	-- canisters still in the air land (back to the pool) on the next frame
	for _, f in flights do
		f.fuse = -math.huge
	end
	for target, record in activeHeals do
		endHeal(target, record)
	end
	for name, clear in CLEARERS do
		local ok, err = pcall(clear)
		if not ok then
			warn(`[ModFxController] {name}.clearAll failed:`, err)
		end
	end
end

local function drawFx(kind: unknown, data: unknown)
	if typeof(kind) ~= "string" or typeof(data) ~= "table" then
		return
	end
	local d = data :: { [string]: any }
	if kind == "RoundClear" then
		if d.match == true then
			ModFxController.clearMatch()
		else
			ModFxController.clearRound()
		end
		return
	elseif kind == "OwnerClear" then
		if typeof(d.owner) == "string" then
			clearOwner(d.owner)
		end
		return
	end
	-- The upgrade levels' own effects first (a glitched look may replace ours).
	if UpgradeFx.onFx(kind, d) then
		return
	end
	if kind == "FirewallCast" then
		-- The push-out whoosh at the caster (ours is played on the press).
		if d.caster ~= player and typeof(d.at) == "Vector3" then
			ModAudio.play(S.Firewall.cast, d.at)
		end
	elseif kind == "MollyThrow" then
		onCanisterThrow("Molly", S.Molly, d)
	elseif kind == "FrostThrow" then
		onCanisterThrow("Frost", S.Frost, d)
	elseif kind == "FrostBurst" then
		onFrostBurst(d)
	elseif kind == "FrostFizzle" then
		if typeof(d.at) == "Vector3" then
			FrostFx.fizzle(d.at)
		end
	elseif kind == "MollyBurst" then
		onMollyBurst(d)
	elseif kind == "MollyFizzle" then
		if typeof(d.at) == "Vector3" then
			MollyFx.fizzle(d.at)
		end
	elseif kind == "Heal" then
		onHeal(d)
	elseif kind == "ReconThrow" then
		onCanisterThrow("ReconDart", S.Recon, d)
	elseif kind == "ReconStick" then
		if typeof(d.at) == "Vector3" then
			ModAudio.play(S.Recon.stick, d.at)
		end
	elseif kind == "ReconPulse" then
		onReconPulse(d)
	elseif kind == "ShockThrow" then
		onCanisterThrow("ShockBolt", S.ShockDart, d)
	elseif kind == "ShockBurst" then
		onShockBurst(d)
	elseif kind == "FlashThrow" then
		onCanisterThrow("Flash", S.Flash, d)
	elseif kind == "FlashPop" then
		onFlashPop(d)
	elseif kind == "SmokeThrow" then
		onCanisterThrow("Smoke", S.Smoke, d)
	elseif kind == "SmokePop" then
		onSmokePop(d)
	elseif kind == "SmokeFizzle" then
		if typeof(d.at) == "Vector3" then
			SmokeFx.fizzle(d.at)
		end
	elseif kind == "ShockOrbThrow" then
		onCanisterThrow("ElectricShock", S.ElectricShock, d)
	elseif kind == "ShockLatch" then
		onShockLatch(d)
	elseif kind == "ShockStrike" then
		onShockStrike(d)
	elseif kind == "ShockBeacon" then
		if
			typeof(d.at) == "Vector3"
			and typeof(d.start) == "number"
			and typeof(d.life) == "number"
			and typeof(d.radius) == "number"
		then
			ShockStrikeFx.beacon(d.start, d.at, d.life, d.radius, teamColor(d))
		end
	elseif kind == "ShockStormBolt" then
		if typeof(d.at) == "Vector3" then
			ShockStrikeFx.stormBolt(d.at, if typeof(d.radius) == "number" then d.radius else 4)
			blastShake(d.at, 6, 0.6, 4)
			local hits = d.hits
			if d.caster == player and typeof(hits) == "table" and typeof(d.damage) == "number" then
				for _, p in hits :: { any } do
					if typeof(p) == "Vector3" then
						HudController.hitMarker(false)
						HudController.damageNumber(d.damage, false, p, false, nil)
					end
				end
			end
		end
	elseif kind == "ShockFizzle" then
		cutFlight("ElectricShock", d.start)
		ShockStrikeFx.endBeacon(d.start)
		if typeof(d.at) == "Vector3" then
			ShockStrikeFx.fizzle(d.at, teamColor(d))
		end
	elseif kind == "RollerBoom" then
		onRollerBoom(d)
	elseif kind == "RollerFizzle" then
		if typeof(d.at) == "Vector3" then
			ModAudio.play(S.Roller.fizzle, d.at)
			ModVfx.burst(d.at, teamColor(d), 12, "Sparkle")
		end
	elseif kind == "RecallPlaced" then
		RecallFx.placed(d)
	elseif kind == "RecallWindup" then
		RecallFx.windup(d)
	elseif kind == "RecallArrive" then
		RecallFx.arrive(d)
	elseif kind == "RecallPickedUp" then
		RecallFx.pickedUp(d)
	elseif kind == "StimDrop" then
		if
			typeof(d.at) == "Vector3"
			and typeof(d.look) == "Vector3"
			and typeof(d.from) == "Vector3"
			and typeof(d.release) == "number"
			and typeof(d.toss) == "number"
			and typeof(d.radius) == "number"
			and typeof(d.duration) == "number"
			and typeof(d.deploy) == "number"
			and typeof(d.start) == "number"
		then
			StimFx.drop({
				at = d.at,
				look = d.look,
				from = d.from,
				release = d.release,
				toss = d.toss,
				radius = d.radius,
				duration = d.duration,
				deploy = d.deploy,
				start = d.start,
				color = teamColor(d),
				own = d.caster == player, -- leaves from our first-person hand
			})
		end
	elseif kind == "Placed" then
		onPlaced(d)
	elseif kind == "ObjectGone" then
		onObjectGone(d)
	end
end

-- (what it draws knows whose it is)
local function onFx(kind: unknown, data: unknown)
	local owner = if typeof(data) == "table" then (data :: any).owner else nil
	FxOwner.current = if typeof(owner) == "string" then owner else nil
	local ok, err = xpcall(drawFx, debug.traceback, kind, data)
	FxOwner.current = nil
	if not ok then
		warn("[ModFxController]", err)
	end
end

-- Per frame ---------------------------------------------------------------------------

local function update(dt: number)
	local now = os.clock()
	local serverNow = Workspace:GetServerTimeNow()

	for i = #flights, 1, -1 do
		local f = flights[i]
		local t = serverNow - f.start
		if t >= f.fuse then
			table.remove(flights, i)
			ModAudio.stopHum(f.hum)
			local sparks = f.sparks
			if sparks then
				sparks.Rate = 0
			end
			local streak = f.streak
			if streak then
				streak.Enabled = false
				local light = streak.Parent and streak.Parent:FindFirstChild("ReconLight")
				if light and light:IsA("PointLight") then
					light.Enabled = false
				end
			end
			f.model.Parent = nil
			local free = grenadeFree[f.key]
			if not free then
				free = {}
				grenadeFree[f.key] = free
			end
			table.insert(free, f.model)
			continue
		end
		local pos = Projectile.positionAt(f.path, math.max(t, 0))
		local from, fromAt = f.from, f.fromAt
		if from and fromAt then
			local k = math.clamp((t - fromAt) / OWN_RELEASE_BLEND, 0, 1)
			if k < 1 then
				pos += from * (1 - k * k * (3 - 2 * k))
			else
				f.from = nil
			end
		end
		local spin = f.spin or 9
		if f.pointed then
			-- A dart points where it's going (its tip is -Z).
			local ahead = Projectile.positionAt(f.path, math.max(t, 0) + 0.02)
			if (ahead - pos).Magnitude > 1e-3 then
				f.model:PivotTo(CFrame.lookAt(pos, ahead))
			end
		else
			f.model:PivotTo(CFrame.new(pos) * CFrame.Angles(t * spin, t * spin * 0.55, 0))
		end
		-- Fuse blink, faster as it runs out.
		local rate = 4 + 14 * (t / f.fuse)
		local on = not f.blink or math.sin(now * rate * math.pi * 2) > 0
		for _, g in f.glow do
			g.Transparency = if on then 0 else 0.6
		end
	end
	ModVfx.step()
	BlastFx.step()
	FlashFx.step()
	RollerFx.step(dt)
	MollyFx.step()
	SmokeFx.step()
	HealFx.step()
	StimFx.step()
	RecallFx.step()
	WallFx.step()
	FrostFx.step()
	UpgradeFx.step(dt)
	for model, mark in reveals do
		-- Over, gone (a respawn, streamed out) or down (the body is hidden and
		-- its falling copy takes over: Controllers/DeathFxController).
		if now >= mark.untilT or not model.Parent or Health.isDowned(model) then
			mark.highlight:Destroy()
			LimbHold.release(model)
			reveals[model] = nil
		end
	end
	for part, at in objectFlash do
		local done = now - at >= 0.12 or not part.Parent
		if done then
			objectFlash[part] = nil
		end
		part.Color = if done then restColor(part) else Color3.new(1, 1, 1)
		local list = skins[part]
		if list then
			for _, t in list do
				t.Color3 = if done then objectColor(part) else Color3.new(1, 1, 1)
			end
		end
		local d = dressed[part]
		if d and (done or not d.flashing) then
			d.flashing = not done
			local c = if done then objectColor(part) else Color3.new(1, 1, 1)
			for _, e in d.energy do
				e.Color = c
				for _, decal in e:GetChildren() do
					if decal:IsA("Decal") then
						decal.Color3 = c
					end
				end
			end
		end
	end
	-- Pad arrows chase toward the launch, back to front.
	for _, d in dressed do
		local n = #d.arrows
		for i, arrow in d.arrows do
			local phase = (now * ARROW_CHASE - (i - 1) / n) % 1
			arrow.Transparency = 0.65 * phase
		end
	end
	for part in skins do
		if not part.Parent then
			skins[part] = nil
		end
	end
	-- Recon darts: a slow blink, a bright flash on each pulse.
	for i = #recentPulses, 1, -1 do
		if now - recentPulses[i].t > 0.25 then
			table.remove(recentPulses, i)
		end
	end
	for part, d in dressed do
		if StateValues.get(part, "Kind") == "ReconDart" then
			local flashing = false
			for _, p in recentPulses do
				if (p.at - part.Position).Magnitude < 2 then
					flashing = true
				end
			end
			local on = flashing or math.sin(now * 8) > 0.3
			for _, g in d.energy do
				g.Transparency = if flashing then 0 elseif on then 0.2 else 0.75
			end
		end
	end

	for i = #floaters, 1, -1 do
		local f = floaters[i]
		local k = (now - f.born) / FLOATER_TIME
		if k >= 1 then
			table.remove(floaters, i)
			f.gui.Parent = nil
			f.gui.Adornee = nil
			table.insert(floaterFree, f)
			continue
		end
		f.gui.StudsOffsetWorldSpace = Vector3.new(0, 2 + 1.5 * k, 0)
		f.label.TextTransparency = k * k
		f.label.TextStrokeTransparency = 0.4 + 0.6 * k
	end
end

function ModFxController.start()
	Net.event("ModFx").OnClientEvent:Connect(onFx)
	Net.event("ModReveal").OnClientEvent:Connect(onReveal)
	WallFx.start()
	UpgradeFx.start()
	RunService.RenderStepped:Connect(update)
	-- Out of the match (lobby, Range): nothing from it stays drawn.
	PlayZone.onLocalChanged(function(zone)
		if zone ~= "Match" then
			ModFxController.clearRound()
		end
	end)
	-- Mod objects: coloured for this viewer as they stream in.
	task.spawn(function()
		local objects = Workspace:WaitForChild("ModObjects")
		objects.ChildAdded:Connect(function(child)
			task.defer(colourObject, child)
		end)
		for _, child in objects:GetChildren() do
			colourObject(child)
		end
	end)
end

return ModFxController
