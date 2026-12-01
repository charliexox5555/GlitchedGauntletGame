# Arena release progress (2026-12-01)

For whoever continues. Brief: [Arena Release Build](../01%20Design/Arena%20Release%20Build.md) (its "Build: as built" says what was decided). Tests: [playtest](Playtests/2026-12-01%20Arena%20Release%20Build.md).

- **Done and committed on `main`, not pushed:** §1 (`72e4d9c3`), §2 + §3 (`e650e265`), §4 + §4b + §6 (`a6251f4d`), §5 (`ec450738`), §7 (`8e36edd3`, then the owner's third answer in the commit "Arena release 7 (third answer)"), both reviews' fixes in that same commit.
- **Half done:** nothing. Free-for-all win = first place only, duel pay unchanged, gun prices and login rewards are in.
- **Next (owner):** play it, save the place, shut old servers down on publishing; keep the 500 starting coins or not (with them the welcome bonus pays nothing).
- **Untested:** a full duel to its end after the last fixes, parties, a full arena (16), gamepad, a server closing mid-match, login days 4 / 6 / 7, real phones, live servers.
- **Studio edits not saved:** the arena's screens, vote and PLAY menu (`tools/studio/BuildArenaUi.luau` rebuilds them), the portal's gate (portal session). The test scripts are out of the place.
