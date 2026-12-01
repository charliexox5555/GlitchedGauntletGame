--!strict
-- The lobby main HUD, v6 (vault/02 Art/UI Lobby HUD.md): the player list
-- with level and win streak (top right), the bottom bar (Locker, Shop, Pass,
-- Range, Settings) with PLAY and your party slots, toasts and party invites.
-- The layout is built in Studio, one ScreenGui per part like the match
-- (StarterGui.LobbyTasks, LobbyPlayerList, LobbyBar, LobbyToast,
-- templates UiTemplates.Lobby.PlayerRow / PartySlot / PartyInviteRow, backup
-- tools/studio/BuildLobbyHud.luau); this fills and animates it on every
-- device (LobbyHud binds it). Sizing per device: Shared/UiLayout owns each
-- group's "Fit" UIScale.
--
-- Tab shows / hides the player list (like Roblox's). The party row shows you
-- and the friends in your Roblox party who are here (server attributes
-- PartyKey / PartyLeader from Matchmaking/Parties); the + opens a card to
-- invite players here (Services/PartyService: in-game invites, since Roblox
-- has no API to invite into a Roblox party) or friends to the game, or leave.
-- Hovering someone's row in the player list shows INVITE too; an invite you
-- get pops up with ACCEPT / DECLINE. Motion: things pop
-- from their centre with a short overshoot and settle (coil, snap, settle).
--
-- Data that doesn't exist yet stays hidden or a placeholder: level and XP (no
-- progression yet: the `Level` / `XpShare` / `WinStreak` player attributes are
-- read if they appear), badges (`setBadge`) and the callout (`callout`). The
-- task Path panel in LobbyTasks is Controllers/TaskPanel's.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UiRoot = require(ReplicatedStorage.Shared.UiRoot)
local Release = require(game:GetService("ReplicatedStorage").Shared.Config.Release)
local SettingsApply = require(game:GetService("ReplicatedStorage").Shared.SettingsApply)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local InputGlyphs = require(ReplicatedStorage.Shared.InputGlyphs)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Lobby.Config)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local SeasonCatalog = require(ReplicatedStorage.Lobby.SeasonCatalog)
local OnbHighlight = require(script.Parent.OnbHighlight)
local Pivot = require(script.Parent.Pivot)
local Plates = require(script.Parent.Plates)
local QueueState = require(script.Parent.QueueState)
local Router = require(script.Parent.Router)
local UiMotion = require(game:GetService("ReplicatedStorage").Shared.UiMotion) -- the one motion module
local RewardToast = require(game:GetService("ReplicatedStorage").Shared.RewardToast)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local KM = UiMotion.M

local LobbyHudView = {}

local player = Players.LocalPlayer

local NAVY, NAVY_HI = Color3.fromHex("27272A"), Color3.fromHex("39393C")
local ALLY, GOLD = Color3.fromHex("3FE0F2"), Color3.fromHex("FFC83D")
local WHITE, INK = Color3.new(1, 1, 1), Color3.fromHex("1A1A1D")
local MAX_ROWS = 8
local ICON_SIZE, ICON_HOVER, LIFT = 74, 84, 10
local TAG_UP = 104 -- the name tag's height while its item is hovered (it grows up behind the icon)
local LIST_AWAY = 440 -- least px the player list slides right when hidden with Tab
local QUINT = Enum.EasingStyle.Quint
local IN, OUT = Enum.EasingDirection.In, Enum.EasingDirection.Out

-- Bar buttons → the Router's menus, and what each opens with (setItemArg).
local itemArgs: { [string]: any } = {}
local MENUS: { [string]: string } = {
	Locker = "Locker",
	Shop = "Shop",
	Backpack = "Backpack", -- replaced the Battle Pass for the first release (owner 2026-11-20)
	-- the Battle Pass took the Range's place on the bar (owner 2026-11-28: the Range is reached through its
	-- hologram gate; the pass needed a way in that isn't the Shop's card)
	BattlePass = "BattlePass",
	Settings = "Settings",
	-- stands in for Settings while a lost streak can be saved (Controllers/StreakSaveController)
	SaveStreak = "StreakSave",
}

type State = {
	gui: ScreenGui,
	topRight: Frame,
	bottom: Frame,
	list: Frame,
	count: TextLabel,
	more: TextLabel,
	rowTemplate: Frame,
	play: TextButton,
	playPop: UIScale,
	playBody: Frame,
	playTitle: TextLabel,
	playSub: TextLabel,
	items: { [string]: TextButton },
	callout: Frame,
	bottomHome: UDim2,
	bottomShown: boolean,
	topHomes: { [Frame]: UDim2 },
	topShown: boolean,
	listShown: boolean,
	topbar: Frame,
	party: Frame,
	slotTemplate: Frame,
	slots: { [Player]: GuiObject },
	invite: Frame,
	invitePop: UIScale,
	inviteFrom: Player?,
	inviteUntil: number,
	playHover: boolean,
	lastStatus: string,
}

local state: State? = nil

local tween = UiMotion.tween

-- Onboarding hooks (Controllers/OnboardingController; vault/05 Production/Handoff -
-- Onboarding and Bots.md): PLAY's own action while new (queue Beginner 2v2 instead
-- of the menu), PLAY's sub-line, and the bubble over PLAY.
local playAction: (() -> boolean)? = nil -- returns true when it handled the click
local hubButton: GuiButton? = nil -- "To Hub" (hosted servers only)
local playSubText: string? = nil
local bubbleWanted = false
local bubbleShown = false
local bubbleToken = 0

-- Motion is clean, not bouncy (owner, 2026-11-15: "cleaner, less glitchy"):
-- Quint out for anything arriving, Quint in for leaving, no Back overshoot,
-- and nothing snaps to a start value while a tween on it is still running.

-- The scale a pop rests at (1, or its hover size), so a press returns there.
local function rest(p: UIScale?, scale: number)
	if p then
		UiMotion.rest(p, scale)
	end
end

-- A press: a quick dip from wherever it is, then an ease back to its rest.
local function press(p: UIScale?, _low: number?)
	if p then
		UiMotion.press(p)
	end
end

-- Pops in from nothing after `delay`.
local function popIn(pop: UIScale, delay: number?, time: number?)
	pop.Scale = 0
	task.delay(delay or 0, function()
		tween(pop, time or 0.34, { Scale = 1 }, QUINT, OUT)
	end)
end

local function child<T>(parent: Instance, name: string): T
	return (parent:WaitForChild(name) :: any) :: T
end

local function headshot(userId: number): string
	return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
end

local function numberAttr(p: Player, name: string, default: number): number
	local v = StateValues.get(p, name)
	return if typeof(v) == "number" and v == v then v else default
end

-- A body with slant caps (CapL / CapR children): recolour them together.
local function setFill(body: GuiObject, color: Color3)
	body.BackgroundColor3 = color
	for _, c in body:GetChildren() do
		if c:IsA("ImageLabel") and (c.Name == "CapL" or c.Name == "CapR") then
			c.ImageColor3 = color
		end
	end
end

