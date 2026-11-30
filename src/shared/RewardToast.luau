--!strict
-- The one notification tray (client; vault/02 Art/UI Notification Tray.md, owner 2026-11-29): thin rows under the top bar
-- that stack (newest at the bottom), each with what it is and where it came from. Rewards (Controllers/
-- RewardToastController, TaskPanel) and short messages (LobbyHud.toast) share it, so nothing is ever said twice.
--  * `push` a reward row: two gains of the same thing from the same place add up in one row.
--  * `message` a plain line: "error" red, "success" green, else cyan. The same line again only holds longer.
--  * Paused in a fight (rewards wait, messages are dropped).

local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local UiLayout = require(script.Parent:WaitForChild("UiLayout") :: ModuleScript)
local UiMotion = require(script.Parent:WaitForChild("UiMotion") :: ModuleScript)
local UiSfx = require(script.Parent:WaitForChild("UiSfx") :: ModuleScript)
local UiStyle =
	require(script.Parent:WaitForChild("Config"):WaitForChild("UiStyle") :: ModuleScript)

export type Entry = {
	text: string, -- "Prowler unlocked"; with `amount`, the words after "+50 "
	amount: number?, -- adds up when the same `key` is still showing
	from: string?, -- where it came from ("Season Pass")
	icon: string?,
	accent: Color3?,
	sound: string?,
	key: string?,
	message: boolean?, -- a plain line, not a reward
}

type Size = { height: number, text: number, small: number, gap: number, top: number, rows: number }

type Metrics = {
	height: number,
	text: number,
	small: number,
	gap: number,
	top: number, -- px from the top of the screen
	rows: number,
	maxWidth: number,
}

type Row = {
	entry: Entry,
	group: CanvasGroup,
	name: TextLabel,
	from: TextLabel,
	pop: UIScale,
	dies: number, -- os.clock
	y: number,
}

local RewardToast = {}

local SIZES: { [string]: Size } = {
	Phone = { height = 25, text = 12, small = 11, gap = 4, top = 8, rows = 3 },
	Tablet = { height = 32, text = 15, small = 13, gap = 5, top = 12, rows = 4 },
	Desktop = { height = 34, text = 16, small = 13, gap = 5, top = 14, rows = 4 },
	Console = { height = 42, text = 19, small = 16, gap = 7, top = 16, rows = 4 },
}
local HOLD = 3.4
local IN_TIME = 0.24
local OUT_TIME = 0.16
local MOVE_TIME = 0.22
local STAGGER = 0.14 -- between rows arriving together
local MAX_WAITING = 12
local PLATE = Color3.fromHex("10141B")
local KIND: { [string]: Color3 } = {
	error = UiStyle.COLOR.enemy,
	success = UiStyle.COLOR.success,
	info = UiStyle.COLOR.ally,
}

local waiting: { Entry } = {}
local rows: { Row } = {}
local paused = false
local running = false
local gui: ScreenGui? = nil
local lastSound = 0

local function commas(n: number): string
	local s = tostring(math.max(0, math.floor(n)))
	while true do
		local out, k = string.gsub(s, "^(%d+)(%d%d%d)", "%1,%2")
		s = out
		if k == 0 then
			return s
		end
	end
end

local function words(e: Entry): string
	return if e.amount then `+{commas(e.amount)} {e.text}` else e.text
end

local function ensureGui(): ScreenGui?
	local g = gui
	if g and g.Parent then
		return g
	end
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return nil
	end
	local made = Instance.new("ScreenGui")
	made.Name = "RewardToastGui"
	made.DisplayOrder = 36 -- over menus (30) and their popups, under MATCH FOUND (40)
	made.IgnoreGuiInset = true
	made.ResetOnSpawn = false
	made:SetAttribute("KeepWithLocker", true) -- the Locker turns every other screen off each frame
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	made.Parent = playerGui
	gui = made
	return made
end

