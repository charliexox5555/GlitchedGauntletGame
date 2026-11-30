--!strict
-- The guide's spotlight (owner 2026-11-29: "hone in like a box around the locker ... everything else is darkened"):
-- four dark panels leave a gold box round one control, which shrinks onto it from the whole screen, with a short line
-- beside it. Tapping the dark part closes it (`onDismiss`), so it can never trap anyone. One at a time, any device;
-- it follows its target every frame and hides by itself while the target isn't on screen.
-- Controllers/GuideController decides what and when.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")

local UiLayout = require(ReplicatedStorage.Shared.UiLayout)
local UiMotion = require(ReplicatedStorage.Shared.UiMotion)
local UiStyle = require(ReplicatedStorage.Shared.Config.UiStyle)

export type Spec = {
	key: string,
	target: () -> GuiObject?,
	title: string,
	sub: string,
	onDismiss: () -> (),
}

type Size = { title: number, sub: number, pad: number, gap: number }

local Spotlight = {}

local DARK = 0.3 -- the panels' transparency
local FOLLOW = 11 -- 1/s the box closes on its target
local FADE = 9 -- 1/s the whole thing fades in and out
local GOLD = UiStyle.COLOR.primary
local PLATE = Color3.fromHex("10141B")
local SIZES: { [string]: Size } = {
	Phone = { title = 16, sub = 12, pad = 5, gap = 10 },
	Tablet = { title = 20, sub = 15, pad = 7, gap = 12 },
	Desktop = { title = 22, sub = 15, pad = 8, gap = 14 },
	Console = { title = 26, sub = 18, pad = 10, gap = 16 },
}

local player = Players.LocalPlayer
local spec: Spec? = nil
local measuredFor = ""
local words = Vector2.zero

type Ui = {
	gui: ScreenGui,
	dark: { TextButton }, -- top, bottom, left, right
	box: Frame,
	stroke: UIStroke,
	plate: Frame,
	title: TextLabel,
	sub: TextLabel,
	strip: Frame,
}
local ui: Ui? = nil
local rect: { number }? = nil -- left, top, right, bottom (screen px)
local alpha = 0

local function label(plate: Frame, name: string, font: Font, color: Color3): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = font
	l.TextColor3 = color
	l.TextTransparency = 1
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Parent = plate
	return l
end

local function build(): Ui?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "GuideSpotlight"
	gui.DisplayOrder = 34 -- over the HUD and menus (30), under the notification tray (36) and MATCH FOUND (40)
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui:SetAttribute("KeepWithLocker", true) -- the Locker turns every other screen off each frame
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local dark: { TextButton } = {}
	for i = 1, 4 do
		local b = Instance.new("TextButton")
		b.Name = "Dark" .. i
		b.Text = ""
		b.AutoButtonColor = false
		b.Selectable = false
		b.BackgroundColor3 = Color3.new()
		b.BorderSizePixel = 0
		b.Parent = gui
		b.Activated:Connect(function()
			local s = spec
			if s then
				s.onDismiss()
			end
		end)
		dark[i] = b
	end
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.BackgroundTransparency = 1
	box.Active = false
	box.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = box
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 3
	stroke.Parent = box
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.AnchorPoint = Vector2.new(0.5, 0.5)
	plate.BackgroundColor3 = PLATE
	plate.BackgroundTransparency = 0.04
	plate.BorderSizePixel = 0
	plate.Parent = gui
	local plateCorner = Instance.new("UICorner")
	plateCorner.CornerRadius = UDim.new(0, 8)
	plateCorner.Parent = plate
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.BackgroundColor3 = GOLD
	strip.BorderSizePixel = 0
	strip.Parent = plate
	local made: Ui = {
		gui = gui,
		dark = dark,
		box = box,
		stroke = stroke,
		plate = plate,
		title = label(plate, "Title", UiStyle.FONT.display, Color3.new(1, 1, 1)),
		sub = label(plate, "Sub", UiStyle.FONT.label, UiStyle.COLOR.textSecondary),
		strip = strip,
	}
	gui.Parent = playerGui
	return made
end

local function onScreen(target: GuiObject?): boolean
	if
		not target
		or not target.Parent
		or target.AbsoluteSize.X < 4
		or target.AbsoluteSize.Y < 4
	then
		return false
	end
	local at: Instance? = target
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

