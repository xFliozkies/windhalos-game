# How to change the world
Do this in a copy: `uv run play.py world NAME`, then work only in `worlds/NAME` (see `../AGENTS.md`).

The land is not drawn by hand. These scripts compute it and write it to `../game/data/`, which is not in Git.

**It is one world with three parts.** The desert of dunes has scripts of its own in [`dune/`](dune/README.md). This folder makes everything outside: the highland, the way east, and the red plain (its form and colors stand in [`red/plain.py`](red/README.md), its range in `red/range.py`). `ground.py` puts them into one map of 4 x 2 km. The other scripts of `red/` make the island behind the crack. `where.py` says where they write. `play.py` calls them all: `STEPS` says which one needs which. x goes right (east), z goes **towards** the viewer: the first view looks to -z. All numbers are metres. The player starts at 0, 0.

| To change | Edit |
|---|---|
| the path, the pond | `PATH`, `POND` at the top of `ground.py` |
| the way to the red land, where it lies, how far it reaches | `WAY`, `AT`, `weight()` in `red/plain.py`. Nothing red may come into the first view |
| the arch that leads into the desert, and the path to it | `ARCHWAY`, `ASIDE` in `ground.py`. It must not be seen from the start |
| table mountains with rock walls | `MESA`, `BAND`, `LEFT`, `KNOB` and the list `TABLES` in `ground.py`; how the rock looks: `KINDS` in `cliffs.py` (every table needs an entry there) |
| the far blue mountains | `HILLS` in `ground.py` |
| the rolling land between | `ground()` in `ground.py` |
| what grows where, colors of the soil | `colors()` and `more()` in `ground.py` |
| stones, the tree, heather, juniper, flowers | `places.py`: `STONES`, `TREE`, `GROUPS`, and the loops for everything scattered |
| colors, light, air, wind | `../game/look.json` (the land is not built again) |
| day and night | `../game/day.json` |
| the grass | `../game/shaders/sow.glsl` (where and how each blade stands), `grass.gdshader` (how it looks) |

## One round of work
1. Change one thing.
2. `uv run play.py land highland` (or `land red`, only the island, or `land dune`, only the desert) builds it again. `play`, `check` and `--pics` also do it by themselves when a script here has changed. Island and range are cut out of stone, which takes minutes; both are kept in `.local/kept/` and only cut again when `sculpt.py`, `range.py` or something they need has changed (`KEPT` in `play.py`). Whoever only plays does not build at all: the finished land is downloaded. The owner puts it there with `uv run play.py share`, before a change of the land comes into `main`; without it everybody has to build.
3. `uv run play.py check`: 200 walkers must report 0 stops without a reason and 0 falls through the land.
4. Look at it: `uv run play.py --pics DIR --views start,pond,high`. DIR must exist and be a full path. The names stand in `VIEWS` in `../game/main.gd`; any other place is `x:z:eye:turn:tilt`, for example `120:-430:1.7:-40:6`. This needs a graphics chip.
5. Commit, then the next thing.

## Keep
- **Every computer must build the same land**, or players cannot meet: only random numbers from a fixed seed, no time, no names of one computer.
- Ground and grass share one color (`../game/shaders/place.gdshaderinc`), and no swap of a model can be seen.
- Two people should not build on the same place in two worlds at the same time: Git can merge the scripts, but not two ideas for one hill. Agree on it first.
- The land is still one place of 4 x 2 km with far hills around it, and the desert beside it. The endless world is not built yet, so do not build anything that needs it.
