--!strict
-- The new-player flow in the lobby (vault/05 Production/Handoff - Onboarding and
-- Bots.md → Phase 2; rules in Shared/Onboarding, numbers in Config/Onboarding):
--  * first join: the practice lane, then here (LobbyServer FirstSessionService); the player presses PLAY themselves;
--  * before the first match, PLAY queues Beginner 2v2 straight away (its sub-line and bubble say so);
--  * the "Join the queue to start playing!" bubble over PLAY while idle;
--  * the HUD unlocks by matches played (Config/Onboarding UNLOCKS: all after match 2),
--    each with one NEW callout until that menu is opened;
--  * the first gun offer (vault/01 Design/First Session.md): after the first match, with the coins for a gun and
--    only the starters owned, the Locker pulses and opens on that gun with UNLOCK and KEEP HAVOC, until one is
--    picked (Config/Onboarding FIRST_UNLOCK), before the NEW badges;
--  * the favorite prompt back in the lobby (Shared/FavoritePrompt).
-- It only reads the server-published state (Matches, Level, OnbSeen, ...) and asks:
-- the server decides the queue (QueueService refuses Beginner at level 10+) and
-- stores what was asked or seen (Services/OnboardingService).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FavoritePrompt = require(ReplicatedStorage.Shared.FavoritePrompt)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local Onboarding = require(ReplicatedStorage.Shared.Onboarding)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local LobbyHudView = require(script.Parent.Parent.Util.LobbyHudView)
local QueueState = require(script.Parent.Parent.Util.QueueState)
local Router = require(script.Parent.Parent.Util.Router)

local OnboardingController = {}

local player = Players.LocalPlayer

-- The menu that counts as "opened" for each unlock's NEW callout.
local MENU_OF: { [string]: string } =
	{ Party = "Party", Shop = "Shop", Backpack = "Backpack", BattlePass = "BattlePass" }
-- ...and the zone that counts for one with no menu (the Range bar button travels straight there)
local ZONE_OF: { [string]: string } = {}

local favAskedFor: number? = nil -- the o.fav count already prompted this session
local seenSent: { [number]: boolean } = {} -- NEW bits already reported this session
local calloutFor: string? = nil
local calloutTextShown: string? = nil

local function num(name: string, default: number): number
	local v = StateValues.get(player, name)
	return if typeof(v) == "number" and v == v then v else default
end

local function ready(): boolean
	-- in the lobby only, once loading, client controllers, and the lobby character are all ready
	local char = player.Character
	return game:IsLoaded()
		and StateValues.get(player, "DataReady") == true
		and player:GetAttribute("LobbyClientReady") == true
		and player:GetAttribute("LoadingScreen") == false
		and player:GetAttribute("DuelLoading") ~= true
		and player:GetAttribute("CaseOpeningActive") ~= true
		and player:GetAttribute("CaseRevealOpen") ~= true
		and PlayZone.get(player) == "Lobby"
		and char ~= nil
		and char:FindFirstChild("HumanoidRootPart") ~= nil
end

local function seenBits(): number
	local bits = num("OnbSeen", 0)
	for b in seenSent do
		bits = bit32.bor(bits, b)
	end
	return bits
end

local function sendSeen(b: number)
	if seenSent[b] or Onboarding.hasBit(seenBits(), b) then
		return
	end
	seenSent[b] = true
	LobbyNet.event("OnboardingRequest"):FireServer("seen", b)
end

-- Onboarding_v3 funnel steps only the client sees (OnboardingService "step"): once per session each.
local stepSent: { [string]: boolean } = {}
local function sendStep(key: string)
	if stepSent[key] then
		return
	end
	stepSent[key] = true
	LobbyNet.event("OnboardingRequest"):FireServer("step", key)
end

local function markSeen(id: string)
	local b = Onboarding.bitOf(id)
	if b then
		sendSeen(b)
	end
end

-- The gun the first-unlock callout points at right now (nil: not due).
local unlockGun: string? = nil
local function firstUnlockDue(): string?
	return Onboarding.firstUnlock(
		num("Matches", 0),
		seenBits(),
		PlayerData.guns(player).owned,
		PlayerData.coins(player)
	)
end

-- PLAY while new: queue Beginner 2v2 instead of opening the menu.
local function playNew(): boolean
	if not Onboarding.playShortcut(num("Matches", 0), num("Level", 1)) then
		return false
	end
	if not QueueState.isLeader() then
		return false -- the menu explains "your party leader starts"
	end
	QueueState.join(OnbConfig.BEGINNER_MODE)
	return true
end

local function commas(n: number): string
	local out = string.gsub(string.reverse(tostring(n)), "(%d%d%d)", "%1,")
	return (string.gsub(string.reverse(out), "^,", ""))
