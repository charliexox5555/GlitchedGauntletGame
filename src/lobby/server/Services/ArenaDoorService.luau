--!strict
-- The way into the arena (vault/01 Design/Arena Release Build.md §2): JOIN in the PLAY menu (LobbyNet "ArenaDoor", no
-- arguments) and walking into the portal (the part tagged `ArenaPortal`, §8). Between two matches both put you down for
-- the next one (ArenaVoteService); while one runs they take you in. A party's leader takes the members in the lobby
-- along. Going home is the arena's own remote (ArenaService "Leave").
--
-- What runs in there (ArenaService publishes it here): attributes ArenaState ("live" | "vote" | "load"), ArenaMode
-- (Config/Arena MODES id), ArenaMap (map id), ArenaMapName, ArenaCount (everybody fighting; nil: nobody in yet),
-- ArenaEndsAt (server time) on the LobbyRemotes folder and on the portal's part.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config.Arena)
local Health = require(ReplicatedStorage.Shared.Health)
local LobbyNet = require(ReplicatedStorage.Lobby.LobbyNet)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)
local RateLimit = require(ReplicatedStorage.Shared.Util.RateLimit)
local Release = require(ReplicatedStorage.Shared.Config.Release)
local ServerRole = require(ReplicatedStorage.Shared.ServerRole)
local StateValues = require(ReplicatedStorage.Shared.StateValues)

local Parties = require(script.Parent.Parent.Matchmaking.Parties)
local ArenaVoteService = require(script.Parent.ArenaVoteService)
local Telemetry = require(script.Parent.Parent.Telemetry)

local ArenaDoorService = {}

ArenaDoorService.PORTAL_TAG = "ArenaPortal"

export type Info = {
	ArenaState: string,
	ArenaMode: string,
	ArenaMap: string,
	ArenaMapName: string,
	ArenaCount: number?,
	ArenaEndsAt: number,
}

local PORTAL_AGAIN = 2 -- seconds before the portal takes the same person again
local PORTAL_REACH = 12 -- studs from its box a body may be when its touch arrives
local NAMES = { "ArenaState", "ArenaMode", "ArenaMap", "ArenaMapName", "ArenaCount", "ArenaEndsAt" }

local remote = LobbyNet.event("ArenaDoor")
local limiter = RateLimit.new(Config.RATE)
local portalAt: { [Player]: number } = {}
local takenAt: { [Player]: number } = {} -- when a party's leader last took them along
local watched: { [Instance]: RBXScriptConnection } = {}
local now: Info? = nil
local entered: { (player: Player, how: string) -> () } = {}

local function matchHost(): any
	local services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
	return require(services:WaitForChild("MatchHost") :: ModuleScript) :: any
end

local function open(): boolean
	return Release.ARENA_OPEN and ServerRole.isPublicLobby()
end

-- Close the opening on the installed portal. Older places can still use their saved cage.
local function sealPortal(door: Instance)
	if
		not door:IsA("BasePart")
		or not door:IsDescendantOf(workspace)
		or door:FindFirstChild("ArenaSeal")
	then
		return
	end
	local seal = Instance.new("Part")
	seal.Name = "ArenaSeal"
	seal.Size = door.Size
	seal.CFrame = door.CFrame
	seal.Anchored = true
	seal.CanTouch = false
	seal.Material = Enum.Material.Metal
	seal.Color = Config.CLOSED_PORTAL_COLOR
	seal.Parent = door
end

local function stamp(target: Instance)
	for _, name in NAMES do
		target:SetAttribute(name, if now then (now :: any)[name] else nil)
	end
end

-- What the arena is doing now (ArenaService).
function ArenaDoorService.show(info: Info)
	local old = now
	if old then
		local same = true
		for _, name in NAMES do
			if (old :: any)[name] ~= (info :: any)[name] then
				same = false
				break
			end
		end
		if same then
			return
		end
	end
	now = info
	stamp(LobbyNet.folder)
	for _, part in CollectionService:GetTagged(ArenaDoorService.PORTAL_TAG) do
		stamp(part)
	end
end

function ArenaDoorService.info(): Info?
	return now
end

-- fn(player, how) for everybody who asked their way in ("play", "portal", "party", "first").
function ArenaDoorService.onEntered(fn: (player: Player, how: string) -> ())
	table.insert(entered, fn)
end

local function tell(player: Player, text: string)
	LobbyNet.event("QueueEvent"):FireClient(player, { kind = "info", text = text })
end

-- In the lobby, and not on the way into a duel.
local function free(player: Player): boolean
	local status = StateValues.get(player, "QueueStatus")
	return player.Parent == Players
		and PlayZone.get(player) == "Lobby"
		and (status == nil or status == "idle" or status == "searching")
