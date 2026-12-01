--!strict
-- What your kills do on screen in the arena (owner 2026-11-30: "they kind of just pop up on the screen and just are
-- boring ... nicer and just feel more interactive"):
--  * every kill: sparks off the kill pop, a skull that flies up into your card in the top bar, and a bar that runs down
--    while the next kill still counts as the same run
--  * from the second on: a flame with how many, fed by every kill and burning out with the bar, and the screen's edges
--    warm up with it
--  * a word (DOUBLE, LEADER DOWN ...): a strip wipes open, the medal slams onto it, the letters drop on one by one, and it
--    all folds away into the flame
-- Screen: UI.Match.ArenaKill (tools/studio/BuildArenaUi.luau). Who decides what is said: Util/ArenaKillFx.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiWait = require(ReplicatedStorage.Shared.Util.UiWait)
local VfxTextures = require(ReplicatedStorage.Shared.Config.VfxTextures)

local ArenaArt = require(script.Parent.ArenaArt)

local ArenaCombo = {}

local need = UiWait.child
local tween = UiMotion.tween

local GOLD, CORAL, WHITE, DARK =
	Color3.fromHex("FFC83D"),
	Color3.fromHex("FF6B57"),
	Color3.fromHex("F4F6F9"),
	Color3.fromHex("06080C")
local FONT = Font.new("rbxassetid://12187365977", Enum.FontWeight.Heavy)
local SIZE = 54 -- the letters
local LETTER_GAP = 1
local MEDAL_W = 104
local STRIP_PAD = 44
local HOLD = 1.05 -- seconds a word stays
local POP_Y = 0.7315 -- the kill pop (UI.Match.KillFeed.Canvas.KillPop)
local RUN_X, RUN_HALF = 158, 80 -- design px
local FLY = 0.5 -- seconds the skull is on its way
local TRAIL = 5
local EDGE_FADE = 0.45
local HEAT = 0.055 -- of the edges, for each kill of a run past the first
local HEAT_MOST = 4
local SPARK_GRAVITY = 900 -- design px

type Letter = { holder: Frame, pop: UIScale, face: TextLabel, shadow: TextLabel }
type Spark = {
	frame: Frame,
	x: number,
	y: number,
	vx: number,
	vy: number,
	born: number,
	life: number,
	w: number,
	h: number,
}
type Flight = {
	images: { ImageLabel },
	from: Vector2,
	bend: Vector2,
	born: number,
	target: () -> GuiObject?,
	last: Vector2,
	done: () -> (),
}

local gui: ScreenGui
local fx: Frame
local combo: Frame
local comboPop: UIScale
local strip: ImageLabel
local edgeL: ImageLabel
local edgeR: ImageLabel
local rays: ImageLabel
local wave: ImageLabel
local letterHolder: Frame
local medal: ImageLabel
local medalPop: UIScale
local run: Frame
local runPop: UIScale
local flame: ImageLabel
local times: TextLabel
local timesPop: UIScale
local fill: Frame
local sideEdges: { Frame } = {}
local ready = false

local widths: { [string]: number } = {}
local letters: { Letter } = {}
local sparks: { Spark } = {}
local spare: { Frame } = {}
local flights: { Flight } = {}
local rng = Random.new()
local token, runToken = 0, 0

local chain = 0
local runEnds = 0
local flashColor, flashPeak, flashAt = WHITE, 0, -math.huge

-- Sparks -----------------------------------------------------------------------------------

-- Design px (1080 high) to this screen's.
local function unit(): number
	local size = gui.AbsoluteSize
	return math.max(math.min(size.X / 1920, size.Y / 1080), 0.2)
end

local function spark(at: Vector2, color: Color3, speed: number, upward: number)
	local frame = table.remove(spare)
	if not frame then
		local made = Instance.new("Frame")
		made.Name = "Spark"
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.BorderSizePixel = 0
		made.ZIndex = 6
		made.Parent = fx
		frame = made
	end
	local f = frame :: Frame
	local u = unit()
	local angle = rng:NextNumber(0, math.pi * 2)
	local v = rng:NextNumber(0.35, 1) * speed * u
	f.BackgroundColor3 = if rng:NextNumber() < 0.3 then WHITE else color
	f.BackgroundTransparency = 0
	f.Visible = true
	table.insert(sparks, {
		frame = f,
		x = at.X,
		y = at.Y,
		vx = math.cos(angle) * v,
		vy = math.sin(angle) * v - upward * u,
		born = os.clock(),
		life = rng:NextNumber(0.28, 0.55),
		w = rng:NextNumber(4, 8) * u,
		h = rng:NextNumber(16, 34) * u,
	})
end

local function sparkle(at: Vector2, color: Color3, n: number, speed: number, upward: number)
	if UiMotion.reduced() then
		n = math.ceil(n / 3)
	end
	for _ = 1, n do
		spark(at, color, speed, upward)
	end
end

local function stepSparks(now: number, dt: number)
	local g = SPARK_GRAVITY * unit()
	for i = #sparks, 1, -1 do
		local s = sparks[i]
		local t = (now - s.born) / s.life
		if t >= 1 then
			s.frame.Visible = false
			table.insert(spare, s.frame)
			table.remove(sparks, i)
			continue
		end
		s.vy += g * dt
		s.x += s.vx * dt
		s.y += s.vy * dt
		local left = 1 - t * t
		s.frame.Position = UDim2.fromOffset(s.x, s.y)
		s.frame.Size = UDim2.fromOffset(s.w * left, s.h * left)
		s.frame.Rotation = math.deg(math.atan2(s.vy, s.vx)) + 90
	end
end

local function centreOf(o: GuiObject): Vector2
	return o.AbsolutePosition + o.AbsoluteSize / 2 - fx.AbsolutePosition
end

-- The kill pop's middle, in the Fx layer (a phone has it at the side).
local function popSpot(): Vector2
	local feed = gui.Parent and gui.Parent:FindFirstChild("KillFeed")
	local pop = feed and feed:FindFirstChild("KillPop", true)
	if pop and pop:IsA("GuiObject") and pop.AbsoluteSize.X > 0 then
		return centreOf(pop)
	end
	local size = gui.AbsoluteSize
	return Vector2.new(size.X * 0.5, size.Y * POP_Y)
end

-- The flame stands beside it, on the side with room.
local function placeRun()
	local fit = run.Parent and run.Parent:FindFirstChild("Fit")
	local scale = if fit and fit:IsA("UIScale") then math.max(fit.Scale, 0.05) else 1
	local pop = popSpot()
	local size = gui.AbsoluteSize
	local x = pop.X / scale + RUN_X
	if x + RUN_HALF > size.X / scale then
		x = pop.X / scale - RUN_X
	end
	run.Position = UDim2.fromOffset(x, pop.Y / scale)
end

-- The skull to your card -----------------------------------------------------------------------

local function stepFlights(now: number)
	for i = #flights, 1, -1 do
		local f = flights[i]
		local t = (now - f.born) / FLY
		local target = f.target()
		local to = if target then centreOf(target) else f.last
		f.last = to
		if t >= 1 then
			for _, image in f.images do
				image:Destroy()
			end
			table.remove(flights, i)
			sparkle(to, GOLD, 9, 330, 0)
			f.done()
			continue
		end
		for n, image in f.images do
			-- the trail is where the skull was a moment ago
			local at = math.clamp(t - (n - 1) * 0.035, 0, 1)
			local e = at * at * (3 - 2 * at)
			e = e * 0.45 + at * at * at * 0.55
			local flat = f.from:Lerp(to, e)
			local arc = f.bend * math.sin(e * math.pi)
			local size = (if n == 1 then 58 else 40 - n * 3) * (1 - 0.4 * e) * unit()
			image.Position = UDim2.fromOffset(flat.X + arc.X, flat.Y + arc.Y)
			image.Size = UDim2.fromOffset(size, size)
			image.Rotation = if n == 1 then (1 - e) * -40 else image.Rotation
			image.Visible = n == 1 or t > (n - 1) * 0.035
		end
	end
end

-- A skull from the kill pop into `target` (nil: where it last was); `done` when it lands.
function ArenaCombo.fly(target: () -> GuiObject?, done: () -> ())
	local to = target()
	if not ready or not to or UiMotion.reduced() then
		done()
		return
	end
	local from = popSpot()
	local images: { ImageLabel } = {}
	for n = 1, TRAIL do
		local image = Instance.new("ImageLabel")
		image.Name = "Skull"
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.BackgroundTransparency = 1
		image.ScaleType = Enum.ScaleType.Fit
		image.Image = ArenaArt.id("Skull")
		image.ImageColor3 = if n == 1 then WHITE else GOLD
		image.ImageTransparency = if n == 1 then 0 else 0.3 + n * 0.12
		image.ZIndex = 8 - n
		image.Visible = false
		image.Parent = fx
		table.insert(images, image)
	end
	local goal = centreOf(to)
	local side = if goal.X >= from.X then 1 else -1
	table.insert(flights, {
		images = images,
		from = from,
		bend = Vector2.new(side * 190, 30) * unit(),
		born = os.clock(),
		target = target,
		last = goal,
		done = done,
	})
end

-- Seconds until a skull that is on its way lands (0: none).
function ArenaCombo.landsIn(): number
	local f = flights[#flights]
	return if f then math.max(f.born + FLY - os.clock(), 0) else 0
end

-- The word ----------------------------------------------------------------------------------------

local function measure(char: string): number
	return widths[char] or SIZE * 0.66
end

local function learnWidths()
	local params = Instance.new("GetTextBoundsParams")
	params.Font = FONT
	params.Size = SIZE
	params.Width = 10000
	for char in string.gmatch("ABCDEFGHIKLMNOPQRTUWY0123456789", ".") do
		params.Text = char
		local ok, size = pcall(TextService.GetTextBoundsAsync, TextService, params)
		if ok then
			widths[char] = size.X
		end
	end
	widths[" "] = SIZE * 0.3
end

local function letter(i: number): Letter
	local found = letters[i]
	if found then
		return found
	end
	local holder = Instance.new("Frame")
	holder.Name = "Letter" .. i
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(SIZE * 1.4, SIZE * 1.4)
	holder.BackgroundTransparency = 1
	local pop = Instance.new("UIScale")
	pop.Parent = holder
	local function label(name: string, color: Color3, y: number, z: number): TextLabel
		local t = Instance.new("TextLabel")
		t.Name = name
		t.Size = UDim2.fromScale(1, 1)
		t.Position = UDim2.fromOffset(0, y)
		t.BackgroundTransparency = 1
		t.FontFace = FONT
		t.TextSize = SIZE
		t.TextColor3 = color
		t.ZIndex = z
		t.Parent = holder
		return t
	end
	local made: Letter = {
		holder = holder,
		pop = pop,
		shadow = label("Shadow", DARK, 4, 5),
		face = label("Face", WHITE, 0, 6),
	}
	holder.Parent = letterHolder
	letters[i] = made
	return made
end

local IN, OUT = Enum.EasingDirection.In, Enum.EasingDirection.Out
local QUAD, BACK = Enum.EasingStyle.Quad, Enum.EasingStyle.Back

local function ringOut(at: UDim2, color: Color3, from: number, to: number, time: number)
	wave.Position = at
	wave.ImageColor3 = color
	wave.Size = UDim2.fromOffset(from, from)
	wave.ImageTransparency = 0.1
	tween(wave, time, { Size = UDim2.fromOffset(to, to) })
	TweenService:Create(wave, TweenInfo.new(time, QUAD, IN), { ImageTransparency = 1 }):Play()
end

-- The strip, the medal and the letters. `heavy` 1 to 4: how hard it lands.
function ArenaCombo.word(text: string, color: Color3, picture: string, heavy: number)
	if not ready then
		return
	end
	token += 1
	local mine = token
	local reduced = UiMotion.reduced()
	local chars: { string } = {}
	local total = 0
	for char in string.gmatch(text, ".") do
		table.insert(chars, char)
		total += measure(char) + LETTER_GAP
	end
	local hasMedal = picture ~= "" and ArenaArt.set(medal, picture)
	local lead = if hasMedal then MEDAL_W else 0
	local width = total + lead + STRIP_PAD * 2
	local left = -width / 2

	combo.Visible = true
	comboPop.Scale = 1
	-- the strip wipes open from where the medal lands
	strip.ImageTransparency = 0.04
	strip.Size = UDim2.fromOffset(30, 66)
	tween(strip, 0.2, { Size = UDim2.fromOffset(width, 66) })
	for side, edge in { edgeL, edgeR } do
		edge.ImageColor3 = color
		edge.ImageTransparency = 0
		edge.Position = UDim2.fromScale(0.5, 0.5)
		local x = width / 2 * (if side == 1 then -1 else 1)
		tween(edge, 0.2, { Position = UDim2.new(0.5, x, 0.5, 0) })
	end
	if heavy >= 3 and ArenaArt.set(rays, "WinnerRays") then
		rays.ImageTransparency = 0.2
		rays.Size = UDim2.fromOffset(500, 190)
		tween(rays, 0.5, { Size = UDim2.fromOffset(900, 344) })
		tween(rays, 0.9, { ImageTransparency = 1 }, QUAD)
	else
		rays.Visible = false
	end
	if hasMedal then
		local at = UDim2.new(0.5, left + STRIP_PAD * 0.4 + MEDAL_W / 2, 0.5, 0)
		medal.Position = at
		medal.ImageTransparency = 0
		medal.Rotation = -26
		medalPop.Scale = if reduced then 1 else 2.5
		tween(medal, 0.13, { Rotation = 5 }, QUAD, IN)
		tween(medalPop, 0.13, { Scale = 1 }, QUAD, IN)
		task.delay(0.13, function()
			if mine ~= token then
				return
			end
			-- it lands: a squash, a ring, sparks
			medalPop.Scale = 0.82
			tween(medalPop, 0.34, { Scale = 1.08 }, BACK, OUT)
			tween(medal, 0.3, { Rotation = 0 }, BACK, OUT)
			ringOut(at, color, 70, 190 + heavy * 40, 0.36)
			sparkle(centreOf(medal), color, 6 + heavy * 4, 380 + heavy * 90, 160)
		end)
	else
		medal.Visible = false
	end
	local x = left + STRIP_PAD + lead
	for i, char in chars do
		local l = letter(i)
		local w = measure(char)
		local home = UDim2.new(0.5, x + w / 2, 0.5, -2)
		x += w + LETTER_GAP
		l.face.Text, l.shadow.Text = char, char
		l.face.TextColor3 = color
		l.face.TextTransparency, l.shadow.TextTransparency = 1, 1
		l.holder.Visible = char ~= " "
		l.holder.Position = home - UDim2.fromOffset(0, 26)
		l.holder.Rotation = if i % 2 == 0 then 12 else -12
		l.pop.Scale = if reduced then 1 else 2
		task.delay(0.07 + i * 0.026, function()
			if mine ~= token then
				return
			end
			tween(l.face, 0.06, { TextTransparency = 0 })
			tween(l.shadow, 0.06, { TextTransparency = 0.35 })
			tween(l.pop, 0.11, { Scale = 1 }, QUAD, IN)
			tween(l.holder, 0.11, { Position = home, Rotation = 0 }, QUAD, IN)
			task.delay(0.11, function()
				if mine ~= token then
					return
				end
				-- each one lands white and takes its colour
				l.face.TextColor3 = WHITE
				tween(l.face, 0.3, { TextColor3 = color })
				l.pop.Scale = 0.9
				tween(l.pop, 0.26, { Scale = if heavy >= 4 then 1.08 else 1 }, BACK, OUT)
			end)
		end)
	end
	for i = #chars + 1, #letters do
		letters[i].holder.Visible = false
	end
	task.delay(HOLD + #chars * 0.02, function()
		if mine ~= token then
			return
		end
		-- it folds away (into the flame, while a run is on)
		for i, l in letters do
			if l.holder.Visible then
				local p = l.holder.Position
				task.delay((i - 1) * 0.012, function()
					if mine == token then
						tween(l.face, 0.12, { TextTransparency = 1 })
						tween(l.shadow, 0.12, { TextTransparency = 1 })
						tween(l.holder, 0.14, {
							Position = UDim2.new(0.5, p.X.Offset * 0.6, 0.5, 14),
						}, QUAD, IN)
						tween(l.pop, 0.14, { Scale = 0.6 }, QUAD, IN)
					end
				end)
			end
		end
		tween(strip, 0.2, { Size = UDim2.fromOffset(30, 66), ImageTransparency = 1 }, QUAD, IN)
		for _, edge in { edgeL, edgeR } do
			tween(edge, 0.2, {
				Position = UDim2.fromScale(0.5, 0.5),
				ImageTransparency = 1,
			}, QUAD, IN)
		end
		tween(medal, 0.2, {
			Position = UDim2.new(0.5, 60, 0.5, 60),
			ImageTransparency = 1,
		}, QUAD, IN)
		tween(medalPop, 0.2, { Scale = 0.4 }, QUAD, IN)
		task.delay(0.19, function()
			if mine == token and chain >= 2 and runEnds > os.clock() then
				runPop.Scale = 1.16
				tween(runPop, 0.3, { Scale = 1 })
			end
		end)
		task.delay(0.26, function()
			if mine == token then
				combo.Visible = false
			end
		end)
	end)
end

-- The run ------------------------------------------------------------------------------------------------

local function endRun()
	runToken += 1
	local mine = runToken
	if not run.Visible then
		return
	end
	tween(runPop, 0.16, { Scale = 0 }, QUAD, IN)
	task.delay(0.17, function()
		if mine == runToken then
			run.Visible = false
		end
	end)
end

-- A kill of mine, `n` of this run.
function ArenaCombo.kill(n: number, color: Color3)
	if not ready then
		return
	end
	chain = n
	runEnds = os.clock() + Config.MULTI.window
	placeRun()
	sparkle(popSpot(), color, 8 + math.min(n, 5) * 3, 420 + math.min(n, 5) * 60, 120)
	runToken += 1
	run.Visible = true
	if n == 1 then
		-- just the clock for the next one, until there is a run to show
		flame.Visible, times.Visible = false, false
		runPop.Scale = 0.8
		tween(runPop, 0.2, { Scale = 0.8 })
	else
		flame.Visible, times.Visible = ArenaArt.set(flame, "Streak"), true
		times.Text = "×" .. n
		times.TextColor3 = WHITE
		tween(times, 0.35, { TextColor3 = if n >= 3 then CORAL else GOLD })
		timesPop.Scale = 1.9
		tween(timesPop, 0.3, { Scale = 1 })
		runPop.Scale = if n == 2 then 0.5 else 1.2
		tween(runPop, 0.34, { Scale = 1 }, BACK, OUT)
		flame.Rotation = -18
		tween(flame, 0.4, { Rotation = 0 }, BACK, OUT)
		sparkle(centreOf(run), CORAL, 5, 260, 200)
	end
end

function ArenaCombo.flash(color: Color3, peak: number)
	flashColor, flashPeak, flashAt = color, peak, os.clock()
end

local function stepRun(now: number)
	local left = math.max(runEnds - now, 0) / Config.MULTI.window
	if run.Visible then
		fill.Size = UDim2.fromScale(left, 1)
		-- the flame breathes, faster as it burns down
		if flame.Visible then
			local beat = 0.5 + 0.5 * math.sin(now * (9 + 8 * (1 - left)))
			local size = 56 + 8 * beat * (0.4 + 0.6 * left)
			flame.Size = UDim2.fromOffset(size, size)
		end
	end
	if runEnds > 0 and now >= runEnds then
		runEnds = 0
		chain = 0
		endRun()
	end
	-- the edges: the flash of a kill, and the warmth of a run under it
	local flash = math.max(1 - (now - flashAt) / EDGE_FADE, 0)
	flash = flashPeak * flash * flash
	local heat = if chain >= 2
		then math.min(chain - 1, HEAT_MOST) * HEAT * left * (0.85 + 0.15 * math.sin(now * 7))
		else 0
	local color = if flash >= heat then flashColor else CORAL
	local clear = 1 - math.max(flash, heat)
	for _, edge in sideEdges do
		if clear < 0.999 or edge.BackgroundTransparency < 0.999 then
			edge.BackgroundColor3 = color
			edge.BackgroundTransparency = clear
		end
	end
end

-- You are down, or it is a new match.
function ArenaCombo.reset()
	chain = 0
	runEnds = 0
	if ready then
		endRun()
		token += 1
		combo.Visible = false
	end
end

function ArenaCombo.start(screen: ScreenGui)
	gui = screen
	fx = need(gui, "Fx") :: Frame
	sideEdges = { need(gui, "EdgeLeft") :: Frame, need(gui, "EdgeRight") :: Frame }
	local canvas = need(gui, "Canvas") :: Frame
	combo = need(canvas, "Combo") :: Frame
	comboPop = need(combo, "Pop") :: UIScale
	strip = need(combo, "Strip") :: ImageLabel
	edgeL = need(combo, "EdgeL") :: ImageLabel
	edgeR = need(combo, "EdgeR") :: ImageLabel
	rays = need(combo, "Rays") :: ImageLabel
	wave = need(combo, "Wave") :: ImageLabel
	wave.Image = VfxTextures.MOD_RING
	letterHolder = need(combo, "Letters") :: Frame
	medal = need(combo, "Medal") :: ImageLabel
	medalPop = need(medal, "Pop") :: UIScale
	run = need(canvas, "Run") :: Frame
	runPop = need(run, "Pop") :: UIScale
	flame = need(run, "Flame") :: ImageLabel
	times = need(run, "Times") :: TextLabel
	timesPop = need(times, "Pop") :: UIScale
	fill = need(need(run, "Track"), "Fill") :: Frame
	run.Visible = false
	ready = true
	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()
		stepSparks(now, dt)
		stepFlights(now)
		stepRun(now)
	end)
	learnWidths()
end

return ArenaCombo