end

local function openingOrRevealing(): boolean
	return player:GetAttribute("CaseOpeningActive") == true
		or player:GetAttribute("CaseRevealOpen") == true
end

local function hasPowerPack(): boolean
	return Onboarding.unlocked("Backpack", num("Matches", 0))
		and (PlayerData.items(player)[OnbConfig.PACK_GIFT.item] or 0) > 0
end

-- HUD parts, the NEW callout, PLAY's shortcut and the bubble, from the current state.
local function apply()
	if StateValues.get(player, "DataReady") ~= true then
		return -- the save isn't here yet: leave the full HUD as built
	end
	local matches, level = num("Matches", 0), num("Level", 1)
	for _, u in OnbConfig.UNLOCKS do
		LobbyHudView.setUnlocked(u.id, Onboarding.unlocked(u.id, matches))
	end
	if not Onboarding.guided(StateValues.get(player, "OnbSide")) then
		-- the plain side (Arena Release Build §7): nothing points anywhere
		unlockGun = nil
		calloutFor, calloutTextShown = nil, nil
		LobbyHudView.callout(nil, nil)
		LobbyHudView.highlight(nil)
		LobbyHudView.setItemArg("Locker", nil)
		LobbyHudView.setPlay(nil, nil)
		LobbyHudView.bubble(false, "")
		return
	end
	local blocking = openingOrRevealing()

	local dueId: string? = nil
	local dueText: string? = nil
	unlockGun = if blocking then nil else firstUnlockDue()
	local packDue = not blocking and not unlockGun and hasPowerPack()
	if unlockGun then
		-- the first gun unlock goes first: the Locker pulses and opens on that gun
		dueId, dueText = "Locker", OnbConfig.FIRST_UNLOCK.text
	elseif packDue then
		dueId, dueText = "Backpack", OnbConfig.PACK_GIFT.text
	elseif not blocking then
		local seen = seenBits()
		for _, u in OnbConfig.UNLOCKS do
			if Onboarding.newPop(u.id, matches, seen) and LobbyHudView.shown(u.id) then
				dueId = u.id
				dueText = OnbConfig.NEW_TEXT
				break
			end
		end
	end
	-- after the second match, the next gun as a goal (the practice side)
	local G = OnbConfig.GUIDE
	if
		not dueId
		and StateValues.get(player, "OnbSide") == "practice"
		and matches >= G.goalFrom
		and matches < G.goalUntil
	then
		local gun, price = Onboarding.nextGun(PlayerData.guns(player).owned)
		if gun then
			local w = Weapons.get(gun)
			dueId = "Locker"
			dueText = string.format(
				"%s %s / %s",
				string.upper(if w then w.displayName else gun),
				commas(math.min(PlayerData.coins(player), price)),
				commas(price)
			)
		end
	end
	if dueId ~= calloutFor or dueText ~= calloutTextShown then
		calloutFor = dueId
		calloutTextShown = dueText
		LobbyHudView.callout(dueId, dueText)
	end
	LobbyHudView.highlight(if unlockGun then "Locker" elseif packDue then "Backpack" else nil)
	if unlockGun and ready() then
		sendStep("callout")
	end
	LobbyHudView.setItemArg("Locker", if unlockGun then { gun = unlockGun, offer = true } else nil)
	local shortcut = Onboarding.playShortcut(matches, level)
	LobbyHudView.setPlay(
		if shortcut then playNew else nil,
		if shortcut then OnbConfig.PLAY_SUB_NEW else nil
	)
	-- one hint at a time: the first-unlock or pack callout holds the PLAY bubble back until acted on
	local showBubble = not blocking and not unlockGun and not packDue and Onboarding.bubble(matches)
	LobbyHudView.bubble(
		showBubble,
		if matches == 0 then OnbConfig.BUBBLE_TEXT_FIRST else OnbConfig.BUBBLE_TEXT
	)
end

-- Back in the lobby after match 2 (or match 3 if declined): ask to favorite.
local function tryFavorite()
	if not ready() then
		return
	end
	local o, matches = FavoritePrompt.state()
	if favAskedFor == o.fav or not Onboarding.favAsk(o, matches, "lobby") then
		return
	end
	favAskedFor = o.fav
	task.delay(OnbConfig.FAV_LOBBY_DELAY, function()
		-- not over MATCH FOUND, a teleport, or leaving the lobby
		local status = QueueState.status()
		if not ready() or status == "found" or status == "teleporting" then
			favAskedFor = nil -- try again next time back in the lobby
			return
		end
		FavoritePrompt.maybeAsk("lobby")
	end)
end

local function refresh()
	apply()
	tryFavorite()
end

function OnboardingController.init() end