-- Party invites (Services/PartyService) -------------------------------------------
local function partyRequest(action: string, userId: number?)
	LobbyNet.event("PartyRequest"):FireServer(action, userId)
end

local sentAt: { [number]: number } = {} -- userId → when you invited them

-- Anyone here who isn't you or already in your party.
local function canInvite(p: Player): boolean
	if p == player then
		return false
	end
	local key = StateValues.get(player, "PartyKey")
	return not (typeof(key) == "string" and StateValues.get(p, "PartyKey") == key)
end

-- An INVITE button for `p`: reads SENT (navy) while that invite is open.
local function hookInvite(b: TextButton, p: Player)
	local label = b:FindFirstChild("Label")
	local function look()
		local at = sentAt[p.UserId]
		local sent = at ~= nil and os.clock() - at < Config.PARTY.inviteTtl
		setFill(b, if sent then NAVY_HI else GOLD)
		if label and label:IsA("TextLabel") then
			label.Text = if sent then "SENT" else "INVITE"
			label.TextColor3 = if sent then WHITE else INK
		end
	end
	look()
	b.Activated:Connect(function()
		local at = sentAt[p.UserId]
		if at and os.clock() - at < Config.PARTY.inviteTtl then
			return
		end
		sentAt[p.UserId] = os.clock()
		partyRequest("invite", p.UserId)
		look()
	end)
end

-- Player list (level and win streak) -------------------------------------------------
local function whereOf(p: Player): (string, Color3)
	local status = StateValues.get(p, "QueueStatus")
	local mode = StateValues.get(p, "QueueMode")
	if status == "searching" then
		return "QUEUED  ·  " .. string.upper(if typeof(mode) == "string" then mode else ""), GOLD
	elseif status == "found" or status == "teleporting" then
		return "JOINING A MATCH", GOLD
	end
	-- where they are in this server (owner 2026-11-26: it said IN LOBBY for everyone)
	local zone = PlayZone.get(p)
	if zone == "Match" then
		return "IN MATCH", WHITE
	elseif zone == "Range" then
		return "IN RANGE", WHITE
	end
	return "IN LOBBY", ALLY
end

local shownRows: { [number]: boolean } = {}
local listIntro = false -- the first fill cascades in

local function openRow(row: Frame, delay: number)
	local h = row.Size.Y.Offset
	row.ClipsDescendants = true
	row.Size = UDim2.fromOffset(row.Size.X.Offset, 0)
	task.delay(delay, function()
		local t = tween(row, 0.32, { Size = UDim2.fromOffset(row.Size.X.Offset, h) }, QUINT, OUT)
		t.Completed:Once(function()
			row.ClipsDescendants = false
		end)
	end)
end

local TITLE_GOLD = Color3.fromHex("FFC83D")

