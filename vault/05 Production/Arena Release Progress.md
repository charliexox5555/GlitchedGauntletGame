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

## Pre-ads launch check (2026-12-01)

- **Done:** `4491029c` adds ONBOARDING 1 (practice into arena) and ONBOARDING 2 (straight into arena) to the admin replay flow. Both start over with fresh onboarding progress, standard starting balances, starter powers and guns, and a fresh arena seat. RESTORE SAVE restores the first snapshot across repeat tests. The replay retains the account's cosmetics, purchase records and pass. Owner activity is excluded from the game's live custom events and funnels.
- **Done:** the launch uses ten named funnels. The shared experiment funnel is `FirstArena_v2`, split by Custom Field 3. Optional milestones have separate events. First visits, qualifying finishes and actual starts of later matches have standalone coverage. The arena's reward event includes the first-win coins when the server pays them. [Arena Stats](Arena%20Stats.md) lists the dashboard views.
- **Done:** StyLua, Selene, Rojo, and standalone analytics, replay and prior gameplay rules checks passed. Read-only inspection of the open Draft Duels place (71551303511506) confirmed the updated scripts, four arena maps, portal trigger, loading screen, Arena HUD and results templates, PLAY, vote, Shop, Settings and the configured click, score and match-end cues.
- **Half done:** runtime launch signoff. The repository and open Edit DataModel were checked. A fresh published server still needs to emit analytics from an ordinary account, and a real client still needs a visual, audio and frame-time check.
- **Next:** in the public lobby, use F8 → Utilities & Reset → ONBOARDING 1 or 2. After the tests, return to the lobby and use RESTORE SAVE. Use `TelemetryLog` for Studio output. On a published build, verify `PutOnSide` and `FirstArena_v2` from an ordinary fresh account before using ads to measure conversion.
- **Untested:** live ingestion, the complete replay UX in Studio or a live client, phone audio and frame time, and the reserved-server smoke test from the prior section.

## Shop, map vote and team feedback (2026-12-01)

- **Done:** `03b61cba` fixes the Shop controller failing to compile after it exceeded Luau's local register limit. The Daily login board is in `LobbyClient.Util.ShopLogin`. The prior error was reproduced with the compiler, then all 590 source files compiled after the split. Studio's open Edit DataModel has the new module and Shop template.
- **Done:** `91a1a160` puts the arena ballot over the return-to-lobby cover. A first entry into a fresh or already-running arena goes directly into its match. The ballot exists between completed matches. The standalone vote visibility check and the open Studio template order passed.
- **Done:** `7ede4d76` replaces in-world teammate cards with a light-blue outline on living TDM allies in view. The teammate tag setting and blinding suppress the marker, and the host cleans it up on exit. The standalone visibility check passed.
- **Half done:** no implementation changes are pending. The next gameplay run should check the client presentation.
- **Next:** run a fresh synced session, open Shop in the lobby and again after returning, then finish an arena match and vote. Force `ArenaMode = "tdm"` in Studio to check the outline from cover and at range.
- **Untested:** in-game Shop activation and Daily claims after returning, a full vote window with the return cover up, and outline contrast during live matches.

## Final Luau verification (2026-12-01)

- **Done:** `94de5cd8` freezes the ballot at its deadline, keeps delayed bot votes tied to their ballot, and counts analytics only when a selection changes. First-time players retry within the original entry window if a voted match fills, with retries stopping on sit-out, a duel trip or timeout.
- **Done:** all 590 source files compiled. StyLua, Selene, and the Rojo build passed. Standalone simulations covered ballot deadlines and duplicate votes, first-time seat retries, Shop login rendering and claim requests, duplicate payout after a simulated DataStore timeout, old Path saves, duel routing, arena roster continuity, TDM ally visibility, and analytics and admin replays.
- **Half done:** live runtime verification. All simulated scenarios ran against Luau source with mocked engine services.
- **Next:** repeat the prior owner playtest checks in a fresh synced run and confirm live event delivery in Creator Hub before interpreting the A/B data.
- **Untested:** live teleports and DataStore writes, the full Studio arena-to-Shop interaction, GPU/audio behavior, and dashboard ingestion. The existing Studio output also retained two asset-loading warnings whose IDs were absent from the checked source and current asset properties.

## Mobile lobby controls (2026-12-01)

