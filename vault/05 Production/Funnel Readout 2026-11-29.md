# Funnel Readout 2026-11-29 (Onboarding_v3, 1,678 players)

Owner's ask: clicks are fine (CTR 4.5%) but QPTR is under 1%, and something about the fantasy or core loop isn't landing. Sources: the owner's Onboarding_v3 screenshot, `Config/*`, the live game page and Roblox's public APIs (read 2026-11-29), the ads readouts in [Draft Duels Launch Art](../02%20Art/Draft%20Duels%20Launch%20Art.md), Roblox docs (links at the end). Earlier readouts: [Fantasy and Retention Plan](Fantasy%20and%20Retention%20Plan%202026-11-25.md), [First Ten Minutes](../01%20Design/First%20Ten%20Minutes.md) §11.

**Date range of the screenshot: not known.** The last publish was 2026-11-29 05:29 UTC, so almost all of these players saw a build from before it, and some from before Wave 1. Nothing in Wave 2 / 3 can be judged from it.

## 1. Two separate problems

### A. QPTR is lost before the game loads
QPTR = impression → click → **Play** → a real session. The funnel only sees the last part.
- 94% of the players who load reach the first fight (1,576 / 1,678) and 84% finish round 2. A perfect game would lift QPTR by about 1.1-1.2x.
- 4.5% CTR with 0.26-0.69% QPTR (the owner's older numbers) means **about 6-18% of clickers press Play**. Our own ad count agrees: 802 clicks → 102 plays = **12.7%** (2026-11-25). 4.5% × 12.7% = 0.57%. If "qualified" needs a longer stay than we assume (Roblox doesn't publish it), even the 66% who finish match 1 leaves the clicks → Play step as the big loss.
- The CTR is from ads and the QPTR is from Home, so this is consistent evidence, not proof. Exact plays per ad creative (Ads Manager) would settle it.

What the live page says today (read signed out, 2026-11-29):
| On the page | Problem |
|---|---|
| **Maturity: Mild · Ages 16+** (API `minimumAge` 16; RIVALS, Arsenal, Blade Ball and TSB are all Mild with `minimumAge` 0) | Still in Roblox's Kids / Select trial: only **age-checked 16+** accounts can play. Our own research note has about 73% of age-checked users under 18. |
| "every round is a new loadout! **Draft a gun** and a power every round", "pick 1 of 3 guns", "guns get stronger … from sidearms to elite rifles", "12 free abilities" | Untrue since 2026-11-26/27 (owned loadout, power deck). It sells a better-sounding game than the one they get. |
| 3 images, all posed snipers; no video | Nothing shows a fight, a power or a first-person view. |
| 8 likes, 2 dislikes, 8 playing | Thin social proof on ~9,700 visits (202 favourites). |

### B. In the game, they leave whenever the fight stops
1,268 of 1,678 leave before match 3. By where:

| Where | Lost | Share of all losses |
|---|---|---|
| Before the first fight (load, lobby, teleport) | 102 | 8% |
| **During** match 1 fights (R1-R7) | 159 | 13% |
| **Between** match 1 rounds (round end, pick, 3-2-1) | 307 | 24% |
| **Match 1 saved → match 2 started** (end screen 186, lobby 170) | 356 | 28% |
| During match 2 (fights and gaps together) | 163 | 13% |
| After match 2 → match 3 | 179 | 14% |

- Fights hold: 97-98% per round. Gaps lose 5-6% each early on. Two thirds of match 1's losses are in the gaps, the same as every readout since 2026-11-25.
- Loading and the teleport are not the problem (92% of losses come after the first fight starts).
- A gap drop is also where someone who just lost decides to go (MatchLeft 2026-11-26: behind 56%, ahead 26%), so a shorter gap alone won't recover all of it.

### v3 is worse than v2 at every stage
| Stage | v2 (2026-11-26, 246 / 465 players) | v3 (1,678) |
|---|---|---|
| M1 R1 fight → done | 98% | 98% |
| Match 1 → saved | 73% | 69% (server reached → saved) |
| Match 1 saved → match 2 fight | 76% | 68% |
| Match 2 fight → saved | 86% | 78% |
| Joined → match 2 saved | 46% | **35%** |
| Joined → match 3 | 30% | **24%** |

Between them (commit `905e96b9`): handed guns that grew every phase (Prowler → Havoc → Mauler, "GUNS UP") became Classic then the **same Havoc every round**; first to 3 became first to 4; the free skin case became a 400-coin unlock; instant in-server matches became a reserved server. **Not a clean test** (traffic mix, small v2 sample, four changes at once), but all point the same way.

