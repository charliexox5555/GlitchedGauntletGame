--!strict
-- The arena as this client knows it (server: Services/ArenaService): whether we are in it, its MatchState field and the
-- table the server sends (best first). Draws nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArenaRules = require(ReplicatedStorage.Shared.ArenaRules)
local Config = require(ReplicatedStorage.Shared.Config.Arena)
local MatchState = require(ReplicatedStorage.Shared.MatchState)
local Net = require(ReplicatedStorage.Shared.Net)
local PlayZone = require(ReplicatedStorage.Shared.PlayZone)

local ArenaState = {}

export type Row = {
	id: string,
	name: string,
	userId: number?,
	portrait: number?,
	level: number,
	kills: number,
	deaths: number,
	assists: number,
	alive: boolean,
	weapon: string?,
	kit: { string },
	place: number?,
	side: number?, -- 1 or 2 in a team match
}

export type State = {
	id: number,
	mode: string,
	score: { number }?, -- the two sides' totals (team match)
	winner: number?, -- the side that won, once it is over (0: nobody)
	stage: number,
	of: number,
	map: string,
	part: string?,
	partEnds: number,
	results: { Row }?,
	options: { string }?,
}

local player = Players.LocalPlayer
local rows: { Row } = {}
local changed = Instance.new("BindableEvent")
ArenaState.changed = changed.Event

-- (its match id never changes, so this holds before any of its state has arrived)
function ArenaState.on(): boolean
	return PlayZone.matchId(player) == Config.ID
end

function ArenaState.get(): State?
	local s = MatchState.get("Arena")
	return if typeof(s) == "table" and typeof(s.stage) == "number" then s :: any else nil
end

function ArenaState.rows(): { Row }
	return rows
end

function ArenaState.myId(): string
	return "p" .. player.UserId
end

function ArenaState.teams(): boolean
	local s = ArenaState.get()
	return s ~= nil and s.mode == "tdm"
end

-- My side in a team match (nil: not in one).
function ArenaState.mySide(): number?
	local me = ArenaState.myId()
	for _, row in rows do
		if row.id == me then
			return row.side
		end
	end
	return nil
end

-- Whoever wears the crown (a team match has none).
function ArenaState.leader(): string?
	if ArenaState.teams() then
		return nil
	end
	return ArenaRules.leader(rows)
end

function ArenaState.map(id: string): Config.MapEntry?
	for _, m in Config.MAPS do
		if m.id == id then
			return m
		end
	end
	return nil
end

-- The loaded map's model on this client.
function ArenaState.model(): Model?
	local matches = workspace:FindFirstChild("Matches")
	local world = matches and matches:FindFirstChild(Config.ID)
	if world then
		for _, child in world:GetChildren() do
			if child:IsA("Model") and child:GetAttribute("MapId") ~= nil then
				return child
			end
		end
	end
	return nil
end

local listening = false
function ArenaState.listen()
	if listening then
		return
	end
	listening = true
	Net.event("Arena").OnClientEvent:Connect(function(kind: unknown, data: unknown)
		if kind == "Table" and typeof(data) == "table" then
			rows = data :: any
			changed:Fire()
		end
	end)
end

return ArenaState
