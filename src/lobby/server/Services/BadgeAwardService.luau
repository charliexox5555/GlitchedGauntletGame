--!strict
-- Roblox badges (Config/Badges), lobby and match servers. Most come straight from the save whenever it changes, so
-- players who earned one before badges existed get it on their next join: joined, practice duel done, a match won,
-- Season 1 Premium. `award` is for the ones only a moment knows (a Glitched win, a practice replay).
-- A badge is never worth a game action: every call is protected, tried a few times, and dropped. No remotes.
-- Studio awards nothing; Workspace attribute TelemetryLog = true prints what would be.

local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Badges = require(ReplicatedStorage.Shared.Config.Badges)
local PlayerDataService = require(script.Parent.PlayerDataService)
local Season = require(ReplicatedStorage.Shared.Config.Season)

local BadgeAwardService = {}

local RETRY_AFTER = { 4, 20 }

-- settled this session: awarded, already owned, or given up
local settled: { [Player]: { [string]: boolean } } = {}

function BadgeAwardService.award(player: Player, key: string)
	local badge = Badges[key]
	if not badge or player.Parent ~= Players or player.UserId <= 0 then
		return
	end
	local mine = settled[player]
	if not mine then
		mine = {}
		settled[player] = mine
	end
	if mine[key] then
		return
	end
	mine[key] = true
	if RunService:IsStudio() then
		if workspace:GetAttribute("TelemetryLog") == true then
			print(`[Badges] {key} ("{badge.name}") for {player.UserId}`)
		end
		return
	end
	if badge.id <= 0 then
		return
	end
	task.spawn(function()
		for attempt = 0, #RETRY_AFTER do
			if attempt > 0 then
				task.wait(RETRY_AFTER[attempt])
			end
			if player.Parent ~= Players then
				return
			end
			local ok, owned = pcall(function(): boolean
				return (BadgeService :: any):UserHasBadgeAsync(player.UserId, badge.id)
			end)
			if ok and owned then
				return
			end
			local awarded, result = pcall(function(): boolean
				return (BadgeService :: any):AwardBadgeAsync(player.UserId, badge.id)
			end)
			if awarded and result then
				return
			end
			if attempt == #RETRY_AFTER then
				warn(`[Badges] {key} not awarded to {player.UserId}: {result}`)
			end
		end
	end)
end

-- What the save already proves.
local function check(player: Player)
	local data = PlayerDataService.get(player)
	if not data then
		return
	end
	BadgeAwardService.award(player, "Welcome")
	if data.onb.lesson == "done" then
		BadgeAwardService.award(player, "Practice")
	end
	if data.prog.wins >= 1 then
		BadgeAwardService.award(player, "FirstWin")
	end
	if Season.ID == 1 and data.season.premium == true then
		BadgeAwardService.award(player, "Season1")
	end
end

function BadgeAwardService.start()
	PlayerDataService.changed:Connect(check)
	for _, player in Players:GetPlayers() do
		task.spawn(check, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		settled[player] = nil
	end)
end

return BadgeAwardService
