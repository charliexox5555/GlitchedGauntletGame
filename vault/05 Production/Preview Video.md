# Preview Video (Home page)

Status 2026-11-29: **the owner picked the music version. Final: `out/DraftDuels_Preview_v2_final.mp4`. Not uploaded.**

Source: the owner's 51.5 s clip edit (`Downloads/DraftDuelsVideo.mp4`). Project: `art-source/marketing/preview-video/` (renders go to `out/`, which git ignores).

## The cut (v1 and v2)
28.8 s, 1920×1080, 60 fps, about −14 LUFS, true peak −2.0 (music) and −1.7 dBTP (SFX only). v1 came as a music and an SFX-only file; v2 is the music version with cleaner corner patches.

- 150 BPM grid (1 beat = 24 frames). All 11 kills, the lightning and the draft locks land on a beat.
- Logo opener: Draft Ticket in Lobby Gold over the live countdown. Ticket on beat 1, DUELS on beat 2, gold wipe out on beat 4.
- The end countdown loops into the first frame.
- Cut: the pause at 5.2 s, the walk at 16-18 s, the countdown run at 23.5-28.5 s. The draft cards are zoomed and held one beat each.
- Removed from every shot: the ADMIN [F8] button and the server/fps readout (`patch()` in `render.py`).
- Music is synthesised in `audio.py` (no samples). Whooshes and impacts are Sonniss GDC 2016 (royalty-free) and our own power sounds.

- Every kill-feed name in the sampled frames is in the bot list (`Bots/AppearanceConfig.luau`).

## Roblox rules checked 2026-11-29
[Thumbnails doc](https://create.roblox.com/docs/production/publishing/thumbnails): 3 video uploads a month, rejected ones count. No voice-over, no lyrics, no sales claims. Logo, highlight cuts and small post-processing are allowed. Music may come from the Roblox catalog; a self-made instrumental is not mentioned either way. No length limit is stated. A [September 2025 user post](https://devforum.roblox.com/t/longer-video-thumbnails/3919957) quotes 32 s.

## Change it
`edl.py` = shots in beats. `render.py` (picture, about 2 min), `audio.py` (mix and stems), then mux with ffmpeg. `opener_test.py` and `balance.py` are the quick checks. ffmpeg is the copy in the npx cache ([Video Analyzer](../04%20Tech/Video%20Analyzer.md)).

The `edit-video` skill (coleam00/skills, reviewed, in the user's `~/.claude/skills`) is made for talking-head video. Its push transition, loudness target and check sheets were followed; its scripts were not run.

## YouTube (2026-11-29)
The owner is posting it on YouTube. Thumbnail prompt, references, title and description: `art-source/marketing/youtube-thumbnail/PROMPT.md`. The rival follows the best ad thumbnail (gold sniper, 4.5% CTR); the real logo is added after ChatGPT. Checked: 14 powers, 14 guns, 12 maps. Season 1 is left out until the owner confirms it is live.
