--!strict
-- The task Path (vault/01 Design/Tasks and Rewards.md, owner's picks 2026-11-26; turned towards the arena 2026-11-30,
-- Arena Release Build §5: about two in three are the arena's or either's, the rest need duels, none of them in the first
-- set). Data only.
--   * One-time, per account: 6 sets in order, each 3 parts, each part 3 tasks (Veteran part 3 has 4).
--   * It opens back in the lobby after the onboarding matches (Config/Match ONBOARDING_MATCHES = 2).
--   * One part shows at a time (the lobby's three-row LobbyTasks panel). A task only counts while its part is
--     showing; `level` tasks check the player's current level instead.
--   * Bots count everywhere (owner 2026-11-26). Coins are the main reward; a Ticket only at the end of
--     sets 2, 4 and 6 (skins stay premium).
--   * Coin amounts: the economy pass 2026-11-27 (vault/01 Design/Shop Economy and Art v1.md): RECRUIT pays
--     1,900 so a new player can unlock a gun after the Range part and open a SURGE pack in about the first hour.
--   * Every count is decided by the server from match results and range hits, never sent by the client.
-- `text` is shown with string.format(text, target).

local POWER_COUNT = 12 -- the powers in the game (Config/Mods); "use every power" asks for this many

-- What a task counts. Filters on the task narrow it (`teamSize`, `slot`, `level`).
export type Kind =
	"rangeVisit" -- walk into the Range (target 1)
	| "rangeTargets" -- shatter Range air targets
	| "rangeBots" -- down Range training bots
	| "matchPlay" -- finish a match (leaving doesn't count); `teamSize` = only that mode
	| "matchWin" -- win a match; `teamSize` = only that mode
	| "matchFlawless" -- win a match without losing a round
	| "glitchWin" -- win a match in which you picked a Glitched power
	| "winStreak" -- win this many matches in a row (counted from when the task appears)
	| "roundWin" -- win a round
	| "roundNoDeath" -- win a round without dying
	| "roundClutch" -- win a round as your team's last player alive
	| "roundAce" -- eliminate the whole enemy team alone in one round; `teamSize` = only that mode
	| "elims" -- eliminations; `slot` = only with the gun in that loadout slot
	| "headshotElims" -- eliminations by a headshot
	| "multiElim" -- `level` eliminations within MULTI_ELIM_WINDOW, counted per streak
	| "slotSweep" -- an elimination with both your primary and your secondary in one match
	| "powerDraft" -- powers drafted
	| "powerUse" -- power uses
	| "powerDistinct" -- different powers used (all of them = POWER_COUNT)
	| "powerLevel" -- powers taken to `level` in a match
	| "mapDistinct" -- different maps played on
	| "mapWinDistinct" -- different maps won on
	| "arenaPlay" -- finish an arena match (a free-for-all or a team deathmatch)
	| "arenaTop3" -- finish a free-for-all in the top three
	| "teamWin" -- win a team deathmatch
	| "lifeKills" -- arena eliminations in one life (the best life counts, not a sum)
	| "stageKills" -- arena stages with an elimination
	| "powerKills" -- arena eliminations with a power
	| "leaderKills" -- the leader of a free-for-all taken down
	| "mapElims" -- arena eliminations on one map (`map`)
	| "level" -- reach this player level (checks the current level)

-- The loadout slots a task can filter on (the knife's "Melee" slot only counts for plain eliminations).
export type Slot = "Primary" | "Secondary"

export type Task = {
	id: string, -- unique across the Path, saved with the player's progress: never rename one that shipped
	-- target: never lower a shipped task's target (a save past the new target reads as done and skips its coins)
	kind: Kind,
	target: number,
	text: string,
	teamSize: number?, -- 1, 2 or 3: only matches of that size
	slot: Slot?, -- elims: only with the gun in this loadout slot (Config/Weapons `slot`)
	level: number?, -- powerLevel: the level; multiElim: eliminations in the streak
	map: string?, -- mapElims: the map's id
	duel: boolean?, -- only duels count (matches and rounds of the arena don't)
}
export type Part = { tasks: { Task } }
export type SetReward = { coins: number?, tickets: number?, title: string? }
export type TaskSet = {
	id: string,
	name: string,
	coins: number, -- per task
	partBonus: number, -- coins for finishing each part
	reward: SetReward, -- for finishing the set (on top of its last part's bonus)
	parts: { Part },
}

local function t(
	id: string,
	kind: Kind,
	target: number,
	text: string,
	extra: { [string]: any }?
): Task
	local task = { id = id, kind = kind, target = target, text = text } :: any
	if extra then
		for k, v in extra do
			task[k] = v
		end
	end
	return table.freeze(task) :: Task
end

local function part(...: Task): Part
	return table.freeze({ tasks = table.freeze({ ... }) })
end

local SETS: { TaskSet } = {
	{
		id = "Recruit",
		name = "RECRUIT",
		coins = 100,
		partBonus = 200,
		reward = { coins = 400 },
		parts = {
			part(
				t("rec1_rangeVisit", "rangeVisit", 1, "Visit the Range"),
				t("rec1_rangeTargets", "rangeTargets", 10, "Shatter %d Range targets"),
				t("rec1_rangeBots", "rangeBots", 3, "Down %d Range bots")
			),
			part(
				t("rec2_play", "matchPlay", 2, "Finish %d matches"),
				t("rec2_draft", "powerDraft", 6, "Draft %d powers"),
				t("rec2_elims", "elims", 10, "Get %d eliminations")
			),
			part(
				t("rec3_arena", "arenaPlay", 3, "Finish %d arena matches"),
				t("rec3_elims", "elims", 20, "Get %d eliminations"),
				t("rec3_powerUse", "powerUse", 15, "Use powers %d times")
			),
		},
	},
	{
		id = "Rookie",
		name = "ROOKIE",
		coins = 100,
		partBonus = 200,
		reward = { tickets = 1, coins = 300 },
		parts = {
			part(
				t("roo1_play1v1", "matchPlay", 1, "Play a 1v1", { teamSize = 1 }),
				t("roo1_life", "lifeKills", 3, "Get %d eliminations in one life"),
				t(
					"roo1_bigArena",
					"mapElims",
					15,
					"Get %d eliminations on Big Arena",
					{ map = "BigArena" }
				)
			),
			part(
				t("roo2_powers", "powerDistinct", 5, "Use %d different powers"),
				t(
					"roo2_bothGuns",
					"slotSweep",
					1,
					"Get an elimination with your primary and your secondary in one match"
				),
				t("roo2_top3", "arenaTop3", 1, "Finish a free-for-all in the top three")
			),
			part(
				t("roo3_headshots", "headshotElims", 10, "Get %d headshot eliminations"),
				t("roo3_stages", "stageKills", 10, "Get an elimination in %d stages"),
				t("roo3_double", "multiElim", 1, "Get a double elimination", { level = 2 })
			),
		},
	},
	{
		id = "Contender",
		name = "CONTENDER",
		coins = 125,
		partBonus = 250,
		reward = { coins = 500 },
		parts = {
			part(
				t("con1_duels", "matchPlay", 3, "Finish %d duels", { duel = true }),
				t(
					"con1_dockyard",
					"mapElims",
					30,
					"Get %d eliminations on Dockyard",
					{ map = "Dockyard" }
				),
				t(
					"con1_powerL3",
					"powerLevel",
					1,
					"Take a power to level 3 in a match",
					{ level = 3 }
				)
			),
			part(
				t("con2_noDeath", "roundNoDeath", 3, "Win %d duel rounds without dying"),
				t("con2_double", "multiElim", 5, "Get %d double eliminations", { level = 2 }),
				t("con2_teamWin", "teamWin", 2, "Win %d team deathmatches")
			),
			part(
				t("con3_streak", "winStreak", 2, "Win %d matches in a row"),
				t("con3_powerKills", "powerKills", 10, "Get %d eliminations with a power"),
				t("con3_wins2v2", "matchWin", 3, "Win %d 2v2s", { teamSize = 2 })
			),
		},
	},
	{
		id = "Duelist",
		name = "DUELIST",
		coins = 150,
		partBonus = 300,
		reward = { tickets = 1, coins = 500 },
		parts = {
			part(
				t("due1_wins1v1", "matchWin", 5, "Win %d 1v1s", { teamSize = 1 }),
				t(
					"due1_canyon",
					"mapElims",
					60,
					"Get %d eliminations on Canyon",
					{ map = "CanyonOutpost" }
				),
				t("due1_flawless", "matchFlawless", 1, "Win a duel without losing a round")
			),
			part(
				t("due2_life", "lifeKills", 6, "Get %d eliminations in one life"),
				t("due2_mapWins", "mapWinDistinct", 8, "Win on %d different maps"),
				t("due2_allPowers", "powerDistinct", POWER_COUNT, "Use every power at least once")
			),
			part(
				t("due3_clutch", "roundClutch", 1, "Win a round as your team's last player alive"),
				t(
					"due3_secondary",
					"elims",
					20,
					"Get %d eliminations with your secondary",
					{ slot = "Secondary" }
				),
				t("due3_wins", "matchWin", 12, "Win %d matches")
			),
		},
	},
	{
		id = "Veteran",
		name = "VETERAN",
		coins = 175,
		partBonus = 350,
		reward = { coins = 750 },
		parts = {
			part(
				t("vet1_wins", "matchWin", 15, "Win %d matches"),
				t("vet1_headshots", "headshotElims", 50, "Get %d headshot eliminations"),
				t("vet1_level15", "level", 15, "Reach level %d")
			),
			part(
				t("vet2_wins1v1", "matchWin", 5, "Win %d 1v1s", { teamSize = 1 }),
				t("vet2_wins2v2", "matchWin", 5, "Win %d 2v2s", { teamSize = 2 }),
				t("vet2_top3", "arenaTop3", 10, "Finish %d free-for-alls in the top three")
			),
			part( -- four tasks (owner 2026-11-26)
				t("vet3_noDeath", "roundNoDeath", 15, "Win %d duel rounds without dying"),
				t("vet3_level20", "level", 20, "Reach level %d"),
				t("vet3_leaders", "leaderKills", 15, "Take the leader down %d times"),
				t("vet3_headshots", "headshotElims", 60, "Get %d headshot eliminations")
			),
		},
	},
	{
		id = "Champion",
		name = "CHAMPION",
		coins = 200,
		partBonus = 400,
		reward = { tickets = 1, coins = 1000, title = "Champion" },
		parts = {
			part(
				t(
					"cha1_foundry",
					"mapElims",
					100,
					"Get %d eliminations on Foundry",
					{ map = "Foundry4" }
				),
				t("cha1_triples", "multiElim", 15, "Get %d triple eliminations", { level = 3 }),
				t("cha1_wins", "matchWin", 20, "Win %d matches")
			),
			part(
				t(
					"cha2_ace",
					"roundAce",
					1,
					"Eliminate the whole enemy team alone in a 3v3 round",
					{ teamSize = 3 }
				),
				t("cha2_flawless", "matchFlawless", 5, "Win %d duels without losing a round"),
				t("cha2_wins1v1", "matchWin", 10, "Win %d 1v1s", { teamSize = 1 })
			),
			part(
				t("cha3_wins", "matchWin", 30, "Win %d matches"),
				t("cha3_elims", "elims", 500, "Get %d eliminations"),
				t("cha3_level30", "level", 30, "Reach level %d")
			),
		},
	},
}

for _, set in SETS do
	table.freeze(set.reward)
	table.freeze(set.parts)
	table.freeze(set)
end

return table.freeze({
	-- The Path opens once a player has finished this many matches (back in the lobby after match 3).
	START_AFTER_MATCHES = 3,
	-- Range counts wait this many seconds to be saved together (HUD previews update immediately on each event).
	RANGE_FLUSH = 3,
	MULTI_ELIM_WINDOW = 4, -- s between eliminations for a double / triple
	POWER_COUNT = POWER_COUNT,
	SETS = table.freeze(SETS),
	-- A task that gave way to another in its place (2026-11-26: the weapon tiers left with the gun loadout; 2026-11-30:
	-- the Path turned towards the arena). A save in the middle of that part keeps what it finished: `keep` carries the
	-- old count over (the same counter), else the new task counts as done if the old one was (`target`: the old one's).
	-- Its coins were paid then, so none are paid again (TaskPath.clean).
	REPLACED = table.freeze({
		roo2_tierSweep = { to = "roo2_bothGuns", target = 1, keep = true },
		due3_sidearm = { to = "due3_secondary", target = 10, keep = true },
		rec3_wins = { to = "rec3_arena", target = 2, keep = false },
		roo1_play3v3 = { to = "roo1_life", target = 1, keep = false },
		roo1_elims = { to = "roo1_bigArena", target = 15, keep = false },
		roo2_wins = { to = "roo2_top3", target = 3, keep = false },
		roo3_wins = { to = "roo3_stages", target = 5, keep = false },
		con1_wins = { to = "con1_duels", target = 5, keep = false },
		con1_elims = { to = "con1_dockyard", target = 30, keep = false },
		con1_powerL2 = { to = "con1_powerL3", target = 1, keep = false },
		con2_glitchWin = { to = "con2_teamWin", target = 1, keep = false },
		con3_maps = { to = "con3_powerKills", target = 6, keep = false },
		due1_elims = { to = "due1_canyon", target = 60, keep = false },
		due2_streak = { to = "due2_life", target = 3, keep = false },
		vet2_wins3v3 = { to = "vet2_top3", target = 5, keep = false },
		vet3_flawless = { to = "vet3_leaders", target = 3, keep = false },
		cha1_elims = { to = "cha1_foundry", target = 150, keep = false },
		cha1_streak = { to = "cha1_triples", target = 5, keep = false },
	} :: { [string]: { to: string, target: number, keep: boolean } }),
	-- Tasks whose target went up (2026-11-30: the arena gives far more eliminations): a save that had finished the old
	-- one stays finished, and is not paid again.
	RAISED = table.freeze({
		rec2_elims = 5,
		rec3_elims = 10,
		roo3_headshots = 5,
		con2_double = 2,
		due3_secondary = 10,
		vet1_headshots = 25,
		vet3_headshots = 30,
		cha3_elims = 300,
	} :: { [string]: number }),
	-- Bumped whenever a target or a task changes: RAISED is applied once, to a save from before it (TaskPath `v`).
	VERSION = 2,
})
