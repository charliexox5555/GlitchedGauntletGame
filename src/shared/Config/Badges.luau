--!strict
-- The game's Roblox badges (owner 2026-11-29; awarded by LobbyServer Services/BadgeAwardService; pictures and upload:
-- vault/05 Production/ChatGPT Handoff - Badges 2026-11-29.md). `id` is the badge's Roblox id: 0 until it has been made
-- on the Creator Hub, and a 0 is never awarded. Names and descriptions here are what goes on the Hub.

export type Badge = { id: number, name: string, description: string }

local badges: { [string]: Badge } = {
	Welcome = {
		id = 442201979869592,
		name = "Welcome to Draft Duels",
		description = "Join Draft Duels for the first time.",
	},
	Practice = {
		id = 2480391991207977,
		name = "Ready to Duel",
		description = "Finish the practice duel.",
	},
	FirstWin = {
		id = 1094260133084195,
		name = "First Win",
		description = "Win your first match.",
	},
	Season1 = {
		id = 3701221098770889,
		name = "Season 1",
		description = "Unlock the Season 1 Premium Pass.",
	},
	Glitched = {
		id = 4272923443784736,
		name = "Glitched",
		description = "Win a match after picking a Glitched power.",
	},
}

return table.freeze(badges)
