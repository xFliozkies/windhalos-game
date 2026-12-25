# The red land of Wrath
How one works on the land, step by step: [`../README.md`](../README.md); it holds here too. The plain, its colors and its standing slabs: `plain.py`. The island: `isle_ground.py`, `isle_mesh.py`, `isle_places.py`. Colors and light stand in `../../game/look_red.json`, day and night in `../../game/day_red.json`. For pictures: `uv run play.py --pics DIR --views red_way`.

Outside a plain and a mountain range, split by one crack. In the crack the fog grows until one sees nothing. A few steps on one stands in **another space**: an island over the clouds, 1.2 km across, with the mountain in its middle and the shard on top. All scripts here count from the middle of the red land, x = 0 and z = 0. In the game its outside lies at x + 2048 and the island at z - 2048 (`OUT` and `IN` in `../../game/main.gd`, `AT` in `plain.py`); `through()` there carries the player across.

| To change | Edit |
|---|---|
| where the outside range stands, the crack, where the fog lies | `inside.py`: `WEST_ROCK`, `EAST_ROCK`, `CRACK`, `FOG` |
| the form of the outside range, its leaning slabs | `range.py`: `SLABS`. The way through it must stay free: run the route test |
| the outline of the island, how high the mountain is | `inside.py`: `ISLE`, `MOUNT`, `TOP` |
| the way up, the level places on it (fights, villages) | `inside.py`: `WAY`, `GROUNDS` |
| the great slabs, the curled rocks on the plain, the gate | `sculpt.py`: `GREAT`, `WAVES`, `GATE` |
| how the rock is cut: blocks, layers, caves | `sculpt.c`: `faced()` and `whole()`; the small faces one sees standing before it: `f()` |
| how near one must be for the finer rock | `sculpt.py`: `NEAR` (37 cm instead of 1.5 m; more of it costs FPS and building time) |
| where villages and ruins stand | `village.py`: `RUINS`; `inside.py`: `VILLAGES` (the yards the mountain leaves free). What stands where in a village: `../../game/assets/wrath/*.json` |
| trees and plants of the island: how many, how far apart, where not | `flora.py`: `trees()`, `plants()`. The two that carry light lead up the mountain **without anybody noticing that they were placed**: loose groups of unequal size with gaps, no rows, no pairs, no equal steps; more of them near the way and in the dark under the rock (director, 2026-12-25). Nothing grows through a root (`rooted()`). `glow()` writes how much light they throw on the rock. Swords hold the edges, cushions sit against rock |
| the look of the rock from near | `hewn()` in `../textures.py`, `../../game/shaders/crag.gdshaderinc` |
| the cracks round the shard and where sparks fly | `cracks.py` |
| how thick the fog is, clouds, lightning | `../../game/look_red.json`: `storm` (`lost`: how far the fog in the crack reaches), `dust` |

`sculpt.py` cuts the rock out of one solid block of stone, 3.3 million points, and says where the earth lies on it, so that both fit. Rules that made rock and earth meet well: the earth begins as a soft bank above the way; below it the land falls over a shoulder; where it is steeper than 45 degrees there is rock, never a wall of earth. `heap()` then banks earth against the foot of every rock, with a wide slope of rubble under high walls, and `isle_places.py` strews crumbled stones there. At the open side of the way the earth slips under the rock little by little; it must never end like the edge of a table. Where a terrace of a village has no wall, a bank of earth leads up to it (`village.open_sides()`).

Faults that came back until these stood in the code: a jump in the form gives saw teeth (faces go over into each other, `cells()`); points pulled onto an edge can fold the skin (`unfold()`); plates carved deeper than they are thick get holes (`slab()`); hours of the sun that jump from point to point tear the edge of the shade (`hours()`).

Views for pictures: `red_way`, `red_gate`, `red_fog`, `red_reveal`, `red_back`, `red_plain`, `red_foot`, `red_climb`, `red_shelf`, `red_side`, `red_behind`, `red_top`, `red_edge`, `red_over`, `red_far`, `red_ruin`, `red_words`, `red_hall`, `red_village`, `red_old`.
Also run `uv run play.py check --route 1 --many 4 --seconds 800` (all must come to the end of the way) and `uv run play.py check --many 60 --seconds 15 --at 2060,-488` (the change between the two spaces).
