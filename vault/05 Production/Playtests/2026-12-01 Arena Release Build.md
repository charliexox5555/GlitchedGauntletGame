# Arena release build (2026-12-01)

§1 to §7 of the [Arena Release Build](../../01%20Design/Arena%20Release%20Build.md). **Studio only. Not published, no real phone, no live server.** The arena is on in every public lobby server (`Config/Release.ARENA_OPEN`).

## Before playing it
1. Studio, Rojo connected. **Save the place**: the arena's screens (`ArenaTopBar`, `ArenaBoard`, `ArenaResults`, `Templates.Arena`), the vote and the PLAY menu (`ServerStorage.LobbyUI.ArenaVote`, `PlayMenu`) were built again by `tools/studio/BuildArenaUi.luau`.
2. Play → PLAY → JOIN, or walk into the gate.
3. Studio switches on Workspace: `ArenaStageTime` (seconds a stage), `ArenaMode` ("tdm"), `ArenaMap`, `ArenaFighters`, `ArenaNoIdle`; with `FreshOnboarding` = true also `NewPlayerSide` ("practice" / "straight") and `TelemetryLog`.

## Tested
| What | Result |
|---|---|
| **§1** Two clients: B throws Molly, Smoke and Stim and goes home | 1.2 s later nothing of it on A's screen, B's, or the server (30 smoke parts and 12 of fire before) |
| **§1** Eleven powers cast by A in a match's last seconds (bots fighting too) | results +1 s, +7 s, the vote, the next start, home: nothing on the server, nothing on either client (effects, holes, bodies, looping sounds) |
| **§1** A duel after the arena | clean |
| **§2** JOIN by a real press, JOIN NEXT in a vote, the portal walked into (in after 0.7 s) | pass; its attributes are on the gate's `Door` |
| **§2** Wrong requests (a table for JOIN, a number and a word for the vote, a map that isn't on it, an unknown arena action) | did nothing |
| **§2** A 1v1 search started **from the lobby or while in the arena**, two clients | searching goes on in the arena; found: out of the arena in 1.1 s, in the duel 2.1 s later, R1 played |
| **§3** Team deathmatch, solo and two clients | people on opposite sides, four bots each, spawns at opposite ends (z 106 and -64 on Dockyard), friends blue and enemies red in the feed and the bar, leaderboard in two lists, a 10-10 tie to the team that got there first, TEAM WINS over the winners' cutscene |
| **§3** Leave and come back in a team match | same side, same powers |
| **§4** Pay on the results (solo, bots only, 72 s match) | 26 coins and 20 XP, as the formula says; 50 and 32 with the team win and a level up |
| **§5** The Path | rules test with saves in the old shapes |
| **§6** Every funnel and event printed and read (`TelemetryLog`) | right steps in the right order on both sides |
| **§7** Straight side, brand-new save | loading screen → first cards → fight, no lobby, no cues |
| **§7** Practice side | lane → (skip) → arena 0.5 s later, no lobby in between; after match 1 the guided gun offer; after match 2 the pack; a seat held for 24 s while a page was open, in as soon as it closed |
| Phone (iPhone 7), iPad 9, 1080p | PLAY, vote, team bar, results with pay looked at; the phone's PLAY card moved down clear of the title |
| Rules | `tools/checks/arena_rules_test.luau`, `arena_pay_test.luau`, `task_path_test.luau` pass (Studio command bar, or any Luau runner with a small shim) |
| Reviews | security on the remotes (12 findings) and an independent read of pay and saves (11): fixed, except below |

## Found while testing, fixed
- The lobby server waited for ever on a remote that wasn't registered (`LobbyNet` EVENTS).
- The PLAY menu came back over the lobby after a match joined from it.
- PLAY showed "9 PLAYING" during a vote with one person in the lobby (that told who is a bot): no count then.
- The practice lane's controller cleared the band every frame, in every match.
- Why somebody left arrived too late to be read; a bot's smoke and fire vanished when it came back (a person's doesn't).

## Not tested
- A real phone, a live server, more than two people, parties (the code path: the leader's JOIN takes the others), the gamepad, a full arena (16 people).
- A bot's every power at the very end of a match (bots cast what they like; nothing was ever left).
- A server closing in the middle of a match (it pays everybody then; read, not run).
- Login rewards on day 4, 6 and 7, the welcome bonus (a new save starts with 500 coins, the Prowler costs 400, so it pays nothing unless they spent some first), a full stack's coins.
- The straight side's lobby by eye after its first match; the goal under the Locker (SHERIFF 180 / 1,000).
- People's own kills at speed: the pay, gun XP and prices are from bots' fights.

## Left as it is
- Both-guns task: a kill with one gun, home, back, a kill with the other counts for neither payment.
- If everybody sits out a vote, the arena stops after it (PLAY says OPEN NOW).
- **On publishing, shut the old servers down:** an old server that reads a save of the new Path would drop its version mark.
