--!strict
-- The arena's pictures (vault/02 Art/Handoff - Arena Icons.md names every file). "" = not made yet: the screen draws
-- what it drew before, so an id can go in one at a time.

return table.freeze({
	Crown = "", -- the leader: top bar cards, leaderboard, over the head, the winner
	Leave = "", -- the round LEAVE button
	PowerReady = "", -- the plate under the clock
	Eliminated = "", -- the respawn strip with nobody to name
	-- kill medals, over the kill pop
	Double = "",
	Triple = "",
	Quad = "",
	Rampage = "",
	LeaderDown = "",
	Streak = "",
	-- the results
	Place1 = "",
	Place2 = "",
	Place3 = "",
	WinnerRays = "", -- behind the winner's name
}) :: { [string]: string }