## 2. Diagnosis: the sniper they clicked isn't in the game they play
- Thumbnails are a 57k-impression test of the fantasy: **gold sniper 4.5-4.6%**; power and card images **0.6-1.4%** (3-card draft 0.6%, Firewall 1.4%, Updraft 1.1%). Players want the big gun; the draft is not the hook.
- In the first session the sniper doesn't exist: the Deadeye costs **6,000 coins, the dearest gun** (roughly 65 won bot matches from match pay alone at ~85 coins each, capped at 1,000 a day; tasks and level rewards speed it up, but it is days away), the Scout 3,500; locked guns have no trial; bots at a new player's level never carry the Deadeye (weight 0 at level ≤ 1).
- What they get: a Classic at **16 body damage against 125-150 HP** (8-10 body hits from a 12-round magazine), then one rifle for every later round of two near-identical matches.
- Finishing match 1 pays an SMG unlock. 14% don't open it, and nothing shows a path to the gun on the thumbnail.

## 3. Plan

**Step 0: owner, no code (today)**
1. Creator Hub → Publish Settings → **Manage Audience**: which Kids / Select requirement is open? (group owner's ID check, 2-step, Plus for 2 months or the refundable fee, the full questionnaire, highly engaged players). The player bar dropped to **100 on 2026-11-19**. If that count is the missing one, use the Ads Manager **Engagement objective** (built for it) instead of Plays.
2. Paste the new description (§4). Add a 15-30 s gameplay video and at least one first-person fight image.
3. Send: the funnel's date range, Home CTR / PTR / QPTR and bounce (Acquisition → Home Recommendations), ad plays per creative, `MatchLeft` CSV for 27-29 Nov, D1.

**Step 1: the thumbnail in your hands. ON HOLD (owner 2026-11-29: a sniper is something you work up to; mobile and loading first, done in [Mobile and Loading Pass](Playtests/2026-11-29%20Mobile%20and%20Loading%20Pass.md)).** Onboarding match 1 only; real matches keep the owned loadout.
- R1: **Deadeye + Dash**, no shields, bots on 95 HP so one body hit kills. Gentle bots, Classic as backup. Must be tuned on a real phone (scope sensitivity, aim assist).
- R2: a different gun and the first power pick. R3: another gun and the Glitched Dash. R4+: pick one of the three just used. GUNS UP each round. Restores `handGuns` from `2093862e`.
- First to 3 again. It changes the step list, so name the funnel `Onboarding_v4`.

**Step 2: a reason for the next match.**
- End screen and lobby show one goal with the thumbnail's gun: **"WIN 3 MATCHES: UNLOCK THE SCOUT"**, 1/3 after the first win. Replaces the 400-coin Prowler as the first unlock.
- The end screen gives new players the reward first and NEXT MATCH as the big button, 8-10 s instead of 20.
- Match 2 must add something new (the scripted gun set again, different guns, the three-card draft, a real player when there is one).

**Step 3: then look at the gaps again** with the 29 Nov+ build (select 7 s, countdown 2 s already shipped).

**Not proposed:** more loading work, more bot-difficulty work, more thumbnails of the same sniper, or scaling ad spend before step 0.

## 4. Description draft (true for the current build)
> **New power every round.** Fast 1v1, 2v2 and 3v3 gun duels: pick a power, stack your combo, take the win.
>
> ⚡ 14 powers: dash, launch into the sky, freeze rivals, throw fire
> 🌀 Glitched cards that break the rules
> 🔫 14 guns: rifles, SMGs, shotguns and snipers. Build your loadout
> ⚔️ 1v1, 2v2 & 3v3: queue from the menu or step on a duel pad
> 🗺️ Vote on 12 maps, from docks to snowy peaks
> 🏃 Slide, sprint and dash
>
> (keep the controls block and the closing line from the current description)

Deliberately no "free" or "no pay-to-win" claim: coins are sold in packs. If step 1 ships, add "Start with the sniper in round 1".

## 5. How we'll know
| Measure | Now | Target |
|---|---|---|
| Click → Play (ads) | ~13% (25 Nov) | 25%+ |
| Match 1 saved (of save ready) | 66% | 75% |
| Match 1 saved → match 2 | 68% | 85% |
| Match 2 saved | 35% of joins | 50% |
| Match 3 started | 24% of joins | 40% |

Judge on whole days of one build, by funnel cohort day. Home ranking only counts players who came from Home, so ads are the test bench.

## Sources
- Discovery signals (PTR, first-play bounce under 60 s and 61-180 s): https://create.roblox.com/docs/discovery
- Kids and Select requirements: https://create.roblox.com/docs/production/publishing/kids-and-select
- Threshold 250 → 100 (update 2026-11-19): https://devforum.roblox.com/t/highly-engaged-player-threshold-drops-to-250/4820164
- Engagement objective: https://devforum.roblox.com/t/roblox-kids-and-select-global-launch-upcoming-updates-to-eligibility-ads-manager-and-expedited-review/4685717
- Acquisition docs (images and videos on the page): https://create.roblox.com/docs/production/analytics/acquisition
- Live values: games.roblox.com `universeIds=10772880160`, `experience-guidelines-api` age recommendation (2026-11-29)
