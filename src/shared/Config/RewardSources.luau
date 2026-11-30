--!strict
-- Where a gain came from (LobbyServer PlayerDataService.transact `source` → RewardEvent → RewardToastController):
-- the words on its notification. `silent`: its own screen already shows the gain (a reward popup, a case opening, the
-- results screen, the Locker's unlock, TaskPanel's task rows), so the tray says nothing.

export type Source = { label: string, silent: boolean? }

local sources: { [string]: Source } = {
	Season = { label = "Season Pass" },
	Group = { label = "Group gift" },
	Admin = { label = "Gift from the team" },
	Reset = { label = "Reset", silent = true },
	Studio = { label = "Studio" },
	Match = { label = "Match", silent = true },
	Task = { label = "Task", silent = true },
	Shop = { label = "Shop", silent = true },
	Case = { label = "Case", silent = true },
	Login = { label = "Daily reward", silent = true },
	Locker = { label = "Locker", silent = true },
	Purchase = { label = "Purchase", silent = true },
}

return table.freeze(sources)
