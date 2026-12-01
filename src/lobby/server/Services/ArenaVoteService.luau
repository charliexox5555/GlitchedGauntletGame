--!strict
-- The arena's map vote (vault/01 Design/Arena Mode Plan.md §10; owner 2026-11-30: "the map vote should be in the
-- lobby"). Between two matches everybody is in the lobby: ArenaService (the arena's own kit) opens the vote here, every
-- player in the lobby sees it and may vote, and whoever is going is taken in when the map is ready.
--
-- Going (Player attribute `ArenaIn`): whoever played the last match, and anybody who votes. ("in", false) sits out,
-- ("in", true) is in without a vote. Nobody whose duel was found is taken; a search runs on in the arena.
--
-- Remote LobbyNet "ArenaVote" (client -> server): ("vote", option, ballotId) | ("in", boolean, ballotId).
-- Server replies with the player's voter number and ballot id. State: LobbyNet folder attribute `ArenaVote` (JSON): { id, options, endsAt, length, winner?, voters =
-- { { id, portrait, map } } in the order they voted } (nil: no vote). A voter's id is only a number: whose it is stays
-- here, and each player is told theirs.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local OnbConfig = require(ReplicatedStorage.Shared.Config.Onboarding)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local StateValues = require(ReplicatedStorage.Shared.StateValues)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local ArenaVoteService = {}

ArenaVoteService.ATTRIBUTE = "ArenaVote"
ArenaVoteService.IN = "ArenaIn"
ArenaVoteService.HOLD = "GuideHold" -- Player attribute: their seat waits (OnboardingService)

type Voter = { id: number, portrait: number?, map: string }
type Ballot = {
	id: number,
	options: { string },
	endsAt: number,
	length: number,
	winner: string?,
	voters: { Voter },
}

local ACTIONS = { vote = true, ["in"] = true }

local remote = LobbyNet.event("ArenaVote")
local limiter = RateLimit.new(Config.RATE)
local rng = Random.new()
local ballot: Ballot? = nil
local between = false
local numbers: { [string]: number } = {} -- who -> their voter id in this ballot
local nextNumber = 0
local going: { Player } = {} -- in the order they said so

local function publish()
	LobbyNet.folder:SetAttribute(
		ArenaVoteService.ATTRIBUTE,
		if ballot then HttpService:JSONEncode(ballot) else nil
	)
end

local function setIn(player: Player, on: boolean)
	local at = table.find(going, player)
	if on and not at and player.Parent == Players then
		table.insert(going, player)
	elseif not on and at then
		table.remove(going, at)
	end
	if player.Parent == Players then
		player:SetAttribute(ArenaVoteService.IN, if on then true else nil)
	end
end

local function numberOf(who: string): number
	local n = numbers[who]
	if not n then
		nextNumber += 1
		n = nextNumber
		numbers[who] = n
	end
	return n
end

local function accepting(b: Ballot): boolean
	return b.winner == nil and workspace:GetServerTimeNow() < b.endsAt
end

local function cast(who: string, portrait: number?, map: string): boolean
	local b = ballot
	if not b or not accepting(b) or not table.find(b.options, map) then
		return false
	end
	local id = numberOf(who)
	for i, v in b.voters do
		if v.id == id then
			if v.map == map then
				return false
			end
			table.remove(b.voters, i)
			break
		end
	end
	table.insert(b.voters, { id = id, portrait = portrait, map = map })
	publish()
	return true
end

local function drop(who: string)
	local b = ballot
	local id = numbers[who]
	if not b or not accepting(b) or not id then
		return
	end
	for i, v in b.voters do
		if v.id == id then
			table.remove(b.voters, i)
			publish()
			return
		end
	end
end

-- The arena is between two matches (nobody goes in through the door; `join` puts them down for the next one).
function ArenaVoteService.between(): boolean
	return between
end

function ArenaVoteService.join(player: Player)
	if between then
		setIn(player, true)
	end
end

-- Somebody who said no (SIT OUT, or left the arena themselves): their party's leader doesn't take them along for a while.
local declinedAt: { [Player]: number } = {}
function ArenaVoteService.decline(player: Player)
	declinedAt[player] = os.clock()
end

function ArenaVoteService.declined(player: Player): boolean
	return os.clock() - (declinedAt[player] or -math.huge) < Config.PARTY_AGAIN
end

function ArenaVoteService.declinedAfter(player: Player, startedAt: number): boolean
	return (declinedAt[player] or -math.huge) > startedAt
end