-- The bottom of the "searching for players" bar while it shows (screen px, 0 when it doesn't): rows go under it.
local function searchBarFoot(): number
	local player = Players.LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	local screen = playerGui and playerGui:FindFirstChild("LobbySearch")
	local top = screen and screen:FindFirstChild("Top")
	local bar = top and top:FindFirstChild("Bar")
	if
		screen
		and screen:IsA("ScreenGui")
		and screen.Enabled
		and bar
		and bar:IsA("GuiObject")
		and bar.Visible
	then
		return bar.AbsolutePosition.Y + bar.AbsoluteSize.Y + GuiService:GetGuiInset().Y
	end
	return 0
end

local function metrics(): Metrics
	local s = SIZES[UiLayout.family()] or SIZES.Desktop
	local camera = Workspace.CurrentCamera
	local width = if camera then camera.ViewportSize.X else 1920
	return {
		height = s.height,
		text = s.text,
		small = s.small,
		gap = s.gap,
		top = math.max(
			GuiService.TopbarInset.Max.Y,
			GuiService:GetGuiInset().Y,
			searchBarFoot(),
			36
		) + s.top,
		rows = s.rows,
		maxWidth = math.min(440, math.floor(width * 0.45)),
	}
end

local function measure(text: string, font: Font, size: number): number
	local params = Instance.new("GetTextBoundsParams")
	params.Text = text
	params.Font = font
	params.Size = size
	params.Width = 2000
	local ok, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
	return if ok then math.ceil(bounds.X) + 2 else math.ceil(#text * size * 0.62)
end

local function label(
	parent: Instance,
	name: string,
	font: Font,
	size: number,
	color: Color3
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.FontFace = font
	l.TextSize = size
	l.TextColor3 = color
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Parent = parent
	return l
end

-- Sizes a row to its words: the name whole when it fits, the source cut with an ellipsis.
local function fit(row: Row, m: Metrics)
	local e = row.entry
	local pad = math.floor(m.height * 0.36)
	local x = pad + 3 + math.floor(pad * 0.7)
	local iconSize = m.height - 10
	local icon = row.group:FindFirstChild("Icon")
	if icon and icon:IsA("ImageLabel") then
		icon.Size = UDim2.fromOffset(iconSize, iconSize)
		icon.Position = UDim2.new(0, x, 0.5, 0)
		x += iconSize + math.floor(pad * 0.6)
	end
	local room = m.maxWidth - x - pad
	local name = math.min(measure(words(e), row.name.FontFace, row.name.TextSize), room)
	row.name.Text = words(e)
	row.name.Position = UDim2.fromOffset(x, 0)
	row.name.Size = UDim2.new(0, name, 1, 0)
	x += name
	row.from.Visible = false
	local from = e.from
	local left = room - name - pad
	if from and from ~= "" and left >= m.small * 3 then
		local width = math.min(measure(from, UiStyle.FONT.label, m.small), left)
		x += pad
		row.from.Visible = true
		row.from.Text = from
		row.from.Position = UDim2.fromOffset(x, 0)
		row.from.Size = UDim2.new(0, width, 1, 0)
		x += width
	end
	row.group.Size = UDim2.fromOffset(x + pad, m.height)
end

local function build(e: Entry, m: Metrics, parent: Instance): Row
	local accent = e.accent or UiStyle.COLOR.primary
	local group = Instance.new("CanvasGroup")
	group.Name = "Row"
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.BackgroundColor3 = PLATE
	group.BackgroundTransparency = 0.1
	group.BorderSizePixel = 0
	group.GroupTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = group
	local pop = Instance.new("UIScale")
	pop.Name = "Pop"
	pop.Parent = group
	local strip = Instance.new("Frame")
	strip.Name = "Strip"
	strip.AnchorPoint = Vector2.new(0, 0.5)
	strip.Position = UDim2.new(0, math.floor(m.height * 0.3), 0.5, 0)
	strip.Size = UDim2.new(0, 3, 0.5, 0)
	strip.BackgroundColor3 = accent
	strip.BorderSizePixel = 0
	strip.Parent = group
	if e.icon and e.icon ~= "" then
		local icon = Instance.new("ImageLabel")
		icon.Name = "Icon"
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.BackgroundTransparency = 1
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Image = e.icon
		icon.Parent = group
	end
	local row: Row = {
		entry = e,
		group = group,
		name = label(group, "Title", UiStyle.FONT.display, m.text, UiStyle.COLOR.text),
		from = label(group, "From", UiStyle.FONT.label, m.small, UiStyle.COLOR.textMuted),
		pop = pop,
		dies = os.clock() + HOLD,
		y = 0,
	}
	if e.message then -- a sentence: lighter and a size down
		row.name.FontFace = UiStyle.FONT.label
		row.name.TextSize = m.small + 1
	end
	if e.amount then
		row.name.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.15)
	end
	fit(row, m)
	group.Parent = parent
	return row
end

local function slotY(index: number, m: Metrics): number
	return m.top + (index - 1) * (m.height + m.gap) + m.height / 2
end

local function settle(m: Metrics)
	for i, row in rows do
		local y = slotY(i, m)
		if row.y ~= y then
			row.y = y
			UiMotion.tween(row.group, MOVE_TIME, { Position = UDim2.new(0.5, 0, 0, y) })
		end
	end
end

local function drop(row: Row)
	local i = table.find(rows, row)
	if i then
		table.remove(rows, i)
	end
	local out = UiMotion.out(row.group, {
		Position = UDim2.new(0.5, 0, 0, row.y - 10),
		GroupTransparency = 1,
	}, OUT_TIME)
	out.Completed:Once(function()
		row.group:Destroy()
	end)
end

local function sound(e: Entry)
	if not e.sound or os.clock() - lastSound < 0.3 then
		return
	end
	lastSound = os.clock()
	UiSfx.play(e.sound)
end

-- The same thing still on screen: add to it and hold it longer.
local function merge(e: Entry, m: Metrics): boolean
	if not e.key then
		return false
	end
	for _, row in rows do
		if row.entry.key == e.key then
			local had, more = row.entry.amount, e.amount
			if had and more then
				row.entry.amount = had + more
			elseif not e.message then
				return false
			end
			row.dies = os.clock() + HOLD
			fit(row, m)
			UiMotion.popIn(row.pop, 0, 0.94)
			sound(e)
			return true
		end
	end
	return false
end

local function loop()
	local nextAt = 0
	while #waiting > 0 or #rows > 0 do
		local now = os.clock()
		if paused then
			for i = #rows, 1, -1 do
				drop(rows[i])
			end
			if #waiting == 0 then
				break
			end
			task.wait(0.2)
			continue
		end
		local m = metrics()
		for i = #rows, 1, -1 do
			if now >= rows[i].dies then
				drop(rows[i])
			end
		end
		local parent = ensureGui()
		local e = waiting[1]
		if e and parent and now >= nextAt then
			if #rows >= m.rows and not (e.key and merge(e, m)) then
				-- full: the oldest row makes room soon, not after its whole hold
				rows[1].dies = math.min(rows[1].dies, now + 0.9)
			elseif #rows >= m.rows then
				table.remove(waiting, 1)
			else
				table.remove(waiting, 1)
				if not merge(e, m) then
					local row = build(e, m, parent)
					table.insert(rows, row)
					row.y = slotY(#rows, m)
					row.group.Position = UDim2.new(0.5, 0, 0, row.y - 12)
					UiMotion.tween(row.group, IN_TIME, {
						Position = UDim2.new(0.5, 0, 0, row.y),
						GroupTransparency = 0,
					})
					sound(e)
				end
				nextAt = now + STAGGER
			end
		end
		settle(m)
		task.wait(0.05)
	end
	running = false
end

local function run()
	if not running then
		running = true
		task.spawn(loop)
	end
end

function RewardToast.setPaused(value: boolean)
	paused = value == true
	if #waiting > 0 or #rows > 0 then
		run()
	end
end

function RewardToast.push(entry: Entry)
	local e = table.clone(entry)
	-- one waiting already from the same place: one row
	for _, w in waiting do
		local had, more = w.amount, e.amount
		if e.key and w.key == e.key and had and more then
			w.amount = had + more
			return
		end
	end
	if #waiting >= MAX_WAITING then
		table.remove(waiting, 1)
	end
	table.insert(waiting, e)
	local icon = e.icon
	if icon and icon ~= "" then
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, { icon })
		end)
	end
	run()
end

-- A short plain line (LobbyHud.toast). kind: "error" | "success" | "info".
function RewardToast.message(text: string, kind: string?)
	if paused or text == "" then
		return
	end
	local entry: Entry = {
		text = text,
		accent = KIND[kind or "info"] or KIND.info,
		key = "message\0" .. text,
		message = true,
	}
	for _, w in waiting do
		if w.key == entry.key then
			return
		end
	end
	table.insert(waiting, 1, entry) -- it answers what they just did: before any reward still waiting
	run()
end

return RewardToast
