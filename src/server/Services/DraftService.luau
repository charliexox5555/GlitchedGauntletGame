--!strict
-- The between-round draft (vault/01 Design/Match Flow.md): deals each player their
-- ability cards, takes their picks, then hands them to MatchService.
--
-- Guns (vault/01 Design/Loadout and Power Deck.md, step 2): no gun row any more. Each seat takes its gun
-- loadout (Shared/GunLoadout: a player's saved primary + secondary, a bot's random pair) when the draft
-- closes: primary and secondary every round (Config/Loadout SECONDARY_ROUNDS = 0). Onboarding matches play the same
-- loadout (vault/01 Design/First Ten Minutes.md §13): only their draft is scripted (Config/Onboarding SCRIPT).
-- The server rolls and stores every offer, and a pick is only ever checked
-- against that stored list, so a client can't ask for anything it wasn't dealt.
--
-- The power deck (vault/01 Design/Loadout and Power Deck.md, 2026-11-26): a player is dealt only the powers in
-- their own deck (Shared/ModLoadout: owned and equipped; bots draw from every built power). Slots fill in
-- draft order: the match's 1st power goes on slot 1 (Q), the 2nd on slot 2 (E), the 3rd on slot 3 (T). The
-- ability row keeps one column per slot: a filled slot offers its upgrades
-- (vault/01 Design/Abilities/Upgrade Paths.md: at level 1 path A and path B, sometimes the glitch path; at
-- level 2 the next level of its path); each empty slot shows one new power from the deck, and whichever new
-- power is picked lands on the first empty slot. One card per draft, from any column.

local Context = require(script.Parent.Parent.Context) -- this match (MatchKit/Context)
local Players = Context.players
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StateValues = require(ReplicatedStorage.Shared.StateValues)

local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config.Match)
local Dev = require(ReplicatedStorage.Shared.Config.Dev)
local GunLoadout = require(ReplicatedStorage.Shared.GunLoadout)
local LoadoutConfig = require(ReplicatedStorage.Shared.Config.Loadout)
local MatchState = require(script.Parent.Parent.MatchState)
local ModLoadout = require(ReplicatedStorage.Shared.ModLoadout)
local ModsConfig = require(ReplicatedStorage.Shared.Config.Mods)
local Mods = require(ReplicatedStorage.Shared.Mods)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local Teams = require(ReplicatedStorage.Shared.Mods.Teams)
local Net = Context.net
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local DraftService = {}

local ACTIONS = { Gun = true, Ability = true, Lock = true, Sync = true }

