# 2026-11-30 Loading and Funnel (first live data on the first session)

Sources: the owner's Creator Hub (Onboarding_v4, last updated 07:00, 625 new players; Matchmaking; custom events; Performance; Error report), Studio runs. [First Session](../../01%20Design/First%20Session.md) · [Onboarding Funnel v4](../../04%20Tech/Onboarding%20Funnel%20v4.md)

## Where people went
| Step | Lost | Cause | Fix |
|---|---|---|---|
| 3 → 4 loading closed → ready to fire | **195 of 618 (31.5%)** | `MatchBackdropController` waited for a *different* body from the one there when it started. A client that starts after the practice body exists (a normal connection; never Studio) kept the dark striped cover for good: no words, no SKIP. A retry at 8 s freed only clients not ready by then. **Reproduced** by starting that controller 3.5 s late: `loaded` printed, `control` never | the body is excluded only on a rematch, and never once the fight is on. Same late-client test now plays |
| 14 → 15 PLAY → match found | 37 of 295 (12.5%); every mode 15.6% | bot fill was raised to 10 s on 11-29 (Beginner waits averaged 9 s); cancels happen at 4.6 s; 88% of Beginner matches met nobody. Plus up to 3.5 s of matchmaker cycles | fill 4 s in every mode, matchmaker pass 1 s / poll 0.6 s: found 7.5 → **4.6 s** |
| 6 → 7 Frost, 7 → 8 movement | 10.7%, 6.5% | a step could be waited on for good | throw steps pass by themselves after 16 s, movement 14 s |
| 42 → 43 second match, 46 → 47 third | 24%, 21% | see below | see below |

Not a cause: server crowding (13 players at peak in 6-7 servers), crashes (0.13%), memory (1.2 GB, 22%).

## Loading
- New player to control: 6 → **4.3 s** in Studio (11.8 s on a cold run before); live average was 12.4 s (mobile 13, PC 9). Three new clients at once: 6.4 s each.
- Every new player's fighter was made twice and the lobby streamed first (`lesson body replaced`, 614 of 625): the first spawn waits for the save (2.5 s at most).
- Practice and Beginner waited up to 4 s for 12 map-vote pictures they never show. Practice also waited up to 4 s for the avatar's clothes in first person. Both gone. READY beat and fade shortened.
- The match client's screens in practice: ready at 0.6 s (was 3.5 s).
- New log line if it ever comes back: `[Health] S lesson not on their screen` (10 s in the first step).

## Frame rate
- Live P50 about 45-52, P10 about 35-47 (phones at 60 cap). Client CPU 8.3 ms, networking and scripts first.
- Arena fight profiled: 137 draws, 18k triangles, about 0.6 ms of our scripts a frame on the owner's PC. Light. The big costs are the other maps (OldTown4 6,714 parts, Rooftops4 5,195) and lobby shadows (430k shadow triangles).
- **Automatic quality** (`SettingsApply` governor, `Config/SettingsApply AUTO`): under 40 fps for 6 s → OPTIMIZED LIGHTING, again → OPTIMIZED VFX. Never saved, never back up in a session. Checked by forcing it.
- Range and lobby dummies: 4,045 unused instances out (44 rigs; lobby 20,964 → 16,919). 1,899 lobby parts under 2 studs cast no shadow. **Studio edits: save the place.**
- `MatchState` folder lookup cached, the backdrop's check every 0.1 s in a fight.

## Watch next
Step 4 ÷ step 3 (should be 95%+), step 15 ÷ 14, steps 7 and 8, and `[Health]` in the Error report. Then the second match.

## Second and third match
- Second match finished by 76% of those who start it (first match 82%): a little worse, not a cliff. The third match loses people **before** it starts (90 queued, 71 live).
- **Matchmaker lease, the main find.** One lobby server matches for everybody and held a 15 s lease it never gave back. When that server closes (its last player has just teleported to a match), nobody anywhere was matched for up to about 20 s. Seen in Studio: a search waited 9.9 s behind the last session's lease. How often it hit live is not measured. Now TTL 5 s, renewed every 1.5 s, removed on shutdown, and only a server with a search of its own asks for it, every second.
- **Map vote:** 8.5 s and 12 strange maps before the second fight. Skipped while every real player there has under 3 matches: Pier, Wharf or Canyon Outpost (3v3: Big Arena, Dockyard) (`Config/Match STARTER_MAPS`).
- Queue to fighting for a new player, Studio: 3v3 29.8 s before, 2v2 **18.5 s** after (a search that waited out a dead lease; a clean one reaches the match in 5.8-7.1 s). Live adds the teleport.
- **Not the maps' weight:** every map 10-75 draws and 0.2k-124k triangles from its spawns and middle (Greenhouse4 and Snowpeak4 the heaviest).
- **Not read:** `MatchLeft` (phase, score, device) for matches 2 and 3; the Creator Hub would not open again. It is the next number to look at.
