# The desert of dunes
A space of its own, entered on foot through an arch full of dust west of the start of the highland. Its look follows a picture and four textures from the owner of the project. Everything counts in metres from the middle of the desert; `DESERT` in `../../game/main.gd` says where that lies in the world. x goes right, z towards the viewer: one comes out of the arch looking to -z, and before one lies the first view.

Only this folder has been changed? Then `uv run play.py land` builds the desert alone, in less than a minute: every other part is taken from `.local/kept/`.

| To change | Edit |
|---|---|
| where the arches, the pond, the villages and the ways lie | `dune_plan.py` |
| the great dunes and the crests of the first view | `RIDGES`, `LOW` in `dune_plan.py`: the line of a crest with its heights, and how steep it falls to both sides. A slope steeper than the sun stands high (about 22 degrees in the first view) lies in shade: that draws the picture |
| all other dunes | `height()` in `dune_ground.py`: families of waves across the wind |
| level ground, the hollows of oasis, court and door | `places()` in `dune_ground.py` |
| sand against walls | `banks()` in `dune_ground.py` |
| where sand is rippled, bare, green, trodden, wet | `lies()` in `dune_ground.py` |
| where one walks from Veyrath to the oasis, the court and the door, and the bends at which each comes into sight | `ROUTES`, `GAPS` in `dune_plan.py`: no stone and no plant is put on them |
| rocks and arches: form; those of the first view; the canyon and the gaps in the west; all others | `SHAPES`, `FIRST`, `WEST`, `scatter()` in `dune_rocks.py` |
| plants: form; those of the first view; all others | the function of each plant, `FIRST`, `scatter()` in `dune_flora.py` |
| houses, tower, well, awnings, jars, lamps | `dune_village.py`; what stands where: `stands()`, `furnish()` |
| colors and light in the afternoon; the whole day | `../../game/look_dune.json`; `../../game/day_dune.json` (the land is not built again) |

| File | Writes to `game/data/dune/` |
|---|---|
| `dune_ground.py` | heights, baked light, what lies where: 1 m on 2 x 2 km, 8 m on to the horizon. At the edge of the fine land both are the same; `place.json`; the crests from which sand blows |
| `dune_mesh.py` | the ground in pieces; also the tools the other scripts share (bodies cut out of fields of distance, their colors, the files) |
| `dune_rocks.py` | two arches, slabs, boulders, small stones |
| `dune_flora.py` | date palms, acacia, a dead branch, scrub, herbs, grasses, reeds, barrel cactus, prickly pear, each in three levels; and for the water of the oasis `oasis.png`, `oasis.json`: the trees round it from the side, and how high the land stands in each direction. With them `dune_water.gdshader` mirrors palms and crests without a second picture of the world. They follow trees and heights by themselves |
| `dune_village.py` | the houses in three levels, what stands around them, the cloths, the lamps |
| `dune_way.py` | the way of the Shadow Guide from marker to marker to the water, `way.json`: sought when all else stands (A* over the final heights in cells of 2 m, at most 22 degrees, 1.2 m from stones, trunks and houses, within 25 m of `ROUTES["guide"]`), then rounded only where one can still walk. It only reads: no height, stone or plant is changed for it. `SOFT` keeps it from running straight over level sand. If there is no way it says between which places: move a marker |
| `dune_textures.py` | nothing: it has once turned the owner's pictures into the WebP files in `game/assets/dune/` |

## Keep
- **A trodden way is only color.** `TRODDEN` in `dune_plan.py` is what one sees and what `place.json` tells; bend it as you like, nothing else moves. `WAYS` are the old lines that heights, stones and plants were laid out by: never change them, or the whole desert is strewn anew. `tools/check_desert_memory.py` wants 1.5 m free beside a trodden way.
- **Oasis, court and door lie hidden behind dunes.** One finds each only round the end of a crest. After every change of `POND`, `COURT`, `DOOR`, `RIDGES`, `ROUTES` or of a place in `../../game/remembrance/quest.json` run `tools/check_desert_memory.py` (the command stands at its top): it measures sight lines, slopes and what stands on the way, and must say "No faults."
- The four materials and their size, in metres for one picture: `dune` 1.5, `ripple` 2.4, `wash` 1.6, `sandstone` 2.0. `dune.gdshaderinc` lays each one twice and moves it from place to place, so nobody finds a repeat. The roughness and metal of the originals are not used: everything in this world is dull.
- `sand_color()` in `../../game/shaders/dune.gdshaderinc` is the one color of the sand. What stands on it takes the color from there. Where gravel ends `gravel()` draws the sand over it, only in the picture: `fine_grows.png` keeps its sharp edge, because plants and stones are placed by it.
- The wind that heaped the dunes is the wind of the game (`WIND`).
- Whoever bends a pattern with noise must take a smooth one (`bent()`): the fine noise folds ripples and streaks into swirls.
- After a change: `uv run play.py check`, both arches (`check --at -106,34 --turn 90` and `check --at 4,4404 --turn 180`), and pictures of `dune_main@157`, the hour of the owner's picture.