-- What one side of the draft holds for the whole match (players and the test
-- opponent alike; `key` is a Player or the opponent's marker table).
-- One seat's own pick (the arena: people are dealt on their respawn, not all at once).
export type Solo = {
	id: number, -- this pick's number
	endsAt: number, -- server time
	kind: "new" | "grow", -- new powers, or upgrades of the ones held
	cards: number, -- new powers shown
	glitch: boolean, -- Glitched cards may turn up (at their usual chance)
	certain: boolean, -- ...and one does, if a level-1 power is held
}

export type Seat = {
	key: any,
	kit: { string }, -- ability per slot, "" = empty
	levels: { string }, -- its level per slot, "" = empty
	sidearm: string?,
	primary: string?,
	shield: number, -- what this round's gun gives
	botGuns: GunLoadout.Loadout?, -- a bot's pair for the whole match (players read their save)
	-- This draft:
	guns: { string }, -- always empty since the gun loadout (kept for the offer's shape and old clients)
	ownedGuns: { string },
	gunSlot: string?,
	gun: string?,
	pickedPrimary: string?,
	pickedSecondary: string?,
	abilities: { string },
	upgrades: { MatchState.UpgradeCard },
	trialAbilities: { string },
	trialIds: { [string]: boolean },
	lastNewMods: { string }, -- the new powers this seat was offered last draft (not dealt again while others can be)
	ability: string?, -- already selected ability id or upgrade key
	glitchBonus: number, -- the glitch chance's rise since the last glitch card
	glitchReason: string?, -- "underdog" | "glitchRound" | "roll"
	locked: boolean,
	dealtRound: number, -- the round this seat was last dealt cards for (0: never)
	offer: MatchState.DraftOffer?,
	solo: Solo?, -- the arena: this seat's own pick, open on its own clock
	focus: boolean, -- this draft follows the onboarding script (Config/Onboarding SCRIPT)
	hidden: boolean, -- ...and has no pick screen
}

local limiter = RateLimit.new(Config.RATE)
local seats: { [any]: Seat } = {}
local open = false
local rng = Random.new()
local abilityOfferCounts: { [string]: number } = {}
-- Told about every pick that lands (MatchService hands these to StatsService for the task Path).
local pickListeners: { (key: any, powerId: string, level: string) -> () } = {}

local function tellPick(key: any, powerId: string, level: string)
	for _, fn in pickListeners do
		local ok, err = pcall(fn, key, powerId, level)
		if not ok then
			warn("[DraftService] pick listener failed:", err)
		end
	end
end

function DraftService.onPicked(fn: (key: any, powerId: string, level: string) -> ())
	table.insert(pickListeners, fn)
end

local BOT_BLOCKED_MODS: { [string]: boolean } = { Frost = true, ElectricShock = true }

-- The powers a seat may be dealt: a player's deck, or (a bot: `human` false) every built power except blocked ones.
local function deckOf(loadout: ModLoadout.Loadout?, human: boolean): { string }
	local deck: { string } = {}
	for _, id in ModsConfig.ORDER do
		if
			Mods.isBuilt(id)
			and (if human then ModLoadout.eligible(id, loadout) else not BOT_BLOCKED_MODS[id])
		then
			table.insert(deck, id)
		end
	end
	return deck
end

-- The first empty slot (the next power's key), nil when all are filled.
local function firstFree(kit: { string }): number?
	for slot = 1, ModsConfig.SLOTS do
		if kit[slot] == "" then
			return slot
		end
	end
	return nil
end

-- One new power from `pool` the seat doesn't hold and hasn't been dealt this draft. Cards offered to fewer seats
-- first; last draft's cards only when nothing else is left.
local function rollNewMod(s: Seat, pool: { string }): string?
	local fresh: { string } = {}
	local stale: { string } = {}
	for _, id in pool do
		if table.find(s.kit, id) or table.find(s.abilities, id) then
			continue
		end
		table.insert(if table.find(s.lastNewMods, id) then stale else fresh, id)
	end
	local candidates = if #fresh > 0 then fresh else stale
	local choices: { string } = {}
	local bestCount = math.huge
	for _, id in candidates do
		local count = abilityOfferCounts[id] or 0
		if count < bestCount then
			table.clear(choices)
			bestCount = count
		end
		if count == bestCount then
			table.insert(choices, id)
		end
	end
	if #choices == 0 then
		return nil
	end
	local picked = choices[rng:NextInteger(1, #choices)]
	abilityOfferCounts[picked] = bestCount + 1
	return picked
end

-- The weapon phase of `round` (MatchState.phaseFor).
function DraftService.phaseFor(round: number): Config.Phase
	return MatchState.phaseFor(round)
end

local function emptyKit(): { string }
	local list: { string } = {}
	for slot = 1, ModsConfig.SLOTS do
		list[slot] = ""
	end
	return list
end

-- The next level on each path (vault/01 Design/Abilities/Upgrade Paths.md).
local NEXT: { [string]: string } = { A2 = "A3", B2 = "B3", G2 = "G3" }

local function card(id: string, slot: number, level: string): MatchState.UpgradeCard
	return { key = id .. ":" .. level, id = id, slot = slot, level = level }
end

-- Whether a Glitched card turns up among the slots that could take one, by chance (the chance rises until one does)
-- or for certain. Returns the slot.
local function rollGlitch(s: Seat, eligible: { number }, certain: string?): number?
	local glitch = Config.GLITCH
	if #eligible == 0 then
		s.glitchReason = nil
		return nil
	end
	local chance = math.min(glitch.chance + s.glitchBonus, glitch.cap)
	if certain or rng:NextNumber() < chance then
		s.glitchBonus = 0
		s.glitchReason = certain or "roll"
		return eligible[rng:NextInteger(1, #eligible)]
	end
	s.glitchBonus += glitch.step
	s.glitchReason = nil
	return nil
end

-- The slots a Glitched card could go on: level-1 powers.
local function glitchSlots(s: Seat): { number }
	local out: { number } = {}
	for slot = 1, ModsConfig.SLOTS do
		local id = s.kit[slot]
		if id ~= "" and s.levels[slot] == "L1" and Mods.isBuilt(id) then
			table.insert(out, slot)
		end
	end
	return out
end

-- The upgrade cards for a seat's filled slots: the next level of each ability,
-- and at level 1 its two paths plus, by chance (or guaranteed on Glitch/underdog rounds), the glitch.
local function rollUpgrades(
	s: Seat,
	isUnderdog: boolean,
	isGlitchRound: boolean
): { MatchState.UpgradeCard }
	local cards: { MatchState.UpgradeCard } = {}
	local eligible: { number } = {}
	local force = Dev.ALWAYS_GLITCH_CARDS and RunService:IsStudio()
	for slot = 1, ModsConfig.SLOTS do
		local id, level = s.kit[slot], s.levels[slot]
		if id == "" or not Mods.isBuilt(id) then
			continue
		end
		if level == "L1" then
			table.insert(cards, card(id, slot, "A2"))
			table.insert(cards, card(id, slot, "B2"))
			if force then
				table.insert(cards, card(id, slot, "G2"))
			else
				table.insert(eligible, slot)
			end
		elseif NEXT[level] then
			table.insert(cards, card(id, slot, NEXT[level]))
		end
	end
	if force then
		s.glitchBonus = 0
		s.glitchReason = nil
	else
		local slot = rollGlitch(
			s,
			eligible,
			if isUnderdog then "underdog" elseif isGlitchRound then "glitchRound" else nil
		)
		if slot then
			table.insert(cards, card(s.kit[slot], slot, "G2"))
		end
	end
	return cards
end

local function upgradeByKey(s: Seat, key: string): MatchState.UpgradeCard?
	for _, c in s.upgrades do
		if c.key == key then
			return c
		end
	end
	return nil
end

-- "id:level" for each ability a seat has (the enemy's kit on the draft screen).
function DraftService.kitOf(key: any): { string }
	local out: { string } = {}
	local s = seats[key] -- a read never makes a seat (join deals by dealtRound)
	if not s then
		return out
	end
	for slot = 1, ModsConfig.SLOTS do
		if s.kit[slot] ~= "" then
			table.insert(out, s.kit[slot] .. ":" .. s.levels[slot])
		end
	end
	return out
end

-- A new match: everyone's kit is gone.
function DraftService.reset()
	table.clear(seats)
	open = false
end

function DraftService.seat(key: any): Seat
	local s = seats[key]
	if not s then
		s = {
			key = key,
			kit = emptyKit(),
			levels = emptyKit(),
			shield = 0,
			guns = {},
			ownedGuns = {},
			gunSlot = nil,
			gun = nil,
			pickedPrimary = nil,
			pickedSecondary = nil,
			abilities = {},
			upgrades = {},
			trialAbilities = {},
			trialIds = {},
			lastNewMods = {},
			locked = false,
			glitchBonus = 0,
			glitchReason = nil,
			dealtRound = 0,
			solo = nil,
			focus = false,
			hidden = false,
		}
		seats[key] = s
	end
	return s
end

function DraftService.forget(key: any)
	seats[key] = nil
end

-- The draft that's open now (for seats dealt in late).
local dealt = {
	round = 0,
	endsAt = 0,
	losingTeam = nil :: number?,
	enemyKitOf = function(_key: any): { string }
		return {}
	end,
}

local function isPlayer(key: any): boolean
	return typeof(key) == "Instance" and key:IsA("Player")
end

local function pruneKit(s: Seat, loadout: ModLoadout.Loadout?): boolean
	local changed = false
	for slot, id in s.kit do
		if id ~= "" and not s.trialIds[id] and not ModLoadout.eligible(id, loadout) then
			s.kit[slot], s.levels[slot] = "", ""
			changed = true
		end
	end
	return changed
end

-- Owned guns for `slot` in Locker order.
local function ownedForSlot(loadout: GunLoadout.Loadout, slot: GunLoadout.Slot): { string }
	local order = if slot == "Primary" then LoadoutConfig.PRIMARIES else LoadoutConfig.SECONDARIES
	local owned: { string } = {}
	for _, id in order do
		if loadout.owned[id] then
			table.insert(owned, id)
		end
	end
	return owned
end

-- Sends a player their seat's cards (and what's already selected for them).
local function sendOffer(player: Player, s: Seat)
	StateValues.set(player, "DraftLocked", s.locked)
	local solo = s.solo
	local offer: MatchState.DraftOffer = {
		round = if solo then solo.id else dealt.round,
		phase = DraftService.phaseFor(if solo then 1 else dealt.round).name,
		endsAt = if solo then solo.endsAt else dealt.endsAt,
		solo = if solo then true else nil,
		guns = s.guns,
		ownedGuns = s.ownedGuns,
		gunSlot = s.gunSlot,
		gun = s.gun,
		abilities = s.abilities,
		trialAbilities = if #s.trialAbilities > 0 then s.trialAbilities else nil,
		upgrades = s.upgrades,
		kit = s.kit,
		levels = s.levels,
		enemyKit = if solo then {} else dealt.enemyKitOf(player),
		ability = s.ability,
		focus = s.focus or nil,
		hidden = s.hidden or nil,
		glitchReason = s.glitchReason,
	}
	s.offer = offer
	Net.event("DraftOffer"):FireClient(player, offer)
end

-- The practice lane's own script (LessonService), instead of the onboarding matches'.
local ownScript: OnbConfig.Script? = nil
function DraftService.setScript(plan: OnbConfig.Script?)
	ownScript = plan
end

-- This match's onboarding script (Config/Onboarding SCRIPT; MatchService sets "OnboardingMatch"), nil in
-- any other match.
function DraftService.script(): OnbConfig.Script?
	if ownScript then
		return ownScript
	end
	local index = MatchState.get("OnboardingMatch")
	return if typeof(index) == "number" then OnbConfig.SCRIPT[index] else nil
end

-- The script's step for `round`, nil when that round deals the normal cards.
function DraftService.scriptStep(round: number): OnbConfig.Round?
	local plan = DraftService.script()
	return if plan then plan.rounds[round] else nil
end

-- A scripted round (vault/01 Design/First Ten Minutes.md): its start kit, then only the cards it names. False when
-- nothing it names can be dealt, so the normal deal runs instead.
local function dealScripted(s: Seat, step: OnbConfig.Round, deck: { string }): boolean
	for _, id in step.kit or {} do
		local def = Mods.def(id)
		local slot = firstFree(s.kit)
		if
			def
			and slot
			and Mods.isBuilt(id)
			and not table.find(s.kit, def.id)
			and table.find(deck, def.id)
		then
			s.kit[slot] = def.id
			s.levels[slot] = Config.ABILITY_LEVEL
		end
	end
	if step.select == "none" then
		s.ability = nil
		s.locked = true
		s.hidden = true
		return true
	end
	local offer = step.offer
	if offer == "glitch" then
		-- The Glitched card on their first power still at level 1 (slots fill in draft order: slot 1 first).
		local best: number? = nil
		for slot = 1, ModsConfig.SLOTS do
			if s.kit[slot] ~= "" and s.levels[slot] == "L1" and Mods.isBuilt(s.kit[slot]) then
				best = slot
				break
			end
		end
		if not best then
			return false
		end
		local c = card(s.kit[best], best, "G2")
		s.upgrades = { c }
		s.ability = c.key
		s.glitchReason = "glitchRound"
		return true
	elseif typeof(offer) == "table" and offer.glitch then
		s.upgrades = {}
		for slot = 1, ModsConfig.SLOTS do
			local id = s.kit[slot]
			if
				id ~= ""
				and s.levels[slot] == "L1"
				and Mods.isBuilt(id)
				and table.find(offer.glitch, id)
			then
				table.insert(s.upgrades, card(id, slot, "G2"))
			end
		end
		local first = s.upgrades[1]
		s.ability = if first then first.key else nil
		s.glitchReason = "glitchRound"
		return first ~= nil
	elseif typeof(offer) == "table" then
		for _, id in offer do
			local def = Mods.def(id)
			if
				def
				and firstFree(s.kit)
				and not table.find(s.kit, def.id)
				and not table.find(s.abilities, def.id)
				and (step.any or table.find(deck, def.id))
			then
				table.insert(s.abilities, def.id)
			end
		end
		s.ability = s.abilities[1]
		return #s.abilities > 0
	end
	return false
end

-- Deals one seat this draft's cards. Something is selected from the start
-- (vault/05 Production/Match Structure Revamp.md): the first ability card. Bots pick over it.
local function deal(key: any)
	local s = DraftService.seat(key)
	local human = isPlayer(key)
	local loadout = if human then PlayerData.mods(key) else nil
	local deck = deckOf(loadout, human)
	if human and not ownScript then -- (the practice lane deals powers whatever is in the deck)
		pruneKit(s, loadout)
	end
	local plan = if human then DraftService.script() else nil
	s.guns = {}
	s.ownedGuns = {}
	s.gunSlot = nil
	s.gun = nil
	s.abilities = {}
	s.trialAbilities = {}
	s.upgrades = {}
	s.locked = false
	s.focus, s.hidden = false, false
	s.glitchReason = nil
	if human then
		local gunLoadout = PlayerData.guns(key)
		local slotName: GunLoadout.Slot = if dealt.round <= LoadoutConfig.SECONDARY_ROUNDS
			then "Secondary"
			else "Primary"
		local owned = ownedForSlot(gunLoadout, slotName)
		s.gunSlot = slotName
		s.ownedGuns = if #owned >= 2 and not ownScript then owned else {}
		local picked = if slotName == "Secondary" then s.pickedSecondary else s.pickedPrimary
		if
			picked
			and GunLoadout.canEquip(gunLoadout, picked)
			and GunLoadout.slotOf(picked) == slotName
		then
			s.gun = picked
		else
			s.gun = if slotName == "Secondary" then gunLoadout.secondary else gunLoadout.primary
		end
	end
	-- Onboarding: a new player's first matches follow Config/Onboarding SCRIPT (focused pick screen; scripted
	-- rounds deal only what they name). Guns are their own loadout, as in any match.
	if plan then
		s.focus = true
		local step = plan.rounds[dealt.round]
		if step and dealScripted(s, step, deck) then
			s.dealtRound = dealt.round
			sendOffer(key, s)
			return
		end
		s.abilities, s.upgrades, s.ability, s.locked, s.hidden = {}, {}, nil, false, false
		s.trialAbilities = {}
		s.glitchReason = nil
	end
	-- One new power from the deck per empty slot (all of them land on the first empty slot when picked).
	-- Prefer cards that have been offered to fewer seats and skip the seat's last offer.
	-- When 2+ slots are empty and the player hasn't taken a Trial this match, offer one locked power as a Wild Trial.
	local emptySlots = 0
	local heldTrials = 0
	for slot = 1, ModsConfig.SLOTS do
		if s.kit[slot] == "" then
			emptySlots += 1
		elseif s.trialIds[s.kit[slot]] then
			heldTrials += 1
		end
	end
	local lockedPool: { string } = {}
	if human then
		for _, id in ModsConfig.ORDER do
			if
				Mods.isBuilt(id)
				and not table.find(deck, id)
				and not table.find(s.kit, id)
				and not s.trialIds[id]
			then
				table.insert(lockedPool, id)
			end
		end
	end
	local wantTrial = human and heldTrials == 0 and #lockedPool > 0 and emptySlots >= 2
	for emptyIndex = 1, emptySlots do
		local id: string? = nil
		if wantTrial and emptyIndex == emptySlots then
			id = rollNewMod(s, lockedPool)
			if id then
				table.insert(s.trialAbilities, id)
			else
				id = rollNewMod(s, deck)
			end
		else
			id = rollNewMod(s, deck)
			if not id and human and #lockedPool > 0 then
				id = rollNewMod(s, lockedPool)
				if id then
					table.insert(s.trialAbilities, id)
				end
			end
		end
		if id then
			table.insert(s.abilities, id)
		end
	end
	s.lastNewMods = table.clone(s.abilities)
	local glitch = Config.GLITCH
	local team = if human then Teams.of(key) else nil
	local isUnderdog = glitch.underdogGuaranteed == true
		and dealt.losingTeam ~= nil
		and team == dealt.losingTeam
	local isGlitchRound = glitch.guaranteedRound ~= nil and dealt.round == glitch.guaranteedRound
	s.upgrades = rollUpgrades(s, isUnderdog, isGlitchRound)
	s.ability = s.abilities[1] or (s.upgrades[1] and s.upgrades[1].key)
	s.dealtRound = dealt.round
	if human then
		sendOffer(key, s)
	end
end

-- The arena: deals one seat its own cards, whatever the others are doing, and sends them (a player). Returns false
-- when there is nothing to offer. `closeOne` ends it.
function DraftService.dealOne(key: any, solo: Solo): boolean
	local s = DraftService.seat(key)
	local human = isPlayer(key)
	local deck = deckOf(if human then PlayerData.mods(key) else nil, human)
	s.guns, s.ownedGuns, s.gunSlot, s.gun = {}, {}, nil, nil
	s.abilities, s.trialAbilities, s.upgrades = {}, {}, {}
	s.locked, s.focus, s.hidden = false, false, false
	s.glitchReason = nil
	s.solo = solo
	local emptySlots, heldTrials = 0, 0
	for slot = 1, ModsConfig.SLOTS do
		if s.kit[slot] == "" then
			emptySlots += 1
		elseif s.trialIds[s.kit[slot]] then
			heldTrials += 1
		end
	end
	local lockedPool: { string } = {}
	if human then
		for _, id in ModsConfig.ORDER do
			if
				Mods.isBuilt(id)
				and not table.find(deck, id)
				and not table.find(s.kit, id)
				and not s.trialIds[id]
			then
				table.insert(lockedPool, id)
			end
		end
	end
	-- New powers: a row of them on a "new" pick; else one per slot still empty, beside the upgrades.
	local wanted = if emptySlots == 0
		then 0
		elseif solo.kind == "new" then solo.cards
		else emptySlots
	local wantTrial = heldTrials == 0 and #lockedPool > 0 and emptySlots >= 2
	for i = 1, wanted do
		local id: string? = nil
		local trial = wantTrial and i == wanted
		if trial then
			id = rollNewMod(s, lockedPool)
		end
		if not id then
			trial = false
			id = rollNewMod(s, deck)
			if not id and #lockedPool > 0 then
				trial = true
				id = rollNewMod(s, lockedPool)
			end
		end
		if id then
			table.insert(s.abilities, id)
			if trial then
				table.insert(s.trialAbilities, id)
			end
		end
	end
	s.lastNewMods = table.clone(s.abilities)
	if solo.kind == "grow" or #s.abilities == 0 then
		s.upgrades = rollUpgrades(s, solo.certain, false)
	elseif solo.glitch then
		-- a Glitched card takes the last new power's place
		local slot = rollGlitch(s, glitchSlots(s), if solo.certain then "underdog" else nil)
		if slot then
			if #s.abilities >= solo.cards then
				local gone = table.remove(s.abilities)
				local at = gone and table.find(s.trialAbilities, gone)
				if at then
					table.remove(s.trialAbilities, at)
				end
			end
			s.upgrades = { card(s.kit[slot], slot, "G2") }
		end
	end
	s.ability = s.abilities[1] or (s.upgrades[1] and s.upgrades[1].key)
	if s.ability == nil then
		s.solo, s.offer = nil, nil
		return false
	end
	if human then
		sendOffer(key, s)
	end
	return true
end

-- Shuffle seat order so the same side doesn't consistently get first pick of the Mod pools.
function DraftService.open(
	keys: { any },
	round: number,
	endsAt: number,
	enemyKitOf: (key: any) -> { string },
	losingTeam: number?
)
	table.clear(abilityOfferCounts)
	dealt.round, dealt.endsAt, dealt.enemyKitOf, dealt.losingTeam =
		round, endsAt, enemyKitOf, losingTeam
	local order = table.clone(keys)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	for _, key in order do
		deal(key)
	end
	open = true
end

function DraftService.isOpen(): boolean
	return open
end

-- Someone joined while the draft is open: deal them in (unless this draft
-- already dealt their seat).
function DraftService.join(key: any)
	local s = seats[key]
	if open and (not s or s.dealtRound ~= dealt.round) then
		deal(key)
	end
end

-- A seat changes hands (a player takes their bot stand-in's place, or a bot
-- takes a leaver's): kit, levels, guns and this draft's cards go with it. A
-- player who takes a seat mid-draft gets the bot's picks unlocked, provided
-- the seat only holds eligible Mods.
function DraftService.transfer(from: any, to: any)
	local s = seats[from]
	if not s then
		return
	end
	seats[from] = nil
	s.key = to
	seats[to] = s
	if isPlayer(to) then
		local loadout = PlayerData.mods(to)
		local needsDeal = pruneKit(s, loadout)
		if open then
			for _, id in s.abilities do
				needsDeal = needsDeal
					or (
						not s.trialIds[id]
						and not table.find(s.trialAbilities, id)
						and not ModLoadout.eligible(id, loadout)
					)
			end
			if needsDeal then
				deal(to)
			else
				s.locked = false
				sendOffer(to, s)
			end
		end
	end
end

function DraftService.allLocked(keys: { any }): boolean
	for _, key in keys do
		local s = seats[key]
		if s and not s.locked then
			return false
		end
	end
	return true
end

-- A seat's pick lands on its kit: the card selected, else the first. Returns the power and its level (nil: none).
local function landPick(s: Seat): (string?, string?)
	local first = s.abilities[1] or (s.upgrades[1] and s.upgrades[1].key)
	local pick = s.ability or first
	local def = pick and Mods.def(pick)
	local upgrade = pick and upgradeByKey(s, pick)
	local free = firstFree(s.kit)
	local id: string?, level: string? = nil, nil
	if def and free and table.find(s.abilities, def.id) and not table.find(s.kit, def.id) then
		s.kit[free] = def.id
		s.levels[free] = Config.ABILITY_LEVEL
		if table.find(s.trialAbilities, def.id) then
			s.trialIds[def.id] = true
		end
		id, level = def.id, Config.ABILITY_LEVEL
	elseif upgrade and s.kit[upgrade.slot] == upgrade.id then
		s.levels[upgrade.slot] = upgrade.level
		id, level = upgrade.id, upgrade.level
	end
	if id and level then
		tellPick(s.key, id, level)
	end
	s.locked = true
	return id, level
end

-- Ends one seat's own pick (dealOne). `drop`: nothing is taken (they left, or the match is over).
function DraftService.closeOne(key: any, drop: boolean?): (string?, string?)
	local s = seats[key]
	if not s or not s.solo then
		return nil, nil
	end
	local id: string?, level: string? = nil, nil
	if drop then
		s.locked = true
	else
		id, level = landPick(s)
	end
	s.solo, s.offer = nil, nil
	s.abilities, s.trialAbilities, s.upgrades, s.ability = {}, {}, {}, nil
	if isPlayer(key) then
		StateValues.set(key, "DraftLocked", true)
	end
	return id, level
end

-- The arena: a seat kept for somebody who left (`to` a plain key), and given back (`to` the player). Their powers stay
-- as they are, whatever is in their deck by then.
function DraftService.move(from: any, to: any)
	local s = seats[from]
	if s then
		seats[from] = nil
		s.key = to
		seats[to] = s
	end
end

-- Ends the draft: unlocked seats get their last click or the first card. Kits
-- and guns are updated, and MatchService gives them out.
function DraftService.close(keys: { any })
	open = false
	local phaseName = DraftService.phaseFor(dealt.round).name
	for _, key in keys do
		local s = DraftService.seat(key)
		-- the saved loadout, read now so a Locker change made before the match is in
		local guns: GunLoadout.Loadout
		if isPlayer(key) then
			local saved = PlayerData.guns(key)
			guns = {
				owned = saved.owned,
				primary = if s.pickedPrimary
						and GunLoadout.canEquip(saved, s.pickedPrimary)
						and GunLoadout.slotOf(s.pickedPrimary) == "Primary"
					then s.pickedPrimary
					else saved.primary,
				secondary = if s.pickedSecondary
						and GunLoadout.canEquip(saved, s.pickedSecondary)
						and GunLoadout.slotOf(s.pickedSecondary) == "Secondary"
					then s.pickedSecondary
					else saved.secondary,
			}
		else
			guns = s.botGuns or GunLoadout.random(rng)
			s.botGuns = guns
		end
		s.primary, s.sidearm = GunLoadout.forRound(guns, dealt.round)
		s.shield = MatchState.shieldFor(phaseName, s.primary or s.sidearm)
		landPick(s)
	end
end

local function onPick(player: Player, actionArg: unknown, idArg: unknown)
	if not limiter:allow(player, "DraftPick") then
		return
	end
	local action = Validate.enum(actionArg, ACTIONS)
	if not action then
		return
	end
	local s = seats[player]
	if not s or not (open or s.solo) then
		return
	end
	local endsAt = if s.solo then s.solo.endsAt else dealt.endsAt
	if action ~= "Sync" and workspace:GetServerTimeNow() > endsAt then
		return -- past the deadline (the loop closes the draft on its next poll)
	end
	if action == "Sync" then
		-- A client that started up after the deal asks for its cards.
		if s.offer then
			Net.event("DraftOffer"):FireClient(player, s.offer)
		end
		return
	end
	if s.locked then
		return
	end
	if action == "Lock" then
		-- Nothing to confirm until a card is picked (no gun row since the gun loadout).
		local nothingToPick = #s.abilities == 0 and #s.upgrades == 0
		if s.ability ~= nil or nothingToPick then
			s.locked = true
			StateValues.set(player, "DraftLocked", true)
		end
		return
	end
	if action == "Gun" then
		if typeof(idArg) ~= "string" or #idArg > GunLoadout.MAX_ID_LENGTH then
			return
		end
		if s.gunSlot and table.find(s.ownedGuns, idArg) then
			local saved = PlayerData.guns(player)
			if GunLoadout.canEquip(saved, idArg) and GunLoadout.slotOf(idArg) == s.gunSlot then
				s.gun = idArg
				if s.gunSlot == "Secondary" then
					s.pickedSecondary = idArg
				else
					s.pickedPrimary = idArg
				end
			end
		end
		return
	end
	if typeof(idArg) ~= "string" or #idArg > ModLoadout.MAX_ID_LENGTH + #":A2" then
		return
	end
	if action == "Ability" and (table.find(s.abilities, idArg) or upgradeByKey(s, idArg)) then
		s.ability = idArg
	end
end

function DraftService.init()
	Net.event("DraftPick").OnServerEvent:Connect(onPick)
end

function DraftService.start()
	-- The seat itself stays: MatchService hands it to a bot or forgets it.
	Players.PlayerRemoving:Connect(function(player)
		limiter:forget(player)
	end)
end

return DraftService
