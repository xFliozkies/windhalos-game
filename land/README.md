# How to change the world
Do this in a copy: `uv run play.py world NAME`, then work only in `worlds/NAME` (see `../AGENTS.md`).

The land is not drawn by hand. These scripts compute it and write it to `../game/data/`, which is not in Git. x goes right (east), z goes **towards** the viewer: the first view looks to -z. All numbers are metres. The player starts at 0, 0.

| To change | Edit |
|---|---|
| the path, the pond | `PATH`, `POND` at the top of `ground.py` |
| table mountains with rock walls | `LEFT` and the list `TABLES` in `ground.py`; how the rock looks: `KINDS` in `cliffs.py` (every table needs an entry there) |
| the far blue mountains | `HILLS` in `ground.py` |
| the rolling land between | `ground()` in `ground.py` |
| what grows where, colors of the soil | `colors()` and `more()` in `ground.py` |
| stones, the tree, heather, juniper, flowers | `places.py`: `STONES`, `TREE`, `GROUPS`, and the loops for everything scattered |
| colors, light, air, wind | `../game/look.json` (the land is not built again) |
| day and night | `../game/day.json` |
| the grass | `../game/shaders/sow.glsl` (where and how each blade stands), `grass.gdshader` (how it looks) |

## This world: the red land of Wrath
Outside a plain and a mountain range, split by one crack. In the crack the fog grows until one sees nothing. A few steps on one stands in **another space**: an island over the clouds, 1.2 km across, with the mountain in its middle and the shard on top. The island lies behind the range in the same coordinates, but nobody outside ever sees or touches it (`within()` in `../game/main.gd` decides from the place alone where one is).

| To change | Edit |
|---|---|
| where the outside range stands, the crack, where the fog lies | `inside.py`: `WEST_ROCK`, `EAST_ROCK`, `CRACK`, `FOG` |
| the form of the outside range, its leaning slabs | `range.py`: `SLABS`. The way through it must stay free: run the route test |
| the outline of the island, how high the mountain is | `inside.py`: `ISLE`, `MOUNT`, `TOP` |
| the way up, the level places on it (fights, villages) | `inside.py`: `WAY`, `GROUNDS` |
| the great slabs, the curled rocks on the plain, the gate | `sculpt.py`: `GREAT`, `WAVES`, `GATE` |
| how the rock is cut: blocks, layers, caves | `sculpt.c`: `faced()` and `whole()`; the small faces one sees standing before it: `f()` |
| how near one must be for the finer rock | `sculpt.py`: `NEAR` (37 cm instead of 1.5 m; more of it costs FPS and building time) |
| where villages and ruins stand | `village.py`: `RUINS`; `inside.py`: `VILLAGES` (the yards the mountain leaves free). What stands where in a village: `../game/assets/wrath/*.json` |
| trees and plants of the island: how many, how far apart, where not | `flora.py`: `trees()`, `plants()`. The two that carry light lead up the mountain **without anybody noticing that they were placed**: loose groups of unequal size with gaps, no rows, no pairs, no equal steps; more of them near the way and in the dark under the rock (director, 2026-12-25). Nothing grows through a root (`rooted()`). `glow()` writes how much light they throw on the rock. Swords hold the edges, cushions sit against rock |
| the look of the rock from near | `hewn()` in `textures.py`, `../game/shaders/crag.gdshaderinc` |
| the cracks round the shard and where sparks fly | `cracks.py` |
| how thick the fog is, clouds, lightning | `../game/look.json`: `storm` (`lost`: how far the fog in the crack reaches), `dust` |

`sculpt.py` cuts the rock out of one solid block of stone, 3.3 million points, and says where the earth lies on it, so that both fit. Rules that made rock and earth meet well: the earth begins as a soft bank above the way; below it the land falls over a shoulder; where it is steeper than 45 degrees there is rock, never a wall of earth. `heap()` then banks earth against the foot of every rock, with a wide slope of rubble under high walls, and `places.py` strews crumbled stones there. At the open side of the way the earth slips under the rock little by little; it must never end like the edge of a table. Where a terrace of a village has no wall, a bank of earth leads up to it (`village.open_sides()`).

Faults that came back until these stood in the code: a jump in the form gives saw teeth (faces go over into each other, `cells()`); points pulled onto an edge can fold the skin (`unfold()`); plates carved deeper than they are thick get holes (`slab()`); hours of the sun that jump from point to point tear the edge of the shade (`hours()`).

Views for pictures: `red_way`, `red_gate`, `red_fog`, `red_reveal`, `red_back`, `red_plain`, `red_foot`, `red_climb`, `red_shelf`, `red_side`, `red_behind`, `red_top`, `red_edge`, `red_over`, `red_far`, `red_ruin`, `red_hall`, `red_village`, `red_old`.
Also run `uv run play.py check --route 1 --many 6 --seconds 420` (all must come to the end of the path) and `uv run play.py check --many 60 --seconds 15 --at 12,-494` (the change between the two spaces).

## One round of work
1. Change one thing.
2. `uv run play.py land` builds the land again, one to five minutes. `play`, `check` and `--pics` also do it by themselves when a script here has changed.
3. `uv run play.py check`: 200 walkers must report 0 stops without a reason and 0 falls through the land.
4. Look at it: `uv run play.py --pics DIR --views start,pond,high`. DIR must exist and be a full path. The names stand in `VIEWS` in `../game/main.gd`; any other place is `x:z:eye:turn:tilt`, for example `120:-430:1.7:-40:6`. This needs a graphics chip.
5. Commit, then the next thing.

## Keep
- **Every computer must build the same land**, or players cannot meet: only random numbers from a fixed seed, no time, no names of one computer.
- Ground and grass share one color (`../game/shaders/place.gdshaderinc`), and no swap of a model can be seen.
- Two people should not build on the same place in two worlds at the same time: Git can merge the scripts, but not two ideas for one hill. Agree on it first.
- The land is still one place of 2 x 2 km with far hills around it. The endless world is not built yet, so do not build anything that needs it.