function ArenaVoteService.withdraw(player: Player)
	setIn(player, false)
	drop("p" .. player.UserId)
	ArenaVoteService.decline(player)
end

function ArenaVoteService.begin()
	between = true
end

-- `seconds` of voting on `options` (a mode and a map each: ArenaRules.option).
function ArenaVoteService.open(id: number, options: { string }, seconds: number)
	table.clear(numbers)
	nextNumber = 0
	ballot = {
		id = id,
		options = options,
		endsAt = workspace:GetServerTimeNow() + seconds,
		length = seconds,
		winner = nil,
		voters = {},
	}
	publish()
end

-- A vote from a fighter of the arena itself.
function ArenaVoteService.cast(id: number, who: string, portrait: number?, map: string)
	if ballot and ballot.id == id then
		cast(who, portrait, map)
	end
end

-- The vote is over: the map with the most votes (a tie, or no vote: one of those at random), shown to everybody.
function ArenaVoteService.close(): string?
	local b = ballot
	if not b then
		return nil
	end
	if b.winner then
		return b.winner
	end
	local counts: { [string]: number } = {}
	local most = 0
	for _, v in b.voters do
		counts[v.map] = (counts[v.map] or 0) + 1
		most = math.max(most, counts[v.map])
	end
	local best: { string } = {}
	for _, id in b.options do
		if (counts[id] or 0) == most then
			table.insert(best, id)
		end
	end
	local winner = best[rng:NextInteger(1, #best)]
	b.winner = winner
	publish()
	return winner
end

-- In the lobby, and not on the way into a duel (a search runs on in the arena).
local function free(player: Player): boolean
	local status = StateValues.get(player, "QueueStatus")
	return player.Parent == Players
		and PlayZone.get(player) == "Lobby"
		and (status == nil or status == "idle" or status == "searching")
end

function ArenaVoteService.anyGoing(): boolean
	for _, player in going do
		if free(player) then
			return true
		end
	end
	return false
end

-- The vote goes, and with `bring` everybody who is going goes into the arena.
function ArenaVoteService.finish(bring: boolean)
	between = false
	ballot = nil
	publish()
	local list = table.clone(going)
	for _, player in list do
		setIn(player, false)
	end
	if not bring then
		return
	end
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local MatchHost = require(services:WaitForChild("MatchHost") :: ModuleScript) :: any
	local function take(player: Player)
		if free(player) and not MatchHost.joinArena(player) then
			LobbyNet.event("QueueEvent")
				:FireClient(player, { kind = "info", text = "The arena is full" })
		end
	end
	for _, player in list do
		if player:GetAttribute(ArenaVoteService.HOLD) == true then
			-- a new player with a guide's page open (OnboardingService): their seat waits for it
			local declinedBefore = declinedAt[player]
			task.spawn(function()
				local by = os.clock() + OnbConfig.GUIDE.holdMax
				while
					player.Parent == Players
					and player:GetAttribute(ArenaVoteService.HOLD) == true
					and os.clock() < by
				do
					task.wait(0.25)
				end
				if not free(player) or declinedAt[player] ~= declinedBefore then
					return
				end
				if between then
					setIn(player, true)
				else
					take(player)
				end
			end)
		else
			take(player)
		end
	end
end

local function arenaStats(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return require(services:WaitForChild("ArenaStats") :: ModuleScript) :: any
end

local function onRequest(player: Player, actionArg: unknown, arg: unknown, ballotId: unknown)
	if not limiter:allow(player, "ArenaVote") then
		return
	end
	local action = Validate.enum(actionArg, ACTIONS)
	local b = ballot
	if not action or not b or ballotId ~= b.id or not accepting(b) or not free(player) then
		return
	end
	if action == "vote" then
		local map = Validate.string(arg, 48)
		if map and table.find(b.options, map) then
			local who = "p" .. player.UserId
			local changed = cast(who, player.UserId, map)
			remote:FireClient(player, numberOf(who), b.id)
			setIn(player, true)
			if changed then
				arenaStats().voted(player, map)
			end
		end
	elseif typeof(arg) == "boolean" then
		if arg then
			setIn(player, true)
		else
			ArenaVoteService.withdraw(player)
		end
	end
end

function ArenaVoteService.start()
	if not ServerRole.isPublicLobby() then
		return
	end
	publish()
	remote.OnServerEvent:Connect(onRequest)
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		declinedAt[player] = nil
		setIn(player, false)
		drop("p" .. player.UserId)
	end)
end

return ArenaVoteService
