--!strict
-- The draft: 3 guns on top, then one column per key (Q / E / T) like Gauntlet:
-- Glitched (vault/01 Design/Match Flow.md). An empty slot's column shows a new
-- ability for it; a filled slot's column shows that ability's upgrade cards
-- (Path A or B, or a glitch card), or MAXED.
-- The server dealt these cards and checks every pick; this only shows them and
-- asks. The screen itself is the Studio-built DraftScreen (Util/DraftScreen,
-- every device); this owns the offer, keys, remote calls and the hint text.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LessonConfig = require(ReplicatedStorage.Shared.Config.Lesson)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local ArenaConfig = require(ReplicatedStorage.Shared.Config.Arena)
local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local MatchConfig = require(ReplicatedStorage.Shared.Config.Match)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local ModsConfig = require(ReplicatedStorage.Shared.Config.Mods)
local Mods = require(ReplicatedStorage.Shared.Mods)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local CoreUi = require(ReplicatedStorage.Shared.CoreUi)
local HealthLog = require(ReplicatedStorage.Shared.HealthLog)
local InputGlyphs = require(ReplicatedStorage.Shared.InputGlyphs)
local InputMode = require(ReplicatedStorage.Shared.InputMode)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)

local CameraController = require(script.Parent.CameraController)
local Device = require(script.Parent.Parent.Util.Device)
local DraftScreen = require(script.Parent.Parent.Util.DraftScreen)
local Ui = require(script.Parent.Parent.Util.Ui)
local UiSound = require(script.Parent.Parent.Util.UiSound)

local DraftController = {}

local player = Players.LocalPlayer
local C = Theme.COLORS

local URGENT = 5 -- seconds left when the hint names your default pick
local GUN_KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local SLOT_KEYS = { [Enum.KeyCode.Q] = 1, [Enum.KeyCode.E] = 2, [Enum.KeyCode.T] = 3 }
local PAD_STEPS: { [Enum.KeyCode]: { guns: boolean, by: number } } = {
	[Enum.KeyCode.ButtonL1] = { guns = false, by = -1 },
	[Enum.KeyCode.ButtonR1] = { guns = false, by = 1 },
	[Enum.KeyCode.DPadLeft] = { guns = true, by = -1 },
	[Enum.KeyCode.DPadRight] = { guns = true, by = 1 },
}

-- Upgrade numbers worth showing on a card ("PEAK  14 → 21 STUDS"), in order.
local STATS: { { key: string, label: string, unit: string } } = {
	{ key = "charges", label = "CHARGES", unit = "" },
	{ key = "damage", label = "DAMAGE", unit = "" },
	{ key = "slamDamage", label = "SLAM DMG", unit = "" },
	{ key = "heal", label = "HEAL", unit = " HP" },
	{ key = "hinder", label = "SLOW", unit = " S" },
	{ key = "reveal", label = "REVEAL", unit = " S" },
	{ key = "peak", label = "PEAK", unit = " STUDS" },
	{ key = "distance", label = "DISTANCE", unit = " STUDS" },
	{ key = "maxLength", label = "LENGTH", unit = " STUDS" },
	{ key = "range", label = "RANGE", unit = " STUDS" },
	{ key = "radius", label = "RADIUS", unit = " STUDS" },
	{ key = "pulses", label = "PULSES", unit = "" },
	{ key = "freeze", label = "FREEZE", unit = " S" },
	{ key = "duration", label = "DURATION", unit = " S" },
	{ key = "life", label = "ROLL TIME", unit = " S" },
	{ key = "maxActive", label = "MAX ACTIVE", unit = "" },
	{ key = "cooldown", label = "COOLDOWN", unit = " S" },
}

-- A pickable gun or card on the screen (the keys and gamepad use these).
type Card = {
	id: string,
	slot: number, -- 0 for guns
	button: GuiObject?, -- its hit area on the screen (gamepad selection)
	pick: () -> (),
}

