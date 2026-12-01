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

## Owner playtest fixes (2026-12-01)

- **Done:** `0069bc12` routes pad and admin duels through the queue's reserved-server launcher with their original teams. The arena runs only in public lobbies. Private lobbies close the installed portal opening, with the saved cage as a fallback for older places. TO HUB explicitly routes to a public lobby. A standalone launch test, StyLua, Selene and the Rojo build passed.
- **Done:** `1044e949` keeps the screen router in charge of lobby pages after returning from arena and finishes loading Shop before opening it. Lobby menus and claims are checked against the current zone. Settings and the range loadout retain their separate access. The menu scope checks and both linters passed.
- **Done:** `35275052` keeps the current arena fight running when its last human leaves, preserves the remaining roster and prevents delayed bot additions from crossing into a new match. The multi-kill streak panel starts at two kills. The roster and arena rules checks, both linters and the Rojo build passed.
- **Half done:** no implementation changes pending. The live and Studio checks below are open.
- **Next:** owner playtest the lobby return, arena continuity and a real reserved-server launch. The portal seal is created by the server from the installed `ArenaPortal` tag.
- **Untested:** both pad teams arriving together in the reserved server, the seal at the saved portal, duel results and TO HUB, Shop after opening PLAY to enter arena and returning, lobby claims versus arena, bot combat after the last human leaves while the public lobby stays up, and the first kill versus a double kill.