function OnboardingController.start()
	for _, name in
		{
			"DataReady",
			"Matches",
			"Level",
			"OnbSeen",
			"OnbSide",
			"OnbFav",
			"OnbFavDone",
			"Coins",
		}
	do
		StateValues.changed(player, name):Connect(refresh)
	end
	-- the first-unlock callout also follows the owned guns (an unlock ends it for good)
	task.spawn(function()
		local value = player:WaitForChild(PlayerData.GUNS, 30)
		if value and value:IsA("StringValue") then
			value.Changed:Connect(refresh)
			refresh()
		end
	end)
	task.spawn(function()
		local replica = PlayerData.replica(player)
		if replica then
			replica.Changed:Connect(refresh)
			refresh()
		end
	end)
	-- going to an unlocked zone (the Range) clears its NEW callout for good
	player:GetAttributeChangedSignal(PlayZone.ATTRIBUTE):Connect(function()
		for id, zone in ZONE_OF do
			if PlayZone.get(player) == zone and Onboarding.unlocked(id, num("Matches", 0)) then
				markSeen(id)
			end
		end
	end)
	for _, attr in
		{
			"LoadingScreen",
			"LobbyClientReady",
			"DuelLoading",
			"CaseOpeningActive",
			"CaseRevealOpen",
			PlayZone.ATTRIBUTE,
		}
	do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	-- Onboarding_v3 "First move in lobby": the first walk or jump in the lobby before match 1.
	local function watchFirstMove(char: Model)
		if stepSent.moved or num("Matches", 0) > 0 then
			return
		end
		local humanoid = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 10)
		if not (humanoid and humanoid:IsA("Humanoid")) then
			return
		end
		local conns: { RBXScriptConnection } = {}
		local function check()
			if stepSent.moved or num("Matches", 0) > 0 then
				for _, c in conns do
					c:Disconnect()
				end
				table.clear(conns)
				return
			end
			if
				(humanoid.MoveDirection.Magnitude > 0.1 or humanoid.Jump)
				and PlayZone.get(player) == "Lobby" -- (not the practice lane)
				and ready()
			then
				sendStep("moved")
				check()
			end
		end
		table.insert(conns, humanoid:GetPropertyChangedSignal("MoveDirection"):Connect(check))
		table.insert(conns, humanoid:GetPropertyChangedSignal("Jump"):Connect(check))
		table.insert(
			conns,
			char.AncestryChanged:Connect(function()
				if not char:IsDescendantOf(game) then
					for _, c in conns do
						c:Disconnect()
					end
					table.clear(conns)
				end
			end)
		)
	end
	local function watchCharacter(char: Model)
		task.spawn(function()
			if
				char:FindFirstChild("HumanoidRootPart") or char:WaitForChild("HumanoidRootPart", 10)
			then
				refresh()
			end
		end)
		task.spawn(watchFirstMove, char)
	end
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		watchCharacter(player.Character)
	end
	if not game:IsLoaded() then
		task.spawn(function()
			game.Loaded:Wait()
			refresh()
		end)
	end
	-- opening an unlocked menu clears its NEW callout for good (the Locker: the first-unlock callout)
	local holding = false
	Router.onChanged(function(current: string?)
		if StateValues.get(player, "OnbSide") ~= nil then
			-- (both sides alike, whether or not anything pointed here)
			if current == "Locker" then
				sendStep("locker")
			elseif current == "Backpack" then
				sendStep("bag")
			end
			local hold = current ~= nil
				and StateValues.get(player, "OnbSide") == "practice"
				and num("Matches", 0) <= OnbConfig.GUIDE.holdMatches
			if hold ~= holding then
				holding = hold
				LobbyNet.event("OnboardingRequest"):FireServer("hold", hold)
			end
		end
		if current == "Locker" and unlockGun then
			sendStep("opened") -- the offer itself stays until a gun is bought or kept (LockerV3Controller)
		end
		for id, menu in MENU_OF do
			if current == menu then
				markSeen(id)
				apply()
			end
		end
		LobbyHudView.placeBubble()
	end)
	QueueState.onChanged(LobbyHudView.placeBubble)
	StateValues.changed(player, "OnbResetSeq"):Connect(function()
		favAskedFor = nil
		table.clear(seenSent)
		table.clear(stepSent)
		holding = false
		calloutFor = nil
		calloutTextShown = nil
		LobbyHudView.callout(nil, nil)
		LobbyHudView.highlight(nil)
		player:SetAttribute("CaseOpeningActive", nil)
		player:SetAttribute("CaseRevealOpen", nil)
		if Router.current() ~= nil then
			Router.close()
		end
		task.defer(refresh)
	end)
	refresh()
end

return OnboardingController