-- The touch arrangement (Util/Device.compact): the hint says "tap" and leads
-- with the clock. Read once at start.
local compact = false
local lockHint: TextLabel? = nil
local gunCards: { Card } = {}
local abilityCards: { Card } = {}
local offer: MatchState.DraftOffer? = nil
local selectedGun: string? = nil
local selectedAbility: string? = nil
local isOpen = false
local locked = false
local shownHint = ""
-- The round whose pick this client has (shown, hidden or done): a pick phase with another round asks for its cards.
local offerRound: number? = nil
local offerSolo = false
local soloAdvertised = false
local offerAt = 0 -- os.clock() the cards came
local pickSince: number? = nil -- os.clock() the running pick phase was first seen without its cards
local askedAt = -math.huge
local ASK_AFTER = 0.5 -- seconds of a pick phase with no cards before asking for them...
local ASK_EVERY = 0.8 -- ...and between asks (Config/Match RATE DraftPick)
local EARLY = 2 -- seconds cards may be here before the phase says so

local function setOpen(value: boolean)
	if isOpen == value then
		return
	end
	isOpen = value
	CameraController.setCursorVisible(value)
	-- Gamepad: selection starts on the picked power card (LihFolk: Gamepad and Console UX); LB / RB and the
	-- D-pad step the picks, A picks the selected card, X locks in.
	-- (InputMode: the active input, so a pad that is only plugged in doesn't grab the mouse player's
	-- selection, and Settings FORCE CONTROLS counts; picking a pad up mid-draft is handled in start.)
	if InputMode.gamepad() or not value then
		task.defer(function()
			local first = abilityCards[1] or gunCards[1]
			GuiService.SelectedObject = if value and first then first.button else nil
		end)
	end
	-- Roblox's chat steps aside while the draft fills the screen (it sits at
	-- the left middle in a match, over the first column on smaller screens).
	CoreUi.menuMode(value)
	UiSound.play(if value then "Open" else "Close")
	DraftScreen.setOpen(value)
end

-- The arena: this pick is mine alone, open on its own clock whatever the match's phase is (DraftService.dealOne).
local SOLO_GRACE = 1.5 -- seconds past its clock the server's word may take
local function soloOpen(): boolean
	local o = offer
	if not o or not o.solo or workspace:GetServerTimeNow() >= o.endsAt + SOLO_GRACE then
		return false
	end
	local pick = StateValues.get(player, "ArenaPick")
	if pick == o.round then
		soloAdvertised = true
	elseif soloAdvertised or (typeof(pick) == "number" and pick > o.round) then
		return false
	end
	-- DraftLocked can still belong to the previous pick. The solo ID and
	-- deadline determine when this offer closes.
	return true
end

-- Seconds left to pick.
local function pickLeft(): number
	local o = offer
	if o and o.solo then
		return math.max(o.endsAt - workspace:GetServerTimeNow(), 0)
	end
	return MatchState.timeLeft()
end

local function nothingToPick(o: MatchState.DraftOffer): boolean
	return #o.abilities == 0 and #(o.upgrades or {}) == 0
end

