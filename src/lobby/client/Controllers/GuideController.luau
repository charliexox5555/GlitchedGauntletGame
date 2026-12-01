--!strict
-- A new player's two guided moments in the lobby (owner 2026-11-29: "make it more clear what to do"), drawn by
-- Util/Spotlight on the real buttons:
--   the first gun   Locker button → the unlock card (UNLOCK or KEEP) → the gun in the loadout → the X → PLAY
--   the free pack   Backpack button → the pack → OPEN
-- It only watches the same server-published state as OnboardingController (the first gun offer, the held pack) and the
-- screens themselves; it never presses, buys or saves anything. Tapping the dark part ends that step for the session.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local Onboarding = require(ReplicatedStorage.Shared.Onboarding)
local PlayerData = require(ReplicatedStorage.Shared.PlayerData)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Weapons = require(ReplicatedStorage.Shared.Config.Weapons)
local LobbyHudView = require(script.Parent.Parent.Util.LobbyHudView)
local QueueState = require(script.Parent.Parent.Util.QueueState)
local Router = require(script.Parent.Parent.Util.Router)
local Spotlight = require(script.Parent.Parent.Util.Spotlight)

local GuideController = {}

local player = Players.LocalPlayer
local POLL = 0.1
local MENU_SETTLE = 0.9 -- a menu's own entrance plays first
local EQUIPPED_TIME = 2.6 -- how long "in your loadout" shows
local PACK_UNTIL = 5 -- matches played: the pack guide is for a player's first pack only

local shownSent = false
local dismissed: { [string]: boolean } = {}
local lastOffer: string? = nil -- the gun the offer points at
local bought: string? = nil -- it was unlocked this session...
local boughtAt = 0 -- os.clock
local menuSince = 0
local menuSeen: string? = nil
local tagCovered = false
local bubbleHidden = false

local function num(name: string, default: number): number
	local v = StateValues.get(player, name)
	return if typeof(v) == "number" and v == v then v else default
end

local function path(...: string): GuiObject?
	local at: Instance? = player:FindFirstChildOfClass("PlayerGui")
	for _, name in { ... } do
		at = at and at:FindFirstChild(name)
	end
	return if at and at:IsA("GuiObject") then at else nil
end

local function gunName(id: string): string
	local w = Weapons.get(id)
	return if w then w.displayName else id
end

-- In the lobby with nothing loading, opening or starting.
local function calm(): boolean
	local status = QueueState.status()
	return StateValues.get(player, "DataReady") == true
		and player:GetAttribute("LobbyClientReady") == true
		and player:GetAttribute("LoadingScreen") == false
		and player:GetAttribute("DuelLoading") ~= true
		and player:GetAttribute("CaseOpeningActive") ~= true
		and player:GetAttribute("CaseRevealOpen") ~= true
		and PlayZone.get(player) == "Lobby"
		and status ~= "found"
		and status ~= "teleporting"
end

local function offer(): string?
	return Onboarding.firstUnlock(
		num("Matches", 0),
		num("OnbSeen", 0),
		PlayerData.guns(player).owned,
		PlayerData.coins(player)
	)
end

local function packs(): number
	return PlayerData.items(player)[OnbConfig.PACK_GIFT.item] or 0
end

local function guidePack(): boolean
	local matches = num("Matches", 0)
	return matches >= OnbConfig.PACK_GIFT.afterMatches and matches < PACK_UNTIL
end

local function visible(o: GuiObject?): boolean
	return o ~= nil and o.Visible
end

local function spec(
	key: string,
	target: () -> GuiObject?,
	title: string,
	sub: string
): Spotlight.Spec?
	if dismissed[key] then
		return nil
	end
	if not shownSent then
		shownSent = true
		LobbyNet.event("OnboardingRequest"):FireServer("step", "gshown")
	end
	return {
		key = key,
		target = target,
		title = title,
		sub = sub,
		onDismiss = function()
			dismissed[key] = true
			LobbyNet.event("OnboardingRequest"):FireServer("step", "gskip")
			Spotlight.set(nil)
		end,
	}
end

