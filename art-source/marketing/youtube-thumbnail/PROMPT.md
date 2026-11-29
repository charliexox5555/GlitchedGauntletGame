# YouTube thumbnail: ChatGPT prompt

Upload `refs/1` to `refs/4` in order, then paste the prompt. Don't upload `5_logo_added_after.png`: the real logo goes on afterwards so the letters stay exact.

## Prompt

```text
Create one YouTube thumbnail for my Roblox first-person shooter "Draft Duels". Landscape. Compose it for 16:9 and keep everything important away from the top and bottom 10%, because I will crop it to 1920x1080.

REFERENCE IMAGES
1 = the rival. Use this exact look: a glossy solid-gold blocky Roblox character aiming a dark gunmetal sniper at the camera, with a red flare in the scope.
2 = the fire and the place. Use this exact stylised flame wall: flat, sharp-edged, red-orange on the outside and yellow inside. Use this exact arena: pale grey-blue blocks with small plus marks, a white floor and a bright blue sky with light clouds. Ignore the gun, the shell casing and any interface in this image.
3 = my first-person view. Use this camera angle, this gun and gun position, and this plain cream block arm. Ignore the small characters, the number and the crosshair. The arm is one smooth rectangular block: no fingers, no glove, no sleeve.
4 = the full shape of the gun I hold. Take its colours from image 3: dark navy body with a hex pattern, gold bands, purple crystal glow.

SCENE
First-person view in the arena, camera tilted about 12 degrees. I hold the sniper from images 3 and 4 in the bottom right, pointing up and left at the rival.
The gold rival from image 1 stands left of centre, large (about 45% of the image height), facing me and aiming back. One bright red scope flare is the brightest point in the image.
The flame wall from image 2 sweeps from behind the rival out to the right edge, about 40% of the image height, throwing warm orange light on the gold and the floor.
The upper left is clean blue sky, kept empty for a logo (about the left 45% and the top 35%).

LOOK
Clean stylised 3D Roblox render with crisp flat-shaded edges and bright daylight. Strong contrast: gold and orange against blue. It must read instantly at 160x90 pixels.

DO NOT ADD
Text, letters, logos, watermarks, HUD, health bars, crosshairs or cards. No fingers or gloves. No smoke, lens dirt, film grain or black comic outlines. No extra characters or guns. No photoreal fire. Put nothing important in the bottom-right corner, only the back of my gun, because YouTube covers it with the video length.
```

## If the first result is close but off

```text
Keep the composition. Fix only these: make the rival larger and fully visible with a clean gold silhouette; make my arm one plain cream block with no fingers; match the gun to images 3 and 4 (navy, gold bands, purple glow); keep the flames flat and sharp-edged like image 2; leave the upper-left sky empty. No text.
```

## Title

DRAFT DUELS | New Power Every Round (Official Roblox Trailer)

## Description

```text
New power every round. Draft Duels is a fast 1v1, 2v2 and 3v3 gun duel on Roblox: pick a power, stack your combo, take the win.

▶ Play now: https://www.roblox.com/games/71551303511506

⚡ 14 powers: launch into the sky, freeze rivals, throw fire, call down lightning
🌀 Glitched cards that break the rules
🔫 14 guns: rifles, SMGs, shotguns and snipers. Build your loadout
⚔️ 1v1, 2v2 and 3v3: queue from the menu or step on a duel pad
🗺️ Vote on 12 maps, from docks to snowy peaks
🏃 Slide, sprint and dash

Which power are you drafting first? Tell me in the comments.

#Roblox #DraftDuels #RobloxFPS
```

## Logo pass (2026-11-29)

Done locally: `build.py` takes the ChatGPT picture (`out/base_chatgpt.webp`), adds sky above the rival and puts the exact logo on. Output `out/DraftDuels_YouTube_Thumbnail.jpg`, 1920x1080.

To try it in ChatGPT instead, upload the picture first and `refs/5_logo_added_after.png` second:

```text
Edit image 1 into a finished 16:9 YouTube thumbnail, 1920x1080. Image 2 is my game's logo.

Logo: place image 2 in the upper-left sky, about half the image width, fully inside the frame with a small margin. Copy it exactly: same letters, gold ticket, cream DUELS, dark outline, same tilt and proportions. Do not redraw, restyle, recolour or add words. A soft blue shadow under it is fine, no glow.

Layout: move the scene down about 10% and extend the blue sky so the logo never touches the gold rival's head or the red scope flare. Keep the rival fully visible on the left, the flames across the right, and my sniper in the bottom right. Only the back of the gun may sit in the bottom-right corner, because YouTube covers it with the video length.

Change nothing else: same rival, flames, gun, arm, colours and lighting. No other text, arrows, borders or badges. The logo must be readable at 246x138 pixels.
```
