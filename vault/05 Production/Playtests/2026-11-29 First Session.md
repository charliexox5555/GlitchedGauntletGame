# First Session playtest (2026-11-29)

Build: [First Session](../../01%20Design/First%20Session.md). Brief: [Claude Handoff](../Claude%20Handoff%20-%20First%20Session%20and%20Beginner%20Duels%202026-11-29.md). Everything here is **Studio** (scripted clicks and touches, desktop and emulated iPhone 17 Pro / iPhone 7, separate Studio client processes for the multi-player runs). **Not published, no real phone, no live server.** Evidence: `First Session 2026-11-29/` (`lane-phone-walkthrough.mp4`, `two-solos-log.txt`, captures 1 to 6).

## What was tested
| What | Result |
|---|---|
| Lane, phone size, touch, start to finish | control +6.3 s after joining, hit 12.6, card locked 16.0, rival slowed 21.1, duel won 25.8 |
| Lane, desktop and iPhone 7 size; missed Frost; SKIP; two learners at once (one finishes, one skips) | pass |
| Lane saves nothing but done / skip; replay from the Range console saves and logs nothing; a 125-match profile goes straight to the lobby | pass |
| Two solo clients queue Beginner | same match, **one on each side**, both clients saw a live human opponent (`humans live … beginner 1 v 1`) |
| Four clients | matched 2 s after the fourth queued, 2 v 2, no bots |
| Queue shapes (unit): solo, two solos, three, party + solo, party + party, four solos, solo + solo + party, 3v3 | pass. Solo + solo + party was a real gap (the solos took a side each), fixed |
| Cancel and queue again | no ghost seat |
| Alone | match in 10.6 to 12 s (the bar's bot countdown was removed the same evening) |
| Chosen gun in hand at GO | every round of the two-player match, and round 1 of 1v1 with the bought Prowler; secondary and back each way |
| Elimination tasks | both players killed with both guns: 3 + 1 and 4 + 1 (primary + secondary), so the both-guns and secondary counters move. Kills are now credited to the gun that fired, not the one in hand |
| First gun | 515 coins, Prowler 400; confirm double-tapped, charged once (115 left); equipped. KEEP HAVOC: no charge, not asked again |
| Results of the first match | CONTINUE only; a scripted PLAY AGAIN still went to the lobby |
| Full menu after match 1; SURGE pack after match 2 | pass |
| Avatar 40 s late | gun in hand at the first cue and in rounds 1 to 3 |

Independent code review: 8 findings, all fixed. `stylua --check`, `selene`, `rojo build` clean.

**Not run:** round 1 in normal 2v2 and 3v3 (one shared config with 1v1); the task screen paying out (test players never save, so only the counters were read).

## Needs a real phone
1. Thumb reach: drag to aim, FIRE, Frost, the finish with AUTO SHOOT on and off; SKIP not hit by accident.
2. Frame rate and loading on a slow phone (the lane starts behind the loading screen).
3. Whether a first-time player understands it without help: watch two or three people who haven't played.

## Needs live servers
1. Two accounts in **different** lobby servers queueing Beginner: the same reserved server, one a side.
2. A party of two joining the queue (Studio test IDs can't make one), with one or two solos.
3. A failed or slow teleport in, and the trip back to the lobby after CONTINUE.
4. A rejoin half-way through the lane; a save that loads slowly.
5. `Onboarding_v4` rows and the health lines arriving; a real controller.

How often two real beginners meet is only known live: read `live (1v1)` and the human counts before raising or lowering the 10 s.

## Publishing order
1. **Save the place** in Studio: `ServerStorage.Maps.PracticeLane`, `StarterPlayerScripts.UI.Match.Lesson` and `Workspace.LobbyV5.Range.LessonConsole` exist only in the open place. Without the lane map a new player simply lands in the lobby.
2. Publish, then shut the old servers down, so nobody is matched across two builds. `PlayerData.VERSION` stays 3: an older server dropping the new `onb.lesson` only means no practice lane.
3. Run the live list above, then paste the page copy.

## Page copy for the owner (not posted)
Based on [Funnel Readout](../Funnel%20Readout%202026-11-29.md) §4; the live text still sells the old gun draft.

> **New power every round.** Fast 1v1, 2v2 and 3v3 gun duels: bring your gun, pick a power each round, stack your combo, take the win.
>
> 🔫 Your gun from round 1: rifles, SMGs, shotguns and snipers, plus a sidearm one switch away
> ⚡ Powers: freeze rivals, dash, launch into the sky, throw fire
> 🌀 Glitched cards that break the rules
> 🎯 New here? A quick practice duel, then Beginner 2v2
> 🗺️ Vote on the map
>
> **PC:** WASD move · Space jump · Shift sprint · C or Ctrl slide / crouch · Left click fire · Right click aim · R reload · 1 2 3 weapons · Q E T powers · V quick melee
> **Phone:** stick to move, drag to aim, buttons for fire, jump, slide, powers and weapons
> **Controller:** RT fire · LT aim · X reload · Y switch weapon · LB, RB, D-pad up powers · L3 sprint · B slide / crouch · R3 quick melee

Keep the closing line from the current description.

## Owner's answers (2026-11-29, evening) and the last pass
- **Bots:** never shown as bots. Tags and countdown removed; a bot with a blank portrait gets a real one (`Bots/Identity`).
- **Frost:** every card and the status tray say SLOW / SLOWED instead of HINDER / HINDERED.
- **"Taser"** was nothing; dropped.
- **Fully black character on first load:** the skinned body's own textures are clear, and a clear texture draws **black** until Roblox has painted skin and clothes over it. Reproduced with loose limbs, then removed (`MatchBody.clearTextures`: server bodies, kept bodies, bots): an unpainted limb is now plain skin colour. A body with no Pants keeps its hip textures (underwear). The loading screen also waits up to 4 s for your clothes, face and hair (`Config/Loading` lookWait).
- **Notifications:** one thin stacking tray with sources ([UI Notification Tray](../../02%20Art/UI%20Notification%20Tray.md)). Checked: admin gift (source shown), season CLAIM ALL (3 rows), daily login (popup only), Prowler unlock (Locker only), phone / iPad / desktop, under the searching bar.
- **START FULL ONBOARDING** (admin panel, Utilities): starts the whole first session in 2.5 s; keeps the save's guns, gun levels, powers, coins, tasks, packs and progress in its own DataStore, and **RESTORE SAVE** puts them back (both pressed and checked). Not in the new-player funnels. Coins bought or items opened during the run are replaced by the restored ones.
- **Overlaps fixed:** CANCEL under the player list while searching (small phones); the draft cards and the map vote under the score bar (small phones); map names cut (SNOWPEA); the coins over KNIFE in the Locker; gear and list buttons on the player list (short windows); PLAY's small line behind a callout; name tags in the wrong font; KEEP's wrong icon; Settings' stale "later update" line.
- **Looked at on iPhone 7 size:** lobby, searching, practice, draft (2 and 3 cards), fight, vote, results, Locker (guns, powers, knife, confirm, unlocked), Shop daily, reward popup, pass, Backpack, Settings, Play menu. iPhone 17 Pro: lobby, draft. iPad: lobby, vote, draft. Test buttons ignored.
- **Badges:** five, awarded by `BadgeAwardService`; ids come from [ChatGPT Handoff - Badges](../ChatGPT%20Handoff%20-%20Badges%202026-11-29.md). Studio printed Welcome, First Win.
- **Onboarding_v4** printed in order on a fresh save, lane skipped, match lost: join, lane, loaded, control, lesson, lobby, moved, play, found, arrived, live, every round, saved (lost), back.

## Third pass (2026-11-29, late; Studio, iPhone 7 size and desktop)
- **Practice, four rounds** end to end by touch: hit +14 s after joining, Frost 17.6, slowed 21.2, Dash used 31.5, Molly burning 38.6, Glitched landed 49.4, duel won. Dash, Updraft's card, Freeze Frame seen; Fork Fire not thrown.
- **Frozen bots stop**: walking 1.2 studs in 0.4 s → **0.000 in 1.5 s frozen** → walking again. Every bot, not only the practice one.
- **Rival** was the bundled rig, whose arms don't fit our poses; now the standard body in range blue. A match bot with no avatar in time uses that body too.
- **Beginner 2v2 as a normal match:** vote (12 maps), three-card draft.
- **Spotlight:** Locker, unlock card, loadout, X, PLAY, Backpack, pack, OPEN on iPhone 7 size; Locker, unlock card and KEEP on desktop. Found and fixed: the Locker switches every other screen off each frame (words never redrew; the notification tray was hidden there too).
- **Map vote** on small phones: grid right under the score bar, whole names.
- **Badges:** new full-bleed art in `art-source/badges/final/` (`make_badges.py`). **All five created** (free, enabled), ids in `Config/Badges`. Awarding one needs a live server.

## Fourth pass (2026-11-29, last before publishing; Studio)
- **LOCK IN is needed again** (cards only select), practice too: tapping a card on iPhone 7 size selects and does not lock, LOCK IN locks (practice and a Beginner three-card draft).
- **Beginner 2v2 on the Arena, no vote.** Rooftops out of every mode's pool.
- **Four brand-new clients on one server:** four practice lanes at once (slots 1-4), all back to the lobby, all queued, matched as 4 players with no bots, Arena, 2 v 2 live. No script errors in any client. Studio plays the match in the same server; **live** it is a teleport to a reserved server, not tested.
- **Bots:** first matches may climb to Easy (2, was 1.5). Aim for the player is a little better than even; not yet measured on real players.

## After publishing (2026-11-30; v1556 published 04:47 UTC)
- **Owner: 30 Welcome badges, 7 Ready to Duel.** Not a completion rate: Welcome goes to **every** player on their next join, returning ones too; Ready to Duel only to a brand-new save that **finishes** practice (skipping or leaving gives none), or a replay. First Win already had 9, so returning players are in there. Read `FS4 lane` / `control` / `skip` / `lesson` instead (the Studio assistant has no `universe.analytics:read`, so not read yet).
- **Practice bar (owner: too low on phones):** pips and band now at the very top (`MatchHudController LESSON_TOP`; pips in Studio), SKIP smaller and in line with the round buttons; on iPad it lay over them.
- **Tasks in the Range / a match on phones:** start under the HUD's buttons, above the joystick, no bonus line (`TaskPanelView place`). The lobby's spot is unchanged.
- Checked: practice on iPhone 14, iPhone 7, Galaxy A06, iPad and desktop; Range on iPhone 7, A06 (measured) and iPad; Range and back. Test save's tasks faked open. No real phone.
