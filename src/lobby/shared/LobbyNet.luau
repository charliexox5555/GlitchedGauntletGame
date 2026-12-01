--!strict
-- Lobby remotes, in their own ReplicatedStorage folder ("LobbyRemotes") so they
-- never clash with Shared/Net's match "Remotes". The server creates them; clients wait.
--
-- QueueRequest (client -> server): ("join", mode) | ("leave")
-- QueueEvent (server -> one client): a one-shot moment (QueueEventPayload below)
-- PartyRequest (client -> server): ("invite", userId) | ("accept", userId) |
--   ("decline", userId) | ("leave")
-- PartyEvent (server -> one client): PartyEventPayload below
-- LockerRequest (client -> server): ("equip", gunId, line) | ("title", name or "") (Services/LockerService)
-- LockerModRequest: (modId, equipped) -> client (saved), with state in LockerMods
-- LockerGunRequest: ("unlock" | "equip", gunId) -> client (action, gunId, ok, reason?), state in LockerGuns
-- ShopRequest (client -> server): ("buyCase", caseId) | ("openCase", itemId, count?, requestId?) |
--   ("buyDaily", slot) | ("devCoins") |
--   ("devSkins") (Services/ShopService)
-- ShopEvent (server -> one client): ShopEventPayload below
-- SettingsRequest (client -> server): ("save", values) (Services/SettingsService;
--   the saved values come back in the player's "Settings" StringValue)
-- StreakSave (client -> server): ("buy", price) (Services/StreakSaveService; price = the one
--   the popup showed, so a price change never charges more than was shown)
-- ProgressEvent (server -> one client): ProgressEventPayload below (Services/ProgressionService,
--   StreakSaveService)
-- TaskEvent (server -> one client): TaskEventPayload below (Services/TaskService): tasks the player just
--   finished, for the toast. The Path itself is the player's "Tasks" StringValue (Shared/PlayerData).
--
-- Live state is on attributes the server owns:
--   Player:  QueueStatus ("idle" | "searching" | "found" | "teleporting"),
--            QueueMode, QueueSince / QueueStartsAt (workspace:GetServerTimeNow())
--   LobbyRemotes folder: Queued1v1 / Queued2v2 / Queued3v3 (players searching per mode;
--            world signs can read these too)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type QueueEventPayload = {
	kind: "found" | "failed" | "studio" | "info",
	mode: string?,
	teams: { { number } }?, -- userIds per team ("found")
	teamSize: number?,
	startsAt: number?, -- server time of the teleport ("found")
	text: string?, -- "failed" / "info" message
	payload: string?, -- "studio": the TeleportData JSON it would send
}

export type PartyEventPayload = {
	kind: "invite" | "info",
	from: number?, -- "invite": the inviter's userId
	expiresIn: number?, -- "invite": seconds it stays open
	text: string?, -- "info": a short message
}

-- A skin (gun, line), a power (power = Config/Mods id), or a charm (charm = Config/Charms id).
export type CaseReward = {
	gun: string,
	line: string,
	tier: string,
	name: string,
	power: string?,
	charm: string?,
	copies: number?,
	-- a goodie bag's prize (Lobby/GoodieBags): coins or Tickets paid, or the Backpack item it added
	coins: number?,
	tickets: number?,
	item: string?,
}

export type ShopEventPayload = {
	openRequest: number?, -- Backpack case-opening response, including failures
	results: { CaseReward }?, -- one entry per skin granted, in opening order
	ticketsBack: number?,
	kind: "bought" | "opened" | "refunded" | "coins" | "skin" | "robux" | "free" | "failed", -- "skin": a daily shop skin; "robux": a Robux purchase granted; "free": the free daily skin
	item: string?, -- "bought" / "opened": the Config/Inventory item id
	count: number?, -- bought/opened case count, or Tickets returned when refunded
	gun: string?, -- "opened" / "skin": the skin's gun (Config/Weapons id)
	line: string?, -- "opened": the skin line
	tier: string?, -- "opened": Config/Skins tier id
	text: string?, -- the item's name, or a short message
	product: number?, -- "robux": the Config/Products id granted (the YOU GOT popup)
	crate: number?, -- "robux" bundle: the Config/Crates look its opening throws (with `results`)
}

export type ProgressEventPayload = {
	kind: "gain" | "saved" | "failed",
	xp: number?, -- "gain": XP this match gave
	levelFrom: number?,
	levelTo: number?,
	streakFrom: number?,
	streakTo: number?,
	lostOffer: number?, -- "gain": a lost streak now on offer
	coins: number?, -- "gain": match coins paid (Config/Economy.MATCH_COINS)
	text: string?, -- "failed": why
}

-- RobuxRequest (client -> server): ("pack", n) | ("bundle", id) | ("item", id, i) | ("daily", slot)
--   | ("starter") | ("case", caseId, 1|3) | ("season") | ("seasonSkip")
--   (Services/RobuxService; answers on ShopEvent)
-- LoginClaim (client -> server): no arguments (Services/LoginRewardService)
-- HubRequest (client -> server): no arguments; "To Hub" in a hosted server (Services/HubService)
-- SkinRequest (client -> server): ({ { line, gun } }) gun skins delivered on demand (Services/SkinStoreService)
-- OnboardingRequest (client -> server): ("favAsked", favorited) | ("seen", bit)
--   (Services/OnboardingService; new-player favorite asks and HUD NEW pops)
-- LoginEvent (server -> one client): LoginEventPayload
-- SeasonRequest (client -> server): ("claim", tier, "free"|"premium") | ("claimAll")
--   (Services/SeasonService; the pass state itself is the player's "Season" StringValue)
-- SeasonEvent (server -> one client): SeasonEventPayload
export type SeasonEventPayload = {
	kind: "claimed" | "failed",
	-- "claimed": every reward paid, in order (names as SeasonCatalog shows them)
	-- (a skin also carries its gun and line, and every reward its tier and track: the pass
	-- lands a random-gun tile's reel on the rolled gun)
	rewards: {
		{
			kind: string,
			name: string,
			amount: number?,
			gun: string?,
			line: string?,
			tier: number?,
			track: string?,
		}
	}?,
	text: string?, -- "failed": why
	all: boolean?, -- "claimed" by CLAIM ALL or the season-end payout: one summary toast
	ended: boolean?, -- "claimed" by the season-end payout (Services/SeasonService)
}
export type TaskEventPayload = {
	done: { { id: string, text: string, coins: number } }, -- tasks finished, in order
	coins: number, -- every coin the change paid (tasks, part and set bonuses)
	tickets: number,
	parts: number, -- parts finished
	sets: { string }, -- sets finished (Config/Tasks ids)
	title: string?,
}

-- GroupRewardClaim (client -> server): no arguments (Services/GroupRewardService: the one-time
--   Free Rewards gift for joining the group)
-- GroupRewardEvent (server -> one client): GroupRewardEventPayload
export type GroupRewardEventPayload = {
	kind: "claimed" | "failed" | "notMember",
	coins: number?, -- "claimed"
	item: string?, -- "claimed": a Config/Inventory item id
	text: string?, -- "failed"
}

export type LoginEventPayload = {
	kind: "claimed" | "failed",
	step: number?, -- "claimed": the step (1..7) just claimed
	coins: number?, -- "claimed": what it gave
	tickets: number?,
	item: string?, -- a Config/Inventory item id
	text: string?, -- "failed": why
}

-- CaseShow (server -> nearby players): play the opening at the opener
export type CaseShowPayload = {
	userId: number, -- the opener
	crate: number, -- Config/Inventory tier of the case (the crate's colours)
	count: number, -- includes cases that returned Tickets
	results: { CaseReward },
}

-- RewardEvent: from = Config/RewardSources id; the gain in coins and Tickets (0 or more).
export type RewardEventPayload = { from: string, coins: number, tickets: number }

export type AdminEventPayload = {
	ok: boolean,
	action: string,
	targetUserId: number,
	text: string,
}

local FOLDER_NAME = "LobbyRemotes"
local EVENTS = {
	"QueueRequest",
	"QueueEvent",
	"PartyRequest",
	"PartyEvent",
	"LockerRequest",
	"LockerModRequest",
	"LockerGunRequest",
	"ShopRequest",
	"ShopEvent",
	"CaseShow",
	"SettingsRequest",
	"StreakSave",
	"ProgressEvent",
	"LoginClaim",
	"LoginEvent",
	"RobuxRequest",
	"OnboardingRequest",
	"AdminRequest",
	"AdminEvent",
	"SkinRequest",
	"HubRequest",
	"RangeTravel", -- no payload: to the range from the lobby, or back (LobbyServer RangeService)
	"RangeTargetEvent", -- server -> the shooter only: one of their air targets broke (LobbyServer Range/RangeTargets)
	"TaskEvent", -- server -> one client: tasks they just finished (LobbyServer Services/TaskService)
	"RewardEvent", -- server -> one client: where a gain came from (RewardEventPayload; PlayerDataService.transact)
	"SeasonRequest", -- client -> server: season pass claims (LobbyServer Services/SeasonService)
	"SeasonEvent", -- server -> one client: what a claim paid, or why it failed
	"GroupRewardClaim", -- client -> server: claim the Free Rewards gift (LobbyServer Services/GroupRewardService)
	"ArenaDoor", -- client -> server, no payload: into the arena (LobbyServer Services/ArenaDoorService)
	"ArenaVote", -- client -> server: ("vote", option) | ("in", boolean); back: your voter number (LobbyServer Services/ArenaVoteService)
	"GroupRewardEvent", -- server -> one client: what the gift paid, or why not
}

local folder: Instance
if RunService:IsServer() then
	-- Reuse a folder that already exists (a second require must never swap the
	-- live remotes out from under the running handlers).
	local f = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if not f then
		f = Instance.new("Folder")
		f.Name = FOLDER_NAME
		f.Parent = ReplicatedStorage
	end
	for _, name in EVENTS do
		if not f:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = f
		end
	end
	folder = f
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

local LobbyNet = {}

LobbyNet.folder = folder

function LobbyNet.event(name: string): RemoteEvent
	local r = folder:WaitForChild(name)
	assert(r:IsA("RemoteEvent"), name .. " is not a RemoteEvent")
	return r
end

function LobbyNet.countAttribute(mode: string): string
	return "Queued" .. mode
end

return LobbyNet