local function escapeRich(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local renderList: () -> ()
-- Many changes land in one frame (a joining player's state folder fires once per field, a matchmaking
-- wave moves many players): one rebuild at the end of the frame instead of one per change.
local listQueued = false
local function renderListSoon()
	if listQueued then
		return
	end
	listQueued = true
	task.defer(function()
		listQueued = false
		renderList()
	end)
end

function renderList()
	local s = state
	if not s then
		return
	end
	for _, c in s.list:GetChildren() do
		if c:IsA("Frame") and c.Name == "Row" then
			c:Destroy()
		end
	end
	local seen: { [number]: boolean } = {}
	local all = Players:GetPlayers()
	table.sort(all, function(a, b)
		if a == player then
			return true
		elseif b == player then
			return false
		end
		return a.DisplayName < b.DisplayName
	end)
	s.count.Text = string.format("%d HERE", #all)
	for i, p in all do
		if i > MAX_ROWS then
			break
		end
		local row = s.rowTemplate:Clone()
		row.Name = "Row"
		row.LayoutOrder = 10 + i
		local mine = p == player
		row.BackgroundColor3 = if mine then NAVY_HI else NAVY
		local shot = child(child(row, "Cell"), "Headshot") :: ImageLabel
		shot.Image = headshot(p.UserId)
		local name = child(row, "PlayerName") :: TextLabel
		name.Text = string.upper(p.DisplayName)
		name.TextColor3 = if mine then ALLY else WHITE
		local where, color = whereOf(p)
		local whereLabel = child(row, "Where") :: TextLabel
		whereLabel.TextColor3 = color
		-- an equipped title leads the line in gold (Shared/PlayerData.title)
		local title = PlayerData.title(p)
		whereLabel.RichText = title ~= nil
		whereLabel.Text = if title
			then string.format(
				'<font color="#%s">%s</font>  ·  %s',
				TITLE_GOLD:ToHex(),
				escapeRich(title),
				escapeRich(where)
			)
			else where
		local lv = child(child(row, "Level"), "Value") :: TextLabel
		lv.Text = tostring(numberAttr(p, "Level", 1))
		local streak = child(row, "Streak") :: Frame
		local value = numberAttr(p, "WinStreak", 0)
		local streakLabel = child(streak, "Value") :: TextLabel
		streakLabel.Text = tostring(value)
		-- no streak reads dimmer (the body and its slanted ends together)
		local dim = if value > 0 then 0 else 0.6
		streak.BackgroundTransparency = dim
		for _, c in streak:GetChildren() do
			if c:IsA("ImageLabel") then
				c.ImageTransparency = dim
			end
		end
		-- hovering someone you can invite shows INVITE over their tags
		local inviteB = row:FindFirstChild("Invite")
		if inviteB and inviteB:IsA("TextButton") then
			inviteB.Visible = false
			if canInvite(p) then
				hookInvite(inviteB, p)
				local ib = inviteB
				ib.MouseEnter:Connect(function()
					StateValues.set(ib, "Over", true)
				end)
				ib.MouseLeave:Connect(function()
					StateValues.set(ib, "Over", false)
				end)
				row.MouseEnter:Connect(function()
					inviteB.Visible = true
					tween(row, 0.12, { BackgroundColor3 = NAVY_HI })
				end)
				row.MouseLeave:Connect(function()
					inviteB.Visible = false
					tween(row, 0.18, { BackgroundColor3 = NAVY })
				end)
			end
		end
		-- a click or tap on the row (not on its INVITE) opens their profile,
		-- like RIVALS' player list (Controllers/ProfileController)
		row.InputBegan:Connect(function(input: InputObject)
			local t = input.UserInputType
			if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
				return
			end
			local b = row:FindFirstChild("Invite")
			if b and b:IsA("GuiObject") and b.Visible and StateValues.get(b, "Over") == true then
				return -- that's the INVITE button's click
			end
			Router.open("Profile", p)
		end)
		row.Parent = s.list
		Plates.deepen(row) -- the level tag: one-piece plate (owner, 2026-11-16)
		seen[p.UserId] = true
		if not shownRows[p.UserId] and listIntro then
			openRow(row, if next(shownRows) then 0 else (i - 1) * 0.05)
		end
	end
	shownRows = seen
	s.more.Visible = #all > MAX_ROWS
	s.more.Text = string.format("+%d MORE", #all - MAX_ROWS)
end

local watched: { [Player]: RBXScriptConnection } = {}
local zoneWatched: { [Player]: RBXScriptConnection } = {}
local function watch(p: Player)
	if watched[p] then
		return
	end
	-- the zone is an attribute (Shared/PlayZone), not a StateValue
	zoneWatched[p] = p:GetAttributeChangedSignal(PlayZone.ATTRIBUTE):Connect(renderListSoon)
	watched[p] = StateValues.anyChanged(p):Connect(function(name: string)
		if
			name == "QueueStatus"
			or name == "QueueMode"
			or name == "Level"
			or name == "WinStreak"
			or name == "Title"
		then
			renderListSoon()
		end
		if name == "PartyKey" or name == "PartyLeader" then
			LobbyHudView.renderParty()
			renderListSoon()
		end
	end)
end

-- Bottom bar ------------------------------------------------------------------------
-- Controller shortcuts on the lobby bar (owner 2026-11-26, like RIVALS: PLAY, the party + and every bar item
-- show a button and open on it). The actions are Config/Input's Lobby* entries, so they are Settings KEYBINDS rows
-- and InputGlyphs draws each chip from the player's own binding (no keyboard default: the chips stay hidden on a
-- keyboard unless a key is bound, and on touch).
local padTargets: { [string]: { button: GuiObject, run: () -> () } } = {}
local PAD_ACTIONS: { [string]: string } = {
	LobbyPlay = "Play",
	LobbyParty = "Party",
	LobbyLocker = "Locker",
	LobbyShop = "Shop",
	LobbyBackpack = "Backpack",
	LobbySettings = "Settings",
}
-- Where each chip sits on its button (offsets in the bar's design pixels).
local PAD_CHIP: { [string]: { pos: UDim2, size: number } } = {
	Play = { pos = UDim2.new(1, -46, 0.5, -4), size = 40 },
	Party = { pos = UDim2.new(1, 18, 0.5, 0), size = 30 },
	Item = { pos = UDim2.new(0.5, 40, 0, 52), size = 32 },
}
local KEY_FACE, KEY_INK = Color3.fromHex("E9EDF3"), Color3.fromHex("10141B")

local function padChip(target: GuiObject, action: string, place: { pos: UDim2, size: number })
	if target:FindFirstChild("PadKey") then
		return
	end
	local chip = Instance.new("Frame")
	chip.Name = "PadKey"
	chip.BackgroundTransparency = 1
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = place.pos
	chip.Size = UDim2.fromOffset(place.size, place.size)
	chip.ZIndex = 20
	chip:SetAttribute("KeyAction", action)
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.BackgroundColor3 = KEY_FACE
	face.Size = UDim2.fromScale(1, 1)
	face.ZIndex = 20
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = face
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxassetid://12187365977", Enum.FontWeight.Heavy)
	label.TextColor3 = KEY_INK
	label.TextScaled = true
	label.ZIndex = 21
	local pad = Instance.new("UIPadding")
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 5), UDim.new(0, 5)
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 4), UDim.new(0, 4)
	pad.Parent = label
	label.Parent = face
	face.Parent = chip
	chip.Parent = target
	InputGlyphs.apply(chip)
end

-- A controller's glyph is its own round icon: no keycap behind it.
local function paintPadChips()
	local pad = InputGlyphs.mode() == "Gamepad"
	for _, t in padTargets do
		local chip = t.button:FindFirstChild("PadKey")
		local face = chip and chip:FindFirstChild("Face")
		if face and face:IsA("Frame") then
			face.BackgroundTransparency = if pad then 1 else 0
		end
	end
end

local function bindPadShortcuts(s: State)
	for action, name in PAD_ACTIONS do
		local t = padTargets[name]
		if t then
			padChip(t.button, action, PAD_CHIP[name] or PAD_CHIP.Item)
		end
	end
	InputGlyphs.watch(s.bottom)
	paintPadChips()
	InputGlyphs.changed:Connect(paintPadChips)
	-- showing on screen: the button and every frame up to the bar (the party row hides while it's locked)
	local function shown(g: Instance?): boolean
		while g and g ~= s.gui do
			if g:IsA("GuiObject") and not g.Visible then
				return false
			end
			g = g.Parent
		end
		return true
	end
	local function fire(action: string)
		local t = padTargets[PAD_ACTIONS[action]]
		-- only on the bare lobby: no menu up (the D-pad moves through a menu), the button showing, nothing typed
		if
			not t
			or PlayZone.get(player) ~= "Lobby"
			or Router.current() ~= nil
			or not s.gui.Enabled
			or not shown(t.button)
			or UserInputService:GetFocusedTextBox() ~= nil
			or player:GetAttribute("CaseOpeningActive") == true
			or player:GetAttribute("DuelLoading") == true
		then
			return
		end
		t.run()
	end
	task.spawn(function()
		local ctx = player:WaitForChild("PlayContext", 60)
		if not ctx then
			return
		end
		local hooked: { [Instance]: boolean } = {}
		local function hook(a: Instance)
			if a:IsA("InputAction") and PAD_ACTIONS[a.Name] and not hooked[a] then
				hooked[a] = true
				a.Pressed:Connect(function()
					fire(a.Name)
				end)
			end
		end
		for _, a in ctx:GetChildren() do
			hook(a)
		end
		ctx.ChildAdded:Connect(hook)
	end)
end

local function hookItem(s: State, b: TextButton)
	-- the hover tick (owner 2026-11-20): bottom bar items are below the
	-- "big item" size UiSoundController ticks for on its own
	b:SetAttribute("UiHover", true)
	local icon = child(b, "Icon") :: ImageLabel
	local homeY = icon.Position.Y.Offset
	-- Hover (owner 2026-11-20: the old pop-up plate didn't line up with the
	-- name tag and felt chunky): the item's own name TAG grows up behind the
	-- icon, one plate the whole way, so plate and name can't misalign; the
	-- name stays at its foot, the » fades in at its top corner, one Quint ease
	-- each way. The old separate Plate stays hidden.
	local tag = b:FindFirstChild("Tag")
	local label = tag and tag:FindFirstChild("Label")
	local tagHome = if tag and tag:IsA("GuiObject") then tag.Size else UDim2.new()
	local chev: TextLabel? = nil
	local hoverToken = 0
	local chevAt = UDim2.new()
	if tag and tag:IsA("GuiObject") then
		local bottom = tag.Position.Y.Offset + tag.Size.Y.Offset
		tag.AnchorPoint = Vector2.new(0.5, 1)
		tag.Position = UDim2.new(0.5, 0, 0, bottom)
		if label and label:IsA("GuiObject") then
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.new(0.5, 0, 1, -tagHome.Y.Offset / 2)
		end
		icon.ZIndex = math.max(icon.ZIndex, tag.ZIndex + 1)
		local plate = b:FindFirstChild("Plate")
		if plate and plate:IsA("GuiObject") then
			plate.Visible = false
			local c = plate:FindFirstChild("Chevrons")
			if c and c:IsA("TextLabel") then
				-- on the button, not inside the tag: a tag's children draw under
				-- the icon (sibling ZIndex), so the » sat behind it. It goes
				-- to the grown tag's top-right corner, above the icon.
				chevAt = UDim2.new(0.5, (tagHome.X.Offset + 8) / 2 + 6, 0, bottom - TAG_UP) -- where the old plate had it
				c.Parent = b
				c.AnchorPoint = Vector2.new(1, 0)
				c.Position = chevAt
				c.ZIndex = icon.ZIndex + 2
				-- white, as on the old plate
				c.TextTransparency = 1
				c.TextStrokeTransparency = 1
				-- its outline (LobbyLook's TitleOutline) would stay drawn while
				-- the text is hidden: the » showed on every idle tag
				for _, st in c:GetChildren() do
					if st:IsA("UIStroke") then
						st:Destroy()
					end
				end
				c.Visible = false
				chev = c
			end
		end
	end
	local function hover(on: boolean)
		tween(icon, 0.28, {
			Size = UDim2.fromOffset(
				if on then ICON_HOVER else ICON_SIZE,
				if on then ICON_HOVER else ICON_SIZE
			),
			Position = UDim2.new(0.5, 0, 0, homeY - (if on then LIFT else 0)),
		}, QUINT, OUT)
		if tag and tag:IsA("GuiObject") then
			tween(tag, 0.28, {
				Size = if on then UDim2.fromOffset(tagHome.X.Offset + 8, TAG_UP) else tagHome,
			}, QUINT, OUT)
		end
		local c = chev
		if c then
			hoverToken += 1
			local my = hoverToken
			if on then
				c.Visible = true
				c.Position = chevAt - UDim2.fromOffset(10, 0)
			end
			local t = tween(c, if on then 0.3 else 0.15, {
				TextTransparency = if on then 0 else 1,
				Position = chevAt,
			}, QUINT, OUT)
			if not on then
				t.Completed:Once(function()
					if my == hoverToken then
						c.Visible = false
					end
				end)
			end
		end
	end
	local pop = icon:FindFirstChild("Pop")
	b.MouseEnter:Connect(function()
		hover(true)
		-- a lazy page (Shop) builds while the pointer is on its button, so its first open is quick
		local hovered = MENUS[b.Name]
		if hovered then
			Router.warm(hovered)
		end
	end)
	b.MouseLeave:Connect(function()
		hover(false)
	end)
	local function activate()
		local menu = MENUS[b.Name]
		if pop and pop:IsA("UIScale") then
			press(pop, 0.82)
		end
		if menu then
			Router.toggle(menu, itemArgs[b.Name])
		end
	end
	b.Activated:Connect(activate)
	padTargets[b.Name] = { button = b, run = activate }
	if b.Name == "BattlePass" and not SeasonCatalog.screenOn() then
		b.Visible = false -- the pass is closed (shared/Config/Release)
	end
	s.items[b.Name] = b
end

-- The bar fits the buttons that are showing (owner 2026-11-22: no gap where the Range
-- was, the bar as long as its icons). Items keep their order and spacing, centred on the
-- bar's middle (under PLAY); the bar and its shadow grow or shrink to match. Re-runs when
-- any item shows or hides (Range closed, SAVE WINSTREAK standing in for Settings).
local BAR_ORDER = { "Locker", "Shop", "Backpack", "BattlePass", "Settings", "SaveStreak" }
local BAR_STEP = 140 -- px between item centres
local BAR_PAD = 90 -- px from the bar's end to the first / last item centre
local SHADOW_PAD = 30 -- the shadow reaches this far past each end
local placeCallout: ((s: State, animate: boolean) -> ())? = nil
local function layoutBar(s: State)
	local bar = s.bottom:FindFirstChild("Bar")
	if not (bar and bar:IsA("GuiObject")) then
		return
	end
	local shown: { GuiObject } = {}
	for _, name in BAR_ORDER do
		local b = s.items[name] or s.bottom:FindFirstChild(name)
		if b and b:IsA("GuiObject") and b.Visible then
			table.insert(shown, b)
		end
	end
	local mid = bar.Position.X.Offset + bar.Size.X.Offset / 2
	local width = math.max(#shown - 1, 0) * BAR_STEP + BAR_PAD * 2
	local left = mid - width / 2
	bar.Size = UDim2.new(0, width, bar.Size.Y.Scale, bar.Size.Y.Offset)
	bar.Position = UDim2.new(0, left, bar.Position.Y.Scale, bar.Position.Y.Offset)
	local shadow = s.bottom:FindFirstChild("BarShadow")
	if shadow and shadow:IsA("GuiObject") then
		shadow.Size =
			UDim2.new(0, width + SHADOW_PAD * 2, shadow.Size.Y.Scale, shadow.Size.Y.Offset)
		shadow.Position =
			UDim2.new(0, left - SHADOW_PAD, shadow.Position.Y.Scale, shadow.Position.Y.Offset)
	end
	for i, b in shown do
		b.Position = UDim2.new(
			0,
			left + BAR_PAD + (i - 1) * BAR_STEP,
			b.Position.Y.Scale,
			b.Position.Y.Offset
		)
	end
	if placeCallout then
		placeCallout(s, false)
	end
end

-- A hover lift for party circles (their ring's "Pop").
local function hoverLift(slot: GuiObject, pop: UIScale?)
	if not pop then
		return
	end
	slot.MouseEnter:Connect(function()
		rest(pop, KM.hover)
	end)
	slot.MouseLeave:Connect(function()
		rest(pop, 1)
	end)
end

-- Party ----------------------------------------------------------------------------
local function partyMates(): { Player }
	local key = StateValues.get(player, "PartyKey")
	local list: { Player } = {}
	if typeof(key) ~= "string" then
		return list
	end
	for _, p in Players:GetPlayers() do
		if p ~= player and StateValues.get(p, "PartyKey") == key then
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		if
			(StateValues.get(a, "PartyLeader") == true)
			~= (StateValues.get(b, "PartyLeader") == true)
		then
			return StateValues.get(a, "PartyLeader") == true
		end
		return a.DisplayName < b.DisplayName
	end)
	return list
end

local function setLead(slot: GuiObject, on: boolean)
	local ring = slot:FindFirstChild("Ring")
	local lead = ring and ring:FindFirstChild("Lead")
	if lead and lead:IsA("GuiObject") then
		lead.Visible = on
	end
end

local function slotPop(slot: GuiObject): UIScale?
	local ring = slot:FindFirstChild("Ring")
	local pop = ring and ring:FindFirstChild("Pop")
	return if pop and pop:IsA("UIScale") then pop else nil
end

-- You first, then your Roblox party (leader first); friends pop in and out.
function LobbyHudView.renderParty()
	local s = state
	if not s then
		return
	end
	local mates = partyMates()
	local you = child(s.party, "You") :: GuiObject
	setLead(you, StateValues.get(player, "PartyLeader") == true)
	local keep: { [Player]: boolean } = {}
	for i, m in mates do
		keep[m] = true
		local slot = s.slots[m]
		if not slot then
			local made = s.slotTemplate:Clone()
			made.Name = "Mate"
			local shot = child(child(child(made, "Ring"), "Disc"), "Headshot") :: ImageLabel
			shot.Image = headshot(m.UserId)
			made.Parent = s.party
			Plates.deepen(made)
			s.slots[m] = made
			slot = made
			local pop = slotPop(made)
			if pop then
				popIn(pop, 0.05 * (i - 1))
			end
			hoverLift(made, pop)
		end
		local sl = slot :: GuiObject
		sl.LayoutOrder = 1 + i
		setLead(sl, StateValues.get(m, "PartyLeader") == true)
	end
	for m, slot in s.slots do
		if not keep[m] then
			s.slots[m] = nil
			local pop = slotPop(slot)
			if pop then
				local t = tween(pop, 0.16, { Scale = 0 }, QUINT, IN)
				t.Completed:Once(function()
					slot:Destroy()
				end)
			else
				slot:Destroy()
			end
		end
	end
end

-- Invites you get ------------------------------------------------------------------
local function hideInvite(s: State)
	s.inviteFrom = nil
	local t = tween(s.invitePop, 0.16, { Scale = 0.7 }, QUINT, IN)
	t.Completed:Once(function()
		if not s.inviteFrom then
			s.invite.Visible = false
		end
	end)
end

local function showInvite(s: State, from: Player, ttl: number)
	s.inviteFrom = from
	s.inviteUntil = os.clock() + ttl
	local shot = child(child(child(s.invite, "Cell"), "Disc"), "Headshot") :: ImageLabel
	shot.Image = headshot(from.UserId)
	local name = child(s.invite, "PlayerName") :: TextLabel
	name.Text = string.upper(from.DisplayName)
	local timer = child(s.invite, "Timer") :: TextLabel
	s.invite.Visible = true
	s.invitePop.Scale = 0.88
	tween(s.invitePop, 0.42, { Scale = 1 }, QUINT, OUT)
	task.spawn(function()
		while s.inviteFrom == from do
			local left = s.inviteUntil - os.clock()
			if left <= 0 or from.Parent ~= Players then
				hideInvite(s)
				break
			end
			timer.Text = tostring(math.ceil(left))
			task.wait(0.2)
		end
	end)
end

local function onPartyEvent(payload: unknown)
	local s = state
	if not s or typeof(payload) ~= "table" then
		return
	end
	local data = payload :: { [string]: unknown }
	if data.kind == "invite" and typeof(data.from) == "number" then
		local from = Players:GetPlayerByUserId(data.from :: number)
		local ttl = if typeof(data.expiresIn) == "number"
			then data.expiresIn :: number
			else Config.PARTY.inviteTtl
		if from then
			showInvite(s, from, math.clamp(ttl, 1, 60))
		end
	elseif data.kind == "info" and typeof(data.text) == "string" then
		LobbyHudView.toast(data.text :: string, "info")
	end
end

-- API -------------------------------------------------------------------------------

-- The Studio-built ScreenGuis (one per part), or nil if they aren't there.
local PARTS = { "LobbyTasks", "LobbyPlayerList", "LobbyBar", "LobbyToast", "LobbyTopbar" }
function LobbyHudView.guis(playerGui: Instance, wait: number): { [string]: ScreenGui }?
	local found: { [string]: ScreenGui } = {}
	for _, name in PARTS do
		local g = playerGui:WaitForChild(name, wait)
		if not g or not g:IsA("ScreenGui") then
			return nil
		end
		found[name] = g
	end
	return found
end

local LIST_GAP = 8 -- px between the top buttons and the player list
-- Binds the lobby HUD's ScreenGuis (from `guis`).
function LobbyHudView.bind(guis: { [string]: ScreenGui }): boolean
	local gui = guis.LobbyBar
	local topRight = child(guis.LobbyPlayerList, "TopRight") :: Frame
	local bottom = child(gui, "Bottom") :: Frame
	local toast = child(guis.LobbyToast, "Toast") :: Frame
	local list = child(topRight, "PlayerList") :: Frame
	local head = child(list, "Head") :: Frame
	local play = child(bottom, "Play") :: TextButton
	local face = child(play, "Face") :: Frame
	local plate = toast:FindFirstChild("Plate")
	if plate and plate:IsA("GuiObject") then
		plate.Visible = false -- the old message plate: messages are in the tray now (Shared/RewardToast)
	end
	local s: State = {
		gui = gui,
		topRight = topRight,
		bottom = bottom,
		list = list,
		count = child(head, "Count"),
		more = child(list, "More"),
		rowTemplate = UiRoot.templates():WaitForChild("Lobby"):WaitForChild("PlayerRow") :: Frame,
		play = play,
		playPop = child(face, "Pop"),
		playBody = child(face, "Body"),
		playTitle = child(face, "Title"),
		playSub = child(face, "Sub"),
		items = {},
		callout = child(bottom, "Callout"),
		bottomHome = bottom.Position,
		bottomShown = true,
		topHomes = {
			[topRight] = topRight.Position,
			[child(guis.LobbyTopbar, "Bar") :: Frame] = (child(guis.LobbyTopbar, "Bar") :: Frame).Position,
		},
		topbar = child(guis.LobbyTopbar, "Bar"),
		topShown = true,
		listShown = true,
		party = child(bottom, "Party"),
		slotTemplate = UiRoot.templates():WaitForChild("Lobby"):WaitForChild("PartySlot") :: Frame,
		slots = {},
		invite = child(toast, "Invite"),
		invitePop = child(child(toast, "Invite"), "Pop"),
		inviteFrom = nil,
		inviteUntil = 0,
		playHover = false,
		lastStatus = "idle",
	}
	state = s
	Pivot.centre(s.invite) -- the invite popup pops from its centre
	for name in MENUS do
		hookItem(s, child(bottom, name))
	end
	layoutBar(s)
	for _, b in s.items do
		b:GetPropertyChangedSignal("Visible"):Connect(function()
			layoutBar(s)
		end)
	end
	play.MouseEnter:Connect(function()
		s.playHover = true
		rest(s.playPop, KM.hoverCard)
	end)
	play.MouseLeave:Connect(function()
		s.playHover = false
		rest(s.playPop, 1)
	end)
	-- PLAY breathes now and then while idle, so the eye finds it
	task.spawn(function()
		while state == s do
			task.wait(3.2)
			local idle = QueueState.status() == "idle" and s.bottomShown
			if idle and not s.playHover and s.playPop.Scale == 1 then
				local t = tween(s.playPop, 0.3, { Scale = 1.035 }, Enum.EasingStyle.Sine, OUT)
				t.Completed:Wait()
				if not s.playHover then
					tween(
						s.playPop,
						0.55,
						{ Scale = 1 },
						Enum.EasingStyle.Sine,
						Enum.EasingDirection.InOut
					)
				end
			end
		end
	end)
	-- "To Hub" (Studio-built Bottom.ToHub, tools/studio/BuildToHubButton.luau): only in a hosted server (a queued
	-- match's reserved server, where you stay in its lobby after the match); sends you to a public server.
	local hub = bottom:FindFirstChild("ToHub")
	if hub and hub:IsA("GuiButton") then
		hubButton = hub
		hub.Visible = false
		local hubPop = hub:FindFirstChildWhichIsA("UIScale", true) :: UIScale?
		hub.MouseEnter:Connect(function()
			rest(hubPop, KM.hover)
		end)
		hub.MouseLeave:Connect(function()
			rest(hubPop, 1)
		end)
		hub.Activated:Connect(function()
			press(hubPop, 0.92)
			if QueueState.status() == "idle" then
				LobbyNet.event("HubRequest"):FireServer()
				LobbyHudView.toast("Heading to the hub...", "info")
			end
		end)
	end
	local function playNow()
		press(s.playPop, 0.92)
		if QueueState.status() == "idle" then
			local act = playAction
			if act and act() then
				return
			end
			Router.toggle("Queue")
		end
	end
	play.Activated:Connect(playNow)
	padTargets.Play = { button = play, run = playNow }
	local party = s.party
	local inviteSlot = child(party, "Invite") :: TextButton
	local invitePop = slotPop(inviteSlot)
	inviteSlot.MouseEnter:Connect(function()
		if invitePop then
			rest(invitePop, KM.hover)
		end
	end)
	inviteSlot.MouseLeave:Connect(function()
		if invitePop then
			rest(invitePop, 1)
		end
	end)
	local function openParty()
		if invitePop then
			press(invitePop, 0.85)
		end
		Router.toggle("Party")
	end
	inviteSlot.Activated:Connect(openParty)
	padTargets.Party = { button = inviteSlot, run = openParty }
	local youSlot = child(party, "You") :: GuiObject
	hoverLift(youSlot, slotPop(youSlot))
	local you = child(child(child(youSlot, "Ring"), "Disc"), "Headshot") :: ImageLabel
	you.Image = headshot(player.UserId)
	-- invites you get
	local inviteBox = s.invite;
	(child(inviteBox, "Accept") :: TextButton).Activated:Connect(function()
		local from = s.inviteFrom
		if from then
			partyRequest("accept", from.UserId)
			hideInvite(s)
		end
	end);
	(child(inviteBox, "Decline") :: TextButton).Activated:Connect(function()
		local from = s.inviteFrom
		if from then
			partyRequest("decline", from.UserId)
			hideInvite(s)
		end
	end)
	LobbyNet.event("PartyEvent").OnClientEvent:Connect(onPartyEvent)
	-- Tab shows / hides the player list, like Roblox's own
	-- The list starts under the round buttons: they keep their size while it scales, and on a short window (a laptop)
	-- the buttons sat on its header.
	local listHome = s.list.Position
	local function placeList()
		if not s.topShown or s.list.Size.X.Offset <= 0 then
			return
		end
		local scale = s.list.AbsoluteSize.X / s.list.Size.X.Offset
		if scale <= 0 then
			return
		end
		local under = s.topbar.AbsolutePosition.Y + s.topbar.AbsoluteSize.Y + LIST_GAP
		local need = (under - s.topRight.AbsolutePosition.Y) / scale
		s.list.Position = UDim2.new(
			listHome.X,
			UDim.new(listHome.Y.Scale, math.max(listHome.Y.Offset, math.ceil(need)))
		)
	end
	local placing = false
	local function queuePlace()
		if not placing then
			placing = true
			task.delay(0.5, function() -- after a resize or the bars' slide has settled
				placing = false
				placeList()
			end)
		end
	end
	s.callout:GetAttributeChangedSignal("Covered"):Connect(function()
		if placeCallout then
			placeCallout(s, false)
		end
	end)
	queuePlace()
	guis.LobbyPlayerList:GetPropertyChangedSignal("AbsoluteSize"):Connect(queuePlace)
	s.topbar:GetPropertyChangedSignal("AbsolutePosition"):Connect(queuePlace)

	-- Tab, or the topbar's leaderboard button, shows / hides the list
	local boardButton = child(s.topbar, "Leaderboard") :: TextButton
	local boardIcon = child(child(boardButton, "Face"), "Icon") :: Frame
	local function boardLook()
		for _, bar in boardIcon:GetChildren() do
			if bar:IsA("Frame") then
				tween(bar, 0.15, { BackgroundTransparency = if s.listShown then 0 else 0.55 })
			end
		end
	end
	local function toggleList()
		s.listShown = not s.listShown
		LobbyHudView.placeCorners(true)
		boardLook()
		if s.listShown then
			-- coming back: the rows cascade in again, like the HUD's entrance
			-- (owner 2026-11-20: "bring the leaderboard animation back")
			listIntro = true
			table.clear(shownRows)
			renderList()
		end
	end
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		-- Settings OPEN SCOREBOARD (default Tab)
		if
			not processed
			and input.KeyCode.Value ~= 0
			and SettingsApply.keyIs("kScoreboard", input.KeyCode)
		then
			toggleList()
		end
	end)
	-- topbar buttons: Roblox-style dark circles that lighten on hover
	local function hookTopbar(b: TextButton, onClick: () -> ())
		local disc = child(b, "Face") :: Frame
		local pop = child(disc, "Pop") :: UIScale
		b.MouseEnter:Connect(function()
			tween(disc, 0.12, { BackgroundTransparency = 0.12 })
		end)
		b.MouseLeave:Connect(function()
			tween(disc, 0.18, { BackgroundTransparency = 0.3 })
		end)
		b.Activated:Connect(function()
			press(pop, 0.86)
			onClick()
		end)
	end
	hookTopbar(boardButton, toggleList)
	local gift = s.topbar:FindFirstChild("Rewards")
	if gift and gift:IsA("GuiObject") then
		gift.Visible = false
		gift.Selectable = false
	end
	hookTopbar(child(s.topbar, "Settings") :: TextButton, function()
		Router.toggle("Settings")
	end)
	boardLook()
	-- Roblox's player list steps aside for ours.
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.PlayerList, false)
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(function(p)
		watch(p)
		renderList()
	end)
	Players.PlayerRemoving:Connect(function(p)
		local c = watched[p]
		if c then
			c:Disconnect()
			watched[p] = nil
		end
		local z = zoneWatched[p]
		if z then
			z:Disconnect()
			zoneWatched[p] = nil
		end
		task.defer(renderList)
	end)
	-- the lobby's slanted plates (PLAY, the bottom bar, the toast, the you
	-- slot's leader tag) are one-piece plates like the menus'
	for _, g in guis do
		Plates.deepen(g)
	end
	renderList()
	LobbyHudView.renderParty()
	for _, g in guis do
		g.Enabled = true -- LobbyTasks: its panel shows itself (Controllers/TaskPanel)
	end
	bindPadShortcuts(s)
	return true
end

function LobbyHudView.active(): boolean
	return state ~= nil
end

-- Queue status or menu changed: PLAY's look, and the bottom group steps aside
-- while a menu or MATCH FOUND owns the screen.
function LobbyHudView.refresh()
	local s = state
	if not s then
		return
	end
	local status = QueueState.status()
	if status ~= s.lastStatus then
		local was = s.lastStatus
		s.lastStatus = status
		-- PLAY leaves while you're queued (the searching bar, Controllers/
		-- PlayMenuController, takes over) and comes back when you're idle
		-- PLAY's drop shadow (a sibling image) leaves and comes back with it
		local shadow = s.bottom:FindFirstChild("PlayShadow")
		local shade = if shadow and shadow:IsA("ImageLabel") then shadow else nil
		if shade then
			local home = StateValues.get(shade, "Home")
			if typeof(home) ~= "number" then
				home = shade.ImageTransparency
				StateValues.set(shade, "Home", home)
			end
			if status == "idle" then
				shade.Visible = true
				tween(shade, 0.36, { ImageTransparency = home }, QUINT, OUT)
			elseif was == "idle" then
				tween(shade, 0.2, { ImageTransparency = 1 }, QUINT, IN)
			end
		end
		if status == "idle" then
			s.play.Visible = true
			StateValues.set(s.playPop, "Rest", 1)
			s.playPop.Scale = 0
			tween(s.playPop, 0.36, { Scale = 1 }, QUINT, OUT)
		elseif was == "idle" then
			local t = tween(s.playPop, 0.2, { Scale = 0 }, QUINT, IN)
			t.Completed:Once(function(playback: Enum.PlaybackState)
				if playback == Enum.PlaybackState.Completed and QueueState.status() ~= "idle" then
					s.play.Visible = false
					if shade then
						shade.Visible = false
					end
				end
			end)
		end
	end
	setFill(s.playBody, GOLD)
	s.playTitle.Text = "PLAY"
	s.playTitle.TextSize = 44
	s.playTitle.TextColor3 = INK
	s.playSub.Text = if not QueueState.isLeader()
		then "YOUR LEADER STARTS"
		else playSubText or (if Release.ARENA_OPEN
			then "ARENA  ·  DUELS"
			else "1V1  ·  2V2  ·  3V3")
	s.playSub.TextColor3 = INK
	-- the bottom group slides away while a menu or MATCH FOUND is up
	local away = Router.current() ~= nil or status == "found" or status == "teleporting"
	if away == s.bottomShown then
		s.bottomShown = not away
		tween(s.bottom, if away then 0.26 else 0.46, {
			Position = if away then s.bottomHome + UDim2.fromOffset(0, 360) else s.bottomHome,
		}, QUINT, if away then IN else OUT)
	end
	LobbyHudView.placeCorners(false)
	LobbyHudView.placeBubble()
	local hb = hubButton
	if hb then
		hb.Visible = ServerRole.isHosted() and status == "idle"
	end
end

-- The corners step up out of the way while a menu is open (its title and
-- close button live up there); the player list also slides right while
-- hidden with Tab. `force` animates even when only the Tab state changed.
function LobbyHudView.placeCorners(force: boolean)
	local s = state
	if not s then
		return
	end
	-- MATCH FOUND (Controllers/MatchFoundController) clears the screen too
	local status = QueueState.status()
	local menuOpen = Router.current() ~= nil or status == "found" or status == "teleporting"
	if menuOpen ~= s.topShown and not force then
		return
	end
	s.topShown = not menuOpen
	for g, home in s.topHomes do
		local goal = home
		if menuOpen then
			goal += UDim2.fromOffset(0, -260)
		end
		local hiding = g == s.topRight and not s.listShown
		if hiding then
			-- far enough to clear the screen's right edge at any HUD scale
			-- (big monitors scale the list up past the old fixed 440 px)
			local shift = g.Position.X.Offset - home.X.Offset
			local atHome = s.list.AbsolutePosition.X - shift
			local away = s.gui.AbsoluteSize.X - atHome + 40
			goal += UDim2.fromOffset(math.max(LIST_AWAY, away), 0)
		end
		local leaving = menuOpen or hiding
		-- Tab slides the list away with a soft stop (an accelerating exit
		-- read as a snap); a menu opening still clears the corners quickly
		local tabOnly = hiding and not menuOpen
		tween(
			g,
			if tabOnly then 0.36 elseif leaving then 0.24 else 0.45,
			{ Position = goal },
			QUINT,
			if leaving and not tabOnly then IN else OUT
		)
	end
end

-- Entrance: the corners drop in, the player list rows cascade, the bottom
-- rises and the bar icons pop up one by one, then PLAY lands.
function LobbyHudView.intro()
	local s = state
	if not s then
		return
	end
	for i, g in { s.topbar, s.topRight } do
		local home = s.topHomes[g]
		g.Position = home + UDim2.fromOffset(0, -140)
		task.delay((i - 1) * 0.06, function()
			tween(g, 0.5, { Position = home }, QUINT, OUT)
		end)
	end
	listIntro = true
	table.clear(shownRows)
	renderList()
	local home = s.bottomHome
	s.bottom.Position = home + UDim2.fromOffset(0, 300)
	task.delay(0.1, function()
		if s.bottomShown then
			tween(s.bottom, 0.5, { Position = home }, QUINT, OUT)
		end
	end)
	local order = { "Locker", "Shop", "Backpack", "BattlePass", "Settings", "SaveStreak" }
	for i, name in order do
		local b = s.items[name]
		local pop = b and b:FindFirstChild("Icon") and (b :: any).Icon:FindFirstChild("Pop")
		if pop and pop:IsA("UIScale") then
			popIn(pop, 0.22 + (i - 1) * 0.05, 0.4)
		end
	end
	s.playPop.Scale = 0
	task.delay(0.42, function()
		tween(s.playPop, 0.45, { Scale = 1 }, QUINT, OUT)
	end)
	local youPop = slotPop(child(s.party, "You"))
	if youPop then
		popIn(youPop, 0.5)
	end
end

-- A short message in the notification tray (Shared/RewardToast). kind: "error" (red), "success" or "info" (cyan).
function LobbyHudView.toast(text: string, kind: string?)
	RewardToast.message(text, kind)
end

-- Red count badges on the bar (0 hides). ids: Locker, Shop, Backpack, BattlePass, Settings.
function LobbyHudView.setBadge(id: string, count: number)
	local s = state
	local b = s and s.items[id]
	local badge = b and b:FindFirstChild("Badge")
	if badge and badge:IsA("Frame") then
		badge.Visible = count > 0
		local n = badge:FindFirstChild("N")
		if n and n:IsA("TextLabel") then
			n.Text = tostring(math.min(count, 99))
		end
	end
end

-- A callout over a bar item ("NEW SKIN UNLOCKED") or the party row ("Party"), or nil
-- to hide it. It pops in from its centre each time it moves to a new target.
local calloutAt: string? = nil
local calloutText: string? = nil
local CALLOUT_GAP = 14 -- px between the tag's pointer and the party circle
local CALLOUT_MIN_W, CALLOUT_PER_CHAR = 56, 13 -- tag width: base + per letter

-- from the item's top middle to the badge's bottom middle: the tag sits on top of the icon, centred, its pointer
-- touching the icon's top (owner 2026-11-28: "on top of the locker, not inside of it; it's okay if it overlaps"
-- PLAY). Was 24, 38, then 0, 46 (inside the icon).
local BADGE_DX, BADGE_DY = 0, 8
local BADGE_H = 30

placeCallout = function(s: State, animate: boolean)
	local id = calloutAt
	local text = calloutText
	local home = StateValues.get(s.callout, "Home")
	if typeof(home) ~= "UDim2" then
		home = s.callout.Position
		StateValues.set(s.callout, "Home", home)
		StateValues.set(s.callout, "HomeSize", s.callout.Size)
	end
	local x: number? = nil
	local y = home.Y.Offset
	if id == "Party" then
		-- over the first party circle (the row is left-anchored, middle-anchored, circles 72 px)
		x = s.party.Position.X.Offset + 36
		y = s.party.Position.Y.Offset - 36 - CALLOUT_GAP
	elseif id then
		local b = s.items[id]
		x = if b and b.Visible then b.Position.X.Offset else nil
		if b and b.Visible and text then
			-- a bar item's callout (NEW, UNLOCK) is a badge on the icon's top corner: higher up it sat on PLAY,
			-- which spans the middle of the bar (2026-11-26; 2026-11-27 for every word, not just short ones)
			x = b.Position.X.Offset + BADGE_DX
			y = b.Position.Y.Offset + BADGE_DY
		end
	end
	local show = x ~= nil and text ~= nil
	s.callout.Visible = show and s.callout:GetAttribute("Covered") ~= true -- (Controllers/GuideController)
	if x and text then
		local label = s.callout:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			label.Text = string.upper(text)
		end
		-- a short word gets a short tag (the plate was drawn for "NEW SKIN UNLOCKED")
		local full = StateValues.get(s.callout, "HomeSize")
		local h = if typeof(full) == "UDim2" then full.Y.Offset else s.callout.Size.Y.Offset
		local w = if typeof(full) == "UDim2" then full.X.Offset else s.callout.Size.X.Offset
		local onBar = id ~= "Party"
		s.callout.Size = UDim2.fromOffset(
			math.min(w, CALLOUT_MIN_W + #text * CALLOUT_PER_CHAR),
			if onBar then math.min(h, BADGE_H) else h
		)
		s.callout.Position = UDim2.fromOffset(x, y)
		local pop = s.callout:FindFirstChildOfClass("UIScale")
		if pop and animate then
			popIn(pop, 0, 0.34)
		end
	end
	-- the tag may sit over PLAY (owner); PLAY's small line never shows half behind it
	local at = s.callout.Position.X.Offset
	local half = s.callout.Size.X.Offset / 2
	local play = s.play.Position.X.Offset + (0.5 - s.play.AnchorPoint.X) * s.play.Size.X.Offset
	s.playSub.Visible = not (show and id ~= "Party" and math.abs(at - play) < half + 90)
end

function LobbyHudView.callout(id: string?, text: string?)
	local s = state
	if not s then
		return
	end
	local animate = calloutAt ~= id and id ~= nil and text ~= nil
	calloutAt = if id and text then id else nil
	calloutText = if id and text then text else nil
	placeCallout(s, animate)
end

-- What a bar item's menu opens with (Router arg), or nil for its default: the first-unlock callout opens the
-- Locker on the gun it points at (Controllers/OnboardingController).
function LobbyHudView.setItemArg(id: string, arg: any?)
	itemArgs[id] = arg
end

-- Highlights a bottom bar item icon (nil clears).
function LobbyHudView.highlight(id: string?)
	local s = state
	if not (s and id) then
		OnbHighlight.clear("LobbyBar")
		return
	end
	local b = s.items[id]
	local icon = if b and b.Visible then b:FindFirstChild("Icon") else nil
	if icon and icon:IsA("GuiObject") then
		OnbHighlight.focus("LobbyBar", icon, { stroke = false, scale = 1.12 })
	else
		OnbHighlight.clear("LobbyBar")
	end
end

-- PLAY: `action` runs on a click while idle and returns true when it handled it
-- (the Play menu doesn't open); `sub` replaces the "1V1 · 2V2 · 3V3" line.
function LobbyHudView.setPlay(action: (() -> boolean)?, sub: string?)
	playAction = action
	playSubText = sub
	LobbyHudView.refresh()
end

-- Shows or hides a HUD part an onboarding step hasn't unlocked yet: a bar item
-- (Shop, Backpack, ...) or "Party" (the party row). The bar re-fits itself.
function LobbyHudView.setUnlocked(id: string, on: boolean)
	local s = state
	if not s then
		return
	end
	local target: GuiObject? = if id == "Party" then s.party else s.items[id]
	if target then
		if id == "BattlePass" and not SeasonCatalog.screenOn() then
			return -- the pass is closed either way
		end
		target.Visible = on
	end
end

-- The HUD part is on screen now (a bar item or "Party"), so a callout for it can show.
function LobbyHudView.shown(id: string): boolean
	local s = state
	local target: GuiObject? = if not s then nil elseif id == "Party" then s.party else s.items[id]
	return target ~= nil and target.Visible
end

-- The "Join the queue to start playing!" bubble over PLAY (Studio-built
-- LobbyBar.Bottom.PlayBubble, tools/studio/BuildOnboardingUi.luau): shown while
-- `on`, PLAY is showing and nothing covers the bar; it bobs gently.
function LobbyHudView.bubble(on: boolean, text: string?)
	bubbleWanted = on
	local s = state
	local b = s and s.bottom:FindFirstChild("PlayBubble")
	if b and text then
		local label = b:FindFirstChild("Label", true)
		if label and label:IsA("TextLabel") then
			label.Text = text
		end
	end
	LobbyHudView.placeBubble()
end

local BOB_PX, BOB_TIME = 6, 0.55
function LobbyHudView.placeBubble()
	local s = state
	if not s then
		return
	end
	local b = s.bottom:FindFirstChild("PlayBubble")
	if not (b and b:IsA("GuiObject")) then
		return
	end
	local want = bubbleWanted and s.bottomShown and QueueState.status() == "idle"
	if want == bubbleShown then
		return
	end
	bubbleShown = want
	bubbleToken += 1
	local token = bubbleToken
	local home = StateValues.get(b, "Home")
	if typeof(home) ~= "UDim2" then
		home = b.Position
		StateValues.set(b, "Home", home)
	end
	local pop = b:FindFirstChildOfClass("UIScale")
	if not want then
		if pop then
			local t = tween(pop, 0.16, { Scale = 0 }, QUINT, IN)
			t.Completed:Once(function()
				if bubbleToken == token then
					b.Visible = false
				end
			end)
		else
			b.Visible = false
		end
		return
	end
	b.Position = home
	b.Visible = true
	if pop then
		popIn(pop, 0.25, 0.34)
	end
	-- a gentle bob up and back while it shows (Sine, no overshoot)
	task.spawn(function()
		task.wait(0.6)
		while bubbleToken == token do
			local up = tween(
				b,
				BOB_TIME,
				{ Position = home - UDim2.fromOffset(0, BOB_PX) },
				Enum.EasingStyle.Sine,
				OUT
			)
			up.Completed:Wait()
			if bubbleToken ~= token then
				break
			end
			local down = tween(b, BOB_TIME, { Position = home }, Enum.EasingStyle.Sine, IN)
			down.Completed:Wait()
			task.wait(0.35)
		end
	end)
end

return LobbyHudView
