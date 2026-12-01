--!strict
-- Arena image IDs (the images inside their uploaded Decals, recorded in art-source/uploads.json).
-- Empty IDs keep the template's fallback where one exists.

return table.freeze({
	Crown = "rbxassetid://89216530544059", -- the leader: top bar cards, leaderboard, over the head, the winner
	Leave = "rbxassetid://111616909968433", -- the round LEAVE button
	Settings = "rbxassetid://110408477070760",
	Scoreboard = "rbxassetid://134558544181114",
	Health = "rbxassetid://102465307608492",
	Shield = "rbxassetid://76843491786405",
	Stopwatch = "rbxassetid://100051481298158",
	Skull = "rbxassetid://102384850515354",
	Headshot = "rbxassetid://110089660414148",
	KillEmblem = "rbxassetid://127851188200289",
	PowerReady = "rbxassetid://114282234117876", -- the plate under the clock
	Eliminated = "rbxassetid://75559658560557", -- the respawn strip with nobody to name
	-- Kill medals, over the kill pop.
	Double = "rbxassetid://124015075058952",
	Triple = "rbxassetid://108817699637815",
	Quad = "rbxassetid://110037906989640",
	Rampage = "rbxassetid://93123531561759",
	LeaderDown = "rbxassetid://100235599032565",
	Streak = "rbxassetid://97053534492767",
	-- Results.
	Place1 = "rbxassetid://115712515769462",
	Place2 = "rbxassetid://107251220984447",
	Place3 = "rbxassetid://100991641532940",
	WinnerRays = "rbxassetid://95344531272202", -- behind the winner's name
}) :: { [string]: string }
