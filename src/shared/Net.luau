--!strict
-- Every RemoteEvent in one place. The server creates them (first require on
-- the server); clients wait for them. Payload shapes live in Types.luau.
--
-- Client -> server: Equip, Fire, Reload, PickWeapon (Studio / test mode), Aim (unreliable)
-- Server -> client: WeaponState, HitConfirm, Damaged, Killed, ShotFx (unreliable)
-- WeaponState also accepts a payload-free request for the sender's current snapshot.
-- Mods (ModService): ModHold, ModUse, ModSteer, ModRecall, ModTrigger (client -> server), ModFx (server -> clients),
-- ModReveal (server -> the caster's team only)
-- Dev test panel (DevModService; Studio, test mode or the owner): DevMod (client -> server)
-- Match (DraftService): DraftPick (client -> server), DraftOffer (server -> one client)
-- Spectating (SpectateService): Spectate (client -> server); SpectateFeed (server -> spectators, Weapon/Damage); LookStream: Look (unreliable, client -> server), LookRelay (unreliable, server -> spectators)
-- Final-kill replay (MatchService): Replay (server -> all clients)
-- Match end (MatchEndService): MatchChoice (client -> server), results in MatchState
-- Map vote (MapVoteService): MapVote (client -> server)
-- Device marks (DeviceService): Device (client -> server)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RELIABLE = {
	"Equip",
	"Fire",
	"Reload",
	"PickWeapon",
	"WeaponState",
	"HitConfirm",
	"Damaged",
	"Killed",
	"ModHold",
	"ModUse",
	"ModSteer",
	"ModRecall",
	"ModTrigger", -- a second press on a Mod already out (Roller's Remote; client -> server)
	"ModFx",
	"ModSim", -- Server Authority off: a client's own predicted Dash / Updraft events (client -> server)
	"ModSimFx", -- ... relayed to every other client (server -> clients): what to draw
	"ModReveal",
	"DevMod",
	"DraftPick",
	"DraftOffer",
	"Spectate",
	"SpectateFeed", -- Weapon/Damage: the watched fighter's hits and hurts, to their spectators only
	"Replay",
	"Scoreboard", -- StatsService: client asks (no args), server answers that client
	"CombatReport", -- StatsService: your damage vs your killer, on death
	"MatchChoice",
	"MatchReady",
	"BodyReady", -- client: its own fighter is on its screen with floor under it (MatchService waits for it)
	"MapVote",
	"Device",
	"Lesson", -- the practice lane: "Skip" (client -> server, LessonService)
	"Arena", -- the arena (ArenaService): "Ready" | "Sync" | "Leave" | "Vote" (client -> server); "Table" | "Down" | "KillHeal" (server -> its players)
}
-- Look: a fighter's aim timeline (client -> server); LookRelay: relayed only
-- to that fighter's spectators (server -> client). Services/LookStream.
local UNRELIABLE = { "Aim", "ShotFx", "GlassShatter", "Look", "LookRelay" }

-- Skin preview remote: the match place, in Studio or with Config/SkinPreview LIVE
-- (keep in step with shared/SkinPreview.allowed).
local SkinPreviewConfig = require(script.Parent.Config.SkinPreview)
if
	SkinPreviewConfig.supportsPlace(game.PlaceId)
	and (RunService:IsStudio() or SkinPreviewConfig.LIVE)
then
	table.insert(RELIABLE, SkinPreviewConfig.REMOTE)
end

local FOLDER_NAME = "Remotes"

local folder: Instance
if RunService:IsServer() then
	-- Reuse a folder that already exists, like LobbyNet: a second require (a Studio MCP or command-bar
	-- require) used to destroy the live remotes out from under the running handlers. A remote of the
	-- wrong class (a stale saved copy) is replaced.
	local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		f.Parent = ReplicatedStorage
	end
	local function ensure(name: string, className: string)
		local r = (f :: Instance):FindFirstChild(name)
		if r and r.ClassName == className then
			return
		end
		if r then
			r:Destroy()
		end
		local made = Instance.new(className)
		made.Name = name
		made.Parent = f
	end
	for _, name in RELIABLE do
		ensure(name, "RemoteEvent")
	end
	for _, name in UNRELIABLE do
		ensure(name, "UnreliableRemoteEvent")
	end
	folder = f
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

local Net = {}

function Net.event(name: string): RemoteEvent
	local r = folder:WaitForChild(name)
	assert(r:IsA("RemoteEvent"), name .. " is not a RemoteEvent")
	return r
end

function Net.unreliable(name: string): UnreliableRemoteEvent
	local r = folder:WaitForChild(name)
	assert(r:IsA("UnreliableRemoteEvent"), name .. " is not an UnreliableRemoteEvent")
	return r
end

return Net