local function pick(): Spotlight.Spec?
	if not calm() or not Onboarding.guided(StateValues.get(player, "OnbSide")) then
		return nil
	end
	local menu = Router.current()
	local settled = os.clock() - menuSince >= MENU_SETTLE
	local gun = offer()
	local won = bought

	if menu == nil and settled and QueueState.status() ~= "searching" then
		if gun then
			return spec("locker", function()
				return path("LobbyBar", "Bottom", "Locker")
			end, "NEW GUN READY", "Open your Locker")
		elseif won then
			return spec("play", function()
				return path("LobbyBar", "Bottom", "Play")
			end, `{string.upper(gunName(won))} EQUIPPED`, "Take it into your next match")
		elseif packs() > 0 and guidePack() then
			return spec("backpack", function()
				return path("LobbyBar", "Bottom", "Backpack")
			end, "FREE POWER PACK", "Open your Backpack")
		end
	elseif menu == "Locker" and settled then
		if visible(path("LockerV3", "Confirm")) then
			return nil -- the confirm window has the screen
		end
		if gun then
			local card = path("LockerV3", "Right", "Stack", "GunLocked", "Unlock")
			return spec(
				"unlock",
				function()
					return card
				end,
				`UNLOCK THE {string.upper(gunName(gun))}`,
				`{Loadout.PRICES[gun] or 0} coins, yours forever. Or keep your {gunName(
					PlayerData.guns(player).primary
				)}`
			)
		elseif won then
			if os.clock() - boughtAt < EQUIPPED_TIME then
				return spec("equipped", function()
					return path("LockerV3", "Left", "Guns", "Loadout", "Primary")
				end, `{string.upper(gunName(won))} EQUIPPED`, "In your hands from round 1")
			end
			return spec("close", function()
				return path("LockerV3", "TopRight", "Close")
			end, "ALL SET", "Close the Locker and play")
		end
	elseif menu == "Backpack" and settled then
		if visible(path("Backpack", "Canvas", "Reveal")) then
			return nil -- the new power's own panel says it all
		elseif packs() > 0 and guidePack() then
			local panel = path("Backpack", "Canvas", "ItemPanel")
			if visible(panel) then
				return spec("open", function()
					return path("Backpack", "Canvas", "ItemPanel", "Open")
				end, "OPEN IT", "You get a new power")
			end
			return spec("pack", function()
				local grid = path("Backpack", "Canvas", "Grid")
				local cell = grid and grid:FindFirstChild("Item_" .. OnbConfig.PACK_GIFT.item, true)
				return if cell and cell:IsA("GuiObject") then cell else nil
			end, "YOUR POWER PACK", "Pick it")
		end
	end
	return nil
end

function GuideController.init() end

function GuideController.start()
	StateValues.changed(player, "OnbResetSeq"):Connect(function()
		table.clear(dismissed)
		bought, lastOffer = nil, nil
	end)
	while true do
		local menu = Router.current()
		if menu ~= menuSeen then
			menuSeen = menu
			menuSince = os.clock()
		end
		if StateValues.get(player, "DataReady") == true then
			local gun = offer()
			if gun then
				lastOffer = gun
				bought = nil
			elseif lastOffer then
				-- the offer ended: bought and on, or kept
				local guns = PlayerData.guns(player)
				if guns.owned[lastOffer] then
					bought, boughtAt = lastOffer, os.clock()
				end
				lastOffer = nil
			end
			if bought and QueueState.status() == "searching" then
				bought = nil -- they're on their way
			end
			local now = pick()
			Spotlight.set(now)
			-- ...and for the bubble over PLAY
			local onPlay = now ~= nil and now.key == "play"
			local bubble = path("LobbyBar", "Bottom", "PlayBubble")
			if bubble and onPlay then
				bubble.Visible = false
			elseif bubbleHidden then
				LobbyHudView.placeBubble()
			end
			bubbleHidden = onPlay
			-- the spotlight's words stand in for the bar's own tag while it is on that button
			local tag = path("LobbyBar", "Bottom", "Callout")
			local cover = now ~= nil and (now.key == "locker" or now.key == "backpack")
			if tag and cover ~= tagCovered then
				tagCovered = cover
				tag:SetAttribute("Covered", cover or nil)
			end
		end
		task.wait(POLL)
	end
end

return GuideController
