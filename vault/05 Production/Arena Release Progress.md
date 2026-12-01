# Arena release progress (2026-12-01)

For whoever continues. Brief: [Arena Release Build](../01%20Design/Arena%20Release%20Build.md) (its "Build: as built" says what was decided). Tests: [playtest](Playtests/2026-12-01%20Arena%20Release%20Build.md).

- **Done and committed on `main`, not pushed:** §1 (`72e4d9c3`), §2 + §3 (`e650e265`), §4 + §4b + §6 (`a6251f4d`), §5 (`ec450738`), §7 (`8e36edd3`, then the owner's third answer in the commit "Arena release 7 (third answer)"), both reviews' fixes in that same commit.
- **Half done:** nothing. Free-for-all win = first place only, duel pay unchanged, gun prices and login rewards are in.
- **Next (owner):** play it, save the place, shut old servers down on publishing. (Decided: the 500 starting coins stay.)
- **Untested:** a full duel to its end after the last fixes, parties, a full arena (16), gamepad, a server closing mid-match, login days 4 / 6 / 7, real phones, live servers.
- **Studio edits not saved:** the arena's screens, vote and PLAY menu (`tools/studio/BuildArenaUi.luau` rebuilds them), the portal's gate (portal session). The test scripts are out of the place.

## Release review (2026-12-01)

- **Done:** `eee8c7de` validates JOIN's request shape and ties votes, sit-out requests and voter replies to the current ballot and its server deadline. A guide's delayed return honors a later decision to sit out. StyLua and Selene passed.
- **Done:** `f4bac55b` gives the match and lobby one stable end time and discards deferred eliminations from expired lives. Real-player encounter checks now run at match start, on joins and on side changes. Bot kills skip a leaderboard sort used for player feedback. StyLua, Selene and the standalone arena, pay, Path and login rule checks passed.
- **Done:** `9a826d0a` records the one- and three-minute analytics milestones from live arena time, including time before and after a rejoin. Both linters and a standalone milestone test passed.
- **Done:** `527f181b` displays the actual daily grant, including full-stack coin substitutions and partial grants at currency caps. The automatic reminder waits until the lobby after two matches. The Daily tab can still be opened manually. Both linters and standalone grant tests passed.
- **Half done:** no code edits from this review are pending. Performance work was checked in source.
- **Next:** owner playtest and save the Studio place. Rebuild the arena templates with `tools/studio/BuildArenaUi.luau` if the updated screens are absent. Portal art stays outside this review.
- **Untested:** vote near the deadline, switch votes, sit out and rejoin, keep a guide open across a vote, end a match during a fall or team change, leave and rejoin before a time milestone, and confirm the daily claim and reminder in the client. The earlier Studio, phone and live checks still apply. Include a first-time arrival when all 16 slots are filled by people and confirm leave, rejoin and shutdown payouts with a real DataStore.