local function canLock(): boolean
	local o = offer
	if not o then
		return false
	end
	-- the gun loadout (Locker) replaced the gun row: an offer with no guns needs only the card
	return (selectedGun ~= nil or #o.guns == 0) and (selectedAbility ~= nil or nothingToPick(o))
end

-- A card's text: the level's note, without its "Path name: " lead on an
-- upgrade card (the card's title already names the path).
local function cardNote(id: string, level: string): string
	local stats = Mods.stats(id, level)
	local note: string = if stats then stats.note or "" else ""
	local def = Mods.def(id)
	local pathName = if def then (def.paths :: any)[string.sub(level, 1, 1)] else nil
	if pathName and string.sub(note, 1, #pathName + 1) == pathName .. ":" then
		local rest = string.gsub(string.sub(note, #pathName + 2), "^%s+", "")
		return string.upper(string.sub(rest, 1, 1)) .. string.sub(rest, 2)
	end
	return note
end

local function levelNumber(level: string): number
	if level == "" then
		return 0
	end
	return tonumber(string.sub(level, 2, 2)) or 1
end

local function number(v: number): string
	return if v == math.floor(v) then tostring(v) else string.format("%.1f", v)
end

-- Notes describe behavior and trade-offs. The stat row calls out up to two
-- measured changes, derived from the actual previous level.
local function statLine(id: string, from: string, to: string): string
	local def = Mods.def(id)
	local levelDef = def and def.levels[to]
	if levelDef and typeof((levelDef :: any).card) == "string" and (levelDef :: any).card ~= "" then
		return (levelDef :: any).card :: string
	end
	local a, b = Mods.stats(id, from), Mods.stats(id, to)
	if not a or not b then
		return ""
	end
	local lines: { string } = {}
	for _, s in STATS do
		local old, new = (a :: any)[s.key], (b :: any)[s.key]
		if typeof(new) ~= "number" or new == old then
			continue
		end
		if s.key == "cooldown" and (typeof(old) ~= "number" or old == 0) and new > 0 then
			table.insert(lines, string.format("RECHARGE %s S", number(new)))
		elseif typeof(old) == "number" then
			table.insert(
				lines,
				string.format("%s %s → %s%s", s.label, number(old), number(new), s.unit)
			)
		end
		if #lines == 2 then
			break
		end
	end
	return table.concat(lines, " · ")
end

-- The arena: how a used-up power at `level` comes back (kills, or "BACK EVERY 15 S" for one on a clock).
local function backAfter(id: string, level: string): string
	local stats = Mods.stats(id, level)
	local cooldown = if stats then (stats :: any).cooldown or 0 else 0
	local n = ArenaRules.killsFor(id, level, cooldown, ArenaConfig.POWER_KILLS :: any)
	if not n then
		return string.format("BACK EVERY %s S", number(cooldown))
	end
	return string.format("BACK AFTER %d KILL%s", n, if n == 1 then "" else "S")
end

local function chargesText(id: string, solo: boolean?): string
	local stats = Mods.stats(id, "L1")
	if not stats then
		return ""
	end
	local charges = (stats :: any).charges or 1
	local cooldown = (stats :: any).cooldown or 0
	if cooldown > 0 and not solo then
		return string.format(
			"%d CHARGE%s  ·  %s S COOLDOWN",
			charges,
			if charges == 1 then "" else "S",
			number(cooldown)
		)
	end
	if solo then
		return string.format(
			"%d USE%s  ·  %s",
			charges,
			if charges == 1 then "" else "S",
			backAfter(id, "L1")
		)
	end
	return string.format("%d PER ROUND", charges)
end

-- A card's short name for the hint ("Recon", "Stim · Quick Stims").
local function cardName(key: string): string
	local id, level = string.match(key, "^(%w+):(%w+)$")
	local def = Mods.def(id or key)
	if not def then
		return key
	end
	local pathName = if level then (def.paths :: any)[string.sub(level, 1, 1)] else nil
	return if pathName then def.name .. " · " .. pathName else def.name
end

local function gunsHint(): string
	return if Device.isPhone()
		then "Pick a card, then LOCK IN. Guns are on the left."
		else "Pick a card, then LOCK IN. Guns are above."
end

local function hintText(): (string, Color3)
	local o = offer
	if not o then
		return "", C.textSecondary
	end
	if locked then
		return if o.solo then "Locked in." else "Locked in. Waiting for the other players.", C.ready
	end
	local touch = compact
	-- a controller gets its own buttons (owner 2026-11-26: it said keyboard keys on a controller)
	local pad = not touch and InputGlyphs.mode() == "Gamepad"
	local withGuns = #gunCards > 0
	if pad then
		local bumpers = InputGlyphs.padName(Enum.KeyCode.ButtonL1)
			.. " / "
			.. InputGlyphs.padName(Enum.KeyCode.ButtonR1)
		local lockKey = InputGlyphs.padName(Enum.KeyCode.ButtonX)
		if canLock() then
			return if withGuns
				then `{bumpers}: power  ·  D-Pad: gun  ·  {lockKey}: LOCK IN`
				else `{bumpers}: change power  ·  {lockKey}: LOCK IN`,
				C.textSecondary
		end
		return if withGuns
			then `D-Pad: pick a gun  ·  {bumpers}: pick a power`
			else `{bumpers}: pick a power`,
			C.textSecondary
	end
	if canLock() then
		local oGlitch = o.glitchReason
		if oGlitch == "underdog" then
			return if touch
				then "COMEBACK GLITCH CARD! Pick a card, then LOCK IN."
				else "COMEBACK GLITCH CARD! Pick a card, then LOCK IN (Enter).",
				Color3.fromHex("FF8BE0")
		elseif oGlitch == "glitchRound" then
			return if touch
				then "GLITCH ROUND! Pick a card, then LOCK IN."
				else "GLITCH ROUND! Pick a card, then LOCK IN (Enter).",
				Color3.fromHex("FF8BE0")
		end
		return if touch
			then (if o.ownedGuns and #o.ownedGuns >= 2
				then gunsHint()
				else "Pick a card, then LOCK IN.")
			else "Pick a card (or Q / E / T), then LOCK IN (Enter).",
			C.textSecondary
	end
	local left = pickLeft()
	if left <= URGENT and left > 0 then
		-- What the server gives you if the clock runs out (DraftService.close).
		local gun = selectedGun or o.guns[1]
		local config = gun and Weapons.get(gun)
		local first = selectedAbility
			or o.abilities[1]
			or (o.upgrades and o.upgrades[1] and o.upgrades[1].key)
		local parts: { string } = {}
		if config then
			table.insert(parts, config.displayName)
		end
		if first then
			table.insert(parts, cardName(first))
		end
		return string.format(
			"%ds left. You'll get: %s",
			math.ceil(left),
			table.concat(parts, " + ")
		),
			C.gold
	end
	if o.glitchReason == "underdog" then
		return "COMEBACK GLITCH CARD! Pick it to turn the match around.", Color3.fromHex("FF8BE0")
	elseif o.glitchReason == "glitchRound" then
		return "GLITCH ROUND! Pick your Glitched upgrade, then LOCK IN.", Color3.fromHex("FF8BE0")
	end
	if not selectedGun and #o.guns > 0 then
		return if touch
			then "Tap a gun, then one card."
			else "Pick a gun (1, 2, 3) and one card (Q, E, T).",
			C.textSecondary
	end
	if not nothingToPick(o) then
		return if touch
			then (if o.ownedGuns and #o.ownedGuns >= 2
				then gunsHint()
				else "Pick a card, then LOCK IN.")
			elseif
				o.ownedGuns and #o.ownedGuns >= 2
			then "Pick a card (or Q / E / T), then LOCK IN. Guns are above."
			else "Pick a card (or Q / E / T), then LOCK IN (Enter).",
			C.textSecondary
	end
	return "", C.textSecondary
end

local function updateHint()
	local label = lockHint
	if not label then
		return
	end
	local text, color = hintText()
	if
		compact
		and offer
		and not offer.solo -- (its clock is on the strip above)
		and not locked
		and MatchState.get("Mode") ~= LessonConfig.MODE
	then
		local left = math.max(0, math.ceil(pickLeft()))
		text = string.format("%d:%02d  ·  %s", left // 60, left % 60, text)
	end
	if text ~= shownHint then
		shownHint = text
		label.Text = text
		label.TextColor3 = color
	end
end

-- LOCK IN's summary: "SHERIFF  +  HIGH RISE".
local function picksText(): string
	local parts: { string } = {}
	local gun = selectedGun
	if gun then
		local config = Weapons.get(gun)
		table.insert(parts, string.upper(if config then config.displayName else gun))
	end
	local key = selectedAbility
	if key then
		local id, level = string.match(key, "^(%w+):(%w+)$")
		local def = Mods.def(id or key)
		local pathName = if def and level then (def.paths :: any)[string.sub(level, 1, 1)] else nil
		table.insert(parts, string.upper(pathName or (if def then def.name else key)))
	end
	return table.concat(parts, "  +  ")
end

local function refreshSelection()
	DraftScreen.refresh(selectedGun, selectedAbility, canLock() and not locked, locked, picksText())
	updateHint()
end

local function lock()
	if locked then
		return
	end
	if canLock() then
		locked = true
		Net.event("DraftPick"):FireServer("Lock")
		UiSound.play("LockIn")
		refreshSelection()
		DraftScreen.press(true)
		return
	end
	-- Not ready: a "no" shake and the hint flashes.
	UiSound.play("Denied")
	DraftScreen.press(false)
	local label = lockHint
	if label then
		label.TextColor3 = C.gold
		Ui.tween(label, 0.6, { TextColor3 = C.textSecondary })
	end
end

-- Keys: 1 / 2 / 3 pick a gun, Q / E / T a card in that column (pressing the
-- same key again steps through its cards), Enter locks in. A gamepad moves
-- between cards with the D-pad and picks with A; X locks in (the LOCK IN
-- chip shows its glyph, Shared/InputGlyphs).
local function onKey(input: InputObject)
	if not isOpen or UserInputService:GetFocusedTextBox() then
		return
	end
	local key = input.KeyCode
	if
		key == Enum.KeyCode.Return
		or key == Enum.KeyCode.KeypadEnter
		or key == Enum.KeyCode.ButtonX
	then
		lock()
		return
	end
	for i, k in GUN_KEYS do
		local card = gunCards[i]
		if key == k and card then
			card.pick()
			return
		end
	end
	-- Controller: LB / RB step through the power cards, D-pad left / right through the guns; the pick follows,
	-- and the selection ring moves with it (A on a selected card picks it too, through GuiService).
	local step = PAD_STEPS[key]
	if step then
		local list = if step.guns then gunCards else abilityCards
		if #list == 0 then
			return
		end
		local current = if step.guns then selectedGun else selectedAbility
		local at = 0
		for i, c in list do
			if c.id == current then
				at = i
			end
		end
		local nextCard = list[(at - 1 + step.by) % #list + 1]
		if at == 0 then
			nextCard = list[if step.by > 0 then 1 else #list]
		end
		nextCard.pick()
		if nextCard.button then
			GuiService.SelectedObject = nextCard.button
		end
		return
	end
	-- A slot's own key (Settings kMod1-3, Q / E / T by default) cycles that column; new powers sit on the
	-- first empty slot's key.
	local slot: number? = nil
	for s = 1, ModsConfig.SLOTS do
		if table.find((InputGlyphs.keysFor("Mod" .. s)), key) then
			slot = s
			break
		end
	end
	slot = slot or SLOT_KEYS[key]
	if not slot then
		return
	end
	local column: { Card } = {}
	for _, c in abilityCards do
		if c.slot == slot then
			table.insert(column, c)
		end
	end
	if #column == 0 then
		UiSound.play("Denied")
		return
	end
	local at = 0
	for i, c in column do
		if c.id == selectedAbility then
			at = i
		end
	end
	column[at % #column + 1].pick()
end

-- The gun's shield line, or 0 when the phase gives everyone the same shield.
local function gunShield(phaseName: string, id: string): number
	for _, phase in MatchConfig.PHASES do
		if phase.name == phaseName and phase.flatShield then
			return 0
		end
	end
	return MatchState.shieldFor(phaseName, id)
end

-- The first empty slot: where any new power lands (slots fill in draft order, vault/01 Design/Loadout and
-- Power Deck.md), nil when all are filled.
local function firstFree(o: MatchState.DraftOffer): number?
	for slot = 1, ModsConfig.SLOTS do
		if (o.kit[slot] or "") == "" then
			return slot
		end
	end
	return nil
end

-- What the screen shows for an offer (Util/DraftScreen fills it in).
local function screenView(o: MatchState.DraftOffer): DraftScreen.View
	local guns: { DraftScreen.GunView } = {}
	for _, id in if o.focus then {} else o.guns do
		local config = Weapons.get(id)
		table.insert(guns, {
			id = id,
			name = if config then config.displayName else id,
			image = Theme.GUN[id] or "",
			shield = gunShield(o.phase, id),
		})
	end
	local columns: { DraftScreen.ColumnView } = {}
	local free = firstFree(o)
	local newShown = 0
	-- A row of new powers (the arena's first picks): one per column whatever is in that slot, and a Glitched card in
	-- the last column when one turned up.
	local ups = o.upgrades or {}
	local row = o.solo == true
		and free ~= nil
		and #o.abilities > 0
		and (#ups == 0 or (#ups == 1 and string.sub(ups[1].level, 1, 1) == "G"))
	for column = 1, ModsConfig.SLOTS do
		local slot = if row and column > #o.abilities and ups[1] then ups[1].slot else column
		local owned = if row and column <= #o.abilities then "" else o.kit[slot] or ""
		local level = (o.levels or {})[slot] or ""
		local col: DraftScreen.ColumnView = {}
		if owned == "" then
			-- Each empty column shows the next new power; all of them go on the first empty slot (its key).
			newShown += 1
			local id = o.abilities[newShown]
			local def = id and Mods.def(id)
			if id and def then
				col.keySlot = free
				local l1Note = cardNote(id, "L1")
				col.new = {
					key = id,
					name = def.name,
					role = def.role,
					color = Theme.ROLE[def.role] or C.ally,
					art = Theme.CARD_ART[id] or "",
					note = if string.sub(l1Note, -1) == "." then l1Note else l1Note .. ".",
					charges = chargesText(id, o.solo),
					trial = o.trialAbilities ~= nil and table.find(o.trialAbilities, id) ~= nil,
				}
			end
		else
			local def = Mods.def(owned)
			local name = string.upper(if def then def.name else owned)
			local color = if def then Theme.ROLE[def.role] or C.ally else C.ally
			local paths: { DraftScreen.PathView } = {}
			for _, c in o.upgrades or {} do
				if c.slot == slot then
					local path = string.sub(c.level, 1, 1)
					local glitch = path == "G"
					local stat = statLine(c.id, level, c.level)
					local back = backAfter(c.id, c.level)
					if o.solo and back ~= backAfter(c.id, level) then
						-- (statLine's own words for a new clock say the same thing)
						if not string.find(stat, "RECHARGE", 1, true) then
							stat = if stat == "" then back else stat .. " · " .. back
						end
					end
					table.insert(paths, {
						key = c.key,
						name = if def then (def.paths :: any)[path] or c.level else c.level,
						tag = if glitch
							then name .. "  ·  GLITCHED"
							else string.format("%s  ·  LV %d", name, levelNumber(c.level)),
						stat = stat,
						color = color,
						art = Theme.CARD_ART[c.id] or "",
						glitch = glitch,
					})
				end
			end
			if #paths > 0 then
				col.paths = paths
				col.keySlot = slot
			elseif not o.focus and not row then -- focus (onboarding): nothing to pick here, the column hides
				local pathName = if def then (def.paths :: any)[string.sub(level, 1, 1)] else nil
				col.maxed = {
					icon = if def then def.icon else "",
					sub = string.format(
						"%s  ·  %s LV %d",
						name,
						string.upper(pathName or ""),
						levelNumber(level)
					),
				}
			end
		end
		columns[column] = col
	end
	local enemy: { DraftScreen.EnemyView } = {}
	for _, entry in o.enemyKit do
		local id, level = string.match(entry, "^(%w+):(%w+)$")
		local def = id and Mods.def(id)
		if def and level then
			table.insert(enemy, {
				icon = def.icon,
				color = Theme.ROLE[def.role] or C.enemy,
				level = levelNumber(level),
			})
		end
	end
	local ownedGuns: { DraftScreen.GunView } = {}
	for _, id in o.ownedGuns or {} do
		local config = Weapons.get(id)
		table.insert(ownedGuns, {
			id = id,
			name = if config then config.displayName else id,
			image = Theme.GUN[id] or "",
			shield = 0,
		})
	end
	return {
		guns = guns,
		columns = columns,
		enemy = enemy,
		focus = o.focus,
		ownedGuns = ownedGuns,
		gunSlot = o.gunSlot,
		noEnemy = o.solo,
	}
end

-- Fill the Studio-built screen. The card records keep the key and gamepad
-- logic above working (they carry the id, slot, hit area and pick).
local function showScreen(o: MatchState.DraftOffer)
	local function record(id: string, slot: number, onPick: () -> ()): Card
		return {
			id = id,
			slot = slot,
			button = DraftScreen.button(id),
			pick = function()
				if locked then
					return
				end
				onPick()
				refreshSelection()
				UiSound.play("Select")
			end,
		}
	end
	table.clear(gunCards)
	table.clear(abilityCards)
	DraftScreen.show(screenView(o), {
		gun = function(i: number)
			local c = gunCards[i]
			if c then
				c.pick()
			end
		end,
		swapGun = function(id: string)
			if locked or selectedGun == id then
				return
			end
			selectedGun = id
			Net.event("DraftPick"):FireServer("Gun", id)
			UiSound.play("Select")
			refreshSelection()
		end,
		card = function(key: string)
			if locked then
				return
			end
			for _, c in abilityCards do
				if c.id == key then
					c.pick() -- LOCK IN confirms it (owner 2026-11-29: a click alone used to lock)
					return
				end
			end
		end,
		lock = lock,
		canHover = function(): boolean
			return not locked
		end,
	})
	for _, id in if o.focus then {} else o.guns do
		table.insert(
			gunCards,
			record(id, 0, function()
				selectedGun = id
				Net.event("DraftPick"):FireServer("Gun", id)
			end)
		)
	end
	-- New powers all land on the first empty slot, so its key cycles through them.
	local free = firstFree(o)
	if free then
		for _, id in o.abilities do
			if Mods.def(id) then
				table.insert(
					abilityCards,
					record(id, free, function()
						selectedAbility = id
						Net.event("DraftPick"):FireServer("Ability", id)
					end)
				)
			end
		end
	end
	for _, c in o.upgrades or {} do
		table.insert(
			abilityCards,
			record(c.key, c.slot, function()
				selectedAbility = c.key
				Net.event("DraftPick"):FireServer("Ability", c.key)
			end)
		)
	end
	lockHint = DraftScreen.hint()
	refreshSelection()
	setOpen(true)
end

local function show(o: MatchState.DraftOffer)
	offerRound = o.round
	offerSolo = o.solo == true
	soloAdvertised = false
	offerAt = os.clock()
	pickSince = nil
	if o.hidden then
		-- A new player's first round (Config/Onboarding SCRIPT): no pick screen, the kit is already on.
		offer = nil
		return
	end
	offer = o
	-- Something is always selected, so doing nothing is a fine choice.
	selectedGun = o.gun or o.guns[1] or (o.ownedGuns and o.ownedGuns[1])
	selectedAbility = o.ability or o.abilities[1] or (o.upgrades[1] and o.upgrades[1].key)
	locked = false
	shownHint = ""
	-- The first offer can land before the screen reaches PlayerGui: it opens
	-- once the screen binds (DraftController.start).
	if DraftScreen.active() then
		showScreen(o)
	end
end

-- The screen follows the state, not the order things arrive in: open while the pick is running, its cards are here
-- and you haven't locked in. (It only ever closed, on the first thing that looked over: cards that came before the
-- phase did were shut for good. Owner 2026-11-29: "my picks ... does not load up".)
local function syncVisibility()
	local phase = MatchState.phase()
	if offer and offer.solo then
		if not soloOpen() then
			offer = nil
			setOpen(false)
		elseif not isOpen and not locked and DraftScreen.active() then
			showScreen(offer)
		end
		return
	end
	if phase ~= "Draft" and os.clock() - offerAt > EARLY then
		offer = nil -- that pick is over
		if phase == "Vote" or phase == "Waiting" or phase == "MatchEnd" then
			offerRound = nil -- the next match counts its rounds from 1 again
		end
	end
	local o = offer
	if not o or StateValues.get(player, "DraftLocked") == true then
		setOpen(false)
	elseif phase == "Draft" and not isOpen and not locked and DraftScreen.active() then
		showScreen(o)
	end
end

-- A pick running with no cards for its round (a lost or early message, a late start): ask for them.
local function askForCards()
	local solo = StateValues.get(player, "ArenaPick")
	local mine = typeof(solo) == "number" and solo > 0
	local round = if mine then solo else MatchState.get("Round")
	if
		(MatchState.phase() ~= "Draft" and not mine)
		or typeof(round) ~= "number"
		or (offerRound == round and offerSolo == mine)
	then
		pickSince = nil
		return
	end
	local now = os.clock()
	local from = pickSince or now
	pickSince = from
	if now - from >= ASK_AFTER and now - askedAt >= ASK_EVERY then
		askedAt = now
		HealthLog.problem("no cards yet, asking", player, `round {round}`)
		Net.event("DraftPick"):FireServer("Sync")
	end
end

function DraftController.isOpen(): boolean
	return isOpen
end

function DraftController.timeLeft(): number
	return pickLeft()
end

function DraftController.start()
	compact = Device.compact()
	-- A controller picked up while the draft is open gets a selection on the first card.
	InputMode.changed:Connect(function()
		if isOpen and InputMode.gamepad() and GuiService.SelectedObject == nil then
			local first = abilityCards[1] or gunCards[1]
			if first then
				GuiService.SelectedObject = first.button
			end
		end
	end)
	-- Listen before mounting the screen. The first offer can arrive while
	-- PlayerGui is still building the draft controls.
	Net.event("DraftOffer").OnClientEvent:Connect(function(o: MatchState.DraftOffer)
		-- Queued while this client was starting up: that draft is already over.
		local round = MatchState.get("Round")
		if offerRound == o.round and offerSolo == (o.solo == true) then
			return -- these cards again (asked for while they were on their way): the pick goes on as it is
		end
		if o.solo then
			local pick = StateValues.get(player, "ArenaPick")
			if
				o.endsAt > workspace:GetServerTimeNow()
				and (typeof(pick) ~= "number" or pick <= o.round)
			then
				show(o)
			end
			return
		end
		if
			o.endsAt > workspace:GetServerTimeNow()
			or (MatchState.phase() == "Draft" and o.round == round)
		then
			show(o)
			task.delay(EARLY + 0.1, syncVisibility)
		end
	end)
	DraftScreen.start(nil, syncVisibility)
	MatchState.changed("Phase"):Connect(syncVisibility)
	StateValues.changed(player, "DraftLocked"):Connect(syncVisibility)
	StateValues.changed(player, "ArenaPick"):Connect(syncVisibility)
	UiSound.preload()
	UserInputService.InputBegan:Connect(onKey)
	-- The hint counts down your default pick in the last seconds; a pick with no cards asks for them (also when this
	-- client started up mid-draft).
	task.spawn(function()
		while true do
			task.wait(0.25)
			if isOpen then
				updateHint()
			end
			if offer and offer.solo then
				syncVisibility() -- its own clock ran out
			end
			askForCards()
		end
	end)
end

return DraftController