end

-- One person: in now, or down for the next match. False: not now.
function ArenaDoorService.enter(player: Player, how: string): boolean
	if not open() or not free(player) then
		return false
	elseif ArenaVoteService.between() and player:GetAttribute(ArenaVoteService.IN) == true then
		return true -- (down for the next one already)
	end
	local ok = true
	if ArenaVoteService.between() then
		ArenaVoteService.join(player)
	else
		ok = matchHost().joinArena(player)
		if not ok and how ~= "first" then
			tell(player, "The arena is full")
		end
	end
	if ok then
		Telemetry.arena(player, "offered", how)
		if how == "portal" then
			Telemetry.event(
				player,
				"PortalEntered",
				1,
				if ArenaVoteService.between() then "vote" else "live"
			)
		end
		for _, fn in entered do
			task.spawn(fn, player, how)
		end
	end
	return ok
end

local function enterWithParty(player: Player, how: string)
	if not ArenaDoorService.enter(player, how) then
		return
	end
	if Parties.leader(player) ~= player then
		return
	end
	for _, member in Parties.members(player) do
		if
			member ~= player
			and free(member)
			and not ArenaVoteService.declined(member)
			and os.clock() - (takenAt[member] or -math.huge) >= Config.PARTY_AGAIN
			and member:GetAttribute(ArenaVoteService.IN) ~= true
		then
			takenAt[member] = os.clock()
			tell(member, `{string.upper(player.DisplayName)} took you into the arena`)
			ArenaDoorService.enter(member, "party")
		end
	end
end

local function onRequest(player: Player, ...: unknown)
	if limiter:allow(player, "ArenaTravel") and select("#", ...) == 0 then
		Telemetry.event(player, "PlayMenu", 1, "join")
		enterWithParty(player, "play")
	end
end

local function near(part: BasePart, at: Vector3): boolean
	local rel = part.CFrame:PointToObjectSpace(at)
	local half = part.Size / 2
	local out = Vector3.new(
		math.max(math.abs(rel.X) - half.X, 0),
		math.max(math.abs(rel.Y) - half.Y, 0),
		math.max(math.abs(rel.Z) - half.Z, 0)
	)
	return out.Magnitude <= PORTAL_REACH
end

local function onTouched(part: BasePart, hit: BasePart)
	local body = hit:FindFirstAncestorOfClass("Model")
	local player = body and Players:GetPlayerFromCharacter(body)
	if not player or not body or PlayZone.get(player) ~= "Lobby" then
		return
	end
	local root = body:FindFirstChild("HumanoidRootPart")
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if
		not root
		or not root:IsA("BasePart")
		or not humanoid
		or not Health.isAlive(humanoid)
		or not near(part, root.Position)
		or os.clock() - (portalAt[player] or -math.huge) < PORTAL_AGAIN
	then
		return
	end
	portalAt[player] = os.clock()
	enterWithParty(player, "portal")
end

local function watchPortal(part: Instance)
	if not part:IsA("BasePart") or watched[part] then
		return
	end
	stamp(part)
	watched[part] = part.Touched:Connect(function(hit: BasePart)
		onTouched(part, hit)
	end)
end

function ArenaDoorService.start()
	LobbyNet.folder:SetAttribute("ArenaOpen", open())
	if not open() then
		if ServerRole.isLobby() and not ServerRole.isPublicLobby() then
			local portals = CollectionService:GetTagged(ArenaDoorService.PORTAL_TAG)
			for _, door in portals do
				sealPortal(door)
			end
			if #portals == 0 then
				local cage = ServerStorage:FindFirstChild("DuelsCage")
				if cage then
					cage:Clone().Parent = workspace
				end
			end
			CollectionService:GetInstanceAddedSignal(ArenaDoorService.PORTAL_TAG)
				:Connect(sealPortal)
		end
		return
	end
	remote.OnServerEvent:Connect(onRequest)
	CollectionService:GetInstanceAddedSignal(ArenaDoorService.PORTAL_TAG):Connect(watchPortal)
	CollectionService:GetInstanceRemovedSignal(ArenaDoorService.PORTAL_TAG):Connect(function(part)
		local c = watched[part]
		if c then
			c:Disconnect()
			watched[part] = nil
		end
	end)
	for _, part in CollectionService:GetTagged(ArenaDoorService.PORTAL_TAG) do
		watchPortal(part)
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		limiter:forget(player)
		portalAt[player] = nil
		takenAt[player] = nil
	end)
end

return ArenaDoorService
