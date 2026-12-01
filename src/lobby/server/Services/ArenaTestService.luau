--!strict
-- The arena's Studio door (vault/01 Design/Arena Mode Plan.md step 1): the ARENA test button (Controllers/
-- ArenaTestController) joins and leaves the arena while the Workspace attribute ArenaTest is on. The remote exists only
-- in Studio; a live server has neither it nor an arena. Step 2 replaces this with the portal and JOIN ARENA.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)

local ArenaVoteService = require(script.Parent.ArenaVoteService)

local ArenaTestService = {}

ArenaTestService.REMOTE = "StudioArenaToggle"

function ArenaTestService.start()
	if not RunService:IsStudio() then
		return
	end
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	local MatchHost = require(services:WaitForChild("MatchHost") :: ModuleScript) :: any
	local lobby = ReplicatedStorage:FindFirstChild("Lobby")
	if not lobby then
		return
	end
	local limiter = RateLimit.new(Config.RATE)
	local remote = Instance.new("RemoteEvent")
	remote.Name = ArenaTestService.REMOTE
	-- no arguments: in from the lobby, out from the arena (MatchHost checks both)
	remote.OnServerEvent:Connect(function(player: Player)
		if
			not limiter:allow(player, "ArenaTravel")
			or workspace:GetAttribute(Config.TEST_ATTRIBUTE) ~= true
		then
			return
		end
		if MatchHost.leaveArena(player) then
			return
		elseif ArenaVoteService.between() then
			ArenaVoteService.join(player) -- the next map is being voted on: in with the others
		else
			MatchHost.joinArena(player)
		end
	end)
	remote.Parent = lobby
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
	end)
end

return ArenaTestService
