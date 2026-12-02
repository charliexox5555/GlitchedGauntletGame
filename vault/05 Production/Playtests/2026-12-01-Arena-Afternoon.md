# December 1 afternoon Arena playtest

Local Studio Play on the open Draft Duels place (71551303511506), one desktop client against bots, with the owner's existing Studio test save. The test started at one saved match on the practice path. The place and the live build are separate. Creator Dashboard V1642 findings are in the [afternoon readout](../Arena-Launch-Readout-2026-12-01.md#afternoon-follow-up).

| Route | Observed |
|---|---|
| Lobby with one saved match | Locker opened to the equipped gun. Shop opened and the Day 1 login tile was claimable. Backpack had `Visible = false`. Party and Pass were absent from the bar. |
| PLAY to FFA already in progress | Entered Dockyard during stage two. The client showed Frost, Molly and Electric Shock on the first draft, then a separate Dash, Updraft and Smoke draft, before the first fight. The badges showed the destination ability slot (all Q, then all E) while the footer used Q/E/T as selection instructions. The source deliberately gives two entry picks after stage one and eight seconds per pick. |
| Return from an early fight | The Lobby button returned the player directly to the main hub. Locker and Shop were visible. Backpack remained hidden. The next rejoin to that same match showed retained powers. One unattended test stretch also exercised the idle return. |
| Complete a qualifying match | Dockyard reached zero and displayed the winners' sequence and results. On the next ballot the saved match count was two, Backpack appeared, and the Free Power Pack guide highlighted it while the ballot countdown continued. The result displayed +15 coins and +11 XP for the test account. |
| No map vote or Backpack interaction | The ballot started at 12 seconds with YOU'RE IN and SIT OUT. It was visible over BACK TO THE LOBBY. Map images loaded as the cover faded, and the award spotlight dimmed the ballot. The account stayed in and spawned armed and movable on Big Arena at 5:59 without casting a vote. |
| Bots | Studio printed Dockyard Roam and Cover stalls at about 14 seconds and again at 36–37 seconds. Several diagnostics showed a path in the computing state. |

Menu eligibility comes from [Onboarding config](../../../src/shared/Config/Onboarding.luau). Locker and Shop are available at zero saved matches. Backpack is gated at two, Party and Pass at three. Match counts are shared progression. The test covered the gate at one and the unlock at two. The zero-match state was checked in source. Studio Play was stopped after verification. No place changes were saved or published. The test granted normal progression to the separate Studio test save.

The local rollover succeeded. The live empty-hands, draft recovery and vote watchdog cases need reproduction with fresh saves on a real phone and live-like network conditions. The test did surface the normal sequence of results, lobby cover, vote, one more draft and next spawn. A persistent inventory shortcut and a reward badge can preserve the Free Power Pack goal without competing with the ballot spotlight.
