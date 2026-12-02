--!strict
-- The first-join practice lane (vault/01 Design/First Session.md): one private encounter per learner, hosted in the
-- lobby server as its own match instance (Server/Services/MatchHost.startLesson, LessonService). Numbers only.
-- Nothing here pays, saves stats or counts as a match.

return table.freeze({
	MODE = "lesson", -- MatchState "Mode"
	MAP = "PracticeLane", -- ServerStorage.Maps (tools/studio/BuildPracticeLane.luau)
	-- What it deals, a round at a time (owner 2026-11-29: show several powers, a movement one and a Glitched one).
	FIRST = "Frost",
	SECOND = "Molly",
	MOVES = table.freeze({ "Dash", "Updraft" }), -- the learner picks one
	GLITCH = table.freeze({ "Frost", "Molly" }), -- ...and one of these, Glitched
	ROUNDS = 4, -- the pips
	RIVAL_NAME = "RIVAL",
	RIVAL_LEVEL = 1,

	-- Start: seconds the first body may take before another one is made, and before the lesson gives up (the player
	-- goes to the lobby and can still press PLAY).
	BODY_RETRY = 5,
	BODY_GIVE_UP = 15,
	-- The health a hit can take the rival to before the last step (it is healed straight back).
	RIVAL_FLOOR = 8,
	HEAL_AFTER = 0.5, -- seconds after the last hit

	-- The rival's walk in the Frost step: studs either side of its spot, its share of full walking speed, and the
	-- seconds it rests at each end.
	STRAFE = table.freeze({ sway = 6, speed = 0.55, rest = 0.25 }),

	-- The rival is the range's blue training bot; it lights up ice white while Frost has it.
	SLOWED = table.freeze({
		fill = Color3.fromRGB(150, 226, 255),
		outline = Color3.fromRGB(240, 252, 255),
	}),

	-- The Frost step: a throw that hasn't slowed the rival this long after it left is a miss (a fresh canister at
	-- once); after `stuck` seconds with none left, another one anyway.
	MISS_AFTER = 1.9,
	STUCK_AFTER = 4,
	-- The last step: another canister this long after the slow ends.
	AGAIN_AFTER = 0.6,
	-- No step keeps anyone: a throw or movement step passes by itself after this long (10% left at Frost, 6% at Dash).
	THROW_MAX = 16,
	MOVE_MAX = 14,
	READY_WARN = 10, -- the first step this long with no "their screen shows it" is logged (Health)
	PICK_TIME = 600, -- seconds the card stays up (dealt again past that)
	PICK_BEAT = 0.8, -- between the first hit and the card, so the hit's own feedback is seen
	WON_TIME = 1.5, -- "TARGET DOWN" between rounds (the rival's fall)
	MOVE_BEAT = 1.1, -- after the movement power is used, before the next card
	END_TIME = 2.4, -- "YOU'RE READY" on screen before the arena

	POLL = 0.05,
	RATE = table.freeze({ Lesson = { 2, 4 }, BodyReady = { 4, 8 } }),
})