-- The words' size, measured once per text and size.
local function measure(s: Spec, m: Size, width: number): Vector2
	local key = `{s.title}\0{s.sub}\0{m.title}\0{width}`
	if key == measuredFor then
		return words
	end
	local function bounds(text: string, font: Font, size: number): Vector2
		local params = Instance.new("GetTextBoundsParams")
		params.Text = text
		params.Font = font
		params.Size = size
		params.Width = width
		local ok, got = pcall(TextService.GetTextBoundsAsync, TextService, params)
		return if ok then got else Vector2.new(math.min(#text * size * 0.6, width), size * 1.2)
	end
	local a = bounds(s.title, UiStyle.FONT.display, m.title)
	local b = bounds(s.sub, UiStyle.FONT.label, m.sub)
	measuredFor = key
	words = Vector2.new(math.ceil(math.max(a.X, b.X)) + 4, math.ceil(a.Y + b.Y) + 4)
	return words
end

local function fadePlate(u: Ui)
	u.plate.BackgroundTransparency = 1 - 0.96 * alpha
	u.strip.BackgroundTransparency = 1 - alpha
	u.title.TextTransparency = 1 - alpha
	u.sub.TextTransparency = 1 - alpha
end

local function draw(u: Ui, s: Spec, r: { number }, size: Vector2)
	local l, t, rr, b = r[1], r[2], r[3], r[4]
	local see = 1 - (1 - DARK) * alpha
	local function place(i: number, x: number, y: number, w: number, h: number)
		local d = u.dark[i]
		d.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
		d.Size = UDim2.fromOffset(math.ceil(math.max(w, 0)), math.ceil(math.max(h, 0)))
		d.BackgroundTransparency = see
	end
	l, t, rr, b = math.floor(l), math.floor(t), math.ceil(rr), math.ceil(b)
	place(1, 0, 0, size.X, t)
	place(2, 0, b, size.X, size.Y - b)
	place(3, 0, t, l, b - t)
	place(4, rr, t, size.X - rr, b - t)
	u.box.Position = UDim2.fromOffset(l, t)
	u.box.Size = UDim2.fromOffset(rr - l, b - t)
	local breathe = if UiMotion.reduced() then 0 else 0.5 + 0.5 * math.sin(os.clock() * 4)
	u.stroke.Transparency = 1 - alpha * (1 - 0.35 * breathe)

	-- the words: above the box if they fit, else below it, else beside it; always whole on the screen
	local m = SIZES[UiLayout.family()] or SIZES.Desktop
	local room = math.min(size.X * 0.62, 420)
	local text = measure(s, m, room)
	local padX, padY = m.gap, math.floor(m.gap * 0.7)
	local w, h = text.X + padX * 2 + 8, text.Y + padY * 2
	local safe = GuiService:GetInsetArea(Enum.ScreenInsets.DeviceSafeInsets)
	local full = GuiService:GetInsetArea(Enum.ScreenInsets.None)
	local left, right = safe.Min.X - full.Min.X + 8, size.X - (full.Max.X - safe.Max.X) - 8
	local top, bottom = safe.Min.Y - full.Min.Y + 8, size.Y - (full.Max.Y - safe.Max.Y) - 8
	local x, y = (l + rr) / 2, t - m.gap - h / 2
	if y - h / 2 < top then
		y = b + m.gap + h / 2
		if y + h / 2 > bottom then
			y = math.clamp((t + b) / 2, top + h / 2, math.max(top + h / 2, bottom - h / 2))
			x = if l - left > right - rr then l - m.gap - w / 2 else rr + m.gap + w / 2
		end
	end
	x = math.clamp(x, left + w / 2, math.max(left + w / 2, right - w / 2))
	u.plate.Position = UDim2.fromOffset(math.round(x), math.round(y))
	u.plate.Size = UDim2.fromOffset(w, h)
	u.strip.Position = UDim2.fromOffset(6, 8)
	u.strip.Size = UDim2.new(0, 3, 1, -16)
	u.title.Text, u.sub.Text = s.title, s.sub
	u.title.TextSize, u.sub.TextSize = m.title, m.sub
	local titleH = math.ceil(m.title * 1.2)
	u.title.Position = UDim2.fromOffset(padX + 4, padY)
	u.title.Size = UDim2.fromOffset(text.X, titleH)
	u.sub.Position = UDim2.fromOffset(padX + 4, padY + titleH)
	u.sub.Size = UDim2.fromOffset(text.X, math.max(text.Y - titleH, m.sub))
	fadePlate(u)
end

local function step(dt: number)
	local s = spec
	local u = ui
	if not u then
		u = build()
		ui = u
		if not u then
			return
		end
	end
	local target = if s then s.target() else nil
	local want = s ~= nil and onScreen(target)
	alpha += ((if want then 1 else 0) - alpha) * (1 - math.exp(-FADE * dt))
	-- (it really arrives)
	if want and alpha > 0.99 then
		alpha = 1
	end
	if not want and alpha < 0.02 then
		alpha = 0
		rect = nil
		u.gui.Enabled = false
		return
	end
	u.gui.Enabled = true
	-- fading out never blocks a tap
	for _, d in u.dark do
		d.Active = want
		d.Interactable = want
	end
	local size = u.gui.AbsoluteSize
	if want and target and s then
		local m = SIZES[UiLayout.family()] or SIZES.Desktop
		local p = target.AbsolutePosition - u.gui.AbsolutePosition
		local a = target.AbsoluteSize
		local goal = {
			math.max(p.X - m.pad, 2),
			math.max(p.Y - m.pad, 2),
			math.min(p.X + a.X + m.pad, size.X - 2),
			math.min(p.Y + a.Y + m.pad, size.Y - 2),
		}
		local now = rect
		if not now then
			now = { -20, -20, size.X + 20, size.Y + 20 } -- in from the whole screen
		end
		local k = if UiMotion.reduced() then 1 else 1 - math.exp(-FOLLOW * dt)
		local live = now :: { number }
		for i = 1, 4 do
			live[i] += (goal[i] - live[i]) * k
			if math.abs(goal[i] - live[i]) < 0.4 then
				live[i] = goal[i]
			end
		end
		rect = live
		draw(u, s, live, size)
	elseif rect then
		-- fading out in place
		local see = 1 - (1 - DARK) * alpha
		for _, d in u.dark do
			d.BackgroundTransparency = see
		end
		u.stroke.Transparency = 1 - alpha
		fadePlate(u)
	end
end

local running = false
function Spotlight.set(to: Spec?)
	spec = to
	if to and not running then
		running = true
		RunService.RenderStepped:Connect(step)
	end
end

function Spotlight.current(): string?
	local s = spec
	return if s then s.key else nil
end

return Spotlight
