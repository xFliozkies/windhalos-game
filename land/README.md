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
A hollow mountain, split by one crack. Outside a plain; in the crack fog so thick that one sees nothing; inside a wide space with the hill, and on its top, in the cloud, the shard.

| To change | Edit |
|---|---|
| shape and size of the mountain, the crack, where the fog lies | `inside.py`: `OUTER`, `INNER`, `CRACK`, `HALF`, `FOG`, `RING` |
| the hill, how steep its way is, the level places on the way (for fights) | `inside.py`: `HILL`, `HIGH`, `WIDE`, `GRADE`, `GROUNDS` |
| the great slabs that burst out of the hill | `inside.py`: `great_slabs()`; their form: `great()` in `slabs.py` |
| the small leaning slabs on the plains | `slabs()` in `ground.py` |
| how thick the fog is, clouds, lightning | `../game/look.json`: `storm` (`lost`: how far the fog in the crack reaches), `dust` |

No water, no tree, nothing flowers, nothing sings. Views for pictures: `red_way`, `red_gate`, `red_fog`, `red_reveal`, `red_plain`, `red_climb`, `red_high`, `red_top`, `red_over`.
Also run `uv run play.py check --route 1 --many 6 --seconds 420`: all must come to the end of the path.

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