- **Done:** `9eeacfd0` gives the lobby the match's floating stick, Jump and Slide. The stick uses the player's saved layout and feeds analog movement to the lobby glide. Full-screen menus and loading covers clear held inputs, and the transition to an armed zone clears the lobby copy.
- **Done:** StyLua, Selene, compilation of all 590 source files and the Rojo build passed. Luau simulations covered analog movement, Jump and Slide input, sprint lock, menu and loading handoffs, preferred input changes, and cleanup. Draft Duels Edit inspection confirmed the existing Touch template contains the required controls.
- **Half done:** the local patch is ready for a synced phone playtest. It uses the existing template.
- **Next:** test a run into Slide, Jump while moving, camera swipe, Shop open and close, and a trip into and back out of an arena match on a phone.
- **Untested:** real touch gestures, in-game slide feel, and display fit on mobile hardware.

## Free-for-all payout and streak (2026-12-01)

- **Done:** `ead69fa7` ends the active streak on a completed free-for-all loss after half the match, including a solo lobby. Arena installments settle against a saved per-match receipt for coins and XP. Results show the full payout and indicate when the shared daily coin limit applies. The 20-elimination, one-coin final installment was reproduced with 63 coins credited on leaving and 64 for the whole match.
- **Half done:** runtime signoff is pending. The private and bot follow-ups are below.
- **Next:** verify the roster and private hub, then play a fresh free-for-all and leave and rejoin the same server before results.
- **Untested:** live DataStore round trip and the save-streak offer in the published client.

## Private lobby gate and PLAY (2026-12-01)

- **Done:** `0d33524c` restores the saved duel pad cage and disables the pads in both types of private lobby. The arena portal stays sealed. PLAY shows the FREE FOR ALL card with PUBLIC HUB and uses the existing public-only return.
- **Done:** Studio Edit inspection confirmed the cage contains all six current pads. Luau simulations covered public, reserved and owner-run private roles, the cage, request validation and teleport routing. StyLua, Selene, Luau compilation and the Rojo build passed.
- **Half done:** runtime signoff for the private hub is pending.
- **Next:** once published, finish a duel in its reserved server, inspect the cage and use PLAY → PUBLIC HUB.
- **Untested:** the actual teleport, private lobby card fit on a phone and the approach to the cage in a running client.

## Arena bot roster (2026-12-01)

- **Done:** `cb261a98` snapshots bot difficulty once per match from players across the public lobby. Active bots keep their seats and prepared avatar templates. The bounded cache mixes friends from multiple players and can swap an unused slot to admit a new contributor. The arena enforces the 16-fighter cap during rapid joins.
- **Done:** Luau simulations covered overall skill, the 16-seat limit, and reusing looks from three player friend lists without extra avatar calls at the next match boundary. Arena rules, reward settlement, StyLua, Selene, full Luau compilation and the Rojo build passed.
- **Half done:** no code changes from this follow-up are pending. The owner is updating the 16-player limit in Roblox place settings.
- **Next:** use three accounts to check difficulty across two matches, then fill all 16 seats and watch the transition as humans take bot seats.
- **Untested:** a live 16-player server, actual avatar availability under Roblox API throttling, a live rejoin payout and the private-to-public teleport.

## Public duel pads (2026-12-01)

- **Done:** `5ac0bada` keeps public duel pads out of the fast matchmaking queue. They count down only when both sides have real players. The Studio solo test and the PLAY menu queue retain their existing behavior.
- **Done:** StyLua, Selene, Luau compilation, the Rojo build and simulations for a lone player, stepping off, full teams and the Studio override passed.
- **Half done:** live transfer from a full pad is pending.
- **Next:** stand alone on a public pad and then fill both halves.
- **Untested:** the live reserved-server transfer from a full pad.

## Public arena startup (2026-12-01)

- **Done:** `5f89dc62` starts a free-for-all on public server boot after the opening drafts. Empty rounds roll over on the same map with existing bot seats. Player matches still run the usual results and ballot, and sitting out leaves the next match available.
- **Done:** StyLua, Selene, compilation of 590 Luau files, Rojo build and simulations of startup, bot drafts, empty rollovers, map reuse and a voted match passed.
- **Half done:** no implementation changes are pending. The changes are local on main.
- **Next:** in a fresh public server, wait in the hub and verify the arena clock runs before choosing JOIN. Check that a lone duel pad waits and that full sides launch.
- **Untested:** the live cold-start timing and transfer from a full pad.

## Mobile lobby stick release (2026-12-01)

- **Done:** `6d466ac9` clears the lobby stick's direction on release or cancellation. A neutral stick continues to supply zero input while the glide brakes.
- **Done:** The old drift reproduced in a Luau simulation with native touch controls suppressed. The fix stopped reliably and preserved steering, jump, slide, menu handoff and native input fallback. Clean commit StyLua and Selene, full Luau compilation and Rojo build passed.
- **Half done:** phone playtest remains. The working tree also contains separate formatting and lint findings in pre-existing edits.
- **Next:** in the lobby on a phone, drag in one direction, lift the thumb, then drag again in another direction.
- **Untested:** real phone movement and OS touch cancellation.
